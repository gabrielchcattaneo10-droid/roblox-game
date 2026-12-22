--!strict
-- TELA DAS CLASSES (catálogo: src/shared/Classes.luau; o servidor sorteia: src/server/Classes.luau).
-- Na janela "Classe" (criada pela interface.client): menu de RPG mitológico grego (mármore, bronze e ouro), com a
-- prévia da classe e da aura, o catálogo por raridade e a barra de rerolls (ver "a janela" mais abaixo).
-- Na roleta e na revelação cada raridade tem um visual animado: comum cinza, rara azul, épica roxa, lendária
-- dourada com brilho passando, mítica rubi pulsando, god arco-íris girando, dev buraco negro girando.
-- O reroll: uma invocação (o orbe do altar sobe de raridade em raridade até a que o servidor sorteou, o facho
-- desce e a carta vira); a revelação muda com a raridade (raios, flash, confete, tremor, arco-íris; na dev o buraco negro engole a carta e explode).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Classes"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local COR = Estilo.COR
local novo, canto, borda, rotulo, botao = Estilo.novo, Estilo.canto, Estilo.borda, Estilo.rotulo, Estilo.botao

local player = Players.LocalPlayer
local acao = ReplicatedStorage:WaitForChild("ClasseAcao") :: RemoteFunction

local ClassesTela = {}

local SOM_TIQUE = "rbxassetid://7743999789"
local SOM_EPICA = "rbxassetid://9120973900"
local SOM_LENDARIA = "rbxassetid://132079977802654"
local SOM_GOD = "rbxassetid://9114360647"

-- ------------------------------------------------------------------ visual de cada raridade
local function seq(cores: { Color3 }): ColorSequence
	local pontos = {}
	for k, c in cores do
		table.insert(pontos, ColorSequenceKeypoint.new((k - 1) / (#cores - 1), c))
	end
	return ColorSequence.new(pontos)
end
local rgb = Color3.fromRGB
local GRADIENTES: { [string]: ColorSequence } = {
	comum = seq({ rgb(110, 110, 118), rgb(170, 170, 178), rgb(120, 120, 128) }),
	rara = seq({ rgb(20, 70, 190), rgb(80, 160, 255), rgb(30, 90, 210) }),
	epica = seq({ rgb(90, 30, 160), rgb(190, 110, 255), rgb(100, 40, 170) }),
	lendaria = seq({ rgb(190, 120, 10), rgb(255, 205, 60), rgb(255, 250, 210), rgb(255, 205, 60), rgb(190, 120, 10) }),
	mitica = seq({ rgb(100, 0, 20), rgb(224, 17, 60), rgb(255, 160, 180), rgb(224, 17, 60), rgb(100, 0, 20) }),
	god = seq({ rgb(255, 60, 60), rgb(255, 170, 40), rgb(255, 240, 60), rgb(70, 230, 90), rgb(60, 170, 255), rgb(150, 80, 255), rgb(255, 60, 200), rgb(255, 60, 60) }),
	dev = seq({ rgb(0, 0, 0), rgb(50, 0, 100), rgb(170, 90, 255), rgb(20, 0, 40), rgb(0, 0, 0), rgb(60, 0, 120), rgb(200, 140, 255), rgb(0, 0, 0) }),
}
local ARCO_IRIS = { rgb(255, 60, 60), rgb(255, 170, 40), rgb(255, 240, 60), rgb(70, 230, 90), rgb(60, 170, 255), rgb(150, 80, 255), rgb(255, 60, 200) }

type Animado = { gradiente: UIGradient, raridade: string, traco: UIStroke?, fase: number }
local animados: { Animado } = {}

-- pinta o quadro com o degradê da raridade (e anima as raras de cima); o traço, se houver, pulsa junto
local function estilizar(quadro: GuiObject, raridade: string, traco: UIStroke?): UIGradient
	quadro.BackgroundColor3 = Color3.new(1, 1, 1)
	local g = novo("UIGradient", { Color = GRADIENTES[raridade] or GRADIENTES.comum, Rotation = 20, Parent = quadro })
	if raridade ~= "comum" and raridade ~= "rara" then
		table.insert(animados, { gradiente = g, raridade = raridade, traco = traco, fase = math.random() * 3 })
	end
	if traco then
		traco.Color = Config.raridade(raridade).cor
	end
	return g
end

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for i = #animados, 1, -1 do
		local a = animados[i]
		if not a.gradiente.Parent then
			table.remove(animados, i)
			continue
		end
		local g = a.gradiente
		local tt = t + a.fase
		if a.raridade == "epica" then
			g.Offset = Vector2.new(math.sin(tt * 1.5) * 0.3, 0)
		elseif a.raridade == "lendaria" then
			-- brilho dourado passando
			g.Offset = Vector2.new(((tt * 0.7) % 2.4) - 1.2, 0)
		elseif a.raridade == "mitica" then
			g.Offset = Vector2.new(((tt * 0.9) % 2.4) - 1.2, 0)
			if a.traco then
				local k = 0.5 + 0.5 * math.sin(tt * 6)
				a.traco.Color = rgb(120, 0, 25):Lerp(rgb(255, 120, 150), k)
			end
		elseif a.raridade == "god" then
			g.Rotation = (tt * 120) % 360
			if a.traco then
				local k = (tt * 0.8) % 1
				a.traco.Color = Color3.fromHSV(k, 0.8, 1)
			end
		elseif a.raridade == "dev" then
			-- buraco negro girando rápido, com a borda roxa pulsando
			g.Rotation = (tt * 260) % 360
			g.Offset = Vector2.new(math.sin(tt * 2) * 0.08, math.cos(tt * 2) * 0.08)
			if a.traco then
				local k = 0.5 + 0.5 * math.sin(tt * 9)
				a.traco.Color = rgb(30, 0, 60):Lerp(rgb(220, 170, 255), k)
			end
		end
	end
end)

-- ------------------------------------------------------------------ sons
local saidaSom: AudioDeviceOutput? = nil
local function som(id: string, volume: number, velocidade: number?)
	local pai = player:FindFirstChildOfClass("PlayerGui")
	if not pai then
		return
	end
	if not saidaSom or not saidaSom.Parent then
		saidaSom = novo("AudioDeviceOutput", { Parent = pai })
	end
	local a = novo("AudioPlayer", { Asset = id, Volume = volume, PlaybackSpeed = velocidade or 1, Parent = pai })
	local fio = novo("Wire", { SourceInstance = a, TargetInstance = saidaSom, Parent = a })
	a:Play()
	a.Ended:Once(function()
		a:Destroy()
	end)
	task.delay(12, function()
		if a.Parent then
			a:Destroy()
		end
	end)
	local _ = fio
end

-- ------------------------------------------------------------------ carta de uma classe (roleta e revelação)
local function carta(pai: Instance, classe: Config.Classe, tamanho: Vector2, grande: boolean): Frame
	local traco = borda(Color3.new(1, 1, 1), if grande then 5 else 3)
	local f = novo("Frame", { Size = UDim2.fromOffset(tamanho.X, tamanho.Y), Parent = pai }, { canto(if grande then 18 else 12), traco })
	estilizar(f, classe.raridade, traco)
	local raridade = Config.raridade(classe.raridade)
	novo("ImageLabel", { Image = classe.icone, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromScale(0.62, 0.42), Position = UDim2.fromScale(0.5, 0.06), Parent = f })
	rotulo({ Text = classe.nome, Size = UDim2.new(1, -12, 0.24, 0), Position = UDim2.new(0, 6, 0.5, 0), TextWrapped = true, TextSize = if grande then 40 else 20, Parent = f })
	rotulo({ Text = raridade.nome:upper(), Size = UDim2.new(1, -12, 0.13, 0), Position = UDim2.new(0, 6, 0.75, 0), TextSize = if grande then 28 else 16,
		TextColor3 = Color3.new(1, 1, 1), Parent = f })
	if grande then
		rotulo({ Text = Config.textoBonus(classe), Size = UDim2.new(1, -12, 0.1, 0), Position = UDim2.new(0, 6, 0.88, 0), TextSize = 26,
			TextColor3 = rgb(160, 255, 150), Parent = f })
	end
	return f
end

-- ------------------------------------------------------------------ tela do sorteio (por cima de tudo)
local tela = novo("ScreenGui", { Name = "ClasseSorteio", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 900, Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local fundo = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Parent = tela })
local fundoCor = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, Parent = tela })
local fundoGradiente = novo("UIGradient", { Parent = fundoCor })
local palco = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1000, 700), BackgroundTransparency = 1, Parent = tela })
local escalaPalco = novo("UIScale", { Parent = palco })
local function ajustar()
	local camera = Workspace.CurrentCamera
	if camera then
		escalaPalco.Scale = math.clamp(math.min(camera.ViewportSize.X / 1050, camera.ViewportSize.Y / 740), 0.45, 1.3)
	end
