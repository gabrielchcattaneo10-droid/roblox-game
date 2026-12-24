--!strict
-- TELA DAS CLASSES (catálogo: src/shared/Classes.luau; o servidor sorteia: src/server/Classes.luau).
-- Na janela "Classe" (criada pela interface.client): menu de RPG mitológico grego (mármore, bronze e ouro), com a
-- prévia da classe e da aura, o catálogo por raridade e a barra de rerolls (ver "a janela" mais abaixo).
-- O reroll: o servidor sorteia e src/client/Invocacao.luau mostra a animação.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Classes"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local Invocacao = require(script.Parent:WaitForChild("Invocacao"))
local Robux = require(script.Parent:WaitForChild("Robux"))
local Premium = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Premium"))
local novo, canto, borda = Estilo.novo, Estilo.canto, Estilo.borda

local player = Players.LocalPlayer
local acao = ReplicatedStorage:WaitForChild("ClasseAcao") :: RemoteFunction

local ClassesTela = {}

-- ------------------------------------------------------------------ visual de cada raridade
local function seq(cores: { Color3 }): ColorSequence
	local pontos = {}
	for k, c in cores do
		table.insert(pontos, ColorSequenceKeypoint.new((k - 1) / (#cores - 1), c))
	end
	return ColorSequence.new(pontos)
end
local rgb = Color3.fromRGB
local GRADIENTES: { [string]: ColorSequence } = {
	comum = seq({ rgb(110, 110, 118), rgb(170, 170, 178), rgb(120, 120, 128) }),
	rara = seq({ rgb(20, 70, 190), rgb(80, 160, 255), rgb(30, 90, 210) }),
	epica = seq({ rgb(90, 30, 160), rgb(190, 110, 255), rgb(100, 40, 170) }),
	lendaria = seq({ rgb(190, 120, 10), rgb(255, 205, 60), rgb(255, 250, 210), rgb(255, 205, 60), rgb(190, 120, 10) }),
	mitica = seq({ rgb(100, 0, 20), rgb(224, 17, 60), rgb(255, 160, 180), rgb(224, 17, 60), rgb(100, 0, 20) }),
	god = seq({ rgb(255, 60, 60), rgb(255, 170, 40), rgb(255, 240, 60), rgb(70, 230, 90), rgb(60, 170, 255), rgb(150, 80, 255), rgb(255, 60, 200), rgb(255, 60, 60) }),
	dev = seq({ rgb(0, 0, 0), rgb(50, 0, 100), rgb(170, 90, 255), rgb(20, 0, 40), rgb(0, 0, 0), rgb(60, 0, 120), rgb(200, 140, 255), rgb(0, 0, 0) }),
}

type Animado = { gradiente: UIGradient, raridade: string, traco: UIStroke?, fase: number }
local animados: { Animado } = {}

-- pinta o quadro com o degradê da raridade (e anima as raras de cima); o traço, se houver, pulsa junto
local function estilizar(quadro: GuiObject, raridade: string, traco: UIStroke?): UIGradient
	quadro.BackgroundColor3 = Color3.new(1, 1, 1)
	local g = novo("UIGradient", { Color = GRADIENTES[raridade] or GRADIENTES.comum, Rotation = 20, Parent = quadro })
	if raridade ~= "comum" and raridade ~= "rara" then
		table.insert(animados, { gradiente = g, raridade = raridade, traco = traco, fase = math.random() * 3 })
	end
	if traco then
		traco.Color = Config.raridade(raridade).cor
	end
	return g
end

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for i = #animados, 1, -1 do
		local a = animados[i]
		if not a.gradiente.Parent then
			table.remove(animados, i)
			continue
		end
		local g = a.gradiente
		local tt = t + a.fase
		if a.raridade == "epica" then
			g.Offset = Vector2.new(math.sin(tt * 1.5) * 0.3, 0)
		elseif a.raridade == "lendaria" then
			-- brilho dourado passando
			g.Offset = Vector2.new(((tt * 0.7) % 2.4) - 1.2, 0)
		elseif a.raridade == "mitica" then
			g.Offset = Vector2.new(((tt * 0.9) % 2.4) - 1.2, 0)
			if a.traco then
				local k = 0.5 + 0.5 * math.sin(tt * 6)
				a.traco.Color = rgb(120, 0, 25):Lerp(rgb(255, 120, 150), k)
			end
		elseif a.raridade == "god" then
			g.Rotation = (tt * 120) % 360
			if a.traco then
				local k = (tt * 0.8) % 1
				a.traco.Color = Color3.fromHSV(k, 0.8, 1)
			end
		elseif a.raridade == "dev" then
			-- buraco negro girando rápido, com a borda roxa pulsando
			g.Rotation = (tt * 260) % 360
			g.Offset = Vector2.new(math.sin(tt * 2) * 0.08, math.cos(tt * 2) * 0.08)
			if a.traco then
				local k = 0.5 + 0.5 * math.sin(tt * 9)
				a.traco.Color = rgb(30, 0, 60):Lerp(rgb(220, 170, 255), k)
			end
		end
	end
end)

local animando = false -- a invocação está na tela (src/client/Invocacao.luau)

-- ------------------------------------------------------------------ a janela "Classe" (menu de RPG mitológico grego)
-- Esquerda: prévia 3D do seu personagem com a aura (cores da aura em volta), nome, raridade, bônus e a aura.
-- Direita: catálogo com cartas por raridade (moldura mais rica quanto mais rara), chance e bônus de cada uma.
-- Embaixo: rerolls, o botão de rolar, a compra e as regras de obtenção.
-- Clicar numa carta mostra a classe na esquerda (só prévia: quem dá a classe é o reroll no servidor); "Ver no meu
-- personagem" mostra a aura dela no seu personagem, só na sua tela, por alguns segundos (src/client/auras.client.luau).

local Auras = require(script.Parent:WaitForChild("Auras"))

local M = {
	pedra = rgb(30, 28, 33), -- mármore escuro: fundo dos painéis
	pedraClara = rgb(43, 40, 46),
	veio = rgb(62, 57, 64), -- linhas finas
	marmore = rgb(238, 232, 220), -- mármore claro: títulos
	bronze = rgb(166, 110, 56),
	bronzeEscuro = rgb(92, 60, 32),
	ouro = rgb(226, 182, 74),
	texto = rgb(236, 230, 218),
	apagado = rgb(158, 148, 134),
	vermelho = rgb(214, 80, 66),
}
local FONTE_TITULO = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local FONTE = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local FONTE_LEVE = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
local SEGUNDOS_PREVIA = 8

-- moldura de cada raridade: mais grossa, com filete dourado, enfeites nos cantos e brilho correndo nas mais raras
type Moldura = { cor: Color3, grossura: number, filete: boolean, cantos: boolean, brilho: ColorSequence? }
local MOLDURAS: { [string]: Moldura } = {
	comum = { cor = rgb(128, 124, 118), grossura = 1, filete = false, cantos = false },
	rara = { cor = rgb(84, 146, 226), grossura = 2, filete = false, cantos = false },
	epica = { cor = rgb(162, 96, 232), grossura = 2, filete = false, cantos = true },
	lendaria = { cor = M.ouro, grossura = 2, filete = true, cantos = true },
	mitica = { cor = rgb(222, 44, 72), grossura = 3, filete = true, cantos = true },
	god = { cor = M.ouro, grossura = 3, filete = true, cantos = true, brilho = seq({ rgb(200, 140, 40), rgb(255, 250, 220), rgb(200, 140, 40) }) },
	dev = { cor = rgb(150, 70, 255), grossura = 3, filete = true, cantos = true, brilho = seq({ rgb(60, 0, 120), rgb(220, 180, 255), rgb(60, 0, 120) }) },
}

local function texto(props: { [string]: any }): TextLabel
	local base: { [string]: any } = { BackgroundTransparency = 1, FontFace = FONTE, TextColor3 = M.texto, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center }
	for k, v in props do
		base[k] = v
	end
	return novo("TextLabel", base)
end

-- painel de mármore escuro com moldura dupla (bronze por fora, filete dourado por dentro)
local function painel(props: { [string]: any }): Frame
	local f = novo("Frame", { BackgroundColor3 = M.pedra, BorderSizePixel = 0 }, { canto(6), borda(M.bronze, 2) })
	for k, v in props do
		(f :: any)[k] = v
	end
	local filete = borda(M.ouro, 1)
	filete.Transparency = 0.65
	novo("Frame", { Name = "Filete", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1, Parent = f }, { canto(4), filete })
	return f
end

-- faixa de meandro grego (a "grega"): a mesma imagem de todas as telas (Estilo.meandro)
local function meandro(pai: Instance, posicao: UDim2, largura: number, cor: Color3)
	return Estilo.meandro(pai, posicao, UDim.new(0, largura), 10, cor)
end

-- losango pequeno (enfeite dos cantos)
local function losango(pai: Instance, ancora: Vector2, cor: Color3, tamanho: number)
	novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(ancora.X, ancora.Y), Size = UDim2.fromOffset(tamanho, tamanho), Rotation = 45,
		BackgroundColor3 = cor, BorderSizePixel = 0, ZIndex = 3, Parent = pai }, { borda(M.pedra, 1) })
