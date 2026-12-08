--!strict
-- PELE QUE CRESCE: em cada jogador que o servidor marcou com o atributo "MusculosPele", a pele das
-- partes do corpo vai do corpo comum (0) ao 50% (0.5) e ao 100% (1), região por região, e continua
-- crescendo depois do 100% com a mesma forma.
-- Como é a própria pele (com os ossos dela), nada se separa quando o personagem anda.
-- Usa EditableMesh: só muda o visual, cada jogador faz isso na própria tela.

-- Depois do 100% a pele continua crescendo, cada vez mais devagar: no máximo anda mais DEPOIS_DO_100 vezes o
-- caminho do 50% ao 100% (em 200% já andou uns 70% disso). Esse caminho a mais é alisado entre pontos
-- vizinhos (ALISAR_ALEM passadas): assim as dobras (axila, joelho, cintura) não se cruzam nem rasgam.
local DEPOIS_DO_100 = 0.7
local RITMO_DEPOIS_DO_100 = 0.8 -- quanto menor, mais rápido chega perto do máximo
local ALISAR_ALEM = 12
local FIBRAS_A_PARTIR = 0.15 -- abaixo disso (média da parte) o mapa de fibras some: corpo comum é liso
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pele = require(Shared:WaitForChild("MusculosPele"))
local Musculos = require(Shared:WaitForChild("Musculos"))

-- Brilho verde na região que está sendo treinada (a cada repetição)
local VERDE = Color3.fromRGB(70, 255, 110)
local BRILHO_FORCA = 0.75 -- 1 = fica todo verde no auge
local BRILHO_TEMPO = 1.4 -- segundos até apagar

