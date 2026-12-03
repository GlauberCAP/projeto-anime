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

-- 2: Gum-Gum no Bazooka / Jet Bazooka (em Gear Second dá dash rápido com hitbox fixa ~2 bonecos à frente)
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
	local dashTime = if isGear2 then 0.13 else 0
	local slamTime = if isGear2 then 0.22 else 0.26
	local recoveryTime = if isGear2 then 0.18 else 0.24
	local totalDur = windupTime + dashTime + slamTime + recoveryTime

	local cast = ctx.BeginCast(player, character, "GomuBazooka", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "GomuBazooka",
		Duration = totalDur,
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

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local horizDir = flatUnit(aimDir, latestRoot.CFrame.LookVector)
		latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, horizDir)

		if isGear2 then
			local attachOffset = CFrame.new(0, 0.3, -5.2)
			local jetBoxSize = Vector3.new(7.5, 7.2, 9.8) -- ~9.8 studs (sobra de ~2 bonecos à frente do Luffy)
			local slamHitWindow = 0.14
			local bazookaHB = ctx.CreateAttachedHitbox(
				character,
				latestRoot,
				attachOffset,
				jetBoxSize,
				"Block",
				Color3.fromRGB(255, 85, 85),
				dashTime + slamHitWindow,
				"GomuBazooka",
				vfxRemote
			)

			vfxRemote:FireAllClients("SkillDashStart", {
				Character = character,
				SkillId = "GomuBazooka",
				Duration = dashTime,
			})
			vfxRemote:FireAllClients("GomuBazookaDash", {
				Character = character,
				AimDir = horizDir,
				Duration = dashTime,
			})

			local bv = Instance.new("BodyVelocity")
			bv.Name = "LuffyBazookaDashBV"
			bv.MaxForce = Vector3.new(1e5, 0, 1e5)
			bv.Velocity = horizDir * 145
			bv.Parent = latestRoot

			local hitMap: { [Model]: boolean } = {}
			local function sweepAttachedBazookaHits(curRoot: BasePart)
				if not bazookaHB.Parent then
					return
				end
				local rawHits = ctx.CollectModelsInOrientedBox(character, bazookaHB.CFrame, bazookaHB.Size)
				local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(curRoot.Position, rawHits)
				for _, target in hits do
					if hitMap[target] then
						continue
					end
					if ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, curRoot, vfxRemote, {
						SkillId = "GomuBazooka",
						Damage = skill.Damage,
						GuardBreak = true,
						StunDuration = 1.05,
						PushDir = horizDir,
						PushHoriz = 92,
						PushUp = 28,
						PushDur = 0.28,
						Heavy = true,
					}) then
						hitMap[target] = true
					end
				end
			end

			local dashStart = os.clock()
			while (os.clock() - dashStart) < dashTime do
				if not ctx.IsCastAlive(player, character, cast) or not latestRoot.Parent then
					break
				end
				local wallDist = raycastWorldDist(character, latestRoot.Position, horizDir, 3.8)
				if wallDist < 3.0 then
					break
				end
				local frontCheckCF = CFrame.lookAt(latestRoot.Position, latestRoot.Position + horizDir) * CFrame.new(0, 0.25, -3.4)
				local frontHits = ctx.CollectModelsInOrientedBox(character, frontCheckCF, Vector3.new(7.5, 6.8, 5.2))
				if #ctx.CombatUtils.SortAndFilterDefenseBarriers(latestRoot.Position, frontHits) > 0 then
					break
				end
				RunService.Heartbeat:Wait()
			end

			if bv.Parent then
				bv:Destroy()
			end
			if not ctx.IsCastAlive(player, character, cast) or not latestRoot.Parent then
				if bazookaHB.Parent then
					bazookaHB:Destroy()
				end
				if latestRoot.Parent then
					latestRoot.AssemblyLinearVelocity = Vector3.zero
					ctx.ClearAttachedHitbox(vfxRemote, latestRoot, "GomuBazooka")
				end
				ctx.CleanupCast(player, character, cast)
				return
			end

			latestRoot.AssemblyLinearVelocity = Vector3.zero
			vfxRemote:FireAllClients("GomuBazookaSlam", {
				Character = character,
				AimDir = horizDir,
				Duration = 0.30,
				Jet = true,
			})

			local slamStart = os.clock()
			while (os.clock() - slamStart) < slamHitWindow do
				if not ctx.IsCastAlive(player, character, cast) or not latestRoot.Parent then
					break
				end
				sweepAttachedBazookaHits(latestRoot)
				RunService.Heartbeat:Wait()
			end

			if bazookaHB.Parent then
				bazookaHB:Destroy()
			end
			if latestRoot.Parent then
				ctx.ClearAttachedHitbox(vfxRemote, latestRoot, "GomuBazooka")
			end

			local remRec = math.max(0.05, slamTime + recoveryTime - slamHitWindow)
			task.delay(remRec, function()
				ctx.CleanupCast(player, character, cast)
			end)
			return
		end

		ctx.ApplyPush(latestRoot, horizDir, 28, 0, 0.14)

		vfxRemote:FireAllClients("GomuBazookaSlam", {
			Character = character,
			AimDir = horizDir,
			Duration = 0.36,
			Jet = false,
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

	local isGear2 = character:GetAttribute("Awakened") == true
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

-- 4 (Gear Second): Gum-Gum no Yari (teleporta com Soru acima do inimigo e crava os dois pés juntos como lança)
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

	local hangTime = 0.15
	local diveTime = 0.16
	local recoveryTime = 0.22
	local totalDur = hangTime + diveTime + recoveryTime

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

	local ceilDist = raycastWorldDist(character, baseAnchorPos, Vector3.yAxis, 16.5)
	local hoverHeight = math.clamp(ceilDist - 2.2, 5.5, 14.5)
	local airPos = Vector3.new(baseAnchorPos.X, baseAnchorPos.Y + hoverHeight, baseAnchorPos.Z)

	local cast = ctx.BeginCast(player, character, "GomuYari", slotIndex, skill.Cooldown, totalDur, initialAimDir, true)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	character:SetAttribute("RotationLocked", true)
	character:SetAttribute("EvasiveIFrameUntil", os.clock() + hangTime)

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
		DiveTime = diveTime,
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

		local strikeX = curRoot.Position.X
		local strikeZ = curRoot.Position.Z
		local targetRefY = baseAnchorPos.Y
		if targetModel and targetModel.Parent then
			local tRoot = getRoot(targetModel)
			local tHum = targetModel:FindFirstChildOfClass("Humanoid")
			if tRoot and tHum and tHum.Health > 0 and (tRoot.Position - curRoot.Position).Magnitude <= 34 then
				strikeX = tRoot.Position.X
				strikeZ = tRoot.Position.Z
				targetRefY = tRoot.Position.Y
			end
		end

		local downProbeStart = Vector3.new(strikeX, curRoot.Position.Y, strikeZ)
		local floorDist, floorHitPos = raycastWorldDist(character, downProbeStart, -Vector3.yAxis, 46)
		local floorY = if floorHitPos then floorHitPos.Y else (targetRefY - 3.0)
		local _ = floorDist

		local strikePos = Vector3.new(strikeX, math.max(floorY + 2.8, targetRefY + 0.8), strikeZ)
		local diveDelta = strikePos - curRoot.Position
		local diveDist = diveDelta.Magnitude
		local diveDir = if diveDist > 0.05 then diveDelta.Unit else -Vector3.yAxis
		local diveSpeed = math.clamp(diveDist / math.max(0.06, diveTime), 95, 165)

		local footOffset = CFrame.new(0, -7.2, -0.3)
		local yariBoxSize = Vector3.new(10.5, 11.0, 10.5) -- fixa nos pés do Luffy com ~10 studs de sobra para baixo
		local yariImpactWindow = 0.08
		local yariHB = ctx.CreateAttachedHitbox(
			character,
			curRoot,
			footOffset,
			yariBoxSize,
			"Block",
			Color3.fromRGB(255, 120, 155),
			diveTime + yariImpactWindow + 0.06,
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
					PushHoriz = if inAir then 24 else 38,
					PushUp = if inAir then -20 else 22,
					PushDur = 0.24,
					Heavy = true,
					IsAreaAttack = true,
				}) then
					hitMap[target] = true
				end
			end
		end

		if yariBV.Parent then
			yariBV.Velocity = diveDir * diveSpeed
		end

		local diveStart = os.clock()
		while (os.clock() - diveStart) < (diveTime + 0.05) do
			if not ctx.IsCastAlive(player, character, cast) or not curRoot.Parent then
				break
			end
			sweepAttachedYariHits(curRoot, curRoot.Position - Vector3.new(0, 3.0, 0))
			local rem = (strikePos - curRoot.Position).Magnitude
			if rem <= 3.0 or curRoot.Position.Y <= (floorY + 3.0) then
				break
			end
			RunService.Heartbeat:Wait()
		end

		if yariBV.Parent then
			yariBV:Destroy()
		end
		if not ctx.IsCastAlive(player, character, cast) or not curRoot.Parent then
			if yariHB.Parent then
				yariHB:Destroy()
			end
			if curRoot.Parent then
				ctx.ClearAttachedHitbox(vfxRemote, curRoot, "GomuYari")
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		local landY = math.max(floorY + 3.0, curRoot.Position.Y)
		curRoot.AssemblyLinearVelocity = Vector3.zero
		curRoot.CFrame = ctx.SafeLookAt(Vector3.new(strikeX, landY, strikeZ), faceDir)

		local impactCenter = Vector3.new(strikeX, math.max(floorY + 1.4, landY - 1.5), strikeZ)
		local floorSpot = Vector3.new(strikeX, floorY, strikeZ)
		vfxRemote:FireAllClients("GomuYariImpact", {
			Character = character,
			ImpactPos = impactCenter,
			FloorPos = floorSpot,
			AimDir = faceDir,
		})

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

		local impactStart = os.clock()
		while (os.clock() - impactStart) < yariImpactWindow do
			if not ctx.IsCastAlive(player, character, cast) or not curRoot.Parent then
				break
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

		task.delay(math.max(0.05, recoveryTime - yariImpactWindow), function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

return LuffySkills
