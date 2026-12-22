--!strict
-- EVENTO "ESPADA NA AREIA" na tela (o servidor é src/server/Evento.luau e só ele conta ponto: aqui só se pede
-- "puxar" e se mostra o que ele publica nos atributos):
--   tela de carregamento ao entrar no coliseu (espera as peças chegarem e monta a plateia: src/client/Plateia.luau)
--   contagem 3, 2, 1 e o GO (a plateia explode e o guerreiro grita), tempo, pontos, barra do puxão, placar, pódio
--   animação de todos os jogadores: agachado, as duas mãos na guarda da espada, fazendo força; cada clique é
--   um tranco e a espada sobe um pouco da areia (parado, ela afunda de novo). Quando sai: ergue a espada acima
--   da cabeça (ela vira de ponta para cima), mostra para a plateia e crava de volta levantando areia.
--   areia no ar o tempo todo na arena, poeira na espada fazendo força e uma explosão de areia ao cravar.
-- A espada segue as mãos: cada tela move a sua cópia; o servidor nunca a mexe.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Evento"))
local Forma = require(Shared:WaitForChild("ColiseuForma"))
local Loja = require(Shared:WaitForChild("Loja"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local Plateia = require(script.Parent:WaitForChild("Plateia"))
local Cutscene = require(script.Parent:WaitForChild("Cutscene"))
local COR = Estilo.COR
local novo, canto, borda, rotulo, botao = Estilo.novo, Estilo.canto, Estilo.borda, Estilo.rotulo, Estilo.botao
local IMG = Estilo.IMG

local acao = ReplicatedStorage:WaitForChild("EventoAcao") :: RemoteEvent
local resultadoEvento = ReplicatedStorage:WaitForChild("EventoResultado") :: RemoteEvent
local player = Players.LocalPlayer

local SOM_BIPE = "rbxassetid://7743999789"
local SOM_GRITO = "rbxassetid://7393651770" -- grito de guerra (charge war cry)
local SOM_LAMINA = "rbxassetid://9113453966" -- lâmina raspando (a espada saindo)

-- ------------------------------------------------------------------ pose (graus)
-- s = quanto a espada já subiu (0 a 1): agachado e inclinado no começo, quase em pé quando ela está saindo
local AGACHA = { de = 44, ate = 20 } -- meia-dobra do joelho
local INCLINA = { de = -30, ate = -10 } -- tronco para a frente
local BRACO = { de = 50, ate = 64 } -- braços para a frente (as mãos sobem com a espada)
local DENTRO = 42 -- mãos juntas na guarda
local COTOVELO = 14
local ABRE_PERNAS = 9
-- erguida: quase em pé, inclinado para trás, braços para o alto
local ERGUIDA = { agacha = 6, inclina = 10, braco = 172, dentro = 16, cotovelo = 6 }
-- fases da vitória (fração do TEMPO_VITORIA): arranca, segura no alto, crava, volta ao normal
local ARRANCA, SEGURA_ATE, CRAVA_ATE = 0.16, 0.6, 0.74

-- ------------------------------------------------------------------ tela
local tela = novo("ScreenGui", { Name = "EventoPartida", ResetOnSpawn = false, IgnoreGuiInset = true, Enabled = false, DisplayOrder = 5,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local raiz = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = tela })
local escala = novo("UIScale", { Parent = raiz })
local function ajustar()
	local camera = Workspace.CurrentCamera
	if camera then
		escala.Scale = math.clamp(camera.ViewportSize.Y / 900, 0.6, 1.25)
		raiz.Size = UDim2.fromScale(1 / escala.Scale, 1 / escala.Scale)
	end
end
ajustar()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustar)
end

-- área de clique (a tela inteira, embaixo de tudo): cada clique ou toque puxa
local areaClique = novo("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Visible = false, Parent = raiz })

local topo = Estilo.painel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 84), Size = UDim2.fromOffset(440, 74), Parent = raiz }, 12)
for lado = 0, 1 do -- espadas nas pontas do painel
	Estilo.icone(IMG.Espadas, { AnchorPoint = Vector2.new(lado, 0.5), Position = UDim2.new(lado, if lado == 0 then 10 else -10, 0.5, 0), Size = UDim2.fromOffset(46, 46), Parent = topo })
end
local tituloFase = Estilo.titulo({ Text = "", Size = UDim2.new(1, -120, 0, 30), Position = UDim2.fromOffset(60, 6), TextSize = 24, Parent = topo })
local textoTempo = rotulo({ Text = "", Size = UDim2.new(1, -120, 0, 32), Position = UDim2.fromOffset(60, 37), TextSize = 30, Parent = topo })

local botaoSair = botao({ Text = "Voltar para a academia", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -30), Size = UDim2.fromOffset(280, 52),
	TextSize = 20, Parent = raiz }, COR.vinho, function()
	acao:FireServer("sair")
end)

-- contagem grande no meio da tela (3, 2, 1, GO!)
local contagem = rotulo({ Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(700, 220), TextColor3 = COR.ouro,
	TextSize = 200, Visible = false, Parent = raiz })
