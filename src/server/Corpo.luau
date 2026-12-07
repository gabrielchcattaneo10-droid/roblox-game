--!strict
-- Faz os músculos crescerem no personagem (avatares R15).
-- Cada parte do corpo engrossa (largura X e profundidade Z) conforme o
-- grupo muscular que a treina. A altura não muda, então o personagem
-- continua com o mesmo tamanho de perna e anda normalmente.

local Corpo = {}

type Ganho = { grupo: string, x: number, z: number }

-- Quanto cada parte pode crescer no máximo (0.5 = 50% mais larga).
local GANHOS: { [string]: { Ganho } } = {
	UpperTorso = {
		{ grupo = "Peito", x = 0.30, z = 0.55 }, -- peitoral e ombros
		{ grupo = "Bracos", x = 0.04, z = 0.00 },
	},
	LowerTorso = {
		{ grupo = "Pernas", x = 0.10, z = 0.22 }, -- glúteos
		{ grupo = "Peito", x = 0.04, z = 0.04 },
	},
}
for _, lado in { "Left", "Right" } do
	GANHOS[lado .. "UpperArm"] = {
		{ grupo = "Bracos", x = 0.70, z = 0.70 }, -- bíceps e tríceps
		{ grupo = "Peito", x = 0.12, z = 0.12 }, -- supino também puxa tríceps
	}
	GANHOS[lado .. "LowerArm"] = {
		{ grupo = "Bracos", x = 0.40, z = 0.40 }, -- antebraço
	}
	GANHOS[lado .. "UpperLeg"] = {
		{ grupo = "Pernas", x = 0.65, z = 0.65 }, -- coxa
	}
	GANHOS[lado .. "LowerLeg"] = {
		{ grupo = "Pernas", x = 0.40, z = 0.40 }, -- panturrilha
	}
end

-- Inchaço depois do treino ("pump"): soma até isso à fração do músculo.
local PUMP_EXTRA = 0.12

type InfoParte = {
	tamanho: Vector3,
	anexos: { [Attachment]: Vector3 },
	ganhos: { Ganho },
}
type Originais = { [BasePart]: InfoParte }

local originais: { [Model]: Originais } = setmetatable({}, { __mode = "k" }) :: any

local function capturar(personagem: Model): Originais?
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	local resultado: Originais = {}
	for nome, ganhos in GANHOS do
		local parte = personagem:FindFirstChild(nome)
		if parte and parte:IsA("BasePart") then
			local anexos: { [Attachment]: Vector3 } = {}
			for _, filho in parte:GetChildren() do
				if filho:IsA("Attachment") then
					anexos[filho] = filho.Position
				end
			end
			resultado[parte] = { tamanho = parte.Size, anexos = anexos, ganhos = ganhos }
		end
	end
	originais[personagem] = resultado
	return resultado
end

-- Recalcula as soldas dos acessórios (chapéu, mochila...) depois de mudar o corpo.
local function ajustarAcessorios(personagem: Model)
	for _, acessorio in personagem:GetChildren() do
		if not acessorio:IsA("Accessory") then
			continue
		end
		local alca = acessorio:FindFirstChild("Handle")
		if not alca or not alca:IsA("BasePart") then
			continue
		end
		local solda = alca:FindFirstChild("AccessoryWeld")
		local anexoAlca = alca:FindFirstChildWhichIsA("Attachment")
		if not solda or not solda:IsA("Weld") or not anexoAlca then
			continue
		end
		local parteCorpo = if solda.Part0 == alca then solda.Part1 else solda.Part0
		if not parteCorpo then
			continue
		end
		local anexoCorpo = parteCorpo:FindFirstChild(anexoAlca.Name)
		if not anexoCorpo or not anexoCorpo:IsA("Attachment") then
			continue
		end
		if solda.Part0 == alca then
			solda.C0 = anexoAlca.CFrame
			solda.C1 = anexoCorpo.CFrame
		else
			solda.C0 = anexoCorpo.CFrame
			solda.C1 = anexoAlca.CFrame
		end
	end
end

-- Esquece as medidas guardadas (chamar quando o visual do avatar recarregar).
function Corpo.reiniciar(personagem: Model)
	originais[personagem] = nil
end

-- fracoes: quanto cada grupo já cresceu (0 a 1). pump: inchaço atual (0 a 1).
function Corpo.aplicar(personagem: Model, fracoes: { [string]: number }, pump: { [string]: number })
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local medidas = originais[personagem] or capturar(personagem)
	if not medidas then
		return -- avatar R6: não suportado
	end
	for parte, info in medidas do
		if parte.Parent ~= personagem then
			continue
		end
		local sx, sz = 1, 1
		for _, ganho in info.ganhos do
			local f = math.min((fracoes[ganho.grupo] or 0) + (pump[ganho.grupo] or 0) * PUMP_EXTRA, 1.1)
			sx += ganho.x * f
			sz += ganho.z * f
		end
		local escala = Vector3.new(sx, 1, sz)
		parte.Size = info.tamanho * escala
		for anexo, posicao in info.anexos do
			anexo.Position = posicao * escala
		end
	end
	humanoid:BuildRigFromAttachments()
	ajustarAcessorios(personagem)
end

return Corpo
