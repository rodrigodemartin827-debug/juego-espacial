--!strict
--[[
	Superficie (Elección de bando): el relieve de los planetas de la pantalla de elección, como FUNCIONES PURAS.

	Los planetas se dibujan con esferas: una grande (el océano o la roca) y muchas "manchas", que son esferas metidas
	dentro del planeta de modo que solo asoma un casquete por encima de la superficie. Lo que se ve de cada mancha es
	ese casquete, y su tamaño depende de dos cosas: lo grande que es la esfera y lo mucho que sobresale. Por eso aquí no
	se pide el tamaño de la esfera, sino el del CASQUETE VISIBLE (en grados) y su altura: `TamanoParaCasquete`
	calcula la esfera que hace falta. (Antes se daba el tamaño de la esfera y los continentes salían diminutos.)

	Generadores (todo determinista: misma semilla, mismo planeta):
	  Continentes   cada continente es un racimo de manchas con un DEGRADADO por capas: costa (agua clara alrededor),
	                tierra, bosque y cumbres. Las capas interiores sobresalen más y tapan a las exteriores, así que el
	                color cambia por escalones del borde al centro, como un continente visto desde el espacio.
	  Nubes         capas de nubes a distintas alturas; cada capa gira por su cuenta (lo hace el cliente).
	  Grietas       líneas quebradas sobre la esfera (las grietas de lava del planeta de los monstruos).

	Sin nada de Roblox: devuelve tablas y listas { x, y, z }, y se prueba con Lune.
]]

local Azar = require(script.Parent.Parent.Utilidades.Azar)

export type Mancha = {
	Direccion: { number }, -- hacia dónde está, desde el centro del planeta (unitario)
	Tamano: number, -- radio de la ESFERA en fracción del radio del planeta
	Elevacion: number, -- cuánto sobresale su casquete (fracción del radio)
	Color: string,
	Material: string?,
	Transparencia: number?,
}

-- Una capa del degradado de un continente, del borde hacia el centro.
export type CapaContinente = {
	Color: string,
	Material: string?,
	Elevacion: number, -- fracción del radio: las capas interiores sobresalen más
	Escala: number, -- tamaño de su casquete respecto al de la mancha (la costa, mayor; las cumbres, menor)
	Proporcion: number, -- fracción de las manchas del continente que tienen esta capa (1 = todas)
}

export type ParametrosContinentes = {
	Semilla: number,
	Cantidad: number, -- continentes
	Manchas: { number }, -- { mínimo, máximo } de manchas por continente
	Casquete: { number }, -- { mínimo, máximo } del radio visible de cada mancha, en grados
	Dispersion: number, -- grados que se apartan las manchas del centro de su continente
	Capas: { CapaContinente },
}

export type CapaNubes = {
	Semilla: number,
	Cantidad: number,
	Casquete: { number }, -- grados
	Elevacion: number,
	Color: string,
	Transparencia: number,
	Vuelta: number, -- segundos por vuelta (lo usa el cliente)
	Eje: { number }, -- eje de giro (lo usa el cliente)
}

export type ParametrosGrietas = {
	Semilla: number,
	Cantidad: number,
	Segmentos: number, -- tramos de cada grieta
	Paso: number, -- grados que avanza cada tramo
	Zigzag: number, -- grados que puede torcerse en cada vértice
}

local Superficie = {}

-- ===== Vectores como listas { x, y, z } =====

local function normalizar(v: { number }): { number }
	local m = math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3])
	if m < 1e-9 then
		return { 0, 1, 0 }
	end
	return { v[1] / m, v[2] / m, v[3] / m }
end

local function cruz(a: { number }, b: { number }): { number }
	return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] }
end

local function punto(a: { number }, b: { number }): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

-- Dos vectores unitarios perpendiculares a `n` (una base del plano tangente).
local function tangentes(n: { number }): ({ number }, { number })
	local apoyo = if math.abs(n[2]) < 0.9 then { 0, 1, 0 } else { 1, 0, 0 }
	local u = normalizar(cruz(apoyo, n))
	local v = cruz(n, u)
	return u, v
