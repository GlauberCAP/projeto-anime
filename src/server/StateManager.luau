--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local StateManager = {}
local activeTimers: { [Model]: { StateToken: number } } = {}

function StateManager.InitCharacter(character: Model, characterId: string?)
	character:SetAttribute("State", Constants.States.Idle)
	character:SetAttribute("Combo", 0)
	character:SetAttribute("LastM1Time", 0)
	character:SetAttribute("CharacterId", characterId or "Natsu")
	character:SetAttribute("Awakening", 0)
	activeTimers[character] = { StateToken = 0 }

	character.Destroying:Connect(function()
		activeTimers[character] = nil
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

function StateManager.SetState(character: Model, newState: string, duration: number?)
	local record = activeTimers[character]
	if not record then
		record = { StateToken = 0 }
		activeTimers[character] = record
	end

	record.StateToken += 1
	local currentToken = record.StateToken

	character:SetAttribute("State", newState)

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		if newState == Constants.States.Stunned or newState == Constants.States.Ragdolled then
			humanoid.WalkSpeed = 2
			humanoid.JumpPower = 0
		elseif newState == Constants.States.Attacking then
			humanoid.WalkSpeed = Constants.Movement.AttackWalkSpeed
			humanoid.JumpPower = 50
		elseif newState == Constants.States.Blocking then
			humanoid.WalkSpeed = Constants.Movement.BlockWalkSpeed
			humanoid.JumpPower = 0
		elseif character:GetAttribute("RasenganActive") == true then
			humanoid.WalkSpeed = Constants.Movement.SprintSpeed * 1.30
			humanoid.JumpPower = 50
		else
			humanoid.WalkSpeed = Constants.Movement.WalkSpeed
			humanoid.JumpPower = 50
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
