--!strict
-- RIVAIS das provas individuais: atletas de verdade no palco, com corpo, força e jeito próprios (src/shared/Eventos.luau).
-- Um rival se comporta como um jogador para as provas: Rival.Character, GetAttribute, SetAttribute, perfil (Dados.obter)
-- e os mesmos aparelhos (Barra) e marchas (Marchas). Por isso cada prova tem um motor só, para gente e para rival.
-- Os atributos ficam no modelo, com a etiqueta "Rival": é por ela que as telas animam (barra.client, corpos.client).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Eventos = require(Shared:WaitForChild("Eventos"))
local Musculos = require(Shared:WaitForChild("Musculos"))
local MusculosConfig = require(Shared:WaitForChild("MusculosConfig"))
local Corpo = require(script.Parent:WaitForChild("Corpo")) :: any
local Roupa = require(script.Parent:WaitForChild("Roupa")) :: any

local Rivais = {}

local PARADO, ANDANDO = "rbxassetid://507766666", "rbxassetid://507777826"
local REGIAO: { [string]: string } = {
	Costas = "costas", Peitoral = "peito", Ombros = "peito", Biceps = "bracos", Triceps = "bracos", Antebracos = "bracos",
	Quadriceps = "pernas", Posteriores = "pernas", Gluteos = "pernas", Panturrilhas = "pernas",
}

-- a força de cada músculo do rival, a partir da de quem o enfrenta. "parelho": parte da média (o físico do palco não
-- copia os desequilíbrios do jogador)
local function forcas(rival: Eventos.Rival, nivel: Eventos.Nivel, xp: { [string]: number }, parelho: boolean): { [string]: number }
	local media = 0
	for _, m in Musculos.LISTA do
		media += Musculos.forca(xp[m] or 0) / #Musculos.LISTA
	end
	local novo = {}
	for _, m in Musculos.LISTA do
		novo[m] = (if parelho then media else Musculos.forca(xp[m] or 0)) * nivel.forca
	end
	for _, g in MusculosConfig.GRUPOS do
		local regiao = REGIAO[g.id]
		for _, m in g.musculos do
			if regiao and novo[m] then
				novo[m] *= (rival :: any)[regiao]
			end
		end
	end
	for m, f in novo do
		novo[m] = math.max(f - Musculos.FORCA_INICIAL, 0)
	end
	return novo
end

-- o corpo sem músculos, um por rival (baixar o avatar demora; copiar, não)
local moldes: { [string]: Model } = {}
local function molde(rival: Eventos.Rival): Model
	local pronto = moldes[rival.nome]
	if pronto then
		return pronto
	end
	local d = Instance.new("HumanoidDescription")
	for parte, id in MusculosConfig.AVATAR.partes do
		(d :: any)[parte] = id
	end
	d.HairAccessory = rival.cabelo
	for _, cor in { "HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor" } do
		(d :: any)[cor] = rival.pele
	end
	local m = Players:CreateHumanoidModelFromDescriptionAsync(d, Enum.HumanoidRigType.R15)
	local animate = m:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	m.Name = rival.nome
	moldes[rival.nome] = m
	return m
end

-- parado e andando; volta sozinho depois de um aparelho (a tela para as animações enquanto ele treina)
local function animar(m: Model, humanoid: Humanoid)
	local animador = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animador.Parent = humanoid
	local function faixa(id: string, prioridade: Enum.AnimationPriority): AnimationTrack
		local a = Instance.new("Animation")
		a.AnimationId = id
		local f = (animador :: Animator):LoadAnimation(a)
		f.Looped, f.Priority = true, prioridade
		return f
	end
	local parado, andando = faixa(PARADO, Enum.AnimationPriority.Core), faixa(ANDANDO, Enum.AnimationPriority.Movement)
	parado:Play()
	humanoid.Running:Connect(function(v: number)
		if v > 1 and not andando.IsPlaying then
			andando:Play(0.15)
		elseif v <= 1 and andando.IsPlaying then
			andando:Stop(0.2)
		end
	end)
	for _, nome in { "Exercicio", "Marcha", "Pose" } do
		m:GetAttributeChangedSignal(nome):Connect(function()
			if m:GetAttribute(nome) == nil then
				parado:Stop(0)
				parado:Play()
			end
		end)
	end
end

local contagem = 0
-- traz um rival para o mundo, em pé no ponto dado
function Rivais.trazer(id: string, qual: number, nivel: Eventos.Nivel, xp: { [string]: number }, cf: CFrame): any
	local rival = Eventos.RIVAIS[id][qual]
	contagem += 1
	local dele = forcas(rival, nivel, xp, id == "Fisiculturismo")
	if id == "Escadaria" then
		for _, m in Musculos.LISTA do
			dele[m] = 150 -- (na Escadaria a força não conta: o corpo é de corredor, igual para todos)
		end
	end
	local m = molde(rival):Clone()
	local humanoid = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = rival.nome
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.WalkSpeed = 9
	local raiz = m:FindFirstChild("HumanoidRootPart") :: BasePart
	m:PivotTo(cf + Vector3.new(0, humanoid.HipHeight + raiz.Size.Y / 2 + 0.05, 0))
	m.Parent = Workspace
	local bot: any = {
		bot = true, rival = rival, nivel = nivel, Character = m, Name = rival.nome, DisplayName = rival.nome, UserId = -9000 - contagem, Parent = m,
		perfil = { xp = dele },
	}
	function bot.GetAttribute(_self: any, nome: string): any
		return m:GetAttribute(nome)
	end
	function bot.SetAttribute(_self: any, nome: string, valor: any)
		m:SetAttribute(nome, valor)
	end
	function bot.GetNetworkPing(_self: any): number
		return 0
	end
	local ok, erro = pcall(function()
		Corpo.prepararRival(m)
		for _, g in MusculosConfig.GRUPOS do
			local soma = 0
			for _, musculo in g.musculos do
				soma += math.clamp(Musculos.tamanho(musculo, dele[musculo] or 0), 0, 1)
			end
			Corpo.AtualizarMusculo(bot, g.id, soma / #g.musculos, true)
		end
		Roupa.vestir(m, rival.tanga)
		task.delay(0.6, function() -- (o corpo só acaba de mudar de tamanho depois)
			if m.Parent then
				Roupa.vestir(m, rival.tanga)
			end
		end)
	end)
	if not ok then
		warn("[Rivais] corpo de", rival.nome, erro)
	end
	animar(m, humanoid)
	raiz:SetNetworkOwner(nil)
	CollectionService:AddTag(m, "Rival")
	return bot
end

function Rivais.mandarEmbora(bot: any)
	bot.Character:Destroy()
	bot.Parent = nil
end

return Rivais
