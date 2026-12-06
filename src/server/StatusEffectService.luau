--!strict

-- Serviço servidor centralizado de Status Effects (Fogo e futuros efeitos contínuos).
-- Gerencia duração, ticks de dano em Heartbeat único, refresh/stacking, atribuição de kill/assist
-- via ProgressionService.TagHit e replicação leve para VFX/HUD nos clientes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local StatusEffects = require(Shared:WaitForChild("StatusEffects"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))

export type ApplyOpts = {
	Duration: number?,
	TotalDamage: number?,
	TickInterval: number?,
	SourceSkillId: string?,
	CanKill: boolean?,
	SkipElementalTrigger: boolean?,
}

type ActiveStatusInstance = {
	Id: string,
	Def: StatusEffects.StatusEffectDef,
	Attacker: Model?,
	SourceSkillId: string?,
	Duration: number,
	StartedAt: number,
	ExpiresAt: number,
	NextTickAt: number,
	TickInterval: number,
	DamagePerTick: number,
	Stacks: number,
	CanKill: boolean,
	Token: number,
}

local StatusEffectService = {}

local activeByTarget: { [Model]: { [string]: ActiveStatusInstance } } = {}
local destroyingConns: { [Model]: RBXScriptConnection } = {}
local lastOverloadAt: { [Model]: number } = {}
local lastWaterConductAt: { [Model]: number } = {}
local heartbeatConn: RBXScriptConnection? = nil
local tokenCounter = 0

local function getVfxRemote(): RemoteEvent?
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		return nil
	end
	local r = remotes:FindFirstChild(Constants.Remotes.CombatVFX)
	if r and r:IsA("RemoteEvent") then
		return r
	end
	return nil
end

local function isNonCombatModel(target: Model): boolean
	return target:GetAttribute("IsShadowClone") == true
		or target:GetAttribute("IsDefenseClone") == true
		or target:FindFirstChild("CloneOwner") ~= nil
end

local function clearTargetAttributes(target: Model, statusId: string)
	if not target.Parent then
		return
	end
	target:SetAttribute(StatusEffects.GetFlagAttribute(statusId), nil)
	target:SetAttribute(StatusEffects.GetUntilAttribute(statusId), nil)
end

local function stampTargetAttributes(target: Model, statusId: string, duration: number)
	if not target.Parent then
		return
	end
	target:SetAttribute(StatusEffects.GetFlagAttribute(statusId), true)
	target:SetAttribute(StatusEffects.GetUntilAttribute(statusId), Workspace:GetServerTimeNow() + duration)
end

local function cleanupTargetBucketIfEmpty(target: Model)
	local bucket = activeByTarget[target]
	if bucket and next(bucket) == nil then
		activeByTarget[target] = nil
	end
	if next(activeByTarget) == nil and heartbeatConn then
		heartbeatConn:Disconnect()
		heartbeatConn = nil
	end
end

local function removeEntry(target: Model, statusId: string, notifyClients: boolean)
	local bucket = activeByTarget[target]
	if not bucket or not bucket[statusId] then
		clearTargetAttributes(target, statusId)
		return
	end
	bucket[statusId] = nil
	clearTargetAttributes(target, statusId)
	cleanupTargetBucketIfEmpty(target)

	if statusId == "Paralyze" and target.Parent and target:GetAttribute("State") == Constants.States.Stunned then
		local hum = target:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.WalkSpeed = 2
		end
	end

	if notifyClients and target.Parent then
		local vfxRemote = getVfxRemote()
		if vfxRemote then
			vfxRemote:FireAllClients("StatusEffectEnded", {
				Target = target,
				StatusId = statusId,
			})
		end
	end
end

local function ensureHeartbeatRunning()
	if heartbeatConn then
		return
	end
	heartbeatConn = RunService.Heartbeat:Connect(function()
		if next(activeByTarget) == nil then
			if heartbeatConn then
				heartbeatConn:Disconnect()
				heartbeatConn = nil
			end
			return
		end

		local now = os.clock()
		local vfxRemote = getVfxRemote()

		local targetsSnapshot: { Model } = {}
		for target in activeByTarget do
			table.insert(targetsSnapshot, target)
		end

		for _, target in targetsSnapshot do
			local bucket = activeByTarget[target]
			if not bucket then
				continue
			end

			local hum = if target.Parent then target:FindFirstChildOfClass("Humanoid") else nil
			local isAlive = target.Parent ~= nil and hum ~= nil and hum.Health > 0

			local statusIds: { string } = {}
			for statusId in bucket do
				table.insert(statusIds, statusId)
			end

			for _, statusId in statusIds do
				local entry = bucket[statusId]
				if not entry then
					continue
				end

				if not isAlive then
					removeEntry(target, statusId, target.Parent ~= nil)
					continue
				end

				local curHum = hum :: Humanoid
				while now >= entry.NextTickAt and entry.NextTickAt <= (entry.ExpiresAt + 0.03) do
					entry.NextTickAt += entry.TickInterval
					if not target.Parent or not curHum.Parent or curHum.Health <= 0 then
						isAlive = false
						break
					end

					local rawDmg = entry.DamagePerTick * entry.Stacks
					local dmg = if entry.CanKill
						then rawDmg
						else math.min(rawDmg, math.max(0, curHum.Health - 1))

					if dmg > 0 then
						if entry.Attacker and entry.Attacker.Parent then
							ProgressionService.TagHit(entry.Attacker, target, entry.Def.DisplayName)
						end
						curHum:TakeDamage(dmg)
						if vfxRemote then
							vfxRemote:FireAllClients("StatusEffectTick", {
								Attacker = entry.Attacker,
								Target = target,
								StatusId = statusId,
								Damage = dmg,
							})
						end
					end

					if curHum.Health <= 0 then
						isAlive = false
						break
					end
				end

				if not isAlive or now >= entry.ExpiresAt then
					removeEntry(target, statusId, target.Parent ~= nil)
				end
			end
		end
	end)
