--!strict
-- EVENTO "ESPADA NA AREIA" (servidor: só aqui se conta ponto e se dá prêmio). Horários, tempos e prêmios em
-- src/shared/Evento.luau; o coliseu em src/server/Coliseu.luau.
-- Fases (atributo EventoFase do Workspace; EventoAte = hora do servidor em que a fase acaba):
--   inscricao  quem pede "entrar" vai para a arena (fica andando na areia esperando)
--   preparar   cada um ganha uma espada cravada na areia e fica parado na frente dela (contagem)
--   jogo       cada "puxar" soma o puxão do jogador (pela força) na espada; a 100% ela sai: +1 ponto
--   resultado  pódio e prêmios; no fim todos voltam para onde estavam na academia
--   fechado    esperando o próximo horário
-- Atributos do jogador que a tela lê: NoEvento, EventoPontos, EventoProgresso (0-100), EventoLugar (Vector3
-- do pé da espada, só na partida).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Evento"))
local Coliseu = require(script.Parent:WaitForChild("Coliseu"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Economia = require(script.Parent:WaitForChild("Economia"))
local Ranking = require(script.Parent:WaitForChild("Ranking"))
local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Recordes = require(script.Parent:WaitForChild("Recordes"))

local Evento = {}

local acao = Instance.new("RemoteEvent") -- cliente -> servidor: "entrar", "sair", "puxar"
acao.Name = "EventoAcao"
acao.Parent = ReplicatedStorage
local resultado = Instance.new("RemoteEvent") -- servidor -> participantes: o pódio
resultado.Name = "EventoResultado"
resultado.Parent = ReplicatedStorage

type Participante = {
	volta: CFrame, -- onde estava na academia
	pontos: number,
	progresso: number,
	puxao: number,
	ultimoPonto: number, -- desempate: quem chegou antes no placar
	janela: number, -- segundo atual do limite de cliques
	cliques: number,
	ultimoClique: number, -- os.clock(): parado muito tempo, a espada afunda
	bloqueadoAte: number, -- os.clock() até quando a espada está no ar (vitória): o clique não conta
	lugar: number?,
	conexao: RBXScriptConnection?,
}
local participantes: { [Player]: Participante } = {}
local fase = "fechado"
local espadas: Folder? = nil
local coliseu: Model? = nil
local rng = Random.new()

local function raizDe(player: Player): BasePart?
	local personagem = player.Character
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
	return if raiz and raiz:IsA("BasePart") then raiz else nil
end

-- leva o personagem até o lugar (carregando o lugar antes, por causa do StreamingEnabled)
local function levar(player: Player, cf: CFrame)
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 5)
	end)
	local personagem = player.Character
	if personagem then
		personagem:PivotTo(cf)
	end
end

-- o pé da espada do jogador e onde ele fica (raiz a 3 do chão, de frente para a espada)
local function lugarDe(p: Participante): (Vector3?, CFrame?)
	local total = Workspace:GetAttribute("EventoTotal")
	if not p.lugar or typeof(total) ~= "number" then
		return nil, nil
	end
	local pe, onde = Coliseu.lugar(p.lugar, total)
	return pe, CFrame.lookAt(onde + Vector3.new(0, 3, 0), Vector3.new(pe.X, onde.Y + 3, pe.Z))
end

-- põe o jogador parado na frente da espada dele
local function posicionar(player: Player, p: Participante)
	local pe, cf = lugarDe(p)
	if not pe or not cf then
		return
	end
	local raiz = raizDe(player)
	if not raiz then
		return
	end
	raiz.Anchored = false
	levar(player, cf)
	-- a raiz na altura certa para o tamanho do corpo (pés na areia)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local altura = humanoid.HipHeight + raiz.Size.Y / 2
		raiz.CFrame = cf + Vector3.new(0, altura - 3 + 0.02, 0)
	end
	raiz.Anchored = true
	-- parado de verdade: sem andar, pular nem girar (senão a animação de andar aparece puxando a espada)
	if humanoid then
		if humanoid:GetAttribute("EventoVelocidade") == nil then
			humanoid:SetAttribute("EventoVelocidade", humanoid.WalkSpeed)
			humanoid:SetAttribute("EventoPulo", humanoid.JumpHeight)
			humanoid:SetAttribute("EventoPuloForca", humanoid.JumpPower)
		end
		humanoid.WalkSpeed = 0
		humanoid.JumpHeight = 0
		humanoid.JumpPower = 0
		humanoid.AutoRotate = false
	end
	player:SetAttribute("EventoLugar", pe)
