--!strict
-- Constrói a academia (mapa inicial) quando o servidor liga: um ginásio da Grécia antiga,
-- de mármore, com colunas, tochas de fogo e luz de fim de tarde entrando pelo teto aberto.
-- Tudo é feito com peças simples; dá para trocar por modelos melhores depois.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Academia = {}

export type Estacao = {
	exercicio: string, -- chave em Musculos.EXERCICIOS
	prompt: ProximityPrompt,
	barra: BasePart, -- peça que sobe e desce quando o jogador treina
	apoio: BasePart?, -- exercícios com barra (src/server/Barra.luau): onde o jogador fica (banco, plataforma)
	rack: CFrame?, -- exercícios com barra: onde a barra fica apoiada no suporte
}

local CHAO = 1 -- altura do piso

local CORES = {
	piso = Color3.fromRGB(232, 224, 208), -- mármore claro
	pisoBorda = Color3.fromRGB(150, 70, 50), -- terracota
	parede = Color3.fromRGB(226, 218, 200), -- mármore das paredes
	coluna = Color3.fromRGB(240, 234, 222),
	sulco = Color3.fromRGB(205, 197, 180), -- sombra das caneluras da coluna
	ouro = Color3.fromRGB(212, 168, 70),
	faixa = Color3.fromRGB(150, 70, 50),
	metal = Color3.fromRGB(128, 88, 50), -- bronze
	cromado = Color3.fromRGB(200, 155, 85), -- bronze polido
	estofado = Color3.fromRGB(70, 40, 28), -- couro
	anilha = Color3.fromRGB(42, 38, 36), -- ferro escuro
	madeira = Color3.fromRGB(150, 105, 65),
	oliva = Color3.fromRGB(96, 112, 60),
}

local function parte(props: { [string]: any }, pai: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for chave, valor in props do
		(p :: any)[chave] = valor
	end
	p.Parent = pai
	return p
end

-- Barra com anilhas nas pontas (deitada no eixo X).
local function barraComAnilhas(pai: Instance, centro: Vector3, comprimento: number, raioAnilha: number): Part
	local barra = parte({
		Name = "Barra",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(comprimento, 0.25, 0.25),
		CFrame = CFrame.new(centro),
		Color = CORES.cromado,
		Material = Enum.Material.Metal,
	}, pai)
	for _, lado in { -1, 1 } do
		for i = 0, 1 do
			local x = lado * (comprimento / 2 - 0.5 - i * 0.35)
			local anilha = parte({
				Name = "Anilha",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.3, raioAnilha * 2 - i * 0.6, raioAnilha * 2 - i * 0.6),
				CFrame = CFrame.new(centro + Vector3.new(x, 0, 0)),
				Color = CORES.anilha,
				Anchored = false,
				CanCollide = false,
				Massless = true,
			}, pai)
			local solda = Instance.new("WeldConstraint")
			solda.Part0 = barra
			solda.Part1 = anilha
			solda.Parent = anilha
		end
	end
	return barra
end

local function criarPrompt(pai: Instance, posicao: Vector3, aparelho: string): ProximityPrompt
	local ancora = parte({
		Name = "PontoDeTreino",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(posicao),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, pai)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Treinar"
	prompt.ObjectText = aparelho
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = ancora
	return prompt
end

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- cilindro do Roblox deitado no X -> em pé

-- Coluna grega (dórica): base, fuste com caneluras e capitel.
local function coluna(pai: Instance, x: number, z: number, altura: number)
	local m = Instance.new("Model")
	m.Name = "Coluna"
	m.Parent = pai
	local r = 1.05
	parte({ Name = "Plinto", Size = Vector3.new(3, 0.5, 3), CFrame = CFrame.new(x, CHAO + 0.25, z), Color = CORES.coluna, Material = Enum.Material.Marble }, m)
	parte({ Name = "Toro", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.45, 2.7, 2.7), CFrame = CFrame.new(x, CHAO + 0.72, z) * VERTICAL, Color = CORES.coluna, Material = Enum.Material.Marble }, m)
	local fuste = altura - 2.2
	local yf = CHAO + 0.95 + fuste / 2
	parte({ Name = "Fuste", Shape = Enum.PartType.Cylinder, Size = Vector3.new(fuste, r * 2, r * 2), CFrame = CFrame.new(x, yf, z) * VERTICAL, Color = CORES.coluna, Material = Enum.Material.Marble }, m)
	for k = 0, 15 do -- caneluras (os sulcos verticais)
		local ang = k / 16 * math.pi * 2
		parte({
			Name = "Canelura",
			Size = Vector3.new(0.14, fuste - 0.6, 0.06),
			CFrame = CFrame.new(x, yf, z) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, r - 0.01),
			Color = CORES.sulco,
			Material = Enum.Material.Marble,
			CanCollide = false,
		}, m)
	end
	local yc = CHAO + 0.95 + fuste
	parte({ Name = "Colarinho", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, r * 2 + 0.15, r * 2 + 0.15), CFrame = CFrame.new(x, yc - 0.3, z) * VERTICAL, Color = CORES.ouro, Material = Enum.Material.Metal }, m)
	parte({ Name = "Equino", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.55, 2.9, 2.9), CFrame = CFrame.new(x, yc + 0.27, z) * VERTICAL, Color = CORES.coluna, Material = Enum.Material.Marble }, m)
	parte({ Name = "Abaco", Size = Vector3.new(3.2, 0.7, 3.2), CFrame = CFrame.new(x, yc + 0.9, z), Color = CORES.coluna, Material = Enum.Material.Marble }, m)
