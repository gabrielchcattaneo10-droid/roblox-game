--!strict
-- Cenário da academia (só decoração; os aparelhos de treinar ficam em src/server/Academia.luau):
-- jardim com a oliveira do meio (as folhas caem em src/client/folhas.client.luau), escada para o mezanino,
-- recepção, esteiras, o pedestal do supino de ouro e os enfeites pequenos (vasos, bancos, armários...).
-- Para ficar leve: enfeite não colide, não recebe clique nem toque, e peça pequena não faz sombra (Pecas.enfeite).

local GeometryService = game:GetService("GeometryService")
local ServerStorage = game:GetService("ServerStorage")
local Pecas = require(script.Parent:WaitForChild("Pecas"))
local ArmaduraMalhas = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ArmaduraMalhas"))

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

end

---------------------------------------------------------------------------------------------------------------
-- Pergaminho do RANKING pendurado na parede (cf = no chão, encostado na parede, a frente é o -Z do cf): folha
-- de papel velho entre dois rolos de madeira com ponteiras de ouro, presa por um cordão num prego. A folha
-- ("PergaminhoRanking") recebe o texto em src/server/Ranking.luau. Uma luz de cima ilumina a leitura.
local PERGAMINHO = { largura = 10, altura = 10.5, base = 1.8 }
local function pergaminho(pai: Instance, cf: CFrame)
	local m = modelo(pai, "Pergaminho")
	local L, H = PERGAMINHO.largura, PERGAMINHO.altura
	local meio = PERGAMINHO.base + H / 2
	local papel = Color3.fromRGB(236, 220, 182)
	local folha = caixa(m, "PergaminhoRanking", Vector3.new(L, H, 0.08), cf * CFrame.new(0, meio, -0.35), papel, M.SmoothPlastic)
	folha:SetAttribute("Linhas", 10)
	-- bordas da folha um pouco mais escuras (papel gasto)
	for _, dx in LADOS do
		caixa(m, "BordaFolha", Vector3.new(0.18, H + 0.04, 0.09), cf * CFrame.new(dx * (L / 2 - 0.09), meio, -0.35), Color3.fromRGB(205, 180, 135), M.SmoothPlastic)
	end
	-- os dois rolos (o de cima e o de baixo), com o papel enrolado, a vareta e as ponteiras
	for _, dy in { H / 2 + 0.25, -H / 2 - 0.25 } do
		local c = cf * CFrame.new(0, meio + dy, -0.5)
		cilindro(m, "Rolo", L + 0.2, 0.75, c, Color3.fromRGB(222, 202, 160), M.SmoothPlastic)
		cilindro(m, "FaixaRolo", 0.25, 0.8, c * CFrame.new(-L / 2 + 0.4, 0, 0), CORES.pisoBorda, M.Fabric)
		cilindro(m, "FaixaRolo", 0.25, 0.8, c * CFrame.new(L / 2 - 0.4, 0, 0), CORES.pisoBorda, M.Fabric)
		cilindro(m, "Vareta", L + 1.4, 0.35, c, CORES.madeiraEscura, M.Wood)
		for _, dx in LADOS do
			bola(m, "Ponteira", 0.6, (c * CFrame.new(dx * (L / 2 + 0.85), 0, 0)).Position, CORES.ouro, M.Metal)
		end
	end
	-- cordão do rolo de cima até o prego dourado
	local prego = (cf * CFrame.new(0, meio + H / 2 + 2.6, -0.25)).Position
	cilindro(m, "Prego", 0.5, 0.3, CFrame.lookAt(prego, prego + cf.LookVector) * CFrame.Angles(0, math.pi / 2, 0), CORES.ouro, M.Metal)
	for _, dx in LADOS do
		ligar(m, "Cordao", prego, (cf * CFrame.new(dx * (L / 2 - 0.6), meio + H / 2 + 0.55, -0.5)).Position, 0.08, CORES.pisoBorda, M.Fabric)
	end
	-- luz em cima da folha
	local spot = caixa(m, "LuzPergaminho", Vector3.one * 0.2, cf * CFrame.new(0, meio + H / 2 + 3.5, -4), Color3.new(), nil)
	spot.Transparency = 1
	local l = Instance.new("SpotLight")
	l.Face = Enum.NormalId.Bottom
	l.Angle = 70
	l.Range = 16
	l.Brightness = 1.6
	l.Color = Color3.fromRGB(255, 225, 180)
	l.Parent = spot
end

---------------------------------------------------------------------------------------------------------------
-- Escada de mármore no canto da frente à esquerda subindo para um mezanino (espaço livre para aparelhos
-- futuros). Embaixo do mezanino fica a loja de equipamentos do Marquinho (lojaMarquinho).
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
		caixa(m, "Quina", Vector3.new(ESCADA.largura + 0.04, 0.08, 0.18), CFrame.new(ESCADA.x, CHAO + k + 0.02, zc - ESCADA.piso / 2 + 0.07), CORES.ouro, M.Metal) -- (saindo um pouco do degrau)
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

	-- em cima: o pergaminho do ranking na parede da frente e vasos (o resto fica livre para aparelhos novos)
	pergaminho(m, CFrame.new(-110, y, D - 1)) -- a parede da frente fica em z = D - 1; a folha olha para -Z
	for _, p in { Vector3.new(-127, y, 59), Vector3.new(-95, y, 92), Vector3.new(-127, y, 92) } do
		vaso(m, p)
	end
	-- embaixo fica a loja do Marquinho (lojaMarquinho, mais abaixo): aqui só as luzes do teto dela
	luz(m, Vector3.new(-115, y - 1.1, 72), 18, 1.2, Color3.fromRGB(255, 200, 140))
	luz(m, Vector3.new(-112, y - 1.1, 88), 18, 1.2, Color3.fromRGB(255, 200, 140))
end

---------------------------------------------------------------------------------------------------------------
-- Troféu: um fisiculturista de ouro posando num pedestal de mármore preto com placa. cf = no meio do pé do
-- pedestal, a figura olha para -Z do cf; t = escala (1 = uns 2 studs de altura). Poses: "biceps" (duplo bíceps
-- de frente), "vitoria" (braços para cima), "maisMusculoso" (punhos juntos na frente da barriga), "lateral"
-- (um braço flexionado, o outro na cintura).
local OURO_TROFEU = Color3.fromRGB(240, 190, 60)
local POSES_TROFEU = { "biceps", "maisMusculoso", "lateral", "vitoria", "biceps", "maisMusculoso" }
local function trofeu(pai: Instance, cf: CFrame, t: number, pose: string)
	local m = modelo(pai, "Trofeu")
	local function ouro(nome: string, tamanho: Vector3, c: CFrame): Part
		local p = caixa(m, nome, tamanho * t, c, OURO_TROFEU, M.Metal)
		p.Reflectance = 0.25
		return p
	end
	local function bolaOuro(d: number, pos: Vector3)
		bola(m, "Figura", d * t, pos, OURO_TROFEU, M.Metal).Reflectance = 0.25
	end
	local function membro(de: Vector3, ate: Vector3, grossura: number)
		ligar(m, "Figura", de, ate, grossura * t, OURO_TROFEU, M.Metal).Reflectance = 0.25
	end
	-- pedestal: dois blocos de mármore preto, friso e placa de ouro
	caixa(m, "BaseTrofeu", Vector3.new(0.7, 0.22, 0.6) * t, cf * CFrame.new(0, 0.11 * t, 0), ESCURO, M.Marble)
	caixa(m, "BaseTrofeu", Vector3.new(0.56, 0.2, 0.46) * t, cf * CFrame.new(0, 0.32 * t, 0), Color3.fromRGB(52, 46, 42), M.Marble)
	ouro("Friso", Vector3.new(0.76, 0.03, 0.66), cf * CFrame.new(0, 0.22 * t, 0))
	ouro("Placa", Vector3.new(0.34, 0.1, 0.02), cf * CFrame.new(0, 0.32 * t, -0.235 * t))
	-- a figura (pontos em t, a partir do topo do pedestal)
	local base = cf * CFrame.new(0, 0.42 * t, 0)
	local function P(x: number, y: number, z: number): Vector3
		return (base * CFrame.new(x * t, y * t, z * t)).Position
	end
	ouro("Placa", Vector3.new(0.5, 0.03, 0.32), base * CFrame.new(0, 0.015 * t, 0))
	-- pernas afastadas, coxas grossas
	for _, l in LADOS do
		membro(P(l * 0.15, 0.04, 0), P(l * 0.17, 0.32, 0), 0.11) -- canela
		membro(P(l * 0.17, 0.32, 0), P(l * 0.12, 0.62, 0), 0.15) -- coxa
		ouro("Pe", Vector3.new(0.1, 0.05, 0.16), base * CFrame.new(l * 0.15 * t, 0.045 * t, -0.03 * t))
		bolaOuro(0.13, P(l * 0.17, 0.32, -0.01)) -- joelho
	end
	-- tronco em V: quadril, barriga com gomos, peito largo e ombros redondos
	ouro("Quadril", Vector3.new(0.32, 0.14, 0.17), base * CFrame.new(0, 0.66 * t, 0))
	ouro("Barriga", Vector3.new(0.27, 0.24, 0.16), base * CFrame.new(0, 0.82 * t, 0))
	for k = 0, 2 do
		for _, l in LADOS do
			ouro("Gomo", Vector3.new(0.09, 0.06, 0.03), base * CFrame.new(l * 0.055 * t, (0.74 + k * 0.075) * t, -0.085 * t))
		end
	end
	ouro("Peito", Vector3.new(0.5, 0.22, 0.2), base * CFrame.new(0, 1.03 * t, 0))
	for _, l in LADOS do
		ouro("Peitoral", Vector3.new(0.2, 0.13, 0.05), base * CFrame.new(l * 0.11 * t, 1.02 * t, -0.105 * t) * CFrame.Angles(0, 0, l * math.rad(-8)))
		ouro("Dorsal", Vector3.new(0.08, 0.2, 0.16), base * CFrame.new(l * 0.2 * t, 0.9 * t, 0) * CFrame.Angles(0, 0, l * math.rad(15)))
		bolaOuro(0.19, P(l * 0.27, 1.1, 0)) -- ombro
	end
	ouro("Trapezio", Vector3.new(0.3, 0.08, 0.14), base * CFrame.new(0, 1.16 * t, 0.01 * t))
	membro(P(0, 1.14, 0), P(0, 1.24, 0), 0.1) -- pescoço
	bolaOuro(0.21, P(0, 1.33, -0.01)) -- cabeça
	-- braços: ombro -> cotovelo -> punho, com o bíceps e o punho fechado
	local function braco(l: number, cotovelo: Vector3, punho: Vector3)
		local ombro = P(l * 0.29, 1.1, 0)
		local c = P(l * cotovelo.X, cotovelo.Y, cotovelo.Z)
		local p = P(l * punho.X, punho.Y, punho.Z)
		membro(ombro, c, 0.11)
		membro(c, p, 0.1)
		bolaOuro(0.15, ombro:Lerp(c, 0.55) + (base.UpVector * 0.03 * t)) -- bíceps
		bolaOuro(0.1, c)
		bolaOuro(0.12, p)
	end
	for _, l in LADOS do
		if pose == "biceps" or (pose == "lateral" and l == 1) then
			braco(l, Vector3.new(0.5, 1.14, 0), Vector3.new(0.47, 1.42, -0.02))
		elseif pose == "vitoria" then
			braco(l, Vector3.new(0.43, 1.36, 0), Vector3.new(0.5, 1.64, -0.02))
		elseif pose == "maisMusculoso" then
			braco(l, Vector3.new(0.36, 0.86, -0.1), Vector3.new(0.1, 0.74, -0.2))
		else -- mão na cintura
			braco(l, Vector3.new(0.42, 0.86, 0.06), Vector3.new(0.19, 0.68, 0))
		end
	end
