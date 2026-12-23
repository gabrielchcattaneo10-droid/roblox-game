--!strict
-- Juntas do personagem para as poses feitas por código (marcha, poses do palco). Escreve só o Transform, a cada
-- PreSimulation, por cima da animação do Roblox. Vale para Motor6D e AnimationConstraint.

local Juntas = {}

export type Lista = { [string]: any }

local TODAS = { "LowerTorso", "UpperTorso", "Head", "RightUpperArm", "LeftUpperArm", "RightLowerArm", "LeftLowerArm", "RightHand", "LeftHand",
	"RightUpperLeg", "LeftUpperLeg", "RightLowerLeg", "LeftLowerLeg", "RightFoot", "LeftFoot" }

function Juntas.de(personagem: Model): Lista
	local lista: Lista = {}
	for _, obj in personagem:GetDescendants() do
		if obj:IsA("Motor6D") and obj.Part1 then
			lista[obj.Part1.Name] = obj
		elseif obj:IsA("AnimationConstraint") and obj.Attachment1 then
			local parte = (obj.Attachment1 :: Attachment).Parent
			if parte then
				lista[parte.Name] = obj
			end
		end
	end
	return lista
end

-- pose = { parte = { x, y, z } em graus } ; o que não está na pose fica reto. "f" mistura com a de antes (0 a 1)
export type Pose = { [string]: { number } }
function Juntas.misturar(a: Pose, b: Pose, f: number): Pose
	local r: Pose = {}
	for _, nome in TODAS do
		local x, y = a[nome], b[nome]
		if x or y then
			local p, q = x or { 0, 0, 0 }, y or { 0, 0, 0 }
			r[nome] = { p[1] + (q[1] - p[1]) * f, p[2] + (q[2] - p[2]) * f, p[3] + (q[3] - p[3]) * f }
		end
	end
	return r
end

-- POSES por direção (as do palco): em vez de ângulos soltos, diz-se para onde apontam o braço e o antebraço, no espaço
-- do tronco (x = direita, y = cima, z = trás). O cotovelo é uma dobradiça: o plano sai das duas direções, e o lado de
-- dentro do braço (o bíceps) fica virado para onde o antebraço dobra, como no corpo de verdade.
export type Quadros = { [string]: CFrame }
-- os ossos deste avatar parados, do lado direito (os braços caem abertos; o esquerdo é o espelho)
local BRACO, ANTEBRACO = Vector3.new(0.343, -0.723, 0), Vector3.new(0.211, -0.934, -0.209)
local OMBRO = Vector3.new(0.904, 0.754, 0)

local function quadro(osso: Vector3, frente: Vector3): CFrame -- Y contra o osso, -Z para "frente"
	local y = -osso.Unit
	local z = -(frente - frente:Dot(y) * y).Unit
	return CFrame.fromMatrix(Vector3.zero, y:Cross(z), y, z)
end
local REPOUSO_BRACO, REPOUSO_ANTEBRACO = quadro(BRACO, -Vector3.zAxis), quadro(ANTEBRACO, -Vector3.zAxis)

-- lado: 1 direito, -1 esquerdo; braco e antebraco: para onde apontam; giro: graus de pulso para fora (supinação)
function Juntas.braco(pose: Quadros, lado: number, braco: Vector3, antebraco: Vector3, giro: number?)
	local u, f = braco.Unit, antebraco.Unit
	local dobra = f - f:Dot(u) * u
	if dobra.Magnitude < 0.05 then -- braço esticado: o bíceps olha para a frente
		dobra = -Vector3.zAxis - (-Vector3.zAxis):Dot(u) * u
	end
	local ombro = quadro(u, dobra) * REPOUSO_BRACO:Inverse()
	-- o antebraço guarda o mesmo eixo de dobra do braço
	local eixo = quadro(u, dobra).RightVector
	local antes = quadro(f, eixo:Cross(f)) * CFrame.Angles(0, math.rad(giro or 0), 0) * REPOUSO_ANTEBRACO:Inverse()
	local cotovelo = ombro:Inverse() * antes
	if lado < 0 then
		ombro, cotovelo = Juntas.espelho(ombro), Juntas.espelho(cotovelo)
	end
	local nome = if lado > 0 then "Right" else "Left"
	pose[nome .. "UpperArm"], pose[nome .. "LowerArm"] = ombro, cotovelo
