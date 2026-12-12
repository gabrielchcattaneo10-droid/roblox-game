--!strict
-- Liga a aura da classe (src/client/Auras.luau) em todos os personagens, nesta tela: quando o jogador nasce e
-- quando a classe dele muda.

local Players = game:GetService("Players")

local Auras = require(script.Parent:WaitForChild("Auras"))

local desmontar: { [Player]: () -> () } = {}

local function atualizar(player: Player)
	-- a minha classe nova só aparece quando a roleta (src/client/ClassesTela.luau) fechar: não estraga a surpresa
	if player == Players.LocalPlayer then
		local sorteio = player:FindFirstChildOfClass("PlayerGui") and (player:FindFirstChildOfClass("PlayerGui") :: PlayerGui):FindFirstChild("ClasseSorteio")
		while sorteio and sorteio:IsA("ScreenGui") and sorteio.Enabled do
			task.wait(0.2)
		end
	end
	local antigo = desmontar[player]
	if antigo then
		antigo()
		desmontar[player] = nil
	end
	local personagem = player.Character
	if not personagem then
		return
	end
	-- espera o corpo estar montado (avatar vestido e músculos criados: src/server/main.server.luau)
	if not personagem:GetAttribute("Preparado") then
		return
	end
	local classe = player:GetAttribute("Classe")
	desmontar[player] = Auras.aplicar(personagem, if typeof(classe) == "string" then classe else nil)
end

local function acompanhar(player: Player)
	player:GetAttributeChangedSignal("Classe"):Connect(function()
		task.spawn(function()
			if player == Players.LocalPlayer then
				task.wait(0.5) -- a classe chega antes da roleta abrir
			end
			atualizar(player)
		end)
	end)
	local function aoNascer(personagem: Model)
		atualizar(player)
		personagem:GetAttributeChangedSignal("Preparado"):Connect(function()
			if player.Character == personagem then
				atualizar(player)
			end
		end)
	end
	player.CharacterAdded:Connect(aoNascer)
	if player.Character then
		aoNascer(player.Character)
	end
end

Players.PlayerAdded:Connect(acompanhar)
for _, player in Players:GetPlayers() do
	task.spawn(acompanhar, player)
end
Players.PlayerRemoving:Connect(function(player: Player)
	local fn = desmontar[player]
	if fn then
		fn()
	end
	desmontar[player] = nil
end)
