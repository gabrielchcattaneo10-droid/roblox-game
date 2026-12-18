--!strict
-- TELA DE CARREGAMENTO (ReplicatedFirst: roda antes de tudo). Um levantador de peso no estilo dos murais gregos
-- sobe e desce a barra; a barra de progresso é uma barra olímpica que vai enchendo de ouro e ganhando anilhas.
-- Frases divertidas mudam enquanto carrega. Etapas: jogo carregado -> academia montada pelo servidor
-- (MapaPronto) -> todas as peças e luzes do mapa chegaram aqui (MapaPecas) -> personagem com avatar, músculos e
-- progresso aplicados (CorpoPronto, em main.server) -> texturas, malhas e sons (PreloadAsync) -> alguns quadros
-- desenhados. Não tem botão de pular; LIMITE só existe para ninguém ficar preso se algo travar no servidor.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LIMITE = 120
local ESPERA_LUZ = 4 -- segundos desenhando a academia por trás da tela antes de abrir (a luz se acomoda)
local FONTE = Enum.Font.FredokaOne
local OURO = Color3.fromRGB(226, 182, 74)
local TERRACOTA = Color3.fromRGB(196, 104, 54)
local PRETO = Color3.fromRGB(28, 20, 16)
local TEXTO = Color3.fromRGB(250, 244, 232)

local FRASES = {
	"Aquecendo os músculos...",
	"Passando magnésio nas mãos...",
	"Colocando as anilhas na barra...",
	"Acendendo as tochas...",
	"Polindo o supino de ouro...",
	"Chamando Hércules para treinar...",
	"Contando as repetições de Zeus...",
	"Enchendo a garrafinha de água...",
	"Ajustando a velocidade da esteira...",
	"Esticando o tatame...",
}
local DICAS = {
	"Dica: corra na esteira para aumentar sua estamina máxima.",
	"Dica: quanto mais perto do seu limite, mais força você ganha.",
	"Dica: pegue os halteres no rack e clique para fazer rosca em qualquer lugar.",
	"Dica: missões novas aparecem a cada rodada. Fique de olho!",
	"Dica: sem estamina você falha a repetição e sai do aparelho.",
}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local function novo(classe: string, props: { [string]: any }, pai: Instance?): any
	local i = Instance.new(classe)
	for k, v in props do
		(i :: any)[k] = v
	end
	if pai then
		i.Parent = pai
	end
	return i
end
local function canto(pai: Instance, r: UDim?)
	novo("UICorner", { CornerRadius = r or UDim.new(0.5, 0) }, pai)
end

local gui = novo("ScreenGui", { Name = "Carregamento", IgnoreGuiInset = true, DisplayOrder = 1000, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local raiz = novo("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }, gui)
-- o degradê fica num fundo próprio: num CanvasGroup ele escureceria tudo o que está dentro
local fundo = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, raiz)
novo("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(92, 64, 42), Color3.fromRGB(30, 22, 16)) }, fundo)

-- faixas de chave grega em cima e embaixo (padrão que se repete em blocos de 50 px)
local function faixa(y: UDim2, ancora: number)
	local f = novo("Frame", { AnchorPoint = Vector2.new(0, ancora), Position = y, Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = TERRACOTA, BorderSizePixel = 0, ClipsDescendants = true }, raiz)
	for k = 0, 80 do
		local x = k * 50
		for _, r in { { 0, 4, 6, 28 }, { 0, 4, 40, 6 }, { 34, 4, 6, 24 }, { 16, 22, 24, 6 }, { 16, 14, 6, 14 }, { 0, 30, 50, 6 } } do
			novo("Frame", { Position = UDim2.fromOffset(x + r[1], r[2]), Size = UDim2.fromOffset(r[3], r[4]), BackgroundColor3 = PRETO, BorderSizePixel = 0 }, f)
		end
	end
	novo("Frame", { AnchorPoint = Vector2.new(0, ancora), Position = y + UDim2.fromOffset(0, if ancora == 0 then 40 else -40), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = OURO, BorderSizePixel = 0 }, raiz)
end
faixa(UDim2.fromScale(0, 0), 0)
faixa(UDim2.fromScale(0, 1), 1)

-- conteúdo no meio (escala para telas pequenas)
local meio = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, 460), BackgroundTransparency = 1 }, raiz)
novo("UIAspectRatioConstraint", { AspectRatio = 620 / 460 }, meio)
novo("UISizeConstraint", { MaxSize = Vector2.new(620, 460) }, meio)

