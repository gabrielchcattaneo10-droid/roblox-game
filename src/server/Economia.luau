--!strict
-- DINHEIRO, MISSÕES, LOJA E ACESSÓRIOS (servidor: só aqui o dinheiro e os itens mudam).
-- A tela lê os atributos do jogador: Dinheiro, Itens ("a,b"), Equipados ("lugar=item,..."), Ocultos, Niveis
-- ("id=3,..."), Rodada e Missoes ("3,10,0,0,25": o quanto já fez de cada missão da rodada).
-- Acessórios só se compram e evoluem perto do Marquinho (src/server/Marquinho.luau); os buffs na loja do menu.
-- Missões: src/shared/Missoes.luau. Catálogo: src/shared/Loja.luau.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Loja = require(Shared:WaitForChild("Loja"))
local Missoes = require(Shared:WaitForChild("Missoes"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Acessorios = require(script.Parent:WaitForChild("Acessorios"))
local Roupa = require(script.Parent:WaitForChild("Roupa"))
local Efeitos = require(script.Parent:WaitForChild("Efeitos"))
local MusculosConfig = require(Shared:WaitForChild("MusculosConfig"))

local Economia = {}

task.spawn(Acessorios.vitrine) -- prévias da tela de evolução

-- aviso no canto da tela (src/client/interface.client.luau)
local notificar = Instance.new("RemoteEvent")
notificar.Name = "Notificar"
notificar.Parent = ReplicatedStorage

-- loja: comprar / equipar / tirar / comprar com Robux
local acaoLoja = Instance.new("RemoteFunction")
acaoLoja.Name = "AcaoLoja"
acaoLoja.Parent = ReplicatedStorage

-- abrir a loja na tela do jogador (o supino de ouro trancado)
local abrirLoja = Instance.new("RemoteEvent")
abrirLoja.Name = "AbrirLoja"
abrirLoja.Parent = ReplicatedStorage

-- abrir a loja do Marquinho e a conversa da recepcionista (tutorial e missões)
local abrirMarquinho = Instance.new("RemoteEvent")
abrirMarquinho.Name = "AbrirMarquinho"
abrirMarquinho.Parent = ReplicatedStorage
local abrirRecepcao = Instance.new("RemoteEvent")
abrirRecepcao.Name = "AbrirRecepcao"
abrirRecepcao.Parent = ReplicatedStorage

local DISTANCIA_MARQUINHO = 22 -- do balcão do Marquinho: só aqui se compram e evoluem acessórios

-- Classes (src/server/Classes.luau) liga isto: muda a classe do jogador (comprar/usar a classe Zeus)
-- (o tutorial guiado usa a conversa com a recepcionista: devolve true para não abrir a janela dela)
Economia.aoFalarRecepcao = nil :: ((Player) -> boolean)?
Economia.mudarClasse = nil :: ((Player, string) -> ())?

-- Visuais (src/server/Visuais.luau) liga isto: asas, halo e rastro, medidos junto com os acessórios
Economia.vestirVisuais = nil :: ((Player, Model) -> ())?

type Progresso = { rodada: number, feitas: { number } }
local progresso: { [Player]: Progresso } = {}

function Economia.notificar(player: Player, texto: string, cor: Color3?)
	notificar:FireClient(player, texto, cor)
end

function Economia.abrirLoja(player: Player, categoria: string?)
	abrirLoja:FireClient(player, categoria)
end

function Economia.abrirMarquinho(player: Player)
	abrirMarquinho:FireClient(player)
end

function Economia.abrirRecepcao(player: Player)
	abrirRecepcao:FireClient(player)
end

-- perto do balcão do Marquinho? ("LugarMarquinho", src/server/Ambiente.luau)
local lugarMarquinho: BasePart? = nil
local function pertoDoMarquinho(player: Player): boolean
	if not lugarMarquinho or not lugarMarquinho.Parent then
		local achado = Workspace:FindFirstChild("LugarMarquinho", true)
		lugarMarquinho = if achado and achado:IsA("BasePart") then achado else nil
	end
	local personagem = player.Character
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
	return lugarMarquinho ~= nil and raiz ~= nil and raiz:IsA("BasePart")
		and (raiz.Position - (lugarMarquinho :: BasePart).Position).Magnitude <= DISTANCIA_MARQUINHO
end

-- nível de um acessório (0 = não tem)
local function nivelDe(perfil: Dados.Perfil, id: string): number
	return if perfil.itens[id] then perfil.niveis[id] or 1 else 0
end

-- o progresso das diárias de hoje (dia novo: zera)
local function diariasDoDia(perfil: Dados.Perfil): { dia: number, feitas: { number } }
	local hoje = Missoes.dia(Workspace:GetServerTimeNow())
	if perfil.diarias.dia ~= hoje then
		perfil.diarias = { dia = hoje, feitas = table.create(Missoes.DIARIAS_POR_DIA, 0) }
	end
	return perfil.diarias
end

local function publicar(player: Player)
	local perfil = Dados.obter(player)
	if not perfil then
		return
	end
	player:SetAttribute("Dinheiro", perfil.dinheiro)
	local itens = {}
	for id in perfil.itens do
		table.insert(itens, id)
	end
	player:SetAttribute("Itens", table.concat(itens, ","))
	local equipados = {}
	for lugar, id in perfil.equipados do
		table.insert(equipados, `{lugar}={id}`)
	end
	player:SetAttribute("Equipados", table.concat(equipados, ","))
	local ocultos = {}
	for id in perfil.ocultos do
		table.insert(ocultos, id)
	end
	player:SetAttribute("Ocultos", table.concat(ocultos, ","))
	local niveis = {}
	for id in perfil.itens do
		local item = Loja.POR_ID[id]
		if item and item.categoria == "Acessórios" then
			table.insert(niveis, `{id}={nivelDe(perfil, id)}`)
		end
	end
	player:SetAttribute("Niveis", table.concat(niveis, ","))
	-- diárias: "dia;3,120,0,7" (a lista sai de Missoes.diarias(dia, UserId), igual na tela)
	local diarias = diariasDoDia(perfil)
	player:SetAttribute("Diarias", `{diarias.dia};{table.concat(diarias.feitas, ",")}`)
	local p = progresso[player]
	if p then
		player:SetAttribute("Rodada", p.rodada)
		player:SetAttribute("Missoes", table.concat(p.feitas, ","))
	end
end

-- soma dos bônus dos acessórios equipados, cada um no nível dele: regen/s, estamina máxima, % de força
local function bonusEquipados(player: Player): (number, number, number)
	local perfil = Dados.obter(player)
	local regen, estamina, forca = 0, 0, 0
	if perfil then
		for _, id in perfil.equipados do
			local item = Loja.POR_ID[id]
			if item then
				local r, e, f = Loja.bonus(item, nivelDe(perfil, id))
				regen, estamina, forca = regen + r, estamina + e, forca + f
			end
		end
	end
	return regen, estamina, forca
end

function Economia.regen(player: Player): number
	return (bonusEquipados(player))
end

-- estamina máxima a mais dos acessórios equipados
function Economia.estamina(player: Player): number
	return (select(2, bonusEquipados(player)))
end

-- quanto a força ganha por repetição é multiplicada: acessórios e bênção de Zeus (% somados), o buff "Força em dobro" e
-- o impulso de força
function Economia.multiplicadorForca(player: Player): number
	local _, _, forca = bonusEquipados(player)
	return (1 + (forca + Efeitos.bencao(player, "forca")) / 100) * (if Economia.tem(player, "ForcaDobro") then 2 else 1)
		* (if Efeitos.impulso(player, "forca") then 2 else 1)
end

function Economia.tem(player: Player, id: string): boolean
	local perfil = Dados.obter(player)
	return perfil ~= nil and perfil.itens[id] == true
end

function Economia.darDinheiro(player: Player, valor: number)
	local perfil = Dados.obter(player)
	if perfil then
		perfil.dinheiro += math.floor(valor)
		publicar(player)
		Dados.salvarEmBreve(player)
	end
end

-- paga uma missão (bênção de Apolo, impulso de dinheiro e Patrono aumentam) e devolve quanto pagou
local function pagarMissao(player: Player, recompensa: number): number
	local valor = math.floor(recompensa * Efeitos.fatorMissoes(player))
	Economia.darDinheiro(player, valor)
	return valor
end

local function rodadaAtual(): number
	return Missoes.rodada(Workspace:GetServerTimeNow())
end

local function novaRodada(player: Player)
	progresso[player] = { rodada = rodadaAtual(), feitas = table.create(Missoes.POR_VEZ, 0) }
	publicar(player)
end

-- MISSÕES DIÁRIAS: soma "quantidade" nas diárias de hoje desse tipo (e desse aparelho, se a missão pede um) e
-- paga as que terminam. Tipos em src/shared/Missoes.luau; quem chama: aoRepetir (treino, esteira, missões
-- normais) e src/server/Evento.luau (resultado do evento).
function Economia.contarDiaria(player: Player, tipo: string, exercicio: string?, quantidade: number?)
	local perfil = Dados.obter(player)
	if not perfil then
		return
	end
	local diarias = diariasDoDia(perfil)
	local mudou = false
	for i, missao in Missoes.diarias(diarias.dia, player.UserId) do
		local feito = diarias.feitas[i] or 0
		if missao.tipo == tipo and (missao.exercicio == nil or missao.exercicio == exercicio) and feito < missao.alvo then
			diarias.feitas[i] = math.min(missao.alvo, feito + (quantidade or 1))
			mudou = true
			if diarias.feitas[i] >= missao.alvo then
				local valor = pagarMissao(player, missao.recompensa)
				Economia.notificar(player, `Missão diária completa! +$ {Loja.formatar(valor)}`, Color3.fromRGB(255, 200, 80))
			end
		end
	end
	if mudou then
		publicar(player)
		Dados.salvarEmBreve(player)
	end
end

-- cada repetição que conta (main.server): avança as missões desse aparelho e paga as que terminam
function Economia.aoRepetir(player: Player, exercicio: string)
	if exercicio == "Corrida" then
		Economia.contarDiaria(player, "corrida")
	else
		Economia.contarDiaria(player, "repsTotal")
		Economia.contarDiaria(player, "repsAparelho", exercicio)
	end
	local p = progresso[player]
	if not p then
		return
	end
	if p.rodada ~= rodadaAtual() then
		novaRodada(player)
		p = progresso[player]
	end
	for i, missao in Missoes.daRodada(p.rodada) do
		if missao.exercicio == exercicio and p.feitas[i] < missao.alvo then
			p.feitas[i] += 1
			if p.feitas[i] == missao.alvo then
				local valor = pagarMissao(player, missao.recompensa)
				Economia.notificar(player, `Missão completa! +$ {Loja.formatar(valor)}`, Color3.fromRGB(110, 210, 110))
				Economia.contarDiaria(player, "missoes")
			end
		end
	end
	publicar(player)
end

-- ACESSÓRIOS: montados e medidos no corpo de agora por src/server/Acessorios.luau
-- veste a tanga (ajustada ao corpo de agora) e os acessórios equipados (de novo, do zero) no personagem de agora
function Economia.vestir(player: Player)
	local personagem = player.Character
	if personagem then
		local estilo = player:GetAttribute("Roupa")
		local ok, erro = pcall(Roupa.vestir, personagem, if typeof(estilo) == "string" then estilo else nil)
		if not ok then
			warn("[Roupa]", erro)
		end
	end
	local perfil = Dados.obter(player)
	if not personagem or not perfil then
		return
	end
	local usados = {}
	for _, id in perfil.equipados do
		if not perfil.ocultos[id] then -- escondido: continua equipado (bônus), só não aparece
			usados[id] = nivelDe(perfil, id)
		end
	end
	Acessorios.vestir(personagem, usados)
	if Economia.vestirVisuais then
		local ok, erro = pcall(Economia.vestirVisuais, player, personagem)
		if not ok then
			warn("[Visuais]", erro)
		end
	end
end

-- os músculos mudaram de tamanho: veste de novo quando o crescimento (animado) terminar, no máximo um por vez
local ajustando: { [Player]: boolean } = {}
function Economia.ajustar(player: Player)
	if ajustando[player] then
		return
	end
	ajustando[player] = true
	task.delay(MusculosConfig.TEMPO_CRESCER + 0.3, function()
		ajustando[player] = nil
		if player.Parent then
			Economia.vestir(player)
		end
	end)
end

local function dar(player: Player, id: string)
	local perfil = Dados.obter(player)
	if perfil and not perfil.itens[id] then
		perfil.itens[id] = true
		if id == "ClasseZeus" and Economia.mudarClasse then
			Economia.mudarClasse(player, "Zeus")
		end
		publicar(player)
		Dados.salvarEmBreve(player)
	end
end

-- O que a tela pede. Devolve (deu certo, mensagem).
acaoLoja.OnServerInvoke = function(player: Player, acao: unknown, id: unknown): (boolean, string)
	local perfil = Dados.obter(player)
	local item = if typeof(id) == "string" then Loja.POR_ID[id] else nil
	if not perfil or not item or typeof(acao) ~= "string" then
		return false, "Item inválido"
	end
	local acessorio = item.categoria == "Acessórios"
	if acessorio and (acao == "comprar" or acao == "evoluir") and not pertoDoMarquinho(player) then
		return false, "Acessórios só na loja do Marquinho"
	end
	if acao == "comprar" or acao == "evoluir" then
		local nivel = nivelDe(perfil, item.id)
		if acao == "comprar" and nivel > 0 then
			return false, "Você já tem"
		elseif acao == "evoluir" and (not acessorio or nivel == 0) then
			return false, "Compre primeiro"
		elseif nivel >= Loja.NIVEL_MAXIMO then
			return false, "Já está no nível máximo"
		end
		if not item.preco then
			return false, "Só com Robux"
		end
		local preco = Loja.precoNivel(item, nivel + 1)
		if perfil.dinheiro < preco then
			return false, `Faltam $ {Loja.formatar(preco - perfil.dinheiro)}`
		end
		perfil.dinheiro -= preco
		perfil.itens[item.id] = true
		if acessorio then
			perfil.niveis[item.id] = nivel + 1
		end
		if acao == "comprar" and item.lugar then
			perfil.equipados[item.lugar] = item.id
		end
		if item.lugar and perfil.equipados[item.lugar] == item.id then
			Economia.vestir(player) -- (comprou ou evoluiu: o visual do nível novo aparece na hora)
		end
		if item.id == "ClasseZeus" and Economia.mudarClasse then
			Economia.mudarClasse(player, "Zeus")
		end
		publicar(player)
		Dados.salvarEmBreve(player)
		if acao == "evoluir" then
			return true, `{item.nome} subiu para o nível {nivel + 1}!`
		end
		return true, `Comprou: {item.nome}`
	elseif acao == "usar" then
		-- a classe Zeus comprada: volta a ela quando quiser (depois de um reroll, por exemplo)
		if item.id ~= "ClasseZeus" or not perfil.itens[item.id] or not Economia.mudarClasse then
			return false, "Ação inválida"
		end
		if perfil.classe == "Zeus" then
			return false, "Você já é Zeus"
		end
		Economia.mudarClasse(player, "Zeus")
		Dados.salvarEmBreve(player)
		return true, "Você é Zeus de novo!"
	elseif acao == "robux" then
		if perfil.itens[item.id] then
			return false, "Você já tem"
		end
		if item.passe == 0 and RunService:IsStudio() then -- (teste: o mesmo caminho do passe comprado)
			dar(player, item.id)
			return true, `TESTE: {item.nome}`
		end
		if not item.passe or item.passe == 0 then
			return false, "Compra com Robux ainda não disponível"
		end
		MarketplaceService:PromptGamePassPurchase(player, item.passe)
		return true, ""
	elseif acao == "equipar" or acao == "tirar" then
		if not perfil.itens[item.id] or not item.lugar then
			return false, "Você não tem esse acessório"
		end
		perfil.equipados[item.lugar] = if acao == "equipar" then item.id else nil
		Economia.vestir(player)
		publicar(player)
		return true, ""
	elseif acao == "mostrar" or acao == "esconder" then
		-- só a aparência: equipado e escondido continua dando o bônus
		if not perfil.itens[item.id] or not item.lugar then
			return false, "Você não tem esse acessório"
		end
		perfil.ocultos[item.id] = if acao == "esconder" then true else nil
		Economia.vestir(player)
		publicar(player)
		return true, ""
	end
	return false, "Ação inválida"
end

-- compra de Game Pass terminou: entrega o item
MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passe: number, comprou: boolean)
	if not comprou then
		return
	end
	for _, item in Loja.ITENS do
		if item.passe == passe and Efeitos.comprouPasse(player, passe) then
			dar(player, item.id)
			Economia.notificar(player, `Comprou: {item.nome}`, item.cor)
		end
	end
end)

