--!strict
-- VISUAIS no corpo (catálogo: src/shared/Visuais.luau): tanga, rastro, halo e asas. Só aparência. RemoteFunction
-- "VisualAcao": "usar", id (de novo o mesmo = tirar). As malhas das asas e do halo vêm de ServerStorage.ModelosVisuais
-- (assets/premium/visuais.glb, feito por tools/premium/asas_halo.py).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Visuais"))
local Acessorios = require(script.Parent:WaitForChild("Acessorios"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Economia = require(script.Parent:WaitForChild("Economia"))
local Efeitos = require(script.Parent:WaitForChild("Efeitos"))
local Entrega = require(script.Parent:WaitForChild("Entrega"))

local Visuais = {}

local acao = Instance.new("RemoteFunction")
acao.Name = "VisualAcao"
acao.Parent = ReplicatedStorage

-- lado: 1 direita, -1 esquerda (as asas batem na dobradiça do ombro: src/client/asas.client.luau)
type Malha = { nome: string, centro: Vector3, cor: Color3, material: Enum.Material, reflexo: number?, lado: number? }
-- centros de tools/premium/asas_halo.py (+Z = costas); a malha importada vem girada 180 graus
local OURO = Color3.fromRGB(230, 180, 70)
local MALHAS: { [string]: { Malha } } = {
	AsasNike = {},
	HaloSolar = {
		{ nome = "Halo_Ouro", centro = Vector3.new(0, 0, -0.0135), cor = OURO, material = Enum.Material.Metal, reflexo = 0.15 },
		{ nome = "Halo_Luz", centro = Vector3.new(0, 0, -0.021), cor = Color3.fromRGB(255, 214, 120), material = Enum.Material.Neon },
	},
}

for lado, letra in { [1] = "D", [-1] = "E" } do
	for _, m in {
		{ nome = "Asas_Pena_", centro = Vector3.new(1.4682 * lado, 0.0681, 0.3643), cor = Color3.fromRGB(240, 230, 208), material = Enum.Material.SmoothPlastic, lado = lado },
		{ nome = "Asas_Pena2_", centro = Vector3.new(1.1191 * lado, 0.4367, 0.3332), cor = Color3.fromRGB(252, 246, 232), material = Enum.Material.SmoothPlastic, lado = lado },
		{ nome = "Asas_Ouro_", centro = Vector3.new(1.4033 * lado, 0.1543, 0.3234), cor = OURO, material = Enum.Material.Metal, reflexo = 0.15, lado = lado },
	} :: { Malha } do
		m.nome ..= letra
		table.insert(MALHAS.AsasNike, m)
	end
end
local OMBRO = Vector3.new(0.16, 0, 0) -- a dobradiça da asa direita (o começo do BRACO em asas_halo.py)

local avisou = false
local function prender(pasta: Instance, id: string, alvo: BasePart, lugar: CFrame, escala: number)
	local modelos = ServerStorage:FindFirstChild("ModelosVisuais")
	for _, m in MALHAS[id] do
		local base = modelos and modelos:FindFirstChild(m.nome, true)
		if not base or not base:IsA("MeshPart") then
			if not avisou then
				avisou = true
				warn(`[Visuais] malha {m.nome} não está em ServerStorage.ModelosVisuais (importe assets/premium/visuais.glb lá)`)
			end
			continue
		end
		local p = base:Clone()
		p:ClearAllChildren()
		p.Size = base.Size * escala
		p.Color, p.Material, p.Reflectance = m.cor, m.material, m.reflexo or 0
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
		local solda = Instance.new("Weld")
		solda.Part0, solda.Part1 = alvo, p
		solda.Name = "Prender"
		local dobra = OMBRO * (m.lado or 0) * escala
		local resto = CFrame.new(m.centro * escala - dobra) * CFrame.Angles(0, math.pi, 0)
		solda.C0 = lugar * CFrame.new(dobra) * resto
		if m.lado then
			solda:SetAttribute("Dobra", lugar * CFrame.new(dobra))
			solda:SetAttribute("Resto", resto)
			p:SetAttribute("Lado", m.lado)
		end
		solda.Parent = p
		p.Parent = pasta
	end
end

local function rastro(pasta: Instance, raiz: BasePart, cores: { Color3 }, escala: number)
	for _, lado in { -1, 1 } do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Name, b.Name = "RastroCima", "RastroBaixo"
		a.Position = Vector3.new(lado * 0.7, -0.2, 0.4) * escala
		b.Position = Vector3.new(lado * 0.7, -0.9, 0.4) * escala
		local t = Instance.new("Trail")
		t.Attachment0, t.Attachment1 = a, b
		t.Color = ColorSequence.new(cores[1], cores[2])
		t.Transparency = NumberSequence.new(0.25, 1)
		t.WidthScale = NumberSequence.new(1, 0.1)
		t.Lifetime, t.MinLength, t.LightEmission, t.FaceCamera = 0.7, 0.1, 0.6, false
		a.Parent, b.Parent, t.Parent = raiz, raiz, pasta
	end
end

-- monta de novo tudo o que ele usa, medido no corpo de agora (chamado também quando o corpo cresce: Economia.vestir)
local function montar(player: Player, personagem: Model)
	local velha = personagem:FindFirstChild("Visuais")
	if velha then
		velha:Destroy()
	end
	local perfil = Dados.obter(player)
	local raiz = personagem:FindFirstChild("HumanoidRootPart")
	local tronco, cabeca = personagem:FindFirstChild("UpperTorso"), personagem:FindFirstChild("Head")
	if not perfil or not raiz or not tronco or not cabeca or not raiz:IsA("BasePart") or not tronco:IsA("BasePart") or not cabeca:IsA("BasePart") then
		return
	end
	for _, a in raiz:GetChildren() do
		if a.Name == "RastroCima" or a.Name == "RastroBaixo" then
			a:Destroy()
		end
	end
	local tem = Efeitos.visuais(player)
	local pasta = Instance.new("Model")
	pasta.Name = "Visuais"
	local escala = personagem:GetScale()
	local function costas(alturas: { number }): number
		local maior = tronco.Size.Z / 2
		for _, y in alturas do
			local o = tronco.CFrame * CFrame.new(0, y * tronco.Size.Y, 0)
			maior = math.max(maior, Acessorios.superficie(personagem, tronco, o.Position, -o.LookVector))
		end
		return maior
	end
	for _, id in perfil.visual do
		local v = Config.POR_ID[id]
		if not v or not tem[id] then
			continue
		elseif v.lugar == "Rastro" and v.cores then
			rastro(pasta, raiz, v.cores, escala)
		elseif v.lugar == "Halo" then
			prender(pasta, id, cabeca, CFrame.new(0, cabeca.Size.Y * 0.1, cabeca.Size.Z / 2 + 0.35 * escala), escala)
		elseif v.lugar == "Asas" then
			prender(pasta, id, tronco, CFrame.new(0, tronco.Size.Y * 0.08, costas({ 0.3, 0.1, -0.1 }) - 0.05 * escala), escala * 0.95)
		end
	end
	pasta.Parent = personagem
end
Economia.vestirVisuais = montar

function Visuais.vestir(player: Player)
	local perfil = Dados.obter(player)
	if not perfil then
		return
	end
	local tanga = perfil.visual.Tanga
	player:SetAttribute("Roupa", if tanga and Efeitos.visuais(player)[tanga] then tanga else nil) -- (nil = a branca)
	Economia.vestir(player)
end

acao.OnServerInvoke = function(player: Player, tipo: unknown, id: unknown): (boolean, string?)
	local perfil = Dados.obter(player)
	local v = if tipo == "usar" and typeof(id) == "string" then Config.POR_ID[id] else nil
	if not perfil or not v then
		return false, nil
	elseif not Efeitos.visuais(player)[v.id] then
		return false, "Você não tem esse visual"
	end
	perfil.visual[v.lugar] = if perfil.visual[v.lugar] == v.id then nil else v.id
	Entrega.publicar(player)
	Visuais.vestir(player)
	Dados.salvarEmBreve(player)
	return true, nil
end

return Visuais
