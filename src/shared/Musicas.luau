--!strict
-- MÚSICAS do tocador (src/client/Musica.luau) e da aba Músicas da loja (src/client/PremiumTela.luau).
-- As grátis são da biblioteca da Roblox (DistroKid): liberadas para tocar em jogos, mas os termos não deixam cobrar por
-- elas. As pagas são só as ORIGINAIS, compostas para este jogo por tools/musicas/compor.py (assets/musicas).

local Musicas = {}

export type Faixa = {
	nome: string,
	id: number,
	passe: string?, -- Game Pass que libera (src/shared/Premium.luau); sem isso é grátis
	texto: string?,
}

Musicas.LISTA = {
	{ nome = "Mass Protocol", id = 116178920952188 },
	{ nome = "Heavy Ambition", id = 75178479436876 },
	{ nome = "Burn Phase", id = 111109727936195 },
	{ nome = "Blackout Mode", id = 120323130978542 },
	{ nome = "Steel Over Flesh", id = 136969282109646 },
	{ nome = "Run of Titans", id = 128775894052374 },
	{ nome = "Heroic Stride", id = 74216144058839 },
	{ nome = "Celestial Gym", id = 100836633829502 },
	{ nome = "Stadium Workout", id = 77242297475320 },
	{ nome = "Unbreakable", id = 117452360335169 },
	{ nome = "High Impact", id = 132270565368909 },
	{ nome = "Gym Phonk", id = 125080074540092 },
	{ nome = "Marcha dos Titãs", id = 106212967454640, passe = "TrilhasOlimpo", texto = "Tambores de guerra, coro e metais." },
	{ nome = "Forja de Hefesto", id = 124438350731447, passe = "TrilhasOlimpo", texto = "Grave pesado no ritmo da bigorna." },
	{ nome = "Lira de Apolo", id = 88019923220925, passe = "TrilhasOlimpo", texto = "Lira calma para descansar entre as séries." },
	{ nome = "Fúria do Olimpo", id = 99717786962228, passe = "TrilhasOlimpo", texto = "Acelerada, para a última série." },
} :: { Faixa }

Musicas.PREVIA = 20 -- segundos de amostra na loja

return Musicas