end

-- Gira el punto `p` de la esfera unidad `angulo` radianes en la dirección tangente `t` (gran círculo).
local function avanzar(p: { number }, t: { number }, angulo: number): { number }
	local c, s = math.cos(angulo), math.sin(angulo)
	return normalizar({ p[1] * c + t[1] * s, p[2] * c + t[2] * s, p[3] * c + t[3] * s })
end

-- Dirección a `angulo` radianes de `centro`, hacia el rumbo `rumbo` (radianes) en su plano tangente.
local function alrededor(centro: { number }, rumbo: number, angulo: number): { number }
	local u, v = tangentes(centro)
	local t = {
		u[1] * math.cos(rumbo) + v[1] * math.sin(rumbo),
		u[2] * math.cos(rumbo) + v[2] * math.sin(rumbo),
		u[3] * math.cos(rumbo) + v[3] * math.sin(rumbo),
	}
	return avanzar(centro, t, angulo)
end

local function direccionAlAzar(azar: Azar.Azar): { number }
	local x, y, z = azar:Direccion()
	return { x, y, z }
end

-- ===== Casquetes =====

--[[
	Radio de la esfera (en fracción del radio del planeta) cuyo casquete visible mide `grados` de radio angular y
	sobresale `elevacion` (fracción del radio) por encima de la superficie.

	La esfera tiene su centro a 1 + elevacion − t del centro del planeta (así su punto más alto queda a 1 + elevacion),
	y debe cortar la superficie a `grados` del eje: sin²θ + (cosθ − 1 − elevacion + t)² = t². Despejando t sale la
	fórmula de abajo.
]]
function Superficie.TamanoParaCasquete(grados: number, elevacion: number): number
	local theta = math.rad(math.clamp(grados, 0.1, 89))
	local k = math.cos(theta) - 1 - math.max(elevacion, 1e-4)
	local s2 = math.sin(theta) ^ 2
	return -(s2 + k * k) / (2 * k)
end

-- Radio angular (grados) del casquete visible de una esfera de radio `tamano` que sobresale `elevacion`.
function Superficie.CasqueteVisible(tamano: number, elevacion: number): number
	local c = 1 + elevacion - tamano -- distancia del centro de la mancha al del planeta
	if c <= 1e-6 then
		return 90 -- la mancha envuelve medio planeta o más (no se usa así)
	end
	local x = (c * c + 1 - tamano * tamano) / (2 * c)
	return math.deg(math.acos(math.clamp(x, -1, 1)))
end

-- ===== Generadores =====

--[[
	Continentes: `Cantidad` racimos de manchas. `factor` (0..1) reduce el número de continentes en calidad baja.
	Devuelve las manchas ordenadas de las capas exteriores a las interiores.
]]
function Superficie.Continentes(p: ParametrosContinentes, factor: number?): { Mancha }
	local azar = Azar.nuevo(p.Semilla)
	local cantidad = math.max(1, math.floor(p.Cantidad * (factor or 1) + 0.5))
	local resultado: { Mancha } = {}
	local centros: { { number } } = {}

	for _ = 1, cantidad do
		-- Los continentes se reparten: se prueba varias veces hasta que el centro quede lejos de los demás.
		local centro = direccionAlAzar(azar)
		for _ = 1, 12 do
			local cerca = false
			for _, otro in centros do
				if punto(centro, otro) > math.cos(math.rad(p.Dispersion * 2.2)) then
					cerca = true
					break
				end
			end
			if not cerca then
				break
			end
			centro = direccionAlAzar(azar)
		end
		table.insert(centros, centro)

		local manchas = azar:Entero(p.Manchas[1], p.Manchas[2] or p.Manchas[1])
		for indice = 1, manchas do
			-- La primera mancha es el centro; las demás, alrededor, para que el contorno sea irregular.
			local direccion = if indice == 1
				then centro
				else alrededor(centro, azar:Entre(0, math.pi * 2), math.rad(azar:Entre(0.3, 1) * p.Dispersion))
			local casquete = azar:Entre(p.Casquete[1], p.Casquete[2] or p.Casquete[1])
			for orden, capa in p.Capas do
				-- Las capas parciales solo en las primeras manchas del racimo (el corazón del continente).
				if indice <= math.max(1, math.ceil(manchas * capa.Proporcion)) then
					table.insert(
						resultado,
						{
							Direccion = direccion,
							Tamano = Superficie.TamanoParaCasquete(casquete * capa.Escala, capa.Elevacion),
							Elevacion = capa.Elevacion,
							Color = capa.Color,
							Material = capa.Material,
							Transparencia = nil,
							_orden = orden,
						} :: any
					)
				end
			end
		end
	end

	-- De fuera adentro: así, al construirlas en este orden, las interiores quedan encima.
	table.sort(resultado, function(a: any, b: any)
		return a._orden < b._orden
	end)
	for _, mancha in resultado do
		(mancha :: any)._orden = nil
	end
	return resultado
