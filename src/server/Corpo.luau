--!strict
-- Corpo do personagem com músculos integrados à pele.
--
-- O corpo vem de assets/corpo.glb (importado no Studio como StarterPlayer > StarterCharacter).
-- Ele tem um osso em cada cabeça de músculo. Mover o osso para fora empurra a pele
-- daquela região de forma suave: é a mesma malha e a mesma cor, sem peças coladas.
--
-- Aqui também: tirar as roupas do avatar (fica só o short de academia), usar a cor
-- de pele do jogador em tudo e colocar a cabeça/rosto/cabelo do avatar no corpo.

local Players = game:GetService("Players")

local OSSOS = require(script.Parent:WaitForChild("MusculosOssos"))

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

type OssoPronto = {
	bone: Bone,
	musculo: string,
	repouso: CFrame,
	deslocaLocal: Vector3,
	eixoLocal: Vector3,
	angulo: number,
}

local ossosPorPersonagem: { [Model]: { OssoPronto } } = setmetatable({}, { __mode = "k" }) :: any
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

-- Cor do short de academia (o quadril inteiro do corpo novo é o short).
local COR_SHORT = Color3.fromRGB(200, 35, 35) -- short vermelho

local function pintar(personagem: Model, cor: Color3)
	local temCorpoNovo = ossosPorPersonagem[personagem] ~= nil
	for _, parte in personagem:GetChildren() do
		if parte:IsA("BasePart") and parte.Name ~= "HumanoidRootPart" then
			parte.Color = if temCorpoNovo and parte.Name == "LowerTorso" then COR_SHORT else cor
		end
	end
	local cores = personagem:FindFirstChildOfClass("BodyColors")
	if cores then
		cores.HeadColor3, cores.TorsoColor3 = cor, cor
		cores.LeftArmColor3, cores.RightArmColor3 = cor, cor
		cores.LeftLegColor3, cores.RightLegColor3 = cor, cor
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

local function prepararOssos(personagem: Model): { OssoPronto }?
	local raiz = personagem:FindFirstChild("HumanoidRootPart")
	if not raiz or not raiz:IsA("BasePart") then
		return nil
	end
	local lista: { OssoPronto } = {}
	for _, info in OSSOS do
		local bone = personagem:FindFirstChild(info.osso, true)
		if not bone or not bone:IsA("Bone") then
			continue
		end
		-- direção pensada no sistema do personagem -> sistema do osso pai
		local pai = bone.Parent
		local cframePai: CFrame
		if pai and pai:IsA("Bone") then
			cframePai = pai.WorldCFrame
		elseif pai and pai:IsA("BasePart") then
			cframePai = pai.CFrame
		else
			continue
		end
		local function paraPai(v: Vector3): Vector3
			return cframePai:VectorToObjectSpace(raiz.CFrame:VectorToWorldSpace(v))
		end
		table.insert(lista, {
			bone = bone,
			musculo = info.musculo,
			repouso = bone.CFrame,
			deslocaLocal = paraPai(info.desloca),
			eixoLocal = paraPai(info.eixo),
			angulo = info.angulo,
		})
	end
	-- diagnóstico no Output
	local nomes = {}
	local totalBones = 0
	for _, d in personagem:GetDescendants() do
		if d:IsA("Bone") then
			totalBones += 1
			if #nomes < 6 then
				table.insert(nomes, d.Name)
			end
		end
	end
	print(
		string.format(
			"[Corpo] ossos de músculo encontrados: %d de %d. Bones no personagem: %d (ex.: %s)",
			#lista,
			#OSSOS,
			totalBones,
			table.concat(nomes, ", ")
		)
	)
	if #lista == 0 then
		if not avisouSemCorpo then
			avisouSemCorpo = true
			warn(
				"[Corpo] O personagem não tem os ossos de músculo. Importe assets/corpo.glb e coloque "
					.. "em StarterPlayer com o nome StarterCharacter (veja o README)."
			)
		end
		return nil
	end
	ossosPorPersonagem[personagem] = lista
	return lista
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
	-- guarda a posição de repouso dos ossos antes de qualquer mudança
	ossosPorPersonagem[personagem] = nil
	local temCorpoNovo = prepararOssos(personagem) ~= nil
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
	pintar(personagem, corDaPele(desc))
	print("[Corpo] personagem pronto. Corpo novo:", temCorpoNovo)
end

-- Chamar de novo se o Roblox colocar roupas depois (CharacterAppearanceLoaded).
function Corpo.limparRoupas(player: Player, personagem: Model)
	tirarRoupas(personagem)
	pintar(personagem, corDaPele(descricaoDoJogador(player)))
end

-- fracoes: quanto cada músculo já cresceu (0 a 1). pump: inchaço atual (0 a 1).
function Corpo.aplicar(personagem: Model, fracoes: { [string]: number }, pump: { [string]: number })
	local lista = ossosPorPersonagem[personagem]
	if not lista then
		return
	end
	for _, item in lista do
		if item.bone.Parent == nil then
			continue
		end
		local g = math.clamp((fracoes[item.musculo] or 0) + (pump[item.musculo] or 0) * PUMP_EXTRA, 0, 1.1)
		-- o osso anda e inclina: o músculo inteiro cresce (largura, altura e volume)
		local giro = if item.angulo > 0 then CFrame.fromAxisAngle(item.eixoLocal, item.angulo * g) else CFrame.identity
		item.bone.CFrame = CFrame.new(item.repouso.Position + item.deslocaLocal * g) * giro * item.repouso.Rotation
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	descricoes[player.UserId] = nil
end)

return Corpo
