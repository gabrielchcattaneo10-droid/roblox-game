--!strict
-- PRESENTES DIÁRIOS: sete dias. Um por dia (vira à meia-noite UTC, como as missões diárias). Quem falta um dia não perde
-- nada: continua do ponto em que parou. Depois do sétimo dia a semana recomeça. Quem entrega é o servidor
-- (src/server/Presentes.luau); a tela é src/client/PresentesTela.luau.

local Premium = require(script.Parent:WaitForChild("Premium"))

local Presentes = {}

export type Dia = { nome: string, conteudo: Premium.Conteudo }

Presentes.SEMANA = {
	{ nome = "Bolsa de dracmas", conteudo = { dinheiro = 15000 } },
	{ nome = "Vigor", conteudo = { impulsos = { vigor = 900 } } },
	{ nome = "Dracmas e força", conteudo = { dinheiro = 20000, impulsos = { forca = 300 } } },
	{ nome = "Força em dobro", conteudo = { impulsos = { forca = 900 } } },
	{ nome = "Baú de dracmas", conteudo = { dinheiro = 60000 } },
	{ nome = "Invocação de bênção", conteudo = { invocacoes = 1 } },
	{ nome = "Tesouro do Olimpo", conteudo = { dinheiro = 100000, rerolls = 1, impulsos = { forca = 1800 }, visuais = { "RastroLouros" } } },
} :: { Dia }

-- (nas semanas seguintes o visual do sétimo dia já é dele: no lugar vem mais um reroll)
Presentes.SETIMO_REPETIDO = { dinheiro = 100000, rerolls = 2, impulsos = { forca = 1800 } } :: Premium.Conteudo

function Presentes.dia(tempo: number): number
	return tempo // 86400
end

function Presentes.fimDoDia(dia: number): number
	return (dia + 1) * 86400
end

-- o conteúdo do passo (1 a 7); "tem" = visuais que o jogador já tem; o Patrono do Olimpo recebe mais dinheiro
function Presentes.conteudo(passo: number, tem: { [string]: any }, patrono: boolean): Premium.Conteudo
	local c = table.clone(if passo == 7 and tem.RastroLouros then Presentes.SETIMO_REPETIDO else Presentes.SEMANA[passo].conteudo)
	if patrono and c.dinheiro then
		c.dinheiro = math.floor(c.dinheiro * (1 + Premium.PATRONO_PRESENTES / 100))
	end
	return c
end

-- pode resgatar? (o último dia resgatado precisa ser ANTES de hoje: relógio que volta não dá presente)
function Presentes.pode(ultimoDia: number, hoje: number): boolean
	return hoje > ultimoDia
end

assert(#Presentes.SEMANA == 7 and Presentes.pode(-1, 20000) and not Presentes.pode(5, 5) and not Presentes.pode(6, 5), "Presentes")

return Presentes
