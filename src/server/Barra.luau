--!strict
-- EXERCÍCIOS COM PESO LIVRE (supino, agachamento e rosca): o primeiro E põe o jogador no lugar (deitado no
-- banco, em pé embaixo da barra ou em pé na frente da prateleira dos halteres), as duas mãos seguram a barra parada no suporte e tiram a barra; depois cada
-- clique (ou E) é uma repetição. A animação roda em cada tela (src/client/barra.client.luau) e os tempos
-- ficam em src/shared/TemposBarra.luau. Aqui o servidor cuida de quem está no aparelho, conta as
-- repetições e tira o jogador de lá.
--
-- Supino (técnica): deitar com os olhos embaixo da barra, pés no chão, pegada um pouco mais aberta que os
-- ombros; tirar a barra e levar até em cima dos ombros; descer até tocar o meio do peito com os cotovelos
-- abertos uns 45-70 graus; empurrar até esticar os braços.
-- Agachamento (técnica): entrar embaixo da barra de frente para o suporte, barra em cima do trapézio,
-- mãos um pouco mais abertas que os ombros; levantar a barra dos ganchos e dar uns passos para trás;
-- descer jogando o quadril para trás, joelhos na direção dos pés, até a coxa ficar paralela ao chão; subir.
-- Roscas (em pé com halteres ou com barra, sentada com halteres, Scott com o braço apoiado na almofada).
-- Rosca com halteres (técnica): pegar um halter em cada mão, braços esticados ao lado do corpo com as palmas
-- para a frente; subir os halteres dobrando só o cotovelo (ele fica parado do lado do tronco) e descer devagar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TemposBarra = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TemposBarra"))
local Pesos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Pesos"))
local Estagios = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Estagios"))
local Academia = require(script.Parent:WaitForChild("Academia"))
local Dados = require(script.Parent:WaitForChild("Dados"))

local Barra = {}

-- main.server liga aqui o treino de verdade (XP, pump): chamado no clique de repetição
Barra.aoRepetir = nil :: ((player: Player, estacao: any) -> ())?

local TEMPO_PARADO = 25 -- segundos sem repetição: sai sozinho do aparelho
local RAIZ_DEPOIS_DO_SUPORTE = 1.76 -- supino: da barra no suporte até a raiz, na direção dos pés (olhos embaixo da barra)
local MEIA_ESPESSURA = 0.42 -- metade da grossura do tronco (costas até o meio), escala 1
local BARRA_NA_FRENTE = 0.65 -- desenvolvimento com barra: a barra fica na frente do peito, em cima das clavículas
local BARRA_ATRAS_DOS_OMBROS = 0.5 -- agachamento: a barra fica nas costas, atrás da linha dos ombros
local LONGE_DA_PRATELEIRA = 1.8 -- rosca: dos halteres na prateleira até a raiz (alcança com o braço quase esticado)

type Uso = {
	player: Player,
	estacao: any,
	solda: WeldConstraint,
	ultima: number, -- último sinal de vida (entrou ou repetiu): parado demais, sai sozinho
	entrouEm: number,
	ultimaRep: number,
	promptLigado: boolean, -- como o prompt do aparelho estava (fica desligado enquanto ele treina)
	kg: number?, -- peso escolhido (src/shared/Pesos.luau)
	lento: number, -- quanto a repetição demora mais com esse peso (1 = normal)
	lentoRep: number, -- o "lento" da repetição em andamento (trocar o peso no meio só vale para a próxima)
	mudouPeso: number,
}
local usos: { [BasePart]: Uso } = {} -- por apoio (banco ou plataforma)
local apoioDe: { [Player]: BasePart } = {}
local escolhas: { [Player]: { [string]: number } } = {} -- último peso de cada exercício (até sair do jogo)
local escolhasAnilhas: { [Player]: { [string]: { number } } } = {} -- anilhas de um lado, nas barras

local evento = Instance.new("RemoteEvent")
evento.Name = "SairDoAparelho"
evento.Parent = ReplicatedStorage

local eventoAviso = Instance.new("RemoteEvent")
eventoAviso.Name = "Aviso"
eventoAviso.Parent = ReplicatedStorage

-- botões - e + do painel de peso (barra.client)
local eventoPeso = Instance.new("RemoteEvent")
eventoPeso.Name = "MudarPeso"
eventoPeso.Parent = ReplicatedStorage

