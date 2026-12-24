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
| Dono do Pódio | troféu de ouro | JayCutelo.png | rbxassetid://113844326187690 |
| Esmaga-Anilha | anilha de ferro enorme | BigRamao.png | rbxassetid://116422648988817 |
| Ombros de Granada | granada | KaiGrenade.png | rbxassetid://115975200807471 |
| Rei da Pose | coroa de ouro com gemas | ChrisBumpstrong.png | rbxassetid://97888109153108 |
| Minotauro | cabeça de touro com argola | RonnieColemao.png | rbxassetid://74084344834448 |
| Demônio do Ferro | máscara de demônio | EddieHalk.png | rbxassetid://130394298123388 |
| Colosso da Neve | montanha nevada | AMontanha.png | rbxassetid://91073113990988 |
| Lenda Imortal | coroa de louros com estrela | Arnoldao.png | rbxassetid://74946686908966 |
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
| Braceletes de Hefesto | bracelete de ouro com a chama | BraceletesHefesto.png | rbxassetid://117145002901300 |
| Cinturão de Hipólita | cinto de ouro com o machado duplo | CinturaoHipolita.png | rbxassetid://121028079128796 |
| Grevas de Aquiles | greva de ouro com a palmeta | GrevasAquiles.png | rbxassetid://99224540958744 |
| Coroa de Apolo | coroa de raios com o sol | CoroaApolo.png | rbxassetid://98166913872713 |
| Ombreiras de Atlas | ombreira de ouro com o globo | OmbreirasAtlas.png | rbxassetid://130996574118289 |
| Manto de Zeus | manto azul com a águia | MantoZeus.png | rbxassetid://136498180212468 |

Os seis últimos são a própria malha do nível 4, fotografada no Blender por `tools/equipamentos/evolucao_previa.py`.

## Invocação de classe (a roleta)

Desenhadas por `tools/icones/invocacao.py`, a primeira versão. Só o brilho continua em uso (`src/client/Invocacao.luau`).

| Imagem | Desenho | Arquivo | Imagem |
|---|---|---|---|
| Círculo de invocação | anéis, faixa de grega, 12 losangos e um sol de doze lados (branco) | circulo.png | rbxassetid://133588240834435 |
| Brilho | brilho redondo macio (branco): o orbe e o miolo | brilho.png | rbxassetid://74075317831781 |
| Verso da carta | mármore escuro, moldura de ouro e o templo | verso.png | rbxassetid://108965765924254 |

### Círculos novos: três camadas por raridade

Desenhados por `tools/icones/circulos.py`, prontos em `assets/invocacao/`. Já vêm na cor da raridade (miolo das linhas
quase branco, halo colorido), então não precisam de `ImageColor3`. No círculo montado, a externa ocupa 100%, a média 73% e a interna
45% do quadro.

| Raridade | Cor | Inscrição da camada externa | Desenho |
|---|---|---|---|
| comum | bronze | ΝΟΥΣ ΥΓΙΗΣ ΕΝ ΣΩΜΑΤΙ ΥΓΙΕΙ (mente sã em corpo são) | aro de bronze com rebites, meandro |
| rara | azul | ΓΝΩΘΙ ΣΑΥΤΟΝ (conhece-te a ti mesmo) | mapa das estrelas, luas, rosa dos ventos |
| epica | roxo | ΠΥΡ ΑΕΙΖΩΟΝ (fogo sempre vivo) | anel de chamas, tridentes |
| lendaria | ouro | ΚΛΕΟΣ ΑΦΘΙΤΟΝ (glória que não morre) | raios de sol, coroa de louros |
| mitica | rubi | ΜΟΛΩΝ ΛΑΒΕ (venha pegar) | pontas de lança, oito escudos com lambda |
| god | ouro e branco | ΤΑ ΔΕ ΠΑΝΤΑ ΟΙΑΚΙΖΕΙ ΚΕΡΑΥΝΟΣ (o raio governa tudo) | ouro, joias, relâmpagos correndo pelo anel |
| dev | roxo intenso | ΠΡΩΤΙΣΤΑ ΧΑΟΣ ΓΕΝΕΤΟ (primeiro veio o Caos) | anel de pedra partido, argolas inclinadas, buraco negro |

