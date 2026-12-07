--!strict

-- Construtor e gerenciador de rotação de mapas da Arena Pública ("Arena") e carregamento do mapa manual de Treinamento:
--   • Modo Training: carrega mapa manual "KonohaMap" de ServerStorage.Maps (clonado como "TrainingGrounds")
--     ou preserva Workspace.KonohaMap no modo de edição rápida do Studio; usa TrainingGroundsBuilder apenas como fallback.
--   • Modo Public ("Arena"): rotaciona automaticamente entre os mapas registrados a cada 10 minutos (600s).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ServerModeConfig = require(Shared:WaitForChild("ServerModeConfig"))

local DestructionService = require(script.Parent:WaitForChild("DestructionService"))
local TrainingGroundsBuilder = require(script.Parent:WaitForChild("TrainingGroundsBuilder"))
local VillageMap = require(script.Parent:WaitForChild("Maps"):WaitForChild("VillageMap"))
local WorldCache = require(script.Parent:WaitForChild("WorldCache"))

export type RotationCallback = (newMapId: string, didRebuild: boolean) -> ()

local ArenaBuilder = {}

ArenaBuilder.ROTATION_INTERVAL_SECONDS = 600
ArenaBuilder.DEFAULT_MANUAL_BOUNDS_RADIUS = 320

local MANUAL_MAP_NAME = "KonohaMap"

local LIGHTING_ATTRIBUTE_NAMES: { string } = {
	"Ambient",
	"Brightness",
	"ClockTime",
	"ColorShift_Bottom",
	"ColorShift_Top",
	"EnvironmentDiffuseScale",
	"EnvironmentSpecularScale",
	"ExposureCompensation",
	"FogColor",
	"FogEnd",
	"FogStart",
	"GeographicLatitude",
	"GlobalShadows",
	"OutdoorAmbient",
	"ShadowSoftness",
}

local MAP_ORDER: { string } = {
	"Village",
}

local MAPS_BY_ID: { [string]: VillageMap.ArenaMapDefinition } = {
	Village = VillageMap,
}

local activeMapIndex = 1
local activeMapId = MAP_ORDER[1]
local rotationToken = 0
local rotationCount = 0
local activeManualTrainingMap: Instance? = nil

local function findStoredManualMap(): Instance?
	local mapsFolder = ServerStorage:FindFirstChild("Maps")
	if not mapsFolder then
		return nil
	end
	return mapsFolder:FindFirstChild(MANUAL_MAP_NAME)
end

local function isInsideManualMap(inst: Instance): boolean
	local wsManual = Workspace:FindFirstChild(MANUAL_MAP_NAME)
	if wsManual and inst:IsDescendantOf(wsManual) then
		return true
	end
	local tg = Workspace:FindFirstChild("TrainingGrounds")
	if tg and tg:GetAttribute("IsManualKonohaMap") == true and inst:IsDescendantOf(tg) then
		return true
	end
	if activeManualTrainingMap and activeManualTrainingMap.Parent and inst:IsDescendantOf(activeManualTrainingMap) then
		return true
	end
	return false
end

local function configureSpawnLocations()
	-- Mantém a SpawnLocation padrão da raiz intangível e invisível sem alterar SpawnLocations dentro do KonohaMap manual
	for _, obj in Workspace:GetDescendants() do
		if obj:IsA("SpawnLocation") and not isInsideManualMap(obj) then
			obj.Anchored = true
			obj.CanCollide = false
			obj.CanQuery = false
			obj.CanTouch = false
			obj.Transparency = 1
			for _, child in obj:GetDescendants() do
				if child:IsA("Decal") or child:IsA("Texture") then
					child.Transparency = 1
				end
			end
		end
	end
end

local function hideDefaultBaseplate()
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Transparency = 1
		baseplate.CanCollide = false
		baseplate.CanQuery = false
		baseplate.CanTouch = false
		baseplate.CastShadow = false
	end
end

