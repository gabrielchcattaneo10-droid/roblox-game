--!strict
-- AURAS DAS CLASSES (só visual, montadas na tela de cada jogador, para todos os personagens; quem liga e desliga é
-- src/client/auras.client.luau, pela classe no atributo "Classe"; catálogo das classes: src/shared/Classes.luau).
--
-- Cada aura é uma LISTA DE EFEITOS (AURAS, mais abaixo). Os efeitos são peças reutilizáveis e configuráveis:
--   brilho    Highlight no personagem: contorno colorido e um véu bem leve (não esconde os músculos)
--   corpo     partículas nascendo na superfície de um cilindro invisível em volta do corpo (o corpo com os músculos)
--   partes    partículas saindo de partes do corpo R15 ou de pontos delas ("UpperTorso/RightShoulderRigAttachment")
--   anel      partícula achatada no chão, nos pés: círculo parado ou ondas que crescem
--   arcos     arcos elétricos curtos (Beams em zigue-zague) que piscam entre pontos da pele
--   orbita    peças pequenas girando em volta (pedras, cubos)
--   feixes    feixes de luz que aparecem de vez em quando atrás do personagem
--   luz       PointLight no peito, pulsando
-- Nada mexe no tamanho do corpo nem dos músculos, nada colide, nada é visto pelo servidor.
-- Auras.aplicar(personagem, classeId) monta e devolve a função que desmonta tudo.
-- Uma conexão só (RenderStepped) anima todas as auras; de longe (LONGE) a aura desliga e volta ao chegar perto.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Classes"))

local Auras = {}

local LONGE = 140 -- studs da câmera: mais longe que isso a aura desliga (ninguém vê e custa)
local PONTOS_ARCO = 6 -- pontos do zigue-zague de cada arco elétrico

local TEXTURA = {
	faisca = "rbxasset://textures/particles/sparkles_main.dds",
	brilho = "rbxasset://textures/particles/forcefield_glow_main.dds",
	fumaca = "rbxasset://textures/particles/smoke_main.dds",
	onda = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
	brasa = "rbxasset://textures/particles/fire_sparks_main.dds",
	quadrado = "rbxasset://textures/particles/SquareParticle.png",
}
local rgb = Color3.fromRGB

local BRACOS = { "RightUpperArm", "RightLowerArm", "LeftUpperArm", "LeftLowerArm" }
local MAOS_E_BRACOS = { "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand" }
local PERNAS = { "RightUpperLeg", "RightLowerLeg", "LeftUpperLeg", "LeftLowerLeg" }
local CORPO_TODO = { "UpperTorso", "LowerTorso", "Head", "RightUpperArm", "RightLowerArm", "LeftUpperArm", "LeftLowerArm", "RightUpperLeg", "LeftUpperLeg" }
local OMBROS = { "UpperTorso/RightShoulderRigAttachment", "UpperTorso/LeftShoulderRigAttachment" }

-- ------------------------------------------------------------------ catálogo das auras
-- Cada efeito é uma tabela com "tipo" e as opções dele (ver Auras.aplicar). "descricao" e "cores" (a paleta) são
-- para a tela de classes (prévia). Classe que não está aqui usa a aura da raridade dela (comum: nenhuma).
export type Efeito = { [string]: any }
export type Aura = { descricao: string, cores: { Color3 }, efeitos: { Efeito } }

