--!strict
-- Regras dos músculos, usadas pelo servidor e pelo cliente.
-- Mude os números aqui para deixar o crescimento mais rápido ou mais lento.

local Musculos = {}

export type Grupo = {
	id: string, -- nome interno (sem acento)
	nome: string, -- nome que aparece na tela
	aparelho: string, -- aparelho que treina esse grupo
	cor: Color3, -- cor da barrinha na tela
}

Musculos.GRUPOS = {
	{ id = "Peito", nome = "Peito e ombros", aparelho = "Supino", cor = Color3.fromRGB(235, 87, 87) },
	{ id = "Bracos", nome = "Braços", aparelho = "Rosca com halteres", cor = Color3.fromRGB(242, 153, 74) },
	{ id = "Pernas", nome = "Pernas", aparelho = "Agachamento", cor = Color3.fromRGB(86, 204, 242) },
} :: { Grupo }

-- Quantas repetições para chegar a ~63% do potencial máximo.
-- O crescimento desacelera com o tempo, como na vida real.
Musculos.REPS_PARA_CRESCER = 250

-- Nível máximo mostrado na tela.
Musculos.NIVEL_MAXIMO = 100

-- Quanto do potencial máximo o músculo já atingiu (0 a 1).
function Musculos.fracao(xp: number): number
	return 1 - math.exp(-math.max(xp, 0) / Musculos.REPS_PARA_CRESCER)
end

function Musculos.nivel(xp: number): number
	return 1 + math.floor((Musculos.NIVEL_MAXIMO - 1) * Musculos.fracao(xp))
end

function Musculos.grupoExiste(id: string): boolean
	for _, grupo in Musculos.GRUPOS do
		if grupo.id == id then
			return true
		end
	end
	return false
end

return Musculos