local function styleBaseplate(usesTerrain: boolean)
	if usesTerrain then
		hideDefaultBaseplate()
	else
		local baseplate = Workspace:FindFirstChild("Baseplate")
		if baseplate and baseplate:IsA("BasePart") then
			baseplate.Transparency = 0
			baseplate.CanCollide = true
			baseplate.CanQuery = true
			baseplate.CanTouch = true
			baseplate.CastShadow = true
			baseplate.Color = Color3.fromRGB(61, 64, 77)
			baseplate.Material = Enum.Material.SmoothPlastic
		end
		Workspace.Terrain:Clear()
		pcall(function()
			Workspace.Terrain.Decoration = false
		end)
	end
end

local function clearExistingWorlds()
	local existingArena = Workspace:FindFirstChild("BattleArena")
	if existingArena then
		existingArena:Destroy()
	end
	local existingTraining = Workspace:FindFirstChild("TrainingGrounds")
	if existingTraining then
		if activeManualTrainingMap == existingTraining then
			activeManualTrainingMap = nil
		end
		existingTraining:Destroy()
	end
end

local function applyLightingAttributesFrom(source: Instance): boolean
	local appliedAny = false
	local techAttr = source:GetAttribute("Technology")
	if typeof(techAttr) == "string" then
		pcall(function()
			for _, item in Enum.Technology:GetEnumItems() do
				if item.Name == techAttr then
					(Lighting :: any).Technology = item
					appliedAny = true
					break
				end
			end
		end)
	end

	for _, propName in LIGHTING_ATTRIBUTE_NAMES do
		local val = source:GetAttribute(propName)
		if val ~= nil then
			local ok = pcall(function()
				(Lighting :: any)[propName] = val
			end)
			if ok then
				appliedAny = true
			end
		end
	end
	return appliedAny
end

local function applyLightingConfigFolder(configContainer: Instance): boolean
	local appliedAny = applyLightingAttributesFrom(configContainer)

	for _, child in configContainer:GetChildren() do
		if child:IsA("ValueBase") then
			local propName = child.Name
			local val = (child :: any).Value
			if propName == "Technology" and typeof(val) == "string" then
				pcall(function()
					for _, item in Enum.Technology:GetEnumItems() do
						if item.Name == val then
							(Lighting :: any).Technology = item
							appliedAny = true
							break
						end
					end
				end)
			else
				local ok = pcall(function()
					(Lighting :: any)[propName] = val
				end)
				if ok then
					appliedAny = true
				end
			end
		elseif child:IsA("Atmosphere") or child:IsA("Sky") or child:IsA("PostEffect") or child:IsA("Clouds") then
			-- Não sobrescreve objetos que o criador já colocou manualmente em Lighting
			local hasSameClassSingleton = (child:IsA("Atmosphere") or child:IsA("Sky") or child:IsA("Clouds"))
				and (Lighting:FindFirstChildOfClass(child.ClassName) ~= nil)
			local hasSameName = Lighting:FindFirstChild(child.Name) ~= nil
			if not hasSameClassSingleton and not hasSameName then
				local clonedEffect = child:Clone()
				clonedEffect.Parent = Lighting
			end
			appliedAny = true
		end
	end

	return appliedAny
end

local function applyBalancedAnimeLightingNonDestructive()
	pcall(function()
		(Lighting :: any).Technology = Enum.Technology.Future
	end)

	pcall(function()
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.30
		Lighting.ClockTime = 15.8
		Lighting.Brightness = 2.2
		Lighting.Ambient = Color3.fromRGB(72, 76, 88)
		Lighting.OutdoorAmbient = Color3.fromRGB(115, 118, 128)
		Lighting.ColorShift_Top = Color3.fromRGB(246, 228, 202)
		Lighting.ColorShift_Bottom = Color3.fromRGB(72, 80, 98)
		Lighting.EnvironmentDiffuseScale = 0.65
		Lighting.EnvironmentSpecularScale = 0.42
	end)

	-- Só cria Atmosphere / efeitos pós-processamento se ainda não existirem objetos equivalentes em Lighting
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.24
		atmo.Offset = 0.25
		atmo.Glare = 0.15
		atmo.Haze = 1.4
		atmo.Color = Color3.fromRGB(198, 214, 232)
		atmo.Decay = Color3.fromRGB(112, 132, 158)
		atmo.Parent = Lighting
	end

	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "AnimeBloom"
		bloom.Intensity = 0.18
		bloom.Threshold = 1.8
		bloom.Size = 18
		bloom.Parent = Lighting
	end

	if not Lighting:FindFirstChildOfClass("SunRaysEffect") then
		local rays = Instance.new("SunRaysEffect")
		rays.Name = "AnimeSunRays"
		rays.Intensity = 0.08
		rays.Spread = 0.7
		rays.Parent = Lighting
	end

	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "AnimeColorCorrection"
		cc.Saturation = 0.14
		cc.Contrast = 0.06
		cc.Brightness = 0.02
		cc.TintColor = Color3.fromRGB(255, 251, 246)
		cc.Parent = Lighting
	end
