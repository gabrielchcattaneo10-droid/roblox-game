# Ícones das classes e da loja

Desenhados por `tools/icones/gerar.py`. São formas 2D com o mesmo sombreamento: metal em relevo, luz de cima à esquerda,
contorno escuro, sombra curta e fundo transparente, em PNG 256x256. Foram enviados para a conta do dono do jogo pelo Studio, e os
ids abaixo são os que o envio devolveu. O id fica no campo `icone` de `src/shared/Classes.luau` e `src/shared/Loja.luau`.

Para trocar um ícone: mudar o desenho em `gerar.py`, gerar (`python -I tools/icones/gerar.py pasta`), enviar o PNG
de novo e pôr o id novo no campo `icone` e aqui.

## Classes

| Classe | Desenho | Arquivo | Imagem |
|---|---|---|---|
| Sedentário | sofá de couro vinho | Sedentario.png | rbxassetid://140491524832147 |
| Frango | coxa de frango assada | Frango.png | rbxassetid://76274331002633 |
| Iniciante | halter pequeno de ferro | Iniciante.png | rbxassetid://116445982884655 |
| Rato de Esteira | cronômetro (cardio sem fim) | RatoDeEsteira.png | rbxassetid://94595017802246 |
| Estagiário da Academia | prancheta com a lista de tarefas | Estagiario.png | rbxassetid://70815129322766 |
| Marombeiro | braço dobrado mostrando o bíceps | Marombeiro.png | rbxassetid://95689827513884 |
| Gladiador | gládio (espada curta romana) | Gladiador.png | rbxassetid://82872361536794 |
| Viking | machado de guerra | Viking.png | rbxassetid://124509238385564 |
| Lutador de Arena | luva de boxe vermelha | Lutador.png | rbxassetid://87185137228180 |
| Espartano | escudo de bronze com o lambda | Espartano.png | rbxassetid://131908961421154 |
| Titã de Ferro | kettlebell de ferro | TitaDeFerro.png | rbxassetid://112076278651325 |
| Bárbaro | chama | Barbaro.png | rbxassetid://121831789001057 |
| Samurai de Aço | katana | SamuraiDeAco.png | rbxassetid://119333391350249 |
| Jay Cutelo | troféu de ouro | JayCutelo.png | rbxassetid://113844326187690 |
| Big Ramão | anilha de ferro enorme | BigRamao.png | rbxassetid://116422648988817 |
| Kai Grenade | granada | KaiGrenade.png | rbxassetid://115975200807471 |
| Chris Bumpstrong | coroa de ouro com gemas | ChrisBumpstrong.png | rbxassetid://97888109153108 |
| Ronnie Colemão | cabeça de touro com argola | RonnieColemao.png | rbxassetid://74084344834448 |
| Eddie "Besta" Halk | máscara de demônio | EddieHalk.png | rbxassetid://130394298123388 |
| A Montanha | montanha nevada | AMontanha.png | rbxassetid://91073113990988 |
| Arnoldo Schwarzenegão | coroa de louros com estrela | Arnoldao.png | rbxassetid://74946686908966 |
| Hércules | cabeça de leão | Hercules.png | rbxassetid://127500188874124 |
| Ares, Deus da Guerra | elmo de guerra de bronze com crista vermelha | Ares.png | rbxassetid://94526334072314 |
| Thor, Deus do Trovão | raio azul | Thor.png | rbxassetid://125641294003499 |
| Atlas, Carregador do Mundo | o globo erguido por dois braços | Atlas.png | rbxassetid://100888627996673 |
| Zeus, Rei do Olimpo | raio dourado | Zeus.png | rbxassetid://109407335681224 |
| O Criador | cubo geométrico roxo | OCriador.png | rbxassetid://120327575988751 |

## Loja (buffs e acessórios)

| Item | Desenho | Arquivo | Imagem |
|---|---|---|---|
| Força em dobro | braço forte com selo 2x | ForcaDobro.png | rbxassetid://84264616173150 |
| Estamina em dobro | coração com selo 2x | EstaminaDobro.png | rbxassetid://91395889204609 |
| Classe Zeus | raio dourado (a mesma imagem do Zeus) | Zeus.png | rbxassetid://109407335681224 |
| Supino de ouro | barra de ouro no suporte do supino | SupinoOuro.png | rbxassetid://135756109309410 |
| Sandálias de Hermes | pé com a sandália amarrada e a asa | SandaliasHermes.png | rbxassetid://113668006519070 |
| Colar de Hércules | colar de contas com o medalhão do leão | ColarHercules.png | rbxassetid://101716442369894 |
| Elmo espartano | elmo espartano de aço escuro | Elmo.png | rbxassetid://75457885235968 |
| Manto do Leão de Nemeia | manto de pele com a cabeça do leão | MantoLeao.png | rbxassetid://112085741367003 |

