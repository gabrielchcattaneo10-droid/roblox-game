--!strict
-- PEDRA DE ATLAS (Atlas Stone Lift): piloto do novo padrão de execução dos exercícios.
-- Usado por barra.client.luau, em cada tela, para todos os jogadores. Aqui só tem apresentação: quem conta a
-- repetição, o ganho e a falha é o servidor.
--
-- MEDIDAS (R = raio da pedra; o resto em "escala" do corpo):
--   pés          na largura dos ombros, ponta 15 graus para fora, plantados do começo ao fim
--   distância    a pedra fica R + 0,28 na frente dos tornozelos
--   pegada       abraço: palmas nas laterais, um pouco abaixo do meio da pedra, dedos para a frente; quando ela sai
--                do chão as mãos avançam para a frente dela até onde o braço alcança
--   cotovelos    para fora, por fora da pedra
--   tronco       uns 57 graus para a frente embaixo (mais com pedra pequena, menos com pedra grande), reto de costas; 8 graus para trás em pé
--   trajetória   sobe colada no corpo: o centro da pedra fica sempre a (peito + R) da coluna
--   ponto máximo pedra apoiada na parte de cima do peito, joelhos e quadril estendidos
-- A pedra é calculada a partir do tronco (e as mãos, a partir da pedra): enquanto ele segura, os três andam
-- juntos, então ela não flutua, não escapa das mãos e não entra no corpo, com qualquer escala ou músculo.

local Players = game:GetService("Players")

local EfeitosTreino = require(script.Parent:WaitForChild("EfeitosTreino"))

local PedraAtlas = {}

-- FASES da repetição, na ordem: fração do tempo total com carga leve e com carga extrema (no meio, mistura).
-- O tempo total é REPETICAO (4,2 s) vezes a lentidão do peso (1 a 3), o mesmo que o servidor usa.
local FASES = {
	{ nome = "agachar", leve = 0.16, extrema = 0.10 }, -- desce o quadril, braços abertos em volta da pedra
	{ nome = "abracar", leve = 0.07, extrema = 0.10 }, -- fecha os braços e firma a tensão
	{ nome = "tirar", leve = 0.16, extrema = 0.24 }, -- arranca do chão até a altura das coxas
	{ nome = "travar", leve = 0, extrema = 0.07 }, -- o ponto difícil: quase para
	{ nome = "erguer", leve = 0.14, extrema = 0.21 }, -- estende o quadril, tronco fica ereto
	{ nome = "firmar", leve = 0.13, extrema = 0.09 }, -- em pé, pedra no peito
	{ nome = "baixar", leve = 0.17, extrema = 0.10 }, -- volta pelo mesmo caminho até o chão
	{ nome = "soltar", leve = 0.04, extrema = 0.02 }, -- absorve o impacto e abre os braços
	{ nome = "levantar", leve = 0.13, extrema = 0.07 }, -- em pé de novo
}
-- quando falha (o servidor tira ele do aparelho 2,8 s depois), em segundos
local FASES_FALHA = {
	{ nome = "agachar", dura = 0.55 },
	{ nome = "abracar", dura = 0.35 },
	{ nome = "tentar", dura = 1.1 }, -- a pedra mal sai do chão
	{ nome = "cair", dura = 0.12 },
	{ nome = "soltar", dura = 0.18 },
	{ nome = "levantar", dura = 0.5 },
}

local MEIO = 0.42 -- altura (0 = chão, 1 = peito) em que ela trava, na passagem das coxas
local INCLINA = 57 -- graus do tronco para a frente, embaixo, com a pedra média (raio 0,92)
local PARA_TRAS = 8 -- graus do tronco para trás, em pé com a pedra
local ABAIXO_CHAO, ABAIXO_PEITO = 5, 42 -- graus que o abraço passa por baixo do meio da pedra (segura o peso dela)
local OMBRO_AVANCA = 0.3 -- no abraço os ombros vão para a frente (a escápula abre) e a mão alcança mais longe
local PONTA_FORA = math.rad(15)
local CURVA = math.rad(18)

