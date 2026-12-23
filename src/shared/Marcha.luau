--!strict
-- MARCHA COM CARGA: subir ou carregar um passo de cada vez (Escadaria do Olimpo e transporte do Strongman).
-- O jogador alterna ESQUERDA e DIREITA. Cada passo gasta fôlego: rápido demais custa muito mais, repetir o pé é
-- tropeço, parado recupera. Sem fôlego ele cai de joelho, escorrega um pouco e perde tempo. O teto do fôlego vai
-- baixando com a distância (fadiga). Quem simula é o SERVIDOR; a tela só mostra (src/client/Marcha.luau).
-- Nada aqui olha para força, classe, bênção ou acessório: quem quiser dificuldade diferente passa no "trecho".

local Marcha = {}

export type Trecho = {
	nome: string,
	ate: number, -- metros onde ele acaba
	custo: number, -- fôlego de um passo no ritmo bom
	recua: number, -- parado, escorrega (m/s)
	folego: number, -- recupera parado (por segundo)
}
export type Estado = {
	dist: number,
	folego: number,
	teto: number,
	lado: number, -- último pé: -1 esquerda, 1 direita, 0 nenhum
	ultimo: number, -- hora do último passo
	caidoAte: number,
	quedas: number,
	passos: number,
}

Marcha.PASSO = 1.2 -- metros por passo
Marcha.RITMO = 0.5 -- segundos entre passos no ritmo bom
Marcha.CHEIO = 100
Marcha.TROPECO = 9
Marcha.QUEDA = 2.4 -- segundos no chão
Marcha.QUEDA_RECUA = 2.5
Marcha.TETO_MINIMO = 50
Marcha.FADIGA = 400 -- metros até o teto do fôlego chegar ao mínimo

function Marcha.nova(agora: number): Estado
	return { dist = 0, folego = Marcha.CHEIO, teto = Marcha.CHEIO, lado = 0, ultimo = agora, caidoAte = 0, quedas = 0, passos = 0 }
end

function Marcha.trecho(lista: { Trecho }, dist: number): Trecho
	for _, t in lista do
		if dist < t.ate then
			return t
		end
	end
	return lista[#lista]
end

-- quanto custa um passo dado "intervalo" segundos depois do outro (1 = o normal)
function Marcha.pressa(intervalo: number): number
	return math.clamp((Marcha.RITMO / math.max(intervalo, 0.05)) ^ 2, 0.55, 5)
end

local function cair(e: Estado, agora: number)
	e.quedas += 1
	e.caidoAte = agora + Marcha.QUEDA
	e.dist = math.max(0, e.dist - Marcha.QUEDA_RECUA)
	e.folego = 0
	e.lado = 0
end

-- um passo com o pé "lado" (-1 ou 1). Devolve "passo", "tropeco", "queda" ou "nada".
function Marcha.passo(e: Estado, lado: number, agora: number, trechos: { Trecho }): string
	if agora < e.caidoAte then
		return "nada"
	end
	local t = Marcha.trecho(trechos, e.dist)
	if lado == e.lado then
		e.folego -= Marcha.TROPECO
		e.ultimo = agora
		if e.folego <= 0 then
			cair(e, agora)
			return "queda"
		end
		return "tropeco"
	end
	e.folego -= t.custo * Marcha.pressa(agora - e.ultimo)
	e.ultimo = agora
	e.lado = lado
	if e.folego <= 0 then
		cair(e, agora)
		return "queda"
	end
	e.dist = math.min(e.dist + Marcha.PASSO, trechos[#trechos].ate)
	e.passos += 1
	return "passo"
end

function Marcha.tempo(e: Estado, dt: number, agora: number, trechos: { Trecho })
	local fim = trechos[#trechos].ate
	e.teto = math.max(Marcha.TETO_MINIMO, Marcha.CHEIO - 50 * e.dist / math.min(fim, Marcha.FADIGA))
	local t = Marcha.trecho(trechos, e.dist)
	if agora < e.caidoAte then
		e.folego = math.min(e.teto * 0.6, e.folego + e.teto * 0.6 * dt / Marcha.QUEDA)
		return
	end
	local parado = agora - e.ultimo
	if parado > 0.35 then
		e.folego += t.folego * dt
	end
	e.folego = math.min(e.folego, e.teto)
	if parado > 1.3 and t.recua > 0 and e.dist < fim then
		e.dist = math.max(0, e.dist - t.recua * dt)
	end
end

-- conferência: no ritmo bom sobe; apertando sem parar cai antes de ir longe
do
	local pista = { { nome = "t", ate = 100, custo = 5, recua = 0, folego = 12 } }
	local function correr(intervalo: number): Estado
		local e, agora, lado = Marcha.nova(0), 0, 1
		while agora < 30 do
			agora += intervalo
			Marcha.passo(e, lado, agora, pista)
			Marcha.tempo(e, intervalo, agora, pista)
			lado = -lado
		end
		return e
	end
	local calmo, apressado = correr(0.6), correr(0.15)
	assert(calmo.dist > apressado.dist and calmo.quedas < apressado.quedas, "Marcha: apertar sem parar não pode valer mais")
end

return Marcha
