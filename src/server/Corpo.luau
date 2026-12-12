--!strict
-- Corpo do personagem: todo jogador nasce com o avatar padrão R15 do Roblox (src/shared/MusculosConfig.luau,
-- AVATAR) e ganha os MÚSCULOS: uma peça (MeshPart ou placeholder) por grupo e lado, presa na parte do corpo
-- com um Weld. A peça começa pequena e escondida dentro do corpo e cresce (Size + posição, com TweenService)
-- até o tamanho final. Tudo é feito no SERVIDOR, dentro do personagem: replica para todos os jogadores.

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MusculosConfig"))

local Corpo = {}

-- O corpo antigo (StarterCharacter de assets/corpo.glb) faria todo mundo nascer com ele: guarda no
-- ServerStorage para valer o avatar padrão.
do
	local antigo = StarterPlayer:FindFirstChild("StarterCharacter")
	if antigo then
		antigo.Name = "StarterCharacter_Antigo"
		antigo.Parent = ServerStorage
	end
end

local PARTES_SEM_LADO = { UpperTorso = true, LowerTorso = true, Head = true }

local CABECA = {
	[Enum.AccessoryType.Hair] = true,
	[Enum.AccessoryType.Hat] = true,
	[Enum.AccessoryType.Face] = true,
	[Enum.AccessoryType.Eyebrow] = true,
	[Enum.AccessoryType.Eyelash] = true,
}

-- O avatar do jogo: o corpo do config (o "Man" do Roblox, onde os músculos encaixam), escala normal, uma cor de
-- pele só. Do avatar do jogador vêm a cabeça, o rosto, o cabelo, o chapéu, os acessórios do rosto e a cor da pele
-- (os músculos pegam a cor da parte). Roupas e acessórios do corpo ficam de fora: brigariam com os músculos.
local function descricaoPadrao(player: Player): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	for parte, id in Config.AVATAR.partes do
		(d :: any)[parte] = id
	end
	local pele = Config.AVATAR.corPele
	local ok, dele = pcall(Players.GetHumanoidDescriptionFromUserId, Players, math.max(player.UserId, 1))
	if ok and dele then
		d.Head = dele.Head
		d.Face = dele.Face
		d.HairAccessory = dele.HairAccessory
		d.HatAccessory = dele.HatAccessory
		d.FaceAccessory = dele.FaceAccessory
		-- cabelo, sobrancelhas e cílios novos são acessórios "em camadas": vêm de outra lista
		local daCabeca = {}
		for _, acessorio in dele:GetAccessories(true) do
			if CABECA[acessorio.AccessoryType] then
				table.insert(daCabeca, acessorio)
			end
		end
		pcall(d.SetAccessories, d, daCabeca, true)
		pele = dele.HeadColor
	end
	d.HeadColor = pele
	d.TorsoColor = pele
	d.LeftArmColor = pele
	d.RightArmColor = pele
	d.LeftLegColor = pele
	d.RightLegColor = pele
	return d
end

-- espelha um CFrame no X (da peça direita para a esquerda)
local function espelhar(cf: CFrame): CFrame
	local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
	return CFrame.new(-x, y, z, r00, -r01, -r02, -r10, r11, r12, -r20, r21, r22)
end

-- MeshParts baixados pelo meshId (um por id, reaproveitados)
local meshes: { [string]: MeshPart | false } = {}
local function meshDoId(id: string): MeshPart?
	local salvo = meshes[id]
	if salvo ~= nil then
		return salvo or nil
	end
	local ok, resultado = pcall(function()
		return AssetService:CreateMeshPartAsync(id)
	end)
	if ok and resultado then
		meshes[id] = resultado
		return resultado
	end
	warn(`[Corpo] não deu para carregar o mesh {id}: {resultado}`)
	meshes[id] = false
	return nil
end

