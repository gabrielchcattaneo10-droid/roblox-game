--!strict
-- O MOTOR DAS PROVAS: tudo o que as quatro modalidades têm em comum, na prova individual e na competição oficial.
-- Uma SESSÃO é uma prova acontecendo numa sala (Salas.luau): quem está nela, levar e devolver os atletas, placar,
-- prêmio, recorde. A regra de cada prova está no arquivo dela, que devolve:
--   montar()             constrói o que é dela e registra a arena em Salas
--   chegada(k, s)        onde o atleta k espera; rodar(s) a prova inteira, devolvendo os títulos do placar
-- Quem abre uma sessão: o painel (individual, aqui mesmo) ou o calendário (src/server/Oficial.luau).
-- Os rivais (Rivais.luau) entram na lista de atletas como qualquer um; a.bot diz quem é.
-- Atributos do jogador: Competindo = id da prova (nenhum outro sistema o tira do lugar), ProvaModo e ProvaSala.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Competicoes"))
local Eventos = require(Shared:WaitForChild("Eventos"))
local Complexo = require(Shared:WaitForChild("Complexo"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Economia = require(script.Parent:WaitForChild("Economia"))
local Recordes = require(script.Parent:WaitForChild("Recordes"))
local Olimpo = require(script.Parent:WaitForChild("Olimpo"))
local Barra = require(script.Parent:WaitForChild("Barra"))
local Salas = require(script.Parent:WaitForChild("Salas"))
local Rivais = require(script.Parent:WaitForChild("Rivais"))

local Competicoes = {}

export type Atleta = {
	player: any, -- Player ou rival
	bot: Eventos.Nivel?, -- o nível do rival (nil = gente)
	nome: string,
	volta: CFrame,
	marca: number, -- a marca final (vira recorde)
	posicao: number,
	celulas: { string }, -- o que aparece no placar
	conexoes: { RBXScriptConnection },
	[string]: any,
}
export type Sessao = {
	id: string,
	modo: string, -- "individual" ou "oficial"
	titulo: string,
	sala: number,
	desloca: Vector3, -- da arena de verdade até a sala
	arena: Model,
	atletas: { Atleta },
	comecou: boolean,
	fim: boolean,
	nivel: number?,
	[string]: any,
}
export type Prova = {
	chegada: (k: number, s: Sessao) -> CFrame,
	montar: () -> (),
	rodar: (s: Sessao) -> { string },
	limpar: ((s: Sessao) -> ())?,
}

local VERMELHO, OURO = Color3.fromRGB(255, 120, 90), Color3.fromRGB(255, 206, 96)

local provas: { [string]: Prova } = {}
local sessoes: { Sessao } = {}
local ultimaVisita: { [Player]: number } = {}
local ultimoPremio: { [Player]: { [string]: number } } = {}

local function raizDe(player: any): BasePart?
	local raiz = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return if raiz and raiz:IsA("BasePart") then raiz else nil
end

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
function Competicoes.levar(player: any, cf: CFrame)
	local personagem = player.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	local raiz = raizDe(player)
	if personagem and humanoid and raiz then
		-- quem acabou de largar um aparelho é posto de pé pela própria tela (barra.client): que seja no lugar certo.
		-- Tem de ser antes da espera de baixo, senão a tela o deixa na arena
		personagem:SetAttribute("SairPara", cf + Vector3.new(0, humanoid.HipHeight + raiz.Size.Y / 2 + 0.05, 0))
	end
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 5)
	end)
	personagem = player.Character -- (pode ter mudado na espera)
	humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	raiz = raizDe(player)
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
function Competicoes.fase(s: Sessao, titulo: string, sub: string, segundos: number?)
	Competicoes.enviar(s, { t = "fase", titulo = titulo, sub = sub, ate = if segundos then Workspace:GetServerTimeNow() + segundos else nil, prova = s.id, modo = s.modo })
