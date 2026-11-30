--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local GrabPaths = require(Shared:WaitForChild("GrabPaths"))
local StateManager = require(script.Parent:WaitForChild("StateManager"))
local CombatUtils = require(script.Parent:WaitForChild("CombatUtils"))
local ProjectileService = require(script.Parent:WaitForChild("ProjectileService"))
local RigBuilder = require(script.Parent:WaitForChild("RigBuilder"))
local HitboxDebugger = require(script.Parent:WaitForChild("HitboxDebugger"))

local CombatService = {}

local lastM1Clock: { [Model]: number } = {}
local lastDashClock: { [Model]: number } = {}
local spaceHeldByCharacter: { [Model]: boolean } = {}
local airComboRouteByCharacter: { [Model]: boolean } = {}
local hitPullTokens: { [Model]: number } = {}

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function isPlayerOrClone(model: Model): boolean
	return Players:GetPlayerFromCharacter(model) ~= nil or model:GetAttribute("IsShadowClone") == true
end

local function clearHitPlanePull(target: Model)
	hitPullTokens[target] = (hitPullTokens[target] or 0) + 1
	local root = getRoot(target)
	if root then
		local vf = root:FindFirstChild("M1PlanePullForce")
		if vf then
			vf:Destroy()
		end
		local att = root:FindFirstChild("M1PlanePullAtt")
		if att then
			att:Destroy()
		end
	end
end

-- Puxada gravitacional leve apenas no eixo Y de quem sofreu o soco M1 (sem travar X/Z nem impedir escape/repulsão)
local function applyLightHitPlanePull(target: Model, targetRoot: BasePart, punchPlaneY: number)
	local hum = target:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or target:GetAttribute("GrabLocked") == true then
		return
	end
	if StateManager.GetState(target) == Constants.States.Ragdolled then
		return
	end

	local initialDeltaY = punchPlaneY - targetRoot.Position.Y
	if hum.FloorMaterial ~= Enum.Material.Air and initialDeltaY <= 0.12 then
		clearHitPlanePull(target)
		return
	end
	if math.abs(initialDeltaY) > 7.5 then
		return
	end

	local token = (hitPullTokens[target] or 0) + 1
	hitPullTokens[target] = token

	local att = targetRoot:FindFirstChild("M1PlanePullAtt") :: Attachment?
	if not att or not att:IsA("Attachment") then
		local newAtt = Instance.new("Attachment")
		newAtt.Name = "M1PlanePullAtt"
		newAtt.Position = Vector3.zero
		newAtt.Parent = targetRoot
		att = newAtt
	end

	local vf = targetRoot:FindFirstChild("M1PlanePullForce") :: VectorForce?
	if not vf or not vf:IsA("VectorForce") then
		local newVF = Instance.new("VectorForce")
		newVF.Name = "M1PlanePullForce"
		newVF.Attachment0 = att
		newVF.ApplyAtCenterOfMass = true
		newVF.RelativeTo = Enum.ActuatorRelativeTo.World
		newVF.Parent = targetRoot
		vf = newVF
	end

	task.spawn(function()
		local started = os.clock()
		while target.Parent and targetRoot.Parent and hitPullTokens[target] == token do
			local elapsed = os.clock() - started
			if elapsed >= 0.26 then
				break
			end
			local curHum = target:FindFirstChildOfClass("Humanoid")
			if not curHum or curHum.Health <= 0 or target:GetAttribute("GrabLocked") == true then
				break
			end
			if StateManager.GetState(target) == Constants.States.Ragdolled then
				break
			end
			local deltaY = punchPlaneY - targetRoot.Position.Y
			if math.abs(deltaY) > 8.5 then
				break
			end
			if deltaY < 0 and curHum.FloorMaterial ~= Enum.Material.Air then
				break
			end
			local mass = if targetRoot.AssemblyMass > 0.5 then targetRoot.AssemblyMass else 18
			local velY = targetRoot.AssemblyLinearVelocity.Y
			local accelY = math.clamp(deltaY * 22 - velY * 5.5, -58, 58)
			if vf and vf.Parent then
				(vf :: VectorForce).Force = Vector3.new(0, mass * accelY, 0)
			end
			RunService.Heartbeat:Wait()
		end
		if hitPullTokens[target] == token then
			clearHitPlanePull(target)
		end
	end)
end

local function applyKnockback(
	targetRoot: BasePart,
	direction: Vector3,
	power: number,
	upward: number,
	duration: number?,
	opts: CombatUtils.KnockbackOpts?
)
	CombatUtils.ApplyKnockback(targetRoot, direction, power, upward, duration, opts)
end

local function buildWorldRayParams(extraExclude: { Instance }?): RaycastParams
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	if extraExclude then
		for _, inst in extraExclude do
			table.insert(exclude, inst)
		end
	end
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(exclude, child)
		elseif child.Name == "AnimeVFX" or child.Name == "VFX" or child.Name == "HitboxDebug" then
			table.insert(exclude, child)
		end
	end
	rp.FilterDescendantsInstances = exclude
	rp.RespectCanCollide = true
	return rp
end

local function measureCeilingClearance(root: BasePart, excludeModels: { Model }, desiredRise: number): number
	local ex: { Instance } = {}
	for _, m in excludeModels do
		table.insert(ex, m)
	end
	local rp = buildWorldRayParams(ex)
	local startOrigin = root.Position + Vector3.new(0, 2.2, 0)
	local hit = Workspace:Raycast(startOrigin, Vector3.new(0, desiredRise + 5.0, 0), rp)
	if hit then
		return math.max(5.5, hit.Distance - 3.6)
	end
	return desiredRise
end

local function getNearestAssistTarget(attacker: Model, root: BasePart, maxRange: number): Model?
	local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if flatLook.Magnitude < 0.05 then
		return nil
	end
	local lookUnit = flatLook.Unit

	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { attacker }
	local parts = Workspace:GetPartBoundsInRadius(root.Position + lookUnit * (maxRange * 0.45), maxRange, overlap)

	local best: Model? = nil
	local bestDist = math.huge
	local seen: { [Model]: boolean } = {}
	for _, part in parts do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and not seen[model] and CombatUtils.IsHostileTarget(attacker, model) then
			seen[model] = true
			local hum = model:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(model)
			if hum and hum.Health > 0 and tRoot and not model:GetAttribute("GrabLocked") then
				local delta = tRoot.Position - root.Position
				if math.abs(delta.Y) <= 7.0 then
					local flat = Vector3.new(delta.X, 0, delta.Z)
					local dist = flat.Magnitude
					if dist <= maxRange and dist > 0.25 then
						local dot = flat.Unit:Dot(lookUnit)
						if dot >= 0.42 and dist < bestDist then
							bestDist = dist
							best = model
						end
					elseif dist <= 0.25 and dist < bestDist then
						bestDist = dist
						best = model
					end
				end
			end
		end
	end
	return best