-- painel de anilhas das barras (barra.client): "por" uma anilha de cada lado, "tirar" a última, "limpar"
local eventoAnilhas = Instance.new("RemoteEvent")
eventoAnilhas.Name = "Anilhas"
eventoAnilhas.Parent = ReplicatedStorage

-- clique do mouse (ou toque na tela) enquanto está no aparelho = uma repetição
local eventoRep = Instance.new("RemoteEvent")
eventoRep.Name = "RepeticaoBarra"
eventoRep.Parent = ReplicatedStorage

-- chão embaixo de um ponto (sem contar o personagem nem a barra)
local function chaoEmbaixo(ponto: Vector3, ignorar: { Instance }): number?
	local filtro = RaycastParams.new()
	filtro.FilterType = Enum.RaycastFilterType.Exclude
	filtro.FilterDescendantsInstances = ignorar
	local acerto = Workspace:Raycast(ponto + Vector3.new(0, 4, 0), Vector3.new(0, -20, 0), filtro)
	return if acerto then acerto.Position.Y else nil
end

-- raiz de pé com os pés no chão, no ponto dado, olhando para "olhar"
local function dePe(personagem: Model, humanoid: Humanoid, raiz: BasePart, ponto: Vector3, olhar: Vector3, ignorar: { Instance }): CFrame
	local chao = chaoEmbaixo(ponto, ignorar) or ponto.Y
	local pe = Vector3.new(ponto.X, chao + humanoid.HipHeight + raiz.Size.Y / 2 + 0.05, ponto.Z)
	return CFrame.lookAt(pe, pe + Vector3.new(olhar.X, 0, olhar.Z))
end

-- a versão que está na estação (Complexo dos Heróis); nil nos outros aparelhos
local function estagioDe(estacao: any): Estagios.Estagio?
	return if estacao.estagio then Estagios.FAMILIAS[estacao.exercicio].estagios[estacao.estagio] else nil
end

-- Põe o peso "kg" (ou, sem ele, o último escolhido), mostra no aparelho e avisa a animação: atributos Peso e
-- Dificuldade (peso / força) do personagem. Dá para passar da força (a repetição falha), e nada diz ao jogador qual é o
-- limite dele: por isso o primeiro peso é uma parte sorteada da força, não sempre a mesma.
local function aplicarPeso(uso: Uso, kg: number?, lista: { number }?)
	local exercicio = uso.estacao.exercicio
	local config = Pesos.EXERCICIOS[exercicio]
	local personagem = uso.player.Character
	if not config or not personagem then
		return
	end
	local perfil = Dados.obter(uso.player)
	local forca = Pesos.forca(exercicio, if perfil then perfil.xp else {})
	local fixo = uso.estacao.kgFixo
	if fixo then
		-- halteres trazidos do rack: o peso é o deles (sem o painel de - e +)
		uso.kg = fixo
		uso.lento = (Pesos.dificuldade(fixo / forca))
		personagem:SetAttribute("Dificuldade", fixo / forca)
		return
	end
	if uso.estacao.prova then
		-- prova (src/server/Competicoes.luau): o peso é o da tentativa; não mexe no que ele usa no treino
		local pesoDaBarra = uso.estacao.barra:GetAttribute("PesoBarra")
		local kgProva = math.max(uso.estacao.kgProva or config.minimo, config.minimo)
		local pronta = if typeof(pesoDaBarra) == "number" then Pesos.montar(math.max(0, (kgProva - pesoDaBarra) / 2)) else nil
		uso.kg = kgProva
		uso.lento = (Pesos.dificuldade(kgProva / forca))
		Academia.mostrarPeso(uso.estacao, kgProva, pronta, personagem:GetScale())
		personagem:SetAttribute("EmProva", true)
		personagem:SetAttribute("Peso", kgProva)
		personagem:SetAttribute("Dificuldade", kgProva / forca)
		return
	end
	local primeiro = forca * (0.3 + 0.3 * math.random())
	local minhas = escolhas[uso.player] or {}
	escolhas[uso.player] = minhas
	local pesoBarra = uso.estacao.barra and uso.estacao.barra:GetAttribute("PesoBarra")
	local novo
	if typeof(pesoBarra) == "number" then
		-- barra: o peso é a barra + as anilhas dos dois lados (a lista já veio conferida, ou a última usada,
		-- ou montada para o primeiro peso)
		local anilhasDele = escolhasAnilhas[uso.player] or {}
		escolhasAnilhas[uso.player] = anilhasDele
		local pronta = lista or anilhasDele[exercicio] or Pesos.montar(math.max(0, (primeiro - pesoBarra) / 2))
		anilhasDele[exercicio] = pronta
		novo = pesoBarra + 2 * Pesos.somar(pronta)
		minhas[exercicio] = novo
		personagem:SetAttribute("Anilhas", table.concat(pronta, ","))
		uso.kg = novo
		Academia.mostrarPeso(uso.estacao, novo, pronta)
	else
		local pedido = kg or minhas[exercicio] or if uso.estacao.continuo then config.padrao else math.floor(primeiro / config.passo) * config.passo
		local estagio = estagioDe(uso.estacao)
		if estagio then -- cada versão tem a sua faixa de peso
			novo = math.clamp(math.floor(pedido / estagio.passo) * estagio.passo, estagio.minimo, math.min(estagio.maximo, Pesos.LIMITE))
			personagem:SetAttribute("Estagio", estagio.nome)
		else
			novo = math.clamp(pedido, config.minimo, Pesos.LIMITE)
		end
		minhas[exercicio] = novo
		if novo ~= uso.kg then
			uso.kg = novo
			Academia.mostrarPeso(uso.estacao, novo, nil, personagem:GetScale())
		end
	end
	uso.lento = (Pesos.dificuldade(novo / forca))
	personagem:SetAttribute("Peso", novo)
	personagem:SetAttribute("Dificuldade", novo / forca)
