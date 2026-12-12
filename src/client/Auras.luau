--!strict
-- AURAS DAS CLASSES (só visual, montadas na tela de cada jogador para todos os personagens; quem liga e desliga é
-- src/client/auras.client.luau, pela classe no atributo "Classe" do jogador; catálogo: src/shared/Classes.luau).
--   comum: nada | rara: brilho azul nos pés | épica: névoa roxa subindo | lendária: aura dourada e brilhos
--   mítica: fogo rubi e faíscas
--   Hércules: fogo dourado e olhos dourados | Ares: fogo vermelho, fumaça e olhos vermelhos
--   Thor: raios nos braços e olhos azuis | Atlas: pedras girando em volta e poeira dourada
--   Zeus: raios pelo corpo todo, faíscas e olhos azuis brilhando | Dev (O Criador): buraco negro de partículas
--   roxas girando, esferas escuras em órbita e olhos roxos
-- Auras.aplicar(personagem, classeId) monta e devolve a função que desmonta.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Classes"))

local Auras = {}

local FAISCA = "rbxasset://textures/particles/sparkles_main.dds"
local FOGO = "rbxasset://textures/particles/fire_main.dds"
local FUMACA = "rbxasset://textures/particles/smoke_main.dds"
local rgb = Color3.fromRGB

local function nova(classe: string, props: { [string]: any }, pai: Instance?): any
	local i = Instance.new(classe)
	for k, v in props do
		(i :: any)[k] = v
	end
	if pai then
		i.Parent = pai
	end
	return i
end

local function seqNumero(pontos: { { number } }): NumberSequence
	local lista = {}
	for _, p in pontos do
		table.insert(lista, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(lista)
end

local function parte(pai: Instance, tamanho: Vector3, cor: Color3, material: Enum.Material?, forma: Enum.PartType?): Part
	local p = nova("Part", {
		Name = "Aura", Size = tamanho, Color = cor, Material = material or Enum.Material.Neon, Anchored = true, CanCollide = false, CanQuery = false,
		CanTouch = false, CastShadow = false, Massless = true,
	}, pai)
	if forma then
		p.Shape = forma
	end
	return p
end

-- emissor no volume do tronco (a aura "veste" o corpo)
local function emissor(parteCorpo: BasePart, props: { [string]: any }): ParticleEmitter
	local base: { [string]: any } = {
		Name = "Aura", Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, LightEmission = 0.8,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60), SpreadAngle = Vector2.new(15, 15),
	}
	for k, v in props do
		base[k] = v
	end
	return nova("ParticleEmitter", base, parteCorpo)
end

