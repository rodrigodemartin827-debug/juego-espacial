--!strict
--[[
	Reaparicion (Elección de bando): deja al personaje SOBRE el terreno al volver al juego.

	PROBADO EN STUDIO: al terminar la elección, el personaje quedaba enterrado (solo se le veía el gorro). Mientras
	elige, el servidor lo tiene anclado donde apareció (Servicios/ServicioBandos), con la cámara lejos; si ese punto
	quedó por debajo del terreno (el terreno puede llegar después que el personaje), al soltarlo el controlador del
	planeta redondo (client/Experimentos/GravedadPlaneta) no ve suelo debajo y lo deja quieto donde está, esperando
	a que "llegue" el terreno.

	Al cerrar la pantalla, con la imagen en negro:
	  1. Se busca la superficie con un rayo que baja hacia el centro del planeta, desde un poco por encima del
	     personaje (Config.Reaparicion.AlturaRayo). En el planeta redondo, "abajo" es hacia su centro; en las
	     superficies planas, hacia -Y.
	  2. Se coloca al personaje Config.Reaparicion.AlturaSobreSuelo studs por encima, de pie y mirando a donde miraba,
	     sin velocidad (cae suave hasta sus pies).
	  3. Quien llama espera Config.Reaparicion.FotogramasEspera fotogramas antes de devolver los controles, para que
	     la gravedad del planeta lo enganche ya sobre el suelo.

	El personaje es del cliente (propiedad de red), así que moverlo aquí se replica como cualquier otro movimiento.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Eleccion.Config)
local ExperimentoPlanetaRedondo = require(Shared.Experimentos.PlanetaRedondo)

local Reaparicion = {}

-- "Arriba" en `posicion`: hacia fuera del planeta redondo si está en él; si no, el arriba del mundo.
local function arribaEn(posicion: Vector3): Vector3
	if ExperimentoPlanetaRedondo.Activado() then
		local altura = (posicion - ExperimentoPlanetaRedondo.Centro()).Magnitude - ExperimentoPlanetaRedondo.Radio
		if altura < ExperimentoPlanetaRedondo.Personaje.Alcance then
			return ExperimentoPlanetaRedondo.Arriba(posicion)
		end
	end
	return Vector3.yAxis
end

-- Lo que el rayo ignora: el propio personaje, la escena de la elección y los efectos visuales.
local function parametros(personaje: Model): RaycastParams
	local ignorar: { Instance } = { personaje }
	for _, nombre in { "EscenaEleccion", "VFXLocal" } do
		local carpeta = workspace:FindFirstChild(nombre)
		if carpeta then
			table.insert(ignorar, carpeta)
		end
	end
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.FilterDescendantsInstances = ignorar
	p.IgnoreWater = true
	p.RespectCanCollide = true -- las hojas y los adornos sin colisión no cuentan como suelo
	return p
end

--[[
	Pone al personaje local sobre el terreno. Devuelve true si lo ha colocado (false si no tiene personaje, si el
	servidor aún lo tiene anclado o si el rayo no encuentra suelo: entonces se deja donde está).
]]
function Reaparicion.Colocar(): boolean
	local personaje = Players.LocalPlayer.Character
	local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
	if personaje == nil or raiz == nil or not raiz:IsA("BasePart") then
		return false
	end
	if raiz.Anchored then
		-- Aún anclado por el servidor: moverlo desde aquí no se replicaría.
		warn("[Elección] El personaje sigue anclado al volver al juego: no se recoloca")
		return false
	end

	local ajustes = Config.Reaparicion
	local posicion = raiz.Position
	local arriba = arribaEn(posicion)
	-- Que el terreno de ese punto esté cargado en este cliente antes de buscarlo (StreamingEnabled).
	pcall(function()
		Players.LocalPlayer:RequestStreamAroundAsync(posicion, 5)
	end)
	if personaje.Parent == nil or raiz.Parent == nil then
		return false
	end
	posicion = raiz.Position

	local origen = posicion + arriba * ajustes.AlturaRayo
	local golpe = workspace:Raycast(origen, -arriba * ajustes.LargoRayo, parametros(personaje))
	if golpe == nil then
		warn("[Elección] No se encontró el suelo bajo el personaje al volver al juego: se deja donde está")
		return false
	end

	-- De pie sobre la superficie, mirando hacia donde miraba (su frente proyectado sobre el plano del suelo).
	local destino = golpe.Position + arriba * ajustes.AlturaSobreSuelo
	local frente = raiz.CFrame.LookVector - arriba * raiz.CFrame.LookVector:Dot(arriba)
	if frente.Magnitude < 1e-3 then
		local apoyo = if math.abs(arriba.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
		frente = apoyo - arriba * apoyo:Dot(arriba)
	end
	frente = frente.Unit
	local derecha = frente:Cross(arriba)
	raiz.AssemblyLinearVelocity = Vector3.zero
	raiz.AssemblyAngularVelocity = Vector3.zero
	personaje:PivotTo(CFrame.fromMatrix(destino, derecha, arriba, -frente))
	return true
end

-- Espera los fotogramas de Config.Reaparicion.FotogramasEspera (para que la gravedad enganche al personaje).
function Reaparicion.EsperarFotogramas()
	for _ = 1, math.max(1, Config.Reaparicion.FotogramasEspera) do
		RunService.Heartbeat:Wait()
	end
end

return Reaparicion