end
-- 3, 2, 1 e a palavra da largada
function Competicoes.contagem(s: Sessao, palavra: string)
	for k = 3, 1, -1 do
		Competicoes.enviar(s, { t = "contagem", texto = tostring(k) })
		task.wait(1)
	end
	Competicoes.enviar(s, { t = "contagem", texto = palavra })
end

function Competicoes.tem(s: Sessao, a: Atleta): boolean
	return table.find(s.atletas, a) ~= nil
end
local function gente(s: Sessao): number
	local n = 0
	for _, a in s.atletas do
		n += if a.bot then 0 else 1
	end
	return n
end

local function linhasDe(s: Sessao): { any }
	local linhas = {}
	for _, a in s.atletas do
		table.insert(linhas, { id = a.player.UserId, nome = a.nome, celulas = a.celulas, rival = a.bot ~= nil })
	end
	return linhas
end
function Competicoes.placar(s: Sessao, colunas: { string })
	Competicoes.enviar(s, { t = "placar", colunas = colunas, linhas = linhasDe(s) })
end

-- o painel de uma raia na própria arena (ComplexoObra.painelRaia): nome, carga e as três luzes do juiz
function Competicoes.painel(s: Sessao, raia: number, nome: string?, linha: string?, luzes: { boolean }?)
	local painel = s.arena:FindFirstChild("PainelRaia" .. raia, true)
	if not painel then
		return
	end
	for _, t in painel:QueryDescendants("TextLabel") do
		local texto = if t.Name == "Nome" then nome elseif t.Name == "Linha" then linha else nil
		if texto then
			(t :: TextLabel).Text = texto
		end
	end
	if luzes then
		for k = 1, 3 do
			local luz = painel:FindFirstChild("Luz" .. k) :: BasePart?
			if luz then
				local v = luzes[k]
				luz.Color = if v == nil then Color3.fromRGB(58, 50, 46) elseif v then Color3.fromRGB(255, 246, 224) else Color3.fromRGB(196, 40, 36)
				luz.Material = if v == nil then Enum.Material.SmoothPlastic else Enum.Material.Neon
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------
-- SESSÕES
local function novaSessao(id: string, modo: string, titulo: string): Sessao?
	local sala, arena = Salas.abrir(id)
	if not sala or not arena then
		return nil
	end
	local s: Sessao = { id = id, modo = modo, titulo = titulo, sala = sala, desloca = Salas.desloca(id, sala), arena = arena, atletas = {}, comecou = false, fim = false }
	table.insert(sessoes, s)
	return s
end
Competicoes.novaSessao = novaSessao

local function soltar(a: Atleta)
	for _, c in a.conexoes do
		c:Disconnect()
	end
	if Barra.estaNoAparelho(a.player) then
		Barra.sairDe(a.player)
	end
	if a.bot then
		Rivais.mandarEmbora(a.player)
		return
	end
	local raiz = raizDe(a.player)
	if raiz then
		raiz.Anchored = false
	end
	for _, nome in { "Competindo", "ProvaModo", "ProvaSala" } do
		a.player:SetAttribute(nome, nil)
	end
	Olimpo.enviar(a.player, "Prova", { t = "fim" })
end

-- tira um atleta (saiu, morreu, caiu a conexão). A prova confere com Competicoes.tem e segue sem ele; quando não sobra
-- gente, os rivais vão embora também e a prova termina
local function tirar(s: Sessao, player: any, devolver: boolean)
	for k, a in s.atletas do
		if a.player == player then
			table.remove(s.atletas, k)
			if s.aoSair then
				s.aoSair(a)
			end
			soltar(a)
			if devolver and not a.bot then
				Competicoes.levar(player, a.volta)
			end
			break
		end
	end
	if gente(s) == 0 then
		for _, a in table.clone(s.atletas) do
			table.remove(s.atletas, 1)
			if s.aoSair then
				s.aoSair(a)
			end
			soltar(a)
		end
	end
