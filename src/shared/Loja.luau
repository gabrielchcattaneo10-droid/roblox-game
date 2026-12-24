--!strict
-- CATÁLOGO DAS LOJAS (usado pelo servidor, que vende e confere, e pela tela, que mostra).
-- Duas lojas:
--   * Loja (menu e recepção): "Buffs" para sempre: força em dobro, estamina em dobro, classe Zeus e o supino de
--     ouro. Caros, em dinheiro do jogo (o supino também tem Robux).
--   * Loja do Marquinho (na Câmara das Relíquias, só lá): os acessórios. Cada um tem 5 níveis; o bônus cresce com o
--     nível (nível x o bônus base) e evoluir fica bem mais caro a cada nível (Loja.precoNivel).
-- Itens de Robux têm "robux" e o id do Game Pass ("passe"); a compra é sempre pelo MarketplaceService
-- (src/server/Economia.luau).

local LocalizationService = game:GetService("LocalizationService")
local RunService = game:GetService("RunService")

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
	passe: number?, -- id do Game Pass (0 = ainda não criado: o botão de Robux só aparece no Studio)
	lugar: string?, -- acessórios: onde fica no corpo (um por lugar)
	-- acessórios, por nível (no nível n vale n vezes isto):
	regen: number?, -- estamina por segundo a mais descansando
	estamina: number?, -- estamina máxima a mais
	forca: number?, -- % a mais de força ganha por repetição
	forcas: { number }?, -- ou a % de cada nível, para os que disparam nos últimos (no lugar de "forca")
	visuais: { string }?, -- o que cada nível mostra (as malhas: src/server/Acessorios.luau)
}

Loja.NIVEL_MAXIMO = 5
Loja.NOMES_NIVEL = { "Básico", "Reforçado", "Aprimorado", "Lendário", "Divino" }
-- onde cada acessório fica (um por lugar)
Loja.LUGARES = { Cabeca = "Cabeça", Pescoco = "Pescoço", Ombros = "Ombros", Costas = "Costas", Antebracos = "Antebraços", Cintura = "Cintura", Pes = "Pernas e pés" } :: { [string]: string }
-- preço de cada nível = preço do nível 1 x isto (comprar = nível 1; evoluir = o próximo)
Loja.MULTIPLICADOR_NIVEL = { 1, 4, 12, 35, 100 }

