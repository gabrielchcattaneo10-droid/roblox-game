--!strict
-- IDIOMAS: monta a LocalizationTable do jogo com src/shared/Textos.luau. A Roblox traduz sozinha todo texto de tela que
-- casa com uma linha dela, no idioma de cada jogador. (Nomes de produto e a página do jogo são traduzidos no Creator Hub.)

local LocalizationService = game:GetService("LocalizationService")

local Textos = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Textos"))

local tabela = Instance.new("LocalizationTable")
tabela.Name = "Textos"
tabela.SourceLocaleId = Textos.ORIGEM
local lista = {}
for _, e in Textos.ENTRADAS do
	table.insert(lista, { Key = e.chave, Context = "", Source = e.origem, Example = e.contexto, Values = { ["en-us"] = e.en } })
end
tabela:SetEntries(lista)
tabela.Parent = LocalizationService

return {}
