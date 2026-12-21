--!strict
-- CUTSCENE de abertura do evento "Espada na Areia" (roda na fase "preparar"; quem chama é src/client/evento.client.luau).
-- O tempo vem da hora do servidor (t = segundos desde o começo da fase), então todos veem o mesmo momento.
--
--   0,0  A LUZ DIVINA  uma coluna de luz dourada desce do céu sobre a espada (coro); lá atrás ele vem vindo
--   3,0  A CHEGADA     câmera baixa acompanhando os passos pesados: cada pisada levanta areia e treme a câmera
--   7,0  a pausa       parado diante da espada, o coração batendo
--   7,7  O CONTATO     agacha, a mão direita... pausa... a esquerda: a luz explode
--  10,2  O CÉU         a câmera sobe para o céu, que se fecha de nuvens escuras; a luz divina some, o vento levanta areia
--  12,8  O TROVÃO      raios caindo na arena, clarões, trovões, a câmera dá a volta nele
--  15,4  O DESAFIO     a câmera vai para a frente, longe (o corpo inteiro e a espada erguida cabem), e fica fixa
--
-- Tudo é contínuo no tempo (quem chega atrasado entra no ponto certo). Animação: só a pose (Transform das juntas)
-- e o deslocamento do corpo pela junta da raiz; a posição de verdade (servidor, ancorada no lugar) não muda.
-- Câmera, céu, luz e efeitos só existem na tela de cada um (foco nele mesmo).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Cutscene = {}

-- ------------------------------------------------------------------ linha do tempo (segundos)
local T = {
	LUZ = 3.0, -- fim do plano da luz divina
	ANDAR = 7.0, -- fim da caminhada
	AGACHAR = 7.7, -- começa a agachar
	MAO_D = 9.1, -- a mão direita encosta na espada
	MAO_E_COMECA = 9.45, -- pausa dramática antes da esquerda
	MAO_E = 10.2, -- a esquerda encosta: a luz explode e o céu começa a fechar
	TROVAO = 12.8, -- o primeiro raio
	FRONTAL = 15.4, -- começa a ir para a câmera fixa da frente
	FIM = 16.8, -- câmera fixa (a partir daqui até o fim da partida)
}
Cutscene.T = T
Cutscene.ATRAS = 14 -- de quantos studs atrás ele vem andando
-- agachado, o corpo vai este tanto para a frente (para as mãos alcançarem a guarda da espada cravada); a pose de
-- puxar do evento usa o mesmo valor
Cutscene.AVANCA = 0.5

local SOM = {
	coro = "rbxassetid://9039597964", -- coro celestial (APM): a luz divina
	passo = "rbxassetid://98912102275037", -- pisada na areia
	baque = "rbxassetid://9114036511", -- baque grave (Pro Sound Effects): o peso de cada pisada
	coracao = "rbxassetid://87430075536142", -- batidas de coração com tambor (APM)
	impacto = "rbxassetid://1835337001", -- boom grave (APM): a primeira mão
	golpe = "rbxassetid://9048829865", -- golpe final cinematográfico (APM): a segunda mão
	ronco = "rbxassetid://9113169432", -- estrondos graves ao longe (Pro Sound Effects): o céu fechando
	trovao = "rbxassetid://9126099928", -- trovão com estalos (Pro Sound Effects)
	trovao2 = "rbxassetid://9120021539", -- trovão retumbando (Pro Sound Effects)
}
Cutscene.SONS = SOM

