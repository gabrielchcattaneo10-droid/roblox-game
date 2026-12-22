--!strict
-- CATÁLOGO DAS LOJAS (usado pelo servidor, que vende e confere, e pela tela, que mostra).
-- Duas lojas:
--   * Loja (menu e recepção): "Buffs" para sempre: força em dobro, estamina em dobro, classe Zeus e o supino de
--     ouro. Caros, em dinheiro do jogo (o supino também tem Robux).
--   * Loja do Marquinho (na Câmara das Relíquias, só lá): os acessórios. Cada um tem 5 níveis; o bônus cresce com o
--     nível (nível x o bônus base) e evoluir fica bem mais caro a cada nível (Loja.precoNivel).
-- Itens de Robux têm "robux" e o id do Game Pass ("passe"); a compra é sempre pelo MarketplaceService
-- (src/server/Economia.luau).

local Loja = {}

export type Item = {
	id: string,
	nome: string,
	categoria: string, -- "Buffs" (loja) ou "Acessórios" (Marquinho)
	descricao: string,
	icone: string, -- imagem do cartão (tools/icones, docs/icones.md)
	cor: Color3, -- cor do acessório / do cartão
	preco: number?, -- em dinheiro do jogo (acessórios: o do nível 1)
	robux: number?,
	passe: number?, -- id do Game Pass
	lugar: string?, -- acessórios: onde fica no corpo (um por lugar)
	-- acessórios, por nível (no nível n vale n vezes isto):
	regen: number?, -- estamina por segundo a mais descansando
	estamina: number?, -- estamina máxima a mais
	forca: number?, -- % a mais de força ganha por repetição
}

Loja.CATEGORIAS = { "Buffs" } -- as abas da loja do menu (os acessórios ficam só no Marquinho)
Loja.NIVEL_MAXIMO = 5
-- preço de cada nível = preço do nível 1 x isto (comprar = nível 1; evoluir = o próximo)
Loja.MULTIPLICADOR_NIVEL = { 1, 4, 12, 35, 100 }

Loja.ITENS = {
	-- buffs (para sempre)
	{ id = "ForcaDobro", nome = "Força em dobro", categoria = "Buffs", preco = 5000000, icone = "rbxassetid://84264616173150",
		cor = Color3.fromRGB(220, 70, 60), descricao = "Para sempre: toda repetição dá o dobro de força." },
	{ id = "EstaminaDobro", nome = "Estamina em dobro", categoria = "Buffs", preco = 2000000, icone = "rbxassetid://91395889204609",
		cor = Color3.fromRGB(230, 60, 110), descricao = "Para sempre: sua estamina máxima é dobrada." },
	{ id = "ClasseZeus", nome = "Classe Zeus", categoria = "Buffs", preco = 25000000, icone = "rbxassetid://109407335681224",
		cor = Color3.fromRGB(90, 170, 255), descricao = "Vira Zeus, Rei do Olimpo, com a aura divina de raios dourados. Comprada, dá para voltar a ela quando quiser." },
	{ id = "SupinoOuro", nome = "Supino de ouro", categoria = "Buffs", preco = 1000000, robux = 500, passe = 2117486646, icone = "rbxassetid://135756109309410",
		cor = Color3.fromRGB(240, 196, 70), descricao = "Libera o supino do pedestal: a força que você ganha nele é dobrada." },
	-- acessórios (loja do Marquinho)
	{ id = "SandaliasHermes", nome = "Sandálias de Hermes", categoria = "Acessórios", lugar = "Pes", preco = 20000, regen = 2, estamina = 25, forca = 3, icone = "rbxassetid://113668006519070",
		cor = Color3.fromRGB(176, 122, 62), descricao = "Couro trançado até a canela, grega de ouro e as asas do mensageiro dos deuses." },
	{ id = "ColarHercules", nome = "Colar de Hércules", categoria = "Acessórios", lugar = "Pescoco", preco = 60000, regen = 2, estamina = 35, forca = 5, icone = "rbxassetid://101716442369894",
		cor = Color3.fromRGB(226, 182, 74), descricao = "Medalhão de ouro vazado com o busto do herói, na corrente de elos." },
	{ id = "Elmo", nome = "Elmo espartano", categoria = "Acessórios", lugar = "Cabeca", preco = 200000, regen = 2, estamina = 45, forca = 7, icone = "rbxassetid://75457885235968",
		cor = Color3.fromRGB(84, 90, 104), descricao = "Aço escuro de guerra com a crina preta. Cobre a cabeça toda." },
	{ id = "MantoLeao", nome = "Manto do Leão de Nemeia", categoria = "Acessórios", lugar = "Costas", preco = 400000, regen = 3, estamina = 60, forca = 8, icone = "rbxassetid://112085741367003",
		cor = Color3.fromRGB(204, 142, 66), descricao = "A pele do leão que Hércules venceu: a cabeça de capuz e a capa de pelo." },
} :: { Item }

