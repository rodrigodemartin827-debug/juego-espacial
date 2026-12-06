--[[
	Pruebas de la pantalla de elección de bando (lo que se puede comprobar sin Studio):

	  - Flujo: cuándo se muestra la pantalla, que solo se pide UNA vez, que manda el servidor y que se puede
	    reintentar si el servidor no responde.
	  - Encuadre: que los dos planetas quepan en cualquier pantalla y que la interfaz se adapte.
	  - Grieta: que la forma sea estable (misma semilla, misma grieta) y no se salga de su sitio.
	  - Datos: textos de cada bando con sus ventajas, escena coherente y recetas de VFX válidas para el motor.

	Lo que hace el servidor al elegir (validación, guardado, protección del personaje) está en Integracion.
]]

local fs = require("@lune/fs")

local Entorno = require("../infraestructura/Entorno")

local function cargar(ruta: string)
	local entorno = Entorno.nuevo()
	return entorno.servidor.requerir(`ReplicatedStorage.Shared.{ruta}`)
end

local TIPOS = {
	Particulas = true,
	Onda = true,
	Esfera = true,
	Luz = true,
	Proyectil = true,
	Corte = true,
	Haz = true,
	Escombros = true,
	Crater = true,
	Tinte = true,
	Desenfoque = true,
	Zoom = true,
	Sacudida = true,
	Hitstop = true,
	Sonido = true,
}
local FASES = { Anticipacion = true, Lanzamiento = true, Impacto = true, Residuo = true, Golpeado = true }
-- La pantalla de elección solo pone estas dos anclas (ver client/Eleccion/Escena).
local ANCLAS = { Origen = true, Objetivo = true }
local PARA = { Lanzador = true, Golpeados = true, Implicados = true, Todos = true }
local MINIMOS = { Bajo = true, Medio = true, Alto = true }
local DE_PANTALLA = { Tinte = true, Desenfoque = true, Zoom = true, Sacudida = true, Hitstop = true }

local function esHex(texto: any): boolean
	return type(texto) == "string" and string.match(texto, "^#%x%x%x%x%x%x$") ~= nil
end

local function paraCadaCapa(Recetas, f)
	for nombre, receta in Recetas do
		for fase, capas in receta.Fases do
			for indice, capa in capas do
				f(nombre, fase, indice, capa)
			end
		end
	end
end

local function tiposDe(capas)
	local tipos = {}
	for _, capa in capas do
		tipos[capa.Tipo] = true
	end
	return tipos
end