local function suave(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function entre(t: number, a: number, b: number): number
	return suave((t - a) / (b - a))
end

-- ------------------------------------------------------------------ pose
export type Pose = {
	atras: number, -- quanto o corpo está atrás do lugar (studs)
	balanco: number, -- sobe e desce do passo (studs)
	agacha: number, -- graus
	inclina: number,
	abre: number,
	cabeca: number, -- graus (- = olhando para baixo)
	coxa: { number }, -- [1] direita, [2] esquerda (graus, + = para a frente)
	joelho: { number },
	braco: { number },
	dentro: { number },
	cotovelo: { number },
}

local PASSO = 1.5 -- studs por passo
local function progressoAndar(t: number): number
	local u = math.clamp(t / T.ANDAR, 0, 1)
	return 1 - (1 - u) ^ 1.6 -- chega devagar
end

-- fase do passo (radianos: cada pi é uma pisada)
local function fasePasso(t: number): number
	return progressoAndar(t) * Cutscene.ATRAS / PASSO * math.pi
end

-- a pose da cutscene no tempo t, ou nil quando ela já acabou (aí vale a pose normal do evento: agachado com as
-- duas mãos na guarda). A pose final daqui é igual à de lá, para não dar tranco.
-- Valores finais: agacha 44, inclina -30, braço 50, dentro 42, cotovelo 14, pernas abertas 9, cabeça 0 (evento.client).
function Cutscene.pose(t: number): Pose?
	if t >= T.MAO_E + 0.05 then
		return nil
	end
	local u = math.clamp(t / T.ANDAR, 0, 1)
	local amp = 1 - suave((u - 0.85) / 0.15) -- os pés se juntam no fim
	local fi = fasePasso(t)
	local s = math.sin(fi)
	local c = math.cos(fi)
	local respira = math.sin(t * 2.2) * 1.2
	local desce = entre(t, T.AGACHAR, T.AGACHAR + 1.3)
	local direita = entre(t, T.AGACHAR + 0.5, T.MAO_D)
	local esquerda = entre(t, T.MAO_E_COMECA, T.MAO_E)
	local function braco(mao: number, balanco: number): (number, number, number)
		return 4 + balanco * (1 - mao) + 46 * mao, 6 + 36 * mao, 12 + 2 * mao
	end
	-- passo pesado: braços balançando forte, o corpo afunda na pisada
	local bd, dd, cd = braco(direita, -22 * s * amp)
	local be, de, ce = braco(esquerda, 22 * s * amp)
	return {
		atras = Cutscene.ATRAS * (1 - progressoAndar(t)) - Cutscene.AVANCA * desce,
		balanco = 0.16 * (math.abs(c) - 1) * amp,
		agacha = 44 * desce,
		inclina = -4 * amp + respira * (1 - desce) - 26 * desce,
		abre = 9 * desce,
		cabeca = -18 * entre(t, T.ANDAR - 0.4, T.ANDAR + 0.4) * (1 - entre(t, T.MAO_E_COMECA, T.MAO_E)),
		coxa = { 28 * s * amp, -28 * s * amp },
		joelho = { 34 * math.max(0, c) * amp, 34 * math.max(0, -c) * amp },
		braco = { bd, be },
		dentro = { dd, de },
		cotovelo = { cd, ce },
	}
end

-- a espada fica cravada até a segunda mão encostar; depois vai para as mãos (0 = cravada, 1 = nas mãos)
function Cutscene.espadaNasMaos(t: number): number
	return entre(t, T.MAO_E, T.MAO_E + 0.4)
end

-- ------------------------------------------------------------------ câmera, efeitos e som (só o jogador local)
local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

type Lugar = { raiz: CFrame, pe: Vector3 }
local lugar: Lugar? = nil
local ativa = false -- câmera da cutscene ligada (vai até o fim da partida)
local tempoAtual = 0
local tremor = 0
local clarao = 0 -- brilho do raio na correção de cor (some sozinho)
local fovAntes = 70
local efeitos: { Instance } = {}
local disparados: { [string]: boolean } = {}
local ultimoPasso = 0
local abertura, aberturaAlvo = 0, 0 -- o quadro fixo abre quando ele ergue a espada (0 a 1)
local interfaceEscondida: ScreenGui? = nil

-- o que a cutscene mexe no céu e na luz (só nesta tela) e os valores de antes, para devolver no fim
type Ceu = {
	cor: ColorCorrectionEffect,
	nuvens: Clouds,
	ar: Atmosphere?,
	arAntes: { Density: number, Haze: number, Color: Color3, Decay: Color3 }?,
	exposicaoAntes: number,
	luzColuna: { Beam },
	luzForte: SpotLight,
	brilhoEspada: PointLight,
	poeiraLuz: ParticleEmitter,
	raiosSol: { Beam },
	poeiraPe: ParticleEmitter,
	chutePe: ParticleEmitter,
	pePart: BasePart,
	vento: ParticleEmitter,
	nuvemCeu: ParticleEmitter,
	faiscas: ParticleEmitter,
}
local ceu: Ceu? = nil

-- tela: faixas pretas de cinema, o flash e o título
local tela = Instance.new("ScreenGui")
tela.Name = "Cutscene"
tela.IgnoreGuiInset = true
tela.ResetOnSpawn = false
tela.DisplayOrder = 4 -- embaixo do painel do evento (5), que mostra a contagem
tela.Enabled = false
tela.Parent = player:WaitForChild("PlayerGui")
local function faixa(cima: boolean): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0, if cima then 1 else 0)
	f.Size = UDim2.fromScale(1, 0.12)
	f.Position = UDim2.fromScale(0, if cima then 0 else 1)
	f.Parent = tela
	return f
end
local faixaCima, faixaBaixo = faixa(true), faixa(false)
local flash = Instance.new("Frame")
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundColor3 = Color3.fromRGB(235, 228, 255)
flash.BackgroundTransparency = 1
flash.BorderSizePixel = 0
flash.Parent = tela
local titulo = Instance.new("TextLabel")
titulo.AnchorPoint = Vector2.new(0.5, 1)
titulo.Position = UDim2.fromScale(0.5, 0.86)
titulo.Size = UDim2.fromScale(0.8, 0.09)
titulo.BackgroundTransparency = 1
titulo.Text = "ESPADA NA AREIA"
titulo.TextScaled = true
titulo.FontFace = Font.fromName("Garamond", Enum.FontWeight.Bold)
titulo.TextColor3 = Color3.fromRGB(240, 200, 110)
titulo.TextTransparency = 1
titulo.Parent = tela
local tracoTitulo = Instance.new("UIStroke")
tracoTitulo.Thickness = 2
tracoTitulo.Color = Color3.fromRGB(40, 22, 10)
tracoTitulo.Transparency = 1
tracoTitulo.Parent = titulo
local subtitulo = titulo:Clone()
subtitulo.Text = "Só os fortes a tiram da areia"
subtitulo.Position = UDim2.fromScale(0.5, 0.92)
subtitulo.Size = UDim2.fromScale(0.6, 0.04)
subtitulo.TextColor3 = Color3.fromRGB(245, 236, 220)
subtitulo.Parent = tela

-- sons (API de áudio, 2D na tela)
local saida = Instance.new("AudioDeviceOutput")
saida.Parent = tela
local sons: { [string]: AudioPlayer } = {}
for nome, id in SOM do
	local a = Instance.new("AudioPlayer")
	a.Asset = id
	a.Parent = tela
	local fio = Instance.new("Wire")
	fio.SourceInstance = a
	fio.TargetInstance = saida
	fio.Parent = a
	sons[nome] = a
