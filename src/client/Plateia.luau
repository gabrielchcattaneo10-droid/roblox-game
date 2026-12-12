--!strict
-- PLATEIA DO COLISEU (só na tela de cada jogador: não pesa no servidor nem na rede). Torcedores sentados nos
-- degraus (src/shared/ColiseuForma.luau diz onde), pulando e balançando os braços; confete colorido caindo da
-- arquibancada e o som da torcida. O ânimo (0 a 1) manda em tudo: pulo, braços, confete e volume.
-- Usado por src/client/evento.client.luau: montar (na tela de carregamento), animo, explosao, desmontar.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Forma = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ColiseuForma"))

local Plateia = {}

local MAXIMO = 900 -- torcedores (4 peças cada)
local CONFETES = 360
local SOM_TORCIDA = "rbxassetid://9112779173" -- multidão enorme vibrando, em loop (ProSoundEffects)
local SOM_VIBRA = "rbxassetid://132079977802654" -- grito de vitória da plateia
local SOM_EXPLOSAO = "rbxassetid://9114360647" -- multidão de homens gritando (o GO)

local TUNICAS = {
	Color3.fromRGB(236, 230, 214), Color3.fromRGB(226, 214, 186), Color3.fromRGB(170, 46, 38), Color3.fromRGB(60, 90, 150),
	Color3.fromRGB(196, 150, 60), Color3.fromRGB(90, 120, 70), Color3.fromRGB(120, 60, 110), Color3.fromRGB(210, 120, 60),
}
local PELES = { Color3.fromRGB(255, 214, 180), Color3.fromRGB(226, 178, 136), Color3.fromRGB(176, 120, 82), Color3.fromRGB(120, 80, 52) }
local CORES_CONFETE = {
	Color3.fromRGB(255, 70, 70), Color3.fromRGB(255, 210, 60), Color3.fromRGB(80, 200, 255), Color3.fromRGB(110, 230, 110),
	Color3.fromRGB(255, 120, 220), Color3.fromRGB(255, 160, 40), Color3.fromRGB(255, 255, 255),
}

type Torcedor = { base: CFrame, fase: number, ritmo: number, braco: number, empolgado: number }
type Confete = { parte: BasePart, pos: Vector3, vel: Vector3, giro: Vector3, ang: Vector3, vida: number }

local pasta: Model? = nil
local torcedores: { Torcedor } = {}
local pecas: { BasePart } = {} -- 4 por torcedor, na ordem: corpo, cabeça, braço direito, braço esquerdo
local cframes: { CFrame } = {}
local confetes: { Confete } = {}
local livres: { Confete } = {}
local animo, alvo = 0.3, 0.3
local conexao: RBXScriptConnection? = nil
local audio: { [string]: AudioPlayer } = {}
local LONGE = CFrame.new(0, -2000, 0)

local function nova(classe: string, props: { [string]: any }, pai: Instance?): any
	local i = Instance.new(classe)
	for k, v in props do
		(i :: any)[k] = v
	end
	if pai then
		i.Parent = pai
	end
	return i
end

local function parte(pai: Instance, tamanho: Vector3, cor: Color3, forma: Enum.PartType?): BasePart
	local p = nova("Part", {
		Size = tamanho, Color = cor, Material = Enum.Material.SmoothPlastic, Anchored = true, CanCollide = false, CanQuery = false,
		CanTouch = false, CastShadow = false, TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth,
	}, pai)
	if forma then
		p.Shape = forma
	end
	return p
end

-- todos os lugares de sentar: segmento, degrau, posição ao longo dele
local function lugares(rng: Random): { CFrame }
	local lista = {}
	for i = 1, Forma.N do
		for k = 0, Forma.DEGRAUS - 1 do
			if k >= Forma.DEGRAUS - Forma.desabados(i) or (Forma.camarote(i) and k < Forma.DEGRAUS_CAMAROTE) then
				continue
			end
			local d1, topo = Forma.degrau(k)
			local ref, comprimento = Forma.referencia(i, d1, d1 + Forma.FUNDO)
			local n = math.floor(comprimento / 2.3)
			for j = 1, n do
				local x = -comprimento / 2 + (j - 0.5) * comprimento / n
				if Forma.escada(i) and math.abs(x) < 1.8 then
					continue -- a escadaria fica livre
				end
				-- mais gente embaixo (perto da areia) que em cima
				local chance = if k < 8 then 0.34 elseif k < 16 then 0.2 else 0.14
				if rng:NextNumber() < chance then
					table.insert(lista, ref * CFrame.new(x + rng:NextNumber(-0.3, 0.3), topo, -0.35))
				end
			end
		end
	end
	return lista