end

local function applyManualMapLighting(mapInstance: Instance)
	pcall(function()
		(Lighting :: any).Technology = Enum.Technology.Future
	end)

	local usedCustomLighting = applyLightingAttributesFrom(mapInstance)
	local lightingConfig = mapInstance:FindFirstChild("LightingConfig")
	if lightingConfig then
		if applyLightingConfigFolder(lightingConfig) then
			usedCustomLighting = true
		end
	end

	if not usedCustomLighting then
		applyBalancedAnimeLightingNonDestructive()
	elseif not Lighting:FindFirstChildOfClass("Atmosphere") then
		-- Mesmo com atributos customizados, garante uma Atmosphere suave se o usuário ainda não colocou nenhuma em Lighting
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.24
		atmo.Offset = 0.25
		atmo.Glare = 0.15
		atmo.Haze = 1.4
		atmo.Color = Color3.fromRGB(198, 214, 232)
		atmo.Decay = Color3.fromRGB(112, 132, 158)
		atmo.Parent = Lighting
	end
end

function ArenaBuilder.HasManualTrainingMapAvailable(): boolean
	return (Workspace:FindFirstChild(MANUAL_MAP_NAME) ~= nil) or (findStoredManualMap() ~= nil)
end

function ArenaBuilder.GetManualTrainingMap(): Instance?
	if activeManualTrainingMap and activeManualTrainingMap.Parent == Workspace then
		return activeManualTrainingMap
	end
	local wsManual = Workspace:FindFirstChild(MANUAL_MAP_NAME)
	if wsManual then
		activeManualTrainingMap = wsManual
		return wsManual
	end
	local tg = Workspace:FindFirstChild("TrainingGrounds")
	if tg and tg:GetAttribute("IsManualKonohaMap") == true then
		activeManualTrainingMap = tg
		return tg
	end
	return nil
end

function ArenaBuilder.GetManualBoundsRadius(defaultRadius: number?): number
	local fallback = if typeof(defaultRadius) == "number" and defaultRadius > 0
		then defaultRadius
		else ArenaBuilder.DEFAULT_MANUAL_BOUNDS_RADIUS

	local manualMap = ArenaBuilder.GetManualTrainingMap()
	if manualMap then
		local attr = manualMap:GetAttribute("BoundsRadius")
		if typeof(attr) == "number" and attr > 0 then
			return attr
		end
	end

	local stored = findStoredManualMap()
	if stored then
		local attr = stored:GetAttribute("BoundsRadius")
		if typeof(attr) == "number" and attr > 0 then
			return attr
		end
	end

	return fallback
end

