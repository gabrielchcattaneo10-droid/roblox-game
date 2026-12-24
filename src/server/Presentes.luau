--!strict
-- PRESENTES DIÁRIOS e prêmio da comunidade no servidor (calendário: src/shared/Presentes.luau). O dia é o do relógio do
-- servidor (UTC) e o último resgate fica no perfil salvo; a trava de sessão do perfil (src/server/Dados.luau) impede
-- dois servidores de pagarem o mesmo dia. RemoteFunction "PresenteAcao": "resgatar" ou "comunidade".

local GroupService = game:GetService("GroupService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Comunidade = require(Shared:WaitForChild("Comunidade"))
local Config = require(Shared:WaitForChild("Presentes"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Efeitos = require(script.Parent:WaitForChild("Efeitos"))
local Entrega = require(script.Parent:WaitForChild("Entrega"))

local acao = Instance.new("RemoteFunction")
acao.Name = "PresenteAcao"
acao.Parent = ReplicatedStorage

local function resgatar(player: Player, perfil: Dados.Perfil): (boolean, string?)
	local hoje = Config.dia(Workspace:GetServerTimeNow())
	local p = perfil.presentes
	if not Config.pode(p.dia, hoje) then
		return false, "O próximo presente chega amanhã"
	end
	local passo = p.passo % 7 + 1
	local conteudo = Config.conteudo(passo, Efeitos.visuais(player), Efeitos.passe(player, "Patrono"))
	-- marca ANTES de entregar: um segundo pedido no meio já encontra o dia usado
	perfil.presentes = { dia = hoje, passo = passo, semanas = p.semanas + (if passo == 7 then 1 else 0) }
	Entrega.dar(player, conteudo)
	task.spawn(Dados.salvarAgora, player)
	return true, nil
end

local function comunidade(player: Player, perfil: Dados.Perfil): (boolean, string?)
	if Comunidade.GRUPO == 0 then
		return false, "Em breve!"
	elseif perfil.premios.comunidade then
		return false, "Você já recebeu"
	end
	-- (pergunta à Roblox na hora: Player:IsInGroupAsync guarda a resposta de quando ele entrou no jogo)
	local ok, grupos = pcall(GroupService.GetGroupsAsync, GroupService, player.UserId)
	if not ok then
		return false, "A Roblox não respondeu. Tente de novo."
	end
	for _, g in grupos do
		if g.Id == Comunidade.GRUPO then
			if perfil.premios.comunidade then
				return false, "Você já recebeu"
			end
			perfil.premios.comunidade = true
			Entrega.dar(player, { dinheiro = Comunidade.PREMIO })
			return true, "Obrigado por fazer parte!"
		end
	end
	return false, "Entre na comunidade primeiro"
end

acao.OnServerInvoke = function(player: Player, tipo: unknown): (boolean, string?)
	local perfil = Dados.obter(player)
	if not perfil then
		return false, "Carregando seus dados..."
	elseif tipo == "resgatar" then
		return resgatar(player, perfil)
	elseif tipo == "comunidade" then
		return comunidade(player, perfil)
	end
	return false, nil
end

return {}