end
-- leva o punho até "alvo" (no espaço do tronco), com o cotovelo apontado para "polo"
function Juntas.mao(pose: Quadros, lado: number, alvo: Vector3, polo: Vector3, giro: number?)
	local a, b = BRACO.Magnitude, ANTEBRACO.Magnitude
	local d = alvo - OMBRO
	local n = math.clamp(d.Magnitude, math.abs(a - b) + 0.05, a + b - 0.01)
	d = d.Unit
	local cosseno = (a * a + n * n - b * b) / (2 * a * n)
	local p = (polo - polo:Dot(d) * d).Unit
	local cotovelo = d * a * cosseno + p * a * math.sqrt(math.max(1 - cosseno * cosseno, 0))
	Juntas.braco(pose, lado, cotovelo, d * n - cotovelo, giro)
end
function Juntas.espelho(cf: CFrame): CFrame -- o mesmo giro do outro lado do corpo
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end
function Juntas.graus(x: number, y: number, z: number): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- quanto o quadril desce para o pé mais esticado continuar no chão (ossos da perna: coxa 1,27 e canela 0,73 + pé)
function Juntas.apoio(pose: Quadros): number
	local COXA, CANELA = 1.266, 0.73
	local quadril = pose.LowerTorso or CFrame.identity
	local maior = 0
	for _, lado in { "Right", "Left" } do
		local coxa = quadril * (pose[lado .. "UpperLeg"] or CFrame.identity)
		local canela = coxa * (pose[lado .. "LowerLeg"] or CFrame.identity)
		maior = math.max(maior, -(coxa * Vector3.new(0, -COXA, 0)).Y - (canela.Rotation * Vector3.new(0, -CANELA, 0)).Y)
	end
	return COXA + CANELA - maior
end
-- sola no chão: desfaz no tornozelo o giro da perna (menos o giro para o lado). "ponta" = graus de calcanhar erguido
function Juntas.sola(pose: Quadros, lado: string, ponta: number?)
	local perna = (pose.LowerTorso or CFrame.identity) * (pose[lado .. "UpperLeg"] or CFrame.identity) * (pose[lado .. "LowerLeg"] or CFrame.identity)
	local _, giro = perna:ToOrientation()
	pose[lado .. "Foot"] = perna:Inverse() * CFrame.Angles(0, giro, 0) * CFrame.Angles(math.rad(-(ponta or 0)), 0, 0)
end

function Juntas.aplicarQuadros(lista: Lista, pose: Quadros, desce: number)
	for _, nome in TODAS do
		local obj = lista[nome]
		if obj then
			local cf = pose[nome] or CFrame.identity
			obj.Transform = if nome == "LowerTorso" then CFrame.new(0, -desce, 0) * cf else cf
		end
	end
end
function Juntas.misturarQuadros(a: Quadros, b: Quadros, f: (nome: string) -> number): Quadros
	local r: Quadros = {}
	for _, nome in TODAS do
		r[nome] = (a[nome] or CFrame.identity):Lerp(b[nome] or CFrame.identity, f(nome))
	end
	return r
end

function Juntas.aplicar(lista: Lista, pose: Pose, desce: number?)
	for _, nome in TODAS do
		local obj = lista[nome]
		if obj then
			local g = pose[nome]
			local cf = if g then CFrame.Angles(math.rad(g[1]), math.rad(g[2]), math.rad(g[3])) else CFrame.identity
			if nome == "LowerTorso" and desce then
				cf = CFrame.new(0, -desce, 0) * cf
			end
			obj.Transform = cf
		end
	end
end

function Juntas.soltar(lista: Lista)
	for _, nome in TODAS do
		if lista[nome] then
			lista[nome].Transform = CFrame.identity
		end
	end
end

return Juntas
