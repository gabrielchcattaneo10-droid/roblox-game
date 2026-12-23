--!strict
-- A INVOCAÇÃO DE CLASSE (a animação do reroll). Só mostra: a classe já veio sorteada do servidor (src/server/Classes.luau).
-- O círculo tem três camadas independentes por raridade (externa, média, interna), desenhadas por tools/icones/circulos.py;
-- ids em docs/icones.md. Etapas: A início, B acúmulo, C invocação, D revelação, E fim (o jogador fecha).
-- Tudo se move por TweenService. O que é criado para uma invocação fica em "limpar" e some no fim: nenhum laço sobra ligado.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Classes"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local COR, novo, rotulo = Estilo.COR, Estilo.novo, Estilo.rotulo

local player = Players.LocalPlayer
local BRANCO = Color3.new(1, 1, 1)
local rgb = Color3.fromRGB
local Invocacao = {}

local function id(n: number): string
	return `rbxassetid://{n}`
end

-- cor = halo; clara = miolo das luzes; forca (1 a 7) = quanto a tela treme, brilha e solta faíscas
type Visual = { cor: Color3, clara: Color3, forca: number, externa: string, media: string, interna: string }
local VISUAL: { [string]: Visual } = {
	comum = { cor = rgb(224, 146, 78), clara = rgb(255, 236, 210), forca = 1, externa = id(128746962251422), media = id(110591223727705), interna = id(70526014594112) },
	rara = { cor = rgb(43, 164, 255), clara = rgb(232, 250, 255), forca = 2, externa = id(99368655716594), media = id(139663257141249), interna = id(76059168060756) },
	epica = { cor = rgb(168, 56, 255), clara = rgb(246, 230, 255), forca = 3, externa = id(129316244189796), media = id(112888246976512), interna = id(138233407998486) },
	lendaria = { cor = rgb(255, 178, 28), clara = rgb(255, 250, 224), forca = 4, externa = id(135661554030250), media = id(108566401086307), interna = id(132466214252282) },
	mitica = { cor = rgb(255, 52, 64), clara = rgb(255, 236, 220), forca = 5, externa = id(134276392350087), media = id(113524593011931), interna = id(127412820568671) },
	god = { cor = rgb(255, 194, 74), clara = BRANCO, forca = 6, externa = id(76402242231380), media = id(84444451851565), interna = id(123215756895264) },
	dev = { cor = rgb(154, 44, 255), clara = rgb(246, 228, 255), forca = 7, externa = id(125719329539506), media = id(116425082536147), interna = id(126237665634652) },
}
local FX = {
	brilho = id(74075317831781),
	raios = id(136563597646617),
	feixe = id(109814833260167),
	clarao = id(98764097917283),
	onda = id(108315180390477),
	faisca = id(96864786370172),
	chama = id(120900217629336),
	relampago1 = id(104371584556934),
	relampago2 = id(82462308209857),
	fragmentos = id(98284070524253), -- folha 2x2
}
-- sons sintetizados por tools/sons/invocacao.py (o trovão é o da Cutscene)
type Som = { id: string, volume: number }
local SONS: { [string]: Som } = {
	inicio = { id = id(88882977625084), volume = 0.6 },
	acumulo = { id = id(72956934234446), volume = 0.7 },
	impacto = { id = id(139347676616417), volume = 1 },
	trovao = { id = id(9126099928), volume = 0.9 },
	comum = { id = id(126303872460168), volume = 0.7 },
	rara = { id = id(99522616735229), volume = 0.75 },
	epica = { id = id(83680613128967), volume = 0.85 },
	lendaria = { id = id(108123882693311), volume = 0.9 },
	mitica = { id = id(72041385527830), volume = 1 },
	god = { id = id(109465924483060), volume = 1 },
	dev = { id = id(129444934787989), volume = 1 },
}
-- efeitos próprios de poucas classes (pontuais, de propósito)
local RAIO: { [string]: Color3 } = { Zeus = rgb(255, 226, 140), Thor = rgb(120, 190, 255) }
local PEDRAS: { [string]: boolean } = { Atlas = true, OCriador = true }

