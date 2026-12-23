--!strict
-- COMPLEXO OLÍMPICO construído (a planta e as medidas estão em src/shared/Complexo.luau): alameda, propileu, praça
-- com o Portal do Olimpo, teatro (fisiculturismo), palestra (powerlifting) e estádio (strongman), cada um com a sua
-- plateia, a entrada marcada e uma cerca entre quem assiste e quem compete. Os aparelhos e o palco são de cada prova.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Complexo"))
local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Templo = require(script.Parent:WaitForChild("Templo")) :: any
local Ambiente = require(script.Parent:WaitForChild("Ambiente")) :: any
local Decoracao = require(script.Parent:WaitForChild("Decoracao")) :: any

local Obra = {}

local MT = Enum.Material
local Y = C.Y
local ALTO = Y - Pecas.CHAO -- Templo.viga conta a altura a partir do piso do templo
local MARMORE = Color3.fromRGB(240, 228, 204)
local CREME = Color3.fromRGB(222, 200, 162)
local ARENITO = Color3.fromRGB(206, 172, 124)
local PEDRA = Color3.fromRGB(190, 160, 118)
local OCRE = Color3.fromRGB(214, 166, 104)
local SANGUE = Color3.fromRGB(142, 44, 36)
local AZUL = Color3.fromRGB(38, 88, 140)
local TELHA = Color3.fromRGB(178, 88, 58)
local AREIA = Color3.fromRGB(222, 192, 142)
local OURO = Pecas.CORES.ouro
local LETRA = Color3.fromRGB(255, 206, 96)
local LADOS = { -1, 1 }

local function modelo(pai: Instance, nome: string): Model
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = pai
	return m
end
-- caixa pelos cantos, com a altura contada do piso do complexo
local function caixa(pai: Instance, nome: string, x1: number, x2: number, y1: number, y2: number, z1: number, z2: number, cor: Color3, material: Enum.Material?, solida: boolean?): Part
	return (if solida then Pecas.parte else Pecas.enfeite)({ Name = nome, Size = Vector3.new(x2 - x1, y2 - y1, z2 - z1), CFrame = CFrame.new((x1 + x2) / 2, Y + (y1 + y2) / 2, (z1 + z2) / 2),
		Color = cor, Material = material or MT.SmoothPlastic }, pai)
end
local function disco(pai: Instance, nome: string, pos: Vector3, altura: number, diametro: number, cor: Color3, material: Enum.Material?, solido: boolean?): Part
	return (if solido then Pecas.parte else Pecas.enfeite)({ Name = nome, Shape = Enum.PartType.Cylinder, Size = Vector3.new(altura, diametro, diametro),
		CFrame = CFrame.new(pos + Vector3.new(0, altura / 2, 0)) * Pecas.VERTICAL, Color = cor, Material = material or MT.SmoothPlastic }, pai)
end

-- cerca baixa com corrimão de ouro e a parede invisível: quem assiste vê por cima e não entra (retas no X ou no Z)
local function cerca(pai: Instance, x1: number, z1: number, x2: number, z2: number)
	local m = modelo(pai, "Cerca")
	local a, b = math.min(x1, x2), math.max(x1, x2)
	local c, d = math.min(z1, z2), math.max(z1, z2)
	local g = 0.35
	caixa(m, "Mureta", a - g, b + g, 0, 2, c - g, d + g, MARMORE, nil, true)
	caixa(m, "Corrimao", a - g - 0.15, b + g + 0.15, 2, 2.25, c - g - 0.15, d + g + 0.15, OURO, MT.Metal)
	local guarda = caixa(m, "Guarda", a - 0.2, b + 0.2, 0, 16, c - 0.2, d + 0.2, MARMORE, nil, true)
	guarda.Transparency = 1
	guarda.CanQuery = false
end