local escalaContagem = novo("UIScale", { Parent = contagem })
local tracoContagem = contagem:FindFirstChildOfClass("UIStroke") :: UIStroke
tracoContagem.Thickness = 6
tracoContagem.Transparency = 0

-- embaixo: pontos, a barra do puxão e a dica
local baixo = novo("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(460, 150), BackgroundTransparency = 1,
	Visible = false, Parent = raiz })
local textoPontos = rotulo({ Text = "0", Size = UDim2.new(1, 0, 0, 64), TextColor3 = COR.ouro, TextSize = 60, Parent = baixo })
Estilo.icone(IMG.Espadas, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, -50, 0, 32), Size = UDim2.fromOffset(56, 56), Parent = baixo })
local escalaPontos = novo("UIScale", { Parent = textoPontos })
local trilho = novo("Frame", { Position = UDim2.fromOffset(20, 72), Size = UDim2.new(1, -40, 0, 26), BackgroundColor3 = Color3.fromRGB(24, 18, 14), Parent = baixo },
	{ canto(13), borda(COR.ouro, 2) })
local barra = novo("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COR.laranja, Parent = trilho }, {
	canto(13),
	novo("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(230, 120, 40)) }),
})
-- depois da cutscene, com a câmera fixa: o chamado grande até o primeiro clique
local chamado = rotulo({ Text = "CLIQUE PARA ERGUER A ESPADA", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -185), Size = UDim2.fromOffset(900, 70),
	TextColor3 = COR.ouro, TextSize = 56, Visible = false, Parent = raiz })
local escalaChamado = novo("UIScale", { Parent = chamado })
local clicouNaPartida = false
local dica = rotulo({ Text = "Clique ou toque rápido para puxar! (E)  Parou, ela afunda!", Position = UDim2.fromOffset(-40, 106), Size = UDim2.new(1, 80, 0, 30), TextSize = 22, Parent = baixo })

-- placar da partida (direita)
local placar = novo("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 480), Size = UDim2.fromOffset(250, 40), AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = COR.fundo, BackgroundTransparency = 0.08, Visible = false, Parent = raiz }, {
	canto(10),
	borda(COR.bronze, 3),
	novo("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
	novo("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local cabecaPlacar = novo("Frame", { Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, LayoutOrder = 0, Parent = placar })
Estilo.icone(IMG.Trofeu, { Size = UDim2.fromOffset(28, 28), Position = UDim2.new(0.5, -70, 0, 0), Parent = cabecaPlacar })
Estilo.titulo({ Text = "PLACAR", Size = UDim2.fromOffset(110, 26), Position = UDim2.new(0.5, -38, 0, 1), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 22, Parent = cabecaPlacar })
local linhasPlacar: { TextLabel } = {}
for k = 1, 6 do
	linhasPlacar[k] = rotulo({ Text = "", Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20, LayoutOrder = k, Visible = false, Parent = placar })
end

-- pódio do fim
local podio = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(480, 120), AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = COR.fundo, Visible = false, Parent = raiz }, {
	canto(12),
	borda(COR.bronze, 4),
	novo("UIPadding", { PaddingTop = UDim.new(0, 14), PaddingBottom = UDim.new(0, 16), PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }),
	novo("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }),
})

-- tela de carregamento do coliseu (por cima de tudo)
local telaCarga = novo("ScreenGui", { Name = "CarregandoColiseu", ResetOnSpawn = false, IgnoreGuiInset = true, Enabled = false, DisplayOrder = 950, Parent = player.PlayerGui })
local fundoCarga = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(28, 20, 16), Parent = telaCarga }, {
	novo("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(120, 60, 30), Color3.fromRGB(20, 14, 10)), Rotation = 90 }),
})
local miolo = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(640, 300), BackgroundTransparency = 1, Parent = fundoCarga })
novo("UIScale", { Parent = miolo })
local iconeCarga = Estilo.icone(IMG.Espadas, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(90, 90), Parent = miolo })
Estilo.titulo({ Text = "ENTRANDO NO COLISEU", Position = UDim2.fromOffset(0, 96), Size = UDim2.new(1, 0, 0, 52), TextColor3 = COR.ouro, TextSize = 48, Parent = miolo })
local fraseCarga = rotulo({ Text = "", Position = UDim2.fromOffset(0, 156), Size = UDim2.new(1, 0, 0, 30), TextColor3 = COR.texto, TextSize = 24, Parent = miolo })
local trilhoCarga = novo("Frame", { Position = UDim2.fromOffset(60, 206), Size = UDim2.new(1, -120, 0, 24), BackgroundColor3 = Color3.fromRGB(20, 14, 10), Parent = miolo },
	{ canto(12), borda(COR.ouro, 2) })
local barraCarga = novo("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COR.ouro, Parent = trilhoCarga }, {
	canto(12),
	novo("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 230, 140), Color3.fromRGB(220, 150, 50)) }),
})
local FRASES_CARGA = { "Espalhando a areia...", "Afiando as espadas...", "Enchendo a arquibancada...", "Acendendo as tochas...", "Chamando o imperador..." }

