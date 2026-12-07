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
- `src/server/Pecas.luau` → os músculos sólidos: coloca cada peça dentro do corpo e faz ela crescer
- `src/server/MusculosPecas.luau` → onde fica cada peça (gerado, não editar)
- `src/server/Dados.luau` → salva o progresso de cada jogador
- `src/server/main.server.luau` → liga tudo e cuida do treino
- `src/shared/Musculos.luau` → regras: lista de músculos, o que cada aparelho treina, velocidade de crescimento
- `src/client/main.client.luau` → tela com os níveis
- `assets/corpo.glb` → corpo 3D liso (pele + short vermelho)
- `assets/musculos.glb` → as peças de músculo com formato real
- `tools/gerar_corpo.py` e `tools/gerar_pecas.py` → scripts que geram os dois arquivos

### Como os músculos funcionam

Cada cabeça de músculo (por enquanto: peitoral de cima e de baixo, bíceps longo e curto, 3 cabeças do ombro)
é uma peça sólida com o formato real do músculo. Ela começa bem pequena, escondida dentro do corpo, e
cresce por igual conforme você treina. Quando fica grande, sai para fora do corpo. A cor é a da sua pele.

### Colocar o corpo e os músculos no jogo (só uma vez, ou quando eles mudarem)

1. Apague o **StarterPlayer > StarterCharacter** antigo e o **ServerStorage > Musculos** antigo (se existirem).
2. Corpo: aba **Home** > **Import 3D** > escolha `~/Documentos/roblox-game/assets/corpo.glb`.
   Confira **Rig Type = R15** e **Studs**, clique em **Import**. Renomeie o modelo para `StarterCharacter`
   e arraste para dentro de **StarterPlayer**.
3. Músculos: **Import 3D** de novo > escolha `assets/musculos.glb` (Rig Type: **No Rig**, Studs).
   Renomeie o modelo para `Musculos` e arraste para dentro de **ServerStorage**. Não mexa nas peças dentro dele.
4. Salve (**Ctrl+S**) e aperte **Play**. No Output deve aparecer `[Músculos] peças encontradas: 33 de 33`.

Para treinar: chegue perto de um aparelho e segure **E**. Cada aparelho treina músculos diferentes
(a lista está em `src/shared/Musculos.luau`).

Para o progresso ser salvo no Studio: publique o jogo (**File > Publish to Roblox**) e ligue
**Game Settings > Security > Enable Studio Access to API Services**.

## Testar o crescimento (protótipo: peitoral, bíceps, deltoide)
- No Studio, aperte Play: aparece um painel no canto direito. Clique em 0%, 50% ou 100% de cada região
  e gire a câmera para ver de frente, de lado e de costas. "Todos" mexe em todos os músculos de uma vez.
  "Real" volta ao seu progresso de verdade.
- Formato e tamanho de cada peça: `FORMAS` em `tools/gerar_pecas.py` (contorno, pico, meia_u, meia_v,
  prof = quanto fica para dentro, topo = altura). Depois de mudar, rode
  `python3 tools/gerar_pecas.py assets/musculos.glb src/server/MusculosPecas.luau` e importe o `musculos.glb` de novo.
- Tamanho inicial (escondido) e limite: `Pecas.ESCALA_MIN` e `Pecas.ESCALA_LIMITE` em `src/server/Pecas.luau`.
- Velocidade, máximo e curva de cada músculo: `Musculos.PROGRESSAO` em `src/shared/Musculos.luau` (não precisa reimportar).
- Testes automáticos: `python3 tools/testar_pecas.py --imagens /tmp/testes`.
- Molde de referência (o 100% que o Gabriel enviou): `assets/molde_100.glb`. Comparação lado a lado:
  `python3 tools/comparar_molde.py /tmp/comparar.png`.
