# Eventos: provas individuais e competições oficiais

| | Prova individual | Competição oficial |
|---|---|---|
| Contra quem | Três rivais controlados pelo jogo | Só jogadores |
| Quando | Sempre, até com o servidor vazio | Uma edição por hora de cada modalidade |
| Onde se entra | Menu Olimpo ou Portal do Olimpo | Menu Olimpo, nos 3 minutos antes da hora marcada |
| Prêmio | Pelo nível (Mortal, Herói, Semideus), com bônus na primeira vitória | Pódio e participação |
| Código | `Competicoes.individual` | `src/server/Oficial.luau` |

As regras de cada prova são as mesmas nas duas: um arquivo por prova, um motor só (`src/server/Competicoes.luau`).

## Arquivos

| Arquivo | O que faz |
|---|---|
| `src/shared/Eventos.luau` | Horários, vagas, prêmios, níveis e rivais: é aqui que se ajusta tudo |
| `src/shared/Competicoes.luau`, `Escadaria.luau` | Regras e notas |
| `src/server/Competicoes.luau` | Sessões: entrar, sair, placar, prêmio, recorde |
| `src/server/Salas.luau` | Cópias da arena no céu quando a de verdade está ocupada |
| `src/server/Rivais.luau` | Corpo e força dos rivais |
| `src/server/Oficial.luau` | Calendário, inscrição, baterias, viagem, histórico |
| `src/server/Kit.luau`, `ComplexoObra.luau`, `EscadariaObra.luau` | Peças de arquitetura e arenas |
| `src/client/OlimpoTela.luau` | Painel central |

## Horários (minutos depois da hora cheia, UTC)

Fisiculturismo 5, Powerlifting 25, Strongman 35, Escadaria 55. Nenhum bate com a Espada na Areia.

## Vida de uma edição oficial

`Scheduled`, `RegistrationOpen`, `RegistrationClosed`, `Preparing`, `InProgress`, `Results`, `Finished`
(atributo `Oficial_<id>` do Workspace).

- A inscrição fica no MemoryStore e soma todos os servidores. Quem se inscreve continua treinando.
- Menos inscritos que o mínimo: a edição é adiada e todos são avisados do próximo horário.
- Mais inscritos que as vagas: várias baterias; o pódio soma todas pela marca.
- Todos da bateria no mesmo servidor competem ali. Senão, viajam para um servidor reservado.
- Sem MemoryStore, a edição vale só para aquele servidor e o painel diz isso.

## Testar no Studio

1. No servidor, logo ao iniciar o Play: `workspace:SetAttribute("SemSalvar", true)`.
2. Prova individual: botão COMPETIR.
3. Oficial sozinho: `workspace:SetAttribute("OficialMinimo", 1)` e o botão "TESTE: já" do painel (só aparece no Studio; fecha em 20 s).
4. Cópia da arena: `workspace:SetAttribute("SalaCheia", true)` faz de conta que a de verdade está ocupada.

## Ritmo dos rivais na marcha

A Escadaria e a canga têm um ritmo ideal (0,55 a 0,60 s por passo); mais rápido ou mais devagar rende menos. Na Escadaria os
rivais fazem cerca de 180 m (Mortal), 203 m (Herói) e 221 m (Semideus); o melhor possível é perto de 228 m.

Viagem entre servidores não funciona no Studio: só com o jogo publicado.