-- sons da tela (bipe, grito, lâmina)
local saidaSom = novo("AudioDeviceOutput", { Parent = tela })
local function som(id: string, volume: number): AudioPlayer
	local a = novo("AudioPlayer", { Asset = id, Volume = volume, Parent = tela })
	novo("Wire", { SourceInstance = a, TargetInstance = saidaSom, Parent = tela })
	return a
end
local bipe = som(SOM_BIPE, 0.8)
local grito = som(SOM_GRITO, 1.6)
local lamina = som(SOM_LAMINA, 0.7)
local function tocar(a: AudioPlayer)
	a.TimePosition = 0
	a:Play()
end

local MEDALHAS = { IMG.Ouro, IMG.Prata, IMG.Bronze }
local CORES_LUGAR = { COR.ouro, Color3.fromRGB(210, 214, 222), Color3.fromRGB(214, 140, 80) }

resultadoEvento.OnClientEvent:Connect(function(lista: unknown)
	if typeof(lista) ~= "table" then
		return
	end
	for _, filho in podio:GetChildren() do
		if filho:IsA("TextLabel") or filho:IsA("Frame") then
			filho:Destroy()
		end
	end
	local cabeca = novo("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = 0, Parent = podio })
	for lado = 0, 1 do
		Estilo.icone(IMG.Espadas, { AnchorPoint = Vector2.new(lado, 0), Position = UDim2.fromScale(lado, 0), Size = UDim2.fromOffset(40, 40), Parent = cabeca })
	end
	Estilo.titulo({ Text = "FIM DO EVENTO", Size = UDim2.new(1, -100, 0, 40), Position = UDim2.fromOffset(50, 0), TextSize = 32, Parent = cabeca })
	for k, item in lista :: { any } do
		if k > 8 then
			break
		end
		local meu = item.id == player.UserId
		local linha = novo("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = if meu then COR.fundoClaro else COR.fundo, LayoutOrder = k, Parent = podio }, { canto(8) })
		if MEDALHAS[k] then
			Estilo.icone(MEDALHAS[k], { Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(6, 3), Parent = linha })
		else
			rotulo({ Text = `{k}º`, Size = UDim2.fromOffset(32, 30), Position = UDim2.fromOffset(6, 4), TextColor3 = COR.apagado, TextSize = 20, Parent = linha })
		end
		rotulo({ Text = item.nome, Size = UDim2.new(0.55, -42, 1, -6), Position = UDim2.fromOffset(44, 3),
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = CORES_LUGAR[k] or COR.texto, TextSize = 22, Parent = linha })
		Estilo.icone(IMG.Espadas, { Size = UDim2.fromOffset(24, 24), Position = UDim2.new(0.55, 0, 0.5, -12), Parent = linha })
		rotulo({ Text = `{item.pontos}`, Size = UDim2.new(0.18, -26, 1, -6), Position = UDim2.new(0.55, 26, 0, 3), TextSize = 22, Parent = linha })
		rotulo({ Text = if item.premio > 0 then "+$ " .. Loja.formatar(item.premio) else "-", Size = UDim2.new(0.27, -8, 1, -6), Position = UDim2.new(0.73, 0, 0, 3),
			TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COR.dinheiro, TextSize = 22, Parent = linha })
	end
	podio.Visible = true
	Plateia.explosao("vibra", 2)
	local s = novo("UIScale", { Scale = 0.6, Parent = podio })
	TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(Config.RESULTADO, function()
		podio.Visible = false
		s:Destroy()
	end)
end)

-- ------------------------------------------------------------------ clique
local ultimoEnvio = 0
local function pedirPuxar()
	if Workspace:GetAttribute("EventoFase") ~= "jogo" or not player:GetAttribute("NoEvento") then
		return
	end
	local agora = os.clock()
	if agora - ultimoEnvio < 1 / Config.CLIQUES_POR_SEGUNDO then
		return
	end
	ultimoEnvio = agora
	clicouNaPartida = true
	acao:FireServer("puxar")
end
areaClique.Activated:Connect(pedirPuxar)
UserInputService.InputBegan:Connect(function(entrada: InputObject, processado: boolean)
	if processado then
		return
	end
	if entrada.KeyCode == Enum.KeyCode.E or entrada.KeyCode == Enum.KeyCode.ButtonR2 or entrada.KeyCode == Enum.KeyCode.ButtonA then
		pedirPuxar()
	end
end)

-- ------------------------------------------------------------------ carregamento do coliseu e plateia
local carregando = false
local function carregarColiseu()
	if carregando or Plateia.montada() then
		return
	end
	carregando = true
	telaCarga.Enabled = true
	fundoCarga.BackgroundTransparency = 0
	barraCarga.Size = UDim2.fromScale(0, 1)
	local inicio = os.clock()
	local fraseAtual = 1
	local girando = true
	task.spawn(function()
		while girando do
			fraseCarga.Text = FRASES_CARGA[fraseAtual]
			fraseAtual = fraseAtual % #FRASES_CARGA + 1
			iconeCarga.Rotation = 0
			TweenService:Create(iconeCarga, TweenInfo.new(0.9, Enum.EasingStyle.Back), { Rotation = 360 }):Play()
			task.wait(1.1)
		end
	end)
	local function mostrar(p: number)
		TweenService:Create(barraCarga, TweenInfo.new(0.2), { Size = UDim2.fromScale(math.clamp(p, 0, 1), 1) }):Play()
	end
	-- 1) as peças do coliseu chegarem (até 15 s)
	local total = Workspace:GetAttribute("ColiseuPecas")
	while os.clock() - inicio < 15 do
		local coliseu = Workspace:FindFirstChild("Coliseu")
		local tem = if coliseu then #coliseu:GetDescendants() else 0
		local alvo = if typeof(total) == "number" and total > 0 then total else 1
		mostrar(math.min(tem / alvo, 1) * 0.55)
		local personagem = player.Character
		local raizParte = personagem and personagem:FindFirstChild("HumanoidRootPart")
		local perto = raizParte and raizParte:IsA("BasePart") and (raizParte.Position - Forma.CENTRO).Magnitude < 300
		if tem >= alvo * 0.95 and perto then
			break
		end
		task.wait(0.15)
	end
	-- 2) a plateia (montada aqui, aos poucos)
	Plateia.montar(function(p: number)
		mostrar(0.55 + p * 0.4)
	end)
	-- 3) os sons prontos e um tempinho para a tela desenhar tudo
	pcall(function()
		local lista: { Instance } = { bipe, grito, lamina }
		for _, a in Cutscene.audios() do
			table.insert(lista, a)
		end
		ContentProvider:PreloadAsync(lista)
	end)
	mostrar(1)
	while os.clock() - inicio < 2.5 do
		task.wait(0.1)
	end
	girando = false
	local t = TweenService:Create(fundoCarga, TweenInfo.new(0.5), { BackgroundTransparency = 1 })
	for _, d in miolo:GetDescendants() do
		if d:IsA("TextLabel") then
			TweenService:Create(d, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			local traco = d:FindFirstChildOfClass("UIStroke")
			if traco then
				TweenService:Create(traco, TweenInfo.new(0.4), { Transparency = 1 }):Play()
			end
		elseif d:IsA("Frame") then
			TweenService:Create(d, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, TweenInfo.new(0.4), { Transparency = 1 }):Play()
		end
	end
	t:Play()
	t.Completed:Wait()
	telaCarga.Enabled = false
	-- deixa tudo pronto para a próxima vez
	for _, d in miolo:GetDescendants() do
		if d:IsA("TextLabel") then
			d.TextTransparency = 0
			local traco = d:FindFirstChildOfClass("UIStroke")
			if traco then
				traco.Transparency = 0.35
			end
		elseif d:IsA("Frame") then
			d.BackgroundTransparency = 0
		elseif d:IsA("UIStroke") then
			d.Transparency = 0
		end
	end
	carregando = false
end

-- areia no ar: poeira fina andando com o vento pela arena toda (só na tela de quem está lá)
local poeira: BasePart? = nil
local function ligarPoeira(ligar: boolean)
	if ligar and not poeira then
		local p = novo("Part", { Name = "PoeiraArena", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1,
			Size = Vector3.new(Forma.A * 1.8, 1, Forma.B * 1.8), CFrame = CFrame.new(Forma.CENTRO + Vector3.new(0, 1.5, 0)), Parent = Workspace })
		novo("ParticleEmitter", {
			Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(Color3.fromRGB(226, 196, 150)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 9) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.82), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(5, 8), Rate = 14, Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(80, 80),
			Acceleration = Vector3.new(2.5, 0.3, 1), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20),
			EmissionDirection = Enum.NormalId.Top, Parent = p,
		})
		poeira = p
	elseif not ligar and poeira then
		poeira:Destroy()
		poeira = nil
	end
