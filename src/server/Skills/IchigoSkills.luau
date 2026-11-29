--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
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

		local rawAim = ctx.GetSkillAimDirection(character, cast)
		local aimDir = if rawAim and rawAim.Magnitude > 0.05 then rawAim.Unit else safeFlatDir(curRoot.CFrame.LookVector)
		local vanishPos = curRoot.Position
		local shunpoSpeed = 175
		local shunpoDist = shunpoSpeed * dashTime -- 24.5 studs
		local backPad = 2.5
		local endPad = 2.0 + ctx.Constants.Combat.M1HitboxSize.Z -- um pouco à frente + 1 hitbox de soco (7.5 studs)
		local pathLen = backPad + shunpoDist + endPad -- 34.5 studs total
		local pathCenterDist = (shunpoDist + endPad - backPad) * 0.5
		local pathBoxSize = Vector3.new(15.0, 12.0, pathLen)
		local pathBoxCF = ctx.SafeLookAt(vanishPos + aimDir * pathCenterDist, aimDir)

		vfxRemote:FireAllClients("ShunpoBlink", {
			Character = character,
			VanishPos = vanishPos,
			AimDir = aimDir,
			VanishDuration = dashTime,
		})

		local bv = Instance.new("BodyVelocity")
		bv.Name = "ShunpoBV"
		bv.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		bv.Velocity = aimDir * shunpoSpeed
		bv.Parent = curRoot

		vfxRemote:FireAllClients("SkillDashStart", {
			Character = character,
			SkillId = "ShunpoStrike",
			Duration = dashTime,
		})

		ctx.HitboxDebugger.EmitBox(vfxRemote, pathBoxCF, pathBoxSize, Color3.fromRGB(65, 195, 255), 0.28)

		local firstTarget: Model? = nil
		local wasBlockedHit = false

		type OrderedCandidate = {
			Model: Model,
			ForwardProj: number,
			SortKey: number,
		}

		local function getOrderedCandidates(): { OrderedCandidate }
			local hits = ctx.CollectModelsInOrientedBox(character, pathBoxCF, pathBoxSize)
			local list: { OrderedCandidate } = {}
			for _, target in hits do
				local hum = target:FindFirstChildOfClass("Humanoid")
				local tRoot = getRoot(target)
				if hum and hum.Health > 0 and tRoot and not target:GetAttribute("GrabLocked") then
					local rel = tRoot.Position - vanishPos
					local forwardProj = rel:Dot(aimDir)
					local lateralDist = (rel - aimDir * forwardProj).Magnitude
					local sortKey = if forwardProj < 2.0
						then rel.Magnitude
						else (2.0 + (forwardProj - 2.0) + lateralDist * 0.15)
					table.insert(list, {
						Model = target,
						ForwardProj = forwardProj,
						SortKey = sortKey,
					})
				end
			end
			table.sort(list, function(a, b)
				return a.SortKey < b.SortKey
			end)
			return list
		end

		local function strikeSingleTarget(target: Model)
			if firstTarget then
				return
			end
			local hum = target:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(target)
			if not hum or hum.Health <= 0 or not tRoot or target:GetAttribute("GrabLocked") then
				return
			end
			firstTarget = target
			local approachOrigin = CFrame.new(vanishPos - aimDir * 1.5)
			if ctx.CombatUtils.IsBlockingAttack(approachOrigin, target, tRoot) then
				wasBlockedHit = true
				local bDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, skill.Damage, false)
				vfxRemote:FireAllClients("BlockedHit", {
					Attacker = character,
					Target = target,
					Damage = bDmg,
					Style = "Slash",
					SkillId = "ShunpoStrike",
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
					Heavy = true,
				})
			end
		end

		local startDash = os.clock()
		while (os.clock() - startDash) < dashTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local latestRoot = getRoot(character)
			if not latestRoot then
				break
			end
			if not firstTarget then
				local candidates = getOrderedCandidates()
				if #candidates > 0 then
					local expectedTravel = math.min((os.clock() - startDash) / dashTime, 1.0) * shunpoDist
					local actualTravel = math.max(0, (latestRoot.Position - vanishPos):Dot(aimDir))
					local progress = math.max(expectedTravel, actualTravel)
					if progress + 3.0 >= math.min(candidates[1].ForwardProj, shunpoDist) then
						strikeSingleTarget(candidates[1].Model)
					end
				end
			end
			task.wait(0.02)
		end

		if not firstTarget and ctx.IsCastAlive(player, character, cast) then
			local candidates = getOrderedCandidates()
			if #candidates > 0 then
				strikeSingleTarget(candidates[1].Model)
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

		if firstTarget then
			vfxRemote:FireAllClients("SkillImpact", {
				Attacker = character,
				Target = firstTarget,
				SkillId = "ShunpoStrike",
				Duration = 0.22,
				Blocked = wasBlockedHit,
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
		local startPos = curRoot.Position + aimDir * 2.6 + Vector3.new(0, 0.5, 0)
		local travelDistance = 56
		local travelDuration = 0.48
		local boxSize = Vector3.new(13.6, 11.2, 7.6)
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

-- 3: Getsuga: Impacto Terrestre (crava a Zangetsu no chão à frente, brilha em azul e explode tudo em área ao redor)
function IchigoSkills.ExecuteGetsugaGround(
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

	local blastDelay = 0.44
	local recoveryTime = 0.30
	local totalDuration = blastDelay + recoveryTime
	local blastRadius = 18.5
	local cast = ctx.BeginCast(player, character, "GetsugaGround", slotIndex, skill.Cooldown, totalDuration, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "GetsugaGround",
		Duration = totalDuration,
		Windup = blastDelay,
	})

	task.spawn(function()
		task.wait(blastDelay)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end
		local curRoot = getRoot(character)
		if not curRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local center = curRoot.Position
		local boxSize = Vector3.new(blastRadius * 2, 20, blastRadius * 2)
		local boxCF = CFrame.new(center)
		ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(65, 195, 255), 0.28)

		local candidates = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
		for _, target in candidates do
			local hum = target:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(target)
			if not hum or hum.Health <= 0 or not tRoot or target:GetAttribute("GrabLocked") then
				continue
			end

			local delta = tRoot.Position - center
			local flatDelta = Vector3.new(delta.X, 0, delta.Z)
			if flatDelta.Magnitude > blastRadius + 1.5 or math.abs(delta.Y) > 12 then
				continue
			end

			if ctx.CombatUtils.IsBlockingAttack(curRoot, target, tRoot) then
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
				local away = if flatDelta.Magnitude > 0.05 then flatDelta.Unit else safeFlatDir(curRoot.CFrame.LookVector)
				hum:TakeDamage(skill.Damage)
				ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 1.10)
				ctx.ApplyPush(tRoot, away, 54, 22, 0.24)
				vfxRemote:FireAllClients("SkillHit", {
					Attacker = character,
					Target = target,
					SkillId = "GetsugaGround",
					Damage = skill.Damage,
					Heavy = true,
				})
			end
		end

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

local function isValidOrbitEnemy(attacker: Model, model: Model): boolean
	if model == attacker or model:GetAttribute("GrabLocked") then
		return false
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = getRoot(model)
	return hum ~= nil and hum.Health > 0 and root ~= nil
end

local function resolveOrbitTarget(character: Model, root: BasePart, aimDir: Vector3, targetHint: Model?): Model?
	if targetHint and isValidOrbitEnemy(character, targetHint) then
		local tRoot = getRoot(targetHint)
		if tRoot and (tRoot.Position - root.Position).Magnitude <= 95 then
			return targetHint
		end
	end

	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector.Unit
	local bestTarget: Model? = nil
	local bestScore = -math.huge

	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and isValidOrbitEnemy(character, child) then
			local tRoot = getRoot(child) :: BasePart
			local toTarget = tRoot.Position - root.Position
			local dist = toTarget.Magnitude
			if dist > 0.1 and dist <= 82 then
				local dot = toTarget.Unit:Dot(dir)
				if dot >= 0.45 then
					local score = dot * 100 - dist * 0.45
					if score > bestScore then
						bestScore = score
						bestTarget = child
					end
				end
			end
		end
	end

	return bestTarget
end

local function buildArenaOnlyRayParams(): RaycastParams
	local op = RaycastParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local chars: { Instance } = {}
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(chars, child)
		end
	end
	op.FilterDescendantsInstances = chars
	return op
end

-- 4: Cerco Relâmpago (Shunpo contínuo ao redor do alvo livre com pós-imagens por 1,5s, cancelável por hit, 1 skill ou Q-Shunpo)
function IchigoSkills.ExecuteShunpoOrbit(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent
): boolean
	local root = getRoot(character)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not root or not hum then
		return false
	end

	local aimDir = if initialAimDir and initialAimDir.Magnitude > 0.05 then initialAimDir.Unit else root.CFrame.LookVector
	local orbitTarget = resolveOrbitTarget(character, root, aimDir, targetHint)
	if not orbitTarget then
		return false
	end
	local targetHum = orbitTarget:FindFirstChildOfClass("Humanoid")
	local targetRoot = getRoot(orbitTarget)
	if not targetHum or not targetRoot then
		return false
	end

	local orbitDuration = 2.50
	local recoveryTime = 0.14
	local orbitRadius = 16.5 -- 50% mais longe que os 11.0 anteriores
	local shunpoSpeed = 175 -- mesma velocidade linear do Shunpo da Skill 1
	local angularSpeed = shunpoSpeed / orbitRadius
	local flashTimes = { 0.15, 0.33, 0.51, 0.69, 0.87, 1.05, 1.23, 1.41, 1.59, 1.77, 1.95, 2.13, 2.31 }
	local flashVisibleDuration = 0.065

	local cast = ctx.BeginCast(player, character, "ShunpoOrbit", slotIndex, skill.Cooldown, orbitDuration + recoveryTime, initialAimDir)
	cast.OrbitTarget = orbitTarget
	cast.OrbitConsumed = false
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	local prevAutoRotate = hum.AutoRotate
	hum.AutoRotate = false
	local startHp = hum.Health
	local isPlayerCaster = Players:GetPlayerFromCharacter(character) ~= nil

	-- Para jogadores, o próprio cliente dono da física executa a órbita contínua em RenderStepped
	-- (evita conflito de NetworkOwnership onde o servidor prendia o Root em `curP` fazendo girar no próprio eixo).
	local orbitBV: BodyVelocity? = nil
	if not isPlayerCaster then
		local bv = Instance.new("BodyVelocity")
		bv.Name = "ShunpoOrbitBV"
		bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
		bv.Velocity = Vector3.zero
		bv.Parent = root
		orbitBV = bv
	end

	local noCollide = Instance.new("NoCollisionConstraint")
	noCollide.Name = "ShunpoOrbitNoCollide"
	noCollide.Part0 = root
	noCollide.Part1 = targetRoot
	noCollide.Parent = root

	local hpConn: RBXScriptConnection? = nil
	local stateConn: RBXScriptConnection? = nil
	local hbConn: RBXScriptConnection? = nil
	local orbitEnded = false

	local function endOrbit(wasInterrupted: boolean, restoreToIdle: boolean)
		if orbitEnded then
			return
		end
		orbitEnded = true
		if hbConn then
			hbConn:Disconnect()
			hbConn = nil
		end
		if hpConn then
			hpConn:Disconnect()
			hpConn = nil
		end
		if stateConn then
			stateConn:Disconnect()
			stateConn = nil
		end
		if orbitBV and orbitBV.Parent then
			orbitBV:Destroy()
		end
		if noCollide.Parent then
			noCollide:Destroy()
		end
		if root.Parent then
			root.AssemblyLinearVelocity = Vector3.zero
		end
		if hum.Parent then
			hum.AutoRotate = prevAutoRotate
		end
		vfxRemote:FireAllClients("ShunpoOrbitEnd", {
			Character = character,
			Interrupted = wasInterrupted,
		})
		if restoreToIdle and character.Parent then
			if ctx.StateManager.GetState(character) == ctx.Constants.States.Attacking then
				ctx.StateManager.SetState(character, ctx.Constants.States.Idle)
			end
			ctx.CleanupCast(player, character, cast)
		end
	end

	cast.EndOrbitFn = endOrbit

	-- Cancelamento imediato se qualquer ataque ou AoE acertar o Ichigo no ponto em que ele estiver
	hpConn = hum.HealthChanged:Connect(function(newHp: number)
		if newHp < startHp - 0.01 then
			endOrbit(true, false)
			if character.Parent and ctx.StateManager.GetState(character) == ctx.Constants.States.Attacking then
				ctx.CleanupCast(player, character, cast)
			end
		else
			startHp = math.max(startHp, newHp)
		end
	end)

	stateConn = character:GetAttributeChangedSignal("State"):Connect(function()
		if orbitEnded then
			return
		end
		if ctx.StateManager.GetState(character) ~= ctx.Constants.States.Attacking then
			endOrbit(true, false)
			ctx.CleanupCast(player, character, cast)
		end
	end)

	local wallParams = buildArenaOnlyRayParams()
	local fromTargetStart = Vector3.new(root.Position.X - targetRoot.Position.X, 0, root.Position.Z - targetRoot.Position.Z)
	local theta = if fromTargetStart.Magnitude > 0.1 then math.atan2(fromTargetStart.Z, fromTargetStart.X) else 0
	local initialTangent = Vector3.new(-math.sin(theta), 0, math.cos(theta)).Unit

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "ShunpoOrbit",
		Duration = orbitDuration + recoveryTime,
		Windup = 0.06,
	})
	vfxRemote:FireAllClients("ShunpoOrbitStart", {
		Character = character,
		VanishPos = root.Position,
		AimDir = initialTangent,
		OrbitTarget = orbitTarget,
		OrbitRadius = orbitRadius,
		AngularSpeed = angularSpeed,
		StartTheta = theta,
	})

	local function computeOrbitPoint(centerPos: Vector3, angleRad: number): Vector3
		local radialDir = Vector3.new(math.cos(angleRad), 0, math.sin(angleRad))
		local distR = orbitRadius
		local wallHit = Workspace:Raycast(centerPos, radialDir * orbitRadius, wallParams)
		if wallHit then
			distR = math.max(4.5, wallHit.Distance - 2.2)
		end
		local nodePos = centerPos + radialDir * distR
		local floorRay = Workspace:Raycast(nodePos + Vector3.new(0, 6, 0), Vector3.new(0, -16, 0), wallParams)
		if floorRay then
			if math.abs(centerPos.Y - (floorRay.Position.Y + 3.0)) <= 4.5 then
				nodePos = Vector3.new(nodePos.X, floorRay.Position.Y + 3.0, nodePos.Z)
			else
				nodePos = Vector3.new(nodePos.X, centerPos.Y, nodePos.Z)
			end
		end
		return nodePos
	end

	local orbitStart = os.clock()
	local nextFlashIdx = 1
	local lastClock = orbitStart

	hbConn = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local dt = math.clamp(now - lastClock, 0, 0.05)
		lastClock = now
		local elapsed = now - orbitStart

		if orbitEnded or not ctx.IsCastAlive(player, character, cast) then
			endOrbit(true, false)
			ctx.CleanupCast(player, character, cast)
			return
		end
		if not orbitTarget.Parent or targetHum.Health <= 0 or not targetRoot.Parent then
			endOrbit(false, true)
			return
		end
		local curRoot = getRoot(character)
		if not curRoot then
			endOrbit(true, false)
			ctx.CleanupCast(player, character, cast)
			return
		end

		if elapsed >= orbitDuration then
			endOrbit(false, false)
			if character.Parent then
				vfxRemote:FireAllClients("SkillStop", {
					Character = character,
					SkillId = "ShunpoOrbit",
					Recovery = recoveryTime,
				})
				ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
				task.delay(recoveryTime, function()
					ctx.CleanupCast(player, character, cast)
				end)
			else
				ctx.CleanupCast(player, character, cast)
			end
			return
		end

		theta += angularSpeed * dt
		local tNow = targetRoot.Position
		if not isPlayerCaster and orbitBV then
			local destPos = computeOrbitPoint(tNow, theta)
			local tangentDir = Vector3.new(-math.sin(theta), 0, math.cos(theta)).Unit
			local toDest = destPos - curRoot.Position

			-- Fallback para NPCs cuja física pertence ao servidor
			local radialSpring = if toDest.Magnitude > 0.01 then toDest.Unit * math.min(toDest.Magnitude * 18, 195) else Vector3.zero
			local desiredVel = tangentDir * (angularSpeed * orbitRadius) + radialSpring
			if desiredVel.Magnitude > 235 then
				desiredVel = desiredVel.Unit * 235
			end
			orbitBV.Velocity = desiredVel

			local curP = curRoot.Position
			curRoot.CFrame = CFrame.lookAt(curP, curP + tangentDir)
		end

		-- Nos instantes de piscada, volta brevemente visível e ao sumir novamente deixa a pós-imagem para trás
		if nextFlashIdx <= #flashTimes and elapsed >= flashTimes[nextFlashIdx] then
			nextFlashIdx += 1
			vfxRemote:FireAllClients("ShunpoOrbitFlash", {
				Character = character,
				TargetPos = tNow,
				VisibleDuration = flashVisibleDuration,
				AfterimageDuration = 0.72,
			})
		end
	end)

	return true
