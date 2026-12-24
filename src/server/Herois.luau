--!strict
-- COMPLEXO DOS HERÓIS: o santuário das três famílias, no lado sul do Pátio dos Deuses. Três vãos entre colunas, cada um
-- com a estátua do seu herói (Ares, Hércules, Atlas) e a estação na frente; quem treina olha para quem chega.
-- As estações são de Academia.luau, as posições de src/shared/Estagios.luau. Aqui é só arquitetura, sem jogo.
--
--   z 17..21     o caminho que vem do salão               z 21.5  entrada, entre os dois braseiros
--   z 32         as estações                              z 51    colunas, estátuas e os painéis coloridos
-- Entre a estação e a estátua ficam 18 studs livres: é onde a câmera de quem treina costuma estar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Estagios = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Estagios"))
local Decoracao = require(script.Parent:WaitForChild("Decoracao"))
local Flora = require(script.Parent:WaitForChild("Flora"))
local Kit = require(script.Parent:WaitForChild("Kit"))
local Pecas = require(script.Parent:WaitForChild("Pecas"))
local CHAO = Pecas.CHAO
local COR, caixa, disco = Kit.COR, Kit.caixa, Kit.disco

local Herois = {}

local MT = Enum.Material
local FUNDO = 51 -- a linha das colunas
local FRENTE = 21.5
local ALTO = 14.5
local BRONZE = Color3.fromRGB(150, 98, 50)
-- estátua e cor de cada família: o que diferencia as estações de longe
local MARCA: { [string]: { any } } = {
	EscudoAres = { "Hoplita", COR.vinho },
	ColunaHercules = { "Hercules", Color3.fromRGB(176, 124, 52) },
	PedraAtlas = { "Atlas", COR.egeu },
}

function Herois.construir(mapa: Instance)
	local m = Kit.modelo(mapa, "ComplexoDosHerois")
	local c = Estagios.CENTRO
	local meia = Estagios.VAO * 1.5
	local function laje(nome: string, x1: number, x2: number, z1: number, z2: number, topo: number, cor: Color3, material: Enum.Material?)
		caixa(m, nome, Vector3.new(x2 - x1, 0.1, z2 - z1), CFrame.new((x1 + x2) / 2, CHAO + topo - 0.05, (z1 + z2) / 2), cor, material).CastShadow = false
	end

	-- piso: moldura de mármore, filete de ouro e a pedra escura; o caminho vem da porta do salão, ao sul da oliveira
	laje("Moldura", c.X - meia - 1.6, c.X + meia + 1.6, FRENTE, 55, 0.11, COR.marmore)
	laje("Filete", c.X - meia - 0.8, c.X + meia + 0.8, FRENTE + 0.8, 54.6, 0.125, COR.ouro, MT.Metal)
	laje("Piso", c.X - meia - 0.5, c.X + meia + 0.5, FRENTE + 1.1, 54.4, 0.14, COR.travertino)
	laje("Caminho", c.X + 6, -98, 16.9, 20.7, 0.1, COR.ouro)
	laje("Caminho", c.X + 5.9, -98.4, 17.3, 20.3, 0.12, COR.calcario)
	laje("Entrada", c.X - 6, c.X + 6, 17.3, FRENTE + 1.2, 0.15, COR.calcario)

	-- as quatro colunas, o entablamento e o frontão em cima do vão de Hércules
	for k = 0, 3 do
		Kit.coluna(m, Vector3.new(c.X - meia + k * Estagios.VAO, CHAO, FUNDO), ALTO, 0.9, nil, true)
	end
	local alto = CFrame.new(c.X, CHAO + ALTO, FUNDO)
	local friso = Kit.entablamento(m, alto, meia * 2 + 2.4, 3, 2.4, COR.calcario)
	Kit.gravar(friso, Enum.NormalId.Front, "COMPLEXO DOS HERÓIS", nil, 1)
	Kit.frontao(m, alto * CFrame.new(0, 3, 0), Estagios.VAO + 1.6, 3.4, 2, COR.vinho)

	for _, exercicio in Estagios.ORDEM do
		local x = Estagios.FAMILIAS[exercicio].lugar.X
		local estatua, cor = MARCA[exercicio][1], MARCA[exercicio][2]
		-- painel colorido atrás da estátua (o bronze aparece contra ele)
		local largo = Estagios.VAO - 2.6
		caixa(m, "Muro", Vector3.new(largo, 10, 0.8), CFrame.new(x, CHAO + 5, FUNDO + 2.6), COR.calcario, nil, true)
		caixa(m, "Painel", Vector3.new(largo - 1.6, 8, 0.2), CFrame.new(x, CHAO + 5.2, FUNDO + 2.15), cor)
		caixa(m, "Capa", Vector3.new(largo + 0.6, 0.6, 1.5), CFrame.new(x, CHAO + 10.3, FUNDO + 2.6), COR.marmore)
		caixa(m, "FileteMuro", Vector3.new(largo + 0.2, 0.2, 1.1), CFrame.new(x, CHAO + 9.9, FUNDO + 2.6), COR.ouro, MT.Metal)
		Decoracao.estatua(m, estatua, Estagios.FAMILIAS[exercicio].nome:upper():gsub("é", "É"):gsub("á", "Á"), CFrame.new(x, CHAO, FUNDO - 1), 0.85, 5.4, 2.4, BRONZE)
		-- o disco da cor da família no chão, na frente da estação
		disco(m, "Medalhao", Vector3.new(x, CHAO + 0.08, 25.6), 0.08, 3.6, COR.ouro, MT.Metal)
		disco(m, "Medalhao", Vector3.new(x, CHAO + 0.1, 25.6), 0.08, 3.1, cor)
		for _, s in { -1, 1 } do -- o verde ao pé da estátua
			Flora.por(m, if exercicio == "ColunaHercules" then "FlorBranca" else "Arbusto2", Vector3.new(x + s * 5, CHAO, FUNDO + 0.6), 2.4, { giro = x + s, sombra = false, afunda = 0 })
		end
	end

	-- a entrada: dois braseiros (só um deles acende o chão) e uma jardineira baixa na frente de Ares e de Atlas
	for _, s in { -1, 1 } do
		Kit.braseiro(m, Vector3.new(c.X + s * 7.4, CHAO, FRENTE + 1.4), 4.6, if s == 1 then 0.5 else 0)
		local x = c.X + s * (Estagios.VAO + 1)
		caixa(m, "Jardineira", Vector3.new(11, 1, 2.4), CFrame.new(x, CHAO + 0.5, FRENTE + 0.4), COR.calcario, nil, true)
		caixa(m, "Aba", Vector3.new(11.4, 0.25, 2.8), CFrame.new(x, CHAO + 1.05, FRENTE + 0.4), COR.marmore)
		caixa(m, "Terra", Vector3.new(10.4, 0.2, 1.8), CFrame.new(x, CHAO + 1.15, FRENTE + 0.4), Color3.fromRGB(74, 56, 38), MT.Ground)
		for k = -2, 2 do
			Flora.por(m, if k % 2 == 0 then "FlorBranca2" else "FlorLilas", Vector3.new(x + k * 2.2, CHAO + 1.2, FRENTE + 0.4), 1.7, { giro = k * 1.3, sombra = false, afunda = 0 })
		end
	end
end

return Herois
