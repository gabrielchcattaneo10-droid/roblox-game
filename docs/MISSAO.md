# Andamento da missão

Atualizado em 23/12/2026.

| Etapa | Situação |
|---|---|
| Escudo de Ares e Coluna de Hércules | Prontos |
| Powerlifting, Fisiculturismo, Strongman | Prontos, no Complexo Olímpico; testados do começo ao fim com um jogador |
| Escadaria do Olimpo | Pronta, em arena própria; testada do começo ao fim com um jogador |
| Correção espacial dos eventos | Feita |
| Guildas, Hall da Fama, Personalização, Bênçãos, Ambiente, Polimento | Só planejados: `docs/PLANO_ESPACIAL.md` |

## O que mudou na correção espacial

- As provas ficavam em cima das esteiras e dos canteiros da academia. Foram para um complexo próprio a leste.
- A Escadaria não tinha como ser acessada: os avisos citavam um menu que não existia. Agora há o Portal, na praça, e o menu Olimpo.
- As seis poses foram refeitas (`src/client/corpos.client.luau`), com transição de 0,95 s.

## Limitações conhecidas

- Nunca foi testado com dois ou mais jogadores reais: colocação entre atletas, prêmio de pódio e raias ocupadas ao mesmo tempo.
- Nunca foi testado em celular nem com armadura, elmo ou manto durante as provas.
- A arena da Escadaria fica no mesmo servidor, longe do mapa. Um lugar separado (TeleportService) juntaria gente de vários servidores, mas exige publicar outro lugar.
- A escada não tem topo na prática: a tabela tem 3.600 m e o máximo aceito pelo servidor em 120 s é menos da metade disso.
- 19.806 peças e 97 luzes no mapa, acima da meta.

## Como testar sem mexer no perfil

No servidor, logo ao iniciar o Play: `workspace:SetAttribute("SemSalvar", true)`. A Escadaria larga em 6 s com
`OlimpoAcao:InvokeServer("escadaria", "testar")` (só no Studio).
