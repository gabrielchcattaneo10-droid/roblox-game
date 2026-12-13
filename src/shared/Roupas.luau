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