end

local brilhos: { UIGradient } = {} -- traços das molduras god/dev girando (só com a janela aberta)
local function moldurar(f: GuiObject, raridade: string)
	local m = MOLDURAS[raridade] or MOLDURAS.comum
	local traco = borda(m.cor, m.grossura)
	traco.Parent = f
	if m.brilho then
		local g = novo("UIGradient", { Color = m.brilho, Parent = traco })
		table.insert(brilhos, g)
	end
	if m.filete then
		novo("Frame", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1, Parent = f }, { canto(3), borda(M.ouro, 1) })
	end
	if m.cantos then
		for _, a in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
			losango(f, a, m.cor, 7)
		end
	end
	return traco
end

-- botão de pedra/bronze sem degradê, que afunda um pouco ao clicar
local function botaoGrego(props: { [string]: any }, cor: Color3, contorno: Color3, aoClicar: () -> ()): (TextButton, TextLabel)
	local b = novo("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = cor, BorderSizePixel = 0, Size = props.Size, Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero, LayoutOrder = props.LayoutOrder or 0, ZIndex = props.ZIndex or 1, Parent = props.Parent }, { canto(6), borda(contorno, 2) })
	local t = texto({ Text = props.Text or "", Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(6, 0), TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = props.FontFace or FONTE, TextSize = props.TextSize or 18, TextColor3 = props.TextColor3 or M.texto, TextWrapped = true, ZIndex = (props.ZIndex or 1) + 1, Parent = b })
	local escala = novo("UIScale", { Parent = b })
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = cor:Lerp(Color3.new(1, 1, 1), 0.12)
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = cor
		escala.Scale = 1
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.06), { Scale = 0.95 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	b.Activated:Connect(aoClicar)
	return b, t
end

function ClassesTela.montar(corpo: Frame, botaoMenu: TextButton, textoMenu: TextLabel, fecharJanela: (() -> ())?)
	textoMenu.Size = UDim2.new(1, -84, 0, 30)
	textoMenu.Position = UDim2.fromOffset(74, 8)
	-- faixa da raridade embaixo do botão do menu
	local faixaMenu = novo("Frame", { Name = "Barra", Position = UDim2.new(0, 74, 1, -14), Size = UDim2.new(1, -86, 0, 8), Parent = botaoMenu }, { canto(4) })
	local gradienteMenu: UIGradient? = nil
	local quadroJanela = corpo.Parent :: GuiObject

	local ALTURA_BARRA = 84
	local LARGURA_ESQ = 320

	-- ================================================================ esquerda: a classe em destaque
	local esquerda = painel({ Size = UDim2.new(0, LARGURA_ESQ, 1, -(ALTURA_BARRA + 12)), Parent = corpo })
	local etiqueta = texto({ Text = "SUA CLASSE", Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 10), TextSize = 14, TextColor3 = M.ouro, Parent = esquerda })
	meandro(esquerda, UDim2.fromOffset(12, 30), LARGURA_ESQ - 24, M.bronze)

	-- prévia 3D: o seu personagem girando, com o halo e as partículas nas cores da aura
	local palcoVista = novo("Frame", { Position = UDim2.fromOffset(12, 46), Size = UDim2.new(1, -24, 0, 160), BackgroundColor3 = rgb(20, 18, 22), ClipsDescendants = true,
		Parent = esquerda }, { canto(4), borda(M.veio, 1) })
	local halo = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(150, 150), BackgroundTransparency = 1,
		Parent = palcoVista })
	local aneisHalo: { Frame } = {}
	for k, t in { 0.9, 0.82, 0.72 } do
		local a = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.15 - k * 0.22, 1.15 - k * 0.22),
			BackgroundTransparency = t, BorderSizePixel = 0, Parent = halo }, { novo("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		table.insert(aneisHalo, a)
	end
	local vista = novo("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = rgb(150, 140, 130), LightColor = rgb(255, 245, 230),
		LightDirection = Vector3.new(-0.6, -1, -0.8), ZIndex = 2, Parent = palcoVista })
	local cameraVista = novo("Camera", { FieldOfView = 30, Parent = vista })
	vista.CurrentCamera = cameraVista
	local camadaParticulas = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = palcoVista })
	type Faisca = { quadro: Frame, x: number, y: number, vel: number, vida: number, total: number }
	local faiscas: { Faisca } = {}
	for _ = 1, 18 do
		local q = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 3,
			Parent = camadaParticulas }, { novo("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		table.insert(faiscas, { quadro = q, x = 0.5, y = 1, vel = 0, vida = 0, total = 1 })
	end
	local semAura = texto({ Text = "sem aura", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(100, 16), TextSize = 13,
		TextColor3 = M.apagado, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = palcoVista })

	local iconeClasse = novo("ImageLabel", { Image = "", BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Position = UDim2.fromOffset(10, 210),
		Size = UDim2.fromOffset(34, 34), Parent = esquerda })
	local nomeClasse = texto({ Text = "", Position = UDim2.fromOffset(48, 212), Size = UDim2.new(1, -60, 0, 30), FontFace = FONTE_TITULO, TextSize = 22, TextColor3 = M.marmore,
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = esquerda })
	local pilula = novo("Frame", { Position = UDim2.fromOffset(12, 244), Size = UDim2.fromOffset(0, 22), BackgroundColor3 = M.pedraClara, AutomaticSize = Enum.AutomaticSize.X,
		Parent = esquerda }, { canto(11), novo("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }) })
	local tracoPilula = borda(M.apagado, 1)
	tracoPilula.Parent = pilula
	local textoRaridade = texto({ Text = "", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, TextSize = 13, Parent = pilula })

	-- atributos e bônus
	local linhasAtributo: { TextLabel } = {}
	for k, nome in { "Força por repetição", "Estamina máxima", "Regeneração", "Chance de obter" } do
		local y = 274 + (k - 1) * 22
		texto({ Text = nome, Position = UDim2.fromOffset(12, y), Size = UDim2.new(0.62, -12, 0, 20), FontFace = FONTE_LEVE, TextSize = 15, TextColor3 = M.apagado, Parent = esquerda })
		novo("Frame", { Position = UDim2.fromOffset(12, y + 20), Size = UDim2.new(1, -24, 0, 1), BackgroundColor3 = M.veio, BorderSizePixel = 0, Parent = esquerda })
		table.insert(linhasAtributo, texto({ Text = "", Position = UDim2.new(0.62, 0, 0, y), Size = UDim2.new(0.38, -12, 0, 20), TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Right, Parent = esquerda }))
	end
	local textoAura = texto({ Text = "", Position = UDim2.fromOffset(12, 362), Size = UDim2.new(1, -24, 0, 30), FontFace = FONTE_LEVE, TextSize = 13, TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = M.texto, Parent = esquerda })
	local selecionada: string? = nil
	local tokenPrevia = 0
	local botaoVer, textoVer = botaoGrego({ Text = "Ver aura no meu personagem", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -12),
		Size = UDim2.new(1, -24, 0, 32), TextSize = 15, Parent = esquerda }, M.bronzeEscuro, M.bronze, function()
		local id = selecionada
		if not id or not Auras.definicao(id) then
			return
		end
		tokenPrevia += 1
		local meu = tokenPrevia
		player:SetAttribute("AuraPrevia", id)
		if fecharJanela then
			fecharJanela()
		end
		task.delay(SEGUNDOS_PREVIA, function()
			if tokenPrevia == meu and player:GetAttribute("AuraPrevia") == id then
				player:SetAttribute("AuraPrevia", nil)
			end
		end)
	end)
	Estilo.icone(Estilo.IMG.Olho, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(24, 24), ZIndex = 3, Parent = botaoVer })

	-- ================================================================ direita: o catálogo
	local direita = painel({ Position = UDim2.fromOffset(LARGURA_ESQ + 12, 0), Size = UDim2.new(1, -(LARGURA_ESQ + 12), 1, -(ALTURA_BARRA + 12)), Parent = corpo })
	texto({ Text = "CATÁLOGO DE CLASSES", Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 10), TextSize = 14, TextColor3 = M.ouro, Parent = direita })
	texto({ Text = "clique numa carta para ver", Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 10), TextSize = 12, FontFace = FONTE_LEVE, TextColor3 = M.apagado,
		TextXAlignment = Enum.TextXAlignment.Right, Parent = direita })
	local larguraDireita = 960 - 32 - LARGURA_ESQ - 12 -- a janela tem 960 (interface.client)
	meandro(direita, UDim2.fromOffset(12, 30), larguraDireita - 24, M.bronze)
	local lista = novo("ScrollingFrame", { Position = UDim2.fromOffset(10, 46), Size = UDim2.new(1, -20, 1, -54), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, ScrollBarImageColor3 = M.bronze, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = direita }, {
		novo("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		novo("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 12) }),
	})

	type Carta = { quadro: TextButton, traco: UIStroke, escala: UIScale, atual: Frame, raridade: string }
	local cartas: { [string]: Carta } = {}
	local selecionar: (string?) -> () = function() end
	local ordemLista = 0
	-- da mais rara para a mais comum
	for i = #Config.RARIDADES, 1, -1 do
		local r = Config.RARIDADES[i]
		ordemLista += 1
		local cabeca = novo("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = ordemLista, Parent = lista })
		texto({ Text = Estilo.maiusculas(r.nome), Size = UDim2.new(0.6, 0, 1, 0), FontFace = FONTE_TITULO, TextSize = 16, TextColor3 = r.cor:Lerp(M.marmore, 0.15), Parent = cabeca })
		texto({ Text = `chance total {Config.formatarChance(Config.chanceRaridade(r.id))}`, Size = UDim2.new(0.4, 0, 1, 0), Position = UDim2.fromScale(0.6, 0), TextSize = 13,
			FontFace = FONTE_LEVE, TextColor3 = M.apagado, TextXAlignment = Enum.TextXAlignment.Right, Parent = cabeca })
		novo("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = r.cor, BackgroundTransparency = 0.5,
			BorderSizePixel = 0, Parent = cabeca })
		ordemLista += 1
		local grade = novo("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = ordemLista, Parent = lista }, {
			novo("UIGridLayout", { CellSize = UDim2.fromOffset(130, 122), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
			novo("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6) }),
		})
		for k, c in Config.LISTA do
			if c.raridade ~= r.id then
				continue
			end
			local f = novo("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = M.pedraClara, BorderSizePixel = 0, LayoutOrder = k, Parent = grade }, { canto(5) })
			local traco = moldurar(f, r.id)
			local escala = novo("UIScale", { Parent = f })
			novo("Frame", { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 0, 3), BackgroundColor3 = r.cor, BorderSizePixel = 0, Parent = f })
			novo("ImageLabel", { Image = c.icone, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(42, 42), Parent = f })
			texto({ Text = c.nome, Position = UDim2.fromOffset(8, 52), Size = UDim2.new(1, -16, 0, 36), FontFace = FONTE_TITULO, TextSize = 14, TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = M.marmore, Parent = f })
			texto({ Text = Config.formatarChance(c.chance), Position = UDim2.new(0, 10, 1, -28), Size = UDim2.new(0.5, -10, 0, 18), TextSize = 13, FontFace = FONTE_LEVE,
				TextColor3 = M.apagado, Parent = f })
			Estilo.icone(Estilo.IMG.Forca, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -52, 1, -30), Size = UDim2.fromOffset(20, 20), Parent = f })
			texto({ Text = `+{c.buff}%`, Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.new(0.5, -10, 0, 18), TextSize = 13, TextColor3 = rgb(176, 226, 150),
				TextXAlignment = Enum.TextXAlignment.Right, Parent = f })
			local atual = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(52, 16), BackgroundColor3 = M.ouro,
				Visible = false, ZIndex = 4, Parent = f }, { canto(8) })
			texto({ Text = "ATUAL", Size = UDim2.fromScale(1, 1), TextSize = 11, TextColor3 = M.pedra, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = atual })
			f.MouseEnter:Connect(function()
				f.BackgroundColor3 = M.pedraClara:Lerp(Color3.new(1, 1, 1), 0.06)
			end)
			f.MouseLeave:Connect(function()
				f.BackgroundColor3 = M.pedraClara
			end)
			f.Activated:Connect(function()
				selecionar(c.id)
			end)
			cartas[c.id] = { quadro = f, traco = traco, escala = escala, atual = atual, raridade = r.id }
		end
	end

	-- ================================================================ embaixo: rerolls, rolar, comprar, regras
	local barra = painel({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, ALTURA_BARRA), Parent = corpo })
	texto({ Text = "REROLLS", Position = UDim2.fromOffset(18, 14), Size = UDim2.fromOffset(110, 16), TextSize = 12, TextColor3 = M.ouro, Parent = barra })
	Estilo.icone(Estilo.IMG.Dado, { Position = UDim2.fromOffset(14, 32), Size = UDim2.fromOffset(36, 36), Parent = barra })
	local textoRerolls = texto({ Text = "0", Position = UDim2.fromOffset(56, 30), Size = UDim2.fromOffset(72, 40), FontFace = FONTE_TITULO, TextSize = 30, TextColor3 = M.marmore,
		Parent = barra })
	local aviso = texto({ Text = "", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.new(1, 0, 0, 18), TextSize = 15, TextColor3 = M.vermelho,
		TextXAlignment = Enum.TextXAlignment.Center, Parent = barra })
	local function avisar(t: string)
		aviso.Text = t
		task.delay(3, function()
			if aviso.Text == t then
				aviso.Text = ""
			end
		end)
	end

	-- confirmação (quando a classe atual é lendária ou melhor)
	local confirmar = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, Visible = false, ZIndex = 20,
		Parent = corpo }, { canto(8) })
	local caixaConfirmar = painel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(520, 190), ZIndex = 21, Parent = confirmar })
	local textoConfirmar = texto({ Text = "", Position = UDim2.fromOffset(24, 20), Size = UDim2.new(1, -48, 0, 90), FontFace = FONTE_TITULO, TextSize = 19, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = M.marmore, ZIndex = 22, Parent = caixaConfirmar })
	local aoConfirmar: (() -> ())? = nil
	botaoGrego({ Text = "Rolar mesmo", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -8, 1, -20), Size = UDim2.fromOffset(200, 44), ZIndex = 22,
		Parent = caixaConfirmar }, rgb(120, 36, 30), M.vermelho, function()
		confirmar.Visible = false
		local fn = aoConfirmar
		aoConfirmar = nil
		if fn then
			fn()
		end
	end)
	botaoGrego({ Text = "Cancelar", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 8, 1, -20), Size = UDim2.fromOffset(200, 44), ZIndex = 22, Parent = caixaConfirmar },
		M.pedraClara, M.bronze, function()
		confirmar.Visible = false
		aoConfirmar = nil
	end)

	-- ================================================================ estado e atualização
	local function classeAtual(): Config.Classe?
		local id = player:GetAttribute("Classe")
		return Config.obter(if typeof(id) == "string" then id else nil)
	end

	local coresAura: { Color3 } = {}
	local function mostrarDetalhes()
		local atual = classeAtual()
		local c = Config.obter(selecionada) or atual
		local ehAtual = c ~= nil and atual ~= nil and c.id == atual.id
		etiqueta.Text = if not c then "SUA CLASSE" elseif ehAtual then "SUA CLASSE" else "PRÉVIA DO CATÁLOGO"
		if not c then
			nomeClasse.Text = "Sem classe ainda"
			iconeClasse.Image = ""
			textoRaridade.Text = "USE UM REROLL"
			textoRaridade.TextColor3 = M.apagado
			tracoPilula.Color = M.apagado
			for _, l in linhasAtributo do
				l.Text = "—"
			end
			textoAura.Text = "Role uma classe para ganhar bônus e, nas raras, uma aura."
		else
			local r = Config.raridade(c.raridade)
			nomeClasse.Text = c.nome
			iconeClasse.Image = c.icone
			textoRaridade.Text = Estilo.maiusculas(r.nome)
			textoRaridade.TextColor3 = r.cor:Lerp(M.marmore, 0.1)
			tracoPilula.Color = r.cor
			linhasAtributo[1].Text = `+{c.buff}%`
			linhasAtributo[2].Text = `+{c.estamina}`
			linhasAtributo[3].Text = `+{c.regen}/s`
			linhasAtributo[4].Text = Config.formatarChance(c.chance)
			local aura = Auras.definicao(c.id)
			textoAura.Text = if aura then `Aura — {aura.descricao}` else "Sem aura (comum)"
		end
		local aura = Auras.definicao(if c then c.id else nil)
		coresAura = if aura then aura.cores else {}
		for k, a in aneisHalo do
			a.BackgroundColor3 = if #coresAura > 0 then coresAura[math.min(k, #coresAura)] else M.pedra
			a.Visible = #coresAura > 0
		end
		semAura.Visible = #coresAura == 0
		botaoVer.Visible = aura ~= nil
		textoVer.Text = if c and not ehAtual then `Ver aura de {c.nome}` else "Ver aura no meu personagem"
		-- cartas: a atual com o selo, a selecionada maior e com o contorno claro
		for id, carta in cartas do
			carta.atual.Visible = atual ~= nil and id == atual.id
			local sel = c ~= nil and id == c.id
			local m = MOLDURAS[carta.raridade] or MOLDURAS.comum
			carta.traco.Color = if sel and not m.brilho then M.marmore else m.cor
			carta.traco.Thickness = if sel then m.grossura + 2 else m.grossura
			carta.escala.Scale = if sel then 1.04 else 1
		end
	end
	selecionar = function(id: string?)
		selecionada = id
		mostrarDetalhes()
	end

	local mostrando: string? = "-" -- classe já mostrada (durante a animação não troca: não estraga a surpresa)
	local function mostrar()
		local r = player:GetAttribute("Rerolls")
		textoRerolls.Text = tostring(if typeof(r) == "number" then r else 0)
		local classe = classeAtual()
		if animando or mostrando == (if classe then classe.id else nil) then
			return
		end
		local antiga = mostrando
		mostrando = if classe then classe.id else nil
		-- a seleção acompanha a classe nova (a não ser que esteja olhando outra carta)
		if selecionada == nil or selecionada == antiga then
			selecionada = mostrando
		end
		mostrarDetalhes()
		-- faixa do menu na cor da raridade
		if gradienteMenu then
			gradienteMenu:Destroy()
		end
		gradienteMenu = estilizar(faixaMenu, if classe then classe.raridade else "comum")
		textoMenu.Text = if classe then classe.nome else "Classe"
	end

	local function rolar()
		if animando then
			return
		end
		local r = player:GetAttribute("Rerolls")
		if typeof(r) ~= "number" or r <= 0 then
			avisar("Sem rerolls! Compre mais ao lado.")
			return
		end
		animando = true
		local ok, certo, resposta = pcall(function()
			return acao:InvokeServer("rolar")
		end)
		if not ok or not certo or typeof(resposta) ~= "string" then
			animando = false
			if ok and typeof(resposta) == "string" then
				avisar(resposta)
			end
			mostrar()
			return
		end
		Invocacao.animar(resposta, function()
			animando = false
			mostrar()
		end, corpo:FindFirstAncestorOfClass("ScreenGui"))
	end

	botaoGrego({ Text = "ROLAR CLASSE", Position = UDim2.fromOffset(128, 14), Size = UDim2.fromOffset(220, ALTURA_BARRA - 28), FontFace = FONTE_TITULO, TextSize = 20,
		TextColor3 = rgb(40, 26, 12), Parent = barra }, M.ouro, M.bronzeEscuro, function()
		if animando then
			return
		end
		local atual = classeAtual()
		if atual and Config.raridade(atual.raridade).ordem >= 4 then
			textoConfirmar.Text = `Você vai trocar {atual.nome} ({Config.raridade(atual.raridade).nome}) por uma classe nova. Rolar mesmo?`
			aoConfirmar = rolar
			confirmar.Visible = true
			return
		end
		rolar()
	end)

	-- compra de rerolls (some onde rerolls pagos são proibidos)
	local caixaCompra = novo("Frame", { Position = UDim2.fromOffset(364, 14), Size = UDim2.fromOffset(250, ALTURA_BARRA - 28), BackgroundTransparency = 1, Parent = barra })
	local pacotes = {}
	for _, p in Premium.LISTA do
		if p.aba == "Classes" and Robux.disponivel(p) then
			table.insert(pacotes, p)
		end
	end
	for k, pacote in pacotes do
		botaoGrego({ Text = `{pacote.nome}\n{Robux.texto(pacote)}`, Position = UDim2.fromOffset((k - 1) * 84, 0), Size = UDim2.new(0, 78, 1, 0), TextSize = 14,
			Parent = caixaCompra }, M.pedraClara, M.bronze, function()
			local ok, resposta = Robux.comprar(pacote)
			if not ok and resposta then
				avisar(resposta)
			end
		end)
	end
	local semCompra = texto({ Text = "Compra de rerolls indisponível na sua região", Position = UDim2.fromOffset(364, 14), Size = UDim2.fromOffset(250, ALTURA_BARRA - 28),
		TextWrapped = true, TextSize = 13, FontFace = FONTE_LEVE, TextColor3 = M.apagado, Visible = false, Parent = barra })
	local function politica()
		local bloqueado = player:GetAttribute("RerollsPagosBloqueados") ~= false
		caixaCompra.Visible = not bloqueado
		semCompra.Visible = player:GetAttribute("RerollsPagosBloqueados") == true
	end
	player:GetAttributeChangedSignal("RerollsPagosBloqueados"):Connect(politica)
	politica()
	texto({ Text = `COMO OBTER\n{Config.REROLLS_INICIAIS} rerolls grátis ao começar; mais nos presentes diários ou com Robux. Repetiu a sua classe? O reroll volta. Mítica ou melhor é anunciada no servidor.`,
		Position = UDim2.fromOffset(630, 12), Size = UDim2.new(1, -646, 1, -24), TextWrapped = true, TextSize = 12, FontFace = FONTE_LEVE, TextColor3 = M.apagado,
		TextYAlignment = Enum.TextYAlignment.Top, Parent = barra })

	-- ================================================================ prévia 3D (só com a janela aberta)
	local modelo: Model? = nil
	local function montarVista()
		if modelo then
			modelo:Destroy()
			modelo = nil
		end
		local c = player.Character
		if not c or not c:FindFirstChild("HumanoidRootPart") then
			return
		end
		local antes = c.Archivable
		c.Archivable = true
		local copia = c:Clone()
		c.Archivable = antes
		if not copia then
			return
		end
		for _, d in copia:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Light") or d:IsA("Sound") or d.Name == "AuraPes" then
				d:Destroy()
			end
		end
		local h = copia:FindFirstChildOfClass("Humanoid")
		if h then
			h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		copia:PivotTo(CFrame.new())
		copia.Parent = vista
		modelo = copia
		local cf, tamanho = copia:GetBoundingBox()
		local distancia = tamanho.Y / 2 / math.tan(math.rad(cameraVista.FieldOfView / 2)) * 1.0
		cameraVista.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, tamanho.Y * 0.04, -distancia), cf.Position)
	end

	local function faiscaNova(f: Faisca)
		f.x = 0.28 + math.random() * 0.44
		f.y = 0.75 + math.random() * 0.2
		f.vel = 0.12 + math.random() * 0.18
		f.total = 1.2 + math.random() * 1.2
		f.vida = f.total
		local cor = coresAura[math.random(1, math.max(#coresAura, 1))] or M.ouro
		f.quadro.BackgroundColor3 = cor
		local t = 3 + math.random(0, 3)
		f.quadro.Size = UDim2.fromOffset(t, t)
	end

	RunService.RenderStepped:Connect(function(dt: number)
		if not quadroJanela.Visible then
			return
		end
		local agora = os.clock()
		if modelo then
			modelo:PivotTo(CFrame.Angles(0, math.sin(agora * 0.5) * 0.7, 0)) -- de frente, virando de um lado para o outro
		end
		for k, a in aneisHalo do
			local pulso = 1 + math.sin(agora * 2 + k) * 0.04
			a.Size = UDim2.fromScale((1.15 - (k - 1) * 0.25) * pulso, (1.15 - (k - 1) * 0.25) * pulso)
		end
		for _, f in faiscas do
			if #coresAura == 0 then
				f.quadro.BackgroundTransparency = 1
				continue
			end
			f.vida -= dt
			if f.vida <= 0 then
				faiscaNova(f)
			end
			f.y -= f.vel * dt
			local t = f.vida / f.total
			f.quadro.Position = UDim2.fromScale(f.x + math.sin(agora * 2 + f.total * 5) * 0.01, f.y)
			f.quadro.BackgroundTransparency = 1 - math.sin(t * math.pi) * 0.85
		end
		for i = #brilhos, 1, -1 do
			local g = brilhos[i]
			if not g.Parent then
				table.remove(brilhos, i)
			else
				g.Rotation = (agora * 90) % 360
			end
		end
	end)

	quadroJanela:GetPropertyChangedSignal("Visible"):Connect(function()
		if quadroJanela.Visible then
			montarVista()
			selecionada = mostrando -- abre sempre na sua classe
			mostrarDetalhes()
		elseif modelo then
			modelo:Destroy()
			modelo = nil
		end
	end)

	player:GetAttributeChangedSignal("Classe"):Connect(mostrar)
	player:GetAttributeChangedSignal("Rerolls"):Connect(mostrar)
	mostrar()
end

return ClassesTela
