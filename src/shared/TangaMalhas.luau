--!strict
-- GERADO por tools/roupas/tanga.py (não edite à mão: mude lá e gere de novo).
-- Peças da tanga: centro e tamanho no espaço do LowerTorso do "Man" (escala 1). As malhas ficam em
-- ServerStorage > ModelosRoupas com estes nomes. "ossos" = tem os ossos das colunas (balança).
-- colunas[i] = direção (para fora) da coluna de ossos C<i>_1 / C<i>_2; pontas[i] = ponto da bainha dela.
-- corpo = meia-largura (X) e meia-profundidade (Z) do corpo sem músculos debaixo do pano; quadril = Size do
-- LowerTorso nessa escala (para saber quanto o corpo de agora cresceu).
return {
	corpo = Vector3.new(0.8325, 0.0000, 0.5208),
	quadril = Vector3.new(1.6651, 0.6330, 1.0416),
	pecas = {
		{ nome = "Tanga_Pano", ossos = true, centro = Vector3.new(-0.0623, -0.3379, 0.0021), tamanho = Vector3.new(2.3653, 1.2297, 1.7275) },
		{ nome = "Tanga_Barra", ossos = true, centro = Vector3.new(-0.0623, -0.3444, 0.0021), tamanho = Vector3.new(2.3897, 1.2448, 1.7520) },
		{ nome = "Tanga_Cinto", ossos = false, centro = Vector3.new(0.0188, 0.1728, -0.0320), tamanho = Vector3.new(1.9565, 0.2290, 1.3503) },
	},
	colunas = {
		Vector3.new(0.0000, 0.0000, -1.0000),
		Vector3.new(0.7071, 0.0000, -0.7071),
		Vector3.new(1.0000, 0.0000, -0.0000),
		Vector3.new(0.7071, 0.0000, 0.7071),
		Vector3.new(0.0000, 0.0000, 1.0000),
		Vector3.new(-0.7071, 0.0000, 0.7071),
		Vector3.new(-1.0000, 0.0000, 0.0000),
		Vector3.new(-0.7071, 0.0000, -0.7071),
	},
	pontas = {
		Vector3.new(0.0000, -0.9200, -0.7786),
		Vector3.new(0.8828, -0.9200, -0.6180),
		Vector3.new(1.1123, -0.9200, -0.0000),
		Vector3.new(0.8828, -0.9200, 0.6180),
		Vector3.new(0.0000, -0.9200, 0.7786),
		Vector3.new(-0.8828, -0.9200, 0.6180),
		Vector3.new(-1.1123, -0.9200, 0.0000),
		Vector3.new(-0.8828, -0.9200, -0.6180),
	},
	ossos = {
		{ nome = "Raiz", pai = nil, posicao = Vector3.new(0.0000, 0.2000, 0.0000) },
		{ nome = "C1_1", pai = "Raiz", posicao = Vector3.new(0.0000, -0.1500, -0.6285) },
		{ nome = "C1_2", pai = "C1_1", posicao = Vector3.new(0.0000, -0.5500, -0.7185) },
		{ nome = "C2_1", pai = "Raiz", posicao = Vector3.new(0.8638, -0.1500, -0.5578) },
		{ nome = "C2_2", pai = "C2_1", posicao = Vector3.new(0.8549, -0.5500, -0.5812) },
		{ nome = "C3_1", pai = "Raiz", posicao = Vector3.new(0.9732, -0.1500, -0.0000) },
		{ nome = "C3_2", pai = "C3_1", posicao = Vector3.new(1.0568, -0.5500, -0.0000) },
		{ nome = "C4_1", pai = "Raiz", posicao = Vector3.new(0.8638, -0.1500, 0.5578) },
		{ nome = "C4_2", pai = "C4_1", posicao = Vector3.new(0.8549, -0.5500, 0.5812) },
		{ nome = "C5_1", pai = "Raiz", posicao = Vector3.new(0.0000, -0.1500, 0.6285) },
		{ nome = "C5_2", pai = "C5_1", posicao = Vector3.new(0.0000, -0.5500, 0.7185) },
		{ nome = "C6_1", pai = "Raiz", posicao = Vector3.new(-0.8638, -0.1500, 0.5578) },
		{ nome = "C6_2", pai = "C6_1", posicao = Vector3.new(-0.8549, -0.5500, 0.5812) },
		{ nome = "C7_1", pai = "Raiz", posicao = Vector3.new(-0.9732, -0.1500, 0.0000) },
		{ nome = "C7_2", pai = "C7_1", posicao = Vector3.new(-1.0568, -0.5500, 0.0000) },
		{ nome = "C8_1", pai = "Raiz", posicao = Vector3.new(-0.8638, -0.1500, -0.5578) },
		{ nome = "C8_2", pai = "C8_1", posicao = Vector3.new(-0.8549, -0.5500, -0.5812) },
	},
}
