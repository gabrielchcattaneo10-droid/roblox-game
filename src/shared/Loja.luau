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
}

Loja.CATEGORIAS = { "Acessórios", "Aparelhos" }

Loja.ITENS = {
	{ id = "FaixaCabeca", nome = "Faixa de cabeça", categoria = "Acessórios", lugar = "Cabeca", preco = 2500, regen = 1, icone = "🎽",
		cor = Color3.fromRGB(196, 40, 40), descricao = "Faixa vermelha de atleta, segura o suor no treino pesado." },
	{ id = "Munhequeiras", nome = "Munhequeiras", categoria = "Acessórios", lugar = "Pulsos", preco = 5000, regen = 1, icone = "🤜",
		cor = Color3.fromRGB(30, 30, 34), descricao = "Firmam o pulso nos supinos e desenvolvimentos." },
	{ id = "Toalha", nome = "Toalha no ombro", categoria = "Acessórios", lugar = "Ombro", preco = 8000, regen = 2, icone = "🧺",
		cor = Color3.fromRGB(236, 232, 220), descricao = "A toalha de linho da academia, sempre por perto." },
	{ id = "CintoCouro", nome = "Cinto de levantamento", categoria = "Acessórios", lugar = "Cintura", preco = 15000, regen = 3, icone = "🥋",
		cor = Color3.fromRGB(110, 62, 34), descricao = "Cinto largo de couro para agachamentos pesados." },
	{ id = "CoroaLouros", nome = "Coroa de louros", categoria = "Acessórios", lugar = "Cabeca", preco = 60000, regen = 5, icone = "🌿",
		cor = Color3.fromRGB(214, 170, 60), descricao = "A coroa dos campeões de Olímpia." },
	{ id = "SupinoOuro", nome = "Supino de ouro", categoria = "Aparelhos", preco = 1000000, robux = 500, passe = 2117486646, icone = "🏆",
		cor = Color3.fromRGB(240, 196, 70), descricao = "Libera o supino do pedestal: a força que você ganha nele é dobrada." },
} :: { Item }

Loja.POR_ID = {} :: { [string]: Item }
for _, item in Loja.ITENS do
	Loja.POR_ID[item.id] = item
end

-- dinheiro com separador de milhar: 1000000 -> "1.000.000"
function Loja.formatar(valor: number): string
	local texto = tostring(math.floor(valor))
	local resultado = string.reverse(string.gsub(string.reverse(texto), "(%d%d%d)", "%1."))
	return (string.gsub(resultado, "^%.", ""))
end

assert(Loja.formatar(1000000) == "1.000.000" and Loja.formatar(950) == "950", "Loja: formatar dinheiro")

return Loja
