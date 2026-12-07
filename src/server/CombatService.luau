--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local CombatData = require(Shared:WaitForChild("CombatData"))
local GrabPaths = require(Shared:WaitForChild("GrabPaths"))
local CharacterRegistry = require(Shared:WaitForChild("Characters"))
local Localization = require(Shared:WaitForChild("Localization"))
local StateManager = require(script.Parent:WaitForChild("StateManager"))
local CombatUtils = require(script.Parent:WaitForChild("CombatUtils"))
local ProjectileService = require(script.Parent:WaitForChild("ProjectileService"))
local RigBuilder = require(script.Parent:WaitForChild("RigBuilder"))
local AnimeAppearance = require(script.Parent:WaitForChild("AnimeAppearance"))
local HitboxDebugger = require(script.Parent:WaitForChild("HitboxDebugger"))
local DestructionService = require(script.Parent:WaitForChild("DestructionService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local StatusEffectService = require(script.Parent:WaitForChild("StatusEffectService"))
local WorldCache = require(script.Parent:WaitForChild("WorldCache"))

type ActiveSwingState = {
	StartedAt: number,
	ActiveStart: number,
	ActiveEnd: number,
	Direction: Vector3,
	ComboStep: number,
	Variant: string,
	Clashed: boolean,
}

local CombatService = {}

local lastM1Clock: { [Model]: number } = {}
local lastDashClock: { [Model]: number } = {}
local lastEvasiveClock: { [Model]: number } = {}
local spaceHeldByCharacter: { [Model]: boolean } = {}
local airComboRouteByCharacter: { [Model]: boolean } = {}
local hitPullTokens: { [Model]: number } = {}
local activeSwingByCharacter: { [Model]: ActiveSwingState } = {}
local lastWallHopClock: { [Model]: number } = {}
local m1LightHitAt: { [Model]: number } = {}
local m1StunImmuneUntil: { [Model]: number } = {}
local m1ClashProtectedUntil: { [Model]: number } = {}
local m1ClashChainCount: { [Model]: number } = {}
local m1ClashLastAt: { [Model]: number } = {}
local m1ClashWindowUntil: { [Model]: number } = {}
local m1ClashPartner: { [Model]: Model } = {}
local jotaroM1StreakByChar: { [Model]: number } = {}
local m1TargetHooked: { [Model]: boolean } = {}
local cooldownShaveHandler: ((Player, number) -> ())? = nil

local function ensureM1TargetCleanup(target: Model)
	if m1TargetHooked[target] then
		return
	end
	m1TargetHooked[target] = true
	target.Destroying:Connect(function()
		m1TargetHooked[target] = nil
		m1LightHitAt[target] = nil
		m1StunImmuneUntil[target] = nil
		m1ClashProtectedUntil[target] = nil
		m1ClashChainCount[target] = nil
		m1ClashLastAt[target] = nil
		m1ClashWindowUntil[target] = nil
		m1ClashPartner[target] = nil
	end)
end

function CombatService.SetCooldownShaveHandler(fn: (Player, number) -> ())
	cooldownShaveHandler = fn
end

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function isHandOrbActive(character: Model): boolean
	return character:GetAttribute("RasenganActive") == true or character:GetAttribute("ChidoriActive") == true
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
	if not hum or hum.Health <= 0 or target:GetAttribute("GrabLocked") == true or target:GetAttribute("SurfacePinned") == true then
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

local function resolveDashDirName(root: BasePart, flatDir: Vector3): string
	local localDir = root.CFrame:VectorToObjectSpace(flatDir)
	if math.abs(localDir.X) > math.abs(localDir.Z) then
		return if localDir.X < 0 then "Left" else "Right"
	elseif localDir.Z > 0.35 then
		return "Back"
	end
	return "Forward"
end

local function queryHitbox(attacker: Model, size: Vector3, offset: Vector3, vfxRemote: RemoteEvent, isFinisher: boolean, emitDebug: boolean?): { Model }
	local root = getRoot(attacker)
	if not root then
		return {}
	end

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { attacker }

	local boxCFrame = root.CFrame * CFrame.new(offset)
	if emitDebug ~= false then
		HitboxDebugger.EmitBox(
			vfxRemote,
			boxCFrame,
			size,
			if isFinisher then Color3.fromRGB(255, 65, 45) else Color3.fromRGB(255, 225, 50),
			0.18
		)
	end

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

local function tryResolveM1Clash(
	attacker: Model,
	attackerRoot: BasePart,
	swingRecord: ActiveSwingState,
	target: Model,
	targetRoot: BasePart,
	fwdUnit: Vector3,
	vfxRemote: RemoteEvent
): boolean
	if swingRecord.Clashed then
		return false
	end
	if swingRecord.Variant == "Uptilt" or swingRecord.Variant == "AirSlam" or swingRecord.Variant == "HighLauncher" then
		return false
	end
	if StateManager.GetState(target) ~= Constants.States.Attacking then
		return false
	end

	local otherSwing = activeSwingByCharacter[target]
	if not otherSwing or otherSwing.Clashed then
		return false
	end
	if otherSwing.Variant == "Uptilt" or otherSwing.Variant == "AirSlam" or otherSwing.Variant == "HighLauncher" then
		return false
	end

	local now = os.clock()
	local inClashChain = (m1ClashProtectedUntil[attacker] or 0) > now or (m1ClashProtectedUntil[target] or 0) > now
	local effectiveWindow = if inClashChain then Constants.Combat.ClashChainWindow else Constants.Combat.ClashWindow

	if now < (otherSwing.ActiveStart - 0.08) or now > (otherSwing.ActiveEnd + 0.08) then
		return false
	end
	if math.abs(otherSwing.ActiveStart - swingRecord.ActiveStart) > effectiveWindow then
		return false
	end

	-- Exige troca frontal (quem está de costas apanha normalmente sem clash)
	local minFacingDot = if inClashChain then 0.0 else 0.10
	if targetRoot.CFrame.LookVector:Dot(-fwdUnit) < minFacingDot then
		return false
	end

	ensureM1TargetCleanup(attacker)
	ensureM1TargetCleanup(target)

	swingRecord.Clashed = true
	otherSwing.Clashed = true
	activeSwingByCharacter[attacker] = nil
	activeSwingByCharacter[target] = nil

	local between = targetRoot.Position - attackerRoot.Position
	local flatAxis = Vector3.new(between.X, 0, between.Z)
	local sepDir = if flatAxis.Magnitude > 0.05 then flatAxis.Unit else fwdUnit

	-- Encadeia até 3 clashes seguidos (ClashWindowUntil = now + 0.38) mantendo ambos livres nos choques 1..2;
	-- no 3º choque consecutivo dispara empurrão deslizante ~14 studs para ambos e encerra a cadeia.
	local prevChainA = if m1ClashPartner[attacker] == target
		and (swingRecord.StartedAt <= (m1ClashWindowUntil[attacker] or 0) or (now - (m1ClashLastAt[attacker] or 0)) <= 0.55)
		then (m1ClashChainCount[attacker] or 0)
		else 0
	local prevChainB = if m1ClashPartner[target] == attacker
		and (otherSwing.StartedAt <= (m1ClashWindowUntil[target] or 0) or (now - (m1ClashLastAt[target] or 0)) <= 0.55)
		then (m1ClashChainCount[target] or 0)
		else 0
	local chainCount = if prevChainA > 0 and prevChainB > 0
		then math.min(3, math.max(prevChainA, prevChainB) + 1)
		else 1
	local isChainBreak = chainCount >= 3
	local windowUntil = now + 0.38

	if isChainBreak then
		m1ClashChainCount[attacker] = nil
		m1ClashChainCount[target] = nil
		m1ClashLastAt[attacker] = nil
		m1ClashLastAt[target] = nil
		m1ClashWindowUntil[attacker] = nil
		m1ClashWindowUntil[target] = nil
		m1ClashPartner[attacker] = nil
		m1ClashPartner[target] = nil
		m1ClashProtectedUntil[attacker] = nil
		m1ClashProtectedUntil[target] = nil
		attacker:SetAttribute("ClashImmuneUntil", nil)
		target:SetAttribute("ClashImmuneUntil", nil)
		attacker:SetAttribute("ClashWindowUntil", nil)
		target:SetAttribute("ClashWindowUntil", nil)
		attacker:SetAttribute("ClashCount", nil)
		target:SetAttribute("ClashCount", nil)
		lastM1Clock[attacker] = now
		lastM1Clock[target] = now
	else
		local immuneUntil = now + Constants.Combat.ClashExchangeImmunity
		m1ClashChainCount[attacker] = chainCount
		m1ClashChainCount[target] = chainCount
		m1ClashLastAt[attacker] = now
		m1ClashLastAt[target] = now
		m1ClashWindowUntil[attacker] = windowUntil
		m1ClashWindowUntil[target] = windowUntil
		m1ClashPartner[attacker] = target
		m1ClashPartner[target] = attacker
		m1ClashProtectedUntil[attacker] = immuneUntil
		m1ClashProtectedUntil[target] = immuneUntil
		attacker:SetAttribute("ClashImmuneUntil", immuneUntil)
		target:SetAttribute("ClashImmuneUntil", immuneUntil)
		attacker:SetAttribute("ClashWindowUntil", windowUntil)
		target:SetAttribute("ClashWindowUntil", windowUntil)
		attacker:SetAttribute("ClashCount", chainCount)
		target:SetAttribute("ClashCount", chainCount)
		-- Libera ambos do estado Attacking (sem stun!) e reduz o intervalo do próximo M1 para encadear clashes rápidos
		local nextSwingFloor = now - math.max(0, Constants.Combat.M1Cooldown - 0.14)
		lastM1Clock[attacker] = nextSwingFloor
		lastM1Clock[target] = nextSwingFloor
	end
	attacker:SetAttribute("M1LockUntil", nil)
	target:SetAttribute("M1LockUntil", nil)

	StateManager.SetState(attacker, Constants.States.Idle)
	StateManager.SetState(target, Constants.States.Idle)

	-- Limpa qualquer impulso frontal de M1 em andamento para os corpos não continuarem entrando um no outro
	for _, r in { attackerRoot, targetRoot } do
		for _, child in r:GetChildren() do
			if child:IsA("BodyVelocity") then
				child:Destroy()
			end
		end
	end

	if isChainBreak then
		-- 3º Clash consecutivo: empurra AMBOS ~14 studs deslizando no chão (sem ragdoll, retorno rápido ao neutro)
		local slideDist = 14.0
		local slideDur = 0.22
		local rp = buildWorldRayParams({ attacker, target })
		local wallA = Workspace:Raycast(attackerRoot.Position, -sepDir * (slideDist + 1.6), rp)
		local wallB = Workspace:Raycast(targetRoot.Position, sepDir * (slideDist + 1.6), rp)
		local moveA = if wallA then math.max(0, wallA.Distance - 1.5) else slideDist
		local moveB = if wallB then math.max(0, wallB.Distance - 1.5) else slideDist
		if moveA > 0.2 then
			CombatUtils.ApplyKnockback(attackerRoot, -sepDir, math.clamp(moveA / slideDur, 8, 64), 0, slideDur, {
				Ragdoll = false,
				PreserveAirOnLight = false,
			})
		end
		if moveB > 0.2 then
			CombatUtils.ApplyKnockback(targetRoot, sepDir, math.clamp(moveB / slideDur, 8, 64), 0, slideDur, {
				Ragdoll = false,
				PreserveAirOnLight = false,
			})
		end
	else
		-- Reajuste suave de distância para a zona perfeita de Clash (sem teleporte brusco e respeitando paredes atrás)
		local idealDist = Constants.Combat.ClashIdealDistance
		local curDist = flatAxis.Magnitude
		local adjustDur = 0.11
		if curDist < idealDist then
			local totalNeed = idealDist - curDist
			local rp = buildWorldRayParams({ attacker, target })
			local maxBackA = math.max(0, totalNeed * 0.5 + 0.35)
			local maxBackB = math.max(0, totalNeed * 0.5 + 0.35)
			local wallA = Workspace:Raycast(attackerRoot.Position, -sepDir * (maxBackA + 1.6), rp)
			local wallB = Workspace:Raycast(targetRoot.Position, sepDir * (maxBackB + 1.6), rp)
			local roomA = if wallA then math.max(0, wallA.Distance - 1.5) else maxBackA
			local roomB = if wallB then math.max(0, wallB.Distance - 1.5) else maxBackB

			local moveA = math.min(roomA, totalNeed * 0.5)
			local moveB = math.min(roomB, totalNeed * 0.5)
			local rem = totalNeed - (moveA + moveB)
			if rem > 0.05 then
				if roomA > moveA then
					moveA = math.min(roomA, moveA + rem)
				elseif roomB > moveB then
					moveB = math.min(roomB, moveB + rem)
				end
			end

			local spdA = math.clamp((moveA / adjustDur) + 2.5, 4.5, 22)
			local spdB = math.clamp((moveB / adjustDur) + 2.5, 4.5, 22)
			if roomA > 0.1 then
				CombatUtils.ApplyKnockback(attackerRoot, -sepDir, spdA, 0, adjustDur, { Ragdoll = false })
			end
			if roomB > 0.1 then
				CombatUtils.ApplyKnockback(targetRoot, sepDir, spdB, 0, adjustDur, { Ragdoll = false })
			end
		elseif curDist <= (idealDist + 0.85) then
			-- Já na distância ideal: micro-pulso mínimo apenas para sensação de impacto sem afastar do alcance
			CombatUtils.ApplyKnockback(attackerRoot, -sepDir, 3.2, 0, 0.06, { Ragdoll = false })
			CombatUtils.ApplyKnockback(targetRoot, sepDir, 3.2, 0, 0.06, { Ragdoll = false })
		end
	end

	ProgressionService.AddAwakening(attacker, Constants.Awakening.GainOnClash)
	ProgressionService.AddAwakening(target, Constants.Awakening.GainOnClash)
	ProgressionService.RecordQuestAction(attacker, "Finishers", 1)
	ProgressionService.RecordQuestAction(target, "Finishers", 1)

	vfxRemote:FireAllClients("M1Clash", {
		Attacker = attacker,
		Target = target,
		Position = (attackerRoot.Position + targetRoot.Position) * 0.5 + Vector3.new(0, 0.45, 0),
		ClashedStepA = swingRecord.ComboStep,
		ClashedStepB = otherSwing.ComboStep,
		ChainCount = chainCount,
		ClashWindowUntil = if isChainBreak then nil else windowUntil,
		ChainBreak = isChainBreak,
		Hitstop = 0.07,
	})
	return true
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
		or isHandOrbActive(character)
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
	local parryCounterUntil = character:GetAttribute("ParryCounterUntil")
	local isParryCounter = not isNpc and typeof(parryCounterUntil) == "number" and now <= parryCounterUntil
	local prevM1 = lastM1Clock[character] or 0
	local requiredCd = if isParryCounter then (Constants.Combat.M1Cooldown * 0.75 - 0.03) else (Constants.Combat.M1Cooldown - 0.03)
	if now - prevM1 < requiredCd then
		return
	end
	if isParryCounter then
		character:SetAttribute("ParryCounterUntil", nil)
	end

	local combo = (character:GetAttribute("Combo") :: number?) or 0
	if now - prevM1 > Constants.Combat.ComboResetTime then
		combo = 0
		airComboRouteByCharacter[character] = nil
		jotaroM1StreakByChar[character] = nil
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
			jotaroM1StreakByChar[character] = nil
			lastM1Clock[character] = nil
			lastDashClock[character] = nil
			lastEvasiveClock[character] = nil
			lastWallHopClock[character] = nil
			hitPullTokens[character] = nil
			activeSwingByCharacter[character] = nil
			m1ClashWindowUntil[character] = nil
			m1ClashPartner[character] = nil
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
				jotaroM1StreakByChar[character] = nil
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

	local spec = CombatData.GetM1Spec(comboStep, swingVariant, wasYujiSprinting or canDashStrike)
	local attCharId = character:GetAttribute("CharacterId") :: string?
	local timeScale = if isParryCounter then 0.75 else 1.0
	local speedScale = if isParryCounter then 1.25 else 1.0
	-- Passiva Ichigo: M1 1-4 têm cadência 5% mais ágil logo após um Dash
	if attCharId == "Ichigo" and not isFinisher and (now - (lastDashClock[character] or 0)) <= 1.4 then
		timeScale *= 0.95
		speedScale /= 0.95
	end
	local m1Startup = spec.Startup * timeScale
	-- Passiva Jotaro: acertar os 4 primeiros M1s seguidos reduz o startup do 5º M1 em 15%
	if attCharId == "Jotaro" and isFinisher and (jotaroM1StreakByChar[character] or 0) >= 4 then
		m1Startup *= 0.85
		jotaroM1StreakByChar[character] = nil
	end
	local m1ActiveDur = spec.ActiveDuration * timeScale
	local attackDuration = spec.Endlag * timeScale
	local lockDuration = if isFinisher then attackDuration else (attackDuration + 0.34 * timeScale)
	character:SetAttribute("M1LockUntil", now + lockDuration)
	StateManager.SetState(character, Constants.States.Attacking, attackDuration)
	character:SetAttribute("M1Attacking", true)
	character:SetAttribute("M1ComboStep", comboStep)
	if comboStep == 3 or comboStep == 4 then
		character:SetAttribute("M1DashCancelAt", now + spec.DashCancelAt * timeScale)
	else
		character:SetAttribute("M1DashCancelAt", nil)
	end

	local swingRecord: ActiveSwingState = {
		StartedAt = now,
		ActiveStart = now + m1Startup,
		ActiveEnd = now + m1Startup + m1ActiveDur,
		Direction = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z),
		ComboStep = comboStep,
		Variant = swingVariant,
		Clashed = false,
	}
	activeSwingByCharacter[character] = swingRecord

	task.delay(attackDuration, function()
		if character.Parent and lastM1Clock[character] == now then
			character:SetAttribute("M1Attacking", false)
			character:SetAttribute("M1ComboStep", nil)
			character:SetAttribute("M1DashCancelAt", nil)
		end
	end)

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

	-- Assistência sutil de alinhamento + Forward Lunge (~0.07s apenas se não houver alvo a menos de 2.6 studs à frente)
	if not isNpc then
		local assistRange = if character:GetAttribute("CharacterId") == "Naruto" and character:GetAttribute("Awakened") == true
			then 15.0
			else 7.2
		local assistTarget = getNearestAssistTarget(character, root, assistRange)
		local assistDist = math.huge
		if assistTarget then
			local tRoot = getRoot(assistTarget)
			if tRoot then
				local flatDelta = Vector3.new(tRoot.Position.X - root.Position.X, 0, tRoot.Position.Z - root.Position.Z)
				assistDist = flatDelta.Magnitude
				if character:GetAttribute("RotationLocked") ~= true and assistDist > 0.35 then
					root.CFrame = CFrame.lookAt(root.Position, Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z))
				end
			end
		end

		local inActiveClash = (m1ClashProtectedUntil[character] or 0) > now
		local suppressCloseLunge = (not wasYujiSprinting and not canDashStrike and assistDist < 2.6)
			or (inActiveClash and assistDist <= (Constants.Combat.ClashIdealDistance + 0.35))
		local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flatLook.Magnitude > 0.05 and not suppressCloseLunge then
			local lunge = Instance.new("BodyVelocity")
			lunge.MaxForce = Vector3.new(5.5e4, 0, 5.5e4)
			local spd = if wasYujiSprinting then 64 elseif canDashStrike then 44 elseif isFinisher then 20 else 15
			if inActiveClash and assistDist < 6.8 then
				spd = math.min(spd, 6)
			end
			lunge.Velocity = flatLook.Unit * spd
			lunge.Parent = root
			Debris:AddItem(lunge, if wasYujiSprinting or canDashStrike then 0.16 else 0.07)
		end
	end

	vfxRemote:FireAllClients("M1Swing", {
		Attacker = character,
		ComboStep = comboStep,
		Finisher = isFinisher,
		Variant = swingVariant,
		DashStrike = canDashStrike,
		Duration = attackDuration,
		ParryCounter = isParryCounter,
		SpeedScale = speedScale,
	})
	if wasYujiSprinting then
		local dashLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		vfxRemote:FireAllClients("Dash", {
			Character = character,
			Direction = "Forward",
			MoveDir = if dashLook.Magnitude > 0.05 then dashLook.Unit else root.CFrame.LookVector,
		})
	end

	-- Varredura multi-frame na janela ativa (previne whiffs em movimento + detecta Clash entre M1s)
	task.delay(m1Startup, function()
		if not character.Parent or lastM1Clock[character] ~= now or StateManager.GetState(character) ~= Constants.States.Attacking then
			return
		end

		local isYuji = character:GetAttribute("CharacterId") == "Yuji"
		local damageMult = CombatUtils.GetDamageMultiplier(character) * (if isParryCounter then 1.25 else 1.0)
		local grantedParryAwk = false
		local grantedGokuDashShave = false
		local gokuDashCdRemaining: number? = nil
		local pressingSpace = (isSpaceHeld == true)
			or (spaceHeldByCharacter[character] == true)
			or swingVariant == "Uptilt"
			or swingVariant == "HighLauncher"

		local alreadyProcessed: { [Model]: boolean } = {}
		local debugEmitted = false
		local didUptilt = false
		local uptiltApexY: number? = nil
		local didAirSlam = false
		local didFinisherDestruction = false

		while character.Parent
			and lastM1Clock[character] == now
			and StateManager.GetState(character) == Constants.States.Attacking
			and not swingRecord.Clashed
			and os.clock() <= swingRecord.ActiveEnd
		do
			local currentRoot = getRoot(character)
			if not currentRoot then
				break
			end

			local inUptiltRoute = airComboRouteByCharacter[character] == true
			local isAttackerAirborne = (character:GetAttribute("AirSuspended") == true) or StateManager.IsCharacterAirborne(character)
			local flatFwdRaw = Vector3.new(currentRoot.CFrame.LookVector.X, 0, currentRoot.CFrame.LookVector.Z)
			local fwdUnit = if flatFwdRaw.Magnitude > 0.05 then flatFwdRaw.Unit else Vector3.new(0, 0, -1)

			local isKuramaCloak = (character:GetAttribute("CharacterId") == "Naruto" and character:GetAttribute("Awakened") == true)
			local m1BoxSize = if inUptiltRoute or isAttackerAirborne
				then (if isKuramaCloak then Vector3.new(7.4, 7.8, 12.8) else Vector3.new(6.2, 7.4, 6.8))
				elseif isKuramaCloak then (if isFinisher then Vector3.new(8.6, 7.4, 16.0) else Vector3.new(6.8, 6.6, 13.6))
				else Constants.Combat.M1HitboxSize
			local m1BoxOffset = if isKuramaCloak
				then (if isFinisher then Vector3.new(0, 0, -8.8) else Vector3.new(0, 0, -7.4))
				else Constants.Combat.M1HitboxOffset

			-- 1) Hitbox dedicada de Clash (+10% maior que a hitbox comum de M1) avaliada antes do dano
			local clashBoxSize = (if isKuramaCloak then Constants.Combat.M1HitboxSize else m1BoxSize) * Constants.Combat.ClashHitboxScale
			local clashBoxOffset = Constants.Combat.M1HitboxOffset * 1.05
			local clashCandidates = queryHitbox(character, clashBoxSize, clashBoxOffset, vfxRemote, isFinisher, false)
			local clashedNow = false
			for _, candidate in clashCandidates do
				local cHum = candidate:FindFirstChildOfClass("Humanoid")
				local cRoot = getRoot(candidate)
				if cHum and cHum.Health > 0 and cRoot then
					if tryResolveM1Clash(character, currentRoot, swingRecord, candidate, cRoot, fwdUnit, vfxRemote) then
						clashedNow = true
						break
					end
				end
			end
			if clashedNow then
				break
			end

			local hits = CombatUtils.SortAndFilterDefenseBarriers(
				currentRoot.Position,
				queryHitbox(character, m1BoxSize, m1BoxOffset, vfxRemote, isFinisher, not debugEmitted),
				alreadyProcessed
			)
			debugEmitted = true

			for _, target in hits do
				if alreadyProcessed[target] then
					continue
				end
				alreadyProcessed[target] = true

				local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
				local targetRoot = getRoot(target)
				if not targetHumanoid or targetHumanoid.Health <= 0 or not targetRoot then
					continue
				end

				local evasiveImmune = target:GetAttribute("EvasiveIFrameUntil")
				if typeof(evasiveImmune) == "number" and os.clock() < evasiveImmune then
					continue
				end

				if tryResolveM1Clash(character, currentRoot, swingRecord, target, targetRoot, fwdUnit, vfxRemote) then
					break
				end

				-- Durante a janela de troca de Clash de M1, ambos ficam imunes ao dano e ao stun do M1
				-- para que os choques encadeados continuem sem serem cortados por micro-diferenças de clique.
				if (m1ClashProtectedUntil[target] or 0) > os.clock() then
					vfxRemote:FireAllClients("M1Clash", {
						Attacker = character,
						Target = target,
						Position = (currentRoot.Position + targetRoot.Position) * 0.5 + Vector3.new(0, 0.45, 0),
						SparkOnly = true,
					})
					continue
				end

				CombatUtils.NotifyDefenseCloneHit(target, if isFinisher then 0.25 else nil)
				ProgressionService.TagHit(character, target, if isFinisher then "5th M1" else "M1")
				if CombatUtils.TryTriggerPerfectDash(currentRoot, target, vfxRemote, false) then
					continue
				end
				if CombatUtils.TryTriggerSuperSpeedDodge(currentRoot, target, vfxRemote, false) then
					continue
				end

				local baseDamage = if isFinisher then Constants.Combat.M1FinisherDamage else Constants.Combat.M1Damage
				local attCharIdHit = character:GetAttribute("CharacterId") :: string?
				local damage = baseDamage * damageMult
				-- Passiva Asta: cortes causam +15% de dano contra alvos em modo Awakened
				if attCharIdHit == "Asta" and target:GetAttribute("Awakened") == true then
					damage *= 1.15
				end
				local knockDir = currentRoot.CFrame.LookVector

				if CombatUtils.IsBlockingAttack(currentRoot, target, targetRoot) then
					if isFinisher then
						-- Passiva Gon: 5º M1 causa +20% de dano na guarda e +0.3s de stun no Guard Break
						local isGon = attCharIdHit == "Gon"
						local guardDmg = damage * (if isGon then 1.20 else 1.0)
						local gbDur = if isGon then 1.8 else 1.5
						local blockedDmg = CombatUtils.ApplyBlockedDamage(targetHumanoid, guardDmg, true)
						targetRoot.AssemblyLinearVelocity = Vector3.zero
						target:SetAttribute("GuardBrokenUntil", os.clock() + gbDur)
						StateManager.SetState(target, Constants.States.Stunned, gbDur, true)
						ProgressionService.RecordQuestAction(character, "ParryOrBreak", 1)
						DestructionService.TriggerImpact({
							Position = targetRoot.Position,
							Direction = fwdUnit,
							Radius = spec.DestructionRadius,
							Power = spec.DestructionPower,
							Tier = "Heavy",
							Cause = "M1GuardBreak",
							Attacker = character,
							VfxRemote = vfxRemote,
						})
						vfxRemote:FireAllClients("GuardBreak", {
							Attacker = character,
							Target = target,
							Damage = blockedDmg,
							Duration = gbDur,
						})
					elseif CombatUtils.IsPerfectBlock(target, "M1") then
						swingRecord.Clashed = true
						CombatUtils.TriggerPerfectBlock(
							target,
							character,
							(currentRoot.Position + targetRoot.Position) * 0.5 + Vector3.new(0, 0.4, 0),
							vfxRemote
						)
						break
					else
						local blockedDmg = CombatUtils.ApplyBlockedDamage(targetHumanoid, damage, false)
						vfxRemote:FireAllClients("BlockedHit", {
							Attacker = character,
							Target = target,
							Damage = blockedDmg,
							HitReaction = "BlockRecoil",
							AttackerPos = currentRoot.Position,
						})
					end
					continue
				end

				local isAwakened = character:GetAttribute("Awakened") == true
				local charId = character:GetAttribute("CharacterId") :: string?
				if isParryCounter and not grantedParryAwk then
					grantedParryAwk = true
					ProgressionService.AddAwakening(character, 4)
				end
				-- Passiva Jotaro: rastreia acertos consecutivos M1 1..4
				if charId == "Jotaro" and not isFinisher then
					local prevJ = jotaroM1StreakByChar[character] or 0
					jotaroM1StreakByChar[character] = if comboStep == 1 then 1 elseif prevJ == comboStep - 1 then comboStep else 0
				end
				-- Passiva Naruto: M1 4 ou M1 5 concede +25% de carga extra de Awakening
				if charId == "Naruto" and (comboStep == 4 or comboStep == 5) then
					ProgressionService.AddAwakening(character, damage * Constants.Awakening.GainPerDamageDealt * 0.25)
				end
				-- Passiva Son Goku: acertar o 5º M1 reduz 0.35s do cooldown do Dash
				if charId == "Goku" and isFinisher and not grantedGokuDashShave then
					grantedGokuDashShave = true
					local gNow = os.clock()
					local cdEnd = character:GetAttribute("DashCooldownEnd")
					if typeof(cdEnd) == "number" and cdEnd > gNow then
						local nextCdEnd = math.max(gNow, cdEnd - 0.35)
						character:SetAttribute("DashCooldownEnd", nextCdEnd)
						gokuDashCdRemaining = math.max(0, nextCdEnd - gNow)
					end
				end
				local bfTriggered = false
				if isYuji and isFinisher then
					local bfChance = if isAwakened
						then math.max(Constants.Combat.YujiBlackFlashFinisherChance, Constants.Combat.YujiBlackFlashAwakenedChance)
						else Constants.Combat.YujiBlackFlashFinisherChance
					if math.random() < bfChance then
						bfTriggered = true
						damage *= Constants.Combat.YujiBlackFlashMultiplier
						ProgressionService.AddAwakening(character, Constants.Combat.YujiBlackFlashAwakeningBonus)
					end
				end

				local cloakAbsorbed = false
				damage, cloakAbsorbed = CombatUtils.TryKuramaCloakAbsorb(character, target, damage, not isFinisher, vfxRemote)
				targetHumanoid:TakeDamage(damage)
				-- Passiva Natsu: 5º M1 aplica Fire curto (1.5s) via StatusEffectService
				if charId == "Natsu" and isFinisher and targetHumanoid.Health > 0 then
					StatusEffectService.Apply(target, character, "Fire", {
						Duration = 1.5,
						TotalDamage = 4.5,
						TickInterval = 0.5,
						SourceSkillId = "NatsuPassive",
					})
				end
				if isNpc and character:GetAttribute("IsShadowClone") == true then
					local cloneActId = character:GetAttribute("SkillActivationId")
					if typeof(cloneActId) == "number" then
						ProgressionService.RegisterSkillHit(character, target, "CloneRush", cloneActId)
					end
				end
				if isFinisher then
					ProgressionService.RecordQuestAction(character, "Finishers", 1)
				end
				if isAwakened then
					if charId == "Natsu" then
						task.delay(0.22, function()
							if target.Parent and targetHumanoid.Parent and targetHumanoid.Health > 1 then
								ProgressionService.TagHit(character, target, "Dragon Force")
								targetHumanoid:TakeDamage(math.min(1.5, targetHumanoid.Health - 1))
							end
						end)
					elseif charId == "Asta" and cooldownShaveHandler then
						local attPlr = Players:GetPlayerFromCharacter(character)
						if attPlr then
							cooldownShaveHandler(attPlr, 0.45)
						end
					end
				end
				local isTargetAirborne = (target:GetAttribute("AirSuspended") == true) or StateManager.IsCharacterAirborne(target)
				local targetWasRagdolled = StateManager.GetState(target) == Constants.States.Ragdolled

				-- Anti-infinite M1 + Dash: após levar pelo menos 1 hit de M1 (#1..#4) + o 5º hit de M1,
				-- o alvo fica temporariamente imune APENAS aos stuns causados pelos hits de M1 (o dano continua contando).
				ensureM1TargetCleanup(target)
				local hitNow = os.clock()
				local isM1StunImmune = (m1StunImmuneUntil[target] or 0) > hitNow or (cloakAbsorbed and not isFinisher)
				if not isFinisher then
					if not isM1StunImmune then
						m1LightHitAt[target] = hitNow
					end
				else
					local lastLight = m1LightHitAt[target]
					local hadPriorLightHit = lastLight ~= nil and (hitNow - lastLight) <= Constants.Combat.M1StunImmunityComboWindow
					if not isM1StunImmune and hadPriorLightHit then
						m1LightHitAt[target] = nil
						local immuneUntil = hitNow + Constants.Combat.M1StunImmunityDuration
						m1StunImmuneUntil[target] = immuneUntil
						target:SetAttribute("M1StunImmuneUntil", immuneUntil)
					end
				end

				if isM1StunImmune then
					-- Imune a stuns de M1: dano, efeitos e progresso já foram aplicados, sem stun/ragdoll/trava aérea
					if isFinisher then
						airComboRouteByCharacter[character] = nil
					end
					if bfTriggered then
						vfxRemote:FireAllClients("BlackFlashHit", {
							Attacker = character,
							Target = target,
							Damage = damage,
							Critical = true,
							Finisher = isFinisher,
							PassiveBlackFlash = isFinisher,
							Hitstop = Constants.Combat.YujiBlackFlashHitstop,
							NoStun = true,
						})
					else
						vfxRemote:FireAllClients("M1Hit", {
							Attacker = character,
							Target = target,
							Damage = damage,
							Finisher = isFinisher,
							ComboStep = comboStep,
							HitReaction = spec.HitReaction,
							Hitstop = spec.Hitstop,
							AttackerPos = currentRoot.Position,
							ParryCounter = isParryCounter,
							NoStun = true,
						})
					end
					continue
				end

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
						ComboStep = comboStep,
						HitReaction = "HitUppercut",
						Hitstop = spec.Hitstop,
						AttackerPos = currentRoot.Position,
					})
					if bfTriggered then
						vfxRemote:FireAllClients("BlackFlashHit", {
							Attacker = character,
							Target = target,
							Damage = damage,
							Critical = true,
							Finisher = isFinisher,
							PassiveBlackFlash = isFinisher,
							Hitstop = Constants.Combat.YujiBlackFlashHitstop,
						})
					end
				-- 2) Final do 1º Combo Aéreo (5º M1 no ar): Slam diagonal para o chão/parede com cratera + preso na superfície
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
						AllowGroundImpact = true,
						AllowWallImpact = true,
						PinDuration = 1.65,
						PeelDuration = 0.45,
						BonusImpactDamage = 4,
						Attacker = character,
						VfxRemote = vfxRemote,
					})
					if not didFinisherDestruction then
						didFinisherDestruction = true
						DestructionService.TriggerImpact({
							Position = targetRoot.Position,
							Direction = slamDir,
							Radius = CombatData.DestructionProfiles.AirSlam.Radius,
							Power = CombatData.DestructionProfiles.AirSlam.Power,
							Tier = CombatData.DestructionProfiles.AirSlam.Tier,
							Cause = "AirSlam",
							Attacker = character,
							VfxRemote = vfxRemote,
						})
					end

					if bfTriggered then
						vfxRemote:FireAllClients("BlackFlashHit", {
							Attacker = character,
							Target = target,
							Damage = damage,
							Critical = true,
							Finisher = isFinisher,
							PassiveBlackFlash = isFinisher,
							Hitstop = Constants.Combat.YujiBlackFlashHitstop,
						})
					else
						vfxRemote:FireAllClients("M1Hit", {
							Attacker = character,
							Target = target,
							Damage = damage,
							Finisher = true,
							AirSlam = true,
							ComboStep = comboStep,
							HitReaction = "HitDown",
							Hitstop = spec.Hitstop,
							AttackerPos = currentRoot.Position,
							ParryCounter = isParryCounter,
							AttackerDashCooldownRemaining = gokuDashCdRemaining,
						})
					end
					vfxRemote:FireAllClients("AirSlamStart", {
						Attacker = character,
						Target = target,
					})
				-- 3) 2º Combo Aéreo (segurar Espaço do 3º em diante -> 5º M1 lança o alvo reto para cima ao dobro da altura)
				elseif isFinisher and not inUptiltRoute and not isAttackerAirborne and not isNpc and pressingSpace then
					airComboRouteByCharacter[character] = nil
					targetRoot.AssemblyLinearVelocity = Vector3.zero
					applyKnockback(targetRoot, Vector3.new(0, 1, 0), 0, 98, 0.16, {
						Ragdoll = true,
						RagdollDuration = 2.65,
						ForceBreak = true,
						AllowGroundImpact = false,
						AllowWallImpact = true,
						PinDuration = 1.60,
						PeelDuration = 0.45,
						BonusImpactDamage = 4,
						Attacker = character,
						VfxRemote = vfxRemote,
					})
					if bfTriggered then
						vfxRemote:FireAllClients("BlackFlashHit", {
							Attacker = character,
							Target = target,
							Damage = damage,
							Critical = true,
							Finisher = isFinisher,
							PassiveBlackFlash = isFinisher,
							Hitstop = Constants.Combat.YujiBlackFlashHitstop,
						})
					else
						vfxRemote:FireAllClients("M1Hit", {
							Attacker = character,
							Target = target,
							Damage = damage,
							Finisher = true,
							HighLauncher = true,
							ComboStep = comboStep,
							HitReaction = "HitUppercut",
							Hitstop = spec.Hitstop,
							AttackerPos = currentRoot.Position,
							ParryCounter = isParryCounter,
							AttackerDashCooldownRemaining = gokuDashCdRemaining,
						})
					end
					vfxRemote:FireAllClients("AirLauncher", {
						Attacker = character,
						Target = target,
					})
				-- 4) Finisher normal no chão (5º M1 comum -> repulsão horizontal forte sem jogar pro alto nem prender no chão; se bater em parede crava na superfície)
				elseif isFinisher then
					airComboRouteByCharacter[character] = nil
					-- Passiva Luffy: 5º M1 aplica +15% de knockback horizontal (facilita Wall Bounce)
					local finisherHorizPower = (if bfTriggered then 64 else 54) * (if charId == "Luffy" then 1.15 else 1.0)
					applyKnockback(
						targetRoot,
						fwdUnit,
						finisherHorizPower,
						if bfTriggered then 10 else 8,
						if bfTriggered then 0.24 else 0.22,
						{
							Ragdoll = true,
							RagdollDuration = 2.25,
							ForceBreak = true,
							AllowGroundImpact = false,
							AllowWallImpact = true,
							WaitForDescent = false,
							MonitorSurfaceImpact = true,
							WallBounce = true,
							PinDuration = 1.60,
							PeelDuration = 0.45,
							BonusImpactDamage = 4,
							Attacker = character,
							VfxRemote = vfxRemote,
						}
					)
					if not didFinisherDestruction then
						didFinisherDestruction = true
						DestructionService.TriggerImpact({
							Position = targetRoot.Position + fwdUnit * 1.5,
							Direction = fwdUnit,
							Radius = spec.DestructionRadius,
							Power = spec.DestructionPower,
							Tier = spec.DestructionTier,
							Cause = "M1Finisher",
							Attacker = character,
							VfxRemote = vfxRemote,
						})
					end
					if bfTriggered then
						vfxRemote:FireAllClients("BlackFlashHit", {
							Attacker = character,
							Target = target,
							Damage = damage,
							Critical = true,
							Finisher = isFinisher,
							PassiveBlackFlash = isFinisher,
							Hitstop = Constants.Combat.YujiBlackFlashHitstop,
						})
					else
						vfxRemote:FireAllClients("M1Hit", {
							Attacker = character,
							Target = target,
							Damage = damage,
							Finisher = true,
							ComboStep = comboStep,
							HitReaction = spec.HitReaction,
							Hitstop = spec.Hitstop,
							AttackerPos = currentRoot.Position,
							ParryCounter = isParryCounter,
							AttackerDashCooldownRemaining = gokuDashCdRemaining,
						})
					end
				-- 5) M1 normal #1..#4 (no chão ou estendendo combo no ar): Stun firme + gravidade 0 se no ar
				else
					local stun = Constants.Combat.M1StunDuration
					local canWakeRagdoll = targetWasRagdolled and (target:GetAttribute("SurfacePinned") ~= true)
					StateManager.SetState(
						target,
						Constants.States.Stunned,
						if bfTriggered then math.max(stun, 0.78) else stun,
						canWakeRagdoll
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
							Finisher = isFinisher,
							PassiveBlackFlash = isFinisher,
							Hitstop = Constants.Combat.YujiBlackFlashHitstop,
						})
					else
						vfxRemote:FireAllClients("M1Hit", {
							Attacker = character,
							Target = target,
							Damage = damage,
							Finisher = false,
							ComboStep = comboStep,
							HitReaction = spec.HitReaction,
							Hitstop = spec.Hitstop,
							AttackerPos = currentRoot.Position,
							ParryCounter = isParryCounter,
						})
					end
				end
			end

			RunService.Heartbeat:Wait()
		end

		if activeSwingByCharacter[character] == swingRecord then
			activeSwingByCharacter[character] = nil
		end
		if isFinisher then
			airComboRouteByCharacter[character] = nil
		end
	end)
