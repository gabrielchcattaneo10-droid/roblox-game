--!strict
-- ESCADARIA DO OLIMPO (as regras e a escada: src/shared/Escadaria.luau; a arena fixa: EscadariaObra.luau). É uma prova
-- como as outras: roda contra os corredores (individual) ou na Ascensão Mundial (oficial), pelo mesmo motor.
-- A subida é simulada por src/server/Marchas.luau com os MESMOS números para todos: nada do perfil entra na conta.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Escadaria"))
local Competicoes = require(script.Parent:WaitForChild("Competicoes")) :: any
local Marchas = require(script.Parent:WaitForChild("Marchas"))
local Olimpo = require(script.Parent:WaitForChild("Olimpo"))
local Salas = require(script.Parent:WaitForChild("Salas"))
local Obra = require(script.Parent:WaitForChild("EscadariaObra")) :: any

local Escadaria = {}

type Atleta = any
local COLUNAS = { "Metros", "Quedas" }

-- as raias enchem do meio para as pontas
local function raiaDe(k: number): number
	local meio = math.ceil(Config.MAXIMO / 2)
	return if k % 2 == 1 then meio - (k - 1) // 2 else meio + k // 2
end

function Escadaria.chegada(k: number): CFrame
	return Config.ponto(raiaDe(k), 0) + Config.PREPARO
end

function Escadaria.montar()
	local arena, prompt = Obra.construir()
	Salas.registrar("Escadaria", arena)
	prompt.Triggered:Connect(function(player: Player) -- o Portal do Olimpo, na praça: abre o painel dos eventos
		Olimpo.enviar(player, "Painel", { id = "Escadaria" })
	end)
end

local function medir(s: any)
	for _, a in s.atletas do
		local e = Marchas.estado(a.player)
		if e and e.dist > a.maior then -- a maior altura vale (escorregar depois não tira)
			a.maior, a.quando = e.dist, os.clock()
		end
		a.marca = math.floor(a.maior * 10 + 0.01) / 10
		a.celulas = { string.format("%.1f", a.maior), tostring(if e then e.quedas else 0) }
	end
	Competicoes.classificar(s.atletas, function(x: Atleta, y: Atleta)
		return x.quando < y.quando -- empate: quem chegou antes naquela altura
	end)
end

function Escadaria.rodar(s: any): { string }
	s.aoSair = function(a: Atleta)
		Marchas.parar(a.player)
	end
	for k, a in s.atletas do
		a.maior, a.quando = 0, 0
		Marchas.comecar(a.player, "escadaria", s.sala * 100 + raiaDe(k), Config.TRECHOS, "mundo")
	end
	medir(s)
	Competicoes.placar(s, COLUNAS)
	Competicoes.fase(s, s.titulo, `{Config.CARGA} kg para todos. Alterne A e D no ritmo`, Config.PREPARAR)
	task.wait(Config.PREPARAR - 3)
	Competicoes.contagem(s, "SUBA!")
	for _, a in s.atletas do
		Marchas.valer(a.player, true)
		if a.bot then
			Marchas.piloto(a.player, a.bot, a.player.rival.ritmo)
		end
	end
	Competicoes.fase(s, s.titulo, "Suba o máximo que conseguir", Config.DURACAO)
	local fim = os.clock() + Config.DURACAO
	while os.clock() < fim and #s.atletas > 0 do
		task.wait(1)
		medir(s)
		Competicoes.placar(s, COLUNAS)
	end
	-- da escada para o Terraço da Glória: os três primeiros no pódio, os outros em volta
	for k, a in table.clone(s.atletas) do
		Marchas.parar(a.player)
		Competicoes.levar(a.player, Obra.lugarFinal(k) + s.desloca)
	end
	return COLUNAS
end


return Escadaria