end

-- ------------------------------------------------------------------ animação de cada jogador no coliseu
type Junta = { obj: Motor6D | AnimationConstraint }
type Estado = {
	personagem: Model,
	juntas: { [string]: Junta },
	espada: Model,
	pecas: { { parte: BasePart, offset: CFrame, original: CFrame } },
	guarda: BasePart,
	luz: PointLight?,
	pontos: number,
	progresso: number, -- o que o servidor diz
	sobe: number, -- o que aparece (vai atrás do progresso, suave)
	puxou: number, -- os.clock() do último ponto
	treme: number,
	cravou: boolean, -- já fez a areia subir nesta vitória
	saiu: boolean, -- já tocou a lâmina e a plateia nesta vitória
	poeira: ParticleEmitter?,
	explosao: ParticleEmitter?,
	brilho: ParticleEmitter?,
}
local estados: { [Player]: Estado } = {}

local function juntasDe(personagem: Model): { [string]: Junta }
	local juntas = {}
	for _, obj in personagem:GetDescendants() do
		if obj:IsA("Motor6D") and obj.Part1 then
			juntas[obj.Part1.Name] = { obj = obj }
		elseif obj:IsA("AnimationConstraint") and obj.Attachment1 then
			local parte = (obj.Attachment1 :: Attachment).Parent
			if parte and parte:IsA("BasePart") then
				juntas[parte.Name] = { obj = obj }
			end
		end
	end
	return juntas
end

