--!strict
-- EQUIPAMENTOS no corpo (catálogo e bônus: src/shared/Loja.luau; quem compra e equipa: src/server/Economia.luau).
-- São malhas esculpidas com textura (tools/equipamentos/gerar.py -> assets/equipamentos.glb e evolucao.py ->
-- acessorios_evolucao.glb, em ServerStorage > ModelosEquipamentos), cada uma feita para uma parte do corpo "Man" sem
-- músculos. Cada acessório tem 5 níveis: os seis novos trocam de malha (Coroa_1 .. Coroa_5); os quatro antigos mudam
-- de tom e ganham uma peça por cima (ElmoNivel_2 ..). As pedras acesas do nível 5 são malhas "_Luz". Aqui cada peça é
-- soldada na parte dela e ESTICADA para caber no corpo de agora: a superfície (a parte e os músculos por cima,
-- src/server/Corpo.luau) é medida por raios. Quando os músculos crescem, a Economia monta tudo de novo.
-- Elmo e Manto do Leão cobrem a cabeça inteira: escondem o cabelo e o chapéu enquanto aparecem (a coroa, só o chapéu).
-- Sem efeito colateral ao carregar (dá para testar no Studio com require).

local ServerStorage = game:GetService("ServerStorage")

local Acessorios = {}

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Malhas = table.clone(require(Shared:WaitForChild("EquipamentosMalhas"))) :: { [string]: { parte: string, centro: Vector3, tamanho: Vector3 } }
for nome, def in require(Shared:WaitForChild("EvolucaoMalhas")) :: any do
	Malhas[nome] = def
end
local Loja = require(Shared:WaitForChild("Loja"))

-- ------------------------------------------------------------------ medir a superfície
-- distância do ponto "origem" até onde o raio "dir" sai da caixa cf/tamanho (nil se não cruza; "dentro": só se o
-- ponto está dentro dela)
local function saida(cf: CFrame, tamanho: Vector3, origem: Vector3, dir: Vector3, dentro: boolean?): number?
	local o = cf:PointToObjectSpace(origem)
	local d = cf:VectorToObjectSpace(dir)
	local h = tamanho / 2
	local tmin, tmax = -math.huge, math.huge
	for _, eixo in { "X", "Y", "Z" } do
		local oa, da, ha = (o :: any)[eixo] :: number, (d :: any)[eixo] :: number, (h :: any)[eixo] :: number
		if math.abs(da) < 1e-6 then
			if math.abs(oa) > ha then
				return nil
			end
		else
			local t1, t2 = (-ha - oa) / da, (ha - oa) / da
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tmin, tmax = math.max(tmin, t1), math.min(tmax, t2)
			if tmin > tmax then
				return nil
			end
		end
	end
	-- só conta se o ponto está dentro da caixa (o raio sai dela); caixa só cruzada de fora não é corpo aqui
	return if tmax > 0 and (tmin <= 0 or not dentro) then tmax else nil
end

-- forma real das partes e dos músculos (frações medidas no Studio: src/server/FormaCorpo.luau)
local FormaCorpo = require(script.Parent:WaitForChild("FormaCorpo"))

-- fração da forma na altura t (0..10) e lado i (1 = +X, 2 = -X, 3 = +Z, 4 = -Z), interpolada
local function fracao(forma: { { number } }, t: number, i: number): number
	local k = math.min(math.floor(t), 9)
	local f = t - k
	return forma[k + 1][i] * (1 - f) + forma[k + 2][i] * f
end