-- letreiro entre duas colunas: marca a entrada de cada área. "giro" = para onde a frente olha (0 = norte)
local function portico(pai: Instance, x: number, z: number, vao: number, giro: number, nome: string, sub: string, cor: Color3)
	local m = modelo(pai, "Portico")
	local cf = CFrame.new(x, Y, z) * CFrame.Angles(0, giro, 0)
	for _, s in LADOS do
		Templo.coluna(m, (cf * CFrame.new(s * vao / 2, 0, 0)).Position, 13, 1.1)
	end
	local function peca(n: string, tam: Vector3, y: number, c: Color3, mat: Enum.Material?): Part
		return Pecas.enfeite({ Name = n, Size = tam, CFrame = cf * CFrame.new(0, y, 0), Color = c, Material = mat or MT.SmoothPlastic }, m)
	end
	peca("Arquitrave", Vector3.new(vao + 4, 1, 2.8), 13.5, MARMORE)
	peca("Fio", Vector3.new(vao + 4.3, 0.25, 3.1), 14.1, OURO, MT.Metal)
	local placa = peca("Letreiro", Vector3.new(vao + 3, 3.6, 2.2), 16, cor)
	peca("Cornija", Vector3.new(vao + 5, 0.7, 3.4), 18.1, MARMORE)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.MaxDistance = face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 30, 0.2, 260
		gui.Parent = placa
		for k, t in { { nome, 0.04, 0.62 }, { sub, 0.64, 0.3 } } do
			local texto = Instance.new("TextLabel")
			texto.BackgroundTransparency, texto.TextScaled = 1, true
			texto.Font = if k == 1 then Enum.Font.Antique else Enum.Font.Merriweather
			texto.TextColor3 = if k == 1 then LETRA else Color3.fromRGB(246, 236, 214)
			texto.Text = t[1] :: string
			texto.Position, texto.Size = UDim2.fromScale(0.04, t[2] :: number), UDim2.fromScale(0.92, t[3] :: number)
			texto.Parent = gui
		end
	end
end

-- arquibancada reta: "n" degraus subindo para longe da arena. cf = o pé do primeiro degrau, no meio; +Z sobe
local function arquibancada(pai: Instance, cf: CFrame, largura: number, n: number, fundo: number, sobe: number)
	local m = modelo(pai, "Arquibancada")
	for k = 1, n do
		local h = k * sobe
		local z = (k - 0.5) * fundo
		Pecas.parte({ Name = "Degrau", Size = Vector3.new(largura, h, fundo), CFrame = cf * CFrame.new(0, h / 2, z), Color = if k % 2 == 0 then CREME else ARENITO }, m)
		Pecas.enfeite({ Name = "Assento", Size = Vector3.new(largura + 0.1, 0.25, 1.1), CFrame = cf * CFrame.new(0, h - 0.05, z - fundo / 2 + 0.5), Color = MARMORE, CastShadow = false }, m)
	end
	-- costas e lados, com a guarda para ninguém cair
	local alto = n * sobe + 3
	Pecas.parte({ Name = "Costas", Size = Vector3.new(largura + 1.6, alto, 1), CFrame = cf * CFrame.new(0, alto / 2, n * fundo + 0.5), Color = OCRE }, m)
	Pecas.enfeite({ Name = "Topo", Size = Vector3.new(largura + 2.2, 0.5, 1.6), CFrame = cf * CFrame.new(0, alto + 0.25, n * fundo + 0.5), Color = MARMORE }, m)
	for _, s in LADOS do
		local lado = Pecas.parte({ Name = "Guarda", Size = Vector3.new(0.4, alto + 8, n * fundo), CFrame = cf * CFrame.new(s * (largura / 2 + 0.2), (alto + 8) / 2, n * fundo / 2), Color = MARMORE, Transparency = 1 }, m)
		lado.CanQuery = false
	end
end

local function estandarte(pai: Instance, x: number, z: number, cor: Color3)
	disco(pai, "Mastro", Vector3.new(x, Y, z), 20, 0.4, Pecas.CORES.metal, MT.Metal, true)
	for _, s in LADOS do
		caixa(pai, "Pano", x - 0.05, x + 0.05, 9, 19, math.min(z, z + s * 2.2), math.max(z, z + s * 2.2), cor, MT.Fabric)
	end
	caixa(pai, "Travessa", x - 0.15, x + 0.15, 19, 19.3, z - 2.6, z + 2.6, OURO, MT.Metal)
end