end

local function soltar(player: Player)
	local raiz = raizDe(player)
	if raiz then
		raiz.Anchored = false
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid:GetAttribute("EventoVelocidade") ~= nil then
		humanoid.WalkSpeed = humanoid:GetAttribute("EventoVelocidade") :: number
		humanoid.JumpHeight = humanoid:GetAttribute("EventoPulo") :: number
		humanoid.JumpPower = humanoid:GetAttribute("EventoPuloForca") :: number
		humanoid.AutoRotate = true
		humanoid:SetAttribute("EventoVelocidade", nil)
		humanoid:SetAttribute("EventoPulo", nil)
		humanoid:SetAttribute("EventoPuloForca", nil)
	end
	player:SetAttribute("EventoLugar", nil)
end

local function limpar(player: Player)
	local p = participantes[player]
	if p and p.conexao then
		p.conexao:Disconnect()
	end
	participantes[player] = nil
	for _, nome in { "NoEvento", "EventoPontos", "EventoProgresso", "EventoLugar" } do
		player:SetAttribute(nome, nil)
	end
	local pasta = espadas
	local espada = pasta and pasta:FindFirstChild(tostring(player.UserId))
	if espada then
		espada:Destroy()
	end
end

-- devolve o jogador para a academia (onde estava antes de entrar)
local function devolver(player: Player)
	local p = participantes[player]
	if not p then
		return
	end
	local volta = p.volta
	soltar(player)
	limpar(player)
	local raiz = raizDe(player)
	if raiz and (raiz.Position - Coliseu.CENTRO).Magnitude < 250 then
		levar(player, volta)
	end
end

