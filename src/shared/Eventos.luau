--!strict
-- EVENTOS DO OLYMPUS: a ficha das quatro modalidades e das duas categorias.
--   PROVA INDIVIDUAL (PvE)   sempre aberta: um jogador contra três rivais (src/server/Rivais.luau), em três níveis.
--   COMPETIÇÃO OFICIAL (PvP) uma edição por hora de cada modalidade, no relógio UTC, igual em todos os servidores
--                            (src/server/Oficial.luau): inscrição, preparação, prova, resultado e registro.
-- A regra de cada prova é a MESMA nas duas (src/shared/Competicoes.luau e Escadaria.luau).

local Eventos = {}

export type Modalidade = {
	id: string,
	individual: string, -- o nome da prova individual
	oficial: string, -- o nome da competição
	arena: string,
	minuto: number, -- a hora em que as inscrições fecham, em minutos depois da hora cheia
	minimo: number,
	maximo: number, -- por bateria (as vagas da arena); quem passa disso forma outra bateria
	unidade: string,
	resumo: string,
	premios: { number },
}

Eventos.LISTA = {
	{ id = "Powerlifting", individual = "Prova de Powerlifting", oficial = "Campeonato de Powerlifting", arena = "Palestra", minuto = 25, minimo = 2, maximo = 4, unidade = "kg",
		resumo = "Agachamento, supino e levantamento terra. Vence o maior total.", premios = { 25000, 15000, 9000 } },
	{ id = "Fisiculturismo", individual = "Prova de Fisiculturismo", oficial = "Campeonato de Fisiculturismo", arena = "Teatro de Apolo", minuto = 5, minimo = 2, maximo = 6, unidade = "pontos",
		resumo = "Cinco poses diante dos juízes. A nota vem do corpo e da execução.", premios = { 25000, 15000, 9000 } },
	{ id = "Strongman", individual = "Prova de Strongman", oficial = "Torneio Strongman", arena = "Estádio de Hércules", minuto = 35, minimo = 2, maximo = 4, unidade = "índice",
		resumo = "Pedra de Atlas, Escudo de Ares, canga e Coluna de Hércules.", premios = { 25000, 15000, 9000 } },
	{ id = "Escadaria", individual = "Escadaria do Olimpo", oficial = "Ascensão Mundial do Olimpo", arena = "Escadaria do Olimpo", minuto = 55, minimo = 2, maximo = 10, unidade = "m",
		resumo = "O mesmo mundo de pedra nas costas de todos. Vence quem sobe mais alto.", premios = { 30000, 18000, 10000 } },
} :: { Modalidade }
Eventos.POR_ID = {} :: { [string]: Modalidade }
for _, m in Eventos.LISTA do
	Eventos.POR_ID[m.id] = m
end

-- ------------------------------------------------------------------------------------------- competição oficial
Eventos.CICLO = 3600
Eventos.INSCRICAO = 180 -- segundos de inscrição antes da hora marcada
Eventos.AVISO = 30 -- quando faltam tantos segundos, os inscritos são avisados
Eventos.CHEGADA = 25 -- do fechamento ao começo, quando todos já estão no mesmo servidor
Eventos.CHEGADA_VIAGEM = 75 -- idem, quando há gente viajando para o servidor da arena
Eventos.RESULTADO = 14
Eventos.INSCRITOS_MAXIMO = 80 -- por edição, somando todos os servidores

-- as fases de uma edição, nesta ordem (Workspace.Oficial_<id> guarda a de agora)
Eventos.FASES = { "Scheduled", "RegistrationOpen", "RegistrationClosed", "Preparing", "InProgress", "Results", "Finished" }
Eventos.NOME_FASE = {
	Scheduled = "Anunciada",
	RegistrationOpen = "Inscrições abertas",
	RegistrationClosed = "Inscrições encerradas",
	Preparing = "Preparação dos atletas",
	InProgress = "Em disputa",
	Results = "Resultado",
	Finished = "Encerrada",
} :: { [string]: string }

