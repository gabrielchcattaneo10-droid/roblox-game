--!strict
-- JARDINS DO OLIMPO: o verde em volta da academia (só enfeite: nada aqui mexe em jogo).
--   - jardins dos dois lados da esplanada: caminho de lajes saindo da colunata até uma exedra (banco de mármore em
--     meia-lua, cratera com flores, árvores floridas e maciços de flores em volta);
--   - o gramado da frente, ao pé do arrimo: arbustos, flores, pedras e trepadeiras caindo do muro;
--   - canteiros ao longo das paredes do templo, guirlandas na colunata, crateras com flores em volta das fontes;
--   - flores ao pé dos ciprestes da via sacra, palmeiras atrás da câmara, rochedos na beirada dos gramados;
--   - ao longe, nas colinas, templos redondos e uma colunata em ruínas (a profundidade da paisagem).
-- As árvores dos gramados são do bosque (src/server/Templo.luau), que deixa livres os lugares daqui (Templo.LIVRE).
-- Para ficar leve: flor é poucas peças (folhas + duas copas de flor), tudo enfeite (sem colisão, sem toque, sem
-- consulta; peça pequena sem sombra) e plantado em grupos, não espalhado.

local Workspace = game:GetService("Workspace")

local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Templo = require(script.Parent:WaitForChild("Templo"))
local Flora = require(script.Parent:WaitForChild("Flora"))
local enfeite = Pecas.enfeite
local CHAO, BAIXO, VERTICAL = Pecas.CHAO, Pecas.BAIXO, Pecas.VERTICAL

local Jardins = {}

local MT = Enum.Material
local LADOS = { -1, 1 }
local GRAMA_BAIXA = BAIXO - 1 -- o gramado de baixo (esplanada, via sacra) fica 1 stud abaixo do piso
local GRAMA_ALTA = CHAO - 1
local MARMORE = Color3.fromRGB(240, 228, 204)
local CREME = Color3.fromRGB(222, 200, 162)
local BARRO = Color3.fromRGB(176, 92, 56)
local LAJES = { Color3.fromRGB(196, 178, 146), Color3.fromRGB(184, 168, 140), Color3.fromRGB(206, 190, 158), Color3.fromRGB(172, 160, 140) }
local FOLHAS = { Color3.fromRGB(70, 108, 52), Color3.fromRGB(84, 120, 58), Color3.fromRGB(96, 130, 66) }

-- as flores: branco, rosa e lilás (e um pouco de magenta para dar fundo)
local PALETA = {
	branco = { Color3.fromRGB(246, 242, 234), Color3.fromRGB(236, 230, 214) },
	rosa = { Color3.fromRGB(236, 150, 182), Color3.fromRGB(222, 120, 160), Color3.fromRGB(246, 186, 206) },
	lilas = { Color3.fromRGB(176, 140, 210), Color3.fromRGB(150, 116, 192), Color3.fromRGB(198, 170, 226) },
	misto = { Color3.fromRGB(246, 242, 234), Color3.fromRGB(236, 150, 182), Color3.fromRGB(176, 140, 210), Color3.fromRGB(204, 92, 150) },
}

local function modelo(pai: Instance, nome: string): Model
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = pai
	return m
end

local function oval(pai: Instance, nome: string, tam: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?): Part
	local p = enfeite({ Name = nome, Size = tam, CFrame = cf, Color = cor, Material = material or MT.SmoothPlastic, CastShadow = false }, pai)
	local forma = Instance.new("SpecialMesh")
	forma.MeshType = Enum.MeshType.Sphere
	forma.Parent = p
	return p
end

local function disco(pai: Instance, nome: string, altura: number, diametro: number, cf: CFrame, cor: Color3, material: Enum.Material?): Part
	return enfeite({ Name = nome, Shape = Enum.PartType.Cylinder, Size = Vector3.new(altura, diametro, diametro), CFrame = cf * VERTICAL, Color = cor, Material = material or MT.SmoothPlastic }, pai)
end

