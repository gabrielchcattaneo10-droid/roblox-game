-- Mundo falso do Roblox só para rodar Academia.construir fora do Studio e exportar as peças.
local V = {}
V.__index = V
local function v3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end
V.__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
V.__mul = function(a, b)
	if type(a) == "number" then return v3(a * b.X, a * b.Y, a * b.Z) end
	if type(b) == "number" then return v3(a.X * b, a.Y * b, a.Z * b) end
	return v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
V.__div = function(a, b) if type(b) == "number" then return v3(a.X / b, a.Y / b, a.Z / b) end return v3(a.X / b.X, a.Y / b.Y, a.Z / b.Z) end
Vector3 = { new = v3, one = v3(1, 1, 1), zero = v3(0, 0, 0) }

local C = {}
C.__index = C
local function cf(p, R) return setmetatable({ p = p, R = R }, C) end
local I3 = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
local function mm(A, B)
	local R = {}
	for i = 1, 3 do R[i] = {} for j = 1, 3 do R[i][j] = A[i][1] * B[1][j] + A[i][2] * B[2][j] + A[i][3] * B[3][j] end end
	return R
end
local function mv(A, v) return v3(A[1][1] * v.X + A[1][2] * v.Y + A[1][3] * v.Z, A[2][1] * v.X + A[2][2] * v.Y + A[2][3] * v.Z, A[3][1] * v.X + A[3][2] * v.Y + A[3][3] * v.Z) end
C.__mul = function(a, b)
	if getmetatable(b) == C then return cf(a.p + mv(a.R, b.p), mm(a.R, b.R)) end
	return a.p + mv(a.R, b)
end
CFrame = {
	new = function(x, y, z)
		if type(x) == "table" then return cf(x, I3) end
		return cf(v3(x or 0, y or 0, z or 0), I3)
	end,
	Angles = function(rx, ry, rz)
		local cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
		local Rx = { { 1, 0, 0 }, { 0, cx, -sx }, { 0, sx, cx } }
		local Ry = { { cy, 0, sy }, { 0, 1, 0 }, { -sy, 0, cy } }
		local Rz = { { cz, -sz, 0 }, { sz, cz, 0 }, { 0, 0, 1 } }
		return cf(v3(0, 0, 0), mm(mm(Rx, Ry), Rz))
	end,
}
CFrame.identity = CFrame.new()
Color3 = {
	fromRGB = function(r, g, b) return { R = r / 255, G = g / 255, B = b / 255 } end,
	new = function(r, g, b) return { R = r, G = g, B = b } end,
}
UDim2 = { fromScale = function() return {} end, new = function() return {} end }
Enum = setmetatable({}, { __index = function(_, k)
	return setmetatable({}, { __index = function(_, k2) return k .. "." .. k2 end })
end })
local todos = {}
local Inst = {}
Inst.__index = function(t, k)
	if Inst[k] then return Inst[k] end
	return rawget(t, "_p")[k]
end
Inst.__newindex = function(t, k, v)
	if k == "Parent" then
		local antigo = rawget(t, "_p").Parent
		if antigo then
			local f = rawget(antigo, "_f")
			for i, c in f do if c == t then table.remove(f, i) break end end
		end
		if v then table.insert(rawget(v, "_f"), t) end
	end
	rawget(t, "_p")[k] = v
end
function Inst:GetChildren() return table.clone(rawget(self, "_f")) end
function Inst:GetDescendants()
	local out = {}
	local function rec(x) for _, c in rawget(x, "_f") do table.insert(out, c) rec(c) end end
	rec(self)
	return out
end
function Inst:FindFirstChild(n) for _, c in rawget(self, "_f") do if c.Name == n then return c end end return nil end
function Inst:IsA(c) return rawget(self, "_p").ClassName == c or (c == "BasePart" and (self.ClassName == "Part" or self.ClassName == "WedgePart")) end
function Inst:Destroy() self.Parent = nil; rawget(self, "_p").destruido = true end
local function novo(classe)
	local t = setmetatable({ _p = { ClassName = classe, Name = classe }, _f = {} }, Inst)
	table.insert(todos, t)
	return t
end
Instance = { new = novo }
local servicos = {}
game = { GetService = function(_, n) servicos[n] = servicos[n] or novo(n) return servicos[n] end }
game.Workspace = game:GetService("Workspace")

local E = require("./env")
E.Vector3, E.CFrame, E.Color3, E.UDim2, E.Enum, E.Instance, E.game = Vector3, CFrame, Color3, UDim2, Enum, Instance, game
local Academia = require("./Academia")
local ok, err = pcall(Academia.construir)
print("construir:", ok, err)
-- exporta
local linhas = {}
local function noMundo(x)
	local p = x
	while p do
		if p == servicos.Workspace then return true end
		p = rawget(p, "_p").Parent
	end
	return false
end
for _, t in todos do
	local p = rawget(t, "_p")
	if (p.ClassName == "Part" or p.ClassName == "WedgePart" or p.ClassName == "SpawnLocation") and noMundo(t) and p.CFrame then
		local R = p.CFrame.R
		local c = p.Color or { R = 0.6, G = 0.6, B = 0.6 }
		table.insert(linhas, string.format("P|%s|%s|%s|%g,%g,%g|%g,%g,%g|%g,%g,%g,%g,%g,%g,%g,%g,%g|%g,%g,%g|%s|%g|%g",
			p.ClassName, p.Name, tostring(p.Shape or "Enum.PartType.Block"), p.Size.X, p.Size.Y, p.Size.Z, p.CFrame.p.X, p.CFrame.p.Y, p.CFrame.p.Z,
			R[1][1], R[1][2], R[1][3], R[2][1], R[2][2], R[2][3], R[3][1], R[3][2], R[3][3], c.R, c.G, c.B, tostring(p.Material or ""), p.Transparency or 0, p.Reflectance or 0))
	end
	if (p.ClassName == "PointLight" or p.ClassName == "Fire") and p.Parent and noMundo(t) then
		local pos = rawget(p.Parent, "_p").CFrame.p
		table.insert(linhas, string.format("L|%s|%g,%g,%g|%g|%g", p.ClassName, pos.X, pos.Y, pos.Z, p.Range or p.Size or 0, p.Brightness or 1))
	end
end
local L = rawget(servicos.Lighting, "_p")
table.insert(linhas, string.format("S|%g", L.ClockTime or 14))
print("pecas:", #linhas)
return linhas