end

local function ensureTargetCleanupHook(target: Model)
	if destroyingConns[target] then
		return
	end
	destroyingConns[target] = target.Destroying:Connect(function()
		local bucket = activeByTarget[target]
		activeByTarget[target] = nil
		destroyingConns[target] = nil
		lastOverloadAt[target] = nil
		lastWaterConductAt[target] = nil
		if bucket then
			table.clear(bucket)
		end
		if next(activeByTarget) == nil and heartbeatConn then
			heartbeatConn:Disconnect()
			heartbeatConn = nil
		end
	end)
end

function StatusEffectService.Init()
	-- Mantido para simetria com os demais serviços em init.server.luau
end

function StatusEffectService.TriggerElementalHit(
	target: Model?,
	attacker: Model?,
	element: string,
	vfxRemoteOverride: RemoteEvent?
): boolean
	if not target or not target.Parent or isNonCombatModel(target) then
		return false
	end
	local hum = target:FindFirstChildOfClass("Humanoid")
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or hum.Health <= 0 or not root then
		return false
	end

	ensureTargetCleanupHook(target)
	local now = os.clock()
	local vfxRemote = vfxRemoteOverride or getVfxRemote()
	local triggered = false

	-- 1) Condutividade na Água: golpe Lightning com alvo pisando em Enum.Material.Water
	if element == "Lightning" and hum.FloorMaterial == Enum.Material.Water then
		local lastWater = lastWaterConductAt[target]
		if not lastWater or (now - lastWater) >= 6.0 then
			lastWaterConductAt[target] = now
			triggered = true
			if (not StatusEffectService.Has(target, "Paralyze")) or StatusEffectService.GetRemaining(target, "Paralyze") < 0.6 then
				StatusEffectService.Apply(target, attacker, "Paralyze", {
					Duration = 0.6,
					SourceSkillId = "WaterConductivity",
					SkipElementalTrigger = true,
				})
			end
			if vfxRemote then
				vfxRemote:FireAllClients("ElementalReaction", {
					Reaction = "WaterConductivity",
					Attacker = attacker,
					Target = target,
					Position = Vector3.new(root.Position.X, root.Position.Y - 2.6, root.Position.Z),
				})
			end
		end
	end

	-- 2) Sobrecarga (Fire + Paralyze): consome status anterior +8 de dano + estouro elemental (cooldown 4s/alvo)
	local hasParalyze = target:GetAttribute(StatusEffects.GetFlagAttribute("Paralyze")) == true
		or StatusEffectService.Has(target, "Paralyze")
	local hasFire = target:GetAttribute(StatusEffects.GetFlagAttribute("Fire")) == true
		or StatusEffectService.Has(target, "Fire")
	local shouldOverload = (element == "Fire" and hasParalyze) or (element == "Lightning" and hasFire)
	if shouldOverload then
		local lastOverload = lastOverloadAt[target]
		if not lastOverload or (now - lastOverload) >= 4.0 then
			lastOverloadAt[target] = now
			triggered = true
			if element == "Fire" then
				StatusEffectService.Remove(target, "Paralyze")
			else
				StatusEffectService.Remove(target, "Fire")
			end
			if hum.Health > 0 then
				ProgressionService.TagHit(attacker, target, "Overload")
				hum:TakeDamage(8)
			end
			if vfxRemote then
				vfxRemote:FireAllClients("ElementalReaction", {
					Reaction = "Overload",
					Attacker = attacker,
					Target = target,
					Position = root.Position,
					BonusDamage = 8,
				})
			end
		end
	end

	return triggered
end

