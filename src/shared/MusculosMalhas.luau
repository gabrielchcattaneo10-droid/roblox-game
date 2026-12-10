--!strict
-- GERADO por tools/musculos/regioes.py (não edite à mão: mude as formas no MusculosConfig e gere de novo).
-- Uma malha contínua por grupo: parte do corpo, centro (em relação ao centro da parte, lado direito) e
-- tamanho no meio do caminho (50%). As malhas ficam em ServerStorage > ModelosMusculos com o nome do grupo
-- ("_D" / "_E" nos braços e pernas).
return {
	Peitoral = { parte = "UpperTorso", simetrico = false, centro = Vector3.new(-0.0088, 0.5621, -0.5352), tamanho = Vector3.new(2.0558, 1.0522, 0.6473) },
	Costas = { parte = "UpperTorso", simetrico = false, centro = Vector3.new(0.0126, 0.4729, 0.3911), tamanho = Vector3.new(2.0775, 1.9983, 0.7201) },
	Abdomen = { parte = "UpperTorso", simetrico = false, centro = Vector3.new(-0.0006, -0.4187, -0.3422), tamanho = Vector3.new(1.6957, 1.1400, 0.6355) },
	Gluteos = { parte = "LowerTorso", simetrico = false, centro = Vector3.new(0.0183, -0.1155, 0.2183), tamanho = Vector3.new(1.7314, 0.7946, 0.5147) },
	Ombros = { parte = "UpperArm", simetrico = true, centro = Vector3.new(0.1779, 0.5190, -0.0024), tamanho = Vector3.new(1.0372, 0.7800, 1.3294) },
	Biceps = { parte = "UpperArm", simetrico = true, centro = Vector3.new(0.1327, -0.0626, -0.3289), tamanho = Vector3.new(0.6386, 0.5698, 0.6568) },
	Triceps = { parte = "UpperArm", simetrico = true, centro = Vector3.new(0.1687, -0.0817, 0.3769), tamanho = Vector3.new(0.6566, 0.6192, 0.5531) },
	Antebracos = { parte = "LowerArm", simetrico = true, centro = Vector3.new(0.0027, -0.0341, 0.0386), tamanho = Vector3.new(0.8190, 0.5399, 1.2537) },
	Quadriceps = { parte = "UpperLeg", simetrico = true, centro = Vector3.new(0.0269, -0.0604, -0.2670), tamanho = Vector3.new(1.0998, 1.2061, 0.7976) },
	Posteriores = { parte = "UpperLeg", simetrico = true, centro = Vector3.new(0.0455, -0.1673, 0.3246), tamanho = Vector3.new(0.7692, 0.9781, 0.4315) },
	Panturrilhas = { parte = "LowerLeg", simetrico = true, centro = Vector3.new(0.0219, -0.0351, -0.0301), tamanho = Vector3.new(0.6981, 0.5417, 1.1535) },
}
