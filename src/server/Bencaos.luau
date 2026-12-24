--!strict
-- BÊNÇÃOS no servidor (catálogo, chances e regras: src/shared/Bencaos.luau). RemoteFunction "BencaoAcao":
--   "invocar"   -> gasta 1 invocação e sorteia; devolve o id (nova, ou um nível a mais)
--   "usar", id  -> passa a usar uma que já tem

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bencaos"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Entrega = require(script.Parent:WaitForChild("Entrega"))
local Halteres = require(script.Parent:WaitForChild("Halteres"))

local acao = Instance.new("RemoteFunction")
acao.Name = "BencaoAcao"
acao.Parent = ReplicatedStorage

local INTERVALO = 1
local rng = Random.new()
local ultima: { [Player]: number } = {}

acao.OnServerInvoke = function(player: Player, tipo: unknown, id: unknown): (boolean, string?)
	local perfil = Dados.obter(player)
	if not perfil then
		return false, "Carregando seus dados..."
	end
	if tipo == "invocar" then
		local agora = os.clock()
		if agora - (ultima[player] or 0) < INTERVALO then
			return false, nil
		elseif perfil.invocacoes <= 0 then
			return false, "Sem invocações!"
		end
		local b = Config.sortear(perfil.bencaos, rng:NextNumber())
		if not b then
			Entrega.trocarSobras(player)
			Entrega.publicar(player)
			return false, "Suas bênçãos já estão todas no máximo"
		end
		ultima[player] = agora
		perfil.invocacoes -= 1
		perfil.bencaos[b.id] = (perfil.bencaos[b.id] or 0) + 1
		perfil.bencao = perfil.bencao or b.id
		Entrega.trocarSobras(player)
		Entrega.publicar(player)
		Halteres.ajustarVelocidade(player)
		Dados.salvarEmBreve(player)
		return true, b.id
	elseif tipo == "usar" and typeof(id) == "string" and Config.POR_ID[id] and (perfil.bencaos[id] or 0) > 0 then
		perfil.bencao = id
		Entrega.publicar(player)
		Halteres.ajustarVelocidade(player)
		Dados.salvarEmBreve(player)
		return true, nil
	end
	return false, nil
end

game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
	ultima[player] = nil
end)

return {}
