--!strict
-- MINIMAPA (disco de bronze no canto de baixo, à direita; no toque, no alto) e o MAPA DO OLIMPO (janela maior: clique nele
-- ou tecla M). O chão é uma carta desenhada por cima da planta real do mundo (tools/mapa; folhas e lugares em
-- src/shared/Mapa.luau). O norte (-Z) fica sempre para cima, como a letra N da moldura.
--   * lança branca: onde você está e para onde o corpo aponta; facho claro: para onde a câmera olha;
--   * lugar importante fora da vista fica preso na borda, na direção dele.
-- Leve: no minimapa só se troca o recorte de UMA imagem, no máximo 30 vezes por segundo e só se algo mudou.
-- Não leva o jogador a lugar nenhum: só mostra.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mapa = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Mapa"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local COR, IMG, novo, rotulo, titulo, botao = Estilo.COR, Estilo.IMG, Estilo.novo, Estilo.rotulo, Estilo.titulo, Estilo.botao

local Minimapa = {}
local player = Players.LocalPlayer

local CARTA = Mapa.CARTA
local MOLDURA, PLACA, MARCADORES = "rbxassetid://88722505997384", "rbxassetid://107544839666443", "rbxassetid://134319649137241"
-- casas de 128 px da folha de marcadores (tools/mapa/marcadores.py), da esquerda para a direita e de cima para baixo
local CASAS = { "academia", "herois", "escudo", "coluna", "pedra", "anfora", "mirante", "recepcao", "tridente", "coliseu", "portal", "teatro", "palestra", "estadio", "jogador", "leque" }
local CASA: { [string]: number } = {}
for i, nome in CASAS do
	CASA[nome] = i - 1
end

local LADO = 252 -- a moldura do minimapa, em pixels (antes da escala da tela)
local DISCO = LADO * 0.785 -- o mapa dentro dela (o anel cobre a beirada)
local ESCALA = 1.3 -- pixels por stud no minimapa
local PASSO = 1 / 30
local TINTA, PAPEL = Color3.fromRGB(66, 42, 28), Color3.fromRGB(246, 236, 210)
Minimapa.JANELA = Vector2.new(1010, 700)
local VISTA = Vector2.new(572, 700 + 14 - 102) -- a carta dentro da janela (interface.client: janela)

