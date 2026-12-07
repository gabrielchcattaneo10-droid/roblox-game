-- Módulo compartilhado: servidor e cliente podem usar.
local Hello = {}

function Hello.mensagem(origem: string): string
	return "Olá do " .. origem .. "! O Rojo está funcionando."
end

return Hello
