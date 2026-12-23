--!strict
-- VISUAL DA TELA DE CARREGAMENTO: o Monte Olimpo em camadas (céu, nuvens, templo, mar de nuvens), moldura de meandro,
-- título, barra, mensagens e dicas. Quem decide a porcentagem é carregamento.client.luau.
-- Mora no ReplicatedFirst: não pode usar Estilo.luau, que ainda não chegou ao jogador (cores e fontes são as mesmas).
-- Imagens: tools/carregamento (olimpo.py e artes.py), ids em docs/icones.md.

local ContentProvider = game:GetService("ContentProvider")
local TweenService = game:GetService("TweenService")

local rgb = Color3.fromRGB
local OURO, OURO_CLARO, BRONZE, ESCURO, TEXTO = rgb(226, 182, 74), rgb(255, 236, 170), rgb(166, 110, 56), rgb(28, 19, 16), rgb(247, 240, 226)
local FONTE_TITULO = Enum.Font.Merriweather
local FONTE = Enum.Font.BuilderSansMedium
local function id(n: number): string
	return "rbxassetid://" .. n
end
local IMG = {
	ceu = id(132970537510443),
	temploE = id(72610660102705), -- em duas metades: cada imagem chega com no máximo 1024 px
	temploD = id(96753438676374),
	mar = id(114469717191748),
	nuvemA = id(125320816299827),
	nuvemB = id(105443899709937),
	titulo = id(92594817327353),
	simbolo = id(85940991588372),
	folha = id(74896233531970),
	-- já usadas em outras telas
	meandro = id(88776936334137),
	raios = id(136563597646617),
	brilho = id(74075317831781),
	faisca = id(96864786370172),
}
local MENSAGENS = {
	"Preparando o santuário...",
	"Acendendo as tochas...",
	"Invocando as bênçãos dos deuses...",
	"Organizando os equipamentos...",
	"Preparando a arena...",
	"Polindo o mármore do templo...",
}
local DICAS = {
	"Treine diferentes grupos musculares para desenvolver um físico equilibrado.",
	"Descubra classes divinas para desbloquear bônus exclusivos.",
	"Complete missões para conseguir recompensas.",
	"Explore o Coliseu e participe dos desafios.",
	"Quanto mais você treina, mais forte seu personagem se torna.",
	"Corra na esteira para aumentar sua estamina máxima.",
	"Sem estamina você falha a repetição e sai do aparelho.",
}

local function novo(classe: string, props: { [string]: any }, pai: Instance?): any
	local i = Instance.new(classe) :: any
	for k, v in props do
		i[k] = v
	end
	if pai then
		i.Parent = pai
	end
	return i
end
local function imagem(pai: Instance, img: string, props: { [string]: any }): ImageLabel
	local i = novo("ImageLabel", { Image = img, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5) })
	for k, v in props do
		i[k] = v
	end
	i.Parent = pai
	return i
end
local function animar(alvo: Instance, tempo: number, props: { [string]: any }, estilo: Enum.EasingStyle?, repete: number?, volta: boolean?): Tween
	local t = TweenService:Create(alvo, TweenInfo.new(tempo, estilo or Enum.EasingStyle.Sine, if volta then Enum.EasingDirection.InOut else Enum.EasingDirection.Out, repete or 0, volta or false), props)
	t:Play()
	return t
