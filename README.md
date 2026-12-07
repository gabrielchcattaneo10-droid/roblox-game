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
- `assets/molde_100.glb` → o modelo do Gabriel (a referência do 100%)
- `assets/corpo.glb` → corpo magro com ossos R15 (é o StarterCharacter)
- `assets/corpo_magro.npz` → o corpo magro feito no Blender (guardado para não precisar do Blender sempre)
- `tools/gerar_molde.py` → gera o `corpo.glb` e o `MusculosPele.luau`
- `tools/blender_magro.py` → monta no Blender o corpo magro de pessoa normal e encaixa o modelo nele

### Como os músculos funcionam

O personagem nasce magro, com corpo de pessoa normal. A própria pele cresce onde há músculo (peito,
ombros, braços, costas, abdômen, glúteo, coxas, panturrilhas), até o 100% parecido com o modelo
(peito e ombro crescem mais para os lados, tanquinho e sulcos mais marcados), e depois continua
crescendo devagar. Como é a pele (com os ossos dela), nada se separa quando ele anda.

Isso usa EditableMesh: no Studio ligue **Game Settings > Security > Allow Mesh / Image APIs**
(o jogo precisa estar publicado). O Output mostra `[Pele] pele pronta em 14 partes`.

### Colocar o corpo e os músculos no jogo (só uma vez, ou quando eles mudarem)

1. Apague o **StarterPlayer > StarterCharacter** antigo (e o **ServerStorage > Musculos**, se existir).
2. Corpo: aba **Home** > **Import 3D** > escolha `~/Documentos/roblox-game/assets/corpo.glb`.
   Confira **Rig Type = R15** e **Studs**, clique em **Import**. Renomeie o modelo para `StarterCharacter`
   e arraste para dentro de **StarterPlayer**.
3. Salve (**Ctrl+S**) e aperte **Play**.

Para treinar: chegue perto de um aparelho e segure **E**. Cada aparelho treina músculos diferentes
(a lista está em `src/shared/Musculos.luau`).

Para o progresso ser salvo no Studio: publique o jogo (**File > Publish to Roblox**) e ligue
**Game Settings > Security > Enable Studio Access to API Services**.

## Testar o crescimento
- No Studio, aperte Play: aparece um painel no canto direito. Clique em 0%, 50%, 100% ou 200% de cada região
  e gire a câmera para ver de frente, de lado e de costas. "Todos" mexe em todos os músculos de uma vez.
  "Real" volta ao seu progresso de verdade.
- Formato: corpo magro em `tools/blender_magro.py` (formas ao longo do esqueleto); regiões dos músculos,
  `MENOS_FRENTE`, `DEFINICAO`, `TANQUINHO` e `DEPOIS_DO_100` em `tools/gerar_molde.py`. Depois de mudar, rode
  `python3 tools/gerar_molde.py assets/corpo.glb` e importe o `corpo.glb` de novo. Se mudar o corpo magro,
  apague `assets/corpo_magro.npz` antes (precisa do Blender: `python3 -m venv /opt/bpy-venv &&
  /opt/bpy-venv/bin/pip install bpy`).
- Não há limite: depois do 100% o músculo continua crescendo devagar (`Musculos.CRESCIMENTO_SEM_FIM`).
- Velocidade, máximo e curva de cada músculo: `Musculos.PROGRESSAO` em `src/shared/Musculos.luau` (não precisa reimportar).
- Imagens 0% / 50% / 100% / 200% / modelo, de frente, de lado e de costas: `python3 tools/ver_molde.py /tmp/ver.png`.
