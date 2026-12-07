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
- `src/server/MusculosOssos.luau` → direção e tamanho máximo de cada osso de músculo (gerado, não editar)
- `src/server/Dados.luau` → salva o progresso de cada jogador
- `src/server/main.server.luau` → liga tudo e cuida do treino
- `src/shared/Musculos.luau` → regras: lista de músculos, o que cada aparelho treina, velocidade de crescimento
- `src/client/main.client.luau` → tela com os níveis
- `assets/corpo.glb` → corpo 3D único (pele + short de academia no quadril) com ossos em cada cabeça de músculo
- `tools/gerar_corpo.py` → script que gera o `corpo.glb` e o `MusculosOssos.luau`

### Como os músculos funcionam

O corpo é uma pele só. Cada cabeça de músculo (ex.: peitoral de cima e de baixo, 3 cabeças do ombro,
2 do bíceps, 3 do tríceps, 4 da coxa) tem um osso escondido. Quando você treina, o osso daquele músculo
anda um pouco para fora e empurra a pele junto, de forma suave. Por isso não há emendas e a cor é a mesma.

### Colocar o corpo no jogo (só uma vez)

1. Se existir **ServerStorage > Musculos** (da versão antiga), apague.
2. No Studio, aba **Home**, clique em **Import 3D** e escolha `~/roblox-game/assets/corpo.glb`.
3. Na janela de importação, confira: **Rig Type = R15** e unidade/dimensão em **Studs**. Clique em **Import**.
4. Vai aparecer um modelo no **Workspace**. Renomeie para `StarterCharacter` e arraste para dentro de **StarterPlayer**.
5. Salve (**Ctrl+S**) e aperte **Play**.

Para treinar: chegue perto de um aparelho e segure **E**. Cada aparelho treina músculos diferentes
(a lista está em `src/shared/Musculos.luau`).

Para o progresso ser salvo no Studio: publique o jogo (**File > Publish to Roblox**) e ligue
**Game Settings > Security > Enable Studio Access to API Services**.

## Testar o crescimento (protótipo: peitoral, bíceps, deltoide)
- No Studio, aperte Play: aparece um painel no canto direito. Clique em 0%, 50% ou 100% de cada região
  e gire a câmera para ver de frente, de lado e de costas. "Real" volta ao seu progresso de verdade.
- Direção e formato de cada músculo: `tools/gerar_corpo.py` (lista `m(...)`: frente, medial, lateral, cima, baixo,
  inclinacao, inicial, suavidade). Depois de mudar, rode `python3 tools/gerar_corpo.py assets/corpo.glb src/server/MusculosOssos.luau`
  e importe o `corpo.glb` de novo.
- Velocidade, máximo e curva de cada músculo: `Musculos.PROGRESSAO` em `src/shared/Musculos.luau` (não precisa reimportar).
- Testes automáticos: `python3 tools/testar_musculos.py --imagens /tmp/testes`.
