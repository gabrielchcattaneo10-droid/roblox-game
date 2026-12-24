# Preparação para o lançamento

Situação em 23/12/2026. O jogo está **privado**, no nome da sua conta, com o nome "Spartan Gym"/"Ginásio Espartano" na página.

## 1. Comunidade oficial

Criar uma comunidade custa **100 Robux**. Nada foi criado nem gasto.

**Proposta**
- Nome: `Olympus Oficial` (se ocupado: `Olympus | Forjado pelos Deuses`)
- Logo: `assets/divulgacao/icone_C_simbolo.png`
- Descrição (pt): "Comunidade oficial do Olympus. Treine, erga o que os deuses erguiam e suba ao Olimpo. Novidades, eventos e testes antecipados."
- Descrição (en): "Official Olympus community. Train, lift what the gods lifted and climb Olympus. News, events and early tests."
- Cargos: Mortal (padrão), Testador (acesso ao teste), Moderador, Desenvolvedor, Dono

**Passo a passo**
1. Creator Hub → seletor de conta (canto superior) → "+" → criar a comunidade com nome, logo e descrição.
2. Entrada: aberta. Mural: só cargos de confiança escrevem no começo.
3. Criar os cargos. Permissões sensíveis exigem verificação em duas etapas nas contas. O cargo Testador só recebe a permissão de jogar os jogos do grupo.
4. Copiar o número que aparece no endereço da comunidade para `GRUPO`, em `src/shared/Comunidade.luau`. Só então o jogo mostra "Faça parte da comunidade Olympus.", com o botão de entrar e o presente de $ 25.000 para membros (uma vez, conferido pelo servidor).
5. Decidir se o jogo fica na sua conta ou passa para a comunidade. **Decida antes de criar os produtos** e leia o aviso da Roblox na tela de transferência: Robux ganhos passam a cair no grupo, e permissões e IDs precisam ser reconferidos.

O jogo pede apoio sem prometer prêmio por curtir ou favoritar, porque isso não pode ser verificado.

## 2. Testar com amigos

**Teste privado e servidor privado são coisas diferentes:**

| | Para quê | O jogo precisa ser público? |
|---|---|---|
| Permissão de teste | Deixar pessoas escolhidas entrarem no jogo ainda fechado | Não |
| Servidor privado | Um servidor só para o jogador e os convidados dele | **Sim** |

**Agora, com o jogo fechado:** Studio → File → *Invite early testers* (até 10 amigos de idade parecida), ou Creator Hub → jogo → Publish settings → Manage Audience → Manage access → aba Playtest. A pessoa precisa aceitar e entrar com a própria conta.

**Depois de aberto:** Creator Hub → Audience → Advanced Settings → *Allow private servers*. Recomendo **grátis**: ajuda grupos de amigos e a divulgação. Mudar o preço depois cancela as assinaturas existentes. Contas de menores podem ter limites.

### Roteiro com 2 a 6 pessoas
- [ ] Todos entram no mesmo servidor e se veem com o corpo, a tanga, as asas e a armadura certos
- [ ] Dois usam o mesmo aparelho: o segundo é recusado sem travar
- [ ] Dois na mesma estação do Complexo dos Heróis: a versão não troca para quem está treinando
- [ ] Espada na Areia com 2 ou mais: placar igual para todos, prêmios certos
- [ ] Competição oficial até o pódio; um sai no meio; empate
- [ ] Um compra pacote de teste, sai e volta: continua com tudo, uma vez só
- [ ] Cada um resgata o presente do dia, sai e volta: não resgata de novo
- [ ] Trocar de servidor: o progresso acompanha, sem perder nem dobrar
- [ ] Um no celular e um no controle: menu, loja, aparelho e prova
- [ ] Um com o Roblox em inglês: ler loja, tutorial e uma prova
- [ ] Anotar quadros por segundo e atraso com 6 pessoas na academia

## 3. Servidores

- Capacidade: **50** na página e 60 no arquivo do Studio; vale a da página. Recomendo começar com **20 a 25**: o mapa é pesado (cerca de 21 mil peças), cada corpo tem muitas malhas e nada foi medido com muita gente. Subir depois de medir.
- As competições oficiais juntam inscritos de vários servidores, então servidor menor não esvazia os campeonatos. **Isso só funciona publicado e nunca foi testado.**
- Preenchimento: deixar no padrão da Roblox (junta amigos). Não alterei nenhuma configuração.
- Convite de amigos: já existe, na janela Presentes.

