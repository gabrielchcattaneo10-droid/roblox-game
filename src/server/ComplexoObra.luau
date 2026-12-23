--!strict
-- COMPLEXO OLÍMPICO construído (a planta e as medidas estão em src/shared/Complexo.luau; as peças e a direção visual em
-- src/server/Kit.luau): alameda, propileu, praça com o Portal do Olimpo e as três arenas:
--   ArenaFisiculturismo  Teatro de Apolo: fachada de cena, palco elevado, coxias, mesa dos juízes e plateia em meia volta
--   ArenaPowerlifting    Palestra: quatro plataformas, painel de cada uma, pórtico de preparo e arquibancada
--   ArenaStrongman       Estádio de Hércules: pista de transporte, quatro campos com o seu monumento, arco e arquibancada
-- Cada arena é um modelo completo, com o chão: src/server/Salas.luau faz cópias delas. Os aparelhos são de cada prova.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local C = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Complexo"))
local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Templo = require(script.Parent:WaitForChild("Templo")) :: any
local Ambiente = require(script.Parent:WaitForChild("Ambiente")) :: any
local Decoracao = require(script.Parent:WaitForChild("Decoracao")) :: any
local Kit = require(script.Parent:WaitForChild("Kit"))

local Obra = {}

local MT = Enum.Material
local Y = C.Y
local COR = Kit.COR
local LADOS = { -1, 1 }
local SUL, LESTE, OESTE = CFrame.Angles(0, math.pi, 0), CFrame.Angles(0, -math.pi / 2, 0), CFrame.Angles(0, math.pi / 2, 0) -- para onde a frente (-Z) olha

local modelo, disco = Kit.modelo, Kit.disco
-- caixa pelos cantos, com a altura contada do piso do complexo
local function caixa(pai: Instance, nome: string, x1: number, x2: number, y1: number, y2: number, z1: number, z2: number, cor: Color3, material: Enum.Material?, solida: boolean?): Part
	return Kit.caixa(pai, nome, Vector3.new(x2 - x1, y2 - y1, z2 - z1), CFrame.new((x1 + x2) / 2, Y + (y1 + y2) / 2, (z1 + z2) / 2), cor, material, solida)
end
local function chao(x: number, z: number, y: number?): Vector3
	return Vector3.new(x, Y + (y or 0), z)
end

