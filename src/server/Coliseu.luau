--!strict
-- COLISEU do evento "Espada na Areia" (a lógica fica em src/server/Evento.luau; a forma, em
-- src/shared/ColiseuForma.luau). Fica no fim da via sacra, ao sul do templo. É a parte mais pesada do jogo:
--   arena oval de areia com alçapões de madeira
--   muro da arena de mármore com pilastras, faixa vermelha, estandartes, balaustrada e tochas (as do templo)
--   dois portões grandes nas pontas, com frontão, colunas e porta de madeira
--   arquibancada de arenito em 3 setores, com a borda de cada degrau, escadarias, corredores, muretas de
--   mármore e as portas dos túneis (vomitórios)
--   camarote do imperador e o dos cônsules
--   galeria de colunas com telhado no alto, ático com mastros e o toldo (velarium) cobrindo um lado
--   fachada de fora: três andares de arcos com meias-colunas e cornijas
--   um trecho em ruína (como o de Roma), com tijolos à mostra e entulho
--   em volta: praça de pedra e ciprestes; a via sacra (src/server/Templo.luau) chega pelo norte
-- Só a areia, o muro e uma parede invisível em cima dele colidem: o resto é cenário (leve para a física).

local Forma = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ColiseuForma"))
local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Templo = require(script.Parent:WaitForChild("Templo"))
local Complexo = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Complexo"))

local M = Enum.Material
local TAU = math.pi * 2
local N = Forma.N
local C = Forma.CENTRO
local A, B = Forma.A, Forma.B

local Coliseu = {}
Coliseu.CENTRO = C
Coliseu.A = A
Coliseu.B = B

local TRAVERTINO = { Color3.fromRGB(216, 200, 170), Color3.fromRGB(204, 186, 154), Color3.fromRGB(224, 210, 182) }
local ARENITO = { Color3.fromRGB(206, 178, 138), Color3.fromRGB(196, 166, 126), Color3.fromRGB(214, 188, 150) }
local MARMORE = Color3.fromRGB(238, 232, 220)
local ESCURO = Color3.fromRGB(34, 26, 20)
local AREIA = Color3.fromRGB(220, 188, 136)
local VERMELHO = Color3.fromRGB(140, 30, 26)
local TELHA = Color3.fromRGB(158, 76, 48)
local TIJOLO = Color3.fromRGB(150, 82, 58)
local OURO = Pecas.CORES.ouro
local MADEIRA = Color3.fromRGB(92, 60, 36)

local function peca(pai: Instance, nome: string, tamanho: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?, solida: boolean?): Part
	local props: { [string]: any } = { Name = nome, Size = tamanho, CFrame = cf, Color = cor, Material = material or M.Limestone }
	return if solida then Pecas.parte(props, pai) else Pecas.enfeite(props, pai)
end

