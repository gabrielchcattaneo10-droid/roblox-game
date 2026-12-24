--!strict
-- A PLANTA DO MUNDO para o minimapa (src/client/Minimapa.luau). Tudo em studs do mundo: +X é leste (direita) e -Z é
-- norte (para cima). As posições vêm de quem constrói: Templo.luau, Complexo.luau, ColiseuForma.luau e Estagios.luau.
-- Mudou o mapa, muda aqui: só entra o que existe de verdade.

local Complexo = require(script.Parent:WaitForChild("Complexo"))
local Coliseu = require(script.Parent:WaitForChild("ColiseuForma"))
local Estagios = require(script.Parent:WaitForChild("Estagios"))

local Mapa = {}

Mapa.LIMITE = { x1 = -250, x2 = 470, z1 = -185, z2 = 745 }

-- a carta desenhada (tools/mapa: varredura do mundo -> desenho). Mudou uma construção de lugar? Refazer: docs/COMPLEXO_DOS_HEROIS.md
Mapa.CARTA = {
	x1 = -326, z1 = -261, -- canto noroeste, em studs
	px = 2, -- pixels por stud
	largura = 1744, altura = 2164,
	lado = 1024, -- cada folha; as folhas se sobrepõem, para o minimapa caber sempre numa só
	folhas = {
		{ x = 0, y = 0, imagem = "rbxassetid://84154628495920" }, { x = 720, y = 0, imagem = "rbxassetid://95540875081858" },
		{ x = 0, y = 570, imagem = "rbxassetid://111387724782977" }, { x = 720, y = 570, imagem = "rbxassetid://126850368317749" },
		{ x = 0, y = 1140, imagem = "rbxassetid://115526257562902" }, { x = 720, y = 1140, imagem = "rbxassetid://125169297093122" },
	},
}

-- pontos de interesse. "icone": casa da folha de medalhões (CASAS em Minimapa.luau). "perto": só aparece no
-- minimapa e no mapa ampliado (senão um cobre o outro). "destaque": fora da vista, fica preso na borda do minimapa
export type Ponto = { nome: string, x: number, z: number, icone: string, texto: string, grupo: string, perto: boolean?, destaque: boolean? }
local pontos: { Ponto } = {
	{ nome = "Academia principal", x = 0, z = 0, icone = "academia", texto = "Todos os aparelhos, de peso livre a máquinas", grupo = "Lugares", destaque = true },
	{ nome = "Complexo dos Heróis", x = Estagios.CENTRO.X, z = Estagios.CENTRO.Z, icone = "herois", texto = "As três provas de força, lado a lado", grupo = "Lugares", destaque = true },
	{ nome = "Câmara das Relíquias", x = 150, z = 0, icone = "anfora", texto = "A loja de acessórios do Marquinho", grupo = "Lugares" },
	{ nome = "Mirante das esteiras", x = 0, z = -140, icone = "mirante", texto = "Corrida para ganhar estamina", grupo = "Lugares" },
	{ nome = "Recepção", x = 22, z = 128, icone = "recepcao", texto = "Tutorial e missões", grupo = "Lugares", perto = true },
	{ nome = "Fonte de Poseidon", x = 0, z = 266, icone = "tridente", texto = "No meio da Esplanada", grupo = "Lugares" },
	{ nome = "Coliseu", x = Coliseu.CENTRO.X, z = Coliseu.CENTRO.Z, icone = "coliseu", texto = "A grande arena", grupo = "Competições", destaque = true },
	{ nome = "Portal do Olimpo", x = Complexo.PORTAL.X, z = Complexo.PORTAL.Z, icone = "portal", texto = "Inscrição nas competições", grupo = "Competições", destaque = true },
	{ nome = "Teatro", x = Complexo.TEATRO.palco.X, z = 285, icone = "teatro", texto = "Fisiculturismo", grupo = "Competições" },
	{ nome = "Palestra", x = 250, z = 477, icone = "palestra", texto = "Powerlifting", grupo = "Competições" },
	{ nome = "Estádio", x = 369, z = 360, icone = "estadio", texto = "Strongman", grupo = "Competições" },
}
local SIMBOLO = { EscudoAres = "escudo", ColunaHercules = "coluna", PedraAtlas = "pedra" }
for i, exercicio in Estagios.ORDEM do
	local f = Estagios.FAMILIAS[exercicio]
	table.insert(pontos, i + 2, { nome = f.nome, x = f.lugar.X, z = f.lugar.Z, icone = SIMBOLO[exercicio], texto = "Quatro versões, conforme a sua força", grupo = "Heróis", perto = true })
end
Mapa.PONTOS = pontos

-- nomes escritos na carta ampliada (lugares de passagem, sem medalhão)
Mapa.ESCRITOS = {
	{ nome = "Pátio dos Deuses", x = -152, z = -59 }, { nome = "Esplanada", x = 0, z = 316 }, { nome = "Via Sacra", x = 0, z = 440 },
	{ nome = "Alameda", x = 104, z = 395 }, { nome = "Escadaria", x = 0, z = 200 },
}

-- o nome do lugar onde (x, z) fica; nil fora do mapa (a Escadaria do Olimpo fica no céu, longe daqui)
local NOMES: { { any } } = {
	{ "Complexo dos Heróis", Estagios.CENTRO.X - 25.6, Estagios.CENTRO.X + 25.6, 21, 55 },
	{ "Pátio dos Deuses", -226, -81, -72, 72 },
	{ "Câmara das Relíquias", 81, 190, -40, 40 },
	{ "Mirante", -98, 98, -162, -116 },
	{ "Academia", -81, 81, -116, 116 },
	{ "Vestíbulo", -42, 42, 116, 178 },
	{ "Escadaria", -42, 42, 178, 214 },
	{ "Esplanada", -76, 76, 214, 342 },
	{ "Alameda", 13, 190, 385, 405 },
	{ "Via Sacra", -13, 13, 342, 480 },
	{ "Coliseu", -160, 160, 480, 745 },
	{ "Teatro", 194, 306, 226, 350 },
	{ "Praça do Portal", 190, 314, 350, 428 },
	{ "Palestra", 200, 300, 428, 512 },
	{ "Estádio", 314, 446, 240, 480 },
	{ "Complexo Olímpico", 190, 446, 226, 512 },
}
function Mapa.lugar(x: number, z: number): string?
	local l = Mapa.LIMITE
	if x < l.x1 or x > l.x2 or z < l.z1 or z > l.z2 then
		return nil
	end
	for _, n in NOMES do
		if x >= n[2] and x <= n[3] and z >= n[4] and z <= n[5] then
			return n[1]
		end
	end
	return "Jardins do Olimpo"
end

return Mapa