end

local function monitorGroundSlamImpact(
	attacker: Model,
	target: Model,
	targetRoot: BasePart,
	slamDir: Vector3,
	vfxRemote: RemoteEvent
)
	task.spawn(function()
		local rp = buildWorldRayParams({ attacker, target })
		local started = os.clock()
		local prevPos = targetRoot.Position
		local prevVelY = targetRoot.AssemblyLinearVelocity.Y
		local impacted = false

		while target.Parent and targetRoot.Parent and not impacted do
			local elapsed = os.clock() - started
			if elapsed >= 1.45 then
				break
			end
			local hum = target:FindFirstChildOfClass("Humanoid")
			if not hum then
				break
			end

			local curPos = targetRoot.Position
			local vel = targetRoot.AssemblyLinearVelocity
			local seg = curPos - prevPos

			local res: RaycastResult? = nil
			if seg.Magnitude > 0.05 then
				res = Workspace:Raycast(prevPos, seg + seg.Unit * 2.2, rp)
			end
			if not res and vel.Magnitude > 8 then
				res = Workspace:Raycast(curPos, vel.Unit * math.clamp(vel.Magnitude * 0.045, 2.8, 6.0), rp)
			end
			if not res then
				res = Workspace:Raycast(curPos, Vector3.new(0, -3.5, 0), rp)
			end

			local speedDropBounce = elapsed >= 0.06 and prevVelY < -24 and vel.Y > -4
			if (res and elapsed >= 0.03) or (hum.FloorMaterial ~= Enum.Material.Air and elapsed >= 0.05) or speedDropBounce then
				local finalRes = res or Workspace:Raycast(curPos + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), rp)
				local hitPos = if finalRes then finalRes.Position else curPos - Vector3.new(0, 2.5, 0)
				local hitNormal = if finalRes then finalRes.Normal else Vector3.new(0, 1, 0)
				local surfColor = if finalRes then finalRes.Instance.Color else Color3.fromRGB(115, 118, 128)
				local surfMat = if finalRes then finalRes.Instance.Material else Enum.Material.Concrete

				-- Ricochete visual e sonoro ao estatelar no chão/parede
				local bounceBV = Instance.new("BodyVelocity")
				bounceBV.MaxForce = Vector3.new(1.5e4, 8e4, 1.5e4)
				bounceBV.Velocity = Vector3.new(vel.X * 0.35, 22, vel.Z * 0.35) + hitNormal * 12
				bounceBV.Parent = targetRoot
				Debris:AddItem(bounceBV, 0.08)

				if hum.Health > 0 then
					hum:TakeDamage(4)
				end

				vfxRemote:FireAllClients("GroundSlamImpact", {
					Position = hitPos,
					Normal = hitNormal,
					SurfaceColor = surfColor,
					SurfaceMaterial = surfMat,
					Target = target,
					Attacker = attacker,
					ImpactDir = slamDir,
				})
				impacted = true
				break
			end

			prevPos = curPos
			prevVelY = vel.Y
			RunService.Heartbeat:Wait()
		end
	end)
end

local function monitorServerUptiltClimb(
	model: Model,
	root: BasePart,
	bv: BodyVelocity,
	baseVX: number,
	baseVZ: number,
	maxClimbSpeed: number,
	targetApexY: number,
	maxTime: number
)
	task.spawn(function()
		local started = os.clock()
		while model.Parent and root.Parent and bv.Parent do
			local elapsed = os.clock() - started
			local remY = targetApexY - root.Position.Y
			if remY <= 0.20 or elapsed >= maxTime then
				break
			end
			if StateManager.GetState(model) == Constants.States.Ragdolled then
				break
			end
			bv.Velocity = Vector3.new(baseVX, math.clamp(remY * 16, 10, maxClimbSpeed), baseVZ)
			RunService.Heartbeat:Wait()
		end
		if bv.Parent then
			bv:Destroy()
		end
		if model.Parent and root.Parent and StateManager.GetState(model) ~= Constants.States.Ragdolled then
			local diffY = targetApexY - root.Position.Y
			if math.abs(diffY) > 0.20 and diffY > -4.0 and diffY < 5.0 then
				root.CFrame = root.CFrame + Vector3.new(0, diffY, 0)
			end
			local curVel = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(curVel.X * 0.35, 0, curVel.Z * 0.35)
			CombatUtils.DampAirVertical(model, false)
		end
	end)
end

local function moveTargetAlongUptilt(
	attacker: Model,
	attackerRoot: BasePart,
	target: Model,
	targetRoot: BasePart,
	predictedApexY: number,
	fallbackFwd: Vector3,
	moveDuration: number
)
	for _, child in targetRoot:GetChildren() do
		if child:IsA("BodyVelocity") then
			child:Destroy()
		end
	end
	targetRoot.AssemblyLinearVelocity = Vector3.zero
	local startPos = targetRoot.Position
	local worldRP = buildWorldRayParams({ attacker, target })

	task.spawn(function()
		local started = os.clock()
		local firstStep = true
		while target.Parent and targetRoot.Parent and attacker.Parent and attackerRoot.Parent do
			local elapsed = os.clock() - started
			local tgtHum = target:FindFirstChildOfClass("Humanoid")
			if not tgtHum or tgtHum.Health <= 0 or target:GetAttribute("GrabLocked") == true then
				break
			end
			if StateManager.GetState(target) == Constants.States.Ragdolled then
				break
			end
			-- Se outra skill/explosão aplicar velocidade externa forte durante a subida, libera imediatamente
			if not firstStep and targetRoot.AssemblyLinearVelocity.Magnitude > 24 then
				break
			end
			firstStep = false

			local alpha = math.clamp(elapsed / moveDuration, 0, 1)
			local eased = 1 - (1 - alpha) ^ 3

			local curAttPos = attackerRoot.Position
			local rawFwd = Vector3.new(attackerRoot.CFrame.LookVector.X, 0, attackerRoot.CFrame.LookVector.Z)
			local fwd = if rawFwd.Magnitude > 0.05 then rawFwd.Unit else fallbackFwd

			local frontDist = 3.8
			local wallHit = Workspace:Raycast(curAttPos, fwd * (frontDist + 1.2), worldRP)
			if wallHit then
				frontDist = math.max(1.8, wallHit.Distance - 1.4)
			end

			local predictedY = startPos.Y + (predictedApexY - startPos.Y) * eased
			local liveBlend = math.clamp((elapsed - 0.08) / math.max(0.08, moveDuration - 0.08), 0, 1)
			local desiredY = predictedY * (1 - liveBlend) + curAttPos.Y * liveBlend

			local targetGoal = Vector3.new(curAttPos.X + fwd.X * frontDist, desiredY, curAttPos.Z + fwd.Z * frontDist)
			local posXZ = Vector3.new(
				startPos.X + (targetGoal.X - startPos.X) * eased,
				desiredY,
				startPos.Z + (targetGoal.Z - startPos.Z) * eased
			)

			local lookAtAtt = Vector3.new(curAttPos.X, posXZ.Y, curAttPos.Z)
			if (lookAtAtt - posXZ).Magnitude > 0.1 then
				targetRoot.CFrame = CFrame.lookAt(posXZ, lookAtAtt)
			else
				targetRoot.CFrame = CFrame.new(posXZ)
			end
			targetRoot.AssemblyLinearVelocity = Vector3.zero

			if alpha >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
	end)