local function cilindro(pai: Instance, nome: string, comprimento: number, diametro: number, cf: CFrame, cor: Color3, material: Enum.Material?): Part
	local p = peca(pai, nome, Vector3.new(comprimento, diametro, diametro), cf, cor, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- coluna em pé (base, fuste e capitel); base = o pé da coluna
local function coluna(pai: Instance, base: CFrame, altura: number, diametro: number, cor: Color3, material: Enum.Material?)
	peca(pai, "Plinto", Vector3.new(diametro * 1.4, 0.3, diametro * 1.4), base * CFrame.new(0, 0.15, 0), cor, material)
	cilindro(pai, "Fuste", altura - 0.6, diametro, base * CFrame.new(0, altura / 2, 0) * Pecas.VERTICAL, cor, material)
	peca(pai, "Capitel", Vector3.new(diametro * 1.5, 0.3, diametro * 1.5), base * CFrame.new(0, altura - 0.15, 0), cor, material)
end

local function modelo(pai: Instance, nome: string): Model
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = pai
	return m
end

-- bloco do segmento i entre d1 e d2, de y1 a y2 (alturas acima da areia). Os segmentos vizinhos se sobrepõem
-- nas pontas (para fechar a curva); nos ímpares o bloco é 0,03 maior em volta, senão as faces de cima, da frente
-- e de trás dos dois ficam no mesmo plano na sobreposição e tremem quando a câmera mexe (z-fighting)
local function bloco(pai: Instance, nome: string, i: number, d1: number, d2: number, y1: number, y2: number, cor: Color3, material: Enum.Material?, solida: boolean?): Part
	local e = (i % 2) * 0.03
	d1, d2, y1, y2 = d1 - e, d2 + e, y1 - e, y2 + e
	local ref, comprimento = Forma.referencia(i, d1, d2)
	return peca(pai, nome, Vector3.new(comprimento, y2 - y1, d2 - d1), ref * CFrame.new(0, (y1 + y2) / 2, 0), cor, material, solida)
end

---------------------------------------------------------------------------------------------------------------
local function arena(pai: Instance)
	local m = modelo(pai, "Arena")
	local areia = peca(m, "Areia", Vector3.new(2 * (A + Forma.PODIO + 1), 2, 2 * (B + Forma.PODIO + 1)), CFrame.new(C - Vector3.new(0, 1, 0)), AREIA, M.Sand, true)
	areia.CanQuery = true
	-- alçapões de madeira do subsolo (de onde saíam as feras), alinhados no eixo comprido
	for _, x in { -0.62, -0.38, 0.38, 0.62 } do
		local cf = CFrame.new(C + Vector3.new(A * x, 0.03, 0))
		peca(m, "Alcapao", Vector3.new(5, 0.08, 5), cf, MADEIRA, M.WoodPlanks)
		for _, dz in { -1.6, 1.6 } do
			peca(m, "Ferragem", Vector3.new(5.06, 0.1, 0.3), cf * CFrame.new(0, 0.02, dz), Color3.fromRGB(52, 48, 44), M.Metal)
		end
		peca(m, "Argola", Vector3.new(0.5, 0.12, 0.5), cf * CFrame.new(1.8, 0.04, 0), Color3.fromRGB(52, 48, 44), M.Metal)
	end
end

local function podio(pai: Instance)
	local m = modelo(pai, "Podio")
	local P, H = Forma.PODIO, Forma.ALTURA_PODIO
	for i = 1, N do
		local ref, comprimento = Forma.referencia(i, 0, P)
		bloco(m, "Muro", i, 0, P, 0, H, MARMORE, M.Marble, true)
		bloco(m, "Rodape", i, -0.2, 0.4, 0, 0.8, TRAVERTINO[2], M.Limestone)
		bloco(m, "Faixa", i, -0.07, 0.2, 2.2, 2.8, VERMELHO, M.Fabric)
		bloco(m, "FaixaOuro", i, -0.09, 0.1, 2.8, 2.95, OURO, M.Metal)
		bloco(m, "Cornija", i, -0.35, P + 0.1, H, H + 0.45, TRAVERTINO[3], M.Limestone)
		-- pilastra na junta de cada segmento, de frente para a arena (+Z é para dentro)
		peca(m, "Pilastra", Vector3.new(0.7, H - 1, 0.3), ref * CFrame.new(comprimento / 2, (H - 1) / 2 + 0.8, P / 2 + 0.12), TRAVERTINO[3], M.Marble)
		-- balaustrada de bronze na beira do muro
		bloco(m, "Corrimao", i, 0.15, 0.4, H + 1.55, H + 1.75, Pecas.CORES.metal, M.Metal)
		peca(m, "Balaustre", Vector3.new(0.2, 1.15, 0.2), ref * CFrame.new(comprimento / 2, H + 1, P / 2 - 0.28), Pecas.CORES.metal, M.Metal)
		-- ninguém sai da arena pulando
		local barreira = bloco(m, "Barreira", i, 0, 1, H, 40, MARMORE, M.SmoothPlastic, true)
		barreira.Transparency = 1
	end
end

-- estandarte vermelho pendurado na face do muro da arena
local function estandarte(pai: Instance, i: number)
	local m = modelo(pai, "Estandarte")
	local ref = Forma.referencia(i, 0, Forma.PODIO)
	local cf = ref * CFrame.new(0, Forma.ALTURA_PODIO - 2.6, Forma.PODIO / 2 + 0.12)
	peca(m, "Pano", Vector3.new(3.2, 4.6, 0.06), cf, VERMELHO, M.Fabric)
	peca(m, "Borda", Vector3.new(3.5, 4.9, 0.04), cf * CFrame.new(0, 0, -0.03), OURO, M.Fabric)
	peca(m, "Ponta", Vector3.new(2.3, 2.3, 0.06), cf * CFrame.new(0, -2.3, 0) * CFrame.Angles(0, 0, math.pi / 4), VERMELHO, M.Fabric)
	cilindro(m, "Emblema", 0.06, 1.6, cf * CFrame.new(0, 0.6, 0.06) * CFrame.Angles(0, math.pi / 2, 0), OURO, M.Metal)
	cilindro(m, "Miolo", 0.07, 1.1, cf * CFrame.new(0, 0.6, 0.07) * CFrame.Angles(0, math.pi / 2, 0), VERMELHO, M.Fabric)
	peca(m, "Haste", Vector3.new(4, 0.2, 0.2), cf * CFrame.new(0, 2.4, 0.1), OURO, M.Metal)
end

-- portão grande na ponta da arena (t = 0 ou pi): túnel, colunas, frontão e a porta de madeira meio aberta
local function portao(pai: Instance, t: number)
	local m = modelo(pai, "Portao")
	local fora = (Forma.ponto(10, t) - Forma.ponto(0, t)).Unit
	local base = CFrame.lookAt(Forma.ponto(0, t), Forma.ponto(0, t) - fora) -- -Z olha para dentro da arena
	local frente = base * CFrame.new(0, 0, -0.05)
	local largura, altura = 9, 7
	peca(m, "Tunel", Vector3.new(largura, altura, 0.3), frente * CFrame.new(0, altura / 2, 0), ESCURO, M.SmoothPlastic)
	cilindro(m, "Arco", 0.3, largura, frente * CFrame.new(0, altura, 0) * CFrame.Angles(0, math.pi / 2, 0), ESCURO, M.SmoothPlastic)
	cilindro(m, "Aduelas", 0.24, largura + 1.4, frente * CFrame.new(0, altura, 0.1) * CFrame.Angles(0, math.pi / 2, 0), TRAVERTINO[3], M.Limestone)
	for _, lado in { -1, 1 } do
		-- folhas da porta de madeira, meio abertas
		local folha = frente * CFrame.new(lado * (largura / 2 - 0.2), altura * 0.45, -0.6) * CFrame.Angles(0, lado * math.rad(-30), 0) * CFrame.new(-lado * 2.1, 0, 0)
		peca(m, "Folha", Vector3.new(4.2, altura * 0.9, 0.3), folha, MADEIRA, M.WoodPlanks)
		for _, y in { -2, 0, 2 } do
			peca(m, "Ferragem", Vector3.new(4.25, 0.26, 0.36), folha * CFrame.new(0, y, 0), Color3.fromRGB(48, 44, 40), M.Metal)
		end
		-- colunas e tocha de cada lado
		coluna(m, frente * CFrame.new(lado * (largura / 2 + 1.4), 0, -0.7), Forma.ALTURA_PODIO + 3, 1, MARMORE, M.Marble)
		Templo.tocha(m, (frente * CFrame.new(lado * (largura / 2 + 4.5), 0, -3)).Position)
	end
	-- entablamento e frontão triangular por cima do portão
	local topo = frente * CFrame.new(0, Forma.ALTURA_PODIO + 3, -0.7)
	peca(m, "Entablamento", Vector3.new(largura + 5, 1, 1.6), topo * CFrame.new(0, 0.5, 0), MARMORE, M.Marble)
	peca(m, "Friso", Vector3.new(largura + 5.1, 0.3, 1.66), topo * CFrame.new(0, 0.3, 0), OURO, M.Metal)
	for _, lado in { -1, 1 } do
		local cunha = Instance.new("WedgePart")
		cunha.Name = "Fronton"
		cunha.Anchored = true
		cunha.CanCollide, cunha.CanQuery, cunha.CanTouch = false, false, false
		cunha.Material = M.Marble
		cunha.Color = MARMORE
		cunha.Size = Vector3.new(1.4, 2.6, (largura + 5) / 2)
		cunha.CFrame = topo * CFrame.new(lado * (largura + 5) / 4, 2.3, 0) * CFrame.Angles(0, lado * math.pi / 2, 0)
		cunha.Parent = m
	end
	cilindro(m, "Escudo", 0.2, 1.6, topo * CFrame.new(0, 2.1, -0.75) * CFrame.Angles(0, math.pi / 2, 0), OURO, M.Metal)
end

local function arquibancada(pai: Instance)
	local m = modelo(pai, "Arquibancada")
	for i = 1, N do
		local desabados = Forma.desabados(i)
		local escada = Forma.escada(i)
		local camarote = Forma.camarote(i)
		local ref, comprimento = Forma.referencia(i, Forma.PODIO, Forma.PODIO + 1)
		-- terraço dos nobres em cima do muro (piso de mármore)
		bloco(m, "Terraco", i, Forma.PODIO, Forma.PODIO + Forma.TERRACO, Forma.ALTURA_PODIO + 0.3, Forma.ALTURA_PODIO + 0.6, TRAVERTINO[3], M.Marble)
		for k = 0, Forma.DEGRAUS - 1 do
			if k >= Forma.DEGRAUS - desabados then
				continue
			end
			if camarote and k < Forma.DEGRAUS_CAMAROTE then
				continue
			end
			local d1, topo = Forma.degrau(k)
			local d2 = d1 + Forma.FUNDO
			local cor = ARENITO[(k + i) % 3 + 1]
			bloco(m, "Degrau", i, d1, d2, topo - 3.2, topo, if escada then TRAVERTINO[2] else cor, M.Sandstone)
			bloco(m, "Borda", i, d1 - 0.08, d1 + 0.45, topo - 0.22, topo + 0.06, TRAVERTINO[3], M.Limestone)
			if escada then
				-- degrau do meio da escadaria (meia altura), mais claro
				local refK = Forma.referencia(i, d1, d2)
				peca(m, "Escadaria", Vector3.new(2.6, Forma.ALTURA / 2, Forma.FUNDO / 2), refK * CFrame.new(0, topo + Forma.ALTURA / 4, Forma.FUNDO / 4), TRAVERTINO[1], M.Limestone)
			end
		end
		-- corredores entre setores e a mureta de mármore na frente do setor de cima, com as portas dos túneis
		for s = 1, #Forma.SETORES - 1 do
			local k = Forma.primeiro(s)
			if k >= Forma.DEGRAUS - desabados then
				continue
			end
			local d1, topo = Forma.degrau(k)
			local _, topoAntes = Forma.degrau(k - 1)
			bloco(m, "Corredor", i, d1 - Forma.CORREDOR, d1, topoAntes - 0.4, topoAntes, TRAVERTINO[2], M.Pavement)
			bloco(m, "Mureta", i, d1 - 0.3, d1 + 0.05, topoAntes, topo - Forma.ALTURA + 0.3, MARMORE, M.Marble)
			if (i + Forma.VOMITORIO_CADA / 2) % Forma.VOMITORIO_CADA == 0 then
				local refM = Forma.referencia(i, d1 - 0.3, d1)
				local alturaPorta = topo - topoAntes - 0.2
				peca(m, "Vomitorio", Vector3.new(2.6, alturaPorta, 0.12), refM * CFrame.new(0, topoAntes + alturaPorta / 2, 0.22), ESCURO, M.SmoothPlastic)
				-- porta em arco, com moldura de mármore
				cilindro(m, "ArcoVomitorio", 0.12, 2.6, refM * CFrame.new(0, topoAntes + alturaPorta, 0.22) * CFrame.Angles(0, math.pi / 2, 0), ESCURO, M.SmoothPlastic)
				cilindro(m, "Moldura", 0.08, 3.3, refM * CFrame.new(0, topoAntes + alturaPorta, 0.18) * CFrame.Angles(0, math.pi / 2, 0), MARMORE, M.Marble)
			end
		end
		if desabados > 0 then
			-- onde desabou: tijolos à mostra e entulho
			local k = Forma.DEGRAUS - desabados - 1
			local d1, topo = Forma.degrau(k)
			bloco(m, "Tijolos", i, d1 + Forma.FUNDO, d1 + Forma.FUNDO + 1.2, topo - 6, topo + 1.5, TIJOLO, M.Brick)
			local refE = Forma.referencia(i, d1 + Forma.FUNDO + 1.2, d1 + Forma.FUNDO + 8)
			local rng = Random.new(i)
			for _ = 1, 4 do
				peca(m, "Entulho", Vector3.new(rng:NextNumber(1.2, 3), rng:NextNumber(0.8, 2), rng:NextNumber(1.2, 2.8)),
					refE * CFrame.new(rng:NextNumber(-comprimento / 2, comprimento / 2), topo - 1, rng:NextNumber(-3, 3)) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 3), rng:NextNumber(0, 1)),
					if rng:NextNumber() < 0.4 then TIJOLO else TRAVERTINO[rng:NextInteger(1, 3)], if rng:NextNumber() < 0.4 then M.Brick else M.Limestone)
			end
		end
	end