local function figura(nome: string, tamanho: number, props: { [string]: any }): ImageLabel
	local i = CASA[nome]
	local base: { [string]: any } = { Name = nome, Image = MARCADORES, ImageRectOffset = Vector2.new(i % 4 * 128, i // 4 * 128), ImageRectSize = Vector2.new(128, 128), BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(tamanho, tamanho) }
	for k, v in props do
		base[k] = v
	end
	return novo("ImageLabel", base)
end

-- quem joga: o facho do olhar por baixo e a lança por cima
local function marcador(pai: Instance, tamanho: number): (ImageLabel, ImageLabel)
	local facho = figura("leque", tamanho * 5, { ImageColor3 = Color3.fromRGB(255, 186, 84), ZIndex = 20, Parent = pai })
	local lanca = figura("jogador", tamanho, { ZIndex = 200, Parent = pai })
	return lanca, facho
end

-- posição, direção do corpo e direção da câmera (graus; 0 = leste, como a figura da lança)
local function onde(): (Vector3?, number, number)
	local personagem = player.Character
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
	if not raiz or not raiz:IsA("BasePart") then
		return nil, 0, 0
	end
	local corpo, olhar = raiz.CFrame.LookVector, (workspace.CurrentCamera :: Camera).CFrame
	local frente = if math.abs(olhar.LookVector.Y) > 0.99 then olhar.UpVector else olhar.LookVector
	return raiz.Position, math.deg(math.atan2(corpo.Z, corpo.X)), math.deg(math.atan2(frente.Z, frente.X))
end

-- "raiz": o quadro escalado do HUD; "corpo": a janela "Mapa" de interface.client
function Minimapa.montar(raiz: Frame, corpo: Frame, abrir: () -> (), aberta: () -> boolean)
	-- ---------------------------------------------------------------- o pequeno
	local quadro = novo("TextButton", { Name = "Minimapa", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromOffset(LADO, LADO + 26), Parent = raiz })
	local escalaToque = novo("UIScale", { Parent = quadro })
	local centro = UDim2.fromOffset(LADO / 2, LADO / 2)
	novo("Frame", { Name = "Sombra", AnchorPoint = Vector2.new(0.5, 0.5), Position = centro + UDim2.fromOffset(0, 3), Size = UDim2.fromOffset(LADO * 0.96, LADO * 0.96), BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.6, ZIndex = 1, Parent = quadro }, { Estilo.canto(200) })
	-- (as seis folhas empilhadas, só a que contém a vista aparece: a troca não pisca)
	local folhas: { ImageLabel } = {}
	local recorte = DISCO / ESCALA * CARTA.px
	for i, f in CARTA.folhas do
		folhas[i] = novo("ImageLabel", { Name = "Carta", Image = f.imagem, AnchorPoint = Vector2.new(0.5, 0.5), Position = centro, Size = UDim2.fromOffset(DISCO, DISCO), BackgroundColor3 = Color3.fromRGB(140, 148, 98),
			BorderSizePixel = 0, ImageRectSize = Vector2.new(recorte, recorte), Visible = false, ZIndex = 2, Parent = quadro }, { Estilo.canto(200) })
	end
	local pinos = novo("Frame", { Name = "Pinos", BackgroundTransparency = 1, Position = centro, Size = UDim2.new(), ZIndex = 3, Parent = quadro })
	local marcas: { { f: ImageLabel, ponto: Mapa.Ponto, tamanho: number } } = {}
	for _, p in Mapa.PONTOS do
		local tamanho = if p.grupo == "Heróis" then 25 elseif p.destaque then 29 else 25
		table.insert(marcas, { f = figura(p.icone, tamanho, { ZIndex = if p.destaque then 60 else 50, Visible = false, Parent = pinos }), ponto = p, tamanho = tamanho })
	end
	local eu, facho = marcador(pinos, 26)
	novo("ImageLabel", { Name = "Moldura", Image = MOLDURA, BackgroundTransparency = 1, Size = UDim2.fromOffset(LADO, LADO), ZIndex = 300, Parent = quadro })
	-- a placa com o nome do lugar
	local placa = novo("ImageLabel", { Name = "Placa", Image = PLACA, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(246, 46), ZIndex = 310, Parent = quadro })
	local nome = rotulo({ Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.76, -12, 0, 22), TextColor3 = COR.ouro, TextSize = 18, Font = Estilo.FONTE_TITULO, ZIndex = 311, Parent = placa })
	-- a tecla que abre o mapa grande (no toque, o livro)
	local tecla = novo("Frame", { Name = "Tecla", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(LADO * 0.875, LADO * 0.125), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = COR.fundo, ZIndex = 320, Parent = quadro },
		{ Estilo.canto(100), Estilo.borda(COR.ouro, 2) })
	local letra = rotulo({ Text = "M", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(20, 20), TextSize = 19, TextColor3 = COR.marmore, ZIndex = 321, Parent = tecla })
	local livro = Estilo.icone(IMG.Livro, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.8, 0.8), ZIndex = 321, Parent = tecla })
	quadro.Activated:Connect(abrir)
	quadro.MouseEnter:Connect(function()
		tecla.BackgroundColor3 = COR.vinho
	end)
	quadro.MouseLeave:Connect(function()
		tecla.BackgroundColor3 = COR.fundo
	end)

	-- no toque, embaixo ficam o botão de pular e o painel de peso: o mapa vai para o alto, entre o menu e a estamina
	local function ladoDoToque()
		local toque = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		quadro.AnchorPoint = if toque then Vector2.zero else Vector2.one
		quadro.Position = if toque then UDim2.fromOffset(240, 8) else UDim2.new(1, -10, 1, -10)
		escalaToque.Scale = if toque then 0.88 else 1
		letra.Visible = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
		livro.Visible = not letra.Visible
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(ladoDoToque)
	ladoDoToque()

	-- tecla M (Input Action System)
	local contexto = novo("InputContext", { Name = "MapaContexto" }, {
		novo("InputAction", { Name = "AbrirMapa", Type = Enum.InputActionType.Bool }, { novo("InputBinding", { KeyCode = Enum.KeyCode.M }) }),
	})
	contexto.AbrirMapa.Pressed:Connect(function()
		if not UserInputService:GetFocusedTextBox() and not player:GetAttribute("Competindo") then
			abrir()
		end
	end)
	contexto.Parent = script

	-- ---------------------------------------------------------------- o grande
	local vista = novo("Frame", { Name = "Vista", Size = UDim2.fromOffset(VISTA.X, VISTA.Y), BackgroundColor3 = COR.fundo, BorderSizePixel = 0, ClipsDescendants = true, Active = true, Parent = corpo })
	novo("Frame", { Name = "Filete", Size = vista.Size, BackgroundTransparency = 1, ZIndex = 400, Parent = corpo }, { Estilo.borda(COR.bronze, 4) })
	novo("Frame", { Name = "Filete2", Position = UDim2.fromOffset(5, 5), Size = vista.Size - UDim2.fromOffset(10, 10), BackgroundTransparency = 1, ZIndex = 400, Parent = corpo }, { Estilo.borda(COR.ouro, 1) })
	local grande = novo("Frame", { Name = "Folha", BackgroundTransparency = 1, Parent = vista })
	local function naCarta(x: number, z: number): UDim2
		return UDim2.fromScale((x - CARTA.x1) * CARTA.px / CARTA.largura, (z - CARTA.z1) * CARTA.px / CARTA.altura)
	end
	do -- as folhas, cada uma só com o pedaço dela (o corte passa no meio da sobra)
		local cortesX, cortesY = { 0, 872, CARTA.largura }, { 0, 797, 1367, CARTA.altura }
		for i, f in CARTA.folhas do
			local col, lin = (i - 1) % 2 + 1, (i - 1) // 2 + 1
			local x1, x2, y1, y2 = cortesX[col], cortesX[col + 1], cortesY[lin], cortesY[lin + 1]
			x2, y2 = math.min(x2 + 2, CARTA.largura), math.min(y2 + 2, CARTA.altura) -- 2 px por baixo da vizinha: sem fresta
			novo("ImageLabel", { Name = "Carta", Image = f.imagem, BackgroundTransparency = 1, BorderSizePixel = 0, ImageRectOffset = Vector2.new(x1 - f.x, y1 - f.y), ImageRectSize = Vector2.new(x2 - x1, y2 - y1),
				Position = UDim2.fromScale(x1 / CARTA.largura, y1 / CARTA.altura), Size = UDim2.fromScale((x2 - x1) / CARTA.largura, (y2 - y1) / CARTA.altura), ZIndex = i, Parent = grande })
		end
	end
	local escritos: { TextLabel } = {}
	for _, e in Mapa.ESCRITOS do
		local t = rotulo({ Text = e.nome, AnchorPoint = Vector2.new(0.5, 0.5), Position = naCarta(e.x, e.z), Size = UDim2.fromOffset(190, 22), Font = Enum.Font.Merriweather, TextColor3 = TINTA, TextSize = 18, ZIndex = 30, Parent = grande })
		local traco = t:FindFirstChildOfClass("UIStroke") :: UIStroke
		traco.Color, traco.Transparency, traco.Thickness = PAPEL, 0.25, 2
		table.insert(escritos, t)
	end
	local euGrande, fachoGrande = marcador(grande, 34)
	local pontos: { { f: ImageLabel, nome: TextLabel, ponto: Mapa.Ponto } } = {}
	local linha = 0
	for _, p in Mapa.PONTOS do
		local f = figura(p.icone, if p.destaque then 42 else 34, { Position = naCarta(p.x, p.z), ZIndex = if p.destaque then 60 else 50, Parent = grande })
		local t = rotulo({ Text = p.nome, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.fromOffset(200, 18), TextColor3 = PAPEL, TextSize = 17, ZIndex = 110, Parent = f })
		local traco = t:FindFirstChildOfClass("UIStroke") :: UIStroke
		traco.Color, traco.Transparency, traco.Thickness = TINTA, 0, 2.5
		if p.nome == "Complexo dos Heróis" then -- (em cima, para não ficar atrás do nome das estações)
			t.AnchorPoint, t.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 0, 2)
		elseif p.grupo == "Heróis" then -- (lado a lado: um nome em cada linha)
			t.Position = UDim2.new(0.5, 0, 1, -2 + linha * 17)
			linha += 1
		end
		table.insert(pontos, { f = f, nome = t, ponto = p })
	end

	-- a vista: o que está no meio (studs) e o aumento (pixels por stud). MENOR = a carta enche a janela na largura
	local MENOR = VISTA.X / (CARTA.largura / CARTA.px) * 1.001 -- (um fio a mais: o arredondamento não inverte os limites abaixo)
	local MAIOR = MENOR * 5
	local aumento, meioX, meioZ = MENOR, 100, 280
	local function mostrar(suave: boolean?)
		aumento = math.clamp(aumento, MENOR, MAIOR)
		local meiaX, meiaZ = VISTA.X / 2 / aumento, VISTA.Y / 2 / aumento
		meioX = math.clamp(meioX, CARTA.x1 + meiaX, CARTA.x1 + CARTA.largura / CARTA.px - meiaX)
		meioZ = math.clamp(meioZ, CARTA.z1 + meiaZ, CARTA.z1 + CARTA.altura / CARTA.px - meiaZ)
		local tamanho = UDim2.fromOffset(CARTA.largura / CARTA.px * aumento, CARTA.altura / CARTA.px * aumento)
		local lugar = UDim2.fromOffset(VISTA.X / 2 - (meioX - CARTA.x1) * aumento, VISTA.Y / 2 - (meioZ - CARTA.z1) * aumento)
		if suave then
			TweenService:Create(grande, TweenInfo.new(0.28, Enum.EasingStyle.Quad), { Size = tamanho, Position = lugar }):Play()
		else
			grande.Size, grande.Position = tamanho, lugar
		end
		local perto = aumento / MENOR
		for _, m in pontos do
			-- o complexo dá lugar às três estações dele quando cabe tudo
			m.f.Visible = if m.ponto.perto then perto >= 2.6 else m.ponto.nome ~= "Complexo dos Heróis" or perto < 2.6
			m.nome.Visible = m.ponto.destaque == true or perto >= 1.7
		end
		for _, t in escritos do
			t.Visible = perto >= 1.7
		end
	end
	local function ampliar(vezes: number)
		aumento *= vezes
		mostrar(true)
	end
	for i, sinal in { "+", "-" } do
		botao({ Text = sinal, AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromOffset(VISTA.X - 14, VISTA.Y - 14 - (2 - i) * 50), Size = UDim2.fromOffset(44, 44), TextSize = 30, ZIndex = 410, Parent = corpo }, COR.bronze, function()
			ampliar(if i == 1 then 1.6 else 1 / 1.6)
		end)
	end
	local achar = botao({ Text = "", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromOffset(VISTA.X - 14, VISTA.Y - 14 - 100), Size = UDim2.fromOffset(44, 44), ZIndex = 410, Parent = corpo }, COR.vinho, function()
		local p = onde()
		if p and Mapa.lugar(p.X, p.Z) then
			meioX, meioZ, aumento = p.X, p.Z, math.max(aumento, MENOR * 2.6)
			mostrar(true)
		end
	end)
	figura("jogador", 34, { Position = UDim2.fromScale(0.5, 0.5), Rotation = -90, ZIndex = 411, Parent = achar })
	-- arrastar (mouse ou dedo) e a roda do mouse
	local arrasto: InputObject? = nil
	local ultimo = Vector3.zero
	vista.InputBegan:Connect(function(entrada: InputObject)
		if entrada.UserInputType == Enum.UserInputType.MouseButton1 or entrada.UserInputType == Enum.UserInputType.Touch then
			arrasto, ultimo = entrada, entrada.Position
		end
	end)
	vista.InputChanged:Connect(function(entrada: InputObject)
		if entrada.UserInputType == Enum.UserInputType.MouseWheel then
			ampliar(1.25 ^ math.sign(entrada.Position.Z))
		end
	end)
	UserInputService.InputChanged:Connect(function(entrada: InputObject)
		if not arrasto then
			return
		end
		local dedo = arrasto.UserInputType == Enum.UserInputType.Touch
		if (dedo and entrada == arrasto) or (not dedo and entrada.UserInputType == Enum.UserInputType.MouseMovement) then
			local s = vista.AbsoluteSize.X / VISTA.X * aumento -- (pixels da tela por stud)
			meioX -= (entrada.Position.X - ultimo.X) / s
			meioZ -= (entrada.Position.Y - ultimo.Y) / s
			ultimo = entrada.Position
			mostrar()
		end
	end)
	UserInputService.InputEnded:Connect(function(entrada: InputObject)
		if arrasto and (entrada == arrasto or entrada.UserInputType == Enum.UserInputType.MouseButton1) then
			arrasto = nil
		end
	end)

	-- à direita: os lugares, por grupo, com a distância. Clicar só centraliza o mapa ali
	local lista = novo("ScrollingFrame", { Position = UDim2.fromOffset(VISTA.X + 18, 0), Size = UDim2.new(1, -VISTA.X - 18, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 5, ScrollBarImageColor3 = COR.ouro, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = corpo },
		{ novo("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local distancias: { { texto: TextLabel, ponto: Mapa.Ponto } } = {}
	for g, grupo in { "Lugares", "Heróis", "Competições" } do
		titulo({ Text = if grupo == "Heróis" then "Estações dos heróis" else grupo, LayoutOrder = g * 100, Size = UDim2.new(1, -10, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 21, Parent = lista })
		for i, p in Mapa.PONTOS do
			if p.grupo == grupo then
				local b = novo("TextButton", { Text = "", AutoButtonColor = true, LayoutOrder = g * 100 + i, Size = UDim2.new(1, -10, 0, 50), BackgroundColor3 = COR.fundoClaro, Parent = lista }, { Estilo.canto(8) })
				figura(p.icone, 40, { Position = UDim2.new(0, 27, 0.5, 0), ZIndex = 2, Parent = b })
				rotulo({ Text = p.nome, Position = UDim2.fromOffset(54, 5), Size = UDim2.new(1, -128, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 19, Parent = b })
				rotulo({ Text = p.texto, Position = UDim2.fromOffset(54, 27), Size = UDim2.new(1, -62, 0, 17), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 15, TextColor3 = COR.apagado, Font = Estilo.FONTE_LEVE, Parent = b })
				local d = rotulo({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 7), Size = UDim2.fromOffset(62, 18), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COR.ouro, TextSize = 16, Parent = b })
				table.insert(distancias, { texto = d, ponto = p })
				b.Activated:Connect(function()
					meioX, meioZ, aumento = p.x, p.z, math.max(aumento, MENOR * (if p.perto then 4 else 2.2))
					mostrar(true)
					for _, m in pontos do
						if m.ponto == p then -- o medalhão dá um pulinho
							local s = m.f:FindFirstChildOfClass("UIScale") or novo("UIScale", { Parent = m.f })
							s.Scale = 1.7
							TweenService:Create(s, TweenInfo.new(0.7, Enum.EasingStyle.Back), { Scale = 1 }):Play()
						end
					end
				end)
			end
		end
	end
	mostrar()

	-- ---------------------------------------------------------------- andar
	task.spawn(function()
		local tudo: { any } = { MOLDURA, PLACA, MARCADORES }
		for _, f in CARTA.folhas do
			table.insert(tudo, f.imagem)
		end
		ContentProvider:PreloadAsync(tudo)
	end)
	local RAIO = DISCO / 2
	local folhaDe = 0
	local antes, antesC, antesO, antesAberta = Vector3.new(0, -1e6, 0), 0, 0, false
	local function andar()
		local p, corpoA, olharA = onde()
		local lugar = p and Mapa.lugar(p.X, p.Z)
		-- numa prova (ou na Escadaria, no céu) o mapa sai da frente
		local visivel = lugar ~= nil and player:GetAttribute("Competindo") == nil
		-- (no celular ele fica no lugar do cartão do tutorial: as setas já mostram o caminho)
		local cam = workspace.CurrentCamera
		quadro.Visible = visivel and not (player:GetAttribute("Tutorial") and cam and cam.ViewportSize.Y < 500)
		euGrande.Visible, fachoGrande.Visible = visivel, visivel
		if not p or not lugar or not visivel then
			return
		end
		local grandeAberta = aberta()
		if (p - antes).Magnitude < 0.05 and math.abs(corpoA - antesC) < 0.5 and math.abs(olharA - antesO) < 0.5 and grandeAberta == antesAberta then
			return
		end
		if grandeAberta and not antesAberta then -- abriu: tudo à vista, de novo
			aumento, meioX, meioZ = MENOR, 100, 280
			mostrar()
		end
		local andou = (p - antes).Magnitude >= 0.05 or grandeAberta ~= antesAberta
		antes, antesC, antesO, antesAberta = p, corpoA, olharA, grandeAberta
		eu.Rotation, facho.Rotation = corpoA, olharA
		if andou then
			local cx, cy = (p.X - CARTA.x1) * CARTA.px - recorte / 2, (p.Z - CARTA.z1) * CARTA.px - recorte / 2
			-- a folha de agora serve? Senão, a primeira que contém a vista inteira
			local function serve(i: number): boolean
				local f = CARTA.folhas[i]
				return f ~= nil and cx >= f.x and cy >= f.y and cx + recorte <= f.x + CARTA.lado and cy + recorte <= f.y + CARTA.lado
			end
			local qual = folhaDe
			if not serve(qual) then
				for i in CARTA.folhas do
					if serve(i) then
						qual = i
						break
					end
				end
			end
			if qual == 0 then
				qual = 1
			end
			if qual ~= folhaDe then
				folhaDe = qual
				for i, f in folhas do
					f.Visible = i == qual
				end
			end
			local f = CARTA.folhas[qual]
			folhas[qual].ImageRectOffset = Vector2.new(math.clamp(cx - f.x, 0, CARTA.lado - recorte), math.clamp(cy - f.y, 0, CARTA.lado - recorte))
			local noComplexo = lugar == "Pátio dos Deuses" or lugar == "Complexo dos Heróis"
			for _, m in marcas do
				local d = Vector2.new(m.ponto.x - p.X, m.ponto.z - p.Z) * ESCALA
				local dentro = d.Magnitude < RAIO - m.tamanho * 0.42
				-- as três estações só perto delas; longe, o medalhão do complexo inteiro
				local mostra = if m.ponto.grupo == "Heróis" then noComplexo and dentro elseif m.ponto.nome == "Complexo dos Heróis" then not noComplexo else dentro or m.ponto.destaque == true
				m.f.Visible = mostra
				if mostra then
					local preso = not dentro
					if preso then
						d = d.Unit * (RAIO - 16)
					end
					m.f.Position = UDim2.fromOffset(d.X, d.Y)
					local t = if preso then 21 else m.tamanho
					m.f.Size = UDim2.fromOffset(t, t)
					m.f.ImageTransparency = if preso then 0.12 else 0
				end
			end
			if nome.Text ~= lugar then
				nome.Text = lugar
			end
		end
		if grandeAberta then
			euGrande.Position, fachoGrande.Position = naCarta(p.X, p.Z), naCarta(p.X, p.Z)
			euGrande.Rotation, fachoGrande.Rotation = corpoA, olharA
			for _, d in distancias do
				local longe = (Vector3.new(d.ponto.x, 0, d.ponto.z) - Vector3.new(p.X, 0, p.Z)).Magnitude
				d.texto.Text = `{math.round(longe * 0.28)} m`
			end
		end
	end
	local falta = 0
	RunService.PreRender:Connect(function(dt: number)
		falta += dt
		if falta >= PASSO then
			falta = 0
			andar()
		end
	end)
end

return Minimapa
