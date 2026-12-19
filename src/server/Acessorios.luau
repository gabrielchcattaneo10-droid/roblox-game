--!strict
-- EQUIPAMENTOS no corpo (catálogo e bônus: src/shared/Loja.luau; quem compra e equipa: src/server/Economia.luau).
-- São malhas esculpidas com textura (tools/equipamentos/gerar.py -> assets/equipamentos.glb, importado em
-- ServerStorage > ModelosEquipamentos), cada uma feita para uma parte do corpo "Man" sem músculos. Aqui cada peça é
-- soldada na parte dela e ESTICADA para caber no corpo de agora: a superfície (a parte e os músculos por cima,
-- src/server/Corpo.luau) é medida por raios. Quando os músculos crescem, a Economia monta tudo de novo.
-- Elmo e Manto do Leão cobrem a cabeça inteira: escondem o cabelo e o chapéu enquanto aparecem.
-- Sem efeito colateral ao carregar (dá para testar no Studio com require).

local ServerStorage = game:GetService("ServerStorage")

local Acessorios = {}

local Malhas = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("EquipamentosMalhas")) :: { [string]: { parte: string, centro: Vector3, tamanho: Vector3 } }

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
}
local PEITO = 0.54 -- do centro do tronco até o peito e até as costas
local GIRO = CFrame.Angles(0, math.pi, 0) -- desfaz o giro do Import 3D

local function parteDe(personagem: Model, nome: string): BasePart?
	local p = personagem:FindFirstChild(nome)
	return if p and p:IsA("BasePart") then p else nil
end

local avisou = false
local function modelo(nome: string): MeshPart?
	local pasta = ServerStorage:FindFirstChild("ModelosEquipamentos")
	if pasta then
		for _, d in pasta:GetDescendants() do -- (o Import 3D põe cada malha num Model com nome parecido)
			if d:IsA("MeshPart") and d.Name == nome then
				return d
			end
		end
	end
	if not avisou then
		avisou = true
		warn(`[Acessorios] malha {nome} não está em ServerStorage.ModelosEquipamentos (importe assets/equipamentos.glb lá)`)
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
-- (personagem, pasta, o que mais está à mostra)
local MONTAR: { [string]: (Model, Instance, { [string]: boolean }) -> () } = {}

-- elmo escuro com a crina preta
MONTAR.Elmo = function(personagem, pasta)
	local cabeca = parteDe(personagem, "Head")
	if cabeca then
		local s = cabeca.Size / BASE.Head
		por(pasta, cabeca, "Elmo", s)
		por(pasta, cabeca, "ElmoCrista", s)
	end
end

-- corrente em volta do pescoço e o medalhão no meio do peito
MONTAR.ColarHercules = function(personagem, pasta)
	local tronco = parteDe(personagem, "UpperTorso")
	if tronco then
		local s, atras = medirTronco(personagem, tronco)
		por(pasta, tronco, "Corrente", s, CFrame.new(0, 0, atras))
		por(pasta, tronco, "Medalhao", Vector3.one * s.X, CFrame.new(0, 0.40 * s.Y - 0.44 * s.X, atras - 0.58 * s.Z))
	end
end

-- sandália no pé; na canela, a tornozeleira com a asa (justa) e o cadarço, que alarga com a panturrilha
MONTAR.SandaliasHermes = function(personagem, pasta)
	for lado, fim in { Right = "", Left = "_E" } do
		local pe, canela = parteDe(personagem, lado .. "Foot"), parteDe(personagem, lado .. "LowerLeg")
		if pe then
			por(pasta, pe, "Sandalia" .. fim, pe.Size / BASE.Foot)
		end
		if canela then
			local s = canela.Size / BASE.LowerLeg
			por(pasta, canela, "Tornozeleira" .. fim, s)
			local direita, esquerda, frente, tras = 0, 0, 0, 0
			for _, y in { 0.1, 0.2, 0.3, 0.4, 0.5, 0.6 } do
				local o = canela.CFrame * CFrame.new(0, y * s.Y, 0)
				direita = math.max(direita, superficie(personagem, canela, o.Position, o.RightVector))
				esquerda = math.max(esquerda, superficie(personagem, canela, o.Position, -o.RightVector))
				frente = math.max(frente, superficie(personagem, canela, o.Position, o.LookVector))
				tras = math.max(tras, superficie(personagem, canela, o.Position, -o.LookVector))
			end
			local larga = Vector3.new(math.max(s.X, (direita + esquerda) / BASE.LowerLeg.X), s.Y, math.max(s.Z, (frente + tras) / BASE.LowerLeg.Z))
			por(pasta, canela, "Cadarco" .. fim, larga, CFrame.new((direita - esquerda) / 2, 0, (tras - frente) / 2))
		end
	end
