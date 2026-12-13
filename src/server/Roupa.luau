--!strict
-- ROUPA PADRÃO: veste a tanga grega (src/shared/Roupas.luau) no personagem. As malhas (pano, barra e cinto) vêm de
-- ServerStorage > ModelosRoupas (Import 3D de assets/tanga.glb, feito por tools/roupas/tanga.py) e ficam presas
-- numa RootPart com os ossos, soldada no LowerTorso, no Model "Roupa" do personagem. O pano e a barra têm ossos; quem balança é o cliente
-- (src/client/tanga.client.luau).
-- Quando o corpo cresce (músculos, altura), a tanga é medida de novo e esticada para caber: chamado pela
-- Economia.vestir junto com os acessórios.

local ServerStorage = game:GetService("ServerStorage")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Roupas = require(Shared:WaitForChild("Roupas"))
local Malhas = require(Shared:WaitForChild("TangaMalhas"))
local Acessorios = require(script.Parent:WaitForChild("Acessorios"))

local Roupa = {}

local avisou = false

local function modelo(nome: string): BasePart?
	local pasta = ServerStorage:FindFirstChild("ModelosRoupas")
	local m = pasta and pasta:FindFirstChild(nome, true)
	if m and m:IsA("BasePart") then
		return m
	end
	if not avisou then
		avisou = true
		warn(`[Roupa] malha {nome} não está em ServerStorage.ModelosRoupas (importe assets/tanga.glb lá)`)
	end
	return nil
end

local function parte(personagem: Model, nome: string): BasePart?
	local p = personagem:FindFirstChild(nome)
	return if p and p:IsA("BasePart") then p else nil
end

-- quanto esticar a tanga em cada eixo: a altura acompanha o LowerTorso; a largura e a profundidade, o que estiver
-- debaixo do pano (quadril, coxas e os músculos deles), medido do centro para fora. O segundo valor é quanto o
-- centro anda para trás (Z): glúteo grande empurra só a parte de trás, a frente continua junto da barriga.
local function escala(personagem: Model, quadril: BasePart): (Vector3, number)
	local base = Malhas.quadril
	local sx, sy, sz = quadril.Size.X / base.X, quadril.Size.Y / base.Y, quadril.Size.Z / base.Z
	local partes = { quadril }
	for _, nome in { "RightUpperLeg", "LeftUpperLeg" } do
		local p = parte(personagem, nome)
		if p then
			table.insert(partes, p)
		end
	end
	local mx, frente, tras = 0, 0, 0
	for _, y in { 0.15, -0.1, -0.35, -0.6, -0.85 } do
		local o = quadril.CFrame * CFrame.new(0, y * sy, 0)
		for _, p in partes do
			mx = math.max(mx, Acessorios.superficie(personagem, p, o.Position, o.RightVector))
			mx = math.max(mx, Acessorios.superficie(personagem, p, o.Position, -o.RightVector))
		end
		for _, x in { -0.4, 0, 0.4 } do
			local oz = quadril.CFrame * CFrame.new(x * sx, y * sy, 0)
			for _, p in partes do
				frente = math.max(frente, Acessorios.superficie(personagem, p, oz.Position, oz.LookVector))
				tras = math.max(tras, Acessorios.superficie(personagem, p, oz.Position, -oz.LookVector))
			end
		end
	end
	local fundo = math.max(sz, (frente + tras) / 2 / Malhas.corpo.Z)
	return Vector3.new(math.max(sx, mx / Malhas.corpo.X), sy, fundo), (tras - frente) / 2
end

local function pintar(peca: BasePart, nome: string, estilo: Roupas.Estilo)
	if nome == "Tanga_Pano" then
		peca.Color, peca.Material = estilo.pano, estilo.materialPano
	elseif nome == "Tanga_Barra" then
		peca.Color, peca.Material = estilo.barra, estilo.materialBarra
	else
		peca.Color, peca.Material = estilo.cinto, estilo.materialCinto
	end
end

-- posição de um osso (espaço do LowerTorso) no espaço da RootPart do Import 3D: girada 180° no Y
local function girar(v: Vector3): Vector3
	return Vector3.new(-v.X, v.Y, -v.Z)
end

local POSICAO_OSSO: { [string]: Vector3 } = {}
for _, o in Malhas.ossos do
	POSICAO_OSSO[o.nome] = o.posicao
end

