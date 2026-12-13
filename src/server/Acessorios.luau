--!strict
-- ACESSÓRIOS no corpo (catálogo e bônus: src/shared/Loja.luau; quem compra e equipa: src/server/Economia.luau).
-- Cada um é montado num ponto do rig (testa, pulso, mão, joelho, cintura, ombro) e MEDIDO no corpo de agora:
-- a superfície é a da parte do corpo e dos músculos por cima (src/server/Corpo.luau), achada por raios contra as
-- caixas de cada peça. Assim a munhequeira abraça o antebraço grande em vez de sumir dentro dele. Quando os
-- músculos crescem, a Economia monta tudo de novo (Economia.ajustar).
-- O corpo "Man" é quadradão (caixas de cantos arredondados): as bandas são blocos um pouco maiores que o membro,
-- como uma faixa de tecido esticada nele (anel redondo afunda nos cantos).
-- Sem efeito colateral ao carregar (dá para testar no Studio com require).

local Acessorios = {}

local M = Enum.Material
local OURO = Color3.fromRGB(226, 182, 74)
local OURO_ESCURO = Color3.fromRGB(170, 124, 40)
local BRANCO = Color3.fromRGB(246, 244, 238)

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
local function nova(pasta: Instance, presa: BasePart, cf: CFrame, tamanho: Vector3, cor: Color3, material: Enum.Material, forma: string?): Part
	local p = Instance.new("Part")
	p.Name = "Acessorio"
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = tamanho
	p.Color = cor
	p.Material = material
	if forma then
		local malha = Instance.new("SpecialMesh")
		malha.MeshType = if forma == "cilindro" then Enum.MeshType.Cylinder else Enum.MeshType.Sphere
		malha.Parent = p
	end
	p.CFrame = cf
	local solda = Instance.new("Weld")
	solda.Part0 = presa
	solda.Part1 = p
	solda.C0 = presa.CFrame:ToObjectSpace(cf)
	solda.Parent = p
	p.Parent = pasta
	return p
end

type Anel = { centro: CFrame, rx: number, rz: number }

-- mede um anel em volta da parte: "local" é o centro no espaço da parte (Y = ao longo do membro); mede em cima,
-- no meio e embaixo da faixa e fica com a maior medida (o anel não entra no corpo em nenhum ponto)
local function medir(personagem: Model, parte: BasePart, centroLocal: CFrame, altura: number): Anel
	local cf = parte.CFrame * centroLocal
	local direita, frente, cima = cf.RightVector, cf.LookVector, cf.UpVector
	local px, nx, pz, nz = 0, 0, 0, 0
	for _, dy in { -altura / 2, -altura / 4, 0, altura / 4, altura / 2 } do
		local o = cf.Position + cima * dy
		px = math.max(px, superficie(personagem, parte, o, direita))
		nx = math.max(nx, superficie(personagem, parte, o, -direita))
		pz = math.max(pz, superficie(personagem, parte, o, frente))
		nz = math.max(nz, superficie(personagem, parte, o, -frente))
	end
	-- centro do anel no meio do que mediu (o membro nem sempre está centrado na caixa)
	local centro = cf * CFrame.new((px - nx) / 2, 0, -(pz - nz) / 2)
	return { centro = centro, rx = (px + nx) / 2, rz = (pz + nz) / 2 }
end

-- faixa em volta do anel, deslocada dy ao longo do membro, com folga
local function faixa(pasta: Instance, presa: BasePart, anel: Anel, dy: number, altura: number, folga: number, cor: Color3, material: Enum.Material): Part
	local cf = anel.centro * CFrame.new(0, dy, 0)
	return nova(pasta, presa, cf, Vector3.new(2 * (anel.rx + folga), altura, 2 * (anel.rz + folga)), cor, material)
end

local function parteDe(personagem: Model, nome: string): BasePart?
	local p = personagem:FindFirstChild(nome)
	return if p and p:IsA("BasePart") then p else nil
end

local function anexo(parte: BasePart, nome: string): Vector3
	local a = parte:FindFirstChild(nome)
	return if a and a:IsA("Attachment") then a.Position else Vector3.zero
end

-- ------------------------------------------------------------------ cada acessório
local MONTAR: { [string]: (Model, Instance, Color3) -> () } = {}

