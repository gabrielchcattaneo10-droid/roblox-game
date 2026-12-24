--!strict
-- CATÁLOGO DA LOJA DE ROBUX: preços, conteúdo e IDs. A venda e a entrega são do servidor (src/server/Compras.luau); a
-- tela é src/client/PremiumTela.luau. O que se conquista jogando fica em src/shared/Loja.luau.
--
-- PARA LIGAR UM PRODUTO: criar no Creator Hub (lista em docs/MONETIZACAO.md) e pôr o ID no campo "roblox".
-- Com roblox = 0 o produto não aparece no jogo publicado; no Studio aparece marcado "SEM ID".
-- "robux" é o preço planejado: o preço mostrado é o que a Roblox devolver (preço regional), e este só sem resposta.
--
-- Impulsos (segundos): "forca" dobra a força ganha por repetição, "dinheiro" dobra o das missões, "vigor" corta pela
-- metade a estamina gasta. O tempo só corre com o jogador no jogo e fora de provas (src/server/Impulsos.luau).

local Premium = {}

export type Conteudo = {
	dinheiro: number?,
	rerolls: number?, -- de classe
	invocacoes: number?, -- de bênção
	impulsos: { [string]: number }?,
	visuais: { string }?,
}
export type Produto = {
	id: string,
	nome: string,
	descricao: string,
	aba: string,
	tipo: string, -- "produto" (Developer Product, repetível) ou "passe" (Game Pass, para sempre)
	roblox: number,
	robux: number,
	icone: string,
	cor: Color3,
	conteudo: Conteudo,
	inclui: { string }?, -- pacotes: os produtos avulsos que vêm dentro (o conteúdo deles é somado)
	sorteio: string?, -- "classe" ou "bencao": entrega fichas de sorteio (item aleatório pago)
	selo: string?,
}

Premium.ABAS = {
	{ id = "Ofertas", nome = "Ofertas", icone = "rbxassetid://138443770226740" },
	{ id = "Impulsos", nome = "Impulsos", icone = "rbxassetid://84264616173150" },
	{ id = "Bencaos", nome = "Bênçãos", icone = "rbxassetid://74303274678765" },
	{ id = "Classes", nome = "Classes", icone = "rbxassetid://98119984314627" },
	{ id = "Visuais", nome = "Visuais", icone = "rbxassetid://76574954039008" },
	{ id = "Musicas", nome = "Músicas", icone = "rbxassetid://83482748540604" },
	{ id = "Permanentes", nome = "Permanentes", icone = "rbxassetid://74686866277250" },
	{ id = "Moedas", nome = "Dinheiro", icone = "rbxassetid://138401699539222" },
	{ id = "Codigos", nome = "Códigos", icone = "rbxassetid://140408713644012" },
}

Premium.IMPULSOS = {
	forca = { nome = "Força em dobro", texto = "Cada repetição dá o dobro de força", cor = Color3.fromRGB(222, 74, 60), icone = "rbxassetid://84264616173150" },
	dinheiro = { nome = "Dinheiro em dobro", texto = "As missões pagam o dobro", cor = Color3.fromRGB(120, 190, 90), icone = "rbxassetid://138401699539222" },
	vigor = { nome = "Vigor", texto = "Cada repetição gasta metade da estamina", cor = Color3.fromRGB(230, 90, 130), icone = "rbxassetid://125761317437885" },
} :: { [string]: { nome: string, texto: string, cor: Color3, icone: string } }
Premium.ORDEM_IMPULSOS = { "forca", "dinheiro", "vigor" }

local rgb = Color3.fromRGB
local FORCA, DINHEIRO, VIGOR = Premium.IMPULSOS.forca, Premium.IMPULSOS.dinheiro, Premium.IMPULSOS.vigor
local ICONE_BENCAO, ICONE_DADO = "rbxassetid://74303274678765", "rbxassetid://111366763691223"

