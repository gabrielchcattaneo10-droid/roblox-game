--!strict
-- TEMPLO DO OLIMPO: a arquitetura do mapa (os aparelhos ficam em src/server/Academia.luau e a decoração em
-- src/server/Ambiente.luau). Eixo norte-sul: o jogador nasce na esplanada (sul, 16 studs abaixo), sobe a
-- escadaria e entra no templo. +X é leste, -Z é norte.
--
--   esplanada   x -75..75    z 214..340   (piso em Pecas.BAIXO)      via sacra: z 340..440, até o Coliseu
--   escadaria   x -42..42    z 178..214   pórtico: z 150..178
--   vestíbulo   x -30..30    z 115..150   (recepção e ranking)
--   nave        x -30..30    z -115..115  (até 46 de altura, claraboia no meio), abside redonda ao norte
--   alas        x 30..80     z -115..115  (dos dois lados: pesos livres a oeste, máquinas a leste)
--   pátio       x -224..-82  z -70..70    (a oeste, a céu aberto, com pórticos ao norte e ao sul)
--   câmara      centro (150, 0), raio 36  (a leste, redonda, com cúpula; corredor de x 81 a 116)
--   mirante     x -96..96    z -160..-117 (ao norte, com as esteiras)
--   complexo    x 190..446   z 278..512   (competições: src/shared/Complexo.luau; platô aberto na colina a leste)
--
-- Os aparelhos olham sempre para o norte (-Z): as animações dependem disso.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Mural = require(script.Parent:WaitForChild("Mural"))
local Flora = require(script.Parent:WaitForChild("Flora"))
local Complexo = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Complexo"))
local CHAO, BAIXO, W, D, ALTURA = Pecas.CHAO, Pecas.BAIXO, Pecas.W, Pecas.D, Pecas.ALTURA
local CORES = Pecas.CORES
local VERTICAL = Pecas.VERTICAL
local parte, enfeite = Pecas.parte, Pecas.enfeite

local Templo = {}

local MT = Enum.Material
local LADOS = { -1, 1 }
local LISO = MT.SmoothPlastic
-- os templos gregos eram pintados: o mármore claro fica só nas colunas e molduras
local MARMORE = Color3.fromRGB(240, 228, 204)
local CREME = Color3.fromRGB(222, 200, 162)
local PEDRA = Color3.fromRGB(190, 160, 118)
local OCRE = Color3.fromRGB(214, 166, 104) -- paredes
local SANGUE = Color3.fromRGB(142, 44, 36) -- barra das paredes, pé das colunas, frisos
local AZUL = Color3.fromRGB(38, 88, 140) -- frisos, frontões e forros
local ANIL = Color3.fromRGB(78, 138, 190) -- forros (o teto fica na sombra: um azul mais claro)
local ARENITO = Color3.fromRGB(206, 172, 124) -- piso de fora
local BARRO = Color3.fromRGB(176, 112, 78) -- piso das alas
local TELHA = Color3.fromRGB(178, 88, 58)

-- medidas do templo
local NAVE = 30 -- meia largura da nave (linha das colunas)
local ALTO = 46 -- do piso até o alto das paredes da nave
local CUME = 13 -- quanto o telhado da nave sobe até o meio
local VEST = 150 -- parede da frente do vestíbulo (a porta)
local PORTICO = 178 -- onde a escadaria começa a descer
local PASSO = 16 -- distância entre colunas (e entre os pilares das janelas)
local ABSIDE = 16
local PATIO = { x1 = -224, x2 = -81, z = 70 }
local CAMARA = { x = 150, raio = 36, altura = 22 }

local function modelo(pai: Instance, nome: string): Model
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = pai
	return m
end

-- caixa pelos cantos (alturas contadas a partir do piso do templo), sólida
local function bloco(pai: Instance, nome: string, x1: number, x2: number, y1: number, y2: number, z1: number, z2: number, cor: Color3, material: Enum.Material?): Part
	return parte({
		Name = nome,
		Size = Vector3.new(math.abs(x2 - x1), math.abs(y2 - y1), math.abs(z2 - z1)),
		CFrame = CFrame.new((x1 + x2) / 2, CHAO + (y1 + y2) / 2, (z1 + z2) / 2),
		Color = cor,
		Material = material or LISO,
	}, pai)
end

local function tambor(pai: Instance, nome: string, pos: Vector3, altura: number, diametro: number, cor: Color3, material: Enum.Material?, solido: boolean?): Part
	local p = (if solido then parte else enfeite)({ Name = nome, Shape = Enum.PartType.Cylinder, Size = Vector3.new(altura, diametro, diametro), CFrame = CFrame.new(pos) * VERTICAL, Color = cor, Material = material or LISO }, pai)
	return p :: Part
end

-- Coluna dórica: "pe" no chão, altura total (com a base e o capitel) e raio do fuste
local function coluna(pai: Instance, pe: Vector3, altura: number, raio: number)
	local m = modelo(pai, "Coluna")
	local d = raio * 2
	parte({ Name = "Plinto", Size = Vector3.new(d * 1.45, raio * 0.45, d * 1.45), CFrame = CFrame.new(pe + Vector3.new(0, raio * 0.225, 0)), Color = CREME, Material = LISO }, m)
	tambor(m, "Toro", pe + Vector3.new(0, raio * 0.65, 0), raio * 0.4, d * 1.25, MARMORE)
	local alto = altura - raio * 0.85 - raio * 1.35
	tambor(m, "Fuste", pe + Vector3.new(0, raio * 0.85 + alto / 2, 0), alto, d, MARMORE, nil, true)
	local y = altura - raio * 1.35
	if raio >= 1.4 then -- o pé pintado de vermelho
		tambor(m, "PePintado", pe + Vector3.new(0, raio * 0.85 + alto * 0.12, 0), alto * 0.24, d * 1.05, SANGUE)
	end
	tambor(m, "Colarinho", pe + Vector3.new(0, y - raio * 0.25, 0), raio * 0.22, d * 1.07, CORES.ouro, MT.Metal)
	tambor(m, "Equino", pe + Vector3.new(0, y + raio * 0.3, 0), raio * 0.6, d * 1.32, MARMORE)
	enfeite({ Name = "Abaco", Size = Vector3.new(d * 1.5, raio * 0.75, d * 1.5), CFrame = CFrame.new(pe + Vector3.new(0, altura - raio * 0.375, 0)), Color = CREME, Material = LISO }, m)
end

-- Tocha de bronze com fogo (a luz quente da sala vem delas): base de mármore, tripé com pés de garra, haste
-- com anéis de ouro e uma bacia em dois níveis com borda dourada; em cima, brasas, fogo e faíscas subindo.
local function tocha(pai: Instance, posicao: Vector3, brilho: number?)
	local m = Instance.new("Model")
	m.Name = "Tocha"
	m.Parent = pai
	local function em(y: number): CFrame
		return CFrame.new(posicao + Vector3.new(0, y, 0))
	end
	local function disco(nome: string, y: number, altura: number, diametro: number, cor: Color3, material: Enum.Material)
		return enfeite({ Name = nome, Shape = Enum.PartType.Cylinder, Size = Vector3.new(altura, diametro, diametro), CFrame = em(y) * VERTICAL, Color = cor, Material = material }, m)
	end
	parte({ Name = "Base", Size = Vector3.new(1.7, 0.3, 1.7), CFrame = em(0.15), Color = CORES.coluna, Material = Enum.Material.Marble }, m)
	enfeite({ Name = "FrisoBase", Size = Vector3.new(1.74, 0.06, 1.74), CFrame = em(0.24), Color = CORES.ouro, Material = Enum.Material.Metal }, m)
	for k = 0, 2 do -- tripé: pernas abertas com um pé redondo de bronze
		local giro = CFrame.Angles(0, k / 3 * math.pi * 2, 0)
		local pe = (em(0.45) * giro * CFrame.new(0, 0, 0.62)).Position
		local topo = (em(2.0) * giro * CFrame.new(0, 0, 0.12)).Position
		enfeite({ Name = "Perna", Size = Vector3.new(0.14, 0.14, (topo - pe).Magnitude), CFrame = CFrame.lookAt((pe + topo) / 2, topo), Color = CORES.metal, Material = Enum.Material.Metal }, m)
		enfeite({ Name = "Pe", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.3, CFrame = CFrame.new(pe), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	end
	disco("Haste", 1.9, 3.1, 0.3, CORES.metal, Enum.Material.Metal).CanCollide = true -- ninguém atravessa a tocha
	for _, y in { 1.1, 2.0, 2.9 } do
		disco("Anel", y, 0.12, 0.44, CORES.ouro, Enum.Material.Metal)
	end
	-- bacia: pé estreito, corpo largo e a borda de ouro (de lado parece uma taça)
	disco("PeBacia", 3.3, 0.3, 0.9, CORES.cromado, Enum.Material.Metal)
	disco("Bacia", 3.55, 0.25, 1.6, CORES.cromado, Enum.Material.Metal)
	disco("Bacia", 3.8, 0.3, 2.1, CORES.cromado, Enum.Material.Metal)
	disco("Borda", 3.98, 0.1, 2.3, CORES.ouro, Enum.Material.Metal)
	disco("Brasas", 3.92, 0.14, 1.85, Color3.fromRGB(255, 110, 30), Enum.Material.Neon)
	for k = 0, 4 do -- lenha queimando no meio das brasas
		local giro = CFrame.Angles(0, k / 5 * math.pi * 2 + 0.3, 0)
		enfeite({ Name = "Lenha", Size = Vector3.new(0.18, 0.18, 1.1), CFrame = em(4.05) * giro * CFrame.Angles(math.rad(18), 0, 0), Color = Color3.fromRGB(50, 30, 20), Material = Enum.Material.Wood }, m)
	end
	-- O fogo sobe pelo "para cima" da peça onde ele fica. A bacia é um cilindro deitado e virado
	-- (VERTICAL), então o fogo ia de lado: ele fica numa peça invisível sem giro, em cima das brasas.
	local chama = parte({ Name = "Chama", Size = Vector3.new(1.6, 0.2, 1.6), CFrame = em(4.1), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false }, m)
	local fogo = Instance.new("Fire")
	fogo.Size = 4.5
	fogo.Heat = 11
	fogo.Color = Color3.fromRGB(255, 150, 40)
	fogo.SecondaryColor = Color3.fromRGB(255, 60, 10)
	fogo.Parent = chama
	local faiscas = Instance.new("ParticleEmitter")
	faiscas.Name = "Faiscas"
	faiscas.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	faiscas.Color = ColorSequence.new(Color3.fromRGB(255, 200, 90), Color3.fromRGB(255, 80, 20))
	faiscas.LightEmission = 1
	faiscas.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0) })
	faiscas.Transparency = NumberSequence.new(0.1, 1)
	faiscas.Lifetime = NumberRange.new(0.8, 1.6)
	faiscas.Rate = 6
	faiscas.Speed = NumberRange.new(3, 6)
	faiscas.SpreadAngle = Vector2.new(20, 20)
	faiscas.Acceleration = Vector3.new(0, 1.5, 0)
	faiscas.Drag = 1
	faiscas.Parent = chama
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(255, 170, 90)
	luz.Range = 22
	luz.Brightness = brilho or 1.6
	luz.Shadows = false -- são muitas tochas: a sombra fica por conta do sol
	luz.Parent = chama
end

Templo.tocha = tocha -- o coliseu (src/server/Coliseu.luau) usa a mesma tocha

