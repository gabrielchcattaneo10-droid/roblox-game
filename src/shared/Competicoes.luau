--!strict
-- REGRAS das provas do Olimpo, iguais na prova individual e na competição oficial (as duas categorias, os horários e os
-- rivais estão em Eventos.luau; quem roda é src/server/Competicoes.luau, com um arquivo por prova).
--   Powerlifting    três levantamentos, três tentativas; ganha o maior TOTAL em quilos.
--   Fisiculturismo  poses no palco; a nota sai só dos músculos de verdade e de fazer a pose pedida.
--   Strongman       quatro provas diferentes com a mesma carga para todos; ganha a soma dos pontos.
-- Classe, bênção, acessório e estamina não mudam nada em nenhuma prova.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Musculos = require(Shared:WaitForChild("Musculos"))
local MusculosConfig = require(Shared:WaitForChild("MusculosConfig"))

local Competicoes = {}

Competicoes.PREPARO = 6 -- segundos entre chegar à arena e a prova individual começar
Competicoes.PARTICIPACAO = 2000 -- competição oficial: quem termina com marca válida

export type Prova = { id: string, regras: { string } }
Competicoes.LISTA = {
	{
		id = "Powerlifting",
		regras = {
			"Escolha a carga de cada tentativa. Depois de acertar ou errar, a carga não pode baixar.",
			"O juiz dá três ordens. Clique (ou E) logo depois de cada uma: cada ordem certa acende uma luz branca.",
			"Precisa de duas luzes brancas. Com três, dá para passar 8% da sua força; com duas, só até a sua força.",
			"Vale a melhor carga de cada levantamento. Sem carga válida nos três, não há total.",
		},
	},
	{
		id = "Fisiculturismo",
		regras = {
			"Volume (40): o tamanho médio dos músculos. Simetria (20): quanto os grupos estão no mesmo nível.",
			"Proporção (15): equilíbrio entre parte de cima e pernas, e entre frente e costas.",
			"Poses (25): os músculos que cada pose mostra, vezes a execução (acertar a pose e ser rápido).",
			"Três juízes dão a nota, cada um com o seu olhar. No campeonato, cada atleta disputa na categoria do seu físico.",
		},
	},
	{
		id = "Strongman",
		regras = {
			"A carga é a mesma para todos: 60% da força do atleta mais fraco em cada prova.",
			"Pedra e Coluna: repetições em 45 segundos. Escudo: tempo sustentando. Transporte: metros em 40 segundos.",
			"Em cada prova, o 1º lugar leva tantos pontos quantos forem os atletas, o 2º um a menos, e assim por diante.",
			"O recorde usa o índice (carga vezes trabalho de cada prova), que compara dias diferentes.",
		},
	},
	{
		id = "Escadaria",
		regras = {
			"Todos carregam o mesmo mundo de pedra e saem do mesmo degrau. Força, classe e itens não contam.",
			"Alterne esquerda e direita (A / D) no ritmo. Rápido demais, o fôlego acaba e você cai.",
			"Pare nos patamares para respirar: neles não se escorrega.",
			"Vale a maior altura alcançada em dois minutos. A escada não tem fim.",
		},
	},
} :: { Prova }
Competicoes.POR_ID = {} :: { [string]: Prova }
for _, p in Competicoes.LISTA do
	Competicoes.POR_ID[p.id] = p
end

-- ------------------------------------------------------------------------------------------------ powerlifting
Competicoes.LEVANTAMENTOS = {
	{ exercicio = "Agachamento", nome = "Agachamento", ordens = { "AGACHE!", "SUBA!", "GUARDE!" } },
	{ exercicio = "Supino", nome = "Supino", ordens = { "DESÇA!", "EMPURRE!", "GUARDE!" } },
	{ exercicio = "LevantamentoTerra", nome = "Levantamento terra", ordens = { "PUXE!", "TRAVE!", "GUARDE!" } },
}
Competicoes.TENTATIVAS = 3
Competicoes.ESCOLHA = 15 -- segundos para escolher a carga (acaba antes se todos confirmarem)
Competicoes.REACAO = 0.9 -- segundos para clicar depois da ordem
-- até quanto da força a barra sobe, pelas luzes brancas (com menos de duas a tentativa é nula)
Competicoes.LIMITE_LUZES = { [2] = 1, [3] = 1.08 }
function Competicoes.valida(luzes: number, relacao: number): boolean
	local limite = Competicoes.LIMITE_LUZES[luzes]
	return limite ~= nil and relacao <= limite + 1e-6
