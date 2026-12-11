--!strict
-- INTERFACE DO JOGADOR: menu (Loja, Estatísticas, Missões), dinheiro, painel de missões (esconde e mostra),
-- janelas da loja e das estatísticas e os avisos. Estilo da academia grega: bronze escuro, borda dourada e
-- botões coloridos com ícone. Só LÊ o que o servidor publica (atributos do jogador); comprar e equipar é
-- pedido ao servidor (src/server/Economia.luau), que confere tudo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Loja = require(Shared:WaitForChild("Loja"))
local Missoes = require(Shared:WaitForChild("Missoes"))
local Musculos = require(Shared:WaitForChild("Musculos"))
local MusculosConfig = require(Shared:WaitForChild("MusculosConfig"))

local acaoLoja = ReplicatedStorage:WaitForChild("AcaoLoja") :: RemoteFunction
local notificar = ReplicatedStorage:WaitForChild("Notificar") :: RemoteEvent
local abrirLojaEvento = ReplicatedStorage:WaitForChild("AbrirLoja") :: RemoteEvent

local player = Players.LocalPlayer

local Estilo = require(script.Parent:WaitForChild("Estilo"))
local COR, FONTE = Estilo.COR, Estilo.FONTE
local novo, canto, borda, rotulo, botao = Estilo.novo, Estilo.canto, Estilo.borda, Estilo.rotulo, Estilo.botao

local tela = novo("ScreenGui", { Name = "Interface", ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
-- tudo cresce ou encolhe junto com a altura da tela (celular, monitor grande)
local raiz = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = tela })
local escalaTela = novo("UIScale", { Parent = raiz })
local function ajustarEscala()
	local camera = Workspace.CurrentCamera
	if camera then
		escalaTela.Scale = math.clamp(camera.ViewportSize.Y / 900, 0.6, 1.25)
		raiz.Size = UDim2.fromScale(1 / escalaTela.Scale, 1 / escalaTela.Scale)
	end
end
ajustarEscala()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(ajustarEscala)
end

-- ------------------------------------------------------------------ avisos
local avisos = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 96), Size = UDim2.fromOffset(420, 300), BackgroundTransparency = 1, Parent = raiz }, {
	novo("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
})
local contaAvisos = 0
local function aviso(texto: string, cor: Color3?)
	if texto == "" then
		return
	end
	contaAvisos += 1
	local caixa = novo("Frame", { Size = UDim2.fromOffset(380, 44), BackgroundColor3 = COR.fundo, BackgroundTransparency = 0.1, LayoutOrder = contaAvisos, Parent = avisos }, {
		canto(10),
		borda(cor or COR.ouro, 2),
	})
	rotulo({ Text = texto, Size = UDim2.new(1, -16, 1, -10), Position = UDim2.fromOffset(8, 5), TextColor3 = cor or COR.texto, TextSize = 22, Parent = caixa })
	local escala = novo("UIScale", { Scale = 0.6, Parent = caixa })
	TweenService:Create(escala, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(3, function()
		local t = TweenService:Create(escala, TweenInfo.new(0.2), { Scale = 0 })
		t.Completed:Once(function()
			caixa:Destroy()
		end)
		t:Play()
	end)
end
notificar.OnClientEvent:Connect(function(texto: unknown, cor: unknown)
	if typeof(texto) == "string" then
		aviso(texto, if typeof(cor) == "Color3" then cor else nil)
	end
end)

-- ------------------------------------------------------------------ janelas (abrem e fecham com um "pulo")
type Janela = { quadro: Frame, escala: UIScale, aberta: boolean }
local janelas: { [string]: Janela } = {}

local function fecharTodas(menos: string?)
	for nome, j in janelas do
		if nome ~= menos and j.aberta then
			j.aberta = false
			local t = TweenService:Create(j.escala, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.7 })
			t.Completed:Once(function()
				if not j.aberta then
					j.quadro.Visible = false
				end
			end)
			t:Play()
		end
	end
end

