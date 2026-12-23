--!strict
-- POWERLIFTING na Palestra do Complexo Olímpico (uma fileira por levantamento: src/shared/Complexo.luau): agachamento, supino e terra, três tentativas em cada.
-- O servidor dá as ordens do juiz e mede o clique; a barra só sobe se a força de verdade do atleta permite
-- (Pesos.forca) e a tentativa só vale com duas luzes brancas (src/shared/Competicoes.luau).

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
local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Competicoes = require(script.Parent:WaitForChild("Competicoes")) :: any

local Powerlifting = {}

local PALESTRA = Complexo.PALESTRA
local XS = PALESTRA.xs -- uma raia para cada atleta
local COLUNAS = { "Agach.", "Supino", "Terra", "Total" }

type Atleta = any
local modelos: { Model } = {}
local porPlayer: { [Player]: Atleta } = {}

function Powerlifting.chegada(k: number): CFrame
	return CFrame.new(XS[(k - 1) % #XS + 1], Complexo.Y, PALESTRA.preparo) -- a área de preparo
end

function Powerlifting.montar(pai: Instance)
	Competicoes.placa(pai, "Powerlifting", CFrame.new(233, Complexo.Y, 421)) -- na praça, ao lado da entrada da Palestra
	Olimpo.registrar("powerlifting", {
		carga = function(player: Player, kg: any)
			local a = porPlayer[player]
			if not a or not a.escolhendo or typeof(kg) ~= "number" then
				return false, "Fora da hora"
			end
			a.kg = math.clamp(math.floor(kg / 5 + 0.5) * 5, a.minimo, a.maximo)
			Barra.pesoProva(player, a.kg)
			return true, a.kg
		end,
		confirmar = function(player: Player)
			local a = porPlayer[player]
			if not a or not a.escolhendo then
				return false, "Fora da hora"
			end
			a.confirmou = true
			return true, a.kg
		end,
	})
end

local function limparModelos()
	for _, m in modelos do
		m:Destroy()
	end
	table.clear(modelos)
end
function Powerlifting.limpar()
	limparModelos()
	table.clear(porPlayer)
end

-- espera a ordem k: o clique antes da hora ou tarde demais é luz vermelha
local function ordem(s: any, a: Atleta, k: number, texto: string, espera: number): boolean
	a.adiantado, a.clique = false, nil
	a.aberta = nil
	task.wait(espera)
	if not Competicoes.tem(s, a) then
		return false
	end
	local adiantado = a.adiantado
	a.aberta = os.clock()
	Olimpo.enviar(a.player, "Prova", { t = "ordem", texto = texto })
	-- a ordem leva um tempo para chegar e o clique outro para voltar
	local limite = Config.REACAO + math.min(a.player:GetNetworkPing() * 2, 0.35)
	repeat
		task.wait()
	until a.clique or os.clock() - a.aberta > limite or not Competicoes.tem(s, a)
	a.aberta = nil
	local certa = a.clique ~= nil and not adiantado
	Olimpo.enviar(a.player, "Prova", { t = "luz", k = k, certa = certa, adiantado = adiantado })
	return certa
end

local function tentativa(s: any, a: Atleta, lev: any)
	local player: Player = a.player
	local tempos = TemposBarra[lev.exercicio]
	local relacao = a.kg / a.forca
	local lento = Pesos.dificuldade(relacao)
	Olimpo.enviar(player, "Prova", { t = "luzes" }) -- apaga as três
	local luzes = 0
	if ordem(s, a, 1, lev.ordens[1], a.sorteio:NextNumber(1.2, 2.8)) then
		luzes += 1
	end
	if not Competicoes.tem(s, a) then
		return
	end
	local texto
	if relacao > Config.LIMITE_LUZES[3] then
		Barra.falhaProva(player)
		task.wait(2.6)
		texto = "A barra não subiu"
		luzes = 0
	else
		local dura = Barra.repProva(player)
		if not dura then -- (ainda tirando a barra do suporte: espera e tenta de novo)
			task.wait(0.6)
			dura = Barra.repProva(player) or tempos.REPETICAO * lento
		end
		local inicio = os.clock()
		local meio = (tempos.DESCER + tempos.EMBAIXO) * lento
		if ordem(s, a, 2, lev.ordens[2], meio) then
			luzes += 1
		end
		if ordem(s, a, 3, lev.ordens[3], math.max(0.3, (dura :: number) - (os.clock() - inicio)) + a.sorteio:NextNumber(0.15, 0.6)) then
			luzes += 1
		end
	end
	if not Competicoes.tem(s, a) then
		return
	end
	local valeu = Config.valida(luzes, relacao)
	if valeu then
		a.melhores[lev.exercicio] = math.max(a.melhores[lev.exercicio] or 0, a.kg)
		texto = `Válida: {a.kg} kg`
	else
		a.erros += 1
		texto = texto or (if luzes < 2 then "Nula: faltaram luzes brancas" else "Nula: acima da sua força, só com três luzes")
	end
	a.acertou = valeu
	Olimpo.enviar(player, "Prova", { t = "resultado", ok = valeu, texto = texto })
end

local function celulas(a: Atleta)
	local total = 0
	local completo = true
	a.celulas = {}
	for k, lev in Config.LEVANTAMENTOS do
		local kg = a.melhores[lev.exercicio]
		a.celulas[k] = if kg then tostring(kg) else "-"
		total += kg or 0
		completo = completo and kg ~= nil
	end
	a.celulas[4] = tostring(total)
	a.marca = if completo then total else 0
end

function Powerlifting.rodar(s: any): { string }
	for k, a in s.atletas do
		a.raia = k
		a.melhores = {}
		a.erros = 0
		a.sorteio = Random.new()
		porPlayer[a.player] = a
		celulas(a)
	end
	Competicoes.placar(s, COLUNAS)
	for i, lev in Config.LEVANTAMENTOS do
		-- os aparelhos deste levantamento, um por raia
		for _, a in s.atletas do
			local estacao = Academia.montarProva(lev.exercicio, `Prova{lev.exercicio}{a.raia}`, XS[a.raia], PALESTRA.zs[lev.exercicio], Complexo.Y - Pecas.CHAO)
			table.insert(modelos, (estacao.prompt.Parent :: Instance).Parent :: Model)
			estacao.prova = function()
				if a.aberta then
					a.clique = a.clique or os.clock()
				else
					a.adiantado = true
				end
			end
			a.estacao = estacao
			local perfil = Dados.obter(a.player)
			a.forca = Pesos.forca(lev.exercicio, if perfil then perfil.xp else {})
			a.passo = Config.passoCarga(a.forca)
			a.minimo = 20
			-- teto só para a barra não passar do que dá para montar; quem decide se sobe é a força
			a.maximo = math.max(20, math.floor(a.forca * 1.3 / 5) * 5)
			a.kg = math.clamp(math.floor(a.forca * 0.8 / 5) * 5, a.minimo, a.maximo)
			a.acertou = nil
		end
		task.wait(0.5) -- os aparelhos chegam nas telas
		for _, a in table.clone(s.atletas) do
			Barra.entrarProva(a.player, a.estacao, a.kg)
			a.entrou = os.clock()
		end
		for n = 1, Config.TENTATIVAS do
			if #s.atletas == 0 then
				return COLUNAS
			end
			local ate = Workspace:GetServerTimeNow() + Config.ESCOLHA
			for _, a in s.atletas do
				if n > 1 then
					a.minimo = a.kg -- a carga não baixa
					if a.acertou then
						a.kg = math.min(a.maximo, a.kg + a.passo * 2)
						Barra.pesoProva(a.player, a.kg)
					end
				end
				a.escolhendo, a.confirmou = true, false
				Olimpo.enviar(a.player, "Prova", { t = "fase", titulo = `{lev.nome}: {n}ª tentativa`, sub = "Escolha a carga", ate = ate, prova = "Powerlifting" })
				Olimpo.enviar(a.player, "Prova", { t = "carga", kg = a.kg, minimo = a.minimo, maximo = a.maximo, passo = a.passo, forca = math.floor(a.forca) })
			end
			repeat
				task.wait(0.2)
				local todos = true
				for _, a in s.atletas do
					todos = todos and a.confirmou
				end
			until todos or Workspace:GetServerTimeNow() >= ate or #s.atletas == 0
			local faltam = 0
			for _, a in table.clone(s.atletas) do
				a.escolhendo = false
				-- quem acabou de entrar ainda está tirando a barra do suporte
				local resta = TemposBarra[lev.exercicio].PRONTO - (os.clock() - a.entrou)
				Olimpo.enviar(a.player, "Prova", { t = "fase", titulo = `{lev.nome}: {a.kg} kg`, sub = "Espere a ordem do juiz e clique", prova = "Powerlifting" })
				faltam += 1
				task.spawn(function()
					task.wait(math.max(resta, 0))
					local ok, erro = pcall(tentativa, s, a, lev)
					if not ok then
						warn("[Powerlifting]", erro)
					end
					faltam -= 1
				end)
			end
			local limite = os.clock() + 60
			repeat
				task.wait(0.1)
			until faltam <= 0 or os.clock() > limite
			for _, a in s.atletas do
				celulas(a)
			end
			Competicoes.placar(s, COLUNAS)
			task.wait(2.5)
			-- quem falhou recomeça a pose do aparelho
			for _, a in table.clone(s.atletas) do
				if a.acertou == false and n < Config.TENTATIVAS then
					Barra.entrarProva(a.player, a.estacao, a.kg)
					a.entrou = os.clock()
				end
			end
		end
		for _, a in table.clone(s.atletas) do
			Barra.sairDe(a.player)
			if i < #Config.LEVANTAMENTOS then
				Competicoes.levar(a.player, Powerlifting.chegada(a.raia))
			end
		end
		task.wait(0.4)
		limparModelos()
	end
	-- empate no total: menos tentativas erradas
	Competicoes.classificar(s.atletas, function(x: Atleta, y: Atleta)
		return x.erros < y.erros
	end)
	return COLUNAS
end

return Powerlifting