end

-- Muro de fora: arcos por fora em três andares, meia-coluna entre eles, cornijas, ático com pilastras e janelas,
-- e por dentro a galeria de colunas com telhado de telha. Na ruína, os andares de cima não existem mais.
local function fachada(pai: Instance)
	local m = modelo(pai, "Fachada")
	local d1, d2 = Forma.FACHADA, Forma.FACHADA + Forma.GROSSURA
	local ANDAR = Forma.ANDAR
	for i = 1, N do
		local ruina = Forma.ruina(i)
		local andares = if ruina == 2 then 1 elseif ruina == 1 then 2 else Forma.ANDARES
		local ref, comprimento = Forma.referencia(i, d1, d2)
		local fora = -Forma.GROSSURA / 2 - 0.08
		for andar = 0, andares - 1 do
			local y0 = andar * ANDAR
			bloco(m, "Muro", i, d1, d2, y0, y0 + ANDAR, TRAVERTINO[(i + andar) % 3 + 1], M.Limestone)
			local largura = comprimento * 0.5
			local alturaVao = ANDAR - 2 - largura / 2
			peca(m, "Vao", Vector3.new(largura, alturaVao, 0.14), ref * CFrame.new(0, y0 + 0.5 + alturaVao / 2, fora), ESCURO, M.SmoothPlastic)
			local topoArco = ref * CFrame.new(0, y0 + 0.5 + alturaVao, fora) * CFrame.Angles(0, math.pi / 2, 0)
			cilindro(m, "Arco", 0.14, largura, topoArco, ESCURO, M.SmoothPlastic)
			cilindro(m, "Aduelas", 0.1, largura + 0.9, topoArco * CFrame.new(-0.05, 0, 0), TRAVERTINO[3], M.Limestone)
			-- meia-coluna na ponta do segmento (mais grossa embaixo)
			local grossura = 1.3 - andar * 0.2
			cilindro(m, "Coluna", ANDAR - 1.4, grossura, ref * CFrame.new(comprimento / 2, y0 + (ANDAR - 1.4) / 2 + 0.2, fora + 0.1) * Pecas.VERTICAL, TRAVERTINO[3], M.Limestone)
			bloco(m, "Cornija", i, d1 - 0.1, d2 + 0.6, y0 + ANDAR - 0.9, y0 + ANDAR + 0.07, TRAVERTINO[3], M.Limestone) -- (acima do topo do muro)
		end
		if andares == Forma.ANDARES then
			local y0 = Forma.ANDARES * ANDAR
			bloco(m, "Atico", i, d1, d2, y0, y0 + Forma.ATICO, TRAVERTINO[i % 3 + 1], M.Limestone)
			if i % 2 == 0 then
				peca(m, "Janela", Vector3.new(2, 2.6, 0.14), ref * CFrame.new(0, y0 + Forma.ATICO * 0.55, fora), ESCURO, M.SmoothPlastic)
			end
			peca(m, "PilastraAtico", Vector3.new(1, Forma.ATICO - 1, 0.4), ref * CFrame.new(comprimento / 2, y0 + (Forma.ATICO - 1) / 2, fora - 0.1), TRAVERTINO[3], M.Limestone)
			bloco(m, "Coroa", i, d1 - 0.3, d2 + 0.5, y0 + Forma.ATICO, y0 + Forma.ATICO + 0.8, TRAVERTINO[3], M.Limestone)
		end
		-- galeria de colunas atrás do último degrau, com telhado (só onde a arquibancada não desabou)
		if Forma.desabados(i) == 0 then
			local yG = Forma.TOPO_ARQUIBANCADA
			local refG, compG = Forma.referencia(i, Forma.FACHADA - 1.6, Forma.FACHADA - 1)
			bloco(m, "PisoGaleria", i, Forma.FACHADA - 2.3, Forma.FACHADA, yG - 0.4, yG + 0.07, TRAVERTINO[2], M.Pavement) -- (acima do último degrau)
			coluna(m, refG * CFrame.new(compG / 2, yG, 0), 6.5, 0.7, MARMORE, M.Marble)
			bloco(m, "Arquitrave", i, Forma.FACHADA - 2.4, Forma.FACHADA + 0.1, yG + 6.5, yG + 7.2, TRAVERTINO[3], M.Limestone)
			bloco(m, "Telhado", i, Forma.FACHADA - 3, Forma.FACHADA + 0.2, yG + 7.2, yG + 7.6, TELHA, M.Slate)
		end
	end
