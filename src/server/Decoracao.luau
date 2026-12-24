--!strict
-- A decoração nobre do Templo do Olimpo: estátuas nos pedestais, o relevo do frontão, fontes, canteiros, bandeiras e as
-- relíquias da câmara. O prédio é de Templo.luau; os móveis e a decoração de academia, de Ambiente.luau. Nada aqui tem
-- função no jogo: é só cenário.
--
-- As esculturas são malhas (tools/templo → assets/templo.glb, importado à mão em ServerStorage > ModelosTemplo). Sem
-- elas, cada pedestal recebe uma urna de blocos e sai um aviso no console.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Flora = require(script.Parent:WaitForChild("Flora"))
local TemploMalhas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TemploMalhas")) :: { [string]: { centro: Vector3, tamanho: Vector3 } }
local parte, enfeite = Pecas.parte, Pecas.enfeite
local CHAO, BAIXO, CORES, VERTICAL = Pecas.CHAO, Pecas.BAIXO, Pecas.CORES, Pecas.VERTICAL

local Decoracao = {}

local MT = Enum.Material
local LISO = MT.SmoothPlastic
local LADOS = { -1, 1 }
local MARMORE = Color3.fromRGB(240, 228, 204)
local ESTATUA = Color3.fromRGB(238, 230, 214)
local BRONZE = Color3.fromRGB(150, 108, 58)
local CREME = Color3.fromRGB(222, 200, 162)
local OCRE = Color3.fromRGB(214, 166, 104)
local SANGUE = Color3.fromRGB(142, 44, 36)
local AZUL = Color3.fromRGB(38, 88, 140)
local AGUA = Color3.fromRGB(92, 178, 206)
local TERRA = Color3.fromRGB(96, 122, 58)
local SEBE = Color3.fromRGB(70, 108, 52)
local NOITE = Color3.fromRGB(44, 38, 40) -- mármore escuro dos pedestais das relíquias
local OURO_LETRA = Color3.fromRGB(255, 206, 96)
local FLORES = { Color3.fromRGB(196, 58, 62), Color3.fromRGB(244, 236, 226), Color3.fromRGB(150, 96, 176), Color3.fromRGB(240, 190, 80) }

local function modelo(pai: Instance, nome: string): Model
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = pai
	return m
end

local function caixa(pai: Instance, nome: string, tam: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?, solida: boolean?): Part
	return (if solida then parte else enfeite)({ Name = nome, Size = tam, CFrame = cf, Color = cor, Material = material or LISO }, pai) :: Part
end

local function disco(pai: Instance, nome: string, altura: number, diametro: number, cf: CFrame, cor: Color3, material: Enum.Material?, solido: boolean?): Part
	return (if solido then parte else enfeite)({ Name = nome, Shape = Enum.PartType.Cylinder, Size = Vector3.new(altura, diametro, diametro), CFrame = cf * VERTICAL, Color = cor, Material = material or LISO }, pai) :: Part
end

local function oval(pai: Instance, nome: string, tam: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?): Part
	local p = enfeite({ Name = nome, Size = tam, CFrame = cf, Color = cor, Material = material or LISO }, pai)
	local forma = Instance.new("SpecialMesh")
	forma.MeshType = Enum.MeshType.Sphere
	forma.Parent = p
	return p
end

---------------------------------------------------------------------------------------------------------------
-- ESCULTURAS
local avisou = false
local function malha(nome: string): MeshPart?
	local pasta = ServerStorage:FindFirstChild("ModelosTemplo")
	local achada = pasta and pasta:FindFirstChild(nome, true)
	if achada and achada:IsA("MeshPart") then
		return achada
	end
	if not avisou then
		avisou = true
		warn("[Decoracao] falta a escultura " .. nome .. ": importe assets/templo.glb em ServerStorage.ModelosTemplo (usando urnas no lugar)")
	end
	return nil
end