end
function Cutscene.audios(): { Instance }
	local lista = {}
	for _, a in sons do
		table.insert(lista, a)
	end
	return lista
end
local function tocar(nome: string, volume: number, ate: number?)
	local a = sons[nome]
	if a then
		a.Volume = volume
		a.TimePosition = 0
		a:Play()
		if ate then
			-- só o começo (o baque tem vários golpes seguidos)
			task.delay(ate, function()
				a:Stop()
			end)
		end
	end
end
local function sumirSom(nome: string, duracao: number)
	local a = sons[nome]
	if a and a.IsPlaying then
		local tw = TweenService:Create(a, TweenInfo.new(duracao), { Volume = 0 })
		tw:Play()
		tw.Completed:Connect(function()
			a:Stop()
		end)
	end
end

local function guardar(i: Instance): any
	table.insert(efeitos, i)
	return i
end

local function parteInvisivel(cf: CFrame, tamanho: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = tamanho
	p.CFrame = cf
	p.Parent = Workspace
	return guardar(p)
end

local FUMACA = "rbxasset://textures/particles/smoke_main.dds"
local BRILHO = "rbxasset://textures/particles/sparkles_main.dds"
local function emissor(pai: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = FUMACA
	e.Color = ColorSequence.new(Color3.fromRGB(222, 190, 140))
	e.Rate = 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = pai
	return e
end

local function feixe(de: Vector3, ate: Vector3, largura0: number, largura1: number, cor: Color3): Beam
	local a = parteInvisivel(CFrame.new(de), Vector3.one)
	local b = parteInvisivel(CFrame.new(ate), Vector3.one)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = a, b
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Color = ColorSequence.new(cor)
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = largura0, largura1
	beam.Segments = 12 -- a transparência varia ao longo do feixe (com 1 segmento só as pontas valem)
	beam.Transparency = NumberSequence.new(1)
	beam.Parent = a
	return beam
end

local function criarCeu(l: Lugar): Ceu
	local chao = Vector3.new(l.raiz.Position.X, l.pe.Y, l.raiz.Position.Z)
	local guarda = l.pe + Vector3.new(0, 2.2, 0)
	-- pisadas: um puff grande e areia chutada para trás
	local pePart = parteInvisivel(CFrame.new(chao), Vector3.new(0.6, 0.2, 0.6))
	local poeiraPe = emissor(pePart, {
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 4.5) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.6, 0.5), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1, 1.8), Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(85, 85),
		Acceleration = Vector3.new(0, -2, 0), Drag = 3, EmissionDirection = Enum.NormalId.Top,
	})
	local chutePe = emissor(pePart, {
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.1) }),
		Color = ColorSequence.new(Color3.fromRGB(196, 160, 108)), Transparency = NumberSequence.new(0.05),
		Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(6, 11), SpreadAngle = Vector2.new(40, 40),
		Acceleration = Vector3.new(0, -40, 0), EmissionDirection = Enum.NormalId.Top,
	})
	-- vento de tempestade: areia correndo pela arena em volta dele
	local anel = parteInvisivel(CFrame.new(chao + (l.pe - chao) * 0.4 + Vector3.new(0, 0.5, 0)), Vector3.new(30, 1, 30))
	local vento = emissor(anel, {
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 6) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(2, 3.5), Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(60, 60),
		Acceleration = Vector3.new(9, 1.5, 4), Drag = 0.3, EmissionDirection = Enum.NormalId.Top,
	})
	-- nuvens de tempestade enchendo o céu em cima da arena (as Clouds do Roblox quase somem no escuro)
	local nuvemCeu = emissor(parteInvisivel(CFrame.new(l.pe + Vector3.new(0, 55, 0)), Vector3.new(200, 1, 200)), {
		Color = ColorSequence.new(Color3.fromRGB(176, 166, 200), Color3.fromRGB(120, 110, 150)), LightInfluence = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 40), NumberSequenceKeypoint.new(1, 65) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.25), NumberSequenceKeypoint.new(0.85, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(9, 13), Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(1.5, 0, 0.6), RotSpeed = NumberRange.new(-6, 6), EmissionDirection = Enum.NormalId.Top,
	})
	local faiscas = emissor(parteInvisivel(CFrame.new(guarda), Vector3.new(0.4, 0.4, 0.4)), {
		Texture = BRILHO, Color = ColorSequence.new(Color3.fromRGB(255, 236, 160)),
		LightEmission = 1, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0), Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(4, 10), SpreadAngle = Vector2.new(180, 180),
	})
	-- a luz divina: duas colunas (larga e suave, fina e forte), um holofote de cima e o pó de luz caindo
	local topo = l.pe + Vector3.new(0, 110, 0)
	local base = l.pe + Vector3.new(0, 0.3, 0)
	local luzColuna = {
		feixe(topo, base, 16, 6, Color3.fromRGB(255, 226, 150)),
		feixe(topo, base, 6, 2.6, Color3.fromRGB(255, 244, 210)),
	}
	local holofote = parteInvisivel(CFrame.lookAt(l.pe + Vector3.new(0, 26, 0), l.pe), Vector3.one)
	local luzForte = Instance.new("SpotLight")
	luzForte.Face = Enum.NormalId.Front
	luzForte.Angle = 12
	luzForte.Range = 40
	luzForte.Color = Color3.fromRGB(255, 222, 160)
	luzForte.Brightness = 0
	luzForte.Shadows = true
	luzForte.Parent = holofote
	local brilhoEspada = Instance.new("PointLight")
	brilhoEspada.Color = Color3.fromRGB(255, 214, 140)
	brilhoEspada.Range = 7
	brilhoEspada.Brightness = 0
	brilhoEspada.Parent = parteInvisivel(CFrame.new(guarda + Vector3.new(0, 0.5, 0)), Vector3.one)
	local poeiraLuz = emissor(parteInvisivel(CFrame.new(l.pe + Vector3.new(0, 16, 0)), Vector3.new(4, 0.2, 4)), {
		Texture = BRILHO, Color = ColorSequence.new(Color3.fromRGB(255, 234, 170)), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.1), Lifetime = NumberRange.new(2.5, 3.5), Speed = NumberRange.new(3.5, 5),
		SpreadAngle = Vector2.new(6, 6), EmissionDirection = Enum.NormalId.Bottom, RotSpeed = NumberRange.new(-90, 90),
	})
	-- os raios de sol do desafio, em volta dele
	local raiosSol = {}
	local rng = Random.new(7)
	local centro = chao:Lerp(l.pe, 0.5)
	for k = 1, 6 do
		local a = k / 6 * math.pi * 2
		local b = feixe(centro + Vector3.new(math.cos(a) * 9 + rng:NextNumber(-3, 3), 70, math.sin(a) * 9 + rng:NextNumber(-3, 3)),
			centro + Vector3.new(math.cos(a) * 2.5, 0, math.sin(a) * 2.5), 7, 3, Color3.fromRGB(255, 226, 150))
		b:SetAttribute("Alvo", 0.8 + rng:NextNumber(0, 0.1))
		table.insert(raiosSol, b)
	end
	-- céu: correção de cor, nuvens, ar e exposição (tudo local)
	local cor = guardar(Instance.new("ColorCorrectionEffect")) :: ColorCorrectionEffect
	cor.Name = "CutsceneCor"
	cor.Parent = Lighting
	local nuvens = guardar(Instance.new("Clouds")) :: Clouds
	nuvens.Name = "CutsceneNuvens"
	nuvens.Cover = 0
	nuvens.Density = 0
	nuvens.Parent = Workspace.Terrain
	-- as nuvens de sempre (src/server/Atmosfera.luau) saem de cena: só um Clouds vale por vez
	local nuvensMapa = Workspace.Terrain:FindFirstChild("NuvensOlimpo") :: Clouds?
	if nuvensMapa then
		nuvensMapa.Enabled = false
	end
	local ar = Lighting:FindFirstChildOfClass("Atmosphere")
	return {
		cor = cor,
		nuvens = nuvens,
		ar = ar,
		arAntes = if ar then { Density = ar.Density, Haze = ar.Haze, Color = ar.Color, Decay = ar.Decay } else nil,
		exposicaoAntes = Lighting.ExposureCompensation,
		luzColuna = luzColuna,
		luzForte = luzForte,
		brilhoEspada = brilhoEspada,
		poeiraLuz = poeiraLuz,
		raiosSol = raiosSol,
		poeiraPe = poeiraPe,
		chutePe = chutePe,
		pePart = pePart,
		vento = vento,
		nuvemCeu = nuvemCeu,
		faiscas = faiscas,
	}