end

function CombatService.HandleM1(player: Player, vfxRemote: RemoteEvent, isSpaceHeld: boolean?)
	local character = player.Character
	if not character or isHandOrbActive(character) then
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
		if not character:GetAttribute("GrabLocked") and not isHandOrbActive(character) and StateManager.CanAct(character) then
			character:SetAttribute("BlockStartedAt", os.clock())
			StateManager.SetState(character, Constants.States.Blocking)
		end
	else
		character:SetAttribute("BlockStartedAt", nil)
		if currentState == Constants.States.Blocking then
			StateManager.SetState(character, Constants.States.Idle)
		end
	end
end

function CombatService.HandleWallHop(player: Player, wallNormal: Vector3, vfxRemote: RemoteEvent)
	local character = player.Character
	if not character or character:GetAttribute("GrabLocked") or isHandOrbActive(character) then
		return
	end
	if StateManager.GetState(character) ~= Constants.States.Idle then
		return
	end
	local m1Lock = character:GetAttribute("M1LockUntil")
	if typeof(m1Lock) == "number" and os.clock() < m1Lock then
		return
	end

	local root = getRoot(character)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end

	local now = os.clock()
	if (now - (lastWallHopClock[character] or 0)) < Constants.Parkour.WallHopCooldown then
		return
	end

	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = WorldCache.GetExcludedInstances({ character })
	rp.RespectCanCollide = true

	local checkDir = if wallNormal.Magnitude > 0.05 then -Vector3.new(wallNormal.X, 0, wallNormal.Z) else root.CFrame.LookVector
	if checkDir.Magnitude < 0.05 then
		checkDir = root.CFrame.LookVector
	end
	local hit = Workspace:Raycast(root.Position, checkDir.Unit * (Constants.Parkour.WallDetectRange + 1.4), rp)
	if not hit or not hit.Instance.CanCollide or math.abs(hit.Normal.Y) > 0.45 then
		return
	end

	lastWallHopClock[character] = now
	vfxRemote:FireAllClients("WallHop", {
		Character = character,
		Position = hit.Position,
		Normal = hit.Normal,
	})
