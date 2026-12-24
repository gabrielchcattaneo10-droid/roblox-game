--!strict
-- Monta o mapa quando o servidor liga e constrói os aparelhos de treino. O prédio (o templo, o pátio, a câmara, a
-- esplanada) fica em Templo.luau, os móveis em Ambiente.luau e as estátuas, fontes e jardins em Decoracao.luau e as nuvens, a água e os brilhos em Atmosfera.luau; a
-- posição de cada aparelho, em Academia.construir.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Pesos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pesos"))
local FAMILIAS = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Estagios")).FAMILIAS
local Ambiente = require(script.Parent:WaitForChild("Ambiente"))
local Atmosfera = require(script.Parent:WaitForChild("Atmosfera"))
local Decoracao = require(script.Parent:WaitForChild("Decoracao"))
local Herois = require(script.Parent:WaitForChild("Herois"))
local Jardins = require(script.Parent:WaitForChild("Jardins"))

local Academia = {}

export type Estacao = {
	exercicio: string, -- chave em Musculos.EXERCICIOS
	prompt: ProximityPrompt,
	barra: BasePart, -- peça que sobe e desce quando o jogador treina
	apoio: BasePart?, -- exercícios com barra (src/server/Barra.luau): onde o jogador fica (banco, plataforma)
	rack: CFrame?, -- exercícios com barra: onde a barra fica apoiada no suporte
	sentado: boolean?, -- exercícios com barra feitos sentados (o apoio é o assento)
	inclinacao: number?, -- banco ajustável: graus do encosto (0 deitado, 90 sentado)
	kgFixo: number?, -- halteres trazidos do rack: o peso é o deles (sem - e +)
	olhar: Vector3?, -- sentado ou em pé: para onde ele olha (sem isso, para -Z)
	pe: Vector3?, -- máquinas em pé: onde ele fica
	deitado: boolean?, -- de bruços no apoio (mesa flexora)
	continuo: boolean?, -- esteira: conta sozinho enquanto ele corre (sem clique); o peso é a velocidade
	prova: ((player: Player) -> ())?, -- aparelho de competição: recebe os cliques do atleta (src/server/Barra.luau)
	kgProva: number?,
	estagio: number?, -- Complexo dos Heróis: a versão que está na estação (src/shared/Estagios.luau)
	costas: boolean?, -- deitado de costas no apoio (tatame), com a cabeça para "olhar"
}

local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Templo = require(script.Parent:WaitForChild("Templo"))
local CHAO, W, D = Pecas.CHAO, Pecas.W, Pecas.D
local CORES = Pecas.CORES
local parte, enfeite = Pecas.parte, Pecas.enfeite

-- Peça presa em "pai" (que a animação move) por um Weld com a distância fixa: assim a tela de cada jogador
-- sabe onde ela fica mesmo com a barra em outro lugar.
local function presa(pai: BasePart, props: { [string]: any }, offset: CFrame): Part
	props.Anchored = false
	props.CanCollide = false
	props.Massless = true
	props.CFrame = pai.CFrame * offset
	local p = parte(props, pai)
	local solda = Instance.new("Weld")
	solda.Part0 = pai
	solda.Part1 = p
	solda.C0 = offset
	solda.Parent = p
	return p
end

-- Barra (deitada no eixo X). As anilhas vêm depois, com o peso escolhido (Academia.mostrarPeso): "inicio" é
-- onde fica a primeira anilha (contando do meio da barra), "raioAnilha" o raio da anilha de 20 kg.
-- As mangas (onde as anilhas entram) e o anel de dentro ficam presos na barra (andam com ela).
local function barraComAnilhas(pai: Instance, centro: Vector3, comprimento: number, raioAnilha: number, inicio: number, pesoBarra: number): Part
	local barra = parte({
		Name = "Barra",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(comprimento, 0.25, 0.25),
		CFrame = CFrame.new(centro),
		Color = CORES.cromado,
		Material = Enum.Material.Metal,
	}, pai)
	barra:SetAttribute("PesoBarra", pesoBarra)
	barra:SetAttribute("RaioAnilha", raioAnilha)
	barra:SetAttribute("InicioAnilhas", inicio)
	local manga = comprimento / 2 - inicio + 0.12
	for _, lado in { -1, 1 } do
		presa(barra, { Name = "Manga", Shape = Enum.PartType.Cylinder, Size = Vector3.new(manga, 0.33, 0.33), Color = CORES.cromado, Material = Enum.Material.Metal, CastShadow = false }, CFrame.new(lado * (inicio - 0.12 + manga / 2), 0, 0))
		presa(barra, { Name = "Anel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 0.5, 0.5), Color = CORES.cromado, Material = Enum.Material.Metal, CastShadow = false }, CFrame.new(lado * (inicio - 0.06), 0, 0))
	end
	return barra
end

-- Anilhas da barra: a lista de um lado (as primeiras por dentro), igual dos dois lados, cada uma com a cor e o
-- tamanho do seu peso (Pesos.ANILHAS). Se não cabem na manga, ficam todas mais finas na mesma proporção.
local function anilhas(barra: BasePart, lista: { number })
	for _, filho in barra:GetChildren() do
		if filho.Name == "Anilha" then
			filho:Destroy()
		end
	end
	-- o supino de ouro tem as anilhas douradas; nos outros o miolo é cromado e a trava vem depois da última
	local dourada = barra:GetAttribute("Dourada") == true
	local raio = barra:GetAttribute("RaioAnilha") :: number
	local inicio = barra:GetAttribute("InicioAnilhas") :: number
	local manga = barra.Size.X / 2 - inicio - 0.16
	local soma = 0
	for _, kg in lista do
		local a = Pesos.anilha(kg)
		soma += if a then a.grossura else 0
	end
	local aperto = if soma > manga then manga / soma else 1
	for _, lado in { -1, 1 } do
		local x = inicio
		for _, kg in lista do
			local a = Pesos.anilha(kg)
			if not a then
				continue
			end
			local g = a.grossura * aperto
			-- barra do chão (Bumper): anilhas de borracha, todas do tamanho da de 20 kg (a barra fica sempre na
			-- mesma altura do chão, como na academia de verdade)
			local d = raio * 2 * (if barra:GetAttribute("Bumper") then math.max(a.raio, 1) else a.raio)
			local onde = CFrame.new(lado * (x + g / 2), 0, 0)
			presa(barra, { Name = "Anilha", Shape = Enum.PartType.Cylinder, Size = Vector3.new(g, d, d), Color = if dourada then CORES.dourado else a.cor,
				Material = if a.brilho or dourada then Enum.Material.Metal else Enum.Material.SmoothPlastic, Reflectance = if a.brilho or dourada then 0.3 else 0.05 }, onde)
			local miolo = math.max(d * 0.3, 0.42)
			presa(barra, { Name = "Anilha", Shape = Enum.PartType.Cylinder, Size = Vector3.new(g + 0.04, miolo, miolo), Color = CORES.cromado, Material = Enum.Material.Metal, CastShadow = false }, onde)
			x += g
		end
		if #lista > 0 then
			presa(barra, { Name = "Anilha", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.14, 0.48, 0.48), Color = if dourada then CORES.dourado else CORES.cromado, Material = Enum.Material.Metal, CastShadow = false }, CFrame.new(lado * (x + 0.07), 0, 0))
		end
	end
end

-- Cabeças do halter: crescem com o peso (a pegada estica para caber a mão entre elas)
local function cabecas(pegada: BasePart, kg: number)
	for _, filho in pegada:GetChildren() do
		if filho.Name == "Cabeca" then
			filho:Destroy()
		end
	end
	local d, g = 0.5 + 0.025 * kg, 0.15 + 0.009 * kg
	pegada.Size = Vector3.new(2 * (0.32 + g) + 0.1, 0.25, 0.25)
	for _, lado in { -1, 1 } do
		presa(pegada, { Name = "Cabeca", Shape = Enum.PartType.Cylinder, Size = Vector3.new(g, d, d), Color = Pesos.cor(kg), Material = Enum.Material.Metal }, CFrame.new(lado * (0.32 + g / 2), 0, 0))
		-- tampa de bronze na ponta e o anel do lado da mão
		presa(pegada, { Name = "Cabeca", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.04, d * 0.6, d * 0.6), Color = CORES.cromado, Material = Enum.Material.Metal, CastShadow = false }, CFrame.new(lado * (0.32 + g + 0.02), 0, 0))
		presa(pegada, { Name = "Cabeca", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.05, 0.36, 0.36), Color = CORES.cromado, Material = Enum.Material.Metal, CastShadow = false }, CFrame.new(lado * (0.32 - 0.025), 0, 0))
	end
end

