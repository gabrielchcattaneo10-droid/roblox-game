--!strict
-- ANIMAÇÃO DOS EXERCÍCIOS COM PESO LIVRE (supino, agachamento e rosca), em cada tela, para todos os jogadores.
-- O servidor (src/server/Barra.luau) põe o personagem no lugar e marca o atributo Exercicio.
-- Aqui, na ordem (tempos em src/shared/TemposBarra.luau):
--   1. as duas mãos vão até a barra, que continua parada no suporte;
--   2. seguram um instante;
--   3. tiram a barra do suporte:
--        supino: levam a barra até em cima dos ombros, braços esticados;
--        agachamento: a barra assenta nas costas (trapézio) e o jogador dá uns passos para trás;
--        rosca: traz um halter em cada mão até o lado do corpo, girando a palma para a frente;
--   4. cada repetição (atributo UltimaRep do jogador):
--        supino: desce a barra até o peito e empurra de volta;
--        agachamento: desce jogando o quadril para trás até a coxa ficar paralela ao chão e sobe;
--        rosca: sobe os halteres até os ombros dobrando só o cotovelo e desce devagar.
-- Braços e pernas são calculados para a mão chegar exatamente na barra e o pé ficar plantado no chão
-- (IK de dois ossos). Funciona com as juntas do corpo novo (AnimationConstraint) e com Motor6D.
-- No aparelho: clique (ou toque na tela) faz uma repetição; Espaço (pular) sai do aparelho.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local TemposBarra = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TemposBarra"))
local Pesos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pesos"))
local PedraAtlas = require(script.Parent:WaitForChild("PedraAtlas"))
local Execucao = require(script.Parent:WaitForChild("Execucao"))
local EfeitosTreino = require(script.Parent:WaitForChild("EfeitosTreino"))
local EscudoAres = require(script.Parent:WaitForChild("EscudoAres"))
type Tempos = TemposBarra.Tempos

-- Supino
local ESTICADO = 0.97 -- em cima o braço fica quase todo esticado (sem travar o cotovelo)
-- Embaixo, o centro da barra fica a esta altura da linha dos ombros (frente do peito + raio da barra):
-- no corpo comum o peito está 0,27 acima da linha dos ombros; no 100% uns 0,5.
local PEITO = 0.42 -- escala 1
local PEITO_MUSCULO = 0.25 -- quanto o peito cresce até 100% (a barra encosta no peito maior)
local ABRE_HALTER = math.rad(65) -- supino com halteres, embaixo: ângulo do braço com o tronco (90 = em cruz)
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

-- Roscas. Cada variação diz:
--   barra   true = uma barra nas duas mãos (pegada por baixo); senão um halter em cada mão
--   sentado true = senta no "Assento" do aparelho (pés no chão)
--   braco   graus do braço (ombro -> cotovelo) com a vertical, para a frente: 0 = solto do lado do tronco;
--           no Scott fica apoiado na almofada (mesmo valor de SCOTT_BRACO em src/server/Academia.luau)
--   fora    quanto o cotovelo fica afastado do tronco, escala 1
--   baixo, cima  graus que o cotovelo está dobrado embaixo (braço quase esticado) e lá em cima
--   apoiado true = o braço deita em cima da "Almofada" do aparelho (o ângulo sai dela)
--   giraInicio, giraFim  polegar do halter: 0 = para dentro, 0,5 = para a frente, 1 = para fora (palma para a frente)
--   preso   true = tenta tirar os halteres do rack e eles não saem (pesado demais)
-- PegarHalter e TentarHalter são o tirar do rack (src/server/Halteres.luau): só as fases de pegar.
type Rosca = {
	barra: boolean?,
	sentado: boolean?,
	braco: number,
	fora: number,
	baixo: number,
	cima: number,
	apoiado: boolean?,
	giraInicio: number?,
	giraFim: number?,
	preso: boolean?,
}
local ROSCAS: { [string]: Rosca } = {
	RoscaBarra = { barra = true, braco = 8, fora = 0.15, baixo = 15, cima = 135 },
	RoscaDireta = { sentado = true, braco = 0, fora = 0.35, baixo = 20, cima = 135, giraInicio = 0.5 },
	RoscaScott = { barra = true, sentado = true, apoiado = true, braco = 55, fora = 0.1, baixo = 25, cima = 120 },
	PegarHalter = { braco = 0, fora = 0.15, baixo = 15, cima = 15, giraInicio = 0.5, giraFim = 0.5 },
	TentarHalter = { braco = 0, fora = 0.15, baixo = 15, cima = 15, giraInicio = 0.5, giraFim = 0.5, preso = true },
}
local COXA = 0.3 -- sentado: da junta do quadril até a parte de baixo da coxa (encosta no assento), escala 1
local TORNOZELO = 0.23 -- da sola até a junta do tornozelo, escala 1
local RAIO_DO_BRACO = 0.32 -- Scott: metade da grossura do braço (fica em cima da almofada), escala 1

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
	lento: number?, -- ritmo da repetição, guardado quando ela começa (Dificuldade pode mudar no meio)
	proximaRep: number?, -- clique no meio de uma repetição: começa assim que ela acabar
	falhaInicio: number?, -- falhou (pesado demais ou sem estamina): tenta, não consegue e sai
	juntas: Juntas,
	barra: BasePart?,
	rack: CFrame?,
	alvoBarra: CFrame?,
	subirRack: number?, -- agachamento: quanto os ganchos sobem para ficar na altura do ombro de quem treina
	ganchos: { [BasePart]: CFrame }?, -- onde os ganchos estavam (voltam ao sair)
	conexoes: { RBXScriptConnection },
	-- rosca: o halter da mão esquerda (o da direita é "barra") e o assento
	assento: BasePart?,
	almofada: BasePart?, -- Scott: onde o braço deita
	segura: boolean?, -- os halteres já estão na mão (trazidos do rack)
	pilha: { { parte: BasePart, cf: CFrame } }?, -- Scott: as placas, de cima para baixo
	pino: BasePart?,
	halterEsquerdo: BasePart?,
	rackEsquerdo: CFrame?,
	alvoEsquerdo: CFrame?,
	medidas: any?, -- barra no chão e tatame: medidas do corpo
	chaoD0: number?, -- barra no chão: quanto o quadril desce para pegar a barra
	-- máquinas de pilha: os cabos (da polia até a peça que anda, da polia até a pilha, as pontas da corda) e
	-- como estavam; os pegadores parados (flexora); o eixo da alavanca e onde as mãos seguram nela
	cabos: { { parte: BasePart, cf: CFrame, tamanho: Vector3, tipo: string } }?,
	manopla: { [string]: BasePart }?,
	pivo: Vector3?,
	pegas: { [string]: Vector3 }?,
	maosAgora: { [string]: Vector3 }?,
	-- esteira: onde a passada está (0 a 1, cresce com a cadência), as faixas da lona e quanto a lona já andou
	fase: number?,
	ultimoT: number?,
	faixas: { { parte: BasePart, cf: CFrame } }?,
	lonaAndou: number?,
	lonaT: number?,
	execucao: any?, -- fase e efeitos (Execucao.luau)
	pedra: any?, -- pedra de Atlas: medidas, fase e efeitos (PedraAtlas.luau)
}

local ativos: { [Model]: Estado } = {}

