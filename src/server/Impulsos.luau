--!strict
-- TEMPO DOS IMPULSOS (perfil.impulsos: segundos que faltam). Só corre com o jogador no jogo e fora de prova: ninguém
-- gasta impulso competindo, onde ele não vale. A tela conta sozinha entre uma publicação e outra (src/client/ImpulsosHud.luau).

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Premium = require(Shared:WaitForChild("Premium"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Economia = require(script.Parent:WaitForChild("Economia"))
local Entrega = require(script.Parent:WaitForChild("Entrega"))

local PUBLICAR = 10 -- segundos

task.spawn(function()
	local antes, passo = os.clock(), 0
	while true do
		task.wait(1)
		local agora = os.clock()
		local dt = agora - antes
		antes, passo = agora, passo + 1
		for _, player in Players:GetPlayers() do
			local perfil = Dados.obter(player)
			if not perfil or not next(perfil.impulsos) or player:GetAttribute("Competindo") or player:GetAttribute("NoEvento") then
				continue
			end
			local acabou = false
			for tipo, falta in perfil.impulsos do
				if falta > dt then
					perfil.impulsos[tipo] = falta - dt
				else
					perfil.impulsos[tipo] = nil
					acabou = true
					Economia.notificar(player, `Acabou: {Premium.IMPULSOS[tipo].nome}`, Premium.IMPULSOS[tipo].cor)
				end
			end
			if acabou or passo % PUBLICAR == 0 then
				Entrega.publicar(player)
			end
		end
	end
end)

return {}