---------------------------------------------------------------------------------------------------------------
local function terreno(pai: Instance)
	local r, a = C.REGIAO, C.ALAMEDA
	local m = modelo(pai, "Pisos")
	caixa(m, "Piso", r.x1, r.x2, -5, 0, r.z1, r.z2, ARENITO, nil, true)
	caixa(m, "Alameda", a.x1, a.x2, -4, -0.02, a.z - a.meia, a.z + a.meia, ARENITO, nil, true)
	for _, s in LADOS do
		caixa(m, "MeioFio", a.x1, a.x2, -2, 0.4, a.z + s * (a.meia + 0.7) - 0.7, a.z + s * (a.meia + 0.7) + 0.7, MARMORE, nil, true)
	end
	for x = a.x1 + 8, a.x2 - 4, 8 do
		caixa(m, "Junta", x - 0.1, x + 0.1, -0.02, 0.02, a.z - a.meia, a.z + a.meia, PEDRA)
	end
	-- muro em volta (a oeste, aberto no propileu); do lado de fora a parede invisível de Templo.luau
	local function muro(x1: number, x2: number, z1: number, z2: number)
		caixa(m, "Muro", x1, x2, 0, 6, z1, z2, OCRE, nil, true)
		caixa(m, "PeDoMuro", x1 - 0.1, x2 + 0.1, 0, 1.6, z1 - 0.1, z2 + 0.1, SANGUE)
		caixa(m, "TopoDoMuro", x1 - 0.4, x2 + 0.4, 6, 6.6, z1 - 0.4, z2 + 0.4, MARMORE)
	end
	muro(r.x1, r.x2, r.z1, r.z1 + 1.4)
	muro(r.x1, r.x2, r.z2 - 1.4, r.z2)
	muro(r.x2 - 1.4, r.x2, r.z1 + 1.8, r.z2 - 1.8)
	muro(r.x1, r.x1 + 1.4, r.z1 + 1.8, a.z - 13)
	muro(r.x1, r.x1 + 1.4, a.z + 13, r.z2 - 1.8)
	-- caminhos de mármore da praça até cada entrada: mostram para onde ir
	for _, f in { { r.x1 + 4, 316, a.z - 5, a.z + 5 }, { 245, 255, 344, a.z - 5 }, { 245, 255, a.z + 5, 440 }, { 305, 316, 324, a.z - 5 }, { 305, 316, a.z + 5, 470 } } do
		caixa(m, "Caminho", f[1], f[2], 0, 0.05, f[3], f[4], MARMORE, MT.SmoothPlastic)
	end
end

local function entrada(pai: Instance)
	local m = modelo(pai, "Propileu")
	local r, a = C.REGIAO, C.ALAMEDA
	-- o arco da entrada, atravessado na alameda, com o nome nos dois lados
	Templo.arco(m, CFrame.new(r.x1 + 3, Y, a.z) * CFrame.Angles(0, math.pi / 2, 0), 13, 13)
	local nome = caixa(m, "Nome", r.x1 - 3, r.x1 + 9, 23.2, 26.6, a.z - 11, a.z + 11, SANGUE)
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		Pecas.texto(nome, face, "COMPLEXO OLÍMPICO", LETRA)
	end
	-- na boca da alameda, junto da via sacra, as placas que apontam o caminho
	for _, s in LADOS do
		local z = a.z + s * 8.6
		Decoracao.estatua(m, if s < 0 then "Discobolo" else "Hercules", nil, CFrame.new(42, Y - 1, z + s * 1.5) * CFrame.Angles(0, if s < 0 then math.pi else 0, 0), 1, 4.6, 3.4)
		for x = 70, 180, 22 do
			Templo.tocha(m, Vector3.new(x, Y - 1, z + s * 1.2), 1)
		end
		for x = 59, 170, 22 do
			Templo.cipreste(m, Vector3.new(x, Y - 1, a.z + s * 16), 32 + x % 5)
		end
	end
	portico(m, 25, a.z, 15.4, math.pi / 2, "COMPLEXO OLÍMPICO", "Competições e Portal do Olimpo", SANGUE)
end