-- Ânfora de bronze num pedestal de mármore (decoração).
local function anfora(pai: Instance, posicao: Vector3)
	parte({ Name = "Pedestal", Size = Vector3.new(2.2, 3, 2.2), CFrame = CFrame.new(posicao + Vector3.new(0, 1.5, 0)), Color = CORES.coluna, Material = Enum.Material.Marble }, pai)
	parte({ Name = "AnforaCorpo", Shape = Enum.PartType.Ball, Size = Vector3.new(1.6, 1.6, 1.6), CFrame = CFrame.new(posicao + Vector3.new(0, 3.9, 0)), Color = Color3.fromRGB(170, 80, 40), Material = Enum.Material.Slate }, pai)
	parte({ Name = "AnforaGargalo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 0.6, 0.6), CFrame = CFrame.new(posicao + Vector3.new(0, 4.9, 0)) * VERTICAL, Color = Color3.fromRGB(170, 80, 40), Material = Enum.Material.Slate }, pai)
	parte({ Name = "AnforaBoca", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 0.9, 0.9), CFrame = CFrame.new(posicao + Vector3.new(0, 5.35, 0)) * VERTICAL, Color = CORES.anilha, Material = Enum.Material.Slate }, pai)
	parte({ Name = "AnforaFaixa", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.25, 1.62, 1.62), CFrame = CFrame.new(posicao + Vector3.new(0, 3.9, 0)) * VERTICAL, Color = CORES.anilha, Material = Enum.Material.Slate }, pai)
end

-- ÁRVORES do lado de fora ("altura" em studs). Copas ovais: bola esticada por SpecialMesh (poucas peças)
local TRONCO = Color3.fromRGB(104, 80, 56)
local function folhagem(pai: Instance, pos: Vector3, tamanho: Vector3, cor: Color3)
	local p = enfeite({ Name = "Copa", Size = tamanho, CFrame = CFrame.new(pos), Color = cor, Material = MT.Grass }, pai)
	local forma = Instance.new("SpecialMesh")
	forma.MeshType = Enum.MeshType.Sphere
	forma.Parent = p
end
local function galho(pai: Instance, de: Vector3, ate: Vector3, grossura: number, solido: boolean?)
	local cf = CFrame.lookAt((de + ate) / 2, ate) * CFrame.Angles(0, math.pi / 2, 0);
	(if solido then parte else enfeite)({ Name = "Tronco", Shape = Enum.PartType.Cylinder, Size = Vector3.new((ate - de).Magnitude, grossura, grossura), CFrame = cf, Color = TRONCO, Material = MT.Wood }, pai)
end

local function cipreste(pai: Instance, pos: Vector3, altura: number)
	-- a malha realista (Flora); sem ela, a de peças embaixo
	if Flora.por(pai, "Cipreste", pos, altura, { giro = (pos.X * 3 + pos.Z) % 6.28, tronco = altura * 0.06 }) then
		return
	end
	local m = modelo(pai, "Cipreste")
	galho(m, pos - Vector3.new(0, 1, 0), pos + Vector3.new(0, altura * 0.2, 0), altura * 0.045, true)
	folhagem(m, pos + Vector3.new(0, altura * 0.56, 0), Vector3.new(altura * 0.2, altura * 0.88, altura * 0.2), Color3.fromRGB(52, 88, 48))
	folhagem(m, pos + Vector3.new(0, altura * 0.38, 0), Vector3.new(altura * 0.25, altura * 0.58, altura * 0.25), Color3.fromRGB(64, 102, 54))
end
Templo.cipreste = cipreste -- (o largo do Coliseu usa os mesmos)

-- OLIVEIRA velha: pé largo, tronco torto em três gomos que mudam de lado, três galhos abrindo e copas soltas
-- verde-acinzentadas (a cor da folha da oliveira). "simples": a de longe, nas colinas (menos peças).
local OLIVA = { Color3.fromRGB(118, 134, 88), Color3.fromRGB(134, 148, 100), Color3.fromRGB(104, 122, 80), Color3.fromRGB(126, 140, 92) }
local function oliveira(pai: Instance, pos: Vector3, altura: number, giro: number, simples: boolean?)
	if Flora.por(pai, "Oliveira", pos, altura, { giro = giro, tronco = altura * 0.09 }) then
		return
	end
	local m = modelo(pai, "Oliveira")
	local h = altura
	local rng = Random.new(math.floor(pos.X * 7 + pos.Z * 13))
	if simples then
		local no = pos + Vector3.new(math.cos(giro + 1) * h * 0.05, h * 0.34, math.sin(giro + 1) * h * 0.05)
		galho(m, pos - Vector3.new(0, 1, 0), no, h * 0.12, true)
		folhagem(m, no + Vector3.new(0, h * 0.3, 0), Vector3.new(0.8, 0.44, 0.76) * h, OLIVA[1])
		return
	end
	galho(m, pos - Vector3.new(0, 1, 0), pos + Vector3.new(0, h * 0.05, 0), h * 0.2, true) -- o pé
	local p = pos
	for k = 1, 3 do
		local a = giro + k * 2.3 + rng:NextNumber(-0.5, 0.5)
		local q = p + Vector3.new(math.cos(a) * h * 0.075, h * 0.13, math.sin(a) * h * 0.075)
		galho(m, p, q, h * (0.15 - k * 0.025), k == 1)
		p = q
	end
	for k = 0, 2 do
		local a = giro + k * 2.09 + rng:NextNumber(-0.35, 0.35)
		local abre = h * rng:NextNumber(0.22, 0.3)
		local ponta = p + Vector3.new(math.cos(a) * abre, h * rng:NextNumber(0.14, 0.24), math.sin(a) * abre)
		galho(m, p, ponta, h * 0.05)
		folhagem(m, ponta + Vector3.new(0, h * 0.05, 0), Vector3.new(0.46, 0.28, 0.44) * h * rng:NextNumber(0.9, 1.15), OLIVA[k + 1])
	end
	folhagem(m, p + Vector3.new(0, h * 0.3, 0), Vector3.new(0.52, 0.3, 0.5) * h, OLIVA[4])
end
Templo.oliveira = oliveira

-- ÁRVORE ORNAMENTAL (árvore-de-judas): tronco fino e copa toda florida, rosa ou lilás. Para jardins.
local FLORIDA = {
	rosa = { Color3.fromRGB(222, 128, 170), Color3.fromRGB(236, 158, 192), Color3.fromRGB(204, 110, 158) },
	lilas = { Color3.fromRGB(176, 136, 206), Color3.fromRGB(196, 162, 222), Color3.fromRGB(158, 120, 194) },
}
function Templo.florida(pai: Instance, pos: Vector3, altura: number, giro: number, tom: string)
	if Flora.por(pai, "Florida", pos, altura, { giro = giro, tronco = altura * 0.07 }) then
		return
	end
	local m = modelo(pai, "ArvoreFlorida")
	local h = altura
	local cores = FLORIDA[tom] or FLORIDA.rosa
	local no = pos + Vector3.new(math.cos(giro) * h * 0.06, h * 0.38, math.sin(giro) * h * 0.06)
	galho(m, pos - Vector3.new(0, 1, 0), no, h * 0.075, true)
	for k = 0, 2 do
		local a = giro + k * 2.09 + 0.5
		local ponta = no + Vector3.new(math.cos(a) * h * 0.24, h * 0.22, math.sin(a) * h * 0.24)
		galho(m, no, ponta, h * 0.035)
		folhagem(m, ponta + Vector3.new(0, h * 0.06, 0), Vector3.new(0.42, 0.3, 0.4) * h, cores[k + 1])
	end
	folhagem(m, no + Vector3.new(0, h * 0.38, 0), Vector3.new(0.46, 0.32, 0.46) * h, cores[2])
end

-- PALMEIRA pequena (a palmeira de Creta): tronco em gomos que se inclina, sete folhas caídas e o miolo
function Templo.palmeira(pai: Instance, pos: Vector3, altura: number, giro: number)
	if Flora.por(pai, "Palmeira", pos, altura, { giro = giro, tronco = altura * 0.05 }) then
		return
	end
	local m = modelo(pai, "Palmeira")
	local h = altura
	local inclina = Vector3.new(math.cos(giro), 0, math.sin(giro))
	local p = pos - Vector3.new(0, 1, 0)
	for k = 1, 4 do
		local q = pos + Vector3.new(0, h * 0.21 * k, 0) + inclina * h * 0.018 * k * k
		local g = enfeite({ Name = "Tronco", Shape = Enum.PartType.Cylinder, Size = Vector3.new((q - p).Magnitude + 0.3, h * (0.085 - k * 0.008), h * (0.085 - k * 0.008)),
			CFrame = CFrame.lookAt((p + q) / 2, q) * CFrame.Angles(0, math.pi / 2, 0), Color = if k % 2 == 0 then Color3.fromRGB(132, 104, 72) else Color3.fromRGB(116, 90, 62), Material = MT.Wood }, m)
		if k == 1 then
			g.CanCollide = true
		end
		p = q
	end
	-- folhas em dois gomos: o primeiro sobe para fora, o segundo cai (o arco da folha da palmeira)
	for k = 0, 7 do
		local a = giro + k / 8 * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local meio = p + dir * h * 0.2 + Vector3.new(0, h * (0.07 - (k % 2) * 0.04), 0)
		local ponta = meio + dir * h * 0.22 - Vector3.new(0, h * (0.16 + (k % 2) * 0.05), 0)
		local cor = if k % 2 == 0 then Color3.fromRGB(78, 120, 58) else Color3.fromRGB(96, 138, 66)
		for g, seg in { { p, meio, 0.11 }, { meio, ponta, 0.075 } } do
			local de, ate = seg[1] :: Vector3, seg[2] :: Vector3
			enfeite({ Name = "Folha", Size = Vector3.new(h * (seg[3] :: number), 0.16, (ate - de).Magnitude + (if g == 1 then 0.4 else 0)), CFrame = CFrame.lookAt((de + ate) / 2, ate), Color = cor, Material = MT.Grass, CastShadow = g == 1 }, m)
		end
	end
	folhagem(m, p + Vector3.new(0, h * 0.03, 0), Vector3.new(0.16, 0.12, 0.16) * h, Color3.fromRGB(70, 104, 50))
end

-- pinheiro manso: tronco alto e copa em guarda-chuva
local function pinheiro(pai: Instance, pos: Vector3, altura: number, giro: number)
	-- (a malha de pinheiro do Creator Store perdia as folhas de longe: virava poste. No lugar, uma oliveira grande,
	-- de copa larga como a do pinheiro manso)
	if Flora.por(pai, "Oliveira", pos, altura * 0.9, { giro = giro, tronco = altura * 0.07 }) then
		return
	end
	local m = modelo(pai, "Pinheiro")
	local h = altura
	local topo = pos + Vector3.new(math.cos(giro) * h * 0.08, h * 0.76, math.sin(giro) * h * 0.08)
	galho(m, pos - Vector3.new(0, 1, 0), topo, h * 0.055, true)
	folhagem(m, topo + Vector3.new(0, h * 0.06, 0), Vector3.new(0.72, 0.24, 0.72) * h, Color3.fromRGB(70, 112, 58))
	folhagem(m, topo + Vector3.new(-math.cos(giro) * h * 0.08, h * 0.15, h * 0.05), Vector3.new(0.48, 0.2, 0.48) * h, Color3.fromRGB(86, 130, 66))
end

-- PORTA PRINCIPAL (fechada: por enquanto ninguém sai para a área de fora). Duas folhas de madeira escura em
-- almofadas entalhadas (rosetas, losangos), cravos e dobradiças de bronze, argolas; em volta, portal de mármore
-- com pilastras caneladas, lintel com friso grego, cornija com dentículos e uma luneta em leque por cima.
-- Feita nas duas faces (dentro e fora). "face": no plano da folha, no chão, no meio; -Z do cf aponta para quem olha.
local MADEIRA_PORTA = Color3.fromRGB(104, 62, 34)
local MADEIRA_ALMOFADA = Color3.fromRGB(84, 48, 26)
local BRONZE_PORTA = Color3.fromRGB(168, 118, 56)

