--!strict
-- Som, poeira, lascas e vibração de câmera dos exercícios (PedraAtlas.luau e Execucao.luau). Os sons saem do lugar
-- do aparelho, então quem está por perto também ouve. Sons da Creator Store (Pro Sound Effects).

local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local EfeitosTreino = {}

local SONS = {
	impacto = "rbxassetid://9118617342", -- pedra batendo no chão
	arrasta = "rbxassetid://9118655911",
	esforco = "rbxassetid://9125572953", -- respiração de esforço
	metal = "rbxassetid://9116670901", -- anilhas e placas
}

export type Efeitos = { base: Part, poeira: ParticleEmitter, sons: { [string]: AudioPlayer } }

-- "chao" = ponto do chão; "raio" = de onde a poeira sai em volta dele
function EfeitosTreino.criar(chao: Vector3, raio: number): Efeitos
	local base = Instance.new("Part")
	base.Name = "EfeitosTreino"
	base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch = true, false, false, false
	base.Transparency = 1
	base.Size = Vector3.new(raio * 2.4, 0.1, raio * 2.4)
	base.CFrame = CFrame.new(chao + Vector3.new(0, 0.1, 0))
	local poeira = Instance.new("ParticleEmitter")
	poeira.Texture = "rbxasset://textures/particles/smoke_main.dds"
	poeira.Color = ColorSequence.new(Color3.fromRGB(222, 194, 156))
	poeira.LightInfluence = 1
	poeira.Shape = Enum.ParticleEmitterShape.Disc
	poeira.SpreadAngle = Vector2.new(85, 85) -- rasteira, para todos os lados
	poeira.Rotation = NumberRange.new(0, 360)
	poeira.RotSpeed = NumberRange.new(-40, 40)
	poeira.Drag = 4
	poeira.Acceleration = Vector3.new(0, 0.6, 0)
	poeira.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	poeira.Rate = 0
	poeira.Parent = base
	local emissor = Instance.new("AudioEmitter")
	emissor.Parent = base
	local sons = {}
	for nome, id in SONS do
		local p = Instance.new("AudioPlayer")
		p.Name = nome
		p.Asset = id
		p.Parent = base
		local fio = Instance.new("Wire")
		fio.SourceInstance, fio.TargetInstance = p, emissor
		fio.Parent = p
		sons[nome] = p
	end
	base.Parent = Workspace
	return { base = base, poeira = poeira, sons = sons }
end

function EfeitosTreino.tocar(e: Efeitos, nome: string, volume: number, velocidade: number, de: number?)
	local p = e.sons[nome]
	p:Stop()
	p.TimePosition = de or 0
	p.Volume = volume
	p.PlaybackSpeed = velocidade
	p:Play()
end

-- forca: 0 a 1 e pouco
function EfeitosTreino.soltarPoeira(e: Efeitos, quantas: number, forca: number)
	e.poeira.Speed = NumberRange.new(2 * forca, 5 * forca)
	e.poeira.Lifetime = NumberRange.new(0.5, 0.7 + 0.6 * forca)
	e.poeira.Size = NumberSequence.new(0.4 + 0.3 * forca, 1.2 + 1.6 * forca)
	e.poeira:Emit(quantas)
end

-- lascas de pedra que pulam no impacto forte
function EfeitosTreino.lascas(chao: Vector3, raio: number, cor: Color3, quantas: number)
	for _ = 1, quantas do
		local a = math.random() * math.pi * 2
		local fora = Vector3.new(math.cos(a), 0, math.sin(a))
		local p = Instance.new("Part")
		p.Name = "Lasca"
		p.Size = Vector3.new(0.08, 0.06, 0.1) * (0.7 + math.random())
		p.Color, p.Material = cor, Enum.Material.Rock
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CFrame = CFrame.new(chao + fora * raio * 0.6 + Vector3.new(0, 0.15, 0)) * CFrame.Angles(a, a, 0)
		p.Parent = Workspace
		p.AssemblyLinearVelocity = fora * (3 + 5 * math.random()) + Vector3.new(0, 14 + 12 * math.random(), 0)
		Debris:AddItem(p, 0.28) -- some antes de atravessar o chão
	end
end

-- vibração curta da câmera (0,35 s)
function EfeitosTreino.tremerCamera(personagem: Model, forca: number)
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	task.spawn(function()
		local inicio = os.clock()
		while os.clock() - inicio < 0.35 do
			local k = forca * (1 - (os.clock() - inicio) / 0.35)
			local r = os.clock() * 28
			humanoid.CameraOffset = Vector3.new(math.noise(r, 1) * k, math.noise(r, 2) * 2 * k, 0)
			task.wait()
		end
		humanoid.CameraOffset = Vector3.zero
	end)
end

-- os efeitos somem depois que a poeira e o som terminam
function EfeitosTreino.soltar(e: Efeitos)
	Debris:AddItem(e.base, 2)
end

return EfeitosTreino
