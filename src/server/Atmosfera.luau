--!strict
-- O ar do Templo do Olimpo: nuvens no céu, o mar de nuvens no vale, a água das fontes correndo, a luz que desce do olho
-- da câmara e uns poucos brilhos no ar. Tudo com efeitos que o motor anima sozinho (Beam, ParticleEmitter, Clouds): não
-- há nenhum laço aqui. O que precisa de laço (sons, bandeiras, pássaros) fica na tela de cada um, em
-- src/client/ambiente.client.luau.

local Workspace = game:GetService("Workspace")

local Pecas = require(script.Parent:WaitForChild("Pecas"))
local enfeite = Pecas.enfeite
local CHAO, BAIXO = Pecas.CHAO, Pecas.BAIXO

local Atmosfera = {}

local FUMACA = "rbxasset://textures/particles/smoke_main.dds"
local BRILHO = "rbxasset://textures/particles/sparkles_main.dds"
local ESPUMA = Color3.fromRGB(226, 244, 250)
local OURO = Color3.fromRGB(255, 216, 130)

local function modelo(pai: Instance, nome: string): Model
	local m = Instance.new("Model")
	m.Name = nome
	m.Parent = pai
	return m
end

local function invisivel(pai: Instance, nome: string, tamanho: Vector3, cf: CFrame): Part
	return enfeite({ Name = nome, Size = tamanho, CFrame = cf, Transparency = 1, CastShadow = false }, pai)
end

local function numeros(...: number): NumberSequence -- pares tempo, valor
	local v, k = { ... }, {}
	for i = 1, #v, 2 do
		table.insert(k, NumberSequenceKeypoint.new(v[i], v[i + 1]))
	end
	return NumberSequence.new(k)
end

---------------------------------------------------------------------------------------------------------------
-- NUVENS: as do céu (a cutscene da Espada na Areia troca pelas dela: src/client/Cutscene.luau) e bancos macios lá
-- embaixo, entre as colinas e as montanhas, para o templo parecer acima das nuvens
local function nuvens(mapa: Instance)
	local ceu = Workspace.Terrain:FindFirstChild("NuvensOlimpo") :: Clouds? or Instance.new("Clouds")
	ceu.Name = "NuvensOlimpo"
	ceu.Cover, ceu.Density, ceu.Color = 0.61, 0.72, Color3.fromRGB(255, 253, 250)
	ceu.Parent = Workspace.Terrain

	local m = modelo(mapa, "MarDeNuvens")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local rng = Random.new(5)
	local n = 26
	for i = 1, n do
		local a = (i + rng:NextNumber(-0.3, 0.3)) / n * math.pi * 2
		local centro = Vector3.new(math.cos(a) * rng:NextNumber(560, 700), rng:NextNumber(-6, 26), 314 + math.sin(a) * rng:NextNumber(830, 960))
		if centro.X > 0 then -- a leste as colinas vão mais longe (o platô do Complexo Olímpico): as nuvens recuam junto
			centro += Vector3.new(170 * math.clamp(1.4 - math.abs(centro.Z - 395) / 400, 0, 1), 0, 0)
		end
		local t = rng:NextNumber(0.8, 1.3)
		local aoLongo = Vector3.new(-math.sin(a), 0, math.cos(a))
		for k = -2, 2 do
			local r = (1 - math.abs(k) * 0.22) * t
			local p = enfeite({
				Name = "Nuvem",
				Size = Vector3.new(rng:NextNumber(120, 160), rng:NextNumber(52, 74), rng:NextNumber(110, 150)) * r,
				CFrame = CFrame.new(centro + aoLongo * k * 62 * t + Vector3.new(0, r * 14, 0)),
				Color = Color3.fromRGB(250, 244, 238),
				CastShadow = false,
			}, m)
			local forma = Instance.new("SpecialMesh")
			forma.MeshType = Enum.MeshType.Sphere
			forma.Parent = p
		end
	end
end

