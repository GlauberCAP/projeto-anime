--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local StateManager = require(script.Parent:WaitForChild("StateManager"))

local CombatUtils = {}

-- CATEGORIAS DE DANO / PROJÉTIL PARA INTERAÇÕES ENTRE HABILIDADES (Asta Antimagia, bloqueio de espada, etc.):
--   "MagicEnergy" -> Habilidades e projéteis de MAGIA e ENERGIA (Getsuga Tensho, Black Slash, Ki Shot, Jajanken Papel, Kamehameha, etc.).
--                    * Corte de Antimagia (Asta Skill 2) APAGA projéteis "MagicEnergy" e continua seu trajeto normalmente.
--                    * Defesa de Antimagia (Asta Skill 4) anula 100% do dano e REBATE projéteis "MagicEnergy" de volta ao lançador.
--   "Physical"    -> Ataques e projéteis FÍSICOS (Fuuma Shuriken, Kunai, projéteis sólidos/físicos, socos, chutes, cortes físicos).
--                    * Corte de Antimagia (Asta Skill 2) e projétil "Physical" se ANULAM e explodem mutuamente como projéteis comuns.
--                    * Defesa de Antimagia (Asta Skill 4) apenas reduz o dano como block comum em projéteis "Physical" (e não bloqueia corpo a corpo).
CombatUtils.DamageCategories = {
	MagicEnergy = "MagicEnergy",
	Physical = "Physical",
}

local lastSuperDodgeVfxAt: { [Model]: number } = {}

function CombatUtils.GetDamageMultiplier(attacker: Model?): number
	if not attacker then
		return 1
	end
	local mult = attacker:GetAttribute("DamageMultiplier")
	if typeof(mult) == "number" and mult > 0 then
		return mult
	end
	return 1
end

-- Tenta acionar a esquiva automática de Velocidade Máxima do Goku (Skill 4).
-- Ataques em área (isAreaAttack = true) AINDA atingem o Goku normalmente.
function CombatUtils.TryTriggerSuperSpeedDodge(
	originRef: BasePart | CFrame | Vector3,
	targetCharacter: Model,
	vfxRemote: RemoteEvent,
	isAreaAttack: boolean?
): boolean
	if isAreaAttack then
		return false
	end
	if targetCharacter:GetAttribute("GokuSuperSpeed") ~= true or targetCharacter:GetAttribute("GrabLocked") == true then
		return false
	end
	local hum = targetCharacter:FindFirstChildOfClass("Humanoid")
	local tRoot = targetCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or hum.Health <= 0 or not tRoot then
		return false
	end
	local state = StateManager.GetState(targetCharacter)
	if state == Constants.States.Stunned or state == Constants.States.Ragdolled then
		return false
	end

	local originPos = if typeof(originRef) == "Vector3" then originRef else originRef.Position
	local toOrigin = originPos - tRoot.Position
	local flatToOrigin = Vector3.new(toOrigin.X, 0, toOrigin.Z)
	local rightDot = if flatToOrigin.Magnitude > 0.01 then flatToOrigin.Unit:Dot(tRoot.CFrame.RightVector) else 1
	-- Se o ataque vem da direita (>= 0), o corpo desvia indo para a esquerda ("Left"), e vice-versa
	local dodgeSide = if rightDot >= 0 then "Left" else "Right"

	local now = os.clock()
	local prevAt = lastSuperDodgeVfxAt[targetCharacter] or 0
	if (now - prevAt) >= 0.14 then
		lastSuperDodgeVfxAt[targetCharacter] = now
		vfxRemote:FireAllClients("GokuSpeedDodge", {
			Target = targetCharacter,
			Side = dodgeSide,
			Duration = 0.22,
		})
	end
	return true
end

-- Verifica se Asta está com a postura da Skill 4 (Defesa de Antimagia) voltada para a origem do projétil
function CombatUtils.IsAstaSwordBlocking(
	originRef: BasePart | CFrame | Vector3,
	targetCharacter: Model,
	targetRoot: BasePart
): boolean
	if targetCharacter:GetAttribute("AstaSwordBlock") ~= true then
		return false
	end
	local originPos = if typeof(originRef) == "Vector3" then originRef else originRef.Position
	local toAttacker = Vector3.new(originPos.X - targetRoot.Position.X, 0, originPos.Z - targetRoot.Position.Z)
	if toAttacker.Magnitude < 0.01 then
		return true
	end
	local targetLook = Vector3.new(targetRoot.CFrame.LookVector.X, 0, targetRoot.CFrame.LookVector.Z)
	if targetLook.Magnitude < 0.01 then
		return true
	end
	return targetLook.Unit:Dot(toAttacker.Unit) > -0.25
