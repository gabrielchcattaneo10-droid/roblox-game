--!strict
-- A ESCADA SEM FIM (só na tela de quem está na arena): monta os lances de src/shared/Escadaria.luau em volta do
-- atleta e desmonta os que ficaram para trás. Cada lance começa exatamente onde o outro termina (Escadaria.PONTOS),
-- então não há fresta. Só aparência: quem mede a subida é o servidor (src/server/Marchas.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Escadaria"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local player = Players.LocalPlayer

local ATRAS, NA_FRENTE = 70, 230 -- metros de escada montados atrás e à frente do atleta
local SOBE = 1.6 -- segundos que um lance novo leva para subir das nuvens até o lugar
local FUNDURA = 46

local MT = Enum.Material
local MARMORE = Color3.fromRGB(236, 226, 206)
local CALCARIO = Color3.fromRGB(214, 196, 164)
local ESCURO = Color3.fromRGB(182, 160, 126)
local VINHO = Color3.fromRGB(122, 30, 38)
local EGEU = Color3.fromRGB(40, 82, 128)
local OURO = Color3.fromRGB(208, 164, 72)
local BRONZE = Color3.fromRGB(112, 78, 48)
local GRAVADO = Color3.fromRGB(84, 56, 32)
local L = Config.LARGURA
local LADOS = { -1, 1 }
local EM_PE = CFrame.Angles(0, 0, math.pi / 2)
local ESTATUAS = { "Atena", "Hoplita", "Zeus" }
local moldes = ReplicatedStorage:WaitForChild("MoldesKit") -- as peças trabalhadas de src/server/Kit.luau

local function gravar(alvo: BasePart, conteudo: string, altura: number, cor: Color3?)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.MaxDistance = Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud, 28, 0.9, 260
	local t = Instance.new("TextLabel")
	t.AnchorPoint, t.Position, t.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.92, altura)
	t.BackgroundTransparency, t.TextScaled, t.Font, t.TextColor3, t.Text = 1, true, Enum.Font.Antique, cor or GRAVADO, conteudo
	t.Parent = gui
	gui.Parent = alvo
end

