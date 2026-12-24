--!strict
-- PREÇO E COMPRA COM ROBUX na tela. O preço vem da Roblox (é regional, por isso é lido aqui e não no servidor); o do
-- catálogo só aparece enquanto ela não responde. Comprar é um pedido ao servidor (src/server/Compras.luau).

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Premium = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Premium"))

local Robux = {}

Robux.SIMBOLO = utf8.char(0xE002) -- o símbolo do Robux das fontes da Roblox

local precos: { [string]: number } = {}
local ouvintes: { () -> () } = {}

function Robux.preco(p: Premium.Produto): number
	return precos[p.id] or p.robux
end

function Robux.texto(p: Premium.Produto): string
	return `{Robux.SIMBOLO} {Robux.preco(p)}`
end

-- aparece na loja? (sem ID só no Studio, para testar)
function Robux.disponivel(p: Premium.Produto): boolean
	return p.roblox ~= 0 or RunService:IsStudio()
end

function Robux.aoMudarPreco(fn: () -> ())
	table.insert(ouvintes, fn)
end

function Robux.comprar(p: Premium.Produto): (boolean, string?)
	local remoto = ReplicatedStorage:WaitForChild("LojaRobux") :: RemoteFunction
	local ok, certo, resposta = pcall(remoto.InvokeServer, remoto, "comprar", p.id)
	return ok and certo == true, if ok and typeof(resposta) == "string" then resposta else nil
end

task.spawn(function()
	local mudou = false
	for _, p in Premium.LISTA do
		if p.roblox ~= 0 then
			local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, p.roblox,
				if p.tipo == "passe" then Enum.InfoType.GamePass else Enum.InfoType.Product)
			if ok and type(info) == "table" and typeof(info.PriceInRobux) == "number" and info.PriceInRobux ~= precos[p.id] then
				precos[p.id] = info.PriceInRobux
				mudou = true
			end
		end
	end
	if mudou then
		for _, fn in ouvintes do
			fn()
		end
	end
end)

return Robux