end
-- de quanto em quanto a carga muda (sempre dá para montar com as anilhas: múltiplos de 5)
function Competicoes.passoCarga(forca: number): number
	return math.max(5, math.floor(forca * 0.01 / 5) * 5)
end

-- ---------------------------------------------------------------------------------------------- fisiculturismo
export type Pose = { id: string, nome: string, grupos: { string } }
Competicoes.POSES = {
	{ id = "DuploBiceps", nome = "Duplo bíceps de frente", grupos = { "Biceps", "Triceps", "Ombros", "Antebracos" } },
	{ id = "DuploBicepsCostas", nome = "Duplo bíceps de costas", grupos = { "Costas", "Biceps", "Ombros", "Panturrilhas" } },
	{ id = "Expansao", nome = "Expansão de frente", grupos = { "Costas", "Ombros", "Triceps" } },
	{ id = "PeitoLateral", nome = "Peito de lado", grupos = { "Peitoral", "Biceps", "Panturrilhas" } },
	{ id = "MaisMusculoso", nome = "Mais musculoso", grupos = { "Ombros", "Peitoral", "Antebracos", "Abdomen" } },
	{ id = "TricepsLateral", nome = "Tríceps de lado", grupos = { "Triceps", "Posteriores", "Gluteos" } },
	{ id = "AbdomenCoxa", nome = "Abdômen e coxa", grupos = { "Abdomen", "Quadriceps" } },
} :: { Pose }
Competicoes.POSES_POR_ID = {} :: { [string]: Pose }
for _, p in Competicoes.POSES do
	Competicoes.POSES_POR_ID[p.id] = p
end
Competicoes.RODADAS_POSE = 5
Competicoes.TEMPO_POSE = 9 -- segundos de cada pose
-- categorias pelo volume (0 a 100): só se compara quem está no mesmo estágio
Competicoes.CATEGORIAS = {
	{ nome = "Iniciante", ate = 25 },
	{ nome = "Intermediário", ate = 50 },
	{ nome = "Avançado", ate = 75 },
	{ nome = "Olímpico", ate = math.huge },
}
function Competicoes.categoria(volume: number): number
	for k, c in Competicoes.CATEGORIAS do
		if volume < c.ate then
			return k
		end
	end
	return #Competicoes.CATEGORIAS
end

local SUPERIOR = { "Peitoral", "Costas", "Ombros", "Biceps", "Triceps", "Antebracos" }
local INFERIOR = { "Quadriceps", "Posteriores", "Gluteos", "Panturrilhas" }
local FRENTE = { "Peitoral", "Abdomen", "Quadriceps", "Biceps" }
local TRAS = { "Costas", "Posteriores", "Gluteos", "Triceps" }