local function abrir(nome: string)
	local j = janelas[nome]
	fecharTodas(nome)
	if j.aberta then
		fecharTodas()
		return
	end
	j.aberta = true
	j.quadro.Visible = true
	j.escala.Scale = 0.7
	TweenService:Create(j.escala, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function janela(nome: string, titulo: string, icone: string, cor: Color3, tamanho: Vector2): Frame
	local quadro = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(tamanho.X, tamanho.Y),
		BackgroundColor3 = COR.fundo, Visible = false, Parent = raiz }, { canto(16), borda(COR.ouro, 3) })
	local escala = novo("UIScale", { Parent = quadro })
	local cabeca = novo("Frame", { Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = cor, Parent = quadro }, {
		canto(16),
		novo("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170)), Rotation = 90 }),
	})
	-- tapa os cantos redondos de baixo da faixa do título
	novo("Frame", { Position = UDim2.new(0, 0, 1, -16), Size = UDim2.new(1, 0, 0, 16), BackgroundColor3 = cor, BorderSizePixel = 0, Parent = cabeca }, {
		novo("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(190, 190, 190), Color3.fromRGB(170, 170, 170)), Rotation = 90 }),
	})
	rotulo({ Text = `{icone}  {titulo}`, Size = UDim2.new(1, -120, 0, 40), Position = UDim2.fromOffset(20, 9), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 32, Parent = cabeca })
	botao({ Text = "X", Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -52, 0, 7), TextSize = 26, Parent = cabeca }, COR.vermelho, function()
		fecharTodas()
	end)
	local corpo = novo("Frame", { Position = UDim2.fromOffset(16, 72), Size = UDim2.new(1, -32, 1, -88), BackgroundTransparency = 1, Parent = quadro })
	janelas[nome] = { quadro = quadro, escala = escala, aberta = false }
	return corpo
end

-- ------------------------------------------------------------------ menu da esquerda e dinheiro
local menu = novo("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(230, 300), BackgroundTransparency = 1, Parent = raiz }, {
	novo("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }),
})

local function itemMenu(ordem: number, icone: string, texto: string, cor: Color3, aoClicar: () -> ())
	local b = botao({ Size = UDim2.fromOffset(220, 60), LayoutOrder = ordem, Parent = menu }, cor, aoClicar)
	rotulo({ Text = icone, Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(10, 8), TextSize = 34, Parent = b })
	novo("Frame", { Position = UDim2.fromOffset(62, 12), Size = UDim2.fromOffset(2, 36), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.4, BorderSizePixel = 0, Parent = b })
	rotulo({ Text = texto, Size = UDim2.new(1, -84, 0, 36), Position = UDim2.fromOffset(74, 12), TextSize = 28, Parent = b })
end

local caixaDinheiro = novo("Frame", { Size = UDim2.fromOffset(220, 56), BackgroundColor3 = COR.fundo, BackgroundTransparency = 0.1, LayoutOrder = 10, Parent = menu }, {
	canto(12),
	borda(COR.ouro, 2),
})
rotulo({ Text = "💵", Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(10, 8), TextSize = 30, Parent = caixaDinheiro })
local textoDinheiro = rotulo({ Text = "$ 0", Size = UDim2.new(1, -66, 0, 36), Position = UDim2.fromOffset(56, 10), TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Color3.fromRGB(130, 230, 120), TextSize = 30, Parent = caixaDinheiro })
local dinheiroMostrado = 0
local function atualizarDinheiro()
	local valor = player:GetAttribute("Dinheiro")
	local alvo = if typeof(valor) == "number" then valor else 0
	-- o número "corre" até o valor novo
	local de = dinheiroMostrado
	dinheiroMostrado = alvo
	local contador = novo("NumberValue", { Value = de })
	contador.Changed:Connect(function(v: number)
		textoDinheiro.Text = "$ " .. Loja.formatar(v)
	end)
	local t = TweenService:Create(contador, TweenInfo.new(0.5), { Value = alvo })
	t.Completed:Once(function()
		textoDinheiro.Text = "$ " .. Loja.formatar(alvo)
		contador:Destroy()
	end)
	t:Play()
end
player:GetAttributeChangedSignal("Dinheiro"):Connect(atualizarDinheiro)
atualizarDinheiro()

-- estamina, no topo e no meio (o servidor gasta a cada repetição e a esteira recupera: src/server/main.server.luau)
local caixaEstamina = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(320, 56),
	BackgroundColor3 = COR.fundo, BackgroundTransparency = 0.1, Parent = raiz }, {
	canto(14),
	borda(COR.ouro, 2),
})
local coracao = rotulo({ Text = "❤️", Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(8, 8), TextSize = 30, Parent = caixaEstamina })
local trilhoEstamina = novo("Frame", { Position = UDim2.fromOffset(56, 32), Size = UDim2.new(1, -70, 0, 14), BackgroundColor3 = Color3.fromRGB(24, 18, 14), Parent = caixaEstamina }, { canto(7) })
local barraEstamina = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(226, 64, 84), Parent = trilhoEstamina }, { canto(7) })
local textoEstamina = rotulo({ Text = "Estamina", Size = UDim2.new(1, -70, 0, 20), Position = UDim2.fromOffset(56, 8), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 18, Parent = caixaEstamina })
-- o coração bate mais rápido quando ela está acabando
task.spawn(function()
	local escala = novo("UIScale", { Parent = coracao })
	while true do
		local v, maximo = player:GetAttribute("Estamina"), player:GetAttribute("EstaminaMax")
		local f = if typeof(v) == "number" and typeof(maximo) == "number" and maximo > 0 then v / maximo else 1
		local batida = 0.35 + 0.65 * f
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1.18 }):Play()
		task.wait(0.12)
		TweenService:Create(escala, TweenInfo.new(0.25), { Scale = 1 }):Play()
		task.wait(batida)
	end