function StatusEffectService.Apply(target: Model?, attacker: Model?, statusId: string, opts: ApplyOpts?): boolean
	if not target or not target.Parent or isNonCombatModel(target) then
		return false
	end
	local def = StatusEffects.Get(statusId)
	if not def then
		return false
	end
	local hum = target:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end

	if not (opts and opts.SkipElementalTrigger) then
		if statusId == "Fire" then
			StatusEffectService.TriggerElementalHit(target, attacker, "Fire", nil)
			if hum.Health <= 0 then
				return false
			end
		elseif statusId == "Paralyze" and opts and (opts.SourceSkillId == "Chidori" or opts.SourceSkillId == "Lightning") then
			StatusEffectService.TriggerElementalHit(target, attacker, "Lightning", nil)
			if hum.Health <= 0 then
				return false
			end
		end
	end

	local duration = math.max(0.1, if opts and opts.Duration ~= nil then opts.Duration else def.Duration)
	local tickInterval = math.max(0.1, if opts and opts.TickInterval ~= nil then opts.TickInterval else def.TickInterval)
	local totalDamage = math.max(0, if opts and opts.TotalDamage ~= nil then opts.TotalDamage else def.TotalDamage)
	local tickCount = math.max(1, math.round(duration / tickInterval))
	local damagePerTick = totalDamage / tickCount
	local canKill = if opts and opts.CanKill ~= nil then opts.CanKill else (def.CanKill ~= false)
	local sourceSkillId = if opts then opts.SourceSkillId else nil

	local now = os.clock()
	local bucket = activeByTarget[target]
	if not bucket then
		bucket = {}
		activeByTarget[target] = bucket
	end
	ensureTargetCleanupHook(target)

	local existing = bucket[statusId]
	local refreshed = false
	if existing then
		if def.StackMode == "Ignore" then
			return false
		elseif def.StackMode == "Stack" then
			local maxStacks = def.MaxStacks or 5
			existing.Stacks = math.min(maxStacks, existing.Stacks + 1)
			existing.Duration = duration
			existing.ExpiresAt = now + duration
			existing.NextTickAt = math.min(existing.NextTickAt, now + tickInterval)
			existing.TickInterval = tickInterval
			existing.DamagePerTick = damagePerTick
			existing.Attacker = attacker
			existing.SourceSkillId = sourceSkillId
			existing.CanKill = canKill
			refreshed = true
		else
			-- StackMode == "Refresh": reinicia os 5s a partir do último acerto preservando o ritmo dos ticks
			existing.Duration = duration
			existing.ExpiresAt = now + duration
			existing.NextTickAt = math.min(existing.NextTickAt, now + tickInterval)
			existing.TickInterval = tickInterval
			existing.DamagePerTick = damagePerTick
			existing.Attacker = attacker
			existing.SourceSkillId = sourceSkillId
			existing.CanKill = canKill
			refreshed = true
		end
	else
		tokenCounter += 1
		bucket[statusId] = {
			Id = statusId,
			Def = def,
			Attacker = attacker,
			SourceSkillId = sourceSkillId,
			Duration = duration,
			StartedAt = now,
			ExpiresAt = now + duration,
			NextTickAt = now + tickInterval,
			TickInterval = tickInterval,
			DamagePerTick = damagePerTick,
			Stacks = 1,
			CanKill = canKill,
			Token = tokenCounter,
		}
	end

	stampTargetAttributes(target, statusId, duration)
	ensureHeartbeatRunning()

	local vfxRemote = getVfxRemote()
	if vfxRemote then
		local entry = bucket[statusId]
		vfxRemote:FireAllClients("StatusEffectApplied", {
			Attacker = attacker,
			Target = target,
			StatusId = statusId,
			Duration = duration,
			Stacks = if entry then entry.Stacks else 1,
			Refreshed = refreshed,
		})
	end

	return true
end

function StatusEffectService.Remove(target: Model?, statusId: string): boolean
	if not target then
		return false
	end
	local bucket = activeByTarget[target]
	if not bucket or not bucket[statusId] then
		clearTargetAttributes(target, statusId)
		return false
	end
	removeEntry(target, statusId, true)
	return true
end

function StatusEffectService.ClearAll(target: Model?)
	if not target then
		return
	end
	local bucket = activeByTarget[target]
	if not bucket then
		return
	end
	local ids: { string } = {}
	for statusId in bucket do
		table.insert(ids, statusId)
	end
	for _, statusId in ids do
		removeEntry(target, statusId, true)
	end
end

function StatusEffectService.Has(target: Model?, statusId: string): boolean
	if not target then
		return false
	end
	local bucket = activeByTarget[target]
	return bucket ~= nil and bucket[statusId] ~= nil
end

function StatusEffectService.GetRemaining(target: Model?, statusId: string): number
	if not target then
		return 0
	end
	local bucket = activeByTarget[target]
	local entry = if bucket then bucket[statusId] else nil
	if not entry then
		return 0
	end
	return math.max(0, entry.ExpiresAt - os.clock())
end

return StatusEffectService