Ids das imagens (usados em `src/client/Invocacao.luau`):

| Raridade | externa | media | interna |
|---|---|---|---|
| comum | `128746962251422` | `110591223727705` | `70526014594112` |
| rara | `99368655716594` | `139663257141249` | `76059168060756` |
| epica | `129316244189796` | `112888246976512` | `138233407998486` |
| lendaria | `135661554030250` | `108566401086307` | `132466214252282` |
| mitica | `134276392350087` | `113524593011931` | `127412820568671` |
| god | `76402242231380` | `84444451851565` | `123215756895264` |
| dev | `125719329539506` | `116425082536147` | `126237665634652` |

Efeitos: raios `136563597646617`, feixe `109814833260167`, clarao `98764097917283`, onda `108315180390477`, faisca `96864786370172`, chama `120900217629336`, relampago1 `104371584556934`, relampago2 `82462308209857`, fragmentos `98284070524253`.

Efeitos `fx_*` (brancos, para tingir): raios, feixe, clarao, onda, faisca, chama, relampago1, relampago2. `fx_fragmentos` é
uma folha 2x2 de pedras, já com cor.

Sons (`tools/sons/invocacao.py`, sintetizados, em `assets/invocacao/sons/`): inicio, acumulo, impacto e um revela_ por
raridade. Ids: inicio `88882977625084`, acumulo `72956934234446`, impacto `139347676616417`, comum `126303872460168`, rara `99522616735229`, epica `83680613128967`, lendaria `108123882693311`, mitica `72041385527830`, god `109465924483060`, dev `129444934787989`. O trovão do Zeus é o que o jogo já usa (rbxassetid://9126099928).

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
| Trofeu | taça (mesma imagem de Dono do Pódio) | `rbxassetid://113844326187690` |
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

## Tela de carregamento (Monte Olimpo)

Cenário próprio em camadas, modelado e renderizado no Blender por `tools/carregamento/olimpo.py` (usa as estátuas de
`assets/templo.glb`) e montado por `tools/carregamento/artes.py`; PNGs em `assets/carregamento`. O Roblox entrega cada
imagem com no máximo 1024 px, por isso o templo vai em duas metades. Título em Cinzel (Google Fonts, licença OFL).
Usadas em `src/first/TelaCarregamento.luau`.

| Imagem | Id |
| --- | --- |
| ceu | 132970537510443 |
| templo_e | 72610660102705 |
| templo_d | 96753438676374 |
| mar | 114469717191748 |
| nuvem_a | 125320816299827 |
| nuvem_b | 105443899709937 |
| titulo | 92594817327353 |
| simbolo | 85940991588372 |
| folha | 74896233531970 |

## Minimapa e Mapa do Olimpo

Feitos por `tools/mapa/` (veja `docs/COMPLEXO_DOS_HEROIS.md`), PNGs em `assets/mapa`.

| Imagem | Id |
| --- | --- |
| carta_1_1 / carta_1_2 | 84154628495920 / 95540875081858 |
| carta_2_1 / carta_2_2 | 111387724782977 / 126850368317749 |
| carta_3_1 / carta_3_2 | 115526257562902 / 125169297093122 |
| moldura | 88722505997384 |
| placa | 107544839666443 |
| marcadores (folha 4x4) | 134319649137241 |

## Loja de Robux, presentes e comunidade

Feitos por `tools/icones/premium.py`, PNGs em `assets/icones_premium`. As malhas das Asas de Nike e do Halo solar vêm de
`tools/premium/asas_halo.py` (`assets/premium/visuais.glb`, modelo 103707164758295, em `ServerStorage.ModelosVisuais`).

| Imagem | Id |
| --- | --- |
| Tridente | 80833318411256 |
| Cadeado | 78845305026252 |
| Comunidade | 80026260238197 |
| Asas | 76574954039008 |
| Oferta | 138443770226740 |
| Tanga | 123260255871905 |
| Rastro | 86649569946179 |
| Presente | 76133585546220 |
| Patrono | 74686866277250 |
| Halo | 121869889001848 |
