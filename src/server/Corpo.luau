--!strict
-- Músculos 3D presos ao personagem (avatares R15).
-- Cada cabeça de músculo é uma peça separada que nasce escondida dentro do
-- corpo e vai crescendo para fora conforme o jogador treina.
--
-- Os modelos 3D ficam em ServerStorage > Musculos (importados do arquivo
-- musculos.glb). Se ainda não foram importados, o jogo usa elipses simples
-- no lugar, para você já conseguir testar.

local ServerStorage = game:GetService("ServerStorage")

local FORMAS = require(script.Parent:WaitForChild("MusculosForma"))

local Corpo = {}

-- Se os músculos aparecerem virados (por exemplo o peito nas costas), mude para true.
local GIRAR_MALHAS_180 = false

-- Tamanho do contorno e da espessura no começo (0) e no máximo (1).
local CONTORNO_MIN = 0.6
local ESPESSURA_MIN = 0.1

-- Inchaço depois do treino ("pump"): soma até isso à fração do músculo.
local PUMP_EXTRA = 0.12

type Peca = {
	peca: BasePart,
	solda: Weld,
	forma: FORMAS.Forma,
	parte: BasePart,
}

local pecasPorPersonagem: { [Model]: { Peca } } = setmetatable({}, { __mode = "k" }) :: any

-- A cor que mais aparece no corpo (ponderada pelo tamanho de cada parte).
local function corDaPele(personagem: Model): Color3
	local areas: { [string]: number } = {}
	local melhor, melhorArea = "EAB892", -1
	for _, parte in personagem:GetChildren() do
		if parte:IsA("BasePart") and parte.Name ~= "HumanoidRootPart" then
			local s = parte.Size
			local area = s.X * s.Y + s.Y * s.Z + s.X * s.Z
			local chave = parte.Color:ToHex()
			areas[chave] = (areas[chave] or 0) + area
			if areas[chave] > melhorArea then
				melhor, melhorArea = chave, areas[chave]
			end
		end
	end
	return Color3.fromHex(melhor)
end

local function novaPeca(forma: FORMAS.Forma, cor: Color3): BasePart
	local modelos = ServerStorage:FindFirstChild("Musculos")
	local modelo = modelos and modelos:FindFirstChild(forma.nome, true)
	local peca: BasePart
	if modelo and modelo:IsA("MeshPart") then
		peca = modelo:Clone()
		for _, filho in peca:GetChildren() do
			if filho:IsA("SurfaceAppearance") then
				-- deixa a cor da pele aparecer por baixo das veias
				pcall(function()
					(filho :: any).AlphaMode = Enum.AlphaMode.Overlay;
					(filho :: any).Color = cor
				end)
			end
		end
	else
		-- Sem o modelo importado: elipse simples
		local parte = Instance.new("Part")
		local malha = Instance.new("SpecialMesh")
		malha.MeshType = Enum.MeshType.Sphere
		malha.Parent = parte
		peca = parte
	end
	peca.Name = forma.nome
	peca.Color = cor
	peca.Material = Enum.Material.SmoothPlastic
	peca.Anchored = false
	peca.CanCollide = false
	peca.CanQuery = false
	peca.CanTouch = false
	peca.Massless = true
	peca.Transparency = 1
	return peca
end

local function criarPecas(personagem: Model): { Peca }?
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	local antiga = personagem:FindFirstChild("Musculos")
	if antiga then
		antiga:Destroy()
	end
	local pasta = Instance.new("Folder")
	pasta.Name = "Musculos"

	local cor = corDaPele(personagem)
	local pecas: { Peca } = {}
	for _, forma in FORMAS do
		local parte = personagem:FindFirstChild(forma.parte)
		if not parte or not parte:IsA("BasePart") then
			continue
		end
		local peca = novaPeca(forma, cor)
		local solda = Instance.new("Weld")
		solda.Name = "SoldaMusculo"
		solda.Part0 = parte
		solda.Part1 = peca
		solda.Parent = peca
		peca.Parent = pasta
		table.insert(pecas, { peca = peca, solda = solda, forma = forma, parte = parte })
	end
	pasta.Parent = personagem
	pecasPorPersonagem[personagem] = pecas
	return pecas
end

-- Apaga e recria os músculos (chamar quando o visual do avatar carregar).
function Corpo.reiniciar(personagem: Model)
	pecasPorPersonagem[personagem] = nil
	criarPecas(personagem)
end

-- fracoes: quanto cada músculo já cresceu (0 a 1). pump: inchaço atual (0 a 1).
function Corpo.aplicar(personagem: Model, fracoes: { [string]: number }, pump: { [string]: number })
	local pecas = pecasPorPersonagem[personagem] or criarPecas(personagem)
	if not pecas then
		return -- avatar R6: não suportado
	end
	for _, item in pecas do
		local forma = item.forma
		local g = math.clamp((fracoes[forma.musculo] or 0) + (pump[forma.musculo] or 0) * PUMP_EXTRA, 0, 1.1)
		if g < 0.02 then
			item.peca.Transparency = 1 -- ainda não treinou: fica escondido
			continue
		end
		local contorno = CONTORNO_MIN + (1 - CONTORNO_MIN) * g
		local espessura = ESPESSURA_MIN + (1 - ESPESSURA_MIN) * g
		local escala = Vector3.new(
			if forma.eixo == "X" then espessura else contorno,
			if forma.eixo == "Y" then espessura else contorno,
			if forma.eixo == "Z" then espessura else contorno
		)
		local tamanhoParte = item.parte.Size
		item.peca.Size = forma.tamanho * escala * tamanhoParte
		local deslocamento = (forma.ancora + (forma.centro - forma.ancora) * escala) * tamanhoParte
		local giro = if GIRAR_MALHAS_180 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
		item.solda.C0 = CFrame.new(deslocamento) * giro
		item.peca.Transparency = 0
	end
end

return Corpo