end

-- camarote: plataforma no meio do lado comprido, colunas, toldo, tronos e o medalhão com a águia no muro
local function camarote(pai: Instance, i: number, imperial: boolean)
	local m = modelo(pai, if imperial then "CamaroteImperial" else "CamaroteConsul")
	local dFim = Forma.degrau(Forma.DEGRAUS_CAMAROTE)
	local ref = Forma.referencia(i, Forma.PODIO, dFim)
	local fundo = dFim - Forma.PODIO
	local y = Forma.ALTURA_PODIO + 0.6
	local roxo = Color3.fromRGB(96, 30, 96)
	local largura = 16
	-- +Z é para a arena: o fundo do camarote fica em -Z
	peca(m, "Plataforma", Vector3.new(largura, 0.6, fundo), ref * CFrame.new(0, y - 0.3, 0), MARMORE, M.Marble)
	peca(m, "Tapete", Vector3.new(largura - 2, 0.06, fundo - 2), ref * CFrame.new(0, y + 0.03, 0), if imperial then roxo else VERMELHO, M.Fabric)
	peca(m, "Fundo", Vector3.new(largura, 9, 1), ref * CFrame.new(0, y + 4.5, -fundo / 2 + 0.5), MARMORE, M.Marble)
	for _, lado in { -1, 1 } do
		peca(m, "Lado", Vector3.new(1, 9, fundo), ref * CFrame.new(lado * (largura / 2 - 0.5), y + 4.5, 0), MARMORE, M.Marble)
		for _, z in { fundo / 2 - 1, 0 } do
			coluna(m, ref * CFrame.new(lado * (largura / 2 - 1.6), y, z), 8.6, 0.8, MARMORE, M.Marble)
		end
	end
	local toldo = peca(m, "Toldo", Vector3.new(largura + 0.6, 0.3, fundo + 0.6), ref * CFrame.new(0, y + 9.4, 0), if imperial then roxo else VERMELHO, M.Fabric)
	toldo.CastShadow = true
	peca(m, "Cornija", Vector3.new(largura + 0.8, 0.5, fundo + 0.8), ref * CFrame.new(0, y + 9, 0), OURO, M.Metal)
	for x = -largura / 2 + 1, largura / 2 - 1, 2 do
		peca(m, "Franja", Vector3.new(1.6, 0.8, 0.06), ref * CFrame.new(x, y + 8.4, fundo / 2 + 0.35), OURO, M.Fabric)
	end
	for _, x in (if imperial then { 0 } else { -2.5, 2.5 }) do
		peca(m, "Trono", Vector3.new(2.4, 1.4, 2), ref * CFrame.new(x, y + 0.7, -fundo / 2 + 2.5), MARMORE, M.Marble)
		peca(m, "Encosto", Vector3.new(2.4, 3.4, 0.4), ref * CFrame.new(x, y + 2.3, -fundo / 2 + 1.4), OURO, M.Metal)
		peca(m, "Almofada", Vector3.new(2.2, 0.3, 1.8), ref * CFrame.new(x, y + 1.55, -fundo / 2 + 2.5), roxo, M.Fabric)
	end
	-- medalhão com a águia no muro da arena, embaixo do camarote
	local muro = Forma.referencia(i, 0, Forma.PODIO)
	local aguia = muro * CFrame.new(0, Forma.ALTURA_PODIO - 3.6, Forma.PODIO / 2 + 0.1)
	local deitado = CFrame.Angles(0, math.pi / 2, 0)
	cilindro(m, "Coroa", 0.3, 4.4, aguia * deitado, OURO, M.Metal)
	cilindro(m, "FundoAguia", 0.32, 3.6, aguia * CFrame.new(0, 0, 0.02) * deitado, VERMELHO, M.Fabric)
	for _, lado in { -1, 1 } do
		peca(m, "Asa", Vector3.new(1.4, 0.55, 0.12), aguia * CFrame.new(lado * 0.7, 0.3, 0.24) * CFrame.Angles(0, 0, lado * math.rad(25)), OURO, M.Metal)
	end
	peca(m, "CorpoAguia", Vector3.new(0.5, 1.4, 0.12), aguia * CFrame.new(0, -0.1, 0.24), OURO, M.Metal)
