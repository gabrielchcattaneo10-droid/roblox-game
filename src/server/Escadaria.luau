--!strict
-- ESCADARIA DO OLIMPO (evento especial, numa arena só dele; regras e horários em src/shared/Escadaria.luau). Entra-se
-- pelo Portal do Olimpo (na praça do Complexo Olímpico) ou pela janela Olimpo. No horário ela abre sozinha; fora
-- dele, o primeiro que entrar abre uma subida extra neste servidor. Fases pelo relógio, publicadas em
-- Workspace.EscadariaFase / EscadariaAte: fechado, inscricao, preparar, prova, resultado.
-- A subida é simulada por src/server/Marchas.luau com os MESMOS números para todos: nada do perfil entra na conta.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Escadaria"))
local Competicoes = require(script.Parent:WaitForChild("Competicoes")) :: any
local Economia = require(script.Parent:WaitForChild("Economia"))
local Recordes = require(script.Parent:WaitForChild("Recordes"))
local Olimpo = require(script.Parent:WaitForChild("Olimpo"))
local Marchas = require(script.Parent:WaitForChild("Marchas"))

local Escadaria = {}

type Atleta = { player: Player, nome: string, volta: CFrame, raia: number, metros: number, maior: number, quando: number, conexoes: { RBXScriptConnection } }
local atletas: { Atleta } = {}
local fase = "fechado"
local extra: number? = nil -- hora em que começou a subida aberta por um jogador
local terminou = -math.huge -- hora do fim da última subida
local pagou: { [Player]: number } = {}
local textos: { TextLabel } = {}
local COLUNAS = { "Metros", "Quedas" }

local function enviar(dados: any)
	for _, a in atletas do
		Olimpo.enviar(a.player, "Prova", dados)
	end
end
local function anunciar(texto: string)
	for _, player in Players:GetPlayers() do
		if not player:GetAttribute("Competindo") then
			Economia.notificar(player, texto, Color3.fromRGB(255, 206, 96))
		end
	end
end

local function tirar(player: Player, devolver: boolean)
	for k, a in atletas do
		if a.player == player then
			table.remove(atletas, k)
			for _, c in a.conexoes do
				c:Disconnect()
			end
			Marchas.parar(player)
			player:SetAttribute("Competindo", nil)
			Olimpo.enviar(player, "Prova", { t = "fim" })
			if devolver then
				Competicoes.levar(player, a.volta)
			end
			return
		end
	end
end

local function raiaLivre(): number
	-- do meio para as pontas
	for d = 0, Config.MAXIMO do
		for _, s in { 1, -1 } do
			local raia = math.floor(Config.MAXIMO / 2) + (if s == 1 then d else -d)
			local livre = raia >= 1 and raia <= Config.MAXIMO
			for _, a in atletas do
				livre = livre and a.raia ~= raia
			end
			if livre then
				return raia
			end
		end
	end
	return 1
end

