--!strict
-- ESCADARIA DO OLIMPO, o evento mundial: todos carregam o MESMO mundo de pedra, saem do mesmo degrau e têm as
-- mesmas regras; ninguém leva força, classe, bênção ou acessório para lá. Vale a maior altura (metros de escada)
-- em DURACAO segundos. Horários pelo relógio do Roblox, iguais em todos os servidores; entre um e outro, qualquer
-- jogador pode abrir uma subida extra no Portal do Olimpo (no meio do Complexo Olímpico).
-- A arena fica nas nuvens, longe do mapa. A escada NÃO TEM TOPO: cada lance é uma conta (Escadaria.LANCES) e a tela
-- de quem sobe monta só os lances em volta dele (src/client/EscadariaCena.luau).
-- Aqui: horários, lances e a geometria do caminho (o servidor mede por ela e a tela constrói e anda por ela).

local Shared = script.Parent
local Marcha = require(Shared:WaitForChild("Marcha")) :: any
local Complexo = require(Shared:WaitForChild("Complexo")) :: any

local Escadaria = {}

Escadaria.NOME = "Escadaria do Olimpo"
Escadaria.CICLO = 20 * 60
Escadaria.DESLOCA = 330 -- segundos depois da hora cheia do ciclo (longe da Espada na Areia, que é a cada 10 min)
Escadaria.INSCRICAO = 60
Escadaria.PREPARAR = 8
Escadaria.DURACAO = 120
Escadaria.RESULTADO = 14
Escadaria.PAUSA = 60 -- depois de uma subida, segundos até alguém poder abrir uma extra
Escadaria.MAXIMO = 10
Escadaria.CARGA = 200 -- kg do mundo de pedra (o mesmo para todos: é só o número que aparece)
Escadaria.PREMIOS = { 25000, 15000, 9000 }
Escadaria.POR_METRO = 25 -- todos que subirem alguma coisa
Escadaria.DESCANSO = 15 * 60 -- os metros só pagam de novo depois disso (senão as extras virariam a melhor renda)

function Escadaria.total(): number -- da abertura ao fim
	return Escadaria.INSCRICAO + Escadaria.PREPARAR + Escadaria.DURACAO + Escadaria.RESULTADO
end

-- a volta atual ou a próxima
function Escadaria.inicio(agora: number): number
	return math.floor((agora - Escadaria.DESLOCA) / Escadaria.CICLO) * Escadaria.CICLO + Escadaria.DESLOCA
end

export type Lance = { nome: string, metros: number, graus: number, custo: number, recua: number, folego: number }
-- Lances de escada e patamares, alternados. Cada lance é mais íngreme, pesa mais e escorrega mais que o anterior; não
-- há teto: a carga de cada passo cresce até ninguém aguentar. Os nove primeiros têm nome próprio.
local NOMES = { "Degraus dos Mortais", "Subida dos Ventos", "Mármore Partido", "Passo dos Titãs", "Portões do Olimpo", "Caminho de Íris",
	"Trilha das Moiras", "Fôlego de Zeus", "Além do Olimpo" }
local PATAMARES = { "Descanso de Hermes", "Fonte das Musas", "Altar de Atena", "Repouso de Atlas", "Terraço de Hera", "Jardim das Hespérides" }
Escadaria.LANCES = {} :: { Lance }
for k = 1, 60 do
	table.insert(Escadaria.LANCES, {
		nome = NOMES[k] or `Além do Olimpo {k - #NOMES + 1}`, metros = 50, graus = math.min(24 + 3 * (k - 1), 39),
		custo = 4.2 * 1.2 ^ (k - 1), recua = math.min(0.4 * (k - 1), 2.5), folego = math.max(13 - (k - 1), 7),
	})
	table.insert(Escadaria.LANCES, { nome = PATAMARES[(k - 1) % #PATAMARES + 1], metros = 10, graus = 0, custo = 2, recua = 0, folego = 26 })
end

Escadaria.BASE = Vector3.new(6000, 300, 0) -- o primeiro degrau; sobe para o norte (-Z)
Escadaria.LARGURA = 40
-- onde ficam as coisas da arena (src/server/EscadariaObra.luau), a partir da BASE
Escadaria.PREPARO = Vector3.new(0, 0, 38) -- onde se chega
Escadaria.GLORIA = Vector3.new(-74, 0, 26) -- o terraço do encerramento, com o pódio

export type Ponto = { metro: number, pos: Vector3 }
Escadaria.PONTOS = {} :: { Ponto } -- o começo de cada lance e o fim do último
Escadaria.TRECHOS = {} :: { any }
do
	local metro, pos = 0, Escadaria.BASE
	table.insert(Escadaria.PONTOS, { metro = 0, pos = pos })
	for _, l in Escadaria.LANCES do
		local a = math.rad(l.graus)
		metro += l.metros
		pos += Vector3.new(0, math.sin(a), -math.cos(a)) * l.metros
		table.insert(Escadaria.PONTOS, { metro = metro, pos = pos })
		table.insert(Escadaria.TRECHOS, { nome = l.nome, ate = metro, custo = l.custo, recua = l.recua, folego = l.folego })
	end
end
Escadaria.TOTAL = Escadaria.PONTOS[#Escadaria.PONTOS].metro -- só o fim da tabela: ver a conferência lá embaixo

-- em que lance está quem subiu "metro" metros
function Escadaria.lance(metro: number): number
	for k = 2, #Escadaria.PONTOS do
		if metro < Escadaria.PONTOS[k].metro then
			return k - 1
		end
	end
	return #Escadaria.LANCES
end

-- onde pisa quem está a "metro" metros na raia k, olhando para cima da escada
function Escadaria.ponto(raia: number, metro: number): CFrame
	metro = math.clamp(metro, 0, Escadaria.TOTAL)
	local k = Escadaria.lance(metro)
	local a, b = Escadaria.PONTOS[k], Escadaria.PONTOS[k + 1]
	local x = (raia - (Escadaria.MAXIMO + 1) / 2) * 3.4
	return CFrame.new(a.pos:Lerp(b.pos, (metro - a.metro) / (b.metro - a.metro)) + Vector3.new(x, 0, 0))
end

-- por onde anda quem marcha com carga: a escadaria ou a pista do Strongman
function Escadaria.caminho(percurso: string, raia: number, metro: number): CFrame
	return if percurso == "pista" then Complexo.pontoPista(raia, metro) else Escadaria.ponto(raia, metro)
end

do
	assert((Escadaria.ponto(1, 0).Position - Escadaria.BASE).Y == 0, "Escadaria: caminho")
	-- ninguém chega ao fim da tabela: nem dando o máximo de passos que o servidor aceita (9 por segundo), sem cansar
	assert(Escadaria.TOTAL > 9 * Marcha.PASSO * Escadaria.DURACAO * 2, "Escadaria: a escada acaba")
	-- não encosta na Espada na Areia (que ocupa os primeiros 141,5 s de cada 10 minutos)
	assert(Escadaria.DESLOCA % 600 > 142 and Escadaria.DESLOCA % 600 + Escadaria.total() < 600, "Escadaria: horário bate com o Coliseu")
	assert(Marcha.trecho(Escadaria.TRECHOS, 55).nome == "Descanso de Hermes", "Escadaria: trechos")
	for k = 3, #Escadaria.LANCES, 2 do
		assert(Escadaria.LANCES[k].custo > Escadaria.LANCES[k - 2].custo, "Escadaria: cada lance pesa mais")
	end
end

return Escadaria
