--!strict
-- PANO DA TANGA: simulação de tecido simples em cada personagem perto da câmera (só nesta tela; Bone.Transform
-- não replica, o servidor não gasta nada). Os ossos (src/server/Roupa.luau, feitos por tools/roupas/tanga.py) são
-- 8 colunas em volta do quadril, cada uma com 2 ossos: presa no quadril (C<i>_1), meio (C<i>_2) e a bainha.
-- Aqui cada coluna é uma corrente de 2 pontos soltos no MUNDO (meio e bainha), com:
--   - gravidade de verdade: curvado (remada, terra) o pano cai para o chão em vez de ficar duro com o quadril;
--   - inércia e ar: o ponto guarda a velocidade (Verlet) e o ar freia, então ele atrasa, balança e assenta;
--   - lençol: cada ponto fica preso aos vizinhos das colunas do lado (não estica, mas pode embolar);
--   - corpo: os pontos não entram nas coxas, nas canelas nem no quadril (a perna empurra o pano);
--   - forma: uma mola fraca puxa para o caimento desenhado (a saia em "A"); ela some quando o corpo se curva,
--     para a gravidade mandar.
-- No fim, cada osso gira para apontar para os pontos (o osso de cima para o meio, o de baixo para a bainha).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Malhas = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TangaMalhas"))

local PONTAS: { Vector3 } = Malhas.pontas
local N = #PONTAS
local DISTANCIA = 120 -- longe disso não simula (fica parado)
local PASSO = 1 / 60 -- passo fixo da simulação
local ITERACOES = 4 -- voltas de restrições por passo
local GRAVIDADE = 0.85 -- fração da gravidade do workspace (pano é leve)
local AR = 3.5 -- freio do ar (1/s): maior = pano mais "pesado no ar", menos balanço
local FORMA_EM_PE = 0.12 -- mola da forma desenhada, em pé (por passo)
local FORMA_CURVADO = 0.008 -- e com o corpo curvado
local ESTICAR = 1.04 -- quanto o lençol pode esticar entre colunas
local FOLGA = 0.05 -- distância mínima do pano até o corpo
local BRISA = 2.5 -- força da brisa (studs/s²)

type Coluna = {
	osso1: Bone,
	osso2: Bone,
	p1: Vector3, -- meio (agora)
	q1: Vector3, -- meio (passo anterior)
	p2: Vector3, -- bainha
	q2: Vector3,
}

type Estado = {
	rig: Model,
	quadril: BasePart,
	raiz: BasePart, -- RootPart da roupa
	colunas: { Coluna },
	refazer: boolean,
	acumulado: number,
	iniciado: boolean,
}

local estados: { [Model]: Estado } = {}

local function girar(v: Vector3): Vector3
	return Vector3.new(-v.X, v.Y, -v.Z)
end

-- rotação que leva a direção u para v (as duas unitárias)
local function entre(u: Vector3, v: Vector3): CFrame
	local eixo = u:Cross(v)
	local s = eixo.Magnitude
	if s < 1e-5 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(eixo / s, math.atan2(s, u:Dot(v)))
end

local function montarColunas(e: Estado)
	e.refazer = false
	e.iniciado = false
	local ossos: { [string]: Bone } = {}
	for _, d in e.rig:GetDescendants() do
		if d:IsA("Bone") then
			ossos[d.Name] = d
		end
	end
	local colunas: { Coluna } = {}
	for i = 1, N do
		local o1, o2 = ossos[`C{i}_1`], ossos[`C{i}_2`]
		if o1 and o2 then
			table.insert(colunas, { osso1 = o1, osso2 = o2, p1 = Vector3.zero, q1 = Vector3.zero, p2 = Vector3.zero, q2 = Vector3.zero })
		else
			colunas = {}
			break
		end
	end
	e.colunas = colunas
end

local function seguir(personagem: Model)
	local rig = personagem:WaitForChild("Roupa", 30)
	local quadril = personagem:WaitForChild("LowerTorso", 10)
	if not rig or not rig:IsA("Model") or not quadril or not quadril:IsA("BasePart") then
		return
	end
	local raiz = rig:WaitForChild("RootPart", 10)
	if not raiz or not raiz:IsA("BasePart") then
		return
	end
	local e: Estado = {
		rig = rig,
		quadril = quadril,
		raiz = raiz,
		colunas = {},
		refazer = true,
		acumulado = 0,
		iniciado = false,
	}
	estados[personagem] = e
	-- ossos chegando depois (replicação) ou a roupa trocada: monta de novo no próximo quadro
	rig.DescendantAdded:Connect(function()
		e.refazer = true
	end)
	rig.DescendantRemoving:Connect(function()
		e.refazer = true
	end)
