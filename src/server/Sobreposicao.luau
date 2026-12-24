--!strict
-- PEÇAS SOBREPOSTAS: duas faces no mesmo plano, à vista, piscam quando a câmera mexe (z-fighting). Roda uma
-- vez, com o mapa montado (main.server), em fatias para o servidor não engasgar: em cada par, a peça de face menor cresce ou encolhe FOLGA daquele lado (e do lado
-- oposto: o centro não sai do lugar, então soldas, animações e posições guardadas continuam valendo).
-- Confere caixas e cilindros (tampas e laterais); malhas não. Só mexe no que alguém consegue ver.
-- Para listar o que sobrou, no console do servidor:
--   print(require(game.ServerScriptService.Server.Sobreposicao).relatorio(workspace))

local Sobreposicao = {}

local TOLERANCIA = 0.0125 -- faces mais perto que isso piscam
local FOLGA = 0.03 -- e ficam a essa distância
local FATIA = 0.006 -- segundos de trabalho seguidos
local PASSADAS = 16 -- mexer numa peça pode encostar noutra: confere de novo
local CELULA = 6 -- grade para saber o que está escondido dentro de outra peça
local SEM_TEXTURA: { [Enum.Material]: boolean } = { [Enum.Material.SmoothPlastic] = true, [Enum.Material.Neon] = true, [Enum.Material.Glass] = true }

type Face = { p: Part, eixo: string, n: Vector3, d: number, c: Vector3, u: Vector3, hu: number, v: Vector3, hv: number, raio: number?, kn: string, kd: number }
type Cilindro = { p: Part, q: Vector3, e: Vector3, t: number, h: number, r: number, u: Vector3, l: Vector3 }
export type Par = { a: Part, b: Part, ea: string, eb: string, na: number, nb: number, dif: number, ponto: Vector3, n: Vector3, area: number }

local function chave(x: number, y: number, z: number): number
	return x * 73856093 + y * 19349663 + z * 83492791
end
local function chaveN(n: Vector3): string
	return `{math.round(n.X * 200)},{math.round(n.Y * 200)},{math.round(n.Z * 200)}`
end

local desde = 0
local function respirar()
	if os.clock() - desde > FATIA then
		task.wait()
		desde = os.clock()
	end
end

local function pecas(raiz: Instance): { Part }
	local lista = {}
	for _, d in raiz:GetDescendants() do
		if d:IsA("Part") and d.Transparency < 0.95 and d.Shape ~= Enum.PartType.Ball and not d:FindFirstChildWhichIsA("DataModelMesh") then
			local m = d:FindFirstAncestorOfClass("Model")
			if not (m and m:FindFirstChildOfClass("Humanoid")) then
				table.insert(lista, d)
			end
		end
	end
	return lista
end

local function dentro(p: Part, ponto: Vector3): boolean
	local o, h = p.CFrame:PointToObjectSpace(ponto), p.Size / 2
	if math.abs(o.X) >= h.X then
		return false
	elseif p.Shape == Enum.PartType.Cylinder then
		return Vector2.new(o.Y, o.Z).Magnitude < math.min(h.Y, h.Z)
	end
	return p.Shape == Enum.PartType.Block and math.abs(o.Y) < h.Y and math.abs(o.Z) < h.Z
end

