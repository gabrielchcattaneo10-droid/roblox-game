--!strict
-- LOJA DO OLIMPO (janela "Loja" da interface.client). Abas à esquerda; o que custa Robux leva a etiqueta "ROBUX" e o que
-- se conquista jogando, "JOGANDO". Catálogos: src/shared/Premium.luau (Robux), Loja.luau (dinheiro do jogo), Bencaos.luau
-- e Visuais.luau. A tela só lê atributos do jogador (src/server/Entrega.luau) e faz pedidos: quem decide é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bencaos = require(Shared:WaitForChild("Bencaos"))
local Classes = require(Shared:WaitForChild("Classes"))
local Loja = require(Shared:WaitForChild("Loja"))
local Premium = require(Shared:WaitForChild("Premium"))
local Visuais = require(Shared:WaitForChild("Visuais"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local Robux = require(script.Parent:WaitForChild("Robux"))
local Musica = require(script.Parent:WaitForChild("Musica"))
local Musicas = require(Shared:WaitForChild("Musicas"))

local COR, IMG = Estilo.COR, Estilo.IMG
local novo, canto, borda, rotulo, titulo, icone, botao = Estilo.novo, Estilo.canto, Estilo.borda, Estilo.rotulo, Estilo.titulo, Estilo.icone, Estilo.botao
local player = Players.LocalPlayer

local PremiumTela = {}
PremiumTela.JANELA = Vector2.new(1080, 650)

local COR_ROBUX = Color3.fromRGB(38, 134, 84)
local ESQUERDA, CIMA = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top

-- "a=2,b" -> { a = 2, b = 1 }
local function ler(atributo: string): { [string]: any }
	local t = {}
	local valor = player:GetAttribute(atributo)
	for _, parte in string.split(if typeof(valor) == "string" then valor else "", ",") do
		local k, v = string.match(parte, "^(.-)=(.+)$")
		if k then
			t[k] = tonumber(v) or v
		elseif parte ~= "" then
			t[parte] = 1
		end
	end
	return t
end
PremiumTela.ler = ler

local function numero(atributo: string): number
	local v = player:GetAttribute(atributo)
	return if typeof(v) == "number" then v else 0
end

local function texto(props: { [string]: any }): TextLabel
	local base: { [string]: any } = { Font = Estilo.FONTE_LEVE, TextXAlignment = ESQUERDA, TextYAlignment = CIMA, TextColor3 = COR.apagado, TextSize = 16, TextWrapped = true }
	for k, v in props do
		base[k] = v
	end
	return rotulo(base)
end

local function etiqueta(pai: Instance, posicao: UDim2, robux: boolean, ancora: Vector2?)
	rotulo({ Text = if robux then "ROBUX" else "JOGANDO", AnchorPoint = ancora or Vector2.new(1, 0), Position = posicao, Size = UDim2.fromOffset(if robux then 58 else 74, 18),
		BackgroundTransparency = 0, BackgroundColor3 = if robux then COR_ROBUX else COR.bronze, TextSize = 12, ZIndex = 3, Parent = pai })
end

local function medalhao(pai: Instance, imagem: string, cor: Color3, posicao: UDim2, lado: number)
	local f = novo("Frame", { Position = posicao, Size = UDim2.fromOffset(lado, lado), BackgroundColor3 = cor:Lerp(Color3.new(0, 0, 0), 0.6), Parent = pai }, { canto(10), borda(cor, 1) })
	icone(imagem, { Position = UDim2.fromScale(0.06, 0.06), Size = UDim2.fromScale(0.88, 0.88), Parent = f })
	return f
end

local function cartao(pai: Instance, tamanho: UDim2, cor: Color3, ordem: number): Frame
	local f = novo("Frame", { Size = tamanho, BackgroundColor3 = COR.fundoClaro, LayoutOrder = ordem, Parent = pai }, {
		canto(10), borda(cor:Lerp(COR.fundo, 0.25), 2),
		novo("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(176, 170, 166)), Rotation = 90 }),
	})
	Estilo.marmorizar(f, 10, 0.3)
	return f
end

function PremiumTela.montar(corpo: Frame, pedir: (string, string) -> (), aviso: (string, Color3?) -> (), abrirClasses: () -> ())
	local abaAtual = ""
	local botoes: { [string]: TextButton } = {}
	local trilho = novo("Frame", { Size = UDim2.new(0, 190, 1, -46), BackgroundTransparency = 1, Parent = corpo }, {
		novo("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	etiqueta(corpo, UDim2.new(0, 0, 1, -38), true, Vector2.zero)
	texto({ Text = "comprado com Robux", Position = UDim2.new(0, 82, 1, -38), Size = UDim2.fromOffset(110, 18), TextSize = 12, Parent = corpo })
	etiqueta(corpo, UDim2.new(0, 0, 1, -16), false, Vector2.zero)
	texto({ Text = "dinheiro do jogo", Position = UDim2.new(0, 82, 1, -16), Size = UDim2.fromOffset(110, 18), TextSize = 12, Parent = corpo })
	novo("Frame", { Position = UDim2.fromOffset(200, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = COR.ouro, BackgroundTransparency = 0.6, BorderSizePixel = 0, Parent = corpo })
	local area = novo("ScrollingFrame", { Position = UDim2.fromOffset(212, 0), Size = UDim2.new(1, -212, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6,
		ScrollBarImageColor3 = COR.ouro, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = corpo })

	local mostrar: (string) -> ()
	local function comprar(p: Premium.Produto)
		local ok, resposta = Robux.comprar(p)
		if resposta then
			aviso(resposta, if ok then COR.dinheiro else COR.vermelho)
		end
	end

	-- botão de preço em Robux; cinza e sem clique quando não dá para comprar
	local function botaoRobux(p: Premium.Produto, props: { [string]: any }, impedido: string?)
		props.Text = impedido or props.Prefixo and `{props.Prefixo}  {Robux.texto(p)}` or Robux.texto(p)
		botao(props, if impedido then Color3.fromRGB(84, 80, 78) else COR_ROBUX, function()
			if not impedido then
				comprar(p)
			end
		end)
		if p.roblox == 0 and not impedido then -- (só aparece no Studio)
			rotulo({ Text = "SEM ID", AnchorPoint = Vector2.new(0.5, 1), Position = props.Position + UDim2.new(props.Size.X.Scale / 2, props.Size.X.Offset / 2, 0, -1), Size = UDim2.fromOffset(60, 12),
				TextColor3 = COR.laranja, TextSize = 10, Parent = props.Parent })
		end
	end
	local function sorteioBloqueado(): boolean
		return player:GetAttribute("RerollsPagosBloqueados") ~= false
	end
	local function impedimento(p: Premium.Produto): string?
		if ler("Passes")[p.id] then
			return "Já é seu"
		elseif p.sorteio == "bencao" and #Bencaos.possiveis(ler("Bencaos")) == 0 then
			return "Coleção completa"
		elseif p.inclui and ler("Visuais")[(p.conteudo.visuais or {})[1]] then
			return "Já é seu"
		end
		return nil
	end
	local function daAba(aba: string): { Premium.Produto }
		local lista = {}
		for _, p in Premium.LISTA do
			if p.aba == aba and Robux.disponivel(p) and not (p.sorteio and sorteioBloqueado()) then
				table.insert(lista, p)
			end
		end
		return lista
	end
	local function vertical()
		novo("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = area })
		novo("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingTop = UDim.new(0, 3), PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 6), Parent = area })
	end
	local function grade(largura: number, altura: number, pai: Instance?): Instance
		local g = novo("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 50, Parent = pai or area }, {
			novo("UIGridLayout", { CellSize = UDim2.new(largura, -9, 0, altura), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		})
		return g
	end
	local function cabecalho(t: string, sub: string, ordem: number)
		local f = novo("Frame", { Size = UDim2.new(1, 0, 0, 50), BackgroundTransparency = 1, LayoutOrder = ordem, Parent = area })
		titulo({ Text = t, Size = UDim2.new(1, 0, 0, 26), TextXAlignment = ESQUERDA, TextSize = 23, Parent = f })
		texto({ Text = sub, Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 20), TextSize = 15, Parent = f })
	end

	local paginas: { [string]: () -> () } = {}

	-- ================================================================ ofertas
	function paginas.Ofertas()
		vertical()
		local pacotes = daAba("Ofertas")
		local g = grade(1 / math.max(#pacotes, 2), 534)
		for ordem, p in pacotes do
			local c = cartao(g, UDim2.new(), p.cor, ordem)
			local faixa = novo("Frame", { Size = UDim2.new(1, 0, 0, 128), BackgroundColor3 = p.cor:Lerp(COR.fundo, 0.45), Parent = c }, {
				canto(10), novo("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(90, 86, 84)), Rotation = 90 }),
			})
			local conteudo = Premium.conteudo(p)
			-- a vitrine do pacote: os visuais dele (ou a ânfora) lado a lado
			local vitrine = { p.icone }
			for _, id in conteudo.visuais or {} do
				table.insert(vitrine, Visuais.POR_ID[id].icone)
			end
			for k, img in vitrine do
				icone(img, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new((k - 0.5) / #vitrine, 0, 0.5, 6), Size = UDim2.fromOffset(if #vitrine > 2 then 58 else 84, 84), Parent = faixa })
			end
			if p.selo then
				rotulo({ Text = p.selo, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 0, BackgroundColor3 = COR.vinho, TextSize = 13, ZIndex = 3, Parent = c })
			end
			titulo({ Text = p.nome, Position = UDim2.fromOffset(10, 134), Size = UDim2.new(1, -20, 0, 30), TextSize = 23, Parent = c })
			texto({ Text = p.descricao, Position = UDim2.fromOffset(12, 166), Size = UDim2.new(1, -24, 0, 36), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Parent = c })
			Estilo.meandro(c, UDim2.fromOffset(12, 206), UDim.new(1, -24), 8, COR.bronze)
			local exclusivo = (p.conteudo.visuais or {})[1]
			for k, linha in Premium.linhas(conteudo) do
				local y = 220 + (k - 1) * 33
				icone(linha.icone, { Position = UDim2.fromOffset(12, y), Size = UDim2.fromOffset(28, 28), Parent = c })
				local so = exclusivo and linha.texto == Visuais.POR_ID[exclusivo].nome
				rotulo({ Text = linha.texto, Position = UDim2.fromOffset(46, y + 3), Size = UDim2.new(1, if so then -122 else -56, 0, 22), TextXAlignment = ESQUERDA, TextSize = 16, Parent = c })
				if so then
					rotulo({ Text = "EXCLUSIVO", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, y + 6), Size = UDim2.fromOffset(66, 16), BackgroundTransparency = 0, BackgroundColor3 = COR.vinho, TextSize = 11,
						Parent = c })
				end
			end
			-- economia de verdade: a soma dos preços avulsos de agora (a peça exclusiva não entra na conta)
			local separado, preco = Premium.separado(p, Robux.preco), Robux.preco(p)
			if separado > preco then
				rotulo({ Text = `Separado: {Robux.SIMBOLO} {separado}`, Position = UDim2.new(0, 10, 1, -96), Size = UDim2.new(1, -20, 0, 18), TextColor3 = COR.apagado, TextSize = 15, Parent = c })
				rotulo({ Text = `Economia de {math.floor((1 - preco / separado) * 100)}%`, Position = UDim2.new(0, 10, 1, -78), Size = UDim2.new(1, -20, 0, 18), TextColor3 = COR.dinheiro, TextSize = 16, Parent = c })
			end
			botaoRobux(p, { Position = UDim2.new(0, 10, 1, -54), Size = UDim2.new(1, -20, 0, 44), TextSize = 24, Parent = c }, impedimento(p))
		end
	end

	-- ================================================================ impulsos
	function paginas.Impulsos()
		vertical()
		cabecalho("IMPULSOS DE PROGRESSÃO", "O tempo só corre com você no jogo e fora das provas. Comprar de novo soma o tempo.", 1)
		local ativos = ler("Impulsos")
		for ordem, tipo in Premium.ORDEM_IMPULSOS do
			local def = Premium.IMPULSOS[tipo]
			local c = cartao(area, UDim2.new(1, 0, 0, 112), def.cor, 1 + ordem)
			medalhao(c, def.icone, def.cor, UDim2.fromOffset(12, 16), 80)
			titulo({ Text = def.nome, Position = UDim2.fromOffset(106, 14), Size = UDim2.fromOffset(270, 28), TextXAlignment = ESQUERDA, TextSize = 21, Parent = c })
			texto({ Text = def.texto, Position = UDim2.fromOffset(106, 44), Size = UDim2.fromOffset(270, 36), Parent = c })
			if ativos[tipo] then
				rotulo({ Text = `Ativo: {math.ceil(ativos[tipo] / 60)} min`, Position = UDim2.fromOffset(106, 82), Size = UDim2.fromOffset(200, 18), TextXAlignment = ESQUERDA, TextColor3 = COR.dinheiro, TextSize = 16, Parent = c })
			end
			local k = 0
			for _, p in daAba("Impulsos") do
				local s = (p.conteudo.impulsos or {})[tipo]
				if s and p.id ~= "Furia30" then
					rotulo({ Text = Premium.duracao(s), Position = UDim2.fromOffset(388 + k * 142, 16), Size = UDim2.fromOffset(132, 24), TextSize = 20, Parent = c })
					botaoRobux(p, { Position = UDim2.fromOffset(388 + k * 142, 54), Size = UDim2.fromOffset(132, 44), TextSize = 20, Parent = c })
					k += 1
				end
			end
		end
		local furia = Premium.POR_ID.Furia30
		if Robux.disponivel(furia) then
			local c = cartao(area, UDim2.new(1, 0, 0, 118), furia.cor, 10)
			medalhao(c, furia.icone, furia.cor, UDim2.fromOffset(12, 18), 80)
			titulo({ Text = furia.nome, Position = UDim2.fromOffset(106, 14), Size = UDim2.fromOffset(400, 28), TextXAlignment = ESQUERDA, TextSize = 21, Parent = c })
			texto({ Text = furia.descricao, Position = UDim2.fromOffset(106, 42), Size = UDim2.fromOffset(400, 20), Parent = c })
			for k, linha in Premium.linhas(furia.conteudo) do
				icone(linha.icone, { Position = UDim2.fromOffset(106 + (k - 1) * 204, 70), Size = UDim2.fromOffset(28, 28), Parent = c })
				rotulo({ Text = linha.texto, Position = UDim2.fromOffset(138 + (k - 1) * 204, 74), Size = UDim2.fromOffset(168, 20), TextXAlignment = ESQUERDA, TextSize = 14, Parent = c })
			end
			botaoRobux(furia, { Position = UDim2.new(1, -146, 0, 18), Size = UDim2.fromOffset(132, 44), TextSize = 20, Parent = c })
		end
		texto({ Text = "Impulsos não valem nas provas nem nas competições oficiais. Também vêm de graça nos presentes diários.", Size = UDim2.new(1, 0, 0, 20), TextSize = 14, LayoutOrder = 20, Parent = area })
	end

	-- ================================================================ bênçãos
	local resultado: string? = nil -- a bênção que acabou de sair
	local confirmando = false
	function paginas.Bencaos()
		vertical()
		local tem, emUso, invocacoes = ler("Bencaos"), player:GetAttribute("Bencao"), numero("Invocacoes")
		local completa = #Bencaos.possiveis(tem) == 0
		local altar = cartao(area, UDim2.new(1, 0, 0, 148), COR.ouro, 1)
		local mostrada = Bencaos.POR_ID[resultado or (if typeof(emUso) == "string" then emUso else "")]
		if mostrada then
			local nivel = tem[mostrada.id] or 1
			local m = medalhao(altar, mostrada.icone, mostrada.cor, UDim2.fromOffset(14, 18), 110)
			if resultado then
				local e = novo("UIScale", { Scale = 0.4, Parent = m })
				TweenService:Create(e, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end
			rotulo({ Text = if not resultado then "EM USO" elseif nivel > 1 then `SUBIU PARA O NÍVEL {nivel}!` else "BÊNÇÃO NOVA!", Position = UDim2.fromOffset(140, 16), Size = UDim2.fromOffset(330, 20), TextXAlignment = ESQUERDA,
				TextColor3 = if resultado then COR.dinheiro else COR.apagado, TextSize = 16, Parent = altar })
			titulo({ Text = mostrada.nome, Position = UDim2.fromOffset(140, 36), Size = UDim2.fromOffset(330, 34), TextXAlignment = ESQUERDA, TextSize = 27, Parent = altar })
			Estilo.estrelas(altar, nivel, Bencaos.NIVEL_MAXIMO, 20, { Position = UDim2.fromOffset(140, 74) })
			texto({ Text = string.format(mostrada.texto, mostrada.valores[nivel]), Position = UDim2.fromOffset(140, 100), Size = UDim2.fromOffset(330, 40), TextColor3 = COR.texto, TextSize = 17, Parent = altar })
		else
			icone(IMG.Raio, { Position = UDim2.fromOffset(24, 26), Size = UDim2.fromOffset(94, 94), ImageTransparency = 0.5, Parent = altar })
			titulo({ Text = "Nenhuma bênção ainda", Position = UDim2.fromOffset(140, 36), Size = UDim2.fromOffset(330, 32), TextXAlignment = ESQUERDA, TextSize = 25, Parent = altar })
			texto({ Text = "Faça uma invocação e um dos seis deuses responde.", Position = UDim2.fromOffset(140, 74), Size = UDim2.fromOffset(330, 40), Parent = altar })
		end
		rotulo({ Text = if invocacoes == 1 then "Você tem 1 invocação" else `Você tem {invocacoes} invocações`, Position = UDim2.fromOffset(486, 14), Size = UDim2.new(1, -500, 0, 24), TextSize = 18, Parent = altar })
		botao({ Text = if completa then "COLEÇÃO COMPLETA" elseif confirmando then "CONFIRMAR: GASTA 1" else "INVOCAR", Icone = IMG.Raio, TamanhoIcone = 34, Position = UDim2.fromOffset(486, 42),
			Size = UDim2.new(1, -500, 0, 52), TextSize = 22, Parent = altar }, if completa or invocacoes == 0 then Color3.fromRGB(84, 80, 78) elseif confirmando then COR.laranja else COR.roxo, function()
			if completa or invocacoes == 0 then
				aviso(if completa then "Suas bênçãos já estão todas no máximo" else "Sem invocações! Vêm nos presentes diários.", COR.vermelho)
			elseif not confirmando then
				confirmando = true
				mostrar("Bencaos")
			else
				confirmando = false
				local remoto = ReplicatedStorage:WaitForChild("BencaoAcao") :: RemoteFunction
				local ok, certo, resposta = pcall(remoto.InvokeServer, remoto, "invocar")
				if ok and certo and typeof(resposta) == "string" then
					resultado = resposta
				elseif ok and typeof(resposta) == "string" then
					aviso(resposta, COR.vermelho)
				end
				mostrar("Bencaos")
			end
		end)
		texto({ Text = "Cada invocação libera uma bênção ou sobe o nível de uma sua. Você nunca perde as que já tem.", Position = UDim2.fromOffset(486, 100), Size = UDim2.new(1, -500, 0, 40), TextSize = 14, Parent = altar })
		local g = grade(1 / 3, 158)
		for ordem, b in Bencaos.LISTA do
			local nivel = tem[b.id] or 0
			local c = cartao(g, UDim2.new(), if emUso == b.id then COR.ouro else b.cor:Lerp(COR.fundo, if nivel > 0 then 0 else 0.6), ordem)
			medalhao(c, b.icone, b.cor, UDim2.fromOffset(10, 10), 54)
			rotulo({ Text = b.nome, Position = UDim2.fromOffset(72, 10), Size = UDim2.new(1, -80, 0, 22), TextXAlignment = ESQUERDA, TextSize = 17, Parent = c })
			Estilo.estrelas(c, nivel, Bencaos.NIVEL_MAXIMO, 16, { Position = UDim2.fromOffset(72, 34) })
			rotulo({ Text = `Chance {Classes.formatarChance(Bencaos.chance(tem, b.id))}`, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 34), Size = UDim2.fromOffset(96, 16), TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = COR.apagado, TextSize = 13, Parent = c })
			-- efeito em cada nível: o de agora em destaque
			texto({ Text = string.format(b.texto, b.valores[math.max(nivel, 1)]), Position = UDim2.fromOffset(12, 70), Size = UDim2.new(1, -24, 0, 34), TextColor3 = if nivel > 0 then COR.texto else COR.apagado, TextSize = 14, Parent = c })
			if emUso == b.id then
				rotulo({ Text = "EM USO", Position = UDim2.new(0, 10, 1, -44), Size = UDim2.new(1, -20, 0, 32), TextColor3 = COR.dinheiro, TextSize = 17, Parent = c })
			elseif nivel > 0 then
				botao({ Text = "Usar", Position = UDim2.new(0, 10, 1, -44), Size = UDim2.new(1, -20, 0, 34), TextSize = 17, Parent = c }, COR.azul, function()
					resultado = nil;
					(ReplicatedStorage:WaitForChild("BencaoAcao") :: RemoteFunction):InvokeServer("usar", b.id)
				end)
			else
				rotulo({ Text = `Níveis: {b.valores[1]} / {b.valores[2]} / {b.valores[3]}`, Position = UDim2.new(0, 10, 1, -40), Size = UDim2.new(1, -20, 0, 24), TextColor3 = COR.apagado, TextSize = 14, Parent = c })
			end
		end
		local venda = daAba("Bencaos")
		if #venda > 0 and not completa then
			local c = cartao(area, UDim2.new(1, 0, 0, 66), COR_ROBUX, 60)
			rotulo({ Text = "Mais invocações", Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(300, 22), TextXAlignment = ESQUERDA, TextSize = 18, Parent = c })
			texto({ Text = "Resultado aleatório, com as chances escritas acima.", Position = UDim2.fromOffset(14, 34), Size = UDim2.fromOffset(330, 20), TextSize = 14, Parent = c })
			for k, p in venda do
				botaoRobux(p, { Prefixo = `{p.conteudo.invocacoes}x`, Position = UDim2.new(1, -170 * (#venda - k + 1), 0, 12), Size = UDim2.fromOffset(158, 42), TextSize = 19, Parent = c })
			end
		end
		texto({ Text = "Uma bênção em uso por vez; troque quando quiser. Bênçãos valem no treino e nas missões, nunca nas provas.", Size = UDim2.new(1, 0, 0, 20), TextSize = 14, LayoutOrder = 70, Parent = area })
	end

	-- ================================================================ classes
	function paginas.Classes()
		vertical()
		local atual = player:GetAttribute("Classe")
		local classe = if typeof(atual) == "string" then Classes.obter(atual) else nil
		local topo = cartao(area, UDim2.new(1, 0, 0, 112), COR.azul, 1)
		icone(if classe then classe.icone else IMG.Classe, { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(84, 84), Parent = topo })
		titulo({ Text = if classe then classe.nome else "Sem classe ainda", Position = UDim2.fromOffset(112, 18), Size = UDim2.fromOffset(400, 34), TextXAlignment = ESQUERDA, TextSize = 26, Parent = topo })
		local rerolls = numero("Rerolls")
		rotulo({ Text = if rerolls == 1 then "Você tem 1 reroll" else `Você tem {rerolls} rerolls`, Position = UDim2.fromOffset(112, 58), Size = UDim2.fromOffset(400, 24), TextXAlignment = ESQUERDA, TextSize = 18, Parent = topo })
		botao({ Text = "Catálogo e sorteio", Icone = IMG.Dado, Position = UDim2.new(1, -254, 0, 28), Size = UDim2.fromOffset(240, 56), TextSize = 20, Parent = topo }, COR.azul, abrirClasses)
		cabecalho("CHANCES DE CADA REROLL", "Se sair a classe que você já é, o reroll volta. Classe nunca muda o tamanho dos músculos.", 2)
		local g = grade(1 / #Classes.RARIDADES, 74)
		for ordem, r in Classes.RARIDADES do
			local c = cartao(g, UDim2.new(), r.cor, ordem)
			rotulo({ Text = r.nome, Position = UDim2.fromOffset(4, 10), Size = UDim2.new(1, -8, 0, 22), TextColor3 = r.cor:Lerp(Color3.new(1, 1, 1), 0.3), TextSize = 17, Parent = c })
			rotulo({ Text = Classes.formatarChance(Classes.chanceRaridade(r.id)), Position = UDim2.fromOffset(4, 38), Size = UDim2.new(1, -8, 0, 24), TextSize = 19, Parent = c })
		end
		local venda = daAba("Classes")
		if #venda == 0 then
			texto({ Text = "A compra de rerolls não está disponível na sua região. Eles vêm de graça nos presentes diários.", Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 60, Parent = area })
			return
		end
		local v = grade(1 / 3, 230);
		(v :: Frame).LayoutOrder = 60
		for ordem, p in venda do
			local c = cartao(v, UDim2.new(), p.cor, ordem)
			etiqueta(c, UDim2.new(1, -8, 0, 8), true)
			icone(p.icone, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(78, 78), Parent = c })
			titulo({ Text = p.nome, Position = UDim2.fromOffset(8, 106), Size = UDim2.new(1, -16, 0, 28), TextSize = 22, Parent = c })
			texto({ Text = p.descricao, Position = UDim2.fromOffset(8, 136), Size = UDim2.new(1, -16, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Parent = c })
			botaoRobux(p, { Position = UDim2.new(0, 10, 1, -54), Size = UDim2.new(1, -20, 0, 44), TextSize = 21, Parent = c })
		end
	end

	-- ================================================================ visuais
	local function deOnde(id: string): (string, string?) -- visual que não se vende avulso: onde se consegue, e a aba
		for _, p in Premium.LISTA do
			for _, v in p.conteudo.visuais or {} do
				if v == id and p.aba ~= "Visuais" then
					return if p.inclui then `No {p.nome}` else p.nome, if Robux.disponivel(p) and not (p.sorteio and sorteioBloqueado()) then p.aba else nil
				end
			end
		end
		return "7 dias de presentes", nil
	end
	function paginas.Visuais()
		vertical()
		cabecalho("VISUAIS", "Só aparência: não dão força nem vantagem. Um de cada tipo por vez, somados aos acessórios do Marquinho.", 1)
		local tem, usando = ler("Visuais"), {}
		for _, id in ler("Visual") do
			usando[id] = true
		end
		local g = grade(1 / 3, 222)
		for ordem, v in Visuais.LISTA do
			local p = Premium.POR_ID[v.id]
			p = if p and p.aba == "Visuais" then p else nil -- (Patrono é o nome do passe e da tanga dele)
			local onde, aba = deOnde(v.id)
			local robux = p ~= nil or aba ~= nil or onde ~= "7 dias de presentes"
			if not tem[v.id] and (if p then not Robux.disponivel(p) else robux and not aba) then
				continue -- ainda não está à venda
			end
			local c = cartao(g, UDim2.new(), if usando[v.id] then COR.ouro else v.cor, ordem + (if p or tem[v.id] then 0 else 100))
			medalhao(c, v.icone, v.cor, UDim2.fromOffset(12, 12), 76)
			etiqueta(c, UDim2.new(1, -8, 0, 8), robux)
			rotulo({ Text = v.nome, Position = UDim2.fromOffset(98, 32), Size = UDim2.new(1, -106, 0, 42), TextXAlignment = ESQUERDA, TextSize = 18, TextWrapped = true, Parent = c })
			rotulo({ Text = Visuais.LUGARES[v.lugar], Position = UDim2.fromOffset(98, 74), Size = UDim2.new(1, -106, 0, 16), TextXAlignment = ESQUERDA, TextColor3 = COR.apagado, TextSize = 14, Parent = c })
			texto({ Text = v.descricao, Position = UDim2.fromOffset(12, 98), Size = UDim2.new(1, -24, 0, 56), TextSize = 14, Parent = c })
			local base = { Position = UDim2.new(0, 10, 1, -54), Size = UDim2.new(1, -20, 0, 44), TextSize = 19, Parent = c } :: { [string]: any }
			if tem[v.id] then
				base.Text = if usando[v.id] then "Tirar" else "Usar"
				botao(base, if usando[v.id] then COR.laranja else COR.azul, function()
					(ReplicatedStorage:WaitForChild("VisualAcao") :: RemoteFunction):InvokeServer("usar", v.id)
				end)
			elseif p then
				botaoRobux(p, base)
			elseif aba then
				base.Text = onde
				botao(base, COR.bronze, function()
					mostrar(aba)
				end)
			else
				rotulo({ Text = onde, Position = base.Position, Size = base.Size, TextColor3 = COR.ouro, TextSize = 17, Parent = c })
			end
		end
	end

	-- ================================================================ músicas
	function paginas.Musicas()
		vertical()
		cabecalho("MÚSICAS", "Compre uma vez e elas entram no tocador do alto da tela. As outras faixas são grátis.", 1)
		for ordem, p in daAba("Musicas") do
			local faixas = {}
			for _, f in Musicas.LISTA do
				if f.passe == p.id then
					table.insert(faixas, f)
				end
			end
			local meu = ler("Passes")[p.id] ~= nil
			local c = cartao(area, UDim2.new(1, 0, 0, 108 + #faixas * 52), p.cor, 1 + ordem)
			medalhao(c, p.icone, p.cor, UDim2.fromOffset(12, 10), 80)
			etiqueta(c, UDim2.new(1, -10, 0, 10), true)
			titulo({ Text = p.nome, Position = UDim2.fromOffset(106, 12), Size = UDim2.fromOffset(400, 30), TextXAlignment = ESQUERDA, TextSize = 24, Parent = c })
			texto({ Text = p.descricao, Position = UDim2.fromOffset(106, 46), Size = UDim2.new(1, -310, 0, 44), Parent = c })
			botaoRobux(p, { Position = UDim2.new(1, -186, 0, 42), Size = UDim2.fromOffset(172, 46), TextSize = 22, Parent = c }, impedimento(p))
			for i, f in faixas do
				local linha = novo("Frame", { Position = UDim2.fromOffset(12, 102 + (i - 1) * 52), Size = UDim2.new(1, -24, 0, 46), BackgroundColor3 = COR.fundo, BackgroundTransparency = 0.35, Parent = c }, { canto(8) })
				rotulo({ Text = f.nome, Position = UDim2.fromOffset(14, 4), Size = UDim2.new(1, -190, 0, 20), TextXAlignment = ESQUERDA, TextSize = 17, Parent = linha })
				texto({ Text = f.texto or "", Position = UDim2.fromOffset(14, 24), Size = UDim2.new(1, -190, 0, 18), TextSize = 14, Parent = linha })
				local b: TextButton
				local function pintar()
					local minha = if meu then Musica.atual == f and Musica.tocando and not Musica.previa else Musica.previa == f;
					(b:FindFirstChild("Texto") :: TextLabel).Text = if minha then "Parar" elseif meu then "Tocar" else "Ouvir amostra"
				end
				b = botao({ Text = "Ouvir amostra", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(150, 36), TextSize = 16, Parent = linha }, COR.azul, function()
					if not meu then
						Musica.ouvirPrevia(f)
					elseif Musica.atual == f and Musica.tocando and not Musica.previa then
						Musica.alternar()
					else
						Musica.escolher(f)
					end
				end)
				pintar()
				b.Destroying:Once(Musica.aoMudar(pintar))
			end
		end
	end

	-- ================================================================ permanentes
	function paginas.Permanentes()
		vertical()
		cabecalho("BENEFÍCIOS PERMANENTES", "Compra uma vez, vale para sempre.", 1)
		for _, p in daAba("Permanentes") do
			local c = cartao(area, UDim2.new(1, 0, 0, 126), p.cor, 2)
			medalhao(c, p.icone, p.cor, UDim2.fromOffset(14, 14), 98)
			etiqueta(c, UDim2.new(1, -10, 0, 10), true)
			titulo({ Text = p.nome, Position = UDim2.fromOffset(126, 14), Size = UDim2.fromOffset(420, 32), TextXAlignment = ESQUERDA, TextSize = 25, Parent = c })
			texto({ Text = p.descricao, Position = UDim2.fromOffset(126, 50), Size = UDim2.new(1, -330, 0, 62), Parent = c })
			botaoRobux(p, { Position = UDim2.new(1, -186, 1, -62), Size = UDim2.fromOffset(172, 48), TextSize = 22, Parent = c }, impedimento(p))
		end
		local itens = ler("Itens")
		local g = grade(1 / 2, 176)
		for ordem, item in Loja.ITENS do
			if item.categoria ~= "Buffs" then
				continue
			end
			local c = cartao(g, UDim2.new(), item.cor, ordem)
			medalhao(c, item.icone, item.cor, UDim2.fromOffset(12, 12), 76)
			etiqueta(c, UDim2.new(1, -8, 0, 8), false)
			titulo({ Text = item.nome, Position = UDim2.fromOffset(100, 28), Size = UDim2.new(1, -110, 0, 28), TextXAlignment = ESQUERDA, TextSize = 20, Parent = c })
			texto({ Text = item.descricao, Position = UDim2.fromOffset(100, 58), Size = UDim2.new(1, -110, 0, 56), TextSize = 14, Parent = c })
			local base = UDim2.new(0, 10, 1, -54)
			if itens[item.id] then
				if item.id == "ClasseZeus" and player:GetAttribute("Classe") ~= "Zeus" then
					-- comprada e trocada num reroll: volta a ser Zeus quando quiser
					botao({ Text = "Virar Zeus", Icone = IMG.Raio, Size = UDim2.new(1, -20, 0, 44), Position = base, TextSize = 20, Parent = c }, COR.azul, function()
						pedir("usar", item.id)
					end)
				else
					rotulo({ Text = "Já é seu", Size = UDim2.new(1, -20, 0, 44), Position = base, TextColor3 = COR.dinheiro, TextSize = 21, Parent = c })
				end
			else
				local comRobux = item.robux ~= nil and (item.passe ~= 0 or RunService:IsStudio()) -- (sem o passe criado, só no Studio)
				botao({ Text = "$ " .. Loja.formatar(item.preco or 0), Size = UDim2.new(if comRobux then 0.5 else 1, if comRobux then -14 else -20, 0, 44), Position = base, TextSize = 20, Parent = c }, COR.bronze, function()
					pedir("comprar", item.id)
				end)
				if comRobux then
					botao({ Text = `{Robux.SIMBOLO} {item.robux}`, Size = UDim2.new(0.5, -14, 0, 44), Position = UDim2.new(0.5, 4, 1, -54), TextSize = 20, Parent = c }, COR_ROBUX, function()
						pedir("robux", item.id)
					end)
				end
			end
		end
	end

	-- ================================================================ dinheiro
	function paginas.Moedas()
		vertical()
		cabecalho("DINHEIRO DO JOGO", "Tudo o que ele compra também se alcança jogando.", 1)
		local g = grade(1 / 3, 300)
		for ordem, p in daAba("Moedas") do
			local c = cartao(g, UDim2.new(), p.cor, ordem)
			etiqueta(c, UDim2.new(1, -8, 0, 8), true)
			icone(p.icone, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 26), Size = UDim2.fromOffset(76 + ordem * 10, 76 + ordem * 10), Parent = c })
			rotulo({ Text = `$ {Loja.formatar(p.conteudo.dinheiro or 0)}`, Position = UDim2.fromOffset(8, 142), Size = UDim2.new(1, -16, 0, 34), TextColor3 = COR.dinheiro, TextSize = 28, Parent = c })
			titulo({ Text = p.nome, Position = UDim2.fromOffset(8, 178), Size = UDim2.new(1, -16, 0, 26), TextSize = 19, Parent = c })
			texto({ Text = p.descricao, Position = UDim2.fromOffset(8, 206), Size = UDim2.new(1, -16, 0, 34), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, Parent = c })
			botaoRobux(p, { Position = UDim2.new(0, 10, 1, -54), Size = UDim2.new(1, -20, 0, 44), TextSize = 21, Parent = c })
		end
		local c = cartao(area, UDim2.new(1, 0, 0, 96), COR.bronze, 60)
		etiqueta(c, UDim2.new(1, -10, 0, 10), false)
		icone(IMG.Missoes, { Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(66, 66), Parent = c })
		titulo({ Text = "Ganhe jogando", Position = UDim2.fromOffset(94, 12), Size = UDim2.fromOffset(400, 28), TextXAlignment = ESQUERDA, TextSize = 21, Parent = c })
		texto({ Text = "Missões rápidas a cada 10 minutos, missões diárias na recepção, provas, Espada na Areia e o presente de cada dia.", Position = UDim2.fromOffset(94, 42), Size = UDim2.new(1, -200, 0, 44), Parent = c })
	end

	-- ================================================================ códigos
	local codigo: { certo: boolean, mensagem: string, premio: Premium.Conteudo? }? = nil -- resposta da última tentativa
	local digitado = ""
	local enviando = false
	function paginas.Codigos()
		vertical()
		cabecalho("CÓDIGOS", "Digite um código para ganhar prêmios. Cada código vale uma vez por jogador e pode ter prazo.", 1)
		local linhas = if codigo and codigo.premio then Premium.linhas(codigo.premio) else {}
		local c = cartao(area, UDim2.new(1, 0, 0, 118 + #linhas * 36), COR.ouro, 2)
		local caixa = novo("TextBox", { Text = digitado, PlaceholderText = "Escreva o código aqui", PlaceholderColor3 = COR.apagado, ClearTextOnFocus = false, Position = UDim2.fromOffset(14, 16),
			Size = UDim2.new(1, -216, 0, 52), BackgroundColor3 = COR.fundo, TextColor3 = COR.texto, Font = Estilo.FONTE, TextSize = 24, ClipsDescendants = true, Parent = c }, { canto(8), borda(COR.bronze, 2) }) :: TextBox
		caixa:GetPropertyChangedSignal("Text"):Connect(function()
			digitado = string.sub(caixa.Text, 1, 40)
			if caixa.Text ~= digitado then
				caixa.Text = digitado
			end
		end)
		local function resgatar()
			if enviando then
				return
			end
			enviando = true
			local remoto = ReplicatedStorage:WaitForChild("CodigoAcao") :: RemoteFunction
			local ok, certo, mensagem, premio = pcall(remoto.InvokeServer, remoto, digitado)
			enviando = false
			codigo = { certo = ok and certo == true, mensagem = if ok and typeof(mensagem) == "string" then mensagem else "Não deu certo. Tente de novo.", premio = if ok and certo then premio else nil }
			if ok and certo then
				digitado = ""
			end
			if abaAtual == "Codigos" then
				mostrar("Codigos")
			end
		end
		botao({ Text = "RESGATAR", Position = UDim2.new(1, -190, 0, 16), Size = UDim2.fromOffset(176, 52), TextSize = 22, Parent = c }, COR.verde, resgatar)
		caixa.FocusLost:Connect(function(enter: boolean)
			if enter then
				resgatar()
			end
		end)
		if codigo then
			rotulo({ Text = codigo.mensagem, Position = UDim2.fromOffset(16, 80), Size = UDim2.new(1, -32, 0, 24), TextXAlignment = ESQUERDA, TextColor3 = if codigo.certo then COR.dinheiro else COR.laranja, TextSize = 19, Parent = c })
		end
		for k, linha in linhas do
			icone(linha.icone, { Position = UDim2.fromOffset(16, 76 + k * 36), Size = UDim2.fromOffset(30, 30), Parent = c })
			rotulo({ Text = linha.texto, Position = UDim2.fromOffset(54, 80 + k * 36), Size = UDim2.new(1, -70, 0, 22), TextXAlignment = ESQUERDA, TextSize = 18, Parent = c })
		end
		-- (as regras da Roblox não deixam mostrar o endereço aqui dentro; apontar para a página do jogo, sim)
		local s = cartao(area, UDim2.new(1, 0, 0, 112), COR.roxo, 3)
		icone(IMG.Comunidade, { Position = UDim2.fromOffset(16, 16), Size = UDim2.fromOffset(80, 80), Parent = s })
		titulo({ Text = "Onde encontrar códigos", Position = UDim2.fromOffset(112, 16), Size = UDim2.new(1, -126, 0, 28), TextXAlignment = ESQUERDA, TextSize = 21, Parent = s })
		texto({ Text = "Entre no nosso servidor da comunidade: lá saem códigos, novidades e respostas para as suas dúvidas. O link fica na página do jogo.", Position = UDim2.fromOffset(112, 48), Size = UDim2.new(1, -126, 0, 48), Parent = s })
	end

	-- ================================================================ abas
	local function visivel(aba: string): boolean
		return aba == "Classes" or aba == "Permanentes" or aba == "Bencaos" or aba == "Codigos" or #daAba(aba) > 0
	end
	mostrar = function(aba: string)
		if aba ~= "Bencaos" then
			resultado, confirmando = nil, false
		end
		if aba ~= "Codigos" then
			codigo = nil
		end
		local mesma = aba == abaAtual
		local onde = area.CanvasPosition
		abaAtual = aba
		for id, b in botoes do
			b.Visible = visivel(id)
			b.BackgroundColor3 = if id == aba then COR.ouro:Lerp(COR.bronzeEscuro, 0.35) elseif id == "Ofertas" then COR.vinho else COR.fundoClaro
		end
		area:ClearAllChildren()
		paginas[aba]()
		area.CanvasPosition = if mesma then onde else Vector2.zero
	end
	for ordem, aba in Premium.ABAS do
		botoes[aba.id] = botao({ Text = aba.nome, Icone = aba.icone, TamanhoIcone = 36, Size = UDim2.new(1, 0, 0, 48), LayoutOrder = ordem, TextSize = 19, Parent = trilho }, COR.fundoClaro, function()
			mostrar(aba.id)
		end)
		local t = botoes[aba.id]:FindFirstChild("Texto") :: TextLabel
		t.TextXAlignment = ESQUERDA
	end
	-- chegou dado novo: monta de novo a aba aberta, uma vez por quadro
	local pendente = false
	local function refazer()
		if not pendente then
			pendente = true
			task.defer(function()
				pendente = false
				mostrar(if visivel(abaAtual) then abaAtual else "Permanentes")
			end)
		end
	end
	for _, atributo in { "Itens", "Classe", "Rerolls", "Invocacoes", "Bencaos", "Bencao", "Visuais", "Visual", "Passes", "RerollsPagosBloqueados" } do
		player:GetAttributeChangedSignal(atributo):Connect(refazer)
	end
	player:GetAttributeChangedSignal("Impulsos"):Connect(function()
		if abaAtual == "Impulsos" then
			refazer()
		end
	end)
	Robux.aoMudarPreco(refazer)
	mostrar(if visivel("Ofertas") then "Ofertas" else "Permanentes")

	-- "Buffs" é o nome antigo da aba dos permanentes (o supino de ouro trancado abre nela)
	return function(aba: string?)
		local id = if aba == "Buffs" then "Permanentes" else aba
		if id and botoes[id] then
			mostrar(id)
		end
	end
end

return PremiumTela