---------------------------------------------------------------------------------------------------------------
-- A espada lendária cravada num monte de areia rachado, com pedras em volta. "Espada" é o que a animação mexe
-- (cada tela leva a guarda para as mãos do jogador); "Guarda" é o ponto onde as mãos seguram.
local ACO = Color3.fromRGB(214, 218, 226)
local OURO = Pecas.CORES.ouro
local RUBI = Color3.fromRGB(200, 24, 36)
local function criarEspada(pai: Instance, player: Player, pe: Vector3, frente: Vector3)
	local m = Instance.new("Model")
	m.Name = tostring(player.UserId)
	local base = CFrame.lookAt(pe, pe + frente)
	local function parte(nome: string, tamanho: Vector3, cf: CFrame, cor: Color3, material: Enum.Material, dono: Instance, forma: Enum.PartType?): Part
		local p = Pecas.enfeite({ Name = nome, Size = tamanho, CFrame = cf, Color = cor, Material = material }, dono)
		if forma then
			p.Shape = forma
		end
		return p
	end
	-- monte de areia rachado, pedras e rachaduras
	parte("Monte", Vector3.new(0.6, 3.4, 3.4), base * CFrame.new(0, 0.02, 0) * Pecas.VERTICAL, Color3.fromRGB(206, 172, 120), Enum.Material.Sand, m, Enum.PartType.Cylinder)
	parte("MonteTopo", Vector3.new(0.7, 1.9, 1.9), base * CFrame.new(0, 0.1, 0) * Pecas.VERTICAL, Color3.fromRGB(190, 156, 106), Enum.Material.Sand, m, Enum.PartType.Cylinder)
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2 + 0.3
		parte("Pedra", Vector3.new(0.8, 0.5, 0.65), base * CFrame.new(math.cos(a) * 1.55, 0.22, math.sin(a) * 1.55) * CFrame.Angles(0.3, a, 0.2),
			if k % 2 == 0 then Color3.fromRGB(130, 120, 108) else Color3.fromRGB(112, 104, 94), Enum.Material.Slate, m)
		parte("Racha", Vector3.new(0.08, 0.06, 1.1), base * CFrame.Angles(0, a + 0.5, 0) * CFrame.new(0, 0.46, 0.75), Color3.fromRGB(110, 86, 56), Enum.Material.Sand, m)
	end
	local espada = Instance.new("Model")
	espada.Name = "Espada"
	local g = base * CFrame.new(0, 2.2, 0) -- a guarda; a lâmina desce até bem dentro da areia
	-- lâmina: aço, o sulco do meio, os dois fios e a ponta
	local lamina = parte("Lamina", Vector3.new(0.55, 4.4, 0.1), g * CFrame.new(0, -2.45, 0), ACO, Enum.Material.Metal, espada)
	parte("Sulco", Vector3.new(0.14, 3.4, 0.12), g * CFrame.new(0, -2.1, 0), Color3.fromRGB(150, 156, 170), Enum.Material.Metal, espada)
	for _, lado in { -1, 1 } do
		parte("Fio", Vector3.new(0.06, 4.2, 0.07), g * CFrame.new(lado * 0.27, -2.4, 0), Color3.fromRGB(245, 246, 250), Enum.Material.Metal, espada)
	end
	parte("Ponta", Vector3.new(0.39, 0.39, 0.1), g * CFrame.new(0, -4.65, 0) * CFrame.Angles(0, 0, math.pi / 4), ACO, Enum.Material.Metal, espada)
	parte("Ricasso", Vector3.new(0.62, 0.34, 0.16), g * CFrame.new(0, -0.36, 0), Color3.fromRGB(120, 124, 136), Enum.Material.Metal, espada)
	-- guarda de ouro com os braços curvados para cima, bolas nas pontas e um rubi dos dois lados
	local guarda = parte("Guarda", Vector3.new(0.55, 0.36, 0.3), g, OURO, Enum.Material.Metal, espada)
	for _, lado in { -1, 1 } do
		parte("BracoGuarda", Vector3.new(0.8, 0.18, 0.2), g * CFrame.new(lado * 0.6, 0.06, 0) * CFrame.Angles(0, 0, lado * math.rad(14)), OURO, Enum.Material.Metal, espada)
		parte("PontaGuarda", Vector3.one * 0.28, g * CFrame.new(lado * 1.0, 0.18, 0), OURO, Enum.Material.Metal, espada, Enum.PartType.Ball)
		parte("Rubi", Vector3.new(0.22, 0.22, 0.22), g * CFrame.new(0, 0, lado * 0.14), RUBI, Enum.Material.Neon, espada, Enum.PartType.Ball)
	end
	-- cabo de couro com anéis de ouro e o pomo
	parte("Cabo", Vector3.new(1.0, 0.24, 0.24), g * CFrame.new(0, 0.68, 0) * Pecas.VERTICAL, Color3.fromRGB(70, 40, 24), Enum.Material.Leather, espada, Enum.PartType.Cylinder)
	for _, y in { 0.3, 0.55, 0.8, 1.05 } do
		parte("Anel", Vector3.new(0.06, 0.28, 0.28), g * CFrame.new(0, y, 0) * Pecas.VERTICAL, OURO, Enum.Material.Metal, espada, Enum.PartType.Cylinder)
	end
	parte("Pomo", Vector3.one * 0.4, g * CFrame.new(0, 1.32, 0), OURO, Enum.Material.Metal, espada, Enum.PartType.Ball)
	parte("RubiPomo", Vector3.one * 0.18, g * CFrame.new(0, 1.32, -0.16), RUBI, Enum.Material.Neon, espada, Enum.PartType.Ball)
	local brilho = Instance.new("PointLight")
	brilho.Color = Color3.fromRGB(255, 200, 120)
	brilho.Range = 7
	brilho.Brightness = 0.8
	brilho.Parent = guarda
	espada.PrimaryPart = lamina
	espada.Parent = m
	m.Parent = pai
end

---------------------------------------------------------------------------------------------------------------
local function definirFase(nova: string, ate: number)
	fase = nova
	Workspace:SetAttribute("EventoFase", nova)
	Workspace:SetAttribute("EventoAte", ate)
end

