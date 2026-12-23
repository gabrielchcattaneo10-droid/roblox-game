--!strict
-- RECORDES no servidor: guarda a melhor marca no perfil e nos rankings (OrderedDataStore, chave = UserId, ou o id da
-- guilda / dupla). Só recebe valores calculados pelo próprio servidor. Categorias em src/shared/Recordes.luau.
-- No Studio usa rankings separados ("Teste_"), para um teste nunca virar recorde de verdade.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Recordes"))
local Musculos = require(Shared:WaitForChild("Musculos"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Olimpo = require(script.Parent:WaitForChild("Olimpo"))
local Economia = require(script.Parent:WaitForChild("Economia"))

local Recordes = {}

local LINHAS = 10
local VALE_SEGUNDOS = 90 -- quanto tempo uma lista lida vale antes de ler de novo
local PREFIXO = if RunService:IsStudio() then "Teste_" else ""

export type Linha = { id: string, nome: string, valor: number }

local lojas: { [string]: OrderedDataStore | false } = {}
local function loja(categoria: string, temporada: string?): OrderedDataStore?
	local nome = PREFIXO .. `Rec_{categoria}` .. (if temporada then "_" .. temporada else "")
	if lojas[nome] == nil then
		local ok, ds = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, nome)
		lojas[nome] = if ok then ds else false
	end
	return lojas[nome] or nil
end

local function tentar(fn: () -> ()): boolean
	for k = 1, 3 do
		local ok, erro = pcall(fn)
		if ok then
			return true
		elseif k == 3 then
			warn("[Recordes]", erro)
		end
		task.wait(k)
	end
	return false
end

-- nomes: jogadores pelo UserId; guildas e duplas registram o seu (Recordes.nomear)
local nomes: { [string]: string } = {}
local nomeador: { [string]: (id: string) -> string? } = {}
function Recordes.nomear(categoria: string, fn: (id: string) -> string?)
	nomeador[categoria] = fn
end
local function nomeDe(categoria: string, id: string): string
	local fn = nomeador[categoria]
	if fn then
		return fn(id) or "?"
	end
	if nomes[id] then
		return nomes[id]
	end
	local numero = tonumber(id)
	local player = if numero then Players:GetPlayerByUserId(numero) else nil
	if player then
		nomes[id] = player.DisplayName
	elseif numero then
		local ok, nome = pcall(Players.GetNameFromUserIdAsync, Players, numero)
		nomes[id] = if ok and nome then nome else "Atleta " .. id
	end
	return nomes[id] or "?"
end
Recordes.nomeDe = nomeDe

type Lista = { ate: number, linhas: { Linha } }
local listas: { [string]: Lista } = {}

local function gravar(categoria: string, chave: string, valor: number, soma: boolean)
	local config = Config.POR_ID[categoria]
	local inteiro = math.floor(valor)
	if inteiro <= 0 or (tonumber(chave) or 1) <= 0 then -- jogador de teste do Studio tem UserId negativo
		return
	end
	local escopos: { string | false } = { false }
	if config.temporada then
		table.insert(escopos, Config.temporada(os.time()))
	end
	for _, temporada in escopos do
		local ds = loja(categoria, temporada or nil)
		if ds then
			task.spawn(tentar, function()
				if soma then
					ds:IncrementAsync(chave, inteiro)
				else
					ds:UpdateAsync(chave, function(antigo: any)
						return if type(antigo) == "number" and antigo >= inteiro then nil else inteiro
					end)
				end
				listas[categoria .. (temporada or "")] = nil -- a próxima leitura já mostra
			end)
		end
	end
end

-- marca nova do jogador; devolve true se bateu o recorde pessoal
function Recordes.marcar(player: Player, categoria: string, valor: number): boolean
	local perfil = Dados.obter(player)
	if not perfil or not Config.POR_ID[categoria] or valor ~= valor or valor <= 0 then
		return false
	end
	gravar(categoria, tostring(player.UserId), valor, false) -- (a do mês pode ser nova mesmo sem recorde pessoal)
	if valor <= (perfil.recordes[categoria] or 0) then
		return false
	end
	perfil.recordes[categoria] = valor
	Dados.salvarEmBreve(player)
	return true
end

function Recordes.somar(player: Player, categoria: string, quantidade: number)
	local perfil = Dados.obter(player)
	if perfil and quantidade > 0 then
		perfil.recordes[categoria] = (perfil.recordes[categoria] or 0) + quantidade
		gravar(categoria, tostring(player.UserId), quantidade, true)
		Dados.salvarEmBreve(player)
	end
end

-- guildas e duplas: quem chama guarda o seu próprio total
function Recordes.somarGrupo(categoria: string, chave: string, quantidade: number)
	gravar(categoria, chave, quantidade, true)
end

-- os 10 primeiros. escopo: "geral", "temporada" ou "passada" (o mês que terminou)
function Recordes.top(categoria: string, escopo: string): { Linha }
	local config = Config.POR_ID[categoria]
	local temporada = if escopo == "temporada" then Config.temporada(os.time()) elseif escopo == "passada" then Config.temporada(os.time(), 1) else nil
	if temporada and not config.temporada then
		return {}
	end
	local chave = categoria .. (temporada or "")
	local pronta = listas[chave]
	if pronta and pronta.ate > os.clock() then
		return pronta.linhas
	end
	local nova: Lista = { ate = os.clock() + VALE_SEGUNDOS, linhas = if pronta then pronta.linhas else {} }
	listas[chave] = nova -- (quem pedir enquanto lê recebe a antiga)
	local ds = loja(categoria, temporada)
	if ds then
		local ok, paginas = pcall(ds.GetSortedAsync, ds, false, LINHAS)
		if ok then
			local linhas: { Linha } = {}
			for _, item in (paginas :: DataStorePages):GetCurrentPage() do
				table.insert(linhas, { id = item.key, nome = nomeDe(categoria, item.key), valor = item.value })
			end
			nova.linhas = linhas
			listas[chave] = nova
		else
			warn("[Recordes] não leu", chave, paginas)
		end
	end
	return nova.linhas
end

-- nota do desenvolvimento muscular: a média do tamanho de todos os músculos (100 = todos no tamanho do modelo)
function Recordes.desenvolvimento(perfil: Dados.Perfil): number
	local soma = 0
	for _, musculo in Musculos.LISTA do
		soma += Musculos.tamanho(musculo, perfil.xp[musculo] or 0)
	end
	return math.floor(soma / #Musculos.LISTA * 1000) / 10
end

-- contadores do perfil (provas feitas, vitórias...): desafios das bênçãos e da personalização olham para eles
local ouvintes: { (player: Player, id: string, total: number) -> () } = {}
function Recordes.aoContar(fn: (player: Player, id: string, total: number) -> ())
	table.insert(ouvintes, fn)
end
function Recordes.contar(player: Player, id: string, quantidade: number?)
	local perfil = Dados.obter(player)
	if perfil then
		local total = (perfil.contadores[id] or 0) + (quantidade or 1)
		perfil.contadores[id] = total
		for _, fn in ouvintes do
			task.spawn(fn, player, id, total)
		end
	end
end

function Recordes.iniciar()
	local ultimo: { [Player]: string } = {}
	-- força e desenvolvimento crescem com o treino: confere quem está jogando a cada 2 minutos e na saída
	local function conferir(player: Player)
		local perfil = Dados.obter(player)
		if not perfil then
			return
		end
		local forca = 0
		for _, musculo in Musculos.LISTA do
			forca += Musculos.forca(perfil.xp[musculo] or 0)
		end
		local corpo = Recordes.desenvolvimento(perfil)
		local agora = `{math.floor(forca)};{math.floor(corpo)}`
		if ultimo[player] ~= agora then
			ultimo[player] = agora
			Recordes.marcar(player, "Forca", math.floor(forca))
			Recordes.marcar(player, "Musculo", corpo)
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		conferir(player)
		ultimo[player] = nil
	end)
	Dados.aoCarregar(conferir)
	task.spawn(function()
		while true do
			task.wait(120)
			for _, player in Players:GetPlayers() do
				conferir(player)
				task.wait(1)
			end
		end
	end)
	Olimpo.registrar("recordes", {
		top = function(_player: Player, categoria: any, escopo: any)
			if not Config.POR_ID[categoria] or (escopo ~= "geral" and escopo ~= "temporada" and escopo ~= "passada") then
				return false, "Categoria inválida"
			end
			return true, Recordes.top(categoria, escopo)
		end,
		meus = function(player: Player)
			local perfil = Dados.obter(player)
			return perfil ~= nil, if perfil then perfil.recordes else nil
		end,
	})
end

-- recorde pessoal novo: avisa o jogador (e devolve se foi)
function Recordes.marcarEAvisar(player: Player, categoria: string, valor: number): boolean
	local novo = Recordes.marcar(player, categoria, valor)
	if novo then
		local c = Config.POR_ID[categoria]
		Economia.notificar(player, `Novo recorde pessoal: {math.floor(valor)} {c.unidade} em {c.nome}`, Color3.fromRGB(255, 206, 96))
	end
	return novo
end

return Recordes
