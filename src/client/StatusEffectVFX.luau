--!strict

-- VFX clientes modulares para Status Effects (100% geometria 3D pooled + PointLight, zero ParticleEmitter).
-- Novos efeitos (Veneno, Sangramento, Gelo, Raio, etc.) podem ser adicionados na tabela EFFECT_STYLES.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StatusEffects = require(Shared:WaitForChild("StatusEffects"))

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))
local CombatSFX = require(script.Parent:WaitForChild("CombatSFX"))

type StyleDef = {
	LightRange: number,
	LightBrightness: number,
	LoopStep: (target: Model, root: BasePart, def: StatusEffects.StatusEffectDef, perfMode: boolean) -> number,
	OnApplied: (target: Model, root: BasePart, def: StatusEffects.StatusEffectDef) -> (),
	OnTick: (target: Model, root: BasePart, def: StatusEffects.StatusEffectDef, perfMode: boolean) -> (),
	OnEnded: (target: Model, root: BasePart, def: StatusEffects.StatusEffectDef) -> (),
}

type ActiveVisual = {
	Token: number,
	Light: PointLight?,
}

local StatusEffectVFX = {}

local performanceMode = false
local nextToken = 0
local activeVisuals: { [Model]: { [string]: ActiveVisual } } = {}
local destroyingHooked: { [Model]: boolean } = {}

local EFFECT_STYLES: { [string]: StyleDef } = {
	Fire = {
		LightRange = 10,
		LightBrightness = 2.0,
		OnApplied = function(target: Model, root: BasePart, def: StatusEffects.StatusEffectDef)
			AnimeVFX.FlashCharacterRim(target, def.PrimaryColor, 0.24)
			AnimeVFX.SpawnFlameTongues(root.Position - Vector3.new(0, 1.0, 0), 3, def.SecondaryColor, def.PrimaryColor, 0.80, 7.8, 1.8)
			CombatSFX.PlayNatsuBurnTick(root.Position, false)
		end,
		LoopStep = function(_target: Model, root: BasePart, def: StatusEffects.StatusEffectDef, perfMode: boolean): number
			local count = if perfMode then 1 else 2
			AnimeVFX.SpawnFlameTongues(root.Position - Vector3.new(0, 1.3, 0), count, def.SecondaryColor, def.PrimaryColor, 0.68, 7.2, 1.6)
			return if perfMode then 0.22 else 0.14
		end,
		OnTick = function(target: Model, root: BasePart, def: StatusEffects.StatusEffectDef, perfMode: boolean)
			AnimeVFX.FlashCharacterRim(target, def.PrimaryColor, 0.12)
			if not perfMode then
				AnimeVFX.SpawnFlameTongues(root.Position - Vector3.new(0, 0.7, 0), 2, def.SecondaryColor, def.PrimaryColor, 0.56, 6.2, 1.2)
			end
			CombatSFX.PlayNatsuBurnTick(root.Position, false)
		end,
		OnEnded = function(_target: Model, root: BasePart, _def: StatusEffects.StatusEffectDef)
			AnimeVFX.SpawnDustBurst(root.Position, Color3.fromRGB(95, 90, 95), 3)
		end,
	},
	Paralyze = {
		LightRange = 11,
		LightBrightness = 2.6,
		OnApplied = function(target: Model, root: BasePart, def: StatusEffects.StatusEffectDef)
			AnimeVFX.FlashCharacterRim(target, def.PrimaryColor, 0.28)
			AnimeVFX.SpawnLightningArcs(root.Position, 6, def.SecondaryColor, def.PrimaryColor, 3.6, 0.10, 0.18)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(root.Position) * CFrame.Angles(math.rad(70), math.random() * 3.14, 0), 0.9, 4.4, 0.35, def.PrimaryColor, 0.18)
			CombatSFX.PlayImpact(root.Position, { Style = "Punch", Heavy = false, Element = "Lightning" })
		end,
		LoopStep = function(target: Model, root: BasePart, def: StatusEffects.StatusEffectDef, perfMode: boolean): number
			local boltCount = if perfMode then 1 else 2
			local jitterPos = root.Position + Vector3.new((math.random() - 0.5) * 1.2, (math.random() - 0.5) * 1.6, (math.random() - 0.5) * 1.2)
			AnimeVFX.SpawnLightningArcs(jitterPos, boltCount, def.SecondaryColor, def.PrimaryColor, 2.8, 0.08, 0.13)
			if not perfMode then
				AnimeVFX.FlashCharacterRim(target, def.PrimaryColor, 0.10)
			end
			return if perfMode then 0.16 else 0.10
		end,
		OnTick = function(target: Model, root: BasePart, def: StatusEffects.StatusEffectDef, _perfMode: boolean)
			AnimeVFX.FlashCharacterRim(target, def.SecondaryColor, 0.12)
			AnimeVFX.SpawnLightningArcs(root.Position, 3, def.SecondaryColor, def.PrimaryColor, 3.1, 0.09, 0.14)
		end,
		OnEnded = function(_target: Model, root: BasePart, def: StatusEffects.StatusEffectDef)
			AnimeVFX.SpawnSparkShards(root.Position, 5, def.SecondaryColor, def.PrimaryColor, 14, 0.36, 0.05)
		end,
	},
}

