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
- `src/server/Corpo.luau` → coloca os músculos 3D no personagem e faz eles crescerem
- `src/server/MusculosForma.luau` → posição de cada cabeça de músculo (gerado, não editar)
- `src/server/Dados.luau` → salva o progresso de cada jogador
- `src/server/main.server.luau` → liga tudo e cuida do treino
- `src/shared/Musculos.luau` → regras: lista de músculos, o que cada aparelho treina, velocidade de crescimento
- `src/client/main.client.luau` → tela com os níveis
- `assets/musculos.glb` → modelos 3D dos músculos (67 peças) com textura de veias
- `tools/gerar_musculos.py` → script que gera os modelos e o `MusculosForma.luau`

### Importar os músculos 3D (só uma vez)

1. No Studio, aba **Home**, clique em **Import 3D**.
2. Escolha o arquivo `~/roblox-game/assets/musculos.glb` e clique em **Import**.
3. Vai aparecer um modelo no **Workspace**. Renomeie para `Musculos` e arraste para dentro de **ServerStorage**.
4. Salve o jogo (**Ctrl+S**).

Sem esse passo o jogo funciona, mas os músculos aparecem como elipses simples.

Para treinar: chegue perto de um aparelho e segure **E**. Cada aparelho treina músculos diferentes
(a lista está em `src/shared/Musculos.luau`).

Para o progresso ser salvo no Studio: publique o jogo (**File > Publish to Roblox**) e ligue
**Game Settings > Security > Enable Studio Access to API Services**.