end

-- raio: zigue-zague de neon do céu até a areia, aceso por um instante (piscando), com a areia explodindo embaixo
local function raio(alvo: Vector3, rng: Random)
	local partes: { BasePart } = {}
	local topo = alvo + Vector3.new(rng:NextNumber(-25, 25), 160, rng:NextNumber(-25, 25))
	local function galho(de: Vector3, ate: Vector3, grossura: number, n: number)
		local anterior = de
		for k = 1, n do
			local p = de:Lerp(ate, k / n)
			if k < n then
				p += Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * (ate - de).Magnitude / n * 0.6
			end
			local seg = Instance.new("Part")
			seg.Anchored, seg.CanCollide, seg.CanQuery, seg.CanTouch, seg.CastShadow = true, false, false, false, false
			seg.Material = Enum.Material.Neon
			seg.Color = Color3.fromRGB(205, 180, 255)
			seg.Size = Vector3.new(grossura, grossura, (p - anterior).Magnitude + grossura)
			seg.CFrame = CFrame.lookAt((anterior + p) / 2, p)
			seg.Parent = Workspace
			table.insert(partes, seg)
			if (k == math.floor(n / 2) or k == math.floor(n / 3)) and grossura > 0.5 then
				galho(p, p + Vector3.new(rng:NextNumber(-35, 35), -rng:NextNumber(25, 55), rng:NextNumber(-35, 35)), grossura * 0.45, 6)
			end
			anterior = p
		end
	end
	galho(topo, alvo, 1.5, 14)
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(200, 180, 255)
	luz.Range = 60
	luz.Brightness = 8
	luz.Parent = partes[#partes]
	-- a areia explode onde ele cai
	local chao = parteInvisivel(CFrame.new(alvo), Vector3.new(2, 0.2, 2))
	emissor(chao, {
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 10) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(14, 26), SpreadAngle = Vector2.new(70, 70),
		Acceleration = Vector3.new(0, -14, 0), Drag = 2, EmissionDirection = Enum.NormalId.Top,
	}):Emit(45)
	emissor(chao, {
		Texture = BRILHO, Color = ColorSequence.new(Color3.fromRGB(220, 200, 255)), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) }), Transparency = NumberSequence.new(0),
		Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(20, 40), SpreadAngle = Vector2.new(90, 90), EmissionDirection = Enum.NormalId.Top,
	}):Emit(40)
	task.spawn(function()
		for _, aceso in { true, false, true, false, true } do
			for _, p in partes do
				p.Transparency = if aceso then 0 else 1
			end
			luz.Enabled = aceso
			task.wait(if aceso then 0.06 else 0.05)
		end
		task.wait(0.12)
		for _, p in partes do
			p:Destroy()
		end
	end)
