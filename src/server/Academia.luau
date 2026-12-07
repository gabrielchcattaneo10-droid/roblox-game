--!strict
-- Constrói a academia (mapa inicial) quando o servidor liga.
-- Tudo é feito com peças simples; dá para trocar por modelos melhores depois.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Academia = {}

export type Estacao = {
	exercicio: string, -- chave em Musculos.EXERCICIOS
	prompt: ProximityPrompt,
	barra: BasePart, -- peça que sobe e desce quando o jogador treina
}

local CHAO = 1 -- altura do piso

local CORES = {
	piso = Color3.fromRGB(38, 38, 44),
	parede = Color3.fromRGB(225, 225, 220),
	faixa = Color3.fromRGB(220, 50, 50),
	metal = Color3.fromRGB(70, 70, 78),
	cromado = Color3.fromRGB(190, 190, 198),
	estofado = Color3.fromRGB(25, 25, 28),
	anilha = Color3.fromRGB(20, 20, 22),
	madeira = Color3.fromRGB(150, 105, 65),
}

local function parte(props: { [string]: any }, pai: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for chave, valor in props do
		(p :: any)[chave] = valor
	end
	p.Parent = pai
	return p
end

-- Barra com anilhas nas pontas (deitada no eixo X).
local function barraComAnilhas(pai: Instance, centro: Vector3, comprimento: number, raioAnilha: number): Part
	local barra = parte({
		Name = "Barra",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(comprimento, 0.25, 0.25),
		CFrame = CFrame.new(centro),
		Color = CORES.cromado,
		Material = Enum.Material.Metal,
	}, pai)
	for _, lado in { -1, 1 } do
		for i = 0, 1 do
			local x = lado * (comprimento / 2 - 0.5 - i * 0.35)
			local anilha = parte({
				Name = "Anilha",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.3, raioAnilha * 2 - i * 0.6, raioAnilha * 2 - i * 0.6),
				CFrame = CFrame.new(centro + Vector3.new(x, 0, 0)),
				Color = CORES.anilha,
				Anchored = false,
				CanCollide = false,
				Massless = true,
			}, pai)
			local solda = Instance.new("WeldConstraint")
			solda.Part0 = barra
			solda.Part1 = anilha
			solda.Parent = anilha
		end
	end
	return barra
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

