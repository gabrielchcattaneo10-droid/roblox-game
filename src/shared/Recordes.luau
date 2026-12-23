--!strict
-- RECORDES: as categorias do Hall da Fama. Quem grava é só o servidor (src/server/Recordes.luau), com marcas que ele
-- mesmo calculou. Temporada = o mês do calendário (UTC): as marcas de temporada recomeçam sozinhas.

local Recordes = {}

export type Categoria = {
	id: string,
	nome: string,
	unidade: string, -- depois do número
	soma: boolean?, -- acumula (vitórias, pontos); sem isso, vale a melhor marca
	temporada: boolean, -- também tem ranking do mês
	grupo: boolean?, -- a chave não é um jogador (guilda, dupla)
	placa: string, -- a frase da placa no Hall
}

Recordes.LISTA = {
	{ id = "Forca", nome = "Maior força", unidade = "", temporada = false, placa = "A maior força do Olimpo" },
	{ id = "Musculo", nome = "Desenvolvimento muscular", unidade = "pts", temporada = false, placa = "O corpo mais desenvolvido" },
	{ id = "Powerlifting", nome = "Powerlifting", unidade = "kg", temporada = true, placa = "O maior total nos três levantamentos" },
	{ id = "Fisiculturismo", nome = "Fisiculturismo", unidade = "pts", temporada = true, placa = "A maior nota do palco" },
	{ id = "Strongman", nome = "Strongman", unidade = "pts", temporada = true, placa = "O maior índice nas quatro provas" },
	{ id = "Escadaria", nome = "Escadaria do Olimpo", unidade = "m", temporada = true, placa = "Quem subiu mais alto" },
	{ id = "Coliseu", nome = "Vitórias no Coliseu", unidade = "vitórias", soma = true, temporada = true, placa = "Quem mais venceu na areia" },
	{ id = "Guilda", nome = "Melhor guilda", unidade = "pts", soma = true, temporada = true, grupo = true, placa = "A guilda mais gloriosa" },
	{ id = "Dupla", nome = "Melhor dupla", unidade = "pts", soma = true, temporada = true, grupo = true, placa = "Os parceiros inseparáveis" },
} :: { Categoria }

Recordes.POR_ID = {} :: { [string]: Categoria }
for _, c in Recordes.LISTA do
	Recordes.POR_ID[c.id] = c
end

-- "2026-12"; "atras" = quantos meses antes
function Recordes.temporada(tempo: number, atras: number?): string
	local d = os.date("!*t", tempo)
	local n = d.year * 12 + d.month - 1 - (atras or 0)
	return string.format("%04d-%02d", n // 12, n % 12 + 1)
end

local MESES = { "Janeiro", "Fevereiro", "Março", "Abril", "Maio", "Junho", "Julho", "Agosto", "Setembro", "Outubro", "Novembro", "Dezembro" }
function Recordes.nomeTemporada(id: string): string
	local ano, mes = id:match("(%d+)-(%d+)")
	return `{MESES[tonumber(mes) or 1]} de {ano}`
end

assert(Recordes.temporada(1766448000) == "2025-12" and Recordes.temporada(1767225600, 1) == "2025-12", "Recordes: temporada")

return Recordes