end

-- mastros no ático e o toldo (velarium) listrado cobrindo um lado da arquibancada de cima
local function velarium(pai: Instance)
	local m = modelo(pai, "Velarium")
	for i = 1, N do
		local f = (i - 0.5) / N
		local t = Forma.angulo(i)
		if Forma.ruina(i) ~= 0 then
			continue
		end
		local comToldo = f > 0.06 and f < 0.44
		local pe = Forma.ponto(Forma.FACHADA + Forma.GROSSURA / 2, t) + Vector3.new(0, Forma.ALTURA_TOTAL + 0.8, 0)
		if i % 2 == 0 or comToldo then
			cilindro(m, "Mastro", 11, 0.45, CFrame.new(pe + Vector3.new(0, 5.5, 0)) * Pecas.VERTICAL, Color3.fromRGB(110, 76, 46), M.Wood)
			if i % 4 == 0 then
				local para = (Forma.ponto(0, t) - Forma.ponto(10, t)).Unit
				local cf = CFrame.lookAt(pe + Vector3.new(0, 9.6, 0), pe + Vector3.new(0, 9.6, 0) + para)
				peca(m, "Flamula", Vector3.new(0.08, 2, 4.4), cf * CFrame.new(0, 0, -2.2), if i % 8 == 0 then OURO else VERMELHO, M.Fabric)
			end
		end
		if comToldo then
			-- a lona: do alto do mastro até em cima do setor de cima
			local de = pe + Vector3.new(0, 8, 0)
			local ate = Forma.ponto(Forma.FACHADA - 26, t) + Vector3.new(0, Forma.ALTURA_TOTAL - 2, 0)
			local _, comprimento = Forma.referencia(i, Forma.FACHADA - 13, Forma.FACHADA - 12)
			local lona = peca(m, "Lona", Vector3.new(comprimento * 0.98, 0.12, (ate - de).Magnitude),
				CFrame.lookAt((de + ate) / 2, ate), if i % 2 == 0 then Color3.fromRGB(236, 222, 196) else Color3.fromRGB(176, 60, 44), M.Fabric)
			lona.CastShadow = true
			local topoMastro = pe + Vector3.new(0, 10.8, 0)
			peca(m, "Corda", Vector3.new(0.1, 0.1, (ate - topoMastro).Magnitude), CFrame.lookAt((ate + topoMastro) / 2, ate), Color3.fromRGB(120, 100, 70), M.Fabric)
		end
	end
