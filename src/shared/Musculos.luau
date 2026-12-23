--!strict
-- Regras dos músculos, usadas pelo servidor e pelo cliente.
-- Mude os números aqui para deixar o crescimento mais rápido ou mais lento.

local Musculos = {}

-- Todas as cabeças de músculo do jogo (cada grupo de src/shared/MusculosConfig.luau junta algumas delas).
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
	-- atrás do Pensador e na área de costas (barra no chão, tatame, rack de desenvolvimento, remadas)
	LevantamentoTerra = { nome = "Levantamento terra", pesos = {
		Gluteo = 1, BicepsFemoral = 0.9, Semitendinoso = 0.9, Trapezio = 0.6, TrapezioSuperior = 0.5, Dorsal = 0.5,
		VastoLateral = 0.5, VastoMedial = 0.4, FlexoresAntebraco = 0.7, Abdomen = 0.3,
	} },
	Arremesso = { nome = "Arremesso", pesos = {
		Gluteo = 0.9, VastoLateral = 0.8, VastoMedial = 0.7, RetoFemoral = 0.6, BicepsFemoral = 0.5, TrapezioSuperior = 0.9,
		Trapezio = 0.6, DeltoideAnterior = 0.8, DeltoideLateral = 0.6, TricepsLongo = 0.4, TricepsLateral = 0.4,
		GastrocnemioMedial = 0.3, GastrocnemioLateral = 0.3, Abdomen = 0.3,
	} },
	-- pedra gigante abraçada do chão até o peito
	PedraAtlas = { nome = "Pedra de Atlas", pesos = {
		Gluteo = 1, BicepsFemoral = 0.8, Semitendinoso = 0.8, Trapezio = 0.7, TrapezioSuperior = 0.5, Dorsal = 0.7,
		VastoLateral = 0.6, VastoMedial = 0.5, BicepsLongo = 0.5, BicepsCurto = 0.5, FlexoresAntebraco = 0.8, Abdomen = 0.5,
	} },
	AbdominalSolo = { nome = "Abdominal com anilha", pesos = {
		Abdomen = 1, Obliquos = 0.6, RetoFemoral = 0.3,
	} },
	DesenvolvimentoBarra = { nome = "Desenvolvimento com barra", pesos = {
		DeltoideAnterior = 1, DeltoideLateral = 0.8, TrapezioSuperior = 0.6, TricepsLateral = 0.5, TricepsLongo = 0.4,
		TricepsMedial = 0.4, PeitoralClavicular = 0.3,
	} },
	RemadaMaquina = { nome = "Remada na máquina", pesos = {
		Dorsal = 1, Trapezio = 0.9, DeltoidePosterior = 0.7, BicepsLongo = 0.4, BicepsCurto = 0.4, Braquiorradial = 0.3,
	} },
	RemadaCurvada = { nome = "Remada curvada", pesos = {
		Dorsal = 1, Trapezio = 0.9, DeltoidePosterior = 0.6, BicepsLongo = 0.4, BicepsCurto = 0.4, Braquiorradial = 0.4,
		FlexoresAntebraco = 0.4, BicepsFemoral = 0.3, Gluteo = 0.2,
	} },
	Panturrilha = { nome = "Panturrilha em pé", pesos = {
		GastrocnemioMedial = 1, GastrocnemioLateral = 1, Soleo = 0.8, TibialAnterior = 0.3,
	} },
	-- esteira: conta sozinho enquanto corre (mais rápido = mais vezes por segundo), então cada vez vale pouco
	Corrida = { nome = "Corrida na esteira", pesos = {
		Soleo = 0.5, GastrocnemioMedial = 0.45, GastrocnemioLateral = 0.45, TibialAnterior = 0.3,
		VastoLateral = 0.3, VastoMedial = 0.3, RetoFemoral = 0.3, BicepsFemoral = 0.3, Semitendinoso = 0.3,
		Gluteo = 0.35, Abdomen = 0.1,
	} },
	-- equipamentos mitológicos (src/client/EscudoAres.luau e COLUNA em barra.client.luau)
	EscudoAres = { nome = "Escudo de Ares", pesos = { -- empurrar e sustentar na frente: ombros e braços
		DeltoideAnterior = 1, DeltoideLateral = 0.6, TricepsLateral = 0.6, TricepsLongo = 0.5, TricepsMedial = 0.6,
		PeitoralClavicular = 0.5, TrapezioSuperior = 0.4, ExtensoresAntebraco = 0.5, Abdomen = 0.4, Obliquos = 0.3,
	} },
	ColunaHercules = { nome = "Coluna de Hércules", pesos = { -- do chão até acima da cabeça: o corpo inteiro
		Gluteo = 0.8, RetoFemoral = 0.6, VastoLateral = 0.6, VastoMedial = 0.6, BicepsFemoral = 0.6, Semitendinoso = 0.6, Adutores = 0.4,
		Trapezio = 0.8, TrapezioSuperior = 0.9, Dorsal = 0.6, DeltoideAnterior = 0.8, DeltoideLateral = 0.7,
		TricepsLateral = 0.5, TricepsLongo = 0.5, TricepsMedial = 0.5, FlexoresAntebraco = 0.7, Braquiorradial = 0.5,
		Abdomen = 0.5, Obliquos = 0.5,
	} },
} :: { [string]: Exercicio }

-- Quantos pontos de treino para chegar a ~63% do tamanho máximo.
-- O crescimento desacelera com o tempo, como na vida real.
Musculos.PONTOS_PARA_CRESCER = 300

-- FORÇA de cada músculo: começa em FORCA_INICIAL e o treino soma (o perfil guarda em "xp" o quanto já ganhou).
Musculos.FORCA_INICIAL = 10
-- Na falha (peso = força) cada repetição soma GANHO da força do músculo (1%). O ganho é proporcional ao peso e
-- cai muito longe da falha: com metade da força ganha ~6% disso, com 80% ~41%.
Musculos.GANHO = 0.01

function Musculos.forca(xp: number): number
	return Musculos.FORCA_INICIAL + math.max(xp, 0)
end

-- Quanto uma repetição soma na força de um músculo com força "forca", levantando "relacao" (peso / força máxima
-- no exercício, 0 a 1): o peso (relacao * forca) vezes o quanto está perto da falha (relacao³).
function Musculos.ganho(forca: number, relacao: number): number
	return Musculos.GANHO * forca * math.clamp(relacao, 0, 1) ^ 4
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

-- conferência rápida (roda quando o módulo carrega): força 1 levantando 1 ganha pouco; força 100 com 50 ganha
-- bem menos que com 80, e com 100 mais ainda
do
	local g50, g80, g100 = Musculos.ganho(100, 0.5), Musculos.ganho(100, 0.8), Musculos.ganho(100, 1)
	assert(Musculos.ganho(1, 1) == 0.01 and g50 < g80 and g80 < g100 and g100 == 1, "Musculos: ganho por repetição")
end

-- Nome do atributo do jogador que guarda os pontos de um músculo.
function Musculos.atributo(musculo: string): string
	return "XP_" .. musculo
end

return Musculos
