--!strict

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

-- 1: Gum-Gum no Pistol (soco elástico longo em linha reta)
function LuffySkills.ExecuteGomuPistol(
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

	local windupTime = 0.20
	local stretchTime = 0.24
	local recoveryTime = 0.18
	local totalDur = windupTime + stretchTime + recoveryTime
	local maxRange = 36

	local cast = ctx.BeginCast(player, character, "GomuPistol", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "GomuPistol",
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

		vfxRemote:FireAllClients("GomuPistol", {
			Character = character,
			AimDir = aimDir,
			Range = maxRange,
			Duration = 0.28,
		})

		local fullCF = CFrame.lookAt(latestRoot.Position, latestRoot.Position + aimDir) * CFrame.new(0, 0.25, -maxRange * 0.5)
		local fullSize = Vector3.new(5.4, 5.6, maxRange)
		ctx.HitboxDebugger.EmitBox(vfxRemote, fullCF, fullSize, Color3.fromRGB(245, 95, 75), 0.24)

		local hitMap: { [Model]: boolean } = {}
		local sliceCount = 3
		local sliceLen = maxRange / sliceCount
		for step = 1, sliceCount do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local curRoot = getRoot(character)
			if curRoot then
				local centerDist = (step - 0.5) * sliceLen
				local sliceCF = CFrame.lookAt(curRoot.Position, curRoot.Position + aimDir) * CFrame.new(0, 0.25, -centerDist)
				local sliceSize = Vector3.new(5.4, 5.6, sliceLen + 2.0)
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
						BlockPushHoriz = 20,
						Heavy = true,
					}) then
						hitMap[target] = true
					end
				end
			end
			if step < sliceCount then
				task.wait(0.05)
			end
		end

		task.delay(stretchTime + recoveryTime - 0.10, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 2: Gum-Gum no Bazooka (carrega braços para trás -> golpe duplo devastador quebra-guarda)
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

	local windupTime = 0.38
	local slamTime = 0.26
	local recoveryTime = 0.24
	local totalDur = windupTime + slamTime + recoveryTime

	local cast = ctx.BeginCast(player, character, "GomuBazooka", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "GomuBazooka",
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
		ctx.ApplyPush(latestRoot, horizDir, 28, 0, 0.14)

		vfxRemote:FireAllClients("GomuBazookaSlam", {
			Character = character,
			AimDir = horizDir,
			Duration = 0.36,
		})

		local boxSize = Vector3.new(10.5, 7.6, 16)
		local boxCF = CFrame.lookAt(latestRoot.Position, latestRoot.Position + horizDir) * CFrame.new(0, 0.3, -8.5)
		ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(255, 85, 85), 0.26)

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

	local windupTime = 0.14
	local maxChannelTime = (skill.MaxHoldDuration :: number?) or 5.0
	local recoveryTime = 0.20
	local maxTotalDuration = windupTime + maxChannelTime + recoveryTime
	local maxTicks = 40
	local tickInterval = maxChannelTime / maxTicks -- 0.125s -> 40 ticks em 5.0s

	local totalDmg = skill.Damage or 26
	local finisherDmg = math.max(2, math.round(totalDmg * 0.15))
	local perTickDmg = math.max(0.25, (totalDmg - finisherDmg) / maxTicks)

	local boxSize = Vector3.new(10.0, 6.8, 15.5)
	local forwardOffset = 8.75 -- cobre Z = 1.0 .. 16.5 studs à frente

	local cast = ctx.BeginCast(player, character, "GomuGatling", slotIndex, skill.Cooldown, maxTotalDuration, initialAimDir)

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
		})

		local channelStart = os.clock()
		local minBurstTime = 0.28
		local tickCount = 0

		while ctx.IsCastAlive(player, character, cast) do
			local channelElapsed = os.clock() - channelStart
			if tickCount >= maxTicks or channelElapsed >= (maxChannelTime + 0.15) then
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

			task.wait(tickInterval)
		end

		character:SetAttribute("GomuGatlingChanneling", nil)

		local stillAttacking = ctx.IsCastAlive(player, character, cast)
		if stillAttacking then
			local curRoot = getRoot(character)
			if curRoot then
				local aimDir = ctx.GetSkillAimDirection(character, cast)
				local boxCF = CFrame.lookAt(curRoot.Position, curRoot.Position + aimDir) * CFrame.new(0, 0.3, -forwardOffset)
				ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(255, 110, 80), 0.18)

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

	local windupTime = 0.24
	local sweepTime = 0.36
	local recoveryTime = 0.22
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

		for wave = 1, waveCount do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local curRoot = getRoot(character)
			if curRoot then
				local centerCF = CFrame.new(curRoot.Position + Vector3.new(0, 0.2, 0))
				ctx.HitboxDebugger.EmitBox(vfxRemote, centerCF, boxSize, Color3.fromRGB(255, 195, 70), 0.16)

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
				task.wait(0.14)
			end
		end

		task.delay(sweepTime + recoveryTime - 0.14, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

return LuffySkills
