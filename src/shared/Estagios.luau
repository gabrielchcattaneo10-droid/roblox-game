--!strict
-- AS TRÊS FAMÍLIAS DO COMPLEXO DOS HERÓIS e os quatro estágios de cada uma. No mapa há UMA estação por família
-- (src/server/Herois.luau); quem chega escolhe a versão (src/client/EstagiosTela.luau) e o servidor confere e troca o
-- equipamento (src/server/Familias.luau). A aparência de cada versão fica em src/server/Academia.luau.
-- Um estágio abre quando a força do jogador naquele exercício (Pesos.forca) chega no peso mínimo dele; o peso vai até
-- o mínimo do seguinte (o último não tem limite).

local Estagios = {}

export type Estagio = { nome: string, minimo: number, maximo: number, passo: number, frase: string }
export type Familia = { nome: string, lugar: Vector3, estagios: { Estagio } }

local SEM_LIMITE = math.huge
-- a ordem é a do mapa, de oeste para leste
Estagios.ORDEM = { "EscudoAres", "ColunaHercules", "PedraAtlas" }
Estagios.CENTRO = Vector3.new(-188, 1, 32) -- meio do complexo, no lado sul do Pátio dos Deuses
Estagios.VAO = 16.5 -- de uma estação até a outra
Estagios.ROMANOS = { "I", "II", "III", "IV" }

Estagios.FAMILIAS = {
	EscudoAres = {
		nome = "Escudo de Ares",
		lugar = Estagios.CENTRO - Vector3.new(Estagios.VAO, 0, 0),
		estagios = {
			{ nome = "Escudo do Recruta", minimo = 10, maximo = 100, passo = 5, frase = "Madeira de carvalho com aro de bronze." },
			{ nome = "Escudo Espartano", minimo = 100, maximo = 500, passo = 5, frase = "O bronze da linha de frente." },
			{ nome = "Baluarte Negro", minimo = 500, maximo = 2500, passo = 25, frase = "Aço escuro que já parou exércitos." },
			{ nome = "Égide de Ares", minimo = 2500, maximo = SEM_LIMITE, passo = 100, frase = "Ouro em brasa, forjado para um deus." },
		},
	},
	ColunaHercules = {
		nome = "Coluna de Hércules",
		lugar = Estagios.CENTRO,
		estagios = {
			{ nome = "Coluna do Santuário", minimo = 40, maximo = 200, passo = 10, frase = "Calcário bruto de um altar antigo." },
			{ nome = "Coluna Dórica", minimo = 200, maximo = 1000, passo = 10, frase = "Mármore canelado de um templo." },
			{ nome = "Coluna de Pórfiro", minimo = 1000, maximo = 5000, passo = 50, frase = "Pedra vermelha dos palácios." },
			{ nome = "Pilar do Olimpo", minimo = 5000, maximo = SEM_LIMITE, passo = 250, frase = "Sustentava o salão dos deuses." },
		},
	},
	PedraAtlas = {
		nome = "Pedra de Atlas",
		lugar = Estagios.CENTRO + Vector3.new(Estagios.VAO, 0, 0),
		estagios = {
			{ nome = "Pedra do Viajante", minimo = 20, maximo = 200, passo = 10, frase = "A rocha que todos levantam primeiro." },
			{ nome = "Rocha Cingida", minimo = 200, maximo = 1000, passo = 10, frase = "Granito preso por aros de bronze." },
			{ nome = "Coração do Etna", minimo = 1000, maximo = 5000, passo = 50, frase = "Ainda guarda o fogo do vulcão." },
			{ nome = "Esfera Celeste", minimo = 5000, maximo = SEM_LIMITE, passo = 250, frase = "O céu que Atlas carrega nos ombros." },
		},
	},
} :: { [string]: Familia }

function Estagios.aberto(exercicio: string, n: number, forca: number): boolean
	local familia = Estagios.FAMILIAS[exercicio]
	local e = familia and familia.estagios[n]
	return e ~= nil and (n == 1 or forca >= e.minimo)
end

-- o mais alto que essa força já abriu
function Estagios.melhor(exercicio: string, forca: number): number
	local melhor = 1
	for n in Estagios.FAMILIAS[exercicio].estagios do
		if Estagios.aberto(exercicio, n, forca) then
			melhor = n
		end
	end
	return melhor
end

do -- conferência rápida
	for exercicio, f in Estagios.FAMILIAS do
		assert(#f.estagios == 4, "Estagios: quatro por família")
		for n = 2, 4 do
			assert(f.estagios[n].minimo == f.estagios[n - 1].maximo, "Estagios: faixa com buraco em " .. exercicio)
		end
	end
	assert(Estagios.melhor("PedraAtlas", 5) == 1 and Estagios.melhor("PedraAtlas", 1200) == 3, "Estagios: melhor")
end

return Estagios
