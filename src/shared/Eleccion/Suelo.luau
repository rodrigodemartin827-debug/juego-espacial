--!strict
--[[
	Suelo (Elección de bando): cuentas de la reaparición sobre el terreno, sin nada de Roblox (se prueban con Lune).

	La parte de Roblox (rayos, mover al personaje) está en client/Eleccion/Reaparicion. Aquí solo se decide:
	  Enterrado   ¿está la raíz del personaje por debajo de donde estaría de pie sobre ese suelo?
	  Destino     a qué altura (a lo largo del "arriba" del planeta) se pone al personaje sobre el suelo encontrado
]]

local Suelo = {}

--[[
	`alturaSobreSuelo` = cuánto está la raíz (HumanoidRootPart) por encima del terreno, medido a lo largo del "arriba"
	del planeta (negativo si el terreno está por encima de ella). De pie, en R6, vale `alturaRaiz` (3). Está enterrado
	si queda claramente por debajo: más de `tolerancia` studs.
]]
function Suelo.Enterrado(alturaSobreSuelo: number, alturaRaiz: number, tolerancia: number): boolean
	if alturaSobreSuelo ~= alturaSobreSuelo then
		return false -- sin dato (NaN): no se hace nada
	end
	return alturaSobreSuelo < alturaRaiz - tolerancia
end

-- Punto donde poner al personaje: `altura` studs sobre el punto de suelo `suelo`, a lo largo de `arriba` (unitario).
-- Vectores como listas { x, y, z }.
function Suelo.Destino(suelo: { number }, arriba: { number }, altura: number): { number }
	return { suelo[1] + arriba[1] * altura, suelo[2] + arriba[2] * altura, suelo[3] + arriba[3] * altura }
end

return Suelo
