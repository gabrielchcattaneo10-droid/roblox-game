--!strict
-- A ESCADA SEM FIM (só na tela de quem está na arena): monta os lances de src/shared/Escadaria.luau em volta do
-- atleta e desmonta os que ficaram para trás. Cada lance começa exatamente onde o outro termina (Escadaria.PONTOS),
-- então não há fresta. Só aparência: quem mede a subida é o servidor (src/server/Marchas.luau).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Escadaria"))
local player = Players.LocalPlayer

local ATRAS, NA_FRENTE = 70, 230 -- metros de escada montados atrás e à frente do atleta
local SOBE = 1.6 -- segundos que um lance novo leva para subir das nuvens até o lugar
local FUNDURA = 46

local MT = Enum.Material
local MARMORE = Color3.fromRGB(214, 203, 182)
local CREME = Color3.fromRGB(200, 182, 150)
local PEDRA = Color3.fromRGB(196, 180, 152)
local SANGUE = Color3.fromRGB(142, 44, 36)
local AZUL = Color3.fromRGB(38, 88, 140)
local OURO = Color3.fromRGB(212, 168, 70)
local BRONZE = Color3.fromRGB(128, 88, 50)
local L = Config.LARGURA
local LADOS = { -1, 1 }
local EM_PE = CFrame.Angles(0, 0, math.pi / 2)