function ArenaBuilder.GetTrainingSpawnBaseCFrame(): (CFrame, SpawnLocation?)
	local manualMap = ArenaBuilder.GetManualTrainingMap()
	if manualMap then
		local manualSpawn = manualMap:FindFirstChildWhichIsA("SpawnLocation", true)
		if manualSpawn then
			local rawLook = manualSpawn.CFrame.LookVector
			local flatLook = Vector3.new(rawLook.X, 0, rawLook.Z)
			if flatLook.Magnitude < 0.001 then
				flatLook = Vector3.new(0, 0, -1)
			else
				flatLook = flatLook.Unit
			end
			local topPos = Vector3.new(
				manualSpawn.Position.X,
				manualSpawn.Position.Y + manualSpawn.Size.Y * 0.5,
				manualSpawn.Position.Z
			)
			return CFrame.lookAt(topPos, topPos + flatLook), manualSpawn
		end

		if manualMap:IsA("Model") then
			local boxCF, boxSize = manualMap:GetBoundingBox()
			local halfX = boxSize.X * 0.5
			local halfZ = boxSize.Z * 0.5
			local originInsideXZ = (math.abs(boxCF.Position.X) <= halfX) and (math.abs(boxCF.Position.Z) <= halfZ)
			if not originInsideXZ and (boxSize.X > 1 or boxSize.Z > 1) then
				local centerFloorEst = Vector3.new(boxCF.Position.X, boxCF.Position.Y - boxSize.Y * 0.25, boxCF.Position.Z)
				return CFrame.lookAt(centerFloorEst, centerFloorEst + Vector3.new(0, 0, -20)), nil
			end
		end
	end

	local rootSpawn = Workspace:FindFirstChildOfClass("SpawnLocation")
	if rootSpawn then
		local rawLook = rootSpawn.CFrame.LookVector
		local flatLook = Vector3.new(rawLook.X, 0, rawLook.Z)
		if flatLook.Magnitude < 0.001 then
			flatLook = Vector3.new(0, 0, -1)
		else
			flatLook = flatLook.Unit
		end
		local topPos = Vector3.new(
			rootSpawn.Position.X,
			rootSpawn.Position.Y + rootSpawn.Size.Y * 0.5,
			rootSpawn.Position.Z
		)
		return CFrame.lookAt(topPos, topPos + flatLook), rootSpawn
	end

	return CFrame.lookAt(Vector3.new(0, 0, 0), Vector3.new(0, 0, -20)), nil
end

function ArenaBuilder.RaycastGroundY(x: number, refY: number, z: number, extraExclude: { Instance }?): number?
	local excludeList = table.clone(WorldCache.GetExcludedInstances(extraExclude))
	local defaultBaseplate = Workspace:FindFirstChild("Baseplate")
	if defaultBaseplate and defaultBaseplate:IsA("BasePart") and not defaultBaseplate.CanCollide then
		table.insert(excludeList, defaultBaseplate)
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true

	-- Raycast vertical de Y + 60 até Y - 120 (alcance total = 180 studs)
	local origin = Vector3.new(x, refY + 60, z)
	local direction = Vector3.new(0, -180, 0)

	for _ = 1, 8 do
		params.FilterDescendantsInstances = excludeList
		local result = Workspace:Raycast(origin, direction, params)
		if not result then
			return nil
		end
		local hitInst = result.Instance
		if hitInst == Workspace.Terrain or hitInst.CanCollide then
			return result.Position.Y
		end
		table.insert(excludeList, hitInst)
	end

	return nil
end

function ArenaBuilder.ResolveGroundedCFrame(
	desiredCF: CFrame,
	feetOffset: number,
	extraExclude: { Instance }?,
	referenceSpawn: SpawnLocation?
): CFrame
	local pos = desiredCF.Position
	local groundY = ArenaBuilder.RaycastGroundY(pos.X, pos.Y, pos.Z, extraExclude)

	-- Caso a SpawnLocation manual esteja sob um arco/telhado alto, refina a partir de logo acima da SpawnLocation
	if referenceSpawn and groundY ~= nil then
		local spawnTopY = referenceSpawn.Position.Y + referenceSpawn.Size.Y * 0.5
		if groundY > spawnTopY + 14 then
			local excludeList = table.clone(WorldCache.GetExcludedInstances(extraExclude))
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.IgnoreWater = true
			local localOrigin = Vector3.new(pos.X, spawnTopY + 6, pos.Z)
			local localDir = Vector3.new(0, -126, 0)
			for _ = 1, 6 do
				params.FilterDescendantsInstances = excludeList
				local subHit = Workspace:Raycast(localOrigin, localDir, params)
				if not subHit then
					break
				end
				if subHit.Instance == Workspace.Terrain or subHit.Instance.CanCollide then
					groundY = subHit.Position.Y
					break
				end
				table.insert(excludeList, subHit.Instance)
			end
		end
	end

	local finalY = if groundY ~= nil then (groundY + feetOffset) else (pos.Y + feetOffset)
	local rawLook = desiredCF.LookVector
	local flatLook = Vector3.new(rawLook.X, 0, rawLook.Z)
	if flatLook.Magnitude < 0.001 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end
	local finalPos = Vector3.new(pos.X, finalY, pos.Z)
	return CFrame.lookAt(finalPos, finalPos + flatLook)
