--!strict
-- TOCADOR DE MÚSICA, só na tela de cada jogador (AudioPlayer -> Wire -> AudioDeviceOutput). Lista: src/shared/Musicas.luau.
-- As faixas pagas entram na fila de quem tem o Game Pass (atributo "Passes"). Quando uma acaba, vem a próxima.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Musicas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Musicas"))

local player = Players.LocalPlayer
local Musica = { tocando = true, atual = Musicas.LISTA[1], previa = nil :: Musicas.Faixa? }

local pasta = Instance.new("Folder")
pasta.Name = "Musica"
pasta.Parent = script
local function peca(classe: string, props: { [string]: any }): any
	local o = Instance.new(classe) :: any
	for k, v in props do
		o[k] = v
	end
	o.Parent = pasta
	return o
end
local saida = peca("AudioDeviceOutput", {})
local tocador = peca("AudioPlayer", { Volume = 0.35 }) :: AudioPlayer
peca("Wire", { SourceInstance = tocador, TargetInstance = saida })

local ouvintes: { [() -> ()]: boolean } = {}
-- devolve a função que para de ouvir
function Musica.aoMudar(fn: () -> ()): () -> ()
	ouvintes[fn] = true
	return function()
		ouvintes[fn] = nil
	end
end
local function avisar()
	for fn in ouvintes do
		fn()
	end
end

function Musica.tem(f: Musicas.Faixa): boolean
	local passes = player:GetAttribute("Passes")
	return f.passe == nil or (typeof(passes) == "string" and table.find(string.split(passes, ","), f.passe) ~= nil)
end

local vez = 0 -- muda a cada troca ou pausa: encerra o relógio da amostra antiga
local function ligar(f: Musicas.Faixa, doInicio: boolean)
	vez += 1
	if doInicio then
		tocador:Stop()
		tocador.Asset = `rbxassetid://{f.id}`
		tocador.TimePosition = 0
	end
	if Musica.tocando or Musica.previa then
		tocador:Play()
	else
		tocador:Stop() -- o Stop do AudioPlayer pausa: o TimePosition fica onde parou
	end
	avisar()
end

function Musica.escolher(f: Musicas.Faixa)
	Musica.previa = nil
	Musica.atual = f
	Musica.tocando = true
	ligar(f, true)
end
function Musica.alternar()
	local estava = Musica.previa ~= nil
	Musica.previa = nil
	Musica.tocando = not Musica.tocando
	ligar(Musica.atual, estava)
end
function Musica.trocar(passo: number)
	local fila = {}
	for _, f in Musicas.LISTA do
		if Musica.tem(f) then
			table.insert(fila, f)
		end
	end
	Musica.previa = nil
	Musica.atual = fila[((table.find(fila, Musica.atual) or 1) - 1 + passo) % #fila + 1]
	ligar(Musica.atual, true)
end
-- amostra na loja: toca um pedaço e volta para a música de antes (de novo na mesma = para)
function Musica.ouvirPrevia(f: Musicas.Faixa)
	local parar = Musica.previa == f
	Musica.previa = if parar then nil else f
	ligar(if parar then Musica.atual else f, true)
	local minha = vez
	if not parar then
		task.delay(Musicas.PREVIA, function()
			if vez == minha then
				Musica.previa = nil
				ligar(Musica.atual, true)
			end
		end)
	end
end
function Musica.andamento(): number
	return if tocador.TimeLength > 0 then math.clamp(tocador.TimePosition / tocador.TimeLength, 0, 1) else 0
end

tocador.Ended:Connect(function()
	if not Musica.previa then
		Musica.trocar(1)
	end
end)
Musica.trocar(math.random(0, 11)) -- (começa numa das grátis)

return Musica
