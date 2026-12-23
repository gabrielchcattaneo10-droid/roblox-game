--!strict
-- COMPETIÇÕES OFICIAIS (PvP): o calendário das quatro modalidades, uma máquina de fases só para todas
-- (src/shared/Eventos.luau: horários, vagas, prêmios, fases). Tudo pelo relógio UTC do Roblox, igual em todos os servidores.
--
-- Uma edição, do começo ao fim:
--   1. inscrição  a lista fica no MemoryStore e soma todos os servidores; quem se inscreve continua treinando;
--   2. fechamento na hora marcada o primeiro servidor a chegar trava a lista e divide em baterias. Menos que o mínimo:
--                 a edição é cancelada e os inscritos são avisados do próximo horário;
--   3. chegada    bateria toda no mesmo servidor compete aqui mesmo; senão, cada servidor manda os seus para um
--                 servidor reservado só daquela bateria;
--   4. prova      pelo mesmo motor da prova individual (Competicoes.executar), só com gente;
--   5. resultado  cada bateria publica o seu; o pódio da edição é a soma delas e vai para o histórico (DataStore).
--
-- Sem MemoryStore a edição vale só para este servidor, e a tela diz isso (ALCANCE = "servidor"): nunca se chama de
-- mundial uma competição que não é.
--
-- Workspace: Oficial_<id> = fase, Oficial_<id>_Ate = quando ela acaba, _Hora = a hora marcada, _Inscritos, _Alcance.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Eventos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Eventos"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Economia = require(script.Parent:WaitForChild("Economia"))
local Olimpo = require(script.Parent:WaitForChild("Olimpo"))
local Barra = require(script.Parent:WaitForChild("Barra"))
local Competicoes = require(script.Parent:WaitForChild("Competicoes"))

local Oficial = {}

local ESTUDIO = RunService:IsStudio()
local PREFIXO = if ESTUDIO then "Teste_" else ""
local VALIDADE = 3600 -- segundos que uma edição fica na memória compartilhada
local HISTORICO = 8 -- edições guardadas
local VERMELHO, OURO = Color3.fromRGB(255, 120, 90), Color3.fromRGB(255, 206, 96)

type Inscrito = { u: number, n: string, j: string } -- UserId, nome e o servidor de onde veio
type Lista = { l: { Inscrito }, fechada: boolean?, baterias: { { g: string, u: { number } } }? }
type Edicao = { id: string, hora: number, fase: string, alcance: string, lista: Lista, avisou: boolean, proximaLeitura: number, rodando: number }

local edicoes: { [string]: Edicao } = {}

local function agoraMesmo(): number
	return Workspace:GetServerTimeNow()
end

---------------------------------------------------------------------------------------------------------------
-- MEMÓRIA COMPARTILHADA (tudo em pcall: se falhar, a edição vira só deste servidor)
local function mapa(nome: string): MemoryStoreHashMap
	return MemoryStoreService:GetHashMap(PREFIXO .. nome)
end
local function tentar(vezes: number, fn: () -> any): (boolean, any)
	local ok, r
	for k = 1, vezes do
		ok, r = pcall(fn)
		if ok then
			return true, r
		end
		task.wait(0.5 * k)
	end
	return false, r
end
local function chave(e: Edicao): string
	return `{e.id}_{e.hora}`
end

-- muda a lista da edição. "fn" recebe a lista e devolve a nova (ou nil para não mexer)
local function mudarLista(e: Edicao, fn: (Lista) -> Lista?): boolean
	if e.alcance == "mundo" then
		local ok, nova = tentar(3, function()
			return mapa("OficialInscritos"):UpdateAsync(chave(e), function(atual: any)
				return fn(atual or { l = {} })
			end, VALIDADE)
		end)
		if ok then
			if nova then
				e.lista = nova
			end
			return nova ~= nil
		end
		warn("[Oficial] sem memória compartilhada:", nova)
		e.alcance = "servidor"
		-- (dos inscritos de antes, ficam os que estão aqui)
		local daqui = {}
		for _, i in e.lista.l do
			if Players:GetPlayerByUserId(i.u) then
				table.insert(daqui, i)
			end
		end
		e.lista = { l = daqui }
	end
	local nova = fn(e.lista)
	if nova then
		e.lista = nova
	end
	return nova ~= nil
end