Premium.LISTA = {
	-- OFERTAS: preço menor que a soma dos avulsos, mais uma peça que só existe no pacote. Nada de sorteio aqui dentro: o
	-- pacote inteiro teria de sumir para quem não pode comprar item aleatório (src/server/Compras.luau)
	{ id = "PacoteHeroi", nome = "Pacote do Herói", aba = "Ofertas", tipo = "produto", roblox = 0, robux = 85, icone = "rbxassetid://138443770226740", cor = rgb(60, 140, 104),
		descricao = "O começo de toda lenda.", inclui = { "Forca60", "Dinheiro50" }, conteudo = { visuais = { "Heroi" } } },
	{ id = "PacoteCampeao", nome = "Pacote do Campeão", aba = "Ofertas", tipo = "produto", roblox = 0, robux = 139, icone = "rbxassetid://138443770226740", cor = rgb(200, 50, 66), selo = "MAIS COMPLETO PARA TREINAR",
		descricao = "Para quem treina com hora marcada para vencer.", inclui = { "Forca60", "Moedas60", "Vigor60", "Dinheiro50" }, conteudo = { visuais = { "RastroCampeao" } } },
	{ id = "PacoteDivino", nome = "Pacote Divino", aba = "Ofertas", tipo = "produto", roblox = 0, robux = 599, icone = "rbxassetid://138443770226740", cor = rgb(226, 182, 74), selo = "MAIOR ECONOMIA",
		descricao = "O visual completo de um deus do Olimpo.", inclui = { "AsasNike", "HaloSolar", "Forca180", "Dinheiro400" }, conteudo = { visuais = { "Divina" } } },
	-- IMPULSOS
	{ id = "Forca15", nome = "Força em dobro", aba = "Impulsos", tipo = "produto", roblox = 0, robux = 25, icone = FORCA.icone, cor = FORCA.cor, descricao = FORCA.texto, conteudo = { impulsos = { forca = 900 } } },
	{ id = "Forca60", nome = "Força em dobro", aba = "Impulsos", tipo = "produto", roblox = 0, robux = 79, icone = FORCA.icone, cor = FORCA.cor, descricao = FORCA.texto, conteudo = { impulsos = { forca = 3600 } } },
	{ id = "Forca180", nome = "Força em dobro", aba = "Impulsos", tipo = "produto", roblox = 0, robux = 199, icone = FORCA.icone, cor = FORCA.cor, descricao = FORCA.texto, conteudo = { impulsos = { forca = 10800 } } },
	{ id = "Moedas15", nome = "Dinheiro em dobro", aba = "Impulsos", tipo = "produto", roblox = 0, robux = 19, icone = DINHEIRO.icone, cor = DINHEIRO.cor, descricao = DINHEIRO.texto, conteudo = { impulsos = { dinheiro = 900 } } },
	{ id = "Moedas60", nome = "Dinheiro em dobro", aba = "Impulsos", tipo = "produto", roblox = 0, robux = 49, icone = DINHEIRO.icone, cor = DINHEIRO.cor, descricao = DINHEIRO.texto, conteudo = { impulsos = { dinheiro = 3600 } } },
	{ id = "Vigor15", nome = "Vigor", aba = "Impulsos", tipo = "produto", roblox = 0, robux = 15, icone = VIGOR.icone, cor = VIGOR.cor, descricao = VIGOR.texto, conteudo = { impulsos = { vigor = 900 } } },
	{ id = "Vigor60", nome = "Vigor", aba = "Impulsos", tipo = "produto", roblox = 0, robux = 39, icone = VIGOR.icone, cor = VIGOR.cor, descricao = VIGOR.texto, conteudo = { impulsos = { vigor = 3600 } } },
	{ id = "Furia30", nome = "Fúria dos Titãs", aba = "Impulsos", tipo = "produto", roblox = 0, robux = 69, icone = "rbxassetid://121831789001057", cor = rgb(236, 120, 40), descricao = "Os três impulsos ao mesmo tempo",
		conteudo = { impulsos = { forca = 1800, dinheiro = 1800, vigor = 1800 } } },
	-- BÊNÇÃOS
	{ id = "Invocacoes1", nome = "1 invocação", aba = "Bencaos", tipo = "produto", roblox = 0, robux = 19, icone = ICONE_BENCAO, cor = rgb(255, 214, 90), sorteio = "bencao", descricao = "Sorteia uma bênção dos deuses.", conteudo = { invocacoes = 1 } },
	{ id = "Invocacoes5", nome = "5 invocações", aba = "Bencaos", tipo = "produto", roblox = 0, robux = 85, icone = ICONE_BENCAO, cor = rgb(255, 214, 90), sorteio = "bencao", descricao = "Sorteia cinco vezes.", conteudo = { invocacoes = 5 } },
	-- CLASSES (já existiam e já estão à venda)
	{ id = "Rerolls1", nome = "1 reroll", aba = "Classes", tipo = "produto", roblox = 3743568703, robux = 15, icone = ICONE_DADO, cor = rgb(120, 170, 235), sorteio = "classe", descricao = "Sorteia uma classe nova.", conteudo = { rerolls = 1 } },
	{ id = "Rerolls5", nome = "5 rerolls", aba = "Classes", tipo = "produto", roblox = 3743568763, robux = 69, icone = ICONE_DADO, cor = rgb(120, 170, 235), sorteio = "classe", descricao = "Sorteia cinco vezes.", conteudo = { rerolls = 5 } },
	{ id = "Rerolls15", nome = "15 rerolls", aba = "Classes", tipo = "produto", roblox = 3743568771, robux = 179, icone = ICONE_DADO, cor = rgb(120, 170, 235), sorteio = "classe", descricao = "Sorteia quinze vezes.", conteudo = { rerolls = 15 } },
	-- VISUAIS (nome, descrição e ícone vêm de src/shared/Visuais.luau)
	{ id = "AsasNike", nome = "", aba = "Visuais", tipo = "passe", roblox = 0, robux = 299, icone = "", cor = rgb(0, 0, 0), descricao = "", conteudo = { visuais = { "AsasNike" } } },
	{ id = "HaloSolar", nome = "", aba = "Visuais", tipo = "passe", roblox = 0, robux = 199, icone = "", cor = rgb(0, 0, 0), descricao = "", conteudo = { visuais = { "HaloSolar" } } },
	{ id = "RastroOuro", nome = "", aba = "Visuais", tipo = "passe", roblox = 0, robux = 75, icone = "", cor = rgb(0, 0, 0), descricao = "", conteudo = { visuais = { "RastroOuro" } } },
	{ id = "RastroRaios", nome = "", aba = "Visuais", tipo = "passe", roblox = 0, robux = 75, icone = "", cor = rgb(0, 0, 0), descricao = "", conteudo = { visuais = { "RastroRaios" } } },
	{ id = "Purpura", nome = "", aba = "Visuais", tipo = "passe", roblox = 0, robux = 49, icone = "", cor = rgb(0, 0, 0), descricao = "", conteudo = { visuais = { "Purpura" } } },
	{ id = "Obsidiana", nome = "", aba = "Visuais", tipo = "passe", roblox = 0, robux = 49, icone = "", cor = rgb(0, 0, 0), descricao = "", conteudo = { visuais = { "Obsidiana" } } },
	-- MÚSICAS (as faixas de cada passe: src/shared/Musicas.luau)
	{ id = "TrilhasOlimpo", nome = "Trilhas do Olimpo", aba = "Musicas", tipo = "passe", roblox = 0, robux = 99, icone = "rbxassetid://83482748540604", cor = rgb(226, 182, 74), descricao = "Quatro músicas originais, feitas só para o Olympus.", conteudo = {} },
	-- PERMANENTES (os que se compram com o dinheiro do jogo vêm de src/shared/Loja.luau)
	{ id = "Patrono", nome = "Patrono do Olimpo", aba = "Permanentes", tipo = "passe", roblox = 0, robux = 249, icone = "rbxassetid://74686866277250", cor = rgb(200, 70, 90),
		descricao = "Para sempre: +25% de dinheiro nas missões, +50% de dinheiro nos presentes diários e a Tanga do Patrono.", conteudo = { visuais = { "Patrono" } } },
	-- DINHEIRO
	{ id = "Dinheiro50", nome = "Bolsa de dracmas", aba = "Moedas", tipo = "produto", roblox = 0, robux = 25, icone = "rbxassetid://89918662319615", cor = rgb(150, 214, 110), descricao = "Um empurrão no começo.", conteudo = { dinheiro = 50000 } },
	{ id = "Dinheiro150", nome = "Baú de dracmas", aba = "Moedas", tipo = "produto", roblox = 0, robux = 65, icone = "rbxassetid://81276180680947", cor = rgb(150, 214, 110), descricao = "Para evoluir os acessórios.", conteudo = { dinheiro = 150000 } },
	{ id = "Dinheiro400", nome = "Tesouro do templo", aba = "Moedas", tipo = "produto", roblox = 0, robux = 149, icone = "rbxassetid://138401699539222", cor = rgb(150, 214, 110), descricao = "O maior volume de dinheiro da loja.", conteudo = { dinheiro = 400000 } },
} :: { Produto }

