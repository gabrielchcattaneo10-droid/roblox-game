--!strict
-- Salva e carrega o progresso de cada jogador (DataStore).
-- Regras de segurança: tudo com pcall + nova tentativa, UpdateAsync,
-- trava de sessão (um servidor por jogador) e salvamento ao sair/desligar.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Musculos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Musculos"))
local Loja = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loja"))
local Classes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Classes"))
local Bencaos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Bencaos"))
local Premium = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Premium"))

local Dados = {}

export type Perfil = {
	versao: number,
	xp: { [string]: number }, -- força ganha em cada músculo (Musculos.forca)
	dinheiro: number,
	itens: { [string]: boolean }, -- o que comprou na loja (src/shared/Loja.luau)
	equipados: { [string]: string }, -- acessório usado em cada lugar do corpo (lugar -> item)
	ocultos: { [string]: boolean }, -- acessórios equipados mas escondidos (dão o bônus, não aparecem no corpo)
	niveis: { [string]: number }, -- nível de cada acessório (1 a 5; sem entrada e comprado = 1)
	diarias: { dia: number, feitas: { number } }, -- missões diárias: o dia (Missoes.dia) e o quanto fez de cada
	folego: number, -- estamina máxima a mais, ganha correndo na esteira (main.server.luau)
	classe: string?, -- id da classe (src/shared/Classes.luau); nil = ainda não rolou
	rerolls: number,
	recibos: { string }, -- últimas compras com Robux já entregues (não entregar duas vezes)
	recordes: { [string]: number }, -- melhor marca de cada categoria (src/shared/Recordes.luau)
	contadores: { [string]: number }, -- quantas vezes fez cada coisa (desafios das bênçãos, conquistas)
	bencaos: { [string]: number }, -- nível de cada bênção conquistada (src/shared/Bencaos.luau)
	bencao: string?, -- a bênção em uso
	guilda: string?, -- id da guilda (reservado: ainda não existe sistema de guildas)
	invocacoes: number, -- sorteios de bênção que ele tem para usar
	impulsos: { [string]: number }, -- segundos que faltam de cada impulso (src/server/Impulsos.luau)
	presentes: { dia: number, passo: number, semanas: number }, -- presentes diários: último dia, casa (0 a 7) e semanas completas
	tutorial: boolean, -- já terminou o tutorial guiado (src/server/Tutorial.luau)
	premios: { [string]: boolean }, -- prêmios que só se recebe uma vez (comunidade)
	codigos: { [string]: boolean }, -- códigos de prêmio já usados (src/server/Codigos.luau)
	visuais: { [string]: boolean }, -- peças de personalização desbloqueadas (src/shared/Visuais.luau)
	visual: { [string]: string }, -- peça usada em cada lugar do corpo (a de um Game Pass não está em "visuais")
}

local VERSAO = 3
local AUTOSAVE_SEGUNDOS = 60
local TRAVA_EXPIRA_SEGUNDOS = AUTOSAVE_SEGUNDOS * 3

local perfis: { [Player]: Perfil } = {}
local podeSalvar: { [Player]: boolean } = {}
local finalizando: { [Player]: boolean } = {}
local salvamentosPendentes = 0

local aoCarregarFuncoes: { (Player, Perfil) -> () } = {}

local store: DataStore? = nil
do
	local ok, resultado = pcall(function()
		return DataStoreService:GetDataStore("Academia_Jogadores_v1")
	end)
	if ok then
		store = resultado
	else
		warn("[Dados] DataStore indisponível:", resultado)
	end
end

local function comTentativas(tentativas: number, fn: () -> any): (boolean, any)
	local espera = 1
	for tentativa = 1, tentativas do
		local ok, resultado = pcall(fn)
		if ok then
			return true, resultado
		end
		warn(`[Dados] tentativa {tentativa}/{tentativas} falhou: {resultado}`)
		if tentativa < tentativas then
			task.wait(espera)
			espera = math.min(espera * 2, 16)
		end
	end
	return false, nil
end

