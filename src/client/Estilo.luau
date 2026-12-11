--!strict
-- ESTILO DA INTERFACE (academia grega: bronze escuro, borda dourada, botões coloridos com degradê), usado pela
-- tela principal (interface.client) e pelo painel de peso (barra.client).

local TweenService = game:GetService("TweenService")

local Estilo = {}

Estilo.COR = {
	fundo = Color3.fromRGB(34, 26, 20),
	fundoClaro = Color3.fromRGB(58, 44, 32),
	ouro = Color3.fromRGB(226, 182, 74),
	marmore = Color3.fromRGB(246, 240, 228),
	texto = Color3.fromRGB(250, 244, 232),
	apagado = Color3.fromRGB(176, 160, 140),
	verde = Color3.fromRGB(86, 186, 92),
	laranja = Color3.fromRGB(232, 146, 52),
	roxo = Color3.fromRGB(150, 96, 206),
	azul = Color3.fromRGB(70, 140, 214),
	vermelho = Color3.fromRGB(206, 70, 60),
}
Estilo.FONTE = Enum.Font.FredokaOne
local COR, FONTE = Estilo.COR, Estilo.FONTE

function Estilo.novo(classe: string, props: { [string]: any }, filhos: { Instance }?): any
	local i = Instance.new(classe)
	for k, v in props do
		if k ~= "Parent" then
			(i :: any)[k] = v
		end
	end
	for _, f in filhos or {} do
		f.Parent = i
	end
	if props.Parent then
		i.Parent = props.Parent
	end
	return i
end

function Estilo.canto(r: number): UICorner
	return Estilo.novo("UICorner", { CornerRadius = UDim.new(0, r) })
end

function Estilo.borda(cor: Color3, grossura: number): UIStroke
	return Estilo.novo("UIStroke", { Color = cor, Thickness = grossura, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function Estilo.rotulo(props: { [string]: any }): TextLabel
	local base = { BackgroundTransparency = 1, Font = FONTE, TextColor3 = COR.texto, TextScaled = true }
	for k, v in props do
		base[k] = v
	end
	local r = Estilo.novo("TextLabel", base)
	Estilo.novo("UITextSizeConstraint", { MaxTextSize = props.TextSize or 28, Parent = r })
	Estilo.novo("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5, Transparency = 0.35, Parent = r })
	return r
end

-- botão colorido com degradê (claro em cima) e borda escura, que afunda um pouco ao clicar
function Estilo.botao(props: { [string]: any }, cor: Color3, aoClicar: () -> ()): TextButton
	local b = Estilo.novo("TextButton", { AutoButtonColor = false, BackgroundColor3 = cor, Text = "", Size = props.Size, Position = props.Position,
		AnchorPoint = props.AnchorPoint or Vector2.zero, LayoutOrder = props.LayoutOrder or 0, Parent = props.Parent }, {
		Estilo.canto(10),
		Estilo.borda(Color3.new(0, 0, 0), 2),
		Estilo.novo("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170)), Rotation = 90 }),
	})
	if props.Text then
		local t = Estilo.rotulo({ Text = props.Text, Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 4), TextSize = props.TextSize or 22, Parent = b })
		t.ZIndex = 2
	end
	local escala = Estilo.novo("UIScale", { Parent = b })
	b.MouseButton1Down:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.06), { Scale = 0.94 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	b.Activated:Connect(aoClicar)
	return b
end


return Estilo
