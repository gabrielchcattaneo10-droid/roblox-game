--!strict
-- Constrói a academia (mapa inicial) quando o servidor liga: um ginásio da Grécia antiga,
-- de mármore, com colunas, tochas de fogo e luz de fim de tarde entrando pelo teto aberto.
-- Tudo é feito com peças simples; dá para trocar por modelos melhores depois.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Pesos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pesos"))

local Academia = {}

export type Estacao = {
	exercicio: string, -- chave em Musculos.EXERCICIOS
	prompt: ProximityPrompt,
	barra: BasePart, -- peça que sobe e desce quando o jogador treina
	apoio: BasePart?, -- exercícios com barra (src/server/Barra.luau): onde o jogador fica (banco, plataforma)
	rack: CFrame?, -- exercícios com barra: onde a barra fica apoiada no suporte
	sentado: boolean?, -- exercícios com barra feitos sentados (o apoio é o assento)
	inclinacao: number?, -- banco ajustável: graus do encosto (0 deitado, 90 sentado)
	kgFixo: number?, -- halteres trazidos do rack: o peso é o deles (sem - e +)
}

local CHAO = 1 -- altura do piso
-- Tamanho da sala (metade da largura em X e metade do fundo em Z, de parede a parede): tudo da sala segue daqui
local W = 90
local D = 60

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

-- Barra (deitada no eixo X). As anilhas vêm depois, com o peso escolhido (Academia.mostrarPeso): "inicio" é
-- onde fica a primeira anilha (contando do meio da barra), "raioAnilha" o raio da anilha de 20 kg.
local function barraComAnilhas(pai: Instance, centro: Vector3, comprimento: number, raioAnilha: number, inicio: number, pesoBarra: number): Part
	local barra = parte({
		Name = "Barra",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(comprimento, 0.25, 0.25),
		CFrame = CFrame.new(centro),
		Color = CORES.cromado,
		Material = Enum.Material.Metal,
	}, pai)
	barra:SetAttribute("PesoBarra", pesoBarra)
	barra:SetAttribute("RaioAnilha", raioAnilha)
	barra:SetAttribute("InicioAnilhas", inicio)
	return barra
end

-- Peça presa em "pai" (que a animação move) por um Weld com a distância fixa: assim a tela de cada jogador
-- sabe onde ela fica mesmo com a barra em outro lugar.
local function presa(pai: BasePart, props: { [string]: any }, offset: CFrame): Part
	props.Anchored = false
	props.CanCollide = false
	props.Massless = true
	props.CFrame = pai.CFrame * offset
	local p = parte(props, pai)
	local solda = Instance.new("Weld")
	solda.Part0 = pai
	solda.Part1 = p
	solda.C0 = offset
	solda.Parent = p
	return p
end

-- Anilhas de cada lado da barra até chegar no peso total (as maiores por dentro)
local ANILHAS = {
	{ kg = 20, raio = 1, grossura = 0.25 },
	{ kg = 10, raio = 0.8, grossura = 0.2 },
	{ kg = 5, raio = 0.6, grossura = 0.15 },
	{ kg = 2.5, raio = 0.45, grossura = 0.12 },
}
local function anilhas(barra: BasePart, total: number)
	for _, filho in barra:GetChildren() do
		if filho.Name == "Anilha" then
			filho:Destroy()
		end
	end
	local raio = barra:GetAttribute("RaioAnilha") :: number
	local porLado = math.max(total - (barra:GetAttribute("PesoBarra") :: number), 0) / 2
	for _, lado in { -1, 1 } do
		local resto, x = porLado, barra:GetAttribute("InicioAnilhas") :: number
		for _, a in ANILHAS do
			while resto >= a.kg - 1e-6 do
				resto -= a.kg
				local d = raio * 2 * a.raio
				presa(barra, { Name = "Anilha", Shape = Enum.PartType.Cylinder, Size = Vector3.new(a.grossura, d, d), Color = CORES.anilha }, CFrame.new(lado * (x + a.grossura / 2), 0, 0))
				x += a.grossura
			end
		end
	end
end

