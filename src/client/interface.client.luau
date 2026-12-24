--!strict
-- INTERFACE DO JOGADOR: menu (Loja, Presentes, Atributos, Missões, Evento, Classe, Inventário, Ajustes), dinheiro, painel de
-- missões (esconde e mostra), janelas e os avisos. Identidade do OLYMPUS (src/client/Estilo.luau): mármore escuro,
-- moldura de bronze com filete dourado, a grega sob o título e ícones desenhados no lugar de emojis. Só LÊ o que o servidor publica (atributos do jogador); comprar e equipar é
-- pedido ao servidor (src/server/Economia.luau), que confere tudo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Loja = require(Shared:WaitForChild("Loja"))
local Missoes = require(Shared:WaitForChild("Missoes"))
local Evento = require(Shared:WaitForChild("Evento"))
local Musculos = require(Shared:WaitForChild("Musculos"))
local MusculosConfig = require(Shared:WaitForChild("MusculosConfig"))

local acaoLoja = ReplicatedStorage:WaitForChild("AcaoLoja") :: RemoteFunction
local notificar = ReplicatedStorage:WaitForChild("Notificar") :: RemoteEvent
local abrirLojaEvento = ReplicatedStorage:WaitForChild("AbrirLoja") :: RemoteEvent
local abrirMarquinhoEvento = ReplicatedStorage:WaitForChild("AbrirMarquinho") :: RemoteEvent
local abrirRecepcaoEvento = ReplicatedStorage:WaitForChild("AbrirRecepcao") :: RemoteEvent
local acaoEvento = ReplicatedStorage:WaitForChild("EventoAcao") :: RemoteEvent

local player = Players.LocalPlayer

local Estilo = require(script.Parent:WaitForChild("Estilo"))
local Musica = require(script.Parent:WaitForChild("Musica"))
local COR, FONTE = Estilo.COR, Estilo.FONTE
local novo, canto, borda, rotulo, botao = Estilo.novo, Estilo.canto, Estilo.borda, Estilo.rotulo, Estilo.botao
local titulo, icone, IMG = Estilo.titulo, Estilo.icone, Estilo.IMG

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
local avisos = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 110), Size = UDim2.fromOffset(420, 300), BackgroundTransparency = 1, ZIndex = 60, Parent = raiz }, {
	novo("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }),
})
local contaAvisos = 0
local function aviso(texto: string, cor: Color3?)
	if texto == "" then
		return
	end
	texto = Loja.numeros(texto)
	contaAvisos += 1
	local caixa = novo("Frame", { Size = UDim2.fromOffset(380, 44), BackgroundColor3 = COR.fundo, BackgroundTransparency = 0.05, LayoutOrder = contaAvisos, Parent = avisos }, {
		canto(8),
		borda(cor or COR.ouro, 2),
	})
	Estilo.marmorizar(caixa, 8, 0.4)
	novo("Frame", { Position = UDim2.new(0, 10, 1, -3), Size = UDim2.new(1, -20, 0, 1), BackgroundColor3 = COR.ouro, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = caixa })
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
	-- no tutorial da primeira vez só abrem os presentes (fazem parte dele) e os ajustes
	if player:GetAttribute("TutorialObrigatorio") and nome ~= "Presentes" and nome ~= "Config" then
		aviso("Termine o tutorial primeiro: siga as setas", COR.ouro)
		return
	end
	local j = janelas[nome]
	fecharTodas(nome)
	if j.aberta then
		fecharTodas()
		return
	end
	j.aberta = true
	j.quadro.Visible = true
	j.escala.Scale = 0.7
	-- (tela baixa, como a do celular: a janela encolhe até caber inteira)
	local cabe = raiz.AbsoluteSize / escalaTela.Scale
	local alvo = math.min(1, cabe.Y * 0.95 / j.quadro.Size.Y.Offset, cabe.X * 0.96 / j.quadro.Size.X.Offset)
	TweenService:Create(j.escala, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = alvo }):Play()
end

-- mármore escuro com moldura de bronze e losangos nos cantos; a cabeça é uma faixa escura tingida com a cor da
-- janela (cada tela tem a sua), com o ícone, o título em serifa dourada e a grega embaixo
local function janela(nome: string, textoTitulo: string, imagem: string, cor: Color3, tamanho: Vector2): Frame
	local quadro = novo("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), Size = UDim2.fromOffset(tamanho.X, tamanho.Y + 14),
		BackgroundColor3 = COR.fundo, Visible = false, ZIndex = 50, Parent = raiz }, { canto(12) }) -- (por cima do HUD)
	Estilo.marmorizar(quadro, 12)
	Estilo.moldura(quadro, 12, true)
	local escala = novo("UIScale", { Parent = quadro })
	local cabeca = novo("Frame", { Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, 56), BackgroundColor3 = cor:Lerp(COR.fundo, 0.5), BorderSizePixel = 0,
		Parent = quadro }, {
		canto(8),
		novo("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(110, 106, 104)), Rotation = 90 }),
	})
	icone(imagem, { Position = UDim2.fromOffset(8, 2), Size = UDim2.fromOffset(52, 52), Parent = cabeca })
	titulo({ Name = "Titulo", Text = textoTitulo, Size = UDim2.new(1, -140, 0, 36), Position = UDim2.fromOffset(68, 10), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 30, Parent = cabeca })
	Estilo.meandro(quadro, UDim2.fromOffset(14, 68), UDim.new(1, -28), 12, COR.bronze)
	botao({ Text = "X", Size = UDim2.fromOffset(42, 42), Position = UDim2.new(1, -50, 0, 7), TextSize = 22, Parent = cabeca }, COR.vinho, function()
		fecharTodas()
	end)
	local corpo = novo("Frame", { Position = UDim2.fromOffset(16, 88), Size = UDim2.new(1, -32, 1, -102), BackgroundTransparency = 1, Parent = quadro })
	janelas[nome] = { quadro = quadro, escala = escala, aberta = false }
	return corpo
end

-- ------------------------------------------------------------------ menu da esquerda e dinheiro
local menu = novo("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0), Size = UDim2.fromOffset(230, 690), BackgroundTransparency = 1, Parent = raiz }, {
	novo("UIListLayout", { Name = "Lista", FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }),
})

