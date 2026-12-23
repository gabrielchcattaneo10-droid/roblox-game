--!strict
-- COMPLEXO OLÍMPICO: a planta das competições (quem constrói é src/server/ComplexoObra.luau; as provas e a tela usam
-- os mesmos pontos). Fica a leste da via sacra, num platô aberto na colina, longe da academia. Norte = -Z.
--
--   alameda   x  13..190  z 389..401   da via sacra até o propileu (a entrada)
--   praça     x 200..312  z 364..424   no meio, com o Portal do Olimpo (Escadaria)
--   teatro    x 196..304  z 230..345   ao norte: fisiculturismo (o palco olha para o sul)
--   palestra  x 205..295  z 424..511   ao sul: powerlifting (quatro plataformas, uma por atleta)
--   estádio   x 318..440  z 250..474   a leste: strongman (pista a oeste, quatro campos a leste)
--
-- Os aparelhos olham sempre para -Z (as animações dependem disso): a plateia da palestra fica ao norte deles.
--
-- SALAS: cada prova roda numa sala. A sala 0 é a arena de verdade; as outras são cópias dela no céu (SALA_ALTO studs
-- acima uma da outra), para cada um competir quando quiser sem esperar a vez (src/server/Salas.luau).

local Complexo = {}

Complexo.Y = -15 -- o piso (Pecas.BAIXO)
Complexo.REGIAO = { x1 = 190, x2 = 446, z1 = 226, z2 = 512 }
Complexo.ALAMEDA = { x1 = 13.4, x2 = 190, z = 395, meia = 6 }
Complexo.PORTAL = Vector3.new(262, -15, 395)
Complexo.SALA_ALTO = 700
Complexo.SALAS = 12 -- provas ao mesmo tempo em cada arena

Complexo.TEATRO = {
	palco = Vector3.new(250, -15, 260), alto = 4, largura = 76, fundo = 30, -- z 245..275
	marca = 264, -- a linha onde os atletas posam
	juizes = 284,
	coxia = 47, -- do meio até a coxia de cada lado
	plateia = Vector3.new(250, -15, 300), raio = 17, degraus = 8, fundoDegrau = 3.2, sobe = 1.5,
}
Complexo.PALESTRA = {
	xs = { 217, 239, 261, 283 }, -- uma plataforma para cada atleta
	z = 462, alto = 0.6, largura = 17, fundo = 17,
	x1 = 205, x2 = 295, z1 = 443, z2 = 511, preparo = 484,
}
Complexo.ESTADIO = {
	xs = { 366, 380.5, 395, 409.5 },
	zs = { PedraAtlas = 292, EscudoAres = 338, ColunaHercules = 430 },
	livre = 384, -- o campo reservado para provas futuras
	x1 = 318, x2 = 420, z1 = 256, z2 = 464, espera = 455,
	pista = { x = 326, passo = 8, z1 = 446, z2 = 272 }, -- transporte: larga ao sul, vira ao norte
}

-- onde fica quem vai assistir (painel dos eventos > Assistir)
Complexo.ASSISTIR = {
	Powerlifting = CFrame.new(250, -15, 440) * CFrame.Angles(0, math.pi, 0),
	Fisiculturismo = CFrame.new(250, -15, 321),
	Strongman = CFrame.new(314, -15, 404) * CFrame.Angles(0, -math.pi / 2, 0),
} :: { [string]: CFrame }
-- o chão de prova de cada arena { x1, x2, z1, z2 }: durante uma prova só os atletas dela ficam ali
Complexo.CAMPO = {
	Powerlifting = { 205.5, 294.5, 443.6, 510 },
	Fisiculturismo = { 197, 303, 232, 279 },
	Strongman = { 318.6, 419.4, 256.6, 463.4 },
} :: { [string]: { number } }

function Complexo.sala(k: number): Vector3
	return Vector3.new(0, k * Complexo.SALA_ALTO, 0)
end

function Complexo.dentro(x: number, z: number, folga: number): boolean
	local r, a = Complexo.REGIAO, Complexo.ALAMEDA
	return (x > r.x1 - folga and x < r.x2 + folga and z > r.z1 - folga and z < r.z2 + folga)
		or (x > a.x1 and x < a.x2 + folga and math.abs(z - a.z) < a.meia + folga)
end

-- onde pisa quem já andou "metro" metros na raia do transporte (vai e volta). raia = sala * 100 + 1..4
function Complexo.pontoPista(raia: number, metro: number): CFrame
	local p = Complexo.ESTADIO.pista
	local comprimento = p.z1 - p.z2
	local resto = metro % comprimento
	local x = p.x + (raia % 100 - 1) * p.passo
	local sala = Complexo.sala(raia // 100)
	if math.floor(metro / comprimento) % 2 == 1 then
		return CFrame.new(Vector3.new(x, Complexo.Y, p.z2 + resto) + sala) * CFrame.Angles(0, math.pi, 0)
	end
	return CFrame.new(Vector3.new(x, Complexo.Y, p.z1 - resto) + sala)
end

do -- as áreas não se encostam, e cada estação cabe na sua raia (o maior aparelho tem 13 studs)
	local t, p, e, r = Complexo.TEATRO, Complexo.PALESTRA, Complexo.ESTADIO, Complexo.REGIAO
	local fora = t.raio + t.degraus * t.fundoDegrau
	assert(t.plateia.Z + fora < 350 and p.z1 > 424 and p.x2 < e.x1 and t.plateia.X + fora < e.x1 and t.plateia.X - fora > r.x1, "Complexo: áreas sobrepostas")
	assert(t.palco.Z + t.fundo / 2 < t.juizes - 4 and t.juizes < t.plateia.Z - 6, "Complexo: juízes em cima do palco ou da plateia")
	assert(e.xs[2] - e.xs[1] > 13 and p.xs[2] - p.xs[1] > p.largura + 3, "Complexo: raias apertadas")
	assert(e.pista.x + 3 * e.pista.passo + 5 < e.xs[1] - 7, "Complexo: a pista encosta nas estações")
	assert(e.livre - e.zs.EscudoAres > 40 and e.zs.ColunaHercules - e.livre > 40, "Complexo: campos do estádio colados")
end

return Complexo
