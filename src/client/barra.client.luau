--!strict
-- ANIMAÇÃO DOS EXERCÍCIOS COM BARRA (supino e agachamento), em cada tela, para todos os jogadores.
-- O servidor (src/server/Barra.luau) põe o personagem no lugar e marca o atributo Exercicio.
-- Aqui, na ordem (tempos em src/shared/TemposBarra.luau):
--   1. as duas mãos vão até a barra, que continua parada no suporte;
--   2. seguram um instante;
--   3. tiram a barra do suporte:
--        supino: levam a barra até em cima dos ombros, braços esticados;
--        agachamento: a barra assenta nas costas (trapézio) e o jogador dá uns passos para trás;
--   4. cada repetição (atributo UltimaRep do jogador):
--        supino: desce a barra até o peito e empurra de volta;
--        agachamento: desce jogando o quadril para trás até a coxa ficar paralela ao chão e sobe.
-- Braços e pernas são calculados para a mão chegar exatamente na barra e o pé ficar plantado no chão
-- (IK de dois ossos). Funciona com as juntas do corpo novo (AnimationConstraint) e com Motor6D.
-- No aparelho: clique (ou toque na tela) faz uma repetição; Espaço (pular) sai do aparelho.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local TemposBarra = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TemposBarra"))
type Tempos = TemposBarra.Tempos

-- Supino
local PEGADA = 1.45 -- metade da distância entre as mãos na barra (um pouco mais aberta que os ombros), escala 1
local ESTICADO = 0.97 -- em cima o braço fica quase todo esticado (sem travar o cotovelo)
-- Embaixo, o centro da barra fica a esta altura da linha dos ombros (frente do peito + raio da barra):
-- no corpo comum o peito está 0,27 acima da linha dos ombros; no 100% uns 0,5.
local PEITO = 0.42 -- escala 1
local PEITO_MUSCULO = 0.25 -- quanto o peito cresce até 100% (a barra encosta no peito maior)
local DESCE_PARA_OS_PES = 0.35 -- a barra desce no meio do peito, um pouco abaixo da linha dos ombros
local QUADRIL_ABERTO = 32 -- pernas para os lados do banco
local JOELHO = 85 -- pés no chão

-- Agachamento
local PEGADA_AGACHAMENTO = 1.6 -- mãos mais abertas que os ombros, escala 1
-- onde a barra fica nas costas, no espaço do UpperTorso: em cima do trapézio, atrás do pescoço (+Z = costas)
local BARRA_NAS_COSTAS = Vector3.new(0, 0.72, 0.5)
-- Com músculo grande (a pele mede quanto cresceu: PeleCostas, PeleTopo, PeleOmbro), a barra vai mais para
-- trás e para cima, em cima do trapézio, e as mãos abrem mais para ficarem fora dos ombros.
local DOBRA_PARA_TIRAR = 0.4 -- quanto ele dobra os joelhos para pôr as costas embaixo da barra, escala 1
local ABRE_COM_OMBRO = 1.8 -- cada stud que o deltoide cresce para o lado abre a pegada (cada mão) isso
local QUADRIL_DESCE = 0.42 -- embaixo, o quadril desce esta fração do comprimento da perna (coxa paralela)
local INCLINA = 24 -- graus que o tronco inclina para a frente embaixo (o quadril vai para trás o quanto
-- precisar para a barra descer e subir em linha reta, em cima do meio do pé)
local JOELHOS_PARA_FORA = 0.35 -- joelhos acompanham a ponta dos pés (um pouco para fora)
local ALTURA_DO_PASSO = 0.3 -- quanto o pé sobe a cada passo, escala 1
local PONTA_DO_PE_PARA_FORA = 15 -- graus que a ponta do pé abre depois de ajustar a base
-- Passos ao tirar a barra dos ganchos (escala 1): cada um leva um pé até "tras" (para trás) e "fora"
-- (para o lado), contando desde onde o pé estava embaixo da barra. Primeiro anda para trás, um pé de cada
-- vez; depois abre um pouco a base, um passinho de cada lado.
local PASSOS: { { lado: string, tras: number, fora: number } } = {
	{ lado = "Right", tras = 0.6, fora = 0 },
	{ lado = "Left", tras = 1.2, fora = 0 },
	{ lado = "Right", tras = 1.2, fora = 0 },
	{ lado = "Right", tras = 1.2, fora = 0.22 },
	{ lado = "Left", tras = 1.2, fora = 0.22 },
}
local ASSENTAR = 0.25 -- parte do tempo de tirar a barra em que ela sai dos ganchos e assenta nas costas

