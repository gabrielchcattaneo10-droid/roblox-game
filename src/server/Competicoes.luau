--!strict
-- COMPETIÇÕES: o que as três provas têm em comum (inscrição, levar e devolver os atletas, prêmio, recorde e placar).
-- A regra de cada prova está no arquivo dela (Powerlifting, Fisiculturismo, Strongman), que registra:
--   montar(pasta)  a arena; preparar(atleta) confere e guarda o que precisa; rodar(sessao) a prova inteira.
-- Qualquer jogador abre a inscrição (na placa da arena ou na janela Olimpo); começa INSCRICAO segundos depois, ou
-- antes se lotar. Sozinho também vale: conta recorde, mas não dá prêmio de colocação.
-- Atributo do jogador "Competindo" = id da prova: nenhum outro sistema o tira do lugar enquanto isso.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Competicoes"))
local Complexo = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Complexo")) :: any
local Loja = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loja"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Economia = require(script.Parent:WaitForChild("Economia"))
local Recordes = require(script.Parent:WaitForChild("Recordes"))
local Olimpo = require(script.Parent:WaitForChild("Olimpo"))
local Barra = require(script.Parent:WaitForChild("Barra"))
local Pecas = require(script.Parent:WaitForChild("Pecas"))

local Competicoes = {}

export type Atleta = {
	player: Player,
	nome: string,
	volta: CFrame,
	marca: number, -- a marca final (vira recorde)
	posicao: number,
	celulas: { string }, -- o que aparece no placar
	conexoes: { RBXScriptConnection },
	[string]: any,
}
export type Sessao = { id: string, atletas: { Atleta }, comecou: boolean, ate: number }
export type Prova = {
	chegada: (k: number) -> CFrame,
	montar: (pasta: Instance) -> (),
	rodar: (sessao: Sessao) -> { string }, -- devolve os títulos das colunas do placar
	limpar: (() -> ())?,
}

local provas: { [string]: Prova } = {}
local sessoes: { [string]: Sessao } = {}
local ultimaVisita: { [Player]: number } = {}
local ultimaParticipacao: { [Player]: { [string]: number } } = {}
local pasta: Model

local function raizDe(player: Player): BasePart?
	local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if raiz and raiz:IsA("BasePart") then raiz else nil
end

-- pode entrar em alguma prova agora? (o mesmo para as competições e a Escadaria)
function Competicoes.podeCompetir(player: Player): (boolean, string)
	local personagem = player.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local raiz = raizDe(player)
	if not Dados.obter(player) or not personagem or not humanoid or humanoid.Health <= 0 or not raiz then
		return false, "Espere o personagem carregar"
	elseif player:GetAttribute("Competindo") or player:GetAttribute("NoEvento") then
		return false, "Você já está em uma prova"
	elseif Barra.estaNoAparelho(player) or personagem:GetAttribute("Exercicio") or personagem:GetAttribute("ParHalter") or raiz.Anchored then
		return false, "Saia do aparelho e guarde os halteres primeiro"
	end
	return true, ""
end

-- leva o personagem com os pés no chão do ponto (cf.Position = o chão)
function Competicoes.levar(player: Player, cf: CFrame)
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 5)
	end)
	local personagem = player.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local raiz = raizDe(player)
	if personagem and humanoid and raiz then
		if humanoid.SeatPart then
			humanoid.Sit = false
		end
		raiz.AssemblyLinearVelocity = Vector3.zero
		personagem:PivotTo(cf + Vector3.new(0, humanoid.HipHeight + raiz.Size.Y / 2 + 0.05, 0))
	end
end

function Competicoes.enviar(s: Sessao, dados: any)
	for _, a in s.atletas do
		Olimpo.enviar(a.player, "Prova", dados)
	end
end

function Competicoes.tem(s: Sessao, a: Atleta): boolean
	return table.find(s.atletas, a) ~= nil
end

