--!strict
-- COMPLEXO OLÍMPICO: a planta das competições (quem constrói é src/server/ComplexoObra.luau; as provas e a tela usam
-- os mesmos pontos). Fica a leste da via sacra, num platô aberto na colina, longe da academia. Norte = -Z.
--
--   alameda   x  13..190  z 389..401   da via sacra até o propileu (a entrada)
--   praça     x 200..312  z 364..424   no meio, com o Portal do Olimpo (Escadaria)
--   teatro    x 212..288  z 292..357   ao norte: fisiculturismo (o palco olha para o sul)
--   palestra  x 214..286  z 424..511   ao sul: powerlifting (uma fileira por levantamento)
--   estádio   x 318..440  z 310..464   a leste: strongman (pista à esquerda, as três estações à direita)
--
-- Os aparelhos olham sempre para -Z (as animações dependem disso): a plateia da palestra fica ao norte deles.

local Complexo = {}

Complexo.Y = -15 -- o piso (Pecas.BAIXO)
Complexo.REGIAO = { x1 = 190, x2 = 446, z1 = 278, z2 = 512 }
Complexo.ALAMEDA = { x1 = 13.4, x2 = 190, z = 395, meia = 6 }
Complexo.PORTAL = Vector3.new(262, -15, 395)

Complexo.TEATRO = {
	palco = Vector3.new(250, -15, 304), alto = 2.4,
	plateia = Vector3.new(250, -15, 321), raio = 20, degraus = 5, fundo = 3, sobe = 1.4,
}
Complexo.PALESTRA = {
	xs = { 223, 241, 259, 277 }, -- uma raia para cada atleta
	zs = { Agachamento = 453, Supino = 471, LevantamentoTerra = 489 },
	x1 = 213, x2 = 287, z1 = 443, z2 = 511, preparo = 501,
}
Complexo.ESTADIO = {
	xs = { 366, 380.5, 395, 409.5 },
	zs = { PedraAtlas = 352, EscudoAres = 396, ColunaHercules = 438 },
	x1 = 318, x2 = 418, z1 = 330, z2 = 464, espera = 457,
	pista = { x = 326, passo = 8, z1 = 446, z2 = 350 }, -- transporte: larga ao sul, vira ao norte
}

-- onde fica quem vai assistir (menu Olimpo > Assistir)
Complexo.ASSISTIR = {
	Powerlifting = CFrame.new(250, -15, 440.5) * CFrame.Angles(0, math.pi, 0),
	Fisiculturismo = CFrame.new(250, -15, 338),
	Strongman = CFrame.new(314, -15, 404) * CFrame.Angles(0, -math.pi / 2, 0),
}

function Complexo.dentro(x: number, z: number, folga: number): boolean
	local r, a = Complexo.REGIAO, Complexo.ALAMEDA
	return (x > r.x1 - folga and x < r.x2 + folga and z > r.z1 - folga and z < r.z2 + folga)
		or (x > a.x1 and x < a.x2 + folga and math.abs(z - a.z) < a.meia + folga)
end

-- onde pisa quem já andou "metro" metros na raia do transporte (vai e volta)
function Complexo.pontoPista(raia: number, metro: number): CFrame
	local p = Complexo.ESTADIO.pista
	local comprimento = p.z1 - p.z2
	local resto = metro % comprimento
	local x = p.x + (raia - 1) * p.passo
	if math.floor(metro / comprimento) % 2 == 1 then
		return CFrame.new(x, Complexo.Y, p.z2 + resto) * CFrame.Angles(0, math.pi, 0)
	end
	return CFrame.new(x, Complexo.Y, p.z1 - resto)
end

do -- as áreas não se encostam, e cada estação cabe na sua raia (o maior aparelho tem 13 studs)
	local t, p, e = Complexo.TEATRO, Complexo.PALESTRA, Complexo.ESTADIO
	local fimTeatro = t.plateia.Z + t.raio + t.degraus * t.fundo
	assert(fimTeatro < 364 and p.z1 > 424 and p.x2 < e.x1 and t.plateia.X + t.raio + t.degraus * t.fundo < e.x1, "Complexo: áreas sobrepostas")
	assert(e.xs[2] - e.xs[1] > 13 and p.xs[2] - p.xs[1] > 10, "Complexo: raias apertadas")
	assert(e.pista.x + 3 * e.pista.passo + 5 < e.xs[1] - 7, "Complexo: a pista encosta nas estações")
end

return Complexo