local function construirSala(mapa: Model)
	-- Piso emborrachado
	parte({ Name = "Piso", Size = Vector3.new(94, 1, 74), CFrame = CFrame.new(0, CHAO - 0.5, 0), Color = CORES.piso, Material = Enum.Material.Rubber }, mapa)

	-- Paredes
	local altura = 18
	local yParede = CHAO + altura / 2
	parte({ Name = "ParedeFundo", Size = Vector3.new(94, altura, 2), CFrame = CFrame.new(0, yParede, -36), Color = CORES.parede }, mapa)
	parte({ Name = "ParedeEsquerda", Size = Vector3.new(2, altura, 74), CFrame = CFrame.new(-46, yParede, 0), Color = CORES.parede }, mapa)
	parte({ Name = "ParedeDireita", Size = Vector3.new(2, altura, 74), CFrame = CFrame.new(46, yParede, 0), Color = CORES.parede }, mapa)
	parte({ Name = "ParedeFrenteEsq", Size = Vector3.new(40, altura, 2), CFrame = CFrame.new(-27, yParede, 36), Color = CORES.parede }, mapa)
	parte({ Name = "ParedeFrenteDir", Size = Vector3.new(40, altura, 2), CFrame = CFrame.new(27, yParede, 36), Color = CORES.parede }, mapa)
	parte({ Name = "SobrePorta", Size = Vector3.new(14, 6, 2), CFrame = CFrame.new(0, CHAO + 15, 36), Color = CORES.parede }, mapa)

	-- Faixa vermelha nas paredes
	parte({ Name = "FaixaFundo", Size = Vector3.new(90, 1, 0.2), CFrame = CFrame.new(0, CHAO + 15.5, -34.9), Color = CORES.faixa }, mapa)
	parte({ Name = "FaixaEsq", Size = Vector3.new(0.2, 1, 70), CFrame = CFrame.new(-44.9, CHAO + 15.5, 0), Color = CORES.faixa }, mapa)
	parte({ Name = "FaixaDir", Size = Vector3.new(0.2, 1, 70), CFrame = CFrame.new(44.9, CHAO + 15.5, 0), Color = CORES.faixa }, mapa)

	-- Espelho grande na parede do fundo
	parte({
		Name = "Espelho",
		Size = Vector3.new(80, 10, 0.2),
		CFrame = CFrame.new(0, CHAO + 8, -34.85),
		Color = Color3.fromRGB(200, 215, 225),
		Material = Enum.Material.Glass,
		Reflectance = 0.6,
		Transparency = 0.1,
	}, mapa)

	-- Teto com luzes
	parte({ Name = "Teto", Size = Vector3.new(94, 1, 74), CFrame = CFrame.new(0, CHAO + altura + 0.5, 0), Color = CORES.parede }, mapa)
	-- Só algumas luminárias no teto, com luz quente e suave
	for _, x in { -20, 20 } do
		for _, z in { -16, 14 } do
			local luz = parte({
				Name = "Luminaria",
				Size = Vector3.new(8, 0.25, 1.5),
				CFrame = CFrame.new(x, CHAO + altura - 0.15, z),
				Color = Color3.fromRGB(255, 244, 220),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
			}, mapa)
			local luzDeCima = Instance.new("SurfaceLight")
			luzDeCima.Face = Enum.NormalId.Bottom
			luzDeCima.Angle = 110
			luzDeCima.Range = 24
			luzDeCima.Brightness = 1.4
			luzDeCima.Color = Color3.fromRGB(255, 236, 205)
			luzDeCima.Shadows = true
			luzDeCima.Parent = luz
		end
	end

	-- Ambiente mais escuro e equilibrado (sem luz estourada)
	Lighting.Brightness = 1
	Lighting.Ambient = Color3.fromRGB(38, 38, 44)
	Lighting.OutdoorAmbient = Color3.fromRGB(55, 55, 62)
	Lighting.ExposureCompensation = -0.2
	Lighting.EnvironmentDiffuseScale = 0.3
	Lighting.EnvironmentSpecularScale = 0.3
	for _, efeito in Lighting:GetChildren() do
		if efeito:IsA("BloomEffect") then
			efeito.Intensity = 0.3
			efeito.Threshold = 1.5
		end
	end

	-- Placa na entrada (lado de fora)
	local placa = parte({ Name = "Placa", Size = Vector3.new(24, 4, 0.5), CFrame = CFrame.new(0, CHAO + 21, 37.3), Color = CORES.anilha }, mapa)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- lado virado para fora (+Z)
	gui.PixelsPerStud = 40
	gui.Parent = placa
	local texto = Instance.new("TextLabel")
	texto.Size = UDim2.fromScale(1, 1)
	texto.BackgroundTransparency = 1
	texto.Text = "ACADEMIA"
	texto.TextScaled = true
	texto.Font = Enum.Font.GothamBlack
	texto.TextColor3 = CORES.faixa
	texto.Parent = gui

	-- Recepção perto da entrada
	parte({ Name = "Balcao", Size = Vector3.new(10, 3.5, 3), CFrame = CFrame.new(-30, CHAO + 1.75, 28), Color = CORES.madeira, Material = Enum.Material.Wood }, mapa)

	-- Esteiras (decoração) na parede esquerda
	for i = 0, 3 do
		local z = -12 + i * 7
		parte({ Name = "EsteiraBase", Size = Vector3.new(7, 0.6, 3), CFrame = CFrame.new(-39, CHAO + 0.3, z), Color = CORES.estofado }, mapa)
		parte({ Name = "EsteiraPainel", Size = Vector3.new(0.4, 4.2, 3), CFrame = CFrame.new(-42.3, CHAO + 2.1, z), Color = CORES.metal, Material = Enum.Material.Metal }, mapa)
	end

	-- Ponto de nascimento na entrada
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Entrada"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 0.4, 6)
	spawn.CFrame = CFrame.new(0, CHAO + 0.2, 28)
	spawn.Color = CORES.faixa
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = mapa
end


-- Placa com o nome do aparelho
local function placa(pai: Instance, posicao: Vector3, texto: string)
	local p = parte({ Name = "PlacaNome", Size = Vector3.new(6, 1.2, 0.2), CFrame = CFrame.new(posicao), Color = CORES.anilha }, pai)
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.PixelsPerStud = 50
		gui.Parent = p
		local rotulo = Instance.new("TextLabel")
		rotulo.Size = UDim2.fromScale(1, 1)
		rotulo.BackgroundTransparency = 1
		rotulo.Text = texto
		rotulo.TextScaled = true
		rotulo.Font = Enum.Font.GothamBold
		rotulo.TextColor3 = Color3.new(1, 1, 1)
		rotulo.Parent = gui
	end