local function criarPrompt(pai: Instance, posicao: Vector3, aparelho: string): ProximityPrompt
	local ancora = parte({
		Name = "PontoDeTreino",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(posicao),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, pai)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Treinar"
	prompt.ObjectText = aparelho
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = ancora
	return prompt
end

-- Máquina com pilha de pesos, montada como as de verdade (tudo preso em alguma coisa, o cabo passa por polias):
--   TORRE (igual em todas): base, duas colunas, cabeçote em cima, guias cromadas e a pilha de 15 placas (Placa1 é
--   a de cima) com o pino. O cabo sai da placa de cima ("CaboPilha"), sobe até a polia de trás, passa pela da
--   frente do cabeçote e de lá vai até a peça que anda ("CaboMovel"). Quando a pilha sobe, o cabo encurta.
--   CABO (puxada, tríceps): um braço em cima leva o cabo até a polia da frente; dela desce o cabo até a barra
--   (puxada) ou a corda (tríceps: duas pontas, "Corda", uma para cada mão).
--   ALAVANCA (desenvolvimento, abdominal, flexora, panturrilha): gira num eixo de verdade (atributo "Pivo" da
--   Barra, com mancais presos na estrutura); o cabo puxa um came (atributo "Ponta": onde o cabo prende, no espaço
--   da Barra). O eixo fica onde a articulação trabalha (flexora: no joelho; abdominal: na cintura).
-- A animação (barra.client) acha no modelo: "Barra" (o que anda; o que está preso nela anda junto), "CaboMovel",
-- "CaboPilha", "Corda", "Assento", "Pilha", "Pino" e, na Barra, PegaDireita/PegaEsquerda (onde as mãos seguram,
-- no espaço da Barra). As medidas são para o corpo de escala ~1,1 (ombro sentado a 3,7 do chão).
local function construirMaquina(mapa: Model, nome: string, exercicio: string, titulo: string, cx: number, cz: number): Estacao
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = mapa
	-- meio da torre (na flexora mais para trás: a cabeça de quem deita fica para o lado dela)
	local zt = cz - (if exercicio == "MesaFlexora" then 2.2 else 1.5)
	local escuro = Color3.fromRGB(24, 22, 21)
	local cilindro = Enum.PartType.Cylinder
	local function P(x: number, y: number, z: number): Vector3
		return Vector3.new(cx + x, CHAO + y, cz + z)
	end
	local function ferro(n: string, tamanho: Vector3, cf: CFrame): Part
		return parte({ Name = n, Size = tamanho, CFrame = cf, Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	local function detalhe(n: string, tamanho: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?, forma: Enum.PartType?): Part
		local p = enfeite({ Name = n, Size = tamanho, CFrame = cf, Color = cor, Material = material or Enum.Material.Metal }, m)
		if forma then
			p.Shape = forma
		end
		return p
	end
	-- tubo de ferro de um ponto a outro (parado)
	local function tubo(n: string, de: Vector3, ate: Vector3, grossura: number): Part
		return ferro(n, Vector3.new(grossura, grossura, (ate - de).Magnitude), CFrame.lookAt((de + ate) / 2, ate))
	end
	-- estofado com o debrum embaixo (a grossura é o Y do cf)
	local function almofada(n: string, tamanho: Vector3, cf: CFrame): Part
		local p = parte({ Name = n, Size = tamanho, CFrame = cf, Color = CORES.estofado, Material = Enum.Material.Fabric }, m)
		detalhe("Debrum", Vector3.new(tamanho.X + 0.05, 0.08, tamanho.Z + 0.05), cf * CFrame.new(0, -tamanho.Y / 2 + 0.08, 0), CORES.costura, Enum.Material.Fabric)
		return p
	end
	local function cabo(de: Vector3, ate: Vector3, n: string?): Part
		local c = detalhe(n or "Cabo", Vector3.new(0.07, 0.07, (ate - de).Magnitude), CFrame.lookAt((de + ate) / 2, ate), escuro)
		return c
	end
	-- polia com o eixo em X (o cabo passa por ela indo para a frente / para trás) e o suporte que a segura
	local function polia(pos: Vector3, suporte: Vector3?)
		detalhe("Polia", Vector3.new(0.2, 0.8, 0.8), CFrame.new(pos), CORES.cromado, nil, cilindro)
		detalhe("EixoPolia", Vector3.new(0.5, 0.12, 0.12), CFrame.new(pos), escuro, nil, cilindro)
		if suporte then
			for _, s in { -1, 1 } do
				tubo("SuportePolia", pos + Vector3.new(s * 0.2, 0, 0), suporte + Vector3.new(s * 0.2, 0, 0), 0.08)
			end
		end
	end
	-- mancal (onde o eixo da alavanca gira), com o eixo em X
	local function mancal(pos: Vector3)
		detalhe("Mancal", Vector3.new(0.35, 0.55, 0.55), CFrame.new(pos), CORES.cromado, nil, cilindro)
		detalhe("Parafuso", Vector3.new(0.4, 0.18, 0.18), CFrame.new(pos), escuro, nil, cilindro)
	end
	-- o que anda com quem treina: não colide e as peças presas nela vão junto
	local function movel(n: string, tamanho: Vector3, cf: CFrame, cor: Color3, material: Enum.Material, forma: Enum.PartType?): Part
		local p = parte({ Name = n, Size = tamanho, CFrame = cf, Color = cor, Material = material, CanCollide = false }, m)
		if forma then
			p.Shape = forma
		end
		return p
	end
	-- peça presa na Barra, dada no mundo (na posição de descanso)
	local function noMovel(pai: BasePart, props: { [string]: any }, cf: CFrame): Part
		return presa(pai, props, pai.CFrame:ToObjectSpace(cf))
	end
	local function tuboMovel(pai: BasePart, n: string, de: Vector3, ate: Vector3, grossura: number): Part
		return noMovel(pai, { Name = n, Size = Vector3.new(grossura, grossura, (ate - de).Magnitude), Color = CORES.metal, Material = Enum.Material.Metal }, CFrame.lookAt((de + ate) / 2, ate))
	end
	local function pegador(pai: BasePart, centro: Vector3, comprimento: number, eixo: CFrame?)
		noMovel(pai, { Name = "Manopla", Shape = cilindro, Size = Vector3.new(comprimento, 0.27, 0.27), Color = escuro, Material = Enum.Material.Fabric, CastShadow = false }, CFrame.new(centro) * (eixo or CFrame.identity))
	end
	local function caboMovel(polia: Vector3, barra: BasePart, ponta: Vector3?)
		local ate = if ponta then barra.CFrame:PointToWorldSpace(ponta) else barra.Position
		local c = cabo(polia, ate, "CaboMovel")
		c:SetAttribute("Polia", polia)
		if ponta then
			c:SetAttribute("Ponta", ponta)
		end
	end
	local function pegas(barra: BasePart, direita: Vector3, esquerda: Vector3)
		barra:SetAttribute("PegaDireita", barra.CFrame:PointToObjectSpace(direita))
		barra:SetAttribute("PegaEsquerda", barra.CFrame:PointToObjectSpace(esquerda))
	end
	local function assento(z: number): Part
		-- topo 1,25 acima da base (como no Scott): a canela alcança o chão e a coxa fica deitada no assento
		ferro("PeAssento", Vector3.new(0.5, 0.9, 0.5), CFrame.new(P(0, 0.75, z)))
		return almofada("Assento", Vector3.new(2.2, 0.5, 2), CFrame.new(P(0, 1.3, z)))
	end
	-- encosto em pé encostado nas costas (o tronco tem 0,46 de meia grossura: costas em z + 0,74 do meio do assento)
	local function encosto(z: number, baixo: number, alto: number)
		local altura = alto - baixo
		almofada("Encosto", Vector3.new(2.2, 0.4, altura), CFrame.new(P(0, (baixo + alto) / 2, z)) * CFrame.Angles(math.rad(90), 0, 0))
		ferro("PeEncosto", Vector3.new(0.4, alto - 0.3, 0.4), CFrame.new(P(0, 0.3 + (alto - 0.3) / 2, z - 0.4)))
	end

	-- TORRE ------------------------------------------------------------------------------------------------
	local yTopo = 8.3
	ferro("Base", Vector3.new(5.4, 0.3, 5), CFrame.new(P(0, 0.15, 0)))
	for _, dx in { -1.35, 1.35 } do
		ferro("Coluna", Vector3.new(0.5, 8, 0.6), CFrame.new(cx + dx, CHAO + 4.3, zt))
		detalhe("Capa", Vector3.new(0.06, 6.6, 1.1), CFrame.new(cx + dx * 0.6, CHAO + 3.6, zt), CORES.metal)
		detalhe("FrisoCapa", Vector3.new(0.1, 0.15, 1.16), CFrame.new(cx + dx * 0.6, CHAO + 6.85, zt), CORES.ouro)
	end
	-- cabeçote: em cima das colunas, com as duas polias por baixo (a de trás em cima da pilha, a da frente na ponta)
	ferro("Cabecote", Vector3.new(3.2, 0.6, 1.9), CFrame.new(cx, CHAO + yTopo, zt + 0.35))
	local placa = detalhe("Placa", Vector3.new(3, 0.46, 0.06), CFrame.new(cx, CHAO + yTopo, zt + 1.33), CORES.ouro)
	Pecas.texto(placa, Enum.NormalId.Back, titulo, Color3.fromRGB(60, 35, 20))
	for _, dx in { -0.6, 0.6 } do
		detalhe("Guia", Vector3.new(0.15, 7.6, 0.15), CFrame.new(cx + dx, CHAO + 4.2, zt), CORES.cromado)
	end
	local pilha = Instance.new("Folder")
	pilha.Name = "Pilha"
	pilha.Parent = m
	for k = 1, 15 do
		parte({ Name = "Placa" .. k, Size = Vector3.new(1.8, 0.26, 0.9), CFrame = CFrame.new(cx, CHAO + 0.43 + (15 - k) * 0.28, zt), Color = CORES.anilha, Material = Enum.Material.Metal }, pilha)
	end
	parte({ Name = "Pino", Shape = cilindro, Size = Vector3.new(0.7, 0.14, 0.14), CFrame = CFrame.new(cx, CHAO, zt), Color = CORES.ouro, Material = Enum.Material.Metal, CanCollide = false }, m)
	local yPolia = CHAO + yTopo - 0.75
	local poliaTras = Vector3.new(cx, yPolia, zt)
	local poliaFrente = Vector3.new(cx, yPolia, zt + 1)
	polia(poliaTras, poliaTras + Vector3.new(0, 0.5, 0))
	polia(poliaFrente, poliaFrente + Vector3.new(0, 0.5, 0))
	local topoPilha = CHAO + 0.43 + 14 * 0.28 + 0.13
	local cp = cabo(Vector3.new(cx, yPolia, zt - 0.4), Vector3.new(cx, topoPilha, zt - 0.4), "CaboPilha") -- desce por trás da polia
	cp:SetAttribute("Polia", Vector3.new(cx, yPolia, zt - 0.4))
	cabo(Vector3.new(cx, yPolia + 0.4, zt), Vector3.new(cx, yPolia + 0.4, zt + 1)) -- por cima das duas polias

	local estacao: Estacao
	if exercicio == "Puxada" or exercicio == "TricepsPolia" then
		-- CABO: braço em cima até a polia da frente
		local puxada = exercicio == "Puxada"
		local zf = if puxada then 0.85 else 1.3 -- puxada: na frente do rosto de quem senta (o rosto fica em z + 1)
		ferro("Braco", Vector3.new(0.45, 0.45, zf - (zt - cz) - 0.9), CFrame.new(P(0, yTopo, (zt - cz + 1.25 + zf) / 2)))
		local poliaPonta = P(0, yTopo - 0.75, zf)
		polia(poliaPonta, P(0, yTopo, zf))
		cabo(Vector3.new(cx, yPolia + 0.4, zt + 1), poliaPonta + Vector3.new(0, 0.4, 0))
		local saida = poliaPonta + Vector3.new(0, 0, 0.4 * (if puxada then -1 else 1)) -- o cabo desce pela frente da polia
		if puxada then
			-- barra larga com as pontas dobradas para baixo, pendurada onde alcança sentado (ombro 3,7 + braço)
			local y = 5.8
			local barra = movel("Barra", Vector3.new(4.6, 0.18, 0.18), CFrame.new(P(0, y, zf)), CORES.cromado, Enum.Material.Metal, cilindro)
			for _, s in { -1, 1 } do
				local ponta = P(s * 2.3, y, zf)
				tuboMovel(barra, "PontaBarra", ponta, ponta + Vector3.new(s * 0.35, -0.45, 0), 0.18)
				pegador(barra, P(s * 1.95, y, zf), 0.65)
			end
			barra.CFrame = CFrame.new(P(0, y, zf))
			caboMovel(Vector3.new(cx, saida.Y, cz + zf), barra)
			-- banco e rolo dos joelhos (o rolo vem da travessa entre as colunas, por cima dos joelhos)
			local banco = assento(1.6)
			ferro("Trilho", Vector3.new(0.6, 0.3, 3.2), CFrame.new(P(0, 0.45, 0.6)))
			ferro("TravessaJoelho", Vector3.new(2.7, 0.3, 0.3), CFrame.new(P(0, 2.35, zt - cz + 0.45)))
			tubo("BracoJoelho", P(0, 2.35, zt - cz + 0.45), P(0, 2.35, 0.55), 0.28)
			detalhe("RoloJoelho", Vector3.new(2.4, 0.5, 0.5), CFrame.new(P(0, 2.35, 0.55)), CORES.estofado, Enum.Material.Fabric, cilindro)
			estacao = { exercicio = exercicio, prompt = nil :: any, barra = barra, apoio = banco, rack = barra.CFrame, sentado = true }
		else
			-- corda: o cabo prende numa presilha e a corda se divide em duas pontas (uma para cada mão; elas
			-- seguem as mãos, então os antebraços descem por fora do corpo)
			local y = 5.2
			local presilha = movel("Barra", Vector3.new(0.3, 0.3, 0.3), CFrame.new(P(0, y, zf)), CORES.cromado, Enum.Material.Metal)
			for _, s in { -1, 1 } do
				local fim = P(s * 0.35, y - 0.9, zf)
				local corda = detalhe("Corda", Vector3.new(0.14, 0.14, (fim - presilha.Position).Magnitude), CFrame.lookAt((fim + presilha.Position) / 2, fim), Color3.fromRGB(196, 178, 140), Enum.Material.Fabric)
				corda:SetAttribute("Lado", if s == 1 then "Right" else "Left") -- quem treina olha para -Z: a direita dele é +X
			end
			caboMovel(Vector3.new(cx, saida.Y, cz + zf), presilha)
			detalhe("Tapete", Vector3.new(2.6, 0.04, 2.2), CFrame.new(P(0, 0.32, 1.6)), CORES.borracha, Enum.Material.Rubber)
			estacao = { exercicio = exercicio, prompt = nil :: any, barra = presilha, apoio = m:FindFirstChild("Base") :: BasePart, rack = presilha.CFrame, pe = P(0, 0, 2.1) }
		end
	elseif exercicio == "Desenvolvimento" then
		-- sentado de costas para a torre. O eixo fica na frente das colunas, na altura do meio do caminho das mãos,
		-- e as alavancas vêm dele por fora dos ombros até os pegadores: o arco leva as mãos da altura do queixo (4,6)
		-- até em cima da cabeça (5,8), quase reto (como na máquina de verdade). O pegador é comprido: cada um segura na
		-- largura dos próprios ombros
		local banco = assento(1.2)
		encosto(0.54, 1.95, 5.15)
		ferro("Trilho", Vector3.new(0.6, 0.3, 4.6), CFrame.new(P(0, 0.45, 1.6)))
		ferro("ApoioPes", Vector3.new(2.6, 0.3, 1.6), CFrame.new(P(0, 0.15, 3.2)))
		local pivo = P(0, 5.2, zt - cz + 0.5)
		for _, s in { -1, 1 } do
			mancal(Vector3.new(cx + s * 1.35, pivo.Y, pivo.Z))
		end
		local eixo = movel("Barra", Vector3.new(4.9, 0.3, 0.3), CFrame.new(pivo), CORES.cromado, Enum.Material.Metal, cilindro)
		eixo:SetAttribute("Pivo", pivo)
		for _, s in { -1, 1 } do
			local fim = P(s * 2.3, 4.6, 1.4)
			tuboMovel(eixo, "Alavanca", Vector3.new(cx + s * 2.3, pivo.Y, pivo.Z), fim, 0.32)
			pegador(eixo, P(s * 1.6, 4.6, 1.4), 1.3)
		end
		-- came para baixo: subindo as alavancas, a ponta vai para a frente e puxa o cabo
		noMovel(eixo, { Name = "Came", Size = Vector3.new(0.3, 0.9, 0.3), Color = CORES.metal, Material = Enum.Material.Metal }, CFrame.new(pivo - Vector3.new(0, 0.45, 0)))
		caboMovel(poliaFrente + Vector3.new(0, -0.4, 0), eixo, Vector3.new(0, -0.9, 0))
		-- quem senta olha para +Z: a direita dele é -X
		pegas(eixo, P(-1.6, 4.6, 1.4), P(1.6, 4.6, 1.4))
		estacao = { exercicio = exercicio, prompt = nil :: any, barra = eixo, apoio = banco, rack = eixo.CFrame, sentado = true, olhar = Vector3.zAxis }
	elseif exercicio == "Abdominal" then
		-- sentado de costas para a torre. A alavanca gira em volta da cintura (eixo nos mancais dos dois lados do
		-- quadril): dos mancais sobe até uma travessa atrás das costas; dela dois braços passam por cima dos ombros
		-- (do lado do pescoço) e descem na frente até as almofadas do peito; os pegadores sobem dali para os lados
		-- da cabeça (por dentro dos antebraços, que ficam livres). O cabo vem da torre até a travessa de trás.
		local banco = assento(1.2)
		encosto(0.54, 1.95, 3.65)
		ferro("Trilho", Vector3.new(0.6, 0.3, 4.6), CFrame.new(P(0, 0.45, 1.6)))
		ferro("ApoioPes", Vector3.new(2.6, 0.3, 1.6), CFrame.new(P(0, 0.15, 3.2)))
		detalhe("RoloPes", Vector3.new(2.2, 0.5, 0.5), CFrame.new(P(0, 1.1, 3.1)), CORES.estofado, Enum.Material.Fabric, cilindro)
		ferro("PeRolo", Vector3.new(0.3, 0.8, 0.3), CFrame.new(P(0, 0.7, 3.1)))
		local pivo = P(0, 2.24, 1.2) -- a cintura de quem senta
		for _, s in { -1, 1 } do
			ferro("PostePivo", Vector3.new(0.35, 1.94, 0.45), CFrame.new(P(s * 2.35, 1.27, 1.2)))
			mancal(P(s * 2.35, 2.24, 1.2))
		end
		local travessa = movel("Barra", Vector3.new(4.5, 0.26, 0.26), CFrame.new(P(0, 3.95, 0.3)), CORES.metal, Enum.Material.Metal, cilindro)
		travessa:SetAttribute("Pivo", pivo)
		for _, s in { -1, 1 } do
			local x = s * 0.97 -- entre o pescoço e o ombro (o trapézio fica a uns 4,2 de altura ali)
			tuboMovel(travessa, "Alavanca", P(s * 2.35, 2.24, 1.2), P(s * 2.2, 3.95, 0.3), 0.26)
			tuboMovel(travessa, "Alavanca", P(x, 3.95, 0.3), P(x, 4.45, 0.75), 0.22)
			tuboMovel(travessa, "Alavanca", P(x, 4.45, 0.75), P(x, 4.45, 2.0), 0.22)
			tuboMovel(travessa, "Alavanca", P(x, 4.45, 2.0), P(x, 3.6, 2.05), 0.22)
			noMovel(travessa, { Name = "Almofada", Size = Vector3.new(0.85, 0.7, 0.25), Color = CORES.estofado, Material = Enum.Material.Fabric }, CFrame.new(P(s * 0.6, 3.55, 1.9)))
			-- pegador: sobe e abre do canto da frente até o lado do rosto
			local de, ate = P(x, 4.45, 2.0), P(s * 1.45, 5.15, 2.05)
			tuboMovel(travessa, "Haste", de, ate, 0.18)
			local meio = de:Lerp(ate, 0.55)
			pegador(travessa, meio, 0.6, CFrame.lookAt(Vector3.zero, ate - de) * CFrame.Angles(0, math.pi / 2, 0))
		end
		caboMovel(poliaFrente + Vector3.new(0, -0.4, 0), travessa)
		pegas(travessa, P(-0.97, 4.45, 2.0):Lerp(P(-1.45, 5.15, 2.05), 0.55), P(0.97, 4.45, 2.0):Lerp(P(1.45, 5.15, 2.05), 0.55))
		estacao = { exercicio = exercicio, prompt = nil :: any, barra = travessa, apoio = banco, rack = travessa.CFrame, sentado = true, olhar = Vector3.zAxis }
	elseif exercicio == "MesaFlexora" then
		-- de bruços, cabeça para a torre. O eixo da alavanca fica alinhado com o joelho (mancais dos lados, em
		-- chapas que sobem do pé da máquina) e o rolo fica atrás do tornozelo. O came no eixo puxa o cabo, que
		-- passa por baixo da maca até a polia de baixo da torre e sobe pela frente dela.
		local maca = almofada("Maca", Vector3.new(2, 0.5, 4.8), CFrame.new(P(0, 2.2, 1.6)))
		ferro("Trilho", Vector3.new(0.6, 0.25, 6.4), CFrame.new(P(0, 0.125, 1.9)))
		ferro("PeTrilho", Vector3.new(3.4, 0.25, 0.6), CFrame.new(P(0, 0.125, 4.2)))
		for _, z in { -0.4, 3.4 } do
			ferro("PeMaca", Vector3.new(0.4, 1.7, 0.4), CFrame.new(P(0, 1.1, z)))
		end
		for _, s in { 1, -1 } do
			ferro("SuportePegador", Vector3.new(0.25, 1.9, 0.25), CFrame.new(P(s * 1.25, 1.25, -0.5)))
			detalhe(if s == 1 then "ManoplaDireita" else "ManoplaEsquerda", Vector3.new(0.7, 0.26, 0.26), CFrame.new(P(s * 1.25, 2.2, -0.5)), escuro, Enum.Material.Fabric, cilindro)
		end
		local pivo = P(0, 2.94, 4.18)
		for _, s in { -1, 1 } do
			ferro("ChapaPivo", Vector3.new(0.2, 2.9, 0.6), CFrame.new(P(s * 1.45, 1.6, 4.18)))
			mancal(P(s * 1.6, 2.94, 4.18))
		end
		local rolo = movel("Barra", Vector3.new(3.3, 0.55, 0.55), CFrame.new(P(0, 3.8, 5.1)), CORES.estofado, Enum.Material.Fabric, cilindro)
		rolo:SetAttribute("Pivo", pivo)
		for _, s in { -1, 1 } do
			tuboMovel(rolo, "Alavanca", P(s * 1.75, 2.94, 4.18), P(s * 1.75, 3.8, 5.1), 0.25)
		end
		local came = P(1.75, 2.94 - 0.7, 4.18)
		tuboMovel(rolo, "Came", P(1.75, 2.94, 4.18), came, 0.25)
		local poliaMaca = P(1.75, 0.65, 3)
		polia(poliaMaca, P(1.75, 0.25, 3))
		-- sobe pelo lado da torre (por fora da maca) até o cabeçote e entra na polia da frente
		local poliaTorre = Vector3.new(cx + 1.15, CHAO + 0.65, zt + 1)
		polia(poliaTorre, Vector3.new(cx + 1.15, CHAO + 0.25, zt + 1))
		local poliaLado = Vector3.new(cx + 1.15, yPolia, zt + 1)
		polia(poliaLado, poliaLado + Vector3.new(0, 0.5, 0))
		cabo(poliaMaca + Vector3.new(0, -0.4, 0), poliaTorre + Vector3.new(0, -0.4, 0))
		cabo(poliaTorre + Vector3.new(0, 0, 0.4), poliaLado + Vector3.new(0, 0, 0.4))
		cabo(poliaLado + Vector3.new(0, 0.4, 0), poliaFrente + Vector3.new(0, 0.4, 0))
		caboMovel(poliaMaca + Vector3.new(0, 0, 0.4), rolo, rolo.CFrame:PointToObjectSpace(came))
		estacao = { exercicio = exercicio, prompt = nil :: any, barra = rolo, apoio = maca, rack = rolo.CFrame, deitado = true }
	elseif exercicio == "RemadaMaquina" then
		-- REMADA COM APOIO NO PEITO (como a da foto de referência): sentado, o peito encostado na almofada, os pés
		-- no apoio. Os dois braços da alavanca SAEM DE BAIXO: giram num eixo baixo na frente (perto do chão) e
		-- sobem dos lados da almofada até os pegadores em pé (pegada neutra), na altura do peito. Puxando, os
		-- pegadores vêm para trás num arco e o came do eixo puxa o cabo, que passa numa polia baixa na torre e
		-- sobe até a polia de cima, levantando as placas.
		local banco = assento(2.5)
		ferro("Trilho", Vector3.new(0.6, 0.3, 3.4), CFrame.new(P(0, 0.45, 1.5)))
		-- almofada do peito em pé, presa numa haste no meio que vem da torre (os braços passam dos lados dela)
		almofada("Almofada", Vector3.new(1.9, 0.35, 1.7), CFrame.new(P(0, 3.35, 1.45)) * CFrame.Angles(math.rad(90), 0, 0))
		tubo("HasteAlmofada", P(0, 3.35, -0.8), P(0, 3.35, 1.27), 0.3)
		ferro("PosteAlmofada", Vector3.new(0.3, 3.2, 0.3), CFrame.new(P(0, 1.9, -0.8)))
		ferro("ApoioPes", Vector3.new(2.4, 0.2, 1.0), CFrame.new(P(0, 0.5, 0.9)) * CFrame.Angles(math.rad(-20), 0, 0))
		-- eixo baixo, em dois mancais em pé presos na base
		local pivo = P(0, 0.95, -0.15)
		for _, s in { -1, 1 } do
			ferro("ChapaEixo", Vector3.new(0.2, 0.9, 0.6), CFrame.new(Vector3.new(cx + s * 1.7, pivo.Y - 0.25, pivo.Z)))
			mancal(Vector3.new(cx + s * 1.7, pivo.Y, pivo.Z))
		end
		local eixo = movel("Barra", Vector3.new(3.2, 0.3, 0.3), CFrame.new(pivo), CORES.cromado, Enum.Material.Metal, cilindro)
		eixo:SetAttribute("Pivo", pivo)
		local yPega = 3.05 -- na altura da barriga de quem senta (pegada de baixo)
		for _, s in { -1, 1 } do
			local x = s * 1.4
			-- sobe do eixo, por fora da almofada, até embaixo do pegador; dali entra um pouco e o pegador fica em pé
			tuboMovel(eixo, "Alavanca", Vector3.new(cx + x, pivo.Y, pivo.Z), P(x, yPega - 0.45, 0.7), 0.28)
			tuboMovel(eixo, "Alavanca", P(x, yPega - 0.45, 0.7), P(s * 1.05, yPega - 0.45, 0.7), 0.22)
			pegador(eixo, P(s * 1.05, yPega, 0.7), 0.8, CFrame.Angles(0, 0, math.pi / 2))
		end
		-- came para cima (de lado, fora da haste): puxando, a ponta vai para trás, longe da polia baixa
		local xCame = 0.6
		noMovel(eixo, { Name = "Came", Size = Vector3.new(0.3, 0.7, 0.3), Color = CORES.metal, Material = Enum.Material.Metal }, CFrame.new(P(xCame, 0.95 + 0.35, -0.15)))
		local poliaBaixa = P(xCame, 1.65, -1.0)
		polia(poliaBaixa, poliaBaixa - Vector3.new(0, 0, 0.45))
		cabo(poliaFrente + Vector3.new(0, 0, 0.4), poliaBaixa + Vector3.new(0, 0, 0.4)) -- desce da polia de cima
		caboMovel(poliaBaixa, eixo, Vector3.new(xCame, 0.7, 0))
		-- quem senta olha para -Z: a direita dele é +X
		pegas(eixo, P(1.05, yPega, 0.7), P(-1.05, yPega, 0.7))
		estacao = { exercicio = exercicio, prompt = nil :: any, barra = eixo, apoio = banco, rack = eixo.CFrame, sentado = true }
	else -- Panturrilha
		-- em pé no degrau. O eixo fica num suporte na frente do cabeçote e a alavanca vem dele até a trave, que passa
		-- acima da cabeça; dela descem duas hastes com as ombreiras em cima do trapézio e os pegadores por fora.
		local degrau = ferro("Degrau", Vector3.new(2.6, 0.5, 1.2), CFrame.new(P(0, 0.55, 1.2)))
		detalhe("Borracha", Vector3.new(2.6, 0.04, 1.2), CFrame.new(P(0, 0.82, 1.2)), CORES.borracha, Enum.Material.Rubber)
		local pivo = P(0, 8.2, zt - cz + 1.45)
		for _, s in { -1, 1 } do
			ferro("SuporteEixo", Vector3.new(0.2, 0.6, 0.5), CFrame.new(cx + s * 0.6, CHAO + 8.2, zt + 1.4))
			mancal(Vector3.new(cx + s * 0.6, pivo.Y, pivo.Z))
		end
		local eixo = movel("Barra", Vector3.new(1.5, 0.28, 0.28), CFrame.new(pivo), CORES.cromado, Enum.Material.Metal, cilindro)
		eixo:SetAttribute("Pivo", pivo)
		local trave = P(0, 8.13, 1.2)
		tuboMovel(eixo, "Braco", pivo, trave, 0.4)
		noMovel(eixo, { Name = "Trave", Shape = cilindro, Size = Vector3.new(2.6, 0.3, 0.3), Color = CORES.metal, Material = Enum.Material.Metal }, CFrame.new(trave))
		for _, s in { -1, 1 } do
			tuboMovel(eixo, "Haste", trave + Vector3.new(s * 0.95, 0, 0), trave + Vector3.new(s * 0.95, -1.75, 0), 0.18)
			noMovel(eixo, { Name = "Ombreira", Size = Vector3.new(0.6, 0.45, 1.1), Color = CORES.estofado, Material = Enum.Material.Fabric }, CFrame.new(trave + Vector3.new(s * 0.95, -1.95, 0)))
			pegador(eixo, trave + Vector3.new(s * 1.3, -1.55, 0), 0.6)
		end
		noMovel(eixo, { Name = "Came", Size = Vector3.new(0.3, 0.7, 0.3), Color = CORES.metal, Material = Enum.Material.Metal }, CFrame.new(pivo - Vector3.new(0, 0.35, 0)))
		caboMovel(poliaFrente + Vector3.new(0, -0.4, 0), eixo, Vector3.new(0, -0.7, 0))
		-- olha para -Z: a direita dele é +X
		pegas(eixo, trave + Vector3.new(1.3, -1.55, 0), trave + Vector3.new(-1.3, -1.55, 0))
		estacao = { exercicio = exercicio, prompt = nil :: any, barra = eixo, apoio = degrau, rack = eixo.CFrame, pe = P(0, 0, 1.2) }
	end
	estacao.prompt = criarPrompt(m, P(0, 3, 1.5), titulo)
	return estacao
end

-- Supino (banco reto com o suporte da barra). "piso" é a altura do chão embaixo dele (o de ouro fica num
-- pedestal). O dourado é de metal dourado que brilha (anilhas também: atributo Dourada) com brilhinhos na barra.
local function construirSupino(mapa: Model, nome: string, cx: number, cz: number, piso: number?, dourado: boolean?): Estacao
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = mapa
	local y = piso or CHAO
	local corFerro = if dourado then CORES.dourado else CORES.metal
	local corBrilho = if dourado then CORES.dourado else CORES.cromado
	local reflexo = if dourado then 0.3 else 0
	local function ferro(n: string, tamanho: Vector3, cf: CFrame, brilho: boolean?): Part
		return parte({ Name = n, Size = tamanho, CFrame = cf, Color = if brilho then corBrilho else corFerro, Material = Enum.Material.Metal, Reflectance = reflexo }, m)
	end
	local banco = parte({ Name = "Banco", Size = Vector3.new(2, 0.6, 6), CFrame = CFrame.new(cx, y + 1.6, cz), Color = if dourado then Color3.fromRGB(28, 22, 20) else CORES.estofado, Material = Enum.Material.Fabric }, m)
	enfeite({ Name = "Debrum", Size = Vector3.new(2.05, 0.08, 6.05), CFrame = CFrame.new(cx, y + 1.36, cz), Color = if dourado then CORES.dourado else CORES.costura, Material = Enum.Material.Fabric }, m)
	ferro("Trilho", Vector3.new(0.5, 0.3, 5.4), CFrame.new(cx, y + 1.15, cz))
	for _, dz in { -2.4, 2.4 } do
		ferro("PeBanco", Vector3.new(0.4, 1, 0.4), CFrame.new(cx, y + 0.6, cz + dz))
		ferro("PeBanco", Vector3.new(2, 0.25, 0.5), CFrame.new(cx, y + 0.125, cz + dz))
		for _, dx in { -0.9, 0.9 } do
			enfeite({ Name = "Ponteira", Size = Vector3.new(0.26, 0.27, 0.56), CFrame = CFrame.new(cx + dx, y + 0.135, cz + dz), Color = Color3.fromRGB(24, 22, 21) }, m)
		end
	end
	-- suporte: dois montantes com pé, travessa de trás, ganchos, travas de segurança e pinos com anilhas guardadas
	for _, dx in { -2.6, 2.6 } do
		ferro("Suporte", Vector3.new(0.4, 5, 0.4), CFrame.new(cx + dx, y + 2.5, cz - 2.6))
		ferro("PeSuporte", Vector3.new(0.6, 0.25, 3), CFrame.new(cx + dx, y + 0.125, cz - 2.6))
		ferro("Seguranca", Vector3.new(0.3, 0.3, 1.6), CFrame.new(cx + dx, y + 2.9, cz - 1.7), true)
		local lado = math.sign(dx)
		ferro("PinoAnilhas", Vector3.new(1.1, 0.3, 0.3), CFrame.new(cx + dx + lado * 0.75, y + 1.4, cz - 3.4), true).Shape = Enum.PartType.Cylinder
		for j = 0, 1 do
			local d = if j == 0 then 2.4 else 1.9
			enfeite({ Name = "AnilhaGuardada", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.25, d, d), CFrame = CFrame.new(cx + dx + lado * (0.45 + j * 0.27), y + 1.4, cz - 3.4), Color = if dourado then CORES.dourado else CORES.anilha, Material = Enum.Material.Metal, Reflectance = reflexo }, m)
		end
	end
	ferro("Travessa", Vector3.new(5.6, 0.3, 0.3), CFrame.new(cx, y + 0.35, cz - 3.95))
	local barra = barraComAnilhas(m, Vector3.new(cx, y + 4.3, cz - 2.6), 9, 1.3, 2.9, 20)
	barra.CanCollide = false -- quem está deitado segura a barra; ela não empurra ninguém
	-- ganchos onde a barra fica apoiada
	for _, dx in { -2.6, 2.6 } do
		ferro("Gancho", Vector3.new(0.4, 0.5, 0.5), CFrame.new(cx + dx, y + 3.95, cz - 2.35), true)
	end
	if dourado then
		barra:SetAttribute("Dourada", true)
		barra.Color = CORES.dourado
		barra.Reflectance = 0.35
		for _, p in barra:GetChildren() do
			if p:IsA("BasePart") then
				p.Color = CORES.dourado
				p.Reflectance = 0.35
			end
		end
		local brilho = Instance.new("ParticleEmitter")
		brilho.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		brilho.Rate = 6
		brilho.Lifetime = NumberRange.new(0.6, 1.2)
		brilho.Speed = NumberRange.new(0.2, 0.5)
		brilho.SpreadAngle = Vector2.new(180, 180)
		brilho.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.35), NumberSequenceKeypoint.new(1, 0) })
		brilho.Color = ColorSequence.new(Color3.fromRGB(255, 235, 160))
		brilho.LightEmission = 1
		brilho.Parent = barra
		local luz = Instance.new("PointLight")
		luz.Color = Color3.fromRGB(255, 200, 100)
		luz.Range = 9
		luz.Brightness = 1.2
		luz.Shadows = false
		luz.Parent = barra
	end
	local prompt = criarPrompt(m, Vector3.new(cx, y + 3, cz + 1), if dourado then "Supino de ouro" else "Supino")
	return { exercicio = "Supino", prompt = prompt, barra = barra, apoio = banco, rack = barra.CFrame }
