--!strict
-- ESCUDO DE ARES: em pé, base em passada (pé esquerdo na frente), as duas mãos na barra atrás do escudo.
--   pegar     chega na barra com o escudo apoiado no pedestal, joelhos um pouco dobrados
--   tirar     tira do pedestal e traz para a guarda: barra na frente do peito, cotovelos para baixo
--   empurrar  o peso vai para o pé de trás, o tronco avança e os braços esticam na altura dos ombros
--   sustentar braços travados com o escudo longe do corpo (a parte mais difícil: é onde ele balança)
--   voltar    traz de volta para a guarda, com controle
-- "u" são as funções de barra.client.luau (as mesmas dos outros exercícios). O escudo inteiro é preso na barra
-- (src/server/Academia.luau, construirEscudo), então ele sempre acompanha as mãos.

local EscudoAres = {}

local INCLINA_PEGAR = 14 -- graus do tronco para a frente ao pegar
local INCLINA_EMPURRA = 9 -- e no fim do empurrão
local PASSADA = 0.55 -- quanto cada pé sai do meio (escala 1)

function EscudoAres.posar(estado: any, agora: number, raiz: BasePart, u: any)
	local juntas, tempos = estado.juntas, estado.tempos
	for _, j in juntas do
		j.obj.Transform = CFrame.identity
	end
	local lugar = estado.barra and estado.barra:GetAttribute("Lugar")
	if typeof(lugar) == "CFrame" then
		estado.rack = lugar -- o escudo muda de tamanho com o peso
	end
	local m, rack = u.medidas(estado), estado.rack
	local jRaiz, jCintura, jod, joe = juntas.LowerTorso, juntas.UpperTorso, juntas.RightUpperArm, juntas.LeftUpperArm
	if not m or not rack or not jRaiz or not jCintura or not jod or not joe then
		return
	end
	local escala = m.escala
	local cfRaiz = raiz.CFrame
	local cima, frente, direita = cfRaiz.UpVector, cfRaiz.LookVector, cfRaiz.RightVector
	local t = agora - estado.inicio
	local pega = u.suave(t / tempos.PEGAR)
	local guarda = u.suave((t - tempos.PEGAR - tempos.SEGURAR) / tempos.TIRAR) -- 0 no pedestal, 1 na frente do peito
	local q = if t >= tempos.PRONTO then u.profundidade(estado, agora) else 0
	-- Strongman: sustentar de braços esticados (atributo posto pela prova)
	local quer = if estado.personagem:GetAttribute("Sustenta") then 1 else 0
	estado.sustenta = (estado.sustenta or 0) + (quer - (estado.sustenta or 0)) * 0.08
	q = math.max(q, estado.sustenta)
	if estado.falhaInicio then
		-- falhou: empurra um palmo, os braços cedem e volta
		q = 0.22 * (0.5 - 0.5 * math.cos((agora - estado.falhaInicio) * 3.4))
	end
	local carga = u.carga(estado)
	-- o balanço é maior com os braços esticados (no meio do caminho e sustentando)
	local rolar, inclinar = u.balanco(estado, agora, math.clamp(q * 0.6, 0, 0.6))
	local meio = math.sin(math.pi * q)
	local desce = (0.05 * pega + 0.03 * guarda + 0.05 * carga * meio) * m.perna
	local a = INCLINA_PEGAR * pega * (1 - guarda) + guarda * (-4 * (1 - q) + (INCLINA_EMPURRA + 4 * carga) * q)
	-- o quadril vai para a frente junto com o empurrão (a perna de trás empurra o chão)
	local tRaiz = CFrame.new(0, -desce, (0.12 * guarda * (1 - q) - 0.22 * q) * escala) * CFrame.Angles(-math.rad(a) * 0.6 + inclinar, 0, 0)
	local tCintura = CFrame.Angles(-math.rad(a) * 0.4, 0, rolar)
	u.por(juntas, "LowerTorso", tRaiz)
	u.por(juntas, "UpperTorso", tCintura)
	u.girar(juntas, "Head", a * 0.8, 0) -- olhos na frente, por cima do escudo
	local quadril = u.filho(cfRaiz, jRaiz, tRaiz)
	local tronco = u.filho(quadril, jCintura, tCintura)

	-- pernas: passada, pé esquerdo na frente; a ponta do pé de trás abre um pouco
	local quadrilEmPe = u.filho(cfRaiz, jRaiz, CFrame.identity)
	for _, lado in { "Right", "Left" } do
		local s = if lado == "Right" then 1 else -1
		local jc, jj, jp = juntas[lado .. "UpperLeg"], juntas[lado .. "LowerLeg"], juntas[lado .. "Foot"]
		if jc and jj and jp then
			local canela = u.filho(u.filho(quadrilEmPe, jc, CFrame.identity), jj, CFrame.identity)
			local emPe = (canela * jp.c0).Position
			-- os pés saem do lugar dando um passo curto, primeiro um e depois o outro
			local passo = u.suave(if s == -1 then t / (tempos.PEGAR * 0.5) else t / (tempos.PEGAR * 0.5) - 1)
			local tornozelo = emPe + cfRaiz:VectorToWorldSpace(Vector3.new(s * 0.12 * passo, 0.22 * math.sin(math.pi * passo), s * PASSADA * passo) * escala)
			local vira = CFrame.fromAxisAngle(cima, if s == 1 then -math.rad(24) * passo else math.rad(6) * passo)
			local peAlvo = CFrame.new(tornozelo) * vira * (CFrame.new(-emPe) * u.filho(canela, jp, CFrame.identity))
			u.plantarPe(juntas, quadril, lado, tornozelo, peAlvo, frente + direita * s * 0.35)
		end
	end

	-- a barra: do pedestal para a guarda e da guarda para os braços esticados, na altura dos ombros
	local od, oe = (tronco * jod.c0).Position, (tronco * joe.c0).Position
	local ombros = (od + oe) / 2
	local pegada = m.largura + 0.02 * escala
	local lado = math.max(pegada - (od - ombros).Magnitude, 0)
	local L = m.alcance * 0.96
	local naGuarda = (tronco * CFrame.new(0, m.ombroY - 0.42 * escala, -(m.peito + 0.34 * escala))).Position
	local esticada = ombros + frente * math.sqrt(math.max(L * L - lado * lado - (0.1 * escala) ^ 2, 0.01)) - cima * 0.1 * escala
	local alvo = naGuarda:Lerp(esticada, q)
	-- saindo do pedestal sobe antes de vir para perto
	local pos = rack.Position:Lerp(alvo, guarda) + cima * 0.18 * escala * math.sin(math.pi * guarda)
	local inclinada = CFrame.fromAxisAngle(frente, -rolar * 1.5) * CFrame.fromAxisAngle(direita, inclinar * 2)
	local barra = CFrame.new(pos) * inclinada * rack.Rotation
	estado.alvoBarra = barra
	local eixo = if barra.RightVector:Dot(direita) < 0 then -barra.RightVector else barra.RightVector
	for _, nome in { "Right", "Left" } do
		local s = if nome == "Right" then 1 else -1
		u.braco(juntas, tronco, nome, barra.Position + eixo * pegada * s, direita * s * 0.7 - cima, pega, eixo)
	end
end

return EscudoAres