-- a hora marcada (fim das inscrições) da edição que vale agora: a que ainda não fechou
function Eventos.edicao(id: string, agora: number): number
	local minuto = Eventos.POR_ID[id].minuto * 60
	return math.ceil((agora - minuto) / Eventos.CICLO) * Eventos.CICLO + minuto
end
-- quantas baterias, e de que tamanho: o mais parelho possível, sem passar do máximo
function Eventos.baterias(inscritos: number, maximo: number): { number }
	local n = math.ceil(inscritos / maximo)
	local lista = {}
	for k = 1, n do
		lista[k] = inscritos // n + (if k <= inscritos % n then 1 else 0)
	end
	return lista
end

-- --------------------------------------------------------------------------------------------- prova individual
export type Nivel = {
	id: string, nome: string,
	forca: number, -- a força dos rivais, em relação à do jogador
	ousadia: { number }, -- powerlifting: a fração da própria força em cada tentativa
	erro: number, -- chance de errar uma ordem, uma pose ou uma correção
	demora: { number }, -- fisiculturismo: segundos para armar a pose
	pausa: { number }, -- strongman: segundos parado entre repetições
	marcha: { number }, -- { segundos entre passos, fôlego em que descansa, fôlego em que volta }
	premios: { number }, estreia: number, -- por colocação, e o bônus da primeira vitória no nível
}
Eventos.NIVEIS = {
	{ id = "Mortal", nome = "Mortal", forca = 0.82, ousadia = { 0.78, 0.86, 0.93 }, erro = 0.2, demora = { 2.6, 5 }, pausa = { 1.6, 3.4 }, marcha = { 0.78, 25, 45 },
		premios = { 3000, 1800, 1000, 600 }, estreia = 5000 },
	{ id = "Heroi", nome = "Herói", forca = 0.95, ousadia = { 0.86, 0.94, 1 }, erro = 0.1, demora = { 1.8, 3.6 }, pausa = { 0.7, 1.8 }, marcha = { 0.66, 20, 42 },
		premios = { 6000, 3600, 2000, 1000 }, estreia = 12000 },
	{ id = "Semideus", nome = "Semideus", forca = 1.04, ousadia = { 0.92, 1, 1.06 }, erro = 0.04, demora = { 1.1, 2.4 }, pausa = { 0.2, 0.9 }, marcha = { 0.565, 15, 40 },
		premios = { 10000, 6000, 3500, 1500 }, estreia = 25000 },
} :: { Nivel }
Eventos.DESCANSO_PREMIO = 600 -- o prêmio cheio da mesma prova só volta depois disso; antes, vale REPETIDO dele
Eventos.REPETIDO = 0.2
-- o maior nível liberado: o Mortal, e mais um a cada nível vencido (contador do perfil "pve<id>")
function Eventos.contador(id: string): string
	return "pve" .. id
