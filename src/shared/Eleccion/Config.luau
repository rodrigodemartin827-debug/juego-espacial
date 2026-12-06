--!strict
--[[
	Config (Elección de bando): todo lo ajustable de la pantalla de la primera entrada, donde el jugador elige entre
	Humanos y Monstruos con la grieta en medio.

	Solo hay datos: números, textos, colores en hexadecimal "#RRGGBB" y vectores como listas { x, y, z }. Así se
	pueden cargar en las pruebas (fuera de Roblox) y retocar sin tocar el código.

	ESCENA. Todo se coloca en el sistema de la CÁMARA: la cámara está en { 0, 0, 0 } y mira hacia -Z; +X es la
	derecha de la pantalla y +Y arriba. La escena entera se monta lejos del mapa, en `Escena.Origen`, y solo existe
	en el cliente del jugador que elige (nadie más la ve).

	Los textos que lee el jugador están aparte, en Eleccion/Datos/Textos; los efectos, en Eleccion/Datos/EfectosEleccion.
]]

local Superficie = require(script.Parent.Superficie)

local Config = {}

-- ===== Reglas =====

-- Orden de los bandos en pantalla, de izquierda a derecha. Deben ser exactamente los de Bandos.Elegibles.
Config.Orden = { "Humanos", "Monstruos" }

-- Atributo (en el Player) que pone el servidor mientras el jugador está en la pantalla de elección. Mientras lo
-- tiene, su personaje está quieto (anclado) y protegido (ForceField invisible), y no puede usar habilidades.
Config.AtributoEligiendo = "EligiendoBando"

-- MODO DE PRUEBAS: en Studio (RunService:IsStudio()), la pantalla de elección sale CADA VEZ que se entra, aunque ya
-- se tenga bando (al cargar los datos, el bando vuelve a «Ninguno», como con el comando /reiniciarbando). En el juego
-- publicado no hace nada: allí sale solo la primera vez. Ponlo a false para probar en Studio con el bando guardado.
Config.ElegirBandoSiempreEnStudio = true

-- Atributo (en el Player, solo en su cliente) que pone la escena mientras está montada: desde que aparece hasta que
-- termina el fundido final, también después de que el servidor confirme. Mientras está, la cámara y la luz son de la
-- escena (la cámara del planeta redondo y el ambiente de los planetas se apartan).
Config.AtributoEnPantalla = "PantallaEleccion"

-- Nombre del ForceField invisible que protege al personaje mientras elige.
Config.NombreProteccion = "ProteccionEleccion"

-- Comando de chat, SOLO EN STUDIO, que devuelve el bando del jugador a "Ninguno" para volver a ver la pantalla
-- (ver Servicios/ServicioBandos). En el juego publicado no existe.
Config.ComandoReiniciarBando = "/reiniciarbando"

-- ===== Tiempos (segundos) =====

Config.Tiempos = {
	-- Fundido de entrada: de negro a la escena (o al juego, si el jugador ya tiene bando).
	FundidoEntrada = 1.2,
	-- Si los datos no llegan en este tiempo, se quita la cortina negra igualmente (el servidor ya habrá
	-- expulsado al jugador si no se pudieron cargar): nunca debe quedarse la pantalla en negro.
	EsperaMaximaDatos = 25,
	-- Tiempo máximo esperando a que el servidor confirme la elección. Pasado, se puede volver a elegir.
	EsperaConfirmacion = 8,
	-- Anticipación al hacer clic: el lado elegido "toma aire" antes de la confirmación.
	Anticipacion = 0.14,
	-- Desde la confirmación hasta que empieza el fundido a negro (lo que dura el espectáculo).
	Celebracion = 2.4,
	-- Fundido a negro, negro mantenido (se desmonta la escena) y fundido de vuelta al juego.
	FundidoSalida = 0.7,
	NegroMantenido = 0.35,
	FundidoVuelta = 1.1,
	-- Transición del resaltado al pasar el ratón por un lado.
	Resaltado = 0.35,
	-- Congelación (hitstop) de la escena en el instante de la confirmación.
	Congelacion = 0.09,
}

-- ===== Cámara =====

