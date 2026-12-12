--!strict
-- MURAL GREGO: pintura em estilo de vaso grego (figuras pretas sobre terracota) desenhada num SurfaceGui na face
-- da parede: faixa de "chave grega" em cima e embaixo e, no meio, atletas (levantador de peso, discóbolo,
-- corredor) alternando com ânforas. Tudo em 2D (uma superfície só): bem mais leve que peças.

local Mural = {}

local PIXELS_POR_STUD = 20
local TERRACOTA = Color3.fromRGB(196, 104, 54)
local PRETO = Color3.fromRGB(28, 20, 16)
local OURO = Color3.fromRGB(226, 182, 74)

type Desenho = { pai: Frame, escala: number, x0: number, y0: number }

-- traço grosso de (x1, y1) até (x2, y2), em coordenadas da figura (y para cima, pés em 0)
local function traco(d: Desenho, x1: number, y1: number, x2: number, y2: number, largura: number): Frame
	local ax, ay = d.x0 + x1 * d.escala, d.y0 - y1 * d.escala
	local bx, by = d.x0 + x2 * d.escala, d.y0 - y2 * d.escala
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset((ax + bx) / 2, (ay + by) / 2)
	f.Size = UDim2.fromOffset(math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2) + largura * d.escala, largura * d.escala)
	f.Rotation = math.deg(math.atan2(by - ay, bx - ax))
	f.BackgroundColor3 = PRETO
	f.BorderSizePixel = 0
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0.5, 0)
	canto.Parent = f
	f.Parent = d.pai
	return f
end

local function circulo(d: Desenho, x: number, y: number, r: number, cor: Color3?)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromOffset(d.x0 + x * d.escala, d.y0 - y * d.escala)
	f.Size = UDim2.fromOffset(2 * r * d.escala, 2 * r * d.escala)
	f.BackgroundColor3 = cor or PRETO
	f.BorderSizePixel = 0
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0.5, 0)
	canto.Parent = f
	f.Parent = d.pai
end

-- as figuras (uns 110 de altura)
local FIGURAS: { (Desenho) -> () } = {
	-- levantador: barra acima da cabeça
	function(d)
		traco(d, -11, 0, -6, 32, 8)
		traco(d, 11, 0, 6, 32, 8)
		traco(d, 0, 32, 0, 62, 15)
		circulo(d, 0, 73, 9)
		traco(d, -6, 60, -18, 78, 7)
		traco(d, -18, 78, -19, 96, 6)
		traco(d, 6, 60, 18, 78, 7)
		traco(d, 18, 78, 19, 96, 6)
		traco(d, -42, 97, 42, 97, 4)
		circulo(d, -40, 97, 12)
		circulo(d, 40, 97, 12)
	end,
	-- discóbolo: corpo torcido, disco atrás
	function(d)
		traco(d, -16, 0, -4, 30, 8)
		traco(d, 18, 0, 6, 30, 8)
		traco(d, 0, 30, 8, 60, 15)
		circulo(d, 13, 71, 9)
		traco(d, 6, 57, -12, 50, 7)
		traco(d, -12, 50, -28, 60, 6)
		circulo(d, -32, 62, 9)
		traco(d, 8, 57, 24, 46, 7)
		traco(d, 24, 46, 32, 36, 6)
	end,
	-- corredor
	function(d)
		traco(d, -2, 30, -18, 16, 8)
		traco(d, -18, 16, -28, 4, 7)
		traco(d, 2, 30, 14, 14, 8)
		traco(d, 14, 14, 10, 0, 7)
		traco(d, 0, 30, 5, 60, 15)
		circulo(d, 8, 71, 9)
		traco(d, 4, 56, 16, 44, 7)
		traco(d, 16, 44, 26, 52, 6)
		traco(d, 2, 56, -10, 48, 7)
		traco(d, -10, 48, -16, 36, 6)
	end,
	-- ânfora
	function(d)
		circulo(d, 0, 34, 24)
		traco(d, 0, 50, 0, 68, 12)
		traco(d, -11, 70, 11, 70, 5)
		traco(d, -9, 4, 9, 4, 6)
		traco(d, 0, 4, 0, 14, 10)
		traco(d, -9, 64, -24, 48, 4)
		traco(d, 9, 64, 24, 48, 4)
		-- faixa clara na barriga
		traco(d, -18, 36, 18, 36, 3).BackgroundColor3 = TERRACOTA
	end,
}
local ORDEM = { 4, 1, 2, 3, 4, 3, 1, 2 } -- ânfora, levantador, discóbolo, corredor...

