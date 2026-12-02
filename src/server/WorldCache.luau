--!strict

-- Cache reativo de instâncias ignoradas em raycasts de mundo (personagens, dummies, clones e pastas de VFX).
-- Elimina varreduras Workspace:GetChildren() e alocações repetidas a cada frame/tick de combate.

local Workspace = game:GetService("Workspace")

local WorldCache = {}

local IGNORED_FOLDER_NAMES: { [string]: boolean } = {
	AnimeVFX = true,
	AnimeVFXFolder = true,
	AnimeVFXPool = true,
	VFX = true,
	HitboxDebug = true,
}

local trackedSet: { [Instance]: boolean } = {}
local trackedList: { Instance } = {}
local initialized = false

local function addInstance(inst: Instance)
	if trackedSet[inst] then
		return
	end
	trackedSet[inst] = true
	table.insert(trackedList, inst)
end

local function removeInstance(inst: Instance)
	if not trackedSet[inst] then
		return
	end
	trackedSet[inst] = nil
	local idx = table.find(trackedList, inst)
	if idx then
		local n = #trackedList
		trackedList[idx] = trackedList[n]
		trackedList[n] = nil
	end
end

local function evaluateChild(child: Instance)
	if IGNORED_FOLDER_NAMES[child.Name] then
		addInstance(child)
		return
	end
	if child:IsA("Model") then
		if child:FindFirstChildOfClass("Humanoid") then
			addInstance(child)
		else
			local conn: RBXScriptConnection? = nil
			conn = child.ChildAdded:Connect(function(sub: Instance)
				if sub:IsA("Humanoid") then
					addInstance(child)
					if conn then
						conn:Disconnect()
						conn = nil
					end
				end
			end)
			child.Destroying:Connect(function()
				if conn then
					conn:Disconnect()
					conn = nil
				end
			end)
		end
	end
end

function WorldCache.Init()
	if initialized then
		return
	end
	initialized = true

	for _, child in Workspace:GetChildren() do
		evaluateChild(child)
	end
	Workspace.ChildAdded:Connect(evaluateChild)
	Workspace.ChildRemoved:Connect(removeInstance)
end

function WorldCache.GetExcludedInstances(extraExclude: { Instance }?): { Instance }
	WorldCache.Init()
	if not extraExclude or #extraExclude == 0 then
		return trackedList
	end
	local combined = table.clone(trackedList)
	for _, extra in extraExclude do
		if extra and not trackedSet[extra] then
			table.insert(combined, extra)
		end
	end
	return combined
end

return WorldCache
