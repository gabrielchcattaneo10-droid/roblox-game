# Complexo dos Heróis e mapa

## Complexo dos Heróis

Fica no lado sul do Pátio dos Deuses (a oeste da academia). Três estações, uma por família. Cada família tem quatro
versões, mas só a escolhida aparece na estação.

| Força para abrir (kg) | Escudo de Ares | Coluna de Hércules | Pedra de Atlas |
|---|---|---|---|
| I (sempre aberta) | Escudo do Recruta | Coluna do Santuário | Pedra do Viajante |
| II: 100 / 200 / 200 | Escudo Espartano | Coluna Dórica | Rocha Cingida |
| III: 500 / 1.000 / 1.000 | Baluarte Negro | Coluna de Pórfiro | Coração do Etna |
| IV: 2.500 / 5.000 / 5.000 | Égide de Ares | Pilar do Olimpo | Esfera Celeste |

- A força é a do jogador naquele exercício. O peso de cada versão vai do mínimo dela até o mínimo da seguinte.
- Um jogador por estação. Enquanto alguém treina, o E some para os outros e o servidor recusa trocas.
- A estação guarda a última versão usada até alguém escolher outra.
- As provas de Strongman usam o desenho clássico, sem versões.

| Arquivo | O que faz |
|---|---|
| `src/shared/Estagios.luau` | nomes, faixas de peso e posição das estações |
| `src/server/Familias.luau` | abre a escolha e confere o pedido |
| `src/server/Herois.luau` | a arquitetura |
| `src/server/Academia.luau` | a aparência de cada versão (`VISUAL_*`) |
| `src/client/EstagiosTela.luau` | a tela de escolha |

## Mapa

O chão do minimapa e do Mapa do Olimpo é uma carta desenhada em cima da planta real do mundo, a 2 pixels por stud.

- `src/shared/Mapa.luau`: as folhas da carta, os pontos de interesse e o nome de cada região, em studs do mundo.
- `src/client/Minimapa.luau`: o disco, a janela grande e os marcadores.
- `tools/mapa/varrer.luau`: varre o mundo de cima, sem os telhados (roda no servidor de um teste do Studio).
- `tools/mapa/carta.py`: transforma a varredura (`assets/mapa/mundo.npz`) na carta, em seis folhas de 1024 px.
- `tools/mapa/moldura_blender.py` e `marcadores.py`: a moldura, a placa e os medalhões.

Construiu ou mudou um prédio? Varrer de novo, rodar `carta.py`, enviar as folhas e trocar os ids em `Mapa.CARTA`. Lugar novo
entra também em `Mapa.PONTOS`. O minimapa some durante as provas e fora do mapa (Escadaria).
