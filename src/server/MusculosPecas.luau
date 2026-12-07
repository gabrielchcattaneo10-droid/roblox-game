--!strict
-- ARQUIVO GERADO por tools/gerar_pecas.py — não edite à mão.
-- Posições no sistema do ARQUIVO (frente = +Z, direita do personagem = -X), em studs.

export type Peca = { peca: string, musculos: { string }, parte: string, ancora: Vector3 }

local M = {}

M.PECAS = {
	{ peca = "Peca_Peitoral_D", musculos = { "PeitoralEsternal", "PeitoralClavicular" }, parte = "UpperTorso", ancora = Vector3.new(-0.4659, 1.2200, 0.3149) },
	{ peca = "Peca_Peitoral_E", musculos = { "PeitoralEsternal", "PeitoralClavicular" }, parte = "UpperTorso", ancora = Vector3.new(0.4659, 1.2200, 0.3149) },
	{ peca = "Peca_DeltoideAnterior_D", musculos = { "DeltoideAnterior" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1292, 1.3868, 0.1347) },
	{ peca = "Peca_DeltoideAnterior_E", musculos = { "DeltoideAnterior" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1292, 1.3868, 0.1347) },
	{ peca = "Peca_DeltoideLateral_D", musculos = { "DeltoideLateral" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1869, 1.3777, 0.0000) },
	{ peca = "Peca_DeltoideLateral_E", musculos = { "DeltoideLateral" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1869, 1.3777, 0.0000) },
	{ peca = "Peca_DeltoidePosterior_D", musculos = { "DeltoidePosterior" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1292, 1.3868, -0.1347) },
	{ peca = "Peca_DeltoidePosterior_E", musculos = { "DeltoidePosterior" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1292, 1.3868, -0.1347) },
	{ peca = "Peca_BicepsLongo_D", musculos = { "BicepsLongo" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1346, 0.9200, 0.1322) },
	{ peca = "Peca_BicepsLongo_E", musculos = { "BicepsLongo" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1346, 0.9200, 0.1322) },
	{ peca = "Peca_BicepsCurto_D", musculos = { "BicepsCurto" }, parte = "RightUpperArm", ancora = Vector3.new(-1.0671, 0.9000, 0.1315) },
	{ peca = "Peca_BicepsCurto_E", musculos = { "BicepsCurto" }, parte = "LeftUpperArm", ancora = Vector3.new(1.0671, 0.9000, 0.1315) },
	{ peca = "Peca_Triceps_D", musculos = { "TricepsLongo", "TricepsLateral", "TricepsMedial" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1184, 0.9800, -0.1384) },
	{ peca = "Peca_Triceps_E", musculos = { "TricepsLongo", "TricepsLateral", "TricepsMedial" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1184, 0.9800, -0.1384) },
	{ peca = "Peca_AntebracoFrente_D", musculos = { "Braquiorradial", "FlexoresAntebraco" }, parte = "RightLowerArm", ancora = Vector3.new(-1.2797, 0.1600, 0.0785) },
	{ peca = "Peca_AntebracoFrente_E", musculos = { "Braquiorradial", "FlexoresAntebraco" }, parte = "LeftLowerArm", ancora = Vector3.new(1.2797, 0.1600, 0.0785) },
	{ peca = "Peca_AntebracoTras_D", musculos = { "ExtensoresAntebraco" }, parte = "RightLowerArm", ancora = Vector3.new(-1.2704, 0.1600, -0.0849) },
	{ peca = "Peca_AntebracoTras_E", musculos = { "ExtensoresAntebraco" }, parte = "LeftLowerArm", ancora = Vector3.new(1.2704, 0.1600, -0.0849) },
	{ peca = "Peca_TrapezioSuperior_D", musculos = { "TrapezioSuperior" }, parte = "UpperTorso", ancora = Vector3.new(-0.3384, 1.5293, -0.3116) },
	{ peca = "Peca_TrapezioSuperior_E", musculos = { "TrapezioSuperior" }, parte = "UpperTorso", ancora = Vector3.new(0.3384, 1.5293, -0.3116) },
	{ peca = "Peca_Trapezio_C", musculos = { "Trapezio" }, parte = "UpperTorso", ancora = Vector3.new(0.0000, 1.2871, -0.3190) },
	{ peca = "Peca_Dorsal_D", musculos = { "Dorsal" }, parte = "UpperTorso", ancora = Vector3.new(-0.5204, 0.9800, -0.2106) },
	{ peca = "Peca_Dorsal_E", musculos = { "Dorsal" }, parte = "UpperTorso", ancora = Vector3.new(0.5204, 0.9800, -0.2106) },
} :: { Peca }

-- Onde fica o osso de cada parte do corpo (mesmo arquivo do corpo.glb).
M.OSSOS = {
	LeftLowerArm = Vector3.new(1.1700, 0.4500, 0.0000),
	LeftUpperArm = Vector3.new(1.0000, 1.5500, 0.0000),
	RightLowerArm = Vector3.new(-1.1700, 0.4500, 0.0000),
	RightUpperArm = Vector3.new(-1.0000, 1.5500, 0.0000),
	UpperTorso = Vector3.new(0.0000, 0.2000, 0.0000),
} :: { [string]: Vector3 }

-- Centro da caixa de cada parte do corpo (o Roblox costuma pôr a origem da parte aí).
M.CENTROS = {
	LeftLowerArm = Vector3.new(1.1817, -0.0150, 0.0000),
	LeftUpperArm = Vector3.new(1.0237, 1.0900, 0.0000),
	RightLowerArm = Vector3.new(-1.1817, -0.0150, 0.0000),
	RightUpperArm = Vector3.new(-1.0237, 1.0900, 0.0000),
	UpperTorso = Vector3.new(0.0000, 1.0600, 0.0394),
} :: { [string]: Vector3 }

-- Peças de referência (para medir a importação).
M.REFERENCIAS = {
	Ref_O = Vector3.new(0.0000, 0.0000, 0.0000),
	Ref_X = Vector3.new(4.0000, 0.0000, 0.0000),
	Ref_Y = Vector3.new(0.0000, 4.0000, 0.0000),
} :: { [string]: Vector3 }

return M
