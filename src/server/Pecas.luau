--!strict
-- Peças básicas para montar a academia (src/server/Academia.luau monta os aparelhos e a sala,
-- src/server/Ambiente.luau a decoração): medidas, cores e a função que cria uma peça.

local Pecas = {}

Pecas.CHAO = 1 -- altura do piso do templo
Pecas.BAIXO = -15 -- altura do piso da esplanada, da via sacra e da arena do Coliseu
Pecas.ALTURA = 28 -- do piso até o teto das alas do salão
-- Tamanho do salão (metade da largura em X e metade do fundo em Z, de parede a parede): a planta toda está em Templo
Pecas.W = 80
Pecas.D = 115

Pecas.CORES = {
	piso = Color3.fromRGB(232, 224, 208), -- mármore claro
	pisoBorda = Color3.fromRGB(150, 70, 50), -- terracota
	parede = Color3.fromRGB(226, 218, 200), -- mármore das paredes
	coluna = Color3.fromRGB(240, 234, 222),
	sulco = Color3.fromRGB(205, 197, 180), -- sombra das caneluras da coluna
	ouro = Color3.fromRGB(212, 168, 70),
	faixa = Color3.fromRGB(150, 70, 50),
	metal = Color3.fromRGB(128, 88, 50), -- bronze
	cromado = Color3.fromRGB(200, 155, 85), -- bronze polido
	estofado = Color3.fromRGB(70, 40, 28), -- couro
	costura = Color3.fromRGB(120, 78, 50), -- debrum do estofado
	anilha = Color3.fromRGB(42, 38, 36), -- ferro escuro
	madeira = Color3.fromRGB(150, 105, 65),
	madeiraEscura = Color3.fromRGB(96, 64, 40),
	oliva = Color3.fromRGB(96, 112, 60),
	borracha = Color3.fromRGB(46, 44, 42), -- piso de borracha da área de pesos
	dourado = Color3.fromRGB(255, 196, 64), -- o supino de ouro
}

Pecas.VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- cilindro do Roblox deitado no X -> em pé

local function criar(classe: string, props: { [string]: any }, pai: Instance): BasePart
	local p = Instance.new(classe) :: BasePart
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for chave, valor in props do
		(p :: any)[chave] = valor
	end
	p.Parent = pai
	return p
end

function Pecas.parte(props: { [string]: any }, pai: Instance): Part
	return criar("Part", props, pai) :: Part
end

-- Enfeite: não colide (a não ser que peça), ninguém clica nem encosta nele, e peças pequenas não fazem sombra.
-- Muita coisa pequena com física e sombra pesa; assim o cenário fica leve.
function Pecas.enfeite(props: { [string]: any }, pai: Instance): Part
	if props.CanCollide == nil then
		props.CanCollide = false
	end
	props.CanQuery = false
	props.CanTouch = false
	local p = Pecas.parte(props, pai)
	if p.Size.Magnitude < 2.5 then
		p.CastShadow = false
	end
	return p
end

function Pecas.cunha(props: { [string]: any }, pai: Instance): WedgePart
	return criar("WedgePart", props, pai) :: WedgePart
end

-- Luminária de bronze pendurada no teto, com a luz para baixo. Sem sombra: são muitas e sombra de luz pesa.
-- Só nas alas do salão: ao ar livre (pátio, mirante) não há teto onde pendurar.
function Pecas.luminaria(pai: Instance, posicao: Vector3, alcance: number?)
	if math.abs(posicao.X) > Pecas.W or math.abs(posicao.Z) > Pecas.D then
		return
	end
	local yTeto = Pecas.CHAO + Pecas.ALTURA
	local cores = Pecas.CORES
	Pecas.enfeite({ Name = "Corrente", Size = Vector3.new(0.12, yTeto - posicao.Y, 0.12), CFrame = CFrame.new(posicao.X, (yTeto + posicao.Y) / 2, posicao.Z), Color = cores.metal, Material = Enum.Material.Metal }, pai)
	Pecas.enfeite({ Name = "Lampada", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 2.4, 2.4), CFrame = CFrame.new(posicao) * Pecas.VERTICAL, Color = cores.cromado, Material = Enum.Material.Metal }, pai)
	local brilho = Pecas.enfeite({ Name = "Brilho", Size = Vector3.new(2, 0.1, 2), CFrame = CFrame.new(posicao - Vector3.new(0, 0.33, 0)), Color = Color3.fromRGB(255, 200, 120), Material = Enum.Material.Neon }, pai)
	local luz = Instance.new("SpotLight")
	luz.Face = Enum.NormalId.Bottom
	luz.Angle = 100
	luz.Range = alcance or 16
	luz.Brightness = 2.5
	luz.Color = Color3.fromRGB(255, 210, 150)
	luz.Shadows = false
	luz.Parent = brilho
end

-- Texto escrito numa face da peça (placas, letreiros)
function Pecas.texto(alvo: BasePart, face: Enum.NormalId, conteudo: string, cor: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = alvo
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = conteudo
	t.TextScaled = true
	t.Font = Enum.Font.Antique
	t.TextColor3 = cor
	t.Parent = gui
end

-- Toalha dobrada (cf = centro dela, deitada)
function Pecas.toalha(pai: Instance, cf: CFrame, cor: Color3?)
	Pecas.enfeite({ Name = "Toalha", Size = Vector3.new(1.2, 0.14, 0.8), CFrame = cf, Color = cor or Color3.fromRGB(240, 236, 226), Material = Enum.Material.Fabric }, pai)
end

return Pecas