-- Uma junta qualquer: Motor6D (C0/C1) ou AnimationConstraint (Attachment0/1). Nas duas,
-- Part1.CFrame = Part0.CFrame * c0 * Transform * c1:Inverse()
type Junta = { obj: Motor6D | AnimationConstraint, c0: CFrame, c1: CFrame }
type Juntas = { [string]: Junta }

type Estado = {
	personagem: Model,
	exercicio: string,
	tempos: Tempos,
	inicio: number,
	repInicio: number,
	proximaRep: number?, -- clique no meio de uma repetição: começa assim que ela acabar
	juntas: Juntas,
	barra: BasePart?,
	rack: CFrame?,
	alvoBarra: CFrame?,
	subirRack: number?, -- agachamento: quanto os ganchos sobem para ficar na altura do ombro de quem treina
	ganchos: { [BasePart]: CFrame }?, -- onde os ganchos estavam (voltam ao sair)
	conexoes: { RBXScriptConnection },
}

local ativos: { [Model]: Estado } = {}

local function suave(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 = em cima (braços esticados / em pé), 1 = embaixo (barra no peito / agachado)
local function profundidade(estado: Estado, agora: number): number
	local tempos = estado.tempos
	local t = agora - estado.repInicio
	if t < 0 then
		return 0
	elseif t < tempos.DESCER then
		return suave(t / tempos.DESCER)
	elseif t < tempos.DESCER + tempos.EMBAIXO then
		return 1
	end
	return 1 - suave((t - tempos.DESCER - tempos.EMBAIXO) / tempos.SUBIR)
end

local function juntasDe(personagem: Model): Juntas
	local juntas: Juntas = {}
	for _, obj in personagem:GetDescendants() do
		if obj:IsA("Motor6D") and obj.Part1 then
			juntas[obj.Part1.Name] = { obj = obj, c0 = obj.C0, c1 = obj.C1 }
		elseif obj:IsA("AnimationConstraint") and obj.Attachment0 and obj.Attachment1 then
			local a0, a1 = obj.Attachment0 :: Attachment, obj.Attachment1 :: Attachment
			local parte = a1.Parent
			if parte and parte:IsA("BasePart") then
				juntas[parte.Name] = { obj = obj, c0 = a0.CFrame, c1 = a1.CFrame }
			end
		end
	end
	return juntas
end

local function por(juntas: Juntas, parte: string, transform: CFrame)
	local j = juntas[parte]
	if j then
		j.obj.Transform = transform
	end
end

local function girar(juntas: Juntas, parte: string, x: number, z: number)
	por(juntas, parte, CFrame.Angles(math.rad(x), 0, math.rad(z)))
end

-- onde a parte de baixo da junta fica, dado onde está a de cima
local function filho(pai: CFrame, j: Junta, transform: CFrame): CFrame
	return pai * j.c0 * transform * j.c1:Inverse()
end

-- giro que leva o eixo do osso (b) e o eixo da dobra (x), no espaço da parte, para d e n no mundo
local function giro(bLocal: Vector3, xLocal: Vector3, d: Vector3, n: Vector3): CFrame
	local function base(b: Vector3, x: Vector3): CFrame
		local xo = (x - b * x:Dot(b)).Unit
		return CFrame.fromMatrix(Vector3.zero, xo, b, xo:Cross(b))
	end
	return base(d, n) * base(bLocal, xLocal):Inverse()
end

-- IK de dois ossos (A -> B -> C): Transforms das juntas de A e de B para "alvo" ser alcançado, com a dobra
-- do meio apontando para "polo". "dobra" é o eixo da dobra no espaço das partes (+X no cotovelo, -X no
-- joelho). Com "ateOCentro", o alvo é o centro da parte C (a mão segura a barra); senão é a junta de C.
local function cadeia(
	juntas: Juntas,
	pai: CFrame,
	nomes: { string },
	alvo: Vector3,
	polo: Vector3,
	dobra: Vector3,
	ateOCentro: boolean
): (CFrame?, CFrame?, CFrame?)
	local ja, jb, jc = juntas[nomes[1]], juntas[nomes[2]], juntas[nomes[3]]
	if not ja or not jb or not jc then
		return nil, nil, nil
	end
	local raiz = (pai * ja.c0).Position
	-- ossos no espaço de cada parte. Com "ateOCentro" a parte C (a mão) fica presa reta na B, então o
	-- segundo osso vai direto da junta de B até o centro de C.
	local fimLocal = if ateOCentro then (jc.c0 * jc.c1:Inverse()).Position else jc.c0.Position
	local b1 = jb.c0.Position - ja.c1.Position -- A -> B (na parte A)
	local b2 = fimLocal - jb.c1.Position -- B -> fim (na parte B)
	local l1, l2 = b1.Magnitude, b2.Magnitude
	local para = alvo - raiz
	local dist = math.clamp(para.Magnitude, math.abs(l1 - l2) + 0.01, (l1 + l2) * 0.999)
	local u = para.Unit
	local fim = raiz + u * dist
	local a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
	local h = math.sqrt(math.max(l1 * l1 - a * a, 0))
	local q = polo - u * polo:Dot(u)
	q = if q.Magnitude > 1e-4 then q.Unit else u:Cross(Vector3.yAxis).Unit
	local meio = raiz + u * a + q * h
	local d1 = (meio - raiz).Unit
	local d2 = (fim - meio).Unit
	local n = d1:Cross(d2)
	n = if n.Magnitude > 1e-3 then n.Unit else d1:Cross(polo).Unit
	local r1 = giro(b1.Unit, dobra, d1, n)
	local cfA = r1 + (raiz - r1 * ja.c1.Position)
	local r2 = giro(b2.Unit, dobra, d2, n)
	local cfB = r2 + (meio - r2 * jb.c1.Position)
	local tA = (pai * ja.c0):Inverse() * cfA * ja.c1
	local tB = (cfA * jb.c0):Inverse() * cfB * jb.c1
	return tA, tB, cfB
end

-- quanto a mão está fechada (a pele fecha os dedos: src/client/pele.client.luau)
local function fecharMao(personagem: Model?, lado: string, quanto: number)
	if personagem then
		local antes = personagem:GetAttribute("Pegada" .. lado)
		if typeof(antes) ~= "number" or math.abs(antes - quanto) > 0.02 or (quanto == 0 and antes ~= 0) then
			personagem:SetAttribute("Pegada" .. lado, quanto)
		end
	end
end

-- braço inteiro (ombro e cotovelo) até a mão segurar a barra no ponto "mao", com o cotovelo para "polo";
-- "peso" 0 = solto, 1 = segurando. "eixo" é a direção da barra (para a direita do personagem): com a mão
-- nova (que fecha), a barra encaixa dentro da mão fechada, com o polegar virado para o meio da barra.
local function braco(juntas: Juntas, tronco: CFrame, lado: string, mao: Vector3, polo: Vector3, peso: number, eixo: Vector3?)
	local nomes = { lado .. "UpperArm", lado .. "LowerArm", lado .. "Hand" }
	local jb, jc = juntas[lado .. "LowerArm"], juntas[lado .. "Hand"]
	local maoParte: BasePart? = nil
	if jc then
		local obj = jc.obj :: any
		maoParte = if obj:IsA("Motor6D") then obj.Part1 else (obj.Attachment1 and obj.Attachment1.Parent)
	end
	local centro = maoParte and maoParte:GetAttribute("PegadaCentro")
	local polegar = maoParte and maoParte:GetAttribute("PegadaPolegar")
	local personagem = maoParte and maoParte.Parent :: Model?
	local tOmbro, tCotovelo, cfAntebraco = cadeia(juntas, tronco, nomes, mao, polo, Vector3.xAxis, true)
	if not tOmbro or not tCotovelo then
		return
	end
	if not eixo or not jb or not jc or typeof(centro) ~= "Vector3" or typeof(polegar) ~= "Vector3" or not cfAntebraco then
		-- mão antiga (não fecha): o centro da mão vai na barra
		por(juntas, nomes[1], CFrame.identity:Lerp(tOmbro, peso))
		por(juntas, nomes[2], CFrame.identity:Lerp(tCotovelo, peso))
		por(juntas, nomes[3], CFrame.identity)
		return
	end
	-- mão girada: polegar para o meio da barra e o punho virado para o lado do cotovelo
	local s = if lado == "Right" then 1 else -1
	local cotovelo = (cfAntebraco * jb.c1).Position
	local A = -eixo.Unit * s
	local ate = cotovelo - mao
	local paraCotovelo = (ate - A * ate:Dot(A)).Unit
	local pulsoLocal = jc.c1.Position - centro
	local paraPulso = (pulsoLocal - polegar * pulsoLocal:Dot(polegar)).Unit
	local giroMao = CFrame.fromMatrix(Vector3.zero, A, paraCotovelo)
		* CFrame.fromMatrix(Vector3.zero, polegar, paraPulso):Inverse()
	local maoCF = CFrame.new(mao - giroMao:VectorToWorldSpace(centro)) * giroMao
	local pulso = (maoCF * jc.c1).Position
	local tA, tB, cfB = cadeia(juntas, tronco, nomes, pulso, polo, Vector3.xAxis, false)
	if not tA or not tB or not cfB then
		return
	end
	local tMao = (cfB * jc.c0):Inverse() * maoCF * jc.c1
	por(juntas, nomes[1], CFrame.identity:Lerp(tA, peso))
	por(juntas, nomes[2], CFrame.identity:Lerp(tB, peso))
	por(juntas, nomes[3], CFrame.identity:Lerp(tMao, peso))
	-- os dedos fecham no fim da pegada (antes a mão chega aberta na barra)
	fecharMao(personagem, lado, math.clamp((peso - 0.55) / 0.45, 0, 1))
end

local function pararAnimacoes(personagem: Model)
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	local animador = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animador then
		for _, faixa in animador:GetPlayingAnimationTracks() do
			faixa:Stop(0)
		end
	end
end

local function acharBarra(exercicio: string): BasePart?
	local academia = Workspace:FindFirstChild("Academia")
	local aparelho = academia and academia:FindFirstChild(exercicio)
	local barra = aparelho and aparelho:FindFirstChild("Barra")
	return if barra and barra:IsA("BasePart") then barra else nil
end

local function numero(personagem: Model, nome: string): number
	local v = personagem:GetAttribute(nome)
	return if typeof(v) == "number" then v else 0
end

local function parar(personagem: Model)
	local estado = ativos[personagem]
	if not estado then
		return
	end
	ativos[personagem] = nil
	for _, c in estado.conexoes do
		c:Disconnect()
	end
	for _, j in estado.juntas do
		j.obj.Transform = CFrame.identity
	end
	if estado.barra and estado.rack then
		estado.barra.CFrame = estado.rack -- a barra volta para o suporte
	end
	for gancho, cf in estado.ganchos or {} do
		gancho.CFrame = cf
	end
	fecharMao(personagem, "Right", 0)
	fecharMao(personagem, "Left", 0)
	-- o meu personagem: fica de pé no chão onde o servidor disse
	local destino = personagem:GetAttribute("SairPara")
	local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
	if personagem == Players.LocalPlayer.Character and typeof(destino) == "CFrame" and raiz then
		local humanoid = personagem:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.PlatformStand = false
		end
		personagem:PivotTo(destino)
		raiz.AssemblyLinearVelocity = Vector3.zero
	end
end

local function comecar(personagem: Model, exercicio: string)
	if ativos[personagem] then
		return
	end
	local barra = acharBarra(exercicio)
	local estado: Estado = {
		personagem = personagem,
		exercicio = exercicio,
		tempos = TemposBarra[exercicio],
		inicio = os.clock(),
		repInicio = -math.huge,
		proximaRep = nil,
		juntas = juntasDe(personagem),
		barra = barra,
		rack = if barra then barra.CFrame else nil,
		alvoBarra = nil,
		conexoes = {},
	}
	ativos[personagem] = estado
	local dono = Players:GetPlayerFromCharacter(personagem)
	if dono then
		table.insert(estado.conexoes, dono:GetAttributeChangedSignal("UltimaRep"):Connect(function()
			local valor = dono:GetAttribute("UltimaRep")
			if typeof(valor) == "string" and string.sub(valor, 1, #exercicio + 1) == exercicio .. ":" then
				local agora = os.clock()
				local pronto = estado.inicio + estado.tempos.PRONTO
				local fimDaAtual = estado.repInicio + estado.tempos.REPETICAO
				if agora < fimDaAtual then
					estado.proximaRep = fimDaAtual -- termina a atual e já começa a próxima
				else
					estado.repInicio = math.max(agora, pronto)
				end
			end
		end))
	end
end

local function vigiar(personagem: Model)
	local function conferir()
		local exercicio = personagem:GetAttribute("Exercicio")
		local estado = ativos[personagem]
		if estado and estado.exercicio ~= exercicio then
			parar(personagem)
		end
		if typeof(exercicio) == "string" and TemposBarra[exercicio] then
			comecar(personagem, exercicio)
		end
	end
	personagem:GetAttributeChangedSignal("Exercicio"):Connect(conferir)
	personagem.Destroying:Connect(function()
		parar(personagem)
	end)
	conferir()
end

-- Tronco sem a animação de respirar, calculado direto da raiz (com o Transform da junta da raiz)
local function troncoDe(juntas: Juntas, raiz: CFrame, tRaiz: CFrame): (CFrame?, CFrame?)
	local jRaiz, jCintura = juntas.LowerTorso, juntas.UpperTorso
	if not jRaiz or not jCintura then
		return nil, nil
	end
	local quadril = filho(raiz, jRaiz, tRaiz)
	return quadril, filho(quadril, jCintura, CFrame.identity)
end

-- ---------------------------------------------------------------------------------------------- supino
local function posarSupino(estado: Estado, agora: number, raiz: BasePart)
	local personagem = estado.personagem
	local juntas = estado.juntas
	local tempos = estado.tempos
	local rack = estado.rack :: CFrame
	por(juntas, "LowerTorso", CFrame.identity)
	por(juntas, "UpperTorso", CFrame.identity)
	por(juntas, "Head", CFrame.identity)
	local _, tronco = troncoDe(juntas, raiz.CFrame, CFrame.identity)
	local jod, joe = juntas.RightUpperArm, juntas.LeftUpperArm
	if not tronco or not jod or not joe then
		return
	end
	local ombroD = (tronco * jod.c0).Position
	local ombroE = (tronco * joe.c0).Position
	local meioOmbros = (ombroD + ombroE) / 2
	local escala = personagem:GetScale()
	local cima, frente, direita = raiz.CFrame.UpVector, raiz.CFrame.LookVector, raiz.CFrame.RightVector
	-- eixo da barra e de que lado fica a mão direita
	local eixo = rack.RightVector
	if eixo:Dot(direita) < 0 then
		eixo = -eixo
	end
	local pegada = PEGADA * escala + numero(personagem, "PeleOmbro") * ABRE_COM_OMBRO

	-- comprimento do braço até o centro da mão (para saber a altura com os braços esticados)
	local jc, jp = juntas.RightLowerArm, juntas.RightHand
	local alcance = 2.2 * escala
	if jc and jp then
		alcance = (jc.c0.Position - jod.c1.Position).Magnitude
			+ (jp.c0.Position - jc.c1.Position).Magnitude
			+ jp.c1.Position.Magnitude
	end
	local aberto = math.max(pegada - (ombroD - meioOmbros).Magnitude, 0)
	local alturaEmCima = math.sqrt(math.max((alcance * ESTICADO) ^ 2 - aberto * aberto, 0.25))
	local emCima = CFrame.new(meioOmbros + frente * alturaEmCima) * rack.Rotation
	local peito = (PEITO + PEITO_MUSCULO * math.min(numero(personagem, "M_PeitoralEsternal"), 1)) * escala
	local noPeito = CFrame.new(meioOmbros - cima * DESCE_PARA_OS_PES * escala + frente * peito) * rack.Rotation

	-- fase: pegar a barra parada -> segurar -> tirar do suporte -> repetições
	local t = agora - estado.inicio
	local barra: CFrame
	local pesoBraco = 1 -- 0 = braços soltos (como chegou), 1 = mãos na barra
	if t < tempos.PEGAR + tempos.SEGURAR then
		barra = rack
		pesoBraco = suave(t / tempos.PEGAR)
	elseif t < tempos.PRONTO then
		barra = rack:Lerp(emCima, suave((t - tempos.PEGAR - tempos.SEGURAR) / tempos.TIRAR))
	else
		barra = emCima:Lerp(noPeito, profundidade(estado, agora))
	end
	estado.alvoBarra = barra

	-- braços: cotovelos para os lados, um pouco para os pés e para o chão
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		braco(juntas, tronco, lado, barra.Position + eixo * pegada * s, direita * s - cima * 0.6 - frente * 0.4, pesoBraco, eixo)
	end
	-- pernas para os lados do banco, pés no chão
	girar(juntas, "RightUpperLeg", 0, QUADRIL_ABERTO)
	girar(juntas, "LeftUpperLeg", 0, -QUADRIL_ABERTO)
	girar(juntas, "RightLowerLeg", -JOELHO, 0)
	girar(juntas, "LeftLowerLeg", -JOELHO, 0)
	girar(juntas, "RightFoot", 0, 0)
	girar(juntas, "LeftFoot", 0, 0)
end

-- ------------------------------------------------------------------------------------------ agachamento
-- Onde cada pé está nos passos ao tirar a barra: para trás, para o lado e quanto está levantado
type Pe = { tras: number, fora: number, sobe: number }
local function pesNosPassos(u: number): { [string]: Pe }
	local pes: { [string]: Pe } = { Right = { tras = 0, fora = 0, sobe = 0 }, Left = { tras = 0, fora = 0, sobe = 0 } }
	local n = #PASSOS
	for k, passo in PASSOS do
		local pe = pes[passo.lado]
		local f = math.clamp(u * n - (k - 1), 0, 1) -- andamento deste passo (0 a 1)
		local s = suave(f)
		pe.tras += (passo.tras - pe.tras) * s
		pe.fora += (passo.fora - pe.fora) * s
		pe.sobe = math.max(pe.sobe, math.sin(math.pi * f))
	end
	return pes
end

local function posarAgachamento(estado: Estado, agora: number, raiz: BasePart)
	local personagem = estado.personagem
	local juntas = estado.juntas
	local tempos = estado.tempos
	local rack = estado.rack :: CFrame
	local escala = personagem:GetScale()
	local cfRaiz = raiz.CFrame
	local frente, direita = cfRaiz.LookVector, cfRaiz.RightVector
	local cima = cfRaiz.UpVector

	-- fases: pegar a barra parada -> segurar -> tirar (barra nas costas, depois passos) -> repetições
	local t = agora - estado.inicio
	local pesoBraco = 1
	local assentar = 1 -- 0 = barra nos ganchos, 1 = barra nas costas
	local andamento = 1 -- 0 = embaixo da barra, 1 = já deu todos os passos
	local p = 0 -- 0 = em pé, 1 = agachado
	if t < tempos.PEGAR + tempos.SEGURAR then
		pesoBraco = suave(t / tempos.PEGAR)
		assentar, andamento = 0, 0
	elseif t < tempos.PRONTO then
		local u = (t - tempos.PEGAR - tempos.SEGURAR) / tempos.TIRAR
		assentar = suave(u / ASSENTAR)
		andamento = math.clamp((u - ASSENTAR) / (1 - ASSENTAR), 0, 1)
	else
		p = profundidade(estado, agora)
	end
	local pes = pesNosPassos(andamento)

	local jRaiz = juntas.LowerTorso
	local jcx, jjo, jpe = juntas.RightUpperLeg, juntas.RightLowerLeg, juntas.RightFoot
	if not jRaiz or not jcx or not jjo or not jpe then
		return
	end
	local perna = (jjo.c0.Position - jcx.c1.Position).Magnitude + (jpe.c0.Position - jjo.c1.Position).Magnitude
	local quadrilEmPe = filho(cfRaiz, jRaiz, CFrame.identity)
	local naCostas = BARRA_NAS_COSTAS * escala
		+ Vector3.new(0, numero(personagem, "PeleTopo"), numero(personagem, "PeleCostas"))

	-- o quadril acompanha os pés: fica no meio dos dois (e passa o peso de leve para o pé que está no chão)
	local trasPes = (pes.Right.tras + pes.Left.tras) / 2 * escala
	local peso = (pes.Right.sobe - pes.Left.sobe) * 0.08 * escala -- pé direito no ar: corpo vai para a esquerda
	local base = CFrame.new(-peso, 0, trasPes)

	-- a barra (no trapézio) desce e sobe em linha reta: calcula a pose com o tronco inclinado e empurra o
	-- quadril para trás o quanto for preciso para a barra ficar em cima do mesmo ponto de quando está em pé
	local function barraCom(tRaiz: CFrame): Vector3
		local _, tronco = troncoDe(juntas, cfRaiz, tRaiz)
		return if tronco then (tronco * CFrame.new(naCostas)).Position else cfRaiz.Position
	end
	local emPe = barraCom(base)
	-- os ganchos sobem até a altura do ombro de quem treina (personagem grande é mais alto), como o
	-- pino do rack na academia de verdade; ele só dobra um pouco os joelhos para tirar a barra
	if not estado.subirRack then
		estado.subirRack = math.max(cima:Dot(emPe - rack.Position) - DOBRA_PARA_TIRAR * escala, 0)
		local ganchos = {}
		local aparelho = estado.barra and estado.barra.Parent
		for _, parte in if aparelho then aparelho:GetChildren() else {} do
			if parte.Name == "Gancho" and parte:IsA("BasePart") then
				ganchos[parte] = parte.CFrame
			end
		end
		estado.ganchos = ganchos
	end
	local subir = (estado.subirRack :: number) * suave(math.min(t / (tempos.PEGAR * 0.6), 1))
	rack += cima * subir
	for gancho, cf in estado.ganchos or {} do
		gancho.CFrame = cf + cima * subir
	end
	-- personagem alto (músculo grande): os ganchos ficam abaixo do trapézio. Ele dobra os joelhos para
	-- entrar embaixo da barra e sobe com ela, como na academia de verdade.
	local abaixo = math.max(cima:Dot(emPe - rack.Position), 0)
	local abaixar = abaixo * (if t < tempos.PEGAR + tempos.SEGURAR then pesoBraco else 1 - assentar)
	local tRaiz = base * CFrame.new(0, -QUADRIL_DESCE * perna * p - abaixar, 0) * CFrame.Angles(-math.rad(INCLINA) * p, 0, 0)
	local fugiu = barraCom(tRaiz) - emPe
	tRaiz = CFrame.new(cfRaiz:VectorToObjectSpace(-(fugiu - cima * fugiu:Dot(cima)))) * tRaiz
	por(juntas, "LowerTorso", tRaiz)
	por(juntas, "UpperTorso", CFrame.identity)
	girar(juntas, "Head", INCLINA * 0.6 * p, 0) -- cabeça olhando para a frente, não para o chão
	local quadril, tronco = troncoDe(juntas, cfRaiz, tRaiz)
	if not quadril or not tronco then
		return
	end

	-- pernas: pés plantados no chão (só saem do lugar nos passos), joelhos para a frente e para fora
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local pe = pes[lado]
		local jc, jj, jp = juntas[lado .. "UpperLeg"], juntas[lado .. "LowerLeg"], juntas[lado .. "Foot"]
		if jc and jj and jp then
			local coxaEmPe = filho(quadrilEmPe, jc, CFrame.identity)
			local canelaEmPe = filho(coxaEmPe, jj, CFrame.identity)
			local mover = cfRaiz:VectorToWorldSpace(Vector3.new(s * pe.fora, pe.sobe * ALTURA_DO_PASSO, pe.tras) * escala)
			local tornozelo = (canelaEmPe * jp.c0).Position + mover
			-- o pé fica reto no chão; depois de abrir a base, a ponta vira um pouco para fora
			local abrir = math.rad(PONTA_DO_PE_PARA_FORA) * math.clamp(pe.fora / 0.22, 0, 1)
			local peEmPe = filho(canelaEmPe, jp, CFrame.identity)
			local giroPe = cfRaiz.Rotation * CFrame.Angles(0, -s * abrir, 0) * cfRaiz.Rotation:Inverse()
			local peAlvo = CFrame.new(tornozelo) * giroPe * (CFrame.new(-(canelaEmPe * jp.c0).Position) * peEmPe)
			local tCoxa, tJoelho, canela = cadeia(juntas, quadril, { lado .. "UpperLeg", lado .. "LowerLeg", lado .. "Foot" },
				tornozelo, frente + direita * s * JOELHOS_PARA_FORA, -Vector3.xAxis, false)
			if tCoxa and tJoelho and canela then
				por(juntas, lado .. "UpperLeg", tCoxa)
				por(juntas, lado .. "LowerLeg", tJoelho)
				por(juntas, lado .. "Foot", (canela * jp.c0):Inverse() * peAlvo * jp.c1)
			end
		end
	end

	-- barra: nos ganchos, depois nas costas (sempre reta, na horizontal)
	local nasCostas = CFrame.new((tronco * CFrame.new(naCostas)).Position) * rack.Rotation
	local barra = rack:Lerp(nasCostas, assentar)
	estado.alvoBarra = barra

	-- braços: mãos na barra, cotovelos para baixo e um pouco para trás
	local eixo = rack.RightVector
	if eixo:Dot(direita) < 0 then
		eixo = -eixo
	end
	local ombro = numero(personagem, "PeleOmbro")
	local pegada = PEGADA_AGACHAMENTO * escala + ombro * ABRE_COM_OMBRO
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		braco(juntas, tronco, lado, barra.Position + eixo * pegada * s, -cima - frente * 0.4 + direita * s * (0.3 + ombro * 2), pesoBraco, eixo)
	end
end

-- antes da física: pose (substitui a animação de ficar parado)
RunService.PreSimulation:Connect(function()
	local agora = os.clock()
	for personagem, estado in ativos do
		pararAnimacoes(personagem)
		local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
		if raiz and estado.rack then
			if estado.proximaRep and agora >= estado.proximaRep then
				estado.repInicio = estado.proximaRep :: number
				estado.proximaRep = nil
			end
			if estado.exercicio == "Supino" then
				posarSupino(estado, agora, raiz)
			else
				posarAgachamento(estado, agora, raiz)
			end
		end
	end
end)

-- antes de desenhar: a barra no lugar calculado (ela é só visual em cada tela)
RunService.PreRender:Connect(function()
	for _, estado in ativos do
		if estado.barra and estado.alvoBarra then
			estado.barra.CFrame = estado.alvoBarra
		end
	end
end)

local function aoEntrar(player: Player)
	player.CharacterAdded:Connect(vigiar)
	if player.Character then
		vigiar(player.Character)
	end
end
Players.PlayerAdded:Connect(aoEntrar)
for _, player in Players:GetPlayers() do
	aoEntrar(player)
end

local function noAparelho(): boolean
	local personagem = Players.LocalPlayer.Character
	local exercicio = personagem and personagem:GetAttribute("Exercicio")
	return typeof(exercicio) == "string" and TemposBarra[exercicio] ~= nil
end

-- Espaço (ou o botão de pular no celular) sai do aparelho
local sair = ReplicatedStorage:WaitForChild("SairDoAparelho") :: RemoteEvent
UserInputService.JumpRequest:Connect(function()
	local personagem = Players.LocalPlayer.Character
	if personagem and personagem:GetAttribute("Exercicio") then
		sair:FireServer()
	end
end)

-- No aparelho: cada clique (ou toque na tela) é uma repetição
local repeticao = ReplicatedStorage:WaitForChild("RepeticaoBarra") :: RemoteEvent
UserInputService.InputBegan:Connect(function(entrada: InputObject, usadoPelaTela: boolean)
	if usadoPelaTela or not noAparelho() then
		return
	end
	if entrada.UserInputType == Enum.UserInputType.MouseButton1 or entrada.UserInputType == Enum.UserInputType.Touch then
		repeticao:FireServer()
	end
end)
