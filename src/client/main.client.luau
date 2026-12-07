--!strict
-- Tela do jogador: mostra o nível de cada músculo e um "+1" a cada repetição.
-- Só LÊ os dados que o servidor publica (atributos do jogador).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Musculos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Musculos"))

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
painel.Size = UDim2.fromOffset(260, 40 + #Musculos.GRUPOS * 44)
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

for ordem, grupo in Musculos.GRUPOS do
	local linha = Instance.new("Frame")
	linha.Size = UDim2.new(1, 0, 0, 38)
	linha.BackgroundTransparency = 1
	linha.LayoutOrder = ordem
	linha.Parent = painel

	local nome = Instance.new("TextLabel")
	nome.Size = UDim2.new(1, 0, 0, 18)
	nome.BackgroundTransparency = 1
	nome.Font = Enum.Font.GothamBold
	nome.TextSize = 15
	nome.TextColor3 = Color3.new(1, 1, 1)
	nome.TextXAlignment = Enum.TextXAlignment.Left
	nome.Parent = linha

	local fundoBarra = Instance.new("Frame")
	fundoBarra.Position = UDim2.fromOffset(0, 22)
	fundoBarra.Size = UDim2.new(1, 0, 0, 10)
	fundoBarra.BackgroundColor3 = Color3.fromRGB(60, 60, 66)
	fundoBarra.BorderSizePixel = 0
	fundoBarra.Parent = linha
	local cantoFundo = Instance.new("UICorner")
	cantoFundo.CornerRadius = UDim.new(1, 0)
	cantoFundo.Parent = fundoBarra

	local barra = Instance.new("Frame")
	barra.Size = UDim2.fromScale(0, 1)
	barra.BackgroundColor3 = grupo.cor
	barra.BorderSizePixel = 0
	barra.Parent = fundoBarra
	local cantoBarra = Instance.new("UICorner")
	cantoBarra.CornerRadius = UDim.new(1, 0)
	cantoBarra.Parent = barra

	local atributo = "XP_" .. grupo.id
	local xpAnterior: number? = nil
	local function atualizar()
		local valor = player:GetAttribute(atributo)
		local xp = if type(valor) == "number" then valor else 0
		nome.Text = `{grupo.nome}  ·  Nv {Musculos.nivel(xp)}`
		TweenService:Create(barra, TweenInfo.new(0.25), { Size = UDim2.fromScale(Musculos.fracao(xp), 1) }):Play()
		if xpAnterior and xp > xpAnterior then
			popup(`+{xp - xpAnterior} {grupo.nome}`, grupo.cor)
		end
		-- antes do progresso carregar o atributo não existe: não mostra "+300" ao entrar
		xpAnterior = if valor == nil then nil else xp
	end
	atualizar()
	player:GetAttributeChangedSignal(atributo):Connect(atualizar)
end

tela.Parent = playerGui
