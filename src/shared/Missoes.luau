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

-- ---------------------------------------------------------------- MISSÕES DIÁRIAS
-- Só aparecem na recepção (a recepcionista, src/client/interface.client.luau). São 4 por dia, sorteadas para
-- CADA jogador (dia + UserId): todo dia uma lista nova e diferente da dos outros. Bem mais trabalhosas que as
-- normais: sempre uma do evento Espada na Areia e três de outros tipos. Trocam à meia-noite (UTC, pelo relógio
-- do Roblox). O servidor conta, guarda o progresso no perfil e paga (src/server/Economia.luau).
Missoes.DIA = 86400
Missoes.DIARIAS_POR_DIA = 4

export type Diaria = { tipo: string, alvo: number, recompensa: number, exercicio: string?, texto: string }

-- tipo -> sorteio do alvo (passos), pagamento por unidade e o texto
local TIPOS_EVENTO = {
	{ tipo = "vencerEvento", min = 1, max = 3, passo = 1, paga = 40000, texto = "Vença %d evento(s) Espada na Areia (1º lugar)" },
	{ tipo = "podioEvento", min = 3, max = 5, passo = 1, paga = 15000, texto = "Fique no pódio (top 3) em %d eventos" },
	{ tipo = "participarEvento", min = 5, max = 8, passo = 1, paga = 6000, texto = "Pontue em %d eventos Espada na Areia" },
}
local TIPOS_TREINO = {
	{ tipo = "repsTotal", min = 1000, max = 2500, passo = 250, paga = 30, texto = "Faça %d repetições (qualquer aparelho)" },
	{ tipo = "repsAparelho", min = 250, max = 500, passo = 50, paga = 80, texto = "Faça %d repetições de %s" },
	{ tipo = "corrida", min = 800, max = 1600, passo = 200, paga = 25, texto = "Corra %d passadas na esteira" },
	{ tipo = "missoes", min = 10, max = 20, passo = 5, paga = 3000, texto = "Complete %d missões normais" },
}

function Missoes.dia(tempo: number): number
	return tempo // Missoes.DIA
end

function Missoes.fimDoDia(dia: number): number
	return (dia + 1) * Missoes.DIA
end

function Missoes.diarias(dia: number, userId: number): { Diaria }
	local sorteio = Random.new(dia * 7919 + userId % 1000003)
	local function montar(t: any): Diaria
		local passos = (t.max - t.min) // t.passo
		local alvo = t.min + sorteio:NextInteger(0, passos) * t.passo
		local exercicio: string? = nil
		local texto: string
		if t.tipo ~= "repsAparelho" then
			texto = string.format(t.texto, alvo)
		else
			local opcoes = {}
			for _, e in EXERCICIOS do
				if e ~= "Corrida" then
					table.insert(opcoes, e)
				end
			end
			exercicio = opcoes[sorteio:NextInteger(1, #opcoes)]
			local info = Musculos.EXERCICIOS[exercicio :: string]
			texto = string.format(t.texto, alvo, if info and info.nome then info.nome else exercicio)
		end
		return { tipo = t.tipo, alvo = alvo, recompensa = alvo * t.paga, exercicio = exercicio, texto = texto }
	end
	local lista = { montar(TIPOS_EVENTO[sorteio:NextInteger(1, #TIPOS_EVENTO)]) }
	local restantes = table.clone(TIPOS_TREINO)
	for _ = 2, Missoes.DIARIAS_POR_DIA do
		table.insert(lista, montar(table.remove(restantes, sorteio:NextInteger(1, #restantes))))
	end
	return lista
end

do
	local a, b = Missoes.daRodada(7), Missoes.daRodada(7)
	assert(#a == Missoes.POR_VEZ and a[1].exercicio == b[1].exercicio and a[5].alvo == b[5].alvo, "Missoes: mesma rodada = mesma lista")
	local d1, d2 = Missoes.diarias(20000, 42), Missoes.diarias(20000, 42)
	assert(#d1 == Missoes.DIARIAS_POR_DIA and d1[4].texto == d2[4].texto and d1[1].tipo:find("Evento") ~= nil, "Missoes: diárias")
end

return Missoes
