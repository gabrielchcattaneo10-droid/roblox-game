--!strict
-- PRESENTES DIÁRIOS e COMUNIDADE (janela "Presentes" da interface.client). As sete casas e a contagem saem de
-- src/shared/Presentes.luau e do atributo "Presentes" ("dia;passo;semanas"); resgatar é pedido ao servidor.
-- A comunidade só aparece depois que o número dela estiver em src/shared/Comunidade.luau.

local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Comunidade = require(Shared:WaitForChild("Comunidade"))
local Loja = require(Shared:WaitForChild("Loja"))
local Premium = require(Shared:WaitForChild("Premium"))
local Presentes = require(Shared:WaitForChild("Presentes"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local PremiumTela = require(script.Parent:WaitForChild("PremiumTela"))

local COR, IMG = Estilo.COR, Estilo.IMG
local novo, canto, borda, rotulo, titulo, icone, botao = Estilo.novo, Estilo.canto, Estilo.borda, Estilo.rotulo, Estilo.titulo, Estilo.icone, Estilo.botao
local player = Players.LocalPlayer

local PresentesTela = {}
PresentesTela.JANELA = Vector2.new(980, 610)

local function estado(): (number, number, boolean) -- casa já resgatada (0 a 7), hoje, pode resgatar
	local valor = player:GetAttribute("Presentes")
	local dia, passo = string.match(if typeof(valor) == "string" then valor else "", "^(%-?%d+);(%d+);")
	local hoje = Presentes.dia(Workspace:GetServerTimeNow())
	return tonumber(passo) or 0, hoje, dia ~= nil and Presentes.pode(tonumber(dia) :: number, hoje)
end

function PresentesTela.montar(corpo: Frame, botaoMenu: TextButton, aviso: (string, Color3?) -> ())
	titulo({ Text = "UM PRESENTE POR DIA", Size = UDim2.fromOffset(500, 28), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 24, Parent = corpo })
	rotulo({ Text = "Faltou um dia? Você continua de onde parou. Depois do sétimo, a semana recomeça.", Position = UDim2.fromOffset(0, 30), Size = UDim2.fromOffset(660, 20), TextXAlignment = Enum.TextXAlignment.Left,
		Font = Estilo.FONTE_LEVE, TextColor3 = COR.apagado, TextSize = 16, Parent = corpo })
	local relogio = rotulo({ Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 4), Size = UDim2.fromOffset(270, 24), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COR.ouro, TextSize = 18, Parent = corpo })
	local area = novo("Frame", { Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 330), BackgroundTransparency = 1, Parent = corpo })

	local ponto = novo("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.fromRGB(226, 60, 60), Visible = false, ZIndex = 4, Parent = botaoMenu },
		{ canto(8), borda(COR.marmore, 1) })
	TweenService:Create(novo("UIScale", { Parent = ponto }), TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.35 }):Play()

	local montar: () -> ()
	local pedindo = false
	local function resgatar()
		if pedindo then
			return
		end
		pedindo = true
		local remoto = ReplicatedStorage:WaitForChild("PresenteAcao") :: RemoteFunction
		local passo = estado() % 7 + 1
		local conteudo = Presentes.conteudo(passo, PremiumTela.ler("Visuais"), PremiumTela.ler("Passes").Patrono ~= nil)
		local ok, certo, resposta = pcall(remoto.InvokeServer, remoto, "resgatar")
		pedindo = false
		if ok and certo then
			-- cada parte do presente sobe da casa e some
			for k, linha in Premium.linhas(conteudo) do
				local sobe = icone(linha.icone, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (k - 1) * 90 - 90, 0.5, 0), Size = UDim2.fromOffset(110, 110), ZIndex = 20, Parent = corpo })
				local e = novo("UIScale", { Scale = 0.2, Parent = sobe })
				TweenService:Create(e, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				task.delay(0.9 + k * 0.1, function()
					local t = TweenService:Create(sobe, TweenInfo.new(0.5), { Position = sobe.Position - UDim2.fromOffset(0, 160), ImageTransparency = 1 })
					t.Completed:Once(function()
						sobe:Destroy()
					end)
					t:Play()
				end)
				aviso(`+ {linha.texto}`, COR.dinheiro)
			end
		elseif ok and typeof(resposta) == "string" then
			aviso(resposta, COR.vermelho)
		end
		montar()
	end

	montar = function()
		area:ClearAllChildren()
		local feito, _, pode = estado()
		-- com a semana completa e um presente novo esperando, as casas recomeçam
		local resgatados = if feito == 7 and pode then 0 else feito
		local tem, patrono = PremiumTela.ler("Visuais"), PremiumTela.ler("Passes").Patrono ~= nil
		ponto.Visible = pode
		for passo = 1, 7 do
			local grande = passo == 7
			local jaFoi, agora = passo <= resgatados, pode and passo == resgatados + 1
			local x, y = (passo - 1) % 3, (passo - 1) // 3
			local c = novo("Frame", { Position = if grande then UDim2.fromOffset(660, 0) else UDim2.fromOffset(x * 218, y * 168), Size = if grande then UDim2.new(1, -660, 0, 326) else UDim2.fromOffset(208, 158),
				BackgroundColor3 = if agora then Color3.fromRGB(86, 66, 30) elseif grande then Color3.fromRGB(70, 32, 42) else COR.fundoClaro, Parent = area },
				{ canto(10), borda(if agora then COR.ouro elseif grande then COR.bronze else COR.bronzeEscuro, if agora then 3 else 2) })
			Estilo.marmorizar(c, 10, 0.35)
			rotulo({ Text = `DIA {passo}`, Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = if agora then COR.ouro else COR.apagado, TextSize = 16, Parent = c })
			local linhas = Premium.linhas(Presentes.conteudo(passo, tem, patrono))
			if grande then
				titulo({ Text = Presentes.SEMANA[7].nome, Position = UDim2.fromOffset(8, 26), Size = UDim2.new(1, -16, 0, 28), TextSize = 22, Parent = c })
				icone(IMG.Presente, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 56), Size = UDim2.fromOffset(96, 96), Parent = c })
				for k, l in linhas do
					icone(l.icone, { Position = UDim2.fromOffset(14, 124 + k * 30), Size = UDim2.fromOffset(26, 26), Parent = c })
					rotulo({ Text = l.texto, Position = UDim2.fromOffset(46, 127 + k * 30), Size = UDim2.new(1, -54, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 16, Parent = c })
				end
			else
				for k, l in linhas do
					icone(l.icone, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new((k - 0.5) / #linhas, 0, 0, 26), Size = UDim2.fromOffset(62, 62), Parent = c })
				end
				local nomes = {}
				for _, l in linhas do
					table.insert(nomes, l.texto)
				end
				rotulo({ Text = table.concat(nomes, "\n"), Position = UDim2.fromOffset(6, 88), Size = UDim2.new(1, -12, 0, 34), TextSize = 15, Parent = c })
			end
			if jaFoi then
				novo("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, ZIndex = 3, Parent = c }, { canto(10) })
				icone(IMG.Visto, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(60, 60), ZIndex = 4, Parent = c })
				rotulo({ Text = "Resgatado", Position = UDim2.new(0, 0, 1, -30), Size = UDim2.new(1, 0, 0, 20), TextColor3 = COR.dinheiro, TextSize = 16, ZIndex = 4, Parent = c })
			elseif agora then
				botao({ Text = "RESGATAR", Position = UDim2.new(0, 8, 1, -40), Size = UDim2.new(1, -16, 0, 34), TextSize = 19, Parent = c }, COR.verde, resgatar)
			else
				icone(IMG.Cadeado, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 5), Size = UDim2.fromOffset(24, 24), ImageTransparency = 0.25, Parent = c })
				if passo == resgatados + 1 then
					rotulo({ Text = "Amanhã", Position = UDim2.new(0, 0, 1, -30), Size = UDim2.new(1, 0, 0, 20), TextColor3 = COR.ouro, TextSize = 16, Parent = c })
				end
			end
		end
	end
	for _, atributo in { "Presentes", "Visuais", "Passes" } do
		player:GetAttributeChangedSignal(atributo):Connect(montar)
	end
	montar()

	-- relógio, e a virada do dia com o jogo aberto
	task.spawn(function()
		local avisado = -1
		while true do
			local _, hoje, pode = estado()
			local falta = math.max(0, Presentes.fimDoDia(hoje) - Workspace:GetServerTimeNow())
			relogio.Text = if pode then "Seu presente está esperando" else string.format("próximo em %02d:%02d:%02d", falta // 3600, falta % 3600 // 60, falta % 60)
			if pode and avisado ~= hoje then
				avisado = hoje
				montar()
				aviso("O presente de hoje chegou! Veja em Presentes.", COR.ouro)
			end
			task.wait(1)
		end
	end)

	-- ---------------------------------------------------------------- comunidade
	local faixa = Estilo.painel({ Position = UDim2.fromOffset(0, 404), Size = UDim2.new(1, 0, 0, 104), Parent = corpo }, 10)
	icone(IMG.Comunidade, { Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(80, 80), Parent = faixa })
	local temGrupo = Comunidade.GRUPO ~= 0
	titulo({ Text = if temGrupo then "Faça parte da comunidade Olympus." else "Treine com os amigos", Position = UDim2.fromOffset(106, 14), Size = UDim2.new(1, -540, 0, 30), TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 21, Parent = faixa })
	local descricao = rotulo({ Text = if temGrupo then `Novidades do jogo e $ {Loja.formatar(Comunidade.PREMIO)} de boas-vindas para quem é membro.` else "Gostou do Olympus? Apoie o projeto: chame os amigos para o mesmo servidor.",
		Position = UDim2.fromOffset(106, 46), Size = UDim2.new(1, -540, 0, 42), TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Font = Estilo.FONTE_LEVE, TextColor3 = COR.apagado, TextSize = 16, Parent = faixa })
	descricao.TextWrapped = true
	local acoes = novo("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 26), Size = UDim2.fromOffset(410, 52), BackgroundTransparency = 1, Parent = faixa }, {
		novo("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	if temGrupo then
		botao({ Text = "Entrar", Size = UDim2.fromOffset(120, 52), LayoutOrder = 1, TextSize = 19, Parent = acoes }, COR.azul, function()
			pcall(GroupService.PromptJoinAsync, GroupService, Comunidade.GRUPO)
		end)
		botao({ Text = "Receber", Size = UDim2.fromOffset(120, 52), LayoutOrder = 2, TextSize = 19, Parent = acoes }, COR.verde, function()
			local certo, resposta = (ReplicatedStorage:WaitForChild("PresenteAcao") :: RemoteFunction):InvokeServer("comunidade")
			if typeof(resposta) == "string" then
				aviso(resposta, if certo then COR.dinheiro else COR.vermelho)
			end
		end)
	end
	if not RunService:IsStudio() then -- (a janela de opinião da Roblox só existe no jogo publicado)
		botao({ Text = "Dar opinião", Size = UDim2.fromOffset(130, 52), LayoutOrder = 3, TextSize = 19, Parent = acoes }, COR.bronze, function()
			pcall(function()
				(SocialService :: any):PromptFeedbackSubmissionAsync()
			end)
		end)
	end
	task.spawn(function() -- convidar: só para quem a Roblox deixa (idade e privacidade)
		local ok, pode = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and pode then
			botao({ Text = "Convidar", Size = UDim2.fromOffset(130, 52), LayoutOrder = 4, TextSize = 19, Parent = acoes }, COR.roxo, function()
				pcall(SocialService.PromptGameInvite, SocialService, player)
			end)
		end
	end)
end

return PresentesTela