-- todas as juntas: as que a pose não mexe (cabeça, mãos) também ficam presas, senão a animação do Roblox (andar,
-- pular, cair de quando ele entrou) continua mexendo nelas e a cabeça e as mãos tremem
local JUNTAS_POSE = { "LowerTorso", "UpperTorso", "RightUpperArm", "LeftUpperArm", "RightLowerArm", "LeftLowerArm", "RightUpperLeg", "LeftUpperLeg",
	"RightLowerLeg", "LeftLowerLeg", "RightFoot", "LeftFoot", "Head", "RightHand", "LeftHand" }

local function por(e: Estado, parte: string, cf: CFrame)
	local j = e.juntas[parte]
	if j then
		j.obj.Transform = cf
	end
end

local function soltarEstado(outro: Player)
	local e = estados[outro]
	if not e then
		return
	end
	estados[outro] = nil
	for _, nome in JUNTAS_POSE do
		por(e, nome, CFrame.identity)
	end
	if e.espada.Parent then
		for _, item in e.pecas do
			item.parte.CFrame = item.original
		end
	end
end

local function emissor(pai: Instance, props: { [string]: any }): ParticleEmitter
	local base: { [string]: any } = {
		Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(Color3.fromRGB(222, 190, 140)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }), Rate = 0,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60), Parent = pai,
	}
	for k, v in props do
		base[k] = v
	end
	return novo("ParticleEmitter", base)
end

local function estadoDe(outro: Player): Estado?
	local personagem = outro.Character
	local pasta = Workspace:FindFirstChild("Coliseu")
	pasta = pasta and pasta:FindFirstChild("Espadas")
	local modelo = pasta and pasta:FindFirstChild(tostring(outro.UserId))
	local espada = modelo and modelo:FindFirstChild("Espada")
	local e = estados[outro]
	if e and (e.personagem ~= personagem or e.espada ~= espada) then
		soltarEstado(outro)
		e = nil
	end
	if e then
		return e
	end
	if not personagem or not espada or not espada:IsA("Model") then
		return nil
	end
	local guarda = espada:FindFirstChild("Guarda")
	if not guarda or not guarda:IsA("BasePart") then
		return nil
	end
	local pecas = {}
	for _, parte in espada:GetDescendants() do
		if parte:IsA("BasePart") then
			table.insert(pecas, { parte = parte, offset = guarda.CFrame:ToObjectSpace(parte.CFrame), original = parte.CFrame })
		end
	end
	local monte = (modelo :: Instance):FindFirstChild("Monte")
	local poeira, explosao = nil, nil
	if monte then
		-- o monte é um cilindro em pé: a face Right aponta para cima
		poeira = emissor(monte, {
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2) }), Lifetime = NumberRange.new(0.6, 1.2),
			Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(70, 70), Acceleration = Vector3.new(0, -4, 0), EmissionDirection = Enum.NormalId.Right,
		})
		explosao = emissor(monte, {
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 3.4) }), Lifetime = NumberRange.new(0.7, 1.4),
			Speed = NumberRange.new(10, 18), SpreadAngle = Vector2.new(75, 75), Acceleration = Vector3.new(0, -22, 0), Drag = 2, EmissionDirection = Enum.NormalId.Right,
		})
	end
	local brilho = emissor(guarda, {
		Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(Color3.fromRGB(255, 236, 160)), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0), Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(180, 180),
	})
	local pontos = outro:GetAttribute("EventoPontos")
	local novoEstado: Estado = {
		personagem = personagem,
		juntas = juntasDe(personagem),
		espada = espada,
		pecas = pecas,
		guarda = guarda,
		luz = guarda:FindFirstChildOfClass("PointLight"),
		pontos = if typeof(pontos) == "number" then pontos else 0,
		progresso = 0,
		sobe = 0,
		puxou = -math.huge,
		treme = 0,
		cravou = true,
		saiu = true,
		poeira = poeira,
		explosao = explosao,
		brilho = brilho,
	}
	estados[outro] = novoEstado
	return novoEstado
end

