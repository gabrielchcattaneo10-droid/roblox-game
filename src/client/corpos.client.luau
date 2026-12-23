--!strict
-- CORPOS nas provas: anima TODOS os atletas que estão marchando com carga (atributo Marcha do jogador, publicado por
-- src/server/Marchas.luau) ou posando no palco (atributo Pose do personagem). Só aparência: quem manda é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Caminho = require(Shared:WaitForChild("Escadaria"))
local Juntas = require(script.Parent:WaitForChild("Juntas"))

type Estado = {
	personagem: Model,
	juntas: Juntas.Lista,
	dist: number, -- o que aparece (vai atrás do que o servidor diz)
	fase: number, -- passos dados, suave
	caido: number, -- 0 em pé, 1 de joelho
	pose: Juntas.Quadros, -- a que está no corpo (palco)
	de: Juntas.Quadros, -- de onde a troca de pose partiu
	qual: string,
	mudou: number,
	marchando: boolean,
}
local estados: { [Player]: Estado } = {}

-- POSES do palco, pelas poses obrigatórias do fisiculturismo. "corpo" são graus (x = para a frente / para trás,
-- y = virar, z = para os lados); os braços vão por direção ou por onde fica o punho (src/client/Juntas.luau), sempre
-- pensados para o lado direito: nas poses de frente o esquerdo é o espelho exato.
local G = Juntas.graus
local V = Vector3.new
type Molde = { corpo: { [string]: CFrame }, bracos: (Juntas.Quadros) -> (), ponta: { [string]: number }? }
local function montar(m: Molde): Juntas.Quadros
	local pose: Juntas.Quadros = table.clone(m.corpo)
	m.bracos(pose)
	for _, lado in { "Right", "Left" } do
		Juntas.sola(pose, lado, m.ponta and m.ponta[lado])
	end
	return pose
end
local function dosDois(fn: (lado: number) -> ())
	fn(1)
	fn(-1)
end
local POSES: { [string]: Juntas.Quadros } = {
	-- braços um pouco acima da linha do ombro, antebraços em pé e punhos dobrados (longe do rosto); uma perna à frente, na ponta do pé
	DuploBiceps = montar({
		corpo = { LowerTorso = G(0, 0, 0), UpperTorso = G(5, 0, 0), Head = G(-3, 0, 0), RightUpperLeg = G(2, -8, 9), LeftUpperLeg = G(20, 16, -10), LeftLowerLeg = G(-24, 0, 0), RightHand = G(35, 0, 0), LeftHand = G(35, 0, 0) },
		ponta = { Left = 22 },
		bracos = function(p)
			dosDois(function(lado)
				Juntas.braco(p, lado, V(0.98, 0.14, -0.1), V(0.02, 1, -0.1))
			end)
		end,
	}),
	-- punhos na cintura, cotovelos abertos e à frente: as costas abrem em V
	Expansao = montar({
		corpo = { UpperTorso = G(4, 0, 0), Head = G(-2, 0, 0), RightUpperLeg = G(2, -10, 10), LeftUpperLeg = G(2, 10, -10) },
		bracos = function(p)
			dosDois(function(lado)
				Juntas.mao(p, lado, V(1.12, -0.42, -0.3), V(1, 0.1, -0.35))
			end)
		end,
	}),
	-- de lado: o braço da plateia dobrado em 90 graus, a outra mão segura o punho dele; a perna da frente na ponta do pé
	PeitoLateral = montar({
		corpo = { LowerTorso = G(0, 70, 0), UpperTorso = G(6, -12, 0), Head = G(0, -48, 0), RightUpperLeg = G(26, 0, 2), RightLowerLeg = G(-46, 0, 0), LeftUpperLeg = G(0, 0, -3) },
		ponta = { Right = 30 },
		bracos = function(p)
			Juntas.mao(p, 1, V(0.66, -0.02, -0.96), V(0.6, -0.8, 0.6))
			Juntas.mao(p, -1, V(0.1, 0.02, -1.16), V(-0.8, -0.5, -0.1))
		end,
	}),
	-- mãos atrás da cabeça, cotovelos altos e abertos; o tronco enrola e uma coxa vem à frente
	AbdomenCoxa = montar({
		corpo = { LowerTorso = G(4, 0, 0), UpperTorso = G(-13, 0, 0), Head = G(6, 0, 0), RightUpperLeg = G(26, -8, 4), RightLowerLeg = G(-20, 0, 0), LeftUpperLeg = G(-2, 8, -8) },
		ponta = { Right = 10 },
		bracos = function(p)
			dosDois(function(lado)
				Juntas.mao(p, lado, V(0.62, 1.72, 0.62), V(1, 0.75, -0.35))
			end)
		end,
	}),
	-- inclinado à frente, os braços em arco e os punhos quase juntos diante do quadril
	MaisMusculoso = montar({
		corpo = { LowerTorso = G(-9, 0, 0), UpperTorso = G(-15, 0, 0), Head = G(17, 0, 0), RightUpperLeg = G(16, -10, 10), LeftUpperLeg = G(16, 10, -10), RightLowerLeg = G(-14, 0, 0), LeftLowerLeg = G(-14, 0, 0), RightHand = G(25, 0, 0), LeftHand = G(25, 0, 0) },
		bracos = function(p)
			dosDois(function(lado)
				Juntas.mao(p, lado, V(0.78, -0.12, -1.12), V(1, 0.4, 0.1))
			end)
		end,
	}),
	-- do outro lado: o braço da plateia esticado para baixo e para trás; a outra mão passa por trás e segura o punho
	TricepsLateral = montar({
		corpo = { LowerTorso = G(0, -72, 0), UpperTorso = G(3, 10, 0), Head = G(0, 52, 0), LeftUpperLeg = G(24, 0, -2), LeftLowerLeg = G(-42, 0, 0), RightUpperLeg = G(0, 0, 3) },
		ponta = { Left = 28 },
		bracos = function(p)
			Juntas.braco(p, -1, V(0.06, -0.93, 0.3), V(0, -0.95, 0.3))
			Juntas.mao(p, 1, V(-0.1, -0.62, 1.05), V(1, -0.4, 0.5))
		end,
	}),
}
-- a volta para o relaxado também é pose: peito aberto e braços longe do corpo
local PARADO: Juntas.Quadros = montar({
	corpo = { UpperTorso = G(2, 0, 0), RightUpperLeg = G(0, -6, 5), LeftUpperLeg = G(0, 6, -5) },
	bracos = function(p)
		dosDois(function(lado)
			Juntas.braco(p, lado, V(0.6, -0.8, 0), V(0.12, -0.96, -0.24))
		end)
	end,
})
local TROCA = 0.95 -- segundos de uma pose para a outra
-- primeiro as pernas e o quadril, depois o tronco e por fim os braços: é assim que se arma uma pose
local function andamento(t: number): (string) -> number
	local function suave(de: number, ate: number): number
		local f = math.clamp((t - de) / (ate - de), 0, 1)
		return f * f * f * (f * (6 * f - 15) + 10)
	end
	local pernas, tronco, bracos, maos = suave(0, 0.6), suave(0.08, 0.75), suave(0.15, 0.95), suave(0.2, 1)
	return function(nome: string): number
		return if nome:find("Leg") or nome:find("Foot") or nome == "LowerTorso" then pernas elseif nome:find("UpperArm") then bracos elseif nome:find("Arm") or nome:find("Hand") then maos else tronco
	end