end

local function piscar(forca: number)
	flash.BackgroundTransparency = 1 - forca
	TweenService:Create(flash, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	clarao = math.max(clarao, forca)
end

local function mostrarTitulo(mostrar: boolean)
	local alvo = if mostrar then 0 else 1
	local info = TweenInfo.new(if mostrar then 1.2 else 0.8)
	for _, rotulo in { titulo, subtitulo } do
		TweenService:Create(rotulo, info, { TextTransparency = alvo }):Play()
		local traco = rotulo:FindFirstChildOfClass("UIStroke")
		if traco then
			TweenService:Create(traco, info, { Transparency = if mostrar then 0.3 else 1 }):Play()
		end
	end
end

local function faixas(mostrar: boolean, duracao: number)
	local info = TweenInfo.new(duracao, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	TweenService:Create(faixaCima, info, { Position = UDim2.fromScale(0, if mostrar then 0.12 else 0) }):Play()
	TweenService:Create(faixaBaixo, info, { Position = UDim2.fromScale(0, if mostrar then 0.88 else 1) }):Play()
end

-- eventos que acontecem uma vez em cada momento (sincronizados com a ação)
local function quando(nome: string, t: number, momento: number, fazer: () -> ())
	if t >= momento and not disparados[nome] then
		disparados[nome] = true
		-- quem entrou atrasado não leva todos os efeitos de uma vez: só os do último segundo
		if t - momento < 1 then
			fazer()
		end
	end
end

local BRANCO = Color3.new(1, 1, 1)
local ROXO = Color3.fromRGB(168, 156, 222)
local DOURADO = Color3.fromRGB(255, 232, 196)

-- o estado contínuo do céu e da luz no tempo t (sem tweens: quem entra atrasado já vê certo)
local function ceuNoTempo(t: number, c: Ceu, dt: number)
	-- a luz divina: acende no começo, explode quando a segunda mão encosta e some quando as nuvens fecham
	local explode = math.max(0, 1 - math.abs(t - T.MAO_E) / 0.6)
	local luz = entre(t, 0.2, 1.8) * (1 - entre(t, T.MAO_E + 0.6, T.TROVAO - 0.4)) + explode * 0.8
	for k, b in c.luzColuna do
		local v = 1 - luz * (if k == 1 then 0.22 else 0.45)
		b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, v), NumberSequenceKeypoint.new(0.97, v), NumberSequenceKeypoint.new(1, 1) })
	end
	c.luzForte.Brightness = 4 * luz
	c.brilhoEspada.Brightness = 1.5 * luz
	c.poeiraLuz.Rate = if t < T.MAO_E then 30 * luz else 0
	-- o céu: fecha depois do contato, fica pesado nos raios e abre um pouco no desafio
	local fecha = entre(t, T.MAO_E - 0.3, T.TROVAO - 1)
	local abre = entre(t, T.FRONTAL, T.FIM + 1)
	local tempestade = fecha * (1 - 0.75 * abre)
	c.nuvens.Cover = 0.95 * fecha - 0.35 * abre
	c.nuvens.Density = 0.85 * fecha - 0.3 * abre
	c.nuvens.Color = BRANCO:Lerp(Color3.fromRGB(128, 120, 150), tempestade)
	clarao = math.max(0, clarao - dt * 2.2)
	local dourado = abre
	c.cor.TintColor = BRANCO:Lerp(ROXO, tempestade):Lerp(DOURADO, dourado * 0.8)
	c.cor.Saturation = -0.4 * tempestade + 0.1 * dourado
	c.cor.Contrast = 0.3 * tempestade + 0.12 * dourado
	c.cor.Brightness = -0.12 * tempestade + 0.03 * dourado + 0.45 * clarao
	Lighting.ExposureCompensation = c.exposicaoAntes - 0.55 * tempestade
	local ar, antes = c.ar, c.arAntes
	if ar and antes then
		ar.Density = antes.Density + (0.45 - antes.Density) * tempestade
		ar.Haze = antes.Haze + (2.6 - antes.Haze) * tempestade
		ar.Color = antes.Color:Lerp(Color3.fromRGB(96, 88, 120), tempestade)
		ar.Decay = antes.Decay:Lerp(Color3.fromRGB(60, 52, 80), tempestade)
	end
	c.vento.Rate = 22 * tempestade + 3 * dourado
	-- o céu enchendo: muitas nuvens enquanto fecha, depois só o bastante para manter (e param quando abre)
	c.nuvemCeu.Rate = if fecha > 0 and fecha < 1 then 45 else 8 * tempestade
	-- os raios de sol do desafio acendem devagar
	for _, b in c.raiosSol do
		local alvo = b:GetAttribute("Alvo") :: number
		local v = 1 - (1 - alvo) * entre(t, T.FRONTAL, T.FIM + 0.6)
		b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, v), NumberSequenceKeypoint.new(0.85, v), NumberSequenceKeypoint.new(1, 1) })
	end
end

