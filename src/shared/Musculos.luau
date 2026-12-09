--!strict
-- Regras dos músculos, usadas pelo servidor e pelo cliente.
-- Mude os números aqui para deixar o crescimento mais rápido ou mais lento.

local Musculos = {}

-- Todas as cabeças de músculo do jogo (o formato 3D de cada uma fica em MusculosForma).
Musculos.LISTA = {
	"PeitoralClavicular", "PeitoralEsternal",
	"DeltoideAnterior", "DeltoideLateral", "DeltoidePosterior", "TrapezioSuperior",
	"Trapezio", "Dorsal",
	"BicepsLongo", "BicepsCurto", "TricepsLateral", "TricepsLongo", "TricepsMedial",
	"Braquiorradial", "FlexoresAntebraco", "ExtensoresAntebraco",
	"Abdomen", "Obliquos",
	"Gluteo", "RetoFemoral", "VastoLateral", "VastoMedial", "Adutores", "BicepsFemoral", "Semitendinoso",
	"GastrocnemioMedial", "GastrocnemioLateral", "Soleo", "TibialAnterior",
}

export type Categoria = {
	nome: string,
	cor: Color3,
	musculos: { string },
}

-- Como os músculos aparecem agrupados na tela.
Musculos.CATEGORIAS = {
	{ nome = "Peito", cor = Color3.fromRGB(235, 87, 87), musculos = { "PeitoralClavicular", "PeitoralEsternal" } },
	{ nome = "Ombros", cor = Color3.fromRGB(242, 153, 74), musculos = { "DeltoideAnterior", "DeltoideLateral", "DeltoidePosterior", "TrapezioSuperior" } },
	{ nome = "Costas", cor = Color3.fromRGB(155, 81, 224), musculos = { "Trapezio", "Dorsal" } },
	{ nome = "Braços", cor = Color3.fromRGB(242, 201, 76), musculos = { "BicepsLongo", "BicepsCurto", "TricepsLateral", "TricepsLongo", "TricepsMedial", "Braquiorradial", "FlexoresAntebraco", "ExtensoresAntebraco" } },
	{ nome = "Abdômen", cor = Color3.fromRGB(111, 207, 151), musculos = { "Abdomen", "Obliquos" } },
	{ nome = "Pernas", cor = Color3.fromRGB(86, 204, 242), musculos = { "Gluteo", "RetoFemoral", "VastoLateral", "VastoMedial", "Adutores", "BicepsFemoral", "Semitendinoso" } },
	{ nome = "Panturrilhas", cor = Color3.fromRGB(47, 128, 237), musculos = { "GastrocnemioMedial", "GastrocnemioLateral", "Soleo", "TibialAnterior" } },
} :: { Categoria }

export type Exercicio = {
	nome: string,
	pesos: { [string]: number }, -- quanto cada músculo ganha por repetição
}

-- Cada aparelho treina músculos diferentes, como na vida real.
Musculos.EXERCICIOS = {
	Supino = { nome = "Supino", pesos = {
		PeitoralEsternal = 1, PeitoralClavicular = 0.6, DeltoideAnterior = 0.5,
		TricepsLateral = 0.4, TricepsLongo = 0.3, TricepsMedial = 0.4,
	} },
	RoscaDireta = { nome = "Rosca direta", pesos = {
		BicepsLongo = 1, BicepsCurto = 1, Braquiorradial = 0.6, FlexoresAntebraco = 0.6,
	} },
	RoscaBarra = { nome = "Rosca com barra", pesos = {
		BicepsLongo = 1, BicepsCurto = 1, Braquiorradial = 0.5, FlexoresAntebraco = 0.7,
	} },
	SupinoHalteres = { nome = "Supino reto com halteres", pesos = {
		PeitoralEsternal = 1, PeitoralClavicular = 0.6, DeltoideAnterior = 0.5,
		TricepsLateral = 0.3, TricepsLongo = 0.2, TricepsMedial = 0.3,
	} },
	SupinoInclinado = { nome = "Supino inclinado com halteres", pesos = { -- o banco inclinado puxa a parte de cima do peito
		PeitoralClavicular = 1, PeitoralEsternal = 0.6, DeltoideAnterior = 0.7,
		TricepsLateral = 0.3, TricepsLongo = 0.2, TricepsMedial = 0.3,
	} },
	RoscaScott = { nome = "Rosca Scott", pesos = { -- braço apoiado: trabalha mais a cabeça curta
		BicepsCurto = 1, BicepsLongo = 0.7, Braquiorradial = 0.6, FlexoresAntebraco = 0.4,
	} },
	Agachamento = { nome = "Agachamento", pesos = {
		VastoLateral = 1, VastoMedial = 1, RetoFemoral = 0.8, Gluteo = 0.9, Adutores = 0.6,
		BicepsFemoral = 0.3, Semitendinoso = 0.3, Soleo = 0.2, Abdomen = 0.2, Obliquos = 0.2,
	} },
	Puxada = { nome = "Puxada alta", pesos = {
		Dorsal = 1, Trapezio = 0.6, DeltoidePosterior = 0.5, BicepsLongo = 0.4, BicepsCurto = 0.4, FlexoresAntebraco = 0.3,
	} },
	Desenvolvimento = { nome = "Desenvolvimento", pesos = {
		DeltoideAnterior = 1, DeltoideLateral = 0.9, TrapezioSuperior = 0.6, TricepsLateral = 0.3,
	} },
	TricepsPolia = { nome = "Tríceps na polia", pesos = {
		TricepsLateral = 1, TricepsLongo = 1, TricepsMedial = 1, ExtensoresAntebraco = 0.4,
	} },
	MesaFlexora = { nome = "Mesa flexora", pesos = {
		BicepsFemoral = 1, Semitendinoso = 1, GastrocnemioMedial = 0.3, GastrocnemioLateral = 0.3,
	} },
	Abdominal = { nome = "Abdominal", pesos = {
		Abdomen = 1, Obliquos = 0.7,
	} },
	Panturrilha = { nome = "Panturrilha em pé", pesos = {
		GastrocnemioMedial = 1, GastrocnemioLateral = 1, Soleo = 0.8, TibialAnterior = 0.3,
	} },
} :: { [string]: Exercicio }

