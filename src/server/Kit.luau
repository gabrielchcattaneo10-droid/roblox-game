--!strict
-- KIT DE ARQUITETURA das arenas: as peças trabalhadas (coluna canelada, arco, nicho, cortina, balaústre, refletor,
-- braseiro, estela). Cada molde é esculpido uma vez, por sólidos do próprio motor (CSG), e depois só copiado: fica mais
-- detalhado que caixas soltas e com menos peças.
-- DIREÇÃO VISUAL (vale para todas as arenas): calcário quente nas massas, mármore claro só nas colunas e molduras, bronze
-- escuro nos ferros, ouro em filetes finos, vinho nos tecidos. Um foco por arena. Letra só gravada na pedra.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Pecas = require(script.Parent:WaitForChild("Pecas"))

local Kit = {}

local MT = Enum.Material
local LISO = MT.SmoothPlastic
local EM_PE = Pecas.VERTICAL
local rgb = Color3.fromRGB
Kit.COR = {
	marmore = rgb(236, 226, 206),
	calcario = rgb(214, 196, 164),
	calcarioEscuro = rgb(182, 160, 126),
	travertino = rgb(198, 176, 140),
	noite = rgb(52, 44, 46),
	bronze = rgb(112, 78, 48),
	ouro = rgb(208, 164, 72),
	vinho = rgb(122, 30, 38),
	egeu = rgb(40, 82, 128),
	areia = rgb(216, 184, 134),
	argila = rgb(178, 112, 76),
	gravado = rgb(84, 56, 32), -- letra gravada na pedra
}
local COR = Kit.COR

---------------------------------------------------------------------------------------------------------------
-- MOLDES
local moldes: { [string]: BasePart } = {}
local oficina: Folder? = nil