end

function CombatService.HandleDash(player: Player, moveDirection: Vector3, vfxRemote: RemoteEvent)
	local character = player.Character
	if not character or isHandOrbActive(character) or character:GetAttribute("GrabLocked") then
		return
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end

	local now = os.clock()
	local state = StateManager.GetState(character)
	local gbUntil = character:GetAttribute("GuardBrokenUntil")
	if
		state == Constants.States.Stunned
		or state == Constants.States.Ragdolled
		or character:GetAttribute("SurfacePinned") == true
		or (typeof(gbUntil) == "number" and now < gbUntil)
	then
		return
	end

	local m1Step = character:GetAttribute("M1ComboStep")
	local cancelAt = character:GetAttribute("M1DashCancelAt")
	local canM1Cancel = state == Constants.States.Attacking
		and character:GetAttribute("M1Attacking") == true
		and (m1Step == 3 or m1Step == 4)
		and typeof(cancelAt) == "number"
		and now >= cancelAt
	if state ~= Constants.States.Idle and state ~= Constants.States.Blocking and not canM1Cancel then
		return
	end

	local root = getRoot(character)
	if not root then
		return
	end

	local cdEnd = character:GetAttribute("DashCooldownEnd")
	if typeof(cdEnd) == "number" and now < cdEnd then
		return
	end
	lastDashClock[character] = now
	character:SetAttribute("DashCooldownEnd", now + Constants.Movement.DashCooldown)
	character:SetAttribute("PerfectDashUntil", now + 0.14)

	if canM1Cancel then
		local prevSwing = activeSwingByCharacter[character]
		if prevSwing then
			prevSwing.Clashed = true
			activeSwingByCharacter[character] = nil
		end
		character:SetAttribute("M1Attacking", false)
		character:SetAttribute("M1ComboStep", nil)
		character:SetAttribute("M1DashCancelAt", nil)
		character:SetAttribute("M1LockUntil", nil)
	end

	local flatDir = Vector3.new(moveDirection.X, 0, moveDirection.Z)
	if flatDir.Magnitude < 0.05 then
		-- Quando o jogador está 100% parado, o dash padrão é a esquiva para trás
		flatDir = -Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	flatDir = if flatDir.Magnitude > 0.01 then flatDir.Unit else Vector3.new(0, 0, 1)

	local dashDir = resolveDashDirName(root, flatDir)
	character:SetAttribute("DashDirection", dashDir)

	if character:GetAttribute("CharacterId") == "Luffy" and character:GetAttribute("Awakened") == true then
		local soruDist = 28.0
		local vanishDur = 0.11
		local fromPos = root.Position

		local rayExclude: { Instance } = { character }
		local vfxF = Workspace:FindFirstChild("AnimeVFXFolder")
		local poolF = Workspace:FindFirstChild("AnimeVFXPool")
		if vfxF then
			table.insert(rayExclude, vfxF)
		end
		if poolF then
			table.insert(rayExclude, poolF)
		end

		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.FilterDescendantsInstances = rayExclude

		local maxTravel = soruDist
		for _ = 1, 8 do
			local hit = Workspace:Raycast(fromPos, flatDir * soruDist, rp)
			if not hit then
				break
			end
			local hitModel = hit.Instance:FindFirstAncestorOfClass("Model")
			local isChar = hitModel ~= nil and hitModel:FindFirstChildOfClass("Humanoid") ~= nil
			if hit.Instance.CanCollide and not isChar then
				maxTravel = math.max(0, (hit.Position - fromPos):Dot(flatDir) - 1.8)
				break
			end
			table.insert(rayExclude, hit.Instance)
			rp.FilterDescendantsInstances = rayExclude
		end

		local toPos = fromPos + flatDir * maxTravel
		local curFlatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		local keepLook = if curFlatLook.Magnitude > 0.05 then curFlatLook.Unit else flatDir

		for _, child in root:GetChildren() do
			if child:IsA("BodyVelocity") then
				child:Destroy()
			end
		end
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.lookAt(toPos, toPos + keepLook)

		local hoverBV = Instance.new("BodyVelocity")
		hoverBV.MaxForce = Vector3.new(0, 1e5, 0)
		hoverBV.Velocity = Vector3.zero
		hoverBV.Parent = root
		Debris:AddItem(hoverBV, vanishDur)

		StateManager.SetState(character, Constants.States.Dashing, 0.14)
		vfxRemote:FireAllClients("Dash", {
			Character = character,
			Direction = dashDir,
			MoveDir = flatDir,
			DashCancel = canM1Cancel,
			Soru = true,
			FromPos = fromPos,
			ToPos = toPos,
			AimDir = flatDir,
			VanishDuration = vanishDur,
		})
		return
	end

	StateManager.SetState(character, Constants.States.Dashing, Constants.Movement.DashDuration)

	for _, child in root:GetChildren() do
		if child:IsA("BodyVelocity") then
			child:Destroy()
		end
	end
	local bodyVelocity = Instance.new("BodyVelocity")
	bodyVelocity.MaxForce = Vector3.new(1e5, 0, 1e5)
	bodyVelocity.Velocity = flatDir * Constants.Movement.DashSpeed
	bodyVelocity.Parent = root
	Debris:AddItem(bodyVelocity, Constants.Movement.DashDuration)

	vfxRemote:FireAllClients("Dash", {
		Character = character,
		Direction = dashDir,
		MoveDir = flatDir,
		DashCancel = canM1Cancel,
	})