-- perfil carregado (main.server): publica, confere os Game Pass já comprados e começa as missões
function Economia.carregou(player: Player)
	novaRodada(player)
	for _, item in Loja.ITENS do
		if item.passe and item.passe ~= 0 then
			task.spawn(function()
				if Efeitos.comprouPasse(player, item.passe) then
					dar(player, item.id)
				end
			end)
		end
	end
	Economia.vestir(player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	progresso[player] = nil
	ajustando[player] = nil
end)

-- RECEPCIONISTA: atrás do balcão (ponto "LugarRecepcionista", src/server/Ambiente.luau). Visual de Roblox
-- clássico, só com itens gratuitos do próprio Roblox: corpo de blocos, cabeça "Woman Face" (cílios e batom),
-- cabelo loiro liso, blusa pastel com casaquinho e jeans. O prompt dela abre o tutorial e as missões diárias.
local VISUAL_RECEPCIONISTA = {
	Head = 10725626210, -- Woman Face - Head
	HairAccessory = "376526888", -- Cabelo Loiro Liso
	Shirt = 398634295, -- Top Estouro Estelar Pastel com Jaqueta Cinza
	Pants = 398634487, -- Jeans Você é Linda
}
local PELE_RECEPCIONISTA = Color3.fromRGB(245, 205, 170)
local IDLE_RECEPCIONISTA = "rbxassetid://2510197257" -- parada do pacote Rthro (do Roblox)
task.spawn(function()
	local lugar: BasePart?
	for _ = 1, 60 do
		local achado = Workspace:FindFirstChild("LugarRecepcionista", true)
		if achado and achado:IsA("BasePart") then
			lugar = achado
			break
		end
		task.wait(0.5)
	end
	if not lugar then
		warn("[Economia] sem lugar para a recepcionista")
		return
	end
	local visual = Instance.new("HumanoidDescription")
	for campo, valor in VISUAL_RECEPCIONISTA do
		(visual :: any)[campo] = valor
	end
	visual.HeadColor, visual.TorsoColor = PELE_RECEPCIONISTA, PELE_RECEPCIONISTA
	visual.LeftArmColor, visual.RightArmColor = PELE_RECEPCIONISTA, PELE_RECEPCIONISTA
	visual.LeftLegColor, visual.RightLegColor = PELE_RECEPCIONISTA, PELE_RECEPCIONISTA
	local ok, npc = pcall(Players.CreateHumanoidModelFromDescription, Players, visual, Enum.HumanoidRigType.R15)
	if not ok or not npc then
		warn("[Economia] recepcionista:", npc)
		return
	end
	npc.Name = "Recepcionista"
	local humanoid = npc:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = "Recepcionista"
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	local raiz = npc:FindFirstChild("HumanoidRootPart") :: BasePart
	raiz.Anchored = true
	npc:ScaleTo(1.2) -- o balcão é alto: do tamanho padrão (corpo de blocos) ela some atrás dele
	npc:PivotTo(lugar.CFrame * CFrame.new(0, humanoid.HipHeight + raiz.Size.Y / 2 - 0.5, 0))
	npc.Parent = lugar.Parent
	-- respirando parada (se a animação não carregar, ela só fica parada)
	local animador = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animador.Parent = humanoid
	local parada = Instance.new("Animation")
	parada.AnimationId = IDLE_RECEPCIONISTA
	local okAnim, faixa = pcall(animador.LoadAnimation, animador, parada)
	if okAnim and faixa then
		faixa.Looped = true
		faixa:Play()
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Conversar"
	prompt.ObjectText = "Recepcionista"
	prompt.KeyboardKeyCode = Enum.KeyCode.F -- o E é dos aparelhos
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = raiz
	prompt.Triggered:Connect(function(player: Player)
		if Economia.aoFalarRecepcao and Economia.aoFalarRecepcao(player) then
			return
		end
		Economia.abrirRecepcao(player) -- tutorial e missões diárias (a loja de acessórios é a do Marquinho)
	end)
end)

-- o balcão do Marquinho (src/server/Ambiente.luau, lojaMarquinho): o prompt abre a loja de acessórios
task.spawn(function()
	local lugar: Instance? = nil
	for _ = 1, 60 do
		lugar = Workspace:FindFirstChild("LugarMarquinho", true)
		if lugar then
			break
		end
		task.wait(0.5)
	end
	if not lugar or not lugar:IsA("BasePart") then
		warn("[Economia] sem o balcão do Marquinho")
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Ver equipamentos"
	prompt.ObjectText = "Marquinho"
	prompt.KeyboardKeyCode = Enum.KeyCode.F -- o E é dos aparelhos
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = lugar
	prompt.Triggered:Connect(function(player: Player)
		Economia.abrirMarquinho(player)
	end)
end)

-- troca de rodada: missões novas para todo mundo (mesmo sem treinar)
task.spawn(function()
	while true do
		task.wait(1)
		local rodada = rodadaAtual()
		for player, p in progresso do
			if p.rodada ~= rodada then
				novaRodada(player)
			end
		end
	end
end)

return Economia
