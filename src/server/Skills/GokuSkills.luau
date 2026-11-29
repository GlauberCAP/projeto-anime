--!strict

local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local GokuSkills = {}

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function safeFlatDir(dir: Vector3): Vector3
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.05 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

-- 1: Rajada de Ki (4 esferas velozes em linha)
function GokuSkills.ExecuteKiBarrage(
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
	local barrageTime = 0.44
	local recoveryTime = 0.16
	local cast = ctx.BeginCast(player, character, "KiBarrage", slotIndex, skill.Cooldown, windupTime + barrageTime + recoveryTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "KiBarrage",
		Duration = windupTime + barrageTime + recoveryTime,
		Windup = windupTime,
	})

	local isKaioken = character:GetAttribute("SkinId") == "Kaioken"

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local perShotDmg = 5
		for shot = 1, 4 do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local curRoot = getRoot(character)
			if not curRoot then
				break
			end

			local aimDir = ctx.GetSkillAimDirection(character, cast)
			local sideSign = if shot % 2 == 0 then 1 else -1
			local startPos = curRoot.Position + curRoot.CFrame.RightVector * (sideSign * 0.9) + aimDir * 2.0 + Vector3.new(0, 0.35, 0)
			local dist = 54
			local flyDur = 0.38

			vfxRemote:FireAllClients("KiShot", {
				Attacker = character,
				StartPos = startPos,
				AimDir = aimDir,
				Distance = dist,
				Duration = flyDur,
				Kaioken = isKaioken,
			})

			task.spawn(function()
				local hitAlready: { [Model]: boolean } = {}
				local startClock = os.clock()
				local boxSize = Vector3.new(4.4, 4.4, 5.2)
				while (os.clock() - startClock) < flyDur do
					local p = math.clamp((os.clock() - startClock) / flyDur, 0, 1)
					local curPos = startPos + aimDir * (dist * p)
					local boxCF = ctx.SafeLookAt(curPos, curPos + aimDir)
					local blockOrigin = CFrame.new(curPos - aimDir * 5.0)
					ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(255, 200, 60), 0.04)

					local targets = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
					for _, target in targets do
						if hitAlready[target] then
							continue
						end
						local hum = target:FindFirstChildOfClass("Humanoid")
						local tRoot = getRoot(target)
						if hum and hum.Health > 0 and tRoot and not target:GetAttribute("GrabLocked") then
							hitAlready[target] = true
							if ctx.CombatUtils.IsBlockingAttack(blockOrigin, target, tRoot) then
								local bDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, perShotDmg, false)
								vfxRemote:FireAllClients("BlockedHit", {
									Attacker = character,
									Target = target,
									Damage = bDmg,
									Style = "Punch",
								})
							else
								hum:TakeDamage(perShotDmg)
								ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 0.42)
								ctx.ApplyPush(tRoot, safeFlatDir(aimDir), 12, 0, 0.08)
								vfxRemote:FireAllClients("SkillHit", {
									Attacker = character,
									Target = target,
									SkillId = "KiBarrage",
									Damage = perShotDmg,
									Heavy = (shot == 4),
								})
							end
						end
					end
					if next(hitAlready) ~= nil then
						break
					end
					task.wait(0.025)
				end
			end)

			if shot < 4 then
				task.wait(0.11)
			end
		end

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 2: Kaioken x3 (Blitz carmesim em alta velocidade com impacto pesado)
function GokuSkills.ExecuteKaiokenAssault(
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

	local windupTime = 0.16
	local dashTime = 0.40
	local holdTime = 0.34
	local recoveryTime = 0.20

	local cast = ctx.BeginCast(player, character, "KaiokenAssault", slotIndex, skill.Cooldown, windupTime + dashTime + holdTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "KaiokenAssault",
		Duration = windupTime + dashTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local currentRoot = getRoot(character)
		if not currentRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end
		ctx.ReleaseAirHold(cast)

		local dashDir = ctx.GetSkillAimDirection(character, cast)
		local bv = Instance.new("BodyVelocity")
		bv.Name = "KaiokenBV"
		bv.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		bv.Velocity = dashDir * 88
		bv.Parent = currentRoot

		local hitboxPart = ctx.CreateAttachedHitbox(character, currentRoot, CFrame.new(0, 0.2, -3.4), Vector3.new(7.4, 7.2, 8.2), "Ball", Color3.fromRGB(245, 35, 55), dashTime, "KaiokenAssault", vfxRemote)

		vfxRemote:FireAllClients("SkillDashStart", {
			Character = character,
			SkillId = "KaiokenAssault",
			Duration = dashTime,
		})

		local dashStart = os.clock()
		local hitTarget: Model? = nil
		while (os.clock() - dashStart) < dashTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			dashDir = ctx.GetSkillAimDirection(character, cast)
			bv.Velocity = dashDir * 88
			local found = ctx.QueryMeleeDashHit(character, hitboxPart)
			if found then
				hitTarget = found
				break
			end
			task.wait(0.02)
		end

		hitboxPart:Destroy()
		ctx.ClearAttachedHitbox(vfxRemote, currentRoot, "KaiokenAssault")
		if bv.Parent then
			bv:Destroy()
		end

		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local finalRoot = getRoot(character)
		if finalRoot then
			finalRoot.AssemblyLinearVelocity = Vector3.zero
			if cast.IsAirborne then
				ctx.ReattachAirHold(character, finalRoot, cast)
			end
		end

		if hitTarget then
			local hum = hitTarget:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(hitTarget)
			local blocked = finalRoot ~= nil and tRoot ~= nil and ctx.CombatUtils.IsBlockingAttack(finalRoot, hitTarget, tRoot)

			vfxRemote:FireAllClients("SkillImpact", {
				Attacker = character,
				Target = hitTarget,
				SkillId = "KaiokenAssault",
				Duration = holdTime,
				Blocked = blocked,
			})

			if hum and tRoot then
				local pushDir = if cast.IsAirborne
					then Vector3.new(dashDir.X, math.max(0.1, dashDir.Y), dashDir.Z).Unit
					else safeFlatDir(dashDir)

				if blocked then
					local bDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, skill.Damage, false)
					ctx.ApplyPush(tRoot, pushDir, 20, 0, 0.12)
					vfxRemote:FireAllClients("BlockedHit", {
						Attacker = character,
						Target = hitTarget,
						Damage = bDmg,
						Style = "Punch",
					})
				else
					hum:TakeDamage(skill.Damage)
					ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.05)
					ctx.ApplyPush(tRoot, pushDir, 62, 18, 0.22)
					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "KaiokenAssault",
						Damage = skill.Damage,
						Heavy = true,
					})
				end
			end

			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, holdTime)
			task.delay(holdTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
		else
			vfxRemote:FireAllClients("SkillStop", {
				Character = character,
				SkillId = "KaiokenAssault",
				Recovery = recoveryTime,
			})
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
		end
	end)
