--!strict
-- VISUAIS: peças só de aparência (nunca dão força). Um por lugar. Vêm da loja, dos pacotes ou dos presentes; quem
-- monta no corpo é src/server/Visuais.luau. As tangas usam o estilo de mesmo id em src/shared/Roupas.luau.

local Visuais = {}

export type Visual = {
	id: string,
	nome: string,
	lugar: string, -- "Tanga", "Rastro", "Halo" ou "Asas"
	descricao: string,
	icone: string,
	cor: Color3,
	cores: { Color3 }?, -- rastros: da ponta nova à velha
}

Visuais.LUGARES = { Tanga = "Tanga", Rastro = "Rastro", Halo = "Halo", Asas = "Asas" } :: { [string]: string }

local rgb = Color3.fromRGB
Visuais.LISTA = {
	{ id = "Purpura", nome = "Tanga púrpura imperial", lugar = "Tanga", icone = "rbxassetid://123260255871905", cor = rgb(112, 44, 140), descricao = "O tecido mais caro do mundo antigo, com barra de ouro." },
	{ id = "Obsidiana", nome = "Tanga de obsidiana", lugar = "Tanga", icone = "rbxassetid://123260255871905", cor = rgb(44, 42, 52), descricao = "Pano negro com barra e cinto de aço escuro." },
	{ id = "Heroi", nome = "Tanga do Herói", lugar = "Tanga", icone = "rbxassetid://123260255871905", cor = rgb(40, 120, 92), descricao = "Verde de louro e bronze polido. Só no Pacote do Herói." },
	{ id = "Divina", nome = "Tanga divina", lugar = "Tanga", icone = "rbxassetid://123260255871905", cor = rgb(250, 226, 150), descricao = "Tecida em fio de ouro. Só no Pacote Divino." },
	{ id = "Patrono", nome = "Tanga do Patrono", lugar = "Tanga", icone = "rbxassetid://123260255871905", cor = rgb(150, 36, 50), descricao = "Vinho profundo com prata. Só para Patronos do Olimpo." },
	{ id = "RastroOuro", nome = "Rastro de ouro", lugar = "Rastro", icone = "rbxassetid://86649569946179", cor = rgb(255, 200, 80), cores = { rgb(255, 240, 180), rgb(255, 190, 60) }, descricao = "Fitas douradas seguem os seus passos." },
	{ id = "RastroRaios", nome = "Rastro da tempestade", lugar = "Rastro", icone = "rbxassetid://86649569946179", cor = rgb(110, 180, 255), cores = { rgb(230, 245, 255), rgb(70, 140, 255) }, descricao = "O azul dos raios de Zeus atrás de você." },
	{ id = "RastroCampeao", nome = "Rastro do Campeão", lugar = "Rastro", icone = "rbxassetid://86649569946179", cor = rgb(224, 40, 70), cores = { rgb(255, 210, 120), rgb(214, 24, 60) }, descricao = "Rubro e ouro. Só no Pacote do Campeão." },
	{ id = "RastroLouros", nome = "Rastro de louros", lugar = "Rastro", icone = "rbxassetid://86649569946179", cor = rgb(120, 200, 110), cores = { rgb(214, 255, 190), rgb(80, 170, 80) }, descricao = "Prêmio de quem completa os sete dias de presentes." },
	{ id = "HaloSolar", nome = "Halo solar", lugar = "Halo", icone = "rbxassetid://121869889001848", cor = rgb(255, 206, 90), descricao = "O disco do sol de Apolo, com raios de ouro, atrás da cabeça." },
	{ id = "AsasNike", nome = "Asas de Nike", lugar = "Asas", icone = "rbxassetid://76574954039008", cor = rgb(246, 236, 210), descricao = "As asas da deusa da vitória, em três fileiras de penas de marfim e ouro." },
} :: { Visual }

Visuais.POR_ID = {} :: { [string]: Visual }
for _, v in Visuais.LISTA do
	Visuais.POR_ID[v.id] = v
	assert(Visuais.LUGARES[v.lugar], "Visuais: lugar de " .. v.id)
end

return Visuais