end

-- monta a plateia aos poucos (chama progresso de 0 a 1); devolve quando terminar
function Plateia.montar(progresso: (number) -> ())
	if pasta then
		progresso(1)
		return
	end
	local rng = Random.new(42)
	local m = Instance.new("Model")
	m.Name = "PlateiaLocal"
	local todos = lugares(rng)
	-- sorteia no máximo MAXIMO
	for i = #todos, 2, -1 do
		local j = rng:NextInteger(1, i)
		todos[i], todos[j] = todos[j], todos[i]
	end
	local total = math.min(#todos, MAXIMO)
	table.clear(torcedores)
	table.clear(pecas)
	for i = 1, total do
		local tunica = TUNICAS[rng:NextInteger(1, #TUNICAS)]
		local pele = PELES[rng:NextInteger(1, #PELES)]
		table.insert(pecas, parte(m, Vector3.new(1.3, 1.5, 0.8), tunica))
		table.insert(pecas, parte(m, Vector3.one, pele, Enum.PartType.Ball))
		table.insert(pecas, parte(m, Vector3.new(0.38, 1.25, 0.38), pele))
		table.insert(pecas, parte(m, Vector3.new(0.38, 1.25, 0.38), pele))
		table.insert(torcedores, { base = todos[i], fase = rng:NextNumber(0, math.pi * 2), ritmo = rng:NextNumber(5, 9), braco = rng:NextNumber(0.6, 1), empolgado = rng:NextNumber(0.5, 1) })
		if i % 120 == 0 then
			progresso(i / total * 0.8)
			task.wait()
		end
	end
	-- confete
	for _ = 1, CONFETES do
		local c: Confete = { parte = parte(m, Vector3.new(0.34, 0.03, 0.22), CORES_CONFETE[rng:NextInteger(1, #CORES_CONFETE)]), pos = Vector3.zero, vel = Vector3.zero, giro = Vector3.zero, ang = Vector3.zero, vida = 0 }
		c.parte.Material = Enum.Material.Neon
		c.parte.CFrame = LONGE
		table.insert(livres, c)
	end
	table.clear(cframes)
	for _ = 1, #pecas do
		table.insert(cframes, CFrame.identity)
	end
	m.Parent = Workspace
	pasta = m
	-- sons
	local saida = nova("AudioDeviceOutput", {}, m)
	for nome, id in { torcida = SOM_TORCIDA, vibra = SOM_VIBRA, explosao = SOM_EXPLOSAO } do
		local a = nova("AudioPlayer", { Name = nome, Asset = id, Volume = 0, Looping = nome == "torcida" }, m)
		nova("Wire", { SourceInstance = a, TargetInstance = saida }, m)
		audio[nome] = a
	end
	audio.torcida:Play()
	progresso(1)
	Plateia.ligar()
end

-- solta um confete de um torcedor qualquer, voando para a arena
local function soltarConfete(rng: Random)
	local c = table.remove(livres)
	if not c or #torcedores == 0 then
		return
	end
	local t = torcedores[rng:NextInteger(1, #torcedores)]
	local base = t.base
	c.pos = (base * CFrame.new(rng:NextNumber(-0.5, 0.5), 3.2, 0)).Position
	c.vel = base.LookVector * -rng:NextNumber(2, 7) + Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(6, 12), rng:NextNumber(-2, 2))
	c.giro = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
	c.ang = Vector3.new(rng:NextNumber(0, 6), rng:NextNumber(0, 6), rng:NextNumber(0, 6))
	c.vida = rng:NextNumber(3.5, 6)
	table.insert(confetes, c)
end

local rngConfete = Random.new()
local acumulado = 0
local relogio = 0
local listaPartes: { BasePart } = {}
local listaCFrames: { CFrame } = {}

local function quadro(dt: number)
	relogio += dt
	animo += (alvo - animo) * math.min(1, dt * 2.5)
	alvo += (0.45 - alvo) * math.min(1, dt * 0.25) -- o grito passa e volta para o normal
	-- torcedores: pulam (sentam e levantam) e balançam os braços; mais forte com mais ânimo
	local pulo = 0.15 + animo * 0.9
	for i, t in torcedores do
		local e = math.clamp(animo * 1.3 * t.empolgado, 0, 1)
		local onda = math.sin(relogio * t.ritmo + t.fase)
		local sobe = math.max(0, onda) * pulo * t.empolgado
		local corpo = t.base * CFrame.new(0, 0.85 + sobe, 0)
		local braco = math.rad(40 + 130 * e * t.braco + 25 * onda * e)
		local j = (i - 1) * 4
		cframes[j + 1] = corpo
		cframes[j + 2] = corpo * CFrame.new(0, 1.25, 0)
		cframes[j + 3] = corpo * CFrame.new(0.84, 0.6, 0) * CFrame.Angles(0, 0, braco) * CFrame.new(0, -0.55, 0)
		cframes[j + 4] = corpo * CFrame.new(-0.84, 0.6, 0) * CFrame.Angles(0, 0, -braco) * CFrame.new(0, -0.55, 0)
	end
	-- confete: cai devagar balançando (o ar segura o papel)
	acumulado += dt * (4 + 40 * animo * animo)
	while acumulado >= 1 do
		acumulado -= 1
		soltarConfete(rngConfete)
	end
	table.clear(listaPartes)
	table.clear(listaCFrames)
	for i = #confetes, 1, -1 do
		local c = confetes[i]
		c.vida -= dt
		if c.vida <= 0 then
			c.parte.CFrame = LONGE
			table.remove(confetes, i)
			table.insert(livres, c)
			continue
		end
		c.vel = c.vel * (1 - math.min(1, dt * 1.6)) + Vector3.new(math.sin(relogio * 3 + i) * 0.6, -9, 0) * dt
		c.pos += c.vel * dt
		c.ang += c.giro * dt
		table.insert(listaPartes, c.parte)
		table.insert(listaCFrames, CFrame.new(c.pos) * CFrame.Angles(c.ang.X, c.ang.Y, c.ang.Z))
	end
	Workspace:BulkMoveTo(pecas, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	if #listaPartes > 0 then
		Workspace:BulkMoveTo(listaPartes, listaCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local torcida = audio.torcida
	if torcida then
		torcida.Volume = 0.35 + animo * 0.9
	end
end

function Plateia.ligar()
	if conexao then
		return
	end
	conexao = RunService.PreRender:Connect(quadro)
end

-- ânimo de base (0 a 1): esperando, contagem, partida...
function Plateia.animo(valor: number)
	alvo = math.max(alvo, valor)
end

-- a plateia explode: confete, ânimo no máximo e o grito
function Plateia.explosao(qual: "go" | "vibra", forca: number?)
	if not pasta then
		return
	end
	alvo = 1
	animo = math.max(animo, 0.8)
	for _ = 1, math.floor(70 * (forca or 1)) do
		soltarConfete(rngConfete)
	end
	local a = audio[if qual == "go" then "explosao" else "vibra"]
	if a then
		a.Volume = if qual == "go" then 1.6 else 1.1
		a.TimePosition = 0
		a:Play()
	end
end

function Plateia.desmontar()
	if conexao then
		conexao:Disconnect()
		conexao = nil
	end
	if pasta then
		pasta:Destroy()
		pasta = nil
	end
	table.clear(torcedores)
	table.clear(pecas)
	table.clear(cframes)
	table.clear(confetes)
	table.clear(livres)
	table.clear(audio)
	animo, alvo = 0.3, 0.3
end

function Plateia.montada(): boolean
	return pasta ~= nil
end

return Plateia