-- distância de "origem" até onde o raio "dir" sai da malha de forma "forma" (caixa cf/tamanho). Usa o eixo
-- (X ou Z) da peça mais perto da direção. nil se não cruza a malha (ou se o raio é quase vertical: "vertical").
local function alcance(cf: CFrame, tamanho: Vector3, forma: { { number } }, origem: Vector3, dir: Vector3): (number?, boolean)
	local h = tamanho / 2
	local o = cf:PointToObjectSpace(origem)
	local l = cf:VectorToObjectSpace(dir)
	if math.abs(l.Y) > 0.7 then
		return nil, true
	end
	if math.abs(o.Y) > h.Y * 0.98 then
		return nil, false
	end
	local t = math.clamp((o.Y / (tamanho.Y * 0.98) + 0.5) * 10, 0, 10)
	local frente, lateral, meiaFrente, meiaLateral, i, a, b
	if math.abs(l.X) >= math.abs(l.Z) then
		frente, lateral, meiaFrente, meiaLateral = o.X * math.sign(l.X), o.Z, h.X, h.Z
		i, a, b = if l.X > 0 then 1 else 2, 3, 4
	else
		frente, lateral, meiaFrente, meiaLateral = o.Z * math.sign(l.Z), o.X, h.Z, h.X
		i, a, b = if l.Z > 0 then 3 else 4, 1, 2
	end
	-- o raio passa pela malha nessa altura e nessa posição de lado?
	if lateral > fracao(forma, t, a) * meiaLateral + 0.05 or lateral < -fracao(forma, t, b) * meiaLateral - 0.05 then
		return nil, false
	end
	local d = fracao(forma, t, i) * meiaFrente - frente
	return if d > 0 then d else nil, false
end

-- raio quase vertical (altura do ombro): o músculo vira um elipsoide dentro da caixa dele. Distância de "origem" até
-- onde o raio sai do elipsoide (nil se não cruza)
local function saidaElipsoide(cf: CFrame, tamanho: Vector3, origem: Vector3, dir: Vector3): number?
	local h = tamanho / 2
	local o = cf:PointToObjectSpace(origem) / h
	local d = cf:VectorToObjectSpace(dir) / h
	local a, b, c = d:Dot(d), 2 * o:Dot(d), o:Dot(o) - 1
	local disc = b * b - 4 * a * c
	if a < 1e-9 or disc < 0 then
		return nil
	end
	local t = (-b + math.sqrt(disc)) / (2 * a)
	return if t > 0 then t else nil
end

-- partes que contam na medida de cada parte: ela e as vizinhas que a cobrem (no "Man" a malha da coxa desce até
-- o pé, por exemplo); os músculos presos a qualquer uma delas também contam
local VIZINHAS: { [string]: { string } } = {
	RightLowerLeg = { "RightUpperLeg" },
	LeftLowerLeg = { "LeftUpperLeg" },
	RightHand = { "RightLowerArm" },
	LeftHand = { "LeftLowerArm" },
	LowerTorso = { "UpperTorso" },
}

local function presoA(m: Instance): Instance?
	local junta = m:FindFirstChildWhichIsA("JointInstance") or m:FindFirstChildWhichIsA("WeldConstraint")
	return if junta then (junta :: any).Part0 else nil
end

-- até onde vai o corpo (a parte, as vizinhas e os músculos delas) saindo de "origem" na direção "dir"
local function superficie(personagem: Model, parte: BasePart, origem: Vector3, dir: Vector3): number
	local conta: { [Instance]: boolean } = { [parte] = true }
	for _, nome in VIZINHAS[parte.Name] or {} do
		local v = personagem:FindFirstChild(nome)
		if v then
			conta[v] = true
		end
	end
	local d = 0
	for p in conta do
		local b = p :: BasePart
		local forma = FormaCorpo.CORPO[b.Name]
		local t, vertical = nil, true
		if forma then
			t, vertical = alcance(b.CFrame, b.Size, forma, origem, dir)
		end
		if vertical then
			t = saida(b.CFrame, b.Size, origem, dir, true)
		end
		d = math.max(d, t or 0)
	end
	local musculos = personagem:FindFirstChild("Musculos")
	if musculos then
		for _, m in musculos:GetChildren() do
			if m:IsA("BasePart") and m.Transparency < 1 and conta[presoA(m) :: any] then
				local forma = FormaCorpo.MUSCULOS[m.Name]
				local t, vertical = nil, true
				if forma then
					t, vertical = alcance(m.CFrame, m.Size, forma, origem, dir)
				end
				if vertical then
					t = saidaElipsoide(m.CFrame, m.Size, origem, dir)
				end
				if t then
					d = math.max(d, t)
				end
			end
		end
	end
	return d
end

-- (a tanga, src/server/Roupa.luau, mede o quadril e as coxas com ela)
Acessorios.superficie = superficie