-- ------------------------------------------------------------------ a tela
local tela = novo("ScreenGui", { Name = "ClasseSorteio", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 900, Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local fundo = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(8, 6, 14), BackgroundTransparency = 1, Active = true, Parent = tela })
-- tudo é desenhado num palco de 1000x700 que se ajusta à tela (celular em pé inclusive: o círculo cabe na largura)
local palco = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(1000, 700), BackgroundTransparency = 1, Parent = tela })
local escalaPalco = novo("UIScale", { Parent = palco })
local function ajustar()
	local t = tela.AbsoluteSize
	if t.X > 0 and t.Y > 0 then
		escalaPalco.Scale = math.clamp(math.min(t.X / 660, t.Y / 720), 0.4, 2)
	end
end
tela:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajustar)
ajustar()
local flash = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = BRANCO, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 10, Parent = tela })

-- ------------------------------------------------------------------ ferramentas de uma invocação
local limpar: { Instance } = {}
local semFim: { Tween } = {} -- os tweens que repetem para sempre: cancelados no fim
local hudEscondido: ScreenGui? = nil

local function guardar<T>(i: T): T
	table.insert(limpar, i :: any)
	return i
end

local function animar(i: Instance, tempo: number, alvo: { [string]: any }, estilo: Enum.EasingStyle?, direcao: Enum.EasingDirection?, espera: number?): Tween
	local t = TweenService:Create(i, TweenInfo.new(tempo, estilo or Enum.EasingStyle.Quad, direcao or Enum.EasingDirection.Out, 0, false, espera or 0), alvo)
	t:Play()
	return t
end

local function imagem(pai: Instance, textura: string, lado: number, cor: Color3?, z: number?): ImageLabel
	return novo("ImageLabel", { Image = textura, BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(lado, lado), ImageColor3 = cor or BRANCO, ZIndex = z or 1, Parent = pai })
end

-- o som já ligado à saída, esperando o Play (carregado antes: entra junto com a imagem)
local function preparar(som: Som): AudioPlayer
	local saida = guardar(novo("AudioDeviceOutput", { Parent = tela }))
	local a = novo("AudioPlayer", { Asset = som.id, Volume = som.volume, Parent = saida })
	novo("Wire", { SourceInstance = a, TargetInstance = saida, Parent = a })
	return a
end

local function piscar(cor: Color3, forca: number, tempo: number)
	flash.BackgroundColor3 = cor
	flash.BackgroundTransparency = 1 - forca
	animar(flash, tempo, { BackgroundTransparency = 1 })
end

-- tremor curto que vai morrendo (px do palco)
local function tremer(forca: number)
	task.spawn(function()
		for k = 8, 1, -1 do
			local f = forca * k / 8
			animar(palco, 0.05, { Position = UDim2.new(0.5, (math.random() - 0.5) * 2 * f, 0.5, (math.random() - 0.5) * 2 * f) }, Enum.EasingStyle.Sine)
			task.wait(0.05)
		end
		palco.Position = UDim2.fromScale(0.5, 0.5)
	end)
end

-- uma peça voando de um ponto a outro (px a partir do centro do palco), que some sozinha
local function voar(peca: ImageLabel, de: Vector2, ate: Vector2, tempo: number, espera: number, entra: boolean)
	peca.Position = UDim2.new(0.5, de.X, 0.5, de.Y)
	peca.ImageTransparency = 1
	animar(peca, tempo * 0.3, { ImageTransparency = 0.1 }, nil, nil, espera)
	local t = animar(peca, tempo, { Position = UDim2.new(0.5, ate.X, 0.5, ate.Y), Rotation = peca.Rotation + math.random(-200, 200) }, Enum.EasingStyle.Quad,
		if entra then Enum.EasingDirection.In else Enum.EasingDirection.Out, espera)
	t.Completed:Once(function()
		animar(peca, 0.2, { ImageTransparency = 1 }).Completed:Once(function()
			peca:Destroy()
		end)
	end)
end

local function direcao(raio: number): Vector2
	local a = math.random() * math.pi * 2
	return Vector2.new(math.cos(a), math.sin(a)) * raio
end

-- faíscas: convergem para o centro (entra) ou explodem dele
local function faiscas(pai: Instance, v: Visual, quantas: number, duracao: number, entra: boolean)
	for _ = 1, quantas do
		local f = imagem(pai, FX.faisca, math.random(10, 30), v.cor:Lerp(v.clara, math.random()), 6)
		local perto, longe = direcao(20), direcao(math.random(280, 440))
		voar(f, if entra then longe else perto, if entra then perto else longe, 0.6 + math.random() * 0.5, math.random() * duracao, entra)
	end
end

