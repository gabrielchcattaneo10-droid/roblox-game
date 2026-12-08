--!strict
-- SUPINO DE VERDADE: o jogador deita no banco (olhos embaixo da barra), as duas mãos sobem e seguram a
-- barra parada no suporte, tiram a barra e depois cada clique (ou E) desce a barra até o meio do peito e
-- empurra de volta (a animação roda em cada tela: src/client/supino.client.luau; os tempos ficam em
-- src/shared/TemposSupino.luau). Aqui o servidor cuida de quem está deitado, conta as repetições e levanta.
--
-- Como se faz (resumo da técnica): deitar com os olhos embaixo da barra, pés no chão, pegada um pouco
-- mais aberta que os ombros; tirar a barra e levar até em cima dos ombros com os braços esticados;
-- descer controlando até tocar o meio do peito (cotovelos a uns 45-70 graus do corpo); empurrar até
-- esticar os braços de novo; no fim, devolver a barra ao suporte.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Tempos = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TemposSupino"))

local Supino = {}

-- main.server liga aqui o treino de verdade (XP, pump): chamado no clique de repetição
Supino.aoRepetir = nil :: ((player: Player, estacao: any) -> ())?

local TEMPO_PARADO = 25 -- segundos sem repetição: levanta sozinho
local OMBRO_ACIMA_DA_RAIZ = 1.41 -- distância da raiz (quadril) até o ombro no nosso corpo, em studs (escala 1)
local MEIA_ESPESSURA = 0.42 -- metade da grossura do tronco (costas até o meio), em studs (escala 1)

type Uso = {
	player: Player,
	solda: WeldConstraint,
	ultima: number, -- último sinal de vida (deitou ou repetiu): parado demais, levanta sozinho
	deitouEm: number,
	ultimaRep: number,
	textoAntigo: string,
	seguraAntigo: number,
}
local usos: { [BasePart]: Uso } = {}
local bancoDe: { [Player]: BasePart } = {}
local estacaoDe: { [BasePart]: any } = {}

local evento = Instance.new("RemoteEvent")
evento.Name = "SairDoAparelho"
evento.Parent = ReplicatedStorage

-- clique do mouse (ou toque na tela) enquanto está deitado = uma repetição
local eventoRep = Instance.new("RemoteEvent")
eventoRep.Name = "RepeticaoSupino"
eventoRep.Parent = ReplicatedStorage

-- chão embaixo de um ponto (sem contar o personagem)
local function chaoEmbaixo(ponto: Vector3, ignorar: Instance): number?
	local filtro = RaycastParams.new()
	filtro.FilterType = Enum.RaycastFilterType.Exclude
	filtro.FilterDescendantsInstances = { ignorar }
	local acerto = Workspace:Raycast(ponto + Vector3.new(0, 4, 0), Vector3.new(0, -20, 0), filtro)
	return if acerto then acerto.Position.Y else nil
end

local function levantar(banco: BasePart)
	local uso = usos[banco]
	if not uso then
		return
	end
	usos[banco] = nil
	bancoDe[uso.player] = nil
	uso.solda:Destroy()
	local estacao = estacaoDe[banco]
	if estacao then
		estacao.prompt.ActionText = uso.textoAntigo
		estacao.prompt.HoldDuration = uso.seguraAntigo
	end
	local personagem = uso.player.Character
	if personagem then
		local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = personagem:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.PlatformStand = false
			humanoid.AutoRotate = true
		end
		if raiz and humanoid then
			-- de pé no chão, ao lado do banco, olhando para ele
			local lado = (banco.CFrame * CFrame.new(-(banco.Size.X / 2 + 2), 0, 0)).Position
			local chao = chaoEmbaixo(lado, personagem) or (banco.Position.Y - 2)
			local pe = Vector3.new(lado.X, chao + humanoid.HipHeight + raiz.Size.Y / 2 + 0.1, lado.Z)
			local destino = CFrame.lookAt(pe, Vector3.new(banco.Position.X, pe.Y, banco.Position.Z))
			-- quem mexe no personagem é a tela do próprio jogador (supino.client), senão ele volta para o banco
			personagem:SetAttribute("SairPara", destino)
			personagem:PivotTo(destino)
			raiz.AssemblyLinearVelocity = Vector3.zero
		end
		personagem:SetAttribute("Exercicio", nil)
	end