local function bruto(forma: Enum.PartType, tam: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Shape, p.Size, p.CFrame, p.Anchored, p.CanCollide = forma, tam, cf + Vector3.new(0, 1500, 0), true, false
	p.Parent = oficina
	return p
end
local CIL, CAIXA, BOLA = Enum.PartType.Cylinder, Enum.PartType.Block, Enum.PartType.Ball

-- (o sólido fica com os eixos da PRIMEIRA peça de "junta": por isso ela é sempre uma caixa sem giro, menos no Fuste)
local ESCULPIR: { [string]: () -> ({ BasePart }, { BasePart }) } = { -- { junta }, { tira }
	Fuste = function()
		local tira = {}
		for k = 0, 15 do
			local a = k / 16 * math.pi * 2
			table.insert(tira, bruto(CIL, Vector3.new(18.6, 0.62, 0.62), CFrame.new(math.cos(a) * 2.08, 0, math.sin(a) * 2.08) * EM_PE))
		end
		return { bruto(CIL, Vector3.new(20, 4, 4), EM_PE) }, tira
	end,
	BaseColuna = function() -- plinto, toro, escócia, toro
		return { bruto(CAIXA, Vector3.new(6, 0.7, 6), CFrame.new(0, 0.35, 0)), bruto(CIL, Vector3.new(0.7, 5.7, 5.7), CFrame.new(0, 1.05, 0) * EM_PE),
			bruto(CIL, Vector3.new(0.4, 4.7, 4.7), CFrame.new(0, 1.55, 0) * EM_PE), bruto(CIL, Vector3.new(0.5, 5, 5), CFrame.new(0, 1.95, 0) * EM_PE) }, {}
	end,
	Capitel = function() -- jônico: colarinho, equino, duas volutas de cada lado e o ábaco
		local junta = { bruto(CAIXA, Vector3.new(6, 0.9, 4.2), CFrame.new(0, 1.35, 0)), bruto(CIL, Vector3.new(0.4, 4.5, 4.5), CFrame.new(0, 0.2, 0) * EM_PE), bruto(CIL, Vector3.new(0.7, 5, 5), CFrame.new(0, 0.7, 0) * EM_PE),
			 bruto(CAIXA, Vector3.new(6.6, 0.55, 5.6), CFrame.new(0, 2.05, 0)) }
		local tira = {}
		for _, sx in { -1, 1 } do
			table.insert(junta, bruto(CIL, Vector3.new(4.5, 2.1, 2.1), CFrame.new(sx * 2.75, 0.8, 0) * CFrame.Angles(0, math.pi / 2, 0)))
			for _, sz in { -1, 1 } do
				local anel = CFrame.new(sx * 2.75, 0.8, sz * 2.25) * CFrame.Angles(0, math.pi / 2, 0)
				table.insert(tira, bruto(CIL, Vector3.new(0.35, 1.5, 1.5), anel))
				table.insert(junta, bruto(CIL, Vector3.new(4.6, 0.75, 0.75), CFrame.new(sx * 2.75, 0.8, 0) * CFrame.Angles(0, math.pi / 2, 0)))
			end
		end
		return junta, tira
	end,
	Arco = function() -- meia volta com duas faixas: vão 15, fora 20, fundo 3
		local giro = CFrame.Angles(0, math.pi / 2, 0)
		return { bruto(CAIXA, Vector3.one, CFrame.new(0, 8.7, 0)), bruto(CIL, Vector3.new(3, 20, 20), giro), bruto(CIL, Vector3.new(3.5, 17, 17), giro) },
			{ bruto(CIL, Vector3.new(4, 15, 15), giro), bruto(CAIXA, Vector3.new(24, 12, 6), CFrame.new(0, -6, 0)) }
	end,
	Nicho = function() -- bloco com o vão e a meia cúpula: 12 x 22 x 5
		return { bruto(CAIXA, Vector3.new(12, 22, 5), CFrame.identity) },
			{ bruto(CIL, Vector3.new(14, 8, 8), CFrame.new(0, -2, 2.5) * EM_PE), bruto(BOLA, Vector3.one * 8, CFrame.new(0, 5, 2.5)) }
	end,
	Cortina = function() -- 10 x 18, pregas desiguais
		local junta = { bruto(CAIXA, Vector3.new(8, 17, 0.3), CFrame.identity) }
		for k = 0, 12 do
			local d = 1.05 + (k * 7 % 4) * 0.16
			table.insert(junta, bruto(CIL, Vector3.new(18, d, d), CFrame.new(-4.5 + k * 0.75, 0, if k % 2 == 0 then 0.2 else -0.2) * EM_PE))
		end
		return junta, {}
	end,
	Sanefa = function() -- o pano da boca de cena: a barra e quatro ondas penduradas, 12 x 3
		local junta = { bruto(CAIXA, Vector3.new(12, 1.4, 0.9), CFrame.new(0, 0.7, 0)) }
		for k = 0, 3 do
			for n = 0, 2 do -- (cada onda, em três dobras)
				table.insert(junta, bruto(CIL, Vector3.new(0.7 + n * 0.3, 3.2 - n * 0.8, 3.2 - n * 0.8), CFrame.new(-4.5 + k * 3, 0.1, 0) * CFrame.Angles(0, math.pi / 2, 0)))
			end
		end
		return junta, {}
	end,
	Balaustre = function() -- 3 de altura
		return { bruto(CAIXA, Vector3.new(0.9, 0.3, 0.9), CFrame.new(0, 0.15, 0)), bruto(BOLA, Vector3.one * 0.95, CFrame.new(0, 0.85, 0)), bruto(CIL, Vector3.new(2, 0.42, 0.42), CFrame.new(0, 1.5, 0) * EM_PE),
			bruto(BOLA, Vector3.one * 0.62, CFrame.new(0, 1.85, 0)), bruto(CIL, Vector3.new(0.2, 0.75, 0.75), CFrame.new(0, 2.4, 0) * EM_PE), bruto(CAIXA, Vector3.new(0.9, 0.3, 0.9), CFrame.new(0, 2.65, 0)) }, {}
	end,
	Louro = function() -- coroa de louros, diâmetro 10, deitada no plano XY
		local junta = { bruto(CAIXA, Vector3.new(0.6, 0.3, 0.3), CFrame.new(0, 4.3, 0)) }
		for k = 0, 21 do
			local a = math.rad(-90 + 14 + k * 332 / 21)
			local lado = if k <= 10 then 1 else -1
			local raio = if k % 2 == 0 then 4.7 else 3.9
			local cf = CFrame.new(math.cos(a) * raio, math.sin(a) * raio, 0) * CFrame.Angles(0, 0, a + math.pi / 2 + lado * (if k % 2 == 0 then -0.5 else 0.5))
			table.insert(junta, bruto(CAIXA, Vector3.new(1.35, 0.5, 0.5), cf * CFrame.Angles(math.rad(45), 0, 0)))
		end
		for k = 0, 15 do
			local a = math.rad(-90 + 14 + (k + 0.5) * 332 / 16)
			table.insert(junta, bruto(CAIXA, Vector3.new(1.8, 0.28, 0.4), CFrame.new(math.cos(a) * 4.3, math.sin(a) * 4.3, 0) * CFrame.Angles(0, 0, a + math.pi / 2)))
		end
		return junta, {}
	end,
	Refletor = function() -- corpo de teatro com a boca e as abas; aponta para -Z
		local giro = CFrame.Angles(0, math.pi / 2, 0)
		return { bruto(CAIXA, Vector3.new(0.8, 0.8, 1), CFrame.identity), bruto(CIL, Vector3.new(2.2, 1.5, 1.5), giro), bruto(CIL, Vector3.new(0.7, 2, 2), CFrame.new(0, 0, -1.2) * giro), bruto(CIL, Vector3.new(0.5, 1.1, 1.1), CFrame.new(0, 0, 1.25) * giro),
			bruto(CAIXA, Vector3.new(2.1, 0.2, 0.3), CFrame.new(0, 1.15, 0)), bruto(CAIXA, Vector3.new(0.18, 1.3, 0.3), CFrame.new(1, 0.6, 0)), bruto(CAIXA, Vector3.new(0.18, 1.3, 0.3), CFrame.new(-1, 0.6, 0)) },
			{ bruto(CIL, Vector3.new(0.9, 1.6, 1.6), CFrame.new(0, 0, -1.5) * giro) }
	end,
	Bacia = function() -- a bacia do braseiro, oca, diâmetro 5
		return { bruto(BOLA, Vector3.one * 5, CFrame.identity), bruto(CIL, Vector3.new(0.5, 5.6, 5.6), CFrame.new(0, 0, 0) * EM_PE) },
			{ bruto(CAIXA, Vector3.new(8, 4, 8), CFrame.new(0, 2.2, 0)), bruto(BOLA, Vector3.one * 4.4, CFrame.new(0, 0.3, 0)), bruto(CAIXA, Vector3.new(8, 4, 8), CFrame.new(0, -3.9, 0)) }
	end,
	Acroterio = function() -- a palmeta das pontas dos frontões, 5 de altura
		local junta = { bruto(CAIXA, Vector3.new(3, 0.6, 1.1), CFrame.new(0, 0.3, 0)) }
		for k = -3, 3 do
			local cf = CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, -k * 0.42)
			local alto = 4.2 - math.abs(k) * 0.55
			table.insert(junta, bruto(CAIXA, Vector3.new(0.55, alto, 0.7), cf * CFrame.new(0, alto / 2, 0)))
			table.insert(junta, bruto(BOLA, Vector3.one * 0.95, cf * CFrame.new(0, alto, 0)))
		end
		return junta, {}
	end,
}

