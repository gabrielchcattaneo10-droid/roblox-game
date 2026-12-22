--!strict
-- PAINEL DE DESENVOLVEDOR, lado do servidor (a tela é src/client/dev.client.luau, tecla F7).
-- SEGURANÇA: só quem está em DEVS (UserId) usa. O servidor confere o UserId e valida TODOS os valores em CADA pedido;
-- esconder a tela no cliente não protege nada. Para os outros jogadores o remote não faz nada.
-- O painel mexe nos dados de verdade (perfil salvo) e chama os mesmos caminhos do jogo (publicar, corpo, estamina,
-- dinheiro, classe), nunca só na aparência.
-- RemoteFunction "DevAcao"(tipo, a, b) -> (ok, texto):
--   "massa", grupo ou "todos", valor -> soma "valor" de força (xp) em cada músculo do grupo
--   "forca", valor                    -> soma "valor" na força TOTAL, dividido entre todos os músculos
--   "dinheiro", valor
--   "classe", id                      -> aplica a classe na hora (sem gastar reroll)
--   "resetar"                         -> força, dinheiro e fôlego voltam ao começo (itens, classe e rerolls ficam)
--   "personagem"                      -> renasce o personagem
-- Atributo do jogador "Dev" = true: a tela só monta para quem tem.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Musculos = require(Shared:WaitForChild("Musculos"))
local MusculosConfig = require(Shared:WaitForChild("MusculosConfig"))
local Classes = require(Shared:WaitForChild("Classes"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Economia = require(script.Parent:WaitForChild("Economia"))

local Dev = {}

local DEVS: { [number]: boolean } = {
	[7912262156] = true, -- dono do jogo
}

local VALOR_MAXIMO = 10_000_000 -- por pedido
local XP_MAXIMO = 100_000_000 -- por músculo (o DataStore aceita até 1e9: Dados.sanear)
local DINHEIRO_MAXIMO = 999_999_999 -- acima disso o Dados.sanear descartaria o dinheiro ao carregar
local INTERVALO = 0.1 -- segundos entre pedidos

local ultimo: { [Player]: number } = {}

function Dev.autorizado(player: Player): boolean
	return DEVS[player.UserId] == true
end

local function numero(v: unknown): number?
	if typeof(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
		return nil
	end
	return math.clamp(v, -VALOR_MAXIMO, VALOR_MAXIMO)
end

local function musculosDoGrupo(grupo: unknown): { string }?
	if grupo == "todos" then
		return Musculos.LISTA
	end
	for _, g in MusculosConfig.GRUPOS do
		if g.id == grupo then
			return g.musculos
		end
	end
	return nil
end

-- "atualizar" vem do main.server: publica a força, faz o corpo crescer e ajusta a estamina (os caminhos do treino)
function Dev.iniciar(atualizar: (Player) -> ())
	local acao = Instance.new("RemoteFunction")
	acao.Name = "DevAcao"
	acao.Parent = ReplicatedStorage

	local function somarXp(perfil: Dados.Perfil, lista: { string }, cada: number)
		for _, musculo in lista do
			perfil.xp[musculo] = math.clamp((perfil.xp[musculo] or 0) + cada, 0, XP_MAXIMO)
		end
	end

	acao.OnServerInvoke = function(player: Player, tipo: unknown, a: unknown, b: unknown): (boolean, string?)
		if not Dev.autorizado(player) then
			return false, nil
		end
		local agora = os.clock()
		if agora - (ultimo[player] or 0) < INTERVALO then
			return false, "Calma (muitos pedidos)"
		end
		ultimo[player] = agora
		local perfil = Dados.obter(player)
		if not perfil then
			return false, "Dados ainda carregando"
		end

		if tipo == "massa" then
			local lista, valor = musculosDoGrupo(a), numero(b)
			if not lista or not valor then
				return false, "Grupo ou valor inválido"
			end
			somarXp(perfil, lista, valor)
			atualizar(player)
			Dados.salvarEmBreve(player)
			return true, `{if valor >= 0 then "+" else ""}{valor} de massa em {if a == "todos" then "todos os grupos" else tostring(a)}`
		elseif tipo == "forca" then
			local valor = numero(a)
			if not valor then
				return false, "Valor inválido"
			end
			somarXp(perfil, Musculos.LISTA, valor / #Musculos.LISTA)
			atualizar(player)
			Dados.salvarEmBreve(player)
			return true, `{if valor >= 0 then "+" else ""}{valor} de força total`
		elseif tipo == "dinheiro" then
			local valor = numero(a)
			if not valor then
				return false, "Valor inválido"
			end
			local alvo = math.clamp(perfil.dinheiro + math.floor(valor), 0, DINHEIRO_MAXIMO)
			Economia.darDinheiro(player, alvo - perfil.dinheiro) -- (publica e salva)
			return true, `Dinheiro: $ {alvo}`
		elseif tipo == "classe" then
			local classe = if typeof(a) == "string" then Classes.obter(a) else nil
			if not classe or not Economia.mudarClasse then
				return false, "Classe inválida"
			end
			Economia.mudarClasse(player, classe.id)
			atualizar(player) -- estamina máxima e regen da classe nova
			Dados.salvarEmBreve(player)
			return true, `Classe: {classe.nome}`
		elseif tipo == "resetar" then
			for musculo in perfil.xp do
				perfil.xp[musculo] = 0
			end
			perfil.folego = 0
			Economia.darDinheiro(player, -perfil.dinheiro)
			atualizar(player)
			Dados.salvarEmBreve(player)
			return true, "Atributos resetados (itens, classe e rerolls ficaram)"
		elseif tipo == "personagem" then
			player:LoadCharacter()
			return true, "Personagem resetado"
		end
		return false, "Ação desconhecida"
	end

	local function marcar(player: Player)
		if Dev.autorizado(player) then
			player:SetAttribute("Dev", true)
		end
	end
	Players.PlayerAdded:Connect(marcar)
	for _, player in Players:GetPlayers() do
		marcar(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		ultimo[player] = nil
	end)
end

return Dev
