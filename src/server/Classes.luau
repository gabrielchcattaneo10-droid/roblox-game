--!strict
-- CLASSES no servidor (catálogo e chances: src/shared/Classes.luau; tela: src/client/ClassesTela.luau).
-- Só o servidor sorteia, gasta reroll e entrega compra. A tela pede pelo RemoteFunction "ClasseAcao":
--   "rolar"            -> gasta 1 reroll e sorteia; devolve a classe nova (a tela anima até ela)
--   "comprar", pacote  -> abre a compra do Developer Product (só se rerolls pagos são permitidos para ele)
-- Atributos do jogador (a tela lê): Classe, Rerolls, RerollsPagosBloqueados. A classe dá atributos (força por
-- repetição, estamina, regen: src/server/main.server.luau) e a aura (src/client/Auras.luau); NUNCA mexe no tamanho
-- dos músculos ou do corpo (isso é só do treino: src/server/Corpo.luau).
-- Rerolls pagos são "itens aleatórios pagos": o PolicyService diz se o país do jogador proíbe; aí a compra some
-- da tela e o servidor recusa. As chances aparecem na tela antes da compra (regra da Roblox).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Classes"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Economia = require(script.Parent:WaitForChild("Economia"))

local Classes = {}

local acao = Instance.new("RemoteFunction")
acao.Name = "ClasseAcao"
acao.Parent = ReplicatedStorage

local RECIBOS_GUARDADOS = 50
local INTERVALO_ROLAR = 1 -- segundos entre rerolls (a animação da tela é mais longa que isso)
local ANUNCIAR_A_PARTIR = 5 -- ordem da raridade (mítica) que o servidor inteiro fica sabendo

local rng = Random.new()
local ultimoRolar: { [Player]: number } = {}
local bloqueado: { [Player]: boolean } = {}

local function publicar(player: Player, perfil: Dados.Perfil)
	player:SetAttribute("Classe", perfil.classe)
	player:SetAttribute("ClasseTamanho", nil) -- (atributo antigo: a classe mudava o tamanho dos músculos)
	player:SetAttribute("Rerolls", perfil.rerolls)
end

local function pacotePorProduto(produto: number)
	for _, p in Config.PACOTES do
		if p.produto ~= 0 and p.produto == produto then
			return p
		end
	end
	return nil
end

local function rolar(player: Player): (boolean, string?)
	local perfil = Dados.obter(player)
	if not perfil then
		return false, "Carregando seus dados..."
	end
	local agora = os.clock()
	if agora - (ultimoRolar[player] or 0) < INTERVALO_ROLAR then
		return false, nil
	end
	if perfil.rerolls <= 0 then
		return false, "Sem rerolls!"
	end
	ultimoRolar[player] = agora
	perfil.rerolls -= 1
	local classe = Config.sortear(rng:NextNumber())
	perfil.classe = classe.id
	publicar(player, perfil)
	-- mítica, god e dev: o servidor inteiro fica sabendo (depois da animação do sorteio)
	local raridade = Config.raridade(classe.raridade)
	if raridade.ordem >= ANUNCIAR_A_PARTIR then
		task.delay(7, function()
			for _, outro in Players:GetPlayers() do
				Economia.notificar(outro, `{player.DisplayName} tirou {classe.nome} ({raridade.nome})!`, raridade.cor)
			end
		end)
	end
	return true, classe.id
end

acao.OnServerInvoke = function(player: Player, tipo: unknown, extra: unknown): (boolean, string?)
	if tipo == "rolar" then
		return rolar(player)
	elseif tipo == "comprar" then
		if bloqueado[player] ~= false then
			return false, "Compra de rerolls indisponível"
		end
		for _, pacote in Config.PACOTES do
			if pacote.id == extra then
				if pacote.produto == 0 then
					return false, "Em breve!"
				end
				MarketplaceService:PromptProductPurchase(player, pacote.produto)
				return true, nil
			end
		end
	end
	return false, nil
end

-- Compra com Robux: entrega uma vez só por recibo, e só confirma depois de salvar (se não salvar, a Roblox tenta
-- de novo depois; o recibo já guardado evita entregar duas vezes).
MarketplaceService.ProcessReceipt = function(recibo): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(recibo.PlayerId)
	local perfil = player and Dados.obter(player)
	local pacote = pacotePorProduto(recibo.ProductId)
	if not player or not perfil or not pacote then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local id = tostring(recibo.PurchaseId)
	if not table.find(perfil.recibos, id) then
		perfil.rerolls += pacote.quantidade
		table.insert(perfil.recibos, id)
		while #perfil.recibos > RECIBOS_GUARDADOS do
			table.remove(perfil.recibos, 1)
		end
		publicar(player, perfil)
		Economia.notificar(player, `+{pacote.quantidade} reroll{if pacote.quantidade > 1 then "s" else ""}!`, Color3.fromRGB(120, 220, 255))
	end
	if not Dados.salvarAgora(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

-- a loja vende a classe Zeus (Loja "ClasseZeus"): a Economia chama isto na compra e no "usar"
Economia.mudarClasse = function(player: Player, id: string)
	local perfil = Dados.obter(player)
	if not perfil or not Config.obter(id) then
		return
	end
	perfil.classe = id
	publicar(player, perfil)
end

-- rerolls pagos permitidos para este jogador? (na dúvida, não)
local function conferirPolitica(player: Player)
	local ok, info = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	local proibido = not ok or type(info) ~= "table" or info.ArePaidRandomItemsRestricted ~= false
	if player.Parent then
		bloqueado[player] = proibido
		player:SetAttribute("RerollsPagosBloqueados", proibido)
	end
end

function Classes.iniciar()
	Dados.aoCarregar(function(player: Player, perfil: Dados.Perfil)
		publicar(player, perfil)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(conferirPolitica, player)
		local perfil = Dados.obter(player)
		if perfil then
			publicar(player, perfil)
		end
	end
	Players.PlayerAdded:Connect(conferirPolitica)
	Players.PlayerRemoving:Connect(function(player: Player)
		ultimoRolar[player] = nil
		bloqueado[player] = nil
	end)
end

return Classes