end

local function executeAirUptiltRise(
	attacker: Model,
	attackerRoot: BasePart,
	target: Model,
	targetRoot: BasePart,
	flatFwd: Vector3,
	vfxRemote: RemoteEvent,
	liftAttackerToo: boolean,
	sharedApexY: number?
): number
	local riseTime = 0.22
	local followMoveTime = 0.30
	local attackerApexY = sharedApexY
	if not attackerApexY then
		local riseDist = measureCeilingClearance(attackerRoot, { attacker, target }, Constants.Combat.AirUptiltHeight)
		attackerApexY = attackerRoot.Position.Y + riseDist
	end
	local attRiseDist = math.max(4.0, attackerApexY - attackerRoot.Position.Y)
	local attRiseSpeed = math.max(66, attRiseDist / riseTime)

	local tgtHum = target:FindFirstChildOfClass("Humanoid")
	local targetIsPlayer = Players:GetPlayerFromCharacter(target) ~= nil
	CombatUtils.SetAirSuspend(target, 1.50, false, 0.50)

	if not targetIsPlayer then
		if tgtHum and tgtHum.Health > 0 then
			tgtHum:ChangeState(Enum.HumanoidStateType.Freefall)
		end
		-- No Combo Aéreo 1, move o inimigo/NPC/dummy manualmente até a altura exata e à frente do atacante (sem BodyVelocity de lançamento)
		moveTargetAlongUptilt(attacker, attackerRoot, target, targetRoot, attackerApexY, flatFwd, followMoveTime)
	end

	if liftAttackerToo then
		local attHum = attacker:FindFirstChildOfClass("Humanoid")
		local attackerIsPlayer = Players:GetPlayerFromCharacter(attacker) ~= nil
		CombatUtils.SetAirSuspend(attacker, 1.50, false, 0.50)

		if not attackerIsPlayer then
			if attHum and attHum.Health > 0 then
				attHum:ChangeState(Enum.HumanoidStateType.Freefall)
			end
			local oldAttRise = attackerRoot:FindFirstChild("UptiltRiseBV")
			if oldAttRise then
				oldAttRise:Destroy()
			end
			local attRiseBV = Instance.new("BodyVelocity")
			attRiseBV.Name = "UptiltRiseBV"
			attRiseBV.MaxForce = Vector3.new(0, 1e5, 0)
			attRiseBV.Velocity = Vector3.new(0, attRiseSpeed, 0)
			attRiseBV.Parent = attackerRoot
			monitorServerUptiltClimb(attacker, attackerRoot, attRiseBV, 0, 0, attRiseSpeed, attackerApexY, riseTime + 0.16)
		end

		vfxRemote:FireAllClients("AirUptilt", {
			Attacker = attacker,
			Target = target,
			TargetApexY = attackerApexY,
			RiseTime = riseTime,
			FollowMoveTime = followMoveTime,
			AttackerRiseSpeed = attRiseSpeed,
		})
	elseif targetIsPlayer then
		vfxRemote:FireAllClients("AirUptilt", {
			Attacker = attacker,
			Target = target,
			TargetApexY = attackerApexY,
			RiseTime = riseTime,
			FollowMoveTime = followMoveTime,
			AttackerRiseSpeed = attRiseSpeed,
		})
	end

	return attackerApexY
end

local function queryHitbox(attacker: Model, size: Vector3, offset: Vector3, vfxRemote: RemoteEvent, isFinisher: boolean): { Model }
	local root = getRoot(attacker)
	if not root then
		return {}
	end

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { attacker }

	local boxCFrame = root.CFrame * CFrame.new(offset)
	HitboxDebugger.EmitBox(
		vfxRemote,
		boxCFrame,
		size,
		if isFinisher then Color3.fromRGB(255, 65, 45) else Color3.fromRGB(255, 225, 50),
		0.18
	)

	local parts = Workspace:GetPartBoundsInBox(boxCFrame, size, overlapParams)

	local hits: { Model } = {}
	local seen: { [Model]: boolean } = {}

	for _, part in parts do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and not seen[model] and CombatUtils.IsHostileTarget(attacker, model) then
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			local targetRoot = getRoot(model)
			if humanoid and humanoid.Health > 0 and targetRoot and not model:GetAttribute("GrabLocked") then
				seen[model] = true
				table.insert(hits, model)
			end
		end
	end

	return hits
end

function CombatService.SetSpaceHeld(player: Player, isHeld: boolean)
	local character = player.Character
	if not character then
		return
	end
	spaceHeldByCharacter[character] = isHeld
end

