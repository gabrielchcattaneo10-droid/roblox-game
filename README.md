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

- `src/server/Academia.luau` → constrói a academia e os 9 aparelhos (aparece quando você aperta **Play**)
- `src/server/Corpo.luau` → corpo do personagem: tira as roupas, usa a cor de pele e a cabeça do avatar e faz os músculos crescerem
- `src/server/Dados.luau` → salva o progresso de cada jogador
- `src/server/main.server.luau` → liga tudo e cuida do treino
- `src/shared/Musculos.luau` → regras: lista de músculos, o que cada aparelho treina, velocidade de crescimento
- `src/client/main.client.luau` → tela com os níveis
- `src/client/pele.client.luau` → faz a pele crescer onde tem músculo (EditableMesh)
- `src/shared/MusculosPele.luau` → dados da pele que cresce (gerado, não editar)
- `assets/corpo.glb` → corpo R15 com ossos, o mapa de fibras e a textura de cor do short (é o StarterCharacter)
- `assets/corpo_cor.png` → a textura de cor (pele branca = cor do jogador; o short vermelho com cós e frisos dourados)
- `assets/corpo_niveis.npz` → a mesma malha no 0%, 50% e 100% (guardada para não precisar do Blender)
- `tools/tronco/` → o corpo esculpido por código (veja "Mudar o corpo" abaixo); as mãos em `tools/tronco/mao.py`

### Como os músculos funcionam

O personagem nasce com corpo de pessoa comum (0%). Cada região (peito, ombros, braços, costas,
abdômen, glúteo, coxas, panturrilhas) cresce com o próprio treino: passa pelo corpo de 50% e chega
no de 100% esculpidos em `tools/tronco/tronco.py`, e depois do 100% continua crescendo com a mesma
forma. Só treinar perna deixa o personagem mais alto (`Corpo.ALTURA_PERNAS`). As fibras são um mapa
de relevo (SurfaceAppearance) que aparece quando a parte já cresceu um pouco.
Como é a própria pele (com os ossos dela), nada se separa quando ele anda.

As mãos têm cinco dedos e fecham de verdade em volta da barra: a pele de cada mão guarda o caminho da
mão aberta até a fechada (`tools/tronco/mao.py`), e a animação dos aparelhos fecha os dedos com os
atributos `PegadaRight`/`PegadaLeft` (0 a 1) do personagem. O short é pintado na textura de cor
(`SHORT` em `tools/tronco/gerar_jogo.py`: altura do cós, da barra, a fenda do lado e as cores).

Isso usa EditableMesh: no Studio ligue **Game Settings > Security > Allow Mesh / Image APIs**
(o jogo precisa estar publicado). O Output mostra `[Pele] pele pronta em 14 partes`.

### Colocar o corpo e os músculos no jogo (só uma vez, ou quando eles mudarem)

1. Apague o **StarterPlayer > StarterCharacter** antigo (e o **ServerStorage > Musculos**, se existir).
2. Corpo: aba **Home** > **Import 3D** > escolha `~/Documentos/roblox-game/assets/corpo.glb`.
   Confira **Rig Type = R15** e **Studs**, clique em **Import**. Renomeie o modelo para `StarterCharacter`
   e arraste para dentro de **StarterPlayer**.
3. Salve (**Ctrl+S**) e aperte **Play**.

Para treinar: chegue perto de um aparelho e segure **E**. A região que está sendo treinada brilha verde
a cada repetição. No **supino** o primeiro **E** deita no banco: as duas mãos sobem e seguram a barra parada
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
lado. A força de cada exercício vem do nível dos músculos que ele treina e o peso vai até ela. Quanto mais perto
da força, mais lenta e tremida fica a repetição (com metade da força é quase normal). Os números ficam em
`src/shared/Pesos.luau`; o servidor confere tudo (`src/server/Barra.luau`).
(`src/server/Barra.luau`, `src/client/barra.client.luau`; tempos em `src/shared/TemposBarra.luau`).

A academia é um ginásio da Grécia antiga (`src/server/Academia.luau`; o tamanho da sala são `W` e `D` no começo do arquivo): mármore, colunas, pórtico, tochas
e luz de fim de tarde. Dica: em **Lighting > Technology** escolha **Future** para as sombras das tochas.
Prévia sem abrir o Studio: `sh tools/academia/ver.sh /tmp/academia` (precisa do `luau` e do Blender). Cada aparelho treina músculos diferentes
(a lista está em `src/shared/Musculos.luau`).

Para o progresso ser salvo no Studio: publique o jogo (**File > Publish to Roblox**) e ligue
**Game Settings > Security > Enable Studio Access to API Services**.

## Testar o crescimento
- No Studio, aperte Play: aparece um painel no canto direito. Clique em 0%, 50%, 100% ou 200% de cada região
  e gire a câmera para ver de frente, de lado e de costas. "Todos" mexe em todos os músculos de uma vez.
  "Real" volta ao seu progresso de verdade.
- Mudar o corpo (precisa do Blender: `python3 -m venv /opt/bpy-venv && /opt/bpy-venv/bin/pip install bpy`):
  1. `python3 -I tools/tronco/tronco.py /tmp/c0.npz 0` e `python3 -I tools/tronco/tronco.py /tmp/c50.npz 0.5`
  2. `/opt/bpy-venv/bin/python -I tools/tronco/blender_tronco.py /tmp/c0.npz /tmp/b0 14000 --sem-fotos` (malha em quadrados)
  3. `python3 -I tools/tronco/niveis.py /tmp/b0_retopo.npz assets/corpo_niveis.npz 0` (mesma malha no 50% e no 100%)
  4. `/opt/bpy-venv/bin/python -I tools/tronco/blender_assar.py assets/corpo_niveis.npz /tmp/c50.npz assets/corpo_fibras.png`
  5. `python3 -I tools/tronco/gerar_jogo.py assets/corpo_niveis.npz assets/corpo_fibras.png assets/corpo.glb`
  6. Fotos de conferência: `/opt/bpy-venv/bin/python -I tools/tronco/blender_jogo.py assets/corpo.glb /tmp/jogo [--pose]`
  Depois importe o `corpo.glb` de novo. Regiões e partes do R15: `tools/tronco/gerar_jogo.py`.
- Não há limite: depois do 100% o músculo continua crescendo devagar (`Musculos.CRESCIMENTO_SEM_FIM`).
- Velocidade, máximo e curva de cada músculo: `Musculos.PROGRESSAO` em `src/shared/Musculos.luau` (não precisa reimportar).
- Imagens 0% / 50% / 100% / 200% / modelo, de frente, de lado e de costas: `python3 tools/ver_molde.py /tmp/ver.png`.