end

-- passada com a carga: um pé sobe enquanto o outro empurra; na escada o joelho vai alto e o tronco inclina
local function posePasso(fase: number, escada: boolean, cansado: number, caido: number, agora: number): (Juntas.Pose, number)
	local pose: Juntas.Pose = {}
	local alto = if escada then 52 else 30
	for _, lado in { "Right", "Left" } do
		local f = fase * math.pi + (if lado == "Right" then 0 else math.pi)
		local ida = math.max(math.sin(f), 0) -- o pé no ar
		local apoio = math.max(-math.sin(f), 0)
		pose[lado .. "UpperLeg"] = { alto * ida - 14 * apoio + 10, 0, if lado == "Right" then 4 else -4 }
		pose[lado .. "LowerLeg"] = { -(alto * 1.25 * ida + 14), 0, 0 }
		pose[lado .. "Foot"] = { 6 * apoio, 0, 0 }
	end
	local treme = cansado * 2.2 * math.noise(agora * 7, 2.1)
	local inclina = (if escada then 24 else 12) + 8 * cansado
	pose.LowerTorso = { -inclina * 0.4, 0, treme + 2 * math.sin(fase * math.pi) }
	pose.UpperTorso = { -inclina * 0.6, 0, treme }
	pose.Head = { inclina * 0.7 - 10 * cansado, 0, 0 }
	if escada then -- as mãos seguram o mundo por trás da cabeça
		for _, lado in { "Right", "Left" } do
			local s = if lado == "Right" then 1 else -1
			pose[lado .. "UpperArm"] = { 158, 0, s * 26 }
			pose[lado .. "LowerArm"] = { 42, 0, 0 }
		end
	else -- a canga: mãos na travessa, ao lado dos ombros
		for _, lado in { "Right", "Left" } do
			local s = if lado == "Right" then 1 else -1
			pose[lado .. "UpperArm"] = { -18, 0, s * 58 }
			pose[lado .. "LowerArm"] = { 128, 0, 0 }
		end
	end
	if caido <= 0 then
		return pose, 0.12
	end
	local joelho: Juntas.Pose = { LowerTorso = { -14, 0, 0 }, UpperTorso = { -26, 0, 3 * math.sin(agora * 5) }, Head = { -8, 0, 0 },
		RightUpperArm = pose.RightUpperArm, LeftUpperArm = pose.LeftUpperArm, RightLowerArm = pose.RightLowerArm, LeftLowerArm = pose.LeftLowerArm,
		RightUpperLeg = { 96, 0, 6 }, RightLowerLeg = { -92, 0, 0 }, LeftUpperLeg = { 6, 0, -4 }, LeftLowerLeg = { -98, 0, 0 }, LeftFoot = { -30, 0, 0 } }
	return Juntas.misturar(pose, joelho, caido), 0.12 + 0.95 * caido
