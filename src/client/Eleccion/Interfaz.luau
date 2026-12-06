--!strict
--[[
	Interfaz (Elección de bando): lo 2D de la pantalla de elección, encima de la escena 3D.

	  arriba       título y subtítulo
	  cada mitad   una zona invisible que recoge el ratón o el dedo, y el panel de su bando: nombre, dificultad, lema,
	               ventajas y punto débil (textos de Eleccion/Datos/Textos)
	  abajo        cómo se elige (ratón, táctil o mando), el aviso del cambio de pago y los mensajes de estado
	  al elegir    el nombre del bando estalla en el centro con su mensaje de bienvenida

	ENTRADA. Elegir es pulsar y soltar sobre el mismo lado (Eleccion/Flujo: Pulsar y Soltar). La pulsación la recoge la
	zona de su mitad (así un clic en el chat o en el menú de Roblox no cuenta) y el soltar se mira en UserInputService,
	por la posición: no depende de que Roblox dispare el Activated del botón. PROBADO EN STUDIO: el primer clic a veces
	no lo disparaba y había que hacer doble clic. El Activated sigue conectado por si acaso; elegir es una sola vez.
	Ninguna capa transparente queda por encima de las zonas: la cortina se apaga en cuanto es transparente.

	Con ratón, el panel de un bando se despliega al pasar por su mitad. En pantallas táctiles no hay "pasar por
	encima": los dos paneles se ven siempre (Config.Interfaz.InfoSiempreEnTactil).

	LETRA. Cada texto tiene un tamaño de diseño (a 1280 x 720) que sigue la escala de la pantalla y nunca baja del
	mínimo (Config.Interfaz.Letra: 14 px en móvil). Los títulos de una línea usan TextScaled en una caja de alto
	proporcional a la pantalla, con un UITextSizeConstraint: escalan con la pantalla y nunca se salen del panel.

	La CORTINA es una ScreenGui aparte, negra y por encima de todo, para los fundidos de entrada y salida.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Eleccion.Config)
local Encuadre = require(Shared.Eleccion.Encuadre)
local Textos = require(Shared.Eleccion.Datos.Textos)
local Utiles = require(script.Parent.Parent.VFX.Utiles)

local Interfaz = {}

export type Callbacks = {
	AlResaltar: (bando: string?) -> (),
	AlPulsar: (bando: string) -> (),
	AlSoltar: (bando: string?) -> (),
	AlElegir: (bando: string) -> (),
}

type Panel = {
	Bando: string,
	Grupo: CanvasGroup,
	Detalle: Frame,
	Lema: TextLabel,
	Elegir: TextLabel,
	Trazo: UIStroke,
	Escala: UIScale,
}

-- Un texto con su tamaño de diseño. `Titulo` = ajustes de título de una línea (Config.Interfaz.Titulos).
type Texto = { Label: TextLabel, Base: number, Titulo: { AltoPantalla: number, MinimoPx: number, Maximo: number }? }

local FUENTE_TITULO = Enum.Font.GothamBlack
local FUENTE_TEXTO = Enum.Font.GothamMedium
local FUENTE_FUERTE = Enum.Font.GothamBold

local pantalla: ScreenGui? = nil
local pie: Frame? = nil
local paneles: { [string]: Panel } = {}
local textos: { Texto } = {}
local estado: TextLabel? = nil
local ayuda: TextLabel? = nil
local conexiones: { RBXScriptConnection } = {}
local resaltado: string? = nil
local bloqueada = false
local tactil = false
local disposicion: Encuadre.Disposicion = Encuadre.Disposicion(1280, 720)

local cortina: ScreenGui? = nil
local fondoCortina: Frame? = nil

-- ===== Utilidades =====

local function color(hex: string): Color3
	return Utiles.Hex(hex)
end

local function tamanoPantalla(): Vector2
	local camara = workspace.CurrentCamera
	return if camara then camara.ViewportSize else Vector2.new(1280, 720)
end

-- Un texto de varias líneas que crece hacia abajo. `base` = su tamaño de diseño en píxeles (a 1280 x 720).
local function etiqueta(padre: Instance, texto: string, base: number, fuente: Enum.Font, colorTexto: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = texto
	label.TextSize = Encuadre.TamanoLetra(base, disposicion)
	label.Font = fuente
	label.TextColor3 = colorTexto
	label.TextWrapped = true
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Size = UDim2.fromScale(1, 0)
	label.Parent = padre
	table.insert(textos, { Label = label, Base = base, Titulo = nil })
	return label
end

-- Un título: TextScaled en una caja de alto proporcional a la pantalla (con un mínimo en píxeles), con su
-- UITextSizeConstraint. TextWrapped = true: si no cabe en una línea, pasa a dos en vez de encogerse hasta una
-- línea diminuta (PROBADO EN STUDIO: en pantallas pequeñas los títulos salían diminutos).
local function titulo(
	padre: Instance,
	texto: string,
	ajustes: { AltoPantalla: number, MinimoPx: number, Maximo: number },
	fuente: Enum.Font,
	colorTexto: Color3
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Text = texto
	label.Font = fuente
	label.TextColor3 = colorTexto
	label.TextScaled = true
	label.TextWrapped = true
	label.Size = UDim2.fromScale(1, 0)
	local limite = Instance.new("UITextSizeConstraint")
	limite.Parent = label
	label.Parent = padre
	table.insert(textos, { Label = label, Base = ajustes.Maximo, Titulo = ajustes })
	return label
end

-- Pone a cada texto su tamaño para la pantalla actual.
local function aplicarLetra()
	local alto = tamanoPantalla().Y
	for _, texto in textos do
		local label = texto.Label
		local ajustes = texto.Titulo
		if ajustes then
			local minimo = disposicion.LetraMinima
			local caja = math.max(math.floor(alto * ajustes.AltoPantalla + 0.5), ajustes.MinimoPx, minimo + 4)
			label.Size = UDim2.new(1, 0, 0, caja)
			local limite = label:FindFirstChildOfClass("UITextSizeConstraint")
			if limite then
				limite.MinTextSize = minimo
				limite.MaxTextSize = math.max(ajustes.Maximo, minimo)
			end
		else
			label.TextSize = Encuadre.TamanoLetra(texto.Base, disposicion)
		end
	end
end

local function sombra(objeto: TextLabel, grosor: number?)
	local trazo = Instance.new("UIStroke")
	trazo.Color = Color3.new(0, 0, 0)
	trazo.Transparency = 0.35
	trazo.Thickness = grosor or 2
	trazo.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	trazo.Parent = objeto
end

local function lista(padre: Instance, separacion: number, alineacion: Enum.HorizontalAlignment?)
	local disposicionLista = Instance.new("UIListLayout")
	disposicionLista.SortOrder = Enum.SortOrder.LayoutOrder
	disposicionLista.Padding = UDim.new(0, separacion)
	disposicionLista.HorizontalAlignment = alineacion or Enum.HorizontalAlignment.Center
	disposicionLista.Parent = padre
end

local function esTactil(): boolean
	return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
end

-- ¿Es esta entrada un clic principal o un toque?
local function esPulsacion(entrada: InputObject): boolean
	return entrada.UserInputType == Enum.UserInputType.MouseButton1 or entrada.UserInputType == Enum.UserInputType.Touch
end

-- Bando de la mitad de la pantalla en la que está `x` (las zonas parten la pantalla en dos).
local function bandoEnX(x: number): string
	return if x < tamanoPantalla().X / 2 then Config.Orden[1] else Config.Orden[2]
end

-- ===== Paneles de cada bando =====

local function crearPanel(padre: Instance, bando: string, lado: number): Panel
	local t = Textos.Bandos[bando]
	local principal = color(t.Color)

	-- CanvasGroup: se puede fundir el panel entero de una vez (GroupTransparency).
	local grupo = Instance.new("CanvasGroup")
	grupo.Name = `Panel_{bando}`
	grupo.AnchorPoint = Vector2.new(0.5, 1)
	grupo.Position = UDim2.fromScale(if lado == 1 then 0.25 else 0.75, 0.88)
	grupo.Size = UDim2.fromScale(0.3, 0)
	grupo.AutomaticSize = Enum.AutomaticSize.Y
	grupo.BackgroundTransparency = 1
	grupo.GroupTransparency = 0
	grupo.Parent = padre
	local esquina = Instance.new("UICorner")
	esquina.CornerRadius = UDim.new(0, 14)
	esquina.Parent = grupo
	local trazo = Instance.new("UIStroke")
	trazo.Color = principal
	trazo.Thickness = 2
	trazo.Transparency = 0.5
	trazo.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trazo.Parent = grupo
	-- Solo para el "salto" al resaltarlo (1,06): el tamaño de la letra no depende de esta escala.
	local escala = Instance.new("UIScale")
	escala.Parent = grupo

	-- El fondo con su degradado va en un marco propio: un UIGradient puesto directamente en el CanvasGroup
	-- tiñe TODO lo que contiene (también los textos, que se veían casi negros).
	local fondo = Instance.new("Frame")
	fondo.Name = "Fondo"
	fondo.BorderSizePixel = 0
	fondo.Size = UDim2.fromScale(1, 1)
	fondo.BackgroundColor3 = color(Config.Interfaz.Fondo)
	fondo.BackgroundTransparency = 0.3
	fondo.ZIndex = 0
	fondo.Parent = grupo
	local esquinaFondo = Instance.new("UICorner")
	esquinaFondo.CornerRadius = UDim.new(0, 14)
	esquinaFondo.Parent = fondo
	local degradado = Instance.new("UIGradient")
	degradado.Color = ColorSequence.new(color(t.ColorSuave), color(Config.Interfaz.Fondo))
	degradado.Rotation = 90
	degradado.Parent = fondo

	-- Los textos, encima del fondo.
	local cuerpo = Instance.new("Frame")
	cuerpo.Name = "Cuerpo"
	cuerpo.BackgroundTransparency = 1
	cuerpo.Size = UDim2.fromScale(1, 0)
	cuerpo.AutomaticSize = Enum.AutomaticSize.Y
	cuerpo.ZIndex = 1
	cuerpo.Parent = grupo
	local relleno = Instance.new("UIPadding")
	relleno.PaddingTop = UDim.new(0, 12)
	relleno.PaddingBottom = UDim.new(0, 14)
	relleno.PaddingLeft = UDim.new(0, 16)
	relleno.PaddingRight = UDim.new(0, 16)
	relleno.Parent = cuerpo
	lista(cuerpo, 5)

	local nombre = titulo(cuerpo, t.Nombre, Config.Interfaz.Titulos.NombreBando, FUENTE_TITULO, principal)
	nombre.LayoutOrder = 1
	sombra(nombre, 3)

	local dificultad =
		etiqueta(cuerpo, Textos.Mayusculas(t.Dificultad), 13, FUENTE_FUERTE, color(Config.Interfaz.TextoSuave))
	dificultad.LayoutOrder = 2

	-- Lo que se despliega al resaltar: lema, ventajas y debilidad.
	local detalle = Instance.new("Frame")
	detalle.Name = "Detalle"
	detalle.BackgroundTransparency = 1
	detalle.Size = UDim2.fromScale(1, 0)
	detalle.AutomaticSize = Enum.AutomaticSize.Y
	detalle.LayoutOrder = 3
	detalle.Parent = cuerpo
	lista(detalle, 4, Enum.HorizontalAlignment.Left)

	local lema = etiqueta(detalle, t.Lema, 15, FUENTE_TEXTO, color(Config.Interfaz.TextoSuave))
	lema.TextXAlignment = Enum.TextXAlignment.Center
	lema.LayoutOrder = 1
	local separador = Instance.new("Frame")
	separador.BorderSizePixel = 0
	separador.BackgroundColor3 = principal
	separador.BackgroundTransparency = 0.6
	separador.Size = UDim2.new(1, 0, 0, 1)
	separador.LayoutOrder = 2
	separador.Parent = detalle
	for indice, ventaja in t.Ventajas do
		local linea = etiqueta(detalle, `•  {ventaja}`, 17, FUENTE_FUERTE, color(Config.Interfaz.Texto))
		linea.TextXAlignment = Enum.TextXAlignment.Left
		linea.LayoutOrder = 2 + indice
	end
	local debilidad = etiqueta(detalle, `–  {t.Debilidad}`, 14, FUENTE_TEXTO, color(Config.Interfaz.TextoSuave))
	debilidad.TextXAlignment = Enum.TextXAlignment.Left
	debilidad.LayoutOrder = 10

	-- Indicación de que se elige con un clic.
	local elegir = etiqueta(detalle, `{Textos.Elegir} {t.Nombre}`, 15, FUENTE_TITULO, principal)
	elegir.LayoutOrder = 11

	return {
		Bando = bando,
		Grupo = grupo,
		Detalle = detalle,
		Lema = lema,
		Elegir = elegir,
		Trazo = trazo,
		Escala = escala,
	}
end

-- Coloca los paneles justo encima del pie (el alto del pie cambia con la letra y con la pantalla).
local function colocarPaneles()
	local altoPie = if pie then pie.AbsoluteSize.Y else 0
	local margenAbajo = math.floor(tamanoPantalla().Y * 0.015 + 0.5)
	for lado, bando in Config.Orden do
		local panel = paneles[bando]
		if panel then
			panel.Grupo.Position =
				UDim2.new(if lado == 1 then 0.25 else 0.75, 0, 1, -(altoPie + margenAbajo + Config.Interfaz.HuecoPie))
		end
	end
end

-- Despliega cada panel según quién está resaltado, y adapta letra y anchos a la pantalla.
local function actualizarPaneles(animar: boolean)
	local duracion = if animar then Config.Tiempos.Resaltado else 0
	local tamano = tamanoPantalla()
	disposicion = Encuadre.Disposicion(tamano.X, tamano.Y, tactil, Config.Interfaz.Letra)
	aplicarLetra()
	for _, panel in paneles do
		local activo = panel.Bando == resaltado
		local otroActivo = resaltado ~= nil and not activo
		-- En táctil la información se ve siempre; con ratón, solo la del lado resaltado.
		panel.Detalle.Visible = activo or (tactil and Config.Interfaz.InfoSiempreEnTactil)
		-- En pantallas pequeñas se quitan el lema y la línea de "elegir": la letra no puede bajar del mínimo, así
		-- que se ahorra sitio quitando lo que no es imprescindible.
		panel.Lema.Visible = not disposicion.Compacta
		panel.Elegir.Visible = not disposicion.Compacta
		panel.Grupo.Size = UDim2.fromScale(disposicion.AnchoPanel, 0)
		-- El lado resaltado da un pequeño salto; el otro no se encoge (su letra no debe bajar del mínimo): se atenúa.
		Utiles.Tween(panel.Escala, duracion, { Scale = if activo then 1.06 else 1 }, "Back")
		Utiles.Tween(panel.Grupo, duracion, { GroupTransparency = if otroActivo then 0.45 else 0 }, "Quad")
		Utiles.Tween(
			panel.Trazo,
			duracion,
			{ Transparency = if activo then 0 else 0.55, Thickness = if activo then 3 else 2 },
			"Quad"
		)
	end
	colocarPaneles()
end

-- ===== Zonas de entrada =====

local function crearZona(padre: Instance, bando: string, lado: number, callbacks: Callbacks)
	local zona = Instance.new("TextButton")
	zona.Name = `Zona_{bando}`
	zona.Text = ""
	zona.AutoButtonColor = false
	zona.BackgroundTransparency = 1
	zona.Selectable = false
	zona.Position = UDim2.fromScale(if lado == 1 then 0 else 0.5, 0)
	zona.Size = UDim2.fromScale(0.5, 1)
	zona.ZIndex = 0
	zona.Parent = padre

	table.insert(
		conexiones,
		zona.MouseEnter:Connect(function()
			if not bloqueada then
				callbacks.AlResaltar(bando)
			end
		end)
	)
	table.insert(
		conexiones,
		zona.MouseLeave:Connect(function()
			if not bloqueada and resaltado == bando and not tactil then
				callbacks.AlResaltar(nil)
			end
		end)
	)
	-- El botón o el dedo bajan sobre esta mitad: se resalta y se anota la pulsación (el soltar lo recoge
	-- UserInputService, más abajo).
	table.insert(
		conexiones,
		zona.InputBegan:Connect(function(entrada: InputObject)
			if bloqueada or not esPulsacion(entrada) or entrada.UserInputState ~= Enum.UserInputState.Begin then
				return
			end
			callbacks.AlResaltar(bando)
			callbacks.AlPulsar(bando)
		end)
	)
	-- Por si acaso: si Roblox sí dispara el Activated, también elige (elegir es una sola vez, ver Flujo).
	table.insert(
		conexiones,
		zona.Activated:Connect(function()
			if not bloqueada then
				callbacks.AlElegir(bando)
			end
		end)
	)
end

-- ===== API: pantalla de elección =====

-- Monta la interfaz. `callbacks` recibe el resaltado (bando o nil), la pulsación, el soltar y la elección.
function Interfaz.Crear(callbacks: Callbacks)
	if pantalla ~= nil then
		return
	end
	tactil = esTactil()
	resaltado = nil
	bloqueada = false
	local tamano = tamanoPantalla()
	disposicion = Encuadre.Disposicion(tamano.X, tamano.Y, tactil, Config.Interfaz.Letra)

	local gui = Instance.new("ScreenGui")
	gui.Name = "EleccionBando"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	pantalla = gui

	-- Las zonas ocupan toda la pantalla, por debajo del contenido (que no recoge entrada).
	for lado, bando in Config.Orden do
		crearZona(gui, bando, lado, callbacks)
	end

	local contenido = Instance.new("Frame")
	contenido.Name = "Contenido"
	contenido.BackgroundTransparency = 1
	contenido.Size = UDim2.fromScale(1, 1)
	contenido.Active = false
	contenido.ZIndex = 2
	contenido.Parent = gui

	-- Título y subtítulo.
	local cabecera = Instance.new("Frame")
	cabecera.Name = "Cabecera"
	cabecera.BackgroundTransparency = 1
	cabecera.AnchorPoint = Vector2.new(0.5, 0)
	cabecera.Position = UDim2.fromScale(0.5, 0.03)
	cabecera.Size = UDim2.fromScale(0.9, 0)
	cabecera.AutomaticSize = Enum.AutomaticSize.Y
	cabecera.Parent = contenido
	lista(cabecera, 2)
	local textoTitulo =
		titulo(cabecera, Textos.Titulo, Config.Interfaz.Titulos.Titulo, FUENTE_TITULO, color(Config.Interfaz.Texto))
	textoTitulo.LayoutOrder = 1
	sombra(textoTitulo, 3)
	local brillo = Instance.new("UIGradient")
	brillo.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color(Textos.Bandos[Config.Orden[1]].Color)),
		ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, color(Textos.Bandos[Config.Orden[2]].Color)),
	})
	brillo.Parent = textoTitulo
	local subtitulo = etiqueta(cabecera, Textos.Subtitulo, 18, FUENTE_TEXTO, color(Config.Interfaz.TextoSuave))
	subtitulo.LayoutOrder = 2
	sombra(subtitulo, 1.5)

	for lado, bando in Config.Orden do
		paneles[bando] = crearPanel(contenido, bando, lado)
	end

	-- Ayuda y aviso abajo.
	local marcoPie = Instance.new("Frame")
	marcoPie.Name = "Pie"
	marcoPie.BackgroundTransparency = 1
	marcoPie.AnchorPoint = Vector2.new(0.5, 1)
	marcoPie.Position = UDim2.fromScale(0.5, 0.985)
	marcoPie.Size = UDim2.fromScale(0.94, 0)
	marcoPie.AutomaticSize = Enum.AutomaticSize.Y
	marcoPie.Parent = contenido
	lista(marcoPie, 2)
	pie = marcoPie
	local textoAyuda = if tactil then Textos.AyudaTactil else Textos.AyudaRaton
	if UserInputService.GamepadEnabled then
		textoAyuda ..= `   ·   {Textos.AyudaMando}`
	end
	local ayudaLabel = etiqueta(marcoPie, textoAyuda, 16, FUENTE_FUERTE, color(Config.Interfaz.Texto))
	ayudaLabel.LayoutOrder = 1
	sombra(ayudaLabel, 1.5)
	ayuda = ayudaLabel
	local aviso = etiqueta(marcoPie, Textos.Aviso, 13, FUENTE_TEXTO, color(Config.Interfaz.TextoSuave))
	aviso.LayoutOrder = 2
	sombra(aviso, 1)

	-- Mensajes de estado (esperando al servidor, error) en el centro.
	local estadoLabel = etiqueta(contenido, "", 20, FUENTE_FUERTE, color(Config.Interfaz.Texto))
	estadoLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	estadoLabel.Position = UDim2.fromScale(0.5, 0.24)
	estadoLabel.Size = UDim2.fromScale(0.6, 0)
	estadoLabel.TextTransparency = 1
	sombra(estadoLabel, 2)
	estado = estadoLabel

	actualizarPaneles(false)
	local camara = workspace.CurrentCamera
	if camara then
		table.insert(
			conexiones,
			camara:GetPropertyChangedSignal("ViewportSize"):Connect(function()
				actualizarPaneles(false)
			end)
		)
	end
	table.insert(conexiones, marcoPie:GetPropertyChangedSignal("AbsoluteSize"):Connect(colocarPaneles))
	table.insert(
		conexiones,
		UserInputService.LastInputTypeChanged:Connect(function()
			local ahora = esTactil()
			if ahora ~= tactil then
				tactil = ahora
				if ayuda then
					ayuda.Text = if tactil then Textos.AyudaTactil else Textos.AyudaRaton
				end
				actualizarPaneles(true)
			end
		end)
	)
	-- El soltar se mira aquí, por la posición: elige si se suelta sobre la misma mitad en la que se pulsó.
	table.insert(
		conexiones,
		UserInputService.InputEnded:Connect(function(entrada: InputObject)
			if bloqueada or not esPulsacion(entrada) then
				return
			end
			callbacks.AlSoltar(bandoEnX(entrada.Position.X))
		end)
	)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

