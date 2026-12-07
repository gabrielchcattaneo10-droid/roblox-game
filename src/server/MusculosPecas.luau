--!strict
-- ARQUIVO GERADO por tools/gerar_pecas.py — não edite à mão.
-- Posições no sistema do ARQUIVO (frente = +Z, direita do personagem = -X), em studs.

export type Peca = { peca: string, musculos: { string }, parte: string, ancora: Vector3 }

local M = {}

M.PECAS = {
	{ peca = "Peca_Peitoral_D", musculos = { "PeitoralEsternal", "PeitoralClavicular" }, parte = "UpperTorso", ancora = Vector3.new(-0.4552, 1.2200, 0.2256) },
	{ peca = "Peca_Peitoral_E", musculos = { "PeitoralEsternal", "PeitoralClavicular" }, parte = "UpperTorso", ancora = Vector3.new(0.4552, 1.2200, 0.2256) },
	{ peca = "Peca_DeltoideAnterior_D", musculos = { "DeltoideAnterior" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1029, 1.3793, 0.0595) },
	{ peca = "Peca_DeltoideAnterior_E", musculos = { "DeltoideAnterior" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1029, 1.3793, 0.0595) },
	{ peca = "Peca_DeltoideLateral_D", musculos = { "DeltoideLateral" }, parte = "RightUpperArm", ancora = Vector3.new(-1.0979, 1.3644, 0.0000) },
	{ peca = "Peca_DeltoideLateral_E", musculos = { "DeltoideLateral" }, parte = "LeftUpperArm", ancora = Vector3.new(1.0979, 1.3644, 0.0000) },
	{ peca = "Peca_DeltoidePosterior_D", musculos = { "DeltoidePosterior" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1029, 1.3793, -0.0595) },
	{ peca = "Peca_DeltoidePosterior_E", musculos = { "DeltoidePosterior" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1029, 1.3793, -0.0595) },
	{ peca = "Peca_BicepsLongo_D", musculos = { "BicepsLongo" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1242, 0.9200, 0.0630) },
	{ peca = "Peca_BicepsLongo_E", musculos = { "BicepsLongo" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1242, 0.9200, 0.0630) },
	{ peca = "Peca_BicepsCurto_D", musculos = { "BicepsCurto" }, parte = "RightUpperArm", ancora = Vector3.new(-1.0723, 0.9000, 0.0667) },
	{ peca = "Peca_BicepsCurto_E", musculos = { "BicepsCurto" }, parte = "LeftUpperArm", ancora = Vector3.new(1.0723, 0.9000, 0.0667) },
	{ peca = "Peca_Triceps_D", musculos = { "TricepsLongo", "TricepsLateral", "TricepsMedial" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1088, 0.9800, -0.0741) },
	{ peca = "Peca_Triceps_E", musculos = { "TricepsLongo", "TricepsLateral", "TricepsMedial" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1088, 0.9800, -0.0741) },
	{ peca = "Peca_AntebracoFrente_D", musculos = { "Braquiorradial", "FlexoresAntebraco" }, parte = "RightLowerArm", ancora = Vector3.new(-1.2529, 0.1600, 0.0249) },
	{ peca = "Peca_AntebracoFrente_E", musculos = { "Braquiorradial", "FlexoresAntebraco" }, parte = "LeftLowerArm", ancora = Vector3.new(1.2529, 0.1600, 0.0249) },
	{ peca = "Peca_AntebracoTras_D", musculos = { "ExtensoresAntebraco" }, parte = "RightLowerArm", ancora = Vector3.new(-1.2499, 0.1600, -0.0339) },
	{ peca = "Peca_AntebracoTras_E", musculos = { "ExtensoresAntebraco" }, parte = "LeftLowerArm", ancora = Vector3.new(1.2499, 0.1600, -0.0339) },
	{ peca = "Peca_TrapezioSuperior_D", musculos = { "TrapezioSuperior" }, parte = "UpperTorso", ancora = Vector3.new(-0.3233, 1.4840, -0.2753) },
	{ peca = "Peca_TrapezioSuperior_E", musculos = { "TrapezioSuperior" }, parte = "UpperTorso", ancora = Vector3.new(0.3233, 1.4840, -0.2753) },
	{ peca = "Peca_Trapezio_C", musculos = { "Trapezio" }, parte = "UpperTorso", ancora = Vector3.new(0.0000, 1.2806, -0.2543) },
	{ peca = "Peca_Dorsal_D", musculos = { "Dorsal" }, parte = "UpperTorso", ancora = Vector3.new(-0.4797, 0.9800, -0.1476) },
	{ peca = "Peca_Dorsal_E", musculos = { "Dorsal" }, parte = "UpperTorso", ancora = Vector3.new(0.4797, 0.9800, -0.1476) },
	{ peca = "Peca_AbdomenCima_D", musculos = { "Abdomen" }, parte = "UpperTorso", ancora = Vector3.new(-0.1888, 0.9800, 0.3553) },
	{ peca = "Peca_AbdomenCima_E", musculos = { "Abdomen" }, parte = "UpperTorso", ancora = Vector3.new(0.1888, 0.9800, 0.3553) },
	{ peca = "Peca_AbdomenMeio_D", musculos = { "Abdomen" }, parte = "UpperTorso", ancora = Vector3.new(-0.1728, 0.7600, 0.3117) },
	{ peca = "Peca_AbdomenMeio_E", musculos = { "Abdomen" }, parte = "UpperTorso", ancora = Vector3.new(0.1728, 0.7600, 0.3117) },
	{ peca = "Peca_AbdomenMeio2_D", musculos = { "Abdomen" }, parte = "UpperTorso", ancora = Vector3.new(-0.1632, 0.5400, 0.2877) },
	{ peca = "Peca_AbdomenMeio2_E", musculos = { "Abdomen" }, parte = "UpperTorso", ancora = Vector3.new(0.1632, 0.5400, 0.2877) },
	{ peca = "Peca_AbdomenBaixo_D", musculos = { "Abdomen" }, parte = "UpperTorso", ancora = Vector3.new(-0.1601, 0.3200, 0.2833) },
	{ peca = "Peca_AbdomenBaixo_E", musculos = { "Abdomen" }, parte = "UpperTorso", ancora = Vector3.new(0.1601, 0.3200, 0.2833) },
	{ peca = "Peca_Obliquos_D", musculos = { "Obliquos" }, parte = "UpperTorso", ancora = Vector3.new(-0.5532, 0.6000, 0.1158) },
	{ peca = "Peca_Obliquos_E", musculos = { "Obliquos" }, parte = "UpperTorso", ancora = Vector3.new(0.5532, 0.6000, 0.1158) },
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