end
local function degrade(pai: Instance, cores: { Color3 }, rotacao: number?): UIGradient
	local p = {}
	for i, c in cores do
		table.insert(p, ColorSequenceKeypoint.new((i - 1) / (#cores - 1), c))
	end
	return novo("UIGradient", { Color = ColorSequence.new(p), Rotation = rotacao or 0 }, pai)
end

local Tela = {}

function Tela.criar(pai: Instance)
	local viva = true
	local gui = novo("ScreenGui", { Name = "Carregamento", IgnoreGuiInset = true, DisplayOrder = 1000, ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local raiz = novo("Frame", { Name = "Raiz", Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(68, 136, 204), BorderSizePixel = 0, ClipsDescendants = true, Active = true }, gui)

	-- FUNDO: sempre 16:9 cobrindo a tela inteira (em pé, sobra para os lados e o templo fica no meio). O céu e o
	-- templo se prendem no topo e o mar de nuvens embaixo: em tela larga, o corte sai do pé do penhasco
	local fundo = novo("Frame", { Name = "Fundo", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundTransparency = 1 }, raiz)
	local frente = novo("Frame", { Name = "Frente", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), BackgroundTransparency = 1, ZIndex = 5 }, raiz)
	local meio = UDim2.fromScale(0.5, 0.5)
	imagem(fundo, IMG.ceu, { Name = "Ceu", Size = UDim2.fromScale(1, 1), Position = meio })
	local raios = imagem(fundo, IMG.raios, { Name = "Raios", Size = UDim2.fromScale(1.1, 1.1), SizeConstraint = Enum.SizeConstraint.RelativeYY, Position = UDim2.fromScale(0.2, 0.3), ImageColor3 = rgb(255, 232, 176), ImageTransparency = 0.55, ZIndex = 2 })
	animar(raios, 240, { Rotation = 360 }, Enum.EasingStyle.Linear, -1)
	animar(raios, 5, { ImageTransparency = 0.75 }, nil, -1, true)
	-- nuvens soltas passando atrás do templo: { imagem, largura, altura/largura, y, de x, até x, segundos }
	for _, n in { { IMG.nuvemA, 0.3, 239 / 712, 0.34, 0.3, 0.86, 95 }, { IMG.nuvemB, 0.2, 165 / 548, 0.25, 0.98, 0.6, 80 }, { IMG.nuvemB, 0.15, 165 / 548, 0.47, 0.1, 0.36, 110 } } do
		local nuvem = imagem(fundo, n[1] :: string, { Name = "Nuvem", Size = UDim2.fromScale(n[2], (n[2] :: number) * (n[3] :: number) * 16 / 9), Position = UDim2.fromScale(n[5], n[4]), ImageTransparency = 0.1, ZIndex = 3 })
		animar(nuvem, n[7] :: number, { Position = UDim2.fromScale(n[6], n[4]) }, nil, -1, true)
	end
	-- (o templo desce em relação ao céu: abre espaço para o título)
	local templo = novo("Frame", { Name = "Templo", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromScale(0.94, 0.94), Position = UDim2.fromScale(0.5, 0.61), BackgroundTransparency = 1, ZIndex = 4 }, fundo)
	imagem(templo, IMG.temploE, { Name = "Esquerda", AnchorPoint = Vector2.zero, Position = UDim2.fromScale(0.0835, 0.14149), Size = UDim2.fromScale(0.41699, 0.85851) })
	imagem(templo, IMG.temploD, { Name = "Direita", AnchorPoint = Vector2.zero, Position = UDim2.fromScale(0.49951, 0.14149), Size = UDim2.fromScale(0.41602, 0.85851) })
	local mar = imagem(frente, IMG.mar, { Name = "MarDeNuvens", AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromScale(1.08, 1.08 * 512 / 1152), Position = UDim2.fromScale(0.485, 1.03), ZIndex = 5 })
	animar(mar, 16, { Position = UDim2.fromScale(0.515, 1.045) }, nil, -1, true)

	-- sombras para a leitura: leve em cima (título), mais forte embaixo (barra e dicas)
	local function sombra(nome: string, y: number, altura: number, giro: number, forca: number)
		local s = novo("Frame", { Name = nome, AnchorPoint = Vector2.new(0, y), Position = UDim2.fromScale(0, y), Size = UDim2.fromScale(1, altura), BackgroundColor3 = rgb(24, 16, 20), BorderSizePixel = 0, ZIndex = 7 }, raiz)
		novo("UIGradient", { Rotation = giro, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.6, 1 - forca * 0.75), NumberSequenceKeypoint.new(1, 1 - forca) }) }, s)
	end
	sombra("SombraTopo", 0, 0.32, -90, 0.35)
	sombra("SombraBase", 1, 0.46, 90, 0.88)

	-- véu da cor do céu: cobre o cenário até as imagens chegarem
	local veu = novo("Frame", { Name = "Veu", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 6 }, raiz)
	degrade(veu, { rgb(31, 85, 160), rgb(147, 192, 230), rgb(246, 211, 166) }, 90)

	-- MOLDURA: meandro fino, bronze nas pontas e ouro no meio
	local metal = { BRONZE, OURO, OURO_CLARO, OURO, BRONZE }
	local gregas: { ImageLabel } = {}
	for _, y in { 0, 1 } do
		local faixa = novo("Frame", { Name = "Moldura", AnchorPoint = Vector2.new(0.5, y), Position = UDim2.fromScale(0.5, y), Size = UDim2.new(1, 0, 0, 26), BackgroundColor3 = ESCURO, BorderSizePixel = 0, ZIndex = 8 }, raiz)
		local grega = imagem(faixa, IMG.meandro, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0.5, 0, 0.5, if y == 0 then -1 else 1), ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(16, 16) })
		degrade(grega, metal)
		table.insert(gregas, grega)
		local filete = novo("Frame", { AnchorPoint = Vector2.new(0, 1 - y), Position = UDim2.fromScale(0, 1 - y), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, faixa)
		degrade(filete, metal)
	end

	-- TÍTULO
	local topo = novo("CanvasGroup", { Name = "Titulo", AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, GroupTransparency = 1, ZIndex = 9 }, raiz)
	local escalaTopo = novo("UIScale", {}, topo)
	local simbolo = imagem(topo, IMG.simbolo, { Name = "Simbolo", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(64, 64) })
	local titulo = imagem(topo, IMG.titulo, { Name = "Olympus", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 61), Size = UDim2.new(1, 0, 0, 84), ScaleType = Enum.ScaleType.Fit })
	local sub = novo("TextLabel", { Name = "Subtitulo", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 145), Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Font = FONTE_TITULO, Text = "ASCENDA AO PODER DOS DEUSES", TextColor3 = TEXTO, TextScaled = true }, topo)
	novo("UITextSizeConstraint", { MaxTextSize = 20 }, sub)
	novo("UIStroke", { Color = ESCURO, Thickness = 1.5, Transparency = 0.25 }, sub)

	-- BARRA, mensagem e dica
	local base = novo("Frame", { Name = "Base", AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1, ZIndex = 9 }, raiz)
	local escalaBase = novo("UIScale", {}, base)
	local function texto(nome: string, y: number, altura: number, fonte: Enum.Font, tamanho: number, cor: Color3): TextLabel
		return novo("TextLabel", { Name = nome, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, altura), BackgroundTransparency = 1, Font = fonte, TextSize = tamanho, TextColor3 = cor, TextWrapped = true, Text = "" }, base)
	end
	local porcento = texto("Porcentagem", 0, 28, FONTE_TITULO, 24, OURO_CLARO)
	porcento.Text = "0%"
	novo("UIStroke", { Color = ESCURO, Thickness = 1.5, Transparency = 0.2 }, porcento)
	local trilho = novo("Frame", { Name = "Barra", Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 18), BackgroundColor3 = ESCURO, BackgroundTransparency = 0.1 }, base)
	novo("UICorner", { CornerRadius = UDim.new(0.5, 0) }, trilho)
	degrade(novo("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 1.6 }, trilho), metal)
	local miolo = novo("Frame", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1 }, trilho)
	local cheio = novo("Frame", { Name = "Preenchimento", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1) }, miolo)
	novo("UICorner", { CornerRadius = UDim.new(0.5, 0) }, cheio)
	-- faixa clara que corre pelo ouro de tempos em tempos
	local brilhoBarra = novo("UIGradient", { Offset = Vector2.new(-1, 0), Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, OURO), ColorSequenceKeypoint.new(0.42, OURO), ColorSequenceKeypoint.new(0.5, rgb(255, 248, 214)), ColorSequenceKeypoint.new(0.58, OURO), ColorSequenceKeypoint.new(1, OURO) }) }, cheio)
	TweenService:Create(brilhoBarra, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 1.2), { Offset = Vector2.new(1, 0) }):Play()
	local ponta = imagem(cheio, IMG.brilho, { Name = "Ponta", Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(46, 46), ImageColor3 = rgb(255, 226, 140), ZIndex = 2, ImageTransparency = 0.1 })
	animar(ponta, 0.9, { ImageTransparency = 0.45, Size = UDim2.fromOffset(36, 36) }, nil, -1, true)
	local mensagem = texto("Mensagem", 62, 26, FONTE_TITULO, 17, TEXTO)
	mensagem.Text = MENSAGENS[1]
	local linha = novo("Frame", { Name = "Filete", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 95), Size = UDim2.new(0.36, 0, 0, 1), BackgroundColor3 = OURO, BorderSizePixel = 0 }, base)
	novo("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }) }, linha)
	local dica = texto("Dica", 102, 44, FONTE, 18, rgb(222, 208, 186))
	dica.RichText = true
	dica.TextYAlignment = Enum.TextYAlignment.Top

	-- tamanhos conforme a tela (a largura se adapta em pé; em tela baixa o título encolhe mais que a barra, para não cobrir a cúpula)
	local function ajustar()
		local t = raiz.AbsoluteSize
		if t.X < 1 or t.Y < 1 then
			return
		end
		local largura = math.max(t.X, t.Y * 16 / 9)
		fundo.Size = UDim2.fromOffset(largura, largura * 9 / 16)
		frente.Size = fundo.Size
		local e = math.min(t.Y / 720, t.X / 380, 2.4)
		local et, eb = math.max(e, 0.45), math.max(e, 0.62)
		escalaTopo.Scale, escalaBase.Scale = et, eb
		local traco = math.round(16 * math.clamp(e, 0.55, 1.5)) -- a moldura afina em tela pequena
		for _, g in gregas do
			g.Size, g.TileSize = UDim2.new(1, 0, 0, traco), UDim2.fromOffset(traco, traco);
			(g.Parent :: Frame).Size = UDim2.new(1, 0, 0, traco + 10)
		end
		topo.Size = UDim2.fromOffset(math.min(540, t.X / et - 40), 172)
		topo.Position = UDim2.new(0.5, 0, 0, math.max(30 * et, traco + 11))
		base.Size = UDim2.fromOffset(math.min(720, t.X / eb - 56), 146)
		base.Position = UDim2.new(0.5, 0, 1, -34 * eb)
	end
	local ajuste = raiz:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajustar)
	gui.Parent = pai
	ajustar()

	-- mensagem e dica trocam apagando e acendendo
	local function trocar(rotulo: TextLabel, novoTexto: string)
		animar(rotulo, 0.35, { TextTransparency = 1 }).Completed:Wait()
		rotulo.Text = novoTexto
		animar(rotulo, 0.35, { TextTransparency = 0 })
	end
	local function textoDica(i: number): string
		return `<font color="#E2B64A">DICA</font>  {DICAS[i]}`
	end
	local qualDica = math.random(#DICAS)
	dica.Text = textoDica(qualDica)
	local final: string? = nil
	local trocas = task.spawn(function()
		local i = 1
		while true do
			task.wait(2.6)
			if not final then
				i = i % #MENSAGENS + 1
				trocar(mensagem, MENSAGENS[i])
			end
			if i % 3 == 0 then
				qualDica = qualDica % #DICAS + 1
				trocar(dica, textoDica(qualDica))
			end
		end
	end)

	-- poeira dourada subindo e, de vez em quando, uma folha de oliveira levada pelo vento (peças reaproveitadas)
	local function poeira()
		for _ = 1, 14 do
			local p = imagem(raiz, IMG.faisca, { Name = "Poeira", ImageColor3 = rgb(255, 222, 140), ImageTransparency = 1, ZIndex = 7 })
			task.spawn(function()
				task.wait(math.random() * 6)
				while viva do
					local x, y, t = math.random(), 0.25 + math.random() * 0.65, 5 + math.random() * 4
					local lado = 5 + math.random() * 9
					p.Size = UDim2.fromOffset(lado, lado)
					p.Position = UDim2.fromScale(x, y)
					animar(p, t, { Position = UDim2.fromScale(x + 0.05, y - 0.16) }, Enum.EasingStyle.Linear)
					animar(p, t / 2, { ImageTransparency = 0.25 }, nil, 0, true)
					task.wait(t)
				end
			end)
		end
		local folha = imagem(raiz, IMG.folha, { Name = "Folha", Size = UDim2.fromOffset(26, 26), Position = UDim2.fromScale(-0.1, 0), ZIndex = 7 })
		task.spawn(function()
			while viva do
				local y, t = 0.2 + math.random() * 0.3, 7 + math.random() * 3
				folha.Position, folha.Rotation = UDim2.fromScale(-0.05, y), 0
				animar(folha, t, { Rotation = 500 }, Enum.EasingStyle.Linear)
				animar(folha, t, { Position = UDim2.fromScale(1.06, y + 0.32) })
				task.wait(t + 2 + math.random() * 4)
			end
		end)
	end

	-- as imagens da própria tela vêm primeiro; se demorarem, a barra já está visível sobre o céu liso
	task.spawn(function()
		local prontas = false
		task.spawn(function()
			local lista = {}
			for _, img in IMG do
				table.insert(lista, novo("ImageLabel", { Image = img }))
			end
			pcall(function()
				ContentProvider:PreloadAsync(lista)
			end)
			prontas = true
		end)
		local inicio = os.clock()
		while not prontas and os.clock() - inicio < 12 do
			task.wait()
		end
		if not viva then
			return
		end
		animar(veu, 1.2, { BackgroundTransparency = 1 })
		poeira()
		-- título: aparece subindo de leve, com o símbolo crescendo primeiro
		local pos = titulo.Position
		titulo.Position = pos + UDim2.fromOffset(0, 14)
		simbolo.Size = UDim2.fromOffset(44, 44)
		animar(topo, 1.1, { GroupTransparency = 0 })
		animar(titulo, 1.1, { Position = pos }, Enum.EasingStyle.Quart)
		animar(simbolo, 1.2, { Size = UDim2.fromOffset(64, 64) }, Enum.EasingStyle.Back)
		if not titulo.IsLoaded then -- a imagem do título falhou: escreve
			novo("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = FONTE_TITULO, Text = "OLYMPUS", TextColor3 = OURO, TextScaled = true }, titulo)
		end
	end)

	-- a barra persegue o valor real; o número acompanha a barra
	local mostrado = novo("NumberValue", {})
	local andando: Tween? = nil
	mostrado.Changed:Connect(function(v: number)
		cheio.Size = UDim2.fromScale(v, 1)
		porcento.Text = `{math.floor(v * 100 + 0.001)}%`
	end)

	local self = {}
	function self.progresso(p: number)
		if andando then
			andando:Cancel()
		end
		andando = animar(mostrado, 0.45, { Value = p })
	end
	function self.mensagemFinal(t: string)
		final = t
		task.spawn(trocar, mensagem, t)
	end
	function self.viva(): boolean
		return viva
	end
	function self.fechar()
		if not viva then
			return
		end
		viva = false
		task.cancel(trocas)
		ajuste:Disconnect()
		-- só agora entra num CanvasGroup (que perde nitidez em aparelho fraco), para sumir tudo junto
		local grupo = novo("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)
		raiz.Parent = grupo
		-- a câmera avança para o templo enquanto a tela some
		local t = fundo.Size
		animar(fundo, 1, { Size = UDim2.fromOffset(t.X.Offset * 1.12, t.Y.Offset * 1.12) }, Enum.EasingStyle.Quad)
		animar(grupo, 0.9, { GroupTransparency = 1 }).Completed:Once(function()
			gui:Destroy()
			mostrado:Destroy()
		end)
	end
	return self
end

return Tela
