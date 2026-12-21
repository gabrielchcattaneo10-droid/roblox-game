--!strict
-- Alívio para servidor cheio e celular: o motor não simplifica as malhas de longe (cada jogador custa ~136 mil
-- triângulos a qualquer distância), então aqui se esconde, só nesta tela, o que de longe não dá para ver:
--   - músculos dos outros jogadores que ocupariam poucos pixels (o corpo por baixo tem a mesma cor);
--   - a barra e o cinto da tanga dos outros jogadores;
--   - as peças com a etiqueta "SoDePerto" (enfeites das armaduras: src/server/Ambiente.luau).
-- Nada é apagado: chegando perto, volta.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local MIUDO = 0.009 -- tamanho / distância: abaixo disso são uns 7 pixels numa tela de 1080
local LONGE = 60 -- roupa, enfeites e a sombra dos músculos (a do corpo fica)
local VOLTA = 0.92 -- some a LONGE, volta um pouco antes (não fica piscando na divisa)
local POR_QUADRO = 4 -- personagens vistos por quadro

local function mostrar(p: BasePart, some: boolean)
	local alvo = if some then 1 else 0
	if p.LocalTransparencyModifier ~= alvo then
		p.LocalTransparencyModifier = alvo
	end
end

local function longe(p: BasePart, dist: number, limite: number): boolean
	return dist > (if p.LocalTransparencyModifier == 1 then limite * VOLTA else limite)
end

local vez = 0
local ate = 0
RunService.Heartbeat:Connect(function()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local olho = camera.CFrame.Position
	local lista = Players:GetPlayers()
	for _ = 1, math.min(POR_QUADRO, #lista) do
		vez = vez % #lista + 1
		local corpo = lista[vez].Character
		if corpo and lista[vez] ~= Players.LocalPlayer then
			local dist = (corpo:GetPivot().Position - olho).Magnitude
			local musculos, roupa = corpo:FindFirstChild("Musculos"), corpo:FindFirstChild("Roupa")
			for _, p in if musculos then musculos:GetChildren() else {} do
				if p:IsA("BasePart") then
					mostrar(p, longe(p, dist, p.Size.Magnitude / MIUDO))
					local sombra = dist < LONGE
					if p.CastShadow ~= sombra then
						p.CastShadow = sombra
					end
				end
			end
			for _, p in if roupa then roupa:GetChildren() else {} do
				if p:IsA("BasePart") and (p.Name == "Tanga_Barra" or p.Name == "Tanga_Cinto") then
					mostrar(p, longe(p, dist, LONGE))
				end
			end
		end
	end
	if os.clock() > ate then
		ate = os.clock() + 0.5
		for _, p in CollectionService:GetTagged("SoDePerto") do
			if p:IsA("BasePart") then
				mostrar(p, longe(p, (p.Position - olho).Magnitude, LONGE))
			end
		end
	end
end)