end

-- a cabeça do leão de capuz (some se o elmo estiver à mostra), a pele nos ombros com os broches e a capa, que
-- balança na tela de cada um (src/client/capa.client.luau) girando na dobradiça dos ombros
MONTAR.MantoLeao = function(personagem, pasta, visiveis)
	local cabeca, tronco = parteDe(personagem, "Head"), parteDe(personagem, "UpperTorso")
	if cabeca and not visiveis.Elmo then
		local s = cabeca.Size / BASE.Head
		por(pasta, cabeca, "LeaoRosto", s)
		por(pasta, cabeca, "LeaoJuba", s)
	end
	if tronco then
		local s, atras = medirTronco(personagem, tronco)
		local meio = CFrame.new(0, 0, atras)
		por(pasta, tronco, "LeaoOmbros", s, meio)
		-- os broches continuam redondos: não esticam, só acompanham o peito
		por(pasta, tronco, "LeaoBroche", Vector3.one * s.X, CFrame.new(0, 0.7 * (s.Y - s.X), atras - 0.6 * (s.Z - s.X)))
		local dobradica = CFrame.new(0, 0.8 * s.Y, atras + 0.52 * s.Z)
		local solda = por(pasta, tronco, "LeaoCapa", Vector3.new(s.X, tronco.Size.Y / BASE.UpperTorso.Y, s.X), dobradica)
		if solda then
			-- a capa descansa por cima da saia da tanga (src/server/Roupa.luau, vestida antes), sem ela furar o pelo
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
		end
	end
end

-- cabelo e chapéu (acessórios do avatar) somem debaixo do elmo e do leão
local function esconderCabelo(personagem: Model, esconder: boolean)
	for _, a in personagem:GetChildren() do
		local alca = a:IsA("Accessory") and a:FindFirstChild("Handle")
		if alca and alca:IsA("BasePart") then
			local tipo = (a :: Accessory).AccessoryType
			if tipo == Enum.AccessoryType.Hair or tipo == Enum.AccessoryType.Hat or alca:FindFirstChild("HairAttachment") or alca:FindFirstChild("HatAttachment") then
				alca.Transparency = if esconder then 1 else 0
			end
		end
	end
end

-- monta do zero os equipamentos "ids" no personagem (troca a pasta "Acessorios" de uma vez)
function Acessorios.vestir(personagem: Model, ids: { string })
	local pasta = Instance.new("Folder")
	pasta.Name = "Acessorios"
	local visiveis: { [string]: boolean } = {}
	for _, id in ids do
		visiveis[id] = true
	end
	for _, id in ids do
		local montar = MONTAR[id]
		if montar then
			local ok, erro = pcall(montar, personagem, pasta, visiveis)
			if not ok then
				warn("[Acessorios]", id, erro)
			end
		end
	end
	-- (só com as malhas no lugar: sem elas, careca à toa)
	esconderCabelo(personagem, pasta:FindFirstChild("Elmo") ~= nil or pasta:FindFirstChild("LeaoRosto") ~= nil)
	local antiga = personagem:FindFirstChild("Acessorios")
	if antiga then
		antiga:Destroy()
	end
	pasta.Parent = personagem
end

return Acessorios