## 4. Idiomas

- O jogo é escrito em português; `src/shared/Textos.luau` tem o inglês de tudo o que aparece (cerca de 1.000 textos), com seção e contexto.
- `src/server/Idiomas.luau` monta a tabela ao iniciar, e a Roblox troca o texto conforme o idioma do jogador.
- Conferir se falta algo: `tools/idiomas/conferir.luau`. Exportar: `python3 tools/idiomas/exportar.py` → `assets/idiomas/textos.csv`.
- Manual: Creator Hub → Localization → idioma de origem **português (Brasil)** e adicionar inglês; traduzir ali o nome, a descrição e os produtos (textos em `DIVULGACAO.md` e `MONETIZACAO.md`).
- As frases nunca foram vistas num cliente em inglês, só pelo tradutor. Em inglês algumas são mais longas: conferir cortes.

## 5. Auditoria

### Crítico (resolver antes de abrir)
1. **Nada foi testado com 2 ou mais jogadores reais.**
2. **Compra com Robux real nunca foi feita**, nem a gravação dos campos novos no salvamento real.
3. ~~Nomes parecidos com pessoas reais~~ **Resolvido em 23/12/2026** com nomes inventados (Dono do Pódio, Esmaga-Anilha, Ombros de Granada, Rei da Pose, Minotauro, Demônio do Ferro, Colosso da Neve, Lenda Imortal). Eram: Arnoldo Schwarzenegão, Ronnie Colemão, Jay Cutelo, Chris Bumpstrong, Kai Grenade, Big Ramão, Eddie "Besta" Halk, A Montanha. A Roblox remove conteúdo que usa imagem de terceiros sem autorização, e o jogo vende rerolls com essas classes.
4. **Modelos de terceiros**: confirmar o direito de uso dos modelos da loja de criadores. Músicas: conferidas, ver `MONETIZACAO.md`.
5. **Nome da página** ainda é "Spartan Gym"; dentro do jogo é "Olympus".
6. Salvar o lugar no Studio: asas, halo e acessórios ficam em `ServerStorage` e não vêm pelo código.

### Importante
1. Produtos e passes por cadastrar (`MONETIZACAO.md`).
2. Sorteios pagos indisponíveis na sua região: não conte com essa receita.
3. Força permanente ainda alcançável por passe antigo e por dinheiro comprado (`MONETIZACAO.md`).
4. Desempenho com servidor cheio e em celular real não foi medido.
5. Preencher o questionário de conteúdo e idade. Para jogadores de todas as idades a Roblox pede verificação e outras exigências; ver na própria tela.
6. Painel de desenvolvedor (F7) continua no jogo, só para a sua conta (conferido no servidor). Não publique print dele.
7. A raridade "Dev" (O Criador, 0,0001%) pode sair em reroll pago. É uma decisão sua mantê-la.

### Visual
1. No celular, textos pequenos na loja e na evolução continuam pequenos. Em pé não foi conferido.
2. No supino a capa atravessa o banco.
3. Uma vez, durante os testes, o mundo não foi desenhado na prova da Escadaria (só a interface). Repeti três vezes, inclusive com o mesmo equipamento, e não voltou. Se acontecer com você, me avise.
4. O placar do Complexo e as placas de pedra em inglês podem ficar apertados.

### Futuro
Guildas, Hall da Fama completo, mais idiomas, códigos de presente, conquistas (badges), notificações.

## 6. Lista final para abrir

- [ ] Salvar o lugar no Studio e publicar
- [x] Trocar os nomes das classes parecidos com pessoas reais
- [ ] Ouvir as 12 faixas grátis (podem ter vocal) e as 4 originais
- [x] Dono do jogo: a sua conta (sem comunidade por enquanto)
- [ ] Cadastrar produtos e passes e preencher os IDs
- [ ] Nome, descrição, ícone e miniaturas (`DIVULGACAO.md`)
- [ ] Idioma de origem e inglês no Creator Hub
- [ ] Capacidade do servidor em 20 a 25
- [ ] Uma compra real do produto mais barato: entrega, sair, voltar
- [ ] Roteiro com amigos inteiro, sem erro no console
- [ ] Questionário de conteúdo
- [ ] Abrir para amigos por alguns dias, corrigir, abrir para todos
- [ ] Ligar servidores privados grátis
