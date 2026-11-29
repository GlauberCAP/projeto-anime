--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AstaSkills = {}

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- 1: Furacão Negro (ciclone de golpes giratórios em avanço com a Danma)
function AstaSkills.ExecuteBlackHurricane(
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
	local spinTime = 0.96
	local recoveryTime = 0.22
	local totalDur = windupTime + spinTime + recoveryTime
	local pulseInterval = 0.24
	local pulseCount = 4
	local perPulseDmg = 6

	local cast = ctx.BeginCast(player, character, "BlackHurricane", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "BlackHurricane",
		Duration = totalDur,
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

		local moveDir = ctx.GetSkillAimDirection(character, cast)
		local spinBV = Instance.new("BodyVelocity")
		spinBV.Name = "BlackHurricaneBV"
		spinBV.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		spinBV.Velocity = moveDir * 32
		spinBV.Parent = currentRoot

		local cycloneRadius = 8.8
		local hitboxSize = Vector3.new(cycloneRadius * 2, 7.6, cycloneRadius * 2)
		local hitboxPart = ctx.CreateAttachedHitbox(character, currentRoot, CFrame.new(0, 0.2, 0), hitboxSize, "Block", Color3.fromRGB(220, 38, 62), spinTime, "BlackHurricane", vfxRemote)
		local exclude = ctx.ExcludeAttacker(character)

		for pulse = 1, pulseCount do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end

			moveDir = ctx.GetSkillAimDirection(character, cast)
			spinBV.Velocity = moveDir * 32

			local latestRoot = getRoot(character)
			if latestRoot then
				local boxCF = CFrame.new(latestRoot.Position + Vector3.new(0, 0.2, 0))
				local parts = Workspace:GetPartBoundsInBox(boxCF, hitboxSize, exclude)
				local seen: { [Model]: boolean } = {}
				for _, part in parts do
					local model = part:FindFirstAncestorOfClass("Model")
					if model and not seen[model] then
						local hum = model:FindFirstChildOfClass("Humanoid")
						local tRoot = getRoot(model)
						if hum and hum.Health > 0 and tRoot and not model:GetAttribute("GrabLocked") then
							local delta = tRoot.Position - latestRoot.Position
							local away = Vector3.new(delta.X, 0, delta.Z)
							-- Filtro cilíndrico para acompanhar exatamente o giro da espada na horizontal
							if away.Magnitude > (cycloneRadius + 1.5) or math.abs(delta.Y) > 5.4 then
								continue
							end
							seen[model] = true
							local isFinalPulse = (pulse == pulseCount)
							local blocked = ctx.CombatUtils.IsBlockingAttack(latestRoot, model, tRoot)

							local pushDir = if away.Magnitude > 0.05 then away.Unit else latestRoot.CFrame.LookVector

							if blocked then
								local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, perPulseDmg, false)
								if isFinalPulse then
									ctx.ApplyPush(tRoot, pushDir, 18, 0, 0.12)
								end
								vfxRemote:FireAllClients("BlockedHit", {
									Attacker = character,
									Target = model,
									Damage = blockedDmg,
								})
							else
								hum:TakeDamage(perPulseDmg)
								ctx.StateManager.SetState(model, ctx.Constants.States.Stunned, if isFinalPulse then 0.85 else 0.45)
								if isFinalPulse then
									ctx.ApplyPush(tRoot, pushDir, 46, 16, 0.18)
								else
									-- Puxa levemente para dentro do ciclone nos 3 primeiros cortes
									local pullDir = -pushDir
									ctx.ApplyPush(tRoot, pullDir, 14, 0, 0.10)
								end
								vfxRemote:FireAllClients("SkillHit", {
									Attacker = character,
									Target = model,
									SkillId = "BlackHurricane",
									Damage = perPulseDmg,
									Heavy = isFinalPulse,
								})
							end
						end
					end
				end
			end

			if pulse < pulseCount then
				task.wait(pulseInterval)
			end
		end

		if hitboxPart.Parent then
			hitboxPart:Destroy()
		end
		if currentRoot.Parent then
			ctx.ClearAttachedHitbox(vfxRemote, currentRoot, "BlackHurricane")
		end
		if spinBV.Parent then
			spinBV:Destroy()
		end

		local endRoot = getRoot(character)
		if endRoot then
			endRoot.AssemblyLinearVelocity = Vector3.zero
			if cast.IsAirborne then
				ctx.ReattachAirHold(character, endRoot, cast)
			end
		end

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 2: Corte de Antimagia (onda crescente à distância que quebra defesas)
function AstaSkills.ExecuteBlackSlash(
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
	local recoveryTime = 0.24
	local cast = ctx.BeginCast(player, character, "BlackSlash", slotIndex, skill.Cooldown, windupTime + recoveryTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "BlackSlash",
		Duration = windupTime + recoveryTime,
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

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local startPos = currentRoot.Position + aimDir * 2.2 + Vector3.new(0, 0.35, 0)
		local travelDistance = 52
		local travelDuration = 0.48
		local boxSize = Vector3.new(10.0, 6.4, 6.2)

		vfxRemote:FireAllClients("AntiMagicSlashWave", {
			Attacker = character,
			StartPos = startPos,
			AimDir = aimDir,
			Distance = travelDistance,
			Duration = travelDuration,
		})

		-- Varredura contínua da onda de Antimagia no servidor
		local hitAlready: { [Model]: boolean } = {}
		local projStart = os.clock()

		task.spawn(function()
			while (os.clock() - projStart) < travelDuration do
				local elapsed = os.clock() - projStart
				local p = math.clamp(elapsed / travelDuration, 0, 1)
				local curPos = startPos + aimDir * (travelDistance * p)
				local boxCF = ctx.SafeLookAt(curPos, curPos + aimDir)
				local blockOrigin = CFrame.new(curPos - aimDir * 6.0)

				ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(220, 38, 62), 0.05)

				local targets = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
				for _, target in targets do
					if hitAlready[target] then
						continue
					end
					hitAlready[target] = true

					local hum = target:FindFirstChildOfClass("Humanoid")
					local tRoot = getRoot(target)
					if hum and hum.Health > 0 and tRoot and not target:GetAttribute("GrabLocked") then
						local blocked = ctx.CombatUtils.IsBlockingAttack(blockOrigin, target, tRoot)
						local pushDir = Vector3.new(aimDir.X, 0, aimDir.Z)
						if pushDir.Magnitude < 0.05 then
							pushDir = Vector3.new(0, 0, -1)
						else
							pushDir = pushDir.Unit
						end

						if blocked then
							local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, skill.Damage, true)
							tRoot.AssemblyLinearVelocity = Vector3.zero
							ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 1.5)
							vfxRemote:FireAllClients("GuardBreak", {
								Attacker = character,
								Target = target,
								Damage = blockedDmg,
								Duration = 1.5,
							})
						else
							hum:TakeDamage(skill.Damage)
							ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 0.9)
							ctx.ApplyPush(tRoot, pushDir, 46, 14, 0.18)
							vfxRemote:FireAllClients("SkillHit", {
								Attacker = character,
								Target = target,
								SkillId = "BlackSlash",
								Damage = skill.Damage,
								Heavy = true,
							})
						end
					end
				end

				task.wait(0.02)
			end
		end)

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 3: Meteoro Negro (voo explosivo em alta velocidade perfurando o alvo)
function AstaSkills.ExecuteBlackMeteorite(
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
	local dashTime = 0.44
	local impactHoldTime = 0.28
	local recoveryTime = 0.20

	local cast = ctx.BeginCast(player, character, "BlackMeteorite", slotIndex, skill.Cooldown, windupTime + dashTime + impactHoldTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "BlackMeteorite",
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
		dashBV.Name = "BlackMeteoriteBV"
		dashBV.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		dashBV.Velocity = dashDir * 82
		dashBV.Parent = currentRoot

		local hitboxSize = Vector3.new(7.4, 7.4, 8.4)
		local hitboxPart = ctx.CreateAttachedHitbox(character, currentRoot, CFrame.new(0, 0.2, -3.4), hitboxSize, "Ball", Color3.fromRGB(220, 38, 62), dashTime, "BlackMeteorite", vfxRemote)

		vfxRemote:FireAllClients("SkillDashStart", {
			Character = character,
			SkillId = "BlackMeteorite",
			Duration = dashTime,
		})

		local dashStart = os.clock()
		local hitTarget: Model? = nil
		while (os.clock() - dashStart) < dashTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			dashDir = ctx.GetSkillAimDirection(character, cast)
			dashBV.Velocity = dashDir * 82
			local found = ctx.QueryMeleeDashHit(character, hitboxPart)
			if found then
				hitTarget = found
				break
			end
			task.wait(0.02)
		end

		hitboxPart:Destroy()
		ctx.ClearAttachedHitbox(vfxRemote, currentRoot, "BlackMeteorite")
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
				SkillId = "BlackMeteorite",
				Duration = impactHoldTime,
				Blocked = blocked,
			})

			if targetHumanoid and targetRoot then
				local knockDir = if cast.IsAirborne
					then Vector3.new(dashDir.X, math.max(0.08, dashDir.Y), dashDir.Z).Unit
					else Vector3.new(dashDir.X, 0, dashDir.Z).Unit

				if blocked then
					local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, skill.Damage, false)
					ctx.ApplyPush(targetRoot, knockDir, 18, 0, 0.12)
					vfxRemote:FireAllClients("BlockedHit", {
						Attacker = character,
						Target = hitTarget,
						Damage = blockedDmg,
					})
				else
					targetHumanoid:TakeDamage(skill.Damage)
					ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.05)
					ctx.ApplyPush(targetRoot, knockDir, 50, 16, 0.2)
					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "BlackMeteorite",
						Damage = skill.Damage,
						Heavy = true,
					})
				end
			end

			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, impactHoldTime)
			task.delay(impactHoldTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
		else
			vfxRemote:FireAllClients("SkillStop", {
				Character = character,
				SkillId = "BlackMeteorite",
				Recovery = recoveryTime,
			})
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
		end
	end)