local function facePorta(mapa: Model, face: CFrame, altura: number)
	local m = Instance.new("Model")
	m.Name = "PortaDetalhes"
	m.Parent = mapa
	local W_, M = Enum.Material.Wood, Enum.Material
	local function bloco(nome: string, tam: Vector3, x: number, y: number, z: number, cor: Color3, mat: Enum.Material, giro: number?): Part
		return enfeite({ Name = nome, Size = tam, CFrame = face * CFrame.new(x, y, z) * CFrame.Angles(0, 0, giro or 0), Color = cor, Material = mat }, m)
	end
	local function botao(nome: string, d: number, x: number, y: number, z: number, cor: Color3)
		local b = enfeite({ Name = nome, Shape = Enum.PartType.Ball, Size = Vector3.one * d, CFrame = face * CFrame.new(x, y, z), Color = cor, Material = M.Metal }, m)
		return b
	end
	local function disco(nome: string, d: number, esp: number, x: number, y: number, z: number, cor: Color3, mat: Enum.Material)
		return enfeite({ Name = nome, Shape = Enum.PartType.Cylinder, Size = Vector3.new(esp, d, d), CFrame = face * CFrame.new(x, y, z) * CFrame.Angles(0, math.pi / 2, 0), Color = cor, Material = mat }, m)
	end
	-- arco de pedacinhos (centro cx, cy; raio r; de a0 até a1 radianos, 0 = direita)
	local function arco(nome: string, cx: number, cy: number, r: number, a0: number, a1: number, n: number, larg: number, esp: number, z: number, cor: Color3, mat: Enum.Material)
		local passo = (a1 - a0) / n
		for k = 0, n - 1 do
			local a = a0 + (k + 0.5) * passo
			local comp = 2 * r * math.sin(math.abs(passo) / 2) + larg * 0.5
			-- (vizinhos se sobrepõem: um sim, um não um pouco à frente, senão tremem)
			bloco(nome, Vector3.new(comp, larg, esp), cx + r * math.cos(a), cy + r * math.sin(a), z - (k % 2) * 0.012, cor, mat, a + math.pi / 2)
		end
	end

	-- folhas: molduras (montantes e travessas em relevo), almofadas rebaixadas e os enfeites de cada fileira
	local travessas = { { 0, 1.3 }, { 6.3, 7.0 }, { 11.5, 12.2 }, { altura - 1.0, altura } }
	local fileiras = { { 1.3, 6.3 }, { 7.0, 11.5 }, { 12.2, altura - 1.0 } }
	local colunas = { { 1.0, 4.15 }, { 4.85, 8.0 } }
	for _, s in { -1, 1 } do
		bloco("Montante", Vector3.new(1.0, altura, 0.3), s * 0.5, altura / 2, -0.1, MADEIRA_PORTA, W_)
		bloco("Montante", Vector3.new(1.0, altura, 0.3), s * 8.5, altura / 2, -0.1, MADEIRA_PORTA, W_)
		bloco("Montante", Vector3.new(0.7, altura, 0.3), s * 4.5, altura / 2, -0.1, MADEIRA_PORTA, W_)
		for _, t in travessas do
			bloco("Travessa", Vector3.new(9, t[2] - t[1], 0.3), s * 4.5, (t[1] + t[2]) / 2, -0.115, MADEIRA_PORTA, W_) -- (à frente dos montantes)
			-- cravos de bronze no meio de cada travessa (do lado de fora fica a dobradiça)
			for k = 0, 4 do
				botao("Cravo", 0.26, s * (0.5 + k), (t[1] + t[2]) / 2, -0.27, BRONZE_PORTA)
			end
		end
		for f, fil in fileiras do
			local y0, y1 = fil[1], fil[2]
			local yc, h = (y0 + y1) / 2, y1 - y0
			for _, col in colunas do
				local x0, x1 = s * col[1], s * col[2]
				local xc, w = (x0 + x1) / 2, math.abs(x1 - x0)
				bloco("Almofada", Vector3.new(w, h, 0.1), xc, yc, -0.02, MADEIRA_ALMOFADA, W_)
				-- moldura chanfrada por dentro da abertura, com um friso de bronze
				for _, lado in { -1, 1 } do
					bloco("Moldura", Vector3.new(w, 0.22, 0.2), xc, yc + lado * (h / 2 - 0.11), -0.08, MADEIRA_PORTA, W_)
					bloco("Moldura", Vector3.new(0.22, h, 0.2), xc + lado * (w / 2 - 0.11), yc, -0.095, MADEIRA_PORTA, W_)
					bloco("Friso", Vector3.new(w - 0.44, 0.08, 0.06), xc, yc + lado * (h / 2 - 0.25), -0.13, BRONZE_PORTA, M.Metal)
					bloco("Friso", Vector3.new(0.08, h - 0.44, 0.06), xc + lado * (w / 2 - 0.25), yc, -0.145, BRONZE_PORTA, M.Metal)
				end
				if f == 3 then
					-- de cima: arco entalhado (como as janelas da referência) e uma roseta de oito pétalas no meio
					local r = w / 2 - 0.45
					local cy = y1 - 0.45 - r
					arco("Entalhe", xc, cy, r, 0, math.pi, 10, 0.16, 0.12, -0.09, MADEIRA_PORTA, W_)
					bloco("Entalhe", Vector3.new(0.16, cy - y0 - 0.45, 0.12), xc - r, (cy + y0 + 0.45) / 2, -0.09, MADEIRA_PORTA, W_)
					bloco("Entalhe", Vector3.new(0.16, cy - y0 - 0.45, 0.12), xc + r, (cy + y0 + 0.45) / 2, -0.09, MADEIRA_PORTA, W_)
					local ry = cy - 0.3
					for k = 0, 7 do
						local a = k * math.pi / 4
						bloco("Petala", Vector3.new(0.62, 0.26, 0.1), xc + 0.42 * math.cos(a), ry + 0.42 * math.sin(a), -0.1 - (k % 2) * 0.012, BRONZE_PORTA, M.Metal, a)
					end
					disco("Roseta", 0.5, 0.16, xc, ry, -0.12, CORES.ouro, M.Metal)
					arco("Roseta", xc, ry, 0.88, 0, 2 * math.pi, 16, 0.08, 0.08, -0.1, BRONZE_PORTA, M.Metal)
				elseif f == 2 then
					-- do meio: losango em relevo com um botão de bronze
					local lado = math.min(w, h) * 0.5
					bloco("Losango", Vector3.new(lado, lado, 0.14), xc, yc, -0.09, MADEIRA_PORTA, W_, math.pi / 4)
					bloco("Losango", Vector3.new(lado * 0.6, lado * 0.6, 0.16), xc, yc, -0.11, MADEIRA_ALMOFADA, W_, math.pi / 4)
					botao("Botao", 0.42, xc, yc, -0.16, BRONZE_PORTA)
				else
					-- de baixo: almofada em relevo com cravos nos cantos
					bloco("Relevo", Vector3.new(w - 1.1, h - 1.1, 0.12), xc, yc, -0.08, MADEIRA_PORTA, W_)
					for _, cx in { -1, 1 } do
						for _, cy in { -1, 1 } do
							botao("Cravo", 0.24, xc + cx * (w / 2 - 0.75), yc + cy * (h / 2 - 0.75), -0.16, BRONZE_PORTA)
						end
					end
				end
			end
		end
		-- dobradiças: tiras de bronze saindo da borda de fora, com a ponta em losango e cravos
		for _, t in travessas do
			local y = (t[1] + t[2]) / 2
			bloco("Dobradica", Vector3.new(3.2, 0.36, 0.08), s * 7.3, y, -0.28, BRONZE_PORTA, M.Metal)
			bloco("Dobradica", Vector3.new(0.6, 0.6, 0.08), s * 5.7, y, -0.295, BRONZE_PORTA, M.Metal, math.pi / 4)
			disco("Pino", 0.5, 0.5, s * 8.95, y, -0.2, BRONZE_PORTA, M.Metal)
			for k = 0, 2 do
				botao("Cravo", 0.2, s * (6.4 + k * 0.9), y, -0.32, CORES.ouro)
			end
		end
		-- argola: espelho redondo, o botão e o aro pendurado
		local ax, ay = s * 1.9, 8.6
		disco("Espelho", 1.2, 0.1, ax, ay, -0.3, BRONZE_PORTA, M.Metal)
		arco("Espelho", ax, ay, 0.6, 0, 2 * math.pi, 16, 0.1, 0.1, -0.34, CORES.ouro, M.Metal)
		botao("Botao", 0.4, ax, ay, -0.38, CORES.ouro)
		arco("Argola", ax, ay - 0.55, 0.5, 0, 2 * math.pi, 14, 0.12, 0.12, -0.44, CORES.cromado, M.Metal)
	end
	-- mata-junta dourada no encontro das folhas
	bloco("MataJunta", Vector3.new(0.3, altura - 0.2, 0.12), 0, altura / 2, -0.3, CORES.ouro, M.Metal)

	-- portal de mármore (no plano da parede, 0,4 à frente da folha)
	local zp = -0.4
	for _, s in { -1, 1 } do
		bloco("Pilastra", Vector3.new(1.4, altura + 0.5, 0.5), s * 9.7, (altura + 0.5) / 2, zp - 0.25, CORES.coluna, M.Marble)
		for k = -1, 1 do
			bloco("Canelura", Vector3.new(0.18, altura - 2.2, 0.06), s * 9.7 + k * 0.38, altura / 2, zp - 0.5, CORES.sulco, M.Marble)
		end
		bloco("BasePilastra", Vector3.new(1.8, 0.9, 0.7), s * 9.7, 0.45, zp - 0.35, CORES.coluna, M.Marble)
		bloco("Capitel", Vector3.new(1.8, 0.5, 0.7), s * 9.7, altura - 0.05, zp - 0.35, CORES.coluna, M.Marble)
		bloco("Capitel", Vector3.new(1.85, 0.12, 0.74), s * 9.7, altura - 0.38, zp - 0.35, CORES.ouro, M.Metal)
	end
	local yl = altura + 0.5 -- base do lintel
	bloco("Lintel", Vector3.new(21.4, 1.5, 0.7), 0, yl + 0.75, zp - 0.35, CORES.coluna, M.Marble)
	-- friso grego (meandro) dourado na frente do lintel
	local unidade, n = 1.0, 19
	for k = 0, n - 1 do
		local x = -n / 2 * unidade + (k + 0.5) * unidade
		local yb, yt = yl + 0.35, yl + 1.15
		-- (os traços em pé ficam um pouco à frente dos deitados: onde se cruzam, não tremem)
		bloco("Meandro", Vector3.new(unidade, 0.13, 0.06), x, yb, zp - 0.72, CORES.ouro, M.Metal)
		bloco("Meandro", Vector3.new(0.13, yt - yb, 0.06), x - unidade / 2 + 0.065, (yb + yt) / 2, zp - 0.735, CORES.ouro, M.Metal)
		bloco("Meandro", Vector3.new(unidade * 0.7, 0.13, 0.06), x - unidade * 0.15 + 0.065, yt, zp - 0.72, CORES.ouro, M.Metal)
		bloco("Meandro", Vector3.new(0.13, (yt - yb) * 0.6, 0.06), x + unidade * 0.2, yt - (yt - yb) * 0.3, zp - 0.735, CORES.ouro, M.Metal)
		bloco("Meandro", Vector3.new(unidade * 0.35, 0.13, 0.06), x + unidade * 0.025, yt - (yt - yb) * 0.6, zp - 0.72, CORES.ouro, M.Metal)
	end
	-- cornija com dentículos
	local yc = yl + 1.5
	for k = 0, 27 do
		bloco("Denticulo", Vector3.new(0.4, 0.3, 0.3), -10.8 + k * 0.8, yc + 0.15, zp - 0.85, CORES.coluna, M.Marble)
	end
	bloco("Cornija", Vector3.new(22.6, 0.55, 1.2), 0, yc + 0.55, zp - 0.6, CORES.coluna, M.Marble)
	bloco("Cornija", Vector3.new(22.7, 0.1, 1.24), 0, yc + 0.32, zp - 0.6, CORES.ouro, M.Metal)
	-- luneta em leque: madeira escura em meio-círculo, raios dourados, sol no meio e o arco de mármore
	local cx, cy, r = 0, yc + 0.82, math.min(4.3, ALTURA - (yc + 0.82) - 0.9)
	local fatias = 12
	for k = 0, fatias - 1 do
		local a = (k + 0.5) / fatias * math.pi
		bloco("Luneta", Vector3.new(2 * r * math.tan(math.pi / fatias / 2) + 0.05, r, 0.1), cx + r / 2 * math.cos(a), cy + r / 2 * math.sin(a), zp - 0.13, MADEIRA_ALMOFADA, M.SmoothPlastic, a - math.pi / 2) -- (todas se cruzam: cor lisa, no mesmo plano a emenda não aparece)
	end
	for k = 1, fatias - 1 do
		local a = k / fatias * math.pi
		bloco("Raio", Vector3.new(0.14, r - 0.9, 0.1), cx + (r + 0.9) / 2 * math.cos(a), cy + (r + 0.9) / 2 * math.sin(a), zp - 0.19, CORES.ouro, M.Metal, a - math.pi / 2)
	end
	arco("Sol", cx, cy, 0.85, 0, math.pi, 8, 0.22, 0.12, zp - 0.22, CORES.ouro, M.Metal)
	arco("Sol", cx, cy, (r + 0.85) / 2 + 0.3, 0, math.pi, 14, 0.1, 0.08, zp - 0.23, CORES.ouro, M.Metal)
	arco("Arquivolta", cx, cy, r + 0.3, 0, math.pi, 18, 0.6, 0.5, zp - 0.3, CORES.coluna, M.Marble)
	arco("Arquivolta", cx, cy, r, 0, math.pi, 18, 0.1, 0.1, zp - 0.53, CORES.ouro, M.Metal) -- (à frente do mármore)