local function onda(pai: Instance, v: Visual, lado: number, tempo: number, transparencia: number)
	local o = imagem(pai, FX.onda, 80, v.cor:Lerp(v.clara, 0.3), 2)
	o.ImageTransparency = transparencia
	animar(o, tempo, { Size = UDim2.fromOffset(lado, lado), ImageTransparency = 1 }).Completed:Once(function()
		o:Destroy()
	end)
end

-- o mundo atrás da tela escurecida: coluna de luz (Beam) e partículas no personagem + luz da câmera. Só neste cliente,
-- e tudo em "limpar": os efeitos ficam na câmera, o Lighting do jogo nunca é tocado.
local function mundo(v: Visual): (Beam?, ParticleEmitter?, BloomEffect, ColorCorrectionEffect)
	local camera = Workspace.CurrentCamera
	local bloom = guardar(novo("BloomEffect", { Intensity = 0, Size = 24, Threshold = 1.2, Parent = camera }))
	local tom = guardar(novo("ColorCorrectionEffect", { Parent = camera }))
	local personagem = player.Character
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
	if not raiz or not raiz:IsA("BasePart") then
		return nil, nil, bloom, tom
	end
	local base = guardar(novo("Part", { Name = "InvocacaoLuz", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(14, 14, 14),
		CFrame = CFrame.new(raiz.Position), Parent = Workspace }))
	local pe = novo("Attachment", { Position = Vector3.new(0, -4, 0), Parent = base })
	local topo = novo("Attachment", { Position = Vector3.new(0, 70, 0), Parent = base })
	local coluna = novo("Beam", { Attachment0 = pe, Attachment1 = topo, FaceCamera = true, Width0 = 7, Width1 = 7, LightEmission = 1, LightInfluence = 0, Enabled = false,
		Color = ColorSequence.new(v.cor:Lerp(v.clara, 0.4)), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) }), Parent = base })
	local pos = novo("ParticleEmitter", { Texture = FX.faisca, Rate = 12 + v.forca * 5, Lifetime = NumberRange.new(0.8, 1.2), Speed = NumberRange.new(5, 7), LightEmission = 1,
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Size = NumberSequence.new(0.5, 0.15), Color = ColorSequence.new(v.cor:Lerp(v.clara, 0.3)), Enabled = false, Parent = base })
	return coluna, pos, bloom, tom
end

-- ------------------------------------------------------------------ o círculo
type Camada = { quadro: ImageLabel, sentido: number, veloz: number } -- veloz: graus por segundo no auge
local TB, TC = 2, 1.2 -- segundos do acúmulo e da invocação

local function girar(c: Camada, etapa: string)
	local q = c.quadro
	local giro = c.sentido * c.veloz
	if etapa == "acumulo" then -- sai do lugar e acelera até "veloz"
		animar(q, TB, { Rotation = q.Rotation + giro * TB / 2 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	elseif etapa == "invocacao" then -- segue no auge
		animar(q, TC, { Rotation = q.Rotation + giro * TC }, Enum.EasingStyle.Linear)
	else -- freia e depois fica girando bem devagar até a tela fechar
		animar(q, 1.5, { Rotation = q.Rotation + giro * 0.75 }, Enum.EasingStyle.Quad).Completed:Once(function(estado)
			if estado == Enum.PlaybackState.Completed and q.Parent then
				local volta = TweenService:Create(q, TweenInfo.new(6000 / c.veloz, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), { Rotation = q.Rotation + c.sentido * 360 })
				table.insert(semFim, volta)
				volta:Play()
			end
		end)
	end
end

-- ------------------------------------------------------------------ a carta do resultado
local function carta(classe: Config.Classe, v: Visual): Frame
	local f = Estilo.painel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(400, 400), ZIndex = 7, Parent = palco }, 14)
	local traco = Estilo.borda(v.cor, 2)
	novo("Frame", { Position = UDim2.fromOffset(9, 9), Size = UDim2.new(1, -18, 1, -18), BackgroundTransparency = 1, Parent = f }, { Estilo.canto(8), traco })
	-- o contorno tem um brilho parado em diagonal (UIGradient), da cor ao claro
	novo("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, v.clara), ColorSequenceKeypoint.new(0.5, BRANCO), ColorSequenceKeypoint.new(1, v.clara) }), Rotation = 45, Parent = traco })
	local halo = imagem(f, FX.brilho, 260, v.cor)
	halo.Position, halo.ImageTransparency = UDim2.fromOffset(200, 105), 0.35
	Estilo.titulo({ Text = classe.nome, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 192), Size = UDim2.new(1, -44, 0, 66), TextColor3 = COR.marmore, TextWrapped = true,
		TextSize = 36, ZIndex = 2, Parent = f })
	Estilo.titulo({ Text = Estilo.maiusculas(Config.raridade(classe.raridade).nome), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 260), Size = UDim2.new(1, -44, 0, 30),
		TextColor3 = v.cor:Lerp(BRANCO, 0.25), TextSize = 26, ZIndex = 2, Parent = f })
	local linha = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 304), Size = UDim2.new(1, -36, 0, 72), BackgroundTransparency = 1, ZIndex = 2, Parent = f })
	for k, a in {
		{ img = Estilo.IMG.Forca, valor = `+{classe.buff}%`, nome = "Força" },
		{ img = Estilo.IMG.Estamina, valor = `+{classe.estamina}`, nome = "Estamina" },
		{ img = Estilo.IMG.Regen, valor = `+{(tostring(classe.regen):gsub("%.", ","))}/s`, nome = "Regeneração" },
	} do
		local x = (k - 1) / 3
		Estilo.icone(a.img, { Position = UDim2.new(x, 4, 0, 4), Size = UDim2.fromOffset(38, 38), Parent = linha })
		rotulo({ Text = a.valor, Position = UDim2.new(x, 46, 0, 4), Size = UDim2.new(1 / 3, -48, 0, 38), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 26, Parent = linha })
		rotulo({ Text = a.nome, Position = UDim2.new(x, 4, 0, 46), Size = UDim2.new(1 / 3, -8, 0, 22), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COR.apagado, TextSize = 18, Parent = linha })
	end
	return f