end
ajustar()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustar)
end

-- raios girando atrás da revelação
local raios = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, Visible = false, Parent = palco })
local listaRaios: { Frame } = {}
for k = 1, 16 do
	local r = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(46, 1300), Rotation = k * 360 / 16 / 2,
		BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.55, BorderSizePixel = 0, Parent = raios }, {
		novo("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90 }),
	})
	table.insert(listaRaios, r)
end

-- buraco negro (só na dev): anéis girando em volta de um miolo preto
local buraco = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1, Visible = false, Parent = palco })
local aneis: { { quadro: Frame, velocidade: number } } = {}
for k, tamanho in { 1, 0.82, 0.64, 0.48 } do
	local traco = borda(Color3.new(1, 1, 1), 0)
	local a = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(tamanho, tamanho), Parent = buraco }, {
		novo("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
	})
	traco.Parent = a
	local g = estilizar(a, "dev")
	g.Transparency = NumberSequence.new(0.1 * k)
	table.insert(aneis, { quadro = a, velocidade = (if k % 2 == 0 then -1 else 1) * (90 + k * 60) })
end
novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.3, 0.3), BackgroundColor3 = Color3.new(0, 0, 0), Parent = buraco }, {
	novo("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
	borda(rgb(200, 150, 255), 4),
})

-- a invocação: círculo grego girando com o orbe no meio, o facho de luz e o verso da carta (imagens desenhadas por
-- tools/icones/invocacao.py; ids em docs/icones.md). Tudo é só a tela: a classe já veio do servidor.
local IMG_CIRCULO = "rbxassetid://133588240834435"
local IMG_BRILHO = "rbxassetid://74075317831781"
local IMG_VERSO = "rbxassetid://108965765924254"
local CENTRO = UDim2.fromScale(0.5, 0.55)
local altar = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = CENTRO, Size = UDim2.fromOffset(470, 470), BackgroundTransparency = 1, Visible = false,
	Parent = palco })
local escalaAltar = novo("UIScale", { Parent = altar })
local function imagem(props: { [string]: any }): ImageLabel
	props.BackgroundTransparency = 1
	props.AnchorPoint = props.AnchorPoint or Vector2.new(0.5, 0.5)
	props.Position = props.Position or UDim2.fromScale(0.5, 0.5)
	return novo("ImageLabel", props)
end
local circuloFora = imagem({ Image = IMG_CIRCULO, Size = UDim2.fromScale(1, 1), Parent = altar })
local circuloDentro = imagem({ Image = IMG_CIRCULO, Size = UDim2.fromScale(0.62, 0.62), ImageTransparency = 0.35, Parent = altar })
local orbe = imagem({ Image = IMG_BRILHO, Size = UDim2.fromOffset(230, 230), Parent = altar })
local escalaOrbe = novo("UIScale", { Parent = orbe })
local nucleo = imagem({ Image = IMG_BRILHO, Size = UDim2.fromOffset(90, 90), ImageColor3 = Color3.new(1, 1, 1), Parent = altar })
local facho = novo("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = CENTRO, Size = UDim2.fromOffset(70, 0), BorderSizePixel = 0, Visible = false,
	BackgroundColor3 = Color3.new(1, 1, 1), Parent = palco }, {
	novo("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.05), NumberSequenceKeypoint.new(1, 1) }) }),
})
local verso = imagem({ Image = IMG_VERSO, Position = CENTRO, Size = UDim2.fromOffset(0, 0), Visible = false, ZIndex = 4, Parent = palco })
local tituloSorteio = rotulo({ Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(900, 60),
	TextColor3 = COR.ouro, TextSize = 46, Parent = palco })

-- faíscas sendo puxadas para o orbe
type FaiscaAltar = { quadro: Frame, ang: number, raio: number, vel: number }
local faiscasAltar: { FaiscaAltar } = {}
for _ = 1, 28 do
	local q = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(5, 5), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = altar }, { novo("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	table.insert(faiscasAltar, { quadro = q, ang = math.random() * math.pi * 2, raio = 120 + math.random() * 120, vel = 80 + math.random() * 90 })
end
local giroAltar = 20 -- graus por segundo (sobe a cada degrau)
local corAltar = Color3.new(1, 1, 1)

-- a revelação
local revelacao = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(440, 340), BackgroundTransparency = 1, Visible = false,
	ZIndex = 3, Parent = palco })
local escalaRevelacao = novo("UIScale", { Parent = revelacao })
local textoGrande = rotulo({ Text = "", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, -190), Size = UDim2.fromOffset(900, 90), TextSize = 84, Visible = false,
	ZIndex = 4, Parent = palco })
local escalaTextoGrande = novo("UIScale", { Parent = textoGrande })
local botaoOk = botao({ Text = "OK!", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 200), Size = UDim2.fromOffset(220, 64), TextSize = 32, Parent = palco },
	COR.verde, function() end)
botaoOk.Visible = false
local flash = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 10, Parent = tela })