local function caixa(pai: Instance, nome: string, tam: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?, solida: boolean?): Part
	return (if solida then Pecas.parte else enfeite)({ Name = nome, Size = tam, CFrame = cf, Color = cor, Material = material or MT.SmoothPlastic }, pai) :: Part
end

---------------------------------------------------------------------------------------------------------------
-- PLANTAS

-- as malhas realistas de flor de cada cor (Flora; "FlorRosa" é a FlorLilas tingida de rosa)
local MALHAS = {
	branco = { "FlorBranca", "FlorBranca2" },
	rosa = { "FlorRosa" },
	lilas = { "FlorLilas", "FlorAzul2", "FlorLilas2" },
	misto = { "FlorRosa", "FlorLilas", "FlorBranca", "FlorAzul", "FlorBranca2" },
}

-- Touceira: uma moita de flores ("pos" no chão; "t" é a escala). A malha realista; sem ela, a de peças.
local function touceira(pai: Instance, pos: Vector3, paleta: string, t: number, rng: Random)
	local nomes = MALHAS[paleta]
	if Flora.por(pai, nomes[rng:NextInteger(1, #nomes)], pos, 3.2 * t, { giro = rng:NextNumber(0, math.pi * 2), sombra = false, afunda = 0.2 }) then
		return
	end
	local cores = PALETA[paleta]
	local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	oval(pai, "Folhas", Vector3.new(2.6, 1.5, 2.3) * t, cf * CFrame.new(0, 0.55 * t, 0), FOLHAS[rng:NextInteger(1, #FOLHAS)], MT.Grass)
	for k = 0, 1 do
		-- (Grass dá a textura miúda de um monte de florzinhas; liso parecia chapéu de cogumelo)
		oval(pai, "Flor", Vector3.new(1.35, 1, 1.25) * t, cf * CFrame.new((k - 0.5) * 1 * t, (1.05 + k * 0.15) * t, (0.5 - k) * 0.6 * t), cores[rng:NextInteger(1, #cores)], MT.Grass)
	end
end

-- Maciço: várias moitas juntas, num disco de raio "r" (as flores sempre em grupo, nunca uma sozinha). A malha é
-- bem mais cheia que a de peças: com ela vão menos moitas.
local function macico(pai: Instance, centro: Vector3, r: number, n: number, paleta: string, rng: Random)
	local m = modelo(pai, "Flores")
	if Flora.tem("FlorLilas") then
		n = math.max(2, math.ceil(n * 0.6))
	end
	for k = 1, n do
		local a, d = k / n * math.pi * 2 + rng:NextNumber(-0.4, 0.4), r * math.sqrt(rng:NextNumber(0.1, 1))
		touceira(m, centro + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d), paleta, rng:NextNumber(0.8, 1.2), rng)
	end
end

local function arbusto(pai: Instance, pos: Vector3, t: number, rng: Random)
	if Flora.por(pai, "Arbusto" .. rng:NextInteger(1, 5), pos, 4.6 * t, { giro = rng:NextNumber(0, math.pi * 2), sombra = true }) then
		return
	end
	local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
	oval(pai, "Arbusto", Vector3.new(4.2, 3.2, 3.8) * t, cf * CFrame.new(0, 1.3 * t, 0), FOLHAS[1], MT.Grass).CastShadow = true
	oval(pai, "Arbusto", Vector3.new(3, 2.6, 3) * t, cf * CFrame.new(1.4 * t, 1.1 * t, 0.6 * t), FOLHAS[3], MT.Grass)
end

-- Cratera (o vaso grego largo) num plinto, cheia de flores. pos no chão.
local function cratera(pai: Instance, pos: Vector3, paleta: string, rng: Random, plinto: number?)
	local m = modelo(pai, "Cratera")
	local alto = plinto or 2.4
	local cf = CFrame.new(pos)
	caixa(m, "Plinto", Vector3.new(3, alto, 3), cf * CFrame.new(0, alto / 2, 0), CREME, nil, true)
	caixa(m, "TampaPlinto", Vector3.new(3.4, 0.3, 3.4), cf * CFrame.new(0, alto + 0.15, 0), MARMORE)
	local y = alto + 0.3
	disco(m, "Pe", 0.6, 1.4, cf * CFrame.new(0, y + 0.3, 0), BARRO)
	oval(m, "Bojo", Vector3.new(2.8, 1.8, 2.8), cf * CFrame.new(0, y + 1.3, 0), BARRO).CastShadow = true
	disco(m, "Faixa", 0.3, 2.84, cf * CFrame.new(0, y + 1.3, 0), Color3.fromRGB(40, 32, 30))
	disco(m, "Boca", 0.35, 3.2, cf * CFrame.new(0, y + 2.1, 0), BARRO)
	touceira(m, cf.Position + Vector3.new(0, y + 1.7, 0), paleta, 0.75, rng)
end

-- Trepadeira caindo de um muro: folhas descendo, com flores. "topo" no alto do muro; desce para -Y, encostada
-- na face que olha para "fora".
local function trepadeira(pai: Instance, topo: Vector3, fora: Vector3, desce: number, rng: Random)
	-- a malha de hera (fina no X): virada para ficar de frente para "fora", com o alto no alto do muro
	if Flora.tem("Trepadeira") then
		local giro = math.atan2(-fora.X, -fora.Z) + math.pi / 2
		Flora.por(pai, "Trepadeira", topo - Vector3.new(0, desce, 0) + fora * 1.2, desce, { giro = giro, sombra = false, afunda = 0 })
		return
	end
	local m = modelo(pai, "Trepadeira")
	local n = math.max(3, math.floor(desce / 1.9))
	local lado = Vector3.new(fora.Z, 0, -fora.X)
	local base = CFrame.lookAt(topo, topo + fora)
	local x = 0
	for k = 0, n - 1 do
		local f = k / n
		x += rng:NextNumber(-0.7, 0.7)
		local p = topo + fora * 0.5 + lado * x - Vector3.new(0, k * desce / n, 0)
		local largo = 5.4 - f * 2.8 + rng:NextNumber(-0.3, 0.3)
		oval(m, "Folhas", Vector3.new(largo, 2.6, 1.3), base.Rotation + p, FOLHAS[k % 3 + 1], MT.Grass)
		if k % 2 == 1 then
			oval(m, "Flor", Vector3.new(1.1, 1, 0.8), base.Rotation + (p + fora * 0.55 + lado * rng:NextNumber(-1, 1)), PALETA.rosa[k % 3 + 1], MT.Grass)
		end
	end
end

-- Guirlanda pendurada entre duas colunas (de "a" até "b", cai "cai" studs no meio)
local function guirlanda(pai: Instance, a: Vector3, b: Vector3, cai: number)
	-- com a malha de hera: um ramo pendurado em cada ponta, encostado na viga
	if Flora.tem("Trepadeira") then
		for _, p in { a, b } do
			Flora.por(pai, "Trepadeira", p - Vector3.new(0, 5.5, 0), 6, { sombra = false, afunda = 0 })
		end
		return
	end
	local m = modelo(pai, "Guirlanda")
	local n = 6
	for k = 0, n do
		local f = k / n
		local p = a:Lerp(b, f) - Vector3.new(0, cai * 4 * f * (1 - f), 0)
		oval(m, "Folhas", Vector3.new(1.7, 1.4, 1.7), CFrame.new(p), FOLHAS[k % 3 + 1], MT.Grass)
		if k % 2 == 1 then
			oval(m, "Flor", Vector3.new(0.8, 0.8, 0.8), CFrame.new(p + Vector3.new(0, -0.5, 0)), PALETA.misto[k % 4 + 1])
		end
	end
end

-- Lajes irregulares de "de" até "ate" (no chão), duas por fileira, encaixadas com folga (a grama aparece entre elas)
local function lajes(pai: Instance, de: Vector3, ate: Vector3, largura: number, rng: Random)
	local m = modelo(pai, "Caminho")
	local dir = (ate - de) * Vector3.new(1, 0, 1)
	local comp = dir.Magnitude
	dir = dir.Unit
	local lado = Vector3.new(-dir.Z, 0, dir.X)
	local passo = 3.4
	for k = 0, math.floor(comp / passo) - 1 do
		local meio = de + dir * (k + 0.5) * passo
		for _, s in LADOS do
			local w = largura / 2 - 0.35 + rng:NextNumber(-0.3, 0.2)
			local p = meio + lado * s * largura / 4 + dir * rng:NextNumber(-0.25, 0.25)
			local cf = CFrame.lookAt(p, p + dir) * CFrame.Angles(0, rng:NextNumber(-0.08, 0.08), 0)
			-- (assentada no gramado: o topo fica 0,12 acima da grama; sólida, dá para pisar)
			caixa(m, "Laje", Vector3.new(w, 0.3, passo - 0.45 + rng:NextNumber(-0.25, 0.1)), cf * CFrame.new(0, -0.03, 0), LAJES[rng:NextInteger(1, #LAJES)], MT.Slate, true)
		end
	end
end

-- Rochedo de pedra (no Terrain: não custa peça), com flores e um arbusto encostados do lado de dentro
local function rochedo(pai: Instance, pos: Vector3, r: number, dentro: Vector3, rng: Random)
	local t = Workspace.Terrain
	t:FillBall(pos + Vector3.new(0, r * 0.2, 0), r, MT.Rock)
	-- a segunda pedra vai para fora e para o lado (nunca para dentro: lá ficam as plantas)
	local lado = Vector3.new(dentro.Z, 0, -dentro.X)
	t:FillBall(pos - dentro * r * 0.3 + lado * r * 0.8 + Vector3.new(0, r * 0.05, 0), r * 0.62, MT.Rock)
	-- (pos fica 1 abaixo da grama: as plantas sobem para o chão)
	local chao = pos + Vector3.new(0, 1, 0)
	macico(pai, chao + dentro * (r + 6), 2.6, 4, if rng:NextNumber() < 0.5 then "branco" else "lilas", rng)
	arbusto(pai, chao + dentro * (r + 4.5) - lado * (r * 0.9), 1, rng)
end

---------------------------------------------------------------------------------------------------------------
-- LUGARES

-- Exedra: pátio redondo de pedra com o banco em meia-lua do lado de fora, a cratera no meio e flores em volta
local function exedra(pai: Instance, centro: Vector3, lado: number, rng: Random)
	local m = modelo(pai, "Exedra")
	local R = 10
	local cf = CFrame.new(centro)
	-- (no chão: a grama fica em centro.Y; os discos são sólidos, para pisar)
	local function chao(nome: string, diametro: number, y: number, cor: Color3)
		Pecas.parte({ Name = nome, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, diametro, diametro), CFrame = cf * CFrame.new(0, y, 0) * VERTICAL, Color = cor, Material = MT.Slate }, m)
	end
	chao("Borda", R * 2 + 1.6, 0.08, Color3.fromRGB(170, 152, 122))
	chao("Piso", R * 2, 0.13, Color3.fromRGB(204, 186, 152))
	enfeite({ Name = "Mosaico", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 7, 7), CFrame = cf * CFrame.new(0, 0.16, 0) * VERTICAL, Color = CREME }, m)
	-- banco em meia-lua, de costas para fora (a abertura olha para a esplanada)
	local n = 7
	for k = 0, n - 1 do
		local a = (k / (n - 1) - 0.5) * math.pi * 1.1
		local dir = Vector3.new(lado * math.cos(a), 0, math.sin(a))
		local p = centro + dir * (R - 1.6)
		local olha = CFrame.lookAt(p, p - dir)
		local largo = (R - 1.6) * math.pi * 1.1 / (n - 1) + 0.25
		-- pé do piso (0,28) até o assento; assento de 0,5; encosto em cima
		caixa(m, "PeBanco", Vector3.new(largo - 0.6, 1.9, 1.4), olha * CFrame.new(0, 0.28 + 0.95, 0), CREME, nil, true)
		caixa(m, "Assento", Vector3.new(largo, 0.5, 2), olha * CFrame.new(0, 2.18 + 0.25, 0), MARMORE, nil, true)
		caixa(m, "Encosto", Vector3.new(largo, 2.2, 0.5), olha * CFrame.new(0, 2.68 + 1.1, 0.9), MARMORE, nil, true)
	end
	cratera(m, centro + Vector3.new(0, 0.31, 0), "misto", rng, 1.8)
	-- atrás do banco: duas árvores floridas e um arco de maciços
	for _, s in LADOS do
		local a = s * 0.62
		local dir = Vector3.new(lado * math.cos(a), 0, math.sin(a))
		Templo.florida(m, centro + dir * (R + 6), rng:NextNumber(19, 23), rng:NextNumber(0, 6), if s < 0 then "rosa" else "lilas")
	end
	for k = 0, 4 do
		local a = (k / 4 - 0.5) * math.pi * 1.25
		local dir = Vector3.new(lado * math.cos(a), 0, math.sin(a))
		macico(m, centro + dir * (R + 2.6), 2.4, 4, if k % 2 == 0 then "branco" else (if k == 1 then "rosa" else "lilas"), rng)
	end
end

-- jardins de um lado da esplanada (lado = -1 oeste, 1 leste)
local function jardimLateral(pai: Instance, lado: number, rng: Random)
	local m = modelo(pai, "JardimLateral")
	local y = GRAMA_BAIXA
	local centro = Vector3.new(lado * 124, y, 266)
	-- caminho da colunata (na direção da fonte) até a exedra; lavanda dos dois lados
	lajes(m, Vector3.new(lado * 75.5, y, 266), Vector3.new(lado * 114, y, 266), 6, rng)
	for _, s in LADOS do
		for x = 92, 108, 8 do
			macico(m, Vector3.new(lado * x, y, 266 + s * 5.6), 1.6, 3, "lilas", rng)
		end
	end
	exedra(m, centro, lado, rng)
	-- dois maciços grandes no gramado, perto da colunata (de dentro da esplanada aparecem entre os ciprestes)
	for _, z in { 238, 300 } do
		macico(m, Vector3.new(lado * 98, y, z), 5, 9, if z < 266 then "rosa" else "branco", rng)
		arbusto(m, Vector3.new(lado * 104, y, z + 6), 1.2, rng)
		arbusto(m, Vector3.new(lado * 93, y, z - 7), 1, rng)
	end
	-- oliveiras de meia altura no fundo dos jardins, longe do eixo (não tapam o templo)
	for _, z in { 222, 312 } do
		Templo.oliveira(m, Vector3.new(lado * rng:NextNumber(138, 150), y, z + rng:NextNumber(-6, 6)), rng:NextNumber(24, 28), rng:NextNumber(0, 6))
	end
end

-- gramado da frente, embaixo do arrimo (o muro que segura o nível do templo, de frente para +Z em z = 178)
local function pedeArrimo(pai: Instance, lado: number, rng: Random)
	local m = modelo(pai, "PeDoArrimo")
	local y = GRAMA_BAIXA
	local muro = 178
	for x = 62, 146, 14 do
		arbusto(m, Vector3.new(lado * (x + rng:NextNumber(-2, 2)), y, muro + 3), rng:NextNumber(0.9, 1.2), rng)
		macico(m, Vector3.new(lado * (x + 7), y, muro + 4.5), 2.4, 4, if (x // 14) % 2 == 0 then "branco" else "rosa", rng)
	end
	for x = 70, 140, 17 do
		trepadeira(m, Vector3.new(lado * (x + rng:NextNumber(-2, 2)), CHAO - 0.4, muro), Vector3.new(0, 0, 1), 10 + rng:NextNumber(-2, 1.5), rng)
	end
	-- moldura da escadaria: uma árvore florida de cada lado, no pé, e flores em volta
	Templo.florida(m, Vector3.new(lado * 64, y, 197), 21, lado, "lilas")
	macico(m, Vector3.new(lado * 64, y, 197), 4.5, 7, "misto", rng)
	rochedo(m, Vector3.new(lado * 140, y - 1, 196), 4.5, Vector3.new(-lado, 0, 0), rng)
end

-- canteiros encostados nas paredes de fora do templo (no nível de cima): arbusto, flores, arbusto...
local function emVoltaDoTemplo(pai: Instance, rng: Random)
	local m = modelo(pai, "Canteiros")
	local y = GRAMA_ALTA
	for _, lado in LADOS do
		for _, faixa in { { 86, 146 }, { -110, -78 } } do
			for z = faixa[1], faixa[2], 12 do
				local x = lado * 85
				if (z // 12) % 2 == 0 then
					arbusto(m, Vector3.new(x, y, z), rng:NextNumber(0.9, 1.15), rng)
				else
					macico(m, Vector3.new(x, y, z), 2.6, 4, if lado < 0 then "rosa" else "lilas", rng)
				end
			end
		end
	end
end

local function fontes(pai: Instance, rng: Random)
	local m = modelo(pai, "VasosDasFontes")
	-- a de Poseidon: quatro crateras nas diagonais da roda de mosaico
	for k = 0, 3 do
		local a = math.pi / 4 + k * math.pi / 2
		cratera(m, Vector3.new(math.cos(a) * 28, BAIXO, 266 + math.sin(a) * 28), if k % 2 == 0 then "rosa" else "lilas", rng)
	end
	-- as duas do pátio: uma cratera de cada lado
	for _, z in { -40, 40 } do
		for _, dx in { -10.5, 10.5 } do
			cratera(m, Vector3.new(-152 + dx, CHAO, z), "branco", rng, 1.8)
		end
	end
end

local function viaSacra(pai: Instance, rng: Random)
	local m = modelo(pai, "FloresDaVia")
	for _, lado in LADOS do
		for z = 376, 416, 20 do
			macico(m, Vector3.new(lado * 29, GRAMA_BAIXA, if lado > 0 and z == 396 then 406 else z), 3, 5, if (z // 20) % 2 == 0 then "lilas" else "branco", rng)
		end
		-- na chegada (perto do arco), palmeiras pequenas e flores
		Templo.palmeira(m, Vector3.new(lado * 32, GRAMA_BAIXA, 352), 16, lado)
		macico(m, Vector3.new(lado * 32, GRAMA_BAIXA, 352), 3.6, 5, "rosa", rng)
	end
end

local function colunata(pai: Instance)
	local m = modelo(pai, "Guirlandas")
	for _, lado in LADOS do
		for _, z in { 226, 266, 306 } do -- uma vão sim, outro não (as bandeiras ficam do lado de dentro)
			guirlanda(m, Vector3.new(lado * 68.4, BAIXO + 17.4, z + 1.4), Vector3.new(lado * 68.4, BAIXO + 17.4, z + 18.6), 2.6)
		end
	end
end

local function palmeiras(pai: Instance, rng: Random)
	local m = modelo(pai, "Palmeiras")
	for _, s in LADOS do
		for k, p in { Vector3.new(196, 0, 14), Vector3.new(204, 0, 24), Vector3.new(198, 0, 30) } do
			Templo.palmeira(m, Vector3.new(p.X, GRAMA_ALTA, s * p.Z), 14 + k * 2, rng:NextNumber(0, 6))
		end
		macico(m, Vector3.new(200, GRAMA_ALTA, s * 22), 5, 7, "misto", rng)
	end
end

-- a beirada dos gramados: rochedos (Terrain) com flores encostadas
local function beiradas(pai: Instance, rng: Random)
	local m = modelo(pai, "Beiradas")
	for _, lado in LADOS do
		for _, z in { -160, -120, 60, 128, 222, 300, 372 } do
			if lado > 0 and z >= 300 then
				continue -- (ali é o Complexo Olímpico)
			end
			local y = if z > 176 then GRAMA_BAIXA else GRAMA_ALTA
			rochedo(m, Vector3.new(lado * rng:NextNumber(229, 234), y - 1, z + rng:NextNumber(-8, 8)), rng:NextNumber(5, 8), Vector3.new(-lado, 0, 0), rng)
		end
	end
end

local TELHA_LONGE = Color3.fromRGB(178, 88, 58)

-- AO LONGE: templos redondos e uma colunata em ruínas no alto das colinas
local function tholos(pai: Instance, x: number, z: number, escala: number)
	local m = modelo(pai, "TemploDistante")
	local chao = Templo.relevo(x, z) - 1
	local e = escala
	local cf = CFrame.new(x, chao, z)
	disco(m, "Base", 3 * e, 22 * e, cf * CFrame.new(0, 1.5 * e, 0), MARMORE)
	local n = 8
	for k = 0, n - 1 do
		local a = k / n * math.pi * 2
		disco(m, "Coluna", 13 * e, 1.6 * e, cf * CFrame.new(math.cos(a) * 9 * e, 9.5 * e, math.sin(a) * 9 * e), MARMORE)
	end
	disco(m, "Friso", 2.2 * e, 21 * e, cf * CFrame.new(0, 17 * e, 0), CREME)
	local cupula = enfeite({ Name = "Cupula", Size = Vector3.new(20, 12, 20) * e, CFrame = cf * CFrame.new(0, 18.4 * e, 0), Color = TELHA_LONGE, Material = MT.SmoothPlastic }, m)
	local forma = Instance.new("SpecialMesh")
	forma.MeshType = Enum.MeshType.Sphere
	forma.Parent = cupula
	disco(m, "Cella", 12 * e, 12 * e, cf * CFrame.new(0, 9 * e, 0), Color3.fromRGB(214, 166, 104))
end

local function ruina(pai: Instance, x: number, z: number, giro: number)
	local m = modelo(pai, "RuinaDistante")
	local chao = Templo.relevo(x, z) - 1
	local cf = CFrame.new(x, chao, z) * CFrame.Angles(0, giro, 0)
	caixa(m, "Base", Vector3.new(44, 2.6, 10), cf * CFrame.new(0, 1.3, 0), CREME)
	for k, alto in { 16, 16, 11, 16, 7 } do
		disco(m, "Coluna", alto, 2, cf * CFrame.new(-18 + (k - 1) * 9, 2.6 + alto / 2, 0), MARMORE)
	end
	caixa(m, "Viga", Vector3.new(21, 2.4, 3), cf * CFrame.new(-13.5, 19.8, 0), MARMORE)
	caixa(m, "Pedaco", Vector3.new(7, 2.4, 3), cf * CFrame.new(6, 3.8, 3) * CFrame.Angles(0, 0.3, 0.1), MARMORE)
end

local function paisagem(pai: Instance)
	local m = modelo(pai, "Paisagem")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- (vista de longe: sempre carregada)
	-- (as posições estão em Templo.DISTANTES: lá o bosque abre clareira em volta)
	local d = Templo.DISTANTES
	tholos(m, d[1].X, d[1].Z, 1.7) -- atrás do mirante, de frente para quem olha as montanhas
	tholos(m, d[2].X, d[2].Z, 1.4)
	tholos(m, d[3].X, d[3].Z, 1.5)
	ruina(m, d[4].X, d[4].Z, 0.25)
	ruina(m, d[5].X, d[5].Z, 1.4)
end

function Jardins.construir(mapa: Model)
	local m = modelo(mapa, "Jardins")
	local rng = Random.new(42)
	for _, lado in LADOS do
		jardimLateral(m, lado, rng)
		pedeArrimo(m, lado, rng)
	end
	emVoltaDoTemplo(m, rng)
	fontes(m, rng)
	viaSacra(m, rng)
	colunata(m)
	palmeiras(m, rng)
	beiradas(m, rng)
	paisagem(m)
end

return Jardins
