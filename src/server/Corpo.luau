--!strict
-- Corpo do personagem.
--
-- O corpo vem de assets/corpo.glb (importado no Studio como StarterPlayer > StarterCharacter):
-- pele lisa, cor da pele do jogador, short vermelho e a cabeça do avatar.
-- Os músculos são a própria pele: o servidor só publica quanto cada músculo cresceu (atributos
-- M_<músculo> no personagem) e cada jogador move a pele na tela dele (src/client/pele.client.luau).

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

local Musculos = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Musculos"))

local Corpo = {}

-- Inchaço depois do treino ("pump"): soma até isso à fração do músculo.
local PUMP_EXTRA = 0.12

-- Tipos de acessório que são roupa (saem para o corpo ficar à mostra).
local ROUPAS: { [Enum.AccessoryType]: boolean } = {
	[Enum.AccessoryType.TShirt] = true,
	[Enum.AccessoryType.Shirt] = true,
	[Enum.AccessoryType.Pants] = true,
	[Enum.AccessoryType.Jacket] = true,
	[Enum.AccessoryType.Sweater] = true,
	[Enum.AccessoryType.Shorts] = true,
	[Enum.AccessoryType.DressSkirt] = true,
	[Enum.AccessoryType.LeftShoe] = true,
	[Enum.AccessoryType.RightShoe] = true,
	[Enum.AccessoryType.Front] = true,
	[Enum.AccessoryType.Back] = true,
	[Enum.AccessoryType.Waist] = true,
	[Enum.AccessoryType.Shoulder] = true,
}

local corpoNovo: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local descricoes: { [number]: HumanoidDescription } = {}
local avisouSemCorpo = false

local function descricaoDoJogador(player: Player): HumanoidDescription?
	local salva = descricoes[player.UserId]
	if salva then
		return salva
	end
	local ok, desc = pcall(function()
		return Players:GetHumanoidDescriptionFromUserId(math.max(player.UserId, 1))
	end)
	if ok and desc then
		descricoes[player.UserId] = desc
		return desc
	end
	return nil
end

-- A cor que mais aparece no avatar (o tronco conta mais, por ser maior).
local function corDaPele(desc: HumanoidDescription?): Color3
	if not desc then
		return Color3.fromRGB(224, 172, 138)
	end
	local votos: { [string]: number } = {}
	local function votar(cor: Color3, peso: number)
		local chave = cor:ToHex()
		votos[chave] = (votos[chave] or 0) + peso
	end
	votar(desc.TorsoColor, 3)
	votar(desc.HeadColor, 1)
	votar(desc.LeftArmColor, 1)
	votar(desc.RightArmColor, 1)
	votar(desc.LeftLegColor, 1.5)
	votar(desc.RightLegColor, 1.5)
	local melhor, maior = desc.TorsoColor:ToHex(), -1
	for chave, total in votos do
		if total > maior then
			melhor, maior = chave, total
		end
	end
	return Color3.fromHex(melhor)
end

local function tirarRoupas(personagem: Model)
	local vistos: { [string]: boolean } = {}
	for _, item in personagem:GetChildren() do
		if item:IsA("Shirt") or item:IsA("Pants") or item:IsA("ShirtGraphic") then
			item:Destroy()
		elseif item:IsA("Accessory") then
			local roupa3D = item:FindFirstChildWhichIsA("WrapLayer", true) ~= nil
			if roupa3D or ROUPAS[item.AccessoryType] or vistos[item.Name] then
				item:Destroy() -- roupa, ou acessório repetido
			else
				vistos[item.Name] = true
			end
		end
	end
end

-- Cor do short de academia. No corpo novo o short (com cós e frisos) vem pintado na textura de cor
-- (assets/corpo_cor.png) e a aparência fica em TintMask: a cor da parte só pinta a pele (onde a textura
-- é branca) e o short fica com a cor da textura. No corpo antigo (sem textura) o quadril inteiro é o short.
local COR_SHORT = Color3.fromRGB(200, 35, 35) -- short vermelho

local travas: { [BasePart]: RBXScriptConnection } = setmetatable({}, { __mode = "k" }) :: any

-- Pinta a parte e não deixa ninguém trocar a cor depois (o Roblox às vezes aplica
-- as cores do avatar depois que o personagem nasce: era isso que deixava a perna escura).
local function travarCor(parte: BasePart, cor: Color3)
	parte.Color = cor
	local antiga = travas[parte]
	if antiga then
		antiga:Disconnect()
	end
	travas[parte] = parte:GetPropertyChangedSignal("Color"):Connect(function()
		if parte.Color:ToHex() ~= cor:ToHex() then
			parte.Color = cor
		end
	end)
end