-- faixa de atleta na testa: vermelha com duas listras brancas e o nó atrás com as pontas caindo
MONTAR.FaixaCabeca = function(personagem, pasta, cor)
	local cabeca = parteDe(personagem, "Head")
	if not cabeca then
		return
	end
	local s = cabeca.Size
	local anel = medir(personagem, cabeca, CFrame.new(0, s.Y * 0.3, 0), s.Y * 0.14)
	-- a faixa vai da testa até atrás da orelha; dali para trás fica debaixo do cabelo (e as pontas não furam o cabelo)
	local function pano(dy: number, altura: number, folga: number, c: Color3)
		local frente, atras = anel.rz + folga, anel.rz * 0.35
		nova(pasta, cabeca, anel.centro * CFrame.new(0, dy, (atras - frente) / 2), Vector3.new(2 * (anel.rx + folga), altura, frente + atras), c, M.Fabric)
	end
	pano(0, s.Y * 0.15, 0.03, cor)
	for _, dy in { -s.Y * 0.045, s.Y * 0.045 } do
		pano(dy, s.Y * 0.025, 0.04, BRANCO)
	end
	-- nó e as duas pontas atrás (+Z é atrás da cabeça)
	local atras = anel.centro * CFrame.new(0, -0.02, anel.rz + 0.16) -- por cima do cabelo
	nova(pasta, cabeca, atras, Vector3.new(0.16, 0.16, 0.1), cor, M.Fabric, "esfera")
	for _, lado in { -1, 1 } do
		nova(pasta, cabeca, atras * CFrame.Angles(0.25, 0, lado * 0.35) * CFrame.new(0, -0.22, 0.03), Vector3.new(0.13, 0.4, 0.04), cor, M.Fabric)
	end
end

-- coroa de louros de ouro: aro fino e duas fileiras de folhas (elipsoides) subindo para a frente, aberta na testa
MONTAR.CoroaLouros = function(personagem, pasta, cor)
	local cabeca = parteDe(personagem, "Head")
	if not cabeca then
		return
	end
	local s = cabeca.Size
	local anel = medir(personagem, cabeca, CFrame.new(0, s.Y * 0.36, 0), s.Y * 0.08)
	faixa(pasta, cabeca, anel, 0, 0.05, 0.03, OURO_ESCURO, M.Metal)
	local rx, rz = anel.rx + 0.05, anel.rz + 0.05
	for _, lado in { -1, 1 } do
		for k = 0, 7 do
			-- de trás (a = 0) até perto da testa (a = 0,86 pi), dos dois lados
			local a = (k + 0.5) / 8 * math.pi * 0.86
			for camada = 0, 1 do
				local x, z = lado * math.sin(a) * rx, math.cos(a) * rz -- +Z atrás
				local tangente = math.atan2(lado * math.cos(a) * rx, -math.sin(a) * rz)
				local folha = anel.centro * CFrame.new(x * (1 + camada * 0.06), 0.04 + camada * 0.08, z * (1 + camada * 0.06))
					* CFrame.Angles(0, tangente, 0) * CFrame.Angles(0.55 + camada * 0.25, 0, lado * (0.35 + camada * 0.2))
				nova(pasta, cabeca, folha, Vector3.new(0.12, 0.06, 0.36), if (k + camada) % 2 == 0 then cor else OURO, M.Metal, "esfera")
			end
		end
	end
	-- frutinhas no meio da testa
	local frente = anel.centro * CFrame.new(0, 0.02, -rz - 0.01)
	for _, lado in { -1, 1 } do
		nova(pasta, cabeca, frente * CFrame.new(lado * 0.12, 0, 0), Vector3.one * 0.08, Color3.fromRGB(180, 30, 40), M.SmoothPlastic, "esfera")
	end
end

-- munhequeira: no fim do antebraço, logo acima do pulso; preta com a listra colorida no meio
MONTAR.Munhequeiras = function(personagem, pasta, cor)
	for _, lado in { "Right", "Left" } do
		local antebraco = parteDe(personagem, lado .. "LowerArm")
		if not antebraco then
			continue
		end
		local pulso = anexo(antebraco, lado .. "WristRigAttachment")
		local altura = antebraco.Size.Y * 0.2
		local anel = medir(personagem, antebraco, CFrame.new(pulso + Vector3.new(0, altura * 0.55, 0)), altura)
		faixa(pasta, antebraco, anel, 0, altura, 0.04, cor, M.Fabric)
		faixa(pasta, antebraco, anel, 0, altura * 0.22, 0.065, Color3.fromRGB(200, 40, 40), M.Fabric)
		for _, dy in { -altura / 2, altura / 2 } do
			faixa(pasta, antebraco, anel, dy, 0.03, 0.06, Color3.fromRGB(60, 60, 66), M.Fabric)
		end
	end