end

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
	-- Asta com a Skill 4 (Defesa de Antimagia) ativa NÃO bloqueia ataques que não sejam projéteis:
	-- projéteis são tratados no ProjectileService; ataques corpo a corpo atingem por completo.
	if targetCharacter:GetAttribute("AstaSwordBlock") == true then
		return false
	end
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

-- Retorna o invocador caso o modelo seja um Clone de Defesa ativo
function CombatUtils.GetDefenseCloneOwner(model: Model): Model?
	if not model:GetAttribute("IsDefenseClone") then
		return nil
	end
	local ownerVal = model:FindFirstChild("CloneOwner")
	if ownerVal and ownerVal:IsA("ObjectValue") and ownerVal.Value and ownerVal.Value:IsA("Model") then
		return ownerVal.Value :: Model
	end
	return nil
end

-- Marca que um Clone de Defesa tankou um ataque e, se for skill multi-hit/combo, o mantém vivo até acabar
function CombatUtils.NotifyDefenseCloneHit(target: Model, comboHoldSec: number?)
	if not target:GetAttribute("IsDefenseClone") then
		return
	end
	target:SetAttribute("DefenseTanked", true)
	if comboHoldSec and comboHoldSec > 0 then
		local untilClock = os.clock() + comboHoldSec
		local prev = (target:GetAttribute("ComboHoldUntil") :: number?) or 0
		if untilClock > prev then
			target:SetAttribute("ComboHoldUntil", untilClock)
		end
	end
end

-- Ordena alvos da caixa pela proximidade de originPos e garante que Clones de Defesa absorvam golpes antes do Naruto protegido
function CombatUtils.SortAndFilterDefenseBarriers(
	originPos: Vector3,
	targets: { Model },
	protectedOwners: { [Model]: boolean }?
): { Model }
	if #targets <= 1 and protectedOwners == nil then
		return targets
	end

	local sorted = table.clone(targets)
	table.sort(sorted, function(a: Model, b: Model)
		local rA = a:FindFirstChild("HumanoidRootPart") :: BasePart?
		local rB = b:FindFirstChild("HumanoidRootPart") :: BasePart?
		local dA = if rA then (rA.Position - originPos).Magnitude else math.huge
		local dB = if rB then (rB.Position - originPos).Magnitude else math.huge
		-- Empate próximo prioriza clones na frente do dono
		if math.abs(dA - dB) < 0.75 then
			local aDef = a:GetAttribute("IsDefenseClone") == true
			local bDef = b:GetAttribute("IsDefenseClone") == true
			if aDef ~= bDef then
				return aDef
			end
		end
		return dA < dB
	end)

	local blockedMap = protectedOwners or {}
	local out: { Model } = {}
	for _, target in sorted do
		if blockedMap[target] then
			continue
		end
		local owner = CombatUtils.GetDefenseCloneOwner(target)
		if owner then
			blockedMap[owner] = true
		end
		table.insert(out, target)
	end
	return out
end

