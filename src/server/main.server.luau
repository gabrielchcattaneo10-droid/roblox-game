--!strict
-- Script principal do servidor: liga a academia, os dados e o treino.
-- Toda a lógica de treino roda AQUI no servidor (o jogador não consegue trapacear
-- mandando "ganhei 1000 de força", porque o cliente não envia nada disso).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local pasta = script.Parent :: Instance
local Academia = require(pasta:WaitForChild("Academia"))

-- Monta o mapa primeiro: mesmo que outra parte dê erro, a academia aparece.
local estacoes = Academia.construir()

local Corpo = require(pasta:WaitForChild("Corpo"))
local Dados = require(pasta:WaitForChild("Dados"))
local Barra = require(pasta:WaitForChild("Barra"))
require(pasta:WaitForChild("Halteres")) -- rack de halteres e banco ajustável (se liga sozinho)
local Musculos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Musculos"))

local INTERVALO_MINIMO_REP = 0.6 -- segundos entre repetições
local DISTANCIA_MAXIMA = 12 -- studs até o aparelho
local PUMP_POR_REP = 0.2
local PUMP_QUEDA = 0.08 -- quanto o inchaço cai a cada 1,5 s

local ultimaRep: { [Player]: number } = {}
local pumps: { [Player]: { [string]: number } } = {}
local contadorReps: { [Player]: number } = {}
local testeStudio: { [Player]: { [string]: number } } = {} -- painel de teste (só no Studio)

local function fracoes(player: Player, perfil: Dados.Perfil): { [string]: number }
	local resultado = {}
	for id, xp in perfil.xp do
		resultado[id] = Musculos.tamanho(id, xp)
	end
	for id, valor in testeStudio[player] or {} do
		resultado[id] = valor
	end
	return resultado
end

local function atualizarCorpo(player: Player)
	local perfil = Dados.obter(player)
	local personagem = player.Character
	if not perfil or not personagem then
		return
	end
	Corpo.aplicar(personagem, fracoes(player, perfil), pumps[player] or {})
end

-- Copia o progresso para atributos do jogador (a tela lê daqui) e para o placar.
local function publicar(player: Player, perfil: Dados.Perfil)
	for _, musculo in Musculos.LISTA do
		player:SetAttribute(Musculos.atributo(musculo), perfil.xp[musculo] or 0)
	end
	local total = 0
	for _, categoria in Musculos.CATEGORIAS do
		local soma = 0
		for _, musculo in categoria.musculos do
			soma += Musculos.fracao(perfil.xp[musculo] or 0)
		end
		total += Musculos.nivelDaFracao(soma / #categoria.musculos)
	end
	local placar = player:FindFirstChild("leaderstats")
	if placar then
		local forca = placar:FindFirstChild("Força")
		if forca and forca:IsA("IntValue") then
			forca.Value = total
		end
	end
end

local function animarBarra(barra: BasePart)
	if barra:GetAttribute("Animando") then
		return
	end
	barra:SetAttribute("Animando", true)
	local inicio = barra.CFrame
	local tween = TweenService:Create(
		barra,
		TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),
		{ CFrame = inicio + Vector3.new(0, 1.2, 0) }
	)
	tween.Completed:Once(function()
		barra.CFrame = inicio
		barra:SetAttribute("Animando", nil)
	end)
	tween:Play()
end

