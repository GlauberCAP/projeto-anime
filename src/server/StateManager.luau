--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local CharacterRegistry = require(Shared:WaitForChild("Characters"))
local RagdollService = require(script.Parent:WaitForChild("RagdollService"))
local WorldCache = require(script.Parent:WaitForChild("WorldCache"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))

local StateManager = {}
StateManager.BodyHeightStuds = 5.0

local activeTimers: { [Model]: { StateToken: number } } = {}

function StateManager.GetFeetY(root: BasePart, humanoid: Humanoid): number
	return root.Position.Y - (root.Size.Y * 0.5 + humanoid.HipHeight)
end

-- Dispara raycast vertical para baixo ignorando personagens, clones e pastas de VFX para achar o chão sólido mais próximo
function StateManager.RaycastFloorBelow(character: Model, root: BasePart, maxDistance: number): (number?, number?)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil, nil
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = WorldCache.GetExcludedInstances({ character })
	params.RespectCanCollide = true

	local origin = root.Position + Vector3.new(0, 0.5, 0)
	local hit = Workspace:Raycast(origin, Vector3.new(0, -(maxDistance + 0.5), 0), params)
	if not hit then
		return nil, nil
	end

	local feetY = StateManager.GetFeetY(root, humanoid)
	return hit.Position.Y, (feetY - hit.Position.Y)
end