function CombatService.ExecuteM1(character: Model, vfxRemote: RemoteEvent, isNpc: boolean?, isSpaceHeld: boolean?)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	local curState = StateManager.GetState(character)
	local canDashStrike = not isNpc
		and curState == Constants.States.Dashing
		and character:GetAttribute("DashDirection") == "Forward"
		and (os.clock() - (lastDashClock[character] or 0)) >= 0.12
	if (not canDashStrike and curState ~= Constants.States.Idle)
		or (not StateManager.CanAct(character) and not canDashStrike)
		or character:GetAttribute("GrabLocked")
		or character:GetAttribute("RasenganActive")
	then
		return
	end

	local root = getRoot(character)
	if not root then
		return
	end

	if canDashStrike then
		for _, child in root:GetChildren() do
			if child:IsA("BodyVelocity") then
				child:Destroy()
			end
		end
	end

	if isSpaceHeld ~= nil then
		spaceHeldByCharacter[character] = isSpaceHeld
	end

	local now = os.clock()
	local prevM1 = lastM1Clock[character] or 0
	if now - prevM1 < (Constants.Combat.M1Cooldown - 0.03) then
		return
	end

	local combo = (character:GetAttribute("Combo") :: number?) or 0
	if now - prevM1 > Constants.Combat.ComboResetTime then
		combo = 0
		airComboRouteByCharacter[character] = nil
	end
	if character:GetAttribute("AirComboCleanupHook") ~= true then
		character:SetAttribute("AirComboCleanupHook", true)
		character:GetAttributeChangedSignal("State"):Connect(function()
			local st = StateManager.GetState(character)
			if st == Constants.States.Stunned or st == Constants.States.Ragdolled then
				airComboRouteByCharacter[character] = nil
			end
		end)
		character.Destroying:Connect(function()
			spaceHeldByCharacter[character] = nil
			airComboRouteByCharacter[character] = nil
			lastM1Clock[character] = nil
			lastDashClock[character] = nil
			hitPullTokens[character] = nil
		end)
	end

	combo += 1
	local comboStep = combo
	local isFinisher = combo >= Constants.Combat.MaxCombo
	if isFinisher then
		combo = 0
	end

	lastM1Clock[character] = now
	character:SetAttribute("Combo", combo)

	if combo > 0 then
		task.delay(Constants.Combat.ComboResetTime, function()
			if character.Parent and lastM1Clock[character] == now then
				character:SetAttribute("Combo", 0)
				airComboRouteByCharacter[character] = nil
			end
		end)
	end

	local wasYujiSprinting = not isNpc
		and character:GetAttribute("CharacterId") == "Yuji"
		and character:GetAttribute("YujiSprinting") == true
	if wasYujiSprinting then
		character:SetAttribute("YujiSprinting", false)
	end

	local pressingSpaceStart = (isSpaceHeld == true) or (spaceHeldByCharacter[character] == true)
	local inUptiltStart = airComboRouteByCharacter[character] == true
	local isAttackerAirStart = (character:GetAttribute("AirSuspended") == true) or StateManager.IsCharacterAirborne(character)
	local swingVariant = "Normal"
	if not isNpc and not wasYujiSprinting then
		if (comboStep == 1 or comboStep == 2) and pressingSpaceStart and not inUptiltStart and not isAttackerAirStart then
			swingVariant = "Uptilt"
		elseif isFinisher and (inUptiltStart or isAttackerAirStart) then
			swingVariant = "AirSlam"
		elseif isFinisher and pressingSpaceStart and not inUptiltStart and not isAttackerAirStart then
			swingVariant = "HighLauncher"
		end
	end

	local attackDuration = if isFinisher then Constants.Combat.M1Endlag else Constants.Combat.M1Cooldown
	local lockDuration = if isFinisher then attackDuration else (attackDuration + 0.34)
	character:SetAttribute("M1LockUntil", now + lockDuration)
	StateManager.SetState(character, Constants.States.Attacking, attackDuration)

	task.delay(lockDuration + 0.02, function()
		if character.Parent and lastM1Clock[character] == now then
			character:SetAttribute("M1LockUntil", nil)
			if StateManager.GetState(character) == Constants.States.Idle then
				local h = character:FindFirstChildOfClass("Humanoid")
				if h and h.Health > 0 then
					h.JumpPower = 50
				end
			end
		end
	end)

	-- Assistência sutil de alinhamento + avanço do M1 para encaixar combos corpo a corpo com precisão
	if not isNpc then
		if character:GetAttribute("RotationLocked") ~= true then
			local assistTarget = getNearestAssistTarget(character, root, 7.2)
			local tRoot = if assistTarget then getRoot(assistTarget) else nil
			if tRoot then
				local flatT = Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z)
				if (flatT - root.Position).Magnitude > 0.35 then
					root.CFrame = CFrame.lookAt(root.Position, flatT)
				end
			end
		end

		local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flatLook.Magnitude > 0.05 then
			local lunge = Instance.new("BodyVelocity")
			lunge.MaxForce = Vector3.new(5.5e4, 0, 5.5e4)
			local spd = if wasYujiSprinting then 64 elseif isFinisher then 22 else 11
			lunge.Velocity = flatLook.Unit * spd
			lunge.Parent = root
			Debris:AddItem(lunge, if wasYujiSprinting then 0.16 else 0.10)
		end
	end

	vfxRemote:FireAllClients("M1Swing", {
		Attacker = character,
		ComboStep = comboStep,
		Finisher = isFinisher,
		Variant = swingVariant,
	})
	if wasYujiSprinting then
		vfxRemote:FireAllClients("Dash", {
			Character = character,
			Direction = "Forward",
		})
	end

	local hitDelay = if isFinisher then 0.22 elseif wasYujiSprinting then 0.11 else 0.08
	task.delay(hitDelay, function()
		if not character.Parent or StateManager.GetState(character) ~= Constants.States.Attacking then
			return
		end
		local currentRoot = getRoot(character)
		if not currentRoot then
			return
		end

		local isYuji = character:GetAttribute("CharacterId") == "Yuji"
		local damageMult = CombatUtils.GetDamageMultiplier(character)
		local pressingSpace = (isSpaceHeld == true)
			or (spaceHeldByCharacter[character] == true)
			or swingVariant == "Uptilt"
			or swingVariant == "HighLauncher"
		local inUptiltRoute = airComboRouteByCharacter[character] == true
		local isAttackerAirborne = (character:GetAttribute("AirSuspended") == true) or StateManager.IsCharacterAirborne(character)
		local flatFwdRaw = Vector3.new(currentRoot.CFrame.LookVector.X, 0, currentRoot.CFrame.LookVector.Z)
		local fwdUnit = if flatFwdRaw.Magnitude > 0.05 then flatFwdRaw.Unit else Vector3.new(0, 0, -1)

		local m1BoxSize = if inUptiltRoute or isAttackerAirborne
			then Vector3.new(6.2, 7.4, 6.8)
			else Constants.Combat.M1HitboxSize
		local hits = CombatUtils.SortAndFilterDefenseBarriers(
			currentRoot.Position,
			queryHitbox(character, m1BoxSize, Constants.Combat.M1HitboxOffset, vfxRemote, isFinisher)
		)

		local didUptilt = false
		local uptiltApexY: number? = nil
		local didAirSlam = false
		for _, target in hits do
			CombatUtils.NotifyDefenseCloneHit(target, if isFinisher then 0.25 else nil)
			local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
			local targetRoot = getRoot(target)
			if not targetHumanoid or not targetRoot then
				continue
			end

			if CombatUtils.TryTriggerSuperSpeedDodge(currentRoot, target, vfxRemote, false) then
				continue
			end

			local baseDamage = if isFinisher then Constants.Combat.M1FinisherDamage else Constants.Combat.M1Damage
			local damage = baseDamage * damageMult
			local knockDir = currentRoot.CFrame.LookVector

			if CombatUtils.IsBlockingAttack(currentRoot, target, targetRoot) then
				local blockedDmg = CombatUtils.ApplyBlockedDamage(targetHumanoid, damage, isFinisher)
				if isFinisher then
					targetRoot.AssemblyLinearVelocity = Vector3.zero
					StateManager.SetState(target, Constants.States.Stunned, 1.5, true)
					vfxRemote:FireAllClients("GuardBreak", {
						Attacker = character,
						Target = target,
						Damage = blockedDmg,
						Duration = 1.5,
					})
				else
					vfxRemote:FireAllClients("BlockedHit", {
						Attacker = character,
						Target = target,
						Damage = blockedDmg,
					})
				end
				continue
			end

			local bfTriggered = false
			if isYuji then
				local bfChance = if wasYujiSprinting then 0.15 else 0.05
				if math.random() < bfChance then
					bfTriggered = true
					damage *= 2
				end
			end

			targetHumanoid:TakeDamage(damage)
			local isTargetAirborne = (target:GetAttribute("AirSuspended") == true) or StateManager.IsCharacterAirborne(target)
			local targetWasRagdolled = StateManager.GetState(target) == Constants.States.Ragdolled

			-- 1) Combo Aéreo #1: segurar Espaço no 1º ou 2º M1 ergue atacante + inimigo à altura do pulo duplo
			if not isNpc and (comboStep == 1 or comboStep == 2) and pressingSpace and not inUptiltRoute and not isAttackerAirborne and not wasYujiSprinting then
				airComboRouteByCharacter[character] = true
				StateManager.SetState(target, Constants.States.Stunned, 0.88, targetWasRagdolled)
				uptiltApexY = executeAirUptiltRise(character, currentRoot, target, targetRoot, fwdUnit, vfxRemote, not didUptilt, uptiltApexY)
				didUptilt = true

				vfxRemote:FireAllClients("M1Hit", {
					Attacker = character,
					Target = target,
					Damage = damage,
					Finisher = false,
					Uptilt = true,
				})
				if bfTriggered then
					vfxRemote:FireAllClients("BlackFlashHit", {
						Attacker = character,
						Target = target,
						Damage = damage,
						Critical = true,
					})
				end
			-- 2) Final do 1º Combo Aéreo (5º M1 no ar): Slam diagonal para o chão com Ragdoll + impacto
			elseif isFinisher and (inUptiltRoute or isAttackerAirborne or isTargetAirborne or didAirSlam) then
				airComboRouteByCharacter[character] = nil
				if not didAirSlam then
					didAirSlam = true
					CombatUtils.SetAirSuspend(character, 0.42, true, 0.08)
				end
				local slamDir = (fwdUnit * 0.60 + Vector3.new(0, -0.80, 0)).Unit
				applyKnockback(targetRoot, slamDir, 86, 0, 0.22, {
					Ragdoll = true,
					RagdollDuration = 2.50,
					ForceBreak = true,
				})
				monitorGroundSlamImpact(character, target, targetRoot, slamDir, vfxRemote)

				if bfTriggered then
					vfxRemote:FireAllClients("BlackFlashHit", {
						Attacker = character,
						Target = target,
						Damage = damage,
						Critical = true,
					})
				else
					vfxRemote:FireAllClients("M1Hit", {
						Attacker = character,
						Target = target,
						Damage = damage,
						Finisher = true,
						AirSlam = true,
					})
				end
				vfxRemote:FireAllClients("AirSlamStart", {
					Attacker = character,
					Target = target,
				})
			-- 3) 2º Combo Aéreo (segurar Espaço do 3º em diante -> 5º M1 lança o alvo reto para cima ao dobro da altura em Ragdoll, ficando no chão)
			elseif isFinisher and not inUptiltRoute and not isAttackerAirborne and not isNpc and pressingSpace then
				airComboRouteByCharacter[character] = nil
				targetRoot.AssemblyLinearVelocity = Vector3.zero
				applyKnockback(targetRoot, Vector3.new(0, 1, 0), 0, 98, 0.16, {
					Ragdoll = true,
					RagdollDuration = 2.65,
					ForceBreak = true,
				})
				if bfTriggered then
					vfxRemote:FireAllClients("BlackFlashHit", {
						Attacker = character,
						Target = target,
						Damage = damage,
						Critical = true,
					})
				else
					vfxRemote:FireAllClients("M1Hit", {
						Attacker = character,
						Target = target,
						Damage = damage,
						Finisher = true,
						HighLauncher = true,
					})
				end
				vfxRemote:FireAllClients("AirLauncher", {
					Attacker = character,
					Target = target,
				})
			-- 4) Finisher normal no chão (5º M1 comum -> repulsão curta na distância das skills com dash para combo extender)
			elseif isFinisher then
				airComboRouteByCharacter[character] = nil
				applyKnockback(
					targetRoot,
					fwdUnit,
					if bfTriggered then 38 else 32,
					if bfTriggered then 14 else 12,
					0.15,
					{ Ragdoll = true, RagdollDuration = 2.25, ForceBreak = true }
				)
				if bfTriggered then
					vfxRemote:FireAllClients("BlackFlashHit", {
						Attacker = character,
						Target = target,
						Damage = damage,
						Critical = true,
					})
				else
					vfxRemote:FireAllClients("M1Hit", {
						Attacker = character,
						Target = target,
						Damage = damage,
						Finisher = true,
					})
				end
			-- 5) M1 normal #1..#4 (no chão ou estendendo combo no ar): Stun firme + gravidade 0 se no ar
			else
				local stun = Constants.Combat.M1StunDuration
				StateManager.SetState(
					target,
					Constants.States.Stunned,
					if bfTriggered then math.max(stun, 0.78) else stun,
					targetWasRagdolled
				)

				local airActive = isAttackerAirborne or isTargetAirborne or inUptiltRoute
				local punchPlaneY = currentRoot.Position.Y + Constants.Combat.M1HitboxOffset.Y
				if airActive then
					CombatUtils.SetAirSuspend(character, 0.92, true, 0.12)
					CombatUtils.SetAirSuspend(target, 0.95, true, 0.12)
					applyLightHitPlanePull(target, targetRoot, punchPlaneY)
					applyKnockback(targetRoot, fwdUnit, if bfTriggered then 16 else 6, 0, 0.12, {
						Ragdoll = false,
						KeepAirSuspend = true,
					})
				else
					applyLightHitPlanePull(target, targetRoot, punchPlaneY)
					applyKnockback(
						targetRoot,
						knockDir,
						if bfTriggered then 24 else 7,
						if bfTriggered then 6 else 0,
						0.14,
						{ Ragdoll = false }
					)
				end

				if bfTriggered then
					vfxRemote:FireAllClients("BlackFlashHit", {
						Attacker = character,
						Target = target,
						Damage = damage,
						Critical = true,
					})
				else
					vfxRemote:FireAllClients("M1Hit", {
						Attacker = character,
						Target = target,
						Damage = damage,
						Finisher = false,
					})
				end
			end
		end

		if isFinisher then
			airComboRouteByCharacter[character] = nil
		end
	end)