local AURAS: { [string]: Aura } = {
	-- raridades (base das classes sem aura própria)
	rara = { descricao = "Faíscas azuis", cores = { rgb(90, 170, 255) }, efeitos = {
		{ tipo = "corpo", textura = "faisca", cores = { rgb(120, 190, 255) }, taxa = 8, tamanho = { 0.37, 0 }, vida = { 0.8, 1.3 }, velocidade = { 0.3, 0.8 }, subir = 1.5 },
	} },
	epica = { descricao = "Névoa roxa e faíscas", cores = { rgb(170, 90, 255), rgb(90, 30, 180) }, efeitos = {
		{ tipo = "corpo", textura = "fumaca", cores = { rgb(170, 90, 255), rgb(90, 30, 180) }, taxa = 6, tamanho = { 0.8, 1.8 }, vida = { 1.2, 1.8 }, velocidade = { 0.4, 1 },
			subir = 1.5, transparencia = { 1, 0.5, 1 } },
		{ tipo = "corpo", textura = "faisca", cores = { rgb(210, 160, 255) }, taxa = 6, tamanho = { 0.37, 0 }, vida = { 0.6, 1 }, velocidade = { 0.5, 1.2 }, subir = 1 },
	} },
	lendaria = { descricao = "Brilho dourado", cores = { rgb(255, 220, 110), rgb(255, 170, 40) }, efeitos = {
		{ tipo = "corpo", textura = "faisca", cores = { rgb(255, 236, 150) }, taxa = 12, tamanho = { 0.47, 0 }, vida = { 0.7, 1.2 }, velocidade = { 0.5, 1.2 }, subir = 1.5 },
		{ tipo = "luz", cor = rgb(255, 200, 90), alcance = 7, brilho = 0.4 },
	} },

	-- HÉRCULES: dourado suave, partículas subindo, círculo discreto nos pés, pulsos de luz
	Hercules = { descricao = "Dourada: partículas subindo, círculo nos pés e pulsos de luz", cores = { rgb(255, 210, 90), rgb(255, 160, 30) }, efeitos = {
		{ tipo = "brilho", cor = rgb(255, 200, 70), contorno = 0.5, veu = 0.84 },
		{ tipo = "corpo", textura = "faisca", cores = { rgb(255, 230, 140), rgb(255, 180, 50) }, taxa = 16, tamanho = { 0.42, 0 }, vida = { 1, 1.6 }, velocidade = { 0.3, 0.7 }, subir = 2.2 },
		{ tipo = "corpo", textura = "brilho", cores = { rgb(255, 200, 80) }, taxa = 6, tamanho = { 1.2, 2.2 }, vida = { 1.2, 1.6 }, velocidade = { 0.2, 0.4 }, subir = 1,
			transparencia = { 1, 0.45, 1 } },
		{ tipo = "anel", textura = "onda", cor = rgb(255, 205, 80), tamanho = { 4.2, 4.6 }, vida = 1.6, taxa = 1.25, transparencia = { 1, 0.3, 1 } },
		{ tipo = "luz", cor = rgb(255, 190, 70), alcance = 9, brilho = 0.7, pulso = 2.2 },
	} },

	-- ARES: brasas vermelhas, fumaça avermelhada discreta, pulsos agressivos
	Ares = { descricao = "Vermelha: brasas, fumaça e pulsos agressivos", cores = { rgb(255, 60, 30), rgb(120, 10, 0) }, efeitos = {
		{ tipo = "brilho", cor = rgb(255, 40, 20), contorno = 0.6, veu = 0.88 },
		{ tipo = "corpo", textura = "brasa", cores = { rgb(255, 140, 50), rgb(255, 40, 10) }, taxa = 22, tamanho = { 0.47, 0.1 }, vida = { 0.8, 1.4 }, velocidade = { 0.6, 1.6 },
			subir = 2.5, espalhar = 35, luz = 1 },
		{ tipo = "corpo", textura = "fumaca", cores = { rgb(110, 25, 20), rgb(40, 10, 10) }, taxa = 5, tamanho = { 1, 2.4 }, vida = { 1.4, 2 }, velocidade = { 0.4, 1 },
			subir = 1.5, transparencia = { 1, 0.72, 1 }, luz = 0 },
		{ tipo = "anel", textura = "onda", cor = rgb(255, 50, 20), tamanho = { 1.5, 7 }, vida = 0.7, taxa = 1.4, transparencia = { 0.3, 1 } },
		{ tipo = "luz", cor = rgb(255, 50, 20), alcance = 9, brilho = 0.8, pulso = 5 },
	} },

	-- THOR: arcos azuis nos braços, faíscas azuis e brancas, um relâmpago curto de vez em quando
	Thor = { descricao = "Elétrica azul: arcos nos braços, faíscas e relâmpagos curtos", cores = { rgb(60, 150, 255), rgb(210, 235, 255) }, efeitos = {
		{ tipo = "arcos", onde = MAOS_E_BRACOS, quantidade = 4, cor = rgb(70, 160, 255), intervalo = 0.09, duracao = { 0.07, 0.15 }, largura = 0.11, saltar = 1.6 },
		{ tipo = "arcos", onde = CORPO_TODO, quantidade = 1, cor = rgb(140, 200, 255), intervalo = 1.6, duracao = { 0.12, 0.2 }, largura = 0.16, saltar = 3.2 },
		{ tipo = "partes", onde = BRACOS, textura = "faisca", cores = { rgb(255, 255, 255), rgb(80, 170, 255) }, taxa = 6, tamanho = { 0.42, 0 }, vida = { 0.15, 0.3 },
			velocidade = { 3, 6 }, espalhar = 180 },
		{ tipo = "luz", cor = rgb(80, 160, 255), alcance = 8, brilho = 0.6, piscar = true },
	} },

	-- ATLAS: pedras flutuando, ondas perto do chão, círculo de bronze nos pés
	Atlas = { descricao = "Bronze: pedras flutuando, ondas no chão e círculo nos pés", cores = { rgb(205, 140, 70), rgb(255, 205, 90) }, efeitos = {
		{ tipo = "orbita", forma = "pedra", quantidade = 6, tamanho = 0.45, cor = rgb(130, 108, 84), material = Enum.Material.Slate, raio = { 2.4, 3 }, altura = { -2.2, 0.4 },
			velocidade = 0.6, flutuar = 0.25 },
		{ tipo = "anel", textura = "onda", cor = rgb(205, 135, 60), tamanho = { 4.4, 4.8 }, vida = 2, taxa = 1, transparencia = { 1, 0.25, 1 } },
		{ tipo = "anel", textura = "onda", cor = rgb(255, 205, 100), tamanho = { 3, 9 }, vida = 2.4, taxa = 0.55, transparencia = { 0.6, 1 } },
		{ tipo = "partes", onde = PERNAS, textura = "fumaca", cores = { rgb(200, 160, 100) }, taxa = 2, tamanho = { 0.6, 1.4 }, vida = { 1.2, 1.8 }, velocidade = { 0.2, 0.5 },
			subir = 0.6, transparencia = { 1, 0.55, 1 }, luz = 0 },
		{ tipo = "luz", cor = rgb(230, 160, 80), alcance = 8, brilho = 0.5, pulso = 1.2 },
	} },

	-- ZEUS: brilho divino branco e dourado, raios dourados correndo pelo contorno, nuvens nos pés, feixes atrás
	Zeus = { descricao = "Divina: brilho branco e dourado, raios no contorno, nuvens e feixes de luz", cores = { rgb(255, 255, 245), rgb(255, 215, 110) }, efeitos = {
		{ tipo = "brilho", cor = rgb(255, 215, 110), contorno = 0.15, veu = 0.72, veuCor = rgb(255, 240, 190) },
		{ tipo = "arcos", onde = CORPO_TODO, quantidade = 4, cor = rgb(255, 190, 50), intervalo = 0.14, duracao = { 0.1, 0.2 }, largura = 0.12, saltar = 2 },
		{ tipo = "corpo", textura = "brilho", cores = { rgb(255, 255, 240), rgb(255, 215, 120) }, taxa = 10, tamanho = { 1.4, 2.6 }, vida = { 1.2, 1.8 }, velocidade = { 0.2, 0.5 },
			subir = 1, transparencia = { 1, 0.3, 1 }, luz = 0.7 },
		{ tipo = "partes", onde = { "PES" }, textura = "fumaca", cores = { rgb(255, 255, 255), rgb(230, 235, 245) }, taxa = 6, tamanho = { 1.2, 2.4 }, vida = { 1.6, 2.4 },
			velocidade = { 0.4, 1 }, subir = 0.3, espalhar = 80, transparencia = { 1, 0.6, 1 }, luz = 0.2 },
		{ tipo = "feixes", cor = rgb(255, 235, 170), quantidade = 3, intervalo = { 2, 3.5 }, duracao = 1.4 },
		{ tipo = "luz", cor = rgb(255, 240, 200), alcance = 10, brilho = 0.8, pulso = 1.5 },
	} },

	-- RONNIE COLEMÃO: energia roxa pulsando, partículas douradas, ondas saindo dos ombros
	RonnieColemao = { descricao = "Roxa e dourada: energia pulsante e ondas saindo dos ombros", cores = { rgb(150, 60, 230), rgb(255, 200, 70) }, efeitos = {
		{ tipo = "brilho", cor = rgb(160, 70, 240), contorno = 0.6, veu = 0.88 },
		{ tipo = "corpo", textura = "brilho", cores = { rgb(170, 80, 255), rgb(110, 30, 200) }, taxa = 6, tamanho = { 0.5, 1.4 }, vida = { 0.9, 1.3 }, velocidade = { 0.2, 0.5 },
			subir = 1, transparencia = { 1, 0.35, 1 } },
		{ tipo = "corpo", textura = "faisca", cores = { rgb(255, 215, 90) }, taxa = 10, tamanho = { 0.37, 0 }, vida = { 0.8, 1.3 }, velocidade = { 0.4, 1 }, subir = 1.8 },
		{ tipo = "partes", onde = OMBROS, textura = "onda", cores = { rgb(180, 100, 255) }, taxa = 1.2, tamanho = { 0.4, 2.6 }, vida = { 0.8, 0.8 }, velocidade = { 0, 0 },
			transparencia = { 0.4, 1 } },
		{ tipo = "luz", cor = rgb(160, 70, 255), alcance = 8, brilho = 0.6, pulso = 2.5 },
	} },

	-- EDDIE "BESTA" HALK: partículas verdes, energia pulsando nos braços, ondas no chão
	EddieHalk = { descricao = "Verde: energia pulsando nos braços e ondas no chão", cores = { rgb(70, 230, 90), rgb(20, 140, 40) }, efeitos = {
		{ tipo = "brilho", cor = rgb(60, 230, 80), contorno = 0.6, veu = 0.88 },
		{ tipo = "corpo", textura = "faisca", cores = { rgb(140, 255, 140), rgb(50, 220, 70) }, taxa = 14, tamanho = { 0.42, 0 }, vida = { 0.8, 1.3 }, velocidade = { 0.4, 1 }, subir = 2 },
		{ tipo = "partes", onde = BRACOS, textura = "brilho", cores = { rgb(80, 255, 100) }, taxa = 3, tamanho = { 0.2, 1, 0.2 }, vida = { 0.7, 0.9 }, velocidade = { 0, 0.2 },
			transparencia = { 1, 0.3, 1 } },
		{ tipo = "anel", textura = "onda", cor = rgb(70, 230, 90), tamanho = { 2, 8 }, vida = 1.4, taxa = 0.9, transparencia = { 0.5, 1 } },
		{ tipo = "luz", cor = rgb(70, 230, 90), alcance = 8, brilho = 0.6, pulso = 3 },
	} },

	-- A MONTANHA: poeira nas pernas, fragmentos de pedra, ondas de impacto lentas (cinza e laranja)
	AMontanha = { descricao = "Cinza e laranja: poeira, fragmentos de pedra e ondas de impacto", cores = { rgb(150, 145, 140), rgb(240, 140, 50) }, efeitos = {
		{ tipo = "partes", onde = PERNAS, textura = "fumaca", cores = { rgb(160, 150, 140), rgb(120, 112, 105) }, taxa = 4, tamanho = { 0.8, 1.8 }, vida = { 1.4, 2 },
			velocidade = { 0.2, 0.6 }, subir = 0.4, espalhar = 60, transparencia = { 1, 0.47, 1 }, luz = 0 },
		{ tipo = "orbita", forma = "pedra", quantidade = 5, tamanho = 0.3, cor = rgb(156, 146, 136), material = Enum.Material.Slate, raio = { 1.8, 2.4 }, altura = { -2.4, -1.2 },
			velocidade = 0.4, flutuar = 0.15 },
		{ tipo = "anel", textura = "onda", cor = rgb(240, 140, 50), tamanho = { 3, 11 }, vida = 2.8, taxa = 0.4, transparencia = { 0.45, 1 } },
		{ tipo = "luz", cor = rgb(240, 140, 50), alcance = 7, brilho = 0.4, pulso = 0.8 },
	} },

	-- ARNOLDO SCHWARZENEGÃO: contorno dourado, partículas vermelhas discretas, pulsos nos ombros e no peito
	Arnoldao = { descricao = "Dourada e vermelha: contorno dourado e pulsos no peito e ombros", cores = { rgb(255, 205, 80), rgb(220, 30, 30) }, efeitos = {
		{ tipo = "brilho", cor = rgb(255, 200, 70), contorno = 0.4, veu = 0.89 },
		{ tipo = "corpo", textura = "faisca", cores = { rgb(255, 70, 50), rgb(200, 20, 20) }, taxa = 7, tamanho = { 0.34, 0 }, vida = { 0.8, 1.2 }, velocidade = { 0.3, 0.8 }, subir = 1.5 },
		{ tipo = "partes", onde = { "UpperTorso/RightShoulderRigAttachment", "UpperTorso/LeftShoulderRigAttachment", "UpperTorso/BodyFrontAttachment" }, textura = "brilho",
			cores = { rgb(255, 210, 90) }, taxa = 1.4, tamanho = { 0.3, 1.6, 0.3 }, vida = { 0.9, 0.9 }, velocidade = { 0, 0 }, transparencia = { 1, 0.25, 1 } },
		{ tipo = "luz", cor = rgb(255, 180, 70), alcance = 8, brilho = 0.7, pulso = 2 },
	} },

	-- O CRIADOR: cubos geométricos em órbita, partículas roxas quadradas (diferente de todas as outras)
	OCriador = { descricao = "Roxa: cubos geométricos em órbita e partículas quadradas", cores = { rgb(150, 60, 255), rgb(40, 0, 90) }, efeitos = {
		{ tipo = "brilho", cor = rgb(150, 60, 255), contorno = 0.45, veu = 0.87, veuCor = rgb(60, 0, 120) },
		{ tipo = "orbita", forma = "cubo", quantidade = 8, tamanho = 0.32, cor = rgb(160, 80, 255), material = Enum.Material.Neon, raio = { 2, 2.8 }, altura = { -1.5, 1.8 },
			velocidade = 1.1, flutuar = 0.3, girar = true },
		{ tipo = "corpo", textura = "quadrado", cores = { rgb(190, 130, 255), rgb(110, 40, 230) }, taxa = 10, tamanho = { 0.34, 0 }, vida = { 0.8, 1.4 }, velocidade = { 0.3, 0.8 },
			subir = 1.2, girarParticula = true },
		{ tipo = "luz", cor = rgb(150, 60, 255), alcance = 9, brilho = 0.6, pulso = 1.8 },
	} },
}

