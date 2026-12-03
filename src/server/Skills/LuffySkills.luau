--!strict

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LuffySkills = {}

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude > 0.01 then
		return f.Unit
	end
	local fb = Vector3.new(fallback.X, 0, fallback.Z)
	return if fb.Magnitude > 0.01 then fb.Unit else Vector3.new(0, 0, -1)
end

local function triggerSkillDestruction(
	ctx: any,
	character: Model,
	vfxRemote: RemoteEvent,
	pos: Vector3,
	dir: Vector3,
	radius: number,
	power: number,
	tier: string,
	cause: string,
	ignoreCooldown: boolean?
)
	if ctx.DestructionService then
		ctx.DestructionService.TriggerImpact({
			Position = pos,
			Direction = dir,
			Radius = radius,
			Power = power,
			Tier = tier,
			Cause = cause,
			Attacker = character,
			VfxRemote = vfxRemote,
			IgnoreCooldown = ignoreCooldown,
		})
	end
end

local function findNearestAimEnemy(ctx: any, character: Model, originPos: Vector3, aimDir: Vector3, maxDist: number): Model?
	local best: Model? = nil
	local bestScore = math.huge
	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)

	for _, child in Workspace:GetChildren() do
		if
			child:IsA("Model")
			and child ~= character
			and ctx.CombatUtils.IsHostileTarget(character, child)
			and not child:GetAttribute("GrabLocked")
			and not child:GetAttribute("IsShadowClone")
		then
			local tHum = child:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(child)
			if tHum and tHum.Health > 0 and tRoot then
				local delta = tRoot.Position - originPos
				if delta.Magnitude <= maxDist then
					local fwd = delta:Dot(dir)
					local perp = if fwd >= 0 then (delta - dir * fwd).Magnitude else delta.Magnitude * 1.6
					local score = perp * 2.1 + delta.Magnitude * 0.35
					if (fwd >= -4 and perp <= 24) or delta.Magnitude <= 30 then
						if score < bestScore then
							bestScore = score
							best = child
						end
					end
				end
			end
		end
	end
	return best
end

local function raycastWorldDist(character: Model, origin: Vector3, dir: Vector3, maxDist: number): (number, Vector3?)
	local exclude: { Instance } = { character }
	local vfxF = Workspace:FindFirstChild("AnimeVFXFolder")
	local poolF = Workspace:FindFirstChild("AnimeVFXPool")
	if vfxF then
		table.insert(exclude, vfxF)
	end
	if poolF then
		table.insert(exclude, poolF)
	end

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = exclude

	for _ = 1, 10 do
		local hit = Workspace:Raycast(origin, dir * maxDist, rp)
		if not hit then
			return maxDist, nil
		end
		local hitModel = hit.Instance:FindFirstAncestorOfClass("Model")
		local isChar = hitModel ~= nil and hitModel:FindFirstChildOfClass("Humanoid") ~= nil
		if hit.Instance.CanCollide and not isChar then
			return math.max(0, (hit.Position - origin):Dot(dir)), hit.Position
		end
		table.insert(exclude, hit.Instance)
		rp.FilterDescendantsInstances = exclude
	end
	return maxDist, nil
end

