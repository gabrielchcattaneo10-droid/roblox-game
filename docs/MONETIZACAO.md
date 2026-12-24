# Monetização

Catálogo, preços e IDs: `src/shared/Premium.luau`. Venda e entrega: `src/server/Compras.luau` e `Entrega.luau`.

## Como ligar um produto

1. Criar no Creator Hub: **Monetization → Developer Products** ou **Monetization → Passes** (ícone quadrado de até 512×512, recorte redondo; tudo o que importa no meio).
2. Copiar o ID para o campo `roblox` da linha certa em `src/shared/Premium.luau`.
3. Enquanto `roblox = 0`, o item **não aparece no jogo publicado**. No Studio ele aparece como "SEM ID" e a compra é um teste, sem Robux.

Produto e passe **não podem ser apagados** depois de criados (só tirados de venda). O preço mostrado no jogo é o que a Roblox devolver.

## O que cadastrar

### Developer Products (podem ser comprados várias vezes)

| Campo `id` | Nome (pt) | Nome (en) | Robux | Descrição curta | Ícone (`assets/icones_premium` ou `docs/icones.md`) |
|---|---|---|---|---|---|
| PacoteHeroi | Pacote do Herói | Hero Pack | 85 | Força em dobro 1 h, $ 50.000 e a Tanga do Herói | Oferta |
| PacoteCampeao | Pacote do Campeão | Champion Pack | 139 | Força, dinheiro e vigor por 1 h, $ 50.000 e o Rastro do Campeão | Oferta |
| PacoteDivino | Pacote Divino | Divine Pack | 599 | Asas de Nike, Halo solar, Tanga divina, força em dobro 3 h e $ 400.000 | Oferta |
| Forca15 | Força em dobro, 15 min | Double Strength, 15 min | 25 | Cada repetição dá o dobro de força | Força x2 |
| Forca60 | Força em dobro, 1 h | Double Strength, 1 h | 79 | idem | Força x2 |
| Forca180 | Força em dobro, 3 h | Double Strength, 3 h | 199 | idem | Força x2 |
| Moedas15 | Dinheiro em dobro, 15 min | Double Cash, 15 min | 19 | As missões pagam o dobro | Moedas |
| Moedas60 | Dinheiro em dobro, 1 h | Double Cash, 1 h | 49 | idem | Moedas |
| Vigor15 | Vigor, 15 min | Vigor, 15 min | 15 | Cada repetição gasta metade da estamina | Coração |
| Vigor60 | Vigor, 1 h | Vigor, 1 h | 39 | idem | Coração |
| Furia30 | Fúria dos Titãs, 30 min | Fury of the Titans, 30 min | 69 | Os três impulsos ao mesmo tempo | Fogo |
| Invocacoes1 | 1 invocação | 1 invocation | 19 | Sorteia uma bênção; chances no jogo | Raio |
| Invocacoes5 | 5 invocações | 5 invocations | 85 | Sorteia cinco vezes; chances no jogo | Raio |
| Dinheiro50 | Bolsa de dracmas | Pouch of Drachmas | 25 | $ 50.000 do jogo | Bolsa |
| Dinheiro150 | Baú de dracmas | Chest of Drachmas | 65 | $ 150.000 do jogo | Baú |
| Dinheiro400 | Tesouro do templo | Temple Treasure | 149 | $ 400.000 do jogo | Tesouro |

Já existem e já estão ligados: 1, 5 e 15 rerolls (15, 69 e 179 Robux).

### Game Passes (uma vez, para sempre)

| Campo `id` | Nome (pt) | Nome (en) | Robux | Ícone |
|---|---|---|---|---|
| AsasNike | Asas de Nike | Wings of Nike | 299 | Asas |
| HaloSolar | Halo solar | Solar Halo | 199 | Halo |
| RastroOuro | Rastro de ouro | Golden Trail | 75 | Rastro |
| RastroRaios | Rastro da tempestade | Storm Trail | 75 | Rastro |
| Purpura | Tanga púrpura imperial | Imperial Purple Loincloth | 49 | Tanga |
| Obsidiana | Tanga de obsidiana | Obsidian Loincloth | 49 | Tanga |
| Patrono | Patrono do Olimpo | Patron of Olympus | 249 | Patrono |

