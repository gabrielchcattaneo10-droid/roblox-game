--!strict
-- IDENTIDADE VISUAL DO OLYMPUS (todas as telas usam isto: interface.client, barra.client, evento.client, ClassesTela,
-- dev.client). Mármore escuro com veios, moldura de bronze com filete dourado, meandro grego (a "grega"), títulos
-- em serifa dourada e ícones desenhados (tools/icones/interface.py, IDs em docs/icones.md). Vinho = ações
-- especiais (fechar, perigo, eventos). Nada de emoji: cada símbolo é um ícone (Estilo.IMG).

local TweenService = game:GetService("TweenService")

local Textos = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Textos"))

local Estilo = {}

local rgb = Color3.fromRGB
Estilo.COR = {
	fundo = rgb(30, 28, 33), -- mármore escuro
	fundoClaro = rgb(46, 42, 49),
	veio = rgb(66, 60, 68),
	ouro = rgb(226, 182, 74),
	bronze = rgb(166, 110, 56),
	bronzeEscuro = rgb(84, 56, 30),
	marmore = rgb(240, 234, 222),
	texto = rgb(240, 234, 222),
	apagado = rgb(166, 154, 140),
	dinheiro = rgb(150, 214, 110),
	-- cores de ação (sóbrias, para combinar com o mármore)
	verde = rgb(84, 150, 74), -- louro
	laranja = rgb(178, 112, 48), -- bronze polido
	roxo = rgb(112, 60, 134), -- púrpura
	azul = rgb(46, 98, 152), -- Egeu
	vermelho = rgb(150, 36, 50), -- vinho
	vinho = rgb(150, 36, 50),
}
Estilo.FONTE = Enum.Font.BuilderSansBold
Estilo.FONTE_LEVE = Enum.Font.BuilderSansMedium
Estilo.FONTE_TITULO = Enum.Font.Merriweather
local COR, FONTE = Estilo.COR, Estilo.FONTE

-- imagens da interface (desenhadas em tools/icones/interface.py e enviadas ao Roblox; tabela em docs/icones.md)
Estilo.IMG = {
	Loja = "rbxassetid://89918662319615",
	Atributos = "rbxassetid://105443207202313",
	Missoes = "rbxassetid://70494625582659",
	Evento = "rbxassetid://97958478818759",
	Classe = "rbxassetid://98119984314627",
	Inventario = "rbxassetid://81276180680947",
	Recepcao = "rbxassetid://131958391041563",
	Marquinho = "rbxassetid://122437636561284",
	Config = "rbxassetid://113156121340156",
	Dinheiro = "rbxassetid://138401699539222",
	Estamina = "rbxassetid://125761317437885",
	Forca = "rbxassetid://91270366191217",
	Regen = "rbxassetid://113611260041968",
	Altura = "rbxassetid://79762720219647",
	Dado = "rbxassetid://111366763691223",
	Trofeu = "rbxassetid://113844326187690",
	Ouro = "rbxassetid://105798066549324",
	Prata = "rbxassetid://100265889121165",
	Bronze = "rbxassetid://136782004846629",
	Lira = "rbxassetid://83482748540604",
	Olho = "rbxassetid://129699357280253",
	OlhoFechado = "rbxassetid://90785271151629",
	Visto = "rbxassetid://123939131833992",
	Livro = "rbxassetid://140408713644012",
	Tocha = "rbxassetid://126402740554551",
	Espadas = "rbxassetid://94971946970293",
	Raio = "rbxassetid://74303274678765",
	EstrelaCheia = "rbxassetid://100927970883597",
	EstrelaVazia = "rbxassetid://109104965989701",
	Seta = "rbxassetid://131593051290291", -- aponta para a direita: Rotation 180 = esquerda
	Proxima = "rbxassetid://132638914092942",
	Pausa = "rbxassetid://97439491638741",
	Subir = "rbxassetid://83976714743645",
	-- loja de Robux, presentes e comunidade (tools/icones/premium.py)
	Cadeado = "rbxassetid://78845305026252",
	Comunidade = "rbxassetid://80026260238197",
	Oferta = "rbxassetid://138443770226740",
	Presente = "rbxassetid://76133585546220",
	Patrono = "rbxassetid://74686866277250",
	-- texturas
	Marmore = "rbxassetid://139449028307032", -- 256 px, emenda sem costura (tingida pela ImageColor3)
	Meandro = "rbxassetid://88776936334137", -- uma volta da grega, branca (tingida), repete em Tile
}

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
local novo = Estilo.novo