end

---------------------------------------------------------------------------------------------------------------
-- Recepção: balcão em L de mármore, computador, campainha, abajures, livro de visitas, painel com o nome e
-- colunas, estante com troféus (fisiculturistas de ouro posando) atrás e bancos de espera na frente.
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
				-- olhando para o balcão (-X); o do meio maior, e cada um numa pose
				local pose = POSES_TROFEU[(nivel - 2) * 3 + i + 1]
				trofeu(m, CFrame.new(xe, CHAO + y + 0.07, cz - 3 + i * 2) * CFrame.Angles(0, math.pi / 2, 0), if i == 1 then 0.85 else 0.75, pose)
			end
		elseif nivel == 1 then
			for i = 0, 3 do
				Pecas.toalha(m, CFrame.new(xe, CHAO + 0.3 + (i % 2) * 0.15, cz - 3.2 + math.floor(i / 2) * 1.6 + (i % 2) * 0.05) * CFrame.Angles(0, math.pi / 2, 0))
			end
		end
	end
	trofeu(m, CFrame.new(xe, CHAO + 5.97, cz - 1) * CFrame.Angles(0, math.pi / 2, 0), 1.5, "vitoria") -- o campeão, em cima da estante
	-- painel de mármore atrás da recepção: moldura de ouro, nome da academia e duas colunas
	local xp = cx + 5.4
	caixa(m, "Painel", Vector3.new(0.6, 10, 14), CFrame.new(xp, CHAO + 5, cz - 0.5), ESCURO, M.Marble, true)
	for _, dy in { 0.2, 9.8 } do
		caixa(m, "MolduraPainel", Vector3.new(0.7, 0.25, 14.1), CFrame.new(xp, CHAO + dy, cz - 0.5), CORES.ouro, M.Metal)
	end
	-- (alto o bastante para a cabeça da recepcionista não tapar)
	local nome = caixa(m, "Letreiro", Vector3.new(0.08, 1.4, 10), CFrame.new(xp - 0.34, CHAO + 8.9, cz - 0.5), ESCURO, M.Marble)
	Pecas.texto(nome, Enum.NormalId.Left, "GINÁSIO ESPARTANO", CORES.ouro)
	for _, dz in { -7.7, 6.7 } do
		cilindro(m, "Coluna", 10, 1.3, emPe(Vector3.new(xp - 0.2, CHAO + 5, cz + dz)), CORES.coluna, M.Marble, true)
		caixa(m, "Capitel", Vector3.new(1.8, 0.5, 1.8), CFrame.new(xp - 0.2, CHAO + 10.1, cz + dz), CORES.ouro, M.Metal)
		caixa(m, "BaseColuna", Vector3.new(1.8, 0.4, 1.8), CFrame.new(xp - 0.2, CHAO + 0.2, cz + dz), CORES.coluna, M.Marble, true)
	end
	-- campainha dourada e um abajur em cada ponta do balcão
	cilindro(m, "BaseCampainha", 0.1, 0.6, emPe(Vector3.new(cx - 3.2, yTampo + 0.17, cz + 1.2)), ESCURO, M.Metal)
	bola(m, "Campainha", 0.45, Vector3.new(cx - 3.2, yTampo + 0.25, cz + 1.2), CORES.ouro, M.Metal)
	for _, dz in { -4.4, 3.4 } do
		cilindro(m, "PeAbajur", 0.9, 0.12, emPe(Vector3.new(cx - 3.1, yTampo + 0.55, cz + dz)), CORES.ouro, M.Metal)
		local cupula = cilindro(m, "Cupula", 0.5, 0.7, emPe(Vector3.new(cx - 3.1, yTampo + 1.15, cz + dz)), Color3.fromRGB(250, 226, 180), M.Neon)
		local l = Instance.new("PointLight")
		l.Range = 8
		l.Brightness = 0.8
		l.Color = Color3.fromRGB(255, 210, 150)
		l.Shadows = false
		l.Parent = cupula
	end
	-- espera: dois bancos de pedra virados para o balcão, com vasos nas pontas
	for _, dz in { -10, 10.5 } do
		bancoPedra(m, CFrame.new(cx - 6, CHAO, cz + dz) * CFrame.Angles(0, if dz < 0 then 0 else math.pi, 0))
		vaso(m, Vector3.new(cx - 10, CHAO, cz + dz), 0.8)
	end
	vaso(m, Vector3.new(cx - 4.2, CHAO, cz - 6))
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
		caixa(faixas, "Faixa" .. f, Vector3.new(2.2, 0.02, 0.1), cf * CFrame.new(0, 0.62, 0.1 - 3.2 + (f - 0.5) * 0.8), Color3.fromRGB(48, 48, 48), M.Fabric)
	end
	cilindro(m, "Rolo", 3.02, 0.45, cf * CFrame.new(0, 0.35, 3.45), CORES.metal, M.Metal)
	caixa(m, "Motor", Vector3.new(3.06, 0.8, 1.1), cf * CFrame.new(0, 0.5, -3.9), CORES.metal, M.Metal, true) -- (mais largo que a base)
	caixa(m, "FrisoMotor", Vector3.new(3.12, 0.1, 1.16), cf * CFrame.new(0, 0.75, -3.9), CORES.ouro, M.Metal)
	for _, s in LADOS do
		caixa(m, "Trilho", Vector3.new(0.32, 0.1, 6.6), cf * CFrame.new(s * 1.36, 0.58, 0.1), CORES.cromado, M.Metal) -- (passa da base)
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
-- placas num tom levemente diferente (como as de verdade, que desbotam desiguais). Cada camada fica pelo menos 0,02
-- acima da de baixo: com menos que isso, de longe as duas tremem (z-fighting)
local PLACA = 4
local function tatame(pai: Instance, centro: Vector3, lx: number, lz: number)
	local m = modelo(pai, "Tatame")
	caixa(m, "PisoBorracha", Vector3.new(lx, 0.04, lz), CFrame.new(centro + Vector3.new(0, 0.02, 0)), CORES.borracha, M.Rubber)
	local emenda = Color3.fromRGB(58, 58, 62)
	for x = -lx / 2 + PLACA, lx / 2 - 0.1, PLACA do
		caixa(m, "Emenda", Vector3.new(0.08, 0.02, lz), CFrame.new(centro + Vector3.new(x, 0.09, 0)), emenda, M.Rubber)
	end
	for z = -lz / 2 + PLACA, lz / 2 - 0.1, PLACA do
		caixa(m, "Emenda", Vector3.new(lx, 0.02, 0.08), CFrame.new(centro + Vector3.new(0, 0.12, z)), emenda, M.Rubber)
	end
	-- umas placas mais gastas, espalhadas sem padrão
	local aleatorio = Random.new(math.floor(centro.X * 7 + centro.Z))
	local nx, nz = math.floor(lx / PLACA), math.floor(lz / PLACA)
	for _ = 1, math.floor(nx * nz / 9) do
		local i, k = aleatorio:NextInteger(0, nx - 1), aleatorio:NextInteger(0, nz - 1)
		local p = centro + Vector3.new(-lx / 2 + (i + 0.5) * PLACA, 0.06, -lz / 2 + (k + 0.5) * PLACA)
		caixa(m, "PlacaGasta", Vector3.new(PLACA - 0.1, 0.02, PLACA - 0.1), CFrame.new(p), Color3.fromRGB(40, 40, 44), M.Rubber)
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

---------------------------------------------------------------------------------------------------------------
-- Equipamentos soltos de academia (no lugar dos bebedouros e bancos que estavam largados pelo salão).
-- cf no chão; a frente (de onde se pega) é o -Z do cf.

