--!strict
-- VillageAmbient.client.luau
-- Pétalas rosadas 3D sutis nas cerejeiras perto da praça (zero ParticleEmitter) e controle
-- automático de luzes extras da vila ("VillageExtraLight") conforme PerformanceMode.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local PETAL_TAG = "SakuraPetalSource"
local EXTRA_LIGHT_TAG = "VillageExtraLight"
local MAX_PETALS = 28
local MAX_VIEW_DISTANCE = 175

type ActivePetal = {
	Part: Part,
	Vel: Vector3,
	Spin: Vector3,
	Phase: number,
	ExpiresAt: number,
}

local sources: { BasePart } = {}
local extraLights: { PointLight } = {}
local activePetals: { ActivePetal } = {}
local petalFolder: Folder? = nil
local nextSpawnAt = 0
local lastPerfMode: boolean? = nil

local function ensureFolder(): Folder
	if petalFolder and petalFolder.Parent then
		return petalFolder
	end
	local existing = Workspace:FindFirstChild("AmbientNatureVFX")
	if existing and existing:IsA("Folder") then
		petalFolder = existing
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = "AmbientNatureVFX"
	f.Parent = Workspace
	petalFolder = f
	return f
end

local function clearAllPetals()
	for i = #activePetals, 1, -1 do
		local item = activePetals[i]
		if item.Part.Parent then
			item.Part:Destroy()
		end
		activePetals[i] = nil
	end
end

local function createPetalPart(): Part
	local p = Instance.new("Part")
	p.Name = "SakuraPetal3D"
	p.Size = Vector3.new(0.42, 0.05, 0.28)
	p.Material = Enum.Material.SmoothPlastic
	p.Color = if math.random() < 0.45 then Color3.fromRGB(255, 224, 236) else Color3.fromRGB(248, 166, 200)
	p.Transparency = 0.14
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = ensureFolder()
	return p
end

local function syncExtraLights(perfActive: boolean)
	for i = #extraLights, 1, -1 do
		local light = extraLights[i]
		if light.Parent then
			light.Enabled = not perfActive
		else
			extraLights[i] = extraLights[#extraLights]
			extraLights[#extraLights] = nil
		end
	end
end

local function trackSource(inst: Instance)
	if inst:IsA("BasePart") and not table.find(sources, inst) then
		table.insert(sources, inst)
	end
end

local function untrackSource(inst: Instance)
	local idx = table.find(sources, inst :: BasePart)
	if idx then
		sources[idx] = sources[#sources]
		sources[#sources] = nil
	end
end

local function trackExtraLight(inst: Instance)
	if inst:IsA("PointLight") and not table.find(extraLights, inst) then
		table.insert(extraLights, inst)
		inst.Enabled = not AnimeVFX.IsPerformanceMode()
	end
end

local function untrackExtraLight(inst: Instance)
	local idx = table.find(extraLights, inst :: PointLight)
	if idx then
		extraLights[idx] = extraLights[#extraLights]
		extraLights[#extraLights] = nil
	end
end

for _, inst in CollectionService:GetTagged(PETAL_TAG) do
	trackSource(inst)
end
CollectionService:GetInstanceAddedSignal(PETAL_TAG):Connect(trackSource)
CollectionService:GetInstanceRemovedSignal(PETAL_TAG):Connect(untrackSource)

for _, inst in CollectionService:GetTagged(EXTRA_LIGHT_TAG) do
	trackExtraLight(inst)
end
CollectionService:GetInstanceAddedSignal(EXTRA_LIGHT_TAG):Connect(trackExtraLight)
CollectionService:GetInstanceRemovedSignal(EXTRA_LIGHT_TAG):Connect(untrackExtraLight)

RunService.RenderStepped:Connect(function(dt: number)
	local perf = AnimeVFX.IsPerformanceMode()
	if lastPerfMode ~= perf then
		lastPerfMode = perf
		syncExtraLights(perf)
	end

	if perf then
		if #activePetals > 0 then
			clearAllPetals()
		end
		return
	end

	local cam = Workspace.CurrentCamera
	if not cam or #sources == 0 then
		if #activePetals > 0 then
			clearAllPetals()
		end
		return
	end

	local camPos = cam.CFrame.Position
	local now = os.clock()

	for i = #activePetals, 1, -1 do
		local item = activePetals[i]
		local p = item.Part
		if not p.Parent or now >= item.ExpiresAt or p.Position.Y < 0.15 then
			if p.Parent then
				p:Destroy()
			end
			activePetals[i] = activePetals[#activePetals]
			activePetals[#activePetals] = nil
		else
			local sway = math.sin(now * 2.2 + item.Phase) * 1.4
			local stepMove = (item.Vel + Vector3.new(sway, 0, sway * 0.45)) * dt
			local rotStep = CFrame.Angles(item.Spin.X * dt, item.Spin.Y * dt, item.Spin.Z * dt)
			p.CFrame = (p.CFrame + stepMove) * rotStep
		end
	end

	if #activePetals < MAX_PETALS and now >= nextSpawnAt then
		nextSpawnAt = now + 0.18
		local nearby: { BasePart } = {}
		for _, src in sources do
			if src.Parent and (src.Position - camPos).Magnitude <= MAX_VIEW_DISTANCE then
				table.insert(nearby, src)
			end
		end
		if #nearby > 0 then
			local picked = nearby[math.random(1, #nearby)]
			local rad = tonumber(picked:GetAttribute("CanopyRadius")) or 9.0
			local angle = math.random() * math.pi * 2
			local dist = math.random() * rad
			local spawnPos = picked.Position + Vector3.new(math.cos(angle) * dist, (math.random() - 0.5) * 3.0, math.sin(angle) * dist)
			local part = createPetalPart()
			part.CFrame = CFrame.new(spawnPos) * CFrame.Angles(math.random() * 3, math.random() * 3, math.random() * 3)
			table.insert(activePetals, {
				Part = part,
				Vel = Vector3.new(2.2 + math.random() * 1.6, -(2.4 + math.random() * 1.4), 1.1 + math.random() * 1.1),
				Spin = Vector3.new((math.random() - 0.5) * 3.2, (math.random() - 0.5) * 3.6, (math.random() - 0.5) * 3.2),
				Phase = math.random() * math.pi * 2,
				ExpiresAt = now + 6.5,
			})
		end
	end
end)
