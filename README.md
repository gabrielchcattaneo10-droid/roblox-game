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
- `assets/molde_100.glb` → o modelo do Gabriel: é assim que o personagem fica com 100% dos músculos
- `assets/corpo.glb` → corpo magro (o modelo encolhido onde tem músculo) com ossos R15
- `assets/musculos.glb` → as peças de músculo: o topo de cada uma é a pele do modelo
- `tools/gerar_molde.py` → script que gera os dois arquivos a partir do modelo

### Como os músculos funcionam

**Jeito atual ("pele", `Corpo.MODO_MUSCULOS`):** a própria pele do personagem cresce onde há músculo,
do corpo magro até ficar igual ao modelo, e continua crescendo depois. Como é a pele (com os ossos dela),
nada se separa quando ele anda. Isso usa EditableMesh: no Studio ligue
**Game Settings > Security > Allow Mesh / Image APIs** (o jogo precisa estar publicado). O Output mostra
`[Pele] pele pronta em 8 partes`. Os dados ficam em `src/shared/MusculosPele.luau` (gerado) e o código em
`src/client/pele.client.luau`.

**Jeito antigo ("pecas", reserva):** O personagem nasce magro. Cada músculo (peitoral, 3 do ombro, bíceps, tríceps, antebraço, trapézio,
dorsal, abdômen, oblíquos) é uma peça sólida recortada do modelo. Ela começa bem pequena, escondida
dentro do corpo, e cresce por igual conforme você treina. Com 100% fica exatamente igual ao modelo.
A cor é a da sua pele.

### Colocar o corpo e os músculos no jogo (só uma vez, ou quando eles mudarem)

1. Apague o **StarterPlayer > StarterCharacter** antigo e o **ServerStorage > Musculos** antigo (se existirem).
2. Corpo: aba **Home** > **Import 3D** > escolha `~/Documentos/roblox-game/assets/corpo.glb`.
   Confira **Rig Type = R15** e **Studs**, clique em **Import**. Renomeie o modelo para `StarterCharacter`
   e arraste para dentro de **StarterPlayer**.
3. Músculos: **Import 3D** de novo > escolha `assets/musculos.glb` (Rig Type: **No Rig**, Studs).
   Renomeie o modelo para `Musculos` e arraste para dentro de **ServerStorage**. Não mexa nas peças dentro dele.
4. Salve (**Ctrl+S**) e aperte **Play**. No Output deve aparecer `[Músculos] peças encontradas: 26 de 26`.

Para treinar: chegue perto de um aparelho e segure **E**. Cada aparelho treina músculos diferentes
(a lista está em `src/shared/Musculos.luau`).

Para o progresso ser salvo no Studio: publique o jogo (**File > Publish to Roblox**) e ligue
**Game Settings > Security > Enable Studio Access to API Services**.

## Testar o crescimento
- No Studio, aperte Play: aparece um painel no canto direito. Clique em 0%, 50% ou 100% de cada região
  e gire a câmera para ver de frente, de lado e de costas. "Todos" mexe em todos os músculos de uma vez.
  "Real" volta ao seu progresso de verdade.
- Região e quanto cada músculo encolhe no corpo magro: `MUSCULOS` em `tools/gerar_molde.py` (alvo, normal,
  meia_u, meia_v, murchar). Depois de mudar, rode
  `python3 tools/gerar_molde.py assets/corpo.glb assets/musculos.glb src/server/MusculosPecas.luau`
  e importe o `corpo.glb` e o `musculos.glb` de novo.
- Tamanho inicial (escondido): `Pecas.ESCALA_MIN` em `src/server/Pecas.luau`. Não há limite: depois do modelo
  o músculo continua crescendo devagar (`Musculos.CRESCIMENTO_SEM_FIM`).
- Velocidade, máximo e curva de cada músculo: `Musculos.PROGRESSAO` em `src/shared/Musculos.luau` (não precisa reimportar).
- Imagens 0% / 50% / 100% / modelo, de frente, de lado e de costas: `python3 tools/ver_molde.py /tmp/ver.png`.
