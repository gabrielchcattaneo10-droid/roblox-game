--!strict
-- ARQUIVO GERADO por tools/gerar_pecas.py — não edite à mão.
-- Posições no sistema do ARQUIVO (frente = +Z, direita do personagem = -X), em studs.

export type Peca = { peca: string, musculo: string, parte: string, ancora: Vector3 }

local M = {}

M.PECAS = {
	{ peca = "Peca_PeitoralClavicular_D", musculo = "PeitoralClavicular", parte = "UpperTorso", ancora = Vector3.new(-0.4691, 1.4296, 0.3093) },
	{ peca = "Peca_PeitoralClavicular_E", musculo = "PeitoralClavicular", parte = "UpperTorso", ancora = Vector3.new(0.4691, 1.4296, 0.3093) },
	{ peca = "Peca_PeitoralEsternal_D", musculo = "PeitoralEsternal", parte = "UpperTorso", ancora = Vector3.new(-0.4350, 1.1689, 0.2913) },
	{ peca = "Peca_PeitoralEsternal_E", musculo = "PeitoralEsternal", parte = "UpperTorso", ancora = Vector3.new(0.4350, 1.1689, 0.2913) },
	{ peca = "Peca_BicepsLongo_D", musculo = "BicepsLongo", parte = "RightUpperArm", ancora = Vector3.new(-1.1752, 0.9500, 0.1181) },
	{ peca = "Peca_BicepsLongo_E", musculo = "BicepsLongo", parte = "LeftUpperArm", ancora = Vector3.new(1.1752, 0.9500, 0.1181) },
	{ peca = "Peca_BicepsCurto_D", musculo = "BicepsCurto", parte = "RightUpperArm", ancora = Vector3.new(-1.0142, 0.9200, 0.1148) },
	{ peca = "Peca_BicepsCurto_E", musculo = "BicepsCurto", parte = "LeftUpperArm", ancora = Vector3.new(1.0142, 0.9200, 0.1148) },
	{ peca = "Peca_DeltoideAnterior_D", musculo = "DeltoideAnterior", parte = "RightUpperArm", ancora = Vector3.new(-1.0689, 1.4874, 0.1749) },
	{ peca = "Peca_DeltoideAnterior_E", musculo = "DeltoideAnterior", parte = "LeftUpperArm", ancora = Vector3.new(1.0689, 1.4874, 0.1749) },
	{ peca = "Peca_DeltoideLateral_D", musculo = "DeltoideLateral", parte = "RightUpperArm", ancora = Vector3.new(-1.1948, 1.4270, 0.0000) },
	{ peca = "Peca_DeltoideLateral_E", musculo = "DeltoideLateral", parte = "LeftUpperArm", ancora = Vector3.new(1.1948, 1.4270, 0.0000) },
	{ peca = "Peca_DeltoidePosterior_D", musculo = "DeltoidePosterior", parte = "RightUpperArm", ancora = Vector3.new(-1.0689, 1.4874, -0.1749) },
	{ peca = "Peca_DeltoidePosterior_E", musculo = "DeltoidePosterior", parte = "LeftUpperArm", ancora = Vector3.new(1.0689, 1.4874, -0.1749) },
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