-- Kettlebell: corpo redondo, base achatada, faixa colorida do peso e a alça (dois montantes e a pega)
local function kettlebell(pai: Instance, pos: Vector3, t: number, faixa: Color3)
	local corpo = bola(pai, "Kettlebell", 0.9 * t, pos + Vector3.new(0, 0.42 * t, 0), ESCURO, M.Metal)
	corpo.Reflectance = 0.05
	cilindro(pai, "BaseKettlebell", 0.08, 0.55 * t, emPe(pos + Vector3.new(0, 0.04, 0)), ESCURO, M.Metal)
	cilindro(pai, "FaixaKettlebell", 0.1 * t, 0.84 * t, emPe(pos + Vector3.new(0, 0.55 * t, 0)), faixa, M.SmoothPlastic)
	for _, dx in LADOS do
		ligar(pai, "Alca", pos + Vector3.new(dx * 0.3 * t, 0.7 * t, 0), pos + Vector3.new(dx * 0.26 * t, 1.08 * t, 0), 0.13 * t, ESCURO, M.Metal)
	end
	cilindro(pai, "Pega", 0.56 * t, 0.15 * t, CFrame.new(pos + Vector3.new(0, 1.1 * t, 0)), CORES.cromado, M.Metal)
end

-- Rack de kettlebells: estrutura de bronze com duas prateleiras inclinadas e 6 kettlebells de tamanhos crescentes
local function rackKettlebells(pai: Instance, cf: CFrame)
	local m = modelo(pai, "RackKettlebells")
	local largura = 7
	for _, dx in { -largura / 2, largura / 2 } do
		caixa(m, "Pe", Vector3.new(0.3, 3.2, 2.2), cf * CFrame.new(dx, 1.6, 0), CORES.metal, M.Metal, true)
		caixa(m, "Tampa", Vector3.new(0.4, 0.12, 2.3), cf * CFrame.new(dx, 3.26, 0), CORES.ouro, M.Metal)
		caixa(m, "PeBorracha", Vector3.new(0.5, 0.1, 2.4), cf * CFrame.new(dx, 0.05, 0), ESCURO, M.Rubber)
	end
	local cores = {
		Color3.fromRGB(70, 140, 220), Color3.fromRGB(80, 170, 90), Color3.fromRGB(230, 190, 60),
		Color3.fromRGB(220, 120, 40), Color3.fromRGB(200, 60, 50), Color3.fromRGB(150, 70, 170),
	}
	for nivel, y in { 0.6, 2.0 } do
		local prateleira = cf * CFrame.new(0, y, 0) * CFrame.Angles(math.rad(-8), 0, 0)
		caixa(m, "Prateleira", Vector3.new(largura, 0.15, 1.9), prateleira, CORES.madeiraEscura, M.Wood, true)
		caixa(m, "Borda", Vector3.new(largura, 0.25, 0.1), prateleira * CFrame.new(0, 0.12, -0.95), CORES.cromado, M.Metal)
		for i = 0, 2 do
			local k = (nivel - 1) * 3 + i + 1
			kettlebell(m, (prateleira * CFrame.new(-2.2 + i * 2.2, 0.08, 0.1)).Position, 0.75 + k * 0.08, cores[k])
		end
	end
	-- dois no chão, na frente, como se alguém tivesse acabado de usar
	kettlebell(m, (cf * CFrame.new(-1.5, 0, -2)).Position, 0.9, cores[2])
	kettlebell(m, (cf * CFrame.new(1.8, 0, -1.7)).Position, 1.1, cores[5])
end

