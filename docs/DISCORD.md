# Discord e códigos

## Regras da Roblox (conferidas em 23/12/2026)
- **Endereço de Discord dentro do jogo é proibido**, em texto, botão, imagem ou descrição. O link só pode ficar em *Social Links*, na página do jogo, e só aparece para quem tem 16 anos ou mais com idade verificada. Quem coloca o link também precisa disso.
- O jogo pode dizer que existe um servidor da comunidade e que o link está na página. É o que a aba Códigos da Loja diz.
- O jogo não consegue saber quem entrou no Discord. O prêmio de entrada é um código que só aparece lá; se alguém espalhar, vale para todos.
- Não prender código a compra e não pedir curtida em troca. A página de ajuda da Roblox sobre códigos promocionais não pôde ser lida: conferir antes de abrir (help.roblox.com, "Promo Offers for Virtual Rewards").

## Códigos
Ficam em Creator Hub → jogo → **Configs**, na chave `codigos` (tipo JSON). **Nunca no projeto: o repositório do GitHub é público.** Mudou e publicou lá, vale em até 5 minutos em todos os servidores, sem atualizar o jogo.

```json
{
  "NOMEDOCODIGO": { "rerolls": 3 },
  "OUTROCODIGO": { "dinheiro": 10000, "minutosForca": 15, "ate": "2027-01-31" }
}
```
- Nome: MAIÚSCULAS, sem espaço, até 30 letras. O jogador pode digitar em minúsculas.
- Prêmios: `rerolls`, `dinheiro`, `invocacoes`, `minutosForca`, `minutosDinheiro`, `minutosVigor`.
- `ate` = último dia (ano-mês-dia, até a meia-noite de Brasília). Sem `ate`, não expira.
- Código vencido **fica na lista**: apagado, a tela diz "não existe" em vez de "expirou". Para encerrar antes, pôr uma data passada.
- Não reaproveitar nome: quem já usou não usa de novo.

## Servidor: canais sugeridos
| Categoria | Canais |
|---|---|
| Início | `#boas-vindas` (com o código de entrada), `#regras` |
| Novidades (só a equipe escreve) | `#anuncios`, `#atualizacoes`, `#codigos` |
| Ajuda | `#duvidas`, `#bugs`, `#sugestoes` |
| Comunidade | `#geral`, `#seu-fisico`, `#procurar-treino` |
| Equipe (escondida) | `#moderacao` |

- Cargos: Dono, Moderador, Testador, Mortal (padrão).
- Ligar: Comunidade, verificação por e-mail, filtro automático de conteúdo, duas etapas para moderadores.
- Em *Início* e *Novidades*, tirar do cargo padrão a permissão de enviar mensagens.
- Usar um convite que **nunca expira**.

**Boas-vindas (modelo):** "Bem-vindo ao Olympus! Seu presente de chegada: abra Loja → Códigos no jogo e use **CODIGO**. Dúvidas em #duvidas, códigos novos em #codigos."

## Pôr o link na página
Creator Hub → jogo → Engagement → **Social Links** → tipo Discord → convite e título → Save.