-- os pares que piscam. "mexidas": só os que têm uma delas (nil = todos)
local function procurar(lista: { Part }, mexidas: { [Part]: boolean }?): { Par }
	local grade: { [number]: { Part } }, grandes: { Part } = {}, {}
	local baldes: { [string]: { Face } }, faces: { Face }, eixos: { [string]: { Cilindro } } = {}, {}, {}
	local function face(p: Part, eixo: string, n: Vector3, meia: number, u: Vector3, hu: number, v: Vector3, hv: number, raio: number?)
		local kn = chaveN(n)
		local c = p.Position + n * meia
		local d = n:Dot(c)
		local f: Face = { p = p, eixo = eixo, n = n, d = d, c = c, u = u, hu = hu, v = v, hv = hv, raio = raio, kn = kn, kd = math.floor(d / TOLERANCIA) }
		local k = kn .. "|" .. f.kd
		local balde = baldes[k]
		if balde then
			table.insert(balde, f)
		else
			baldes[k] = { f }
		end
		table.insert(faces, f)
	end
	for _, p in lista do
		respirar()
		local cf, s = p.CFrame, p.Size / 2
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		if p.Transparency < 0.05 then
			local ext = r:Abs() * s.X + u:Abs() * s.Y + l:Abs() * s.Z
			local lo, hi = (cf.Position - ext) / CELULA, (cf.Position + ext) / CELULA
			if (hi - lo).Magnitude < 20 then
				for x = math.floor(lo.X), math.floor(hi.X) do
					for y = math.floor(lo.Y), math.floor(hi.Y) do
						for z = math.floor(lo.Z), math.floor(hi.Z) do
							local k = chave(x, y, z)
							local g = grade[k]
							if g then
								table.insert(g, p)
							else
								grade[k] = { p }
							end
						end
					end
				end
			else
				table.insert(grandes, p)
			end
		end
		if p.Shape == Enum.PartType.Block then
			for _, sinal in { 1, -1 } do
				face(p, "X", r * sinal, s.X, u, s.Y, l, s.Z)
				face(p, "Y", u * sinal, s.Y, r, s.X, l, s.Z)
				face(p, "Z", l * sinal, s.Z, r, s.X, u, s.Y)
			end
		elseif p.Shape == Enum.PartType.Cylinder then
			local raio = math.min(s.Y, s.Z)
			face(p, "X", r, s.X, u, raio, l, raio, raio)
			face(p, "X", -r, s.X, u, raio, l, raio, raio)
			local e = if r.X + r.Y * 1.01 + r.Z * 1.02 < 0 then -r else r
			local q = cf.Position - e * e:Dot(cf.Position)
			local k = `{chaveN(e)}|{math.round(q.X * 5)},{math.round(q.Y * 5)},{math.round(q.Z * 5)}`
			eixos[k] = eixos[k] or {}
			table.insert(eixos[k], { p = p, q = q, e = e, t = e:Dot(cf.Position), h = s.X, r = raio, u = u, l = l })
		end
	end

	local function coberto(ponto: Vector3, a: Part, b: Part): boolean
		for _, p in grandes do
			if p ~= a and p ~= b and dentro(p, ponto) then
				return true
			end
		end
		for _, p in grade[chave(math.floor(ponto.X / CELULA), math.floor(ponto.Y / CELULA), math.floor(ponto.Z / CELULA))] or {} do
			if p ~= a and p ~= b and dentro(p, ponto) then
				return true
			end
		end
		return false
	end
	local function naFace(f: Face, ponto: Vector3): boolean
		local d = ponto - f.c
		local x, y = d:Dot(f.u), d:Dot(f.v)
		if f.raio then
			return x * x + y * y < (f.raio - 0.02) ^ 2
		end
		return math.abs(x) < f.hu - 0.015 and math.abs(y) < f.hv - 0.015
	end
	-- um ponto à vista da parte comum às duas faces, e a área dela
	local function visivel(a: Face, b: Face): (Vector3?, number)
		local dc = b.c - a.c
		local du, dv = dc:Dot(a.u), dc:Dot(a.v)
		local eu = math.abs(b.u:Dot(a.u)) * b.hu + math.abs(b.v:Dot(a.u)) * b.hv
		local ev = math.abs(b.u:Dot(a.v)) * b.hu + math.abs(b.v:Dot(a.v)) * b.hv
		local u0, u1 = math.max(-a.hu, du - eu), math.min(a.hu, du + eu)
		local v0, v1 = math.max(-a.hv, dv - ev), math.min(a.hv, dv + ev)
		if u1 - u0 < 0.03 or v1 - v0 < 0.03 then
			return nil, 0
		end
		for i = 0, 5 do
			for j = 0, 5 do
				local ponto = a.c + a.u * (u0 + (u1 - u0) * (i + 0.5) / 6) + a.v * (v0 + (v1 - v0) * (j + 0.5) / 6)
				if naFace(a, ponto) and naFace(b, ponto) and not coberto(ponto + a.n * 0.05, a.p, b.p) then
					return ponto, (u1 - u0) * (v1 - v0)
				end
			end
		end
		return nil, 0
	end
	local function interessa(a: Part, b: Part): boolean
		return (not mexidas or mexidas[a] or mexidas[b]) and not (a.Color == b.Color and a.Material == b.Material and SEM_TEXTURA[a.Material])
	end

	local pares: { Par } = {}
	for _, f in faces do
		respirar()
		for passo = 0, 1 do -- (o balde dele e o seguinte: o par do balde anterior já foi visto pelo outro)
			for _, g in baldes[`{f.kn}|{f.kd + passo}`] or {} do
				if g.p ~= f.p and (passo == 1 or f.d < g.d or (f.d == g.d and f.c.X + f.c.Y * 1.3 + f.c.Z * 1.7 + f.hu < g.c.X + g.c.Y * 1.3 + g.c.Z * 1.7 + g.hu))
					and math.abs(g.d - f.d) < TOLERANCIA and (f.c - g.c).Magnitude < f.hu + f.hv + g.hu + g.hv and interessa(f.p, g.p) then
					local ponto, area = visivel(f, g)
					if ponto then
						table.insert(pares, { a = f.p, b = g.p, ea = f.eixo, eb = g.eixo, na = f.hu * f.hv, nb = g.hu * g.hv, dif = f.d - g.d, ponto = ponto, n = f.n, area = area })
					end
				end
			end
		end
	end
	for _, l in eixos do -- cilindros de mesmo eixo e mesmo raio
		for i = 1, #l do
			for j = i + 1, #l do
				local a, b = l[i], l[j]
				if math.abs(a.r - b.r) < TOLERANCIA and (a.q - b.q).Magnitude < 0.02 and math.abs(a.t - b.t) < a.h + b.h - 0.03 and interessa(a.p, b.p) then
					local t0, t1 = math.max(a.t - a.h, b.t - b.h), math.min(a.t + a.h, b.t + b.h)
					for k = 0, 23 do
						local giro = k * math.pi / 3
						local lado = a.u * math.cos(giro) + a.l * math.sin(giro)
						local ponto = a.q + a.e * (t0 + (t1 - t0) * (k // 6 + 0.5) / 4) + lado * a.r
						if not coberto(ponto + lado * 0.05, a.p, b.p) then
							table.insert(pares, { a = a.p, b = b.p, ea = "R", eb = "R", na = a.h, nb = b.h, dif = a.r - b.r, ponto = ponto, n = lado, area = (t1 - t0) * a.r })
							break
						end
					end
				end
			end
		end
	end
	return pares
end

local function medida(p: Part, eixo: string): number
	return if eixo == "X" then p.Size.X elseif eixo == "Y" then p.Size.Y elseif eixo == "Z" then p.Size.Z else math.min(p.Size.Y, p.Size.Z)
end
local function engrossar(p: Part, eixo: string, quanto: number)
	p.Size += if eixo == "X" then Vector3.new(quanto, 0, 0) elseif eixo == "Y" then Vector3.new(0, quanto, 0) elseif eixo == "Z" then Vector3.new(0, 0, quanto) else Vector3.new(0, quanto, quanto)
end

-- afasta as faces; devolve quantas peças mudaram, quantos pares ainda piscam e a maior mudança
function Sobreposicao.corrigir(raiz: Instance): (number, number, string)
	local lista = pecas(raiz)
	local antes: { [Part]: Vector3 } = {}
	local conferir: { [Part]: boolean }? = nil
	local quantas, sobrou = 0, 0
	for passada = 1, PASSADAS + 1 do
		local pares = procurar(lista, conferir)
		sobrou = #pares
		if sobrou == 0 or passada > PASSADAS then
			break
		end
		-- numa passada, quem muda trava as vizinhas dela: num anel de pedras, uma muda e as do lado ficam
		local parada: { [Part]: boolean } = {}
		local proximas: { [Part]: boolean } = {}
		local vizinhas: { [Part]: { Part } } = {}
		for _, par in pares do
			proximas[par.a], proximas[par.b] = true, true
			vizinhas[par.a], vizinhas[par.b] = vizinhas[par.a] or {}, vizinhas[par.b] or {}
			table.insert(vizinhas[par.a], par.b)
			table.insert(vizinhas[par.b], par.a)
		end
		for _, par in pares do
			local p, eixo, d = par.b, par.eb, -par.dif -- d > 0: a face de "p" (a menor) está na frente
			local function andou(peca: Part): number
				return if antes[peca] then (peca.Size - antes[peca]):Abs():Dot(Vector3.one) / 2 else 0
			end
			-- (a que já mudou bastante fica quieta: aí é a vez da outra)
			local aCheia, bCheia = andou(par.a) > 1.5 * FOLGA, andou(par.b) > 1.5 * FOLGA
			if (if aCheia == bCheia then par.na < par.nb else bCheia) then
				p, eixo, d = par.a, par.ea, par.dif
			end
			if parada[p] then
				continue
			end
			-- a que já estava um pouco na frente continua na frente. Da segunda passada em diante só cresce: encolher e
			-- crescer faria peças em camadas se empurrarem sem fim
			local quanto = if passada == 1 and d <= -0.002 then -FOLGA - d else FOLGA - d
			if quanto < 0 and medida(p, eixo) + 2 * quanto < 0.03 then
				quanto = FOLGA - d
			end
			if not antes[p] then
				antes[p] = p.Size
				quantas += 1
			end
			engrossar(p, eixo, 2 * quanto)
			parada[p] = true
			for _, vizinha in vizinhas[p] do
				parada[vizinha] = true
			end
		end
		conferir = proximas
	end
	local maior, qual = 0, ""
	for p, tamanho in antes do
		local dif = (p.Size - tamanho):Abs() / 2
		local m = math.max(dif.X, dif.Y, dif.Z)
		if m > maior then
			maior, qual = m, p:GetFullName()
		end
	end
	return quantas, sobrou, string.format("%.2f stud em %s", maior, qual)
end

function Sobreposicao.relatorio(raiz: Instance, quantos: number?): string
	local pares = procurar(pecas(raiz))
	table.sort(pares, function(x, y)
		return x.area > y.area
	end)
	local linhas = { `{#pares} pares` }
	for i = 1, math.min(#pares, quantos or 60) do
		local p = pares[i]
		table.insert(linhas, string.format("área %.2f  dist %.3f  em %.1f, %.1f, %.1f  virada %.1f,%.1f,%.1f  %s x %s", p.area, math.abs(p.dif), p.ponto.X, p.ponto.Y, p.ponto.Z,
			p.n.X, p.n.Y, p.n.Z, p.a:GetFullName(), p.b:GetFullName()))
	end
	return table.concat(linhas, "\n")
end

return Sobreposicao