end

-- Una capa de nubes: manchas blancas (o de niebla) repartidas al azar, todas a la misma altura.
function Superficie.Nubes(capa: CapaNubes, factor: number?): { Mancha }
	local azar = Azar.nuevo(capa.Semilla)
	local cantidad = math.max(1, math.floor(capa.Cantidad * (factor or 1) + 0.5))
	local resultado: { Mancha } = {}
	for _ = 1, cantidad do
		local casquete = azar:Entre(capa.Casquete[1], capa.Casquete[2] or capa.Casquete[1])
		table.insert(resultado, {
			Direccion = direccionAlAzar(azar),
			Tamano = Superficie.TamanoParaCasquete(casquete, capa.Elevacion),
			Elevacion = capa.Elevacion,
			Color = capa.Color,
			Material = nil,
			Transparencia = capa.Transparencia,
		})
	end
	return resultado
end

--[[
	Grietas: cada una es una lista de puntos de la esfera unidad, unidos por tramos de `Paso` grados que se tuercen
	al azar hasta `Zigzag` grados en cada vértice.
]]
function Superficie.Grietas(p: ParametrosGrietas, factor: number?): { { { number } } }
	local azar = Azar.nuevo(p.Semilla)
	local cantidad = math.max(1, math.floor(p.Cantidad * (factor or 1) + 0.5))
	local paso = math.rad(p.Paso)
	local resultado = {}
	for _ = 1, cantidad do
		local actual = direccionAlAzar(azar)
		local u, v = tangentes(actual)
		local rumbo = azar:Entre(0, math.pi * 2)
		local rumboVector = normalizar({
			u[1] * math.cos(rumbo) + v[1] * math.sin(rumbo),
			u[2] * math.cos(rumbo) + v[2] * math.sin(rumbo),
			u[3] * math.cos(rumbo) + v[3] * math.sin(rumbo),
		})
		local linea = { actual }
		for _ = 1, p.Segmentos do
			-- Se tuerce el rumbo dentro del plano tangente y se avanza un tramo.
			local giro = math.rad(azar:Entre(-p.Zigzag, p.Zigzag))
			local lateral = cruz(actual, rumboVector)
			rumboVector = normalizar({
				rumboVector[1] * math.cos(giro) + lateral[1] * math.sin(giro),
				rumboVector[2] * math.cos(giro) + lateral[2] * math.sin(giro),
				rumboVector[3] * math.cos(giro) + lateral[3] * math.sin(giro),
			})
			local siguiente = avanzar(actual, rumboVector, paso)
			-- El rumbo se transporta al punto nuevo (se quita la parte que apunta hacia fuera).
			local d = punto(rumboVector, siguiente)
			rumboVector = normalizar({
				rumboVector[1] - siguiente[1] * d,
				rumboVector[2] - siguiente[2] * d,
				rumboVector[3] - siguiente[3] * d,
			})
			actual = siguiente
			table.insert(linea, actual)
		end
		table.insert(resultado, linea)
	end
	return resultado
end

return Superficie