-- PRAÇA: o Portal do Olimpo no meio (leva para a Escadaria: src/server/Escadaria.luau põe o painel e o aviso)
local function praca(pai: Instance)
	local m = modelo(pai, "Praca")
	local p = C.PORTAL
	disco(m, "Mosaico", p, 0.09, 44, SANGUE, MT.SmoothPlastic)
	disco(m, "Mosaico", p, 0.13, 42, CREME, MT.SmoothPlastic)
	disco(m, "Degrau", p, 0.8, 26, PEDRA, MT.Limestone, true)
	disco(m, "Degrau", p, 1.6, 22, MARMORE, nil, true)
	disco(m, "Selo", p, 1.66, 15, AZUL, MT.SmoothPlastic)
	disco(m, "Selo", p, 1.7, 13.6, CREME, MT.SmoothPlastic)
	-- o anel: dezoito aduelas em pé, com o véu de luz dentro; a frente olha para quem chega (oeste) e o verso, igual
	local centro = CFrame.new(p + Vector3.new(0, 11.4, 0)) * CFrame.Angles(0, math.pi / 2, 0)
	local n, raio = 18, 9
	for k = 0, n - 1 do
		local a = (k + 0.5) / n * math.pi * 2
		local cf = centro * CFrame.Angles(0, 0, a) * CFrame.new(raio, 0, 0)
		Pecas.parte({ Name = "Aduela", Size = Vector3.new(2.6, 2 * (raio + 1.3) * math.tan(math.pi / n) + 0.04, 2.6 + (k % 2) * 0.12), CFrame = cf, Color = if k % 2 == 0 then MARMORE else CREME }, m)
		Pecas.enfeite({ Name = "Fio", Size = Vector3.new(0.35, 2 * raio * math.tan(math.pi / n), 2.9), CFrame = cf * CFrame.new(-1.2, 0, 0), Color = OURO, Material = MT.Metal }, m)
	end
	local veu = Pecas.enfeite({ Name = "Veu", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 15.6, 15.6), CFrame = centro * CFrame.Angles(0, math.pi / 2, 0), Color = Color3.fromRGB(70, 130, 215), Material = MT.Neon, Transparency = 0.3, CastShadow = false }, m)
	local luz = Instance.new("PointLight")
	luz.Color, luz.Range, luz.Brightness = Color3.fromRGB(150, 195, 255), 30, 1.2
	luz.Parent = veu
	local brilho = Instance.new("ParticleEmitter")
	brilho.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	brilho.Color = ColorSequence.new(Color3.fromRGB(255, 230, 160))
	brilho.LightEmission = 1
	brilho.Size = NumberSequence.new(0.5, 0)
	brilho.Lifetime = NumberRange.new(1.5, 2.6)
	brilho.Rate = 14
	brilho.Speed = NumberRange.new(0.5, 2)
	brilho.EmissionDirection = Enum.NormalId.Right
	brilho.Parent = veu
	for _, s in LADOS do
		Decoracao.estatua(m, "Atlas", "ATLAS", CFrame.new(p + Vector3.new(0, 0, s * 17)) * CFrame.Angles(0, math.pi / 2, 0), 1.25, 5.4, 3.6)
		for _, sx in LADOS do
			Templo.tocha(m, p + Vector3.new(sx * 14, 0, s * 13), 1.2)
			Ambiente.bancoPedra(m, CFrame.new(p + Vector3.new(sx * 26, 0, s * 16)) * CFrame.Angles(0, math.pi / 2, 0))
		end
	end
	-- canteiros nos cantos livres do recinto (longe dos caminhos)
	for _, q in { { 201, 326, 13, 34 }, { 201, 468, 13, 44 }, { 301, 489, 16, 26 }, { 300, 306, 16, 26 }, { 344, 488, 40, 14 }, { 400, 488, 40, 14 } } do
		Decoracao.canteiro(m, Vector3.new(q[1], Y, q[2]), q[3], q[4])
	end
	for _, q in { { 201, 326 }, { 201, 456 }, { 201, 480 }, { 301, 489 }, { 300, 306 } } do
		Templo.cipreste(m, Vector3.new(q[1], Y + 0.6, q[2]), 26)
	end
	for _, z in { 371, 419 } do
		estandarte(m, 204, z, SANGUE)
		estandarte(m, 304, z, AZUL)
	end
end

