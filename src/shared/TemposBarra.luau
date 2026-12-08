--!strict
-- Tempos (segundos) dos exercícios com barra livre, usados pelo servidor (src/server/Barra.luau, que conta
-- as repetições) e pela animação (src/client/barra.client.luau). Ficam aqui para os dois andarem juntos.
--
-- Os dois exercícios seguem a mesma ideia:
--   PEGAR   as duas mãos vão até a barra, ainda parada no suporte;
--   SEGURAR ficam um instante segurando a barra parada;
--   TIRAR   tiram a barra do suporte (supino: até em cima dos ombros; agachamento: apoia nas costas, dá
--           uns passos para trás, um pé de cada vez, e abre um pouco a base);
--   depois cada clique (ou E) é uma repetição: DESCER, EMBAIXO (parado) e SUBIR.

export type Tempos = {
	PEGAR: number,
	SEGURAR: number,
	TIRAR: number,
	PRONTO: number,
	DESCER: number,
	EMBAIXO: number,
	SUBIR: number,
	REPETICAO: number,
}

local function tempos(t: { PEGAR: number, SEGURAR: number, TIRAR: number, DESCER: number, EMBAIXO: number, SUBIR: number }): Tempos
	return {
		PEGAR = t.PEGAR,
		SEGURAR = t.SEGURAR,
		TIRAR = t.TIRAR,
		PRONTO = t.PEGAR + t.SEGURAR + t.TIRAR,
		DESCER = t.DESCER,
		EMBAIXO = t.EMBAIXO,
		SUBIR = t.SUBIR,
		REPETICAO = t.DESCER + t.EMBAIXO + t.SUBIR,
	}
end

local Tempos: { [string]: Tempos } = {
	Supino = tempos({ PEGAR = 0.9, SEGURAR = 0.5, TIRAR = 0.9, DESCER = 0.6, EMBAIXO = 0.1, SUBIR = 0.5 }),
	Agachamento = tempos({ PEGAR = 0.9, SEGURAR = 0.5, TIRAR = 2.4, DESCER = 0.9, EMBAIXO = 0.1, SUBIR = 0.7 }),
}

return Tempos