-- Rack de medicine balls: estrutura em escada com 3 níveis de bolas coloridas (cada uma com a costura)
local function rackMedicineBalls(pai: Instance, cf: CFrame)
	local m = modelo(pai, "RackMedicineBalls")
	local largura = 5.4
	for _, dx in { -largura / 2, largura / 2 } do
		ligar(m, "Lateral", (cf * CFrame.new(dx, 0, -1.1)).Position, (cf * CFrame.new(dx, 4.2, 0.6)).Position, 0.25, CORES.metal, M.Metal, true)
		caixa(m, "PeLateral", Vector3.new(0.3, 0.2, 2.6), cf * CFrame.new(dx, 0.1, -0.2), CORES.metal, M.Metal, true)
		caixa(m, "PostePlaca", Vector3.new(0.2, 1.6, 0.2), cf * CFrame.new(dx * 0.6, 4.5, 0.6), CORES.metal, M.Metal) -- termina abaixo do topo da placa
	end
	local cores = { Color3.fromRGB(200, 60, 50), Color3.fromRGB(60, 110, 200), Color3.fromRGB(230, 190, 60), Color3.fromRGB(70, 150, 80) }
	for nivel = 0, 2 do
		local y, z = 0.8 + nivel * 1.45, -0.8 + nivel * 0.55
		for _, dz in { -0.32, 0.32 } do
			cilindro(m, "Trilho", largura, 0.12, cf * CFrame.new(0, y, z + dz), CORES.cromado, M.Metal)
		end
		local d = 1.25 - nivel * 0.12
		for i = 0, 2 do
			local centro = (cf * CFrame.new(-1.75 + i * 1.75, y + d / 2 - 0.05, z)).Position
			bola(m, "MedicineBall", d, centro, cores[(nivel + i) % #cores + 1], M.Rubber)
			cilindro(m, "Costura", d * 0.06, d * 1.02, CFrame.new(centro) * cf.Rotation * CFrame.Angles(0, math.pi / 2, 0.5), ESCURO, M.Rubber)
		end
	end
	local placa = caixa(m, "Placa", Vector3.new(3.2, 0.6, 0.06), cf * CFrame.new(0, 5.1, 0.6), ESCURO, M.Marble)
	Pecas.texto(placa, Enum.NormalId.Front, "MEDICINE BALL", CORES.ouro)
end

-- Caixas de salto (plyo box): três alturas, madeira com cantos escuros, topo de borracha e a altura na frente
local function caixasSalto(pai: Instance, cf: CFrame)
	local m = modelo(pai, "CaixasSalto")
	for i, info in { { 2.4, -2.6, "20" }, { 3.0, 0, "24" }, { 3.6, 2.8, "30" } } do
		local altura, dx, rotulo = info[1] :: number, info[2] :: number, info[3] :: string
		local cfCaixa = cf * CFrame.new(dx, altura / 2, 0) * CFrame.Angles(0, (i - 2) * 0.08, 0)
		caixa(m, "Caixa", Vector3.new(2.5, altura, 2.2), cfCaixa, CORES.madeira, M.WoodPlanks, true)
		for _, ex in LADOS do
			for _, ez in LADOS do
				caixa(m, "Canto", Vector3.new(0.14, altura + 0.12, 0.14), cfCaixa * CFrame.new(ex * 1.2, 0, ez * 1.05), CORES.madeiraEscura, M.Wood)
			end
		end
		caixa(m, "Topo", Vector3.new(2.3, 0.05, 2.0), cfCaixa * CFrame.new(0, altura / 2, 0), ESCURO, M.Rubber)
		local placa = caixa(m, "Rotulo", Vector3.new(1.1, 0.7, 0.05), cfCaixa * CFrame.new(0, altura / 2 - 0.7, -1.13), CORES.ouro, M.Metal)
		Pecas.texto(placa, Enum.NormalId.Front, rotulo, ESCURO)
	end
	-- uma pequena em cima da maior
	local cfTopo = cf * CFrame.new(2.8, 3.6 + 0.6, 0.1) * CFrame.Angles(0, 0.5, 0)
	caixa(m, "Caixa", Vector3.new(1.6, 1.2, 1.4), cfTopo, CORES.madeira, M.WoodPlanks, true)
	caixa(m, "Topo", Vector3.new(1.45, 0.05, 1.25), cfTopo * CFrame.new(0, 0.6, 0), ESCURO, M.Rubber)
end

---------------------------------------------------------------------------------------------------------------
-- Armas e armaduras antigas (só enfeite). cf no chão (armadura) ou na face da parede (panóplia), de frente
-- para -Z do cf.
local ACO = Color3.fromRGB(196, 198, 204)
local BRONZE_ARMA = Color3.fromRGB(176, 124, 58)
local CRISTA = Color3.fromRGB(160, 30, 28)
local COURO = Color3.fromRGB(92, 56, 32)

-- espada grega (xiphos) deitada no eixo Y do cf, ponta para cima; cf = meio da lâmina
local function espada(pai: Instance, cf: CFrame, comprimento: number)
	local m = modelo(pai, "Espada")
	caixa(m, "Lamina", Vector3.new(0.34, comprimento, 0.06), cf, ACO, M.Metal)
	caixa(m, "Fio", Vector3.new(0.08, comprimento - 0.04, 0.1), cf, Color3.fromRGB(150, 152, 160), M.Metal) -- (mais curto e mais grosso que a lâmina: faces iguais tremem)
	caixa(m, "Ponta", Vector3.new(0.24, 0.24, 0.06), cf * CFrame.new(0, comprimento / 2, 0) * CFrame.Angles(0, 0, math.pi / 4), ACO, M.Metal)
	caixa(m, "Guarda", Vector3.new(1, 0.16, 0.16), cf * CFrame.new(0, -comprimento / 2 - 0.08, 0), CORES.ouro, M.Metal)
	caixa(m, "Cabo", Vector3.new(0.16, 0.8, 0.16), cf * CFrame.new(0, -comprimento / 2 - 0.56, 0), COURO, M.Leather)
	bola(m, "Pomo", 0.3, (cf * CFrame.new(0, -comprimento / 2 - 1.02, 0)).Position, CORES.ouro, M.Metal)
end

-- escudo redondo (aspis) com a face para -Z do cf: bronze, campo vermelho, lambda de ouro e umbo no meio
local function escudo(pai: Instance, cf: CFrame, diametro: number)
	local m = modelo(pai, "Escudo")
	local deitado = CFrame.Angles(0, math.pi / 2, 0)
	cilindro(m, "Corpo", 0.3, diametro, cf * deitado, BRONZE_ARMA, M.Metal)
	-- (o campo sai só na frente: atrás ele termina antes do corpo, senão as duas faces tremem no mesmo plano)
	cilindro(m, "Campo", 0.3, diametro * 0.84, cf * CFrame.new(0, 0, -0.02) * deitado, CRISTA, M.SmoothPlastic)
	for _, lado in LADOS do
		caixa(m, "Lambda", Vector3.new(0.22, diametro * 0.48, 0.06), cf * CFrame.new(lado * diametro * 0.08, -diametro * 0.02, -0.18) * CFrame.Angles(0, 0, lado * math.rad(22)), CORES.ouro, M.Metal)
	end
	bola(m, "Umbo", diametro * 0.14, (cf * CFrame.new(0, diametro * 0.3, -0.12)).Position, CORES.ouro, M.Metal)
end

-- lança (dory): cf = pé da lança, a lança sobe no Y do cf
local function lanca(pai: Instance, cf: CFrame, comprimento: number)
	local m = modelo(pai, "Lanca")
	caixa(m, "Haste", Vector3.new(0.16, comprimento, 0.16), cf * CFrame.new(0, comprimento / 2, 0), CORES.madeira, M.Wood)
	caixa(m, "Ponta", Vector3.new(0.3, 0.9, 0.06), cf * CFrame.new(0, comprimento + 0.4, 0), ACO, M.Metal)
	caixa(m, "PontaBico", Vector3.new(0.22, 0.22, 0.06), cf * CFrame.new(0, comprimento + 0.85, 0) * CFrame.Angles(0, 0, math.pi / 4), ACO, M.Metal)
	caixa(m, "Conteira", Vector3.new(0.2, 0.5, 0.2), cf * CFrame.new(0, 0.25, 0), BRONZE_ARMA, M.Metal)
end

-- Malhas esculpidas da armadura (tools/armadura/armadura.py -> assets/armadura.glb, importado em ServerStorage >
-- ModelosArmadura): malha do .glb, nome da peça no jogo (armaduraDeus repinta pelo nome), cor e material.
local MALHAS_ARMADURA: { { any } } = {
	{ "Elmo", "Casco", BRONZE_ARMA, M.Metal },
	{ "ElmoOuro", "Ornamento", CORES.ouro, M.Metal },
	{ "Crista", "Crista", CRISTA, M.Fabric },
	{ "Couraca", "Couraca", BRONZE_ARMA, M.Metal },
	{ "CouracaOuro", "Ornamento", CORES.ouro, M.Metal },
	{ "Ombreiras", "Ombreira", BRONZE_ARMA, M.Metal },
	{ "OmbreirasOuro", "Ornamento", CORES.ouro, M.Metal },
	{ "TiraVermelha", "Tira", CRISTA, M.Fabric },
	{ "TiraCouro", "Tira", COURO, M.Leather },
	{ "TiraOuro", "Ornamento", CORES.ouro, M.Metal },
	{ "Grevas", "Greva", BRONZE_ARMA, M.Metal },
	{ "GrevasOuro", "Ornamento", CORES.ouro, M.Metal },
}

-- a armadura esculpida no suporte (cf no chão); false se as malhas não foram importadas
local avisouArmadura = false
local function armaduraEsculpida(m: Model, cf: CFrame): boolean
	local pasta = ServerStorage:FindFirstChild("ModelosArmadura")
	local malhas: { MeshPart } = {}
	for _, info in MALHAS_ARMADURA do
		local malha = pasta and pasta:FindFirstChild(info[1], true)
		if not (malha and malha:IsA("MeshPart")) then
			if not avisouArmadura then
				avisouArmadura = true
				warn("[Ambiente] armadura esculpida: importe assets/armadura.glb em ServerStorage.ModelosArmadura (usando a de blocos)")
			end
			return false
		end
		table.insert(malhas, malha)
	end
	for i, info in MALHAS_ARMADURA do
		local p = malhas[i]:Clone()
		p.Name, p.Color, p.Material = info[2], info[3], info[4]
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		-- o Import 3D gira as malhas 180° no Y: desfaz
		p.CFrame = cf * CFrame.new(ArmaduraMalhas[info[1]].centro) * CFrame.Angles(0, math.pi, 0)
		p.Parent = m
	end
	-- escuro por dentro do elmo, atrás dos olhos e da fenda (na armadura de deus, acende)
	local elmo = cf * CFrame.new(0, 6.45, 0)
	caixa(m, "Olhos", Vector3.new(0.6, 0.26, 0.05), elmo * CFrame.new(0, -0.14, -0.46), ESCURO)
	caixa(m, "Boca", Vector3.new(0.24, 0.62, 0.05), elmo * CFrame.new(0, -0.6, -0.42), ESCURO)
	return true
end

-- Armadura de hoplita num suporte de madeira: couraça de bronze com os músculos, saiote de tiras de couro,
-- elmo coríntio com crista vermelha, grevas, o escudo encostado de um lado e a lança do outro. Com as malhas
-- importadas, a versão esculpida (referências do usuário: elmo com volutas, ombreiras em lâminas); sem, a de blocos.
local function armadura(pai: Instance, cf: CFrame): Model
	local m = modelo(pai, "Armadura")
	caixa(m, "Base", Vector3.new(3.4, 0.6, 3), cf * CFrame.new(0, 0.3, 0), CORES.coluna, M.Marble, true)
	caixa(m, "FrisoBase", Vector3.new(3.44, 0.1, 3.04), cf * CFrame.new(0, 0.62, 0), CORES.ouro, M.Metal)
	caixa(m, "Poste", Vector3.new(0.35, 5.4, 0.35), cf * CFrame.new(0, 3.3, 0.2), CORES.madeiraEscura, M.Wood)
	caixa(m, "Ombros", Vector3.new(2.6, 0.25, 0.3), cf * CFrame.new(0, 5.3, 0.2), CORES.madeiraEscura, M.Wood)
	if armaduraEsculpida(m, cf) then
		escudo(m, cf * CFrame.new(1.75, 1.9, -0.4) * CFrame.Angles(math.rad(-10), math.rad(-70), 0), 3.2)
		lanca(m, cf * CFrame.new(-1.3, 0.62, 0.6) * CFrame.Angles(math.rad(-6), 0, math.rad(4)), 8.5)
		return m
	end
	-- couraça: o peito, os peitorais, o abdômen em gomos e o umbigo
	local peito = cf * CFrame.new(0, 4.35, 0)
	caixa(m, "Couraca", Vector3.new(2.1, 2.1, 1.1), peito, BRONZE_ARMA, M.Metal)
	caixa(m, "Costas", Vector3.new(2.0, 2.0, 0.2), peito * CFrame.new(0, 0, 0.55), Color3.fromRGB(150, 104, 48), M.Metal)
	for _, lado in LADOS do
		caixa(m, "Peitoral", Vector3.new(0.95, 0.65, 0.16), peito * CFrame.new(lado * 0.48, 0.5, -0.58) * CFrame.Angles(math.rad(-8), 0, lado * math.rad(-6)), BRONZE_ARMA, M.Metal)
		for k = 0, 2 do
			caixa(m, "Abdomen", Vector3.new(0.42, 0.34, 0.12), peito * CFrame.new(lado * 0.24, -0.08 - k * 0.38, -0.58), BRONZE_ARMA, M.Metal)
		end
		bola(m, "Ombreira", 1.05, (peito * CFrame.new(lado * 1.1, 0.85, 0)).Position, BRONZE_ARMA, M.Metal)
	end
	cilindro(m, "Gola", 0.3, 0.9, peito * CFrame.new(0, 1.12, 0) * VERTICAL, CORES.ouro, M.Metal)
	caixa(m, "Cinto", Vector3.new(2.16, 0.26, 1.18), peito * CFrame.new(0, -1.0, 0), CORES.ouro, M.Metal)
	-- saiote (pteruges): tiras de couro em volta da cintura, alternando a cor
	for k = 0, 13 do
		local a = k / 14 * math.pi * 2
		local tira = peito * CFrame.new(math.sin(a) * 1.0, -1.65, -math.cos(a) * 0.55) * CFrame.Angles(0, -a, 0)
		caixa(m, "Tira", Vector3.new(0.34, 1.05, 0.08), tira, if k % 2 == 0 then COURO else CRISTA, M.Fabric)
	end
	-- elmo coríntio: casco, as faces que descem dos lados, o protetor do nariz, a fenda dos olhos e a crista
	local elmo = cf * CFrame.new(0, 6.45, 0)
	bola(m, "Casco", 1.45, elmo.Position, BRONZE_ARMA, M.Metal)
	for _, lado in LADOS do
		caixa(m, "Face", Vector3.new(0.4, 0.9, 0.9), elmo * CFrame.new(lado * 0.42, -0.6, -0.15), BRONZE_ARMA, M.Metal)
	end
	caixa(m, "Nasal", Vector3.new(0.2, 0.6, 0.15), elmo * CFrame.new(0, -0.35, -0.68), BRONZE_ARMA, M.Metal)
	caixa(m, "Olhos", Vector3.new(0.9, 0.18, 0.1), elmo * CFrame.new(0, -0.15, -0.68), ESCURO)
	caixa(m, "Boca", Vector3.new(0.16, 0.55, 0.1), elmo * CFrame.new(0, -0.62, -0.66), ESCURO) -- a fenda em T do elmo coríntio
	caixa(m, "BaseCrista", Vector3.new(0.22, 0.2, 1.4), elmo * CFrame.new(0, 0.75, 0.05), CORES.ouro, M.Metal)
	for k = 0, 6 do
		local a = math.rad(-70 + k * 23)
		caixa(m, "Crista", Vector3.new(0.3, 0.75, 0.5), elmo * CFrame.Angles(a, 0, 0) * CFrame.new(0, 1.05, 0), CRISTA, M.Fabric)
	end
	-- grevas penduradas no poste e as armas
	for _, lado in LADOS do
		cilindro(m, "Greva", 1.5, 0.5, cf * CFrame.new(lado * 0.38, 1.6, -0.05) * VERTICAL, BRONZE_ARMA, M.Metal)
	end
	escudo(m, cf * CFrame.new(1.75, 1.9, -0.4) * CFrame.Angles(math.rad(-10), math.rad(-70), 0), 3.2)
	lanca(m, cf * CFrame.new(-1.3, 0.62, 0.6) * CFrame.Angles(math.rad(-6), 0, math.rad(4)), 8.5)
	return m
end

-- Panóplia na parede: escudo no meio, duas espadas cruzadas e duas lanças cruzadas atrás
local function panoplia(pai: Instance, cf: CFrame)
	local m = modelo(pai, "Panoplia")
	for _, lado in LADOS do
		lanca(m, cf * CFrame.new(lado * 3.2, -3.4, -0.12) * CFrame.Angles(0, 0, lado * math.rad(42)), 8.4)
		-- as duas espadas cruzadas em X atrás do escudo: as lâminas saem em cima, os cabos embaixo
		espada(m, cf * CFrame.new(0, 0.2, -0.25) * CFrame.Angles(0, 0, lado * math.rad(38)) * CFrame.new(0, 0.9, 0), 5.2)
	end
	escudo(m, cf * CFrame.new(0, 0, -0.45), 3.8)
	caixa(m, "Suporte", Vector3.new(0.5, 0.5, 0.3), cf * CFrame.new(0, 0, -0.15), CORES.madeiraEscura, M.Wood)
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

---------------------------------------------------------------------------------------------------------------
-- Estátua do Pensador: o corpo "Man" do Roblox posado (sentado na rocha, cotovelo direito no joelho esquerdo,
-- punho no queixo), em bronze, num pedestal de mármore com placa. cf no chão, a estátua olha para -Z do cf.
-- Os ângulos de POSE_PENSADOR saíram de uma busca no Studio (cotovelo no joelho, mão no queixo).
local r = math.rad
local POSE_PENSADOR: { [string]: CFrame } = {
	Waist = CFrame.Angles(r(-40), r(25), 0),
	Neck = CFrame.Angles(r(-10), r(-10), 0),
	RightHip = CFrame.Angles(r(85), 0, 0),
	LeftHip = CFrame.Angles(r(85), 0, 0),
	RightKnee = CFrame.Angles(r(-95), 0, 0),
	LeftKnee = CFrame.Angles(r(-95), 0, 0),
	RightShoulder = CFrame.Angles(r(100), r(45), r(-75)),
	RightElbow = CFrame.Angles(r(85), 0, 0),
	LeftShoulder = CFrame.Angles(r(30), 0, 0),
	LeftElbow = CFrame.Angles(r(40), 0, 0),
}
local BRONZE = Color3.fromRGB(150, 108, 58)
local ESCALA_PENSADOR = 1.7

-- Pose parada num corpo R15 feito com CreateHumanoidModelFromDescription: cada parte = a de cima * junta * ângulo
-- (as juntas são AnimationConstraint: Attachment0 na de cima). Devolve a raiz (em CFrame.identity).
local function posarCorpo(corpo: Model, pose: { [string]: CFrame }): BasePart
	local raiz = corpo:FindFirstChild("HumanoidRootPart") :: BasePart
	local filhos: { [Instance]: { AnimationConstraint } } = {}
	for _, j in corpo:GetDescendants() do
		if j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
			local de = (j.Attachment0 :: Attachment).Parent :: Instance
			filhos[de] = filhos[de] or {}
			table.insert(filhos[de], j)
		end
	end
	raiz.CFrame = CFrame.identity
	local function posar(p: BasePart)
		for _, j in filhos[p] or {} do
			local a0, a1 = j.Attachment0 :: Attachment, j.Attachment1 :: Attachment
			local filho = a1.Parent :: BasePart
			filho.CFrame = p.CFrame * a0.CFrame * (pose[j.Name] or CFrame.identity) * a1.CFrame:Inverse()
			posar(filho)
		end
	end
	posar(raiz)
	return raiz
end

local function pensador(pai: Instance, cf: CFrame)
	local m = modelo(pai, "Pensador")
	-- pedestal: base larga, corpo, friso de ouro e a placa na frente
	-- dois degraus, o corpo com frisos e cantoneiras, a cornija e a placa de bronze na frente
	caixa(m, "Degrau", Vector3.new(9.6, 0.4, 9.6), cf * CFrame.new(0, 0.2, 0), CORES.pisoBorda, M.Marble, true)
	caixa(m, "Degrau", Vector3.new(8.4, 0.4, 8.4), cf * CFrame.new(0, 0.6, 0), CORES.coluna, M.Marble, true)
	caixa(m, "FrisoDegrau", Vector3.new(8.46, 0.08, 8.46), cf * CFrame.new(0, 0.8, 0), CORES.ouro, M.Metal)
	caixa(m, "Pedestal", Vector3.new(6.6, 3.0, 6.6), cf * CFrame.new(0, 2.3, 0), CORES.coluna, M.Marble, true)
	for _, dx in LADOS do
		for _, dz in LADOS do
			caixa(m, "Cantoneira", Vector3.new(0.5, 2.96, 0.5), cf * CFrame.new(dx * 3.2, 2.3, dz * 3.2), CORES.parede, M.Marble)
		end
	end
	for _, y in { 0.95, 3.65 } do
		caixa(m, "FrisoPedestal", Vector3.new(6.72, 0.14, 6.72), cf * CFrame.new(0, y, 0), CORES.ouro, M.Metal)
	end
	caixa(m, "Cornija", Vector3.new(7.4, 0.25, 7.4), cf * CFrame.new(0, 3.85, 0), CORES.coluna, M.Marble, true)
	caixa(m, "TopoPedestal", Vector3.new(7.0, 0.3, 7.0), cf * CFrame.new(0, 4.05, 0), CORES.pisoBorda, M.Marble, true)
	caixa(m, "MolduraPlaca", Vector3.new(4.2, 1.5, 0.06), cf * CFrame.new(0, 2.3, -3.32), CORES.ouro, M.Metal)
	local placa = caixa(m, "Placa", Vector3.new(3.9, 1.2, 0.08), cf * CFrame.new(0, 2.3, -3.36), Color3.fromRGB(70, 52, 32), M.Metal)
	Pecas.texto(placa, Enum.NormalId.Front, "O PENSADOR", CORES.ouro)
	local topo = cf * CFrame.new(0, 4.2, 0)

	local Players = game:GetService("Players")
	local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MusculosConfig"))
	local d = Instance.new("HumanoidDescription")
	for parte, id in Config.AVATAR.partes do
		(d :: any)[parte] = id
	end
	local ok, corpo = pcall(Players.CreateHumanoidModelFromDescription, Players, d, Enum.HumanoidRigType.R15)
	if not ok or not corpo then
		warn("[Ambiente] estátua do pensador:", corpo)
		return
	end
	local raiz = posarCorpo(corpo, POSE_PENSADOR)
	-- vira estátua: tudo ancorado em bronze, sem juntas, humanoide, rosto nem roupa
	for _, p in corpo:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Color = BRONZE
			p.Material = M.Metal
			p.Reflectance = 0.12
			if p:IsA("MeshPart") then
				p.TextureID = ""
			end
		elseif p:IsA("Decal") or p:IsA("Constraint") or p:IsA("Humanoid") or p:IsA("Clothing") or p:IsA("BodyColors") then
			p:Destroy()
		end
	end
	raiz:Destroy()
	-- os músculos do jogo (as mesmas malhas dos jogadores), parados no meio do caminho: um Pensador de academia
	local okMusculos, erro = pcall(function()
		require(script.Parent:WaitForChild("Corpo")).musculosFixos(corpo, 0.6)
	end)
	if not okMusculos then
		warn("[Ambiente] músculos da estátua:", erro)
	end
	corpo.Name = "Estatua"
	corpo:ScaleTo(ESCALA_PENSADOR)
	-- os pés no topo do pedestal; a rocha vai do topo até o quadril
	local caixaCf, tamanho = corpo:GetBoundingBox()
	local pes = caixaCf.Position.Y - tamanho.Y / 2
	local quadril = corpo:FindFirstChild("LowerTorso") :: BasePart
	local deQuadril = Vector3.new(quadril.Position.X, 0, quadril.Position.Z)
	local alturaRocha = quadril.Position.Y - quadril.Size.Y / 2 - pes
	corpo:PivotTo(topo * CFrame.new(0, -pes, 0) * CFrame.new(-deQuadril) * corpo:GetPivot())
	-- (o quadril fica no meio do pedestal, a figura olha para -Z do cf)
	local s = ESCALA_PENSADOR
	-- rocha de bronze em blocos tortos (parece pedra fundida junto com a figura)
	local ROCHA = { Color3.fromRGB(104, 76, 44), Color3.fromRGB(92, 68, 40), Color3.fromRGB(116, 86, 50) }
	for i, b in {
		{ Vector3.new(2.6, 1, 1.6), Vector3.new(0, 0.5, 0.2), Vector3.new(0, 0, 0) },
		{ Vector3.new(2.2, 0.85, 1.3), Vector3.new(0.35, 0.42, 0.95), Vector3.new(0.05, 0.35, 0.06) },
		{ Vector3.new(1.4, 0.7, 1.2), Vector3.new(-0.9, 0.35, 0.8), Vector3.new(-0.08, -0.5, 0.1) },
		{ Vector3.new(1.2, 0.5, 1.0), Vector3.new(1.2, 0.25, 1.1), Vector3.new(0.1, 0.7, -0.08) },
		{ Vector3.new(0.9, 0.35, 0.8), Vector3.new(-1.2, 0.18, 1.5), Vector3.new(0, 0.4, 0.12) },
	} do
		local tamanho = Vector3.new(b[1].X * s, b[1].Y * alturaRocha, b[1].Z * s)
		local cfRocha = topo * CFrame.new(b[2].X * s, b[2].Y * alturaRocha, b[2].Z * s) * CFrame.Angles(b[3].X, b[3].Y, b[3].Z)
		caixa(m, "Rocha", tamanho, cfRocha, ROCHA[(i - 1) % #ROCHA + 1], M.Slate, i <= 2)
	end
	corpo.Parent = m
	-- luz de cima para a estátua não virar um vulto
	local luzP = caixa(m, "LuzEstatua", Vector3.one * 0.2, topo * CFrame.new(0, 12, -3), Color3.new(), nil)
	luzP.Transparency = 1
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 50
	spot.Range = 18
	spot.Brightness = 2.5
	spot.Color = Color3.fromRGB(255, 220, 170)
	spot.Parent = luzP
end

---------------------------------------------------------------------------------------------------------------
-- LOJA DO MARQUINHO, embaixo do mezanino (x de -129 a -92, z de 56 a 94; o teto fica 11 studs acima do piso).
-- Os dois lados abertos (+X para o salão e -Z para o jardim) são a entrada. Balcão de madeira com tampo de
-- mármore olhando para +X, o Marquinho atrás dele, a estante grande de equipamentos na parede do fundo (-X),
-- três armaduras de deuses brilhando na parede da frente (+Z), espadas, vitrine com a coroa de louros e letreiros.
-- O prompt de abrir a loja fica na peça "LugarMarquinho" (src/server/Economia.luau).
local DEUSES = {
	{ nome = "ZEUS", cor = Color3.fromRGB(110, 190, 255) },
	{ nome = "ARES", cor = Color3.fromRGB(255, 80, 60) },
	{ nome = "HÉRCULES", cor = Color3.fromRGB(255, 220, 120) },
}
local OURO_DEUS = Color3.fromRGB(255, 200, 70)

-- brilhinhos subindo de dentro de uma caixa invisível (o "Volume" solta de dentro dela toda)
local function brilho(pai: Instance, cf: CFrame, tamanho: Vector3, cor: Color3, taxa: number)
	local casca = caixa(pai, "Brilho", tamanho, cf, cor, nil)
	casca.Transparency = 1
	casca.CastShadow = false
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Color = ColorSequence.new(cor)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(1, 2)
	e.Speed = NumberRange.new(0.3, 0.8)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = taxa
	e.Parent = casca
end

-- armadura de deus: a de hoplita toda em ouro, a crista e os olhos acesos na cor do deus, um halo atrás,
-- brilhinhos, luz em volta e um holofote de cima. cf no chão, olhando para -Z do cf.
local function armaduraDeus(pai: Instance, cf: CFrame, deus: { nome: string, cor: Color3 })
	local m = modelo(pai, "ArmaduraDeus")
	caixa(m, "Pedestal", Vector3.new(4.2, 1, 3.8), cf * CFrame.new(0, 0.5, 0), ESCURO, M.Marble, true)
	caixa(m, "FrisoPedestal", Vector3.new(4.26, 0.12, 3.86), cf * CFrame.new(0, 0.88, 0), OURO_DEUS, M.Metal) -- abaixo do topo (1,0)
	caixa(m, "FrisoPedestal", Vector3.new(4.26, 0.12, 3.86), cf * CFrame.new(0, 0.08, 0), OURO_DEUS, M.Metal)
	local placa = caixa(m, "Placa", Vector3.new(2.6, 0.6, 0.06), cf * CFrame.new(0, 0.5, -1.93), Color3.fromRGB(60, 44, 24), M.Metal)
	Pecas.texto(placa, Enum.NormalId.Front, deus.nome, OURO_DEUS)
	local a = armadura(m, cf * CFrame.new(0, 1, 0))
	for _, p in a:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		if p.Name == "Crista" or p.Name == "Campo" then
			p.Color = deus.cor
			p.Material = M.Neon
		elseif p.Name == "Olhos" or p.Name == "Boca" then
			p.Color = deus.cor
			p.Material = M.Neon
		elseif p.Name == "Tira" then
			p.Color = if p.Color == COURO then Color3.fromRGB(250, 246, 236) else OURO_DEUS
			p.Material = M.Fabric
		elseif p.Material == M.Metal then
			p.Color = OURO_DEUS
			p.Reflectance = 0.3
		end
		p.CastShadow = false
	end
	-- halo: dois aros de neon atrás da armadura
	-- halo: um aro de neon atrás da armadura, feito de pedacinhos
	local centro = cf * CFrame.new(0, 6, 1.1)
	for k = 0, 23 do
		local a = k / 24 * math.pi * 2
		caixa(m, "Halo", Vector3.new(0.7, 0.18, 0.08), centro * CFrame.Angles(0, 0, a) * CFrame.new(0, 2.6, 0), deus.cor, M.Neon)
	end
	brilho(m, cf * CFrame.new(0, 4.4, 0), Vector3.new(3.4, 6, 2.6), deus.cor, 14)
	local l = Instance.new("PointLight")
	l.Color = deus.cor
	l.Range = 12
	l.Brightness = 1.2
	l.Shadows = false
	l.Parent = a:FindFirstChild("Couraca") or a.PrimaryPart
	local luzP = caixa(m, "Holofote", Vector3.new(1, 0.2, 1), cf * CFrame.new(0, 10.85, -1.5), ESCURO, M.Metal)
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Bottom
	spot.Angle = 40
	spot.Range = 14
	spot.Brightness = 3
	spot.Color = Color3.fromRGB(255, 236, 200)
	spot.Parent = luzP
end

-- coroa de louros de ouro (cf = centro dela, deitada)
local function coroa(pai: Instance, cf: CFrame, raio: number)
	for k = 0, 13 do
		local a = k / 14 * math.pi * 2
		for _, dy in { -0.05, 0.05 } do
			local folha = caixa(pai, "Louro", Vector3.new(0.09, 0.05, 0.3) * raio * 2.2,
				cf * CFrame.Angles(0, a, 0) * CFrame.new(0, dy * raio * 2, -raio) * CFrame.Angles(dy * 6, 0, 0.5), OURO_DEUS, M.Metal)
			folha.Reflectance = 0.3
		end
	end
end

-- miniaturas para as prateleiras (cf = em cima da prateleira, no meio da peça)
local MINIATURAS: { (Instance, CFrame) -> () } = {
	function(pai, cf) -- cinto enrolado com fivela de ouro
		cilindro(pai, "Cinto", 0.36, 0.9, cf * CFrame.new(0, 0.18, 0) * VERTICAL, Color3.fromRGB(110, 62, 34), M.Leather)
		cilindro(pai, "MioloCinto", 0.38, 0.62, cf * CFrame.new(0, 0.18, 0) * VERTICAL, Color3.fromRGB(60, 36, 22), M.Leather)
		caixa(pai, "Fivela", Vector3.new(0.3, 0.28, 0.06), cf * CFrame.new(0, 0.18, -0.46), OURO_DEUS, M.Metal)
	end,
	function(pai, cf) -- par de luvas
		for _, l in LADOS do
			caixa(pai, "Luva", Vector3.new(0.34, 0.42, 0.22), cf * CFrame.new(l * 0.22, 0.21, 0) * CFrame.Angles(0, 0, l * 0.12), Color3.fromRGB(170, 30, 34), M.Leather)
			caixa(pai, "Punho", Vector3.new(0.38, 0.1, 0.27), cf * CFrame.new(l * 0.23, 0.06, 0), Color3.fromRGB(240, 236, 226), M.Fabric)
		end
	end,
	function(pai, cf) -- pilha de toalhas
		for k = 0, 2 do
			Pecas.toalha(pai, cf * CFrame.new(0, 0.08 + k * 0.15, 0), if k % 2 == 0 then Color3.fromRGB(240, 236, 226) else CORES.pisoBorda)
		end
	end,
	function(pai, cf) -- pote de whey
		cilindro(pai, "Pote", 0.7, 0.6, cf * CFrame.new(0, 0.35, 0) * VERTICAL, Color3.fromRGB(30, 30, 34), M.SmoothPlastic)
		cilindro(pai, "Rotulo", 0.36, 0.62, cf * CFrame.new(0, 0.35, 0) * VERTICAL, OURO_DEUS, M.SmoothPlastic)
		cilindro(pai, "Tampa", 0.1, 0.5, cf * CFrame.new(0, 0.74, 0) * VERTICAL, Color3.fromRGB(200, 40, 40), M.SmoothPlastic)
	end,
	function(pai, cf) -- elmo de bronze com crista
		bola(pai, "Elmo", 0.62, (cf * CFrame.new(0, 0.31, 0)).Position, BRONZE_ARMA, M.Metal)
		caixa(pai, "Crista", Vector3.new(0.1, 0.24, 0.6), cf * CFrame.new(0, 0.66, 0.02), CRISTA, M.Fabric)
		caixa(pai, "Olhos", Vector3.new(0.4, 0.08, 0.04), cf * CFrame.new(0, 0.33, -0.3), ESCURO)
	end,
	function(pai, cf) -- munhequeiras e faixa enroladas
		for k, cor in { Color3.fromRGB(28, 28, 32), Color3.fromRGB(200, 36, 40), Color3.fromRGB(28, 28, 32) } do
			cilindro(pai, "Munhequeira", 0.2, 0.36, cf * CFrame.new((k - 2) * 0.32, 0.18, 0) * CFrame.Angles(0, 0, 0), cor, M.Fabric)
		end
	end,
	function(pai, cf) -- kettlebell de ferro
		bola(pai, "Kettlebell", 0.55, (cf * CFrame.new(0, 0.27, 0)).Position, CORES.anilha, M.Metal)
		cilindro(pai, "Alca", 0.42, 0.08, cf * CFrame.new(0, 0.62, 0), CORES.anilha, M.Metal)
		for _, l in LADOS do
			cilindro(pai, "Alca", 0.2, 0.08, cf * CFrame.new(l * 0.2, 0.52, 0) * VERTICAL, CORES.anilha, M.Metal)
		end
	end,
}

-- O Marquinho: o corpo "Man" do Roblox com os músculos do jogo quase no máximo, pele morena, short vermelho,
-- fazendo duplo bíceps atrás do balcão. Parado (tudo ancorado, como a estátua do Pensador). cf no chão, olhando
-- para -Z do cf.
local r2 = math.rad
local POSE_MARQUINHO: { [string]: CFrame } = {
	RightShoulder = CFrame.Angles(0, 0, r2(95)),
	LeftShoulder = CFrame.Angles(0, 0, r2(-95)),
	RightElbow = CFrame.Angles(0, 0, r2(100)),
	LeftElbow = CFrame.Angles(0, 0, r2(-100)),
	Neck = CFrame.Angles(r2(-5), 0, 0),
}
local PELE_MARQUINHO = Color3.fromRGB(176, 118, 80)
local SHORT_MARQUINHO = Color3.fromRGB(170, 30, 30)
local function marquinho(pai: Instance, cf: CFrame)
	local Players = game:GetService("Players")
	local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MusculosConfig"))
	local d = Instance.new("HumanoidDescription")
	for parte, id in Config.AVATAR.partes do
		(d :: any)[parte] = id
	end
	d.HeadColor, d.TorsoColor, d.LeftArmColor, d.RightArmColor = PELE_MARQUINHO, PELE_MARQUINHO, PELE_MARQUINHO, PELE_MARQUINHO
	d.LeftLegColor, d.RightLegColor = PELE_MARQUINHO, PELE_MARQUINHO
	local ok, corpo = pcall(Players.CreateHumanoidModelFromDescription, Players, d, Enum.HumanoidRigType.R15)
	if not ok or not corpo then
		warn("[Ambiente] Marquinho:", corpo)
		return
	end
	local raiz = posarCorpo(corpo, POSE_MARQUINHO)
	-- pele em tudo (a cabeça não pegava a cor da descrição) e o short no quadril e nas coxas (os músculos
	-- copiam a cor da parte onde ficam)
	for _, parte in corpo:GetChildren() do
		if parte:IsA("BasePart") then
			local short = parte.Name == "LowerTorso" or parte.Name == "LeftUpperLeg" or parte.Name == "RightUpperLeg"
			parte.Color = if short then SHORT_MARQUINHO else PELE_MARQUINHO
		end
	end
	for _, p in corpo:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
		elseif p:IsA("Constraint") or p:IsA("Humanoid") or p:IsA("Clothing") or p:IsA("BodyColors") then
			p:Destroy()
		end
	end
	raiz:Destroy()
	local okMusculos, erro = pcall(function()
		require(script.Parent:WaitForChild("Corpo")).musculosFixos(corpo, 0.9)
	end)
	if not okMusculos then
		warn("[Ambiente] músculos do Marquinho:", erro)
	end
	corpo.Name = "Marquinho"
	corpo:ScaleTo(1.5)
	local caixaCf, tamanho = corpo:GetBoundingBox()
	local pes = caixaCf.Position.Y - tamanho.Y / 2
	local tronco = corpo:FindFirstChild("UpperTorso") :: BasePart
	corpo:PivotTo(cf * CFrame.new(0, -pes, 0) * CFrame.new(-Vector3.new(tronco.Position.X, 0, tronco.Position.Z)) * corpo:GetPivot())
	-- a cabeça padrão vem com uma textura branca por cima (sai a textura e entra o rosto clássico) e o nome em cima
	local cabeca = corpo:FindFirstChild("Head") :: BasePart
	if cabeca:IsA("MeshPart") then
		cabeca.TextureID = ""
	end
	local rosto = Instance.new("Decal")
	rosto.Name = "face"
	rosto.Face = Enum.NormalId.Front
	rosto.Texture = "rbxasset://textures/face.png"
	rosto.Parent = cabeca
	local placa = Instance.new("BillboardGui")
	placa.Size = UDim2.fromOffset(220, 60)
	placa.StudsOffsetWorldSpace = Vector3.new(0, cabeca.Size.Y / 2 + 1.1, 0)
	placa.MaxDistance = 60
	placa.Parent = cabeca
	for i, texto in { "Marquinho", "Equipamentos" } do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, 0.5, 0)
		t.Position = UDim2.fromScale(0, (i - 1) * 0.5)
		t.Text = texto
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = if i == 1 then Color3.new(1, 1, 1) else OURO_DEUS
		t.TextStrokeTransparency = 0.3
		t.Parent = placa
	end
	corpo.Parent = pai
end

local function lojaMarquinho(pai: Instance)
	local m = modelo(pai, "LojaMarquinho")
	local yTeto = CHAO + MEZ.altura - 1
	-- tapete vermelho com borda de ouro, da entrada do salão até o balcão
	caixa(m, "BordaTapete", Vector3.new(22.6, 0.06, 32.6), CFrame.new(-104, CHAO + 0.03, 75), OURO_DEUS, M.Fabric)
	caixa(m, "Tapete", Vector3.new(22, 0.08, 32), CFrame.new(-104, CHAO + 0.04, 75), Color3.fromRGB(120, 24, 28), M.Fabric)
	caixa(m, "DesenhoTapete", Vector3.new(16, 0.09, 0.3), CFrame.new(-104, CHAO + 0.045, 63), OURO_DEUS, M.Fabric)
	caixa(m, "DesenhoTapete", Vector3.new(16, 0.09, 0.3), CFrame.new(-104, CHAO + 0.045, 87), OURO_DEUS, M.Fabric)

	-- balcão: madeira escura, tampo de mármore, frisos de ouro e a placa com o nome
	local xb, zb = -117, 75
	caixa(m, "Balcao", Vector3.new(1.8, 3.4, 14), CFrame.new(xb, CHAO + 1.7, zb), CORES.madeiraEscura, M.Wood, true)
	caixa(m, "TampoBalcao", Vector3.new(2.6, 0.3, 14.6), CFrame.new(xb, CHAO + 3.55, zb), Color3.fromRGB(52, 46, 42), M.Marble, true)
	for _, y in { 0.25, 3.0 } do
		caixa(m, "FrisoBalcao", Vector3.new(1.86, 0.14, 14.06), CFrame.new(xb, CHAO + y, zb), OURO_DEUS, M.Metal)
	end
	for _, dz in { -5.5, 5.5 } do
		caixa(m, "PainelBalcao", Vector3.new(0.08, 2, 2.6), CFrame.new(xb + 0.93, CHAO + 1.6, zb + dz), CORES.madeira, M.Wood)
	end
	local nome = caixa(m, "PlacaBalcao", Vector3.new(0.1, 1.2, 6.4), CFrame.new(xb + 0.94, CHAO + 1.65, zb), ESCURO, M.Marble)
	Pecas.texto(nome, Enum.NormalId.Right, "MARQUINHO", OURO_DEUS)
	-- em cima: vitrine pequena de munhequeiras, caixa registradora e um halter de ouro
	local yTampo = CHAO + 3.7
	caixa(m, "VidroBalcao", Vector3.new(1.6, 0.9, 3), CFrame.new(xb, yTampo + 0.45, zb - 4.6), Color3.fromRGB(200, 230, 240), M.Glass).Transparency = 0.6
	for k = 0, 2 do
		cilindro(m, "Munhequeira", 0.22, 0.4, CFrame.new(xb, yTampo + 0.2, zb - 5.6 + k), if k == 1 then Color3.fromRGB(200, 36, 40) else Color3.fromRGB(28, 28, 32), M.Fabric)
	end
	caixa(m, "Registradora", Vector3.new(1.1, 0.7, 1.2), CFrame.new(xb - 0.3, yTampo + 0.35, zb + 4.4), ESCURO, M.Metal)
	caixa(m, "TelaRegistradora", Vector3.new(0.5, 0.4, 0.9), CFrame.new(xb - 0.5, yTampo + 0.9, zb + 4.4) * CFrame.Angles(0, 0, math.rad(-20)), Color3.fromRGB(90, 220, 120), M.Neon)
	cilindro(m, "HalterOuro", 1.1, 0.14, CFrame.new(xb + 0.2, yTampo + 0.25, zb + 2.2) * CFrame.Angles(0, math.pi / 2, 0), OURO_DEUS, M.Metal)
	for _, dz in { -0.55, 0.55 } do
		cilindro(m, "AnilhaOuro", 0.2, 0.5, CFrame.new(xb + 0.2, yTampo + 0.25, zb + 2.2 + dz) * CFrame.Angles(0, math.pi / 2, 0), OURO_DEUS, M.Metal)
	end
	-- o Marquinho atrás do balcão, de frente para o salão (+X); quem chega perto do balcão vê o prompt
	task.spawn(marquinho, m, CFrame.new(xb - 3.6, CHAO, zb) * CFrame.Angles(0, -math.pi / 2, 0))
	local lugar = caixa(m, "LugarMarquinho", Vector3.new(1, 1, 1), CFrame.new(xb + 2, CHAO + 3, zb), Color3.new(), nil)
	lugar.Transparency = 1

	-- estante grande de equipamentos na parede do fundo (-X), atrás do Marquinho
	local xe, z1e, z2e = -128.2, 63, 87
	local altura = 8.6
	caixa(m, "FundoEstante", Vector3.new(0.3, altura, z2e - z1e), CFrame.new(xe - 0.5, CHAO + altura / 2, (z1e + z2e) / 2), CORES.madeiraEscura, M.Wood, true)
	caixa(m, "TopoEstante", Vector3.new(1.9, 0.4, z2e - z1e + 0.6), CFrame.new(xe + 0.2, CHAO + altura + 0.2, (z1e + z2e) / 2), CORES.madeiraEscura, M.Wood, true)
	caixa(m, "FrisoEstante", Vector3.new(1.94, 0.12, z2e - z1e + 0.64), CFrame.new(xe + 0.2, CHAO + altura, (z1e + z2e) / 2), OURO_DEUS, M.Metal)
	local vaos = 4
	local largura = (z2e - z1e) / vaos
	for k = 0, vaos do
		caixa(m, "LadoEstante", Vector3.new(1.4, altura, 0.3), CFrame.new(xe, CHAO + altura / 2, z1e + k * largura), CORES.madeiraEscura, M.Wood, true)
	end
	local sorteio = 0
	for nivel = 0, 3 do
		local y = CHAO + 0.4 + nivel * 2.05
		caixa(m, "Prateleira", Vector3.new(1.4, 0.15, z2e - z1e), CFrame.new(xe, y, (z1e + z2e) / 2), CORES.madeira, M.Wood, true)
		caixa(m, "FrisoPrateleira", Vector3.new(0.06, 0.19, z2e - z1e), CFrame.new(xe + 0.72, y, (z1e + z2e) / 2), OURO_DEUS, M.Metal)
		for v = 0, vaos - 1 do
			for k = 0, 2 do
				sorteio += 1
				local fazer = MINIATURAS[(sorteio * 5 + nivel) % #MINIATURAS + 1]
				fazer(m, CFrame.new(xe + 0.05, y + 0.08, z1e + v * largura + (k + 0.5) * largura / 3) * CFrame.Angles(0, -math.pi / 2, 0))
			end
		end
	end
	-- letreiro em cima da estante
	local letreiro = caixa(m, "Letreiro", Vector3.new(0.2, 1.5, 18), CFrame.new(xe - 0.3, CHAO + altura + 1.25, (z1e + z2e) / 2), ESCURO, M.Marble)
	Pecas.texto(letreiro, Enum.NormalId.Right, "⚔ EQUIPAMENTOS ⚔", OURO_DEUS)
	caixa(m, "MolduraLetreiro", Vector3.new(0.16, 1.7, 18.2), CFrame.new(xe - 0.36, CHAO + altura + 1.25, (z1e + z2e) / 2), OURO_DEUS, M.Metal)

	-- três armaduras de deuses na parede da frente (+Z), olhando para dentro da loja; espadas cruzadas entre elas
	for i, deus in DEUSES do
		armaduraDeus(m, CFrame.new(-125 + i * 10, CHAO, 91.2), deus)
	end
	for _, x in { -110, -100 } do
		local cf = CFrame.new(x, CHAO + 6.5, 93.6) -- o escudo olha para -Z (para dentro da loja)
		for _, l in LADOS do
			espada(m, cf * CFrame.new(0, 0, -0.25) * CFrame.Angles(0, 0, l * math.rad(38)) * CFrame.new(0, 0.7, 0), 3.4)
		end
		escudo(m, cf * CFrame.new(0, 0, -0.45), 2.4)
	end

	-- do lado do jardim (-Z): suporte de espadas e a vitrine com a coroa de louros
	local suporte = CFrame.new(-123, CHAO, 58.6) -- olha para +Z (para dentro da loja)
	caixa(m, "BaseSuporte", Vector3.new(6, 0.5, 1.2), suporte * CFrame.new(0, 0.25, 0), CORES.madeiraEscura, M.Wood, true)
	caixa(m, "TraveSuporte", Vector3.new(6, 0.25, 0.5), suporte * CFrame.new(0, 3.2, 0.2), CORES.madeiraEscura, M.Wood)
	for _, dx in { -2.9, 2.9 } do
		caixa(m, "PosteSuporte", Vector3.new(0.3, 3.4, 0.3), suporte * CFrame.new(dx, 1.7, 0.2), CORES.madeiraEscura, M.Wood)
	end
	for k = 0, 4 do
		espada(m, suporte * CFrame.new(-2.2 + k * 1.1, 1.5 + 1.02 + 0.08, 0) * CFrame.Angles(0, 0, math.pi), 1.8 + (k % 2) * 0.3)
	end
	local vitrine = CFrame.new(-113.5, CHAO, 59)
	caixa(m, "PedestalVitrine", Vector3.new(2.4, 3, 2.4), vitrine * CFrame.new(0, 1.5, 0), ESCURO, M.Marble, true)
	caixa(m, "FrisoVitrine", Vector3.new(2.46, 0.14, 2.46), vitrine * CFrame.new(0, 3, 0), OURO_DEUS, M.Metal)
	local vidro = caixa(m, "VidroVitrine", Vector3.new(2.2, 2, 2.2), vitrine * CFrame.new(0, 4.07, 0), Color3.fromRGB(200, 230, 240), M.Glass, true)
	vidro.Transparency = 0.7
	caixa(m, "TampaVitrine", Vector3.new(2.4, 0.15, 2.4), vitrine * CFrame.new(0, 5.12, 0), OURO_DEUS, M.Metal)
	caixa(m, "Almofada", Vector3.new(1.3, 0.3, 1.3), vitrine * CFrame.new(0, 3.25, 0), Color3.fromRGB(150, 20, 30), M.Fabric)
	coroa(m, vitrine * CFrame.new(0, 3.6, 0), 0.45)
	brilho(m, vitrine * CFrame.new(0, 4, 0), Vector3.new(1.6, 1.4, 1.6), OURO_DEUS, 6)

	-- letreiros pendurados nas duas entradas e vasos
	-- (a placa é mais grossa que a moldura: a face com o texto fica para fora e a moldura aparece em volta)
	for _, info in {
		{ CFrame.new(MEZ.x2 + 0.3, yTeto - 1.2, 65.5), Vector3.new(0.3, 1.4, 12), Vector3.new(0.2, 1.7, 12.3), Enum.NormalId.Right },
		{ CFrame.new(-120, yTeto - 1.2, MEZ.z1 - 0.3), Vector3.new(14, 1.4, 0.3), Vector3.new(14.3, 1.7, 0.2), Enum.NormalId.Front },
	} do
		local placa = caixa(m, "LetreiroLoja", info[2], info[1], ESCURO, M.Marble)
		Pecas.texto(placa, info[4], "LOJA DO MARQUINHO", OURO_DEUS)
		caixa(m, "MolduraLetreiroLoja", info[3], info[1], OURO_DEUS, M.Metal)
	end
	vaso(m, Vector3.new(-94.5, CHAO, 58.5), 0.8)
	luz(m, Vector3.new(-104, yTeto - 0.1, 62), 16, 1, Color3.fromRGB(255, 210, 150))
	luz(m, Vector3.new(-122, yTeto - 0.1, 62), 16, 1, Color3.fromRGB(255, 210, 150))
end

function Ambiente.construir(mapa: Model)
	local m = modelo(mapa, "Ambiente")
	jardim(m, Vector3.new(0, CHAO, 0))
	mezanino(m)
	lojaMarquinho(m)
	recepcao(m, 28, 74)
	areaCardio(m)
	pesosLivres(m)
	tapetePrincipal(m)
	-- piso de borracha embaixo dos aparelhos novos: atrás do Pensador (terra, arremesso e abdominal), a área de
	-- costas (remadas) e os racks do desenvolvimento
	tatame(m, Vector3.new(-55, CHAO, 0), 24, 52)
	tatame(m, Vector3.new(86.5, CHAO, 6), 56, 20)
	tatame(m, Vector3.new(-96, CHAO, -62), 32, 12)
	-- equipamentos soltos encostados nas paredes (onde antes ficavam bebedouros)
	caixasSalto(m, CFrame.new(-30, CHAO, D - 3))
	rackMedicineBalls(m, CFrame.new(W - 3, CHAO, 21) * CFrame.Angles(0, math.pi / 2, 0))
	rackMedicineBalls(m, CFrame.new(-121, CHAO, 30) * CFrame.Angles(0, -math.pi / 2, 0)) -- área dos pesos livres
	for _, z in { -63, -27, 9, 45 } do
		for _, lado in LADOS do
			estandarte(m, CFrame.new(lado * (W - 1.1), CHAO + 13, z) * CFrame.Angles(0, lado * math.pi / 2, 0))
		end
	end
	-- armas e armaduras antigas: armaduras embaixo dos estandartes, panóplias na parede da frente
	for _, z in { -27, 45 } do
		for _, lado in LADOS do
			armadura(m, CFrame.new(lado * (W - 6), CHAO, z) * CFrame.Angles(0, lado * math.pi / 2, 0))
		end
	end
	for _, x in { -75, -45, 60, 95 } do
		panoplia(m, CFrame.new(x, CHAO + 11, D - 1))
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
	-- onde antes só havia molduras vazias: equipamentos soltos e suportes de anilhas
	rackKettlebells(m, CFrame.new(-55, CHAO, -46) * CFrame.Angles(0, math.pi, 0)) -- de frente para o salão
	arvoreAnilhas(m, Vector3.new(-40, CHAO, -46))
	arvoreAnilhas(m, Vector3.new(-70, CHAO, -46))
	caixasSalto(m, CFrame.new(-55, CHAO, 52))
	magnesio(m, Vector3.new(-40, CHAO, 52))
	-- o piso vazio do lado do jardim: o Pensador olhando para o tapete (o corpo vem do Roblox: não segura o mapa)
	task.spawn(pensador, m, CFrame.new(-30, CHAO, 0) * CFrame.Angles(0, -math.pi / 2, 0))
end

return Ambiente