## Invocação de classe (a roleta)

Desenhadas por `tools/icones/invocacao.py`, usadas em `src/client/ClassesTela.luau`. As brancas são tingidas pela tela
na cor de cada raridade.

| Imagem | Desenho | Arquivo | Imagem |
|---|---|---|---|
| Círculo de invocação | anéis, faixa de grega, 12 losangos e um sol de doze lados (branco) | circulo.png | rbxassetid://133588240834435 |
| Brilho | brilho redondo macio (branco): o orbe e o miolo | brilho.png | rbxassetid://74075317831781 |
| Verso da carta | mármore escuro, moldura de ouro e o templo | verso.png | rbxassetid://108965765924254 |

## Interface (identidade OLYMPUS)

Gerados por `tools/icones/interface.py` (mesmo estilo dos ícones das classes) e usados por `src/client/Estilo.luau` (`Estilo.IMG`).
Paleta: mármore escuro, bronze, ouro; vinho nas ações especiais (fechar, evento). Nenhum emoji na interface.

| Nome | Desenho | Imagem |
|---|---|---|
| Loja | bolsa de couro com dracma | `rbxassetid://89918662319615` |
| Atributos | três colunas de alturas diferentes | `rbxassetid://105443207202313` |
| Missoes | pergaminho com selo vinho | `rbxassetid://70494625582659` |
| Evento | espada cravada na areia | `rbxassetid://97958478818759` |
| Classe | frontão de templo | `rbxassetid://98119984314627` |
| Inventario | baú com ferragens de ouro | `rbxassetid://81276180680947` |
| Recepcao | sino de bronze | `rbxassetid://131958391041563` |
| Marquinho | haltere de ouro | `rbxassetid://122437636561284` |
| Config | engrenagem de bronze | `rbxassetid://113156121340156` |
| Dinheiro | pilha de dracmas com a coruja de Atena | `rbxassetid://138401699539222` |
| Estamina | coração | `rbxassetid://125761317437885` |
| Forca | braço flexionado | `rbxassetid://91270366191217` |
| Regen | gota verde com + | `rbxassetid://113611260041968` |
| Altura | coluna com régua | `rbxassetid://79762720219647` |
| Dado | dado de marfim (rerolls) | `rbxassetid://111366763691223` |
| Trofeu | taça (mesma imagem de Jay Cutelo) | `rbxassetid://113844326187690` |
| Ouro | medalha 1 | `rbxassetid://105798066549324` |
| Prata | medalha 2 | `rbxassetid://100265889121165` |
| Bronze | medalha 3 | `rbxassetid://136782004846629` |
| Lira | lira (música) | `rbxassetid://83482748540604` |
| Olho | olho aberto (mostrar / ver aura) | `rbxassetid://129699357280253` |
| OlhoFechado | olho fechado (esconder) | `rbxassetid://90785271151629` |
| Visto | visto verde | `rbxassetid://123939131833992` |
| Livro | livro aberto (tutorial) | `rbxassetid://140408713644012` |
| Tocha | tocha acesa | `rbxassetid://126402740554551` |
| Espadas | espadas cruzadas (pontos do evento) | `rbxassetid://94971946970293` |
| Raio | raio amarelo | `rbxassetid://74303274678765` |
| EstrelaCheia | estrela de nível cheia | `rbxassetid://100927970883597` |
| EstrelaVazia | estrela de nível vazia | `rbxassetid://109104965989701` |
| Seta | seta (gira para os lados) | `rbxassetid://131593051290291` |
| Proxima | próxima faixa | `rbxassetid://132638914092942` |
| Pausa | pausa | `rbxassetid://97439491638741` |
| Subir | evoluir | `rbxassetid://83976714743645` |
| Marmore | textura de mármore escuro 256 px, emenda sem costura | `rbxassetid://139449028307032` |
| Meandro | uma volta da grega, branca, repete em Tile | `rbxassetid://88776936334137` |