-- A peça "crua": o modelo de ServerStorage.ModelosMusculos, o mesh do meshId ou o placeholder (elipsoide).
-- O segundo valor diz se veio de ModelosMusculos (o Import 3D gira as malhas do .glb 180° no eixo Y).
local function novaPeca(peca: Config.Peca, nome: string, esquerda: boolean): (BasePart, boolean)
	local pasta = ServerStorage:FindFirstChild("ModelosMusculos")
	-- (procura em qualquer nível: o Import 3D põe as malhas dentro de um Model)
	local modelo = pasta and (pasta:FindFirstChild(nome, true) or pasta:FindFirstChild(peca.nome, true))
	if modelo and modelo:IsA("BasePart") then
		return modelo:Clone(), true
	end
	local meshId = if esquerda and peca.meshIdEsquerda then peca.meshIdEsquerda else peca.meshId
	local textureId = if esquerda and peca.textureIdEsquerda then peca.textureIdEsquerda else peca.textureId
	if meshId and meshId ~= "" then
		local mesh = meshDoId(meshId)
		if mesh then
			local p = mesh:Clone()
			if textureId and textureId ~= "" then
				p.TextureID = textureId
			end
			return p, false
		end
	end
	local p = Instance.new("Part")
	local forma = Instance.new("SpecialMesh")
	forma.MeshType = Enum.MeshType.Sphere -- ocupa o Size da peça: cresce junto
	forma.Parent = p
	return p, false
end

type Estado = {
	peca: BasePart,
	solda: Weld,
	def: Config.Peca,
	offset: CFrame,
	tween: { Tween },
	parte: BasePart, -- a parte do corpo onde está presa
	parteBase: Vector3, -- o Size dela ao nascer (escala 1): a escala do corpo em cada eixo = Size / parteBase
}

