--!strict
-- CONFIGURAÇÃO DOS MÚSCULOS (mude aqui, sem mexer na lógica de src/server/Corpo.luau).
--
-- Cada músculo é uma malha independente e cartunesca (por lado nos simétricos), esculpida por tools/musculos/pecas.py
-- sobre a pele do corpo "Man"; as peças de cada grupo vêm de MusculosMalhas. Cada peça é um MeshPart preso na
-- parte do corpo (gira e dobra junto com ela). As "formas" daqui são do sistema antigo (regioes.py). A peça
-- começa pequena e escondida dentro do corpo (progresso 0 = invisível) e cresce até o tamanho máximo
-- (progresso 1 = o mesh inteiro, para fora do corpo).
--
-- Medidas em studs, no corpo padrão "Man" R15 (todo jogador nasce com ele, veja AVATAR). Eixos da parte do corpo
-- com o personagem em pé: X = para a direita dele, Y = para cima, Z = para TRÁS (a frente é -Z).
--
-- Campos de cada peça:
--   nome         nome da peça (com simetrico = true vira <nome>_D e <nome>_E)
--   parte        parte do corpo onde prende. Em peças simétricas, sem o lado: "UpperArm" vira
--                RightUpperArm / LeftUpperArm. UpperTorso, LowerTorso e Head não têm lado.
--   simetrico    true = cria duas peças, a direita como está aqui e a esquerda espelhada (X invertido)
--   offset       onde fica o CENTRO da peça no meio do caminho (50%), em relação ao centro da parte (e o giro)
--   tamanho      tamanho da peça no MEIO do caminho (50%)
--   escalaMinima tamanho no começo (multiplica "tamanho"); pequeno o bastante para ficar dentro do corpo
--   escalaMaxima tamanho no fim (100%), também multiplicando "tamanho"
--   crescer      (opcional) quanto cada eixo (X, Y, Z) acompanha a escala até o meio: 1 = tudo, 0 = fica no
--                tamanho do meio (ex.: o peitoral já nasce com o contorno e cresce em espessura)
--   meshId       "rbxassetid://..." do seu mesh (vazio = placeholder elipsoide)
--   textureId    "rbxassetid://..." da textura (vazio = só a cor da pele)
--   meshIdEsquerda / textureIdEsquerda  (opcional) mesh/textura da peça esquerda, se não for o mesmo
--
-- Para usar um mesh com SurfaceAppearance (normal map de fibras e veias), coloque o MeshPart pronto em
-- ServerStorage > ModelosMusculos com o nome da peça (ex.: "Biceps_D", "Biceps_E" ou só "Biceps"): ele tem
-- prioridade sobre o meshId.

local Config = {}

-- O avatar com que TODO jogador nasce: o corpo padrão "Man" do Roblox (não o bloco liso), uma cor de pele só.
-- partes = IDs das partes do corpo no catálogo (0 = corpo bloco).
Config.AVATAR = {
	partes = { Torso = 86500008, LeftArm = 86500036, RightArm = 86500054, LeftLeg = 86500064, RightLeg = 86500078 },
	corPele = Color3.fromRGB(234, 184, 146),
	-- pinta o LowerTorso (e os glúteos, que copiam a cor dele). nil = sem short: no corpo padrão o LowerTorso é
	-- uma faixa fina que quase não aparece, então os glúteos vermelhos ficavam soltos na pele
	corShort = nil :: Color3?,
}