-- confete de papel na tela
type Particula = { quadro: Frame, vel: Vector2, giro: number, vida: number, pos: Vector2 }
local particulas: { Particula } = {}
local function confete(quantidade: number, cores: { Color3 })
	for _ = 1, quantidade do
		local a = math.random() * math.pi * 2
		local v = 300 + math.random() * 700
		local q = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(8 + math.random(0, 10), 5 + math.random(0, 6)),
			BackgroundColor3 = cores[math.random(1, #cores)], BorderSizePixel = 0, ZIndex = 6, Parent = palco })
		table.insert(particulas, { quadro = q, vel = Vector2.new(math.cos(a) * v, math.sin(a) * v - 300), giro = math.random(-720, 720), vida = 1.6 + math.random() * 1.2,
			pos = Vector2.new(500, 350) })
	end
end

local tremor = 0
RunService.RenderStepped:Connect(function(dt: number)
	if not tela.Enabled then
		return
	end
	for i = #particulas, 1, -1 do
		local p = particulas[i]
		p.vida -= dt
		if p.vida <= 0 then
			p.quadro:Destroy()
			table.remove(particulas, i)
			continue
		end
		p.vel = p.vel * (1 - math.min(1, dt * 1.8)) + Vector2.new(0, 900 * dt)
		p.pos += p.vel * dt
		p.quadro.Position = UDim2.fromOffset(p.pos.X, p.pos.Y)
		p.quadro.Rotation += p.giro * dt
		p.quadro.BackgroundTransparency = math.clamp(1 - p.vida / 0.6, 0, 1)
	end
	if raios.Visible then
		raios.Rotation = (raios.Rotation + dt * 25) % 360
	end
	if altar.Visible then
		circuloFora.Rotation = (circuloFora.Rotation + giroAltar * dt) % 360
		circuloDentro.Rotation = (circuloDentro.Rotation - giroAltar * 1.6 * dt) % 360
		nucleo.Rotation = (nucleo.Rotation + 90 * dt) % 360
		for _, f in faiscasAltar do
			f.raio -= f.vel * dt * (1 + giroAltar / 60)
			f.ang += dt * 0.9
			if f.raio < 18 then
				f.raio, f.ang = 170 + math.random() * 80, math.random() * math.pi * 2
			end
			f.quadro.Position = UDim2.new(0.5, math.cos(f.ang) * f.raio, 0.5, math.sin(f.ang) * f.raio)
			f.quadro.BackgroundColor3 = corAltar:Lerp(Color3.new(1, 1, 1), 0.4)
			f.quadro.BackgroundTransparency = math.clamp((f.raio - 150) / 100, 0, 1) * 0.8 + 0.1
		end
	end
	if buraco.Visible then
		for _, a in aneis do
			a.quadro.Rotation = (a.quadro.Rotation + a.velocidade * dt) % 360
		end
	end
	if fundoCor.BackgroundTransparency < 1 then
		fundoGradiente.Rotation = (fundoGradiente.Rotation + dt * 60) % 360
	end
	tremor = math.max(0, tremor - dt * 1.5)
	palco.Position = UDim2.new(0.5, (math.random() - 0.5) * 30 * tremor, 0.5, (math.random() - 0.5) * 30 * tremor)
end)

local function piscar(cor: Color3, forca: number)
	flash.BackgroundColor3 = cor
	flash.BackgroundTransparency = 1 - forca
	TweenService:Create(flash, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
end

-- ------------------------------------------------------------------ o sorteio animado
local animando = false
local aoTerminar: (() -> ())? = nil

local function limparPalco()
	for _, f in revelacao:GetChildren() do
		if not f:IsA("UIScale") then
			f:Destroy()
		end
	end
	for _, p in particulas do
		p.quadro:Destroy()
	end
	table.clear(particulas)
	raios.Visible = false
	buraco.Visible = false
	altar.Visible = false
	facho.Visible = false
	verso.Visible = false
	revelacao.Visible = false
	textoGrande.Visible = false
	botaoOk.Visible = false
	fundoCor.BackgroundTransparency = 1
	tremor = 0
end

local function fechar()
	if not tela.Enabled or not botaoOk.Visible then
		return
	end
	TweenService:Create(fundo, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
	local t = TweenService:Create(escalaRevelacao, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 })
	t.Completed:Once(function()
		tela.Enabled = false
		limparPalco()
		animando = false
		local fn = aoTerminar
		aoTerminar = nil
		if fn then
			fn()
		end
	end)
	t:Play()
end
botaoOk.Activated:Connect(fechar)

local function revelar(classe: Config.Classe, vencedora: GuiObject)
	local raridade = Config.raridade(classe.raridade)
	local ordem = raridade.ordem
	-- dev: tudo escurece, o buraco negro aparece e engole a carta; depois explode
	if ordem == 7 then
		tituloSorteio.Text = "???"
		TweenService:Create(fundo, TweenInfo.new(1), { BackgroundTransparency = 0 }):Play()
		buraco.Visible = true
		buraco.Size = UDim2.fromOffset(0, 0)
		TweenService:Create(buraco, TweenInfo.new(1.4, Enum.EasingStyle.Quad), { Size = UDim2.fromOffset(620, 620) }):Play()
		som(SOM_GOD, 0.6, 0.45)
		tremor = 1.2
		task.wait(1.4)
		TweenService:Create(vencedora, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromOffset(0, 0), Rotation = 720 }):Play()
		for _, im in { circuloFora, circuloDentro, orbe, nucleo } do
			TweenService:Create(im, TweenInfo.new(1.1), { ImageTransparency = 1 }):Play()
		end
		tremor = 2
		task.wait(1.2)
		TweenService:Create(buraco, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = UDim2.fromOffset(0, 0) }):Play()
		task.wait(0.35)
		piscar(rgb(220, 180, 255), 1)
		tremor = 2.5
	elseif ordem >= 5 then
		-- mítica e god: um instante de suspense, a carta treme e cresce
		tremor = 0.8
		TweenService:Create(vencedora, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Size = UDim2.fromOffset(330, 330) }):Play()
		task.wait(0.8)
	else
		task.wait(0.35)
	end
	-- a carta vira: o verso fecha de lado e a frente abre no lugar
	if vencedora.Visible and vencedora.AbsoluteSize.X > 1 then
		TweenService:Create(vencedora, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromOffset(0, vencedora.Size.Y.Offset) }):Play()
		task.wait(0.16)
	end
	altar.Visible = false
	facho.Visible = false
	vencedora.Visible = false
	tituloSorteio.Visible = false
	-- a carta grande
	local grande = carta(revelacao, classe, Vector2.new(440, 340), true)
	grande.ZIndex = 3
	revelacao.Visible = true
	escalaRevelacao.Scale = 0.2
	TweenService:Create(escalaRevelacao, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	-- e o resto conforme a raridade
	if ordem >= 3 then
		raios.Visible = true
		for k, r in listaRaios do
			r.BackgroundColor3 = if ordem == 6 then ARCO_IRIS[(k - 1) % #ARCO_IRIS + 1] elseif ordem == 7 then rgb(170, 100, 255) else raridade.cor
			r.BackgroundTransparency = if ordem >= 4 then 0.35 else 0.6
		end
	end
	if ordem >= 4 then
		piscar(if ordem == 6 then Color3.new(1, 1, 1) else raridade.cor, if ordem == 4 then 0.6 else 0.9)
		textoGrande.Visible = true
		textoGrande.Text = if ordem == 7 then "DEV" elseif ordem == 6 then "GOD!" elseif ordem == 5 then "MÍTICA!" else "LENDÁRIA!"
		textoGrande.TextColor3 = raridade.cor
		escalaTextoGrande.Scale = 2.5
		TweenService:Create(escalaTextoGrande, TweenInfo.new(0.6, Enum.EasingStyle.Elastic), { Scale = 1 }):Play()
		local traco = textoGrande:FindFirstChildOfClass("UIStroke")
		if traco then
			traco.Thickness = 4
			traco.Transparency = 0
		end
	end
	if ordem == 3 then
		som(SOM_EPICA, 0.8)
		confete(25, { raridade.cor, Color3.new(1, 1, 1) })
	elseif ordem == 4 then
		som(SOM_LENDARIA, 1)
		confete(60, { raridade.cor, rgb(255, 240, 160), Color3.new(1, 1, 1) })
	elseif ordem == 5 then
		som(SOM_LENDARIA, 1.2)
		som(SOM_GOD, 0.8)
		tremor = 1
		confete(90, { raridade.cor, rgb(255, 140, 160), rgb(120, 0, 20) })
	elseif ordem == 6 then
		som(SOM_GOD, 1.4)
		som(SOM_LENDARIA, 1)
		tremor = 1.4
		fundoGradiente.Color = GRADIENTES.god
		fundoCor.BackgroundTransparency = 0.55
		confete(140, ARCO_IRIS)
	elseif ordem == 7 then
		som(SOM_GOD, 1.6, 0.7)
		som(SOM_LENDARIA, 1.2, 0.8)
		fundoGradiente.Color = GRADIENTES.dev
		fundoCor.BackgroundTransparency = 0.3
		confete(180, { rgb(170, 90, 255), rgb(220, 180, 255), rgb(40, 0, 80), Color3.new(1, 1, 1) })
	else
		som(SOM_TIQUE, 0.6, 0.8)
	end
	task.wait(if ordem >= 6 then 2 else 0.9)
	botaoOk.Visible = true
end

-- a invocação até a classe "id" (a que o servidor sorteou): o orbe sobe de raridade em raridade e para na dela;
-- o facho desce, o verso da carta aparece e vira na revelação. Não sorteia nada: só mostra o resultado que veio.
local function pintarAltar(cor: Color3, tempo: number)
	corAltar = cor
	local info = TweenInfo.new(tempo)
	TweenService:Create(circuloFora, info, { ImageColor3 = cor:Lerp(COR.ouro, 0.25) }):Play()
	TweenService:Create(circuloDentro, info, { ImageColor3 = cor }):Play()
	TweenService:Create(orbe, info, { ImageColor3 = cor }):Play()
end

local function sortearAnimado(id: string, depois: () -> ())
	local classe = Config.obter(id)
	if not classe then
		depois()
		return
	end
	local raridade = Config.raridade(classe.raridade)
	animando = true
	aoTerminar = depois
	limparPalco()
	tela.Enabled = true
	escalaRevelacao.Scale = 1
	fundo.BackgroundTransparency = 1
	TweenService:Create(fundo, TweenInfo.new(0.4), { BackgroundTransparency = 0.2 }):Play()
	-- o altar acorda
	for _, im in { circuloFora, circuloDentro, orbe, nucleo } do
		im.ImageTransparency = if im == circuloDentro then 0.35 else 0
	end
	giroAltar = 20
	pintarAltar(Config.RARIDADES[1].cor, 0)
	altar.Visible = true
	escalaAltar.Scale = 0.3
	escalaOrbe.Scale = 0.6
	TweenService:Create(escalaAltar, TweenInfo.new(0.55, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	TweenService:Create(escalaOrbe, TweenInfo.new(0.55, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	tituloSorteio.Visible = true
	tituloSorteio.Text = "O ORÁCULO CONSULTA OS DEUSES..."
	som(SOM_TIQUE, 0.5, 0.6)
	task.wait(0.9)
	-- os degraus: uma raridade por vez, até a sorteada (a dev passa pela god e então escurece)
	local ate = math.min(raridade.ordem, 6)
	for ordem = 2, ate do
		local r = Config.RARIDADES[ordem]
		pintarAltar(r.cor, 0.2)
		giroAltar = 20 + ordem * 22
		escalaOrbe.Scale = 1.45
		TweenService:Create(escalaOrbe, TweenInfo.new(0.4, Enum.EasingStyle.Quad), { Scale = 1 + ordem * 0.06 }):Play()
		som(SOM_TIQUE, 0.55, 0.7 + ordem * 0.18)
		if ordem >= 4 then
			piscar(r.cor, 0.12 + (ordem - 4) * 0.08)
			tremor = 0.15 * (ordem - 3)
		end
		task.wait(if ordem >= 5 then 0.7 else 0.55)
	end
	if raridade.ordem == 7 then
		pintarAltar(rgb(70, 20, 140), 0.6)
		TweenService:Create(nucleo, TweenInfo.new(0.6), { ImageColor3 = rgb(20, 0, 40) }):Play()
		task.wait(0.6)
	end
	-- o facho de luz desce sobre o altar
	tituloSorteio.Text = "OS DEUSES RESPONDERAM!"
	facho.BackgroundColor3 = raridade.cor:Lerp(Color3.new(1, 1, 1), 0.35)
	facho.Size = UDim2.fromOffset(if raridade.ordem >= 4 then 110 else 70, 0)
	facho.Visible = true
	TweenService:Create(facho, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Size = UDim2.fromOffset(facho.Size.X.Offset, 900) }):Play()
	som(SOM_TIQUE, 0.7, 0.5)
	piscar(raridade.cor, 0.25)
	task.wait(0.35)
	-- o verso da carta surge do orbe
	verso.Visible = true
	verso.Rotation = -8
	verso.Size = UDim2.fromOffset(0, 0)
	TweenService:Create(verso, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(290, 290), Rotation = 0 }):Play()
	TweenService:Create(facho, TweenInfo.new(0.5), { Size = UDim2.fromOffset(0, 900) }):Play()
	task.wait(0.45)
	revelar(classe, verso)
end

-- só a animação (não dá classe nenhuma: quem dá é o servidor); útil para ver o visual de cada raridade no Studio
ClassesTela.animar = sortearAnimado

-- ------------------------------------------------------------------ a janela "Classe" (menu de RPG mitológico grego)
-- Esquerda: prévia 3D do seu personagem com a aura (cores da aura em volta), nome, raridade, bônus e a aura.
-- Direita: catálogo com cartas por raridade (moldura mais rica quanto mais rara), chance e bônus de cada uma.
-- Embaixo: rerolls, o botão de rolar, a compra e as regras de obtenção.
-- Clicar numa carta mostra a classe na esquerda (só prévia: quem dá a classe é o reroll no servidor); "Ver no meu
-- personagem" mostra a aura dela no seu personagem, só na sua tela, por alguns segundos (src/client/auras.client.luau).

local Auras = require(script.Parent:WaitForChild("Auras"))

local M = {
	pedra = rgb(30, 28, 33), -- mármore escuro: fundo dos painéis
	pedraClara = rgb(43, 40, 46),
	veio = rgb(62, 57, 64), -- linhas finas
	marmore = rgb(238, 232, 220), -- mármore claro: títulos
	bronze = rgb(166, 110, 56),
	bronzeEscuro = rgb(92, 60, 32),
	ouro = rgb(226, 182, 74),
	texto = rgb(236, 230, 218),
	apagado = rgb(158, 148, 134),
	vermelho = rgb(214, 80, 66),
}
local FONTE_TITULO = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
local FONTE = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
local FONTE_LEVE = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
local SEGUNDOS_PREVIA = 8

-- moldura de cada raridade: mais grossa, com filete dourado, enfeites nos cantos e brilho correndo nas mais raras
type Moldura = { cor: Color3, grossura: number, filete: boolean, cantos: boolean, brilho: ColorSequence? }
local MOLDURAS: { [string]: Moldura } = {
	comum = { cor = rgb(128, 124, 118), grossura = 1, filete = false, cantos = false },
	rara = { cor = rgb(84, 146, 226), grossura = 2, filete = false, cantos = false },
	epica = { cor = rgb(162, 96, 232), grossura = 2, filete = false, cantos = true },
	lendaria = { cor = M.ouro, grossura = 2, filete = true, cantos = true },
	mitica = { cor = rgb(222, 44, 72), grossura = 3, filete = true, cantos = true },
	god = { cor = M.ouro, grossura = 3, filete = true, cantos = true, brilho = seq({ rgb(200, 140, 40), rgb(255, 250, 220), rgb(200, 140, 40) }) },
	dev = { cor = rgb(150, 70, 255), grossura = 3, filete = true, cantos = true, brilho = seq({ rgb(60, 0, 120), rgb(220, 180, 255), rgb(60, 0, 120) }) },
}

local function texto(props: { [string]: any }): TextLabel
	local base: { [string]: any } = { BackgroundTransparency = 1, FontFace = FONTE, TextColor3 = M.texto, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center }
	for k, v in props do
		base[k] = v
	end
	return novo("TextLabel", base)
end

-- painel de mármore escuro com moldura dupla (bronze por fora, filete dourado por dentro)
local function painel(props: { [string]: any }): Frame
	local f = novo("Frame", { BackgroundColor3 = M.pedra, BorderSizePixel = 0 }, { canto(6), borda(M.bronze, 2) })
	for k, v in props do
		(f :: any)[k] = v
	end
	local filete = borda(M.ouro, 1)
	filete.Transparency = 0.65
	novo("Frame", { Name = "Filete", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1, Parent = f }, { canto(4), filete })
	return f
end

-- faixa de meandro grego (a "grega"): a mesma imagem de todas as telas (Estilo.meandro)
local function meandro(pai: Instance, posicao: UDim2, largura: number, cor: Color3)
	return Estilo.meandro(pai, posicao, UDim.new(0, largura), 10, cor)
end

-- losango pequeno (enfeite dos cantos)
local function losango(pai: Instance, ancora: Vector2, cor: Color3, tamanho: number)
	novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(ancora.X, ancora.Y), Size = UDim2.fromOffset(tamanho, tamanho), Rotation = 45,
		BackgroundColor3 = cor, BorderSizePixel = 0, ZIndex = 3, Parent = pai }, { borda(M.pedra, 1) })
end

local brilhos: { UIGradient } = {} -- traços das molduras god/dev girando (só com a janela aberta)
local function moldurar(f: GuiObject, raridade: string)
	local m = MOLDURAS[raridade] or MOLDURAS.comum
	local traco = borda(m.cor, m.grossura)
	traco.Parent = f
	if m.brilho then
		local g = novo("UIGradient", { Color = m.brilho, Parent = traco })
		table.insert(brilhos, g)
	end
	if m.filete then
		novo("Frame", { Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), BackgroundTransparency = 1, Parent = f }, { canto(3), borda(M.ouro, 1) })
	end
	if m.cantos then
		for _, a in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
			losango(f, a, m.cor, 7)
		end
	end
	return traco
end

-- botão de pedra/bronze sem degradê, que afunda um pouco ao clicar
local function botaoGrego(props: { [string]: any }, cor: Color3, contorno: Color3, aoClicar: () -> ()): (TextButton, TextLabel)
	local b = novo("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = cor, BorderSizePixel = 0, Size = props.Size, Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero, LayoutOrder = props.LayoutOrder or 0, ZIndex = props.ZIndex or 1, Parent = props.Parent }, { canto(6), borda(contorno, 2) })
	local t = texto({ Text = props.Text or "", Size = UDim2.new(1, -12, 1, 0), Position = UDim2.fromOffset(6, 0), TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = props.FontFace or FONTE, TextSize = props.TextSize or 18, TextColor3 = props.TextColor3 or M.texto, TextWrapped = true, ZIndex = (props.ZIndex or 1) + 1, Parent = b })
	local escala = novo("UIScale", { Parent = b })
	b.MouseEnter:Connect(function()
		b.BackgroundColor3 = cor:Lerp(Color3.new(1, 1, 1), 0.12)
	end)
	b.MouseLeave:Connect(function()
		b.BackgroundColor3 = cor
		escala.Scale = 1
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.06), { Scale = 0.95 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	b.Activated:Connect(aoClicar)
	return b, t
end

function ClassesTela.montar(corpo: Frame, botaoMenu: TextButton, textoMenu: TextLabel, fecharJanela: (() -> ())?)
	textoMenu.Size = UDim2.new(1, -84, 0, 30)
	textoMenu.Position = UDim2.fromOffset(74, 8)
	-- faixa da raridade embaixo do botão do menu
	local faixaMenu = novo("Frame", { Position = UDim2.new(0, 74, 1, -14), Size = UDim2.new(1, -86, 0, 8), Parent = botaoMenu }, { canto(4) })
	local gradienteMenu: UIGradient? = nil
	local quadroJanela = corpo.Parent :: GuiObject

	local ALTURA_BARRA = 84
	local LARGURA_ESQ = 320

	-- ================================================================ esquerda: a classe em destaque
	local esquerda = painel({ Size = UDim2.new(0, LARGURA_ESQ, 1, -(ALTURA_BARRA + 12)), Parent = corpo })
	local etiqueta = texto({ Text = "SUA CLASSE", Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 10), TextSize = 14, TextColor3 = M.ouro, Parent = esquerda })
	meandro(esquerda, UDim2.fromOffset(12, 30), LARGURA_ESQ - 24, M.bronze)

	-- prévia 3D: o seu personagem girando, com o halo e as partículas nas cores da aura
	local palcoVista = novo("Frame", { Position = UDim2.fromOffset(12, 46), Size = UDim2.new(1, -24, 0, 160), BackgroundColor3 = rgb(20, 18, 22), ClipsDescendants = true,
		Parent = esquerda }, { canto(4), borda(M.veio, 1) })
	local halo = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(150, 150), BackgroundTransparency = 1,
		Parent = palcoVista })
	local aneisHalo: { Frame } = {}
	for k, t in { 0.9, 0.82, 0.72 } do
		local a = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1.15 - k * 0.22, 1.15 - k * 0.22),
			BackgroundTransparency = t, BorderSizePixel = 0, Parent = halo }, { novo("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		table.insert(aneisHalo, a)
	end
	local vista = novo("ViewportFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Ambient = rgb(150, 140, 130), LightColor = rgb(255, 245, 230),
		LightDirection = Vector3.new(-0.6, -1, -0.8), ZIndex = 2, Parent = palcoVista })
	local cameraVista = novo("Camera", { FieldOfView = 30, Parent = vista })
	vista.CurrentCamera = cameraVista
	local camadaParticulas = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = palcoVista })
	type Faisca = { quadro: Frame, x: number, y: number, vel: number, vida: number, total: number }
	local faiscas: { Faisca } = {}
	for _ = 1, 18 do
		local q = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 3,
			Parent = camadaParticulas }, { novo("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
		table.insert(faiscas, { quadro = q, x = 0.5, y = 1, vel = 0, vida = 0, total = 1 })
	end
	local semAura = texto({ Text = "sem aura", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(100, 16), TextSize = 13,
		TextColor3 = M.apagado, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 4, Parent = palcoVista })

	local iconeClasse = novo("ImageLabel", { Image = "", BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Position = UDim2.fromOffset(10, 210),
		Size = UDim2.fromOffset(34, 34), Parent = esquerda })
	local nomeClasse = texto({ Text = "", Position = UDim2.fromOffset(48, 212), Size = UDim2.new(1, -60, 0, 30), FontFace = FONTE_TITULO, TextSize = 22, TextColor3 = M.marmore,
		TextTruncate = Enum.TextTruncate.AtEnd, Parent = esquerda })
	local pilula = novo("Frame", { Position = UDim2.fromOffset(12, 244), Size = UDim2.fromOffset(0, 22), BackgroundColor3 = M.pedraClara, AutomaticSize = Enum.AutomaticSize.X,
		Parent = esquerda }, { canto(11), novo("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }) })
	local tracoPilula = borda(M.apagado, 1)
	tracoPilula.Parent = pilula
	local textoRaridade = texto({ Text = "", Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, TextSize = 13, Parent = pilula })

	-- atributos e bônus
	local linhasAtributo: { TextLabel } = {}
	for k, nome in { "Força por repetição", "Estamina máxima", "Regeneração", "Chance de obter" } do
		local y = 274 + (k - 1) * 22
		texto({ Text = nome, Position = UDim2.fromOffset(12, y), Size = UDim2.new(0.62, -12, 0, 20), FontFace = FONTE_LEVE, TextSize = 15, TextColor3 = M.apagado, Parent = esquerda })
		novo("Frame", { Position = UDim2.fromOffset(12, y + 20), Size = UDim2.new(1, -24, 0, 1), BackgroundColor3 = M.veio, BorderSizePixel = 0, Parent = esquerda })
		table.insert(linhasAtributo, texto({ Text = "", Position = UDim2.new(0.62, 0, 0, y), Size = UDim2.new(0.38, -12, 0, 20), TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Right, Parent = esquerda }))
	end
	local textoAura = texto({ Text = "", Position = UDim2.fromOffset(12, 362), Size = UDim2.new(1, -24, 0, 30), FontFace = FONTE_LEVE, TextSize = 13, TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = M.texto, Parent = esquerda })
	local selecionada: string? = nil
	local tokenPrevia = 0
	local botaoVer, textoVer = botaoGrego({ Text = "Ver aura no meu personagem", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -12),
		Size = UDim2.new(1, -24, 0, 32), TextSize = 15, Parent = esquerda }, M.bronzeEscuro, M.bronze, function()
		local id = selecionada
		if not id or not Auras.definicao(id) then
			return
		end
		tokenPrevia += 1
		local meu = tokenPrevia
		player:SetAttribute("AuraPrevia", id)
		if fecharJanela then
			fecharJanela()
		end
		task.delay(SEGUNDOS_PREVIA, function()
			if tokenPrevia == meu and player:GetAttribute("AuraPrevia") == id then
				player:SetAttribute("AuraPrevia", nil)
			end
		end)
	end)
	Estilo.icone(Estilo.IMG.Olho, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), Size = UDim2.fromOffset(24, 24), ZIndex = 3, Parent = botaoVer })

	-- ================================================================ direita: o catálogo
	local direita = painel({ Position = UDim2.fromOffset(LARGURA_ESQ + 12, 0), Size = UDim2.new(1, -(LARGURA_ESQ + 12), 1, -(ALTURA_BARRA + 12)), Parent = corpo })
	texto({ Text = "CATÁLOGO DE CLASSES", Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 10), TextSize = 14, TextColor3 = M.ouro, Parent = direita })
	texto({ Text = "clique numa carta para ver", Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 10), TextSize = 12, FontFace = FONTE_LEVE, TextColor3 = M.apagado,
		TextXAlignment = Enum.TextXAlignment.Right, Parent = direita })
	local larguraDireita = 960 - 32 - LARGURA_ESQ - 12 -- a janela tem 960 (interface.client)
	meandro(direita, UDim2.fromOffset(12, 30), larguraDireita - 24, M.bronze)
	local lista = novo("ScrollingFrame", { Position = UDim2.fromOffset(10, 46), Size = UDim2.new(1, -20, 1, -54), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, ScrollBarImageColor3 = M.bronze, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = direita }, {
		novo("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		novo("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 12) }),
	})

	type Carta = { quadro: TextButton, traco: UIStroke, escala: UIScale, atual: Frame, raridade: string }
	local cartas: { [string]: Carta } = {}
	local selecionar: (string?) -> () = function() end
	local ordemLista = 0
	-- da mais rara para a mais comum
	for i = #Config.RARIDADES, 1, -1 do
		local r = Config.RARIDADES[i]
		ordemLista += 1
		local cabeca = novo("Frame", { Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1, LayoutOrder = ordemLista, Parent = lista })
		texto({ Text = r.nome:upper(), Size = UDim2.new(0.6, 0, 1, 0), FontFace = FONTE_TITULO, TextSize = 16, TextColor3 = r.cor:Lerp(M.marmore, 0.15), Parent = cabeca })
		texto({ Text = `chance total {Config.formatarChance(Config.chanceRaridade(r.id))}`, Size = UDim2.new(0.4, 0, 1, 0), Position = UDim2.fromScale(0.6, 0), TextSize = 13,
			FontFace = FONTE_LEVE, TextColor3 = M.apagado, TextXAlignment = Enum.TextXAlignment.Right, Parent = cabeca })
		novo("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = r.cor, BackgroundTransparency = 0.5,
			BorderSizePixel = 0, Parent = cabeca })
		ordemLista += 1
		local grade = novo("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = ordemLista, Parent = lista }, {
			novo("UIGridLayout", { CellSize = UDim2.fromOffset(130, 122), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
			novo("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6) }),
		})
		for k, c in Config.LISTA do
			if c.raridade ~= r.id then
				continue
			end
			local f = novo("TextButton", { AutoButtonColor = false, Text = "", BackgroundColor3 = M.pedraClara, BorderSizePixel = 0, LayoutOrder = k, Parent = grade }, { canto(5) })
			local traco = moldurar(f, r.id)
			local escala = novo("UIScale", { Parent = f })
			novo("Frame", { Position = UDim2.fromOffset(8, 0), Size = UDim2.new(1, -16, 0, 3), BackgroundColor3 = r.cor, BorderSizePixel = 0, Parent = f })
			novo("ImageLabel", { Image = c.icone, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 8), Size = UDim2.fromOffset(42, 42), Parent = f })
			texto({ Text = c.nome, Position = UDim2.fromOffset(8, 52), Size = UDim2.new(1, -16, 0, 36), FontFace = FONTE_TITULO, TextSize = 14, TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = M.marmore, Parent = f })
			texto({ Text = Config.formatarChance(c.chance), Position = UDim2.new(0, 10, 1, -28), Size = UDim2.new(0.5, -10, 0, 18), TextSize = 13, FontFace = FONTE_LEVE,
				TextColor3 = M.apagado, Parent = f })
			Estilo.icone(Estilo.IMG.Forca, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -52, 1, -30), Size = UDim2.fromOffset(20, 20), Parent = f })
			texto({ Text = `+{c.buff}%`, Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.new(0.5, -10, 0, 18), TextSize = 13, TextColor3 = rgb(176, 226, 150),
				TextXAlignment = Enum.TextXAlignment.Right, Parent = f })
			local atual = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(52, 16), BackgroundColor3 = M.ouro,
				Visible = false, ZIndex = 4, Parent = f }, { canto(8) })
			texto({ Text = "ATUAL", Size = UDim2.fromScale(1, 1), TextSize = 11, TextColor3 = M.pedra, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = atual })
			f.MouseEnter:Connect(function()
				f.BackgroundColor3 = M.pedraClara:Lerp(Color3.new(1, 1, 1), 0.06)
			end)
			f.MouseLeave:Connect(function()
				f.BackgroundColor3 = M.pedraClara
			end)
			f.Activated:Connect(function()
				selecionar(c.id)
			end)
			cartas[c.id] = { quadro = f, traco = traco, escala = escala, atual = atual, raridade = r.id }
		end
	end

	-- ================================================================ embaixo: rerolls, rolar, comprar, regras
	local barra = painel({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, ALTURA_BARRA), Parent = corpo })
	texto({ Text = "REROLLS", Position = UDim2.fromOffset(18, 14), Size = UDim2.fromOffset(110, 16), TextSize = 12, TextColor3 = M.ouro, Parent = barra })
	Estilo.icone(Estilo.IMG.Dado, { Position = UDim2.fromOffset(14, 32), Size = UDim2.fromOffset(36, 36), Parent = barra })
	local textoRerolls = texto({ Text = "0", Position = UDim2.fromOffset(56, 30), Size = UDim2.fromOffset(72, 40), FontFace = FONTE_TITULO, TextSize = 30, TextColor3 = M.marmore,
		Parent = barra })
	local aviso = texto({ Text = "", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.new(1, 0, 0, 18), TextSize = 15, TextColor3 = M.vermelho,
		TextXAlignment = Enum.TextXAlignment.Center, Parent = barra })
	local function avisar(t: string)
		aviso.Text = t
		task.delay(3, function()
			if aviso.Text == t then
				aviso.Text = ""
			end
		end)
	end

	-- confirmação (quando a classe atual é lendária ou melhor)
	local confirmar = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.35, Visible = false, ZIndex = 20,
		Parent = corpo }, { canto(8) })
	local caixaConfirmar = painel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(520, 190), ZIndex = 21, Parent = confirmar })
	local textoConfirmar = texto({ Text = "", Position = UDim2.fromOffset(24, 20), Size = UDim2.new(1, -48, 0, 90), FontFace = FONTE_TITULO, TextSize = 19, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = M.marmore, ZIndex = 22, Parent = caixaConfirmar })
	local aoConfirmar: (() -> ())? = nil
	botaoGrego({ Text = "Rolar mesmo", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -8, 1, -20), Size = UDim2.fromOffset(200, 44), ZIndex = 22,
		Parent = caixaConfirmar }, rgb(120, 36, 30), M.vermelho, function()
		confirmar.Visible = false
		local fn = aoConfirmar
		aoConfirmar = nil
		if fn then
			fn()
		end
	end)
	botaoGrego({ Text = "Cancelar", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 8, 1, -20), Size = UDim2.fromOffset(200, 44), ZIndex = 22, Parent = caixaConfirmar },
		M.pedraClara, M.bronze, function()
		confirmar.Visible = false
		aoConfirmar = nil
	end)

	-- ================================================================ estado e atualização
	local function classeAtual(): Config.Classe?
		local id = player:GetAttribute("Classe")
		return Config.obter(if typeof(id) == "string" then id else nil)
	end

	local coresAura: { Color3 } = {}
	local function mostrarDetalhes()
		local atual = classeAtual()
		local c = Config.obter(selecionada) or atual
		local ehAtual = c ~= nil and atual ~= nil and c.id == atual.id
		etiqueta.Text = if not c then "SUA CLASSE" elseif ehAtual then "SUA CLASSE" else "PRÉVIA DO CATÁLOGO"
		if not c then
			nomeClasse.Text = "Sem classe ainda"
			iconeClasse.Image = ""
			textoRaridade.Text = "USE UM REROLL"
			textoRaridade.TextColor3 = M.apagado
			tracoPilula.Color = M.apagado
			for _, l in linhasAtributo do
				l.Text = "—"
			end
			textoAura.Text = "Role uma classe para ganhar bônus e, nas raras, uma aura."
		else
			local r = Config.raridade(c.raridade)
			nomeClasse.Text = c.nome
			iconeClasse.Image = c.icone
			textoRaridade.Text = r.nome:upper()
			textoRaridade.TextColor3 = r.cor:Lerp(M.marmore, 0.1)
			tracoPilula.Color = r.cor
			linhasAtributo[1].Text = `+{c.buff}%`
			linhasAtributo[2].Text = `+{c.estamina}`
			linhasAtributo[3].Text = `+{c.regen}/s`
			linhasAtributo[4].Text = Config.formatarChance(c.chance)
			local aura = Auras.definicao(c.id)
			textoAura.Text = if aura then `Aura — {aura.descricao}` else "Sem aura (comum)"
		end
		local aura = Auras.definicao(if c then c.id else nil)
		coresAura = if aura then aura.cores else {}
		for k, a in aneisHalo do
			a.BackgroundColor3 = if #coresAura > 0 then coresAura[math.min(k, #coresAura)] else M.pedra
			a.Visible = #coresAura > 0
		end
		semAura.Visible = #coresAura == 0
		botaoVer.Visible = aura ~= nil
		textoVer.Text = if c and not ehAtual then `Ver aura de {c.nome}` else "Ver aura no meu personagem"
		-- cartas: a atual com o selo, a selecionada maior e com o contorno claro
		for id, carta in cartas do
			carta.atual.Visible = atual ~= nil and id == atual.id
			local sel = c ~= nil and id == c.id
			local m = MOLDURAS[carta.raridade] or MOLDURAS.comum
			carta.traco.Color = if sel and not m.brilho then M.marmore else m.cor
			carta.traco.Thickness = if sel then m.grossura + 2 else m.grossura
			carta.escala.Scale = if sel then 1.04 else 1
		end
	end
	selecionar = function(id: string?)
		selecionada = id
		mostrarDetalhes()
	end

	local mostrando: string? = "-" -- classe já mostrada (durante a animação não troca: não estraga a surpresa)
	local function mostrar()
		local r = player:GetAttribute("Rerolls")
		textoRerolls.Text = tostring(if typeof(r) == "number" then r else 0)
		local classe = classeAtual()
		if animando or mostrando == (if classe then classe.id else nil) then
			return
		end
		local antiga = mostrando
		mostrando = if classe then classe.id else nil
		-- a seleção acompanha a classe nova (a não ser que esteja olhando outra carta)
		if selecionada == nil or selecionada == antiga then
			selecionada = mostrando
		end
		mostrarDetalhes()
		-- faixa do menu na cor da raridade
		if gradienteMenu then
			gradienteMenu:Destroy()
		end
		gradienteMenu = estilizar(faixaMenu, if classe then classe.raridade else "comum")
		textoMenu.Text = if classe then classe.nome else "Classe"
	end

	local function rolar()
		if animando then
			return
		end
		local r = player:GetAttribute("Rerolls")
		if typeof(r) ~= "number" or r <= 0 then
			avisar("Sem rerolls! Compre mais ao lado.")
			return
		end
		animando = true
		local ok, certo, resposta = pcall(function()
			return acao:InvokeServer("rolar")
		end)
		if not ok or not certo or typeof(resposta) ~= "string" then
			animando = false
			if ok and typeof(resposta) == "string" then
				avisar(resposta)
			end
			mostrar()
			return
		end
		sortearAnimado(resposta, function()
			mostrar()
		end)
	end

	botaoGrego({ Text = "ROLAR CLASSE", Position = UDim2.fromOffset(128, 14), Size = UDim2.fromOffset(220, ALTURA_BARRA - 28), FontFace = FONTE_TITULO, TextSize = 20,
		TextColor3 = rgb(40, 26, 12), Parent = barra }, M.ouro, M.bronzeEscuro, function()
		if animando then
			return
		end
		local atual = classeAtual()
		if atual and Config.raridade(atual.raridade).ordem >= 4 then
			textoConfirmar.Text = `Você vai trocar {atual.nome} ({Config.raridade(atual.raridade).nome}) por uma classe nova. Rolar mesmo?`
			aoConfirmar = rolar
			confirmar.Visible = true
			return
		end
		rolar()
	end)

	-- compra de rerolls (some onde rerolls pagos são proibidos)
	local caixaCompra = novo("Frame", { Position = UDim2.fromOffset(364, 14), Size = UDim2.fromOffset(250, ALTURA_BARRA - 28), BackgroundTransparency = 1, Parent = barra })
	for k, pacote in Config.PACOTES do
		botaoGrego({ Text = `+{pacote.quantidade} rerolls\nR$ {pacote.robux}`, Position = UDim2.fromOffset((k - 1) * 84, 0), Size = UDim2.new(0, 78, 1, 0), TextSize = 14,
			Parent = caixaCompra }, M.pedraClara, M.bronze, function()
			local ok, certo, resposta = pcall(function()
				return acao:InvokeServer("comprar", pacote.id)
			end)
			if ok and not certo and typeof(resposta) == "string" then
				avisar(resposta)
			end
		end)
	end
	local semCompra = texto({ Text = "Compra de rerolls indisponível na sua região", Position = UDim2.fromOffset(364, 14), Size = UDim2.fromOffset(250, ALTURA_BARRA - 28),
		TextWrapped = true, TextSize = 13, FontFace = FONTE_LEVE, TextColor3 = M.apagado, Visible = false, Parent = barra })
	local function politica()
		local bloqueado = player:GetAttribute("RerollsPagosBloqueados") ~= false
		caixaCompra.Visible = not bloqueado
		semCompra.Visible = player:GetAttribute("RerollsPagosBloqueados") == true
	end
	player:GetAttributeChangedSignal("RerollsPagosBloqueados"):Connect(politica)
	politica()
	texto({ Text = `COMO OBTER\n{Config.REROLLS_INICIAIS} rerolls grátis ao começar; mais com Robux. Cada reroll sorteia pelas chances do catálogo. Mítica ou melhor é anunciada no servidor.`,
		Position = UDim2.fromOffset(630, 12), Size = UDim2.new(1, -646, 1, -24), TextWrapped = true, TextSize = 12, FontFace = FONTE_LEVE, TextColor3 = M.apagado,
		TextYAlignment = Enum.TextYAlignment.Top, Parent = barra })

	-- ================================================================ prévia 3D (só com a janela aberta)
	local modelo: Model? = nil
	local function montarVista()
		if modelo then
			modelo:Destroy()
			modelo = nil
		end
		local c = player.Character
		if not c or not c:FindFirstChild("HumanoidRootPart") then
			return
		end
		local antes = c.Archivable
		c.Archivable = true
		local copia = c:Clone()
		c.Archivable = antes
		if not copia then
			return
		end
		for _, d in copia:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Light") or d:IsA("Sound") or d.Name == "AuraPes" then
				d:Destroy()
			end
		end
		local h = copia:FindFirstChildOfClass("Humanoid")
		if h then
			h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		copia:PivotTo(CFrame.new())
		copia.Parent = vista
		modelo = copia
		local cf, tamanho = copia:GetBoundingBox()
		local distancia = tamanho.Y / 2 / math.tan(math.rad(cameraVista.FieldOfView / 2)) * 1.0
		cameraVista.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, tamanho.Y * 0.04, -distancia), cf.Position)
	end

	local function faiscaNova(f: Faisca)
		f.x = 0.28 + math.random() * 0.44
		f.y = 0.75 + math.random() * 0.2
		f.vel = 0.12 + math.random() * 0.18
		f.total = 1.2 + math.random() * 1.2
		f.vida = f.total
		local cor = coresAura[math.random(1, math.max(#coresAura, 1))] or M.ouro
		f.quadro.BackgroundColor3 = cor
		local t = 3 + math.random(0, 3)
		f.quadro.Size = UDim2.fromOffset(t, t)
	end

	RunService.RenderStepped:Connect(function(dt: number)
		if not quadroJanela.Visible then
			return
		end
		local agora = os.clock()
		if modelo then
			modelo:PivotTo(CFrame.Angles(0, math.sin(agora * 0.5) * 0.7, 0)) -- de frente, virando de um lado para o outro
		end
		for k, a in aneisHalo do
			local pulso = 1 + math.sin(agora * 2 + k) * 0.04
			a.Size = UDim2.fromScale((1.15 - (k - 1) * 0.25) * pulso, (1.15 - (k - 1) * 0.25) * pulso)
		end
		for _, f in faiscas do
			if #coresAura == 0 then
				f.quadro.BackgroundTransparency = 1
				continue
			end
			f.vida -= dt
			if f.vida <= 0 then
				faiscaNova(f)
			end
			f.y -= f.vel * dt
			local t = f.vida / f.total
			f.quadro.Position = UDim2.fromScale(f.x + math.sin(agora * 2 + f.total * 5) * 0.01, f.y)
			f.quadro.BackgroundTransparency = 1 - math.sin(t * math.pi) * 0.85
		end
		for i = #brilhos, 1, -1 do
			local g = brilhos[i]
			if not g.Parent then
				table.remove(brilhos, i)
			else
				g.Rotation = (agora * 90) % 360
			end
		end
	end)

	quadroJanela:GetPropertyChangedSignal("Visible"):Connect(function()
		if quadroJanela.Visible then
			montarVista()
			selecionada = mostrando -- abre sempre na sua classe
			mostrarDetalhes()
		elseif modelo then
			modelo:Destroy()
			modelo = nil
		end
	end)

	player:GetAttributeChangedSignal("Classe"):Connect(mostrar)
	player:GetAttributeChangedSignal("Rerolls"):Connect(mostrar)
	mostrar()
end

return ClassesTela