end

local function deitar(player: Player, estacao: any): boolean
	local personagem = player.Character
	local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local banco = estacao.banco :: BasePart
	if not personagem or not raiz or not humanoid or humanoid.Health <= 0 then
		return false
	end
	local escala = personagem:GetScale()
	local rack = estacao.rack :: CFrame
	local topo = banco.Position.Y + banco.Size.Y / 2
	-- ombros um pouco depois da barra (olhos embaixo dela), cabeça para o lado do suporte
	local zOmbro = rack.Position.Z + 0.35
	local pos = Vector3.new(banco.Position.X, topo + MEIA_ESPESSURA * escala, zOmbro + OMBRO_ACIMA_DA_RAIZ * escala)
	-- deitado de costas: a "cima" do corpo aponta para o suporte (-Z) e o rosto para o teto
	local deitado = CFrame.fromMatrix(pos, Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1))
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false
	humanoid.Sit = false
	raiz.CFrame = deitado
	raiz.AssemblyLinearVelocity = Vector3.zero
	local solda = Instance.new("WeldConstraint")
	solda.Name = "SoldaSupino"
	solda.Part0 = banco
	solda.Part1 = raiz
	solda.Parent = raiz
	local agora = os.clock()
	usos[banco] = {
		player = player,
		solda = solda,
		ultima = agora,
		deitouEm = agora,
		ultimaRep = -math.huge,
		textoAntigo = estacao.prompt.ActionText,
		seguraAntigo = estacao.prompt.HoldDuration,
	}
	bancoDe[player] = banco
	estacaoDe[banco] = estacao
	estacao.prompt.ActionText = "Repetição"
	estacao.prompt.HoldDuration = 0 -- deitado, cada toque no E já é uma repetição
	personagem:SetAttribute("Exercicio", estacao.exercicio)
	-- se o personagem sumir (morreu, trocou), libera o banco
	personagem.Destroying:Once(function()
		if usos[banco] and usos[banco].player == player then
			levantar(banco)
		end
	end)
	humanoid.Died:Once(function()
		if usos[banco] and usos[banco].player == player then
			levantar(banco)
		end
	end)
	return true
end

-- Chamado a cada vez que alguém aperta E no supino. Devolve true se é uma repetição que conta.
function Supino.usar(player: Player, estacao: any): boolean
	local banco = estacao.banco :: BasePart?
	if not banco then
		return true
	end
	local uso = usos[banco]
	if uso then
		if uso.player ~= player then
			return false -- banco ocupado por outra pessoa
		end
		local agora = os.clock()
		uso.ultima = agora
		-- ainda pegando / tirando a barra do suporte, ou no meio da repetição anterior: não conta
		if agora - uso.deitouEm < Tempos.PRONTO - 0.15 or agora - uso.ultimaRep < Tempos.REPETICAO - 0.15 then
			return false
		end
		uso.ultimaRep = agora
		return true
	end
	if bancoDe[player] then
		return false
	end
	deitar(player, estacao)
	return false -- a primeira vez só deita, segura e tira a barra
end

function Supino.estaDeitado(player: Player): boolean
	return bancoDe[player] ~= nil
end

evento.OnServerEvent:Connect(function(player: Player)
	local banco = bancoDe[player]
	if banco then
		levantar(banco)
	end
end)

eventoRep.OnServerEvent:Connect(function(player: Player)
	local banco = bancoDe[player]
	local estacao = banco and estacaoDe[banco]
	if estacao and Supino.aoRepetir then
		Supino.aoRepetir(player, estacao)
	end
end)

Players.PlayerRemoving:Connect(function(player: Player)
	local banco = bancoDe[player]
	if banco then
		levantar(banco)
	end
end)

task.spawn(function()
	while true do
		task.wait(2)
		for banco, uso in usos do
			if os.clock() - uso.ultima > TEMPO_PARADO then
				levantar(banco)
			end
		end
	end
end)

return Supino