local function comecarPartida()
	local lista = {}
	for player in participantes do
		table.insert(lista, player)
	end
	Workspace:SetAttribute("EventoTotal", #lista)
	local pasta = Instance.new("Folder")
	pasta.Name = "Espadas"
	pasta.Parent = coliseu
	espadas = pasta
	for k, player in lista do
		local p = participantes[player]
		p.lugar = k
		local pe = Coliseu.lugar(k, #lista)
		criarEspada(pasta, player, pe, (Coliseu.CENTRO - pe) * Vector3.new(1, 0, 1))
		posicionar(player, p)
		-- a força vale a da hora que começou
		local perfil = Dados.obter(player)
		p.puxao = Config.puxao(if perfil then Ranking.forcaTotal(perfil.xp) else 0)
	end
end

local function premiar()
	local lista = {}
	for player, p in participantes do
		table.insert(lista, { player = player, p = p })
	end
	table.sort(lista, function(a, b)
		if a.p.pontos ~= b.p.pontos then
			return a.p.pontos > b.p.pontos
		end
		return a.p.ultimoPonto < b.p.ultimoPonto
	end)
	local podio = {}
	for k, item in lista do
		local premio = if item.p.pontos > 0 then (Config.PREMIOS[k] or Config.PARTICIPACAO) else 0
		if premio > 0 then
			Economia.darDinheiro(item.player, premio)
		end
		-- missões diárias do evento (src/shared/Missoes.luau): só conta quem pontuou
		if item.p.pontos > 0 then
			Economia.contarDiaria(item.player, "participarEvento")
			if k <= 3 then
				Economia.contarDiaria(item.player, "podioEvento")
			end
			if k == 1 then
				Economia.contarDiaria(item.player, "vencerEvento")
				if #lista >= 2 then -- vitória no Coliseu só conta com adversário
					Recordes.somar(item.player, "Coliseu", 1)
					Recordes.contar(item.player, "vitoriaColiseu")
				end
			end
		end
		table.insert(podio, { nome = item.player.DisplayName, pontos = item.p.pontos, premio = premio, id = item.player.UserId })
		soltar(item.player)
	end
	for _, item in lista do
		resultado:FireClient(item.player, podio)
	end
end

local function encerrar()
	for player in participantes do
		devolver(player)
	end
	local pasta = espadas
	if pasta then
		pasta:Destroy()
	end
	espadas = nil
	Workspace:SetAttribute("EventoTotal", nil)
end

-- a fase certa para a hora "agora" (igual em todos os servidores)
local function faseDoRelogio(agora: number, inicio: number): (string, number)
	local t = agora - inicio
	local fim = inicio + Config.INSCRICAO
	if t < Config.INSCRICAO then
		return "inscricao", fim
	end
	fim += Config.PREPARAR
	if t < Config.INSCRICAO + Config.PREPARAR then
		return "preparar", fim
	end
	fim += Config.DURACAO
	if t < Config.INSCRICAO + Config.PREPARAR + Config.DURACAO then
		return "jogo", fim
	end
	fim += Config.RESULTADO
	if t < Config.INSCRICAO + Config.PREPARAR + Config.DURACAO + Config.RESULTADO then
		return "resultado", fim
	end
	return "fechado", inicio + Config.CICLO
end

-- parado, a espada volta a afundar aos poucos
local function cansar(dt: number)
	local agora = os.clock()
	for player, p in participantes do
		if p.progresso > 0 and agora - p.ultimoClique > Config.PARADO and agora >= p.bloqueadoAte then
			p.progresso = math.max(0, p.progresso - Config.CANSACO * dt)
			player:SetAttribute("EventoProgresso", math.floor(p.progresso))
		end
	end
end

local function passo()
	local agora = Workspace:GetServerTimeNow()
	local inicio = Config.inicio(agora)
	-- no Studio dá para testar sem esperar: Workspace.EventoTesteInicio = hora do servidor do início
	local teste = Workspace:GetAttribute("EventoTesteInicio")
	if RunService:IsStudio() and typeof(teste) == "number" and agora - teste < Config.CICLO then
		inicio = teste
	end
	local nova, ate = faseDoRelogio(agora, inicio)
	-- sem ninguém inscrito, pula direto para o fim
	if nova ~= "inscricao" and nova ~= "fechado" and fase ~= nova and next(participantes) == nil and fase ~= "preparar" and fase ~= "jogo" then
		nova, ate = "fechado", inicio + Config.CICLO
	end
	if nova == fase then
		if Workspace:GetAttribute("EventoAte") ~= ate then
			Workspace:SetAttribute("EventoAte", ate)
		end
		return
	end
	local anterior = fase
	definirFase(nova, ate)
	if nova == "preparar" then
		comecarPartida()
	elseif nova == "resultado" then
		premiar()
	elseif nova == "fechado" or nova == "inscricao" then
		if anterior ~= "fechado" then
			encerrar()
		end
	end
end

---------------------------------------------------------------------------------------------------------------
local function entrar(player: Player)
	if fase ~= "inscricao" then
		Economia.notificar(player, "O evento não está aberto agora")
		return
	end
	if participantes[player] or not Dados.obter(player) then
		return
	end
	local personagem = player.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local raiz = raizDe(player)
	if not personagem or not humanoid or humanoid.Health <= 0 or not raiz then
		return
	end
	if player:GetAttribute("Competindo") then
		Economia.notificar(player, "Termine a prova primeiro", Color3.fromRGB(255, 120, 90))
		return
	end
	if personagem:GetAttribute("Exercicio") or personagem:GetAttribute("Aparelho") or raiz.Anchored then
		Economia.notificar(player, "Saia do aparelho primeiro", Color3.fromRGB(255, 120, 90))
		return
	end
	if humanoid.SeatPart then
		humanoid.Sit = false
	end
	local p: Participante = {
		volta = raiz.CFrame,
		pontos = 0,
		progresso = 0,
		puxao = Config.PUXAO_BASE,
		ultimoPonto = math.huge,
		janela = 0,
		cliques = 0,
		ultimoClique = 0,
		bloqueadoAte = 0,
	}
	participantes[player] = p
	player:SetAttribute("NoEvento", true)
	player:SetAttribute("EventoPontos", 0)
	player:SetAttribute("EventoProgresso", 0)
	-- se morrer ou resetar no coliseu, volta para o lugar dele
	p.conexao = player.CharacterAdded:Connect(function(novo: Model)
		novo:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.2)
		if participantes[player] ~= p then
			return
		end
		if fase == "preparar" or fase == "jogo" then
			posicionar(player, p)
		elseif fase == "inscricao" then
			levar(player, CFrame.new(Coliseu.chegada(rng)))
		end
	end)
	levar(player, CFrame.new(Coliseu.chegada(rng)))
end

local function puxar(player: Player)
	local p = participantes[player]
	if fase ~= "jogo" or not p or not p.lugar then
		return
	end
	-- limite de cliques por segundo (auto-clicker não passa disso)
	local segundo = math.floor(os.clock())
	if segundo ~= p.janela then
		p.janela, p.cliques = segundo, 0
	end
	p.cliques += 1
	if p.cliques > Config.CLIQUES_POR_SEGUNDO or os.clock() < p.bloqueadoAte then
		return
	end
	p.ultimoClique = os.clock()
	p.progresso += p.puxao
	if p.progresso >= 100 then
		p.progresso = 0
		p.pontos += 1
		p.ultimoPonto = os.clock()
		p.bloqueadoAte = os.clock() + Config.TEMPO_VITORIA
		player:SetAttribute("EventoPontos", p.pontos)
	end
	player:SetAttribute("EventoProgresso", math.floor(p.progresso))
end

function Evento.iniciar()
	coliseu = Coliseu.construir()
	-- a tela de carregamento do coliseu (src/client/evento.client.luau) espera chegarem estas peças
	Workspace:SetAttribute("ColiseuPecas", #(coliseu :: Model):GetDescendants())
	definirFase("fechado", 0)
	acao.OnServerEvent:Connect(function(player: Player, qual: unknown)
		if qual == "puxar" then
			puxar(player)
		elseif qual == "entrar" then
			entrar(player)
		elseif qual == "sair" and fase == "inscricao" then
			devolver(player)
		elseif qual == "testar" and RunService:IsStudio() then
			-- botão de teste (só existe no Studio): abre a entrada agora, faltando 10 s, e já põe o jogador dentro
			Workspace:SetAttribute("EventoTesteInicio", Workspace:GetServerTimeNow() - (Config.INSCRICAO - 10))
			passo()
			entrar(player)
		end
	end)
	Players.PlayerRemoving:Connect(limpar)
	task.spawn(function()
		while true do
			local ok, erro = pcall(passo)
			if not ok then
				warn("[Evento]", erro)
			end
			if fase == "jogo" then
				cansar(0.2)
			end
			task.wait(0.2)
		end
	end)
end

return Evento
