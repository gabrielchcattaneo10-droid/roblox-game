--!strict
-- EFEITOS do que o jogador tem ativo: bênção em uso, impulsos com tempo e Game Passes. Só LÊ: quem muda é
-- src/server/Bencaos.luau, Impulsos.luau, Entrega.luau e Compras.luau. Treino e missões perguntam aqui.
-- Nada daqui entra numa prova: elas leem só a força guardada (src/server/Competicoes.luau e as de cada prova).

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bencaos = require(Shared:WaitForChild("Bencaos"))
local Premium = require(Shared:WaitForChild("Premium"))
local Dados = require(script.Parent:WaitForChild("Dados"))

local Efeitos = {}

-- valor do efeito da bênção em uso (0 se ela não dá esse efeito; ver Bencaos.EFEITOS)
function Efeitos.bencao(player: Player, efeito: string): number
	local perfil = Dados.obter(player)
	local id = perfil and perfil.bencao
	return if perfil and id then Bencaos.valor(id, perfil.bencaos[id] or 0, efeito) else 0
end

function Efeitos.impulso(player: Player, tipo: string): boolean
	local perfil = Dados.obter(player)
	return perfil ~= nil and (perfil.impulsos[tipo] or 0) > 0
end

-- GAME PASSES: conferidos ao entrar, ao renascer e depois de uma compra. Nunca vão para o perfil salvo: se a posse
-- acabar (teste grátis, reembolso), o benefício acaba junto.
local passes: { [Player]: { [string]: boolean } } = {}
function Efeitos.passe(player: Player, id: string): boolean
	return passes[player] ~= nil and passes[player][id] == true
end

function Efeitos.conferirPasses(player: Player)
	local tem = passes[player] or {}
	for _, p in Premium.LISTA do
		if p.tipo == "passe" and p.roblox ~= 0 then
			local ok, resposta = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, p.roblox)
			if ok then -- (sem resposta: fica como estava)
				tem[p.id] = resposta or nil
			end
		end
	end
	if player.Parent then
		passes[player] = tem
	end
end

-- (só no Studio: Compras simula o passe que ainda não tem ID)
function Efeitos.simularPasse(player: Player, id: string)
	passes[player] = passes[player] or {}
	passes[player][id] = true
end

-- comprado de verdade, e não um teste grátis? (o que fica salvo no perfil só vale para compra)
function Efeitos.comprouPasse(player: Player, passe: number): boolean
	local ok, posse = pcall(function()
		return (MarketplaceService :: any):GetPassOwnershipAsync(player, passe)
	end)
	return ok and posse ~= nil and posse.Owned == true
end

-- visuais que ele pode usar: os salvos no perfil mais os dos passes
function Efeitos.visuais(player: Player): { [string]: boolean }
	local perfil = Dados.obter(player)
	local tem = if perfil then table.clone(perfil.visuais) else {}
	for id in passes[player] or {} do
		for _, v in Premium.POR_ID[id].conteudo.visuais or {} do
			tem[v] = true
		end
	end
	return tem
end

-- por quanto o dinheiro das missões é multiplicado
function Efeitos.fatorMissoes(player: Player): number
	local extra = Efeitos.bencao(player, "dinheiro") + (if Efeitos.passe(player, "Patrono") then Premium.PATRONO_MISSOES else 0)
	return (1 + extra / 100) * (if Efeitos.impulso(player, "dinheiro") then 2 else 1)
end

game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
	passes[player] = nil
end)

return Efeitos