end

function CombatService.HandleEvasive(player: Player, moveDirection: Vector3, vfxRemote: RemoteEvent)
	local character = player.Character
	if not character
		or character:GetAttribute("GrabLocked") == true
		or isHandOrbActive(character)
		or character:GetAttribute("GokuExhausted") == true
	then
		return
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	local root = getRoot(character)
	if not hum or hum.Health <= 0 or not root then
		return
	end

	local state = StateManager.GetState(character)
	local isPinned = character:GetAttribute("SurfacePinned") == true
	if state ~= Constants.States.Stunned and state ~= Constants.States.Ragdolled and not isPinned then
		return
	end

	local now = os.clock()
	local gbUntil = character:GetAttribute("GuardBrokenUntil")
	if typeof(gbUntil) == "number" and now < gbUntil then
		return
	end

	local prevEvasive = lastEvasiveClock[character] or 0
	if now - prevEvasive < Constants.Combat.EvasiveCooldown then
		return
	end
	lastEvasiveClock[character] = now
	character:SetAttribute("EvasiveReadyAt", now + Constants.Combat.EvasiveCooldown)
	character:SetAttribute("EvasiveIFrameUntil", now + Constants.Combat.EvasiveDuration + 0.04)

	clearHitPlanePull(character)
	CombatUtils.CancelSurfaceMonitor(character)
	airComboRouteByCharacter[character] = nil
	character:SetAttribute("M1LockUntil", nil)
	for _, child in root:GetChildren() do
		if child:IsA("BodyVelocity") then
			child:Destroy()
		end
	end

	local flatDir = Vector3.new(moveDirection.X, 0, moveDirection.Z)
	if flatDir.Magnitude < 0.05 then
		flatDir = -Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	flatDir = if flatDir.Magnitude > 0.01 then flatDir.Unit else Vector3.new(0, 0, 1)

	local dashDir = resolveDashDirName(root, flatDir)
	character:SetAttribute("DashDirection", dashDir)
	StateManager.SetState(character, Constants.States.Dashing, Constants.Combat.EvasiveDuration, true)

	local bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(1e5, 3e4, 1e5)
	bv.Velocity = flatDir * Constants.Combat.EvasiveBurstSpeed + Vector3.new(0, 10, 0)
	bv.Parent = root
	Debris:AddItem(bv, Constants.Combat.EvasiveDuration)

	vfxRemote:FireAllClients("Evasive", {
		Character = character,
		Position = root.Position,
		Direction = dashDir,
		Cooldown = Constants.Combat.EvasiveCooldown,
	})
