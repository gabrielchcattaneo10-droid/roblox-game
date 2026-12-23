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
local Pecas = require(script.Parent:WaitForChild("Pecas"))
local Competicoes = require(script.Parent:WaitForChild("Competicoes")) :: any

local Fisiculturismo = {}

local CENTRO: Vector3 = Complexo.TEATRO.palco
local ALTO: number = Complexo.TEATRO.alto
local COXIA = 26 -- os atletas esperam dos dois lados do palco, atrás das cortinas
local COLUNAS = { "Categoria", "Volume", "Simetria", "Proporção", "Poses", "Nota" }

type Atleta = any
local noPalco: { [Player]: Atleta } = {}

function Fisiculturismo.chegada(k: number): CFrame
	local lado = if k % 2 == 1 then -1 else 1
	return CFrame.new(CENTRO + Vector3.new(lado * COXIA, 0, -3 + 3 * ((k - 1) // 2))) * CFrame.Angles(0, -lado * math.pi / 2, 0)
end

local function lugar(k: number, total: number): CFrame
	-- de frente para a plateia (+Z)
	return CFrame.new(CENTRO + Vector3.new((k - (total + 1) / 2) * 6.4, ALTO, 1)) * CFrame.Angles(0, math.pi, 0)
end

function Fisiculturismo.montar(pai: Instance)
	local m = Instance.new("Model")
	m.Name = "Palco"
	m.Parent = pai
	local cores = Pecas.CORES
	local MT = Enum.Material
	local function caixa(nome: string, tam: Vector3, pos: Vector3, cor: Color3, material: Enum.Material?, solida: boolean?)
		return (if solida then Pecas.parte else Pecas.enfeite)({ Name = nome, Size = tam, CFrame = CFrame.new(CENTRO + pos), Color = cor, Material = material or MT.SmoothPlastic }, m)
	end
	caixa("Base", Vector3.new(42, ALTO, 15), Vector3.new(0, ALTO / 2, 0), cores.coluna, nil, true)
	caixa("Filete", Vector3.new(42.4, 0.3, 15.4), Vector3.new(0, ALTO - 0.35, 0), cores.ouro, MT.Metal)
	caixa("Tapete", Vector3.new(38, 0.06, 11), Vector3.new(0, ALTO + 0.03, 0), Color3.fromRGB(112, 28, 36), MT.Fabric)
	for _, s in { -1, 1 } do -- as escadas das coxias (entrada e saída dos atletas) e as cortinas na frente delas
		for k, h in { ALTO * 0.66, ALTO * 0.33 } do
			caixa("Degrau", Vector3.new(1.6, h, 6), Vector3.new(s * (21 + k * 1.6 - 0.8), h / 2, -2), cores.coluna, nil, true)
		end
		caixa("Cortina", Vector3.new(9, 12, 0.4), Vector3.new(s * 26, 6, 7.4), Color3.fromRGB(112, 28, 36), MT.Fabric, true)
		caixa("BarraCortina", Vector3.new(9.6, 0.5, 0.7), Vector3.new(s * 26, 12.2, 7.4), cores.ouro, MT.Metal)
		caixa("Banco", Vector3.new(1.6, 1.6, 7), Vector3.new(s * 30, 0.8, -1), cores.coluna, nil, true)
	end
	-- fundo: painel escuro entre pilastras, com os discos de louro e a faixa dourada
	caixa("Fundo", Vector3.new(38, 14, 0.8), Vector3.new(0, ALTO + 7, -6.8), Color3.fromRGB(44, 38, 44), MT.Marble)
	caixa("Cornija", Vector3.new(43, 1.4, 2.4), Vector3.new(0, ALTO + 14.7, -6.6), cores.coluna)
	caixa("FaixaOuro", Vector3.new(43.3, 0.4, 2.6), Vector3.new(0, ALTO + 13.9, -6.6), cores.ouro, MT.Metal)
	for _, x in { -20, -10, 10, 20 } do
		local p = caixa("Pilastra", Vector3.new(14, 1.8, 1.8), Vector3.new(x, ALTO + 7, -6.2), cores.coluna)
		p.Shape = Enum.PartType.Cylinder
		p.CFrame = CFrame.new(p.Position) * Pecas.VERTICAL
	end
	for k, raio in { 3.4, 2.9, 2.2 } do
		local d = caixa("Disco", Vector3.new(0.2 + k * 0.1, raio * 2, raio * 2), Vector3.new(0, ALTO + 8.5, -6.3), if k == 2 then Color3.fromRGB(112, 28, 36) else cores.ouro, MT.Metal)
		d.Shape = Enum.PartType.Cylinder
		d.CFrame = CFrame.new(d.Position) * CFrame.Angles(0, math.pi / 2, 0)
	end
	-- refletores de bronze, para o corpo aparecer
	for _, x in { -15, 0, 15 } do
		local lampada = caixa("Refletor", Vector3.new(1.2, 1.2, 1.2), Vector3.new(x, ALTO + 13, 7), cores.metal, MT.Metal)
		local alvo = CENTRO + Vector3.new(x * 0.8, ALTO + 3, 0)
		lampada.CFrame = CFrame.lookAt(lampada.Position, alvo)
		local luz = Instance.new("SpotLight")
		luz.Face = Enum.NormalId.Front
		luz.Angle = 60
		luz.Range = 26
		luz.Brightness = 3
		luz.Color = Color3.fromRGB(255, 232, 196)
		luz.Parent = lampada
	end
	for _, x in { -21.5, 21.5 } do
		caixa("Mastro", Vector3.new(0.5, 15, 0.5), Vector3.new(x, 7.5, 7), cores.metal, MT.Metal)
	end
	caixa("Trave", Vector3.new(43.5, 0.5, 0.5), Vector3.new(0, ALTO + 13.5, 7), cores.metal, MT.Metal)
	Competicoes.placa(pai, "Fisiculturismo", CFrame.new(233, Complexo.Y, 364) * CFrame.Angles(0, math.pi, 0)) -- na praça, ao lado da entrada do Teatro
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

function Fisiculturismo.limpar()
	for player in noPalco do
		if player.Character then
			player.Character:SetAttribute("Pose", nil)
		end
	end
	table.clear(noPalco)
end

local function celulas(a: Atleta)
	local c = a.corpo
	local function n(v: number): string
		return string.format("%.1f", v)
	end
	a.celulas = { Config.CATEGORIAS[a.categoria].nome, n(c.volume), n(c.simetria), n(c.proporcao), n(a.notaPoses), n(a.nota) }
end

function Fisiculturismo.rodar(s: any): { string }
	for k, a in s.atletas do
		local perfil = Dados.obter(a.player)
		a.corpo = Config.avaliar(if perfil then perfil.xp else {})
		a.categoria = Config.categoria(a.corpo.volume)
		a.somaPoses, a.notaPoses = 0, 0
		a.nota = Config.notaFinal(a.corpo, 0)
		celulas(a)
		noPalco[a.player] = a
		-- sobe da coxia para o palco e anda até a marca; aos 4,5 s todos estão no lugar certo, andando ou não
		local marca = lugar(k, #s.atletas)
		local lado = if marca.Position.X < CENTRO.X or #s.atletas == 1 then -1 else 1
		Competicoes.levar(a.player, CFrame.new(CENTRO + Vector3.new(lado * 19, ALTO, 1)) * CFrame.Angles(0, -lado * math.pi / 2, 0))
		Olimpo.enviar(a.player, "Prova", { t = "andar", para = marca.Position }) -- (quem move o personagem é a tela dele)
		task.delay(4.5, function()
			local raiz = a.player.Character and a.player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if raiz and Competicoes.tem(s, a) then
				Competicoes.levar(a.player, marca)
				raiz.Anchored = true
			end
		end)
	end
	Competicoes.enviar(s, { t = "fase", titulo = "Fisiculturismo", sub = "Suba ao palco", ate = Workspace:GetServerTimeNow() + 5, prova = "Fisiculturismo" })
	Competicoes.placar(s, COLUNAS)
	task.wait(5)
	-- a ordem das poses é sorteada, mas é a mesma para todos
	local ordem = table.clone(Config.POSES)
	Random.new():Shuffle(ordem)
	for rodada = 1, Config.RODADAS_POSE do
		if #s.atletas == 0 then
			return COLUNAS
		end
		local pose = ordem[rodada]
		for _, a in s.atletas do
			a.pede, a.fez, a.execucao, a.pedidoEm = pose.id, nil, 0, os.clock()
			if a.player.Character then
				a.player.Character:SetAttribute("Pose", nil)
			end
		end
		Competicoes.enviar(s, { t = "pose", nome = pose.nome, id = pose.id, ate = Workspace:GetServerTimeNow() + Config.TEMPO_POSE, rodada = rodada, total = Config.RODADAS_POSE })
		task.wait(Config.TEMPO_POSE)
		for _, a in s.atletas do
			a.somaPoses += Config.musculosDaPose(a.corpo, pose.id) * a.execucao
			a.notaPoses = a.somaPoses / Config.RODADAS_POSE
			a.nota = Config.notaFinal(a.corpo, a.notaPoses)
			a.pede = nil
			celulas(a)
		end
		Competicoes.placar(s, COLUNAS)
		task.wait(1.2)
	end
	-- colocação DENTRO da categoria; "disputou" = tinha com quem comparar
	local porCategoria: { [number]: { Atleta } } = {}
	for _, a in s.atletas do
		if a.player.Character then
			a.player.Character:SetAttribute("Pose", nil)
		end
		a.marca = math.floor(a.nota * 10) / 10
		porCategoria[a.categoria] = porCategoria[a.categoria] or {}
		table.insert(porCategoria[a.categoria], a)
	end
	for c, lista in porCategoria do
		Competicoes.classificar(lista, function(x: Atleta, y: Atleta)
			return x.corpo.simetria > y.corpo.simetria
		end)
		for _, a in lista do
			a.disputou = #lista >= 2
			a.grupo = Config.CATEGORIAS[c].nome
		end
	end
	return COLUNAS
end

return Fisiculturismo