local function molde(nome: string): BasePart
	local pronto = moldes[nome]
	if pronto then
		return pronto
	end
	if not oficina then
		local nova = Instance.new("Folder")
		nova.Name = "OficinaKit"
		nova.Parent = Workspace
		oficina = nova
	end
	local junta, tira = ESCULPIR[nome]()
	local corpo: BasePart = junta[1]
	local ok, erro = pcall(function()
		if #junta > 1 then
			local resto = table.move(junta, 2, #junta, 1, {})
			corpo = (junta[1] :: Part):UnionAsync(resto, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Automatic)
			corpo.Parent = oficina
		end
		if #tira > 0 then
			corpo = (corpo :: Part):SubtractAsync(tira, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Automatic)
		end
	end)
	if not ok then
		warn("[Kit]", nome, erro) -- (fica a peça bruta: a arena continua inteira)
	end
	corpo = if #junta > 1 or #tira > 0 then corpo else corpo:Clone()
	if corpo:IsA("PartOperation") then
		corpo.UsePartColor = true
	end
	corpo.Name, corpo.Anchored, corpo.CanCollide, corpo.CanTouch, corpo.CanQuery, corpo.Material = nome, true, false, false, false, LISO
	corpo.Parent = nil
	(oficina :: Folder):ClearAllChildren()
	moldes[nome] = corpo
	return corpo
end

-- uma cópia do molde: "cf" é o centro dela e "tam" o tamanho final
function Kit.peca(pai: Instance, nome: string, tam: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?, solida: boolean?): BasePart
	local p = molde(nome):Clone()
	p.Size, p.CFrame, p.Color, p.Material = tam, cf, cor, material or LISO
	p.CanCollide, p.CanQuery = solida == true, solida == true
	p.CastShadow = tam.Magnitude > 3
	p.Parent = pai
	return p
end

---------------------------------------------------------------------------------------------------------------
-- PEÇAS SIMPLES
function Kit.modelo(pai: Instance?, nome: string): Model
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = pai
	return m
end
function Kit.caixa(pai: Instance, nome: string, tam: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?, solida: boolean?): Part
	return (if solida then Pecas.parte else Pecas.enfeite)({ Name = nome, Size = tam, CFrame = cf, Color = cor, Material = material or LISO }, pai)
end
-- disco em pé no chão: "pe" = o meio da base
function Kit.disco(pai: Instance, nome: string, pe: Vector3, altura: number, diametro: number, cor: Color3, material: Enum.Material?, solido: boolean?): Part
	return (if solido then Pecas.parte else Pecas.enfeite)({ Name = nome, Shape = CIL, Size = Vector3.new(altura, diametro, diametro),
		CFrame = CFrame.new(pe + Vector3.new(0, altura / 2, 0)) * EM_PE, Color = cor, Material = material or LISO }, pai)
end
local caixa, disco = Kit.caixa, Kit.disco

-- parede que ninguém vê nem clica
function Kit.guarda(pai: Instance, tam: Vector3, cf: CFrame)
	local p = caixa(pai, "Guarda", tam, cf, COR.marmore, nil, true)
	p.Transparency, p.CanQuery, p.CastShadow = 1, false, false
end

-- letra gravada numa face da pedra (cor escura, luz do ambiente): a inscrição faz parte da construção
function Kit.gravar(alvo: BasePart, face: Enum.NormalId, texto: string, cor: Color3?, altura: number?): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Inscricao"
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.MaxDistance = face, Enum.SurfaceGuiSizingMode.PixelsPerStud, math.min(32, 1600 / math.max(alvo.Size.X, alvo.Size.Z)), 1, 240
	gui.Parent = alvo
	local t = Instance.new("TextLabel")
	t.AnchorPoint, t.Position, t.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.94, altura or 0.8)
	t.BackgroundTransparency, t.TextScaled, t.Font, t.Text, t.TextColor3 = 1, true, Enum.Font.Antique, texto, cor or COR.gravado
	t.Parent = gui
	return t