end

-- Consome o Q (Dash) durante a órbita convertendo em um Shunpo de recuo idêntico ao 1, porém sem dano/corte
function IchigoSkills.ExecuteOrbitEscapeDash(
	ctx: any,
	player: Player,
	character: Model,
	orbitCast: any,
	moveDirection: Vector3,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	if not root then
		return
	end

	local orbitTarget = orbitCast.OrbitTarget :: Model?
	local targetRoot = if orbitTarget then getRoot(orbitTarget) else nil
	if orbitCast.EndOrbitFn then
		orbitCast.EndOrbitFn(false, true)
	end

	local flatMove = Vector3.new(moveDirection.X, 0, moveDirection.Z)
	local escapeDir: Vector3
	if flatMove.Magnitude >= 0.05 then
		escapeDir = flatMove.Unit
	elseif targetRoot then
		escapeDir = safeFlatDir(root.Position - targetRoot.Position)
	else
		escapeDir = -safeFlatDir(root.CFrame.LookVector)
	end

	local shunpoDur = 0.14
	local vanishPos = root.Position
	ctx.StateManager.SetState(character, ctx.Constants.States.Dashing, shunpoDur)
	character:SetAttribute("DashDirection", "Back")
	root.CFrame = CFrame.lookAt(vanishPos, vanishPos + escapeDir)

	local bv = Instance.new("BodyVelocity")
	bv.Name = "OrbitShunpoDashBV"
	bv.MaxForce = Vector3.new(1e5, 0, 1e5)
	bv.Velocity = escapeDir * 175
	bv.Parent = root
	Debris:AddItem(bv, shunpoDur)

	vfxRemote:FireAllClients("ShunpoBlink", {
		Character = character,
		VanishPos = vanishPos,
		AimDir = escapeDir,
		VanishDuration = shunpoDur,
		NoSlash = true,
	})
end

return IchigoSkills