local function suave(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Com o peso perto da força a repetição fica mais lenta (o servidor marca Dificuldade = peso / força)
local function ritmo(personagem: Model): (number, number)
	local d = personagem:GetAttribute("Dificuldade")
	return Pesos.dificuldade(if typeof(d) == "number" then d else 0)
end

-- O ritmo vale do começo ao fim da repetição: mudar o peso no meio (ou parado, depois dela) mudaria a duração dela
-- e a animação pularia para outra parte. O peso novo entra na próxima.
local function ritmoDaRep(estado: Estado): number
	return estado.lento or (ritmo(estado.personagem))
end

local function comecarRep(estado: Estado, quando: number)
	estado.repInicio = quando
	estado.lento = (ritmo(estado.personagem))
end

-- 0 = em cima (braços esticados / em pé), 1 = embaixo (barra no peito / agachado)
local function profundidade(estado: Estado, agora: number): number
	local falha = estado.falhaInicio
	if falha then
		-- FALHA: na rosca a barra mal sai de baixo; no supino e no agachamento ele desce com o peso e não
		-- consegue voltar (empurra, sobe um pouco, cai de novo), tremendo
		local t = agora - falha
		local esforco = 0.5 - 0.5 * math.cos(math.max(t - 0.9, 0) * 3.4)
		local tremor = 0.03 * math.noise(agora * 13, 0.3)
		if ROSCAS[estado.exercicio] then
			return math.clamp(0.2 * esforco + tremor, 0, 1)
		end
		if t < 0.9 then
			return suave(t / 0.9)
		end
		return math.clamp(1 - 0.22 * esforco + tremor, 0, 1)
	end
	return (Execucao.andamento(estado.exercicio, estado.tempos, ritmoDaRep(estado), agora - estado.repInicio))
end

-- balanço do esforço: rolar, inclinar (radianos) e atraso de um braço para o outro (Execucao.luau)
local function balanco(estado: Estado, agora: number, p: number): (number, number, number)
	return Execucao.balanco(estado, agora, ritmoDaRep(estado), p)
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
	-- eixo da dobra: perpendicular ao plano (raiz, alvo, polo). É o mesmo que d1 x d2 com o braço dobrado, mas
	-- continua certo com ele esticado (antes trocava para outra conta, de sinal contrário, e o braço girava)
	local n = q:Cross(u).Unit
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

-- onde a barra encaixa na mão (centro do vão entre o polegar e os dedos) e para que lado ela sai (o polegar), no
-- espaço da mão. Medido na malha do corpo "Man": o vão é aberto para baixo e atravessa a mão de frente para trás.
local function pegadaDe(mao: BasePart): (Vector3, Vector3)
	local centro, polegar = mao:GetAttribute("PegadaCentro"), mao:GetAttribute("PegadaPolegar")
	if typeof(centro) == "Vector3" and typeof(polegar) == "Vector3" then
		return centro, polegar
	end
	local s = if mao.Name == "RightHand" then 1 else -1
	return Vector3.new(-0.055 * s * mao.Size.X, -0.21 * mao.Size.Y, 0), -Vector3.zAxis
end

local function maoDe(j: Junta): BasePart?
	local obj = j.obj :: any
	return if obj:IsA("Motor6D") then obj.Part1 else (obj.Attachment1 and obj.Attachment1.Parent)
end

-- do pulso até o meio da pegada
local function atePegada(j: Junta): number
	local mao = maoDe(j)
	return if mao then ((pegadaDe(mao)) - j.c1.Position).Magnitude else j.c1.Position.Magnitude
end

-- o halter dentro da mão fechada: no centro da pegada, com o eixo na direção do polegar
local function naMao(mao: BasePart): CFrame
	local centro, polegar = pegadaDe(mao)
	local eixo = mao.CFrame:VectorToWorldSpace(polegar).Unit
	local outro = mao.CFrame.UpVector
	outro = (outro - eixo * outro:Dot(eixo)).Unit
	return CFrame.fromMatrix(mao.CFrame:PointToWorldSpace(centro), eixo, outro)
end

-- braço inteiro (ombro e cotovelo) até a mão segurar a barra no ponto "mao", com o cotovelo para "polo";
-- "peso" 0 = solto, 1 = segurando. "eixo" é a direção da barra (para a direita do personagem): com a mão
-- nova (que fecha), a barra encaixa dentro da mão fechada, com o polegar virado para o meio da barra.
local function braco(juntas: Juntas, tronco: CFrame, lado: string, mao: Vector3, polo: Vector3, peso: number, eixo: Vector3?)
	local nomes = { lado .. "UpperArm", lado .. "LowerArm", lado .. "Hand" }
	local jb, jc = juntas[lado .. "LowerArm"], juntas[lado .. "Hand"]
	local maoParte = if jc then maoDe(jc) else nil
	local centro: Vector3?, polegar: Vector3? = nil, nil
	if maoParte then
		centro, polegar = pegadaDe(maoParte)
	end
	local personagem = maoParte and maoParte.Parent :: Model?
	-- indo pegar (peso < 1): a MÃO anda em linha reta de onde ela fica com o braço solto até a barra, e o braço
	-- é calculado inteiro para esse ponto. Misturar as rotações (solto -> segurando) cruzava os braços na frente
	-- do corpo no meio do caminho (a mão direita passava para o lado esquerdo).
	local ja = juntas[nomes[1]]
	if peso < 1 and ja and jb and jc then
		local solta = (tronco * ja.c0 * ja.c1:Inverse() * jb.c0 * jb.c1:Inverse() * jc.c0 * jc.c1:Inverse()).Position
		mao = solta:Lerp(mao, peso)
	end
	local tOmbro, tCotovelo, cfAntebraco = cadeia(juntas, tronco, nomes, mao, polo, Vector3.xAxis, true)
	if not tOmbro or not tCotovelo then
		return
	end
	if not eixo or not jb or not jc or not centro or not polegar or not cfAntebraco then
		-- sem eixo (anilhas na barriga): o centro da mão vai no ponto
		por(juntas, nomes[1], tOmbro)
		por(juntas, nomes[2], tCotovelo)
		por(juntas, nomes[3], CFrame.identity)
		return
	end
	-- mão girada: polegar para o meio da barra e o punho virado para o lado do cotovelo
	local s = if lado == "Right" then 1 else -1
	local cotovelo = (cfAntebraco * jb.c1).Position
	local A = -eixo.Unit * s
	-- pulso reto: o eixo da mão (o Y dela, paralelo ao antebraço em pé) segue o antebraço. Usar a linha da
	-- pegada até o pulso (a pegada fica na palma, fora desse eixo) dobrava o pulso e a mão parecia sair do
	-- antebraço, pior no corpo grande.
	local paraPulso = (Vector3.yAxis - polegar * polegar.Y).Unit
	-- a direção do antebraço depende de onde o pulso fica, que depende do giro da mão: duas passadas
	local ate = cotovelo - mao
	local maoCF = CFrame.identity
	local tA: CFrame?, tB: CFrame?, cfB: CFrame? = nil, nil, nil
	for _ = 1, 2 do
		local paraCotovelo = (ate - A * ate:Dot(A)).Unit
		local giroMao = CFrame.fromMatrix(Vector3.zero, A, paraCotovelo)
			* CFrame.fromMatrix(Vector3.zero, polegar, paraPulso):Inverse()
		maoCF = CFrame.new(mao - giroMao:VectorToWorldSpace(centro)) * giroMao
		local pulso = (maoCF * jc.c1).Position
		tA, tB, cfB = cadeia(juntas, tronco, nomes, pulso, polo, Vector3.xAxis, false)
		if not tA or not tB or not cfB then
			return
		end
		ate = (cfB * jb.c1).Position - pulso -- do pulso até o cotovelo de verdade
	end
	if not tA or not tB or not cfB then
		return
	end
	-- a torção fica no antebraço (como no braço de verdade, que gira o antebraço inteiro), não no pulso:
	-- gira o antebraço em volta do próprio eixo até a mão só dobrar no pulso. Sem isso a base da mão ficava
	-- atravessada no fim do antebraço e parecia sair dele.
	local cotoveloJ, pulsoJ = (cfB * jb.c1).Position, (cfB * jc.c0).Position
	local eixoAnte = (pulsoJ - cotoveloJ).Unit
	local function noPlano(v: Vector3): Vector3
		return (v - eixoAnte * v:Dot(eixoAnte)).Unit
	end
	local semTorcer = noPlano((cfB * jc.c0 * jc.c1:Inverse()).RightVector) -- mão reta com o antebraço
	local querida = noPlano(maoCF.RightVector)
	local torcao = math.atan2(semTorcer:Cross(querida):Dot(eixoAnte), semTorcer:Dot(querida)) * peso
	if ja and torcao == torcao then -- (NaN se a mão ficar de lado com o antebraço: deixa como está)
		cfB = CFrame.new(cotoveloJ) * CFrame.fromAxisAngle(eixoAnte, torcao) * CFrame.new(-cotoveloJ) * cfB
		local cfA = tronco * ja.c0 * tA * ja.c1:Inverse()
		tB = (cfA * jb.c0):Inverse() * cfB * jb.c1
	end
	-- só o giro: se a barra estiver longe demais, a mão fica na ponta do braço (não sai do pulso para alcançar)
	local tMao = ((cfB * jc.c0):Inverse() * maoCF * jc.c1).Rotation
	por(juntas, nomes[1], tA)
	por(juntas, nomes[2], tB)
	por(juntas, nomes[3], CFrame.identity:Lerp(tMao, peso)) -- o punho gira aos poucos para a pegada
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

-- O par de halteres do rack que está com o personagem (atributo ParHalter, ou ParTentado enquanto ele tenta)
local function parDe(personagem: Model, atributo: string?): Model?
	local nome = personagem:GetAttribute(atributo or "ParHalter")
	if not atributo and not nome then
		nome = personagem:GetAttribute("ParTentado")
	end
	local academia = Workspace:FindFirstChild("Academia")
	local rack = academia and academia:FindFirstChild("RackHalteres")
	local pares = rack and rack:FindFirstChild("Pares")
	local par = if typeof(nome) == "string" and pares then pares:FindFirstChild(nome) else nil
	return if par and par:IsA("Model") then par else nil
end

local function parte(pai: Instance?, nome: string): BasePart?
	local p = pai and pai:FindFirstChild(nome)
	return if p and p:IsA("BasePart") then p else nil
end

local function numero(personagem: Model, nome: string): number
	local v = personagem:GetAttribute(nome)
	return if typeof(v) == "number" then v else 0
end

-- Scott: as placas de cima até a do pino sobem "sobe" studs, e o pino junto
local function moverPilha(estado: Estado, sobe: number)
	local pilha, pino = estado.pilha, estado.pino
	local config = Pesos.EXERCICIOS[estado.exercicio]
	if not pilha or not pino or not config then
		return
	end
	local peso = estado.personagem:GetAttribute("Peso")
	local n = math.clamp(math.round((if typeof(peso) == "number" then peso else config.padrao) / config.passo), 1, #pilha)
	for k, placa in pilha do
		placa.parte.CFrame = placa.cf + Vector3.yAxis * (if k <= n then sobe else 0)
	end
	-- o mesmo lugar que Academia.mostrarPeso põe o pino (espetado na frente da placa n)
	pino.CFrame = pilha[n].cf * CFrame.new(0, sobe, -0.5) * CFrame.Angles(0, math.pi / 2, 0)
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
	if estado.pedra then
		PedraAtlas.parar(estado)
	end
	Execucao.parar(estado)
	-- a barra volta para o suporte (os halteres do rack que ficam na mão continuam com ele)
	if personagem.Parent == nil or not personagem:GetAttribute("ParHalter") then
		if estado.barra and estado.rack then
			estado.barra.CFrame = estado.rack
		end
		if estado.halterEsquerdo and estado.rackEsquerdo then
			estado.halterEsquerdo.CFrame = estado.rackEsquerdo
		end
	end
	moverPilha(estado, 0)
	for _, c in estado.cabos or {} do
		c.parte.Size = c.tamanho
		c.parte.CFrame = c.cf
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
	-- as peças: no modelo do aparelho (atributo Aparelho) ou, com halteres do rack, o par que ele pegou
	local academia = Workspace:FindFirstChild("Academia")
	local nomeAparelho = personagem:GetAttribute("Aparelho")
	local aparelho = academia and academia:FindFirstChild(if typeof(nomeAparelho) == "string" then nomeAparelho else exercicio)
	local par = parDe(personagem)
	local barra = parte(par or aparelho, if par then "Direito" else "Barra") or parte(aparelho, "Lona")
	local esquerdo = parte(par or aparelho, if par then "Esquerdo" else "BarraEsquerda")
	-- o lugar de onde sai (e para onde volta): os halteres do rack voltam para o lugar deles no rack
	local function lugar(p: BasePart?): CFrame?
		local cf = p and p:GetAttribute("Lugar")
		return if typeof(cf) == "CFrame" then cf elseif p then p.CFrame else nil
	end
	local estado: Estado = {
		personagem = personagem,
		exercicio = exercicio,
		tempos = TemposBarra[exercicio],
		inicio = os.clock(),
		repInicio = -math.huge,
		proximaRep = nil,
		juntas = juntasDe(personagem),
		barra = barra,
		rack = lugar(barra),
		alvoBarra = nil,
		conexoes = {},
		halterEsquerdo = esquerdo,
		rackEsquerdo = lugar(esquerdo),
		assento = parte(aparelho, "Assento"),
		almofada = parte(aparelho, "Almofada"),
		segura = par ~= nil and exercicio ~= "PegarHalter" and exercicio ~= "TentarHalter",
	}
	local pilha = aparelho and aparelho:FindFirstChild("Pilha")
	local pino = aparelho and aparelho:FindFirstChild("Pino")
	if pilha and pino and pino:IsA("BasePart") then
		estado.pilha = {}
		estado.pino = pino
		for k = 1, #pilha:GetChildren() do
			local placa = pilha:FindFirstChild("Placa" .. k)
			if placa and placa:IsA("BasePart") then
				table.insert(estado.pilha :: any, { parte = placa, cf = placa.CFrame })
			end
		end
	end
	local faixas = aparelho and aparelho:FindFirstChild("Faixas")
	if faixas then
		estado.faixas = {}
		for _, f in faixas:GetChildren() do
			if f:IsA("BasePart") then
				table.insert(estado.faixas :: any, { parte = f, cf = f.CFrame })
			end
		end
	end
	if aparelho then
		local cabos = {}
		for _, c in aparelho:GetChildren() do
			if c:IsA("BasePart") and (c.Name == "CaboMovel" or c.Name == "CaboPilha" or c.Name == "Corda") then
				table.insert(cabos, { parte = c, cf = c.CFrame, tamanho = c.Size, tipo = c.Name })
			end
		end
		estado.cabos = cabos
	end
	local pivo = barra and barra:GetAttribute("Pivo")
	if typeof(pivo) == "Vector3" and barra then
		estado.pivo = pivo
		local d, e = barra:GetAttribute("PegaDireita"), barra:GetAttribute("PegaEsquerda")
		if typeof(d) == "Vector3" and typeof(e) == "Vector3" then
			estado.pegas = { Right = d, Left = e }
		end
	end
	local md, me = parte(aparelho, "ManoplaDireita"), parte(aparelho, "ManoplaEsquerda")
	if md and me then
		estado.manopla = { Right = md, Left = me }
	end
	ativos[personagem] = estado
	-- (os rivais das provas guardam UltimaRep e Falhou no próprio modelo)
	local dono: Instance? = Players:GetPlayerFromCharacter(personagem) or (if personagem:HasTag("Rival") then personagem else nil)
	if dono then
		table.insert(estado.conexoes, dono:GetAttributeChangedSignal("Falhou"):Connect(function()
			local valor = dono:GetAttribute("Falhou")
			if typeof(valor) == "string" and string.sub(valor, 1, #exercicio + 1) == exercicio .. ":" then
				estado.falhaInicio = os.clock()
				estado.proximaRep = nil
			end
		end))
		table.insert(estado.conexoes, dono:GetAttributeChangedSignal("UltimaRep"):Connect(function()
			local valor = dono:GetAttribute("UltimaRep")
			if typeof(valor) == "string" and string.sub(valor, 1, #exercicio + 1) == exercicio .. ":" then
				local agora = os.clock()
				local pronto = estado.inicio + estado.tempos.PRONTO
				local fimDaAtual = estado.repInicio + estado.tempos.REPETICAO * ritmoDaRep(estado)
				if agora < fimDaAtual then
					estado.proximaRep = fimDaAtual -- termina a atual e já começa a próxima
				else
					comecarRep(estado, math.max(agora, pronto))
				end
			end
		end))
	end
end

-- o meu personagem anda uns passos para trás, devagar e de frente para o rack (se o jogador andar, ele assume)
local function passosParaTras(personagem: Model)
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not raiz then
		return
	end
	-- o servidor solta a raiz junto com o fim do PegarHalter, mas pode chegar um pouco depois do atributo
	local limite = os.clock() + 1
	while raiz.Anchored and os.clock() < limite do
		task.wait()
	end
	local velocidade = humanoid.WalkSpeed
	humanoid.AutoRotate = false
	humanoid.WalkSpeed = 4 -- passinhos
	humanoid:MoveTo(raiz.Position - raiz.CFrame.LookVector * 2.5 * personagem:GetScale())
	local fim = os.clock() + 1.2
	while os.clock() < fim and personagem.Parent and humanoid.MoveDirection.Magnitude > 0 or os.clock() < fim - 1.1 do
		task.wait()
	end
	humanoid:Move(Vector3.zero, false)
	humanoid.AutoRotate = true
	if humanoid.WalkSpeed == 4 then
		humanoid.WalkSpeed = velocidade -- a do servidor (mais devagar com halter pesado)
	end
end

local function vigiar(personagem: Model)
	local function conferir()
		local exercicio = personagem:GetAttribute("Exercicio")
		local estado = ativos[personagem]
		if estado and estado.exercicio ~= exercicio then
			parar(personagem)
			-- acabou de tirar os halteres do rack: dá uns passos para trás
			if estado.exercicio == "PegarHalter" and exercicio == nil and personagem == Players.LocalPlayer.Character and personagem:GetAttribute("ParHalter") then
				task.spawn(passosParaTras, personagem)
			end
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

	-- comprimento do braço até o centro da mão (para saber a altura com os braços esticados)
	local jc, jp = juntas.RightLowerArm, juntas.RightHand
	local umero, antebraco = 1.1 * escala, 1.1 * escala
	if jc and jp then
		umero = (jc.c0.Position - jod.c1.Position).Magnitude
		antebraco = (jp.c0.Position - jc.c1.Position).Magnitude + atePegada(jp)
	end
	local alcance = umero + antebraco
	-- pegada: cada mão logo acima do cotovelo quando o braço está alinhado com o peito (antebraço reto, como o
	-- halter na rosca). Sai do corpo dele: ombros mais largos ou braço maior abrem a pegada sozinhos.
	local paraOsPes = DESCE_PARA_OS_PES * escala
	local aberto = math.sqrt(math.max(umero * umero - paraOsPes * paraOsPes, 0))
	local pegada = (ombroD - meioOmbros).Magnitude + aberto
	local peito = (PEITO + PEITO_MUSCULO * math.min(numero(personagem, "M_PeitoralEsternal"), 1)) * escala
	-- a barra fica em cima do meio do peito (um pouco abaixo da linha dos ombros). Embaixo para quando o braço
	-- fica alinhado com o peito (cotovelo na altura do ombro, sem descer mais); nunca abaixo do peito
	local noPeito = CFrame.new(meioOmbros - cima * paraOsPes + frente * math.max(antebraco, peito)) * rack.Rotation
	-- em cima: reto em cima do lugar do peito (a barra só desce e sobe, sem ir para a frente), braço quase esticado
	local alturaEmCima = math.sqrt(math.max((alcance * ESTICADO) ^ 2 - aberto * aberto - paraOsPes * paraOsPes, 0.25))
	local emCima = CFrame.new(meioOmbros - cima * paraOsPes + frente * alturaEmCima) * rack.Rotation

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
		local p = profundidade(estado, agora)
		barra = emCima:Lerp(noPeito, p) * CFrame.fromAxisAngle(rack:VectorToObjectSpace(cima), (balanco(estado, agora, 1 - p)))
	end
	estado.alvoBarra = barra
	eixo = if barra.RightVector:Dot(eixo) < 0 then -barra.RightVector else barra.RightVector -- a mão acompanha a barra inclinada

	-- braços: cotovelos para os lados, um pouco para os pés e para o chão
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		braco(juntas, tronco, lado, barra.Position + eixo * pegada * s, direita * s - cima * 0.6, pesoBraco, eixo)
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

-- perna inteira até o tornozelo ficar em "tornozelo" e o pé em "peAlvo", com o joelho para "polo"
local function plantarPe(juntas: Juntas, quadril: CFrame, lado: string, tornozelo: Vector3, peAlvo: CFrame, polo: Vector3)
	local jp = juntas[lado .. "Foot"]
	local tCoxa, tJoelho, canela = cadeia(juntas, quadril, { lado .. "UpperLeg", lado .. "LowerLeg", lado .. "Foot" },
		tornozelo, polo, -Vector3.xAxis, false)
	if jp and tCoxa and tJoelho and canela then
		por(juntas, lado .. "UpperLeg", tCoxa)
		por(juntas, lado .. "LowerLeg", tJoelho)
		por(juntas, lado .. "Foot", (canela * jp.c0):Inverse() * peAlvo * jp.c1)
	end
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
	-- DESENVOLVIMENTO COM BARRA: o mesmo rack, mas a barra sai dos ganchos apoiada na frente dos ombros (em cima
	-- das clavículas, cotovelos um pouco para a frente); a repetição empurra a barra reto para cima, a cabeça
	-- vai um pouco para trás para a barra passar e depois volta para baixo dela, braços travados lá em cima
	local press = estado.exercicio == "DesenvolvimentoBarra"
	local empurra = 0 -- 0 = barra nos ombros, 1 = em cima da cabeça
	if t < tempos.PEGAR + tempos.SEGURAR then
		pesoBraco = suave(t / tempos.PEGAR)
		assentar, andamento = 0, 0
	elseif t < tempos.PRONTO then
		local u = (t - tempos.PEGAR - tempos.SEGURAR) / tempos.TIRAR
		assentar = suave(u / ASSENTAR)
		andamento = math.clamp((u - ASSENTAR) / (1 - ASSENTAR), 0, 1)
	elseif press then
		empurra = profundidade(estado, agora)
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
	local ut = personagem:FindFirstChild("UpperTorso") :: BasePart?
	local jOmbro = juntas.RightUpperArm
	-- DESENVOLVIMENTO: barra apoiada no alto do peito (na altura das clavículas), pegada um pouco mais aberta que
	-- os ombros: vista de frente, a mão fica bem em cima do cotovelo (antebraço em pé); de lado o cotovelo fica um
	-- pouco à frente da barra. (Antebraço em pé também de lado não dá: o antebraço do boneco com a mão é maior que
	-- o braço, e a barra iria parar na frente do rosto.)
	local meiaPegada = 0
	if press and jOmbro then
		local cabeca = personagem:FindFirstChild("Head") :: BasePart?
		local peito = (if ut then ut.Size.Z / 2 else 0.5 * escala) + 0.12 * escala
		-- e na frente do rosto (a cabeça do boneco é grande e vai para a frente): daí ela sobe reto sem bater
		local rosto = if cabeca and ut then (cabeca.Position - ut.Position):Dot(ut.CFrame.LookVector) + cabeca.Size.Z / 2 + 0.12 * escala else 0
		local o = jOmbro.c0.Position
		meiaPegada = math.abs(o.X) + 0.3 * escala
		local zb = math.max(peito, rosto)
		-- altura em que o antebraço fica em pé (cotovelo bem embaixo da mão, a um braço do ombro), sem passar do
		-- queixo: a mão sobe até a altura do ombro + antebraço - o quanto o cotovelo consegue descer
		local jCot, jMao = juntas.RightLowerArm, juntas.RightHand
		local yb = o.Y + 0.25 * escala
		if jCot and jMao then
			local umero = (jCot.c0.Position - jOmbro.c1.Position).Magnitude
			local antebraco = (jMao.c0.Position - jCot.c1.Position).Magnitude + atePegada(jMao)
			local dz, dx = zb + o.Z, 0.3 * escala
			local desce = math.sqrt(math.max(umero * umero * 0.97 - dz * dz - dx * dx, 0.01))
			yb = math.clamp(o.Y + antebraco - desce, o.Y, o.Y + 0.42 * escala)
		end
		naCostas = Vector3.new(0, yb, -zb) -- alto do peito, embaixo do queixo
	end
	local PRESS_INCLINA = 10 -- graus: peito um pouco para trás com a barra nos ombros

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
	local rolar, inclinar = balanco(estado, agora, if press then empurra else p)
	local rolarCorpo = if press then 0 else rolar
	local tRaiz = base * CFrame.new(0, -QUADRIL_DESCE * perna * p - abaixar, 0) * CFrame.Angles(-math.rad(INCLINA) * p + inclinar, 0, rolarCorpo)
	local fugiu = barraCom(tRaiz) - emPe
	tRaiz = CFrame.new(cfRaiz:VectorToObjectSpace(-(fugiu - cima * fugiu:Dot(cima)))) * tRaiz
	por(juntas, "LowerTorso", tRaiz)
	-- desenvolvimento: com a barra no peito ele inclina o peito um pouco para trás (a cabeça fica parada no tronco)
	local tCintura = if press then CFrame.Angles(math.rad(PRESS_INCLINA) * assentar, 0, 0) else CFrame.identity
	por(juntas, "UpperTorso", tCintura)
	girar(juntas, "Head", INCLINA * 0.6 * p, 0) -- olhando para a frente
	local quadril, tronco = troncoDe(juntas, cfRaiz, tRaiz)
	if not quadril or not tronco then
		return
	end
	tronco = filho(quadril, juntas.UpperTorso :: any, tCintura)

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
			plantarPe(juntas, quadril, lado, tornozelo, peAlvo, frente + direita * s * JOELHOS_PARA_FORA)
		end
	end

	-- barra: nos ganchos, depois nas costas (sempre reta, na horizontal)
	local inclinada = CFrame.fromAxisAngle(cfRaiz.LookVector, -rolar) * rack.Rotation -- um lado sobe antes do outro
	local nasCostas = CFrame.new((tronco * CFrame.new(naCostas)).Position) * inclinada
	local barra = rack:Lerp(nasCostas, assentar)
	local pegadaPress = 0
	if press then
		local jd, je = juntas.RightUpperArm, juntas.LeftUpperArm
		local od = if jd then (tronco * jd.c0).Position else tronco.Position
		local oe = if je then (tronco * je.c0).Position else tronco.Position
		local ombros = (od + oe) / 2
		pegadaPress = meiaPegada
		if empurra > 0 then
			local jc, jm = juntas.RightLowerArm, juntas.RightHand
			local alcance = if jd and jc and jm then (jc.c0.Position - jd.c1.Position).Magnitude + (jm.c0.Position - jc.c1.Position).Magnitude + atePegada(jm) else 2 * escala
			-- sobe reto (na vertical) do peito até os braços esticarem em cima
			local lado = math.max(meiaPegada - (od - ombros).Magnitude, 0)
			local naFrente = (nasCostas.Position - ombros):Dot(frente)
			local altura = math.sqrt(math.max((alcance * 0.97) ^ 2 - lado * lado - naFrente * naFrente, 0.01))
			local emCima = nasCostas.Position + cima * (ombros + cima * altura - nasCostas.Position):Dot(cima)
			barra = CFrame.new(nasCostas.Position:Lerp(emCima, empurra)) * inclinada
		end
	end
	estado.alvoBarra = barra

	-- braços: mãos na barra, cotovelos para baixo e um pouco para trás
	local eixo = barra.RightVector
	if eixo:Dot(direita) < 0 then
		eixo = -eixo
	end
	local ombro = numero(personagem, "PeleOmbro")
	local pegada = PEGADA_AGACHAMENTO * escala + ombro * ABRE_COM_OMBRO
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		if press then
			-- pegando: cotovelos para fora (nunca na linha do braço, senão ele gira); nos ombros: para baixo e um
			-- pouco para a frente; em cima: para os lados
			local fora = direita * s
			-- com a barra no peito: cotovelo embaixo da mão; subindo, o braço só estica (sem abrir para os lados)
			-- cotovelo apontado para o ponto bem embaixo da mão: o antebraço fica em pé
			local jo, jc2, jm2 = juntas[lado .. "UpperArm"], juntas[lado .. "LowerArm"], juntas[lado .. "Hand"]
			local noPeito = -tronco.UpVector + tronco.LookVector * 0.6 + fora * 0.3
			if jo and jc2 and jm2 then
				local antebraco = (jm2.c0.Position - jc2.c1.Position).Magnitude + atePegada(jm2)
				local maoP = barra.Position + eixo * pegadaPress * s
				noPeito = (maoP - cima * antebraco) - (tronco * jo.c0).Position
			end
			local polo = (fora - frente * 0.2):Lerp(noPeito, assentar) -- subindo, o cotovelo continua no mesmo plano (não abre)
			braco(juntas, tronco, lado, barra.Position + eixo * pegadaPress * s, polo, pesoBraco, eixo)
		else
			braco(juntas, tronco, lado, barra.Position + eixo * pegada * s, -cima - frente * 0.4 + direita * s * (0.3 + ombro * 2), pesoBraco, eixo)
		end
	end
end

-- ------------------------------------------------------------------------------------------------ rosca
-- Sentado no "Assento" (com o tronco reto, inclinado ou deitado no encosto): o quadril vai para cima do assento
-- e os pés para o chão, na frente. Devolve o Transform da junta da raiz (para calcular o tronco).
local function sentar(estado: Estado, cfRaiz: CFrame, escala: number): CFrame
	local juntas = estado.juntas
	local assento = estado.assento
	local jRaiz, jd, je = juntas.LowerTorso, juntas.RightUpperLeg, juntas.LeftUpperLeg
	if not assento or not jRaiz or not jd or not je then
		return CFrame.identity
	end
	local quadrilEmPe = filho(cfRaiz, jRaiz, CFrame.identity)
	local meio = quadrilEmPe * ((jd.c0.Position + je.c0.Position) / 2)
	local topo = assento.Position.Y + assento.Size.Y / 2
	-- da junta do quadril até a parte de baixo da coxa: metade da grossura da coxa (cresce com o músculo)
	local coxa = estado.personagem:FindFirstChild("RightUpperLeg") :: BasePart?
	local altura = math.max(COXA * escala, if coxa then coxa.Size.Z / 2 else 0)
	local alvo = Vector3.new(assento.Position.X, topo + altura, assento.Position.Z)
	local tRaiz = CFrame.new((cfRaiz * jRaiz.c0):VectorToObjectSpace(alvo - meio))
	por(juntas, "LowerTorso", tRaiz)
	local quadril = filho(cfRaiz, jRaiz, tRaiz)
	-- para onde ficam os pés, no chão: o lado oposto ao da cabeça
	local f = cfRaiz.LookVector - cfRaiz.UpVector
	f = Vector3.new(f.X, 0, f.Z).Unit
	-- o pé fica reto no chão: a pose do pé em pé, girada como se estivesse em pé olhando para "f"
	local giro = CFrame.lookAlong(Vector3.zero, f) * cfRaiz.Rotation:Inverse()
	local filtro = RaycastParams.new()
	filtro.FilterType = Enum.RaycastFilterType.Exclude
	filtro.FilterDescendantsInstances = { estado.personagem, estado.barra, estado.halterEsquerdo } :: { Instance }
	for _, lado in { "Right", "Left" } do
		local jc, jj, jp = juntas[lado .. "UpperLeg"], juntas[lado .. "LowerLeg"], juntas[lado .. "Foot"]
		if jc and jj and jp then
			local canelaEmPe = filho(filho(quadrilEmPe, jc, CFrame.identity), jj, CFrame.identity)
			local tornozeloEmPe = (canelaEmPe * jp.c0).Position
			local joelho = (quadril * jc.c0).Position + f * (jj.c0.Position - jc.c1.Position).Magnitude
			local acerto = Workspace:Raycast(Vector3.new(joelho.X, topo, joelho.Z), Vector3.new(0, -10, 0), filtro)
			local chao = if acerto then acerto.Position.Y else topo - 1.4
			local tornozelo = Vector3.new(joelho.X, chao + TORNOZELO * escala, joelho.Z)
			local peAlvo = CFrame.new(tornozelo) * giro * (CFrame.new(-tornozeloEmPe) * filho(canelaEmPe, jp, CFrame.identity))
			plantarPe(juntas, quadril, lado, tornozelo, peAlvo, f + Vector3.yAxis * 0.5)
		end
	end
	return tRaiz
end

-- medidas do corpo (guardadas na primeira vez)
type Medidas = { escala: number, perna: number, alcance: number, frenteCoxa: number, foraCoxa: number, peito: number, ombroY: number, largura: number }
local function medidas(estado: Estado): Medidas?
	if estado.medidas then
		return estado.medidas
	end
	local personagem, juntas = estado.personagem, estado.juntas
	local escala = personagem:GetScale()
	local jcx, jjo, jpe = juntas.RightUpperLeg, juntas.RightLowerLeg, juntas.RightFoot
	local jod, jcd, jmd = juntas.RightUpperArm, juntas.RightLowerArm, juntas.RightHand
	if not jcx or not jjo or not jpe or not jod or not jcd or not jmd then
		return nil
	end
	local coxa = personagem:FindFirstChild("RightUpperLeg") :: BasePart?
	local ut = personagem:FindFirstChild("UpperTorso") :: BasePart?
	local m: Medidas = {
		escala = escala,
		perna = (jjo.c0.Position - jcx.c1.Position).Magnitude + (jpe.c0.Position - jjo.c1.Position).Magnitude,
		alcance = (jcd.c0.Position - jod.c1.Position).Magnitude + (jmd.c0.Position - jcd.c1.Position).Magnitude + atePegada(jmd),
		frenteCoxa = (if coxa then coxa.Size.Z / 2 else 0.4 * escala) + 0.12 * escala,
		foraCoxa = math.abs(jcx.c0.Position.X) + (if coxa then coxa.Size.X / 2 else 0.5 * escala),
		peito = if ut then ut.Size.Z / 2 else 0.5 * escala,
		ombroY = jod.c0.Position.Y,
		largura = math.abs(jod.c0.Position.X),
	}
	estado.medidas = m
	return m
end

local function posarRosca(estado: Estado, agora: number, raiz: BasePart)
	local personagem = estado.personagem
	local juntas = estado.juntas
	local tempos = estado.tempos
	local v = ROSCAS[estado.exercicio]
	for _, j in juntas do
		j.obj.Transform = CFrame.identity -- parado; só os braços (e, sentado, as pernas) se mexem
	end
	local escala = personagem:GetScale()
	local cfRaiz = raiz.CFrame
	local cima, frente, direita = cfRaiz.UpVector, cfRaiz.LookVector, cfRaiz.RightVector
	local tRaiz = if v.sentado then sentar(estado, cfRaiz, escala) else CFrame.identity
	local t = agora - estado.inicio
	local p = if t < tempos.PRONTO then 0 else profundidade(estado, agora)
	local rolar, _, atraso = balanco(estado, agora, p)
	local quadril, tronco = troncoDe(juntas, cfRaiz, tRaiz)
	if quadril and not v.apoiado and juntas.UpperTorso then
		-- pesado: o tronco ajuda um pouco, indo para trás no meio da subida
		local tCintura = CFrame.Angles(math.rad(6) * Execucao.carga(ritmoDaRep(estado)) * math.sin(math.pi * p), 0, rolar * 0.5)
		por(juntas, "UpperTorso", tCintura)
		tronco = filho(quadril, juntas.UpperTorso, tCintura)
	end
	local jod, joe, jcd, jmd = juntas.RightUpperArm, juntas.LeftUpperArm, juntas.RightLowerArm, juntas.RightHand
	if not tronco or not jod or not joe or not jcd or not jmd then
		return
	end
	local umero = (jcd.c0.Position - jod.c1.Position).Magnitude
	local antebraco = (jmd.c0.Position - jcd.c1.Position).Magnitude + atePegada(jmd)

	local a = math.rad(v.braco)
	local almofada = estado.almofada
	if v.apoiado and almofada then
		-- braço deitado em cima da almofada: o cotovelo fica no plano de cima dela (mais a grossura do braço)
		local n = almofada.CFrame.UpVector
		local plano = almofada.Position + n * (almofada.Size.Y / 2 + RAIO_DO_BRACO * escala)
		local ombros = ((tronco * jod.c0).Position + (tronco * joe.c0).Position) / 2
		local b = math.atan2(n:Dot(cima), n:Dot(frente)) -- inclinação da almofada
		a = b + math.asin(math.clamp(-(ombros - plano):Dot(n) / umero, -1, 1))
	end
	local umeroDir = frente * math.sin(a) - cima * math.cos(a) -- ombro -> cotovelo
	local dobraDir = frente * math.cos(a) + cima * math.sin(a) -- para onde o antebraço sobe
	local baixo = v.baixo
	local m = medidas(estado)
	if v.barra and not v.apoiado and m then
		-- embaixo a barra encosta na frente das coxas (sem entrar no quadril)
		local falta = (m.frenteCoxa + 0.12 * escala - umero * math.sin(a)) / antebraco
		baixo = math.max(baixo, math.deg(math.asin(math.clamp(falta, 0, 0.9)) - a))
	end
	-- a direção do antebraço; pesado, um braço vai um pouco na frente do outro (e a barra inclina junto)
	local function antebracoEm(q: number): Vector3
		local angulo = math.rad(baixo + (v.cima - baixo) * math.clamp(q, 0, 1))
		return umeroDir * math.cos(angulo) + dobraDir * math.sin(angulo)
	end
	local antebracoDir = antebracoEm(p)
	-- onde cada mão fica nesta hora da repetição: cotovelo parado, o antebraço gira em volta dele
	local noLado: { [string]: Vector3 } = {}
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local jo = juntas[lado .. "UpperArm"]
		local cotovelo = (tronco * jo.c0).Position + umeroDir * umero + direita * s * v.fora * escala
		noLado[lado] = cotovelo + antebracoEm(p + atraso * s) * antebraco
	end
	local meia = (noLado.Right - noLado.Left):Dot(direita) / 2 -- barra: metade da distância entre as mãos

	-- fases: pegar parado -> segurar -> trazer até o lugar de começar -> repetições. Com os halteres já na
	-- mão (trazidos do rack) não tem o que pegar: as mãos já estão neles.
	local pegando = not estado.segura and t < tempos.PEGAR + tempos.SEGURAR
	local trazer = if pegando then 0 elseif t < tempos.PRONTO then suave((t - tempos.PEGAR - tempos.SEGURAR) / tempos.TIRAR) else 1
	local peso = if pegando then suave(t / tempos.PEGAR) else 1
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local rack = if v.barra or lado == "Right" then estado.rack else estado.rackEsquerdo
		if not rack then
			continue
		end
		local inicio = if estado.segura then noLado[lado] elseif v.barra then rack.Position + direita * s * meia else rack.Position
		local mao = inicio:Lerp(noLado[lado], trazer)
		if v.preso then
			-- pesado demais: puxa, treme e o halter não sai do lugar
			mao = rack.Position + cima * 0.05 * trazer * (1 + math.noise(agora * 13, s))
		end
		-- polegar: de dentro (gira 0) passando pela frente (0,5) até fora (1, palma para a frente)
		local gi, gf = v.giraInicio or 0, v.giraFim or 1
		local gira = if v.barra then 1 else gi + (gf - gi) * trazer
		local polegar = -direita * s * math.cos(math.pi * gira) + frente * math.sin(math.pi * gira)
		braco(juntas, tronco, lado, mao, umeroDir - dobraDir * 0.5 + direita * s * 0.3, peso, -polegar * s)
		if not v.barra then
			local noRack = (pegando and not estado.segura) or v.preso
			local halter = if noRack then rack else CFrame.fromMatrix(mao, polegar, cima)
			if lado == "Right" then
				estado.alvoBarra = halter
			else
				estado.alvoEsquerdo = halter
			end
		end
	end
	if v.barra and estado.rack then
		-- a barra no meio das mãos, com o "para cima" dela na direção do antebraço (a alavanca do Scott
		-- aponta para o cotovelo)
		local naMao = CFrame.fromMatrix((noLado.Right + noLado.Left) / 2, (noLado.Right - noLado.Left).Unit, antebracoDir)
		estado.alvoBarra = if pegando then estado.rack else estado.rack:Lerp(naMao, trazer)
	end
end

-- Supino com halteres no banco ajustável (reto ou inclinado): deitado no encosto, os halteres sobem do lado do
-- peito até os braços esticarem em cima dos ombros
local function posarSupinoHalteres(estado: Estado, agora: number, raiz: BasePart)
	local personagem = estado.personagem
	local juntas = estado.juntas
	local tempos = estado.tempos
	for _, j in juntas do
		j.obj.Transform = CFrame.identity
	end
	local escala = personagem:GetScale()
	local cfRaiz = raiz.CFrame
	local cima, frente, direita = cfRaiz.UpVector, cfRaiz.LookVector, cfRaiz.RightVector -- frente = para fora do peito
	local _, tronco = troncoDe(juntas, cfRaiz, sentar(estado, cfRaiz, escala))
	local jod, jcd, jmd = juntas.RightUpperArm, juntas.RightLowerArm, juntas.RightHand
	if not tronco or not jod or not jcd or not jmd then
		return
	end
	local umero = (jcd.c0.Position - jod.c1.Position).Magnitude
	local antebraco = (jmd.c0.Position - jcd.c1.Position).Magnitude + atePegada(jmd)
	local alcance = umero + antebraco
	local t = agora - estado.inicio
	local trazer = if t < tempos.PRONTO then suave((t - tempos.PEGAR - tempos.SEGURAR) / tempos.TIRAR) else 1
	local p = if t < tempos.PRONTO then 0 else profundidade(estado, agora)
	local _, _, atraso = balanco(estado, agora, 1 - p)
	-- embaixo o braço fica alinhado com o tronco (não desce do peito), aberto a ABRE_HALTER do tronco
	local bracoEmbaixo = direita * math.sin(ABRE_HALTER) - cima * math.cos(ABRE_HALTER)
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local jo = juntas[lado .. "UpperArm"]
		local ombro = (tronco * jo.c0).Position
		-- embaixo: cotovelo do lado do tronco, na altura do ombro (o braço alinhado com o peito), e a mão
		-- logo acima dele (antebraço reto, na vertical)
		local dir = bracoEmbaixo - direita * (1 - s) * bracoEmbaixo:Dot(direita) -- espelha para a esquerda
		local cotovelo = ombro + dir * umero
		local embaixo = cotovelo + Vector3.yAxis * antebraco
		-- em cima: reto para cima de onde estava embaixo (também no inclinado), com o braço quase esticado; os
		-- halteres continuam afastados, em cima dos antebraços
		local h = embaixo - ombro
		h = Vector3.new(h.X, 0, h.Z)
		local emCima = ombro + h + Vector3.yAxis * math.sqrt(math.max((alcance * 0.95) ^ 2 - h:Dot(h), 0.25))
		-- começa com os halteres do lado do peito, sobe (tirar) e cada repetição desce e sobe
		local mao = if t < tempos.PRONTO then embaixo:Lerp(emCima, trazer) else emCima:Lerp(embaixo, math.clamp(p + atraso * s, 0, 1))
		braco(juntas, tronco, lado, mao, dir, 1, direita)
		local halter = CFrame.fromMatrix(mao, direita, Vector3.yAxis)
		if lado == "Right" then
			estado.alvoBarra = halter
		else
			estado.alvoEsquerdo = halter
		end
	end
end

-- ----------------------------------------------------------------------------------------------- máquinas
-- Máquinas de pilha (src/server/Academia.luau, construirMaquina). Entra já segurando o pegador na posição de
-- começar e cada repetição faz o movimento (p = 0 começo, p = 1 fim) com as placas subindo. O pegador (ou
-- rolo, ou ombreiras) segue as mãos e o corpo de quem treina, então serve para qualquer tamanho de corpo.
local MAQUINAS: { [string]: boolean } = {
	Puxada = true, -- sentado; a barra desce de cima da cabeça até a frente do peito, cotovelos para baixo
	Desenvolvimento = true, -- sentado de costas para a torre; empurra os pegadores da altura dos ombros para cima
	TricepsPolia = true, -- em pé; cotovelos parados do lado do corpo, estica os braços para baixo
	MesaFlexora = true, -- de bruços; dobra os joelhos trazendo o rolo atrás do tornozelo
	Abdominal = true, -- sentado; enrola o tronco para a frente segurando os pegadores nos ombros
	Panturrilha = true, -- em pé no degrau com as ombreiras nos ombros; sobe na ponta dos pés
	-- sentado com o peito na almofada; puxa os pegadores (pegada neutra) dos braços esticados até o lado do
	-- tronco, cotovelos para trás perto do corpo, juntando as escápulas
	RemadaMaquina = true,
}
local DOBRA_FLEXORA = { 15, 105 } -- joelho: graus no começo e no fim
local ENROLA_ABDOMINAL = 32 -- graus que o tronco enrola para a frente
local PONTA_DO_PE = 35 -- panturrilha: graus que o pé estica em cima
local PANTURRILHA_OMBREIRA = 1.95 + 0.225 - 0.03 -- da trave até a parte de baixo da ombreira (Academia), apertando um pouco
local TRICEPS_INCLINA = 8 -- tríceps: graus do tronco para a frente
local PUXADA_INCLINA = { 10, 6 } -- puxada: graus para trás ao pegar a barra e a mais embaixo (uns 15 no total)

local function posarMaquina(estado: Estado, agora: number, raiz: BasePart)
	local personagem = estado.personagem
	local juntas = estado.juntas
	local tempos = estado.tempos
	local ex = estado.exercicio
	local rack = estado.rack :: CFrame
	for _, j in juntas do
		j.obj.Transform = CFrame.identity
	end
	local escala = personagem:GetScale()
	local cfRaiz = raiz.CFrame
	local cima, frente, direita = cfRaiz.UpVector, cfRaiz.LookVector, cfRaiz.RightVector
	local t = agora - estado.inicio
	local pegando = t < tempos.PEGAR + tempos.SEGURAR
	local peso = if pegando then suave(t / tempos.PEGAR) else 1
	local trazer = if pegando then 0 elseif t < tempos.PRONTO then suave((t - tempos.PEGAR - tempos.SEGURAR) / tempos.TIRAR) else 1
	-- em todas as máquinas já entra segurando, na posição de começar (a peça já está na mão): sem esticar o
	-- braço até onde ela fica parada nem levar ela até o corpo
	pegando, peso, trazer = false, 1, 1
	local p = if t < tempos.PRONTO then 0 else profundidade(estado, agora)
	local jod, joe, jcd, jmd = juntas.RightUpperArm, juntas.LeftUpperArm, juntas.RightLowerArm, juntas.RightHand
	local jRaiz, jCintura = juntas.LowerTorso, juntas.UpperTorso
	if not jod or not joe or not jcd or not jmd or not jRaiz or not jCintura then
		return
	end
	local umero = (jcd.c0.Position - jod.c1.Position).Magnitude
	local antebraco = (jmd.c0.Position - jcd.c1.Position).Magnitude + atePegada(jmd)
	local alcance = umero + antebraco

	-- corpo: sentado (quadril no assento, pés no chão), enrolando o tronco (abdominal) ou subindo na ponta
	-- dos pés (panturrilha: o corpo sobe o que o pé estica, a ponta do pé fica no degrau)
	local tRaiz, tCintura = CFrame.identity, CFrame.identity
	if ex == "Puxada" or ex == "Desenvolvimento" or ex == "Abdominal" or ex == "RemadaMaquina" then
		tRaiz = sentar(estado, cfRaiz, escala)
	elseif ex == "Panturrilha" then
		local jpe = juntas.RightFoot
		local pe = if jpe then math.max(jpe.c1.Position.Magnitude, 0.3 * escala) else 0.4 * escala
		local a = math.rad(PONTA_DO_PE) * p
		tRaiz = CFrame.new(0, pe * math.sin(a), 0)
		girar(juntas, "RightFoot", -PONTA_DO_PE * p, 0)
		girar(juntas, "LeftFoot", -PONTA_DO_PE * p, 0)
	elseif ex == "MesaFlexora" then
		local dobra = DOBRA_FLEXORA[1] + (DOBRA_FLEXORA[2] - DOBRA_FLEXORA[1]) * p
		girar(juntas, "RightLowerLeg", -dobra, 0)
		girar(juntas, "LeftLowerLeg", -dobra, 0)
		girar(juntas, "Head", 25, 0) -- deitado de bruços, olha para a frente
	end
	if ex == "Puxada" then
		-- ajeita o corpo um pouco para trás ao pegar a barra (e mais um pouco puxando) para ela passar na
		-- frente do rosto e chegar na parte de cima do peito
		tCintura = CFrame.Angles(math.rad(PUXADA_INCLINA[1] * trazer + PUXADA_INCLINA[2] * p), 0, 0)
		girar(juntas, "Head", 8 * trazer, 0) -- cabeça um pouco para trás (o caminho da barra fica livre)
	elseif ex == "TricepsPolia" then
		tCintura = CFrame.Angles(-math.rad(TRICEPS_INCLINA), 0, 0) -- tronco um pouco para a frente
	elseif ex == "RemadaMaquina" then
		-- tronco um pouco para a frente, encostado na almofada; no fim do puxão o peito abre (volta um pouco)
		tCintura = CFrame.Angles(-math.rad(10 - 4 * p), 0, 0)
	elseif ex == "Abdominal" then
		tCintura = CFrame.Angles(-math.rad(ENROLA_ABDOMINAL) * p, 0, 0)
		girar(juntas, "Head", -12 * p, 0)
	end
	-- pesado: o tronco balança um pouco com o esforço (as mãos continuam no pegador)
	local rolar, inclinar = balanco(estado, agora, p)
	if ex ~= "MesaFlexora" then
		tCintura *= CFrame.Angles(inclinar, 0, rolar * 0.6)
	end
	por(juntas, "LowerTorso", tRaiz)
	por(juntas, "UpperTorso", tCintura)
	local quadril = filho(cfRaiz, jRaiz, tRaiz)
	local tronco = filho(quadril, jCintura, tCintura)
	local ombros: { [string]: Vector3 } = { Right = (tronco * jod.c0).Position, Left = (tronco * joe.c0).Position }
	local meio = (ombros.Right + ombros.Left) / 2
	local largura = (ombros.Right - meio).Magnitude

	-- onde as mãos ficam nesta hora da repetição (e para onde vai o cotovelo)
	local maos: { [string]: Vector3 } = {}
	local polos: { [string]: Vector3 } = {}
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local fora = direita * s
		local ombro = ombros[lado]
		if ex == "Puxada" then
			-- pegada aberta; em cima o braço quase esticado, embaixo o antebraço em pé na frente do peito
			local lateral = meio + fora * (largura + 0.8 * umero)
			local emCima = lateral + cima * math.sqrt(math.max((alcance * 0.95) ^ 2 - (0.8 * umero) ^ 2, 0.25)) + frente * 0.55 * escala
			-- embaixo: para na altura do queixo, na frente do rosto (não desce até o peito)
			local embaixo = lateral + tronco.LookVector * 0.8 * escala + tronco.UpVector * 0.25 * escala
			maos[lado] = emCima:Lerp(embaixo, p)
			polos[lado] = fora - cima * 0.4 - frente * 0.2
		elseif ex == "Desenvolvimento" then
			-- embaixo cotovelo do lado do ombro e antebraço em pé; em cima braço quase esticado
			-- (0,86 do alcance: a alavanca faz um arco e com mais do que isso o pegador foge da mão)
			local embaixo = meio + fora * (largura + 0.85 * umero) + cima * (antebraco - 0.53 * umero) + frente * 0.15 * escala
			local emCima = meio + fora * (largura + 0.6 * umero) + cima * math.sqrt(math.max((alcance * 0.86) ^ 2 - (0.6 * umero) ^ 2, 0.25)) + frente * 0.15 * escala
			maos[lado] = embaixo:Lerp(emCima, p)
			polos[lado] = fora - cima * 0.5
		elseif ex == "TricepsPolia" then
			-- corda: cotovelo parado do lado do tronco, POR FORA dele (a largura do tronco + a grossura do braço:
			-- assim o braço não entra no corpo, que é largo); o antebraço gira em volta do cotovelo, no plano do
			-- cotovelo, de dobrado (mãos na altura do peito) até esticado (mãos do lado das coxas)
			-- corda: o cotovelo fica parado, colado do lado do tronco (por fora dele: largura do tronco + metade
			-- da grossura do braço) e um pouco à frente; as mãos começam JUNTAS na frente do peito (antebraço
			-- inclinado para dentro) e descem abrindo um pouco, até ficarem esticadas na frente das coxas
			local ut = personagem:FindFirstChild("UpperTorso") :: BasePart?
			local ua = personagem:FindFirstChild(lado .. "UpperArm") :: BasePart?
			local foraDoTronco = (if ut then ut.Size.X / 2 else largura) + (if ua then ua.Size.X / 2 else 0.3 * escala) + 0.05 * escala
			local abre = math.clamp(foraDoTronco - largura, 0.1 * escala, umero * 0.6)
			local tc, tf = tronco.UpVector, tronco.LookVector
			-- cotovelo uns 20 graus à frente do tronco: com o peito largo, é o que deixa o antebraço passar na
			-- frente dele (e não por dentro) quando as mãos se aproximam
			local umeroDir = (tf * math.sin(math.rad(20)) - tc * math.cos(math.rad(20)))
			local cotovelo = ombro + fora * abre + umeroDir * math.sqrt(math.max(umero * umero - abre * abre, 0.01))
			local xCotovelo = (cotovelo - meio):Dot(direita) * s -- quanto o cotovelo está para o lado
			-- onde a mão fica de lado: perto do meio em cima, mais aberta embaixo (sem passar do cotovelo)
			local xMao = math.min(xCotovelo, xCotovelo * (0.42 + 0.18 * p))
			local dentro = (xCotovelo - xMao) -- o quanto o antebraço entra para o meio
			-- no plano do cotovelo o antebraço gira de dobrado (115 graus) até esticado (8 graus)
			local plano = math.sqrt(math.max(antebraco * antebraco - dentro * dentro, 0.01))
			local b = math.rad(115 + (8 - 115) * p)
			local dobraDir = tf * math.cos(math.rad(20)) + tc * math.sin(math.rad(20))
			maos[lado] = cotovelo - fora * dentro + (umeroDir * math.cos(b) + dobraDir * math.sin(b)) * plano
			polos[lado] = cotovelo - ombro -- o cotovelo fica onde foi calculado (do lado, por fora do tronco)
		elseif ex == "RemadaMaquina" then
			-- os pegadores andam num arco em volta do eixo (baixo, na frente). Começo: o ponto do arco em que o
			-- braço fica ESTICADO; fim: mãos do lado da barriga (puxa uns meio braço, sem levar muito para trás)
			local tf = tronco.LookVector
			local mao = ombro + tf * alcance * 0.95 - cima * 0.6 * escala
			local pv, pg = estado.pivo, estado.pegas
			if pv and pg then
				local pega = rack:PointToWorldSpace(pg[lado])
				local dy0, dz0 = pega.Y - pv.Y, pega.Z - pv.Z
				local raio = math.sqrt(dy0 * dy0 + dz0 * dz0)
				-- o ângulo cresce para o lado de quem senta (+Z, a frente da máquina é -Z)
				local sinal = if (ombro.Z - pv.Z) >= 0 then 1 else -1
				local a0 = math.atan2(dz0 * sinal, dy0)
				local function em(a: number): Vector3
					return Vector3.new(pega.X, pv.Y + raio * math.cos(a), pv.Z + sinal * raio * math.sin(a))
				end
				-- começo: o braço esticado (a distância do ombro = 95% do alcance); busca entre a frente e o ombro
				local esticado = alcance * 0.95
				local lo, hi = a0 - 0.9, a0 + 0.9
				for _ = 1, 20 do
					local m = (lo + hi) / 2
					if (em(m) - ombro).Magnitude > esticado then lo = m else hi = m end
				end
				local inicio = (lo + hi) / 2
				local fim = inicio + (alcance * 0.42) / raio
				mao = em(inicio + (fim - inicio) * p)
			end
			maos[lado] = mao
			polos[lado] = -frente * 0.8 - cima * 0.4 + fora * 0.3
		elseif ex == "Abdominal" then
			-- pegadores do lado da cabeça, acompanhando o tronco que enrola
			local tc, tf = tronco.UpVector, tronco.LookVector
			maos[lado] = ombro + tc * 0.3 * escala + tf * 0.4 * escala + fora * 0.15 * escala
			polos[lado] = tf - tc * 0.5 + fora * 0.4
		elseif ex == "Panturrilha" then
			-- segura os pegadores das ombreiras, do lado da cabeça
			maos[lado] = ombro + cima * 0.55 * escala + frente * 0.2 * escala + fora * 0.35 * escala
			polos[lado] = fora * 0.6 + frente * 0.3 - cima * 0.4
		else -- MesaFlexora: braços para a frente (cima = para a cabeça) segurando os pegadores parados
			local m = estado.manopla
			maos[lado] = if m then m[lado].Position else ombro + cima * alcance * 0.7
			polos[lado] = fora - frente * 0.5
		end
	end

	-- a peça que anda, no lugar de agora (sai do lugar dela parada e vai até o começo)
	local alvo: CFrame
	local alvoEsquerdo: CFrame? = nil
	local pivo, pegas = estado.pivo, estado.pegas
	-- ALAVANCA: gira em volta do eixo (o X do mundo, passando pelo Pivo) até "ref" (um ponto dela, no espaço da
	-- Barra parada) ficar na direção de "desejado"
	local function girarAlavanca(ref: Vector3, desejado: Vector3): CFrame
		local p0 = pivo :: Vector3
		local r, d = rack:PointToWorldSpace(ref) - p0, desejado - p0
		local theta = math.atan2(d.Z, d.Y) - math.atan2(r.Z, r.Y)
		theta = (theta + math.pi) % (2 * math.pi) - math.pi
		return CFrame.new(p0) * CFrame.Angles(theta, 0, 0) * CFrame.new(-p0) * rack
	end
	if pivo and pegas and (ex == "Desenvolvimento" or ex == "Panturrilha" or ex == "RemadaMaquina") then
		local desejado = maos.Right
		if ex == "Panturrilha" then
			-- ombreiras em cima do trapézio (uns 0,43 acima da junta do ombro); o pegador fica 1,3 para o lado e
			-- 1,55 abaixo da trave, e a ombreira 1,95 abaixo
			desejado = meio + cima * (0.43 * escala + PANTURRILHA_OMBREIRA - 1.55) + direita * 1.3
		end
		alvo = girarAlavanca(pegas.Right, desejado)
	elseif pivo and ex == "Abdominal" then
		-- gira junto com o tronco (o eixo fica na cintura)
		local tu = tronco.UpVector
		local theta = math.atan2(tu.Z, tu.Y) - math.atan2(cima.Z, cima.Y)
		local p0 = pivo :: Vector3
		alvo = CFrame.new(p0) * CFrame.Angles(theta, 0, 0) * CFrame.new(-p0) * rack
	elseif ex == "TricepsPolia" then
		-- a presilha fica acima das mãos, no meio; a corda desce até cada mão
		alvo = CFrame.new((maos.Right + maos.Left) / 2 + cima * 0.45 * escala + frente * 0.1 * escala) * rack.Rotation
	elseif ex == "Panturrilha" then
		-- trave com as ombreiras encostadas em cima dos ombros (o topo do tronco; a ombreira fica 0,35 abaixo da
		-- trave e tem 0,45 de altura)
		-- o trapézio fica uns 0,43 (escala 1) acima da junta do ombro; a ombreira fica 1,8 abaixo da trave
		alvo = CFrame.new(meio + cima * (0.43 * escala + PANTURRILHA_OMBREIRA)) * rack.Rotation
	elseif ex == "MesaFlexora" then
		-- rolo atrás dos tornozelos (na parte de trás da canela)
		local soma, n = Vector3.zero, 0
		for _, lado in { "Right", "Left" } do
			local jc, jj, jp = juntas[lado .. "UpperLeg"], juntas[lado .. "LowerLeg"], juntas[lado .. "Foot"]
			if jc and jj and jp then
				local canela = filho(filho(quadril, jc, jc.obj.Transform), jj, jj.obj.Transform)
				-- atrás da canela: metade da grossura dela + o raio do rolo
				local parteCanela = personagem:FindFirstChild(lado .. "LowerLeg") :: BasePart?
				local atras = (if parteCanela then parteCanela.Size.Z / 2 else 0.3 * escala) + 0.3
				soma += (canela * CFrame.new(jp.c0.Position + Vector3.new(0, 0.15 * escala, atras))).Position
				n += 1
			end
		end
		local atras = if n > 0 then soma / n else rack.Position
		alvo = if pivo then girarAlavanca(Vector3.zero, atras) else CFrame.new(atras) * rack.Rotation
	else
		alvo = CFrame.new((maos.Right + maos.Left) / 2) * CFrame.fromAxisAngle(frente, -rolar) * rack.Rotation
	end
	local agoraCF = rack:Lerp(alvo, trazer)
	estado.alvoBarra = agoraCF
	local agoraEsquerdo = if alvoEsquerdo and estado.rackEsquerdo then estado.rackEsquerdo:Lerp(alvoEsquerdo, trazer) else nil
	estado.alvoEsquerdo = agoraEsquerdo

	-- as mãos seguram a peça onde ela está (parada no começo, depois andando)
	local meia = (maos.Right - maos.Left):Dot(direita) / 2
	local agora: { [string]: Vector3 } = {}
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local mao: Vector3
		local eixo = direita
		if pegas then
			-- alavanca: nos pegadores dela, onde eles estão agora
			mao = agoraCF:PointToWorldSpace(pegas[lado])
			if ex == "Abdominal" or ex == "RemadaMaquina" then
				eixo = -agoraCF.UpVector * s -- pegador em pé: o polegar para cima
			end
		elseif ex == "TricepsPolia" then
			mao = maos[lado] -- a ponta da corda vem com a mão
		elseif ex == "MesaFlexora" then
			mao = maos[lado]
		else
			eixo = if agoraCF.RightVector:Dot(direita) < 0 then -agoraCF.RightVector else agoraCF.RightVector
			mao = agoraCF.Position + eixo * s * meia
		end
		agora[lado] = mao
		braco(juntas, tronco, lado, mao, polos[lado], peso, eixo)
	end
	estado.maosAgora = agora
end


-- --------------------------------------------------------------------------------------- barra no chão
-- Plataformas de levantamento (src/server/Academia.luau, construirPlataforma): a barra fica no chão, em cima do
-- meio do pé. Como na academia de verdade:
--   TERRA: abaixa com as costas retas (quadril para trás, ombros um pouco na frente da barra), segura a barra
--     por fora das pernas e sobe: primeiro estica os joelhos (o ângulo das costas não muda até a barra passar
--     do joelho), depois o quadril vai para a frente até ficar em pé travado; desce o mesmo caminho.
--   REMADA CURVADA: tira a barra do chão como no terra, inclina o tronco (uns 55 graus, joelhos um pouco
--     dobrados) com os braços esticados e puxa a barra até a parte de baixo do peito, cotovelos para trás e
--     para cima; desce com controle.
--   ARREMESSO (clean & jerk): primeira puxada até o joelho (costas no mesmo ângulo), segunda puxada (estica
--     tudo e sobe na ponta dos pés), entra embaixo da barra e recebe nos ombros agachado (front squat), levanta,
--     dá uma flexionada curta (dip), empurra a barra para cima da cabeça e recebe com as pernas abertas em
--     tesoura (perna direita na frente, a de trás na ponta do pé), braços travados; volta primeiro o pé da
--     frente, depois o de trás, fica em pé com a barra em cima, desce até os ombros, até o quadril e no chão.
-- A barra sempre fica em cima do meio do pé: o quadril vai para trás ou para a frente o quanto for preciso.
--   COLUNA DE HÉRCULES: o corpo inteiro. Do chão até o colo, vira para os ombros, estabiliza, empurra acima da
--     cabeça sem tesoura e SUSTENTA lá em cima antes de voltar pelo mesmo caminho.
local BARRA_CHAO: { [string]: boolean } = { LevantamentoTerra = true, RemadaCurvada = true, Arremesso = true, ColunaHercules = true }
local TERRA_INCLINA = 50 -- graus do tronco embaixo, no chão
local REMADA_INCLINA = 58 -- graus do tronco na remada (entre 45 graus e paralelo ao chão)
local REMADA_JOELHO = 0.07 -- remada: o quadril desce esta fração da perna (joelhos um pouco dobrados)

-- a pose do corpo: a = graus do tronco para a frente; chao = 1 desce o quanto precisa para pegar a barra no
-- chão; dp = desce mais esta fração da perna; pendurada / ombro / cima = onde está a barra (braços esticados
-- para baixo, apoiada na frente dos ombros, ou em cima da cabeça); ponta = na ponta dos pés; sD / sE = tesoura
-- (pé direito na frente, esquerdo atrás); sobeD / sobeE = o pé no ar (dando o passo)
type Pose = { a: number, chao: number, dp: number, pendurada: number, ombro: number, cima: number, ponta: number,
	sD: number, sE: number, sobeD: number, sobeE: number }
local function pose(a: number, chao: number, dp: number, pendurada: number, ombro: number, cima: number, ponta: number, sD: number, sE: number): Pose
	return { a = a, chao = chao, dp = dp, pendurada = pendurada, ombro = ombro, cima = cima, ponta = ponta, sD = sD, sE = sE, sobeD = 0, sobeE = 0 }
end
local FUNDO = pose(TERRA_INCLINA, 1, 0, 1, 0, 0, 0, 0, 0)
local function misturar(x: Pose, y: Pose, f: number): Pose
	local r = {} :: any
	for k, v in x :: any do
		r[k] = v + ((y :: any)[k] - v) * f
	end
	-- o pé que muda de lugar sobe no meio do passo
	r.sobeD = if x.sD ~= y.sD then math.sin(math.pi * f) else 0
	r.sobeE = if x.sE ~= y.sE then math.sin(math.pi * f) else 0
	return r
end
-- terra: q = 0 no chão, 1 em pé (primeiro os joelhos, depois o quadril)
local function poseTerra(q: number): Pose
	return pose(TERRA_INCLINA * (1 - suave((q - 0.3) / 0.7)), 1 - suave(q / 0.65), 0, 1, 0, 0, 0, 0, 0)
end
local function poseRemada(k: number): Pose
	return pose(REMADA_INCLINA * k, 0, REMADA_JOELHO * k, 1, 0, 0, 0, 0, 0)
end
-- arremesso: u de 0 a 1 é a repetição inteira
local ARREMESSO: { { u: number, pose: Pose, rapido: boolean? } } = {
	{ u = 0.00, pose = FUNDO },
	{ u = 0.12, pose = pose(TERRA_INCLINA * 0.95, 0.45, 0, 1, 0, 0, 0, 0, 0) }, -- primeira puxada: barra no joelho
	{ u = 0.19, pose = pose(-6, 0, 0, 1, 0, 0, 1, 0, 0), rapido = true }, -- segunda puxada: estica tudo, na ponta dos pés
	{ u = 0.25, pose = pose(8, 0, 0.4, 0, 1, 0, 0, 0, 0), rapido = true }, -- entra embaixo e recebe nos ombros
	{ u = 0.29, pose = pose(10, 0, 0.42, 0, 1, 0, 0, 0, 0) }, -- agachado (front squat)
	{ u = 0.40, pose = pose(0, 0, 0, 0, 1, 0, 0, 0, 0) }, -- levanta
	{ u = 0.47, pose = pose(0, 0, 0, 0, 1, 0, 0, 0, 0) }, -- respira
	{ u = 0.51, pose = pose(0, 0, 0.1, 0, 1, 0, 0, 0, 0), rapido = true }, -- dip
	{ u = 0.54, pose = pose(-3, 0, 0, 0, 0.6, 0.4, 0.8, 0, 0), rapido = true }, -- empurra (drive)
	{ u = 0.58, pose = pose(2, 0, 0.2, 0, 0, 1, 0, 1, 1), rapido = true }, -- tesoura: direita na frente, braços travados
	{ u = 0.66, pose = pose(2, 0, 0.2, 0, 0, 1, 0, 1, 1) }, -- segura
	{ u = 0.72, pose = pose(0, 0, 0.08, 0, 0, 1, 0, 0.4, 1) }, -- volta o pé da frente
	{ u = 0.78, pose = pose(0, 0, 0, 0, 0, 1, 0, 0, 0) }, -- traz o de trás
	{ u = 0.83, pose = pose(0, 0, 0, 0, 0, 1, 0, 0, 0) }, -- em pé, barra lá em cima
	{ u = 0.89, pose = pose(0, 0, 0.05, 0, 1, 0, 0, 0, 0), rapido = true }, -- desce até os ombros
	{ u = 0.94, pose = pose(5, 0, 0.05, 1, 0, 0, 0, 0, 0), rapido = true }, -- até o quadril
	{ u = 1.00, pose = FUNDO }, -- no chão
}
local COLUNA: { { u: number, pose: Pose, rapido: boolean? } } = {
	{ u = 0.00, pose = FUNDO },
	{ u = 0.14, pose = pose(TERRA_INCLINA * 0.9, 0.4, 0, 1, 0, 0, 0, 0, 0) }, -- descola do chão com as pernas
	{ u = 0.22, pose = pose(4, 0, 0.1, 1, 0, 0, 0, 0, 0) }, -- no colo, joelhos dobrados: respira
	{ u = 0.27, pose = pose(4, 0, 0.12, 1, 0, 0, 0, 0, 0) },
	{ u = 0.33, pose = pose(-5, 0, 0.12, 0, 1, 0, 0, 0, 0), rapido = true }, -- o quadril joga a coluna nos ombros
	{ u = 0.40, pose = pose(-2, 0, 0, 0, 1, 0, 0, 0, 0) }, -- estabiliza em pé
	{ u = 0.45, pose = pose(0, 0, 0.09, 0, 1, 0, 0, 0, 0) }, -- dobra os joelhos
	{ u = 0.55, pose = pose(-5, 0, 0, 0, 0.35, 0.65, 0.3, 0, 0) }, -- empurra (o ponto difícil)
	{ u = 0.60, pose = pose(0, 0, 0, 0, 0, 1, 0, 0, 0) }, -- braços travados
	{ u = 0.80, pose = pose(0, 0, 0.015, 0, 0, 1, 0, 0, 0) }, -- sustenta
	{ u = 0.88, pose = pose(-2, 0, 0.07, 0, 1, 0, 0, 0, 0) }, -- volta para os ombros
	{ u = 0.93, pose = pose(6, 0, 0.08, 1, 0, 0, 0, 0, 0), rapido = true }, -- colo
	{ u = 1.00, pose = FUNDO }, -- chão
}
local function poseDaTabela(tabela: { { u: number, pose: Pose, rapido: boolean? } }, u: number): Pose
	for k = 2, #tabela do
		local b = tabela[k]
		if u <= b.u then
			local a = tabela[k - 1]
			return misturar(a.pose, b.pose, suave((u - a.u) / math.max(b.u - a.u, 1e-3)))
		end
	end
	return FUNDO
end

-- Põe o corpo na pose (tronco, quadril e pernas, com os pés plantados) e devolve o tronco e onde a barra fica.
local function corpoChao(estado: Estado, raiz: BasePart, p: Pose, pegada: number): (CFrame?, CFrame?)
	local juntas = estado.juntas
	local m = medidas(estado)
	local rack = estado.rack
	local jRaiz, jod, joe = juntas.LowerTorso, juntas.RightUpperArm, juntas.LeftUpperArm
	if not m or not rack or not jRaiz or not jod or not joe then
		return nil, nil
	end
	local escala = m.escala
	local cfRaiz = raiz.CFrame
	local cima, frente, direita = cfRaiz.UpVector, cfRaiz.LookVector, cfRaiz.RightVector
	local d = p.chao * (estado.chaoD0 or 0) + p.dp * m.perna
	local ponta = p.ponta * 0.2 * escala
	local tRaiz = CFrame.new(0, ponta - d, 0) * CFrame.Angles(-math.rad(p.a), 0, 0)
	local L = m.alcance * 0.98
	local function barraCom(t: CFrame): (Vector3, CFrame)
		local _, tronco = troncoDe(juntas, cfRaiz, t)
		local tr = tronco :: CFrame
		local od, oe = (tr * jod.c0).Position, (tr * joe.c0).Position
		local ombros = (od + oe) / 2
		local lado = math.max(pegada - (od - ombros).Magnitude, 0)
		-- pendurada: braços esticados; em pé a barra encosta na frente da coxa, embaixo fica embaixo dos ombros
		local f = m.frenteCoxa + (-0.1 * escala - m.frenteCoxa) * math.clamp(p.a / TERRA_INCLINA, 0, 1)
		local pendurada = ombros + frente * f - cima * math.sqrt(math.max(L * L - f * f - lado * lado, 0.01))
		local noOmbro = (tr * CFrame.new(0, m.ombroY + 0.12 * escala, -(m.peito + 0.15 * escala))).Position
		local emCima = ombros + cima * math.sqrt(math.max(L * L - lado * lado, 0.01)) - frente * 0.12 * escala
		local soma = math.max(p.pendurada + p.ombro + p.cima, 1e-3)
		local barra = (pendurada * p.pendurada + noOmbro * p.ombro + emCima * p.cima) / soma
		-- dos ombros para cima da cabeça (e de volta): passa na frente do rosto, não por dentro dele
		local passando = math.sqrt(4 * p.ombro * p.cima / (soma * soma))
		if passando > 0 then
			local cabeca = estado.personagem:FindFirstChild("Head") :: BasePart?
			local naFrente = if cabeca then (cabeca.Position - barra):Dot(frente) + cabeca.Size.Z / 2 + 0.3 * escala else 0
			barra += frente * math.max(naFrente, 0) * passando
		end
		return barra, tr
	end
	-- a barra fica em cima do meio do pé (onde ela estava no chão): o quadril vai para onde precisar
	local fugiu = barraCom(tRaiz) - rack.Position
	fugiu -= cima * fugiu:Dot(cima)
	tRaiz = CFrame.new(cfRaiz:VectorToObjectSpace(-fugiu)) * tRaiz
	por(juntas, "LowerTorso", tRaiz)
	por(juntas, "UpperTorso", CFrame.identity)
	girar(juntas, "Head", p.a * 0.5, 0) -- olha para a frente, não para o chão
	local barra, tronco = barraCom(tRaiz)

	-- pernas: os pés ficam onde estavam em pé (só saem na tesoura do arremesso), joelhos para a frente e um
	-- pouco para fora; na ponta dos pés o calcanhar sobe
	local quadrilEmPe = filho(cfRaiz, jRaiz, CFrame.identity)
	local quadril = filho(cfRaiz, jRaiz, tRaiz)
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local jc, jj, jp = juntas[lado .. "UpperLeg"], juntas[lado .. "LowerLeg"], juntas[lado .. "Foot"]
		if jc and jj and jp then
			local canelaEmPe = filho(filho(quadrilEmPe, jc, CFrame.identity), jj, CFrame.identity)
			local tornozeloEmPe = (canelaEmPe * jp.c0).Position
			local tesoura = if lado == "Right" then -0.95 * p.sD else 1.15 * p.sE
			local sobe = if lado == "Right" then p.sobeD else p.sobeE
			local naPonta = math.max(p.ponta, if lado == "Left" then 0.8 * p.sE else 0)
			local ang = math.rad(35) * naPonta
			local tornozelo = tornozeloEmPe + cfRaiz:VectorToWorldSpace(Vector3.new(0, sobe * 0.3, tesoura) * escala)
				+ cima * (0.45 * escala * math.sin(ang))
			local peAlvo = CFrame.new(tornozelo) * CFrame.fromAxisAngle(direita, -ang) * (CFrame.new(-tornozeloEmPe) * filho(canelaEmPe, jp, CFrame.identity))
			plantarPe(juntas, quadril, lado, tornozelo, peAlvo, frente + direita * s * 0.3)
		end
	end
	return tronco, CFrame.new(barra) * rack.Rotation
end

-- quanto o quadril desce para as mãos chegarem na barra no chão (uma vez por corpo)
local function resolverChao(estado: Estado, raiz: BasePart, pegada: number)
	local m = medidas(estado)
	local rack = estado.rack
	if estado.chaoD0 or not m or not rack then
		return
	end
	local baixo, alto = 0, m.perna * 0.8
	for _ = 1, 14 do
		local meio = (baixo + alto) / 2
		estado.chaoD0 = meio
		local _, barra = corpoChao(estado, raiz, FUNDO, pegada)
		if barra and barra.Position.Y > rack.Position.Y then
			baixo = meio
		else
			alto = meio
		end
	end
	estado.chaoD0 = (baixo + alto) / 2
end

local function posarChao(estado: Estado, agora: number, raiz: BasePart)
	local juntas = estado.juntas
	local tempos = estado.tempos
	local ex = estado.exercicio
	for _, j in juntas do
		j.obj.Transform = CFrame.identity
	end
	local m = medidas(estado)
	local rack = estado.rack
	if not m or not rack then
		return
	end
	local escala = m.escala
	-- terra: mãos logo por fora das pernas; remada e arremesso: um pouco mais abertas que os ombros
	local pegada = if ex == "Arremesso" or ex == "ColunaHercules" then m.largura + 0.45 * escala
		elseif ex == "RemadaCurvada" then m.largura + 0.35 * escala
		else math.max(m.largura + 0.05 * escala, m.foraCoxa + 0.2 * escala)
	resolverChao(estado, raiz, pegada)
	local t = agora - estado.inicio
	local p = FUNDO
	local pesoBraco = 1
	local noChao = false
	local puxar = 0
	local falha = estado.falhaInicio
	local pouco = 0 -- falhou: a barra mal sai do chão
	if falha then
		local tf = agora - falha
		pouco = math.clamp(0.12 * (0.5 - 0.5 * math.cos(math.max(tf - 0.3, 0) * 3.4)) + 0.03 * math.noise(agora * 13, 0.3), 0, 1)
	end
	if t < tempos.PEGAR + tempos.SEGURAR then
		-- abaixa até a barra (parada no chão) e segura
		pesoBraco = suave(t / tempos.PEGAR)
		p = poseTerra(1 - suave(t / tempos.PEGAR))
		noChao = true
	elseif falha then
		p = poseTerra(pouco)
	elseif ex == "RemadaCurvada" then
		if t < tempos.PRONTO then
			local u = (t - tempos.PEGAR - tempos.SEGURAR) / tempos.TIRAR
			p = if u < 0.55 then poseTerra(suave(u / 0.55)) else poseRemada(suave((u - 0.55) / 0.45))
		else
			p = poseRemada(1)
			puxar = profundidade(estado, agora)
		end
	elseif ex == "Arremesso" or ex == "ColunaHercules" then
		local tabela = if ex == "Arremesso" then ARREMESSO else COLUNA
		local lento = ritmoDaRep(estado)
		local u = (agora - estado.repInicio) / (tempos.REPETICAO * lento)
		if t >= tempos.PRONTO and u >= 0 and u < 1 then
			p = poseDaTabela(tabela, Execucao.semCameraLenta(tabela :: any, tempos.REPETICAO, lento, agora - estado.repInicio))
		end
	elseif t >= tempos.PRONTO then
		p = poseTerra(profundidade(estado, agora))
	end
	local tronco, barra = corpoChao(estado, raiz, p, pegada)
	if not tronco or not barra then
		return
	end
	if noChao then
		barra = rack
	end
	local cfRaiz = raiz.CFrame
	local cima, frente, direita = cfRaiz.UpVector, cfRaiz.LookVector, cfRaiz.RightVector
	if puxar > 0 then
		-- remada: a barra sobe até a parte de baixo do peito
		local alvo = (tronco * CFrame.new(0, -0.45 * escala, -(m.peito + 0.2 * escala))).Position
		barra = CFrame.new(barra.Position:Lerp(alvo, puxar)) * barra.Rotation
	end
	-- pesado: um lado da barra sobe um pouco antes do outro (some perto do chão)
	local altura = (barra.Position.Y - rack.Position.Y) / (m.perna * 0.8)
	if altura > 0 and not noChao then
		local rolar = balanco(estado, agora, math.clamp(altura * 0.5, 0, 0.5))
		barra = CFrame.new(barra.Position) * CFrame.fromAxisAngle(frente, rolar * math.min(altura * 2, 1)) * barra.Rotation
	end
	local abaixo = rack.Position.Y - barra.Position.Y
	if abaixo > 0 then
		barra += Vector3.yAxis * abaixo -- não entra no chão
	end
	estado.alvoBarra = barra
	-- braços: cotovelos para os lados (pendurada), para a frente e para cima (nos ombros), para os lados (em
	-- cima da cabeça), para trás e para cima (puxando na remada)
	local eixo = barra.RightVector
	if eixo:Dot(direita) < 0 then
		eixo = -eixo
	end
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local fora = direita * s
		-- sempre com bastante "para fora": a mão passa por todas as direções na frente do corpo (de baixo até em cima)
		-- e, se o polo ficar na direção do braço, o cotovelo troca de lado de uma vez (o braço gira)
		local polo = (fora * 0.5 - frente * 0.3) * p.pendurada + (fora * 0.8 + frente * 0.5 - cima * 0.4) * p.ombro + (fora * 0.9 - frente * 0.1) * p.cima
		if puxar > 0 then
			polo = polo:Lerp(cima * 0.6 - frente * 0.5 + fora * 0.4, puxar)
		end
		braco(juntas, tronco, lado, barra.Position + eixo * pegada * s, polo, pesoBraco, eixo)
	end
end

-- ------------------------------------------------------------------------------- abdominal no tatame
-- Deitado de costas no tatame, joelhos dobrados e os pés no chão (presos no rolo). Pega as anilhas do chão,
-- põe em cima da barriga segurando com as duas mãos, e cada repetição sobe o tronco (primeiro enrola a parte de
-- cima, depois o quadril dobra) até quase sentar, e deita devagar.
local ABDOMINAL_SOBE = 68 -- graus que o tronco sobe
local ABDOMINAL_ENROLA = 22 -- graus que a parte de cima do tronco enrola
local function posarAbdominalSolo(estado: Estado, agora: number, raiz: BasePart)
	local juntas = estado.juntas
	local tempos = estado.tempos
	for _, j in juntas do
		j.obj.Transform = CFrame.identity
	end
	local m = medidas(estado)
	local rack = estado.rack
	local jRaiz, jCintura, jd, je = juntas.LowerTorso, juntas.UpperTorso, juntas.RightUpperLeg, juntas.LeftUpperLeg
	if not m or not rack or not jRaiz or not jCintura or not jd or not je then
		return
	end
	local escala = m.escala
	local cfRaiz = raiz.CFrame
	local cabeca, rosto, direita = cfRaiz.UpVector, cfRaiz.LookVector, cfRaiz.RightVector
	local t = agora - estado.inicio
	local pesoBraco = if t < tempos.PEGAR + tempos.SEGURAR then suave(t / tempos.PEGAR) else 1
	local p = if t < tempos.PRONTO then 0 else profundidade(estado, agora)
	if estado.falhaInicio then
		p = math.clamp(0.15 * (0.5 - 0.5 * math.cos(math.max(agora - estado.falhaInicio - 0.3, 0) * 3.4)), 0, 1)
	end
	-- o tronco gira em volta do quadril (a junta das coxas); a parte de cima enrola primeiro
	local meio = (jd.c0.Position + je.c0.Position) / 2
	local v = jRaiz.c1:Inverse() * meio
	local sobe = math.rad(ABDOMINAL_SOBE) * suave((p - 0.2) / 0.8)
	local tRaiz = CFrame.new(v) * CFrame.Angles(-sobe, 0, 0) * CFrame.new(-v)
	local rolar, inclinar = balanco(estado, agora, p)
	local tCintura = CFrame.Angles(-math.rad(ABDOMINAL_ENROLA) * suave(p / 0.4) + inclinar, 0, rolar * 0.6)
	por(juntas, "LowerTorso", tRaiz)
	por(juntas, "UpperTorso", tCintura)
	girar(juntas, "Head", -12, 0) -- queixo para o peito, olhando para os joelhos
	local quadrilEmPe = filho(cfRaiz, jRaiz, CFrame.identity)
	local quadril = filho(cfRaiz, jRaiz, tRaiz)
	local tronco = filho(quadril, jCintura, tCintura)
	-- pernas: pés no tatame (para o lado dos pés), joelhos para cima
	local tatame = cfRaiz.Position.Y - 0.42 * escala
	local f = Vector3.new(-cabeca.X, 0, -cabeca.Z).Unit
	local giro = CFrame.lookAlong(Vector3.zero, f) * cfRaiz.Rotation:Inverse()
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local jc, jj, jp = juntas[lado .. "UpperLeg"], juntas[lado .. "LowerLeg"], juntas[lado .. "Foot"]
		if jc and jj and jp then
			local canelaEmPe = filho(filho(quadrilEmPe, jc, CFrame.identity), jj, CFrame.identity)
			local tornozeloEmPe = (canelaEmPe * jp.c0).Position
			local junta = (quadrilEmPe * jc.c0).Position
			local tornozelo = Vector3.new(junta.X, tatame + TORNOZELO * escala, junta.Z) + f * 0.6 * m.perna
			local peAlvo = CFrame.new(tornozelo) * giro * (CFrame.new(-tornozeloEmPe) * filho(canelaEmPe, jp, CFrame.identity))
			plantarPe(juntas, quadril, lado, tornozelo, peAlvo, rosto + direita * s * 0.15)
		end
	end
	-- as anilhas em cima da barriga (empilhadas para fora), seguras pelas bordas
	-- (por fora da barriga: o músculo do abdômen sai da frente do tronco)
	local naBarriga = CFrame.fromMatrix((tronco * CFrame.new(0, -0.35 * escala, -(m.peito + 0.22 * escala))).Position, tronco.LookVector, tronco.UpVector)
	-- já começa com elas na barriga (não precisa pegar do lado)
	local anilhas = naBarriga
	estado.alvoBarra = anilhas
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local mao = anilhas.Position + anilhas.RightVector * 0.15 * escala + tronco.RightVector * s * 0.6 * escala
		braco(juntas, tronco, lado, mao, tronco.RightVector * s - tronco.UpVector * 0.4, pesoBraco)
	end
end

-- ------------------------------------------------------------------------------------------------ esteira
-- Em pé na lona olhando para o painel. Técnica (corrida na esteira): tronco reto com uma leve inclinação para
-- a frente, cotovelos dobrados uns 90 graus balançando para a frente e para trás perto das costelas (sem
-- cruzar na frente do corpo), o pé pousa embaixo do quadril, passadas curtas e rápidas (uns 170-180 passos por
-- minuto correndo). Até 7 km/h caminha: braço quase esticado, joelho dobra pouco e sempre um pé no chão.
-- A velocidade é o atributo Peso (km/h, src/shared/Pesos.luau). Na TIRAR a lona acelera e ele começa.
local CAMINHA_ATE = 7 -- km/h
local function cadencia(kmh: number): number -- passos por minuto
	return if kmh <= CAMINHA_ATE then 95 + kmh * 6 else 150 + kmh * 2
end

local function velocidadeDe(estado: Estado): number
	local v = estado.personagem:GetAttribute("Peso")
	local t = os.clock() - estado.inicio - estado.tempos.PEGAR
	return (if typeof(v) == "number" then v else 8) * suave(t / estado.tempos.TIRAR)
end

local function posarCorrida(estado: Estado, agora: number, raiz: BasePart)
	local juntas = estado.juntas
	for _, j in juntas do
		j.obj.Transform = CFrame.identity
	end
	local escala = estado.personagem:GetScale()
	local alvo = estado.personagem:GetAttribute("Peso")
	local kmh = if typeof(alvo) == "number" then alvo else 8
	local r = suave((agora - estado.inicio - estado.tempos.PEGAR) / estado.tempos.TIRAR) -- 0 parado, 1 no ritmo
	-- a passada anda com a cadência (que pode mudar no meio: soma aos poucos)
	local dt = math.min(agora - (estado.ultimoT or agora), 0.1)
	estado.ultimoT = agora
	estado.fase = ((estado.fase or 0) + dt * cadencia(kmh) / 120 * r) % 1
	local fi = (estado.fase :: number) * 2 * math.pi
	local corre = kmh > CAMINHA_ATE
	-- quanto cada parte mexe (correndo / caminhando)
	local quadrilA = (if corre then 32 else 22) * r
	local joelhoBase = (if corre then 18 else 6) * r
	local joelhoBalanco = (if corre then 80 else 45) * r
	local ombroA = (if corre then 32 else 18) * r
	local cotovelo = (if corre then 88 else 22) * r + 8
	local inclina = (if corre then 7 else 3) * r
	for _, lado in { "Right", "Left" } do
		local f = if lado == "Right" then fi else fi + math.pi
		local s = if lado == "Right" then 1 else -1
		-- coxa: sin > 0 = para a frente. O joelho dobra mais no meio do balanço (a coxa indo para a frente).
		local balanco = math.max(math.cos(f), 0)
		girar(juntas, lado .. "UpperLeg", quadrilA * math.sin(f) + joelhoBase * 0.4, 0)
		girar(juntas, lado .. "LowerLeg", -(joelhoBase + joelhoBalanco * balanco ^ 1.5), 0)
		girar(juntas, lado .. "Foot", 10 * balanco * r - 6 * math.max(-math.sin(f), 0) * r, 0)
		-- braço: contrário à perna do mesmo lado, um pouco aberto (não bate no tronco)
		girar(juntas, lado .. "UpperArm", -ombroA * math.sin(f) + 4 * r, s * 7 * r)
		girar(juntas, lado .. "LowerArm", cotovelo, 0)
		fecharMao(estado.personagem, lado, 0.5 * r)
	end
	-- o pé mais baixo encosta na lona; correndo, entre um pé e outro o corpo sobe um pouco (o voo da corrida)
	local jRaiz = juntas.LowerTorso
	local lona = estado.barra
	if jRaiz and lona then
		local topo = lona.Position.Y + lona.Size.Y / 2
		local cfRaiz = raiz.CFrame
		local quadril = filho(cfRaiz, jRaiz, CFrame.identity)
		local menor = math.huge
		for _, lado in { "Right", "Left" } do
			local jc, jj, jp = juntas[lado .. "UpperLeg"], juntas[lado .. "LowerLeg"], juntas[lado .. "Foot"]
			local pe = estado.personagem:FindFirstChild(lado .. "Foot") :: BasePart?
			if jc and jj and jp and pe then
				local cfPe = filho(filho(filho(quadril, jc, jc.obj.Transform), jj, jj.obj.Transform), jp, jp.obj.Transform)
				for _, x in { -0.5, 0.5 } do
					for _, z in { -0.5, 0.5 } do
						menor = math.min(menor, (cfPe * CFrame.new(pe.Size.X * x, -pe.Size.Y / 2, pe.Size.Z * z)).Position.Y)
					end
				end
			end
		end
		if menor < math.huge then
			local voo = if corre then 0.12 * escala * math.max(math.abs(math.sin(fi)) - 0.6, 0) / 0.4 * r else 0
			local subir = topo + voo - menor
			por(juntas, "LowerTorso", CFrame.new((cfRaiz * jRaiz.c0):VectorToObjectSpace(Vector3.new(0, subir, 0))))
		end
	end
	girar(juntas, "UpperTorso", -inclina, 0)
	girar(juntas, "Head", inclina * 0.8, 0)
end

-- as faixas da lona andam para trás (sai pela ponta de trás e volta pela frente)
local COMPRIMENTO_LONA = 6.4
local function moverLona(estado: Estado)
	local faixas = estado.faixas
	if not faixas or #faixas == 0 then
		return
	end
	local agora = os.clock()
	local dt = math.min(agora - (estado.lonaT or agora), 0.1)
	estado.lonaT = agora
	-- 1 stud = 0,28 m: km/h / 3,6 / 0,28 = studs por segundo
	estado.lonaAndou = ((estado.lonaAndou or 0) + velocidadeDe(estado) / 3.6 / 0.28 * dt) % COMPRIMENTO_LONA
	local passo = COMPRIMENTO_LONA / #faixas
	for k, f in faixas do
		-- de onde a faixa nasceu até onde ela está agora (+Z do lugar original = para trás de quem corre)
		local z = ((k - 0.5) * passo + (estado.lonaAndou :: number)) % COMPRIMENTO_LONA - (k - 0.5) * passo
		f.parte.CFrame = f.cf * CFrame.new(0, 0, z)
	end
end

-- o que os exercícios em módulo próprio usam daqui
local UTIL = {
	medidas = medidas, suave = suave, profundidade = profundidade, balanco = balanco, por = por, girar = girar, filho = filho,
	plantarPe = plantarPe, braco = braco,
	carga = function(estado: Estado): number
		return Execucao.carga(ritmoDaRep(estado))
	end,
}

-- antes da física: pose (substitui a animação de ficar parado)
RunService.PreSimulation:Connect(function()
	local agora = os.clock()
	for personagem, estado in ativos do
		pararAnimacoes(personagem)
		local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
		if raiz and estado.rack then
			if estado.proximaRep and agora >= estado.proximaRep then
				comecarRep(estado, estado.proximaRep :: number)
				estado.proximaRep = nil
			end
			if estado.exercicio == "Supino" then
				posarSupino(estado, agora, raiz)
			elseif estado.exercicio == "SupinoHalteres" or estado.exercicio == "SupinoInclinado" then
				posarSupinoHalteres(estado, agora, raiz)
			elseif ROSCAS[estado.exercicio] then
				posarRosca(estado, agora, raiz)
			elseif MAQUINAS[estado.exercicio] then
				posarMaquina(estado, agora, raiz)
			elseif BARRA_CHAO[estado.exercicio] then
				posarChao(estado, agora, raiz)
			elseif estado.exercicio == "PedraAtlas" then
				PedraAtlas.posar(estado, agora, raiz, ritmoDaRep(estado), cadeia, plantarPe)
			elseif estado.exercicio == "EscudoAres" then
				EscudoAres.posar(estado, agora, raiz, UTIL)
			elseif estado.exercicio == "AbdominalSolo" then
				posarAbdominalSolo(estado, agora, raiz)
			elseif estado.exercicio == "Corrida" then
				posarCorrida(estado, agora, raiz)
			else
				posarAgachamento(estado, agora, raiz)
			end
			if estado.exercicio ~= "PedraAtlas" then
				Execucao.eventos(estado, agora, ritmoDaRep(estado))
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
		if estado.halterEsquerdo and estado.alvoEsquerdo then
			estado.halterEsquerdo.CFrame = estado.alvoEsquerdo
		end
		moverPilha(estado, profundidade(estado, os.clock()) * 1.4)
		moverLona(estado)
		-- os cabos: da polia até a peça que anda (ou o came dela), da polia até a placa de cima da pilha, e as
		-- pontas da corda, da presilha até cada mão
		local alvo = estado.alvoBarra
		for _, c in estado.cabos or {} do
			local de: Vector3?, ate: Vector3? = nil, nil
			local polia = c.parte:GetAttribute("Polia")
			if c.tipo == "CaboMovel" and alvo and typeof(polia) == "Vector3" then
				local ponta = c.parte:GetAttribute("Ponta")
				de, ate = polia, if typeof(ponta) == "Vector3" then alvo:PointToWorldSpace(ponta) else alvo.Position
			elseif c.tipo == "CaboPilha" and typeof(polia) == "Vector3" and estado.pilha and estado.pilha[1] then
				local topo = estado.pilha[1].parte
				de, ate = polia, Vector3.new(polia.X, topo.Position.Y + topo.Size.Y / 2, polia.Z)
			elseif c.tipo == "Corda" and alvo and estado.maosAgora then
				-- até onde a mão está de verdade (o meio da pegada dela), não até onde ela tentou chegar
				local lado = c.parte:GetAttribute("Lado")
				local mao = if typeof(lado) == "string" then estado.personagem:FindFirstChild(lado .. "Hand") else nil
				if mao and mao:IsA("BasePart") then
					de, ate = alvo.Position, mao.CFrame:PointToWorldSpace((pegadaDe(mao)))
				end
			end
			if de and ate and (ate - de).Magnitude > 0.01 then
				c.parte.Size = Vector3.new(c.parte.Size.X, c.parte.Size.Y, (ate - de).Magnitude)
				c.parte.CFrame = CFrame.lookAt((de + ate) / 2, ate)
			end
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
for _, rival in CollectionService:GetTagged("Rival") do
	vigiar(rival :: Model)
end
CollectionService:GetInstanceAddedSignal("Rival"):Connect(function(rival)
	vigiar(rival :: Model)
end)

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

-- PAINEL DE PESO (estilo da academia, src/client/Estilo.luau). Nas barras: um botão por anilha (cor e tamanho do
-- peso) que põe uma de cada lado, "Tirar" e "Limpar", até 10 por lado. Nas máquinas: - e +. Em cima o peso
-- grande e as repetições. O servidor confere tudo (src/server/Barra.luau) e limita à força do jogador.
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local COR = Estilo.COR
local mudarPeso = ReplicatedStorage:WaitForChild("MudarPeso") :: RemoteEvent
local eventoAnilhas = ReplicatedStorage:WaitForChild("Anilhas") :: RemoteEvent
local tela = Estilo.novo("ScreenGui", { Name = "PesoGui", ResetOnSpawn = false, Enabled = false, IgnoreGuiInset = true })
local painel = Estilo.novo("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), Size = UDim2.fromOffset(640, 196),
	BackgroundColor3 = COR.fundo, BackgroundTransparency = 0.05, Parent = tela }, { Estilo.canto(12) })
Estilo.marmorizar(painel, 12)
Estilo.moldura(painel, 12, true)
local escalaPainel = Estilo.novo("UIScale", { Parent = painel })
local function ajustarPainel()
	local camera = Workspace.CurrentCamera
	if camera then
		escalaPainel.Scale = math.clamp(math.min(camera.ViewportSize.Y / 900, camera.ViewportSize.X / 700), 0.55, 1.15)
	end
end
ajustarPainel()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustarPainel)
end
local textoPeso = Estilo.rotulo({ Text = "", Size = UDim2.fromOffset(260, 52), Position = UDim2.fromOffset(190, 8), TextColor3 = COR.ouro, TextSize = 46, Parent = painel })
local textoMax = Estilo.rotulo({ Text = "", Size = UDim2.fromOffset(260, 18), Position = UDim2.fromOffset(190, 60), TextColor3 = COR.apagado, TextSize = 16, Parent = painel })
local caixaReps = Estilo.novo("Frame", { Size = UDim2.fromOffset(150, 64), Position = UDim2.fromOffset(14, 12), BackgroundColor3 = COR.fundoClaro, Parent = painel }, { Estilo.canto(12) })
local textoReps = Estilo.rotulo({ Text = "0", Size = UDim2.new(1, 0, 0, 38), Position = UDim2.fromOffset(0, 4), TextSize = 36, Parent = caixaReps })
Estilo.rotulo({ Text = "Repetições", Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 42), TextColor3 = COR.apagado, TextSize = 16, Parent = caixaReps })
local textoLado = Estilo.rotulo({ Text = "", Size = UDim2.fromOffset(150, 20), Position = UDim2.new(1, -164, 0, 14), TextColor3 = COR.apagado, TextSize = 16, Parent = painel })

-- barras: as anilhas
local areaAnilhas = Estilo.novo("ScrollingFrame", { Position = UDim2.fromOffset(14, 88), Size = UDim2.new(1, -28, 0, 96), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 4, ScrollBarImageColor3 = COR.ouro, ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X,
	CanvasSize = UDim2.new(), Parent = painel }, {
	Estilo.novo("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }),
})
local botoesAnilha: { [number]: TextButton } = {}
Estilo.botao({ Text = "Limpar", Size = UDim2.fromOffset(84, 40), LayoutOrder = 0, TextSize = 18, Parent = areaAnilhas }, COR.vermelho, function()
	eventoAnilhas:FireServer("limpar")
end)
Estilo.botao({ Text = "Tirar", Size = UDim2.fromOffset(74, 40), LayoutOrder = 1, TextSize = 18, Parent = areaAnilhas }, COR.laranja, function()
	eventoAnilhas:FireServer("tirar")
end)
for i, a in Pesos.ANILHAS do
	-- o botão é a anilha vista de lado: redondo, na cor dela, maior quanto mais pesada
	local d = math.floor(52 + (a.raio - 0.45) * 36)
	local b = Estilo.botao({ Size = UDim2.fromOffset(d, d), LayoutOrder = 10 + i, Parent = areaAnilhas }, a.cor, function()
		eventoAnilhas:FireServer("por", a.kg)
	end)
	local cantoAnilha = b:FindFirstChildOfClass("UICorner") :: UICorner
	cantoAnilha.CornerRadius = UDim.new(0.5, 0)
	local escuro = a.cor.R + a.cor.G + a.cor.B < 1.6
	Estilo.novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.26, 0.26), BackgroundColor3 = Color3.fromRGB(200, 200, 205), Parent = b }, { Estilo.canto(100) })
	local t = Estilo.rotulo({ Text = if a.kg >= 1000 then `{a.kg // 1000}t` else tostring(a.kg), Size = UDim2.new(1, -6, 0, 18), Position = UDim2.new(0, 3, 0, 3), TextSize = 16,
		TextColor3 = if escuro then Color3.new(1, 1, 1) else Color3.fromRGB(30, 30, 30), Parent = b })
	t.ZIndex = 3
	botoesAnilha[a.kg] = b
