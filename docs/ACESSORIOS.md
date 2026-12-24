# Acessórios e evolução visual

Dez acessórios, um por lugar do corpo, cada um com cinco níveis: 1 Básico, 2 Reforçado, 3 Aprimorado, 4 Lendário, 5 Divino.

| Item | id | Lugar | Nível 1 custa |
|---|---|---|---|
| Sandálias de Hermes | SandaliasHermes | Pes | 20.000 |
| Braceletes de Hefesto | BraceletesHefesto | Antebracos | 35.000 |
| Colar de Hércules | ColarHercules | Pescoco | 60.000 |
| Cinturão de Hipólita | CinturaoHipolita | Cintura | 90.000 |
| Grevas de Aquiles | GrevasAquiles | Pes | 120.000 |
| Coroa de Apolo | CoroaApolo | Cabeca | 150.000 |
| Elmo espartano | Elmo | Cabeca | 200.000 |
| Ombreiras de Atlas | OmbreirasAtlas | Ombros | 250.000 |
| Manto do Leão de Nemeia | MantoLeao | Costas | 400.000 |
| Manto de Zeus | MantoZeus | Costas | 500.000 |

Cada nível custa o preço do nível 1 vezes 1, 4, 12, 35 e 100 (regra que já existia). Todos dão estamina e
recuperação. A força ganha por repetição (em %) sobe assim, do nível 1 ao 5 (`forca` ou `forcas` em `src/shared/Loja.luau`):

| Item | 1 | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| Sandálias de Hermes | 3 | 6 | 9 | 12 | 15 |
| Colar de Hércules | 5 | 10 | 15 | 20 | 25 |
| Elmo espartano | 7 | 14 | 21 | 28 | 35 |
| Manto do Leão de Nemeia | 8 | 16 | 24 | 32 | 40 |
| Cinturão de Hipólita | 3 | 7 | 14 | 26 | 45 |
| Grevas de Aquiles | 4 | 9 | 18 | 32 | 55 |
| Ombreiras de Atlas | 6 | 13 | 26 | 48 | 80 |
| Manto de Zeus | 8 | 18 | 38 | 70 | 120 |

Braceletes de Hefesto e Coroa de Apolo não dão força. As porcentagens equipadas se somam. A evolução só aparece na loja do
Marquinho, não no inventário.

## Como o visual muda

- Os seis novos têm uma malha inteira por nível (`Coroa_1` a `Coroa_5`). Forma, relevo e material mudam; o símbolo do
  item é o mesmo do começo ao fim (sol, chama, globo, machado duplo, palmeta, raio).
- Os quatro antigos guardam a malha deles, que muda de tom, e ganham uma peça por cima do nível 2 em diante
  (`ElmoNivel_2`, `MedalhaNivel_`, `CanelaNivel_`, `LeaoNivel_`).
- No nível 5 as pedras acesas são uma malha separada (`_Luz`, em Neon), com três faíscas por segundo.

## Onde fica cada coisa

- `src/shared/Loja.luau`: catálogo, preços, bônus e o texto do que cada nível mostra (`visuais`).
- `src/server/Economia.luau`: compra, evolução, equipar. O servidor confere distância do balcão, dinheiro e nível.
- `src/server/Acessorios.luau`: monta no corpo. Mede o membro com raios, no jogador e num manequim de tamanho base, e estica
  a peça. Também faz a `VitrineAcessorios` das prévias.
- `src/client/Evolucao.luau`: a tela. `src/client/capa.client.luau`: o balanço das capas.
- `src/server/Dados.luau`: nada mudou. Itens, níveis, equipados e escondidos já eram salvos assim.

## Mudar ou criar uma peça

1. Desenhar em `tools/equipamentos/evolucao.py` (as cascas e materiais ficam em `casca.py`).
2. `python -I tools/equipamentos/evolucao.py assets/acessorios_evolucao.glb src/shared/EvolucaoMalhas.luau`
3. Conferir com `tools/equipamentos/evolucao_previa.py` no Blender e com `conferir_faces.py` (o Blender mostra faces do
   avesso; o Roblox não).
4. Enviar o .glb (modelo `136673758956611`), inserir em `ServerStorage.ModelosEquipamentos`, apagar o PackageLink e **salvar
   o lugar no Studio**. O Rojo não leva as malhas.
5. Item novo: também a linha na `Loja` e a função em `MONTAR` (`Acessorios.luau`).

Depois de inserir muitas malhas de uma vez, o Studio esbarra num limite de envio de texturas por minuto
("Failed to upload TexturePack") e as peças ficam cinza. Trocar e repor o `RoughnessMap` de cada `SurfaceAppearance`, aos poucos,
resolve.