local function perfilPadrao(): Perfil
	local xp = {}
	for _, musculo in Musculos.LISTA do
		xp[musculo] = 0
	end
	return { versao = VERSAO, xp = xp, dinheiro = 0, itens = {}, equipados = {}, ocultos = {}, niveis = {}, diarias = { dia = -1, feitas = {} }, folego = 0, rerolls = Classes.REROLLS_INICIAIS, recibos = {},
		recordes = {}, contadores = {}, bencaos = {}, visuais = {}, visual = {}, invocacoes = Bencaos.INVOCACOES_INICIAIS, impulsos = {},
		presentes = { dia = -1, passo = 0, semanas = 0 }, premios = {}, codigos = {}, tutorial = false }
end

-- Converte o que veio do DataStore em um perfil válido (e migra versões antigas).
local function sanear(dado: any): Perfil
	local perfil = perfilPadrao()
	if type(dado) ~= "table" or type(dado.xp) ~= "table" then
		return perfil
	end
	local function valido(valor: any): boolean
		return type(valor) == "number" and valor == valor and valor >= 0 and valor < 1e9
	end
	-- (perfil de antes do tutorial guiado: quem já treinou não precisa fazer)
	perfil.tutorial = dado.tutorial == true
	if dado.tutorial == nil then
		for _, valor in dado.xp do
			perfil.tutorial = perfil.tutorial or (valido(valor) and valor > 0)
		end
	end
	if dado.versao == 1 then
		-- Versão 1 guardava só 3 grupos: espalha os pontos pelos músculos de cada aparelho.
		local antigos = { Peito = "Supino", Bracos = "RoscaDireta", Pernas = "Agachamento" }
		for grupo, exercicio in antigos do
			local valor = dado.xp[grupo]
			if valido(valor) then
				for musculo, peso in Musculos.EXERCICIOS[exercicio].pesos do
					perfil.xp[musculo] += valor * peso
				end
			end
		end
		return perfil
	end
	for id in perfil.xp do
		local valor = dado.xp[id]
		if valido(valor) then
			perfil.xp[id] = valor
		end
	end
	-- versão 3: dinheiro, itens e acessórios (só nomes de texto; a loja confere se o item existe)
	if valido(dado.dinheiro) then
		perfil.dinheiro = math.floor(dado.dinheiro)
	end
	if valido(dado.folego) then
		perfil.folego = dado.folego
	end
	if type(dado.classe) == "string" and Classes.obter(dado.classe) then
		perfil.classe = dado.classe
	end
	if valido(dado.rerolls) then
		perfil.rerolls = math.floor(dado.rerolls)
	end
	if type(dado.recibos) == "table" then
		for _, id in dado.recibos do
			if type(id) == "string" then
				table.insert(perfil.recibos, id)
			end
		end
	end
	for _, campo in { "recordes", "contadores", "bencaos" } do
		if type(dado[campo]) == "table" then
			for id, valor in dado[campo] do
				if type(id) == "string" and valido(valor) then
					(perfil :: any)[campo][id] = valor
				end
			end
		end
	end
	for id, nivel in perfil.bencaos do
		perfil.bencaos[id] = if Bencaos.POR_ID[id] and nivel >= 1 then math.min(math.floor(nivel), Bencaos.NIVEL_MAXIMO) else nil
	end
	-- (perfil de antes das bênçãos: fica com as invocações iniciais, como quem começa agora)
	if valido(dado.invocacoes) then
		perfil.invocacoes = math.floor(dado.invocacoes)
	end
	if type(dado.impulsos) == "table" then
		for tipo in Premium.IMPULSOS do
			local falta = dado.impulsos[tipo]
			perfil.impulsos[tipo] = if valido(falta) and falta > 0 then falta else nil
		end
	end
	local presentes = dado.presentes
	if type(presentes) == "table" and valido(presentes.dia) and valido(presentes.passo) and valido(presentes.semanas) then
		perfil.presentes = { dia = math.floor(presentes.dia), passo = math.min(math.floor(presentes.passo), 7), semanas = math.floor(presentes.semanas) }
	end
	if type(dado.premios) == "table" then
		perfil.premios.comunidade = dado.premios.comunidade == true or nil
	end
	if type(dado.codigos) == "table" then
		for codigo, usado in dado.codigos do
			if type(codigo) == "string" and usado == true then
				perfil.codigos[codigo] = true
			end
		end
	end
	if type(dado.bencao) == "string" and perfil.bencaos[dado.bencao] then
		perfil.bencao = dado.bencao
	end
	if type(dado.guilda) == "string" then
		perfil.guilda = dado.guilda
	end
	if type(dado.visuais) == "table" then
		for id, tem in dado.visuais do
			if type(id) == "string" and tem == true then
				perfil.visuais[id] = true
			end
		end
	end
	if type(dado.visual) == "table" then
		for lugar, id in dado.visual do
			if type(lugar) == "string" and type(id) == "string" then
				perfil.visual[lugar] = id
			end
		end
	end
	if type(dado.itens) == "table" then
		for id, tem in dado.itens do
			if type(id) == "string" and tem == true then
				perfil.itens[id] = true
			end
		end
	end
	if type(dado.niveis) == "table" then
		for id, nivel in dado.niveis do
			if type(id) == "string" and perfil.itens[id] and valido(nivel) and nivel >= 1 then
				perfil.niveis[id] = math.min(math.floor(nivel), 5)
			end
		end
	end
	-- acessórios que saíram da loja viram dinheiro (os equipados e ocultos deles caem logo abaixo)
	perfil.dinheiro += Loja.reembolso(perfil.itens, perfil.niveis)
	if type(dado.diarias) == "table" and valido(dado.diarias.dia) and type(dado.diarias.feitas) == "table" then
		local feitas = {}
		for i = 1, 4 do
			local v = dado.diarias.feitas[i]
			feitas[i] = if valido(v) then math.floor(v) else 0
		end
		perfil.diarias = { dia = math.floor(dado.diarias.dia), feitas = feitas }
	end
	if type(dado.ocultos) == "table" then
		for id, oculto in dado.ocultos do
			if type(id) == "string" and oculto == true and perfil.itens[id] then
				perfil.ocultos[id] = true
			end
		end
	end
	if type(dado.equipados) == "table" then
		for lugar, id in dado.equipados do
			if type(lugar) == "string" and type(id) == "string" and perfil.itens[id] then
				perfil.equipados[lugar] = id
			end
		end
	end
	return perfil
