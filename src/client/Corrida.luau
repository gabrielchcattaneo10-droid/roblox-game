--!strict
-- ESTEIRA: caminhar e correr (os níveis de velocidade estão em src/shared/Pesos.luau, Pesos.CORRIDA).
-- Quem manda são os pés: cada um pousa na frente, anda para trás colado na lona, sai pela ponta dos dedos e volta pelo
-- ar; as pernas são calculadas até eles. A lona anda exatamente na velocidade do pé apoiado, então o pé não patina.
-- Caminhando há sempre um pé no chão e o quadril sobe no meio do passo; correndo (apoio < metade do ciclo) há o voo,
-- o quadril desce no meio do apoio, o calcanhar sobe para trás e os cotovelos ficam dobrados perto das costelas.
-- "u" são as funções de barra.client.luau.

local Corrida = {}

-- por velocidade (o que está entre duas linhas é a mistura delas). Comprimentos em pernas, ângulos em graus.
--   passos por minuto; apoio = parte do ciclo com o pé na lona; passada = quanto o pé anda na lona; frente = parte dela
--   que fica à frente do quadril; levanta = altura do pé no ar; baixa = quanto o quadril desce; sobe = sobe e desce do
--   quadril (+ alto no meio do apoio, - baixo); ponta = calcanhar no ar ao sair; ar = o mesmo no meio do voo; pousa =
--   ponta do pé para cima ao pousar; inclina = tronco; braco = balanço, atras = o meio dele; cotovelo; giro = quadril
local COLUNAS = { "kmh", "passos", "apoio", "passada", "frente", "levanta", "baixa", "sobe", "ponta", "ar", "pousa", "inclina", "braco", "atras", "cotovelo", "giro" }
local ANDAMENTOS = {
	{ 4, 84, 0.64, 0.60, 0.5, 0.07, 0.045, 0.015, 26, 22, 14, 1, 13, 1, 12, 4 },
	{ 5.5, 104, 0.62, 0.74, 0.5, 0.09, 0.06, 0.02, 32, 28, 17, 2, 17, -1, 11, 5 },
	{ 7, 126, 0.58, 0.86, 0.5, 0.12, 0.08, 0.02, 36, 34, 18, 4, 21, -5, 30, 7 },
	{ 9, 150, 0.42, 0.62, 0.45, 0.26, 0.09, -0.035, 34, 48, 6, 5, 24, -16, 58, 6 },
	{ 12, 162, 0.36, 0.72, 0.43, 0.36, 0.1, -0.045, 38, 62, 5, 7, 30, -18, 62, 7 },
	{ 15, 172, 0.32, 0.80, 0.42, 0.45, 0.11, -0.05, 42, 74, 4, 9, 35, -20, 64, 8 },
	{ 18, 182, 0.29, 0.86, 0.41, 0.53, 0.12, -0.05, 45, 84, 2, 11, 40, -21, 66, 9 },
	{ 22, 196, 0.26, 0.92, 0.40, 0.62, 0.13, -0.05, 48, 94, 0, 14, 46, -21, 68, 10 },
}