end

-- Viga lisa com friso de ouro e cornija, em cima de uma fileira de colunas. De (x1,z1) a (x2,z2), base em y
local function viga(pai: Instance, x1: number, z1: number, x2: number, z2: number, y: number, alto: number, grossura: number, friso: Color3?)
	local emX = math.abs(x2 - x1) > math.abs(z2 - z1)
	local g = grossura / 2
	local function camada(nome: string, y1: number, y2: number, sobra: number, cor: Color3, material: Enum.Material?)
		if emX then
			bloco(pai, nome, x1 - sobra, x2 + sobra, y1, y2, z1 - g - sobra, z1 + g + sobra, cor, material)
		else
			bloco(pai, nome, x1 - g - sobra, x1 + g + sobra, y1, y2, z1 - sobra, z2 + sobra, cor, material)
		end
	end
	camada("Arquitrave", y, y + alto * 0.42, 0, MARMORE)
	camada("FaixaDourada", y + alto * 0.42, y + alto * 0.48, 0.2, CORES.ouro, MT.Metal)
	camada("Friso", y + alto * 0.48, y + alto * 0.84, -0.15, friso or AZUL)
	camada("Cornija", y + alto * 0.84, y + alto - 0.03, 0.6, MARMORE)
end

-- PAREDE reta, com portas e janelas. "emX": corre no X (com z = fixo); senão corre no Z (com x = fixo).
-- portas: { de, até, altura }; janela: { base, topo } de um vão aberto entre pilares de PASSO em PASSO.
type Porta = { de: number, ate: number, alto: number }
local function muro(pai: Instance, emX: boolean, fixo: number, de: number, ate: number, y1: number, y2: number, portas: { Porta }, janela: { number }?)
	local function pedaco(nome: string, a1: number, a2: number, b1: number, b2: number, meia: number, cor: Color3, material: Enum.Material?)
		if a2 - a1 < 0.05 or b2 - b1 < 0.05 then
			return
		end
		if emX then
			bloco(pai, nome, a1, a2, b1, b2, fixo - meia, fixo + meia, cor, material)
		else
			bloco(pai, nome, fixo - meia, fixo + meia, b1, b2, a1, a2, cor, material)
		end
	end
	local function trecho(a1: number, a2: number)
		if not janela then
			pedaco("Parede", a1, a2, y1, y2, 1, OCRE)
		else
			pedaco("Parede", a1, a2, y1, janela[1], 1, OCRE)
			pedaco("Parede", a1, a2, janela[2], y2, 1, OCRE)
			pedaco("Peitoril", a1 - 0.3, a2 + 0.3, janela[1], janela[1] + 0.5, 1.35, CORES.ouro, MT.Metal)
			for k = math.ceil(a1 / PASSO), math.floor(a2 / PASSO) do
				local a = k * PASSO
				pedaco("Pilar", math.max(a - 1.6, a1), math.min(a + 1.6, a2), janela[1] + 0.5, janela[2], 1, MARMORE)
			end
			for _, a in { a1, a2 } do -- ponta que não cai num pilar
				if math.abs(a / PASSO - math.round(a / PASSO)) > 0.12 then
					local s = if a == a1 then 1 else -1
					pedaco("Pilar", math.min(a, a + s * 1.2), math.max(a, a + s * 1.2), janela[1] + 0.5, janela[2], 1, MARMORE)
				end
			end
		end
		if y1 == 0 then
			-- (as pontas passam um pouco da parede: nenhuma face fica no mesmo plano de outra)
			pedaco("Rodape", a1 - 0.2, a2 + 0.2, 0, 1.4, 1.2, PEDRA)
			pedaco("BarraPintada", a1 - 0.1, a2 + 0.1, 1.4, 4.6, 1.08, SANGUE)
			pedaco("FiletePintado", a1 - 0.15, a2 + 0.15, 4.6, 4.95, 1.14, CORES.ouro)
		end
	end
	local a = de
	for _, p in portas do
		trecho(a, p.de - 0.4) -- (termina dentro do batente)
		pedaco("SobrePorta", p.de - 0.4, p.ate + 0.4, p.alto, y2, 1, OCRE)
		-- moldura de mármore com filete de ouro
		pedaco("Batente", p.de - 1.4, p.de, 0, p.alto, 1.5, MARMORE)
		pedaco("Batente", p.ate, p.ate + 1.4, 0, p.alto, 1.5, MARMORE)
		pedaco("Verga", p.de - 2, p.ate + 2, p.alto, p.alto + 1.6, 1.6, MARMORE)
		pedaco("FrisoVerga", p.de - 2.1, p.ate + 2.1, p.alto + 1.6, p.alto + 1.9, 1.75, CORES.ouro, MT.Metal)
		a = p.ate + 0.4
	end
	trecho(a, ate)
end

-- Balaustrada, com uma parede invisível (ninguém cai). de/até no chão, retas no X ou no Z
local function grade(pai: Instance, de: Vector3, ate: Vector3)
	local m = modelo(pai, "Balaustrada")
	local comp = (ate - de).Magnitude
	local cf = CFrame.lookAt((de + ate) / 2, ate)
	enfeite({ Name = "Base", Size = Vector3.new(1.1, 0.5, comp), CFrame = cf * CFrame.new(0, 0.25, 0), Color = CREME, Material = LISO }, m)
	enfeite({ Name = "Corrimao", Size = Vector3.new(1.3, 0.5, comp), CFrame = cf * CFrame.new(0, 3.25, 0), Color = MARMORE, Material = LISO }, m)
	local n = math.max(math.floor(comp / 4), 1)
	for i = 0, n - 1 do
		tambor(m, "Balaustre", (cf * CFrame.new(0, 1.75, -comp / 2 + (i + 0.5) * comp / n)).Position, 2.5, 0.85, MARMORE)
	end
	parte({ Name = "Guarda", Size = Vector3.new(1.1, 14, comp), CFrame = cf * CFrame.new(0, 7, 0), Transparency = 1, CanQuery = false }, m)
end

-- Telhado de duas águas ao longo do Z: meia largura "meia", beiral em y, cume em y + sobe. Por dentro, forro claro
-- com vigas de ouro; "aberto" deixa a claraboia no meio (uma faixa de cada lado do cume)
local function duasAguas(pai: Instance, z1: number, z2: number, meia: number, y: number, sobe: number, aberto: number?)
	local corte = aberto or 0
	for _, lado in LADOS do
		local function agua(nome: string, xa: number, xb: number, dy: number, grossura: number, za: number, zb: number, cor: Color3, material: Enum.Material?)
			local pa = Vector3.new(lado * xa, CHAO + y + sobe * (1 - xa / meia) + dy, (za + zb) / 2)
			local pb = Vector3.new(lado * xb, CHAO + y + sobe * (1 - xb / meia) + dy, (za + zb) / 2)
			local dir = (pb - pa).Unit
			local cima = Vector3.zAxis:Cross(dir)
			if cima.Y < 0 then
				cima = -cima
			end
			parte({ Name = nome, Size = Vector3.new((pb - pa).Magnitude, grossura, zb - za), CFrame = CFrame.fromMatrix((pa + pb) / 2, dir, cima), Color = cor, Material = material or LISO }, pai)
		end
		agua("Telhado", corte, meia, 1.3, 1, z1, z2, TELHA)
		agua("Forro", corte, meia - 3.4, 0.4, 0.8, z1 + 0.5, z2 - 0.5, ANIL)
		for z = math.ceil((z1 + 2) / PASSO) * PASSO, z2 - 2, PASSO do
			agua("Caibro", corte, meia - 3, -0.4, 0.9, z - 0.7, z + 0.7, CORES.ouro, MT.Metal)
		end
		if corte > 0 then
			agua("BordaClaraboia", corte - 0.6, corte + 0.6, 0.9, 2.6, z1, z2, CORES.ouro, MT.Metal)
		end
	end
end

-- Frontão: triângulo de mármore com a cornija de ouro por cima e a borda do telhado
local function frontao(pai: Instance, z: number, meia: number, y: number, sobe: number, grossura: number, cor: Color3)
	for _, lado in LADOS do
		Pecas.cunha({ Name = "Frontao", Size = Vector3.new(grossura, sobe, meia), CFrame = CFrame.new(lado * meia / 2, CHAO + y + sobe / 2, z) * CFrame.Angles(0, -lado * math.pi / 2, 0), Color = cor, Material = LISO }, pai)
	end
end

local function bordaFrontao(pai: Instance, z: number, meia: number, y: number, sobe: number)
	for _, lado in LADOS do
		local de, ate = Vector3.new(lado * (meia + 1), CHAO + y - sobe / meia + 0.9, z), Vector3.new(0, CHAO + y + sobe + 0.9, z)
		for _, c in { { 2.2, 3, MARMORE, LISO }, { 0.5, 3.4, CORES.ouro, MT.Metal } } do
			parte({ Name = "BordaFrontao", Size = Vector3.new(c[2] :: number, c[1] :: number, (ate - de).Magnitude), CFrame = CFrame.lookAt((de + ate) / 2, ate), Color = c[3] :: Color3, Material = c[4] :: Enum.Material }, pai)
		end
	end
end

---------------------------------------------------------------------------------------------------------------
-- O monte: terreno em dois níveis (o alto, do templo; o baixo, da esplanada e do Coliseu), fechado em volta por
-- colinas que descem para um vale; atrás do vale, as montanhas. De dentro do mapa nunca se vê o fim do mundo.
local TERRA = { x = 240, z1 = -192, z2 = 820, degrau = 176, fora = 220 }
local VALE = -50

