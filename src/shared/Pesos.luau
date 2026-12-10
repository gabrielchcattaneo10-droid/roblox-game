--!strict
-- PESO DOS EXERCÍCIOS (usado pelo servidor, que escolhe e confere, e pela tela, que anima).
-- A força de cada exercício vem do nível dos músculos que ele treina: no nível 1 levanta "inicio" kg e no
-- nível 100 "fim" kg. O jogador escolhe o peso de "minimo" até a força dele, de "passo" em "passo".
-- Quanto mais perto o peso está da força, mais devagar e mais tremida fica a repetição.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Musculos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Musculos"))

local Pesos = {}

export type Config = {
	minimo: number, -- o mais leve (a barra sozinha, o halter menor, a primeira placa)
	passo: number,
	padrao: number, -- o que fica no aparelho quando ninguém está usando
	inicio: number, -- força no nível 1
	fim: number, -- força no nível 100
	halteres: boolean?, -- o peso é de cada halter
	unidade: string?, -- o que aparece no painel (sem isso, "kg")
}

Pesos.EXERCICIOS = {
	Supino = { minimo = 20, passo = 10, padrao = 60, inicio = 40, fim = 200 },
	Agachamento = { minimo = 20, passo = 10, padrao = 60, inicio = 50, fim = 260 },
	RoscaBarra = { minimo = 10, passo = 5, padrao = 20, inicio = 20, fim = 80 },
	-- halteres do rack: o peso é o que ele pegou (não tem - e +); força de cada halter
	RoscaDireta = { minimo = 2, passo = 2, padrao = 10, inicio = 6, fim = 40, halteres = true },
	SupinoHalteres = { minimo = 2, passo = 2, padrao = 10, inicio = 12, fim = 60, halteres = true },
	SupinoInclinado = { minimo = 2, passo = 2, padrao = 10, inicio = 10, fim = 50, halteres = true },
	RoscaScott = { minimo = 5, passo = 5, padrao = 20, inicio = 15, fim = 75 }, -- pilha de 15 placas de 5 kg
	-- máquinas de pilha (15 placas de "passo" kg)
	Puxada = { minimo = 10, passo = 10, padrao = 40, inicio = 30, fim = 150 },
	Desenvolvimento = { minimo = 5, passo = 5, padrao = 20, inicio = 15, fim = 75 },
	TricepsPolia = { minimo = 5, passo = 5, padrao = 15, inicio = 10, fim = 70 },
	MesaFlexora = { minimo = 5, passo = 5, padrao = 20, inicio = 15, fim = 75 },
	Abdominal = { minimo = 5, passo = 5, padrao = 20, inicio = 15, fim = 75 },
	Panturrilha = { minimo = 10, passo = 10, padrao = 40, inicio = 40, fim = 150 },
	-- esteira: o "peso" é a velocidade (até 7 km/h caminha, depois corre)
	Corrida = { minimo = 4, passo = 1, padrao = 8, inicio = 8, fim = 16, unidade = "km/h" },
} :: { [string]: Config }

-- Força (kg) do jogador neste exercício: média dos níveis dos músculos que ele treina
function Pesos.forca(exercicio: string, xp: { [string]: number }): number
	local c = Pesos.EXERCICIOS[exercicio]
	local soma, total = 0, 0
	for musculo, peso in Musculos.EXERCICIOS[exercicio].pesos do
		soma += Musculos.nivel(xp[musculo] or 0) * peso
		total += peso
	end
	local nivel = if total > 0 then soma / total else 1
	return c.inicio + (c.fim - c.inicio) * (nivel - 1) / (Musculos.NIVEL_MAXIMO - 1)
end

-- O mais pesado que dá para pôr (nunca menos que o mínimo)
function Pesos.maximo(exercicio: string, forca: number): number
	local c = Pesos.EXERCICIOS[exercicio]
	return math.max(c.minimo, math.floor(forca / c.passo) * c.passo)
end

-- Peso / força (0 a 1) -> quanto a repetição fica mais lenta (1 = normal) e quanto treme (0 a 1).
-- Até ~40% da força é como se não tivesse peso; perto de 100% fica 3x mais lenta e tremendo.
function Pesos.dificuldade(relacao: number): (number, number)
	local esforco = math.clamp((relacao - 0.4) / 0.6, 0, 1)
	return 1 + 2 * esforco * esforco, math.clamp((relacao - 0.6) / 0.4, 0, 1)
end

-- conferência rápida (roda quando o módulo carrega)
do
	local lento, treme = Pesos.dificuldade(0.5)
	assert(lento < 1.1 and treme == 0, "Pesos: metade da força tem que ser fácil")
	lento, treme = Pesos.dificuldade(1)
	assert(lento == 3 and treme == 1, "Pesos: na força máxima é 3x mais lento e treme")
	assert(Pesos.forca("Supino", {}) == 40, "Pesos: nível 1 = força inicial")
	assert(Pesos.maximo("Supino", 47) == 40 and Pesos.maximo("Supino", 5) == 20, "Pesos: máximo arredonda para baixo")
end

return Pesos
