--!strict
-- FISICULTURISMO no Teatro do Complexo Olímpico (o lugar: src/shared/Complexo.luau). A nota sai do corpo de verdade (Competicoes.avaliar olha a força ganha em
-- cada músculo) e da execução das poses. Cada um disputa na categoria do seu volume. Sem sorteio de nota.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Competicoes"))
local Complexo = require(Shared:WaitForChild("Complexo")) :: any
local Dados = require(script.Parent:WaitForChild("Dados"))
local Olimpo = require(script.Parent:WaitForChild("Olimpo"))
local Salas = require(script.Parent:WaitForChild("Salas"))
local Competicoes = require(script.Parent:WaitForChild("Competicoes")) :: any

local Fisiculturismo = {}

local TEATRO = Complexo.TEATRO
local CENTRO: Vector3 = TEATRO.palco
local ALTO: number = TEATRO.alto
local COLUNAS = { "Volume", "Simetria", "Proporção", "Poses", "Nota" }
local COLUNAS_OFICIAL = { "Categoria", "Volume", "Simetria", "Proporção", "Poses", "Nota" }

type Atleta = any
local noPalco: { [Player]: Atleta } = {}

-- os atletas esperam nas coxias, dos dois lados do palco
function Fisiculturismo.chegada(k: number): CFrame
	local lado = if k % 2 == 1 then -1 else 1
	return CFrame.new(CENTRO + Vector3.new(lado * TEATRO.coxia, 0, -6 + 5 * ((k - 1) // 2))) * CFrame.Angles(0, -lado * math.pi / 2, 0)
end

local function lugar(k: number, total: number): CFrame
	-- de frente para a plateia (+Z)
	return CFrame.new(CENTRO.X + (k - (total + 1) / 2) * 10, Complexo.Y + ALTO, TEATRO.marca) * CFrame.Angles(0, math.pi, 0)
end

function Fisiculturismo.montar()
	Salas.registrar("Fisiculturismo", (Workspace:FindFirstChild("Complexo") :: Instance):FindFirstChild("ArenaFisiculturismo") :: Model)
	Olimpo.registrar("fisiculturismo", {
		pose = function(player: Player, id: any)
			local a = noPalco[player]
			if not a or not a.pede or a.fez or typeof(id) ~= "string" or not Config.POSES_POR_ID[id] then
				return false, "Fora da hora"
			end
			-- uma escolha só por rodada: trocar depois de errar não vale
			local demora = math.max(0, os.clock() - a.pedidoEm - math.min(player:GetNetworkPing() * 2, 0.35))
			a.fez = id
			a.execucao = Config.execucao(id == a.pede, demora)
			if player.Character then
				player.Character:SetAttribute("Pose", id)
			end
			return true, { certa = id == a.pede, execucao = math.floor(a.execucao * 100 + 0.5) }
		end,
	})
end

local function celulas(a: Atleta)
	local c = a.corpo
	local function n(v: number): string
		return string.format("%.1f", v)
	end
	a.celulas = { n(c.volume), n(c.simetria), n(c.proporcao), n(a.notaPoses), n(a.nota) }
	if a.oficial then
		table.insert(a.celulas, 1, Config.CATEGORIAS[a.categoria].nome)
	end
end

function Fisiculturismo.rodar(s: any): { string }
	local oficial = s.modo == "oficial" -- no campeonato há categorias; contra os rivais é uma disputa só
	local colunas = if oficial then COLUNAS_OFICIAL else COLUNAS
	s.aoSair = function(a: Atleta)
		noPalco[a.player] = nil
		if a.player.Character then
			a.player.Character:SetAttribute("Pose", nil)
		end
	end
	for k, a in s.atletas do
		a.oficial = oficial
		local perfil = Dados.obter(a.player)
		a.corpo = Config.avaliar(if perfil then perfil.xp else {})
		a.categoria = Config.categoria(a.corpo.volume)
		a.somaPoses, a.notaPoses = 0, 0
		a.nota = Config.notaFinal(a.corpo, 0)
		celulas(a)
		noPalco[a.player] = a
		-- entra pela coxia e anda até a marca; aos 5,5 s todos estão no lugar certo, andando ou não
		local marca = lugar(k, #s.atletas) + s.desloca
		local lado = if marca.Position.X < CENTRO.X or #s.atletas == 1 then -1 else 1
		Competicoes.levar(a.player, CFrame.new(marca.Position + Vector3.new(lado * 16, 0, 0)) * CFrame.Angles(0, -lado * math.pi / 2, 0))
		if a.bot then
			a.player.Character:FindFirstChildOfClass("Humanoid"):MoveTo(marca.Position)
			a.player:SetAttribute("Competindo", "Fisiculturismo") -- (a tela arma as poses de quem compete aqui)
		else
			Olimpo.enviar(a.player, "Prova", { t = "andar", para = marca.Position }) -- (quem move o personagem é a tela dele)
		end
		task.delay(5.5, function()
			local raiz = a.player.Character and a.player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if raiz and Competicoes.tem(s, a) then
				Competicoes.levar(a.player, marca)
				raiz.Anchored = true
			end
		end)
	end
	Competicoes.fase(s, s.titulo, "Suba ao palco", 6)
	Competicoes.placar(s, colunas)
	task.wait(6)
	Competicoes.enviar(s, { t = "camera", centro = Vector3.new(CENTRO.X, Complexo.Y + ALTO, TEATRO.marca) + s.desloca, largura = #s.atletas * 10 })
	local rng = Random.new()
	-- a ordem das poses é sorteada, mas é a mesma para todos
	local ordem = table.clone(Config.POSES)
	Random.new():Shuffle(ordem)
	for rodada = 1, Config.RODADAS_POSE do
		if #s.atletas == 0 then
			return colunas
		end
		local pose = ordem[rodada]
		for _, a in s.atletas do
			a.pede, a.fez, a.execucao, a.pedidoEm = pose.id, nil, 0, os.clock()
			if a.player.Character then
				a.player.Character:SetAttribute("Pose", nil)
			end
		end
		Competicoes.enviar(s, { t = "pose", nome = pose.nome, id = pose.id, ate = Workspace:GetServerTimeNow() + Config.TEMPO_POSE, rodada = rodada, total = Config.RODADAS_POSE })
		for _, a in s.atletas do
			if a.bot then -- o rival arma a pose dele como todos: demora o que o nível dele demora, e às vezes erra
				local demora = rng:NextNumber(a.bot.demora[1], a.bot.demora[2]) * a.player.rival.ritmo
				local id = if rng:NextNumber() < a.bot.erro then ordem[rng:NextInteger(1, #ordem)].id else pose.id
				task.delay(demora, function()
					if a.pede == pose.id and Competicoes.tem(s, a) then
						a.fez, a.execucao = id, Config.execucao(id == pose.id, demora)
						a.player.Character:SetAttribute("Pose", id)
					end
				end)
			end
		end
		task.wait(Config.TEMPO_POSE)
		for _, a in s.atletas do
			a.somaPoses += Config.musculosDaPose(a.corpo, pose.id) * a.execucao
			a.notaPoses = a.somaPoses / Config.RODADAS_POSE
			a.nota = Config.notaFinal(a.corpo, a.notaPoses)
			a.pede = nil
			celulas(a)
		end
		Competicoes.placar(s, colunas)
		task.wait(1.2)
	end
	-- o parecer dos juízes, para cada um, antes do pódio
	for _, a in s.atletas do
		Olimpo.enviar(a.player, "Prova", { t = "juizes", nota = a.nota, lista = Config.pareceres(a.corpo, a.notaPoses) })
	end
	Competicoes.fase(s, "Os juízes decidem", "A média dos três é a sua nota", 7)
	task.wait(7)
	-- colocação DENTRO da categoria (no campeonato); "disputou" = tinha com quem comparar
	local porCategoria: { [number]: { Atleta } } = {}
	for _, a in s.atletas do
		if a.player.Character then
			a.player.Character:SetAttribute("Pose", nil)
		end
		a.marca = math.floor(a.nota * 10) / 10
		local grupo = if oficial then a.categoria else 1
		porCategoria[grupo] = porCategoria[grupo] or {}
		table.insert(porCategoria[grupo], a)
	end
	for c, lista in porCategoria do
		Competicoes.classificar(lista, function(x: Atleta, y: Atleta)
			return x.corpo.simetria > y.corpo.simetria
		end)
		for _, a in lista do
			a.disputou = #lista >= 2
			a.grupo = if oficial then Config.CATEGORIAS[c].nome else nil
		end
	end
	return colunas
end

return Fisiculturismo
