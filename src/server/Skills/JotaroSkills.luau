--!strict

local JotaroSkills = {}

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

-- 1: Star Finger (Star Platinum perfura à distância estendendo os dedos)
function JotaroSkills.ExecuteStarFinger(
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

	local windupTime = 0.18
	local strikeTime = 0.24
	local recoveryTime = 0.18
	local totalDur = windupTime + strikeTime + recoveryTime
	local maxRange = 30

	local cast = ctx.BeginCast(player, character, "StarFinger", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "StarFinger",
		Duration = totalDur,
		Windup = windupTime,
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

		vfxRemote:FireAllClients("StarFinger", {
			Character = character,
			AimDir = aimDir,
			Range = maxRange,
			Duration = 0.30,
		})

		local fullCF = CFrame.lookAt(latestRoot.Position, latestRoot.Position + aimDir) * CFrame.new(0, 0.3, -maxRange * 0.5)
		local fullSize = Vector3.new(4.8, 5.4, maxRange)
		ctx.HitboxDebugger.EmitBox(vfxRemote, fullCF, fullSize, Color3.fromRGB(165, 95, 255), 0.22)

		local hitMap: { [Model]: boolean } = {}
		local slices = 2
		local sliceLen = maxRange / slices
		for step = 1, slices do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local curRoot = getRoot(character)
			if curRoot then
				local centerDist = (step - 0.5) * sliceLen
				local sliceCF = CFrame.lookAt(curRoot.Position, curRoot.Position + aimDir) * CFrame.new(0, 0.3, -centerDist)
				local sliceSize = Vector3.new(4.8, 5.4, sliceLen + 2.0)
				local rawHits = ctx.CollectModelsInOrientedBox(character, sliceCF, sliceSize)
				local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(curRoot.Position, rawHits)
				for _, target in hits do
					if hitMap[target] then
						continue
					end
					if ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, curRoot, vfxRemote, {
						SkillId = "StarFinger",
						Damage = skill.Damage,
						GuardBreak = false,
						StunDuration = 0.80,
						PushDir = aimDir,
						PushHoriz = 48,
						PushUp = 10,
						PushDur = 0.18,
						BlockPushHoriz = 16,
						Heavy = true,
					}) then
						hitMap[target] = true
					end
				end
			end
			if step < slices then
				task.wait(0.05)
			end
		end

		task.delay(strikeTime + recoveryTime - 0.05, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 2: Star Breaker (soco carregado do Star Platinum esmagador quebra-guarda)
function JotaroSkills.ExecuteStarBreaker(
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

	local windupTime = 0.30
	local slamTime = 0.24
	local recoveryTime = 0.24
	local totalDur = windupTime + slamTime + recoveryTime

	local cast = ctx.BeginCast(player, character, "StarBreaker", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "StarBreaker",
		Duration = totalDur,
		Windup = windupTime,
	})

	local initialAim = ctx.GetSkillAimDirection(character, cast)
	vfxRemote:FireAllClients("StarBreaker", {
		Character = character,
		AimDir = flatUnit(initialAim, root.CFrame.LookVector),
		Windup = windupTime,
		Duration = totalDur,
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
		ctx.ApplyPush(latestRoot, horizDir, 24, 0, 0.12)

		local boxSize = Vector3.new(11, 8.5, 14)
		local boxCF = CFrame.lookAt(latestRoot.Position, latestRoot.Position + horizDir) * CFrame.new(0, 0.3, -7.5)
		ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(175, 90, 255), 0.24)

		local rawHits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
		local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(latestRoot.Position, rawHits)
		for _, target in hits do
			ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, latestRoot, vfxRemote, {
				SkillId = "StarBreaker",
				Damage = skill.Damage,
				GuardBreak = true,
				StunDuration = 1.10,
				PushDir = horizDir,
				PushHoriz = 88,
				PushUp = 24,
				PushDur = 0.26,
				Heavy = true,
			})
		end

		task.delay(slamTime + recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 3: Ora Ora Ora (segure até 5s para rajada contínua de socos multiplicados do Star Platinum — mesma mecânica do Gatling Gun)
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

function JotaroSkills.ExecuteOraBarrage(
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

	local cast = ctx.BeginCast(player, character, "OraBarrage", slotIndex, skill.Cooldown, maxTotalDuration + 0.65, initialAimDir)

	local initHum = character:FindFirstChildOfClass("Humanoid")
	if initHum then
		initHum.WalkSpeed = 2
		initHum.JumpPower = 0
	end

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "OraBarrage",
		Duration = maxTotalDuration,
		Windup = windupTime,
		MaxChannel = maxChannelTime,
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

		character:SetAttribute("OraBarrageChanneling", true)
		vfxRemote:FireAllClients("OraBarrage", {
			Character = character,
			AimDir = startAim,
			Duration = maxChannelTime + 0.15,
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
			local boxCF = ctx.SafeLookAt(curRoot.Position, aimDir) * CFrame.new(0, 0.3, -forwardOffset)
			ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(165, 85, 255), tickInterval)

			local probeDist = if (tickCount % 2 == 1) then 6.0 else 12.0
			triggerSkillDestruction(
				ctx,
				character,
				vfxRemote,
				curRoot.Position + Vector3.new(0, 0.3, 0) + aimDir * probeDist,
				aimDir,
				6.8,
				74,
				"Heavy",
				"OraBarrage"
			)

			local rawHits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
			local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(curRoot.Position, rawHits)
			local holdSec = tickInterval + 0.14

			for _, target in hits do
				ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, curRoot, vfxRemote, {
					SkillId = "OraBarrage",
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

		character:SetAttribute("OraBarrageChanneling", nil)

		local stillAttacking = ctx.IsCastAlive(player, character, cast)
		if stillAttacking then
			local curRoot = getRoot(character)
			if curRoot then
				local aimDir = ctx.GetSkillAimDirection(character, cast)
				local boxCF = ctx.SafeLookAt(curRoot.Position, aimDir) * CFrame.new(0, 0.3, -forwardOffset)
				ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(165, 85, 255), 0.18)

				triggerSkillDestruction(
					ctx,
					character,
					vfxRemote,
					curRoot.Position + Vector3.new(0, 0.3, 0) + aimDir * forwardOffset,
					aimDir,
					8.8,
					86,
					"Heavy",
					"OraBarrageFinisher",
					true
				)

				local rawHits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
				local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(curRoot.Position, rawHits)
				for _, target in hits do
					ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, curRoot, vfxRemote, {
						SkillId = "OraBarrage",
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
			SkillId = "OraBarrage",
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

-- 4: Inalar (Star Platinum puxa todo o ar na hitbox e arrasta os inimigos para perto do Jotaro)
function JotaroSkills.ExecuteStarInhale(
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
	local inhaleTicks = 10
	local tickInterval = 0.10
	local inhaleDuration = inhaleTicks * tickInterval
	local recoveryTime = 0.18
	local totalDur = windupTime + inhaleDuration + recoveryTime
	local inhaleRange = 36

	local cast = ctx.BeginCast(player, character, "StarInhale", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "StarInhale",
		Duration = totalDur,
		Windup = windupTime,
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
		local startHoriz = flatUnit(startAim, latestRoot.CFrame.LookVector)
		latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, startHoriz)

		vfxRemote:FireAllClients("StarInhale", {
			Character = character,
			AimDir = startHoriz,
			Range = inhaleRange,
			Duration = inhaleDuration,
		})

		local boxSize = Vector3.new(16, 10, inhaleRange)
		local hitboxPart = ctx.CreateAttachedHitbox(
			character,
			latestRoot,
			CFrame.new(0, 0.4, -inhaleRange * 0.5),
			boxSize,
			"Block",
			Color3.fromRGB(155, 210, 255),
			inhaleDuration,
			"StarInhale",
			vfxRemote
		)

		local capturedFirstHit: { [Model]: boolean } = {}
		for tickIdx = 1, inhaleTicks do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local curRoot = getRoot(character)
			if curRoot then
				local aimDir = ctx.GetSkillAimDirection(character, cast)
				local horizDir = flatUnit(aimDir, curRoot.CFrame.LookVector)
				curRoot.CFrame = ctx.SafeLookAt(curRoot.Position, horizDir)

				local pullFocus = curRoot.Position + horizDir * 4.5 + Vector3.new(0, 0.2, 0)
				local boxCF = CFrame.lookAt(curRoot.Position, curRoot.Position + horizDir) * CFrame.new(0, 0.4, -inhaleRange * 0.5)
				local rawHits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
				local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(curRoot.Position, rawHits)
				local holdTime = (inhaleTicks - tickIdx) * tickInterval + 0.16
				local isFinalTick = (tickIdx == inhaleTicks)

				for _, target in hits do
					local hum = target:FindFirstChildOfClass("Humanoid")
					local tRoot = getRoot(target)
					if not hum or hum.Health <= 0 or not tRoot or target:GetAttribute("GrabLocked") then
						continue
					end

					ctx.CombatUtils.NotifyDefenseCloneHit(target, holdTime)
					local blocked = ctx.CombatUtils.IsBlockingAttack(curRoot, target, tRoot)

					local toFocus = pullFocus - tRoot.Position
					local flatFocus = Vector3.new(toFocus.X, 0, toFocus.Z)
					local dist = flatFocus.Magnitude
					local pullDir = if dist > 0.05 then flatFocus.Unit else -horizDir

					-- Mesmo bloqueando, sofre sucção reduzida; sem bloquear, é arrastado até a frente do Jotaro
					local pullSpeed = if dist <= 1.2
						then 0
						elseif blocked then math.clamp(dist * 1.4, 10, 26)
						else math.clamp(dist * 3.8, 22, 76)

					if pullSpeed > 0 then
						ctx.ApplyPush(tRoot, pullDir, pullSpeed, if toFocus.Y > 1.2 then 4 else 0, 0.11)
					end

					if not capturedFirstHit[target] then
						capturedFirstHit[target] = true
						ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, curRoot, vfxRemote, {
							SkillId = "StarInhale",
							Damage = 5,
							GuardBreak = false,
							StunDuration = 0.52,
							PushDir = pullDir,
							PushHoriz = 0,
							PushUp = 0,
							BlockPushHoriz = 0,
							Heavy = false,
							ComboHoldSec = holdTime,
							IsAreaAttack = true,
						})
					elseif isFinalTick then
						local finishDmg = math.max(1, (skill.Damage or 14) - 5)
						ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, curRoot, vfxRemote, {
							SkillId = "StarInhale",
							Damage = finishDmg,
							GuardBreak = false,
							StunDuration = 0.65,
							PushDir = pullDir,
							PushHoriz = 0,
							PushUp = 0,
							BlockPushHoriz = 0,
							Heavy = true,
							ComboHoldSec = holdTime,
							IsAreaAttack = true,
						})
					elseif not blocked then
						ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 0.35)
					end
				end
			end

			if tickIdx < inhaleTicks then
				task.wait(tickInterval)
			end
		end

		if hitboxPart.Parent then
			hitboxPart:Destroy()
		end
		if latestRoot.Parent then
			ctx.ClearAttachedHitbox(vfxRemote, latestRoot, "StarInhale")
		end

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

return JotaroSkills
