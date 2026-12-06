--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local GrabPaths = require(Shared:WaitForChild("GrabPaths"))
local SharinganCopyConfig = require(Shared:WaitForChild("SharinganCopyConfig"))
local CharactersFolder = Shared:WaitForChild("Characters")
local CharacterRegistry = require(CharactersFolder)
local StateManager = require(script.Parent:WaitForChild("StateManager"))
local CombatUtils = require(script.Parent:WaitForChild("CombatUtils"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local ProjectileService = require(script.Parent:WaitForChild("ProjectileService"))
local RigBuilder = require(script.Parent:WaitForChild("RigBuilder"))
local AnimeAppearance = require(script.Parent:WaitForChild("AnimeAppearance"))
local HitboxDebugger = require(script.Parent:WaitForChild("HitboxDebugger"))
local DestructionService = require(script.Parent:WaitForChild("DestructionService"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local StatusEffectService = require(script.Parent:WaitForChild("StatusEffectService"))
local YujiSkills = require(script.Parent:WaitForChild("Skills"):WaitForChild("YujiSkills"))
local AstaSkills = require(script.Parent:WaitForChild("Skills"):WaitForChild("AstaSkills"))
local GokuSkills = require(script.Parent:WaitForChild("Skills"):WaitForChild("GokuSkills"))
local NarutoSkills = require(script.Parent:WaitForChild("Skills"):WaitForChild("NarutoSkills"))
local SasukeSkills = require(script.Parent:WaitForChild("Skills"):WaitForChild("SasukeSkills"))
local IchigoSkills = require(script.Parent:WaitForChild("Skills"):WaitForChild("IchigoSkills"))
local LuffySkills = require(script.Parent:WaitForChild("Skills"):WaitForChild("LuffySkills"))
local JotaroSkills = require(script.Parent:WaitForChild("Skills"):WaitForChild("JotaroSkills"))
local GonSkills = require(script.Parent:WaitForChild("Skills"):WaitForChild("GonSkills"))
local UtilitySkills = require(script.Parent:WaitForChild("Skills"):WaitForChild("UtilitySkills"))

local SkillService = {}

type ActiveCast = {
	SkillId: string,
	SlotIndex: number,
	Cooldown: number,
	Token: number,
	Released: boolean,
	IsAirborne: boolean,
	AimDirection: Vector3?,
	LockedTarget: Model?,
	OrbitTarget: Model?,
	OrbitConsumed: boolean?,
	EndOrbitFn: ((boolean, boolean) -> ())?,
	AirHold: BodyVelocity?,
	StateConn: RBXScriptConnection?,
	TimingWindowOpen: boolean?,
	TimingHit: boolean?,
	TimingFailed: boolean?,
	ActivationId: number?,
}

local lastUsed: { [any]: { [string]: number } } = {}
local noCooldowns: { [any]: boolean } = {}
local activeCasts: { [any]: ActiveCast } = {}
local pendingLockedTarget: { [any]: Model? } = {}
local slotHeld: { [any]: { [number]: boolean } } = {}
local castTokenCounter = 0
local runPathDashSkill: (opts: any) -> ()
local dispatchSkillById: (
	actor: any,
	character: Model,
	skill: any,
	slotIndex: number,
	aimDir: Vector3?,
	resolvedAimDir: Vector3?,
	targetHint: Model?,
	moveDir: Vector3?,
	vfxRemote: RemoteEvent,
	isDefenseCloneCast: boolean
) -> ()

local function getCharacterConfig(character: Model): any
	local charId = (character:GetAttribute("CharacterId") :: string?) or "Natsu"
	local mod = CharactersFolder:FindFirstChild(charId)
	if mod and mod:IsA("ModuleScript") then
		return require(mod)
	end
	return require(CharactersFolder:WaitForChild("Natsu"))
end

-- Orienta 'origin' na direção 'dir' (2º parâmetro é vetor direção, nunca posição alvo)
local function safeLookAt(origin: Vector3, dir: Vector3): CFrame
	local unit = if dir.Magnitude > 0.01 then dir.Unit else Vector3.new(0, 0, -1)
	local up = if math.abs(unit.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
	return CFrame.lookAt(origin, origin + unit, up)
end

local function applyPush(targetRoot: BasePart, dir: Vector3, power: number, upward: number, duration: number?, noRagdoll: boolean?)
	CombatUtils.ApplyKnockback(
		targetRoot,
		dir,
		power,
		upward,
		duration,
		if noRagdoll then { Ragdoll = false } else nil
	)
end

-- Mecânica padrão do projeto: no chão a mira fica presa no plano horizontal;
-- no ar, suspende o personagem (até uma força maior empurrar) e libera mira 3D em 360° (cima/baixo/qualquer ângulo).
local function setupAirSkillControl(character: Model, cast: ActiveCast, initialAimDir: Vector3?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		character:SetAttribute("SkillFreeAim", false)
		return
	end

	local isAirborne = StateManager.IsCharacterAirborne(character)

	if not isAirborne then
		cast.IsAirborne = false
		character:SetAttribute("SkillFreeAim", false)
		return
	end

	cast.IsAirborne = true
	if initialAimDir and initialAimDir.Magnitude > 0.05 then
		cast.AimDirection = initialAimDir.Unit
	else
		cast.AimDirection = root.CFrame.LookVector
	end

	character:SetAttribute("SkillFreeAim", true)
	root.AssemblyLinearVelocity = Vector3.zero

	local airHold = Instance.new("BodyVelocity")
	airHold.Name = "SkillAirHold"
	airHold.Velocity = Vector3.zero
	airHold.MaxForce = Vector3.new(1.5e4, 1e6, 1.5e4)
	airHold.Parent = root
	cast.AirHold = airHold

	cast.StateConn = character:GetAttributeChangedSignal("State"):Connect(function()
		if StateManager.GetState(character) ~= Constants.States.Attacking then
			character:SetAttribute("SkillFreeAim", false)
			character:SetAttribute("RotationLocked", false)
			if cast.AirHold then
				cast.AirHold:Destroy()
				cast.AirHold = nil
			end
			if cast.StateConn then
				cast.StateConn:Disconnect()
				cast.StateConn = nil
			end
		end
	end)
end

local function registerCastActivation(character: Model, cast: ActiveCast): number
	local actId = ProgressionService.BeginSkillActivation(character, cast.SkillId)
	cast.ActivationId = actId
	return actId
end

local function cleanupCast(player: any, character: Model?, cast: ActiveCast)
	local wasActiveCast = activeCasts[player] == cast
	if wasActiveCast then
		activeCasts[player] = nil
	end
	if character and character.Parent then
		character:SetAttribute("SkillFreeAim", false)
		character:SetAttribute("RotationLocked", false)
		character:SetAttribute("AstaSwordBlock", false)
		character:SetAttribute("GomuGatlingChanneling", nil)
		character:SetAttribute("OraBarrageChanneling", nil)
		character:SetAttribute("SuperArmorHits", nil)
		if wasActiveCast then
			character:SetAttribute("ActiveSkillId", nil)
			character:SetAttribute("SharinganExecutingCopy", nil)
			character:SetAttribute("SharinganCopyNoCursed", nil)
			character:SetAttribute("SharinganCopyNoSpecialVFX", nil)
			if cast.ActivationId ~= nil and character:GetAttribute("ActiveSkillActivationId") == cast.ActivationId then
				character:SetAttribute("ActiveSkillActivationId", nil)
			end
		end
		if wasActiveCast and StateManager.GetState(character) == Constants.States.Attacking then
			StateManager.SetState(character, Constants.States.Idle)
		end
	end
	if cast.AirHold then
		cast.AirHold:Destroy()
		cast.AirHold = nil
	end
	if character and character.Parent then
		local r = character:FindFirstChild("HumanoidRootPart")
		if r then
			local orphanHold = r:FindFirstChild("SkillAirHold")
			if orphanHold then
				orphanHold:Destroy()
			end
			local orphanYari = r:FindFirstChild("LuffyYariBV")
			if orphanYari then
				orphanYari:Destroy()
			end
			local orphanBaz = r:FindFirstChild("LuffyBazookaDashBV")
			if orphanBaz then
				orphanBaz:Destroy()
			end
		end
		for _, tagName in { "GomuBazookaHitbox", "GomuYariHitbox" } do
			local orphanHB = character:FindFirstChild(tagName)
			if orphanHB then
				orphanHB:Destroy()
			end
		end
	end
	if cast.StateConn then
		cast.StateConn:Disconnect()
		cast.StateConn = nil
	end
end

local function getSkillAimDirection(character: Model, cast: ActiveCast): Vector3
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- Se a habilidade foi encadeada da Órbita Shunpo, mira automaticamente no alvo cercado mesmo em movimento
	if cast.LockedTarget and cast.LockedTarget.Parent and root then
		local tHum = cast.LockedTarget:FindFirstChildOfClass("Humanoid")
		local tRoot = cast.LockedTarget:FindFirstChild("HumanoidRootPart") :: BasePart?
		if tHum and tHum.Health > 0 and tRoot then
			local delta = tRoot.Position - root.Position
			if delta.Magnitude > 0.05 then
				local unit = delta.Unit
				local flatT = Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z)
				if (flatT - root.Position).Magnitude > 0.05 then
					root.CFrame = CFrame.lookAt(root.Position, flatT)
				end
				return unit
			end
		end
	end

	if cast.IsAirborne then
		if cast.AimDirection and cast.AimDirection.Magnitude > 0.05 then
			return cast.AimDirection.Unit
		end
		if root then
			return root.CFrame.LookVector.Unit
		end
		return Vector3.new(0, 0, -1)
	end

	if root then
		local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flatLook.Magnitude > 0.05 then
			return flatLook.Unit
		end
	end
	return Vector3.new(0, 0, -1)
end

type ConeHit = {
	Model: Model,
	Distance: number,
}

-- Hitbox em forma de cone: no chão segue o plano horizontal; no ar segue qualquer ângulo 3D da mira livre
local function queryConeTargets(
	attacker: Model,
	mouthPos: Vector3,
	aimDir: Vector3,
	range: number,
	startRadius: number,
	endRadius: number,
	is3D: boolean
): { ConeHit }
	local dir = aimDir.Unit
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { attacker }

	local boxCenter = mouthPos + dir * (range * 0.5)
	local boxSize = Vector3.new(endRadius * 2 + 4, endRadius * 2 + 4, range + 2)
	local boxCFrame = safeLookAt(boxCenter, dir)
	local parts = Workspace:GetPartBoundsInBox(boxCFrame, boxSize, overlapParams)

	local hits: { ConeHit } = {}
	local seen: { [Model]: boolean } = {}

	for _, part in parts do
		local model = part:FindFirstAncestorOfClass("Model")
		if not model or seen[model] then
			continue
		end

		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local targetRoot = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or humanoid.Health <= 0 or not targetRoot or model:GetAttribute("GrabLocked") then
			continue
		end

		local toTarget = targetRoot.Position - mouthPos
		if is3D then
			local along = toTarget:Dot(dir)
			if along < 0 or along > range then
				continue
			end
			local perpDist = (toTarget - dir * along).Magnitude
			local coneRadius = startRadius + (along / range) * (endRadius - startRadius)
			if perpDist <= (coneRadius + 1.5) then
				seen[model] = true
				ProgressionService.TagHit(attacker, model, nil)
				table.insert(hits, { Model = model, Distance = along })
			end
		else
			local flatForward = Vector3.new(dir.X, 0, dir.Z)
			if flatForward.Magnitude < 0.01 then
				continue
			end
			flatForward = flatForward.Unit

			local flatTo = Vector3.new(toTarget.X, 0, toTarget.Z)
			local along = flatTo:Dot(flatForward)
			if along < 0 or along > range then
				continue
			end

			local perpDist = (flatTo - flatForward * along).Magnitude
			local coneRadius = startRadius + (along / range) * (endRadius - startRadius)
			if perpDist <= (coneRadius + 1.2) and math.abs(toTarget.Y) <= (coneRadius + 3.0) then
				seen[model] = true
				ProgressionService.TagHit(attacker, model, nil)
				table.insert(hits, { Model = model, Distance = along })
			end
		end
	end

	return hits
end

local function startCooldown(player: any, skillId: string, slotIndex: number, cooldown: number, vfxRemote: RemoteEvent)
	if noCooldowns[player] then
		return
	end
	local isPlayer = typeof(player) == "Instance" and player:IsA("Player")
	local char = if isPlayer
		then (player :: Player).Character
		elseif typeof(player) == "Instance" and player:IsA("Model") then player :: Model
		else nil
	local effCooldown = if char and char:GetAttribute("Awakened") == true
		then cooldown * Constants.Awakening.CooldownMultiplier
		else cooldown
	local playerCooldowns = lastUsed[player]
	if not playerCooldowns then
		playerCooldowns = {}
		lastUsed[player] = playerCooldowns
	end
	if char and char:GetAttribute("SharinganExecutingCopy") == true and skillId ~= "Sharingan" then
		playerCooldowns["SharinganCopy_" .. skillId] = os.clock() - (cooldown - effCooldown)
		return
	end
	playerCooldowns[skillId] = os.clock() - (cooldown - effCooldown)
	if isPlayer and (player :: Player).Parent then
		vfxRemote:FireClient(player :: Player, "SkillCooldown", {
			Slot = slotIndex,
			Cooldown = effCooldown,
		})
	end
end

local function executeRoar(
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	castTokenCounter += 1
	local myToken = castTokenCounter
	local windupTime = 0.28
	local maxChannelTime = (skill.MaxHoldDuration :: number?) or 5.0
	local recoveryTime = 0.22
	local maxTotalDuration = windupTime + maxChannelTime + recoveryTime
	local maxTicks = 25
	local tickInterval = maxChannelTime / maxTicks -- 0.20s -> 25 ticks em 5.0s

	-- Cone estilo shotgun em 3 zonas (dano total exato em 5s: 35 / 20 / 15):
	-- Zona 1 (bem perto, antes do fim dos socos): 0..4.5 studs -> 1.4/tick (35 total)
	-- Zona 2 (3x a distância da Zona 1): 4.5..18.0 studs -> 0.8/tick (20 total)
	-- Zona 3 (restante até 48 studs): 18.0..48.0 studs -> 0.6/tick (15 total)
	local zone1End = 4.5
	local zone2End = zone1End + (zone1End * 3) -- 18.0 studs
	local zone1TickDmg = 35 / maxTicks
	local zone2TickDmg = 20 / maxTicks
	local zone3TickDmg = 15 / maxTicks

	local cast: ActiveCast = {
		SkillId = "Roar",
		SlotIndex = slotIndex,
		Cooldown = skill.Cooldown,
		Token = myToken,
		Released = false,
		IsAirborne = false,
		AimDirection = nil,
		AirHold = nil,
		StateConn = nil,
	}
	activeCasts[player] = cast
	local roarActId = registerCastActivation(character, cast)

	StateManager.SetState(character, Constants.States.Attacking, maxTotalDuration)
	setupAirSkillControl(character, cast, initialAimDir)

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 2
		humanoid.JumpPower = 0
	end

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "Roar",
		Duration = maxTotalDuration,
		Windup = windupTime,
		MaxChannel = maxChannelTime,
	})

	task.spawn(function()
		task.wait(windupTime)

		if not character.Parent or activeCasts[player] ~= cast or StateManager.GetState(character) ~= Constants.States.Attacking then
			cleanupCast(player, character, cast)
			return
		end

		local channelStart = os.clock()
		local minBurstTime = 0.28
		local tickCount = 0

		while character.Parent
			and activeCasts[player] == cast
			and StateManager.GetState(character) == Constants.States.Attacking
		do
			local channelElapsed = os.clock() - channelStart
			if tickCount >= maxTicks or channelElapsed >= (maxChannelTime + 0.25) then
				break
			end
			if cast.Released and channelElapsed >= minBurstTime then
				break
			end

			local currentRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not currentRoot then
				break
			end

			local head = character:FindFirstChild("Head") :: BasePart?
			local mouthPos = if head
				then (head.CFrame * CFrame.new(0, -0.1, -0.6)).Position
				else (currentRoot.CFrame * CFrame.new(0, 1.4, -0.8)).Position

			local aimDir = getSkillAimDirection(character, cast)
			local hits = queryConeTargets(character, mouthPos, aimDir, 48, 2.4, 15.0, cast.IsAirborne)
			tickCount += 1

			if HitboxDebugger.HasSubscribers() then
				-- Mostra as 3 zonas da hitbox do cone (Perto, Média, Longe)
				local z1Mid = mouthPos + aimDir * 2.25
				local z2Mid = mouthPos + aimDir * 11.25
				local z3Mid = mouthPos + aimDir * 33.0
				HitboxDebugger.EmitBox(vfxRemote, safeLookAt(z1Mid, aimDir), Vector3.new(6.0, 5.2, 4.5), Color3.fromRGB(255, 55, 55), tickInterval)
				HitboxDebugger.EmitBox(vfxRemote, safeLookAt(z2Mid, aimDir), Vector3.new(10.7, 7.6, 13.5), Color3.fromRGB(255, 145, 35), tickInterval)
				HitboxDebugger.EmitBox(vfxRemote, safeLookAt(z3Mid, aimDir), Vector3.new(22.1, 13.0, 30.0), Color3.fromRGB(255, 225, 65), tickInterval)
			end

			local pushDir = if cast.IsAirborne
				then Vector3.new(aimDir.X, aimDir.Y * 0.4, aimDir.Z)
				else aimDir
			if pushDir.Magnitude > 0.01 then
				pushDir = pushDir.Unit
			end

			table.sort(hits, function(a, b)
				return a.Distance < b.Distance
			end)
			local roarProtected: { [Model]: boolean } = {}
			local bodyHalfDepth = 0.6

			for _, hit in hits do
				local target = hit.Model
				if roarProtected[target] then
					continue
				end
				local defOwner = CombatUtils.GetDefenseCloneOwner(target)
				if defOwner then
					roarProtected[defOwner] = true
					CombatUtils.NotifyDefenseCloneHit(target, 0.30)
				end
				local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
				local targetRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not targetHumanoid or not targetRoot then
					continue
				end
				if not CombatUtils.HasWorldLineOfSight(mouthPos, targetRoot.Position, { character, target }) then
					continue
				end
				if CombatUtils.TryTriggerPerfectDash(currentRoot, target, vfxRemote, false) then
					continue
				end

				-- Se o inimigo encostar na linha entre duas hitboxes, toma apenas o dano da hitbox maior
				local minAlong = hit.Distance - bodyHalfDepth
				local tickDamage = if minAlong <= zone1End
					then zone1TickDmg
					elseif minAlong <= zone2End then zone2TickDmg
					else zone3TickDmg

				if CombatUtils.IsBlockingAttack(currentRoot, target, targetRoot) then
					local isGB = skill.GuardBreak == true
					local blockedDmg = CombatUtils.ApplyBlockedDamage(targetHumanoid, tickDamage, isGB)
					if isGB then
						targetRoot.AssemblyLinearVelocity = Vector3.zero
						StateManager.SetState(target, Constants.States.Stunned, 1.5)
						ProgressionService.RegisterSkillHit(character, target, "Roar", roarActId)
						StatusEffectService.Apply(target, character, "Fire", { SourceSkillId = "Roar" })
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

				targetHumanoid:TakeDamage(tickDamage)
				ProgressionService.RegisterSkillHit(character, target, "Roar", roarActId)
				StatusEffectService.Apply(target, character, "Fire", { SourceSkillId = "Roar" })
				StateManager.SetState(target, Constants.States.Stunned, 0.24)
				applyPush(targetRoot, pushDir, 3.2, 0, 0.07)

				vfxRemote:FireAllClients("SkillHit", {
					Attacker = character,
					Target = target,
					SkillId = "Roar",
					Damage = tickDamage,
					Heavy = (tickCount % 4 == 0),
				})
			end

			task.wait(tickInterval)
		end

		if activeCasts[player] ~= cast then
			return
		end

		vfxRemote:FireAllClients("SkillStop", {
			Character = character,
			SkillId = "Roar",
			Recovery = recoveryTime,
		})

		startCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

		if character.Parent and StateManager.GetState(character) == Constants.States.Attacking then
			StateManager.SetState(character, Constants.States.Attacking, recoveryTime)
			local hum = character:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.WalkSpeed = 2
				hum.JumpPower = 0
			end
		end

		task.delay(recoveryTime, function()
			cleanupCast(player, character, cast)
		end)
	end)
end

local function findValidEnemyFromParts(parts: { BasePart }, attacker: Model?): Model?
	return CombatUtils.FindPriorityEnemyFromParts(parts, attacker, nil)
end

local function executeIronFist(
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	castTokenCounter += 1
	local myToken = castTokenCounter
	local windupTime = 0.24
	local dashTime = 0.42
	local impactHoldTime = 0.34
	local recoveryTime = 0.18
	local maxTotalDuration = windupTime + dashTime + impactHoldTime

	local cast: ActiveCast = {
		SkillId = "IronFist",
		SlotIndex = slotIndex,
		Cooldown = skill.Cooldown,
		Token = myToken,
		Released = false,
		IsAirborne = false,
		AimDirection = nil,
		AirHold = nil,
		StateConn = nil,
	}
	activeCasts[player] = cast
	local ironFistActId = registerCastActivation(character, cast)

	StateManager.SetState(character, Constants.States.Attacking, maxTotalDuration)
	setupAirSkillControl(character, cast, initialAimDir)

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
	end

	startCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "IronFist",
		Duration = windupTime + dashTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)

		if not character.Parent or activeCasts[player] ~= cast or StateManager.GetState(character) ~= Constants.States.Attacking then
			cleanupCast(player, character, cast)
			return
		end

		runPathDashSkill({
			Player = player,
			Character = character,
			Cast = cast,
			VfxRemote = vfxRemote,
			SkillId = "IronFist",
			DashSpeed = 72,
			DashTime = dashTime,
			Width = 4.0,
			Height = 6.0,
			BackPad = 1.5,
			EndPad = Constants.Combat.M1HitboxSize.Z,
			DebugColor = Color3.fromRGB(255, 100, 25),
			BVName = "IronFistDash",
			StopOnHit = true,
			OnFinish = function(hitTarget, approachOrigin, dashDir)
				if hitTarget then
					local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
					local targetRoot = hitTarget:FindFirstChild("HumanoidRootPart") :: BasePart?
					if targetHumanoid and targetRoot and CombatUtils.TryTriggerSuperSpeedDodge(approachOrigin, hitTarget, vfxRemote, false) then
						vfxRemote:FireAllClients("SkillStop", {
							Character = character,
							SkillId = "IronFist",
							Recovery = recoveryTime,
						})
						StateManager.SetState(character, Constants.States.Attacking, recoveryTime)
						local postHum = character:FindFirstChildOfClass("Humanoid")
						if postHum then
							postHum.WalkSpeed = 0
							postHum.JumpPower = 0
						end
						task.delay(recoveryTime, function()
							cleanupCast(player, character, cast)
						end)
						return
					end
					local isBlocking = targetRoot ~= nil and CombatUtils.IsBlockingAttack(approachOrigin, hitTarget, targetRoot)
					local guardBroken = isBlocking and (skill.GuardBreak == true)
					local blocked = isBlocking and not guardBroken

					vfxRemote:FireAllClients("SkillImpact", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "IronFist",
						Duration = impactHoldTime,
						Blocked = blocked or guardBroken,
					})

					if targetHumanoid and targetRoot then
						local knockDir = if cast.IsAirborne
							then Vector3.new(dashDir.X, math.max(0.1, dashDir.Y), dashDir.Z).Unit
							else Vector3.new(dashDir.X, 0, dashDir.Z).Unit

						if blocked then
							local blockedDmg = CombatUtils.ApplyBlockedDamage(targetHumanoid, skill.Damage, false)
							applyPush(targetRoot, knockDir, 24, 0, 0.14)
							vfxRemote:FireAllClients("BlockedHit", {
								Attacker = character,
								Target = hitTarget,
								Damage = blockedDmg,
							})
						elseif guardBroken then
							targetRoot.AssemblyLinearVelocity = Vector3.zero
							local blockedDmg = CombatUtils.ApplyBlockedDamage(targetHumanoid, skill.Damage, true)
							StateManager.SetState(hitTarget, Constants.States.Stunned, 1.5)
							ProgressionService.RegisterSkillHit(character, hitTarget, "IronFist", ironFistActId)
							StatusEffectService.Apply(hitTarget, character, "Fire", { SourceSkillId = "IronFist" })
							vfxRemote:FireAllClients("GuardBreak", {
								Attacker = character,
								Target = hitTarget,
								Damage = blockedDmg,
								Duration = 1.5,
							})
						else
							targetHumanoid:TakeDamage(skill.Damage)
							ProgressionService.RegisterSkillHit(character, hitTarget, "IronFist", ironFistActId)
							StatusEffectService.Apply(hitTarget, character, "Fire", { SourceSkillId = "IronFist" })
							StateManager.SetState(hitTarget, Constants.States.Stunned, 1.15)
							applyPush(targetRoot, knockDir, 95, 24, 0.32)
							vfxRemote:FireAllClients("SkillHit", {
								Attacker = character,
								Target = hitTarget,
								SkillId = "IronFist",
								Damage = skill.Damage,
								Heavy = true,
							})
						end
					end

					StateManager.SetState(character, Constants.States.Attacking, impactHoldTime)
					local postHum = character:FindFirstChildOfClass("Humanoid")
					if postHum then
						postHum.WalkSpeed = 0
						postHum.JumpPower = 0
					end
					task.delay(impactHoldTime, function()
						cleanupCast(player, character, cast)
					end)
				else
					StateManager.SetState(character, Constants.States.Attacking, recoveryTime)
					local postHum = character:FindFirstChildOfClass("Humanoid")
					if postHum then
						postHum.WalkSpeed = 0
						postHum.JumpPower = 0
					end
					task.delay(recoveryTime, function()
						cleanupCast(player, character, cast)
					end)
				end
			end,
		})
	end)
end

local function executeExplodingFlameBlade(
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	castTokenCounter += 1
	local myToken = castTokenCounter
	local windupTime = 0.16
	local recoveryTime = 0.20

	local cast: ActiveCast = {
		SkillId = "ExplodingFlameBlade",
		SlotIndex = slotIndex,
		Cooldown = skill.Cooldown,
		Token = myToken,
		Released = false,
		IsAirborne = false,
		AimDirection = nil,
		AirHold = nil,
		StateConn = nil,
	}
	activeCasts[player] = cast
	local efbActId = registerCastActivation(character, cast)

	StateManager.SetState(character, Constants.States.Attacking, windupTime + recoveryTime + 0.1)
	setupAirSkillControl(character, cast, initialAimDir)
	-- Trava rotação contra ShiftLock durante toda a animação da Skill 3 do Natsu
	character:SetAttribute("RotationLocked", true)

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.AutoRotate = false
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
	end

	startCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "ExplodingFlameBlade",
		Duration = windupTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		if cast.AirHold then
			cast.AirHold:Destroy()
			cast.AirHold = nil
		end

		local grabDir = getSkillAimDirection(character, cast)
		local lungeBV = Instance.new("BodyVelocity")
		lungeBV.Name = "GrabLungeBV"
		lungeBV.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		lungeBV.Velocity = grabDir * 28
		lungeBV.Parent = root

		local hitboxOffset = CFrame.new(0, 0, -3.5)
		local hitboxSize = Vector3.new(6.8, 6.8, 7.6)
		local hitboxPart = Instance.new("Part")
		hitboxPart.Name = "ExplodingFlameBladeHitbox"
		hitboxPart.Shape = Enum.PartType.Block
		hitboxPart.Size = hitboxSize
		hitboxPart.Transparency = 1
		hitboxPart.CanCollide = false
		hitboxPart.CanQuery = false
		hitboxPart.CanTouch = false
		hitboxPart.Massless = true
		hitboxPart.CFrame = root.CFrame * hitboxOffset
		hitboxPart.Parent = character

		local hbWeld = Instance.new("WeldConstraint")
		hbWeld.Part0 = root
		hbWeld.Part1 = hitboxPart
		hbWeld.Parent = hitboxPart

		HitboxDebugger.EmitAttached(vfxRemote, root, hitboxOffset, hitboxSize, "Block", Color3.fromRGB(255, 85, 25), windupTime, "ExplodingFlameBlade")

		local hitTarget: Model? = nil
		local startWait = os.clock()
		while (os.clock() - startWait) < windupTime do
			if not character.Parent or activeCasts[player] ~= cast or StateManager.GetState(character) ~= Constants.States.Attacking then
				break
			end
			grabDir = getSkillAimDirection(character, cast)
			lungeBV.Velocity = grabDir * 28

			local overlapParams = OverlapParams.new()
			overlapParams.FilterType = Enum.RaycastFilterType.Exclude
			overlapParams.FilterDescendantsInstances = { character }
			local parts = Workspace:GetPartsInPart(hitboxPart, overlapParams)
			local found = findValidEnemyFromParts(parts, character)
			if found then
				hitTarget = found
				break
			end
			task.wait(0.02)
		end

		if hitboxPart.Parent then
			hitboxPart:Destroy()
		end
		HitboxDebugger.ClearAttached(vfxRemote, root, "ExplodingFlameBlade")
		if lungeBV.Parent then
			lungeBV:Destroy()
		end

		if not character.Parent or activeCasts[player] ~= cast or StateManager.GetState(character) ~= Constants.States.Attacking then
			cleanupCast(player, character, cast)
			return
		end

		local currentRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not currentRoot then
			cleanupCast(player, character, cast)
			return
		end

		-- Sem alvo -> recuperação curta
		if not hitTarget then
			vfxRemote:FireAllClients("SkillStop", {
				Character = character,
				SkillId = "ExplodingFlameBlade",
				Recovery = recoveryTime,
			})
			StateManager.SetState(character, Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				cleanupCast(player, character, cast)
			end)
			return
		end

		local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
		local targetRoot = hitTarget:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not targetHumanoid or targetHumanoid.Health <= 0 or not targetRoot then
			cleanupCast(player, character, cast)
			StateManager.SetState(character, Constants.States.Idle)
			return
		end

		if CombatUtils.TryTriggerSuperSpeedDodge(currentRoot, hitTarget, vfxRemote, false, true) then
			vfxRemote:FireAllClients("SkillStop", {
				Character = character,
				SkillId = "ExplodingFlameBlade",
				Recovery = recoveryTime,
			})
			StateManager.SetState(character, Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				cleanupCast(player, character, cast)
			end)
			return
		end

		-- Skill é bloqueável: se o alvo estiver defendendo de frente, não agarra e aplica 20% (ou 0 a 1 HP)
		if CombatUtils.IsBlockingAttack(currentRoot, hitTarget, targetRoot) then
			local knockDir = if cast.IsAirborne
				then Vector3.new(grabDir.X, grabDir.Y, grabDir.Z).Unit
				else Vector3.new(grabDir.X, 0, grabDir.Z).Unit
			local blockedDmg = CombatUtils.ApplyBlockedDamage(targetHumanoid, skill.Damage, false)
			applyPush(targetRoot, knockDir, 18, 0, 0.12)
			vfxRemote:FireAllClients("BlockedHit", {
				Attacker = character,
				Target = hitTarget,
				Damage = blockedDmg,
			})
			vfxRemote:FireAllClients("SkillStop", {
				Character = character,
				SkillId = "ExplodingFlameBlade",
				Recovery = recoveryTime,
			})
			StateManager.SetState(character, Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				cleanupCast(player, character, cast)
			end)
			return
		end

		-- GRAB CONECTOU: inicia sequência coreografada sem interrupções e imune à gravidade
		character:SetAttribute("SkillFreeAim", false)
	character:SetAttribute("RotationLocked", false)
	character:SetAttribute("GrabLocked", false)
	character:SetAttribute("YujiSprinting", false)
	character:SetAttribute("AstaSwordBlock", false)
		character:SetAttribute("GrabLocked", true)
		hitTarget:SetAttribute("GrabLocked", true)
		ProgressionService.TagHit(character, hitTarget)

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
		local explosionTime = GrabPaths.ExplosionTime
		local grabTotalDur = GrabPaths.TotalDuration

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

		StateManager.SetState(character, Constants.States.Attacking, grabTotalDur + 0.1)
		StateManager.SetState(hitTarget, Constants.States.Stunned, explosionTime + 1.35)

		vfxRemote:FireAllClients("GrabCutscene", {
			Attacker = character,
			Target = hitTarget,
			SkillId = "ExplodingFlameBlade",
			OriginCF = originCF,
			VictimStartCF = victimStartCF,
			ExplosionTime = explosionTime,
			Duration = grabTotalDur,
		})

		local hbConn: RBXScriptConnection? = nil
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
				CombatUtils.RestoreUprightRoot(hitTarget)
			end
		end

		local grabStartClock = os.clock()
		local exploded = false
		local finished = false

		hbConn = RunService.Heartbeat:Connect(function()
			local elapsed = os.clock() - grabStartClock
			if not character.Parent or not hitTarget.Parent or (attHum and attHum.Health <= 0) then
				if hbConn then
					hbConn:Disconnect()
					hbConn = nil
				end
				if not finished then
					finished = true
					unlockVictim()
					unlockAttacker()
					cleanupCast(player, character, cast)
					if character.Parent then
						StateManager.SetState(character, Constants.States.Idle)
					end
					if hitTarget.Parent then
						StateManager.SetState(hitTarget, Constants.States.Idle)
					end
				end
				return
			end

			if currentRoot.Parent then
				currentRoot.CFrame = originCF
				currentRoot.AssemblyLinearVelocity = Vector3.zero
			end

			if not exploded then
				if elapsed >= explosionTime then
					exploded = true
					local peakCF = GrabPaths.GetExplodingFlameBladeVictimCFrame(originCF, explosionTime, victimStartCF)
					if targetRoot.Parent then
						targetRoot.CFrame = peakCF
						targetRoot.AssemblyLinearVelocity = Vector3.zero
					end
					unlockVictim()

					if targetHumanoid.Parent and targetHumanoid.Health > 0 then
						targetHumanoid:TakeDamage(skill.Damage)
						ProgressionService.RegisterSkillHit(character, hitTarget, "ExplodingFlameBlade", efbActId)
						StatusEffectService.Apply(hitTarget, character, "Fire", { SourceSkillId = "ExplodingFlameBlade" })
						StateManager.SetState(hitTarget, Constants.States.Stunned, 1.35)
						if targetRoot.Parent then
							local blastDir = (originCF.LookVector * 0.88 + Vector3.new(0, 0.38, 0)).Unit
							applyPush(targetRoot, blastDir, 88, 22, 0.28)
						end
						vfxRemote:FireAllClients("SkillHit", {
							Attacker = character,
							Target = hitTarget,
							SkillId = "ExplodingFlameBlade",
							Damage = skill.Damage,
							Heavy = true,
						})
					end
				else
					if targetRoot.Parent then
						targetRoot.CFrame = GrabPaths.GetExplodingFlameBladeVictimCFrame(originCF, elapsed, victimStartCF)
						targetRoot.AssemblyLinearVelocity = Vector3.zero
					end
				end
			elseif elapsed >= grabTotalDur then
				if hbConn then
					hbConn:Disconnect()
					hbConn = nil
				end
				if not finished then
					finished = true
					unlockAttacker()
					cleanupCast(player, character, cast)
					if character.Parent and StateManager.GetState(character) == Constants.States.Attacking then
						StateManager.SetState(character, Constants.States.Idle)
					end
				end
			end
		end)
	end)
end

local function findGroundBelow(originPos: Vector3, maxDrop: number): (Vector3, boolean)
	local excluded: { Instance } = {}
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(excluded, child)
		end
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = excluded

	local result = Workspace:Raycast(originPos + Vector3.new(0, 4, 0), Vector3.new(0, -(maxDrop + 4), 0), rayParams)
	if result then
		return result.Position, true
	end
	return originPos, false
end

local function collectModelsInOrientedBox(attacker: Model, boxCF: CFrame, boxSize: Vector3): { Model }
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { attacker }

	local parts = Workspace:GetPartBoundsInBox(boxCF, boxSize, overlapParams)
	local hits: { Model } = {}
	local seen: { [Model]: boolean } = {}

	for _, part in parts do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and not seen[model] and CombatUtils.IsHostileTarget(attacker, model) then
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			local r = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if humanoid and humanoid.Health > 0 and r then
				seen[model] = true
				ProgressionService.TagHit(attacker, model, nil)
				table.insert(hits, model)
			end
		end
	end

	return hits
end

local function executeWingAttack(
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	castTokenCounter += 1
	local myToken = castTokenCounter
	local totalAnimDur = 3.50
	local slamTime = 2.52
	local windupTime = 1.50

	local cast: ActiveCast = {
		SkillId = "WingAttack",
		SlotIndex = slotIndex,
		Cooldown = skill.Cooldown,
		Token = myToken,
		Released = false,
		IsAirborne = false,
		AimDirection = nil,
		AirHold = nil,
		StateConn = nil,
	}
	activeCasts[player] = cast
	local wingActId = registerCastActivation(character, cast)

	StateManager.SetState(character, Constants.States.Attacking, totalAnimDur)
	setupAirSkillControl(character, cast, initialAimDir)

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
	end

	startCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "WingAttack",
		Duration = totalAnimDur,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(slamTime)

		if not character.Parent or activeCasts[player] ~= cast or StateManager.GetState(character) ~= Constants.States.Attacking then
			cleanupCast(player, character, cast)
			return
		end

		local currentRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not currentRoot then
			cleanupCast(player, character, cast)
			return
		end

		local aimDir = getSkillAimDirection(character, cast)
		-- +50% para todos os lados (22 -> 33 comprimento, 10.6 -> 15.9 largura, 8.5 -> 12.75 altura)
		local roadLength = 33.0
		local roadWidth = 15.9
		local slamBoxCF = safeLookAt(currentRoot.Position + aimDir * 12.5, aimDir)
		local slamBoxSize = Vector3.new(roadWidth, 12.75, roadLength)

		HitboxDebugger.EmitBox(
			vfxRemote,
			slamBoxCF,
			slamBoxSize,
			Color3.fromRGB(255, 110, 25),
			0.28
		)

		-- Impacto inicial em área (formato de duas colunas à frente) causando 30 de dano
		local hits = CombatUtils.SortAndFilterDefenseBarriers(currentRoot.Position, collectModelsInOrientedBox(character, slamBoxCF, slamBoxSize))
		for _, target in hits do
			CombatUtils.NotifyDefenseCloneHit(target, 0.25)
			local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
			local targetRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not targetHumanoid or not targetRoot then
				continue
			end
			if CombatUtils.TryTriggerPerfectDash(currentRoot, target, vfxRemote, false) then
				continue
			end

			if CombatUtils.IsBlockingAttack(currentRoot, target, targetRoot) then
				local blockedDmg = CombatUtils.ApplyBlockedDamage(targetHumanoid, skill.Damage, false)
				applyPush(targetRoot, aimDir, 18, 0, 0.12)
				vfxRemote:FireAllClients("BlockedHit", {
					Attacker = character,
					Target = target,
					Damage = blockedDmg,
				})
				continue
			end

			local away = targetRoot.Position - currentRoot.Position
			local awayDir = if away.Magnitude > 0.1 then away.Unit else aimDir
			local knockDir = (awayDir * 0.6 + aimDir * 0.4).Unit
			targetHumanoid:TakeDamage(skill.Damage)
			ProgressionService.RegisterSkillHit(character, target, "WingAttack", wingActId)
			StatusEffectService.Apply(target, character, "Fire", { SourceSkillId = "WingAttack" })
			StateManager.SetState(target, Constants.States.Stunned, 0.65)
			applyPush(targetRoot, knockDir, 32, 12, 0.2)

			vfxRemote:FireAllClients("SkillHit", {
				Attacker = character,
				Target = target,
				SkillId = "WingAttack",
				Damage = skill.Damage,
				Heavy = true,
			})
		end

		-- Detecta APENAS superfícies realmente tocadas pelos dois chicotes de fogo
		-- (inclui paredes verticais e chão; no ar sem encostar em nada -> 0 fogo)
		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		local excluded: { Instance } = {}
		for _, m in Workspace:GetChildren() do
			if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") then
				table.insert(excluded, m)
			elseif m:IsA("Folder") and m.Name == "VFX" then
				table.insert(excluded, m)
			end
		end
		rayParams.FilterDescendantsInstances = excluded
		rayParams.IgnoreWater = true

		local safeUp = if math.abs(aimDir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
		local rightVec = aimDir:Cross(safeUp).Unit
		local upVec = rightVec:Cross(aimDir).Unit

		type FirePatch = { Pos: Vector3, Normal: Vector3, Radius: number }
		local patches: { FirePatch } = {}
		local function addFirePatch(pos: Vector3, normal: Vector3, radius: number)
			for _, existing in patches do
				if (existing.Pos - pos).Magnitude < 3.2 and existing.Normal:Dot(normal) > 0.7 then
					return
				end
			end
			table.insert(patches, { Pos = pos, Normal = normal, Radius = radius })
		end

		for _, laneSide in { -1, 1 } do
			local laneOffsetVec = rightVec * (laneSide * 3.9)
			local maxFloorDist = roadLength - 1.5

			-- 1) Raycasts horizontais/frontais ao longo do chicote (pegam paredes verticais ou rampas íngremes)
			for _, yOff in { 0.8, -1.6, -3.5 } do
				local originFwd = currentRoot.Position + laneOffsetVec + upVec * yOff
				local wallRes = Workspace:Raycast(originFwd, aimDir * (roadLength + 1.0), rayParams)
				if wallRes and wallRes.Instance and wallRes.Instance.CanCollide then
					addFirePatch(wallRes.Position, wallRes.Normal, 4.8)
					if yOff > -2.5 then
						maxFloorDist = math.min(maxFloorDist, math.max(0, wallRes.Distance - 0.8))
					end
				end
			end

			-- 2) Amostras ao longo do chicote até o chão alcançável (não gera fogo suspenso no vazio/ar)
			local d = 3.5
			while d <= maxFloorDist do
				local probeOrigin = currentRoot.Position + laneOffsetVec + aimDir * d + Vector3.new(0, 1.4, 0)
				local floorRes = Workspace:Raycast(probeOrigin, Vector3.new(0, -7.2, 0), rayParams)
				if floorRes and floorRes.Instance and floorRes.Instance.CanCollide then
					addFirePatch(floorRes.Position, floorRes.Normal, 4.4)
				end
				d += 4.5
			end
		end

		if #patches > 0 then
			local fireDuration = 5.0
			local fireTicks = 20
			local tickInterval = fireDuration / fireTicks -- 0.25s
			local tickDamage = 25 / fireTicks -- 1.25 por tick -> 25 total

			vfxRemote:FireAllClients("WingWhipFirePatches", {
				Attacker = character,
				Patches = patches,
				Duration = fireDuration,
			})

			-- Dano contínuo APENAS perto das manchas onde os chicotes tocaram
			task.spawn(function()
				for _ = 1, fireTicks do
					task.wait(tickInterval)

					for _, p in patches do
						HitboxDebugger.EmitBox(
							vfxRemote,
							CFrame.lookAt(p.Pos, p.Pos + p.Normal),
							Vector3.new(p.Radius * 1.4, p.Radius * 1.4, 4.2),
							Color3.fromRGB(255, 80, 15),
							tickInterval
						)
					end

					local hitThisTick: { [Model]: boolean } = {}
					for _, p in patches do
						local boxCF = CFrame.lookAt(p.Pos + p.Normal * 2.0, p.Pos + p.Normal * 3.0)
						local boxSize = Vector3.new(p.Radius * 1.75, p.Radius * 1.75, 5.2)
						local candidates = CombatUtils.SortAndFilterDefenseBarriers(
							p.Pos,
							collectModelsInOrientedBox(character, boxCF, boxSize),
							hitThisTick
						)
						for _, model in candidates do
							if hitThisTick[model] then
								continue
							end
							hitThisTick[model] = true
							CombatUtils.NotifyDefenseCloneHit(model, tickInterval + 0.14)
							local targetHumanoid = model:FindFirstChildOfClass("Humanoid")
							local targetRoot = model:FindFirstChild("HumanoidRootPart") :: BasePart?
							if not targetHumanoid or targetHumanoid.Health <= 0 or not targetRoot or model:GetAttribute("GrabLocked") then
								continue
							end

							if StateManager.GetState(model) == Constants.States.Blocking then
								local blockedDmg = CombatUtils.ApplyBlockedDamage(targetHumanoid, tickDamage, false)
								vfxRemote:FireAllClients("BlockedHit", {
									Attacker = character,
									Target = model,
									Damage = blockedDmg,
								})
							else
								targetHumanoid:TakeDamage(tickDamage)
								ProgressionService.RegisterSkillHit(character, model, "WingAttack", wingActId)
								StatusEffectService.Apply(model, character, "Fire", { SourceSkillId = "WingAttack" })
								vfxRemote:FireAllClients("SkillHit", {
									Attacker = character,
									Target = model,
									SkillId = "WingAttack",
									Damage = tickDamage,
									Heavy = false,
								})
							end
						end
					end
				end
			end)
		end

		local remaining = math.max(0.05, totalAnimDur - slamTime)
		task.delay(remaining, function()
			cleanupCast(player, character, cast)
		end)
	end)
end

local function getVfxRemote(): RemoteEvent?
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local found = remotes:FindFirstChild(Constants.Remotes.CombatVFX)
		if found and found:IsA("RemoteEvent") then
			return found
		end
	end
	return nil
end

function SkillService.SetNoCooldowns(player: Player, enabled: boolean)
	noCooldowns[player] = enabled
	player:SetAttribute("NoCooldowns", enabled)
	if enabled then
		lastUsed[player] = nil
		local char = player.Character
		local util = if char
			then CharacterRegistry.ResolveUtility(getCharacterConfig(char), char:GetAttribute("Awakened") == true)
			else nil
		UtilitySkills.ResetCooldowns(player, util, getVfxRemote())
	end
end

function SkillService.UpdateAirAim(player: Player, aimDir: Vector3)
	local cast = activeCasts[player]
	if cast and cast.IsAirborne and aimDir.Magnitude > 0.05 then
		cast.AimDirection = aimDir.Unit
	end
end

function SkillService.UpdateUtilityAim(player: Player, aimDir: Vector3?, targetHint: Model?)
	UtilitySkills.UpdateAim(player, aimDir, targetHint)
end

function SkillService.TriggerBlackFlashTiming(player: Player, vfxRemote: RemoteEvent)
	local char = player.Character
	if char and char:GetAttribute("SharinganCopyNoCursed") == true then
		return
	end
	local cast = activeCasts[player]
	if not cast then
		return
	end
	if cast.SkillId ~= "BlackFlash" and cast.SkillId ~= "DivergentFist" then
		return
	end
	if cast.TimingFailed or cast.TimingHit then
		return
	end
	if not cast.TimingWindowOpen then
		-- Jogador apertou cedo / tentou spamar: invalida a chance de Black Flash deste cast
		cast.TimingFailed = true
		if typeof(player) == "Instance" and player:IsA("Player") and player.Parent then
			vfxRemote:FireClient(player, "BlackFlashMissed", {
				Character = player.Character,
			})
		end
		return
	end
	cast.TimingWindowOpen = false
	cast.TimingHit = true
	if typeof(player) == "Instance" and player:IsA("Player") and player.Parent then
		vfxRemote:FireClient(player, "BlackFlashCritArmed", {
			Character = player.Character,
		})
	end
end

runPathDashSkill = function(opts: {
	Player: Player,
	Character: Model,
	Cast: ActiveCast,
	VfxRemote: RemoteEvent,
	SkillId: string,
	DashSpeed: number,
	DashTime: number,
	InitialBurstSpeed: number?,
	InitialBurstTime: number?,
	Width: number,
	Height: number,
	BackPad: number,
	EndPad: number,
	DebugColor: Color3,
	BVName: string,
	StopOnHit: boolean,
	DashStartData: { [string]: any }?,
	BeforeDash: ((startPos: Vector3, dashDir: Vector3) -> ())?,
	OnHit: ((target: Model, approachOrigin: CFrame, dashDir: Vector3, refRoot: BasePart) -> ())?,
	OnFinish: (hitTarget: Model?, approachOrigin: CFrame, dashDir: Vector3, finalRoot: BasePart?) -> (),
})
	local player = opts.Player
	local character = opts.Character
	local cast = opts.Cast
	local vfxRemote = opts.VfxRemote
	local isPlayerOwned = typeof(player) == "Instance" and player:IsA("Player")

	local function isAlive(): boolean
		return character.Parent ~= nil
			and activeCasts[player] == cast
			and StateManager.GetState(character) == Constants.States.Attacking
	end

	local curRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not curRoot then
		cleanupCast(player, character, cast)
		return
	end

	if cast.AirHold then
		cast.AirHold:Destroy()
		cast.AirHold = nil
	end

	local rawAim = getSkillAimDirection(character, cast)
	local dashDir = if rawAim.Magnitude > 0.05 then rawAim.Unit else Vector3.new(0, 0, -1)
	local startPos = curRoot.Position
	local burstTime = math.clamp(opts.InitialBurstTime or 0, 0, opts.DashTime)
	local burstSpeed = opts.InitialBurstSpeed or opts.DashSpeed
	local hasBurst = burstTime > 0.001
	local mainTime = math.max(0, opts.DashTime - burstTime)
	local burstDist = burstSpeed * burstTime
	local dashDist = burstDist + opts.DashSpeed * mainTime
	local pathLen = opts.BackPad + dashDist + opts.EndPad
	local pathCenterDist = (dashDist + opts.EndPad - opts.BackPad) * 0.5
	local pathBoxSize = Vector3.new(opts.Width, opts.Height, pathLen)
	local pathBoxCF = safeLookAt(startPos + dashDir * pathCenterDist, dashDir)
	local approachOrigin = CFrame.new(startPos - dashDir * 1.5)

	if opts.BeforeDash then
		opts.BeforeDash(startPos, dashDir)
	end

	local bv = Instance.new("BodyVelocity")
	bv.Name = opts.BVName
	bv.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
	bv.Velocity = dashDir * (if hasBurst then burstSpeed else opts.DashSpeed)
	bv.Parent = curRoot

	local dashPayload: { [string]: any } = {
		Character = character,
		SkillId = opts.SkillId,
		Duration = opts.DashTime,
	}
	if opts.DashStartData then
		for k, v in opts.DashStartData do
			dashPayload[k] = v
		end
	end
	vfxRemote:FireAllClients("SkillDashStart", dashPayload)

	HitboxDebugger.EmitBox(vfxRemote, pathBoxCF, pathBoxSize, opts.DebugColor, math.max(0.28, opts.DashTime))

	type OrderedCandidate = {
		Model: Model,
		ForwardProj: number,
		SortKey: number,
	}

	local function getOrderedCandidates(): { OrderedCandidate }
		local rawHits = collectModelsInOrientedBox(character, pathBoxCF, pathBoxSize)
		local list: { OrderedCandidate } = {}
		for _, target in rawHits do
			local hum = target:FindFirstChildOfClass("Humanoid")
			local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and hum.Health > 0 and tRoot and not target:GetAttribute("GrabLocked") then
				local rel = tRoot.Position - startPos
				local forwardProj = rel:Dot(dashDir)
				local lateralDist = (rel - dashDir * forwardProj).Magnitude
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

	local hitTarget: Model? = nil
	local switchedToMainSpeed = not hasBurst
	local startClock = os.clock()
	while (os.clock() - startClock) < opts.DashTime do
		if not isAlive() then
			break
		end
		local liveRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not liveRoot then
			break
		end

		-- Se iniciou no ar e tocou o chão durante o mergulho, desativa inclinação 3D e nivela no piso
		-- para nunca cravar o corpo inclinado no chão nem travar/recuar pelo solver de colisão do Humanoid.
		if cast.IsAirborne then
			local dashHum = character:FindFirstChildOfClass("Humanoid")
			local hitY, distBelow = StateManager.RaycastFloorBelow(character, liveRoot, 4.5)
			local touchedGround = (dashHum ~= nil and dashHum.FloorMaterial ~= Enum.Material.Air)
				or (dashDir.Y < -0.04 and hitY ~= nil and distBelow ~= nil and distBelow <= 0.85)
			if touchedGround then
				cast.IsAirborne = false
				character:SetAttribute("SkillFreeAim", false)
				local flatDir = Vector3.new(dashDir.X, 0, dashDir.Z)
				local uprightDir = if flatDir.Magnitude > 0.05 then flatDir.Unit else Vector3.new(0, 0, -1)
				if not isPlayerOwned then
					local curPos = liveRoot.Position
					if dashHum and hitY ~= nil then
						local minStandY = hitY + liveRoot.Size.Y * 0.5 + dashHum.HipHeight + 0.08
						if curPos.Y < minStandY then
							curPos = Vector3.new(curPos.X, minStandY, curPos.Z)
						end
					end
					liveRoot.AssemblyAngularVelocity = Vector3.zero
					liveRoot.CFrame = safeLookAt(curPos, uprightDir)
				end
				if dashDir.Y < -0.62 or flatDir.Magnitude < 0.25 then
					-- Mergulho quase vertical no chão: encerra o dash limpo sem perfurar o piso
					break
				end
				dashDir = uprightDir
				if bv.Parent then
					bv.MaxForce = Vector3.new(1e5, 0, 1e5)
					local curSpd = if (not switchedToMainSpeed and hasBurst) then burstSpeed else opts.DashSpeed
					bv.Velocity = dashDir * curSpd
				end
			end
		end

		local elapsedDash = os.clock() - startClock
		if not switchedToMainSpeed and elapsedDash >= burstTime then
			switchedToMainSpeed = true
			if bv.Parent then
				bv.Velocity = dashDir * opts.DashSpeed
			end
		end
		if not hitTarget then
			local candidates = getOrderedCandidates()
			if #candidates > 0 then
				local expectedTravel: number
				if hasBurst then
					if elapsedDash < burstTime then
						expectedTravel = burstSpeed * elapsedDash
					else
						expectedTravel = math.min(burstDist + opts.DashSpeed * (elapsedDash - burstTime), dashDist)
					end
				else
					expectedTravel = math.min(elapsedDash / opts.DashTime, 1.0) * dashDist
				end
				local actualTravel = math.max(0, (liveRoot.Position - startPos):Dot(dashDir))
				local progress = math.max(expectedTravel, actualTravel)
				if progress + 3.0 >= math.min(candidates[1].ForwardProj, dashDist) then
					hitTarget = candidates[1].Model
					if opts.OnHit and hitTarget then
						opts.OnHit(hitTarget, approachOrigin, dashDir, liveRoot)
					end
					if opts.StopOnHit then
						break
					end
				end
			end
		end
		task.wait(0.02)
	end

	if not hitTarget and isAlive() then
		local finalCheckRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if finalCheckRoot then
			local candidates = getOrderedCandidates()
			if #candidates > 0 then
				hitTarget = candidates[1].Model
				if opts.OnHit and hitTarget then
					opts.OnHit(hitTarget, approachOrigin, dashDir, finalCheckRoot)
				end
			end
		end
	end

	local finalRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local keepClientBrakeBV = false
	if finalRoot then
		local finalHum = character:FindFirstChildOfClass("Humanoid")
		local endFloorY, endDistBelow = StateManager.RaycastFloorBelow(character, finalRoot, 4.5)
		local groundedNow = (finalHum ~= nil and finalHum.FloorMaterial ~= Enum.Material.Air)
			or (endFloorY ~= nil and endDistBelow ~= nil and endDistBelow <= 2.2)

		if cast.IsAirborne and not groundedNow then
			if bv.Parent then
				bv:Destroy()
			end
			if not isPlayerOwned then
				finalRoot.AssemblyLinearVelocity = Vector3.zero
				finalRoot.AssemblyAngularVelocity = Vector3.zero
			end
			local pauseHold = Instance.new("BodyVelocity")
			pauseHold.Name = "SkillAirHold"
			pauseHold.Velocity = Vector3.zero
			pauseHold.MaxForce = Vector3.new(1.5e4, 1e6, 1.5e4)
			pauseHold.Parent = finalRoot
			cast.AirHold = pauseHold
		else
			-- No chão (ou encostando nele): nunca cria SkillAirHold nem deixa SkillFreeAim inclinado.
			-- Para personagens controlados por jogadores, NUNCA reescrever finalRoot.CFrame no servidor após um BodyVelocity rápido
			-- (senão a latência de rede puxa o jogador de volta ao ponto inicial da skill, como no Shunpo).
			cast.IsAirborne = false
			character:SetAttribute("SkillFreeAim", false)
			if isPlayerOwned then
				if bv.Parent and not (opts.StopOnHit and hitTarget ~= nil) then
					keepClientBrakeBV = true
					bv.MaxForce = Vector3.new(1e5, 0, 1e5)
					bv.Velocity = Vector3.zero
					Debris:AddItem(bv, 0.05)
				elseif bv.Parent then
					bv:Destroy()
				end
			else
				if bv.Parent then
					bv:Destroy()
				end
				finalRoot.AssemblyLinearVelocity = Vector3.zero
				finalRoot.AssemblyAngularVelocity = Vector3.zero
				local flatLook = Vector3.new(finalRoot.CFrame.LookVector.X, 0, finalRoot.CFrame.LookVector.Z)
				if flatLook.Magnitude < 0.05 then
					flatLook = Vector3.new(dashDir.X, 0, dashDir.Z)
				end
				local uprightDir = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)
				local pos = finalRoot.Position
				if finalHum and endFloorY ~= nil then
					local minStandY = endFloorY + finalRoot.Size.Y * 0.5 + finalHum.HipHeight + 0.08
					if pos.Y < minStandY then
						pos = Vector3.new(pos.X, minStandY, pos.Z)
					end
				end
				finalRoot.CFrame = safeLookAt(pos, uprightDir)
			end
		end
	end

	if not keepClientBrakeBV and bv.Parent then
		bv:Destroy()
	end

	if not isAlive() then
		cleanupCast(player, character, cast)
		return
	end

	opts.OnFinish(hitTarget, approachOrigin, dashDir, finalRoot)
