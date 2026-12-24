--!strict
-- ESCOLHA DA VERSÃO nas estações do Complexo dos Heróis: quatro cartas, cada uma com o equipamento de verdade girando
-- (amostras de src/server/Familias.luau), a faixa de peso e se já abriu. O servidor confere tudo de novo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Estagios = require(Shared:WaitForChild("Estagios"))
local Loja = require(Shared:WaitForChild("Loja"))
local Musculos = require(Shared:WaitForChild("Musculos"))
local Pesos = require(Shared:WaitForChild("Pesos"))
local Estilo = require(script.Parent:WaitForChild("Estilo"))
local COR, novo, rotulo, titulo, botao = Estilo.COR, Estilo.novo, Estilo.rotulo, Estilo.titulo, Estilo.botao

local EstagiosTela = {}
local player = Players.LocalPlayer
local LONGE = 16 -- afastou da estação: a janela fecha

local function forcaEm(exercicio: string): number
	local xp = {}
	for _, musculo in Musculos.LISTA do
		local v = player:GetAttribute(Musculos.atributo(musculo))
		xp[musculo] = if typeof(v) == "number" then v else 0
	end
	return Pesos.forca(exercicio, xp)
end

-- "corpo" e "cabeca": a janela "Estagio" de interface.client
function EstagiosTela.montar(corpo: Frame, nomeDaJanela: TextLabel, abrir: () -> (), aberta: () -> boolean, fechar: () -> ())
	local evento = ReplicatedStorage:WaitForChild("Estagio") :: RemoteEvent
	local topo = rotulo({ Text = "", Size = UDim2.new(1, 0, 0, 24), TextColor3 = COR.apagado, TextSize = 19, Parent = corpo })
	local fila = novo("Frame", { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 1, -34), BackgroundTransparency = 1, Parent = corpo }, {
		novo("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local amostras: { Model } = {}

	local function mostrar(exercicio: string)
		local familia = Estagios.FAMILIAS[exercicio]
		local forca = forcaEm(exercicio)
		local melhor = Estagios.melhor(exercicio, forca)
		nomeDaJanela.Text = Estilo.maiusculas(familia.nome)
		topo.Text = "Escolha a versão que vai para a estação."
		table.clear(amostras)
		for _, f in fila:GetChildren() do
			if f:IsA("Frame") then
				f:Destroy()
			end
		end
		local pasta = ReplicatedStorage:FindFirstChild("Estagios")
		for n, e in familia.estagios do
			local livre = Estagios.aberto(exercicio, n, forca)
			local carta = Estilo.painel({ Name = "Estagio" .. n, Size = UDim2.new(0.25, -9, 1, 0), LayoutOrder = n, BackgroundColor3 = if livre then COR.fundoClaro else COR.fundo, Parent = fila }, 10)
			titulo({ Text = Estagios.ROMANOS[n], Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 10), TextSize = 26, TextColor3 = if livre then COR.ouro else COR.apagado, Parent = carta })
			local vista = novo("ViewportFrame", { Position = UDim2.fromOffset(12, 42), Size = UDim2.new(1, -24, 0, 158), BackgroundColor3 = Color3.fromRGB(18, 16, 20), BackgroundTransparency = 0.25,
				Ambient = Color3.fromRGB(150, 140, 126), LightColor = Color3.fromRGB(255, 240, 214), LightDirection = Vector3.new(-1, -1.4, 1.6), ImageTransparency = if livre then 0 else 0.55, Parent = carta }, { Estilo.canto(8) })
			local peca = pasta and pasta:FindFirstChild(exercicio .. n)
			if peca and peca:IsA("BasePart") then
				local modelo = Instance.new("Model")
				local copia = peca:Clone()
				copia.Parent = modelo
				modelo.WorldPivot = CFrame.new(copia.Position)
				modelo:PivotTo(CFrame.identity)
				modelo.Parent = vista
				local camera = Instance.new("Camera")
				camera.FieldOfView = 30
				local d = modelo:GetExtentsSize().Magnitude * (if exercicio == "PedraAtlas" then 1.1 else 1.6)
				camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.18, -1).Unit * d, Vector3.zero)
				camera.Parent = vista
				vista.CurrentCamera = camera
				table.insert(amostras, modelo)
			end
			titulo({ Text = e.nome, Size = UDim2.new(1, -16, 0, 28), Position = UDim2.fromOffset(8, 208), TextSize = 20, TextColor3 = if livre then COR.texto else COR.apagado, Parent = carta })
			rotulo({ Text = if e.maximo == math.huge then `a partir de {Loja.formatar(e.minimo)} kg` else `{Loja.formatar(e.minimo)} a {Loja.formatar(e.maximo)} kg`, Size = UDim2.new(1, -16, 0, 20),
				Position = UDim2.fromOffset(8, 238), TextSize = 17, TextColor3 = if livre then COR.ouro else COR.apagado, Parent = carta })
			local frase = rotulo({ Text = e.frase, Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 262), TextSize = 15, Font = Estilo.FONTE_LEVE, TextColor3 = COR.apagado, Parent = carta })
			frase.TextWrapped = true
			if livre then
				botao({ Text = "TREINAR", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.new(1, -28, 0, 46), TextSize = 21, Parent = carta },
					if n == melhor then COR.verde else COR.bronze, function()
						fechar()
						evento:FireServer(exercicio, n)
					end)
			else
				local falta = rotulo({ Text = `Abre com {Loja.formatar(e.minimo)} kg de força`, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -26), Size = UDim2.new(1, -20, 0, 22), TextSize = 16, Parent = carta })
				falta.TextColor3 = COR.apagado
			end
		end
	end

	evento.OnClientEvent:Connect(function(exercicio: unknown)
		if typeof(exercicio) ~= "string" or not Estagios.FAMILIAS[exercicio] then
			return
		end
		mostrar(exercicio)
		if not aberta() then
			abrir()
		end
		-- gira as amostras enquanto está aberta; sai de perto (ou começa a treinar), fecha
		local lugar = Estagios.FAMILIAS[exercicio].lugar
		local minhas = amostras
		local giro = RunService.PreRender:Connect(function()
			local a = if exercicio == "PedraAtlas" then os.clock() * 0.7 else math.sin(os.clock() * 0.9) * 0.55
			for _, m in minhas do
				m:PivotTo(CFrame.Angles(0, a, 0))
			end
		end)
		task.spawn(function()
			while aberta() and nomeDaJanela.Text == Estilo.maiusculas(Estagios.FAMILIAS[exercicio].nome) do
				local personagem = player.Character
				local raiz = personagem and personagem:FindFirstChild("HumanoidRootPart")
				if not raiz or not raiz:IsA("BasePart") or (raiz.Position - lugar).Magnitude > LONGE or (personagem :: Model):GetAttribute("Exercicio") then
					fechar()
					break
				end
				task.wait(0.25)
			end
			giro:Disconnect()
		end)
	end)
end

return EstagiosTela