-- botão de mármore com o ícone, um filete na cor da tela (à esquerda) e o nome
local function itemMenu(ordem: number, imagem: string, texto: string, cor: Color3, aoClicar: () -> ()): (TextButton, TextLabel)
	local b = botao({ Size = UDim2.fromOffset(220, 60), LayoutOrder = ordem, Parent = menu }, COR.fundoClaro, aoClicar)
	Estilo.marmorizar(b, 8, 0.4)
	novo("Frame", { Name = "Faixa", Position = UDim2.fromOffset(5, 10), Size = UDim2.new(0, 4, 1, -20), BackgroundColor3 = cor, BorderSizePixel = 0, Parent = b }, { canto(2) })
	icone(imagem, { Position = UDim2.fromOffset(13, 5), Size = UDim2.fromOffset(50, 50), Parent = b })
	novo("Frame", { Name = "Divisa", Position = UDim2.fromOffset(66, 12), Size = UDim2.fromOffset(1, 36), BackgroundColor3 = COR.ouro, BackgroundTransparency = 0.45, BorderSizePixel = 0, Parent = b })
	return b, rotulo({ Name = "Nome", Text = texto, Size = UDim2.new(1, -84, 0, 34), Position = UDim2.fromOffset(74, 13), TextSize = 26, Parent = b })
end

local caixaDinheiro = Estilo.painel({ Size = UDim2.fromOffset(220, 56), LayoutOrder = 10, Parent = menu }, 10)
icone(IMG.Dinheiro, { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(8, 6), Parent = caixaDinheiro })
local textoDinheiro = rotulo({ Text = "$ 0", Size = UDim2.new(1, -66, 0, 36), Position = UDim2.fromOffset(58, 10), TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = COR.dinheiro, TextSize = 30, Parent = caixaDinheiro })
local dinheiroMostrado = 0
local animacaoDinheiro = 0
local function atualizarDinheiro()
	local valor = player:GetAttribute("Dinheiro")
	local alvo = if typeof(valor) == "number" then valor else 0
	-- o número "corre" até o valor novo. Só a animação mais nova escreve: duas seguidas (o valor chega logo ao
	-- entrar) terminavam juntas e a velha podia deixar "$ 0" na tela com o dinheiro certo no servidor
	animacaoDinheiro += 1
	local minha = animacaoDinheiro
	local de = dinheiroMostrado
	dinheiroMostrado = alvo
	local contador = novo("NumberValue", { Value = de })
	contador.Changed:Connect(function(v: number)
		if minha == animacaoDinheiro then
			textoDinheiro.Text = "$ " .. Loja.formatar(v)
		end
	end)
	local t = TweenService:Create(contador, TweenInfo.new(0.5), { Value = alvo })
	t.Completed:Once(function()
		if minha == animacaoDinheiro then
			textoDinheiro.Text = "$ " .. Loja.formatar(alvo)
		end
		contador:Destroy()
	end)
	t:Play()
end
player:GetAttributeChangedSignal("Dinheiro"):Connect(atualizarDinheiro)
atualizarDinheiro()

-- estamina, no topo e no meio (o servidor gasta a cada repetição e a esteira recupera: src/server/main.server.luau)
local caixaEstamina = Estilo.painel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(320, 56), Parent = raiz }, 10)
local coracao = icone(IMG.Estamina, { Size = UDim2.fromOffset(42, 42), Position = UDim2.fromOffset(8, 7), Parent = caixaEstamina })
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

local painelMissoes = Estilo.painel({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 96), Size = UDim2.fromOffset(300, 64 + Missoes.POR_VEZ * 62),
	Parent = raiz }, 12)
icone(IMG.Missoes, { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -50, 0, 8), Parent = painelMissoes })
titulo({ Text = "MISSÕES", Size = UDim2.fromOffset(180, 30), Position = UDim2.fromOffset(58, 6), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 24, Parent = painelMissoes })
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
		l.nome.Text = `{missao.alvo}x {NOMES[missao.exercicio] or missao.exercicio}`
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
botao({ Icone = IMG.Seta, Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(10, 10), Parent = painelMissoes }, COR.fundoClaro, alternarMissoes)
abaVoltar = botao({ Icone = IMG.Seta, Rotacao = 180, Size = UDim2.fromOffset(40, 52), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 100), Parent = raiz },
	COR.fundoClaro, alternarMissoes)
abaVoltar.Visible = false

-- ------------------------------------------------------------------ loja (src/client/PremiumTela.luau)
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

-- "id=3,..." (atributo Niveis): nível de cada acessório que o jogador tem
local function niveis(): { [string]: number }
	local resultado = {}
	local valor = player:GetAttribute("Niveis")
	if typeof(valor) == "string" then
		for _, parte in string.split(valor, ",") do
			local id, n = string.match(parte, "^(.-)=(%d+)$")
			if id and n then
				resultado[id] = tonumber(n) :: number
			end
		end
	end
	return resultado
end

local function pedir(acao: string, id: string)
	local ok, resposta = acaoLoja:InvokeServer(acao, id)
	if typeof(resposta) == "string" then
		aviso(resposta, if ok then COR.verde else COR.vermelho)
	end
end

local PremiumTela = require(script.Parent:WaitForChild("PremiumTela"))
local corpoLoja = janela("Loja", "LOJA DO OLIMPO", IMG.Loja, COR.ouro, PremiumTela.JANELA)
local mostrarAba = PremiumTela.montar(corpoLoja, pedir, aviso, function()
	abrir("Classe")
end)
abrirLojaEvento.OnClientEvent:Connect(function(aba: unknown)
	mostrarAba(if typeof(aba) == "string" then aba else nil)
	if not janelas.Loja.aberta then
		abrir("Loja")
	end
end)
require(script.Parent:WaitForChild("ImpulsosHud")).montar(raiz)

