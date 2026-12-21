--!strict
-- RANKING DE FORÇA: os jogadores mais fortes (força total = soma da força de todos os músculos, a mesma conta do
-- cartão "Força total" da tela) escritos no pergaminho do vestíbulo ("PergaminhoRanking", src/server/Ambiente.luau).
-- A força de cada jogador vai para um OrderedDataStore com a chave = UserId (só o servidor escreve). O pergaminho
-- junta o que está salvo com quem está no servidor agora (o valor ao vivo vale mais) e se atualiza sozinho.
-- Sem DataStore (Studio sem acesso à API) o ranking mostra só quem está no servidor.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Musculos = require(Shared:WaitForChild("Musculos"))
local Loja = require(Shared:WaitForChild("Loja"))
local Dados = require(script.Parent:WaitForChild("Dados"))

local Ranking = {}

local LINHAS = 10
local ATUALIZAR_SEGUNDOS = 30 -- ler o ranking salvo e redesenhar (quem entra aparece na hora)
local SALVAR_SEGUNDOS = 120 -- gravar a força de quem está jogando (só se mudou)

local TINTA = Color3.fromRGB(70, 42, 22)
local MEDALHAS = { Color3.fromRGB(200, 150, 30), Color3.fromRGB(130, 130, 140), Color3.fromRGB(150, 90, 45) }

local store: OrderedDataStore? = nil
do
	local ok, resultado = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, "RankingForca_v1")
	if ok then
		store = resultado
	else
		warn("[Ranking] sem OrderedDataStore:", resultado)
	end
end

-- força total do perfil (inteiro, para o OrderedDataStore)
function Ranking.forcaTotal(xp: { [string]: number }): number
	local total = 0
	for _, musculo in Musculos.LISTA do
		total += Musculos.forca(xp[musculo] or 0)
	end
	return math.floor(total)
end

local gravado: { [number]: number } = {} -- último valor salvo de cada UserId (para não gravar à toa)

local function gravar(player: Player)
	local perfil = Dados.obter(player)
	local ds = store
	if not perfil or not ds then
		return
	end
	local valor = Ranking.forcaTotal(perfil.xp)
	local id = player.UserId
	if id <= 0 or gravado[id] == valor then -- UserId negativo = jogador de teste do Studio
		return
	end
	local ok, erro = pcall(function()
		ds:UpdateAsync(tostring(id), function()
			return valor
		end)
	end)
	if ok then
		gravado[id] = valor
	else
		warn("[Ranking] não salvou a força de", player.Name, erro)
	end
end

-- nomes de quem não está no servidor (um pedido por UserId, guardado)
local nomes: { [number]: string } = {}
local function nomeDe(id: number): string
	local salvo = nomes[id]
	if salvo then
		return salvo
	end
	local ok, nome = pcall(Players.GetNameFromUserIdAsync, Players, id)
	local resultado = if ok and nome then nome else "Atleta " .. id
	nomes[id] = resultado
	return resultado
end

type Linha = { id: number, nome: string, forca: number }

local function lista(): { Linha }
	local porId: { [number]: Linha } = {}
	local ds = store
	if ds then
		local ok, paginas = pcall(ds.GetSortedAsync, ds, false, LINHAS)
		if ok and paginas then
			for _, item in (paginas :: DataStorePages):GetCurrentPage() do
				local id = tonumber(item.key)
				if id and type(item.value) == "number" then
					porId[id] = { id = id, nome = "", forca = item.value }
				end
			end
		elseif not ok then
			warn("[Ranking] não leu o ranking:", paginas)
		end
	end
	for _, player in Players:GetPlayers() do
		local perfil = Dados.obter(player)
		if perfil then
			nomes[player.UserId] = player.DisplayName
			porId[player.UserId] = { id = player.UserId, nome = "", forca = Ranking.forcaTotal(perfil.xp) }
		end
	end
	local linhas: { Linha } = {}
	for _, l in porId do
		table.insert(linhas, l)
	end
	table.sort(linhas, function(a, b)
		return a.forca > b.forca
	end)
	for i = #linhas, LINHAS + 1, -1 do
		linhas[i] = nil
	end
	for _, l in linhas do
		l.nome = nomeDe(l.id)
	end
	return linhas
end