novo("TextLabel", { Text = "ACADEMIA", Font = FONTE, TextScaled = true, TextColor3 = OURO, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0.14, 0) }, meio)
novo("UIStroke", { Color = PRETO, Thickness = 3 }, meio:FindFirstChildOfClass("TextLabel"))

-- o levantador (traços pretos sobre um medalhão de terracota)
local medalhao = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.17), Size = UDim2.fromScale(0.36, 0.48), BackgroundColor3 = TERRACOTA }, meio)
novo("UIAspectRatioConstraint", { AspectRatio = 1 }, medalhao)
canto(medalhao)
novo("UIStroke", { Color = OURO, Thickness = 4 }, medalhao)
local function traco(pai: Instance, x1: number, y1: number, x2: number, y2: number, largura: number): Frame
	-- coordenadas em 0..1 do pai (y para baixo); largura também em fração da altura do pai
	local cx, cy = (x1 + x2) / 2, (y1 + y2) / 2
	local comp = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
	local f = novo("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(cx, cy),
		Size = UDim2.fromScale(comp + largura, largura),
		Rotation = math.deg(math.atan2(y2 - y1, x2 - x1)),
		BackgroundColor3 = PRETO,
		BorderSizePixel = 0,
	}, pai)
	canto(f)
	return f
end
local corpo = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, medalhao)
traco(corpo, 0.42, 0.88, 0.46, 0.62, 0.07)
traco(corpo, 0.58, 0.88, 0.54, 0.62, 0.07)
traco(corpo, 0.5, 0.62, 0.5, 0.4, 0.12)
local cabeca = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.31), Size = UDim2.fromScale(0.13, 0.13), BackgroundColor3 = PRETO }, corpo)
canto(cabeca)
-- braços + barra num grupo que sobe e desce
local bracos = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, corpo)
local braco1a = traco(bracos, 0.46, 0.42, 0.34, 0.3, 0.06)
local braco2a = traco(bracos, 0.54, 0.42, 0.66, 0.3, 0.06)
local barraFig = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, bracos)
traco(barraFig, 0.14, 0.27, 0.86, 0.27, 0.03)
for _, x in { 0.16, 0.84 } do
	local anilha = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.27), Size = UDim2.fromScale(0.07, 0.22), BackgroundColor3 = PRETO }, barraFig)
	canto(anilha, UDim.new(0.3, 0))
end
-- a "subida": barra e braços sobem juntos; o corpo agacha um pouco no fim
TweenService:Create(bracos, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Position = UDim2.fromScale(0, -0.12) }):Play()
TweenService:Create(braco1a, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = braco1a.Rotation + 25 }):Play()
TweenService:Create(braco2a, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = braco2a.Rotation - 25 }):Play()
TweenService:Create(medalhao, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = 4 }):Play()

-- a barra de progresso: uma barra olímpica que enche de ouro, com anilhas coloridas aparecendo nas pontas
local trilho = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.72), Size = UDim2.fromScale(0.74, 0.05), BackgroundColor3 = Color3.fromRGB(90, 90, 96) }, meio)
canto(trilho)
novo("UIStroke", { Color = PRETO, Thickness = 2 }, trilho)
local cheio = novo("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = OURO }, trilho)
canto(cheio)
local CORES_ANILHA = { Color3.fromRGB(206, 70, 60), Color3.fromRGB(70, 140, 214), Color3.fromRGB(240, 200, 60), Color3.fromRGB(86, 186, 92) }
local anilhas: { Frame } = {}
for i, cor in CORES_ANILHA do
	for _, lado in { -1, 1 } do
		local x = 0.5 + lado * (0.375 + 0.033 * i)
		local a = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.745), Size = UDim2.fromScale(0, 0), BackgroundColor3 = cor, Visible = false }, meio)
		canto(a, UDim.new(0.3, 0))
		novo("UIStroke", { Color = PRETO, Thickness = 2 }, a)
		table.insert(anilhas, a)
	end