-- Escolhe o inimigo mais próximo de originPos numa detecção de partes, priorizando clones de barreira antes do invocador
function CombatUtils.FindPriorityEnemyFromParts(
	parts: { BasePart },
	attacker: Model?,
	originPos: Vector3?,
	extraFilter: ((Model) -> boolean)?
): Model?
	local seen: { [Model]: boolean } = {}
	local candidates: { Model } = {}
	for _, part in parts do
		local model = part:FindFirstAncestorOfClass("Model")
		if model and not seen[model] and (attacker == nil or CombatUtils.IsHostileTarget(attacker, model)) then
			seen[model] = true
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			local targetRoot = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if humanoid and humanoid.Health > 0 and targetRoot and not model:GetAttribute("GrabLocked") then
				if not extraFilter or extraFilter(model) then
					table.insert(candidates, model)
				end
			end
		end
	end

	if #candidates == 0 then
		return nil
	end
	if #candidates == 1 then
		return candidates[1]
	end

	local refPos: Vector3? = originPos
	if not refPos and attacker then
		local attRoot = attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
		if attRoot then
			refPos = attRoot.Position
		end
	end

	local protectedOwners: { [Model]: boolean } = {}
	for _, c in candidates do
		local owner = CombatUtils.GetDefenseCloneOwner(c)
		if owner then
			protectedOwners[owner] = true
		end
	end

	local best: Model? = nil
	local bestScore = math.huge
	for _, c in candidates do
		if protectedOwners[c] then
			continue
		end
		local tRoot = c:FindFirstChild("HumanoidRootPart") :: BasePart
		local dist = if refPos then (tRoot.Position - refPos).Magnitude else 10
		if c:GetAttribute("IsDefenseClone") then
			dist -= 2.5
		end
		if dist < bestScore then
			bestScore = dist
			best = c
		end
	end
	return best or candidates[1]
end

export type SkillStrikeOpts = {
	SkillId: string,
	Damage: number,
	GuardBreak: boolean?,
	StunDuration: number?,
	PushDir: Vector3,
	PushHoriz: number?,
	PushUp: number?,
	PushDur: number?,
	BlockPushHoriz: number?,
	Heavy: boolean?,
	ComboHoldSec: number?,
	IsAreaAttack: boolean?,
	DamageCategory: string?,
}

-- Aplica dano/stun/guard-break/VFX compartilhado para hits de habilidades (bloqueáveis ou quebra-guarda)
function CombatUtils.ApplySkillStrike(
	applyPushFn: (BasePart, Vector3, number, number, number) -> (),
	attacker: Model,
	target: Model,
	originRef: BasePart | CFrame,
	vfxRemote: RemoteEvent,
	opts: SkillStrikeOpts
): boolean
	local hum = target:FindFirstChildOfClass("Humanoid")
	local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or hum.Health <= 0 or not tRoot or target:GetAttribute("GrabLocked") then
		return false
	end

	if CombatUtils.TryTriggerSuperSpeedDodge(originRef, target, vfxRemote, opts.IsAreaAttack) then
		return false
	end

	if opts.ComboHoldSec then
		CombatUtils.NotifyDefenseCloneHit(target, opts.ComboHoldSec)
	end

	local finalDamage = opts.Damage * CombatUtils.GetDamageMultiplier(attacker)
	local blocked = CombatUtils.IsBlockingAttack(originRef, target, tRoot)
	if blocked then
		if opts.GuardBreak then
			tRoot.AssemblyLinearVelocity = Vector3.zero
			local blockedDmg = CombatUtils.ApplyBlockedDamage(hum, finalDamage, true)
			StateManager.SetState(target, Constants.States.Stunned, 1.5, true)
			vfxRemote:FireAllClients("GuardBreak", {
				Attacker = attacker,
				Target = target,
				Damage = blockedDmg,
				Duration = 1.5,
			})
		else
			local blockedDmg = CombatUtils.ApplyBlockedDamage(hum, finalDamage, false)
			if opts.BlockPushHoriz and opts.BlockPushHoriz > 0 then
				applyPushFn(tRoot, opts.PushDir, opts.BlockPushHoriz, 0, 0.12)
			end
			vfxRemote:FireAllClients("BlockedHit", {
				Attacker = attacker,
				Target = target,
				Damage = blockedDmg,
			})
		end
		return true
	end

	hum:TakeDamage(finalDamage)
	StateManager.SetState(target, Constants.States.Stunned, opts.StunDuration or 0.7, opts.GuardBreak == true)
	local horiz = opts.PushHoriz or 0
	local up = opts.PushUp or 0
	if horiz > 0 or up ~= 0 then
		applyPushFn(tRoot, opts.PushDir, horiz, up, opts.PushDur or 0.18)
	end
	vfxRemote:FireAllClients("SkillHit", {
		Attacker = attacker,
		Target = target,
		SkillId = opts.SkillId,
		Damage = finalDamage,
		Heavy = opts.Heavy == true,
	})
	return true
end

return CombatUtils
