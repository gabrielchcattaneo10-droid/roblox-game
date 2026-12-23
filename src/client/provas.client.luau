--!strict
-- TELA DAS PROVAS (competições e Escadaria do Olimpo): painel de cima com a fase e o tempo, placar, contagem, pódio e
-- o controle de cada prova (carga e luzes do Powerlifting, poses, equilíbrio do escudo, marcha). O servidor manda os
-- passos pelo OlimpoSinal "Prova"; aqui só se mostra e se mandam cliques. Quem confere tudo é ele.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Competicoes"))
local Escadaria = require(Shared:WaitForChild("Escadaria"))
local Marcha = require(Shared:WaitForChild("Marcha"))
local Loja = require(Shared:WaitForChild("Loja"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local COR, IMG, novo, rotulo, titulo, botao = Estilo.COR, Estilo.IMG, Estilo.novo, Estilo.rotulo, Estilo.titulo, Estilo.botao

local pedido = ReplicatedStorage:WaitForChild("OlimpoAcao") :: RemoteFunction
local sinal = ReplicatedStorage:WaitForChild("OlimpoSinal") :: RemoteEvent
local player = Players.LocalPlayer

local BRANCA, VERMELHA, APAGADA = Color3.fromRGB(250, 248, 240), Color3.fromRGB(200, 40, 44), Color3.fromRGB(58, 54, 60)

local tela = novo("ScreenGui", { Name = "ProvasGui", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 6, Enabled = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local raiz = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = tela })
local escala = novo("UIScale", { Parent = raiz })
local function ajustar()
	local camera = Workspace.CurrentCamera
	if camera then
		escala.Scale = math.clamp(math.min(camera.ViewportSize.Y / 900, camera.ViewportSize.X / 1100), 0.5, 1.25)
		raiz.Size = UDim2.fromScale(1 / escala.Scale, 1 / escala.Scale)
	end
end
ajustar()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustar)
end

local function pedir(sistema: string, acao: string, a: any?, b: any?): (boolean, any)
	local ok, certo, dados = pcall(function()
		return pedido:InvokeServer(sistema, acao, a, b)
	end)
	return ok and certo == true, dados
end

-- ------------------------------------------------------------------ topo: fase, tempo e sair
local topo = Estilo.painel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 84), Size = UDim2.fromOffset(520, 84), Visible = false, Parent = raiz }, 12)
for lado = 0, 1 do
	Estilo.icone(IMG.Trofeu, { AnchorPoint = Vector2.new(lado, 0.5), Position = UDim2.new(lado, if lado == 0 then 12 else -12, 0.5, 0), Size = UDim2.fromOffset(46, 46), Parent = topo })
end
local textoFase = Estilo.titulo({ Text = "", Size = UDim2.new(1, -130, 0, 34), Position = UDim2.fromOffset(65, 6), TextSize = 26, Parent = topo })
local textoSub = rotulo({ Text = "", Size = UDim2.new(1, -130, 0, 28), Position = UDim2.fromOffset(65, 44), TextSize = 21, Parent = topo })
local ateFase, subFase = 0, ""
local botaoSair = botao({ Text = "Sair da prova", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -272, 0, 106), Size = UDim2.fromOffset(170, 40), TextSize = 18, Visible = false, Parent = raiz }, COR.vinho, function()
	pedir("competicoes", "sair")
end)