-- ------------------------------------------------------------------ peças
-- tamanho das partes do "Man" sem músculos, onde as malhas foram esculpidas
local BASE = {
	Head = Vector3.new(1.16, 1.18, 1.17),
	UpperTorso = Vector3.new(1.787, 2.022, 1.078),
	Foot = Vector3.new(0.728, 0.855, 1.245),
	LowerLeg = Vector3.new(0.716, 1.38, 0.83),
	UpperArm = Vector3.new(0.944, 1.288, 0.76),
	LowerArm = Vector3.new(0.812, 1.232, 0.904),
	LowerTorso = Vector3.new(1.664, 0.632, 1.042),
}
local PEITO = 0.54 -- do centro do tronco até o peito e até as costas
local GIRO = CFrame.Angles(0, math.pi, 0) -- desfaz o giro do Import 3D

local function parteDe(personagem: Model, nome: string): BasePart?
	local p = personagem:FindFirstChild(nome)
	return if p and p:IsA("BasePart") then p else nil
end

local avisou = false
local achados: { [string]: MeshPart } = {}
local function modelo(nome: string): MeshPart?
	if achados[nome] and achados[nome].Parent then
		return achados[nome]
	end
	local pasta = ServerStorage:FindFirstChild("ModelosEquipamentos")
	if pasta then
		for _, d in pasta:GetDescendants() do -- (o Import 3D põe cada malha num Model com nome parecido)
			if d:IsA("MeshPart") then
				achados[d.Name] = d
			end
		end
	end
	if achados[nome] then
		return achados[nome]
	end
	if not avisou then
		avisou = true
		warn(`[Acessorios] malha {nome} não está em ServerStorage.ModelosEquipamentos (importe assets/equipamentos.glb e acessorios_evolucao.glb lá)`)
	end
	return nil
end

-- põe a malha "nome" em "presa": esticada por "escala", com a origem dela (a da escultura) em "origem"
local function por(pasta: Instance, presa: BasePart, nome: string, escala: Vector3, origem: CFrame?): Weld?
	local base = modelo(nome)
	if not base then
		return nil
	end
	local def = Malhas[nome]
	local p = base:Clone()
	p.Anchored, p.Massless = false, true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Size = def.tamanho * escala
	local solda = Instance.new("Weld")
	solda.Name = "Prender"
	solda.Part0, solda.Part1 = presa, p
	solda.C0 = origem or CFrame.identity
	solda.C1 = (CFrame.new(def.centro * escala) * GIRO):Inverse()
	p.CFrame = presa.CFrame * solda.C0 * solda.C1:Inverse()
	solda.Parent = p
	p.Parent = pasta
	return solda
end

-- NÍVEIS -------------------------------------------------------------------------------------------------------------
-- o tom das peças antigas em cada nível (multiplica a textura: opaca no básico, a cor cheia no 3, dourada no 4)
local TOM = { Color3.fromRGB(176, 166, 156), Color3.fromRGB(214, 206, 198), Color3.new(1, 1, 1), Color3.fromRGB(255, 240, 208), Color3.new(1, 1, 1) }
local function tingir(solda: Weld?, nivel: number)
	local peca = solda and solda.Part1
	local pele = peca and peca:FindFirstChildOfClass("SurfaceAppearance")
	if pele then
		(pele :: any).Color = TOM[nivel]
	end
end

-- cor da luz de cada acessório no nível 5 (as pedras acesas e as faíscas)
local LUZ: { [string]: Color3 } = {
	Coroa = Color3.fromRGB(255, 206, 110), Bracelete = Color3.fromRGB(255, 122, 40), Ombreira = Color3.fromRGB(130, 200, 255), Cinturao = Color3.fromRGB(110, 170, 255),
	Greva = Color3.fromRGB(110, 190, 255), ZeusGola = Color3.fromRGB(150, 210, 255), ElmoNivel = Color3.fromRGB(255, 190, 90), MedalhaNivel = Color3.fromRGB(255, 120, 80),
	CanelaNivel = Color3.fromRGB(150, 210, 255), LeaoNivel = Color3.fromRGB(255, 170, 70),
}