local function treinar(player: Player, estacao: Academia.Estacao)
	local perfil = Dados.obter(player)
	local exercicio = Musculos.EXERCICIOS[estacao.exercicio]
	if not perfil or not exercicio then
		return
	end
	-- Limite de velocidade
	local agora = os.clock()
	if agora - (ultimaRep[player] or 0) < INTERVALO_MINIMO_REP then
		return
	end
	-- Precisa estar vivo e perto do aparelho
	local personagem = player.Character
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local ancora = estacao.prompt.Parent
	if not raiz or not raiz:IsA("BasePart") or not humanoid or humanoid.Health <= 0 or not ancora or not ancora:IsA("BasePart") then
		return
	end
	if (raiz.Position - ancora.Position).Magnitude > DISTANCIA_MAXIMA then
		return
	end
	-- supino, agachamento e rosca: a primeira vez se posiciona e tira a barra; depois cada E/clique é uma repetição
	if estacao.apoio and not Barra.usar(player, estacao) then
		return
	end
	ultimaRep[player] = agora

	local pump = pumps[player]
	if not pump then
		pump = {}
		pumps[player] = pump
	end
	for musculo, peso in exercicio.pesos do
		perfil.xp[musculo] = (perfil.xp[musculo] or 0) + peso * Musculos.PONTOS_POR_REP
		pump[musculo] = math.min((pump[musculo] or 0) + PUMP_POR_REP * peso, 1)
	end

	publicar(player, perfil)
	contadorReps[player] = (contadorReps[player] or 0) + 1
	player:SetAttribute("UltimaRep", `{estacao.exercicio}:{contadorReps[player]}`)
	if not estacao.apoio then
		animarBarra(estacao.barra) -- nos pesos livres a barra anda junto com o corpo (barra.client)
	end
	atualizarCorpo(player)
end

-- Liga os aparelhos (nos pesos livres o clique do mouse também é uma repetição)
Barra.aoRepetir = treinar
for _, estacao in estacoes do
	estacao.prompt.Triggered:Connect(function(player: Player)
		treinar(player, estacao)
	end)
end

-- Quando o personagem nasce: corpo novo, cor da pele, cabeça do avatar e músculos
local function prepararPersonagem(player: Player, personagem: Model)
	local ok, erro = pcall(Corpo.preparar, player, personagem)
	if not ok then
		warn("[Corpo] erro ao preparar o personagem:", erro)
	end
	if player.Character == personagem then
		atualizarCorpo(player)
	end
end

local function aoEntrar(player: Player)
	local placar = Instance.new("Folder")
	placar.Name = "leaderstats"
	local forca = Instance.new("IntValue")
	forca.Name = "Força"
	forca.Parent = placar
	placar.Parent = player

	player.CharacterAdded:Connect(function(personagem: Model)
		prepararPersonagem(player, personagem)
	end)
	-- o Roblox pode vestir roupas do avatar depois: tira de novo
	player.CharacterAppearanceLoaded:Connect(function(personagem: Model)
		Corpo.limparRoupas(player, personagem)
	end)
	if player.Character then
		task.spawn(prepararPersonagem, player, player.Character)
	end
end

Players.PlayerAdded:Connect(aoEntrar)
for _, player in Players:GetPlayers() do
	task.spawn(aoEntrar, player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	ultimaRep[player] = nil
	pumps[player] = nil
	contadorReps[player] = nil
	testeStudio[player] = nil
end)

-- PAINEL DE TESTE: só existe no Studio. Deixa ver cada região em 0%, 50%, 100% e 200%.
if RunService:IsStudio() then
	local evento = Instance.new("RemoteEvent")
	evento.Name = "TesteMusculos"
	evento.Parent = ReplicatedStorage
	evento.OnServerEvent:Connect(function(player: Player, regiao: unknown, valor: unknown)
		if regiao == "Real" then
			testeStudio[player] = nil
			atualizarCorpo(player)
			return
		end
		if typeof(regiao) ~= "string" or typeof(valor) ~= "number" then
			return
		end
		local musculos = Musculos.REGIOES_TESTE[regiao]
		if not musculos or (valor ~= 0 and valor ~= 0.5 and valor ~= 1 and valor ~= 2) then
			return
		end
		local t = testeStudio[player] or {}
		testeStudio[player] = t
		for _, musculo in musculos do
			t[musculo] = valor
		end
		atualizarCorpo(player)
	end)
end

Dados.aoCarregar(function(player: Player, perfil: Dados.Perfil)
	publicar(player, perfil)
	atualizarCorpo(player)
end)

Dados.iniciar()

-- O inchaço do treino ("pump") vai sumindo aos poucos
task.spawn(function()
	while true do
		task.wait(1.5)
		for player, pump in pumps do
			local mudou = false
			for grupo, valor in pump do
				if valor > 0 then
					pump[grupo] = math.max(valor - PUMP_QUEDA, 0)
					mudou = true
				end
			end
			if mudou then
				atualizarCorpo(player)
			end
		end
	end
end)
