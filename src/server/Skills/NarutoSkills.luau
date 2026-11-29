--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local NarutoSkills = {}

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

-- 1: Combo Uzumaki (Grab: chute ascendente + surra de clones no ar + golpe de calcanhar)
function NarutoSkills.ExecuteUzumakiBarrage(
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
	local recoveryTime = 0.20
	local cast = ctx.BeginCast(player, character, "UzumakiBarrage", slotIndex, skill.Cooldown, windupTime + recoveryTime + 0.1, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "UzumakiBarrage",
		Duration = windupTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		ctx.ReleaseAirHold(cast)
		local grabDir = ctx.GetSkillAimDirection(character, cast)
		local lungeBV = Instance.new("BodyVelocity")
		lungeBV.Name = "UzumakiLungeBV"
		lungeBV.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		lungeBV.Velocity = grabDir * 38
		lungeBV.Parent = root

		local hitboxPart = ctx.CreateAttachedHitbox(character, root, CFrame.new(0, 0, -3.4), Vector3.new(7.0, 6.8, 7.8), "Block", Color3.fromRGB(255, 145, 35), windupTime, "UzumakiBarrage", vfxRemote)

		local hitTarget: Model? = nil
		local t0 = os.clock()
		while (os.clock() - t0) < windupTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			grabDir = ctx.GetSkillAimDirection(character, cast)
			lungeBV.Velocity = grabDir * 38
			local parts = Workspace:GetPartsInPart(hitboxPart, ctx.ExcludeAttacker(character))
			local found = ctx.FindValidEnemyFromParts(parts)
			if found then
				hitTarget = found
				break
			end
			task.wait(0.02)
		end

		hitboxPart:Destroy()
		ctx.ClearAttachedHitbox(vfxRemote, root, "UzumakiBarrage")
		if lungeBV.Parent then
			lungeBV:Destroy()
		end

		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local currentRoot = getRoot(character)
		if not currentRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		if not hitTarget then
			vfxRemote:FireAllClients("SkillStop", { Character = character, SkillId = "UzumakiBarrage", Recovery = recoveryTime })
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
			return
		end

		local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
		local targetRoot = getRoot(hitTarget)
		if not targetHumanoid or targetHumanoid.Health <= 0 or not targetRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		if ctx.CombatUtils.IsBlockingAttack(currentRoot, hitTarget, targetRoot) then
			local bDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, skill.Damage, false)
			vfxRemote:FireAllClients("BlockedHit", {
				Attacker = character,
				Target = hitTarget,
				Damage = bDmg,
				Style = "Punch",
			})
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
			return
		end

		character:SetAttribute("SkillFreeAim", false)
		character:SetAttribute("GrabLocked", true)
		hitTarget:SetAttribute("GrabLocked", true)

		local flatFwd = safeFlatDir(grabDir)
		local originCF = CFrame.lookAt(currentRoot.Position, currentRoot.Position + flatFwd)
		local victimStartCF = targetRoot.CFrame
		local finisherTime = ctx.GrabPaths.UzumakiBarrageFinisherTime
		local totalDur = ctx.GrabPaths.UzumakiBarrageTotalDuration

		local attHum = character:FindFirstChildOfClass("Humanoid")
		local prevAttAR = if attHum then attHum.AutoRotate else true
		local prevTgtAR = targetHumanoid.AutoRotate
		if attHum then
			attHum.AutoRotate = false
		end
		targetHumanoid.AutoRotate = false

		currentRoot.AssemblyLinearVelocity = Vector3.zero
		targetRoot.AssemblyLinearVelocity = Vector3.zero
		currentRoot.Anchored = true
		targetRoot.Anchored = true
		currentRoot.CFrame = originCF

		ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, totalDur + 0.1)
		ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, finisherTime + 1.0)

		vfxRemote:FireAllClients("GrabCutscene", {
			Attacker = character,
			Target = hitTarget,
			SkillId = "UzumakiBarrage",
			OriginCF = originCF,
			VictimStartCF = victimStartCF,
			ExplosionTime = finisherTime,
			Duration = totalDur,
		})

		local function unlockAtt()
			if character.Parent then
				character:SetAttribute("GrabLocked", nil)
			end
			if attHum and attHum.Parent then
				attHum.AutoRotate = prevAttAR
			end
			if currentRoot.Parent then
				currentRoot.Anchored = false
				currentRoot.AssemblyLinearVelocity = Vector3.zero
			end
		end
		local function unlockTgt()
			if hitTarget and hitTarget.Parent then
				hitTarget:SetAttribute("GrabLocked", nil)
			end
			if targetHumanoid.Parent then
				targetHumanoid.AutoRotate = prevTgtAR
			end
			if targetRoot.Parent then
				targetRoot.Anchored = false
			end
		end

		local grabStart = os.clock()
		local hitMask = { false, false, false, false }
		local finished = false
		local hbConn: RBXScriptConnection? = nil

		hbConn = RunService.Heartbeat:Connect(function()
			local elapsed = os.clock() - grabStart
			if not character.Parent or not hitTarget.Parent or (attHum and attHum.Health <= 0) then
				if hbConn then
					hbConn:Disconnect()
					hbConn = nil
				end
				if not finished then
					finished = true
					unlockTgt()
					unlockAtt()
					ctx.CleanupCast(player, character, cast)
				end
				return
			end

			if currentRoot.Parent then
				currentRoot.CFrame = originCF
				currentRoot.AssemblyLinearVelocity = Vector3.zero
			end

			local beats = { 0.48, 0.72, 0.94, 1.28 }
			for bIdx, tBeat in beats do
				if not hitMask[bIdx] and elapsed >= tBeat then
					hitMask[bIdx] = true
					local isLast = (bIdx == 4)
					local dmg = if isLast then 12 else 4
					if targetHumanoid.Parent and targetHumanoid.Health > 0 then
						if not isLast and targetHumanoid.Health > 1 then
							targetHumanoid:TakeDamage(math.min(dmg, targetHumanoid.Health - 1))
						elseif isLast then
							targetHumanoid:TakeDamage(dmg)
						end
					end
					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "UzumakiBarrage",
						Damage = dmg,
						Heavy = isLast,
					})
				end
			end

			if elapsed < finisherTime and targetRoot.Parent then
				targetRoot.CFrame = ctx.GrabPaths.GetUzumakiBarrageVictimCFrame(originCF, elapsed, victimStartCF)
				targetRoot.AssemblyLinearVelocity = Vector3.zero
			elseif not finished then
				finished = true
				if hbConn then
					hbConn:Disconnect()
					hbConn = nil
				end
				unlockTgt()
				if targetRoot.Parent then
					ctx.ApplyPush(targetRoot, flatFwd, 48, 16, 0.2)
				end
				task.delay(math.max(0.05, totalDur - finisherTime), function()
					unlockAtt()
					ctx.CleanupCast(player, character, cast)
				end)
			end
		end)
	end)
