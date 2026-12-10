--!strict
-- Tela do jogador: mostra o nível de cada músculo e um "+1" a cada repetição.
-- Só LÊ os dados que o servidor publica (atributos do jogador).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Musculos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Musculos"))
local MusculosConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MusculosConfig"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local tela = Instance.new("ScreenGui")
tela.Name = "HUDAcademia"
tela.ResetOnSpawn = false
tela.IgnoreGuiInset = false

local painel = Instance.new("Frame")
painel.Name = "Painel"
painel.AnchorPoint = Vector2.new(0, 1)
painel.Position = UDim2.new(0, 16, 1, -16)
painel.Size = UDim2.fromOffset(240, 40 + #MusculosConfig.GRUPOS * 34)
painel.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
painel.BackgroundTransparency = 0.25
painel.Parent = tela
local canto = Instance.new("UICorner")
canto.CornerRadius = UDim.new(0, 10)
canto.Parent = painel
local margem = Instance.new("UIPadding")
margem.PaddingLeft = UDim.new(0, 12)
margem.PaddingRight = UDim.new(0, 12)
margem.PaddingTop = UDim.new(0, 8)
margem.Parent = painel
local lista = Instance.new("UIListLayout")
lista.Padding = UDim.new(0, 6)
lista.SortOrder = Enum.SortOrder.LayoutOrder
lista.Parent = painel

-- Fica menor em telas pequenas (celular)
local escala = Instance.new("UIScale")
escala.Parent = painel
local function ajustarEscala()
	local camera = workspace.CurrentCamera
	if camera then
		escala.Scale = math.clamp(camera.ViewportSize.Y / 800, 0.7, 1.2)
	end
end
ajustarEscala()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustarEscala)
end

local titulo = Instance.new("TextLabel")
titulo.Size = UDim2.new(1, 0, 0, 24)
titulo.BackgroundTransparency = 1
titulo.Text = "MÚSCULOS"
titulo.Font = Enum.Font.GothamBlack
titulo.TextSize = 18
titulo.TextColor3 = Color3.new(1, 1, 1)
titulo.TextXAlignment = Enum.TextXAlignment.Left
titulo.LayoutOrder = 0
titulo.Parent = painel