return function(Marco)
	local Flujo = cargar("Eleccion.Flujo")
	local Encuadre = cargar("Eleccion.Encuadre")
	local Grieta = cargar("Eleccion.Grieta")
	local Superficie = cargar("Eleccion.Superficie")
	local Suelo = cargar("Eleccion.Suelo")
	local Texto = cargar("Utilidades.Texto")
	local Config = cargar("Eleccion.Config")
	local Textos = cargar("Eleccion.Datos.Textos")
	local Recetas = cargar("Eleccion.Datos.EfectosEleccion")
	local Bandos = cargar("Juego.Bandos")
	local Paleta = cargar("Combate.Datos.Paleta")
	local Recursos = cargar("Combate.Datos.Recursos")
	local Combate = cargar("Combate.Datos.EfectosVFX")
	local Naves = cargar("Naves.Datos.EfectosNave")

	local ESPERA = 8

	-- Un flujo que ya está mostrando la pantalla.
	local function flujoEnPantalla()
		local flujo = Flujo.nuevo(ESPERA)
		Marco.igual(Flujo.AlRecibirDatos(flujo, { Bando = "Ninguno" }), "Mostrar")
		return flujo
	end

	Marco.grupo("Elección de bando: cuándo se muestra", function()
		Marco.prueba("solo se muestra si los datos ya llegaron y el bando es Ninguno", function()
			Marco.verdadero(Flujo.DebeMostrar({ Bando = "Ninguno" }))
			Marco.falso(Flujo.DebeMostrar({ Bando = "Humanos" }))
			Marco.falso(Flujo.DebeMostrar({ Bando = "Monstruos" }))
			Marco.falso(Flujo.DebeMostrar(nil), "sin datos todavía no se sabe")
			Marco.falso(Flujo.DebeMostrar("Ninguno"), "basura")
		end)

		Marco.prueba("la primera vez (sin bando) se muestra la pantalla", function()
			local flujo = Flujo.nuevo(ESPERA)
			Marco.igual(flujo.Estado, "Esperando")
			Marco.falso(Flujo.PuedeElegir(flujo), "sin datos no se puede elegir")
			Marco.igual(Flujo.AlRecibirDatos(flujo, { Bando = "Ninguno" }), "Mostrar")
			Marco.igual(flujo.Estado, "Eligiendo")
			Marco.verdadero(Flujo.PuedeElegir(flujo))
		end)

		Marco.prueba("quien ya tiene bando no la ve nunca, aunque lleguen más datos", function()
			for _, bando in { "Humanos", "Monstruos" } do
				local flujo = Flujo.nuevo(ESPERA)
				Marco.igual(Flujo.AlRecibirDatos(flujo, { Bando = bando }), "Omitir")
				Marco.igual(flujo.Estado, "Terminado")
				Marco.igual(Flujo.AlRecibirDatos(flujo, { Bando = bando }), "Nada", "una vez decidido, no vuelve")
				Marco.falso(Flujo.Elegir(flujo, "Humanos", 0))
				Marco.falso(flujo.Mostrada)
			end
		end)

		Marco.prueba(
			"si el servidor le devuelve a Ninguno (comando de Studio), la pantalla sale otra vez desde cero",
			function()
				local flujo = flujoEnPantalla()
				Marco.verdadero(Flujo.Elegir(flujo, "Monstruos", 0))
				Marco.igual(Flujo.AlRecibirDatos(flujo, { Bando = "Monstruos" }), "Confirmar")
				Flujo.Terminar(flujo)

				Marco.igual(Flujo.AlRecibirDatos(flujo, { Bando = "Ninguno" }), "Mostrar")
				Marco.igual(flujo.Estado, "Eligiendo")
				Marco.igual(flujo.Pedido, nil)
				Marco.igual(flujo.Confirmado, nil)
				Marco.igual(flujo.Resaltado, nil)
				Marco.verdadero(Flujo.PuedeElegir(flujo))
				Marco.igual(Flujo.AlRecibirDatos(flujo, { Bando = "Ninguno" }), "Nada", "no se monta dos veces")
			end
		)

		Marco.prueba("datos repetidos sin bando no vuelven a montar la pantalla", function()
			local flujo = flujoEnPantalla()
			Marco.igual(Flujo.AlRecibirDatos(flujo, { Bando = "Ninguno" }), "Nada")
			Marco.igual(Flujo.AlRecibirDatos(flujo, nil), "Nada")
			Marco.igual(Flujo.AlRecibirDatos(flujo, "basura"), "Nada")
			Marco.igual(flujo.Estado, "Eligiendo")
		end)
	end)

	Marco.grupo("Elección de bando: elegir una sola vez", function()
		Marco.prueba("un clic pide el bando una sola vez; los siguientes no envían nada", function()
			local flujo = flujoEnPantalla()
			Marco.verdadero(Flujo.Elegir(flujo, "Monstruos", 10), "el primer clic se envía")
			Marco.igual(flujo.Estado, "Enviado")
			Marco.igual(flujo.Pedido, "Monstruos")
			Marco.falso(Flujo.Elegir(flujo, "Monstruos", 10.1), "doble clic")
			Marco.falso(Flujo.Elegir(flujo, "Humanos", 10.2), "cambiar de idea mientras se espera")
			Marco.falso(Flujo.PuedeElegir(flujo))
		end)

		Marco.prueba("solo se pueden pedir los bandos elegibles", function()
			local flujo = flujoEnPantalla()
			for _, malo in { "Ninguno", "Piratas", "", 1, true, { Bando = "Humanos" } } do
				Marco.falso(Flujo.Elegir(flujo, malo, 0), `no debería pedir {tostring(malo)}`)
			end
			Marco.igual(flujo.Estado, "Eligiendo")
		end)

		Marco.prueba("resaltar solo funciona mientras se elige y con bandos elegibles", function()
			local flujo = Flujo.nuevo(ESPERA)
			Marco.falso(Flujo.Resaltar(flujo, "Humanos"), "aún no hay pantalla")
			Flujo.AlRecibirDatos(flujo, { Bando = "Ninguno" })
			Marco.verdadero(Flujo.Resaltar(flujo, "Humanos"))
			Marco.falso(Flujo.Resaltar(flujo, "Humanos"), "ya estaba resaltado: no hay cambio")
			Marco.falso(Flujo.Resaltar(flujo, "Ninguno"))
			Marco.verdadero(Flujo.Resaltar(flujo, nil), "salir de los dos lados")
			Marco.esNil(flujo.Resaltado)
			Flujo.Elegir(flujo, "Monstruos", 0)
			Marco.falso(Flujo.Resaltar(flujo, "Humanos"), "esperando al servidor el resaltado no se mueve")
			Marco.igual(flujo.Resaltado, "Monstruos")
		end)

		Marco.prueba("la confirmación del servidor cierra la elección con su bando", function()
			local flujo = flujoEnPantalla()
			Flujo.Elegir(flujo, "Humanos", 0)
			local accion, bando = Flujo.AlRecibirDatos(flujo, { Bando = "Humanos" })
			Marco.igual(accion, "Confirmar")
			Marco.igual(bando, "Humanos")
			Marco.igual(flujo.Estado, "Confirmado")
			Marco.igual(Flujo.AlRecibirDatos(flujo, { Bando = "Humanos" }), "Nada", "solo se celebra una vez")
			Marco.falso(Flujo.Elegir(flujo, "Monstruos", 1))
		end)

		Marco.prueba("manda el servidor: si confirma otro bando, se muestra el suyo", function()
			local flujo = flujoEnPantalla()
			Flujo.Elegir(flujo, "Humanos", 0)
			local accion, bando = Flujo.AlRecibirDatos(flujo, { Bando = "Monstruos" })
			Marco.igual(accion, "Confirmar")
			Marco.igual(bando, "Monstruos")
			Marco.igual(flujo.Resaltado, "Monstruos")
		end)

		Marco.prueba("si el bando llega sin haberlo pedido desde la pantalla, también se cierra", function()
			local flujo = flujoEnPantalla()
			local accion, bando = Flujo.AlRecibirDatos(flujo, { Bando = "Humanos" })
			Marco.igual(accion, "Confirmar")
			Marco.igual(bando, "Humanos")
		end)

		Marco.prueba("si el servidor no responde a tiempo, se puede volver a elegir", function()
			local flujo = flujoEnPantalla()
			Flujo.Elegir(flujo, "Humanos", 100)
			Marco.falso(Flujo.RevisarEspera(flujo, 100 + ESPERA - 0.1), "todavía hay que esperar")
			Marco.verdadero(Flujo.RevisarEspera(flujo, 100 + ESPERA), "pasado el tiempo, se reabre")
			Marco.igual(flujo.Estado, "Eligiendo")
			Marco.esNil(flujo.Pedido)
			Marco.verdadero(Flujo.Elegir(flujo, "Monstruos", 120), "se puede pedir de nuevo")
			Marco.falso(Flujo.RevisarEspera(flujo, 121))
		end)

		Marco.prueba("terminar la pantalla impide cualquier acción", function()
			local flujo = flujoEnPantalla()
			Flujo.Terminar(flujo)
			Marco.falso(Flujo.Elegir(flujo, "Humanos", 0))
			Marco.falso(Flujo.Resaltar(flujo, "Humanos"))
			Marco.igual(Flujo.AlRecibirDatos(flujo, { Bando = "Humanos" }), "Nada")
		end)

		Marco.prueba("un solo clic (pulsar y soltar en el mismo lado) elige a la primera", function()
			local flujo = flujoEnPantalla()
			Marco.verdadero(Flujo.Pulsar(flujo, "Humanos"))
			Marco.igual(Flujo.Soltar(flujo, "Humanos"), "Humanos", "el primer clic ya elige")
			Marco.verdadero(Flujo.Elegir(flujo, "Humanos", 0))
			-- Si además llega el Activated del botón de Roblox, no se envía otra vez.
			Marco.falso(Flujo.Elegir(flujo, "Humanos", 0))
		end)

		Marco.prueba("pasar el ratón por encima antes del clic no se come el clic", function()
			local flujo = flujoEnPantalla()
			Flujo.Resaltar(flujo, "Monstruos") -- MouseEnter
			Flujo.Resaltar(flujo, nil) -- sale
			Flujo.Resaltar(flujo, "Monstruos") -- vuelve
			Marco.verdadero(Flujo.Pulsar(flujo, "Monstruos"))
			Marco.igual(Flujo.Soltar(flujo, "Monstruos"), "Monstruos")
		end)

		Marco.prueba("pulsar en un lado y soltar en el otro (o fuera) no elige nada", function()
			local flujo = flujoEnPantalla()
			Flujo.Pulsar(flujo, "Humanos")
			Marco.esNil(Flujo.Soltar(flujo, "Monstruos"))
			Flujo.Pulsar(flujo, "Humanos")
			Marco.esNil(Flujo.Soltar(flujo, nil))
			Marco.esNil(Flujo.Soltar(flujo, "Humanos"), "soltar sin haber pulsado no elige")
			Marco.igual(flujo.Estado, "Eligiendo")
		end)

		Marco.prueba("no se anota una pulsación si no se puede elegir o el bando no vale", function()
			local flujo = Flujo.nuevo(ESPERA)
			Marco.falso(Flujo.Pulsar(flujo, "Humanos"), "sin pantalla todavía")
			Flujo.AlRecibirDatos(flujo, { Bando = "Ninguno" })
			Marco.falso(Flujo.Pulsar(flujo, "Piratas"))
			Marco.falso(Flujo.Pulsar(flujo, "Ninguno"))
			Flujo.Pulsar(flujo, "Humanos")
			Flujo.Elegir(flujo, "Humanos", 0) -- p. ej. con Intro mientras el dedo seguía abajo
			Marco.esNil(Flujo.Soltar(flujo, "Humanos"), "esperando al servidor, soltar no hace nada")
		end)

		Marco.prueba("teclado y mando se mueven entre los bandos sin salirse", function()
			local orden = Config.Orden
			Marco.igual(Flujo.Vecino(orden, nil, -1), orden[1])
			Marco.igual(Flujo.Vecino(orden, nil, 1), orden[#orden])
			Marco.igual(Flujo.Vecino(orden, orden[1], 1), orden[2])
			Marco.igual(Flujo.Vecino(orden, orden[1], -1), orden[1], "no se sale por la izquierda")
			Marco.igual(Flujo.Vecino(orden, orden[#orden], 1), orden[#orden], "ni por la derecha")
			Marco.igual(Flujo.BandoDelLado(orden, 1), "Humanos", "los humanos van a la izquierda")
			Marco.igual(Flujo.BandoDelLado(orden, 2), "Monstruos")
		end)
	end)

	Marco.grupo("Elección de bando: encuadre en PC y móvil", function()
		local cam = Config.Camara
		local barras = if Config.Interfaz.BarrasCine then cam.AltoBarrasCine else 0
		local margenes =
			{ Lados = cam.Margenes.Lados, Arriba = cam.Margenes.Arriba + barras, Abajo = cam.Margenes.Abajo + barras }
		local cajas = Encuadre.CajasEscena(Config)
		local function campo(aspecto)
			return Encuadre.CampoParaContenido(
				aspecto,
				cajas,
				margenes,
				cam.GiroResaltado,
				cam.CampoMinimo,
				cam.CampoMaximo
			)
		end

		-- Dónde cae una caja en pantalla (de -1 a 1) con ese campo vertical y la cámara girada `giro` grados.
		local function enPantalla(caja, grados, aspecto, giro)
			local tanV = math.tan(math.rad(grados) / 2)
			local d = -caja.Z
			local desvio = math.tan(math.rad(giro))
			local izquierda = ((caja.X - caja.MitadAncho) / d - desvio) / (tanV * aspecto)
			local derecha = ((caja.X + caja.MitadAncho) / d + desvio) / (tanV * aspecto)
			local abajo = (caja.Y - caja.MitadAlto) / d / tanV
			local arriba = (caja.Y + caja.MitadAlto) / d / tanV
			return izquierda, derecha, abajo, arriba
		end

		Marco.prueba(
			"toda la escena se ve entera, con el margen pedido en cada borde, en cualquier pantalla",
			function()
				Marco.igual(#cajas, 7, "planetas, sol, agujero negro, grieta y las dos figuras")
				-- Monitores, portátiles, tabletas y móviles apaisados (Roblox se juega en horizontal).
				for _, aspecto in { 4 / 3, 16 / 10, 16 / 9, 19.5 / 9, 21 / 9, 2.4 } do
					local grados = campo(aspecto)
					Marco.verdadero(grados < cam.CampoMaximo, `aspecto {aspecto}: el campo llega al máximo y no cabe`)
					for indice, caja in cajas do
						local izquierda, derecha, abajo, arriba = enPantalla(caja, grados, aspecto, cam.GiroResaltado)
						local limiteLados = 1 - 2 * margenes.Lados + 1e-6
						Marco.verdadero(
							izquierda >= -limiteLados and derecha <= limiteLados,
							`aspecto {aspecto}: la caja {indice} se sale por un lado ({izquierda}, {derecha})`
						)
						Marco.verdadero(
							arriba <= 1 - 2 * margenes.Arriba + 1e-6,
							`aspecto {aspecto}: la caja {indice} se sale por arriba`
						)
						Marco.verdadero(
							abajo >= -(1 - 2 * margenes.Abajo) - 1e-6,
							`aspecto {aspecto}: la caja {indice} se sale por abajo`
						)
					end
				end
			end
		)

		Marco.prueba("la figura humana entra entera (antes la cortaba el borde izquierdo)", function()
			local humana = cajas[6]
			Marco.igual(humana.X, Config.FiguraHumanos.Posicion[1])
			for _, aspecto in { 16 / 9, 19.5 / 9 } do
				local izquierda = enPantalla(humana, campo(aspecto), aspecto, cam.GiroResaltado)
				Marco.verdadero(izquierda >= -(1 - 2 * cam.Margenes.Lados) - 1e-6, `aspecto {aspecto}: {izquierda}`)
			end
		end)

		Marco.prueba("el margen es de al menos el 5 % en todos los bordes", function()
			Marco.verdadero(cam.Margenes.Lados >= 0.05)
			Marco.verdadero(cam.Margenes.Arriba >= 0.05)
			Marco.verdadero(cam.Margenes.Abajo >= 0.05)
		end)

		Marco.prueba(
			"las pantallas estrechas abren el campo; los límites se respetan; tamaño desconocido, valor sano",
			function()
				Marco.verdadero(campo(4 / 3) > campo(16 / 9))
				Marco.verdadero(campo(16 / 9) >= campo(21 / 9))
				Marco.igual(
					Encuadre.CampoParaContenido(0.2, cajas, margenes, 0, 38, 80),
					80,
					"en vertical se limita al máximo"
				)
				local lejos = { { X = 0, Y = 0, Z = -1000, MitadAncho = 1, MitadAlto = 1 } }
				Marco.igual(
					Encuadre.CampoParaContenido(16 / 9, lejos, margenes, 0, 38, 80),
					38,
					"algo pequeño: el mínimo"
				)
				local porDefecto = campo(0 / 0)
				Marco.verdadero(porDefecto >= cam.CampoMinimo and porDefecto <= cam.CampoMaximo)
			end
		)

		Marco.prueba("la interfaz se adapta: compacta en móvil, normal en PC", function()
			local pc = Encuadre.Disposicion(1920, 1080, false, Config.Interfaz.Letra)
			Marco.falso(pc.Compacta)
			Marco.falso(pc.Movil)
			local movil = Encuadre.Disposicion(844, 390, true, Config.Interfaz.Letra)
			Marco.verdadero(movil.Compacta)
			Marco.verdadero(movil.Movil)
			local vertical = Encuadre.Disposicion(390, 844, true, Config.Interfaz.Letra)
			Marco.verdadero(vertical.Vertical)
			local enorme = Encuadre.Disposicion(7680, 4320)
			Marco.verdadero(enorme.Escala <= 1.6, "en una pantalla enorme no crece sin límite")
			local nada = Encuadre.Disposicion(0, 0)
			Marco.verdadero(nada.Escala > 0, "sin tamaño todavía no se rompe")
		end)
	end)

	Marco.grupo("Elección de bando: letra legible en móvil", function()
		local letra = Config.Interfaz.Letra
		-- Los tamaños de diseño de los textos pequeños de la interfaz (ventajas, debilidad, aviso, dificultad...).
		local PEQUENOS = { 13, 14, 15, 16, 17, 18, 20, 22 }

		Marco.prueba("en móvil ningún texto baja de 14 px (antes se quedaba en unos 8)", function()
			Marco.verdadero(letra.MinimoMovil >= 14)
			for _, pantalla in { { 844, 390 }, { 667, 375 }, { 568, 320 }, { 390, 844 }, { 1024, 768 } } do
				local d = Encuadre.Disposicion(pantalla[1], pantalla[2], true, letra)
				for _, base in PEQUENOS do
					local tamano = Encuadre.TamanoLetra(base, d)
					Marco.verdadero(tamano >= 14, `{pantalla[1]}x{pantalla[2]}: {base} -> {tamano} px`)
				end
			end
		end)

		Marco.prueba("una pantalla de menos de 600 de ancho cuenta como móvil aunque no sea táctil", function()
			local d = Encuadre.Disposicion(560, 700, false, letra)
			Marco.verdadero(d.Movil)
			Marco.verdadero(Encuadre.TamanoLetra(13, d) >= 14)
		end)

		Marco.prueba("ningún texto de la pantalla de elección tiene TextWrapped = false", function()
			local fuente = fs.readFile("src/client/Eleccion/Interfaz.luau")
			Marco.esNil(
				string.find(fuente, "TextWrapped = false", 1, true),
				"los títulos deben poder pasar a dos líneas"
			)
		end)

		Marco.prueba("en PC la letra sigue la escala de la pantalla y tampoco se queda diminuta", function()
			local grande = Encuadre.Disposicion(2560, 1440, false, letra)
			Marco.verdadero(Encuadre.TamanoLetra(17, grande) > 17, "en una pantalla grande crece")
			local pequena = Encuadre.Disposicion(1280, 720, false, letra)
			Marco.igual(Encuadre.TamanoLetra(17, pequena), 17, "a 1280 x 720, el tamaño de diseño")
			Marco.verdadero(
				Encuadre.TamanoLetra(13, Encuadre.Disposicion(960, 600, false, letra)) >= letra.MinimoOrdenador
			)
		end)

		Marco.prueba("los títulos escalan con la pantalla y su mínimo es el de la letra", function()
			for nombre, ajustes in Config.Interfaz.Titulos do
				Marco.verdadero(ajustes.AltoPantalla > 0 and ajustes.AltoPantalla < 0.2, `{nombre}: alto absurdo`)
				Marco.verdadero(ajustes.Maximo >= letra.MinimoMovil * 2, `{nombre}: un título debe poder ser grande`)
				-- En un móvil apaisado de 390 px de alto, la caja del título da para más que el mínimo.
				Marco.verdadero(
					390 * ajustes.AltoPantalla >= letra.MinimoMovil,
					`{nombre}: en móvil no cabe ni el mínimo`
				)
				-- Un título nunca puede quedar más pequeño que la letra normal (PROBADO EN STUDIO: salían diminutos).
				Marco.verdadero(ajustes.MinimoPx >= letra.MinimoMovil * 1.6, `{nombre}: alto mínimo demasiado bajo`)
			end
		end)
	end)

	Marco.grupo("Elección de bando: forma de la grieta", function()
		local g = Config.Grieta
		local function forma()
			return Grieta.nueva(g.Semilla, g.Puntos, g.Alto, g.Desvio, g.Temblor, g.VelocidadTemblor)
		end

		Marco.prueba("misma semilla, misma grieta; otra semilla, otra grieta", function()
			local a = Grieta.Puntos(forma(), 1.5)
			local b = Grieta.Puntos(forma(), 1.5)
			Marco.igualProfundo(a, b)
			local otra = Grieta.Puntos(Grieta.nueva(g.Semilla + 1, g.Puntos, g.Alto, g.Desvio, g.Temblor, 1), 1.5)
			local distintos = 0
			for indice = 1, #a do
				if math.abs(a[indice].X - otra[indice].X) > 1e-6 then
					distintos += 1
				end
			end
			Marco.verdadero(distintos > #a / 2)
		end)

		Marco.prueba("va de punta a punta, cerrada en las puntas y abierta en el medio", function()
			local puntos = Grieta.Puntos(forma(), 0)
			Marco.igual(#puntos, g.Puntos)
			Marco.verdadero(math.abs(puntos[1].Y + g.Alto / 2) < 1e-6, "punta de abajo")
			Marco.verdadero(math.abs(puntos[#puntos].Y - g.Alto / 2) < 1e-6, "punta de arriba")
			Marco.verdadero(math.abs(puntos[1].X) < 1e-6 and math.abs(puntos[#puntos].X) < 1e-6)
			local centro = puntos[math.ceil(#puntos / 2)]
			Marco.verdadero(centro.Grosor > puntos[1].Grosor, "más gruesa en el medio")
			for indice = 2, #puntos do
				Marco.verdadero(puntos[indice].Y > puntos[indice - 1].Y, "los vértices suben en orden")
			end
		end)

		Marco.prueba("es un zigzag de verdad y tiembla sin salirse de su sitio", function()
			local f = forma()
			local cambiosDeLado = 0
			local anterior = 0
			for _, x in f.Base do
				if anterior ~= 0 and (x > 0) ~= (anterior > 0) then
					cambiosDeLado += 1
				end
				anterior = x
			end
			Marco.verdadero(cambiosDeLado >= #f.Base / 2, `solo {cambiosDeLado} cambios de lado`)

			local maximo = Grieta.DesvioMaximo(f, 1.6)
			local cambia = false
			local inicial = Grieta.Puntos(f, 0)
			for t = 0, 20, 0.37 do
				local puntos = Grieta.Puntos(f, t, 1.6)
				for indice, punto in puntos do
					Marco.verdadero(math.abs(punto.X) <= maximo + 1e-6, "el zigzag se sale")
					if math.abs(punto.X - inicial[indice].X * 1.6) > 0.05 then
						cambia = true
					end
				end
			end
			Marco.verdadero(cambia, "la grieta debe moverse con el tiempo")
			Marco.verdadero(maximo * 2 < math.abs(Config.PlanetaHumanos.Posicion[1]), "no invade a los planetas")
		end)

		Marco.prueba("las ramas salen del centro hacia los dos lados y terminan finas", function()
			local ramas = Grieta.Ramas(g.Semilla, g.Ramas.Cantidad, g.Puntos, g.Ramas.Largo, g.Ramas.Puntos)
			Marco.igual(#ramas, g.Ramas.Cantidad)
			local izquierda, derecha = 0, 0
			local principal = Grieta.Puntos(forma(), 0)
			for _, rama in ramas do
				Marco.verdadero(rama.Desde >= 2 and rama.Desde <= g.Puntos - 1, "sale de un vértice interior")
				Marco.verdadero(rama.Largo >= g.Ramas.Largo[1] and rama.Largo <= g.Ramas.Largo[2])
				if math.cos(rama.Angulo) < 0 then
					izquierda += 1
				else
					derecha += 1
				end
				local puntos = Grieta.PuntosRama(rama, principal[rama.Desde], 0.5, 1)
				Marco.igual(#puntos, rama.Puntos + 1)
				Marco.verdadero(puntos[#puntos].Grosor < puntos[1].Grosor)
			end
			Marco.verdadero(izquierda > 0 and derecha > 0, "debe haber ramas a los dos lados")
		end)
	end)

	Marco.grupo("Elección de bando: datos", function()
		Marco.prueba("el orden de la pantalla son exactamente los bandos elegibles", function()
			Marco.igual(#Config.Orden, #Bandos.Elegibles)
			for _, bando in Bandos.Elegibles do
				Marco.verdadero(table.find(Config.Orden, bando) ~= nil, `falta {bando} en la pantalla`)
			end
		end)

		Marco.prueba("cada bando tiene nombre, lema, ventajas, debilidad y mensaje de bienvenida", function()
			for _, bando in Bandos.Elegibles do
				local t = Textos.Bandos[bando]
				Marco.distinto(t, nil, `faltan los textos de {bando}`)
				for _, campo in { "Nombre", "Lema", "Debilidad", "Confirmacion", "Dificultad" } do
					Marco.verdadero(type(t[campo]) == "string" and #t[campo] > 0, `{bando}: falta {campo}`)
				end
				Marco.verdadero(#t.Ventajas >= 3, `{bando}: pocas ventajas`)
				Marco.verdadero(esHex(t.Color) and esHex(t.ColorSuave), `{bando}: colores no válidos`)
			end
			Marco.distinto(Textos.Bandos.Humanos.Color, Textos.Bandos.Monstruos.Color, "cada lado su color")
			for _, campo in { "Titulo", "Subtitulo", "AyudaRaton", "AyudaTactil", "Esperando", "ErrorConfirmacion" } do
				Marco.verdadero(type(Textos[campo]) == "string" and #Textos[campo] > 0, `falta el texto {campo}`)
			end
		end)

		Marco.prueba("las ventajas dicen lo que dice el diseño del juego", function()
			local function todo(bando)
				return string.lower(
					table.concat(Textos.Bandos[bando].Ventajas, " ") .. " " .. Textos.Bandos[bando].Dificultad
				)
			end
			local humanos, monstruos = todo("Humanos"), todo("Monstruos")
			for _, palabra in { "tiendas", "materiales", "naves", "tecnolog", "fácil" } do
				Marco.contiene(humanos, palabra, "Humanos")
			end
			for _, palabra in { "fuerza", "agilidad", "vida" } do
				Marco.contiene(monstruos, palabra, "Monstruos")
			end
			Marco.contiene(string.lower(Textos.Bandos.Monstruos.Debilidad), "materiales")
		end)

		Marco.prueba("los colores de la escena son hexadecimales válidos", function()
			local malos = {}
			local function revisar(valor, ruta)
				if type(valor) == "table" then
					for clave, hijo in valor do
						revisar(hijo, `{ruta}.{tostring(clave)}`)
					end
				elseif type(valor) == "string" and string.sub(valor, 1, 1) == "#" and not esHex(valor) then
					table.insert(malos, `{ruta} = {valor}`)
				end
			end
			revisar(Config, "Config")
			Marco.igual(#malos, 0, table.concat(malos, "\n"))
		end)

		Marco.prueba("todo está delante de la cámara y las luces llegan a su planeta", function()
			for _, nombre in { "PlanetaHumanos", "PlanetaMonstruos", "Sol", "AgujeroNegro", "Grieta" } do
				Marco.verdadero(Config[nombre].Posicion[3] < 0, `{nombre} está detrás de la cámara`)
			end
			local function distancia(a, b)
				return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 + (a[3] - b[3]) ^ 2)
			end
			local luzSol = Config.Sol.Luz
			local luzAgujero = Config.AgujeroNegro.Luz
			Marco.verdadero(luzSol.Rango <= 60 and luzAgujero.Rango <= 60, "Roblox no deja luces de más de 60 studs")
			Marco.verdadero(
				distancia(luzSol.Posicion, Config.PlanetaHumanos.Posicion) < luzSol.Rango,
				"la luz del sol no llega al planeta humano"
			)
			Marco.verdadero(
				distancia(luzAgujero.Posicion, Config.PlanetaMonstruos.Posicion) < luzAgujero.Rango,
				"la luz del agujero negro no llega al planeta de los monstruos"
			)
		end)

		Marco.prueba("las figuras son R6: solo las seis piezas de un personaje R6", function()
			local R6 = { Head = true, Torso = true, ["Left Arm"] = true, ["Right Arm"] = true }
			R6["Left Leg"] = true
			R6["Right Leg"] = true
			for _, nombre in { "FiguraHumanos", "FiguraMonstruos" } do
				local figura = Config[nombre]
				local piezas = 0
				for pieza in figura.Colores do
					Marco.verdadero(R6[pieza], `{nombre}: '{pieza}' no es una pieza R6`)
					piezas += 1
				end
				Marco.igual(piezas, 6, `{nombre}: faltan piezas`)
				for pieza in figura.Estiramiento or {} do
					Marco.verdadero(R6[pieza], `{nombre}: '{pieza}' no es una pieza R6`)
				end
			end
		end)

		Marco.prueba("los tiempos son razonables y la espera del servidor es generosa", function()
			local t = Config.Tiempos
			for clave, valor in t do
				Marco.verdadero(type(valor) == "number" and valor >= 0 and valor < 30, `tiempo {clave} absurdo`)
			end
			Marco.verdadero(t.EsperaConfirmacion >= 3, "con mala conexión la confirmación tarda")
			local salida = t.Celebracion + t.FundidoSalida + t.NegroMantenido + t.FundidoVuelta
			Marco.verdadero(salida <= 7, `la vuelta al juego tarda demasiado ({salida} s)`)
			Marco.verdadero(t.EsperaMaximaDatos > t.EsperaConfirmacion)
		end)
	end)

	Marco.grupo("Elección de bando: efectos", function()
		Marco.prueba("existen todas las recetas que pide la pantalla y no chocan con otras", function()
			for _, bando in Bandos.Elegibles do
				for _, prefijo in { "Eleccion_Anticipar_", "Eleccion_Confirmar_", "Eleccion_Grieta_Resaltar_" } do
					Marco.distinto(Recetas[prefijo .. bando], nil, `falta {prefijo}{bando}`)
				end
			end
			Marco.distinto(Recetas.Eleccion_Grieta_Chispazo, nil)
			for nombre in Recetas do
				Marco.esNil(Combate[nombre], `'{nombre}' existe también en el combate`)
				Marco.esNil(Naves[nombre], `'{nombre}' existe también en las naves`)
			end
		end)

		Marco.prueba("paletas, fases, tipos, anclas, destinatarios y mínimos conocidos", function()
			for nombre, receta in Recetas do
				Marco.distinto(Paleta[receta.Paleta], nil, `{nombre}: paleta '{receta.Paleta}' inexistente`)
				for fase, capas in receta.Fases do
					Marco.verdadero(FASES[fase], `{nombre}: fase desconocida '{fase}'`)
					Marco.verdadero(#capas > 0, `{nombre}/{fase}: fase vacía`)
				end
			end
			paraCadaCapa(Recetas, function(nombre, fase, indice, capa)
				local donde = `{nombre}/{fase}[{indice}]`
				Marco.verdadero(TIPOS[capa.Tipo], `{donde}: tipo desconocido '{capa.Tipo}'`)
				for _, campo in { "Anclaje", "Desde", "Hasta" } do
					if capa[campo] ~= nil then
						Marco.verdadero(ANCLAS[capa[campo]], `{donde}: ancla '{capa[campo]}' que la pantalla no pone`)
					end
				end
				if capa.Para ~= nil then
					Marco.verdadero(PARA[capa.Para], `{donde}: destinatario desconocido`)
				end
				if capa.Minimo ~= nil then
					Marco.verdadero(MINIMOS[capa.Minimo], `{donde}: mínimo desconocido`)
				end
				if capa.Retraso ~= nil then
					Marco.verdadero(capa.Retraso >= 0 and capa.Retraso < 3, `{donde}: retraso absurdo`)
				end
				-- Los efectos de pantalla solo deben verse en el cliente que elige.
				if DE_PANTALLA[capa.Tipo] then
					Marco.igual(capa.Para, "Lanzador", `{donde}: un efecto de pantalla debe ser solo para quien elige`)
				end
			end)
		end)

		Marco.prueba("colores, texturas y sonidos existen", function()
			paraCadaCapa(Recetas, function(nombre, fase, indice, capa)
				local donde = `{nombre}/{fase}[{indice}]`
				local paleta = Paleta[Recetas[nombre].Paleta]
				for _, campo in { "Color", "ColorNucleo" } do
					local valor = capa[campo]
					local lista = if type(valor) == "table" then valor elseif valor ~= nil then { valor } else {}
					for _, color in lista do
						Marco.verdadero(paleta[color] ~= nil or esHex(color), `{donde}: color '{color}' desconocido`)
					end
				end
				if capa.Textura ~= nil then
					Marco.distinto(Recursos.Texturas[capa.Textura], nil, `{donde}: textura sin definir`)
				end
				if capa.Sonido ~= nil then
					Marco.distinto(Recursos.Sonidos[capa.Sonido], nil, `{donde}: sonido sin definir`)
				end
			end)
			Marco.distinto(Recursos.Sonidos.EleccionAmbiente, nil, "falta el sonido de ambiente de la grieta")
		end)

		Marco.prueba("nada que sature un móvil", function()
			paraCadaCapa(Recetas, function(nombre, fase, indice, capa)
				local donde = `{nombre}/{fase}[{indice}]`
				if capa.Tipo == "Particulas" then
					Marco.verdadero((capa.Cantidad or 0) <= 250, `{donde}: demasiadas partículas`)
					Marco.verdadero((capa.Tasa or 0) <= 200, `{donde}: demasiadas partículas por segundo`)
				elseif capa.Tipo == "Haz" then
					Marco.verdadero((capa.Segmentos or 8) <= 12 and (capa.Ramas or 0) <= 10, `{donde}: rayo cargado`)
				elseif capa.Tipo == "Luz" then
					local rango = if type(capa.Rango) == "table" then math.max(table.unpack(capa.Rango)) else capa.Rango
					Marco.verdadero((rango or 0) <= 60, `{donde}: Roblox no deja luces de más de 60 studs`)
				end
			end)
			local grieta = Config.Grieta
			Marco.verdadero(
				grieta.Motas.Tasa + grieta.Vacio.Tasa + grieta.Destellos.Tasa <= 120,
				"la grieta suelta demasiado"
			)
		end)

		Marco.prueba(
			"la confirmación es espectacular: todas las capas, varias etapas, y cada bando distinto",
			function()
				local principales = {}
				for _, bando in Bandos.Elegibles do
					local receta = Recetas[`Eleccion_Confirmar_{bando}`]
					local impacto = receta.Fases.Impacto
					local tipos = tiposDe(impacto)
					for _, requerido in
						{
							"Esfera",
							"Onda",
							"Luz",
							"Particulas",
							"Haz",
							"Tinte",
							"Sacudida",
							"Zoom",
							"Desenfoque",
							"Sonido",
						}
					do
						Marco.verdadero(tipos[requerido], `Eleccion_Confirmar_{bando}: falta una capa {requerido}`)
					end
					local escalonadas = 0
					for _, capa in impacto do
						if (capa.Retraso or 0) > 0 then
							escalonadas += 1
						end
					end
					Marco.verdadero(escalonadas >= 4, `{bando}: el estallido debe tener etapas`)
					Marco.verdadero(#impacto >= 20, `{bando}: solo {#impacto} capas`)
					Marco.distinto(receta.Fases.Residuo, nil, `{bando}: debe quedar algo flotando hasta el fundido`)
					principales[Paleta[receta.Paleta].Principal] = true
				end
				local distintos = 0
				for _ in principales do
					distintos += 1
				end
				Marco.igual(distintos, 2, "los dos bandos deben verse distintos")
				Marco.verdadero(tiposDe(Recetas.Eleccion_Confirmar_Monstruos.Fases.Impacto).Particulas)
			end
		)

		Marco.prueba("la anticipación recoge energía (implosión) y avisa con un temblor leve", function()
			for _, bando in Bandos.Elegibles do
				local capas = Recetas[`Eleccion_Anticipar_{bando}`].Fases.Anticipacion
				local implosion, sacudida = false, nil
				for _, capa in capas do
					if capa.Tipo == "Esfera" and capa.Diametro[1] > capa.Diametro[2] then
						implosion = true
					elseif capa.Tipo == "Sacudida" then
						sacudida = capa
					end
				end
				Marco.verdadero(implosion, `{bando}: la anticipación debe encoger, no estallar`)
				Marco.distinto(sacudida, nil)
				Marco.verdadero(
					sacudida.Intensidad < 3,
					"la anticipación tiembla poco: el golpe fuerte es al confirmar"
				)
			end
		end)
	end)
	Marco.grupo("Elección de bando: detalle de los planetas", function()
		local function angulo(a, b)
			local d = a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
			return math.deg(math.acos(math.clamp(d, -1, 1)))
		end
		local function largo(v)
			return math.sqrt(v[1] * v[1] + v[2] * v[2] + v[3] * v[3])
		end

		Marco.prueba("el casquete visible mide lo que se pide (los continentes ya no salen diminutos)", function()
			for _, caso in { { 8, 0.006 }, { 12, 0.02 }, { 15, 0.04 }, { 20, 0.03 }, { 4, 0.01 } } do
				local tamano = Superficie.TamanoParaCasquete(caso[1], caso[2])
				Marco.verdadero(tamano > 0 and tamano < 1.5, `tamaño absurdo {tamano}`)
				local visible = Superficie.CasqueteVisible(tamano, caso[2])
				Marco.verdadero(math.abs(visible - caso[1]) < 0.01, `pedía {caso[1]}°, se ve {visible}°`)
			end
		end)

		Marco.prueba("misma semilla, mismo planeta; y todas las direcciones son unitarias", function()
			for _, planeta in { Config.PlanetaHumanos, Config.PlanetaMonstruos } do
				local a = Superficie.Continentes(planeta.Continentes)
				local b = Superficie.Continentes(planeta.Continentes)
				Marco.igualProfundo(a, b)
				for _, mancha in a do
					Marco.verdadero(math.abs(largo(mancha.Direccion) - 1) < 1e-6)
				end
			end
		end)

		Marco.prueba(
			"los continentes tienen degradado: cada capa interior sobresale más y se ve más pequeña",
			function()
				for _, planeta in { Config.PlanetaHumanos, Config.PlanetaMonstruos } do
					local capas = planeta.Continentes.Capas
					Marco.verdadero(#capas >= 3, "un continente necesita al menos tres tonos")
					for indice = 2, #capas do
						Marco.verdadero(
							capas[indice].Elevacion > capas[indice - 1].Elevacion,
							"la capa interior debe asomar más"
						)
						Marco.verdadero(
							capas[indice].Escala < capas[indice - 1].Escala,
							"la capa interior debe ser menor"
						)
						Marco.distinto(capas[indice].Color, capas[indice - 1].Color, "cada capa, su color")
					end
					-- Las manchas salen ordenadas de fuera adentro (así las interiores quedan encima).
					local manchas = Superficie.Continentes(planeta.Continentes)
					local ultima = 0
					for _, mancha in manchas do
						Marco.verdadero(mancha.Elevacion >= ultima, "orden de capas")
						ultima = mancha.Elevacion
					end
				end
			end
		)

		Marco.prueba("los continentes se reparten por el planeta y se ven de un tamaño razonable", function()
			local p = Config.PlanetaHumanos.Continentes
			local manchas = Superficie.Continentes(p)
			Marco.verdadero(#manchas >= p.Cantidad * p.Manchas[1], "pocas manchas")
			for _, mancha in manchas do
				local visible = Superficie.CasqueteVisible(mancha.Tamano, mancha.Elevacion)
				Marco.verdadero(visible >= 2 and visible <= 30, `casquete de {visible}°`)
			end
		end)

		Marco.prueba("calidad baja: menos detalle, y un móvil no mueve cientos de piezas", function()
			for _, planeta in { Config.PlanetaHumanos, Config.PlanetaMonstruos } do
				local alto = #Superficie.Continentes(planeta.Continentes)
				local bajo = #Superficie.Continentes(planeta.Continentes, Config.Escena.DetalleBajo)
				Marco.verdadero(bajo < alto, "en calidad baja debe haber menos manchas")
				local total = alto + #planeta.Manchas
				for _, capa in planeta.CapasNubes do
					total += #Superficie.Nubes(capa)
				end
				if planeta.Grietas then
					local tramos = 0
					for _, linea in Superficie.Grietas(planeta.Grietas.Parametros) do
						tramos += #linea - 1
					end
					total += tramos * 2 -- núcleo y resplandor
				end
				Marco.verdadero(total <= 160, `demasiadas piezas en un planeta: {total}`)
			end
		end)

		Marco.prueba("el planeta humano tiene varias capas de nubes, a distintas alturas y ritmos", function()
			local capas = Config.PlanetaHumanos.CapasNubes
			Marco.verdadero(#capas >= 2)
			local alturas, vueltas = {}, {}
			for _, capa in capas do
				Marco.verdadero(capa.Transparencia > 0 and capa.Transparencia < 1, "las nubes son semitransparentes")
				alturas[capa.Elevacion] = true
				vueltas[capa.Vuelta] = true
				Marco.verdadero(#Superficie.Nubes(capa) >= 3)
			end
			local distintas = 0
			for _ in alturas do
				distintas += 1
			end
			Marco.igual(distintas, #capas, "cada capa a su altura")
		end)

		Marco.prueba("las grietas de lava son líneas continuas pegadas a la esfera", function()
			local datos = Config.PlanetaMonstruos.Grietas
			Marco.distinto(datos, nil, "el planeta de los monstruos debe tener grietas de lava")
			local lineas = Superficie.Grietas(datos.Parametros)
			Marco.igual(#lineas, datos.Parametros.Cantidad)
			for _, linea in lineas do
				Marco.igual(#linea, datos.Parametros.Segmentos + 1)
				for indice = 2, #linea do
					Marco.verdadero(math.abs(largo(linea[indice]) - 1) < 1e-6, "el punto se sale de la esfera")
					local paso = angulo(linea[indice - 1], linea[indice])
					Marco.verdadero(math.abs(paso - datos.Parametros.Paso) < 0.01, `tramo de {paso}°`)
				end
			end
			-- Por encima de todas las capas de roca, para que no queden tapadas.
			for _, capa in Config.PlanetaMonstruos.Continentes.Capas do
				Marco.verdadero(datos.Elevacion > capa.Elevacion, "las grietas quedan tapadas por la roca")
			end
		end)

		Marco.prueba(
			"cada planeta tiene contorno de atmósfera, halo y luz de halo; el monstruo, ceniza en órbita",
			function()
				for nombre, planeta in { Humanos = Config.PlanetaHumanos, Monstruos = Config.PlanetaMonstruos } do
					Marco.verdadero(planeta.Contorno.Transparencia < 1, `{nombre}: sin contorno`)
					Marco.verdadero(planeta.Halo.Transparencia < 1, `{nombre}: sin halo`)
					Marco.verdadero(planeta.LuzHalo.Brillo > 0 and planeta.LuzHalo.Rango <= 60, `{nombre}: luz de halo`)
				end
				local orbitas = Config.PlanetaMonstruos.Orbitas
				Marco.distinto(orbitas, nil, "faltan la ceniza y la energía oscura en órbita")
				Marco.verdadero(orbitas.Cantidad >= 3)
				Marco.verdadero(orbitas.Radio[1] > 1, "las brasas deben girar por fuera del planeta")
				Marco.verdadero(
					orbitas.Estela.Tasa * orbitas.Cantidad + orbitas.Polvo.Tasa <= 100,
					"demasiadas partículas"
				)
			end
		)
	end)

	Marco.grupo("Elección de bando: la grieta, lo más llamativo", function()
		Marco.prueba("es cian #3DF2FF con destellos blancos", function()
			local g = Config.Grieta
			Marco.igual(g.Capas[1].Color, "#3DF2FF", "el halo es cian")
			local blancos = 0
			for _, capa in g.Capas do
				if capa.Color == "#FFFFFF" then
					blancos += 1
				end
			end
			Marco.verdadero(blancos >= 2, "los bordes son blancos")
			Marco.igual(g.Luz.Color, "#3DF2FF")
			Marco.igual(g.Destellos.Color, "#FFFFFF")
			Marco.igual(Paleta.EleccionGrieta.Principal, "#3DF2FF")
			Marco.igual(Paleta.EleccionGrieta.Nucleo, "#FFFFFF")
		end)

		Marco.prueba("brilla más que nada en la escena y late de forma visible", function()
			local g = Config.Grieta
			local brilloMax = 0
			for _, capa in g.Capas do
				brilloMax = math.max(brilloMax, capa.Brillo or 0)
			end
			Marco.verdadero(brilloMax >= 5, "los bordes deben resplandecer con fuerza")
			Marco.verdadero(g.BrilloLatido >= 1, "el brillo debe al menos duplicarse en cada latido")
			Marco.verdadero(g.Capas[1].Pulso >= 0.5, "el halo debe latir de forma visible")
			Marco.verdadero(g.PeriodoLatido <= 1.5, "late a menudo")
			Marco.verdadero(g.Motas.Tasa >= 60, "partículas densas")
			local latido = Recetas.Eleccion_Grieta_Latido
			Marco.distinto(latido, nil, "falta el destello de cada latido")
			Marco.igual(latido.Paleta, "EleccionGrieta")
		end)
	end)

	Marco.grupo("Elección de bando: reaparición sobre el terreno", function()
		Marco.prueba("se coloca 5 studs por encima del suelo y espera un fotograma antes de soltarlo", function()
			local r = Config.Reaparicion
			Marco.igual(r.AlturaSobreSuelo, 5)
			Marco.verdadero(r.FotogramasEspera >= 1)
			Marco.verdadero(r.AlturaRayo > r.AlturaSobreSuelo, "el rayo debe salir por encima de la cabeza")
			Marco.verdadero(r.LargoRayo > r.AlturaRayo * 2, "el rayo debe llegar bastante por debajo del personaje")
		end)
	end)
	Marco.grupo("Elección de bando: mayúsculas con tilde", function()
		Marco.prueba("las tildes, la diéresis y la eñe pasan a mayúsculas (antes salía «MáS FáCIL»)", function()
			Marco.igual(Texto.Mayusculas("Más fácil para empezar"), "MÁS FÁCIL PARA EMPEZAR")
			Marco.igual(Texto.Mayusculas("áéíóú ñ ü"), "ÁÉÍÓÚ Ñ Ü")
			Marco.igual(Texto.Mayusculas("Estación Pingüino Año"), "ESTACIÓN PINGÜINO AÑO")
			Marco.igual(Texto.Mayusculas("YA EN MAYÚSCULAS"), "YA EN MAYÚSCULAS", "lo que ya está bien no cambia")
			Marco.igual(Texto.Mayusculas(""), "")
			Marco.igual(
				Textos.Mayusculas("más fácil"),
				"MÁS FÁCIL",
				"los textos de la elección tienen la misma función"
			)
		end)

		Marco.prueba("los textos de la pantalla quedan bien en mayúsculas", function()
			for bando, t in Textos.Bandos do
				local texto = Textos.Mayusculas(t.Dificultad)
				-- Una a una (en UTF-8 son dos bytes: un patrón [áé...] no sirve).
				for _, minuscula in { "á", "é", "í", "ó", "ú", "ñ", "ü" } do
					Marco.esNil(string.find(texto, minuscula, 1, true), `{bando}: queda «{minuscula}» en «{texto}»`)
				end
			end
			Marco.igual(Textos.Mayusculas(Textos.Bandos.Humanos.Dificultad), "MÁS FÁCIL PARA EMPEZAR")
		end)

		Marco.prueba("ningún texto de la interfaz usa string.upper (no sabe de tildes)", function()
			local malos = {}
			local function revisar(carpeta)
				for _, nombre in fs.readDir(carpeta) do
					local ruta = `{carpeta}/{nombre}`
					if fs.isDir(ruta) then
						revisar(ruta)
					elseif string.sub(nombre, -5) == ".luau" and ruta ~= "src/shared/Utilidades/Texto.luau" then
						for numero, linea in string.split(fs.readFile(ruta), "\n") do
							local codigo = string.match(linea, "^(.-)%-%-") or linea
							if
								string.find(codigo, "string.upper", 1, true) or string.find(codigo, ":upper()", 1, true)
							then
								table.insert(malos, `{ruta}:{numero}`)
							end
						end
					end
				end
			end
			revisar("src")
			Marco.igual(#malos, 0, `usa Texto.Mayusculas en: {table.concat(malos, ", ")}`)
		end)
	end)

	Marco.grupo("Elección de bando: la luz del juego vuelve como estaba", function()
		local fuente = fs.readFile("src/client/Eleccion/Iluminacion.luau")

		Marco.prueba("toda propiedad de luz que cambia la escena se guarda y se devuelve", function()
			local inicio = string.find(fuente, "local PROPIEDADES = {", 1, true)
			Marco.distinto(inicio, nil, "no se encuentra la lista PROPIEDADES")
			local lista = string.match(fuente, "local PROPIEDADES = (%b{})")
			for propiedad in Config.Iluminacion.Escena do
				Marco.verdadero(
					string.find(lista, `"{propiedad}"`, 1, true) ~= nil,
					`la escena cambia {propiedad} pero no se guarda para devolverla`
				)
			end
		end)

		Marco.prueba("la escena es de espacio negro: sin luz ambiente y con cielo propio sin sol ni luna", function()
			local escena = Config.Iluminacion.Escena
			Marco.igual(escena.Ambient, "#000000")
			Marco.igual(escena.OutdoorAmbient, "#000000")
			Marco.verdadero(Config.Iluminacion.Cielo.Estrellas > 0)
			Marco.contiene(fuente, "CelestialBodiesShown = false")
			-- Aparta el cielo y la atmósfera del juego (el cielo azul se colaba) y apaga las nubes.
			Marco.contiene(fuente, 'IsA("Sky")')
			Marco.contiene(fuente, 'IsA("Atmosphere")')
			Marco.contiene(fuente, '"Clouds"')
		end)

		Marco.prueba("los efectos que no se apagan son justo los de la escena y los de los VFX", function()
			local creados = {
				EleccionColor = "src/client/Eleccion/Bloqueo.luau",
				EleccionResplandor = "src/client/Eleccion/Escena.luau",
				VFX_Color = "src/client/VFX/Pantalla.luau",
				VFX_Blur = "src/client/VFX/Pantalla.luau",
			}
			Marco.igual(#Config.Iluminacion.EfectosPropios, 4)
			for _, nombre in Config.Iluminacion.EfectosPropios do
				local archivo = creados[nombre]
				Marco.distinto(archivo, nil, `{nombre}: ¿quién lo crea?`)
				Marco.contiene(fs.readFile(archivo), `"{nombre}"`, `{nombre} ya no se llama así en {archivo}`)
			end
		end)

		Marco.prueba("en la pantalla de elección solo Iluminacion escribe propiedades de Lighting", function()
			local malos = {}
			for _, nombre in fs.readDir("src/client/Eleccion") do
				if nombre ~= "Iluminacion.luau" then
					for numero, linea in string.split(fs.readFile(`src/client/Eleccion/{nombre}`), "\n") do
						local codigo = string.match(linea, "^(.-)%-%-") or linea
						if
							string.find(codigo, "Lighting%.[%w_]+%s*=[^=]")
							or string.find(codigo, "%(Lighting :: any%)%[")
						then
							table.insert(malos, `{nombre}:{numero}`)
						end
					end
				end
			end
			Marco.igual(#malos, 0, `cambian Lighting sin guardarlo: {table.concat(malos, ", ")}`)
			-- Y el servicio guarda antes de montar la escena y devuelve al desmontarla.
			local servicio = fs.readFile("src/client/Eleccion/ServicioEleccion.luau")
			Marco.contiene(servicio, "Iluminacion.Guardar")
			Marco.contiene(servicio, "Iluminacion.Restaurar")
		end)
	end)

	Marco.grupo("Elección de bando: no quedar enterrado al elegir deprisa", function()
		local r = Config.Reaparicion

		Marco.prueba("de pie sobre el suelo no está enterrado; por debajo del terreno, sí", function()
			Marco.falso(Suelo.Enterrado(r.AlturaRaiz, r.AlturaRaiz, r.Tolerancia), "de pie")
			Marco.falso(Suelo.Enterrado(r.AlturaRaiz + 6, r.AlturaRaiz, r.Tolerancia), "saltando")
			Marco.falso(
				Suelo.Enterrado(r.AlturaRaiz - r.Tolerancia * 0.5, r.AlturaRaiz, r.Tolerancia),
				"bajando un escalón"
			)
			Marco.verdadero(Suelo.Enterrado(0.5, r.AlturaRaiz, r.Tolerancia), "con las piernas dentro del terreno")
			Marco.verdadero(Suelo.Enterrado(-2, r.AlturaRaiz, r.Tolerancia), "solo asoma el gorro")
			Marco.falso(Suelo.Enterrado(0 / 0, r.AlturaRaiz, r.Tolerancia), "sin dato no se hace nada")
		end)

		Marco.prueba("se coloca 5 studs por encima del suelo, a lo largo del arriba del planeta", function()
			local d = Suelo.Destino({ 10, 20, 30 }, { 0, 1, 0 }, r.AlturaSobreSuelo)
			Marco.igualProfundo(d, { 10, 25, 30 })
			local inclinado = Suelo.Destino({ 0, 0, 0 }, { 0.6, 0.8, 0 }, 5)
			Marco.verdadero(math.abs(inclinado[1] - 3) < 1e-9 and math.abs(inclinado[2] - 4) < 1e-9)
			Marco.igual(r.AlturaSobreSuelo, 5)
		end)

		Marco.prueba(
			"espera al personaje y al terreno, y vigila después por si el servidor lo coloca tarde",
			function()
				Marco.verdadero(r.EsperaRaiz >= 5, "hay que esperar a que el personaje tenga raíz")
				Marco.verdadero(r.FotogramasCarga >= 2 and r.FotogramasCarga <= 5, "2 o 3 fotogramas para el terreno")
				Marco.verdadero(r.FotogramasEspera >= 1, "un fotograma antes de devolver los controles")
				Marco.verdadero(r.EsperaDesanclaje > 0)
				Marco.verdadero(
					r.Vigilancia >= 60,
					"generar el terreno sin hornear tarda unos 48 s: la vigilancia debe cubrirlo"
				)
				Marco.verdadero(r.IntervaloVigilancia >= 0.5 and r.IntervaloVigilancia <= 1)
				-- Recolocar a alguien de pie no debe ocurrir: lo que se le suma debe superar la tolerancia de "enterrado".
				Marco.falso(Suelo.Enterrado(r.AlturaSobreSuelo, r.AlturaRaiz, r.Tolerancia))
			end
		)
	end)
end