-- Cabeças do halter: crescem com o peso (a pegada estica para caber a mão entre elas)
local function cabecas(pegada: BasePart, kg: number)
	for _, filho in pegada:GetChildren() do
		if filho.Name == "Cabeca" then
			filho:Destroy()
		end
	end
	local d, g = 0.5 + 0.025 * kg, 0.15 + 0.009 * kg
	pegada.Size = Vector3.new(2 * (0.32 + g) + 0.1, 0.25, 0.25)
	for _, lado in { -1, 1 } do
		presa(pegada, { Name = "Cabeca", Shape = Enum.PartType.Cylinder, Size = Vector3.new(g, d, d), Color = CORES.anilha }, CFrame.new(lado * (0.32 + g / 2), 0, 0))
	end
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
	parte({ Name = "Terreno", Size = Vector3.new(2 * W + 240, 1, 2 * D + 240), CFrame = CFrame.new(0, CHAO - 1.5, 0), Color = Color3.fromRGB(196, 178, 140), Material = Enum.Material.Sand }, mapa)
	for i = 0, 2 do
		parte({ Name = "Degrau", Size = Vector3.new(2 * W + 14 - i * 4, 1, 2 * D + 22 - i * 4), CFrame = CFrame.new(0, CHAO - 1.5 + (i + 1) * 0.3, 3), Color = CORES.coluna, Material = Enum.Material.Marble }, mapa)
	end
	-- Piso de mármore com borda de terracota e um círculo no meio
	parte({ Name = "Piso", Size = Vector3.new(2 * W + 2, 1, 2 * D + 2), CFrame = CFrame.new(0, CHAO - 0.5, 0), Color = CORES.piso, Material = Enum.Material.Marble }, mapa)
	for _, z in { -(D - 2.5), D - 2.5 } do
		parte({ Name = "BordaPiso", Size = Vector3.new(2 * W - 2, 0.06, 1), CFrame = CFrame.new(0, CHAO + 0.03, z), Color = CORES.pisoBorda, Material = Enum.Material.Slate, CanCollide = false }, mapa)
	end
	for _, x in { -(W - 2.5), W - 2.5 } do
		parte({ Name = "BordaPiso", Size = Vector3.new(1, 0.06, 2 * D - 4), CFrame = CFrame.new(x, CHAO + 0.03, 0), Color = CORES.pisoBorda, Material = Enum.Material.Slate, CanCollide = false }, mapa)
	end
	for k, raio in { 9, 7.6 } do
		parte({ Name = "Mosaico", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.05 + k * 0.01, raio * 2, raio * 2), CFrame = CFrame.new(0, CHAO + 0.02, 8.5) * VERTICAL, Color = if k == 1 then CORES.pisoBorda else CORES.piso, Material = Enum.Material.Marble, CanCollide = false }, mapa)
	end

	-- Paredes de mármore
	local yParede = CHAO + altura / 2
	parte({ Name = "ParedeFundo", Size = Vector3.new(2 * W + 2, altura, 2), CFrame = CFrame.new(0, yParede, -D), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "ParedeEsquerda", Size = Vector3.new(2, altura, 2 * D + 2), CFrame = CFrame.new(-W, yParede, 0), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "ParedeDireita", Size = Vector3.new(2, altura, 2 * D + 2), CFrame = CFrame.new(W, yParede, 0), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "ParedeFrenteEsq", Size = Vector3.new(W - 8, altura, 2), CFrame = CFrame.new(-(W + 10) / 2, yParede, D), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "ParedeFrenteDir", Size = Vector3.new(W - 8, altura, 2), CFrame = CFrame.new((W + 10) / 2, yParede, D), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "SobrePorta", Size = Vector3.new(18, 8, 2), CFrame = CFrame.new(0, CHAO + altura - 4, D), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	-- Porta fechada (por enquanto ninguém sai para a área de fora): duas folhas de madeira com bronze
	local alturaPorta = altura - 8
	for _, lado in { -1, 1 } do
		parte({ Name = "Porta", Size = Vector3.new(9, alturaPorta, 1.2), CFrame = CFrame.new(lado * 4.5, CHAO + alturaPorta / 2, D), Color = CORES.madeira, Material = Enum.Material.Wood }, mapa)
		for _, y in { 2.5, alturaPorta - 2.5 } do -- faixas de bronze (de dentro e de fora)
			parte({ Name = "FaixaPorta", Size = Vector3.new(8.6, 0.5, 1.4), CFrame = CFrame.new(lado * 4.5, CHAO + y, D), Color = CORES.metal, Material = Enum.Material.Metal, CanCollide = false }, mapa)
		end
		parte({ Name = "Argola", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.6, 0.9, 0.9), CFrame = CFrame.new(lado * 1, CHAO + alturaPorta / 2, D) * CFrame.Angles(0, math.pi / 2, 0), Color = CORES.cromado, Material = Enum.Material.Metal, CanCollide = false }, mapa)
	end
	-- rodapé e faixa dourada nas paredes
	for _, info in {
		{ Vector3.new(2 * W - 2, 1.2, 0.3), Vector3.new(0, 0, -(D - 1.1)) },
		{ Vector3.new(0.3, 1.2, 2 * D - 2), Vector3.new(-(W - 1.1), 0, 0) },
		{ Vector3.new(0.3, 1.2, 2 * D - 2), Vector3.new(W - 1.1, 0, 0) },
	} do
		parte({ Name = "Rodape", Size = info[1], CFrame = CFrame.new(info[2] + Vector3.new(0, CHAO + 0.6, 0)), Color = CORES.faixa, Material = Enum.Material.Slate }, mapa)
		parte({ Name = "FaixaDourada", Size = info[1] * Vector3.new(1, 0.3, 1), CFrame = CFrame.new(info[2] + Vector3.new(0, CHAO + altura - 5, 0)), Color = CORES.ouro, Material = Enum.Material.Metal }, mapa)
	end

	-- Espelho grande na parede do fundo, com moldura de bronze
	parte({ Name = "MolduraEspelho", Size = Vector3.new(2 * W - 30, 11, 0.3), CFrame = CFrame.new(0, CHAO + 7, -(D - 1.2)), Color = CORES.cromado, Material = Enum.Material.Metal }, mapa)
	parte({
		Name = "Espelho",
		Size = Vector3.new(2 * W - 32, 10, 0.2),
		CFrame = CFrame.new(0, CHAO + 7, -(D - 1.4)),
		Color = Color3.fromRGB(200, 215, 225),
		Material = Enum.Material.Glass,
		Reflectance = 0.6,
		Transparency = 0.1,
	}, mapa)

	-- Colunatas: uma de cada lado por dentro e o pórtico na entrada
	local alturaColuna = altura - 3.5
	for _, x in { -(W - 6), W - 6 } do
		for z = -(D - 8), D - 8, 8 do
			coluna(mapa, x, z, alturaColuna)
		end
		entablamento(mapa, Vector3.new(x, CHAO + alturaColuna + 0.95, 0), 2 * D - 10, false)
	end
	for _, x in { -21, -13, -5, 5, 13, 21 } do
		coluna(mapa, x, D + 6, alturaColuna)
	end
	entablamento(mapa, Vector3.new(0, CHAO + alturaColuna + 0.95, D + 6), 48, true)
	-- frontão (triângulo em cima do pórtico)
	local yFrontao = CHAO + alturaColuna + 3.7
	for _, lado in { -1, 1 } do
		-- a cunha sobe para o lado de trás dela (+Z local): o lado alto fica no meio do frontão
		local cunha = Instance.new("WedgePart")
		cunha.Name = "Frontao"
		cunha.Anchored = true
		cunha.Size = Vector3.new(3, 6, 25)
		cunha.CFrame = CFrame.new(lado * 12.5, yFrontao + 3, D + 6) * CFrame.Angles(0, -lado * math.pi / 2, 0)
		cunha.Color = CORES.coluna
		cunha.Material = Enum.Material.Marble
		cunha.TopSurface = Enum.SurfaceType.Smooth
		cunha.BottomSurface = Enum.SurfaceType.Smooth
		cunha.Parent = mapa
	end
	-- teto do pórtico
	parte({ Name = "TetoPortico", Size = Vector3.new(50, 0.8, 8), CFrame = CFrame.new(0, yFrontao - 0.2, D + 3), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)

	-- Teto com abertura no meio (luz do sol entra) e caixotões; a abertura cresce junto com a sala
	local yTeto = CHAO + altura + 0.5
	local ax, az = math.floor(W * 0.37), math.floor(D * 0.3) -- metade da abertura em X e em Z
	local fundoTeto = D + 1 - az
	parte({ Name = "TetoFundo", Size = Vector3.new(2 * W + 2, 1, fundoTeto), CFrame = CFrame.new(0, yTeto, -(az + fundoTeto / 2)), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "TetoFrente", Size = Vector3.new(2 * W + 2, 1, fundoTeto), CFrame = CFrame.new(0, yTeto, az + fundoTeto / 2), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "TetoEsq", Size = Vector3.new(W + 1 - ax, 1, 2 * az), CFrame = CFrame.new(-(ax + W + 1) / 2, yTeto, 0), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "TetoDir", Size = Vector3.new(W + 1 - ax, 1, 2 * az), CFrame = CFrame.new((ax + W + 1) / 2, yTeto, 0), Color = CORES.parede, Material = Enum.Material.Marble }, mapa)
	for x = -(W - 6), W - 6, 8 do
		for _, z in { -(az + fundoTeto / 2), az + fundoTeto / 2 } do
			parte({ Name = "Caixotao", Size = Vector3.new(0.6, 0.8, fundoTeto), CFrame = CFrame.new(x, yTeto - 0.8, z), Color = CORES.coluna, Material = Enum.Material.Marble, CanCollide = false }, mapa)
		end
	end
	-- borda dourada da abertura
	for _, z in { -az, az } do
		parte({ Name = "BordaAbertura", Size = Vector3.new(2 * ax, 0.6, 0.6), CFrame = CFrame.new(0, yTeto - 0.6, z), Color = CORES.ouro, Material = Enum.Material.Metal }, mapa)
	end

	-- Tochas de fogo (a luz quente da sala) e ânforas
	-- tochas ao longo das duas paredes do lado (5 de cada lado) e duas na entrada
	for _, x in { -(W - 12), W - 12 } do
		for k = 0, 4 do
			tocha(mapa, Vector3.new(x, CHAO, -(D - 6) + k * (2 * D - 12) / 4))
		end
	end
	tocha(mapa, Vector3.new(-8, CHAO, D + 10))
	tocha(mapa, Vector3.new(8, CHAO, D + 10))
	for _, pos in { Vector3.new(-(W - 6), CHAO, -(D - 3.5)), Vector3.new(W - 6, CHAO, -(D - 3.5)), Vector3.new(-(W - 16), CHAO, D - 4), Vector3.new(W - 16, CHAO, D - 4) } do
		anfora(mapa, pos)
	end
	-- oliveiras do lado de fora (as posições eram para a sala de 46 x 36: acompanham o tamanho)
	for _, pos in { Vector3.new(-40, 0, 62), Vector3.new(38, 0, 58), Vector3.new(-64, 0, 20), Vector3.new(66, 0, -10), Vector3.new(-62, 0, -40), Vector3.new(60, 0, 40) } do
		oliveira(mapa, Vector3.new(pos.X * W / 46, CHAO - 1, pos.Z * D / 36), 1.3)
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
	local placa = parte({ Name = "Placa", Size = Vector3.new(22, 2.6, 0.4), CFrame = CFrame.new(0, yFrontao + 1.6, D + 7.8), Color = CORES.coluna, Material = Enum.Material.Marble }, mapa)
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
	parte({ Name = "Balcao", Size = Vector3.new(10, 3.5, 3), CFrame = CFrame.new(-(W - 20), CHAO + 1.75, D - 8), Color = CORES.coluna, Material = Enum.Material.Marble }, mapa)
	parte({ Name = "BalcaoTampo", Size = Vector3.new(10.6, 0.3, 3.6), CFrame = CFrame.new(-(W - 20), CHAO + 3.65, D - 8), Color = CORES.pisoBorda, Material = Enum.Material.Slate }, mapa)

	-- Ponto de nascimento na entrada
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Entrada"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 0.2, 6)
	spawn.CFrame = CFrame.new(0, CHAO + 0.1, D - 8)
	spawn.Color = CORES.pisoBorda
	spawn.Material = Enum.Material.Slate
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = mapa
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
	local barra = barraComAnilhas(m, Vector3.new(cx, CHAO + 4.3, cz - 2.6), 9, 1.3, 2.9, 20)
	barra.CanCollide = false -- quem está deitado segura a barra; ela não empurra ninguém
	-- ganchos onde a barra fica apoiada
	for _, dx in { -2.6, 2.6 } do
		parte({ Name = "Gancho", Size = Vector3.new(0.4, 0.5, 0.5), CFrame = CFrame.new(cx + dx, CHAO + 3.95, cz - 2.35), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	end
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 1), "Supino")
	local banco = m:FindFirstChild("Banco") :: BasePart
	return { exercicio = "Supino", prompt = prompt, barra = barra, apoio = banco, rack = barra.CFrame }
end

-- Halter: pegada com uma cabeça de ferro em cada ponta (presas na pegada: a animação só move a pegada)
local function halter(pai: Instance, nome: string, cf: CFrame, kg: number): Part
	local pegada = parte({ Name = nome, Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 0.25, 0.25), CFrame = cf, Color = CORES.cromado, Material = Enum.Material.Metal, CanCollide = false }, pai)
	cabecas(pegada, kg)
	return pegada
end

-- Luminária de bronze pendurada no teto, com a luz para baixo (em cima de cada rosca)
local function luminaria(pai: Instance, posicao: Vector3)
	local yTeto = CHAO + 22
	parte({ Name = "Corrente", Size = Vector3.new(0.12, yTeto - posicao.Y, 0.12), CFrame = CFrame.new(posicao.X, (yTeto + posicao.Y) / 2, posicao.Z), Color = CORES.metal, Material = Enum.Material.Metal, CanCollide = false }, pai)
	parte({ Name = "Lampada", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 2.4, 2.4), CFrame = CFrame.new(posicao) * VERTICAL, Color = CORES.cromado, Material = Enum.Material.Metal, CanCollide = false }, pai)
	local brilho = parte({ Name = "Brilho", Size = Vector3.new(2, 0.1, 2), CFrame = CFrame.new(posicao - Vector3.new(0, 0.33, 0)), Color = Color3.fromRGB(255, 200, 120), Material = Enum.Material.Neon, CanCollide = false, CanQuery = false }, pai)
	local luz = Instance.new("SpotLight")
	luz.Face = Enum.NormalId.Bottom
	luz.Angle = 100
	luz.Range = 16
	luz.Brightness = 2.5
	luz.Color = Color3.fromRGB(255, 210, 150)
	luz.Shadows = true
	luz.Parent = brilho