-- ------------------------------------------------------------------ loja do Marquinho: os acessórios e a evolução deles
-- (src/client/Evolucao.luau). Só abre no balcão dele: a evolução não aparece em nenhum outro lugar. Quem decide é
-- sempre o servidor, que confere a distância, o dinheiro e o nível em todo pedido.
local Evolucao = require(script.Parent:WaitForChild("Evolucao"))
local corpoMarq = janela("Marquinho", "RELÍQUIAS DO MARQUINHO", IMG.Marquinho, COR.bronze, Evolucao.JANELA)
local evolucao = Evolucao.montar(corpoMarq, function()
	local dinheiro = player:GetAttribute("Dinheiro")
	return { itens = conjunto("Itens"), niveis = niveis(), equipados = conjunto("Equipados"), dinheiro = if typeof(dinheiro) == "number" then dinheiro else 0 }
end, pedir, function()
	return janelas.Marquinho.aberta
end)
for _, atributo in { "Itens", "Niveis", "Equipados", "Dinheiro" } do
	player:GetAttributeChangedSignal(atributo):Connect(evolucao.atualizar)
end
abrirMarquinhoEvento.OnClientEvent:Connect(function()
	evolucao.abrir()
	if not janelas.Marquinho.aberta then
		abrir("Marquinho")
	end
end)

-- ------------------------------------------------------------------ inventário
-- O que é seu: equipar/tirar e mostrar/esconder (escondido continua equipado e dando o bônus, só não aparece no
-- corpo: src/server/Economia.luau).
local corpoInv = janela("Inventario", "INVENTÁRIO", IMG.Inventario, Color3.fromRGB(150, 100, 60), Vector2.new(720, 500))
local gradeInv = novo("ScrollingFrame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
	ScrollBarImageColor3 = COR.ouro, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = corpoInv }, {
	novo("UIGridLayout", { CellSize = UDim2.fromOffset(218, 209), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local vazioInv = rotulo({ Text = "Nada aqui ainda.\nAcessórios: loja do Marquinho, na Câmara das Relíquias.\nBuffs: na Loja do menu.", Size = UDim2.new(1, 0, 0, 80), Position = UDim2.new(0, 0, 0.4, 0),
	TextColor3 = COR.apagado, TextSize = 24, Parent = corpoInv })

local function montarInventario()
	for _, filho in gradeInv:GetChildren() do
		if filho:IsA("Frame") then
			filho:Destroy()
		end
	end
	local itens, equipados, ocultos = conjunto("Itens"), conjunto("Equipados"), conjunto("Ocultos")
	local quantos = 0
	for ordem, item in Loja.ITENS do
		if not itens[item.id] then
			continue
		end
		quantos += 1
		local usando = equipados[item.id] == true
		local escondido = ocultos[item.id] == true
		local cartao = novo("Frame", { BackgroundColor3 = COR.fundoClaro, LayoutOrder = if item.lugar then ordem else 1000 + ordem, Parent = gradeInv }, { canto(12), borda(if usando then item.cor else COR.fundo, 2) })
		-- (o fundo é a cor do item escurecida: o ícone desenhado aparece por cima)
		local fundoIcone = novo("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(56, 56), BackgroundColor3 = item.cor:Lerp(Color3.new(0, 0, 0), 0.55),
			Parent = cartao }, { canto(12), borda(item.cor, 1) })
		novo("ImageLabel", { Image = item.icone, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6),
			Parent = fundoIcone })
		rotulo({ Text = item.nome, Size = UDim2.new(1, -84, 0, 36), Position = UDim2.fromOffset(76, 4), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 19, Parent = cartao }).TextWrapped = true
		-- situação: equipado (e se aparece) ou guardado
		local situacao, corSituacao
		if not item.lugar then
			situacao, corSituacao = "Liberado", COR.dinheiro
		elseif not usando then
			situacao, corSituacao = "Guardado", COR.apagado
		elseif escondido then
			situacao, corSituacao = "Equipado · escondido", Color3.fromRGB(170, 190, 255)
		else
			situacao, corSituacao = "Equipado · visível", COR.dinheiro
		end
		rotulo({ Text = situacao, Size = UDim2.new(1, -84, 0, 16), Position = UDim2.fromOffset(76, 40), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = corSituacao,
			Font = Enum.Font.GothamBold, TextSize = 14, Parent = cartao })
		local nivel = niveis()[item.id] or 1
		local bonus = Loja.textoBonus(item, nivel)
		if item.categoria == "Acessórios" then
			Estilo.estrelas(cartao, nivel, Loja.NIVEL_MAXIMO, 14, { Position = UDim2.fromOffset(76, 57) })
		end
		novo("Frame", { Position = UDim2.fromOffset(10, 74), Size = UDim2.new(1, -20, 0, 36), BackgroundColor3 = if bonus then Color3.fromRGB(30, 60, 34) else COR.fundo,
			Parent = cartao }, { canto(6) })
		local l = rotulo({ Text = bonus or item.descricao, Position = UDim2.fromOffset(14, 76), Size = UDim2.new(1, -28, 0, 32),
			TextColor3 = if bonus and usando then Color3.fromRGB(150, 240, 140) else COR.apagado, TextSize = 15, Parent = cartao })
		l.TextWrapped = true
		if item.lugar then
			botao({ Text = if usando then "Tirar" else "Equipar", Size = UDim2.new(1, -20, 0, 38), Position = UDim2.new(0, 10, 1, -91), TextSize = 20, Parent = cartao },
				if usando then COR.laranja else COR.azul, function()
					pedir(if usando then "tirar" else "equipar", item.id)
				end)
			botao({ Text = if escondido then "Mostrar no corpo" else "Esconder do corpo", Icone = if escondido then IMG.Olho else IMG.OlhoFechado, Size = UDim2.new(1, -20, 0, 38), Position = UDim2.new(0, 10, 1, -48),
				TextSize = 18, Parent = cartao }, if escondido then COR.verde else COR.roxo, function()
					pedir(if escondido then "mostrar" else "esconder", item.id)
				end)
		end
	end
	vazioInv.Visible = quantos == 0
end
for _, atributo in { "Itens", "Equipados", "Ocultos", "Niveis" } do
	player:GetAttributeChangedSignal(atributo):Connect(montarInventario)
end
montarInventario()

-- ------------------------------------------------------------------ recepção: tutorial e missões
-- A recepcionista (src/server/Economia.luau) só abre isto: o tutorial em páginas e o painel de missões.
local PAGINAS_TUTORIAL = {
	{ IMG.Classe, "Bem-vindo ao Olympus!", "Aqui você treina, fica forte e o seu corpo cresce de verdade: cada músculo aparece conforme você treina ele." },
	{ IMG.Marquinho, "Treinando", "Chegue perto de um aparelho e segure E. No aparelho, clique (ou toque na tela) para cada repetição e aperte Espaço para sair. Quanto mais pesado, mais força você ganha, mas ninguém avisa o seu limite: se passar dele, a repetição falha." },
	{ IMG.Proxima, "Correr", "Segure Shift para correr. No celular, toque no botão ao lado do pulo; no controle, aperte o analógico esquerdo." },
	{ IMG.Estamina, "Estamina", "Cada repetição gasta estamina. Pare um pouco para recuperar, ou corra na esteira: correr também aumenta a sua estamina máxima." },
	{ IMG.Missoes, "Missões", "O painel da direita tem as missões rápidas: trocam a cada 10 minutos. Aqui na recepção ficam as missões diárias: só suas, bem mais difíceis e com prêmios enormes. Trocam todo dia." },
	{ IMG.Presente, "Presentes e bênçãos", "Todo dia há um presente esperando no menu Presentes. Alguns trazem invocações: use na aba Bênçãos da Loja para receber o favor de um deus do Olimpo." },
	{ IMG.Loja, "Lojas", "Na Loja do menu, a aba Permanentes tem o que se compra com o dinheiro do jogo: força em dobro, estamina em dobro e a classe Zeus. Os acessórios ficam na loja do Marquinho, na Câmara das Relíquias (a cúpula dourada, a leste do salão): cada um tem 5 níveis." },
	{ IMG.Evento, "Classes e Evento", "No menu Classe você sorteia classes com bônus de força e estamina. E no coliseu acontece o evento Espada na Areia, com prêmios em dinheiro." },
}
local corpoRec = janela("Recepcao", "RECEPÇÃO", IMG.Recepcao, Color3.fromRGB(176, 96, 130), Vector2.new(620, 440))
local inicioRec = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = corpoRec })
rotulo({ Text = "\"Oi! Bem-vindo à academia. Quer aprender como tudo funciona ou ver as missões de hoje?\"", Size = UDim2.new(1, 0, 0, 70),
	TextColor3 = COR.texto, Font = Enum.Font.GothamBold, TextSize = 22, Parent = inicioRec }).TextWrapped = true