local function suave(f: number): number
	f = math.clamp(f, 0, 1)
	return f * f * (3 - 2 * f)
end

-- altura do chão das colinas (fora do retângulo do mapa); a segunda resposta diz se ali é pedra
local function relevo(x: number, z: number): (number, boolean)
	local dx, dz = math.max(math.abs(x) - TERRA.x, 0), math.max(TERRA.z1 - z, z - TERRA.z2, 0)
	local d = math.sqrt(dx * dx + dz * dz)
	if x > 0 then -- o platô das competições também é chão plano: as colinas começam em volta dele
		local r = Complexo.REGIAO
		local cx, cz = math.max(r.x1 - x, x - r.x2 - 6, 0), math.max(r.z1 - 6 - z, z - r.z2 - 6, 0)
		d = math.min(d, math.sqrt(cx * cx + cz * cz))
	end
	local base = -16 * suave((z - (TERRA.degrau - 8)) / (8 + d * 0.8))
	local colina = suave(d / 105) * (40 + 34 * math.noise(x / 95, z / 95, 7.3)) + math.min(d / 25, 1) * 5 * math.noise(x / 28, z / 28, 2.1)
	local h = base + colina
	return h + (VALE - 14 - h) * suave((d - 125) / 90), colina > 50
end

local function monte(pai: Instance)
	local t = Workspace.Terrain
	t:Clear()
	t:SetMaterialColor(MT.LeafyGrass, Color3.fromRGB(142, 176, 78))
	t:SetMaterialColor(MT.Rock, Color3.fromRGB(150, 134, 116))
	local function chapa(z1: number, z2: number, topo: number, material: Enum.Material, fundo: number)
		t:FillBlock(CFrame.new(0, (topo + fundo) / 2, (z1 + z2) / 2), Vector3.new(TERRA.x * 2, topo - fundo, z2 - z1), material)
	end
	-- (a superfície do terreno fica uns 2 studs acima do topo pedido; LeafyGrass não tem o capim alto do Grass)
	chapa(TERRA.z1, TERRA.degrau - 8, -8, MT.Rock, -64)
	chapa(TERRA.degrau - 8, TERRA.z2, -24, MT.Rock, -64)
	chapa(TERRA.z1, TERRA.degrau - 8, -2, MT.LeafyGrass, -8)
	chapa(TERRA.degrau - 8, TERRA.z2, -18, MT.LeafyGrass, -24)
	task.wait()

	-- colinas: escritas voxel a voxel (4 studs), em pedaços, com uma folga ao servidor entre eles
	local Y1, NY = -68, 38
	local function pedaco(x1: number, x2: number, z1: number, z2: number)
		local materiais, cheios = {}, {}
		for i = 1, (x2 - x1) / 4 do
			local mx, cx = {}, {}
			for j = 1, NY do
				mx[j], cx[j] = {}, {}
			end
			for k = 1, (z2 - z1) / 4 do
				local h, pedra = relevo(x1 + i * 4 - 2, z1 + k * 4 - 2)
				h -= 2
				for j = 1, NY do
					local cheio = math.clamp((h - (Y1 + (j - 1) * 4)) / 4, 0, 1)
					cx[j][k] = cheio
					mx[j][k] = if cheio == 0 then MT.Air elseif pedra then MT.Rock else MT.LeafyGrass
				end
			end
			materiais[i], cheios[i] = mx, cx
		end
		t:WriteVoxels(Region3.new(Vector3.new(x1, Y1, z1), Vector3.new(x2, Y1 + NY * 4, z2)), 4, materiais, cheios)
	end
	local function faixa(x1: number, x2: number, z1: number, z2: number)
		for x = x1, x2 - 1, 128 do
			for z = z1, z2 - 1, 128 do
				pedaco(x, math.min(x + 128, x2), z, math.min(z + 128, z2))
				task.wait()
			end
		end
	end
	local x, z1, z2, f = TERRA.x, TERRA.z1, TERRA.z2, TERRA.fora
	faixa(-x - f, x + f, z1 - f, z1)
	faixa(-x - f, x + f, z2, z2 + f)
	faixa(-x - f, -x, z1, z2)
	faixa(x, Complexo.REGIAO.x2 + 6 + f, z1, z2) -- (a leste vai mais longe: passa do platô)

	-- parede invisível na beirada de tudo
	local c = Complexo.REGIAO
	for _, info in {
		{ Vector3.new(2 * x, 120, 2), Vector3.new(0, 40, z1 + 4) },
		{ Vector3.new(2 * x, 120, 2), Vector3.new(0, 40, z2 - 4) },
		{ Vector3.new(2, 120, z2 - z1), Vector3.new(-(x - 4), 40, (z1 + z2) / 2) },
		-- a leste a parede contorna o platô das competições
		{ Vector3.new(2, 120, c.z1 - z1), Vector3.new(x - 4, 40, (z1 + c.z1) / 2) },
		{ Vector3.new(2, 120, z2 - c.z2), Vector3.new(x - 4, 40, (c.z2 + z2) / 2) },
		{ Vector3.new(2, 120, c.z2 - c.z1), Vector3.new(c.x2, 40, (c.z1 + c.z2) / 2) },
		{ Vector3.new(c.x2 - x + 4, 120, 2), Vector3.new((c.x2 + x - 4) / 2, 40, c.z1) },
		{ Vector3.new(c.x2 - x + 4, 120, 2), Vector3.new((c.x2 + x - 4) / 2, 40, c.z2) },
	} do
		parte({ Name = "Limite", Size = info[1], CFrame = CFrame.new(info[2]), Transparency = 1, CanQuery = false }, pai)
	end
end

-- Montanhas ao fundo: uma serra irregular em volta do vale, em triângulos (cada um são duas cunhas), com neve no
-- alto. Só enfeite, sem sombra.
local function montanhas(mapa: Instance)
	local m = modelo(mapa, "Montanhas")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- (sempre na tela, mesmo longe)
	local rng = Random.new(21)
	local meio = Vector3.new(0, VALE, (TERRA.z1 + TERRA.z2) / 2)
	for _, sx in LADOS do
		for _, sz in LADOS do
			enfeite({ Name = "Vale", Size = Vector3.new(2048, 4, 2048), CFrame = CFrame.new(meio + Vector3.new(sx * 1024, -2, sz * 1024)), Color = Color3.fromRGB(116, 148, 78), Material = LISO, CastShadow = false }, m)
		end
	end
	local function triangulo(a: Vector3, b: Vector3, c: Vector3, cor: Color3)
		-- o lado maior vira a base (b-c), e a altura divide o triângulo em duas cunhas
		local ab, ac, bc = b - a, c - a, c - b
		if ab.Magnitude > ac.Magnitude and ab.Magnitude > bc.Magnitude then
			a, c = c, a
		elseif ac.Magnitude > bc.Magnitude then
			a, b = b, a
		end
		ab, ac, bc = b - a, c - a, c - b
		local direita = ac:Cross(ab).Unit
		local cima = bc:Cross(direita).Unit
		local fundo = bc.Unit
		local alto = math.abs(ab:Dot(cima))
		local recuo = direita * (if direita.Y > 0 then -2 else 2) -- a face de cima passa pelos pontos (sem fresta na quina)
		for _, w in {
			{ Vector3.new(4, alto, math.abs(ab:Dot(fundo))), CFrame.fromMatrix((a + b) / 2 + recuo, direita, cima, fundo) },
			{ Vector3.new(4, alto, math.abs(ac:Dot(fundo))), CFrame.fromMatrix((a + c) / 2 + recuo, -direita, cima, -fundo) },
		} :: { any } do
			Pecas.cunha({ Name = "Montanha", Size = w[1], CFrame = w[2], Color = cor, Material = LISO, CastShadow = false, CanCollide = false, CanQuery = false, CanTouch = false }, m)
		end
	end
	-- 4 anéis de pontos, do pé até a crista; a crista alterna picos e selas
	local n = 40
	local aneis: { { Vector3 } } = { {}, {}, {}, {} }
	for i = 1, n do
		local a = i / n * math.pi * 2
		local pico = if i % 2 == 0 then rng:NextNumber(330, 480) else rng:NextNumber(190, 290)
		if math.cos(a) < -0.3 then
			pico *= 0.6 -- mais baixas a oeste, onde o sol está
		end
		for k, info in { { 700, 0 }, { 830, 0.3 }, { 960, 0.68 }, { 1060, 1 } } do
			local ang = a + rng:NextNumber(-0.035, 0.035)
			local r = info[1] + rng:NextNumber(-45, 45)
			aneis[k][i] = meio + Vector3.new(math.cos(ang) * r, info[2] * pico * (if k == 4 then 1 else rng:NextNumber(0.75, 1.2)) - (if k == 1 then 6 else 0), math.sin(ang) * (r + 240))
		end
	end
	local MATO, ROCHA, NEVE = Color3.fromRGB(98, 128, 80), Color3.fromRGB(122, 124, 140), Color3.fromRGB(242, 246, 252)
	for k = 1, 3 do
		for i = 1, n do
			local j = i % n + 1
			local p, q, r, s = aneis[k][i], aneis[k][j], aneis[k + 1][i], aneis[k + 1][j]
			for _, t in { { p, q, r }, { q, s, r } } do
				local y = (t[1].Y + t[2].Y + t[3].Y) / 3 - VALE
				local cor = if y > 215 then NEVE elseif y < 60 then MATO else MATO:Lerp(ROCHA, math.clamp((y - 50) / 70, 0.3, 1))
				triangulo(t[1], t[2], t[3], cor:Lerp(Color3.fromRGB(90, 96, 120), rng:NextNumber(0, 0.14)))
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------
-- piso com moldura: a pedra grande e uma faixa de outra cor por dentro da borda
local function piso(pai: Instance, x1: number, x2: number, z1: number, z2: number, topo: number, recuo: number?, cor: Color3?)
	bloco(pai, "Piso", x1, x2, topo - 5, topo, z1, z2, cor or CREME)
	if recuo then
		local a1, a2, b1, b2 = x1 + recuo, x2 - recuo, z1 + recuo, z2 - recuo
		for _, f in { { a1, a2, b1, b1 + 1.2 }, { a1, a2, b2 - 1.2, b2 }, { a1, a1 + 1.2, b1 + 1.2, b2 - 1.2 }, { a2 - 1.2, a2, b1 + 1.2, b2 - 1.2 } } do
			local p = bloco(pai, "FaixaPiso", f[1], f[2], topo, topo + 0.07, f[3], f[4], CORES.pisoBorda)
			p.CanCollide, p.CanQuery, p.CastShadow = false, false, false
		end
	end
end

-- juntas do piso (linhas finas de pedra), de "passo" em "passo"
local function juntas(pai: Instance, x1: number, x2: number, z1: number, z2: number, topo: number, passo: number)
	local function linha(a1: number, a2: number, b1: number, b2: number, h: number)
		local p = bloco(pai, "Junta", a1, a2, topo, topo + h, b1, b2, PEDRA)
		p.CanCollide, p.CanQuery, p.CastShadow = false, false, false
	end
	for x = math.ceil((x1 + 1) / passo) * passo, x2 - 1, passo do
		linha(x - 0.1, x + 0.1, z1, z2, 0.02)
	end
	for z = math.ceil((z1 + 1) / passo) * passo, z2 - 1, passo do
		linha(x1, x2, z - 0.1, z + 0.1, 0.03)
	end
end

