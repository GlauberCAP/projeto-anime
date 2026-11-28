--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local CharactersFolder = Shared:WaitForChild("Characters")
local StateManager = require(script.Parent:WaitForChild("StateManager"))

local SkillService = {}

local lastUsed: { [Player]: { [string]: number } } = {}

local function getCharacterConfig(character: Model): any
	local charId = (character:GetAttribute("CharacterId") :: string?) or "Natsu"
	local mod = CharactersFolder:FindFirstChild(charId)
	if mod and mod:IsA("ModuleScript") then
		return require(mod)
	end
	return require(CharactersFolder:WaitForChild("Natsu"))
end

local function isBlockingFront(attackerRoot: BasePart, targetCharacter: Model, targetRoot: BasePart): boolean
	if StateManager.GetState(targetCharacter) ~= Constants.States.Blocking then
		return false
	end

	local toAttacker = attackerRoot.Position - targetRoot.Position
	toAttacker = Vector3.new(toAttacker.X, 0, toAttacker.Z)
	if toAttacker.Magnitude < 0.01 then
		return true
	end

	local targetLook = Vector3.new(targetRoot.CFrame.LookVector.X, 0, targetRoot.CFrame.LookVector.Z)
	if targetLook.Magnitude < 0.01 then
		return true
	end

	return targetLook.Unit:Dot(toAttacker.Unit) > -0.15
end

local function applyPush(targetRoot: BasePart, dir: Vector3, power: number, upward: number)
	local bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	bv.Velocity = dir * power + Vector3.new(0, upward, 0)
	bv.Parent = targetRoot
	Debris:AddItem(bv, 0.14)
end

-- Hitbox em forma de cone: começa estreita na boca e vai alargando conforme a distância
local function queryConeTargets(
	attacker: Model,
	mouthPos: Vector3,
	forward: Vector3,
	range: number,
	startRadius: number,
	endRadius: number
): { Model }
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { attacker }

	local boxCenter = mouthPos + forward * (range * 0.5)
	local boxSize = Vector3.new(endRadius * 2 + 4, endRadius * 2 + 4, range + 2)
	local boxCFrame = CFrame.lookAt(boxCenter, boxCenter + forward)
	local parts = Workspace:GetPartBoundsInBox(boxCFrame, boxSize, overlapParams)

	local hits: { Model } = {}
	local seen: { [Model]: boolean } = {}

	for _, part in parts do
		local model = part:FindFirstAncestorOfClass("Model")
		if not model or seen[model] then
			continue
		end

		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local targetRoot = model:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not humanoid or humanoid.Health <= 0 or not targetRoot then
			continue
		end

		local toTarget = targetRoot.Position - mouthPos
		local flatForward = Vector3.new(forward.X, 0, forward.Z)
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
		-- Tolerância de 1.2 studs pelo tamanho do tronco do alvo
		if perpDist <= (coneRadius + 1.2) and math.abs(toTarget.Y) <= (coneRadius + 3.0) then
			seen[model] = true
			table.insert(hits, model)
		end
	end

	return hits
end

local function executeRoar(player: Player, character: Model, skill: any, slotIndex: number, vfxRemote: RemoteEvent)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local totalDuration = 1.28
	local windupTime = 0.28
	local tickCount = 6
	local tickInterval = 0.14
	local tickDamage = math.max(1, math.round(skill.Damage / tickCount))

	StateManager.SetState(character, Constants.States.Attacking, totalDuration)

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 3
		humanoid.JumpPower = 0
	end

	vfxRemote:FireClient(player, "SkillCooldown", {
		Slot = slotIndex,
		Cooldown = skill.Cooldown,
	})

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "Roar",
		Duration = totalDuration,
		Windup = windupTime,
	})

	for tickIdx = 1, tickCount do
		local delayTime = windupTime + (tickIdx - 1) * tickInterval
		task.delay(delayTime, function()
			if not character.Parent or StateManager.GetState(character) ~= Constants.States.Attacking then
				return
			end
			local currentRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not currentRoot then
				return
			end

			local head = character:FindFirstChild("Head") :: BasePart?
			local mouthPos = if head
				then (head.CFrame * CFrame.new(0, -0.1, -0.6)).Position
				else (currentRoot.CFrame * CFrame.new(0, 1.4, -0.8)).Position

			local flatLook = Vector3.new(currentRoot.CFrame.LookVector.X, 0, currentRoot.CFrame.LookVector.Z)
			if flatLook.Magnitude < 0.05 then
				flatLook = Vector3.new(0, 0, -1)
			else
				flatLook = flatLook.Unit
			end

			-- Cone: começa com 1.2 studs na boca e abre até 7.5 studs de raio a 24 studs de distância
			local targets = queryConeTargets(character, mouthPos, flatLook, 24, 1.2, 7.5)
			local isFinalTick = tickIdx == tickCount

			for _, target in targets do
				local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
				local targetRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
				if not targetHumanoid or not targetRoot then
					continue
				end

				if skill.GuardBreak and isBlockingFront(currentRoot, target, targetRoot) then
					-- Rugido do Dragão quebra defesa na hora
					StateManager.SetState(target, Constants.States.Stunned, 0.9)
					targetHumanoid:TakeDamage(tickDamage)
					applyPush(targetRoot, flatLook, 24, 8)
					vfxRemote:FireAllClients("GuardBreak", { Target = target })
					continue
				end

				targetHumanoid:TakeDamage(tickDamage)
				StateManager.SetState(target, Constants.States.Stunned, if isFinalTick then 0.55 else 0.24)
				applyPush(targetRoot, flatLook, if isFinalTick then 34 else 12, if isFinalTick then 12 else 0)

				vfxRemote:FireAllClients("SkillHit", {
					Attacker = character,
					Target = target,
					SkillId = "Roar",
					Heavy = isFinalTick,
				})
			end
		end)
	end
end

function SkillService.HandleUseSkill(player: Player, slotIndex: number, vfxRemote: RemoteEvent)
	local character = player.Character
	if not character or not StateManager.CanAct(character) then
		return
	end

	local config = getCharacterConfig(character)
	local skill = config.BaseSkills[slotIndex]
	if not skill then
		return
	end

	local playerCooldowns = lastUsed[player]
	if not playerCooldowns then
		playerCooldowns = {}
		lastUsed[player] = playerCooldowns
	end

	local now = os.clock()
	local prev = playerCooldowns[skill.Id]
	if prev and (now - prev) < skill.Cooldown then
		return
	end

	if skill.Id == "Roar" then
		playerCooldowns[skill.Id] = now
		executeRoar(player, character, skill, slotIndex, vfxRemote)
	else
		print(("[%s] Skill %d (%s) ainda será implementada."):format(config.DisplayName, slotIndex, skill.Name))
	end
end

function SkillService.ClearPlayer(player: Player)
	lastUsed[player] = nil
end

return SkillService
