--!strict
-- TUTORIAL GUIADO na tela: o cartão com o passo de agora, as setas douradas no chão pelo caminho (PathfindingService), a
-- marca com a distância em cima do destino e a moldura no botão do menu. Os passos são de src/shared/Tutorial.luau e
-- quem avança é o servidor (atributo "Tutorial"). As setas existem só nesta tela.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Tutorial"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local COR, IMG = Estilo.COR, Estilo.IMG
local novo, canto, rotulo, titulo, icone, botao = Estilo.novo, Estilo.canto, Estilo.rotulo, Estilo.titulo, Estilo.icone, Estilo.botao

local player = Players.LocalPlayer
local TutorialTela = {}

local SETAS, ESPACO = 14, 5 -- quantas setas no chão e a distância entre elas
local ICONES = { recepcao = IMG.Recepcao, aparelho = IMG.Atributos, repeticoes = IMG.Atributos, peso = IMG.Atributos, sair = IMG.Seta, esteira = IMG.Estamina, presente = IMG.Presente }

-- ---------------------------------------------------------------- para onde ir
local function noChao(p: Vector3): Vector3
	local personagem = player.Character
	local filtro = RaycastParams.new()
	filtro.FilterDescendantsInstances = if personagem then { personagem } else {}
	local r = Workspace:Raycast(p + Vector3.yAxis, Vector3.yAxis * -12, filtro)
	return if r then r.Position else p
end

-- o aparelho livre mais perto cujo nome começa com "comeco"
local function aparelho(comeco: string): Vector3?
	local academia = Workspace:FindFirstChild("Academia")
	local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local melhor, perto = nil, math.huge
	for _, m in if academia and raiz then academia:GetChildren() else {} do
		if string.match(m.Name, `^{comeco}%d*$`) then
			local prompt = m:FindFirstChildWhichIsA("ProximityPrompt", true)
			local peca = prompt and prompt.Parent
			if prompt and prompt.Enabled and peca and peca:IsA("BasePart") and raiz then
				local d = (peca.Position - raiz.Position).Magnitude
				if d < perto then
					melhor, perto = peca.Position, d
				end
			end
		end
	end
	return melhor
end

local function destino(id: string): Vector3?
	local personagem = player.Character
	local exercicio = personagem and personagem:GetAttribute("Exercicio")
	if id == "recepcao" then
		local npc = Workspace:FindFirstChild("Recepcionista", true)
		local raiz = npc and npc:FindFirstChild("HumanoidRootPart")
		return if raiz and raiz:IsA("BasePart") then raiz.Position + raiz.CFrame.LookVector * 5 else nil
	elseif id == "aparelho" or ((id == "repeticoes" or id == "peso") and not exercicio) then
		return aparelho("Supino")
	elseif id == "esteira" and exercicio ~= "Corrida" then
		return aparelho("Esteira")
	end
	return nil
end

-- ---------------------------------------------------------------- caminho e setas
local caminho: { Vector3 } = {}
local function calcular(de: Vector3, ate: Vector3)
	local path = PathfindingService:CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true, WaypointSpacing = 4 })
	-- o destino fica dentro do aparelho: tenta os lados dele
	for _, lado in { Vector3.zero, Vector3.new(0, 0, 5), Vector3.new(4, 0, 0), Vector3.new(-4, 0, 0), Vector3.new(0, 0, -5) } do
		local ok = pcall(path.ComputeAsync, path, de, noChao(ate + lado))
		if ok and path.Status == Enum.PathStatus.Success then
			local pontos = {}
			for _, w in path:GetWaypoints() do
				table.insert(pontos, w.Position)
			end
			if #pontos >= 2 then
				caminho = pontos
				return
			end
		end
	end
	caminho = { noChao(de), noChao(ate) } -- (sem caminho: em linha reta)
end

local pasta: Folder? = nil
type Seta = { a: Part, b: Part }
local setas: { Seta } = {}
local function criarSetas(): Folder
	local f = novo("Folder", { Name = "SetasTutorial", Parent = Workspace })
	table.clear(setas)
	for i = 1, SETAS do
		local par = {}
		for _, lado in { "a", "b" } do
			par[lado] = novo("Part", { Name = "Seta", Size = Vector3.new(0.5, 0.12, 2), Color = Color3.fromRGB(255, 200, 70), Material = Enum.Material.Neon, Anchored = true,
				CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Parent = f })
		end
		setas[i] = par :: any
	end
	return f
