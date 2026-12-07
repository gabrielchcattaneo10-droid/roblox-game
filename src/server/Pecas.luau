--!strict
-- Músculos sólidos: cada cabeça de músculo é uma peça com formato real (assets/musculos.glb).
-- Ela nasce bem pequena DENTRO do corpo e cresce por igual (mesma proporção em tudo)
-- a partir de um ponto fixo lá dentro. Quando cresce bastante, sai para fora e aparece.
--
-- Precisa das peças importadas no Studio: Import 3D de assets/musculos.glb, e o modelo
-- vai para ServerStorage com o nome "Musculos" (veja o README).

local ServerStorage = game:GetService("ServerStorage")

local Dados = require(script.Parent:WaitForChild("MusculosPecas"))

local Pecas = {}

-- Tamanho da peça: ESCALA_MIN com 0 pontos (escondida), 1 = igual ao modelo; depois continua crescendo.
Pecas.ESCALA_MIN = 0.2

-- Arquivo (frente = +Z) -> personagem (frente = -Z): meia-volta em Y.
local MEIA_VOLTA = CFrame.Angles(0, math.pi, 0)

type Molde = { peca: MeshPart, noArquivo: CFrame, tamanho: Vector3 }
type Ativa = {
	peca: MeshPart,
	solda: Weld,
	musculos: { string }, -- a peça cresce com a média destes músculos
	c0: CFrame, -- lugar da peça (tamanho máximo) em relação à parte do corpo
	ancora: Vector3, -- ponto fixo do crescimento, no sistema da peça (tamanho máximo)
	tamanho: Vector3,
	escala: number,
	corpo: number, -- escala do personagem inteiro (Model:GetScale) usada da última vez
}

local moldes: { [string]: Molde }? = nil
local avisou = false
local ativasPorPersonagem: { [Model]: { Ativa } } = setmetatable({}, { __mode = "k" }) :: any

local function avisar(texto: string)
	if not avisou then
		avisou = true
		warn("[Músculos] " .. texto)
	end
end

local function parteDe(pasta: Instance, nome: string): BasePart?
	local p = pasta:FindFirstChild(nome, true)
	return if p and p:IsA("BasePart") then p else nil
end

-- Lê as peças em ServerStorage.Musculos e descobre como o Roblox posicionou o arquivo
-- (usando as 3 peças de referência Ref_O, Ref_X e Ref_Y).
local function carregarMoldes(): { [string]: Molde }?
	if moldes then
		return moldes
	end
	local pasta = ServerStorage:FindFirstChild("Musculos")
	if not pasta then
		avisar("Não achei ServerStorage > Musculos. Importe assets/musculos.glb (veja o README).")
		return nil
	end
	local refO, refX, refY = parteDe(pasta, "Ref_O"), parteDe(pasta, "Ref_X"), parteDe(pasta, "Ref_Y")
	if not refO or not refX or not refY then
		avisar("As peças Ref_O, Ref_X e Ref_Y não estão em ServerStorage > Musculos. Importe o musculos.glb de novo.")
		return nil
	end
	local o = refO.Position
	local vx = refX.Position - o
	local vy = refY.Position - o
	local k = vx.Magnitude / (Dados.REFERENCIAS.Ref_X - Dados.REFERENCIAS.Ref_O).Magnitude
	if k < 1e-3 then
		avisar("Peças de referência no mesmo lugar: importe o musculos.glb de novo.")
		return nil
	end
	local arquivo = CFrame.fromMatrix(o, vx.Unit, vy.Unit)
	local lista: { [string]: Molde } = {}
	local achadas = 0
	for _, info in Dados.PECAS do
		local p = pasta:FindFirstChild(info.peca, true)
		if p and p:IsA("MeshPart") then
			local rel = arquivo:ToObjectSpace(p.CFrame)
			lista[info.peca] = {
				peca = p,
				noArquivo = rel.Rotation + rel.Position / k,
				tamanho = p.Size / k,
			}
			achadas += 1
		end
	end
	print(string.format("[Músculos] peças encontradas: %d de %d (escala da importação %.2f)", achadas, #Dados.PECAS, k))
	moldes = lista
	return lista
end

-- Onde fica a junta da parte (o "osso" dela no arquivo), no sistema da própria parte.
-- 1) junta Motor6D que move a parte (C1); 2) Bone com o nome da parte; 3) centro da caixa da parte.
local function juntaNaParte(personagem: Model, parte: BasePart, nome: string): (Vector3, string)
	for _, d in personagem:GetDescendants() do
		if d:IsA("Motor6D") and d.Part1 == parte then
			return d.C1.Position, "Motor6D " .. d.Name
		end
	end
	for _, d in personagem:GetDescendants() do
		if d:IsA("Bone") and d.Name == nome then
			return parte.CFrame:PointToObjectSpace(d.WorldPosition), "Bone"
		end
	end
	local centro = Dados.CENTROS[nome]
	local osso = Dados.OSSOS[nome]
	return MEIA_VOLTA * (osso - centro), "centro da parte"