local function momentos(t: number, l: Lugar, c: Ceu, eventos: { [string]: () -> () })
	local rng = Random.new()
	local centro = Vector3.new(l.raiz.Position.X, l.pe.Y, l.raiz.Position.Z)
	quando("coro", t, 0.1, function()
		tocar("coro", 1.2)
	end)
	quando("titulo", t, 3.4, function()
		mostrarTitulo(true)
	end)
	quando("tituloSai", t, 6.3, function()
		mostrarTitulo(false)
	end)
	quando("coracao", t, T.ANDAR - 0.3, function()
		sumirSom("coro", 1.5)
		tocar("coracao", 1.1)
	end)
	quando("maoD", t, T.MAO_D, function()
		tocar("impacto", 1.2)
		c.faiscas:Emit(30)
		tremor = math.max(tremor, 0.25)
	end)
	quando("maoE", t, T.MAO_E, function()
		sumirSom("coracao", 0.6)
		tocar("golpe", 1.4)
		piscar(0.5)
		tremor = math.max(tremor, 0.6)
		c.faiscas:Emit(70)
		local e = eventos.contato
		if e then
			e()
		end
	end)
	quando("ronco", t, T.MAO_E + 0.6, function()
		tocar("ronco", 1.4)
	end)
	-- clarões dentro das nuvens antes do primeiro raio
	quando("relampago1", t, T.MAO_E + 1.4, function()
		piscar(0.15)
	end)
	quando("relampago2", t, T.MAO_E + 2.0, function()
		piscar(0.25)
	end)
	quando("raio1", t, T.TROVAO, function()
		tocar("trovao", 1.7)
		piscar(0.9)
		tremor = 1
		raio(centro + Vector3.new(rng:NextNumber(-30, 30), 0, rng:NextNumber(25, 45)), rng)
		raio(centro + Vector3.new(rng:NextNumber(-50, -25), 0, rng:NextNumber(-30, 30)), rng)
		local e = eventos.trovao
		if e then
			e()
		end
	end)
	quando("raio2", t, T.TROVAO + 0.9, function()
		tocar("trovao2", 1.4)
		piscar(0.6)
		tremor = math.max(tremor, 0.6)
		raio(centro + Vector3.new(rng:NextNumber(25, 50), 0, rng:NextNumber(-40, 40)), rng)
	end)
	quando("raio3", t, T.TROVAO + 1.8, function()
		piscar(0.5)
		tremor = math.max(tremor, 0.5)
		raio(centro + Vector3.new(rng:NextNumber(-50, 50), 0, rng:NextNumber(-55, -25)), rng)
		raio(centro + Vector3.new(rng:NextNumber(30, 55), 0, rng:NextNumber(20, 50)), rng)
	end)
	quando("desafio", t, T.FRONTAL, function()
		faixas(false, 1.3)
		local e = eventos.desafio
		if e then
			e()
		end
	end)
	-- pisadas pesadas: areia subindo, areia chutada, baque grave e a câmera tremendo um pouco
	if t < T.ANDAR then
		local n = math.floor(fasePasso(t) / math.pi)
		if n > ultimoPasso then
			ultimoPasso = n
			local f = ((l.pe - l.raiz.Position) * Vector3.new(1, 0, 1)).Unit
			local atras = Cutscene.ATRAS * (1 - progressoAndar(t))
			local lado = l.raiz.RightVector * (if n % 2 == 0 then 0.6 else -0.6)
			c.pePart.CFrame = CFrame.lookAt(Vector3.new(l.raiz.Position.X, l.pe.Y + 0.15, l.raiz.Position.Z) - f * atras + lado,
				Vector3.new(l.raiz.Position.X, l.pe.Y + 0.15, l.raiz.Position.Z) - f * (atras + 1) + lado + Vector3.new(0, 1.2, 0))
			c.poeiraPe:Emit(26)
			c.chutePe:Emit(22)
			tocar("passo", 1.2)
			tocar("baque", 0.55, 0.3)
			tremor = math.max(tremor, 0.22)
		end
	end
end

-- ------------------------------------------------------------------ os planos de câmera
-- cada plano: posição da câmera, para onde olha e o campo de visão, no tempo t
type Plano = { de: number, ate: number, janela: number, f: (t: number) -> (Vector3, Vector3, number) }

