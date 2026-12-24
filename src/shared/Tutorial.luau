--!strict
-- TUTORIAL GUIADO: os passos, na ordem. Quem confere e avança é o servidor (src/server/Tutorial.luau); a seta e o
-- cartão são de src/client/TutorialTela.luau. Obrigatório na primeira vez; depois se refaz na recepção.

local Tutorial = {}

export type Passo = { id: string, titulo: string, texto: string, toque: string?, meta: number? } -- toque: o texto no celular

Tutorial.PASSOS = {
	{ id = "recepcao", titulo = "Fale com a recepcionista", texto = "Siga as setas douradas até a recepção, dentro do templo, e aperte F.", toque = "Siga as setas douradas até a recepção, dentro do templo, e toque no botão dela." },
	{ id = "aparelho", titulo = "Vá até o supino", texto = "Siga as setas e segure E perto do banco para deitar nele.", toque = "Siga as setas e toque no botão do banco para deitar nele." },
	{ id = "repeticoes", titulo = "Faça 5 repetições", texto = "Clique para erguer a barra. Cada repetição dá força aos músculos do exercício e gasta estamina.", toque = "Toque na tela para erguer a barra. Cada repetição dá força aos músculos do exercício e gasta estamina.", meta = 5 },
	{ id = "peso", titulo = "Mude o peso da barra", texto = "Escolha uma anilha embaixo, ou Tirar. Mais peso dá mais força, mas ninguém avisa o seu limite: se passar dele, a repetição falha.", meta = 1 },
	{ id = "sair", titulo = "Saia do aparelho", texto = "Aperte Espaço para levantar. Funciona em todos os aparelhos.", toque = "Toque em pular para levantar. Funciona em todos os aparelhos." },
	{ id = "esteira", titulo = "Corra na esteira", texto = "Correr recupera a estamina e aumenta o seu máximo. Siga as setas, segure E e deixe correr.", toque = "Correr recupera a estamina e aumenta o seu máximo. Siga as setas, toque no botão e deixe correr.", meta = 8 },
	{ id = "presente", titulo = "Pegue o presente do dia", texto = "Saia da esteira, abra Presentes no menu da esquerda e resgate. Volte todo dia: tem um novo." },
} :: { Passo }

Tutorial.PREMIO = 10000 -- só na primeira vez
Tutorial.PULAR = 120 -- segundos no mesmo passo até dar para pular (ninguém fica preso por um erro)

return Tutorial