end

local function aoNascer(personagem: Model)
	task.spawn(seguir, personagem)
end

local function aoEntrar(player: Player)
	if player.Character then
		aoNascer(player.Character)
	end
	player.CharacterAdded:Connect(aoNascer)
	player.CharacterRemoving:Connect(function(personagem)
		estados[personagem] = nil
	end)
end

for _, player in Players:GetPlayers() do
	aoEntrar(player)
end
Players.PlayerAdded:Connect(aoEntrar)
-- os rivais das provas (src/server/Rivais.luau)
CollectionService:GetInstanceAddedSignal("Rival"):Connect(function(rival)
	aoNascer(rival :: Model)
end)
CollectionService:GetInstanceRemovedSignal("Rival"):Connect(function(rival)
	estados[rival :: Model] = nil
end)

local MEMBROS = { "RightUpperLeg", "LeftUpperLeg", "RightLowerLeg", "LeftLowerLeg" }

-- empurra o ponto para fora de uma cápsula (segmento a-b, raio r)
local function capsula(p: Vector3, a: Vector3, b: Vector3, r: number): Vector3
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	local c = a + ab * t
	local d = p - c
	local m = d.Magnitude
	if m >= r or m < 1e-6 then
		return p
	end
	return c + d * (r / m)
end

-- mantém a distância entre dois pontos (só p2 anda: p1 está preso ou já resolvido)
local function distancia(p1: Vector3, p2: Vector3, l: number): Vector3
	local d = p2 - p1
	local m = d.Magnitude
	if m < 1e-6 then
		return p2
	end
	return p1 + d * (l / m)
end

