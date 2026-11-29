--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local YujiSkills = {}

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- 1: Punho Divergente (Dash + Soco + Segundo Impacto Atrasado de Energia Amaldiçoada)
function YujiSkills.ExecuteDivergentFist(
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
	local dashTime = 0.36
	local impactHoldTime = 0.28
	local recoveryTime = 0.18
	local echoDelay = 0.38
	local firstDamage = 14
	local echoDamage = 10

	local cast = ctx.BeginCast(player, character, "DivergentFist", slotIndex, skill.Cooldown, windupTime + dashTime + impactHoldTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "DivergentFist",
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
		local dashBV = Instance.new("BodyVelocity")
		dashBV.Name = "DivergentFistDash"
		dashBV.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		dashBV.Velocity = dashDir * 68
		dashBV.Parent = currentRoot

		local hitboxOffset = CFrame.new(0, 0.2, -3.4)
		local hitboxSize = Vector3.new(7.2, 7.2, 8.0)
		local hitboxPart = ctx.CreateAttachedHitbox(character, currentRoot, hitboxOffset, hitboxSize, "Ball", Color3.fromRGB(45, 195, 255), dashTime, "DivergentFist", vfxRemote)

		vfxRemote:FireAllClients("SkillDashStart", {
			Character = character,
			SkillId = "DivergentFist",
			Duration = dashTime,
		})

		local dashStart = os.clock()
		local hitTarget: Model? = nil
		while (os.clock() - dashStart) < dashTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			dashDir = ctx.GetSkillAimDirection(character, cast)
			dashBV.Velocity = dashDir * 68
			local found = ctx.QueryMeleeDashHit(character, hitboxPart)
			if found then
				hitTarget = found
				break
			end
			task.wait(0.02)
		end

		hitboxPart:Destroy()
		ctx.ClearAttachedHitbox(vfxRemote, currentRoot, "DivergentFist")
		if dashBV.Parent then
			dashBV:Destroy()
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
			local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
			local targetRoot = getRoot(hitTarget)
			local blocked = finalRoot ~= nil and targetRoot ~= nil and ctx.CombatUtils.IsBlockingAttack(finalRoot, hitTarget, targetRoot)

			vfxRemote:FireAllClients("SkillImpact", {
				Attacker = character,
				Target = hitTarget,
				SkillId = "DivergentFist",
				Duration = impactHoldTime,
				Blocked = blocked,
			})

			if targetHumanoid and targetRoot then
				local knockDir = if cast.IsAirborne
					then Vector3.new(dashDir.X, math.max(0.08, dashDir.Y), dashDir.Z).Unit
					else Vector3.new(dashDir.X, 0, dashDir.Z).Unit

				if blocked then
					local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, firstDamage, false)
					ctx.ApplyPush(targetRoot, knockDir, 18, 0, 0.12)
					vfxRemote:FireAllClients("BlockedHit", {
						Attacker = character,
						Target = hitTarget,
						Damage = blockedDmg,
					})
				else
					targetHumanoid:TakeDamage(firstDamage)
					ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 0.72)
					ctx.ApplyPush(targetRoot, knockDir, 16, 0, 0.12)

					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "DivergentFist",
						Damage = firstDamage,
						Heavy = false,
					})

					-- Segundo impacto atrasado característico do Punho Divergente
					task.delay(echoDelay, function()
						if not hitTarget.Parent or not targetHumanoid.Parent or targetHumanoid.Health <= 0 then
							return
						end
						if hitTarget:GetAttribute("GrabLocked") then
							return
						end
						local currentTargetRoot = getRoot(hitTarget)
						if not currentTargetRoot then
							return
						end

						if ctx.CombatUtils.IsBlockingAttack(finalRoot or currentTargetRoot, hitTarget, currentTargetRoot) then
							local bDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, echoDamage, false)
							ctx.ApplyPush(currentTargetRoot, knockDir, 14, 0, 0.10)
							vfxRemote:FireAllClients("BlockedHit", {
								Attacker = character,
								Target = hitTarget,
								Damage = bDmg,
							})
							return
						end

						targetHumanoid:TakeDamage(echoDamage)
						ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.0)
						ctx.ApplyPush(currentTargetRoot, knockDir, 84, 20, 0.28)
						vfxRemote:FireAllClients("DivergentEcho", {
							Attacker = character,
							Target = hitTarget,
							Damage = echoDamage,
						})
					end)
				end
			end

			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, impactHoldTime)
			task.delay(impactHoldTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
		else
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
		end
	end)
end