local CORES_ESCULTURA: { [string]: { any } } = {
	Ouro = { CORES.ouro, MT.Metal },
	Escuro = { Color3.fromRGB(40, 32, 30), LISO },
	Madeira = { Color3.fromRGB(112, 70, 40), MT.Wood },
	Barro = { Color3.fromRGB(196, 104, 58), LISO },
}

-- cf no pé da peça (ela olha para o -Z do cf). "achata" espreme a profundidade (relevo de parede).
local function escultura(pai: Instance, nome: string, cf: CFrame, escala: number, cor: Color3?, achata: number?)
	local m = modelo(pai, nome)
	local f = Vector3.new(escala, escala, escala * (achata or 1))
	local postas = 0
	for _, sufixo in { "", "Rosto", "Ouro", "Escuro", "Madeira", "Barro" } do
		local info = TemploMalhas[nome .. sufixo]
		local original = info and malha(nome .. sufixo)
		if info and original then
			local p = original:Clone()
			local tinta = CORES_ESCULTURA[sufixo]
			p.Name = nome .. sufixo
			p.Size = info.tamanho * f
			p.Color = if tinta then tinta[1] else cor or ESTATUA
			p.Material = if tinta then tinta[2] else LISO
			if cor == BRONZE and not tinta then
				p.Material = MT.Metal
			end
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			-- o Import 3D gira as malhas 180° no Y: desfaz
			p.CFrame = cf * CFrame.new(info.centro * f) * CFrame.Angles(0, math.pi, 0)
			p.Parent = m
			postas += 1
		end
	end
	if postas == 0 and not achata then
		local t = math.max(escala, 0.8) * 1.6
		oval(m, "Urna", Vector3.new(1.7, 1.9, 1.7) * t, cf * CFrame.new(0, 1.1 * t, 0), CORES.pisoBorda)
		disco(m, "Gargalo", 0.7 * t, 0.8 * t, cf * CFrame.new(0, 2.2 * t, 0), CORES.pisoBorda)
		disco(m, "Boca", 0.16 * t, 1.2 * t, cf * CFrame.new(0, 2.6 * t, 0), CORES.ouro, MT.Metal)
	end
end

-- Pedestal de mármore com a estátua em cima e o nome na placa da frente (o -Z do cf)
local function estatua(pai: Instance, nome: string, titulo: string?, cf: CFrame, escala: number, lado: number, alto: number, cor: Color3?)
	local m = modelo(pai, "Estatua" .. nome)
	caixa(m, "Pe", Vector3.new(lado + 1, 0.7, lado + 1), cf * CFrame.new(0, 0.35, 0), CREME, nil, true)
	caixa(m, "Dado", Vector3.new(lado, alto - 1.3, lado), cf * CFrame.new(0, 0.7 + (alto - 1.3) / 2, 0), OCRE, nil, true)
	caixa(m, "Tampa", Vector3.new(lado + 0.7, 0.6, lado + 0.7), cf * CFrame.new(0, alto - 0.3, 0), MARMORE, nil, true)
	caixa(m, "Friso", Vector3.new(lado + 0.3, 0.2, lado + 0.3), cf * CFrame.new(0, alto - 0.7, 0), CORES.ouro, MT.Metal)
	if titulo then
		local placa = caixa(m, "Placa", Vector3.new(lado * 0.8, math.min(alto * 0.3, 1.1), 0.14), cf * CFrame.new(0, 0.7 + (alto - 1.4) / 2, -lado / 2), SANGUE)
		Pecas.texto(placa, Enum.NormalId.Front, titulo, OURO_LETRA)
	end
	escultura(m, nome, cf * CFrame.new(0, alto, 0), escala, cor)
end

Decoracao.escultura = escultura
Decoracao.estatua = estatua -- (o Complexo Olímpico usa as mesmas)

