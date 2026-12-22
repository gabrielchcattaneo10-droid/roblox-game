--!strict
-- A vida do mapa na tela de cada jogador (nada disso pesa no servidor nem passa pela rede):
--   - plantas balançando ao vento (as de perto: etiqueta "Balanca", posta por src/server/Flora.luau);
--   - borboletas em grupos pequenos, perto dos canteiros (nunca dentro do salão);
--   - pólen e pontinhos de luz nos jardins, folhas e pétalas soltas das árvores, névoa e marolas nas fontes;
--   - de vez em quando um bando de andorinhas cruza o céu (as pombas que dão voltas são de ambiente.client.luau).
-- O vento é o GlobalWind (src/server/Atmosfera.luau): a grama do Terrain segue ele, e aqui as partículas e as plantas.
--
-- Leve: tudo some longe da câmera, com no máximo PLANTAS plantas balançando por quadro; em qualidade gráfica baixa
-- vai a metade. Atributo "AmbienteVivo" = false no jogador desliga tudo (tela de configurações / painel dev).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local jogador = Players.LocalPlayer
local rnd = Random.new()

local qualidade = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value -- 0 = automático
local MODESTO = qualidade > 0 and qualidade <= 4
local PLANTAS = if MODESTO then 18 else 40 -- quantas balançam por vez (as mais perto)
local PERTO_PLANTA = 75
local PERTO_BORBOLETA = 110
local PERTO_EMISSOR = 170

local pasta = Instance.new("Folder")
pasta.Name = "VidaAmbiente"
pasta.Parent = Workspace

local function ligado(): boolean
	return jogador:GetAttribute("AmbienteVivo") ~= false
end

local function invisivel(nome: string, tamanho: Vector3, pos: Vector3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency = nome, tamanho, CFrame.new(pos), 1
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Parent = pasta
	return p
end

local function numeros(...: number): NumberSequence -- pares tempo, valor
	local v = { ... }
	local k = {}
	for i = 1, #v, 2 do
		table.insert(k, NumberSequenceKeypoint.new(v[i], v[i + 1]))
	end
	return NumberSequence.new(k)
end

---------------------------------------------------------------------------------------------------------------
-- EMISSORES (cada um num bloco invisível; ligam só com a câmera perto)
type Emissor = { e: ParticleEmitter, pos: Vector3 }
local emissores: { Emissor } = {}

local function emissor(area: Part, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Shape = Enum.ParticleEmitterShape.Box
	e.LockedToPart = false
	-- o vento empurra (o ParticleEmitter não lê o GlobalWind): "Vento" no props diz quanto (0 = nada)
	local vento = (props.Vento :: number?) or 1
	props.Vento = nil
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Acceleration += Workspace.GlobalWind * 0.04 * vento
	if MODESTO then
		e.Rate *= 0.5
	end
	e.Enabled = false
	e.Parent = area
	table.insert(emissores, { e = e, pos = area.Position })
	return e
end

local BRILHO = "rbxasset://textures/particles/sparkles_main.dds"
local FUMACA = "rbxasset://textures/particles/smoke_main.dds"
local ONDA = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
local QUADRADO = "rbxasset://textures/particles/SquareParticle.png"

-- jardins: pólen (miudinho, dourado claro) e uns pontos de luz que sobem devagar
local function jardim(pos: Vector3, tamanho: Vector3)
	local area = invisivel("Jardim", tamanho, pos + Vector3.new(0, tamanho.Y / 2, 0))
	emissor(area, {
		Name = "Polen", Texture = BRILHO, Rate = 5, Lifetime = NumberRange.new(6, 10),
		Speed = NumberRange.new(0.2, 0.6), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, 0.05, 0),
		Size = numeros(0, 0.12, 1, 0.08), Transparency = numeros(0, 1, 0.15, 0.25, 0.85, 0.35, 1, 1),
		Color = ColorSequence.new(Color3.fromRGB(255, 240, 190)), LightEmission = 0.4, Drag = 1.5,
		RotSpeed = NumberRange.new(-30, 30),
	})
	emissor(area, {
		Name = "Luz", Texture = BRILHO, Rate = 1.2, Lifetime = NumberRange.new(5, 8),
		Speed = NumberRange.new(0.2, 0.4), SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(0, 0.15, 0),
		Size = numeros(0, 0, 0.3, 0.32, 1, 0), Transparency = numeros(0, 1, 0.3, 0.45, 1, 1),
		Color = ColorSequence.new(Color3.fromRGB(255, 226, 150)), LightEmission = 1, Drag = 1,
	})
end

-- folhas (oliveiras) ou pétalas (árvores floridas) soltando da copa e caindo com o vento
local function soltas(arvore: Model, petalas: boolean)
	-- (pela altura guardada, não pela caixa: com o StreamingEnabled as peças podem não ter chegado)
	local altura = ((arvore:GetAttribute("Altura") :: number?) or 20) * arvore:GetScale()
	local area = invisivel("Copa", Vector3.new(altura * 0.45, altura * 0.15, altura * 0.45), arvore:GetPivot().Position + Vector3.new(0, altura * 0.65, 0))
	emissor(area, {
		Name = if petalas then "Petalas" else "Folhas", Texture = QUADRADO,
		Rate = if petalas then 1.6 else 0.5, Lifetime = NumberRange.new(7, 11),
		Speed = NumberRange.new(0.5, 1.2), SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, -0.9, 0),
		Size = numeros(0, if petalas then 0.16 else 0.22, 1, if petalas then 0.14 else 0.2),
		Transparency = numeros(0, 1, 0.08, 0, 0.85, 0, 1, 1),
		Color = if petalas
			then ColorSequence.new(Color3.fromRGB(246, 176, 204), Color3.fromRGB(255, 214, 228))
			else ColorSequence.new(Color3.fromRGB(110, 128, 74), Color3.fromRGB(170, 150, 84)),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90), Drag = 0.6,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
	})