end

-- Viga de cima das colunas: arquitrave, friso com tríglifos e cornija.
local function entablamento(pai: Instance, centro: Vector3, comprimento: number, aoLongoDeX: boolean)
	local function caixa(nome: string, dy: number, alto: number, largo: number, cor: Color3, material: Enum.Material)
		local tamanho = if aoLongoDeX then Vector3.new(comprimento, alto, largo) else Vector3.new(largo, alto, comprimento)
		parte({ Name = nome, Size = tamanho, CFrame = CFrame.new(centro + Vector3.new(0, dy, 0)), Color = cor, Material = material }, pai)
	end
	caixa("Arquitrave", 0, 1.4, 3.2, CORES.coluna, Enum.Material.Marble)
	caixa("Friso", 1.45, 1.5, 3.0, CORES.parede, Enum.Material.Marble)
	caixa("FaixaDourada", 0.75, 0.15, 3.3, CORES.ouro, Enum.Material.Metal)
	caixa("Cornija", 2.45, 0.5, 3.8, CORES.coluna, Enum.Material.Marble)
	-- tríglifos (blocos com 3 sulcos) ao longo do friso
	local n = math.floor(comprimento / 3)
	for i = 0, n - 1 do
		local d = -comprimento / 2 + (i + 0.5) * comprimento / n
		for _, lado in { -1, 1 } do
			local pos = centro + (if aoLongoDeX then Vector3.new(d, 1.45, lado * 1.52) else Vector3.new(lado * 1.52, 1.45, d))
			parte({
				Name = "Triglifo",
				Size = if aoLongoDeX then Vector3.new(0.9, 1.3, 0.08) else Vector3.new(0.08, 1.3, 0.9),
				CFrame = CFrame.new(pos),
				Color = Color3.fromRGB(70, 80, 110),
				Material = Enum.Material.Marble,
				CanCollide = false,
			}, pai)
		end
	end
end

-- Tocha de bronze com fogo (a luz quente da sala vem delas).
local function tocha(pai: Instance, posicao: Vector3)
	local m = Instance.new("Model")
	m.Name = "Tocha"
	m.Parent = pai
	for k = 0, 2 do -- tripé
		local ang = k / 3 * math.pi * 2
		parte({
			Name = "Perna",
			Size = Vector3.new(0.18, 3.4, 0.18),
			CFrame = CFrame.new(posicao + Vector3.new(0, 1.7, 0)) * CFrame.Angles(0, ang, 0) * CFrame.Angles(math.rad(12), 0, 0),
			Color = CORES.metal,
			Material = Enum.Material.Metal,
		}, m)
	end
	local bacia = parte({ Name = "Bacia", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.7, 2.2, 2.2), CFrame = CFrame.new(posicao + Vector3.new(0, 3.5, 0)) * VERTICAL, Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	parte({ Name = "Brasas", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.2, 1.8, 1.8), CFrame = CFrame.new(posicao + Vector3.new(0, 3.85, 0)) * VERTICAL, Color = Color3.fromRGB(255, 120, 30), Material = Enum.Material.Neon, CanCollide = false }, m)
	-- O fogo sobe pelo "para cima" da peça onde ele fica. A bacia é um cilindro deitado e virado
	-- (VERTICAL), então o fogo ia de lado: ele fica numa peça invisível sem giro, em cima das brasas.
	local chama = parte({ Name = "Chama", Size = Vector3.new(1.6, 0.2, 1.6), CFrame = CFrame.new(posicao + Vector3.new(0, 3.95, 0)), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }, m)
	local fogo = Instance.new("Fire")
	fogo.Size = 4
	fogo.Heat = 9
	fogo.Color = Color3.fromRGB(255, 140, 40)
	fogo.SecondaryColor = Color3.fromRGB(255, 60, 10)
	fogo.Parent = chama
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(255, 170, 90)
	luz.Range = 22
	luz.Brightness = 1.6
	luz.Shadows = true
	luz.Parent = chama