local function planos(l: Lugar): { Plano }
	local frente = ((l.pe - l.raiz.Position) * Vector3.new(1, 0, 1)).Unit
	local direita = frente:Cross(Vector3.yAxis).Unit
	local chao = l.pe.Y
	local o = Vector3.new(l.raiz.Position.X, chao, l.raiz.Position.Z) -- os pés dele no lugar final
	local d = ((l.pe - o) * Vector3.new(1, 0, 1)).Magnitude
	local guarda = l.pe + Vector3.new(0, 2.2, 0)
	local up = Vector3.yAxis
	local function corpo(t: number): Vector3
		return o - frente * Cutscene.ATRAS * (1 - progressoAndar(t))
	end
	-- direção horizontal num ângulo (0 = do outro lado da espada, olhando para ele; 90 = à direita dele)
	local function giro(graus: number): Vector3
		local a = math.rad(graus)
		return frente * math.cos(a) + direita * math.sin(a)
	end
	-- a câmera da frente (fica fixa na partida): longe o bastante para caber ele inteiro com a espada no alto
	-- agachado ele ocupa o meio da tela; quando ergue a espada (~11 studs da areia) o quadro abre (Cutscene.abrir)
	local fixaPos = o + frente * (d + 9) + up * 3.4
	local fixaOlha = o + frente * (d * 0.3) + up * 4.2
	return {
		{ -- A LUZ DIVINA: diagonal da frente da espada, olhando a coluna de luz e descendo até ela; ele vem vindo lá atrás
			de = 0, ate = T.LUZ, janela = 1.2,
			f = function(t)
				local u = math.clamp(t / (T.LUZ + 0.6), 0, 1)
				local pos = l.pe + giro(32 - 10 * u) * (7 - 1.6 * u) + up * (0.9 + 0.4 * u)
				local olha = guarda + up * (9 * (1 - suave(u * 1.25)) + 0.2)
				return pos, olha, 62 - 8 * u
			end,
		},
		{ -- A CHEGADA: baixa, ao lado dele, os passos e a espada lá na frente
			de = T.LUZ, ate = T.ANDAR, janela = 0.9,
			f = function(t)
				local u = math.clamp((t - T.LUZ) / (T.ANDAR - T.LUZ), 0, 1)
				local b = corpo(t)
				local pos = b + direita * (7 - 2.5 * u) + frente * (2.5 - 5.5 * u) + up * (0.7 + 0.6 * u)
				local olha = b + frente * (2.5 + 4 * u) + up * (2.3 + 0.4 * u)
				return pos, olha, 64 - 6 * u
			end,
		},
		{ -- a pausa: baixa, do lado esquerdo, ele e a espada sob a luz; aproxima devagar
			de = T.ANDAR, ate = T.AGACHAR + 0.5, janela = 0.7,
			f = function(t)
				local u = entre(t, T.ANDAR, T.AGACHAR + 0.5)
				local pos = o - frente * (1.2 - 0.5 * u) - direita * (5 - 0.8 * u) + up * (0.9 + 0.2 * u)
				local olha = o + frente * (d * 0.55) + up * (3 - 0.5 * u)
				return pos, olha, 56
			end,
		},
		{ -- O CONTATO: na diagonal da frente (do lado do braço direito ele tapa as mãos): as mãos na guarda e o rosto
			de = T.AGACHAR + 0.5, ate = T.MAO_E + 0.4, janela = 0.8,
			f = function(t)
				local u = entre(t, T.AGACHAR + 0.5, T.MAO_E + 0.4)
				local pos = guarda + giro(50 - 8 * u) * (4.8 - 0.8 * u) + up * (1.0 - 0.3 * u)
				local olha = guarda - frente * 0.6 + up * 0.6
				return pos, olha, 54 - 6 * u
			end,
		},
		{ -- O CÉU: baixa, atrás dele à esquerda, subindo o olhar até as nuvens fechando
			de = T.MAO_E + 0.4, ate = T.TROVAO, janela = 1.0,
			f = function(t)
				local u = entre(t, T.MAO_E + 0.3, T.TROVAO - 0.5)
				local pos = o + giro(200) * (4.5 + 1.5 * u) + up * (0.8 + 0.2 * u)
				local olha = o + frente * (d * 0.5 + 20 * u) + up * (2.6 + 30 * u)
				return pos, olha, 62 + 8 * u
			end,
		},
		{ -- O TROVÃO: abre e dá a volta nele, baixa: de trás, pela esquerda, até a diagonal da frente
			de = T.TROVAO, ate = T.FRONTAL, janela = 1.4,
			f = function(t)
				local u = entre(t, T.TROVAO - 0.4, T.FRONTAL + 0.6)
				local centro = o + frente * (d * 0.4) + up * 2.3
				local pos = centro + giro(-160 + 170 * u) * (8.5 - 0.5 * u) + up * (-0.6 + 1.0 * u)
				return pos, centro + up * (1.5 * (1 - u) + 0.5), 66 - 10 * u
			end,
		},
		{ -- O DESAFIO: frontal fixa
			de = T.FRONTAL, ate = math.huge, janela = 0,
			f = function(_t)
				return fixaPos, fixaOlha, 50
			end,
		},
	}
end

-- mistura um plano no outro (sem corte). Nas passagens do meio a janela fica centrada na troca; a última (para a
-- câmera fixa) começa na troca, para o giro do trovão terminar dentro dela.
local listaPlanos: { Plano } = {}
local function cameraEm(t: number): (Vector3, Vector3, number)
	local n = #listaPlanos
	local k = n
	for i, p in listaPlanos do
		if t < p.ate then
			k = i
			break
		end
	end
	local pos, olha, fov = listaPlanos[k].f(t)
	if k > 1 then
		local janela = listaPlanos[k - 1].janela
		local inicio = listaPlanos[k].de
		local w = if k == n then entre(t, inicio, inicio + janela) else entre(t, inicio - janela / 2, inicio + janela / 2)
		if w < 1 then
			local p0, o0, f0 = listaPlanos[k - 1].f(t)
			pos, olha, fov = p0:Lerp(pos, w), o0:Lerp(olha, w), f0 + (fov - f0) * w
		end
	end
	if k < n - 1 then
		local janela = listaPlanos[k].janela
		local fim = listaPlanos[k].ate
		local w = entre(t, fim - janela / 2, fim + janela / 2)
		if w > 0 then
			local p1, o1, f1 = listaPlanos[k + 1].f(t)
			pos, olha, fov = pos:Lerp(p1, w), olha:Lerp(o1, w), fov + (f1 - fov) * w
		end
	end
	return pos, olha, fov
end

-- ------------------------------------------------------------------ ligar, quadro, desligar
local eventosExternos: { [string]: () -> () } = {}

