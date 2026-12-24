--!strict
-- PAINEL DO OLIMPO (janela "Olimpo" de interface.client): as duas categorias lado a lado, sem misturar.
--   PROVAS INDIVIDUAIS     sempre abertas: escolher o nível dos rivais e competir na hora;
--   COMPETIÇÕES OFICIAIS   com hora marcada: fase, relógio, inscritos, prêmios, recordes e edições anteriores.
-- À esquerda a lista, à direita a ficha da que foi escolhida. Quem confere tudo é o servidor (OlimpoAcao).
-- O estado das oficiais vem dos atributos Workspace.Oficial_<id>* (src/server/Oficial.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Competicoes"))
local Eventos = require(Shared:WaitForChild("Eventos"))
local Loja = require(Shared:WaitForChild("Loja"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local COR, IMG, novo, rotulo, titulo, botao, icone = Estilo.COR, Estilo.IMG, Estilo.novo, Estilo.rotulo, Estilo.titulo, Estilo.botao, Estilo.icone

local OlimpoTela = {}
local player = Players.LocalPlayer
local ESQ, DIR = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

local function numero(v: number): string
	return if v % 1 == 0 then Loja.formatar(v) else string.format("%.1f", v)
end
local function resta(ate: any): string
	return if typeof(ate) == "number" then Eventos.relogio(ate - Workspace:GetServerTimeNow()) else ""
end
-- a hora do relógio de quem joga
local function horaLocal(utc: any): string
	return if typeof(utc) == "number" then DateTime.fromUnixTimestamp(math.floor(utc)):FormatLocalTime("HH:mm", "pt-br") else ""
end
local function oficial(id: string, campo: string): any
	return Workspace:GetAttribute("Oficial_" .. id .. campo)
end
local function inscrito(id: string): boolean
	local v = player:GetAttribute("Inscrito")
	return typeof(v) == "string" and table.find(v:split(","), id) ~= nil
end

function OlimpoTela.montar(corpo: Frame, aberta: () -> boolean, fechar: () -> (), aviso: (string, Color3?) -> ()): (id: string, modo: string) -> ()
	local acao = ReplicatedStorage:WaitForChild("OlimpoAcao") :: RemoteFunction
	local function pedir(sistema: string, qual: string, a: any?, b: any?): (boolean, any)
		local ok, certo, dados = pcall(function()
			return acao:InvokeServer(sistema, qual, a, b)
		end)
		return ok and certo == true, dados
	end
	local function mandar(fecha: boolean, sistema: string, qual: string, a: any?, b: any?)
		if fecha then
			fechar()
		end
		local ok, texto = pedir(sistema, qual, a, b)
		if typeof(texto) == "string" then
			aviso(texto, if ok then COR.verde else COR.vermelho)
		end
	end

	-- --------------------------------------------------------------- à esquerda: as duas listas
	local lista = novo("Frame", { Size = UDim2.new(0, 330, 1, 0), BackgroundTransparency = 1, Parent = corpo })
	local ficha = Estilo.painel({ Position = UDim2.fromOffset(344, 0), Size = UDim2.new(1, -344, 1, 0), Parent = corpo }, 10)
	local qualId, qualModo, qualNivel = "Powerlifting", "individual", 1
	local vez = 0
	local montarFicha: () -> ()
	type Item = { id: string, modo: string, botao: TextButton, marca: Frame, sub: TextLabel }
	local itens: { Item } = {}
	local function pintar()
		for _, i in itens do
			local ativo = i.id == qualId and i.modo == qualModo
			i.marca.BackgroundTransparency = if ativo then 0 else 0.75
			i.botao.BackgroundColor3 = if ativo then COR.bronzeEscuro else COR.fundoClaro
		end
	end
	local function escolher(id: string, modo: string)
		qualId, qualModo = id, modo
		local vencido = player:GetAttribute("Nivel_" .. id)
		qualNivel = Eventos.liberado(if typeof(vencido) == "number" then vencido else 0)
		pintar()
		montarFicha()
	end
	for bloco, modo in { "individual", "oficial" } do
		local y = (bloco - 1) * 268
		titulo({ Text = if bloco == 1 then "PROVAS INDIVIDUAIS" else "COMPETIÇÕES OFICIAIS", Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 24), TextXAlignment = ESQ, TextSize = 21, Parent = lista })
		rotulo({ Text = if bloco == 1 then "Sempre abertas, contra rivais" else "Com hora marcada, contra jogadores", Position = UDim2.fromOffset(0, y + 24), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = ESQ, TextColor3 = COR.apagado, TextSize = 15, Parent = lista })
		for k, m in Eventos.LISTA do
			local b = botao({ Position = UDim2.fromOffset(0, y + 48 + (k - 1) * 53), Size = UDim2.new(1, 0, 0, 48), Parent = lista }, COR.fundoClaro, function()
				escolher(m.id, modo)
			end)
			local marca = novo("Frame", { Position = UDim2.fromOffset(6, 8), Size = UDim2.new(0, 4, 1, -16), BackgroundColor3 = if bloco == 1 then COR.ouro else COR.vinho, BorderSizePixel = 0, ZIndex = 2, Parent = b })
			rotulo({ Text = if bloco == 1 then m.individual else m.oficial, Position = UDim2.fromOffset(20, 5), Size = UDim2.new(1, -30, 0, 21), TextXAlignment = ESQ, TextSize = 19, ZIndex = 2, Parent = b })
			local sub = rotulo({ Text = "", Position = UDim2.fromOffset(20, 26), Size = UDim2.new(1, -30, 0, 17), TextXAlignment = ESQ, TextColor3 = COR.apagado, TextSize = 14, ZIndex = 2, Parent = b })
			table.insert(itens, { id = m.id, modo = modo, botao = b, marca = marca, sub = sub })
		end
	end

	-- --------------------------------------------------------------- à direita: a ficha
	local miolo = novo("Frame", { Position = UDim2.fromOffset(18, 14), Size = UDim2.new(1, -36, 1, -28), BackgroundTransparency = 1, Parent = ficha })
	local vivo: { [string]: any } = {} -- o que muda a cada meio segundo na ficha oficial
	local function secao(texto: string, x: number, y: number, largura: number)
		titulo({ Text = texto, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(largura, 20), TextXAlignment = ESQ, TextSize = 17, Parent = miolo })
		novo("Frame", { Position = UDim2.fromOffset(x, y + 22), Size = UDim2.fromOffset(largura, 1), BackgroundColor3 = COR.bronze, BorderSizePixel = 0, Parent = miolo })
	end
	local function linha(pai: Instance, y: number, esquerda: string, direita: string, cor: Color3?)
		rotulo({ Text = esquerda, Position = UDim2.fromOffset(0, y), Size = UDim2.new(0.68, 0, 0, 19), TextXAlignment = ESQ, TextSize = 16, TextColor3 = cor or COR.texto, Parent = pai })
		rotulo({ Text = direita, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, y), Size = UDim2.new(0.32, -4, 0, 19), TextXAlignment = DIR, TextSize = 16, TextColor3 = COR.ouro, Parent = pai })
	end
	-- recordes: o meu e os três primeiros
	local function recordes(x: number, y: number, largura: number, minha: number)
		local m = Eventos.POR_ID[qualId]
		secao("RECORDES", x, y, largura)
		local q = novo("Frame", { Position = UDim2.fromOffset(x, y + 28), Size = UDim2.fromOffset(largura, 84), BackgroundTransparency = 1, Parent = miolo })
		task.spawn(function()
			local ok1, meus = pedir("recordes", "meus")
			local ok2, top = pedir("recordes", "top", m.id, "geral")
			if vez ~= minha then
				return
			end
			local meu = ok1 and typeof(meus) == "table" and meus[m.id]
			linha(q, 0, "Seu recorde", if meu then `{numero(meu)} {m.unidade}` else "nenhum", COR.marmore)
			for k = 1, 3 do
				local l = ok2 and typeof(top) == "table" and top[k]
				linha(q, 1 + k * 20, if l then `{k}. {l.nome}` else `{k}. vago`, if l then `{numero(l.valor)} {m.unidade}` else "", COR.apagado)
			end
		end)
	end

	local function fichaIndividual(minha: number)
		local m = Eventos.POR_ID[qualId]
		local vencido = player:GetAttribute("Nivel_" .. m.id)
		local venceu = if typeof(vencido) == "number" then vencido else 0
		local liberado = Eventos.liberado(venceu)
		titulo({ Text = Estilo.maiusculas(m.individual), Size = UDim2.new(1, 0, 0, 34), TextXAlignment = ESQ, TextSize = 29, Parent = miolo })
		rotulo({ Text = `{m.resumo} Local: {m.arena}.`, Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = ESQ, TextColor3 = COR.apagado, TextSize = 17, Parent = miolo })
		secao("RIVAIS", 0, 68, 600)
		for k, n in Eventos.NIVEIS do
			local aberto = k <= liberado
			local b = botao({ Position = UDim2.fromOffset((k - 1) * 204, 98), Size = UDim2.fromOffset(192, 108), Parent = miolo }, if k == qualNivel then COR.bronze else COR.fundoClaro, function()
				if k <= liberado then
					qualNivel = k
					montarFicha()
				else
					aviso(`Vença o nível {Eventos.NIVEIS[k - 1].nome} primeiro`, COR.vermelho)
				end
			end)
			titulo({ Text = n.nome, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 26), TextXAlignment = ESQ, TextColor3 = if k == qualNivel then COR.marmore elseif aberto then COR.ouro else COR.apagado, TextSize = 22, ZIndex = 2, Parent = b })
			rotulo({ Text = if k <= venceu then "Vencido" elseif aberto then "Liberado" else "Bloqueado", Position = UDim2.fromOffset(12, 34), Size = UDim2.new(1, -24, 0, 18), TextXAlignment = ESQ,
				TextColor3 = if k <= venceu then COR.dinheiro elseif aberto then COR.texto else COR.apagado, TextSize = 15, ZIndex = 2, Parent = b })
			rotulo({ Text = `1º lugar  $ {Loja.formatar(n.premios[1])}`, Position = UDim2.fromOffset(12, 56), Size = UDim2.new(1, -24, 0, 18), TextXAlignment = ESQ, TextColor3 = COR.dinheiro, TextSize = 15, ZIndex = 2, Parent = b })
			rotulo({ Text = if k <= venceu then "Bônus já recebido" else `1ª vitória  + $ {Loja.formatar(n.estreia)}`, Position = UDim2.fromOffset(12, 77), Size = UDim2.new(1, -24, 0, 18), TextXAlignment = ESQ, TextColor3 = COR.apagado, TextSize = 15, ZIndex = 2, Parent = b })
			if k <= venceu then
				icone(IMG.Visto, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(24, 24), ZIndex = 2, Parent = b })
			end
		end
		local nomes = {}
		for _, r in Eventos.RIVAIS[m.id] do
			table.insert(nomes, r.nome)
		end
		rotulo({ Text = `Você enfrenta {table.concat(nomes, ", ")}.`, Position = UDim2.fromOffset(0, 214), Size = UDim2.new(1, 0, 0, 20), TextXAlignment = ESQ, TextColor3 = COR.apagado, TextSize = 16, Parent = miolo })
		secao("REGRAS", 0, 246, 318)
		for k, r in Config.POR_ID[m.id].regras do
			rotulo({ Text = r, Position = UDim2.fromOffset(0, 230 + k * 44), Size = UDim2.fromOffset(318, 40), TextXAlignment = ESQ, TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, TextSize = 14, Parent = miolo })
		end
		recordes(344, 246, 256, minha)
		botao({ Text = "COMPETIR", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(256, 60), TextSize = 27, Parent = miolo }, COR.verde, function()
			mandar(true, "competicoes", "individual", m.id, qualNivel)
		end)
	end

	local function fichaOficial(minha: number)
		local m = Eventos.POR_ID[qualId]
		titulo({ Text = Estilo.maiusculas(m.oficial), Size = UDim2.new(1, 0, 0, 34), TextXAlignment = ESQ, TextSize = 27, Parent = miolo })
		rotulo({ Text = `{m.resumo} Local: {m.arena}.`, Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = ESQ, TextColor3 = COR.apagado, TextSize = 17, Parent = miolo })
		local quadro = novo("Frame", { Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 108), BackgroundColor3 = COR.fundoClaro, Parent = miolo }, { Estilo.canto(8), Estilo.borda(COR.bronze, 2) })
		vivo.fase = titulo({ Text = "", Position = UDim2.fromOffset(16, 8), Size = UDim2.fromOffset(330, 30), TextXAlignment = ESQ, TextSize = 24, Parent = quadro })
		vivo.tempo = rotulo({ Text = "", Position = UDim2.fromOffset(16, 40), Size = UDim2.fromOffset(330, 24), TextXAlignment = ESQ, TextSize = 19, Parent = quadro })
		vivo.alcance = rotulo({ Text = "", Position = UDim2.fromOffset(16, 72), Size = UDim2.new(1, -32, 0, 20), TextXAlignment = ESQ, TextColor3 = COR.apagado, TextSize = 15, Parent = quadro })
		vivo.inscritos = titulo({ Text = "0", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 6), Size = UDim2.fromOffset(200, 34), TextXAlignment = DIR, TextSize = 30, Parent = quadro })
		rotulo({ Text = `inscritos (mínimo {m.minimo}, {m.maximo} por bateria)`, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 42), Size = UDim2.fromOffset(240, 18), TextXAlignment = DIR, TextColor3 = COR.apagado, TextSize = 14, Parent = quadro })
		secao("PRÊMIOS", 0, 192, 256)
		for k, medalha in { IMG.Ouro, IMG.Prata, IMG.Bronze } do
			icone(medalha, { Position = UDim2.fromOffset(0, 194 + k * 27), Size = UDim2.fromOffset(24, 24), Parent = miolo })
			rotulo({ Text = "$ " .. Loja.formatar(m.premios[k]), Position = UDim2.fromOffset(32, 196 + k * 27), Size = UDim2.fromOffset(200, 21), TextXAlignment = ESQ, TextColor3 = COR.dinheiro, TextSize = 18, Parent = miolo })
		end
		rotulo({ Text = `Todos que terminam: $ {Loja.formatar(Config.PARTICIPACAO)}`, Position = UDim2.fromOffset(0, 306), Size = UDim2.fromOffset(256, 18), TextXAlignment = ESQ, TextColor3 = COR.apagado, TextSize = 15, Parent = miolo })
		recordes(0, 334, 256, minha)
		secao("EDIÇÕES ANTERIORES", 284, 192, 316)
		local q = novo("Frame", { Position = UDim2.fromOffset(284, 220), Size = UDim2.fromOffset(316, 220), BackgroundTransparency = 1, Parent = miolo })
		task.spawn(function()
			local ok, h = pedir("oficial", "historico", m.id)
			if vez ~= minha then
				return
			end
			local linhas = if ok and typeof(h) == "table" then h else {}
			if #linhas == 0 then
				rotulo({ Text = "Ainda não houve uma edição com pódio.", Size = UDim2.new(1, 0, 0, 20), TextXAlignment = ESQ, TextColor3 = COR.apagado, TextSize = 16, Parent = q })
			end
			for k = 1, math.min(5, #linhas) do
				local l = linhas[k]
				local quando = DateTime.fromUnixTimestamp(l.hora):FormatLocalTime("D MMM HH:mm", game:GetService("LocalizationService").RobloxLocaleId)
				local p = l.podio[1]
				linha(q, (k - 1) * 42, if p then p.n else "Sem marca válida", if p then `{numero(p.m)} {m.unidade}` else "")
				rotulo({ Text = `{quando}, {l.atletas} {if l.atletas == 1 then "atleta" else "atletas"}{if l.alcance == "servidor" then ", só um servidor" else ""}`, Position = UDim2.fromOffset(0, (k - 1) * 42 + 19), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = ESQ, TextColor3 = COR.apagado, TextSize = 14, Parent = q })
			end
		end)
		vivo.entrar = botao({ Text = "INSCREVER-SE", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(222, 56), TextSize = 23, Parent = miolo }, COR.verde, function()
			mandar(false, "oficial", if inscrito(m.id) then "desistir" else "entrar", m.id)
		end)
		botao({ Text = "Assistir", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -234, 1, 0), Size = UDim2.fromOffset(130, 56), TextSize = 20, Parent = miolo }, COR.bronze, function()
			mandar(true, "competicoes", "assistir", if m.id == "Escadaria" then "Portal" else m.id)
		end)
		if RunService:IsStudio() then
			botao({ Text = "TESTE: já", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -376, 1, 0), Size = UDim2.fromOffset(90, 40), TextSize = 15, Parent = miolo }, COR.roxo, function()
				mandar(false, "oficial", "testar", m.id)
			end)
		end
	end

	local function atualizar()
		for _, i in itens do
			if i.modo == "individual" then
				local v = player:GetAttribute("Nivel_" .. i.id)
				local n = if typeof(v) == "number" then v else 0
				i.sub.Text = if n >= #Eventos.NIVEIS then "Todos os níveis vencidos" else `Próximo nível: {Eventos.NIVEIS[Eventos.liberado(n)].nome}`
			else
				local fase = oficial(i.id, "")
				i.sub.Text = if fase == "RegistrationOpen" then `{if inscrito(i.id) then "Inscrito, começa" else "Inscrições abertas, fecham"} em {resta(oficial(i.id, "_Ate"))}`
					elseif fase == "Scheduled" then `Às {horaLocal(oficial(i.id, "_Hora"))}, inscrições em {resta(oficial(i.id, "_Ate"))}`
					else Eventos.NOME_FASE[fase] or "Neste servidor não há competição"
				i.sub.TextColor3 = if fase == "RegistrationOpen" then COR.dinheiro else COR.apagado
			end
		end
		if qualModo ~= "oficial" or not vivo.fase then
			return
		end
		local fase = oficial(qualId, "")
		vivo.fase.Text = Eventos.NOME_FASE[fase] or "Sem competição"
		local hora = horaLocal(oficial(qualId, "_Hora"))
		vivo.tempo.Text = if fase == "Scheduled" then `Começa às {hora}. Inscrições em {resta(oficial(qualId, "_Ate"))}`
			elseif fase == "RegistrationOpen" then `Começa às {hora}. Fecham em {resta(oficial(qualId, "_Ate"))}`
			else `Edição das {hora}`
		vivo.inscritos.Text = tostring(oficial(qualId, "_Inscritos") or 0)
		vivo.alcance.Text = if oficial(qualId, "_Alcance") == "servidor" then "Somente deste servidor: a ligação com os outros servidores está fora do ar."
			else "Mundial: soma os inscritos de todos os servidores do Olympus."
		local aberto = fase == "RegistrationOpen"
		vivo.entrar.BackgroundColor3 = if not aberto then COR.fundoClaro elseif inscrito(qualId) then COR.vinho else COR.verde
		vivo.entrar.Texto.Text = if not aberto then "INSCRIÇÕES FECHADAS" elseif inscrito(qualId) then "DESISTIR" else "INSCREVER-SE"
	end

	montarFicha = function()
		vez += 1
		miolo:ClearAllChildren()
		table.clear(vivo)
		if qualModo == "individual" then
			fichaIndividual(vez)
		else
			fichaOficial(vez)
		end
		atualizar()
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			if aberta() then
				atualizar()
			end
		end
	end)
	return escolher
end

return OlimpoTela