local function salao(mapa: Instance)
	local m = modelo(mapa, "Salao")
	piso(m, -NAVE, NAVE, -D - 1, VEST + 1, 0)
	for _, lado in LADOS do
		piso(m, math.min(lado * NAVE, lado * (W + 1)), math.max(lado * NAVE, lado * (W + 1)), -D - 1, D + 1, 0, nil, BARRO)
	end
	juntas(m, -W + 1, W - 1, -D, D, 0, PASSO)
	juntas(m, -NAVE + 1, NAVE - 1, D, VEST - 1, 0, PASSO)

	-- paredes de fora das alas, com janelas para o pátio, para a câmara e para o céu
	-- (as laterais encostam por dentro nas do fundo e da frente, que dobram a esquina)
	muro(m, false, -W, -D + 1, D - 1, 0, ALTURA + 1, { { de = -16, ate = 16, alto = 20 } }, { 10, 23 })
	muro(m, false, W, -D + 1, D - 1, 0, ALTURA + 1, { { de = -8, ate = 8, alto = 15 } }, { 10, 23 })
	for _, lado in LADOS do
		local a, b = lado * (NAVE + 1), lado * (W + 1)
		-- fundo das alas: portas para o mirante; frente: parede cheia, com o mural
		local meio = lado * 55
		muro(m, true, -D, math.min(a, b), math.max(a, b), 0, ALTURA + 1, { { de = meio - 7, ate = meio + 7, alto = 16 } })
		muro(m, true, D, math.min(a, b), math.max(a, b), 0, ALTURA + 1, {})
		local quadro = CFrame.new(lado * 55, CHAO + 8, D - 1.2) * CFrame.Angles(0, math.pi, 0)
		enfeite({ Name = "MolduraMural", Size = Vector3.new(42, 11, 0.3), CFrame = quadro, Color = CORES.ouro, Material = MT.Metal }, m)
		Mural.pintar(parte({ Name = "Mural", Size = Vector3.new(40, 10, 0.2), CFrame = quadro * CFrame.new(0, 0, 0.2), Color = Color3.fromRGB(196, 104, 54), Material = LISO }, m))

		-- colunata entre a nave e a ala, com a viga; em cima, a parede alta com janelas
		for z = -(D - 3) + PASSO, D - 3 - PASSO + 1, PASSO do
			coluna(m, Vector3.new(lado * NAVE, CHAO, z), 23, 1.5)
		end
		for _, z in { -(D - 2.4), D - 2.4 } do -- meia coluna em cada ponta
			coluna(m, Vector3.new(lado * NAVE, CHAO, z), 23, 1.5)
		end
		viga(m, lado * NAVE, -D, lado * NAVE, D, 23, 6, 3)
		-- (sobem um pouco para dentro do telhado: senão fica uma fresta de céu embaixo dele)
		muro(m, false, lado * NAVE, -D + 1, D - 1, 29, ALTO + 2, {}, { 32, 42 })
		muro(m, false, lado * NAVE, D + 1, VEST - 1, 0, ALTO + 2, {}, { 30, 42 })

		-- teto da ala: forro com vigas e o telhado inclinado por cima
		bloco(m, "ForroAla", lado * (NAVE + 1), lado * (W - 0.9), ALTURA, ALTURA + 1, -D + 1, D - 1, ANIL)
		for z = -96, 96, PASSO do
			local v = bloco(m, "VigaAla", lado * (NAVE + 1.6), lado * (W - 1), ALTURA - 1.1, ALTURA, z - 0.6, z + 0.6, MARMORE)
			v.CanCollide = false
		end
		local de, ate = Vector3.new(lado * (W + 3), CHAO + ALTURA + 1.2, 0), Vector3.new(lado * (NAVE + 1), CHAO + ALTURA + 3.6, 0)
		parte({ Name = "TelhadoAla", Size = Vector3.new(2 * D + 6, 1.2, (ate - de).Magnitude), CFrame = CFrame.lookAt((de + ate) / 2, ate), Color = TELHA, Material = LISO }, m)
	end

	-- fundo da nave: a parede com o arco da abside
	for _, lado in LADOS do
		muro(m, true, -D, math.min(lado * ABSIDE, lado * (NAVE + 1)), math.max(lado * ABSIDE, lado * (NAVE + 1)), 0, ALTO, {})
		coluna(m, Vector3.new(lado * (ABSIDE + 2.2), CHAO, -(D - 3)), 30, 1.8)
	end
	muro(m, true, -D, -ABSIDE, ABSIDE, 34, ALTO, {})
	viga(m, -(ABSIDE + 4.5), -(D - 3), ABSIDE + 4.5, -(D - 3), 30, 4.5, 3.6)
	-- abside: meia-volta de paredes, piso redondo e a semicúpula em degraus por fora
	local n, r = 8, ABSIDE + 1
	for i = 0, n - 1 do
		local a = math.pi + (i + 0.5) * math.pi / n
		local meio = Vector3.new(0, CHAO + 17, -D)
		local cf = CFrame.lookAt(meio + Vector3.new(r * math.cos(a), 0, r * math.sin(a)), meio)
		parte({ Name = "ParedeAbside", Size = Vector3.new(2 * r * math.sin(math.pi / (2 * n)) + 0.6, 34, 2), CFrame = cf, Color = SANGUE, Material = LISO }, m)
		enfeite({ Name = "FaixaDourada", Size = Vector3.new(2 * (r - 1.1) * math.sin(math.pi / (2 * n)) + 0.1, 0.6, 0.3), CFrame = cf * CFrame.new(0, 11, -1.1), Color = CORES.ouro, Material = MT.Metal }, m)
	end
	tambor(m, "PisoAbside", Vector3.new(0, CHAO - 0.55, -D), 1, 2 * r + 2, CREME, nil, true)
	-- semicúpula: placas em três fileiras, só do lado de fora da parede (não entra na nave)
	for i = 0, n - 1 do
		local a = math.pi + (i + 0.5) * math.pi / n
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local centro = Vector3.new(0, CHAO + 34, -D - 1.4)
		for k = 0, 2 do
			local e1, e2 = k / 3 * math.rad(86), (k + 1) / 3 * math.rad(86)
			local r1 = (r + 1.6) * math.cos(e1)
			local de = centro + dir * r1 + Vector3.new(0, 11 * math.sin(e1), 0)
			local ate = centro + dir * (r + 1.6) * math.cos(e2) + Vector3.new(0, 11 * math.sin(e2), 0)
			parte({ Name = "CupulaAbside", Size = Vector3.new(2 * r1 * math.tan(math.pi / (2 * n)) + 0.1, 1.2, (ate - de).Magnitude + 0.4), CFrame = CFrame.lookAt((de + ate) / 2, ate), Color = TELHA, Material = LISO }, m)
		end
	end

	-- a parede da porta e o vestíbulo (a porta é 1,2 vez a antiga; fica aberta)
	muro(m, true, D, -NAVE - 1, NAVE + 1, 0, ALTO, { { de = -14, ate = 14, alto = 30 } })
	bloco(m, "ParedePorta", -NAVE - 1, -10.8, 0, ALTO, VEST - 1, VEST + 1, OCRE)
	bloco(m, "ParedePorta", 10.8, NAVE + 1, 0, ALTO, VEST - 1, VEST + 1, OCRE)
	bloco(m, "ParedePorta", -10.8, 10.8, 21.6, ALTO, VEST - 1, VEST + 1, OCRE)
end

-- a porta entalhada antiga, montada fechada e depois aberta: cada folha gira na dobradiça para dentro do vestíbulo
local MOLDURA_PORTA: { [string]: boolean } = {}
for _, nome in { "Pilastra", "Canelura", "BasePilastra", "Capitel", "Lintel", "Meandro", "Denticulo", "Cornija", "Luneta", "Raio", "Sol", "Arquivolta" } do
	MOLDURA_PORTA[nome] = true
end
local ESCALA_PORTA = 1.2
local function porta(mapa: Instance)
	local m = modelo(mapa, "PortaPrincipal")
	local altura = 18
	facePorta(m, CFrame.identity, altura) -- na origem, olhando para -Z
	local detalhes = m:FindFirstChild("PortaDetalhes") :: Model
	local folhas = { [-1] = modelo(m, "FolhaEsquerda"), [1] = modelo(m, "FolhaDireita") }
	for _, lado in LADOS do
		parte({ Name = "Folha", Size = Vector3.new(9, altura, 0.8), CFrame = CFrame.new(lado * 4.5, altura / 2, 0.35), Color = MADEIRA_PORTA, Material = MT.Wood }, folhas[lado])
	end
	for _, p in detalhes:GetChildren() do
		if not MOLDURA_PORTA[p.Name] then
			p.Parent = folhas[if (p :: BasePart).Position.X < 0 then -1 else 1]
		end
	end
	-- a frente (-Z) da porta olha para o sul (+Z do mundo)
	local base = CFrame.new(0, CHAO, VEST + 0.6) * CFrame.Angles(0, math.pi, 0)
	for lado, folha in folhas do
		folha.WorldPivot = CFrame.new(lado * 9, 0, 0.8)
		folha:ScaleTo(ESCALA_PORTA)
		folha:PivotTo(base * CFrame.new(lado * 9 * ESCALA_PORTA, 0, 1.6) * CFrame.Angles(0, lado * math.rad(88), 0))
	end
	detalhes.WorldPivot = CFrame.identity
	detalhes:ScaleTo(ESCALA_PORTA)
	detalhes:PivotTo(base)
end

local function telhadoDaNave(mapa: Instance)
	local m = modelo(mapa, "Telhado")
	local meia = NAVE + 4
	duasAguas(m, -D - 3, -48, meia, ALTO, CUME)
	duasAguas(m, -48, 48, meia, ALTO, CUME, 11)
	duasAguas(m, 48, PORTICO, meia, ALTO, CUME)
	frontao(m, -D - 1, meia - 2, ALTO, CUME * (meia - 2) / meia, 4, OCRE)
	frontao(m, VEST + 1, meia - 2, ALTO, CUME * (meia - 2) / meia, 4, OCRE)
	frontao(m, PORTICO - 3.4, meia - 2, ALTO, CUME * (meia - 2) / meia, 2, AZUL)
	bordaFrontao(m, PORTICO - 1.2, meia, ALTO, CUME)
	bordaFrontao(m, -D - 2, meia, ALTO, CUME)
	-- acrotérios de ouro: no cume e nas pontas
	for _, p in { Vector3.new(0, ALTO + CUME + 3.2, PORTICO - 1.2), Vector3.new(-meia, ALTO + 2.6, PORTICO - 1.2), Vector3.new(meia, ALTO + 2.6, PORTICO - 1.2) } do
		local bola = enfeite({ Name = "Acroterio", Shape = Enum.PartType.Ball, Size = Vector3.one * 3, CFrame = CFrame.new(p + Vector3.new(0, CHAO, 0)), Color = CORES.ouro, Material = MT.Metal }, m)
		bola.Reflectance = 0.15
	end
end