---------------------------------------------------------------------------------------------------------------
-- FONTE redonda: borda de mármore, a água e uma taça no meio (ou o que a função "meio" puser lá)
local function fonte(pai: Instance, centro: Vector3, raio: number, borda: number): Model
	local m = modelo(pai, "Fonte")
	local cf = CFrame.new(centro)
	local n = if raio > 9 then 20 else 12
	disco(m, "Degrau", 0.4, raio * 2 + 3.4, cf * CFrame.new(0, 0.2, 0), CREME, nil, true)
	disco(m, "Fundo", 0.3, raio * 2, cf * CFrame.new(0, 0.53, 0), AZUL, nil, true)
	local passo = math.pi * 2 / n
	for i = 0, n - 1 do
		local c = cf * CFrame.Angles(0, i * passo, 0) * CFrame.new(0, 0, raio)
		local largo = 2 * raio * math.tan(passo / 2)
		caixa(m, "Borda", Vector3.new(largo + 0.35, borda, 0.9), c * CFrame.new(0, 0.4 + borda / 2, 0), OCRE, nil, true)
		caixa(m, "TampaBorda", Vector3.new(largo + 0.55, 0.45, 1.5), c * CFrame.new(0, 0.6 + borda, 0), if i % 2 == 0 then MARMORE else CREME, nil, true)
	end
	local agua = disco(m, "Agua", 0.12, raio * 2, cf * CFrame.new(0, borda - 0.1, 0), AGUA, MT.Glass)
	agua.Transparency, agua.Reflectance, agua.CastShadow = 0.3, 0.12, false
	return m
end

local function fonteTaca(pai: Instance, centro: Vector3, raio: number)
	local m = fonte(pai, centro, raio, 1.5)
	local cf = CFrame.new(centro)
	disco(m, "Haste", 4.4, 1.3, cf * CFrame.new(0, 2.6, 0), MARMORE, nil, true)
	disco(m, "PeHaste", 1.4, 2.4, cf * CFrame.new(0, 1.2, 0), CREME, nil, true)
	oval(m, "Taca", Vector3.new(6.4, 2, 6.4), cf * CFrame.new(0, 4.6, 0), MARMORE)
	disco(m, "BordaTaca", 0.4, 6.8, cf * CFrame.new(0, 5.1, 0), CORES.ouro, MT.Metal)
	local agua = disco(m, "AguaTaca", 0.1, 6.1, cf * CFrame.new(0, 5.32, 0), AGUA, MT.Glass)
	agua.Transparency, agua.Reflectance = 0.25, 0.12
	disco(m, "Haste", 2.2, 0.7, cf * CFrame.new(0, 6.2, 0), MARMORE)
	oval(m, "Pinha", Vector3.new(1.3, 1.9, 1.3), cf * CFrame.new(0, 7.8, 0), CORES.ouro, MT.Metal)
end

-- a fonte grande da esplanada: Poseidon no alto de uma rocha de mármore
local function fontePoseidon(pai: Instance)
	local centro = Vector3.new(0, BAIXO, 266)
	local m = fonte(pai, centro, 13, 2)
	local cf = CFrame.new(centro)
	disco(m, "Rocha", 3.4, 11, cf * CFrame.new(0, 2.2, 0), CREME, nil, true)
	disco(m, "FrisoRocha", 0.3, 11.3, cf * CFrame.new(0, 3.5, 0), CORES.ouro, MT.Metal)
	disco(m, "Rocha", 3.2, 7.6, cf * CFrame.new(0, 5.4, 0), MARMORE, nil, true)
	disco(m, "FrisoRocha", 0.3, 7.9, cf * CFrame.new(0, 6.7, 0), CORES.ouro, MT.Metal)
	for k = 0, 7 do -- conchas em volta, de onde sai a água
		local a = cf * CFrame.Angles(0, k / 8 * math.pi * 2, 0)
		oval(m, "Concha", Vector3.new(2, 1.5, 1.6), a * CFrame.new(0, 2.9, -5.5), MARMORE)
		oval(m, "ConchaFundo", Vector3.new(1.5, 1, 1), a * CFrame.new(0, 3, -6), CORES.ouro, MT.Metal)
	end
	escultura(m, "Poseidon", cf * CFrame.new(0, 7, 0) * CFrame.Angles(0, math.pi, 0), 1.45)
