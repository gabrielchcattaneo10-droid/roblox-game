--!strict
-- ASAS batendo: cada lado gira na dobradiça do ombro (o Weld "Prender", src/server/Visuais.luau). Parado, respiram
-- devagar; correndo batem mais; pulando ou caindo abrem e batem forte. Só nesta tela: mudar o C0 aqui não replica.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local DISTANCIA = 140

type Estado = { fase: number, forca: number, abre: number }
local estados: { [Player]: Estado } = {}
Players.PlayerRemoving:Connect(function(player)
	estados[player] = nil
end)

RunService.PreRender:Connect(function(dt: number)
	dt = math.min(dt, 1 / 20)
	local camera = workspace.CurrentCamera
	for _, player in Players:GetPlayers() do
		local personagem = player.Character
		local pasta = personagem and personagem:FindFirstChild("Visuais")
		local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not pasta or not raiz or (raiz.Position - camera.CFrame.Position).Magnitude > DISTANCIA then
			continue
		end
		local e = estados[player]
		if not e then
			e = { fase = player.UserId % 7, forca = 0, abre = 0 }
			estados[player] = e
		end
		local v = raiz.AssemblyLinearVelocity
		local noAr = math.clamp((math.abs(v.Y) - 6) / 20, 0, 1)
		local correndo = math.clamp(Vector3.new(v.X, 0, v.Z).Magnitude / 24, 0, 1)
		local suave = 1 - math.exp(-dt * 5)
		e.forca += (math.max(correndo * 0.45, noAr) - e.forca) * suave
		e.abre += (noAr - e.abre) * suave
		e.fase += dt * (2 + 9 * e.forca)
		-- a descida da asa é mais rápida que a subida; a ponta sobe um pouco antes de ir para trás
		local bate = math.sin(e.fase + 0.35 * math.sin(e.fase))
		local tras = 0.24 + 0.14 * correndo - 0.2 * e.abre + bate * (0.13 + 0.24 * e.forca)
		local sobe = 0.04 + 0.12 * e.abre + math.sin(e.fase + 0.9) * (0.07 + 0.2 * e.forca)
		for _, p in pasta:GetChildren() do
			local lado = p:GetAttribute("Lado")
			local solda = lado and p:FindFirstChild("Prender") :: Weld?
			if not solda then
				continue
			end
			local dobra, resto = solda:GetAttribute("Dobra") :: CFrame, solda:GetAttribute("Resto") :: CFrame
			solda.C0 = dobra * CFrame.Angles(0, -(lado :: number) * tras, 0) * CFrame.Angles(0, 0, (lado :: number) * sobe) * resto
		end
	end
end)