end

local function numero(i: Instance, nome: string, padrao: number): number
	local v = i:GetAttribute(nome)
	return if typeof(v) == "number" then v else padrao
end

local function soltar(player: Player)
	local e = estados[player]
	if e then
		estados[player] = nil
		if e.personagem.Parent then
			Juntas.soltar(e.juntas)
		end
	end
end
Players.PlayerRemoving:Connect(soltar)

RunService.PreSimulation:Connect(function(dt: number)
	local agora = os.clock()
	for _, player in Players:GetPlayers() do
		local personagem = player.Character
		local marcha = player:GetAttribute("Marcha")
		local posando = player:GetAttribute("Competindo") == "Fisiculturismo" and personagem ~= nil
		local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
		posando = posando and raiz ~= nil and (raiz :: BasePart).Anchored
		if not personagem or not raiz or not raiz:IsA("BasePart") or (typeof(marcha) ~= "string" and not posando) then
			soltar(player)
			continue
		end
		local e = estados[player]
		if not e or e.personagem ~= personagem then
			e = { personagem = personagem, juntas = Juntas.de(personagem), dist = 0, fase = 0, caido = 0, pose = PARADO, de = PARADO, qual = "", mudou = agora, marchando = false }
			estados[player] = e
		end
		local escala = personagem:GetScale()
		if typeof(marcha) == "string" then
			local percurso, raia = marcha:match("^(%a+):(%d+)$")
			local humanoid = personagem:FindFirstChildOfClass("Humanoid")
			if percurso and humanoid then
				local alvo = numero(player, "MarchaDist", 0)
				if not e.marchando or math.abs(alvo - e.dist) > 12 then
					e.dist, e.marchando = alvo, true
				end
				e.dist += (alvo - e.dist) * (1 - math.exp(-dt * 9))
				e.fase += (numero(player, "MarchaPassos", 0) - e.fase) * (1 - math.exp(-dt * 9))
				local quer = if player:GetAttribute("MarchaCaido") then 1 else 0
				e.caido += (quer - e.caido) * (1 - math.exp(-dt * 7))
				local cansado = 1 - math.clamp(numero(player, "MarchaFolego", 100) / 60, 0, 1)
				local pose, desce = posePasso(e.fase, percurso ~= "pista", cansado, if e.caido < 0.02 then 0 else e.caido, agora)
				raiz.CFrame = Caminho.caminho(percurso, tonumber(raia) :: number, e.dist) * CFrame.new(0, humanoid.HipHeight + raiz.Size.Y / 2 + 0.05, 0)
				Juntas.aplicar(e.juntas, pose, desce * escala)
			end
		else
			local id = personagem:GetAttribute("Pose")
			local qual = if typeof(id) == "string" and POSES[id] then id else ""
			if qual ~= e.qual then
				e.qual, e.de, e.mudou = qual, e.pose, agora
			end
			local alvo = POSES[qual] or PARADO
			local t = (agora - e.mudou) / TROCA
			e.pose = if t >= 1 then alvo else Juntas.misturarQuadros(e.de, alvo, andamento(t))
			if t < 1 then -- os braços dão a volta por fora do tronco em vez de cortar caminho por dentro dele
				local arco = math.sin(math.pi * math.clamp((t - 0.1) / 0.85, 0, 1))
				e.pose.RightUpperArm = G(12 * arco, 0, 20 * arco) * (e.pose.RightUpperArm or CFrame.identity)
				e.pose.LeftUpperArm = G(12 * arco, 0, -20 * arco) * (e.pose.LeftUpperArm or CFrame.identity)
			end
			-- contração: respira fundo e segura a pose com um pulso leve
			local pose = table.clone(e.pose)
			pose.UpperTorso = (pose.UpperTorso or CFrame.identity) * G(1.2 * math.sin(agora * 2.2), 0, 0)
			Juntas.aplicarQuadros(e.juntas, pose, Juntas.apoio(pose) * escala)
		end
	end
end)
