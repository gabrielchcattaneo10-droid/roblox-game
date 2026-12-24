--!strict
-- CORRER: segurar Shift no teclado; no toque, um botão ao lado do pulo; no controle, apertar o analógico esquerdo (os
-- dois ligam e desligam). A tela só avisa: quem muda a velocidade é o servidor (src/server/Halteres.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Estilo = require(script.Parent:WaitForChild("Estilo"))
local novo, COR = Estilo.novo, Estilo.COR

local player = Players.LocalPlayer
local evento = ReplicatedStorage:WaitForChild("Correr") :: RemoteEvent

local correndo = false
local pintar: () -> ()
local function mudar(quer: boolean)
	if quer ~= correndo then
		correndo = quer
		evento:FireServer(quer)
		pintar()
	end
end

-- botão do toque
local tela = novo("ScreenGui", { Name = "CorrerGui", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
local botao = novo("ImageButton", { Name = "Correr", AnchorPoint = Vector2.new(1, 1), BackgroundColor3 = COR.fundo, BackgroundTransparency = 0.25, AutoButtonColor = false, Parent = tela }, {
	novo("UICorner", { CornerRadius = UDim.new(1, 0) }),
})
local contorno = Estilo.borda(COR.bronze, 3)
contorno.Parent = botao
Estilo.icone(Estilo.IMG.Proxima, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.55, 0.55), Parent = botao })
botao.Activated:Connect(function()
	mudar(not correndo)
end)
pintar = function()
	contorno.Color = if correndo then COR.ouro else COR.bronze
	botao.BackgroundColor3 = if correndo then COR.vinho else COR.fundo
end

local personagem: Model? = nil
local function mostrar()
	local ocupado = player:GetAttribute("NoEvento") or player:GetAttribute("Competindo") or (personagem and personagem:GetAttribute("Exercicio"))
	tela.Enabled = UserInputService.PreferredInput == Enum.PreferredInput.Touch and not ocupado
	-- à esquerda do botão de pular, que a Roblox faz menor em tela pequena
	local camera = workspace.CurrentCamera
	local menor = if camera then math.min(camera.ViewportSize.X, camera.ViewportSize.Y) else 0
	botao.Position = if menor <= 500 then UDim2.new(1, -108, 1, -20) else UDim2.new(1, -186, 1, -90)
	botao.Size = if menor <= 500 then UDim2.fromOffset(60, 60) else UDim2.fromOffset(88, 88)
end
local function acompanhar(p: Model)
	personagem = p
	p:GetAttributeChangedSignal("Exercicio"):Connect(mostrar)
	mostrar()
end
player.CharacterAdded:Connect(acompanhar)
if player.Character then
	acompanhar(player.Character)
end
player:GetAttributeChangedSignal("NoEvento"):Connect(mostrar)
player:GetAttributeChangedSignal("Competindo"):Connect(mostrar)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	mudar(false) -- trocou de aparelho no meio: não fica correndo sozinho
	mostrar()
end)
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(mostrar)
pintar()
mostrar()
tela.Parent = player:WaitForChild("PlayerGui")

-- teclas (Input Action System)
local contexto = novo("InputContext", { Name = "CorrerContexto" }, {
	novo("InputAction", { Name = "Segurar", Type = Enum.InputActionType.Bool }, { novo("InputBinding", { KeyCode = Enum.KeyCode.LeftShift }) }),
	novo("InputAction", { Name = "Alternar", Type = Enum.InputActionType.Bool }, { novo("InputBinding", { KeyCode = Enum.KeyCode.ButtonL3 }) }),
})
contexto.Segurar.Pressed:Connect(function()
	if not UserInputService:GetFocusedTextBox() then -- (Shift também é letra maiúscula)
		mudar(true)
	end
end)
contexto.Segurar.Released:Connect(function()
	mudar(false)
end)
contexto.Alternar.Pressed:Connect(function()
	mudar(not correndo)
end)
contexto.Parent = script
UserInputService.WindowFocusReleased:Connect(function()
	mudar(false) -- saiu da janela com o Shift apertado: o "soltou" nunca chega
end)