-- a malha "familia" do nível, com as pedras acesas dela e, no nível 5, umas poucas faíscas
local function porNivel(pasta: Instance, presa: BasePart, familia: string, nivel: number, fim: string, escala: Vector3, origem: CFrame?): Weld?
	local nome = `{familia}_{nivel}`
	if not Malhas[nome .. fim] then -- (os enfeites das peças antigas começam no nível 2)
		return nil
	end
	local solda = por(pasta, presa, nome .. fim, escala, origem)
	if Malhas[nome .. "_Luz" .. fim] then
		local pedra = por(pasta, presa, nome .. "_Luz" .. fim, escala, origem)
		local p = pedra and pedra.Part1
		if p then
			p.Material, p.Color, p.CastShadow = Enum.Material.Neon, LUZ[familia], false
			local f = Instance.new("ParticleEmitter")
			f.Name = "Faiscas"
			f.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			f.Color, f.LightEmission, f.LightInfluence = ColorSequence.new(LUZ[familia]), 1, 0
			f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.13), NumberSequenceKeypoint.new(1, 0) })
			f.Transparency = NumberSequence.new(0.25)
			f.Lifetime, f.Rate, f.Speed, f.SpreadAngle = NumberRange.new(0.7, 1.3), 3, NumberRange.new(0.1, 0.5), Vector2.new(180, 180)
			f.Parent = p
		end
	end
	return solda
end

-- BONECO: o "Man" de tamanho base só em caixas, fora do mundo. As malhas foram esculpidas nele: medir nele e no
-- jogador com os mesmos raios dá quanto cada membro cresceu. Serve também de manequim da vitrine.
local boneco: Model? = nil
local function manequim(): Model
	if boneco then
		return boneco
	end
	local m = Instance.new("Model")
	m.Name = "Manequim"
	local function parte(nome: string, tamanho: Vector3, onde: Vector3)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Anchored = nome, tamanho, true
		p.CFrame = CFrame.new(onde)
		p.Parent = m
	end
	parte("Head", BASE.Head, Vector3.new(0, 1.585, 0))
	parte("UpperTorso", BASE.UpperTorso, Vector3.zero)
	parte("LowerTorso", BASE.LowerTorso, Vector3.new(0, -0.722, 0.039))
	for lado, x in { Right = 1, Left = -1 } do
		parte(lado .. "UpperArm", BASE.UpperArm, Vector3.new(1.148 * x, 0.264, 0.094))
		parte(lado .. "LowerArm", BASE.LowerArm, Vector3.new(1.394 * x, -0.27, 0.018))
		parte(lado .. "UpperLeg", Vector3.new(0.776, 1.952, 0.83), Vector3.new(0.39 * x, -1.486, 0.03))
		parte(lado .. "LowerLeg", BASE.LowerLeg, Vector3.new(0.42 * x, -2.292, 0.029))
		parte(lado .. "Foot", BASE.Foot, Vector3.new(0.42 * x, -2.638, -0.165))
	end
	boneco = m
	return m
end

-- largura (X) e fundura (Z) do membro nas alturas "ys" (do corpo base), para cada lado do eixo dele
local function perfil(personagem: Model, parte: BasePart, ys: { number }, altura: number): { { number } }
	local r = {}
	for i, y in ys do
		local o = parte.CFrame * CFrame.new(0, y * altura, 0)
		r[i] = { superficie(personagem, parte, o.Position, o.RightVector), superficie(personagem, parte, o.Position, -o.RightVector),
			superficie(personagem, parte, o.Position, -o.LookVector), superficie(personagem, parte, o.Position, o.LookVector) }
	end
	return r
end
local perfisBase: { [string]: { { number } } } = {}

