--!strict
-- Tempos do supino (segundos), usados pelo servidor (src/server/Supino.luau, que conta as repetições)
-- e pela animação (src/client/supino.client.luau). Ficam aqui para os dois andarem juntos.

local Tempos = {}

-- Ao deitar: as duas mãos sobem e seguram a barra ainda parada no suporte...
Tempos.PEGAR = 0.9
-- ...ficam um instante segurando a barra parada...
Tempos.SEGURAR = 0.5
-- ...e tiram a barra do suporte até em cima dos ombros, com os braços esticados.
Tempos.TIRAR = 0.9
-- Depois disso cada clique (ou E) é uma repetição.
Tempos.PRONTO = Tempos.PEGAR + Tempos.SEGURAR + Tempos.TIRAR

-- Uma repetição: desce até o peito, encosta e empurra de volta.
Tempos.DESCER = 0.6
Tempos.EMBAIXO = 0.1
Tempos.SUBIR = 0.5
Tempos.REPETICAO = Tempos.DESCER + Tempos.EMBAIXO + Tempos.SUBIR

return Tempos
