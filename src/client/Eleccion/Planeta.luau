--!strict
--[[
	Planeta (Elección de bando): construye y anima uno de los dos planetas de la pantalla de elección.

	Capas, de dentro afuera (todo sale de Eleccion/Config y Eleccion/Superficie, sin assets):
	  núcleo        la esfera del océano o de la roca
	  continentes   racimos de manchas con degradado por capas (costa, pradera, bosque, montaña; o roca morada, roja
	                y agrietada en el de los monstruos), más las manchas fijas (los polos)
	  grietas       líneas quebradas de Neon con resplandor alrededor: la lava del planeta de los monstruos
	  nubes         varias capas, cada una a su altura y girando sobre su propio eje a su ritmo
	  contorno      un Highlight: borde fino del color de la atmósfera y un velo muy tenue encima
	  halo          una esfera de Neon casi transparente y una luz suave entre el planeta y la cámara
	  órbitas       brasas que giran alrededor dejando estela, y ceniza que flota (planeta de los monstruos)

	Todo es local de este cliente y se mueve en un solo BulkMoveTo por fotograma (lo reúne Escena). En calidad baja
	se dibuja menos (Config.Escena.DetalleBajo) y sin el resplandor de las grietas.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Eleccion.Config)
local Superficie = require(Shared.Eleccion.Superficie)
local Recursos = require(Shared.Combate.Datos.Recursos)
local Calidad = require(script.Parent.Parent.VFX.Calidad)
local Utiles = require(script.Parent.Parent.VFX.Utiles)

local Planeta = {}

Planeta.MATERIALES = {
	Plastico = Enum.Material.SmoothPlastic,
	Neon = Enum.Material.Neon,
	Roca = Enum.Material.Slate,
	Hielo = Enum.Material.Glacier,
	Arena = Enum.Material.Sand,
	Cesped = Enum.Material.Grass,
	Basalto = Enum.Material.Basalt,
	Lava = Enum.Material.CrackedLava,
} :: { [string]: Enum.Material }

-- Una pieza que gira con el planeta: su marco relativo al centro (a escala 1) y su tamaño de base.
export type Pieza = { Parte: BasePart, Relativo: CFrame, Tamano: Vector3 }

type CapaNubes = { Piezas: { Pieza }, Eje: Vector3, Vuelta: number }

type Orbita = { Parte: BasePart, Radio: number, Eje: Vector3, Inicio: Vector3, Vuelta: number }

export type Planeta = {
	Bando: string,
	Datos: Config.Planeta,
	Centro: Vector3, -- en el mundo
	Eje: Vector3,
	Suelo: { Pieza }, -- núcleo, continentes, polos y grietas: giran juntos
	Nubes: { CapaNubes },
	Envoltura: { Pieza }, -- atmósfera, halo y polvo (no giran: son esferas)
	Orbitas: { Orbita },
	Atmosfera: BasePart,
	Halo: BasePart,
	Contorno: Highlight?,
	LuzHalo: PointLight?,
	Luz: PointLight?, -- la luz de su sol (la pone Escena)
	BrilloLuz: number,
	Escala: number, -- escala actual (suavizada)
	EscalaAplicada: number, -- la última que se aplicó a los tamaños
	Golpe: number, -- escala extra del golpe de la confirmación (decae sola)
}

-- ===== Utilidades =====

local function v3(lista: { number }): Vector3
	return Vector3.new(lista[1] or 0, lista[2] or 0, lista[3] or 0)
end

local function unitario(lista: { number }): Vector3
	local v = v3(lista)
	return if v.Magnitude > 1e-6 then v.Unit else Vector3.yAxis
end

local function color(hex: string): Color3
	return Utiles.Hex(hex)
end

-- Pieza decorativa: anclada, sin colisiones, sin sombra y que no estorba a los rayos del juego.
local function nuevaParte(nombre: string, forma: Enum.PartType?, padre: Instance): Part
	local parte = Instance.new("Part")
	parte.Name = nombre
	parte.Shape = forma or Enum.PartType.Block
	parte.Anchored = true
	parte.CanCollide = false
	parte.CanTouch = false
	parte.CanQuery = false
	parte.CastShadow = false
	parte.TopSurface = Enum.SurfaceType.Smooth
	parte.BottomSurface = Enum.SurfaceType.Smooth
	parte.Parent = padre
	return parte
end

-- Factor de detalle según la calidad (menos manchas, nubes y grietas en móviles lentos).
local function detalle(): number
	return if Calidad.Nivel() == "Bajo" then Config.Escena.DetalleBajo else 1
end

-- ===== Superficie =====

-- Una esfera metida en el planeta de modo que solo asoma su casquete (ver Eleccion/Superficie).
local function mancha(padre: Instance, radio: number, datos: Superficie.Mancha, nombre: string): Pieza
	local r = datos.Tamano * radio
	local direccion = unitario(datos.Direccion)
	local distancia = radio * (1 + datos.Elevacion) - r
	local parte: BasePart = nuevaParte(nombre, Enum.PartType.Ball, padre)
	parte.Color = color(datos.Color)
	parte.Material = Planeta.MATERIALES[datos.Material or "Plastico"] or Enum.Material.SmoothPlastic
	parte.Transparency = datos.Transparencia or 0
	local tamano = Vector3.one * (r * 2)
	parte.Size = tamano
	return { Parte = parte, Relativo = CFrame.new(direccion * distancia), Tamano = tamano }
end

-- Un tramo de grieta entre dos puntos de la esfera unidad, pegado a la superficie a la altura `elevacion`.
local function tramo(
	padre: Instance,
	radio: number,
	a: { number },
	b: { number },
	elevacion: number,
	grosor: number,
	datos: { Color: string, Transparencia: number? },
	nombre: string
): Pieza
	local altura = radio * (1 + elevacion)
	local pa = unitario(a) * altura
	local pb = unitario(b) * altura
	local medio = (pa + pb) / 2
	local arriba = medio.Unit
	local largo = (pb - pa).Magnitude + grosor * 0.6 -- un poco de solape: sin huecos en los quiebros
	local parte: BasePart = nuevaParte(nombre, nil, padre)
	parte.Material = Enum.Material.Neon
	parte.Color = color(datos.Color)
	parte.Transparency = datos.Transparencia or 0
	local tamano = Vector3.new(grosor, grosor * 0.5, largo)
	parte.Size = tamano
	-- Hundido a medias en la roca: se ve una veta, no una barra encima.
	return { Parte = parte, Relativo = CFrame.lookAt(medio - arriba * grosor * 0.15, pb, arriba), Tamano = tamano }
end

-- ===== Construcción =====

--[[
	Construye el planeta `bando` con sus datos en `centro` (en el mundo). `haciaCamara` es la dirección del planeta a la
	cámara (para la luz de halo).
]]
function Planeta.Construir(
	bando: string,
	datos: Config.Planeta,
	centro: Vector3,
	haciaCamara: Vector3,
	padre: Instance
): Planeta
	local factor = detalle()
	local radio = datos.Radio

	-- El cuerpo del planeta lleva el contorno (Highlight); la envoltura va aparte para que el borde siga a la
	-- superficie y no al halo.
	local cuerpo = Instance.new("Model")
	cuerpo.Name = `Planeta_{bando}`
	cuerpo.Parent = padre
	local envoltura = Instance.new("Model")
	envoltura.Name = `Envoltura_{bando}`
	envoltura.Parent = padre

	local nucleo: BasePart = nuevaParte("Nucleo", Enum.PartType.Ball, cuerpo)
	nucleo.Color = color(datos.Color)
	nucleo.Material = Planeta.MATERIALES[datos.Material or "Plastico"] or Enum.Material.SmoothPlastic
	nucleo.Size = Vector3.one * radio * 2
	local suelo: { Pieza } = { { Parte = nucleo, Relativo = CFrame.identity, Tamano = nucleo.Size } }

	-- Continentes (de fuera adentro: las capas interiores tapan a las exteriores).
	for indice, datosMancha in Superficie.Continentes(datos.Continentes, factor) do
		table.insert(suelo, mancha(cuerpo, radio, datosMancha, `Continente{indice}`))
	end
	-- Manchas fijas (polos).
	for indice, fija in datos.Manchas do
		table.insert(
			suelo,
			mancha(cuerpo, radio, {
				Direccion = fija.Direccion,
				Tamano = Superficie.TamanoParaCasquete(fija.Casquete, fija.Elevacion),
				Elevacion = fija.Elevacion,
				Color = fija.Color,
				Material = fija.Material,
				Transparencia = fija.Transparencia,
			}, `Fija{indice}`)
		)
	end

	-- Grietas de lava: núcleo brillante y, en calidad media o alta, un resplandor más ancho alrededor.
	local grietas = datos.Grietas
	if grietas then
		local conBrillo = Calidad.Permite("Medio")
		for indice, linea in Superficie.Grietas(grietas.Parametros, factor) do
			for paso = 1, #linea - 1 do
				-- El núcleo se afina hacia los extremos de cada grieta.
				local u = paso / #linea
				local grosor = grietas.Grosor * (0.55 + 0.45 * math.sin(u * math.pi))
				table.insert(
					suelo,
					tramo(cuerpo, radio, linea[paso], linea[paso + 1], grietas.Elevacion, grosor, {
						Color = grietas.Color,
					}, `Grieta{indice}_{paso}`)
				)
				if conBrillo then
					local brillo = grietas.Brillo
					table.insert(
						suelo,
						tramo(
							cuerpo,
							radio,
							linea[paso],
							linea[paso + 1],
							grietas.Elevacion * 0.8,
							brillo.Grosor * (0.6 + 0.4 * math.sin(u * math.pi)),
							brillo,
							`BrilloGrieta{indice}_{paso}`
						)
					)
				end
			end
		end
	end

	-- Capas de nubes: cada una con su eje y su vuelta.
	local nubes: { CapaNubes } = {}
	for indiceCapa, capa in datos.CapasNubes do
		local piezas: { Pieza } = {}
		for indice, datosNube in Superficie.Nubes(capa, factor) do
			table.insert(piezas, mancha(cuerpo, radio, datosNube, `Nube{indiceCapa}_{indice}`))
		end
		table.insert(nubes, { Piezas = piezas, Eje = unitario(capa.Eje), Vuelta = capa.Vuelta })
	end

	-- Contorno de atmósfera: un Highlight sobre el cuerpo (borde fino de color y velo tenue).
	local contorno = Instance.new("Highlight")
	contorno.Name = "Contorno"
	contorno.Adornee = cuerpo
	contorno.OutlineColor = color(datos.Contorno.Color)
	contorno.OutlineTransparency = datos.Contorno.Transparencia
	contorno.FillColor = color(datos.Contorno.Relleno)
	contorno.FillTransparency = datos.Contorno.TransparenciaRelleno
	contorno.DepthMode = Enum.HighlightDepthMode.Occluded
	contorno.Parent = cuerpo

	-- Atmósfera de ForceField (si sus datos la piden) y halo de Neon.
	local atmosfera: BasePart = nuevaParte("Atmosfera", Enum.PartType.Ball, envoltura)
	atmosfera.Material = Enum.Material.ForceField
	atmosfera.Color = color(datos.Atmosfera.Color)
	atmosfera.Transparency = datos.Atmosfera.Transparencia
	atmosfera.Size = Vector3.one * radio * 2 * datos.Atmosfera.Escala
	local halo: BasePart = nuevaParte("Halo", Enum.PartType.Ball, envoltura)
	halo.Material = Enum.Material.Neon
	halo.Color = color(datos.Halo.Color)
	halo.Transparency = datos.Halo.Transparencia
	halo.Size = Vector3.one * radio * 2 * datos.Halo.Escala
	local envolturaPiezas: { Pieza } = {
		{ Parte = atmosfera, Relativo = CFrame.identity, Tamano = atmosfera.Size },
		{ Parte = halo, Relativo = CFrame.identity, Tamano = halo.Size },
	}

	-- Luz de halo: entre el planeta y la cámara, ilumina suave la cara que se ve.
	local luzDatos = datos.LuzHalo
	local anclaLuz: BasePart = nuevaParte("LuzHalo", nil, envoltura)
	anclaLuz.Transparency = 1
	anclaLuz.Size = Vector3.one
	local direccionLuz = if haciaCamara.Magnitude > 1e-6 then haciaCamara.Unit else Vector3.zAxis
	local luzHalo = Instance.new("PointLight")
	luzHalo.Color = color(luzDatos.Color)
	luzHalo.Brightness = luzDatos.Brillo
	luzHalo.Range = math.min(luzDatos.Rango, 60)
	luzHalo.Shadows = false
	luzHalo.Parent = anclaLuz
	table.insert(envolturaPiezas, {
		Parte = anclaLuz,
		Relativo = CFrame.new(direccionLuz * (radio + luzDatos.Distancia)),
		Tamano = anclaLuz.Size,
	})

	-- Órbitas: brasas que giran dejando estela, y ceniza que flota desde la superficie.
	local orbitas: { Orbita } = {}
	local datosOrbitas = datos.Orbitas
	if datosOrbitas then
		local azar = Random.new(#bando * 7919 + math.floor(radio * 13))
		local factorParticulas = Calidad.Factor("Particulas")
		local cantidad = math.max(1, math.floor(datosOrbitas.Cantidad * factor + 0.5))
		for indice = 1, cantidad do
			local brasa: BasePart = nuevaParte(`Brasa{indice}`, Enum.PartType.Ball, envoltura)
			brasa.Material = Enum.Material.Neon
			brasa.Color = color(datosOrbitas.Color[(indice - 1) % #datosOrbitas.Color + 1])
			brasa.Size = Vector3.one * datosOrbitas.Tamano
			local estela = Instance.new("ParticleEmitter")
			estela.Texture = Recursos.Texturas.Chispa
			estela.Color = Utiles.Gradiente(datosOrbitas.Estela.Color, {})
			estela.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.5),
				NumberSequenceKeypoint.new(1, 0),
			})
			estela.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.1),
				NumberSequenceKeypoint.new(1, 1),
			})
			estela.Lifetime = Utiles.Rango(datosOrbitas.Estela.Vida)
			estela.Speed = NumberRange.new(0)
			estela.LightEmission = 1
			estela.LightInfluence = 0
			estela.Rate = datosOrbitas.Estela.Tasa * factorParticulas
			estela.LockedToPart = false
			estela.Parent = brasa
			-- Eje al azar y un punto de partida perpendicular a él: cada brasa en su propio plano.
			local eje = Vector3.new(azar:NextNumber(-1, 1), azar:NextNumber(-0.4, 1), azar:NextNumber(-1, 1))
			eje = if eje.Magnitude > 1e-3 then eje.Unit else Vector3.yAxis
			local apoyo = if math.abs(eje.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
			table.insert(orbitas, {
				Parte = brasa,
				Radio = azar:NextNumber(datosOrbitas.Radio[1], datosOrbitas.Radio[2] or datosOrbitas.Radio[1]),
				Eje = eje,
				Inicio = eje:Cross(apoyo).Unit,
				Vuelta = azar:NextNumber(datosOrbitas.Vuelta[1], datosOrbitas.Vuelta[2] or datosOrbitas.Vuelta[1])
					* (if indice % 2 == 0 then -1 else 1),
			})
		end

		-- Ceniza: nace en una esfera algo mayor que el planeta y se aleja despacio.
		local polvoDatos = datosOrbitas.Polvo
		local polvo: BasePart = nuevaParte("Ceniza", Enum.PartType.Ball, envoltura)
		polvo.Transparency = 1
		polvo.Size = Vector3.one * radio * 2.1
		local emisor = Instance.new("ParticleEmitter")
		emisor.Texture = Recursos.Texturas.Humo
		emisor.Color = Utiles.Gradiente(polvoDatos.Color, {})
		emisor.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.3, 0.7),
			NumberSequenceKeypoint.new(1, 0),
		})
		emisor.Transparency = NumberSequence.new(0.35)
		emisor.Lifetime = Utiles.Rango(polvoDatos.Vida)
		emisor.Speed = Utiles.Rango(polvoDatos.Velocidad)
		emisor.Rotation = NumberRange.new(0, 360)
		emisor.RotSpeed = NumberRange.new(-30, 30)
		emisor.LightEmission = 0.6
		emisor.LightInfluence = 0
		emisor.Rate = polvoDatos.Tasa * factorParticulas
		emisor.Shape = Enum.ParticleEmitterShape.Sphere
		emisor.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		emisor.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		emisor.Parent = polvo
		table.insert(envolturaPiezas, { Parte = polvo, Relativo = CFrame.identity, Tamano = polvo.Size })
	end

	return {
		Bando = bando,
		Datos = datos,
		Centro = centro,
		Eje = unitario(datos.Eje),
		Suelo = suelo,
		Nubes = nubes,
		Envoltura = envolturaPiezas,
		Orbitas = orbitas,
		Atmosfera = atmosfera,
		Halo = halo,
		Contorno = contorno,
		LuzHalo = luzHalo,
		Luz = nil,
		BrilloLuz = 0,
		Escala = 1,
		EscalaAplicada = 1,
		Golpe = 0,
	}