local function portico(mapa: Instance)
	local m = modelo(mapa, "Portico")
	piso(m, -42, 42, VEST + 1, PORTICO, 0, nil, ARENITO)
	juntas(m, -41, 41, VEST + 1, PORTICO, 0, 8)
	for _, z in { VEST + 9, PORTICO - 3.4 } do
		for _, x in { -30, -21.5, -13, 13, 21.5, 30 } do
			coluna(m, Vector3.new(x, CHAO, z), 39, 2.2)
		end
	end
	viga(m, -32.5, PORTICO - 3.4, 32.5, PORTICO - 3.4, 39, 7, 5)
	viga(m, -32.5, VEST + 9, 32.5, VEST + 9, 39, 7, 4)
	for _, lado in LADOS do
		viga(m, lado * 30, VEST + 1, lado * 30, PORTICO - 6, 39, 6.9, 4.4)
		bloco(m, "Testeira", lado * 29, lado * 31, 45.8, ALTO + 2, VEST + 1, PORTICO - 4.4, OCRE)
	end
	local placa = enfeite({ Name = "Placa", Size = Vector3.new(44, 3.4, 0.3), CFrame = CFrame.new(0, CHAO + 43.4, PORTICO - 0.6), Color = SANGUE, Material = LISO }, m)
	Pecas.texto(placa, Enum.NormalId.Back, "TEMPLO DO OLIMPO", Color3.fromRGB(255, 206, 96))
	local letras = placa:FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
	letras.PixelsPerStud = 20 -- (a letra automática para em 100 pixels: menos pixels, letra maior)

	-- ESCADARIA: degraus baixos só de vista e uma rampa invisível por baixo dos pés (sobe liso)
	local e = modelo(mapa, "Escadaria")
	local desce, n = CHAO - BAIXO, 20
	local fundo = 36 / n
	for k = 0, n - 1 do
		local topo = -(k + 1) * desce / n
		local degrau = bloco(e, "Degrau", -42, 42, topo - 2, topo, PORTICO + k * fundo, PORTICO + (k + 1) * fundo, if k % 2 == 0 then MARMORE else CREME)
		degrau.CanCollide = false
		-- a passadeira vermelha desce a escada
		enfeite({ Name = "Passadeira", Size = Vector3.new(14, desce / n + 0.1, fundo + 0.08), CFrame = CFrame.new(0, CHAO + topo - desce / n / 2 + 0.1, PORTICO + (k + 0.5) * fundo + 0.06), Color = SANGUE, Material = MT.Fabric }, e)
	end
	local rampa = Pecas.cunha({ Name = "Rampa", Size = Vector3.new(84, desce, 36), CFrame = CFrame.new(0, BAIXO + desce / 2, PORTICO + 18) * CFrame.Angles(0, math.pi, 0), Transparency = 1 }, e)
	rampa.CanQuery = true
	enfeite({ Name = "Passadeira", Size = Vector3.new(14, 0.1, PORTICO - VEST - 2), CFrame = CFrame.new(0, CHAO + 0.05, (PORTICO + VEST + 2) / 2), Color = SANGUE, Material = MT.Fabric }, e)
	for _, lado in LADOS do
		-- guarda da escada em dois pedestais (recebem as estátuas) e o muro de arrimo até a beirada do monte
		bloco(e, "GuardaEscada", lado * 42, lado * 53, -desce, 2.4, PORTICO - 6, PORTICO + 14, OCRE)
		bloco(e, "TampaGuarda", lado * 41.6, lado * 53.4, 2.4, 3.2, PORTICO - 6.4, PORTICO + 14.4, MARMORE)
		bloco(e, "GuardaEscada", lado * 42, lado * 53, -desce, -8, PORTICO + 14, PORTICO + 36, OCRE)
		bloco(e, "TampaGuarda", lado * 41.6, lado * 53.4, -8, -7.2, PORTICO + 14.4, PORTICO + 36.4, MARMORE)
		bloco(e, "Arrimo", lado * 53, lado * 246, -desce - 5, 0, TERRA.degrau - 12, TERRA.degrau + 2, OCRE)
		for x = 70, 230, PASSO do
			bloco(e, "PilastraArrimo", lado * (x - 1.3), lado * (x + 1.3), -desce - 1, 0, TERRA.degrau + 2, TERRA.degrau + 3, CREME)
		end
		grade(e, Vector3.new(lado * 53, CHAO, TERRA.degrau), Vector3.new(lado * 240, CHAO, TERRA.degrau))
		grade(e, Vector3.new(lado * 41.4, CHAO, VEST + 2), Vector3.new(lado * 41.4, CHAO, PORTICO - 6))
	end
end

---------------------------------------------------------------------------------------------------------------
-- PÁTIO DOS DEUSES: aberto no meio, pórticos ao norte e ao sul, colunas soltas a oeste (a vista)
local function patio(mapa: Instance)
	local m = modelo(mapa, "Patio")
	local x1, x2, z = PATIO.x1, PATIO.x2, PATIO.z
	piso(m, x1, x2, -z, z, 0, 14, ARENITO)
	juntas(m, x1, x2, -z, z, 0, PASSO)
	for _, lado in LADOS do
		local zc, zp = lado * (z - 12), lado * (z - 1)
		muro(m, true, zp, x1, x2 - 0.1, 0, 17, {})
		for x = x1 + 7, x2 - 8, PASSO do
			coluna(m, Vector3.new(x, CHAO, zc), 14, 1.05)
		end
		viga(m, x1 + 5, zc, x2 - 0.2, zc, 14, 3, 2.2, SANGUE)
		local de, ate = Vector3.new((x1 + x2) / 2, CHAO + 17.9, zc - lado * 2.4), Vector3.new((x1 + x2) / 2, CHAO + 21.3, zp + lado * 1.6)
		parte({ Name = "TelhadoPortico", Size = Vector3.new(x2 - x1 - 0.4, 0.9, (ate - de).Magnitude), CFrame = CFrame.lookAt((de + ate) / 2, ate), Color = TELHA, Material = LISO }, m)
	end
	for zc = -40, 40, PASSO do
		coluna(m, Vector3.new(x1 + 5, CHAO, zc), 14, 1.05)
	end
	viga(m, x1 + 5, -(z - 14), x1 + 5, z - 14, 14, 3, 2.2, SANGUE)
	grade(m, Vector3.new(x1 + 1, CHAO, -(z - 2)), Vector3.new(x1 + 1, CHAO, z - 2))
end

---------------------------------------------------------------------------------------------------------------
-- CÂMARA DAS RELÍQUIAS: sala redonda com cúpula e um olho de luz no alto
local function camara(mapa: Instance)
	local m = modelo(mapa, "Camara")
	local R, H, n = CAMARA.raio, CAMARA.altura, 20
	local meio = Vector3.new(CAMARA.x, CHAO, 0)
	local escuro = Color3.fromRGB(96, 74, 60)
	tambor(m, "Piso", meio - Vector3.new(0, 2.55, 0), 5, 2 * R + 5, Color3.fromRGB(196, 176, 146), nil, true)
	for k, a in { { R - 1.5, CORES.ouro }, { R - 2.3, escuro }, { R - 6, Color3.fromRGB(196, 176, 146) } } do
		tambor(m, "Mosaico", meio + Vector3.new(0, -0.04 + k * 0.02, 0), 0.06, (a[1] :: number) * 2, a[2] :: Color3, if k == 1 then MT.Metal else LISO)
	end
	local passo = math.pi * 2 / n
	for i = 0, n - 1 do
		local a = (i + 0.5) * passo
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local olhar = CFrame.lookAt(meio + dir * (R + 1), meio)
		local largo = 2 * (R + 2) * math.tan(passo / 2)
		local entrada = i == n / 2 - 1 or i == n / 2
		local base = if entrada then 15 else 0
		parte({ Name = "Parede", Size = Vector3.new(largo, H - base, 2), CFrame = olhar + Vector3.new(0, (H + base) / 2, 0), Color = OCRE, Material = LISO }, m)
		enfeite({ Name = "Cornija", Size = Vector3.new(largo + 0.2, 1.4, 3.4), CFrame = olhar + Vector3.new(0, H - 0.2, 0), Color = CORES.ouro, Material = MT.Metal }, m)
		if not entrada and i % 2 == 0 then
			coluna(m, meio + Vector3.new(math.cos(a + passo / 2), 0, math.sin(a + passo / 2)) * (R - 0.6), H - 1, 1.1)
		end
		-- cúpula: 4 fileiras de placas que fecham até o olho
		local function ponto(k: number): (number, number)
			local e = k / 4 * math.rad(74)
			return (R + 2) * math.cos(e), H + (R + 2) * 0.62 * math.sin(e)
		end
		for k = 0, 3 do
			local r1, y1 = ponto(k)
			local r2, y2 = ponto(k + 1)
			local de, ate = meio + dir * r1 + Vector3.new(0, y1, 0), meio + dir * r2 + Vector3.new(0, y2, 0)
			parte({ Name = "Cupula", Size = Vector3.new(2 * r1 * math.tan(passo / 2) + 0.15, 1.2, (ate - de).Magnitude + 0.5), CFrame = CFrame.lookAt((de + ate) / 2, ate), Color = if (i + k) % 2 == 0 then Color3.fromRGB(214, 160, 74) else Color3.fromRGB(196, 140, 62), Material = LISO }, m)
			if k == 3 then
				enfeite({ Name = "Olho", Size = Vector3.new(2 * r2 * math.tan(passo / 2) + 0.6, 1.8, 1.4), CFrame = CFrame.lookAt(ate, Vector3.new(meio.X, ate.Y, meio.Z)), Color = CORES.ouro, Material = MT.Metal }, m)
			end
		end
	end
	-- corredor que liga ao salão
	local x1, x2 = W + 1, CAMARA.x - 33.5
	piso(m, x1, x2 + 2, -12, 12, -0.02)
	for _, lado in LADOS do
		bloco(m, "ParedeCorredor", x1, x2, 0, 16, lado * 8.15, lado * 11, OCRE)
		bloco(m, "FaixaDourada", x1, x2, 12, 12.6, lado * 7.95, lado * 8.2, CORES.ouro, MT.Metal)
	end
	bloco(m, "TetoCorredor", x1, x2, 16, 17.2, -11.6, 11.6, TELHA)
	-- luz: o olho da cúpula e um brilho quente em volta
	local lampada = enfeite({ Name = "LuzCamara", Size = Vector3.one * 0.4, CFrame = CFrame.new(meio + Vector3.new(0, 18, 0)), Transparency = 1 }, m)
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Color, l.Shadows = 44, 0.55, Color3.fromRGB(255, 200, 110), false
	l.Parent = lampada
end

---------------------------------------------------------------------------------------------------------------
-- MIRANTE: o terraço das esteiras, de frente para as montanhas
local function mirante(mapa: Instance)
	local m = modelo(mapa, "Mirante")
	piso(m, -96, 96, -160, -D - 1, -0.01, nil, ARENITO)
	juntas(m, -96, 96, -160, -D - 1, 0, PASSO)
	for x = -88, 88, PASSO do
		coluna(m, Vector3.new(x, CHAO, -156), 16, 1.15)
	end
	viga(m, -90, -156, 90, -156, 16, 3.4, 2.4, SANGUE)
	grade(m, Vector3.new(-95, CHAO, -159), Vector3.new(95, CHAO, -159))
	for _, x in { -68, -42, 42, 68 } do -- ânforas dos dois lados de cada porta
		anfora(m, Vector3.new(x, CHAO, -119))
	end
end