local function texto(alvo: BasePart, conteudo: string, cor: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence = Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud, 30, 0.2
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.TextScaled, t.Font, t.TextColor3, t.Text = UDim2.fromScale(1, 1), 1, true, Enum.Font.Antique, cor, conteudo
	t.Parent = gui
	gui.Parent = alvo
end

local function montar(k: number): Model
	local lance = Config.LANCES[k]
	local a, b = Config.PONTOS[k], Config.PONTOS[k + 1]
	local pa, pb = a.pos, b.pos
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
	local function cilindro(nome: string, altura: number, diametro: number, pe: Vector3, cor: Color3, material: Enum.Material?): Part
		local p = caixa(nome, Vector3.new(altura, diametro, diametro), CFrame.new(pe + Vector3.new(0, altura / 2, 0)) * EM_PE, cor, material)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	local fundo, sobe = pa.Z - pb.Z, pb.Y - pa.Y
	local meio = (pa + pb) / 2
	if lance.graus > 0 then
		local n = math.max(1, math.floor(sobe / 1.4 + 0.5))
		for i = 1, n do
			local y, z = pa.Y + sobe * (i - 0.5) / n, pa.Z - fundo * (i - 0.5) / n
			caixa("Degrau", Vector3.new(L, 2.6, fundo / n + 0.5), CFrame.new(pa.X, y - 1.25, z - 0.2), if i % 2 == 0 then MARMORE else CREME)
		end
		local comprimento = (pb - pa).Magnitude
		local giro = CFrame.lookAt(meio, pb)
		caixa("Rampa", Vector3.new(L, 1, comprimento), giro * CFrame.new(0, -0.5, 0), MARMORE, nil, true).Transparency = 1
		caixa("Laje", Vector3.new(L + 3, 3, comprimento + 2), giro * CFrame.new(0, -3.4, 0), PEDRA, MT.Limestone)
		for _, s in LADOS do
			caixa("Mureta", Vector3.new(1.6, 3.4, comprimento), giro * CFrame.new(s * (L / 2 + 1), 0.6, 0), MARMORE, nil, true)
			caixa("Corrimao", Vector3.new(2, 0.4, comprimento), giro * CFrame.new(s * (L / 2 + 1), 2.5, 0), OURO, MT.Metal)
		end
		-- a cada 10 metros, uma linha de ouro no degrau e o número na mureta
		for metro = a.metro + 10, b.metro - 10, 10 do
			local p = pa:Lerp(pb, (metro - a.metro) / lance.metros)
			caixa("LinhaMetro", Vector3.new(L, 0.14, 0.5), giro.Rotation + p + Vector3.new(0, 0.62, 0), OURO, MT.Metal)
			for _, s in LADOS do
				cilindro("PedestalMetro", 4.4, 1.5, p + Vector3.new(s * (L / 2 + 1), -0.6, 0), CREME)
				texto(caixa("Metro", Vector3.new(3, 1.7, 0.3), CFrame.new(p + Vector3.new(s * (L / 2 + 1), 4.8, 0)), AZUL), `{metro} m`, Color3.fromRGB(255, 220, 130))
			end
		end
	else
		-- patamar: mosaico, colunas com a trave, dois braseiros e o nome do lance que vem
		local c = CFrame.new(meio)
		caixa("Patamar", Vector3.new(L + 12, 4, fundo + 1), c * CFrame.new(0, -2, 0), MARMORE, nil, true)
		caixa("Mosaico", Vector3.new(L - 2, 0.08, fundo - 2), c * CFrame.new(0, 0.04, 0), SANGUE, MT.SmoothPlastic)
		caixa("MosaicoMeio", Vector3.new(L - 5, 0.1, fundo - 5), c * CFrame.new(0, 0.05, 0), CREME, MT.SmoothPlastic)
		for _, s in LADOS do
			local pe = meio + Vector3.new(s * (L / 2 + 4), 0, 0)
			caixa("Plinto", Vector3.new(3.9, 0.8, 3.9), CFrame.new(pe + Vector3.new(0, 0.4, 0)), CREME)
			cilindro("Fuste", 13, 2.6, pe + Vector3.new(0, 0.8, 0), MARMORE)
			caixa("Capitel", Vector3.new(3.9, 1.2, 3.9), CFrame.new(pe + Vector3.new(0, 14.4, 0)), OURO, MT.Metal)
			local fogo = meio + Vector3.new(s * (L / 2 + 0.6), 0, fundo * 0.34)
			cilindro("Tripe", 3.4, 0.5, fogo, BRONZE, MT.Metal)
			cilindro("Bacia", 0.7, 2.3, fogo + Vector3.new(0, 3.4, 0), OURO, MT.Metal)
			local brasa = caixa("Brasa", Vector3.new(1.4, 0.2, 1.4), CFrame.new(fogo + Vector3.new(0, 4.1, 0)), Color3.fromRGB(255, 120, 40), MT.Neon)
			local chama = Instance.new("Fire")
			chama.Size, chama.Heat, chama.Color, chama.SecondaryColor = 6, 12, Color3.fromRGB(255, 160, 60), Color3.fromRGB(255, 70, 20)
			chama.Parent = brasa
			local luz = Instance.new("PointLight")
			luz.Color, luz.Range, luz.Brightness = Color3.fromRGB(255, 176, 96), 22, 0.7
			luz.Parent = brasa
			texto(caixa("Marco", Vector3.new(4, 1.8, 0.4), CFrame.new(pe + Vector3.new(0, 3.6, 2.4)), OURO, MT.Metal), `{b.metro} m`, Color3.fromRGB(70, 36, 20))
		end
		caixa("Trave", Vector3.new(L + 11, 1.4, 2), c * CFrame.new(0, 15.6, 0), MARMORE)
		local proximo = Config.LANCES[k + 1]
		if proximo then
			texto(caixa("NomeTrecho", Vector3.new(26, 2.6, 0.8), c * CFrame.new(0, 17.6, 0), SANGUE), proximo.nome, Color3.fromRGB(255, 210, 110))
		end
	end
	-- pilares que descem e somem nas nuvens
	for _, s in LADOS do
		caixa("Pilar", Vector3.new(8, 90, 7), CFrame.new(meio + Vector3.new(s * (L / 2 - 5), -49, 0)), PEDRA, MT.Limestone)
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
			local m = montar(k)
			m.WorldPivot = CFrame.new(Config.PONTOS[k].pos)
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
			l.modelo:PivotTo(CFrame.new(Config.PONTOS[k].pos - Vector3.new(0, FUNDURA * (1 - f) ^ 3, 0)))
			l.pronto = f >= 1
		end
	end
	if nuvens then
		local alvo = Config.ponto(5, metro).Position - Vector3.new(0, 44, 60)
		if (nuvens.Position - alvo).Magnitude > 12 then
			nuvens.CFrame = CFrame.new(alvo)
		end
	end
end)