local function pintar(personagem: Model, cor: Color3)
	local temCorpoNovo = corpoNovo[personagem] == true
	local cores = personagem:FindFirstChildOfClass("BodyColors")
	if cores then
		cores:Destroy() -- as cores do avatar não valem no nosso corpo
	end
	for _, parte in personagem:GetChildren() do
		if parte:IsA("BasePart") and parte.Name ~= "HumanoidRootPart" then
			local corParte = if temCorpoNovo and parte.Name == "LowerTorso" then COR_SHORT else cor
			if temCorpoNovo and parte.Name ~= "Head" then
				-- o mapa de fibras do corpo novo fica (só relevo, a cor vem da parte)
				for _, aparencia in parte:GetChildren() do
					if aparencia:IsA("SurfaceAppearance") then
						pcall(function()
							(aparencia :: any).Color = corParte
							aparencia.AlphaMode = Enum.AlphaMode.TintMask
						end)
					end
				end
				if parte:IsA("MeshPart") and parte.TextureID ~= "" then
					pcall(function()
						parte.TextureID = ""
					end)
				end
			end
			travarCor(parte, corParte)
		end
	end
end

-- Coloca a cabeça do avatar do jogador (com rosto e cabelo) no nosso corpo.
local function trocarCabeca(personagem: Model, player: Player)
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	local torso = personagem:FindFirstChild("UpperTorso")
	local nossaCabeca = personagem:FindFirstChild("Head")
	if not humanoid or not torso or not torso:IsA("BasePart") or not nossaCabeca or not nossaCabeca:IsA("BasePart") then
		return
	end
	local ok, modelo = pcall(function()
		return Players:CreateHumanoidModelFromUserId(math.max(player.UserId, 1))
	end)
	if not ok or not modelo then
		return
	end
	local novaCabeca = modelo:FindFirstChild("Head")
	local anexoTorso = torso:FindFirstChild("NeckRigAttachment")
	local anexoCabeca = novaCabeca and novaCabeca:FindFirstChild("NeckRigAttachment")
	if
		not novaCabeca
		or not novaCabeca:IsA("BasePart")
		or not anexoTorso
		or not anexoTorso:IsA("Attachment")
		or not anexoCabeca
		or not anexoCabeca:IsA("Attachment")
		or personagem.Parent == nil
	then
		modelo:Destroy()
		return
	end

	for _, junta in novaCabeca:GetDescendants() do
		if junta:IsA("JointInstance") then
			junta:Destroy()
		end
	end
	local acessorios = {}
	for _, item in modelo:GetChildren() do
		if item:IsA("Accessory") and not item:FindFirstChildWhichIsA("WrapLayer", true) and not ROUPAS[item.AccessoryType] then
			table.insert(acessorios, item)
		end
	end

	humanoid.RequiresNeck = false
	-- tira a cabeça antiga e os acessórios presos nela
	for _, item in personagem:GetChildren() do
		if item:IsA("Accessory") then
			item:Destroy()
		end
	end
	nossaCabeca:Destroy()

	novaCabeca.Name = "Head"
	novaCabeca.Anchored = false
	novaCabeca.CFrame = torso.CFrame * anexoTorso.CFrame * anexoCabeca.CFrame:Inverse()
	novaCabeca.Parent = personagem
	local pescoco = Instance.new("Motor6D")
	pescoco.Name = "Neck"
	pescoco.Part0 = torso
	pescoco.Part1 = novaCabeca
	pescoco.C0 = anexoTorso.CFrame
	pescoco.C1 = anexoCabeca.CFrame
	pescoco.Parent = novaCabeca
	humanoid.RequiresNeck = true

	for _, acessorio in acessorios do
		humanoid:AddAccessory(acessorio)
	end
	modelo:Destroy()
end

-- O corpo novo é o StarterCharacter importado de assets/corpo.glb.
-- (A importação R15 pode trocar os ossos por juntas Motor6D, então não dá para contar Bones.)
local function detectarCorpoNovo(personagem: Model): boolean
	local tem = StarterPlayer:FindFirstChild("StarterCharacter") ~= nil
	if not tem and not avisouSemCorpo then
		avisouSemCorpo = true
		warn("[Corpo] Corpo novo não encontrado. Importe assets/corpo.glb como StarterPlayer > StarterCharacter (veja o README).")
	end
	return tem
end

