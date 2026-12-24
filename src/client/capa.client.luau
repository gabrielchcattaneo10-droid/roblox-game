--!strict
-- CAPAS (Manto do Leão e Manto de Zeus): giram na dobradiça dos ombros (o Weld da peça, src/server/Acessorios.luau) em cada
-- personagem perto da câmera: abre para trás correndo, sobe na queda e balança parada. Só nesta tela: mudar o C0
-- no cliente não replica, o servidor não gasta nada.
-- shortcut: a capa é uma peça só (sem dobrar no meio); se parecer dura, dar ossos a ela como na tanga.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local DISTANCIA = 120
local MOLA, FREIO = 45, 7 -- volta ao lugar passando um pouco do ponto, como pano pesado
local MAXIMO = 1.0 -- rad

type Estado = { angulo: number, giro: number }
-- (por jogador: com o Weld de chave numa tabela fraca, o coletor de lixo zerava o balanço no meio da corrida)
local estados: { [Player]: Estado } = {}
Players.PlayerRemoving:Connect(function(player)
	estados[player] = nil
end)

-- a peça com o atributo "Capa" (guardada por pasta: ela é trocada inteira quando o jogador se veste de novo)
local capas: { [Instance]: Instance } = setmetatable({}, { __mode = "k" }) :: any
local function capaDe(pasta: Instance): Instance?
	if not capas[pasta] or capas[pasta].Parent ~= pasta then
		for _, p in pasta:GetChildren() do
			if p:GetAttribute("Capa") then
				capas[pasta] = p
				return p
			end
		end
		return nil
	end
	return capas[pasta]
end

RunService.PreRender:Connect(function(dt: number)
	dt = math.min(dt, 1 / 20)
	local camera = workspace.CurrentCamera
	local agora = os.clock()
	for _, player in Players:GetPlayers() do
		local personagem = player.Character
		local pasta = personagem and personagem:FindFirstChild("Acessorios")
		local capa = pasta and capaDe(pasta)
		local solda = capa and capa:FindFirstChild("Prender") :: Weld?
		local tronco = solda and solda.Part0
		local base = solda and solda:GetAttribute("Base")
		if not solda or not tronco or typeof(base) ~= "CFrame" or (tronco.Position - camera.CFrame.Position).Magnitude > DISTANCIA then
			continue
		end
		local e = estados[player]
		if not e then
			e = { angulo = 0, giro = 0 }
			estados[player] = e
		end
		local v = tronco.AssemblyLinearVelocity
		local frente = math.max(v:Dot(tronco.CFrame.LookVector), 0)
		local alvo = frente * 0.026 + math.max(-v.Y, 0) * 0.012
		alvo += (0.02 + frente * 0.003) * (1 + math.sin(agora * (1.6 + frente * 0.35) + player.UserId % 7)) -- brisa
		alvo = math.clamp(alvo, 0, MAXIMO)
		e.giro += ((alvo - e.angulo) * MOLA - e.giro * FREIO) * dt
		e.angulo = math.clamp(e.angulo + e.giro * dt, 0, MAXIMO)
		solda.C0 = base * CFrame.Angles(-e.angulo, 0, 0)
	end
end)