-- placar na tela dos atletas e na placa da arena
local placas: { [string]: TextLabel } = {}
function Competicoes.placar(s: Sessao, colunas: { string })
	local linhas = {}
	for _, a in s.atletas do
		table.insert(linhas, { id = a.player.UserId, nome = a.nome, celulas = a.celulas })
	end
	Competicoes.enviar(s, { t = "placar", colunas = colunas, linhas = linhas })
	local texto = placas[s.id]
	if texto then
		local partes = { Config.POR_ID[s.id].nome:upper() }
		for _, l in linhas do
			table.insert(partes, `{l.nome}   {table.concat(l.celulas, "  |  ")}`)
		end
		texto.Text = table.concat(partes, "\n")
	end
end
local function textoParado(id: string)
	local texto = placas[id]
	if texto then
		local melhor = Recordes.top(id, "geral")[1]
		texto.Text = Config.POR_ID[id].nome:upper() .. (if melhor then `\nRecorde: {melhor.nome}, {Loja.formatar(melhor.valor)}` else "\nAinda sem recorde") .. "\nInscreva-se na placa"
	end
end

local function soltar(a: Atleta)
	for _, c in a.conexoes do
		c:Disconnect()
	end
	if Barra.estaNoAparelho(a.player) then
		Barra.sairDe(a.player)
	end
	local raiz = raizDe(a.player)
	if raiz then
		raiz.Anchored = false
	end
	a.player:SetAttribute("Competindo", nil)
	Olimpo.enviar(a.player, "Prova", { t = "fim" })
end

-- tira um atleta (saiu, morreu, caiu a conexão). A prova confere com Competicoes.tem e segue sem ele
local function tirar(s: Sessao, player: Player, devolver: boolean)
	for k, a in s.atletas do
		if a.player == player then
			table.remove(s.atletas, k)
			soltar(a)
			if devolver then
				Competicoes.levar(player, a.volta)
			end
			return
		end
	end
end

local function premiar(s: Sessao, colunas: { string })
	local total = #s.atletas
	table.sort(s.atletas, function(x: Atleta, y: Atleta)
		if x.posicao ~= y.posicao then
			return x.posicao < y.posicao
		end
		return x.marca > y.marca
	end)
	local linhas = {}
	for _, a in s.atletas do
		local premio = 0
		if a.marca > 0 then
			if total >= 2 and a.disputou ~= false then
				premio = Config.PREMIOS[a.posicao] or 0
			end
			local dele = ultimaParticipacao[a.player] or {}
			ultimaParticipacao[a.player] = dele
			if os.clock() - (dele[s.id] or -math.huge) >= Config.DESCANSO then
				dele[s.id] = os.clock()
				premio += Config.PARTICIPACAO
			end
			if premio > 0 then
				Economia.darDinheiro(a.player, premio)
			end
			Recordes.contar(a.player, "prova" .. s.id)
			Recordes.contar(a.player, "provas")
			if a.posicao == 1 and total >= 2 and a.disputou ~= false then
				Recordes.contar(a.player, "vitorias")
			end
			a.recorde = Recordes.marcar(a.player, s.id, a.marca)
		end
		table.insert(linhas, { id = a.player.UserId, nome = a.nome, celulas = a.celulas, posicao = a.posicao, premio = premio, recorde = a.recorde == true, grupo = a.grupo })
	end
	Competicoes.enviar(s, { t = "podio", titulo = Config.POR_ID[s.id].nome, colunas = colunas, linhas = linhas })
end

-- coloca as posições pela marca (empate: quem vem primeiro em "antes")
function Competicoes.classificar(lista: { Atleta }, antes: ((Atleta, Atleta) -> boolean)?)
	table.sort(lista, function(x: Atleta, y: Atleta)
		if x.marca ~= y.marca then
			return x.marca > y.marca
		end
		return if antes then antes(x, y) else x.player.UserId < y.player.UserId
	end)
	for k, a in lista do
		a.posicao = k
	end
end

