--!strict
-- Cenário da academia (só decoração; os aparelhos de treinar ficam em src/server/Academia.luau):
-- jardim com a oliveira do meio (as folhas caem em src/client/folhas.client.luau), escada para o mezanino,
-- recepção, esteiras, o pedestal do supino de ouro e os enfeites pequenos (vasos, bancos, armários...).
-- Para ficar leve: enfeite não colide, não recebe clique nem toque, e peça pequena não faz sombra (Pecas.enfeite).

local GeometryService = game:GetService("GeometryService")
local Pecas = require(script.Parent:WaitForChild("Pecas"))

local CHAO, W, D, ALTURA = Pecas.CHAO, Pecas.W, Pecas.D, Pecas.ALTURA
local CORES = Pecas.CORES
local VERTICAL = Pecas.VERTICAL
local M = Enum.Material
local LADOS = { -1, 1 }
local ESCURO = Color3.fromRGB(34, 31, 29)
local FOLHAS = { CORES.oliva, Color3.fromRGB(112, 130, 68), Color3.fromRGB(80, 98, 50), Color3.fromRGB(128, 136, 70) }

local Ambiente = {}

-- caixa: enfeite, ou peça normal (colide) com "solida"
local function caixa(pai: Instance, nome: string, tamanho: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?, solida: boolean?): Part
	local props: { [string]: any } = { Name = nome, Size = tamanho, CFrame = cf, Color = cor, Material = material or M.SmoothPlastic }
	return if solida then Pecas.parte(props, pai) else Pecas.enfeite(props, pai)
end

-- cilindro com o eixo no X do cf (cf * VERTICAL para ficar em pé)
local function cilindro(pai: Instance, nome: string, comprimento: number, diametro: number, cf: CFrame, cor: Color3, material: Enum.Material?, solida: boolean?): Part
	local p = caixa(pai, nome, Vector3.new(comprimento, diametro, diametro), cf, cor, material, solida)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function emPe(pos: Vector3): CFrame
	return CFrame.new(pos) * VERTICAL
end

local function bola(pai: Instance, nome: string, diametro: number, pos: Vector3, cor: Color3, material: Enum.Material?): Part
	local p = caixa(pai, nome, Vector3.one * diametro, CFrame.new(pos), cor, material)
	p.Shape = Enum.PartType.Ball
	return p
end

local function modelo(pai: Instance, nome: string): Model
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = pai
	return m
end

-- peça comprida (galho, corrimão inclinado, cabo) de um ponto a outro
local function ligar(pai: Instance, nome: string, de: Vector3, ate: Vector3, grossura: number, cor: Color3, material: Enum.Material?, solida: boolean?): Part
	return caixa(pai, nome, Vector3.new(grossura, grossura, (ate - de).Magnitude), CFrame.lookAt((de + ate) / 2, ate), cor, material, solida)
end

local function luz(pai: Instance, pos: Vector3, alcance: number, brilho: number, cor: Color3)
	local p = caixa(pai, "Lampada", Vector3.new(1.4, 0.12, 1.4), CFrame.new(pos), Color3.fromRGB(255, 205, 140), M.Neon)
	local l = Instance.new("PointLight")
	l.Range = alcance
	l.Brightness = brilho
	l.Color = cor
	l.Shadows = false
	l.Parent = p
end

-- Vaso de terracota com folhagem
local function vaso(pai: Instance, pos: Vector3, t: number?)
	local s = t or 1
	local m = modelo(pai, "Vaso")
	cilindro(m, "Vaso", 1.6 * s, 1.5 * s, emPe(pos + Vector3.new(0, 0.8 * s, 0)), CORES.pisoBorda, M.Slate, s >= 1)
	cilindro(m, "Borda", 0.22 * s, 1.8 * s, emPe(pos + Vector3.new(0, 1.6 * s, 0)), CORES.ouro, M.Metal)
	for i, d in { Vector3.new(0, 2.5, 0), Vector3.new(0.5, 2.1, 0.35), Vector3.new(-0.5, 2.2, -0.3), Vector3.new(0.1, 2.0, -0.6) } do
		bola(m, "Folhagem", (if i == 1 then 1.9 else 1.2) * s, pos + d * s, FOLHAS[i], M.Grass)
	end
end

-- Banco de mármore (cf no chão, comprido no X)
local function bancoPedra(pai: Instance, cf: CFrame)
	local m = modelo(pai, "BancoPedra")
	caixa(m, "Assento", Vector3.new(5, 0.5, 1.6), cf * CFrame.new(0, 1.55, 0), CORES.coluna, M.Marble, true)
	caixa(m, "Friso", Vector3.new(5.04, 0.1, 1.64), cf * CFrame.new(0, 1.35, 0), CORES.ouro, M.Metal)
	for _, dx in { -1.8, 1.8 } do
		caixa(m, "Pe", Vector3.new(0.8, 1.3, 1.3), cf * CFrame.new(dx, 0.65, 0), CORES.parede, M.Marble, true)
	end
end

-- Anilha deitada no eixo X (para enfeite): disco de ferro com o miolo de bronze
local function anilha(pai: Instance, cf: CFrame, diametro: number)
	cilindro(pai, "Anilha", 0.25, diametro, cf, CORES.anilha, M.Metal)
	cilindro(pai, "Miolo", 0.29, math.max(diametro * 0.3, 0.4), cf, CORES.cromado, M.Metal)
end