---------------------------------------------------------------------------------------------------------------
-- PÚBLICO: gente sentada, parada (três peças cada; não projeta sombra)
local TUNICAS = { Color3.fromRGB(226, 216, 194), Color3.fromRGB(206, 190, 158), Color3.fromRGB(132, 48, 44), Color3.fromRGB(66, 88, 122), Color3.fromRGB(170, 134, 72), Color3.fromRGB(104, 110, 78) }
local PELES = { Color3.fromRGB(240, 200, 164), Color3.fromRGB(214, 166, 124), Color3.fromRGB(166, 112, 76), Color3.fromRGB(112, 74, 50) }
local rng = Random.new(2024)
local function sentar(pai: Instance, cf: CFrame) -- cf no assento, a frente é -Z
	local cor = TUNICAS[rng:NextInteger(1, #TUNICAS)]
	local giro = cf * CFrame.Angles(rng:NextNumber(-0.08, 0.05), rng:NextNumber(-0.25, 0.25), 0)
	local e = rng:NextNumber(0.92, 1.08)
	local corpo = Kit.caixa(pai, "Publico", Vector3.new(1.35, 1.6, 0.85) * e, giro * CFrame.new(0, 0.9 * e, 0.1), cor)
	local colo = Kit.caixa(pai, "Publico", Vector3.new(1.3, 0.6, 1.3) * e, giro * CFrame.new(0, 0.32, -0.6), cor:Lerp(Color3.new(), 0.12))
	local cabeca = Kit.caixa(pai, "Publico", Vector3.one * 1.05 * e, giro * CFrame.new(0, 2.2 * e, 0), PELES[rng:NextInteger(1, #PELES)])
	cabeca.Shape = Enum.PartType.Ball
	corpo.CastShadow, colo.CastShadow, cabeca.CastShadow = false, false, false
end

-- arquibancada reta de pedra: "n" degraus. cf = o pé do primeiro degrau, no meio; +Z sobe. "cheia" = chance do lugar ter gente
local function arquibancada(pai: Instance, cf: CFrame, largura: number, n: number, fundo: number, sobe: number, cheia: number)
	local m = modelo(pai, "Arquibancada")
	for k = 1, n do
		local h = k * sobe
		local z = (k - 0.5) * fundo
		Kit.caixa(m, "Degrau", Vector3.new(largura, h, fundo), cf * CFrame.new(0, h / 2, z), if k % 2 == 0 then COR.calcario else COR.travertino, nil, true)
		Kit.caixa(m, "Assento", Vector3.new(largura + 0.1, 0.28, 1.5), cf * CFrame.new(0, h - 0.04, z - fundo / 2 + 0.7), COR.marmore).CastShadow = false
		for i = 1, math.floor(largura / 2.6) do
			local x = -largura / 2 + (i - 0.5) * 2.6 + 0.4
			if rng:NextNumber() < cheia then
				sentar(m, cf * CFrame.new(x, h + 0.1, z - fundo / 2 + 1))
			end
		end
	end
	local alto = n * sobe + 2.6
	Kit.caixa(m, "Costas", Vector3.new(largura + 2.4, alto, 1.2), cf * CFrame.new(0, alto / 2, n * fundo + 0.6), COR.calcarioEscuro, nil, true)
	Kit.caixa(m, "Topo", Vector3.new(largura + 3.2, 0.6, 2), cf * CFrame.new(0, alto + 0.3, n * fundo + 0.6), COR.marmore)
	for _, s in LADOS do
		Kit.caixa(m, "Ilharga", Vector3.new(1.2, n * sobe + 0.9, n * fundo), cf * CFrame.new(s * (largura / 2 + 0.6), (n * sobe + 0.9) / 2, n * fundo / 2), COR.calcarioEscuro, nil, true)
		Kit.guarda(m, Vector3.new(0.4, alto + 8, n * fundo), cf * CFrame.new(s * (largura / 2 + 0.6), (alto + 8) / 2, n * fundo / 2))
	end
end

-- entrada de uma arena: duas colunas, entablamento com o nome gravado e frontão. A frente é -Z do cf
local function portico(pai: Instance, cf: CFrame, vao: number, alto: number, nome: string)
	local m = modelo(pai, "Portico")
	for _, s in LADOS do
		Kit.coluna(m, (cf * CFrame.new(s * vao / 2, 0, 0)).Position, alto, 1.25)
	end
	local friso = Kit.entablamento(m, cf * CFrame.new(0, alto, 0), vao + 5, 4.6, 3)
	Kit.gravar(friso, Enum.NormalId.Front, nome)
	Kit.gravar(friso, Enum.NormalId.Back, nome)
	Kit.frontao(m, cf * CFrame.new(0, alto + 4.6, 0), vao + 6, 3.6, 2.6)
end

local function refletor(pai: Instance, pos: Vector3, alvo: Vector3, brilho: number?, abre: number?)
	local cf = CFrame.lookAt(pos, alvo)
	local corpo = Kit.peca(pai, "Refletor", Vector3.new(2.3, 2.3, 3.1), cf, COR.bronze, MT.Metal)
	corpo.CastShadow = false
	local lente = Kit.caixa(pai, "Lente", Vector3.new(0.2, 1.6, 1.6), cf * CFrame.new(0, -0.2, -1.12) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(255, 236, 200), MT.Neon)
	lente.Shape = Enum.PartType.Cylinder
	if brilho then
		local l = Instance.new("SpotLight")
		l.Face, l.Angle, l.Range, l.Brightness, l.Color, l.Shadows = Enum.NormalId.Front, abre or 40, 60, brilho, Color3.fromRGB(255, 228, 186), false
		l.Parent = corpo
	end
end


---------------------------------------------------------------------------------------------------------------
local function terreno(pai: Instance)
	local r, a = C.REGIAO, C.ALAMEDA
	local m = modelo(pai, "Pisos")
	caixa(m, "Piso", r.x1, r.x2, -5, 0, r.z1, r.z2, COR.travertino, nil, true)
	caixa(m, "Alameda", a.x1, a.x2, -4, -0.02, a.z - a.meia, a.z + a.meia, COR.travertino, nil, true)
	for _, s in LADOS do
		caixa(m, "MeioFio", a.x1, a.x2, -2, 0.4, a.z + s * (a.meia + 0.7) - 0.7, a.z + s * (a.meia + 0.7) + 0.7, COR.marmore, nil, true)
	end
	for x = a.x1 + 8, a.x2 - 4, 8 do
		caixa(m, "Junta", x - 0.1, x + 0.1, -0.02, 0.02, a.z - a.meia, a.z + a.meia, COR.calcarioEscuro)
	end
	-- muro em volta (a oeste, aberto no propileu); do lado de fora a parede invisível de Templo.luau
	local function muro(x1: number, x2: number, z1: number, z2: number)
		caixa(m, "Muro", x1, x2, 0, 7, z1, z2, COR.calcario, nil, true)
		caixa(m, "PeDoMuro", x1 - 0.2, x2 + 0.2, 0, 1.4, z1 - 0.2, z2 + 0.2, COR.calcarioEscuro)
		caixa(m, "TopoDoMuro", x1 - 0.4, x2 + 0.4, 7, 7.7, z1 - 0.4, z2 + 0.4, COR.marmore)
	end
	muro(r.x1, r.x2, r.z1, r.z1 + 1.4)
	muro(r.x1, r.x2, r.z2 - 1.4, r.z2)
	muro(r.x2 - 1.4, r.x2, r.z1 + 1.8, r.z2 - 1.8)
	muro(r.x1, r.x1 + 1.4, r.z1 + 1.8, a.z - 13)
	muro(r.x1, r.x1 + 1.4, a.z + 13, r.z2 - 1.8)
	-- caminhos claros da praça até cada entrada: mostram para onde ir
	for _, f in { { r.x1 + 4, 306, a.z - 5, a.z + 5 }, { 244, 256, 350, a.z - 5 }, { 244, 256, a.z + 5, 425 } } do
		caixa(m, "Caminho", f[1] - 0.6, f[2] + 0.6, 0, 0.04, f[3] - 0.6, f[4] + 0.6, COR.calcarioEscuro)
		caixa(m, "Caminho", f[1], f[2], 0, 0.07, f[3], f[4], COR.marmore)
	end
end

local function entrada(pai: Instance)
	local m = modelo(pai, "Propileu")
	local r, a = C.REGIAO, C.ALAMEDA
	-- o propileu: quatro colunas de frente para a alameda, com o frontão e a palavra gravada dos dois lados
	local cf = CFrame.new(r.x1 + 3, Y, a.z) * OESTE
	for _, dx in { -17, -8.5, 8.5, 17 } do
		for _, dz in { -3.4, 3.4 } do
			Kit.coluna(m, (cf * CFrame.new(dx, 0, dz)).Position, 21, 1.5)
		end
	end
	local friso = Kit.entablamento(m, cf * CFrame.new(0, 21, 0), 39, 6, 10)
	Kit.gravar(friso, Enum.NormalId.Front, "COMPLEXO OLÍMPICO")
	Kit.gravar(friso, Enum.NormalId.Back, "COMPLEXO OLÍMPICO")
	Kit.frontao(m, cf * CFrame.new(0, 27, 0), 41, 8, 10)
	Kit.peca(m, "Louro", Vector3.new(5, 5, 0.7), cf * CFrame.new(0, 30.2, -3.4), COR.ouro, MT.Metal)
	Kit.peca(m, "Louro", Vector3.new(5, 5, 0.7), cf * CFrame.new(0, 30.2, 3.4), COR.ouro, MT.Metal)
	-- a alameda: tochas e ciprestes; na boca, dois atletas e o pórtico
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
	portico(m, CFrame.new(25, Y, a.z) * LESTE, 16, 13, "COMPLEXO OLÍMPICO")
end

-- PRAÇA: o Portal do Olimpo no meio (leva para a Escadaria: src/server/EscadariaObra.luau põe o aviso)
local function praca(pai: Instance)
	local m = modelo(pai, "Praca")
	local p = C.PORTAL
	for k, f in { { 46, COR.calcarioEscuro }, { 44.6, COR.marmore }, { 38, COR.vinho }, { 37, COR.calcario } } do
		disco(m, "Mosaico", p, 0.08 + k * 0.03, f[1] :: number, f[2] :: Color3)
	end
	disco(m, "Degrau", p, 0.8, 28, COR.calcarioEscuro, nil, true)
	disco(m, "Degrau", p, 1.6, 24, COR.marmore, nil, true)
	disco(m, "Selo", p, 1.66, 16, COR.ouro, MT.Metal)
	disco(m, "Selo", p, 1.7, 15.2, COR.egeu)
	-- o portal: arco de pedra sobre quatro colunas, com o véu de luz dentro; a frente olha para quem chega (oeste)
	local cf = CFrame.new(p + Vector3.new(0, 1.6, 0)) * OESTE
	for _, s in LADOS do
		for _, dz in { -1.6, 1.6 } do
			Kit.coluna(m, (cf * CFrame.new(s * 8.8, 0, dz)).Position, 11, 0.95)
		end
		Kit.caixa(m, "Imposta", Vector3.new(4.2, 1, 6), cf * CFrame.new(s * 8.8, 11.5, 0), COR.marmore, nil, true)
	end
	Kit.peca(m, "Arco", Vector3.new(20, 10, 4.4), cf * CFrame.new(0, 17, 0), COR.marmore)
	Kit.peca(m, "Louro", Vector3.new(4.6, 4.6, 0.8), cf * CFrame.new(0, 20.8, -2.4), COR.ouro, MT.Metal)
	Kit.peca(m, "Louro", Vector3.new(4.6, 4.6, 0.8), cf * CFrame.new(0, 20.8, 2.4), COR.ouro, MT.Metal)
	Kit.peca(m, "Acroterio", Vector3.new(5.5, 5.5, 1), cf * CFrame.new(0, 24.6, 0), COR.ouro, MT.Metal)
	local azul = Color3.fromRGB(96, 146, 214)
	local veu = Kit.caixa(m, "Veu", Vector3.new(14.4, 12, 0.3), cf * CFrame.new(0, 6, 0), azul, MT.Neon)
	local alto = Kit.caixa(m, "Veu", Vector3.new(0.3, 14.4, 14.4), cf * CFrame.new(0, 12, 0) * CFrame.Angles(0, math.pi / 2, 0), azul, MT.Neon)
	alto.Shape = Enum.PartType.Cylinder
	veu.Transparency, alto.Transparency, veu.CastShadow, alto.CastShadow = 0.45, 0.45, false, false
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
	brilho.Parent = veu
	for _, s in LADOS do
		Decoracao.estatua(m, "Atlas", nil, CFrame.new(p + Vector3.new(0, 0, s * 18)) * OESTE, 1.25, 5.4, 3.6)
		for _, sx in LADOS do
			Kit.braseiro(m, p + Vector3.new(sx * 15, 0, s * 13), 5)
			Ambiente.bancoPedra(m, CFrame.new(p + Vector3.new(sx * 27, 0, s * 16)) * OESTE)
		end
	end
	-- canteiros nos cantos livres do recinto (longe dos caminhos)
	for _, q in { { 200, 356, 12, 34 }, { 200, 468, 11, 60 }, { 306, 360, 14, 22 }, { 306, 440, 14, 40 }, { 345, 494, 40, 16 }, { 408, 494, 40, 16 } } do
		Decoracao.canteiro(m, Vector3.new(q[1], Y, q[2]), q[3], q[4])
	end
	for _, q in { { 200, 356 }, { 200, 450 }, { 200, 486 }, { 306, 360 }, { 306, 448 }, { 345, 494 }, { 395, 494 }, { 421, 494 } } do
		Templo.cipreste(m, Vector3.new(q[1], Y + 0.6, q[2]), 26)
	end
end

---------------------------------------------------------------------------------------------------------------
-- TEATRO DE APOLO (fisiculturismo). O fundo onde os corpos aparecem é escuro e liso de propósito: pano vinho, piso noite.
local function teatro(pai: Instance): Model
	local m = modelo(pai, "ArenaFisiculturismo")
	local t = C.TEATRO
	local c, pal = t.plateia, t.palco
	local x1, x2 = pal.X - t.largura / 2, pal.X + t.largura / 2
	local z1, z2 = pal.Z - t.fundo / 2, pal.Z + t.fundo / 2
	local h = t.alto
	local fora = t.raio + t.degraus * t.fundoDegrau
	caixa(m, "Chao", x1 - 17, x2 + 17, -3, 0.06, 229, c.Z + fora + 3, COR.travertino, nil, true)

	-- PALCO: base moldurada, piso escuro com filete de ouro, escadaria da frente e escadas das coxias
	local palco = modelo(m, "Palco")
	caixa(palco, "Base", x1, x2, 0, h - 0.5, 231, z2, COR.calcario, nil, true)
	caixa(palco, "Rodape", x1 - 0.5, x2 + 0.5, 0, 0.7, z2 - 1, z2 + 0.5, COR.calcarioEscuro)
	caixa(palco, "Borda", x1 - 0.6, x2 + 0.6, h - 0.5, h, 231, z2 + 0.6, COR.marmore, nil, true)
	caixa(palco, "Fio", x1 + 1.4, x2 - 1.4, h - 0.1, h + 0.03, z1 + 0.6, z2 - 1.2, COR.ouro, MT.Metal)
	caixa(palco, "Piso", x1 + 1.8, x2 - 1.8, h - 0.1, h + 0.05, z1 + 1, z2 - 1.6, COR.noite)
	for k = 0, 13 do -- painéis entre pilastras na frente do palco (menos na escadaria)
		local x = x1 + 2.7 + k * (t.largura - 5.4) / 13
		if math.abs(x - pal.X) > 8.5 then
			caixa(palco, "Pilastra", x - 0.45, x + 0.45, 0.7, h - 0.5, z2, z2 + 0.3, COR.marmore)
		end
	end
	disco(palco, "Medalhao", Vector3.new(pal.X, Y + h, t.marca), 0.07, 15, COR.ouro, MT.Metal)
	disco(palco, "Medalhao", Vector3.new(pal.X, Y + h, t.marca), 0.09, 14.4, COR.bronze:Lerp(COR.noite, 0.4))
	disco(palco, "Medalhao", Vector3.new(pal.X, Y + h, t.marca), 0.11, 11, COR.noite)
	for k = 1, 5 do
		caixa(palco, "Escada", pal.X - 7.5, pal.X + 7.5, 0, h - k * 0.67, z2 + 0.6 + (k - 1) * 1.15, z2 + 0.6 + k * 1.15, if k % 2 == 0 then COR.marmore else COR.calcario, nil, true)
	end
	for _, s in LADOS do
		caixa(palco, "Corrimao", pal.X + s * 8.1 - 0.6, pal.X + s * 8.1 + 0.6, 0, h - 0.6, z2 + 0.6, z2 + 3.4, COR.calcario, nil, true)
		Kit.braseiro(palco, chao(pal.X + s * 13, z2 + 2.6), 5, 0.4)
		for k = 1, 6 do -- da coxia para o palco
			local a, b = pal.X + s * (t.largura / 2 + (k - 1) * 1.15), pal.X + s * (t.largura / 2 + k * 1.15)
			caixa(palco, "Escada", math.min(a, b), math.max(a, b), 0, h - k * 0.57, 266, 274, if k % 2 == 0 then COR.marmore else COR.calcario, nil, true)
		end
	end

	-- FACHADA DE CENA: dois andares, arco do meio com o pano, estátuas nos nichos e o frontão com o louro
	local cena = modelo(m, "Cena")
	local base = Y + h
	caixa(cena, "Parede", x1, x2, h, h + 27, 231, 236, COR.calcario, nil, true)
	caixa(cena, "Socalco", x1, x2, h, h + 1.6, 236, 238.4, COR.calcarioEscuro, nil, true)
	-- o vão do meio: molduras, pano vinho e a coroa de louros
	caixa(cena, "Vao", pal.X - 17, pal.X + 17, h + 0.1, h + 22.5, 236, 236.6, COR.noite)
	for k = 0, 3 do
		Kit.peca(cena, "Cortina", Vector3.new(8.9, 22, 1.5), CFrame.new(pal.X - 12.9 + k * 8.6, base + 11.2, 237.2), COR.vinho, MT.Fabric)
	end
	Kit.peca(cena, "Louro", Vector3.new(9, 9, 0.9), CFrame.new(pal.X, base + 16, 238.6), COR.ouro, MT.Metal)
	for k = 0, 2 do
		Kit.peca(cena, "Sanefa", Vector3.new(11.6, 4.4, 2.2), CFrame.new(pal.X - 11.4 + k * 11.4, base + 23, 238.8), COR.vinho:Lerp(Color3.new(), 0.18), MT.Fabric)
	end
	for _, s in LADOS do
		Kit.coluna(cena, Vector3.new(pal.X + s * 19, base, 241), 23.4, 1.7, nil, true)
		Kit.coluna(cena, Vector3.new(pal.X + s * 36, base, 241), 23.4, 1.7, nil, true)
		-- o nicho com a estátua, e em cima dele o painel de bronze
		local nx = pal.X + s * 27.5
		Kit.peca(cena, "Nicho", Vector3.new(12, 20, 4.4), CFrame.new(nx, base + 11.6, 238), COR.marmore)
		caixa(cena, "Peanha", nx - 2.6, nx + 2.6, h, h + 3.4, 238.6, 243, COR.calcarioEscuro, nil, true)
		caixa(cena, "PeanhaTopo", nx - 2.9, nx + 2.9, h + 3.4, h + 3.9, 238.3, 243.3, COR.ouro, MT.Metal)
		Decoracao.escultura(cena, if s < 0 then "Hercules" else "Discobolo", CFrame.new(nx, base + 3.9, 240.8) * SUL, 1.25)
	end
	local friso = Kit.entablamento(cena, CFrame.new(pal.X, base + 23.4, 239.4), t.largura + 2, 8, 7)
	Kit.gravar(friso, Enum.NormalId.Back, "TEATRO DE APOLO", nil, 0.86)
	Kit.frontao(cena, CFrame.new(pal.X, base + 31.4, 239.4), 46, 10, 6, COR.vinho)
	Kit.peca(cena, "Louro", Vector3.new(6.4, 6.4, 1), CFrame.new(pal.X, base + 35.2, 242), COR.ouro, MT.Metal)
	for _, s in LADOS do
		local ax = pal.X + s * 31
		caixa(cena, "Atico", ax - 8, ax + 8, h + 31.4, h + 35, 236.4, 242, COR.calcario)
		caixa(cena, "AticoTopo", ax - 8.5, ax + 8.5, h + 35, h + 35.6, 236, 242.4, COR.marmore)
		Kit.braseiro(cena, Vector3.new(pal.X + s * 36, base + 35.6, 239.4), 5, 0)
	end

	-- LUZ DE CENA: uma trave de bronze sobre a boca do palco, em dois pilares; três luzes acesas bastam para o palco todo
	local luz = modelo(m, "LuzDeCena")
	local topo = h + 27
	for _, s in LADOS do
		Kit.coluna(luz, chao(pal.X + s * (t.largura / 2 + 3.4), 279), topo - 1, 1.3)
		caixa(luz, "Imposta", pal.X + s * 41.4 - 2, pal.X + s * 41.4 + 2, topo - 1, topo, 277, 281, COR.marmore)
	end
	for _, dy in { 0.3, 2.3 } do
		for _, dz in { 278, 280 } do
			local barra = Kit.caixa(luz, "Trave", Vector3.new(t.largura + 9, 0.35, 0.35), CFrame.new(pal.X, Y + topo + dy, dz), COR.bronze, MT.Metal)
			barra.Shape = Enum.PartType.Cylinder
		end
	end
	for x = x1 - 2, x2 + 2, 5 do
		Kit.caixa(luz, "Montante", Vector3.new(0.25, 2.9, 0.25), CFrame.new(x, Y + topo + 1.3, 278) * CFrame.Angles(0, 0, if x % 2 == 0 then 0.9 else -0.9), COR.bronze, MT.Metal)
	end
	for k = -4, 4 do
		local forte = k == -3 or k == 0 or k == 3
		refletor(luz, Vector3.new(pal.X + k * 8, Y + topo - 1, 279), Vector3.new(pal.X + k * 6.4, Y + h + 2, t.marca), if forte then 0.6 else nil, 62)
	end
	for k = -3, 3 do -- a ribalta: no chão, na frente do palco (abaixo da linha dos pés, para não tapar ninguém)
		if math.abs(k) > 0 then
			refletor(luz, Vector3.new(pal.X + (if k < 0 then -7 else 7) + k * 9, Y + 1.2, z2 + 2.6), Vector3.new(pal.X + k * 9, Y + h + 6, t.marca), nil)
		end
	end

	-- COXIAS: a área de preparo de cada lado, coberta, com espelho de bronze, pesos e bancos
	for _, s in LADOS do
		local cx = modelo(m, "Coxia")
		local dentro, borda = pal.X + s * 41, pal.X + s * 53.5
		local a, b = math.min(dentro, borda), math.max(dentro, borda)
		caixa(cx, "Fundo", a, b, 0, 12, 231, 232.2, COR.calcario, nil, true)
		caixa(cx, "Lado", borda - 0.6, borda + 0.6, 0, 12, 231, 265, COR.calcario, nil, true)
		caixa(cx, "Barra", borda - s * 0.8 - 0.2, borda - s * 0.8 + 0.2, 0, 3, 232.2, 265, COR.vinho)
		for _, z in { 240, 252, 264 } do
			Kit.coluna(cx, chao(dentro, z), 12, 0.85)
		end
		caixa(cx, "Viga", dentro - 1, dentro + 1, 12, 13.4, 231, 266, COR.marmore)
		caixa(cx, "Laje", a - 0.6, b + 0.6, 13.4, 14, 230.4, 266.6, COR.calcario).CanQuery = false
		caixa(cx, "Cimalha", a - 1.2, b + 1.2, 14, 14.6, 229.8, 267.2, COR.marmore)
		local ex = borda - s * 0.9
		for _, z in { 247, 257 } do
			caixa(cx, "Moldura", ex - 0.25, ex + 0.25, 1.4, 9, z - 2.6, z + 2.6, COR.ouro, MT.Metal)
			local espelho = caixa(cx, "Espelho", ex - 0.32, ex + 0.32, 1.8, 8.6, z - 2.2, z + 2.2, Color3.fromRGB(196, 190, 176), MT.Metal)
			espelho.Reflectance = 0.35
		end
		Ambiente.bancoPedra(cx, CFrame.new(pal.X + s * 47, Y, 234.6))
		Ambiente.magnesio(cx, chao(pal.X + s * 51, 240))
		Ambiente.arvoreAnilhas(cx, chao(pal.X + s * 50, 262))
	end

	-- MESA DOS JUÍZES, entre o palco e a plateia: Ares, Atena e Apolo
	local mesa = modelo(m, "MesaJuizes")
	local mz = t.juizes + 4
	caixa(mesa, "Estrado", pal.X - 11, pal.X + 11, 0, 0.8, mz - 2.4, mz + 5, COR.calcarioEscuro, nil, true)
	caixa(mesa, "Pano", pal.X - 9.6, pal.X + 9.6, 0.8, 3.6, mz - 1, mz + 1, COR.vinho, MT.Fabric, true)
	caixa(mesa, "Tampo", pal.X - 10, pal.X + 10, 3.6, 3.95, mz - 1.4, mz + 1.4, COR.marmore, nil, true)
	for k, nome in { "ARES", "ATENA", "APOLO" } do
		local x = pal.X + (k - 2) * 6.4
		local placa = caixa(mesa, "NomeJuiz", x - 1.9, x + 1.9, 1.4, 2.9, mz - 1.15, mz - 0.95, COR.bronze, MT.Metal)
		Kit.gravar(placa, Enum.NormalId.Front, nome, COR.ouro)
		caixa(mesa, "Cadeira", x - 1.3, x + 1.3, 0.8, 2.4, mz + 2.3, mz + 4.3, COR.calcario)
		caixa(mesa, "Encosto", x - 1.3, x + 1.3, 2.4, 6, mz + 3.9, mz + 4.3, COR.calcario)
		sentar(mesa, CFrame.new(x, Y + 2.4, mz + 3.2))
	end

	-- PLATEIA em meia volta, com o corredor do meio (a entrada pela praça) e um muro coroado por fora
	local cavea = modelo(m, "Cavea")
	disco(cavea, "Orquestra", c, 0.1, t.raio * 2, COR.calcarioEscuro)
	disco(cavea, "Orquestra", c, 0.13, t.raio * 2 - 1.4, COR.calcario)
	local abre = math.rad(15)
	local gomos = 6
	local passo = (math.pi / 2 - abre) / gomos
	for _, s in LADOS do
		for k = 1, t.degraus do
			local r = t.raio + (k - 0.5) * t.fundoDegrau
			local alto = k * t.sobe
			for i = 1, gomos do
				local a = abre + (i - 0.5) * passo -- a partir do sul
				local cf = CFrame.lookAt(c + Vector3.new(s * math.sin(a) * r, 0, math.cos(a) * r), c) -- -Z olha para o palco
				local e = (i % 2) * 0.03 -- (vizinhos nunca no mesmo plano)
				local largo = 2 * (r + t.fundoDegrau / 2) * math.tan(passo / 2) + 0.05
				Kit.caixa(cavea, "Degrau", Vector3.new(largo, alto + e, t.fundoDegrau + e), cf * CFrame.new(0, (alto + e) / 2, 0), if k % 2 == 0 then COR.calcario else COR.travertino, nil, true)
				Kit.caixa(cavea, "Assento", Vector3.new(2 * r * math.tan(passo / 2) + 0.05, 0.28, 1.5), cf * CFrame.new(0, alto + e, -t.fundoDegrau / 2 + 0.7), COR.marmore).CastShadow = false
				local cabem = math.floor(largo / 2.8)
				for j = 1, cabem do
					if rng:NextNumber() < 0.42 then
						sentar(cavea, cf * CFrame.new((j - (cabem + 1) / 2) * 2.7, alto + 0.14, -t.fundoDegrau / 2 + 1))
					end
				end
				if k == t.degraus then
					local muro = r + t.fundoDegrau / 2 + 0.6
					local mcf = CFrame.lookAt(c + Vector3.new(s * math.sin(a) * muro, 0, math.cos(a) * muro), c)
					local ml = 2 * (muro + 0.6) * math.tan(passo / 2) + 0.05
					Kit.caixa(cavea, "MuroDeFora", Vector3.new(ml, alto + 3 + e, 1.2), mcf * CFrame.new(0, (alto + 3 + e) / 2, 0), COR.calcarioEscuro, nil, true)
					Kit.caixa(cavea, "Topo", Vector3.new(ml + 0.3, 0.6 + e, 2), mcf * CFrame.new(0, alto + 3.3, 0), COR.marmore)
					Kit.caixa(cavea, "Pilastra", Vector3.new(1.4, alto + 3, 0.6), mcf * CFrame.new(0, (alto + 3) / 2, 0.85), COR.calcario)
				end
			end
		end
		-- as pontas da meia volta e o corredor: guardas para ninguém cair
		Kit.guarda(cavea, Vector3.new(t.degraus * t.fundoDegrau, 22, 0.4), CFrame.new(c + Vector3.new(s * (t.raio + t.degraus * t.fundoDegrau / 2), 11, -0.2)))
	end
	portico(m, CFrame.new(c.X, Y, c.Z + fora + 1) * SUL, 17, 14, "TEATRO DE APOLO")
	for _, s in LADOS do
		Kit.braseiro(m, chao(c.X + s * 13.5, c.Z + fora + 4), 5)
	end
	-- entre a plateia e o palco
	Kit.balaustrada(m, chao(pal.X - 38, 295), chao(pal.X - 13.5, 295))
	Kit.balaustrada(m, chao(pal.X + 13.5, 295), chao(pal.X + 38, 295))
	Kit.balaustrada(m, chao(pal.X - 13.5, 295), chao(pal.X + 13.5, 295))
	return m
end

---------------------------------------------------------------------------------------------------------------
-- o painel de uma raia: nome, carga e as três luzes do juiz (quem escreve é Competicoes.painel). A frente é -Z
local function painelRaia(pai: Instance, raia: number, cf: CFrame)
	local m = modelo(pai, "PainelRaia" .. raia)
	for _, s in LADOS do
		disco(m, "Mastro", (cf * CFrame.new(s * 6.2, 0, 0)).Position, 14.4, 0.6, COR.bronze, MT.Metal, true)
	end
	Kit.caixa(m, "Moldura", Vector3.new(13.6, 6.6, 0.7), cf * CFrame.new(0, 11.4, 0), COR.bronze, MT.Metal)
	Kit.caixa(m, "Fio", Vector3.new(13, 6, 0.8), cf * CFrame.new(0, 11.4, 0), COR.ouro, MT.Metal)
	local folha = Kit.caixa(m, "Folha", Vector3.new(12.6, 5.6, 0.9), cf * CFrame.new(0, 11.4, 0), COR.noite)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.MaxDistance = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 0.25, 160
	gui.Parent = folha
	for _, t in { { "Nome", 0.05, 0.3, Color3.fromRGB(240, 226, 196) }, { "Linha", 0.36, 0.26, Color3.fromRGB(232, 188, 96) } } do
		local l = Instance.new("TextLabel")
		l.Name, l.BackgroundTransparency, l.TextScaled, l.Font, l.Text = t[1] :: string, 1, true, Enum.Font.Merriweather, ""
		l.TextColor3 = t[4] :: Color3
		l.Position, l.Size = UDim2.fromScale(0.04, t[2] :: number), UDim2.fromScale(0.92, t[3] :: number)
		l.Parent = gui
	end
	for k = 1, 3 do
		local luz = Kit.caixa(m, "Luz" .. k, Vector3.new(0.2, 1.3, 1.3), cf * CFrame.new((2 - k) * 2.6, 9.7, -0.5) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(58, 50, 46))
		luz.Shape = Enum.PartType.Cylinder
	end
	Kit.peca(m, "Acroterio", Vector3.new(3, 3, 0.7), cf * CFrame.new(0, 16.1, 0), COR.ouro, MT.Metal)
end

-- PALESTRA (powerlifting): quadra entre duas colunatas, uma plataforma por atleta, o pórtico de preparo ao fundo
local function palestra(pai: Instance): Model
	local m = modelo(pai, "ArenaPowerlifting")
	local p = C.PALESTRA
	local meio = (p.x1 + p.x2) / 2
	caixa(m, "Chao", p.x1 - 3, p.x2 + 3, -3, 0.05, 422, p.z2 - 0.6, COR.travertino, nil, true)
	caixa(m, "Quadra", p.x1 + 1, p.x2 - 1, 0, 0.09, p.z1 + 1, 477, COR.calcarioEscuro)
	caixa(m, "Quadra", p.x1 + 1.6, p.x2 - 1.6, 0, 0.12, p.z1 + 1.6, 476.4, COR.calcario)
	for k, x in p.xs do
		local plat = modelo(m, "Plataforma")
		local mx, mz = p.largura / 2, p.fundo / 2
		caixa(plat, "Base", x - mx - 0.8, x + mx + 0.8, 0, p.alto * 0.55, p.z - mz - 0.8, p.z + mz + 0.8, COR.calcarioEscuro, nil, true)
		caixa(plat, "Borda", x - mx, x + mx, 0, p.alto - 0.06, p.z - mz, p.z + mz, COR.bronze, MT.Metal, true)
		caixa(plat, "Madeira", x - 3.4, x + 3.4, 0, p.alto, p.z - mz + 0.5, p.z + mz - 0.5, Pecas.CORES.madeira, MT.WoodPlanks, true)
		for _, s in LADOS do -- o piso de borracha dos dois lados da madeira, onde as anilhas batem
			local a, b = x + s * 3.4, x + s * (mx - 0.5)
			caixa(plat, "Borracha", math.min(a, b), math.max(a, b), 0, p.alto - 0.02, p.z - mz + 0.5, p.z + mz - 0.5, Pecas.CORES.borracha, nil, true)
		end
		painelRaia(m, k, CFrame.new(x, Y, p.z + mz + 3))
		-- os três juízes de linha: bancos de pedra em volta da plataforma
		disco(plat, "BancoJuiz", chao(x, p.z - mz - 4), 1.5, 1.9, COR.marmore)
		for _, s in LADOS do
			disco(plat, "BancoJuiz", chao(x + s * (mx - 1.6), p.z - mz - 3.2), 1.5, 1.9, COR.marmore)
		end
	end
	-- colunatas dos lados, com a trave que leva a luz
	for _, s in LADOS do
		local x = if s < 0 then p.x1 - 0.6 else p.x2 + 0.6
		for z = p.z1 + 1, 476, 11 do
			Kit.coluna(m, chao(x, z), 17, 1.05)
		end
		Kit.entablamento(m, CFrame.new(x, Y + 17, 460) * OESTE, 36, 3, 2.4)
		for _, z in { 450, 462, 474 } do
			refletor(m, chao(x - s * 1.8, z, 16.6), chao(x - s * 24, 462, 0), if z == 462 then 0.9 else nil, 90)
		end
		Kit.balaustrada(m, chao(x - s * 1.6, p.z1), chao(x - s * 1.6, 476), 16)
	end
	Kit.balaustrada(m, chao(p.x1 + 1, p.z1), chao(p.x2 - 1, p.z1))

	-- PREPARO: o pórtico coberto ao sul, com o nome da casa e a parede de Hércules e Atlas
	local prep = modelo(m, "Preparo")
	local z = 480
	for k = 0, 8 do
		Kit.coluna(prep, chao(p.x1 + 3 + k * (p.x2 - p.x1 - 6) / 8, z), 15, 1.1)
	end
	local friso = Kit.entablamento(prep, CFrame.new(meio, Y + 15, z), p.x2 - p.x1 + 1, 5, 3)
	Kit.gravar(friso, Enum.NormalId.Front, "PALESTRA", nil, 0.9)
	Kit.frontao(prep, CFrame.new(meio, Y + 20, z), 40, 7, 3, COR.vinho)
	Kit.peca(prep, "Louro", Vector3.new(4.6, 4.6, 0.8), CFrame.new(meio, Y + 22.6, z - 1.4), COR.ouro, MT.Metal)
	local cobre = Kit.caixa(prep, "Telhado", Vector3.new(p.x2 - p.x1 + 3, 0.9, 32), CFrame.new(meio, Y + 18.4, z + 15.6) * CFrame.Angles(math.rad(-3), 0, 0), COR.argila, nil, true)
	cobre.CanQuery = false
	caixa(prep, "Fundo", p.x1, p.x2, 0, 18, p.z2 - 2.4, p.z2 - 1.8, COR.calcario, nil, true)
	caixa(prep, "BarraFundo", p.x1, p.x2, 0, 3.4, p.z2 - 2.7, p.z2 - 2.4, COR.vinho)
	caixa(prep, "FioFundo", p.x1, p.x2, 3.4, 3.7, p.z2 - 2.8, p.z2 - 2.4, COR.ouro, MT.Metal)
	for _, s in LADOS do
		local lx = if s < 0 then p.x1 else p.x2
		caixa(prep, "Lado", lx - 0.5, lx + 0.5, 0, 17, 482, p.z2 - 1.8, COR.calcario, nil, true)
		Kit.peca(prep, "Nicho", Vector3.new(9, 14, 3), CFrame.new(meio + s * 13, Y + 7.4, p.z2 - 3.6) * SUL * SUL, COR.marmore)
		for k = 0, 2 do -- os cabides de barras: cinco barras em pé, com as pontas de bronze
			local bx = meio + s * (24 + k * 6.6)
			Ambiente.arvoreAnilhas(prep, chao(bx, p.z2 - 5.4))
		end
		local suporte = modelo(prep, "SuporteBarras")
		local sx = lx - s * 1.6
		for _, dz in { 490, 500 } do
			caixa(suporte, "Montante", sx - 0.3, sx + 0.3, 0, 7, dz - 0.3, dz + 0.3, COR.bronze, MT.Metal, true)
		end
		for k = 0, 4 do
			local barra = Kit.caixa(suporte, "Barra", Vector3.new(14, 0.28, 0.28), CFrame.new(sx - s * 0.6, Y + 1.6 + k * 1.2, 495) * OESTE, Pecas.CORES.cromado, MT.Metal)
			barra.Shape = Enum.PartType.Cylinder
		end
		Ambiente.bancoPedra(prep, CFrame.new(meio + s * 16, Y, 493))
		Ambiente.bancoPedra(prep, CFrame.new(meio + s * 32, Y, 493))
		Ambiente.magnesio(prep, chao(meio + s * 5, 482.5))
		Kit.braseiro(prep, chao(meio + s * 47, 478.5), 4.4, 0.4)
	end
	Decoracao.escultura(prep, "Hercules", CFrame.new(meio - 13, Y + 0.4, p.z2 - 4.4), 1)
	Decoracao.escultura(prep, "Atlas", CFrame.new(meio + 13, Y + 0.4, p.z2 - 4.4), 1)
	for _, x in { meio - 22, meio + 22 } do
		local l = Kit.caixa(prep, "Lampada", Vector3.new(2, 0.4, 2), CFrame.new(x, Y + 15.6, 494), Color3.fromRGB(255, 214, 150), MT.Neon)
		local pl = Instance.new("PointLight")
		pl.Color, pl.Range, pl.Brightness = Color3.fromRGB(255, 206, 150), 30, 1.4
		pl.Parent = l
	end
	-- PLATEIA em dois blocos ao norte, com a passagem no meio
	for _, s in LADOS do
		arquibancada(m, CFrame.new(meio + s * 27, Y, 438) * SUL, 34, 4, 3.1, 1.5, 0.4)
	end
	portico(m, CFrame.new(meio, Y, 426), 13, 13, "PALESTRA")
	return m
end

---------------------------------------------------------------------------------------------------------------
-- ESTÁDIO DE HÉRCULES (strongman), a céu aberto: a pista a oeste, quatro campos a leste, cada um com o seu monumento
local function estadio(pai: Instance): Model
	local m = modelo(pai, "ArenaStrongman")
	local e = C.ESTADIO
	caixa(m, "Chao", 309, 443, -3, 0.04, 234, 478, COR.travertino, nil, true)
	caixa(m, "Areia", e.x1 + 1, e.x2 - 1, 0, 0.08, e.z1 + 1, e.z2 - 1, COR.areia, MT.Sand)
	-- PISTA: quatro raias de terra batida; a largada e a virada são linhas de pedra no chão, ladeadas por marcos
	local p = e.pista
	local x1, x2 = p.x - p.passo / 2, p.x + 3.5 * p.passo
	local pista = modelo(m, "Pista")
	caixa(pista, "Terra", x1, x2, 0, 0.12, p.z2 - 6, p.z1 + 6, COR.argila, MT.Sand)
	for k = 0, 4 do
		local x = x1 + k * p.passo
		caixa(pista, "Raia", x - 0.15, x + 0.15, 0, 0.16, p.z2 - 6, p.z1 + 6, COR.marmore)
	end
	for m10 = 10, p.z1 - p.z2 - 10, 10 do
		caixa(pista, "Metro", x1, x2, 0, 0.14, p.z1 - m10 - 0.08, p.z1 - m10 + 0.08, COR.calcario)
	end
	for _, f in { { p.z1 + 2.2, "LARGADA" }, { p.z2 - 2.2, "VIRADA" } } do
		local z = f[1] :: number
		local soleira = caixa(pista, "Soleira", x1, x2, 0, 0.2, z - 1.3, z + 1.3, COR.marmore)
		Kit.gravar(soleira, Enum.NormalId.Top, f[2] :: string).Rotation = 180
		for _, x in { x1 - 1.5, x2 + 1.5 } do
			disco(pista, "Marco", chao(x, z), 5, 1.7, COR.calcario, nil, true)
			disco(pista, "Marco", chao(x, z, 5), 0.4, 2.1, COR.ouro, MT.Metal)
			Kit.caixa(pista, "Marco", Vector3.one * 1.7, CFrame.new(chao(x, z, 6)), COR.bronze, MT.Metal).Shape = Enum.PartType.Ball
		end
	end

	-- OS CAMPOS: moldura de pedra no chão, uma base por atleta, e entre a pista e o campo o monumento da prova
	local fx1, fx2 = e.xs[1] - 7.4, e.xs[4] + 7.4
	local function campo(nome: string, z: number, meia: number): Model
		local f = modelo(m, "Campo" .. nome)
		for _, s in LADOS do
			caixa(f, "Moldura", fx1, fx2, 0, 0.3, z + s * meia - 0.5, z + s * meia + 0.5, COR.calcario)
			caixa(f, "Moldura", (if s < 0 then fx1 else fx2) - 0.5, (if s < 0 then fx1 else fx2) + 0.5, 0, 0.33, z - meia - 0.5, z + meia + 0.5, COR.calcario)
			disco(f, "Canto", chao(fx2, z + s * meia), 2.4, 1.5, COR.marmore, nil, true)
		end
		return f
	end
	local mx = 357.2 -- a linha dos monumentos
	local function pedestal(f: Instance, z: number, titulo: string, alto: number): number
		caixa(f, "Soco", mx - 2.4, mx + 2.4, 0, 0.8, z - 5, z + 5, COR.calcarioEscuro, nil, true)
		local corpo = caixa(f, "Pedestal", mx - 1.9, mx + 1.9, 0.8, alto - 0.5, z - 4.4, z + 4.4, COR.calcario, nil, true)
		caixa(f, "Tampa", mx - 2.3, mx + 2.3, alto - 0.5, alto, z - 4.9, z + 4.9, COR.marmore, nil, true)
		Kit.gravar(corpo, Enum.NormalId.Right, titulo, nil, 0.6)
		Kit.gravar(corpo, Enum.NormalId.Left, titulo, nil, 0.6)
		return Y + alto
	end
	do -- Pedra de Atlas: o titã com o mundo, e pedras soltas nos cantos
		local z = e.zs.PedraAtlas
		local f = campo("PedraAtlas", z, 14)
		local y = pedestal(f, z, "PEDRA DE ATLAS", 4.4)
		Decoracao.escultura(f, "Atlas", CFrame.new(mx, y, z) * LESTE, 1.25)
		for k, q in { { fx2 - 2, z - 11, 3 }, { fx2 - 4.6, z - 11.6, 2 }, { fx1 + 2.4, z - 11.4, 2.4 } } do
			local pedra = Kit.caixa(f, "Pedra", Vector3.one * q[3], CFrame.new(chao(q[1], q[2], q[3] / 2 - 0.1)) * CFrame.Angles(k, 0, k), COR.calcarioEscuro, MT.Slate)
			pedra.Shape = Enum.PartType.Ball
		end
	end
	do -- Escudo de Ares: um escudo de bronze entre lanças
		local z = e.zs.EscudoAres
		local f = campo("EscudoAres", z, 14)
		local y = pedestal(f, z, "ESCUDO DE ARES", 4.4)
		local face = CFrame.new(mx, y + 5.4, z)
		for k, q in { { 0.5, 10.6, COR.bronze }, { 0.8, 8.6, COR.vinho }, { 1, 7.8, COR.bronze }, { 1.7, 2.6, COR.ouro } } do
			local d = Kit.caixa(f, "Escudo", Vector3.new(q[1] :: number, q[2] :: number, q[2] :: number), face, q[3] :: Color3, if k == 2 then MT.SmoothPlastic else MT.Metal)
			d.Shape = Enum.PartType.Cylinder
		end
		for _, s in LADOS do
			local cf = CFrame.new(mx, y, z) * CFrame.Angles(s * 0.34, 0, 0)
			local haste = Kit.caixa(f, "Lanca", Vector3.new(15, 0.4, 0.4), cf * CFrame.new(-0.8, 7, s * 1.2) * Pecas.VERTICAL, Pecas.CORES.madeiraEscura)
			haste.Shape = Enum.PartType.Cylinder
			Kit.caixa(f, "Ponta", Vector3.new(0.3, 2.4, 0.9), cf * CFrame.new(-0.8, 15.4, s * 1.2) * CFrame.Angles(math.rad(45), 0, 0), COR.bronze, MT.Metal)
		end
	end
	do -- Coluna de Hércules: as duas colunas do fim do mundo, uma delas partida
		local z = e.zs.ColunaHercules
		local f = campo("ColunaHercules", z, 14)
		local y = pedestal(f, z, "COLUNA DE HÉRCULES", 4.4)
		Kit.coluna(f, Vector3.new(mx, y, z - 2.7), 15, 1)
		Kit.peca(f, "BaseColuna", Vector3.new(3, 1.1, 3), CFrame.new(mx, y + 0.55, z + 2.7), COR.marmore)
		Kit.peca(f, "Fuste", Vector3.new(6, 2, 2), CFrame.new(mx, y + 4, z + 2.7) * Pecas.VERTICAL, COR.marmore)
		Kit.peca(f, "Fuste", Vector3.new(6.5, 2, 2), CFrame.new(fx1 + 4.6, Y + 1, z + 11) * CFrame.Angles(0, 0.35, 0), COR.marmore, nil, true)
	end
	do -- o campo livre: reservado para as provas que vierem (o mosaico do louro marca o centro)
		local z = e.livre
		local f = campo("Livre", z, 18)
		local cx = (fx1 + fx2) / 2
		for k, q in { { 26, COR.calcarioEscuro }, { 25, COR.marmore }, { 21, COR.vinho }, { 20, COR.calcario } } do
			disco(f, "Mosaico", chao(cx, z), 0.1 + k * 0.03, q[1] :: number, q[2] :: Color3)
		end
		Kit.peca(f, "Louro", Vector3.new(14, 14, 0.3), CFrame.new(cx, Y + 0.4, z) * CFrame.Angles(-math.pi / 2, 0, 0), COR.ouro, MT.Metal)
		local y = pedestal(f, z, "HÉRCULES", 5.4)
		Decoracao.escultura(f, "Hercules", CFrame.new(mx, y, z) * LESTE, 1.5)
	end

	-- cercas: tudo em volta do campo
	Kit.balaustrada(m, chao(e.x1, e.z1), chao(e.x2, e.z1))
	Kit.balaustrada(m, chao(e.x1, e.z2), chao(e.x2, e.z2))
	Kit.balaustrada(m, chao(e.x1, e.z1), chao(e.x1, e.z2))
	Kit.balaustrada(m, chao(e.x2, e.z1), chao(e.x2, e.z2))

	-- ARCO DO TRIUNFO ao norte, no eixo da pista e dos campos: três vãos e o friso com o nome
	local arco = modelo(m, "Arco")
	local az, ax = 246, (e.x1 + e.x2) / 2
	for k = 0, 3 do
		local x = ax + (k - 1.5) * 23
		caixa(arco, "Pilar", x - 4, x + 4, 0, 22, az - 4, az + 4, COR.calcario, nil, true)
		caixa(arco, "PilarBase", x - 4.6, x + 4.6, 0, 2.4, az - 4.6, az + 4.6, COR.calcarioEscuro, nil, true)
		for _, s in LADOS do
			Kit.coluna(arco, chao(x, az + s * 6), 25, 1.35)
		end
	end
	for k = 0, 2 do
		local x = ax + (k - 1) * 23
		Kit.peca(arco, "Arco", Vector3.new(20, 10, 7), CFrame.new(x, Y + 18.4, az), COR.marmore)
		caixa(arco, "Enchimento", x - 7.6, x + 7.6, 22.6, 25, az - 3.4, az + 3.4, COR.calcario)
		caixa(arco, "Imposta", x - 7.6, x - 7, 13, 13.9, az - 4.2, az + 4.2, COR.marmore)
		caixa(arco, "Imposta", x + 7, x + 7.6, 13, 13.9, az - 4.2, az + 4.2, COR.marmore)
	end
	caixa(arco, "Corpo", ax - 38.5, ax + 38.5, 22, 25, az - 3, az + 3, COR.calcario)
	local friso = Kit.entablamento(arco, CFrame.new(ax, Y + 25, az), 80, 7, 14)
	Kit.gravar(friso, Enum.NormalId.Back, "ESTÁDIO DE HÉRCULES", nil, 0.86)
	caixa(arco, "Atico", ax - 24, ax + 24, 32, 37, az - 4, az + 4, COR.calcario)
	caixa(arco, "AticoTopo", ax - 25, ax + 25, 37, 37.8, az - 5, az + 5, COR.marmore)
	Kit.peca(arco, "Louro", Vector3.new(7, 7, 1), CFrame.new(ax, Y + 34.4, az + 4.2) * CFrame.new(0, 0.6, 0), COR.ouro, MT.Metal)
	Decoracao.escultura(arco, "Zeus", CFrame.new(ax, Y + 37.8, az) * SUL, 1.4)
	for _, s in LADOS do
		Decoracao.escultura(arco, "Hoplita", CFrame.new(ax + s * 34, Y + 32, az) * SUL, 1.2)
		Kit.braseiro(arco, Vector3.new(ax + s * 21, Y + 37.8, az), 4.6, 0)
	end

	-- PLATEIA a leste, em dois blocos; a entrada do oeste e a área dos atletas ao sul
	for _, z in { 312, 408 } do
		arquibancada(m, CFrame.new(e.x2 + 3.4, Y, z) * OESTE, 92, 5, 3.1, 1.6, 0.36)
	end
	portico(m, CFrame.new(312, Y, 395) * OESTE, 17, 14, "ESTÁDIO DE HÉRCULES")
	local sul = modelo(m, "Atletas")
	for k = 0, 4 do
		Kit.coluna(sul, chao(360 + k * 14, 470), 12, 0.95)
	end
	Kit.entablamento(sul, CFrame.new(388, Y + 12, 470), 60, 3, 2.4)
	for k = 0, 2 do
		Ambiente.bancoPedra(sul, CFrame.new(368 + k * 20, Y, 473.4))
	end
	for _, z in { 380, 410 } do
		Kit.braseiro(m, chao(312, z), 6)
	end
	return m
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
	m.Parent = Workspace -- (as peças do Kit são esculpidas no mundo)
	for nome, fn in { Pisos = terreno, Propileu = entrada, Praca = praca, Teatro = teatro, Palestra = palestra, Estadio = estadio, Encosta = verde } :: { [string]: (Instance) -> any } do
		local ok, erro = pcall(fn, m)
		if not ok then
			warn("[ComplexoObra]", nome, erro)
		end
	end
	Decoracao.acalmarLuz(m)
	return m
end

return Obra
