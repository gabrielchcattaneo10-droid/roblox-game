--!strict
-- ANIMAÇÃO DO SUPINO (em cada tela, para todos os jogadores deitados no banco).
-- O servidor (src/server/Supino.luau) deita o personagem e marca o atributo Exercicio = "Supino".
-- Aqui, na ordem (tempos em src/shared/TemposSupino.luau):
--   1. as duas mãos sobem e encostam na barra, que continua parada no suporte;
--   2. seguram um instante;
--   3. tiram a barra do suporte e levam até em cima dos ombros, braços esticados;
--   4. cada repetição (atributo UltimaRep do jogador) desce a barra até o peito e empurra de volta.
-- Os braços são calculados para a mão chegar exatamente na barra (IK de dois ossos: ombro e cotovelo),
-- com os cotovelos abertos para os lados. Funciona com as juntas do corpo novo (AnimationConstraint)
-- e com Motor6D.
-- Deitado: clique (ou toque na tela) faz uma repetição; Espaço (pular) levanta do banco.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Tempos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TemposSupino"))

local PEGADA = 1.45 -- metade da distância entre as mãos na barra (um pouco mais aberta que os ombros), escala 1
local ESTICADO = 0.97 -- em cima o braço fica quase todo esticado (sem travar o cotovelo)
-- Embaixo, o centro da barra fica a esta altura da linha dos ombros (frente do peito + raio da barra):
-- no corpo comum o peito está 0,27 acima da linha dos ombros; no 100% uns 0,5.
local PEITO = 0.42 -- escala 1
local PEITO_MUSCULO = 0.25 -- quanto o peito cresce até 100% (a barra encosta no peito maior)
local DESCE_PARA_OS_PES = 0.35 -- a barra desce no meio do peito, um pouco abaixo da linha dos ombros
local QUADRIL_ABERTO = 32 -- pernas para os lados do banco
local JOELHO = 85 -- pés no chão

-- Uma junta qualquer: Motor6D (C0/C1) ou AnimationConstraint (Attachment0/1). Nas duas,
-- Part1.CFrame = Part0.CFrame * c0 * Transform * c1:Inverse()
type Junta = { obj: Motor6D | AnimationConstraint, c0: CFrame, c1: CFrame }

type Estado = {
	personagem: Model,
	inicio: number,
	repInicio: number,
	proximaRep: number?, -- clique no meio de uma repetição: começa assim que ela acabar
	juntas: { [string]: Junta },
	barra: BasePart?,
	rack: CFrame?,
	alvoBarra: CFrame?,
	conexoes: { RBXScriptConnection },
}

local ativos: { [Model]: Estado } = {}

