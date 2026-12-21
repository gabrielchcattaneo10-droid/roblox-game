--!strict
-- O ambiente do mapa na tela de cada jogador: vento, pássaros e água (o volume segue a câmera), as bandeiras balançando
-- e um bando de pombas voando em volta do templo. O que o motor anima sozinho está em src/server/Atmosfera.luau.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PERTO = 170 -- bandeira mais longe que isso fica parada

local pasta = Instance.new("Folder")
pasta.Name = "AmbienteVivo"
pasta.Parent = Workspace

---------------------------------------------------------------------------------------------------------------
-- SONS (sem posição no espaço: a distância da fonte é calculada aqui, para não mexer no ouvinte do jogo)
local saida = Instance.new("AudioDeviceOutput")
saida.Parent = pasta
local function som(nome: string, id: string, velocidade: number): AudioPlayer
	local a = Instance.new("AudioPlayer")
	a.Name, a.Asset, a.PlaybackSpeed, a.Looping, a.Volume = nome, id, velocidade, true, 0
	a.Parent = pasta
	local fio = Instance.new("Wire")
	fio.SourceInstance, fio.TargetInstance = a, saida
	fio.Parent = a
	a:Play()
	return a
end
local vento = som("Vento", "rbxasset://sounds/action_falling.ogg", 0.55)
local passaros = som("Passaros", "rbxassetid://9112832297", 1) -- Pro Sound Effects: pássaros de montanha
local agua = som("Agua", "rbxassetid://9120557306", 1) -- Pro Sound Effects: fonte
local FONTES = { Vector3.new(0, -12, 266), Vector3.new(-152, 3, 40), Vector3.new(-152, 3, -40) }

local function dentro(p: Vector3): boolean -- salão ou câmara
	return (math.abs(p.X) < 80 and p.Z > -115 and p.Z < 150 and p.Y < 60) or (Vector3.new(p.X - 150, 0, p.Z).Magnitude < 37 and p.Y < 46)
end

local function volumes(p: Vector3, dt: number)
	local perto = math.huge
	for _, f in FONTES do
		perto = math.min(perto, (f - p).Magnitude)
	end
	local abafado = if dentro(p) then 0.35 else 1
	local natureza = 1 - math.clamp((p.Z - 440) / 60, 0, 1) -- no Coliseu quem manda é a torcida
	local passo = 1 - math.exp(-dt * 3)
	for a, alvo in {
		[vento] = 0.09 * abafado * natureza,
		[passaros] = 0.22 * abafado * natureza,
		[agua] = 0.4 * math.clamp(1 - perto / 75, 0, 1) ^ 2 * abafado,
	} do
		a.Volume += (alvo - a.Volume) * passo
	end
end

---------------------------------------------------------------------------------------------------------------
-- BANDEIRAS (etiqueta "Bandeira": src/server/Decoracao.luau): balançam presas no varão
type Bandeira = { m: Model, base: CFrame, fase: number }
local bandeiras: { Bandeira } = {}
local function nova(m: Instance)
	if m:IsA("Model") then
		local base = m:GetPivot()
		table.insert(bandeiras, { m = m, base = base, fase = base.X * 0.11 + base.Z * 0.17 })
	end
end
for _, m in CollectionService:GetTagged("Bandeira") do
	nova(m)
end
CollectionService:GetInstanceAddedSignal("Bandeira"):Connect(nova)

---------------------------------------------------------------------------------------------------------------
-- POMBAS: corpo e duas asas cada; dão voltas largas por cima da esplanada e do templo
local POMBAS = 8
local rnd = Random.new()
local partes: { BasePart } = {}
local cfs: { CFrame } = {}
type Pomba = { raio: number, alto: number, vel: number, fase: number, bate: number }
local pombas: { Pomba } = {}
local function peca(nome: string, tamanho: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material = nome, tamanho, Color3.fromRGB(250, 248, 244), Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = pasta
	table.insert(partes, p)
	table.insert(cfs, CFrame.identity)
	return p
end
for i = 1, POMBAS do
	local corpo = peca("Corpo", Vector3.new(0.8, 0.8, 2.4))
	local forma = Instance.new("SpecialMesh")
	forma.MeshType = Enum.MeshType.Sphere
	forma.Parent = corpo
	peca("Asa", Vector3.new(2.2, 0.12, 1.1))
	peca("Asa", Vector3.new(2.2, 0.12, 1.1))
	-- em grupo: a mesma volta, cada uma um pouco atrás e para o lado
	pombas[i] = { raio = 95 + rnd:NextNumber(-14, 14), alto = 62 + rnd:NextNumber(-7, 7), vel = 0.13, fase = -i * 0.09 + rnd:NextNumber(-0.03, 0.03), bate = rnd:NextNumber(0, 6) }
end

local t, meio = 0, false
RunService.PreRender:Connect(function(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local olho = camera.CFrame.Position
	t += dt
	volumes(olho, dt)
	meio = not meio
	if meio then -- um quadro sim, outro não: ninguém nota
		for _, b in bandeiras do
			if (b.base.Position - olho).Magnitude < PERTO then
				local sopro = math.sin(t * 1.1 + b.fase) * 0.6 + math.sin(t * 2.3 + b.fase * 1.7) * 0.4
				b.m:PivotTo(b.base * CFrame.Angles(math.rad(3 + sopro * 5), 0, math.rad(sopro * 1.2)))
			end
		end
	end
	if olho.Z < 480 then
		for i, p in pombas do
			local a = t * p.vel + p.fase
			local function em(ang: number): Vector3
				return Vector3.new(math.cos(ang) * p.raio, p.alto + math.sin(ang * 3 + p.bate) * 4, 190 + math.sin(ang) * p.raio * 1.2)
			end
			local cf = CFrame.lookAt(em(a), em(a + 0.02)) * CFrame.Angles(0, 0, math.rad(-14))
			-- batem as asas um pouco e planam
			local planar = math.clamp(math.sin(t * 0.7 + p.bate) * 2, 0, 1)
			local asa = math.rad(8 + math.sin(t * 13 + p.bate) * 38 * (1 - planar))
			local k = (i - 1) * 3
			cfs[k + 1] = cf
			cfs[k + 2] = cf * CFrame.Angles(0, 0, asa) * CFrame.new(1.2, 0.1, 0)
			cfs[k + 3] = cf * CFrame.Angles(0, 0, -asa) * CFrame.new(-1.2, 0.1, 0)
		end
		Workspace:BulkMoveTo(partes, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