end

-- Os aparelhos do fundo ficam todos virados para o fundo (-Z). A animação (src/client/barra.client.luau) acha
-- no modelo do aparelho a "Barra", o "Assento", a "Almofada" e a "Pilha".

-- Rack de halteres: 20 pares de 2 a 40 kg numa prateleira comprida, na altura da cintura (do leve para o
-- pesado). "base" é o rack no espaço dele: X ao longo da prateleira, +Z para a frente (onde a pessoa fica).
-- Cada par é um Model "Par<kg>" (atributos Kg e Frente) com o halter "Direito" e o "Esquerdo", deitados
-- apontando para quem pega; o atributo "Lugar" de cada halter é onde ele volta. Pegar e guardar:
-- src/server/Halteres.luau.
local function construirRackHalteres(mapa: Model, base: CFrame)
	local m = Instance.new("Model")
	m.Name = "RackHalteres"
	m.Parent = mapa
	local pares = Instance.new("Folder")
	pares.Name = "Pares"
	pares.Parent = m
	local topo = CHAO + 2.6
	-- largura de cada par: dois halteres (a cabeça cresce com o peso, igual a cabecas()) e um espaço
	local larguras, total = {}, 0
	for kg = 2, 40, 2 do
		larguras[kg] = 2 * (0.5 + 0.025 * kg) + 0.5
		total += larguras[kg]
	end
	local comprimento = total + 1
	parte({ Name = "Prateleira", Size = Vector3.new(comprimento, 0.3, 1.8), CFrame = base * CFrame.new(0, topo - 0.15, 0), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	parte({ Name = "Rodape", Size = Vector3.new(comprimento, 0.25, 0.3), CFrame = base * CFrame.new(0, CHAO + 0.4, -0.6), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	for k = 0, 6 do
		local x = -comprimento / 2 + 0.2 + k * (comprimento - 0.4) / 6
		parte({ Name = "PeRack", Size = Vector3.new(0.4, topo - 0.3 - CHAO, 1.4), CFrame = base * CFrame.new(x, (CHAO + topo - 0.3) / 2, 0), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	local frente = base:VectorToWorldSpace(Vector3.zAxis)
	local x = -total / 2
	for kg = 2, 40, 2 do
		local d = 0.5 + 0.025 * kg -- diâmetro da cabeça
		local par = Instance.new("Model")
		par.Name = "Par" .. kg
		par:SetAttribute("Kg", kg)
		par:SetAttribute("Frente", frente)
		par.Parent = pares
		local meio = x + larguras[kg] / 2
		for _, lado in { 1, -1 } do
			-- deitado apontando para a frente: o eixo do cilindro (X) vira Z do rack
			local cf = base * CFrame.new(meio + lado * (d / 2 + 0.05), topo + d / 2, 0) * CFrame.Angles(0, math.pi / 2, 0)
			local h = halter(par, if lado == 1 then "Direito" else "Esquerdo", cf, kg)
			h:SetAttribute("Lugar", cf)
		end
		x += larguras[kg]
	end
	local prompt = criarPrompt(m, (base * CFrame.new(0, CHAO + 3, 2.5)).Position, "Rack de halteres")
	prompt.Name = "Guardar"
	prompt.ActionText = "Guardar halteres"
	prompt.MaxActivationDistance = comprimento / 2 + 4 -- de qualquer ponto na frente do rack
	for _, lx in { -comprimento / 3, 0, comprimento / 3 } do
		luminaria(m, (base * CFrame.new(lx, CHAO + 11, 1)).Position)
	end
end

-- Rosca com barra em pé: a barra fica num suporte na altura do peito
local function construirRoscaBarra(mapa: Model, cx: number, cz: number): Estacao
	local m = Instance.new("Model")
	m.Name = "RoscaBarra"
	m.Parent = mapa
	local y = CHAO + 3.4
	local base = parte({ Name = "Suporte", Size = Vector3.new(1.6, 0.2, 1.6), CFrame = CFrame.new(cx, CHAO + 0.1, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	parte({ Name = "Poste", Size = Vector3.new(0.4, y - 0.325 - CHAO, 0.4), CFrame = CFrame.new(cx, (CHAO + y - 0.325) / 2, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	parte({ Name = "Berco", Size = Vector3.new(1.2, 0.2, 0.5), CFrame = CFrame.new(cx, y - 0.225, cz), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	local barra = barraComAnilhas(m, Vector3.new(cx, y, cz), 5.6, 0.8, 1.75, 10)
	barra.CanCollide = false
	luminaria(m, Vector3.new(cx, CHAO + 11, cz + 1))
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 2.5), "Rosca com barra")
	return { exercicio = "RoscaBarra", prompt = prompt, barra = barra, apoio = base, rack = barra.CFrame }
end

-- Banco ajustável: assento e encosto com dobradiça na parte de trás do assento. O encosto inclina conforme o
-- exercício (Academia.inclinarBanco): 0° = deitado (supino reto), 35° = supino inclinado, 90° = sentado
-- (rosca). Quem está com halteres na mão escolhe o exercício perto dele (src/server/Halteres.luau).
local function construirBanco(mapa: Model, cx: number, cz: number)
	local m = Instance.new("Model")
	m.Name = "BancoAjustavel"
	m.Parent = mapa
	local topo = CHAO + 1.4
	parte({ Name = "Base", Size = Vector3.new(1.8, 0.2, 5.4), CFrame = CFrame.new(cx, CHAO + 0.1, cz + 1.6), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	parte({ Name = "PeAssento", Size = Vector3.new(0.4, 0.9, 0.4), CFrame = CFrame.new(cx, CHAO + 0.55, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	parte({ Name = "PeEncosto", Size = Vector3.new(0.4, 0.8, 0.4), CFrame = CFrame.new(cx, CHAO + 0.6, cz + 3.6), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	parte({ Name = "Assento", Size = Vector3.new(1.6, 0.5, 1.6), CFrame = CFrame.new(cx, topo - 0.25, cz), Color = CORES.estofado, Material = Enum.Material.Fabric }, m)
	local encosto = parte({ Name = "Encosto", Size = Vector3.new(1.6, 3.8, 0.4), CFrame = CFrame.new(cx, topo, cz + 0.8), Color = CORES.estofado, Material = Enum.Material.Fabric }, m)
	encosto:SetAttribute("Dobradica", Vector3.new(cx, topo, cz + 0.8))
	Academia.inclinarBanco(m, 90)
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz), "Banco")
	prompt.Enabled = false -- o exercício é escolhido no menu (barra.client); o prompt só marca o lugar
	luminaria(m, Vector3.new(cx, CHAO + 11, cz + 1))
end

-- Inclina o encosto do banco ajustável em volta da dobradiça (graus: 0 deitado, 90 em pé)
function Academia.inclinarBanco(banco: Model, graus: number, tempo: number?)
	local encosto = banco:FindFirstChild("Encosto")
	if not encosto or not encosto:IsA("BasePart") then
		return
	end
	local dobradica = encosto:GetAttribute("Dobradica") :: Vector3
	local a = math.rad(graus)
	local subida = Vector3.new(0, math.sin(a), math.cos(a)) -- para onde o encosto vai a partir da dobradiça
	local frente = Vector3.new(0, math.cos(a), -math.sin(a)) -- lado onde a pessoa encosta
	local centro = dobradica + subida * (encosto.Size.Y / 2) - frente * (encosto.Size.Z / 2)
	local cf = CFrame.fromMatrix(centro, Vector3.xAxis, subida)
	if tempo then
		TweenService:Create(encosto, TweenInfo.new(tempo, Enum.EasingStyle.Quad), { CFrame = cf }):Play()
	else
		encosto.CFrame = cf
	end
end

-- Banco Scott (máquina): sentado, com a parte de trás dos braços apoiada numa almofada inclinada, e uma
-- alavanca com pegada que gira em volta do cotovelo. As medidas são para um corpo de escala ~1,1.
local SCOTT_BRACO = 55 -- graus do braço (ombro -> cotovelo) com a vertical, para a frente (o cliente usa o mesmo)
local function construirScott(mapa: Model, cx: number, cz: number): Estacao
	local m = Instance.new("Model")
	m.Name = "RoscaScott"
	m.Parent = mapa
	local topoAssento = CHAO + 1.4
	parte({ Name = "Base", Size = Vector3.new(4.6, 0.2, 4), CFrame = CFrame.new(cx, CHAO + 0.1, cz - 0.9), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	parte({ Name = "PeAssento", Size = Vector3.new(0.4, 0.9, 0.4), CFrame = CFrame.new(cx, CHAO + 0.55, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	local assento = parte({ Name = "Assento", Size = Vector3.new(1.6, 0.5, 1.4), CFrame = CFrame.new(cx, topoAssento - 0.25, cz), Color = CORES.estofado, Material = Enum.Material.Fabric }, m)
	-- ombro de quem senta (escala 1), o braço apoiado e o cotovelo. A borda de cima da almofada fica um pouco
	-- abaixo do ombro (na axila): quem é maior apoia com o braço mais deitado (a animação calcula pela almofada)
	local a = math.rad(SCOTT_BRACO)
	local frente, cima = Vector3.new(0, 0, -1), Vector3.yAxis
	local braco = frente * math.sin(a) - cima * math.cos(a)
	local normal = frente * math.cos(a) + cima * math.sin(a) -- lado de cima da almofada
	local ombro = Vector3.new(cx, topoAssento + 1.82, cz)
	local cotovelo = ombro + braco * 1.28
	-- almofada embaixo da metade de baixo do braço
	local centroAlmofada = ombro + braco * 1.02 - normal * 0.42
	parte({ Name = "Almofada", Size = Vector3.new(3.2, 0.3, 0.9), CFrame = CFrame.fromMatrix(centroAlmofada, Vector3.xAxis, normal), Color = CORES.estofado, Material = Enum.Material.Fabric }, m)
	local baixoAlmofada = centroAlmofada - normal * 0.15
	parte({ Name = "PeAlmofada", Size = Vector3.new(0.4, baixoAlmofada.Y - CHAO, 0.4), CFrame = CFrame.new(cx, (CHAO + baixoAlmofada.Y) / 2, baixoAlmofada.Z), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	-- laterais da máquina com o eixo da alavanca na altura do cotovelo
	for _, lado in { -1, 1 } do
		local x = cx + lado * 2.15
		parte({ Name = "Lateral", Size = Vector3.new(0.3, cotovelo.Y - CHAO, 0.4), CFrame = CFrame.new(x, (CHAO + cotovelo.Y) / 2, cotovelo.Z), Color = CORES.metal, Material = Enum.Material.Metal }, m)
		parte({ Name = "Eixo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 0.5, 0.5), CFrame = CFrame.new(x, cotovelo.Y, cotovelo.Z), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	end
	-- alavanca: pegada (Barra) + dois braços até o eixo, soldados nela; parada com o braço quase esticado
	local antebraco = 1.1
	local dobra = math.rad(25)
	local f = braco * math.cos(dobra) + normal * math.sin(dobra)
	local pegada = parte({ Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4.2, 0.25, 0.25), CFrame = CFrame.fromMatrix(cotovelo + f * antebraco, Vector3.xAxis, f), Color = CORES.cromado, Material = Enum.Material.Metal, CanCollide = false }, m)
	for _, lado in { -1, 1 } do
		local alavanca = parte({ Name = "Alavanca", Size = Vector3.new(0.2, antebraco, 0.2), CFrame = CFrame.fromMatrix(cotovelo + f * antebraco / 2 + Vector3.xAxis * lado * 1.9, Vector3.xAxis, f), Color = CORES.metal, Material = Enum.Material.Metal, Anchored = false, CanCollide = false, Massless = true }, m)
		local solda = Instance.new("WeldConstraint")
		solda.Part0 = pegada
		solda.Part1 = alavanca
		solda.Parent = alavanca
	end
	-- pilha de pesos do lado, como na máquina de verdade: 15 placas de 5 kg (Placa1 é a de cima) e o pino
	-- escolhe quantas sobem (Academia.mostrarPeso põe o pino; a animação sobe as placas)
	local pilha = Instance.new("Folder")
	pilha.Name = "Pilha"
	pilha.Parent = m
	local xp, zp = cx + 3.4, cz - 0.9
	for k = 1, 15 do
		parte({ Name = "Placa" .. k, Size = Vector3.new(1.1, 0.26, 0.8), CFrame = CFrame.new(xp, CHAO + 0.33 + (15 - k) * 0.28, zp), Color = CORES.anilha, Material = Enum.Material.Metal }, pilha)
	end
	for _, dx in { -0.42, 0.42 } do
		parte({ Name = "Guia", Size = Vector3.new(0.1, 6.2, 0.1), CFrame = CFrame.new(xp + dx, CHAO + 3.1, zp), Color = CORES.cromado, Material = Enum.Material.Metal, CanCollide = false }, m)
	end
	parte({ Name = "TravePilha", Size = Vector3.new(1.3, 0.3, 0.4), CFrame = CFrame.new(xp, CHAO + 6.35, zp), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	parte({ Name = "Pino", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.7, 0.14, 0.14), CFrame = CFrame.new(xp, CHAO, zp), Color = CORES.ouro, Material = Enum.Material.Metal, CanCollide = false }, m)
	luminaria(m, Vector3.new(cx, CHAO + 11, cz + 1))
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 0.5), "Rosca Scott")
	return { exercicio = "RoscaScott", prompt = prompt, barra = pegada, apoio = assento, rack = pegada.CFrame, sentado = true }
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
	local barra = barraComAnilhas(m, Vector3.new(cx, yBarra, cz - 1.6), 10, 1.5, 3.4, 20)
	barra.CanCollide = false -- quem está embaixo segura a barra; ela não empurra ninguém
	for _, dx in { -3.2, 3.2 } do
		parte({ Name = "Gancho", Size = Vector3.new(0.4, 0.3, 1.1), CFrame = CFrame.new(cx + dx, yBarra - 0.27, cz - 1.95), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
		parte({ Name = "Gancho", Size = Vector3.new(0.4, 0.45, 0.15), CFrame = CFrame.new(cx + dx, yBarra - 0.05, cz - 1.42), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	end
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
		-- fileira do fundo (o rack de halteres e o banco ajustável vêm depois: não são aparelhos com E)
		construirRoscaBarra(mapa, -4, -(D - 12)),
		construirScott(mapa, 26, -(D - 12)),
		construirAgachamento(mapa),
		construirMaquina(mapa, "Puxada", "Puxada alta", -24, 2, CORES.metal),
		construirMaquina(mapa, "Desenvolvimento", "Desenvolvimento", -8, 2, CORES.metal),
		construirMaquina(mapa, "TricepsPolia", "Tríceps na polia", 8, 2, CORES.metal),
		construirMaquina(mapa, "MesaFlexora", "Mesa flexora", 24, 2, CORES.metal),
		construirMaquina(mapa, "Abdominal", "Abdominal", -12, 15, CORES.metal),
		construirMaquina(mapa, "Panturrilha", "Panturrilha em pé", 12, 15, CORES.metal),
	}
	-- canto dos halteres: o rack ao longo da parede da esquerda (de frente para +X) e o banco ajustável na frente
	construirRackHalteres(mapa, CFrame.new(-(W - 16), 0, -10) * CFrame.Angles(0, math.pi / 2, 0))
	construirBanco(mapa, -(W - 34), -14)
	for _, estacao in estacoes do
		Academia.mostrarPeso(estacao)
	end
	mapa.Parent = Workspace
	return estacoes
end

-- Mostra o peso no aparelho: anilhas na barra, o tamanho dos halteres ou o pino na pilha.
-- Sem "kg", volta para o peso de quando ninguém está usando.
function Academia.mostrarPeso(estacao: Estacao, kg: number?)
	local config = Pesos.EXERCICIOS[estacao.exercicio]
	local m = estacao.barra.Parent
	if not config or not m or estacao.kgFixo then
		return
	end
	local total = kg or config.padrao
	local pilha = m:FindFirstChild("Pilha")
	if estacao.barra:GetAttribute("PesoBarra") then
		anilhas(estacao.barra, total)
	elseif pilha then
		local placa = pilha:FindFirstChild("Placa" .. math.clamp(math.round(total / config.passo), 1, 15))
		local pino = m:FindFirstChild("Pino")
		if placa and placa:IsA("BasePart") and pino and pino:IsA("BasePart") then
			pino.CFrame = placa.CFrame * CFrame.new(0, 0, -0.5) * CFrame.Angles(0, math.pi / 2, 0) -- espetado na frente da placa
		end
	else
		for _, nome in { "Barra", "BarraEsquerda" } do
			local h = m:FindFirstChild(nome)
			if h and h:IsA("BasePart") then
				cabecas(h, total)
			end
		end
	end
end

return Academia