-- TEATRO: degraus em meia volta em torno da orquestra, abertos no meio (a entrada, pela praça) e virados para o palco
local function teatro(pai: Instance)
	local m = modelo(pai, "Teatro")
	local t = C.TEATRO
	local c = t.plateia
	disco(m, "Orquestra", c, 0.08, t.raio * 2, CREME, MT.SmoothPlastic)
	disco(m, "Orquestra", c, 0.11, t.raio * 2 - 3, SANGUE, MT.SmoothPlastic)
	disco(m, "Orquestra", c, 0.14, t.raio * 2 - 4, CREME, MT.SmoothPlastic)
	local abre = math.rad(17) -- metade do corredor do meio, no ângulo
	local gomos = 7
	for _, s in LADOS do
		for k = 1, t.degraus do
			local r = t.raio + (k - 0.5) * t.fundo
			local h = k * t.sobe
			local passo = (math.pi / 2 - abre) / gomos
			for i = 1, gomos do
				local a = abre + (i - 0.5) * passo -- a partir do sul
				local pos = c + Vector3.new(s * math.sin(a) * r, 0, math.cos(a) * r)
				local cf = CFrame.lookAt(pos, c) -- -Z olha para a orquestra
				local e = (i % 2) * 0.02 -- (vizinhos nunca no mesmo plano)
				Pecas.parte({ Name = "Degrau", Size = Vector3.new(2 * (r + t.fundo / 2) * math.tan(passo / 2) + 0.05, h + e, t.fundo + e), CFrame = cf * CFrame.new(0, (h + e) / 2, 0),
					Color = if k % 2 == 0 then CREME else ARENITO }, m)
				Pecas.enfeite({ Name = "Assento", Size = Vector3.new(2 * r * math.tan(passo / 2) + 0.05, 0.25, 1.1), CFrame = cf * CFrame.new(0, h + e, -t.fundo / 2 + 0.6), Color = MARMORE, CastShadow = false }, m)
				if k == t.degraus then
					local fora = r + t.fundo / 2 + 0.5
					Pecas.parte({ Name = "MuroDeFora", Size = Vector3.new(2 * (fora + 0.5) * math.tan(passo / 2) + 0.05, h + 3 + e, 1), CFrame = CFrame.lookAt(c + Vector3.new(s * math.sin(a) * fora, (h + 3) / 2, math.cos(a) * fora), c + Vector3.new(0, (h + 3) / 2, 0)), Color = OCRE }, m)
					Pecas.enfeite({ Name = "Topo", Size = Vector3.new(2 * (fora + 0.8) * math.tan(passo / 2) + 0.05, 0.5 + e, 1.7), CFrame = CFrame.lookAt(c + Vector3.new(s * math.sin(a) * fora, h + 3.25, math.cos(a) * fora), c + Vector3.new(0, h + 3.25, 0)), Color = MARMORE }, m)
				end
			end
		end
		Templo.tocha(m, Vector3.new(c.X + s * 9, Y, c.Z + t.raio + t.degraus * t.fundo + 3), 1.2)
	end
	portico(m, c.X, c.Z + t.raio + t.degraus * t.fundo + 1, 15, math.pi, "TEATRO DE APOLO", "Fisiculturismo", SANGUE)
	-- entre o palco (e as coxias) e a plateia
	cerca(m, 219, 318.5, 281, 318.5)
	cerca(m, 219, 293, 219, 318.5)
	cerca(m, 281, 293, 281, 318.5)
end

