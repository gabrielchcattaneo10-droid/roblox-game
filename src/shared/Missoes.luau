--!strict
-- MISSÕES: 5 por vez, as mesmas para todo mundo, trocam a cada 10 minutos (pelo relógio do Roblox, então o
-- servidor e a tela calculam a mesma lista sem mandar nada). Cada uma é "faça N repetições em tal aparelho" e
-- paga dinheiro. Quem conta e paga é o servidor (src/server/Economia.luau).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Musculos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Musculos"))

local Missoes = {}

Missoes.POR_VEZ = 5
Missoes.DURACAO = 600 -- segundos de cada rodada
Missoes.PAGA_POR_REP = 150

export type Missao = { exercicio: string, alvo: number, recompensa: number }

-- os aparelhos em ordem fixa (a ordem das chaves de uma tabela muda de um lugar para outro)
local EXERCICIOS = {}
for chave in Musculos.EXERCICIOS do
	table.insert(EXERCICIOS, chave)
end
table.sort(EXERCICIOS)

function Missoes.rodada(tempo: number): number
	return tempo // Missoes.DURACAO
end

-- quando termina a rodada (para o relógio da tela)
function Missoes.fimDaRodada(rodada: number): number
	return (rodada + 1) * Missoes.DURACAO
end

function Missoes.daRodada(rodada: number): { Missao }
	local sorteio = Random.new(rodada)
	local restantes = table.clone(EXERCICIOS)
	local lista = {}
	for _ = 1, Missoes.POR_VEZ do
		local exercicio = table.remove(restantes, sorteio:NextInteger(1, #restantes)) :: string
		-- esteira conta sozinha (uma vez por passada): pede mais vezes
		local alvo = sorteio:NextInteger(2, 6) * 5 * (if exercicio == "Corrida" then 4 else 1)
		local recompensa = alvo * Missoes.PAGA_POR_REP // (if exercicio == "Corrida" then 4 else 1)
		table.insert(lista, { exercicio = exercicio, alvo = alvo, recompensa = recompensa })
	end
	return lista
end

do
	local a, b = Missoes.daRodada(7), Missoes.daRodada(7)
	assert(#a == Missoes.POR_VEZ and a[1].exercicio == b[1].exercicio and a[5].alvo == b[5].alvo, "Missoes: mesma rodada = mesma lista")
end

return Missoes
