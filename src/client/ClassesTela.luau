--!strict
-- TELA DAS CLASSES (catálogo: src/shared/Classes.luau; o servidor sorteia: src/server/Classes.luau).
-- Na janela "Classe" (criada pela interface.client): sua classe, o botão de reroll, a compra de rerolls e a lista
-- de chances. Cada raridade tem um visual animado: comum cinza, rara azul, épica roxa, lendária dourada com
-- brilho passando, mítica rubi pulsando, god arco-íris girando, dev buraco negro girando.
-- O reroll: a roleta de cartas corre e vai parando na classe que o servidor sorteou; a revelação muda com a
-- raridade (raios, flash, confete, tremor, arco-íris; na dev o buraco negro engole a carta e explode).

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
	rotulo({ Text = classe.icone, Size = UDim2.new(1, 0, 0.42, 0), Position = UDim2.fromScale(0, 0.06), TextSize = if grande then 90 else 56, Parent = f })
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

-- a roleta
local PASSO = 160
local janelaRoleta = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(940, 210), BackgroundColor3 = COR.fundo,
	ClipsDescendants = true, Parent = palco }, { canto(16), borda(COR.ouro, 4) })
local faixa = novo("Frame", { Size = UDim2.fromOffset(10, 190), Position = UDim2.fromOffset(0, 10), BackgroundTransparency = 1, Parent = janelaRoleta })
local marcador = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, 250), BackgroundColor3 = COR.ouro,
	BorderSizePixel = 0, ZIndex = 5, Parent = palco }, { borda(Color3.new(0, 0, 0), 2) })
local seta = rotulo({ Text = "▼", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.5, -122), Size = UDim2.fromOffset(60, 40), TextColor3 = COR.ouro, TextSize = 40, ZIndex = 5, Parent = palco })
local tituloSorteio = rotulo({ Text = "🎲 SORTEANDO SUA CLASSE...", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 90), Size = UDim2.fromOffset(900, 60),
	TextColor3 = COR.ouro, TextSize = 52, Parent = palco })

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

-- cartas que aparecem passando na roleta: sorteadas com mais chance para as raras (só o visual; a de verdade é
-- a do servidor, posta no lugar onde a roleta para)
local PESOS_VISUAIS = { comum = 40, rara = 26, epica = 16, lendaria = 10, mitica = 5, god = 2.5, dev = 0.8 }
local function cartaVisual(): Config.Classe
	local total = 0
	for _, peso in PESOS_VISUAIS do
		total += peso
	end
	local u = math.random() * total
	local raridade = "comum"
	for id, peso in PESOS_VISUAIS do
		u -= peso
		if u <= 0 then
			raridade = id
			break
		end
	end
	local lista = {}
	for _, c in Config.LISTA do
		if c.raridade == raridade then
			table.insert(lista, c)
		end
	end
	return lista[math.random(1, #lista)]
end

-- ------------------------------------------------------------------ o sorteio animado
local CARTAS, VENCEDORA = 56, 48
local animando = false
local aoTerminar: (() -> ())? = nil

local function limparPalco()
	for _, f in faixa:GetChildren() do
		f:Destroy()
	end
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

local function revelar(classe: Config.Classe, vencedora: Frame)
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
		TweenService:Create(janelaRoleta, TweenInfo.new(1.1), { BackgroundTransparency = 1 }):Play()
		tremor = 2
		task.wait(1.2)
		TweenService:Create(buraco, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Size = UDim2.fromOffset(0, 0) }):Play()
		task.wait(0.35)
		piscar(rgb(220, 180, 255), 1)
		tremor = 2.5
	elseif ordem >= 5 then
		-- mítica e god: um instante de suspense, a carta treme e cresce
		tremor = 0.8
		TweenService:Create(vencedora, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Size = UDim2.fromOffset(170, 200) }):Play()
		task.wait(0.8)
	else
		task.wait(0.35)
	end
	janelaRoleta.Visible = false
	marcador.Visible = false
	seta.Visible = false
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
		textoGrande.Text = if ordem == 7 then "🌀 DEV 🌀" elseif ordem == 6 then "✨ GOD ✨" elseif ordem == 5 then "💎 MÍTICA! 💎" else "⭐ LENDÁRIA! ⭐"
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

