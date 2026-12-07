--!strict
-- ARQUIVO GERADO por tools/gerar_molde.py — não edite à mão.
-- Posições no sistema do ARQUIVO (frente = +Z, direita do personagem = -X), em studs.

export type Peca = { peca: string, musculos: { string }, parte: string, ancora: Vector3 }

local M = {}

M.PECAS = {
	{ peca = "Peca_Peitoral_D", musculos = { "PeitoralEsternal", "PeitoralClavicular" }, parte = "UpperTorso", ancora = Vector3.new(-0.3205, 1.2104, 0.2500) },
	{ peca = "Peca_Peitoral_E", musculos = { "PeitoralEsternal", "PeitoralClavicular" }, parte = "UpperTorso", ancora = Vector3.new(0.3464, 1.2114, 0.2493) },
	{ peca = "Peca_DeltoideAnterior_D", musculos = { "DeltoideAnterior" }, parte = "RightUpperArm", ancora = Vector3.new(-0.9066, 1.3584, 0.2372) },
	{ peca = "Peca_DeltoideAnterior_E", musculos = { "DeltoideAnterior" }, parte = "LeftUpperArm", ancora = Vector3.new(0.9190, 1.3443, 0.2383) },
	{ peca = "Peca_DeltoideLateral_D", musculos = { "DeltoideLateral" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1213, 1.3449, 0.0119) },
	{ peca = "Peca_DeltoideLateral_E", musculos = { "DeltoideLateral" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1239, 1.3430, 0.0124) },
	{ peca = "Peca_DeltoidePosterior_D", musculos = { "DeltoidePosterior" }, parte = "RightUpperArm", ancora = Vector3.new(-0.8565, 1.3548, -0.2223) },
	{ peca = "Peca_DeltoidePosterior_E", musculos = { "DeltoidePosterior" }, parte = "LeftUpperArm", ancora = Vector3.new(0.8799, 1.3532, -0.2199) },
	{ peca = "Peca_BicepsLongo_D", musculos = { "BicepsLongo" }, parte = "RightUpperArm", ancora = Vector3.new(-1.2228, 0.6862, 0.1489) },
	{ peca = "Peca_BicepsLongo_E", musculos = { "BicepsLongo" }, parte = "LeftUpperArm", ancora = Vector3.new(1.2192, 0.6938, 0.1526) },
	{ peca = "Peca_BicepsCurto_D", musculos = { "BicepsCurto" }, parte = "RightUpperArm", ancora = Vector3.new(-0.9530, 0.7068, 0.2292) },
	{ peca = "Peca_BicepsCurto_E", musculos = { "BicepsCurto" }, parte = "LeftUpperArm", ancora = Vector3.new(0.9568, 0.6802, 0.2225) },
	{ peca = "Peca_Triceps_D", musculos = { "TricepsLongo", "TricepsLateral", "TricepsMedial" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1315, 0.6706, -0.1542) },
	{ peca = "Peca_Triceps_E", musculos = { "TricepsLongo", "TricepsLateral", "TricepsMedial" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1309, 0.6685, -0.1565) },
	{ peca = "Peca_AntebracoFrente_D", musculos = { "Braquiorradial", "FlexoresAntebraco" }, parte = "RightLowerArm", ancora = Vector3.new(-1.1534, 0.1545, 0.1199) },
	{ peca = "Peca_AntebracoFrente_E", musculos = { "Braquiorradial", "FlexoresAntebraco" }, parte = "LeftLowerArm", ancora = Vector3.new(1.1590, 0.1518, 0.1179) },
	{ peca = "Peca_AntebracoTras_D", musculos = { "ExtensoresAntebraco" }, parte = "RightLowerArm", ancora = Vector3.new(-1.1486, 0.1332, -0.1145) },
	{ peca = "Peca_AntebracoTras_E", musculos = { "ExtensoresAntebraco" }, parte = "LeftLowerArm", ancora = Vector3.new(1.1529, 0.1282, -0.1150) },
	{ peca = "Peca_TrapezioSuperior_D", musculos = { "TrapezioSuperior" }, parte = "UpperTorso", ancora = Vector3.new(-0.4509, 1.7039, -0.0289) },
	{ peca = "Peca_TrapezioSuperior_E", musculos = { "TrapezioSuperior" }, parte = "UpperTorso", ancora = Vector3.new(0.4654, 1.7044, -0.0282) },
	{ peca = "Peca_Trapezio_C", musculos = { "Trapezio" }, parte = "UpperTorso", ancora = Vector3.new(-0.0015, 1.3645, -0.2867) },
	{ peca = "Peca_Dorsal_D", musculos = { "Dorsal" }, parte = "UpperTorso", ancora = Vector3.new(-0.5367, 0.8174, -0.2922) },
	{ peca = "Peca_Dorsal_E", musculos = { "Dorsal" }, parte = "UpperTorso", ancora = Vector3.new(0.5309, 0.8074, -0.2915) },
	{ peca = "Peca_Abdomen_C", musculos = { "Abdomen" }, parte = "UpperTorso", ancora = Vector3.new(0.0060, 0.5897, 0.2762) },
	{ peca = "Peca_Obliquos_D", musculos = { "Obliquos" }, parte = "UpperTorso", ancora = Vector3.new(-0.4350, 0.6060, 0.0181) },
	{ peca = "Peca_Obliquos_E", musculos = { "Obliquos" }, parte = "UpperTorso", ancora = Vector3.new(0.4373, 0.6081, 0.0186) },
} :: { Peca }

-- Junta (osso) de cada parte do corpo (mesmo arquivo do corpo.glb).
M.OSSOS = {
	LeftLowerArm = Vector3.new(1.1305, 0.3980, 0.0000),
	LeftUpperArm = Vector3.new(1.0200, 1.3330, 0.0000),
	RightLowerArm = Vector3.new(-1.1305, 0.3980, 0.0000),
	RightUpperArm = Vector3.new(-1.0200, 1.3330, 0.0000),
	UpperTorso = Vector3.new(0.0000, 0.2705, 0.0000),
} :: { [string]: Vector3 }

-- Centro da caixa de cada parte do corpo (o Roblox costuma pôr a origem da parte aí).
M.CENTROS = {
	LeftLowerArm = Vector3.new(1.1189, 0.1532, 0.0241),
	LeftUpperArm = Vector3.new(1.0159, 1.0999, 0.0215),
	RightLowerArm = Vector3.new(-1.1198, 0.1560, 0.0190),
	RightUpperArm = Vector3.new(-1.0134, 1.1021, 0.0220),
	UpperTorso = Vector3.new(-0.0002, 1.1341, -0.0056),
} :: { [string]: Vector3 }

-- Peças de referência (para medir a importação).
M.REFERENCIAS = {
	Ref_O = Vector3.new(0.0000, 0.0000, 0.0000),
	Ref_X = Vector3.new(4.0000, 0.0000, 0.0000),
	Ref_Y = Vector3.new(0.0000, 4.0000, 0.0000),
} :: { [string]: Vector3 }

return M
