--!strict
-- PELE QUE CRESCE: em cada jogador que o servidor marcou com o atributo "MusculosPele", a pele das
-- partes do corpo vai do corpo magro (0) até o 100% (1) e continua crescendo depois, músculo por músculo.
-- Como é a própria pele (com os ossos dela), nada se separa quando o personagem anda.
-- Usa EditableMesh: só muda o visual, cada jogador faz isso na própria tela.

local CURVA = 0.5 -- 1 = cresce igual do 0% ao 100%; menor = cresce mais rápido no começo
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pele = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MusculosPele"))

type Viva = {
	em: EditableMesh,
	ids: { number }, -- vértices da malha
	base: { Vector3 }, -- posição no corpo magro (espaço da malha)
	delta: { Vector3 }, -- quanto anda até o 100% (espaço da malha)
	extra: { Vector3 }, -- quanto anda a cada 100% a mais depois disso
	m1: { number },
	m2: { number },
	mistura: { number },
}

-- ---------------------------------------------------------------------------
-- base64 -> buffer
local ALFABETO = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALOR: { [number]: number } = {}
for i = 1, 64 do
	VALOR[string.byte(ALFABETO, i)] = i - 1
end

local function decodificar(texto: string): buffer
	local n = #texto
	local sobra = 0
	if string.sub(texto, -2) == "==" then
		sobra = 2
	elseif string.sub(texto, -1) == "=" then
		sobra = 1
	end
	local tamanho = (n // 4) * 3 - sobra
	local saida = buffer.create(tamanho)
	local o = 0
	for i = 1, n, 4 do
		local a, b, c, d = string.byte(texto, i, i + 3)
		local v = bit32.bor(
			bit32.lshift(VALOR[a] or 0, 18),
			bit32.lshift(VALOR[b] or 0, 12),
			bit32.lshift(VALOR[c] or 0, 6),
			VALOR[d] or 0
		)
		for k = 2, 0, -1 do
			if o < tamanho then
				buffer.writeu8(saida, o, bit32.band(bit32.rshift(v, k * 8), 255))
				o += 1
			end
		end
	end
	return saida
end

type Registro = { p: Vector3, d: Vector3, e: Vector3, m1: number, m2: number, mistura: number }

local cacheRegistros: { [string]: { Registro } } = {}
local function registros(nomeParte: string): { Registro }
	local pronto = cacheRegistros[nomeParte]
	if pronto then
		return pronto
	end
	local info = Pele.PARTES[nomeParte]
	local buf = decodificar(info.dados)
	local e = Pele.ESCALA
	local lista: { Registro } = table.create(info.n)
	for i = 0, info.n - 1 do
		local o = i * 21
		table.insert(lista, {
			p = Vector3.new(buffer.readi16(buf, o), buffer.readi16(buf, o + 2), buffer.readi16(buf, o + 4)) / e,
			d = Vector3.new(buffer.readi16(buf, o + 6), buffer.readi16(buf, o + 8), buffer.readi16(buf, o + 10)) / e,
			e = Vector3.new(buffer.readi16(buf, o + 12), buffer.readi16(buf, o + 14), buffer.readi16(buf, o + 16)) / e,
			m1 = buffer.readu8(buf, o + 18),
			m2 = buffer.readu8(buf, o + 19),
			mistura = buffer.readu8(buf, o + 20) / 255,
		})
	end
	cacheRegistros[nomeParte] = lista
	return lista
end

-- ---------------------------------------------------------------------------
-- Prepara uma parte: abre a malha, acha cada ponto nosso nela e liga a malha editável na parte.
local function prepararParte(parte: MeshPart): Viva?
	local info = Pele.PARTES[parte.Name]
	if not info then
		return nil
	end
	local okMalha, em = pcall(function()
		return AssetService:CreateEditableMeshAsync(Content.fromUri(parte.MeshId))
	end)
	if not okMalha or not em then
		warn("[Pele] não deu para abrir a malha de " .. parte.Name .. ":", em)
		return nil
	end
	local malha = em :: EditableMesh

	-- caixa da malha x caixa do arquivo: centro, escala e se está virada de costas
	local mn = Vector3.one * math.huge
	local mx = -mn
	for _, v in malha:GetVertices() do
		local p = malha:GetPosition(v)
		mn = mn:Min(p)
		mx = mx:Max(p)
	end
	local centroMalha = (mn + mx) / 2
	local centroArquivo = (info.minimo + info.maximo) / 2
	local k = (mx.Y - mn.Y) / math.max(info.maximo.Y - info.minimo.Y, 1e-6)
	local lista = registros(parte.Name)
	local folga = 0.003 * k

	local melhor: CFrame? = nil
	local menorErro = math.huge
	for _, giro in { CFrame.identity, CFrame.Angles(0, math.pi, 0) } do
		local erro = 0
		for i = 1, math.min(#lista, 60) do
			local q = centroMalha + giro:VectorToWorldSpace((lista[i].p - centroArquivo) * k)
			local v = malha:FindClosestVertex(q)
			erro += (malha:GetPosition(v) - q).Magnitude
		end
		if erro < menorErro then
			menorErro = erro
			melhor = giro
		end
	end
	local giro = melhor :: CFrame

	local viva: Viva = { em = malha, ids = {}, base = {}, delta = {}, extra = {}, m1 = {}, m2 = {}, mistura = {} }
	local faltando = 0
	local normaisLivres: { [number]: boolean } = {}
	for _, r in lista do
		local q = centroMalha + giro:VectorToWorldSpace((r.p - centroArquivo) * k)
		local achados = malha:FindVerticesWithinSphere(q, folga)
		if #achados == 0 then
			faltando += 1
		end
		local d = giro:VectorToWorldSpace(r.d * k)
		local ex = giro:VectorToWorldSpace(r.e * k)
		for _, v in achados do
			table.insert(viva.ids, v)
			table.insert(viva.base, malha:GetPosition(v))
			table.insert(viva.delta, d)
			table.insert(viva.extra, ex)
			table.insert(viva.m1, r.m1)
			table.insert(viva.m2, r.m2)
			table.insert(viva.mistura, r.mistura)
			for _, nId in malha:GetVertexNormals(v) do
				normaisLivres[nId] = true
			end
		end
	end
	-- onde a pele cresce, a sombra é recalculada sozinha pelo formato novo
	for nId in normaisLivres do
		malha:ResetNormal(nId)
	end
	if faltando > #lista * 0.05 then
		warn(string.format("[Pele] %s: %d de %d pontos não encontrados (erro de encaixe %.4f)",
			parte.Name, faltando, #lista, menorErro))
	end

	local okParte, nova = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromObject(malha))
	end)
	if not okParte or not nova then
		warn("[Pele] não deu para aplicar a malha em " .. parte.Name .. ":", nova)
		return nil
	end
	parte:ApplyMesh(nova :: MeshPart)
	return viva
end

-- ---------------------------------------------------------------------------
local function crescer(personagem: Model, vivas: { Viva })
	local g: { number } = {}
	for i, grupo in Pele.GRUPOS do
		local soma = 0
		for _, musculo in grupo.musculos do
			local valor = personagem:GetAttribute("M_" .. musculo)
			soma += if typeof(valor) == "number" then valor else 0
		end
		g[i] = soma / math.max(#grupo.musculos, 1)
	end
	for _, viva in vivas do
		local posicoes = table.create(#viva.ids)
		for i = 1, #viva.ids do
			local b = viva.mistura[i]
			local gv = (g[viva.m1[i]] or 0) * (1 - b) + (g[viva.m2[i]] or 0) * b
			-- até o 100% cresce rápido no começo (com 50% de treino já fica bem maior)
			posicoes[i] = viva.base[i] + viva.delta[i] * math.min(gv, 1) ^ CURVA + viva.extra[i] * math.max(gv - 1, 0)
		end
		local ok = pcall(function()
			viva.em:BatchSetValues(viva.ids, posicoes)
		end)
		if not ok then
			for i, v in viva.ids do
				viva.em:SetPosition(v, posicoes[i])
			end
		end
	end
end

local function ligar(personagem: Model)
	if personagem:GetAttribute("MusculosPele") ~= true then
		personagem:GetAttributeChangedSignal("MusculosPele"):Wait()
	end
	local vivas: { Viva } = {}
	for nome in Pele.PARTES do
		local parte = personagem:WaitForChild(nome, 15)
		if parte and parte:IsA("MeshPart") then
			local ok, viva = pcall(prepararParte, parte)
			if ok and viva then
				table.insert(vivas, viva)
			elseif not ok then
				warn("[Pele] erro em " .. nome .. ":", viva)
			end
		end
	end
	if #vivas == 0 then
		warn("[Pele] a pele não vai crescer. Confira Game Settings > Security > Allow Mesh / Image APIs.")
		return
	end
	print(string.format("[Pele] pele pronta em %d partes de %s", #vivas, personagem.Name))

	local pendente = false
	personagem.AttributeChanged:Connect(function(nome: string)
		if string.sub(nome, 1, 2) ~= "M_" or pendente then
			return
		end
		pendente = true
		task.defer(function()
			pendente = false
			if personagem.Parent then
				crescer(personagem, vivas)
			end
		end)
	end)
	crescer(personagem, vivas)
	personagem.Destroying:Connect(function()
		for _, viva in vivas do
			viva.em:Destroy()
		end
	end)
end

local function aoEntrar(player: Player)
	player.CharacterAdded:Connect(function(personagem)
		task.spawn(ligar, personagem)
	end)
	if player.Character then
		task.spawn(ligar, player.Character)
	end
end

Players.PlayerAdded:Connect(aoEntrar)
for _, player in Players:GetPlayers() do
	aoEntrar(player)
end
