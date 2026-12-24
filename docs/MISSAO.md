# Andamento da missão

Atualizado em 23/12/2026.

| Etapa | Situação |
|---|---|
| Complexo dos Heróis (Escudo, Coluna e Pedra, quatro versões cada) | Pronto; testado com um jogador |
| Minimapa e Mapa do Olimpo (tecla M) | Refeitos sobre a planta real do mundo; vistos em computador, celular e tablet simulados |
| Acessórios: dez itens com cinco visuais e tela de evolução | Prontos; compra, evolução e encaixe testados com um jogador (`docs/ACESSORIOS.md`) |
| Provas individuais contra rivais (4) | Prontas; testadas do começo ao fim |
| Competições oficiais (4) | Prontas; ciclo inteiro testado no Studio com um jogador |
| Arenas, palco, Escadaria e Portal | Reconstruídos |
| Painel central (menu Olimpo) | Pronto |
| Loja premium, impulsos, bênçãos, pacotes, visuais | Prontos; compras só simuladas no Studio (`docs/MONETIZACAO.md`) |
| Presentes diários (7 dias) | Prontos; semana inteira e pedidos repetidos testados no servidor |
| Tutorial guiado | 7 passos obrigatórios na primeira vez, com setas; jogado do início ao fim no Studio (`src/shared/Tutorial.luau`) |
| Músicas | 12 grátis e 4 originais (`src/shared/Musicas.luau`) |
| Comunidade | Tela pronta, escondida até existir o grupo (`docs/LANCAMENTO.md`) |
| Inglês | Cerca de 1.000 textos em `src/shared/Textos.luau`; conferido pelo tradutor, não num cliente em inglês |
| Ícone, miniaturas e descrição | Prontos em `assets/divulgacao` e `docs/DIVULGACAO.md`; nada enviado |
| Guildas, Hall da Fama, Ambiente, Polimento | Só planejados: `docs/PLANO_ESPACIAL.md` |

Como os eventos funcionam e como testar: `docs/EVENTOS.md`.

## Limitações conhecidas

- Nunca foi testado com dois ou mais jogadores reais: colocação entre atletas, várias baterias e desempate de pódio.
- A viagem entre servidores (inscritos em servidores diferentes) não roda no Studio: só com o jogo publicado.
- Complexo dos Heróis: a estação ocupada recusa trocas, mas isso só foi testado com o próprio jogador treinando.
- As provas nunca foram jogadas em celular; com armadura completa só a largada da Escadaria foi vista.
- Níveis Herói e Semideus: só o Fisiculturismo Herói foi jogado; o ritmo dos rivais na Escadaria e na canga foi simulado.
- 21.768 peças e 104 luzes no mapa, acima da meta (60 quadros por segundo no PC de desenvolvimento).
- Acessórios: no supino a capa passa por dentro do banco (a do Leão já fazia isso).
- Acessórios: sair e entrar de novo não foi testado com o salvamento real (só a leitura e a gravação do perfil, em separado, e o renascer).
- No celular os textos da tela de evolução ficam pequenos.
