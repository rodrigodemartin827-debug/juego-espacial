--!strict
--[[
	Iluminacion (Elección de bando): la luz de la escena de elección y la vuelta EXACTA a la del juego.

	Lighting es global: lo que la escena cambie lo ve después el juego. PROBADO EN STUDIO:
	  - Al elegir Monstruos y volver, el mundo salía casi negro: la escena cambiaba la hora, la luz ambiente y la
	    exposición en cada fotograma y no devolvía nada.
	  - Con /reiniciarbando desde el planeta humano, la escena salía con el cielo azul del día de fondo: no apartaba el
	    cielo, la atmósfera ni las nubes del juego.

	Al montar la escena (Guardar):
	  1. Se guardan TODAS las propiedades de Lighting que se tocan (PROPIEDADES, abajo).
	  2. Se apartan (Parent = nil, recordando dónde estaban) los Sky y Atmosphere del juego, y se apagan sus efectos de
	     postprocesado (Bloom, ColorCorrection, Blur, SunRays, DepthOfField), salvo los propios de la escena y de los
	     VFX (Config.Iluminacion.EfectosPropios). Lo que aparezca en Lighting mientras tanto, también.
	  3. Se apagan las nubes del terreno (Clouds).
	  4. Se pone un cielo propio (espacio negro con estrellas, sin sol ni luna) y la luz de la escena
	     (Config.Iluminacion.Escena: luz ambiente negra, medianoche...), que la escena repite en cada fotograma por si
	     otro sistema la toca (Aplicar).

	Al cerrar (Restaurar): se quita el cielo propio, se devuelven las propiedades guardadas, los cielos, atmósferas y
	efectos a su sitio, y las nubes como estaban, y se pide al ambiente de los planetas (client/Planetas/Ambiente) que
	recalcule su luz desde cero, igual que tras una transición. Funciona igual para los dos bandos.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Eleccion.Config)
local Ambiente = require(script.Parent.Parent.Planetas.Ambiente)
local Utiles = require(script.Parent.Parent.VFX.Utiles)

local Iluminacion = {}

-- Propiedades de Lighting que se guardan y se devuelven.
local PROPIEDADES = {
	"Ambient",
	"OutdoorAmbient",
	"Brightness",
	"ClockTime",
	"GeographicLatitude",
	"ExposureCompensation",
	"EnvironmentDiffuseScale",
	"EnvironmentSpecularScale",
	"FogStart",
	"FogEnd",
	"FogColor",
	"ColorShift_Top",
	"ColorShift_Bottom",
	"GlobalShadows",
	"ShadowSoftness",
}

local NOMBRE_CIELO = "CieloEleccion"

type Guardado = {
	Propiedades: { [string]: any },
	Apartados: { { Objeto: Instance, Padre: Instance? } }, -- cielos y atmósferas del juego (Parent = nil)
	Apagados: { { Efecto: PostEffect, Enabled: boolean } }, -- efectos de postprocesado del juego
	Nubes: { Objeto: Clouds, Enabled: boolean }?,
	Cielo: Sky,
	Conexion: RBXScriptConnection,
}

local guardado: Guardado? = nil

-- La luz de la escena ya convertida a tipos de Roblox (los colores van en hexadecimal en Config).
local luzEscena: { [string]: any } = {}
for propiedad, valor in Config.Iluminacion.Escena :: { [string]: any } do
	luzEscena[propiedad] = if type(valor) == "string" then Utiles.Hex(valor) else valor
end

local function propio(objeto: Instance): boolean
	return objeto.Name == NOMBRE_CIELO or table.find(Config.Iluminacion.EfectosPropios, objeto.Name) ~= nil
end

-- Aparta o apaga un hijo de Lighting que no sea de la escena (cielo, atmósfera o efecto).
local function neutralizar(estado: Guardado, objeto: Instance)
	if propio(objeto) then
		return
	end
	if objeto:IsA("Sky") or objeto:IsA("Atmosphere") then
		local apartado: Instance = objeto
		table.insert(estado.Apartados, { Objeto = apartado, Padre = apartado.Parent })
		apartado.Parent = nil
	elseif objeto:IsA("PostEffect") and objeto.Enabled then
		table.insert(estado.Apagados, { Efecto = objeto, Enabled = true })
		objeto.Enabled = false
	end
end

-- ¿Está guardada la luz del juego (la escena tiene la suya)?
function Iluminacion.Activa(): boolean
	return guardado ~= nil
end

-- Guarda la luz del juego y pone la de la escena: fondo negro de espacio. Si ya estaba guardada, no hace nada.
function Iluminacion.Guardar()
	if guardado ~= nil then
		return
	end
	local propiedades = {}
	for _, nombre in PROPIEDADES do
		local ok, valor = pcall(function()
			return (Lighting :: any)[nombre]
		end)
		if ok then
			propiedades[nombre] = valor
		end
	end

	local cielo = Instance.new("Sky")
	cielo.Name = NOMBRE_CIELO
	cielo.StarCount = Config.Iluminacion.Cielo.Estrellas
	cielo.CelestialBodiesShown = false

	local estado: Guardado = {
		Propiedades = propiedades,
		Apartados = {},
		Apagados = {},
		Nubes = nil,
		Cielo = cielo,
		Conexion = nil :: any,
	}
	guardado = estado

	for _, hijo in Lighting:GetChildren() do
		neutralizar(estado, hijo)
	end
	-- Lo que aparezca mientras tanto (otro sistema que ponga su cielo o un efecto) se aparta también.
	estado.Conexion = Lighting.ChildAdded:Connect(function(hijo: Instance)
		if guardado == estado then
			task.defer(neutralizar, estado, hijo)
		end
	end)

	local nubes = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if nubes then
		estado.Nubes = { Objeto = nubes, Enabled = nubes.Enabled }
		nubes.Enabled = false
	end

	cielo.Parent = Lighting
	Iluminacion.Aplicar()
end

-- Pone la luz de la escena (solo lo que haya cambiado). La escena lo llama en cada fotograma.
function Iluminacion.Aplicar()
	for propiedad, valor in luzEscena do
		if (Lighting :: any)[propiedad] ~= valor then
			(Lighting :: any)[propiedad] = valor
		end
	end
end

-- Devuelve la luz del juego exactamente como estaba antes de la escena. Se puede llamar aunque no esté guardada.
function Iluminacion.Restaurar()
	local estado = guardado
	if estado == nil then
		return
	end
	guardado = nil
	estado.Conexion:Disconnect()
	estado.Cielo:Destroy()

	for nombre, valor in estado.Propiedades do
		pcall(function()
			(Lighting :: any)[nombre] = valor
		end)
	end
	for _, apartado in estado.Apartados do
		-- Si otro sistema lo destruyó o lo movió mientras tanto, se deja como esté.
		pcall(function()
			if apartado.Objeto.Parent == nil then
				apartado.Objeto.Parent = apartado.Padre
			end
		end)
	end
	for _, apagado in estado.Apagados do
		pcall(function()
			apagado.Efecto.Enabled = apagado.Enabled
		end)
	end
	local nubes = estado.Nubes
	if nubes then
		pcall(function()
			nubes.Objeto.Enabled = nubes.Enabled
		end)
	end

	-- El ambiente de los planetas recalcula su luz y su cielo desde cero en el próximo fotograma (como tras una
	-- transición), ya con el jugador donde corresponda: también si el servidor lo ha llevado a otro planeta.
	Ambiente.Reiniciar()
end

return Iluminacion