end

-- Máquina com pilha de pesos (usada por vários exercícios)
local function construirMaquina(mapa: Model, exercicio: string, titulo: string, cx: number, cz: number, cor: Color3): Estacao
	local m = Instance.new("Model")
	m.Name = exercicio
	m.Parent = mapa
	for _, dx in { -2.2, 2.2 } do
		parte({ Name = "Coluna", Size = Vector3.new(0.5, 8, 0.5), CFrame = CFrame.new(cx + dx, CHAO + 4, cz - 1.5), Color = cor, Material = Enum.Material.Metal }, m)
	end
	parte({ Name = "Trave", Size = Vector3.new(4.9, 0.5, 0.5), CFrame = CFrame.new(cx, CHAO + 8.2, cz - 1.5), Color = cor, Material = Enum.Material.Metal }, m)
	for _, dx in { -0.6, 0.6 } do
		parte({ Name = "Guia", Size = Vector3.new(0.15, 7.6, 0.15), CFrame = CFrame.new(cx + dx, CHAO + 4, cz - 1.5), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
	end
	-- pilha de pesos parada + bloco de cima que sobe
	parte({ Name = "Pilha", Size = Vector3.new(1.8, 2.2, 0.9), CFrame = CFrame.new(cx, CHAO + 1.1, cz - 1.5), Color = CORES.anilha, Material = Enum.Material.Metal }, m)
	local topo = parte({ Name = "PesoTopo", Size = Vector3.new(1.8, 0.6, 0.9), CFrame = CFrame.new(cx, CHAO + 2.55, cz - 1.5), Color = CORES.anilha, Material = Enum.Material.Metal }, m)
	-- banco
	parte({ Name = "Assento", Size = Vector3.new(2.2, 0.6, 2.2), CFrame = CFrame.new(cx, CHAO + 1.8, cz + 1.5), Color = CORES.estofado, Material = Enum.Material.Fabric }, m)
	parte({ Name = "PeAssento", Size = Vector3.new(0.5, 1.5, 0.5), CFrame = CFrame.new(cx, CHAO + 0.75, cz + 1.5), Color = cor, Material = Enum.Material.Metal }, m)
	parte({ Name = "Base", Size = Vector3.new(5.4, 0.3, 5), CFrame = CFrame.new(cx, CHAO + 0.15, cz), Color = cor, Material = Enum.Material.Metal }, m)
	placa(m, Vector3.new(cx, CHAO + 9.3, cz - 1.5), titulo)
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 1.5), titulo)
	return { exercicio = exercicio, prompt = prompt, barra = topo }
end