end

local function campo(pai: Instance)
	local m = modelo(pai, "Campo")
	-- o chão embaixo de tudo (em volta é o terreno do monte: src/server/Templo.luau)
	local chao = peca(m, "Largo", Vector3.new(370, 2, 312), CFrame.new(C - Vector3.new(0, 1.05, 0)), Color3.fromRGB(190, 176, 148), M.SmoothPlastic, true)
	chao.CanQuery = true
	-- paredes invisíveis na fachada: na arena só se entra pelo evento
	for i = 1, N, 2 do
		local ref, comprimento = Forma.referencia(i, Forma.FACHADA, Forma.FACHADA + Forma.GROSSURA)
		local barreira = peca(m, "Barreira", Vector3.new(comprimento * 2, 40, 2), ref * CFrame.new(comprimento / 2, 20, 0), ESCURO, nil, true)
		barreira.Transparency = 1
		barreira.CanQuery = false
	end
	-- praça de pedra em volta do coliseu
	for i = 1, N do
		bloco(m, "Praca", i, Forma.FACHADA + Forma.GROSSURA, Forma.FACHADA + Forma.GROSSURA + 22, -0.05, 0.05,
			if i % 2 == 0 then Color3.fromRGB(180, 170, 150) else Color3.fromRGB(170, 160, 142), M.Cobblestone)
	end
	local rng = Random.new(3)
	for k = 0, 33 do
		-- em volta do largo, menos na chegada da via sacra (ao norte)
		local t = k / 34 * TAU
		local x, z = 215 * math.cos(t), 192 * math.sin(t)
		if not (z < 0 and math.abs(x) < 45) and not Complexo.dentro(C.X + x, C.Z + z, 10) then
			Templo.cipreste(m, C + Vector3.new(x + rng:NextNumber(-7, 7), -1, z + rng:NextNumber(-7, 7)), rng:NextNumber(36, 54))
		end
	end