end

-- fonte: névoa baixa em volta e marolas na água
local function fonte(agua: BasePart)
	local raio = math.max(agua.Size.Y, agua.Size.Z) / 2 -- (o disco é um cilindro deitado no X, em pé)
	local topo = agua.Position + Vector3.new(0, agua.Size.X / 2, 0)
	local nevoa = invisivel("Nevoa", Vector3.new(raio * 1.6, 0.5, raio * 1.6), topo + Vector3.new(0, 1, 0))
	emissor(nevoa, {
		Name = "Nevoa", Texture = FUMACA, Rate = if raio > 6 then 4 else 2, Lifetime = NumberRange.new(3, 5),
		Speed = NumberRange.new(0.3, 0.7), SpreadAngle = Vector2.new(30, 30), Acceleration = Vector3.new(0, 0.2, 0),
		Size = numeros(0, raio * 0.2, 1, raio * 0.45), Transparency = numeros(0, 1, 0.3, 0.6, 1, 1),
		Color = ColorSequence.new(Color3.fromRGB(236, 246, 255)), LightEmission = 0.2, Drag = 1,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-10, 10),
	})
	local marola = invisivel("Marolas", Vector3.new(raio * 1.4, 0.05, raio * 1.4), topo + Vector3.new(0, 0.35, 0))
	emissor(marola, {
		Name = "Marolas", Texture = ONDA, Rate = if raio > 6 then 2.5 else 1.2, Lifetime = NumberRange.new(1.8, 2.6),
		Speed = NumberRange.new(0.01, 0.01), EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.zero,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Vento = 0,
		Size = numeros(0, 0.3, 1, raio * 0.3), Transparency = numeros(0, 1, 0.12, 0.1, 1, 1),
		Color = ColorSequence.new(Color3.fromRGB(230, 248, 255)), LightEmission = 0.3,
	})
end

for _, lado in { -1, 1 } do
	jardim(Vector3.new(lado * 120, -16, 266), Vector3.new(30, 6, 30)) -- exedras
	jardim(Vector3.new(lado * 98, -16, 238), Vector3.new(16, 4, 16))
	jardim(Vector3.new(lado * 98, -16, 300), Vector3.new(16, 4, 16))
	jardim(Vector3.new(lado * 70, -16, 194), Vector3.new(30, 6, 16)) -- pé do arrimo, ao lado da escadaria
	jardim(Vector3.new(lado * 30, -16, 396), Vector3.new(8, 4, 60)) -- beira da via sacra
end

---------------------------------------------------------------------------------------------------------------
-- PLANTAS BALANÇANDO: as PLANTAS mais perto giram um pouquinho em volta do pé (o tronco invisível não mexe)
type Planta = { m: Model, base: CFrame, partes: { BasePart }, ofs: { CFrame }, forca: number, fase: number }
local plantas: { [Model]: Planta } = {}
local ativas: { Planta } = {}