end
Competicoes.tirar = tirar

local function novoAtleta(player: any, volta: CFrame, bot: Eventos.Nivel?): Atleta
	return { player = player, bot = bot, nome = player.DisplayName, volta = volta, marca = 0, posicao = 1, celulas = {}, conexoes = {} }
end

-- põe um jogador na sessão e na área de espera (só antes de começar: ninguém entra no meio)
function Competicoes.inscrever(s: Sessao, player: Player): (boolean, string)
	if s.comecou or #s.atletas >= Eventos.POR_ID[s.id].maximo then
		return false, "Esta prova já começou"
	end
	local pode, motivo = Competicoes.podeCompetir(player)
	if not pode then
		return false, motivo
	end
	local raiz = raizDe(player) :: BasePart
	local humanoid = (player.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
	local a = novoAtleta(player, CFrame.new(raiz.Position - Vector3.new(0, humanoid.HipHeight + raiz.Size.Y / 2, 0)) * raiz.CFrame.Rotation)
	table.insert(a.conexoes, humanoid.Died:Connect(function()
		tirar(s, player, false)
	end))
	table.insert(a.conexoes, player.CharacterRemoving:Connect(function()
		tirar(s, player, false)
	end))
	table.insert(s.atletas, a)
	player:SetAttribute("ProvaModo", s.modo)
	player:SetAttribute("ProvaSala", s.sala)
	player:SetAttribute("Competindo", s.id)
	Competicoes.levar(player, provas[s.id].chegada(#s.atletas, s) + s.desloca)
	return true, "Você está na arena"
end

local function chamarRivais(s: Sessao, player: Player)
	local nivel = Eventos.NIVEIS[s.nivel :: number]
	local perfil = Dados.obter(player)
	for k = 1, math.min(#Eventos.RIVAIS[s.id], Eventos.POR_ID[s.id].maximo - 1) do
		local bot = Rivais.trazer(s.id, k, nivel, if perfil then perfil.xp else {}, provas[s.id].chegada(k + 1, s) + s.desloca)
		if gente(s) == 0 then -- (desistiu enquanto eles chegavam)
			Rivais.mandarEmbora(bot)
			return
		end
		table.insert(s.atletas, novoAtleta(bot, CFrame.identity, nivel))
	end
end

-- coloca as posições pela marca (empate: quem vem primeiro em "antes")
function Competicoes.classificar(lista: { Atleta }, antes: ((Atleta, Atleta) -> boolean)?)
	table.sort(lista, function(x: Atleta, y: Atleta)
		if x.marca ~= y.marca then
			return x.marca > y.marca
		end
		return if antes then antes(x, y) else x.player.UserId > y.player.UserId
	end)
	for k, a in lista do
		a.posicao = k
	end
end

-- prêmio da prova individual: pela colocação no nível; repetir logo em seguida vale menos; a primeira vitória, bônus
local function premioIndividual(s: Sessao, a: Atleta): (number, string?)
	local n = s.nivel :: number
	local nivel = Eventos.NIVEIS[n]
	local premio = nivel.premios[a.posicao] or 0
	local dele = ultimoPremio[a.player] or {}
	ultimoPremio[a.player] = dele
	if os.clock() - (dele[s.id] or -math.huge) < Eventos.DESCANSO_PREMIO then
		premio = math.floor(premio * Eventos.REPETIDO)
	else
		dele[s.id] = os.clock()
	end
	local perfil = Dados.obter(a.player)
	local vencido = if perfil then perfil.contadores[Eventos.contador(s.id)] or 0 else 0
	if a.posicao == 1 and n > vencido then
		Recordes.contar(a.player, Eventos.contador(s.id), n - vencido)
		a.player:SetAttribute("Nivel_" .. s.id, n)
		premio += nivel.estreia
		local proximo = Eventos.NIVEIS[n + 1]
		return premio, if proximo then `Nível {nivel.nome} vencido. {proximo.nome} liberado!` else "Você venceu o último nível desta prova!"
	end
	return premio, nil
end

local function premiar(s: Sessao, colunas: { string }): { any }
	local disputa = gente(s) >= 2
	table.sort(s.atletas, function(x: Atleta, y: Atleta)
		if x.posicao ~= y.posicao then
			return x.posicao < y.posicao
		end
		return x.marca > y.marca
	end)
	local linhas = {}
	for _, a in s.atletas do
		local premio, extra = 0, nil
		if a.marca > 0 and not a.bot then
			if s.modo == "individual" then
				premio, extra = premioIndividual(s, a)
			else
				local valeu = disputa and a.disputou ~= false
				premio = Config.PARTICIPACAO + (if valeu then Eventos.POR_ID[s.id].premios[a.posicao] or 0 else 0)
				Recordes.contar(a.player, "oficial" .. s.id)
				if a.posicao == 1 and valeu then
					Recordes.contar(a.player, "vitorias")
				end
			end
			Economia.darDinheiro(a.player, premio)
			Recordes.contar(a.player, "prova" .. s.id)
			Recordes.contar(a.player, "provas")
			a.recorde = Recordes.marcar(a.player, s.id, a.marca)
			Dados.salvarEmBreve(a.player)
		end
		table.insert(linhas, { id = a.player.UserId, nome = a.nome, celulas = a.celulas, posicao = a.posicao, premio = premio, recorde = a.recorde == true,
			grupo = a.grupo, rival = a.bot ~= nil, marca = a.marca, extra = extra })
	end
	return linhas
end

-- roda a prova até o fim (com os atletas já na sessão). Devolve o resultado, ou nil se não sobrou ninguém ou deu erro.
-- "aoMudar" avisa o calendário: "InProgress" e "Results".
function Competicoes.executar(s: Sessao, aoMudar: ((fase: string, linhas: { any }?) -> ())?): { any }?
	local prova = provas[s.id]
	local avisar = aoMudar or function() end
	s.comecou = true
	local linhas: { any }? = nil
	if gente(s) > 0 then
		avisar("InProgress")
		local ok, colunas = pcall(prova.rodar, s)
		if ok and gente(s) > 0 then
			local prontas = premiar(s, colunas)
			linhas = prontas
			avisar("Results", prontas)
			Competicoes.enviar(s, { t = "podio", titulo = s.titulo, colunas = colunas, linhas = prontas, modo = s.modo, nivel = s.nivel })
			for _, l in prontas do
				local a = l.extra and Players:GetPlayerByUserId(l.id)
				if a then
					Economia.notificar(a, l.extra, OURO)
				end
			end
			task.wait(Eventos.RESULTADO)
		elseif not ok then
			warn("[Competicoes]", s.id, colunas)
			for _, a in s.atletas do
				if not a.bot then
					Economia.notificar(a.player, "A prova foi interrompida por um erro. Nada foi perdido.", VERMELHO)
				end
			end
		end
	end
	Competicoes.encerrar(s)
	return linhas
end

function Competicoes.encerrar(s: Sessao)
	if s.fim then
		return
	end
	s.fim = true
	for _, a in table.clone(s.atletas) do
		if not a.bot then
			tirar(s, a.player, true)
		end
	end
	local prova = provas[s.id]
	if prova.limpar then
		pcall(prova.limpar, s)
	end
	Salas.fechar(s.id, s.sala)
	local k = table.find(sessoes, s)
	if k then
		table.remove(sessoes, k)
	end
end

---------------------------------------------------------------------------------------------------------------
-- PROVA INDIVIDUAL: abre na hora, com três rivais do nível pedido
local function individual(player: Player, id: any, n: any): (boolean, string)
	if typeof(id) ~= "string" or not provas[id] then
		return false, "Prova desconhecida"
	end
	local perfil = Dados.obter(player)
	if typeof(n) ~= "number" or not Eventos.NIVEIS[n] or not perfil then
		return false, "Nível desconhecido"
	elseif n > Eventos.liberado(perfil.contadores[Eventos.contador(id)] or 0) then
		return false, "Vença o nível anterior primeiro"
	end
	local pode, motivo = Competicoes.podeCompetir(player)
	if not pode then
		return false, motivo
	end
	local s = novaSessao(id, "individual", Eventos.POR_ID[id].individual)
	if not s then
		return false, "Todas as arenas estão ocupadas. Tente daqui a pouco."
	end
	s.nivel = n
	local ok, texto = Competicoes.inscrever(s, player)
	if not ok then
		Competicoes.encerrar(s)
		return false, texto
	end
	task.spawn(function()
		Competicoes.fase(s, s.titulo, `Nível {Eventos.NIVEIS[n].nome}. Os rivais estão chegando`, Config.PREPARO)
		local inicio = os.clock()
		local certo, erro = pcall(chamarRivais, s, player)
		if not certo then
			warn("[Competicoes] rivais", erro)
		end
		task.wait(math.max(1, Config.PREPARO - (os.clock() - inicio)))
		Competicoes.executar(s)
	end)
	return true, "Boa prova!"
end
Competicoes.individual = individual

local function publicarNiveis(player: Player)
	local perfil = Dados.obter(player)
	if perfil then
		for _, m in Eventos.LISTA do
			player:SetAttribute("Nivel_" .. m.id, perfil.contadores[Eventos.contador(m.id)] or 0)
		end
	end
end

-- ninguém de fora pisa no campo durante uma prova: volta para o lugar de quem assiste
local function guardarCampos()
	for _, s in sessoes do
		local campo, lugar = Complexo.CAMPO[s.id], Complexo.ASSISTIR[s.id]
		if s.sala == 0 and campo then
			for _, player in Players:GetPlayers() do
				local raiz = raizDe(player)
				if raiz and not player:GetAttribute("Competindo") and not player:GetAttribute("NoEvento") then
					local p = raiz.Position
					if p.X > campo[1] and p.X < campo[2] and p.Z > campo[3] and p.Z < campo[4] and math.abs(p.Y - Complexo.Y) < 40 then
						if Barra.estaNoAparelho(player) then
							Barra.sairDe(player)
						end
						Competicoes.levar(player, lugar)
						Economia.notificar(player, "O campo é só dos atletas durante a prova", VERMELHO)
					end
				end
			end
		end
	end
end

function Competicoes.iniciar()
	require(script.Parent:WaitForChild("ComplexoObra")).construir()
	for _, m in Eventos.LISTA do
		local prova = require(script.Parent:WaitForChild(m.id)) :: any
		provas[m.id] = prova
		prova.montar()
	end
	Olimpo.registrar("competicoes", {
		individual = individual,
		-- leva para a plateia da prova (ou para a praça, se "id" for "Portal")
		assistir = function(player: Player, id: any)
			local lugar = if id == "Portal" then CFrame.new(Complexo.PORTAL - Vector3.new(22, 0, 0)) * CFrame.Angles(0, -math.pi / 2, 0)
				elseif typeof(id) == "string" then Complexo.ASSISTIR[id]
				else nil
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
			for _, s in sessoes do
				for _, a in s.atletas do
					if a.player == player then
						tirar(s, player, true)
						return true, "Você deixou a prova"
					end
				end
			end
			return false, "Você não está em uma prova"
		end,
	})
	Dados.aoCarregar(publicarNiveis)
	for _, player in Players:GetPlayers() do
		publicarNiveis(player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		ultimaVisita[player] = nil
		ultimoPremio[player] = nil
		for _, s in table.clone(sessoes) do
			for _, a in s.atletas do
				if a.player == player then
					tirar(s, player, false)
					break
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			guardarCampos()
		end
	end)
end

return Competicoes