type Viva = {
	em: EditableMesh,
	ids: { number }, -- vértices da malha
	parte: MeshPart,
	fibras: SurfaceAppearance?, -- mapa de fibras da parte (some no corpo comum)
	base: { Vector3 }, -- posição no 0% (espaço da malha)
	delta: { Vector3 }, -- caminho do 0% ao 50% (espaço da malha)
	extra: { Vector3 }, -- caminho do 50% ao 100% (espaço da malha)
	alem: { Vector3 }, -- caminho depois do 100%: o do 50% ao 100% alisado entre vizinhos
	m1: { number },
	m2: { number },
	mistura: { number },
	cores: { number }, -- cor de cada ponto (para o brilho verde)
	centro: Vector3, -- centro da malha (espaço da malha)
	tamanho: Vector3, -- tamanho da malha (espaço da malha); parte.Size / tamanho = studs por unidade
	giro: CFrame, -- arquivo -> malha: centro + giro * ((p - centroArquivo) * k)
	centroArquivo: Vector3,
	k: number,
	fechar: { Vector3 }?, -- mão: caminho de cada ponto da mão aberta até fechada na barra (espaço da malha)
	liso: SurfaceAppearance?, -- cópia da aparência sem o relevo das fibras (corpo comum), com a mesma cor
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

type Registro = { p: Vector3, d: Vector3, e: Vector3, m1: number, m2: number, mistura: number, f: Vector3? }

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
	-- mão: caminho até a mão fechada (int16 x, y, z por registro)
	local fechar = (info :: any).fechar
	if typeof(fechar) == "string" then
		local bf = decodificar(fechar)
		for i, r in lista do
			local o = (i - 1) * 6
			r.f = Vector3.new(buffer.readi16(bf, o), buffer.readi16(bf, o + 2), buffer.readi16(bf, o + 4)) / e
		end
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

	local viva: Viva = {
		em = malha,
		parte = parte,
		fibras = parte:FindFirstChildWhichIsA("SurfaceAppearance"),
		ids = {},
		base = {},
		delta = {},
		extra = {},
		alem = {},
		m1 = {},
		m2 = {},
		mistura = {},
		cores = {},
		centro = centroMalha,
		tamanho = mx - mn,
		giro = giro,
		centroArquivo = centroArquivo,
		k = k,
		fechar = if lista[1] and lista[1].f then {} else nil,
	}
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
			if viva.fechar then
				table.insert(viva.fechar, giro:VectorToWorldSpace((r.f or Vector3.zero) * k))
			end
			for _, nId in malha:GetVertexNormals(v) do
				normaisLivres[nId] = true
			end
		end
	end
	-- onde a pele cresce, a sombra é recalculada sozinha pelo formato novo
	for nId in normaisLivres do
		malha:ResetNormal(nId)
	end
	-- uma cor por ponto (branca = cor normal da pele), para o brilho verde do treino
	pcall(function()
		local corDoPonto: { [number]: number } = {}
		for _, v in viva.ids do
			if not corDoPonto[v] then
				corDoPonto[v] = malha:AddColor(Color3.new(1, 1, 1), 1)
			end
		end
		local branca = malha:AddColor(Color3.new(1, 1, 1), 1)
		for _, f in malha:GetFaces() do
			local vs = malha:GetFaceVertices(f)
			malha:SetFaceColors(f, { corDoPonto[vs[1]] or branca, corDoPonto[vs[2]] or branca, corDoPonto[vs[3]] or branca })
		end
		for i, v in viva.ids do
			viva.cores[i] = corDoPonto[v]
		end
	end)
	-- caminho depois do 100%: o do 50% ao 100% alisado entre vizinhos da malha. A borda da parte fica
	-- como está, para continuar encaixada na parte do lado (o joelho na coxa, o braço no ombro...).
	pcall(function()
		local indice: { [number]: number } = {}
		for i, v in viva.ids do
			if not indice[v] then
				indice[v] = i
			end
		end
		local vizinhos: { [number]: { number } } = {}
		local arestas: { [string]: { a: number, b: number, n: number } } = {}
		for _, f in malha:GetFaces() do
			local vs = malha:GetFaceVertices(f)
			for k = 1, #vs do
				local a, b = vs[k], vs[k % #vs + 1]
				if b < a then
					a, b = b, a
				end
				local chave = tostring(a) .. ":" .. tostring(b)
				local aresta = arestas[chave]
				if aresta then
					aresta.n += 1
				else
					arestas[chave] = { a = a, b = b, n = 1 }
					vizinhos[a] = vizinhos[a] or {}
					vizinhos[b] = vizinhos[b] or {}
					table.insert(vizinhos[a], b)
					table.insert(vizinhos[b], a)
				end
			end
		end
		local borda: { [number]: boolean } = {}
		for _, aresta in arestas do
			if aresta.n == 1 then -- aresta de um triângulo só: é a borda da parte
				borda[aresta.a] = true
				borda[aresta.b] = true
			end
		end
		local atual: { [number]: Vector3 } = {}
		for v in vizinhos do
			local i = indice[v]
			atual[v] = if i then viva.extra[i] else Vector3.zero
		end
		for _ = 1, ALISAR_ALEM do
			local novo: { [number]: Vector3 } = {}
			for v, lista in vizinhos do
				if borda[v] then
					novo[v] = atual[v]
				else
					local soma = Vector3.zero
					for _, w in lista do
						soma += atual[w]
					end
					novo[v] = atual[v] * 0.5 + soma * (0.5 / #lista)
				end
			end
			atual = novo
		end
		for i, v in viva.ids do
			viva.alem[i] = atual[v] or viva.extra[i]
		end
	end)
	for i = #viva.alem + 1, #viva.ids do
		viva.alem[i] = viva.extra[i]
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
-- Quanto a pele cresceu para fora (em studs, já na escala do personagem), para as animações dos
-- aparelhos não enfiarem a barra nem as mãos dentro dos músculos. Fica em atributos do personagem
-- (só nesta tela): PeleCostas (as costas, onde a barra apoia, foram para trás), PeleTopo (o trapézio
-- subiu) e PeleOmbro (o deltoide foi para o lado).
local function medir(personagem: Model, viva: Viva, posicoes: { Vector3 })
	local nome = viva.parte.Name
	local fator = viva.parte.Size / viva.tamanho
	local function guardar(atributo: string, valor: number)
		local antes = personagem:GetAttribute(atributo)
		if typeof(antes) ~= "number" or math.abs(antes - valor) > 0.01 then
			personagem:SetAttribute(atributo, valor)
		end
	end
	if nome == "UpperTorso" then
		local c, meio = viva.centro, viva.tamanho / 2
		local costasBase, costasAgora, topoBase, topoAgora = -math.huge, -math.huge, -math.huge, -math.huge
		for i, b in viva.base do
			local p = posicoes[i]
			if b.Y > c.Y + meio.Y * 0.2 then
				costasBase = math.max(costasBase, b.Z)
				costasAgora = math.max(costasAgora, p.Z)
			end
			if b.Z > c.Z and math.abs(b.X - c.X) < meio.X * 0.5 then
				topoBase = math.max(topoBase, b.Y)
				topoAgora = math.max(topoAgora, p.Y)
			end
		end
		guardar("PeleCostas", math.max(costasAgora - costasBase, 0) * fator.Z)
		guardar("PeleTopo", math.max(topoAgora - topoBase, 0) * fator.Y)
	elseif nome == "RightUpperArm" then
		local base, agora = -math.huge, -math.huge
		for i, b in viva.base do
			base = math.max(base, b.X)
			agora = math.max(agora, posicoes[i].X)
		end
		guardar("PeleOmbro", math.max(agora - base, 0) * fator.X)
	end
end

-- Onde a barra fica dentro da mão fechada, em coordenadas da própria parte da mão (atributos na parte:
-- PegadaCentro, PegadaPolegar e PegadaPalma), para a animação dos aparelhos encaixar a barra na mão.
local function publicarPegada(viva: Viva, desloca: Vector3)
	local info = (Pele :: any).PEGADA and (Pele :: any).PEGADA[viva.parte.Name]
	if not info then
		return
	end
	local fator = viva.parte.Size / viva.tamanho
	local function ponto(p: Vector3): Vector3
		return (viva.giro:VectorToWorldSpace((p - viva.centroArquivo) * viva.k) + desloca) * fator
	end
	local function direcao(v: Vector3): Vector3
		return (viva.giro:VectorToWorldSpace(v) * fator).Unit
	end
	local parte = viva.parte
	local centro = ponto(info.centro)
	local antes = parte:GetAttribute("PegadaCentro")
	if typeof(antes) ~= "Vector3" or (antes - centro).Magnitude > 0.002 then
		parte:SetAttribute("PegadaCentro", centro)
		parte:SetAttribute("PegadaPolegar", direcao(info.polegar))
		parte:SetAttribute("PegadaPalma", direcao(info.palma))
	end
end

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
		local soma = 0
		-- mão: quanto está fechada (0 = aberta, 1 = segurando a barra), atributo Pegada<lado> do personagem
		local fechar = viva.fechar
		local pegada = 0
		if fechar then
			local valor = personagem:GetAttribute("Pegada" .. string.gsub(viva.parte.Name, "Hand$", ""))
			pegada = if typeof(valor) == "number" then math.clamp(valor, 0, 1) else 0
		end
		local desloca = Vector3.zero
		for i = 1, #viva.ids do
			local b = viva.mistura[i]
			local gv = (g[viva.m1[i]] or 0) * (1 - b) + (g[viva.m2[i]] or 0) * b
			soma += gv
			-- 0% -> 50% -> 100% pelos corpos esculpidos; depois continua crescendo, cada vez mais devagar
			local ate50 = math.clamp(gv * 2, 0, 1)
			local ate100 = math.clamp(gv * 2 - 1, 0, 1)
			local alem = DEPOIS_DO_100 * (1 - math.exp(-math.max(gv - 1, 0) / RITMO_DEPOIS_DO_100))
			posicoes[i] = viva.base[i] + viva.delta[i] * ate50 + viva.extra[i] * ate100 + viva.alem[i] * alem
			if i == 1 then
				desloca = posicoes[i] - viva.base[i]
			end
			if fechar then
				posicoes[i] += fechar[i] * pegada
			end
		end
		if fechar then
			publicarPegada(viva, desloca)
		end
		local fibras = viva.fibras
		if fibras then
			local comFibras = soma / math.max(#viva.ids, 1) >= FIBRAS_A_PARTIR
			-- a aparência também tem a cor do short: troca por uma cópia sem o relevo (a cópia leva as
			-- texturas junto; o jogo não pode ler as texturas, mas pode apagar o relevo da cópia)
			if not viva.liso then
				local ok, copia = pcall(function()
					local c = fibras:Clone()
					c.NormalMap = ""
					return c
				end)
				viva.liso = if ok then copia else nil
			end
			local liso = viva.liso
			if liso then
				liso.Color = fibras.Color
				liso.AlphaMode = fibras.AlphaMode
				liso.Parent = if comFibras then nil else viva.parte
			end
			fibras.Parent = if comFibras then viva.parte else nil
		end
		medir(personagem, viva, posicoes)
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


-- ---------------------------------------------------------------------------
-- Brilho verde: as regiões do exercício acendem e apagam devagar (só o visual de quem olha).
local function pintarBrilho(vivas: { Viva }, porGrupo: { number }, forca: number)
	for _, viva in vivas do
		if #viva.cores == 0 then
			continue
		end
		for i, cor in viva.cores do
			local b = viva.mistura[i]
			local w = (porGrupo[viva.m1[i]] or 0) * (1 - b) + (porGrupo[viva.m2[i]] or 0) * b
			if w > 0.01 then
				viva.em:SetColor(cor, Color3.new(1, 1, 1):Lerp(VERDE, math.clamp(w * forca, 0, 1)))
			end
		end
	end
end

local function brilhar(vivas: { Viva }, exercicio: string, estado: { fim: number, porGrupo: { number }? })
	local dados = Musculos.EXERCICIOS[exercicio]
	if not dados then
		return
	end
	local maior = 0
	for _, peso in dados.pesos do
		maior = math.max(maior, peso)
	end
	local porGrupo: { number } = {}
	for i, grupo in Pele.GRUPOS do
		local soma = 0
		if grupo.nome ~= "Geral" then
			for _, musculo in grupo.musculos do
				soma = math.max(soma, (dados.pesos[musculo] or 0) / math.max(maior, 1e-6))
			end
		end
		porGrupo[i] = soma
	end
	local ativo = estado.porGrupo ~= nil
	estado.porGrupo = porGrupo
	estado.fim = os.clock() + BRILHO_TEMPO
	if ativo then
		return -- o laço que já está rodando continua com o exercício novo
	end
	task.spawn(function()
		while os.clock() < estado.fim do
			local resta = (estado.fim - os.clock()) / BRILHO_TEMPO
			pcall(pintarBrilho, vivas, estado.porGrupo :: { number }, BRILHO_FORCA * math.sin(resta * math.pi / 2))
			RunService.Heartbeat:Wait()
			RunService.Heartbeat:Wait()
		end
		pcall(pintarBrilho, vivas, table.create(#Pele.GRUPOS, 1), 0) -- tudo de volta à cor da pele
		estado.porGrupo = nil
	end)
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

	local maos: { Viva } = {}
	for _, viva in vivas do
		if viva.fechar then
			table.insert(maos, viva)
		end
	end
	local pendente = false
	local pendenteMao = false
	personagem.AttributeChanged:Connect(function(nome: string)
		-- a mão fecha e abre na barra (só as mãos são refeitas)
		if string.sub(nome, 1, 6) == "Pegada" and not pendenteMao and #maos > 0 then
			pendenteMao = true
			task.defer(function()
				pendenteMao = false
				if personagem.Parent then
					crescer(personagem, maos)
				end
			end)
			return
		end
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

	-- cada repetição (atributo UltimaRep = "Exercicio:numero" no jogador) acende a região treinada
	local dono = Players:GetPlayerFromCharacter(personagem)
	local estado = { fim = 0, porGrupo = nil :: { number }? }
	if dono then
		local conexao = dono:GetAttributeChangedSignal("UltimaRep"):Connect(function()
			local valor = dono:GetAttribute("UltimaRep")
			if typeof(valor) == "string" and personagem.Parent then
				brilhar(vivas, string.match(valor, "^([^:]+)") or "", estado)
			end
		end)
		personagem.Destroying:Connect(function()
			conexao:Disconnect()
		end)
	end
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