end)
local function atualizarEstamina()
	local v, maximo = player:GetAttribute("Estamina"), player:GetAttribute("EstaminaMax")
	if typeof(v) ~= "number" or typeof(maximo) ~= "number" or maximo <= 0 then
		return
	end
	local f = math.clamp(v / maximo, 0, 1)
	textoEstamina.Text = `Estamina {v}/{maximo}`
	TweenService:Create(barraEstamina, TweenInfo.new(0.25), { Size = UDim2.fromScale(f, 1) }):Play()
	-- vermelho-coração cheia, mais escura quando está acabando
	barraEstamina.BackgroundColor3 = Color3.fromRGB(120, 30, 36):Lerp(Color3.fromRGB(226, 64, 84), math.clamp(f * 2.5, 0, 1))
end
player:GetAttributeChangedSignal("Estamina"):Connect(atualizarEstamina)
atualizarEstamina()

-- ------------------------------------------------------------------ missões (canto direito)
local NOMES = {} :: { [string]: string }
for chave, ex in Musculos.EXERCICIOS do
	NOMES[chave] = ex.nome
end

local painelMissoes = novo("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 96), Size = UDim2.fromOffset(300, 64 + Missoes.POR_VEZ * 62),
	BackgroundColor3 = COR.fundo, BackgroundTransparency = 0.1, Parent = raiz }, { canto(14), borda(COR.ouro, 2) })