end

---------------------------------------------------------------------------------------------------------------
-- CONJUNTOS
-- coluna jônica canelada: "pe" no chão, altura total e raio do fuste
function Kit.coluna(pai: Instance, pe: Vector3, altura: number, raio: number, cor: Color3?, ouro: boolean?)
	local c = cor or COR.marmore
	local e = raio / 2
	local base, topo = 2.2 * e, 2.35 * e
	local m = Kit.modelo(pai, "Coluna")
	Kit.peca(m, "BaseColuna", Vector3.new(6, 2.2, 6) * e, CFrame.new(pe + Vector3.new(0, base / 2, 0)), c)
	Kit.peca(m, "Fuste", Vector3.new(altura - base - topo, 4 * e, 4 * e), CFrame.new(pe + Vector3.new(0, base + (altura - base - topo) / 2, 0)) * EM_PE, c, nil, true)
	Kit.peca(m, "Capitel", Vector3.new(7.6, 2.55, 5.6) * e, CFrame.new(pe + Vector3.new(0, altura - 2.55 * e / 2, 0)), if ouro then COR.ouro else c, if ouro then MT.Metal else nil)
end

-- entablamento reto (arquitrave em duas faixas, filete, friso, dentículos e cornija). cf = o meio da base; corre no X
function Kit.entablamento(pai: Instance, cf: CFrame, comprido: number, alto: number, fundo: number, friso: Color3?): Part
	local m = Kit.modelo(pai, "Entablamento")
	local function faixa(nome: string, y1: number, y2: number, sobra: number, cor: Color3, material: Enum.Material?): Part
		return caixa(m, nome, Vector3.new(comprido + sobra * 2, (y2 - y1) * alto, fundo + sobra * 2), cf * CFrame.new(0, (y1 + y2) / 2 * alto, 0), cor, material)
	end
	faixa("Arquitrave", 0, 0.18, 0, COR.marmore)
	faixa("Arquitrave", 0.18, 0.36, 0.14, COR.marmore)
	faixa("Filete", 0.36, 0.41, 0.3, COR.ouro, MT.Metal)
	local painel = faixa("Friso", 0.41, 0.76, 0.02, friso or COR.calcario)
	faixa("Denticulo", 0.76, 0.83, 0.32, COR.calcarioEscuro)
	faixa("Cornija", 0.83, 0.93, 0.75, COR.marmore)
	faixa("Cimalha", 0.93, 1, 1.05, COR.marmore)
	return painel
