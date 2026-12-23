--!strict
-- CARREGAMENTO (ReplicatedFirst: roda antes de tudo). O visual está em TelaCarregamento.luau; aqui ficam as etapas e a
-- porcentagem, que só anda quando algo ficou pronto de verdade:
--   jogo recebido -> academia montada pelo servidor (MapaPronto) -> todas as peças e luzes chegaram aqui (MapaPecas)
--   -> personagem com avatar, músculos e progresso aplicados (CorpoPronto, em main.server) -> imagens, malhas e sons,
--   contados um a um -> alguns segundos desenhando atrás da tela -> 100%.
-- Não tem botão de pular; LIMITE e PARADO só existem para ninguém ficar preso se algo travar.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LIMITE = 120 -- segundos no total
local PARADO = 15 -- segundos sem nenhum recurso novo chegar: segue sem os que faltam
local ESPERA_LUZ = 4 -- segundos desenhando a academia por trás da tela antes de abrir (a luz se acomoda)
local JUNTOS = 12 -- recursos pedidos ao mesmo tempo
-- até onde a barra vai em cada etapa
local FIM = { jogo = 0.08, mapa = 0.15, pecas = 0.3, corpo = 0.38, recursos = 0.93, luz = 0.99 }

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local tela = require(script.Parent:WaitForChild("TelaCarregamento")).criar(playerGui)
ReplicatedFirst:RemoveDefaultLoadingScreen()

local progresso = 0
local function avancar(p: number) -- só para a frente
	if p > progresso then
		progresso = math.min(p, 1)
		tela.progresso(progresso)
	end
end
local limite = task.delay(LIMITE, function()
	warn("Carregamento: passou do limite de tempo, abrindo assim mesmo")
	tela.fechar()
end)

if not game:IsLoaded() then
	game.Loaded:Wait()
end
avancar(FIM.jogo)
while not Workspace:GetAttribute("MapaPronto") and tela.viva() do
	task.wait(0.2)
end
avancar(FIM.mapa)

-- (no servidor a academia é Persistent: chega inteira mesmo com StreamingEnabled)
local academia = Workspace:WaitForChild("Academia", LIMITE)
local esperadas = math.max(Workspace:GetAttribute("MapaPecas") or 0, 1)
while academia and tela.viva() do
	local chegaram = #academia:GetDescendants()
	avancar(FIM.mapa + (FIM.pecas - FIM.mapa) * math.min(chegaram / esperadas, 1))
	if chegaram >= esperadas then
		break
	end
	task.wait(0.2)
end
avancar(FIM.pecas)

local personagem = player.Character or player.CharacterAdded:Wait()
while not personagem:GetAttribute("CorpoPronto") and tela.viva() do
	task.wait(0.1)
	personagem = player.Character or personagem
end
avancar(FIM.corpo)

-- RECURSOS: um exemplar de cada imagem, malha e som em uso (o mapa repete os mesmos milhares de vezes)
local PROPRIEDADES: { [string]: { string } } = {
	MeshPart = { "MeshId", "TextureID" },
	SpecialMesh = { "MeshId", "TextureId" },
	Decal = { "Texture" },
	Texture = { "Texture" },
	ImageLabel = { "Image" },
	ImageButton = { "Image" },
	Sound = { "SoundId" },
	AudioPlayer = { "Asset" },
	ParticleEmitter = { "Texture" },
	Beam = { "Texture" },
	Trail = { "Texture" },
	Animation = { "AnimationId" },
}
local fila: { Instance } = {}
local vistos: { [string]: boolean } = {}
for _, origem in { playerGui, personagem, academia } :: { Instance } do
	for i, d in origem:GetDescendants() do
		local novidade = false
		for _, p in PROPRIEDADES[d.ClassName] or {} do
			local endereco = (d :: any)[p]
			if endereco ~= "" and not vistos[endereco] then
				vistos[endereco] = true
				novidade = true
			end
		end
		if novidade then
			table.insert(fila, d)
		end
		if i % 4000 == 0 then
			task.wait() -- não engasga a tela
		end
	end
end
local total, pedidos, feitos, ultimo = #fila, 0, 0, os.clock()
for _ = 1, JUNTOS do
	task.spawn(function()
		while pedidos < total and tela.viva() do
			pedidos += 1
			-- (um recurso com defeito não dá erro aqui: o motor avisa no console e a chamada volta)
			pcall(ContentProvider.PreloadAsync, ContentProvider, { fila[pedidos] })
			feitos += 1
			ultimo = os.clock()
			avancar(FIM.corpo + (FIM.recursos - FIM.corpo) * feitos / total)
		end
	end)
end
while feitos < total and tela.viva() do
	if os.clock() - ultimo > PARADO then
		warn(`Carregamento: {total - feitos} recursos não chegaram, seguindo sem eles`)
		break
	end
	task.wait(0.1)
end
avancar(FIM.recursos)

-- deixa o motor calcular a iluminação em volta do personagem antes de abrir: a luz das tochas e lâmpadas e o
-- ambiente quente aparecem aos poucos (no Studio, uns segundos) e, sem esperar, a academia surge cinza.
-- shortcut: o motor não avisa quando a luz terminou; tempo fixo medido no Studio, aumentar se ainda aparecer cinza
if tela.viva() then
	tela.mensagemFinal("Finalizando os preparativos...")
end
local inicioLuz = os.clock()
while os.clock() - inicioLuz < ESPERA_LUZ and tela.viva() do
	avancar(FIM.recursos + (FIM.luz - FIM.recursos) * (os.clock() - inicioLuz) / ESPERA_LUZ)
	RunService.RenderStepped:Wait()
end
avancar(1)
task.wait(1) -- a barra termina de encher e o 100% é visto
if tela.viva() then
	task.cancel(limite)
	tela.fechar()
end
