--!strict
-- TUTORIAL GUIADO no servidor (passos: src/shared/Tutorial.luau). Só olha o que o jogador fez de verdade (atributos do
-- treino, presente resgatado). Atributos: Tutorial = "passo;feito" (nil = não está fazendo) e TutorialObrigatorio.
-- RemoteEvent "TutorialAcao": "comecar" (refazer, sem prêmio), "sair" (só refazendo) e "pular" (passo parado há muito).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Tutorial"))
local Presentes = require(Shared:WaitForChild("Presentes"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Economia = require(script.Parent:WaitForChild("Economia"))

local acao = Instance.new("RemoteEvent")
acao.Name = "TutorialAcao"
acao.Parent = ReplicatedStorage

type Estado = { passo: number, feito: number, desde: number, livre: boolean, peso: number? }
local estados: { [Player]: Estado } = {}

local function publicar(player: Player)
	local e = estados[player]
	player:SetAttribute("Tutorial", if e then `{e.passo};{e.feito}` else nil)
	player:SetAttribute("TutorialObrigatorio", if e and not e.livre then true else nil)
end

local function avancar(player: Player)
	local e = estados[player]
	e.passo += 1
	e.feito, e.desde, e.peso = 0, os.clock(), nil
	if e.passo > #Config.PASSOS then
		estados[player] = nil
		local perfil = Dados.obter(player)
		if perfil and not perfil.tutorial then
			perfil.tutorial = true
			Economia.darDinheiro(player, Config.PREMIO)
			Dados.salvarEmBreve(player)
		end
		Economia.notificar(player, "Tutorial completo! Bom treino.", Color3.fromRGB(240, 200, 90))
	end
	publicar(player)
end

local function comecar(player: Player, livre: boolean)
	estados[player] = { passo = 1, feito = 0, desde = os.clock(), livre = livre }
	publicar(player)
end

local function conferir(player: Player, e: Estado)
	local personagem, perfil = player.Character, Dados.obter(player)
	if not personagem or not perfil or player:GetAttribute("Competindo") or player:GetAttribute("NoEvento") then
		return
	end
	local id = Config.PASSOS[e.passo].id
	local exercicio = personagem:GetAttribute("Exercicio")
	if id == "aparelho" then
		if exercicio and exercicio ~= "Corrida" then
			avancar(player)
		end
	elseif id == "peso" then
		-- o peso com que ele estava no aparelho mudou
		local peso = personagem:GetAttribute("Peso")
		if not exercicio or typeof(peso) ~= "number" then
			e.peso = nil
		elseif e.peso and e.peso ~= peso then
			avancar(player)
		else
			e.peso = peso
		end
	elseif id == "sair" then
		if not exercicio then
			avancar(player)
		end
	elseif id == "presente" and not Presentes.pode(perfil.presentes.dia, Presentes.dia(Workspace:GetServerTimeNow())) then
		avancar(player)
	end
end

-- falou com a recepcionista: no primeiro passo só avança (não abre a janela dela)
Economia.aoFalarRecepcao = function(player: Player): boolean
	local e = estados[player]
	if e and Config.PASSOS[e.passo].id == "recepcao" then
		avancar(player)
		return true
	end
	return e ~= nil and not e.livre
end

acao.OnServerEvent:Connect(function(player: Player, tipo: unknown)
	local e = estados[player]
	if tipo == "comecar" and not e and Dados.obter(player) then
		comecar(player, true)
		avancar(player) -- (ele já está falando com a recepcionista)
	elseif tipo == "sair" and e and e.livre then
		estados[player] = nil
		publicar(player)
	elseif tipo == "pular" and e and os.clock() - e.desde >= Config.PULAR then
		avancar(player)
	end
end)

local function aoEntrar(player: Player)
	player:GetAttributeChangedSignal("UltimaRep"):Connect(function()
		local e, rep = estados[player], player:GetAttribute("UltimaRep")
		local passo = e and Config.PASSOS[e.passo]
		if not passo or typeof(rep) ~= "string" then
			return
		end
		local corrida = string.match(rep, "^Corrida:") ~= nil
		if (passo.id == "repeticoes" and not corrida) or (passo.id == "esteira" and corrida) then
			e.feito += 1
			if e.feito >= (passo.meta or 1) then
				avancar(player)
			else
				publicar(player)
			end
		end
	end)
end

local Tutorial = {}

-- progresso carregado (main.server): quem nunca terminou começa
function Tutorial.carregou(player: Player)
	local perfil = Dados.obter(player)
	if perfil and not perfil.tutorial and not estados[player] then
		comecar(player, false)
	end
end

function Tutorial.iniciar()
	Players.PlayerAdded:Connect(aoEntrar)
	for _, player in Players:GetPlayers() do
		aoEntrar(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		estados[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			for player, e in table.clone(estados) do
				conferir(player, e)
			end
		end
	end)
end

return Tutorial