end

local function getConfigByCharacterId(charId: string): any
	local mod = CharactersFolder:FindFirstChild(charId)
	if mod and mod:IsA("ModuleScript") then
		return require(mod)
	end
	return require(CharactersFolder:WaitForChild("Natsu"))
end

local function findSkillConfigById(sourceCharId: string, skillId: string): any?
	local cfg = getConfigByCharacterId(sourceCharId)
	if cfg then
		if cfg.BaseSkills then
			for _, sk in cfg.BaseSkills do
				if sk.Id == skillId then
					return sk
				end
			end
		end
		if cfg.AwakenedSkills then
			for _, sk in cfg.AwakenedSkills do
				if sk.Id == skillId then
					return sk
				end
			end
		end
	end
	return nil
end

local function recordLastSkill(character: Model, skillId: string, skillName: string, charId: string, wasAwakened: boolean, slotIndex: number)
	character:SetAttribute("LastSkillUsed", skillId)
	character:SetAttribute("LastSkillName", skillName)
	character:SetAttribute("LastSkillCharId", charId)
	character:SetAttribute("LastSkillWasAwakened", wasAwakened)
	character:SetAttribute("LastSkillSlot", slotIndex)
end

local skillCtx: { [string]: any }
skillCtx = {
	Constants = Constants,
	GrabPaths = GrabPaths,
	SharinganCopyConfig = SharinganCopyConfig,
	StateManager = StateManager,
	CombatUtils = CombatUtils,
	CombatService = CombatService,
	ProjectileService = ProjectileService,
	HitboxDebugger = HitboxDebugger,
	DestructionService = DestructionService,
	ProgressionService = ProgressionService,
	StatusEffectService = StatusEffectService,
	CharacterRegistry = CharacterRegistry,
	GetCharacterConfig = getCharacterConfig,
	NoCooldowns = noCooldowns,
	IsSlotHeld = function(player: any, slotIndex: number): boolean
		local map = slotHeld[player]
		return map ~= nil and map[slotIndex] == true
	end,
	SafeLookAt = safeLookAt,
	ApplyPush = applyPush,
	StartCooldown = startCooldown,
	CleanupCast = cleanupCast,
	GetSkillAimDirection = getSkillAimDirection,
	CollectModelsInOrientedBox = collectModelsInOrientedBox,
	FindValidEnemyFromParts = findValidEnemyFromParts,
	RunPathDashSkill = runPathDashSkill,
	ExecuteNpcM1 = function(npc: Model, vfxRemote: RemoteEvent)
		CombatService.ExecuteM1(npc, vfxRemote, true)
	end,
	CreateCharacterRig = RigBuilder.CreateCharacterRig,
	BeginCast = function(
		player: any,
		character: Model,
		skillId: string,
		slotIndex: number,
		cooldown: number,
		totalDuration: number,
		initialAimDir: Vector3?,
		skipAirLock: boolean?
	): ActiveCast
		local prevCast = activeCasts[player]
		if prevCast then
			cleanupCast(player, character, prevCast)
		end

		castTokenCounter += 1
		local cast: ActiveCast = {
			SkillId = skillId,
			SlotIndex = slotIndex,
			Cooldown = cooldown,
			Token = castTokenCounter,
			Released = false,
			IsAirborne = false,
			AimDirection = nil,
			LockedTarget = pendingLockedTarget[player],
			AirHold = nil,
			StateConn = nil,
		}
		pendingLockedTarget[player] = nil
		activeCasts[player] = cast
		registerCastActivation(character, cast)
		character:SetAttribute("ActiveSkillId", skillId)
		StateManager.SetState(character, Constants.States.Attacking, totalDuration)
		if skipAirLock then
			cast.IsAirborne = false
			character:SetAttribute("SkillFreeAim", false)
		else
			setupAirSkillControl(character, cast, initialAimDir)
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.WalkSpeed = 0
			humanoid.JumpPower = 0
		end
		return cast
	end,
	IsCastAlive = function(player: any, character: Model, cast: ActiveCast): boolean
		return character.Parent ~= nil
			and activeCasts[player] == cast
			and StateManager.GetState(character) == Constants.States.Attacking
	end,
	ReleaseAirHold = function(cast: ActiveCast)
		if cast.AirHold then
			cast.AirHold:Destroy()
			cast.AirHold = nil
		end
	end,
	ReattachAirHold = function(character: Model, root: BasePart, cast: ActiveCast)
		if cast.AirHold then
			cast.AirHold:Destroy()
		end
		local hold = Instance.new("BodyVelocity")
		hold.Name = "SkillAirHold"
		hold.Velocity = Vector3.zero
		hold.MaxForce = Vector3.new(1.5e4, 1e6, 1.5e4)
		hold.Parent = root
		cast.AirHold = hold
	end,
	CreateAttachedHitbox = function(
		character: Model,
		root: BasePart,
		localOffset: CFrame,
		size: Vector3,
		shapeName: string,
		debugColor: Color3,
		duration: number,
		tag: string,
		vfxRemote: RemoteEvent
	): Part
		local hb = Instance.new("Part")
		hb.Name = tag .. "Hitbox"
		hb.Shape = if shapeName == "Ball" then Enum.PartType.Ball else Enum.PartType.Block
		hb.Size = size
		hb.Transparency = 1
		hb.CanCollide = false
		hb.CanQuery = false
		hb.CanTouch = false
		hb.Massless = true
		hb.CFrame = root.CFrame * localOffset
		hb.Parent = character

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = hb
		weld.Parent = hb

		HitboxDebugger.EmitAttached(vfxRemote, root, localOffset, size, shapeName, debugColor, duration, tag)
		return hb
	end,
	ClearAttachedHitbox = function(vfxRemote: RemoteEvent, root: BasePart, tag: string)
		HitboxDebugger.ClearAttached(vfxRemote, root, tag)
	end,
	ExcludeAttacker = function(attacker: Model): OverlapParams
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Exclude
		op.FilterDescendantsInstances = { attacker }
		return op
	end,
}