| TrilhasOlimpo | Trilhas do Olimpo | Olympus Soundtrack | 99 | Lira |
| ClasseZeus (em `src/shared/Loja.luau`, campo `passe`) | Classe Zeus | Zeus Class | 999 | Raio (Zeus) |

Já existe: Supino de ouro (500 Robux). As descrições de cada visual estão em `src/shared/Visuais.luau`, com o inglês em `src/shared/Textos.luau`.

O jogo confere a posse dos passes ao entrar e logo após a compra. Se um dia usar *free trial* de passe, testar antes: a posse passa a vencer.

## Por que esses preços

- Três degraus: até 50 Robux para experimentar, 65 a 199 para quem joga sempre, 249 a 599 para quem quer o visual completo.
- A economia dos pacotes é calculada em cima da soma dos avulsos (18%, 27% e 29%). O jogo confere isso ao iniciar: pacote que não sai mais barato gera erro. A peça exclusiva não entra na conta.
- Quem já tem um passe que vem no pacote recebe $ 100.000 no lugar da peça repetida.

## Regras de equilíbrio

- **Zeus por 999 Robux** foi pedido em 23/12/2026: é a exceção, porque a classe dá +80x de força por repetição no treino.
- **Fora isso, nada de força permanente vendida diretamente.** Os impulsos são temporários; o tempo só corre com o jogador no jogo e fora das provas.
- Impulsos e bênçãos **não têm efeito nas provas** nem nas competições oficiais. O que se ganhou treinando com eles continua valendo como força normal.
- Bênçãos e rerolls também vêm de graça nos presentes diários.

### Pontos que ainda pedem decisão

1. **Supino de ouro** é um passe antigo que dobra, para sempre, a força ganha naquele aparelho. Contraria a regra nova. Não mexi porque já existe; também dá para comprá-lo com dinheiro do jogo ($ 1.000.000).
2. **Dinheiro comprado compra "Força em dobro para sempre"** ($ 5.000.000) e a classe Zeus ($ 25.000.000). Com o maior pacote (400 mil por 149 Robux) são cerca de 1.900 e 9.300 Robux: caro, mas possível.
3. As competições oficiais usam a força de cada um. Quem treinou mais (com ou sem impulso) leva vantagem; só a Escadaria tem carga igual para todos.

## Músicas

- As 12 faixas grátis são da biblioteca da Roblox (DistroKid), abertas para uso em jogos. Não são "sem copyright": têm dono, mas o uso dentro da Roblox é liberado.
- **Não vendemos essas faixas.** Os termos da Roblox (seção 5.a.iii, lida por citação no fórum; a página oficial não abriu) dizem que o criador não pode cobrar para ouvir uma faixa licenciada nem montar um serviço de música.
- As pagas são originais, compostas por `tools/musicas/compor.py`, sem amostra nem melodia de terceiros. Arquivos em `assets/musicas`.

## Sorteios pagos (importante)

A Roblox proíbe a venda de itens aleatórios para jogadores de alguns lugares. O jogo pergunta a ela por jogador (`PolicyService`) e, quando é proibido, esconde a compra e recusa no servidor. **Na sua própria conta a resposta foi "proibido"**: você não vai ver a compra de invocações nem de rerolls, e outros jogadores da mesma região provavelmente também não. Por isso nenhum pacote contém sorteio.

As chances aparecem na tela antes da compra. Uma invocação nunca tira nem piora uma bênção, e cair a classe repetida devolve o reroll.

## Recibos

- `ProcessReceipt` entrega uma vez por compra: o recibo fica guardado no perfil, e só é confirmado depois de salvar.
- Se o jogador sair antes, a Roblox reenvia o recibo na próxima entrada.
- **Ainda não testado com Robux de verdade.** O primeiro teste deve ser com o produto mais barato, no jogo publicado e privado.