end

-- 3: Kamehameha (feixe de energia colossal com quebra de defesa)
function GokuSkills.ExecuteKamehameha(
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

	local windupTime = 0.44
	local beamDuration = 0.46
	local recoveryTime = 0.24
	local totalDur = windupTime + beamDuration + recoveryTime

	local cast = ctx.BeginCast(player, character, "Kamehameha", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "Kamehameha",
		Duration = totalDur,
		Windup = windupTime,
	})

	local initialDir = ctx.GetSkillAimDirection(character, cast)
	vfxRemote:FireAllClients("KamehamehaStart", {
		Attacker = character,
		OriginPos = root.Position + initialDir * 2.2,
		AimDir = initialDir,
		ChargeTime = windupTime,
		Range = 54,
		Duration = beamDuration,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local curRoot = getRoot(character)
		if not curRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local range = 54
		local beamStart = curRoot.Position + aimDir * 2.0 + Vector3.new(0, 0.2, 0)
		local beamCF = ctx.SafeLookAt(beamStart + aimDir * (range * 0.5), beamStart + aimDir * range)
		local boxSize = Vector3.new(8.4, 7.6, range)
		local blockOrigin = CFrame.new(beamStart - aimDir * 4.0)

		local hitAlready: { [Model]: boolean } = {}
		for _ = 1, 3 do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			ctx.HitboxDebugger.EmitBox(vfxRemote, beamCF, boxSize, Color3.fromRGB(55, 195, 255), 0.14)
			local hits = ctx.CollectModelsInOrientedBox(character, beamCF, boxSize)
			for _, target in hits do
				if hitAlready[target] then
					continue
				end
				hitAlready[target] = true

				local hum = target:FindFirstChildOfClass("Humanoid")
				local tRoot = getRoot(target)
				if hum and hum.Health > 0 and tRoot and not target:GetAttribute("GrabLocked") then
					if ctx.CombatUtils.IsBlockingAttack(blockOrigin, target, tRoot) then
						local bDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, skill.Damage, true)
						tRoot.AssemblyLinearVelocity = Vector3.zero
						ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 1.5)
						vfxRemote:FireAllClients("GuardBreak", {
							Attacker = character,
							Target = target,
							Damage = bDmg,
							Duration = 1.5,
						})
					else
						hum:TakeDamage(skill.Damage)
						ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 1.05)
						ctx.ApplyPush(tRoot, safeFlatDir(aimDir), 58, 18, 0.22)
						vfxRemote:FireAllClients("SkillHit", {
							Attacker = character,
							Target = target,
							SkillId = "Kamehameha",
							Damage = skill.Damage,
							Heavy = true,
						})
					end
				end
			end
			task.wait(0.14)
		end

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 4: Genki Dama (acumula esfera gigante acima da cabeça e detona à frente quebrando defesas)
function GokuSkills.ExecuteSpiritBomb(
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

	local chargeTime = 0.66
	local flyTime = 0.34
	local recoveryTime = 0.24
	local totalDur = chargeTime + flyTime + recoveryTime

	local cast = ctx.BeginCast(player, character, "SpiritBomb", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "SpiritBomb",
		Duration = totalDur,
		Windup = chargeTime,
	})

	local aimDir = ctx.GetSkillAimDirection(character, cast)
	local flat = safeFlatDir(aimDir)
	local targetGroundPos = root.Position + flat * 32
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = { character }
	local groundRay = Workspace:Raycast(targetGroundPos + Vector3.new(0, 12, 0), Vector3.new(0, -60, 0), rayParams)
	local impactPos = if groundRay then groundRay.Position else (targetGroundPos - Vector3.new(0, 2.5, 0))

	vfxRemote:FireAllClients("SpiritBomb", {
		Attacker = character,
		StartPos = root.Position,
		ImpactPos = impactPos,
		ChargeTime = chargeTime,
		TravelTime = flyTime,
	})

	task.spawn(function()
		task.wait(chargeTime + flyTime)
		if not character.Parent then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local blastCF = CFrame.new(impactPos + Vector3.new(0, 4.0, 0))
		local blastBox = Vector3.new(28, 22, 28)
		ctx.HitboxDebugger.EmitBox(vfxRemote, blastCF, blastBox, Color3.fromRGB(70, 210, 255), 0.32)

		local hits = ctx.CollectModelsInOrientedBox(character, blastCF, blastBox)
		for _, target in hits do
			local hum = target:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(target)
			if hum and hum.Health > 0 and tRoot and not target:GetAttribute("GrabLocked") then
				local delta = tRoot.Position - impactPos
				if delta.Magnitude > 16.5 then
					continue
				end
				local away = safeFlatDir(delta)
				local blastOrigin = CFrame.new(impactPos)

				if ctx.CombatUtils.IsBlockingAttack(blastOrigin, target, tRoot) then
					local bDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, skill.Damage, true)
					tRoot.AssemblyLinearVelocity = Vector3.zero
					ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 1.5)
					vfxRemote:FireAllClients("GuardBreak", {
						Attacker = character,
						Target = target,
						Damage = bDmg,
						Duration = 1.5,
					})
				else
					hum:TakeDamage(skill.Damage)
					ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 1.2)
					ctx.ApplyPush(tRoot, away, 66, 24, 0.24)
					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = target,
						SkillId = "SpiritBomb",
						Damage = skill.Damage,
						Heavy = true,
					})
				end
			end
		end

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

return GokuSkills