end

local function computeDummyFeetOffset(rig: Model): number
	local root = rig:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = rig:FindFirstChildOfClass("Humanoid")
	local hipH = if hum and hum.HipHeight > 0.1 then hum.HipHeight else 2.0
	local offset = if root then (root.Size.Y * 0.5 + hipH) else 3.0
	if root then
		for _, footName in { "LeftFoot", "RightFoot" } do
			local foot = rig:FindFirstChild(footName) :: BasePart?
			if foot then
				local bottomFromRoot = root.Position.Y - (foot.Position.Y - foot.Size.Y * 0.5)
				if bottomFromRoot > offset then
					offset = bottomFromRoot
				end
			end
		end
	end
	return offset + 0.08
end

local function raycastDummyGroundY(x: number, refY: number, z: number, rigToExclude: Model?): number?
	local extra: { Instance }? = if rigToExclude then { rigToExclude } else nil
	local excludeList = table.clone(WorldCache.GetExcludedInstances(extra))
	local defaultBaseplate = Workspace:FindFirstChild("Baseplate")
	if defaultBaseplate and defaultBaseplate:IsA("BasePart") and not defaultBaseplate.CanCollide then
		table.insert(excludeList, defaultBaseplate)
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true

	local origin = Vector3.new(x, refY + 60, z)
	local direction = Vector3.new(0, -180, 0)

	for _ = 1, 8 do
		params.FilterDescendantsInstances = excludeList
		local result = Workspace:Raycast(origin, direction, params)
		if not result then
			return nil
		end
		local hitInst = result.Instance
		if hitInst == Workspace.Terrain or hitInst.CanCollide then
			return result.Position.Y
		end
		table.insert(excludeList, hitInst)
	end
	return nil