---------------------------------------------------------------------------------------------------------------
-- arco monumental: dois pilares, a volta em gomos e o ático. cf no chão, o vão corre no X do cf
local function arco(pai: Instance, cf: CFrame, vao: number, alto: number)
	local m = modelo(pai, "ArcoMonumental")
	local function caixa(nome: string, tam: Vector3, pos: CFrame, cor: Color3, material: Enum.Material?)
		return parte({ Name = nome, Size = tam, CFrame = cf * pos, Color = cor, Material = material or LISO }, m)
	end
	local r, pilar = vao / 2, 7
	for _, lado in LADOS do
		local x = lado * (r + pilar / 2)
		caixa("Pilar", Vector3.new(pilar, alto + r + 2.5, 6), CFrame.new(x, (alto + r + 2.5) / 2, 0), OCRE)
		caixa("BasePilar", Vector3.new(pilar + 1, 2.4, 7), CFrame.new(x, 1.2, 0), MARMORE)
		caixa("Imposta", Vector3.new(pilar + 0.6, 1, 6.6), CFrame.new(x, alto, 0), CORES.ouro, MT.Metal)
		for _, f in LADOS do
			coluna(m, (cf * CFrame.new(x, 0, f * 4.4)).Position, alto + r + 2.42, 1.1)
		end
	end
	local n = 12
	for k = 0, n - 1 do
		local a = (k + 0.5) / n * math.pi
		caixa("Aduela", Vector3.new(3, 2 * (r + 3) * math.tan(math.pi / n / 2), 6.2 + (k % 2) * 0.1), CFrame.new((r + 1.4) * math.cos(a), alto + (r + 1.4) * math.sin(a), 0) * CFrame.Angles(0, 0, a), if k % 2 == 0 then MARMORE else CREME)
	end
	local topo = alto + r
	for k = 0, 9 do -- enche o canto entre a volta e o ático
		local x = -r + (k + 0.5) * vao / 10
		local base = alto + math.sqrt(math.max((r + 1.2) ^ 2 - x * x, 0))
		caixa("Enchimento", Vector3.new(vao / 10, topo + 2.6 - base, 5.6), CFrame.new(x, (topo + 2.6 + base) / 2, 0), OCRE)
	end
	caixa("Atico", Vector3.new(vao + pilar * 2 + 2, 6, 11), CFrame.new(0, topo + 5.4, 0), SANGUE)
	caixa("FaixaDourada", Vector3.new(vao + pilar * 2 + 2.4, 0.6, 11.4), CFrame.new(0, topo + 2.7, 0), CORES.ouro, MT.Metal)
	caixa("Cornija", Vector3.new(vao + pilar * 2 + 4, 1.4, 13), CFrame.new(0, topo + 9, 0), MARMORE)
end

local function esplanada(mapa: Instance)
	local m = modelo(mapa, "Esplanada")
	local y = BAIXO - CHAO
	piso(m, -75, 75, PORTICO + 36, 340, y, 5, ARENITO)
	juntas(m, -75, 75, PORTICO + 36, 340, y, PASSO)
	-- círculo da fonte no meio
	for k, a in { { 24, CORES.pisoBorda }, { 22.6, MARMORE }, { 16, CORES.ouro }, { 15.4, CREME } } do
		tambor(m, "Mosaico", Vector3.new(0, BAIXO + 0.03 + k * 0.02, 266), 0.08, (a[1] :: number) * 2, a[2] :: Color3)
	end
	-- colunata de cada lado, aberta
	for _, lado in LADOS do
		for z = 226, 330, PASSO + 4 do
			coluna(m, Vector3.new(lado * 66, BAIXO, z), 18, 1.4)
		end
		viga(m, lado * 66, 224, lado * 66, 328, y + 18, 4, 3, SANGUE)
	end
	-- VIA SACRA até a porta do Coliseu
	local v = modelo(mapa, "ViaSacra")
	piso(v, -12, 12, 340, 447, y - 0.02, nil, ARENITO)
	for _, lado in LADOS do
		if lado < 0 then
			bloco(v, "MeioFio", -12, -13.4, y - 2, y + 0.45, 351, 439, MARMORE)
		else -- a leste abre para a alameda do Complexo Olímpico
			local a = Complexo.ALAMEDA
			bloco(v, "MeioFio", 12, 13.4, y - 2, y + 0.45, 351, a.z - a.meia, MARMORE)
			bloco(v, "MeioFio", 12, 13.4, y - 2, y + 0.45, a.z + a.meia, 439, MARMORE)
		end
	end
	juntas(v, -12, 12, 340, 440, y, 8)
	arco(v, CFrame.new(0, BAIXO, 344), 22, 16)
	arco(v, CFrame.new(0, BAIXO, 446), 22, 18)

	-- onde se nasce: um tapete no sul da esplanada, de frente para o templo (-Z)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Entrada"
	spawn.Anchored = true
	spawn.Size = Vector3.new(16, 0.2, 10)
	spawn.CFrame = CFrame.new(0, BAIXO + 0.12, 316)
	spawn.Color = Color3.fromRGB(130, 30, 30)
	spawn.Material = MT.Fabric
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = mapa
	enfeite({ Name = "BordaEntrada", Size = Vector3.new(16.8, 0.18, 10.8), CFrame = CFrame.new(0, BAIXO + 0.11, 316), Color = CORES.ouro, Material = MT.Fabric }, mapa)
end

-- BOSQUE: árvores nos gramados do mapa e, mais fechado, em cima das colinas de fora.
-- Composição: a academia é o foco. Perto dela só oliveiras de meia altura; as árvores crescem para as bordas (as
-- maiores ficam na beirada e nas colinas, fechando a vista). Os gramados dos jardins (src/server/Jardins.luau)
-- ficam livres: lá quem planta são eles.
Templo.LIVRE = { -- { x1, x2, z1, z2 } em |x| (vale para os dois lados)
	{ 75, 162, 206, 342 }, -- jardins ao lado da esplanada
	{ 53, 150, 176, 206 }, -- gramado da frente, ao pé do arrimo
	{ 13, 40, 344, 446 }, -- beira da via sacra
	{ 186, 214, -34, 34 }, -- palmeiras atrás da câmara
}
-- onde ficam os templos e ruínas ao longe (src/server/Jardins.luau): as colinas abrem clareira em volta
Templo.DISTANTES = { Vector3.new(90, 0, -300), Vector3.new(-335, 0, 140), Vector3.new(500, 0, 560), Vector3.new(-120, 0, -315), Vector3.new(345, 0, 60) }
local function livre(pos: Vector3): boolean
	for _, d in Templo.DISTANTES do
		if ((pos - d) * Vector3.new(1, 0, 1)).Magnitude < 34 then
			return true
		end
	end
	local ax = math.abs(pos.X)
	for _, r in Templo.LIVRE do
		if ax > r[1] and ax < r[2] and pos.Z > r[3] and pos.Z < r[4] then
			return true
		end
	end
	return false
end

local function bosque(mapa: Instance)
	local m = modelo(mapa, "Bosque")
	local rng = Random.new(8)
	local postas: { Vector3 } = {}
	local function plantar(pos: Vector3, folga: number, escala: number, colina: boolean?)
		if livre(pos) then -- (os retângulos são do mapa; as clareiras, das colinas)
			return
		end
		for _, o in postas do
			if ((o - pos) * Vector3.new(1, 0, 1)).Magnitude < folga then
				return
			end
		end
		table.insert(postas, pos)
		local tipo, giro = rng:NextNumber(), rng:NextNumber(0, 6)
		-- perto da academia (|x| < 150): só oliveiras; para a beirada, a escala sobe até 1,35
		local borda = math.clamp((math.abs(pos.X) - 140) / 90, 0, 1)
		escala *= 1 + borda * 0.35 + rng:NextNumber(-0.08, 0.12)
		-- (depois dos sorteios: tirar as daqui não muda o lugar das outras)
		if Complexo.dentro(pos.X, pos.Z, 12) then
			rng:NextNumber() -- (a altura)
			return
		end
		if not colina and borda == 0 then
			oliveira(m, pos, rng:NextNumber(24, 30) * escala, giro)
		elseif tipo < 0.36 then
			cipreste(m, pos, rng:NextNumber(34, 50) * escala)
		elseif tipo < 0.66 then
			pinheiro(m, pos, rng:NextNumber(34, 46) * escala, giro)
		else
			oliveira(m, pos, rng:NextNumber(26, 34) * escala, giro, colina)
		end
	end
	-- gramados: { x1, x2, z1, z2, quantas tentativas }, espelhados a leste e a oeste
	for _, g in { { 116, 228, -178, -92, 12 }, { 104, 228, 92, 150, 10 }, { 98, 228, 200, 420, 26 } } do
		for _, lado in LADOS do
			for _ = 1, g[5] do
				local z = rng:NextNumber(g[3], g[4])
				plantar(Vector3.new(lado * rng:NextNumber(g[1], g[2]), if z > TERRA.degrau then -16 else 0, z), 26, 1)
			end
		end
	end
	-- fileiras de ciprestes: ao longo da via sacra e por fora das colunatas da esplanada (molduram o caminho)
	for _, lado in LADOS do
		for z = 366, 426, 20 do
			cipreste(m, Vector3.new(lado * 28, -16, z), 34 + (z - 366) / 10)
		end
		for z = 226, 334, 27 do
			cipreste(m, Vector3.new(lado * 85, -16, z), 38)
		end
	end
	-- colinas
	for i = 1, 190 do
		local a = i / 190 * math.pi * 2 + rng:NextNumber(-0.02, 0.02)
		local d = rng:NextNumber(18, 105)
		-- do meio do mapa para fora até a beirada, e mais "d"
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local ate = math.min((TERRA.x + d) / math.max(math.abs(dir.X), 1e-3), ((TERRA.z2 - TERRA.z1) / 2 + d) / math.max(math.abs(dir.Z), 1e-3))
		local p = Vector3.new(0, 0, (TERRA.z1 + TERRA.z2) / 2) + dir * ate
		plantar(Vector3.new(p.X, (relevo(p.X, p.Z)) - 1, p.Z), 20, 1.1, true)
	end
end
Templo.relevo = relevo
-- as competições usam a mesma arquitetura
Templo.coluna, Templo.viga, Templo.arco, Templo.grade = coluna, viga, arco, grade

local function tochas(mapa: Instance)
	for _, lado in LADOS do
		for _, z in { -88, -40, 40, 88 } do
			tocha(mapa, Vector3.new(lado * (NAVE - 5), CHAO, z))
		end
		tocha(mapa, Vector3.new(lado * 13, CHAO, D + 5)) -- vestíbulo
		tocha(mapa, Vector3.new(lado * 17, CHAO, VEST + 5)) -- porta
		tocha(mapa, Vector3.new(lado * 47.5, CHAO - 7.2, PORTICO + 30)) -- pé da escadaria
		tocha(mapa, Vector3.new(lado * 58, BAIXO, 336))
		tocha(mapa, Vector3.new(PATIO.x2 - 5, CHAO, lado * 21))
		if lado < 0 then -- (ao sul os braseiros do Complexo dos Heróis já iluminam)
			tocha(mapa, Vector3.new(PATIO.x1 + 12, CHAO, lado * 50))
		end
		tocha(mapa, Vector3.new(CAMARA.x - 27, CHAO, lado * 15), 0.6) -- (fraca: fica colada nas estátuas)
		tocha(mapa, Vector3.new(lado * 23, CHAO, -150))
		if lado < 0 then -- (fora do meio-fio: no gramado, 1 abaixo do piso; a leste ali começa a alameda do complexo)
			tocha(mapa, Vector3.new(-16.5, BAIXO - 1, 395))
		end
	end
end

local function luzes()
	Lighting.ClockTime = 16.8
	Lighting.GeographicLatitude = 38
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(98, 90, 82)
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
	local ceu = Lighting:FindFirstChildOfClass("Sky")
	if ceu then
		ceu.StarCount = 0 -- (apareciam estrelas de dia)
	end
	for _, e in Lighting:GetChildren() do
		if (e:IsA("BloomEffect") and e ~= bloom) or (e:IsA("SunRaysEffect") and e ~= raios) then
			e.Enabled = false
		elseif e:IsA("Atmosphere") and e ~= ar then
			e:Destroy() -- (Atmosphere não tem Enabled; com duas, o motor usa qualquer uma)
		end
	end
end

function Templo.construir(mapa: Model)
	-- o chão padrão do Roblox atravessaria a esplanada (ela fica abaixo dele)
	local padrao = Workspace:FindFirstChild("Baseplate")
	if padrao then
		padrao:Destroy()
	end
	monte(mapa)
	montanhas(mapa)
	salao(mapa)
	porta(mapa)
	telhadoDaNave(mapa)
	portico(mapa)
	patio(mapa)
	camara(mapa)
	mirante(mapa)
	esplanada(mapa)
	bosque(mapa)
	tochas(mapa)
	luzes()
end

return Templo