Premium.PATRONO_MISSOES = 25 -- % a mais nas missões
Premium.PATRONO_PRESENTES = 50 -- % a mais no dinheiro dos presentes diários
-- conteúdo que não serve mais vira dinheiro: visual que ele já tem e invocação com a coleção completa
Premium.TROCA_VISUAL = 100000
Premium.TROCA_INVOCACAO = 25000

Premium.POR_ID = {} :: { [string]: Produto }
Premium.POR_ROBLOX = {} :: { [string]: { [number]: Produto } }
Premium.POR_ROBLOX.produto, Premium.POR_ROBLOX.passe = {}, {}
local Visuais = require(script.Parent:WaitForChild("Visuais"))
local Loja = require(script.Parent:WaitForChild("Loja"))
for _, p in Premium.LISTA do
	assert(not Premium.POR_ID[p.id], "Premium: id repetido " .. p.id)
	Premium.POR_ID[p.id] = p
	if p.roblox ~= 0 then
		assert(not Premium.POR_ROBLOX[p.tipo][p.roblox], "Premium: ID da Roblox repetido em " .. p.id)
		Premium.POR_ROBLOX[p.tipo][p.roblox] = p
	end
	if p.aba == "Visuais" then
		local v = Visuais.POR_ID[p.id]
		p.nome, p.descricao, p.icone, p.cor = v.nome, v.descricao, v.icone, v.cor
	end
