--!strict
-- CLASSES: cada jogador tem uma classe, sorteada no reroll (o servidor sorteia: src/server/Classes.luau; a tela e a
-- animação: src/client/ClassesTela.luau). O buff de cada classe é +% de força ganha em cada repetição
-- (src/server/main.server.luau), mais estamina máxima e regen de estamina; as raras têm aura (só visual:
-- src/client/Auras.luau). A classe NUNCA muda o tamanho dos músculos nem do corpo: isso é só do treino.
-- As chances de todas as classes somam 100% (conferido abaixo).
-- Rerolls: REROLLS_INICIAIS de graça; mais com Robux (PACOTES, Developer Products; produto 0 = ainda não criado).

local Classes = {}

export type Raridade = {
	id: string,
	nome: string,
	cor: Color3,
	ordem: number, -- 1 = mais comum
}

export type Classe = {
	id: string,
	nome: string,
	raridade: string,
	chance: number, -- % (de 100)
	buff: number, -- % a mais de força ganha por repetição
	estamina: number, -- estamina máxima a mais (src/server/main.server.luau)
	regen: number, -- estamina por segundo a mais descansando
	icone: string, -- imagem (rbxassetid) desenhada por tools/icones; ver docs/icones.md
}

Classes.RARIDADES = {
	{ id = "comum", nome = "Comum", cor = Color3.fromRGB(160, 160, 168), ordem = 1 },
	{ id = "rara", nome = "Rara", cor = Color3.fromRGB(70, 150, 255), ordem = 2 },
	{ id = "epica", nome = "Épica", cor = Color3.fromRGB(170, 90, 240), ordem = 3 },
	{ id = "lendaria", nome = "Lendária", cor = Color3.fromRGB(255, 196, 40), ordem = 4 },
	{ id = "mitica", nome = "Mítica", cor = Color3.fromRGB(224, 17, 60), ordem = 5 },
	{ id = "god", nome = "God", cor = Color3.fromRGB(255, 120, 220), ordem = 6 },
	{ id = "dev", nome = "Dev", cor = Color3.fromRGB(140, 60, 255), ordem = 7 },
} :: { Raridade }

Classes.LISTA = {
	-- COMUM (60%)
	{ id = "Sedentario", nome = "Sedentário", raridade = "comum", chance = 15, buff = 1, estamina = 0, regen = 0, icone = "rbxassetid://140491524832147" },
	{ id = "Frango", nome = "Frango", raridade = "comum", chance = 13, buff = 2, estamina = 3, regen = 0, icone = "rbxassetid://76274331002633" },
	{ id = "Iniciante", nome = "Iniciante", raridade = "comum", chance = 12, buff = 2, estamina = 5, regen = 0, icone = "rbxassetid://116445982884655" },
	{ id = "RatoDeEsteira", nome = "Rato de Esteira", raridade = "comum", chance = 10, buff = 3, estamina = 10, regen = 0.5, icone = "rbxassetid://94595017802246" },
	{ id = "Estagiario", nome = "Estagiário da Academia", raridade = "comum", chance = 10, buff = 3, estamina = 5, regen = 0.5, icone = "rbxassetid://70815129322766" },
	-- RARA (25%)
	{ id = "Marombeiro", nome = "Marombeiro", raridade = "rara", chance = 8, buff = 5, estamina = 10, regen = 0.5, icone = "rbxassetid://95689827513884" },
	{ id = "Gladiador", nome = "Gladiador", raridade = "rara", chance = 7, buff = 6, estamina = 15, regen = 0.5, icone = "rbxassetid://82872361536794" },
	{ id = "Viking", nome = "Viking", raridade = "rara", chance = 6, buff = 7, estamina = 20, regen = 1, icone = "rbxassetid://124509238385564" },
	{ id = "Lutador", nome = "Lutador de Arena", raridade = "rara", chance = 4, buff = 8, estamina = 15, regen = 1, icone = "rbxassetid://87185137228180" },
	-- ÉPICA (10%)
	{ id = "Espartano", nome = "Espartano", raridade = "epica", chance = 4, buff = 11, estamina = 30, regen = 1, icone = "rbxassetid://131908961421154" },
	{ id = "TitaDeFerro", nome = "Titã de Ferro", raridade = "epica", chance = 3, buff = 13, estamina = 35, regen = 1.5, icone = "rbxassetid://112076278651325" },
	{ id = "Barbaro", nome = "Bárbaro", raridade = "epica", chance = 2, buff = 15, estamina = 40, regen = 1.5, icone = "rbxassetid://121831789001057" },
	{ id = "SamuraiDeAco", nome = "Samurai de Aço", raridade = "epica", chance = 1, buff = 17, estamina = 40, regen = 2, icone = "rbxassetid://119333391350249" },
	-- LENDÁRIA (4%): lendas do fisiculturismo (com nome trocado)
	{ id = "JayCutelo", nome = "Jay Cutelo", raridade = "lendaria", chance = 1.4, buff = 20, estamina = 50, regen = 2, icone = "rbxassetid://113844326187690" },
	{ id = "BigRamao", nome = "Big Ramão", raridade = "lendaria", chance = 1.1, buff = 22, estamina = 60, regen = 2, icone = "rbxassetid://116422648988817" },
	{ id = "KaiGrenade", nome = "Kai Grenade", raridade = "lendaria", chance = 0.9, buff = 25, estamina = 60, regen = 2.5, icone = "rbxassetid://115975200807471" },
	{ id = "ChrisBumpstrong", nome = "Chris Bumpstrong", raridade = "lendaria", chance = 0.6, buff = 28, estamina = 70, regen = 3, icone = "rbxassetid://97888109153108" },
	-- MÍTICA (0,9%): os homens mais fortes de todos (com nome trocado)
	{ id = "RonnieColemao", nome = "Ronnie Colemão", raridade = "mitica", chance = 0.35, buff = 32, estamina = 80, regen = 3, icone = "rbxassetid://74084344834448" },
	{ id = "EddieHalk", nome = "Eddie \"Besta\" Halk", raridade = "mitica", chance = 0.25, buff = 36, estamina = 90, regen = 3.5, icone = "rbxassetid://130394298123388" },
	{ id = "AMontanha", nome = "A Montanha", raridade = "mitica", chance = 0.2, buff = 40, estamina = 100, regen = 4, icone = "rbxassetid://91073113990988" },
	{ id = "Arnoldao", nome = "Arnoldo Schwarzenegão", raridade = "mitica", chance = 0.1, buff = 45, estamina = 120, regen = 4, icone = "rbxassetid://74946686908966" },
	-- GOD (0,0999%): deuses
	{ id = "Hercules", nome = "Hércules", raridade = "god", chance = 0.04, buff = 50, estamina = 150, regen = 5, icone = "rbxassetid://127500188874124" },
	{ id = "Ares", nome = "Ares, Deus da Guerra", raridade = "god", chance = 0.03, buff = 58, estamina = 160, regen = 5, icone = "rbxassetid://94526334072314" },
	{ id = "Thor", nome = "Thor, Deus do Trovão", raridade = "god", chance = 0.015, buff = 65, estamina = 180, regen = 6, icone = "rbxassetid://125641294003499" },
	{ id = "Atlas", nome = "Atlas, Carregador do Mundo", raridade = "god", chance = 0.01, buff = 72, estamina = 220, regen = 6, icone = "rbxassetid://100888627996673" },
	{ id = "Zeus", nome = "Zeus, Rei do Olimpo", raridade = "god", chance = 0.0049, buff = 80, estamina = 200, regen = 8, icone = "rbxassetid://109407335681224" },
	-- DEV (0,0001%: 1 em 1 milhão)
	{ id = "OCriador", nome = "O Criador", raridade = "dev", chance = 0.0001, buff = 100, estamina = 300, regen = 10, icone = "rbxassetid://120327575988751" },
} :: { Classe }