end

local function chave(player: Player): string
	return "jogador_" .. player.UserId
end

-- Carrega o perfil e "trava" para este servidor. Retorna nil se falhar.
local function carregar(player: Player): Perfil?
	local ds = store
	if not ds then
		return nil
	end
	for _ = 1, 5 do
		local travadoPorOutro = false
		local ok, resultado = comTentativas(3, function()
			return ds:UpdateAsync(chave(player), function(antigo: any)
				travadoPorOutro = false
				local dado = if type(antigo) == "table" then antigo else {}
				local trava = dado.trava
				if
					type(trava) == "table"
					and trava.servidor ~= game.JobId
					and type(trava.tempo) == "number"
					and os.time() - trava.tempo < TRAVA_EXPIRA_SEGUNDOS
				then
					travadoPorOutro = true
					return nil -- cancela: outro servidor ainda está salvando
				end
				local perfil = sanear(dado) :: any
				perfil.trava = { servidor = game.JobId, tempo = os.time() }
				return perfil, { player.UserId } -- (liga a chave ao jogador: pedidos de apagar dados)
			end)
		end)
		if not ok then
			return nil
		end
		if not travadoPorOutro then
			return sanear(resultado)
		end
		task.wait(3)
	end
	return nil
end

local function salvar(player: Player, liberarTrava: boolean): boolean
	local ds = store
	local perfil = perfis[player]
	if not ds or not perfil or not podeSalvar[player] then
		return false
	end
	-- só no Studio: Workspace.SemSalvar = true testa competições e desafios sem mexer no progresso salvo
	if RunService:IsStudio() and Workspace:GetAttribute("SemSalvar") then
		return true
	end
	local copia = {
		versao = VERSAO,
		xp = table.clone(perfil.xp),
		dinheiro = perfil.dinheiro,
		itens = table.clone(perfil.itens),
		equipados = table.clone(perfil.equipados),
		ocultos = table.clone(perfil.ocultos),
		niveis = table.clone(perfil.niveis),
		diarias = { dia = perfil.diarias.dia, feitas = table.clone(perfil.diarias.feitas) },
		folego = perfil.folego,
		classe = perfil.classe,
		rerolls = perfil.rerolls,
		recibos = table.clone(perfil.recibos),
		recordes = table.clone(perfil.recordes),
		contadores = table.clone(perfil.contadores),
		bencaos = table.clone(perfil.bencaos),
		bencao = perfil.bencao,
		guilda = perfil.guilda,
		visuais = table.clone(perfil.visuais),
		visual = table.clone(perfil.visual),
		invocacoes = perfil.invocacoes,
		impulsos = table.clone(perfil.impulsos),
		presentes = table.clone(perfil.presentes),
		premios = table.clone(perfil.premios),
		codigos = table.clone(perfil.codigos),
		tutorial = perfil.tutorial,
		trava = if liberarTrava then nil else { servidor = game.JobId, tempo = os.time() },
	}
	local dono = true
	local ok = comTentativas(3, function()
		return ds:UpdateAsync(chave(player), function(antigo: any)
			dono = true
			if type(antigo) == "table" and type(antigo.trava) == "table" and antigo.trava.servidor ~= game.JobId then
				dono = false
				return nil -- outro servidor é o dono agora: não sobrescrever
			end
			return copia, { player.UserId }
		end)
	end)
	return ok and dono
