--!strict
-- Folhas caindo da oliveira do jardim. Só na tela de cada jogador (não pesa no servidor nem na rede):
-- poucas folhas que se reaproveitam (caem balançando, ficam um pouco na grama e voltam para a copa), e nada
-- se mexe quando a câmera está longe. A área vem do servidor (src/server/Ambiente.luau): a peça "AreaFolhas"
-- com os atributos Raio e Chao.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local QUANTAS = 28
local LONGE = 170 -- câmera mais longe que isso: as folhas param
local CORES = {
	Color3.fromRGB(96, 112, 60),
	Color3.fromRGB(112, 130, 68),
	Color3.fromRGB(150, 140, 72),
	Color3.fromRGB(165, 120, 62),
}

local area = Workspace:WaitForChild("Academia"):WaitForChild("Ambiente"):WaitForChild("Jardim"):WaitForChild("AreaFolhas") :: BasePart
local raio = area:GetAttribute("Raio") :: number
local chao = area:GetAttribute("Chao") :: number
local rnd = Random.new()

local pasta = Instance.new("Folder")
pasta.Name = "FolhasCaindo"
pasta.Parent = Workspace

type Folha = { pos: Vector3, vel: number, fase: number, giro: Vector3, parada: number }
local folhas: { Folha } = {}
local partes: { BasePart } = {}
local cfs: { CFrame } = {}

local function recomecar(f: Folha)
	local a, r = rnd:NextNumber(0, math.pi * 2), raio * math.sqrt(rnd:NextNumber())
	f.pos = area.Position + Vector3.new(math.cos(a) * r, rnd:NextNumber(-2, 2.5), math.sin(a) * r)
	f.vel = rnd:NextNumber(1.4, 2.6)
	f.fase = rnd:NextNumber(0, 10)
	f.parada = 0
end

for i = 1, QUANTAS do
	local p = Instance.new("Part")
	p.Name = "Folha"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = Vector3.new(0.45, 0.05, 0.28)
	p.Color = CORES[(i - 1) % #CORES + 1]
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = pasta
	local f: Folha = { pos = Vector3.zero, vel = 0, fase = 0, giro = Vector3.new(rnd:NextNumber(-2, 2), rnd:NextNumber(-3, 3), rnd:NextNumber(-2, 2)), parada = 0 }
	recomecar(f)
	-- começam espalhadas na altura (senão caem todas juntas na primeira vez)
	f.pos -= Vector3.new(0, rnd:NextNumber(0, area.Position.Y - chao), 0)
	folhas[i] = f
	partes[i] = p
	cfs[i] = CFrame.new(f.pos)
end

local t = 0
RunService.PreRender:Connect(function(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - area.Position).Magnitude > LONGE then
		return
	end
	t += dt
	for i, f in folhas do
		if f.parada > 0 then
			f.parada -= dt
			if f.parada <= 0 then
				recomecar(f)
			end
			cfs[i] = CFrame.new(f.pos) * CFrame.Angles(0, f.fase, 0)
		else
			-- cai balançando de um lado para o outro, com um ventinho leve
			f.pos += Vector3.new(math.sin(t * 1.3 + f.fase) * 0.9 + 0.25, -f.vel, math.cos(t * 1.1 + f.fase) * 0.7) * dt
			if f.pos.Y <= chao + 0.03 then
				f.pos = Vector3.new(f.pos.X, chao + 0.03, f.pos.Z)
				f.parada = rnd:NextNumber(2, 5)
			end
			cfs[i] = CFrame.new(f.pos) * CFrame.Angles(f.giro.X * t + f.fase, f.giro.Y * t, f.giro.Z * t)
		end
	end
	Workspace:BulkMoveTo(partes, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end)
