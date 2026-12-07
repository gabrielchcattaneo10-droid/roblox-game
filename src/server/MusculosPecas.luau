--!strict
-- ARQUIVO GERADO por tools/gerar_pecas.py — não edite à mão.
-- Posições no sistema do ARQUIVO (frente = +Z, direita do personagem = -X), em studs.

export type Peca = { peca: string, musculos: { string }, parte: string, ancora: Vector3 }

local M = {}

M.PECAS = {
	{ peca = "Peca_Peitoral_D", musculos = { "PeitoralEsternal", "PeitoralClavicular" }, parte = "UpperTorso", ancora = Vector3.new(-0.4454, 1.2200, 0.2587) },
	{ peca = "Peca_Peitoral_E", musculos = { "PeitoralEsternal", "PeitoralClavicular" }, parte = "UpperTorso", ancora = Vector3.new(0.4454, 1.2200, 0.2587) },
	{ peca = "Peca_DeltoideAnterior_D", musculos = { "DeltoideAnterior" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1052, 1.3840, 0.1136) },
	{ peca = "Peca_DeltoideAnterior_E", musculos = { "DeltoideAnterior" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1052, 1.3840, 0.1136) },
	{ peca = "Peca_DeltoideLateral_D", musculos = { "DeltoideLateral" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1572, 1.3733, 0.0000) },
	{ peca = "Peca_DeltoideLateral_E", musculos = { "DeltoideLateral" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1572, 1.3733, 0.0000) },
	{ peca = "Peca_DeltoidePosterior_D", musculos = { "DeltoidePosterior" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1052, 1.3840, -0.1136) },
	{ peca = "Peca_DeltoidePosterior_E", musculos = { "DeltoidePosterior" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1052, 1.3840, -0.1136) },
	{ peca = "Peca_BicepsLongo_D", musculos = { "BicepsLongo" }, parte = "RightUpperArm", ancora = Vector3.new(-1.1760, 0.9200, 0.1063) },
	{ peca = "Peca_BicepsLongo_E", musculos = { "BicepsLongo" }, parte = "LeftUpperArm", ancora = Vector3.new(1.1760, 0.9200, 0.1063) },
	{ peca = "Peca_BicepsCurto_D", musculos = { "BicepsCurto" }, parte = "RightUpperArm", ancora = Vector3.new(-1.0385, 0.9000, 0.1134) },
	{ peca = "Peca_BicepsCurto_E", musculos = { "BicepsCurto" }, parte = "LeftUpperArm", ancora = Vector3.new(1.0385, 0.9000, 0.1134) },
} :: { Peca }

-- Onde fica o osso de cada parte do corpo (mesmo arquivo do corpo.glb).
M.OSSOS = {
	LeftUpperArm = Vector3.new(1.0000, 1.5500, 0.0000),
	RightUpperArm = Vector3.new(-1.0000, 1.5500, 0.0000),
	UpperTorso = Vector3.new(0.0000, 0.2000, 0.0000),
} :: { [string]: Vector3 }

-- Centro da caixa de cada parte do corpo (o Roblox costuma pôr a origem da parte aí).
M.CENTROS = {
	LeftUpperArm = Vector3.new(1.0237, 1.0900, 0.0000),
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