-- faixa de chave grega entre y e y + altura (pixels), de ponta a ponta
local function chaveGrega(pai: Frame, largura: number, y: number, altura: number)
	local unidade = altura * 1.25
	local t = math.max(3, math.floor(altura / 7))
	local function seg(x1: number, y1: number, x2: number, y2: number)
		local f = Instance.new("Frame")
		f.Position = UDim2.fromOffset(math.min(x1, x2), math.min(y1, y2))
		f.Size = UDim2.fromOffset(math.abs(x2 - x1) + t, math.abs(y2 - y1) + t)
		f.BackgroundColor3 = PRETO
		f.BorderSizePixel = 0
		f.Parent = pai
	end
	local h = altura - t
	seg(0, y + h, largura - t, y + h) -- linha de baixo, contínua
	local x = 0
	while x + unidade <= largura do
		-- sobe, vai para a direita, desce, volta e sobe um pouco (o "gancho" da chave)
		seg(x, y, x, y + h)
		seg(x, y, x + unidade * 0.8, y)
		seg(x + unidade * 0.8, y, x + unidade * 0.8, y + h * 0.72)
		seg(x + unidade * 0.35, y + h * 0.72, x + unidade * 0.8, y + h * 0.72)
		seg(x + unidade * 0.35, y + h * 0.36, x + unidade * 0.35, y + h * 0.72)
		x += unidade
	end
end

-- Até onde (em pixels, no X) um traço ou círculo vai: o canto mais longe do centro, girado ou não.
local function alcanceX(f: GuiObject): (number, number)
	local cx = f.Position.X.Offset + (0.5 - f.AnchorPoint.X) * f.Size.X.Offset
	local raio = if f.Rotation ~= 0 then f.Size.X.Offset / 2 + f.Size.Y.Offset / 2 else f.Size.X.Offset / 2
	return cx - raio, cx + raio
end

-- pinta o mural na face +Z da parte (o lado que olha para dentro da academia).
-- A parte vira PEDAÇOS de ~TAMANHO_PEDACO studs, cada um com seu SurfaceGui só com os traços que passam nele:
-- o Roblox ordena o que é transparente (SurfaceGui, fogo das tochas) pelo centro de cada objeto, e com uma peça
-- só, enorme, o centro dela ficava mais perto da câmera que uma tocha lá na frente e o mural cobria o fogo.
local TAMANHO_PEDACO = 6
function Mural.pintar(parte: BasePart)
	local largura, altura = parte.Size.X * PIXELS_POR_STUD, parte.Size.Y * PIXELS_POR_STUD
	-- a pintura inteira num quadro solto (não vai para a tela; os traços são copiados para os pedaços)
	local fundo = Instance.new("Frame")
	fundo.Size = UDim2.fromOffset(largura, altura)
	-- filetes dourados e as faixas de chave grega
	local faixa = math.floor(altura * 0.13)
	for _, y in { 4, altura - 8 } do
		local f = Instance.new("Frame")
		f.Position = UDim2.fromOffset(0, y)
		f.Size = UDim2.fromOffset(largura, 4)
		f.BackgroundColor3 = OURO
		f.BorderSizePixel = 0
		f.Parent = fundo
	end
	chaveGrega(fundo, largura, 14, faixa)
	chaveGrega(fundo, largura, altura - 14 - faixa, faixa)
	-- as figuras, em fila, com os pés na mesma linha
	local meio = altura - 2 * (14 + faixa)
	local escala = meio * 0.78 / 110
	local passo = 150 * escala
	local quantas = math.floor(largura / passo)
	local sobra = (largura - quantas * passo) / 2
	for i = 1, quantas do
		local d: Desenho = { pai = fundo, escala = escala, x0 = sobra + (i - 0.5) * passo, y0 = altura - 14 - faixa - meio * 0.1 }
		FIGURAS[ORDEM[(i - 1) % #ORDEM + 1]](d)
	end

	local tracos = fundo:GetChildren()
	local n = math.max(1, math.round(parte.Size.X / TAMANHO_PEDACO))
	local w = parte.Size.X / n
	for k = 0, n - 1 do
		local pedaco = parte:Clone()
		pedaco.Name = "Mural"
		pedaco.Size = Vector3.new(w, parte.Size.Y, parte.Size.Z)
		pedaco.CFrame = parte.CFrame * CFrame.new(-parte.Size.X / 2 + (k + 0.5) * w, 0, 0)
		local de, ate = k * w * PIXELS_POR_STUD, (k + 1) * w * PIXELS_POR_STUD
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Mural"
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = PIXELS_POR_STUD
		gui.LightInfluence = 1
		gui.ClipsDescendants = true
		-- na face de trás (Back), olhando para ela, a esquerda da tela é o -X da peça: o pedaço k começa em "de"
		local inicio = de
		local quadro = Instance.new("Frame")
		quadro.Size = UDim2.fromOffset(largura, altura)
		quadro.Position = UDim2.fromOffset(-inicio, 0)
		quadro.BackgroundColor3 = TERRACOTA
		quadro.BorderSizePixel = 0
		quadro.Parent = gui
		for _, t in tracos do
			local a, b = alcanceX(t :: GuiObject)
			if b >= inicio and a <= inicio + (ate - de) then
				t:Clone().Parent = quadro
			end
		end
		gui.Parent = pedaco
		pedaco.Parent = parte.Parent
	end
	fundo:Destroy()
	parte:Destroy()
end

return Mural