-- 2: Chute Manji (Chute Acrobático Giratório Ascendente com Quebra de Defesa)
function YujiSkills.ExecuteManjiKick(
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

	local totalDuration = 1.15
	local hitTime = 0.42

	local cast = ctx.BeginCast(player, character, "ManjiKick", slotIndex, skill.Cooldown, totalDuration, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "ManjiKick",
		Duration = totalDuration,
		Windup = hitTime,
	})

	task.spawn(function()
		task.wait(0.24)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local currentRoot = getRoot(character)
		if currentRoot then
			ctx.ReleaseAirHold(cast)
			local dashDir = ctx.GetSkillAimDirection(character, cast)
			local hopBV = Instance.new("BodyVelocity")
			hopBV.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
			hopBV.Velocity = dashDir * 30
			hopBV.Parent = currentRoot
			Debris:AddItem(hopBV, 0.22)
		end

		task.wait(hitTime - 0.24)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local strikeRoot = getRoot(character)
		if not strikeRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		if cast.IsAirborne then
			ctx.ReattachAirHold(character, strikeRoot, cast)
		end

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local boxCF = ctx.SafeLookAt(strikeRoot.Position + aimDir * 4.5 + Vector3.new(0, 0.8, 0), aimDir)
		local boxSize = Vector3.new(9.5, 8.5, 9.5)

		ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(70, 210, 255), 0.24)

		local hits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
		for _, target in hits do
			local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
			local targetRoot = getRoot(target)
			if not targetHumanoid or not targetRoot then
				continue
			end

			if ctx.CombatUtils.IsBlockingAttack(strikeRoot, target, targetRoot) then
				targetRoot.AssemblyLinearVelocity = Vector3.zero
				local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, skill.Damage, true)
				ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 1.5)
				vfxRemote:FireAllClients("GuardBreak", {
					Attacker = character,
					Target = target,
					Damage = blockedDmg,
					Duration = 1.5,
				})
				continue
			end

			targetHumanoid:TakeDamage(skill.Damage)
			ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 1.05)
			local launchDir = (Vector3.new(aimDir.X, 0, aimDir.Z).Unit * 0.72 + Vector3.new(0, 0.68, 0)).Unit
			ctx.ApplyPush(targetRoot, launchDir, 68, 22, 0.24)

			vfxRemote:FireAllClients("SkillHit", {
				Attacker = character,
				Target = target,
				SkillId = "ManjiKick",
				Damage = skill.Damage,
				Heavy = true,
			})
		end

		task.delay(totalDuration - hitTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 3: Investida Brutal (Grab pela gola -> Joelhada -> Cruzado -> Esmagamento no chão)
function YujiSkills.ExecuteCursedRush(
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
	local recoveryTime = 0.20
	local cast = ctx.BeginCast(player, character, "CursedRush", slotIndex, skill.Cooldown, windupTime + recoveryTime + 0.1, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "CursedRush",
		Duration = windupTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		ctx.ReleaseAirHold(cast)

		local grabDir = ctx.GetSkillAimDirection(character, cast)
		local lungeBV = Instance.new("BodyVelocity")
		lungeBV.Name = "CursedRushLungeBV"
		lungeBV.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		lungeBV.Velocity = grabDir * 36
		lungeBV.Parent = root

		local hitboxOffset = CFrame.new(0, 0, -3.4)
		local hitboxSize = Vector3.new(6.8, 6.8, 7.6)
		local hitboxPart = ctx.CreateAttachedHitbox(character, root, hitboxOffset, hitboxSize, "Block", Color3.fromRGB(55, 195, 255), windupTime, "CursedRush", vfxRemote)

		local hitTarget: Model? = nil
		local startWait = os.clock()
		while (os.clock() - startWait) < windupTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			grabDir = ctx.GetSkillAimDirection(character, cast)
			lungeBV.Velocity = grabDir * 36
			local parts = Workspace:GetPartsInPart(hitboxPart, ctx.ExcludeAttacker(character))
			local found = ctx.FindValidEnemyFromParts(parts)
			if found then
				hitTarget = found
				break
			end
			task.wait(0.02)
		end

		hitboxPart:Destroy()
		ctx.ClearAttachedHitbox(vfxRemote, root, "CursedRush")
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
			vfxRemote:FireAllClients("SkillStop", {
				Character = character,
				SkillId = "CursedRush",
				Recovery = recoveryTime,
			})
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
			ctx.StateManager.SetState(character, ctx.Constants.States.Idle)
			return
		end

		if ctx.CombatUtils.IsBlockingAttack(currentRoot, hitTarget, targetRoot) then
			local knockDir = if cast.IsAirborne then grabDir.Unit else Vector3.new(grabDir.X, 0, grabDir.Z).Unit
			local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, skill.Damage, false)
			ctx.ApplyPush(targetRoot, knockDir, 18, 0, 0.12)
			vfxRemote:FireAllClients("BlockedHit", {
				Attacker = character,
				Target = hitTarget,
				Damage = blockedDmg,
			})
			vfxRemote:FireAllClients("SkillStop", {
				Character = character,
				SkillId = "CursedRush",
				Recovery = recoveryTime,
			})
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
			return
		end

		-- Sequência cinemática coreografada do Grab
		character:SetAttribute("SkillFreeAim", false)
		character:SetAttribute("GrabLocked", true)
		hitTarget:SetAttribute("GrabLocked", true)

		local flatForward = Vector3.new(grabDir.X, 0, grabDir.Z)
		if flatForward.Magnitude < 0.05 then
			flatForward = Vector3.new(currentRoot.CFrame.LookVector.X, 0, currentRoot.CFrame.LookVector.Z)
		end
		if flatForward.Magnitude < 0.05 then
			flatForward = Vector3.new(0, 0, -1)
		end
		flatForward = flatForward.Unit

		local originCF = CFrame.lookAt(currentRoot.Position, currentRoot.Position + flatForward)
		local victimStartCF = targetRoot.CFrame
		local finisherTime = ctx.GrabPaths.CursedRushFinisherTime
		local totalDur = ctx.GrabPaths.CursedRushTotalDuration

		local attHum = character:FindFirstChildOfClass("Humanoid")
		local prevAttAutoRotate = if attHum then attHum.AutoRotate else true
		local prevTgtAutoRotate = targetHumanoid.AutoRotate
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
		ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, finisherTime + 1.2)

		vfxRemote:FireAllClients("GrabCutscene", {
			Attacker = character,
			Target = hitTarget,
			SkillId = "CursedRush",
			OriginCF = originCF,
			VictimStartCF = victimStartCF,
			ExplosionTime = finisherTime,
			Duration = totalDur,
		})

		local function unlockAttacker()
			if character.Parent then
				character:SetAttribute("GrabLocked", nil)
			end
			if attHum and attHum.Parent then
				attHum.AutoRotate = prevAttAutoRotate
			end
			if currentRoot.Parent then
				currentRoot.Anchored = false
				currentRoot.AssemblyLinearVelocity = Vector3.zero
			end
		end

		local function unlockVictim()
			if hitTarget and hitTarget.Parent then
				hitTarget:SetAttribute("GrabLocked", nil)
			end
			if targetHumanoid.Parent then
				targetHumanoid.AutoRotate = prevTgtAutoRotate
			end
			if targetRoot.Parent then
				targetRoot.Anchored = false
			end
		end

		local grabStart = os.clock()
		local kneeDone = false
		local hookDone = false
		local slamDone = false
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
					unlockVictim()
					unlockAttacker()
					ctx.CleanupCast(player, character, cast)
					if character.Parent then
						ctx.StateManager.SetState(character, ctx.Constants.States.Idle)
					end
					if hitTarget.Parent then
						ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Idle)
					end
				end
				return
			end

			if currentRoot.Parent then
				currentRoot.CFrame = originCF
				currentRoot.AssemblyLinearVelocity = Vector3.zero
			end

			if not kneeDone and elapsed >= 0.45 then
				kneeDone = true
				if targetHumanoid.Parent and targetHumanoid.Health > 1 then
					targetHumanoid:TakeDamage(math.min(8, targetHumanoid.Health - 1))
					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "CursedRush",
						Damage = 8,
						Heavy = false,
					})
				end
			end

			if not hookDone and elapsed >= 0.78 then
				hookDone = true
				if targetHumanoid.Parent and targetHumanoid.Health > 1 then
					targetHumanoid:TakeDamage(math.min(8, targetHumanoid.Health - 1))
					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "CursedRush",
						Damage = 8,
						Heavy = false,
					})
				end
			end

			if not slamDone then
				if elapsed >= finisherTime then
					slamDone = true
					local peakCF = ctx.GrabPaths.GetCursedRushVictimCFrame(originCF, finisherTime, victimStartCF)
					if targetRoot.Parent then
						targetRoot.CFrame = peakCF
						targetRoot.AssemblyLinearVelocity = Vector3.zero
					end
					unlockVictim()

					if targetHumanoid.Parent and targetHumanoid.Health > 0 then
						targetHumanoid:TakeDamage(18)
						ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.2)
						if targetRoot.Parent then
							local blastDir = (originCF.LookVector * 0.88 + Vector3.new(0, 0.36, 0)).Unit
							ctx.ApplyPush(targetRoot, blastDir, 84, 22, 0.26)
						end
						vfxRemote:FireAllClients("SkillHit", {
							Attacker = character,
							Target = hitTarget,
							SkillId = "CursedRush",
							Damage = 18,
							Heavy = true,
						})
					end
				elseif targetRoot.Parent then
					targetRoot.CFrame = ctx.GrabPaths.GetCursedRushVictimCFrame(originCF, elapsed, victimStartCF)
					targetRoot.AssemblyLinearVelocity = Vector3.zero
				end
			elseif elapsed >= totalDur then
				if hbConn then
					hbConn:Disconnect()
					hbConn = nil
				end
				if not finished then
					finished = true
					unlockAttacker()
					ctx.CleanupCast(player, character, cast)
					if character.Parent and ctx.StateManager.GetState(character) == ctx.Constants.States.Attacking then
						ctx.StateManager.SetState(character, ctx.Constants.States.Idle)
					end
				end
			end
		end)
	end)