-- quanto esticar (e empurrar) uma peça de volta inteira para caber no membro de agora: em cada eixo, o menor
-- aumento em que nenhuma altura medida passa da peça
local function ajusteMembro(personagem: Model, parte: BasePart, base: Vector3, ys: { number }): (Vector3, CFrame)
	local altura = parte.Size.Y / base.Y
	local agora = perfil(personagem, parte, ys, altura)
	local chave = parte.Name .. table.concat(ys, ",")
	if not perfisBase[chave] then
		perfisBase[chave] = perfil(manequim(), (manequim() :: any)[parte.Name], ys, 1)
	end
	local antes = perfisBase[chave]
	local function eixo(a: number, b: number): (number, number)
		local cresceu = 0.1
		for i in ys do
			cresceu = math.max(cresceu, (agora[i][a] + agora[i][b]) / math.max(antes[i][a] + antes[i][b], 0.1))
		end
		local meio = 0
		for i in ys do
			meio += ((agora[i][a] - agora[i][b]) - cresceu * (antes[i][a] - antes[i][b])) / 2 / #ys
		end
		local falta = 0
		for i in ys do
			falta = math.max(falta, (agora[i][a] - meio) / math.max(antes[i][a], 0.15) - cresceu, (agora[i][b] + meio) / math.max(antes[i][b], 0.15) - cresceu)
		end
		return cresceu + math.min(falta, 0.35), meio
	end
	local x, meioX = eixo(1, 2)
	local z, meioZ = eixo(3, 4)
	return Vector3.new(x, altura, z), CFrame.new(meioX, 0, meioZ)
end

-- quanto o tronco de agora é maior que o "Man": escala e quanto o meio andou para trás (peito e costas crescem
-- diferente)
local function medirTronco(personagem: Model, tronco: BasePart): (Vector3, number)
	local s = tronco.Size / BASE.UpperTorso
	local frente, tras, topo = 0, 0, 0
	for _, y in { -0.3, 0, 0.2, 0.4, 0.6, 0.75 } do
		for _, x in { -0.45, 0, 0.45 } do
			local o = tronco.CFrame * CFrame.new(x * s.X, y * s.Y, 0)
			frente = math.max(frente, superficie(personagem, tronco, o.Position, o.LookVector))
			tras = math.max(tras, superficie(personagem, tronco, o.Position, -o.LookVector))
		end
	end
	for _, x in { -0.5, 0.5 } do
		for _, z in { 0, 0.2 } do
			local o = tronco.CFrame * CFrame.new(x * s.X, 0.3 * s.Y, z * s.Z)
			topo = math.max(topo, 0.3 * s.Y + superficie(personagem, tronco, o.Position, o.UpVector))
		end
	end
	return Vector3.new(s.X, math.max(s.Y, topo / 1.011), math.max(s.Z, (frente + tras) / 2 / PEITO)), (tras - frente) / 2
end

-- ------------------------------------------------------------------ cada equipamento
-- (personagem, pasta, o nível, o que mais está à mostra)
local MONTAR: { [string]: (Model, Instance, number, { [string]: number }) -> () } = {}

-- elmo escuro com a crina preta
MONTAR.Elmo = function(personagem, pasta, nivel)
	local cabeca = parteDe(personagem, "Head")
	if cabeca then
		local s = cabeca.Size / BASE.Head
		tingir(por(pasta, cabeca, "Elmo", s), nivel)
		porNivel(pasta, cabeca, "ElmoNivel", nivel, "", s)
		por(pasta, cabeca, "ElmoCrista", s)
	end
end

-- corrente em volta do pescoço e o medalhão no meio do peito
MONTAR.ColarHercules = function(personagem, pasta, nivel)
	local tronco = parteDe(personagem, "UpperTorso")
	if tronco then
		local s, atras = medirTronco(personagem, tronco)
		tingir(por(pasta, tronco, "Corrente", s, CFrame.new(0, 0, atras)), nivel)
		local disco = CFrame.new(0, 0.40 * s.Y - 0.44 * s.X, atras - 0.58 * s.Z)
		tingir(por(pasta, tronco, "Medalhao", Vector3.one * s.X, disco), nivel)
		porNivel(pasta, tronco, "MedalhaNivel", nivel, "", Vector3.one * s.X, disco)
	end
end

