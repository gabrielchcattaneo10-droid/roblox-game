--!strict
-- Script principal do servidor: liga a academia, os dados e o treino.
-- Toda a lógica de treino roda AQUI no servidor (o jogador não consegue trapacear
-- mandando "ganhei 1000 de força", porque o cliente não envia nada disso).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local pasta = script.Parent :: Instance
require(pasta:WaitForChild("Idiomas")) -- antes de qualquer tela aparecer
-- o Corpo primeiro: ele tira o corpo antigo (StarterCharacter) antes de alguém nascer
local Corpo = require(pasta:WaitForChild("Corpo"))
local Academia = require(pasta:WaitForChild("Academia"))

-- Monta o mapa primeiro: mesmo que outra parte dê erro, a academia aparece.
local estacoes = Academia.construir()

-- OTIMIZAÇÃO do mapa (o motor já não desenha o que está fora da tela; aqui corta o custo do que está nela):
-- nada do mapa usa Touched, então ninguém precisa testar toque; peças pequenas não fazem sombra (ninguém nota a
-- sombra de um parafuso, e cada sombra custa em todas as telas).
do
	local mapa = Workspace:FindFirstChild("Academia")
	for _, obj in (if mapa then mapa:GetDescendants() else {}) do
		if obj:IsA("BasePart") then
			obj.CanTouch = false
			if obj.Size.Magnitude < 3 then
				obj.CastShadow = false
			end
		end
	end
end
-- a tela de carregamento (src/first/carregamento.client.luau) espera por isto: só fecha quando o cliente já
-- recebeu todas as MapaPecas (peças, luzes, efeitos) da academia
do
	local mapa = Workspace:FindFirstChild("Academia")
	-- Persistent: com StreamingEnabled o mapa inteiro vai para o cliente (não só o que está perto)
	if mapa and mapa:IsA("Model") then
		mapa.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end
	Workspace:SetAttribute("MapaPecas", if mapa then #mapa:GetDescendants() else 0)
end
Workspace:SetAttribute("MapaPronto", true)

local Dados = require(pasta:WaitForChild("Dados"))
local Barra = require(pasta:WaitForChild("Barra"))
local Pesos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pesos"))
local TemposBarra = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TemposBarra"))
local Halteres = require(pasta:WaitForChild("Halteres")) -- rack de halteres e banco ajustável (se liga sozinho)
local Economia = require(pasta:WaitForChild("Economia"))
local Efeitos = require(pasta:WaitForChild("Efeitos"))
local Musculos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Musculos"))
local MusculosConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MusculosConfig"))
local ClassesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Classes"))

local Entrega = require(pasta:WaitForChild("Entrega"))
local Tutorial = require(pasta:WaitForChild("Tutorial"))
local Visuais = require(pasta:WaitForChild("Visuais"))

local INTERVALO_MINIMO_REP = 0.6 -- segundos entre repetições
local DISTANCIA_MAXIMA = 12 -- studs até o aparelho

local ultimaRep: { [Player]: number } = {}
local contadorReps: { [Player]: number } = {}

-- Progresso de cada grupo muscular (0 a 1): a média do tamanho das cabeças de músculo dele.
local function progressos(perfil: Dados.Perfil): { [string]: number }
	local resultado = {}
	for _, grupo in MusculosConfig.GRUPOS do
		local soma = 0
		for _, musculo in grupo.musculos do
			soma += math.clamp(Musculos.tamanho(musculo, perfil.xp[musculo] or 0), 0, 1)
		end
		resultado[grupo.id] = soma / #grupo.musculos
	end
	return resultado
end

-- Mostra o progresso na tela (atributos do jogador) e faz os músculos crescerem. Se cresceram, os acessórios
-- são medidos de novo (Economia.ajustar), para não sumirem dentro dos músculos.
local somaAntes: { [Player]: number } = {}
local function atualizarCorpo(player: Player, instantaneo: boolean?)
	local perfil = Dados.obter(player)
	if not perfil then
		return
	end
	local soma = 0
	for id, valor in progressos(perfil) do
		local arredondado = math.floor(valor * 1000 + 0.5) / 1000
		soma += arredondado
		player:SetAttribute(MusculosConfig.atributo(id), arredondado)
		Corpo.AtualizarMusculo(player, id, valor, instantaneo)
	end
	if somaAntes[player] ~= soma then
		somaAntes[player] = soma
		Economia.ajustar(player)
	end
end

-- Copia o progresso para atributos do jogador (a tela lê daqui) e para o placar.
local function publicar(player: Player, perfil: Dados.Perfil)
	for _, musculo in Musculos.LISTA do
		player:SetAttribute(Musculos.atributo(musculo), perfil.xp[musculo] or 0)
	end
	local total = 0
	for _, musculo in Musculos.LISTA do
		total += Musculos.forca(perfil.xp[musculo] or 0)
	end
	local placar = player:FindFirstChild("leaderstats")
	if placar then
		local forca = placar:FindFirstChild("Força")
		if forca and forca:IsA("IntValue") then
			forca.Value = math.floor(total)
		end
	end
end

local function animarBarra(barra: BasePart)
	if barra:GetAttribute("Animando") then
		return
	end
	barra:SetAttribute("Animando", true)
	local inicio = barra.CFrame
	local tween = TweenService:Create(
		barra,
		TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, true),
		{ CFrame = inicio + Vector3.new(0, 1.2, 0) }
	)
	tween.Completed:Once(function()
		barra.CFrame = inicio
		barra:SetAttribute("Animando", nil)
	end)
	tween:Play()
