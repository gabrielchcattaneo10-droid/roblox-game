--!strict
-- PORTA ÚNICA dos sistemas do Olimpo (competições, escadaria, guildas, duplas, recordes, bênçãos, personalização):
--   RemoteFunction "OlimpoAcao"(sistema, acao, a, b) -> (deu certo, dados ou texto): o que a tela pede;
--   RemoteEvent "OlimpoSinal": servidor -> tela (nome, dados) e tela -> servidor (sistema, a, b), sem resposta,
--   para o que é rápido (clique de uma prova).
-- Cada sistema registra as suas ações; aqui ficam o limite de pedidos e a conferência dos tipos, iguais para todos.
-- Quem confere o SIGNIFICADO de cada valor é o sistema.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Olimpo = {}

export type Acao = (player: Player, a: any, b: any) -> (boolean, any)

local POR_SEGUNDO = 8 -- pedidos por segundo de cada jogador (a RemoteFunction)
local SINAIS_POR_SEGUNDO = 20

local acoes: { [string]: { [string]: Acao } } = {}
local sinais: { [string]: (player: Player, a: any, b: any) -> () } = {}

local pedido = Instance.new("RemoteFunction")
pedido.Name = "OlimpoAcao"
pedido.Parent = ReplicatedStorage
local sinal = Instance.new("RemoteEvent")
sinal.Name = "OlimpoSinal"
sinal.Parent = ReplicatedStorage

function Olimpo.registrar(sistema: string, lista: { [string]: Acao })
	acoes[sistema] = lista
end
function Olimpo.aoSinal(sistema: string, fn: (player: Player, a: any, b: any) -> ())
	sinais[sistema] = fn
end
function Olimpo.enviar(player: Player, nome: string, dados: any)
	if type(player) ~= "table" and player.Parent then -- (os rivais das provas não têm tela)
		sinal:FireClient(player, nome, dados)
	end
end
function Olimpo.todos(nome: string, dados: any)
	sinal:FireAllClients(nome, dados)
end

type Janela = { segundo: number, n: number }
local janelas: { [Player]: { [string]: Janela } } = {}
local function demais(player: Player, qual: string, limite: number): boolean
	local dele = janelas[player] or {}
	janelas[player] = dele
	local agora = math.floor(os.clock())
	local j = dele[qual]
	if not j or j.segundo ~= agora then
		dele[qual] = { segundo = agora, n = 1 }
		return false
	end
	j.n += 1
	return j.n > limite
end
Players.PlayerRemoving:Connect(function(player: Player)
	janelas[player] = nil
end)

-- só texto curto, número de verdade, booleano ou nada
local function simples(v: unknown): boolean
	return v == nil or typeof(v) == "boolean" or (typeof(v) == "string" and #v <= 200)
		or (typeof(v) == "number" and v == v and math.abs(v) < 1e12)
end

pedido.OnServerInvoke = function(player: Player, sistema: unknown, acao: unknown, a: unknown, b: unknown): (boolean, any)
	if typeof(sistema) ~= "string" or typeof(acao) ~= "string" or not simples(a) or not simples(b) then
		return false, "Pedido inválido"
	end
	if demais(player, "acao", POR_SEGUNDO) then
		return false, "Calma, muitos pedidos"
	end
	local fn = acoes[sistema] and acoes[sistema][acao]
	if not fn then
		return false, "Pedido inválido"
	end
	local ok, certo, dados = pcall(fn, player, a, b)
	if not ok then
		warn(`[Olimpo] {sistema}.{acao}:`, certo)
		return false, "Algo deu errado. Tente de novo."
	end
	return certo == true, dados
end

sinal.OnServerEvent:Connect(function(player: Player, sistema: unknown, a: unknown, b: unknown)
	if typeof(sistema) ~= "string" or not simples(a) or not simples(b) or demais(player, "sinal", SINAIS_POR_SEGUNDO) then
		return
	end
	local fn = sinais[sistema]
	if fn then
		fn(player, a, b)
	end
end)

return Olimpo
