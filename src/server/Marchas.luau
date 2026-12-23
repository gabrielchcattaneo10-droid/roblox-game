--!strict
-- MARCHA no servidor: liga os cliques (OlimpoSinal "marcha", -1 ou 1) ao motor de src/shared/Marcha.luau, prende o
-- atleta no caminho e publica o andamento em atributos do jogador (toda tela anima todos por eles):
--   Marcha = "percurso:raia", MarchaDist, MarchaPassos, MarchaFolego, MarchaTeto, MarchaCaido.
-- O cliente nunca diz a distância: só manda o pé.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Motor = require(Shared:WaitForChild("Marcha"))
local Escadaria = require(Shared:WaitForChild("Escadaria"))
local Olimpo = require(script.Parent:WaitForChild("Olimpo"))
local Pecas = require(script.Parent:WaitForChild("Pecas"))

local Marchas = {}

local PASSOS_POR_SEGUNDO = 9 -- mais rápido que isso não é gente

type Uso = {
	player: Player, estado: Motor.Estado, percurso: string, raia: number, trechos: { Motor.Trecho }, valendo: boolean,
	ultimoSinal: number, carga: Instance?, publicou: number,
}
local usos: { [Player]: Uso } = {}

local function raizDe(player: Player): (BasePart?, Humanoid?)
	local c = player.Character
	local raiz = c and c:FindFirstChild("HumanoidRootPart")
	return if raiz and raiz:IsA("BasePart") then raiz else nil, if c then c:FindFirstChildOfClass("Humanoid") else nil
end

local function lugar(uso: Uso): CFrame?
	local raiz, humanoid = raizDe(uso.player)
	if not raiz or not humanoid then
		return nil
	end
	return Escadaria.caminho(uso.percurso, uso.raia, uso.estado.dist) * CFrame.new(0, humanoid.HipHeight + raiz.Size.Y / 2 + 0.05, 0)
end