end

-- bandagem: fita branca enrolada nos nós dos dedos (uma volta larga e duas finas cruzadas por cima) e no pulso
MONTAR.Bandagens = function(personagem, pasta, cor)
	for _, lado in { "Right", "Left" } do
		local mao = parteDe(personagem, lado .. "Hand")
		if not mao then
			continue
		end
		local s = mao.Size
		local anel = medir(personagem, mao, CFrame.new(0, s.Y * 0.02, 0), s.Y * 0.26)
		faixa(pasta, mao, anel, 0, s.Y * 0.26, 0.025, cor, M.Fabric)
		for k, inclinacao in { -0.28, 0.28 } do
			local volta = faixa(pasta, mao, anel, (k - 1.5) * s.Y * 0.08, 0.045, 0.045, Color3.fromRGB(222, 216, 204), M.Fabric)
			local solda = volta:FindFirstChildOfClass("Weld") :: Weld
			solda.C0 *= CFrame.Angles(inclinacao, 0, 0)
		end
		local pulso = medir(personagem, mao, CFrame.new(anexo(mao, lado .. "WristRigAttachment") - Vector3.new(0, s.Y * 0.06, 0)), s.Y * 0.12)
		faixa(pasta, mao, pulso, 0, s.Y * 0.12, 0.03, cor, M.Fabric)
	end
end

-- joelheira de neoprene: tubo no joelho com bordas e o logo na frente
MONTAR.Joelheiras = function(personagem, pasta, cor)
	for _, lado in { "Right", "Left" } do
		local canela = parteDe(personagem, lado .. "LowerLeg")
		if not canela then
			continue
		end
		local joelho = anexo(canela, lado .. "KneeRigAttachment")
		local altura = canela.Size.Y * 0.3
		local anel = medir(personagem, canela, CFrame.new(joelho - Vector3.new(0, altura * 0.5, 0)), altura)
		faixa(pasta, canela, anel, 0, altura, 0.025, cor, M.Fabric)
		for _, dy in { -altura / 2, altura / 2 } do
			faixa(pasta, canela, anel, dy, 0.05, 0.05, Color3.fromRGB(70, 70, 78), M.Fabric)
		end
		-- logo vermelho na frente (-Z)
		local frente = anel.centro * CFrame.new(0, 0, -(anel.rz + 0.05))
		nova(pasta, canela, frente * CFrame.Angles(0, 0, math.pi / 4), Vector3.new(0.22, 0.22, 0.02), Color3.fromRGB(200, 40, 40), M.SmoothPlastic)
	end
end

-- cinto de levantamento: couro largo (mais alto atrás), costura clara, fivela de ouro com pino e passador
MONTAR.CintoCouro = function(personagem, pasta, cor)
	local quadril = parteDe(personagem, "LowerTorso")
	if not quadril then
		return
	end
	local s = quadril.Size
	local altura = s.Y * 0.75
	local anel = medir(personagem, quadril, CFrame.new(0, s.Y * 0.12, 0), altura)
	faixa(pasta, quadril, anel, 0, altura, 0.04, cor, M.Leather)
	for _, dy in { -altura * 0.4, altura * 0.4 } do
		faixa(pasta, quadril, anel, dy, 0.025, 0.05, Color3.fromRGB(196, 160, 110), M.Fabric) -- costura
	end
	-- atrás mais largo (apoia a lombar)
	nova(pasta, quadril, anel.centro * CFrame.new(0, 0, anel.rz + 0.02), Vector3.new(s.X * 0.5, altura * 1.35, 0.08), cor, M.Leather)
	-- fivela na frente (-Z): moldura de ouro, pino e a ponta do cinto passando
	local f = anel.centro * CFrame.new(0, 0, -(anel.rz + 0.07))
	local l, a = altura * 0.85, altura * 0.95
	for _, dx in { -l / 2, l / 2 } do
		nova(pasta, quadril, f * CFrame.new(dx, 0, 0), Vector3.new(0.07, a, 0.06), OURO, M.Metal)
	end
	for _, dy in { -a / 2, a / 2 } do
		nova(pasta, quadril, f * CFrame.new(0, dy, 0), Vector3.new(l + 0.07, 0.07, 0.06), OURO, M.Metal)
	end
	nova(pasta, quadril, f * CFrame.new(-l * 0.1, 0, -0.01), Vector3.new(l * 0.75, 0.05, 0.05), OURO_ESCURO, M.Metal)
	nova(pasta, quadril, f * CFrame.new(l / 2 + 0.25, 0, 0.02), Vector3.new(0.4, altura * 0.8, 0.05), cor, M.Leather)
