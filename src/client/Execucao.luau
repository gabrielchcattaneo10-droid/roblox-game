--!strict
-- PADRÃO DE EXECUÇÃO dos exercícios (o mesmo da PedraAtlas.luau, para os outros aparelhos de barra.client.luau):
--   * cada repetição tem a parte do ESFORÇO e a da VOLTA. Leve: fluida. Pesada: o esforço dura mais, começa
--     devagar, quase para no ponto difícil e termina firme; a volta é controlada.
--   * o esforço aparece no corpo como um balanço lento e pequeno (um lado sobe antes do outro) que entra ANTES de
--     calcular as mãos: a barra inclina e as mãos vão junto, sem sair dela.
--   * som, poeira e câmera saem nos momentos de contato e de esforço.
-- O tempo total da repetição não muda (é o que o servidor confere).

local Players = game:GetService("Players")

local EfeitosTreino = require(script.Parent:WaitForChild("EfeitosTreino"))

local Execucao = {}

-- em que parte da repetição está o esforço: nestes é na volta (SUBIR: empurrar do peito, levantar do agachamento);
-- nos outros é na ida (DESCER: puxar, empurrar, enrolar)
local ESFORCO_NA_VOLTA: { [string]: boolean } = { Supino = true, SupinoHalteres = true, SupinoInclinado = true, Agachamento = true }
-- barra que bate no chão no fim da repetição
local BATE_NO_CHAO: { [string]: boolean } = { LevantamentoTerra = true, Arremesso = true, ColunaHercules = true }
local SEM_METAL: { [string]: boolean } = { AbdominalSolo = true, Corrida = true }

