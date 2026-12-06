--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local StateManager = require(script.Parent:WaitForChild("StateManager"))
local CombatUtils = require(script.Parent:WaitForChild("CombatUtils"))
local HitboxDebugger = require(script.Parent:WaitForChild("HitboxDebugger"))
local DestructionService = require(script.Parent:WaitForChild("DestructionService"))
local WorldCache = require(script.Parent:WaitForChild("WorldCache"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local StatusEffectService = require(script.Parent:WaitForChild("StatusEffectService"))

-- Sistema centralizado de projéteis do jogo.
-- Gerencia:
--   * Deslocamento contínuo em Heartbeat (sem múltiplas tasks desconexas)
--   * Colisão entre projéteis: dois projéteis comuns se anulam e explodem;
--     corte Antimagia ("IsAntiMagic") APAGA projéteis "MagicEnergy" e continua seu trajeto,
--     mas se anula e explode mutuamente ao atingir projéteis "Physical" (ex: Shuriken/Kunai).
--   * Skill 4 do Asta (Defesa de Antimagia): reflete projéteis "MagicEnergy" ao lançador (0 de dano);
--     projéteis "Physical" funcionam apenas como block comum.
--   * Skill 4 do Goku (Velocidade Máxima): projéteis atravessam o Goku sem causar dano/explodir e acionam esquiva direcional.
local ProjectileService = {}

export type ProjectileOpts = {
	Id: string?,
	Owner: Model,
	OriginalLauncher: Model?,
	SkillId: string,
	ActivationId: number?,
	-- "MagicEnergy" (magia e energia) ou "Physical" (físico)
	Category: string,
	IsMetal: boolean?,
	IsAntiMagic: boolean?,
	ReflectCount: number?,
	Origin: Vector3,
	Direction: Vector3,
	Speed: number,
	MaxDistance: number,
	HitboxSize: Vector3,
	ClashRadius: number?,
	DebugColor: Color3?,
	Damage: number,
	GuardBreak: boolean?,
	StunDuration: number?,
	Heavy: boolean?,
	PushHoriz: number?,
	PushUp: number?,
	PushDur: number?,
	BlockPushHoriz: number?,
	CheckWorld: boolean?,
	BreakTier: string?,
	PierceDestructible: boolean?,
	MaxWallPierces: number?,
	CarveRadius: number?,
	IgnoreTargets: { [Model]: boolean }?,
	StatusEffect: string?,
	StatusEffectOpts: StatusEffectService.ApplyOpts?,
	VfxRemote: RemoteEvent,
	ApplyPushFn: (BasePart, Vector3, number, number, number) -> (),
	IsTargetValidFn: ((Model) -> boolean)?,
	OnHitTarget: ((Model, Vector3, any) -> boolean?)?,
	OnHitWorld: ((Vector3, Vector3, any) -> boolean?)?,
	OnReflect: ((defender: Model, reflectOrigin: Vector3, reflectDir: Vector3, reflectCount: number, originalLauncher: Model?) -> ())?,
	OnCancelled: ((pos: Vector3, reason: string, proj: any) -> ())?,
}

type ActiveProjectile = {
	Id: string,
	Owner: Model,
	OriginalLauncher: Model?,
	SkillId: string,
	ActivationId: number?,
	Category: string,
	IsMetal: boolean,
	IsAntiMagic: boolean,
	ReflectCount: number,
	Origin: Vector3,
	Pos: Vector3,
	LastPos: Vector3,
	Dir: Vector3,
	Speed: number,
	MaxDistance: number,
	Traveled: number,
	HitboxSize: Vector3,
	ClashRadius: number,
	DebugColor: Color3?,
	Damage: number,
	GuardBreak: boolean,
	StunDuration: number,
	Heavy: boolean,
	PushHoriz: number,
	PushUp: number,
	PushDur: number,
	BlockPushHoriz: number,
	CheckWorld: boolean,
	BreakTier: string,
	PierceDestructible: boolean,
	WallPiercesLeft: number,
	CarveRadius: number,
	IgnoreTargets: { [Model]: boolean },
	HitTargets: { [Model]: boolean },
	DodgedTargets: { [Model]: boolean },
	StatusEffect: string?,
	StatusEffectOpts: StatusEffectService.ApplyOpts?,
	VfxRemote: RemoteEvent,
	ApplyPushFn: (BasePart, Vector3, number, number, number) -> (),
	IsTargetValidFn: ((Model) -> boolean)?,
	OnHitTarget: ((Model, Vector3, any) -> boolean?)?,
	OnHitWorld: ((Vector3, Vector3, any) -> boolean?)?,
	OnReflect: ((defender: Model, reflectOrigin: Vector3, reflectDir: Vector3, reflectCount: number, originalLauncher: Model?) -> ())?,
	OnCancelled: ((pos: Vector3, reason: string, proj: any) -> ())?,
	Dead: boolean,
}

local MAX_REFLECTS = 3
local activeList: { ActiveProjectile } = {}
local byId: { [string]: ActiveProjectile } = {}
local nextSeq = 0
local lastDebugAt = 0

local function isWorldGeometry(inst: Instance): boolean
	local model = inst:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		return false
	end
	if inst.Name:find("VFX") or inst.Name:find("Hitbox") then
		return false
	end
	local cur: Instance? = inst.Parent
	while cur and cur ~= Workspace do
		if cur.Name == "VFX" or cur.Name == "AnimeVFXFolder" or cur.Name == "AnimeVFXPool" or cur.Name == "HitboxDebug" then
			return false
		elseif cur.Name == "Terrain" then
			return true
		end
		cur = cur.Parent
	end
	return true
end

local function raycastWorldSegment(fromPos: Vector3, dirVec: Vector3): RaycastResult?
	if dirVec.Magnitude < 0.001 then
		return nil
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = WorldCache.GetExcludedInstances()
	rp.IgnoreWater = true

	local res = Workspace:Raycast(fromPos, dirVec, rp)
	if res and res.Instance and res.Instance.CanCollide and isWorldGeometry(res.Instance) then
		return res
	end
	return nil
end

local function closestPointOnSegment(a: Vector3, b: Vector3, p: Vector3): Vector3
	local ab = b - a
	local lenSq = ab:Dot(ab)
	if lenSq < 1e-6 then
		return a
	end
	local t = math.clamp((p - a):Dot(ab) / lenSq, 0, 1)
	return a + ab * t
end

local function segmentToSegmentDist(a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3): (number, Vector3)
	local pA = (a0 + a1) * 0.5
	local pB = (b0 + b1) * 0.5
	local cA = closestPointOnSegment(a0, a1, pB)
	local cB = closestPointOnSegment(b0, b1, cA)
	cA = closestPointOnSegment(a0, a1, cB)
	return (cA - cB).Magnitude, (cA + cB) * 0.5
end

local function computeReflectDirection(defenderRoot: BasePart, originalLauncher: Model?, fallbackDir: Vector3): Vector3
	if originalLauncher and originalLauncher.Parent then
		local origHum = originalLauncher:FindFirstChildOfClass("Humanoid")
		local origRoot = originalLauncher:FindFirstChild("HumanoidRootPart") :: BasePart?
		if origHum and origHum.Health > 0 and origRoot then
			local delta = (origRoot.Position + Vector3.new(0, 0.4, 0)) - (defenderRoot.Position + Vector3.new(0, 0.4, 0))
			if delta.Magnitude > 0.2 then
				return delta.Unit
			end
		end
	end
	local rev = -fallbackDir
	return if rev.Magnitude > 0.01 then rev.Unit else defenderRoot.CFrame.LookVector
end

local function cancelProjectileVisual(proj: ActiveProjectile, pos: Vector3, reason: string)
	if proj.Dead then
		return
	end
	proj.Dead = true
	proj.VfxRemote:FireAllClients("ProjectileCancel", {
		ProjId = proj.Id,
		SkillId = proj.SkillId,
		HitPos = pos,
		Reason = reason,
	})
	if proj.OnCancelled then
		proj.OnCancelled(pos, reason, proj)
	end
end

local function applyDefaultTargetHit(proj: ActiveProjectile, target: Model, hitPos: Vector3)
	local tHum = target:FindFirstChildOfClass("Humanoid")
	local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not tHum or tHum.Health <= 0 or not tRoot then
		return
	end

	CombatUtils.NotifyDefenseCloneHit(target, 0.25)
	ProgressionService.TagHit(proj.Owner, target, proj.SkillId)
	local blockOrigin = CFrame.new(proj.LastPos - proj.Dir * 2.5)
	local mult = CombatUtils.GetDamageMultiplier(proj.Owner, target, proj.SkillId == "BlackSlash")
	local finalDmg = proj.Damage * mult

	local normalBlocked = CombatUtils.IsBlockingAttack(blockOrigin, target, tRoot)
	if normalBlocked then
		if proj.GuardBreak then
			local blockedDmg = CombatUtils.ApplyBlockedDamage(tHum, finalDmg, true)
			tRoot.AssemblyLinearVelocity = Vector3.zero
			target:SetAttribute("GuardBrokenUntil", os.clock() + 1.5)
			StateManager.SetState(target, Constants.States.Stunned, 1.5, true)
			ProgressionService.RegisterSkillHit(proj.Owner, target, proj.SkillId, proj.ActivationId)
			ProgressionService.RecordQuestAction(proj.Owner, "ParryOrBreak", 1)
			if proj.StatusEffect then
				local statusOpts = proj.StatusEffectOpts or { SourceSkillId = proj.SkillId }
				StatusEffectService.Apply(target, proj.Owner, proj.StatusEffect, statusOpts)
			end
			proj.VfxRemote:FireAllClients("GuardBreak", {
				Attacker = proj.Owner,
				Target = target,
				Damage = blockedDmg,
				Duration = 1.5,
			})
		elseif CombatUtils.IsPerfectBlock(target, "Projectile") then
			CombatUtils.TriggerPerfectBlock(target, proj.Owner, tRoot.Position, proj.VfxRemote)
		else
			local blockedDmg = CombatUtils.ApplyBlockedDamage(tHum, finalDmg, false)
			if proj.BlockPushHoriz > 0 then
				proj.ApplyPushFn(tRoot, proj.Dir, proj.BlockPushHoriz, 0, 0.12)
			end
			proj.VfxRemote:FireAllClients("BlockedHit", {
				Attacker = proj.Owner,
				Target = target,
				Damage = blockedDmg,
			})
		end
		return
	end

	local cloakAbsorbed = false
	finalDmg, cloakAbsorbed = CombatUtils.TryKuramaCloakAbsorb(proj.Owner, target, finalDmg, false, proj.VfxRemote)
	tHum:TakeDamage(finalDmg)
	ProgressionService.RegisterSkillHit(proj.Owner, target, proj.SkillId, proj.ActivationId)
	if proj.StatusEffect then
		local statusOpts = proj.StatusEffectOpts or { SourceSkillId = proj.SkillId }
		StatusEffectService.Apply(target, proj.Owner, proj.StatusEffect, statusOpts)
	end
	if not (cloakAbsorbed and not proj.GuardBreak and proj.Damage <= 8) then
		StateManager.SetState(target, Constants.States.Stunned, proj.StunDuration, proj.GuardBreak)
		if proj.PushHoriz > 0 or proj.PushUp ~= 0 then
			proj.ApplyPushFn(tRoot, proj.Dir, proj.PushHoriz, proj.PushUp, proj.PushDur)
		else
			CombatUtils.SuspendInAirIfAirborne(target, 0.90, true)
		end
	end
	proj.VfxRemote:FireAllClients("SkillHit", {
		Attacker = proj.Owner,
		Target = target,
		SkillId = proj.SkillId,
		Damage = finalDmg,
		Heavy = proj.Heavy,
	})
end

local function collectCandidateTargets(proj: ActiveProjectile, boxCF: CFrame, boxSize: Vector3): { Model }
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local excludeList: { Instance } = { proj.Owner }
	for m in proj.IgnoreTargets do
		if m and m.Parent then
			table.insert(excludeList, m)
		end
	end
	op.FilterDescendantsInstances = excludeList

	local raw: { Model } = {}
	local seen: { [Model]: boolean } = {}
	for _, part in Workspace:GetPartBoundsInBox(boxCF, boxSize, op) do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and not seen[model] and not proj.IgnoreTargets[model] and not proj.HitTargets[model] and not proj.DodgedTargets[model] then
			seen[model] = true
			if CombatUtils.IsHostileTarget(proj.Owner, model) then
				local valid = if proj.IsTargetValidFn then proj.IsTargetValidFn(model) else true
				if valid then
					local tHum = model:FindFirstChildOfClass("Humanoid")
					local tRoot = model:FindFirstChild("HumanoidRootPart") :: BasePart?
					local evasiveImmune = model:GetAttribute("EvasiveIFrameUntil")
					local isImmune = typeof(evasiveImmune) == "number" and os.clock() < evasiveImmune
					if tHum and tHum.Health > 0 and tRoot and not model:GetAttribute("GrabLocked") and not isImmune then
						if not proj.CheckWorld or CombatUtils.HasWorldLineOfSight(proj.Pos, tRoot.Position, { proj.Owner, model }) then
							table.insert(raw, model)
						end
					end
				end
			end
		end
	end
	return CombatUtils.SortAndFilterDefenseBarriers(proj.Origin, raw, proj.HitTargets)
end

function ProjectileService.NextId(prefix: string): string
	nextSeq += 1
	return string.format("%s_%d_%d", prefix, nextSeq, math.floor(os.clock() * 1000))
end

function ProjectileService.Spawn(opts: ProjectileOpts): string
	local id = opts.Id or ProjectileService.NextId(opts.SkillId)
	local dir = if opts.Direction.Magnitude > 0.001 then opts.Direction.Unit else Vector3.new(0, 0, -1)
	local clashR = opts.ClashRadius or (math.max(opts.HitboxSize.X, opts.HitboxSize.Y, opts.HitboxSize.Z) * 0.45)

	local proj: ActiveProjectile = {
		Id = id,
		Owner = opts.Owner,
		OriginalLauncher = opts.OriginalLauncher or opts.Owner,
		SkillId = opts.SkillId,
		ActivationId = opts.ActivationId or ProgressionService.GetActiveSkillActivationId(opts.Owner),
		Category = opts.Category,
		IsMetal = opts.IsMetal == true,
		IsAntiMagic = opts.IsAntiMagic == true,
		ReflectCount = opts.ReflectCount or 0,
		Origin = opts.Origin,
		Pos = opts.Origin,
		LastPos = opts.Origin,
		Dir = dir,
		Speed = math.max(1, opts.Speed),
		MaxDistance = math.max(2, opts.MaxDistance),
		Traveled = 0,
		HitboxSize = opts.HitboxSize,
		ClashRadius = clashR,
		DebugColor = opts.DebugColor,
		Damage = opts.Damage,
		GuardBreak = opts.GuardBreak == true,
		StunDuration = opts.StunDuration or 0.55,
		Heavy = opts.Heavy == true,
		PushHoriz = opts.PushHoriz or 0,
		PushUp = opts.PushUp or 0,
		PushDur = opts.PushDur or 0.18,
		BlockPushHoriz = opts.BlockPushHoriz or 0,
		CheckWorld = opts.CheckWorld ~= false,
		BreakTier = opts.BreakTier or "None",
		PierceDestructible = opts.PierceDestructible == true,
		WallPiercesLeft = opts.MaxWallPierces or (if opts.PierceDestructible then 5 else 0),
		CarveRadius = opts.CarveRadius or math.clamp(math.max(opts.HitboxSize.X, opts.HitboxSize.Y) * 0.52, 3.6, 6.2),
		IgnoreTargets = opts.IgnoreTargets or {},
		HitTargets = {},
		DodgedTargets = {},
		StatusEffect = opts.StatusEffect,
		StatusEffectOpts = opts.StatusEffectOpts,
		VfxRemote = opts.VfxRemote,
		ApplyPushFn = opts.ApplyPushFn,
		IsTargetValidFn = opts.IsTargetValidFn,
		OnHitTarget = opts.OnHitTarget,
		OnHitWorld = opts.OnHitWorld,
		OnReflect = opts.OnReflect,
		OnCancelled = opts.OnCancelled,
		Dead = false,
	}

	table.insert(activeList, proj)
	byId[id] = proj
	return id
end

function ProjectileService.Cancel(id: string, hitPos: Vector3?, reason: string?)
	local proj = byId[id]
	if not proj or proj.Dead then
		return
	end
	cancelProjectileVisual(proj, hitPos or proj.Pos, reason or "Cancelled")
end

function ProjectileService.IsAlive(id: string): boolean
	local proj = byId[id]
	return proj ~= nil and not proj.Dead
end

function ProjectileService.GetPos(id: string): Vector3?
	local proj = byId[id]
	if not proj or proj.Dead then
		return nil
	end
	return proj.Pos
end

function ProjectileService.Redirect(
	id: string,
	newDir: Vector3,
	remainingDist: number?,
	newSpeed: number?
): (boolean, Vector3?, Vector3?, number?)
	local proj = byId[id]
	if not proj or proj.Dead then
		return false, nil, nil, nil
	end
	local dir = if newDir.Magnitude > 0.001 then newDir.Unit else proj.Dir
	local remDist = math.max(12, remainingDist or 72)
	proj.Dir = dir
	proj.Origin = proj.Pos
	proj.LastPos = proj.Pos
	proj.MaxDistance = proj.Traveled + remDist
	if newSpeed and newSpeed > 0 then
		proj.Speed = newSpeed
	end
	table.clear(proj.HitTargets)
	table.clear(proj.DodgedTargets)
	return true, proj.Pos, dir, remDist
end

-- Permite que projéteis externos com física própria (ex: Naruto transformado em Fuuma Shuriken)
-- participem da colisão entre projéteis com a regra de Antimagia/Físico.
-- Retorna (wasCancelled, wasAntiMagicErase, clashPos)
function ProjectileService.CheckExternalClash(
	owner: Model,
	pos: Vector3,
	radius: number,
	category: string,
	vfxRemote: RemoteEvent
): (boolean, boolean, Vector3?)
	for _, proj in activeList do
		if proj.Dead or proj.Owner == owner or not CombatUtils.IsHostileTarget(owner, proj.Owner) then
			continue
		end
		local closest = closestPointOnSegment(proj.LastPos, proj.Pos, pos)
		local dist = (closest - pos).Magnitude
		if dist <= (radius + proj.ClashRadius) then
			local clashPos = (closest + pos) * 0.5
			if proj.IsAntiMagic and category == CombatUtils.DamageCategories.MagicEnergy then
				vfxRemote:FireAllClients("ProjectileClash", {
					Pos = clashPos,
					AntiMagicErase = true,
					CancelledIds = {},
					Color = Color3.fromRGB(205, 30, 55),
				})
				return true, true, clashPos
			else
				cancelProjectileVisual(proj, clashPos, "Clash")
				vfxRemote:FireAllClients("ProjectileClash", {
					Pos = clashPos,
					AntiMagicErase = false,
					CancelledIds = { proj.Id },
					Color = proj.DebugColor or Color3.fromRGB(255, 195, 95),
				})
				return true, false, clashPos
			end
		end
	end
	return false, false, nil
end

local function stepOneProjectile(proj: ActiveProjectile, dt: number, emitDebug: boolean)
	if proj.Dead then
		return
	end
	if not proj.Owner.Parent then
		cancelProjectileVisual(proj, proj.Pos, "OwnerGone")
		return
	end

	local stepDist = math.min(proj.Speed * dt, proj.MaxDistance - proj.Traveled)
	if stepDist <= 0.001 then
		cancelProjectileVisual(proj, proj.Pos, "MaxRange")
		return
	end

	proj.LastPos = proj.Pos
	local nextPos = proj.Pos + proj.Dir * stepDist

	if proj.CheckWorld then
		local segOrigin = proj.LastPos
		local segRemaining = nextPos - segOrigin
		local pierceSteps = 0
		while segRemaining.Magnitude > 0.001 and pierceSteps < 4 do
			local worldHit = raycastWorldSegment(segOrigin, segRemaining)
			if not worldHit then
				break
			end
			pierceSteps += 1
			local hitPart = worldHit.Instance
			local broke = false
			if proj.BreakTier ~= "None" then
				broke = DestructionService.TryProjectileBreak(
					hitPart,
					worldHit.Position + proj.Dir * 1.2,
					worldHit.Normal,
					proj.Dir,
					{
						Tier = proj.BreakTier,
						Radius = proj.CarveRadius,
						Power = math.clamp(proj.Damage * 3.8, 42, 105),
						Cause = proj.SkillId,
						Attacker = proj.Owner,
						VfxRemote = proj.VfxRemote,
					}
				)
			end
			if broke and proj.PierceDestructible and proj.WallPiercesLeft > 0 then
				proj.WallPiercesLeft -= 1
				segOrigin = worldHit.Position + proj.Dir * 0.35
				segRemaining = nextPos - segOrigin
			else
				if proj.OnHitWorld then
					local stop = proj.OnHitWorld(worldHit.Position, worldHit.Normal, proj)
					if stop ~= false then
						cancelProjectileVisual(proj, worldHit.Position, "WorldHit")
						return
					end
				else
					cancelProjectileVisual(proj, worldHit.Position, "WorldHit")
					return
				end
				break
			end
		end
	end

	proj.Pos = nextPos
	proj.Traveled += stepDist

	local midPos = (proj.LastPos + proj.Pos) * 0.5
	local sweepSize = Vector3.new(
		proj.HitboxSize.X,
		proj.HitboxSize.Y,
		math.max(proj.HitboxSize.Z, stepDist + proj.HitboxSize.Z * 0.5)
	)
	local boxCF = CFrame.lookAt(midPos, midPos + proj.Dir)

	if emitDebug and proj.DebugColor then
		HitboxDebugger.EmitBox(proj.VfxRemote, boxCF, sweepSize, proj.DebugColor, 0.05)
	end

	local targets = collectCandidateTargets(proj, boxCF, sweepSize)
	for _, target in targets do
		if proj.Dead then
			break
		end
		local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		local tHum = target:FindFirstChildOfClass("Humanoid")
		if not tRoot or not tHum or tHum.Health <= 0 then
			continue
		end

		-- Goku Velocidade Máxima: projéteis atravessam sem explodir nem causar dano
		if CombatUtils.TryTriggerSuperSpeedDodge(proj.LastPos, target, proj.VfxRemote, false) then
			proj.DodgedTargets[target] = true
			continue
		end

		proj.HitTargets[target] = true

		-- Skill 4 do Asta (Defesa de Antimagia):
		-- * "MagicEnergy" -> 0 dano + reflete de volta para quem lançou (até MAX_REFLECTS vezes)
		-- * "Physical" -> block comum
		if CombatUtils.IsAstaSwordBlocking(proj.LastPos, target, tRoot) then
			if proj.Category == CombatUtils.DamageCategories.MagicEnergy then
				local nextReflect = proj.ReflectCount + 1
				local reflectDir = computeReflectDirection(tRoot, proj.OriginalLauncher, proj.Dir)
				local reflectOrigin = tRoot.Position + reflectDir * 3.4 + Vector3.new(0, 0.35, 0)
				proj.VfxRemote:FireAllClients("AstaDeflect", {
					Defender = target,
					Pos = tRoot.Position + reflectDir * 2.4,
					Category = proj.Category,
					Reflected = nextReflect <= MAX_REFLECTS,
				})
				local origLauncher = proj.OriginalLauncher
				local onReflect = proj.OnReflect
				cancelProjectileVisual(proj, tRoot.Position + reflectDir * 2.0, "Reflected")
				if onReflect and nextReflect <= MAX_REFLECTS then
					onReflect(target, reflectOrigin, reflectDir, nextReflect, origLauncher)
				end
				break
			else
				local finalDmg = proj.Damage * CombatUtils.GetDamageMultiplier(proj.Owner)
				CombatUtils.NotifyDefenseCloneHit(target, 0.2)
				local blockedDmg = CombatUtils.ApplyBlockedDamage(tHum, finalDmg, proj.GuardBreak)
				if proj.BlockPushHoriz > 0 then
					proj.ApplyPushFn(tRoot, proj.Dir, proj.BlockPushHoriz, 0, 0.12)
				end
				proj.VfxRemote:FireAllClients("BlockedHit", {
					Attacker = proj.Owner,
					Target = target,
					Damage = blockedDmg,
				})
				cancelProjectileVisual(proj, proj.Pos, "PhysicalBlocked")
				break
			end
		end

		if proj.OnHitTarget then
			local shouldStop = proj.OnHitTarget(target, proj.Pos, proj)
			if shouldStop ~= false then
				cancelProjectileVisual(proj, proj.Pos, "TargetHit")
				break
			end
		else
			applyDefaultTargetHit(proj, target, proj.Pos)
			cancelProjectileVisual(proj, proj.Pos, "TargetHit")
			break
		end
	end

	if not proj.Dead and proj.Traveled >= proj.MaxDistance then
		cancelProjectileVisual(proj, proj.Pos, "MaxRange")
	end
end

local function resolveProjectileClashes()
	local count = #activeList
	for i = 1, count - 1 do
		local pA = activeList[i]
		if pA.Dead then
			continue
		end
		for j = i + 1, count do
			local pB = activeList[j]
			if pB.Dead then
				continue
			end
			if pA.Owner == pB.Owner or not CombatUtils.IsHostileTarget(pA.Owner, pB.Owner) then
				continue
			end
			local dist, clashPos = segmentToSegmentDist(pA.LastPos, pA.Pos, pB.LastPos, pB.Pos)
			if dist <= (pA.ClashRadius + pB.ClashRadius) then
				-- Regra de colisão entre projéteis:
				-- Antimagia apaga projéteis MagicEnergy e continua; contra Physical (ou outro Antimagia), ambos se anulam e explodem.
				if pA.IsAntiMagic and not pB.IsAntiMagic and pB.Category == CombatUtils.DamageCategories.MagicEnergy then
					cancelProjectileVisual(pB, clashPos, "AntiMagicErased")
					pA.VfxRemote:FireAllClients("ProjectileClash", {
						Pos = clashPos,
						AntiMagicErase = true,
						CancelledIds = { pB.Id },
						Color = Color3.fromRGB(205, 30, 55),
					})
				elseif pB.IsAntiMagic and not pA.IsAntiMagic and pA.Category == CombatUtils.DamageCategories.MagicEnergy then
					cancelProjectileVisual(pA, clashPos, "AntiMagicErased")
					pB.VfxRemote:FireAllClients("ProjectileClash", {
						Pos = clashPos,
						AntiMagicErase = true,
						CancelledIds = { pA.Id },
						Color = Color3.fromRGB(205, 30, 55),
					})
					break
				else
					local clashKind = if pA.IsMetal and pB.IsMetal
						then "Metal"
						elseif pA.IsMetal or pB.IsMetal then "MetalMixed"
						else "Standard"
					cancelProjectileVisual(pA, clashPos, "Clash")
					cancelProjectileVisual(pB, clashPos, "Clash")
					pA.VfxRemote:FireAllClients("ProjectileClash", {
						Pos = clashPos,
						AntiMagicErase = false,
						ClashKind = clashKind,
						CancelledIds = { pA.Id, pB.Id },
						Color = Color3.fromRGB(255, 200, 110),
					})
					break
				end
			end
		end
	end
end

RunService.Heartbeat:Connect(function(dt: number)
	if #activeList == 0 then
		return
	end
	local now = os.clock()
	local emitDebug = (now - lastDebugAt) >= 0.045
	if emitDebug then
		lastDebugAt = now
	end

	-- Snapshot atual permite spawn de reflexão durante o step sem invalidar o loop
	local currentCount = #activeList
	for i = 1, currentCount do
		stepOneProjectile(activeList[i], dt, emitDebug)
	end

	resolveProjectileClashes()

	for i = #activeList, 1, -1 do
		local p = activeList[i]
		if p.Dead then
			byId[p.Id] = nil
			table.remove(activeList, i)
		end
	end
end)

return ProjectileService
