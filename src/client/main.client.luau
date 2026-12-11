--!strict
-- Tela do jogador: o quanto de força ganhou a cada repetição.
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

-- "+0.12 força" a cada repetição (UltimaRep = "exercicio:contagem:ganho", do servidor)
player:GetAttributeChangedSignal("UltimaRep"):Connect(function()
	local valor = player:GetAttribute("UltimaRep")
	if type(valor) ~= "string" then
		return
	end
	local chave, ganho = string.match(valor, "^([^:]+):%d+:([%d%.]+)$")
	if chave == "Corrida" then
		if tonumber(ganho) and tonumber(ganho) > 0 then
			popup(`+{ganho} estamina máx.`, Color3.fromRGB(255, 120, 140))
		end
	elseif chave and Musculos.EXERCICIOS[chave] then
		popup(`+{ganho} força`, Color3.fromRGB(255, 255, 255))
	end
end)

tela.Parent = playerGui
