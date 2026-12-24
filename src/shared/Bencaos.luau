--!strict
-- BÊNÇÃOS DOS DEUSES: uma ativa por vez. O servidor sorteia e aplica (src/server/Bencaos.luau); a tela é a aba
-- "Bênçãos" da loja (src/client/PremiumTela.luau).
-- O sorteio só tem resultado útil: cada invocação libera uma bênção nova ou sobe o nível de uma que já é sua, com a
-- mesma chance para todas as que ainda não chegaram ao nível máximo. Nunca se perde a que já tem. As chances mudam
-- conforme a coleção, então a tela mostra sempre as de agora (regra da Roblox para itens aleatórios pagos).

local Bencaos = {}

export type Bencao = {
	id: string,
	nome: string,
	deus: string,
	efeito: string, -- qual efeito ela dá (Bencaos.EFEITOS)
	valores: { number }, -- por nível
	texto: string, -- "%d" = o valor do nível
	cor: Color3,
	icone: string,
}

Bencaos.NIVEL_MAXIMO = 3
Bencaos.INVOCACOES_INICIAIS = 1

-- força: % em cada repetição | estamina: a mais no máximo | atrasados: % de força nos músculos abaixo da média
-- velocidade: % ao andar | dinheiro: % nas missões | eficiencia: % a menos de estamina por repetição
Bencaos.EFEITOS = { "forca", "estamina", "atrasados", "velocidade", "dinheiro", "eficiencia" }

Bencaos.LISTA = {
	{ id = "Zeus", nome = "Bênção de Zeus", deus = "Zeus", efeito = "forca", valores = { 5, 8, 12 }, texto = "+%d%% de força em cada repetição", cor = Color3.fromRGB(255, 214, 90), icone = "rbxassetid://109407335681224" },
	{ id = "Poseidon", nome = "Bênção de Poseidon", deus = "Poseidon", efeito = "estamina", valores = { 30, 60, 100 }, texto = "+%d de estamina máxima", cor = Color3.fromRGB(60, 150, 220), icone = "rbxassetid://80833318411256" },
	{ id = "Ares", nome = "Bênção de Ares", deus = "Ares", efeito = "atrasados", valores = { 15, 22, 30 }, texto = "+%d%% de força nos músculos abaixo da sua média", cor = Color3.fromRGB(214, 60, 52), icone = "rbxassetid://94526334072314" },
	{ id = "Hermes", nome = "Bênção de Hermes", deus = "Hermes", efeito = "velocidade", valores = { 6, 10, 15 }, texto = "Anda %d%% mais rápido", cor = Color3.fromRGB(120, 200, 150), icone = "rbxassetid://113668006519070" },
	{ id = "Apolo", nome = "Bênção de Apolo", deus = "Apolo", efeito = "dinheiro", valores = { 8, 14, 20 }, texto = "+%d%% de dinheiro nas missões", cor = Color3.fromRGB(245, 166, 60), icone = "rbxassetid://98166913872713" },
	{ id = "Hefesto", nome = "Bênção de Hefesto", deus = "Hefesto", efeito = "eficiencia", valores = { 8, 12, 16 }, texto = "Cada repetição gasta %d%% menos estamina", cor = Color3.fromRGB(224, 112, 48), icone = "rbxassetid://117145002901300" },
} :: { Bencao }

Bencaos.POR_ID = {} :: { [string]: Bencao }
for _, b in Bencaos.LISTA do
	Bencaos.POR_ID[b.id] = b
end

-- as que ainda podem sair no sorteio, com o que o jogador já tem (id -> nível)
function Bencaos.possiveis(tem: { [string]: number }): { Bencao }
	local lista = {}
	for _, b in Bencaos.LISTA do
		if (tem[b.id] or 0) < Bencaos.NIVEL_MAXIMO then
			table.insert(lista, b)
		end
	end
	return lista
end

-- chance (%) de uma bênção na próxima invocação
function Bencaos.chance(tem: { [string]: number }, id: string): number
	local lista = Bencaos.possiveis(tem)
	return if (tem[id] or 0) < Bencaos.NIVEL_MAXIMO and #lista > 0 then 100 / #lista else 0
end

-- u de 0 a 1 (o servidor passa o Random dele); nil = coleção completa
function Bencaos.sortear(tem: { [string]: number }, u: number): Bencao?
	local lista = Bencaos.possiveis(tem)
	return lista[math.min(#lista, math.floor(u * #lista) + 1)]
end

-- valor do efeito "efeito" para quem usa a bênção "id" no nível "nivel" (0 se ela não dá esse efeito)
function Bencaos.valor(id: string?, nivel: number, efeito: string): number
	local b = id and Bencaos.POR_ID[id]
	return if b and b.efeito == efeito and nivel >= 1 then b.valores[math.min(nivel, Bencaos.NIVEL_MAXIMO)] else 0
end

do
	local tem = { Zeus = 3, Ares = 1 }
	assert(Bencaos.chance({}, "Zeus") == 100 / 6 and Bencaos.chance(tem, "Zeus") == 0 and Bencaos.chance(tem, "Ares") == 20, "Bencaos: chances")
	for u = 0, 0.99, 0.01 do
		local b = Bencaos.sortear(tem, u)
		assert(b and b.id ~= "Zeus", "Bencaos: sorteio")
	end
	assert(Bencaos.valor("Zeus", 3, "forca") == 12 and Bencaos.valor("Zeus", 3, "dinheiro") == 0, "Bencaos: valor")
end

return Bencaos
