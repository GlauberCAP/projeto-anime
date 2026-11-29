--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GokuSkills = {}

local kaiokenTokens: { [Model]: number } = {}
local superSpeedTokens: { [Model]: number } = {}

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

local function findNearestAimEnemy(character: Model, originPos: Vector3, aimDir: Vector3, maxDist: number): Model?
	local best: Model? = nil
	local bestScore = math.huge
	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)

	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child ~= character and not child:GetAttribute("GrabLocked") and not child:GetAttribute("IsShadowClone") then
			local tHum = child:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(child)
			if tHum and tHum.Health > 0 and tRoot then
				local delta = tRoot.Position - originPos
				local fwd = delta:Dot(dir)
				if fwd >= 0 and delta.Magnitude <= maxDist then
					local perp = (delta - dir * fwd).Magnitude
					local score = perp * 2.4 + delta.Magnitude * 0.25
					if perp <= 18 and score < bestScore then
						bestScore = score
						best = child
					end
				end
			end
		end
	end
	return best
end

-- Ativa a Forma Kaioken (10s): cor avermelhada, aura ardente, 2x de dano em todas as skills/M1,
-- perda contínua de vida e 3s de exaustão imóvel ao terminar.
local function activateKaiokenForm(ctx: any, character: Model, vfxRemote: RemoteEvent)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not character.Parent or not hum or hum.Health <= 0 then
		return
	end

	local nextTok = (kaiokenTokens[character] or 0) + 1
	kaiokenTokens[character] = nextTok

	local kaiokenDur = 10.0
	character:SetAttribute("GokuKaioken", true)
	character:SetAttribute("DamageMultiplier", 2)

	vfxRemote:FireAllClients("GokuKaiokenStart", {
		Character = character,
		Duration = kaiokenDur,
	})

	task.spawn(function()
		local startClock = os.clock()
		local tickInterval = 0.25
		local drainPerTick = 0.55 -- 2.2 HP/seg (~22 HP total em 10s, deixando ao menos 1 HP)

		while character.Parent and kaiokenTokens[character] == nextTok and hum.Health > 0 and (os.clock() - startClock) < kaiokenDur do
			task.wait(tickInterval)
			if not character.Parent or kaiokenTokens[character] ~= nextTok or hum.Health <= 0 then
				return
			end
			if hum.Health > 1 then
				hum:TakeDamage(math.min(drainPerTick, hum.Health - 1))
			end
		end

		if kaiokenTokens[character] ~= nextTok then
			return
		end

		if character.Parent then
			character:SetAttribute("GokuKaioken", false)
			character:SetAttribute("DamageMultiplier", 1)
			vfxRemote:FireAllClients("GokuKaiokenEnd", {
				Character = character,
			})

			if hum.Health > 0 then
				local exhaustDur = 3.0
				character:SetAttribute("GokuExhausted", true)
				character:SetAttribute("RotationLocked", true)
				hum.WalkSpeed = 0
				hum.JumpPower = 0
				ctx.StateManager.SetState(character, ctx.Constants.States.Stunned, exhaustDur)
				vfxRemote:FireAllClients("SkillCast", {
					Character = character,
					SkillId = "GokuExhausted",
					Duration = exhaustDur,
					Windup = 0.12,
				})
				task.delay(exhaustDur, function()
					if character.Parent and kaiokenTokens[character] == nextTok then
						character:SetAttribute("GokuExhausted", false)
						character:SetAttribute("RotationLocked", false)
					end
				end)
			end
		end
	end)
end