end

local function ajustar(item: Ativa, escala: number, corpo: number?)
	local s = corpo or item.corpo
	if math.abs(escala - item.escala) < 1e-3 and math.abs(s - item.corpo) < 1e-4 then
		return
	end
	item.escala = escala
	item.corpo = s
	item.peca.Size = item.tamanho * escala * s
	-- o ponto âncora fica parado: o resto cresce em volta dele (tudo vezes o tamanho do corpo)
	item.solda.C0 = CFrame.new(item.c0.Position * s) * item.c0.Rotation * CFrame.new(item.ancora * (1 - escala) * s)
end

-- Coloca as peças (pequenas) no personagem. Chamar quando ele nasce.
function Pecas.montar(personagem: Model, cor: Color3)
	local antiga = personagem:FindFirstChild("MusculosPecas")
	if antiga then
		antiga:Destroy()
	end
	ativasPorPersonagem[personagem] = nil
	local m = carregarMoldes()
	if not m then
		return
	end
	local pasta = Instance.new("Folder")
	pasta.Name = "MusculosPecas"
	local ativas: { Ativa } = {}
	local fontes: { [string]: string } = {}
	for _, info in Dados.PECAS do
		local molde = m[info.peca]
		local parte = personagem:FindFirstChild(info.parte)
		if not molde or not parte or not parte:IsA("BasePart") then
			continue
		end
		-- sistema do arquivo -> sistema da parte, usando o osso da parte como referência
		local ossoNaParte, fonte = juntaNaParte(personagem, parte, info.parte)
		if not fontes[info.parte] then
			fontes[info.parte] = fonte
			print(string.format("[Músculos] %s: junta por %s em %s", info.parte, fonte, tostring(ossoNaParte)))
		end
		local arquivoParaParte = CFrame.new(ossoNaParte) * MEIA_VOLTA * CFrame.new(-Dados.OSSOS[info.parte])
		local c0 = arquivoParaParte * molde.noArquivo
		local ancora = c0:PointToObjectSpace(arquivoParaParte * info.ancora)

		local peca = molde.peca:Clone()
		peca.Name = info.peca
		peca.Anchored = false
		peca.CanCollide = false
		peca.CanTouch = false
		peca.CanQuery = false
		peca.Massless = true
		peca.Color = cor
		peca.Material = parte.Material
		local solda = Instance.new("Weld")
		solda.Part0 = parte
		solda.Part1 = peca
		solda.Parent = peca
		local item: Ativa = {
			peca = peca,
			solda = solda,
			musculos = info.musculos,
			c0 = c0,
			ancora = ancora,
			tamanho = molde.tamanho,
			escala = -1,
			corpo = 1,
		}
		ajustar(item, Pecas.ESCALA_MIN, personagem:GetScale())
		peca.Parent = pasta
		table.insert(ativas, item)
	end
	pasta.Parent = personagem
	ativasPorPersonagem[personagem] = ativas
end

function Pecas.pintar(personagem: Model, cor: Color3)
	for _, item in ativasPorPersonagem[personagem] or {} do
		item.peca.Color = cor
	end
end

-- fracoes: tamanho de cada músculo (0 a 1, ou mais se o máximo passar de 1). pump: inchaço (0 a 1).
function Pecas.aplicar(personagem: Model, fracoes: { [string]: number }, pump: { [string]: number }, pumpExtra: number)
	for _, item in ativasPorPersonagem[personagem] or {} do
		if item.peca.Parent == nil then
			continue
		end
		local soma = 0
		for _, musculo in item.musculos do
			soma += (fracoes[musculo] or 0) + (pump[musculo] or 0) * pumpExtra
		end
		local g = math.max(soma / math.max(#item.musculos, 1), 0)
		local escala = Pecas.ESCALA_MIN + (1 - Pecas.ESCALA_MIN) * g -- sem limite: continua crescendo
		ajustar(item, escala, personagem:GetScale())
	end
end

return Pecas
