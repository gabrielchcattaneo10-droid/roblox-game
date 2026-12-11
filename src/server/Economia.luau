--!strict
-- DINHEIRO, MISSÕES, LOJA E ACESSÓRIOS (servidor: só aqui o dinheiro e os itens mudam).
-- A tela lê os atributos do jogador: Dinheiro, Itens ("a,b"), Equipados ("lugar=item,..."), Rodada e
-- Missoes ("3,10,0,0,25": o quanto já fez de cada missão da rodada).
-- Missões: src/shared/Missoes.luau. Catálogo: src/shared/Loja.luau.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Loja = require(Shared:WaitForChild("Loja"))
local Missoes = require(Shared:WaitForChild("Missoes"))
local Dados = require(script.Parent:WaitForChild("Dados"))

local Economia = {}

-- aviso no canto da tela (src/client/interface.client.luau)
local notificar = Instance.new("RemoteEvent")
notificar.Name = "Notificar"
notificar.Parent = ReplicatedStorage

-- loja: comprar / equipar / tirar / comprar com Robux
local acaoLoja = Instance.new("RemoteFunction")
acaoLoja.Name = "AcaoLoja"
acaoLoja.Parent = ReplicatedStorage

-- abrir a loja na tela do jogador (a recepcionista e o supino de ouro trancado)
local abrirLoja = Instance.new("RemoteEvent")
abrirLoja.Name = "AbrirLoja"
abrirLoja.Parent = ReplicatedStorage

type Progresso = { rodada: number, feitas: { number } }
local progresso: { [Player]: Progresso } = {}

function Economia.notificar(player: Player, texto: string, cor: Color3?)
	notificar:FireClient(player, texto, cor)
end

function Economia.abrirLoja(player: Player, categoria: string?)
	abrirLoja:FireClient(player, categoria)
end

local function publicar(player: Player)
	local perfil = Dados.obter(player)
	if not perfil then
		return
	end
	player:SetAttribute("Dinheiro", perfil.dinheiro)
	local itens = {}
	for id in perfil.itens do
		table.insert(itens, id)
	end
	player:SetAttribute("Itens", table.concat(itens, ","))
	local equipados = {}
	for lugar, id in perfil.equipados do
		table.insert(equipados, `{lugar}={id}`)
	end
	player:SetAttribute("Equipados", table.concat(equipados, ","))
	local p = progresso[player]
	if p then
		player:SetAttribute("Rodada", p.rodada)
		player:SetAttribute("Missoes", table.concat(p.feitas, ","))
	end
end

-- pontos de regen de estamina dos acessórios equipados (soma dos "regen" do catálogo)
function Economia.regen(player: Player): number
	local perfil = Dados.obter(player)
	local total = 0
	for _, id in (if perfil then perfil.equipados else {}) do
		local item = Loja.POR_ID[id]
		total += if item and item.regen then item.regen else 0
	end
	return total
end

function Economia.tem(player: Player, id: string): boolean
	local perfil = Dados.obter(player)
	return perfil ~= nil and perfil.itens[id] == true
end

function Economia.darDinheiro(player: Player, valor: number)
	local perfil = Dados.obter(player)
	if perfil then
		perfil.dinheiro += math.floor(valor)
		publicar(player)
	end
end

local function rodadaAtual(): number
	return Missoes.rodada(Workspace:GetServerTimeNow())
end

local function novaRodada(player: Player)
	progresso[player] = { rodada = rodadaAtual(), feitas = table.create(Missoes.POR_VEZ, 0) }
	publicar(player)
end

-- cada repetição que conta (main.server): avança as missões desse aparelho e paga as que terminam
function Economia.aoRepetir(player: Player, exercicio: string)
	local p = progresso[player]
	if not p then
		return
	end
	if p.rodada ~= rodadaAtual() then
		novaRodada(player)
		p = progresso[player]
	end
	for i, missao in Missoes.daRodada(p.rodada) do
		if missao.exercicio == exercicio and p.feitas[i] < missao.alvo then
			p.feitas[i] += 1
			if p.feitas[i] == missao.alvo then
				Economia.darDinheiro(player, missao.recompensa)
				Economia.notificar(player, `Missão completa! +$ {Loja.formatar(missao.recompensa)}`, Color3.fromRGB(110, 210, 110))
			end
		end
	end
	publicar(player)
end

-- ACESSÓRIOS: peças presas no corpo (no tamanho da parte de agora; refeitas quando o corpo cresce)
local function peca(pai: Instance, parte: BasePart, props: { [string]: any }, offset: CFrame)
	local p = Instance.new("Part")
	p.Name = "Acessorio"
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.CFrame = parte.CFrame * offset
	local solda = Instance.new("Weld")
	solda.Part0 = parte
	solda.Part1 = p
	solda.C0 = offset
	solda.Parent = p
	p.Parent = pai
end

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- cilindro (eixo X) em pé

