--!strict
--[[
	Encuadre (Elección de bando): cálculos de cámara e interfaz que dependen del tamaño de la pantalla.

	Roblox fija el campo de visión VERTICAL de la cámara, así que en una pantalla estrecha (un móvil en vertical,
	una tableta 4:3) se vería menos escena a los lados y los planetas quedarían cortados. Aquí se calcula:

	  CampoParaContenido  el campo vertical que hace caber TODA la escena (planetas con su halo, sol, agujero negro,
	                      grieta y figuras) con un margen en cada borde, en cualquier proporción de pantalla. Las cajas
	                      de la escena salen de Eleccion/Config con CajasEscena.
	  Disposicion         cómo colocar la interfaz y a qué tamaño va la letra en cada pantalla (en móvil, la letra
	                      pequeña nunca baja de Config.Interfaz.Letra.MinimoMovil píxeles).

	Sin nada de Roblox: se prueba con Lune.
]]

local Encuadre = {}

-- Una caja que debe verse entera, en el sistema de la cámara (la cámara en el origen mirando hacia -Z).
export type Caja = {
	X: number,
	Y: number,
	Z: number, -- negativo: delante de la cámara
	MitadAncho: number,
	MitadAlto: number,
}

-- Márgenes, en fracción de la pantalla, que deben quedar libres en cada borde.
export type Margenes = { Lados: number, Arriba: number, Abajo: number }

--[[
	Campo de visión vertical (grados) con el que todas las `cajas` se ven enteras dejando libres los `margenes` de cada
	borde, en una pantalla de proporción `aspecto`. `giro` (grados) es cuánto puede girar la cámara a los lados (al
	resaltar un bando): se reserva ese hueco también. Se limita entre `minimo` y `maximo`.

	En coordenadas de pantalla (de −1 a 1), un punto (x, y, z) cae en x / (−z · tanV · aspecto) y en y / (−z · tanV).
	Para que quepa con un margen m a cada lado tiene que quedar dentro de ±(1 − 2m): de ahí cada condición de abajo.
]]
function Encuadre.CampoParaContenido(
	aspecto: number,
	cajas: { Caja },
	margenes: Margenes,
	giro: number,
	minimo: number,
	maximo: number
): number
	if aspecto ~= aspecto or aspecto <= 0 then
		aspecto = 16 / 9 -- tamaño de pantalla aún desconocido
	end
	local libreLados = math.max(1 - 2 * margenes.Lados, 0.05)
	local libreArriba = math.max(1 - 2 * margenes.Arriba, 0.05)
	local libreAbajo = math.max(1 - 2 * margenes.Abajo, 0.05)
	local holguraGiro = math.tan(math.rad(math.abs(giro)))
	local necesario = 0 -- tangente del medio campo vertical
	for _, caja in cajas do
		local distancia = math.max(-caja.Z, 1e-3)
		local lado = (math.abs(caja.X) + caja.MitadAncho) / distancia + holguraGiro
		necesario = math.max(necesario, lado / (aspecto * libreLados))
		local arriba = (caja.Y + caja.MitadAlto) / distancia
		if arriba > 0 then
			necesario = math.max(necesario, arriba / libreArriba)
		end
		local abajo = (caja.MitadAlto - caja.Y) / distancia
		if abajo > 0 then
			necesario = math.max(necesario, abajo / libreAbajo)
		end
	end
	return math.clamp(math.deg(2 * math.atan(necesario)), minimo, maximo)
end

-- Caja de una esfera (planeta, sol...) de centro `posicion` y radio `radio`.
local function caja(posicion: { number }, mitadAncho: number, mitadAlto: number, dy: number?): Caja
	return {
		X = posicion[1],
		Y = posicion[2] + (dy or 0),
		Z = posicion[3],
		MitadAncho = mitadAncho,
		MitadAlto = mitadAlto,
	}
end

-- Caja de una figura R6 (de piezas o con modelo): de los pies a la cabeza, con el brazo levantado incluido.
local function cajaFigura(f: any): Caja
	local e = f.Escala
	local estirar = f.Estiramiento or {}
	local function factor(pieza: string, eje: number): number
		local lista = estirar[pieza]
		return if lista then lista[eje] else 1
	end
	local mitadTorso = factor("Torso", 2) * e -- el torso mide 2 de alto: su mitad es 1 × estiramiento
	local pierna = 2 * factor("Right Leg", 2) * e
	local cabeza = 1.25 * factor("Head", 2) * e
	local brazo = 2 * factor("Right Arm", 2) * e
	local abajo = f.Posicion[2] - mitadTorso - pierna
	-- Arriba: la cabeza, o el brazo levantado (el humano saluda al resaltarlo), lo que llegue más alto.
	local arriba = f.Posicion[2] + mitadTorso + math.max(cabeza, brazo)
	local mitadAncho = (factor("Torso", 1) + factor("Right Arm", 1)) * e * 1.25
	if f.Modelo then
		-- Con modelo: sus pies en Posicion + Suelo y su altura total.
		local pies = f.Posicion[2] + f.Modelo.Suelo
		abajo = math.min(abajo, pies)
		arriba = math.max(arriba, pies + f.Modelo.Alto)
		mitadAncho = math.max(mitadAncho, f.Modelo.Alto * 0.3)
	end
	return {
		X = f.Posicion[1],
		Y = (arriba + abajo) / 2,
		Z = f.Posicion[3],
		MitadAncho = mitadAncho,
		MitadAlto = (arriba - abajo) / 2,
	}