end

-- Ânfora de bronze num pedestal de mármore (decoração).
local function anfora(pai: Instance, posicao: Vector3)
	parte({ Name = "Pedestal", Size = Vector3.new(2.2, 3, 2.2), CFrame = CFrame.new(posicao + Vector3.new(0, 1.5, 0)), Color = CORES.coluna, Material = Enum.Material.Marble }, pai)
	parte({ Name = "AnforaCorpo", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), CFrame = CFrame.new(posicao + Vector3.new(0, 3.9, 0)), Color = Color3.fromRGB(170, 80, 40), Material = Enum.Material.Slate }, pai)
	parte({ Name = "AnforaGargalo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 0.6, 0.6), CFrame = CFrame.new(posicao + Vector3.new(0, 4.9, 0)) * VERTICAL, Color = Color3.fromRGB(170, 80, 40), Material = Enum.Material.Slate }, pai)
	parte({ Name = "AnforaBoca", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 0.9, 0.9), CFrame = CFrame.new(posicao + Vector3.new(0, 5.35, 0)) * VERTICAL, Color = CORES.anilha, Material = Enum.Material.Slate }, pai)
	parte({ Name = "AnforaFaixa", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.25, 1.62, 1.62), CFrame = CFrame.new(posicao + Vector3.new(0, 3.9, 0)) * VERTICAL, Color = CORES.anilha, Material = Enum.Material.Slate }, pai)
end

-- Oliveira (lado de fora)
local function oliveira(pai: Instance, posicao: Vector3, tamanho: number)
	parte({ Name = "Tronco", Size = Vector3.new(0.9, 5, 0.9) * tamanho, CFrame = CFrame.new(posicao + Vector3.new(0, 2.5 * tamanho, 0)) * CFrame.Angles(0, 0, math.rad(6)), Color = Color3.fromRGB(95, 80, 62), Material = Enum.Material.Wood }, pai)
	for _, d in { Vector3.new(0, 5.5, 0), Vector3.new(1.6, 4.8, 0.6), Vector3.new(-1.4, 5, -0.8), Vector3.new(0.3, 6.3, 1.2) } do
		parte({ Name = "Copa", Shape = Enum.PartType.Ball, Size = Vector3.one * 3.6 * tamanho, CFrame = CFrame.new(posicao + d * tamanho), Color = CORES.oliva, Material = Enum.Material.Grass, CanCollide = false }, pai)
	end
end

