--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local YujiSkills = {}

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- 1: Punho Divergente (Dash + Soco + Eco Atrasado; janela de milissegundos com [1]/[M1] -> Fulgor Negro 2x)
-- Durante Arrancada [4]: avança em dash e tem 10% de chance automática de Fulgor Negro (2x dano).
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

	local fromSprint = character:GetAttribute("YujiSprinting") == true
	if fromSprint then
		character:SetAttribute("YujiSprinting", false)
	end

	local windupTime = if fromSprint then 0.14 else 0.20
	local dashTime = if fromSprint then 0.34 else 0.36
	local impactHoldTime = 0.28
	local recoveryTime = 0.18
	local armLeadDelay = 0.24
	local timingWindowDur = 0.14 -- 140ms estrito antes do eco
	local echoDelay = 0.42
	local firstDamage = 14
	local echoDamage = 10

	local cast = ctx.BeginCast(player, character, "DivergentFist", slotIndex, skill.Cooldown, windupTime + dashTime + impactHoldTime, initialAimDir)
	cast.TimingWindowOpen = false
	cast.TimingHit = false
	cast.TimingFailed = false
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

		ctx.RunPathDashSkill({
			Player = player,
			Character = character,
			Cast = cast,
			VfxRemote = vfxRemote,
			SkillId = "DivergentFist",
			DashSpeed = if fromSprint then 86 else 68,
			DashTime = dashTime,
			Width = 4.2,
			Height = 6.0,
			BackPad = 1.5,
			EndPad = ctx.Constants.Combat.M1HitboxSize.Z,
			DebugColor = Color3.fromRGB(45, 195, 255),
			BVName = "DivergentFistDash",
			StopOnHit = true,
			OnFinish = function(hitTarget, approachOrigin, dashDir, finalRoot)
				if hitTarget then
					local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
					local targetRoot = getRoot(hitTarget)
					if targetHumanoid and targetRoot and ctx.CombatUtils.TryTriggerSuperSpeedDodge(approachOrigin, hitTarget, vfxRemote, false) then
						ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
						task.delay(recoveryTime, function()
							ctx.CleanupCast(player, character, cast)
						end)
						return
					end

					local blocked = targetRoot ~= nil and ctx.CombatUtils.IsBlockingAttack(approachOrigin, hitTarget, targetRoot)
					local noCursed = character:GetAttribute("SharinganCopyNoCursed") == true
					local sprintBF = (not noCursed) and fromSprint and not blocked and (math.random() < 0.10)

					vfxRemote:FireAllClients("SkillImpact", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "DivergentFist",
						Duration = impactHoldTime,
						Blocked = blocked,
						Critical = sprintBF,
					})

					if targetHumanoid and targetRoot then
						local knockDir = if cast.IsAirborne
							then Vector3.new(dashDir.X, math.max(0.08, dashDir.Y), dashDir.Z).Unit
							else Vector3.new(dashDir.X, 0, dashDir.Z).Unit

						if blocked then
							local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, firstDamage, false)
							ctx.CombatUtils.NotifyDefenseCloneHit(hitTarget, echoDelay + 0.16)
							ctx.ApplyPush(targetRoot, knockDir, 18, 0, 0.12)
							vfxRemote:FireAllClients("BlockedHit", {
								Attacker = character,
								Target = hitTarget,
								Damage = blockedDmg,
							})
						else
							ctx.CombatUtils.NotifyDefenseCloneHit(hitTarget, echoDelay + 0.16)
							local appliedFirst = if sprintBF then (firstDamage * 2) else firstDamage
							local actId = cast.ActivationId
							targetHumanoid:TakeDamage(appliedFirst)
							ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "DivergentFist", actId)
							ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 0.78)
							ctx.ApplyPush(targetRoot, knockDir, if sprintBF then 24 else 16, 0, 0.12)

							if sprintBF then
								vfxRemote:FireAllClients("BlackFlashHit", {
									Attacker = character,
									Target = hitTarget,
									Damage = appliedFirst,
									Critical = true,
								})
							else
								vfxRemote:FireAllClients("SkillHit", {
									Attacker = character,
									Target = hitTarget,
									SkillId = "DivergentFist",
									Damage = appliedFirst,
									Heavy = false,
								})
								-- Modo normal: arma detecção anti-spam e depois abre janela curta em milissegundos (desativado ao copiar pelo Sharingan)
								if not fromSprint and not noCursed and typeof(player) == "Instance" and player:IsA("Player") then
									vfxRemote:FireClient(player, "BlackFlashArm", {
										Character = character,
										Duration = armLeadDelay,
									})
									task.delay(armLeadDelay, function()
										if not cast.TimingFailed and character.Parent then
											cast.TimingWindowOpen = true
											vfxRemote:FireClient(player, "BlackFlashWindow", {
												Character = character,
												Duration = timingWindowDur,
											})
											task.delay(timingWindowDur, function()
												cast.TimingWindowOpen = false
											end)
										end
									end)
								end
							end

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

								local timingBF = (not noCursed) and (not fromSprint) and (cast.TimingHit == true)
								if ctx.CombatUtils.IsBlockingAttack(finalRoot or approachOrigin, hitTarget, currentTargetRoot) then
									local bDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, echoDamage, false)
									ctx.ApplyPush(currentTargetRoot, knockDir, 14, 0, 0.10)
									vfxRemote:FireAllClients("BlockedHit", {
										Attacker = character,
										Target = hitTarget,
										Damage = bDmg,
									})
									return
								end

								-- Se acertou o timing no modo normal: dano total do Punho Divergente dobra (24 -> 48; 14 + 34 = 48)
								local finalEchoDmg = if timingBF
									then (firstDamage + echoDamage * 2)
									elseif sprintBF then (echoDamage * 2)
									else echoDamage

								targetHumanoid:TakeDamage(finalEchoDmg)
								ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "DivergentFist", actId)
								ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, if (timingBF or sprintBF) then 1.25 else 1.0)
								ctx.ApplyPush(currentTargetRoot, knockDir, if (timingBF or sprintBF) then 104 else 84, 22, 0.30)
								if timingBF or sprintBF then
									vfxRemote:FireAllClients("BlackFlashHit", {
										Attacker = character,
										Target = hitTarget,
										Damage = finalEchoDmg,
										Critical = true,
									})
								elseif noCursed then
									vfxRemote:FireAllClients("SkillHit", {
										Attacker = character,
										Target = hitTarget,
										SkillId = "DivergentFist",
										Damage = finalEchoDmg,
										Heavy = true,
									})
								else
									vfxRemote:FireAllClients("DivergentEcho", {
										Attacker = character,
										Target = hitTarget,
										Damage = finalEchoDmg,
									})
								end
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
			end,
		})
	end)