end

local function sair(apoio: BasePart)
	local uso = usos[apoio]
	if not uso then
		return
	end
	usos[apoio] = nil
	apoioDe[uso.player] = nil
	uso.solda:Destroy()
	local estacao = uso.estacao
	Academia.mostrarPeso(estacao) -- o próximo encontra o aparelho com o peso de sempre
	estacao.prompt.Enabled = uso.promptLigado
	local personagem = uso.player.Character
	if personagem then
		local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = personagem:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.PlatformStand = false
			humanoid.AutoRotate = true
		end
		if raiz and humanoid then
			local destino: CFrame
			if estacao.exercicio == "Supino" or estacao.sentado or estacao.deitado or estacao.continuo or estacao.costas then
				-- de pé no chão, ao lado do banco, olhando para ele
				local lado = (apoio.CFrame * CFrame.new(-(apoio.Size.X / 2 + 2), 0, 0)).Position
				destino = dePe(personagem, humanoid, raiz, lado, apoio.Position - lado, { personagem })
			else
				-- agachamento e rosca: fica onde terminou (uns passos para trás do suporte), olhando para ele
				local frente = raiz.CFrame.LookVector
				local ponto = raiz.Position - frente * 1.2 * personagem:GetScale()
				destino = dePe(personagem, humanoid, raiz, ponto, frente, { personagem, estacao.barra })
			end
			-- quem mexe no personagem é a tela do próprio jogador (barra.client), senão ele volta para o lugar
			personagem:SetAttribute("SairPara", destino)
			personagem:PivotTo(destino)
			raiz.AssemblyLinearVelocity = Vector3.zero
		end
		personagem:SetAttribute("Exercicio", nil)
		personagem:SetAttribute("Peso", nil)
		personagem:SetAttribute("Anilhas", nil)
		personagem:SetAttribute("Dificuldade", nil)
		personagem:SetAttribute("Aparelho", nil)
		personagem:SetAttribute("EmProva", nil)
		personagem:SetAttribute("Estagio", nil)
	end
end