-- 1: Combo Meteoro (Enxurrada contínua de socos e chutes em movimento ~3s que arrasta o inimigo junto sem grab)
function GokuSkills.ExecuteMeteorFlurry(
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
	local flurryDuration = 2.80
	local recoveryTime = 0.20
	local totalDur = windupTime + flurryDuration + recoveryTime

	local cast = ctx.BeginCast(player, character, "MeteorFlurry", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "MeteorFlurry",
		Duration = totalDur,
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
		local moveSpeed = 28
		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local flatDir = if cast.IsAirborne then aimDir else safeFlatDir(aimDir)

		local flurryBV = Instance.new("BodyVelocity")
		flurryBV.Name = "MeteorFlurryBV"
		flurryBV.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		flurryBV.Velocity = flatDir * moveSpeed
		flurryBV.Parent = curRoot
		Debris:AddItem(flurryBV, flurryDuration + 0.12)

		local totalHits = 14
		local tickInterval = flurryDuration / totalHits -- 0.20s
		local perHitDamage = skill.Damage / totalHits -- ~2.43 por hit (dobrado no Kaioken)
		local boxSize = Vector3.new(6.8, 6.8, 7.6)

		for hitIdx = 1, totalHits do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local latestRoot = getRoot(character)
			if not latestRoot then
				break
			end

			aimDir = ctx.GetSkillAimDirection(character, cast)
			flatDir = if cast.IsAirborne then aimDir else safeFlatDir(aimDir)
			flurryBV.Velocity = flatDir * moveSpeed

			local boxCF = ctx.SafeLookAt(latestRoot.Position + flatDir * 3.8 + Vector3.new(0, 0.2, 0), latestRoot.Position + flatDir * 8.0)
			ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(255, 195, 65), 0.10)

			local isFinal = (hitIdx == totalHits)
			local rawHits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
			local targets = ctx.CombatUtils.SortAndFilterDefenseBarriers(latestRoot.Position, rawHits)
			local mult = ctx.CombatUtils.GetDamageMultiplier(character)
			local appliedDmg = perHitDamage * mult

			for _, target in targets do
				local hum = target:FindFirstChildOfClass("Humanoid")
				local tRoot = getRoot(target)
				if not hum or hum.Health <= 0 or not tRoot or target:GetAttribute("GrabLocked") then
					continue
				end
				if ctx.CombatUtils.TryTriggerSuperSpeedDodge(latestRoot, target, vfxRemote, false) then
					continue
				end

				ctx.CombatUtils.NotifyDefenseCloneHit(target, if isFinal then 0.15 else (tickInterval + 0.18))
				if ctx.CombatUtils.IsBlockingAttack(latestRoot, target, tRoot) then
					local bDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, appliedDmg, false)
					ctx.ApplyPush(tRoot, flatDir, moveSpeed, 0, tickInterval + 0.02)
					vfxRemote:FireAllClients("BlockedHit", {
						Attacker = character,
						Target = target,
						Damage = bDmg,
						Style = "Punch",
					})
				else
					hum:TakeDamage(appliedDmg)
					ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, if isFinal then 0.95 else 0.34)
					if isFinal then
						ctx.ApplyPush(tRoot, flatDir, 58, 18, 0.22)
					else
						-- Empurra no exato mesmo ritmo (28 studs/s) que o Goku avança para manter o inimigo preso no combo
						ctx.ApplyPush(tRoot, flatDir, moveSpeed, 0, tickInterval + 0.03)
					end
					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = target,
						SkillId = "MeteorFlurry",
						Damage = appliedDmg,
						Heavy = isFinal,
					})
				end
			end

			if hitIdx < totalHits then
				task.wait(tickInterval)
			end
		end

		if flurryBV.Parent then
			flurryBV:Destroy()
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

