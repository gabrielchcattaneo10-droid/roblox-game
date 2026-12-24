--!strict
-- ROUPAS: a tanga grega que todo personagem usa (malhas: tools/roupas/tanga.py; quem veste: src/server/Roupa.luau;
-- o balanço do pano: src/client/tanga.client.luau).
-- Cada ESTILO é uma combinação de cor e material das três peças: o pano, a barra (bainha e borda da fenda) e o
-- cinto com o medalhão. Para um estilo novo basta pôr mais uma linha aqui; quem usa qual estilo é o atributo
-- "Roupa" do jogador (o id do estilo; sem ele, PADRAO).

export type Estilo = {
	id: string,
	nome: string,
	pano: Color3,
	materialPano: Enum.Material,
	barra: Color3,
	materialBarra: Enum.Material,
	cinto: Color3,
	materialCinto: Enum.Material,
}

local Roupas = {}

local OURO = Color3.fromRGB(226, 182, 74)

Roupas.ESTILOS = {
	{
		id = "Branca",
		nome = "Tanga grega",
		pano = Color3.fromRGB(246, 243, 234),
		materialPano = Enum.Material.Fabric,
		barra = OURO,
		materialBarra = Enum.Material.Metal,
		cinto = OURO,
		materialCinto = Enum.Material.Metal,
	},
	-- as dos rivais das provas (src/shared/Eventos.luau)
	{
		id = "Rubra",
		nome = "Tanga rubra",
		pano = Color3.fromRGB(136, 36, 42),
		materialPano = Enum.Material.Fabric,
		barra = OURO,
		materialBarra = Enum.Material.Metal,
		cinto = OURO,
		materialCinto = Enum.Material.Metal,
	},
	{
		id = "Egeu",
		nome = "Tanga do Egeu",
		pano = Color3.fromRGB(46, 92, 142),
		materialPano = Enum.Material.Fabric,
		barra = OURO,
		materialBarra = Enum.Material.Metal,
		cinto = OURO,
		materialCinto = Enum.Material.Metal,
	},
	{
		id = "Bronze",
		nome = "Tanga de bronze",
		pano = Color3.fromRGB(92, 64, 44),
		materialPano = Enum.Material.Fabric,
		barra = Color3.fromRGB(166, 110, 56),
		materialBarra = Enum.Material.Metal,
		cinto = Color3.fromRGB(166, 110, 56),
		materialCinto = Enum.Material.Metal,
	},
	-- as da loja, dos pacotes e do Patrono (src/shared/Visuais.luau)
	{
		id = "Purpura",
		nome = "Tanga púrpura imperial",
		pano = Color3.fromRGB(112, 44, 140),
		materialPano = Enum.Material.Fabric,
		barra = Color3.fromRGB(226, 182, 74),
		materialBarra = Enum.Material.Metal,
		cinto = Color3.fromRGB(226, 182, 74),
		materialCinto = Enum.Material.Metal,
	},
	{
		id = "Obsidiana",
		nome = "Tanga de obsidiana",
		pano = Color3.fromRGB(36, 34, 42),
		materialPano = Enum.Material.Fabric,
		barra = Color3.fromRGB(120, 124, 136),
		materialBarra = Enum.Material.Metal,
		cinto = Color3.fromRGB(120, 124, 136),
		materialCinto = Enum.Material.Metal,
	},
	{
		id = "Heroi",
		nome = "Tanga do Herói",
		pano = Color3.fromRGB(40, 120, 92),
		materialPano = Enum.Material.Fabric,
		barra = Color3.fromRGB(190, 128, 66),
		materialBarra = Enum.Material.Metal,
		cinto = Color3.fromRGB(190, 128, 66),
		materialCinto = Enum.Material.Metal,
	},
	{
		id = "Divina",
		nome = "Tanga divina",
		pano = Color3.fromRGB(250, 226, 150),
		materialPano = Enum.Material.Fabric,
		barra = Color3.fromRGB(255, 206, 84),
		materialBarra = Enum.Material.Metal,
		cinto = Color3.fromRGB(255, 206, 84),
		materialCinto = Enum.Material.Metal,
	},
	{
		id = "Patrono",
		nome = "Tanga do Patrono",
		pano = Color3.fromRGB(150, 36, 50),
		materialPano = Enum.Material.Fabric,
		barra = Color3.fromRGB(206, 210, 220),
		materialBarra = Enum.Material.Metal,
		cinto = Color3.fromRGB(206, 210, 220),
		materialCinto = Enum.Material.Metal,
	},
} :: { Estilo }

Roupas.PADRAO = "Branca"

Roupas.POR_ID = {} :: { [string]: Estilo }
for _, estilo in Roupas.ESTILOS do
	Roupas.POR_ID[estilo.id] = estilo
end

-- o estilo do id (ou o padrão, se o id não existe)
function Roupas.estilo(id: string?): Estilo
	return (id and Roupas.POR_ID[id]) or Roupas.POR_ID[Roupas.PADRAO]
end

return Roupas