end

-- frontão: duas águas, o tímpano recuado e as palmetas nas pontas. cf = o meio da base
function Kit.frontao(pai: Instance, cf: CFrame, largo: number, alto: number, fundo: number, timpano: Color3?)
	local m = Kit.modelo(pai, "Frontao")
	local a = math.atan2(alto, largo / 2)
	local agua = math.sqrt(alto ^ 2 + (largo / 2) ^ 2)
	for _, s in { -1, 1 } do
		-- (a cunha do Roblox sobe para +Z)
		Pecas.cunha({ Name = "Timpano", Size = Vector3.new(fundo * 0.6, alto, largo / 2), CFrame = cf * CFrame.new(s * largo / 4, alto / 2, 0) * CFrame.Angles(0, -s * math.pi / 2, 0),
			Color = timpano or COR.calcario, CanCollide = false, CanQuery = false, CanTouch = false }, m)
		local telhado = cf * CFrame.new(s * largo / 4, alto / 2, 0) * CFrame.Angles(0, 0, -s * a)
		caixa(m, "Agua", Vector3.new(agua + 0.9, 1.1, fundo + 1.2), telhado, COR.marmore)
		caixa(m, "Telhas", Vector3.new(agua + 0.9, 0.4, fundo + 0.8), telhado * CFrame.new(0, 0.75, 0), COR.argila)
		for _, z in { -1, 1 } do
			caixa(m, "FioTelhado", Vector3.new(agua + 0.9, 0.4, 0.4), telhado * CFrame.new(0, 0.75, z * (fundo / 2 + 0.6)), COR.ouro, MT.Metal)
		end
		Kit.peca(m, "Acroterio", Vector3.new(4.6, 4.6, 0.9), cf * CFrame.new(s * largo / 2, 2.9, 0), COR.ouro, MT.Metal)
	end
	Kit.peca(m, "Acroterio", Vector3.new(6.4, 6.4, 1.1), cf * CFrame.new(0, alto + 3.8, 0), COR.ouro, MT.Metal)
end

-- balaustrada de A até B (no chão), com pilaretes nas pontas; "barra" = altura da parede invisível por cima
function Kit.balaustrada(pai: Instance, a: Vector3, b: Vector3, barra: number?)
	local m = Kit.modelo(pai, "Balaustrada")
	local comprido = (b - a).Magnitude
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0) -- (corre no X)
	local pe = caixa(m, "Rodape", Vector3.new(comprido, 0.45, 1.1), cf * CFrame.new(0, 0.225, 0), COR.calcario, nil, true)
	pe.CastShadow = false
	caixa(m, "Corrimao", Vector3.new(comprido, 0.4, 1.2), cf * CFrame.new(0, 3.25, 0), COR.marmore, nil, true)
	local n = math.max(1, math.floor(comprido / 2.2))
	for k = 1, n do
		Kit.peca(m, "Balaustre", Vector3.new(0.8, 2.6, 0.8), cf * CFrame.new(-comprido / 2 + (k - 0.5) * comprido / n, 1.75, 0), COR.marmore).CastShadow = false
	end
	for _, s in { -1, 1 } do
		caixa(m, "Pilarete", Vector3.new(1.5, 3.7, 1.5), cf * CFrame.new(s * comprido / 2, 1.85, 0), COR.calcario, nil, true)
	end
	Kit.guarda(m, Vector3.new(comprido, barra or 14, 0.4), cf * CFrame.new(0, (barra or 14) / 2, 0))