-- sandália no pé; na canela, a tornozeleira com a asa (justa) e o cadarço, que alarga com a panturrilha
MONTAR.SandaliasHermes = function(personagem, pasta, nivel)
	for lado, fim in { Right = "", Left = "_E" } do
		local pe, canela = parteDe(personagem, lado .. "Foot"), parteDe(personagem, lado .. "LowerLeg")
		if pe then
			tingir(por(pasta, pe, "Sandalia" .. fim, pe.Size / BASE.Foot), nivel)
		end
		if canela then
			local s = canela.Size / BASE.LowerLeg
			tingir(por(pasta, canela, "Tornozeleira" .. fim, s), nivel)
			local direita, esquerda, frente, tras = 0, 0, 0, 0
			for _, y in { 0.1, 0.2, 0.3, 0.4, 0.5, 0.6 } do
				local o = canela.CFrame * CFrame.new(0, y * s.Y, 0)
				direita = math.max(direita, superficie(personagem, canela, o.Position, o.RightVector))
				esquerda = math.max(esquerda, superficie(personagem, canela, o.Position, -o.RightVector))
				frente = math.max(frente, superficie(personagem, canela, o.Position, o.LookVector))
				tras = math.max(tras, superficie(personagem, canela, o.Position, -o.LookVector))
			end
			local larga = Vector3.new(math.max(s.X, (direita + esquerda) / BASE.LowerLeg.X), s.Y, math.max(s.Z, (frente + tras) / BASE.LowerLeg.Z))
			local meio = CFrame.new((direita - esquerda) / 2, 0, (tras - frente) / 2)
			tingir(por(pasta, canela, "Cadarco" .. fim, larga, meio), nivel)
			porNivel(pasta, canela, "CanelaNivel", nivel, fim, larga, meio)
		end
	end
end

-- pendura a capa "nome" na dobradiça dos ombros; ela balança na tela de cada um (src/client/capa.client.luau)
local function pendurar(personagem: Model, tronco: BasePart, s: Vector3, atras: number, criar: (Vector3, CFrame) -> Weld?)
	local dobradica = CFrame.new(0, 0.8 * s.Y, atras + 0.52 * s.Z)
	local solda = criar(Vector3.new(s.X, tronco.Size.Y / BASE.UpperTorso.Y, s.X), dobradica)
	local capa = solda and solda.Part1
	if not solda or not capa then
		return
	end
	-- a capa descansa por cima da saia da tanga (src/server/Roupa.luau, vestida antes), sem ela furar o pano
	local repouso = 0
	local roupa = personagem:FindFirstChild("Roupa")
	for _, p in (if roupa then roupa:GetChildren() else {}) do
		if p:IsA("MeshPart") then
			local c = tronco.CFrame:PointToObjectSpace(p.Position)
			local sobra = c.Z + p.Size.Z / 2 + 0.05 - (dobradica.Z + 0.15 * s.X)
			repouso = math.max(repouso, math.atan2(sobra, dobradica.Y - c.Y + p.Size.Y / 2))
		end
	end
	solda:SetAttribute("Base", dobradica * CFrame.Angles(-repouso, 0, 0))
	solda.C0 = dobradica * CFrame.Angles(-repouso, 0, 0)
	capa:SetAttribute("Capa", true)
end

-- a cabeça do leão de capuz (some se o elmo ou a coroa estiverem à mostra), a pele nos ombros com os broches e a capa, que
-- balança na tela de cada um (src/client/capa.client.luau) girando na dobradiça dos ombros
MONTAR.MantoLeao = function(personagem, pasta, nivel, visiveis)
	local cabeca, tronco = parteDe(personagem, "Head"), parteDe(personagem, "UpperTorso")
	if cabeca and not visiveis.Elmo and not visiveis.CoroaApolo then
		local s = cabeca.Size / BASE.Head
		tingir(por(pasta, cabeca, "LeaoRosto", s), nivel)
		tingir(por(pasta, cabeca, "LeaoJuba", s), nivel)
	end
	if tronco then
		local s, atras = medirTronco(personagem, tronco)
		local meio = CFrame.new(0, 0, atras)
		tingir(por(pasta, tronco, "LeaoOmbros", s, meio), nivel)
		-- os broches continuam redondos: não esticam, só acompanham o peito
		local broches = CFrame.new(0, 0.7 * (s.Y - s.X), atras - 0.6 * (s.Z - s.X))
		tingir(por(pasta, tronco, "LeaoBroche", Vector3.one * s.X, broches), nivel)
		porNivel(pasta, tronco, "LeaoNivel", nivel, "", Vector3.one * s.X, broches)
		pendurar(personagem, tronco, s, atras, function(escala, dobradica)
			local solda = por(pasta, tronco, "LeaoCapa", escala, dobradica)
			tingir(solda, nivel)
			return solda
		end)
	end
