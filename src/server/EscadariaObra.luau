--!strict
-- ARENA DA ESCADARIA DO OLIMPO (só dela, nas nuvens, longe do mapa: Escadaria.BASE). Aqui fica o que é fixo: o adro de
-- preparo com as colunatas, os mundos de pedra, o propileu da largada e o Terraço da Glória (o encerramento). Os lances
-- da escada quem monta é a tela de cada um (src/client/escadaria.client.luau), com os mesmos moldes do Kit.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Escadaria"))
local Complexo = require(Shared:WaitForChild("Complexo"))
local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Decoracao = require(script.Parent:WaitForChild("Decoracao")) :: any

local Obra = {}

local MT = Enum.Material
local COR = Kit.COR
local L = Config.LARGURA
local BASE = Config.BASE
local FUNDO = 62 -- da largada até a beira de trás do adro
local MEIA = L / 2 + 14 -- meia largura do adro
local LADOS = { -1, 1 }
local SUL = CFrame.Angles(0, math.pi, 0)

local PODIO = { { 0, 5 }, { -9, 3.6 }, { 9, 2.4 } } -- { x, altura } do 1º, 2º e 3º
function Obra.lugarFinal(k: number): CFrame
	local c = BASE + Config.GLORIA
	local p = PODIO[k]
	-- de frente para o sul (+Z), onde a câmera de quem chega vê o pódio com a escadaria ao fundo
	local pos = if p then c + Vector3.new(p[1], p[2], -8) else c + Vector3.new((k - 7) * 5, 0, 6)
	return CFrame.new(pos) * SUL
end