-- Mostra no Output a cor de cada parte e os acessórios (ajuda a achar a perna escura e o cabelo).
local function diagnostico(personagem: Model)
	local partes = {}
	for _, p in personagem:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			local extra = if p:FindFirstChildWhichIsA("SurfaceAppearance") then " +SurfaceAppearance" else ""
			if p:IsA("MeshPart") and not p.HasSkinnedMesh then
				extra ..= " SEM-PELE-ELASTICA"
			end
			table.insert(partes, string.format("%s=%s%s", p.Name, p.Color:ToHex(), extra))
		end
	end
	local acessorios = {}
	for _, a in personagem:GetChildren() do
		if a:IsA("Accessory") then
			table.insert(acessorios, a.Name)
		end
	end
	print("[Corpo] cores: " .. table.concat(partes, ", "))
	print("[Corpo] acessórios: " .. (if #acessorios > 0 then table.concat(acessorios, ", ") else "nenhum"))
end

-- Ajusta a altura do quadril para os pés tocarem o chão (evita pernas flutuando).
local function ajustarAltura(personagem: Model)
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	local raiz = personagem:FindFirstChild("HumanoidRootPart")
	if not humanoid or not raiz or not raiz:IsA("BasePart") then
		return
	end
	local menor = math.huge
	for _, nome in { "LeftFoot", "RightFoot" } do
		local pe = personagem:FindFirstChild(nome)
		if pe and pe:IsA("BasePart") then
			menor = math.min(menor, pe.Position.Y - pe.Size.Y / 2)
		end
	end
	if menor < math.huge then
		local altura = (raiz.Position.Y - raiz.Size.Y / 2) - menor
		print(string.format("[Corpo] HipHeight antes %.2f, calculado pelos pés %.2f", humanoid.HipHeight, altura))
		if altura > 0.2 and altura < 20 then
			humanoid.HipHeight = altura
		end
	end
end

-- Chamar quando o personagem nasce. Pode demorar um pouco (baixa o avatar).
function Corpo.preparar(player: Player, personagem: Model)
	personagem:WaitForChild("HumanoidRootPart", 10)
	personagem:WaitForChild("UpperTorso", 10)
	local temCorpoNovo = detectarCorpoNovo(personagem)
	corpoNovo[personagem] = temCorpoNovo or nil
	if temCorpoNovo then
		local humanoid = personagem:FindFirstChildOfClass("Humanoid")
		if humanoid then
			-- a escala do avatar distorce o corpo com ossos: mantém o tamanho do modelo
			humanoid.AutomaticScalingEnabled = false
		end
		ajustarAltura(personagem)
	end

	local desc = descricaoDoJogador(player)
	tirarRoupas(personagem)
	local ok, erro = pcall(trocarCabeca, personagem, player)
	if not ok then
		warn("[Corpo] não deu para trocar a cabeça:", erro)
	end
	tirarRoupas(personagem)
	local cor = corDaPele(desc)
	pintar(personagem, cor)
	-- a pele cresce no próprio jogador (src/client/pele.client.luau)
	personagem:SetAttribute("MusculosPele", true)
	print("[Corpo] personagem pronto. Corpo novo:", temCorpoNovo)
	task.delay(3, function()
		if personagem.Parent then
			diagnostico(personagem)
		end
	end)
end

-- Chamar de novo se o Roblox colocar roupas depois (CharacterAppearanceLoaded).
function Corpo.limparRoupas(player: Player, personagem: Model)
	tirarRoupas(personagem)
	pintar(personagem, corDaPele(descricaoDoJogador(player)))
end

-- fracoes: quanto cada músculo já cresceu (0 = corpo comum, 0.5 = 50%, 1 = 100%, depois continua). pump: inchaço (0 a 1).
-- Altura: só a perna faz o personagem ficar mais alto (0.15 = 15% mais alto com as pernas em 100%).
Corpo.ALTURA_PERNAS = 0.15
Corpo.MUSCULOS_PERNA = {
	"Gluteo", "RetoFemoral", "VastoLateral", "VastoMedial", "Adutores", "BicepsFemoral", "Semitendinoso",
	"GastrocnemioMedial", "GastrocnemioLateral", "Soleo", "TibialAnterior",
}

function Corpo.aplicar(personagem: Model, fracoes: { [string]: number }, pump: { [string]: number })
	-- a altura acompanha só as pernas (sem contar o pump)
	local soma = 0
	for _, musculo in Corpo.MUSCULOS_PERNA do
		soma += fracoes[musculo] or 0
	end
	local alvo = 1 + Corpo.ALTURA_PERNAS * soma / #Corpo.MUSCULOS_PERNA
	if math.abs(personagem:GetScale() - alvo) > 0.005 then
		personagem:ScaleTo(alvo)
	end
	-- cada jogador lê estes valores e faz a pele crescer
	for _, musculo in Musculos.LISTA do
		local valor = (fracoes[musculo] or 0) + (pump[musculo] or 0) * PUMP_EXTRA
		valor = math.floor(valor * 1000 + 0.5) / 1000
		if personagem:GetAttribute("M_" .. musculo) ~= valor then
			personagem:SetAttribute("M_" .. musculo, valor)
		end
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	descricoes[player.UserId] = nil
end)

return Corpo