end

-- o manto azul: o pano enrolado nos ombros com os dois broches, e a capa
MONTAR.MantoZeus = function(personagem, pasta, nivel)
	local tronco = parteDe(personagem, "UpperTorso")
	if tronco then
		local s, atras = medirTronco(personagem, tronco)
		porNivel(pasta, tronco, "ZeusGola", nivel, "", s, CFrame.new(0, 0, atras))
		pendurar(personagem, tronco, s, atras, function(escala, dobradica)
			return porNivel(pasta, tronco, "ZeusCapa", nivel, "", escala, dobradica)
		end)
	end
end

MONTAR.CoroaApolo = function(personagem, pasta, nivel)
	local cabeca = parteDe(personagem, "Head")
	if cabeca then
		porNivel(pasta, cabeca, "Coroa", nivel, "", cabeca.Size / BASE.Head)
	end
end

local LADOS = { Right = "", Left = "_E" }

MONTAR.BraceletesHefesto = function(personagem, pasta, nivel)
	for lado, fim in LADOS do
		local braco = parteDe(personagem, lado .. "LowerArm")
		if braco then
			local s, meio = ajusteMembro(personagem, braco, BASE.LowerArm, { -0.36, -0.2, -0.05, 0.1, 0.24 })
			porNivel(pasta, braco, "Bracelete", nivel, fim, s, meio)
		end
	end
end

-- a cúpula cresce em volta do meio do ombro (0,14 acima do meio do braço), para fora, para cima e na fundura
-- raio da cúpula esculpida em cada altura do braço (evolucao.py, ombreira)
local CUPULA = { { -0.1, 0.48 }, { 0, 0.49 }, { 0.1, 0.51 }, { 0.2, 0.51 }, { 0.3, 0.50 }, { 0.4, 0.48 }, { 0.5, 0.44 } }
MONTAR.OmbreirasAtlas = function(personagem, pasta, nivel)
	for lado, fim in LADOS do
		local braco = parteDe(personagem, lado .. "UpperArm")
		if braco then
			local base = braco.Size / BASE.UpperArm
			local fora = if lado == "Right" then 1 else -1
			local topo, larga = 0, 1
			for _, x in { 0, 0.15, 0.3 } do
				local o = braco.CFrame * CFrame.new(x * fora * base.X, 0.14 * base.Y, 0)
				topo = math.max(topo, superficie(personagem, braco, o.Position, o.UpVector))
			end
			-- o quanto a cúpula precisa crescer para nenhum ponto do ombro furar: raios em volta, em cada altura
			for _, linha in CUPULA do
				for _, graus in { -80, -50, -25, 0, 25, 50, 80 } do
					local o = braco.CFrame * CFrame.new(0, linha[1] * base.Y, 0) * CFrame.Angles(0, math.rad(graus), 0)
					larga = math.max(larga, (superficie(personagem, braco, o.Position, o.RightVector * fora) + 0.08) / linha[2])
				end
			end
			-- (a cúpula base sobe 0,62 do centro, com folga de 0,05)
			local e = Vector3.new(larga, math.max(base.Y, (topo + 0.05) / 0.62), larga)
			local centro = Vector3.new(0, 0.14, 0)
			porNivel(pasta, braco, "Ombreira", nivel, fim, e, CFrame.new(centro * base - centro * e))
		end
	end
end