end

--[[
	Las cajas de todo lo que tiene que verse entero en la escena, sacadas de Eleccion/Config. Los planetas cuentan
	con su halo y con el aumento al resaltarlos; el sol, con su corona (el resplandor exterior puede salirse: es luz).
]]
function Encuadre.CajasEscena(config: any): { Caja }
	local cajas: { Caja } = {}
	local aumento = config.Escena.EscalaResaltado
	for _, planeta in { config.PlanetaHumanos, config.PlanetaMonstruos } do
		local r = planeta.Radio * math.max(planeta.Halo.Escala, 1) * aumento
		table.insert(cajas, caja(planeta.Posicion, r, r))
	end
	local sol = config.Sol
	local rSol = sol.Radio * sol.Corona.Escala
	table.insert(cajas, caja(sol.Posicion, rSol, rSol))
	local agujero = config.AgujeroNegro
	local rDisco = agujero.DiscoExterior.Radio
	-- El disco se ve casi de canto: es ancho y bajo (más el horizonte de sucesos).
	local altoDisco = math.max(agujero.Radio, rDisco * math.sin(math.rad(math.abs(agujero.Inclinacion[1]) + 8)))
	table.insert(cajas, caja(agujero.Posicion, rDisco, altoDisco))
	local grieta = config.Grieta
	table.insert(cajas, caja(grieta.Posicion, grieta.Desvio * 2, grieta.Alto / 2))
	table.insert(cajas, cajaFigura(config.FiguraHumanos))
	table.insert(cajas, cajaFigura(config.FiguraMonstruos))
	return cajas
end

export type Disposicion = {
	Compacta: boolean, -- pantalla pequeña: textos y paneles más apretados
	Vertical: boolean, -- más alta que ancha (raro en Roblox, que juega en horizontal): los paneles se estrechan
	Movil: boolean, -- móvil (táctil, o pantalla pequeña): la letra pequeña no baja del mínimo de móvil
	Escala: number, -- multiplicador de los tamaños de la interfaz diseñados a 1280 x 720
	AnchoPanel: number, -- fracción del ancho de la pantalla que ocupa cada panel de bando
	LetraMinima: number, -- tamaño mínimo (píxeles) de cualquier texto
}

-- Tamaño de referencia: la interfaz está diseñada a 1280 x 720 píxeles.
local ALTO_REFERENCIA = 720
local ANCHO_REFERENCIA = 1280

-- Mínimos de letra si no se indican (ver Config.Interfaz.Letra).
local MINIMO_MOVIL = 14
local MINIMO_ORDENADOR = 13

--[[
	Cómo colocar la interfaz en una pantalla de `ancho` x `alto` píxeles. `tactil` = el dispositivo es táctil.
	Es móvil si es táctil o si la pantalla es pequeña (menos de 600 de ancho, o compacta). `letra` = { MinimoMovil,
	MinimoOrdenador } (opcional).
]]
function Encuadre.Disposicion(ancho: number, alto: number, tactil: boolean?, letra: any?): Disposicion
	ancho = math.max(ancho, 1)
	alto = math.max(alto, 1)
	local vertical = alto > ancho
	local escala = math.min(alto / ALTO_REFERENCIA, ancho / ANCHO_REFERENCIA)
	local compacta = alto < 500 or ancho < 900
	local movil = tactil == true or ancho < 600 or compacta
	local minimoMovil = if letra and letra.MinimoMovil then letra.MinimoMovil else MINIMO_MOVIL
	local minimoOrdenador = if letra and letra.MinimoOrdenador then letra.MinimoOrdenador else MINIMO_ORDENADOR
	return {
		Compacta = compacta,
		Vertical = vertical,
		Movil = movil,
		Escala = math.clamp(escala, if compacta then 0.62 else 0.75, 1.6),
		AnchoPanel = if vertical then 0.46 elseif compacta then 0.42 else 0.3,
		LetraMinima = if movil then minimoMovil else minimoOrdenador,
	}
end

--[[
	Tamaño en píxeles de un texto diseñado a `base` píxeles (en 1280 x 720): sigue la escala de la pantalla, pero nunca
	baja del mínimo de la disposición. Así en un móvil la letra pequeña sube al mínimo legible y los títulos siguen
	siendo proporcionales a la pantalla.
]]
function Encuadre.TamanoLetra(base: number, disposicion: Disposicion): number
	return math.max(math.floor(base * disposicion.Escala + 0.5), disposicion.LetraMinima)
end

return Encuadre