local function montar(k: number, sala: Vector3): Model
	local lance = Config.LANCES[k]
	local a, b = Config.PONTOS[k], Config.PONTOS[k + 1]
	local pa, pb = a.pos + sala, b.pos + sala
	local m = Instance.new("Model")
	m.Name = "Lance" .. k
	local function caixa(nome: string, tam: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?, solida: boolean?): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color, p.Material = nome, tam, cf, cor, material or MT.SmoothPlastic
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, solida == true, false, solida == true
		p.CastShadow = tam.Y > 1.5
		p.Parent = m
		return p
	end
	local function peca(nome: string, tam: Vector3, cf: CFrame, cor: Color3, material: Enum.Material?)
		local molde = moldes:FindFirstChild(nome)
		if molde then
			local p = molde:Clone() :: BasePart
			p.Size, p.CFrame, p.Color, p.Material = tam, cf, cor, material or MT.SmoothPlastic
			p.Parent = m
		else
			caixa(nome, tam, cf, cor, material)
		end
	end
	local function coluna(pe: Vector3, altura: number, raio: number)
		local e = raio / 2
		local base, topo = 2.2 * e, 2.35 * e
		peca("BaseColuna", Vector3.new(6, 2.2, 6) * e, CFrame.new(pe + Vector3.new(0, base / 2, 0)), MARMORE)
		peca("Fuste", Vector3.new(altura - base - topo, 4 * e, 4 * e), CFrame.new(pe + Vector3.new(0, base + (altura - base - topo) / 2, 0)) * EM_PE, MARMORE)
		peca("Capitel", Vector3.new(7.6, 2.55, 5.6) * e, CFrame.new(pe + Vector3.new(0, altura - 2.55 * e / 2, 0)), MARMORE)
	end
	local fundo, sobe = pa.Z - pb.Z, pb.Y - pa.Y
	local meio = (pa + pb) / 2
	if lance.graus > 0 then
		local n = math.max(1, math.floor(sobe / 1.4 + 0.5))
		for i = 1, n do
			local y, z = pa.Y + sobe * (i - 0.5) / n, pa.Z - fundo * (i - 0.5) / n
			caixa("Degrau", Vector3.new(L, 2.6, fundo / n + 0.5), CFrame.new(pa.X, y - 1.25, z - 0.2), if i % 2 == 0 then MARMORE else CALCARIO)
		end
		local comprimento = (pb - pa).Magnitude
		local giro = CFrame.lookAt(meio, pb)
		caixa("Rampa", Vector3.new(L, 1, comprimento), giro * CFrame.new(0, -0.5, 0), MARMORE, nil, true).Transparency = 1
		caixa("Laje", Vector3.new(L + 8, 3, comprimento + 2), giro * CFrame.new(0, -3.4, 0), ESCURO)
		for _, s in LADOS do
			-- a lateral trabalhada: socalco largo, parapeito, filete de ouro e corrimão
			local x = s * (L / 2 + 1.8)
			caixa("Socalco", Vector3.new(4, 2.6, comprimento), giro * CFrame.new(x, -0.6, 0), CALCARIO)
			caixa("Parapeito", Vector3.new(2, 3, comprimento), giro * CFrame.new(x, 1.8, 0), MARMORE, nil, true)
			caixa("Filete", Vector3.new(2.14, 0.3, comprimento), giro * CFrame.new(x, 2.5, 0), OURO, MT.Metal)
			caixa("Corrimao", Vector3.new(2.8, 0.5, comprimento), giro * CFrame.new(x, 3.5, 0), MARMORE)
		end
		-- a cada 10 metros, um pilar no parapeito com a altura gravada; o do meio do lance leva uma palmeta de bronze
		for metro = a.metro + 10, b.metro - 10, 10 do
			local p = pa:Lerp(pb, (metro - a.metro) / lance.metros)
			caixa("LinhaMetro", Vector3.new(L, 0.14, 0.5), giro.Rotation + p + Vector3.new(0, 0.62, 0), OURO, MT.Metal)
			for _, s in LADOS do
				local pe = p + Vector3.new(s * (L / 2 + 1.8), 0, 0)
				local pilar = caixa("Pilar", Vector3.new(3.6, 8, 2.8), CFrame.new(pe + Vector3.new(0, 2.6, 0)), CALCARIO)
				gravar(caixa("Face", Vector3.new(3.1, 2.4, 0.2), CFrame.new(pilar.Position + Vector3.new(0, 2.3, 1.46)), MARMORE), `{metro}`, 0.86)
				caixa("Tampa", Vector3.new(4.2, 0.6, 3.4), CFrame.new(pe + Vector3.new(0, 6.9, 0)), MARMORE)
				peca("Acroterio", Vector3.new(2.6, 2.6, 0.7), CFrame.new(pe + Vector3.new(0, 8.5, 0)), BRONZE, MT.Metal)
			end
		end
	else
		-- PATAMAR: um propileu de quatro colunas com o nome do lance que vem, estátuas e braseiros
		local c = CFrame.new(meio)
		local qual = k // 2
		caixa("Patamar", Vector3.new(L + 26, 4, fundo + 1), c * CFrame.new(0, -2, 0), CALCARIO, nil, true)
		caixa("Mosaico", Vector3.new(L - 1, 0.08, fundo - 1.4), c * CFrame.new(0, 0.04, 0), OURO, MT.Metal)
		caixa("Mosaico", Vector3.new(L - 1.8, 0.1, fundo - 2.2), c * CFrame.new(0, 0.05, 0), if qual % 2 == 0 then EGEU else VINHO)
		caixa("Mosaico", Vector3.new(L - 5, 0.12, fundo - 5), c * CFrame.new(0, 0.06, 0), MARMORE)
		for _, s in LADOS do
			for _, dx in { 2.6, 9 } do
				coluna(meio + Vector3.new(s * (L / 2 + dx), 0, -1.5), 24, 1.7)
			end
			-- a estátua entre a escada e o vazio, e o marco com a altura gravada no pedestal
			local pe = meio + Vector3.new(s * (L / 2 + 5.8), 0, 2.6)
			local pedestal = caixa("Pedestal", Vector3.new(4.4, 4, 3.6), CFrame.new(pe + Vector3.new(0, 2, 0)), CALCARIO)
			caixa("PedestalTopo", Vector3.new(5, 0.5, 4.2), CFrame.new(pe + Vector3.new(0, 4.2, 0)), MARMORE)
			gravar(pedestal, `{b.metro}`, 0.6)
			local estatua = moldes:FindFirstChild(ESTATUAS[(qual - 1) % #ESTATUAS + 1])
			if estatua and estatua:IsA("Model") then
				local copia = estatua:Clone()
				copia.WorldPivot = CFrame.identity
				copia:PivotTo(CFrame.new(pe + Vector3.new(0, 4.4, 0)) * CFrame.Angles(0, math.pi, 0))
				copia.Parent = m
			end
			local fogo = meio + Vector3.new(s * (L / 2 + 11.4), 0, 3)
			caixa("Soco", Vector3.new(2.2, 3.4, 2.2), CFrame.new(fogo + Vector3.new(0, 1.7, 0)), ESCURO)
			peca("Bacia", Vector3.new(3.6, 1.4, 3.6), CFrame.new(fogo + Vector3.new(0, 4.1, 0)), BRONZE, MT.Metal)
			local brasa = caixa("Brasa", Vector3.new(1.7, 0.2, 1.7), CFrame.new(fogo + Vector3.new(0, 4.4, 0)), Color3.fromRGB(255, 120, 40), MT.Neon)
			local chama = Instance.new("Fire")
			chama.Size, chama.Heat, chama.Color, chama.SecondaryColor = 7, 12, Color3.fromRGB(255, 160, 60), Color3.fromRGB(255, 70, 20)
			chama.Parent = brasa
			local luz = Instance.new("PointLight")
			luz.Color, luz.Range, luz.Brightness = Color3.fromRGB(255, 176, 96), 22, 0.5
			luz.Parent = brasa
		end
		-- o entablamento, com o nome do lance que vem gravado no friso
		local largo = L + 24
		local cima = c * CFrame.new(0, 24, -1.5)
		caixa("Arquitrave", Vector3.new(largo, 1.6, 3.2), cima * CFrame.new(0, 0.8, 0), MARMORE)
		caixa("Filete", Vector3.new(largo + 0.5, 0.3, 3.7), cima * CFrame.new(0, 1.75, 0), OURO, MT.Metal)
		local friso = caixa("Friso", Vector3.new(largo, 3, 3), cima * CFrame.new(0, 3.4, 0), CALCARIO)
		caixa("Cornija", Vector3.new(largo + 2, 0.9, 4.8), cima * CFrame.new(0, 5.3, 0), MARMORE)
		peca("Acroterio", Vector3.new(6, 6, 1), cima * CFrame.new(0, 8.7, 0), OURO, MT.Metal)
		for _, s in LADOS do
			peca("Acroterio", Vector3.new(4, 4, 0.9), cima * CFrame.new(s * (largo / 2 - 1), 7.7, 0), OURO, MT.Metal)
		end
		local proximo = Config.LANCES[k + 1]
		if proximo then
			gravar(friso, Estilo.maiusculas(proximo.nome), 0.84)
		end
		-- um templo pequeno numa ilha ao longe, ora de um lado, ora do outro: dá a medida do vazio em volta
		local lado = if qual % 2 == 0 then 1 else -1
		local ilha = meio + Vector3.new(lado * 120, -14, -46)
		for i, f in { 1, 0.72, 0.4 } do
			caixa("Ilha", Vector3.new(44 * f, 9, 34 * f), CFrame.new(ilha - Vector3.new(0, i * 8 - 3.5, 0)) * CFrame.Angles(0, i * 0.2, 0), ESCURO:Lerp(Color3.fromRGB(112, 102, 92), i / 4), MT.Rock)
		end
		caixa("Estilobata", Vector3.new(30, 1.6, 20), CFrame.new(ilha + Vector3.new(0, 0.8, 0)), MARMORE)
		for i = 0, 4 do
			for _, dz in { -7.6, 7.6 } do
				local p = caixa("Fuste", Vector3.new(13, 2, 2), CFrame.new(ilha + Vector3.new(-12.4 + i * 6.2, 8.1, dz)) * EM_PE, MARMORE)
				p.Shape = Enum.PartType.Cylinder
			end
		end
		caixa("Trave", Vector3.new(29, 2, 19), CFrame.new(ilha + Vector3.new(0, 15.6, 0)), CALCARIO)
		for _, s in LADOS do
			caixa("Agua", Vector3.new(16.6, 0.9, 20.4), CFrame.new(ilha + Vector3.new(s * 7.7, 19.2, 0)) * CFrame.Angles(0, 0, -s * 0.38), VINHO)
		end
	end
	-- pilares que descem e somem nas nuvens
	for _, s in LADOS do
		caixa("Pilar", Vector3.new(9, 90, 8), CFrame.new(meio + Vector3.new(s * (L / 2 - 3), -49, 0)), ESCURO)
	end
	return m
end

local lances: { [number]: { modelo: Model, desde: number, pronto: boolean } } = {}
local pasta: Folder? = nil
local nuvens: Part? = nil

local function criarNuvens(pai: Instance): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = "Nuvens", Vector3.new(420, 1, 420), 1, true, false, false, false
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 248, 236))
	e.Size = NumberSequence.new(60, 84)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.62), NumberSequenceKeypoint.new(0.75, 0.62), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime, e.Rate, e.Speed = NumberRange.new(12, 18), 9, NumberRange.new(0.5, 2)
	e.Rotation, e.RotSpeed, e.LightInfluence = NumberRange.new(0, 360), NumberRange.new(-3, 3), 0.5
	e.Parent = p
	p.Parent = pai
	e:Emit(60)
	return p
