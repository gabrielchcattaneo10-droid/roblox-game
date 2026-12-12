--!strict
-- CATÁLOGO DA LOJA (usado pelo servidor, que vende e confere, e pela tela, que mostra).
-- Itens de dinheiro do jogo têm "preco"; os de Robux têm "robux" e o id do Game Pass ("passe", criado no
-- Creator Dashboard; 0 = ainda não criado: o botão de Robux fica desligado). A compra com Robux é sempre pelo
-- MarketplaceService (src/server/Economia.luau).

local Loja = {}

export type Item = {
	id: string,
	nome: string,
	categoria: string, -- uma das Loja.CATEGORIAS
	descricao: string,
	icone: string, -- emoji mostrado no cartão
	cor: Color3, -- cor do acessório / do cartão
	preco: number?, -- em dinheiro do jogo
	robux: number?,
	passe: number?, -- id do Game Pass
	lugar: string?, -- acessórios: onde fica no corpo (um por lugar)
	regen: number?, -- acessórios: pontos de regen de estamina por segundo a mais quando equipado (main.server)
	estamina: number?, -- acessórios: estamina máxima a mais quando equipado
}

Loja.CATEGORIAS = { "Acessórios", "Aparelhos" }

Loja.ITENS = {
	{ id = "FaixaCabeca", nome = "Faixa de cabeça", categoria = "Acessórios", lugar = "Cabeca", preco = 2500, regen = 1, estamina = 10, icone = "🎽",
		cor = Color3.fromRGB(200, 36, 40), descricao = "Faixa de atleta com listras brancas, amarrada atrás." },
	{ id = "Munhequeiras", nome = "Munhequeiras", categoria = "Acessórios", lugar = "Pulsos", preco = 5000, regen = 1, estamina = 15, icone = "🤜",
		cor = Color3.fromRGB(28, 28, 32), descricao = "Firmam o pulso nos supinos e desenvolvimentos." },
	{ id = "Bandagens", nome = "Bandagens nas mãos", categoria = "Acessórios", lugar = "Maos", preco = 7500, regen = 1.5, estamina = 20, icone = "🩹",
		cor = Color3.fromRGB(240, 236, 226), descricao = "Fita de lutador enrolada nos nós dos dedos." },
	{ id = "Toalha", nome = "Toalha no ombro", categoria = "Acessórios", lugar = "Ombro", preco = 10000, regen = 2, estamina = 20, icone = "🧺",
		cor = Color3.fromRGB(240, 236, 226), descricao = "A toalha de linho da academia, com as listras da casa." },
	{ id = "Joelheiras", nome = "Joelheiras", categoria = "Acessórios", lugar = "Joelhos", preco = 12000, regen = 2, estamina = 30, icone = "🦵",
		cor = Color3.fromRGB(30, 30, 36), descricao = "Joelheiras de neoprene para agachar pesado." },
	{ id = "CintoCouro", nome = "Cinto de levantamento", categoria = "Acessórios", lugar = "Cintura", preco = 15000, regen = 3, estamina = 40, icone = "🥋",
		cor = Color3.fromRGB(110, 62, 34), descricao = "Cinto largo de couro com fivela de ouro." },
	{ id = "CoroaLouros", nome = "Coroa de louros", categoria = "Acessórios", lugar = "Cabeca", preco = 60000, regen = 5, estamina = 80, icone = "🌿",
		cor = Color3.fromRGB(214, 170, 60), descricao = "A coroa de ouro dos campeões de Olímpia." },
	{ id = "SupinoOuro", nome = "Supino de ouro", categoria = "Aparelhos", preco = 1000000, robux = 500, passe = 2117486646, icone = "🏆",
		cor = Color3.fromRGB(240, 196, 70), descricao = "Libera o supino do pedestal: a força que você ganha nele é dobrada." },
} :: { Item }

Loja.POR_ID = {} :: { [string]: Item }
for _, item in Loja.ITENS do
	Loja.POR_ID[item.id] = item
end

-- texto dos bônus de um acessório: "⚡ +2 regen/s   ❤️ +30 estamina"
function Loja.textoBonus(item: Item): string?
	local partes = {}
	if item.regen then
		table.insert(partes, `⚡ +{item.regen} regen/s`)
	end
	if item.estamina then
		table.insert(partes, `❤️ +{item.estamina} estamina`)
	end
	return if #partes > 0 then table.concat(partes, "   ") else nil
end

-- dinheiro com separador de milhar: 1000000 -> "1.000.000"
function Loja.formatar(valor: number): string
	local texto = tostring(math.floor(valor))
	local resultado = string.reverse(string.gsub(string.reverse(texto), "(%d%d%d)", "%1."))
	return (string.gsub(resultado, "^%.", ""))
end

assert(Loja.formatar(1000000) == "1.000.000" and Loja.formatar(950) == "950", "Loja: formatar dinheiro")

return Loja