local function publicar(e: Edicao)
	local nome = "Oficial_" .. e.id
	local ate = if e.fase == "Scheduled" then e.hora - Eventos.INSCRICAO elseif e.fase == "RegistrationOpen" then e.hora else nil
	for campo, valor in { [""] = e.fase, _Hora = e.hora, _Inscritos = #e.lista.l, _Alcance = e.alcance } :: { [string]: any } do
		if Workspace:GetAttribute(nome .. campo) ~= valor then
			Workspace:SetAttribute(nome .. campo, valor)
		end
	end
	Workspace:SetAttribute(nome .. "_Ate", ate)
end
local function inscrito(e: Edicao, player: Player): boolean
	for _, i in e.lista.l do
		if i.u == player.UserId then
			return true
		end
	end
	return false
end
local function marcarInscricoes(player: Player) -- (a tela mostra em quais ele está)
	local ids = {}
	for id, e in edicoes do
		if (e.fase == "RegistrationOpen" or e.fase == "RegistrationClosed") and inscrito(e, player) then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	player:SetAttribute("Inscrito", if #ids > 0 then table.concat(ids, ",") else nil)
end
local function mudarFase(e: Edicao, fase: string)
	e.fase = fase
	publicar(e)
	for _, player in Players:GetPlayers() do
		marcarInscricoes(player)
	end
end

local function minimoDe(id: string): number
	local teste = Workspace:GetAttribute("OficialMinimo") -- (só no Studio: competir sozinho para testar)
	return if ESTUDIO and typeof(teste) == "number" then teste else Eventos.POR_ID[id].minimo
end
local function avisarInscritos(e: Edicao, texto: string, cor: Color3)
	for _, i in e.lista.l do
		local player = Players:GetPlayerByUserId(i.u)
		if player then
			Economia.notificar(player, texto, cor)
		end
	end
end

---------------------------------------------------------------------------------------------------------------
-- HISTÓRICO: o pódio das últimas edições
local historicoLido: { [string]: { ate: number, linhas: { any } } } = {}
local function lojaHistorico(): DataStore
	return DataStoreService:GetDataStore(PREFIXO .. "OlimpoHistorico")
end
local function historico(id: string): { any }
	local pronto = historicoLido[id]
	if pronto and pronto.ate > os.clock() then
		return pronto.linhas
	end
	local novo = { ate = os.clock() + 90, linhas = if pronto then pronto.linhas else {} }
	historicoLido[id] = novo
	local ok, valor = pcall(function()
		return (lojaHistorico():GetAsync(id))
	end)
	if ok and type(valor) == "table" then
		novo.linhas = valor
	end
	return novo.linhas
end
local function registrar(e: Edicao, podio: { any }, atletas: number)
	local linha = { hora = e.hora, alcance = e.alcance, atletas = atletas, podio = podio }
	local ok, erro = tentar(3, function()
		return lojaHistorico():UpdateAsync(e.id, function(antigo: any)
			local lista = if type(antigo) == "table" then antigo else {}
			-- a mesma edição escrita por outra bateria: a versão completa substitui
			for k, l in lista do
				if l.hora == e.hora and l.alcance == e.alcance then
					if l.atletas > atletas then
						return nil
					end
					table.remove(lista, k)
					break
				end
			end
			table.insert(lista, 1, linha)
			table.sort(lista, function(a, b)
				return a.hora > b.hora
			end)
			while #lista > HISTORICO do
				table.remove(lista)
			end
			return lista
		end)
	end)
	if not ok then
		warn("[Oficial] histórico não gravou:", erro)
	end
	historicoLido[e.id] = nil
end

---------------------------------------------------------------------------------------------------------------
-- A PROVA de uma bateria, neste servidor. "quantas" = baterias da edição; "qual" = o número desta
local function disputar(e: Edicao, jogadores: { Player }, quantas: number, qual: number, aoMudar: (string) -> ())
	local m = Eventos.POR_ID[e.id]
	local s = Competicoes.novaSessao(e.id, "oficial", m.oficial)
	if not s then
		for _, player in jogadores do
			Economia.notificar(player, "Todas as arenas estão ocupadas. A sua bateria foi cancelada.", VERMELHO)
		end
		return
	end
	for _, player in jogadores do
		if player.Parent then
			if Barra.estaNoAparelho(player) then
				Barra.sairDe(player)
				task.wait(0.3)
			end
			local ok, motivo = Competicoes.inscrever(s, player)
			if not ok then
				Economia.notificar(player, `Você perdeu a vaga em {m.oficial}: {motivo}`, VERMELHO)
			end
		end
	end
	if #s.atletas < minimoDe(e.id) then
		for _, a in s.atletas do
			Economia.notificar(a.player, `{m.oficial} cancelado: faltaram atletas na arena.`, VERMELHO)
		end
		Competicoes.encerrar(s)
		return
	end
	aoMudar("Preparing")
	Competicoes.fase(s, m.oficial, if quantas > 1 then `Bateria {qual} de {quantas}. Prepare-se` else "Atletas, preparem-se", Eventos.CHEGADA)
	task.wait(Eventos.CHEGADA)
	Competicoes.executar(s, function(fase: string, linhas: { any }?)
		aoMudar(fase)
		if fase ~= "Results" or not linhas then
			return
		end
		local meus = {}
		for _, l in linhas do
			table.insert(meus, { n = l.nome, m = l.marca, u = l.id })
		end
		task.spawn(function()
			local todos = meus
			if quantas > 1 and e.alcance == "mundo" then -- junta com as outras baterias (as que terminarem a tempo)
				tentar(3, function()
					return mapa("OficialResultados"):SetAsync(`{chave(e)}_{qual}`, meus, VALIDADE)
				end)
				local limite = os.clock() + 240
				local prontas = 0
				repeat
					task.wait(8)
					todos, prontas = {}, 0
					for k = 1, quantas do
						local ok, parte = pcall(function()
							return mapa("OficialResultados"):GetAsync(`{chave(e)}_{k}`)
						end)
						if ok and type(parte) == "table" then
							prontas += 1
							table.move(parte, 1, #parte, #todos + 1, todos)
						end
					end
				until prontas == quantas or os.clock() > limite
			end
			table.sort(todos, function(a, b)
				return a.m > b.m
			end)
			local podio = {}
			for k = 1, math.min(3, #todos) do
				if todos[k].m > 0 then
					podio[k] = todos[k]
				end
			end
			registrar(e, podio, #todos)
			if podio[1] then
				Olimpo.todos("Anuncio", { texto = `{podio[1].n} venceu {m.oficial}: {podio[1].m} {m.unidade}` })
				if quantas > 1 then
					for k, l in todos do
						local player = Players:GetPlayerByUserId(l.u)
						if player then
							Economia.notificar(player, `{m.oficial}: {k}º lugar entre {#todos} atletas de todas as baterias`, OURO)
						end
					end
				end
			end
		end)
	end)
end

-- viagem para o servidor reservado da bateria (o mesmo id leva todos, de qualquer servidor, para o mesmo lugar)
local function viajar(e: Edicao, jogadores: { Player }, destino: string)
	local m = Eventos.POR_ID[e.id]
	for _, player in jogadores do
		Economia.notificar(player, `{m.oficial}: viajando para a arena`, OURO)
	end
	local opcoes = Instance.new("TeleportOptions")
	opcoes.ReservedServerId = destino
	local ok, erro = tentar(3, function()
		return TeleportService:TeleportAsync(game.PlaceId, jogadores, opcoes)
	end)
	if not ok then
		warn("[Oficial] viagem:", erro)
		for _, player in jogadores do
			if player.Parent then
				Economia.notificar(player, "Não deu para chegar à arena. Você não perdeu nada.", VERMELHO)
			end
		end
	end
end

-- na hora marcada: trava a lista, monta as baterias (o primeiro servidor decide; os outros leem) e manda cada um
local function fechar(e: Edicao)
	mudarFase(e, "RegistrationClosed")
	local m = Eventos.POR_ID[e.id]
	local ids = {}
	for k = 1, math.ceil(Eventos.INSCRITOS_MAXIMO / m.maximo) do
		ids[k] = HttpService:GenerateGUID(false)
	end
	local minimo = minimoDe(e.id)
	mudarLista(e, function(l: Lista): Lista?
		if l.fechada then
			return l
		end
		l.fechada = true
		l.baterias = {}
		if #l.l >= minimo then
			local vez = 0
			for k, tamanho in Eventos.baterias(#l.l, m.maximo) do
				local uids = {}
				for i = 1, tamanho do
					vez += 1
					uids[i] = l.l[vez].u
				end
				table.insert(l.baterias :: any, { g = ids[k], u = uids })
			end
		end
		return l
	end)
	publicar(e)
	local baterias = e.lista.baterias or {}
	if #baterias == 0 then
		avisarInscritos(e, `{m.oficial} adiado: faltaram inscritos (mínimo de {minimo}). A próxima edição fecha em {Eventos.relogio(e.hora + Eventos.CICLO - agoraMesmo())}.`, VERMELHO)
		return
	end
	local daqui: { [number]: boolean } = {}
	for _, i in e.lista.l do
		daqui[i.u] = i.j == game.JobId
	end
	for k, b in baterias do
		local meus: { Player }, todosAqui = {}, true
		for _, u in b.u do
			local player = Players:GetPlayerByUserId(u)
			if player then
				table.insert(meus, player)
			elseif not daqui[u] then
				todosAqui = false
			end
		end
		if #meus == 0 then
			continue
		end
		if todosAqui or e.alcance == "servidor" then
			e.rodando += 1
			task.spawn(function()
				local ok, erro = pcall(disputar, e, meus, #baterias, k, function(fase: string)
					mudarFase(e, fase)
				end)
				if not ok then
					warn("[Oficial]", e.id, erro)
				end
				e.rodando -= 1
			end)
		else
			task.spawn(function()
				-- o bilhete da bateria: é por ele que o servidor reservado sabe o que vai acontecer lá
				tentar(3, function()
					return mapa("OficialBilhetes"):SetAsync(b.g, { id = e.id, hora = e.hora, u = b.u, n = #baterias, k = k }, VALIDADE)
				end)
				viajar(e, meus, b.g)
			end)
		end
	end
end

---------------------------------------------------------------------------------------------------------------
-- CALENDÁRIO: a cada segundo, cada modalidade está na fase certa
local function novaEdicao(id: string, hora: number): Edicao
	return { id = id, hora = hora, fase = "Scheduled", alcance = "mundo", lista = { l = {} }, avisou = false, proximaLeitura = 0, rodando = 0 }
end

local function passo(e: Edicao)
	local agora = agoraMesmo()
	local m = Eventos.POR_ID[e.id]
	if e.fase == "Scheduled" and agora >= e.hora - Eventos.INSCRICAO then
		mudarFase(e, "RegistrationOpen")
		Olimpo.todos("Anuncio", { texto = `Inscrições abertas: {m.oficial}. Fecham em {Eventos.relogio(e.hora - agora)}.`, id = e.id })
	elseif e.fase == "RegistrationOpen" then
		if agora >= e.hora then
			fechar(e)
		else
			if not e.avisou and e.hora - agora <= Eventos.AVISO then
				e.avisou = true
				avisarInscritos(e, `{m.oficial} começa em {Eventos.AVISO} segundos. Termine o que está fazendo.`, OURO)
			end
			if e.alcance == "mundo" and os.clock() > e.proximaLeitura then -- quantos já são, somando os outros servidores
				e.proximaLeitura = os.clock() + 10
				task.spawn(function()
					local ok, l = pcall(function()
						return mapa("OficialInscritos"):GetAsync(chave(e))
					end)
					if ok and type(l) == "table" and e.fase == "RegistrationOpen" then
						e.lista = l :: any
						publicar(e)
					end
				end)
			end
		end
	elseif e.fase ~= "Scheduled" and e.rodando == 0 then
		if e.fase ~= "Finished" then
			if agora >= e.hora + 3 then
				mudarFase(e, "Finished")
			end
		elseif agora >= e.hora + 20 then
			local nova = novaEdicao(e.id, Eventos.edicao(e.id, agora))
			edicoes[e.id] = nova
			publicar(nova)
		end
	end
end

local function entrar(player: Player, id: any): (boolean, string)
	local e = if typeof(id) == "string" then edicoes[id] else nil
	if not e or not Dados.obter(player) then
		return false, "Competição desconhecida"
	elseif e.fase ~= "RegistrationOpen" then
		return false, if e.fase == "Scheduled" then `As inscrições abrem em {Eventos.relogio(e.hora - Eventos.INSCRICAO - agoraMesmo())}` else "As inscrições já fecharam"
	elseif inscrito(e, player) then
		return false, "Você já está inscrito"
	end
	local motivo = "As vagas acabaram"
	local ok = mudarLista(e, function(l: Lista): Lista?
		if l.fechada then
			motivo = "As inscrições já fecharam"
			return nil
		elseif #l.l >= Eventos.INSCRITOS_MAXIMO then
			return nil
		end
		for _, i in l.l do
			if i.u == player.UserId then
				return l
			end
		end
		table.insert(l.l, { u = player.UserId, n = player.DisplayName, j = game.JobId })
		return l
	end)
	publicar(e)
	marcarInscricoes(player)
	return ok, if ok then `Inscrito! Começa em {Eventos.relogio(e.hora - agoraMesmo())}. Pode continuar treinando.` else motivo
end

local function desistir(player: Player, id: any): (boolean, string)
	local e = if typeof(id) == "string" then edicoes[id] else nil
	if not e or e.fase ~= "RegistrationOpen" or not inscrito(e, player) then
		return false, "Você não está inscrito"
	end
	mudarLista(e, function(l: Lista): Lista?
		for k, i in l.l do
			if i.u == player.UserId and not l.fechada then
				table.remove(l.l, k)
				return l
			end
		end
		return nil
	end)
	publicar(e)
	marcarInscricoes(player)
	return true, "Inscrição cancelada"
end

---------------------------------------------------------------------------------------------------------------
-- SERVIDOR RESERVADO de uma bateria: espera os atletas do bilhete, roda a prova e devolve todos ao jogo normal
local function servidorDaArena(bilhete: any)
	Workspace:SetAttribute("ServidorArena", bilhete.id)
	local e = novaEdicao(bilhete.id, bilhete.hora)
	local comecou = false
	local function voltar(jogadores: { Player })
		if #jogadores > 0 then
			tentar(3, function()
				return TeleportService:TeleportAsync(game.PlaceId, jogadores)
			end)
		end
	end
	local function convidado(player: Player): boolean
		return table.find(bilhete.u, player.UserId) ~= nil
	end
	Players.PlayerAdded:Connect(function(player: Player)
		if comecou or not convidado(player) then
			Economia.notificar(player, "Esta bateria já começou. Voltando ao Olympus.", VERMELHO)
			task.wait(3)
			voltar({ player })
		end
	end)
	mudarFase(e, "RegistrationClosed")
	local limite = os.clock() + Eventos.CHEGADA_VIAGEM
	local prontos: { Player }
	repeat
		task.wait(1)
		prontos = {}
		for _, player in Players:GetPlayers() do
			if convidado(player) and player:GetAttribute("Presente") and Competicoes.podeCompetir(player) then
				table.insert(prontos, player)
			end
		end
	until #prontos >= #bilhete.u or os.clock() > limite
	comecou = true
	local ok, erro = pcall(disputar, e, prontos, bilhete.n, bilhete.k, function(fase: string)
		mudarFase(e, fase)
	end)
	if not ok then
		warn("[Oficial] arena", erro)
	end
	mudarFase(e, "Finished")
	task.wait(6)
	voltar(Players:GetPlayers())
end

function Oficial.iniciar()
	Olimpo.registrar("oficial", {
		entrar = entrar,
		desistir = desistir,
		historico = function(_player: Player, id: any)
			if typeof(id) ~= "string" or not Eventos.POR_ID[id] then
				return false, "Competição desconhecida"
			end
			return true, historico(id)
		end,
		-- (só no Studio) abre as inscrições agora e fecha em 20 segundos
		testar = function(_player: Player, id: any)
			local e = if typeof(id) == "string" then edicoes[id] else nil
			if not ESTUDIO or not e or e.fase ~= "Scheduled" then
				return false, "Agora não dá"
			end
			e.hora = math.floor(agoraMesmo()) + 20
			return true, "Inscrições abertas para teste"
		end,
	})
	-- só conta como presente quem já está com o corpo e os dados prontos
	local function presenca(player: Player)
		local function conferir()
			player:SetAttribute("Presente", player.Character ~= nil and player.Character:GetAttribute("CorpoPronto") == true)
		end
		player.CharacterAdded:Connect(function(c: Model)
			c:GetAttributeChangedSignal("CorpoPronto"):Connect(conferir)
			conferir()
		end)
		conferir()
	end
	Players.PlayerAdded:Connect(presenca)
	for _, player in Players:GetPlayers() do
		presenca(player)
	end

	if game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then
		task.spawn(function()
			local bilhete: any = nil
			for _ = 1, 10 do -- (o bilhete é escrito antes da viagem, mas pode demorar a aparecer)
				local ok, b = pcall(function()
					return mapa("OficialBilhetes"):GetAsync(game.PrivateServerId)
				end)
				if ok and b then
					bilhete = b
					break
				end
				task.wait(2)
			end
			if bilhete then
				servidorDaArena(bilhete)
			end
		end)
		return
	end

	for _, m in Eventos.LISTA do
		local e = novaEdicao(m.id, Eventos.edicao(m.id, agoraMesmo()))
		edicoes[m.id] = e
		publicar(e)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		for id, e in edicoes do
			if e.fase == "RegistrationOpen" and inscrito(e, player) then
				task.spawn(desistir, player, id)
			end
		end
	end)
	task.spawn(function()
		while true do
			for _, m in Eventos.LISTA do
				local ok, erro = pcall(passo, edicoes[m.id])
				if not ok then
					warn("[Oficial]", m.id, erro)
				end
			end
			task.wait(0.5)
		end
	end)
end

return Oficial