local MONTAR: { [string]: (Model, Instance, Color3) -> () } = {
	FaixaCabeca = function(personagem, pasta, cor)
		local cabeca = personagem:FindFirstChild("Head") :: BasePart
		local s = cabeca.Size
		peca(pasta, cabeca, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(s.Y * 0.16, s.X * 1.06, s.X * 1.06), Color = cor, Material = Enum.Material.Fabric }, CFrame.new(0, s.Y * 0.22, 0) * VERTICAL)
		peca(pasta, cabeca, { Size = Vector3.new(0.1, 0.35, 0.12), Color = cor, Material = Enum.Material.Fabric }, CFrame.new(0, s.Y * 0.12, s.Z * 0.56) * CFrame.Angles(0.3, 0, 0.25))
	end,
	CoroaLouros = function(personagem, pasta, cor)
		local cabeca = personagem:FindFirstChild("Head") :: BasePart
		local s = cabeca.Size
		local r = s.X * 0.55
		peca(pasta, cabeca, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.06, r * 2, r * 2), Color = cor, Material = Enum.Material.Metal }, CFrame.new(0, s.Y * 0.36, 0) * VERTICAL)
		for i = 0, 13 do
			local a = (i + 0.5) / 14 * math.pi * 2
			if math.abs(math.cos(a) + 1) > 0.15 then -- abre na testa
				peca(pasta, cabeca, { Size = Vector3.new(0.07, 0.16, 0.3), Color = cor, Material = Enum.Material.Metal },
					CFrame.new(math.sin(a) * r, s.Y * 0.38, -math.cos(a) * r) * CFrame.Angles(0, -a, 0) * CFrame.Angles(0.5, 0, 0))
			end
		end
	end,
	Munhequeiras = function(personagem, pasta, cor)
		for _, lado in { "Right", "Left" } do
			local mao = personagem:FindFirstChild(lado .. "Hand") :: BasePart?
			if mao then
				local s = mao.Size
				peca(pasta, mao, { Shape = Enum.PartType.Cylinder, Size = Vector3.new(s.Y * 0.28, s.X * 1.05, s.Z * 1.05), Color = cor, Material = Enum.Material.Fabric }, CFrame.new(0, s.Y * 0.38, 0) * VERTICAL)
			end
		end
	end,
	Toalha = function(personagem, pasta, cor)
		local tronco = personagem:FindFirstChild("UpperTorso") :: BasePart
		local s = tronco.Size
		local material = Enum.Material.Fabric
		-- dobrada em cima do ombro esquerdo, uma ponta caindo na frente e outra atrás
		peca(pasta, tronco, { Size = Vector3.new(s.X * 0.32, 0.12, s.Z * 1.12), Color = cor, Material = material }, CFrame.new(-s.X * 0.3, s.Y * 0.5, 0))
		peca(pasta, tronco, { Size = Vector3.new(s.X * 0.3, s.Y * 0.42, 0.1), Color = cor, Material = material }, CFrame.new(-s.X * 0.3, s.Y * 0.3, -s.Z * 0.58))
		peca(pasta, tronco, { Size = Vector3.new(s.X * 0.3, s.Y * 0.32, 0.1), Color = cor, Material = material }, CFrame.new(-s.X * 0.3, s.Y * 0.35, s.Z * 0.58))
	end,
	CintoCouro = function(personagem, pasta, cor)
		local quadril = personagem:FindFirstChild("LowerTorso") :: BasePart
		local s = quadril.Size
		peca(pasta, quadril, { Size = Vector3.new(s.X * 1.04, s.Y * 0.7, s.Z * 1.08), Color = cor, Material = Enum.Material.Leather }, CFrame.new(0, s.Y * 0.05, 0))
		peca(pasta, quadril, { Size = Vector3.new(s.X * 0.22, s.Y * 0.5, 0.08), Color = Color3.fromRGB(214, 170, 60), Material = Enum.Material.Metal }, CFrame.new(0, s.Y * 0.05, -s.Z * 0.56))
	end,
}

-- veste os acessórios equipados (de novo, do zero) no personagem de agora
function Economia.vestir(player: Player)
	local personagem = player.Character
	local perfil = Dados.obter(player)
	if not personagem or not perfil then
		return
	end
	local antiga = personagem:FindFirstChild("Acessorios")
	if antiga then
		antiga:Destroy()
	end
	local pasta = Instance.new("Folder")
	pasta.Name = "Acessorios"
	for _, id in perfil.equipados do
		local item = Loja.POR_ID[id]
		local montar = MONTAR[id]
		if item and montar then
			local ok, erro = pcall(montar, personagem, pasta, item.cor)
			if not ok then
				warn("[Economia] acessório", id, erro)
			end
		end
	end
	pasta.Parent = personagem
end

local function dar(player: Player, id: string)
	local perfil = Dados.obter(player)
	if perfil and not perfil.itens[id] then
		perfil.itens[id] = true
		publicar(player)
	end
end