---------------------------------------------------------------------------------------------------------------
-- ÁGUA: jatos em arco (a textura corre sozinha) e respingos onde caem
local function jato(base: BasePart, de: Vector3, ate: Vector3, sobe: number, largo: number, respinga: boolean)
	local fora = ((ate - de) * Vector3.new(1, 0, 1)).Unit
	local function ponto(pos: Vector3, eixo: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.Parent = base
		a.WorldCFrame = CFrame.fromMatrix(pos, eixo, eixo:Cross(Vector3.yAxis:Cross(fora)).Unit)
		return a
	end
	local a0, a1 = ponto(de, (fora + Vector3.new(0, sobe, 0)).Unit), ponto(ate, (fora * 0.25 - Vector3.yAxis).Unit)
	local dist = (ate - de).Magnitude
	for k = 1, 2 do -- um fio cheio e, por cima, a espuma correndo mais depressa
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.CurveSize0, b.CurveSize1 = dist * 0.45, dist * 0.45
		b.Width0, b.Width1 = largo * 0.7, largo * (if k == 1 then 1.1 else 1.5)
		b.FaceCamera = true
		b.Segments = 10
		b.Color = ColorSequence.new(if k == 1 then Color3.fromRGB(176, 222, 238) else ESPUMA)
		b.LightEmission, b.LightInfluence = 0.2, 0.7
		if k == 2 then
			b.Texture, b.TextureMode, b.TextureLength, b.TextureSpeed = FUMACA, Enum.TextureMode.Wrap, 2.5, 1.8
			b.Transparency = numeros(0, 0.25, 1, 0.1)
		else
			b.Transparency = numeros(0, 0.35, 1, 0.5)
		end
		b.Parent = base
	end
	if respinga then
		local e = Instance.new("ParticleEmitter")
		e.Texture = FUMACA
		e.Color = ColorSequence.new(ESPUMA)
		e.Size = numeros(0, 0.35, 1, 1.1)
		e.Transparency = numeros(0, 0.45, 1, 1)
		e.Lifetime = NumberRange.new(0.35, 0.7)
		e.Rate = 7
		e.Speed = NumberRange.new(1.5, 3)
		e.SpreadAngle = Vector2.new(40, 40)
		e.Acceleration = Vector3.new(0, -9, 0)
		e.EmissionDirection = Enum.NormalId.Left -- (o X do ponto aponta para baixo)
		e.Parent = a1
	end
end

local function agua(mapa: Instance)
	for _, fonte in mapa:QueryDescendants("Model") do
		if fonte.Name == "Fonte" then
			local espelho = fonte:FindFirstChild("Agua") :: BasePart
			local grande = fonte:FindFirstChild("Concha") ~= nil
			local meio = espelho.Position
			local n = 8
			for k = 0, n - 1 do
				local a = k / n * math.pi * 2
				local d = Vector3.new(-math.sin(a), 0, -math.cos(a))
				if grande then -- das conchas para a bacia
					jato(espelho, Vector3.new(meio.X, BAIXO + 3.1, meio.Z) + d * 6.4, meio + d * 10.4, 0.7, 0.7, true)
				else -- transborda da taça
					jato(espelho, Vector3.new(meio.X, CHAO + 5.3, meio.Z) + d * 3.35, meio + d * 4.3, 0.1, 0.5, k % 2 == 0)
				end
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------
-- BRILHOS: poucos pontos de luz, só em lugares especiais
local function poeira(pai: Instance, cf: CFrame, area: Vector3, taxa: number, tamanho: number)
	local e = Instance.new("ParticleEmitter")
	e.Texture = BRILHO
	e.Color = ColorSequence.new(OURO)
	e.LightEmission = 1
	e.Size = numeros(0, 0, 0.3, tamanho, 0.7, tamanho, 1, 0)
	e.Transparency = numeros(0, 1, 0.3, 0.2, 0.7, 0.35, 1, 1)
	e.Lifetime = NumberRange.new(5, 9)
	e.Rate = taxa
	e.Speed = NumberRange.new(0.2, 0.7)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = invisivel(pai, "Poeira", area, cf)
end

local function brilhos(mapa: Instance)
	local m = modelo(mapa, "Brilhos")
	poeira(m, CFrame.new(0, CHAO + 14, 0), Vector3.new(44, 20, 150), 7, 0.22) -- nave
	poeira(m, CFrame.new(150, CHAO + 11, 0), Vector3.new(52, 16, 52), 8, 0.26) -- câmara das relíquias
	poeira(m, CFrame.new(-152, CHAO + 9, 0), Vector3.new(34, 12, 34), 3, 0.2) -- em volta da oliveira
	-- a luz do olho da cúpula, caindo no meio da câmara
	local base = invisivel(m, "LuzDoOlho", Vector3.one, CFrame.new(150, CHAO + 24, 0))
	local function ponto(y: number): Attachment
		local a = Instance.new("Attachment")
		a.Parent = base
		a.WorldPosition = Vector3.new(150, CHAO + y, 0)
		return a
	end
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = ponto(43), ponto(0.2)
	b.Width0, b.Width1 = 13, 20
	b.FaceCamera = true
	b.Color = ColorSequence.new(Color3.fromRGB(255, 232, 170))
	b.LightEmission, b.LightInfluence = 1, 0
	b.Transparency = numeros(0, 0.8, 0.6, 0.9, 1, 1)
	b.Parent = base
end

function Atmosfera.construir(mapa: Model)
	-- vento leve vindo do oeste: a grama do Terrain balança e as partículas com WindAffectsDrift derivam
	-- (as plantas e as borboletas são do cliente: src/client/vida.client.luau)
	Workspace.GlobalWind = Vector3.new(6, 0, 2.5)
	nuvens(mapa)
	agua(mapa)
	brilhos(mapa)
end

return Atmosfera