end

-- Halter: pegada com uma cabeça de ferro em cada ponta (presas na pegada: a animação só move a pegada)
local function halter(pai: Instance, nome: string, cf: CFrame, kg: number): Part
	local pegada = parte({ Name = nome, Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 0.25, 0.25), CFrame = cf, Color = CORES.cromado, Material = Enum.Material.Metal, CanCollide = false }, pai)
	cabecas(pegada, kg)
	return pegada
end

local luminaria = Pecas.luminaria

-- Os aparelhos do fundo ficam todos virados para o fundo (-Z). A animação (src/client/barra.client.luau) acha
-- no modelo do aparelho a "Barra", o "Assento", a "Almofada" e a "Pilha".

-- Rack de halteres: 20 pares de 2 a 40 kg numa prateleira comprida, na altura da cintura (do leve para o
-- pesado). "base" é o rack no espaço dele: X ao longo da prateleira, +Z para a frente (onde a pessoa fica).
-- Cada par é um Model "Par<kg>" (atributos Kg e Frente) com o halter "Direito" e o "Esquerdo", deitados
-- apontando para quem pega; o atributo "Lugar" de cada halter é onde ele volta. Pegar e guardar:
-- src/server/Halteres.luau.
local function construirRackHalteres(mapa: Model, base: CFrame)
	local m = Instance.new("Model")
	m.Name = "RackHalteres"
	m.Parent = mapa
	local pares = Instance.new("Folder")
	pares.Name = "Pares"
	pares.Parent = m
	local topo = CHAO + 2.6
	-- largura de cada par: dois halteres (a cabeça cresce com o peso, igual a cabecas()) e um espaço
	local larguras, total = {}, 0
	for kg = 2, 40, 2 do
		larguras[kg] = 2 * (0.5 + 0.025 * kg) + 0.5
		total += larguras[kg]
	end
	local comprimento = total + 1
	parte({ Name = "Prateleira", Size = Vector3.new(comprimento, 0.3, 1.8), CFrame = base * CFrame.new(0, topo - 0.15, 0), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	parte({ Name = "Rodape", Size = Vector3.new(comprimento, 0.25, 0.3), CFrame = base * CFrame.new(0, CHAO + 0.4, -0.6), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	for k = 0, 6 do
		local x = -comprimento / 2 + 0.2 + k * (comprimento - 0.4) / 6
		parte({ Name = "PeRack", Size = Vector3.new(0.4, topo - 0.3 - CHAO, 1.4), CFrame = base * CFrame.new(x, (CHAO + topo - 0.3) / 2, 0), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	local frente = base:VectorToWorldSpace(Vector3.zAxis)
	local x = -total / 2
	for kg = 2, 40, 2 do
		local d = 0.5 + 0.025 * kg -- diâmetro da cabeça
		local par = Instance.new("Model")
		par.Name = "Par" .. kg
		par:SetAttribute("Kg", kg)
		par:SetAttribute("Frente", frente)
		par.Parent = pares
		local meio = x + larguras[kg] / 2
		for _, lado in { 1, -1 } do
			-- deitado apontando para a frente: o eixo do cilindro (X) vira Z do rack
			local cf = base * CFrame.new(meio + lado * (d / 2 + 0.05), topo + d / 2, 0) * CFrame.Angles(0, math.pi / 2, 0)
			local h = halter(par, if lado == 1 then "Direito" else "Esquerdo", cf, kg)
			h:SetAttribute("Lugar", cf)
		end
		x += larguras[kg]
	end
	local prompt = criarPrompt(m, (base * CFrame.new(0, CHAO + 3, 2.5)).Position, "Rack de halteres")
	prompt.Name = "Guardar"
	prompt.ActionText = "Guardar halteres"
	prompt.MaxActivationDistance = comprimento / 2 + 4 -- de qualquer ponto na frente do rack
	for _, lx in { -comprimento / 3, 0, comprimento / 3 } do
		luminaria(m, (base * CFrame.new(lx, CHAO + 11, 1)).Position)
	end
end

-- Rosca com barra em pé: a barra fica num suporte na altura do peito
local function construirRoscaBarra(mapa: Model, nome: string, cx: number, cz: number): Estacao
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = mapa
	local y = CHAO + 3.4
	local base = parte({ Name = "Suporte", Size = Vector3.new(1.6, 0.2, 1.6), CFrame = CFrame.new(cx, CHAO + 0.1, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	parte({ Name = "Poste", Size = Vector3.new(0.4, y - 0.325 - CHAO, 0.4), CFrame = CFrame.new(cx, (CHAO + y - 0.325) / 2, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	parte({ Name = "Berco", Size = Vector3.new(1.2, 0.2, 0.5), CFrame = CFrame.new(cx, y - 0.225, cz), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	local barra = barraComAnilhas(m, Vector3.new(cx, y, cz), 5.6, 0.8, 1.75, 10)
	barra.CanCollide = false
	luminaria(m, Vector3.new(cx, CHAO + 11, cz + 1))
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 2.5), "Rosca com barra")
	return { exercicio = "RoscaBarra", prompt = prompt, barra = barra, apoio = base, rack = barra.CFrame }
end

-- Banco ajustável: assento e encosto com dobradiça na parte de trás do assento. O encosto inclina conforme o
-- exercício (Academia.inclinarBanco): 0° = deitado (supino reto), 35° = supino inclinado, 90° = sentado
-- (rosca). Quem está com halteres na mão escolhe o exercício perto dele (src/server/Halteres.luau).
-- nome começa com "BancoAjustavel" (Halteres e barra.client procuram o mais perto por esse começo) e é único
-- (a animação acha o banco pelo nome do modelo)
local function construirBanco(mapa: Model, cx: number, cz: number, nome: string?)
	local m = Instance.new("Model")
	m.Name = nome or "BancoAjustavel"
	m.Parent = mapa
	local topo = CHAO + 1.4
	local metal, cromado, borracha = CORES.metal, CORES.cromado, CORES.borracha
	local MT = Enum.Material
	local function tubo(nomeTubo: string, de: Vector3, ate: Vector3, grossura: number, cor: Color3)
		local meio, comp = (de + ate) / 2, (ate - de).Magnitude
		local cima = if math.abs((ate - de).Unit.Y) > 0.99 then Vector3.zAxis else Vector3.yAxis -- tubo em pé
		return parte({ Name = nomeTubo, Size = Vector3.new(grossura, grossura, comp), CFrame = CFrame.lookAt(meio, ate, cima), Color = cor, Material = MT.Metal }, m)
	end
	-- estrutura: viga do meio, pés em T com ponteiras de borracha (o de trás com rodinhas para arrastar)
	local zFrente, zTras, yViga = cz - 1.3, cz + 4.3, CHAO + 0.5
	tubo("Viga", Vector3.new(cx, yViga, zFrente), Vector3.new(cx, yViga, zTras), 0.32, metal)
	for k, z in { zFrente, zTras } do
		parte({ Name = "Pe", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.2, 0.26, 0.26), CFrame = CFrame.new(cx, CHAO + 0.13, z), Color = metal, Material = MT.Metal }, m)
		tubo("Montante", Vector3.new(cx, CHAO + 0.2, z), Vector3.new(cx, yViga, z + (if k == 1 then 0.25 else -0.25)), 0.26, metal)
		for _, lado in { -1, 1 } do
			if k == 1 then
				enfeite({ Name = "Ponteira", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.22, 0.3, 0.3), CFrame = CFrame.new(cx + lado * 1.15, CHAO + 0.15, z), Color = borracha, Material = MT.Rubber }, m)
			else
				enfeite({ Name = "Rodinha", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.16, 0.42, 0.42), CFrame = CFrame.new(cx + lado * 1.2, CHAO + 0.21, z), Color = borracha, Material = MT.Rubber }, m)
				enfeite({ Name = "Cubo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.18, 0.16, 0.16), CFrame = CFrame.new(cx + lado * 1.2, CHAO + 0.21, z), Color = cromado, Material = MT.Metal }, m)
			end
		end
	end
	-- pegador na ponta de trás (para arrastar)
	tubo("Pegador", Vector3.new(cx, yViga, zTras), Vector3.new(cx, yViga + 0.35, zTras + 0.5), 0.18, cromado)
	-- assento: coluna, chapa e estofado de couro com costura dourada
	tubo("PeAssento", Vector3.new(cx, yViga, cz), Vector3.new(cx, topo - 0.55, cz), 0.3, metal)
	parte({ Name = "ChapaAssento", Size = Vector3.new(1.4, 0.08, 1.4), CFrame = CFrame.new(cx, topo - 0.54, cz), Color = Color3.fromRGB(40, 36, 34), Material = MT.Metal }, m)
	parte({ Name = "Assento", Size = Vector3.new(1.6, 0.5, 1.6), CFrame = CFrame.new(cx, topo - 0.25, cz), Color = CORES.estofado, Material = MT.Leather }, m)
	enfeite({ Name = "Costura", Size = Vector3.new(1.66, 0.04, 1.66), CFrame = CFrame.new(cx, topo - 0.12, cz), Color = CORES.ouro, Material = MT.Fabric }, m)
	-- regulagem do encosto: trilho inclinado com os dentes e o apoio de trás
	local r1, r2 = Vector3.new(cx, yViga + 0.1, cz + 1.6), Vector3.new(cx, topo - 0.35, cz + 3.6)
	tubo("Regulagem", r1, r2, 0.22, metal)
	for k = 1, 5 do
		local p = r1:Lerp(r2, k / 6)
		enfeite({ Name = "Dente", Size = Vector3.new(0.34, 0.08, 0.12), CFrame = CFrame.new(p + Vector3.new(0, 0.12, 0)), Color = cromado, Material = MT.Metal }, m)
	end
	tubo("PeEncosto", Vector3.new(cx, yViga, cz + 3.6), r2, 0.26, metal)
	-- encosto: estofado de couro (gira na dobradiça: Academia.inclinarBanco); a chapa de trás e a costura vão
	-- soldadas nele e giram junto
	local encosto = parte({ Name = "Encosto", Size = Vector3.new(1.6, 3.8, 0.4), CFrame = CFrame.new(cx, topo, cz + 0.8), Color = CORES.estofado, Material = MT.Leather }, m)
	encosto:SetAttribute("Dobradica", Vector3.new(cx, topo, cz + 0.8))
	Academia.inclinarBanco(m, 90)
	for _, info in {
		{ "ChapaEncosto", Vector3.new(1.4, 3.6, 0.08), CFrame.new(0, 0, 0.24), Color3.fromRGB(40, 36, 34), MT.Metal },
		{ "Costura", Vector3.new(1.66, 3.86, 0.04), CFrame.new(0, 0, -0.08), CORES.ouro, MT.Fabric },
	} do
		local p = enfeite({ Name = info[1], Size = info[2], CFrame = encosto.CFrame * info[3], Color = info[4], Material = info[5], Anchored = false, Massless = true }, m)
		local solda = Instance.new("WeldConstraint")
		solda.Part0 = encosto
		solda.Part1 = p
		solda.Parent = p
	end
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz), "Banco")
	prompt.Enabled = false -- o exercício é escolhido no menu (barra.client); o prompt só marca o lugar
	luminaria(m, Vector3.new(cx, CHAO + 11, cz + 1))
end

-- Inclina o encosto do banco ajustável em volta da dobradiça (graus: 0 deitado, 90 em pé)
function Academia.inclinarBanco(banco: Model, graus: number, tempo: number?)
	local encosto = banco:FindFirstChild("Encosto")
	if not encosto or not encosto:IsA("BasePart") then
		return
	end
	local dobradica = encosto:GetAttribute("Dobradica") :: Vector3
	local a = math.rad(graus)
	local subida = Vector3.new(0, math.sin(a), math.cos(a)) -- para onde o encosto vai a partir da dobradiça
	local frente = Vector3.new(0, math.cos(a), -math.sin(a)) -- lado onde a pessoa encosta
	local centro = dobradica + subida * (encosto.Size.Y / 2) - frente * (encosto.Size.Z / 2)
	local cf = CFrame.fromMatrix(centro, Vector3.xAxis, subida)
	if tempo then
		TweenService:Create(encosto, TweenInfo.new(tempo, Enum.EasingStyle.Quad), { CFrame = cf }):Play()
	else
		encosto.CFrame = cf
	end
end

-- Banco Scott (máquina): sentado, com a parte de trás dos braços apoiada numa almofada inclinada, e uma
-- alavanca com pegada que gira em volta do cotovelo. As medidas são para um corpo de escala ~1,1.
local SCOTT_BRACO = 55 -- graus do braço (ombro -> cotovelo) com a vertical, para a frente
local function construirScott(mapa: Model, nome: string, cx: number, cz: number): Estacao
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = mapa
	local escuro = Color3.fromRGB(34, 31, 29)
	local function ferro(n: string, tamanho: Vector3, cf: CFrame): Part
		return parte({ Name = n, Size = tamanho, CFrame = cf, Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	local function detalhe(n: string, tamanho: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?, forma: Enum.PartType?): Part
		local p = enfeite({ Name = n, Size = tamanho, CFrame = cf, Color = cor, Material = material or Enum.Material.Metal }, m)
		if forma then
			p.Shape = forma
		end
		return p
	end
	local function tubo(n: string, de: Vector3, ate: Vector3, grossura: number): Part
		return ferro(n, Vector3.new(grossura, grossura, (ate - de).Magnitude), CFrame.lookAt((de + ate) / 2, ate))
	end
	-- estofado com o debrum de couro claro em volta (a grossura é o Y do cf)
	local function debrum(tamanho: Vector3, cf: CFrame)
		detalhe("Debrum", Vector3.new(tamanho.X + 0.06, 0.09, tamanho.Z + 0.06), cf * CFrame.new(0, -tamanho.Y / 2 + 0.06, 0), CORES.costura, Enum.Material.Fabric)
		detalhe("Chapa", Vector3.new(tamanho.X - 0.1, 0.08, tamanho.Z - 0.1), cf * CFrame.new(0, -tamanho.Y / 2 - 0.04, 0), escuro)
	end

	local topoAssento = CHAO + 1.4
	-- base em H de tubo, com pés de borracha (em vez da chapa lisa)
	for _, dx in { -1.9, 1.9 } do
		ferro("Base", Vector3.new(0.35, 0.3, 4), CFrame.new(cx + dx, CHAO + 0.15, cz - 0.9))
		for _, dz in { -2.75, 0.95 } do
			detalhe("PeBorracha", Vector3.new(0.5, 0.12, 0.5), CFrame.new(cx + dx, CHAO + 0.06, cz + dz), escuro, Enum.Material.Rubber)
		end
	end
	ferro("Base", Vector3.new(3.8, 0.3, 0.35), CFrame.new(cx, CHAO + 0.15, cz))
	ferro("Base", Vector3.new(3.8, 0.3, 0.35), CFrame.new(cx, CHAO + 0.15, cz - 2.2))
	-- assento redondo de verdade fica por baixo do "Assento" (o que a animação usa): coluna com regulagem
	ferro("PeAssento", Vector3.new(0.45, 0.9, 0.45), CFrame.new(cx, CHAO + 0.6, cz))
	detalhe("Regulagem", Vector3.new(0.5, 0.16, 0.16), CFrame.new(cx + 0.3, CHAO + 0.85, cz), CORES.ouro, nil, Enum.PartType.Cylinder)
	detalhe("Manipulo", Vector3.one * 0.24, CFrame.new(cx + 0.58, CHAO + 0.85, cz), escuro, nil, Enum.PartType.Ball)
	local assento = parte({ Name = "Assento", Size = Vector3.new(1.6, 0.5, 1.4), CFrame = CFrame.new(cx, topoAssento - 0.25, cz), Color = CORES.estofado, Material = Enum.Material.Leather }, m)
	debrum(assento.Size, assento.CFrame)
	-- ombro de quem senta inclinado na almofada (medido no corpo "Man"), o braço deitado nela e o cotovelo, que fica no
	-- eixo da alavanca (a animação inclina o tronco de cada um até o cotovelo cair nele)
	local a = math.rad(SCOTT_BRACO)
	local frente, cima = Vector3.new(0, 0, -1), Vector3.yAxis
	local braco = frente * math.sin(a) - cima * math.cos(a)
	local normal = frente * math.cos(a) + cima * math.sin(a) -- lado de cima da almofada
	local ombro = Vector3.new(cx, topoAssento + 2.11, cz - 0.34)
	local cotovelo = ombro + braco * 0.7
	-- almofada embaixo do cotovelo e do começo do antebraço, com borda arredondada em cima (encostada no peito)
	local centroAlmofada = ombro + braco * 0.85 - normal * 0.52
	local cfAlmofada = CFrame.fromMatrix(centroAlmofada, Vector3.xAxis, normal)
	local almofada = parte({ Name = "Almofada", Size = Vector3.new(3.2, 0.3, 0.9), CFrame = cfAlmofada, Color = CORES.estofado, Material = Enum.Material.Leather }, m)
	debrum(almofada.Size, cfAlmofada)
	detalhe("RoloAlmofada", Vector3.new(3.2, 0.42, 0.42), cfAlmofada * CFrame.new(0, -0.03, -0.45), CORES.estofado, Enum.Material.Leather, Enum.PartType.Cylinder)
	local baixoAlmofada = centroAlmofada - normal * 0.25
	ferro("PeAlmofada", Vector3.new(0.4, baixoAlmofada.Y - CHAO, 0.4), CFrame.new(cx, (CHAO + baixoAlmofada.Y) / 2, baixoAlmofada.Z))
	tubo("MaoFrancesa", Vector3.new(cx, CHAO + 0.3, cz - 0.2), Vector3.new(cx, CHAO + 2.2, baixoAlmofada.Z), 0.22).CanCollide = false -- fica entre as pernas de quem senta
	detalhe("FrisoPe", Vector3.new(0.44, 0.1, 0.44), CFrame.new(cx, baixoAlmofada.Y - 0.3, baixoAlmofada.Z), CORES.ouro)
	-- laterais em A com o eixo da alavanca na altura do cotovelo, mancal cromado e tampa de ouro
	for _, lado in { -1, 1 } do
		local x = cx + lado * 2.15
		local topo = Vector3.new(x, cotovelo.Y, cotovelo.Z)
		tubo("Lateral", Vector3.new(x, CHAO + 0.3, cotovelo.Z - 0.8), topo, 0.3)
		tubo("Lateral", Vector3.new(x, CHAO + 0.3, cotovelo.Z + 0.8), topo, 0.3)
		ferro("Lateral", Vector3.new(0.3, 0.25, 1.9), CFrame.new(x, CHAO + 0.42, cotovelo.Z))
		detalhe("Eixo", Vector3.new(0.5, 0.62, 0.62), CFrame.new(topo), CORES.cromado, nil, Enum.PartType.Cylinder)
		detalhe("Tampa", Vector3.new(0.12, 0.4, 0.4), CFrame.new(topo + Vector3.new(lado * 0.3, 0, 0)), CORES.ouro, nil, Enum.PartType.Cylinder)
	end
	-- alavanca: pegada (Barra) + dois braços até o eixo, soldados nela; parada com o braço quase esticado
	local antebraco = 1.28
	local dobra = math.rad(7)
	local f = braco * math.cos(dobra) + normal * math.sin(dobra)
	local pegada = parte({ Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(4.2, 0.25, 0.25), CFrame = CFrame.fromMatrix(cotovelo + f * antebraco, Vector3.xAxis, f), Color = CORES.cromado, Material = Enum.Material.Metal, CanCollide = false }, m)
	pegada:SetAttribute("Pivo", cotovelo)
	-- o eixo continua até a torre das placas
	detalhe("EixoTorre", Vector3.new(0.7, 0.24, 0.24), CFrame.new(cotovelo + Vector3.xAxis * 2.5), CORES.cromado, nil, Enum.PartType.Cylinder)
	local function soldar(p: BasePart)
		p.Anchored = false
		p.CanCollide = false
		p.Massless = true
		local solda = Instance.new("WeldConstraint")
		solda.Part0 = pegada
		solda.Part1 = p
		solda.Parent = p
	end
	for _, lado in { -1, 1 } do
		local alavanca = parte({ Name = "Alavanca", Size = Vector3.new(0.2, antebraco, 0.2), CFrame = CFrame.fromMatrix(cotovelo + f * antebraco / 2 + Vector3.xAxis * lado * 1.9, Vector3.xAxis, f), Color = CORES.metal, Material = Enum.Material.Metal, Anchored = false, CanCollide = false, Massless = true }, m)
		soldar(alavanca)
		-- manopla de couro e o anel de ouro de cada lado da pegada
		soldar(enfeite({ Name = "Manopla", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.9, 0.31, 0.31), CFrame = pegada.CFrame * CFrame.new(lado * 0.95, 0, 0), Color = escuro, Material = Enum.Material.Leather }, m))
		soldar(enfeite({ Name = "Anel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 0.36, 0.36), CFrame = pegada.CFrame * CFrame.new(lado * 1.45, 0, 0), Color = CORES.ouro, Material = Enum.Material.Metal }, m))
	end
	-- pilha de pesos do lado, como na máquina de verdade: 15 placas de 5 kg (Placa1 é a de cima) e o pino
	-- escolhe quantas sobem (Academia.mostrarPeso põe o pino; a animação sobe as placas). Torre com capa
	-- lateral, cabeçote com o nome e polia em cima.
	local pilha = Instance.new("Folder")
	pilha.Name = "Pilha"
	pilha.Parent = m
	local xp, zp = cx + 3.4, cz - 0.9
	for k = 1, 15 do
		parte({ Name = "Placa" .. k, Size = Vector3.new(1.1, 0.26, 0.8), CFrame = CFrame.new(xp, CHAO + 0.33 + (15 - k) * 0.28, zp), Color = CORES.anilha, Material = Enum.Material.Metal }, pilha)
	end
	for _, dx in { -0.42, 0.42 } do
		parte({ Name = "Guia", Size = Vector3.new(0.1, 6.2, 0.1), CFrame = CFrame.new(xp + dx, CHAO + 3.1, zp), Color = CORES.cromado, Material = Enum.Material.Metal, CanCollide = false }, m)
	end
	ferro("BaseTorre", Vector3.new(1.8, 0.2, 1.6), CFrame.new(xp, CHAO + 0.1, zp))
	for _, dx in { -0.8, 0.8 } do
		ferro("ColunaTorre", Vector3.new(0.22, 6.8, 0.5), CFrame.new(xp + dx, CHAO + 3.5, zp))
		detalhe("Capa", Vector3.new(0.05, 5.6, 0.9), CFrame.new(xp + dx * 1.1, CHAO + 3.1, zp), escuro)
		detalhe("FrisoCapa", Vector3.new(0.09, 0.12, 0.96), CFrame.new(xp + dx * 1.1, CHAO + 5.95, zp), CORES.ouro)
	end
	parte({ Name = "TravePilha", Size = Vector3.new(1.3, 0.3, 0.4), CFrame = CFrame.new(xp, CHAO + 6.35, zp), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	ferro("Cabecote", Vector3.new(1.9, 0.5, 1.2), CFrame.new(xp, CHAO + 7.1, zp))
	local placa = detalhe("PlacaNome", Vector3.new(1.7, 0.36, 0.05), CFrame.new(xp, CHAO + 7.1, zp + 0.63), CORES.ouro)
	Pecas.texto(placa, Enum.NormalId.Back, "SCOTT", Color3.fromRGB(60, 35, 20))
	detalhe("Polia", Vector3.new(0.18, 0.7, 0.7), CFrame.new(xp, CHAO + 6.6, zp + 0.35), CORES.cromado, nil, Enum.PartType.Cylinder)
	detalhe("Cabo", Vector3.new(0.07, 0.07, 6.6 - 0.33 - 14 * 0.28 - 0.2), CFrame.new(xp, (CHAO + 6.6 + CHAO + 0.33 + 14 * 0.28 + 0.2) / 2, zp) * CFrame.Angles(math.pi / 2, 0, 0), escuro)
	parte({ Name = "Pino", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.7, 0.14, 0.14), CFrame = CFrame.new(xp, CHAO, zp), Color = CORES.ouro, Material = Enum.Material.Metal, CanCollide = false }, m)
	luminaria(m, Vector3.new(cx, CHAO + 11, cz + 1))
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 0.5), "Rosca Scott")
	return { exercicio = "RoscaScott", prompt = prompt, barra = pegada, apoio = assento, rack = pegada.CFrame, sentado = true }
end

-- Gaiola de agachamento: plataforma de madeira com borracha nos lados, barra fixa em cima, travas de
-- segurança e pinos com anilhas guardadas. Os "Gancho" sobem com quem é alto (barra.client), só eles.
local function construirAgachamento(mapa: Model, nome: string, cx: number, cz: number, exercicio: string?, titulo: string?): Estacao
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = mapa
	local plataforma = parte({ Name = "Plataforma", Size = Vector3.new(9, 0.2, 7), CFrame = CFrame.new(cx, CHAO + 0.1, cz), Color = CORES.madeira, Material = Enum.Material.Wood }, m)
	for _, dx in { -3.3, 3.3 } do
		enfeite({ Name = "Borracha", Size = Vector3.new(2.3, 0.04, 6.96), CFrame = CFrame.new(cx + dx, CHAO + 0.21, cz), Color = CORES.borracha, Material = Enum.Material.Rubber }, m)
	end
	for _, dx in { -3.2, 3.2 } do
		for _, dz in { -2.4, 2.4 } do
			parte({ Name = "Coluna", Size = Vector3.new(0.5, 9, 0.5), CFrame = CFrame.new(cx + dx, CHAO + 4.7, cz + dz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
			enfeite({ Name = "PeColuna", Size = Vector3.new(0.9, 0.12, 0.9), CFrame = CFrame.new(cx + dx, CHAO + 0.26, cz + dz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
		end
		parte({ Name = "TraveLado", Size = Vector3.new(0.5, 0.5, 5.3), CFrame = CFrame.new(cx + dx, CHAO + 9.2, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
		-- trava de segurança de um lado ao outro da gaiola
		enfeite({ Name = "Seguranca", Size = Vector3.new(0.25, 0.25, 5.3), CFrame = CFrame.new(cx + dx * 0.92, CHAO + 2.4, cz), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
		-- pino com anilhas guardadas atrás
		local lado = math.sign(dx)
		enfeite({ Name = "PinoAnilhas", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 0.3, 0.3), CFrame = CFrame.new(cx + dx + lado * 0.85, CHAO + 1.5, cz - 2.4), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
		for j, d in { 2.6, 2.6, 2.0 } do
			enfeite({ Name = "AnilhaGuardada", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.25, d, d), CFrame = CFrame.new(cx + dx + lado * (0.5 + (j - 1) * 0.27), CHAO + 1.5, cz - 2.4), Color = CORES.anilha, Material = Enum.Material.Metal }, m)
		end
	end
	for _, dz in { -2.4, 2.4 } do
		-- (um pouco mais grossa que as do lado: nos cantos as faces não ficam no mesmo plano)
		parte({ Name = "TraveTopo", Size = Vector3.new(6.9, 0.54, 0.54), CFrame = CFrame.new(cx, CHAO + 9.2, cz + dz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	enfeite({ Name = "BarraFixa", Shape = Enum.PartType.Cylinder, Size = Vector3.new(7.4, 0.22, 0.22), CFrame = CFrame.new(cx, CHAO + 9.0, cz + 2.95), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	-- barra na altura dos ombros, apoiada em dois ganchos presos nas colunas de trás
	local yBarra = CHAO + 4.55
	local barra = barraComAnilhas(m, Vector3.new(cx, yBarra, cz - 1.6), 10, 1.5, 3.4, 20)
	barra.CanCollide = false -- quem está embaixo segura a barra; ela não empurra ninguém
	for _, dx in { -3.2, 3.2 } do
		parte({ Name = "Gancho", Size = Vector3.new(0.4, 0.3, 1.1), CFrame = CFrame.new(cx + dx, yBarra - 0.27, cz - 1.95), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
		parte({ Name = "Gancho", Size = Vector3.new(0.4, 0.45, 0.15), CFrame = CFrame.new(cx + dx, yBarra - 0.05, cz - 1.42), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	end
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz), titulo or "Agachamento")
	return { exercicio = exercicio or "Agachamento", prompt = prompt, barra = barra, apoio = plataforma, rack = barra.CFrame }
end

-- Plataforma de levantamento (terra, arremesso, remada curvada): piso de madeira no meio e borracha dos lados, a
-- barra deitada no chão em cima das anilhas de borracha (todas do mesmo tamanho) e quem treina fica atrás dela,
-- olhando para -Z, com a barra em cima do meio do pé.
local function construirPlataforma(mapa: Model, nome: string, exercicio: string, titulo: string, cx: number, cz: number): Estacao
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = mapa
	local topo = CHAO + 0.2
	local plataforma = parte({ Name = "Plataforma", Size = Vector3.new(9, 0.2, 7), CFrame = CFrame.new(cx, CHAO + 0.1, cz), Color = CORES.madeira, Material = Enum.Material.Wood }, m)
	for _, dx in { -3.2, 3.2 } do
		enfeite({ Name = "Borracha", Size = Vector3.new(2.6, 0.04, 6.96), CFrame = CFrame.new(cx + dx, topo + 0.02, cz), Color = CORES.borracha, Material = Enum.Material.Rubber }, m)
	end
	-- moldura de bronze em volta
	for _, dz in { -3.55, 3.55 } do
		enfeite({ Name = "Moldura", Size = Vector3.new(9.2, 0.26, 0.1), CFrame = CFrame.new(cx, CHAO + 0.13, cz + dz), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	end
	for _, dx in { -4.55, 4.55 } do
		enfeite({ Name = "Moldura", Size = Vector3.new(0.1, 0.26, 7.2), CFrame = CFrame.new(cx + dx, CHAO + 0.13, cz), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	end
	local raio = 0.95
	local zBarra = cz - 0.4
	local barra = barraComAnilhas(m, Vector3.new(cx, topo + 0.04 + raio, zBarra), 7.2, raio, 2.15, 20)
	barra.CanCollide = false
	barra:SetAttribute("Bumper", true)
	-- suporte de anilhas guardadas no canto de trás e a placa com o nome
	local xs = cx + 3.6
	enfeite({ Name = "PeSuporte", Size = Vector3.new(0.9, 0.2, 1.4), CFrame = CFrame.new(xs, topo + 0.1, cz + 2.6), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	-- pino deitado no Z, com as anilhas de pé enfiadas nele
	enfeite({ Name = "PinoSuporte", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.3, 0.2, 0.2), CFrame = CFrame.new(xs, topo + 1.05, cz + 2.6) * CFrame.Angles(0, math.pi / 2, 0), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	enfeite({ Name = "PostePino", Size = Vector3.new(0.2, 0.95, 0.2), CFrame = CFrame.new(xs, topo + 0.55, cz + 3.2), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	for j, cor in { Color3.fromRGB(212, 40, 40), Color3.fromRGB(40, 120, 214), Color3.fromRGB(226, 200, 40) } do
		enfeite({ Name = "AnilhaGuardada", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.22, 1.9, 1.9), CFrame = CFrame.new(xs, topo + 1.05, cz + 1.9 + j * 0.25) * CFrame.Angles(0, math.pi / 2, 0), Color = cor, Material = Enum.Material.SmoothPlastic }, m)
	end
	local poste = enfeite({ Name = "PostePlaca", Size = Vector3.new(0.2, 2.6, 0.2), CFrame = CFrame.new(cx - 3.8, topo + 1.3, cz + 3.0), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	local placa = enfeite({ Name = "Placa", Size = Vector3.new(2.6, 0.7, 0.08), CFrame = CFrame.new(cx - 3.8, poste.Position.Y + 1.6, cz + 3.0), Color = CORES.ouro, Material = Enum.Material.Metal }, m)
	Pecas.texto(placa, Enum.NormalId.Back, titulo, Color3.fromRGB(60, 35, 20))
	luminaria(m, Vector3.new(cx, CHAO + 11, cz))
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 1), titulo)
	return {
		exercicio = exercicio,
		prompt = prompt,
		barra = barra,
		apoio = plataforma,
		rack = barra.CFrame,
		pe = Vector3.new(cx, topo, zBarra + 0.35), -- a barra fica em cima do meio do pé
		olhar = Vector3.new(0, 0, -1),
	}
end

-- Tatame do abdominal com anilha: deitado de costas (cabeça para -Z), joelhos dobrados e os pés presos embaixo do
-- rolo; as anilhas ficam no chão do lado e vão para a barriga (seguras com as duas mãos) ao começar.
local function construirTatame(mapa: Model, nome: string, cx: number, cz: number): Estacao
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = mapa
	local tatame = parte({ Name = "Tatame", Size = Vector3.new(3.2, 0.3, 7.4), CFrame = CFrame.new(cx, CHAO + 0.15, cz), Color = Color3.fromRGB(150, 40, 36), Material = Enum.Material.Fabric }, m)
	for _, dx in { -1.62, 1.62 } do
		enfeite({ Name = "Debrum", Size = Vector3.new(0.06, 0.32, 7.42), CFrame = CFrame.new(cx + dx, CHAO + 0.15, cz), Color = CORES.ouro, Material = Enum.Material.Fabric }, m)
	end
	enfeite({ Name = "Faixa", Size = Vector3.new(3.18, 0.02, 0.3), CFrame = CFrame.new(cx, CHAO + 0.31, cz - 2.6), Color = CORES.ouro, Material = Enum.Material.Fabric }, m)
	-- rolo dos pés na ponta de baixo (+Z)
	local zRolo = cz + 3.0
	for _, dx in { -1.2, 1.2 } do
		enfeite({ Name = "PeRolo", Size = Vector3.new(0.2, 0.7, 0.3), CFrame = CFrame.new(cx + dx, CHAO + 0.65, zRolo), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	enfeite({ Name = "RoloPes", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.2, 0.45, 0.45), CFrame = CFrame.new(cx, CHAO + 0.85, zRolo), Color = CORES.estofado, Material = Enum.Material.Fabric }, m)
	-- as anilhas: uma peça invisível que a animação leva até a barriga, com as anilhas presas nela
	local repouso = CFrame.new(cx + 2.3, CHAO + 0.02, cz - 0.6) * CFrame.Angles(0, 0, math.pi / 2) -- deitadas no chão
	local nucleo = parte({ Name = "Barra", Size = Vector3.new(0.1, 0.4, 0.4), CFrame = repouso, Transparency = 1, CanCollide = false, CanQuery = false }, m)
	nucleo:SetAttribute("PlacasPeito", true)
	luminaria(m, Vector3.new(cx, CHAO + 11, cz))
	local prompt = criarPrompt(m, Vector3.new(cx + 1.5, CHAO + 2.5, cz), "Abdominal com anilha")
	return { exercicio = "AbdominalSolo", prompt = prompt, barra = nucleo, apoio = tatame, rack = repouso, costas = true, olhar = Vector3.new(0, 0, -1) }
end

-- anilhas empilhadas em cima da peça do abdominal (no eixo X dela), as mais pesadas embaixo
local function placasPeito(nucleo: BasePart, kg: number)
	for _, filho in nucleo:GetChildren() do
		if filho.Name == "Anilha" then
			filho:Destroy()
		end
	end
	local x = 0
	for _, quilos in Pesos.montar(kg) do
		local a = Pesos.anilha(quilos)
		if a then
			local d = 1.6 * a.raio
			local g = a.grossura * 0.9
			presa(nucleo, { Name = "Anilha", Shape = Enum.PartType.Cylinder, Size = Vector3.new(g, d, d), Color = a.cor, Material = if a.brilho then Enum.Material.Metal else Enum.Material.SmoothPlastic }, CFrame.new(x + g / 2, 0, 0))
			presa(nucleo, { Name = "Anilha", Shape = Enum.PartType.Cylinder, Size = Vector3.new(g + 0.02, 0.3, 0.3), Color = CORES.cromado, Material = Enum.Material.Metal, CastShadow = false }, CFrame.new(x + g / 2, 0, 0))
			x += g
		end
	end
end

-- VERSÕES dos equipamentos do Complexo dos Heróis (src/shared/Estagios.luau): o atributo "Estagio" da barra (1 a 4)
-- escolhe a aparência. Sem ele (aparelhos das provas) vale o desenho clássico.
local rgb = Color3.fromRGB
local MT = Enum.Material
type VisualPedra = { cor: Color3?, material: Enum.Material, aros: Color3?, estrelas: boolean? }
local VISUAL_PEDRA: { VisualPedra } = {
	{ material = MT.Rock },
	{ cor = rgb(124, 122, 126), material = MT.Granite, aros = rgb(168, 112, 58) },
	{ cor = rgb(255, 120, 50), material = MT.CrackedLava },
	{ cor = rgb(24, 44, 92), material = MT.SmoothPlastic, aros = rgb(226, 182, 74), estrelas = true },
}
type VisualEscudo = { borda: Color3, corpo: Color3, campo: Color3, material: Enum.Material, detalhe: Color3, brilho: boolean?, raios: number, cravos: number, pontas: boolean? }
local VISUAL_ESCUDO: { VisualEscudo } = {
	{ borda = rgb(96, 62, 36), corpo = rgb(166, 110, 56), campo = rgb(122, 80, 46), material = MT.Wood, detalhe = rgb(166, 110, 56), raios = 0, cravos = 8 },
	{ borda = rgb(88, 56, 32), corpo = rgb(176, 116, 58), campo = rgb(120, 24, 28), material = MT.SmoothPlastic, detalhe = CORES.ouro, raios = 8, cravos = 16 },
	{ borda = rgb(26, 26, 30), corpo = rgb(104, 108, 118), campo = rgb(40, 40, 46), material = MT.Metal, detalhe = rgb(164, 34, 38), raios = 4, cravos = 16, pontas = true },
	{ borda = rgb(120, 78, 26), corpo = rgb(232, 184, 74), campo = rgb(190, 136, 44), material = MT.Metal, detalhe = rgb(196, 74, 22), brilho = true, raios = 8, cravos = 16, pontas = true },
}
type VisualColuna = { fuste: Color3, sulco: Color3, material: Enum.Material, materialSulco: Enum.Material, anel: Color3, capitel: Color3, brilho: boolean? }
local VISUAL_COLUNA: { VisualColuna } = {
	{ fuste = rgb(176, 168, 152), sulco = rgb(146, 138, 124), material = MT.Concrete, materialSulco = MT.Concrete, anel = rgb(150, 98, 50), capitel = rgb(160, 152, 136) },
	{ fuste = rgb(236, 226, 206), sulco = rgb(196, 184, 162), material = MT.Marble, materialSulco = MT.Marble, anel = CORES.ouro, capitel = rgb(236, 226, 206) },
	{ fuste = rgb(116, 38, 42), sulco = rgb(82, 24, 30), material = MT.Marble, materialSulco = MT.Marble, anel = CORES.ouro, capitel = rgb(214, 168, 72) },
	{ fuste = rgb(244, 240, 230), sulco = rgb(230, 184, 78), material = MT.SmoothPlastic, materialSulco = MT.Metal, anel = rgb(168, 104, 34), capitel = rgb(230, 184, 78), brilho = true },
}
local function visual<T>(lista: { T }, barra: BasePart, classico: number): T
	local n = barra:GetAttribute("Estagio")
	return lista[if typeof(n) == "number" then n else classico]
end

-- PEDRA DE ATLAS: um chão de terra batida com borda de pedra e a rocha no meio. A "Barra" é a esfera (medida e
-- contato); por cima dela vai a malha de rocha (tools/pedra/pedra.py) assim que carrega.
local MALHA_PEDRA = "rbxassetid://97671226671935"
local function tamanhoDaPedra(pedra: BasePart, kg: number, escala: number)
	local chao = pedra:GetAttribute("Chao") :: Vector3
	local raio = Pesos.raioPedra(kg) * escala
	local cf = CFrame.new(chao + Vector3.yAxis * raio) * CFrame.Angles(0.4, 0.7, 0)
	pedra.Size = Vector3.one * raio * 2
	pedra.CFrame = cf
	pedra:SetAttribute("Lugar", cf) -- a animação lê daqui (e devolve a pedra para cá)
	-- mais pesada = rocha mais escura e densa
	local cor = Color3.fromRGB(186, 176, 160):Lerp(Color3.fromRGB(112, 106, 104), math.clamp((raio / escala - Pesos.PEDRA_MINIMO) / (Pesos.PEDRA_MAXIMO - Pesos.PEDRA_MINIMO), 0, 1))
	local v = visual(VISUAL_PEDRA, pedra, 1)
	pedra.Color, pedra.Material = v.cor or cor, v.material
	local malha = pedra:FindFirstChild("Rocha")
	if malha and malha:IsA("BasePart") then
		malha.Size, malha.Color, malha.Material = pedra.Size, pedra.Color, pedra.Material
		malha.Transparency = if v.estrelas then 1 else 0 -- a Esfera Celeste é lisa
	end
	pedra.Transparency = if malha and not v.estrelas then 1 else 0
	for _, filho in pedra:GetChildren() do
		if filho.Name == "Adorno" then
			filho:Destroy()
		end
	end
	if v.aros then
		for k, giro in { CFrame.identity, CFrame.Angles(0, math.pi / 2, 0), CFrame.Angles(0, 0, math.pi / 2) } do
			presa(pedra, { Name = "Adorno", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12 + 0.02 * k, raio * 2.04, raio * 2.04), Color = v.aros, Material = MT.Metal }, giro)
		end
	end
	if v.estrelas then
		local sorteio = Random.new(7)
		for _ = 1, 22 do
			presa(pedra, { Name = "Adorno", Shape = Enum.PartType.Ball, Size = Vector3.one * raio * sorteio:NextNumber(0.06, 0.13), Color = rgb(255, 232, 170), Material = MT.Neon, CastShadow = false },
				CFrame.new(sorteio:NextUnitVector() * raio * 0.99))
		end
	end
end

local function construirPedra(mapa: Model, nome: string, cx: number, cz: number): Estacao
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = mapa
	local topo = CHAO + 0.2
	local base = parte({ Name = "Plataforma", Size = Vector3.new(8, 0.2, 8), CFrame = CFrame.new(cx, CHAO + 0.1, cz), Color = Color3.fromRGB(214, 180, 136), Material = Enum.Material.Ground }, m)
	-- borda de blocos de pedra, um pouco desiguais
	local sorteio = Random.new(11)
	for lado = 0, 3 do
		for i = -2, 2 do
			local cf = CFrame.new(cx, CHAO, cz) * CFrame.Angles(0, lado * math.pi / 2, 0) * CFrame.new(i * 1.68, 0.17 + sorteio:NextNumber(0, 0.05), 4.05)
			enfeite({ Name = "Borda", Size = Vector3.new(1.6, 0.36, sorteio:NextNumber(0.5, 0.62)), CFrame = cf * CFrame.Angles(0, sorteio:NextNumber(-0.03, 0.03), 0), Color = Color3.fromRGB(176, 168, 152), Material = Enum.Material.Limestone }, m)
		end
	end
	local chao = Vector3.new(cx, topo, cz - 0.9)
	local pedra = parte({ Name = "Barra", Shape = Enum.PartType.Ball, Size = Vector3.one * 1.8, Position = chao, Material = Enum.Material.Rock, CanCollide = false }, m)
	pedra:SetAttribute("Chao", chao)
	task.spawn(function()
		local ok, malha = pcall(function()
			return AssetService:CreateMeshPartAsync(MALHA_PEDRA)
		end)
		if not ok then
			warn(`[Academia] a malha da pedra não carregou, fica a esfera: {malha}`)
			return
		end
		malha.Name = "Rocha"
		malha.Anchored, malha.CanCollide, malha.CanQuery, malha.Massless = false, false, false, true
		malha.Size, malha.Color, malha.Material, malha.CFrame = pedra.Size, pedra.Color, pedra.Material, pedra.CFrame
		local solda = Instance.new("Weld")
		solda.Part0, solda.Part1 = pedra, malha
		solda.Parent = malha
		local lisa = pedra:GetAttribute("Estagio") == 4
		malha.Transparency = if lisa then 1 else 0
		malha.Parent = pedra
		pedra.Transparency = if lisa then 0 else 1
	end)
	local poste = enfeite({ Name = "PostePlaca", Size = Vector3.new(0.2, 2.6, 0.2), CFrame = CFrame.new(cx - 3.2, topo + 1.3, cz + 3.4), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	local placa = enfeite({ Name = "Placa", Size = Vector3.new(2.6, 0.7, 0.08), CFrame = CFrame.new(cx - 3.2, poste.Position.Y + 1.6, cz + 3.4), Color = CORES.ouro, Material = Enum.Material.Metal }, m)
	Pecas.texto(placa, Enum.NormalId.Back, "Pedra de Atlas", Color3.fromRGB(60, 35, 20))
	luminaria(m, Vector3.new(cx, CHAO + 11, cz))
	return {
		exercicio = "PedraAtlas",
		prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 1), "Pedra de Atlas"),
		barra = pedra,
		apoio = base,
		rack = CFrame.new(chao),
		pe = chao + Vector3.new(0, 0, 1.2), -- a animação acerta o passo pelo tamanho da pedra e do corpo
		olhar = Vector3.new(0, 0, -1),
	}
end

-- placa com o nome num poste de bronze, no canto de trás
local function placaDe(m: Model, cx: number, cz: number, nome: string)
	local poste = enfeite({ Name = "PostePlaca", Size = Vector3.new(0.2, 2.6, 0.2), CFrame = CFrame.new(cx, CHAO + 1.5, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	local placa = enfeite({ Name = "Placa", Size = Vector3.new(3, 0.7, 0.08), CFrame = CFrame.new(cx, poste.Position.Y + 1.6, cz), Color = CORES.ouro, Material = Enum.Material.Metal }, m)
	Pecas.texto(placa, Enum.NormalId.Back, nome, Color3.fromRGB(60, 35, 20))
end

-- piso de pedra com filete de ouro, onde ficam os equipamentos mitológicos
local function pisoMitico(m: Model, cx: number, cz: number, largura: number, fundo: number): Part
	enfeite({ Name = "Filete", Size = Vector3.new(largura + 0.5, 0.16, fundo + 0.5), CFrame = CFrame.new(cx, CHAO + 0.08, cz), Color = CORES.ouro, Material = Enum.Material.Metal }, m)
	return parte({ Name = "Plataforma", Size = Vector3.new(largura, 0.2, fundo), CFrame = CFrame.new(cx, CHAO + 0.1, cz), Color = Color3.fromRGB(96, 88, 84), Material = Enum.Material.Slate }, m)
end

-- ESCUDO DE ARES: a "Barra" é a barra de bronze atrás do escudo (onde as mãos seguram); o escudo inteiro é preso
-- nela e aumenta com o peso. Parado, fica em pé num pedestal de pedra.
local PEDESTAL_ESCUDO = 1
local function tamanhoDoEscudo(barra: BasePart, kg: number, escala: number)
	for _, filho in barra:GetChildren() do
		if filho.Name == "Escudo" then
			filho:Destroy()
		end
	end
	local r = Pesos.raioEscudo(kg) * escala
	local pe = barra:GetAttribute("Pe") :: Vector3
	local cf = CFrame.new(pe + Vector3.new(0, r, 0))
	barra.CFrame = cf
	barra:SetAttribute("Lugar", cf) -- a animação lê daqui
	local v = visual(VISUAL_ESCUDO, barra, 2)
	local brasa = if v.brilho then MT.Neon else MT.Metal
	local deitado = CFrame.Angles(0, math.pi / 2, 0) -- cilindro com o eixo no Z (de frente)
	local function disco(raio: number, grossura: number, z: number, cor: Color3, material: Enum.Material)
		presa(barra, { Name = "Escudo", Shape = Enum.PartType.Cylinder, Size = Vector3.new(grossura, raio * 2, raio * 2), Color = cor, Material = material }, CFrame.new(0, 0, z) * deitado)
	end
	disco(r, 0.16, -0.5, v.borda, Enum.Material.Metal)
	disco(r * 0.97, 0.2, -0.56, v.corpo, Enum.Material.Metal)
	disco(r * 0.84, 0.2, -0.61, v.campo, v.material)
	disco(r * 0.5, 0.2, -0.66, v.corpo, Enum.Material.Metal)
	disco(r * 0.42, 0.2, -0.7, v.borda, Enum.Material.Metal)
	presa(barra, { Name = "Escudo", Shape = Enum.PartType.Ball, Size = Vector3.one * r * 0.42, Color = v.detalhe, Material = brasa }, CFrame.new(0, 0, -0.76))
	-- raios de lança em volta do centro e cravos na borda
	for k = 0, v.raios - 1 do
		local giro = CFrame.Angles(0, 0, k * 2 * math.pi / v.raios)
		presa(barra, { Name = "Escudo", Size = Vector3.new(0.12 * r, r * 0.34, 0.1), Color = if v.brilho then v.borda else v.detalhe, Material = MT.Metal }, CFrame.new(0, 0, -0.7) * giro * CFrame.new(0, r * 0.65, 0))
		presa(barra, { Name = "Escudo", Size = Vector3.new(0.17 * r, 0.17 * r, 0.1), Color = v.detalhe, Material = brasa }, CFrame.new(0, 0, -0.7) * giro * CFrame.new(0, r * 0.76, 0) * CFrame.Angles(0, 0, math.pi / 4))
	end
	for k = 0, v.cravos - 1 do
		local giro = CFrame.Angles(0, 0, (k + 0.5) * 2 * math.pi / v.cravos)
		presa(barra, { Name = "Escudo", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.12 * r, Color = if v.brilho then CORES.ouro else v.detalhe, Material = Enum.Material.Metal }, CFrame.new(0, 0, -0.64) * giro * CFrame.new(0, r * 0.905, 0))
		if v.pontas and k % 2 == 0 then -- lâminas em volta da borda (viradas de quina, meio para fora)
			presa(barra, { Name = "Escudo", Size = Vector3.new(0.2 * r, 0.2 * r, 0.1), Color = v.corpo, Material = Enum.Material.Metal }, CFrame.new(0, 0, -0.53) * giro * CFrame.new(0, r * 0.99, 0) * CFrame.Angles(0, 0, math.pi / 4))
		end
	end
	-- os braços de ferro que prendem a barra no escudo (por fora das mãos e no meio)
	for _, x in { -1, 0, 1 } do
		presa(barra, { Name = "Escudo", Size = Vector3.new(0.14, 0.16, 0.5), Color = v.borda, Material = Enum.Material.Metal }, CFrame.new(x * (barra.Size.X / 2 - 0.08), 0, -0.24))
	end
end

local function construirEscudo(mapa: Model, nome: string, cx: number, cz: number): Estacao
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = mapa
	local topo = CHAO + 0.2
	local base = pisoMitico(m, cx, cz, 8, 8)
	local zEscudo = cz - 1.6
	local pedra = Color3.fromRGB(196, 184, 162)
	parte({ Name = "Pedestal", Size = Vector3.new(2.6, PEDESTAL_ESCUDO, 1.1), CFrame = CFrame.new(cx, topo + PEDESTAL_ESCUDO / 2, zEscudo - 0.55), Color = pedra, Material = Enum.Material.Limestone }, m)
	for _, s in { -1, 1 } do -- os calços que não deixam ele rolar
		enfeite({ Name = "Calco", Size = Vector3.new(0.5, 0.5, 1), CFrame = CFrame.new(cx + s * 1.05, topo + PEDESTAL_ESCUDO + 0.12, zEscudo - 0.55) * CFrame.Angles(0, 0, s * 0.6), Color = pedra, Material = Enum.Material.Limestone }, m)
	end
	-- duas lanças fincadas, uma de cada lado do escudo: a marca do deus da guerra
	for _, s in { -1, 1 } do
		local lanca = CFrame.new(cx + s * 3.3, topo + 3.4, zEscudo - 0.9) * CFrame.Angles(0, 0, -s * math.rad(6))
		enfeite({ Name = "Lanca", Shape = Enum.PartType.Cylinder, Size = Vector3.new(7, 0.16, 0.16), CFrame = lanca * Pecas.VERTICAL, Color = CORES.madeiraEscura, Material = Enum.Material.Wood }, m)
		enfeite({ Name = "Ponta", Size = Vector3.new(0.34, 0.34, 0.08), CFrame = lanca * CFrame.new(0, 3.6, 0) * CFrame.Angles(0, 0, math.pi / 4), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	end
	local barra = parte({ Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.4, 0.24, 0.24), CFrame = CFrame.new(cx, topo + 3, zEscudo), Color = CORES.metal, Material = Enum.Material.Metal, CanCollide = false }, m)
	barra:SetAttribute("Pe", Vector3.new(cx, topo + PEDESTAL_ESCUDO, zEscudo))
	placaDe(m, cx - 3.3, cz + 3.3, "Escudo de Ares")
	luminaria(m, Vector3.new(cx, CHAO + 11, cz))
	return {
		exercicio = "EscudoAres",
		prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 1), "Escudo de Ares"),
		barra = barra,
		apoio = base,
		rack = barra.CFrame,
		pe = Vector3.new(cx, topo, zEscudo + 1.35),
		olhar = Vector3.new(0, 0, -1),
	}
end

-- COLUNA DE HÉRCULES: uma coluna dórica deitada; no meio, o eixo de bronze onde as mãos seguram. Os tambores de
-- cada lado ficam mais compridos com o peso (o raio não muda: ela descansa sempre na mesma altura).
local RAIO_COLUNA, INICIO_COLUNA = 0.95, 2.15
local function tamboresDaColuna(barra: BasePart, kg: number)
	for _, filho in barra:GetChildren() do
		if filho.Name == "Tambor" then
			filho:Destroy()
		end
	end
	local c = Pesos.tamborColuna(kg)
	barra.Size = Vector3.new((INICIO_COLUNA + c) * 2 - 0.3, barra.Size.Y, barra.Size.Z)
	local v = visual(VISUAL_COLUNA, barra, 2)
	for _, lado in { -1, 1 } do
		local function cil(x: number, comprimento: number, raio: number, cor: Color3, material: Enum.Material)
			presa(barra, { Name = "Tambor", Shape = Enum.PartType.Cylinder, Size = Vector3.new(comprimento, raio * 2, raio * 2), Color = cor, Material = material }, CFrame.new(lado * x, 0, 0))
		end
		cil(INICIO_COLUNA + 0.09, 0.18, RAIO_COLUNA * 0.98, v.anel, if v.brilho then MT.Neon else MT.Metal)
		cil(INICIO_COLUNA + 0.18 + (c - 0.5) / 2, c - 0.5, RAIO_COLUNA * 0.86, v.fuste, v.material)
		-- caneluras: réguas em volta do fuste
		for k = 0, 11 do
			presa(barra, { Name = "Tambor", Size = Vector3.new(c - 0.52, 0.14, 0.2), Color = v.sulco, Material = v.materialSulco, CastShadow = false },
				CFrame.new(lado * (INICIO_COLUNA + 0.18 + (c - 0.5) / 2), 0, 0) * CFrame.Angles(k * math.pi / 6, 0, 0) * CFrame.new(0, RAIO_COLUNA * 0.84, 0))
		end
		-- capitel de um lado, base do outro
		cil(INICIO_COLUNA + c - 0.22, 0.2, RAIO_COLUNA * 0.94, v.capitel, v.material)
		presa(barra, { Name = "Tambor", Size = Vector3.new(0.24, RAIO_COLUNA * 1.42, RAIO_COLUNA * 1.42), Color = v.capitel, Material = v.material }, CFrame.new(lado * (INICIO_COLUNA + c - 0.02), 0, 0) * CFrame.Angles(math.pi / 4, 0, 0))
	end
end

local function construirColuna(mapa: Model, nome: string, cx: number, cz: number): Estacao
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = mapa
	local topo = CHAO + 0.2
	local base = pisoMitico(m, cx, cz, 12, 8)
	local zBarra = cz - 0.4
	for _, s in { -1, 1 } do -- berço de areia onde os tambores batem
		enfeite({ Name = "Berco", Size = Vector3.new(3.7, 0.05, 2.6), CFrame = CFrame.new(cx + s * 3.9, topo + 0.02, zBarra), Color = Color3.fromRGB(206, 172, 120), Material = Enum.Material.Sand }, m)
	end
	for _, s in { -1, 1 } do -- as colunas partidas de onde ela veio
		for k, h in { 2.6, 1.5 } do
			enfeite({ Name = "Ruina", Shape = Enum.PartType.Cylinder, Size = Vector3.new(h, 1.5, 1.5), CFrame = CFrame.new(cx + s * (3.4 + k * 1), topo + h / 2, cz - 3.2 + k * 0.2) * CFrame.Angles(0, 0, s * 0.03) * Pecas.VERTICAL, Color = Color3.fromRGB(226, 214, 192), Material = Enum.Material.Marble, CanCollide = true }, m)
		end
	end
	local barra = parte({ Name = "Barra", Shape = Enum.PartType.Cylinder, Size = Vector3.new(7, 0.28, 0.28), CFrame = CFrame.new(cx, topo + RAIO_COLUNA, zBarra), Color = CORES.metal, Material = Enum.Material.Metal, CanCollide = false }, m)
	barra:SetAttribute("Coluna", true)
	placaDe(m, cx - 5.2, cz + 3.3, "Coluna de Hércules")
	luminaria(m, Vector3.new(cx, CHAO + 11, cz))
	return {
		exercicio = "ColunaHercules",
		prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 1), "Coluna de Hércules"),
		barra = barra,
		apoio = base,
		rack = barra.CFrame,
		pe = Vector3.new(cx, topo, zBarra + 0.35),
		olhar = Vector3.new(0, 0, -1),
	}
end

-- Aparelho de competição: igual ao do salão, montado só para a prova (quem monta também apaga: o modelo é
-- estacao.prompt.Parent.Parent). "sobe" = altura do piso em relação ao do templo.
function Academia.montarProva(exercicio: string, nome: string, cx: number, cz: number, sobe: number?): Estacao
	local mapa = Workspace:FindFirstChild("Academia") :: Model
	local e: Estacao
	if exercicio == "Supino" then
		e = construirSupino(mapa, nome, cx, cz)
	elseif exercicio == "Agachamento" then
		e = construirAgachamento(mapa, nome, cx, cz)
	elseif exercicio == "PedraAtlas" then
		e = construirPedra(mapa, nome, cx, cz)
	elseif exercicio == "EscudoAres" then
		e = construirEscudo(mapa, nome, cx, cz)
	elseif exercicio == "ColunaHercules" then
		e = construirColuna(mapa, nome, cx, cz)
	else
		e = construirPlataforma(mapa, nome, exercicio, exercicio, cx, cz)
	end
	e.prompt.Enabled = false
	local dy = Vector3.new(0, sobe or 0, 0)
	if dy.Y ~= 0 then
		local m = mapa:FindFirstChild(nome) :: Model
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Anchored then
				p.CFrame += dy
			end
		end
		for _, atributo in { "Pe", "Chao" } do
			local v = e.barra:GetAttribute(atributo)
			if typeof(v) == "Vector3" then
				e.barra:SetAttribute(atributo, v + dy)
			elseif typeof(v) == "number" then
				e.barra:SetAttribute(atributo, v + dy.Y)
			end
		end
		local lugar = e.barra:GetAttribute("Lugar")
		if typeof(lugar) == "CFrame" then
			e.barra:SetAttribute("Lugar", lugar + dy)
		end
		if e.rack then
			e.rack += dy
		end
		if e.pe then
			e.pe += dy
		end
	end
	return e
end

function Academia.construir(): { Estacao }
	local antigo = Workspace:FindFirstChild("Academia")
	if antigo then
		antigo:Destroy()
	end
	-- Tira os outros pontos de nascimento (o SpawnLocation padrão do Roblox fica no meio do piso e
	-- mostra a estrela dele no chão); assim todo mundo começa na esplanada, de frente para o templo.
	for _, objeto in Workspace:GetDescendants() do
		if objeto:IsA("SpawnLocation") then
			objeto:Destroy()
		end
	end

	local mapa = Instance.new("Model")
	mapa.Name = "Academia"
	Templo.construir(mapa)
	Ambiente.construir(mapa)
	Decoracao.construir(mapa)
	Jardins.construir(mapa)
	Atmosfera.construir(mapa)
	-- ALA OESTE (pesos livres): fileiras olhando para o norte, com a passagem para o pátio livre no meio (z -20 a 20).
	-- Aparelho repetido ganha um número no nome (o modelo tem que ser único: a animação acha as peças pelo nome).
	local estacoes = {
		construirAgachamento(mapa, "Agachamento", -71, -94),
		construirAgachamento(mapa, "Agachamento2", -56.5, -94),
		construirAgachamento(mapa, "Agachamento3", -42, -94),
		-- desenvolvimento em pé com barra: racks iguais aos do agachamento, logo atrás deles
		construirAgachamento(mapa, "DesenvolvimentoBarra", -71, -78, "DesenvolvimentoBarra", "Desenvolvimento com barra"),
		construirAgachamento(mapa, "DesenvolvimentoBarra2", -56.5, -78, "DesenvolvimentoBarra", "Desenvolvimento com barra"),
		construirSupino(mapa, "Supino", -71, -60),
		construirSupino(mapa, "Supino2", -56.5, -60),
		construirSupino(mapa, "Supino3", -42, -60),
		construirRoscaBarra(mapa, "RoscaBarra", -72, -42),
		construirRoscaBarra(mapa, "RoscaBarra2", -62.5, -42),
		construirScott(mapa, "RoscaScott", -52.5, -42),
		construirScott(mapa, "RoscaScott2", -42, -42),
		-- o supino de ouro no pedestal da abside, no fim do tapete
		construirSupino(mapa, "SupinoDourado", 0, -(D + 2), Ambiente.pedestal(mapa, Vector3.new(0, CHAO, -(D + 2.5))), true),
		-- PÁTIO: levantamento terra, arremesso e os tatames do abdominal, ao ar livre
		construirPlataforma(mapa, "LevantamentoTerra", "LevantamentoTerra", "Levantamento terra", -110, -38),
		construirPlataforma(mapa, "LevantamentoTerra2", "LevantamentoTerra", "Levantamento terra", -124, -38),
		construirPlataforma(mapa, "Arremesso", "Arremesso", "Arremesso", -110, 38),
		construirPlataforma(mapa, "Arremesso2", "Arremesso", "Arremesso", -124, 38),
		construirTatame(mapa, "AbdominalSolo", -182, -38),
		construirTatame(mapa, "AbdominalSolo2", -192, -38),
		-- COMPLEXO DOS HERÓIS: uma estação por família, lado a lado (a arquitetura em volta: Herois.luau)
		construirEscudo(mapa, "EscudoAres", FAMILIAS.EscudoAres.lugar.X, FAMILIAS.EscudoAres.lugar.Z),
		construirColuna(mapa, "ColunaHercules", FAMILIAS.ColunaHercules.lugar.X, FAMILIAS.ColunaHercules.lugar.Z),
		construirPedra(mapa, "PedraAtlas", FAMILIAS.PedraAtlas.lugar.X, FAMILIAS.PedraAtlas.lugar.Z),
		-- ALA LESTE, parte sul: remadas
		construirPlataforma(mapa, "RemadaCurvada", "RemadaCurvada", "Remada curvada", 47, 36),
		construirPlataforma(mapa, "RemadaCurvada2", "RemadaCurvada", "Remada curvada", 63, 36),
	}
	table.insert(estacoes, construirMaquina(mapa, "RemadaMaquina", "RemadaMaquina", "Remada na máquina", 47, 60))
	table.insert(estacoes, construirMaquina(mapa, "RemadaMaquina2", "RemadaMaquina", "Remada na máquina", 63, 60))
	-- ALA LESTE, parte norte: as máquinas de pilha em quatro fileiras de três
	local maquinas = {
		{ "Puxada", "Puxada alta" },
		{ "Desenvolvimento", "Desenvolvimento" },
		{ "TricepsPolia", "Tríceps na polia" },
		{ "MesaFlexora", "Mesa flexora" },
		{ "Abdominal", "Abdominal" },
		{ "Panturrilha", "Panturrilha em pé" },
	}
	for jogo = 1, 2 do
		for i, info in maquinas do
			local nome = if jogo == 1 then info[1] else info[1] .. jogo
			local fileira = (jogo - 1) * 2 + (i - 1) // 3
			table.insert(estacoes, construirMaquina(mapa, nome, info[1], info[2], 41 + 14.5 * ((i - 1) % 3), -92 + fileira * 19))
		end
	end
	for _, z in { -82, -44 } do
		luminaria(mapa, Vector3.new(55, CHAO + 13, z), 22)
	end
	-- MIRANTE: as esteiras de frente para as montanhas, sete de cada lado da abside
	-- (o modelo fica direto na Academia, com nome único: a animação acha a lona pelo nome)
	local k = 0
	for _, lado in { -1, 1 } do
		for i = 0, 6 do
			k += 1
			local cf = CFrame.new(lado * (30 + i * 9.5), CHAO, -140)
			local m, lona, base = Ambiente.esteira(mapa, "Esteira" .. k, cf, k)
			table.insert(estacoes, {
				exercicio = "Corrida",
				prompt = criarPrompt(m, (cf * CFrame.new(0, 3, 1)).Position, "Esteira"),
				barra = lona,
				apoio = base,
				rack = lona.CFrame,
				pe = (cf * CFrame.new(0, 0, 0.6)).Position,
				continuo = true,
			})
		end
	end
	-- ala oeste, parte sul: o rack de halteres ao longo da parede (de frente para +X) e os bancos na frente dele,
	-- em fila (14 studs entre eles)
	construirRackHalteres(mapa, CFrame.new(-(W - 5), 0, 63) * CFrame.Angles(0, math.pi / 2, 0))
	for i, z in { 42, 56, 70, 84 } do
		construirBanco(mapa, -56, z, if i == 1 then nil else "BancoAjustavel" .. i)
	end
	for _, estacao in estacoes do
		if FAMILIAS[estacao.exercicio] then
			Academia.vestir(estacao, 1)
			estacao.prompt.ActionText = "Escolher versão"
			local m = estacao.prompt.Parent and estacao.prompt.Parent.Parent
			for _, nome in { "PostePlaca", "Placa" } do -- aqui o nome vai gravado no pedestal da estátua
				local p = m and m:FindFirstChild(nome)
				if p then
					p:Destroy()
				end
			end
		else
			Academia.mostrarPeso(estacao)
		end
	end
	Herois.construir(mapa)
	mapa.Parent = Workspace
	return estacoes
end

-- põe na estação a versão n da família (1 a 4, src/shared/Estagios.luau)
function Academia.vestir(estacao: Estacao, n: number)
	estacao.estagio = n
	estacao.barra:SetAttribute("Estagio", n)
	Academia.mostrarPeso(estacao)
end

-- Mostra o peso no aparelho: anilhas na barra (a lista de um lado, ou montada para chegar em "kg"), o tamanho dos
-- halteres ou o pino na pilha. Sem "kg", volta para o peso de quando ninguém está usando.
function Academia.mostrarPeso(estacao: Estacao, kg: number?, lista: { number }?, escala: number?)
	local config = Pesos.EXERCICIOS[estacao.exercicio]
	local m = estacao.barra.Parent
	if not config or not m or estacao.kgFixo or estacao.continuo then
		return -- esteira: a velocidade aparece no painel do jogador
	end
	local e = if estacao.estagio then FAMILIAS[estacao.exercicio].estagios[estacao.estagio] else nil
	local total = kg or (if e then math.clamp(config.padrao, e.minimo, e.maximo) else config.padrao)
	local pilha = m:FindFirstChild("Pilha")
	local pesoBarra = estacao.barra:GetAttribute("PesoBarra")
	if estacao.barra:GetAttribute("Chao") then
		tamanhoDaPedra(estacao.barra, total, escala or 1) -- a pedra acompanha o tamanho de quem levanta
	elseif estacao.barra:GetAttribute("Pe") then
		tamanhoDoEscudo(estacao.barra, total, escala or 1)
	elseif estacao.barra:GetAttribute("Coluna") then
		tamboresDaColuna(estacao.barra, total)
	elseif estacao.barra:GetAttribute("PlacasPeito") then
		placasPeito(estacao.barra, total)
	elseif typeof(pesoBarra) == "number" then
		anilhas(estacao.barra, lista or Pesos.montar((total - pesoBarra) / 2))
	elseif pilha then
		local placa = pilha:FindFirstChild("Placa" .. math.clamp(math.round(total / config.passo), 1, 15))
		local pino = m:FindFirstChild("Pino")
		if placa and placa:IsA("BasePart") and pino and pino:IsA("BasePart") then
			pino.CFrame = placa.CFrame * CFrame.new(0, 0, -0.5) * CFrame.Angles(0, math.pi / 2, 0) -- espetado na frente da placa
		end
	else
		for _, nome in { "Barra", "BarraEsquerda" } do
			local h = m:FindFirstChild(nome)
			if h and h:IsA("BasePart") then
				cabecas(h, total)
			end
		end
	end
end

return Academia