-- Resalta un bando (o ninguno) en los paneles.
function Interfaz.Resaltar(bando: string?)
	if resaltado == bando then
		return
	end
	resaltado = bando
	actualizarPaneles(true)
end

-- Mientras se espera al servidor, la interfaz no responde y muestra un mensaje.
function Interfaz.Esperando(activo: boolean)
	bloqueada = activo
	local label = estado
	if label then
		label.Text = Textos.Esperando
		Utiles.Tween(label, 0.25, { TextTransparency = if activo then 0 else 1 }, "Quad")
	end
end

-- El servidor no respondió: se vuelve a poder elegir y se avisa.
function Interfaz.Error()
	bloqueada = false
	local label = estado
	if label then
		label.Text = Textos.ErrorConfirmacion
		label.TextColor3 = color(Textos.Bandos.Monstruos.Color)
		label.TextTransparency = 0
		task.delay(3.5, function()
			if label.Parent ~= nil and label.Text == Textos.ErrorConfirmacion then
				Utiles.Tween(label, 0.4, { TextTransparency = 1 }, "Quad")
			end
		end)
	end
end

--[[
	El servidor confirmó: los paneles se van y el nombre del bando estalla en el centro (sale enorme y se asienta
	con un rebote), con su mensaje de bienvenida debajo.
]]
function Interfaz.Confirmar(bando: string)
	bloqueada = true
	resaltado = bando
	local gui = pantalla
	local t = Textos.Bandos[bando]
	if gui == nil or t == nil then
		return
	end
	local contenido = gui:FindFirstChild("Contenido")
	if contenido == nil then
		return
	end
	for _, panel in paneles do
		Utiles.Tween(panel.Grupo, 0.25, { GroupTransparency = 1 }, "Quad")
	end
	for _, hijo in contenido:GetChildren() do
		if hijo:IsA("Frame") then
			for _, objeto in hijo:GetDescendants() do
				if objeto:IsA("TextLabel") then
					Utiles.Tween(objeto, 0.3, { TextTransparency = 1 }, "Quad")
				elseif objeto:IsA("UIStroke") then
					Utiles.Tween(objeto, 0.3, { Transparency = 1 }, "Quad")
				end
			end
		end
	end
	if estado then
		estado.TextTransparency = 1
	end

	local bloque = Instance.new("Frame")
	bloque.Name = "Confirmacion"
	bloque.BackgroundTransparency = 1
	bloque.AnchorPoint = Vector2.new(0.5, 0.5)
	bloque.Position = UDim2.fromScale(0.5, 0.42)
	bloque.Size = UDim2.fromScale(0.9, 0)
	bloque.AutomaticSize = Enum.AutomaticSize.Y
	bloque.Parent = contenido
	lista(bloque, 4)
	-- Solo para el golpe de entrada (grande -> 1): la letra ya tiene su tamaño para la pantalla.
	local escala = Instance.new("UIScale")
	escala.Scale = 2.4
	escala.Parent = bloque

	local nombre = titulo(bloque, t.Nombre, Config.Interfaz.Titulos.NombreConfirmado, FUENTE_TITULO, color(t.Color))
	nombre.TextTransparency = 1
	sombra(nombre, 4)
	local mensaje = etiqueta(bloque, t.Confirmacion, 22, FUENTE_FUERTE, color(Config.Interfaz.Texto))
	mensaje.TextTransparency = 1
	mensaje.LayoutOrder = 2
	sombra(mensaje, 2)
	aplicarLetra()

	-- Impacto: el nombre entra de golpe (grande -> su tamaño, con rebote) y el mensaje aparece después.
	Utiles.Tween(escala, 0.45, { Scale = 1 }, "Back")
	Utiles.Tween(nombre, 0.12, { TextTransparency = 0 }, "Quad")
	task.delay(0.35, function()
		if mensaje.Parent ~= nil then
			Utiles.Tween(mensaje, 0.5, { TextTransparency = 0 }, "Quad")
		end
	end)