-- PALESTRA: três fileiras de quatro tablados, a área de preparo coberta ao fundo e a plateia na frente (norte)
local function palestra(pai: Instance)
	local m = modelo(pai, "Palestra")
	local p = C.PALESTRA
	caixa(m, "Quadra", p.x1 + 0.6, p.x2 - 0.6, 0, 0.06, p.z1 + 0.6, p.z2 - 2, OCRE, MT.Sand)
	for lev, z in p.zs do
		for k, x in p.xs do
			caixa(m, "Borda", x - 7.6, x + 7.6, 0, 0.1, z - 7.4, z + 7.4, OURO, MT.Metal)
			caixa(m, "Tablado", x - 7.2, x + 7.2, 0, 0.14, z - 7, z + 7, if k % 2 == 1 then SANGUE else Color3.fromRGB(116, 74, 46), if k % 2 == 1 then MT.Fabric else MT.WoodPlanks)
		end
		-- o nome da fileira, dos dois lados
		for _, s in LADOS do
			local x = if s < 0 then p.x1 + 0.9 else p.x2 - 0.9
			local placa = caixa(m, "NomeFileira", x - 0.2, x + 0.2, 2.6, 4.6, z - 5.5, z + 5.5, AZUL)
			local titulo = if lev == "Agachamento" then "AGACHAMENTO" elseif lev == "Supino" then "SUPINO" else "LEVANTAMENTO TERRA"
			Pecas.texto(placa, Enum.NormalId.Left, titulo, LETRA)
			Pecas.texto(placa, Enum.NormalId.Right, titulo, LETRA)
		end
	end
	cerca(m, p.x1, p.z1, p.x2, p.z1)
	cerca(m, p.x1, p.z1, p.x1, p.z2 - 1.8)
	cerca(m, p.x2, p.z1, p.x2, p.z2 - 1.8)
	-- preparo: pórtico com telhado, árvores de anilhas, magnésio e bancos
	local z = p.preparo - 3
	for x = p.x1 + 4, p.x2 - 3, 11 do
		Templo.coluna(m, Vector3.new(x, Y, z), 12, 0.9)
	end
	Templo.viga(m, p.x1 + 2, z, p.x2 - 2, z, ALTO + 12, 2.6, 2.2, SANGUE)
	local telhado = Pecas.parte({ Name = "Telhado", Size = Vector3.new(p.x2 - p.x1 + 2, 0.8, 16.4), CFrame = CFrame.new((p.x1 + p.x2) / 2, Y + 15.9, z + 5.4) * CFrame.Angles(math.rad(8), 0, 0), Color = TELHA }, m)
	telhado.CanQuery = false
	caixa(m, "Fundo", p.x1, p.x2, 0, 14.2, p.z2 - 1.6, p.z2 - 1.3, OCRE)
	caixa(m, "BarraFundo", p.x1, p.x2, 0, 3, p.z2 - 1.75, p.z2 - 1.5, SANGUE)
	for k, x in { 221, 236, 264, 279 } do
		Ambiente.arvoreAnilhas(m, Vector3.new(x, Y, p.z2 - 5))
		Ambiente.bancoPedra(m, CFrame.new(x + (if k <= 2 then 7 else -7), Y, p.z2 - 3.4))
	end
	Ambiente.magnesio(m, Vector3.new(246, Y, p.z2 - 5))
	Ambiente.magnesio(m, Vector3.new(254, Y, p.z2 - 5))
	-- plateia em dois blocos, com a passagem no meio; os degraus sobem para o norte, de costas para a praça
	for _, s in LADOS do
		arquibancada(m, CFrame.new(250 + s * 22, Y, 438) * CFrame.Angles(0, math.pi, 0), 30, 4, 3, 1.4)
	end
	portico(m, 250, 424.5, 11.4, 0, "PALESTRA", "Powerlifting", SANGUE)
end

