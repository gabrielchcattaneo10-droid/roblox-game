--!strict
-- CLASSES no servidor (catálogo e chances: src/shared/Classes.luau; tela: src/client/ClassesTela.luau).
-- Só o servidor sorteia, gasta reroll e entrega compra. A tela pede pelo RemoteFunction "ClasseAcao":
--   "rolar"            -> gasta 1 reroll e sorteia; devolve a classe nova (a tela anima até ela)
-- Se sair a classe que ele já é, o reroll volta. Comprar rerolls: src/server/Compras.luau.
-- Atributos do jogador (a tela lê): Classe, Rerolls. A classe dá atributos (força por
-- repetição, estamina, regen: src/server/main.server.luau) e a aura (src/client/Auras.luau); NUNCA mexe no tamanho
-- dos músculos ou do corpo (isso é só do treino: src/server/Corpo.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Classes"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Economia = require(script.Parent:WaitForChild("Economia"))

local Classes = {}

local acao = Instance.new("RemoteFunction")
acao.Name = "ClasseAcao"
acao.Parent = ReplicatedStorage

local INTERVALO_ROLAR = 1 -- segundos entre rerolls (a animação da tela é mais longa que isso)
local ANUNCIAR_A_PARTIR = 5 -- ordem da raridade (mítica) que o servidor inteiro fica sabendo

local rng = Random.new()
local ultimoRolar: { [Player]: number } = {}

local function publicar(player: Player, perfil: Dados.Perfil)
	player:SetAttribute("Classe", perfil.classe)
	player:SetAttribute("ClasseTamanho", nil) -- (atributo antigo: a classe mudava o tamanho dos músculos)
	player:SetAttribute("Rerolls", perfil.rerolls)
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
	if perfil.classe == classe.id then
		perfil.rerolls += 1 -- repetiu: não gasta
		task.delay(7, Economia.notificar, player, `Você já era {classe.nome}: o reroll voltou`, Color3.fromRGB(120, 220, 255))
	end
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

acao.OnServerInvoke = function(player: Player, tipo: unknown): (boolean, string?)
	if tipo == "rolar" then
		return rolar(player)
	end
	return false, nil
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

function Classes.iniciar()
	Dados.aoCarregar(function(player: Player, perfil: Dados.Perfil)
		publicar(player, perfil)
	end)
	for _, player in Players:GetPlayers() do
		local perfil = Dados.obter(player)
		if perfil then
			publicar(player, perfil)
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		ultimoRolar[player] = nil
	end)
end

return Classes
