--!strict
-- PAINEL DE DESENVOLVEDOR (tecla F7). Só monta para quem o servidor marcou com o atributo "Dev" (src/server/Dev.luau,
-- por UserId); mesmo assim, quem decide e valida tudo é o servidor: esta tela só pede.
-- Massa, força e dinheiro vão para os dados de verdade; a classe é aplicada de verdade. "Ver aura"
-- mostra a aura de uma classe só nesta tela (atributo local AuraPrevia, src/client/auras.client.luau) e "Ver
-- invocação" toca a animação do reroll (src/client/Invocacao.luau); nenhum dos dois troca a classe nem gasta reroll.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Classes = require(Shared:WaitForChild("Classes"))
local MusculosConfig = require(Shared:WaitForChild("MusculosConfig"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local Invocacao = require(script.Parent:WaitForChild("Invocacao"))
local COR = Estilo.COR
local novo, canto, borda, rotulo, botao = Estilo.novo, Estilo.canto, Estilo.borda, Estilo.rotulo, Estilo.botao

local player = Players.LocalPlayer
local TECLA = Enum.KeyCode.F7

while player:GetAttribute("Dev") ~= true do
	player:GetAttributeChangedSignal("Dev"):Wait()
end
local acao = ReplicatedStorage:WaitForChild("DevAcao") :: RemoteFunction

local tela = novo("ScreenGui", { Name = "PainelDev", ResetOnSpawn = false, DisplayOrder = 950, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui") })
local quadro = novo("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(460, 640), BackgroundColor3 = COR.fundo,
	BackgroundTransparency = 0.05, Parent = tela }, { canto(12), borda(COR.ouro, 2) })
novo("UIScale", { Scale = 1, Parent = quadro })
rotulo({ Text = "PAINEL DEV  (F7)", Size = UDim2.new(1, -24, 0, 30), Position = UDim2.fromOffset(12, 8), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 24,
	TextColor3 = COR.ouro, Parent = quadro })
local status = rotulo({ Text = "", Size = UDim2.new(1, -24, 0, 20), Position = UDim2.new(0, 12, 1, -28), TextSize = 16, TextColor3 = COR.apagado,
	TextXAlignment = Enum.TextXAlignment.Left, Parent = quadro })

local corpo = novo("ScrollingFrame", { Position = UDim2.fromOffset(10, 44), Size = UDim2.new(1, -20, 1, -78), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 6, ScrollBarImageColor3 = COR.ouro, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = quadro }, {
	novo("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	novo("UIPadding", { PaddingRight = UDim.new(0, 8) }),
})

local ordem = 0
local function secao(titulo: string, altura: number): Frame
	ordem += 1
	local f = novo("Frame", { Size = UDim2.new(1, 0, 0, altura), BackgroundColor3 = COR.fundoClaro, LayoutOrder = ordem, Parent = corpo }, { canto(8) })
	rotulo({ Text = titulo, Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(8, 4), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 17, TextColor3 = COR.ouro, Parent = f })
	return f
end

local function pedir(...: any)
	local ok, certo, texto = pcall(acao.InvokeServer, acao, ...)
	status.Text = if not ok then "Erro ao falar com o servidor" elseif typeof(texto) == "string" then texto elseif certo then "Feito" else "Recusado"
	status.TextColor3 = if ok and certo then COR.verde else COR.vermelho
end

-- ------------------------------------------------------------------ valor e testes rápidos
local sValor = secao("VALOR", 112)
local caixa = novo("TextBox", { Text = "1000", PlaceholderText = "valor (pode ser negativo)", Size = UDim2.new(1, -16, 0, 34), Position = UDim2.fromOffset(8, 28),
	BackgroundColor3 = COR.fundo, TextColor3 = COR.texto, Font = Estilo.FONTE, TextSize = 22, ClearTextOnFocus = false, Parent = sValor }, { canto(6), borda(COR.ouro, 1) })
local function valor(): number?
	local n = tonumber((caixa.Text:gsub("[%.%s]", ""):gsub(",", ".")))
	if not n then
		status.Text = "Valor inválido"
		status.TextColor3 = COR.vermelho
	end
	return n
end
for k, v in { 100, 1000, 10000 } do
	botao({ Text = `+{if v >= 1000 then (v // 1000) .. ".000" else tostring(v)} massa`, Size = UDim2.new(1 / 3, -8, 0, 36), Position = UDim2.new((k - 1) / 3, 6, 0, 68), TextSize = 17,
		Parent = sValor }, COR.verde, function()
		pedir("massa", "todos", v)
	end)
end

-- ------------------------------------------------------------------ atributos
local GRUPOS = { { id = "todos", nome = "Todos" } }
for _, g in MusculosConfig.GRUPOS do
	table.insert(GRUPOS, { id = g.id, nome = g.nome })
end
local linhasGrupo = math.ceil(#GRUPOS / 4)
local sAtributos = secao("ATRIBUTOS (usa o VALOR)", 30 + linhasGrupo * 32 + 6 + 2 * 42)
local grupo = "todos"
local botoesGrupo: { [string]: TextButton } = {}
local function marcarGrupo()
	for id, b in botoesGrupo do
		b.BackgroundColor3 = if id == grupo then COR.ouro else COR.fundo
	end
end
for k, g in GRUPOS do
	local col, lin = (k - 1) % 4, (k - 1) // 4
	botoesGrupo[g.id] = botao({ Text = g.nome, Size = UDim2.new(0.25, -6, 0, 28), Position = UDim2.new(col * 0.25, 3, 0, 28 + lin * 32), TextSize = 14, Parent = sAtributos },
		COR.fundo, function()
		grupo = g.id
		marcarGrupo()
	end)
end
marcarGrupo()
local yAcoes = 28 + linhasGrupo * 32 + 6
botao({ Text = "+ Massa no grupo", Size = UDim2.new(0.5, -6, 0, 36), Position = UDim2.new(0, 3, 0, yAcoes), TextSize = 17, Parent = sAtributos }, COR.verde, function()
	local v = valor()
	if v then
		pedir("massa", grupo, v)
	end
end)
botao({ Text = "+ Força total", Size = UDim2.new(0.5, -6, 0, 36), Position = UDim2.new(0.5, 3, 0, yAcoes), TextSize = 17, Parent = sAtributos }, COR.laranja, function()
	local v = valor()
	if v then
		pedir("forca", v)
	end
end)
botao({ Text = "+ Dinheiro", Size = UDim2.new(0.5, -6, 0, 36), Position = UDim2.new(0, 3, 0, yAcoes + 42), TextSize = 17, Parent = sAtributos }, COR.verde, function()
	local v = valor()
	if v then
		pedir("dinheiro", v)
	end
end)
-- resetar apaga força e dinheiro de verdade: pede um segundo clique
local confirmando = false
local textoResetar: TextLabel? = nil
local bResetar = botao({ Text = "Resetar atributos", Size = UDim2.new(0.5, -6, 0, 36), Position = UDim2.new(0.5, 3, 0, yAcoes + 42), TextSize = 17, Parent = sAtributos },
	COR.vermelho, function()
	if not confirmando then
		confirmando = true
		if textoResetar then
			textoResetar.Text = "Clique de novo!"
		end
		task.delay(3, function()
			confirmando = false
			if textoResetar then
				textoResetar.Text = "Resetar atributos"
			end
		end)
		return
	end
	confirmando = false
	if textoResetar then
		textoResetar.Text = "Resetar atributos"
	end
	pedir("resetar")
end)
textoResetar = bResetar:FindFirstChildWhichIsA("TextLabel")

-- ------------------------------------------------------------------ classes e auras
local porLinha = 3
local linhasClasse = math.ceil(#Classes.LISTA / porLinha)
local sClasses = secao("CLASSES", 30 + 80 + linhasClasse * 34 + 4)
local function textoDe(b: TextButton): TextLabel
	return b:FindFirstChildWhichIsA("TextLabel") :: TextLabel
end
-- o que o clique numa classe faz
local MODOS = { { id = "aplicar", nome = "Aplicar" }, { id = "aura", nome = "Ver aura" }, { id = "invocacao", nome = "Ver invocação" } }
local modo = "aplicar"
local botoesModo: { [string]: TextButton } = {}
local bAuras: TextButton
local function atualizarBotoes()
	for id, b in botoesModo do
		b.BackgroundColor3 = if id == modo then COR.roxo else COR.fundo
	end
	local desligadas = player:GetAttribute("AurasDesligadas") == true
	textoDe(bAuras).Text = if desligadas then "Auras: DESLIGADAS" else "Auras: LIGADAS"
	bAuras.BackgroundColor3 = if desligadas then COR.vermelho else COR.verde
end
for k, m in MODOS do
	botoesModo[m.id] = botao({ Text = m.nome, Size = UDim2.new(1 / 3, -6, 0, 34), Position = UDim2.new((k - 1) / 3, 3, 0, 28), TextSize = 16, Parent = sClasses }, COR.fundo, function()
		modo = m.id
		if modo ~= "aura" then
			player:SetAttribute("AuraPrevia", nil)
		end
		atualizarBotoes()
	end)
end
bAuras = botao({ Text = "", Size = UDim2.new(1, -6, 0, 34), Position = UDim2.new(0, 3, 0, 68), TextSize = 16, Parent = sClasses }, COR.verde, function()
	player:SetAttribute("AurasDesligadas", if player:GetAttribute("AurasDesligadas") == true then nil else true)
	atualizarBotoes()
end)
atualizarBotoes()
for k, c in Classes.LISTA do
	local col, lin = (k - 1) % porLinha, (k - 1) // porLinha
	local r = Classes.raridade(c.raridade)
	local b = botao({ Text = c.nome, Size = UDim2.new(1 / porLinha, -6, 0, 30), Position = UDim2.new(col / porLinha, 3, 0, 110 + lin * 34), TextSize = 13, Parent = sClasses },
		r.cor:Lerp(COR.fundo, 0.45), function()
		if modo == "invocacao" then
			tela.Enabled = false -- o painel sai da frente e volta no CONTINUAR
			Invocacao.animar(c.id, function()
				tela.Enabled = true
			end, player.PlayerGui:FindFirstChild("Interface") :: ScreenGui?)
		elseif modo == "aura" then
			player:SetAttribute("AuraPrevia", c.id)
			status.Text = `Prévia local da aura: {c.nome}`
			status.TextColor3 = COR.roxo
		else
			pedir("classe", c.id)
		end
	end)
	novo("UIPadding", { PaddingLeft = UDim.new(0, 26), Parent = b })
	novo("ImageLabel", { Image = c.icone, BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -22, 0.5, 0), Size = UDim2.fromOffset(24, 24), Parent = b })
end

-- ------------------------------------------------------------------ personagem
local sPersonagem = secao("PERSONAGEM", 72)
botao({ Text = "Resetar personagem", Size = UDim2.new(1, -6, 0, 36), Position = UDim2.new(0, 3, 0, 28), TextSize = 17, Parent = sPersonagem }, COR.azul, function()
	pedir("personagem")
end)

UserInputService.InputBegan:Connect(function(entrada: InputObject, processado: boolean)
	if entrada.KeyCode == TECLA and not (processado and UserInputService:GetFocusedTextBox()) then
		tela.Enabled = not tela.Enabled
	end
end)