end

-- máquinas: - e +
local areaMaquina = Estilo.novo("Frame", { Position = UDim2.fromOffset(14, 88), Size = UDim2.new(1, -28, 0, 96), BackgroundTransparency = 1, Parent = painel })
Estilo.botao({ Text = "−", Size = UDim2.fromOffset(120, 70), Position = UDim2.new(0.5, -130, 0, 12), TextSize = 44, Parent = areaMaquina }, COR.vermelho, function()
	mudarPeso:FireServer(-1)
end)
Estilo.botao({ Text = "+", Size = UDim2.fromOffset(120, 70), Position = UDim2.new(0.5, 10, 0, 12), TextSize = 44, Parent = areaMaquina }, COR.verde, function()
	mudarPeso:FireServer(1)
end)
tela.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local reps = 0
local function mostrarPainel()
	local personagem = Players.LocalPlayer.Character
	local peso = personagem and personagem:GetAttribute("Peso")
	local maximo = personagem and personagem:GetAttribute("PesoMax")
	local exercicio = personagem and personagem:GetAttribute("Exercicio")
	local anilhas = personagem and personagem:GetAttribute("Anilhas")
	local config = if typeof(exercicio) == "string" then Pesos.EXERCICIOS[exercicio] else nil
	tela.Enabled = typeof(peso) == "number" and config ~= nil and not (personagem and personagem:GetAttribute("EmProva"))
	if not tela.Enabled or not config or typeof(peso) ~= "number" then
		return
	end
	local barra = typeof(anilhas) == "string"
	areaAnilhas.Visible = barra
	areaMaquina.Visible = not barra
	local unidade = config.unidade or "kg"
	textoPeso.Text = `{peso} {unidade}{if config.halteres then " cada" else ""}`
	local demais = typeof(maximo) == "number" and peso > maximo
	textoMax.Text = if demais then `PESADO DEMAIS! sua força: {math.floor(maximo :: number)} {unidade}`
		elseif typeof(maximo) == "number" then `sua força: {math.floor(maximo)} {unidade}` else ""
	textoMax.TextColor3 = if demais then COR.vermelho else COR.apagado
	textoReps.Text = tostring(reps)
	if barra then
		local lista = if anilhas == "" then {} else string.split(anilhas :: string, ",")
		textoLado.Text = `{#lista}/{Pesos.ANILHAS_POR_LADO} por lado`
		-- o número grande fica da cor da anilha mais pesada
		textoPeso.TextColor3 = if #lista > 0 then Pesos.cor(tonumber(lista[1]) or 0) else COR.ouro
		-- dá para passar da força (aí ele falha); só apaga tudo quando os 10 por lado já estão na barra
		for _, b in botoesAnilha do
			b.BackgroundTransparency = if #lista < Pesos.ANILHAS_POR_LADO then 0 else 0.6
		end
	else
		textoLado.Text = ""
		textoPeso.TextColor3 = if config.unidade then COR.ouro else Pesos.cor(peso)
	end