end

---------------------------------------------------------------------------------------------------------------
-- CANTEIRO retangular (centro no chão): mureta de mármore, sebe baixa e flores
local function canteiro(pai: Instance, centro: Vector3, lx: number, lz: number)
	local m = modelo(pai, "Canteiro")
	local cf = CFrame.new(centro)
	for _, l in LADOS do
		caixa(m, "Mureta", Vector3.new(lx, 1.1, 0.9), cf * CFrame.new(0, 0.55, l * (lz / 2 - 0.45)), MARMORE, nil, true)
		caixa(m, "Mureta", Vector3.new(0.9, 1.1, lz - 1.8), cf * CFrame.new(l * (lx / 2 - 0.45), 0.55, 0), CREME, nil, true)
		caixa(m, "Sebe", Vector3.new(lx - 2, 2.1, 1.3), cf * CFrame.new(0, 1.05, l * (lz / 2 - 1.6)), SEBE, MT.Grass)
		if lz > 8 then
			caixa(m, "Sebe", Vector3.new(1.3, 2, lz - 4.6), cf * CFrame.new(l * (lx / 2 - 1.6), 1, 0), SEBE, MT.Grass)
		end
	end
	caixa(m, "Terra", Vector3.new(lx - 1.8, 0.8, lz - 1.8), cf * CFrame.new(0, 0.4, 0), TERRA, MT.Grass, true)
	-- tufos de flores em volta (o meio fica livre para a estátua)
	local dx, dz = lx / 2 - 3.6, math.max(lz / 2 - 3.6, 0)
	local pontos = if dz > 3 then { { -dx, -dz }, { 0, -dz }, { dx, -dz }, { dx, 0 }, { dx, dz }, { 0, dz }, { -dx, dz }, { -dx, 0 } } else {}
	if dz <= 3 then
		for k = 0, 6 do
			table.insert(pontos, { -dx + k * dx / 3, 0 })
		end
	end
	local malhas = { "FlorRosa", "FlorBranca", "FlorLilas", "FlorBranca2" }
	for k, p in pontos do
		local c = cf * CFrame.new(p[1], 1.2, p[2])
		-- a moita realista (src/server/Flora.luau); sem ela, a de peças
		if Flora.por(m, malhas[(k - 1) % #malhas + 1], c.Position - Vector3.new(0, 0.4, 0), 2.6, { giro = k * 1.7, sombra = false, afunda = 0 }) then
			continue
		end
		oval(m, "Folhas", Vector3.new(2.6, 2, 2.2), c, SEBE:Lerp(Color3.fromRGB(120, 150, 70), 0.4), MT.Grass)
		for f = 0, 2 do
			local a = f * 2.1 + k
			oval(m, "Flor", Vector3.new(0.85, 0.75, 0.85), c * CFrame.new(math.cos(a) * 0.6, 0.85 + (f % 2) * 0.2, math.sin(a) * 0.55), FLORES[(k - 1) % #FLORES + 1])
		end
	end
end

-- BANDEIRA: pano vermelho com barra de ouro e ponta em rabo de andorinha. cf no meio do varão, de frente para o -Z
local function pano(pai: Instance, cf: CFrame, largo: number, alto: number)
	local m = modelo(pai, "Pano")
	m.PrimaryPart = caixa(m, "Varao", Vector3.new(largo + 1, 0.3, 0.3), cf, CORES.ouro, MT.Metal)
	caixa(m, "Pano", Vector3.new(largo, alto, 0.12), cf * CFrame.new(0, -alto / 2, 0), SANGUE, MT.Fabric)
	for _, y in { 0.7, alto - 0.5 } do
		caixa(m, "Barra", Vector3.new(largo + 0.04, 0.35, 0.18), cf * CFrame.new(0, -y, 0), CORES.ouro, MT.Fabric)
	end
	for _, l in LADOS do
		Pecas.cunha({ Name = "Ponta", Size = Vector3.new(0.12, largo * 0.45, largo / 2), CFrame = cf * CFrame.new(l * largo / 4, -alto - largo * 0.225, 0) * CFrame.Angles(0, -l * math.pi / 2, math.pi), Color = SANGUE, Material = MT.Fabric, CanCollide = false, CanQuery = false, CanTouch = false }, m)
	end
	disco(m, "Emblema", 0.18, largo * 0.56, cf * CFrame.new(0, -alto * 0.46, 0) * CFrame.Angles(math.pi / 2, 0, 0), CORES.ouro, MT.Metal)
	disco(m, "EmblemaMiolo", 0.22, largo * 0.4, cf * CFrame.new(0, -alto * 0.46, 0) * CFrame.Angles(math.pi / 2, 0, 0), SANGUE, MT.Fabric)
	CollectionService:AddTag(m, "Bandeira") -- balança na tela de cada um (src/client/ambiente.client.luau)
end

local function mastro(pai: Instance, cf: CFrame, alto: number)
	local m = modelo(pai, "Mastro")
	disco(m, "Pe", 0.9, 2.6, cf * CFrame.new(0, 0.45, 0), MARMORE, nil, true)
	disco(m, "Mastro", alto, 0.5, cf * CFrame.new(0, alto / 2, 0), CORES.metal, MT.Metal, true)
	enfeite({ Name = "Pomo", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.1, CFrame = cf * CFrame.new(0, alto + 0.4, 0), Color = CORES.ouro, Material = MT.Metal }, m)
	pano(m, cf * CFrame.new(0, alto - 1.4, -0.5), 3.6, 8)
end

---------------------------------------------------------------------------------------------------------------
local function entrada(pai: Instance)
	local m = modelo(pai, "Entrada")
	local SUL = CFrame.Angles(0, math.pi, 0)
	-- guardas da escadaria (os pedestais são de Templo.luau)
	for _, g in { { -47.5, "Hercules", "HÉRCULES" }, { 47.5, "Atena", "ATENA" } } do
		local cf = CFrame.new(g[1] :: number, CHAO + 3.2, 183) * SUL
		caixa(m, "Plinto", Vector3.new(8.6, 1.6, 8.6), cf * CFrame.new(0, 0.8, 0), CREME, nil, true)
		local placa = caixa(m, "Placa", Vector3.new(6.4, 1, 0.14), cf * CFrame.new(0, 0.8, -4.3), SANGUE)
		Pecas.texto(placa, Enum.NormalId.Front, g[3] :: string, OURO_LETRA)
		escultura(m, g[2] :: string, cf * CFrame.new(0, 1.6, 0), 1.7)
	end

	-- RELEVO DO FRONTÃO: os deuses em volta de Zeus, menores para as pontas, contra o fundo azul
	local relevo = modelo(m, "RelevoFrontao")
	for _, r in {
		{ "Zeus", 0, 0.74 }, { "Atena", -8.4, 0.52 }, { "Poseidon", 8.6, 0.49 }, { "Hoplita", -14.6, 0.44 },
		{ "Hercules", 14.6, 0.52 }, { "Atlas", -20.4, 0.36 }, { "Discobolo", 20.2, 0.38 },
	} do
		escultura(relevo, r[1] :: string, CFrame.new(r[2] :: number, CHAO + 46.05, 176.5) * SUL, r[3] :: number, nil, 0.35)
	end

	fontePoseidon(m)
	-- jardins da esplanada: dois canteiros de cada lado da fonte
	for _, lado in LADOS do
		canteiro(m, Vector3.new(lado * 43, BAIXO, 241), 18, 24)
		canteiro(m, Vector3.new(lado * 43, BAIXO, 291), 18, 24)
		local olhar = CFrame.Angles(0, lado * math.pi / 2, 0) -- de frente para a fonte
		estatua(m, if lado < 0 then "Discobolo" else "Atlas", nil, CFrame.new(lado * 43, BAIXO + 0.8, 241) * olhar, 1.15, 6.4, 3.4)
		estatua(m, "Hoplita", nil, CFrame.new(lado * 43, BAIXO + 0.8, 291) * olhar, 1.15, 5.6, 3.4)
		-- bandeiras penduradas na viga da colunata, entre as colunas
		for z = 236, 316, 20 do
			local b = modelo(m, "Bandeira")
			pano(b, CFrame.new(lado * 64, BAIXO + 17.4, z) * olhar, 5, 8.5)
		end
	end

	-- VIA SACRA: a guarda de hoplitas e as bandeiras até a porta do Coliseu
	local v = modelo(pai, "ViaSacra")
	for _, lado in LADOS do
		local olhar = CFrame.Angles(0, lado * math.pi / 2, 0)
		for _, z in { 362, 384, 406, 428 } do
			estatua(v, "Hoplita", nil, CFrame.new(lado * 18.4, BAIXO, z) * olhar, 1, 5, 3)
		end
		for _, z in { 373, 417 } do
			mastro(v, CFrame.new(lado * 17, BAIXO, z), 18)
		end
	end
end

-- NAVE: quatro estátuas encostadas nas colunas e Zeus na abside, atrás do supino de ouro
local function nave(pai: Instance)
	local m = modelo(pai, "Nave")
	for _, e in { { -1, -64, "Hercules", "HÉRCULES" }, { 1, -64, "Atena", "ATENA" }, { -1, 64, "Discobolo", "DISCÓBOLO" }, { 1, 64, "Atlas", "ATLAS" } } do
		local lado = e[1] :: number
		estatua(m, e[3] :: string, e[4] :: string, CFrame.new(lado * 23.8, CHAO, e[2] :: number) * CFrame.Angles(0, lado * math.pi / 2, 0), 1.2, 6, 4)
	end
	estatua(m, "Zeus", nil, CFrame.new(0, CHAO, -127.8) * CFrame.Angles(0, math.pi, 0), 1.25, 5, 9)
end

-- PÁTIO DOS DEUSES: duas fontes de taça, canteiros na beira dos pórticos e o Discóbolo de bronze a oeste (o Hércules
-- de bronze fica no Complexo dos Heróis: Herois.luau)
local function patio(pai: Instance)
	local m = modelo(pai, "Patio")
	for _, lado in LADOS do
		fonteTaca(m, Vector3.new(-152, CHAO, lado * 40), 5.6)
		canteiro(m, Vector3.new(if lado < 0 then -152 else -148.5, CHAO, lado * 52.4), if lado < 0 then 30 else 23, 5.6)
		if lado < 0 then -- (ao sul é o Complexo dos Heróis)
			canteiro(m, Vector3.new(-186, CHAO, lado * 52.4), 24, 5.6)
		end
		canteiro(m, Vector3.new(-117, CHAO, lado * 52.4), 28, 5.6)
	end
	local LESTE = CFrame.Angles(0, -math.pi / 2, 0)
	estatua(m, "Discobolo", "DISCÓBOLO", CFrame.new(-211, CHAO, -27) * LESTE, 1.15, 6, 3.4, BRONZE)
	-- MIRANTE: Atlas com o mundo nas costas, de frente para as montanhas
	estatua(modelo(pai, "Mirante"), "Atlas", "ATLAS", CFrame.new(0, CHAO, -149) * CFrame.Angles(0, math.pi, 0), 1.5, 7.4, 4)
end

---------------------------------------------------------------------------------------------------------------
-- CÂMARA DAS RELÍQUIAS: em volta da loja, encostados na parede redonda
local CENTRO = Vector3.new(150, CHAO, 0)
local function lugar(graus: number, raio: number): CFrame -- na roda da câmara, olhando para o meio
	local a = math.rad(graus)
	local p = CENTRO + Vector3.new(math.cos(a), 0, math.sin(a)) * raio
	return CFrame.lookAt(p, CENTRO)
end

local function reliquia(pai: Instance, graus: number, nome: string, titulo: string, escala: number, alto: number)
	local cf = lugar(graus, 29.4)
	local m = modelo(pai, "Reliquia" .. nome)
	caixa(m, "Pe", Vector3.new(4.4, 0.6, 4.4), cf * CFrame.new(0, 0.3, 0), CORES.ouro, MT.Metal, true)
	caixa(m, "Dado", Vector3.new(3.6, alto - 1.1, 3.6), cf * CFrame.new(0, 0.6 + (alto - 1.1) / 2, 0), NOITE, nil, true)
	caixa(m, "Tampa", Vector3.new(4.2, 0.5, 4.2), cf * CFrame.new(0, alto - 0.25, 0), MARMORE, nil, true)
	-- o brilho por baixo da relíquia
	local luz = disco(m, "Brilho", 0.08, 3, cf * CFrame.new(0, alto + 0.04, 0), Color3.fromRGB(255, 214, 130), MT.Neon)
	luz.Transparency = 0.25
	local placa = caixa(m, "Placa", Vector3.new(3.2, 0.8, 0.14), cf * CFrame.new(0, 0.6 + (alto - 1.1) / 2, -1.8), SANGUE)
	Pecas.texto(placa, Enum.NormalId.Front, titulo, OURO_LETRA)
	escultura(m, nome, cf * CFrame.new(0, alto + 0.08, 0), escala)
end

local function camara(pai: Instance)
	local m = modelo(pai, "CamaraDasReliquias")
	-- os dois deuses que recebem quem entra
	estatua(m, "Zeus", "ZEUS", lugar(142, 27), 1.1, 5.6, 3.6)
	estatua(m, "Poseidon", "POSEIDON", lugar(-142, 27), 1.05, 5.6, 3.6)
	-- ao sul e, atrás do painel das armaduras, ao norte
	reliquia(m, 112, "Raio", "RAIO DE ZEUS", 0.95, 3.4)
	reliquia(m, 90, "Lira", "LIRA DE APOLO", 0.95, 3.4)
	reliquia(m, 68, "Coruja", "CORUJA DE ATENA", 0.95, 3.4)
	reliquia(m, 47, "Tridente", "TRIDENTE DE POSEIDON", 0.85, 2.4)
	reliquia(m, -112, "Macas", "MAÇÃS DE OURO", 1.05, 3.4)
	reliquia(m, -90, "Cornucopia", "CORNUCÓPIA", 0.85, 3.4)
	reliquia(m, -68, "Anfora", "ÂNFORA DE DIONÍSIO", 1, 3.4)
	for _, graus in { 101, -101, -79, -50 } do
		escultura(m, "Bau", lugar(graus, 31.6), 0.85)
	end
	for _, graus in { 79, 57.5 } do
		escultura(m, "Anfora", lugar(graus, 32), 1.2)
	end
end

Decoracao.canteiro = canteiro
-- tochas em cima de mármore claro estouram o brilho: aqui o fogo ilumina menos
function Decoracao.acalmarLuz(m: Instance)
	for _, l in m:QueryDescendants("PointLight") do
		(l :: PointLight).Brightness *= 0.45
	end
end

function Decoracao.construir(mapa: Model)
	local m = modelo(mapa, "Decoracao")
	entrada(m)
	nave(m)
	patio(m)
	camara(m)
end

return Decoracao