-- Quantos pontos de treino para chegar a ~63% do tamanho máximo.
-- O crescimento desacelera com o tempo, como na vida real.
Musculos.PONTOS_PARA_CRESCER = 300

-- Multiplicador de pontos por repetição (15 = progressão rápida para testar).
Musculos.PONTOS_POR_REP = 15

Musculos.NIVEL_MAXIMO = 100

-- Quanto do tamanho máximo o músculo já atingiu (0 a 1).
function Musculos.fracao(xp: number): number
	return 1 - math.exp(-math.max(xp, 0) / Musculos.PONTOS_PARA_CRESCER)
end

-- Progressão de cada músculo (o formato e a direção do crescimento ficam em tools/gerar_corpo.py).
--   velocidade: 1 = normal, 2 = cresce duas vezes mais rápido
--   maximo:     tamanho máximo (1 = 100% do que o osso foi feito para crescer)
--   curva:      1 = cresce rápido no começo; 1.5 = começa devagar e acelera (curva em S suave)
export type Progressao = { velocidade: number, maximo: number, curva: number }
Musculos.PROGRESSAO_PADRAO = { velocidade = 1, maximo = 1, curva = 1 } :: Progressao
Musculos.PROGRESSAO = {
	PeitoralClavicular = { velocidade = 0.8, maximo = 1, curva = 1.2 },
	PeitoralEsternal = { velocidade = 1, maximo = 1, curva = 1.2 },
	BicepsLongo = { velocidade = 1, maximo = 1, curva = 1.1 },
	BicepsCurto = { velocidade = 1, maximo = 1, curva = 1.1 },
	DeltoideAnterior = { velocidade = 1, maximo = 1, curva = 1.1 },
	DeltoideLateral = { velocidade = 0.8, maximo = 1, curva = 1.2 },
	DeltoidePosterior = { velocidade = 0.7, maximo = 1, curva = 1.2 },
} :: { [string]: Progressao }

-- Depois de chegar no tamanho do modelo, o músculo continua crescendo devagar, para sempre.
Musculos.CRESCIMENTO_SEM_FIM = 0.08

-- Tamanho visual do músculo (0 = como nasceu, 1 = igual ao modelo, depois continua subindo).
function Musculos.tamanho(musculo: string, xp: number): number
	local p = Musculos.PROGRESSAO[musculo] or Musculos.PROGRESSAO_PADRAO
	local x = math.max(xp, 0) * p.velocidade / Musculos.PONTOS_PARA_CRESCER
	local f = 1 - math.exp(-x)
	return p.maximo * f ^ p.curva + Musculos.CRESCIMENTO_SEM_FIM * math.log(1 + x)
end

-- Regiões do painel de teste (só no Studio), na ordem dos botões.
Musculos.REGIOES_TESTE = {
	Peitoral = { "PeitoralClavicular", "PeitoralEsternal" },
	Biceps = { "BicepsLongo", "BicepsCurto" },
	Deltoide = { "DeltoideAnterior", "DeltoideLateral", "DeltoidePosterior" },
	Costas = { "TrapezioSuperior", "Trapezio", "Dorsal" },
	Triceps = { "TricepsLongo", "TricepsLateral", "TricepsMedial" },
	Antebraco = { "Braquiorradial", "FlexoresAntebraco", "ExtensoresAntebraco" },
} :: { [string]: { string } }
-- "Todos" = todos os músculos do jogo de uma vez.
Musculos.REGIOES_TESTE.Todos = table.clone(Musculos.LISTA)
Musculos.ORDEM_TESTE = { "Todos", "Peitoral", "Biceps", "Deltoide", "Costas", "Triceps", "Antebraco" }

function Musculos.nivelDaFracao(fracao: number): number
	return 1 + math.floor((Musculos.NIVEL_MAXIMO - 1) * math.clamp(fracao, 0, 1))
end

function Musculos.nivel(xp: number): number
	return Musculos.nivelDaFracao(Musculos.fracao(xp))
end

-- Nome do atributo do jogador que guarda os pontos de um músculo.
function Musculos.atributo(musculo: string): string
	return "XP_" .. musculo
end

return Musculos
