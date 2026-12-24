--!strict
-- TELA DOS ACESSÓRIOS (janela "Marquinho" de interface.client): à esquerda, todos os itens; à direita, o escolhido: como
-- está agora, como fica no próximo nível, os cinco níveis em fila (clicar mostra cada um), o que muda e o preço.
-- As prévias são as mesmas malhas do corpo, montadas pelo servidor num manequim (ReplicatedStorage.VitrineAcessorios,
-- src/server/Acessorios.luau). Comprar e evoluir só no balcão do Marquinho: aqui só se pede, o servidor confere tudo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Loja = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loja"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local COR, IMG, novo, rotulo, titulo, botao = Estilo.COR, Estilo.IMG, Estilo.novo, Estilo.rotulo, Estilo.titulo, Estilo.botao

local Evolucao = {}
Evolucao.JANELA = Vector2.new(1080, 690)

type Estado = { itens: { [string]: boolean }, niveis: { [string]: number }, equipados: { [string]: boolean }, dinheiro: number }

-- cor de cada nível: pedra, bronze, prata, ouro, luz
local COR_NIVEL = { Color3.fromRGB(150, 140, 128), Color3.fromRGB(196, 128, 74), Color3.fromRGB(176, 190, 212), Color3.fromRGB(240, 196, 84), Color3.fromRGB(255, 236, 176) }
-- de que lado olhar (graus em volta do item; 0 = de frente) e quanto de cima
local VISTA: { [string]: Vector2 } = { MantoZeus = Vector2.new(205, 6), MantoLeao = Vector2.new(28, 6), OmbreirasAtlas = Vector2.new(24, 14), BraceletesHefesto = Vector2.new(30, 14), SandaliasHermes = Vector2.new(40, 12), CinturaoHipolita = Vector2.new(20, 16), CoroaApolo = Vector2.new(20, 20) }

local vitrine: Instance? = nil

type Previa = { quadro: ViewportFrame, mostrar: (string, number) -> (), girar: (number) -> () }

-- um item num nível, dentro da interface
local function previa(props: { [string]: any }): Previa
	local base: { [string]: any } = { BackgroundTransparency = 1, Ambient = Color3.fromRGB(150, 146, 152), LightColor = Color3.fromRGB(255, 240, 214), LightDirection = Vector3.new(0.5, -0.8, 1) }
	for k, v in props do
		base[k] = v
	end
	local quadro = novo("ViewportFrame", base)
	local camera = novo("Camera", { FieldOfView = 28, Parent = quadro })
	quadro.CurrentCamera = camera
	local mundo = novo("WorldModel", { Parent = quadro })
	local meio, raio, vista = Vector3.zero, 1, Vector2.zero
	local ultimo = ""
	local eu = { quadro = quadro } :: any
	function eu.girar(graus: number)
		local r = CFrame.Angles(0, math.rad(180 + vista.X + graus), 0) * CFrame.Angles(math.rad(-vista.Y), 0, 0)
		camera.CFrame = CFrame.new(meio) * r * CFrame.new(0, 0, raio / math.sin(math.rad(14)) * 0.86)
	end
	function eu.mostrar(id: string, nivel: number)
		local nome = `{id}_{nivel}`
		if nome == ultimo then
			return
		end
		vitrine = vitrine or ReplicatedStorage:FindFirstChild("VitrineAcessorios")
		local modelo = vitrine and vitrine:FindFirstChild(nome)
		if not modelo then
			return
		end
		ultimo = nome
		mundo:ClearAllChildren()
		local c = modelo:Clone() :: Model
		-- (o par de braços e pernas: um lado só, maior na tela)
		if id == "OmbreirasAtlas" or id == "BraceletesHefesto" then
			for _, p in c:GetChildren() do
				if p.Name:sub(-2) == "_E" then
					p:Destroy()
				end
			end
		end
		c.Parent = mundo
		local cf, tamanho = c:GetBoundingBox()
		meio, raio = cf.Position, tamanho.Magnitude / 2
		vista = VISTA[id] or Vector2.new(25, 10)
		if id == "OmbreirasAtlas" or id == "BraceletesHefesto" then
			vista += Vector2.new(-100, 0)
		end
		eu.girar(0)
	end
	return eu
end