-- monta tudo; devolve a arena e o aviso do Portal do Olimpo (na praça)
function Obra.construir(): (Model, ProximityPrompt)
	local m = Kit.modelo(Workspace, "ArenaEscadaria")
	local function caixa(nome: string, tam: Vector3, pos: Vector3, cor: Color3, material: Enum.Material?, solida: boolean?): Part
		return Kit.caixa(m, nome, tam, CFrame.new(pos), cor, material, solida)
	end
	-- uma ilha de rocha embaixo de cada plataforma (elas flutuam nas nuvens)
	local function rocha(c: Vector3, lx: number, lz: number)
		for k, f in { 0.94, 0.78, 0.55, 0.3 } do
			local p = caixa("Rocha", Vector3.new(lx * f, 10, lz * f), c + Vector3.new(k % 2 * 3 - 1.5, -8 - (k - 1) * 8, k % 2 * 2), COR.calcarioEscuro:Lerp(Color3.fromRGB(112, 102, 92), k / 5), MT.Rock)
			p.CFrame *= CFrame.Angles(0, 0.09 * k, 0)
		end
	end

	-- ADRO DE PREPARO
	local centro = BASE + Vector3.new(0, 0, FUNDO / 2)
	caixa("Adro", Vector3.new(MEIA * 2, 4, FUNDO), centro - Vector3.new(0, 2, 0), COR.calcario, nil, true)
	caixa("Faixa", Vector3.new(MEIA * 2 - 3, 0.08, FUNDO - 3), centro + Vector3.new(0, 0.02, 0), COR.calcarioEscuro)
	caixa("Mosaico", Vector3.new(MEIA * 2 - 4.4, 0.1, FUNDO - 4.4), centro + Vector3.new(0, 0.04, 0), COR.marmore)
	for k, q in { { 27, COR.ouro }, { 26.2, COR.egeu }, { 21, COR.ouro }, { 20.4, COR.marmore } } do
		Kit.disco(m, "Mosaico", BASE + Vector3.new(0, 0, 39), 0.1 + k * 0.03, q[1] :: number, q[2] :: Color3, if k % 2 == 1 then MT.Metal else nil)
	end
	Kit.peca(m, "Louro", Vector3.new(13, 13, 0.3), CFrame.new(BASE + Vector3.new(0, 0.38, 39)) * CFrame.Angles(-math.pi / 2, 0, 0), COR.ouro, MT.Metal)
	rocha(centro, MEIA * 2, FUNDO)
	Kit.balaustrada(m, BASE + Vector3.new(-MEIA + 1, 0, FUNDO - 1), BASE + Vector3.new(MEIA - 1, 0, FUNDO - 1), 18)
	for _, s in LADOS do
		-- as colunatas dos lados, com um deus entre as colunas
		local x = s * (MEIA - 3)
		Kit.balaustrada(m, BASE + Vector3.new(s * (MEIA - 1), 0, 1), BASE + Vector3.new(s * (MEIA - 1), 0, FUNDO - 1), 18)
		for _, z in { 20, 32, 44, 56 } do
			Kit.coluna(m, BASE + Vector3.new(x, 0, z), 18, 1.25)
		end
		Kit.entablamento(m, CFrame.new(BASE + Vector3.new(x, 18, 38)) * CFrame.Angles(0, math.pi / 2, 0), 39, 3.6, 3)
		Decoracao.estatua(m, if s < 0 then "Poseidon" else "Atena", nil, CFrame.new(BASE + Vector3.new(s * (MEIA - 5), 0, 26)) * CFrame.Angles(0, s * math.pi / 2, 0), 1.2, 5, 3.4)
		Decoracao.estatua(m, if s < 0 then "Hercules" else "Hoplita", nil, CFrame.new(BASE + Vector3.new(s * (MEIA - 5), 0, 50)) * CFrame.Angles(0, s * math.pi / 2, 0), 1.2, 5, 3.4)
		Kit.braseiro(m, BASE + Vector3.new(s * (MEIA - 6), 0, 12), 7)
	end

	-- PROPILEU DA LARGADA: o vão tem a largura da escada; quem chega vê os degraus subindo por dentro dele
	caixa("LinhaLargada", Vector3.new(L, 0.14, 1), BASE + Vector3.new(0, 0.09, 0.9), COR.ouro, MT.Metal)
	Kit.guarda(m, Vector3.new(MEIA * 2, 20, 0.5), CFrame.new(BASE + Vector3.new(0, 10, 3))) -- (os atletas andam presos ao caminho)
	for _, s in LADOS do
		for _, dx in { 3.4, 9.4 } do
			Kit.coluna(m, BASE + Vector3.new(s * (L / 2 + dx), 0, 5), 30, 2)
		end
	end
	local largo = L + 25
	local friso = Kit.entablamento(m, CFrame.new(BASE + Vector3.new(0, 30, 5)), largo, 7.5, 5)
	Kit.gravar(friso, Enum.NormalId.Back, "ESCADARIA DO OLIMPO", nil, 0.9)
	Kit.gravar(friso, Enum.NormalId.Front, "ESCADARIA DO OLIMPO", nil, 0.9)
	Kit.frontao(m, CFrame.new(BASE + Vector3.new(0, 37.5, 5)), largo + 1, 13, 5, COR.egeu)
	Kit.peca(m, "Louro", Vector3.new(8, 8, 1), CFrame.new(BASE + Vector3.new(0, 42.6, 7.2)), COR.ouro, MT.Metal)

	-- OS MUNDOS DE ATLAS: um em cada raia, todos iguais, com o peso gravado no degrau da frente
	for raia = 1, Config.MAXIMO do
		local p = Config.ponto(raia, 0).Position + Vector3.new(0, 0, 9)
		caixa("Pedestal", Vector3.new(2.2, 1.6, 2.2), p + Vector3.new(0, 0.8, 2), COR.calcario, nil, true)
		caixa("Aro", Vector3.new(2.5, 0.25, 2.5), p + Vector3.new(0, 1.6, 2), COR.ouro, MT.Metal)
		local mundo = caixa("Mundo", Vector3.one * 3, p + Vector3.new(0, 3.1, 2), COR.travertino, MT.Slate)
		mundo.Shape = Enum.PartType.Ball
		local faixa = caixa("FaixaMundo", Vector3.new(0.16, 3.08, 3.08), mundo.Position, COR.ouro, MT.Metal)
		faixa.CFrame *= CFrame.Angles(0, 0, 0.4)
		faixa.Shape = Enum.PartType.Cylinder
	end
	local degrau = caixa("Peso", Vector3.new(L - 4, 1, 1.4), BASE + Vector3.new(0, 0.5, 13.4), COR.calcarioEscuro, nil, true)
	Kit.gravar(degrau, Enum.NormalId.Back, `O MUNDO DE ATLAS   {Config.CARGA} KG PARA TODOS`, COR.marmore, 0.86)

	-- TERRAÇO DA GLÓRIA: o encerramento
	local g = BASE + Config.GLORIA
	caixa("Terraco", Vector3.new(52, 4, 44), g - Vector3.new(0, 2, 0), COR.calcario, nil, true)
	caixa("Mosaico", Vector3.new(48, 0.1, 40), g + Vector3.new(0, 0.05, 0), COR.marmore)
	rocha(g, 52, 44)
	Kit.balaustrada(m, g + Vector3.new(-25, 0, 21), g + Vector3.new(25, 0, 21))
	Kit.balaustrada(m, g + Vector3.new(-25, 0, -21), g + Vector3.new(25, 0, -21))
	Kit.balaustrada(m, g + Vector3.new(-25, 0, -21), g + Vector3.new(-25, 0, 21))
	Kit.balaustrada(m, g + Vector3.new(25, 0, -21), g + Vector3.new(25, 0, 21))
	for k, p in PODIO do
		local cor = ({ COR.ouro, Color3.fromRGB(196, 200, 208), Color3.fromRGB(176, 112, 62) })[k]
		local bloco = caixa("Podio", Vector3.new(8, p[2], 7), g + Vector3.new(p[1], p[2] / 2, -8), COR.marmore, nil, true)
		caixa("FioPodio", Vector3.new(8.3, 0.35, 7.3), g + Vector3.new(p[1], p[2] - 0.4, -8), cor, MT.Metal)
		Kit.gravar(bloco, Enum.NormalId.Back, ({ "I", "II", "III" })[k], nil, 0.6)
	end
	for _, s in LADOS do
		for _, dx in { 11, 17 } do
			Kit.coluna(m, g + Vector3.new(s * dx, 0, -16), 19, 1.35)
		end
		Kit.braseiro(m, g + Vector3.new(s * 20, 0, -4), 7)
	end
	local frisoGloria = Kit.entablamento(m, CFrame.new(g + Vector3.new(0, 19, -16)), 40, 5, 3.4)
	Kit.gravar(frisoGloria, Enum.NormalId.Back, "TERRAÇO DA GLÓRIA", nil, 0.9)
	Kit.frontao(m, CFrame.new(g + Vector3.new(0, 24, -16)), 41, 7, 3.4, COR.vinho)
	Kit.peca(m, "Louro", Vector3.new(4.8, 4.8, 0.8), CFrame.new(g + Vector3.new(0, 26.6, -14.4)), COR.ouro, MT.Metal)
	Decoracao.acalmarLuz(m)

	-- as estátuas dos patamares, para a tela de quem sobe copiar (src/client/escadaria.client.luau)
	Kit.guardar()
	local moldes = ReplicatedStorage:FindFirstChild("MoldesKit") :: Instance
	for _, nome in { "Atena", "Hoplita", "Zeus" } do
		Decoracao.escultura(moldes, nome, CFrame.identity, 1.5)
	end

	-- o aviso do Portal do Olimpo, na praça do Complexo Olímpico
	local ancora = Pecas.enfeite({ Name = "Aviso", Size = Vector3.one, CFrame = CFrame.new(Complexo.PORTAL + Vector3.new(-3, 5, 0)), Transparency = 1 }, Workspace:FindFirstChild("Complexo") :: Model)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = "Subir ao Olimpo", Config.NOME, 0.5, 14, false
	prompt.Parent = ancora
	return m, prompt
end

return Obra
