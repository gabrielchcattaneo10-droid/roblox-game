--!strict
-- IMPULSOS ATIVOS, embaixo da barra de estamina: ícone e tempo que falta. O servidor publica de tempos em tempos
-- (src/server/Impulsos.luau) e aqui a conta desce sozinha; numa prova ela para junto com a do servidor.

local Players = game:GetService("Players")

local Premium = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Premium"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local PremiumTela = require(script.Parent:WaitForChild("PremiumTela"))

local player = Players.LocalPlayer
local ImpulsosHud = {}

function ImpulsosHud.montar(raiz: GuiObject)
	local linha = Estilo.novo("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 72), Size = UDim2.fromOffset(400, 30), BackgroundTransparency = 1, Parent = raiz }, {
		Estilo.novo("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local fichas: { [string]: { quadro: Frame, tempo: TextLabel } } = {}
	for ordem, tipo in Premium.ORDEM_IMPULSOS do
		local def = Premium.IMPULSOS[tipo]
		local f = Estilo.novo("Frame", { Size = UDim2.fromOffset(104, 30), BackgroundColor3 = Estilo.COR.fundo, BackgroundTransparency = 0.1, Visible = false, LayoutOrder = ordem, Parent = linha },
			{ Estilo.canto(8), Estilo.borda(def.cor, 1) })
		Estilo.icone(def.icone, { Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(26, 26), Parent = f })
		fichas[tipo] = { quadro = f, tempo = Estilo.rotulo({ Text = "", Position = UDim2.fromOffset(34, 4), Size = UDim2.new(1, -40, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 18, Parent = f }) }
	end
	local falta: { [string]: number } = {}
	local function ler()
		falta = PremiumTela.ler("Impulsos")
	end
	player:GetAttributeChangedSignal("Impulsos"):Connect(ler)
	ler()
	task.spawn(function()
		while true do
			local parado = player:GetAttribute("Competindo") ~= nil or player:GetAttribute("NoEvento") ~= nil
			for tipo, ficha in fichas do
				local s = falta[tipo] or 0
				ficha.quadro.Visible = s > 0
				ficha.tempo.Text = if s >= 3600 then string.format("%d:%02d:%02d", s // 3600, s % 3600 // 60, s % 60) else string.format("%d:%02d", s // 60, s % 60)
				ficha.tempo.TextColor3 = if parado then Estilo.COR.apagado else Estilo.COR.texto
				if falta[tipo] and not parado then
					falta[tipo] = math.max(0, s - 1)
				end
			end
			task.wait(1)
		end
	end)
end

return ImpulsosHud