Config.Camara = {
	-- La escena entera (incluida la cámara) se monta aquí, lejos del mapa. Solo la ve este cliente.
	Origen = { 0, 2600, 26000 },
	-- Encuadre: el campo de visión se calcula en cada fotograma para que TODA la escena (planetas con su halo, sol,
	-- agujero negro, grieta y las dos figuras) se vea entera en cualquier pantalla, dejando libre esta fracción de
	-- la pantalla en cada borde (ver Eleccion/Encuadre). Arriba y abajo se suman las barras de cine (11 %).
	-- PROBADO EN STUDIO: con el encuadre anterior, solo por anchura a la distancia de los planetas, la figura humana
	-- (más cerca de la cámara) quedaba cortada por el borde izquierdo.
	Margenes = { Lados = 0.05, Arriba = 0.05, Abajo = 0.05 },
	AltoBarrasCine = 0.11, -- lo que tapan las barras de cine (VFX/Pantalla.Cine) arriba y abajo
	CampoMinimo = 38, -- grados (pantallas muy anchas)
	CampoMaximo = 80, -- grados (pantallas casi cuadradas o en vertical)
	-- Respiración: un vaivén lentísimo para que la imagen no parezca congelada. No la mueve el jugador.
	Vaiven = { Amplitud = 0.35, Periodo = 9 }, -- studs y segundos
	-- Al resaltar un lado, la cámara gira un poco hacia él.
	GiroResaltado = 2.2, -- grados
	Suavidad = 5, -- cuanto mayor, antes llega al giro deseado
}

-- ===== Escena =====

-- Cómo reacciona la escena al resaltar un lado.
Config.Escena = {
	-- Multiplicador de tamaño de los planetas al resaltarlos, y del lado contrario (se encoge un poco).
	EscalaResaltado = 1.07,
	EscalaApagado = 0.97,
	-- Brillo de las luces del lado no resaltado (fracción del normal).
	LuzApagada = 0.35,
	-- Al confirmar: golpe de escala del planeta elegido (y en lo que se asienta) y del lado que se apaga.
	EscalaGolpe = 1.22,
	EscalaElegido = 1.1,
	EscalaDescartado = 0.9,
	-- Fracción del camino hacia el planeta elegido que avanza la cámara durante la celebración.
	AcercamientoCamara = 0.22,
	-- Segundos mínimos entre dos rayos de "resaltar" (pasar el ratón de un lado a otro muy deprisa).
	EsperaRayoResaltar = 0.45,
	-- Polvo estelar delante del fondo (partículas por segundo en calidad alta).
	Polvo = { Tasa = 14, Color = "#BFD4FF" },
	-- En calidad baja, fracción de continentes, nubes y grietas que se dibujan.
	DetalleBajo = 0.55,
}

-- Una mancha fija de la superficie (los polos, por ejemplo). Se da el tamaño de su casquete VISIBLE en grados; la
-- esfera que hace falta la calcula Eleccion/Superficie.
export type Mancha = {
	Direccion: { number }, -- hacia dónde está, desde el centro del planeta
	Casquete: number, -- radio visible, en grados
	Elevacion: number, -- cuánto sobresale (fracción del radio)
	Color: string,
	Material: string?, -- "Plastico" (por defecto), "Neon", "Roca", "Hielo", "Arena", "Cesped", "Basalto", "Lava"
	Transparencia: number?,
}