Classes.REROLLS_INICIAIS = 3

-- pacotes de rerolls por Robux (Developer Products criados no Creator Dashboard; 0 = ainda não criado)
Classes.PACOTES = {
	{ id = "Rerolls1", quantidade = 1, robux = 15, produto = 3743568703 },
	{ id = "Rerolls5", quantidade = 5, robux = 69, produto = 3743568763 },
	{ id = "Rerolls15", quantidade = 15, robux = 179, produto = 3743568771 },
}

local porId: { [string]: Classe } = {}
for _, c in Classes.LISTA do
	porId[c.id] = c
end
local raridadePorId: { [string]: Raridade } = {}
for _, r in Classes.RARIDADES do
	raridadePorId[r.id] = r
end

function Classes.obter(id: string?): Classe?
	return if id then porId[id] else nil
end

function Classes.raridade(id: string): Raridade
	return raridadePorId[id]
end

-- soma das chances de uma raridade
function Classes.chanceRaridade(id: string): number
	local soma = 0
	for _, c in Classes.LISTA do
		if c.raridade == id then
			soma += c.chance
		end
	end
	return soma
end

-- quanto a força ganha por repetição é multiplicada (1 = normal)
function Classes.multiplicador(id: string?): number
	local c = Classes.obter(id)
	return if c then 1 + c.buff / 100 else 1
end

-- sorteio pelas chances (u de 0 a 1; o servidor passa o Random dele)
function Classes.sortear(u: number): Classe
	local alvo = u * 100
	local soma = 0
	for _, c in Classes.LISTA do
		soma += c.chance
		if alvo < soma then
			return c
		end
	end
	return Classes.LISTA[1] -- só por arredondamento no fim da lista
end

-- bônus de estamina da classe (0 sem classe)
function Classes.bonusEstamina(id: string?): (number, number)
	local c = Classes.obter(id)
	return if c then c.estamina else 0, if c then c.regen else 0
end

-- texto curto dos bônus: "+20% força · +50 estamina · +2/s"
function Classes.textoBonus(c: Classe): string
	local partes = { `+{c.buff}% força` }
	if c.estamina > 0 then
		table.insert(partes, `+{c.estamina} estamina`)
	end
	if c.regen > 0 then
		table.insert(partes, `+{c.regen}/s`)
	end
	return table.concat(partes, " · ")
end

-- texto da chance: "15%", "0,9%", "0,0001%"
function Classes.formatarChance(chance: number): string
	local texto
	if chance >= 1 then
		texto = string.format("%.1f", chance):gsub("%.0$", "")
	else
		texto = string.format("%.4f", chance):gsub("0+$", "")
	end
	return (texto:gsub("%.", ",")) .. "%"
end

-- conferência: as chances somam 100%
do
	local soma = 0
	for _, c in Classes.LISTA do
		soma += c.chance
		assert(raridadePorId[c.raridade], "raridade desconhecida: " .. c.raridade)
	end
	assert(math.abs(soma - 100) < 1e-6, "as chances das classes somam " .. soma .. "%, não 100%")
end

return Classes