-- Onde a raiz fica durante o exercício
local function lugar(estacao: any, personagem: Model, humanoid: Humanoid, raiz: BasePart): CFrame
	local escala = personagem:GetScale()
	local apoio = estacao.apoio :: BasePart
	local rack = estacao.rack :: CFrame
	if estacao.exercicio == "Supino" then
		local topo = apoio.Position.Y + apoio.Size.Y / 2
		-- deitado de costas com os olhos embaixo da barra, cabeça para o suporte:
		-- a "cima" do corpo aponta para o suporte (-Z) e o rosto para o teto
		local pos = Vector3.new(apoio.Position.X, topo + MEIA_ESPESSURA * escala, rack.Position.Z + RAIZ_DEPOIS_DO_SUPORTE * escala)
		return CFrame.fromMatrix(pos, Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1))
	end
	if estacao.inclinacao then
		-- banco ajustável: o tronco deitado no encosto (0° = deitado, 90° = sentado), olhando para o lado do
		-- encosto; o quadril fica em cima do assento e a animação acerta o resto (barra.client)
		local escala = personagem:GetScale()
		local a = math.rad(estacao.inclinacao)
		local cima = Vector3.new(0, math.sin(a), math.cos(a))
		local quadril = Vector3.new(apoio.Position.X, apoio.Position.Y + apoio.Size.Y / 2 + 0.3 * escala, apoio.Position.Z)
		return CFrame.fromMatrix(quadril + cima * 1.2 * escala, Vector3.xAxis, cima)
	end
	if estacao.deitado then
		-- de bruços na maca, cabeça para a torre (-Z) e os joelhos na ponta da maca (+Z), rosto para baixo
		local topo = apoio.Position.Y + apoio.Size.Y / 2
		local pos = Vector3.new(apoio.Position.X, topo + MEIA_ESPESSURA * escala, apoio.Position.Z + apoio.Size.Z / 2 - 2.0 * escala)
		return CFrame.fromMatrix(pos, Vector3.xAxis, Vector3.new(0, 0, -1))
	end
	if estacao.costas then
		-- deitado de costas no tatame, rosto para o teto e a cabeça para "olhar": o quadril fica um pouco para o
		-- lado dos pés do meio do tatame (os joelhos dobrados ficam em cima da outra metade)
		local topo = apoio.Position.Y + apoio.Size.Y / 2
		local cabeca = estacao.olhar or Vector3.new(0, 0, -1)
		local pos = Vector3.new(apoio.Position.X, topo + MEIA_ESPESSURA * escala, apoio.Position.Z) + cabeca * 0.4 * escala
		return CFrame.fromMatrix(pos, cabeca:Cross(-Vector3.yAxis), cabeca)
	end
	if estacao.sentado then
		-- sentado no assento, olhando para -Z (ou para "olhar"): a raiz fica na altura de quem está em pé em
		-- cima do assento e a animação (barra.client) desce o quadril até encostar no assento
		local topo = apoio.Position.Y + apoio.Size.Y / 2
		local pos = Vector3.new(apoio.Position.X, topo + humanoid.HipHeight + raiz.Size.Y / 2, apoio.Position.Z)
		return CFrame.lookAt(pos, pos + (estacao.olhar or Vector3.new(0, 0, -1)))
	end
	if estacao.pe then
		-- máquinas em pé (tríceps na polia, panturrilha): no lugar marcado, de frente para a torre
		return dePe(personagem, humanoid, raiz, estacao.pe, estacao.olhar or Vector3.new(0, 0, -1), { personagem, estacao.barra })
	end
	if estacao.exercicio == "RoscaBarra" then
		-- em pé na frente da prateleira / do suporte (que fica em -Z), olhando para ele
		local olhar = Vector3.new(0, 0, -1)
		return dePe(personagem, humanoid, raiz, rack.Position - olhar * (LONGE_DA_PRATELEIRA * escala), olhar, { personagem })
	end
	-- agachamento: em pé embaixo da barra, de frente para os ganchos, barra nas costas
	local olhar = Vector3.new(0, 0, -1) -- os ganchos ficam nas colunas de trás (-Z)
	local ponto = rack.Position + olhar * (BARRA_ATRAS_DOS_OMBROS * escala) -- o corpo fica na frente da barra
	if estacao.exercicio == "DesenvolvimentoBarra" then
		ponto = rack.Position - olhar * (BARRA_NA_FRENTE * escala) -- a barra fica na frente dos ombros
	end
	return dePe(personagem, humanoid, raiz, ponto, olhar, { personagem, estacao.barra })
end