local function suave(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function entre(a: number, b: number, f: number): number
	return a + (b - a) * f
end

-- ------------------------------------------------------------------------------------------------- medidas
-- frente do peito com os músculos de agora, no corpo de verdade
local function medir(personagem: Model, juntas: any): any
	local escala = personagem:GetScale()
	local ut = personagem:FindFirstChild("UpperTorso") :: BasePart?
	local peito = if ut then ut.Size.Z / 2 else 0.55 * escala
	local musculos = personagem:FindFirstChild("Musculos")
	if musculos and ut then
		for _, nome in { "Peitoral_D", "Peitoral_E" } do
			local p = musculos:FindFirstChild(nome)
			if p and p:IsA("BasePart") then
				peito = math.max(peito, p.Size.Z / 2 - ut.CFrame:PointToObjectSpace(p.Position).Z)
			end
		end
	end
	local jo, jc, jm = juntas.RightUpperArm, juntas.RightLowerArm, juntas.RightHand
	local mao = personagem:FindFirstChild("RightHand") :: BasePart?
	return {
		escala = escala,
		peito = peito - 0.06 * escala, -- a carne cede um pouco
		palma = if mao then mao.Size.X * 0.3 else 0.22 * escala,
		dedos = if mao then mao.Size.Y * 0.55 else 0.6 * escala,
		alcance = (jc.c0.Position - jo.c1.Position).Magnitude + (jm.c0.Position - jc.c1.Position).Magnitude,
		ombroX = math.abs(jo.c0.Position.X) + math.abs(jo.c1.Position.X),
	}
end

-- mão com a palma encostada na esfera: "g" sai do centro da pedra para a mão, "f" é para onde os dedos apontam.
-- Na malha, a palma da mão direita olha para -X e os dedos para -Y.
local function maoNa(centro: Vector3, raio: number, g: Vector3, f: Vector3, s: number, palma: number): CFrame
	local g2 = g * math.cos(CURVA) + f * math.sin(CURVA) -- a ponta dos dedos entra um pouco, seguindo a curva
	local x = g2 * s
	local y = -(f - g2 * f:Dot(g2)).Unit
	return CFrame.fromMatrix(centro + g * (raio + palma), x, y)
end

local function distanciaAoSegmento(p: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (p - (a + ab * t)).Magnitude
end

-- ---------------------------------------------------------------------------------------------------- pose
-- em que fase está: nome, andamento dela (0 a 1). "carga" 0 = leve, 1 = extrema
local function faseEm(u: number, carga: number): (string, number)
	for _, f in FASES do
		local d = entre(f.leve, f.extrema, carga)
		if u < d then
			return f.nome, u / d
		end
		u -= d
	end
	return "parado", 0
end

local function faseFalha(t: number): (string, number)
	for _, f in FASES_FALHA do
		if t < f.dura then
			return f.nome, t / f.dura
		end
		t -= f.dura
	end
	return "parado", 0
end

type Pose = { q: number, abraco: number, presa: boolean, tras: number, mergulho: number, esforco: number }

-- q = altura (0 chão, 1 em pé); abraco 0 = braços soltos, 1 = mãos na pedra; presa = a pedra anda com ele;
-- tras = tronco para trás segurando; mergulho = os joelhos cedem; esforco = quanto balança
local function poseDa(fase: string, v: number, carga: number): Pose
	local p: Pose = { q = 1, abraco = 0, presa = false, tras = 0, mergulho = 0, esforco = 0 }
	if fase == "agachar" then
		p.q, p.abraco = 1 - suave(v), 0.75 * suave((v - 0.25) / 0.75)
	elseif fase == "abracar" then
		p.q, p.abraco = 0, 0.75 + 0.25 * suave(v / 0.5)
		-- carga alta: baixa mais um pouco o quadril e enche o peito antes de puxar
		p.mergulho = 0.05 * carga * math.sin(math.pi * v)
		p.esforco = 0.5 * suave((v - 0.5) * 2)
	elseif fase == "tirar" then
		-- pesada: começa quase parada e só depois ganha velocidade
		p.q, p.abraco, p.presa, p.esforco = MEIO * suave(v ^ (1 + 0.7 * carga)), 1, true, 0.5 + 0.5 * v
	elseif fase == "travar" then
		p.q, p.abraco, p.presa, p.esforco = MEIO - 0.025 * carga * math.sin(math.pi * v), 1, true, 1
	elseif fase == "erguer" then
		p.q, p.abraco, p.presa = MEIO + (1 - MEIO) * suave(v ^ (1 + 0.3 * carga)), 1, true
		p.tras, p.esforco = suave((v - 0.5) * 2), 1 - 0.6 * v
	elseif fase == "firmar" then
		p.abraco, p.presa, p.tras, p.esforco = 1, true, 1, 0.4 * (1 - v)
		-- assenta: os joelhos cedem um pouco e travam
		p.mergulho = (0.02 + 0.03 * carga) * math.sin(math.pi * math.min(v / 0.45, 1))
	elseif fase == "baixar" then
		-- controlado no começo; chega no chão com velocidade (mais, quanto mais pesada)
		p.q, p.abraco, p.presa = 1 - entre(suave(v), v ^ 2, 0.35 + 0.5 * carga), 1, true
		p.tras, p.esforco = 1 - suave(v * 2.5), 0.4 * math.sin(math.pi * v)
	elseif fase == "soltar" then
		p.q, p.abraco = 0, 1 - 0.3 * suave(v)
		p.mergulho = (0.02 + 0.05 * carga) * math.sin(math.pi * v)
	elseif fase == "levantar" then
		p.q, p.abraco = suave(v), 0.7 * (1 - suave(v / 0.7))
	elseif fase == "tentar" then
		p.q = 0.16 * math.sin(math.pi * math.min(v * 1.15, 1)) * (0.7 + 0.3 * math.sin(v * 17))
		p.abraco, p.presa, p.esforco = 1, true, 1.3
	elseif fase == "cair" then
		p.q, p.abraco = 0, 1
	end
	return p
end

function PedraAtlas.posar(estado: any, agora: number, raiz: BasePart, lento: number, cadeia: any, plantarPe: any)
	local personagem: Model = estado.personagem
	local juntas = estado.juntas
	local pedra: BasePart? = estado.barra
	local lugar = pedra and pedra:GetAttribute("Lugar")
	local chao = pedra and pedra:GetAttribute("Chao")
	local jRaiz, jCintura = juntas.LowerTorso, juntas.UpperTorso
	if not pedra or typeof(lugar) ~= "CFrame" or typeof(chao) ~= "Vector3" or not jRaiz or not jCintura
		or not juntas.RightUpperArm or not juntas.RightLowerArm or not juntas.RightHand then
		return
	end
	estado.rack = lugar -- muda de altura com o peso
	local raio = pedra.Size.X / 2
	local mem = estado.pedra
	if not mem then
		mem = { fase = "", m = medir(personagem, juntas), efeitos = EfeitosTreino.criar(chao, raio), raio = raio, abre = {} }
		estado.pedra = mem
	end
	local m = mem.m
	local escala = m.escala
	mem.raio += (raio - mem.raio) * 0.15 -- mudou o peso: os pés se ajustam aos poucos
	-- 0 leve, 0,5 a 70% da força, 1 na força máxima
	local carga = math.sqrt(math.clamp((lento - 1) / 2, 0, 1))

	-- em que ponto está
	local t = agora - estado.inicio
	local fase, v = "parado", 0
	if estado.falhaInicio then
		carga = 1
		fase, v = faseFalha(agora - estado.falhaInicio)
	elseif t >= estado.tempos.PRONTO then
		local u = (agora - estado.repInicio) / (estado.tempos.REPETICAO * lento)
		if u >= 0 and u < 1 then
			fase, v = faseEm(u, carga)
		end
	end
	local p = poseDa(fase, v, carga)
	local q = p.q
	PedraAtlas.eventos(mem, fase, carga, chao, raio, pedra.Color, personagem)

	for _, j in juntas do
		j.obj.Transform = CFrame.identity
	end
	local cfRaiz = raiz.CFrame
	local cima, frente, direita = cfRaiz.UpVector, cfRaiz.LookVector, cfRaiz.RightVector

	-- balanço de esforço: lento e pequeno (o corpo procurando o equilíbrio), mais um tremor fino. Vai no
	-- quadril e no tronco, e a pedra e os braços vão junto. Menor enquanto a pedra ainda não saiu do chão.
	local solta = (0.4 + 0.6 * math.clamp(q * 8, 0, 1)) * p.esforco * carga
	local onda = math.sin(agora * 2.3) * 0.6 + math.noise(agora * 1.1, 3.7) * 0.8
	local fino = math.noise(agora * 9, 1.3)
	local respira = if fase == "parado" then math.sin(agora * 1.9) else 0

	-- tronco: o quadril estende depois dos joelhos (as costas quase não mudam de ângulo no começo)
	-- pedra pequena: inclina mais, para não ter que sentar no chão; grande: fica mais ereto
	local relativo = 0.92 - raio / escala
	local inclina = INCLINA + relativo * (if relativo > 0 then 50 else 20)
	local graus = inclina * (1 - suave((q - 0.12) / 0.88)) - PARA_TRAS * p.tras + solta * fino * 0.9 + respira * 0.6
	local rolar = math.rad(solta * onda * 1.6)
	local girarT = CFrame.Angles(-math.rad(graus), 0, rolar)
	local function troncoCom(desloca: Vector3): (CFrame, CFrame)
		local quadril = cfRaiz * jRaiz.c0 * (CFrame.new(desloca) * girarT) * jRaiz.c1:Inverse()
		return quadril, quadril * jCintura.c0 * jCintura.c1:Inverse()
	end
	-- a pedra rola do meio para a parte de cima do peito enquanto sobe
	local noTronco = Vector3.new(0, entre(0.18, 0.24, suave(q)) * escala, -(m.peito + raio))
	-- quadril embaixo: onde o peito encosta na pedra parada no chão. A raiz fica na altura de quem está em pé.
	local _, tronco0 = troncoCom(Vector3.zero)
	local embaixo = cfRaiz:VectorToObjectSpace(lugar.Position - tronco0 * noTronco)
	-- quadril em pé: em cima dos tornozelos, que ficam a R + 0,28 da pedra
	local pesZ = cfRaiz:PointToObjectSpace(lugar.Position).Z + mem.raio + 0.28 * escala
	local emPe = Vector3.new(0, 0, pesZ)
	local sobe = suave(q ^ 0.9)
	local desloca = Vector3.new(embaixo.X, embaixo.Y, embaixo.Z):Lerp(emPe, sobe)
	desloca += Vector3.new(solta * onda * 0.05, -p.mergulho * (if q > 0.5 then 1 else 0) - 0.015 * respira, 0) * escala

	-- pernas: pés plantados na largura dos ombros. O quadril não sobe mais do que as pernas alcançam.
	local ajuste = suave(t / estado.tempos.PEGAR) -- chegando: dois passinhos até a posição
	local quadrilEmPe = cfRaiz * jRaiz.c0 * jRaiz.c1:Inverse()
	local pes = {}
	local excesso = 0
	for i, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local jc, jj, jp = juntas[lado .. "UpperLeg"], juntas[lado .. "LowerLeg"], juntas[lado .. "Foot"]
		if jc and jj and jp then
			local canela = quadrilEmPe * jc.c0 * jc.c1:Inverse() * jj.c0 * jj.c1:Inverse()
			local tornozelo = (canela * jp.c0).Position
			local peLocal = CFrame.new(-tornozelo) * canela * jp.c0 * jp.c1:Inverse()
			local x = cfRaiz:PointToObjectSpace(tornozelo).X
			local passo = suave(math.clamp(t / estado.tempos.PEGAR * 2 - (i - 1), 0, 1))
			local alvo = tornozelo + direita * ((s * math.max(math.abs(x), m.ombroX * 0.92) - x) * passo) - frente * (pesZ * passo)
				+ cima * (0.25 * escala * math.sin(math.pi * passo))
			table.insert(pes, { lado = lado, s = s, alvo = alvo, cf = CFrame.new(alvo) * CFrame.fromAxisAngle(cima, -s * PONTA_FORA * passo) * peLocal })
			local perna = ((jj.c0.Position - jc.c1.Position).Magnitude + (jp.c0.Position - jj.c1.Position).Magnitude) * 0.992
			local quadril = troncoCom(if t < estado.tempos.PEGAR then desloca * ajuste else desloca)
			local d = (quadril * jc.c0).Position - alvo
			local altura = d:Dot(cima)
			local lateral = (d - cima * altura).Magnitude
			excesso = math.max(excesso, altura - math.sqrt(math.max(perna * perna - lateral * lateral, 0.01)))
		end
	end
	if t < estado.tempos.PEGAR then
		desloca *= ajuste
	end
	desloca -= Vector3.new(0, excesso, 0)
	juntas.LowerTorso.obj.Transform = CFrame.new(desloca) * girarT
	local quadril, tronco = troncoCom(desloca)
	for _, pe in pes do
		plantarPe(juntas, quadril, pe.lado, pe.alvo, pe.cf, frente + direita * pe.s * 0.75)
	end
	-- cabeça: olha para a frente embaixo; em pé com a pedra, o queixo sobe um pouco
	if juntas.Head then
		juntas.Head.obj.Transform = CFrame.Angles(math.rad(math.clamp(graus, 0, 90) * 0.45 + 5 * p.tras + 4 * solta), 0, 0)
	end

	-- a pedra: parada no chão, ou apoiada no peito. O giro dela no tronco é o de quando foi pega.
	local naPedra = CFrame.new(tronco * noTronco)
	if p.presa then
		if not mem.giro then
			mem.giro = tronco.Rotation:Inverse() * lugar.Rotation
		end
		naPedra *= tronco.Rotation * mem.giro
		if naPedra.Position.Y < lugar.Position.Y then
			naPedra += Vector3.yAxis * (lugar.Position.Y - naPedra.Position.Y)
		end
	else
		mem.giro = nil
		naPedra = lugar
	end
	estado.alvoBarra = naPedra
	if naPedra.Position.Y > lugar.Position.Y + 0.1 * escala and mem.efeitos.sons.arrasta.IsPlaying then
		mem.efeitos.sons.arrasta:Stop() -- saiu do chão: não arrasta mais
	end

	-- braços: abraçam a pedra o mais para a frente que dá sem o antebraço entrar nela nem a mão no chão
	local centro = naPedra.Position
	local folga = 0.35 * escala * (1 - suave((p.abraco - 0.7) / 0.3)) -- chegando, as mãos passam por fora
	local abaixo = math.rad(entre(ABAIXO_CHAO, ABAIXO_PEITO, suave(q * 1.4)))
	local a0, b0 = tronco.RightVector, tronco:VectorToWorldSpace(Vector3.new(0, -math.sin(abaixo), -math.cos(abaixo)))
	-- cotovelos para fora; em pé, também para baixo
	local polo = tronco:VectorToWorldSpace(Vector3.new(0, entre(0.1, -0.7, suave(q * 1.4)), 0.15))
	local avanca = CFrame.new(0, 0, -OMBRO_AVANCA * escala * suave(p.abraco / 0.75))
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local ombroJ, jc, jm = juntas[lado .. "UpperArm"], juntas[lado .. "LowerArm"], juntas[lado .. "Hand"]
		if not ombroJ or not jc or not jm then
			continue
		end
		local nomes = { lado .. "UpperArm", lado .. "LowerArm", lado .. "Hand" }
		local jo = { obj = ombroJ.obj, c0 = avanca * ombroJ.c0, c1 = ombroJ.c1 }
		local noOmbro = { [nomes[1]] = jo, [nomes[2]] = jc, [nomes[3]] = jm }
		local ombro = (tronco * jo.c0).Position
		local poloLado = a0 * s + polo
		-- solto: braço pendurado (na vertical, mesmo com o tronco inclinado), palma para dentro
		local maoSolta = maoNa(ombro - cima * m.alcance * 0.96 + direita * s * 0.12 * escala, 0, direita * s, -cima, s, 0)
		maoSolta *= CFrame.new(0, -jm.c1.Position.Y, 0)
		local function resolver(mao: CFrame): (CFrame?, CFrame?, CFrame?, number)
			local pulso = (mao * jm.c1).Position
			local tA, tB, cfB = cadeia(noOmbro, tronco, nomes, pulso, poloLado, Vector3.xAxis, false)
			return tA, tB, cfB, (pulso - ombro).Magnitude
		end
		local maoCF = maoSolta
		if p.abraco > 0 then
			local function noAngulo(ang: number): CFrame
				local g = a0 * s * math.cos(ang) + b0 * math.sin(ang)
				local f = b0 * math.cos(ang) - a0 * s * math.sin(ang)
				return maoNa(centro, raio + folga, g, f, s, m.palma)
			end
			local function serve(ang: number): boolean
				local mao = noAngulo(ang)
				local _, _, cfB, longe = resolver(mao)
				if not cfB or longe > m.alcance * 0.985 then
					return false
				end
				local ponta = mao * Vector3.new(s * m.palma, -m.dedos, 0)
				if math.min(ponta.Y, mao.Position.Y - m.palma) < chao.Y + 0.04 then
					return false
				end
				return distanciaAoSegmento(centro, (cfB * jc.c1).Position, (cfB * jm.c0).Position) >= raio + 0.18 * escala
			end
			-- do mais fechado para o mais aberto, de 3 em 3 graus; muda aos poucos de um quadro para o outro
			local melhor = -30
			for graus2 = 75, -30, -3 do
				if serve(math.rad(graus2)) then
					melhor = graus2
					break
				end
			end
			local antes = mem.abre[lado] or melhor
			mem.abre[lado] = antes + (melhor - antes) * 0.2
			maoCF = maoSolta:Lerp(noAngulo(math.rad(mem.abre[lado])), suave(p.abraco / 0.75))
		else
			mem.abre[lado] = nil
		end
		local tA, tB, cfB = resolver(maoCF)
		if tA and tB and cfB then
			-- a torção da mão fica no antebraço, não no pulso
			local cotovelo, pulso = (cfB * jc.c1).Position, (cfB * jm.c0).Position
			local eixo = (pulso - cotovelo).Unit
			local de = (cfB * jm.c0 * jm.c1:Inverse()).RightVector
			local para = maoCF.RightVector
			de, para = de - eixo * de:Dot(eixo), para - eixo * para:Dot(eixo)
			if de.Magnitude > 0.05 and para.Magnitude > 0.05 then
				de, para = de.Unit, para.Unit
				local torcao = math.atan2(de:Cross(para):Dot(eixo), de:Dot(para))
				cfB = CFrame.new(cotovelo) * CFrame.fromAxisAngle(eixo, torcao) * CFrame.new(-cotovelo) * cfB
				local cfA = tronco * jo.c0 * tA * jo.c1:Inverse()
				tB = (cfA * jc.c0):Inverse() * cfB * jc.c1
			end
			jo.obj.Transform = ombroJ.c0:Inverse() * jo.c0 * tA
			jc.obj.Transform = tB
			jm.obj.Transform = ((cfB * jm.c0):Inverse() * maoCF * jm.c1).Rotation
		end
	end
end

-- Sons, poeira e câmera, na entrada de cada fase (o contato e o esforço, não um relógio à parte)
function PedraAtlas.eventos(mem: any, fase: string, carga: number, chao: Vector3, raio: number, cor: Color3, personagem: Model)
	if mem.fase == fase then
		return
	end
	mem.fase = fase
	local e: EfeitosTreino.Efeitos = mem.efeitos
	local meu = personagem == Players.LocalPlayer.Character
	local grave = 1 - 0.35 * carga -- mais pesada = som mais grave
	if fase == "abracar" then
		EfeitosTreino.soltarPoeira(e, 4, 0.2)
	elseif fase == "tirar" or fase == "tentar" then
		EfeitosTreino.tocar(e, "arrasta", 1 + 1.4 * carga, 0.8 * grave, 1.6)
		EfeitosTreino.soltarPoeira(e, math.floor(6 + 14 * carga), 0.3 + 0.3 * carga)
		if carga > 0.45 then
			EfeitosTreino.tocar(e, "esforco", 1.5 + 2 * carga, 0.85)
		end
	elseif fase == "travar" or fase == "erguer" then
		if fase == "erguer" and carga > 0.45 then
			EfeitosTreino.tocar(e, "esforco", 1.5 + 2 * carga, 0.78)
		end
	elseif fase == "soltar" or fase == "cair" then
		e.sons.arrasta:Stop()
		local forca = if fase == "cair" then 0.35 else 0.3 + 0.7 * carga
		EfeitosTreino.tocar(e, "impacto", 0.5 + 1.2 * forca, entre(1, 0.6, forca))
		EfeitosTreino.soltarPoeira(e, math.floor(10 + 34 * forca), 0.4 + 0.8 * forca)
		if forca > 0.4 then
			EfeitosTreino.lascas(chao, raio, cor, math.floor(10 * forca))
		end
		if meu and fase == "soltar" and carga > 0.7 then
			EfeitosTreino.tremerCamera(personagem, 0.16 * carga)
		end
	end
end

-- saiu do aparelho: a pedra volta para o lugar dela e os efeitos somem (a poeira que está no ar termina)
function PedraAtlas.parar(estado: any)
	local lugar = estado.barra and estado.barra:GetAttribute("Lugar")
	if typeof(lugar) == "CFrame" then
		estado.rack = lugar
	end
	EfeitosTreino.soltar(estado.pedra.efeitos)
	estado.pedra = nil
end

return PedraAtlas
