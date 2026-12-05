--!strict
--[[
	Texto: utilidades para textos en español.

	`string.upper` de Luau solo sabe de ASCII: las letras con tilde y la eñe (que en UTF-8 ocupan dos bytes) las deja
	como estaban. PROBADO EN STUDIO: la pantalla de elección mostraba "MáS FáCIL PARA EMPEZAR". `Mayusculas` pasa a
	mayúsculas también á é í ó ú ñ ü (y à è ì ò ù, por si acaso). Úsala SIEMPRE en lugar de string.upper para texto
	que lee el jugador.
]]

local Texto = {}

-- Minúscula -> mayúscula de las letras que string.upper no toca (todas ocupan dos bytes en UTF-8).
local ACENTUADAS: { [string]: string } = {
	["á"] = "Á",
	["é"] = "É",
	["í"] = "Í",
	["ó"] = "Ó",
	["ú"] = "Ú",
	["ñ"] = "Ñ",
	["ü"] = "Ü",
	["à"] = "À",
	["è"] = "È",
	["ì"] = "Ì",
	["ò"] = "Ò",
	["ù"] = "Ù",
}

-- `texto` en mayúsculas, con las tildes, la diéresis y la eñe bien convertidas.
function Texto.Mayusculas(texto: string): string
	local resultado = string.upper(texto)
	for minuscula, mayuscula in ACENTUADAS do
		resultado = string.gsub(resultado, minuscula, mayuscula)
	end
	return resultado
end

return Texto
