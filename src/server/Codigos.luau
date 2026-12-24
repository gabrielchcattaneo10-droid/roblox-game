--!strict
-- CÓDIGOS de prêmio (aba "Códigos" da Loja). Os códigos NÃO ficam no projeto (o repositório é público): moram na
-- configuração "codigos" do Creator Hub, que só o servidor lê e que muda com o jogo no ar. Formato em docs/DISCORD.md:
--   { "NOME": { "rerolls": 3, "dinheiro": 10000, "ate": "2027-01-31" } }
-- "ate" é o último dia que vale (até a meia-noite de Brasília); sem "ate" não expira. Código vencido fica na lista:
-- é assim que a tela diz "expirou" em vez de "não existe". Cada jogador usa cada código uma vez (perfil.codigos).

local ConfigService = game:GetService("ConfigService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Premium = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Premium"))
local Dados = require(script.Parent:WaitForChild("Dados"))
local Entrega = require(script.Parent:WaitForChild("Entrega"))

local CHAVE = "codigos"
local INTERVALO = 1.5 -- segundos entre tentativas de um jogador (ninguém adivinha código no chute)
local MAIOR = 30 -- letras
local MEIA_NOITE_BRASILIA = 3 * 3600 -- UTC-3

local acao = Instance.new("RemoteFunction")
acao.Name = "CodigoAcao"
acao.Parent = ReplicatedStorage

local foto: any = nil -- a configuração carregada (ConfigSnapshot)
local function codigos(): { [string]: any }?
	if not foto then
		local ok, resultado = pcall(ConfigService.GetConfigAsync, ConfigService)
		if not ok then
			warn("[Codigos] configuração fora do ar:", resultado)
			return nil
		end
		if not foto then
			foto = resultado
			foto.UpdateAvailable:Connect(function()
				foto:Refresh()
			end)
		end
	end
	local lista = foto:GetValue(CHAVE)
	return if type(lista) == "table" then lista else {}
end

-- quando para de valer (nil = nunca); data escrita errada = já venceu, para não valer para sempre sem querer
local function fim(ate: any): number?
	if ate == nil then
		return nil
	end
	local ano, mes, dia = string.match(tostring(ate), "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
	local ok, data = pcall(function()
		return DateTime.fromUniversalTime(tonumber(ano) :: number, tonumber(mes) :: number, tonumber(dia) :: number)
	end)
	if not ano or not ok then
		warn(`[Codigos] data inválida: {ate} (use AAAA-MM-DD)`)
		return 0
	end
	return data.UnixTimestamp + 86400 + MEIA_NOITE_BRASILIA
end

local function conteudo(c: any): Premium.Conteudo
	local function n(campo: string): number?
		local v = c[campo]
		return if type(v) == "number" and v >= 1 and v < 1e9 then math.floor(v) else nil
	end
	local impulsos = {}
	for tipo, campo in { forca = "minutosForca", dinheiro = "minutosDinheiro", vigor = "minutosVigor" } do
		local minutos = n(campo)
		impulsos[tipo] = minutos and minutos * 60
	end
	return { dinheiro = n("dinheiro"), rerolls = n("rerolls"), invocacoes = n("invocacoes"), impulsos = impulsos }
end

local ultima: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(player: Player)
	ultima[player] = nil
end)

-- devolve: certo, mensagem, e o que ele ganhou (Premium.Conteudo, para a tela mostrar)
acao.OnServerInvoke = function(player: Player, digitado: unknown): (boolean, string?, Premium.Conteudo?)
	if typeof(digitado) ~= "string" or #digitado > 200 then
		return false, nil
	end
	local agora = os.clock()
	if agora - (ultima[player] or -INTERVALO) < INTERVALO then
		return false, "Calma! Tente de novo em um instante."
	end
	ultima[player] = agora
	local codigo = string.upper((string.gsub(digitado, "%s", "")))
	if codigo == "" then
		return false, "Digite um código primeiro."
	end
	local lista = codigos()
	local perfil = Dados.obter(player) -- (depois da espera acima)
	if not perfil then
		return false, "Carregando seus dados..."
	elseif not lista then
		return false, "Os códigos estão fora do ar. Tente daqui a pouco."
	end
	local c = if #codigo <= MAIOR then lista[codigo] else nil
	if type(c) ~= "table" then
		return false, "Esse código não existe. Confira se digitou certo."
	elseif perfil.codigos[codigo] then
		return false, "Você já usou esse código."
	end
	local acaba = fim(c.ate)
	if acaba and os.time() >= acaba then
		return false, "Esse código expirou."
	end
	local premio = conteudo(c)
	if #Premium.linhas(premio) == 0 then
		warn(`[Codigos] {codigo} não tem prêmio válido`)
		return false, "Esse código não existe. Confira se digitou certo."
	end
	-- marca ANTES de entregar: um segundo pedido no meio já encontra o código usado
	perfil.codigos[codigo] = true
	Entrega.dar(player, premio)
	task.spawn(Dados.salvarAgora, player)
	return true, "Código resgatado!", premio
end

return {}