local function suave(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 = leve, 0,5 a 70% da força, 1 na força máxima ("lento" vem de Pesos.dificuldade: 1 a 3)
function Execucao.carga(lento: number): number
	return math.sqrt(math.clamp((lento - 1) / 2, 0, 1))
end

-- andamento do esforço (0 a 1): com carga, arranca devagar, trava a 45% do caminho e termina
local function esforco(u: number, carga: number): number
	local pesado
	if u < 0.45 then
		pesado = 0.45 * suave((u / 0.45) ^ 1.3)
	elseif u < 0.58 then
		pesado = 0.45 + 0.02 * (u - 0.45) / 0.13
	else
		pesado = 0.47 + 0.53 * suave((u - 0.58) / 0.42)
	end
	local s = suave(u)
	return s + (pesado - s) * carga
end

-- 0 = começo da repetição, 1 = fim do movimento; e a fase ("ida", "segura", "volta", "parado").
-- t = segundos desde que a repetição começou
function Execucao.andamento(exercicio: string, tempos: any, lento: number, t: number): (number, string)
	local carga = Execucao.carga(lento)
	local ida, segura, volta = tempos.DESCER * lento, tempos.EMBAIXO * lento, tempos.SUBIR * lento
	local naVolta = ESFORCO_NA_VOLTA[exercicio]
	-- pesado: o esforço ganha tempo da outra parte
	if naVolta then
		local m = 0.25 * carga * ida
		ida, volta = ida - m, volta + m
	else
		local m = 0.25 * carga * volta
		ida, volta = ida + m, volta - m
	end
	if t < 0 or t >= ida + segura + volta then
		return 0, "parado"
	elseif t < ida then
		return if naVolta then suave(t / ida) else esforco(t / ida, carga), "ida"
	elseif t < ida + segura then
		return 1, "segura"
	end
	local u = (t - ida - segura) / math.max(volta, 1e-3)
	return 1 - (if naVolta then esforco(u, carga) else suave(u)), "volta"
end

-- Balanço do esforço nesta hora: rolar (radianos: um lado mais alto que o outro), inclinar (radianos) e atraso (o
-- quanto um braço vai na frente do outro, em fração do movimento). Zero parado, leve ou com a barra apoiada.
function Execucao.balanco(estado: any, agora: number, lento: number, p: number): (number, number, number)
	local forca = Execucao.carga(lento)
	if estado.falhaInicio then
		forca = 1.3
	end
	-- cresce no meio do caminho, que é o mais difícil, e some nas pontas
	forca *= math.min(p * 6, 1) * (0.3 + 0.7 * math.sin(math.pi * math.clamp(p, 0, 1)))
	if forca <= 0.001 then
		return 0, 0, 0
	end
	local onda = math.sin(agora * 2.3) * 0.6 + math.noise(agora * 1.1, 3.7) * 0.8
	local fino = math.noise(agora * 9, 1.3)
	return math.rad(2.2 * onda + 0.5 * fino) * forca, math.rad(1.2 * fino) * forca, 0.035 * onda * forca
end

-- Arremesso: as partes explosivas (puxada, entrar embaixo, empurrar) não podem ficar em câmera lenta com peso. Elas
-- ficam no tempo delas e o que sobra vai para arrancar do chão, levantar do agachamento, respirar e segurar.
-- trechos = { {u, rapido} } em ordem; devolve o "u" (0 a 1) da tabela de poses para o tempo t.
function Execucao.semCameraLenta(trechos: { { u: number, rapido: boolean? } }, base: number, lento: number, t: number): number
	local rapidos, lentos = 0, 0
	for k = 2, #trechos do
		local d = trechos[k].u - trechos[k - 1].u
		if trechos[k].rapido then
			rapidos += d
		else
			lentos += d
		end
	end
	local aperta = 1 + 0.15 * (lento - 1)
	local estica = (lento - rapidos * aperta) / math.max(lentos, 1e-3)
	local resta = t / base
	for k = 2, #trechos do
		local d = trechos[k].u - trechos[k - 1].u
		local fator = if trechos[k].rapido then aperta else estica
		if resta < d * fator then
			return trechos[k - 1].u + resta / fator
		end
		resta -= d * fator
	end
	return 1
end

-- Sons, poeira e câmera, na troca de fase. Chamado a cada quadro.
function Execucao.eventos(estado: any, agora: number, lento: number)
	local ex: string = estado.exercicio
	local tempos = estado.tempos
	local personagem: Model = estado.personagem
	local rack: CFrame? = estado.rack
	if not rack or ex == "Corrida" or tempos.REPETICAO <= 0 then
		return
	end
	local mem = estado.execucao
	if not mem then
		local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart
		local humanoid = personagem:FindFirstChildOfClass("Humanoid")
		-- no chão, embaixo da barra (nas deitadas e sentadas só importa o lugar do som)
		local y = raiz.Position.Y - raiz.Size.Y / 2 - (if humanoid then humanoid.HipHeight else 2)
		mem = { fase = "", efeitos = EfeitosTreino.criar(Vector3.new(rack.Position.X, if BATE_NO_CHAO[ex] then y else raiz.Position.Y, rack.Position.Z), 1.2) }
		estado.execucao = mem
	end
	local carga = Execucao.carga(lento)
	local t = agora - estado.inicio
	local fase = "parado"
	if estado.falhaInicio then
		carga = 1
		fase = "falha"
	elseif t < tempos.PEGAR + tempos.SEGURAR then
		fase = "pegar"
	elseif t < tempos.PRONTO then
		fase = "tirar"
	else
		_, fase = Execucao.andamento(ex, tempos, lento, agora - estado.repInicio)
	end
	if mem.fase == fase then
		return
	end
	local antes = mem.fase
	mem.fase = fase
	local e = mem.efeitos
	local metal = not SEM_METAL[ex]
	local grave = 1.15 - 0.35 * carga
	if fase == "tirar" and metal and antes == "pegar" then
		EfeitosTreino.tocar(e, "metal", 0.35, 1.05) -- a barra sai do suporte
	elseif fase == (if ESFORCO_NA_VOLTA[ex] then "volta" else "ida") or fase == "falha" then
		if carga > 0.45 then
			EfeitosTreino.tocar(e, "esforco", 1.5 + 2 * carga, 0.95 - 0.12 * carga)
		end
		if metal then
			EfeitosTreino.tocar(e, "metal", 0.2 + 0.3 * carga, grave) -- as anilhas acusam a força
		end
	elseif fase == "parado" and antes == "volta" or fase == "parado" and antes == "ida" then
		if BATE_NO_CHAO[ex] then
			EfeitosTreino.tocar(e, "metal", 0.5 + 0.6 * carga, grave * 0.85)
			EfeitosTreino.tocar(e, "impacto", 0.4 + 0.9 * carga, 0.95 - 0.3 * carga)
			EfeitosTreino.soltarPoeira(e, math.floor(6 + 24 * carga), 0.3 + 0.6 * carga)
			if carga > 0.7 and personagem == Players.LocalPlayer.Character then
				EfeitosTreino.tremerCamera(personagem, 0.12 * carga)
			end
		elseif estado.pilha then
			EfeitosTreino.tocar(e, "metal", 0.4 + 0.5 * carga, grave) -- as placas encostam na pilha
		end
	end
end

function Execucao.parar(estado: any)
	if estado.execucao then
		EfeitosTreino.soltar(estado.execucao.efeitos)
		estado.execucao = nil
	end
end

return Execucao