export type Planeta = {
	Posicion: { number },
	Radio: number,
	Color: string, -- océano / roca base
	Material: string?,
	Eje: { number }, -- eje de giro
	VueltaSegundos: number, -- lo que tarda en dar una vuelta entera
	Continentes: Superficie.ParametrosContinentes, -- continentes o regiones, con degradado por capas
	Manchas: { Mancha }, -- manchas fijas (polos)
	CapasNubes: { Superficie.CapaNubes }, -- cada capa gira por su cuenta, a su altura
	Grietas: {
		Parametros: Superficie.ParametrosGrietas,
		Elevacion: number, -- fracción del radio (por encima de todas las capas de roca, para que se vean)
		Grosor: number, -- studs del núcleo
		Color: string,
		Brillo: { Grosor: number, Color: string, Transparencia: number }, -- resplandor alrededor (calidad media o más)
	}?,
	-- Contorno de atmósfera (Highlight): un borde fino de color alrededor del planeta y un velo muy tenue encima.
	Contorno: { Color: string, Transparencia: number, Relleno: string, TransparenciaRelleno: number },
	Atmosfera: { Color: string, Escala: number, Transparencia: number }, -- esfera de ForceField (1 = no se pone)
	Halo: { Color: string, Escala: number, Transparencia: number }, -- resplandor exterior (Neon muy transparente)
	-- Luz suave de halo: una PointLight entre el planeta y la cámara que ilumina su cara visible.
	LuzHalo: { Color: string, Brillo: number, Rango: number, Distancia: number },
	-- Partículas que orbitan el planeta (ceniza, energía): cuerpos que giran dejando estela y polvo que flota.
	Orbitas: {
		Cantidad: number,
		Radio: { number }, -- fracción del radio del planeta
		Vuelta: { number }, -- segundos por vuelta
		Tamano: number, -- studs
		Color: { string },
		Estela: { Tasa: number, Vida: { number }, Color: { string } },
		Polvo: { Tasa: number, Vida: { number }, Velocidad: { number }, Color: { string } },
	}?,
}