end

-- 2: Multi Clones das Sombras (onda ampla de clones atacando à frente)
function NarutoSkills.ExecuteCloneRush(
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

	local windupTime = 0.22
	local rushDur = 0.44
	local recoveryTime = 0.18
	local cast = ctx.BeginCast(player, character, "CloneRush", slotIndex, skill.Cooldown, windupTime + recoveryTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "CloneRush",
		Duration = windupTime + recoveryTime,
		Windup = windupTime,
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
		local startPos = curRoot.Position + aimDir * 2.0
		local range = 34
		vfxRemote:FireAllClients("CloneRush", {
			Attacker = character,
			StartPos = startPos,
			AimDir = aimDir,
			Distance = range,
			Duration = rushDur,
		})

		local hitAlready: { [Model]: boolean } = {}
		local boxSize = Vector3.new(12.4, 6.8, 7.0)
		local rushStart = os.clock()

		task.spawn(function()
			while (os.clock() - rushStart) < rushDur do
				local p = math.clamp((os.clock() - rushStart) / rushDur, 0, 1)
				local curPos = startPos + aimDir * (range * p)
				local boxCF = ctx.SafeLookAt(curPos, curPos + aimDir)
				local blockOrigin = CFrame.new(curPos - aimDir * 5.0)
				ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(255, 145, 45), 0.05)

				local targets = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
				for _, target in targets do
					if hitAlready[target] then
						continue
					end
					hitAlready[target] = true
					local hum = target:FindFirstChildOfClass("Humanoid")
					local tRoot = getRoot(target)
					if hum and hum.Health > 0 and tRoot and not target:GetAttribute("GrabLocked") then
						if ctx.CombatUtils.IsBlockingAttack(blockOrigin, target, tRoot) then
							local bDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, skill.Damage, false)
							vfxRemote:FireAllClients("BlockedHit", {
								Attacker = character,
								Target = target,
								Damage = bDmg,
								Style = "Punch",
							})
						else
							hum:TakeDamage(skill.Damage)
							ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 0.85)
							ctx.ApplyPush(tRoot, safeFlatDir(aimDir), 38, 12, 0.16)
							vfxRemote:FireAllClients("SkillHit", {
								Attacker = character,
								Target = target,
								SkillId = "CloneRush",
								Damage = skill.Damage,
								Heavy = true,
							})
						end
					end
				end
				task.wait(0.03)
			end
		end)

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 3: Rasengan (corrida com esfera espiral azul que rompe defesas)
function NarutoSkills.ExecuteRasengan(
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

	local windupTime = 0.28
	local dashTime = 0.42
	local holdTime = 0.30
	local recoveryTime = 0.20

	local cast = ctx.BeginCast(player, character, "Rasengan", slotIndex, skill.Cooldown, windupTime + dashTime + holdTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "Rasengan",
		Duration = windupTime + dashTime + recoveryTime,
		Windup = windupTime,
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
		ctx.ReleaseAirHold(cast)

		local dashDir = ctx.GetSkillAimDirection(character, cast)
		local bv = Instance.new("BodyVelocity")
		bv.Name = "RasenganBV"
		bv.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		bv.Velocity = dashDir * 74
		bv.Parent = curRoot

		local hitboxPart = ctx.CreateAttachedHitbox(character, curRoot, CFrame.new(0, 0.2, -3.4), Vector3.new(7.4, 7.2, 8.2), "Ball", Color3.fromRGB(55, 195, 255), dashTime, "Rasengan", vfxRemote)

		vfxRemote:FireAllClients("SkillDashStart", {
			Character = character,
			SkillId = "Rasengan",
			Duration = dashTime,
		})

		local dashStart = os.clock()
		local hitTarget: Model? = nil
		while (os.clock() - dashStart) < dashTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			dashDir = ctx.GetSkillAimDirection(character, cast)
			bv.Velocity = dashDir * 74
			local found = ctx.QueryMeleeDashHit(character, hitboxPart)
			if found then
				hitTarget = found
				break
			end
			task.wait(0.02)
		end

		hitboxPart:Destroy()
		ctx.ClearAttachedHitbox(vfxRemote, curRoot, "Rasengan")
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
				SkillId = "Rasengan",
				Duration = holdTime,
				Blocked = blocked,
			})

			if hum and tRoot then
				local knockDir = if cast.IsAirborne
					then Vector3.new(dashDir.X, math.max(0.1, dashDir.Y), dashDir.Z).Unit
					else safeFlatDir(dashDir)

				if blocked then
					local bDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, skill.Damage, true)
					tRoot.AssemblyLinearVelocity = Vector3.zero
					ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.5)
					vfxRemote:FireAllClients("GuardBreak", {
						Attacker = character,
						Target = hitTarget,
						Damage = bDmg,
						Duration = 1.5,
					})
				else
					hum:TakeDamage(skill.Damage)
					ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.1)
					ctx.ApplyPush(tRoot, knockDir, 68, 20, 0.24)
					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "Rasengan",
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
			vfxRemote:FireAllClients("SkillStop", { Character = character, SkillId = "Rasengan", Recovery = recoveryTime })
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
		end
	end)