-- O que a tela pede. Devolve (deu certo, mensagem).
acaoLoja.OnServerInvoke = function(player: Player, acao: unknown, id: unknown): (boolean, string)
	local perfil = Dados.obter(player)
	local item = if typeof(id) == "string" then Loja.POR_ID[id] else nil
	if not perfil or not item or typeof(acao) ~= "string" then
		return false, "Item inválido"
	end
	if acao == "comprar" then
		if perfil.itens[item.id] then
			return false, "Você já tem"
		end
		local preco = item.preco
		if not preco then
			return false, "Só com Robux"
		end
		if perfil.dinheiro < preco then
			return false, `Faltam $ {Loja.formatar(preco - perfil.dinheiro)}`
		end
		perfil.dinheiro -= preco
		perfil.itens[item.id] = true
		if item.lugar then
			perfil.equipados[item.lugar] = item.id
			Economia.vestir(player)
		end
		publicar(player)
		return true, `Comprou: {item.nome}`
	elseif acao == "robux" then
		if perfil.itens[item.id] then
			return false, "Você já tem"
		end
		if not item.passe or item.passe == 0 then
			return false, "Compra com Robux ainda não disponível"
		end
		MarketplaceService:PromptGamePassPurchase(player, item.passe)
		return true, ""
	elseif acao == "equipar" or acao == "tirar" then
		if not perfil.itens[item.id] or not item.lugar then
			return false, "Você não tem esse acessório"
		end
		perfil.equipados[item.lugar] = if acao == "equipar" then item.id else nil
		Economia.vestir(player)
		publicar(player)
		return true, ""
	end
	return false, "Ação inválida"
end

-- compra de Game Pass terminou: entrega o item
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passe: number, comprou: boolean)
	if not comprou then
		return
	end
	for _, item in Loja.ITENS do
		if item.passe == passe then
			dar(player, item.id)
			Economia.notificar(player, `Comprou: {item.nome}`, item.cor)
		end
	end
end)

-- perfil carregado (main.server): publica, confere os Game Pass já comprados e começa as missões
function Economia.carregou(player: Player)
	novaRodada(player)
	for _, item in Loja.ITENS do
		if item.passe and item.passe ~= 0 then
			task.spawn(function()
				local ok, tem = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, item.passe)
				if ok and tem then
					dar(player, item.id)
				end
			end)
		end
	end
	Economia.vestir(player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	progresso[player] = nil
end)

-- RECEPCIONISTA: atrás do balcão (ponto "LugarRecepcionista", src/server/Ambiente.luau), de túnica branca com
-- faixa dourada; o prompt dela abre a loja.
task.spawn(function()
	local lugar: BasePart?
	for _ = 1, 60 do
		local achado = Workspace:FindFirstChild("LugarRecepcionista", true)
		if achado and achado:IsA("BasePart") then
			lugar = achado
			break
		end
		task.wait(0.5)
	end
	if not lugar then
		warn("[Economia] sem lugar para a recepcionista")
		return
	end
	local visual = Instance.new("HumanoidDescription")
	local pele = Color3.fromRGB(214, 160, 120)
	visual.HeadColor, visual.LeftArmColor, visual.RightArmColor = pele, pele, pele
	visual.LeftLegColor, visual.RightLegColor = pele, pele
	visual.TorsoColor = Color3.fromRGB(246, 240, 228)
	local ok, npc = pcall(Players.CreateHumanoidModelFromDescription, Players, visual, Enum.HumanoidRigType.R15)
	if not ok or not npc then
		warn("[Economia] recepcionista:", npc)
		return
	end
	npc.Name = "Recepcionista"
	local humanoid = npc:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = "Recepcionista"
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local raiz = npc:FindFirstChild("HumanoidRootPart") :: BasePart
	raiz.Anchored = true
	-- túnica: peças nas pernas e no quadril, faixa dourada na cintura
	local quadril = npc:FindFirstChild("LowerTorso") :: BasePart
	npc:ScaleTo(1.3) -- o balcão é alto: do tamanho padrão ela some atrás dele
	npc:PivotTo(lugar.CFrame * CFrame.new(0, humanoid.HipHeight + raiz.Size.Y / 2 - 0.5, 0))
	local s = quadril.Size
	peca(npc, quadril, { Size = Vector3.new(s.X * 1.15, s.Y * 3.6, s.Z * 1.25), Color = Color3.fromRGB(246, 240, 228), Material = Enum.Material.Fabric }, CFrame.new(0, -s.Y * 1.4, 0))
	peca(npc, quadril, { Size = Vector3.new(s.X * 1.2, s.Y * 0.35, s.Z * 1.3), Color = Color3.fromRGB(226, 182, 74), Material = Enum.Material.Metal }, CFrame.new(0, s.Y * 0.3, 0))
	npc.Parent = lugar.Parent
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Abrir loja"
	prompt.ObjectText = "Recepcionista"
	prompt.KeyboardKeyCode = Enum.KeyCode.F -- o E é dos aparelhos
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = raiz
	prompt.Triggered:Connect(function(player: Player)
		Economia.notificar(player, "Bem-vindo! Dê uma olhada na loja.", Color3.fromRGB(226, 182, 74))
		Economia.abrirLoja(player)
	end)
end)

-- troca de rodada: missões novas para todo mundo (mesmo sem treinar)
task.spawn(function()
	while true do
		task.wait(1)
		local rodada = rodadaAtual()
		for player, p in progresso do
			if p.rodada ~= rodada then
				novaRodada(player)
			end
		end
	end
end)

return Economia