end

-- braseiro de bronze em pedestal de pedra, com fogo. "alto" = até a borda da bacia
function Kit.braseiro(pai: Instance, pe: Vector3, alto: number, luz: number?)
	local m = Kit.modelo(pai, "Braseiro")
	local e = alto / 7
	caixa(m, "Soco", Vector3.new(3.4, 0.7, 3.4) * e, CFrame.new(pe + Vector3.new(0, 0.35 * e, 0)), COR.calcarioEscuro, nil, true)
	caixa(m, "Pedestal", Vector3.new(2.5, 3.6, 2.5) * e, CFrame.new(pe + Vector3.new(0, 2.5 * e, 0)), COR.calcario, nil, true)
	caixa(m, "Aba", Vector3.new(3, 0.4, 3) * e, CFrame.new(pe + Vector3.new(0, 4.5 * e, 0)), COR.ouro, MT.Metal)
	Kit.peca(m, "Bacia", Vector3.new(4.4, 1.7, 4.4) * e, CFrame.new(pe + Vector3.new(0, 5.9 * e, 0)), COR.bronze, MT.Metal)
	local brasa = disco(m, "Brasa", pe + Vector3.new(0, 6.1 * e, 0), 0.25 * e, 3.3 * e, rgb(255, 120, 44), MT.Neon)
	local chama = caixa(m, "Chama", Vector3.new(2, 0.2, 2) * e, CFrame.new(brasa.Position), COR.ouro)
	chama.Transparency = 1
	local fogo = Instance.new("Fire")
	fogo.Size, fogo.Heat, fogo.Color, fogo.SecondaryColor = 7 * e, 13, rgb(255, 158, 58), rgb(255, 70, 18)
	fogo.Parent = chama
	if luz ~= 0 then
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness = rgb(255, 176, 98), 24, luz or 0.8
		l.Parent = chama
	end
end

-- estela de pedra com a inscrição gravada dos dois lados; a frente é -Z do cf (no chão)
function Kit.estela(pai: Instance, cf: CFrame, largo: number, alto: number, titulo: string, linha: string?): Model
	local m = Kit.modelo(pai, "Estela")
	caixa(m, "Soco", Vector3.new(largo + 1.2, 0.9, 2.4), cf * CFrame.new(0, 0.45, 0), COR.calcarioEscuro, nil, true)
	local corpo = caixa(m, "Corpo", Vector3.new(largo, alto, 1.3), cf * CFrame.new(0, 0.9 + alto / 2, 0), COR.calcario, nil, true)
	caixa(m, "Aba", Vector3.new(largo + 0.8, 0.5, 2), cf * CFrame.new(0, 1.15 + alto, 0), COR.marmore)
	Kit.peca(m, "Acroterio", Vector3.new(largo * 0.42, largo * 0.42, 0.7), cf * CFrame.new(0, 1.4 + alto + largo * 0.21, 0), COR.bronze, MT.Metal)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local t = Kit.gravar(corpo, face, titulo, nil, if linha then 0.42 else 0.7)
		if linha then
			t.Position = UDim2.fromScale(0.5, 0.36)
			local gui = t.Parent :: Instance
			local l = t:Clone()
			l.Font, l.Text, l.Position, l.Size = Enum.Font.Merriweather, linha, UDim2.fromScale(0.5, 0.72), UDim2.fromScale(0.84, 0.2)
			l.Parent = gui
		end
	end
	return m
end

-- terminou de construir: os moldes ficam guardados fora do mundo, onde a tela da Escadaria também os copia
function Kit.guardar()
	if oficina then
		oficina:Destroy()
		oficina = nil
	end
	local caixaDeMoldes = Instance.new("Folder")
	caixaDeMoldes.Name = "MoldesKit"
	for _, m in moldes do
		m.Parent = caixaDeMoldes
	end
	caixaDeMoldes.Parent = ReplicatedStorage
end

return Kit