end

-- 4: Fulgor Negro (Black Flash com janela opcional de Crítico no segundo clique)
function YujiSkills.ExecuteBlackFlash(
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

	local windupTime = 0.60
	local dashTime = 0.34
	local impactHoldTime = 0.42
	local recoveryTime = 0.22

	local cast = ctx.BeginCast(player, character, "BlackFlash", slotIndex, skill.Cooldown, windupTime + dashTime + impactHoldTime, initialAimDir)
	cast.TimingWindowOpen = false
	cast.TimingHit = false

	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "BlackFlash",
		Duration = windupTime + dashTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(0.24)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		cast.TimingWindowOpen = true
		vfxRemote:FireClient(player, "BlackFlashWindow", {
			Character = character,
			Duration = 0.34,
		})

		task.wait(windupTime - 0.24)
		cast.TimingWindowOpen = false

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

		local isCrit = cast.TimingHit == true
		local dashSpeed = if isCrit then 84 else 74
		local dashDir = ctx.GetSkillAimDirection(character, cast)

		local dashBV = Instance.new("BodyVelocity")
		dashBV.Name = "BlackFlashDash"
		dashBV.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		dashBV.Velocity = dashDir * dashSpeed
		dashBV.Parent = currentRoot

		local hitboxOffset = CFrame.new(0, 0.2, -3.6)
		local hitboxSize = Vector3.new(7.8, 7.8, 8.6)
		local hitboxPart = ctx.CreateAttachedHitbox(character, currentRoot, hitboxOffset, hitboxSize, "Ball", Color3.fromRGB(255, 30, 60), dashTime, "BlackFlash", vfxRemote)

		vfxRemote:FireAllClients("SkillDashStart", {
			Character = character,
			SkillId = "BlackFlash",
			Duration = dashTime,
			Critical = isCrit,
		})

		local dashStart = os.clock()
		local hitTarget: Model? = nil
		while (os.clock() - dashStart) < dashTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			dashDir = ctx.GetSkillAimDirection(character, cast)
			dashBV.Velocity = dashDir * dashSpeed
			local found = ctx.QueryMeleeDashHit(character, hitboxPart)
			if found then
				hitTarget = found
				break
			end
			task.wait(0.02)
		end

		hitboxPart:Destroy()
		ctx.ClearAttachedHitbox(vfxRemote, currentRoot, "BlackFlash")
		if dashBV.Parent then
			dashBV:Destroy()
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
			local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
			local targetRoot = getRoot(hitTarget)
			local isBlocking = finalRoot ~= nil and targetRoot ~= nil and ctx.CombatUtils.IsBlockingAttack(finalRoot, hitTarget, targetRoot)
			local guardBroken = isBlocking and (skill.GuardBreak == true)

			local finalDamage = if isCrit then 52 else skill.Damage

			vfxRemote:FireAllClients("SkillImpact", {
				Attacker = character,
				Target = hitTarget,
				SkillId = "BlackFlash",
				Duration = impactHoldTime,
				Blocked = guardBroken,
				Critical = isCrit,
			})

			if targetHumanoid and targetRoot then
				local knockDir = if cast.IsAirborne
					then Vector3.new(dashDir.X, math.max(0.12, dashDir.Y), dashDir.Z).Unit
					else Vector3.new(dashDir.X, 0, dashDir.Z).Unit

				if guardBroken then
					targetRoot.AssemblyLinearVelocity = Vector3.zero
					local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, finalDamage, true)
					ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.65)
					vfxRemote:FireAllClients("GuardBreak", {
						Attacker = character,
						Target = hitTarget,
						Damage = blockedDmg,
						Duration = 1.65,
					})
				else
					targetHumanoid:TakeDamage(finalDamage)
					ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.35)
					ctx.ApplyPush(targetRoot, knockDir, if isCrit then 108 else 88, 26, 0.34)

					vfxRemote:FireAllClients("BlackFlashHit", {
						Attacker = character,
						Target = hitTarget,
						Damage = finalDamage,
						Critical = isCrit,
					})
				end
			end

			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, impactHoldTime)
			task.delay(impactHoldTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
		else
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
		end
	end)
end

return YujiSkills