end

-- ------------------------------------------------------------------ a sequência
local rodando = false
local terminar: (() -> ())? = nil
local botaoOk: TextButton

local function encerrar()
	for _, t in semFim do
		t:Cancel()
	end
	table.clear(semFim)
	for _, i in limpar do
		i:Destroy()
	end
	table.clear(limpar)
	botaoOk.Visible = false
	tela.Enabled = false
	flash.BackgroundTransparency = 1
	if hudEscondido then
		hudEscondido.Enabled = true
		hudEscondido = nil
	end
	rodando = false
	local fn = terminar
	terminar = nil
	if fn then
		fn()
	end
end

botaoOk = Estilo.botao({ Text = "CONTINUAR", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 236), Size = UDim2.fromOffset(240, 62), TextSize = 28, Parent = palco }, COR.verde, function()
	if not botaoOk.Visible then
		return
	end
	botaoOk.Visible = false
	-- E: tudo se apaga junto e a interface volta
	animar(fundo, 0.3, { BackgroundTransparency = 1 })
	animar(escalaPalco, 0.3, { Scale = escalaPalco.Scale * 0.7 }, Enum.EasingStyle.Back, Enum.EasingDirection.In).Completed:Once(function()
		encerrar()
		ajustar()
	end)
end)
botaoOk.Visible = false
botaoOk.ZIndex = 9