-- Regra do projeto: uma habilidade só é considerada "usada no ar" quando o personagem
-- estiver a pelo menos a altura de 1 corpo (5 studs) na vertical do último chão que tocou.
function StateManager.IsCharacterAirborne(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root then
		return false
	end

	local feetY = StateManager.GetFeetY(root, humanoid)
	local hitY, distBelowFeet = StateManager.RaycastFloorBelow(character, root, 250)

	if humanoid.FloorMaterial ~= Enum.Material.Air or (distBelowFeet ~= nil and distBelowFeet < 2.2) then
		character:SetAttribute("LastGroundY", hitY or feetY)
		return false
	end

	local lastGroundY = character:GetAttribute("LastGroundY") :: number?
	if lastGroundY == nil then
		lastGroundY = hitY or feetY
		character:SetAttribute("LastGroundY", lastGroundY)
	end

	local verticalFromLastFloor = math.abs(feetY - (lastGroundY :: number))
	return verticalFromLastFloor >= StateManager.BodyHeightStuds
		and (distBelowFeet == nil or distBelowFeet >= (StateManager.BodyHeightStuds * 0.85))
end

function StateManager.InitCharacter(character: Model, characterId: string?)
	local resolvedCharId = characterId or "Natsu"
	local cfg = CharacterRegistry.Get(resolvedCharId)
	character:SetAttribute("State", Constants.States.Idle)
	character:SetAttribute("Combo", 0)
	character:SetAttribute("LastM1Time", 0)
	character:SetAttribute("CharacterId", resolvedCharId)
	character:SetAttribute("AnimeId", cfg.Classifications.Anime)
	character:SetAttribute("FightingStyle", cfg.Classifications.FightingStyle)
	character:SetAttribute("Awakening", 0)
	character:SetAttribute("Awakened", false)
	activeTimers[character] = { StateToken = 0 }
	ProgressionService.HookCharacter(character)

	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if root and humanoid then
		local hitY, distBelowFeet = StateManager.RaycastFloorBelow(character, root, 25)
		local initY = if hitY and distBelowFeet ~= nil and distBelowFeet <= 3.0 then hitY else StateManager.GetFeetY(root, humanoid)
		character:SetAttribute("LastGroundY", initY)
	end

	local lastTrackAt = 0
	local groundConn: RBXScriptConnection
	groundConn = RunService.Heartbeat:Connect(function()
		if not character.Parent then
			groundConn:Disconnect()
			return
		end
		local now = os.clock()
		if (now - lastTrackAt) < 0.04 then
			return
		end
		lastTrackAt = now

		local hum = character:FindFirstChildOfClass("Humanoid")
		local curRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hum or not curRoot or hum.Health <= 0 then
			return
		end

		if hum.FloorMaterial ~= Enum.Material.Air then
			local hitY, dist = StateManager.RaycastFloorBelow(character, curRoot, 8)
			if hitY and dist ~= nil and math.abs(dist) <= 1.2 then
				character:SetAttribute("LastGroundY", hitY)
			else
				character:SetAttribute("LastGroundY", StateManager.GetFeetY(curRoot, hum))
			end
		elseif math.abs(curRoot.AssemblyLinearVelocity.Y) < 4.5 then
			local hitY, dist = StateManager.RaycastFloorBelow(character, curRoot, 6)
			if hitY and dist ~= nil and dist >= -0.35 and dist <= 0.65 then
				character:SetAttribute("LastGroundY", hitY)
			end
		end
	end)

	local grabConn = character:GetAttributeChangedSignal("GrabLocked"):Connect(function()
		if character:GetAttribute("GrabLocked") == true then
			RagdollService.ClearPin(character)
			if StateManager.GetState(character) == Constants.States.Ragdolled then
				RagdollService.Disable(character)
			end
		end
	end)

	character.Destroying:Connect(function()
		activeTimers[character] = nil
		RagdollService.Disable(character)
		if groundConn.Connected then
			groundConn:Disconnect()
		end
		if grabConn.Connected then
			grabConn:Disconnect()
		end
	end)
end

function StateManager.GetState(character: Model): string
	return (character:GetAttribute("State") :: string?) or Constants.States.Idle
end

function StateManager.CanAct(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end

	local state = StateManager.GetState(character)
	return state == Constants.States.Idle
end

function StateManager.SetState(
	character: Model,
	newState: string,
	duration: number?,
	forceBreak: boolean?,
	ragdollDir: Vector3?
)
	local prevState = StateManager.GetState(character)
	-- Não deixa ticks leves (ex: beam/projétil contínuo sem forceBreak) levantarem um alvo que já está em Ragdoll no ar
	if prevState == Constants.States.Ragdolled and newState == Constants.States.Stunned and not forceBreak then
		newState = Constants.States.Ragdolled
	end

	-- Se o personagem está com SuperArmorHits ativo (ex: voo do Ataque Kaioken do Goku),
	-- não interrompe por golpes comuns até receber 5 hits ou sofrer um golpe que quebre guarda (forceBreak = true) / Ragdolled.
	if newState == Constants.States.Stunned and not forceBreak then
		local armor = character:GetAttribute("SuperArmorHits")
		if typeof(armor) == "number" and armor > 0 then
			local rem = armor - 1
			if rem > 0 then
				character:SetAttribute("SuperArmorHits", rem)
				return
			else
				character:SetAttribute("SuperArmorHits", nil)
			end
		end
	elseif newState == Constants.States.Ragdolled or forceBreak then
		if character:GetAttribute("SuperArmorHits") ~= nil then
			character:SetAttribute("SuperArmorHits", nil)
		end
	end

	local record = activeTimers[character]
	if not record then
		record = { StateToken = 0 }
		activeTimers[character] = record
	end

	record.StateToken += 1
	local currentToken = record.StateToken

	character:SetAttribute("M1Attacking", nil)
	character:SetAttribute("M1DashCancelAt", nil)
	if newState ~= Constants.States.Stunned and newState ~= Constants.States.Ragdolled then
		character:SetAttribute("GuardBrokenUntil", nil)
	end
	character:SetAttribute("State", newState)

	if newState == Constants.States.Ragdolled then
		RagdollService.Enable(character, ragdollDir)
	elseif prevState == Constants.States.Ragdolled or RagdollService.IsRagdolled(character) then
		RagdollService.Disable(character)
	end

	if newState ~= Constants.States.Attacking then
		if character:GetAttribute("SkillFreeAim") == true then
			character:SetAttribute("SkillFreeAim", false)
		end
		local r = character:FindFirstChild("HumanoidRootPart")
		if r then
			local hold = r:FindFirstChild("SkillAirHold")
			if hold then
				hold:Destroy()
			end
		end
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local m1LockUntil = character:GetAttribute("M1LockUntil")
		local m1Locked = typeof(m1LockUntil) == "number" and os.clock() < m1LockUntil
		local awakeMult = if character:GetAttribute("Awakened") == true
			then (if character:GetAttribute("CharacterId") == "Luffy"
				then Constants.Awakening.LuffySpeedMultiplier
				elseif character:GetAttribute("CharacterId") == "Naruto"
					then Constants.Awakening.NarutoSpeedMultiplier
				else Constants.Awakening.SpeedMultiplier)
			else 1.0
		local isKurama = character:GetAttribute("CharacterId") == "Naruto" and character:GetAttribute("Awakened") == true
		local normalJumpPower = if isKurama then 44 else 50
		if newState == Constants.States.Stunned or newState == Constants.States.Ragdolled then
			humanoid.WalkSpeed = if character:GetAttribute("Status_Paralyze") == true then 0 else 2
			humanoid.JumpPower = 0
		elseif newState == Constants.States.Attacking then
			humanoid.WalkSpeed = Constants.Movement.AttackWalkSpeed * awakeMult
			humanoid.JumpPower = 0
		elseif newState == Constants.States.Blocking then
			humanoid.WalkSpeed = Constants.Movement.BlockWalkSpeed
			humanoid.JumpPower = 0
		elseif character:GetAttribute("YujiSprinting") == true then
			humanoid.WalkSpeed = Constants.Movement.SprintSpeed * 2.0 * awakeMult
			humanoid.JumpPower = if m1Locked then 0 else normalJumpPower
		elseif character:GetAttribute("RasenganActive") == true or character:GetAttribute("ChidoriActive") == true then
			humanoid.WalkSpeed = Constants.Movement.SprintSpeed * 1.30 * awakeMult
			humanoid.JumpPower = if m1Locked then 0 else normalJumpPower
		else
			humanoid.WalkSpeed = Constants.Movement.WalkSpeed * awakeMult
			humanoid.JumpPower = if m1Locked then 0 else normalJumpPower
		end
	end

	if duration and duration > 0 then
		task.delay(duration, function()
			if not character.Parent then
				return
			end
			local latest = activeTimers[character]
			if latest and latest.StateToken == currentToken then
				StateManager.SetState(character, Constants.States.Idle)
			end
		end)
	end
end

return StateManager