local function cleanupVisual(target: Model, statusId: string)
	local bucket = activeVisuals[target]
	if not bucket then
		return
	end
	local vis = bucket[statusId]
	if not vis then
		return
	end
	vis.Token += 1
	if vis.Light and vis.Light.Parent then
		vis.Light:Destroy()
	end
	bucket[statusId] = nil
	if next(bucket) == nil then
		activeVisuals[target] = nil
	end
end

local function ensureVisualLoop(target: Model, statusId: string, def: StatusEffects.StatusEffectDef, style: StyleDef)
	local bucket = activeVisuals[target]
	if bucket and bucket[statusId] then
		return
	end

	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	if not bucket then
		bucket = {}
		activeVisuals[target] = bucket
		if not destroyingHooked[target] then
			destroyingHooked[target] = true
			target.Destroying:Connect(function()
				destroyingHooked[target] = nil
				local b = activeVisuals[target]
				if not b then
					return
				end
				local ids: { string } = {}
				for id in b do
					table.insert(ids, id)
				end
				for _, id in ids do
					cleanupVisual(target, id)
				end
			end)
		end
	end

	nextToken += 1
	local myToken = nextToken

	local light: PointLight? = nil
	if not performanceMode then
		local existingLight = root:FindFirstChild("StatusLight_" .. statusId)
		if existingLight and existingLight:IsA("PointLight") then
			light = existingLight
		else
			local pLight = Instance.new("PointLight")
			pLight.Name = "StatusLight_" .. statusId
			pLight.Color = def.PrimaryColor
			pLight.Range = style.LightRange
			pLight.Brightness = style.LightBrightness
			pLight.Parent = root
			light = pLight
		end
	end

	bucket[statusId] = {
		Token = myToken,
		Light = light,
	}

	task.spawn(function()
		local flagAttr = StatusEffects.GetFlagAttribute(statusId)
		local startedAt = os.clock()

		while target.Parent do
			local curBucket = activeVisuals[target]
			local curVis = if curBucket then curBucket[statusId] else nil
			if not curVis or curVis.Token ~= myToken then
				break
			end

			local hum = target:FindFirstChildOfClass("Humanoid")
			local curRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not hum or hum.Health <= 0 or not curRoot then
				break
			end

			if (os.clock() - startedAt) >= 0.30 then
				if target:GetAttribute(flagAttr) ~= true then
					break
				end
			end

			local stepWait = style.LoopStep(target, curRoot, def, performanceMode)
			task.wait(stepWait)
		end

		local curBucket = activeVisuals[target]
		local curVis = if curBucket then curBucket[statusId] else nil
		if curVis and curVis.Token == myToken then
			cleanupVisual(target, statusId)
		end
	end)
end

function StatusEffectVFX.SetPerformanceMode(enabled: boolean)
	performanceMode = enabled
end

function StatusEffectVFX.OnApplied(target: Model?, statusId: string?)
	if not target or not target.Parent or typeof(statusId) ~= "string" then
		return
	end
	local def = StatusEffects.Get(statusId)
	local style = EFFECT_STYLES[statusId]
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not def or not style or not root then
		return
	end
	ensureVisualLoop(target, statusId, def, style)
	style.OnApplied(target, root, def)
end

function StatusEffectVFX.OnTick(target: Model?, statusId: string?)
	if not target or not target.Parent or typeof(statusId) ~= "string" then
		return
	end
	local def = StatusEffects.Get(statusId)
	local style = EFFECT_STYLES[statusId]
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not def or not style or not root then
		return
	end
	ensureVisualLoop(target, statusId, def, style)
	style.OnTick(target, root, def, performanceMode)
end

function StatusEffectVFX.OnEnded(target: Model?, statusId: string?)
	if not target or typeof(statusId) ~= "string" then
		return
	end
	local def = StatusEffects.Get(statusId)
	local style = EFFECT_STYLES[statusId]
	local hadVisual = activeVisuals[target] ~= nil and activeVisuals[target][statusId] ~= nil
	cleanupVisual(target, statusId)
	if hadVisual and def and style and target.Parent then
		local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			style.OnEnded(target, root, def)
		end
	end
end

function StatusEffectVFX.BindCharacter(character: Model)
	for _, statusId in StatusEffects.Order do
		if character:GetAttribute(StatusEffects.GetFlagAttribute(statusId)) == true then
			local def = StatusEffects.ById[statusId]
			local style = EFFECT_STYLES[statusId]
			if def and style then
				ensureVisualLoop(character, statusId, def, style)
			end
		end
	end
end

return StatusEffectVFX