end

local LONGE = CFrame.new(0, -500, 0)
local function desenhar(raiz: Vector3)
	-- onde estou no caminho: o ponto mais perto; as setas seguem dali para a frente
	local melhor, perto = 1, math.huge
	for i, p in caminho do
		local d = (p - raiz).Magnitude
		if d < perto then
			melhor, perto = i, d
		end
	end
	local anda = ESPACO * (os.clock() * 0.9 % 1) + 3
	local i, usado = melhor, 0
	for n, s in setas do
		local alvo = anda + (n - 1) * ESPACO
		while caminho[i + 1] and usado + (caminho[i + 1] - caminho[i]).Magnitude < alvo do
			usado += (caminho[i + 1] - caminho[i]).Magnitude
			i += 1
		end
		local de, ate = caminho[i], caminho[i + 1]
		if not de or not ate or (ate - de).Magnitude < 0.05 then
			s.a.CFrame, s.b.CFrame = LONGE, LONGE
			continue
		end
		local dir = (ate - de).Unit
		local cf = CFrame.lookAlong(de + dir * (alvo - usado) + Vector3.yAxis * 0.25, dir)
		s.a.CFrame = cf * CFrame.new(-0.62, 0, 0) * CFrame.Angles(0, -math.rad(42), 0)
		s.b.CFrame = cf * CFrame.new(0.62, 0, 0) * CFrame.Angles(0, math.rad(42), 0)
		local some = math.clamp((n - 1) / SETAS, 0, 1) ^ 2 * 0.8
		s.a.Transparency, s.b.Transparency = some, some
	end
end