end

-- 4: Fúria da Kyuubi (Grab brutal de chakra vermelho + Rasengan Vermelho)
function NarutoSkills.ExecuteKyuubiFury(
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
	local recoveryTime = 0.22
	local cast = ctx.BeginCast(player, character, "KyuubiFury", slotIndex, skill.Cooldown, windupTime + recoveryTime + 0.1, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "KyuubiFury",
		Duration = windupTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		ctx.ReleaseAirHold(cast)
		local grabDir = ctx.GetSkillAimDirection(character, cast)
		local bv = Instance.new("BodyVelocity")
		bv.Name = "KyuubiLungeBV"
		bv.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		bv.Velocity = grabDir * 44
		bv.Parent = root

		local hitboxPart = ctx.CreateAttachedHitbox(character, root, CFrame.new(0, 0, -3.5), Vector3.new(7.2, 6.8, 8.2), "Block", Color3.fromRGB(235, 32, 38), windupTime, "KyuubiFury", vfxRemote)

		local hitTarget: Model? = nil
		local t0 = os.clock()
		while (os.clock() - t0) < windupTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			grabDir = ctx.GetSkillAimDirection(character, cast)
			bv.Velocity = grabDir * 44
			local parts = Workspace:GetPartsInPart(hitboxPart, ctx.ExcludeAttacker(character))
			local found = ctx.FindValidEnemyFromParts(parts)
			if found then
				hitTarget = found
				break
			end
			task.wait(0.02)
		end

		hitboxPart:Destroy()
		ctx.ClearAttachedHitbox(vfxRemote, root, "KyuubiFury")
		if bv.Parent then
			bv:Destroy()
		end

		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local curRoot = getRoot(character)
		if not curRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		if not hitTarget then
			vfxRemote:FireAllClients("SkillStop", { Character = character, SkillId = "KyuubiFury", Recovery = recoveryTime })
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
			return
		end

		local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
		local targetRoot = getRoot(hitTarget)
		if not targetHumanoid or targetHumanoid.Health <= 0 or not targetRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		if ctx.CombatUtils.IsBlockingAttack(curRoot, hitTarget, targetRoot) then
			vfxRemote:FireAllClients("GuardBreak", {
				Attacker = character,
				Target = hitTarget,
				Damage = 0,
				Duration = 1.5,
			})
		end

		character:SetAttribute("SkillFreeAim", false)
		character:SetAttribute("GrabLocked", true)
		hitTarget:SetAttribute("GrabLocked", true)

		local flatFwd = safeFlatDir(grabDir)
		local originCF = CFrame.lookAt(curRoot.Position, curRoot.Position + flatFwd)
		local victimStartCF = targetRoot.CFrame
		local finisherTime = ctx.GrabPaths.KyuubiFuryFinisherTime
		local totalDur = ctx.GrabPaths.KyuubiFuryTotalDuration

		local attHum = character:FindFirstChildOfClass("Humanoid")
		local prevAttAR = if attHum then attHum.AutoRotate else true
		local prevTgtAR = targetHumanoid.AutoRotate
		if attHum then
			attHum.AutoRotate = false
		end
		targetHumanoid.AutoRotate = false

		curRoot.AssemblyLinearVelocity = Vector3.zero
		targetRoot.AssemblyLinearVelocity = Vector3.zero
		curRoot.Anchored = true
		targetRoot.Anchored = true
		curRoot.CFrame = originCF

		ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, totalDur + 0.1)
		ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, finisherTime + 1.1)

		vfxRemote:FireAllClients("GrabCutscene", {
			Attacker = character,
			Target = hitTarget,
			SkillId = "KyuubiFury",
			OriginCF = originCF,
			VictimStartCF = victimStartCF,
			ExplosionTime = finisherTime,
			Duration = totalDur,
		})

		local function unlockAtt()
			if character.Parent then
				character:SetAttribute("GrabLocked", nil)
			end
			if attHum and attHum.Parent then
				attHum.AutoRotate = prevAttAR
			end
			if curRoot.Parent then
				curRoot.Anchored = false
				curRoot.AssemblyLinearVelocity = Vector3.zero
			end
		end
		local function unlockTgt()
			if hitTarget and hitTarget.Parent then
				hitTarget:SetAttribute("GrabLocked", nil)
			end
			if targetHumanoid.Parent then
				targetHumanoid.AutoRotate = prevTgtAR
			end
			if targetRoot.Parent then
				targetRoot.Anchored = false
			end
		end

		local grabStart = os.clock()
		local hitsDone = { false, false, false }
		local finished = false
		local hbConn: RBXScriptConnection? = nil

		hbConn = RunService.Heartbeat:Connect(function()
			local elapsed = os.clock() - grabStart
			if not character.Parent or not hitTarget.Parent or (attHum and attHum.Health <= 0) then
				if hbConn then
					hbConn:Disconnect()
					hbConn = nil
				end
				if not finished then
					finished = true
					unlockTgt()
					unlockAtt()
					ctx.CleanupCast(player, character, cast)
				end
				return
			end

			if curRoot.Parent then
				curRoot.CFrame = originCF
				curRoot.AssemblyLinearVelocity = Vector3.zero
			end

			local schedule = {
				{ T = 0.45, Dmg = 9, Heavy = false },
				{ T = 0.80, Dmg = 9, Heavy = false },
				{ T = 1.48, Dmg = skill.Damage - 18, Heavy = true },
			}
			for i, entry in schedule do
				if not hitsDone[i] and elapsed >= entry.T then
					hitsDone[i] = true
					if targetHumanoid.Parent and targetHumanoid.Health > 0 then
						if not entry.Heavy and targetHumanoid.Health > 1 then
							targetHumanoid:TakeDamage(math.min(entry.Dmg, targetHumanoid.Health - 1))
						elseif entry.Heavy then
							targetHumanoid:TakeDamage(entry.Dmg)
						end
					end
					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "KyuubiFury",
						Damage = entry.Dmg,
						Heavy = entry.Heavy,
					})
				end
			end

			if elapsed < finisherTime and targetRoot.Parent then
				targetRoot.CFrame = ctx.GrabPaths.GetKyuubiFuryVictimCFrame(originCF, elapsed, victimStartCF)
				targetRoot.AssemblyLinearVelocity = Vector3.zero
			elseif not finished then
				finished = true
				if hbConn then
					hbConn:Disconnect()
					hbConn = nil
				end
				unlockTgt()
				if targetRoot.Parent then
					ctx.ApplyPush(targetRoot, flatFwd, 62, 22, 0.24)
				end
				task.delay(math.max(0.05, totalDur - finisherTime), function()
					unlockAtt()
					ctx.CleanupCast(player, character, cast)
				end)
			end
		end)
	end)
end

return NarutoSkills
