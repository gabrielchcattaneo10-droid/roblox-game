--!strict
-- ESCOLHA DA VERSÃO nas estações do Complexo dos Heróis (src/shared/Estagios.luau). O E na estação livre abre a escolha
-- na tela dele (src/client/EstagiosTela.luau); o pedido volta para cá e só vale se a versão está aberta para a força
-- dele, ele está perto e a estação continua livre. Quem está treinando nunca é interrompido: a estação ocupada não
-- mostra o E e recusa qualquer troca (a ocupação é de Barra.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Estagios = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Estagios"))
local Pesos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pesos"))
local Academia = require(script.Parent:WaitForChild("Academia"))
local Barra = require(script.Parent:WaitForChild("Barra"))
local Dados = require(script.Parent:WaitForChild("Dados"))

local Familias = {}

local DISTANCIA = 12 -- a mesma do treino (main.server)
local ultimo: { [Player]: number } = {}

-- as amostras das doze versões para a tela (ReplicatedStorage.Estagios, "<exercicio><n>"): o mesmo desenho da estação
local function amostras()
	local pasta = Instance.new("Folder")
	pasta.Name = "Estagios"
	for _, exercicio in Estagios.ORDEM do
		local e = Academia.montarProva(exercicio, "Amostra" .. exercicio, 0, 0, 1400)
		if exercicio == "PedraAtlas" then
			e.barra:WaitForChild("Rocha", 15) -- a malha chega depois
		end
		for n, estagio in Estagios.FAMILIAS[exercicio].estagios do
			e.estagio = n
			e.barra:SetAttribute("Estagio", n)
			Academia.mostrarPeso(e, estagio.minimo)
			local copia = e.barra:Clone()
			copia.Name = exercicio .. n
			for _, s in copia:GetDescendants() do
				if s:IsA("Weld") then
					s:Destroy()
				elseif s:IsA("BasePart") then
					s.Anchored = true
				end
			end
			copia.Parent = pasta
		end
		local modelo = e.prompt.Parent and e.prompt.Parent.Parent
		if modelo then
			modelo:Destroy()
		end
	end
	pasta.Parent = ReplicatedStorage
end

-- liga as estações das famílias; "treinar" é o de main.server. Devolve quem abre a escolha (true = era com ele)
function Familias.ligar(estacoes: { Academia.Estacao }, treinar: (Player, Academia.Estacao) -> ()): (Player, Academia.Estacao) -> boolean
	local evento = Instance.new("RemoteEvent")
	evento.Name = "Estagio"
	evento.Parent = ReplicatedStorage
	local daFamilia: { [string]: Academia.Estacao } = {}
	for _, e in estacoes do
		if Estagios.FAMILIAS[e.exercicio] then
			daFamilia[e.exercicio] = e
		end
	end
	task.spawn(amostras)

	evento.OnServerEvent:Connect(function(player: Player, exercicio: unknown, n: unknown)
		local agora = os.clock()
		if typeof(exercicio) ~= "string" or typeof(n) ~= "number" or agora - (ultimo[player] or 0) < 0.3 then
			return
		end
		ultimo[player] = agora
		local e = daFamilia[exercicio]
		local perfil = Dados.obter(player)
		local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not e or not perfil or not raiz or not Estagios.FAMILIAS[exercicio].estagios[n] or Barra.estaNoAparelho(player) then
			return
		end
		if (raiz.Position - (e.prompt.Parent :: BasePart).Position).Magnitude > DISTANCIA then
			Barra.avisar(player, "Chegue mais perto da estação")
		elseif not Barra.livre(e.apoio :: BasePart) then
			Barra.avisar(player, "Outro atleta está usando esta estação")
		elseif not Estagios.aberto(exercicio, n, Pesos.forca(exercicio, perfil.xp)) then
			Barra.avisar(player, "Você ainda não abriu esta versão")
		else
			local antes = e.estagio or 1
			e.estagio = n
			e.barra:SetAttribute("Estagio", n)
			treinar(player, e)
			if Barra.livre(e.apoio :: BasePart) then -- não entrou (está numa prova, com halteres na mão...)
				Academia.vestir(e, antes)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		ultimo[player] = nil
	end)

	return function(player: Player, e: Academia.Estacao): boolean
		if daFamilia[e.exercicio] ~= e then
			return false
		end
		if Barra.livre(e.apoio :: BasePart) then
			evento:FireClient(player, e.exercicio)
		end
		return true
	end
end

return Familias