end

-- ===== Cada fotograma =====

--[[
	Añade a `partes` / `marcos` dónde va cada pieza del planeta en el instante `tiempo` (giro de la superficie, de cada
	capa de nubes y de las brasas) y, si la escala ha cambiado, cambia los tamaños.
]]
function Planeta.Colocar(planeta: Planeta, tiempo: number, partes: { BasePart }, marcos: { CFrame })
	local escala = planeta.Escala + planeta.Golpe
	local cambiarTamano = math.abs(escala - planeta.EscalaAplicada) > 0.002
	local centro = CFrame.new(planeta.Centro)

	local function poner(lista: { Pieza }, giro: CFrame)
		for _, pieza in lista do
			local relativo = pieza.Relativo
			local escalado = CFrame.new(relativo.Position * escala) * relativo.Rotation
			table.insert(partes, pieza.Parte)
			table.insert(marcos, centro * giro * escalado)
			if cambiarTamano then
				pieza.Parte.Size = pieza.Tamano * escala
			end
		end
	end

	poner(planeta.Suelo, CFrame.fromAxisAngle(planeta.Eje, tiempo * math.pi * 2 / planeta.Datos.VueltaSegundos))
	for _, capa in planeta.Nubes do
		poner(capa.Piezas, CFrame.fromAxisAngle(capa.Eje, tiempo * math.pi * 2 / capa.Vuelta))
	end
	poner(planeta.Envoltura, CFrame.identity)

	local radio = planeta.Datos.Radio * escala
	for _, orbita in planeta.Orbitas do
		local angulo = tiempo * math.pi * 2 / orbita.Vuelta
		local posicion = planeta.Centro
			+ CFrame.fromAxisAngle(orbita.Eje, angulo):VectorToWorldSpace(orbita.Inicio) * orbita.Radio * radio
		table.insert(partes, orbita.Parte)
		table.insert(marcos, CFrame.new(posicion))
	end

	if cambiarTamano then
		planeta.EscalaAplicada = escala
	end