local function simular(e: Estado, dt: number)
	if e.refazer then
		montarColunas(e)
	end
	if not e.quadril.Parent then -- o Humanoid trocou o LowerTorso (reescala do corpo)
		local novo = e.rig.Parent and (e.rig.Parent :: Instance):FindFirstChild("LowerTorso")
		if not novo or not novo:IsA("BasePart") then
			return
		end
		e.quadril = novo
	end
	local colunas = e.colunas
	if #colunas == 0 then
		return
	end
	local escala = e.rig:GetAttribute("Escala")
	local s = if typeof(escala) == "Vector3" then escala else Vector3.one
	local cfRaiz = e.raiz.CFrame
	local cfQuadril = e.quadril.CFrame
	-- posições de descanso agora (o pano desenhado, preso no quadril)
	local ancora: { Vector3 } = {}
	local descanso1: { Vector3 } = {}
	local descanso2: { Vector3 } = {}
	for i, c in colunas do
		ancora[i] = c.osso1.WorldCFrame.Position
		descanso1[i] = c.osso2.WorldCFrame.Position
		descanso2[i] = cfRaiz:PointToWorldSpace(girar(PONTAS[i]) * s)
	end
	-- teleporte, renascer ou primeiro quadro: começa no descanso
	if not e.iniciado or (colunas[1].p1 - ancora[1]).Magnitude > 4 then
		for i, c in colunas do
			c.p1, c.q1, c.p2, c.q2 = descanso1[i], descanso1[i], descanso2[i], descanso2[i]
		end
		e.iniciado = true
		e.acumulado = 0
	end
	-- corpo (cápsulas das pernas, com a escala dos músculos)
	local caps: { { Vector3 | number } } = {}
	local grosso = math.max(1, (s.X + s.Z) / 2)
	for _, nome in MEMBROS do
		local m = e.rig.Parent and (e.rig.Parent :: Instance):FindFirstChild(nome)
		if m and m:IsA("BasePart") then
			local meio = m.Size.Y / 2
			local r = 0.5 * math.max(m.Size.X, m.Size.Z) * 0.9 * grosso + FOLGA
			table.insert(caps, { m.CFrame:PointToWorldSpace(Vector3.new(0, meio - r * 0.5, 0)), m.CFrame:PointToWorldSpace(Vector3.new(0, -meio, 0)), r })
		end
	end
	local yQuadril = e.quadril.Size.Y
	local ex, ez = 0.86 * s.X + FOLGA, 0.55 * s.Z + FOLGA
	local function corpo(p: Vector3): Vector3
		for _, c in caps do
			p = capsula(p, c[1] :: Vector3, c[2] :: Vector3, c[3] :: number)
		end
		-- quadril: uma elipse no plano dele, da cintura até um pouco abaixo
		local l = cfQuadril:PointToObjectSpace(p)
		if l.Y > -0.75 * yQuadril and l.Y < 0.55 * yQuadril then
			local d = math.sqrt((l.X / ex) ^ 2 + (l.Z / ez) ^ 2)
			if d < 1 and d > 1e-4 then
				p = cfQuadril:PointToWorldSpace(Vector3.new(l.X / d, l.Y, l.Z / d))
			end
		end
		return p
	end
	-- curvado = o quadril deitou (remada, terra, agachamento fundo): a forma desenhada quase não puxa
	local curvado = math.clamp((0.95 - cfQuadril.UpVector.Y) / 0.5, 0, 1)
	local forma = FORMA_EM_PE + (FORMA_CURVADO - FORMA_EM_PE) * curvado
	local g = Vector3.new(0, -workspace.Gravity * GRAVIDADE, 0)
	local freio = math.exp(-AR * PASSO)
	local agora = os.clock()
	local brisa = Vector3.new(math.sin(agora * 0.7) * math.sin(agora * 1.9), 0, math.cos(agora * 0.5) * math.sin(agora * 1.3)) * BRISA
	-- comprimentos (do descanso: acompanham a escala do corpo)
	local l1: { number } = {}
	local l2: { number } = {}
	local viz1: { number } = {}
	local viz2: { number } = {}
	for i = 1, #colunas do
		local j = i % #colunas + 1
		l1[i] = (descanso1[i] - ancora[i]).Magnitude
		l2[i] = (descanso2[i] - descanso1[i]).Magnitude
		viz1[i] = (descanso1[j] - descanso1[i]).Magnitude * ESTICAR
		viz2[i] = (descanso2[j] - descanso2[i]).Magnitude * ESTICAR
	end
	e.acumulado = math.min(e.acumulado + dt, PASSO * 4)
	while e.acumulado >= PASSO do
		e.acumulado -= PASSO
		local a = (g + brisa) * PASSO * PASSO
		for i, c in colunas do
			local v1 = (c.p1 - c.q1) * freio
			local v2 = (c.p2 - c.q2) * freio
			c.q1, c.q2 = c.p1, c.p2
			c.p1 = c.p1 + v1 + a + (descanso1[i] - c.p1) * forma
			c.p2 = c.p2 + v2 + a + (descanso2[i] - c.p2) * forma
		end
		for _ = 1, ITERACOES do
			-- lençol: vizinhos não se afastam mais que o tecido deixa (aproximar pode: o pano embola)
			for i, c in colunas do
				local o = colunas[i % #colunas + 1]
				for k = 1, 2 do
					local pa = if k == 1 then c.p1 else c.p2
					local pb = if k == 1 then o.p1 else o.p2
					local lim = if k == 1 then viz1[i] else viz2[i]
					local d = pb - pa
					local m = d.Magnitude
					if m > lim then
						local corr = d * ((m - lim) / m * 0.5)
						if k == 1 then
							c.p1 += corr
							o.p1 -= corr
						else
							c.p2 += corr
							o.p2 -= corr
						end
					end
				end
			end
			for i, c in colunas do
				c.p1 = corpo(distancia(ancora[i], c.p1, l1[i]))
				c.p2 = corpo(distancia(c.p1, c.p2, l2[i]))
			end
		end
	end
	-- ossos apontam para os pontos
	for i, c in colunas do
		local w1 = c.osso1.WorldCFrame.Rotation
		local w2 = c.osso2.WorldCFrame.Rotation
		local r1 = entre((descanso1[i] - ancora[i]).Unit, (c.p1 - ancora[i]).Unit)
		local r2 = entre((r1 * (descanso2[i] - descanso1[i])).Unit, (c.p2 - c.p1).Unit)
		c.osso1.Transform = w1:Inverse() * r1 * w1
		local f2 = r1 * w2
		c.osso2.Transform = f2:Inverse() * r2 * f2
	end
end

-- o Animator do personagem zera Bone.Transform a cada quadro: o pano é posto logo antes de desenhar
RunService.PreRender:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	local foco = camera and camera.CFrame.Position or Vector3.zero
	for personagem, e in estados do
		if not personagem.Parent then
			estados[personagem] = nil
			continue
		end
		if not e.rig.Parent then
			continue
		end
		if (e.quadril.Position - foco).Magnitude <= DISTANCIA then
			simular(e, math.min(dt, 0.1))
		else
			e.iniciado = false
		end
	end
end)
