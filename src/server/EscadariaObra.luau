--!strict
-- ARENA DA ESCADARIA DO OLIMPO (só dela, nas nuvens, longe do mapa: Escadaria.BASE) e o painel do Portal do Olimpo na
-- praça. Aqui fica o que é fixo: a plataforma de preparo, o Altar de Atlas (onde se recebe o peso), a largada, o
-- portal de volta e o Terraço da Glória (o encerramento). Os lances da escada quem monta é a tela de cada um.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Escadaria"))
local Complexo = require(Shared:WaitForChild("Complexo"))
local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Templo = require(script.Parent:WaitForChild("Templo")) :: any
local Decoracao = require(script.Parent:WaitForChild("Decoracao")) :: any

local Obra = {}

local MT = Enum.Material
local MARMORE = Color3.fromRGB(214, 203, 182)
local CREME = Color3.fromRGB(200, 182, 150)
local PEDRA = Color3.fromRGB(196, 180, 152)
local SANGUE = Color3.fromRGB(142, 44, 36)
local AZUL = Color3.fromRGB(38, 88, 140)
local OURO = Pecas.CORES.ouro
local LETRA = Color3.fromRGB(255, 210, 110)
local L = Config.LARGURA
local BASE = Config.BASE
local FUNDO = 62 -- da largada até a beira de trás da plataforma
local MEIA = L / 2 + 14 -- meia largura da plataforma
local LADOS = { -1, 1 }

local PODIO = { { 0, 5 }, { -9, 3.6 }, { 9, 2.4 } } -- { x, altura } do 1º, 2º e 3º
function Obra.lugarFinal(k: number): CFrame
	local c = BASE + Config.GLORIA
	local p = PODIO[k]
	-- de frente para o sul (+Z), onde a câmera de quem chega vê o pódio com a escadaria ao fundo
	local pos = if p then c + Vector3.new(p[1], p[2], -8) else c + Vector3.new((k - 7) * 5, 0, 6)
	return CFrame.new(pos) * CFrame.Angles(0, math.pi, 0)
end

-- estela com texto vivo (a frente é -Z do cf)
local function estela(pai: Instance, cf: CFrame, largura: number, altura: number): TextLabel
	local m = Instance.new("Model")
	m.Name = "Estela"
	m.Parent = pai
	Pecas.parte({ Name = "Pe", Size = Vector3.new(largura + 1.4, 1, 2.4), CFrame = cf * CFrame.new(0, 0.5, 0), Color = PEDRA, Material = MT.Limestone }, m)
	Pecas.parte({ Name = "Corpo", Size = Vector3.new(largura, altura, 1), CFrame = cf * CFrame.new(0, 1 + altura / 2, 0), Color = MARMORE }, m)
	Pecas.enfeite({ Name = "Cornija", Size = Vector3.new(largura + 1, 0.6, 1.8), CFrame = cf * CFrame.new(0, 1.3 + altura, 0), Color = OURO, Material = MT.Metal }, m)
	local folha = Pecas.enfeite({ Name = "Folha", Size = Vector3.new(largura - 0.8, altura - 0.8, 0.1), CFrame = cf * CFrame.new(0, 1 + altura / 2, -0.52), Color = Color3.fromRGB(36, 32, 36) }, m)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.MaxDistance = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 50, 0.3, 110
	gui.Parent = folha
	local t = Instance.new("TextLabel")
	t.Size, t.Position, t.BackgroundTransparency = UDim2.fromScale(0.92, 0.92), UDim2.fromScale(0.04, 0.04), 1
	t.Font, t.TextScaled, t.TextColor3, t.Text = Enum.Font.Merriweather, true, Color3.fromRGB(240, 206, 120), ""
	t.Parent = gui
	local limite = Instance.new("UITextSizeConstraint")
	limite.MaxTextSize = 48
	limite.Parent = t
	return t
end