end

-- 2: Chute Manji (Normal: chute giratório ascendente; Durante Corrida [4]: Voadora frontal com os dois pés + 10% Fulgor Negro)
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

	local fromSprint = character:GetAttribute("YujiSprinting") == true
	if fromSprint then
		character:SetAttribute("YujiSprinting", false)
	end

	if fromSprint then
		-- Voadora Manji: tira os dois pés do chão voando para frente com efeitos azuis e 10% Fulgor Negro (2x dano)
		local totalDuration = 0.88
		local windupTime = 0.12
		local flyTime = 0.38
		local recoveryTime = 0.22

		local cast = ctx.BeginCast(player, character, "ManjiDropkick", slotIndex, skill.Cooldown, totalDuration, initialAimDir)
		ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

		vfxRemote:FireAllClients("SkillCast", {
			Character = character,
			SkillId = "ManjiDropkick",
			Duration = totalDuration,
			Windup = windupTime,
		})

		task.spawn(function()
			task.wait(windupTime)
			if not ctx.IsCastAlive(player, character, cast) then
				ctx.CleanupCast(player, character, cast)
				return
			end

			ctx.RunPathDashSkill({
				Player = player,
				Character = character,
				Cast = cast,
				VfxRemote = vfxRemote,
				SkillId = "ManjiDropkick",
				DashSpeed = 72,
				DashTime = flyTime,
				InitialBurstSpeed = 24,
				Width = 5.4,
				Height = 6.2,
				BackPad = 1.5,
				EndPad = 3.2,
				DebugColor = Color3.fromRGB(70, 210, 255),
				BVName = "ManjiDropkickBV",
				StopOnHit = true,
				OnFinish = function(hitTarget, approachOrigin, dashDir)
					if hitTarget then
						local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
						local targetRoot = getRoot(hitTarget)
						if targetHumanoid and targetRoot and not ctx.CombatUtils.TryTriggerSuperSpeedDodge(approachOrigin, hitTarget, vfxRemote, false) then
							local noCursed = character:GetAttribute("SharinganCopyNoCursed") == true
							local isBF = (not noCursed) and (math.random() < 0.10)
							local finalDmg = if isBF then (skill.Damage * 2) else skill.Damage
							if ctx.CombatUtils.IsBlockingAttack(approachOrigin, hitTarget, targetRoot) then
								targetRoot.AssemblyLinearVelocity = Vector3.zero
								local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, finalDmg, true)
								ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.5, true)
								ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "ManjiDropkick", cast.ActivationId)
								vfxRemote:FireAllClients("GuardBreak", {
									Attacker = character,
									Target = hitTarget,
									Damage = blockedDmg,
									Duration = 1.5,
								})
							else
								targetHumanoid:TakeDamage(finalDmg)
								ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "ManjiDropkick", cast.ActivationId)
								ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.15, true)
								local launchDir = (Vector3.new(dashDir.X, 0, dashDir.Z).Unit * 0.8 + Vector3.new(0, 0.52, 0)).Unit
								ctx.ApplyPush(targetRoot, launchDir, if isBF then 92 else 74, 22, 0.26)
								if isBF then
									vfxRemote:FireAllClients("BlackFlashHit", {
										Attacker = character,
										Target = hitTarget,
										Damage = finalDmg,
										Critical = true,
									})
								else
									vfxRemote:FireAllClients("SkillHit", {
										Attacker = character,
										Target = hitTarget,
										SkillId = "ManjiKick",
										Damage = finalDmg,
										Heavy = true,
									})
								end
							end
						end
					end

					ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
					task.delay(recoveryTime, function()
						ctx.CleanupCast(player, character, cast)
					end)
				end,
			})
		end)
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

		local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(strikeRoot.Position, ctx.CollectModelsInOrientedBox(character, boxCF, boxSize))
		for _, target in hits do
			local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
			local targetRoot = getRoot(target)
			if not targetHumanoid or not targetRoot then
				continue
			end
			if ctx.CombatUtils.TryTriggerSuperSpeedDodge(strikeRoot, target, vfxRemote, false) then
				continue
			end

			if ctx.CombatUtils.IsBlockingAttack(strikeRoot, target, targetRoot) then
				targetRoot.AssemblyLinearVelocity = Vector3.zero
				local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, skill.Damage, true)
				ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 1.5, true)
				ctx.ProgressionService.RegisterSkillHit(character, target, "ManjiKick", cast.ActivationId)
				vfxRemote:FireAllClients("GuardBreak", {
					Attacker = character,
					Target = target,
					Damage = blockedDmg,
					Duration = 1.5,
				})
				continue
			end

			targetHumanoid:TakeDamage(skill.Damage)
			ctx.ProgressionService.RegisterSkillHit(character, target, "ManjiKick", cast.ActivationId)
			if targetHumanoid.Health > 0 then
				targetRoot.AssemblyLinearVelocity = Vector3.zero
				ctx.CombatUtils.SlamAndPinTarget(character, target, targetRoot, vfxRemote, {
					PinDuration = 1.60,
					PeelDuration = 0.35,
					BonusImpactDamage = 0,
				})
			end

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