end

--[[
	Luces y atmósfera según el foco: `f` (0..1) = cuánto está resaltado su lado; `apagado` (0..1) = cuánto está
	resaltado el otro (o descartado tras elegir). `luzApagada` = fracción de brillo que queda al apagarse.
]]
function Planeta.Iluminar(planeta: Planeta, f: number, apagado: number, luzApagada: number)
	local datos = planeta.Datos
	local atenuar = 1 - (1 - luzApagada) * apagado
	if planeta.Luz then
		planeta.Luz.Brightness = planeta.BrilloLuz * (1 + 0.5 * f) * atenuar
	end
	if planeta.LuzHalo then
		planeta.LuzHalo.Brightness = datos.LuzHalo.Brillo * (1 + 0.8 * f) * atenuar
	end
	-- Transparencia 1 = sin esfera de atmósfera (no se enciende al resaltar).
	if datos.Atmosfera.Transparencia < 1 then
		planeta.Atmosfera.Transparency = math.clamp(datos.Atmosfera.Transparencia - 0.08 * f + 0.4 * apagado, 0, 1)
	end
	planeta.Halo.Transparency = math.clamp(datos.Halo.Transparencia - 0.04 * f + 0.04 * apagado, 0, 1)
	local contorno = planeta.Contorno
	if contorno then
		contorno.OutlineTransparency = math.clamp(datos.Contorno.Transparencia - 0.25 * f + 0.5 * apagado, 0, 1)
		contorno.FillTransparency = math.clamp(datos.Contorno.TransparenciaRelleno - 0.05 * f + 0.08 * apagado, 0, 1)
	end
end

return Planeta