end

RunService.Heartbeat:Connect(function()
	if player:GetAttribute("Competindo") ~= "Escadaria" then
		if pasta then
			pasta:Destroy()
			pasta, nuvens = nil, nil
			table.clear(lances)
		end
		return
	end
	local casa = pasta
	if not casa then
		casa = Instance.new("Folder")
		casa.Name = "EscadaSemFim"
		casa.Parent = Workspace
		pasta = casa
		nuvens = criarNuvens(casa)
	end
	local agora = os.clock()
	local sala = Config.sala((player:GetAttribute("ProvaSala") :: number?) or 0)
	local dist = player:GetAttribute("MarchaDist")
	local metro = if typeof(dist) == "number" then dist else 0
	local de, ate = Config.lance(math.max(metro - ATRAS, 0)), Config.lance(metro + NA_FRENTE)
	for k, l in lances do
		if k < de or k > ate then
			l.modelo:Destroy()
			lances[k] = nil
		end
	end
	for k = de, ate do
		if not lances[k] then
			local m = montar(k, sala)
			m.WorldPivot = CFrame.new(Config.PONTOS[k].pos + sala)
			-- na chegada a escada já está lá; depois, cada lance novo sobe das nuvens (longe, à frente)
			local inicial = metro == 0
			if not inicial then
				m:PivotTo(m.WorldPivot - Vector3.new(0, FUNDURA, 0))
			end
			m.Parent = casa
			lances[k] = { modelo = m, desde = agora, pronto = inicial }
			break -- (um por quadro: não engasga)
		end
	end
	for k, l in lances do
		if not l.pronto then
			local f = math.min((agora - l.desde) / SOBE, 1)
			l.modelo:PivotTo(CFrame.new(Config.PONTOS[k].pos + sala - Vector3.new(0, FUNDURA * (1 - f) ^ 3, 0)))
			l.pronto = f >= 1
		end
	end
	if nuvens then
		local alvo = Config.ponto(5, metro).Position + sala - Vector3.new(0, 44, 60)
		if (nuvens.Position - alvo).Magnitude > 12 then
			nuvens.CFrame = CFrame.new(alvo)
		end
	end
end)