-- 3: Investida Brutal (3 socos fluidos conectados no alvo; 10% chance de Fulgor Negro por golpe; rotação travada no ShiftLock)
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
	character:SetAttribute("RotationLocked", true)
	local castHum = character:FindFirstChildOfClass("Humanoid")
	if castHum then
		castHum.AutoRotate = false
	end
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
			local found = ctx.FindValidEnemyFromParts(parts, character)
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

		if hitTarget and ctx.CombatUtils.TryTriggerSuperSpeedDodge(currentRoot, hitTarget, vfxRemote, false, true) then
			hitTarget = nil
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

		-- Sequência fluida de 3 socos com corpo travado contra ShiftLock
		character:SetAttribute("SkillFreeAim", false)
		character:SetAttribute("RotationLocked", true)
		character:SetAttribute("GrabLocked", true)
		hitTarget:SetAttribute("GrabLocked", true)
		ctx.ProgressionService.TagHit(character, hitTarget)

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
				character:SetAttribute("RotationLocked", false)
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
			if hitTarget and hitTarget.Parent then
				ctx.CombatUtils.RestoreUprightRoot(hitTarget)
			end
		end

		local function applyRushPunch(baseDmg: number, isFinisherPunch: boolean)
			if not targetHumanoid.Parent or targetHumanoid.Health <= 0 then
				return
			end
			local noCursed = character:GetAttribute("SharinganCopyNoCursed") == true
			local isBF = (not noCursed) and (math.random() < 0.10)
			local dmg = if isBF then (baseDmg * 2) else baseDmg
			if not isFinisherPunch then
				targetHumanoid:TakeDamage(math.min(dmg, math.max(0, targetHumanoid.Health - 1)))
			else
				targetHumanoid:TakeDamage(dmg)
			end
			ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "CursedRush", cast.ActivationId)
			if isBF then
				vfxRemote:FireAllClients("BlackFlashHit", {
					Attacker = character,
					Target = hitTarget,
					Damage = dmg,
					Critical = true,
				})
			else
				vfxRemote:FireAllClients("SkillHit", {
					Attacker = character,
					Target = hitTarget,
					SkillId = "CursedRush",
					Damage = dmg,
					Heavy = isFinisherPunch,
				})
			end
		end

		local grabStart = os.clock()
		local punch1Done = false
		local punch2Done = false
		local punch3Done = false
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

			-- Golpe 1 (t = 0.34s), Golpe 2 (t = 0.72s), Golpe 3 finisher (t = finisherTime = 1.24s)
			if not punch1Done and elapsed >= 0.34 then
				punch1Done = true
				applyRushPunch(8, false)
			end

			if not punch2Done and elapsed >= 0.72 then
				punch2Done = true
				applyRushPunch(8, false)
			end

			if not punch3Done then
				if elapsed >= finisherTime then
					punch3Done = true
					local peakCF = ctx.GrabPaths.GetCursedRushVictimCFrame(originCF, finisherTime, victimStartCF)
					if targetRoot.Parent then
						targetRoot.CFrame = peakCF
						targetRoot.AssemblyLinearVelocity = Vector3.zero
					end
					unlockVictim()

					if targetHumanoid.Parent and targetHumanoid.Health > 0 then
						applyRushPunch(18, true)
						if targetRoot.Parent and targetHumanoid.Health > 0 then
							targetRoot.AssemblyLinearVelocity = Vector3.zero
							ctx.CombatUtils.SlamAndPinTarget(character, hitTarget, targetRoot, vfxRemote, {
								PinDuration = 1.65,
								PeelDuration = 0.35,
								BonusImpactDamage = 0,
							})
						end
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

-- 4: Arrancada Amaldiçoada (+50% velocidade e corrida automática para frente sem segurar W)
function YujiSkills.ExecuteCursedSprint(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	_initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	if not root then
		return
	end

	local duration = 4.2
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)
	character:SetAttribute("YujiSprinting", true)

	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum and ctx.StateManager.GetState(character) == ctx.Constants.States.Idle then
		hum.WalkSpeed = ctx.Constants.Movement.SprintSpeed * 2.0
	end

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "CursedSprint",
		Duration = duration,
		Windup = 0.05,
	})

	task.spawn(function()
		local startClock = os.clock()
		while character.Parent and character:GetAttribute("YujiSprinting") == true and (os.clock() - startClock) < duration do
			local st = ctx.StateManager.GetState(character)
			if st == ctx.Constants.States.Stunned or st == ctx.Constants.States.Ragdolled then
				break
			end
			task.wait(0.05)
		end

		if character.Parent and character:GetAttribute("YujiSprinting") == true then
			character:SetAttribute("YujiSprinting", false)
		end
	end)
end

return YujiSkills