-- ----- Planeta de los Humanos: como la Tierra -----
-- Océano azul profundo: PROBADO EN STUDIO, con la luz nocturna de la escena el azul de antes (#1D63C9) se leía celeste.
Config.PlanetaHumanos = {
	Posicion = { -33, 3, -78 },
	Radio = 17,
	Color = "#0B2F6E",
	Material = "Plastico",
	Eje = { 0.18, 1, 0.08 },
	VueltaSegundos = 90,
	-- Continentes con degradado del borde al centro: agua clara de costa, praderas, bosques y montañas.
	Continentes = {
		Semilla = 11,
		Cantidad = 6,
		Manchas = { 3, 5 },
		Casquete = { 9, 15 },
		Dispersion = 14,
		Capas = {
			{ Color = "#1F64A8", Material = "Plastico", Elevacion = 0.006, Escala = 1.3, Proporcion = 1 }, -- costa
			{ Color = "#4F9446", Material = "Cesped", Elevacion = 0.02, Escala = 1, Proporcion = 1 }, -- pradera
			{ Color = "#2D6A33", Material = "Cesped", Elevacion = 0.03, Escala = 0.62, Proporcion = 0.7 }, -- bosque
			{ Color = "#8A7A58", Material = "Roca", Elevacion = 0.04, Escala = 0.32, Proporcion = 0.4 }, -- montaña
		},
	},
	Manchas = {
		-- Casquetes polares.
		{ Direccion = { 0, 1, 0 }, Casquete = 22, Elevacion = 0.035, Color = "#F2F7FF", Material = "Hielo" },
		{ Direccion = { 0.05, -1, 0.1 }, Casquete = 17, Elevacion = 0.035, Color = "#F2F7FF", Material = "Hielo" },
	},
	-- Tres capas de nubes a distintas alturas, cada una girando a su ritmo y sobre su propio eje.
	CapasNubes = {
		{
			Semilla = 21,
			Cantidad = 9,
			Casquete = { 8, 15 },
			Elevacion = 0.06,
			Color = "#FFFFFF",
			Transparencia = 0.2,
			Vuelta = 70,
			Eje = { 0.18, 1, 0.08 },
		},
		{
			Semilla = 22,
			Cantidad = 7,
			Casquete = { 10, 18 },
			Elevacion = 0.085,
			Color = "#EEF5FF",
			Transparencia = 0.45,
			Vuelta = 52,
			Eje = { 0.3, 1, -0.1 },
		},
		{
			Semilla = 23,
			Cantidad = 6,
			Casquete = { 6, 11 },
			Elevacion = 0.11,
			Color = "#FFFFFF",
			Transparencia = 0.62,
			Vuelta = 40,
			Eje = { -0.1, 1, 0.2 },
		},
	},
	Grietas = nil,
	Contorno = { Color = "#8FD3FF", Transparencia = 0.3, Relleno = "#5FB2FF", TransparenciaRelleno = 0.9 },
	-- Sin esfera de atmósfera (Transparencia 1): PROBADO EN STUDIO, la esfera de ForceField lavaba el planeta entero de
	-- celeste (el ForceField casi no hace caso a la transparencia). La atmósfera la hace el contorno.
	Atmosfera = { Color = "#7FC8FF", Escala = 1.09, Transparencia = 1 },
	Halo = { Color = "#5FB2FF", Escala = 1.22, Transparencia = 0.95 },
	LuzHalo = { Color = "#A8DCFF", Brillo = 0.7, Rango = 30, Distancia = 7 },
	Orbitas = nil,
} :: Planeta

-- ----- Planeta de los Monstruos: roca morada y roja, grietas de lava, niebla y ceniza -----
Config.PlanetaMonstruos = {
	Posicion = { 33, -1, -78 },
	Radio = 17,
	Color = "#140A1C",
	Material = "Basalto",
	Eje = { -0.25, 1, 0.1 },
	VueltaSegundos = 120,
	-- Regiones de roca: morado oscuro por fuera, rojo sangre y roca agrietada por dentro.
	Continentes = {
		Semilla = 31,
		Cantidad = 5,
		Manchas = { 3, 4 },
		Casquete = { 10, 16 },
		Dispersion = 14,
		Capas = {
			{ Color = "#2A0F33", Material = "Roca", Elevacion = 0.012, Escala = 1.25, Proporcion = 1 },
			{ Color = "#3B0F22", Material = "Basalto", Elevacion = 0.022, Escala = 0.9, Proporcion = 0.8 },
			{ Color = "#5A1424", Material = "Lava", Elevacion = 0.03, Escala = 0.45, Proporcion = 0.5 },
		},
	},
	Manchas = {},
	-- Bancos de niebla púrpura, más transparentes que las nubes humanas.
	CapasNubes = {
		{
			Semilla = 51,
			Cantidad = 6,
			Casquete = { 10, 16 },
			Elevacion = 0.05,
			Color = "#3A1450",
			Transparencia = 0.5,
			Vuelta = 95,
			Eje = { -0.25, 1, 0.1 },
		},
		{
			Semilla = 52,
			Cantidad = 5,
			Casquete = { 8, 14 },
			Elevacion = 0.075,
			Color = "#5A1430",
			Transparencia = 0.62,
			Vuelta = 68,
			Eje = { 0.2, 1, 0.25 },
		},
	},
	-- Grietas luminosas de lava: líneas quebradas de Neon con un resplandor rojo alrededor.
	Grietas = {
		Parametros = { Semilla = 41, Cantidad = 7, Segmentos = 6, Paso = 7, Zigzag = 35 },
		Elevacion = 0.04,
		Grosor = 0.45,
		Color = "#FFB25A",
		Brillo = { Grosor = 1.4, Color = "#FF2A1E", Transparencia = 0.55 },
	},
	Contorno = { Color = "#FF2A45", Transparencia = 0.3, Relleno = "#7A1FA0", TransparenciaRelleno = 0.9 },
	Atmosfera = { Color = "#B0204A", Escala = 1.08, Transparencia = 1 },
	Halo = { Color = "#7A1FA0", Escala = 1.24, Transparencia = 0.92 },
	LuzHalo = { Color = "#FF2A55", Brillo = 1.1, Rango = 30, Distancia = 7 },
	-- Ceniza y energía oscura orbitando: brasas que giran dejando estela, y polvo que flota alrededor.
	Orbitas = {
		Cantidad = 5,
		Radio = { 1.15, 1.45 },
		Vuelta = { 9, 16 },
		Tamano = 0.35,
		Color = { "#FF6A3A", "#B03BFF" },
		Estela = { Tasa = 10, Vida = { 1.5, 2.5 }, Color = { "#FF5A2A", "#5A1A6A" } },
		Polvo = { Tasa = 18, Vida = { 3, 5 }, Velocidad = { 0.5, 1.5 }, Color = { "#FF7A3A", "#3A1A40" } },
	},
} :: Planeta

-- ----- El sol de los Humanos (detrás de su planeta, arriba a la izquierda) -----
Config.Sol = {
	Posicion = { -78, 34, -150 },
	Radio = 7,
	Color = "#FFF4D6",
	Corona = { Color = "#FFC86B", Escala = 1.6, Transparencia = 0.75 },
	Resplandor = { Color = "#FFB347", Escala = 2.6, Transparencia = 0.92 },
	-- Luz que ilumina el planeta humano (una PointLight no llega más de 60 studs, por eso va cerca del planeta).
	Luz = { Posicion = { -58, 26, -60 }, Color = "#FFF1D8", Brillo = 1.3, Rango = 60 }, -- más, y el océano se quema
}

-- ----- El "sol" de los Monstruos: un agujero negro con disco de acreción -----
Config.AgujeroNegro = {
	Posicion = { 80, 30, -155 },
	Radio = 7.5,
	Inclinacion = { 16, 0, -14 }, -- grados: X = cuánto se ve el disco desde arriba, Z = ladeo
	Disco = { Radio = 19, Color = "#FF6A2A", Transparencia = 0.25 },
	DiscoExterior = { Radio = 25, Color = "#B0204A", Transparencia = 0.6 },
	Anillo = { Color = "#FFB36B", Escala = 1.12, Transparencia = 0.2 }, -- anillo de fotones (ForceField)
	Rafagas = { Cantidad = 14, Color = "#FFD2A6", Vuelta = 6 }, -- trozos de materia que giran en el disco
	-- Luz rojiza que recorta el planeta de los monstruos por detrás.
	Luz = { Posicion = { 58, 18, -98 }, Color = "#FF3A55", Brillo = 3.2, Rango = 55 },
}

-- ----- La grieta (en medio): el elemento más llamativo de la pantalla -----
-- Cian #3DF2FF con destellos blancos: el color de la energía del vacío, distinto del azul humano y del rojo monstruo.
Config.Grieta = {
	Posicion = { 0, 0, -70 },
	Alto = 56, -- de punta a punta (más alta, el encuadre tendría que abrirse y todo se vería más pequeño)
	Puntos = 22, -- vértices del zigzag (en calidad baja se usan la mitad)
	Desvio = 4.2, -- cuánto se aparta el zigzag del centro (en el medio; en las puntas, nada)
	Temblor = 0.7, -- cuánto ondula con el tiempo
	VelocidadTemblor = 1.6,
	Semilla = 7, -- forma del zigzag (cambiarla da otra grieta)
	-- Capas del trazo (cintas de luz que siempre miran a la cámara), de atrás adelante. Grosor en studs en el centro
	-- de la grieta (en las puntas, la mitad); Brillo > 1 hace que resplandezca (y sube con cada latido); Pulso = cuánto
	-- late el grosor; Emite = false para el vacío (negro, no suma luz). Lado = -1 / 1: es un borde, desplazado a ese
	-- lado del vacío. Minimo: nivel de calidad (VFX/Calidad) a partir del cual se dibuja.
	Capas = {
		{ Grosor = 9, Color = "#3DF2FF", Transparencia = 0.62, Brillo = 2.5, Pulso = 0.55 }, -- halo
		{ Grosor = 4, Color = "#3DF2FF", Transparencia = 0.3, Brillo = 3.5, Pulso = 0.4, Minimo = "Medio" },
		{ Grosor = 1.7, Color = "#010407", Transparencia = 0.02, Brillo = 0, Pulso = 0.2, Emite = false }, -- vacío
		{ Grosor = 0.45, Color = "#FFFFFF", Transparencia = 0, Brillo = 6, Pulso = 0.25, Lado = -1 }, -- bordes
		{ Grosor = 0.45, Color = "#FFFFFF", Transparencia = 0, Brillo = 6, Pulso = 0.25, Lado = 1 },
	},
	-- Cuánto sube el brillo de las capas en cada latido (1 = el doble en el pico).
	BrilloLatido = 1.2,
	-- Grietas secundarias que salen de la principal (halo y núcleo). No se dibujan en calidad baja.
	Ramas = {
		Cantidad = 7,
		Largo = { 5, 12 },
		Puntos = 4,
		Halo = { Grosor = 2.6, Color = "#3DF2FF", Transparencia = 0.5, Brillo = 2.5 },
		Nucleo = { Grosor = 0.45, Color = "#FFFFFF", Transparencia = 0, Brillo = 5 },
	},
	PeriodoLatido = 1.3, -- segundos entre latidos (en cada uno, un destello blanco: Eleccion_Grieta_Latido)
	-- Luz cian del centro.
	Luz = { Color = "#3DF2FF", Brillo = 4, Rango = 50 },
	-- Partículas que salen de la grieta (por segundo, en calidad alta; se reducen con VFX/Calidad).
	Motas = { Tasa = 80, Color = { "#FFFFFF", "#3DF2FF", "#1AA8C8" } },
	Destellos = { Tasa = 8, Color = "#FFFFFF" }, -- chispas blancas grandes y breves
	Vacio = { Tasa = 10, Color = "#010407" }, -- jirones oscuros: el vacío que se escapa
	-- Cada cuánto salta un chispazo de energía (receta Eleccion_Grieta_Chispazo).
	IntervaloChispazo = { 0.6, 1.5 },
}

-- ----- Las figuras de cada bando (R6, en primer plano, abajo) -----
export type Figura = {
	Posicion: { number },
	Escala: number, -- 1 = tamaño de un personaje R6 (5 studs)
	GiroY: number, -- grados (hacia dónde mira)
	Colores: { [string]: string }, -- por pieza R6: Head, Torso, "Left Arm", "Right Arm", "Left Leg", "Right Leg"
	Material: string,
	Estiramiento: { [string]: { number } }?, -- multiplicadores de tamaño por pieza (los monstruos, más largos)
	Ojos: { Color: string, Tamano: number }?, -- dos ojos de Neon
	Visor: { Color: string }?, -- visor de casco (los humanos)
	Inclinacion: number?, -- grados de inclinación de la cabeza
	Luz: { Desplazamiento: { number }, Color: string, Brillo: number, Rango: number },
	Espasmos: { Intervalo: { number }, Fuerza: number }?, -- tirones bruscos de la cabeza (los monstruos)
	-- Modelo de verdad en lugar de la figura de piezas: nombre de una plantilla en ReplicatedStorage.Modelos (un
	-- personaje R6 montado). Si no está en el lugar, se usa la figura de piezas.
	Modelo: {
		Nombre: string,
		Alto: number, -- studs que mide en la escena (se escala la plantilla)
		Suelo: number, -- altura del suelo de la figura respecto a Posicion
		GiroCabeza: number, -- grados que ladea la cabeza (quieto)
		Encorvar: number, -- grados que inclina el torso hacia delante
		LuzAbajo: { Desplazamiento: { number }, Color: string, Brillo: number, Rango: number },
		LuzOjos: { Color: string, Brillo: number, Rango: number, Pulso: number },
	}?,
}

Config.FiguraHumanos = {
	-- De pie con los pies sobre la franja de abajo, junto a su panel (PROBADO EN STUDIO: más abajo, en pantallas
	-- anchas como la de Studio o un móvil apaisado, el encuadre las dejaba fuera).
	Posicion = { -28, -6, -44 },
	Escala = 2.2,
	GiroY = -18,
	-- Luz de relleno que ilumina la figura (posición relativa a la figura).
	Luz = { Desplazamiento = { 7, 6, 10 }, Color = "#DDEBFF", Brillo = 1.3, Rango = 24 },
	Colores = {
		Head = "#E8EDF5",
		Torso = "#DDE4EE",
		["Left Arm"] = "#C9D2DE",
		["Right Arm"] = "#C9D2DE",
		["Left Leg"] = "#3B4A63",
		["Right Leg"] = "#3B4A63",
	},
	Material = "Plastico",
	Visor = { Color = "#4DF0FF" },
} :: Figura

Config.FiguraMonstruos = {
	Posicion = { 27.5, -5.5, -44 },
	Escala = 2.3,
	GiroY = 18,
	-- Contraluz rojo detrás: la figura se ve como una silueta negra recortada.
	Luz = { Desplazamiento = { -2, 5, -7 }, Color = "#FF2238", Brillo = 4, Rango = 18 },
	Colores = {
		Head = "#0B090D",
		Torso = "#0E0B11",
		["Left Arm"] = "#0B090D",
		["Right Arm"] = "#0B090D",
		["Left Leg"] = "#0E0B11",
		["Right Leg"] = "#0E0B11",
	},
	Material = "Roca",
	-- Brazos larguísimos y cuerpo flaco: la silueta es lo que asusta.
	Estiramiento = {
		Torso = { 0.8, 1.1, 0.8 },
		["Left Arm"] = { 0.7, 1.75, 0.7 },
		["Right Arm"] = { 0.7, 1.75, 0.7 },
		["Left Leg"] = { 0.75, 1.2, 0.75 },
		["Right Leg"] = { 0.75, 1.2, 0.75 },
		Head = { 0.9, 1.15, 0.9 },
	},
	Ojos = { Color = "#FF1E2E", Tamano = 0.16 },
	Inclinacion = 14,
	Espasmos = { Intervalo = { 1.4, 3.6 }, Fuerza = 22 },
	-- «El Hueco» (modelos/monstruo, #14), quieto en reposo: luz roja desde abajo y los ojos brillando.
	Modelo = {
		Nombre = "Monstruo_R6",
		Alto = 15,
		Suelo = -5.5,
		GiroCabeza = 12,
		Encorvar = 10,
		-- Delante y por debajo de la figura (-Z es hacia la cámara): la luz le sube por la cara.
		LuzAbajo = { Desplazamiento = { 0, -4.5, -5 }, Color = "#FF2A3A", Brillo = 14, Rango = 18 },
		LuzOjos = { Color = "#FF2B2B", Brillo = 3, Rango = 6, Pulso = 1.7 },
	},
} :: Figura

-- ===== Interfaz y entrada =====

Config.Interfaz = {
	-- En pantallas táctiles no hay "pasar el ratón": la información de los dos bandos se ve siempre, y tocar un
	-- lado lo resalta mientras se mantiene el dedo; al soltarlo sobre el mismo lado, se elige.
	InfoSiempreEnTactil = true,
	-- Colores de la interfaz (los de cada bando están en Datos/Textos).
	Fondo = "#070812",
	Texto = "#EEF2FF",
	TextoSuave = "#9AA3C7",
	-- Prioridad con la que se bloquean el teclado y el mando mientras se elige (por encima de todo lo del juego).
	PrioridadBloqueo = 3000,
	-- ScreenGuis del jugador que NO se ocultan mientras se elige (las propias y las barras de cine de VFX).
	GuisPermitidas = { "EleccionBando", "EleccionCortina", "VFXCine" },
	-- Interfaces de Roblox que se ocultan mientras se elige (se devuelven como estaban).
	CoreGuiOcultas = { "Backpack", "Health", "EmotesMenu" },
	-- Barras de cine (Pantalla.Cine) mientras se elige. Apagadas: tapaban el 22 % del alto (en un móvil, más de 80
	-- píxeles) y, para que la escena entera cupiera entre ellas con su margen, había que alejar mucho la cámara.
	BarrasCine = false,
	-- Tamaño de la letra (píxeles). Los tamaños de diseño (a 1280 x 720) siguen la escala de la pantalla, pero nunca
	-- bajan de estos mínimos (PROBADO EN STUDIO: en móvil la letra pequeña se quedaba en unos 8 px). Es móvil si el
	-- dispositivo es táctil o la pantalla es pequeña (menos de 600 de ancho, o menos de 900 x 500).
	Letra = { MinimoMovil = 14, MinimoOrdenador = 13 },
	-- Títulos: TextScaled (con TextWrapped) dentro de una caja de alto proporcional a la pantalla (AltoPantalla), que
	-- nunca baja de MinimoPx píxeles, con un UITextSizeConstraint entre el mínimo de letra y Maximo. Así escalan con la
	-- pantalla, nunca se salen del panel y en un móvil no se quedan diminutos.
	Titulos = {
		Titulo = { AltoPantalla = 0.075, MinimoPx = 30, Maximo = 60 },
		NombreBando = { AltoPantalla = 0.058, MinimoPx = 26, Maximo = 46 },
		NombreConfirmado = { AltoPantalla = 0.12, MinimoPx = 44, Maximo = 84 },
	},
	-- Hueco (píxeles) entre los paneles y el texto de ayuda de abajo.
	HuecoPie = 10,
}

-- ===== Reaparición al volver al juego =====
-- Al cerrar la pantalla se busca el suelo con un rayo hacia el centro del planeta y el personaje se pone encima.
-- PROBADO EN STUDIO: al terminar, el personaje quedaba enterrado (solo se le veía el gorro) y el controlador del
-- planeta, sin suelo debajo, lo dejaba quieto ahí.
Config.Reaparicion = {
	AlturaSobreSuelo = 5, -- studs por encima de la superficie (cae suave hasta sus pies)
	AlturaRayo = 40, -- el rayo sale desde esta altura por encima del personaje...
	LargoRayo = 160, -- ...y busca el suelo hasta esta distancia
	FotogramasEspera = 1, -- fotogramas entre recolocarlo y devolverle el control (la gravedad lo engancha)
	-- PROBADO EN STUDIO: eligiendo muy deprisa, el personaje acababa enterrado igualmente. Por eso:
	EsperaRaiz = 10, -- segundos que se espera a que el personaje tenga su HumanoidRootPart
	EsperaDesanclaje = 3, -- segundos que se espera a que el servidor lo suelte (lo ancla mientras elige)
	FotogramasCarga = 3, -- fotogramas que se dejan al terreno para cargar antes de buscar el suelo
	-- Después de devolver el control, durante este rato se vigila que no acabe bajo el terreno: la colocación inicial
	-- del servidor (delante de su casa, o el viaje a su planeta) puede llegar DESPUÉS si se elige muy deprisa.
	-- Si al acabar sigue sin encontrar terreno bajo él (sin el terreno horneado, generarlo tarda unos 48 s), se le lleva
	-- a la aparición de su bando.
	Vigilancia = 60, -- segundos
	IntervaloVigilancia = 0.5, -- segundos entre comprobaciones (no hace falta cada fotograma)
	AlturaRaiz = 3, -- R6: de pie, el HumanoidRootPart va 3 studs por encima del suelo
	Tolerancia = 0.75, -- si la raíz está más baja que AlturaRaiz − Tolerancia sobre el terreno, está enterrado
}

-- Ajustes de la iluminación del cliente mientras se ve la escena (se devuelven como estaban al terminar).
Config.Iluminacion = {
	-- La luz de la escena: espacio negro. Se pone al montarla y en cada fotograma (por si otro sistema la toca), y al
	-- cerrar se devuelve EXACTAMENTE la del juego (client/Eleccion/Iluminacion). Colores en hexadecimal.
	Escena = {
		ClockTime = 0,
		Brightness = 1,
		Ambient = "#000000",
		OutdoorAmbient = "#000000",
		ExposureCompensation = 0.1,
		EnvironmentDiffuseScale = 0,
		EnvironmentSpecularScale = 0.3,
		ColorShift_Top = "#000000",
		ColorShift_Bottom = "#000000",
		FogStart = 0,
		FogEnd = 100000,
		FogColor = "#000000",
	},
	-- Cielo propio de la escena: negro con estrellas, sin sol ni luna (el del juego se aparta mientras tanto).
	Cielo = { Estrellas = 3000 },
	-- Efectos de postprocesado que NO se apagan mientras se ve la escena: los suyos y los de los VFX (VFX/Pantalla).
	EfectosPropios = { "EleccionColor", "EleccionResplandor", "VFX_Color", "VFX_Blur" },
	Contraste = 0.18, -- ColorCorrection propia de la escena
	Saturacion = 0.22,
	-- Resplandor sutil propio de la escena (se quita al terminar): halos de los planetas, lava y la grieta.
	Resplandor = { Intensidad = 0.35, Tamano = 28, Umbral = 1.05 },
}

return Config