local function suave(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function misturar(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- quanto a espada está erguida (0 = segurando embaixo, 1 = no alto) na vitória; v = fração do TEMPO_VITORIA
local function erguida(v: number): number
	if v < 0 or v >= 1 then
		return 0
	elseif v < ARRANCA then
		return suave(v / ARRANCA)
	elseif v < SEGURA_ATE then
		return 1
	elseif v < CRAVA_ATE then
		return 1 - suave((v - SEGURA_ATE) / (CRAVA_ATE - SEGURA_ATE))
	end
	return 0
end

local function tremerCamera(forca: number)
	if Cutscene.ativa() then
		Cutscene.tremer(forca * 0.6)
		return
	end
	local personagem = player.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	task.spawn(function()
		for k = 1, 8 do
			humanoid.CameraOffset = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * forca * (1 - k / 8)
			task.wait(0.03)
		end
		humanoid.CameraOffset = Vector3.zero
	end)
end

-- segundos desde o começo da fase "preparar" (a cutscene); fora dela, infinito (cutscene acabada)
local function tempoCena(): number
	local ate = Workspace:GetAttribute("EventoAte")
	if Workspace:GetAttribute("EventoFase") ~= "preparar" or typeof(ate) ~= "number" then
		return math.huge
	end
	return Config.PREPARAR - (ate - Workspace:GetServerTimeNow())
end

-- a pose da cutscene (andando, agachando, as mãos): mesmas juntas e sinais da pose de puxar
local function porCena(e: Estado, p: Cutscene.Pose)
	local humanoid = e.personagem:FindFirstChildOfClass("Humanoid")
	local pernas = if humanoid then humanoid.HipHeight + 0.2 else 2
	local a = math.rad(p.agacha)
	-- a raiz fica no lugar (servidor); o corpo é que vem de trás pela junta da raiz (atrás = +Z da raiz)
	por(e, "LowerTorso", CFrame.new(0, -pernas * (1 - math.cos(a)) + p.balanco, p.atras))
	por(e, "UpperTorso", CFrame.Angles(math.rad(p.inclina), 0, 0))
	por(e, "Head", CFrame.Angles(math.rad(p.cabeca), 0, 0))
	por(e, "RightHand", CFrame.identity)
	por(e, "LeftHand", CFrame.identity)
	for i, lado in { "Right", "Left" } do
		local sinal = if lado == "Right" then 1 else -1
		por(e, lado .. "UpperLeg", CFrame.Angles(a + math.rad(p.coxa[i]), 0, math.rad(sinal * p.abre)))
		por(e, lado .. "LowerLeg", CFrame.Angles(-2 * a - math.rad(p.joelho[i]), 0, 0))
		por(e, lado .. "Foot", CFrame.Angles(a + math.rad(p.joelho[i] * 0.5 - p.coxa[i] * 0.3), 0, 0))
		por(e, lado .. "UpperArm", CFrame.Angles(math.rad(p.braco[i]), 0, math.rad(-sinal * p.dentro[i])))
		por(e, lado .. "LowerArm", CFrame.Angles(math.rad(p.cotovelo[i]), 0, 0))
	end
end

-- juntas: depois da animação do Roblox (que roda antes) e antes da física
RunService.PreSimulation:Connect(function(dt: number)
	local fase = Workspace:GetAttribute("EventoFase")
	local agora = os.clock()
	local poseCena = Cutscene.pose(tempoCena())
	for _, outro in Players:GetPlayers() do
		local ativo = outro:GetAttribute("EventoLugar") ~= nil and (fase == "preparar" or fase == "jogo")
		local e = if ativo then estadoDe(outro) else nil
		if not e then
			if estados[outro] then
				soltarEstado(outro)
			end
			continue
		end
		if poseCena then
			porCena(e, poseCena)
			local poeira = e.poeira
			if poeira then
				poeira.Rate = 0
			end
			continue
		end
		local pontos = outro:GetAttribute("EventoPontos")
		pontos = if typeof(pontos) == "number" then pontos else 0
		if (pontos :: number) > e.pontos then
			e.puxou = agora
			e.cravou, e.saiu = false, false
		end
		e.pontos = pontos :: number
		local progresso = outro:GetAttribute("EventoProgresso")
		progresso = if typeof(progresso) == "number" then progresso else 0
		if (progresso :: number) > e.progresso then
			e.treme = 1 -- tranco
		end
		e.progresso = progresso :: number
		e.treme = math.max(0, e.treme - dt * 3.5)
		e.sobe += (e.progresso / 100 - e.sobe) * math.min(1, dt * 10)

		local v = (agora - e.puxou) / Config.TEMPO_VITORIA
		local w = erguida(v)
		if v >= 0 and v < 1 then
			e.sobe = 0
			if not e.saiu and v > ARRANCA * 0.4 then
				e.saiu = true
				if outro == player then
					tocar(lamina)
					tocar(grito)
				end
				Plateia.explosao("vibra", if outro == player then 1 else 0.4)
				local brilho = e.brilho
				if brilho then
					brilho:Emit(40)
				end
			end
			if not e.cravou and v > CRAVA_ATE - 0.02 then
				e.cravou = true
				local explosao = e.explosao
				if explosao then
					explosao:Emit(45)
				end
				if outro == player then
					tremerCamera(0.6)
				end
			end
		end
		local luz = e.luz
		if luz then
			luz.Brightness = 0.8 + 1.2 * w
			luz.Range = 7 + 4 * w
		end
		local poeira = e.poeira
		if poeira then
			poeira.Rate = if w == 0 then 30 * e.treme * (0.3 + e.sobe) else 0
		end

		-- a pose: força embaixo (s) misturada com a espada erguida (w)
		local s = e.sobe
		local tremor = e.treme * math.sin(agora * 55) * 2.5 + math.sin(agora * 23) * 0.6 * s
		local agacha = misturar(misturar(AGACHA.de, AGACHA.ate, s), ERGUIDA.agacha, w)
		local inclina = misturar(misturar(INCLINA.de, INCLINA.ate, s), ERGUIDA.inclina, w) + tremor * 0.6
		local braco = misturar(misturar(BRACO.de, BRACO.ate, s) + e.treme * 6, ERGUIDA.braco, w) + tremor
		local dentro = misturar(DENTRO, ERGUIDA.dentro, w)
		local cotovelo = misturar(COTOVELO, ERGUIDA.cotovelo, w)
		local humanoid = e.personagem:FindFirstChildOfClass("Humanoid")
		local pernas = if humanoid then humanoid.HipHeight + 0.2 else 2
		local a = math.rad(agacha)
		-- inclinado para a frente: o corpo vai junto (some quando ele fica em pé com a espada no alto)
		por(e, "LowerTorso", CFrame.new(0, -pernas * (1 - math.cos(a)), -Cutscene.AVANCA * (1 - w)))
		por(e, "UpperTorso", CFrame.Angles(math.rad(inclina), 0, 0))
		por(e, "Head", CFrame.identity)
		por(e, "RightHand", CFrame.identity)
		por(e, "LeftHand", CFrame.identity)
		for _, lado in { "Right", "Left" } do
			local sinal = if lado == "Right" then 1 else -1
			por(e, lado .. "UpperLeg", CFrame.Angles(a, 0, math.rad(sinal * ABRE_PERNAS)))
			por(e, lado .. "LowerLeg", CFrame.Angles(-2 * a, 0, 0))
			por(e, lado .. "Foot", CFrame.Angles(a, 0, 0))
			por(e, lado .. "UpperArm", CFrame.Angles(math.rad(braco), 0, math.rad(-sinal * dentro)))
			por(e, lado .. "LowerArm", CFrame.Angles(math.rad(cotovelo), 0, 0))
		end
	end
end)

-- a espada vai para as mãos (depois da física, com as mãos já no lugar)
RunService.PreRender:Connect(function()
	local agora = os.clock()
	-- na cutscene a espada fica cravada até a segunda mão encostar, e então vai junto com as mãos (sem pulo)
	local nasMaos = Cutscene.espadaNasMaos(tempoCena())
	for _, e in estados do
		if nasMaos <= 0 then
			continue
		end
		local direita = e.personagem:FindFirstChild("RightHand")
		local esquerda = e.personagem:FindFirstChild("LeftHand")
		local raizParte = e.personagem:FindFirstChild("HumanoidRootPart")
		if not direita or not esquerda or not raizParte or not direita:IsA("BasePart") or not esquerda:IsA("BasePart") or not raizParte:IsA("BasePart") then
			continue
		end
		-- a guarda entre as duas mãos, um pouco abaixo delas; embaixo a ponta aponta para a areia, no alto para o céu
		local mao = (direita.Position + esquerda.Position) / 2
		local w = erguida((agora - e.puxou) / Config.TEMPO_VITORIA)
		local vira = suave((w - 0.25) / 0.6) * math.pi
		local giro = raizParte.CFrame - raizParte.Position
		local balanca = e.treme * math.sin(agora * 40) * 0.05
		local cf = CFrame.new(mao) * giro * CFrame.Angles(vira, 0, balanca) * CFrame.new(0, -0.25, 0)
		for _, item in e.pecas do
			item.parte.CFrame = if nasMaos < 1 then item.original:Lerp(cf * item.offset, nasMaos) else cf * item.offset
		end
	end
end)

Players.PlayerRemoving:Connect(function(outro: Player)
	estados[outro] = nil
end)

-- ------------------------------------------------------------------ painel, contagem e ânimo da plateia (todo quadro)
local NOMES_FASE = { inscricao = "ESPADA NA AREIA", preparar = "PREPARE-SE!", jogo = "PUXE A ESPADA!", resultado = "RESULTADO" }

local function formatarTempo(s: number): string
	s = math.max(0, math.ceil(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function pulsar(texto: string, cor: Color3)
	contagem.Text = texto
	contagem.TextColor3 = cor
	escalaContagem.Scale = 1.8
	contagem.TextTransparency = 0
	TweenService:Create(escalaContagem, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local pontosMostrados = -1
local faseAnterior: string? = nil
local numeroAnterior = -1
local goAte = 0
local noEventoAntes = false

RunService.PreRender:Connect(function(dt: number)
	local noEvento = player:GetAttribute("NoEvento") == true
	local fase = Workspace:GetAttribute("EventoFase") :: string?
	local ate = Workspace:GetAttribute("EventoAte")
	local resta = if typeof(ate) == "number" then ate - Workspace:GetServerTimeNow() else 0

	-- entrou: tela de carregamento e plateia; saiu: desmonta
	if noEvento and not noEventoAntes then
		task.spawn(carregarColiseu)
		ligarPoeira(true)
	elseif not noEvento and noEventoAntes then
		task.delay(1, function()
			if not player:GetAttribute("NoEvento") then
				Plateia.desmontar()
				ligarPoeira(false)
			end
		end)
	end
	noEventoAntes = noEvento

	-- cutscene: liga no começo do "preparar" (só para quem tem lugar) e a câmera fica fixa na frente até o fim da partida
	local tCena = tempoCena()
	local lugar = player:GetAttribute("EventoLugar")
	if noEvento and fase == "preparar" and typeof(lugar) == "Vector3" and not Cutscene.ativa() then
		-- o lugar do jogador: 2,4 studs da espada, para fora da arena, olhando para ela (como Coliseu.lugar)
		local fora = ((lugar - Forma.CENTRO) * Vector3.new(1, 0, 1)).Unit
		local onde = lugar + fora * 2.4
		Cutscene.iniciar(CFrame.lookAt(onde, onde - fora), lugar, {
			contato = function()
				Plateia.animo(0.2)
			end,
			trovao = function()
				Plateia.explosao("vibra", 1.2)
			end,
			desafio = function()
				Plateia.animo(0.9)
			end,
		})
	elseif Cutscene.ativa() and (not noEvento or (fase ~= "preparar" and fase ~= "jogo") or typeof(lugar) ~= "Vector3") then
		Cutscene.parar()
	end
	if Cutscene.ativa() then
		local eu = estados[player]
		-- abre já no ponto (a espada passa pelo alto em ~0,25 s) e fecha depois de cravar
		local v = if eu then (os.clock() - eu.puxou) / Config.TEMPO_VITORIA else -1
		Cutscene.abrir(if v >= 0 and v < CRAVA_ATE + 0.05 then 1 else 0)
		Cutscene.quadro(if tCena == math.huge then Config.PREPARAR else tCena, dt)
	end
	local naCena = Cutscene.ativa() and tCena < Cutscene.T.FIM

	-- ânimo da plateia por fase
	if fase == "inscricao" then
		Plateia.animo(0.35)
	elseif fase == "preparar" then
		Plateia.animo(0.6)
	elseif fase == "jogo" then
		Plateia.animo(0.75)
	end

	-- contagem: 3, 2, 1 com bipe; GO! com a plateia explodindo e o grito de guerra
	if noEvento and fase == "preparar" then
		local n = math.clamp(math.ceil(resta), 1, 3)
		if resta > 3.2 or naCena then
			n = 0
		end
		if n ~= numeroAnterior and n > 0 then
			numeroAnterior = n
			pulsar(tostring(n), COR.ouro)
			tocar(bipe)
		elseif n == 0 then
			contagem.Text = "PREPARE-SE"
			contagem.TextColor3 = COR.texto
		end
	end
	if noEvento and fase == "jogo" and faseAnterior == "preparar" then
		clicouNaPartida = false
		Cutscene.comecouPartida()
		goAte = os.clock() + 1.3
		pulsar("GO!", Color3.fromRGB(120, 255, 120))
		tocar(grito)
		Plateia.explosao("go", 2.5)
		tremerCamera(0.8)
	end
	if fase ~= "preparar" then
		numeroAnterior = -1
	end
	faseAnterior = fase
	local mostrandoGo = os.clock() < goAte
	contagem.Visible = noEvento and ((fase == "preparar" and not naCena) or mostrandoGo)
	if mostrandoGo and goAte - os.clock() < 0.4 then
		contagem.TextTransparency = 1 - (goAte - os.clock()) / 0.4
	end

	tela.Enabled = noEvento or podio.Visible
	if not tela.Enabled then
		return
	end
	tituloFase.Text = NOMES_FASE[fase or ""] or ""
	topo.Visible = noEvento and not naCena
	if fase == "inscricao" then
		textoTempo.Text = "Começa em " .. formatarTempo(resta)
		textoTempo.TextColor3 = COR.texto
	elseif fase == "jogo" then
		textoTempo.Text = formatarTempo(resta)
		textoTempo.TextColor3 = if resta <= 10 then Color3.fromRGB(255, 90, 80) else COR.texto
	else
		textoTempo.Text = ""
	end
	botaoSair.Visible = noEvento and fase == "inscricao"
	local jogando = noEvento and fase == "jogo"
	areaClique.Visible = jogando
	baixo.Visible = jogando
	placar.Visible = noEvento and (fase == "jogo" or (fase == "preparar" and not naCena))
	chamado.Visible = jogando and not clicouNaPartida
	if chamado.Visible then
		escalaChamado.Scale = 1 + 0.06 * math.sin(os.clock() * 6)
	end
	local pontos = player:GetAttribute("EventoPontos")
	pontos = if typeof(pontos) == "number" then pontos else 0
	if pontos ~= pontosMostrados then
		pontosMostrados = pontos :: number
		textoPontos.Text = tostring(pontos)
		escalaPontos.Scale = 1.5
		TweenService:Create(escalaPontos, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	local progresso = player:GetAttribute("EventoProgresso")
	barra.Size = UDim2.fromScale(math.clamp((if typeof(progresso) == "number" then progresso else 0) / 100, 0, 1), 1)
	dica.TextTransparency = 0.15 + 0.35 * (0.5 + 0.5 * math.sin(os.clock() * 5))
	if placar.Visible then
		local lista = {}
		for _, outro in Players:GetPlayers() do
			if outro:GetAttribute("NoEvento") then
				local p = outro:GetAttribute("EventoPontos")
				table.insert(lista, { nome = outro.DisplayName, pontos = if typeof(p) == "number" then p else 0, eu = outro == player })
			end
		end
		table.sort(lista, function(a, b)
			return a.pontos > b.pontos
		end)
		for k, linha in linhasPlacar do
			local item = lista[k]
			linha.Visible = item ~= nil
			if item then
				linha.Text = `{k}. {item.nome}  —  {item.pontos}`
				linha.TextColor3 = if item.eu then COR.ouro else COR.texto
			end
		end
	end
end)