end

function CombatService.HandleM1(player: Player, vfxRemote: RemoteEvent, isSpaceHeld: boolean?)
	local character = player.Character
	if not character or character:GetAttribute("RasenganActive") then
		return
	end
	CombatService.ExecuteM1(character, vfxRemote, false, isSpaceHeld)
end

function CombatService.SetBlocking(player: Player, isBlocking: boolean)
	local character = player.Character
	if not character then
		return
	end

	local currentState = StateManager.GetState(character)
	if isBlocking then
		if not character:GetAttribute("GrabLocked") and not character:GetAttribute("RasenganActive") and StateManager.CanAct(character) then
			StateManager.SetState(character, Constants.States.Blocking)
		end
	else
		if currentState == Constants.States.Blocking then
			StateManager.SetState(character, Constants.States.Idle)
		end
	end
end

function CombatService.HandleDash(player: Player, moveDirection: Vector3, vfxRemote: RemoteEvent)
	local character = player.Character
	if not character or character:GetAttribute("RasenganActive") then
		return
	end

	local state = StateManager.GetState(character)
	if state ~= Constants.States.Idle and state ~= Constants.States.Blocking then
		return
	end

	local root = getRoot(character)
	if not root then
		return
	end

	local now = os.clock()
	local prevDash = lastDashClock[character] or 0
	if now - prevDash < Constants.Movement.DashCooldown then
		return
	end
	lastDashClock[character] = now

	local flatDir = Vector3.new(moveDirection.X, 0, moveDirection.Z)
	if flatDir.Magnitude < 0.05 then
		-- Quando o jogador está 100% parado, o dash padrão é a esquiva para trás
		flatDir = -Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	flatDir = flatDir.Unit

	local localDir = root.CFrame:VectorToObjectSpace(flatDir)
	local dashDir = "Forward"
	if math.abs(localDir.X) > math.abs(localDir.Z) then
		dashDir = if localDir.X < 0 then "Left" else "Right"
	elseif localDir.Z > 0.35 then
		dashDir = "Back"
	end

	character:SetAttribute("DashDirection", dashDir)
	StateManager.SetState(character, Constants.States.Dashing, Constants.Movement.DashDuration)

	local bodyVelocity = Instance.new("BodyVelocity")
	bodyVelocity.MaxForce = Vector3.new(1e5, 0, 1e5)
	bodyVelocity.Velocity = flatDir * Constants.Movement.DashSpeed
	bodyVelocity.Parent = root
	Debris:AddItem(bodyVelocity, Constants.Movement.DashDuration)

	vfxRemote:FireAllClients("Dash", { Character = character, Direction = dashDir })
