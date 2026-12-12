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
local Acessorios = require(script.Parent:WaitForChild("Acessorios"))
local MusculosConfig = require(Shared:WaitForChild("MusculosConfig"))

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
	local ocultos = {}
	for id in perfil.ocultos do
		table.insert(ocultos, id)
	end
	player:SetAttribute("Ocultos", table.concat(ocultos, ","))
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

-- estamina máxima a mais dos acessórios equipados
function Economia.estamina(player: Player): number
	local perfil = Dados.obter(player)
	local total = 0
	for _, id in (if perfil then perfil.equipados else {}) do
		local item = Loja.POR_ID[id]
		total += if item and item.estamina then item.estamina else 0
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
		Dados.salvarEmBreve(player)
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

-- ACESSÓRIOS: montados e medidos no corpo de agora por src/server/Acessorios.luau
local CORES: { [string]: Color3 } = {}
for _, item in Loja.ITENS do
	CORES[item.id] = item.cor
end

-- veste os acessórios equipados (de novo, do zero) no personagem de agora
function Economia.vestir(player: Player)
	local personagem = player.Character
	local perfil = Dados.obter(player)
	if not personagem or not perfil then
		return
	end
	local ids = {}
	for _, id in perfil.equipados do
		if not perfil.ocultos[id] then -- escondido: continua equipado (bônus), só não aparece
			table.insert(ids, id)
		end
	end
	Acessorios.vestir(personagem, ids, CORES)
end

-- os músculos mudaram de tamanho: veste de novo quando o crescimento (animado) terminar, no máximo um por vez
local ajustando: { [Player]: boolean } = {}
function Economia.ajustar(player: Player)
	if ajustando[player] then
		return
	end
	ajustando[player] = true
	task.delay(MusculosConfig.TEMPO_CRESCER + 0.3, function()
		ajustando[player] = nil
		if player.Parent then
			Economia.vestir(player)
		end
	end)
end

local function dar(player: Player, id: string)
	local perfil = Dados.obter(player)
	if perfil and not perfil.itens[id] then
		perfil.itens[id] = true
		publicar(player)
		Dados.salvarEmBreve(player)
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
		Dados.salvarEmBreve(player)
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
	elseif acao == "mostrar" or acao == "esconder" then
		-- só a aparência: equipado e escondido continua dando o bônus
		if not perfil.itens[item.id] or not item.lugar then
			return false, "Você não tem esse acessório"
		end
		perfil.ocultos[item.id] = if acao == "esconder" then true else nil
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
	ajustando[player] = nil
end)

-- RECEPCIONISTA: atrás do balcão (ponto "LugarRecepcionista", src/server/Ambiente.luau). Visual de Roblox
-- clássico, só com itens gratuitos do próprio Roblox: corpo de blocos, cabeça "Woman Face" (cílios e batom),
-- cabelo loiro liso, blusa pastel com casaquinho e jeans. O prompt dela abre a loja.
local VISUAL_RECEPCIONISTA = {
	Head = 10725626210, -- Woman Face - Head
	HairAccessory = "376526888", -- Cabelo Loiro Liso
	Shirt = 398634295, -- Top Estouro Estelar Pastel com Jaqueta Cinza
	Pants = 398634487, -- Jeans Você é Linda
}
local PELE_RECEPCIONISTA = Color3.fromRGB(245, 205, 170)
local IDLE_RECEPCIONISTA = "rbxassetid://2510197257" -- parada do pacote Rthro (do Roblox)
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
	for campo, valor in VISUAL_RECEPCIONISTA do
		(visual :: any)[campo] = valor
	end
	visual.HeadColor, visual.TorsoColor = PELE_RECEPCIONISTA, PELE_RECEPCIONISTA
	visual.LeftArmColor, visual.RightArmColor = PELE_RECEPCIONISTA, PELE_RECEPCIONISTA
	visual.LeftLegColor, visual.RightLegColor = PELE_RECEPCIONISTA, PELE_RECEPCIONISTA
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
	npc:ScaleTo(1.2) -- o balcão é alto: do tamanho padrão (corpo de blocos) ela some atrás dele
	npc:PivotTo(lugar.CFrame * CFrame.new(0, humanoid.HipHeight + raiz.Size.Y / 2 - 0.5, 0))
	npc.Parent = lugar.Parent
	-- respirando parada (se a animação não carregar, ela só fica parada)
	local animador = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animador.Parent = humanoid
	local parada = Instance.new("Animation")
	parada.AnimationId = IDLE_RECEPCIONISTA
	local okAnim, faixa = pcall(animador.LoadAnimation, animador, parada)
	if okAnim and faixa then
		faixa.Looped = true
		faixa:Play()
	end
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
