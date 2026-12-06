--!strict
--[[
	Reaparicion (Elección de bando): deja al personaje SOBRE el terreno al volver al juego.

	PROBADO EN STUDIO: al terminar la elección, el personaje quedaba enterrado (solo se le veía el gorro), sobre todo
	eligiendo muy deprisa. Mientras elige, el servidor lo tiene anclado donde apareció (Servicios/ServicioBandos), con
	la cámara lejos; si ese punto quedó por debajo del terreno, al soltarlo el controlador del planeta redondo
	(client/Experimentos/GravedadPlaneta) no ve suelo debajo y lo deja quieto donde está. Y si se elige muy deprisa,
	la colocación inicial del servidor (delante de su casa, o el viaje a su planeta) puede llegar DESPUÉS de volver.

	Colocar (al cerrar la pantalla, con la imagen en negro, antes de devolver los controles):
	  1. Espera a que el personaje tenga su HumanoidRootPart y a que el servidor lo suelte.
	  2. Deja unos fotogramas para que el terreno de alrededor cargue (StreamingEnabled).
	  3. Busca la superficie con un rayo que baja hacia el centro del planeta desde un poco por encima del personaje
	     (en el planeta redondo, "abajo" es hacia su centro; en las superficies planas, hacia -Y).
	  4. Lo pone Config.Reaparicion.AlturaSobreSuelo studs por encima, de pie y mirando a donde miraba, sin velocidad.
	  5. Si no encuentra suelo (terreno sin cargar), lo lleva a la aparición por defecto de su bando (el puerto).
	Quien llama espera después Config.Reaparicion.FotogramasEspera fotogramas antes de devolver los controles.

	Vigilar (después de devolver los controles): durante Config.Reaparicion.Vigilancia segundos (60) se comprueba que
	la raíz no quede por debajo del TERRENO (solo el Terrain cuenta: estar bajo un tejado no es estar enterrado). Si
	queda, se vuelve a poner encima. Cubre la colocación del servidor que llega tarde. Si al acabar el rayo SIGUE sin
	encontrar terreno (PROBADO EN STUDIO: sin el terreno horneado, generarlo tarda unos 48 s), se lleva al jugador a la
	aparición de su bando. En producción el terreno viene horneado en el lugar y esto no debería hacer falta.

	El personaje es del cliente (propiedad de red), así que moverlo aquí se replica como cualquier otro movimiento.
	Las cuentas (¿está enterrado?, ¿dónde se pone?) están en shared/Eleccion/Suelo y se prueban con Lune.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Eleccion.Config)
local Suelo = require(Shared.Eleccion.Suelo)
local DatosPlanetas = require(Shared.Planetas.Datos)
local Espacio = require(Shared.Planetas.Espacio)
local ExperimentoPlanetaRedondo = require(Shared.Experimentos.PlanetaRedondo)
local NavesConfig = require(Shared.Naves.Config)

local Reaparicion = {}

local vigilancia = 0 -- número de la vigilancia en curso (una nueva anula la anterior)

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

-- Rayo hacia el suelo: ignora al personaje, la escena de la elección, los efectos y lo que no tiene colisión.
local function parametrosSuelo(personaje: Model): RaycastParams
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

-- Rayo que SOLO ve el terreno (para saber si el personaje está debajo de él).
local function parametrosTerreno(): RaycastParams
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Include
	p.FilterDescendantsInstances = { workspace.Terrain }
	p.IgnoreWater = true
	return p
end

-- Pone al personaje de pie en `destino`, con `arriba` como vertical y mirando a donde miraba, sin velocidad.
local function ponerDePie(personaje: Model, raiz: BasePart, destino: Vector3, arriba: Vector3)
	local mirada = raiz.CFrame.LookVector
	local frente = mirada - arriba * mirada:Dot(arriba)
	if frente.Magnitude < 1e-3 then
		local apoyo = if math.abs(arriba.X) < 0.9 then Vector3.xAxis else Vector3.zAxis
		frente = apoyo - arriba * apoyo:Dot(arriba)
	end
	frente = frente.Unit
	raiz.AssemblyLinearVelocity = Vector3.zero
	raiz.AssemblyAngularVelocity = Vector3.zero
	personaje:PivotTo(CFrame.fromMatrix(destino, frente:Cross(arriba), arriba, -frente))
end

-- Busca el suelo bajo la raíz (rayo hacia el centro del planeta). Devuelve el punto, o nil si no hay.
local function sueloBajo(raiz: BasePart, arriba: Vector3, parametros: RaycastParams): Vector3?
	local ajustes = Config.Reaparicion
	local origen = raiz.Position + arriba * ajustes.AlturaRayo
	local golpe = workspace:Raycast(origen, -arriba * ajustes.LargoRayo, parametros)
	return if golpe then golpe.Position else nil
end

--[[
	La aparición por defecto del bando: delante de su puerto. En el planeta redondo (experimento de Studio) es el mismo
	punto que usa server/Experimentos/PlanetaRedondo cuando no hay región montada: 40 studs delante de la boca del
	hangar, que está sobre la esfera de Terrain en la normal de aterrizaje del planeta.
]]
local function aparicionDelBando(bando: string?): Vector3?
	local planeta = Espacio.PlanetaDeBando(bando)
	if planeta == nil then
		return nil
	end
	if ExperimentoPlanetaRedondo.Activado() and planeta == ExperimentoPlanetaRedondo.Planeta then
		local n = DatosPlanetas.Planetas[planeta].NormalAterrizaje
		local normal = Vector3.new(n.X, n.Y, n.Z).Unit
		local hundimiento = (ExperimentoPlanetaRedondo.Terreno :: any).Hundimiento or 0
		local radio = ExperimentoPlanetaRedondo.Radio - hundimiento
		local centro = ExperimentoPlanetaRedondo.Centro()
		local suelo = ExperimentoPlanetaRedondo.Marco(centro + normal * radio, normal, Vector3.zAxis)
		return (suelo * CFrame.new(0, 3.2, -40)).Position
	end
	if DatosPlanetas.AparicionPropia[planeta] then
		return nil -- lo coloca otro sistema y aquí no se sabe dónde
	end
	local punto = Espacio.PuntoAparicion(planeta)
	-- Igual que el servidor (ServicioPlanetas): 3 studs por encima del punto de aparición.
	return Vector3.new(punto.X, punto.Y, punto.Z) + Vector3.new(0, 3, 0)
end

-- Espera a que el personaje tenga raíz y no esté anclado (lo suelta el servidor al elegir). Devuelve la raíz o nil.
local function esperarRaiz(): (Model?, BasePart?)
	local ajustes = Config.Reaparicion
	local jugador = Players.LocalPlayer
	local limite = os.clock() + ajustes.EsperaRaiz
	local personaje = jugador.Character
	while personaje == nil and os.clock() < limite do
		task.wait(0.1)
		personaje = jugador.Character
	end
	if personaje == nil then
		return nil, nil
	end
	local raiz = personaje:WaitForChild("HumanoidRootPart", math.max(0, limite - os.clock()))
	if raiz == nil or not raiz:IsA("BasePart") then
		return nil, nil
	end
	local finAnclaje = os.clock() + ajustes.EsperaDesanclaje
	while raiz.Anchored and os.clock() < finAnclaje do
		task.wait(0.1)
	end
	if raiz.Anchored then
		-- Sigue anclado por el servidor: moverlo desde aquí no se replicaría.
		warn("[Elección] El personaje sigue anclado al volver al juego: no se recoloca")
		return nil, nil
	end
	return personaje, raiz
end

--[[
	Pone al personaje local sobre el terreno (pasos 1 a 5 de arriba). `bando` = el bando elegido (para la aparición
	por defecto). Devuelve true si lo ha colocado.
]]
function Reaparicion.Colocar(bando: string?): boolean
	local ajustes = Config.Reaparicion
	local personaje, raiz = esperarRaiz()
	if personaje == nil or raiz == nil then
		return false
	end
	-- Que el terreno de ese punto esté cargado en este cliente (StreamingEnabled) y le dé tiempo a llegar.
	pcall(function()
		Players.LocalPlayer:RequestStreamAroundAsync(raiz.Position, 5)
	end)
	for _ = 1, math.max(1, ajustes.FotogramasCarga) do
		RunService.Heartbeat:Wait()
	end
	if personaje.Parent == nil or raiz.Parent == nil then
		return false
	end

	local arriba = arribaEn(raiz.Position)
	local suelo = sueloBajo(raiz, arriba, parametrosSuelo(personaje))
	if suelo then
		local d = Suelo.Destino(
			{ suelo.X, suelo.Y, suelo.Z },
			{ arriba.X, arriba.Y, arriba.Z },
			ajustes.AlturaSobreSuelo
		)
		ponerDePie(personaje, raiz, Vector3.new(d[1], d[2], d[3]), arriba)
		return true
	end

	-- Sin suelo (el terreno aún no ha llegado): a la aparición por defecto de su bando.
	local aparicion = aparicionDelBando(bando)
	if aparicion then
		warn(
			"[Elección] No se encontró el suelo al volver al juego: se lleva al personaje a la aparición de su bando"
		)
		ponerDePie(personaje, raiz, aparicion, arribaEn(aparicion))
		return true
	end
	warn("[Elección] No se encontró el suelo al volver al juego: lo vigilará Reaparicion.Vigilar")
	return false
end

-- Espera los fotogramas de Config.Reaparicion.FotogramasEspera (para que la gravedad enganche al personaje).
function Reaparicion.EsperarFotogramas()
	for _ = 1, math.max(1, Config.Reaparicion.FotogramasEspera) do
		RunService.Heartbeat:Wait()
	end
end

--[[
	Durante Config.Reaparicion.Vigilancia segundos, si la raíz queda por debajo del terreno, se vuelve a poner encima.
	No bloquea: corre en su propio hilo. Una vigilancia nueva sustituye a la anterior.
]]
function Reaparicion.Vigilar(bando: string?)
	vigilancia += 1
	local mia = vigilancia
	task.spawn(function()
		local ajustes = Config.Reaparicion
		local terreno = parametrosTerreno()
		local fin = os.clock() + ajustes.Vigilancia
		local sinTerreno = false -- la última comprobación no encontró terreno bajo el personaje
		while os.clock() < fin and vigilancia == mia do
			task.wait(ajustes.IntervaloVigilancia)
			local personaje = Players.LocalPlayer.Character
			local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
			if
				personaje == nil
				or raiz == nil
				or not raiz:IsA("BasePart")
				or raiz.Anchored
				or personaje:GetAttribute(NavesConfig.AtributoPilotando)
			then
				continue
			end
			local arriba = arribaEn(raiz.Position)
			local suelo = sueloBajo(raiz, arriba, terreno)
			sinTerreno = suelo == nil
			if suelo == nil then
				continue
			end
			local alturaSobreSuelo = (raiz.Position - suelo):Dot(arriba)
			if Suelo.Enterrado(alturaSobreSuelo, ajustes.AlturaRaiz, ajustes.Tolerancia) then
				local d = Suelo.Destino(
					{ suelo.X, suelo.Y, suelo.Z },
					{ arriba.X, arriba.Y, arriba.Z },
					ajustes.AlturaSobreSuelo
				)
				ponerDePie(personaje :: Model, raiz, Vector3.new(d[1], d[2], d[3]), arriba)
			end
		end

		-- Plan B: pasado el tiempo, sigue sin haber terreno bajo él: a la aparición de su bando.
		if vigilancia ~= mia or not sinTerreno then
			return
		end
		local personaje = Players.LocalPlayer.Character
		local raiz = personaje and personaje:FindFirstChild("HumanoidRootPart")
		local aparicion = aparicionDelBando(bando)
		if personaje and raiz and raiz:IsA("BasePart") and not raiz.Anchored and aparicion then
			warn("[Elección] Sigue sin haber terreno bajo el personaje: se le lleva a la aparición de su bando")
			ponerDePie(personaje, raiz, aparicion, arribaEn(aparicion))
		end
	end)
end

return Reaparicion