Loja.ITENS = {
	-- buffs (para sempre)
	{ id = "ForcaDobro", nome = "Força em dobro", categoria = "Buffs", preco = 5000000, icone = "rbxassetid://84264616173150",
		cor = Color3.fromRGB(220, 70, 60), descricao = "Para sempre: toda repetição dá o dobro de força." },
	{ id = "EstaminaDobro", nome = "Estamina em dobro", categoria = "Buffs", preco = 2000000, icone = "rbxassetid://91395889204609",
		cor = Color3.fromRGB(230, 60, 110), descricao = "Para sempre: sua estamina máxima é dobrada." },
	{ id = "ClasseZeus", nome = "Classe Zeus", categoria = "Buffs", preco = 25000000, robux = 999, passe = 0, icone = "rbxassetid://109407335681224",
		cor = Color3.fromRGB(90, 170, 255), descricao = "Vira Zeus, Rei do Olimpo, com a aura divina de raios dourados. Comprada, dá para voltar a ela quando quiser." },
	{ id = "SupinoOuro", nome = "Supino de ouro", categoria = "Buffs", preco = 1000000, robux = 500, passe = 2117486646, icone = "rbxassetid://135756109309410",
		cor = Color3.fromRGB(240, 196, 70), descricao = "Libera o supino do pedestal: a força que você ganha nele é dobrada." },
	-- acessórios (loja do Marquinho)
	{ id = "SandaliasHermes", nome = "Sandálias de Hermes", categoria = "Acessórios", lugar = "Pes", preco = 20000, regen = 2, estamina = 25, forca = 3, icone = "rbxassetid://113668006519070",
		cor = Color3.fromRGB(176, 122, 62), descricao = "Couro trançado até a canela, grega de ouro e as asas do mensageiro dos deuses.",
		visuais = { "Couro opaco, com a asa do mensageiro no tornozelo.",
			"Couro tratado e uma faixa de rebites de bronze por cima do trançado.",
			"Cor viva e a faixa de grega dourada com uma asinha a mais.",
			"Faixa de ouro com safira e asas de marfim.",
			"Faixa de marfim e ouro, asas maiores e a safira acesa." } },
	{ id = "ColarHercules", nome = "Colar de Hércules", categoria = "Acessórios", lugar = "Pescoco", preco = 60000, regen = 2, estamina = 35, forca = 5, icone = "rbxassetid://101716442369894",
		cor = Color3.fromRGB(226, 182, 74), descricao = "Medalhão de ouro vazado com o busto do herói, na corrente de elos.",
		visuais = { "Medalhão sem brilho na corrente de elos.",
			"Aro de corda de bronze em volta do medalhão.",
			"Ouro vivo, aro de aço com gomos dourados e raios curtos.",
			"Aro de ouro com rubis e raios longos.",
			"Ouro claro com vinte raios e as pedras acesas." } },
	{ id = "Elmo", nome = "Elmo espartano", categoria = "Acessórios", lugar = "Cabeca", preco = 200000, regen = 2, estamina = 45, forca = 7, icone = "rbxassetid://75457885235968",
		cor = Color3.fromRGB(84, 90, 104), descricao = "Aço escuro de guerra com a crina preta. Cobre a cabeça toda.",
		visuais = { "Aço fosco, sem enfeite, com a crina preta.",
			"Aço limpo e a testeira de bronze com o lambda de Esparta.",
			"Aço polido e a testeira larga com a grega de ouro.",
			"Testeira de ouro com rubis e os louros da vitória.",
			"Testeira de ouro claro com safiras, louros altos e o lambda aceso." } },
	{ id = "MantoLeao", nome = "Manto do Leão de Nemeia", categoria = "Acessórios", lugar = "Costas", preco = 400000, regen = 3, estamina = 60, forca = 8, icone = "rbxassetid://112085741367003",
		cor = Color3.fromRGB(204, 142, 66), descricao = "A pele do leão que Hércules venceu: a cabeça de capuz e a capa de pelo.",
		visuais = { "Pele desbotada, presa por dois broches.",
			"Pele limpa e o peitoral de bronze com cinco garras do leão.",
			"Pelo de cor viva, peitoral dourado com sete garras e o sol de Nemeia.",
			"Peitoral de ouro com nove garras e o rubi no sol.",
			"Ouro claro, garras maiores e o sol aceso." } },
	-- (os braceletes e a coroa só dão estamina e recuperação; os outros quatro dão força, muita nos últimos níveis)
	{ id = "BraceletesHefesto", nome = "Braceletes de Hefesto", categoria = "Acessórios", lugar = "Antebracos", preco = 35000, regen = 2, estamina = 30, icone = "rbxassetid://117145002901300",
		cor = Color3.fromRGB(214, 112, 48), descricao = "Um par saído da forja do deus ferreiro, com a chama dele no meio.",
		visuais = { "Couro com duas correias afiveladas e a chama da forja em bronze.",
			"Bronze martelado: placa oval com a chama em relevo, frisos e rebites.",
			"Aço polido com filetes de ouro, grega nas bordas e o martelo gravado.",
			"Ouro maciço: chama esmaltada, rubis e labaredas de metal no punho.",
			"Metal negro rachado com brasa viva por dentro e a chama acesa." } },
	{ id = "CinturaoHipolita", nome = "Cinturão de Hipólita", categoria = "Acessórios", lugar = "Cintura", preco = 90000, regen = 2, estamina = 40, forcas = { 3, 7, 14, 26, 45 }, icone = "rbxassetid://121028079128796",
		cor = Color3.fromRGB(196, 62, 62), descricao = "O cinturão da rainha das amazonas: a fivela leva o machado de duas lâminas.",
		visuais = { "Tira de couro com rebites e a fivela redonda de bronze.",
			"Placas de bronze pregadas no couro e duas pontas pendentes.",
			"Aço com a grega de ouro em volta, fivela cravejada e quatro lâminas.",
			"Ouro com rubis na volta toda, fivela esmaltada e seis lâminas.",
			"Marfim e ouro com safiras, asas da vitória na fivela e a pedra acesa." } },
	{ id = "GrevasAquiles", nome = "Grevas de Aquiles", categoria = "Acessórios", lugar = "Pes", preco = 120000, regen = 2, estamina = 45, forcas = { 4, 9, 18, 32, 55 }, icone = "rbxassetid://99224540958744",
		cor = Color3.fromRGB(92, 128, 196), descricao = "A proteção de canela do herói, com sandálias. Ocupam o lugar das Sandálias de Hermes.",
		visuais = { "Couro com correias, vareta de bronze na frente e a palmeta.",
			"Chapa de bronze com a canela moldada e a palmeta em relevo.",
			"Aço mais alto, bordas de ouro, grega no tornozelo e as ondas do mar.",
			"Ouro com rubis e um leque de penas de metal no joelho.",
			"Metal negro e ouro, leque duplo, barbatanas de onda e a safira acesa." } },
	{ id = "CoroaApolo", nome = "Coroa de Apolo", categoria = "Acessórios", lugar = "Cabeca", preco = 150000, regen = 3, estamina = 50, icone = "rbxassetid://98166913872713",
		cor = Color3.fromRGB(240, 178, 60), descricao = "A coroa do deus do sol. Fica por cima do cabelo.",
		visuais = { "Aro fino de bronze com um sol pequeno na testa.",
			"Aro dourado com folhas de louro dos dois lados do sol.",
			"Esmalte azul com a grega de ouro e os primeiros raios em pé.",
			"Ouro com rubis e treze raios na frente.",
			"Marfim e ouro: dezessete raios com a ponta acesa e o sol brilhando." } },
	{ id = "OmbreirasAtlas", nome = "Ombreiras de Atlas", categoria = "Acessórios", lugar = "Ombros", preco = 250000, regen = 3, estamina = 65, forcas = { 6, 13, 26, 48, 80 }, icone = "rbxassetid://130996574118289",
		cor = Color3.fromRGB(64, 104, 184), descricao = "Quem segura o céu nas costas precisa de ombros à altura. Trazem o globo de anéis.",
		visuais = { "Cúpula de couro com a borda de bronze e o globo pequeno.",
			"Bronze com duas lâminas de baixo, rebites e o globo emoldurado.",
			"Aço com três lâminas, filetes de ouro e as ondas do mundo gravadas.",
			"Ouro com safiras e a crista de penas em cima.",
			"Esmalte da noite cheio de estrelas, crista alta e o globo aceso." } },
	{ id = "MantoZeus", nome = "Manto de Zeus", categoria = "Acessórios", lugar = "Costas", preco = 500000, regen = 4, estamina = 80, forcas = { 8, 18, 38, 70, 120 }, icone = "rbxassetid://136498180212468",
		cor = Color3.fromRGB(70, 110, 210), descricao = "O manto azul do rei do Olimpo, preso por dois broches com o raio.",
		visuais = { "Lã azul com um fio claro na barra e broches de bronze.",
			"Barra dupla, o raio bordado nas costas e corrente entre os broches.",
			"Lã fina com a grega de ouro na barra e o raio dentro do círculo.",
			"Mais longo: a águia de Zeus com o raio nas garras e estrelas bordadas.",
			"A noite descendo pela barra, franja de ouro e os broches acesos." } },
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
	return (item.regen or 0) * nivel, (item.estamina or 0) * nivel, if item.forcas then item.forcas[nivel] or 0 else (item.forca or 0) * nivel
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

-- dinheiro com separador de milhar: 1000000 -> "1.000.000" (na tela de quem joga em inglês, "1,000,000")
local PONTO = RunService:IsServer() or string.find(LocalizationService.RobloxLocaleId, "^en") == nil
function Loja.formatar(valor: number): string
	local texto = tostring(math.floor(valor))
	local resultado = string.reverse(string.gsub(string.reverse(texto), "(%d%d%d)", "%1."))
	resultado = string.gsub(resultado, "^%.", "")
	return if PONTO then resultado else (string.gsub(resultado, "%.", ","))
end
-- o mesmo num texto pronto que veio do servidor (lá não se sabe o idioma de quem vai ler)
function Loja.numeros(texto: string): string
	return if PONTO then texto else (string.gsub(texto, "(%d)%.(%d%d%d)", "%1,%2"))
end

assert(#Loja.formatar(1000000) == 9 and Loja.formatar(950) == "950", "Loja: formatar dinheiro")
assert(Loja.precoNivel(Loja.POR_ID.SandaliasHermes, 3) == 240000 and select(3, Loja.bonus(Loja.POR_ID.Elmo, 5)) == 35 and select(3, Loja.bonus(Loja.POR_ID.MantoZeus, 5)) == 120, "Loja: níveis")
for _, item in Loja.ITENS do
	if item.categoria == "Acessórios" then
		assert(item.visuais and #item.visuais == Loja.NIVEL_MAXIMO and item.lugar and Loja.LUGARES[item.lugar] and not Loja.ANTIGOS[item.id], "Loja: " .. item.id)
	end
end
do
	local itens, niveis = { Toalha = true, FaixaCabeca = true, Elmo = true }, { Toalha = 2 }
	assert(Loja.reembolso(itens, niveis) == 258000 and itens.Elmo and not itens.Toalha and Loja.reembolso(itens, niveis) == 0, "Loja: reembolso")
end

return Loja