end

function Coliseu.construir(): Model
	local raiz = Instance.new("Model")
	raiz.Name = "Coliseu"
	-- monta em partes (uma folga ao servidor entre elas) e só então põe no mundo
	arena(raiz)
	podio(raiz)
	task.wait()
	for i = 4, N, 8 do
		estandarte(raiz, i)
	end
	for i = 8, N, 8 do
		if not Forma.portao(i) and not Forma.camarote(i) then
			Templo.tocha(raiz, Forma.ponto(Forma.PODIO / 2, Forma.angulo(i) + math.pi / N) + Vector3.new(0, Forma.ALTURA_PODIO + 0.6, 0))
		end
	end
	portao(raiz, 0)
	portao(raiz, math.pi)
	arquibancada(raiz)
	task.wait()
	fachada(raiz)
	task.wait()
	camarote(raiz, Forma.CAMAROTE[1], true)
	camarote(raiz, Forma.CAMAROTE[2], false)
	velarium(raiz)
	campo(raiz)
	raiz.Parent = workspace
	return raiz
end

-- lugar de cada um dos n jogadores na arena: numa volta no meio da areia, olhando para o centro.
-- Devolve o pé da espada (no chão) e onde o jogador fica (de frente para a espada).
function Coliseu.lugar(k: number, n: number): (Vector3, Vector3)
	local t = (k - 0.5) / math.max(n, 1) * TAU + math.pi / 2
	local escala = if n <= 1 then 0.2 else 0.32
	local espada = C + Vector3.new(A * escala * math.cos(t), 0, B * escala * math.sin(t))
	local fora = Vector3.new(math.cos(t) * A, 0, math.sin(t) * B).Unit
	return espada, espada + fora * 2.4
end

-- um lugar qualquer perto do meio da arena (para quem entra antes de começar)
function Coliseu.chegada(rng: Random): Vector3
	local t = rng:NextNumber(0, TAU)
	local r = rng:NextNumber(0, 0.18)
	return C + Vector3.new(A * r * math.cos(t), 3, B * r * math.sin(t))
end

return Coliseu