end

-- toalha dobrada em cima do ombro esquerdo: uma ponta caindo na frente e outra (mais comprida) atrás, com listras
MONTAR.Toalha = function(personagem, pasta, cor)
	local tronco = parteDe(personagem, "UpperTorso")
	if not tronco then
		return
	end
	local s = tronco.Size
	local x = -s.X * 0.27
	local largura = s.X * 0.26
	-- altura do ombro (o trapézio grande levanta) medida na frente, no meio e atrás
	local yTopo = 0
	for _, z in { -s.Z * 0.3, 0, s.Z * 0.3 } do
		local base = tronco.CFrame * CFrame.new(x, s.Y * 0.2, z)
		yTopo = math.max(yTopo, s.Y * 0.2 + superficie(personagem, tronco, base.Position, base.UpVector))
	end
	local esp = 0.08
	-- as duas pontas caindo (frente curta, costas comprida): cada uma fica no mais fundo do peito ou das costas ao
	-- longo dela toda (peitoral e dorsal grandes empurram o pano para fora)
	local pontas = { { lado = -1, comprimento = s.Y * 0.42, z = 0 }, { lado = 1, comprimento = s.Y * 0.62, z = 0 } }
	for _, ponta in pontas do
		local dir = tronco.CFrame.LookVector * ponta.lado
		local fundo = 0
		for k = 0, 4 do
			local y = yTopo - 0.1 - ponta.comprimento * k / 4
			fundo = math.max(fundo, superficie(personagem, tronco, (tronco.CFrame * CFrame.new(x, y, 0)).Position, dir))
		end
		ponta.z = fundo + esp / 2 + 0.02
	end
	local zFrente, zTras = pontas[1].z, pontas[2].z
	-- por cima do ombro, de uma ponta à outra
	nova(pasta, tronco, tronco.CFrame * CFrame.new(x, yTopo + esp / 2, (zTras - zFrente) / 2), Vector3.new(largura, esp, zFrente + zTras), cor, M.Fabric)
	-- dobras arredondadas onde o pano vira para baixo
	for _, z in { -zFrente, zTras } do
		local dobra = tronco.CFrame * CFrame.new(x, yTopo - 0.02, z)
		nova(pasta, tronco, dobra * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(0.14, largura, 0.14), cor, M.Fabric, "cilindro") -- malha de cilindro: eixo Y
	end
	for _, ponta in pontas do
		local pano = tronco.CFrame * CFrame.new(x, yTopo - 0.02 - ponta.comprimento / 2, ponta.lado * ponta.z)
		nova(pasta, tronco, pano, Vector3.new(largura, ponta.comprimento, esp), cor, M.Fabric)
		-- duas listras perto da ponta
		for _, k in { 0.32, 0.4 } do
			nova(pasta, tronco, pano * CFrame.new(0, -ponta.comprimento * k, ponta.lado * 0.006), Vector3.new(largura + 0.01, 0.05, esp + 0.01), Color3.fromRGB(170, 40, 40), M.Fabric)
		end
		-- franjinha na ponta
		nova(pasta, tronco, pano * CFrame.new(0, -ponta.comprimento / 2 - 0.03, 0), Vector3.new(largura * 0.95, 0.06, esp * 0.6), Color3.fromRGB(220, 214, 200), M.Fabric)
	end
end

-- monta do zero os acessórios "ids" no personagem (troca a pasta "Acessorios" de uma vez)
function Acessorios.vestir(personagem: Model, ids: { string }, cores: { [string]: Color3 })
	local pasta = Instance.new("Folder")
	pasta.Name = "Acessorios"
	for _, id in ids do
		local montar = MONTAR[id]
		if montar then
			local ok, erro = pcall(montar, personagem, pasta, cores[id] or Color3.new(1, 1, 1))
			if not ok then
				warn("[Acessorios]", id, erro)
			end
		end
	end
	local antiga = personagem:FindFirstChild("Acessorios")
	if antiga then
		antiga:Destroy()
	end
	pasta.Parent = personagem
end

return Acessorios