-- ---------------------------------------------------------------- tela
function TutorialTela.montar(raizTela: GuiObject, botaoPresentes: GuiObject, janelaAberta: () -> boolean)
	local acao = ReplicatedStorage:WaitForChild("TutorialAcao") :: RemoteEvent
	local cartao = Estilo.painel({ Name = "Tutorial", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 78), Size = UDim2.fromOffset(560, 122), Visible = false, Parent = raizTela }, 12)
	local figura = icone("", { Position = UDim2.fromOffset(14, 22), Size = UDim2.fromOffset(70, 70), Parent = cartao })
	local conta = rotulo({ Position = UDim2.fromOffset(98, 9), Size = UDim2.fromOffset(300, 18), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COR.ouro, TextSize = 15, Parent = cartao })
	local nome = titulo({ Position = UDim2.fromOffset(98, 27), Size = UDim2.new(1, -112, 0, 28), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 24, Parent = cartao })
	local texto = rotulo({ Position = UDim2.fromOffset(98, 56), Size = UDim2.new(1, -112, 0, 42), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
		Font = Estilo.FONTE_LEVE, TextSize = 16, TextWrapped = true, Parent = cartao })
	local trilho = novo("Frame", { Position = UDim2.new(0, 14, 1, -15), Size = UDim2.new(1, -28, 0, 7), BackgroundColor3 = Color3.fromRGB(24, 18, 14), Parent = cartao }, { canto(4) })
	local barra = novo("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COR.ouro, Parent = trilho }, { canto(4) })
	local pular = botao({ Text = "Pular esta parte", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 8), Size = UDim2.fromOffset(200, 34), TextSize = 16, Visible = false, Parent = cartao }, COR.fundoClaro, function()
		acao:FireServer(if player:GetAttribute("TutorialObrigatorio") then "pular" else "sair")
	end)

	-- a marca em cima do destino, com a distância; fora da vista, ela vai para a borda e aponta o lado
	local telaMarca = novo("ScreenGui", { Name = "MarcaTutorial", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = -1, Parent = player:WaitForChild("PlayerGui") })
	local marca = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(64, 64), BackgroundTransparency = 1, Visible = false, Parent = telaMarca })
	local ponta = icone(IMG.Seta, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), ImageColor3 = Color3.fromRGB(255, 214, 90), Parent = marca })
	local metros = rotulo({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(90, 24), TextSize = 21, TextStrokeTransparency = 0.3, Parent = marca })
	local function apontar(lugar: Vector3)
		local camera = Workspace.CurrentCamera
		local tela = camera.ViewportSize
		local p = camera:WorldToViewportPoint(lugar + Vector3.yAxis * 4)
		local x, y = p.X, p.Y
		local pulo = math.sin(os.clock() * 5) * 6
		if p.Z > 0 and x > tela.X * 0.16 and x < tela.X * 0.84 and y > tela.Y * 0.26 and y < tela.Y * 0.85 then
			ponta.Rotation = 90
			marca.Position = UDim2.fromOffset(x, y + pulo)
			return
		end
		local r = camera.CFrame:PointToObjectSpace(lugar)
		local lado = Vector2.new(r.X, r.Z) -- direita e para trás: atrás de mim = embaixo na tela
		lado = if lado.Magnitude > 0.1 then lado.Unit else Vector2.yAxis
		ponta.Rotation = math.deg(math.atan2(lado.Y, lado.X))
		marca.Position = UDim2.fromOffset(tela.X * (0.5 + lado.X * 0.3) + lado.X * pulo, tela.Y * (0.56 + lado.Y * 0.27) + lado.Y * pulo)
	end
	-- moldura que pulsa no botão do menu
	local moldura = novo("UIStroke", { Color = COR.ouro, Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Enabled = false, Parent = botaoPresentes })

	local passo: Config.Passo? = nil
	local desde, alvo, ultimoAlvo, calculado = 0, nil :: Vector3?, nil :: Vector3?, 0
	local calculando = false

	local function atualizar()
		local valor = player:GetAttribute("Tutorial")
		local n, feito = string.match(if typeof(valor) == "string" then valor else "", "^(%d+);(%d+)$")
		local antes = passo
		passo = if n then Config.PASSOS[tonumber(n) :: number] else nil
		if passo ~= antes then
			desde, ultimoAlvo, caminho = os.clock(), nil, {}
		end
		if passo then
			local teclado = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
			local meta = passo.meta or 1
			figura.Image = ICONES[passo.id]
			conta.Text = if passo.meta and meta > 1 then `PASSO {n} DE {#Config.PASSOS}  ({feito} / {meta})` else `PASSO {n} DE {#Config.PASSOS}`
			nome.Text = passo.titulo
			texto.Text = if teclado then passo.texto else passo.toque or passo.texto
			barra.Size = UDim2.fromScale(((tonumber(n) :: number) - 1 + (tonumber(feito) :: number) / meta) / #Config.PASSOS, 1)
			if not pasta then
				pasta = criarSetas()
			end
		elseif pasta then
			pasta:Destroy()
			pasta = nil
		end
	end
	player:GetAttributeChangedSignal("Tutorial"):Connect(atualizar)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(atualizar)
	atualizar()

	-- destino e caminho, algumas vezes por segundo
	task.spawn(function()
		while true do
			task.wait(0.3)
			local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local ocupado = player:GetAttribute("Competindo") ~= nil or player:GetAttribute("NoEvento") ~= nil
			cartao.Visible = passo ~= nil and not ocupado and not janelaAberta()
			local livre = player:GetAttribute("TutorialObrigatorio") ~= true
			pular.Visible = livre or os.clock() - desde > Config.PULAR
			;(pular:FindFirstChild("Texto") :: TextLabel).Text = if livre then "Sair do tutorial" else "Pular esta parte"
			moldura.Enabled = passo ~= nil and passo.id == "presente"
			alvo = if passo and raiz and not ocupado then destino(passo.id) else nil
			if alvo and raiz and not calculando then
				local fora = math.huge
				for _, p in caminho do
					fora = math.min(fora, (p - raiz.Position).Magnitude)
				end
				if not ultimoAlvo or (ultimoAlvo - alvo).Magnitude > 2 or (fora > 10 and os.clock() - calculado > 1.5) then
					calculando, ultimoAlvo, calculado = true, alvo, os.clock()
					local de, ate = raiz.Position, alvo
					task.spawn(function()
						calcular(de, ate)
						calculando = false
					end)
				end
			end
		end
	end)
	RunService.PreRender:Connect(function()
		if not pasta then
			marca.Visible = false
			return
		end
		local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		marca.Visible = alvo ~= nil and raiz ~= nil and cartao.Visible
		if alvo and raiz and #caminho >= 2 then
			apontar(alvo)
			metros.Text = `{math.floor((alvo - raiz.Position).Magnitude * 0.28 + 0.5)} m`
			desenhar(raiz.Position)
		else
			for _, s in setas do
				s.a.CFrame, s.b.CFrame = LONGE, LONGE
			end
		end
		moldura.Transparency = 0.35 + 0.35 * math.sin(os.clock() * 6)
	end)
end

return TutorialTela