local function entrar(player: Player, estacao: any): boolean
	local personagem = player.Character
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local apoio = estacao.apoio :: BasePart
	if not personagem or not raiz or not humanoid or humanoid.Health <= 0 then
		return false
	end
	local cf = lugar(estacao, personagem, humanoid, raiz)
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false
	humanoid.Sit = false
	raiz.CFrame = cf
	raiz.AssemblyLinearVelocity = Vector3.zero
	local solda = Instance.new("WeldConstraint")
	solda.Name = "SoldaAparelho"
	solda.Part0 = apoio
	solda.Part1 = raiz
	solda.Parent = raiz
	local agora = os.clock()
	usos[apoio] = {
		player = player,
		estacao = estacao,
		solda = solda,
		ultima = agora,
		entrouEm = agora,
		ultimaRep = -math.huge,
		promptLigado = estacao.prompt.Enabled,
		kg = nil,
		lento = 1,
		lentoRep = 1,
		mudouPeso = 0,
	}
	apoioDe[player] = apoio
	aplicarPeso(usos[apoio])
	-- no aparelho o aviso de apertar E some (para todos): a repetição é o clique ou o E (barra.client)
	estacao.prompt.Enabled = false
	personagem:SetAttribute("SairPara", nil)
	personagem:SetAttribute("Aparelho", estacao.prompt.Parent.Parent.Name) -- modelo do aparelho (a animação acha as peças nele)
	personagem:SetAttribute("Exercicio", estacao.exercicio)
	-- se o personagem sumir (morreu, trocou), libera o aparelho
	local function liberar()
		if usos[apoio] and usos[apoio].player == player then
			sair(apoio)
		end
	end
	personagem.Destroying:Once(liberar)
	humanoid.Died:Once(liberar)
	return true
end

-- Chamado a cada vez que alguém aperta E (ou clica) no aparelho. Devolve true se é uma repetição que conta.
function Barra.usar(player: Player, estacao: any): boolean
	local apoio = estacao.apoio :: BasePart?
	if not apoio then
		return true
	end
	local uso = usos[apoio]
	if uso then
		if uso.player ~= player then
			return false -- aparelho ocupado por outra pessoa
		end
		local tempos = TemposBarra[estacao.exercicio]
		local agora = os.clock()
		uso.ultima = agora
		-- ainda pegando / tirando a barra do suporte, ou no meio da repetição anterior: não conta (na esteira
		-- quem marca o ritmo é o laço lá embaixo, pela velocidade)
		local meio = not estacao.continuo and agora - uso.ultimaRep < tempos.REPETICAO * uso.lentoRep - 0.15
		if agora - uso.entrouEm < tempos.PRONTO - 0.15 or meio then
			return false
		end
		uso.ultimaRep = agora
		aplicarPeso(uso, uso.kg) -- a força cresce com o treino: o mesmo peso vai ficando mais fácil
		uso.lentoRep = uso.lento
		return true
	end
	local personagem = player.Character
	if personagem and personagem:GetAttribute("ParHalter") and not estacao.kgFixo then
		Barra.avisar(player, "Guarde os halteres no rack primeiro")
		return false
	end
	if apoioDe[player] then
		return false -- já está em outro aparelho
	end
	if player:GetAttribute("Competindo") then
		Barra.avisar(player, "Termine a prova primeiro")
		return false
	end
	entrar(player, estacao)
	return false -- a primeira vez só se posiciona, segura e tira a barra
end

-- PROVAS: quem manda é a competição (entra, muda o peso, faz ou falha a repetição). "estacao.prova" recebe cada
-- clique do atleta. Sem ganho de força nem gasto de estamina: a prova só mede.
function Barra.entrarProva(player: Player, estacao: any, kg: number): boolean
	local antes = apoioDe[player]
	if antes then
		sair(antes)
	end
	estacao.kgProva = kg
	return entrar(player, estacao)
end
function Barra.pesoProva(player: Player, kg: number)
	local apoio = apoioDe[player]
	local uso = apoio and usos[apoio]
	if uso and uso.estacao.prova then
		uso.estacao.kgProva = kg
		aplicarPeso(uso)
	end
end
-- começa a repetição se já dá (terminou a anterior); devolve quanto ela dura
function Barra.repProva(player: Player): number?
	local apoio = apoioDe[player]
	local uso = apoio and usos[apoio]
	if not uso or not uso.estacao.prova or not Barra.usar(player, uso.estacao) then
		return nil
	end
	player:SetAttribute("UltimaRep", `{uso.estacao.exercicio}:{os.clock()}`)
	return TemposBarra[uso.estacao.exercicio].REPETICAO * uso.lentoRep
end
function Barra.falhaProva(player: Player)
	local apoio = apoioDe[player]
	local uso = apoio and usos[apoio]
	if uso then
		player:SetAttribute("Falhou", `{uso.estacao.exercicio}:{os.clock()}`)
	end
end

function Barra.livre(apoio: BasePart): boolean
	return usos[apoio] == nil
end

-- mensagem rápida no meio da tela do jogador (barra.client)
function Barra.avisar(player: Player, texto: string)
	eventoAviso:FireClient(player, texto)
end

Barra.dePe = dePe