end

-- ESTAMINA: cada repetição gasta mais quanto mais pesado é para ele. Sem estamina, ou com mais peso do que a
-- força aguenta, a repetição falha: ele tenta, não consegue e sai do aparelho. A esteira não dá força: recupera a
-- estamina e aumenta a estamina máxima (perfil.folego, salvo), até 100 + FOLEGO_LIMITE.
local ESTAMINA_BASE = 100
local ESTAMINA_CORRIDA = 3 -- recupera por passo contado na esteira
local FOLEGO_POR_PASSO = 0.2 -- estamina máxima a mais por passo (1 a cada 5 passos)
local FOLEGO_LIMITE = 400
local REGEN_BASE = 2 -- estamina por segundo descansando (sem repetir, no aparelho ou fora); acessórios somam
local DESCANSO = 2 -- segundos depois da última repetição para começar a recuperar
local estamina: { [Player]: number } = {}
local ultimoEsforco: { [Player]: number } = {}
local falhando: { [Player]: boolean } = {}

-- estamina máxima: base + fôlego da esteira + acessórios + classe
local function estaminaMax(player: Player): number
	local perfil = Dados.obter(player)
	local daClasse = ClassesConfig.bonusEstamina(if perfil then perfil.classe else nil)
	local total = ESTAMINA_BASE + math.floor(if perfil then perfil.folego else 0) + Economia.estamina(player) + daClasse
	return (if Economia.tem(player, "EstaminaDobro") then total * 2 else total) + Efeitos.bencao(player, "estamina")
end

local function mudarEstamina(player: Player, valor: number)
	local maximo = estaminaMax(player)
	local v = math.clamp(valor, 0, maximo)
	estamina[player] = v
	player:SetAttribute("Estamina", math.floor(v + 0.5))
	player:SetAttribute("EstaminaMax", maximo)
end

-- metade da força: 4,5; na força máxima: 12. A bênção de Hefesto e o impulso Vigor diminuem.
local function custoEstamina(player: Player, relacao: number): number
	local custo = (2 + 10 * math.clamp(relacao, 0, 1) ^ 2) * (1 - Efeitos.bencao(player, "eficiencia") / 100)
	return if Efeitos.impulso(player, "vigor") then custo / 2 else custo
end

local function falhar(player: Player, estacao: Academia.Estacao, texto: string)
	if falhando[player] then
		return
	end
	falhando[player] = true
	Economia.notificar(player, texto, Color3.fromRGB(230, 90, 70))
	-- a tela anima a tentativa (barra.client); depois ele sai do aparelho
	player:SetAttribute("Falhou", `{estacao.exercicio}:{os.clock()}`)
	task.delay(2.8, function()
		falhando[player] = nil
		if player.Parent then
			Barra.sairDe(player)
		end
	end)
end