dispatchSkillById = function(
	player: any,
	character: Model,
	skill: any,
	slotIndex: number,
	aimDir: Vector3?,
	resolvedAimDir: Vector3?,
	targetHint: Model?,
	moveDir: Vector3?,
	vfxRemote: RemoteEvent,
	isDefenseCloneCast: boolean
)
	if skill.Id == "Roar" then
		executeRoar(player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "IronFist" then
		executeIronFist(player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "ExplodingFlameBlade" then
		executeExplodingFlameBlade(player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "WingAttack" then
		executeWingAttack(player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "DivergentFist" then
		YujiSkills.ExecuteDivergentFist(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "ManjiKick" then
		YujiSkills.ExecuteManjiKick(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "CursedRush" then
		YujiSkills.ExecuteCursedRush(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "CursedSprint" then
		YujiSkills.ExecuteCursedSprint(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "BlackHurricane" then
		AstaSkills.ExecuteBlackHurricane(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "BlackSlash" then
		AstaSkills.ExecuteBlackSlash(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "BlackMeteorite" then
		AstaSkills.ExecuteBlackMeteorite(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "AntiMagicDeflect" then
		AstaSkills.ExecuteAntiMagicDeflect(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "MeteorFlurry" then
		GokuSkills.ExecuteMeteorFlurry(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "KaiokenAssault" then
		GokuSkills.ExecuteKaiokenAssault(skillCtx, player, character, skill, slotIndex, aimDir, targetHint, vfxRemote)
	elseif skill.Id == "Kamehameha" then
		GokuSkills.ExecuteKamehameha(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "SuperSpeedDodge" then
		GokuSkills.ExecuteSuperSpeedDodge(skillCtx, player, character, skill, slotIndex, aimDir, targetHint, vfxRemote)
	elseif skill.Id == "UzumakiBarrage" then
		NarutoSkills.ExecuteUzumakiBarrage(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "CloneRush" then
		NarutoSkills.ExecuteCloneRush(skillCtx, player, character, skill, slotIndex, aimDir, targetHint, vfxRemote, isDefenseCloneCast)
	elseif skill.Id == "Rasengan" then
		NarutoSkills.ExecuteRasengan(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "KyuubiFury" then
		NarutoSkills.ExecuteKyuubiFury(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote)
	elseif skill.Id == "FuumaShuriken" then
		NarutoSkills.ExecuteFuumaShuriken(skillCtx, player, character, skill, slotIndex, aimDir, vfxRemote, moveDir)
	elseif skill.Id == "KuramaStretchGrab" then
		NarutoSkills.ExecuteKuramaStretchGrab(skillCtx, player, character, skill, slotIndex, resolvedAimDir, targetHint, vfxRemote)
	elseif skill.Id == "KuramaUndergroundGrab" then
		NarutoSkills.ExecuteKuramaUndergroundGrab(skillCtx, player, character, skill, slotIndex, resolvedAimDir, targetHint, vfxRemote)
	elseif skill.Id == "KuramaRushCombo" then
		NarutoSkills.ExecuteKuramaRushCombo(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "KuramaRoar" then
		NarutoSkills.ExecuteKuramaRoar(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "SasukeShuriken" then
		SasukeSkills.ExecuteSasukeShuriken(skillCtx, player, character, skill, slotIndex, resolvedAimDir, targetHint, vfxRemote)
	elseif skill.Id == "FireballJutsu" then
		SasukeSkills.ExecuteFireballJutsu(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "Chidori" then
		SasukeSkills.ExecuteChidori(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "ShishiRendan" then
		SasukeSkills.ExecuteShishiRendan(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "Sharingan" then
		SasukeSkills.ExecuteSharingan(skillCtx, player, character, skill, slotIndex, resolvedAimDir, targetHint, vfxRemote)
	elseif skill.Id == "ShunpoStrike" then
		IchigoSkills.ExecuteShunpoStrike(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "GetsugaTensho" then
		IchigoSkills.ExecuteGetsugaTensho(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "GetsugaGround" then
		IchigoSkills.ExecuteGetsugaGround(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "ShunpoOrbit" then
		IchigoSkills.ExecuteShunpoOrbit(skillCtx, player, character, skill, slotIndex, resolvedAimDir, targetHint, vfxRemote)
	elseif skill.Id == "GomuPistol" then
		LuffySkills.ExecuteGomuPistol(skillCtx, player, character, skill, slotIndex, resolvedAimDir, targetHint, vfxRemote)
	elseif skill.Id == "GomuBazooka" then
		LuffySkills.ExecuteGomuBazooka(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "GomuGatling" then
		LuffySkills.ExecuteGomuGatling(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "GomuWhip" then
		LuffySkills.ExecuteGomuWhip(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "GomuYari" then
		LuffySkills.ExecuteGomuYari(skillCtx, player, character, skill, slotIndex, resolvedAimDir, targetHint, vfxRemote)
	elseif skill.Id == "StarFinger" then
		JotaroSkills.ExecuteStarFinger(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "StarBreaker" then
		JotaroSkills.ExecuteStarBreaker(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "OraBarrage" then
		JotaroSkills.ExecuteOraBarrage(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "StarInhale" then
		JotaroSkills.ExecuteStarInhale(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "JajankenRock" then
		GonSkills.ExecuteJajankenRock(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "JajankenPaper" then
		GonSkills.ExecuteJajankenPaper(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "JajankenScissors" then
		GonSkills.ExecuteJajankenScissors(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	elseif skill.Id == "FloorFlip" then
		GonSkills.ExecuteFloorFlip(skillCtx, player, character, skill, slotIndex, resolvedAimDir, vfxRemote)
	else
		local cfg = getCharacterConfig(character)
		print(("[%s] Skill %d (%s) is not implemented yet."):format(cfg.DisplayName, slotIndex, skill.Name))
	end
end

skillCtx.ExecuteCopiedSkill = function(
	actor: any,
	character: Model,
	copiedSkillId: string,
	sourceCharId: string,
	_sourceSlot: number,
	sourceWasAwakened: boolean,
	aimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent,
	eval: any
)
	if not character.Parent then
		return
	end

	character:SetAttribute("SharinganExecutingCopy", true)
	character:SetAttribute("SharinganCopyNoCursed", eval.NoCursedVFX == true)
	character:SetAttribute("SharinganCopyNoSpecialVFX", eval.NoSpecialVFX == true)

	if eval.IsUtility then
		local srcCfg = getConfigByCharacterId(sourceCharId)
		local utilCfg = CharacterRegistry.ResolveUtility(srcCfg, sourceWasAwakened == true)
		if utilCfg then
			UtilitySkills.HandleUse(skillCtx, actor, true, aimDir, targetHint, vfxRemote, character, utilCfg, true)
		end
		character:SetAttribute("SharinganExecutingCopy", nil)
		character:SetAttribute("SharinganCopyNoCursed", nil)
		character:SetAttribute("SharinganCopyNoSpecialVFX", nil)
		return
	end

	local skillCfg = findSkillConfigById(sourceCharId, copiedSkillId)
	if not skillCfg then
		character:SetAttribute("SharinganExecutingCopy", nil)
		character:SetAttribute("SharinganCopyNoCursed", nil)
		character:SetAttribute("SharinganCopyNoSpecialVFX", nil)
		return
	end

	local beforeCast = activeCasts[actor]
	dispatchSkillById(actor, character, skillCfg, 5, aimDir, aimDir, targetHint, nil, vfxRemote, false)

	if activeCasts[actor] == beforeCast then
		character:SetAttribute("SharinganExecutingCopy", nil)
		if copiedSkillId == "CursedSprint" then
			task.delay(4.35, function()
				if character.Parent and character:GetAttribute("YujiSprinting") ~= true and not activeCasts[actor] then
					character:SetAttribute("SharinganCopyNoCursed", nil)
					character:SetAttribute("SharinganCopyNoSpecialVFX", nil)
				end
			end)
		else
			character:SetAttribute("SharinganCopyNoCursed", nil)
			character:SetAttribute("SharinganCopyNoSpecialVFX", nil)
		end
	end
end

function SkillService.TryConsumeOrbitDash(player: Player, moveDirection: Vector3, vfxRemote: RemoteEvent): boolean
	local character = player.Character
	local cast = activeCasts[player]
	if not character or not cast or cast.SkillId ~= "ShunpoOrbit" or cast.OrbitConsumed then
		return false
	end
	if character:GetAttribute("GrabLocked") then
		return false
	end
	cast.OrbitConsumed = true
	IchigoSkills.ExecuteOrbitEscapeDash(skillCtx, player, character, cast, moveDirection, vfxRemote)
	return true
end

function SkillService.HandleUseSkill(
	player: Player,
	slotIndex: number,
	isPressed: boolean,
	aimDir: Vector3?,
	vfxRemote: RemoteEvent,
	targetHint: Model?,
	moveDir: Vector3?
)
	if slotIndex == 0 then
		if isPressed then
			local utilChar = player.Character
			if utilChar and utilChar.Parent and StateManager.CanAct(utilChar) then
				local utilCfg = getCharacterConfig(utilChar)
				local util = CharacterRegistry.ResolveUtility(utilCfg, utilChar:GetAttribute("Awakened") == true)
				if util then
					recordLastSkill(utilChar, util.Id, util.Name, utilCfg.Id, utilChar:GetAttribute("Awakened") == true, 0)
				end
			end
		end
		UtilitySkills.HandleUse(skillCtx, player, isPressed, aimDir, targetHint, vfxRemote)
		return
	end

	slotHeld[player] = slotHeld[player] or {}
	slotHeld[player][slotIndex] = isPressed

	if not isPressed then
		local active = activeCasts[player]
		if active and active.SlotIndex == slotIndex then
			active.Released = true
		end
		return
	end

	local character = player.Character
	if not character or character:GetAttribute("GrabLocked") or character:GetAttribute("ChidoriActive") then
		return
	end

	local config = getCharacterConfig(character)
	local skill = CharacterRegistry.ResolveSkill(config, slotIndex, character:GetAttribute("Awakened") == true)
	if not skill then
		return
	end

	local isKuramaStretchRasengan = (skill.Id == "KuramaStretchGrab") and (character:GetAttribute("RasenganActive") == true)
	if character:GetAttribute("RasenganActive") and not isKuramaStretchRasengan then
		return
	end

	local isYujiSprint = character:GetAttribute("YujiSprinting") == true
	if isYujiSprint and skill.Id == "CursedRush" then
		-- Durante a arrancada do Yuji (Skill 4), usar Skill 3 não faz nada
		return
	end

	local active = activeCasts[player]
	local isOrbitFollowUp = (active ~= nil)
		and active.SkillId == "ShunpoOrbit"
		and not active.OrbitConsumed
		and slotIndex >= 1
		and slotIndex <= 3
	local isDefenseCloneCast = (skill.Id == "CloneRush")
		and (StateManager.GetState(character) == Constants.States.Blocking)
	local isSprintFollowUp = isYujiSprint and (skill.Id == "DivergentFist" or skill.Id == "ManjiKick")
	local isGokuSpeedRecast = (skill.Id == "SuperSpeedDodge") and (character:GetAttribute("GokuSuperSpeed") == true)
	local isSasukeWireRecast = (skill.Id == "SasukeShuriken") and SasukeSkills.HasPendingWire(character)
	local isSharinganCopyOnly = (skill.Id == "Sharingan")
		and (character:GetAttribute("SharinganActive") == true)
		and ((character:GetAttribute("SharinganState") :: string?) == "ReadyToCopy")

	if
		not isOrbitFollowUp
		and not isDefenseCloneCast
		and not isSprintFollowUp
		and not isGokuSpeedRecast
		and not isSasukeWireRecast
		and not isSharinganCopyOnly
		and not StateManager.CanAct(character)
	then
		return
	end
	if isGokuSpeedRecast or isSasukeWireRecast or isSharinganCopyOnly then
		local curState = StateManager.GetState(character)
		if curState == Constants.States.Stunned or curState == Constants.States.Ragdolled then
			return
		end
	end

	if isSasukeWireRecast then
		if SasukeSkills.TryRedirectFuuma(skillCtx, player, character, aimDir, targetHint, vfxRemote) then
			return
		end
	end

	if not noCooldowns[player] and not isGokuSpeedRecast then
		local playerCooldowns = lastUsed[player]
		local prev = if playerCooldowns then playerCooldowns[skill.Id] else nil
		if prev and (os.clock() - prev) < skill.Cooldown then
			return
		end
	end

	local resolvedAimDir = aimDir
	if isOrbitFollowUp and active then
		active.OrbitConsumed = true
		local orbitTarget = active.OrbitTarget
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if active.EndOrbitFn then
			active.EndOrbitFn(false, true)
		end
		if orbitTarget and orbitTarget.Parent and root then
			local tRoot = orbitTarget:FindFirstChild("HumanoidRootPart") :: BasePart?
			local tHum = orbitTarget:FindFirstChildOfClass("Humanoid")
			if tRoot and tHum and tHum.Health > 0 then
				local toTarget = tRoot.Position - root.Position
				if toTarget.Magnitude > 0.05 then
					resolvedAimDir = toTarget.Unit
				end
				local flatLook = Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z)
				if (flatLook - root.Position).Magnitude > 0.05 then
					root.CFrame = CFrame.lookAt(root.Position, flatLook)
				end
				pendingLockedTarget[player] = orbitTarget
				if typeof(player) == "Instance" and player:IsA("Player") and player.Parent then
					vfxRemote:FireClient(player, "OrbitFollowUpAim", {
						Target = orbitTarget,
						Duration = 0.36,
					})
				end
			end
		end
	end

	if skill.Id ~= "Sharingan" then
		recordLastSkill(character, skill.Id, skill.Name, config.Id, character:GetAttribute("Awakened") == true, slotIndex)
	end

	dispatchSkillById(player, character, skill, slotIndex, aimDir, resolvedAimDir, targetHint, moveDir, vfxRemote, isDefenseCloneCast)
end

function SkillService.ExecuteNpcSkill(
	npc: Model,
	slotIndex: number,
	isPressed: boolean,
	aimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent,
	useAwakenedSkill: boolean?
)
	if not npc or not npc.Parent then
		return
	end
	if slotIndex == 0 then
		if isPressed and StateManager.CanAct(npc) then
			local utilCfg = getCharacterConfig(npc)
			local util = CharacterRegistry.ResolveUtility(utilCfg, useAwakenedSkill == true)
			if util then
				recordLastSkill(npc, util.Id, util.Name, utilCfg.Id, (useAwakenedSkill == true) or (npc:GetAttribute("Awakened") == true), 0)
			end
		end
		local cfg = getCharacterConfig(npc)
		local utilCfg = CharacterRegistry.ResolveUtility(cfg, useAwakenedSkill == true)
		UtilitySkills.HandleUse(skillCtx, npc, isPressed, aimDir, targetHint, vfxRemote, npc, utilCfg, true)
		return
	end

	slotHeld[npc] = slotHeld[npc] or {}
	slotHeld[npc][slotIndex] = isPressed

	if not isPressed then
		local active = activeCasts[npc]
		if active and active.SlotIndex == slotIndex then
			active.Released = true
		end
		return
	end

	local hum = npc:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	if npc:GetAttribute("GrabLocked") or npc:GetAttribute("ChidoriActive") or npc:GetAttribute("RasenganActive") then
		return
	end

	local config = getCharacterConfig(npc)
	local isAwk = (useAwakenedSkill == true) or (npc:GetAttribute("Awakened") == true)
	local skill = CharacterRegistry.ResolveSkill(config, slotIndex, isAwk)
	if not skill or skill.Id == "Sharingan" then
		return
	end
	if not StateManager.CanAct(npc) then
		return
	end

	noCooldowns[npc] = true
	recordLastSkill(npc, skill.Id, skill.Name, config.Id, isAwk, slotIndex)
	dispatchSkillById(npc, npc, skill, slotIndex, aimDir, aimDir, targetHint, nil, vfxRemote, false)
end

function SkillService.CleanupNpc(npc: Model, vfxRemote: RemoteEvent?)
	pendingLockedTarget[npc] = nil
	slotHeld[npc] = nil
	local active = activeCasts[npc]
	if active then
		if active.EndOrbitFn then
			active.EndOrbitFn(true, false)
		end
		cleanupCast(npc, npc, active)
	end
	lastUsed[npc] = nil
	noCooldowns[npc] = nil
	if vfxRemote then
		UtilitySkills.ClearPlayer(npc, vfxRemote)
	end
end

function SkillService.ClearCastAndCooldowns(player: Player)
	pendingLockedTarget[player] = nil
	local vfxRemote = getVfxRemote()
	SasukeSkills.DeactivateSharingan(skillCtx, player, player.Character, vfxRemote, false)
	local active = activeCasts[player]
	if active then
		if active.EndOrbitFn then
			active.EndOrbitFn(true, false)
		end
		cleanupCast(player, player.Character, active)
	end
	lastUsed[player] = nil
	UtilitySkills.ClearPlayer(player, vfxRemote)
end

function SkillService.ClearPlayer(player: Player)
	SkillService.ClearCastAndCooldowns(player)
	NarutoSkills.ClearPlayer(player)
	noCooldowns[player] = nil
end

function SkillService.PrewarmPlayer(player: Player, characterId: string)
	if characterId == "Naruto" then
		task.spawn(NarutoSkills.PrewarmPlayerClone, RigBuilder.CreateCharacterRig, player)
	end
end

function SkillService.ShaveCooldowns(player: Player, seconds: number)
	local map = lastUsed[player]
	if not map or seconds <= 0 then
		return
	end
	for k, prev in map do
		map[k] = prev - seconds
	end
end

function SkillService.HandleAwaken(player: Player, vfxRemote: RemoteEvent)
	local character = player.Character
	if not character
		or character:GetAttribute("RasenganActive") == true
		or character:GetAttribute("GokuExhausted") == true
	then
		return
	end
	if not ProgressionService.CanAwaken(character, noCooldowns[player] == true) then
		return
	end

	local curState = StateManager.GetState(character)
	local isPinned = character:GetAttribute("SurfacePinned") == true
	local canBurstOut = (curState == Constants.States.Stunned or curState == Constants.States.Ragdolled or isPinned)
	if curState ~= Constants.States.Idle and curState ~= Constants.States.Blocking and not canBurstOut then
		return
	end

	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	-- Reseta todos os cooldowns de skills para liberar combo completo ao despertar
	lastUsed[player] = nil
	local cfg = getCharacterConfig(character)
	local awakenUtil = CharacterRegistry.ResolveUtility(cfg, true)
	UtilitySkills.ResetCooldowns(player, awakenUtil, vfxRemote)
	vfxRemote:FireClient(player, "ResetAllCooldowns", {})

	local isLuffy = cfg.Id == "Luffy"
	local isNaruto = cfg.Id == "Naruto"
	local transformDur = if isLuffy then 0.92 elseif isNaruto then 1.05 else 0.34
	local iframeDur = if isLuffy or isNaruto then 1.15 else 0.55

	AnimeAppearance.SetAwakened(character, cfg.Id, true)
	if cfg.Id == "Goku" then
		GokuSkills.ActivateAwakenedKaioken(character, Constants.Awakening.Duration, vfxRemote)
	end

	CombatUtils.CancelSurfaceMonitor(character)
	character:SetAttribute("M1LockUntil", nil)
	character:SetAttribute("EvasiveIFrameUntil", os.clock() + iframeDur)
	for _, child in root:GetChildren() do
		if child:IsA("BodyVelocity") then
			child:Destroy()
		end
	end

	StateManager.SetState(character, Constants.States.Attacking, transformDur, true)
	if isLuffy or isNaruto then
		local awkHum = character:FindFirstChildOfClass("Humanoid")
		if awkHum then
			awkHum.WalkSpeed = 0
			awkHum.JumpPower = 0
		end
	end

	ProgressionService.StartAwakeningState(character, function()
		if character.Parent then
			AnimeAppearance.SetAwakened(character, cfg.Id, false)
			if cfg.Id == "Goku" then
				GokuSkills.EndAwakenedKaioken(skillCtx, character, vfxRemote)
			elseif StateManager.GetState(character) == Constants.States.Idle then
				StateManager.SetState(character, Constants.States.Idle)
			end
			vfxRemote:FireAllClients("AwakeningEnd", {
				Character = character,
			})
		end
	end)

	-- Onda de impacto radial do Despertar: afasta oponentes colados e quebra estruturas leves ao redor
	DestructionService.TriggerImpact({
		Position = root.Position,
		Direction = Vector3.new(0, 1, 0),
		Radius = 7.5,
		Power = 78,
		Tier = "Heavy",
		Cause = "AwakeningBurst",
		Attacker = character,
		VfxRemote = vfxRemote,
	})

	local burstTargets = collectModelsInOrientedBox(character, CFrame.new(root.Position), Vector3.new(24, 16, 24))
	for _, target in burstTargets do
		local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		local tHum = target:FindFirstChildOfClass("Humanoid")
		if tRoot and tHum and tHum.Health > 0 and not target:GetAttribute("GrabLocked") then
			local delta = tRoot.Position - root.Position
			if delta.Magnitude <= 14.5 then
				local pushDir = Vector3.new(delta.X, 0, delta.Z)
				pushDir = if pushDir.Magnitude > 0.05 then pushDir.Unit else root.CFrame.LookVector
				ProgressionService.TagHit(character, target, cfg.AwakeningName)
				tHum:TakeDamage(8)
				StateManager.SetState(target, Constants.States.Stunned, 0.55, true)
				applyPush(tRoot, pushDir, 38, 12, 0.18, true)
			end
		end
	end

	vfxRemote:FireAllClients("AwakeningStart", {
		Character = character,
		CharacterId = cfg.Id,
		AwakeningName = cfg.AwakeningName,
		AccentColor = cfg.AccentColor,
		VFXStyle = cfg.VFXStyle,
		Duration = Constants.Awakening.Duration,
		PoseDuration = transformDur,
	})
end

CombatService.SetCooldownShaveHandler(SkillService.ShaveCooldowns)

return SkillService