end

-- tudo o que o produto entrega: o conteúdo dele mais o dos avulsos que vêm dentro
function Premium.conteudo(p: Produto): Conteudo
	local total = { impulsos = {}, visuais = {} } :: any
	local function somar(c: Conteudo)
		for _, campo in { "dinheiro", "rerolls", "invocacoes" } do
			if (c :: any)[campo] then
				total[campo] = (total[campo] or 0) + (c :: any)[campo]
			end
		end
		for tipo, s in c.impulsos or {} do
			total.impulsos[tipo] = (total.impulsos[tipo] or 0) + s
		end
		for _, v in c.visuais or {} do
			table.insert(total.visuais, v)
		end
	end
	for _, id in p.inclui or {} do
		somar(Premium.POR_ID[id].conteudo)
	end
	somar(p.conteudo)
	return total
end

-- soma dos preços avulsos do que vem no pacote ("preco" devolve o preço de cada um: a tela usa os da Roblox)
function Premium.separado(p: Produto, preco: ((Produto) -> number)?): number
	local soma = 0
	for _, id in p.inclui or {} do
		local item = Premium.POR_ID[id]
		soma += if preco then preco(item) else item.robux
	end
	return soma
end

-- duração: 900 -> "15 min", 3600 -> "1 h"
function Premium.duracao(segundos: number): string
	return if segundos % 3600 == 0 then `{segundos // 3600} h` else `{segundos // 60} min`
end

-- o conteúdo em linhas, para a tela: { ícone, texto }
function Premium.linhas(c: Conteudo): { { icone: string, texto: string } }
	local linhas = {}
	for _, id in c.visuais or {} do
		table.insert(linhas, { icone = Visuais.POR_ID[id].icone, texto = Visuais.POR_ID[id].nome })
	end
	for _, tipo in Premium.ORDEM_IMPULSOS do
		local s = (c.impulsos or {})[tipo]
		if s then
			table.insert(linhas, { icone = Premium.IMPULSOS[tipo].icone, texto = `{Premium.IMPULSOS[tipo].nome}, {Premium.duracao(s)}` })
		end
	end
	if c.dinheiro then
		table.insert(linhas, { icone = "rbxassetid://138401699539222", texto = `$ {Loja.formatar(c.dinheiro)}` })
	end
	if c.invocacoes then
		table.insert(linhas, { icone = ICONE_BENCAO, texto = if c.invocacoes == 1 then "1 invocação de bênção" else `{c.invocacoes} invocações de bênção` })
	end
	if c.rerolls then
		table.insert(linhas, { icone = ICONE_DADO, texto = if c.rerolls == 1 then "1 reroll de classe" else `{c.rerolls} rerolls de classe` })
	end
	return linhas
end

for _, p in Premium.LISTA do
	for _, v in Premium.conteudo(p).visuais or {} do
		assert(Visuais.POR_ID[v], "Premium: visual desconhecido em " .. p.id)
	end
	for tipo in Premium.conteudo(p).impulsos or {} do
		assert(Premium.IMPULSOS[tipo], "Premium: impulso desconhecido em " .. p.id)
	end
	if p.inclui then
		assert(Premium.separado(p) > p.robux, "Premium: o pacote " .. p.id .. " não sai mais barato que os avulsos")
	end
end

return Premium