-- ESTÁDIO: a pista do transporte a oeste e as estações de pedra, sustentação e coluna a leste, na mesma areia
local function estadio(pai: Instance)
	local m = modelo(pai, "Estadio")
	local e = C.ESTADIO
	caixa(m, "Areia", e.x1 + 0.6, e.x2 - 0.6, 0, 0.06, e.z1 + 0.6, e.z2 - 0.6, AREIA, MT.Sand)
	local p = e.pista
	local x1, x2 = p.x - p.passo / 2, p.x + 3.5 * p.passo
	caixa(m, "Pista", x1, x2, 0, 0.1, p.z2 - 5, p.z1 + 5, Color3.fromRGB(196, 128, 88), MT.Sand)
	for k = 0, 4 do
		local x = x1 + k * p.passo
		caixa(m, "LinhaPista", x - 0.12, x + 0.12, 0, 0.14, p.z2 - 5, p.z1 + 5, MARMORE)
	end
	for _, f in { { p.z1 + 2.2, "LARGADA", 8.4 }, { p.z2 - 2.2, "VIRADA", -8.4 } } do
		local z = f[1] :: number
		caixa(m, "Linha", x1, x2, 0, 0.16, z - 0.3, z + 0.3, SANGUE)
		-- a faixa por cima, entre dois mastros
		for _, x in { x1 - 0.4, x2 + 0.4 } do
			disco(m, "Mastro", Vector3.new(x, Y, z), 10, 0.5, Pecas.CORES.metal, MT.Metal, true)
		end
		local faixa = caixa(m, "Faixa", x1 - 0.4, x2 + 0.4, 8, 10.4, z - 0.12, z + 0.12, SANGUE, MT.Fabric)
		Pecas.texto(faixa, Enum.NormalId.Front, f[2] :: string, LETRA)
		Pecas.texto(faixa, Enum.NormalId.Back, f[2] :: string, LETRA)
	end
	for m10 = 10, 90, 10 do -- marcas de distância entre as linhas
		caixa(m, "Metro", x1, x2, 0, 0.12, p.z1 - m10 - 0.08, p.z1 - m10 + 0.08, MARMORE)
	end
	for id, z in e.zs do
		local titulo = if id == "PedraAtlas" then "PEDRA DE ATLAS" elseif id == "EscudoAres" then "ESCUDO DE ARES" else "COLUNA DE HÉRCULES"
		for _, x in e.xs do
			disco(m, "Base", Vector3.new(x, Y, z), 0.1, 14, OURO, MT.Metal)
			disco(m, "Base", Vector3.new(x, Y, z), 0.13, 13.4, PEDRA, MT.Limestone)
		end
		-- marco com o nome da prova, na ponta da fileira
		local placa = caixa(m, "NomeProva", e.x2 - 1.1, e.x2 - 0.7, 3, 5.4, z - 7, z + 7, AZUL)
		Pecas.texto(placa, Enum.NormalId.Left, titulo, LETRA)
		caixa(m, "PeProva", e.x2 - 1, e.x2 - 0.8, 0, 3, z - 0.3, z + 0.3, Pecas.CORES.metal, MT.Metal)
	end
	cerca(m, e.x1, e.z1, e.x2, e.z1)
	cerca(m, e.x1, e.z2, e.x2, e.z2)
	cerca(m, e.x1, e.z1, e.x1, e.z2)
	cerca(m, e.x2, e.z1, e.x2, e.z2)
	-- plateia a leste (inteira) e ao norte
	arquibancada(m, CFrame.new(e.x2 + 5, Y, 397) * CFrame.Angles(0, math.pi / 2, 0), 118, 5, 3, 1.5)
	arquibancada(m, CFrame.new(368, Y, e.z1 - 4) * CFrame.Angles(0, math.pi, 0), 92, 4, 3, 1.5)
	portico(m, 311, 395, 15, math.pi / 2, "ESTÁDIO DE HÉRCULES", "Strongman", SANGUE)
	for _, z in { 340, 368, 424, 452 } do
		estandarte(m, 315.4, z, if z % 3 == 0 then AZUL else SANGUE)
	end
	for _, x in { 330, 372, 410 } do
		Templo.tocha(m, Vector3.new(x, Y, e.z2 + 4), 1.2)
	end
end

-- árvores do lado de fora do muro, na encosta (o platô abriu uma clareira no bosque) e ciprestes nos cantos
local function verde(pai: Instance)
	local m = modelo(pai, "Encosta")
	local r = C.REGIAO
	local rng = Random.new(77)
	for x = r.x1 + 62, r.x2 + 20, 21 do
		for _, z in { r.z1 - 20, r.z2 + 20 } do
			local px, pz = x + rng:NextNumber(-5, 5), z + rng:NextNumber(-6, 6)
			local pos = Vector3.new(px, (Templo.relevo(px, pz)) - 1, pz)
			if rng:NextNumber() < 0.5 then
				Templo.cipreste(m, pos, rng:NextNumber(36, 50))
			else
				Templo.oliveira(m, pos, rng:NextNumber(26, 34), rng:NextNumber(0, 6), true)
			end
		end
	end
	for z = r.z1, r.z2, 20 do
		local px, pz = r.x2 + rng:NextNumber(14, 30), z + rng:NextNumber(-6, 6)
		local pos = Vector3.new(px, (Templo.relevo(px, pz)) - 1, pz)
		if rng:NextNumber() < 0.6 then
			Templo.cipreste(m, pos, rng:NextNumber(38, 54))
		else
			Templo.oliveira(m, pos, rng:NextNumber(28, 36), rng:NextNumber(0, 6), true)
		end
	end
end

function Obra.construir(): Model
	local m = Instance.new("Model")
	m.Name = "Complexo"
	terreno(m)
	entrada(m)
	praca(m)
	teatro(m)
	palestra(m)
	estadio(m)
	verde(m)
	Decoracao.acalmarLuz(m)
	m.Parent = Workspace
	return m
end

return Obra