---------------------------------------------------------------------------------------------------------------
-- Jardim do meio, embaixo da abertura do teto: canteiro redondo e uma oliveira grande. "AreaFolhas" diz para a
-- tela de cada jogador de onde as folhas caem (atributos Raio e Chao).
local function jardim(pai: Instance, centro: Vector3)
	local m = modelo(pai, "Jardim")
	local raio = 11.5
	for k, r in { 16.5, 15.6 } do
		cilindro(m, "Mosaico", 0.05 + k * 0.01, r * 2, emPe(centro + Vector3.new(0, 0.02, 0)), if k == 1 then CORES.pisoBorda else CORES.piso, M.Marble)
	end
	local topo = centro.Y + 1.2
	cilindro(m, "Canteiro", 1.2, raio * 2, emPe(centro + Vector3.new(0, 0.6, 0)), CORES.coluna, M.Marble, true)
	cilindro(m, "FrisoCanteiro", 0.15, raio * 2 + 0.1, emPe(centro + Vector3.new(0, 0.85, 0)), CORES.ouro, M.Metal)
	cilindro(m, "Grama", 0.3, raio * 2 - 1, CFrame.new(centro.X, topo, centro.Z) * VERTICAL, Color3.fromRGB(92, 122, 58), M.Grass)
	local n = 16
	for i = 0, n - 1 do
		local cf = CFrame.new(centro.X, topo + 0.25, centro.Z) * CFrame.Angles(0, i / n * math.pi * 2, 0) * CFrame.new(0, 0, raio - 0.4)
		caixa(m, "BordaCanteiro", Vector3.new(2 * raio * math.sin(math.pi / n) + 0.15, 0.5, 0.8), cf, CORES.coluna, M.Marble, true)
	end

	-- oliveira: tronco torto em dois pedaços, raízes, galhos e a copa de várias bolas
	local base = Vector3.new(centro.X, topo + 0.15, centro.Z)
	local casca = Color3.fromRGB(92, 74, 56)
	local p1, p2 = base + Vector3.new(0.7, 5, 0.3), base + Vector3.new(-0.3, 9, -0.2)
	ligar(m, "Tronco", base - Vector3.new(0, 0.3, 0), p1, 2.2, casca, M.Wood, true)
	ligar(m, "Tronco", p1, p2, 1.7, casca, M.Wood, true)
	for k = 0, 4 do
		local a = k / 5 * math.pi * 2 + 0.4
		ligar(m, "Raiz", base + Vector3.new(0, 0.5, 0), base + Vector3.new(math.cos(a) * 2.4, -0.1, math.sin(a) * 2.4), 0.7, casca, M.Wood)
	end
	local copa = {
		{ Vector3.new(4.5, 12.5, 1), 6.5 },
		{ Vector3.new(-4, 12, 2.5), 6 },
		{ Vector3.new(1, 13.5, -4.5), 6 },
		{ Vector3.new(-2.5, 13, -3.5), 5.5 },
		{ Vector3.new(0.5, 15, 3), 6 },
		{ Vector3.new(0, 15.5, 0), 7.5 },
		{ Vector3.new(3.5, 9, -2.5), 4.5 },
		{ Vector3.new(-5.5, 10.5, -1), 4.5 },
		{ Vector3.new(5.5, 11, 4), 4.5 },
		{ Vector3.new(-1, 17.5, -0.5), 5 },
		{ Vector3.new(-3.5, 15.5, 4), 4.5 },
		{ Vector3.new(4, 15.5, -2), 4.5 },
	}
	for i, c in copa do
		local ponta = base + c[1]
		if i <= 6 then
			ligar(m, "Galho", p2, ponta - (ponta - p2).Unit * 1.5, 0.8, casca, M.Wood)
		elseif i <= 9 then
			ligar(m, "Galho", p1, ponta, 0.55, casca, M.Wood)
		end
		local folha = bola(m, "Copa", c[2], ponta, FOLHAS[(i - 1) % #FOLHAS + 1], M.Grass)
		folha.CastShadow = true
	end
	-- arbustos e folhas caídas na grama
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2 + 0.2
		local r = 8.6 + (k % 3) * 0.5
		local pos = base + Vector3.new(math.cos(a) * r, 0.5, math.sin(a) * r)
		bola(m, "Arbusto", 1.6 + (k % 2) * 0.4, pos, FOLHAS[k % #FOLHAS + 1], M.Grass)
	end
	for k = 0, 13 do
		local a, r = k * 2.4, 2.5 + (k * 1.7) % 5.5
		caixa(m, "FolhaCaida", Vector3.new(0.45, 0.05, 0.28), CFrame.new(base + Vector3.new(math.cos(a) * r, 0.05, math.sin(a) * r)) * CFrame.Angles(0, k * 1.1, 0), FOLHAS[k % #FOLHAS + 1]:Lerp(Color3.fromRGB(170, 150, 80), (k % 3) / 3))
	end
	local area = caixa(m, "AreaFolhas", Vector3.new(14, 1, 14), CFrame.new(base + Vector3.new(0, 11, 0)), Color3.new(), nil)
	area.Transparency = 1
	area:SetAttribute("Raio", 7.5)
	area:SetAttribute("Chao", base.Y)

	-- bancos de mármore em volta, com uma toalha esquecida
	for k = 0, 3 do
		local cf = CFrame.new(centro) * CFrame.Angles(0, math.pi / 4 + k * math.pi / 2, 0) * CFrame.new(0, 0, 24.5) -- fora do anel do tapete (até 20.75)
		bancoPedra(m, cf)
		if k == 2 then
			Pecas.toalha(m, cf * CFrame.new(-1.4, 1.87, 0) * CFrame.Angles(0, 0.3, 0))
		end
	end
end

---------------------------------------------------------------------------------------------------------------
-- Escada de mármore no canto da frente à esquerda subindo para um mezanino (espaço livre para aparelhos
-- futuros). Embaixo do mezanino ficam os armários e as toalhas.
local MEZ = { x1 = -(W - 1), x2 = -92, z1 = 56, z2 = D - 1, altura = 12 }
local ESCADA = { x = -100, largura = 6, degraus = 12, piso = 2.5 }

local function mezanino(pai: Instance)
	local m = modelo(pai, "Mezanino")
	local y = CHAO + MEZ.altura
	local cx, cz = (MEZ.x1 + MEZ.x2) / 2, (MEZ.z1 + MEZ.z2) / 2
	local lx, lz = MEZ.x2 - MEZ.x1, MEZ.z2 - MEZ.z1
	caixa(m, "PisoMezanino", Vector3.new(lx, 1, lz), CFrame.new(cx, y - 0.5, cz), CORES.madeira, M.WoodPlanks, true)
	-- borda de mármore com friso dourado nos dois lados abertos
	caixa(m, "BordaMezanino", Vector3.new(0.6, 1.6, lz), CFrame.new(MEZ.x2 + 0.3, y - 0.7, cz), CORES.coluna, M.Marble, true)
	caixa(m, "BordaMezanino", Vector3.new(lx + 0.6, 1.6, 0.6), CFrame.new(cx + 0.3, y - 0.7, MEZ.z1 - 0.3), CORES.coluna, M.Marble, true)
	caixa(m, "Friso", Vector3.new(0.64, 0.15, lz), CFrame.new(MEZ.x2 + 0.3, y - 1.2, cz), CORES.ouro, M.Metal)
	caixa(m, "Friso", Vector3.new(lx + 0.64, 0.15, 0.64), CFrame.new(cx + 0.3, y - 1.2, MEZ.z1 - 0.3), CORES.ouro, M.Metal)
	-- pilares embaixo
	for _, p in { Vector3.new(MEZ.x2 + 0.3, 0, MEZ.z1 - 0.3), Vector3.new(MEZ.x2 + 0.3, 0, 75), Vector3.new(-110, 0, MEZ.z1 - 0.3) } do
		caixa(m, "Pilar", Vector3.new(1.4, MEZ.altura - 1.5, 1.4), CFrame.new(p.X, CHAO + (MEZ.altura - 1.5) / 2, p.Z), CORES.coluna, M.Marble, true)
		caixa(m, "CapitelPilar", Vector3.new(1.8, 0.3, 1.8), CFrame.new(p.X, CHAO + MEZ.altura - 1.6, p.Z), CORES.ouro, M.Metal)
	end
	-- guarda-corpo: balaústres, corrimão de bronze e uma parede invisível (ninguém cai pelo vão)
	local function grade(de: Vector3, ate: Vector3)
		local dir = (ate - de)
		local n = math.floor(dir.Magnitude / 1.6)
		for i = 0, n do
			cilindro(m, "Balaustre", 3, 0.35, emPe(de + dir * (i / n) + Vector3.new(0, 1.5, 0)), CORES.coluna, M.Marble)
		end
		ligar(m, "Corrimao", de + Vector3.new(0, 3.1, 0), ate + Vector3.new(0, 3.1, 0), 0.35, CORES.cromado, M.Metal)
		local parede = ligar(m, "GradeInvisivel", de + Vector3.new(0, 2, 0), ate + Vector3.new(0, 2, 0), 0.4, Color3.new(), nil, true)
		parede.Size = Vector3.new(0.4, 4, parede.Size.Z)
		parede.Transparency = 1
	end
	local yb = y
	local x2 = MEZ.x2 + 0.3
	grade(Vector3.new(x2, yb, MEZ.z1 - 0.3), Vector3.new(x2, yb, MEZ.z2 - 0.5))
	grade(Vector3.new(MEZ.x1 + 0.5, yb, MEZ.z1 - 0.3), Vector3.new(ESCADA.x - ESCADA.largura / 2 - 0.4, yb, MEZ.z1 - 0.3))
	grade(Vector3.new(ESCADA.x + ESCADA.largura / 2 + 0.4, yb, MEZ.z1 - 0.3), Vector3.new(x2, yb, MEZ.z1 - 0.3))

	-- escada: degraus maciços (sobem para +Z), com quina dourada, laterais em cunha e corrimão
	local z0 = MEZ.z1 - ESCADA.degraus * ESCADA.piso
	for k = 1, ESCADA.degraus do
		local zc = z0 + (k - 0.5) * ESCADA.piso
		caixa(m, "Degrau", Vector3.new(ESCADA.largura, k, ESCADA.piso), CFrame.new(ESCADA.x, CHAO + k / 2, zc), CORES.coluna, M.Marble, true)
		caixa(m, "Quina", Vector3.new(ESCADA.largura, 0.08, 0.18), CFrame.new(ESCADA.x, CHAO + k + 0.02, zc - ESCADA.piso / 2 + 0.09), CORES.ouro, M.Metal)
	end
	local comprimento = ESCADA.degraus * ESCADA.piso
	for _, lado in LADOS do
		local x = ESCADA.x + lado * (ESCADA.largura / 2 + 0.3)
		local cunha = Pecas.cunha({ Name = "LateralEscada", Size = Vector3.new(0.6, MEZ.altura, comprimento), CFrame = CFrame.new(x, CHAO + MEZ.altura / 2, z0 + comprimento / 2), Color = CORES.parede, Material = M.Marble }, m)
		cunha.CanQuery = false
		local de, ate = Vector3.new(x, CHAO + 3.4, z0 + 0.6), Vector3.new(x, CHAO + MEZ.altura + 3.1, MEZ.z1 - 0.3)
		ligar(m, "Corrimao", de, ate, 0.3, CORES.cromado, M.Metal)
		for k = 1, ESCADA.degraus, 2 do
			local zc = z0 + (k - 0.5) * ESCADA.piso
			local topo = de:Lerp(ate, (zc - de.Z) / (ate.Z - de.Z)).Y
			local baseY = CHAO + k * MEZ.altura / ESCADA.degraus
			cilindro(m, "Balaustre", topo - baseY, 0.28, emPe(Vector3.new(x, (topo + baseY) / 2, zc)), CORES.cromado, M.Metal)
		end
		cilindro(m, "Pilarete", 3.6, 0.6, emPe(Vector3.new(x, CHAO + 1.8, z0 + 0.4)), CORES.coluna, M.Marble, true)
		cilindro(m, "TampaPilarete", 0.2, 0.8, emPe(Vector3.new(x, CHAO + 3.7, z0 + 0.4)), CORES.ouro, M.Metal)
	end

	-- em cima: bancos e vasos (o resto do mezanino fica livre para aparelhos novos)
	bancoPedra(m, CFrame.new(-125, y, 70) * CFrame.Angles(0, math.pi / 2, 0))
	bancoPedra(m, CFrame.new(-125, y, 82) * CFrame.Angles(0, math.pi / 2, 0))
	for _, p in { Vector3.new(-127, y, 59), Vector3.new(-95, y, 92), Vector3.new(-127, y, 92) } do
		vaso(m, p)
	end
	-- embaixo: armários, banco do vestiário, prateleira de toalhas e luz
	local zArm = D - 1.7
	for i = 0, 10 do
		local x = -127 + i * 2
		caixa(m, "Armario", Vector3.new(1.9, 7, 1.4), CFrame.new(x, CHAO + 3.5, zArm), if i % 2 == 0 then CORES.madeira else CORES.madeiraEscura, M.Wood, true)
		caixa(m, "Respiro", Vector3.new(1.1, 0.5, 0.05), CFrame.new(x, CHAO + 6.2, zArm - 0.72), ESCURO)
		caixa(m, "Puxador", Vector3.new(0.1, 0.7, 0.1), CFrame.new(x + 0.6, CHAO + 3.6, zArm - 0.75), CORES.ouro, M.Metal)
	end
	caixa(m, "TopoArmarios", Vector3.new(22.6, 0.4, 1.7), CFrame.new(-117, CHAO + 7.2, zArm), CORES.coluna, M.Marble)
	caixa(m, "BancoVestiario", Vector3.new(9, 0.4, 1.4), CFrame.new(-117, CHAO + 1.5, D - 6), CORES.madeira, M.Wood, true)
	for _, dx in { -3.5, 3.5 } do
		caixa(m, "PeBanco", Vector3.new(0.4, 1.3, 1.2), CFrame.new(-117 + dx, CHAO + 0.65, D - 6), CORES.metal, M.Metal, true)
	end
	Pecas.toalha(m, CFrame.new(-114, CHAO + 1.77, D - 6) * CFrame.Angles(0, 0.2, 0), CORES.pisoBorda)
	caixa(m, "FundoPrateleira", Vector3.new(4, 5, 0.2), CFrame.new(-102, CHAO + 2.5, D - 1.1), CORES.madeiraEscura, M.Wood, true)
	for nivel = 0, 2 do
		caixa(m, "Prateleira", Vector3.new(4, 0.12, 1.4), CFrame.new(-102, CHAO + 1.05 + nivel * 1.5, D - 1.8), CORES.madeira, M.Wood, true)
		for i = 0, 2 do
			for j = 0, nivel % 2 + 1 do
				Pecas.toalha(m, CFrame.new(-103.3 + i * 1.3, CHAO + 1.18 + nivel * 1.5 + j * 0.15, D - 1.9) * CFrame.Angles(0, math.pi / 2, 0), if (i + nivel) % 2 == 0 then Color3.fromRGB(240, 236, 226) else CORES.pisoBorda)
			end
		end
	end
	luz(m, Vector3.new(-115, y - 1.1, 72), 18, 1.2, Color3.fromRGB(255, 200, 140))
	luz(m, Vector3.new(-112, y - 1.1, 88), 18, 1.2, Color3.fromRGB(255, 200, 140))
end

---------------------------------------------------------------------------------------------------------------
-- Recepção (vazia por enquanto): balcão em L de mármore, cadeira, computador, campainha, livro de visitas e
-- uma estante com troféus atrás.
local function recepcao(pai: Instance, cx: number, cz: number)
	local m = modelo(pai, "Recepcao")
	local yTampo = CHAO + 3.53
	-- balcão em L: a frente comprida olha para o caminho da porta (-X), a ponta curta para a porta (+Z)
	caixa(m, "Balcao", Vector3.new(1.4, 3.4, 10), CFrame.new(cx - 3, CHAO + 1.7, cz), CORES.coluna, M.Marble, true)
	caixa(m, "Balcao", Vector3.new(6, 3.4, 1.4), CFrame.new(cx + 0.7, CHAO + 1.7, cz + 4.3), CORES.coluna, M.Marble, true)
	caixa(m, "Tampo", Vector3.new(2, 0.25, 10.4), CFrame.new(cx - 3, yTampo, cz), CORES.pisoBorda, M.Slate, true)
	caixa(m, "Tampo", Vector3.new(5.8, 0.25, 2), CFrame.new(cx + 0.9, yTampo, cz + 4.3), CORES.pisoBorda, M.Slate, true)
	caixa(m, "Friso", Vector3.new(1.46, 0.15, 10.06), CFrame.new(cx - 3, CHAO + 3.0, cz), CORES.ouro, M.Metal)
	caixa(m, "Friso", Vector3.new(6.06, 0.15, 1.46), CFrame.new(cx + 0.7, CHAO + 3.0, cz + 4.3), CORES.ouro, M.Metal)
	caixa(m, "Rodape", Vector3.new(1.46, 0.4, 10.06), CFrame.new(cx - 3, CHAO + 0.2, cz), CORES.madeiraEscura, M.Wood)
	caixa(m, "Rodape", Vector3.new(6.06, 0.4, 1.46), CFrame.new(cx + 0.7, CHAO + 0.2, cz + 4.3), CORES.madeiraEscura, M.Wood)
	local placa = caixa(m, "Placa", Vector3.new(0.08, 1.2, 5.5), CFrame.new(cx - 3.74, CHAO + 1.9, cz), ESCURO, M.Marble)
	Pecas.texto(placa, Enum.NormalId.Left, "RECEPÇÃO", CORES.ouro)
	local placa2 = caixa(m, "Placa", Vector3.new(4.2, 0.9, 0.08), CFrame.new(cx + 0.9, CHAO + 1.9, cz + 5.04), ESCURO, M.Marble)
	Pecas.texto(placa2, Enum.NormalId.Back, "BEM-VINDO", CORES.ouro)
	-- em cima do balcão
	caixa(m, "PeMonitor", Vector3.new(0.5, 0.6, 0.5), CFrame.new(cx - 2.6, yTampo + 0.42, cz - 1.5), ESCURO, M.Metal)
	local tela = caixa(m, "Monitor", Vector3.new(0.12, 1.1, 1.8), CFrame.new(cx - 2.7, yTampo + 1.2, cz - 1.5), ESCURO, M.Metal)
	caixa(m, "Tela", Vector3.new(0.02, 0.95, 1.65), tela.CFrame * CFrame.new(0.07, 0, 0), Color3.fromRGB(40, 70, 75), M.Glass)
	caixa(m, "Teclado", Vector3.new(0.6, 0.06, 1.5), CFrame.new(cx - 2.25, yTampo + 0.15, cz - 1.5), ESCURO)
	caixa(m, "Livro", Vector3.new(0.9, 0.08, 1.4), CFrame.new(cx - 3.3, yTampo + 0.16, cz + 3.1) * CFrame.Angles(0, 0.15, 0), Color3.fromRGB(245, 238, 220))
	caixa(m, "Lombada", Vector3.new(0.95, 0.06, 0.08), CFrame.new(cx - 3.3, yTampo + 0.2, cz + 3.1) * CFrame.Angles(0, 0.15, 0), CORES.pisoBorda)
	vaso(m, Vector3.new(cx + 3, yTampo + 0.12, cz + 4.3), 0.35)
	-- a recepcionista fica aqui atrás do balcão, olhando para quem chega (src/server/Economia.luau)
	local lugar = caixa(m, "LugarRecepcionista", Vector3.new(1, 1, 1), CFrame.lookAt(Vector3.new(cx - 0.9, CHAO + 0.5, cz), Vector3.new(cx - 10, CHAO + 0.5, cz)), Color3.new(), nil)
	lugar.Transparency = 1
	lugar.CanCollide = false
	lugar.CanQuery = false
	-- estante com troféus e toalhas
	local xe = cx + 4.5
	caixa(m, "FundoEstante", Vector3.new(0.2, 6, 6), CFrame.new(xe + 0.5, CHAO + 3, cz - 1), CORES.madeiraEscura, M.Wood, true)
	for _, dz in { -3.9, 1.9 } do
		caixa(m, "LadoEstante", Vector3.new(1.2, 6, 0.2), CFrame.new(xe, CHAO + 3, cz + dz), CORES.madeiraEscura, M.Wood, true)
	end
	for nivel, y in { 0.15, 2, 3.85, 5.9 } do
		caixa(m, "Prateleira", Vector3.new(1.2, 0.15, 6), CFrame.new(xe, CHAO + y, cz - 1), CORES.madeira, M.Wood, true)
		if nivel == 2 or nivel == 3 then
			for i = 0, 2 do
				local p = Vector3.new(xe, CHAO + y + 0.07, cz - 3 + i * 2)
				local s = if i == 1 then 1.25 else 1
				caixa(m, "BaseTrofeu", Vector3.new(0.5, 0.35, 0.5) * s, CFrame.new(p + Vector3.new(0, 0.17 * s, 0)), ESCURO, M.Marble)
				cilindro(m, "HasteTrofeu", 0.4 * s, 0.14, emPe(p + Vector3.new(0, 0.55 * s, 0)), CORES.ouro, M.Metal)
				cilindro(m, "Taca", 0.55 * s, 0.6 * s, emPe(p + Vector3.new(0, 1.0 * s, 0)), CORES.ouro, M.Metal).Reflectance = 0.2
			end
		elseif nivel == 1 then
			for i = 0, 3 do
				Pecas.toalha(m, CFrame.new(xe, CHAO + 0.3 + (i % 2) * 0.15, cz - 3.2 + math.floor(i / 2) * 1.6 + (i % 2) * 0.05) * CFrame.Angles(0, math.pi / 2, 0))
			end
		end
	end
	-- tapete na frente do balcão
	caixa(m, "Tapete", Vector3.new(5, 0.04, 9), CFrame.new(cx - 7, CHAO + 0.025, cz), Color3.fromRGB(120, 40, 34), M.Fabric)
	caixa(m, "BordaTapete", Vector3.new(5.4, 0.03, 9.4), CFrame.new(cx - 7, CHAO + 0.015, cz), CORES.ouro, M.Fabric)
	Pecas.luminaria(m, Vector3.new(cx - 1.5, CHAO + 12, cz), 20)
end

---------------------------------------------------------------------------------------------------------------
-- Esteira: cf no chão, quem corre olha para -Z (o painel fica em -Z). Academia.construir faz dela um aparelho
-- (Base = onde ele fica, Lona = a peça do aparelho). As faixas da lona andam para trás na tela de cada jogador
-- enquanto alguém corre (barra.client). Devolve o modelo, a lona e a base.
function Ambiente.esteira(pai: Instance, nome: string, cf: CFrame, k: number): (Model, BasePart, BasePart)
	local m = modelo(pai, nome)
	local base = caixa(m, "Base", Vector3.new(3, 0.5, 7), cf * CFrame.new(0, 0.3, 0), ESCURO, M.Metal, true)
	local lona = caixa(m, "Lona", Vector3.new(2.3, 0.06, 6.4), cf * CFrame.new(0, 0.57, 0.1), Color3.fromRGB(22, 22, 22), M.Fabric)
	local faixas = Instance.new("Folder")
	faixas.Name = "Faixas"
	faixas.Parent = m
	for f = 1, 8 do
		caixa(faixas, "Faixa" .. f, Vector3.new(2.2, 0.01, 0.1), cf * CFrame.new(0, 0.605, 0.1 - 3.2 + (f - 0.5) * 0.8), Color3.fromRGB(48, 48, 48), M.Fabric)
	end
	cilindro(m, "Rolo", 3.02, 0.45, cf * CFrame.new(0, 0.35, 3.45), CORES.metal, M.Metal)
	caixa(m, "Motor", Vector3.new(3, 0.8, 1.1), cf * CFrame.new(0, 0.5, -3.9), CORES.metal, M.Metal, true)
	caixa(m, "FrisoMotor", Vector3.new(3.04, 0.1, 1.14), cf * CFrame.new(0, 0.75, -3.9), CORES.ouro, M.Metal)
	for _, s in LADOS do
		caixa(m, "Trilho", Vector3.new(0.32, 0.1, 6.6), cf * CFrame.new(s * 1.33, 0.58, 0.1), CORES.cromado, M.Metal)
		caixa(m, "Haste", Vector3.new(0.25, 3.9, 0.35), cf * CFrame.new(s * 1.3, 2.6, -3.7) * CFrame.Angles(math.rad(-8), 0, 0), CORES.metal, M.Metal, true)
		cilindro(m, "Corrimao", 2.4, 0.2, cf * CFrame.new(s * 1.38, 3.9, -2.4) * CFrame.Angles(0, math.pi / 2, 0), CORES.cromado, M.Metal)
		cilindro(m, "Manopla", 0.9, 0.27, cf * CFrame.new(s * 1.38, 3.9, -1.7) * CFrame.Angles(0, math.pi / 2, 0), ESCURO, M.Fabric)
	end
	local painel = caixa(m, "Painel", Vector3.new(3.1, 1.1, 0.5), cf * CFrame.new(0, 4.55, -3.95) * CFrame.Angles(math.rad(-30), 0, 0), CORES.metal, M.Metal, true)
	caixa(m, "Tela", Vector3.new(1.5, 0.6, 0.05), painel.CFrame * CFrame.new(0, 0.12, 0.26), Color3.fromRGB(45, 120, 105), M.Neon)
	for i, cor in { Color3.fromRGB(200, 60, 50), Color3.fromRGB(80, 170, 90), CORES.ouro } do
		caixa(m, "Botao", Vector3.new(0.22, 0.12, 0.05), painel.CFrame * CFrame.new(-0.4 + (i - 1) * 0.4, -0.35, 0.26), cor)
	end
	if k % 4 == 1 then
		Pecas.toalha(m, cf * CFrame.new(-1.38, 4.02, -2.6) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, 0.1))
	end
	return m, lona, base
end

-- Tatame de academia: placas de borracha preta de 4x4 studs, as emendas um pouco mais claras e algumas
-- placas num tom levemente diferente (como as de verdade, que desbotam desiguais)
local PLACA = 4
local function tatame(pai: Instance, centro: Vector3, lx: number, lz: number)
	local m = modelo(pai, "Tatame")
	caixa(m, "PisoBorracha", Vector3.new(lx, 0.04, lz), CFrame.new(centro + Vector3.new(0, 0.02, 0)), CORES.borracha, M.Rubber)
	local emenda = Color3.fromRGB(58, 58, 62)
	for x = -lx / 2 + PLACA, lx / 2 - 0.1, PLACA do
		caixa(m, "Emenda", Vector3.new(0.08, 0.01, lz), CFrame.new(centro + Vector3.new(x, 0.045, 0)), emenda, M.Rubber)
	end
	for z = -lz / 2 + PLACA, lz / 2 - 0.1, PLACA do
		caixa(m, "Emenda", Vector3.new(lx, 0.01, 0.08), CFrame.new(centro + Vector3.new(0, 0.045, z)), emenda, M.Rubber)
	end
	-- umas placas mais gastas, espalhadas sem padrão
	local aleatorio = Random.new(math.floor(centro.X * 7 + centro.Z))
	local nx, nz = math.floor(lx / PLACA), math.floor(lz / PLACA)
	for _ = 1, math.floor(nx * nz / 9) do
		local i, k = aleatorio:NextInteger(0, nx - 1), aleatorio:NextInteger(0, nz - 1)
		local p = centro + Vector3.new(-lx / 2 + (i + 0.5) * PLACA, 0.043, -lz / 2 + (k + 0.5) * PLACA)
		caixa(m, "PlacaGasta", Vector3.new(PLACA - 0.1, 0.005, PLACA - 0.1), CFrame.new(p), Color3.fromRGB(40, 40, 44), M.Rubber)
	end
end

local function areaCardio(pai: Instance)
	local m = modelo(pai, "Cardio")
	tatame(m, Vector3.new(76, CHAO, 50), 74, 34)
	-- as 14 esteiras (Ambiente.esteira) são aparelhos: quem monta é Academia.construir
	for _, x in { 51, 76, 101 } do
		Pecas.luminaria(m, Vector3.new(x, CHAO + 13, 50), 22)
	end
end

---------------------------------------------------------------------------------------------------------------
-- Pedestal redondo do supino de ouro (no nicho do fundo). Devolve a altura do topo (onde o supino fica).
function Ambiente.pedestal(pai: Instance, centro: Vector3): number
	local m = modelo(pai, "Pedestal")
	cilindro(m, "Degrau", 0.6, 15, emPe(centro + Vector3.new(0, 0.3, 0)), CORES.coluna, M.Marble, true)
	cilindro(m, "Topo", 0.6, 12.4, emPe(centro + Vector3.new(0, 0.9, 0)), CORES.parede, M.Marble, true)
	cilindro(m, "Friso", 0.1, 15.08, emPe(centro + Vector3.new(0, 0.5, 0)), CORES.ouro, M.Metal)
	cilindro(m, "Friso", 0.1, 12.48, emPe(centro + Vector3.new(0, 1.1, 0)), CORES.ouro, M.Metal)
	-- a placa num suporte de mármore de cada lado do tapete principal (que chega até aqui: tapetePrincipal)
	for _, lado in LADOS do
		local p = centro + Vector3.new(lado * 5.8, 0, 9)
		caixa(m, "Suporte", Vector3.new(1, 2.6, 1), CFrame.new(p + Vector3.new(0, 1.3, 0)), CORES.coluna, M.Marble, true)
		local placa = caixa(m, "Placa", Vector3.new(2.4, 1.3, 0.12), CFrame.new(p + Vector3.new(0, 2.95, 0)) * CFrame.Angles(math.rad(-35), 0, 0), ESCURO, M.Marble)
		Pecas.texto(placa, Enum.NormalId.Back, if lado == -1 then "SUPINO" else "DE OURO", CORES.dourado)
	end
	-- luz de cima (holofote) e brilhinhos subindo do pedestal
	local holofote = caixa(m, "Holofote", Vector3.new(1.5, 0.3, 1.5), CFrame.new(centro.X, CHAO + ALTURA - 0.2, centro.Z + 1), CORES.cromado, M.Metal)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 40
	spot.Range = 32
	spot.Brightness = 5
	spot.Color = Color3.fromRGB(255, 225, 160)
	spot.Shadows = true
	spot.Parent = holofote
	local area = caixa(m, "Brilhos", Vector3.new(11, 0.2, 11), CFrame.new(centro + Vector3.new(0, 1.3, 0)), Color3.new(), nil)
	area.Transparency = 1
	local brilho = Instance.new("ParticleEmitter")
	brilho.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	brilho.Rate = 4
	brilho.Lifetime = NumberRange.new(2, 3.5)
	brilho.Speed = NumberRange.new(0.6, 1.2)
	brilho.EmissionDirection = Enum.NormalId.Top
	brilho.SpreadAngle = Vector2.new(15, 15)
	brilho.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.3), NumberSequenceKeypoint.new(1, 0) })
	brilho.Color = ColorSequence.new(Color3.fromRGB(255, 220, 130))
	brilho.LightEmission = 1
	brilho.Parent = area
	return centro.Y + 1.2
end

---------------------------------------------------------------------------------------------------------------
-- Área dos pesos livres (perto do rack de halteres): piso de borracha, árvores de anilhas, banco, suporte de
-- barras e potes de magnésio.
local function arvoreAnilhas(pai: Instance, pos: Vector3)
	local m = modelo(pai, "ArvoreAnilhas")
	caixa(m, "Pe", Vector3.new(3, 0.3, 0.6), CFrame.new(pos + Vector3.new(0, 0.15, 0)), CORES.metal, M.Metal, true)
	caixa(m, "Pe", Vector3.new(0.6, 0.3, 3), CFrame.new(pos + Vector3.new(0, 0.15, 0)), CORES.metal, M.Metal, true)
	caixa(m, "Poste", Vector3.new(0.4, 6, 0.4), CFrame.new(pos + Vector3.new(0, 3, 0)), CORES.metal, M.Metal, true)
	for _, info in { { 1.3, 2.4, 2, false }, { 3.5, 1.9, 2, false }, { 5.1, 1.4, 3, true } } do
		local y, d, n, emZ = info[1] :: number, info[2] :: number, info[3] :: number, info[4] :: boolean
		for _, lado in LADOS do
			local giro = if emZ then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
			local base = CFrame.new(pos + Vector3.new(0, y, 0)) * giro
			cilindro(m, "Pino", 1.2, 0.3, base * CFrame.new(lado * 0.8, 0, 0), CORES.cromado, M.Metal)
			for j = 0, n - 1 do
				anilha(m, base * CFrame.new(lado * (0.45 + 0.14 + j * 0.27), 0, 0), d)
			end
		end
	end
end

local function magnesio(pai: Instance, pos: Vector3)
	local m = modelo(pai, "PoteMagnesio")
	cilindro(m, "Coluna", 2.6, 1, emPe(pos + Vector3.new(0, 1.3, 0)), CORES.coluna, M.Marble, true)
	cilindro(m, "Pote", 0.5, 1.5, emPe(pos + Vector3.new(0, 2.85, 0)), CORES.cromado, M.Metal)
	cilindro(m, "Po", 0.1, 1.3, emPe(pos + Vector3.new(0, 3.06, 0)), Color3.fromRGB(245, 245, 240), M.Sand)
end

local function pesosLivres(pai: Instance)
	local m = modelo(pai, "PesosLivres")
	tatame(m, Vector3.new(-108, CHAO, -10), 40, 62)
	arvoreAnilhas(m, Vector3.new(-88, CHAO, -32))
	arvoreAnilhas(m, Vector3.new(-88, CHAO, 12))
	arvoreAnilhas(m, Vector3.new(-114, CHAO, 24))
	bancoPedra(m, CFrame.new(-121, CHAO, 30))
	-- suporte com 4 barras em pé
	local ps = Vector3.new(-88, CHAO, -10)
	cilindro(m, "BaseSuporte", 0.3, 2.4, emPe(ps + Vector3.new(0, 0.15, 0)), CORES.metal, M.Metal, true)
	for k = 0, 3 do
		local p = ps + Vector3.new(math.cos(k * math.pi / 2) * 0.6, 0, math.sin(k * math.pi / 2) * 0.6)
		cilindro(m, "Tubo", 0.9, 0.38, emPe(p + Vector3.new(0, 0.75, 0)), CORES.metal, M.Metal)
		cilindro(m, "BarraEmPe", 6.6, 0.2, emPe(p + Vector3.new(0, 3.6, 0)), CORES.cromado, M.Metal)
		cilindro(m, "Manga", 1.5, 0.32, emPe(p + Vector3.new(0, 6.2, 0)), CORES.cromado, M.Metal)
	end
	magnesio(m, Vector3.new(-96, CHAO, -70))
	magnesio(m, Vector3.new(63, CHAO, -70))
	magnesio(m, Vector3.new(-84, CHAO, -22))
end

---------------------------------------------------------------------------------------------------------------
-- Tapete vermelho com bordas e filetes de ouro, da largura do tapete inicial (Academia: o ponto de nascimento)
-- até o fim: sai da entrada, vai reto até o jardim, abre em dois e dá a volta na árvore (sem encostar no
-- canteiro, raio 11.5), se junta de novo do outro lado e segue reto até o pedestal do supino de ouro.
-- Cada camada fica numa altura própria (topos a 0.01 um do outro e acima do mosaico do jardim, que vai até
-- CHAO + 0.055): duas faces no mesmo plano piscam. O anel fica por cima dos trechos retos e esconde as pontas
-- deles; o anel é uma peça só (cilindro menos cilindro), sem gomos sobrepostos.
local TAPETE_VERMELHO = Color3.fromRGB(130, 30, 30)
local TAPETE_LARGURA = 8
local TAPETE_RAIO = 16.5 -- meio do anel: de 12.5 a 20.5 (a borda de ouro de 12.25 a 20.75)
local function tapetePrincipal(pai: Instance)
	local m = modelo(pai, "TapetePrincipal")
	local L, BORDA, FILETE, RECUO = TAPETE_LARGURA, 0.25, 0.16, 0.7
	local R = TAPETE_RAIO
	local function topo(t: number, altura: number): number
		return CHAO + t - altura / 2
	end
	-- trechos retos (z1 -> z2, em x = 0)
	local function reto(z1: number, z2: number)
		local meio, comp = (z1 + z2) / 2, math.abs(z2 - z1)
		caixa(m, "BordaTapete", Vector3.new(L + 2 * BORDA, 0.03, comp), CFrame.new(0, topo(0.10, 0.03), meio), CORES.ouro, M.Fabric)
		caixa(m, "Tapete", Vector3.new(L, 0.04, comp), CFrame.new(0, topo(0.12, 0.04), meio), TAPETE_VERMELHO, M.Fabric)
		for _, lado in LADOS do
			caixa(m, "Filete", Vector3.new(FILETE, 0.01, comp - 2 * RECUO), CFrame.new(lado * (L / 2 - RECUO), topo(0.13, 0.01), meio), CORES.ouro, M.Metal)
		end
	end
	reto(D - 11, R) -- do tapete inicial (z = D - 11 a D - 5) até o meio do anel
	reto(-R, -(D - 3.6)) -- do meio do anel até embaixo do degrau do pedestal (raio 7.5 em z = -(D + 2.5))

	-- anel de rIn a rOut; "abrir" tira o pedaço por onde os trechos retos entram (o filete de fora se abre)
	local function anel(nome: string, rIn: number, rOut: number, t: number, altura: number, cor: Color3, material: Enum.Material, abrir: boolean?)
		local y = topo(t, altura)
		local ok, resultado = pcall(function()
			local fora = Instance.new("Part")
			fora.Shape = Enum.PartType.Cylinder
			fora.Size = Vector3.new(altura, rOut * 2, rOut * 2)
			fora.CFrame = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.pi / 2)
			local cortes: { BasePart } = {}
			local dentro = Instance.new("Part")
			dentro.Shape = Enum.PartType.Cylinder
			dentro.Size = Vector3.new(altura + 0.2, rIn * 2, rIn * 2)
			dentro.CFrame = fora.CFrame
			table.insert(cortes, dentro)
			if abrir then
				local corte = Instance.new("Part")
				corte.Size = Vector3.new(L - 2 * RECUO + FILETE, altura + 0.2, 2 * rOut + 2)
				corte.CFrame = CFrame.new(0, y, 0)
				table.insert(cortes, corte)
			end
			local pecas = GeometryService:SubtractAsync(fora, cortes, { SplitApart = false })
			return pecas[1]
		end)
		if ok and resultado then
			local p = resultado :: BasePart
			p.Name = nome
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.UsePartColor = true
			p.Color = cor
			p.Material = material
			p.Parent = m
			return
		end
		warn("[Ambiente] anel do tapete sem CSG, indo em gomos:", resultado)
		-- reserva: gomos (podem piscar um pouco onde se encostam)
		local n, r, largura = 64, (rIn + rOut) / 2, rOut - rIn
		for k = 0, n - 1 do
			local cf = CFrame.Angles(0, (k + 0.5) / n * math.pi * 2, 0) * CFrame.new(0, y, r)
			if not abrir or math.abs(cf.Position.X) > L / 2 then
				caixa(m, nome, Vector3.new(2 * rOut * math.tan(math.pi / n), altura, largura), cf, cor, material)
			end
		end
	end
	anel("BordaTapete", R - L / 2 - BORDA, R + L / 2 + BORDA, 0.11, 0.03, CORES.ouro, M.Fabric)
	anel("Tapete", R - L / 2, R + L / 2, 0.14, 0.04, TAPETE_VERMELHO, M.Fabric)
	anel("Filete", R - L / 2 + RECUO - FILETE / 2, R - L / 2 + RECUO + FILETE / 2, 0.15, 0.01, CORES.ouro, M.Metal)
	anel("Filete", R + L / 2 - RECUO - FILETE / 2, R + L / 2 - RECUO + FILETE / 2, 0.15, 0.01, CORES.ouro, M.Metal, true)
end

-- Bebedouro de mármore com bica dourada (cf no chão, quem bebe fica em -Z)
local function bebedouro(pai: Instance, cf: CFrame)
	local m = modelo(pai, "Bebedouro")
	caixa(m, "Pe", Vector3.new(1.8, 3, 1.2), cf * CFrame.new(0, 1.5, 0.2), CORES.coluna, M.Marble, true)
	caixa(m, "Bacia", Vector3.new(2.4, 0.5, 1.8), cf * CFrame.new(0, 3.2, -0.1), CORES.coluna, M.Marble, true)
	caixa(m, "Agua", Vector3.new(2.0, 0.05, 1.4), cf * CFrame.new(0, 3.46, -0.1), Color3.fromRGB(110, 170, 200), M.Glass).Transparency = 0.3
	caixa(m, "Encosto", Vector3.new(2.4, 2.4, 0.3), cf * CFrame.new(0, 4.6, 0.75), CORES.parede, M.Marble, true)
	cilindro(m, "Bica", 0.5, 0.14, cf * CFrame.new(0, 4.3, 0.25) * CFrame.Angles(0, math.pi / 2, 0), CORES.ouro, M.Metal)
end

-- Estandarte pendurado na parede (cf = centro, de frente para -Z do cf)
local function estandarte(pai: Instance, cf: CFrame)
	local m = modelo(pai, "Estandarte")
	caixa(m, "Pano", Vector3.new(4, 9, 0.08), cf, Color3.fromRGB(130, 45, 36), M.Fabric)
	caixa(m, "Borda", Vector3.new(4.3, 9.3, 0.06), cf * CFrame.new(0, 0, 0.05), CORES.ouro, M.Fabric)
	cilindro(m, "Varao", 5, 0.25, cf * CFrame.new(0, 4.8, 0), CORES.ouro, M.Metal)
	cilindro(m, "Emblema", 0.06, 2.2, cf * CFrame.new(0, 1.5, -0.06) * CFrame.Angles(0, math.pi / 2, 0), CORES.ouro, M.Metal)
	cilindro(m, "EmblemaMiolo", 0.07, 1.5, cf * CFrame.new(0, 1.5, -0.07) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(130, 45, 36), M.Fabric)
	caixa(m, "Ponta", Vector3.new(2.8, 2.8, 0.08), cf * CFrame.new(0, -4.5, 0) * CFrame.Angles(0, 0, math.pi / 4), Color3.fromRGB(130, 45, 36), M.Fabric)
end

-- Canto de descanso: dois bancos de pedra virados um para o outro, um bebedouro e um vaso
local function descanso(pai: Instance, centro: Vector3)
	local m = modelo(pai, "Descanso")
	bancoPedra(m, CFrame.new(centro + Vector3.new(0, 0, -3)))
	bancoPedra(m, CFrame.new(centro + Vector3.new(0, 0, 3)) * CFrame.Angles(0, math.pi, 0))
	bebedouro(m, CFrame.new(centro + Vector3.new(7, 0, 0)) * CFrame.Angles(0, -math.pi / 2, 0))
	vaso(m, centro + Vector3.new(-6, 0, 0))
end

function Ambiente.construir(mapa: Model)
	local m = modelo(mapa, "Ambiente")
	jardim(m, Vector3.new(0, CHAO, 0))
	mezanino(m)
	recepcao(m, 28, 74)
	areaCardio(m)
	pesosLivres(m)
	tapetePrincipal(m)
	bebedouro(m, CFrame.new(-30, CHAO, D - 2))
	bebedouro(m, CFrame.new(W - 2.5, CHAO, 21) * CFrame.Angles(0, math.pi / 2, 0))
	for _, z in { -63, -27, 9, 45 } do
		for _, lado in LADOS do
			estandarte(m, CFrame.new(lado * (W - 1.1), CHAO + 13, z) * CFrame.Angles(0, lado * math.pi / 2, 0))
		end
	end
	for _, p in {
		Vector3.new(-14, CHAO, D - 4), Vector3.new(14, CHAO, D - 4), Vector3.new(-60, CHAO, D - 3), Vector3.new(60, CHAO, D - 3),
		Vector3.new(-36, CHAO, -(D - 4)), Vector3.new(36, CHAO, -(D - 4)), Vector3.new(-(W - 8), CHAO, -50),
		Vector3.new(W - 8, CHAO, -63), Vector3.new(W - 8, CHAO, 9), Vector3.new(-84, CHAO, 30),
	} do
		vaso(m, p)
	end
	-- a frente fica longe da abertura do teto: luminárias para não ficar escura
	for _, p in { Vector3.new(-70, 0, 42), Vector3.new(-40, 0, 42), Vector3.new(-70, 0, 66), Vector3.new(-40, 0, 66), Vector3.new(-16, 0, 72), Vector3.new(16, 0, 56), Vector3.new(-70, 0, -46), Vector3.new(-40, 0, -46) } do
		Pecas.luminaria(m, p + Vector3.new(0, CHAO + 13, 0), 26)
	end
	-- onde antes só havia molduras vazias: cantos de descanso e suportes de anilhas
	descanso(m, Vector3.new(-55, CHAO, -46))
	arvoreAnilhas(m, Vector3.new(-40, CHAO, -46))
	arvoreAnilhas(m, Vector3.new(-70, CHAO, -46))
	descanso(m, Vector3.new(-55, CHAO, 52))
	descanso(m, Vector3.new(86, CHAO, 5))
	magnesio(m, Vector3.new(-40, CHAO, 52))
end

return Ambiente