-- 1: Gum-Gum no Pistol / Jet Pistol (mira automática no inimigo sob o mouse; Jet empurra quem bloquear com fumaça nos pés)
function LuffySkills.ExecuteGomuPistol(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	if not root then
		return
	end

	local isGear2 = character:GetAttribute("Awakened") == true
	local windupTime = if isGear2 then 0.12 else 0.20
	local stretchTime = if isGear2 then 0.20 else 0.24
	local recoveryTime = if isGear2 then 0.14 else 0.18
	local totalDur = windupTime + stretchTime + recoveryTime
	local maxRange = 36

	local lockedEnemy: Model? = nil
	if
		targetHint
		and targetHint.Parent
		and ctx.CombatUtils.IsHostileTarget(character, targetHint)
		and not targetHint:GetAttribute("GrabLocked")
		and not targetHint:GetAttribute("IsShadowClone")
	then
		local hHum = targetHint:FindFirstChildOfClass("Humanoid")
		local hRoot = getRoot(targetHint)
		if hHum and hHum.Health > 0 and hRoot and (hRoot.Position - root.Position).Magnitude <= 95 then
			lockedEnemy = targetHint
			root.CFrame = ctx.SafeLookAt(root.Position, flatUnit(hRoot.Position - root.Position, root.CFrame.LookVector))
		end
	end

	local cast = ctx.BeginCast(player, character, "GomuPistol", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	if lockedEnemy then
		cast.LockedTarget = lockedEnemy
	end
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "GomuPistol",
		Duration = totalDur,
		Windup = windupTime,
		Jet = isGear2,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local latestRoot = getRoot(character)
		if not latestRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local horizDir = flatUnit(aimDir, latestRoot.CFrame.LookVector)
		latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, horizDir)

		vfxRemote:FireAllClients("GomuPistol", {
			Character = character,
			AimDir = aimDir,
			Range = maxRange,
			Duration = if isGear2 then 0.24 else 0.28,
			Jet = isGear2,
		})

		local fullCF = CFrame.lookAt(latestRoot.Position, latestRoot.Position + aimDir) * CFrame.new(0, 0.25, -maxRange * 0.5)
		local fullSize = Vector3.new(5.4, 5.6, maxRange)
		ctx.HitboxDebugger.EmitBox(vfxRemote, fullCF, fullSize, Color3.fromRGB(245, 95, 75), 0.24)

		local hitMap: { [Model]: boolean } = {}
		local sliceCount = 3
		local sliceLen = maxRange / sliceCount
		local sliceWait = if isGear2 then 0.015 else 0.05
		for step = 1, sliceCount do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local curRoot = getRoot(character)
			if curRoot then
				local centerDist = (step - 0.5) * sliceLen
				local sliceCF = CFrame.lookAt(curRoot.Position, curRoot.Position + aimDir) * CFrame.new(0, 0.25, -centerDist)
				local sliceSize = Vector3.new(5.4, 5.6, sliceLen + 2.0)
				triggerSkillDestruction(
					ctx,
					character,
					vfxRemote,
					curRoot.Position + Vector3.new(0, 0.25, 0) + aimDir * centerDist,
					aimDir,
					if isGear2 then 8.4 else 7.6,
					if isGear2 then 94 else 80,
					"Heavy",
					if isGear2 then "JetPistol" else "GomuPistol"
				)
				local rawHits = ctx.CollectModelsInOrientedBox(character, sliceCF, sliceSize)
				local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(curRoot.Position, rawHits)
				for _, target in hits do
					if hitMap[target] then
						continue
					end
					if ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, curRoot, vfxRemote, {
						SkillId = "GomuPistol",
						Damage = skill.Damage,
						GuardBreak = false,
						StunDuration = 0.78,
						PushDir = aimDir,
						PushHoriz = 68,
						PushUp = 16,
						PushDur = 0.22,
						BlockPushHoriz = if isGear2 then 54 else 0,
						BlockPushDur = if isGear2 then 0.24 else 0.12,
						BlockFootSmoke = isGear2,
						Heavy = true,
					}) then
						hitMap[target] = true
					end
				end
			end
			if step < sliceCount then
				task.wait(sliceWait)
			end
		end

		task.delay(stretchTime + recoveryTime - 0.10, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 2: Gum-Gum no Bazooka / Jet Bazooka (em Gear Second usa dash com path-lock igual Punho de Ferro / Punho Divergente)
function LuffySkills.ExecuteGomuBazooka(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	if not root then
		return
	end

	local isGear2 = character:GetAttribute("Awakened") == true
	local windupTime = if isGear2 then 0.18 else 0.38
	local dashTime = if isGear2 then 0.24 else 0
	local slamTime = if isGear2 then 0.26 else 0.26
	local recoveryTime = if isGear2 then 0.18 else 0.24
	local totalDur = if isGear2 then (windupTime + dashTime + slamTime) else (windupTime + slamTime + recoveryTime)
	local castVisualDur = if isGear2 then (windupTime + dashTime + slamTime + recoveryTime) else totalDur

	local cast = ctx.BeginCast(player, character, "GomuBazooka", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	local hum = character:FindFirstChildOfClass("Humanoid")
	if isGear2 and hum then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
	end

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "GomuBazooka",
		Duration = castVisualDur,
		Windup = windupTime + dashTime,
		Jet = isGear2,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local latestRoot = getRoot(character)
		if not latestRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		if isGear2 then
			ctx.RunPathDashSkill({
				Player = player,
				Character = character,
				Cast = cast,
				VfxRemote = vfxRemote,
				SkillId = "GomuBazooka",
				DashSpeed = 104,
				DashTime = dashTime,
				Width = 6.2,
				Height = 6.4,
				BackPad = 1.5,
				EndPad = 8.0,
				DebugColor = Color3.fromRGB(255, 85, 85),
				BVName = "LuffyBazookaDashBV",
				StopOnHit = true,
				DashStartData = {
					Jet = true,
				},
				BeforeDash = function(_startPos: Vector3, dashDir: Vector3)
					vfxRemote:FireAllClients("GomuBazookaDash", {
						Character = character,
						AimDir = dashDir,
						Duration = dashTime,
					})
				end,
				OnFinish = function(hitTarget: Model?, _approachOrigin: CFrame, dashDir: Vector3, finalRoot: BasePart?)
					if not ctx.IsCastAlive(player, character, cast) or not finalRoot or not finalRoot.Parent then
						ctx.CleanupCast(player, character, cast)
						return
					end

					local curHum = character:FindFirstChildOfClass("Humanoid")
					if curHum then
						curHum.WalkSpeed = 0
						curHum.JumpPower = 0
					end

					triggerSkillDestruction(
						ctx,
						character,
						vfxRemote,
						finalRoot.Position + Vector3.new(0, 0.3, 0) + dashDir * 5.2,
						dashDir,
						9.8,
						98,
						"Shatter",
						"JetBazooka",
						true
					)

					if hitTarget then
						vfxRemote:FireAllClients("SkillImpact", {
							Character = character,
							SkillId = "GomuBazooka",
							Target = hitTarget,
							Duration = slamTime,
							AimDir = dashDir,
						})
						vfxRemote:FireAllClients("GomuBazookaSlam", {
							Character = character,
							AimDir = dashDir,
							Duration = slamTime + 0.04,
							Jet = true,
						})
						ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, hitTarget, finalRoot, vfxRemote, {
							SkillId = "GomuBazooka",
							Damage = skill.Damage,
							GuardBreak = true,
							StunDuration = 1.05,
							PushDir = dashDir,
							PushHoriz = 92,
							PushUp = 28,
							PushDur = 0.28,
							Heavy = true,
						})
						task.delay(slamTime, function()
							ctx.CleanupCast(player, character, cast)
						end)
					else
						vfxRemote:FireAllClients("GomuBazookaSlam", {
							Character = character,
							AimDir = dashDir,
							Duration = slamTime,
							Jet = true,
						})
						task.delay(recoveryTime, function()
							ctx.CleanupCast(player, character, cast)
						end)
					end
				end,
			})
			return
		end

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local horizDir = flatUnit(aimDir, latestRoot.CFrame.LookVector)
		latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, horizDir)

		vfxRemote:FireAllClients("GomuBazookaSlam", {
			Character = character,
			AimDir = horizDir,
			Duration = 0.36,
			Jet = false,
		})

		local boxSize = Vector3.new(10.5, 7.6, 16)
		local boxCF = CFrame.lookAt(latestRoot.Position, latestRoot.Position + horizDir) * CFrame.new(0, 0.3, -8.5)
		ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(255, 85, 85), 0.26)

		triggerSkillDestruction(
			ctx,
			character,
			vfxRemote,
			latestRoot.Position + Vector3.new(0, 0.3, 0) + horizDir * 8.5,
			horizDir,
			9.5,
			90,
			"Heavy",
			"GomuBazooka",
			true
		)

		local rawHits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
		local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(latestRoot.Position, rawHits)
		for _, target in hits do
			ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, latestRoot, vfxRemote, {
				SkillId = "GomuBazooka",
				Damage = skill.Damage,
				GuardBreak = true,
				StunDuration = 1.05,
				PushDir = horizDir,
				PushHoriz = 92,
				PushUp = 28,
				PushDur = 0.28,
				Heavy = true,
			})
		end

		task.delay(slamTime + recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 3: Gum-Gum no Gatling Gun (segure até 5s para rajada contínua de socos multiplicados)
function LuffySkills.ExecuteGomuGatling(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	if not root then
		return
	end

	local isGear2 = character:GetAttribute("Awakened") == true
	local windupTime = 0.14
	local maxChannelTime = (skill.MaxHoldDuration :: number?) or 5.0
	local recoveryTime = 0.20
	local maxTotalDuration = windupTime + maxChannelTime + recoveryTime
	local maxTicks = 30
	local tickInterval = maxChannelTime / maxTicks -- ~0.167s -> 30 ticks em 5.0s

	local totalDmg = skill.Damage or 35
	local finisherDmg = math.max(2, math.round(totalDmg * 0.15))
	local perTickDmg = math.max(0.25, (totalDmg - finisherDmg) / maxTicks) -- 30 * 1.0 + 5 = 35 no total

	local boxSize = Vector3.new(10.0, 6.8, 15.5)
	local forwardOffset = 8.75 -- cobre Z = 1.0 .. 16.5 studs à frente

	local cast = ctx.BeginCast(player, character, "GomuGatling", slotIndex, skill.Cooldown, maxTotalDuration + 0.65, initialAimDir)

	local initHum = character:FindFirstChildOfClass("Humanoid")
	if initHum then
		initHum.WalkSpeed = 2
		initHum.JumpPower = 0
	end

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "GomuGatling",
		Duration = maxTotalDuration,
		Windup = windupTime,
		MaxChannel = maxChannelTime,
		Jet = isGear2,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local latestRoot = getRoot(character)
		if not latestRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local startAim = ctx.GetSkillAimDirection(character, cast)
		if not cast.IsAirborne then
			local startHoriz = flatUnit(startAim, latestRoot.CFrame.LookVector)
			latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, startHoriz)
		end

		character:SetAttribute("GomuGatlingChanneling", true)
		vfxRemote:FireAllClients("GomuGatling", {
			Character = character,
			AimDir = startAim,
			Duration = maxChannelTime + 0.15,
			Jet = isGear2,
		})

		local channelStart = os.clock()
		local minBurstTime = 0.28
		local tickCount = 0

		while ctx.IsCastAlive(player, character, cast) do
			local channelElapsed = os.clock() - channelStart
			if tickCount >= maxTicks or channelElapsed >= (maxChannelTime + 0.35) then
				break
			end
			if cast.Released and channelElapsed >= minBurstTime then
				break
			end

			local curRoot = getRoot(character)
			if not curRoot then
				break
			end
			tickCount += 1

			local aimDir = ctx.GetSkillAimDirection(character, cast)
			local boxCF = CFrame.lookAt(curRoot.Position, curRoot.Position + aimDir) * CFrame.new(0, 0.3, -forwardOffset)
			ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(255, 110, 80), tickInterval)

			local probeDist = if (tickCount % 2 == 1) then 6.0 else 12.0
			triggerSkillDestruction(
				ctx,
				character,
				vfxRemote,
				curRoot.Position + Vector3.new(0, 0.3, 0) + aimDir * probeDist,
				aimDir,
				if isGear2 then 7.6 else 6.8,
				if isGear2 then 86 else 74,
				"Heavy",
				if isGear2 then "JetGatling" else "GomuGatling"
			)

			local rawHits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
			local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(curRoot.Position, rawHits)
			local holdSec = tickInterval + 0.14

			for _, target in hits do
				ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, curRoot, vfxRemote, {
					SkillId = "GomuGatling",
					Damage = perTickDmg,
					GuardBreak = false,
					StunDuration = 0.26,
					PushDir = aimDir,
					PushHoriz = 4,
					PushUp = 0,
					PushDur = 0.08,
					BlockPushHoriz = 0,
					Heavy = false,
					ComboHoldSec = holdSec,
				})
			end

			local nextStepTarget = tickCount * tickInterval
			local sleepSec = math.clamp(nextStepTarget - (os.clock() - channelStart), 0.01, tickInterval)
			task.wait(sleepSec)
		end

		character:SetAttribute("GomuGatlingChanneling", nil)

		local stillAttacking = ctx.IsCastAlive(player, character, cast)
		if stillAttacking then
			local curRoot = getRoot(character)
			if curRoot then
				local aimDir = ctx.GetSkillAimDirection(character, cast)
				local boxCF = CFrame.lookAt(curRoot.Position, curRoot.Position + aimDir) * CFrame.new(0, 0.3, -forwardOffset)
				ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(255, 110, 80), 0.18)

				triggerSkillDestruction(
					ctx,
					character,
					vfxRemote,
					curRoot.Position + Vector3.new(0, 0.3, 0) + aimDir * forwardOffset,
					aimDir,
					if isGear2 then 9.6 else 8.8,
					if isGear2 then 96 else 86,
					"Heavy",
					if isGear2 then "JetGatlingFinisher" else "GomuGatlingFinisher",
					true
				)

				local rawHits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
				local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(curRoot.Position, rawHits)
				for _, target in hits do
					ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, curRoot, vfxRemote, {
						SkillId = "GomuGatling",
						Damage = finisherDmg,
						GuardBreak = false,
						StunDuration = 0.85,
						PushDir = aimDir,
						PushHoriz = 60,
						PushUp = 20,
						PushDur = 0.22,
						BlockPushHoriz = 18,
						Heavy = true,
					})
				end
			end
		end

		vfxRemote:FireAllClients("SkillStop", {
			Character = character,
			SkillId = "GomuGatling",
			Recovery = recoveryTime,
			Interrupted = not stillAttacking,
		})

		ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

		if character.Parent and stillAttacking then
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			local postHum = character:FindFirstChildOfClass("Humanoid")
			if postHum then
				postHum.WalkSpeed = 2
				postHum.JumpPower = 0
			end
		end

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 4: Gum-Gum no Whip (varredura ampla circular 270° que limpa inimigos ao redor)
function LuffySkills.ExecuteGomuWhip(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	if not root then
		return
	end

	local windupTime = 0.14
	local sweepTime = 0.25
	local recoveryTime = 0.16
	local totalDur = windupTime + sweepTime + recoveryTime
	local whipRadius = 18.5

	local cast = ctx.BeginCast(player, character, "GomuWhip", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "GomuWhip",
		Duration = totalDur,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local boxSize = Vector3.new(whipRadius * 2, 7.6, whipRadius * 2)
		local hitMap: { [Model]: boolean } = {}
		local waveCount = 2
		local waveDelay = 0.10

		for wave = 1, waveCount do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local curRoot = getRoot(character)
			if curRoot then
				local centerCF = CFrame.new(curRoot.Position + Vector3.new(0, 0.2, 0))
				ctx.HitboxDebugger.EmitBox(vfxRemote, centerCF, boxSize, Color3.fromRGB(255, 195, 70), 0.14)

				local rawHits = ctx.CollectModelsInOrientedBox(character, centerCF, boxSize)
				local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(curRoot.Position, rawHits)
				for _, target in hits do
					if hitMap[target] then
						continue
					end
					local tRoot = getRoot(target)
					if not tRoot then
						continue
					end
					local delta = tRoot.Position - curRoot.Position
					local awayFlat = Vector3.new(delta.X, 0, delta.Z)
					if awayFlat.Magnitude > (whipRadius + 1.4) or math.abs(delta.Y) > 5.8 then
						continue
					end

					local pushDir = if awayFlat.Magnitude > 0.05 then awayFlat.Unit else curRoot.CFrame.LookVector
					if ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, curRoot, vfxRemote, {
						SkillId = "GomuWhip",
						Damage = skill.Damage,
						GuardBreak = true,
						StunDuration = 1.0,
						PushDir = pushDir,
						PushHoriz = 76,
						PushUp = 22,
						PushDur = 0.24,
						Heavy = true,
						IsAreaAttack = true,
					}) then
						hitMap[target] = true
					end
				end
			end

			if wave < waveCount then
				task.wait(waveDelay)
			end
		end

		task.delay(math.max(0.05, sweepTime + recoveryTime - waveDelay), function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 4 (Gear Second): Gum-Gum no Yari (teleporta com Soru acima do inimigo, fica pairando e estica as duas pernas juntas lá de cima até o chão)
function LuffySkills.ExecuteGomuYari(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	if not root then
		return
	end

	local hangTime = 0.14
	local strikeTime = 0.24
	local recoveryTime = 0.18
	local totalDur = hangTime + strikeTime + recoveryTime

	local aimDir = if initialAimDir and initialAimDir.Magnitude > 0.05 then initialAimDir.Unit else root.CFrame.LookVector
	local targetModel: Model? = nil
	if
		targetHint
		and targetHint.Parent
		and ctx.CombatUtils.IsHostileTarget(character, targetHint)
		and not targetHint:GetAttribute("GrabLocked")
	then
		local hHum = targetHint:FindFirstChildOfClass("Humanoid")
		local hRoot = getRoot(targetHint)
		if hHum and hHum.Health > 0 and hRoot and (hRoot.Position - root.Position).Magnitude <= 85 then
			targetModel = targetHint
		end
	end
	if not targetModel then
		targetModel = findNearestAimEnemy(ctx, character, root.Position, aimDir, 75)
	end

	local fromPos = root.Position
	local flatFwd = flatUnit(aimDir, root.CFrame.LookVector)
	local baseAnchorPos: Vector3
	local faceDir = flatFwd
	if targetModel then
		local tRoot = getRoot(targetModel)
		if tRoot then
			baseAnchorPos = tRoot.Position
			faceDir = flatUnit(baseAnchorPos - fromPos, flatFwd)
		else
			baseAnchorPos = fromPos + flatFwd * 16
		end
	else
		local wallDist = raycastWorldDist(character, fromPos, flatFwd, 20)
		baseAnchorPos = fromPos + flatFwd * math.clamp(wallDist - 2.0, 4.0, 18.0)
	end

	local ceilDist = raycastWorldDist(character, baseAnchorPos, Vector3.yAxis, 24.0)
	local hoverHeight = math.clamp(ceilDist - 2.5, 8.0, 20.0)
	local airPos = Vector3.new(baseAnchorPos.X, baseAnchorPos.Y + hoverHeight, baseAnchorPos.Z)

	local cast = ctx.BeginCast(player, character, "GomuYari", slotIndex, skill.Cooldown, totalDur, initialAimDir, true)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = 0
		hum.JumpPower = 0
	end
	character:SetAttribute("RotationLocked", true)
	character:SetAttribute("EvasiveIFrameUntil", os.clock() + hangTime + 0.08)

	for _, child in root:GetChildren() do
		if child:IsA("BodyVelocity") then
			child:Destroy()
		end
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(airPos, airPos + faceDir)

	local yariBV = Instance.new("BodyVelocity")
	yariBV.Name = "LuffyYariBV"
	yariBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	yariBV.Velocity = Vector3.zero
	yariBV.Parent = root

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "GomuYari",
		Duration = totalDur,
		Windup = hangTime,
		Jet = true,
	})
	vfxRemote:FireAllClients("GomuYariTele", {
		Character = character,
		FromPos = fromPos,
		ToPos = airPos,
		AimDir = faceDir,
		HangTime = hangTime,
	})

	task.spawn(function()
		task.wait(hangTime)
		local curRoot = getRoot(character)
		if not ctx.IsCastAlive(player, character, cast) or not curRoot then
			if yariBV.Parent then
				yariBV:Destroy()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		curRoot.AssemblyLinearVelocity = Vector3.zero
		curRoot.CFrame = ctx.SafeLookAt(curRoot.Position, faceDir)
		if yariBV.Parent then
			yariBV.Velocity = Vector3.zero
		end

		local _, floorHitPos = raycastWorldDist(character, curRoot.Position, -Vector3.yAxis, 56)
		local floorY = if floorHitPos then floorHitPos.Y else (baseAnchorPos.Y - 3.0)
		local dropDist = math.max(8.0, curRoot.Position.Y - floorY)

		local extraBelowFloor = 9.0
		local hbHeight = dropDist + extraBelowFloor - 1.0
		local footOffset = CFrame.new(0, -(1.0 + hbHeight * 0.5), -0.35)
		local yariBoxSize = Vector3.new(10.5, hbHeight, 10.5) -- fixa ao Luffy estendendo até ~9 studs abaixo dos pés esticados
		local yariHB = ctx.CreateAttachedHitbox(
			character,
			curRoot,
			footOffset,
			yariBoxSize,
			"Block",
			Color3.fromRGB(255, 120, 155),
			strikeTime + 0.04,
			"GomuYari",
			vfxRemote
		)

		local hitMap: { [Model]: boolean } = {}
		local function sweepAttachedYariHits(refRoot: BasePart, centerRef: Vector3)
			if not yariHB.Parent then
				return
			end
			local rawHits = ctx.CollectModelsInOrientedBox(character, yariHB.CFrame, yariHB.Size)
			local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(centerRef, rawHits)
			for _, target in hits do
				if hitMap[target] then
					continue
				end
				local tRoot = getRoot(target)
				if not tRoot then
					continue
				end
				local away = Vector3.new(tRoot.Position.X - centerRef.X, 0, tRoot.Position.Z - centerRef.Z)
				local pushDir = if away.Magnitude > 0.05 then away.Unit else faceDir
				local inAir = tRoot.Position.Y > (floorY + 3.8)
				if ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, refRoot, vfxRemote, {
					SkillId = "GomuYari",
					Damage = skill.Damage,
					GuardBreak = true,
					StunDuration = 1.15,
					PushDir = pushDir,
					PushHoriz = if inAir then 22 else 38,
					PushUp = if inAir then -38 else 26,
					PushDur = 0.24,
					Heavy = true,
					IsAreaAttack = true,
				}) then
					hitMap[target] = true
				end
			end
		end

		local originPos = curRoot.Position + Vector3.new(0, -1.0, 0)
		local floorSpot = Vector3.new(curRoot.Position.X, floorY, curRoot.Position.Z)
		local impactCenter = floorSpot + Vector3.new(0, 1.5, 0)

		vfxRemote:FireAllClients("GomuYariStrike", {
			Character = character,
			OriginPos = originPos,
			ImpactPos = impactCenter,
			FloorPos = floorSpot,
			AimDir = faceDir,
			Duration = strikeTime,
		})

		local impactTriggered = false
		local impactDelay = strikeTime * 0.16
		local strikeStart = os.clock()
		while (os.clock() - strikeStart) < strikeTime do
			if not ctx.IsCastAlive(player, character, cast) or not curRoot.Parent then
				break
			end
			curRoot.AssemblyLinearVelocity = Vector3.zero
			local elapsedStrike = os.clock() - strikeStart
			if not impactTriggered and elapsedStrike >= impactDelay then
				impactTriggered = true
				ctx.DestructionService.TriggerImpact({
					Position = floorSpot + Vector3.new(0, 0.5, 0),
					Direction = -Vector3.yAxis,
					Radius = 7.0,
					Power = 82,
					Tier = "Heavy",
					Cause = "GomuYari",
					Attacker = character,
					VfxRemote = vfxRemote,
				})
			end
			sweepAttachedYariHits(curRoot, impactCenter)
			RunService.Heartbeat:Wait()
		end

		if yariHB.Parent then
			yariHB:Destroy()
		end
		if curRoot.Parent then
			ctx.ClearAttachedHitbox(vfxRemote, curRoot, "GomuYari")
		end
		if yariBV.Parent then
			yariBV:Destroy()
		end

		if not ctx.IsCastAlive(player, character, cast) or not curRoot.Parent then
			ctx.CleanupCast(player, character, cast)
			return
		end

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

return LuffySkills