local function relogio(s: number): string
	s = math.max(0, math.ceil(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- dá para abrir uma subida extra agora? (tem de caber antes da próxima marcada)
local function podeAbrir(agora: number): (boolean, string)
	local falta = Config.inicio(agora) + Config.CICLO - agora
	if falta < Config.total() + 20 then
		return false, `A próxima subida abre em {relogio(falta)}`
	elseif agora - terminou < Config.PAUSA then
		return false, `O portal se refaz em {relogio(Config.PAUSA - (agora - terminou))}`
	end
	return true, ""
end

local passo: () -> ()
local function entrar(player: Player): (boolean, string)
	if fase ~= "inscricao" and fase ~= "fechado" then
		return false, "Há uma subida em andamento. Espere ela terminar."
	elseif #atletas >= Config.MAXIMO then
		return false, "A Escadaria está cheia"
	end
	local pode, motivo = Competicoes.podeCompetir(player)
	if not pode then
		return false, motivo
	end
	if fase == "fechado" then
		local agora = Workspace:GetServerTimeNow()
		pode, motivo = podeAbrir(agora)
		if not pode then
			return false, motivo
		end
		extra = agora
		passo()
	end
	local personagem = player.Character :: Model
	local raiz = personagem:FindFirstChild("HumanoidRootPart") :: BasePart
	local humanoid = personagem:FindFirstChildOfClass("Humanoid") :: Humanoid
	local a: Atleta = { player = player, nome = player.DisplayName, volta = CFrame.new(raiz.Position - Vector3.new(0, humanoid.HipHeight + raiz.Size.Y / 2, 0)) * raiz.CFrame.Rotation,
		raia = raiaLivre(), metros = 0, maior = 0, quando = 0, conexoes = {} }
	table.insert(a.conexoes, humanoid.Died:Connect(function()
		tirar(player, false)
	end))
	table.insert(a.conexoes, player.CharacterRemoving:Connect(function()
		tirar(player, false)
	end))
	table.insert(atletas, a)
	player:SetAttribute("Competindo", "Escadaria")
	Competicoes.levar(player, Config.ponto(a.raia, 0) + Config.PREPARO)
	Olimpo.enviar(player, "Prova", { t = "fase", titulo = Config.NOME, sub = "Espere a largada na plataforma", ate = Workspace:GetAttribute("EscadariaAte"), prova = "Escadaria", pode_sair = true })
	return true, "Você está na largada"
end

local function placar()
	table.sort(atletas, function(x: Atleta, y: Atleta)
		if x.maior ~= y.maior then
			return x.maior > y.maior
		end
		return x.quando < y.quando -- empate: quem chegou antes naquela altura
	end)
	local linhas = {}
	local publico = {}
	for k, a in atletas do
		local e = Marchas.estado(a.player)
		linhas[k] = { id = a.player.UserId, nome = a.nome, celulas = { string.format("%.1f", a.maior), tostring(if e then e.quedas else 0) } }
		if k <= 3 then
			table.insert(publico, `{a.nome} {math.floor(a.maior)} m`)
		end
	end
	Workspace:SetAttribute("EscadariaPlacar", if #publico > 0 then table.concat(publico, "  |  ") else nil)
	enviar({ t = "placar", colunas = COLUNAS, linhas = linhas })
	return linhas
end

-- a maior altura vale (escorregar depois não tira)
local function medir()
	for _, a in atletas do
		local e = Marchas.estado(a.player)
		if e and e.dist > a.maior then
			a.maior, a.quando = e.dist, os.clock()
		end
	end
end

local function premiar()
	medir()
	local linhas = placar()
	local total = #atletas
	for k, a in atletas do
		local metros = math.floor(a.maior * 10) / 10
		local premio = 0
		if metros > 0 then
			if os.clock() - (pagou[a.player] or -math.huge) >= Config.DESCANSO then
				pagou[a.player] = os.clock()
				premio = math.floor(metros) * Config.POR_METRO
			end
			if total >= 2 then
				premio += Config.PREMIOS[k] or 0
				if k == 1 then
					Recordes.contar(a.player, "vitorias")
				end
			end
			if premio > 0 then
				Economia.darDinheiro(a.player, premio)
			end
			Recordes.contar(a.player, "provaEscadaria")
			Recordes.contar(a.player, "provas")
			linhas[k].recorde = Recordes.marcar(a.player, "Escadaria", metros)
		end
		linhas[k].posicao, linhas[k].premio = k, premio
		-- desce da escada para o Terraço da Glória: os três primeiros no pódio, os outros em volta
		Marchas.parar(a.player)
		Competicoes.levar(a.player, require(script.Parent:WaitForChild("EscadariaObra")).lugarFinal(k))
	end
	enviar({ t = "podio", titulo = Config.NOME, colunas = COLUNAS, linhas = linhas })
	if atletas[1] and atletas[1].maior > 0 then
		anunciar(`{atletas[1].nome} venceu a Escadaria do Olimpo: {math.floor(atletas[1].maior)} m!`)
	end
end

local function faseDoRelogio(agora: number, inicio: number): (string, number)
	local ate = inicio
	for _, f in { { "inscricao", Config.INSCRICAO }, { "preparar", Config.PREPARAR }, { "prova", Config.DURACAO }, { "resultado", Config.RESULTADO } } do
		ate += f[2] :: number
		if agora < ate then
			return f[1] :: string, ate
		end
	end
	return "fechado", inicio + Config.CICLO
end

local ultimoPlacar = 0
local contou = 0
passo = function()
	local agora = Workspace:GetServerTimeNow()
	local inicio = Config.inicio(agora)
	local comecou = extra
	if comecou then
		if agora - comecou < Config.total() then
			inicio = comecou
		else
			extra = nil
		end
	end
	local nova, ate = faseDoRelogio(agora, inicio)
	if nova ~= "inscricao" and nova ~= "fechado" and (#atletas == 0 or fase == "fechado") then
		nova = "fechado" -- ninguém entrou (ou todos saíram; ou o servidor nasceu no meio da volta)
		extra = nil
	end
	if nova == "fechado" then
		ate = Config.inicio(agora) + Config.CICLO
	end
	if nova == "preparar" and nova == fase then
		local resta = math.ceil(ate - agora)
		if resta <= 3 and resta >= 1 and resta ~= contou then
			contou = resta
			enviar({ t = "contagem", texto = tostring(resta) })
		end
	elseif nova == "prova" and nova == fase then
		medir()
		if agora - ultimoPlacar > 1 then
			ultimoPlacar = agora
			placar()
		end
	end
	if Workspace:GetAttribute("EscadariaAte") ~= ate then
		Workspace:SetAttribute("EscadariaAte", ate)
	end
	if nova == fase then
		return
	end
	fase = nova
	Workspace:SetAttribute("EscadariaFase", nova)
	if nova == "inscricao" then
		anunciar("A Escadaria do Olimpo abriu! Entre pelo Portal do Olimpo ou no menu Olimpo.")
	elseif nova == "preparar" then
		for _, a in atletas do
			Marchas.comecar(a.player, "escadaria", a.raia, Config.TRECHOS, "mundo")
		end
		enviar({ t = "fase", titulo = Config.NOME, sub = `{Config.CARGA} kg para todos. Alterne A e D no ritmo`, ate = ate, prova = "Escadaria" })
	elseif nova == "prova" then
		contou = 0
		for _, a in atletas do
			Marchas.valer(a.player, true)
		end
		enviar({ t = "contagem", texto = "SUBA!" })
		enviar({ t = "fase", titulo = Config.NOME, sub = "Suba o máximo que conseguir", ate = ate, prova = "Escadaria" })
	elseif nova == "resultado" then
		premiar()
	elseif nova == "fechado" then
		terminou = agora
		for _, a in table.clone(atletas) do
			tirar(a.player, true)
		end
		Workspace:SetAttribute("EscadariaPlacar", nil)
	end
end

-- o painel do Portal (na praça) e o da plataforma: a fase, o tempo e os recordes
local function escreverPaineis()
	local agora = Workspace:GetServerTimeNow()
	local ate = Workspace:GetAttribute("EscadariaAte")
	local resta = relogio(if typeof(ate) == "number" then ate - agora else 0)
	local linha
	if fase == "inscricao" then
		linha = `ABERTA! A largada é em {resta}`
	elseif fase == "fechado" then
		linha = if podeAbrir(agora) then `Entre e abra uma subida agora\nSubida mundial em {resta}` else `Subida mundial em {resta}`
	else
		linha = "Subida em andamento\n" .. ((Workspace:GetAttribute("EscadariaPlacar") :: any) or "")
	end
	local partes = { "ESCADARIA DO OLIMPO", linha }
	for k, l in Recordes.top("Escadaria", "geral") do
		if k <= 3 then
			table.insert(partes, `{k}. {l.nome}   {l.valor} m`)
		end
	end
	local texto = table.concat(partes, "\n")
	for _, t in textos do
		if t.Text ~= texto then
			t.Text = texto
		end
	end
end

function Escadaria.iniciar()
	local obra = require(script.Parent:WaitForChild("EscadariaObra"))
	local prompt, volta
	textos, prompt, volta = obra.construir()
	prompt.Triggered:Connect(function(player: Player)
		local ok, texto = entrar(player)
		if not ok then
			Economia.notificar(player, texto, Color3.fromRGB(255, 120, 90))
		end
	end)
	volta.Triggered:Connect(function(player: Player)
		if fase == "inscricao" then
			tirar(player, true)
		end
	end)
	Workspace:SetAttribute("EscadariaFase", "fechado")
	task.spawn(function()
		while true do
			local ok, erro = pcall(escreverPaineis)
			if not ok then
				warn("[Escadaria]", erro)
			end
			task.wait(1)
		end
	end)
	Olimpo.registrar("escadaria", {
		entrar = function(player: Player)
			return entrar(player)
		end,
		sair = function(player: Player)
			if player:GetAttribute("Competindo") == "Escadaria" and fase == "inscricao" then
				tirar(player, true)
				return true, "Você saiu"
			end
			return false, "Agora não dá"
		end,
		testar = function(player: Player)
			if not RunService:IsStudio() then
				return false, "Só no Studio"
			end
			extra = Workspace:GetServerTimeNow() - (Config.INSCRICAO - 6)
			passo()
			return entrar(player)
		end,
	})
	Players.PlayerRemoving:Connect(function(player: Player)
		pagou[player] = nil
		tirar(player, false)
	end)
	task.spawn(function()
		while true do
			local ok, erro = pcall(passo)
			if not ok then
				warn("[Escadaria]", erro)
			end
			task.wait(0.2)
		end
	end)
end

return Escadaria
