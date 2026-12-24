-- CONFERIR TRADUÇÃO: rodar no console do Studio com o jogo em teste (lado do cliente). Passa por todo texto que existe
-- na tela e no mapa e devolve os que ficariam em português para quem joga em inglês.
local tabela = game:GetService("LocalizationService"):WaitForChild("Textos")
local tradutor = tabela:GetTranslator("en-us")
local falta, vistos, total = {}, {}, 0
local function ver(o, t)
	if t == "" or vistos[t] or not string.find(t, "%a%a") then
		return
	end
	vistos[t] = true
	total += 1
	local ok, r = pcall(tradutor.Translate, tradutor, o, t)
	if not ok or r == t then
		table.insert(falta, t .. "   <" .. o:GetFullName():sub(-70) .. ">")
	end
end
for _, raiz in { game.Players.LocalPlayer.PlayerGui, workspace } do
	for _, o in raiz:GetDescendants() do
		if (o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox")) and o.AutoLocalize then
			ver(o, o.Text)
		elseif o:IsA("ProximityPrompt") then
			ver(o, o.ActionText)
			ver(o, o.ObjectText)
		end
	end
end
table.sort(falta)
return `{total} textos, {#falta} sem tradução:\n` .. table.concat(falta, "\n")
