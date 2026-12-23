# Planejamento espacial e técnico das próximas áreas

Medido no mapa montado em 23/12/2026. Norte = -Z. Nada daqui foi construído ainda.

## O mapa hoje

| Área | Onde (x / z) | Piso | Planta no código |
|---|---|---|---|
| Academia (templo) | x -110..110, z até 176 | 0 | `src/server/Templo.luau` |
| Via sacra | x -13..13, z 176..500 | -15 | `Templo.luau` |
| Coliseu (Espada na Areia) | fim da via sacra | -15 | `Coliseu.luau` |
| Complexo Olímpico | x 190..446, z 226..512 | -15 | `src/shared/Complexo.luau` |
| Alameda do complexo | x 13..190, z 389..401 | -15 | `Complexo.ALAMEDA` |
| Cópias das arenas (quando a de verdade está ocupada) | 700 acima do complexo; Escadaria a cada 900 em x | - | `src/server/Salas.luau` |
| Arena da Escadaria | 6000, 300, 0 (nas nuvens) | 300 | `src/shared/Escadaria.luau` |

## Regra para toda área nova

1. A planta vai para um módulo em `src/shared` com a região e um `assert` de que ela não encosta nas outras (modelo: `Complexo.luau`).
2. O bosque, os canteiros e o relevo desviam dela (`Complexo.dentro` é o exemplo).
3. Tem entrada visível de um caminho que já existe, letreiro na entrada e linha no menu.
4. Antes de aceitar: script de sobreposição, rota a pé da via sacra até ela e contagem de peças.

## Áreas reservadas

| Sistema | Lugar reservado | Situação do terreno | Acesso |
|---|---|---|---|
| Guildas | x -446..-190, z 278..512 (espelho do complexo) | 18 árvores e a parede de limite; relevo de -62 a 42, precisa de platô | Alameda oeste, saindo da via sacra em z 395 |
| Hall da Fama | x 125..230, z 45..165, ao lado do templo | Quase vazio (6 árvores), plano, altura do templo | Porta leste da academia e menu |
| Personalização | x 60..185, z 300..380 | Plano; tirar cerca de 10 enfeites | Ramal ao norte da alameda leste e menu Inventário |
| Bênçãos dos deuses | x -185..-60, z 300..380 | Plano; tirar cerca de 10 enfeites | Ramal da via sacra, em frente à Personalização |

Guildas e Bênçãos dividem a alameda oeste: planejar as duas juntas, mesmo que se construa uma por vez.

## Notas técnicas

**Guildas.** Sede comum com salas por guilda (o interior muda conforme a guilda de quem entra), em vez de um prédio para cada uma. Dados em DataStore próprio, chave = id da guilda, escrita só com `UpdateAsync`. Nome passa pelo filtro de texto. A categoria "Guilda" dos recordes já existe (`Recordes.somarGrupo`). Risco: dois servidores mudando a mesma guilda.

**Hall da Fama.** Os dados já existem em `src/server/Recordes.luau`: nove categorias, com ranking do mês em sete delas. Falta a sala: uma estela por categoria e estátuas só dos três primeiros. Ler as listas no máximo a cada 90 s (o cache já faz isso).

**Personalização.** Ateliê com espelho e pré-visualização na tela do jogador; o servidor confere a posse. Já existem os estilos da tanga e os equipamentos. Não muda tamanho nem força.

**Bênçãos.** Um altar por deus em meia-lua; uma bênção ativa por vez, conquistada em desafio. Não vale em competição: as provas leem só o perfil de força e a Escadaria não lê nada do jogador.

**Ambiente.** Primeiro reduzir: o mapa tem 21.768 peças e 104 luzes. Juntar enfeites repetidos em malhas e apagar luzes distantes antes de acrescentar qualquer coisa.

**Polimento.** Celular (botões das provas e janela Olimpo), sons das provas, câmera do pódio, teste com jogadores reais.

## Ordem sugerida

Alívio de peças, Hall da Fama (dados prontos), Bênçãos, Personalização, Guildas, polimento geral.