local function construirSupino(mapa: Model): Estacao
	local m = Instance.new("Model")
	m.Name = "Supino"
	m.Parent = mapa
	local cx, cz = -22, -20
	parte({ Name = "Banco", Size = Vector3.new(2, 0.6, 6), CFrame = CFrame.new(cx, CHAO + 1.6, cz), Color = CORES.estofado, Material = Enum.Material.Fabric }, m)
	for _, dz in { -2.4, 2.4 } do
		parte({ Name = "PeBanco", Size = Vector3.new(1.6, 1.3, 0.4), CFrame = CFrame.new(cx, CHAO + 0.65, cz + dz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	for _, dx in { -2.6, 2.6 } do
		parte({ Name = "Suporte", Size = Vector3.new(0.4, 5, 0.4), CFrame = CFrame.new(cx + dx, CHAO + 2.5, cz - 2.6), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	local barra = barraComAnilhas(m, Vector3.new(cx, CHAO + 4.3, cz - 2.6), 9, 1.3)
	placa(m, Vector3.new(cx, CHAO + 7, cz - 2.6), "Supino")
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 1), "Supino")
	return { exercicio = "Supino", prompt = prompt, barra = barra }
end

local function construirRosca(mapa: Model): Estacao
	local m = Instance.new("Model")
	m.Name = "RoscaHalteres"
	m.Parent = mapa
	local cx, cz = 0, -30
	-- Prateleira
	parte({ Name = "Prateleira", Size = Vector3.new(14, 0.4, 2.4), CFrame = CFrame.new(cx, CHAO + 2.8, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	for _, dx in { -6.6, 6.6 } do
		parte({ Name = "PeRack", Size = Vector3.new(0.4, 2.8, 2.4), CFrame = CFrame.new(cx + dx, CHAO + 1.4, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	-- Halteres na prateleira (decoração)
	for i = -2, 2 do
		local x = cx + i * 2.6
		parte({ Name = "Pegada", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.4, 0.25, 0.25), CFrame = CFrame.new(x, CHAO + 3.4, cz), Color = CORES.cromado, Material = Enum.Material.Metal }, m)
		for _, dx in { -0.75, 0.75 } do
			parte({ Name = "Cabeca", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 0.9, 0.9), CFrame = CFrame.new(x + dx, CHAO + 3.4, cz), Color = CORES.anilha }, m)
		end
	end
	-- Banco para rosca e o halter que se mexe
	parte({ Name = "BancoRosca", Size = Vector3.new(4, 1.6, 2), CFrame = CFrame.new(cx, CHAO + 0.8, cz + 6), Color = CORES.estofado, Material = Enum.Material.Fabric }, m)
	parte({ Name = "Pedestal", Size = Vector3.new(0.6, 3, 0.6), CFrame = CFrame.new(cx, CHAO + 1.5, cz + 3.6), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	local halter = barraComAnilhas(m, Vector3.new(cx, CHAO + 3.4, cz + 3.6), 2.4, 0.6)
	placa(m, Vector3.new(cx, CHAO + 6, cz + 0.5), "Rosca com halteres")
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz + 6), "Rosca com halteres")
	return { exercicio = "Rosca", prompt = prompt, barra = halter }
end

local function construirAgachamento(mapa: Model): Estacao
	local m = Instance.new("Model")
	m.Name = "Agachamento"
	m.Parent = mapa
	local cx, cz = 22, -20
	parte({ Name = "Plataforma", Size = Vector3.new(9, 0.2, 7), CFrame = CFrame.new(cx, CHAO + 0.1, cz), Color = CORES.madeira, Material = Enum.Material.Wood }, m)
	for _, dx in { -3.2, 3.2 } do
		for _, dz in { -2.4, 2.4 } do
			parte({ Name = "Coluna", Size = Vector3.new(0.5, 9, 0.5), CFrame = CFrame.new(cx + dx, CHAO + 4.7, cz + dz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
		end
		parte({ Name = "TraveLado", Size = Vector3.new(0.5, 0.5, 5.3), CFrame = CFrame.new(cx + dx, CHAO + 9.2, cz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	for _, dz in { -2.4, 2.4 } do
		parte({ Name = "TraveTopo", Size = Vector3.new(6.9, 0.5, 0.5), CFrame = CFrame.new(cx, CHAO + 9.2, cz + dz), Color = CORES.metal, Material = Enum.Material.Metal }, m)
	end
	local barra = barraComAnilhas(m, Vector3.new(cx, CHAO + 5.2, cz - 1.6), 9.5, 1.5)
	placa(m, Vector3.new(cx, CHAO + 10.3, cz - 2.4), "Agachamento")
	local prompt = criarPrompt(m, Vector3.new(cx, CHAO + 3, cz), "Agachamento")
	return { exercicio = "Agachamento", prompt = prompt, barra = barra }
end

function Academia.construir(): { Estacao }
	local antigo = Workspace:FindFirstChild("Academia")
	if antigo then
		antigo:Destroy()
	end
	-- Desliga outros pontos de nascimento para todo mundo começar na academia.
	for _, objeto in Workspace:GetDescendants() do
		if objeto:IsA("SpawnLocation") then
			objeto.Enabled = false
		end
	end

	local mapa = Instance.new("Model")
	mapa.Name = "Academia"
	construirSala(mapa)
	local estacoes = {
		construirSupino(mapa),
		construirRosca(mapa),
		construirAgachamento(mapa),
		construirMaquina(mapa, "Puxada", "Puxada alta", -24, 2, Color3.fromRGB(155, 81, 224)),
		construirMaquina(mapa, "Desenvolvimento", "Desenvolvimento", -8, 2, Color3.fromRGB(242, 153, 74)),
		construirMaquina(mapa, "TricepsPolia", "Tríceps na polia", 8, 2, Color3.fromRGB(242, 201, 76)),
		construirMaquina(mapa, "MesaFlexora", "Mesa flexora", 24, 2, Color3.fromRGB(86, 204, 242)),
		construirMaquina(mapa, "Abdominal", "Abdominal", -12, 15, Color3.fromRGB(111, 207, 151)),
		construirMaquina(mapa, "Panturrilha", "Panturrilha em pé", 12, 15, Color3.fromRGB(47, 128, 237)),
	}
	mapa.Parent = Workspace
	return estacoes
end

return Academia