-- Uma repetição que conta (aparelho ou rosca com os halteres na mão): gasta ou recupera estamina, soma força
-- nos músculos do exercício e avisa a tela e as missões. Devolve false se ele falhou (pesado demais ou sem
-- estamina).
local function contarRepeticao(player: Player, perfil: Dados.Perfil, personagem: Model, nome: string, dourado: boolean, aoFalhar: (string) -> ()): boolean
	-- sem regen de estamina enquanto treina: os DESCANSO segundos só começam a contar quando a animação da
	-- repetição termina (a mesma duração da tela: REPETICAO de TemposBarra x lentidão pelo peso, barra.client)
	local tempos = TemposBarra[nome]
	local d = personagem:GetAttribute("Dificuldade")
	local duracao = if tempos then tempos.REPETICAO * (Pesos.dificuldade(if typeof(d) == "number" then d else 0)) else 0.6
	ultimoEsforco[player] = os.clock() + duracao
	local exercicio = Musculos.EXERCICIOS[nome]
	if not exercicio then
		return false
	end
	-- cada exercício soma força nos músculos dele: proporcional ao peso e maior perto da falha (Musculos.ganho);
	-- a relação peso / força é a que o servidor marcou no personagem ao aplicar o peso (Barra.luau)
	local relacao = personagem:GetAttribute("Dificuldade")
	relacao = if typeof(relacao) == "number" then relacao else 0.5
	local folego = estamina[player] or estaminaMax(player)
	if nome == "Corrida" and relacao > 1 then
		aoFalhar("Rápido demais! Você perdeu o passo.")
		return false
	elseif nome == "Corrida" then
		local antes = perfil.folego
		perfil.folego = math.min(FOLEGO_LIMITE, perfil.folego + FOLEGO_POR_PASSO)
		mudarEstamina(player, folego + ESTAMINA_CORRIDA)
		Economia.aoRepetir(player, nome)
		contadorReps[player] = (contadorReps[player] or 0) + 1
		-- a tela mostra "+0.2 estamina máx." (0 quando já chegou no limite)
		player:SetAttribute("UltimaRep", `{nome}:{contadorReps[player]}:{math.floor((perfil.folego - antes) * 100 + 0.5) / 100}`)
		return true
	elseif relacao > 1 then
		aoFalhar("Pesado demais! Você não aguentou o peso.")
		return false
	elseif folego < custoEstamina(player, relacao) then
		mudarEstamina(player, 0)
		aoFalhar("Sem estamina! Descanse um pouco ou corra na esteira.")
		return false
	else
		mudarEstamina(player, folego - custoEstamina(player, relacao))
	end
	local ganhou = 0
	-- acessórios com força, o buff "Força em dobro" e o bônus da classe (src/shared/Classes.luau)
	local multiplicador = Economia.multiplicadorForca(player) * ClassesConfig.multiplicador(perfil.classe)
	-- bênção de Ares: mais força nos músculos abaixo da média dele (o tamanho continua saindo só da força)
	local ares, media = Efeitos.bencao(player, "atrasados"), 0
	if ares > 0 then
		for _, musculo in Musculos.LISTA do
			media += Musculos.forca(perfil.xp[musculo] or 0) / #Musculos.LISTA
		end
	end
	for musculo, peso in exercicio.pesos do
		local g = peso * Musculos.ganho(Musculos.forca(perfil.xp[musculo] or 0), relacao) * (if dourado then 2 else 1) * multiplicador
		if Musculos.forca(perfil.xp[musculo] or 0) < media then
			g *= 1 + ares / 100
		end
		perfil.xp[musculo] = (perfil.xp[musculo] or 0) + g
		ganhou += g
	end

	publicar(player, perfil)
	Economia.aoRepetir(player, nome)
	contadorReps[player] = (contadorReps[player] or 0) + 1
	player:SetAttribute("UltimaRep", `{nome}:{contadorReps[player]}:{math.floor(ganhou * 100 + 0.5) / 100}`)
	atualizarCorpo(player)
	return true
end