end

function CombatService.SpawnTrainingDummy(rawPosition: Vector3, mode: string?, vfxRemote: RemoteEvent?)
	local dummyMode = mode or "Idle"
	local dummy = RigBuilder.CreateCharacterRig(nil, "Dummy")
	dummy.Name = if dummyMode == "Attacking"
		then "AttackingDummy"
		elseif dummyMode == "Blocking" then "BlockingDummy"
		elseif dummyMode == "Walking" then "WalkingDummy"
		elseif dummyMode == "Projectile" then "ProjectileDummy"
		elseif dummyMode == "Combo" then "ComboDummy"
		else "TrainingDummy"
	dummy:SetAttribute("IsTrainingDummy", true)

	local feetOffset = computeDummyFeetOffset(dummy)
	local hitGroundY = raycastDummyGroundY(rawPosition.X, rawPosition.Y, rawPosition.Z, dummy)
	local position = Vector3.new(
		rawPosition.X,
		if hitGroundY ~= nil then (hitGroundY + feetOffset) else rawPosition.Y,
		rawPosition.Z
	)
	local minSafeY = math.min(-6, position.Y - 24)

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
			then "Attacking Dummy (M1)"
			elseif dummyMode == "Blocking" then "Blocking Dummy"
			elseif dummyMode == "Walking" then "Walking Dummy"
			elseif dummyMode == "Projectile" then "Projectile Dummy"
			elseif dummyMode == "Combo" then "Combo Dummy (Grab)"
			else "Training Dummy"
		humanoid.MaxHealth = Constants.DefaultMaxHealth
		humanoid.Health = Constants.DefaultMaxHealth

		-- Regenera vida após parar de tomar dano para treino contínuo
		local lastDamaged = 0
		humanoid.HealthChanged:Connect(function(newHealth)
			if newHealth <= 0 then
				task.delay(2.5, function()
					if dummy.Parent then
						dummy:Destroy()
					end
					CombatService.SpawnTrainingDummy(rawPosition, dummyMode, vfxRemote)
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
		-- Patrulha contínua de ida e volta ancorada na altura real do piso do mapa
		task.spawn(function()
			local patrolCenterX = position.X + 28
			local patrolZ = position.Z
			local groundMidY = raycastDummyGroundY(patrolCenterX, position.Y, patrolZ, dummy)
			local groundBY = raycastDummyGroundY(patrolCenterX + 28, position.Y, patrolZ, dummy)
			local patrolMid = Vector3.new(
				patrolCenterX,
				if groundMidY ~= nil then (groundMidY + feetOffset) else position.Y,
				patrolZ
			)
			local pointA = position
			local pointB = Vector3.new(
				patrolCenterX + 28,
				if groundBY ~= nil then (groundBY + feetOffset) else position.Y,
				patrolZ
			)
			local headingToB = true
			while dummy.Parent do
				local hum = dummy:FindFirstChildOfClass("Humanoid")
				local dRoot = getRoot(dummy)
				if not hum or hum.Health <= 0 or not dRoot then
					break
				end

				-- Segurança: se cair abaixo do piso por algum motivo, retorna ao spawn seguro
				if dRoot.Position.Y < minSafeY then
					dummy:PivotTo(spawnCF)
					dRoot.AssemblyLinearVelocity = Vector3.zero
				end

				if StateManager.GetState(dummy) == Constants.States.Idle then
					hum.WalkSpeed = 16
					local flatDistFromCenter = Vector3.new(dRoot.Position.X - patrolMid.X, 0, dRoot.Position.Z - patrolMid.Z).Magnitude
					local dest: Vector3
					if flatDistFromCenter >= 48 then
						-- Foi empurrado longe da trilha: retorna imediatamente ao centro da rota
						dest = patrolMid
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

				if dRoot.Position.Y < minSafeY or (StateManager.CanAct(dummy) and (dRoot.Position - position).Magnitude > 3.5) then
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
									BreakTier = "Light",
									PierceDestructible = false,
									CarveRadius = 2.6,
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

				if dRoot.Position.Y < minSafeY or (StateManager.CanAct(dummy) and (dRoot.Position - position).Magnitude > 3.5) then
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
											CombatUtils.RestoreUprightRoot(hitTarget)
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
									CombatUtils.RestoreUprightRoot(hitTarget)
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

local testNpcsByOwner: { [Player]: { Model } } = {}
local testNpcTokens: { [Model]: number } = {}
local testNpcTokenCounter = 0

local function destroyTestNpcInstance(npc: Model, cleanupNpcFn: ((Model, RemoteEvent?) -> ())?, vfxRemote: RemoteEvent?)
	testNpcTokens[npc] = (testNpcTokens[npc] or 0) + 1
	if cleanupNpcFn then
		pcall(cleanupNpcFn, npc, vfxRemote)
	end
	if npc.Parent then
		npc:Destroy()
	end
end

function CombatService.ClearTestNpcs(
	player: Player,
	cleanupNpcFn: ((Model, RemoteEvent?) -> ())?,
	vfxRemote: RemoteEvent?
)
	local destroyed: { [Model]: boolean } = {}
	local list = testNpcsByOwner[player]
	testNpcsByOwner[player] = nil
	if list then
		for _, npc in list do
			destroyed[npc] = true
			destroyTestNpcInstance(npc, cleanupNpcFn, vfxRemote)
		end
	end

	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and not destroyed[child] and child:GetAttribute("IsTestNpc") == true then
			local ownerId = child:GetAttribute("TestNpcOwnerId")
			if ownerId == nil or ownerId == player.UserId then
				destroyTestNpcInstance(child, cleanupNpcFn, vfxRemote)
			end
		end
	end
end

function CombatService.SpawnTestCharacterNpc(
	player: Player,
	charId: string,
	slotIndex: number,
	useAwakened: boolean,
	vfxRemote: RemoteEvent,
	executeSkillFn: (Model, number, boolean, Vector3?, Model?, RemoteEvent, boolean?) -> (),
	cleanupNpcFn: ((Model, RemoteEvent?) -> ())?
)
	local cfg = CharacterRegistry.ById[charId]
	if not cfg then
		return
	end

	local chosenSkill: any = if slotIndex == 0
		then CharacterRegistry.ResolveUtility(cfg, useAwakened)
		else CharacterRegistry.ResolveSkill(cfg, slotIndex, useAwakened)
	if not chosenSkill or chosenSkill.Id == "Sharingan" then
		chosenSkill = CharacterRegistry.ResolveSkill(cfg, 1, false)
		slotIndex = 1
		useAwakened = false
	end
	if not chosenSkill then
		return
	end

	local list = testNpcsByOwner[player]
	if not list then
		list = {}
		testNpcsByOwner[player] = list
	end
	while #list >= 3 do
		local oldest = table.remove(list, 1)
		if oldest then
			destroyTestNpcInstance(oldest, cleanupNpcFn, vfxRemote)
		end
	end

	local playerChar = player.Character
	local playerRoot = if playerChar then getRoot(playerChar) else nil
	local spawnPos = Vector3.new(0, 4, -12)
	local lookAtPos = Vector3.new(0, 4, 0)
	if playerRoot then
		local fwd = Vector3.new(playerRoot.CFrame.LookVector.X, 0, playerRoot.CFrame.LookVector.Z)
		fwd = if fwd.Magnitude > 0.05 then fwd.Unit else Vector3.new(0, 0, -1)
		local rawPos = playerRoot.Position + fwd * 16 + Vector3.new(0, 4, 0)
		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		rayParams.FilterDescendantsInstances = if playerChar then { playerChar } else {}
		local groundHit = Workspace:Raycast(rawPos + Vector3.new(0, 8, 0), Vector3.new(0, -40, 0), rayParams)
		local groundY = if groundHit then groundHit.Position.Y else (playerRoot.Position.Y - 3)
		spawnPos = Vector3.new(rawPos.X, groundY + 3.2, rawPos.Z)
		lookAtPos = Vector3.new(playerRoot.Position.X, spawnPos.Y, playerRoot.Position.Z)
	end

	local npc = RigBuilder.CreateCharacterRig(nil, charId)
	npc.Name = ("TestNPC_%s_%d"):format(charId, (testNpcTokenCounter + 1) % 1000)
	npc:SetAttribute("IsTestNpc", true)
	npc:SetAttribute("TestNpcOwnerId", player.UserId)
	local spawnCF = CFrame.lookAt(spawnPos, lookAtPos)
	npc:PivotTo(spawnCF)
	npc.Parent = Workspace

	testNpcTokenCounter += 1
	local myToken = testNpcTokenCounter
	testNpcTokens[npc] = myToken
	table.insert(list, npc)

	StateManager.InitCharacter(npc, charId)
	if useAwakened then
		AnimeAppearance.SetAwakened(npc, charId, true)
	end

	local hum = npc:FindFirstChildOfClass("Humanoid")
	if hum then
		local ownerLang = Localization.GetPlayerLanguage(player)
		local displaySkillName = Localization.GetSkillName(chosenSkill.Id, useAwakened, chosenSkill.Name, ownerLang)
		hum.DisplayName = ("%s [%s]"):format(cfg.DisplayName, displaySkillName)
		hum.MaxHealth = Constants.DefaultMaxHealth
		hum.Health = Constants.DefaultMaxHealth

		local lastDamaged = 0
		hum.HealthChanged:Connect(function(newHp)
			if testNpcTokens[npc] ~= myToken or not npc.Parent then
				return
			end
			if newHp <= 0 then
				task.delay(2.2, function()
					if testNpcTokens[npc] ~= myToken then
						return
					end
					if npc.Parent then
						hum.Health = hum.MaxHealth
						npc:PivotTo(spawnCF)
						StateManager.SetState(npc, Constants.States.Idle)
					end
				end)
				return
			end
			lastDamaged = os.clock()
			local snap = lastDamaged
			task.delay(3.5, function()
				if testNpcTokens[npc] == myToken and npc.Parent and snap == lastDamaged and hum.Health > 0 then
					hum.Health = hum.MaxHealth
				end
			end)
		end)
	end

	local isHoldable = (chosenSkill.Holdable == true)
		or chosenSkill.Id == "Roar"
		or chosenSkill.Id == "Kamehameha"
		or chosenSkill.Id == "FuumaShuriken"
		or chosenSkill.Id == "SasukeShuriken"
		or chosenSkill.Id == "KiBlast"

	task.spawn(function()
		task.wait(0.65)
		while npc.Parent and testNpcTokens[npc] == myToken do
			local nHum = npc:FindFirstChildOfClass("Humanoid")
			local nRoot = getRoot(npc)
			if not nHum or nHum.Health <= 0 or not nRoot then
				task.wait(0.3)
				continue
			end

			if nRoot.Position.Y < -25 or (nRoot.Position - spawnCF.Position).Magnitude > 65 then
				if StateManager.GetState(npc) == Constants.States.Idle then
					nRoot.AssemblyLinearVelocity = Vector3.zero
					npc:PivotTo(spawnCF)
				end
			end

			local targetModel: Model? = nil
			local targetRoot: BasePart? = nil
			local bestDist = 95
			local ownerChar = player.Character
			if ownerChar and ownerChar.Parent then
				local oHum = ownerChar:FindFirstChildOfClass("Humanoid")
				local oRoot = getRoot(ownerChar)
				if oHum and oHum.Health > 0 and oRoot then
					local d = (oRoot.Position - nRoot.Position).Magnitude
					if d <= bestDist then
						targetModel = ownerChar
						targetRoot = oRoot
						bestDist = d
					end
				end
			end
			if not targetRoot then
				for _, child in Workspace:GetChildren() do
					if child:IsA("Model") and child ~= npc and not child:GetAttribute("IsTestNpc") then
						local tHum = child:FindFirstChildOfClass("Humanoid")
						local tR = getRoot(child)
						if tHum and tHum.Health > 0 and tR then
							local d = (tR.Position - nRoot.Position).Magnitude
							if d < bestDist then
								bestDist = d
								targetModel = child
								targetRoot = tR
							end
						end
					end
				end
			end

			if targetModel and targetRoot and StateManager.CanAct(npc) and not npc:GetAttribute("GrabLocked") then
				local flatLook = Vector3.new(targetRoot.Position.X, nRoot.Position.Y, targetRoot.Position.Z)
				if (flatLook - nRoot.Position).Magnitude > 0.05 then
					nRoot.CFrame = CFrame.lookAt(nRoot.Position, flatLook)
				end
				local aimVec = (targetRoot.Position - nRoot.Position)
				local aimDir = if aimVec.Magnitude > 0.05 then aimVec.Unit else nRoot.CFrame.LookVector

				executeSkillFn(npc, slotIndex, true, aimDir, targetModel, vfxRemote, useAwakened)
				if isHoldable then
					task.wait(1.1)
					if npc.Parent and testNpcTokens[npc] == myToken then
						local curRoot = getRoot(npc)
						local relDir = if curRoot and targetRoot and targetRoot.Parent
							then (targetRoot.Position - curRoot.Position).Unit
							else aimDir
						executeSkillFn(npc, slotIndex, false, relDir, targetModel, vfxRemote, useAwakened)
					end
				end
				task.wait(2.2)
			else
				task.wait(0.25)
			end
		end
	end)
end

return CombatService
