--!strict
-- HALTERES DO RACK: o jogador passa o mouse num par (aparece o peso), segura o clique e pega (a tela manda
-- PegarHalter). Ele fica parado na frente do rack enquanto a animação tira os halteres, depois sai andando
-- com eles na mão (mais devagar se forem pesados para ele) para onde quiser. Se forem mais pesados que a
-- força dele, ele tenta, os halteres não saem do lugar e aparece "muito pesado".
-- Perto do banco ajustável ele escolhe o exercício (UsarBanco): o encosto inclina e o exercício começa com
-- os halteres que estão na mão (src/server/Barra.luau). Para devolver: volta ao rack e aperta E.
-- Atributos do personagem que a tela lê: ParHalter (nome do par na mão), ParTentado (par que ele está tentando
-- tirar) e Exercicio (PegarHalter / TentarHalter enquanto pega).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pesos = require(Shared:WaitForChild("Pesos"))
local TemposBarra = require(Shared:WaitForChild("TemposBarra"))
local Musculos = require(Shared:WaitForChild("Musculos"))
local Academia = require(script.Parent:WaitForChild("Academia"))
local Barra = require(script.Parent:WaitForChild("Barra"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Efeitos = require(script.Parent:WaitForChild("Efeitos"))

local LONGE = 1.9 -- do meio do par até a raiz de quem pega (escala 1)
local DISTANCIA_RACK = 10 -- até o par, para poder pegar
local DISTANCIA_BANCO = 8
local VELOCIDADE = 16 -- andar normal do Roblox
local CORRER = 1.6 -- vezes a velocidade de andar (src/client/correr.client.luau)
-- exercícios do banco ajustável e o ângulo do encosto de cada um
local BANCO: { [string]: number } = { RoscaDireta = 90, SupinoHalteres = 0, SupinoInclinado = 35 }

local segurando: { [Player]: Model } = {}
local dono: { [Model]: Player } = {} -- par -> quem está pegando ou carregando
local pegando: { [Player]: boolean } = {}

local eventoPegar = Instance.new("RemoteEvent")
eventoPegar.Name = "PegarHalter"
eventoPegar.Parent = ReplicatedStorage
local eventoBanco = Instance.new("RemoteEvent")
eventoBanco.Name = "UsarBanco"
eventoBanco.Parent = ReplicatedStorage
-- ROSCA LIVRE: com os halteres na mão, em qualquer lugar, cada clique é uma rosca direta (a tela manda)
local eventoRosca = Instance.new("RemoteEvent")
eventoRosca.Name = "RoscaLivre"
eventoRosca.Parent = ReplicatedStorage
-- CORRER: a tela diz se ele quer correr; vale fora das provas
local eventoCorrer = Instance.new("RemoteEvent")
eventoCorrer.Name = "Correr"
eventoCorrer.Parent = ReplicatedStorage
local correndo: { [Player]: boolean } = {}
local REPETICAO_LIVRE = 1.3 -- s de uma rosca (a mesma animação da tela)

local Halteres = {}
-- main.server: conta a repetição (força, estamina, missões); o servidor já marcou a Dificuldade
Halteres.aoRosca = nil :: ((player: Player) -> ())?
local ultimaRosca: { [Player]: number } = {}

local function academia(): Instance?
	return Workspace:FindFirstChild("Academia")
end

-- o par na mão pode ser usado em qualquer exercício do banco: o limite para pegar é o mais forte deles
local function forcaMaxima(player: Player): number
	local perfil = Dados.obter(player)
	local maior = 0
	for exercicio in BANCO do
		maior = math.max(maior, Pesos.forca(exercicio, if perfil then perfil.xp else {}))
	end
	return maior
end

-- com halter pesado para ele, anda mais devagar: perto da força dele só uns passinhos (1/4 da velocidade)
function Halteres.ajustarVelocidade(player: Player)
	local personagem = player.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local par = segurando[player]
	local relacao = if par then (par:GetAttribute("Kg") :: number) / forcaMaxima(player) else 0
	-- (no evento quem manda na velocidade é o evento)
	if player:GetAttribute("NoEvento") then
		return
	end
	local corrida = if correndo[player] and not player:GetAttribute("Competindo") then CORRER else 1
	humanoid.WalkSpeed = VELOCIDADE * corrida * math.clamp(1.15 - 0.9 * relacao, 0.25, 1) * (1 + Efeitos.bencao(player, "velocidade") / 100) -- (bênção de Hermes)
end

-- devolve tudo que é dele (sem animação): os halteres voltam para o lugar no rack em cada tela
local function soltar(player: Player)
	segurando[player] = nil
	for par, quem in dono do
		if quem == player then
			dono[par] = nil
		end
	end
	local personagem = player.Character
	if personagem then
		personagem:SetAttribute("ParHalter", nil)
	end
	Halteres.ajustarVelocidade(player)
end

local function meioDoPar(par: Model): Vector3?
	local d, e = par:FindFirstChild("Direito"), par:FindFirstChild("Esquerdo")
	if d and d:IsA("BasePart") and e and e:IsA("BasePart") then
		return (d.Position + e.Position) / 2 -- no servidor os halteres nunca saem do lugar (só a tela mexe)
	end
	return nil
end

eventoPegar.OnServerEvent:Connect(function(player: Player, par: unknown)
	local lugar = academia()
	local rack = lugar and lugar:FindFirstChild("RackHalteres")
	local pares = rack and rack:FindFirstChild("Pares")
	if typeof(par) ~= "Instance" or not pares or par.Parent ~= pares or not par:IsA("Model") then
		return
	end
	if segurando[player] or pegando[player] or dono[par] or Barra.estaNoAparelho(player) or player:GetAttribute("Competindo") then
		return
	end
	local personagem = player.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
	local meio = meioDoPar(par)
	local kg = par:GetAttribute("Kg")
	if not personagem or not humanoid or not raiz or humanoid.Health <= 0 or not meio or typeof(kg) ~= "number" then
		return
	end
	if (raiz.Position - meio).Magnitude > DISTANCIA_RACK then
		return
	end
	local pesado = kg > forcaMaxima(player)
	local exercicio = if pesado then "TentarHalter" else "PegarHalter"
	pegando[player] = true
	if not pesado then
		dono[par] = player
	end
	-- parado de pé na frente do par, olhando para ele
	local frente = par:GetAttribute("Frente") :: Vector3
	raiz.Anchored = true
	personagem:PivotTo(Barra.dePe(personagem, humanoid, raiz, meio + frente * LONGE * personagem:GetScale(), -frente, { personagem, par }))
	personagem:SetAttribute("SairPara", nil) -- senão, ao fim do pegar, a tela o leva para onde saiu do último aparelho
	personagem:SetAttribute(if pesado then "ParTentado" else "ParHalter", par.Name)
	personagem:SetAttribute("Exercicio", exercicio)
	local tempos = TemposBarra[exercicio]
	if pesado then
		task.delay(tempos.PEGAR + tempos.SEGURAR, Barra.avisar, player, `{kg} kg: muito pesado!`)
	end
	task.delay(tempos.PRONTO, function()
		pegando[player] = nil
		if player.Character ~= personagem then
			return -- morreu ou trocou de personagem no meio (soltar já devolveu)
		end
		raiz.Anchored = false
		personagem:SetAttribute("Exercicio", nil)
		personagem:SetAttribute("ParTentado", nil)
		if not pesado and dono[par] == player then
			segurando[player] = par
			Halteres.ajustarVelocidade(player)
			Barra.avisar(player, "Clique para fazer rosca direta")
		end
	end)
end)

-- E no rack: guarda os halteres
local function aoGuardar(player: Player)
	if segurando[player] and not Barra.estaNoAparelho(player) then
		soltar(player)
	end
end

-- o banco ajustável mais perto de "pos" (há vários: BancoAjustavel, BancoAjustavel2, ...)
local function bancoMaisPerto(pos: Vector3): Model?
	local lugar = academia()
	local melhor, distancia = nil, math.huge
	for _, filho in (if lugar then lugar:GetChildren() else {}) do
		local assento = filho:FindFirstChild("Assento")
		if filho:IsA("Model") and string.sub(filho.Name, 1, 14) == "BancoAjustavel" and assento and assento:IsA("BasePart") then
			local d = (assento.Position - pos).Magnitude
			if d < distancia then
				melhor, distancia = filho, d
			end
		end
	end
	return melhor
end

eventoBanco.OnServerEvent:Connect(function(player: Player, exercicio: unknown)
	local par = segurando[player]
	local personagem = player.Character
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
	local banco = raiz and bancoMaisPerto(raiz.Position)
	local assento = banco and banco:FindFirstChild("Assento")
	local ancora = banco and banco:FindFirstChild("PontoDeTreino")
	local prompt = ancora and ancora:FindFirstChildOfClass("ProximityPrompt")
	if typeof(exercicio) ~= "string" or not BANCO[exercicio] or not par or not banco or not raiz then
		return
	end
	if not assento or not assento:IsA("BasePart") or not prompt or Barra.estaNoAparelho(player) then
		return
	end
	if (raiz.Position - assento.Position).Magnitude > DISTANCIA_BANCO then
		return
	end
	local kg = par:GetAttribute("Kg") :: number
	local perfil = Dados.obter(player)
	if kg > Pesos.forca(exercicio, if perfil then perfil.xp else {}) then
		Barra.avisar(player, `{kg} kg é muito pesado para {Musculos.EXERCICIOS[exercicio].nome}`)
		return
	end
	if not Barra.livre(assento) then
		Barra.avisar(player, "O banco está ocupado")
		return
	end
	Academia.inclinarBanco(banco :: Model, BANCO[exercicio], 0.4)
	Barra.usar(player, {
		exercicio = exercicio,
		prompt = prompt,
		barra = par:FindFirstChild("Direito") :: BasePart,
		apoio = assento,
		sentado = true,
		inclinacao = BANCO[exercicio],
		kgFixo = kg,
	})
end)

local function ligarRack()
	local lugar = academia()
	local rack = lugar and lugar:FindFirstChild("RackHalteres")
	local guardar = rack and rack:FindFirstChild("Guardar", true)
	if guardar and guardar:IsA("ProximityPrompt") then
		guardar.Triggered:Connect(aoGuardar)
	end
end
ligarRack()

local function aoEntrar(player: Player)
	player.DevEnableMouseLock = false -- (a trava de câmera da Roblox usa o mesmo Shift do correr)
	player.CharacterRemoving:Connect(function()
		soltar(player)
	end)
	-- entrou ou saiu de prova correndo: volta para a velocidade certa
	for _, atributo in { "Competindo", "NoEvento" } do
		player:GetAttributeChangedSignal(atributo):Connect(function()
			Halteres.ajustarVelocidade(player)
		end)
	end
end
Players.PlayerAdded:Connect(aoEntrar)
for _, player in Players:GetPlayers() do
	aoEntrar(player)
end
Players.PlayerRemoving:Connect(function(player: Player)
	soltar(player)
	pegando[player] = nil
	ultimaRosca[player] = nil
	correndo[player] = nil
end)

eventoCorrer.OnServerEvent:Connect(function(player: Player, quer: unknown)
	correndo[player] = quer == true or nil
	Halteres.ajustarVelocidade(player)
end)

eventoRosca.OnServerEvent:Connect(function(player: Player)
	local par = segurando[player]
	local personagem = player.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local agora = os.clock()
	if not par or not personagem or not humanoid or humanoid.Health <= 0 or pegando[player] or Barra.estaNoAparelho(player)
		or agora - (ultimaRosca[player] or 0) < REPETICAO_LIVRE - 0.1 then
		return
	end
	ultimaRosca[player] = agora
	local kg = par:GetAttribute("Kg")
	local perfil = Dados.obter(player)
	if typeof(kg) ~= "number" then
		return
	end
	personagem:SetAttribute("Dificuldade", kg / Pesos.forca("RoscaDireta", if perfil then perfil.xp else {}))
	if Halteres.aoRosca then
		Halteres.aoRosca(player)
	end
end)

return Halteres
