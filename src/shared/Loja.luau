--!strict
-- CATÁLOGO DAS LOJAS (usado pelo servidor, que vende e confere, e pela tela, que mostra).
-- Duas lojas:
--   * Loja (menu e recepção): "Buffs" para sempre: força em dobro, estamina em dobro, classe Zeus e o supino de
--     ouro. Caros, em dinheiro do jogo (o supino também tem Robux).
--   * Loja do Marquinho (embaixo do mezanino, só lá): os acessórios. Cada um tem 5 níveis; o bônus cresce com o
--     nível (nível x o bônus base) e evoluir fica bem mais caro a cada nível (Loja.precoNivel).
-- Itens de Robux têm "robux" e o id do Game Pass ("passe"); a compra é sempre pelo MarketplaceService
-- (src/server/Economia.luau).

local Loja = {}

export type Item = {
	id: string,
	nome: string,
	categoria: string, -- "Buffs" (loja) ou "Acessórios" (Marquinho)
	descricao: string,
	icone: string, -- emoji mostrado no cartão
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
	{ id = "ForcaDobro", nome = "Força em dobro", categoria = "Buffs", preco = 5000000, icone = "💪",
		cor = Color3.fromRGB(220, 70, 60), descricao = "Para sempre: toda repetição dá o dobro de força." },
	{ id = "EstaminaDobro", nome = "Estamina em dobro", categoria = "Buffs", preco = 2000000, icone = "❤️",
		cor = Color3.fromRGB(230, 60, 110), descricao = "Para sempre: sua estamina máxima é dobrada." },
	{ id = "ClasseZeus", nome = "Classe Zeus", categoria = "Buffs", preco = 25000000, icone = "🌩️",
		cor = Color3.fromRGB(90, 170, 255), descricao = "Vira Zeus, Rei do Olimpo, com a aura de raios. Comprada, dá para voltar a ela quando quiser." },
	{ id = "SupinoOuro", nome = "Supino de ouro", categoria = "Buffs", preco = 1000000, robux = 500, passe = 2117486646, icone = "🏆",
		cor = Color3.fromRGB(240, 196, 70), descricao = "Libera o supino do pedestal: a força que você ganha nele é dobrada." },
	-- acessórios (loja do Marquinho)
	{ id = "FaixaCabeca", nome = "Faixa de cabeça", categoria = "Acessórios", lugar = "Cabeca", preco = 8000, regen = 0.5, estamina = 10, icone = "🎽",
		cor = Color3.fromRGB(200, 36, 40), descricao = "Faixa de atleta com listras brancas, amarrada atrás." },
	{ id = "Munhequeiras", nome = "Munhequeiras", categoria = "Acessórios", lugar = "Pulsos", preco = 20000, regen = 0.5, estamina = 10, forca = 2, icone = "🤜",
		cor = Color3.fromRGB(28, 28, 32), descricao = "Firmam o pulso nos supinos e desenvolvimentos." },
	{ id = "Bandagens", nome = "Bandagens nas mãos", categoria = "Acessórios", lugar = "Maos", preco = 35000, regen = 1, estamina = 15, forca = 3, icone = "🩹",
		cor = Color3.fromRGB(240, 236, 226), descricao = "Fita de lutador enrolada nos nós dos dedos." },
	{ id = "Toalha", nome = "Toalha no ombro", categoria = "Acessórios", lugar = "Ombro", preco = 50000, regen = 1.5, estamina = 20, icone = "🧺",
		cor = Color3.fromRGB(240, 236, 226), descricao = "A toalha de linho da academia, com as listras da casa." },
	{ id = "Joelheiras", nome = "Joelheiras", categoria = "Acessórios", lugar = "Joelhos", preco = 80000, regen = 1, estamina = 25, forca = 4, icone = "🦵",
		cor = Color3.fromRGB(30, 30, 36), descricao = "Joelheiras de neoprene para agachar pesado." },
	{ id = "CintoCouro", nome = "Cinto de levantamento", categoria = "Acessórios", lugar = "Cintura", preco = 150000, regen = 2, estamina = 35, forca = 6, icone = "🥋",
		cor = Color3.fromRGB(110, 62, 34), descricao = "Cinto largo de couro com fivela de ouro." },
	{ id = "CoroaLouros", nome = "Coroa de louros", categoria = "Acessórios", lugar = "Cabeca", preco = 400000, regen = 3, estamina = 60, forca = 8, icone = "🌿",
		cor = Color3.fromRGB(214, 170, 60), descricao = "A coroa de ouro dos campeões de Olímpia." },
} :: { Item }

Loja.POR_ID = {} :: { [string]: Item }
for _, item in Loja.ITENS do
	Loja.POR_ID[item.id] = item
end

-- preço para chegar ao nível "nivel" (1 = comprar)
function Loja.precoNivel(item: Item, nivel: number): number
	return (item.preco or 0) * (Loja.MULTIPLICADOR_NIVEL[nivel] or math.huge)
end

-- bônus de um acessório num nível: regen/s, estamina máxima, % de força
function Loja.bonus(item: Item, nivel: number): (number, number, number)
	return (item.regen or 0) * nivel, (item.estamina or 0) * nivel, (item.forca or 0) * nivel
end

-- texto dos bônus de um acessório no nível: "⚡ +2 regen/s   ❤️ +30 estamina   💪 +8% força"
function Loja.textoBonus(item: Item, nivel: number?): string?
	local regen, estamina, forca = Loja.bonus(item, nivel or 1)
	local partes = {}
	if regen > 0 then
		table.insert(partes, `⚡ +{regen} regen/s`)
	end
	if estamina > 0 then
		table.insert(partes, `❤️ +{estamina} estamina`)
	end
	if forca > 0 then
		table.insert(partes, `💪 +{forca}% força`)
	end
	return if #partes > 0 then table.concat(partes, "   ") else nil
end

-- estrelas do nível: "★★☆☆☆"
function Loja.estrelas(nivel: number): string
	return string.rep("★", nivel) .. string.rep("☆", Loja.NIVEL_MAXIMO - nivel)
end

-- dinheiro com separador de milhar: 1000000 -> "1.000.000"
function Loja.formatar(valor: number): string
	local texto = tostring(math.floor(valor))
	local resultado = string.reverse(string.gsub(string.reverse(texto), "(%d%d%d)", "%1."))
	return (string.gsub(resultado, "^%.", ""))
end

assert(Loja.formatar(1000000) == "1.000.000" and Loja.formatar(950) == "950", "Loja: formatar dinheiro")
assert(Loja.precoNivel(Loja.POR_ID.FaixaCabeca, 3) == 96000 and select(3, Loja.bonus(Loja.POR_ID.CintoCouro, 5)) == 30, "Loja: níveis")

return Loja