local function rodar(s: Sessao)
	local prova = provas[s.id]
	while Workspace:GetServerTimeNow() < s.ate and #s.atletas > 0 and #s.atletas < Config.POR_ID[s.id].maximo do
		task.wait(0.25)
	end
	s.comecou = true
	Workspace:SetAttribute("Inscricao_" .. s.id, nil)
	if #s.atletas > 0 then
		local ok, colunas = pcall(prova.rodar, s)
		if ok and #s.atletas > 0 then
			premiar(s, colunas)
			task.wait(9)
		elseif not ok then
			warn("[Competicoes]", s.id, colunas)
			for _, a in s.atletas do
				Economia.notificar(a.player, "A prova foi interrompida por um erro. Nada foi perdido.", Color3.fromRGB(255, 120, 90))
			end
		end
	end
	for _, a in table.clone(s.atletas) do
		tirar(s, a.player, true)
	end
	if prova.limpar then
		pcall(prova.limpar)
	end
	sessoes[s.id] = nil
	Workspace:SetAttribute("Prova_" .. s.id, nil)
	textoParado(s.id)
end

local function entrar(player: Player, id: string): (boolean, string)
	local prova = provas[id]
	if not prova then
		return false, "Prova desconhecida"
	end
	local pode, motivo = Competicoes.podeCompetir(player)
	if not pode then
		return false, motivo
	end
	local s = sessoes[id]
	if s and (s.comecou or #s.atletas >= Config.POR_ID[id].maximo) then
		return false, "Esta prova já começou. Espere a próxima."
	end
	local nova = s == nil
	if not s then
		s = { id = id, atletas = {}, comecou = false, ate = Workspace:GetServerTimeNow() + Config.INSCRICAO }
		sessoes[id] = s
	end
	local sessao = s :: Sessao
	local raiz = raizDe(player) :: BasePart
	local humanoid = (player.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
	local a: Atleta = { player = player, nome = player.DisplayName, volta = CFrame.new(raiz.Position - Vector3.new(0, humanoid.HipHeight + raiz.Size.Y / 2, 0)) * raiz.CFrame.Rotation,
		marca = 0, posicao = 1, celulas = {}, conexoes = {} }
	table.insert(a.conexoes, humanoid.Died:Connect(function()
		tirar(sessao, player, false)
	end))
	table.insert(a.conexoes, player.CharacterRemoving:Connect(function()
		tirar(sessao, player, false)
	end))
	table.insert(sessao.atletas, a)
	player:SetAttribute("Competindo", id)
	Competicoes.levar(player, prova.chegada(#sessao.atletas))
	Olimpo.enviar(player, "Prova", { t = "fase", titulo = Config.POR_ID[id].nome, sub = "Aguardando atletas", ate = sessao.ate, prova = id, pode_sair = true })
	if nova then
		Workspace:SetAttribute("Prova_" .. id, true)
		Workspace:SetAttribute("Inscricao_" .. id, sessao.ate)
		for _, outro in Players:GetPlayers() do
			if outro ~= player then
				Economia.notificar(outro, `{a.nome} abriu a prova de {Config.POR_ID[id].nome}! Entre no menu Olimpo.`)
			end
		end
		task.spawn(rodar, sessao)
	end
	return true, "Inscrição feita"
end

-- placa de mármore com a grega dourada, o texto vivo e o aviso de inscrição (cf no chão, a frente é -Z do cf)
function Competicoes.placa(pai: Instance, id: string, cf: CFrame)
	local cores = Pecas.CORES
	local m = Instance.new("Model")
	m.Name = "Placa" .. id
	m.Parent = pai
	Pecas.parte({ Name = "Base", Size = Vector3.new(9, 0.8, 2.4), CFrame = cf * CFrame.new(0, 0.4, 0), Color = cores.coluna }, m)
	Pecas.parte({ Name = "Corpo", Size = Vector3.new(8, 7, 1), CFrame = cf * CFrame.new(0, 4.3, 0), Color = Color3.fromRGB(52, 46, 50), Material = Enum.Material.Marble }, m)
	for _, lado in { -1, 1 } do
		Pecas.enfeite({ Name = "Pilar", Shape = Enum.PartType.Cylinder, Size = Vector3.new(7.4, 0.9, 0.9), CFrame = cf * CFrame.new(lado * 4.1, 4.4, 0) * Pecas.VERTICAL, Color = cores.coluna }, m)
		Pecas.enfeite({ Name = "Capitel", Size = Vector3.new(1.3, 0.4, 1.4), CFrame = cf * CFrame.new(lado * 4.1, 8.1, 0), Color = cores.ouro, Material = Enum.Material.Metal }, m)
	end
	Pecas.enfeite({ Name = "Cornija", Size = Vector3.new(10, 0.6, 1.8), CFrame = cf * CFrame.new(0, 8.6, 0), Color = cores.coluna }, m)
	local folha = Pecas.enfeite({ Name = "Folha", Size = Vector3.new(7.4, 6.4, 0.06), CFrame = cf * CFrame.new(0, 4.3, -0.53), Color = Color3.fromRGB(36, 32, 36) }, m)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.3
	gui.MaxDistance = 90
	gui.Parent = folha
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(0.92, 0.92)
	t.Position = UDim2.fromScale(0.04, 0.04)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.Merriweather
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(240, 206, 120)
	t.Parent = gui
	local limite = Instance.new("UITextSizeConstraint")
	limite.MaxTextSize = 44
	limite.Parent = t
	placas[id] = t
	local ancora = Pecas.enfeite({ Name = "PontoInscricao", Size = Vector3.one, CFrame = cf * CFrame.new(0, 3, -1.5), Transparency = 1 }, m)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Inscrever-se"
	prompt.ObjectText = Config.POR_ID[id].nome
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = ancora
	prompt.Triggered:Connect(function(player: Player)
		local ok, texto = entrar(player, id)
		if not ok then
			Economia.notificar(player, texto, Color3.fromRGB(255, 120, 90))
		end
	end)
end

function Competicoes.iniciar()
	pasta = Instance.new("Model")
	pasta.Name = "Competicoes"
	pasta.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	pasta.Parent = Workspace
	require(script.Parent:WaitForChild("ComplexoObra")).construir()
	for _, p in Config.LISTA do
		local prova = require(script.Parent:WaitForChild(p.id)) :: any
		provas[p.id] = prova
		prova.montar(pasta)
		task.spawn(textoParado, p.id)
	end
	Olimpo.registrar("competicoes", {
		entrar = function(player: Player, id: any)
			if typeof(id) ~= "string" then
				return false, "Prova desconhecida"
			end
			return entrar(player, id)
		end,
		-- leva para a plateia da prova (ou para a praça, se "id" for "Portal")
		assistir = function(player: Player, id: any)
			local lugar = if id == "Portal" then CFrame.new(Complexo.PORTAL - Vector3.new(22, 0, 0)) * CFrame.Angles(0, -math.pi / 2, 0) else Complexo.ASSISTIR[id]
			if not lugar then
				return false, "Lugar desconhecido"
			end
			local pode, motivo = Competicoes.podeCompetir(player)
			if not pode then
				return false, motivo
			elseif os.clock() - (ultimaVisita[player] or -math.huge) < 3 then
				return false, "Espere um instante"
			end
			ultimaVisita[player] = os.clock()
			Competicoes.levar(player, lugar + Vector3.new(math.random(-3, 3), 0, 0))
			return true, "Você está no Complexo Olímpico"
		end,
		sair = function(player: Player)
			local s = sessoes[player:GetAttribute("Competindo") :: any]
			if s then
				tirar(s, player, true)
				return true, "Você saiu da prova"
			end
			return false, "Você não está em uma prova"
		end,
	})
	Players.PlayerRemoving:Connect(function(player: Player)
		ultimaVisita[player] = nil
		for _, s in sessoes do
			tirar(s, player, false)
		end
		ultimaParticipacao[player] = nil
	end)
end

return Competicoes