local function treinar(player: Player, estacao: Academia.Estacao)
	local perfil = Dados.obter(player)
	local exercicio = Musculos.EXERCICIOS[estacao.exercicio]
	if not perfil or not exercicio then
		return
	end
	-- Limite de velocidade
	local agora = os.clock()
	if falhando[player] or agora - (ultimaRep[player] or 0) < INTERVALO_MINIMO_REP then
		return
	end
	-- Precisa estar vivo e perto do aparelho
	local personagem = player.Character
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local ancora = estacao.prompt.Parent
	if not raiz or not raiz:IsA("BasePart") or not humanoid or humanoid.Health <= 0 or not ancora or not ancora:IsA("BasePart") then
		return
	end
	if (raiz.Position - ancora.Position).Magnitude > DISTANCIA_MAXIMA then
		return
	end
	-- o supino de ouro só para quem comprou (Loja: dinheiro ou Robux); o ganho de força nele é dobrado
	local dourado = ancora.Parent ~= nil and ancora.Parent.Name == "SupinoDourado"
	if dourado and not Economia.tem(player, "SupinoOuro") then
		Economia.notificar(player, "O supino de ouro é da loja", Color3.fromRGB(240, 196, 70))
		Economia.abrirLoja(player, "Buffs")
		return
	end
	-- supino, agachamento e rosca: a primeira vez se posiciona e tira a barra; depois cada E/clique é uma repetição
	if estacao.apoio and not Barra.usar(player, estacao) then
		return
	end
	ultimaRep[player] = agora

	if not contarRepeticao(player, perfil, personagem, estacao.exercicio, dourado, function(texto: string)
		falhar(player, estacao, texto)
	end) then
		return
	end
	if not estacao.apoio then
		animarBarra(estacao.barra) -- nos pesos livres a barra anda junto com o corpo (barra.client)
	end
end

-- rosca direta com os halteres na mão, em qualquer lugar (src/server/Halteres.luau já conferiu e marcou a
-- Dificuldade); sem estamina só avisa (não há aparelho para sair)
Halteres.aoRosca = function(player: Player)
	local perfil = Dados.obter(player)
	local personagem = player.Character
	if not perfil or not personagem or falhando[player] then
		return
	end
	contarRepeticao(player, perfil, personagem, "RoscaDireta", false, function(texto: string)
		Economia.notificar(player, texto, Color3.fromRGB(230, 90, 70))
	end)
end

-- Liga os aparelhos (nos pesos livres o clique do mouse também é uma repetição)
Barra.aoRepetir = treinar
-- nas estações do Complexo dos Heróis o E abre a escolha da versão (src/server/Familias.luau)
local escolher = require(pasta:WaitForChild("Familias")).ligar(estacoes, treinar)
for _, estacao in estacoes do
	estacao.prompt.Triggered:Connect(function(player: Player)
		if not escolher(player, estacao) then
			treinar(player, estacao)
		end
	end)
end

-- A tela de carregamento espera "CorpoPronto" no personagem: avatar vestido, músculos criados E o progresso salvo
-- já aplicado (os dados podem chegar antes ou depois do personagem, por isso é chamado nos dois lugares)
local function marcarCorpoPronto(player: Player)
	local personagem = player.Character
	if personagem and personagem:GetAttribute("Preparado") and Dados.obter(player) then
		personagem:SetAttribute("CorpoPronto", true)
	end
end

-- Quando o personagem nasce (e quando renasce): avatar padrão e músculos no tamanho de agora
local function prepararPersonagem(player: Player, personagem: Model)
	local ok, erro = pcall(Corpo.preparar, player, personagem)
	if not ok then
		warn("[Corpo] erro ao preparar o personagem:", erro)
	end
	if player.Character == personagem then
		atualizarCorpo(player, true)
		-- shortcut: os acessórios pegam o tamanho do corpo ao nascer; se ele crescer muito durante a vida, ficam
		-- um pouco justos até renascer (refazer a cada repetição seria caro)
		Economia.vestir(player)
		Halteres.ajustarVelocidade(player) -- (bênção de Hermes)
		Economia.ajustar(player) -- e de novo depois que o corpo terminar de crescer para o tamanho dele
		personagem:SetAttribute("Preparado", true)
		marcarCorpoPronto(player)
	end
end

local function aoEntrar(player: Player)
	local placar = Instance.new("Folder")
	placar.Name = "leaderstats"
	local forca = Instance.new("IntValue")
	forca.Name = "Força"
	forca.Parent = placar
	placar.Parent = player

	player.CharacterAdded:Connect(function(personagem: Model)
		prepararPersonagem(player, personagem)
	end)
	if player.Character then
		-- (nasceu antes de o mapa existir, no meio do nada: vai para a entrada)
		local entrada = Workspace:FindFirstChild("Entrada", true)
		if entrada and entrada:IsA("BasePart") then
			player.Character:PivotTo(entrada.CFrame + Vector3.yAxis * 4)
		end
		task.spawn(prepararPersonagem, player, player.Character)
	end
