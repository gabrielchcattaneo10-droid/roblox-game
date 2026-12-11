--!strict
-- GERADO por tools/musculos/pecas.py (não edite à mão: mude os músculos lá e gere de novo).
-- Peças de cada grupo: parte do corpo, centro (em relação ao centro da parte, lado direito) e tamanho no
-- meio do caminho (50%). As malhas ficam em ServerStorage > ModelosMusculos com o nome da peça e o lado
-- ("_D" / "_E"). Grupo que não está aqui ainda não tem peça.
return {
	Ombros = {
		{ nome = "DeltoideLateral", parte = "UpperArm", simetrico = true, centro = Vector3.new(0.0538, 0.4147, 0.0197), tamanho = Vector3.new(0.8436, 0.8942, 0.5875) },
		{ nome = "DeltoideAnterior", parte = "UpperArm", simetrico = true, centro = Vector3.new(0.0449, 0.3376, -0.3145), tamanho = Vector3.new(0.6967, 0.6867, 0.4649) },
		{ nome = "DeltoidePosterior", parte = "UpperArm", simetrico = true, centro = Vector3.new(0.0670, 0.3171, 0.3050), tamanho = Vector3.new(0.6489, 0.6397, 0.4462) },
	},
	Peitoral = {
		{ nome = "Peitoral", parte = "UpperTorso", simetrico = true, centro = Vector3.new(0.5204, 0.3566, -0.6048), tamanho = Vector3.new(1.0435, 0.9164, 0.4270), crescer = Vector3.new(0.3000, 0.3000, 1.0000) },
	},
	Costas = {
		{ nome = "TrapezioSuperior", parte = "UpperTorso", simetrico = true, centro = Vector3.new(0.5453, 1.0240, 0.1714), tamanho = Vector3.new(0.5711, 0.3385, 0.5398), crescer = Vector3.new(0.3000, 1.0000, 0.3000) },
		{ nome = "Trapezio", parte = "UpperTorso", simetrico = true, centro = Vector3.new(0.3868, 0.4447, 0.5011), tamanho = Vector3.new(0.9596, 1.3189, 0.3021), crescer = Vector3.new(0.3000, 0.3000, 1.0000) },
		{ nome = "Infraespinhal", parte = "UpperTorso", simetrico = true, centro = Vector3.new(0.5841, 0.5373, 0.5317), tamanho = Vector3.new(0.6032, 0.6051, 0.2653), crescer = Vector3.new(0.3000, 0.3000, 1.0000) },
		{ nome = "RedondoMaior", parte = "UpperTorso", simetrico = true, centro = Vector3.new(0.7175, 0.1949, 0.5178), tamanho = Vector3.new(0.4118, 0.3954, 0.2377), crescer = Vector3.new(0.3000, 0.3000, 1.0000) },
		{ nome = "Dorsal", parte = "UpperTorso", simetrico = true, centro = Vector3.new(0.5769, -0.3134, 0.5338), tamanho = Vector3.new(0.8000, 1.1199, 0.3256), crescer = Vector3.new(0.3000, 0.3000, 1.0000) },
		{ nome = "Eretor", parte = "UpperTorso", simetrico = true, centro = Vector3.new(0.1387, -0.5246, 0.4888), tamanho = Vector3.new(0.3405, 0.8907, 0.2356), crescer = Vector3.new(0.3000, 0.3000, 1.0000) },
		{ nome = "DorsalLateral", parte = "UpperTorso", simetrico = true, centro = Vector3.new(0.7999, 0.0539, 0.2163), tamanho = Vector3.new(0.5809, 1.0063, 0.8527), crescer = Vector3.new(0.3000, 0.3000, 1.0000) },
	},
	Abdomen = {
		{ nome = "Abdomen", parte = "UpperTorso", simetrico = false, centro = Vector3.new(-0.0003, -0.3662, -0.4776), tamanho = Vector3.new(1.8536, 1.3137, 0.3038), crescer = Vector3.new(0.3000, 0.3000, 1.0000) },
	},
	Biceps = {
		{ nome = "Biceps", parte = "UpperArm", simetrico = true, centro = Vector3.new(0.0168, -0.0102, -0.1542), tamanho = Vector3.new(0.9582, 0.9732, 0.5441) },
	},
	Triceps = {
		{ nome = "Triceps", parte = "UpperArm", simetrico = true, centro = Vector3.new(-0.0398, 0.0336, 0.1368), tamanho = Vector3.new(0.8950, 1.0536, 0.6778) },
	},
	Antebracos = {
		{ nome = "Antebraco", parte = "LowerArm", simetrico = true, centro = Vector3.new(-0.0359, -0.0760, 0.0002), tamanho = Vector3.new(0.9231, 1.0316, 0.9956) },
	},
	Quadriceps = {
		{ nome = "Quadriceps", parte = "UpperLeg", simetrico = true, centro = Vector3.new(0.0749, 0.2385, -0.1193), tamanho = Vector3.new(0.9082, 1.0005, 0.8554) },
	},
	Posteriores = {
		{ nome = "Posteriores", parte = "UpperLeg", simetrico = true, centro = Vector3.new(0.0065, 0.1543, 0.2672), tamanho = Vector3.new(0.9645, 0.9796, 0.5184) },
	},
	Panturrilhas = {
		{ nome = "Panturrilha", parte = "LowerLeg", simetrico = true, centro = Vector3.new(-0.0312, 0.3529, 0.0409), tamanho = Vector3.new(1.0040, 0.7957, 1.0238) },
	},
	Gluteos = {
		{ nome = "Gluteo", parte = "LowerTorso", simetrico = true, centro = Vector3.new(0.3476, -0.3504, 0.3448), tamanho = Vector3.new(0.9586, 0.6955, 0.5398) },
	},
}