Config.TEMPO_CRESCER = 0.8 -- segundos da animação de crescer
-- No começo o centro da peça fica mais para dentro do corpo (essa fração do offset) e vai para o offset
-- conforme cresce: assim ela "sai de dentro" do corpo.
Config.RECUO_INICIAL = 0.8 -- perto de 1: começa a aparecer cedo (uns 10%); 0.5 só aparecia perto dos 45%
-- Três fases: no começo pequeno (escondido), no MEIO (50%) o "tamanho" de cada peça (o físico grande, mas
-- normal) e no FIM (100%) gigante. Entre elas o tamanho anda em linha reta.
Config.ESCALA_MINIMA = 0.25
Config.ESCALA_MAXIMA = 1.12 -- 100%: 1,12 vez o tamanho do meio (e o corpo ainda cresce, veja CRESCER_ALTURA)
-- no gigante as peças também se afastam do centro da parte (o corpo inteiro fica mais volumoso, e elas não
-- afundam umas nas outras): 1,15 = o centro vai 15% mais para fora
Config.AFASTAR_NO_FIM = 1.03
-- O corpo inteiro cresce junto com a média dos músculos, mais em altura que em largura (alto e forte, não gordo):
-- 100% em tudo = 35% mais alto e só 3% mais largo (os músculos de cima dão a largura; a cintura fica fina)
Config.CRESCER_ALTURA = 0.35
Config.CRESCER_LARGURA = 0.03

export type Peca = {
	nome: string,
	parte: string,
	simetrico: boolean?,
	offset: CFrame,
	tamanho: Vector3,
	escalaMinima: number?,
	escalaMaxima: number?,
	crescer: Vector3?,
	meshId: string?,
	textureId: string?,
	meshIdEsquerda: string?,
	textureIdEsquerda: string?,
}

export type Grupo = {
	id: string,
	nome: string, -- como aparece na tela
	cor: Color3, -- cor da barra na tela
	musculos: { string }, -- cabeças de músculo (src/shared/Musculos.luau) cuja média é o progresso do grupo
	-- as cabeças anatômicas do grupo: NÃO viram peças no jogo, só servem para tools/musculos/regioes.py esculpir
	-- a malha contínua da região (com as divisões em sulco na própria superfície)
	formas: { Peca },
	-- o que o jogo cria: uma malha contínua por grupo (por lado nos braços e pernas), de MusculosMalhas
	pecas: { Peca },
}

-- Cada cabeça de músculo é uma peça (formato e posição tirados da anatomia real). Atalho:
--   M(nome, parte, simetrico, posição, tamanho, {giroX, giroY, giroZ em graus})
local function M(nome: string, parte: string, simetrico: boolean, pos: Vector3, tamanho: Vector3, giro: { number }?): Peca
	local g = giro or { 0, 0, 0 }
	return {
		nome = nome,
		parte = parte,
		simetrico = simetrico,
		offset = CFrame.new(pos) * CFrame.Angles(math.rad(g[1]), math.rad(g[2]), math.rad(g[3])),
		tamanho = tamanho,
	}
end
local V = Vector3.new