-- 2: Ataque Kaioken (Voa mirando no alvo -> soco duplo pra cima -> passa por baixo e segura com uma mão -> arremessa)
-- Segurar [2] ao final da animação ativa a Forma Kaioken (10s: aura/tint vermelha, 2x dano, dreno de vida + exaustão 3s).
function GokuSkills.ExecuteKaiokenAssault(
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

	local windupTime = 0.14
	local maxFlightTime = 0.44
	local recoveryTime = 0.20

	local cast = ctx.BeginCast(player, character, "KaiokenAssault", slotIndex, skill.Cooldown, windupTime + maxFlightTime + recoveryTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	local aimDir = ctx.GetSkillAimDirection(character, cast)
	local homingTarget: Model? = if targetHint
		and targetHint.Parent
		and ctx.CombatUtils.IsHostileTarget(character, targetHint)
		and not targetHint:GetAttribute("GrabLocked")
		then targetHint
		else findNearestAimEnemy(character, root.Position, aimDir, 68)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "KaiokenAssault",
		Duration = windupTime + maxFlightTime + recoveryTime,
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
		local flySpeed = 126
		local flyBV = Instance.new("BodyVelocity")
		flyBV.Name = "KaiokenAssaultBV"
		flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
		flyBV.Velocity = aimDir * flySpeed
		flyBV.Parent = curRoot
		Debris:AddItem(flyBV, maxFlightTime + 0.12)

		vfxRemote:FireAllClients("Dash", {
			Character = character,
			Direction = "Forward",
		})

		local hitTarget: Model? = nil
		local flyStart = os.clock()
		local boxSize = Vector3.new(5.8, 6.2, 6.8)

		while (os.clock() - flyStart) < maxFlightTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local latestRoot = getRoot(character)
			if not latestRoot then
				break
			end

			local steerDir = aimDir
			if homingTarget and homingTarget.Parent then
				local hHum = homingTarget:FindFirstChildOfClass("Humanoid")
				local hRoot = getRoot(homingTarget)
				if hHum and hHum.Health > 0 and hRoot and not homingTarget:GetAttribute("GrabLocked") then
					local toTarget = hRoot.Position - latestRoot.Position
					if toTarget.Magnitude > 0.2 then
						steerDir = toTarget.Unit
					end
				end
			end

			flyBV.Velocity = steerDir * flySpeed
			latestRoot.CFrame = CFrame.lookAt(latestRoot.Position, latestRoot.Position + safeFlatDir(steerDir))

			local boxCF = CFrame.lookAt(latestRoot.Position + steerDir * 2.8, latestRoot.Position + steerDir * 6.0)
			ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(245, 35, 55), 0.05)
			local cands = ctx.CombatUtils.SortAndFilterDefenseBarriers(latestRoot.Position, ctx.CollectModelsInOrientedBox(character, boxCF, boxSize))
			for _, cand in cands do
				local cHum = cand:FindFirstChildOfClass("Humanoid")
				local cRoot = getRoot(cand)
				if cHum and cHum.Health > 0 and cRoot and not cand:GetAttribute("GrabLocked") then
					if ctx.CombatUtils.TryTriggerSuperSpeedDodge(latestRoot, cand, vfxRemote, false) then
						continue
					end
					hitTarget = cand
					aimDir = steerDir
					break
				end
			end
			if hitTarget then
				break
			end
			RunService.Heartbeat:Wait()
		end

		if flyBV.Parent then
			flyBV:Destroy()
		end

		local latestRoot = getRoot(character)
		if latestRoot then
			latestRoot.AssemblyLinearVelocity = Vector3.zero
		end

		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		if not hitTarget or not latestRoot then
			vfxRemote:FireAllClients("SkillStop", {
				Character = character,
				SkillId = "KaiokenAssault",
				Recovery = recoveryTime,
			})
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				ctx.CleanupCast(player, character, cast)
				if character.Parent and ctx.IsSlotHeld(player, slotIndex) then
					activateKaiokenForm(ctx, character, vfxRemote)
				end
			end)
			return
		end

		local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
		local targetRoot = getRoot(hitTarget)
		if not targetHumanoid or targetHumanoid.Health <= 0 or not targetRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		if ctx.CombatUtils.IsBlockingAttack(latestRoot, hitTarget, targetRoot) then
			local mult = ctx.CombatUtils.GetDamageMultiplier(character)
			local bDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, skill.Damage * mult, false)
			ctx.ApplyPush(targetRoot, safeFlatDir(aimDir), 22, 0, 0.12)
			vfxRemote:FireAllClients("BlockedHit", {
				Attacker = character,
				Target = hitTarget,
				Damage = bDmg,
				Style = "Punch",
			})
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				ctx.CleanupCast(player, character, cast)
				if character.Parent and ctx.IsSlotHeld(player, slotIndex) then
					activateKaiokenForm(ctx, character, vfxRemote)
				end
			end)
			return
		end

		-- GRAB KAIOKEN: soco duplo para cima -> desliza por baixo e segura com uma mão -> arremessa
		character:SetAttribute("SkillFreeAim", false)
		character:SetAttribute("RotationLocked", true)
		character:SetAttribute("GrabLocked", true)
		hitTarget:SetAttribute("GrabLocked", true)

		local flatFwd = safeFlatDir(aimDir)
		local originCF = CFrame.lookAt(latestRoot.Position, latestRoot.Position + flatFwd)
		local victimStartCF = targetRoot.CFrame
		local finisherTime = ctx.GrabPaths.KaiokenAssaultFinisherTime
		local totalDur = ctx.GrabPaths.KaiokenAssaultTotalDuration

		local attHum = character:FindFirstChildOfClass("Humanoid")
		local prevAttAutoRotate = if attHum then attHum.AutoRotate else true
		local prevTgtAutoRotate = targetHumanoid.AutoRotate
		if attHum then
			attHum.AutoRotate = false
		end
		targetHumanoid.AutoRotate = false

		latestRoot.AssemblyLinearVelocity = Vector3.zero
		targetRoot.AssemblyLinearVelocity = Vector3.zero
		latestRoot.Anchored = true
		targetRoot.Anchored = true
		latestRoot.CFrame = originCF

		ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, totalDur + 0.1)
		ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, finisherTime + 1.2)

		vfxRemote:FireAllClients("GrabCutscene", {
			Attacker = character,
			Target = hitTarget,
			SkillId = "KaiokenAssault",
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
			if latestRoot.Parent then
				latestRoot.Anchored = false
				latestRoot.AssemblyLinearVelocity = Vector3.zero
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
		local popHitDone = false
		local hurlDone = false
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
				end
				return
			end

			if latestRoot.Parent then
				latestRoot.CFrame = originCF
				latestRoot.AssemblyLinearVelocity = Vector3.zero
			end

			if not popHitDone and elapsed >= 0.18 then
				popHitDone = true
				local dmg1 = 8 * ctx.CombatUtils.GetDamageMultiplier(character)
				if targetHumanoid.Parent and targetHumanoid.Health > 1 then
					targetHumanoid:TakeDamage(math.min(dmg1, targetHumanoid.Health - 1))
				end
				vfxRemote:FireAllClients("SkillHit", {
					Attacker = character,
					Target = hitTarget,
					SkillId = "KaiokenAssault",
					Damage = dmg1,
					Heavy = false,
				})
			end

			if not hurlDone then
				if elapsed >= finisherTime then
					hurlDone = true
					local releaseCF = ctx.GrabPaths.GetKaiokenAssaultVictimCFrame(originCF, finisherTime, victimStartCF)
					if targetRoot.Parent then
						targetRoot.CFrame = releaseCF
						targetRoot.AssemblyLinearVelocity = Vector3.zero
					end
					unlockVictim()

					if targetHumanoid.Parent and targetHumanoid.Health > 0 then
						local dmg2 = 20 * ctx.CombatUtils.GetDamageMultiplier(character)
						targetHumanoid:TakeDamage(dmg2)
						ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.25)
						if targetRoot.Parent then
							local throwDir = (flatFwd * 0.90 + Vector3.new(0, 0.34, 0)).Unit
							ctx.ApplyPush(targetRoot, throwDir, 76, 22, 0.26)
						end
						vfxRemote:FireAllClients("SkillHit", {
							Attacker = character,
							Target = hitTarget,
							SkillId = "KaiokenAssault",
							Damage = dmg2,
							Heavy = true,
						})
					end
				elseif targetRoot.Parent then
					targetRoot.CFrame = ctx.GrabPaths.GetKaiokenAssaultVictimCFrame(originCF, elapsed, victimStartCF)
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
					if character.Parent and ctx.IsSlotHeld(player, slotIndex) then
						activateKaiokenForm(ctx, character, vfxRemote)
					end
				end
			end
		end)
	end)
