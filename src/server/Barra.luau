--!strict
-- EXERCÍCIOS COM BARRA LIVRE (supino e agachamento): o primeiro E põe o jogador no lugar (deitado no banco
-- ou em pé embaixo da barra), as duas mãos seguram a barra parada no suporte e tiram a barra; depois cada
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

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TemposBarra = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TemposBarra"))

local Barra = {}

-- main.server liga aqui o treino de verdade (XP, pump): chamado no clique de repetição
Barra.aoRepetir = nil :: ((player: Player, estacao: any) -> ())?

local TEMPO_PARADO = 25 -- segundos sem repetição: sai sozinho do aparelho
local RAIZ_DEPOIS_DO_SUPORTE = 1.76 -- supino: da barra no suporte até a raiz, na direção dos pés (olhos embaixo da barra)
local MEIA_ESPESSURA = 0.42 -- metade da grossura do tronco (costas até o meio), escala 1
local BARRA_ATRAS_DOS_OMBROS = 0.5 -- agachamento: a barra fica nas costas, atrás da linha dos ombros

type Uso = {
	player: Player,
	estacao: any,
	solda: WeldConstraint,
	ultima: number, -- último sinal de vida (entrou ou repetiu): parado demais, sai sozinho
	entrouEm: number,
	ultimaRep: number,
	textoAntigo: string,
	seguraAntigo: number,
}
local usos: { [BasePart]: Uso } = {} -- por apoio (banco ou plataforma)
local apoioDe: { [Player]: BasePart } = {}

local evento = Instance.new("RemoteEvent")
evento.Name = "SairDoAparelho"
evento.Parent = ReplicatedStorage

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

local function sair(apoio: BasePart)
	local uso = usos[apoio]
	if not uso then
		return
	end
	usos[apoio] = nil
	apoioDe[uso.player] = nil
	uso.solda:Destroy()
	local estacao = uso.estacao
	estacao.prompt.ActionText = uso.textoAntigo
	estacao.prompt.HoldDuration = uso.seguraAntigo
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
			if estacao.exercicio == "Supino" then
				-- de pé no chão, ao lado do banco, olhando para ele
				local lado = (apoio.CFrame * CFrame.new(-(apoio.Size.X / 2 + 2), 0, 0)).Position
				destino = dePe(personagem, humanoid, raiz, lado, apoio.Position - lado, { personagem })
			else
				-- agachamento: fica onde terminou (uns passos para trás do suporte), olhando para ele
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
	-- agachamento: em pé embaixo da barra, de frente para os ganchos, barra nas costas
	local olhar = Vector3.new(0, 0, -1) -- os ganchos ficam nas colunas de trás (-Z)
	local ponto = rack.Position + olhar * (BARRA_ATRAS_DOS_OMBROS * escala) -- o corpo fica na frente da barra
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
		textoAntigo = estacao.prompt.ActionText,
		seguraAntigo = estacao.prompt.HoldDuration,
	}
	apoioDe[player] = apoio
	estacao.prompt.ActionText = "Repetição"
	estacao.prompt.HoldDuration = 0 -- no aparelho, cada toque no E já é uma repetição
	personagem:SetAttribute("SairPara", nil)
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
		-- ainda pegando / tirando a barra do suporte, ou no meio da repetição anterior: não conta
		if agora - uso.entrouEm < tempos.PRONTO - 0.15 or agora - uso.ultimaRep < tempos.REPETICAO - 0.15 then
			return false
		end
		uso.ultimaRep = agora
		return true
	end
	if apoioDe[player] then
		return false -- já está em outro aparelho
	end
	entrar(player, estacao)
	return false -- a primeira vez só se posiciona, segura e tira a barra
end

function Barra.estaNoAparelho(player: Player): boolean
	return apoioDe[player] ~= nil
end

evento.OnServerEvent:Connect(function(player: Player)
	local apoio = apoioDe[player]
	if apoio then
		sair(apoio)
	end
end)

eventoRep.OnServerEvent:Connect(function(player: Player)
	local apoio = apoioDe[player]
	local uso = apoio and usos[apoio]
	if uso and Barra.aoRepetir then
		Barra.aoRepetir(player, uso.estacao)
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	local apoio = apoioDe[player]
	if apoio then
		sair(apoio)
	end
end)

task.spawn(function()
	while true do
		task.wait(2)
		for apoio, uso in usos do
			if os.clock() - uso.ultima > TEMPO_PARADO then
				sair(apoio)
			end
		end
	end
end)

return Barra