local grupos: any = {
	{
		-- leque que sai do esterno e da clavícula e converge para o úmero (na axila): a porção clavicular em cima,
		-- a esternal (maior) embaixo com a borda inferior marcada; sulco no meio (esterno)
		id = "Peitoral", nome = "Peitoral", cor = Color3.fromRGB(235, 87, 87),
		musculos = { "PeitoralClavicular", "PeitoralEsternal" },
		formas = {
			M("PeitoralEsternal", "UpperTorso", true, V(0.47, 0.38, -0.56), V(1.05, 0.85, 0.56), { 0, -14, 10 }),
			M("PeitoralClavicular", "UpperTorso", true, V(0.5, 0.78, -0.5), V(0.95, 0.44, 0.44), { 0, -14, 16 }),
			M("PeitoralAbdominal", "UpperTorso", true, V(0.45, 0.04, -0.5), V(0.75, 0.22, 0.3), { 0, -14, 14 }),
		},
	},
	{
		-- trapézio em losango (do pescoço ao meio das costas; a parte de cima desce inclinada até o ombro),
		-- dorsais em "V" (largos embaixo da axila, afinando até a lombar), redondo maior perto da axila e os
		-- eretores da espinha (duas colunas na lombar)
		id = "Costas", nome = "Costas", cor = Color3.fromRGB(155, 81, 224),
		musculos = { "Dorsal", "Trapezio", "TrapezioSuperior" },
		formas = {
			M("TrapezioSuperior", "UpperTorso", true, V(0.38, 1.0, 0.08), V(0.9, 0.56, 0.88), { 0, 0, -25 }),
			M("TrapezioMedio", "UpperTorso", false, V(0, 0.62, 0.53), V(1.1, 0.9, 0.26)),
			M("TrapezioInferior", "UpperTorso", false, V(0, -0.05, 0.55), V(0.62, 0.9, 0.28)),
			M("Dorsal", "UpperTorso", true, V(0.56, 0.05, 0.46), V(0.82, 1.6, 0.5), { 0, 14, -18 }),
			M("DorsalSuperior", "UpperTorso", true, V(0.74, 0.35, 0.36), V(0.42, 0.75, 0.42), { 0, 25, -12 }),
			M("Romboide", "UpperTorso", true, V(0.25, 0.5, 0.58), V(0.3, 0.5, 0.24), { 0, 0, 20 }),
			M("Infraespinhal", "UpperTorso", true, V(0.55, 0.48, 0.52), V(0.45, 0.42, 0.34), { 0, 15, -10 }),
			M("RedondoMaior", "UpperTorso", true, V(0.78, 0.6, 0.45), V(0.48, 0.36, 0.42), { 0, 0, -25 }),
			M("Eretor", "UpperTorso", true, V(0.17, -0.55, 0.55), V(0.28, 0.6, 0.24)),
			M("EretorBaixo", "UpperTorso", true, V(0.17, -0.92, 0.52), V(0.27, 0.35, 0.22)),
			M("Lombar", "UpperTorso", false, V(0, -0.85, 0.56), V(0.22, 0.32, 0.12), { 0, 0, 45 }),
		},
	},
	{
		-- deltoide: as 3 porções cobrem o ombro (anterior na frente, lateral por fora, posterior atrás) e descem
		-- afinando até o meio do braço
		id = "Ombros", nome = "Ombros", cor = Color3.fromRGB(242, 153, 74),
		musculos = { "DeltoideAnterior", "DeltoideLateral", "DeltoidePosterior" },
		formas = {
			M("DeltoideLateral", "UpperArm", true, V(0.32, 0.38, 0), V(0.75, 1.1, 1.0), { 0, 0, 8 }),
			M("DeltoideAnterior", "UpperArm", true, V(0.03, 0.38, -0.34), V(0.98, 1.02, 0.62), { -8, 0, 0 }),
			M("DeltoidePosterior", "UpperArm", true, V(0.03, 0.38, 0.34), V(0.98, 1.02, 0.62), { 8, 0, 0 }),
		},
	},
	{
		-- bíceps na frente do braço: cabeça longa (lado de fora) e curta (lado de dentro), o pico no meio e o
		-- tendão fino perto do cotovelo
		id = "Biceps", nome = "Bíceps", cor = Color3.fromRGB(242, 201, 76),
		musculos = { "BicepsLongo", "BicepsCurto" },
		formas = {
			M("BicepsLongo", "UpperArm", true, V(0.13, -0.15, -0.38), V(0.54, 0.98, 0.54)),
			M("BicepsCurto", "UpperArm", true, V(-0.18, -0.18, -0.38), V(0.5, 0.88, 0.5)),
			M("Braquial", "UpperArm", true, V(0.3, -0.38, -0.12), V(0.3, 0.5, 0.36)),
		},
	},
	{
		-- tríceps atrás do braço em ferradura: cabeça lateral (fora, mais alta), longa (dentro, a maior) e a
		-- medial embaixo, perto do cotovelo
		id = "Triceps", nome = "Tríceps", cor = Color3.fromRGB(230, 170, 60),
		musculos = { "TricepsLongo", "TricepsLateral", "TricepsMedial" },
		formas = {
			M("TricepsLateral", "UpperArm", true, V(0.22, 0.0, 0.38), V(0.54, 0.92, 0.5)),
			M("TricepsLongo", "UpperArm", true, V(-0.15, -0.02, 0.4), V(0.58, 1.08, 0.52)),
			M("TricepsMedial", "UpperArm", true, V(0, -0.48, 0.36), V(0.55, 0.32, 0.3)),
		},
	},
	{
		-- antebraço: braquiorradial (lado do polegar), flexores (frente/dentro) e extensores (trás/fora), grossos
		-- perto do cotovelo e afinando até o pulso
		id = "Antebracos", nome = "Antebraços", cor = Color3.fromRGB(200, 160, 90),
		musculos = { "Braquiorradial", "FlexoresAntebraco", "ExtensoresAntebraco" },
		formas = {
			M("Braquiorradial", "LowerArm", true, V(0.25, 0.22, -0.28), V(0.54, 0.88, 0.56), { 0, 0, 6 }),
			M("Flexores", "LowerArm", true, V(-0.15, 0.2, -0.32), V(0.6, 0.86, 0.52), { 0, 0, -6 }),
			M("Extensores", "LowerArm", true, V(0.08, 0.18, 0.38), V(0.72, 0.88, 0.52)),
		},
	},
	{
		-- reto abdominal em 8 gomos (4 pares, a linha alba no meio), oblíquos nos lados da cintura e o serrátil
		-- (dentes) embaixo da axila
		id = "Abdomen", nome = "Abdômen", cor = Color3.fromRGB(111, 207, 151),
		musculos = { "Abdomen", "Obliquos" },
		formas = {
			M("Abdomen1", "UpperTorso", true, V(0.19, -0.06, -0.53), V(0.38, 0.3, 0.2)),
			M("Abdomen2", "UpperTorso", true, V(0.19, -0.35, -0.53), V(0.38, 0.3, 0.2)),
			M("Abdomen3", "UpperTorso", true, V(0.19, -0.64, -0.52), V(0.37, 0.3, 0.19)),
			M("Abdomen4", "UpperTorso", true, V(0.18, -0.92, -0.5), V(0.33, 0.3, 0.17)),
			M("Obliquo", "UpperTorso", true, V(0.6, -0.5, -0.32), V(0.3, 0.95, 0.4), { 0, -35, -3 }),
			M("Serratil1", "UpperTorso", true, V(0.66, 0.24, -0.4), V(0.34, 0.13, 0.26), { 0, -35, 28 }),
			M("Serratil2", "UpperTorso", true, V(0.64, 0.08, -0.42), V(0.34, 0.13, 0.26), { 0, -35, 28 }),
			M("Serratil3", "UpperTorso", true, V(0.62, -0.08, -0.43), V(0.32, 0.13, 0.25), { 0, -35, 28 }),
			M("Serratil4", "UpperTorso", true, V(0.6, -0.24, -0.43), V(0.3, 0.13, 0.24), { 0, -35, 28 }),
			M("Digitacao1", "UpperTorso", true, V(0.5, -0.45, -0.46), V(0.24, 0.16, 0.22), { 0, -30, -28 }),
			M("Digitacao2", "UpperTorso", true, V(0.5, -0.65, -0.45), V(0.24, 0.16, 0.22), { 0, -30, -28 }),
			M("Digitacao3", "UpperTorso", true, V(0.49, -0.85, -0.43), V(0.22, 0.16, 0.2), { 0, -30, -28 }),
		},
	},
	{
		-- glúteo máximo (grande, redondo, do quadril até o começo da coxa) e o médio no lado do quadril
		id = "Gluteos", nome = "Glúteos", cor = Color3.fromRGB(86, 204, 242),
		musculos = { "Gluteo" },
		formas = {
			M("GluteoMaximo", "LowerTorso", true, V(0.42, -0.25, 0.5), V(0.9, 0.85, 0.55), { -10, 0, 0 }),
			M("GluteoMedio", "LowerTorso", true, V(0.72, 0.05, 0.25), V(0.4, 0.45, 0.5)),
		},
	},
	{
		-- quadríceps: vasto lateral (fora, o maior), reto femoral (meio da frente, comprido), vasto medial (gota
		-- dentro, perto do joelho) e os adutores no lado de dentro da coxa
		id = "Quadriceps", nome = "Quadríceps", cor = Color3.fromRGB(60, 170, 230),
		musculos = { "RetoFemoral", "VastoLateral", "VastoMedial", "Adutores" },
		formas = {
			M("VastoLateral", "UpperLeg", true, V(0.28, 0.05, -0.2), V(0.56, 1.75, 0.88), { 0, 0, 4 }),
			M("RetoFemoral", "UpperLeg", true, V(0.02, 0.2, -0.42), V(0.52, 1.65, 0.5)),
			M("VastoMedial", "UpperLeg", true, V(-0.22, -0.55, -0.36), V(0.52, 0.78, 0.52), { 0, 0, -15 }),
			M("Adutores", "UpperLeg", true, V(-0.3, 0.35, 0), V(0.4, 1.15, 0.78), { 0, 0, -8 }),
			M("Sartorio", "UpperLeg", true, V(-0.05, 0.0, -0.42), V(0.16, 1.7, 0.16), { 0, 0, -22 }),
			M("TensorFascia", "UpperLeg", true, V(0.32, 0.72, -0.12), V(0.3, 0.45, 0.36)),
		},
	},
	{
		-- posteriores da coxa: bíceps femoral (fora) e semitendinoso (dentro)
		id = "Posteriores", nome = "Posteriores", cor = Color3.fromRGB(70, 140, 220),
		musculos = { "BicepsFemoral", "Semitendinoso" },
		formas = {
			M("BicepsFemoral", "UpperLeg", true, V(0.18, 0.0, 0.42), V(0.55, 1.65, 0.54)),
			M("Semitendinoso", "UpperLeg", true, V(-0.18, 0.0, 0.42), V(0.55, 1.6, 0.54)),
		},
	},
	{
		-- panturrilha: gastrocnêmio com 2 cabeças no alto (a de dentro maior e mais baixa), o sóleo embaixo
		-- delas (mais largo) e o tibial anterior na frente da canela
		id = "Panturrilhas", nome = "Panturrilhas", cor = Color3.fromRGB(47, 128, 237),
		musculos = { "GastrocnemioMedial", "GastrocnemioLateral", "Soleo", "TibialAnterior" },
		formas = {
			M("GastrocnemioMedial", "LowerLeg", true, V(-0.17, 0.2, 0.4), V(0.55, 0.9, 0.56)),
			M("GastrocnemioLateral", "LowerLeg", true, V(0.17, 0.28, 0.38), V(0.5, 0.8, 0.5)),
			M("Soleo", "LowerLeg", true, V(0, -0.22, 0.38), V(0.85, 0.7, 0.42)),
			M("TibialAnterior", "LowerLeg", true, V(0.15, 0.15, -0.42), V(0.4, 1.0, 0.34)),
		},
	},
}

-- as peças de cada grupo: os músculos esculpidos por tools/musculos/pecas.py (onde ficam e o tamanho, no meio do
-- caminho). Grupo que ainda não tem músculo esculpido fica sem peça (o progresso conta igual).
local Malhas = require(script.Parent.MusculosMalhas) :: any
for _, grupo in grupos do
	grupo.pecas = {}
	for _, m in Malhas[grupo.id] or {} do
		table.insert(grupo.pecas, { nome = m.nome, parte = m.parte, simetrico = m.simetrico, offset = CFrame.new(m.centro), tamanho = m.tamanho, crescer = m.crescer })
	end
end
Config.GRUPOS = grupos :: { Grupo }

Config.POR_ID = {} :: { [string]: Grupo }
for _, grupo in Config.GRUPOS do
	Config.POR_ID[grupo.id] = grupo
end

-- Nome do atributo do jogador com o progresso (0 a 1) do grupo: a tela lê daqui.
function Config.atributo(id: string): string
	return "Progresso_" .. id
end

return Config
