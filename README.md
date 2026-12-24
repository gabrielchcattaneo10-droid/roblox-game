# roblox-game

Jogo Roblox sincronizado com o Roblox Studio pelo [Rojo](https://rojo.space) (versão 7.4).

## Pastas

- `src/server` → vai para **ServerScriptService > Server** (código que roda no servidor)
- `src/client` → vai para **StarterPlayer > StarterPlayerScripts > Client** (código que roda no jogador)
- `src/shared` → vai para **ReplicatedStorage > Shared** (módulos usados pelos dois lados)

Nomes de arquivo:
- `nome.server.luau` → Script de servidor
- `nome.client.luau` → LocalScript
- `nome.luau` → ModuleScript

## Como usar

```bash
cd ~/roblox-game
git pull
rojo serve
```

Depois, no Roblox Studio, abra a aba **Plugins > Rojo** e clique em **Connect**.
Aperte **Play** e veja as mensagens na janela **Output** (menu **View > Output**).

Edite os arquivos em `src/` no seu editor: o Studio atualiza sozinho enquanto o `rojo serve` estiver rodando.

## O jogo: Academia

- `src/server/Templo.luau` → a arquitetura do mapa: monte, esplanada, escadaria, salão, pátio, câmara, mirante, via sacra e a luz
- `src/server/Decoracao.luau` → estátuas, relevo do frontão, fontes, canteiros, bandeiras e relíquias (só cenário). As esculturas
  vêm de `assets/templo.glb` (gerado por `tools/templo/exportar.py`): Import 3D em `ServerStorage > ModelosTemplo`. Sem elas
  aparecem urnas no lugar e um aviso no console
- `src/server/Atmosfera.luau` → nuvens do céu, mar de nuvens no vale, água das fontes e brilhos no ar (efeitos sem laço)
- `src/server/Academia.luau` → constrói os aparelhos e diz onde cada um fica (aparece quando você aperta **Play**)
- `src/server/Sobreposicao.luau` → acha peças com faces no mesmo plano (que piscam) e afasta uma da outra, com o mapa montado
- `src/server/Ambiente.luau` → decoração: jardim com a oliveira, ranking, loja do Marquinho, recepção, esteiras, pedestal do supino de ouro, enfeites
- `src/server/Pecas.luau` → medidas do salão (`W`, `D`, `ALTURA`) e as alturas do piso (`CHAO`, `BAIXO`), cores e as funções que criam as peças
- `src/client/folhas.client.luau` → folhas caindo da oliveira (só na tela de cada jogador)
- `src/client/ambiente.client.luau` → sons de vento, pássaros e água, bandeiras balançando e as pombas (só na tela de cada jogador)
- `src/client/longe.client.luau` → esconde de longe o que não dá para ver (músculos miúdos, barra e cinto da tanga, enfeites): alivia servidor cheio e celular
- `src/server/Corpo.luau` → todo jogador nasce com o avatar padrão do Roblox; cria, prende e faz crescer as peças de músculo
- `src/shared/MusculosConfig.luau` → **configuração dos músculos**: grupos, peças, onde prendem, tamanho, escala mín/máx, MeshId/TextureID
- `src/server/Dados.luau` → salva o progresso de cada jogador
- `src/server/main.server.luau` → liga tudo e cuida do treino
- `src/shared/Musculos.luau` → regras: lista de músculos, o que cada aparelho treina, velocidade de crescimento
- `src/client/main.client.luau` → tela com o progresso (%) de cada grupo
- `assets/corpo.glb` e o resto de `assets/` / `tools/tronco/` → o corpo antigo (pele que se deformava), não é mais usado
- `assets/corpo_niveis.npz` → a mesma malha no 0%, 50% e 100% (guardada para não precisar do Blender)
- `tools/tronco/` → o corpo esculpido por código (veja "Mudar o corpo" abaixo); as mãos em `tools/tronco/mao.py`

### Como os músculos funcionam

Todo jogador nasce com o **avatar padrão R15 do Roblox** (corpo bloco, uma cor de pele; o short é opcional:
`AVATAR` em `src/shared/MusculosConfig.luau`). O avatar de cada um é ignorado.

Cada grupo muscular (Peitoral, Costas, Ombros, Bíceps, Tríceps, Antebraços, Abdômen, Glúteos, Quadríceps,
Posteriores, Panturrilhas) é feito de **peças fixas** (um MeshPart por peça e lado), presas na parte do corpo com
um Weld: acompanham as animações. Cada peça começa pequena e **escondida dentro do corpo** (no 0% nem aparece) e
cresce até o tamanho final, saindo de dentro para fora (o centro também anda do meio do corpo até o `offset`).
O crescimento é animado (TweenService). Tudo é feito pelo servidor dentro do personagem, então todo mundo vê o
físico de todo mundo, e é refeito quando o personagem renasce.

O progresso de cada grupo (0 a 1, o "%" da tela) é a média das cabeças de músculo dele (`musculos` no config),
que ganham pontos com o treino (`Musculos.EXERCICIOS`) e são salvas no DataStore. Função:
`Corpo.AtualizarMusculo(player, grupo, progresso)`.

**Hoje cada músculo é montado com várias peças lisas**, uma por cabeça, no formato e na posição da anatomia real
(peitoral clavicular e esternal, 6 gomos do abdômen, 3 porções do deltoide, tríceps em ferradura, 4 do
quadríceps, 2 cabeças da panturrilha etc.; são 72 peças). Para colocar os seus modelos anatômicos:
1. Modele cada músculo no Blender/ZBrush já na proporção do avatar R15 padrão (até 20.000 triângulos, pivô
   no centro do músculo, bordas um pouco sobrepostas com as vizinhas) e importe pelo Asset Manager.
2. **Jeito simples:** cole o MeshId e o TextureID na peça em `MusculosConfig.luau` (`meshId = "rbxassetid://..."`,
   `textureId = ...`; para o lado esquerdo diferente, `meshIdEsquerda`/`textureIdEsquerda`). Ajuste `tamanho`
   para o Size do mesh.
3. **Com normal map (fibras e veias):** crie a pasta **ServerStorage > ModelosMusculos** no Studio e coloque o
   MeshPart pronto (com a SurfaceAppearance em TintMask) com o nome da peça: `Biceps_D`, `Biceps_E` ou só
   `Biceps`. Ele tem prioridade sobre o `meshId` (o Roblox não deixa script colocar normal map).
4. Ajuste `offset` (onde fica o centro no tamanho máximo e o giro), `escalaMinima` (tem que ficar dentro do
   corpo) e `escalaMaxima`. Os valores gerais estão em `ESCALA_MINIMA`, `ESCALA_MAXIMA`, `RECUO_INICIAL` e
   `TEMPO_CRESCER`. Teste com o painel do Studio (abaixo).

O corpo antigo (StarterCharacter) é guardado sozinho em **ServerStorage > StarterCharacter_Antigo** quando o
jogo começa; pode apagar ele do **StarterPlayer** no Studio.

Para treinar: chegue perto de um aparelho e segure **E**. No **supino** o primeiro **E** deita no banco: as duas mãos sobem e seguram a barra parada
no suporte e depois tiram a barra até em cima dos ombros. Daí em diante cada **clique** (ou **E**, ou toque na
tela) é uma repetição: a barra desce até encostar no peito e sobe. **Espaço** levanta do banco.
No **agachamento** é a mesma ideia: o primeiro **E** põe o jogador embaixo da barra, as mãos seguram a barra
parada nos ganchos, ela assenta nas costas e ele dá uns passos para trás; cada **clique** é um agachamento
(quadril para trás até a coxa ficar paralela ao chão) e **Espaço** sai do aparelho
As **roscas** com aparelho ficam no fundo da academia: o primeiro **E** pega o peso e cada **clique** sobe até o
ombro (o cotovelo fica parado) e desce devagar:
- **Rosca com barra** (em pé): pega a barra no suporte com as mãos por baixo.
- **Rosca Scott** (máquina): senta, apoia os braços na almofada inclinada e gira a alavanca.

**Halteres:** no canto da esquerda tem um rack comprido com pares de 2 a 40 kg. Passando o mouse em cima de um
par aparece o peso; **segurando o clique** (ou o dedo) ele tira os halteres do rack, dá uns passinhos para trás
e sai andando com eles na mão (mais devagar se forem pesados para ele). Se forem mais pesados que a força dele,
ele tenta, os halteres não saem e aparece "muito pesado". Perto do **banco ajustável** aparecem os botões
**Rosca direta**, **Supino reto** e **Supino inclinado**: o encosto inclina (sentado, deitado ou a 35°) e cada
**clique** (ou **E**) é uma repetição; **Espaço** levanta do banco com os halteres. Para devolver, volta ao rack
e aperta **E**. Código: `src/server/Halteres.luau` (servidor) e o fim de `src/client/barra.client.luau`.
As variações são a tabela `ROSCAS` em `src/client/barra.client.luau`. Para fazer outra, copie uma função
`construir…` em `src/server/Academia.luau` e acrescente a linha nas três tabelas (`ROSCAS`, `TemposBarra` e
`Musculos.EXERCICIOS`, e `Pesos.EXERCICIOS` para o peso).

**Peso:** no aparelho aparece um painel com **−** e **+**. Nas barras (supino, agachamento, rosca com barra)
entram anilhas de 20, 10, 5 e 2,5 kg; nos halteres o peso é o do par que ele pegou no rack; na Scott o pino muda de placa na pilha do
lado. A força de cada exercício vem do nível dos músculos que ele treina e não aparece na tela: dá para pôr mais, e aí a repetição falha. Quanto mais perto
da força, mais lenta e tremida fica a repetição (com metade da força é quase normal). Os números ficam em
`src/shared/Pesos.luau`; o servidor confere tudo (`src/server/Barra.luau`).
(`src/server/Barra.luau`, `src/client/barra.client.luau`; tempos em `src/shared/TemposBarra.luau`).

O mapa é o **Templo do Olimpo**, um complexo grego no alto de um monte (`src/server/Templo.luau`; a planta com as
medidas está no começo do arquivo). O norte é -Z e todos os aparelhos olham para lá:

- **Esplanada** (sul, mais baixa): onde se nasce, de frente para a escadaria; atrás, a **via sacra** até o Coliseu
- **Vestíbulo**: recepção de um lado, o pergaminho do ranking do outro
- **Salão**: a nave com o tapete até o **supino de ouro** na abside; ala oeste com os pesos livres (agachamentos,
  desenvolvimento, supinos, roscas, Scott, halteres e bancos) e ala leste com as máquinas de pilha e as remadas
- **Pátio dos Deuses** (oeste, a céu aberto): oliveira, Pensador, levantamento terra, arremesso e abdominal
- **Tutorial guiado** (`src/shared/Tutorial.luau`): obrigatório na primeira vez, com setas no chão; dá para refazer na recepção
- **Loja do menu**: ofertas, impulsos, bênçãos, classes, visuais, permanentes e dinheiro (`docs/MONETIZACAO.md`). **Presentes**: um por dia. Códigos e Discord: `docs/DISCORD.md`. Lançamento: `docs/LANCAMENTO.md` e `docs/DIVULGACAO.md`. Texto novo na tela precisa de uma linha em `src/shared/Textos.luau` (inglês)
- **Câmara das Relíquias** (leste, a cúpula dourada): a loja do Marquinho
- **Mirante** (norte): as 14 esteiras

O mapa antigo está guardado na tag `mapa-antigo` do git.

**Máquinas de pilha** são montadas como as de verdade: a torre (colunas, cabeçote, guias e a pilha) é igual em
todas; o cabo sai da placa de cima, passa pelas polias do cabeçote e vai até a peça que anda (o cabo da pilha
encurta quando ela sobe). Puxada e tríceps são de cabo (braço em cima com a polia da ponta; o tríceps usa corda,
uma ponta em cada mão). Desenvolvimento, abdominal, flexora e panturrilha são de alavanca: giram num eixo com
mancais presos na estrutura (flexora: no joelho; abdominal: na cintura) e o cabo puxa um came. Elas funcionam como o Scott: o primeiro E senta (ou deita de bruços, ou fica em pé no lugar),
as mãos pegam o pegador e cada clique é uma repetição, com as placas subindo até o pino. O pegador, o rolo ou as
ombreiras e o cabo seguem o corpo de quem treina (servem para qualquer tamanho). Puxada: a barra desce até a
frente do peito. Desenvolvimento: empurra os pegadores dos ombros para cima. Tríceps: cotovelos parados,
estica os braços para baixo. Mesa flexora: de bruços, dobra os joelhos com o rolo atrás do tornozelo.
Abdominal: enrola o tronco para a frente. Panturrilha: sobe na ponta dos pés com as ombreiras nos ombros.
Ao pegar, a mão anda em linha reta até o pegador (os braços nunca cruzam); os assentos ficam na altura do Scott
e o quadril encosta pela grossura da coxa.

**Esteira**: E sobe na lona; são oito níveis (`Pesos.CORRIDA`): ele caminha (até 7 km/h) ou corre (`src/client/Corrida.luau`), com o ritmo, os braços e a passada da técnica
de corrida, e o pé mais baixo sempre pisando na lona. O treino conta sozinho enquanto corre (mais rápido = mais
vezes por segundo, `Barra.luau`); o painel de − e + muda a velocidade (km/h). Espaço sai. As faixas da lona
andam para trás em cada tela.
Código: `construirMaquina` (`src/server/Academia.luau`), `posarMaquina` (`src/client/barra.client.luau`),
tempos em `src/shared/TemposBarra.luau` e pesos em `src/shared/Pesos.luau`.

Aparelho repetido precisa de um nome de modelo único (`Supino2`, `Puxada2`...): a animação acha as peças pelo
nome do modelo. Para ficar leve, enfeite não colide nem recebe clique e peça pequena não faz sombra
(`Pecas.enfeite`); as tochas e luminárias não fazem sombra (só o sol e o holofote do supino de ouro).
Dica: em **Lighting > Technology** escolha **Future**.
Prévia sem abrir o Studio: `sh tools/academia/ver.sh /tmp/academia` (precisa do `luau` e do Blender; está
desatualizada: ainda não conhece `Pecas` e `Ambiente`). Cada aparelho treina músculos diferentes
(a lista está em `src/shared/Musculos.luau`).

Para o progresso ser salvo no Studio: publique o jogo (**File > Publish to Roblox**) e ligue
**Game Settings > Security > Enable Studio Access to API Services**.

## Testar o crescimento
- No Studio, aperte Play: aparece um painel no canto direito. Clique em 0%, 50% ou 100% de cada grupo
  e gire a câmera para ver de frente, de lado e de costas. "Todos" mexe em todos os grupos de uma vez.
  "Real" volta ao seu progresso de verdade.
- Velocidade de crescimento de cada cabeça de músculo: `Musculos.PROGRESSAO` e `PONTOS_PARA_CRESCER` em `src/shared/Musculos.luau`.
