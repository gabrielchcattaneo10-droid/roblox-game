--!strict
-- EVENTO "ESPADA NA AREIA": horários, tempos e prêmios (o servidor roda em src/server/Evento.luau; o botão e a
-- janela ficam em src/client/interface.client.luau, a partida na tela em src/client/evento.client.luau).
-- Começa a cada CICLO segundos (pela hora do servidor, igual em todos). Primeiro abre a INSCRICAO: quem clicar
-- em Iniciar vai para o coliseu. Depois uma contagem (PREPARAR) e a partida (DURACAO): cada clique puxa a
-- espada um pouco (mais forte = puxa mais por clique); quando sai do chão conta 1 e ela volta para a areia.

local Evento = {}

Evento.NOME = "Espada na Areia"
Evento.CICLO = 10 * 60 -- um evento a cada 10 minutos
Evento.INSCRICAO = 60 -- segundos para entrar
-- a cutscene de abertura (src/client/Cutscene.luau, 16,8 s: luz divina, chegada, contato, céu fechando, trovões,
-- câmera na frente) e depois a contagem 3, 2, 1 antes do GO
Evento.PREPARAR = 20.5
Evento.DURACAO = 60 -- segundos puxando
Evento.RESULTADO = 10 -- segundos mostrando o pódio antes de voltar para a academia

-- prêmios em dinheiro por colocação; quem tirou a espada pelo menos uma vez ganha a participação
Evento.PREMIOS = { 12000, 7000, 4000 }
Evento.PARTICIPACAO = 1500

-- Força por clique: PUXAO_BASE com a força do jogador novo, crescendo com a raiz da força (até PUXAO_MAXIMO).
-- É difícil: parado mais que PARADO segundos, a espada volta a afundar (CANSACO % por segundo).
Evento.PUXAO_BASE = 4 -- % da espada por clique (25 cliques seguidos para o jogador novo)
Evento.PUXAO_MAXIMO = 14
Evento.FORCA_REFERENCIA = 300 -- força total do jogador que acabou de começar
Evento.CLIQUES_POR_SEGUNDO = 12 -- mais que isso o servidor ignora
Evento.PARADO = 0.5
Evento.CANSACO = 30
-- quando a espada sai: ergue, mostra para a plateia e crava de volta (nesse tempo o clique não conta)
Evento.TEMPO_VITORIA = 2.2

-- início do evento atual ou do próximo (hora do servidor)
function Evento.inicio(agora: number): number
	return math.floor(agora / Evento.CICLO) * Evento.CICLO
end

-- quanto cada clique puxa (em %), pela força total
function Evento.puxao(forca: number): number
	return math.clamp(Evento.PUXAO_BASE * math.sqrt(math.max(forca, 1) / Evento.FORCA_REFERENCIA), Evento.PUXAO_BASE, Evento.PUXAO_MAXIMO)
end

return Evento