end

function ArenaBuilder.StopRotationLoop()
	rotationToken += 1
	Workspace:SetAttribute("ArenaNextRotationAt", nil)
end

function ArenaBuilder.GetActiveMapId(): string
	return activeMapId
end

function ArenaBuilder.GetMapOrder(): { string }
	return table.clone(MAP_ORDER)
end

function ArenaBuilder.GetSpawnCFrame(index: number?): CFrame
	local mapDef = MAPS_BY_ID[activeMapId] or VillageMap
	local points = mapDef.SpawnPoints
	if #points == 0 then
		return CFrame.lookAt(Vector3.new(0, 4, 0), Vector3.new(0, 4, -20))
	end
	local idx = if index ~= nil
		then ((math.floor(index) - 1) % #points) + 1
		else math.random(1, #points)
	return points[idx]
end

function ArenaBuilder.IsInsideBounds(pos: Vector3, isTraining: boolean, overrideBoundsRadius: number?): boolean
	if isTraining then
		local manualMap = ArenaBuilder.GetManualTrainingMap()
		if manualMap then
			local spawnBaseCF = ArenaBuilder.GetTrainingSpawnBaseCFrame()
			local minYAttr = manualMap:GetAttribute("VoidY") or manualMap:GetAttribute("MinY")
			local minSafeY = if typeof(minYAttr) == "number"
				then minYAttr
				else math.min(-80, spawnBaseCF.Position.Y - 100)
			if pos.Y < minSafeY then
				return false
			end

			local radius = if typeof(overrideBoundsRadius) == "number" and overrideBoundsRadius > 0
				then overrideBoundsRadius
				else ArenaBuilder.GetManualBoundsRadius(ArenaBuilder.DEFAULT_MANUAL_BOUNDS_RADIUS)
			local rSq = radius * radius

			local dxSpawn = pos.X - spawnBaseCF.Position.X
			local dzSpawn = pos.Z - spawnBaseCF.Position.Z
			if (dxSpawn * dxSpawn + dzSpawn * dzSpawn) <= rSq then
				return true
			end

			if manualMap:IsA("Model") then
				local boxCF = manualMap:GetBoundingBox()
				local dxBox = pos.X - boxCF.Position.X
				local dzBox = pos.Z - boxCF.Position.Z
				if (dxBox * dxBox + dzBox * dzBox) <= rSq then
					return true
				end
			else
				if (pos.X * pos.X + pos.Z * pos.Z) <= rSq then
					return true
				end
			end

			return false
		end

		if pos.Y < -14 then
			return false
		end
		local nx = (pos.X - 22) / 218
		local nz = (pos.Z + 4) / 194
		return (nx * nx + nz * nz) <= 1.06
	end

	if pos.Y < -14 then
		return false
	end
	local mapDef = MAPS_BY_ID[activeMapId]
	if mapDef then
		return mapDef.IsInsideBounds(pos)
	end
	return (pos.X * pos.X + pos.Z * pos.Z) <= (240 * 240)
end

function ArenaBuilder.Build(isTrainingOverride: boolean?, mapIdOverride: string?)
	configureSpawnLocations()
	clearExistingWorlds()

	local isTraining = if isTrainingOverride ~= nil
		then isTrainingOverride
		else ServerModeConfig.IsTrainingMode(Workspace)

	if isTraining then
		ArenaBuilder.StopRotationLoop()
		Workspace:SetAttribute("ArenaMapId", nil)

		local storedKonoha = findStoredManualMap()
		local workspaceKonoha = Workspace:FindFirstChild(MANUAL_MAP_NAME)

		if workspaceKonoha then
			-- Modo de edição rápida no Studio: preserva Workspace.KonohaMap sem destruí-lo nem limpar o Terrain
			hideDefaultBaseplate()
			activeManualTrainingMap = workspaceKonoha
			applyManualMapLighting(workspaceKonoha)
			WorldCache.Init()
			DestructionService.Init()
			return
		end

		if storedKonoha then
			-- Carrega ServerStorage.Maps.KonohaMap sem limpar Workspace.Terrain e sem rodar TrainingGroundsBuilder
			hideDefaultBaseplate()
			local clonedMap = storedKonoha:Clone()
			clonedMap.Name = "TrainingGrounds"
			clonedMap:SetAttribute("IsManualKonohaMap", true)
			clonedMap.Parent = Workspace
			activeManualTrainingMap = clonedMap
			applyManualMapLighting(clonedMap)
			WorldCache.Init()
			DestructionService.Init()
			return
		end

		-- Fallback procedural caso nenhum KonohaMap exista em ServerStorage.Maps nem no Workspace
		activeManualTrainingMap = nil
		styleBaseplate(true)
		local ok, err = xpcall(TrainingGroundsBuilder.Build, debug.traceback)
		if not ok then
			warn("[ArenaBuilder] Falha ao construir TrainingGrounds:", err)
			styleBaseplate(false)
		end
		WorldCache.Init()
		DestructionService.Init()
		return
	end

	activeManualTrainingMap = nil
	local chosenId = if mapIdOverride and MAPS_BY_ID[mapIdOverride]
		then mapIdOverride
		else activeMapId
	local mapDef = MAPS_BY_ID[chosenId] or VillageMap
	activeMapId = mapDef.Id
	local foundIdx = table.find(MAP_ORDER, activeMapId)
	activeMapIndex = if foundIdx then foundIdx else 1

	styleBaseplate(mapDef.UsesTerrain)

	local arena = Instance.new("Model")
	arena.Name = "BattleArena"
	arena:SetAttribute("MapId", activeMapId)
	arena.Parent = Workspace

	local ok, err = xpcall(function()
		mapDef.Build(arena)
	end, debug.traceback)
	if not ok then
		warn("[ArenaBuilder] Falha ao construir mapa da Arena (" .. activeMapId .. "):", err)
	end

	WorldCache.Init()
	DestructionService.Init()

	Workspace:SetAttribute("ArenaMapId", activeMapId)
	Workspace:SetAttribute("ArenaRotationInterval", ArenaBuilder.ROTATION_INTERVAL_SECONDS)
end

function ArenaBuilder.SetArenaMap(mapId: string, onRotated: RotationCallback?, forceRebuild: boolean?): boolean
	if not MAPS_BY_ID[mapId] or ServerModeConfig.IsTrainingMode(Workspace) then
		return false
	end
	local shouldRebuild = forceRebuild == true or mapId ~= activeMapId
	if shouldRebuild then
		ArenaBuilder.Build(false, mapId)
	else
		DestructionService.RestoreAll()
		Workspace:SetAttribute("ArenaMapId", activeMapId)
	end
	rotationCount += 1
	Workspace:SetAttribute("ArenaRotationCount", rotationCount)
	if onRotated then
		onRotated(activeMapId, shouldRebuild)
	end
	return true
end

function ArenaBuilder.RotateToNextMap(onRotated: RotationCallback?, forceRebuild: boolean?)
	if ServerModeConfig.IsTrainingMode(Workspace) or #MAP_ORDER == 0 then
		return
	end
	local nextIndex = (activeMapIndex % #MAP_ORDER) + 1
	local nextId = MAP_ORDER[nextIndex]
	ArenaBuilder.SetArenaMap(nextId, onRotated, forceRebuild)
end

function ArenaBuilder.StartRotationLoop(onRotated: RotationCallback?)
	if ServerModeConfig.IsTrainingMode(Workspace) then
		ArenaBuilder.StopRotationLoop()
		return
	end

	rotationToken += 1
	local myToken = rotationToken

	task.spawn(function()
		while rotationToken == myToken do
			if ServerModeConfig.IsTrainingMode(Workspace) then
				break
			end
			local nextSwitchAt = Workspace:GetServerTimeNow() + ArenaBuilder.ROTATION_INTERVAL_SECONDS
			Workspace:SetAttribute("ArenaNextRotationAt", nextSwitchAt)
			task.wait(ArenaBuilder.ROTATION_INTERVAL_SECONDS)
			if rotationToken ~= myToken or ServerModeConfig.IsTrainingMode(Workspace) then
				break
			end
			ArenaBuilder.RotateToNextMap(onRotated, false)
		end
	end)
end

return ArenaBuilder