-- a carga nas costas: "mundo" (a esfera de Atlas, igual para todos) ou "canga" (travessa com dois blocos)
local function criarCarga(player: Player, tipo: string): Instance?
	local personagem = player.Character
	local tronco = personagem and personagem:FindFirstChild("UpperTorso")
	if not personagem or not tronco or not tronco:IsA("BasePart") then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "CargaMarcha"
	local function peca(nome: string, tamanho: Vector3, cf: CFrame, cor: Color3, material: Enum.Material, forma: Enum.PartType?): Part
		local p = Pecas.parte({ Name = nome, Size = tamanho, CFrame = tronco.CFrame * cf, Color = cor, Material = material, Shape = forma or Enum.PartType.Block,
			Anchored = false, CanCollide = false, CanQuery = false, CanTouch = false, Massless = true }, m)
		local solda = Instance.new("Weld")
		solda.Part0 = tronco
		solda.Part1 = p
		solda.C0 = cf
		solda.Parent = p
		return p
	end
	local marmore, ouro = Color3.fromRGB(226, 216, 196), Pecas.CORES.ouro
	if tipo == "mundo" then
		-- em cima das costas, atrás da cabeça; o tamanho não muda com o corpo (é o mesmo mundo para todos)
		local centro = CFrame.new(0, tronco.Size.Y / 2 + 1.05, tronco.Size.Z / 2 + 0.75)
		peca("Mundo", Vector3.one * 3, centro, marmore, Enum.Material.Marble, Enum.PartType.Ball)
		for _, giro in { CFrame.Angles(0, 0, 0.4), CFrame.Angles(math.pi / 2, 0, 0.4), CFrame.Angles(0, math.pi / 2, 0.4) } do
			peca("Faixa", Vector3.new(0.16, 3.08, 3.08), centro * giro, ouro, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	else
		local y = tronco.Size.Y / 2 + 0.05
		local z = tronco.Size.Z / 2 + 0.15
		peca("Travessa", Vector3.new(6.4, 0.42, 0.42), CFrame.new(0, y, z), Color3.fromRGB(96, 64, 40), Enum.Material.Wood, Enum.PartType.Cylinder)
		for _, s in { -1, 1 } do
			peca("Corrente", Vector3.new(0.14, 1.7, 0.14), CFrame.new(s * 2.9, y - 0.9, z), Pecas.CORES.metal, Enum.Material.Metal)
			peca("Bloco", Vector3.new(1.3, 1.3, 1.5), CFrame.new(s * 2.9, y - 2.2, z), marmore, Enum.Material.Limestone)
			peca("Aro", Vector3.new(1.36, 0.2, 1.56), CFrame.new(s * 2.9, y - 2.2, z), ouro, Enum.Material.Metal)
		end
	end
	m.Parent = personagem
	return m
end

function Marchas.comecar(player: Player, percurso: string, raia: number, trechos: { Motor.Trecho }, carga: string)
	Marchas.parar(player)
	local uso: Uso = { player = player, estado = Motor.nova(os.clock()), percurso = percurso, raia = raia, trechos = trechos, valendo = false,
		ultimoSinal = 0, carga = criarCarga(player, carga), publicou = 0 }
	usos[player] = uso
	local raiz = raizDe(player)
	local cf = lugar(uso)
	if raiz and cf then
		raiz.Anchored = true
		raiz.CFrame = cf
	end
	player:SetAttribute("MarchaDist", 0)
	player:SetAttribute("MarchaPassos", 0)
	player:SetAttribute("MarchaFolego", 100)
	player:SetAttribute("MarchaTeto", 100)
	player:SetAttribute("MarchaCaido", false)
	player:SetAttribute("Marcha", `{percurso}:{raia}`)
end

-- libera (ou trava) os passos
function Marchas.valer(player: Player, valendo: boolean)
	local uso = usos[player]
	if uso then
		uso.valendo = valendo
		uso.estado.ultimo = os.clock()
	end
end

function Marchas.estado(player: Player): Motor.Estado?
	local uso = usos[player]
	return if uso then uso.estado else nil
end

function Marchas.parar(player: Player)
	local uso = usos[player]
	if not uso then
		return
	end
	usos[player] = nil
	if uso.carga then
		uso.carga:Destroy()
	end
	for _, nome in { "Marcha", "MarchaDist", "MarchaPassos", "MarchaFolego", "MarchaTeto", "MarchaCaido" } do
		player:SetAttribute(nome, nil)
	end
	local raiz = raizDe(player)
	if raiz then
		raiz.Anchored = false
	end
end

-- o rival anda sozinho, com o mesmo motor: "nivel.marcha" = { segundos entre passos, fôlego em que para, fôlego em que
-- volta a andar }. O erro do nível vira passos fora do ritmo (que custam mais fôlego).
function Marchas.piloto(bot: any, nivel: any, ritmo: number)
	local uso = usos[bot]
	if not uso then
		return
	end
	task.spawn(function()
		local rng = Random.new()
		local intervalo, para, volta = nivel.marcha[1] * ritmo, nivel.marcha[2], nivel.marcha[3]
		local lado, descansando = 1, false
		while usos[bot] == uso do
			local e = uso.estado
			local agora = os.clock()
			if agora < e.caidoAte then
				task.wait(0.1)
				continue
			end
			if e.folego < para then
				descansando = true
			elseif e.folego >= math.min(volta, e.teto * 0.9) then
				descansando = false
			end
			if descansando or not uso.valendo then
				task.wait(0.1)
				continue
			end
			Motor.passo(e, lado, agora, uso.trechos)
			lado = -lado
			task.wait(intervalo * (if rng:NextNumber() < nivel.erro then rng:NextNumber(0.6, 0.85) else rng:NextNumber(0.95, 1.15)))
		end
	end)
end

Olimpo.aoSinal("marcha", function(player: Player, lado: any)
	local uso = usos[player]
	local agora = os.clock()
	if not uso or not uso.valendo or (lado ~= 1 and lado ~= -1) or agora - uso.ultimoSinal < 1 / PASSOS_POR_SEGUNDO then
		return
	end
	uso.ultimoSinal = agora
	Motor.passo(uso.estado, lado, agora, uso.trechos)
end)

RunService.Heartbeat:Connect(function(dt: number)
	local agora = os.clock()
	for player, uso in usos do
		if uso.valendo then
			Motor.tempo(uso.estado, dt, agora, uso.trechos)
		end
		if agora - uso.publicou > 0.1 then
			uso.publicou = agora
			local e = uso.estado
			player:SetAttribute("MarchaDist", math.floor(e.dist * 100) / 100)
			player:SetAttribute("MarchaPassos", e.passos)
			player:SetAttribute("MarchaFolego", math.floor(math.max(e.folego, 0)))
			player:SetAttribute("MarchaTeto", math.floor(e.teto))
			player:SetAttribute("MarchaCaido", agora < e.caidoAte)
			local raiz = raizDe(player)
			local cf = lugar(uso)
			if raiz and cf then
				raiz.CFrame = cf
			end
		end
	end
end)

game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
	Marchas.parar(player)
end)

return Marchas