-- texto grande no meio: contagem, ordem do juiz, resultado
local grande = Estilo.titulo({ Text = "", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(900, 130), TextSize = 110, Visible = false, Parent = raiz })
local tracoGrande = grande:FindFirstChildOfClass("UIStroke") :: UIStroke
tracoGrande.Thickness, tracoGrande.Transparency = 5, 0.1
local escalaGrande = novo("UIScale", { Parent = grande })
local vezGrande = 0
local function mostrarGrande(texto: string, cor: Color3, dura: number, tamanho: number?)
	vezGrande += 1
	local minha = vezGrande
	grande.Text = texto
	grande.TextColor3 = cor
	;(grande:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint).MaxTextSize = tamanho or 110
	grande.Visible = true
	escalaGrande.Scale = 1.5
	TweenService:Create(escalaGrande, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(dura, function()
		if vezGrande == minha then
			grande.Visible = false
		end
	end)
end

-- ------------------------------------------------------------------ tabela (placar à direita e pódio no meio)
local function tabela(pai: Instance, colunas: { string }, linhas: { any }, larguraNome: number, larguraCol: number, podio: boolean)
	for _, f in pai:GetChildren() do
		if f:IsA("Frame") then
			f:Destroy()
		end
	end
	local function linha(ordem: number, altura: number, cor: Color3?): Frame
		return novo("Frame", { Size = UDim2.new(1, 0, 0, altura), LayoutOrder = ordem, BackgroundColor3 = cor or COR.fundo, BackgroundTransparency = if cor then 0.2 else 1, Parent = pai }, { Estilo.canto(6) })
	end
	local cabeca = linha(0, 22)
	for k, c in colunas do
		rotulo({ Text = c, Position = UDim2.fromOffset(larguraNome + (k - 1) * larguraCol, 0), Size = UDim2.fromOffset(larguraCol - 4, 20), TextColor3 = COR.apagado, TextSize = 15, Parent = cabeca })
	end
	for k, l in linhas do
		local meu = l.id == player.UserId
		local f = linha(k, 30, if meu then COR.fundoClaro else nil)
		local pos = l.posicao or k
		local medalha = if podio then ({ IMG.Ouro, IMG.Prata, IMG.Bronze })[pos] else nil
		if medalha then
			Estilo.icone(medalha, { Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(4, 2), Parent = f })
		else
			rotulo({ Text = `{pos}`, Size = UDim2.fromOffset(26, 22), Position = UDim2.fromOffset(4, 4), TextColor3 = COR.apagado, TextSize = 17, Parent = f })
		end
		rotulo({ Text = l.nome, Size = UDim2.fromOffset(larguraNome - 38, 24), Position = UDim2.fromOffset(34, 3), TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = if meu then COR.ouro else COR.texto, TextSize = 19, Parent = f })
		for c, valor in l.celulas do
			rotulo({ Text = valor, Position = UDim2.fromOffset(larguraNome + (c - 1) * larguraCol, 4), Size = UDim2.fromOffset(larguraCol - 4, 22),
				TextColor3 = if c == #l.celulas then COR.ouro else COR.texto, TextSize = 18, Parent = f })
		end
		if podio then
			rotulo({ Text = (if l.recorde then "Recorde pessoal  " else "") .. (if l.premio and l.premio > 0 then "+$ " .. Loja.formatar(l.premio) else ""),
				AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4), Size = UDim2.fromOffset(230, 22), TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = COR.dinheiro, TextSize = 17, Parent = f })
		end
	end
end
local placar = novo("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 168), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = COR.fundo,
	BackgroundTransparency = 0.08, Visible = false, Parent = raiz }, {
	Estilo.canto(10), Estilo.borda(COR.bronze, 3),
	novo("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }),
	novo("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local podio = novo("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -28), Size = UDim2.fromOffset(820, 60), BackgroundColor3 = COR.fundo,
	AutomaticSize = Enum.AutomaticSize.Y, Visible = false, Parent = raiz }, { Estilo.canto(12) })
Estilo.borda(COR.bronze, 4).Parent = podio
local tituloPodio = Estilo.titulo({ Text = "", Size = UDim2.new(1, -40, 0, 44), Position = UDim2.fromOffset(20, 12), TextSize = 34, Parent = podio })
Estilo.meandro(podio, UDim2.fromOffset(20, 60), UDim.new(1, -40), 12, COR.bronze)
local listaPodio = novo("Frame", { Position = UDim2.fromOffset(16, 82), Size = UDim2.new(1, -32, 0, 40), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = podio }, {
	novo("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }), novo("UIPadding", { PaddingBottom = UDim.new(0, 14) }),
})

-- ------------------------------------------------------------------ powerlifting: carga e luzes
local carga = Estilo.painel({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(620, 170), Visible = false, Parent = raiz }, 12)
local textoKg = Estilo.titulo({ Text = "", Size = UDim2.fromOffset(240, 56), Position = UDim2.fromOffset(190, 12), TextSize = 48, Parent = carga })
local textoForca = rotulo({ Text = "", Size = UDim2.fromOffset(560, 24), Position = UDim2.fromOffset(30, 70), TextColor3 = COR.apagado, TextSize = 18, Parent = carga })
local dadosCarga: any = nil
local function mostrarCarga()
	local d = dadosCarga
	textoKg.Text = `{Loja.formatar(d.kg)} kg`
	local r = d.kg / math.max(d.forca, 1)
	textoForca.Text = `sua força: {Loja.formatar(d.forca)} kg    esta carga: {math.floor(r * 100 + 0.5)}%` .. (if r > 1.08 then "  (não sobe)" elseif r > 1 then "  (só com três luzes)" else "")
	textoForca.TextColor3 = if r > 1.08 then VERMELHA elseif r > 1 then COR.ouro else COR.apagado
end
local function mudarCarga(passos: number)
	local d = dadosCarga
	if d then
		d.kg = math.clamp(d.kg + passos * d.passo, d.minimo, d.maximo)
		mostrarCarga()
		task.spawn(function()
			local ok, kg = pedir("powerlifting", "carga", d.kg)
			if ok and dadosCarga == d and typeof(kg) == "number" and math.abs(kg - d.kg) < 1 then
				d.kg = kg
			end
		end)
	end
end
for k, p in { { "-10", -10 }, { "-1", -1 }, { "+1", 1 }, { "+10", 10 } } do
	botao({ Text = p[1], Size = UDim2.fromOffset(76, 48), Position = UDim2.fromOffset(if k <= 2 then 20 + (k - 1) * 84 else 436 + (k - 3) * 84, 14), TextSize = 24, Parent = carga },
		if k <= 2 then COR.vermelho else COR.verde, function()
			mudarCarga(p[2] :: number)
		end)
end
botao({ Text = "CONFIRMAR", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(240, 52), TextSize = 26, Parent = carga }, COR.verde, function()
	if pedir("powerlifting", "confirmar") then
		carga.Visible = false
	end
end)
local caixaLuzes = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 180), Size = UDim2.fromOffset(240, 70), BackgroundTransparency = 1, Visible = false, Parent = raiz }, {
	novo("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 18), HorizontalAlignment = Enum.HorizontalAlignment.Center }),
})
local luzes: { Frame } = {}
for k = 1, 3 do
	luzes[k] = novo("Frame", { Size = UDim2.fromOffset(56, 56), BackgroundColor3 = APAGADA, LayoutOrder = k, Parent = caixaLuzes }, { novo("UICorner", { CornerRadius = UDim.new(0.5, 0) }), Estilo.borda(COR.bronze, 4) })
end

-- ------------------------------------------------------------------ fisiculturismo: escolher a pose
local poses = Estilo.painel({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(872, 164), Visible = false, Parent = raiz }, 12)
local textoPose = Estilo.titulo({ Text = "", Size = UDim2.new(1, -30, 0, 36), Position = UDim2.fromOffset(15, 10), TextSize = 26, Parent = poses })
local escolheu = true
local function posar(p: any)
	if escolheu then
		return
	end
	escolheu = true
	local ok, r = pedir("fisiculturismo", "pose", p.id)
	if ok then
		mostrarGrande(if r.certa then `Execução {r.execucao}%` else "Pose errada", if r.certa then COR.ouro else VERMELHA, 1.6, 64)
		poses.Visible = false
	end
end
for k, p in Config.POSES do
	botao({ Text = `{k}  {p.nome}`, Size = UDim2.fromOffset(204, 44), Position = UDim2.fromOffset(16 + ((k - 1) % 4) * 212, 54 + ((k - 1) // 4) * 50), TextSize = 18, Parent = poses }, COR.fundoClaro, function()
		posar(p)
	end).Name = "Pose" .. k
end

-- a câmera do palco: de frente, na altura do peito, com todos os atletas no quadro
local cameraDoPalco = false
local function camera(centro: Vector3?, largura: number)
	local c = Workspace.CurrentCamera
	if not c then
		return
	end
	if centro then
		cameraDoPalco = true
		c.CameraType = Enum.CameraType.Scriptable
		c.FieldOfView = 40
		local proporcao = c.ViewportSize.X / math.max(c.ViewportSize.Y, 1)
		local dist = math.max(17, (largura + 4) / 2 / (math.tan(math.rad(20)) * proporcao))
		TweenService:Create(c, TweenInfo.new(1.2, Enum.EasingStyle.Quad), { CFrame = CFrame.lookAt(centro + Vector3.new(0, 4.6, dist), centro + Vector3.new(0, 1.9, 0)) }):Play()
	elseif cameraDoPalco then
		cameraDoPalco = false
		c.CameraType = Enum.CameraType.Custom
		c.FieldOfView = 70
	end
end

-- o parecer dos três juízes
local juizes = Estilo.painel({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(780, 176), Visible = false, Parent = raiz }, 12)
local cartoes: { { nota: TextLabel, texto: TextLabel } } = {}
for k, j in Config.JUIZES do
	local x = 16 + (k - 1) * 252
	titulo({ Text = Estilo.maiusculas(j.nome), Position = UDim2.fromOffset(x, 12), Size = UDim2.fromOffset(150, 28), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 23, Parent = juizes })
	rotulo({ Text = `julga {j.olhar}`, Position = UDim2.fromOffset(x, 40), Size = UDim2.fromOffset(150, 20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COR.apagado, TextSize = 15, Parent = juizes })
	cartoes[k] = {
		nota = titulo({ Text = "", Position = UDim2.fromOffset(x + 150, 14), Size = UDim2.fromOffset(84, 44), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 36, Parent = juizes }),
		texto = rotulo({ Text = "", Position = UDim2.fromOffset(x, 72), Size = UDim2.fromOffset(234, 88), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, TextSize = 18, Parent = juizes }),
	}
end

-- ------------------------------------------------------------------ marcha (Escadaria e canga) e equilíbrio do escudo
local marcha = novo("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), Size = UDim2.fromOffset(760, 190), BackgroundTransparency = 1, Visible = false, Parent = raiz })
local painelMarcha = Estilo.painel({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1), Size = UDim2.fromOffset(420, 128), Parent = marcha }, 12)
local textoTrecho = Estilo.titulo({ Text = "", Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 8), TextSize = 20, Parent = painelMarcha })
local textoDist = rotulo({ Text = "", Size = UDim2.new(1, -24, 0, 44), Position = UDim2.fromOffset(12, 34), TextSize = 40, Parent = painelMarcha })
local trilho = novo("Frame", { Position = UDim2.fromOffset(20, 88), Size = UDim2.new(1, -40, 0, 24), BackgroundColor3 = Color3.fromRGB(24, 18, 14), Parent = painelMarcha }, { Estilo.canto(12), Estilo.borda(COR.ouro, 2) })
local perdido = novo("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(70, 26, 30), Parent = trilho }, { Estilo.canto(12) })
local folego = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COR.verde, Parent = trilho }, { Estilo.canto(12) })
rotulo({ Text = "Fôlego", Size = UDim2.fromScale(1, 1), TextSize = 16, ZIndex = 3, Parent = trilho })
local proximoLado = -1
local botoesLado: { [number]: TextButton } = {}
local ultimoEnvio = 0
local function passo(lado: number)
	local agora = os.clock()
	if player:GetAttribute("ProvaFolego") ~= nil then
		sinal:FireServer("equilibrio", lado)
	elseif player:GetAttribute("Marcha") and agora - ultimoEnvio > 0.1 then
		ultimoEnvio = agora
		proximoLado = -lado
		sinal:FireServer("marcha", lado)
	end
end
for _, d in { { -1, "ESQUERDA  (A)" }, { 1, "DIREITA  (D)" } } do
	local lado = d[1] :: number
	local b = botao({ Text = d[2], AnchorPoint = Vector2.new(if lado == -1 then 0 else 1, 1), Position = UDim2.fromScale(if lado == -1 then 0 else 1, 1), Size = UDim2.fromOffset(158, 128), TextSize = 22, Parent = marcha }, COR.fundoClaro, function() end)
	-- no toque de descer (não no soltar): a marcha é ritmo
	b.InputBegan:Connect(function(entrada: InputObject)
		if entrada.UserInputType == Enum.UserInputType.MouseButton1 or entrada.UserInputType == Enum.UserInputType.Touch then
			passo(lado)
		end
	end)
	botoesLado[lado] = b
end
local TECLAS: { [Enum.KeyCode]: number } = { [Enum.KeyCode.A] = -1, [Enum.KeyCode.Left] = -1, [Enum.KeyCode.ButtonL1] = -1, [Enum.KeyCode.DPadLeft] = -1,
	[Enum.KeyCode.D] = 1, [Enum.KeyCode.Right] = 1, [Enum.KeyCode.ButtonR1] = 1, [Enum.KeyCode.DPadRight] = 1 }
UserInputService.InputBegan:Connect(function(entrada: InputObject)
	-- (as setas e o A/D são "usadas" pelo controle de andar: aqui não importa se já foram processadas)
	if UserInputService:GetFocusedTextBox() then
		return
	end
	if marcha.Visible and TECLAS[entrada.KeyCode] then
		passo(TECLAS[entrada.KeyCode])
	elseif poses.Visible and entrada.KeyCode.Value >= Enum.KeyCode.One.Value and entrada.KeyCode.Value <= Enum.KeyCode.Seven.Value then
		local p = Config.POSES[entrada.KeyCode.Value - Enum.KeyCode.One.Value + 1]
		if p then
			posar(p)
		end
	end
end)

local function esconderTudo()
	for _, f in { topo, botaoSair, grande, placar, podio, carga, caixaLuzes, poses, marcha, juizes } do
		(f :: GuiObject).Visible = false
	end
	dadosCarga = nil
	camera(nil, 0)
	tela.Enabled = false
end

sinal.OnClientEvent:Connect(function(nome: string, d: any)
	if nome ~= "Prova" or typeof(d) ~= "table" then
		return
	end
	if d.t == "fim" then
		esconderTudo()
		return
	end
	tela.Enabled = true
	if d.t == "andar" then -- do lado do palco até a marca; se não chegar, o servidor põe no lugar
		task.delay(0.4, function()
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if humanoid and player:GetAttribute("Competindo") then
				humanoid:MoveTo(d.para)
			end
		end)
	elseif d.t == "fase" then
		topo.Visible = true
		podio.Visible = false
		textoFase.Text = d.titulo
		subFase, ateFase = d.sub or "", d.ate or 0
		botaoSair.Visible = true
		carga.Visible = false
		caixaLuzes.Visible = d.prova == "Powerlifting"
	elseif d.t == "placar" then
		placar.Visible = true
		local col = if #d.colunas >= 6 then 84 else 66
		placar.Size = UDim2.fromOffset(16 + 150 + #d.colunas * col, 0)
		tabela(placar, d.colunas, d.linhas, 150, col, false)
	elseif d.t == "contagem" then
		mostrarGrande(d.texto, COR.ouro, 0.9, 130)
	elseif d.t == "carga" then
		dadosCarga = d
		carga.Visible = true
		mostrarCarga()
	elseif d.t == "luzes" then
		for _, l in luzes do
			l.BackgroundColor3 = APAGADA
		end
	elseif d.t == "ordem" then
		mostrarGrande(d.texto, COR.ouro, 0.8, 120)
	elseif d.t == "luz" then
		luzes[d.k].BackgroundColor3 = if d.certa then BRANCA else VERMELHA
		if d.adiantado then
			mostrarGrande("Cedo demais", VERMELHA, 0.8, 54)
		end
	elseif d.t == "resultado" then
		mostrarGrande(d.texto, if d.ok then COR.ouro else VERMELHA, 1.8, 54)
	elseif d.t == "pose" then
		escolheu = false
		poses.Visible = true
		textoPose.Text = `Pose {d.rodada} de {d.total}:  {Estilo.maiusculas(d.nome)}`
		textoFase.Text = "Fisiculturismo"
		subFase, ateFase = "Faça a pose pedida", d.ate
	elseif d.t == "camera" then
		camera(d.centro, d.largura)
	elseif d.t == "juizes" then
		poses.Visible, juizes.Visible = false, true
		for k, j in d.lista do
			cartoes[k].nota.Text = string.format("%.1f", j.nota)
			cartoes[k].texto.Text = j.texto
		end
	elseif d.t == "lado" then
		proximoLado = d.lado or 0
		if d.lado then
			mostrarGrande(if d.lado == -1 then "PUXE PARA A ESQUERDA" else "PUXE PARA A DIREITA", COR.ouro, 1.2, 54)
		end
	elseif d.t == "podio" then
		poses.Visible, carga.Visible, placar.Visible, caixaLuzes.Visible, botaoSair.Visible = false, false, false, false, false
		topo.Visible, juizes.Visible = false, false
		tituloPodio.Text = Estilo.maiusculas(d.titulo)
		podio.Size = UDim2.fromOffset(math.max(640, 200 + #d.colunas * 92 + 270), 60)
		tabela(listaPodio, d.colunas, d.linhas, 200, 92, true)
		podio.Visible = true
	end
end)

-- tempo da fase, marcha e barra de fôlego
task.spawn(function()
	while true do
		task.wait(0.05)
		if tela.Enabled then
			local resta = ateFase - Workspace:GetServerTimeNow()
			textoSub.Text = subFase .. (if resta > 0 then `   {math.ceil(resta)} s` else "")
			local escudo = player:GetAttribute("ProvaFolego")
			local andando = player:GetAttribute("Marcha")
			marcha.Visible = andando ~= nil or escudo ~= nil
			if marcha.Visible then
				local v, teto = escudo or player:GetAttribute("MarchaFolego") or 100, if escudo then 100 else player:GetAttribute("MarchaTeto") or 100
				folego.Size = UDim2.fromScale(math.clamp((v :: number) / 100, 0, 1), 1)
				folego.BackgroundColor3 = if (v :: number) > 45 then COR.verde elseif (v :: number) > 20 then COR.laranja else COR.vermelho
				perdido.Size = UDim2.fromScale(1 - (teto :: number) / 100, 1)
				if escudo then
					textoTrecho.Text, textoDist.Text = "Escudo de Ares", "Sustente!"
				else
					local dist = player:GetAttribute("MarchaDist") or 0
					textoDist.Text = if player:GetAttribute("MarchaCaido") then "Levante-se!" else string.format("%.1f m", dist :: number)
					textoTrecho.Text = if string.sub(andando :: string, 1, 5) == "pista" then "Alterne os pés no ritmo" else Marcha.trecho(Escadaria.TRECHOS, dist :: number).nome
				end
				for lado, b in botoesLado do
					b.BackgroundColor3 = if lado == proximoLado then COR.laranja else COR.fundoClaro
				end
			end
		end
	end
end)