Loja.POR_ID = {} :: { [string]: Item }
for _, item in Loja.ITENS do
	Loja.POR_ID[item.id] = item
end

-- acessórios que saíram de linha (id = preço do nível 1): quem tinha recebe de volta tudo o que pagou, com os
-- níveis (src/server/Dados.luau, ao carregar)
Loja.ANTIGOS = { FaixaCabeca = 8000, Munhequeiras = 20000, Bandagens = 35000, Toalha = 50000, Joelheiras = 80000, CintoCouro = 150000, CoroaLouros = 400000 } :: { [string]: number }

-- tira os antigos de "itens" e devolve quanto foi pago neles
function Loja.reembolso(itens: { [string]: boolean }, niveis: { [string]: number }): number
	local total = 0
	for id, preco in Loja.ANTIGOS do
		if itens[id] then
			for n = 1, niveis[id] or 1 do
				total += preco * Loja.MULTIPLICADOR_NIVEL[n]
			end
			itens[id], niveis[id] = nil, nil
		end
	end
	return total
end

-- preço para chegar ao nível "nivel" (1 = comprar)
function Loja.precoNivel(item: Item, nivel: number): number
	return (item.preco or 0) * (Loja.MULTIPLICADOR_NIVEL[nivel] or math.huge)
end

-- bônus de um acessório num nível: regen/s, estamina máxima, % de força
function Loja.bonus(item: Item, nivel: number): (number, number, number)
	return (item.regen or 0) * nivel, (item.estamina or 0) * nivel, (item.forca or 0) * nivel
end

-- texto dos bônus de um acessório no nível: "+2 regen/s · +30 estamina · +8% força"
function Loja.textoBonus(item: Item, nivel: number?): string?
	local regen, estamina, forca = Loja.bonus(item, nivel or 1)
	local partes = {}
	if regen > 0 then
		table.insert(partes, `+{regen} regen/s`)
	end
	if estamina > 0 then
		table.insert(partes, `+{estamina} estamina`)
	end
	if forca > 0 then
		table.insert(partes, `+{forca}% força`)
	end
	return if #partes > 0 then table.concat(partes, " · ") else nil
end

-- dinheiro com separador de milhar: 1000000 -> "1.000.000"
function Loja.formatar(valor: number): string
	local texto = tostring(math.floor(valor))
	local resultado = string.reverse(string.gsub(string.reverse(texto), "(%d%d%d)", "%1."))
	return (string.gsub(resultado, "^%.", ""))
end

assert(Loja.formatar(1000000) == "1.000.000" and Loja.formatar(950) == "950", "Loja: formatar dinheiro")
assert(Loja.precoNivel(Loja.POR_ID.SandaliasHermes, 3) == 240000 and select(3, Loja.bonus(Loja.POR_ID.Elmo, 5)) == 35, "Loja: níveis")
do
	local itens, niveis = { Toalha = true, FaixaCabeca = true, Elmo = true }, { Toalha = 2 }
	assert(Loja.reembolso(itens, niveis) == 258000 and itens.Elmo and not itens.Toalha and Loja.reembolso(itens, niveis) == 0, "Loja: reembolso")
end

return Loja