end
function Eventos.liberado(vencido: number): number
	return math.clamp(vencido + 1, 1, #Eventos.NIVEIS)
end

-- os rivais: atletas da Grécia antiga. "jeito" multiplica a força de cada região do corpo: é o que faz um ser melhor
-- no agachamento e outro no supino, e aparece no físico deles
export type Rival = { nome: string, pele: Color3, cabelo: string, tanga: string, pernas: number, costas: number, peito: number, bracos: number, ritmo: number }
local rgb = Color3.fromRGB
local CURTO, ONDAS = "63690008", "376548738"
Eventos.RIVAIS = {
	Powerlifting = {
		{ nome = "Milo de Crotona", pele = rgb(204, 150, 112), cabelo = CURTO, tanga = "Rubra", pernas = 1.06, costas = 1, peito = 0.94, bracos = 0.98, ritmo = 1 },
		{ nome = "Teágenes de Tasos", pele = rgb(226, 178, 140), cabelo = ONDAS, tanga = "Egeu", pernas = 0.94, costas = 0.96, peito = 1.08, bracos = 1.04, ritmo = 1 },
		{ nome = "Polidamas", pele = rgb(148, 98, 70), cabelo = "", tanga = "Bronze", pernas = 0.97, costas = 1.07, peito = 0.96, bracos = 1, ritmo = 1 },
	},
	Fisiculturismo = {
		{ nome = "Adônis", pele = rgb(214, 160, 120), cabelo = ONDAS, tanga = "Rubra", pernas = 0.92, costas = 1, peito = 1.08, bracos = 1.08, ritmo = 1 },
		{ nome = "Endimião", pele = rgb(158, 106, 76), cabelo = "", tanga = "Bronze", pernas = 1.02, costas = 1.02, peito = 1, bracos = 0.98, ritmo = 1.1 },
		{ nome = "Jacinto", pele = rgb(232, 188, 150), cabelo = CURTO, tanga = "Egeu", pernas = 1.05, costas = 0.94, peito = 0.95, bracos = 0.95, ritmo = 0.9 },
	},
	Strongman = {
		{ nome = "Eumastas de Tera", pele = rgb(196, 142, 104), cabelo = "", tanga = "Bronze", pernas = 1.04, costas = 1.06, peito = 0.96, bracos = 1, ritmo = 1 },
		{ nome = "Bíbon", pele = rgb(224, 176, 136), cabelo = CURTO, tanga = "Rubra", pernas = 0.96, costas = 0.98, peito = 1.05, bracos = 1.08, ritmo = 0.94 },
		{ nome = "Bíton de Argos", pele = rgb(140, 94, 68), cabelo = ONDAS, tanga = "Egeu", pernas = 1.05, costas = 1, peito = 0.95, bracos = 0.95, ritmo = 1.06 },
	},
	Escadaria = {
		{ nome = "Leônidas de Rodes", pele = rgb(206, 152, 114), cabelo = CURTO, tanga = "Rubra", pernas = 1.1, costas = 1, peito = 0.9, bracos = 0.9, ritmo = 0.97 },
		{ nome = "Astilo de Crotona", pele = rgb(228, 182, 144), cabelo = ONDAS, tanga = "Egeu", pernas = 1.05, costas = 0.95, peito = 0.95, bracos = 0.95, ritmo = 1.04 },
		{ nome = "Fidípides", pele = rgb(150, 100, 72), cabelo = "", tanga = "Bronze", pernas = 1.08, costas = 0.92, peito = 0.88, bracos = 0.9, ritmo = 1.1 },
	},
} :: { [string]: { Rival } }

-- "3:07"
function Eventos.relogio(segundos: number): string
	local s = math.max(0, math.ceil(segundos))
	return if s >= 3600 then string.format("%d:%02d:%02d", s // 3600, s % 3600 // 60, s % 60) else string.format("%d:%02d", s // 60, s % 60)
end

do
	assert(Eventos.edicao("Fisiculturismo", 0) == 300 and Eventos.edicao("Fisiculturismo", 300) == 300 and Eventos.edicao("Fisiculturismo", 301) == 3900, "Eventos: edição")
	local b = Eventos.baterias(9, 4)
	assert(#b == 3 and b[1] == 3 and b[3] == 3 and #Eventos.baterias(4, 4) == 1, "Eventos: baterias")
	for _, m in Eventos.LISTA do
		for n = m.minimo, Eventos.INSCRITOS_MAXIMO do
			for _, tamanho in Eventos.baterias(n, m.maximo) do
				assert(tamanho >= m.minimo and tamanho <= m.maximo, "Eventos: bateria fora do tamanho")
			end
		end
		-- a hora marcada nunca cai na Espada na Areia (os primeiros 142 s de cada 10 minutos)
		assert(m.minuto * 60 % 600 > 142, "Eventos: horário bate com o Coliseu")
		assert(#Eventos.RIVAIS[m.id] == 3, "Eventos: rivais de " .. m.id)
	end
end

return Eventos
