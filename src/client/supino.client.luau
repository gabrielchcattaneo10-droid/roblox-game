--!strict
-- ANIMAÇÃO DO SUPINO (em cada tela, para todos os jogadores deitados no banco).
-- O servidor (src/server/Supino.luau) deita o personagem e marca o atributo Exercicio = "Supino".
-- Aqui: braços e pernas na posição do supino, a barra sai do suporte e acompanha as mãos, e cada
-- repetição (atributo UltimaRep do jogador) desce a barra até o peito e empurra de volta.
-- Espaço (pular) levanta do banco.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local TEMPO_TIRAR = 0.8 -- tirar a barra do suporte até os braços esticados
local TEMPO_DESCER = 0.65
local TEMPO_EMBAIXO = 0.1
local TEMPO_SUBIR = 0.5

-- Ângulos (graus). Em cima: braços esticados para o teto, pegada um pouco mais aberta que os ombros.
-- Embaixo: cotovelos abertos uns 60-70 graus do corpo e antebraço em pé, barra no meio do peito.
local EM_CIMA = { flexao = 90, abertura = 12, cotovelo = 0 }
local EMBAIXO = { flexao = 18, abertura = 68, cotovelo = 95 }
local QUADRIL_ABERTO = 32 -- pernas para os lados do banco
local JOELHO = 85 -- pés no chão

type Estado = {
	personagem: Model,
	inicio: number,
	repInicio: number,
	juntas: { [string]: Motor6D },
	barra: BasePart?,
	rack: CFrame?,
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
	elseif t < TEMPO_DESCER then
		return suave(t / TEMPO_DESCER)
	elseif t < TEMPO_DESCER + TEMPO_EMBAIXO then
		return 1
	end
	return 1 - suave((t - TEMPO_DESCER - TEMPO_EMBAIXO) / TEMPO_SUBIR)
end

local function juntasDe(personagem: Model): { [string]: Motor6D }
	local juntas: { [string]: Motor6D } = {}
	for _, obj in personagem:GetDescendants() do
		if obj:IsA("Motor6D") and obj.Part1 then
			juntas[obj.Part1.Name] = obj
		end
	end
	return juntas
end

local function girar(juntas: { [string]: Motor6D }, parte: string, x: number, z: number)
	local j = juntas[parte]
	if j then
		j.Transform = CFrame.Angles(math.rad(x), 0, math.rad(z))
	end
end

local function poseBracos(estado: Estado, p: number)
	local function L(a: number, b: number): number
		return a + (b - a) * p
	end
	local flexao = L(EM_CIMA.flexao, EMBAIXO.flexao)
	local abertura = L(EM_CIMA.abertura, EMBAIXO.abertura)
	local cotovelo = L(EM_CIMA.cotovelo, EMBAIXO.cotovelo)
	-- direita do personagem = +X; abrir o braço direito = girar para +X
	girar(estado.juntas, "RightUpperArm", flexao, abertura)
	girar(estado.juntas, "LeftUpperArm", flexao, -abertura)
	girar(estado.juntas, "RightLowerArm", cotovelo, 0)
	girar(estado.juntas, "LeftLowerArm", cotovelo, 0)
	girar(estado.juntas, "RightHand", 0, 0)
	girar(estado.juntas, "LeftHand", 0, 0)
end

local function posePernas(estado: Estado)
	girar(estado.juntas, "RightUpperLeg", 0, QUADRIL_ABERTO)
	girar(estado.juntas, "LeftUpperLeg", 0, -QUADRIL_ABERTO)
	girar(estado.juntas, "RightLowerLeg", -JOELHO, 0)
	girar(estado.juntas, "LeftLowerLeg", -JOELHO, 0)
	girar(estado.juntas, "RightFoot", 0, 0)
	girar(estado.juntas, "LeftFoot", 0, 0)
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
		j.Transform = CFrame.identity
	end
	if estado.barra and estado.rack then
		estado.barra.CFrame = estado.rack -- a barra volta para o suporte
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
		juntas = juntasDe(personagem),
		barra = barra,
		rack = if barra then barra.CFrame else nil,
		conexoes = {},
	}
	ativos[personagem] = estado
	local dono = Players:GetPlayerFromCharacter(personagem)
	if dono then
		table.insert(estado.conexoes, dono:GetAttributeChangedSignal("UltimaRep"):Connect(function()
			local valor = dono:GetAttribute("UltimaRep")
			if typeof(valor) == "string" and string.match(valor, "^Supino:") then
				estado.repInicio = os.clock()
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

-- antes da física: pose (substitui a animação de ficar parado)
RunService.PreSimulation:Connect(function()
	local agora = os.clock()
	for personagem, estado in ativos do
		pararAnimacoes(personagem)
		local tirando = suave((agora - estado.inicio) / TEMPO_TIRAR)
		-- tirando a barra: começa com os braços no meio do caminho e estica
		local p = profundidade(estado, agora)
		poseBracos(estado, math.max(p, (1 - tirando) * 0.5))
		posePernas(estado)
	end
end)

-- depois da física: a barra fica entre as duas mãos
RunService.PreRender:Connect(function()
	local agora = os.clock()
	for personagem, estado in ativos do
		local barra = estado.barra
		local direita = personagem:FindFirstChild("RightHand") :: BasePart?
		local esquerda = personagem:FindFirstChild("LeftHand") :: BasePart?
		if barra and estado.rack and direita and esquerda then
			-- a barra fica na palma (um pouco para fora da mão, do lado do rosto)
			local meio = (direita.Position + esquerda.Position) / 2
			local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
			if raiz then
				meio += raiz.CFrame.LookVector * 0.15
			end
			local alvo = CFrame.new(meio) * estado.rack.Rotation
			local tirando = suave((agora - estado.inicio) / TEMPO_TIRAR)
			barra.CFrame = estado.rack:Lerp(alvo, tirando)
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

-- Espaço (ou o botão de pular no celular) levanta do banco
local sair = ReplicatedStorage:WaitForChild("SairDoAparelho") :: RemoteEvent
UserInputService.JumpRequest:Connect(function()
	local personagem = Players.LocalPlayer.Character
	if personagem and personagem:GetAttribute("Exercicio") then
		sair:FireServer()
	end
end)