local function aviso(pai: Instance, pos: Vector3, acao: string, objeto: string): ProximityPrompt
	local ancora = Pecas.enfeite({ Name = "Aviso", Size = Vector3.one, CFrame = CFrame.new(pos), Transparency = 1 }, pai)
	local p = Instance.new("ProximityPrompt")
	p.ActionText, p.ObjectText, p.HoldDuration, p.MaxActivationDistance, p.RequiresLineOfSight = acao, objeto, 0.5, 14, false
	p.Parent = ancora
	return p
end

-- monta tudo; devolve os textos vivos, o aviso do portal (entrar) e o do portal de volta
function Obra.construir(): ({ TextLabel }, ProximityPrompt, ProximityPrompt)
	local m = Instance.new("Model")
	m.Name = "ArenaEscadaria"
	local function caixa(nome: string, tam: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?, solida: boolean?): Part
		return (if solida then Pecas.parte else Pecas.enfeite)({ Name = nome, Size = tam, CFrame = cf, Color = cor, Material = material or MT.SmoothPlastic }, m)
	end
	local function parede(tam: Vector3, pos: Vector3)
		local p = caixa("Guarda", tam, CFrame.new(pos), MARMORE, nil, true)
		p.Transparency, p.CanQuery = 1, false
	end
	local function mureta(x1: number, x2: number, z1: number, z2: number, c: Vector3)
		local tam, meio = Vector3.new(x2 - x1, 3, z2 - z1), c + Vector3.new((x1 + x2) / 2, 1.5, (z1 + z2) / 2)
		caixa("Mureta", tam, CFrame.new(meio), MARMORE, nil, true)
		caixa("Corrimao", tam + Vector3.new(0.4, -2.6, 0.4), CFrame.new(meio + Vector3.new(0, 1.7, 0)), OURO, MT.Metal)
		parede(tam + Vector3.new(0, 15, 0), meio + Vector3.new(0, 7.5, 0))
	end
	-- uma ilha de rocha embaixo de cada plataforma (elas flutuam nas nuvens)
	local function rocha(c: Vector3, lx: number, lz: number)
		for k, f in { 0.94, 0.74, 0.48, 0.22 } do
			caixa("Rocha", Vector3.new(lx * f, 9, lz * f), CFrame.new(c + Vector3.new(k % 2 * 2 - 1, -7.5 - (k - 1) * 8, 0)) * CFrame.Angles(0, 0.05 * k, 0), PEDRA:Lerp(Color3.fromRGB(120, 108, 96), k / 5), MT.Rock)
		end
	end

	-- PLATAFORMA DE PREPARO
	local centro = BASE + Vector3.new(0, 0, FUNDO / 2)
	caixa("Plataforma", Vector3.new(MEIA * 2, 4, FUNDO), CFrame.new(centro - Vector3.new(0, 2, 0)), CREME, nil, true)
	caixa("Moldura", Vector3.new(MEIA * 2 - 3, 0.06, FUNDO - 3), CFrame.new(centro + Vector3.new(0, 0.03, 0)), SANGUE, MT.SmoothPlastic)
	caixa("Tapete", Vector3.new(MEIA * 2 - 5, 0.1, FUNDO - 5), CFrame.new(centro + Vector3.new(0, 0.05, 0)), MARMORE, MT.SmoothPlastic)
	rocha(centro, MEIA * 2, FUNDO)
	mureta(-MEIA, MEIA, FUNDO - 1, FUNDO, BASE)
	mureta(-MEIA, -MEIA + 1, 0, FUNDO - 1, BASE)
	mureta(MEIA - 1, MEIA, 0, FUNDO - 1, BASE)
	-- LARGADA: o pórtico, a linha de ouro e a barreira (some quando se sobe: os atletas andam presos ao caminho)
	caixa("LinhaLargada", Vector3.new(L, 0.14, 1), CFrame.new(BASE + Vector3.new(0, 0.07, 0.9)), OURO, MT.Metal)
	parede(Vector3.new(MEIA * 2, 20, 0.5), BASE + Vector3.new(0, 10, 3))
	for _, s in LADOS do
		mureta(math.min(s * MEIA, s * (L / 2 + 6)), math.max(s * MEIA, s * (L / 2 + 6)), 0, 1, BASE)
		Templo.coluna(m, BASE + Vector3.new(s * (L / 2 + 3.4), 0, 2.4), 22, 1.7)
		Templo.tocha(m, BASE + Vector3.new(s * (L / 2 + 7), 0, 6), 1.6)
		Decoracao.estatua(m, if s < 0 then "Hercules" else "Atena", if s < 0 then "HÉRCULES" else "ATENA", CFrame.new(BASE + Vector3.new(s * (L / 2 + 8), 0, 20)) * CFrame.Angles(0, s * math.pi / 2, 0), 1.3, 5.6, 3.6)
	end
	caixa("Arquitrave", Vector3.new(L + 13, 2.6, 4), CFrame.new(BASE + Vector3.new(0, 23.3, 2.4)), MARMORE)
	caixa("Fio", Vector3.new(L + 13.4, 0.5, 4.4), CFrame.new(BASE + Vector3.new(0, 24.8, 2.4)), OURO, MT.Metal)
	local letreiro = caixa("Letreiro", Vector3.new(L, 5, 1.6), CFrame.new(BASE + Vector3.new(0, 27.5, 2.4)), SANGUE)
	Pecas.texto(letreiro, Enum.NormalId.Back, "ESCADARIA DO OLIMPO", LETRA)
	caixa("Cornija", Vector3.new(L + 4, 0.8, 3), CFrame.new(BASE + Vector3.new(0, 30.4, 2.4)), MARMORE)
	-- ALTAR DE ATLAS: um mundo de pedra em cada raia, todos iguais
	for raia = 1, Config.MAXIMO do
		local p = Config.ponto(raia, 0).Position + Vector3.new(0, 0, 7)
		caixa("PlacaRaia", Vector3.new(2.9, 0.12, 5), CFrame.new(p + Vector3.new(0, 0.1, -3)), if raia % 2 == 0 then AZUL else SANGUE)
		caixa("Pedestal", Vector3.new(2.2, 1.6, 2.2), CFrame.new(p + Vector3.new(0, 0.8, 2)), PEDRA, MT.Limestone, true)
		caixa("Aro", Vector3.new(2.4, 0.2, 2.4), CFrame.new(p + Vector3.new(0, 1.5, 2)), OURO, MT.Metal)
		local mundo = caixa("Mundo", Vector3.one * 3, CFrame.new(p + Vector3.new(0, 3, 2)), Color3.fromRGB(226, 216, 196), MT.SmoothPlastic)
		mundo.Shape = Enum.PartType.Ball
		local faixa = caixa("FaixaMundo", Vector3.new(0.16, 3.08, 3.08), CFrame.new(mundo.Position) * CFrame.Angles(0, 0, 0.4), OURO, MT.Metal)
		faixa.Shape = Enum.PartType.Cylinder
	end
	-- o peso, escrito no chão atrás dos pedestais, virado para quem chega
	local peso = caixa("PlacaPeso", Vector3.new(30, 0.1, 3.4), CFrame.new(BASE + Vector3.new(0, 0.12, 13.6)), Color3.fromRGB(44, 38, 44))
	Pecas.texto(peso, Enum.NormalId.Top, `ALTAR DE ATLAS: {Config.CARGA} kg para todos`, LETRA)
	local gui = peso:FindFirstChildOfClass("SurfaceGui")
	if gui then
		(gui:FindFirstChildOfClass("TextLabel") :: TextLabel).Rotation = 180
	end
	-- portal de volta, no fundo
	local volta = CFrame.new(BASE + Vector3.new(0, 0, FUNDO - 6))
	for k = 0, 13 do
		local a = (k + 0.5) / 14 * math.pi * 2
		caixa("Aduela", Vector3.new(1.4, 2.5, 1.8 + (k % 2) * 0.1), volta * CFrame.new(0, 5.6, 0) * CFrame.Angles(0, 0, a) * CFrame.new(5, 0, 0), if k % 2 == 0 then MARMORE else CREME)
	end
	local veu = caixa("Veu", Vector3.new(0.3, 9, 9), volta * CFrame.new(0, 5.6, 0) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(150, 200, 255), MT.Neon)
	veu.Shape, veu.Transparency = Enum.PartType.Cylinder, 0.5
	local promptVolta = aviso(m, (volta * CFrame.new(0, 3, -1.5)).Position, "Voltar", "Olympus")

	-- TERRAÇO DA GLÓRIA: o encerramento
	local g = BASE + Config.GLORIA
	caixa("Terraco", Vector3.new(52, 4, 44), CFrame.new(g - Vector3.new(0, 2, 0)), CREME, nil, true)
	caixa("TapeteTerraco", Vector3.new(48, 0.1, 40), CFrame.new(g + Vector3.new(0, 0.05, 0)), MARMORE, MT.SmoothPlastic)
	rocha(g, 52, 44)
	mureta(-26, 26, 21, 22, g)
	mureta(-26, 26, -22, -21, g)
	mureta(-26, -25, -21, 21, g)
	mureta(25, 26, -21, 21, g)
	for k, p in PODIO do
		local cor = ({ OURO, Color3.fromRGB(196, 200, 208), Color3.fromRGB(176, 112, 62) })[k]
		caixa("Podio", Vector3.new(8, p[2], 7), CFrame.new(g + Vector3.new(p[1], p[2] / 2, -8)), MARMORE, nil, true)
		caixa("FioPodio", Vector3.new(8.3, 0.35, 7.3), CFrame.new(g + Vector3.new(p[1], p[2] - 0.4, -8)), cor, MT.Metal)
		local numero = caixa("Numero", Vector3.new(2, 2, 0.1), CFrame.new(g + Vector3.new(p[1], p[2] / 2 - 0.2, -4.46)), cor)
		Pecas.texto(numero, Enum.NormalId.Back, tostring(k), Color3.fromRGB(60, 36, 22))
	end
	for _, s in LADOS do
		Templo.coluna(m, g + Vector3.new(s * 17, 0, -16), 18, 1.4)
		Templo.tocha(m, g + Vector3.new(s * 21, 0, -6), 1.6)
	end
	caixa("ArquitraveTerraco", Vector3.new(39, 2, 3.2), CFrame.new(g + Vector3.new(0, 19, -16)), MARMORE)
	local gloria = caixa("LetreiroTerraco", Vector3.new(30, 3.4, 1.4), CFrame.new(g + Vector3.new(0, 21.7, -16)), SANGUE)
	Pecas.texto(gloria, Enum.NormalId.Back, "TERRAÇO DA GLÓRIA", LETRA)

	local textos = { estela(m, CFrame.new(BASE + Vector3.new(-MEIA + 5, 0, 40)) * CFrame.Angles(0, -math.pi / 2, 0), 10, 7) }
	Decoracao.acalmarLuz(m)
	m.Parent = Workspace

	-- PORTAL DO OLIMPO na praça do Complexo Olímpico: a estela ao lado do anel e o aviso
	local praca = Workspace:FindFirstChild("Complexo") :: Model
	local p = Complexo.PORTAL
	table.insert(textos, estela(praca, CFrame.new(p + Vector3.new(-13, 0, 8.6)) * CFrame.Angles(0, math.pi / 2 + 0.25, 0), 9, 6.4))
	local prompt = aviso(praca, p + Vector3.new(-3, 4, 0), "Subir ao Olimpo", Config.NOME)
	return textos, prompt, promptVolta
end

return Obra