-- roda a roleta até a classe "id" (a que o servidor sorteou) e mostra a revelação
local function sortearAnimado(id: string, depois: () -> ())
	local classe = Config.obter(id)
	if not classe then
		depois()
		return
	end
	animando = true
	aoTerminar = depois
	limparPalco()
	janelaRoleta.Visible = true
	janelaRoleta.BackgroundTransparency = 0
	marcador.Visible = true
	tituloSorteio.Visible = true
	seta.Visible = true
	tituloSorteio.Text = "🎲 SORTEANDO SUA CLASSE..."
	escalaRevelacao.Scale = 1
	tela.Enabled = true
	fundo.BackgroundTransparency = 1
	TweenService:Create(fundo, TweenInfo.new(0.3), { BackgroundTransparency = 0.35 }):Play()
	local vencedora: Frame? = nil
	for k = 1, CARTAS do
		local c = if k == VENCEDORA then classe else cartaVisual()
		local f = carta(faixa, c, Vector2.new(150, 190), false)
		f.Position = UDim2.fromOffset((k - 1) * PASSO, 0)
		f.AnchorPoint = Vector2.zero
		if k == VENCEDORA then
			vencedora = f
		end
	end
	-- a roleta começa na carta 3 e para com o marcador em algum lugar da vencedora
	local meio = janelaRoleta.Size.X.Offset / 2
	local inicio = meio - 75 - 2 * PASSO
	local fim = meio - 75 - (VENCEDORA - 1) * PASSO + math.random(-55, 55)
	faixa.Position = UDim2.fromOffset(inicio, 10)
	local tween = TweenService:Create(faixa, TweenInfo.new(5.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(fim, 10) })
	-- tique a cada carta que passa no marcador
	local ultima = 0
	local conexao = RunService.RenderStepped:Connect(function()
		local k = math.floor((meio - faixa.Position.X.Offset) / PASSO)
		if k ~= ultima then
			ultima = k
			som(SOM_TIQUE, 0.25, 1.6)
		end
	end)
	tween:Play()
	tween.Completed:Wait()
	conexao:Disconnect()
	local v = vencedora :: Frame
	-- a carta vencedora pula; a revelação vem depois
	v.AnchorPoint = Vector2.new(0.5, 0.5)
	v.Position = UDim2.fromOffset(v.Position.X.Offset + 75, 95)
	TweenService:Create(v, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(160, 200) }):Play()
	revelar(classe, v)
end

-- só a animação (não dá classe nenhuma: quem dá é o servidor); útil para ver o visual de cada raridade no Studio
ClassesTela.animar = sortearAnimado