-- por cima do cinto da tanga (src/server/Roupa.luau): acompanha o tamanho e o lugar dele
local CINTO_CENTRO, CINTO_TAMANHO = Vector3.new(0.0188, 0.1728, -0.0320), Vector3.new(1.9565, 0.2290, 1.3503)
MONTAR.CinturaoHipolita = function(personagem, pasta, nivel)
	local quadril = parteDe(personagem, "LowerTorso")
	if quadril then
		local s = quadril.Size / BASE.LowerTorso
		local origem = CFrame.identity
		local roupa = personagem:FindFirstChild("Roupa")
		local cinto = roupa and roupa:FindFirstChild("Tanga_Cinto", true)
		if cinto and cinto:IsA("BasePart") then
			s = Vector3.new(cinto.Size.X / CINTO_TAMANHO.X, s.Y, cinto.Size.Z / CINTO_TAMANHO.Z)
			origem = CFrame.new(quadril.CFrame:PointToObjectSpace(cinto.Position) - CINTO_CENTRO * s)
		end
		porNivel(pasta, quadril, "Cinturao", nivel, "", s, origem)
	end
end

-- a greva na canela e a sandália no pé
MONTAR.GrevasAquiles = function(personagem, pasta, nivel)
	for lado, fim in LADOS do
		local pe, canela = parteDe(personagem, lado .. "Foot"), parteDe(personagem, lado .. "LowerLeg")
		if pe then
			tingir(por(pasta, pe, "Sandalia" .. fim, pe.Size / BASE.Foot), nivel)
		end
		if canela then
			local s, meio = ajusteMembro(personagem, canela, BASE.LowerLeg, { -0.3, -0.15, 0, 0.15, 0.3, 0.42 })
			porNivel(pasta, canela, "Greva", nivel, fim, s, meio)
		end
	end
end

-- cabelo e chapéu (acessórios do avatar) somem debaixo do elmo e do leão; com a coroa, só o chapéu
local function esconderCabelo(personagem: Model, cabelo: boolean, chapeu: boolean)
	for _, a in personagem:GetChildren() do
		local alca = a:IsA("Accessory") and a:FindFirstChild("Handle")
		if alca and alca:IsA("BasePart") then
			local tipo = (a :: Accessory).AccessoryType
			if tipo == Enum.AccessoryType.Hair or alca:FindFirstChild("HairAttachment") then
				alca.Transparency = if cabelo then 1 else 0
			elseif tipo == Enum.AccessoryType.Hat or alca:FindFirstChild("HatAttachment") then
				alca.Transparency = if chapeu then 1 else 0
			end
		end
	end
end

local function montarTudo(personagem: Model, pasta: Instance, usados: { [string]: number })
	for id, nivel in usados do
		local montar = MONTAR[id]
		if montar then
			local ok, erro = pcall(montar, personagem, pasta, math.clamp(nivel, 1, Loja.NIVEL_MAXIMO), usados)
			if not ok then
				warn("[Acessorios]", id, erro)
			end
		end
	end
end

-- monta do zero os equipamentos "usados" (id -> nível) no personagem (troca a pasta "Acessorios" de uma vez)
function Acessorios.vestir(personagem: Model, usados: { [string]: number })
	local pasta = Instance.new("Folder")
	pasta.Name = "Acessorios"
	montarTudo(personagem, pasta, usados)
	-- (só com as malhas no lugar: sem elas, careca à toa)
	local coberta = pasta:FindFirstChild("Elmo") ~= nil or pasta:FindFirstChild("LeaoRosto") ~= nil
	esconderCabelo(personagem, coberta, coberta or usados.CoroaApolo ~= nil)
	local antiga = personagem:FindFirstChild("Acessorios")
	if antiga then
		antiga:Destroy()
	end
	pasta.Parent = personagem
end

-- VITRINE: cada acessório em cada nível, montado no manequim, para as prévias da tela de evolução
-- (ReplicatedStorage.VitrineAcessorios > "Elmo_3"; src/client/Evolucao.luau). Fora do mundo: não custa nada na cena.
function Acessorios.vitrine()
	local vitrine = Instance.new("Folder")
	vitrine.Name = "VitrineAcessorios"
	for id in MONTAR do
		for nivel = 1, Loja.NIVEL_MAXIMO do
			local m = Instance.new("Model")
			m.Name = `{id}_{nivel}`
			montarTudo(manequim(), m, { [id] = nivel })
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored = true
				elseif p:IsA("Weld") or p:IsA("ParticleEmitter") then
					p:Destroy()
				end
			end
			m.Parent = vitrine
		end
	end
	vitrine.Parent = ReplicatedStorage
end

return Acessorios