-- liga para o jogador local (raiz = onde o servidor o pôs, de frente para a espada; pe = pé da espada)
function Cutscene.iniciar(raiz: CFrame, pe: Vector3, eventos: { [string]: () -> () })
	if ativa then
		return
	end
	ativa = true
	local l = { raiz = raiz, pe = pe }
	lugar = l
	eventosExternos = eventos
	listaPlanos = planos(l)
	disparados = {}
	ultimoPasso = 0
	tremor = 0
	clarao = 0
	abertura, aberturaAlvo = 0, 0
	fovAntes = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	ceu = criarCeu(l)
	tela.Enabled = true
	flash.BackgroundTransparency = 1
	faixaCima.Position = UDim2.fromScale(0, 0)
	faixaBaixo.Position = UDim2.fromScale(0, 1)
	faixas(true, 0.8)
	-- o HUD do jogo some durante a cutscene (volta no GO)
	local hud = player.PlayerGui:FindFirstChild("Interface")
	if hud and hud:IsA("ScreenGui") and hud.Enabled then
		hud.Enabled = false
		interfaceEscondida = hud
	end
end

function Cutscene.ativa(): boolean
	return ativa
end

-- tempo da cutscene (para o resto do evento esconder coisas e saber quando ela acabou)
function Cutscene.tempo(): number
	return tempoAtual
end

-- treme a câmera (a da cutscene; na partida a câmera continua fixa na frente)
function Cutscene.tremer(forca: number)
	tremor = math.max(tremor, forca)
end

-- quanto a espada do jogador está erguida (0 a 1): a câmera fixa abre o quadro para caber ele e a espada no alto
function Cutscene.abrir(w: number)
	aberturaAlvo = w
end

-- o GO: devolve o HUD
function Cutscene.comecouPartida()
	local hud = interfaceEscondida
	if hud then
		hud.Enabled = true
		interfaceEscondida = nil
	end
	mostrarTitulo(false)
	faixas(false, 0.4)
end

function Cutscene.quadro(t: number, dt: number)
	local l, c = lugar, ceu
	if not ativa or not l or not c then
		return
	end
	tempoAtual = t
	momentos(t, l, c, eventosExternos)
	ceuNoTempo(t, c, dt)
	local pos, olha, fov = cameraEm(t)
	-- tremor: some sozinho; na tempestade fica um pouco o tempo todo
	tremor = math.max(0, tremor - dt * 1.8)
	local base = if t > T.MAO_E + 1 and t < T.FRONTAL then 0.06 else 0
	local forca = math.max(tremor, base)
	local agora = os.clock()
	local balanco = Vector3.new(math.sin(agora * 31), math.sin(agora * 37 + 1), 0) * 0.35 * forca
	-- câmera "na mão": um balanço lento bem leve, para não parecer travada (menos na fixa)
	local respira = if t < T.FRONTAL then Vector3.new(math.sin(agora * 0.9), math.sin(agora * 1.3), 0) * 0.04 else Vector3.zero
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	if t >= T.FRONTAL then
		abertura += (aberturaAlvo - abertura) * math.min(1, dt * (if aberturaAlvo > abertura then 14 else 3))
		fov += 20 * abertura
		olha += Vector3.yAxis * 1.8 * abertura
	end
	camera.CFrame = CFrame.lookAt(pos, olha) * CFrame.new(balanco + respira)
	camera.FieldOfView = fov
end

function Cutscene.parar()
	if not ativa then
		return
	end
	ativa = false
	lugar = nil
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = fovAntes
	for _, nome in { "coro", "coracao", "ronco", "trovao", "trovao2" } do
		sumirSom(nome, 0.8)
	end
	local hud = interfaceEscondida
	if hud then
		hud.Enabled = true
		interfaceEscondida = nil
	end
	-- devolve o céu, o ar e a exposição devagar
	local c = ceu
	ceu = nil
	if c then
		local info = TweenInfo.new(1)
		TweenService:Create(c.cor, info, { TintColor = BRANCO, Saturation = 0, Contrast = 0, Brightness = 0 }):Play()
		c.nuvens:Destroy()
		local nuvensMapa = Workspace.Terrain:FindFirstChild("NuvensOlimpo") :: Clouds?
		if nuvensMapa then
			nuvensMapa.Enabled = true
		end
		TweenService:Create(Lighting, info, { ExposureCompensation = c.exposicaoAntes }):Play()
		local ar, antes = c.ar, c.arAntes
		if ar and antes then
			TweenService:Create(ar, info, antes :: any):Play()
		end
		for _, b in c.raiosSol do
			b.Transparency = NumberSequence.new(1)
		end
		for _, b in c.luzColuna do
			b.Transparency = NumberSequence.new(1)
		end
		c.luzForte.Brightness = 0
		c.vento.Rate = 0
		c.poeiraLuz.Rate = 0
		c.nuvemCeu.Enabled = false
	end
	local lista = efeitos
	efeitos = {}
	task.delay(1.2, function()
		for _, i in lista do
			i:Destroy()
		end
	end)
	tela.Enabled = false
end

-- se o personagem morrer, a câmera nova não pode ficar presa
RunService:BindToRenderStep("CutsceneLimpa", Enum.RenderPriority.Last.Value, function()
	if ativa and camera ~= Workspace.CurrentCamera then
		camera = Workspace.CurrentCamera
		camera.CameraType = Enum.CameraType.Scriptable
	end
end)

return Cutscene
