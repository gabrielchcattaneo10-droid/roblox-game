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
-- A rosca também: PEGAR os halteres na prateleira, TIRAR = trazer até o lado do corpo girando a palma para a
-- frente; na repetição, DESCER = subir o halter até o ombro, EMBAIXO = parado lá em cima, SUBIR = descer devagar.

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
	-- com os halteres do rack (eles já estão na mão: quase não tem a parte de pegar)
	RoscaDireta = tempos({ PEGAR = 0.05, SEGURAR = 0, TIRAR = 0.5, DESCER = 0.6, EMBAIXO = 0.15, SUBIR = 0.8 }),
	SupinoHalteres = tempos({ PEGAR = 0.05, SEGURAR = 0, TIRAR = 0.8, DESCER = 0.7, EMBAIXO = 0.1, SUBIR = 0.6 }),
	SupinoInclinado = tempos({ PEGAR = 0.05, SEGURAR = 0, TIRAR = 0.8, DESCER = 0.7, EMBAIXO = 0.1, SUBIR = 0.6 }),
	-- tirar os halteres do rack (ou tentar e não sair do lugar, se forem pesados demais)
	PegarHalter = tempos({ PEGAR = 0.7, SEGURAR = 0.2, TIRAR = 0.8, DESCER = 0, EMBAIXO = 0, SUBIR = 0 }),
	TentarHalter = tempos({ PEGAR = 0.7, SEGURAR = 0.2, TIRAR = 1.2, DESCER = 0, EMBAIXO = 0, SUBIR = 0 }),
	RoscaBarra = tempos({ PEGAR = 0.8, SEGURAR = 0.3, TIRAR = 1.0, DESCER = 0.6, EMBAIXO = 0.15, SUBIR = 0.8 }),
	RoscaScott = tempos({ PEGAR = 0.8, SEGURAR = 0.3, TIRAR = 0.5, DESCER = 0.6, EMBAIXO = 0.15, SUBIR = 0.8 }),
	-- máquinas de pilha: PEGAR o pegador parado, TIRAR = levar até o começo; na repetição DESCER = o movimento
	-- (puxar, empurrar, dobrar, subir), EMBAIXO = segura no fim, SUBIR = volta devagar
	Puxada = tempos({ PEGAR = 0.9, SEGURAR = 0.3, TIRAR = 0.6, DESCER = 0.6, EMBAIXO = 0.15, SUBIR = 0.8 }),
	Desenvolvimento = tempos({ PEGAR = 0.7, SEGURAR = 0.2, TIRAR = 0.5, DESCER = 0.6, EMBAIXO = 0.1, SUBIR = 0.7 }),
	TricepsPolia = tempos({ PEGAR = 0.7, SEGURAR = 0.2, TIRAR = 0.6, DESCER = 0.5, EMBAIXO = 0.15, SUBIR = 0.7 }),
	MesaFlexora = tempos({ PEGAR = 0.6, SEGURAR = 0.2, TIRAR = 0.4, DESCER = 0.6, EMBAIXO = 0.15, SUBIR = 0.7 }),
	Abdominal = tempos({ PEGAR = 0.6, SEGURAR = 0.2, TIRAR = 0.4, DESCER = 0.6, EMBAIXO = 0.2, SUBIR = 0.6 }),
	Panturrilha = tempos({ PEGAR = 0.6, SEGURAR = 0.2, TIRAR = 0.4, DESCER = 0.5, EMBAIXO = 0.2, SUBIR = 0.5 }),
	-- barra no chão: PEGAR = abaixa e segura a barra no chão. Terra: DESCER = sobe com a barra, EMBAIXO = em pé
	-- travado, SUBIR = desce até o chão. Remada: TIRAR = levanta a barra e inclina o tronco; DESCER = puxa até a
	-- barriga. Arremesso: a repetição inteira (chão -> ombros -> acima da cabeça -> chão) fica no DESCER.
	LevantamentoTerra = tempos({ PEGAR = 1.0, SEGURAR = 0.4, TIRAR = 0.1, DESCER = 1.0, EMBAIXO = 0.3, SUBIR = 0.9 }),
	RemadaCurvada = tempos({ PEGAR = 1.0, SEGURAR = 0.3, TIRAR = 1.8, DESCER = 0.5, EMBAIXO = 0.15, SUBIR = 0.7 }),
	Arremesso = tempos({ PEGAR = 1.0, SEGURAR = 0.5, TIRAR = 0.1, DESCER = 6.5, EMBAIXO = 0, SUBIR = 0 }),
	-- pedra de Atlas: PEGAR = ajusta os pés na frente da pedra; a repetição inteira fica no DESCER (as fases dela
	-- estão em src/client/PedraAtlas.luau)
	PedraAtlas = tempos({ PEGAR = 0.9, SEGURAR = 0, TIRAR = 0.1, DESCER = 4.2, EMBAIXO = 0, SUBIR = 0 }),
	-- equipamentos mitológicos: o escudo é DESCER = empurra, EMBAIXO = sustenta, SUBIR = volta para o peito; a
	-- coluna é uma repetição inteira no DESCER (chão, ombros, acima da cabeça, sustenta, chão)
	EscudoAres = tempos({ PEGAR = 0.9, SEGURAR = 0.3, TIRAR = 0.9, DESCER = 0.7, EMBAIXO = 0.5, SUBIR = 0.7 }),
	ColunaHercules = tempos({ PEGAR = 1.0, SEGURAR = 0.5, TIRAR = 0.1, DESCER = 6, EMBAIXO = 0, SUBIR = 0 }),
	-- rack: como o agachamento, mas a barra fica na frente dos ombros; DESCER = empurra para cima da cabeça
	DesenvolvimentoBarra = tempos({ PEGAR = 0.9, SEGURAR = 0.5, TIRAR = 2.4, DESCER = 0.7, EMBAIXO = 0.15, SUBIR = 0.8 }),
	RemadaMaquina = tempos({ PEGAR = 0.7, SEGURAR = 0.2, TIRAR = 0.5, DESCER = 0.6, EMBAIXO = 0.15, SUBIR = 0.8 }),
	-- tatame: deitado com as anilhas na barriga; DESCER = sobe o tronco até sentar, SUBIR = deita devagar
	AbdominalSolo = tempos({ PEGAR = 0.6, SEGURAR = 0.2, TIRAR = 0.5, DESCER = 0.8, EMBAIXO = 0.15, SUBIR = 0.8 }),
	-- esteira: TIRAR = a lona acelera e ele começa a andar/correr; depois conta sozinho (src/server/Barra.luau)
	Corrida = tempos({ PEGAR = 0.3, SEGURAR = 0, TIRAR = 1.2, DESCER = 0.3, EMBAIXO = 0, SUBIR = 0.3 }),
}

return Tempos