end

-- 3: Kamehameha (Segurável até 3s escalando dano e tamanho da hitbox; o feixe/laser dura SEMPRE 2s)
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

	local maxCharge = 3.0
	local beamDuration = 2.0 -- Duração fixa de 2 segundos para o laser
	local recoveryTime = 0.24
	local maxTotal = maxCharge + beamDuration + recoveryTime

	local cast = ctx.BeginCast(player, character, "Kamehameha", slotIndex, skill.Cooldown, maxTotal, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "Kamehameha",
		Duration = maxTotal,
		Windup = maxCharge,
	})
	vfxRemote:FireAllClients("KamehamehaCharge", {
		Attacker = character,
		MaxHold = maxCharge,
	})

	task.spawn(function()
		local pressStart = os.clock()
		local minTapTime = 0.18
		while (os.clock() - pressStart) < maxCharge do
			local heldSec = os.clock() - pressStart
			if heldSec >= minTapTime and (cast.Released or not ctx.IsSlotHeld(player, slotIndex)) then
				break
			end
			if not ctx.IsCastAlive(player, character, cast) then
				vfxRemote:FireAllClients("KamehamehaChargeEnd", { Attacker = character })
				ctx.CleanupCast(player, character, cast)
				return
			end
			RunService.Heartbeat:Wait()
		end

		vfxRemote:FireAllClients("KamehamehaChargeEnd", { Attacker = character })

		local curRoot = getRoot(character)
		if not curRoot or not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local heldSec = math.clamp(os.clock() - pressStart, minTapTime, maxCharge)
		local chargeFrac = math.clamp((heldSec - minTapTime) / (maxCharge - minTapTime), 0, 1)

		local mult = ctx.CombatUtils.GetDamageMultiplier(character)
		local totalDamage = (16 + 32 * chargeFrac) * mult
		local beamRange = 38 + 34 * chargeFrac
		local beamWidth = 3.4 + 9.4 * chargeFrac
		local beamHeight = 3.4 + 8.6 * chargeFrac
		local scaleMult = 0.55 + 1.15 * chargeFrac

		ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, beamDuration + recoveryTime)

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local initialStart = curRoot.Position + aimDir * 2.2 + Vector3.new(0, 0.25, 0)
		vfxRemote:FireAllClients("KamehamehaStart", {
			Attacker = character,
			OriginPos = initialStart,
			AimDir = aimDir,
			ChargeTime = 0,
			Range = beamRange,
			Duration = beamDuration,
			ScaleMult = scaleMult,
		})

		local beamStartClock = os.clock()
		local tickCount = 8
		local tickInterval = beamDuration / tickCount -- 0.25s
		local perTickDmg = totalDamage / tickCount
		local boxSize = Vector3.new(beamWidth, beamHeight, beamRange)
		local guardBrokenMap: { [Model]: boolean } = {}

		for tickIdx = 1, tickCount do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local latestRoot = getRoot(character)
			if not latestRoot then
				break
			end

			local curAim = ctx.GetSkillAimDirection(character, cast)
			local beamStart = latestRoot.Position + curAim * 2.2 + Vector3.new(0, 0.25, 0)
			local beamCF = ctx.SafeLookAt(beamStart + curAim * (beamRange * 0.5), beamStart + curAim * beamRange)
			local blockOrigin = CFrame.new(beamStart - curAim * 4.0)

			ctx.HitboxDebugger.EmitBox(vfxRemote, beamCF, boxSize, Color3.fromRGB(55, 195, 255), tickInterval * 0.95)
			local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(beamStart, ctx.CollectModelsInOrientedBox(character, beamCF, boxSize))

			for _, target in hits do
				local hum = target:FindFirstChildOfClass("Humanoid")
				local tRoot = getRoot(target)
				if not hum or hum.Health <= 0 or not tRoot or target:GetAttribute("GrabLocked") then
					continue
				end
				if ctx.CombatUtils.TryTriggerSuperSpeedDodge(blockOrigin, target, vfxRemote, false) then
					continue
				end

				ctx.CombatUtils.NotifyDefenseCloneHit(target, (tickCount - tickIdx) * tickInterval + 0.16)
				if ctx.CombatUtils.IsBlockingAttack(blockOrigin, target, tRoot) then
					local bDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, perTickDmg, true)
					if not guardBrokenMap[target] then
						guardBrokenMap[target] = true
						tRoot.AssemblyLinearVelocity = Vector3.zero
						ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 1.5)
						vfxRemote:FireAllClients("GuardBreak", {
							Attacker = character,
							Target = target,
							Damage = bDmg,
							Duration = 1.5,
						})
					else
						vfxRemote:FireAllClients("BlockedHit", {
							Attacker = character,
							Target = target,
							Damage = bDmg,
						})
					end
				else
					hum:TakeDamage(perTickDmg)
					ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 0.48)
					local pushPow = if tickIdx == tickCount then (48 + 26 * chargeFrac) else 22
					ctx.ApplyPush(tRoot, safeFlatDir(curAim), pushPow, if tickIdx == tickCount then 14 else 0, 0.16)
					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = target,
						SkillId = "Kamehameha",
						Damage = perTickDmg,
						Heavy = (tickIdx == tickCount),
					})
				end
			end

			if tickIdx < tickCount then
				task.wait(tickInterval)
			end
		end

		local remainingBeam = math.max(0.05, beamDuration - (os.clock() - beamStartClock) + recoveryTime)
		task.delay(remainingBeam, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 4: Velocidade Máxima (5s de esquiva automática de golpes físicos/projéteis com linhas pretas e piscando;
-- AoE ainda acerta. Reapertar [4] teleporta atrás do inimigo mirado e encerra o modo imediatamente.)
function GokuSkills.ExecuteSuperSpeedDodge(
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

	-- Reativação (segunda vez pressionando 4): teleporta atrás das costas do alvo e encerra modo
	if character:GetAttribute("GokuSuperSpeed") == true then
		superSpeedTokens[character] = (superSpeedTokens[character] or 0) + 1
		character:SetAttribute("GokuSuperSpeed", false)
		vfxRemote:FireAllClients("GokuSuperSpeedEnd", { Character = character })
		ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

		local aimDir = if initialAimDir and initialAimDir.Magnitude > 0.05 then initialAimDir.Unit else root.CFrame.LookVector
		local destTarget: Model? = if targetHint
			and targetHint.Parent
			and ctx.CombatUtils.IsHostileTarget(character, targetHint)
			and not targetHint:GetAttribute("GrabLocked")
			then targetHint
			else findNearestAimEnemy(character, root.Position, aimDir, 90)

		local fromPos = root.Position
		if destTarget and destTarget.Parent then
			local tRoot = getRoot(destTarget)
			local tHum = destTarget:FindFirstChildOfClass("Humanoid")
			if tRoot and tHum and tHum.Health > 0 then
				local behindOffset = tRoot.CFrame * CFrame.new(0, 0.35, 3.6)
				local destPos = behindOffset.Position
				local rayP = RaycastParams.new()
				rayP.FilterType = Enum.RaycastFilterType.Exclude
				rayP.FilterDescendantsInstances = { character, destTarget }
				local backWall = Workspace:Raycast(tRoot.Position, (destPos - tRoot.Position), rayP)
				if backWall and backWall.Instance and backWall.Instance.CanCollide then
					destPos = backWall.Position + backWall.Normal * 1.6
				end
				root.AssemblyLinearVelocity = Vector3.zero
				root.CFrame = CFrame.lookAt(destPos, Vector3.new(tRoot.Position.X, destPos.Y, tRoot.Position.Z))
				vfxRemote:FireAllClients("GokuTeleportFlash", {
					Attacker = character,
					FromPos = fromPos,
					ToPos = destPos,
				})
				return
			end
		end

		-- Fallback sem alvo: teleporte curto para frente
		local fallbackPos = fromPos + aimDir * 22
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.lookAt(fallbackPos, fallbackPos + safeFlatDir(aimDir))
		vfxRemote:FireAllClients("GokuTeleportFlash", {
			Attacker = character,
			FromPos = fromPos,
			ToPos = fallbackPos,
		})
		return
	end

	-- Primeira ativação: entra no modo Velocidade Máxima por 5 segundos
	local duration = 5.0
	local nextTok = (superSpeedTokens[character] or 0) + 1
	superSpeedTokens[character] = nextTok

	character:SetAttribute("GokuSuperSpeed", true)
	vfxRemote:FireAllClients("GokuSuperSpeedStart", {
		Character = character,
		Duration = duration,
	})

	task.delay(duration, function()
		if superSpeedTokens[character] == nextTok then
			superSpeedTokens[character] = nextTok + 1
			if character.Parent and character:GetAttribute("GokuSuperSpeed") == true then
				character:SetAttribute("GokuSuperSpeed", false)
				vfxRemote:FireAllClients("GokuSuperSpeedEnd", { Character = character })
				ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)
			end
		end
	end)
end

return GokuSkills