export type Corpo = { grupos: { [string]: number }, volume: number, simetria: number, proporcao: number }
-- notas de 0 a 100 só com a força ganha em cada músculo (120% do tamanho do modelo = 100)
function Competicoes.avaliar(xp: { [string]: number }): Corpo
	local grupos: { [string]: number } = {}
	local soma, n = 0, 0
	for _, g in MusculosConfig.GRUPOS do
		local s = 0
		for _, musculo in g.musculos do
			s += Musculos.tamanho(musculo, xp[musculo] or 0)
		end
		grupos[g.id] = math.clamp(s / #g.musculos / 1.2, 0, 1) * 100
		soma += grupos[g.id]
		n += 1
	end
	local volume = soma / n
	local desvio = 0
	for _, v in grupos do
		desvio += (v - volume) ^ 2
	end
	desvio = math.sqrt(desvio / n)
	local function media(lista: { string }): number
		local s, k = 0, 0
		for _, id in lista do
			if grupos[id] then
				s += grupos[id]
				k += 1
			end
		end
		return if k > 0 then s / k else 0
	end
	local function equilibrio(a: number, b: number): number
		local maior = math.max(a, b)
		return if maior < 1 then 0 else math.min(a, b) / maior
	end
	return {
		grupos = grupos,
		volume = volume,
		-- quem ainda não tem músculo não ganha nota por ser "igual" (o corpo inicial é todo igual)
		simetria = if volume < 1 then 0 else math.clamp(1 - desvio / volume, 0, 1) * 100,
		proporcao = 50 * (equilibrio(media(SUPERIOR), media(INFERIOR)) + equilibrio(media(FRENTE), media(TRAS))),
	}
end
function Competicoes.musculosDaPose(corpo: Corpo, pose: string): number
	local p = Competicoes.POSES_POR_ID[pose]
	local s = 0
	for _, id in p.grupos do
		s += corpo.grupos[id] or 0
	end
	return s / #p.grupos
end
-- execução de uma pose: 60% por acertar, até 40% pela rapidez (cheio até 1,5 s, zero a partir de 6 s)
function Competicoes.execucao(certa: boolean, demora: number): number
	return if certa then 0.6 + 0.4 * math.clamp((6 - demora) / 4.5, 0, 1) else 0
end
function Competicoes.notaFinal(corpo: Corpo, poses: number): number
	return 0.4 * corpo.volume + 0.2 * corpo.simetria + 0.15 * corpo.proporcao + 0.25 * poses
end

-- OS JUÍZES: cada um pesa os critérios do seu jeito, e a média dos três é exatamente a nota final
Competicoes.JUIZES = {
	{ nome = "Ares", olhar = "o volume", volume = 0.55, simetria = 0.1, proporcao = 0.1, poses = 0.25 },
	{ nome = "Atena", olhar = "a harmonia", volume = 0.25, simetria = 0.35, proporcao = 0.25, poses = 0.15 },
	{ nome = "Apolo", olhar = "a apresentação", volume = 0.4, simetria = 0.15, proporcao = 0.1, poses = 0.35 },
}
export type Parecer = { nome: string, nota: number, texto: string }
function Competicoes.pareceres(corpo: Corpo, poses: number): { Parecer }
	local fraco, forte = nil, nil
	for _, g in MusculosConfig.GRUPOS do
		if not fraco or corpo.grupos[g.id] < corpo.grupos[fraco] then
			fraco = g.id
		end
		if not forte or corpo.grupos[g.id] > corpo.grupos[forte] then
			forte = g.id
		end
	end
	local function nome(id: string): string
		return MusculosConfig.POR_ID[id].nome:lower()
	end
	local textos = {
		Ares = if corpo.volume < 20 then "Falta músculo. Volte ao ferro." else `Ponto forte: {nome(forte :: string)}. Ponto fraco: {nome(fraco :: string)}.`,
		Atena = if corpo.volume < 1 then "Ainda não há o que comparar." elseif corpo.simetria < 70 then `Corpo desigual: treine {nome(fraco :: string)}.` elseif corpo.proporcao < 80 then "Equilibre a parte de cima com as pernas." else "Linhas em harmonia.",
		Apolo = if poses >= 0.75 * corpo.volume then "Poses firmes e no tempo certo." elseif poses >= 0.4 * corpo.volume then "Arme a pose mais depressa." else "Preste atenção na pose pedida.",
	}
	local lista = {}
	for _, j in Competicoes.JUIZES do
		table.insert(lista, { nome = j.nome, texto = textos[j.nome], nota = j.volume * corpo.volume + j.simetria * corpo.simetria + j.proporcao * corpo.proporcao + j.poses * poses })
	end
	return lista
end

-- --------------------------------------------------------------------------------------------------- strongman
Competicoes.CARGA_STRONGMAN = 0.6
Competicoes.TEMPO_REPS = 45
Competicoes.TEMPO_TRANSPORTE = 40
Competicoes.TEMPO_ESCUDO = 60

do
	for _, p in Competicoes.POSES do
		for _, g in p.grupos do
			assert(MusculosConfig.POR_ID[g], "Competicoes: grupo desconhecido na pose: " .. g)
		end
	end
	for _, lista in { SUPERIOR, INFERIOR, FRENTE, TRAS } do
		for _, g in lista do
			assert(MusculosConfig.POR_ID[g], "Competicoes: grupo desconhecido: " .. g)
		end
	end
	assert(not Competicoes.valida(1, 0.5) and Competicoes.valida(2, 1) and not Competicoes.valida(2, 1.05) and Competicoes.valida(3, 1.08), "Competicoes: luzes")
	local zero = Competicoes.avaliar({})
	assert(zero.volume == 0 and zero.simetria == 0 and Competicoes.notaFinal(zero, 0) == 0, "Competicoes: corpo inicial")
	local igual = {}
	for _, m in Musculos.LISTA do
		igual[m] = 300
	end
	local corpo = Competicoes.avaliar(igual)
	local soma = 0
	for _, p in Competicoes.pareceres(corpo, 40) do
		soma += p.nota / #Competicoes.JUIZES
	end
	assert(math.abs(soma - Competicoes.notaFinal(corpo, 40)) < 1e-6, "Competicoes: a média dos juízes é a nota final")
	assert(corpo.simetria > 80 and corpo.proporcao > 85 and corpo.volume > 30 and corpo.volume < 100, "Competicoes: corpo equilibrado")
end

return Competicoes
