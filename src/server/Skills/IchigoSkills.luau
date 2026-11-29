--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local IchigoSkills = {}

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

-- 1: Passo Relâmpago (Shunpo + corte de Zangetsu)
function IchigoSkills.ExecuteShunpoStrike(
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

	local windupTime = 0.08
	local dashTime = 0.14
	local recoveryTime = 0.18
	local cast = ctx.BeginCast(player, character, "ShunpoStrike", slotIndex, skill.Cooldown, windupTime + dashTime + recoveryTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "ShunpoStrike",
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

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local vanishPos = curRoot.Position
		vfxRemote:FireAllClients("ShunpoBlink", {
			Character = character,
			VanishPos = vanishPos,
			AimDir = aimDir,
			VanishDuration = dashTime,
		})

		local bv = Instance.new("BodyVelocity")
		bv.Name = "ShunpoBV"
		bv.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		bv.Velocity = aimDir * 175
		bv.Parent = curRoot

		vfxRemote:FireAllClients("SkillDashStart", {
			Character = character,
			SkillId = "ShunpoStrike",
			Duration = dashTime,
		})

		local hitAlready: { [Model]: boolean } = {}
		local firstTarget: Model? = nil
		local boxSize = Vector3.new(8.6, 7.0, 9.2)
		local startDash = os.clock()

		while (os.clock() - startDash) < dashTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local latestRoot = getRoot(character)
			if not latestRoot then
				break
			end
			local boxCF = ctx.SafeLookAt(latestRoot.Position + aimDir * 2.4, latestRoot.Position + aimDir * 10)
			ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(65, 195, 255), 0.04)

			local hits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
			for _, target in hits do
				if hitAlready[target] then
					continue
				end
				hitAlready[target] = true
				local hum = target:FindFirstChildOfClass("Humanoid")
				local tRoot = getRoot(target)
				if hum and hum.Health > 0 and tRoot and not target:GetAttribute("GrabLocked") then
					firstTarget = firstTarget or target
					if ctx.CombatUtils.IsBlockingAttack(latestRoot, target, tRoot) then
						local bDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, skill.Damage, false)
						vfxRemote:FireAllClients("BlockedHit", {
							Attacker = character,
							Target = target,
							Damage = bDmg,
							Style = "Slash",
						})
					else
						hum:TakeDamage(skill.Damage)
						ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 0.72)
						ctx.ApplyPush(tRoot, safeFlatDir(aimDir), 24, 6, 0.12)
						vfxRemote:FireAllClients("SkillHit", {
							Attacker = character,
							Target = target,
							SkillId = "ShunpoStrike",
							Damage = skill.Damage,
							Heavy = false,
						})
					end
				end
			end
			task.wait(0.02)
		end

		if bv.Parent then
			bv:Destroy()
		end
		local endRoot = getRoot(character)
		if endRoot then
			endRoot.AssemblyLinearVelocity = Vector3.zero
			if cast.IsAirborne then
				ctx.ReattachAirHold(character, endRoot, cast)
			end
		end

		if firstTarget then
			vfxRemote:FireAllClients("SkillImpact", {
				Attacker = character,
				Target = firstTarget,
				SkillId = "ShunpoStrike",
				Duration = 0.22,
				Blocked = false,
			})
		end

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 2: Getsuga Tensho (crescente colossal de Reiatsu que quebra defesas)
function IchigoSkills.ExecuteGetsugaTensho(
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
	local recoveryTime = 0.22
	local cast = ctx.BeginCast(player, character, "GetsugaTensho", slotIndex, skill.Cooldown, windupTime + recoveryTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "GetsugaTensho",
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
		local startPos = curRoot.Position + aimDir * 2.4 + Vector3.new(0, 0.4, 0)
		local travelDistance = 54
		local travelDuration = 0.46
		local boxSize = Vector3.new(9.6, 8.2, 6.4)
		local skin = character:GetAttribute("SkinId")
		local bankaiColors = (skin == "Bankai" or skin == "HollowMask")

		vfxRemote:FireAllClients("GetsugaWave", {
			Attacker = character,
			StartPos = startPos,
			AimDir = aimDir,
			Distance = travelDistance,
			Duration = travelDuration,
			Bankai = bankaiColors,
		})

		local hitAlready: { [Model]: boolean } = {}
		local projStart = os.clock()

		task.spawn(function()
			while (os.clock() - projStart) < travelDuration do
				local p = math.clamp((os.clock() - projStart) / travelDuration, 0, 1)
				local curPos = startPos + aimDir * (travelDistance * p)
				local boxCF = ctx.SafeLookAt(curPos, curPos + aimDir)
				local blockOrigin = CFrame.new(curPos - aimDir * 6.0)
				ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(65, 195, 255), 0.05)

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
							ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 0.95)
							ctx.ApplyPush(tRoot, safeFlatDir(aimDir), 52, 16, 0.18)
							vfxRemote:FireAllClients("SkillHit", {
								Attacker = character,
								Target = target,
								SkillId = "GetsugaTensho",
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

-- 3: Dança da Lua Cortante (4 cortes fulminantes em avanço)
function IchigoSkills.ExecuteCrescentFlurry(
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
	local flurryTime = 0.72
	local recoveryTime = 0.20
	local pulseCount = 4
	local pulseInterval = flurryTime / pulseCount
	local perDmg = 7

	local cast = ctx.BeginCast(player, character, "CrescentFlurry", slotIndex, skill.Cooldown, windupTime + flurryTime + recoveryTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "CrescentFlurry",
		Duration = windupTime + flurryTime + recoveryTime,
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

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local bv = Instance.new("BodyVelocity")
		bv.Name = "FlurryBV"
		bv.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		bv.Velocity = aimDir * 24
		bv.Parent = curRoot

		local boxSize = Vector3.new(10.5, 7.2, 10.5)
		for pulse = 1, pulseCount do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			aimDir = ctx.GetSkillAimDirection(character, cast)
			bv.Velocity = aimDir * 24
			local latestRoot = getRoot(character)
			if latestRoot then
				local boxCF = ctx.SafeLookAt(latestRoot.Position + aimDir * 3.8, latestRoot.Position + aimDir * 12)
				ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(65, 195, 255), 0.14)
				local hits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
				for _, target in hits do
					local hum = target:FindFirstChildOfClass("Humanoid")
					local tRoot = getRoot(target)
					if hum and hum.Health > 0 and tRoot and not target:GetAttribute("GrabLocked") then
						local isLast = (pulse == pulseCount)
						if ctx.CombatUtils.IsBlockingAttack(latestRoot, target, tRoot) then
							local bDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, perDmg, false)
							vfxRemote:FireAllClients("BlockedHit", {
								Attacker = character,
								Target = target,
								Damage = bDmg,
								Style = "Slash",
							})
						else
							hum:TakeDamage(perDmg)
							ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, if isLast then 0.85 else 0.42)
							ctx.ApplyPush(tRoot, safeFlatDir(aimDir), if isLast then 42 else 10, if isLast then 16 else 0, 0.14)
							vfxRemote:FireAllClients("SkillHit", {
								Attacker = character,
								Target = target,
								SkillId = "CrescentFlurry",
								Damage = perDmg,
								Heavy = isLast,
							})
						end
					end
				end
			end
			if pulse < pulseCount then
				task.wait(pulseInterval)
			end
		end

		if bv.Parent then
			bv:Destroy()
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

-- 4: Libertação Tensa Getsuga (Grab Soul Society com cortes no ar + Getsuga final)
function IchigoSkills.ExecuteTensaGetsuga(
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
	local recoveryTime = 0.24
	local cast = ctx.BeginCast(player, character, "TensaGetsuga", slotIndex, skill.Cooldown, windupTime + recoveryTime + 0.1, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "TensaGetsuga",
		Duration = windupTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		ctx.ReleaseAirHold(cast)
		local grabDir = ctx.GetSkillAimDirection(character, cast)
		local lungeBV = Instance.new("BodyVelocity")
		lungeBV.Name = "TensaLungeBV"
		lungeBV.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		lungeBV.Velocity = grabDir * 44
		lungeBV.Parent = root

		local hitboxPart = ctx.CreateAttachedHitbox(character, root, CFrame.new(0, 0, -3.5), Vector3.new(7.4, 6.8, 8.2), "Block", Color3.fromRGB(65, 195, 255), windupTime, "TensaGetsuga", vfxRemote)
		local hitTarget: Model? = nil
		local t0 = os.clock()
		while (os.clock() - t0) < windupTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			grabDir = ctx.GetSkillAimDirection(character, cast)
			lungeBV.Velocity = grabDir * 44
			local parts = Workspace:GetPartsInPart(hitboxPart, ctx.ExcludeAttacker(character))
			local found = ctx.FindValidEnemyFromParts(parts)
			if found then
				hitTarget = found
				break
			end
			task.wait(0.02)
		end

		hitboxPart:Destroy()
		ctx.ClearAttachedHitbox(vfxRemote, root, "TensaGetsuga")
		if lungeBV.Parent then
			lungeBV:Destroy()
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
			vfxRemote:FireAllClients("SkillStop", { Character = character, SkillId = "TensaGetsuga", Recovery = recoveryTime })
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
		local finisherTime = ctx.GrabPaths.TensaGetsugaFinisherTime
		local totalDur = ctx.GrabPaths.TensaGetsugaTotalDuration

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
			SkillId = "TensaGetsuga",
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

			if curRoot.Parent then
				curRoot.CFrame = originCF
				curRoot.AssemblyLinearVelocity = Vector3.zero
			end

			local beats = {
				{ T = 0.24, Dmg = 7, Heavy = false },
				{ T = 0.56, Dmg = 7, Heavy = false },
				{ T = 0.88, Dmg = 7, Heavy = false },
				{ T = 1.48, Dmg = skill.Damage - 21, Heavy = true },
			}
			for i, b in beats do
				if not hitMask[i] and elapsed >= b.T then
					hitMask[i] = true
					if targetHumanoid.Parent and targetHumanoid.Health > 0 then
						if not b.Heavy and targetHumanoid.Health > 1 then
							targetHumanoid:TakeDamage(math.min(b.Dmg, targetHumanoid.Health - 1))
						elseif b.Heavy then
							targetHumanoid:TakeDamage(b.Dmg)
						end
					end
					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "TensaGetsuga",
						Damage = b.Dmg,
						Heavy = b.Heavy,
					})
				end
			end

			if elapsed < finisherTime and targetRoot.Parent then
				targetRoot.CFrame = ctx.GrabPaths.GetTensaGetsugaVictimCFrame(originCF, elapsed, victimStartCF)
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

return IchigoSkills