local tutorialRec = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = corpoRec })
local iconePagina = icone("", { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(0, -2), Parent = tutorialRec })
local tituloPagina = titulo({ Size = UDim2.new(1, -100, 0, 40), Position = UDim2.fromOffset(50, 0), TextSize = 28, Parent = tutorialRec })
local textoPagina = rotulo({ Size = UDim2.new(1, -20, 0, 170), Position = UDim2.fromOffset(10, 52), TextColor3 = COR.texto, Font = Enum.Font.GothamMedium, TextSize = 21,
	TextYAlignment = Enum.TextYAlignment.Top, Parent = tutorialRec })
textoPagina.TextWrapped = true
local contaPagina = rotulo({ Size = UDim2.new(1, 0, 0, 24), Position = UDim2.new(0, 0, 1, -94), TextColor3 = COR.apagado, TextSize = 18, Parent = tutorialRec })
local pagina = 1
local proximaPagina: TextButton
local function mostrarPagina(n: number)
	pagina = math.clamp(n, 1, #PAGINAS_TUTORIAL)
	iconePagina.Image = PAGINAS_TUTORIAL[pagina][1]
	tituloPagina.Text = PAGINAS_TUTORIAL[pagina][2]
	textoPagina.Text = PAGINAS_TUTORIAL[pagina][3]
	contaPagina.Text = `{pagina} / {#PAGINAS_TUTORIAL}`
	proximaPagina.Text = if pagina == #PAGINAS_TUTORIAL then "Entendi!" else "Próximo"
end
botao({ Text = "Voltar", Icone = IMG.Seta, Rotacao = 180, Size = UDim2.new(0.5, -6, 0, 56), Position = UDim2.new(0, 0, 1, -60), TextSize = 22, Parent = tutorialRec }, COR.fundoClaro, function()
	if pagina == 1 then
		tutorialRec.Visible, inicioRec.Visible = false, true
	else
		mostrarPagina(pagina - 1)
	end
end)
proximaPagina = botao({ Text = "Próximo", Size = UDim2.new(0.5, -6, 0, 56), Position = UDim2.new(0.5, 6, 1, -60), TextSize = 22, Parent = tutorialRec }, COR.verde, function()
	if pagina == #PAGINAS_TUTORIAL then
		fecharTodas()
	else
		mostrarPagina(pagina + 1)
	end
end)
botao({ Text = "Fazer o tutorial", Icone = IMG.Seta, TamanhoIcone = 44, Size = UDim2.new(1, -40, 0, 76), Position = UDim2.fromOffset(20, 84), TextSize = 28, Parent = inicioRec }, COR.verde, function()
	fecharTodas();
	(ReplicatedStorage:WaitForChild("TutorialAcao") :: RemoteEvent):FireServer("comecar")
end)
botao({ Text = "Guia da academia", Icone = IMG.Livro, TamanhoIcone = 54, Size = UDim2.new(1, -40, 0, 76), Position = UDim2.fromOffset(20, 170), TextSize = 28, Parent = inicioRec }, COR.azul, function()
	inicioRec.Visible, tutorialRec.Visible = false, true
	mostrarPagina(1)
end)
-- missões diárias: a lista sai de Missoes.diarias(dia, UserId) (a mesma conta do servidor) e o progresso do
-- atributo "Diarias" ("dia;3,120,0,7"). Só aparecem aqui.
local diariasRec = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = corpoRec })
titulo({ Text = "MISSÕES DIÁRIAS", Size = UDim2.new(0.6, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 24, Parent = diariasRec })
local relogioDiarias = rotulo({ Size = UDim2.new(0.4, 0, 0, 30), Position = UDim2.fromScale(0.6, 0), TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = COR.apagado, TextSize = 17, Parent = diariasRec })
type LinhaDiaria = { texto: TextLabel, barra: Frame, conta: TextLabel, premio: TextLabel, caixa: Frame }
local linhasDiarias: { LinhaDiaria } = {}
for i = 1, Missoes.DIARIAS_POR_DIA do
	local caixa = novo("Frame", { Position = UDim2.fromOffset(0, 38 + (i - 1) * 64), Size = UDim2.new(1, 0, 0, 58), BackgroundColor3 = COR.fundoClaro, Parent = diariasRec }, { canto(10) })
	local texto = rotulo({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(10, 4), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 17, Parent = caixa })
	texto.TextWrapped = true
	local trilho = novo("Frame", { Position = UDim2.fromOffset(10, 36), Size = UDim2.new(1, -150, 0, 12), BackgroundColor3 = Color3.fromRGB(24, 18, 14), Parent = caixa }, { canto(6) })
	local barra = novo("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COR.roxo, Parent = trilho }, { canto(6) })
	local premio = rotulo({ Size = UDim2.fromOffset(130, 26), Position = UDim2.new(1, -136, 0, 4), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COR.verde, TextSize = 20, Parent = caixa })
	local conta = rotulo({ Size = UDim2.fromOffset(130, 20), Position = UDim2.new(1, -136, 0, 32), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COR.apagado, TextSize = 16, Parent = caixa })
	linhasDiarias[i] = { texto = texto, barra = barra, conta = conta, premio = premio, caixa = caixa }
end
botao({ Text = "Voltar", Icone = IMG.Seta, Rotacao = 180, TamanhoIcone = 24, Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0, 0, 1, -40), TextSize = 20, Parent = diariasRec }, COR.fundoClaro, function()
	diariasRec.Visible, inicioRec.Visible = false, true
end)
local function atualizarDiarias()
	local valor = player:GetAttribute("Diarias")
	local dia, resto = if typeof(valor) == "string" then string.match(valor, "^(%-?%d+);(.*)$") else nil, nil
	local hoje = Missoes.dia(Workspace:GetServerTimeNow())
	local feitas = {}
	if dia and tonumber(dia) == hoje then
		for _, v in string.split(resto or "", ",") do
			table.insert(feitas, tonumber(v) or 0)
		end
	end
	for i, missao in Missoes.diarias(hoje, player.UserId) do
		local l = linhasDiarias[i]
		local feito = math.min(feitas[i] or 0, missao.alvo)
		local pronta = feito >= missao.alvo
		l.texto.Text = missao.texto
		l.texto.TextColor3 = if pronta then COR.verde else COR.texto
		l.barra.Size = UDim2.fromScale(feito / missao.alvo, 1)
		l.barra.BackgroundColor3 = if pronta then COR.verde else COR.roxo
		l.conta.Text = `{Loja.formatar(feito)} / {Loja.formatar(missao.alvo)}`
		l.premio.Text = "$ " .. Loja.formatar(missao.recompensa)
	end
end
player:GetAttributeChangedSignal("Diarias"):Connect(atualizarDiarias)
task.spawn(function()
	local ultimoDia = -1
	while true do
		local agora = Workspace:GetServerTimeNow()
		local falta = math.max(0, Missoes.fimDoDia(Missoes.dia(agora)) - agora)
		relogioDiarias.Text = string.format("novas em %02d:%02d:%02d", falta // 3600, falta % 3600 // 60, falta % 60)
		if Missoes.dia(agora) ~= ultimoDia then -- virou o dia: lista nova
			ultimoDia = Missoes.dia(agora)
			atualizarDiarias()
		end
		task.wait(1)
	end
end)
botao({ Text = "Missões diárias", Icone = IMG.Missoes, TamanhoIcone = 54, Size = UDim2.new(1, -40, 0, 76), Position = UDim2.fromOffset(20, 256), TextSize = 28, Parent = inicioRec }, COR.roxo, function()
	inicioRec.Visible, diariasRec.Visible = false, true
	atualizarDiarias()
end)
abrirRecepcaoEvento.OnClientEvent:Connect(function()
	inicioRec.Visible, tutorialRec.Visible, diariasRec.Visible = true, false, false
	if not janelas.Recepcao.aberta then
		abrir("Recepcao")
	end
end)

-- ------------------------------------------------------------------ estatísticas
local corpoEstat = janela("Estatisticas", "ATRIBUTOS", IMG.Atributos, COR.laranja, Vector2.new(560, 550))
local resumo = novo("Frame", { Size = UDim2.new(1, 0, 0, 80), BackgroundTransparency = 1, Parent = corpoEstat }, {
	novo("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local function cartaoResumo(ordem: number, imagem: string, nome: string, cor: Color3): TextLabel
	local c = Estilo.painel({ Size = UDim2.new(1 / 3, -7, 1, 0), LayoutOrder = ordem, Parent = resumo }, 10)
	icone(imagem, { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(8, 20), Parent = c })
	rotulo({ Text = nome, Size = UDim2.new(1, -60, 0, 20), Position = UDim2.fromOffset(52, 10), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COR.apagado,
		TextSize = 16, Parent = c })
	return rotulo({ Text = "", Size = UDim2.new(1, -60, 0, 36), Position = UDim2.fromOffset(52, 32), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = cor,
		TextSize = 30, Parent = c })
end
local textoForca = cartaoResumo(1, IMG.Forca, "Força total", COR.ouro)
local textoAltura = cartaoResumo(2, IMG.Altura, "Altura", COR.marmore)
local textoRegen = cartaoResumo(3, IMG.Regen, "Regen estamina", COR.dinheiro)
titulo({ Text = "MÚSCULOS", Position = UDim2.fromOffset(0, 90), Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20, Parent = corpoEstat })
Estilo.meandro(corpoEstat, UDim2.fromOffset(120, 98), UDim.new(1, -120), 10, COR.bronze)
local listaGrupos = novo("ScrollingFrame", { Position = UDim2.fromOffset(0, 122), Size = UDim2.new(1, 0, 1, -122), BackgroundTransparency = 1, BorderSizePixel = 0,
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
itemMenu(0, IMG.Loja, "Loja", COR.verde, function()
	abrir("Loja")
end)
local PresentesTela = require(script.Parent:WaitForChild("PresentesTela"))
local corpoPresentes = janela("Presentes", "PRESENTES DO OLIMPO", IMG.Presente, COR.vinho, PresentesTela.JANELA)
local botaoPresentes = itemMenu(1, IMG.Presente, "Presentes", COR.ouro, function()
	abrir("Presentes")
end)
PresentesTela.montar(corpoPresentes, botaoPresentes, aviso)
-- tutorial guiado (src/client/TutorialTela.luau): o cartão fica no topo, e os avisos descem para não cobrir
require(script.Parent:WaitForChild("TutorialTela")).montar(raiz, botaoPresentes, function(): boolean
	for _, j in janelas do
		if j.aberta then
			return true
		end
	end
	return false
end)
local function arrumarAvisos()
	avisos.Position = UDim2.new(0.5, 0, 0, if player:GetAttribute("Tutorial") then 214 else 110)
end
player:GetAttributeChangedSignal("Tutorial"):Connect(arrumarAvisos)
arrumarAvisos()
itemMenu(2, IMG.Atributos, "Atributos", COR.laranja, function()
	atualizarEstatisticas()
	abrir("Estatisticas")
end)
itemMenu(3, IMG.Missoes, "Missões", COR.roxo, function()
	alternarMissoes()
end)

-- ------------------------------------------------------------------ evento "Espada na Areia" (src/shared/Evento.luau)
-- O botão do menu mostra o tempo até o próximo evento e uma barra enchendo; no horário pisca "AO VIVO".
-- A janela explica o evento e tem o Iniciar (o servidor confere o horário de novo: src/server/Evento.luau).
local corpoEvento = janela("Evento", "EVENTOS DO COLISEU", IMG.Evento, COR.vinho, Vector2.new(580, 520))
titulo({ Text = Evento.NOME:upper(), Size = UDim2.new(1, 0, 0, 40), TextSize = 34, Parent = corpoEvento })
rotulo({ Text = `Vá para o Coliseu e tire a espada da areia o máximo de vezes que conseguir em {Evento.DURACAO} segundos! `
	.. "Cada clique (ou toque, ou E) puxa um pouco: quanto mais forte você for, mais rápido ela sai. Quem tirar mais vezes vence.",
	Size = UDim2.new(1, -10, 0, 96), Position = UDim2.fromOffset(5, 46), TextWrapped = true, TextSize = 21, Parent = corpoEvento })
local caixaPremios = Estilo.painel({ Position = UDim2.fromOffset(0, 150), Size = UDim2.new(1, 0, 0, 92), Parent = corpoEvento }, 10)
icone(IMG.Trofeu, { Size = UDim2.fromOffset(26, 26), Position = UDim2.new(0.5, -70, 0, 6), Parent = caixaPremios })
titulo({ Text = "PRÊMIOS", Size = UDim2.fromOffset(110, 26), Position = UDim2.new(0.5, -40, 0, 6), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 22, Parent = caixaPremios })
-- pódio: medalha desenhada e o prêmio de cada lugar
for lugar, medalha in { IMG.Ouro, IMG.Prata, IMG.Bronze } do
	local x = (lugar - 1) / 3
	icone(medalha, { Size = UDim2.fromOffset(28, 28), Position = UDim2.new(x, 12, 0, 34), Parent = caixaPremios })
	rotulo({ Text = "$ " .. Loja.formatar(Evento.PREMIOS[lugar]), Size = UDim2.new(1 / 3, -48, 0, 28), Position = UDim2.new(x, 44, 0, 34), TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COR.dinheiro, TextSize = 24, Parent = caixaPremios })
end
rotulo({ Text = `quem tirar a espada pelo menos 1 vez: $ {Loja.formatar(Evento.PARTICIPACAO)}`, Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(8, 64),
	TextColor3 = COR.apagado, TextSize = 18, Parent = caixaPremios })
local textoPuxao = rotulo({ Text = "", Position = UDim2.fromOffset(0, 254), Size = UDim2.new(1, 0, 0, 28), TextSize = 22, Parent = corpoEvento })
local textoHorario = rotulo({ Text = "", Position = UDim2.fromOffset(0, 290), Size = UDim2.new(1, 0, 0, 34), TextColor3 = COR.ouro, TextSize = 28, Parent = corpoEvento })
local botaoIniciar = botao({ Text = "INICIAR", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -4), Size = UDim2.fromOffset(300, 64), TextSize = 32,
	Parent = corpoEvento }, COR.verde, function()
	if Workspace:GetAttribute("EventoFase") == "inscricao" and not player:GetAttribute("NoEvento") then
		acaoEvento:FireServer("entrar")
		fecharTodas()
	end
end)
local textoIniciar = botaoIniciar:FindFirstChildOfClass("TextLabel") :: TextLabel
-- só no Studio: começa um evento agora para testar (o servidor também só aceita no Studio)
if game:GetService("RunService"):IsStudio() then
	botao({ Text = "TESTE: começar já", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -4), Size = UDim2.fromOffset(116, 56), TextSize = 16,
		Parent = corpoEvento }, COR.roxo, function()
		acaoEvento:FireServer("testar")
		fecharTodas()
	end)
end

local botaoEvento, textoBotaoEvento = itemMenu(4, IMG.Evento, "Evento", COR.vinho, function()
	abrir("Evento")
end)

-- ------------------------------------------------------------------ Olimpo: provas individuais e competições oficiais
local corpoOlimpo = janela("Olimpo", "PROVAS DO OLIMPO", IMG.Trofeu, COR.ouro, Vector2.new(1020, 640))
local escolherOlimpo = require(script.Parent:WaitForChild("OlimpoTela")).montar(corpoOlimpo, function()
	return janelas.Olimpo.aberta
end, fecharTodas, aviso)
itemMenu(4, IMG.Trofeu, "Olimpo", COR.ouro, function()
	escolherOlimpo("Powerlifting", "individual")
	abrir("Olimpo")
end)
;(ReplicatedStorage:WaitForChild("OlimpoSinal") :: RemoteEvent).OnClientEvent:Connect(function(nome: string, d: any)
	if nome == "Painel" then -- (o Portal do Olimpo, na praça)
		escolherOlimpo(d.id, "individual")
		if not janelas.Olimpo.aberta then
			abrir("Olimpo")
		end
	elseif nome == "Anuncio" and not player:GetAttribute("Competindo") then
		aviso(d.texto, COR.ouro)
	end
end)

-- ------------------------------------------------------------------ Complexo dos Heróis e minimapa
local corpoEstagio = janela("Estagio", "ESTAÇÃO", IMG.Forca, COR.vinho, Vector2.new(980, 500))
task.spawn(function() -- (espera o servidor criar o evento)
	require(script.Parent:WaitForChild("EstagiosTela")).montar(corpoEstagio, (corpoEstagio.Parent :: Instance):FindFirstChild("Titulo", true) :: TextLabel, function()
		abrir("Estagio")
	end, function()
		return janelas.Estagio.aberta
	end, fecharTodas)
end)
local Minimapa = require(script.Parent:WaitForChild("Minimapa"))
local corpoMapa = janela("Mapa", "MAPA DO OLIMPO", IMG.Livro, COR.bronze, Minimapa.JANELA)
Minimapa.montar(raiz, corpoMapa, function()
	abrir("Mapa")
end, function()
	return janelas.Mapa.aberta
end)

-- numa prova a tela é da prova: o menu e as missões saem da frente
player:GetAttributeChangedSignal("Competindo"):Connect(function()
	local livre = player:GetAttribute("Competindo") == nil
	menu.Visible, painelMissoes.Visible = livre, livre
	if not livre then
		fecharTodas()
	end
end)

-- ------------------------------------------------------------------ classes (src/client/ClassesTela.luau)
local corpoClasse = janela("Classe", "CLASSES DO OLIMPO", IMG.Classe, Color3.fromRGB(110, 74, 40), Vector2.new(960, 620))
local botaoClasse, textoBotaoClasse = itemMenu(5, IMG.Classe, "Classe", COR.azul, function()
	abrir("Classe")
end)
itemMenu(6, IMG.Inventario, "Inventário", Color3.fromRGB(150, 100, 60), function()
	abrir("Inventario")
end)
require(script.Parent:WaitForChild("ClassesTela")).montar(corpoClasse, botaoClasse, textoBotaoClasse, fecharTodas)
local trilhoEvento = novo("Frame", { Name = "Barra", Position = UDim2.new(0, 74, 1, -12), Size = UDim2.new(1, -86, 0, 6), BackgroundColor3 = Color3.fromRGB(40, 16, 14), Parent = botaoEvento }, { canto(3) })
local barraEvento = novo("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COR.ouro, Parent = trilhoEvento }, { canto(3) })
textoBotaoEvento.Size = UDim2.new(1, -84, 0, 30)
textoBotaoEvento.Position = UDim2.fromOffset(74, 8)

local function tempo(s: number): string
	s = math.max(0, math.ceil(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function atualizarEvento()
	local agora = Workspace:GetServerTimeNow()
	local fase = Workspace:GetAttribute("EventoFase")
	local ate = Workspace:GetAttribute("EventoAte")
	local aberto = fase == "inscricao" and typeof(ate) == "number"
	local dentro = player:GetAttribute("NoEvento") == true
	-- botão do menu: contagem e barra até o próximo; no horário, "AO VIVO" piscando
	local proximo = Evento.inicio(agora) + Evento.CICLO
	if aberto then
		textoBotaoEvento.Text = if math.floor(agora * 2) % 2 == 0 then "AO VIVO!" else "Evento"
		barraEvento.Size = UDim2.fromScale(1, 1)
	elseif fase == "preparar" or fase == "jogo" or fase == "resultado" then
		textoBotaoEvento.Text = "Em jogo"
		barraEvento.Size = UDim2.fromScale(1, 1)
	else
		textoBotaoEvento.Text = "Evento " .. tempo(proximo - agora)
		barraEvento.Size = UDim2.fromScale(1 - (proximo - agora) / Evento.CICLO, 1)
	end
	if not janelas.Evento.aberta then
		return
	end
	-- janela: o puxão (pela força total), o horário e o Iniciar
	local total = 0
	for _, musculo in Musculos.LISTA do
		local xp = player:GetAttribute(Musculos.atributo(musculo))
		total += Musculos.forca(if typeof(xp) == "number" then xp else 0)
	end
	textoPuxao.Text = `Sua força: {Loja.formatar(math.floor(total))} · puxa {math.floor(Evento.puxao(total))}% da espada por clique`
	if dentro then
		textoHorario.Text = "Você já está no Coliseu!"
	elseif aberto then
		textoHorario.Text = "AO VIVO! Entradas fecham em " .. tempo((ate :: number) - agora)
	elseif fase == "preparar" or fase == "jogo" or fase == "resultado" then
		textoHorario.Text = "Partida em andamento. Próximo em " .. tempo(proximo - agora)
	else
		textoHorario.Text = "Próximo evento em " .. tempo(proximo - agora)
	end
	local pode = aberto and not dentro
	botaoIniciar.BackgroundColor3 = if pode then COR.verde else Color3.fromRGB(90, 84, 78)
	textoIniciar.Text = if pode then "INICIAR" else "AGUARDE O HORÁRIO"
end
task.spawn(function()
	while true do
		atualizarEvento()
		task.wait(0.25)
	end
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
-- O tocador e as faixas: src/client/Musica.luau e src/shared/Musicas.luau.
local caixaMusica = Estilo.painel({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 12), Size = UDim2.fromOffset(380, 64), Parent = raiz }, 12)
local disco = novo("Frame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = COR.bronzeEscuro, Parent = caixaMusica },
	{ canto(22), borda(COR.ouro, 1) })
local lira = icone(IMG.Lira, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.86), Parent = disco })
local nomeFaixa = rotulo({ Text = "", Size = UDim2.fromOffset(170, 24), Position = UDim2.fromOffset(64, 8), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 20, Parent = caixaMusica })
local trilhoMusica = novo("Frame", { Position = UDim2.fromOffset(64, 40), Size = UDim2.fromOffset(170, 6), BackgroundColor3 = Color3.fromRGB(24, 18, 14), Parent = caixaMusica }, { canto(3) })
local barraMusica = novo("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COR.ouro, Parent = trilhoMusica }, { canto(3) })
local botaoPlay: TextButton

botao({ Icone = IMG.Proxima, Rotacao = 180, Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -140, 0, 12), Parent = caixaMusica }, COR.fundoClaro, function()
	Musica.trocar(-1)
end)
botaoPlay = botao({ Icone = IMG.Pausa, Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -96, 0, 10), Parent = caixaMusica }, COR.bronze, Musica.alternar)
botao({ Icone = IMG.Proxima, Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -48, 0, 12), TextSize = 20, Parent = caixaMusica }, COR.fundoClaro, function()
	Musica.trocar(1)
end)
local function pintarMusica()
	nomeFaixa.Text = (Musica.previa or Musica.atual).nome;
	(botaoPlay:FindFirstChildOfClass("ImageLabel") :: ImageLabel).Image = if Musica.tocando or Musica.previa then IMG.Pausa else IMG.Seta
end
Musica.aoMudar(pintarMusica)
pintarMusica()
task.spawn(function()
	while true do
		barraMusica.Size = UDim2.fromScale(Musica.andamento(), 1)
		-- a lira balança no ritmo (a lira de cabeça para baixo girando ficava estranha)
		lira.Rotation = if Musica.tocando then math.sin(os.clock() * 4) * 8 else 0
		task.wait(0.1)
	end
end)

-- ------------------------------------------------------------------ ajustes (configurações)
-- Só desta tela: a música, a vida no ambiente (borboletas, pássaros, pólen, plantas balançando:
-- src/client/vida.client.luau lê o atributo local "AmbienteVivo") e as auras (src/client/auras.client.luau lê
-- "AurasDesligadas"). Atributo posto pelo cliente no próprio jogador não vai para o servidor: nada aqui muda o jogo.
local corpoConfig = janela("Config", "AJUSTES", IMG.Config, COR.azul, Vector2.new(560, 380))
type Ajuste = { imagem: string, nome: string, descricao: string, ligado: () -> boolean, alternar: () -> () }
local AJUSTES: { Ajuste } = {
	{
		imagem = IMG.Lira,
		nome = "Música",
		descricao = "As faixas do topo da tela.",
		ligado = function()
			return Musica.tocando
		end,
		alternar = Musica.alternar,
	},
	{
		imagem = IMG.Regen,
		nome = "Vida no ambiente",
		descricao = "Borboletas, pássaros, pólen, folhas caindo e plantas ao vento. Desligue em PC fraco.",
		ligado = function()
			return player:GetAttribute("AmbienteVivo") ~= false
		end,
		alternar = function()
			player:SetAttribute("AmbienteVivo", if player:GetAttribute("AmbienteVivo") == false then nil else false)
		end,
	},
	{
		imagem = IMG.Raio,
		nome = "Auras das classes",
		descricao = "Os efeitos em volta dos personagens (o seu e o dos outros).",
		ligado = function()
			return player:GetAttribute("AurasDesligadas") ~= true
		end,
		alternar = function()
			player:SetAttribute("AurasDesligadas", if player:GetAttribute("AurasDesligadas") == true then nil else true)
		end,
	},
}
for i, a in AJUSTES do
	local linha = Estilo.painel({ Position = UDim2.fromOffset(0, (i - 1) * 92), Size = UDim2.new(1, 0, 0, 82), Parent = corpoConfig }, 10)
	icone(a.imagem, { Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(12, 15), Parent = linha })
	titulo({ Text = a.nome, Size = UDim2.new(1, -230, 0, 28), Position = UDim2.fromOffset(76, 10), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 22, Parent = linha })
	local d = rotulo({ Text = a.descricao, Size = UDim2.new(1, -230, 0, 34), Position = UDim2.fromOffset(76, 38), TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = COR.apagado, Font = Estilo.FONTE_LEVE, TextSize = 15, Parent = linha })
	d.TextWrapped = true
	local chave: TextButton
	local function pintar()
		local on = a.ligado()
		chave.BackgroundColor3 = if on then COR.verde else COR.vinho;
		(chave:FindFirstChild("Texto") :: TextLabel).Text = if on then "LIGADO" else "DESLIGADO"
	end
	chave = botao({ Text = "LIGADO", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(130, 46), TextSize = 18, Parent = linha },
		COR.verde, function()
			a.alternar()
			pintar()
		end)
	pintar()
	-- a música também muda pelo botão do topo, e as auras pelo painel dev: a chave acompanha
	if i == 1 then
		Musica.aoMudar(pintar)
	elseif i == 2 then
		player:GetAttributeChangedSignal("AmbienteVivo"):Connect(pintar)
	else
		player:GetAttributeChangedSignal("AurasDesligadas"):Connect(pintar)
	end
end
rotulo({ Text = "Os ajustes valem até você sair do jogo.", Position = UDim2.new(0, 0, 1, -22), Size = UDim2.new(1, 0, 0, 20), TextColor3 = COR.apagado,
	Font = Estilo.FONTE_LEVE, TextSize = 14, Parent = corpoConfig })
itemMenu(7, IMG.Config, "Ajustes", COR.azul, function()
	abrir("Config")
end)

-- tela baixa (celular deitado): a coluna de nomes não cabe e taparia o analógico; vira duas colunas só de ícones
local function arrumarMenu()
	local camera = Workspace.CurrentCamera
	local baixo = camera ~= nil and camera.ViewportSize.Y < 500
	menu.AnchorPoint = Vector2.new(0, if baixo then 0 else 0.5)
	menu.Position = if baixo then UDim2.fromOffset(16, 100) else UDim2.new(0, 16, 0.5, 0)
	menu.Size = UDim2.fromOffset(if baixo then 156 else 230, 690);
	(menu:FindFirstChild("Lista") :: UIListLayout).VerticalAlignment = if baixo then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Center
	for _, b in menu:GetChildren() do
		if b:IsA("TextButton") then
			b.Size = UDim2.fromOffset(if baixo then 72 else 220, 60);
			(b:FindFirstChild("Nome") :: TextLabel).Visible = not baixo;
			(b:FindFirstChild("Divisa") :: Frame).Visible = not baixo
			local barra = b:FindFirstChild("Barra")
			if barra and barra:IsA("Frame") then
				barra.Position = UDim2.new(0, if baixo then 14 else 74, 1, -12)
				barra.Size = UDim2.new(1, if baixo then -24 else -86, 0, 6)
			end
		end
	end
	caixaDinheiro.Size = UDim2.fromOffset(if baixo then 154 else 220, 56)
end
arrumarMenu()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(arrumarMenu)
end

tela.Parent = player:WaitForChild("PlayerGui")
