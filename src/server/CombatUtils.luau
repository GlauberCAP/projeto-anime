--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local StateManager = require(script.Parent:WaitForChild("StateManager"))

local CombatUtils = {}

-- Garante que um jogador não atinja os próprios clones das sombras e clones não atinjam o invocador nem clones aliados
function CombatUtils.IsHostileTarget(attacker: Model, target: Model): boolean
	if target == attacker then
		return false
	end
	local targetOwnerVal = target:FindFirstChild("CloneOwner")
	local targetOwner = if targetOwnerVal and targetOwnerVal:IsA("ObjectValue") then targetOwnerVal.Value else nil
	if targetOwner == attacker then
		return false
	end
	local attOwnerVal = attacker:FindFirstChild("CloneOwner")
	local attOwner = if attOwnerVal and attOwnerVal:IsA("ObjectValue") then attOwnerVal.Value else nil
	if attOwner ~= nil and (target == attOwner or targetOwner == attOwner) then
		return false
	end
	return true
end

function CombatUtils.IsBlockingAttack(attackerRoot: BasePart | CFrame, targetCharacter: Model, targetRoot: BasePart): boolean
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

-- Bloqueio normal reduz o dano para 20%, mas a 1 de vida bloqueia 100% (nunca mata).
-- Em GuardBreak, o dano também cai para 20%, porém se o alvo estiver com 1 de vida ele morre.
function CombatUtils.ApplyBlockedDamage(targetHumanoid: Humanoid, baseDamage: number, isGuardBreak: boolean): number
	local currentHealth = targetHumanoid.Health
	if currentHealth <= 0 or baseDamage <= 0 then
		return 0
	end

	local chipDamage = baseDamage * Constants.Combat.BlockDamageMultiplier
	if isGuardBreak then
		local finalDamage = if currentHealth <= 1 then math.max(chipDamage, currentHealth) else chipDamage
		targetHumanoid:TakeDamage(finalDamage)
		return finalDamage
	end

	if currentHealth <= 1 then
		return 0
	end

	local finalDamage = math.min(chipDamage, currentHealth - 1)
	if finalDamage > 0 then
		targetHumanoid:TakeDamage(finalDamage)
	end
	return finalDamage
end

return CombatUtils