end

-- 4: Divisor Negro (Grab cinematográfico: corte ascendente + lâmina colossal vertical, ignora/quebra defesa)
function AstaSkills.ExecuteBlackDivider(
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
	local recoveryTime = 0.24
	local cast = ctx.BeginCast(player, character, "BlackDivider", slotIndex, skill.Cooldown, windupTime + recoveryTime + 0.1, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "BlackDivider",
		Duration = windupTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		ctx.ReleaseAirHold(cast)

		local grabDir = ctx.GetSkillAimDirection(character, cast)
		local lungeBV = Instance.new("BodyVelocity")
		lungeBV.Name = "BlackDividerLungeBV"
		lungeBV.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		lungeBV.Velocity = grabDir * 40
		lungeBV.Parent = root

		local hitboxPart = ctx.CreateAttachedHitbox(character, root, CFrame.new(0, 0, -3.6), Vector3.new(7.2, 6.8, 8.2), "Block", Color3.fromRGB(220, 38, 62), windupTime, "BlackDivider", vfxRemote)

		local hitTarget: Model? = nil
		local startWait = os.clock()
		while (os.clock() - startWait) < windupTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			grabDir = ctx.GetSkillAimDirection(character, cast)
			lungeBV.Velocity = grabDir * 40
			local parts = Workspace:GetPartsInPart(hitboxPart, ctx.ExcludeAttacker(character))
			local found = ctx.FindValidEnemyFromParts(parts)
			if found then
				hitTarget = found
				break
			end
			task.wait(0.02)
		end

		hitboxPart:Destroy()
		ctx.ClearAttachedHitbox(vfxRemote, root, "BlackDivider")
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
				SkillId = "BlackDivider",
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

		-- Se o alvo estava bloqueando, o Divisor Negro estilhaça a guarda e ainda executa o corte final
		local wasBlocking = ctx.CombatUtils.IsBlockingAttack(currentRoot, hitTarget, targetRoot)
		if wasBlocking then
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
		local finisherTime = ctx.GrabPaths.BlackDividerFinisherTime
		local totalDur = ctx.GrabPaths.BlackDividerTotalDuration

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
		ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, finisherTime + 1.1)

		vfxRemote:FireAllClients("GrabCutscene", {
			Attacker = character,
			Target = hitTarget,
			SkillId = "BlackDivider",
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
		local launchHitDone = false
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

			if not launchHitDone and elapsed >= 0.24 then
				launchHitDone = true
				local launchDmg = 10
				if targetHumanoid.Parent and targetHumanoid.Health > 1 then
					targetHumanoid:TakeDamage(math.min(launchDmg, targetHumanoid.Health - 1))
				end
				vfxRemote:FireAllClients("SkillHit", {
					Attacker = character,
					Target = hitTarget,
					SkillId = "BlackDivider",
					Damage = launchDmg,
					Heavy = false,
				})
			end

			if not slamDone and elapsed >= 1.26 then
				slamDone = true
				local slamDmg = skill.Damage - 10
				if targetHumanoid.Parent and targetHumanoid.Health > 0 then
					targetHumanoid:TakeDamage(slamDmg)
				end
				vfxRemote:FireAllClients("SkillHit", {
					Attacker = character,
					Target = hitTarget,
					SkillId = "BlackDivider",
					Damage = slamDmg,
					Heavy = true,
				})
			end

			if elapsed < finisherTime and targetRoot.Parent then
				targetRoot.CFrame = ctx.GrabPaths.GetBlackDividerVictimCFrame(originCF, elapsed, victimStartCF)
				targetRoot.AssemblyLinearVelocity = Vector3.zero
			end

			if elapsed >= finisherTime and not finished then
				finished = true
				if hbConn then
					hbConn:Disconnect()
					hbConn = nil
				end

				unlockVictim()
				if targetRoot.Parent then
					local throwVel = flatForward * 50 + Vector3.new(0, 20, 0)
					local bv = Instance.new("BodyVelocity")
					bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
					bv.Velocity = throwVel
					bv.Parent = targetRoot
					Debris:AddItem(bv, 0.22)
				end

				task.delay(math.max(0.05, totalDur - finisherTime), function()
					unlockAttacker()
					ctx.CleanupCast(player, character, cast)
				end)
			end
		end)
	end)
end

return AstaSkills
