--!strict
-- PESO DOS EXERCÍCIOS (usado pelo servidor, que escolhe e confere, e pela tela, que anima).
-- A força de cada exercício vem da força dos músculos que ele treina: com a força inicial (Musculos.FORCA_INICIAL)
-- levanta "inicio" kg e cresce na mesma proporção. O jogador escolhe o peso de "minimo" até a força dele, de
-- "passo" em "passo".
-- Quanto mais perto o peso está da força, mais devagar e mais tremida fica a repetição.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Musculos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Musculos"))

local Pesos = {}

export type Config = {
	minimo: number, -- o mais leve (a barra sozinha, o halter menor, a primeira placa)
	passo: number,
	padrao: number, -- o que fica no aparelho quando ninguém está usando
	inicio: number, -- força (kg) com a força inicial dos músculos
	halteres: boolean?, -- o peso é de cada halter
	unidade: string?, -- o que aparece no painel (sem isso, "kg")
}

Pesos.EXERCICIOS = {
	Supino = { minimo = 20, passo = 10, padrao = 60, inicio = 40 },
	Agachamento = { minimo = 20, passo = 10, padrao = 60, inicio = 50 },
	RoscaBarra = { minimo = 10, passo = 5, padrao = 20, inicio = 20 },
	-- halteres do rack: o peso é o que ele pegou (não tem - e +); força de cada halter
	RoscaDireta = { minimo = 2, passo = 2, padrao = 10, inicio = 6, halteres = true },
	SupinoHalteres = { minimo = 2, passo = 2, padrao = 10, inicio = 12, halteres = true },
	SupinoInclinado = { minimo = 2, passo = 2, padrao = 10, inicio = 10, halteres = true },
	RoscaScott = { minimo = 5, passo = 5, padrao = 20, inicio = 15 }, -- pilha de 15 placas de 5 kg
	-- máquinas de pilha (15 placas de "passo" kg)
	Puxada = { minimo = 10, passo = 10, padrao = 40, inicio = 30 },
	Desenvolvimento = { minimo = 5, passo = 5, padrao = 20, inicio = 15 },
	TricepsPolia = { minimo = 5, passo = 5, padrao = 15, inicio = 10 },
	MesaFlexora = { minimo = 5, passo = 5, padrao = 20, inicio = 15 },
	Abdominal = { minimo = 5, passo = 5, padrao = 20, inicio = 15 },
	Panturrilha = { minimo = 10, passo = 10, padrao = 40, inicio = 40 },
	-- barra no chão (anilhas de borracha, todas do mesmo tamanho) e rack de desenvolvimento
	LevantamentoTerra = { minimo = 20, passo = 10, padrao = 60, inicio = 60 },
	Arremesso = { minimo = 20, passo = 10, padrao = 40, inicio = 35 },
	RemadaCurvada = { minimo = 20, passo = 10, padrao = 40, inicio = 40 },
	PedraAtlas = { minimo = 20, passo = 10, padrao = 60, inicio = 50 }, -- pedra: cresce com o peso (Pesos.raioPedra)
	EscudoAres = { minimo = 10, passo = 5, padrao = 40, inicio = 25 }, -- o escudo cresce com o peso (Pesos.raioEscudo)
	ColunaHercules = { minimo = 40, passo = 10, padrao = 120, inicio = 45 }, -- os tambores ficam mais compridos
	DesenvolvimentoBarra = { minimo = 20, passo = 10, padrao = 40, inicio = 30 },
	RemadaMaquina = { minimo = 10, passo = 10, padrao = 40, inicio = 35 },
	-- tatame: anilhas em cima da barriga (- e +)
	AbdominalSolo = { minimo = 5, passo = 5, padrao = 10, inicio = 10 },
	-- esteira: o "peso" é a velocidade, em níveis (Pesos.CORRIDA); "inicio" = até onde as pernas de quem começa aguentam
	Corrida = { minimo = 4, passo = 1, padrao = 5.5, inicio = 10, unidade = "km/h" },
} :: { [string]: Config }

-- NÍVEIS DA ESTEIRA: três de caminhada e cinco de corrida (o jeito de correr de cada um: src/client/Corrida.luau).
-- "intervalo" = segundos entre um ganho de estamina e o outro (o mais rápido é o limite do main.server)
Pesos.CORRIDA = {
	{ kmh = 4, nome = "Passeio", intervalo = 2.25 },
	{ kmh = 5.5, nome = "Caminhada", intervalo = 1.65 },
	{ kmh = 7, nome = "Marcha", intervalo = 1.3 },
	{ kmh = 9, nome = "Trote", intervalo = 1 },
	{ kmh = 12, nome = "Corrida leve", intervalo = 0.82 },
	{ kmh = 15, nome = "Corrida", intervalo = 0.72 },
	{ kmh = 18, nome = "Corrida forte", intervalo = 0.65 },
	{ kmh = 22, nome = "Disparada", intervalo = 0.6 },
}
-- o nível dessa velocidade (o mais alto que ela alcança)
function Pesos.nivelCorrida(kmh: number): number
	local nivel = 1
	for n, c in Pesos.CORRIDA do
		if kmh >= c.kmh then
			nivel = n
		end
	end
	return nivel
end

-- o peso máximo das máquinas de - e + (só para não crescer sem fim: dá para passar da força, e aí a repetição falha)
Pesos.LIMITE = 100000

