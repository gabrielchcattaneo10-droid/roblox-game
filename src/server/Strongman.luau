--!strict
-- STRONGMAN no Estádio do Complexo Olímpico (as posições: src/shared/Complexo.luau): Pedra de Atlas (repetições), Escudo de Ares (sustentar), transporte da canga (metros) e
-- Coluna de Hércules (repetições). A carga é a mesma para todos em cada prova: CARGA_STRONGMAN da força do atleta
-- mais fraco. Cada prova dá pontos pela colocação; o recorde é o índice (carga x trabalho), que não depende de
-- quantos competiram.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Competicoes"))
local Pesos = require(Shared:WaitForChild("Pesos"))
local Complexo = require(Shared:WaitForChild("Complexo")) :: any
local TemposBarra = require(Shared:WaitForChild("TemposBarra"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Academia = require(script.Parent:WaitForChild("Academia"))
local Barra = require(script.Parent:WaitForChild("Barra"))
local Olimpo = require(script.Parent:WaitForChild("Olimpo"))
local Marchas = require(script.Parent:WaitForChild("Marchas"))
local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Salas = require(script.Parent:WaitForChild("Salas"))
local Competicoes = require(script.Parent:WaitForChild("Competicoes")) :: any

local Strongman = {}

local ESTADIO = Complexo.ESTADIO
local XS = ESTADIO.xs -- uma raia para cada atleta; cada prova tem a sua fileira (ESTADIO.zs)
local COLUNAS = { "Pedra", "Escudo", "Canga", "Coluna", "Pontos" }

type Atleta = any
local equilibrio: { [Player]: Atleta } = {}

function Strongman.chegada(k: number): CFrame
	return CFrame.new(XS[(k - 1) % #XS + 1], Complexo.Y, ESTADIO.espera)
end

function Strongman.montar()
	Salas.registrar("Strongman", (Workspace:FindFirstChild("Complexo") :: Instance):FindFirstChild("ArenaStrongman") :: Model)
	Olimpo.aoSinal("equilibrio", function(player: Player, lado: any)
		local a = equilibrio[player]
		if a and a.pede and (lado == 1 or lado == -1) then
			if lado == a.pede then
				a.folego = math.min(100, a.folego + 4)
			else
				a.folego -= 18
			end
			a.pede = nil
			Olimpo.enviar(player, "Prova", { t = "lado" })
		end
	end)
end

function Strongman.limpar(s: any)
	for _, m in s.modelos or {} do
		m:Destroy()
	end
	s.modelos = {}
end

local function forcaDe(a: Atleta, exercicio: string): number
	local perfil = Dados.obter(a.player)
	return Pesos.forca(exercicio, if perfil then perfil.xp else {})
end
local function cargaDe(s: any, exercicio: string): number
	local menor = math.huge
	for _, a in s.atletas do
		menor = math.min(menor, forcaDe(a, exercicio))
	end
	local c = Pesos.EXERCICIOS[exercicio]
	return math.max(c.minimo, math.floor(menor * Config.CARGA_STRONGMAN / c.passo) * c.passo)
end

local function atualizar(s: any)
	for _, a in s.atletas do
		a.celulas = {}
		for k = 1, 4 do
			a.celulas[k] = a.textos[k] or "-"
		end
		a.celulas[5] = tostring(a.pontos)
	end
	Competicoes.placar(s, COLUNAS)
end

-- pontos da prova: 1º leva N, 2º N-1... (empate: quem chegou primeiro ao resultado); sem trabalho, zero
local function pontuar(s: any, k: number, unidade: string)
	local lista = table.clone(s.atletas)
	table.sort(lista, function(x: Atleta, y: Atleta)
		if x.trabalho ~= y.trabalho then
			return x.trabalho > y.trabalho
		end
		return x.quando < y.quando
	end)
	for pos, a in lista do
		a.pontos += if a.trabalho > 0 then #lista - pos + 1 else 0
		a.textos[k] = `{math.floor(a.trabalho * 10) / 10}{unidade}`
	end
	atualizar(s)
	task.wait(4)
end

local function contagem(s: any, titulo: string, sub: string)
	Competicoes.fase(s, titulo, sub, 6)
	task.wait(3)
	Competicoes.contagem(s, "JÁ!")
end

local function montar(s: any, exercicio: string, kg: number, clique: (Atleta) -> ())
	for _, a in s.atletas do
		a.trabalho, a.quando = 0, 0
		local estacao = Academia.montarProva(exercicio, `Prova{exercicio}{s.sala}_{a.raia}`, XS[a.raia], ESTADIO.zs[exercicio], Complexo.Y - Pecas.CHAO + s.desloca.Y)
		table.insert(s.modelos, (estacao.prompt.Parent :: Instance).Parent :: Model)
		estacao.prova = function()
			clique(a)
		end
		a.estacao = estacao
	end
	task.wait(0.5)
	for _, a in table.clone(s.atletas) do
		Barra.entrarProva(a.player, a.estacao, kg)
	end
	task.wait(TemposBarra[exercicio].PRONTO)
end
local function desmontar(s: any)
	for _, a in table.clone(s.atletas) do
		Barra.sairDe(a.player)
	end
	task.wait(0.4)
	Strongman.limpar(s)
end

-- repetições em TEMPO_REPS segundos: a repetição só conta se TERMINAR dentro do tempo
local function repeticoes(s: any, k: number, exercicio: string, nome: string)
	local kg = cargaDe(s, exercicio)
	local valendo, fim = false, 0
	local rng = Random.new()
	for _, a in s.atletas do
		a.proxima = 0
	end
	local function repetir(a: Atleta)
		if not valendo then
			return
		end
		local dura = Barra.repProva(a.player)
		if dura then
			local acaba = os.clock() + dura
			if acaba <= fim then
				task.delay(dura, function()
					if a.estacao and Competicoes.tem(s, a) then
						a.trabalho += 1
						a.quando = acaba
						Olimpo.enviar(a.player, "Prova", { t = "resultado", ok = true, texto = if a.trabalho == 1 then "1 repetição" else `{a.trabalho} repetições` })
					end
				end)
			end
		end
	end
	montar(s, exercicio, kg, repetir)
	contagem(s, `{nome}: {kg} kg`, `Clique para cada repetição ({Config.TEMPO_REPS} s)`)
	fim = os.clock() + Config.TEMPO_REPS
	valendo = true
	Competicoes.fase(s, `{nome}: {kg} kg`, "Repetições!", Config.TEMPO_REPS)
	while os.clock() < fim + 0.2 and #s.atletas > 0 do
		task.wait(0.1)
		-- os rivais: respiram um pouco entre uma repetição e outra, cada vez mais
		for _, a in s.atletas do
			if a.bot and os.clock() >= (a.proxima or 0) then
				local antes = a.player:GetAttribute("UltimaRep")
				repetir(a)
				if a.player:GetAttribute("UltimaRep") ~= antes then
					local lento = Pesos.dificuldade(kg / forcaDe(a, exercicio))
					local cansado = 1 + a.trabalho * 0.12
					a.proxima = os.clock() + TemposBarra[exercicio].REPETICAO * lento + rng:NextNumber(a.bot.pausa[1], a.bot.pausa[2]) * a.player.rival.ritmo * cansado
				end
			end
		end
	end
	valendo = false
	for _, a in s.atletas do
		a.indice += a.trabalho * kg / 10
	end
	desmontar(s)
	pontuar(s, k, "x")
end

-- sustentar o escudo de braços esticados: o fôlego desce mais rápido quanto mais tempo; de vez em quando o escudo
-- pende para um lado e é preciso corrigir
local function sustentar(s: any, k: number)
	local kg = cargaDe(s, "EscudoAres")
	montar(s, "EscudoAres", kg, function() end)
	contagem(s, `Escudo de Ares: {kg} kg`, "Sustente! Corrija o lado que ele pender (A / D)")
	Competicoes.fase(s, `Escudo de Ares: {kg} kg`, "Sustente!", Config.TEMPO_ESCUDO)
	local inicio = os.clock()
	local rng = Random.new()
	for _, a in s.atletas do
		a.folego, a.pede, a.pedeAte = 100, nil, 0
		a.proximo = inicio + rng:NextNumber(1.5, 3)
		a.dificil = kg / forcaDe(a, "EscudoAres")
		equilibrio[a.player] = a
		if a.player.Character then
			a.player.Character:SetAttribute("Sustenta", true)
		end
	end
	local ultimo = inicio
	repeat
		task.wait(0.1)
		local agora = os.clock()
		local dt = agora - ultimo
		ultimo = agora
		local vivos = 0
		for _, a in s.atletas do
			if a.folego > 0 then
				a.folego -= dt * (2 + 3 * a.dificil) * (0.6 + (agora - inicio) / 30)
				if a.pede and agora > a.pedeAte then
					a.pede = nil
					a.folego -= 18
					Olimpo.enviar(a.player, "Prova", { t = "lado" })
				elseif not a.pede and agora > a.proximo then
					if a.bot then -- o rival corrige na hora, ou deixa pender (e isso custa caro)
						a.folego += if rng:NextNumber() < a.bot.erro * 1.5 then -18 else 3
						a.proximo = agora + rng:NextNumber(2, 3.6)
						continue
					end
					a.pede = if rng:NextNumber() < 0.5 then -1 else 1
					a.pedeAte = agora + 1.3 + math.min(a.player:GetNetworkPing() * 2, 0.35)
					a.proximo = agora + rng:NextNumber(2, 3.6)
					Olimpo.enviar(a.player, "Prova", { t = "lado", lado = a.pede })
				end
				a.trabalho = agora - inicio
				a.quando = agora
				a.player:SetAttribute("ProvaFolego", math.max(0, math.floor(a.folego)))
				if a.folego <= 0 then
					Olimpo.enviar(a.player, "Prova", { t = "resultado", ok = true, texto = `{math.floor(a.trabalho * 10) / 10} segundos` })
					if a.player.Character then
						a.player.Character:SetAttribute("Sustenta", nil)
					end
				else
					vivos += 1
				end
			end
		end
	until vivos == 0 or os.clock() - inicio >= Config.TEMPO_ESCUDO or #s.atletas == 0
	for _, a in s.atletas do
		a.player:SetAttribute("ProvaFolego", nil)
		if a.player.Character then
			a.player.Character:SetAttribute("Sustenta", nil)
		end
		a.indice += a.trabalho * kg / 20
	end
	for _, a in s.atletas do
		equilibrio[a.player] = nil
	end
	desmontar(s)
	pontuar(s, k, "s")
end

local function transporte(s: any, k: number)
	local menor = math.huge
	for _, a in s.atletas do
		menor = math.min(menor, forcaDe(a, "ColunaHercules"))
	end
	local kg = math.max(20, math.floor(menor * Config.CARGA_STRONGMAN / 10) * 10)
	for _, a in s.atletas do
		-- a mesma carga pesa menos para o mais forte: o passo dele custa menos fôlego
		local custo = 2.5 + 6 * kg / forcaDe(a, "ColunaHercules")
		Marchas.comecar(a.player, "pista", s.sala * 100 + a.raia, { { nome = "Pista dos heróis", ate = 400, custo = custo, recua = 0, folego = 14 } }, "canga")
		a.trabalho, a.quando = 0, 0
	end
	contagem(s, `Canga: {kg} kg`, "Alterne esquerda e direita (A / D). Sem pressa!")
	Competicoes.fase(s, `Canga: {kg} kg`, "Carregue!", Config.TEMPO_TRANSPORTE)
	for _, a in s.atletas do
		Marchas.valer(a.player, true)
		if a.bot then
			Marchas.piloto(a.player, a.bot, a.player.rival.ritmo)
		end
	end
	local fim = os.clock() + Config.TEMPO_TRANSPORTE
	while os.clock() < fim and #s.atletas > 0 do
		task.wait(0.1)
	end
	for _, a in table.clone(s.atletas) do
		local e = Marchas.estado(a.player)
		a.trabalho = if e then math.floor(e.dist * 10) / 10 else 0
		a.quando = if e then e.ultimo else 0
		a.indice += a.trabalho * kg / 40
		Marchas.parar(a.player)
		Competicoes.levar(a.player, Strongman.chegada(a.raia) + s.desloca)
	end
	pontuar(s, k, "m")
end

function Strongman.rodar(s: any): { string }
	s.modelos = {}
	s.aoSair = function(a: Atleta)
		equilibrio[a.player] = nil
		Marchas.parar(a.player)
	end
	for k, a in s.atletas do
		a.raia, a.pontos, a.indice, a.textos = k, 0, 0, {}
	end
	atualizar(s)
	local etapas = {
		function() repeticoes(s, 1, "PedraAtlas", "Pedra de Atlas") end,
		function() sustentar(s, 2) end,
		function() transporte(s, 3) end,
		function() repeticoes(s, 4, "ColunaHercules", "Coluna de Hércules") end,
	}
	for _, etapa in etapas do
		if #s.atletas > 0 then
			etapa()
		end
	end
	-- vence quem somou mais pontos; empate: o índice. A marca (recorde) é o índice.
	table.sort(s.atletas, function(x: Atleta, y: Atleta)
		if x.pontos ~= y.pontos then
			return x.pontos > y.pontos
		end
		return x.indice > y.indice
	end)
	for pos, a in s.atletas do
		a.posicao = pos
		a.marca = math.floor(a.indice)
	end
	return COLUNAS
end

return Strongman