local function suave(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 = braços esticados (barra em cima), 1 = barra no peito
local function profundidade(estado: Estado, agora: number): number
	local t = agora - estado.repInicio
	if t < 0 then
		return 0
	elseif t < Tempos.DESCER then
		return suave(t / Tempos.DESCER)
	elseif t < Tempos.DESCER + Tempos.EMBAIXO then
		return 1
	end
	return 1 - suave((t - Tempos.DESCER - Tempos.EMBAIXO) / Tempos.SUBIR)
end

local function juntasDe(personagem: Model): { [string]: Junta }
	local juntas: { [string]: Junta } = {}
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

local function por(juntas: { [string]: Junta }, parte: string, transform: CFrame)
	local j = juntas[parte]
	if j then
		j.obj.Transform = transform
	end
end

local function girar(juntas: { [string]: Junta }, parte: string, x: number, z: number)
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

-- Transforms do ombro e do cotovelo para o centro da mão chegar em "alvo", com o cotovelo para "polo"
local function braco(juntas: { [string]: Junta }, tronco: CFrame, lado: string, alvo: Vector3, polo: Vector3): (CFrame?, CFrame?)
	local jo, jc, jp = juntas[lado .. "UpperArm"], juntas[lado .. "LowerArm"], juntas[lado .. "Hand"]
	if not jo or not jc or not jp then
		return nil, nil
	end
	local ombro = (tronco * jo.c0).Position
	-- ossos no espaço de cada parte
	local b1 = jc.c0.Position - jo.c1.Position -- ombro -> cotovelo (no braço)
	local b2 = jp.c0.Position - jc.c1.Position -- cotovelo -> pulso (no antebraço)
	local l1, l2, lm = b1.Magnitude, b2.Magnitude, jp.c1.Position.Magnitude -- lm: pulso -> centro da mão
	-- o pulso fica antes do alvo, na direção do antebraço (2 passadas para acertar essa direção)
	local dirMao = (alvo - ombro).Unit
	local cotovelo, pulso = ombro, alvo
	for _ = 1, 2 do
		pulso = alvo - dirMao * lm
		local para = pulso - ombro
		local dist = math.clamp(para.Magnitude, math.abs(l1 - l2) + 0.01, (l1 + l2) * 0.999)
		local u = para.Unit
		pulso = ombro + u * dist
		local a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
		local h = math.sqrt(math.max(l1 * l1 - a * a, 0))
		local q = polo - u * polo:Dot(u)
		q = if q.Magnitude > 1e-4 then q.Unit else u:Cross(Vector3.yAxis).Unit
		cotovelo = ombro + u * a + q * h
		dirMao = (pulso - cotovelo).Unit
	end
	local d1 = (cotovelo - ombro).Unit
	local d2 = (pulso - cotovelo).Unit
	-- eixo da dobra do cotovelo (no corpo em pé é o +X da parte: o antebraço dobra para a frente)
	local n = d1:Cross(d2)
	n = if n.Magnitude > 1e-3 then n.Unit else d1:Cross(polo).Unit
	local r1 = giro(b1.Unit, Vector3.xAxis, d1, n)
	local cfBraco = r1 + (ombro - r1 * jo.c1.Position)
	local r2 = giro(b2.Unit, Vector3.xAxis, d2, n)
	local cfAntebraco = r2 + (cotovelo - r2 * jc.c1.Position)
	local tOmbro = (tronco * jo.c0):Inverse() * cfBraco * jo.c1
	local tCotovelo = (cfBraco * jc.c0):Inverse() * cfAntebraco * jc.c1
	return tOmbro, tCotovelo
end

local function posePernas(juntas: { [string]: Junta })
	girar(juntas, "RightUpperLeg", 0, QUADRIL_ABERTO)
	girar(juntas, "LeftUpperLeg", 0, -QUADRIL_ABERTO)
	girar(juntas, "RightLowerLeg", -JOELHO, 0)
	girar(juntas, "LeftLowerLeg", -JOELHO, 0)
	girar(juntas, "RightFoot", 0, 0)
	girar(juntas, "LeftFoot", 0, 0)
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

local function acharBarra(): BasePart?
	local academia = Workspace:FindFirstChild("Academia")
	local aparelho = academia and academia:FindFirstChild("Supino")
	local barra = aparelho and aparelho:FindFirstChild("Barra")
	return if barra and barra:IsA("BasePart") then barra else nil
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
	-- o meu personagem: fica de pé no chão, ao lado do banco (o servidor diz onde)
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

local function comecar(personagem: Model)
	if ativos[personagem] then
		return
	end
	local barra = acharBarra()
	local estado: Estado = {
		personagem = personagem,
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
			if typeof(valor) == "string" and string.match(valor, "^Supino:") then
				local agora = os.clock()
				local pronto = estado.inicio + Tempos.PRONTO
				local fimDaAtual = estado.repInicio + Tempos.REPETICAO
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
		if personagem:GetAttribute("Exercicio") == "Supino" then
			comecar(personagem)
		else
			parar(personagem)
		end
	end
	personagem:GetAttributeChangedSignal("Exercicio"):Connect(conferir)
	personagem.Destroying:Connect(function()
		parar(personagem)
	end)
	conferir()
end

local function numero(personagem: Model, nome: string): number
	local v = personagem:GetAttribute(nome)
	return if typeof(v) == "number" then v else 0
end

-- Calcula, para este quadro, onde a barra está e a pose do corpo todo.
local function posar(estado: Estado, agora: number)
	local personagem = estado.personagem
	local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
	local juntas = estado.juntas
	local jRaiz, jCintura = juntas.LowerTorso, juntas.UpperTorso
	if not raiz or not jRaiz or not jCintura or not estado.rack then
		return
	end
	if estado.proximaRep and agora >= estado.proximaRep then
		estado.repInicio = estado.proximaRep :: number
		estado.proximaRep = nil
	end
	-- tronco parado (sem a animação de respirar), calculado direto da raiz
	por(juntas, "LowerTorso", CFrame.identity)
	por(juntas, "UpperTorso", CFrame.identity)
	por(juntas, "Head", CFrame.identity)
	local tronco = filho(filho(raiz.CFrame, jRaiz, CFrame.identity), jCintura, CFrame.identity)
	local jod, joe = juntas.RightUpperArm, juntas.LeftUpperArm
	if not jod or not joe then
		return
	end
	local ombroD = (tronco * jod.c0).Position
	local ombroE = (tronco * joe.c0).Position
	local meioOmbros = (ombroD + ombroE) / 2
	local escala = personagem:GetScale()
	local cima, frente, direita = raiz.CFrame.UpVector, raiz.CFrame.LookVector, raiz.CFrame.RightVector
	-- eixo da barra e de que lado fica a mão direita
	local eixo = estado.rack.RightVector
	if eixo:Dot(direita) < 0 then
		eixo = -eixo
	end
	local pegada = PEGADA * escala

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
	local emCima = CFrame.new(meioOmbros + frente * alturaEmCima) * estado.rack.Rotation
	local peito = (PEITO + PEITO_MUSCULO * math.min(numero(personagem, "M_PeitoralEsternal"), 1)) * escala
	local noPeito = CFrame.new(meioOmbros - cima * DESCE_PARA_OS_PES * escala + frente * peito) * estado.rack.Rotation

	-- fase: pegar a barra parada -> segurar -> tirar do suporte -> repetições
	local t = agora - estado.inicio
	local barra: CFrame
	local pesoBraco = 1 -- 0 = braços soltos (como chegou), 1 = mãos na barra
	if t < Tempos.PEGAR + Tempos.SEGURAR then
		barra = estado.rack
		pesoBraco = suave(t / Tempos.PEGAR)
	elseif t < Tempos.PRONTO then
		barra = estado.rack:Lerp(emCima, suave((t - Tempos.PEGAR - Tempos.SEGURAR) / Tempos.TIRAR))
	else
		barra = emCima:Lerp(noPeito, profundidade(estado, agora))
	end
	estado.alvoBarra = barra

	-- braços: cotovelos para os lados, um pouco para os pés e para o chão
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local mao = barra.Position + eixo * pegada * s
		local polo = direita * s - cima * 0.6 - frente * 0.4
		local tOmbro, tCotovelo = braco(juntas, tronco, lado, mao, polo)
		if tOmbro and tCotovelo then
			por(juntas, lado .. "UpperArm", CFrame.identity:Lerp(tOmbro, pesoBraco))
			por(juntas, lado .. "LowerArm", CFrame.identity:Lerp(tCotovelo, pesoBraco))
			por(juntas, lado .. "Hand", CFrame.identity)
		end
	end
	posePernas(juntas)
end

-- antes da física: pose (substitui a animação de ficar parado)
RunService.PreSimulation:Connect(function()
	local agora = os.clock()
	for personagem, estado in ativos do
		pararAnimacoes(personagem)
		posar(estado, agora)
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

local function deitadoNoSupino(): boolean
	local personagem = Players.LocalPlayer.Character
	return personagem ~= nil and personagem:GetAttribute("Exercicio") == "Supino"
end

-- Espaço (ou o botão de pular no celular) levanta do banco
local sair = ReplicatedStorage:WaitForChild("SairDoAparelho") :: RemoteEvent
UserInputService.JumpRequest:Connect(function()
	local personagem = Players.LocalPlayer.Character
	if personagem and personagem:GetAttribute("Exercicio") then
		sair:FireServer()
	end
end)

-- Deitado: cada clique (ou toque na tela) é uma repetição
local repeticao = ReplicatedStorage:WaitForChild("RepeticaoSupino") :: RemoteEvent
UserInputService.InputBegan:Connect(function(entrada: InputObject, usadoPelaTela: boolean)
	if usadoPelaTela or not deitadoNoSupino() then
		return
	end
	if entrada.UserInputType == Enum.UserInputType.MouseButton1 or entrada.UserInputType == Enum.UserInputType.Touch then
		repeticao:FireServer()
	end
end)
