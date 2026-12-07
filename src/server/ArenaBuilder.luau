--!strict

-- Construtor e gerenciador de rotação de mapas da Arena Pública ("Arena"):
--   • Modo Training: constrói TrainingGrounds estático e interrompe rotação.
--   • Modo Public ("Arena"): rotaciona automaticamente entre os mapas registrados a cada 10 minutos (600s).
--   • Primeiro mapa ativo: "Village".

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ServerModeConfig = require(Shared:WaitForChild("ServerModeConfig"))

local DestructionService = require(script.Parent:WaitForChild("DestructionService"))
local TrainingGroundsBuilder = require(script.Parent:WaitForChild("TrainingGroundsBuilder"))
local VillageMap = require(script.Parent:WaitForChild("Maps"):WaitForChild("VillageMap"))

export type RotationCallback = (newMapId: string, didRebuild: boolean) -> ()

local ArenaBuilder = {}

ArenaBuilder.ROTATION_INTERVAL_SECONDS = 600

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

local function configureSpawnLocations()
	-- Mantém toda SpawnLocation intangível e invisível para não criar degrau no centro da arena
	for _, obj in Workspace:GetDescendants() do
		if obj:IsA("SpawnLocation") then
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

local function styleBaseplate(usesTerrain: boolean)
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		if usesTerrain then
			baseplate.Transparency = 1
			baseplate.CanCollide = false
			baseplate.CanQuery = false
			baseplate.CanTouch = false
			baseplate.CastShadow = false
		else
			baseplate.Transparency = 0
			baseplate.CanCollide = true
			baseplate.CanQuery = true
			baseplate.CanTouch = true
			baseplate.CastShadow = true
			baseplate.Color = Color3.fromRGB(61, 64, 77)
			baseplate.Material = Enum.Material.SmoothPlastic
		end
	end

	if not usesTerrain then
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
		existingTraining:Destroy()
	end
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

function ArenaBuilder.IsInsideBounds(pos: Vector3, isTraining: boolean): boolean
	if pos.Y < -14 then
		return false
	end
	if isTraining then
		local nx = (pos.X - 22) / 218
		local nz = (pos.Z + 4) / 194
		return (nx * nx + nz * nz) <= 1.06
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
		styleBaseplate(true)
		local ok, err = xpcall(TrainingGroundsBuilder.Build, debug.traceback)
		if not ok then
			warn("[ArenaBuilder] Falha ao construir TrainingGrounds:", err)
			styleBaseplate(false)
		end
		return
	end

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