end

-- Quita la interfaz.
function Interfaz.Destruir()
	for _, conexion in conexiones do
		conexion:Disconnect()
	end
	table.clear(conexiones)
	table.clear(paneles)
	table.clear(textos)
	if pantalla then
		pantalla:Destroy()
		pantalla = nil
	end
	pie = nil
	estado = nil
	ayuda = nil
	resaltado = nil
end

-- ===== API: cortina negra (fundidos) =====

-- Pone la cortina negra por encima de todo, ya opaca (al entrar al juego, mientras llegan los datos).
function Interfaz.CrearCortina()
	if cortina ~= nil then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "EleccionCortina"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100
	local fondo = Instance.new("Frame")
	fondo.BorderSizePixel = 0
	fondo.BackgroundColor3 = Color3.new(0, 0, 0)
	fondo.BackgroundTransparency = 0
	fondo.Size = UDim2.fromScale(1, 1)
	fondo.Active = false
	fondo.Parent = gui
	cortina = gui
	fondoCortina = fondo
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

--[[
	Funde la cortina hasta `opacidad` (1 = negro, 0 = transparente) en `segundos`. Espera a que termine. Cuando queda
	transparente se APAGA (Enabled = false): una capa a pantalla completa por encima de las zonas no debe estar ahí
	mientras se elige, aunque no se vea.
]]
function Interfaz.Fundir(opacidad: number, segundos: number)
	Interfaz.CrearCortina()
	local gui = cortina
	local fondo = fondoCortina
	if gui == nil or fondo == nil then
		return
	end
	gui.Enabled = true
	local tween = Utiles.Tween(fondo, segundos, { BackgroundTransparency = 1 - opacidad }, "Sine")
	if segundos > 0 then
		tween.Completed:Wait()
	end
	if opacidad <= 0 and cortina == gui then
		gui.Enabled = false
	end
end

-- Quita la cortina (sin fundido).
function Interfaz.QuitarCortina()
	if cortina then
		cortina:Destroy()
		cortina = nil
		fondoCortina = nil
	end
end

return Interfaz