-- "corpo": a janela; "estado()": o que o jogador tem; "pedir(ação, id)": manda ao servidor; "aberta()": a janela está à vista
function Evolucao.montar(corpo: Frame, estado: () -> Estado, pedir: (string, string) -> (), aberta: () -> boolean)
	local escolhido = "SandaliasHermes"
	local olhando: number? = nil -- nível clicado na fila (nil = o próximo)

	-- ---------------------------------------------------------------- a lista
	local lista = novo("ScrollingFrame", { Size = UDim2.new(0, 286, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = COR.ouro,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = corpo }, { novo("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local linhas: { [string]: { b: TextButton, contorno: UIStroke, estrelas: Frame, situacao: TextLabel } } = {}
	local atualizar: () -> ()
	for ordem, item in Loja.ITENS do
		if item.categoria == "Acessórios" then
			local contorno = Estilo.borda(COR.bronzeEscuro, 2)
			local b = novo("TextButton", { Text = "", AutoButtonColor = true, LayoutOrder = ordem, Size = UDim2.new(1, -12, 0, 62), BackgroundColor3 = COR.fundoClaro, Parent = lista }, { Estilo.canto(8), contorno })
			local fundo = novo("Frame", { Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(50, 50), BackgroundColor3 = item.cor:Lerp(Color3.new(0, 0, 0), 0.6), Parent = b }, { Estilo.canto(8) })
			Estilo.icone(item.icone, { Position = UDim2.fromOffset(3, 3), Size = UDim2.new(1, -6, 1, -6), Parent = fundo })
			rotulo({ Text = item.nome, Position = UDim2.fromOffset(64, 6), Size = UDim2.new(1, -72, 0, 22), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, Parent = b })
			local situacao = rotulo({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 35), Size = UDim2.fromOffset(96, 17), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, Parent = b })
			linhas[item.id] = { b = b, contorno = contorno, estrelas = Estilo.estrelas(b, 0, Loja.NIVEL_MAXIMO, 16, { Position = UDim2.fromOffset(64, 35) }), situacao = situacao }
			b.Activated:Connect(function()
				escolhido, olhando = item.id, nil
				atualizar()
			end)
		end
	end

	-- ---------------------------------------------------------------- o escolhido
	local lado = novo("Frame", { Position = UDim2.fromOffset(298, 0), Size = UDim2.new(1, -298, 1, 0), BackgroundTransparency = 1, Parent = corpo })
	local nome = titulo({ Text = "", Size = UDim2.new(1, -190, 0, 32), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 27, Parent = lado })
	local onde = rotulo({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 6), Size = UDim2.fromOffset(180, 20), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COR.apagado, TextSize = 17, Parent = lado })
	local descricao = rotulo({ Text = "", Position = UDim2.fromOffset(0, 33), Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COR.apagado, Font = Estilo.FONTE_LEVE, TextSize = 17, Parent = lado })

	local function palco(x: number): (Frame, TextLabel, TextLabel, UIStroke, Previa)
		local f = novo("Frame", { Position = UDim2.new(x, if x > 0 then 24 else 0, 0, 60), Size = UDim2.new(0.5, -24, 0, 236), BackgroundColor3 = Color3.fromRGB(52, 47, 52), ClipsDescendants = true, Parent = lado }, { Estilo.canto(10),
			novo("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(92, 84, 88)), Rotation = 90 }) })
		local contorno = Estilo.borda(COR.bronze, 2)
		contorno.Parent = f
		local v = previa({ Position = UDim2.fromOffset(8, 28), Size = UDim2.new(1, -16, 1, -58), ZIndex = 2, Parent = f })
		local cima = rotulo({ Text = "", Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 20), TextSize = 17, TextColor3 = COR.apagado, ZIndex = 3, Parent = f })
		local baixo = rotulo({ Text = "", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -6), Size = UDim2.new(1, -20, 0, 22), TextSize = 19, ZIndex = 3, Parent = f })
		return f, cima, baixo, contorno, v
	end
	local _, cimaA, baixoA, contornoA, previaA = palco(0)
	local palcoB, cimaB, baixoB, contornoB, previaB = palco(0.5)
	local seta = Estilo.icone(IMG.Seta, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 178), Size = UDim2.fromOffset(38, 38), Parent = lado })

	-- a fila dos cinco níveis
	local fila: { { b: TextButton, contorno: UIStroke, nome: TextLabel, cadeado: Frame, v: Previa } } = {}
	for n = 1, Loja.NIVEL_MAXIMO do
		local contorno = Estilo.borda(COR.bronzeEscuro, 2)
		local b = novo("TextButton", { Text = "", AutoButtonColor = true, Position = UDim2.new((n - 1) / 5, if n > 1 then 4 else 0, 0, 306), Size = UDim2.new(0.2, -6, 0, 108), BackgroundColor3 = COR.fundoClaro, Parent = lado }, { Estilo.canto(8), contorno })
		local v = previa({ Position = UDim2.fromOffset(4, 3), Size = UDim2.new(1, -8, 1, -26), ZIndex = 2, Parent = b })
		local sombra = novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, ZIndex = 3, Parent = b }, { Estilo.canto(8) })
		local t = rotulo({ Text = `{n} · {Loja.NOMES_NIVEL[n]}`, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 4, 1, -3), Size = UDim2.new(1, -8, 0, 18), TextSize = 15, TextColor3 = COR_NIVEL[n], ZIndex = 4, Parent = b })
		fila[n] = { b = b, contorno = contorno, nome = t, cadeado = sombra, v = v }
		b.Activated:Connect(function()
			olhando = n
			atualizar()
		end)
	end

	-- o que muda, o bônus e o botão
	local texto = Estilo.painel({ Position = UDim2.fromOffset(0, 424), Size = UDim2.new(1, -250, 1, -424), Parent = lado }, 8)
	local tituloMuda = rotulo({ Text = "", Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 20), TextSize = 17, TextColor3 = COR.ouro, TextXAlignment = Enum.TextXAlignment.Left, Parent = texto })
	local muda = rotulo({ Text = "", Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -28, 0, 46), TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Font = Estilo.FONTE_LEVE, Parent = texto })
	muda.TextWrapped = true
	local bonusAgora = rotulo({ Text = "", Position = UDim2.fromOffset(14, 84), Size = UDim2.new(1, -28, 0, 20), TextSize = 17, TextColor3 = COR.apagado, TextXAlignment = Enum.TextXAlignment.Left, Parent = texto })
	local bonusDepois = rotulo({ Text = "", Position = UDim2.fromOffset(14, 106), Size = UDim2.new(1, -28, 0, 20), TextSize = 17, TextColor3 = Color3.fromRGB(150, 240, 140), TextXAlignment = Enum.TextXAlignment.Left, Parent = texto })
	local acoes = novo("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 424), Size = UDim2.new(0, 238, 1, -424), BackgroundTransparency = 1, Parent = lado })

	local pendente = false
	local function agir(acao: string)
		if pendente then -- (um clique por vez: o servidor responde antes do próximo)
			return
		end
		pendente = true
		olhando = nil
		pedir(acao, escolhido)
		pendente = false
	end

	local mostrado = ""
	atualizar = function()
		local e = estado()
		for id, l in linhas do
			local nivel = if e.itens[id] then e.niveis[id] or 1 else 0
			l.contorno.Color = if id == escolhido then COR.ouro else COR.bronzeEscuro
			l.contorno.Thickness = if id == escolhido then 3 else 2
			for i, estrela in l.estrelas:GetChildren() do
				if estrela:IsA("ImageLabel") then
					estrela.Image = if estrela.LayoutOrder <= nivel then IMG.EstrelaCheia else IMG.EstrelaVazia
				end
			end
			l.situacao.Text = if nivel == 0 then "$ " .. Loja.formatar(Loja.POR_ID[id].preco or 0) elseif e.equipados[id] then "Equipado" else "Guardado"
			l.situacao.TextColor3 = if nivel == 0 then COR.ouro elseif e.equipados[id] then COR.dinheiro else COR.apagado
		end
		local item = Loja.POR_ID[escolhido]
		local nivel = if e.itens[escolhido] then e.niveis[escolhido] or 1 else 0
		local maximo = nivel >= Loja.NIVEL_MAXIMO
		local alvo = olhando or math.min(nivel + 1, Loja.NIVEL_MAXIMO)
		nome.Text, descricao.Text = item.nome, item.descricao
		onde.Text = Loja.LUGARES[item.lugar or ""] or ""

		previaA.mostrar(escolhido, math.max(nivel, 1))
		previaA.quadro.ImageTransparency = if nivel == 0 then 0.6 else 0
		cimaA.Text = if nivel == 0 then "Você ainda não tem" else "Agora"
		baixoA.Text = if nivel == 0 then "Compre para começar" else `Nível {nivel} · {Loja.NOMES_NIVEL[nivel]}`
		baixoA.TextColor3 = if nivel == 0 then COR.apagado else COR_NIVEL[nivel]
		contornoA.Color = if nivel == 0 then COR.bronzeEscuro else COR_NIVEL[nivel]
		previaB.mostrar(escolhido, alvo)
		cimaB.Text = if maximo and not olhando then "Nível máximo" elseif alvo == nivel + 1 then "Próximo nível" elseif alvo <= nivel then "Já conquistado" else "Mais adiante"
		baixoB.Text = `Nível {alvo} · {Loja.NOMES_NIVEL[alvo]}`
		baixoB.TextColor3, contornoB.Color = COR_NIVEL[alvo], COR_NIVEL[alvo]
		seta.Visible = alvo > nivel
		for n, f in fila do
			f.v.mostrar(escolhido, n)
			f.cadeado.Visible = n > nivel
			f.contorno.Color = if n == alvo then COR.ouro elseif n == nivel then COR.bronze else COR.bronzeEscuro
			f.contorno.Thickness = if n == alvo then 3 else 2
		end
		if mostrado ~= escolhido .. alvo then -- trocou o que está no palco: um pulinho
			mostrado = escolhido .. alvo
			local s = palcoB:FindFirstChildOfClass("UIScale") or novo("UIScale", { Parent = palcoB })
			s.Scale = 0.95
			TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end

		tituloMuda.Text = if alvo > nivel then `O que muda no nível {alvo}` else `Nível {alvo}`
		muda.Text = (item.visuais :: { string })[alvo]
		bonusAgora.Text = if nivel == 0 then "Sem bônus ainda" elseif alvo == nivel then "" else `Agora: {Loja.textoBonus(item, nivel) or ""}`
		bonusDepois.Text = `Nível {alvo}: {Loja.textoBonus(item, alvo) or ""}`

		for _, f in acoes:GetChildren() do
			f:Destroy()
		end
		if maximo then
			local p = Estilo.painel({ Size = UDim2.new(1, 0, 0, 76), Parent = acoes }, 8)
			titulo({ Text = "Forma divina", Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 0, 30), TextSize = 23, Parent = p })
			rotulo({ Text = "Não há mais o que evoluir", Position = UDim2.fromOffset(10, 42), Size = UDim2.new(1, -20, 0, 20), TextSize = 16, TextColor3 = COR.apagado, Parent = p })
		else
			local preco = Loja.precoNivel(item, nivel + 1)
			local pode = e.dinheiro >= preco
			botao({ Text = (if nivel == 0 then "Comprar" else `Evoluir para o {nivel + 1}`) .. "\n$ " .. Loja.formatar(preco), Icone = if nivel == 0 then IMG.Dinheiro else IMG.Subir, TamanhoIcone = 36, Size = UDim2.new(1, 0, 0, 76),
				TextSize = 21, Parent = acoes }, if not pode then COR.fundoClaro elseif nivel == 0 then COR.verde else COR.laranja, function()
				agir(if nivel == 0 then "comprar" else "evoluir")
			end)
			if not pode then
				rotulo({ Text = `Faltam $ {Loja.formatar(preco - e.dinheiro)}`, Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 0, 18), TextSize = 15,
					TextColor3 = Color3.fromRGB(240, 130, 115), Parent = acoes })
			end
		end
		if nivel > 0 then
			local usando = e.equipados[escolhido] == true
			botao({ Text = if usando then "Tirar" else "Equipar", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 40), TextSize = 20, Parent = acoes }, if usando then COR.vinho else COR.azul, function()
				agir(if usando then "tirar" else "equipar")
			end)
		end
	end

	task.spawn(function() -- (as prévias chegam pela rede: monta de novo quando a vitrine aparece)
		vitrine = ReplicatedStorage:WaitForChild("VitrineAcessorios")
		task.wait(1)
		atualizar()
	end)
	atualizar()

	-- os dois palcos balançam devagar, só com a janela aberta
	RunService.PreRender:Connect(function()
		if aberta() then
			local g = math.sin(os.clock() * 0.7) * 32
			previaA.girar(g)
			previaB.girar(g)
		end
	end)

	return {
		atualizar = atualizar,
		abrir = function() -- no item de antes, mostrando o próximo nível
			olhando = nil
			atualizar()
		end,
	}
end

return Evolucao