-- olhos brilhando: dois discos de neon na frente do rosto, com um rastro de luz
local function olhos(personagem: Model, pasta: Instance, cor: Color3, seguir: { { parte: BasePart, presa: BasePart, offset: CFrame } })
	local cabeca = personagem:FindFirstChild("Head")
	if not cabeca or not cabeca:IsA("BasePart") then
		return
	end
	local s = cabeca.Size
	for _, lado in { -1, 1 } do
		local olho = parte(pasta, Vector3.new(0.02, s.X * 0.13, s.X * 0.13), cor, Enum.Material.Neon, Enum.PartType.Cylinder)
		-- a frente da cabeça é -Z; o disco (eixo X do cilindro) virado para a frente
		local offset = CFrame.new(lado * s.X * 0.165, s.Y * 0.06, -s.Z * 0.47) * CFrame.Angles(0, math.pi / 2, 0)
		table.insert(seguir, { parte = olho, presa = cabeca, offset = offset })
		nova("ParticleEmitter", {
			Texture = FAISCA, Color = ColorSequence.new(cor), LightEmission = 1, Size = seqNumero({ { 0, 0.25 }, { 1, 0 } }), Transparency = seqNumero({ { 0, 0.2 }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.3, 0.5), Rate = 12, Speed = NumberRange.new(0.3, 0.8), SpreadAngle = Vector2.new(20, 20),
		}, olho)
	end
	nova("PointLight", { Color = cor, Range = 5, Brightness = 0.5 }, cabeca).Name = "Aura"
end

-- raios: linhas quebradas de neon entre dois pontos, trocando várias vezes por segundo
type Raio = { partes: { Part }, brilho: { Part }, vida: number }
-- ponto na pele: na casca de uma parte do corpo ou de um músculo (os raios correm por fora do corpo, não dentro)
local function pontoNoCorpo(pecas: { BasePart }): Vector3
	local p = pecas[math.random(1, #pecas)]
	local h = p.Size / 2
	local a = math.random() * math.pi * 2
	local y = (math.random() * 2 - 1) * 0.8
	local folga = if p.Parent and p.Parent.Name == "Musculos" then 1.05 else 1.12
	local ponto = (p.CFrame * CFrame.new(math.cos(a) * h.X * folga, y * h.Y, math.sin(a) * h.Z * folga)).Position
	-- um pouco para fora do eixo do corpo: os gomos se sobrepõem e o ponto pode cair dentro de outro músculo
	local modelo = p:FindFirstAncestorOfClass("Model")
	local raiz = modelo and modelo:FindFirstChild("HumanoidRootPart")
	local centro = if raiz and raiz:IsA("BasePart") then raiz.Position else p.Position
	local fora = Vector3.new(ponto.X - centro.X, 0, ponto.Z - centro.Z)
	return if fora.Magnitude > 0.01 then ponto + fora.Unit * 0.35 else ponto
end

local function desenharRaio(r: Raio, de: Vector3, ate: Vector3, cor: Color3)
	local n = #r.partes
	local antes = de
	local dir = ate - de
	for k = 1, n do
		local alvo = if k == n then ate else de + dir * (k / n) + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * (0.15 + dir.Magnitude * 0.25)
		local p = r.partes[k]
		local comprimento = (alvo - antes).Magnitude
		p.Size = Vector3.new(0.09, 0.09, comprimento)
		p.CFrame = CFrame.lookAt((antes + alvo) / 2, alvo)
		p.Color = Color3.new(1, 1, 1):Lerp(cor, 0.35) -- miolo quase branco
		p.Transparency = 0
		local b = r.brilho[k]
		b.Size = Vector3.new(0.4, 0.4, comprimento + 0.1)
		b.CFrame = p.CFrame
		b.Color = cor
		b.Transparency = 0.75
		antes = alvo
	end
end

function Auras.aplicar(personagem: Model, classeId: string?): () -> ()
	local classe = Config.obter(classeId)
	if not classe or classe.raridade == "comum" then
		return function() end
	end
	local raiz = personagem:FindFirstChild("HumanoidRootPart")
	local tronco = personagem:FindFirstChild("UpperTorso")
	if not raiz or not raiz:IsA("BasePart") or not tronco or not tronco:IsA("BasePart") then
		return function() end
	end
	local pasta = nova("Folder", { Name = "AuraLocal" }, Workspace)
	local criados: { Instance } = { pasta }
	local function guardar(i: Instance)
		table.insert(criados, i)
	end
	local seguir: { { parte: BasePart, presa: BasePart, offset: CFrame } } = {}
	-- casca invisível do tamanho do corpo (com os músculos): as partículas nascem na superfície dela, por fora do
	-- corpo, e não dentro (onde os músculos escondem)
	local _, extensao = personagem:GetBoundingBox()
	local casca = parte(pasta, Vector3.new(math.max(extensao.X, 2) * 1.05, math.max(extensao.Y, 4) * 0.95, math.max(extensao.Z, 1) * 1.3), Color3.new())
	casca.Transparency = 1
	table.insert(seguir, { parte = casca, presa = raiz, offset = CFrame.new(0, extensao.Y * 0.02, 0) })
	local raios: { Raio } = {}
	local corRaio = rgb(170, 220, 255)
	local pecasRaio: { BasePart } = {}
	local orbita: { { parte: BasePart, raio: number, altura: number, velocidade: number, fase: number } } = {}
	local proximoRaio = 0
	local intervaloRaio = 0.1
	local id, raridade = classe.id, classe.raridade

	-- base por raridade
	if raridade == "rara" then
		guardar(emissor(casca, {
			Texture = FAISCA, Color = ColorSequence.new(rgb(90, 170, 255)), Size = seqNumero({ { 0, 0.3 }, { 1, 0 } }), Transparency = seqNumero({ { 0, 0.3 }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.8, 1.4), Rate = 14, Speed = NumberRange.new(0.5, 1.5), Acceleration = Vector3.new(0, 1.5, 0), EmissionDirection = Enum.NormalId.Top,
		}))
	elseif raridade == "epica" then
		guardar(emissor(casca, {
			Texture = FUMACA, Color = ColorSequence.new(rgb(170, 90, 255), rgb(90, 30, 180)), Size = seqNumero({ { 0, 1 }, { 1, 2.4 } }),
			Transparency = seqNumero({ { 0, 1 }, { 0.3, 0.55 }, { 1, 1 } }), Lifetime = NumberRange.new(1.2, 1.8), Rate = 16, Speed = NumberRange.new(1, 2),
			Acceleration = Vector3.new(0, 2, 0), EmissionDirection = Enum.NormalId.Top,
		}))
		guardar(emissor(casca, {
			Texture = FAISCA, Color = ColorSequence.new(rgb(210, 160, 255)), Size = seqNumero({ { 0, 0.3 }, { 1, 0 } }), Lifetime = NumberRange.new(0.6, 1), Rate = 8,
			Speed = NumberRange.new(1, 2), EmissionDirection = Enum.NormalId.Top,
		}))
	elseif raridade == "lendaria" then
		guardar(emissor(casca, {
			Texture = FUMACA, Color = ColorSequence.new(rgb(255, 220, 110), rgb(255, 170, 40)), Size = seqNumero({ { 0, 1.2 }, { 1, 2.8 } }),
			Transparency = seqNumero({ { 0, 1 }, { 0.25, 0.45 }, { 1, 1 } }), Lifetime = NumberRange.new(1, 1.6), Rate = 24, Speed = NumberRange.new(0.3, 1),
			Acceleration = Vector3.new(0, 1.5, 0), EmissionDirection = Enum.NormalId.Top,
		}))
		guardar(emissor(casca, {
			Texture = FAISCA, Color = ColorSequence.new(rgb(255, 236, 150)), Size = seqNumero({ { 0, 0.55 }, { 1, 0 } }), Lifetime = NumberRange.new(0.6, 1.2), Rate = 30,
			Speed = NumberRange.new(1, 3), EmissionDirection = Enum.NormalId.Top,
		}))
		guardar(nova("PointLight", { Name = "Aura", Color = rgb(255, 200, 90), Range = 8, Brightness = 0.5 }, raiz))
	end

	-- fogo (mítica e alguns deuses)
	local function fogo(cor1: Color3, cor2: Color3, taxa: number)
		guardar(emissor(casca, {
			Texture = FOGO, Color = ColorSequence.new(cor1, cor2), Size = seqNumero({ { 0, 1.1 }, { 1, 0.2 } }), Transparency = seqNumero({ { 0, 0.4 }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.4, 0.7), Rate = taxa * 2, Speed = NumberRange.new(0.3, 1), Acceleration = Vector3.new(0, 3, 0), EmissionDirection = Enum.NormalId.Top,
			LightEmission = 1,
		}))
		guardar(emissor(casca, {
			Texture = FAISCA, Color = ColorSequence.new(cor1), Size = seqNumero({ { 0, 0.25 }, { 1, 0 } }), Lifetime = NumberRange.new(0.8, 1.4), Rate = 10,
			Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(0, 2, 0), EmissionDirection = Enum.NormalId.Top, LightEmission = 1,
		}))
		guardar(nova("PointLight", { Name = "Aura", Color = cor1, Range = 9, Brightness = 0.5 }, raiz))
	end

	if raridade == "mitica" then
		fogo(rgb(255, 60, 90), rgb(150, 0, 30), 22)
	elseif id == "Hercules" then
		fogo(rgb(255, 210, 80), rgb(255, 140, 20), 28)
		olhos(personagem, pasta, rgb(255, 170, 20), seguir)
	elseif id == "Ares" then
		fogo(rgb(255, 70, 40), rgb(120, 10, 0), 32)
		guardar(emissor(casca, {
			Texture = FUMACA, Color = ColorSequence.new(rgb(40, 20, 20)), Size = seqNumero({ { 0, 1.5 }, { 1, 3.5 } }), Transparency = seqNumero({ { 0, 0.8 }, { 1, 1 } }),
			Lifetime = NumberRange.new(1.5, 2.2), Rate = 8, Speed = NumberRange.new(1, 2), Acceleration = Vector3.new(0, 2, 0), EmissionDirection = Enum.NormalId.Top,
			LightEmission = 0,
		}))
		olhos(personagem, pasta, rgb(255, 20, 10), seguir)
	elseif id == "Thor" or id == "Zeus" then
		-- raios: Thor nos braços, Zeus no corpo todo
		local nomes = if id == "Thor"
			then { "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand" }
			else { "UpperTorso", "LowerTorso", "RightUpperArm", "RightLowerArm", "LeftUpperArm", "LeftLowerArm", "RightUpperLeg", "LeftUpperLeg", "Head" }
		for _, nome in nomes do
			local p = personagem:FindFirstChild(nome)
			if p and p:IsA("BasePart") then
				table.insert(pecasRaio, p)
			end
		end
		-- e os músculos presos nessas partes
		local musculos = personagem:FindFirstChild("Musculos")
		for _, m in (if musculos then musculos:GetChildren() else {}) do
			local junta = m:FindFirstChildWhichIsA("JointInstance")
			if m:IsA("BasePart") and m.Transparency < 1 and junta and table.find(nomes, ((junta :: any).Part0 :: Instance).Name) then
				table.insert(pecasRaio, m)
			end
		end
		corRaio = if id == "Zeus" then rgb(110, 200, 255) else rgb(60, 140, 255)
		intervaloRaio = if id == "Zeus" then 0.03 else 0.07
		for _ = 1, (if id == "Zeus" then 10 else 5) do
			local r: Raio = { partes = {}, brilho = {}, vida = 0 }
			for _ = 1, 5 do
				local p = parte(pasta, Vector3.one * 0.07, Color3.new(1, 1, 1))
				p.Transparency = 1
				table.insert(r.partes, p)
				local b = parte(pasta, Vector3.one * 0.07, corRaio)
				b.Transparency = 1
				table.insert(r.brilho, b)
			end
			table.insert(raios, r)
		end
		guardar(emissor(casca, {
			Texture = FAISCA, Color = ColorSequence.new(corRaio), Size = seqNumero({ { 0, 0.35 }, { 1, 0 } }), Lifetime = NumberRange.new(0.2, 0.4),
			Rate = if id == "Zeus" then 30 else 14, Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(180, 180), LightEmission = 1,
		}))
		if id == "Zeus" then
			guardar(emissor(casca, {
				Texture = FUMACA, Color = ColorSequence.new(rgb(60, 140, 255), rgb(20, 60, 200)), Size = seqNumero({ { 0, 1.5 }, { 1, 3 } }),
				Transparency = seqNumero({ { 0, 1 }, { 0.3, 0.85 }, { 1, 1 } }), Lifetime = NumberRange.new(0.8, 1.2), Rate = 14, Speed = NumberRange.new(1, 2),
				Acceleration = Vector3.new(0, 3, 0), EmissionDirection = Enum.NormalId.Top, LightEmission = 1,
			}))
		end
		guardar(nova("PointLight", { Name = "Aura", Color = corRaio, Range = 10, Brightness = 0.5 }, raiz))
		olhos(personagem, pasta, if id == "Zeus" then rgb(40, 170, 255) else rgb(20, 110, 255), seguir)
	elseif id == "Atlas" then
		-- pedras girando em volta e poeira dourada
		for k = 1, 7 do
			local pedra = parte(pasta, Vector3.new(0.5, 0.4, 0.45) * (0.7 + math.random() * 0.6), rgb(120, 104, 84), Enum.Material.Slate)
			table.insert(orbita, { parte = pedra, raio = 2.6 + math.random() * 0.8, altura = -1.5 + k * 0.5, velocidade = 1 + math.random() * 0.6, fase = k * 0.9 })
		end
		guardar(emissor(casca, {
			Texture = FUMACA, Color = ColorSequence.new(rgb(220, 190, 120)), Size = seqNumero({ { 0, 1 }, { 1, 2.5 } }), Transparency = seqNumero({ { 0, 1 }, { 0.3, 0.75 }, { 1, 1 } }),
			Lifetime = NumberRange.new(1.2, 1.8), Rate = 12, Speed = NumberRange.new(0.5, 1.5), Acceleration = Vector3.new(0, 1, 0), LightEmission = 0.3,
		}))
		olhos(personagem, pasta, rgb(255, 150, 30), seguir)
	elseif id == "OCriador" then
		-- buraco negro: partículas roxas e escuras girando em volta, esferas escuras em órbita, olhos roxos
		guardar(emissor(casca, {
			Texture = FUMACA, Color = ColorSequence.new(rgb(60, 0, 110), rgb(10, 0, 20)), Size = seqNumero({ { 0, 2 }, { 1, 0.5 } }),
			Transparency = seqNumero({ { 0, 1 }, { 0.3, 0.4 }, { 1, 1 } }), Lifetime = NumberRange.new(1, 1.4), Rate = 30, Speed = NumberRange.new(0, 0),
			RotSpeed = NumberRange.new(200, 360), LightEmission = 0,
		}))
		guardar(emissor(casca, {
			Texture = FAISCA, Color = ColorSequence.new(rgb(200, 140, 255)), Size = seqNumero({ { 0, 0.4 }, { 1, 0 } }), Lifetime = NumberRange.new(0.6, 1),
			Rate = 24, Speed = NumberRange.new(-6, -3), SpreadAngle = Vector2.new(180, 180), LightEmission = 1,
		}))
		for k = 1, 6 do
			local orbe = parte(pasta, Vector3.one * 0.45, rgb(20, 0, 40), Enum.Material.Neon, Enum.PartType.Ball)
			table.insert(orbita, { parte = orbe, raio = 2.4, altura = math.sin(k) * 0.8, velocidade = 2.4, fase = k * math.pi / 3 })
			nova("ParticleEmitter", {
				Texture = FAISCA, Color = ColorSequence.new(rgb(170, 90, 255)), Size = seqNumero({ { 0, 0.3 }, { 1, 0 } }), Lifetime = NumberRange.new(0.3, 0.5), Rate = 15,
				Speed = NumberRange.new(0, 0.2), LightEmission = 1,
			}, orbe)
		end
		guardar(nova("PointLight", { Name = "Aura", Color = rgb(150, 60, 255), Range = 10, Brightness = 0.5 }, raiz))
		olhos(personagem, pasta, rgb(150, 40, 255), seguir)
	end

	-- animação: olhos seguem a cabeça, raios trocam, órbitas giram
	local conexao: RBXScriptConnection? = nil
	if #seguir > 0 or #raios > 0 or #orbita > 0 then
		conexao = RunService.RenderStepped:Connect(function(dt: number)
			if not raiz.Parent then
				return
			end
			for _, s in seguir do
				s.parte.CFrame = s.presa.CFrame * s.offset
			end
			local agora = os.clock()
			if #raios > 0 and #pecasRaio > 0 then
				for _, r in raios do
					r.vida -= dt
					if r.vida <= 0 then
						for k, p in r.partes do
							p.Transparency = 1
							r.brilho[k].Transparency = 1
						end
					end
				end
				if agora >= proximoRaio then
					proximoRaio = agora + intervaloRaio * (0.6 + math.random() * 0.8)
					local r = raios[math.random(1, #raios)]
					r.vida = 0.12 + math.random() * 0.12
					local de = pontoNoCorpo(pecasRaio)
					-- até outro ponto da pele perto (no máximo ~2 studs), saltando um pouco para fora
					local ate = pontoNoCorpo(pecasRaio)
					if (ate - de).Magnitude > 2.2 then
						ate = de + (ate - de).Unit * (1 + math.random())
					end
					desenharRaio(r, de, ate, corRaio)
				end
			end
			local centro = raiz.Position
			for _, o in orbita do
				local a = agora * o.velocidade + o.fase
				o.parte.CFrame = CFrame.new(centro + Vector3.new(math.cos(a) * o.raio, o.altura + math.sin(agora * 1.3 + o.fase) * 0.2, math.sin(a) * o.raio))
					* CFrame.Angles(agora + o.fase, agora * 0.7, 0)
			end
		end)
	end

	return function()
		if conexao then
			conexao:Disconnect()
		end
		for _, i in criados do
			i:Destroy()
		end
		for _, d in personagem:GetDescendants() do
			if d.Name == "Aura" and (d:IsA("ParticleEmitter") or d:IsA("PointLight")) then
				d:Destroy()
			end
		end
	end
end

return Auras