end
local porcento = novo("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.79), Size = UDim2.fromScale(0.5, 0.07), Font = FONTE, TextScaled = true, TextColor3 = TEXTO, BackgroundTransparency = 1, Text = "0%" }, meio)
local frase = novo("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.87), Size = UDim2.fromScale(1, 0.065), Font = FONTE, TextScaled = true, TextColor3 = OURO, BackgroundTransparency = 1, Text = FRASES[1] }, meio)
local dica = novo("TextLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.94), Size = UDim2.fromScale(1, 0.05), Font = FONTE, TextScaled = true, TextColor3 = Color3.fromRGB(176, 160, 140), BackgroundTransparency = 1, Text = DICAS[math.random(#DICAS)] }, meio)

gui.Parent = playerGui
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- progresso (0..1), sempre andando para a frente
local progresso = 0
local acesas = 0
local function avancar(p: number)
	if p <= progresso then
		return
	end
	progresso = math.min(p, 1)
	porcento.Text = `{math.floor(progresso * 100)}%`
	TweenService:Create(cheio, TweenInfo.new(0.25), { Size = UDim2.fromScale(progresso, 1) }):Play()
	-- um par de anilhas a cada 25%
	local devem = math.floor(progresso * #CORES_ANILHA + 0.001)
	while acesas < devem do
		acesas += 1
		for _, a in { anilhas[acesas * 2 - 1], anilhas[acesas * 2] } do
			a.Visible = true
			TweenService:Create(a, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = UDim2.fromScale(0.03, 0.12 + 0.025 * acesas) }):Play()
		end
	end
end

local fechado = false
local function fechar()
	if fechado then
		return
	end
	fechado = true
	local sumir = TweenService:Create(raiz, TweenInfo.new(0.5), { GroupTransparency = 1 })
	sumir.Completed:Once(function()
		gui:Destroy()
	end)
	sumir:Play()
end

-- frases e dicas trocando
task.spawn(function()
	local i = 1
	while not fechado do
		task.wait(1.8)
		i = i % #FRASES + 1
		frase.Text = FRASES[i]
		if i % 3 == 0 then
			dica.Text = DICAS[math.random(#DICAS)]
		end
	end
end)

-- limite de tempo: nunca prende o jogador
task.delay(LIMITE, fechar)

-- as etapas
if not game:IsLoaded() then
	game.Loaded:Wait()
end
avancar(0.1)
while not Workspace:GetAttribute("MapaPronto") and not fechado do
	task.wait(0.2)
end
avancar(0.2)
-- todas as peças, luzes e efeitos da academia chegaram ao cliente (no servidor ela é Persistent, então chega
-- inteira mesmo com StreamingEnabled)
local academia = Workspace:WaitForChild("Academia", LIMITE)
local esperadas = Workspace:GetAttribute("MapaPecas") or 0
while academia and #academia:GetDescendants() < esperadas and not fechado do
	avancar(0.2 + 0.15 * #academia:GetDescendants() / math.max(esperadas, 1))
	task.wait(0.2)
end
avancar(0.35)
-- personagem: avatar vestido, músculos criados e no tamanho do progresso salvo
local personagem = player.Character or player.CharacterAdded:Wait()
while not personagem:GetAttribute("CorpoPronto") and not fechado do
	task.wait(0.1)
	if player.Character and player.Character ~= personagem then
		personagem = player.Character
	end
end
avancar(0.45)
-- texturas, malhas e sons da academia, da interface e do personagem (músculos inclusos)
local lista: { Instance } = {}
if academia then
	table.insert(lista, academia)
end
table.insert(lista, playerGui)
table.insert(lista, personagem)
local total = 0
for _, item in lista do
	total += #item:GetDescendants()
end
local feitos = 0
local ok = pcall(function()
	ContentProvider:PreloadAsync(lista, function()
		feitos += 1
		avancar(0.45 + 0.55 * math.min(feitos / math.max(total * 0.05, 1), 0.99))
	end)
end)
if not ok then
	warn("Carregamento: PreloadAsync falhou, seguindo assim mesmo")
end
-- deixa o motor calcular a iluminação em volta do personagem antes de abrir: a luz das tochas e lâmpadas e o
-- ambiente quente aparecem aos poucos (no Studio, uns segundos) e, sem esperar, a academia surge cinza.
-- shortcut: o motor não avisa quando a luz terminou; tempo fixo medido no Studio, aumentar se ainda aparecer cinza
frase.Text = "Acendendo as tochas..."
local inicioLuz = os.clock()
while os.clock() - inicioLuz < ESPERA_LUZ and not fechado do
	RunService.RenderStepped:Wait()
end
avancar(1)
frase.Text = "Bora treinar!"
task.wait(0.8)
fechar()