-- a aura de uma classe (a própria ou a da raridade; nil = sem aura)
function Auras.definicao(classeId: string?): Aura?
	local classe = Config.obter(classeId)
	if not classe then
		return nil
	end
	return AURAS[classe.id] or AURAS[classe.raridade]
end

-- ------------------------------------------------------------------ peças reutilizáveis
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

local function seqNumero(valores: { number }): NumberSequence
	if #valores == 1 then
		return NumberSequence.new(valores[1])
	end
	local pontos = {}
	for k, v in valores do
		table.insert(pontos, NumberSequenceKeypoint.new((k - 1) / (#valores - 1), v))
	end
	return NumberSequence.new(pontos)
end

local function seqCor(cores: { Color3 }): ColorSequence
	return if #cores == 1 then ColorSequence.new(cores[1]) else ColorSequence.new(cores[1], cores[#cores])
end

-- peça local de efeito (não colide, não faz sombra, a câmera e os raycasts passam por ela)
local function peca(pai: Instance, tamanho: Vector3, cor: Color3, material: Enum.Material?): Part
	return nova("Part", {
		Name = "Aura", Size = tamanho, Color = cor, Material = material or Enum.Material.Neon, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		CastShadow = false, Massless = true,
	}, pai)
end

local function emissor(pai: Instance, e: Efeito, extra: { [string]: any }?): ParticleEmitter
	local props: { [string]: any } = {
		Name = "Aura",
		Texture = TEXTURA[e.textura] or TEXTURA.faisca,
		Color = seqCor(e.cores or { Color3.new(1, 1, 1) }),
		Size = seqNumero(e.tamanho or { 0.3, 0 }),
		Transparency = seqNumero(e.transparencia or { 0.2, 1 }),
		Lifetime = NumberRange.new(e.vida and e.vida[1] or 1, e.vida and e.vida[2] or 1),
		Rate = e.taxa or 10,
		Speed = NumberRange.new(e.velocidade and e.velocidade[1] or 0.5, e.velocidade and e.velocidade[2] or 1),
		Acceleration = Vector3.new(0, e.subir or 0, 0),
		SpreadAngle = Vector2.new(e.espalhar or 15, e.espalhar or 15),
		LightEmission = e.luz or 0.45, -- (luz aditiva demais some no chão claro do templo)
		Rotation = NumberRange.new(0, 360),
		RotSpeed = if e.girarParticula then NumberRange.new(-180, 180) else NumberRange.new(-30, 30),
		EmissionDirection = Enum.NormalId.Top,
	}
	for k, v in extra or {} do
		props[k] = v
	end
	return nova("ParticleEmitter", props, pai)
end

-- ponto na pele, por fora do corpo: na casca de uma parte ou de um músculo, empurrado para fora do eixo do corpo
-- (os gomos se sobrepõem e o ponto poderia cair dentro de outro músculo)
local function pontoNoCorpo(pecas: { BasePart }, raiz: BasePart): Vector3
	local p = pecas[math.random(1, #pecas)]
	local h = p.Size / 2
	local a = math.random() * math.pi * 2
	local y = (math.random() * 2 - 1) * 0.8
	local folga = if p.Parent and p.Parent.Name == "Musculos" then 1.05 else 1.12
	local ponto = (p.CFrame * CFrame.new(math.cos(a) * h.X * folga, y * h.Y, math.sin(a) * h.Z * folga)).Position
	local fora = Vector3.new(ponto.X - raiz.Position.X, 0, ponto.Z - raiz.Position.Z)
	return if fora.Magnitude > 0.01 then ponto + fora.Unit * 0.3 else ponto
end

-- ------------------------------------------------------------------ auras montadas (animadas por um laço só)
type Arco = { pontos: { Attachment }, beams: { Beam }, vida: number }
type GrupoArcos = { arcos: { Arco }, pecas: { BasePart }, cor: Color3, intervalo: number, duracao: { number }, saltar: number, proximo: number }
type Orbita = { parte: BasePart, raio: number, altura: number, velocidade: number, fase: number, flutuar: number, girar: boolean }
type Feixes = { beams: { Beam }, intervalo: { number }, duracao: number, inicio: number, proximo: number }
type Luz = { luz: PointLight, brilho: number, pulso: number?, piscar: boolean }
type Montada = {
	personagem: Model,
	raiz: BasePart,
	humanoid: Humanoid?,
	casca: BasePart?,
	alturaCasca: number,
	pes: Attachment,
	arcos: { GrupoArcos },
	orbitas: { Orbita },
	feixes: { Feixes },
	luzes: { Luz },
	ligaveis: { Instance }, -- emissores, beams, highlights e luzes: desligam de longe
	perto: boolean,
	proximaChecagem: number,
}
local montadas: { Montada } = {}

local function ligar(m: Montada, perto: boolean)
	m.perto = perto
	for _, i in m.ligaveis do
		if i:IsA("ParticleEmitter") or i:IsA("Highlight") or i:IsA("Light") then
			(i :: any).Enabled = perto
		elseif i:IsA("BasePart") then
			i.LocalTransparencyModifier = if perto then 0 else 1
		end
	end
	if not perto then
		for _, g in m.arcos do
			for _, a in g.arcos do
				a.vida = 0
				for _, b in a.beams do
					b.Enabled = false
				end
			end
		end
		for _, f in m.feixes do
			for _, b in f.beams do
				b.Enabled = false
			end
		end
	end
end

local function desenharArco(a: Arco, de: Vector3, ate: Vector3)
	local n = #a.pontos
	local dir = ate - de
	for k, ponto in a.pontos do
		local t = (k - 1) / (n - 1)
		local tremido = if k == 1 or k == n
			then Vector3.zero
			else Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (0.3 + dir.Magnitude * 0.3)
		ponto.WorldPosition = de + dir * t + tremido
	end
	for _, b in a.beams do
		b.Enabled = true
	end
end

RunService.RenderStepped:Connect(function(dt: number)
	local agora = os.clock()
	local camera = Workspace.CurrentCamera
	for i = #montadas, 1, -1 do
		local m = montadas[i]
		local raiz = m.raiz
		if not raiz.Parent then
			continue
		end
		-- de longe desliga (confere 2x por segundo); nos pés, a altura acompanha o corpo crescendo
		if agora >= m.proximaChecagem then
			m.proximaChecagem = agora + 0.5
			local perto = camera == nil or (camera.CFrame.Position - raiz.Position).Magnitude < LONGE
			if perto ~= m.perto then
				ligar(m, perto)
			end
			local quadril = if m.humanoid then m.humanoid.HipHeight else 2
			m.pes.Position = Vector3.new(0, -(raiz.Size.Y / 2 + quadril) + 0.08, 0)
		end
		if not m.perto then
			continue
		end
		if m.casca then
			m.casca.CFrame = raiz.CFrame * CFrame.new(0, m.alturaCasca, 0)
		end
		-- arcos elétricos: cada um pisca um instante e some; um novo nasce a cada "intervalo"
		for _, g in m.arcos do
			for _, a in g.arcos do
				if a.vida > 0 then
					a.vida -= dt
					if a.vida <= 0 then
						for _, b in a.beams do
							b.Enabled = false
						end
					end
				end
			end
			if agora >= g.proximo and #g.pecas > 0 then
				g.proximo = agora + g.intervalo * (0.6 + math.random() * 0.8)
				local a = g.arcos[math.random(1, #g.arcos)]
				a.vida = g.duracao[1] + math.random() * (g.duracao[2] - g.duracao[1])
				local de = pontoNoCorpo(g.pecas, raiz)
				local ate = pontoNoCorpo(g.pecas, raiz)
				local d = ate - de
				if d.Magnitude > g.saltar then
					ate = de + d.Unit * g.saltar * (0.5 + math.random() * 0.5)
				elseif d.Magnitude < 0.4 then
					ate = de + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit * 0.8
				end
				desenharArco(a, de, ate)
			end
		end
		for _, o in m.orbitas do
			local ang = agora * o.velocidade + o.fase
			local cf = CFrame.new(raiz.Position + Vector3.new(math.cos(ang) * o.raio, o.altura + math.sin(agora * 1.3 + o.fase) * o.flutuar, math.sin(ang) * o.raio))
			o.parte.CFrame = if o.girar then cf * CFrame.Angles(agora * 1.4 + o.fase, agora * 0.9, agora * 0.5) else cf * CFrame.Angles(o.fase, o.fase * 2, 0)
		end
		-- feixes de luz: sobem e somem devagar, de vez em quando
		for _, f in m.feixes do
			if agora >= f.proximo then
				f.inicio = agora
				f.proximo = agora + f.intervalo[1] + math.random() * (f.intervalo[2] - f.intervalo[1])
			end
			local t = (agora - f.inicio) / f.duracao
			local ativo = t >= 0 and t <= 1
			for _, b in f.beams do
				if ativo then
					local forca = math.sin(t * math.pi) -- 0 → 1 → 0
					b.Transparency = NumberSequence.new(1 - forca * 0.55, 1)
				end
				if b.Enabled ~= ativo then
					b.Enabled = ativo
				end
			end
		end
		for _, l in m.luzes do
			if l.pulso then
				l.luz.Brightness = l.brilho * (0.55 + 0.45 * math.sin(agora * l.pulso * math.pi))
			elseif l.piscar then
				l.luz.Brightness = if math.random() < 0.12 then l.brilho * 2.2 else l.brilho * 0.5
			end
		end
	end
end)

-- ------------------------------------------------------------------ montar
function Auras.aplicar(personagem: Model, classeId: string?): () -> ()
	local def = Auras.definicao(classeId)
	local raiz = personagem:FindFirstChild("HumanoidRootPart")
	local tronco = personagem:FindFirstChild("UpperTorso") -- só R15 (o jogo é todo R15)
	if not def or not raiz or not raiz:IsA("BasePart") or not tronco or not tronco:IsA("BasePart") then
		return function() end
	end
	local pasta = nova("Folder", { Name = "AuraLocal" }, Workspace)
	local criados: { Instance } = { pasta }
	local function guardar<T>(i: T & Instance): T
		table.insert(criados, i)
		return i
	end
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	local m: Montada = {
		personagem = personagem, raiz = raiz, humanoid = humanoid, casca = nil, alturaCasca = 0,
		pes = guardar(nova("Attachment", { Name = "AuraPes" }, raiz)),
		arcos = {}, orbitas = {}, feixes = {}, luzes = {}, ligaveis = {}, perto = true, proximaChecagem = 0,
	}
	local quadril = if humanoid then humanoid.HipHeight else 2
	m.pes.Position = Vector3.new(0, -(raiz.Size.Y / 2 + quadril) + 0.08, 0)
	local function ligavel<T>(i: T & Instance): T
		guardar(i)
		table.insert(m.ligaveis, i)
		return i
	end

	-- o cilindro invisível em volta do corpo (o tamanho com os músculos), para os efeitos "corpo"
	local function casca(): BasePart
		if not m.casca then
			-- shortcut: medida uma vez ao montar; se o corpo crescer muito, a aura acompanha só ao renascer ou trocar de classe
			local _, ext = personagem:GetBoundingBox()
			local largura = math.max(ext.X, ext.Z, 2) * 0.8
			local c = peca(pasta, Vector3.new(largura, math.max(ext.Y, 4) * 0.85, largura), Color3.new())
			c.Transparency = 1
			m.casca = c
			m.alturaCasca = -ext.Y * 0.04
		end
		return m.casca :: BasePart
	end

	-- partes do corpo e os músculos presos nelas (onde os arcos correm)
	local function pecasDe(nomes: { string }): { BasePart }
		local lista: { BasePart } = {}
		for _, nome in nomes do
			local p = personagem:FindFirstChild(nome)
			if p and p:IsA("BasePart") then
				table.insert(lista, p)
			end
		end
		local musculos = personagem:FindFirstChild("Musculos")
		for _, mp in (if musculos then musculos:GetChildren() else {}) do
			local junta = mp:FindFirstChildWhichIsA("JointInstance")
			local presa = junta and (junta :: any).Part0
			if mp:IsA("BasePart") and mp.Transparency < 1 and presa and table.find(nomes, presa.Name) then
				table.insert(lista, mp)
			end
		end
		return lista
	end

	-- onde ("Parte", "Parte/Attachment" ou "PES") -> pai do emissor
	local function lugar(onde: string): Instance?
		if onde == "PES" then
			return m.pes
		end
		local nomeParte, nomePonto = string.match(onde, "^([^/]+)/(.+)$")
		if nomeParte and nomePonto then
			local p = personagem:FindFirstChild(nomeParte)
			local original = p and p:FindFirstChild(nomePonto)
			if not p or not original or not original:IsA("Attachment") then
				return nil
			end
			-- um ponto nosso no mesmo lugar (o do rig não é mexido)
			return guardar(nova("Attachment", { Name = "Aura", CFrame = original.CFrame }, p))
		end
		local p = personagem:FindFirstChild(onde)
		return if p and p:IsA("BasePart") then p else nil
	end

	for _, e in def.efeitos do
		local tipo = e.tipo
		if tipo == "brilho" then
			ligavel(nova("Highlight", {
				Name = "Aura", Adornee = personagem, DepthMode = Enum.HighlightDepthMode.Occluded, OutlineColor = e.cor, OutlineTransparency = e.contorno or 0.5,
				FillColor = e.veuCor or e.cor, FillTransparency = e.veu or 0.92,
			}, pasta))
		elseif tipo == "corpo" then
			ligavel(emissor(casca(), e, {
				Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
			}))
		elseif tipo == "partes" then
			for _, onde in e.onde do
				local pai = lugar(onde)
				if pai then
					local extra = if pai:IsA("BasePart")
						then { Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward }
						else { LockedToPart = e.velocidade and e.velocidade[2] == 0 }
					ligavel(emissor(pai, e, extra))
				end
			end
		elseif tipo == "anel" then
			-- achatado no chão (VelocityPerpendicular com velocidade para cima) e preso ao personagem
			ligavel(emissor(m.pes, {
				textura = e.textura, cores = { e.cor }, tamanho = e.tamanho, transparencia = e.transparencia, vida = { e.vida, e.vida }, taxa = e.taxa,
				velocidade = { 0.15, 0.15 }, espalhar = 0, luz = 1, -- (parada, a partícula não "deita" no chão)
			}, { Orientation = Enum.ParticleOrientation.VelocityPerpendicular, LockedToPart = true, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20) }))
		elseif tipo == "arcos" then
			local g: GrupoArcos = { arcos = {}, pecas = pecasDe(e.onde), cor = e.cor, intervalo = e.intervalo, duracao = e.duracao, saltar = e.saltar, proximo = 0 }
			for _ = 1, e.quantidade do
				local a: Arco = { pontos = {}, beams = {}, vida = 0 }
				for _ = 1, PONTOS_ARCO do
					table.insert(a.pontos, guardar(nova("Attachment", { Name = "Aura" }, raiz)))
				end
				for k = 1, PONTOS_ARCO - 1 do
					-- miolo quase branco e um brilho mais largo na cor do raio
					for _, camada in { { largura = e.largura, cor = Color3.new(1, 1, 1):Lerp(e.cor, 0.25), transp = 0 }, { largura = e.largura * 3, cor = e.cor, transp = 0.55 } } do
						table.insert(a.beams, guardar(nova("Beam", {
							Name = "Aura", Attachment0 = a.pontos[k], Attachment1 = a.pontos[k + 1], Width0 = camada.largura, Width1 = camada.largura, FaceCamera = true,
							Segments = 1, LightEmission = 0.6, LightInfluence = 0, Color = ColorSequence.new(camada.cor), Transparency = NumberSequence.new(camada.transp),
							Enabled = false,
						}, raiz)))
					end
				end
				table.insert(g.arcos, a)
			end
			table.insert(m.arcos, g)
		elseif tipo == "orbita" then
			for k = 1, e.quantidade do
				local t = e.tamanho * (0.7 + math.random() * 0.6)
				local tamanho = if e.forma == "cubo" then Vector3.one * t else Vector3.new(t * 1.2, t * 0.8, t)
				local p = ligavel(peca(pasta, tamanho, e.cor, e.material))
				table.insert(m.orbitas, {
					parte = p, raio = e.raio[1] + math.random() * (e.raio[2] - e.raio[1]), altura = e.altura[1] + (k - 1) / math.max(e.quantidade - 1, 1) * (e.altura[2] - e.altura[1]),
					velocidade = e.velocidade * (0.8 + math.random() * 0.4) * (if e.girar and k % 2 == 0 then -1 else 1), fase = k * math.pi * 2 / e.quantidade,
					flutuar = e.flutuar or 0.2, girar = e.girar == true,
				})
			end
		elseif tipo == "feixes" then
			local f: Feixes = { beams = {}, intervalo = e.intervalo, duracao = e.duracao, inicio = -100, proximo = os.clock() + 1 }
			for k = 1, e.quantidade do
				-- abrem em leque atrás das costas (+Z é atrás no R15)
				local x = (k - (e.quantidade + 1) / 2) * 0.9
				local base = guardar(nova("Attachment", { Name = "Aura", Position = Vector3.new(x * 0.5, -0.6, tronco.Size.Z * 0.5 + 0.5) }, tronco))
				local topo = guardar(nova("Attachment", { Name = "Aura", Position = Vector3.new(x * 2.2, 5.5, tronco.Size.Z * 0.5 + 1.6) }, tronco))
				table.insert(f.beams, guardar(nova("Beam", {
					Name = "Aura", Attachment0 = base, Attachment1 = topo, Width0 = 0.25, Width1 = 1.4, FaceCamera = true, LightEmission = 1, LightInfluence = 0,
					Color = ColorSequence.new(e.cor), Transparency = NumberSequence.new(1), Texture = TEXTURA.brilho, Enabled = false,
				}, tronco)))
			end
			table.insert(m.feixes, f)
		elseif tipo == "luz" then
			local luz = ligavel(nova("PointLight", { Name = "Aura", Color = e.cor, Range = e.alcance or 8, Brightness = e.brilho or 0.5, Shadows = false }, tronco))
			table.insert(m.luzes, { luz = luz, brilho = e.brilho or 0.5, pulso = e.pulso, piscar = e.piscar == true })
		end
	end
	table.insert(montadas, m)

	local desmontado = false
	return function()
		if desmontado then
			return
		end
		desmontado = true
		local i = table.find(montadas, m)
		if i then
			table.remove(montadas, i)
		end
		for _, inst in criados do
			inst:Destroy()
		end
	end
end

return Auras