Estilo.maiusculas = Textos.maiusculas

function Estilo.canto(r: number): UICorner
	return novo("UICorner", { CornerRadius = UDim.new(0, r) })
end

function Estilo.borda(cor: Color3, grossura: number): UIStroke
	return novo("UIStroke", { Color = cor, Thickness = grossura, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

function Estilo.rotulo(props: { [string]: any }): TextLabel
	local base = { BackgroundTransparency = 1, Font = FONTE, TextColor3 = COR.texto, TextScaled = true }
	for k, v in props do
		base[k] = v
	end
	local r = novo("TextLabel", base)
	novo("UITextSizeConstraint", { MaxTextSize = props.TextSize or 28, Parent = r })
	novo("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 1.5, Transparency = 0.35, Parent = r })
	return r
end

-- título em serifa dourada (nomes de janela e de seção)
function Estilo.titulo(props: { [string]: any }): TextLabel
	local base: { [string]: any } = { Font = Estilo.FONTE_TITULO, TextColor3 = COR.ouro }
	for k, v in props do
		base[k] = v
	end
	return Estilo.rotulo(base)
end

-- um ícone desenhado (Estilo.IMG.*)
function Estilo.icone(imagem: string, props: { [string]: any }): ImageLabel
	local base: { [string]: any } = { Image = imagem, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit }
	for k, v in props do
		base[k] = v
	end
	return novo("ImageLabel", base)
end

-- veios de mármore por cima do fundo do quadro (fica embaixo de tudo o que o quadro tem dentro)
function Estilo.marmorizar(quadro: GuiObject, raio: number?, forca: number?)
	local m = novo("ImageLabel", { Name = "Marmore", Image = Estilo.IMG.Marmore, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(256, 256),
		BackgroundTransparency = 1, ImageColor3 = quadro.BackgroundColor3:Lerp(Color3.new(1, 1, 1), 0.25), ImageTransparency = 1 - (forca or 0.55),
		Size = UDim2.fromScale(1, 1), ZIndex = 0, Parent = quadro })
	if raio then
		Estilo.canto(raio).Parent = m
	end
	return m
end

-- faixa da grega (meandro), da largura do pai ou da dada
function Estilo.meandro(pai: Instance, posicao: UDim2, largura: UDim, altura: number, cor: Color3?): ImageLabel
	return novo("ImageLabel", { Name = "Meandro", Image = Estilo.IMG.Meandro, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(altura, altura),
		ImageColor3 = cor or COR.ouro, BackgroundTransparency = 1, Position = posicao, Size = UDim2.new(largura, UDim.new(0, altura)), Parent = pai })
end

-- moldura grega: bronze por fora, filete dourado por dentro e um losango em cada canto
function Estilo.moldura(quadro: GuiObject, raio: number, cantos: boolean?)
	Estilo.borda(COR.bronze, 3).Parent = quadro
	local filete = Estilo.borda(COR.ouro, 1)
	filete.Transparency = 0.55
	novo("Frame", { Name = "Filete", Position = UDim2.fromOffset(5, 5), Size = UDim2.new(1, -10, 1, -10), BackgroundTransparency = 1, Parent = quadro },
		{ Estilo.canto(math.max(raio - 4, 0)), filete })
	if cantos then
		for _, a in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
			novo("Frame", { Name = "Losango", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(a.X, a.Y), Size = UDim2.fromOffset(12, 12),
				Rotation = 45, BackgroundColor3 = COR.ouro, BorderSizePixel = 0, ZIndex = 5, Parent = quadro }, { Estilo.borda(COR.bronzeEscuro, 2) })
		end
	end
end

-- painel de mármore escuro com moldura (caixas dentro das janelas, HUD)
function Estilo.painel(props: { [string]: any }, raio: number?): Frame
	local base: { [string]: any } = { BackgroundColor3 = COR.fundo, BorderSizePixel = 0 }
	for k, v in props do
		base[k] = v
	end
	local f = novo("Frame", base)
	Estilo.canto(raio or 10).Parent = f
	Estilo.marmorizar(f, raio or 10, 0.45)
	Estilo.moldura(f, raio or 10, false)
	return f
end

-- estrelas de nível (cheias e vazias), lado a lado
function Estilo.estrelas(pai: Instance, nivel: number, maximo: number, tamanho: number, props: { [string]: any }): Frame
	local base: { [string]: any } = { BackgroundTransparency = 1, Size = UDim2.fromOffset(maximo * (tamanho + 2), tamanho), Parent = pai }
	for k, v in props do
		base[k] = v
	end
	local f = novo("Frame", base, {
		novo("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = if props.AnchorPoint and props.AnchorPoint.X == 1 then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Left }),
	})
	for i = 1, maximo do
		Estilo.icone(if i <= nivel then Estilo.IMG.EstrelaCheia else Estilo.IMG.EstrelaVazia, { Size = UDim2.fromOffset(tamanho, tamanho), LayoutOrder = i, Parent = f })
	end
	return f
end

-- botão de pedra polida: cor com degradê (claro em cima), contorno de bronze escuro e filete dourado; afunda ao
-- clicar e clareia com o mouse em cima. props.Icone = imagem à esquerda do texto (ou sozinha, sem Text);
-- props.Rotacao gira só o ícone.
function Estilo.botao(props: { [string]: any }, cor: Color3, aoClicar: () -> ()): TextButton
	local b = novo("TextButton", { AutoButtonColor = false, BackgroundColor3 = cor, Text = "", Size = props.Size, Position = props.Position,
		AnchorPoint = props.AnchorPoint or Vector2.zero, LayoutOrder = props.LayoutOrder or 0, Parent = props.Parent }, {
		Estilo.canto(8),
		Estilo.borda(COR.bronzeEscuro, 2),
		novo("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 146, 140)), Rotation = 90 }),
	})
	local filete = Estilo.borda(COR.ouro, 1)
	filete.Transparency = 0.6
	novo("Frame", { Name = "Filete", Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4), BackgroundTransparency = 1, Parent = b }, { Estilo.canto(6), filete })
	local icone: ImageLabel? = nil
	if props.Icone then
		local lado = props.TamanhoIcone or 28
		if props.Text then
			icone = Estilo.icone(props.Icone, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(lado, lado),
				Rotation = props.Rotacao or 0, ZIndex = 2, Parent = b })
		else
			icone = Estilo.icone(props.Icone, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.7, 0, 0.7, 0),
				Rotation = props.Rotacao or 0, ZIndex = 2, Parent = b })
		end
	end
	if props.Text then
		local esquerda = if icone then (props.TamanhoIcone or 28) + 12 else 6
		local t = Estilo.rotulo({ Name = "Texto", Text = props.Text, Size = UDim2.new(1, -esquerda - 6, 1, -8), Position = UDim2.fromOffset(esquerda, 4),
			TextSize = props.TextSize or 22, Parent = b })
		t.ZIndex = 2
	end
	local escala = novo("UIScale", { Parent = b })
	b.MouseEnter:Connect(function()
		filete.Transparency = 0.15
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.06), { Scale = 0.94 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	b.MouseLeave:Connect(function()
		filete.Transparency = 0.6
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	b.Activated:Connect(aoClicar)
	return b
end

return Estilo