end
local function vigiarPainel(personagem: Model)
	reps = 0
	for _, nome in { "Peso", "PesoMax", "Exercicio", "Anilhas", "EmProva" } do
		personagem:GetAttributeChangedSignal(nome):Connect(mostrarPainel)
	end
	personagem:GetAttributeChangedSignal("Exercicio"):Connect(function()
		reps = 0
		mostrarPainel()
	end)
	mostrarPainel()
end
Players.LocalPlayer:GetAttributeChangedSignal("UltimaRep"):Connect(function()
	if tela.Enabled then
		reps += 1
		mostrarPainel()
		local escala = textoReps:FindFirstChildOfClass("UIScale") or Estilo.novo("UIScale", { Parent = textoReps })
		escala.Scale = 1.4
		TweenService:Create(escala, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end)
Players.LocalPlayer.CharacterAdded:Connect(vigiarPainel)
if Players.LocalPlayer.Character then
	vigiarPainel(Players.LocalPlayer.Character)
end

-- HALTERES NA MÃO: quem está com um par do rack (atributo ParHalter) leva um halter em cada mão, com os dedos
-- fechados, enquanto anda (em cada tela, para todos os jogadores). Quando guarda, eles voltam para o rack.
local carregando: { [Model]: Model } = {} -- personagem -> par

local function devolverAoRack(par: Model)
	for _, nome in { "Direito", "Esquerdo" } do
		local h = parte(par, nome)
		local cf = h and h:GetAttribute("Lugar")
		if h and typeof(cf) == "CFrame" then
			h.CFrame = cf
		end
	end
end

RunService.PreRender:Connect(function()
	for _, player in Players:GetPlayers() do
		local personagem = player.Character
		local par = personagem and parDe(personagem, "ParHalter")
		if personagem and par and not ativos[personagem] then
			carregando[personagem] = par
			for lado, nome in { Right = "Direito", Left = "Esquerdo" } do
				local mao, h = parte(personagem, lado .. "Hand"), parte(par, nome)
				if mao and h then
					h.CFrame = naMao(mao)
				end
				fecharMao(personagem, lado, 1)
			end
		end
	end
	for personagem, par in carregando do
		if personagem.Parent == nil or parDe(personagem, "ParHalter") ~= par then
			carregando[personagem] = nil
			devolverAoRack(par)
			fecharMao(personagem, "Right", 0)
			fecharMao(personagem, "Left", 0)
		end
	end
end)

-- Carregando: os braços ficam esticados para baixo com o peso (as pernas continuam andando). Depois da
-- animação (PreSimulation), só os braços; um pouco abertos para os halteres não baterem nas coxas.
local juntasCarregando: { [Model]: Juntas } = {}
local ABRIR_BRACO = math.rad(8)
-- ROSCA LIVRE (em pé, com os halteres do rack): cada repetição de "RoscaDireta" fora do banco. Vem do atributo
-- UltimaRep do dono, então todos veem. As pernas continuam andando; a pose é do tronco para cima:
-- Pegada MARTELO: as palmas ficam viradas uma para a outra do começo ao fim (a mão não gira).
--   preparar (0,13 s)  peito um pouco para a frente, ombros firmam
--   subir              cotovelo parado do lado do corpo; o pulso cede com o peso; pesado: trava no meio, o tronco ajuda indo para trás e um braço atrasa
--   apertar            antebraço a ROSCA_SOBE graus (mão na altura do peito), pulso fecha, cotovelo um pouco à frente
--   descer             com controle; no fim os braços esticam e o corpo assenta
local ROSCA_LIVRE = 1.3 -- s no total, com qualquer peso (o mesmo do servidor, src/server/Halteres.luau)
local ROSCA_PREPARA, ROSCA_IDA, ROSCA_APERTA, ROSCA_VOLTA = 0.13, 0.55, 0.12, 0.5
local ROSCA_BAIXO, ROSCA_SOBE = 6, 112 -- graus do cotovelo
type RoscaLivre = { inicio: number, lento: number }
local roscaInicio: { [Model]: RoscaLivre } = {}
local ultimaVista: { [Model]: string } = {}

-- a rosca em andamento e há quantos segundos ela começou
local function roscaAgora(personagem: Model, agora: number): (RoscaLivre?, number)
	local dono = Players:GetPlayerFromCharacter(personagem)
	local valor = dono and dono:GetAttribute("UltimaRep")
	local atual = if typeof(valor) == "string" then valor else ""
	if ultimaVista[personagem] == nil then
		ultimaVista[personagem] = atual -- o que já estava antes de pegar os halteres não é uma rosca nova
	elseif atual ~= ultimaVista[personagem] then
		ultimaVista[personagem] = atual
		if string.sub(atual, 1, 12) == "RoscaDireta:" then
			local lento = ritmo(personagem)
			roscaInicio[personagem] = { inicio = agora, lento = lento }
			local raiz = parte(personagem, "HumanoidRootPart")
			if raiz then
				local carga = Execucao.carga(lento)
				local e = EfeitosTreino.criar(raiz.Position, 1)
				EfeitosTreino.tocar(e, "metal", 0.12 + 0.2 * carga, 1.25 - 0.3 * carga)
				if carga > 0.45 then
					EfeitosTreino.tocar(e, "esforco", 1.5 + 2 * carga, 0.95 - 0.12 * carga)
				end
				EfeitosTreino.soltar(e)
			end
		end
	end
	local r = roscaInicio[personagem]
	if r and agora - r.inicio >= ROSCA_LIVRE then
		roscaInicio[personagem] = nil
		return nil, 0
	end
	return r, if r then agora - r.inicio else 0
end

local function posarRoscaLivre(personagem: Model, juntas: Juntas, agora: number)
	local r, t = roscaAgora(personagem, agora)
	local lento = if r then r.lento else 1
	local carga = Execucao.carga(lento)
	-- o mesmo andamento dos outros exercícios, mas dentro do tempo fixo (por isso divide pelo "lento")
	local tempos = { DESCER = ROSCA_IDA / lento, EMBAIXO = ROSCA_APERTA / lento, SUBIR = ROSCA_VOLTA / lento }
	local function em(atraso: number): (number, string)
		if not r then
			return 0, "parado"
		end
		-- quem começa atrasado anda um pouco mais rápido e termina junto
		local total = ROSCA_IDA + ROSCA_APERTA + ROSCA_VOLTA
		return Execucao.andamento("RoscaDireta", tempos, lento, (t - ROSCA_PREPARA - atraso) * total / (total - atraso))
	end
	local p, fase = em(0)
	local meio = math.sin(math.pi * p) -- 1 na metade do caminho, onde o peso mais puxa
	local subindo = if fase == "ida" then 1 else 0.35
	local rolar = if r then Execucao.balanco({}, agora, lento, p) else 0
	if r then
		-- entra e sai aos poucos por cima da animação de ficar parado / andar
		local peso = math.min(t / ROSCA_PREPARA, (ROSCA_LIVRE - t) / 0.15, 1)
		local prepara = math.sin(math.pi * math.clamp(t / (ROSCA_PREPARA * 2), 0, 1))
		local assenta = math.sin(math.pi * math.clamp((t - ROSCA_LIVRE + 0.25) / 0.25, 0, 1))
		-- graus: + para trás
		local tronco = -(3 + 3 * carga) * prepara + (2 + 7 * carga) * meio * subindo + 1.5 * p - 2 * assenta
		for nome, alvo in { UpperTorso = CFrame.Angles(math.rad(tronco), 0, rolar), Head = CFrame.Angles(math.rad(-tronco * 0.6 - 6 * p), 0, -rolar * 0.7) } do
			local j = juntas[nome]
			if j then
				por(juntas, nome, j.obj.Transform:Lerp(alvo, math.clamp(peso, 0, 1)))
			end
		end
	end
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		-- o braço esquerdo vem um nada depois; com peso, mais
		local q = if s == 1 then p else (em(0.02 + 0.035 * carga))
		local meioQ = math.sin(math.pi * q)
		-- cotovelo: um pouco para trás no começo da subida, um pouco à frente no aperto
		local ombro = -5 * meioQ * (1 - q) + 9 * q * q
		por(juntas, lado .. "UpperArm", CFrame.Angles(math.rad(ombro), 0, s * ABRIR_BRACO * (1 - 0.3 * q)))
		local dobra = if r then ROSCA_BAIXO * math.min(t / ROSCA_PREPARA, (ROSCA_LIVRE - t) / 0.15, 1) * (1 - q) + ROSCA_SOBE * q else 0
		por(juntas, lado .. "LowerArm", CFrame.Angles(math.rad(dobra), 0, 0))
		-- pulso: cede com o peso no meio, fecha no aperto (o polegar vem na direção do ombro)
		local pulso = -(5 + 9 * carga) * meioQ + 10 * q ^ 3
		por(juntas, lado .. "Hand", CFrame.Angles(math.rad(pulso), 0, 0))
	end
end

RunService.PreSimulation:Connect(function()
	for personagem in juntasCarregando do
		if not carregando[personagem] or ativos[personagem] then
			juntasCarregando[personagem] = nil
			roscaInicio[personagem] = nil
			ultimaVista[personagem] = nil
		end
	end
	for personagem in carregando do
		if not ativos[personagem] and personagem.Parent then
			local juntas = juntasCarregando[personagem] or juntasDe(personagem)
			juntasCarregando[personagem] = juntas
			posarRoscaLivre(personagem, juntas, os.clock())
		end
	end
end)

-- clique (ou toque) com os halteres na mão, fora de aparelho: uma rosca direta (o servidor confere e limita)
local roscaLivre = ReplicatedStorage:WaitForChild("RoscaLivre") :: RemoteEvent
UserInputService.InputBegan:Connect(function(entrada: InputObject, usadoPelaTela: boolean)
	local personagem = Players.LocalPlayer.Character
	if usadoPelaTela or not personagem or not carregando[personagem] or ativos[personagem] or roscaInicio[personagem] then
		return
	end
	if entrada.UserInputType == Enum.UserInputType.MouseButton1 or entrada.UserInputType == Enum.UserInputType.Touch then
		roscaLivre:FireServer()
	end
end)

-- RACK: passar o mouse em cima de um par mostra o peso; segurar o clique (ou o dedo) pega
local SEGURAR_PARA_PEGAR = 0.45
local DISTANCIA_RACK = 10 -- a mesma do servidor (src/server/Halteres.luau)
local pegar = ReplicatedStorage:WaitForChild("PegarHalter") :: RemoteEvent
local eu = Players.LocalPlayer
local guiEu = eu:WaitForChild("PlayerGui")

local etiqueta = Instance.new("BillboardGui")
etiqueta.Name = "PesoDoHalter"
etiqueta.Size = UDim2.fromOffset(160, 50)
etiqueta.StudsOffsetWorldSpace = Vector3.new(0, 1.4, 0)
etiqueta.AlwaysOnTop = true
etiqueta.Enabled = false
local textoEtiqueta = Instance.new("TextLabel")
textoEtiqueta.Size = UDim2.fromScale(1, 1)
textoEtiqueta.BackgroundTransparency = 1
textoEtiqueta.Font = Enum.Font.GothamBlack
textoEtiqueta.TextScaled = true
textoEtiqueta.TextColor3 = Color3.new(1, 1, 1)
textoEtiqueta.TextStrokeTransparency = 0.3
textoEtiqueta.Parent = etiqueta
etiqueta.Parent = guiEu

local function paresDoRack(): Instance?
	local academia = Workspace:FindFirstChild("Academia")
	local rack = academia and academia:FindFirstChild("RackHalteres")
	return rack and rack:FindFirstChild("Pares")
end

-- o par que está embaixo do mouse / do dedo (menos os que alguém está carregando)
local function parNoRaio(raio: Ray): Model?
	local pares = paresDoRack()
	if not pares then
		return nil
	end
	local filtro = RaycastParams.new()
	filtro.FilterType = Enum.RaycastFilterType.Include
	filtro.FilterDescendantsInstances = { pares }
	local acerto = Workspace:Raycast(raio.Origin, raio.Direction * 80, filtro)
	local coisa: Instance? = acerto and acerto.Instance
	while coisa and coisa.Parent ~= pares do
		coisa = coisa.Parent
	end
	for _, carregado in carregando do
		if carregado == coisa then
			return nil
		end
	end
	return if coisa and coisa:IsA("Model") then coisa else nil
end

local function raioDoMouse(): Ray
	local m = UserInputService:GetMouseLocation()
	return Workspace.CurrentCamera:ViewportPointToRay(m.X, m.Y)
end

local function livreParaPegar(): boolean
	local personagem = eu.Character
	return personagem ~= nil and not personagem:GetAttribute("ParHalter") and not personagem:GetAttribute("Exercicio")
end

local function pertoDoPar(par: Model): boolean
	local raiz = eu.Character and parte(eu.Character, "HumanoidRootPart")
	local d = parte(par, "Direito")
	return raiz ~= nil and d ~= nil and (raiz.Position - d.Position).Magnitude <= DISTANCIA_RACK
end

local apertado: { par: Model, desde: number, raio: Ray?, toque: boolean }? = nil

UserInputService.InputBegan:Connect(function(entrada: InputObject, usadoPelaTela: boolean)
	if usadoPelaTela or not livreParaPegar() then
		return
	end
	local raio: Ray? = nil
	if entrada.UserInputType == Enum.UserInputType.MouseButton1 then
		raio = raioDoMouse()
	elseif entrada.UserInputType == Enum.UserInputType.Touch then
		raio = Workspace.CurrentCamera:ScreenPointToRay(entrada.Position.X, entrada.Position.Y)
	end
	local par = raio and parNoRaio(raio)
	if par then
		local toque = entrada.UserInputType == Enum.UserInputType.Touch
		apertado = { par = par, desde = os.clock(), raio = if toque then raio else nil, toque = toque }
	end
end)
UserInputService.InputEnded:Connect(function(entrada: InputObject)
	if entrada.UserInputType == Enum.UserInputType.MouseButton1 or entrada.UserInputType == Enum.UserInputType.Touch then
		apertado = nil
	end
end)

RunService.RenderStepped:Connect(function()
	local livre = livreParaPegar()
	local segurado = apertado
	local par: Model? = nil
	if livre and segurado then
		-- continua em cima do mesmo par (o dedo não tem "mouse em cima": vale onde tocou)
		par = if segurado.toque then segurado.par else parNoRaio(raioDoMouse())
		if par ~= segurado.par then
			apertado, segurado = nil, nil
		end
	elseif livre and UserInputService.MouseEnabled then
		par = parNoRaio(raioDoMouse())
	end
	if not par then
		etiqueta.Enabled = false
		return
	end
	local kg = par:GetAttribute("Kg")
	local perto = pertoDoPar(par)
	etiqueta.Adornee = parte(par, "Direito")
	etiqueta.Enabled = true
	textoEtiqueta.TextColor3 = if perto then Color3.new(1, 1, 1) else Color3.fromRGB(190, 190, 190)
	textoEtiqueta.Text = if not perto then `{kg} kg\nchegue mais perto` elseif segurado then `{kg} kg…` else `{kg} kg`
	if segurado and perto and os.clock() - segurado.desde >= SEGURAR_PARA_PEGAR then
		apertado = nil
		pegar:FireServer(par)
	end
end)

-- O "Guardar halteres" (E) do rack só aparece para quem está com halteres na mão
RunService.Heartbeat:Connect(function()
	local pares = paresDoRack()
	local guardar = pares and pares.Parent and pares.Parent:FindFirstChild("Guardar", true)
	local personagem = eu.Character
	if guardar and guardar:IsA("ProximityPrompt") then
		guardar.Enabled = personagem ~= nil and personagem:GetAttribute("ParHalter") ~= nil and not personagem:GetAttribute("Exercicio")
	end
end)

-- BANCO AJUSTÁVEL: perto dele, com halteres na mão, aparece o menu de exercícios
local DISTANCIA_BANCO = 8 -- a mesma do servidor
local usarBanco = ReplicatedStorage:WaitForChild("UsarBanco") :: RemoteEvent
local menuBanco = Instance.new("ScreenGui")
menuBanco.Name = "BancoGui"
menuBanco.ResetOnSpawn = false
menuBanco.Enabled = false
local caixa = Instance.new("Frame")
caixa.AnchorPoint = Vector2.new(0.5, 1)
caixa.Position = UDim2.new(0.5, 0, 1, -24)
caixa.Size = UDim2.fromOffset(540, 60)
caixa.BackgroundTransparency = 1
caixa.Parent = menuBanco
local lista = Instance.new("UIListLayout")
lista.FillDirection = Enum.FillDirection.Horizontal
lista.HorizontalAlignment = Enum.HorizontalAlignment.Center
lista.Padding = UDim.new(0, 10)
lista.Parent = caixa
for _, opcao in { { "RoscaDireta", "Rosca direta" }, { "SupinoHalteres", "Supino reto" }, { "SupinoInclinado", "Supino inclinado" } } do
	local botao = Instance.new("TextButton")
	botao.Size = UDim2.fromOffset(170, 56)
	botao.BackgroundColor3 = Color3.fromRGB(212, 168, 70)
	botao.Font = Enum.Font.GothamBold
	botao.TextScaled = true
	botao.TextColor3 = Color3.fromRGB(20, 20, 24)
	botao.Text = opcao[2]
	botao.Parent = caixa
	Instance.new("UICorner").Parent = botao
	botao.Activated:Connect(function()
		usarBanco:FireServer(opcao[1])
	end)
end
menuBanco.Parent = guiEu

-- assentos dos bancos ajustáveis (BancoAjustavel, BancoAjustavel2, ...): procurados a cada 3 s, não a cada
-- quadro (o mapa pode ainda estar chegando na primeira procura)
local assentosBanco: { BasePart } = {}
local procurouBancos = -math.huge
RunService.Heartbeat:Connect(function()
	local personagem = eu.Character
	local raiz = personagem and parte(personagem, "HumanoidRootPart")
	if os.clock() - procurouBancos > 3 then
		procurouBancos = os.clock()
		table.clear(assentosBanco)
		local academia = Workspace:FindFirstChild("Academia")
		for _, filho in (if academia then academia:GetChildren() else {}) do
			local a = if string.sub(filho.Name, 1, 14) == "BancoAjustavel" then parte(filho, "Assento") else nil
			if a then
				table.insert(assentosBanco, a)
			end
		end
	end
	-- o mais perto
	local assento: BasePart? = nil
	for _, a in (if raiz then assentosBanco else {}) do
		if raiz and (not assento or (a.Position - raiz.Position).Magnitude < (assento.Position - raiz.Position).Magnitude) then
			assento = a
		end
	end
	menuBanco.Enabled = personagem ~= nil and raiz ~= nil and assento ~= nil
		and personagem:GetAttribute("ParHalter") ~= nil and not personagem:GetAttribute("Exercicio")
		and (raiz.Position - assento.Position).Magnitude <= DISTANCIA_BANCO
end)

-- No aparelho o aviso do E some (o servidor desliga o prompt), mas o E continua fazendo a repetição
UserInputService.InputBegan:Connect(function(entrada: InputObject, usadoPelaTela: boolean)
	if not usadoPelaTela and entrada.KeyCode == Enum.KeyCode.E and noAparelho() then
		repeticao:FireServer()
	end
end)

-- AVISOS do servidor ("muito pesado", "guarde os halteres primeiro"...)
local avisoGui = Instance.new("ScreenGui")
avisoGui.Name = "AvisoGui"
avisoGui.ResetOnSpawn = false
local aviso = Instance.new("TextLabel")
aviso.AnchorPoint = Vector2.new(0.5, 0.5)
aviso.Position = UDim2.fromScale(0.5, 0.3)
aviso.Size = UDim2.fromOffset(520, 50)
aviso.BackgroundTransparency = 1
aviso.Font = Enum.Font.GothamBlack
aviso.TextScaled = true
aviso.TextColor3 = Color3.fromRGB(255, 90, 80)
aviso.TextStrokeTransparency = 0.2
aviso.Visible = false
aviso.Parent = avisoGui
avisoGui.Parent = guiEu
local avisoAtual = 0
;(ReplicatedStorage:WaitForChild("Aviso") :: RemoteEvent).OnClientEvent:Connect(function(texto: string)
	avisoAtual += 1
	local este = avisoAtual
	aviso.Text = texto
	aviso.Visible = true
	task.delay(2.5, function()
		if avisoAtual == este then
			aviso.Visible = false
		end
	end)
end)
