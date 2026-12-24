--!strict
-- COMPRAS COM ROBUX (catálogo: src/shared/Premium.luau). A tela só PEDE a compra pelo RemoteFunction "LojaRobux"
-- ("comprar", id); quem entrega é o recibo da Roblox (ProcessReceipt) ou a posse do Game Pass, nunca a tela.
--
-- Invocações e rerolls são "itens aleatórios pagos": o PolicyService diz se são proibidos para o jogador; aí a compra
-- some da tela e o servidor recusa (atributo RerollsPagosBloqueados). De graça continuam vindo nos presentes diários.
--
-- No Studio, produto sem ID (roblox = 0) é entregue como teste pelo mesmo caminho do recibo. No jogo publicado, não.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bencaos = require(Shared:WaitForChild("Bencaos"))
local Premium = require(Shared:WaitForChild("Premium"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Economia = require(script.Parent:WaitForChild("Economia"))
local Efeitos = require(script.Parent:WaitForChild("Efeitos"))
local Entrega = require(script.Parent:WaitForChild("Entrega"))
local Visuais = require(script.Parent:WaitForChild("Visuais"))

local Compras = {}

local RECIBOS_GUARDADOS = 50
local ESPERA_PERFIL = 30 -- segundos: recibo pendente chega ao entrar, antes de o progresso carregar

local acao = Instance.new("RemoteFunction")
acao.Name = "LojaRobux"
acao.Parent = ReplicatedStorage

local bloqueado: { [Player]: boolean } = {}
local ultimoPedido: { [Player]: number } = {}
local OURO = Color3.fromRGB(240, 200, 90)

-- Entrega uma vez só por recibo e só confirma depois de salvar. Se não salvar, a Roblox chama de novo outra hora e o
-- recibo guardado evita entregar duas vezes.
local function processar(compra: string, userId: number, produto: Premium.Produto?): boolean
	local player = Players:GetPlayerByUserId(userId)
	local inicio = os.clock()
	while player and player.Parent and not Dados.obter(player) and os.clock() - inicio < ESPERA_PERFIL do
		task.wait(0.5)
	end
	local perfil = player and Dados.obter(player)
	if not player or not perfil or not produto then
		return false
	end
	if not table.find(perfil.recibos, compra) then
		table.insert(perfil.recibos, compra)
		while #perfil.recibos > RECIBOS_GUARDADOS do
			table.remove(perfil.recibos, 1)
		end
		Entrega.dar(player, Premium.conteudo(produto))
		Economia.notificar(player, `Comprou: {produto.nome}`, OURO)
	end
	return Dados.salvarAgora(player)
end

MarketplaceService.ProcessReceipt = function(recibo): Enum.ProductPurchaseDecision
	local ok, entregue = pcall(processar, tostring(recibo.PurchaseId), recibo.PlayerId, Premium.POR_ROBLOX.produto[recibo.ProductId])
	if not ok then
		warn("[Compras]", entregue)
	end
	return if ok and entregue then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end

local function passeMudou(player: Player)
	Entrega.publicar(player)
	Visuais.vestir(player)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passe: number, comprou: boolean)
	local p = Premium.POR_ROBLOX.passe[passe]
	if comprou and p then
		Efeitos.conferirPasses(player)
		passeMudou(player)
		Economia.notificar(player, `Comprou: {p.nome}`, OURO)
	end
end)

acao.OnServerInvoke = function(player: Player, tipo: unknown, id: unknown): (boolean, string?)
	local p = if tipo == "comprar" and typeof(id) == "string" then Premium.POR_ID[id] else nil
	local perfil = Dados.obter(player)
	if not p or not perfil then
		return false, "Item inválido"
	end
	local agora = os.clock()
	if agora - (ultimoPedido[player] or 0) < 0.5 then
		return false, nil
	end
	ultimoPedido[player] = agora
	if p.sorteio and bloqueado[player] ~= false then
		return false, "Indisponível na sua região"
	end
	if p.sorteio == "bencao" and #Bencaos.possiveis(perfil.bencaos) == 0 then
		return false, "Suas bênçãos já estão todas no máximo"
	end
	-- uma vez só: o passe, e o pacote cuja peça exclusiva ele já tem
	local exclusivo = (p.conteudo.visuais or {})[1]
	if Efeitos.passe(player, p.id) or (exclusivo and Efeitos.visuais(player)[exclusivo]) then
		return false, "Você já tem"
	end
	if p.roblox == 0 then
		if not RunService:IsStudio() then
			return false, "Em breve!"
		elseif p.tipo == "passe" then
			Efeitos.simularPasse(player, p.id)
			passeMudou(player)
			return true, `TESTE: {p.nome}`
		end
		return processar(`teste-{game:GetService("HttpService"):GenerateGUID(false)}`, player.UserId, p), `TESTE: {p.nome}`
	end
	if p.tipo == "passe" then
		MarketplaceService:PromptGamePassPurchase(player, p.roblox)
	else
		MarketplaceService:PromptProductPurchase(player, p.roblox)
	end
	return true, nil
end

-- sorteio pago permitido para este jogador? (na dúvida, não)
local function conferirPolitica(player: Player)
	local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	local proibido = not ok or type(info) ~= "table" or info.ArePaidRandomItemsRestricted ~= false
	if player.Parent then
		bloqueado[player] = proibido
		player:SetAttribute("RerollsPagosBloqueados", proibido)
	end
end

local function aoEntrar(player: Player)
	task.spawn(conferirPolitica, player)
	local function conferir()
		Efeitos.conferirPasses(player)
		if Dados.obter(player) then
			passeMudou(player)
		end
	end
	player.CharacterAdded:Connect(conferir) -- (cada vez que nasce: um passe pode ter acabado)
	conferir()
end

function Compras.iniciar()
	Players.PlayerAdded:Connect(aoEntrar)
	for _, player in Players:GetPlayers() do
		task.spawn(aoEntrar, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		bloqueado[player], ultimoPedido[player] = nil, nil
	end)
end

return Compras