-- O Import 3D monta um rig: RootPart (com os ossos) e as malhas presas nela com Motor6D. Os ossos dele vêm
-- bagunçados (os dois jogos iguais do .glb viram uma hierarquia só, torta), então a RootPart é copiada SEM eles e
-- os ossos são feitos aqui, com as posições de TangaMalhas. O Pano e a Barra deformam pelos ossos da RootPart
-- (mesmo Model e presos nela), pelo nome.
local function montar(quadril: BasePart): Model?
	local base = modelo("RootPart")
	if not base then
		return nil
	end
	local rig = Instance.new("Model")
	rig.Name = "Roupa"
	local raiz = base:Clone()
	raiz:ClearAllChildren()
	raiz.Name = "RootPart"
	raiz.Transparency = 1
	raiz.Size = Vector3.one * 0.2
	raiz.Anchored = false
	raiz.CanCollide, raiz.CanTouch, raiz.CanQuery, raiz.Massless = false, false, false, true
	local presa = Instance.new("Weld")
	presa.Name = "Prender"
	presa.Part0 = quadril
	presa.Part1 = raiz
	presa.Parent = raiz
	raiz.Parent = rig
	local ossos: { [string]: Bone } = {}
	for _, o in Malhas.ossos do
		local b = Instance.new("Bone")
		b.Name = o.nome
		b.Parent = if o.pai then ossos[o.pai] else raiz
		ossos[o.nome] = b
	end
	for _, def in Malhas.pecas do
		local m = modelo(def.nome)
		if not m then
			continue
		end
		local junta = m:FindFirstChildWhichIsA("JointInstance") :: JointInstance?
		local p = m:Clone()
		for _, j in p:GetChildren() do
			if j:IsA("JointInstance") or j:IsA("Bone") then
				j:Destroy()
			end
		end
		p.Name = def.nome
		p.Anchored = false
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
		p:SetAttribute("TamanhoBase", m.Size)
		p:SetAttribute("CentroBase", if junta then junta.C0.Position else girar(def.centro))
		local solda = Instance.new("Weld")
		solda.Name = "Prender"
		solda.Part0 = raiz
		solda.Part1 = p
		solda.Parent = p
		p.Parent = rig
	end
	return rig
end

-- veste (ou ajusta, se já está vestida) a tanga do estilo "id" (nil = Roupas.PADRAO)
function Roupa.vestir(personagem: Model, id: string?)
	local quadril = parte(personagem, "LowerTorso")
	if not quadril then
		return
	end
	local estilo = Roupas.estilo(id)
	local rig = personagem:FindFirstChild("Roupa")
	if not rig then
		rig = montar(quadril)
		if not rig then
			return
		end
		-- o Humanoid troca o LowerTorso por um novo quando reescala o corpo (logo depois de nascer, inclusive):
		-- a solda ficaria no velho e a tanga cairia do mapa. Veste de novo no novo.
		personagem.ChildAdded:Connect(function(filho)
			if filho.Name == "LowerTorso" and rig and rig.Parent == personagem then
				task.defer(function()
					local estiloAtual = rig and rig:GetAttribute("Estilo")
					Roupa.vestir(personagem, if typeof(estiloAtual) == "string" then estiloAtual else nil)
				end)
			end
		end)
	end
	local s, atras = escala(personagem, quadril)
	local raiz = rig:FindFirstChild("RootPart") :: BasePart
	-- a RootPart fica no centro do LowerTorso (o glúteo empurra o centro para trás), girada como o Import 3D deixa
	local presa = raiz:FindFirstChild("Prender") :: Weld
	presa.Part0 = quadril
	presa.C0 = CFrame.new(0, 0, atras) * CFrame.Angles(0, math.pi, 0)
	for _, d in raiz:GetDescendants() do
		if d:IsA("Bone") then
			local o = POSICAO_OSSO[d.Name]
			local pai = d.Parent
			local relativo = if pai and pai:IsA("Bone") then o - POSICAO_OSSO[pai.Name] else o
			d.CFrame = CFrame.new(girar(relativo) * s)
		end
	end
	for _, p in rig:GetChildren() do
		if p:IsA("MeshPart") then
			pintar(p, p.Name, estilo)
			p.Size = (p:GetAttribute("TamanhoBase") :: Vector3) * s
			local solda = p:FindFirstChild("Prender") :: Weld
			solda.C0 = CFrame.new((p:GetAttribute("CentroBase") :: Vector3) * s)
		end
	end
	rig:SetAttribute("Estilo", estilo.id)
	rig:SetAttribute("Escala", s) -- o cliente acha a bainha e o tamanho do corpo com ela (src/client/tanga.client.luau)
	rig.Parent = personagem
end

return Roupa