end

function CombatService.SpawnTrainingDummy(position: Vector3, mode: string?, vfxRemote: RemoteEvent?)
	local dummyMode = mode or "Idle"
	local dummy = RigBuilder.CreateCharacterRig(nil, "Dummy", "Default")
	dummy.Name = if dummyMode == "Attacking"
		then "AttackingDummy"
		elseif dummyMode == "Blocking" then "BlockingDummy"
		elseif dummyMode == "Walking" then "WalkingDummy"
		elseif dummyMode == "Projectile" then "ProjectileDummy"
		elseif dummyMode == "Combo" then "ComboDummy"
		else "TrainingDummy"

	local lookTarget = if dummyMode == "Projectile"
		then Vector3.new(position.X + 10, position.Y, position.Z)
		elseif dummyMode == "Combo" then Vector3.new(position.X - 10, position.Y, position.Z)
		else Vector3.new(position.X, position.Y, position.Z + 10)
	local spawnCF = CFrame.lookAt(position, lookTarget)
	dummy:PivotTo(spawnCF)
	dummy.Parent = Workspace

	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayName = if dummyMode == "Attacking"
			then "Dummy Atacante (M1)"
			elseif dummyMode == "Blocking" then "Dummy Defendendo"
			elseif dummyMode == "Walking" then "Dummy Andando"
			elseif dummyMode == "Projectile" then "Dummy Projétil"
			elseif dummyMode == "Combo" then "Dummy Combo (Grab)"
			else "Dummy de Treino"
		humanoid.MaxHealth = Constants.DefaultMaxHealth
		humanoid.Health = Constants.DefaultMaxHealth

		-- Regenera vida após parar de tomar dano para treino contínuo
		local lastDamaged = 0
		humanoid.HealthChanged:Connect(function(newHealth)
			if newHealth <= 0 then
				task.delay(2.5, function()
					dummy:Destroy()
					CombatService.SpawnTrainingDummy(position, dummyMode, vfxRemote)
				end)
				return
			end

			lastDamaged = os.clock()
			local snapshot = lastDamaged
			task.delay(4, function()
				if dummy.Parent and snapshot == lastDamaged and humanoid.Health > 0 then
					humanoid.Health = humanoid.MaxHealth
				end
			end)
		end)
	end

	StateManager.InitCharacter(dummy, "Dummy")

	if dummyMode == "Blocking" then
		StateManager.SetState(dummy, Constants.States.Blocking)
		-- Volta a bloquear automaticamente após acabar o stun de quebra de defesa
		dummy:GetAttributeChangedSignal("State"):Connect(function()
			if dummy.Parent and StateManager.GetState(dummy) == Constants.States.Idle then
				task.defer(function()
					if dummy.Parent and StateManager.GetState(dummy) == Constants.States.Idle then
						StateManager.SetState(dummy, Constants.States.Blocking)
					end
				end)
			end
		end)
	elseif dummyMode == "Attacking" and vfxRemote then
		task.spawn(function()
			task.wait(1.0)
			while dummy.Parent do
				local hum = dummy:FindFirstChildOfClass("Humanoid")
				if not hum or hum.Health <= 0 then
					break
				end
				if StateManager.CanAct(dummy) then
					CombatService.ExecuteM1(dummy, vfxRemote, true)
				end
				task.wait(0.15)
			end
		end)
	elseif dummyMode == "Walking" then
		-- Patrulha contínua de ida e volta bem antes das bordas da arena/void (raio máximo seguro = 48 studs)
		task.spawn(function()
			local pointA = Vector3.new(-28, 3, 18)
			local pointB = Vector3.new(28, 3, 18)
			local headingToB = true
			while dummy.Parent do
				local hum = dummy:FindFirstChildOfClass("Humanoid")
				local dRoot = getRoot(dummy)
				if not hum or hum.Health <= 0 or not dRoot then
					break
				end

				-- Segurança: se cair abaixo do piso por algum motivo, retorna ao spawn seguro
				if dRoot.Position.Y < -6 then
					dummy:PivotTo(CFrame.new(position))
					dRoot.AssemblyLinearVelocity = Vector3.zero
				end

				if StateManager.GetState(dummy) == Constants.States.Idle then
					hum.WalkSpeed = 16
					local flatDistFromCenter = Vector3.new(dRoot.Position.X, 0, dRoot.Position.Z).Magnitude
					local dest: Vector3
					if flatDistFromCenter >= 48 then
						-- Foi empurrado perto do limite do mapa: retorna imediatamente ao centro da trilha antes de chegar na borda
						dest = Vector3.new(0, 3, 18)
					else
						dest = if headingToB then pointB else pointA
						local toDest = Vector3.new(dest.X - dRoot.Position.X, 0, dest.Z - dRoot.Position.Z)
						if toDest.Magnitude <= 3.5 then
							headingToB = not headingToB
							dest = if headingToB then pointB else pointA
						end
					end
					hum:MoveTo(dest)
				end
				task.wait(0.22)
			end
		end)
	elseif dummyMode == "Projectile" and vfxRemote then
		local aimDir = (lookTarget - position).Unit
		task.spawn(function()
			task.wait(1.2)
			while dummy.Parent do
				local hum = dummy:FindFirstChildOfClass("Humanoid")
				local dRoot = getRoot(dummy)
				if not hum or hum.Health <= 0 or not dRoot then
					break
				end

				if dRoot.Position.Y < -6 or (StateManager.CanAct(dummy) and (dRoot.Position - position).Magnitude > 3.5) then
					dummy:PivotTo(spawnCF)
					dRoot.AssemblyLinearVelocity = Vector3.zero
				end

				if StateManager.CanAct(dummy) and not dummy:GetAttribute("GrabLocked") then
					dRoot.CFrame = CFrame.lookAt(dRoot.Position, dRoot.Position + aimDir)
					local castDur = 0.56
					local windupTime = 0.20
					StateManager.SetState(dummy, Constants.States.Attacking, castDur)
					vfxRemote:FireAllClients("SkillCast", {
						Character = dummy,
						SkillId = "KiBarrage",
						Duration = castDur,
						Windup = windupTime,
					})

					task.wait(windupTime)
					if dummy.Parent and hum.Health > 0 and StateManager.GetState(dummy) == Constants.States.Attacking then
						local curRoot = getRoot(dummy)
						if curRoot then
							local startPos = curRoot.Position + aimDir * 2.2 + Vector3.new(0, 0.35, 0)
							local dist = 36
							local flyDur = 0.44
							local dmg = 6

							local function spawnDummyKi(ownerChar: Model, origLauncher: Model?, origPos: Vector3, dirVec: Vector3, reflectCount: number)
								local projId = ProjectileService.NextId("DummyKiShot")
								vfxRemote:FireAllClients("KiShot", {
									ProjId = projId,
									Attacker = ownerChar,
									StartPos = origPos,
									AimDir = dirVec,
									Distance = dist,
									Duration = flyDur,
									Kaioken = reflectCount > 0,
								})

								ProjectileService.Spawn({
									Id = projId,
									Owner = ownerChar,
									OriginalLauncher = origLauncher or ownerChar,
									SkillId = "KiBarrage",
									-- Projétil de ENERGIA (Ki): pode ser apagado pelo Corte Antimagia ou refletido pela Skill 4 do Asta
									Category = CombatUtils.DamageCategories.MagicEnergy,
									IsAntiMagic = false,
									ReflectCount = reflectCount,
									Origin = origPos,
									Direction = dirVec,
									Speed = dist / flyDur,
									MaxDistance = dist,
									HitboxSize = Vector3.new(4.4, 4.4, 5.2),
									ClashRadius = 2.6,
									DebugColor = Color3.fromRGB(255, 200, 60),
									Damage = dmg,
									GuardBreak = false,
									StunDuration = 0.35,
									Heavy = false,
									PushHoriz = 14,
									PushUp = 0,
									PushDur = 0.18,
									CheckWorld = true,
									VfxRemote = vfxRemote,
									ApplyPushFn = function(tRoot, pDir, horiz, up)
										applyKnockback(tRoot, pDir, horiz, up)
									end,
									OnReflect = function(defender, reflectOrigin, reflectDir, nextReflect, originalLauncher)
										spawnDummyKi(defender, originalLauncher, reflectOrigin, reflectDir, nextReflect)
									end,
								})
							end

							spawnDummyKi(dummy, dummy, startPos, aimDir, 0)
						end
					end
					task.wait(1.35)
				else
					task.wait(0.15)
				end
			end
		end)
	elseif dummyMode == "Combo" and vfxRemote then
		local aimDir = (lookTarget - position).Unit
		task.spawn(function()
			task.wait(1.5)
			while dummy.Parent do
				local hum = dummy:FindFirstChildOfClass("Humanoid")
				local dRoot = getRoot(dummy)
				if not hum or hum.Health <= 0 or not dRoot then
					break
				end

				if dRoot.Position.Y < -6 or (StateManager.CanAct(dummy) and (dRoot.Position - position).Magnitude > 3.5) then
					dummy:PivotTo(spawnCF)
					dRoot.AssemblyLinearVelocity = Vector3.zero
				end

				if StateManager.CanAct(dummy) and not dummy:GetAttribute("GrabLocked") then
					dRoot.CFrame = CFrame.lookAt(dRoot.Position, dRoot.Position + aimDir)
					local windupTime = 0.24
					local recoveryTime = 0.24
					StateManager.SetState(dummy, Constants.States.Attacking, windupTime + recoveryTime + 0.1)

					vfxRemote:FireAllClients("SkillCast", {
						Character = dummy,
						SkillId = "CursedRush",
						Duration = windupTime + recoveryTime,
						Windup = windupTime,
					})

					local bv = Instance.new("BodyVelocity")
					bv.Name = "ComboDummyLungeBV"
					bv.MaxForce = Vector3.new(1e5, 0, 1e5)
					bv.Velocity = aimDir * 24
					bv.Parent = dRoot

					local hbOffset = CFrame.new(0, 0, -3.5)
					local hbSize = Vector3.new(6.8, 6.8, 7.6)
					local hbPart = Instance.new("Part")
					hbPart.Size = hbSize
					hbPart.Transparency = 1
					hbPart.CanCollide = false
					hbPart.CanQuery = false
					hbPart.CanTouch = false
					hbPart.Massless = true
					hbPart.CFrame = dRoot.CFrame * hbOffset
					hbPart.Parent = dummy

					local weld = Instance.new("WeldConstraint")
					weld.Part0 = dRoot
					weld.Part1 = hbPart
					weld.Parent = hbPart

					HitboxDebugger.EmitAttached(vfxRemote, dRoot, hbOffset, hbSize, "Block", Color3.fromRGB(55, 200, 255), windupTime, "ComboDummy")

					local hitTarget: Model? = nil
					local op = OverlapParams.new()
					op.FilterType = Enum.RaycastFilterType.Exclude
					op.FilterDescendantsInstances = { dummy }

					local t0 = os.clock()
					while (os.clock() - t0) < windupTime do
						if not dummy.Parent or hum.Health <= 0 or StateManager.GetState(dummy) ~= Constants.States.Attacking then
							break
						end
						local parts = Workspace:GetPartsInPart(hbPart, op)
						local found = CombatUtils.FindPriorityEnemyFromParts(parts, dummy, dRoot.Position, isPlayerOrClone)
						if found then
							hitTarget = found
							break
						end
						task.wait(0.02)
					end

					hbPart:Destroy()
					HitboxDebugger.ClearAttached(vfxRemote, dRoot, "ComboDummy")
					if bv.Parent then
						bv:Destroy()
					end

					if dummy.Parent and hum.Health > 0 and StateManager.GetState(dummy) == Constants.States.Attacking and hitTarget then
						local tHum = hitTarget:FindFirstChildOfClass("Humanoid")
						local tRoot = getRoot(hitTarget)
						if tHum and tHum.Health > 0 and tRoot then
							if CombatUtils.IsBlockingAttack(dRoot, hitTarget, tRoot) then
								vfxRemote:FireAllClients("GuardBreak", {
									Attacker = dummy,
									Target = hitTarget,
									Damage = 0,
									Duration = 1.5,
								})
							end

							dummy:SetAttribute("GrabLocked", true)
							hitTarget:SetAttribute("GrabLocked", true)

							local originCF = CFrame.lookAt(dRoot.Position, dRoot.Position + aimDir)
							local victimStartCF = tRoot.CFrame
							local finisherTime = GrabPaths.CursedRushFinisherTime
							local totalDur = GrabPaths.CursedRushTotalDuration

							local prevDummyAR = hum.AutoRotate
							local prevTgtAR = tHum.AutoRotate
							hum.AutoRotate = false
							tHum.AutoRotate = false

							dRoot.AssemblyLinearVelocity = Vector3.zero
							tRoot.AssemblyLinearVelocity = Vector3.zero
							dRoot.Anchored = true
							tRoot.Anchored = true
							dRoot.CFrame = originCF

							StateManager.SetState(dummy, Constants.States.Attacking, totalDur + 0.15)
							StateManager.SetState(hitTarget, Constants.States.Stunned, finisherTime + 1.1)

							vfxRemote:FireAllClients("GrabCutscene", {
								Attacker = dummy,
								Target = hitTarget,
								SkillId = "CursedRush",
								OriginCF = originCF,
								VictimStartCF = victimStartCF,
								ExplosionTime = finisherTime,
								Duration = totalDur,
							})

							local grabStart = os.clock()
							local hitMask = { false, false, false }
							local comboDone = false
							while not comboDone do
								local elapsed = os.clock() - grabStart
								if not dummy.Parent or not hitTarget.Parent or hum.Health <= 0 then
									comboDone = true
									break
								end
								if dRoot.Parent then
									dRoot.CFrame = originCF
									dRoot.AssemblyLinearVelocity = Vector3.zero
								end

								local schedule = {
									{ T = 0.45, Dmg = 2, Heavy = false },
									{ T = 0.78, Dmg = 2, Heavy = false },
									{ T = finisherTime, Dmg = 4, Heavy = true },
								}
								for i, beat in schedule do
									if not hitMask[i] and elapsed >= beat.T then
										hitMask[i] = true
										if tHum.Parent and tHum.Health > 0 then
											if not beat.Heavy and tHum.Health > 1 then
												tHum:TakeDamage(math.min(beat.Dmg, tHum.Health - 1))
											elseif beat.Heavy then
												tHum:TakeDamage(beat.Dmg)
											end
										end
										vfxRemote:FireAllClients("SkillHit", {
											Attacker = dummy,
											Target = hitTarget,
											SkillId = "CursedRush",
											Damage = beat.Dmg,
											Heavy = beat.Heavy,
										})
									end
								end

								if elapsed < finisherTime then
									if tRoot.Parent then
										tRoot.CFrame = GrabPaths.GetCursedRushVictimCFrame(originCF, elapsed, victimStartCF)
										tRoot.AssemblyLinearVelocity = Vector3.zero
									end
								else
									if hitTarget:GetAttribute("GrabLocked") then
										hitTarget:SetAttribute("GrabLocked", nil)
										if tHum.Parent then
											tHum.AutoRotate = prevTgtAR
										end
										if tRoot.Parent then
											tRoot.Anchored = false
											applyKnockback(tRoot, aimDir, 44, 16, 0.18, {
												Ragdoll = true,
												RagdollDuration = 2.15,
												ForceBreak = true,
											})
										end
									end
									if elapsed >= totalDur then
										comboDone = true
									end
								end
								RunService.Heartbeat:Wait()
							end

							if hitTarget.Parent and hitTarget:GetAttribute("GrabLocked") then
								hitTarget:SetAttribute("GrabLocked", nil)
								if tHum.Parent then
									tHum.AutoRotate = prevTgtAR
								end
								if tRoot.Parent then
									tRoot.Anchored = false
								end
							end
							if dummy.Parent then
								dummy:SetAttribute("GrabLocked", nil)
								if hum.Parent then
									hum.AutoRotate = prevDummyAR
								end
								if dRoot.Parent then
									dRoot.Anchored = false
									dRoot.AssemblyLinearVelocity = Vector3.zero
									dummy:PivotTo(spawnCF)
								end
								StateManager.SetState(dummy, Constants.States.Idle)
							end
						end
					elseif dummy.Parent and hum.Health > 0 then
						vfxRemote:FireAllClients("SkillStop", {
							Character = dummy,
							SkillId = "CursedRush",
							Recovery = recoveryTime,
						})
						task.wait(recoveryTime)
						if dummy.Parent then
							dummy:PivotTo(spawnCF)
							dRoot.AssemblyLinearVelocity = Vector3.zero
							StateManager.SetState(dummy, Constants.States.Idle)
						end
					end

					task.wait(2.1)
				else
					task.wait(0.15)
				end
			end
		end)
	end
end

return CombatService