local function andamento(kmh: number): { [string]: number }
	local a, b = ANDAMENTOS[1], ANDAMENTOS[#ANDAMENTOS]
	for i = 1, #ANDAMENTOS - 1 do
		if kmh >= ANDAMENTOS[i][1] and kmh <= ANDAMENTOS[i + 1][1] then
			a, b = ANDAMENTOS[i], ANDAMENTOS[i + 1]
		end
	end
	local f = if b[1] > a[1] then math.clamp((kmh - a[1]) / (b[1] - a[1]), 0, 1) else 0
	local r = {}
	for i, nome in COLUNAS do
		r[nome] = a[i] + (b[i] - a[i]) * f
	end
	return r
end

local function suave(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- o pé na parte "p" do ciclo (0 = pousou): quanto está à frente do quadril, a altura (pernas) e a ponta (graus, + para cima)
local function pe(a: { [string]: number }, p: number): (number, number, number)
	local d, s = a.apoio, a.passada
	if p < d then
		local q = p / d
		return s * (a.frente - q), 0, a.pousa * (1 - suave(q / 0.2)) - a.ponta * suave((q - 0.55) / 0.45)
	end
	local t = (p - d) / (1 - d)
	-- volta para a frente; sai e chega já andando para trás, como a lona
	local v = -s * math.min((1 - d) / d, 1.1)
	local t2, t3 = t * t, t * t * t
	local x = s * (a.frente - 1) * (2 * t3 - 3 * t2 + 1) + s * a.frente * (3 * t2 - 2 * t3) + v * (2 * t3 - 3 * t2 + t)
	local angulo = if t < 0.3 then -a.ponta + (a.ponta - a.ar) * suave(t / 0.3) else -a.ar + (a.ar + a.pousa) * suave((t - 0.3) / 0.7)
	return x, a.levanta * math.sin(math.pi * t ^ 0.85) ^ 1.3, angulo
end

function Corrida.posar(estado: any, agora: number, raiz: BasePart, u: any)
	local juntas, tempos, personagem = estado.juntas, estado.tempos, estado.personagem
	for _, j in juntas do
		j.obj.Transform = CFrame.identity
	end
	local m, lona = u.medidas(estado), estado.barra
	local jRaiz = juntas.LowerTorso
	if not m or not lona or not jRaiz then
		return
	end
	local L = m.perna
	local dt = math.min(agora - (estado.ultimoT or agora), 0.1)
	estado.ultimoT = agora
	-- mudou a velocidade: chega nela aos poucos, passando da caminhada para a corrida no caminho
	local peso = personagem:GetAttribute("Peso")
	local alvo = if typeof(peso) == "number" then peso else 5.5
	local kmh = estado.kmh or alvo
	kmh += math.clamp(alvo - kmh, -7 * dt, 7 * dt)
	estado.kmh = kmh
	local a = andamento(kmh)
	local r = u.suave((agora - estado.inicio - tempos.PEGAR) / tempos.TIRAR) -- 0 parado, 1 no ritmo
	-- FALHOU (rápido demais): a lona leva ele para trás, os braços se abrem, ela freia e ele para, curvado, sem ar
	local tropeca, ofega = 0, 0
	if estado.falhaInicio then
		local t = agora - estado.falhaInicio
		tropeca = suave(t / 0.6) * (1 - suave((t - 1.1) / 0.5))
		ofega = suave((t - 1.2) / 0.7)
		r *= 1 - suave((t - 0.8) / 0.7)
		estado.atraso = 0.5 * L * suave(t / 1.2)
	end
	local ciclo = a.passos / 120 * (0.35 + 0.65 * r) -- ciclos (dois passos) por segundo
	if r <= 0 then
		ciclo = 0
	end
	estado.fase = ((estado.fase or 0) + dt * ciclo) % 1
	estado.velocidadeLona = a.passada * r * L * ciclo / a.apoio -- studs por segundo: a do pé apoiado
	for _, nome in { "passada", "levanta", "baixa", "sobe", "ponta", "ar", "pousa", "inclina", "braco", "atras", "cotovelo", "giro" } do
		a[nome] *= r
	end

	local cfRaiz = raiz.CFrame
	local cima, frente, direita = cfRaiz.UpVector, cfRaiz.LookVector, cfRaiz.RightVector
	local topo = lona.Position.Y + lona.Size.Y / 2
	local onda = 2 * math.pi * estado.fase :: number -- 0 = o pé direito pousa
	local meioApoio = onda - math.pi * a.apoio -- 0 = no meio do apoio do direito
	local tras = cfRaiz:VectorToWorldSpace(Vector3.new(0, 0, estado.atraso or 0))

	-- onde os pés estão, a partir do corpo parado em pé
	local emPe = u.filho(cfRaiz, jRaiz, CFrame.identity)
	local pes = {}
	local quadrilY, sobeAte = 0, math.huge
	for _, lado in { "Right", "Left" } do
		local jc, jj, jp = juntas[lado .. "UpperLeg"], juntas[lado .. "LowerLeg"], juntas[lado .. "Foot"]
		local parte = personagem:FindFirstChild(lado .. "Foot") :: BasePart?
		if not jc or not jj or not jp or not parte then
			return
		end
		local canela = u.filho(u.filho(emPe, jc, CFrame.identity), jj, CFrame.identity)
		local reto = u.filho(canela, jp, CFrame.identity) -- o pé parado
		local tornozelo = (canela * jp.c0).Position
		local noPe = reto:PointToObjectSpace(tornozelo)
		local p = (estado.fase + (if lado == "Right" then 0 else 0.5)) % 1
		local x, altura, angulo = pe(a, p)
		-- o pé gira em volta do calcanhar (ponta para cima) ou da ponta (calcanhar para cima), que fica na lona
		local apoio = Vector3.new(0, -parte.Size.Y / 2, if angulo > 0 then parte.Size.Z / 2 else -parte.Size.Z / 2)
		local v = noPe - apoio
		local girado = CFrame.Angles(math.rad(angulo), 0, 0) * v
		local quadrilX = (emPe * jc.c0).Position
		quadrilY = quadrilX.Y - tornozelo.Y + v.Y + topo -- altura do quadril com a perna reta e o pé na lona
		local s = if lado == "Right" then 1 else -1
		local ponto = tornozelo + frente * (x * L - (girado.Z - v.Z)) + tras - direita * s * 0.05 * L * r * (if kmh > 8 then 1 else 0.4)
		ponto = Vector3.new(ponto.X, topo + altura * L + girado.Y, ponto.Z)
		if p < a.apoio then
			local longe = x * L - (girado.Z - v.Z)
			sobeAte = math.min(sobeAte, ponto.Y + math.sqrt(math.max((L * 0.995) ^ 2 - longe * longe, 0)))
		end
		pes[lado] = { ponto = ponto, cf = CFrame.new(ponto) * CFrame.fromAxisAngle(direita, math.rad(angulo)) * (CFrame.new(-tornozelo) * reto) }
	end

	-- quadril: altura (nunca mais alto do que a perna apoiada alcança), vai para o lado do pé apoiado, gira com a passada
	local altura = math.min(quadrilY + (a.sobe * math.cos(2 * meioApoio) - a.baixa - 0.05 * ofega) * L, sobeAte)
	local atual = (emPe * juntas.RightUpperLeg.c0).Position.Y
	local giro = math.rad(a.giro) * math.cos(onda)
	local cai = math.rad(2.5 * r) * math.cos(meioApoio)
	local desvio = Vector3.new(0.02 * L * r * math.cos(meioApoio), altura - atual, estado.atraso or 0)
	local tRaiz = CFrame.new(desvio) * CFrame.Angles(0, giro, 0) * CFrame.Angles(-math.rad(a.inclina) * 0.35, 0, cai)
	u.por(juntas, "LowerTorso", tRaiz)
	local quadril = u.filho(cfRaiz, jRaiz, tRaiz)
	for lado, alvoPe in pes do
		u.plantarPe(juntas, quadril, lado, alvoPe.ponto, alvoPe.cf, frente)
	end

	-- tronco: os ombros giram ao contrário do quadril; a cabeça fica parada, olhando para a frente
	local bambo = math.sin(agora * 13) * 7 * tropeca
	local respira = math.sin(agora * 7) * 2.5 * ofega
	local curva = a.inclina * 0.65 - 12 * tropeca + 30 * ofega + respira
	u.por(juntas, "UpperTorso", CFrame.Angles(-math.rad(curva), 0, 0) * CFrame.Angles(0, -giro * 1.9, -cai + math.rad(bambo)))
	u.por(juntas, "Head", CFrame.Angles(math.rad(a.inclina * 0.9 - 6 * tropeca + 14 * ofega), giro * 0.9, 0))

	-- braços: cada um com a perna do outro lado; o cotovelo fecha na frente e abre atrás
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local vai = -s * math.cos(onda) -- 1 = todo à frente
		local dobrado = math.clamp((a.cotovelo - 16) / 44, 0, 1) -- 0 caminhando, 1 correndo
		local ombro = a.atras + a.braco * vai + 28 * ofega
		u.por(juntas, lado .. "UpperArm", CFrame.Angles(math.rad(ombro), 0, s * math.rad(-6 * dobrado * r + 42 * tropeca)) * CFrame.Angles(0, s * math.rad(14 * dobrado), 0))
		u.girar(juntas, lado .. "LowerArm", (a.cotovelo + (6 + 8 * dobrado) * r * vai) * (1 - 0.4 * tropeca) + 6, 0)
		u.fecharMao(personagem, lado, 0.5 * dobrado)
	end
end

-- a lona: as faixas andam para trás, saem pela ponta e voltam pela frente. O lugar delas sai sempre da lona e da ordem
-- na lista (antes era a partir de onde a faixa estava ao entrar: elas iam parar fora da esteira)
function Corrida.moverLona(estado: any)
	local faixas, lona = estado.faixas, estado.barra
	if not faixas or #faixas == 0 or not lona then
		return
	end
	local agora = os.clock()
	local dt = math.min(agora - (estado.lonaT or agora), 0.1)
	estado.lonaT = agora
	local comprimento = lona.Size.Z - 0.1
	estado.lonaAndou = ((estado.lonaAndou or 0) + (estado.velocidadeLona or 0) * dt) % comprimento
	for k, faixa in faixas do
		local z = ((k - 0.5) * comprimento / #faixas + estado.lonaAndou) % comprimento - comprimento / 2
		faixa.CFrame = lona.CFrame * CFrame.new(0, 0.035, z)
	end
end

do -- conferência rápida: o pé não pula ao pousar nem ao sair, em nenhuma velocidade
	for kmh = 4, 22, 0.5 do
		local a = andamento(kmh)
		for _, p in { 0, a.apoio } do
			local x1, h1, g1 = pe(a, (p - 1e-4) % 1)
			local x2, h2, g2 = pe(a, p)
			assert(math.abs(x1 - x2) < 0.01 and math.abs(h1 - h2) < 0.01 and math.abs(g1 - g2) < 1, "Corrida: o pé pula a " .. kmh)
		end
	end
end

return Corrida