end

local function finalizar(player: Player)
	if finalizando[player] then
		return
	end
	finalizando[player] = true
	salvamentosPendentes += 1
	salvar(player, true)
	salvamentosPendentes -= 1
	perfis[player] = nil
	podeSalvar[player] = nil
	finalizando[player] = nil
end

local function aoEntrar(player: Player)
	local perfil = carregar(player)
	if not perfil then
		if RunService:IsStudio() then
			warn(
				"[Dados] Não deu para carregar o progresso. No Studio isso é normal se o jogo não foi publicado "
					.. "ou se 'Enable Studio Access to API Services' está desligado. Jogando sem salvar."
			)
			perfil = perfilPadrao()
			podeSalvar[player] = false
		else
			player:Kick("Não foi possível carregar seu progresso. Entre de novo em alguns segundos.")
			return
		end
	else
		podeSalvar[player] = true
	end
	if player.Parent == nil then
		-- saiu enquanto carregava: libera a trava
		perfis[player] = perfil
		finalizar(player)
		return
	end
	perfis[player] = perfil :: Perfil
	for _, fn in aoCarregarFuncoes do
		task.spawn(fn, player, perfil :: Perfil)
	end
end

-- (os rivais das provas, src/server/Rivais.luau, trazem o perfil deles: só a força, nunca salvo)
function Dados.obter(player: Player): Perfil?
	if type(player) == "table" then
		return (player :: any).perfil
	end
	return perfis[player]
end

-- salva agora (compras com Robux: só confirma a compra depois de salvar). No Studio sem DataStore, true.
function Dados.salvarAgora(player: Player): boolean
	if perfis[player] and podeSalvar[player] == false and RunService:IsStudio() then
		return true
	end
	return salvar(player, false)
end

-- dinheiro ou itens mudaram: salva daqui a pouco (junta várias mudanças seguidas num salvamento só). Sem isso,
-- o que mudou no último minuto antes de sair dependia do salvamento final, que pode não dar tempo.
local SALVAR_EM_BREVE_SEGUNDOS = 8
local agendado: { [Player]: boolean } = {}
function Dados.salvarEmBreve(player: Player)
	if agendado[player] or not podeSalvar[player] then
		return
	end
	agendado[player] = true
	task.delay(SALVAR_EM_BREVE_SEGUNDOS, function()
		agendado[player] = nil
		if perfis[player] and not finalizando[player] then
			salvar(player, false)
		end
	end)
end

function Dados.aoCarregar(fn: (Player, Perfil) -> ())
	table.insert(aoCarregarFuncoes, fn)
end

function Dados.iniciar()
	Players.PlayerAdded:Connect(aoEntrar)
	for _, player in Players:GetPlayers() do
		task.spawn(aoEntrar, player)
	end
	Players.PlayerRemoving:Connect(finalizar)

	-- Salvamento automático
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SEGUNDOS)
			for _, player in Players:GetPlayers() do
				if perfis[player] and not finalizando[player] then
					task.spawn(salvar, player, false)
					task.wait(0.5) -- espalha os salvamentos
				end
			end
		end
	end)

	-- Servidor desligando: salva todo mundo
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			task.spawn(finalizar, player)
		end
		-- o Roblox dá até 30 s aqui (no Studio também, ao parar o Play): espera o salvamento terminar
		local limite = 25
		local inicio = os.clock()
		task.wait()
		while salvamentosPendentes > 0 and os.clock() - inicio < limite do
			task.wait(0.1)
		end
	end)
end

return Dados