-- monta o texto da folha: título, filete, cabeçalho e as linhas (devolve os rótulos de cada linha)
type Rotulos = { posicao: TextLabel, nome: TextLabel, forca: TextLabel }
local function montarFolha(folha: BasePart): { Rotulos }
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Ranking"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0.6
	local function texto(props: { [string]: any }): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.Antique
		t.TextColor3 = TINTA
		t.TextScaled = true
		for k, v in props do
			(t :: any)[k] = v
		end
		t.Parent = gui
		return t
	end
	texto({ Text = "OS MAIS FORTES", Position = UDim2.fromScale(0.06, 0.03), Size = UDim2.fromScale(0.88, 0.11) })
	texto({ Text = "~ ranking de força ~", Position = UDim2.fromScale(0.2, 0.135), Size = UDim2.fromScale(0.6, 0.045), TextColor3 = Color3.fromRGB(120, 80, 45) })
	local filete = Instance.new("Frame")
	filete.Position = UDim2.fromScale(0.08, 0.19)
	filete.Size = UDim2.new(0.84, 0, 0, 4)
	filete.BackgroundColor3 = Color3.fromRGB(150, 100, 50)
	filete.BorderSizePixel = 0
	filete.Parent = gui
	local topo, altura = 0.215, 0.073
	local rotulos: { Rotulos } = {}
	for i = 1, LINHAS do
		local y = topo + (i - 1) * altura
		local cor = MEDALHAS[i] or TINTA
		table.insert(rotulos, {
			posicao = texto({ Text = i .. ".", Position = UDim2.fromScale(0.07, y), Size = UDim2.fromScale(0.1, altura * 0.85), TextColor3 = cor, TextXAlignment = Enum.TextXAlignment.Right }),
			nome = texto({ Text = "", Position = UDim2.fromScale(0.2, y), Size = UDim2.fromScale(0.5, altura * 0.85), TextColor3 = cor, TextXAlignment = Enum.TextXAlignment.Left }),
			forca = texto({ Text = "", Position = UDim2.fromScale(0.68, y), Size = UDim2.fromScale(0.25, altura * 0.85), TextColor3 = cor, TextXAlignment = Enum.TextXAlignment.Right }),
		})
	end
	texto({ Text = "força total (soma de todos os músculos)", Position = UDim2.fromScale(0.1, 0.95), Size = UDim2.fromScale(0.8, 0.035), TextColor3 = Color3.fromRGB(120, 80, 45) })
	gui.Parent = folha
	return rotulos
end

local function desenhar(rotulos: { Rotulos }, linhas: { Linha })
	for i, r in rotulos do
		local l = linhas[i]
		r.nome.Text = if l then l.nome else "—"
		r.forca.Text = if l then Loja.formatar(l.forca) else ""
	end
end

local rotulosFolha: { Rotulos }? = nil
local function redesenhar()
	local rotulos = rotulosFolha
	if rotulos then
		desenhar(rotulos, lista())
	end
end

function Ranking.iniciar()
	-- grava ao sair e de tempos em tempos (Dados ainda tem o perfil no PlayerRemoving)
	Players.PlayerRemoving:Connect(gravar)
	task.spawn(function()
		while true do
			task.wait(SALVAR_SEGUNDOS)
			for _, player in Players:GetPlayers() do
				task.spawn(gravar, player)
				task.wait(0.5)
			end
		end
	end)
	task.spawn(function()
		local folha: BasePart?
		for _ = 1, 60 do
			local achada = Workspace:FindFirstChild("PergaminhoRanking", true)
			if achada and achada:IsA("BasePart") then
				folha = achada
				break
			end
			task.wait(0.5)
		end
		if not folha then
			warn("[Ranking] sem o pergaminho no mapa")
			return
		end
		rotulosFolha = montarFolha(folha)
		while true do
			redesenhar()
			task.wait(ATUALIZAR_SEGUNDOS)
		end
	end)
	-- quem entra já fica salvo e aparece no pergaminho
	Dados.aoCarregar(function(player: Player)
		gravar(player)
		redesenhar()
	end)
end

assert(Ranking.forcaTotal({}) == math.floor(Musculos.FORCA_INICIAL * #Musculos.LISTA), "Ranking: força total")

return Ranking
