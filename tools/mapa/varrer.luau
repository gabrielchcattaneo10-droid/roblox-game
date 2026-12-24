-- VARREDURA DO MUNDO para a carta do mapa (tools/mapa/carta.py). Mudou uma construção? Rodar no SERVIDOR de um teste do
-- Studio (com Workspace.SemSalvar = true), nunca no jogo: abre os telhados e solta um raio a cada meio stud, de cima para
-- baixo. Só leva uns 10 s. O resultado (_G.VarreC, em base64; _G.VarreP, a paleta) sai em pedaços de 98.000 letras.
-- Formato: 3 planos de 1744 x 2164 bytes, cada linha em relação à de cima: paleta (byte baixo e alto, por xor) e altura
-- ((y + 40) x 2, por diferença), comprimidos em Zstd. assets/mapa/mundo.npz guarda K (paleta), H (altura), pal e flora.
local X1, Z1, P, W, H = -326, -261, 0.5, 1744, 2164
local CORTE = { Academia = 11, Complexo = 9, Coliseu = 200, ArenaEscadaria = -1e9 } -- acima do chão: não entra (telhados)
local ABRIR = { "Telhado", "TetoCorredor", "CupulaAbside", "Camara%.Cupula", "Claraboia", "Forro", "Nuvem", "Limite", "TroncoColisao" }

local flora, fora = {}, {}
for nome, corte in CORTE do
	for i, p in workspace[nome]:GetDescendants() do
		if p:IsA("BasePart") then
			local caminho = p:GetFullName()
			local l = caminho:lower()
			local folha = p:IsA("MeshPart") and (l:find("oliveira") or l:find("cipreste") or l:find("jardim") or l:find("flora") or l:find("arbusto") or l:find("arvore"))
			if folha then
				table.insert(flora, string.format("%s;%.1f;%.1f;%.1f;%.1f;%.1f;%s", p.Parent.Name .. "/" .. p.Name, p.Position.X, p.Position.Y, p.Position.Z, p.Size.X, p.Size.Z, p.Color:ToHex()))
			end
			local chao = if nome == "Academia" and p.Position.Z < 178 then 1 else -15
			local cf, s = p.CFrame, p.Size / 2
			local meia = math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z
			local serve = not folha and p.Transparency < 0.6 and p.Position.Y - meia < chao + corte
			for _, n in ABRIR do
				serve = serve and not caminho:find(n)
			end
			p.CanQuery = serve
			if not serve then
				p.CanCollide = false -- (peça com colisão ignora o CanQuery)
			end
		end
		if i % 4000 == 0 then
			task.wait()
		end
	end
end
for _, player in game.Players:GetPlayers() do
	player.Character.HumanoidRootPart.Anchored = true
	table.insert(fora, player.Character)
end
task.wait(0.3)
local rp = RaycastParams.new()
rp.FilterType, rp.FilterDescendantsInstances, rp.IgnoreWater = Enum.RaycastFilterType.Exclude, fora, false
local n, terreno = W * H, workspace.Terrain
local b, indice, ordem, chaves = buffer.create(n * 4), {}, {}, {}
local pausa = os.clock()
for j = 0, H - 1 do
	for i = 0, W - 1 do
		local r = workspace:Raycast(Vector3.new(X1 + (i + 0.5) * P, 300, Z1 + (j + 0.5) * P), Vector3.new(0, -400, 0), rp)
		if r then
			local peca = r.Instance
			local k = peca ~= terreno and chaves[peca]
			if not k then
				local s
				if peca == terreno then
					s = `Terrain|{r.Material.Name}||`
				else
					local a = peca:GetFullName():split(".")
					s = `{peca.Color:ToHex()}|{peca.Material.Name}|{a[2] or ""}.{a[3] or ""}.{if #a > 4 then a[4] else ""}|{peca.Name}`
				end
				k = indice[s]
				if not k then
					table.insert(ordem, s)
					k = #ordem
					indice[s] = k
				end
				if peca ~= terreno then
					chaves[peca] = k
				end
			end
			local o = (j * W + i) * 2
			buffer.writeu16(b, o, k)
			buffer.writeu16(b, n * 2 + o, math.clamp(math.round((r.Position.Y + 40) * 2), 0, 255))
		end
	end
	if os.clock() - pausa > 0.25 then
		task.wait()
		pausa = os.clock()
	end
end
local o = buffer.create(n * 3)
for i = 0, n - 1 do
	local k, h, k2, h2 = buffer.readu16(b, i * 2), buffer.readu16(b, n * 2 + i * 2), 0, 0
	if i >= W then
		k2, h2 = buffer.readu16(b, (i - W) * 2), buffer.readu16(b, n * 2 + (i - W) * 2)
	end
	local x = bit32.bxor(k, k2)
	buffer.writeu8(o, i, x % 256)
	buffer.writeu8(o, n + i, x // 256)
	buffer.writeu8(o, n * 2 + i, (h - h2) % 256)
	if i % 400000 == 0 then
		task.wait()
	end
end
local E = game:GetService("EncodingService")
_G.VarreC, _G.VarreP, _G.VarreF = E:Base64Encode(E:CompressBuffer(o, Enum.CompressionAlgorithm.Zstd, 19)), ordem, flora
return `{buffer.len(_G.VarreC)} letras, {#ordem} cores, {#flora} plantas`