local function popup(texto: string, cor: Color3)
	local rotulo = Instance.new("TextLabel")
	rotulo.AnchorPoint = Vector2.new(0.5, 0.5)
	rotulo.Position = UDim2.fromScale(0.5, 0.45)
	rotulo.Size = UDim2.fromOffset(300, 50)
	rotulo.BackgroundTransparency = 1
	rotulo.Text = texto
	rotulo.Font = Enum.Font.GothamBlack
	rotulo.TextSize = 32
	rotulo.TextColor3 = cor
	rotulo.TextStrokeTransparency = 0.3
	rotulo.Parent = tela
	local tween = TweenService:Create(
		rotulo,
		TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.fromScale(0.5, 0.35), TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	tween.Completed:Once(function()
		rotulo:Destroy()
	end)
	tween:Play()
end

for ordem, categoria in MusculosConfig.GRUPOS do
	local linha = Instance.new("Frame")
	linha.Size = UDim2.new(1, 0, 0, 28)
	linha.BackgroundTransparency = 1
	linha.LayoutOrder = ordem
	linha.Parent = painel

	local nome = Instance.new("TextLabel")
	nome.Size = UDim2.new(1, 0, 0, 15)
	nome.BackgroundTransparency = 1
	nome.Font = Enum.Font.GothamBold
	nome.TextSize = 13
	nome.TextColor3 = Color3.new(1, 1, 1)
	nome.TextXAlignment = Enum.TextXAlignment.Left
	nome.Parent = linha

	local fundoBarra = Instance.new("Frame")
	fundoBarra.Position = UDim2.fromOffset(0, 18)
	fundoBarra.Size = UDim2.new(1, 0, 0, 7)
	fundoBarra.BackgroundColor3 = Color3.fromRGB(60, 60, 66)
	fundoBarra.BorderSizePixel = 0
	fundoBarra.Parent = linha
	local cantoFundo = Instance.new("UICorner")
	cantoFundo.CornerRadius = UDim.new(1, 0)
	cantoFundo.Parent = fundoBarra

	local barra = Instance.new("Frame")
	barra.Size = UDim2.fromScale(0, 1)
	barra.BackgroundColor3 = categoria.cor
	barra.BorderSizePixel = 0
	barra.Parent = fundoBarra
	local cantoBarra = Instance.new("UICorner")
	cantoBarra.CornerRadius = UDim.new(1, 0)
	cantoBarra.Parent = barra

	-- o progresso do grupo (0 a 1) vem do servidor (src/server/main.server.luau)
	local atributo = MusculosConfig.atributo(categoria.id)
	local function atualizar()
		local valor = player:GetAttribute(atributo)
		local fracao = if type(valor) == "number" then math.clamp(valor, 0, 1) else 0
		nome.Text = `{categoria.nome}  {math.floor(fracao * 100 + 0.5)}%`
		TweenService:Create(barra, TweenInfo.new(0.25), { Size = UDim2.fromScale(fracao, 1) }):Play()
	end
	atualizar()
	player:GetAttributeChangedSignal(atributo):Connect(atualizar)
end

-- "+1 Supino" a cada repetição
player:GetAttributeChangedSignal("UltimaRep"):Connect(function()
	local valor = player:GetAttribute("UltimaRep")
	if type(valor) ~= "string" then
		return
	end
	local chave = string.match(valor, "^([^:]+)")
	local exercicio = chave and Musculos.EXERCICIOS[chave]
	if exercicio then
		popup(`+{Musculos.PONTOS_POR_REP} {exercicio.nome}`, Color3.fromRGB(255, 255, 255))
	end
end)

tela.Parent = playerGui

-- PAINEL DE TESTE DOS MÚSCULOS (só aparece no Studio)
-- Clique para ver cada grupo em 0%, 50% e 100%. Gire a câmera para ver de frente, de lado e de costas.
task.spawn(function()
	if not game:GetService("RunService"):IsStudio() then
		return
	end
	local evento = ReplicatedStorage:WaitForChild("TesteMusculos", 10)
	if not evento or not evento:IsA("RemoteEvent") then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "TesteMusculos"
	gui.ResetOnSpawn = false
	local caixa = Instance.new("Frame")
	caixa.AnchorPoint = Vector2.new(1, 0)
	caixa.Position = UDim2.new(1, -12, 0, 60)
	caixa.Size = UDim2.fromOffset(250, 13 * 26 + 30)
	caixa.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	caixa.BackgroundTransparency = 0.25
	caixa.Parent = gui
	local grade = Instance.new("UIGridLayout")
	grade.CellSize = UDim2.fromOffset(58, 22)
	grade.CellPadding = UDim2.fromOffset(4, 4)
	grade.SortOrder = Enum.SortOrder.LayoutOrder
	grade.Parent = caixa
	local ordem = 0
	local function botao(texto: string, cor: Color3, aoClicar: (() -> ())?)
		ordem += 1
		local b = Instance.new(if aoClicar then "TextButton" else "TextLabel") :: TextLabel
		b.LayoutOrder = ordem
		b.Text = texto
		b.TextScaled = true
		b.Font = Enum.Font.GothamBold
		b.TextColor3 = Color3.new(1, 1, 1)
		b.BackgroundColor3 = cor
		b.BackgroundTransparency = if aoClicar then 0 else 1
		b.Parent = caixa
		if aoClicar then
			(b :: any).Activated:Connect(aoClicar)
		end
	end
	local regioes = { "Todos" }
	for _, grupo in MusculosConfig.GRUPOS do
		table.insert(regioes, grupo.id)
	end
	for _, regiao in regioes do
		botao(regiao, Color3.new(), nil)
		local corBotao = if regiao == "Todos" then Color3.fromRGB(170, 90, 30) else Color3.fromRGB(60, 90, 160)
		for _, valor in { 0, 0.5, 1 } do
			botao(`{valor * 100}%`, corBotao, function()
				evento:FireServer(regiao, valor)
			end)
		end
	end
	botao("Real", Color3.fromRGB(60, 140, 80), function()
		evento:FireServer("Real")
	end)
	gui.Parent = playerGui
end)
