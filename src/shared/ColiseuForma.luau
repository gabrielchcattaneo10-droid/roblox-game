--!strict
-- FORMA DO COLISEU, usada pelo servidor (src/server/Coliseu.luau monta as peças) e pela tela de cada jogador
-- (src/client/Plateia.luau senta a plateia nos degraus). Tudo é um oval: cada volta tem N segmentos retos,
-- e "d" é a distância para fora da borda da arena (d = 0 é a face de dentro do muro da arena).
--
--   muro da arena (pódio)   d 0 .. PODIO, altura ALTURA_PODIO
--   terraço dos nobres      d PODIO .. PODIO + TERRACO, no alto do pódio
--   arquibancada            3 setores de degraus; entre um setor e outro um corredor e uma mureta (balteus)
--   fachada                 d FACHADA .. FACHADA + GROSSURA, três andares de arcos e o ático

local Forma = {}

Forma.CENTRO = Vector3.new(0, -15, 595) -- centro da arena, no nível da areia (no fim da via sacra: Templo.luau)
Forma.A = 78 -- meio comprimento da arena (X)
Forma.B = 52 -- meia largura da arena (Z)
Forma.N = 64 -- segmentos por volta

Forma.PODIO = 3
Forma.ALTURA_PODIO = 8
Forma.TERRACO = 1.6
Forma.FUNDO = 2.6 -- fundo de cada degrau
Forma.ALTURA = 1.7 -- altura de cada degrau
Forma.SETORES = { 8, 8, 6 } -- degraus em cada setor (de baixo para cima)
Forma.CORREDOR = 2.6 -- corredor entre setores
Forma.MURETA = 1.8 -- quanto o setor de cima começa mais alto (a mureta na frente dele)
Forma.GROSSURA = 3.5 -- muro de fora
Forma.ANDAR = 13 -- altura de cada andar de arcos
Forma.ANDARES = 3
Forma.ATICO = 15
Forma.RUINA = { de = 0.58, ate = 0.7 } -- trecho (fração da volta) em que o alto desabou
Forma.ESCADA_CADA = 8 -- escadaria de 8 em 8 segmentos
Forma.VOMITORIO_CADA = 8 -- porta para os túneis (deslocada da escada)

local TAU = math.pi * 2
local DEGRAUS = 0
for _, n in Forma.SETORES do
	DEGRAUS += n
end
Forma.DEGRAUS = DEGRAUS

-- setor (0, 1, 2) do degrau k (0 = o de baixo)
function Forma.setor(k: number): number
	local soma = 0
	for s, n in Forma.SETORES do
		soma += n
		if k < soma then
			return s - 1
		end
	end
	return #Forma.SETORES - 1
end

-- distância onde começa o degrau k e a altura do topo dele
function Forma.degrau(k: number): (number, number)
	local s = Forma.setor(k)
	local d = Forma.PODIO + Forma.TERRACO + k * Forma.FUNDO + s * Forma.CORREDOR
	local topo = Forma.ALTURA_PODIO + 0.6 + (k + 1) * Forma.ALTURA + s * Forma.MURETA
	return d, topo
end

-- primeiro degrau de cada setor
function Forma.primeiro(s: number): number
	local k = 0
	for i = 1, s do
		k += Forma.SETORES[i]
	end
	return k
end

local _, topoUltimo = Forma.degrau(DEGRAUS - 1)
Forma.TOPO_ARQUIBANCADA = topoUltimo
Forma.FACHADA = (Forma.degrau(DEGRAUS - 1)) + Forma.FUNDO + 2.2 -- uma galeria de colunas atrás do último degrau
Forma.ALTURA_TOTAL = Forma.ANDARES * Forma.ANDAR + Forma.ATICO

function Forma.angulo(i: number): number
	return (i - 0.5) / Forma.N * TAU
end

-- ponto do oval "d" para fora da borda da arena, no ângulo t (no chão da arena)
function Forma.ponto(d: number, t: number): Vector3
	return Forma.CENTRO + Vector3.new((Forma.A + d) * math.cos(t), 0, (Forma.B + d) * math.sin(t))
end

-- Referência do segmento i entre d1 e d2: centro no meio, X ao longo da volta, +Z para dentro da arena (a face
-- Front, -Z, olha para fora). Devolve o CFrame no chão e o comprimento do lado de fora (com uma sobra pequena).
function Forma.referencia(i: number, d1: number, d2: number): (CFrame, number)
	local t0, t1 = (i - 1) / Forma.N * TAU, i / Forma.N * TAU
	local dm = (d1 + d2) / 2
	local meio = (Forma.ponto(dm, t0) + Forma.ponto(dm, t1)) / 2
	local fora0, fora1 = Forma.ponto(d2, t0), Forma.ponto(d2, t1)
	local dir = (fora1 - fora0).Unit
	return CFrame.fromMatrix(meio, dir, Vector3.yAxis), (fora1 - fora0).Magnitude + 0.3
end

-- 0 fora da ruína; 1 nas pontas dela; 2 no meio
function Forma.ruina(i: number): number
	local f = (i - 0.5) / Forma.N
	local r = Forma.RUINA
	if f < r.de or f > r.ate then
		return 0
	end
	return if math.abs(f - (r.de + r.ate) / 2) < (r.ate - r.de) / 4 then 2 else 1
end

-- quantos degraus de cima desabaram no segmento i
function Forma.desabados(i: number): number
	local r = Forma.ruina(i)
	return if r == 2 then 9 elseif r == 1 then 5 else 0
end

function Forma.escada(i: number): boolean
	return i % Forma.ESCADA_CADA == 0
end

-- camarotes no meio dos lados compridos: ali não tem degrau comum nos primeiros degraus
Forma.CAMAROTE = { math.floor(0.25 * Forma.N) + 1, math.floor(0.75 * Forma.N) + 1 }
Forma.DEGRAUS_CAMAROTE = 5
function Forma.camarote(i: number): boolean
	for _, c in Forma.CAMAROTE do
		if math.abs(i - c) <= 1 then
			return true
		end
	end
	return false
end

-- portões nas pontas (t = 0 e t = pi): segmentos em que o pódio vira túnel
function Forma.portao(i: number): boolean
	return i == 1 or i == Forma.N or i == Forma.N / 2 or i == Forma.N / 2 + 1
end

return Forma
