--!strict
-- Plantas realistas: malhas prontas do Creator Store (gratuitas, sem scripts), guardadas no lugar em
-- ServerStorage > ModelosJardim (fora do Rojo, como as esculturas em ModelosTemplo). Cada modelo tem a peça
-- invisível "Base" no pé (o pivô) e o atributo Altura (a altura original, para escalar). A origem de cada um
-- (o id no Creator Store) fica no atributo Fonte e em docs/modelos-jardim.md.
--
-- Flora.por devolve nil se o modelo não estiver lá: quem chama monta a versão de peças no lugar.
-- Tudo é enfeite (sem colisão, sem toque, sem consulta). Árvore ganha um tronco invisível que colide.
-- Cada planta leva a etiqueta "Balanca" (e o atributo Forca): o cliente faz as de perto balançarem.

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local Flora = {}

local pasta = ServerStorage:FindFirstChild("ModelosJardim")
if not pasta then
	warn("[Flora] falta ServerStorage.ModelosJardim: as plantas saem no estilo antigo, de peças")
end

export type Opcoes = {
	giro: number?, -- em radianos, em volta do Y
	sombra: boolean?, -- padrão: só se for maior que 8 studs
	tronco: number?, -- grossura do tronco invisível que colide (árvores)
	afunda: number?, -- quanto o pé entra no chão (padrão 0,3: no declive não fica no ar)
}

function Flora.tem(nome: string): boolean
	return pasta ~= nil and pasta:FindFirstChild(nome) ~= nil
end

-- quanto o pé do tronco fica acima do pivô: na Oliveira o pivô está abaixo dele, e a árvore flutuava
local function vaoDoTronco(m: Model): number
	local tronco = m:FindFirstChild("Trunk", true)
	if not tronco or not tronco:IsA("BasePart") then
		return 0
	end
	local cf, t = m:GetPivot():ToObjectSpace(tronco.CFrame), tronco.Size
	local meia = (math.abs(cf.RightVector.Y) * t.X + math.abs(cf.UpVector.Y) * t.Y + math.abs(cf.LookVector.Y) * t.Z) / 2
	return math.max(cf.Y - meia, 0)
end

function Flora.por(pai: Instance, nome: string, pos: Vector3, altura: number, opcoes: Opcoes?): Model?
	local molde = pasta and pasta:FindFirstChild(nome)
	if not molde or not molde:IsA("Model") then
		return nil
	end
	local o: Opcoes = opcoes or {}
	local m = molde:Clone()
	local original = (molde:GetAttribute("Altura") :: number?) or 1
	m:ScaleTo(altura / original)
	m:PivotTo(CFrame.new(pos - Vector3.new(0, (o.afunda or 0.3) + vaoDoTronco(m), 0)) * CFrame.Angles(0, o.giro or 0, 0))
	local sombra = if o.sombra == nil then altura > 8 else o.sombra
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = sombra and d.Name ~= "Base"
		end
	end
	if o.tronco then
		local t = Instance.new("Part")
		t.Name = "TroncoColisao"
		t.Shape = Enum.PartType.Cylinder
		t.Size = Vector3.new(altura * 0.35, o.tronco, o.tronco)
		t.CFrame = CFrame.new(pos + Vector3.new(0, altura * 0.175 - 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		t.Anchored = true
		t.Transparency = 1
		t.CanQuery = false
		t.CanTouch = false
		t.CastShadow = false
		t.Parent = m
	end
	-- balança ao vento na tela de cada um (src/client/vida.client.luau): árvore pouco, flor mais
	m:SetAttribute("Forca", if o.tronco then 0.5 else 2.2)
	CollectionService:AddTag(m, "Balanca")
	m.Parent = pai
	return m
end

return Flora
