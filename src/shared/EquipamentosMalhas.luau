--!strict
-- GERADO por tools/equipamentos/gerar.py (não edite à mão: mude lá e gere de novo).
-- Malhas dos equipamentos (assets/equipamentos.glb em ServerStorage > ModelosEquipamentos): a parte do corpo,
-- o centro no espaço dela (corpo "Man" sem músculos) e o tamanho. Medalhao: centro a partir do meio do disco;
-- LeaoCapa: a partir da dobradiça nos ombros.
return {
	Elmo = { parte = "Head", centro = Vector3.new(-0.0021, 0.0391, 0.0636), tamanho = Vector3.new(1.4684, 1.9198, 1.7906) },
	Medalhao = { parte = "UpperTorso", centro = Vector3.new(0.0002, 0.0728, -0.0928), tamanho = Vector3.new(0.7336, 0.8791, 0.2872) },
	Corrente = { parte = "UpperTorso", centro = Vector3.new(-0.0017, 0.7440, -0.0970), tamanho = Vector3.new(1.1333, 0.7307, 1.0694) },
	Sandalia = { parte = "RightFoot", centro = Vector3.new(-0.0000, -0.1421, 0.0037), tamanho = Vector3.new(0.8803, 0.6842, 1.3894) },
	Sandalia_E = { parte = "LeftFoot", centro = Vector3.new(0.0000, -0.1421, 0.0037), tamanho = Vector3.new(0.8803, 0.6842, 1.3894) },
	Tornozeleira = { parte = "RightLowerLeg", centro = Vector3.new(0.2737, 0.3361, -0.0165), tamanho = Vector3.new(1.4078, 1.1969, 1.0208) },
	Tornozeleira_E = { parte = "LeftLowerLeg", centro = Vector3.new(-0.2737, 0.3361, -0.0165), tamanho = Vector3.new(1.4078, 1.1969, 1.0208) },
	Cadarco = { parte = "RightLowerLeg", centro = Vector3.new(-0.0001, 0.2961, -0.0059), tamanho = Vector3.new(0.8482, 0.6475, 0.9917) },
	Cadarco_E = { parte = "LeftLowerLeg", centro = Vector3.new(0.0001, 0.2961, -0.0059), tamanho = Vector3.new(0.8482, 0.6475, 0.9917) },
	LeaoRosto = { parte = "Head", centro = Vector3.new(0.0004, 0.7535, -0.3295), tamanho = Vector3.new(1.4893, 1.2619, 1.7460) },
	LeaoBroche = { parte = "UpperTorso", centro = Vector3.new(0.0006, 0.7049, -0.6443), tamanho = Vector3.new(1.2289, 0.3801, 0.1646) },
	ElmoCrista = { parte = "Head", centro = Vector3.new(-0.0030, 0.4353, 0.1467), tamanho = Vector3.new(0.3468, 1.9831, 2.3020) },
	LeaoJuba = { parte = "Head", centro = Vector3.new(0.0505, 0.1423, 0.3213), tamanho = Vector3.new(2.2645, 3.3452, 1.8415) },
	LeaoOmbros = { parte = "UpperTorso", centro = Vector3.new(0.0113, 0.5939, 0.0828), tamanho = Vector3.new(2.5329, 1.1529, 1.9385) },
	LeaoCapa = { parte = "UpperTorso", centro = Vector3.new(0.0218, -1.5649, 0.2451), tamanho = Vector3.new(2.8493, 3.1949, 0.4417) },
}
