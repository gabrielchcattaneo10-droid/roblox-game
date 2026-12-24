--!strict
-- ENTREGA: o único caminho por onde um conteúdo (Premium.Conteudo) chega ao perfil, seja comprado, presente do dia ou
-- prêmio da comunidade. Também publica para a tela os atributos: Rerolls, Invocacoes, Bencaos ("Zeus=2,..."), Bencao,
-- Impulsos ("forca=900,..."), Visuais ("a,b"), Visual ("Halo=HaloSolar,..."), Passes e Presentes ("dia;passo;semanas").

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Bencaos = require(Shared:WaitForChild("Bencaos"))
local Premium = require(Shared:WaitForChild("Premium"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Economia = require(script.Parent:WaitForChild("Economia"))
local Efeitos = require(script.Parent:WaitForChild("Efeitos"))

local Entrega = {}

local function lista(t: { [string]: any }): string
	local partes = {}
	for k, v in t do
		table.insert(partes, if v == true then k else `{k}={v}`)
	end
	table.sort(partes)
	return table.concat(partes, ",")
end

function Entrega.publicar(player: Player)
	local perfil = Dados.obter(player)
	if not perfil then
		return
	end
	player:SetAttribute("Rerolls", perfil.rerolls)
	player:SetAttribute("Invocacoes", perfil.invocacoes)
	player:SetAttribute("Bencaos", lista(perfil.bencaos))
	player:SetAttribute("Bencao", perfil.bencao)
	local impulsos = {}
	for tipo, falta in perfil.impulsos do
		impulsos[tipo] = math.ceil(falta)
	end
	player:SetAttribute("Impulsos", lista(impulsos))
	player:SetAttribute("Visuais", lista(Efeitos.visuais(player)))
	player:SetAttribute("Visual", lista(perfil.visual))
	local passes = {}
	for _, p in Premium.LISTA do
		if p.tipo == "passe" and Efeitos.passe(player, p.id) then
			passes[p.id] = true
		end
	end
	player:SetAttribute("Passes", lista(passes))
	player:SetAttribute("Presentes", `{perfil.presentes.dia};{perfil.presentes.passo};{perfil.presentes.semanas}`)
end

-- com todas as bênçãos no máximo, as invocações que sobraram viram dinheiro
function Entrega.trocarSobras(player: Player)
	local perfil = Dados.obter(player)
	if perfil and perfil.invocacoes > 0 and #Bencaos.possiveis(perfil.bencaos) == 0 then
		local valor = perfil.invocacoes * Premium.TROCA_INVOCACAO
		perfil.invocacoes = 0
		Economia.darDinheiro(player, valor)
		Economia.notificar(player, `Todas as bênçãos no máximo: suas invocações viraram $ {valor}`, Color3.fromRGB(255, 214, 90))
	end
end

function Entrega.dar(player: Player, c: Premium.Conteudo)
	local perfil = Dados.obter(player)
	if not perfil then
		return
	end
	perfil.rerolls += c.rerolls or 0
	perfil.invocacoes += c.invocacoes or 0
	for tipo, segundos in c.impulsos or {} do
		perfil.impulsos[tipo] = (perfil.impulsos[tipo] or 0) + segundos
	end
	local dinheiro = c.dinheiro or 0
	local tem = Efeitos.visuais(player)
	for _, id in c.visuais or {} do
		if tem[id] then
			dinheiro += Premium.TROCA_VISUAL -- já tinha: vira dinheiro
		end
		perfil.visuais[id] = true
	end
	if dinheiro > 0 then
		Economia.darDinheiro(player, dinheiro)
	end
	Entrega.trocarSobras(player)
	Entrega.publicar(player)
	Dados.salvarEmBreve(player)
end

return Entrega