local function registrar(m: Instance)
	if not m:IsA("Model") or plantas[m] then
		return
	end
	local base = m:GetPivot()
	plantas[m] = { m = m, base = base, partes = {}, ofs = {}, forca = (m:GetAttribute("Forca") :: number?) or 1, fase = base.X * 0.13 + base.Z * 0.07 }
end
-- as peças são lidas quando a planta começa a balançar (parada, no lugar): com o StreamingEnabled o modelo chega
-- antes das peças, então ler no registro dava lista vazia
local function lerPartes(p: Planta)
	table.clear(p.partes)
	table.clear(p.ofs)
	for _, d in p.m:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Base" and d.Name ~= "TroncoColisao" then
			table.insert(p.partes, d)
			table.insert(p.ofs, p.base:ToObjectSpace(d.CFrame))
		end
	end
end
local function restaurar(p: Planta)
	local cfs = table.create(#p.partes)
	for i, o in p.ofs do
		cfs[i] = p.base * o
	end
	Workspace:BulkMoveTo(p.partes, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
for _, m in CollectionService:GetTagged("Balanca") do
	registrar(m)
end
CollectionService:GetInstanceAddedSignal("Balanca"):Connect(registrar)
CollectionService:GetInstanceRemovedSignal("Balanca"):Connect(function(m: Instance)
	plantas[m :: Model] = nil
end)

-- as árvores que soltam folhas e pétalas: as perto dos jardins (até 12)
task.spawn(function()
	task.wait(4)
	local postas = 0
	for m, p in plantas do
		if postas >= (if MODESTO then 6 else 12) then
			break
		end
		local x, z = math.abs(p.base.X), p.base.Z
		local noJardim = (x > 60 and x < 160 and z > 185 and z < 330)
		if noJardim and (m.Name == "Florida" or m.Name == "Oliveira") then
			soltas(m, m.Name == "Florida")
			postas += 1
		end
	end
end)

-- as fontes: a água delas (src/server/Decoracao.luau)
task.spawn(function()
	local academia = Workspace:WaitForChild("Academia", 60)
	local achadas: { [BasePart]: boolean } = {}
	for _ = 1, 10 do
		if academia then
			for _, d in academia:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "Agua" and d.Parent and d.Parent.Name == "Fonte" and not achadas[d] then
					achadas[d] = true
					fonte(d)
				end
			end
		end
		local n = 0
		for _ in achadas do
			n += 1
		end
		if n >= 3 then
			break
		end
		task.wait(3)
	end
end)

---------------------------------------------------------------------------------------------------------------
-- BORBOLETAS: duas asas cada (sem corpo, de longe ninguém vê), voando em volta de um canteiro
type Borboleta = { asas: { BasePart }, centro: Vector3, raio: number, fase: number, vel: number, alto: number }
local borboletas: { Borboleta } = {}
local CORES_ASA = { Color3.fromRGB(255, 214, 64), Color3.fromRGB(80, 150, 255), Color3.fromRGB(255, 138, 40), Color3.fromRGB(250, 250, 244), Color3.fromRGB(196, 120, 255) }
local function oval(nome: string, tam: Vector3, cor: Color3): Part
	local p = invisivel(nome, tam, Vector3.new(0, -500, 0))
	p.Transparency, p.Color, p.Material = 0, cor, Enum.Material.SmoothPlastic
	local forma = Instance.new("SpecialMesh")
	forma.MeshType = Enum.MeshType.Sphere
	forma.Parent = p
	return p
end
-- borboleta: asa da frente (maior) e de trás (menor) de cada lado, mais o corpo escuro. A de trás é um tom mais
-- escuro: dá o desenho da asa.
local function corpoBorboleta(cor: Color3): { BasePart }
	local tras = cor:Lerp(Color3.new(0, 0, 0), 0.25)
	return {
		oval("Asa", Vector3.new(0.85, 0.04, 0.62), cor), oval("Asa", Vector3.new(0.6, 0.04, 0.46), tras),
		oval("Asa", Vector3.new(0.85, 0.04, 0.62), cor), oval("Asa", Vector3.new(0.6, 0.04, 0.46), tras),
		oval("CorpoBorboleta", Vector3.new(0.1, 0.1, 0.62), Color3.fromRGB(40, 32, 28)),
	}
end
local CANTEIROS = { -- { centro no chão, raio, quantas }
	{ Vector3.new(124, -16, 266), 9, 3 }, { Vector3.new(-124, -16, 266), 9, 3 },
	{ Vector3.new(98, -16, 238), 6, 2 }, { Vector3.new(-98, -16, 300), 6, 2 },
	{ Vector3.new(64, -16, 197), 6, 2 }, { Vector3.new(-64, -16, 197), 6, 2 },
	{ Vector3.new(29, -16, 396), 5, 2 }, { Vector3.new(-29, -16, 386), 5, 2 },
}
for g, c in CANTEIROS do
	local cor = CORES_ASA[(g - 1) % #CORES_ASA + 1]
	for _ = 1, if MODESTO then 1 else c[3] :: number do
		table.insert(borboletas, {
			asas = corpoBorboleta(cor), centro = c[1] :: Vector3, raio = (c[2] :: number) * rnd:NextNumber(0.5, 1),
			fase = rnd:NextNumber(0, 100), vel = rnd:NextNumber(0.25, 0.45), alto = rnd:NextNumber(2.2, 4.5),
		})
	end
end
local function posBorboleta(b: Borboleta, t: number): Vector3
	local a = t * b.vel + b.fase
	-- voo torto: duas voltas de tamanhos diferentes somadas e um sobe e desce
	return b.centro + Vector3.new(
		math.cos(a) * b.raio + math.sin(a * 2.7) * 1.2,
		b.alto + math.sin(a * 3.1) * 0.8 + math.sin(a * 7.3) * 0.25,
		math.sin(a * 1.3) * b.raio + math.cos(a * 3.3) * 1.2
	)
end

---------------------------------------------------------------------------------------------------------------
-- ANDORINHAS: de vez em quando um bando atravessa o céu, de um lado a outro
local BANDO = if MODESTO then 4 else 7
local aves: { BasePart } = {}
local avesCf: { CFrame } = {}
for _ = 1, BANDO do
	for _, tam in { Vector3.new(0.5, 0.4, 1.6), Vector3.new(1.8, 0.08, 0.6), Vector3.new(1.8, 0.08, 0.6) } do
		local p = invisivel("Andorinha", tam, Vector3.new(0, -500, 0))
		p.Transparency, p.Color = 0, Color3.fromRGB(46, 44, 52)
		table.insert(aves, p)
		table.insert(avesCf, CFrame.new(0, -500, 0))
	end
end
local voo: { de: Vector3, ate: Vector3, t0: number, dur: number }? = nil
local proximoVoo = os.clock() + rnd:NextNumber(15, 40)
local function esconderAves()
	for i = 1, #avesCf do
		avesCf[i] = CFrame.new(0, -500, 0)
	end
	Workspace:BulkMoveTo(aves, avesCf, Enum.BulkMoveMode.FireCFrameChanged)
end

---------------------------------------------------------------------------------------------------------------
local t = 0
local proximaChecagem = 0
local estavaLigado = true

RunService.PreRender:Connect(function(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local olho = camera.CFrame.Position
	local agora = os.clock()
	t += dt
	local on = ligado()

	-- desligado: para tudo (as plantas voltam ao lugar)
	if not on then
		if estavaLigado then
			estavaLigado = false
			for _, e in emissores do
				e.e.Enabled = false
			end
			for _, p in ativas do
				restaurar(p)
			end
			ativas = {}
			for _, b in borboletas do
				for _, a in b.asas do
					a.CFrame = CFrame.new(0, -500, 0)
				end
			end
			esconderAves()
			voo = nil
		end
		return
	end
	estavaLigado = true

	-- a cada meio segundo: que emissores ligam e que plantas balançam
	if agora > proximaChecagem then
		proximaChecagem = agora + 0.5
		for _, e in emissores do
			e.e.Enabled = (e.pos - olho).Magnitude < PERTO_EMISSOR
		end
		local candidatas: { { p: Planta, d: number } } = {}
		for m, p in plantas do
			if m.Parent then
				local d = (p.base.Position - olho).Magnitude
				if d < PERTO_PLANTA then
					table.insert(candidatas, { p = p, d = d })
				end
			end
		end
		table.sort(candidatas, function(a, b)
			return a.d < b.d
		end)
		local novas: { Planta } = {}
		local fica: { [Planta]: boolean } = {}
		for i = 1, math.min(PLANTAS, #candidatas) do
			novas[i] = candidatas[i].p
			fica[candidatas[i].p] = true
		end
		local eram: { [Planta]: boolean } = {}
		for _, p in ativas do
			eram[p] = true
			if not fica[p] and p.m.Parent then
				restaurar(p)
			end
		end
		for _, p in novas do
			if not eram[p] then
				lerPartes(p)
			end
		end
		ativas = novas
	end

	-- vento: rajadas lentas somadas (o mesmo sentido do GlobalWind, de oeste para leste)
	local partes: { BasePart } = {}
	local cfs: { CFrame } = {}
	for _, p in ativas do
		local sopro = math.sin(t * 1.3 + p.fase) * 0.6 + math.sin(t * 2.9 + p.fase * 1.7) * 0.3 + 0.35
		local giro = CFrame.Angles(math.rad(sopro * 0.4 * p.forca), 0, math.rad(-sopro * p.forca))
		local cf = p.base * giro
		for i, parte in p.partes do
			table.insert(partes, parte)
			table.insert(cfs, cf * p.ofs[i])
		end
	end

	-- borboletas perto da câmera
	for _, b in borboletas do
		local a1 = b.asas[1]
		if (b.centro - olho).Magnitude < PERTO_BORBOLETA then
			local p = posBorboleta(b, t)
			local frente = posBorboleta(b, t + 0.05)
			local cf = CFrame.lookAt(p, if (frente - p).Magnitude > 1e-3 then frente else p + Vector3.zAxis)
			local bate = math.rad(10 + math.abs(math.sin(t * 16 + b.fase)) * 70)
			local esq, dir = cf * CFrame.Angles(0, 0, bate), cf * CFrame.Angles(0, 0, -bate)
			local asas = b.asas
			table.insert(partes, asas[1]); table.insert(cfs, esq * CFrame.new(0.42, 0, -0.16))
			table.insert(partes, asas[2]); table.insert(cfs, esq * CFrame.new(0.3, 0, 0.3))
			table.insert(partes, asas[3]); table.insert(cfs, dir * CFrame.new(-0.42, 0, -0.16))
			table.insert(partes, asas[4]); table.insert(cfs, dir * CFrame.new(-0.3, 0, 0.3))
			table.insert(partes, asas[5]); table.insert(cfs, cf)
		elseif a1.Position.Y > -400 then
			for _, a in b.asas do
				table.insert(partes, a)
				table.insert(cfs, CFrame.new(0, -500, 0))
			end
		end
	end
	if #partes > 0 then
		Workspace:BulkMoveTo(partes, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end

	-- andorinhas: escolhe uma travessia de vez em quando, perto de onde o jogador está olhando
	if not voo and agora > proximoVoo and olho.Y < 200 then
		local a = rnd:NextNumber(0, math.pi * 2)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local meio = Vector3.new(olho.X, 0, olho.Z) + camera.CFrame.LookVector * Vector3.new(1, 0, 1) * 60
		local alto = rnd:NextNumber(70, 95)
		voo = { de = meio - dir * 260 + Vector3.new(0, alto, 0), ate = meio + dir * 260 + Vector3.new(0, alto + 10, 0), t0 = agora, dur = rnd:NextNumber(16, 22) }
	end
	if voo then
		local f = (agora - voo.t0) / voo.dur
		if f >= 1 then
			voo = nil
			esconderAves()
			proximoVoo = agora + rnd:NextNumber(45, 100)
		else
			local dir = (voo.ate - voo.de).Unit
			local lado = Vector3.new(-dir.Z, 0, dir.X)
			for i = 1, BANDO do
				-- em V: cada uma para trás e para o lado, alternando
				local fila = math.ceil((i - 1) / 2)
				local s = if i % 2 == 0 then 1 else -1
				local p = voo.de:Lerp(voo.ate, f) - dir * fila * 4 + lado * s * fila * 3 + Vector3.new(0, math.sin(t * 2 + i) * 0.6, 0)
				local cf = CFrame.lookAt(p, p + dir)
				local bate = math.rad(math.sin(t * 11 + i * 0.7) * 35)
				local k = (i - 1) * 3
				avesCf[k + 1] = cf
				avesCf[k + 2] = cf * CFrame.Angles(0, 0, bate) * CFrame.new(0.9, 0, 0.1)
				avesCf[k + 3] = cf * CFrame.Angles(0, 0, -bate) * CFrame.new(-0.9, 0, 0.1)
			end
			Workspace:BulkMoveTo(aves, avesCf, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end)