-- peças de cada personagem, por grupo
local pecasDe: { [Model]: { [string]: { Estado } } } = setmetatable({}, { __mode = "k" }) :: any
local progressoDe: { [Model]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any

-- tamanho: do mínimo até 1 (o "tamanho" do config) no meio do caminho, e de 1 até o máximo no fim. Até o meio,
-- "crescer" diz quanto cada eixo acompanha (peitoral: o contorno quase fixo e a espessura crescendo).
local function tamanhoEm(def: Config.Peca, p: number): Vector3
	local mn = def.escalaMinima or Config.ESCALA_MINIMA
	local mx = def.escalaMaxima or Config.ESCALA_MAXIMA
	if p <= 0.5 then
		local k = mn + (1 - mn) * p / 0.5
		local w = def.crescer or Vector3.one
		return def.tamanho * (Vector3.one + (k - 1) * w)
	end
	return def.tamanho * (1 + (mx - 1) * (p - 0.5) / 0.5)
end

-- posição do centro: começa mais para dentro do corpo, chega no offset no meio e se afasta um pouco no fim
local function c0De(offset: CFrame, p: number): CFrame
	local fator = if p <= 0.5
		then Config.RECUO_INICIAL + (1 - Config.RECUO_INICIAL) * p / 0.5
		else 1 + (Config.AFASTAR_NO_FIM - 1) * (p - 0.5) / 0.5
	return CFrame.new(offset.Position * fator) * offset.Rotation
end

local function criarMusculos(personagem: Model)
	local antiga = personagem:FindFirstChild("Musculos")
	if antiga then
		antiga:Destroy()
	end
	local pasta = Instance.new("Folder")
	pasta.Name = "Musculos"
	local porGrupo: { [string]: { Estado } } = {}
	for _, grupo in Config.GRUPOS do
		local lista: { Estado } = {}
		for _, def in grupo.pecas do
			local lados = if def.simetrico then { "Right", "Left" } else { "" }
			for _, lado in lados do
				local nomeParte = if def.simetrico and not PARTES_SEM_LADO[def.parte] then lado .. def.parte else def.parte
				local parte = personagem:FindFirstChild(nomeParte)
				if not parte or not parte:IsA("BasePart") then
					warn(`[Corpo] parte {nomeParte} não existe no personagem (peça {def.nome})`)
					continue
				end
				local esquerda = lado == "Left"
				local nome = if lado == "" then def.nome elseif esquerda then def.nome .. "_E" else def.nome .. "_D"
				local offset = if esquerda then espelhar(def.offset) else def.offset
				local peca, importada = novaPeca(def, nome, esquerda)
				if importada then
					offset *= CFrame.Angles(0, math.pi, 0) -- desfaz o giro do Import 3D (o Size continua o mesmo)
				end
				peca.Name = nome
				peca.Anchored = false
				peca.CanCollide = false
				peca.CanTouch = false
				peca.CanQuery = false
				peca.Massless = true
				peca.Size = tamanhoEm(def, 0)
				peca.Transparency = 1 -- progresso 0: não aparece
				-- a mesma cor da parte onde está presa (parece a própria pele). O corpo é Plastic, mas o Plastic põe
				-- um relevo granulado em superfície curva; o SmoothPlastic na mesma cor fica igual à pele lisa do corpo.
				peca.Material = Enum.Material.SmoothPlastic
				peca.Color = parte.Color
				parte:GetPropertyChangedSignal("Color"):Connect(function()
					peca.Color = parte.Color
				end)
				peca:SetAttribute("Grupo", grupo.id)
				peca.CFrame = parte.CFrame * c0De(offset, 0)
				local solda = Instance.new("Weld")
				solda.Name = "Prender"
				solda.Part0 = parte
				solda.Part1 = peca
				solda.C0 = c0De(offset, 0)
				solda.Parent = peca
				peca.Parent = pasta
				table.insert(lista, {
					peca = peca,
					solda = solda,
					def = def,
					offset = offset,
					tween = {},
					parte = parte,
					parteBase = parte.Size,
				})
			end
		end
		porGrupo[grupo.id] = lista
	end
	pasta.Parent = personagem
	pecasDe[personagem] = porGrupo
	progressoDe[personagem] = {}
end

-- Músculos parados num modelo que não é personagem (a estátua do Pensador, src/server/Ambiente.luau): cada peça
-- no progresso "p", ancorada no lugar certo da parte já posada, com a cor e o material dela. Devolve as peças.
function Corpo.musculosFixos(modelo: Model, p: number): { BasePart }
	local feitas: { BasePart } = {}
	for _, grupo in Config.GRUPOS do
		for _, def in grupo.pecas do
			for _, lado in (if def.simetrico then { "Right", "Left" } else { "" }) do
				local nomeParte = if def.simetrico and not PARTES_SEM_LADO[def.parte] then lado .. def.parte else def.parte
				local parte = modelo:FindFirstChild(nomeParte)
				if not parte or not parte:IsA("BasePart") then
					continue
				end
				local esquerda = lado == "Left"
				local nome = if lado == "" then def.nome elseif esquerda then def.nome .. "_E" else def.nome .. "_D"
				local offset = if esquerda then espelhar(def.offset) else def.offset
				local peca, importada = novaPeca(def, nome, esquerda)
				if importada then
					offset *= CFrame.Angles(0, math.pi, 0)
				end
				peca.Name = nome
				peca.Anchored = true
				peca.CanCollide = false
				peca.CanTouch = false
				peca.CanQuery = false
				peca.Size = tamanhoEm(def, p)
				peca.CFrame = parte.CFrame * c0De(offset, p)
				peca.Color = parte.Color
				peca.Material = parte.Material
				peca.Transparency = 0
				peca.Parent = modelo
				table.insert(feitas, peca)
			end
		end
	end
	return feitas
end

-- Escala do corpo (largura, altura) pela média do progresso de todos os grupos: cresce mais para cima do que para
-- os lados (fica alto e forte, não gordo). A cabeça não cresce (parece ainda mais forte).
local function escalaDoCorpo(progressos: { [string]: number }): (number, number)
	local soma = 0
	for _, grupo in Config.GRUPOS do
		soma += progressos[grupo.id] or 0
	end
	local m = soma / #Config.GRUPOS
	return 1 + Config.CRESCER_LARGURA * m, 1 + Config.CRESCER_ALTURA * m
end

local ESCALAS_LARGURA = { "BodyWidthScale", "BodyDepthScale" }

local function escalaAtual(humanoid: Humanoid, nome: string): NumberValue?
	local v = humanoid:FindFirstChild(nome)
	return if v and v:IsA("NumberValue") then v else nil
end

local function aplicarGrupo(personagem: Model, estados: { Estado }, p: number, instantaneo: boolean?)
	local info = TweenInfo.new(Config.TEMPO_CRESCER, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	-- buff da classe (src/server/Classes.luau): músculos maiores e um pouco mais para fora (não afundam no corpo)
	local dono = Players:GetPlayerFromCharacter(personagem)
	local m = dono and dono:GetAttribute("ClasseTamanho")
	local mult = if typeof(m) == "number" and m > 0 then m else 1
	local fora = 1 + (mult - 1) * 0.35
	for _, e in estados do
		for _, t in e.tween do
			t:Cancel()
		end
		e.tween = {}
		local s = e.parte.Size / e.parteBase -- quanto a parte do corpo está escalada em cada eixo
		local tamanho = tamanhoEm(e.def, p) * s * mult
		local c0 = c0De(e.offset, p)
		c0 = CFrame.new(c0.Position * s * fora) * c0.Rotation
		if p > 0 then
			e.peca.Transparency = 0
		end
		if instantaneo then
			e.peca.Size = tamanho
			e.solda.C0 = c0
			e.peca.Transparency = if p > 0 then 0 else 1
		else
			local t1 = TweenService:Create(e.peca, info, { Size = tamanho })
			local t2 = TweenService:Create(e.solda, info, { C0 = c0 })
			if p <= 0 then
				t1.Completed:Once(function(estado)
					if estado == Enum.PlaybackState.Completed then
						e.peca.Transparency = 1 -- encolheu até o fim: some de novo
					end
				end)
			end
			t1:Play()
			t2:Play()
			e.tween = { t1, t2 }
		end
	end
end

local refazendo: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Refaz todos os músculos no progresso atual (a classe mudou: o tamanho mudou), animando.
function Corpo.refazer(player: Player)
	local personagem = player.Character
	local porGrupo = personagem and pecasDe[personagem]
	local progressos = personagem and progressoDe[personagem]
	if not personagem or not porGrupo or not progressos then
		return
	end
	for id, estados in porGrupo do
		aplicarGrupo(personagem, estados, progressos[id] or 0, false)
	end
end

-- Faz o músculo do grupo ir até o progresso (0 a 1), animando. "instantaneo" = sem animação (ao nascer).
-- O corpo todo também cresce (mais em altura) conforme a média dos grupos.
function Corpo.AtualizarMusculo(player: Player, grupo: string, progresso: number, instantaneo: boolean?)
	local personagem = player.Character
	local porGrupo = personagem and pecasDe[personagem]
	local estados = porGrupo and porGrupo[grupo]
	if not personagem or not porGrupo or not estados then
		return
	end
	local p = math.clamp(if progresso == progresso then progresso else 0, 0, 1)
	p = math.floor(p * 1000 + 0.5) / 1000
	local progressos = progressoDe[personagem]
	if progressos[grupo] == p and not instantaneo then
		return
	end
	progressos[grupo] = p
	local largura, altura = escalaDoCorpo(progressos)
	local humanoid = personagem:FindFirstChildOfClass("Humanoid")
	local vAltura = humanoid and escalaAtual(humanoid, "BodyHeightScale")
	if humanoid and vAltura and math.abs(vAltura.Value - altura) > 0.002 then
		-- o Humanoid reescala as partes do corpo sozinho quando esses valores mudam
		vAltura.Value = altura
		for _, nome in ESCALAS_LARGURA do
			local v = escalaAtual(humanoid, nome)
			if v then
				v.Value = largura
			end
		end
		-- as partes mudam de tamanho logo depois: aí refaz todos os grupos na escala nova (os tweens que estavam
		-- andando miravam a escala antiga). Vários grupos mudando juntos = um refazer só.
		if not refazendo[personagem] then
			refazendo[personagem] = true
			task.delay(0.05, function()
				refazendo[personagem] = nil
				for id, outros in porGrupo do
					aplicarGrupo(personagem, outros, progressos[id] or 0, instantaneo)
				end
			end)
		end
	elseif not refazendo[personagem] then
		aplicarGrupo(personagem, estados, p, instantaneo)
	end
end

-- Quando o personagem nasce: veste o avatar padrão e cria os músculos (escondidos; o main aplica o progresso).
function Corpo.preparar(player: Player, personagem: Model)
	local humanoid = personagem:WaitForChild("Humanoid", 10)
	personagem:WaitForChild("UpperTorso", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	if not personagem:IsDescendantOf(workspace) then
		personagem.AncestryChanged:Wait()
	end
	local ok, erro = pcall(function()
		humanoid:ApplyDescription(descricaoPadrao(player))
	end)
	if not ok then
		warn("[Corpo] não deu para vestir o avatar padrão:", erro)
	end
	local short = Config.AVATAR.corShort
	local quadril = personagem:FindFirstChild("LowerTorso")
	if short and quadril and quadril:IsA("BasePart") then
		quadril.Color = short
	end
	if player.Character == personagem then
		criarMusculos(personagem)
	end
end

Players.PlayerRemoving:Connect(function(player: Player)
	if player.Character then
		pecasDe[player.Character] = nil
		progressoDe[player.Character] = nil
	end
end)

return Corpo