-- ANILHAS das barras (supino, agachamento, rosca com barra): o jogador põe uma de cada lado por vez, até
-- ANILHAS_POR_LADO. Cada peso tem a sua cor e fica maior e mais grossa quanto mais pesada (raio e grossura em
-- relação à anilha de 20 kg da barra). As cores das leves seguem o padrão das competições.
export type Anilha = { kg: number, cor: Color3, raio: number, grossura: number, brilho: boolean? }
Pesos.ANILHAS_POR_LADO = 10
Pesos.ANILHAS = {
	{ kg = 2.5, cor = Color3.fromRGB(236, 236, 236), raio = 0.45, grossura = 0.1 },
	{ kg = 5, cor = Color3.fromRGB(70, 70, 76), raio = 0.55, grossura = 0.12 },
	{ kg = 10, cor = Color3.fromRGB(46, 170, 64), raio = 0.75, grossura = 0.15 },
	{ kg = 15, cor = Color3.fromRGB(226, 200, 40), raio = 0.88, grossura = 0.17 },
	{ kg = 20, cor = Color3.fromRGB(40, 120, 214), raio = 1, grossura = 0.2 },
	{ kg = 25, cor = Color3.fromRGB(212, 40, 40), raio = 1, grossura = 0.24 },
	{ kg = 50, cor = Color3.fromRGB(28, 28, 32), raio = 1.08, grossura = 0.28 },
	{ kg = 100, cor = Color3.fromRGB(140, 70, 204), raio = 1.15, grossura = 0.31 },
	{ kg = 250, cor = Color3.fromRGB(240, 130, 30), raio = 1.22, grossura = 0.34 },
	{ kg = 500, cor = Color3.fromRGB(236, 84, 164), raio = 1.3, grossura = 0.37 },
	{ kg = 1000, cor = Color3.fromRGB(240, 196, 70), raio = 1.38, grossura = 0.4, brilho = true },
	{ kg = 2500, cor = Color3.fromRGB(80, 222, 232), raio = 1.46, grossura = 0.43, brilho = true },
	{ kg = 5000, cor = Color3.fromRGB(250, 250, 255), raio = 1.54, grossura = 0.46, brilho = true },
} :: { Anilha }

function Pesos.anilha(kg: number): Anilha?
	for _, a in Pesos.ANILHAS do
		if a.kg == kg then
			return a
		end
	end
	return nil
end

-- cor de um peso qualquer (halteres, placas): a da maior anilha que ele alcança
function Pesos.cor(kg: number): Color3
	local cor = Pesos.ANILHAS[1].cor
	for _, a in Pesos.ANILHAS do
		if kg >= a.kg then
			cor = a.cor
		end
	end
	return cor
end

-- anilhas de um lado para chegar em "porLado" kg (as mais pesadas primeiro, no máximo ANILHAS_POR_LADO)
function Pesos.montar(porLado: number): { number }
	local lista = {}
	for i = #Pesos.ANILHAS, 1, -1 do
		local a = Pesos.ANILHAS[i]
		while porLado >= a.kg - 1e-6 and #lista < Pesos.ANILHAS_POR_LADO do
			porLado -= a.kg
			table.insert(lista, a.kg)
		end
	end
	return lista
end

-- raio da pedra (studs, corpo de escala 1). Cresce com a raiz cúbica do peso (como uma pedra de verdade: o dobro
-- do peso não é o dobro da largura), do mínimo aos 20 kg até o máximo; dali para cima só o peso aumenta.
Pesos.PEDRA_MINIMO, Pesos.PEDRA_MAXIMO = 0.55, 1.3
Pesos.PEDRA_KG_MAXIMO = 5000
function Pesos.raioPedra(kg: number): number
	local function lado(k: number): number
		return k ^ (1 / 3)
	end
	local f = (lado(kg) - lado(20)) / (lado(Pesos.PEDRA_KG_MAXIMO) - lado(20))
	return Pesos.PEDRA_MINIMO + (Pesos.PEDRA_MAXIMO - Pesos.PEDRA_MINIMO) * math.clamp(f, 0, 1)
end

-- 0 (kg mínimo) a 1 (kgMaximo ou mais), pela raiz cúbica: o tamanho dos equipamentos mitológicos
function Pesos.fracao(kg: number, minimo: number, kgMaximo: number): number
	return math.clamp((kg ^ (1 / 3) - minimo ^ (1 / 3)) / (kgMaximo ^ (1 / 3) - minimo ^ (1 / 3)), 0, 1)
end
function Pesos.raioEscudo(kg: number): number
	return 1.7 + 0.8 * Pesos.fracao(kg, 10, 2500)
end
function Pesos.tamborColuna(kg: number): number -- comprimento de cada lado
	return 1.9 + 1.4 * Pesos.fracao(kg, 40, 5000)
end

function Pesos.somar(lista: { number }): number
	local total = 0
	for _, kg in lista do
		total += kg
	end
	return total
end

-- Força (kg) do jogador neste exercício: a média da força dos músculos que ele treina
function Pesos.forca(exercicio: string, xp: { [string]: number }): number
	local soma, total = 0, 0
	for musculo, peso in Musculos.EXERCICIOS[exercicio].pesos do
		soma += Musculos.forca(xp[musculo] or 0) * peso
		total += peso
	end
	local media = if total > 0 then soma / total else Musculos.FORCA_INICIAL
	return Pesos.EXERCICIOS[exercicio].inicio * media / Musculos.FORCA_INICIAL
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
	assert(Pesos.forca("Supino", {}) == 40, "Pesos: força inicial = inicio")
	assert(Pesos.nivelCorrida(4) == 1 and Pesos.nivelCorrida(9) == 4 and Pesos.nivelCorrida(22) == 8, "Pesos: níveis da esteira")
	local lista = Pesos.montar(37.5)
	assert(#lista == 3 and lista[1] == 25 and Pesos.somar(lista) == 37.5, "Pesos: montar anilhas")
	assert(#Pesos.montar(1e6) == Pesos.ANILHAS_POR_LADO, "Pesos: no máximo 10 anilhas por lado")
end

return Pesos