-- tira o jogador do aparelho (falhou a repetição: pesado demais ou sem estamina)
function Barra.sairDe(player: Player)
	local apoio = apoioDe[player]
	if apoio then
		sair(apoio)
	end
end

function Barra.estaNoAparelho(player: Player): boolean
	return apoioDe[player] ~= nil
end

evento.OnServerEvent:Connect(function(player: Player)
	local apoio = apoioDe[player]
	if apoio and not usos[apoio].estacao.prova then
		sair(apoio)
	end
end)

eventoPeso.OnServerEvent:Connect(function(player: Player, direcao: unknown)
	local apoio = apoioDe[player]
	local uso = apoio and usos[apoio]
	local config = uso and Pesos.EXERCICIOS[uso.estacao.exercicio]
	if not uso or uso.estacao.prova or not config or (direcao ~= 1 and direcao ~= -1) or os.clock() - uso.mudouPeso < 0.1 then
		return
	end
	uso.mudouPeso = os.clock()
	if uso.estacao.continuo then -- esteira: o nível vizinho
		local n = math.clamp(Pesos.nivelCorrida(uso.kg or config.minimo) + (direcao :: number), 1, #Pesos.CORRIDA)
		aplicarPeso(uso, Pesos.CORRIDA[n].kmh)
		return
	end
	local estagio = estagioDe(uso.estacao)
	if estagio and direcao == 1 and uso.kg == estagio.maximo then
		Barra.avisar(player, `Limite desta versão: {estagio.maximo} kg`)
		return
	end
	aplicarPeso(uso, (uso.kg or config.minimo) + (direcao :: number) * (if estagio then estagio.passo else config.passo))
end)

eventoAnilhas.OnServerEvent:Connect(function(player: Player, acao: unknown, kg: unknown)
	local apoio = apoioDe[player]
	local uso = apoio and usos[apoio]
	if not uso or uso.estacao.prova or os.clock() - uso.mudouPeso < 0.08 then
		return
	end
	local exercicio = uso.estacao.exercicio
	local pesoBarra = uso.estacao.barra and uso.estacao.barra:GetAttribute("PesoBarra")
	local dele = escolhasAnilhas[player]
	local atual = dele and dele[exercicio]
	if typeof(pesoBarra) ~= "number" or not atual then
		return
	end
	uso.mudouPeso = os.clock()
	local lista = table.clone(atual)
	if acao == "por" then
		if typeof(kg) ~= "number" or not Pesos.anilha(kg) then
			return
		end
		if #lista >= Pesos.ANILHAS_POR_LADO then
			Barra.avisar(player, `No máximo {Pesos.ANILHAS_POR_LADO} anilhas de cada lado`)
			return
		end
		-- pode passar da força: aí a próxima repetição falha (main.server) e ele sai do aparelho
		table.insert(lista, kg)
	elseif acao == "tirar" then
		table.remove(lista)
	elseif acao == "limpar" then
		table.clear(lista)
	else
		return
	end
	aplicarPeso(uso, nil, lista)
end)

eventoRep.OnServerEvent:Connect(function(player: Player)
	local apoio = apoioDe[player]
	local uso = apoio and usos[apoio]
	if uso and uso.estacao.prova then
		uso.estacao.prova(player)
	elseif uso and Barra.aoRepetir and not uso.estacao.continuo then -- na esteira o clique não faz nada
		Barra.aoRepetir(player, uso.estacao)
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	local apoio = apoioDe[player]
	if apoio then
		sair(apoio)
	end
	escolhas[player] = nil
	escolhasAnilhas[player] = nil
end)

-- Esteira: enquanto ele corre, conta uma vez a cada "intervalo" do nível (Pesos.CORRIDA)
task.spawn(function()
	while true do
		task.wait(0.1)
		local agora = os.clock()
		for _, uso in usos do
			local estacao = uso.estacao
			local tempos = TemposBarra[estacao.exercicio]
			if estacao.continuo and Barra.aoRepetir and agora - uso.entrouEm >= tempos.PRONTO
				and agora - uso.ultimaRep >= Pesos.CORRIDA[Pesos.nivelCorrida(uso.kg or 4)].intervalo then
				Barra.aoRepetir(uso.player, estacao)
			end
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(2)
		for apoio, uso in usos do
			if not uso.estacao.prova and os.clock() - uso.ultima > TEMPO_PARADO then
				sair(apoio)
			end
		end
	end
end)

return Barra