-- ------------------------------------------------------------------ a janela "Classe"
function ClassesTela.montar(corpo: Frame, botaoMenu: TextButton, textoMenu: TextLabel)
	textoMenu.Size = UDim2.new(1, -84, 0, 30)
	textoMenu.Position = UDim2.fromOffset(74, 8)
	-- faixa da raridade embaixo do botão do menu
	local faixaMenu = novo("Frame", { Position = UDim2.new(0, 74, 1, -14), Size = UDim2.new(1, -86, 0, 8), Parent = botaoMenu }, { canto(4) })
	local gradienteMenu: UIGradient? = nil

	-- esquerda: sua classe, reroll e compra
	local esquerda = novo("Frame", { Size = UDim2.new(0, 300, 1, 0), BackgroundTransparency = 1, Parent = corpo })
	rotulo({ Text = "SUA CLASSE", Size = UDim2.new(1, 0, 0, 30), TextColor3 = COR.ouro, TextSize = 28, Parent = esquerda })
	local lugarCarta = novo("Frame", { Position = UDim2.fromOffset(0, 36), Size = UDim2.fromOffset(300, 220), BackgroundTransparency = 1, Parent = esquerda })
	local textoRerolls = rotulo({ Text = "", Position = UDim2.fromOffset(0, 264), Size = UDim2.new(1, 0, 0, 26), TextSize = 22, Parent = esquerda })
	local aviso = rotulo({ Text = "", Position = UDim2.fromOffset(0, 362), Size = UDim2.new(1, 0, 0, 22), TextSize = 18, TextColor3 = rgb(255, 150, 120), Parent = esquerda })
	local function avisar(texto: string)
		aviso.Text = texto
		task.delay(3, function()
			if aviso.Text == texto then
				aviso.Text = ""
			end
		end)
	end

	-- confirmação (quando a classe atual é lendária ou melhor)
	local confirmar = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.25, Visible = false, ZIndex = 20, Parent = corpo }, { canto(12) })
	local textoConfirmar = rotulo({ Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.4), Size = UDim2.fromOffset(560, 90), TextWrapped = true, TextSize = 28,
		ZIndex = 21, Parent = confirmar })
	local aoConfirmar: (() -> ())? = nil
	local sim = botao({ Text = "Rolar mesmo", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -10, 0.55, 0), Size = UDim2.fromOffset(200, 56), TextSize = 24, Parent = confirmar },
		COR.vermelho, function()
		confirmar.Visible = false
		local fn = aoConfirmar
		aoConfirmar = nil
		if fn then
			fn()
		end
	end)
	local nao = botao({ Text = "Cancelar", Position = UDim2.new(0.5, 10, 0.55, 0), Size = UDim2.fromOffset(200, 56), TextSize = 24, Parent = confirmar }, COR.fundoClaro, function()
		confirmar.Visible = false
		aoConfirmar = nil
	end)
	sim.ZIndex, nao.ZIndex = 21, 21
	for _, d in sim:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 22
		end
	end
	for _, d in nao:GetDescendants() do
		if d:IsA("GuiObject") then
			d.ZIndex = 22
		end
	end

	local mostrando: string? = "-" -- classe na carta (durante a animação não troca: não estraga a surpresa)
	local linhas: { [string]: Frame } = {}
	local function mostrar()
		local id = player:GetAttribute("Classe")
		local classe = Config.obter(if typeof(id) == "string" then id else nil)
		local r = player:GetAttribute("Rerolls")
		textoRerolls.Text = `🎲 Rerolls: {if typeof(r) == "number" then r else 0}`
		if animando or mostrando == (if classe then classe.id else nil) then
			return
		end
		mostrando = if classe then classe.id else nil
		for _, f in lugarCarta:GetChildren() do
			f:Destroy()
		end
		if classe then
			local f = carta(lugarCarta, classe, Vector2.new(300, 220), false)
			local buff = rotulo({ Text = Config.textoBonus(classe), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.new(1, -20, 0, 24),
				TextSize = 22, TextColor3 = rgb(170, 255, 160), Parent = f })
			local _ = buff
		else
			local f = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COR.fundoClaro, Parent = lugarCarta }, { canto(12), borda(COR.ouro, 2) })
			rotulo({ Text = "❔\nSem classe ainda\nUse um reroll!", Size = UDim2.new(1, -20, 1, -20), Position = UDim2.fromOffset(10, 10), TextSize = 30, Parent = f })
		end
		-- faixa do menu na cor da raridade
		if gradienteMenu then
			gradienteMenu:Destroy()
		end
		gradienteMenu = estilizar(faixaMenu, if classe then classe.raridade else "comum")
		textoMenu.Text = if classe then classe.nome else "Classe"
		-- destaca a linha da classe na lista de chances
		for cid, linha in linhas do
			linha.BackgroundTransparency = if classe and cid == classe.id then 0.2 else 1
		end
	end

	local function rolar()
		if animando then
			return
		end
		local r = player:GetAttribute("Rerolls")
		if typeof(r) ~= "number" or r <= 0 then
			avisar("Sem rerolls! Compre mais aqui embaixo.")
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

	botao({ Text = "🎲 REROLL", Position = UDim2.fromOffset(0, 294), Size = UDim2.fromOffset(300, 62), TextSize = 32, Parent = esquerda }, COR.azul, function()
		if animando then
			return
		end
		local atual = Config.obter(player:GetAttribute("Classe") :: string?)
		if atual and Config.raridade(atual.raridade).ordem >= 4 then
			textoConfirmar.Text = `Você vai trocar {atual.nome} ({Config.raridade(atual.raridade).nome}) por uma classe nova. Rolar mesmo?`
			aoConfirmar = rolar
			confirmar.Visible = true
			return
		end
		rolar()
	end)

	-- compra de rerolls (some onde rerolls pagos são proibidos)
	local caixaCompra = novo("Frame", { Position = UDim2.fromOffset(0, 388), Size = UDim2.new(1, 0, 0, 84), BackgroundTransparency = 1, Parent = esquerda })
	rotulo({ Text = "Comprar rerolls", Size = UDim2.new(1, 0, 0, 22), TextSize = 20, TextColor3 = COR.apagado, Parent = caixaCompra })
	for k, pacote in Config.PACOTES do
		botao({ Text = `+{pacote.quantidade} 🎲\nR$ {pacote.robux}`, Position = UDim2.fromOffset((k - 1) * 102, 26), Size = UDim2.fromOffset(96, 58), TextSize = 20, Parent = caixaCompra },
			COR.verde, function()
			local ok, certo, resposta = pcall(function()
				return acao:InvokeServer("comprar", pacote.id)
			end)
			if ok and not certo and typeof(resposta) == "string" then
				avisar(resposta)
			end
		end)
	end
	local semCompra = rotulo({ Text = "Compra de rerolls indisponível na sua região", Position = UDim2.fromOffset(0, 400), Size = UDim2.new(1, 0, 0, 40), TextWrapped = true,
		TextSize = 18, TextColor3 = COR.apagado, Visible = false, Parent = esquerda })
	local function politica()
		local bloqueado = player:GetAttribute("RerollsPagosBloqueados") ~= false
		caixaCompra.Visible = not bloqueado
		semCompra.Visible = player:GetAttribute("RerollsPagosBloqueados") == true
	end
	player:GetAttributeChangedSignal("RerollsPagosBloqueados"):Connect(politica)
	politica()

	-- direita: as chances de cada raridade e de cada classe
	local direita = novo("Frame", { Position = UDim2.fromOffset(320, 0), Size = UDim2.new(1, -320, 1, 0), BackgroundTransparency = 1, Parent = corpo })
	rotulo({ Text = "CHANCES", Size = UDim2.new(1, 0, 0, 30), TextColor3 = COR.ouro, TextSize = 28, Parent = direita })
	local lista = novo("ScrollingFrame", { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 1, -36), BackgroundColor3 = COR.fundoClaro, BackgroundTransparency = 0.3,
		ScrollBarThickness = 8, ScrollBarImageColor3 = COR.ouro, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), BorderSizePixel = 0, Parent = direita }, {
		canto(10),
		novo("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
		novo("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 14) }),
	})
	local ordemLinha = 0
	-- da mais rara para a mais comum
	for i = #Config.RARIDADES, 1, -1 do
		local r = Config.RARIDADES[i]
		ordemLinha += 1
		local traco = borda(Color3.new(1, 1, 1), 2)
		local cabeca = novo("Frame", { Size = UDim2.new(1, 0, 0, 36), LayoutOrder = ordemLinha, Parent = lista }, { canto(8), traco })
		estilizar(cabeca, r.id, traco)
		rotulo({ Text = r.nome:upper(), Size = UDim2.new(0.6, 0, 1, -6), Position = UDim2.fromOffset(10, 3), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 24,
			TextColor3 = Color3.new(1, 1, 1), Parent = cabeca })
		rotulo({ Text = Config.formatarChance(Config.chanceRaridade(r.id)), Size = UDim2.new(0.4, -12, 1, -6), Position = UDim2.new(0.6, 0, 0, 3),
			TextXAlignment = Enum.TextXAlignment.Right, TextSize = 24, TextColor3 = Color3.new(1, 1, 1), Parent = cabeca })
		for _, c in Config.LISTA do
			if c.raridade ~= r.id then
				continue
			end
			ordemLinha += 1
			local linha = novo("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundColor3 = r.cor, BackgroundTransparency = 1, LayoutOrder = ordemLinha, Parent = lista }, { canto(6) })
			rotulo({ Text = `{c.icone} {c.nome}`, Size = UDim2.new(0.46, -8, 1, -4), Position = UDim2.fromOffset(8, 2), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 19,
				TextColor3 = r.cor:Lerp(Color3.new(1, 1, 1), 0.35), Parent = linha })
			rotulo({ Text = Config.textoBonus(c), Size = UDim2.new(0.34, -4, 1, -6), Position = UDim2.new(0.46, 0, 0, 3), TextSize = 15, TextColor3 = rgb(170, 255, 160), Parent = linha })
			rotulo({ Text = Config.formatarChance(c.chance), Size = UDim2.new(0.22, -8, 1, -4), Position = UDim2.new(0.78, 0, 0, 2), TextXAlignment = Enum.TextXAlignment.Right,
				TextSize = 19, Parent = linha })
			linhas[c.id] = linha
		end
	end

	player:GetAttributeChangedSignal("Classe"):Connect(mostrar)
	player:GetAttributeChangedSignal("Rerolls"):Connect(mostrar)
	mostrar()
end

return ClassesTela
