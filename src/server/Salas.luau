--!strict
-- SALAS: quem compete onde. Cada modalidade tem a arena de verdade (sala 0) e quantas cópias precisar (Complexo.SALAS),
-- criadas na hora no céu e apagadas quando a prova acaba. Assim a prova individual está sempre aberta: ninguém espera a
-- arena vagar, e a competição oficial não atrapalha quem treina.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Complexo = require(Shared:WaitForChild("Complexo"))
local Escadaria = require(Shared:WaitForChild("Escadaria"))

local Salas = {}

type Arena = { modelo: Model, uso: { [number]: Model } }
local arenas: { [string]: Arena } = {}

-- o modelo tem de ser completo (com o chão): é ele que se copia
function Salas.registrar(id: string, modelo: Model)
	arenas[id] = { modelo = modelo, uso = {} }
end

function Salas.desloca(id: string, k: number): Vector3
	return if id == "Escadaria" then Escadaria.sala(k) else Complexo.sala(k)
end

-- reserva a primeira sala livre; devolve o número e o modelo dela
function Salas.abrir(id: string): (number?, Model?)
	local a = arenas[id]
	for k = 0, Complexo.SALAS - 1 do
		-- (só no Studio: Workspace.SalaCheia faz de conta que a arena de verdade está ocupada, para testar as cópias)
		local cheia = k == 0 and RunService:IsStudio() and Workspace:GetAttribute("SalaCheia") == true
		if not a.uso[k] and not cheia then
			local m = a.modelo
			if k > 0 then
				m = a.modelo:Clone()
				m.Name = `{a.modelo.Name}_Sala{k}`
				for _, p in m:QueryDescendants("ProximityPrompt") do
					p:Destroy() -- (as entradas são só as da arena de verdade)
				end
				m:PivotTo(m:GetPivot() + Salas.desloca(id, k))
				m.Parent = Workspace
			end
			a.uso[k] = m
			return k, m
		end
	end
	return nil, nil
end

function Salas.fechar(id: string, k: number)
	local a = arenas[id]
	local m = a.uso[k]
	a.uso[k] = nil
	if k > 0 and m then
		m:Destroy()
	end
end

return Salas