local function construirSala(mapa: Model)
	local altura = 22
	-- Chão de fora (areia clara) e a escadaria do templo
	parte({ Name = "Terreno", Size = Vector3.new(320, 1, 320), CFrame = CFrame.new(0, CHAO - 1.5, 0), Color = Color3.fromRGB(196, 178, 140), Material = Enum.Material.Sand }, mapa)
	for i = 0, 2 do
		parte({ Name = "Degrau", Size = Vector3.new(106 - i * 4, 1, 94 - i * 4), CFrame = CFrame.new(0, CHAO - 1.5 + (i + 1) * 0.3, 3), Color = CORES.coluna, Material = Enum.Material.Marble }, mapa)
	end
	-- Piso de mármore com borda de terracota e um círculo no meio
	parte({ Name = "Piso", Size = Vector3.new(94, 1, 74), CFrame = CFrame.new(0, CHAO - 0.5, 0), Color = CORES.piso, Material = Enum.Material.Marble }, mapa)
	for _, z in { -33.5, 33.5 } do
		parte({ Name = "BordaPiso", Size = Vector3.new(90, 0.06, 1), CFrame = CFrame.new(0, CHAO + 0.03, z), Color = CORES.pisoBorda, Material = Enum.Material.Slate, CanCollide = false }, mapa)
	end
	for _, x in { -43.5, 43.5 } do
		parte({ Name = "BordaPiso", Size = Vector3.new(1, 0.06, 68), CFrame = CFrame.new(x, CHAO + 0.03, 0), Color = CORES.pisoBorda, Material = Enum.Material.Slate, CanCollide = false }, mapa)
	end
	for k, raio in { 9, 7.6 } do
		parte({ Name = "Mosaico", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.05 + k * 0.01, raio * 2, raio * 2), CFrame = CFrame.new(0, CHAO + 0.02, 8.5) * VERTICAL, Color = if k == 1 then CORES.pisoBorda else CORES.piso, Material = Enum.Material.Marble, CanCollide = false }, mapa)
	end

	-- Paredes de mármore
	local yParede = CHAO + altura / 2
	parte({ Name = "ParedeFundo", Size = Vector3.new(94, altura, 2), CFrame = CFrame.new(0, yParede, -36), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "ParedeEsquerda", Size = Vector3.new(2, altura, 74), CFrame = CFrame.new(-46, yParede, 0), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "ParedeDireita", Size = Vector3.new(2, altura, 74), CFrame = CFrame.new(46, yParede, 0), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "ParedeFrenteEsq", Size = Vector3.new(38, altura, 2), CFrame = CFrame.new(-28, yParede, 36), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "ParedeFrenteDir", Size = Vector3.new(38, altura, 2), CFrame = CFrame.new(28, yParede, 36), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "SobrePorta", Size = Vector3.new(18, 8, 2), CFrame = CFrame.new(0, CHAO + altura - 4, 36), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	-- Porta fechada (por enquanto ninguém sai para a área de fora): duas folhas de madeira com bronze
	local alturaPorta = altura - 8
	for _, lado in { -1, 1 } do
		parte({ Name = "Porta", Size = Vector3.new(9, alturaPorta, 1.2), CFrame = CFrame.new(lado * 4.5, CHAO + alturaPorta / 2, 36), Color = CORES.madeira, Material = Enum.Material.Wood }, mapa)
		for _, y in { 2.5, alturaPorta - 2.5 } do -- faixas de bronze (de dentro e de fora)
			parte({ Name = "FaixaPorta", Size = Vector3.new(8.6, 0.5, 1.4), CFrame = CFrame.new(lado * 4.5, CHAO + y, 36), Color = CORES.metal, Material = Enum.Material.Metal, CanCollide = false }, mapa)
		end
		parte({ Name = "Argola", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 0.9, 0.9), CFrame = CFrame.new(lado * 1, CHAO + alturaPorta / 2, 36) * CFrame.Angles(0, math.pi / 2, 0), Color = CORES.cromado, Material = Enum.Material.Metal, CanCollide = false }, mapa)
	end
	-- rodapé e faixa dourada nas paredes
	for _, info in {
		{ Vector3.new(90, 1.2, 0.3), Vector3.new(0, 0, -34.9) },
		{ Vector3.new(0.3, 1.2, 70), Vector3.new(-44.9, 0, 0) },
		{ Vector3.new(0.3, 1.2, 70), Vector3.new(44.9, 0, 0) },
	} do
		parte({ Name = "Rodape", Size = info[1], CFrame = CFrame.new(info[2] + Vector3.new(0, CHAO + 0.6, 0)), Color = CORES.faixa, Material = Enum.Material.Slate }, mapa)
		parte({ Name = "FaixaDourada", Size = info[1] * Vector3.new(1, 0.3, 1), CFrame = CFrame.new(info[2] + Vector3.new(0, CHAO + altura - 5, 0)), Color = CORES.ouro, Material = Enum.Material.Metal }, mapa)
	end

	-- Espelho grande na parede do fundo, com moldura de bronze
	parte({ Name = "MolduraEspelho", Size = Vector3.new(62, 11, 0.3), CFrame = CFrame.new(0, CHAO + 7, -34.8), Color = CORES.cromado, Material = Enum.Material.Metal }, mapa)
	parte({
		Name = "Espelho",
		Size = Vector3.new(60, 10, 0.2),
		CFrame = CFrame.new(0, CHAO + 7, -34.6),
		Color = Color3.fromRGB(200, 215, 225),
		Material = Enum.Material.Glass,
		Reflectance = 0.6,
		Transparency = 0.1,
	}, mapa)

	-- Colunatas: uma de cada lado por dentro e o pórtico na entrada
	local alturaColuna = altura - 3.5
	for _, x in { -40, 40 } do
		for z = -28, 28, 8 do
			coluna(mapa, x, z, alturaColuna)
		end
		entablamento(mapa, Vector3.new(x, CHAO + alturaColuna + 0.95, 0), 62, false)
	end
	for _, x in { -21, -13, -5, 5, 13, 21 } do
		coluna(mapa, x, 42, alturaColuna)
	end
	entablamento(mapa, Vector3.new(0, CHAO + alturaColuna + 0.95, 42), 48, true)
	-- frontão (triângulo em cima do pórtico)
	local yFrontao = CHAO + alturaColuna + 3.7
	for _, lado in { -1, 1 } do
		-- a cunha sobe para o lado de trás dela (+Z local): o lado alto fica no meio do frontão
		local cunha = Instance.new("WedgePart")
		cunha.Name = "Frontao"
		cunha.Anchored = true
		cunha.Size = Vector3.new(3, 6, 25)
		cunha.CFrame = CFrame.new(lado * 12.5, yFrontao + 3, 42) * CFrame.Angles(0, -lado * math.pi / 2, 0)
		cunha.Color = CORES.coluna
		cunha.Material = Enum.Material.Marble
		cunha.TopSurface = Enum.SurfaceType.Smooth
		cunha.BottomSurface = Enum.SurfaceType.Smooth
		cunha.Parent = mapa
	end
	-- teto do pórtico
	parte({ Name = "TetoPortico", Size = Vector3.new(50, 0.8, 8), CFrame = CFrame.new(0, yFrontao - 0.2, 39), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)

	-- Teto com abertura no meio (luz do sol entra) e caixotões
	local yTeto = CHAO + altura + 0.5
	parte({ Name = "TetoFundo", Size = Vector3.new(94, 1, 26), CFrame = CFrame.new(0, yTeto, -24), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "TetoFrente", Size = Vector3.new(94, 1, 26), CFrame = CFrame.new(0, yTeto, 24), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "TetoEsq", Size = Vector3.new(30, 1, 22), CFrame = CFrame.new(-32, yTeto, 0), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "TetoDir", Size = Vector3.new(30, 1, 22), CFrame = CFrame.new(32, yTeto, 0), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	for x = -40, 40, 8 do
		for _, z in { -24, 24 } do
			parte({ Name = "Caixotao", Size = Vector3.new(0.6, 0.8, 26), CFrame = CFrame.new(x, yTeto - 0.8, z), Color = CORES.coluna, Material = Enum.Material.Marble, CanCollide = false }, mapa)
		end
	end
	-- borda dourada da abertura
	for _, z in { -11, 11 } do
		parte({ Name = "BordaAbertura", Size = Vector3.new(34, 0.6, 0.6), CFrame = CFrame.new(0, yTeto - 0.6, z), Color = CORES.ouro, Material = Enum.Material.Metal }, mapa)
	end

	-- Tochas de fogo (a luz quente da sala) e ânforas
	for _, pos in {
		Vector3.new(-34, CHAO, -30), Vector3.new(34, CHAO, -30), Vector3.new(-34, CHAO, 30), Vector3.new(34, CHAO, 30),
		Vector3.new(-34, CHAO, -8), Vector3.new(34, CHAO, -8), Vector3.new(-8, CHAO, 46), Vector3.new(8, CHAO, 46),
	} do
		tocha(mapa, pos)
	end
	for _, pos in { Vector3.new(-40, CHAO, -32.5), Vector3.new(40, CHAO, -32.5), Vector3.new(-30, CHAO, 32), Vector3.new(30, CHAO, 32) } do
		anfora(mapa, pos)
	end
	for _, pos in { Vector3.new(-40, CHAO - 1, 62), Vector3.new(38, CHAO - 1, 58), Vector3.new(-64, CHAO - 1, 20), Vector3.new(66, CHAO - 1, -10), Vector3.new(-62, CHAO - 1, -40), Vector3.new(60, CHAO - 1, 40) } do
		oliveira(mapa, pos, 1.3)
	end

	-- Luz de fim de tarde (dourada), sem estourar
	Lighting.ClockTime = 16.8
	Lighting.GeographicLatitude = 38
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(62, 54, 46)
	Lighting.OutdoorAmbient = Color3.fromRGB(120, 105, 90)
	Lighting.ExposureCompensation = 0
	Lighting.EnvironmentDiffuseScale = 0.8
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25
	local function efeito(classe: string, nome: string): Instance
		local e = Lighting:FindFirstChild(nome) or Instance.new(classe)
		e.Name = nome
		e.Parent = Lighting
		return e
	end
	local cor = efeito("ColorCorrectionEffect", "CorGrecia") :: ColorCorrectionEffect
	cor.TintColor = Color3.fromRGB(255, 243, 228)
	cor.Contrast = 0.08
	cor.Saturation = 0.06
	cor.Brightness = 0.02
	local bloom = efeito("BloomEffect", "BrilhoGrecia") :: BloomEffect
	bloom.Intensity = 0.35
	bloom.Size = 24
	bloom.Threshold = 1.3
	local raios = efeito("SunRaysEffect", "RaiosGrecia") :: SunRaysEffect
	raios.Intensity = 0.05
	raios.Spread = 0.6
	local ar = efeito("Atmosphere", "ArGrecia") :: Atmosphere
	ar.Density = 0.28
	ar.Offset = 0.2
	ar.Color = Color3.fromRGB(230, 205, 170)
	ar.Decay = Color3.fromRGB(150, 120, 95)
	ar.Glare = 0.4
	ar.Haze = 1.4
	for _, e in Lighting:GetChildren() do
		if e:IsA("BloomEffect") and e ~= bloom then
			e.Enabled = false
		end
	end

	-- Placa na entrada, no friso do pórtico
	local placa = parte({ Name = "Placa", Size = Vector3.new(22, 2.6, 0.4), CFrame = CFrame.new(0, yFrontao + 1.6, 43.8), Color = CORES.coluna, Material = Enum.Material.Marble }, mapa)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- lado virado para fora (+Z)
	gui.PixelsPerStud = 40
	gui.Parent = placa
	local texto = Instance.new("TextLabel")
	texto.Size = UDim2.fromScale(1, 1)
	texto.BackgroundTransparency = 1
	texto.Text = "ACADEMIA"
	texto.TextScaled = true
	texto.Font = Enum.Font.Antique
	texto.TextColor3 = CORES.ouro
	texto.Parent = gui

	-- Recepção de mármore perto da entrada
	parte({ Name = "Balcao", Size = Vector3.new(10, 3.5, 3), CFrame = CFrame.new(-26, CHAO + 1.75, 28), Color = CORES.coluna, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "BalcaoTampo", Size = Vector3.new(10.6, 0.3, 3.6), CFrame = CFrame.new(-26, CHAO + 3.65, 28), Color = CORES.pisoBorda, Material = Enum.Material.Slate }, mapa)

	-- Ponto de nascimento na entrada
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Entrada"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 0.2, 6)
	spawn.CFrame = CFrame.new(0, CHAO + 0.1, 28)
	spawn.Color = CORES.pisoBorda
	spawn.Material = Enum.Material.Slate
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = mapa
end


-- Placa com o nome do aparelho
local function placa(pai: Instance, posicao: Vector3, texto: string)
	local p = parte({ Name = "PlacaNome", Size = Vector3.new(6, 1.2, 0.2), CFrame = CFrame.new(posicao), Color = CORES.coluna, Material = Enum.Material.Marble }, pai)
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.PixelsPerStud = 50
		gui.Parent = p
		local rotulo = Instance.new("TextLabel")
		rotulo.Size = UDim2.fromScale(1, 1)
		rotulo.BackgroundTransparency = 1
		rotulo.Text = texto
		rotulo.TextScaled = true
		rotulo.Font = Enum.Font.Antique
		rotulo.TextColor3 = CORES.estofado
		rotulo.Parent = gui
	end
end

-- Máquina com pilha de pesos (usada por vários exercícios)
local function construirMaquina(mapa: Model, exercicio: string, titulo: string, cx: number, cz: number, cor: Color3): Estacao
	local m = Instance.new("Model")
	m.Name = exercicio
	m.Parent = mapa
	for _, dx in { -2.2, 2.2 } do
		parte({ Name = "Coluna", Size = Vector3.new(0.5, 8, 0.5), CFrame = CFrame.new(cx + dx, CHAO + 4, cz - 1.5), Color = cor, Material = Enum.Material.Metal }, m)
	end
	parte({ Name = "Trave", Size = Vector3.new(4.9, 0.5, 0.5), CFrame = CFrame.new(cx, CHAO + 8.2, cz - 1.5), Color = cor, Material = Enum.Material.Metal }, m)
	for _, dx in { -0.6, 0.6 } do
		parte({ Name = "Guia", Size = Vector3.new(0.15, 7.6, 0.15), CFrame = CFrame.new(cx + dx, CHAO + 4, cz - 1.5), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	end
	-- pilha de pesos parada + bloco de cima que sobe
	parte({ Name = "Pilha", Size = Vector3.new(1.8, 2.2, 0.9), CFrame = CFrame.new(cx, CHAO + 1.1, cz - 1.5), Color = CORES.anilha, Material = Enum.Material.Metal }, m)
	local topo = parte({ Name = "PesoTopo", Size = Vector3.new(1.8, 0.6, 0.9), CFrame = CFrame.new(cx, CHAO + 2.55, cz - 1.5), Color = CORES.anilha, Material = Enum.Material.Metal }, m)
	-- banco
	parte({ Name = "Assento", Size = Vector3.new(2.2, 0.6, 2.2), CFrame = CFrame.new(cx, CHAO + 1.8, cz + 1.5), Color = CORES.estofado, Material = Enum.Material.Fabric }, m)
	parte({ Name = "PeAssento", Size = Vector3.new(0.5, 1.5, 0.5), CFrame = CFrame.new(cx, CHAO + 0.75, cz + 1.5), Color = cor, Material = Enum.Material.Metal }, m)
	parte({ Name = "Base", Size = Vector3.new(5.4, 0.3, 5), CFrame = CFrame.new(cx, CHAO + 0.15, cz), Color = cor, Material = Enum.Material.Metal }, m)
	placa(m, Vector3.new(cx, CHAO + 9.3, cz - 1.5), titulo)
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 1.5), titulo)
	return { exercicio = exercicio, prompt = prompt, barra = topo }
end

local function construirSupino(mapa: Model): Estacao
	local m = Instance.new("Model")
	m.Name = "Supino"
	m.Parent = mapa
	local cx, cz = -22, -20
	parte({ Name = "Banco", Size = Vector3.new(2, 0.6, 6), CFrame = CFrame.new(cx, CHAO + 1.6, cz), Color = CORES.estofado, Material = Enum.Material.Fabric }, m)
	for _, dz in { -2.4, 2.4 } do
		parte({ Name = "PeBanco", Size = Vector3.new(1.6, 1.3, 0.4), CFrame = CFrame.new(cx, CHAO + 0.65, cz + dz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	for _, dx in { -2.6, 2.6 } do
		parte({ Name = "Suporte", Size = Vector3.new(0.4, 5, 0.4), CFrame = CFrame.new(cx + dx, CHAO + 2.5, cz - 2.6), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	local barra = barraComAnilhas(m, Vector3.new(cx, CHAO + 4.3, cz - 2.6), 9, 1.3)
	barra.CanCollide = false -- quem está deitado segura a barra; ela não empurra ninguém
	-- ganchos onde a barra fica apoiada
	for _, dx in { -2.6, 2.6 } do
		parte({ Name = "Gancho", Size = Vector3.new(0.4, 0.5, 0.5), CFrame = CFrame.new(cx + dx, CHAO + 3.95, cz - 2.35), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	end
	placa(m, Vector3.new(cx, CHAO + 7, cz - 2.6), "Supino")
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 1), "Supino")
	local banco = m:FindFirstChild("Banco") :: BasePart
	return { exercicio = "Supino", prompt = prompt, barra = barra, apoio = banco, rack = barra.CFrame }
end

local function construirRosca(mapa: Model): Estacao
	local m = Instance.new("Model")
	m.Name = "RoscaHalteres"
	m.Parent = mapa
	local cx, cz = 0, -30
	-- Prateleira
	parte({ Name = "Prateleira", Size = Vector3.new(14, 0.4, 2.4), CFrame = CFrame.new(cx, CHAO + 2.8, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	for _, dx in { -6.6, 6.6 } do
		parte({ Name = "PeRack", Size = Vector3.new(0.4, 2.8, 2.4), CFrame = CFrame.new(cx + dx, CHAO + 1.4, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	-- Halteres na prateleira (decoração)
	for i = -2, 2 do
		local x = cx + i * 2.6
		parte({ Name = "Pegada", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 0.25, 0.25), CFrame = CFrame.new(x, CHAO + 3.4, cz), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
		for _, dx in { -0.75, 0.75 } do
			parte({ Name = "Cabeca", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 0.9, 0.9), CFrame = CFrame.new(x + dx, CHAO + 3.4, cz), Color = CORES.anilha }, m)
		end
	end
	-- Banco para rosca e o halter que se mexe
	parte({ Name = "BancoRosca", Size = Vector3.new(4, 1.6, 2), CFrame = CFrame.new(cx, CHAO + 0.8, cz + 6), Color = CORES.estofado, Material = Enum.Material.Fabric }, m)
	parte({ Name = "Pedestal", Size = Vector3.new(0.6, 3, 0.6), CFrame = CFrame.new(cx, CHAO + 1.5, cz + 3.6), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	local halter = barraComAnilhas(m, Vector3.new(cx, CHAO + 3.4, cz + 3.6), 2.4, 0.6)
	placa(m, Vector3.new(cx, CHAO + 6, cz + 0.5), "Rosca com halteres")
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 6), "Rosca com halteres")
	return { exercicio = "Rosca", prompt = prompt, barra = halter }
end

local function construirAgachamento(mapa: Model): Estacao
	local m = Instance.new("Model")
	m.Name = "Agachamento"
	m.Parent = mapa
	local cx, cz = 22, -20
	local plataforma = parte({ Name = "Plataforma", Size = Vector3.new(9, 0.2, 7), CFrame = CFrame.new(cx, CHAO + 0.1, cz), Color = CORES.madeira, Material = Enum.Material.Wood }, m)
	for _, dx in { -3.2, 3.2 } do
		for _, dz in { -2.4, 2.4 } do
			parte({ Name = "Coluna", Size = Vector3.new(0.5, 9, 0.5), CFrame = CFrame.new(cx + dx, CHAO + 4.7, cz + dz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
		end
		parte({ Name = "TraveLado", Size = Vector3.new(0.5, 0.5, 5.3), CFrame = CFrame.new(cx + dx, CHAO + 9.2, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	for _, dz in { -2.4, 2.4 } do
		parte({ Name = "TraveTopo", Size = Vector3.new(6.9, 0.5, 0.5), CFrame = CFrame.new(cx, CHAO + 9.2, cz + dz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	-- barra na altura dos ombros, apoiada em dois ganchos presos nas colunas de trás
	local yBarra = CHAO + 4.55
	local barra = barraComAnilhas(m, Vector3.new(cx, yBarra, cz - 1.6), 9.5, 1.5)
	barra.CanCollide = false -- quem está embaixo segura a barra; ela não empurra ninguém
	for _, dx in { -3.2, 3.2 } do
		parte({ Name = "Gancho", Size = Vector3.new(0.4, 0.3, 1.1), CFrame = CFrame.new(cx + dx, yBarra - 0.27, cz - 1.95), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
		parte({ Name = "Gancho", Size = Vector3.new(0.4, 0.45, 0.15), CFrame = CFrame.new(cx + dx, yBarra - 0.05, cz - 1.42), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	end
	placa(m, Vector3.new(cx, CHAO + 10.3, cz - 2.4), "Agachamento")
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz), "Agachamento")
	return { exercicio = "Agachamento", prompt = prompt, barra = barra, apoio = plataforma, rack = barra.CFrame }
end

function Academia.construir(): { Estacao }
	local antigo = Workspace:FindFirstChild("Academia")
	if antigo then
		antigo:Destroy()
	end
	-- Tira os outros pontos de nascimento (o SpawnLocation padrão do Roblox fica no meio do piso e
	-- mostra a estrela dele no chão); assim todo mundo começa na entrada da academia.
	for _, objeto in Workspace:GetDescendants() do
		if objeto:IsA("SpawnLocation") then
			objeto:Destroy()
		end
	end

	local mapa = Instance.new("Model")
	mapa.Name = "Academia"
	construirSala(mapa)
	local estacoes = {
		construirSupino(mapa),
		construirRosca(mapa),
		construirAgachamento(mapa),
		construirMaquina(mapa, "Puxada", "Puxada alta", -24, 2, CORES.metal),
		construirMaquina(mapa, "Desenvolvimento", "Desenvolvimento", -8, 2, CORES.metal),
		construirMaquina(mapa, "TricepsPolia", "Tríceps na polia", 8, 2, CORES.metal),
		construirMaquina(mapa, "MesaFlexora", "Mesa flexora", 24, 2, CORES.metal),
		construirMaquina(mapa, "Abdominal", "Abdominal", -12, 15, CORES.metal),
		construirMaquina(mapa, "Panturrilha", "Panturrilha em pé", 12, 15, CORES.metal),
	}
	mapa.Parent = Workspace
	return estacoes
end

return Academia