local function sequencia(classe: Config.Classe, v: Visual, hud: ScreenGui?)
	local forca = v.forca
	-- ===== A: início
	fundo.BackgroundTransparency = 1
	palco.Position = UDim2.fromScale(0.5, 0.5)
	tela.Enabled = true
	ajustar()
	animar(fundo, 0.5, { BackgroundTransparency = 0.15 })
	local circulo = guardar(novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(640, 640), BackgroundTransparency = 1, Parent = palco }))
	local escala = novo("UIScale", { Scale = 0.05, Parent = circulo })
	local raios = imagem(circulo, FX.raios, 900, v.cor)
	raios.ImageTransparency = 1
	local camadas: { Camada } = {
		{ quadro = imagem(circulo, v.externa, 640, nil, 3), sentido = 1, veloz = 110 },
		{ quadro = imagem(circulo, v.media, 467, nil, 3), sentido = -1, veloz = 170 },
		{ quadro = imagem(circulo, v.interna, 288, nil, 3), sentido = 1, veloz = 280 },
	}
	local halo = imagem(circulo, FX.brilho, 330, v.cor, 2)
	local nucleo = imagem(circulo, FX.brilho, 170, v.clara, 4)
	halo.ImageTransparency, nucleo.ImageTransparency = 0.7, 0.6
	local efeitos = guardar(novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Parent = palco }))
	-- as imagens carregam antes de aparecer (no máximo 2 s de espera, com a tela já escurecendo)
	local feixe = imagem(efeitos, FX.feixe, 10, nil, 4)
	novo("UIGradient", { Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, v.cor), ColorSequenceKeypoint.new(0.36, v.cor), ColorSequenceKeypoint.new(0.47, BRANCO),
		ColorSequenceKeypoint.new(0.53, BRANCO), ColorSequenceKeypoint.new(0.64, v.cor), ColorSequenceKeypoint.new(1, v.cor) }), Parent = feixe })
	local clarao = imagem(efeitos, FX.clarao, 300, v.cor:Lerp(v.clara, 0.7), 5)
	feixe.Size, feixe.ImageTransparency, clarao.ImageTransparency = UDim2.fromOffset(0, 1500), 1, 1
	local corRaio = RAIO[classe.id]
	local somInicio, somAcumulo, somImpacto, somRevela = preparar(SONS.inicio), preparar(SONS.acumulo), preparar(SONS.impacto), preparar(SONS[classe.raridade])
	local somTrovao = if corRaio then preparar(SONS.trovao) else nil
	local pronto = false
	task.spawn(function()
		ContentProvider:PreloadAsync({ circulo, efeitos, somInicio, somAcumulo, somImpacto, somRevela })
		pronto = true
	end)
	local limite = os.clock() + 2
	task.wait(0.3)
	while not pronto and os.clock() < limite do
		task.wait()
	end
	if hud and hud.Enabled then
		hud.Enabled = false
		hudEscondido = hud
	end
	local coluna, particulas, bloom, tom = mundo(v)
	somInicio:Play()
	animar(escala, 0.75, { Scale = 1 }, Enum.EasingStyle.Back)
	task.wait(0.75)

	-- ===== B: acúmulo de energia
	somAcumulo:Play()
	for _, c in camadas do
		girar(c, "acumulo")
	end
	local pulso = TweenService:Create(camadas[3].quadro, TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { ImageTransparency = 0.35 })
	table.insert(semFim, pulso)
	pulso:Play()
	animar(raios, TB, { ImageTransparency = 0.45, Rotation = 40 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	animar(halo, TB, { ImageTransparency = 0.1, Size = UDim2.fromOffset(460, 460) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	animar(nucleo, TB, { ImageTransparency = 0, Size = UDim2.fromOffset(230, 230) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	animar(bloom, TB, { Intensity = 0.5 })
	animar(tom, TB, { Saturation = -0.3, TintColor = BRANCO:Lerp(v.cor, 0.3) })
	if particulas then
		particulas.Enabled = true
	end
	faiscas(efeitos, v, 14 + forca * 5, TB - 0.4, true)
	for k = 1, 3 do
		onda(circulo, v, 560 + k * 60, 0.6, 0.65 - k * 0.1)
		escala.Scale = 1.015 + k * 0.01
		animar(escala, 0.5, { Scale = 1 })
		if k == 2 and classe.raridade == "epica" then -- as labaredas do anel de fogo
			for i = 1, 12 do
				local a = math.rad(i * 30)
				local chama = imagem(efeitos, FX.chama, math.random(60, 100), v.cor:Lerp(v.clara, 0.25))
				voar(chama, Vector2.new(math.cos(a), math.sin(a)) * 255, Vector2.new(math.cos(a), math.sin(a)) * 270 - Vector2.new(0, 110), 0.8, math.random() * 0.5, false)
			end
		end
		task.wait(TB / 3)
	end

	-- ===== C: invocação
	for _, c in camadas do
		girar(c, "invocacao")
	end
	faiscas(efeitos, v, 8 + forca * 3, 0.15, true)
	animar(nucleo, 0.45, { Size = UDim2.fromOffset(120, 120) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In) -- prende a respiração...
	task.wait(0.45)
	somImpacto:Play() -- ...e solta
	if coluna then
		coluna.Enabled = true
	end
	feixe.ImageTransparency = 0
	animar(feixe, 0.14, { Size = UDim2.fromOffset(210 + forca * 22, 1500) })
	animar(nucleo, 0.18, { Size = UDim2.fromOffset(340, 340) })
	clarao.ImageTransparency = 0
	animar(clarao, 0.35, { Size = UDim2.fromOffset(1200 + forca * 60, 1200 + forca * 60) })
	animar(clarao, 0.8, { ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	onda(circulo, v, 1250, 0.7, 0)
	piscar(v.cor:Lerp(v.clara, 0.6), 0.1 + forca * 0.06, 0.6)
	tremer(3 + forca * 2.2)
	bloom.Intensity = 1.2
	animar(bloom, 0.9, { Intensity = 0.2 })
	if corRaio and somTrovao then
		-- o relâmpago atravessa a composição em dois golpes, com o trovão
		somTrovao:Play()
		task.spawn(function()
			for k, textura in { FX.relampago1, FX.relampago2 } do
				local r = imagem(efeitos, textura, 10, corRaio:Lerp(BRANCO, 0.5), 7)
				r.Size, r.Position = UDim2.fromOffset(480, 960), UDim2.new(0.5, if k == 1 then -40 else 60, 0.5, -60)
				piscar(BRANCO, 0.4, 0.25)
				tom.Brightness = 0.3
				animar(tom, 0.4, { Brightness = 0 })
				for _, t in { 0, 0.7, 0.05, 1 } do
					animar(r, 0.09, { ImageTransparency = t }, Enum.EasingStyle.Linear)
					task.wait(0.09)
				end
				r:Destroy()
			end
		end)
	end
	if PEDRAS[classe.id] then
		for k = 1, 14 do
			local p = imagem(efeitos, FX.fragmentos, math.random(34, 80), if classe.id == "OCriador" then rgb(170, 140, 210) else BRANCO, 6)
			p.ImageRectSize, p.ImageRectOffset = Vector2.new(256, 256), Vector2.new(k % 2 * 256, k // 2 % 2 * 256)
			p.Rotation = math.random(0, 360)
			voar(p, direcao(60), direcao(math.random(300, 480)), 0.9 + math.random() * 0.4, 0, false)
		end
	end
	task.wait(TC - 0.45)

	-- ===== D: revelação
	pulso:Cancel()
	for _, c in camadas do
		girar(c, "fim")
		animar(c.quadro, 0.7, { ImageTransparency = 0.5 })
	end
	animar(escala, 0.9, { Scale = 1.04 })
	animar(feixe, 0.4, { Size = UDim2.fromOffset(0, 1500), ImageTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	animar(nucleo, 0.5, { ImageTransparency = 1 })
	animar(halo, 0.8, { ImageTransparency = 0.45 })
	animar(raios, 0.8, { ImageTransparency = if forca >= 4 then 0.4 else 0.75 })
	if particulas then
		particulas.Enabled = false
	end
	if coluna then
		animar(coluna, 0.5, { Width0 = 0, Width1 = 0 })
	end
	animar(tom, 0.8, { Saturation = 0, TintColor = BRANCO })
	somRevela:Play()
	-- o símbolo da classe nasce no centro e sobe para o alto da carta, que abre atrás dele
	local simbolo = guardar(imagem(palco, classe.icone, 170, nil, 8))
	local escalaSimbolo = novo("UIScale", { Scale = 0, Parent = simbolo })
	simbolo.Rotation = -20
	animar(simbolo, 0.45, { Rotation = 0 }, Enum.EasingStyle.Back)
	animar(escalaSimbolo, 0.45, { Scale = 1.35 }, Enum.EasingStyle.Back)
	if forca >= 3 then
		faiscas(efeitos, v, 6 + forca * 4, 0.1, false)
	end
	task.wait(if forca >= 5 then 0.95 else 0.6)
	local f = guardar(carta(classe, v))
	local escalaCarta = novo("UIScale", { Scale = 0.55, Parent = f })
	f.Position = UDim2.new(0.5, 0, 0.5, 60)
	animar(escalaCarta, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
	animar(f, 0.5, { Position = UDim2.fromScale(0.5, 0.5) })
	animar(escalaSimbolo, 0.5, { Scale = 1 })
	animar(simbolo, 0.5, { Position = UDim2.new(0.5, 0, 0.5, -95) })
	task.wait(if forca >= 6 then 1.4 else 0.7)
	botaoOk.Visible = true
end

-- mostra a invocação até a classe "idClasse" (a que o servidor sorteou). "hud" some durante a animação e volta no fim.
-- Não dá classe nenhuma: serve também para ver o visual de cada raridade no Studio.
function Invocacao.animar(idClasse: string, depois: () -> (), hud: ScreenGui?)
	local classe = Config.obter(idClasse)
	if not classe or rodando then
		depois()
		return
	end
	rodando = true
	terminar = depois
	local ok, erro = pcall(sequencia, classe, VISUAL[classe.raridade] or VISUAL.comum, hud)
	if not ok then -- nunca deixa o jogador preso atrás da tela
		warn("[Invocacao] " .. tostring(erro))
		encerrar()
	end
end

return Invocacao