rotulo({ Text = "📜 MISSÕES", Size = UDim2.fromOffset(180, 30), Position = UDim2.fromOffset(58, 6), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COR.ouro, TextSize = 26, Parent = painelMissoes })
local relogio = rotulo({ Text = "", Size = UDim2.fromOffset(150, 18), Position = UDim2.fromOffset(58, 36), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COR.apagado, TextSize = 16, Parent = painelMissoes })
local listaMissoes = novo("Frame", { Position = UDim2.fromOffset(10, 62), Size = UDim2.new(1, -20, 1, -70), BackgroundTransparency = 1, Parent = painelMissoes }, {
	novo("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
type Linha = { nome: TextLabel, conta: TextLabel, barra: Frame, premio: TextLabel, fundo: Frame }
local linhas: { Linha } = {}
for i = 1, Missoes.POR_VEZ do
	local fundo = novo("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = COR.fundoClaro, LayoutOrder = i, Parent = listaMissoes }, { canto(10) })
	local nome = rotulo({ Size = UDim2.new(1, -92, 0, 20), Position = UDim2.fromOffset(10, 6), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 18, Parent = fundo })
	local premio = rotulo({ Size = UDim2.fromOffset(80, 20), Position = UDim2.new(1, -88, 0, 6), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(130, 230, 120), TextSize = 18, Parent = fundo })
	local trilho = novo("Frame", { Position = UDim2.fromOffset(10, 34), Size = UDim2.new(1, -84, 0, 12), BackgroundColor3 = Color3.fromRGB(24, 18, 14), Parent = fundo }, { canto(6) })
	local barra = novo("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COR.ouro, Parent = trilho }, { canto(6) })
	local conta = rotulo({ Size = UDim2.fromOffset(64, 18), Position = UDim2.new(1, -70, 0, 31), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 16, Parent = fundo })
	linhas[i] = { nome = nome, conta = conta, barra = barra, premio = premio, fundo = fundo }
end

local function atualizarMissoes()
	local rodada = player:GetAttribute("Rodada")
	local feitas = player:GetAttribute("Missoes")
	if typeof(rodada) ~= "number" or typeof(feitas) ~= "string" then
		return
	end
	local contas = string.split(feitas, ",")
	for i, missao in Missoes.daRodada(rodada) do
		local l = linhas[i]
		local feito = tonumber(contas[i]) or 0
		local pronta = feito >= missao.alvo
		l.nome.Text = `{if pronta then "✔ " else ""}{missao.alvo}x {NOMES[missao.exercicio] or missao.exercicio}`
		l.nome.TextColor3 = if pronta then COR.verde else COR.texto
		l.conta.Text = `{math.min(feito, missao.alvo)}/{missao.alvo}`
		l.premio.Text = "$ " .. Loja.formatar(missao.recompensa)
		l.barra.BackgroundColor3 = if pronta then COR.verde else COR.ouro
		TweenService:Create(l.barra, TweenInfo.new(0.25), { Size = UDim2.fromScale(math.clamp(feito / missao.alvo, 0, 1), 1) }):Play()
	end
end
player:GetAttributeChangedSignal("Missoes"):Connect(atualizarMissoes)
player:GetAttributeChangedSignal("Rodada"):Connect(atualizarMissoes)
atualizarMissoes()

task.spawn(function()
	while true do
		local rodada = player:GetAttribute("Rodada")
		if typeof(rodada) == "number" then
			local falta = math.max(0, Missoes.fimDaRodada(rodada) - Workspace:GetServerTimeNow())
			relogio.Text = string.format("novas em %02d:%02d", falta // 60, falta % 60)
		end
		task.wait(1)
	end
end)

-- esconder / mostrar: o painel sai inteiro da tela e fica só uma setinha na borda para trazer de volta
local missoesVisiveis = true
local abaVoltar: TextButton
local function alternarMissoes()
	missoesVisiveis = not missoesVisiveis
	local destino = if missoesVisiveis then UDim2.new(1, -16, 0, 96) else UDim2.new(1, 340, 0, 96)
	TweenService:Create(painelMissoes, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Position = destino }):Play()
	abaVoltar.Visible = not missoesVisiveis
end
botao({ Text = "▶", Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(8, 10), TextSize = 22, Parent = painelMissoes }, COR.roxo, alternarMissoes)
abaVoltar = botao({ Text = "◀", Size = UDim2.fromOffset(40, 52), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 100), TextSize = 22, Parent = raiz }, COR.roxo, alternarMissoes)
abaVoltar.Visible = false

-- ------------------------------------------------------------------ loja
local corpoLoja = janela("Loja", "LOJA", "🛒", COR.verde, Vector2.new(720, 500))
local abas = novo("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Parent = corpoLoja }, {
	novo("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local grade = novo("ScrollingFrame", { Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 1, -54), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, ScrollBarImageColor3 = COR.ouro, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = corpoLoja }, {
	novo("UIGridLayout", { CellSize = UDim2.fromOffset(218, 196), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local categoriaAtual = Loja.CATEGORIAS[1]

local function conjunto(atributo: string): { [string]: boolean }
	local valor = player:GetAttribute(atributo)
	local resultado = {}
	if typeof(valor) == "string" then
		for _, parte in string.split(valor, ",") do
			local id = string.match(parte, "=(.+)$") or parte
			if id ~= "" then
				resultado[id] = true
			end
		end
	end
	return resultado
end

local montarLoja: () -> ()

local function pedir(acao: string, id: string)
	local ok, resposta = acaoLoja:InvokeServer(acao, id)
	if typeof(resposta) == "string" then
		aviso(resposta, if ok then COR.verde else COR.vermelho)
	end
end

montarLoja = function()
	for _, filho in grade:GetChildren() do
		if filho:IsA("Frame") then
			filho:Destroy()
		end
	end
	local itens, equipados = conjunto("Itens"), conjunto("Equipados")
	for ordem, item in Loja.ITENS do
		if item.categoria ~= categoriaAtual then
			continue
		end
		local cartao = novo("Frame", { BackgroundColor3 = COR.fundoClaro, LayoutOrder = ordem, Parent = grade }, { canto(12), borda(item.cor, 2) })
		local fundoIcone = novo("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(56, 56), BackgroundColor3 = item.cor, Parent = cartao }, { canto(12) })
		rotulo({ Text = item.icone, Size = UDim2.fromScale(1, 1), TextSize = 36, Parent = fundoIcone })
		rotulo({ Text = item.nome, Size = UDim2.new(1, -84, 0, 44), Position = UDim2.fromOffset(76, 14), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20, Parent = cartao }).TextWrapped = true
		local desc = rotulo({ Text = if item.regen then `{item.descricao} +{item.regen} regen de estamina/s.` else item.descricao, Size = UDim2.new(1, -20, 0, 54), Position = UDim2.fromOffset(10, 72), TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = COR.apagado, Font = Enum.Font.GothamMedium, TextSize = 14, Parent = cartao })
		desc.TextWrapped = true
		local base = UDim2.new(0, 10, 1, -58)
		if itens[item.id] then
			if item.lugar then
				local usando = equipados[item.id]
				botao({ Text = if usando then "Tirar" else "Equipar", Size = UDim2.new(1, -20, 0, 46), Position = base, Parent = cartao },
					if usando then COR.laranja else COR.azul, function()
						pedir(if usando then "tirar" else "equipar", item.id)
					end)
			else
				rotulo({ Text = "✔ Já é seu", Size = UDim2.new(1, -20, 0, 46), Position = base, TextColor3 = COR.verde, TextSize = 24, Parent = cartao })
			end
		else
			local largura = if item.robux then 0.5 else 1
			if item.preco then
				botao({ Text = "$ " .. Loja.formatar(item.preco), Size = UDim2.new(largura, if item.robux then -14 else -20, 0, 46), Position = base, TextSize = 20, Parent = cartao },
					COR.verde, function()
						pedir("comprar", item.id)
					end)
			end
			if item.robux then
				botao({ Text = `R$ {item.robux}`, Size = UDim2.new(0.5, -14, 0, 46), Position = UDim2.new(0.5, 4, 1, -58), TextSize = 20, Parent = cartao },
					Color3.fromRGB(40, 170, 90), function()
						pedir("robux", item.id)
					end)
			end
		end
	end
end

local botoesAbas: { [string]: TextButton } = {}
for ordem, categoria in Loja.CATEGORIAS do
	botoesAbas[categoria] = botao({ Text = categoria, Size = UDim2.fromOffset(160, 42), LayoutOrder = ordem, TextSize = 22, Parent = abas }, COR.fundoClaro, function()
		categoriaAtual = categoria
		for c, b in botoesAbas do
			b.BackgroundColor3 = if c == categoria then COR.ouro else COR.fundoClaro
		end
		montarLoja()
	end)
end
botoesAbas[categoriaAtual].BackgroundColor3 = COR.ouro
player:GetAttributeChangedSignal("Itens"):Connect(montarLoja)
player:GetAttributeChangedSignal("Equipados"):Connect(montarLoja)
montarLoja()

abrirLojaEvento.OnClientEvent:Connect(function(categoria: unknown)
	if typeof(categoria) == "string" and botoesAbas[categoria] then
		categoriaAtual = categoria
		for c, b in botoesAbas do
			b.BackgroundColor3 = if c == categoria then COR.ouro else COR.fundoClaro
		end
		montarLoja()
	end
	if not janelas.Loja.aberta then
		abrir("Loja")
	end
end)

-- ------------------------------------------------------------------ estatísticas
local corpoEstat = janela("Estatisticas", "ESTATÍSTICAS", "📊", COR.laranja, Vector2.new(560, 520))
local resumo = novo("Frame", { Size = UDim2.new(1, 0, 0, 80), BackgroundTransparency = 1, Parent = corpoEstat }, {
	novo("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local function cartaoResumo(ordem: number, titulo: string, cor: Color3): TextLabel
	local c = novo("Frame", { Size = UDim2.new(1 / 3, -7, 1, 0), BackgroundColor3 = COR.fundoClaro, LayoutOrder = ordem, Parent = resumo }, { canto(12), borda(cor, 2) })
	rotulo({ Text = titulo, Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(8, 6), TextColor3 = COR.apagado, TextSize = 18, Parent = c })
	return rotulo({ Text = "", Size = UDim2.new(1, -16, 0, 40), Position = UDim2.fromOffset(8, 30), TextColor3 = cor, TextSize = 34, Parent = c })
end
local textoForca = cartaoResumo(1, "💪 Força total", COR.ouro)
local textoAltura = cartaoResumo(2, "📏 Altura", COR.azul)
local textoRegen = cartaoResumo(3, "❤️ Regen estamina", COR.verde)
local listaGrupos = novo("ScrollingFrame", { Position = UDim2.fromOffset(0, 92), Size = UDim2.new(1, 0, 1, -92), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, ScrollBarImageColor3 = COR.ouro, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = corpoEstat }, {
	novo("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
})
type LinhaGrupo = { grupo: any, valor: TextLabel, barra: Frame }
local linhasGrupos: { LinhaGrupo } = {}
for ordem, grupo in MusculosConfig.GRUPOS do
	local l = novo("Frame", { Size = UDim2.new(1, -10, 0, 40), BackgroundColor3 = COR.fundoClaro, LayoutOrder = ordem, Parent = listaGrupos }, { canto(10) })
	novo("Frame", { Position = UDim2.fromOffset(8, 10), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = grupo.cor, Parent = l }, { canto(10) })
	rotulo({ Text = grupo.nome, Size = UDim2.fromOffset(150, 24), Position = UDim2.fromOffset(36, 8), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20, Parent = l })
	local trilho = novo("Frame", { Position = UDim2.fromOffset(196, 15), Size = UDim2.new(1, -310, 0, 10), BackgroundColor3 = Color3.fromRGB(24, 18, 14), Parent = l }, { canto(5) })
	local barra = novo("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = grupo.cor, Parent = trilho }, { canto(5) })
	local valor = rotulo({ Size = UDim2.fromOffset(100, 24), Position = UDim2.new(1, -108, 0, 8), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 20, Parent = l })
	table.insert(linhasGrupos, { grupo = grupo, valor = valor, barra = barra })
end

local function atualizarEstatisticas()
	local total = 0
	for _, musculo in Musculos.LISTA do
		local xp = player:GetAttribute(Musculos.atributo(musculo))
		total += Musculos.forca(if typeof(xp) == "number" then xp else 0)
	end
	textoForca.Text = Loja.formatar(total)
	for _, l in linhasGrupos do
		local soma = 0
		for _, musculo in l.grupo.musculos do
			local xp = player:GetAttribute(Musculos.atributo(musculo))
			soma += Musculos.forca(if typeof(xp) == "number" then xp else 0)
		end
		l.valor.Text = string.format("%.1f", soma / #l.grupo.musculos)
		-- a barra é o tamanho do músculo (o mesmo % que o corpo mostra)
		local progresso = player:GetAttribute(MusculosConfig.atributo(l.grupo.id))
		l.barra.Size = UDim2.fromScale(math.clamp(if typeof(progresso) == "number" then progresso else 0, 0, 1), 1)
	end
	-- altura: o avatar padrão tem uns 1,75 m e cresce com a escala de altura do corpo (src/server/Corpo.luau)
	local personagem = player.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local escala = humanoid and humanoid:FindFirstChild("BodyHeightScale")
	local altura = 1.75 * (if escala and escala:IsA("NumberValue") then escala.Value else 1)
	textoAltura.Text = string.format("%.2f m", altura)
	-- recuperação por segundo descansando (base + acessórios: src/server/main.server.luau)
	local regen = player:GetAttribute("EstaminaRegen")
	textoRegen.Text = if typeof(regen) == "number" then `+{regen}/s` else "-"
end

-- ------------------------------------------------------------------ menu
itemMenu(1, "🛒", "Loja", COR.verde, function()
	abrir("Loja")
end)
itemMenu(2, "📊", "Estatísticas", COR.laranja, function()
	atualizarEstatisticas()
	abrir("Estatisticas")
end)
itemMenu(3, "📜", "Missões", COR.roxo, function()
	alternarMissoes()
end)

-- as estatísticas abertas acompanham o treino
task.spawn(function()
	while true do
		task.wait(1)
		if janelas.Estatisticas.aberta then
			atualizarEstatisticas()
		end
	end
end)

-- ------------------------------------------------------------------ música (em cima, no meio)
-- Faixas livres da Creator Store (DistroKid, criador verificado). Tocam só na tela de cada jogador (API de áudio:
-- AudioPlayer -> Wire -> AudioDeviceOutput). Pausar guarda onde parou; quando uma acaba, vem a próxima.
local FAIXAS = {
	{ nome = "Mass Protocol", id = 116178920952188 },
	{ nome = "Heavy Ambition", id = 75178479436876 },
	{ nome = "Burn Phase", id = 111109727936195 },
	{ nome = "Blackout Mode", id = 120323130978542 },
	{ nome = "Steel Over Flesh", id = 136969282109646 },
}
local tocador = novo("AudioPlayer", { Name = "Musica", Volume = 0.35, Parent = tela })
local saida = novo("AudioDeviceOutput", { Parent = tela })
novo("Wire", { SourceInstance = tocador, TargetInstance = saida, Parent = tela })
local faixa = 1
local tocando = true

local caixaMusica = novo("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 12), Size = UDim2.fromOffset(380, 64),
	BackgroundColor3 = COR.fundo, BackgroundTransparency = 0.1, Parent = raiz }, { canto(14), borda(COR.ouro, 2) })
local disco = novo("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = COR.verde, Parent = caixaMusica }, { canto(22) })
rotulo({ Text = "🎵", Size = UDim2.fromScale(1, 1), TextSize = 26, Parent = disco })
local nomeFaixa = rotulo({ Text = "", Size = UDim2.fromOffset(170, 24), Position = UDim2.fromOffset(64, 8), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20, Parent = caixaMusica })
local trilhoMusica = novo("Frame", { Position = UDim2.fromOffset(64, 40), Size = UDim2.fromOffset(170, 6), BackgroundColor3 = Color3.fromRGB(24, 18, 14), Parent = caixaMusica }, { canto(3) })
local barraMusica = novo("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COR.verde, Parent = trilhoMusica }, { canto(3) })
local botaoPlay: TextButton

local function tocar()
	local f = FAIXAS[faixa]
	nomeFaixa.Text = f.nome
	tocador:Stop()
	tocador.Asset = `rbxassetid://{f.id}`
	tocador.TimePosition = 0
	if tocando then
		tocador:Play()
	end
end
local function trocar(passo: number)
	faixa = (faixa - 1 + passo) % #FAIXAS + 1
	tocar()
end
local function alternarMusica()
	tocando = not tocando
	if tocando then
		tocador:Play()
	else
		tocador:Stop() -- o Stop do AudioPlayer pausa: o TimePosition fica onde parou
	end
	(botaoPlay:FindFirstChildOfClass("TextLabel") :: TextLabel).Text = if tocando then "II" else "▶"
end
botao({ Text = "⏮", Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -140, 0, 12), TextSize = 20, Parent = caixaMusica }, COR.fundoClaro, function()
	trocar(-1)
end)
botaoPlay = botao({ Text = "II", Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -96, 0, 10), TextSize = 22, Parent = caixaMusica }, COR.verde, alternarMusica)
botao({ Text = "⏭", Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 12), TextSize = 20, Parent = caixaMusica }, COR.fundoClaro, function()
	trocar(1)
end)
tocador.Ended:Connect(function()
	trocar(1)
end)
task.spawn(function()
	while true do
		local total = tocador.TimeLength
		barraMusica.Size = UDim2.fromScale(if total > 0 then math.clamp(tocador.TimePosition / total, 0, 1) else 0, 1)
		disco.Rotation = if tocando then (disco.Rotation + 6) % 360 else disco.Rotation
		task.wait(0.1)
	end
end)
faixa = math.random(#FAIXAS)
tocar()

tela.Parent = player:WaitForChild("PlayerGui")
