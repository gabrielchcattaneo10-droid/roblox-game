--!strict
-- ARQUIVO GERADO por tools/gerar_molde.py — não edite à mão.
-- Posições no sistema do ARQUIVO (frente = +Z, direita do personagem = -X), em studs.

export type Peca = { peca: string, musculos: { string }, parte: string, ancora: Vector3 }

local M = {}

M.PECAS = {
	{ peca = "Peca_Peitoral_D", musculos = { "PeitoralEsternal", "PeitoralClavicular" }, parte = "UpperTorso", ancora = Vector3.new(-0.3426, 1.2256, 0.1542) },
	{ peca = "Peca_Peitoral_E", musculos = { "PeitoralEsternal", "PeitoralClavicular" }, parte = "UpperTorso", ancora = Vector3.new(0.3716, 1.2128, 0.1505) },
	{ peca = "Peca_DeltoideAnterior_D", musculos = { "DeltoideAnterior" }, parte = "RightUpperArm", ancora = Vector3.new(-0.8990, 1.2553, 0.1359) },
	{ peca = "Peca_DeltoideAnterior_E", musculos = { "DeltoideAnterior" }, parte = "LeftUpperArm", ancora = Vector3.new(0.9050, 1.2328, 0.1143) },
	{ peca = "Peca_DeltoideLateral_D", musculos = { "DeltoideLateral" }, parte = "RightUpperArm", ancora = Vector3.new(-1.0107, 1.3866, 0.0090) },
	{ peca = "Peca_DeltoideLateral_E", musculos = { "DeltoideLateral" }, parte = "LeftUpperArm", ancora = Vector3.new(1.0041, 1.3807, 0.0044) },
	{ peca = "Peca_DeltoidePosterior_D", musculos = { "DeltoidePosterior" }, parte = "RightUpperArm", ancora = Vector3.new(-0.8540, 1.2718, -0.1399) },
	{ peca = "Peca_DeltoidePosterior_E", musculos = { "DeltoidePosterior" }, parte = "LeftUpperArm", ancora = Vector3.new(0.8744, 1.2559, -0.1144) },
	{ peca = "Peca_BicepsLongo_D", musculos = { "BicepsLongo" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1692, 0.7189, 0.1025) },
	{ peca = "Peca_BicepsLongo_E", musculos = { "BicepsLongo" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1500, 0.7131, 0.0929) },
	{ peca = "Peca_BicepsCurto_D", musculos = { "BicepsCurto" }, parte = "RightUpperArm", ancora = Vector3.new(-0.9601, 0.7124, 0.1526) },
	{ peca = "Peca_BicepsCurto_E", musculos = { "BicepsCurto" }, parte = "LeftUpperArm", ancora = Vector3.new(0.9615, 0.7043, 0.1493) },
	{ peca = "Peca_Triceps_D", musculos = { "TricepsLongo", "TricepsLateral", "TricepsMedial" }, parte = "RightUpperArm", ancora = Vector3.new(-1.0877, 0.6773, -0.1078) },
	{ peca = "Peca_Triceps_E", musculos = { "TricepsLongo", "TricepsLateral", "TricepsMedial" }, parte = "LeftUpperArm", ancora = Vector3.new(1.0888, 0.6694, -0.1103) },
	{ peca = "Peca_AntebracoFrente_D", musculos = { "Braquiorradial", "FlexoresAntebraco" }, parte = "RightLowerArm", ancora = Vector3.new(-1.1300, 0.1607, 0.0862) },
	{ peca = "Peca_AntebracoFrente_E", musculos = { "Braquiorradial", "FlexoresAntebraco" }, parte = "LeftLowerArm", ancora = Vector3.new(1.1317, 0.1579, 0.0833) },
	{ peca = "Peca_AntebracoTras_D", musculos = { "ExtensoresAntebraco" }, parte = "RightLowerArm", ancora = Vector3.new(-1.1333, 0.1243, -0.0785) },
	{ peca = "Peca_AntebracoTras_E", musculos = { "ExtensoresAntebraco" }, parte = "LeftLowerArm", ancora = Vector3.new(1.1360, 0.1204, -0.0817) },
	{ peca = "Peca_TrapezioSuperior_D", musculos = { "TrapezioSuperior" }, parte = "UpperTorso", ancora = Vector3.new(-0.3786, 1.5955, -0.0109) },
	{ peca = "Peca_TrapezioSuperior_E", musculos = { "TrapezioSuperior" }, parte = "UpperTorso", ancora = Vector3.new(0.3916, 1.5909, -0.0128) },
	{ peca = "Peca_Trapezio_C", musculos = { "Trapezio" }, parte = "UpperTorso", ancora = Vector3.new(-0.0053, 1.3495, -0.2179) },
	{ peca = "Peca_Dorsal_D", musculos = { "Dorsal" }, parte = "UpperTorso", ancora = Vector3.new(-0.5352, 0.8419, -0.2471) },
	{ peca = "Peca_Dorsal_E", musculos = { "Dorsal" }, parte = "UpperTorso", ancora = Vector3.new(0.5355, 0.8299, -0.2459) },
	{ peca = "Peca_Abdomen_C", musculos = { "Abdomen" }, parte = "UpperTorso", ancora = Vector3.new(0.0084, 0.5786, 0.2197) },
	{ peca = "Peca_Obliquos_D", musculos = { "Obliquos" }, parte = "UpperTorso", ancora = Vector3.new(-0.3912, 0.6157, -0.0235) },
	{ peca = "Peca_Obliquos_E", musculos = { "Obliquos" }, parte = "UpperTorso", ancora = Vector3.new(0.4049, 0.6250, -0.0295) },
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
	LeftLowerArm = Vector3.new(1.0966, 0.1458, 0.0121),
	LeftUpperArm = Vector3.new(0.9719, 1.0335, -0.0039),
	RightLowerArm = Vector3.new(-1.0976, 0.1549, 0.0115),
	RightUpperArm = Vector3.new(-0.9793, 1.0396, -0.0012),
	UpperTorso = Vector3.new(0.0036, 1.1341, -0.0096),
} :: { [string]: Vector3 }

-- Peças de referência (para medir a importação).
M.REFERENCIAS = {
	Ref_O = Vector3.new(0.0000, 0.0000, 0.0000),
	Ref_X = Vector3.new(4.0000, 0.0000, 0.0000),
	Ref_Y = Vector3.new(0.0000, 4.0000, 0.0000),
} :: { [string]: Vector3 }

return M