end

Players.PlayerAdded:Connect(aoEntrar)
for _, player in Players:GetPlayers() do
	task.spawn(aoEntrar, player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	ultimaRep[player] = nil
	contadorReps[player] = nil
	estamina[player] = nil
	ultimoEsforco[player] = nil
	falhando[player] = nil
	somaAntes[player] = nil
end)

Dados.aoCarregar(function(player: Player, perfil: Dados.Perfil)
	publicar(player, perfil)
	atualizarCorpo(player, true)
	Visuais.vestir(player)
	Economia.carregou(player)
	Entrega.trocarSobras(player)
	Entrega.publicar(player)
	Tutorial.carregou(player)
	Halteres.ajustarVelocidade(player)
	mudarEstamina(player, estaminaMax(player))
	marcarCorpoPronto(player)
end)

Dados.iniciar()
require(pasta:WaitForChild("Ranking")).iniciar() -- pergaminho dos mais fortes no vestíbulo
require(pasta:WaitForChild("Recordes")).iniciar() -- recordes e temporadas (Hall da Fama)
require(pasta:WaitForChild("Competicoes")).iniciar() -- as quatro provas: arenas e provas individuais
require(pasta:WaitForChild("Oficial")).iniciar() -- o calendário das competições oficiais
require(pasta:WaitForChild("Evento")).iniciar() -- evento "Espada na Areia" no coliseu
require(pasta:WaitForChild("Classes")).iniciar() -- classes sorteadas no reroll (bônus de força e estamina, aura)
require(pasta:WaitForChild("Compras")).iniciar() -- loja de Robux: recibos, passes e o que cada um pode comprar
require(pasta:WaitForChild("Bencaos"))
require(pasta:WaitForChild("Impulsos"))
require(pasta:WaitForChild("Presentes"))
require(pasta:WaitForChild("Codigos"))
Tutorial.iniciar()
-- painel de desenvolvedor (F7, só UserIds autorizados; o servidor valida tudo): usa os mesmos caminhos do treino
require(pasta:WaitForChild("Dev")).iniciar(function(player: Player)
	local perfil = Dados.obter(player)
	if perfil then
		publicar(player, perfil)
		atualizarCorpo(player)
		mudarEstamina(player, estaminaMax(player))
	end
end)

-- faces no mesmo plano piscam: com tudo montado, afasta uma da outra, aos poucos (src/server/Sobreposicao.luau)
task.delay(3, function()
	local inicio = os.clock()
	local quantas, sobrou, maior = require(pasta:WaitForChild("Sobreposicao")).corrigir(Workspace)
	print(`[mapa] {quantas} peças sobrepostas ajustadas em {math.floor(os.clock() - inicio)} s; {sobrou} pares restantes, maior mudança {maior}`)
end)

-- REGEN DE ESTAMINA: sem fazer repetição há DESCANSO segundos (mesmo parado no aparelho), recupera aos poucos;
-- a próxima repetição para a recuperação e desconta normalmente
-- (REGEN_BASE + pontos dos acessórios equipados, ver "regen" em src/shared/Loja.luau)
task.spawn(function()
	local PASSO = 0.5
	while true do
		task.wait(PASSO)
		for player, atual in estamina do
			local perfil = Dados.obter(player)
			local _, regenClasse = ClassesConfig.bonusEstamina(if perfil then perfil.classe else nil)
			local regen = REGEN_BASE + Economia.regen(player) + regenClasse
			if player:GetAttribute("EstaminaRegen") ~= regen then
				player:SetAttribute("EstaminaRegen", regen)
			end
			-- o máximo mudou (equipou, trocou de classe): a tela vê na hora e a estamina não passa do máximo
			if player:GetAttribute("EstaminaMax") ~= estaminaMax(player) then
				mudarEstamina(player, atual)
				atual = estamina[player] or atual
			end
			local descansando = os.clock() - (ultimoEsforco[player] or 0) >= DESCANSO
			if descansando and atual < estaminaMax(player) then
				mudarEstamina(player, atual + regen * PASSO)
			end
		end
	end
end)
