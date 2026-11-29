--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local NarutoSkills = {}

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

-- 1: Combo Uzumaki (Arrancada Q + corrida padrão com hitbox retangular -> agarra e ativa o combo de 4 clones)
function NarutoSkills.ExecuteUzumakiBarrage(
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

	local windupTime = ctx.GrabPaths.UzumakiBarrageApproachWindup
	local burstTime = ctx.GrabPaths.UzumakiBarrageApproachBurstTime
	local dashTime = ctx.GrabPaths.UzumakiBarrageApproachDashTime
	local recoveryTime = 0.18
	local maxApproachDuration = windupTime + dashTime + recoveryTime + 0.20

	local cast = ctx.BeginCast(player, character, "UzumakiBarrage", slotIndex, skill.Cooldown, maxApproachDuration, initialAimDir, true)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "UzumakiBarrage",
		Duration = windupTime + dashTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)

		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		ctx.RunPathDashSkill({
			Player = player,
			Character = character,
			Cast = cast,
			VfxRemote = vfxRemote,
			SkillId = "UzumakiBarrage",
			DashSpeed = ctx.Constants.Movement.SprintSpeed,
			DashTime = dashTime,
			InitialBurstSpeed = ctx.Constants.Movement.DashSpeed,
			InitialBurstTime = burstTime,
			Width = 4.0,
			Height = 6.0,
			BackPad = 1.5,
			EndPad = ctx.Constants.Combat.M1HitboxSize.Z,
			DebugColor = Color3.fromRGB(255, 145, 35),
			BVName = "UzumakiApproachDash",
			StopOnHit = true,
			DashStartData = {
				BurstTime = burstTime,
				RunSpeed = ctx.Constants.Movement.SprintSpeed,
			},
			OnFinish = function(hitTarget, approachOrigin, dashDir, _finalRoot)
				if not hitTarget then
					vfxRemote:FireAllClients("SkillStop", {
						Character = character,
						SkillId = "UzumakiBarrage",
						Recovery = recoveryTime,
					})
					ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
					task.delay(recoveryTime, function()
						ctx.CleanupCast(player, character, cast)
					end)
					return
				end

				local currentRoot = getRoot(character)
				local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
				local targetRoot = getRoot(hitTarget)
				if not currentRoot or not targetHumanoid or targetHumanoid.Health <= 0 or not targetRoot then
					ctx.CleanupCast(player, character, cast)
					return
				end

				if ctx.CombatUtils.IsBlockingAttack(approachOrigin, hitTarget, targetRoot) then
					local bDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, skill.Damage, false)
					ctx.ApplyPush(targetRoot, safeFlatDir(dashDir), 18, 0, 0.12)
					vfxRemote:FireAllClients("BlockedHit", {
						Attacker = character,
						Target = hitTarget,
						Damage = bDmg,
						Style = "Punch",
					})
					vfxRemote:FireAllClients("SkillStop", {
						Character = character,
						SkillId = "UzumakiBarrage",
						Recovery = recoveryTime,
					})
					ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
					task.delay(recoveryTime, function()
						ctx.CleanupCast(player, character, cast)
					end)
					return
				end

				ctx.ReleaseAirHold(cast)
				character:SetAttribute("SkillFreeAim", false)
				character:SetAttribute("GrabLocked", true)
				hitTarget:SetAttribute("GrabLocked", true)

				local flatFwd = safeFlatDir(dashDir)
				local originCF = CFrame.lookAt(currentRoot.Position, currentRoot.Position + flatFwd)
				local victimStartCF = targetRoot.CFrame
				local totalDur = ctx.GrabPaths.UzumakiBarrageTotalDuration
				local F = ctx.GrabPaths.UzumakiBarrageFractions
				local finisherTime = totalDur * F.FinisherImpact

				-- Calcula a altura exata do solo onde o inimigo cai para o impacto quebrar o chão mesmo se começar no ar
				local rayExclude: { Instance } = { character, hitTarget }
				for _, child in Workspace:GetChildren() do
					if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
						table.insert(rayExclude, child)
					end
				end
				local slamProbe = (originCF * CFrame.new(0, 4, -11.0)).Position
				local floorOp = RaycastParams.new()
				floorOp.FilterType = Enum.RaycastFilterType.Exclude
				floorOp.FilterDescendantsInstances = rayExclude
				local floorHit = Workspace:Raycast(slamProbe, Vector3.new(0, -44, 0), floorOp)
				local groundDropY = if floorHit
					then math.clamp((floorHit.Position.Y + 3.0) - originCF.Position.Y, -24, 2)
					else 0

				local attHum = character:FindFirstChildOfClass("Humanoid")
				local prevAttAR = if attHum then attHum.AutoRotate else true
				local prevTgtAR = targetHumanoid.AutoRotate
				if attHum then
					attHum.AutoRotate = false
				end
				targetHumanoid.AutoRotate = false

				currentRoot.AssemblyLinearVelocity = Vector3.zero
				targetRoot.AssemblyLinearVelocity = Vector3.zero
				currentRoot.Anchored = true
				targetRoot.Anchored = true
				currentRoot.CFrame = originCF

				ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, totalDur + 0.1)
				ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, finisherTime + 1.15)

				vfxRemote:FireAllClients("GrabCutscene", {
					Attacker = character,
					Target = hitTarget,
					SkillId = "UzumakiBarrage",
					OriginCF = originCF,
					VictimStartCF = victimStartCF,
					ExplosionTime = finisherTime,
					Duration = totalDur,
					GroundDropY = groundDropY,
				})

				local function unlockAtt()
					if character.Parent then
						character:SetAttribute("GrabLocked", nil)
					end
					if attHum and attHum.Parent then
						attHum.AutoRotate = prevAttAR
					end
					if currentRoot.Parent then
						currentRoot.Anchored = false
						currentRoot.AssemblyLinearVelocity = Vector3.zero
					end
				end
				local function unlockTgt()
					if hitTarget and hitTarget.Parent then
						hitTarget:SetAttribute("GrabLocked", nil)
					end
					if targetHumanoid.Parent then
						targetHumanoid.AutoRotate = prevTgtAR
					end
					if targetRoot.Parent then
						targetRoot.Anchored = false
					end
				end

				local grabStart = os.clock()
				local hitMask = { false, false, false, false }
				local beats = {
					totalDur * F.PunchHit,
					totalDur * F.CloneKick1,
					totalDur * F.CloneKick2,
					finisherTime,
				}
				local victimReleased = false
				local cutsceneEnded = false
				local hbConn: RBXScriptConnection? = nil

				hbConn = RunService.Heartbeat:Connect(function()
					local elapsed = os.clock() - grabStart
					if not character.Parent or not hitTarget.Parent or (attHum and attHum.Health <= 0) then
						if hbConn then
							hbConn:Disconnect()
							hbConn = nil
						end
						if not cutsceneEnded then
							cutsceneEnded = true
							unlockTgt()
							unlockAtt()
							ctx.CleanupCast(player, character, cast)
						end
						return
					end

					if currentRoot.Parent then
						currentRoot.CFrame = ctx.GrabPaths.GetUzumakiBarrageAttackerCFrame(originCF, elapsed, totalDur, groundDropY)
						currentRoot.AssemblyLinearVelocity = Vector3.zero
					end

					for bIdx, tBeat in beats do
						if not hitMask[bIdx] and elapsed >= tBeat then
							hitMask[bIdx] = true
							local isLast = (bIdx == 4)
							local dmg = if isLast then 12 else 4
							if targetHumanoid.Parent and targetHumanoid.Health > 0 then
								if not isLast and targetHumanoid.Health > 1 then
									targetHumanoid:TakeDamage(math.min(dmg, targetHumanoid.Health - 1))
								elseif isLast then
									targetHumanoid:TakeDamage(dmg)
								end
							end
							vfxRemote:FireAllClients("SkillHit", {
								Attacker = character,
								Target = hitTarget,
								SkillId = "UzumakiBarrage",
								Damage = dmg,
								Heavy = isLast,
							})
						end
					end

					if elapsed < finisherTime and targetRoot.Parent then
						targetRoot.CFrame = ctx.GrabPaths.GetUzumakiBarrageVictimCFrame(originCF, elapsed, victimStartCF, totalDur, groundDropY)
						targetRoot.AssemblyLinearVelocity = Vector3.zero
					elseif not victimReleased then
						victimReleased = true
						unlockTgt()
						if targetRoot.Parent then
							ctx.ApplyPush(targetRoot, flatFwd, 48, 16, 0.2)
						end
					end

					if elapsed >= totalDur and not cutsceneEnded then
						cutsceneEnded = true
						if hbConn then
							hbConn:Disconnect()
							hbConn = nil
						end
						unlockAtt()
						ctx.CleanupCast(player, character, cast)
					end
				end)
			end,
		})
	end)
end

local cloneTemplateCache: { [string]: Model } = {}

local function getOrBuildCloneTemplate(createRigFn: (Player?, string, string?) -> Model, skinId: string): Model
	local cached = cloneTemplateCache[skinId]
	if cached then
		return cached
	end
	local template = createRigFn(nil, "Naruto", skinId)
	for _, desc in template:GetDescendants() do
		if desc:IsA("Script") or desc:IsA("LocalScript") then
			desc:Destroy()
		else
			desc.Archivable = true
		end
	end
	template.Archivable = true
	cloneTemplateCache[skinId] = template
	return template
end

function NarutoSkills.PrewarmCloneTemplates(createRigFn: (Player?, string, string?) -> Model)
	for _, skinId in { "Default", "KyuubiChakra" } do
		pcall(getOrBuildCloneTemplate, createRigFn, skinId)
	end
end

local function isValidCloneAttackTarget(attacker: Model, model: Model, maxDist: number?, originPos: Vector3?): boolean
	if not model:IsA("Model") or model:GetAttribute("IsShadowClone") or model:GetAttribute("GrabLocked") then
		return false
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local tRoot = getRoot(model)
	if not hum or hum.Health <= 0 or not tRoot then
		return false
	end
	if maxDist and originPos and (tRoot.Position - originPos).Magnitude > maxDist then
		return false
	end
	return true
end

local function resolveMouseCloneTarget(ctx: any, character: Model, root: BasePart, aimDir: Vector3, targetHint: Model?): Model?
	if targetHint
		and ctx.CombatUtils.IsHostileTarget(character, targetHint)
		and isValidCloneAttackTarget(character, targetHint, 130, root.Position)
	then
		return targetHint
	end

	local bestTarget: Model? = nil
	local bestScore = -math.huge
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else safeFlatDir(root.CFrame.LookVector)

	for _, child in Workspace:GetChildren() do
		if child:IsA("Model")
			and ctx.CombatUtils.IsHostileTarget(character, child)
			and isValidCloneAttackTarget(character, child, 95, root.Position)
		then
			local tRoot = getRoot(child) :: BasePart
			local toT = tRoot.Position - root.Position
			if toT.Magnitude > 0.1 then
				local dot = toT.Unit:Dot(dir)
				if dot >= 0.40 then
					local score = dot * 100 - toT.Magnitude * 0.45
					if score > bestScore then
						bestScore = score
						bestTarget = child
					end
				end
			end
		end
	end

	if bestTarget then
		return bestTarget
	end

	-- Fallback próximo à frente caso o jogador dispare sem mirar exatamente no modelo
	local probeOrigin = root.Position + safeFlatDir(dir) * 16
	local nearest: Model? = nil
	local nearestDist = 42
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model")
			and ctx.CombatUtils.IsHostileTarget(character, child)
			and isValidCloneAttackTarget(character, child)
		then
			local tRoot = getRoot(child) :: BasePart
			local d = (tRoot.Position - probeOrigin).Magnitude
			if d < nearestDist then
				nearestDist = d
				nearest = child
			end
		end
	end
	return nearest
end

local function groundCloneSpawnPos(desiredPos: Vector3, excludeModels: { Instance }): Vector3
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = excludeModels
	local hit = Workspace:Raycast(desiredPos + Vector3.new(0, 8, 0), Vector3.new(0, -24, 0), rayParams)
	if hit then
		return Vector3.new(desiredPos.X, hit.Position.Y + 3.0, desiredPos.Z)
	end
	return desiredPos
end

-- 2: Multi Clones das Sombras
-- Fora da defesa: requer alvo mirado com o mouse; invoca 3 clones com 1 HP que perseguem e atacam o alvo por 5s.
-- Segurando F (Blocking): invoca 3 clones parados à frente segurando F em barreira, tankando ataques e sobrevivendo até o fim de combos.
function NarutoSkills.ExecuteCloneRush(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent,
	isDefenseMode: boolean?
): boolean
	local root = getRoot(character)
	if not root then
		return false
	end

	local defenseBarrier = isDefenseMode == true
	local explicitTarget: Model? = nil
	if not defenseBarrier then
		if targetHint
			and not targetHint:GetAttribute("IsDefenseClone")
			and ctx.CombatUtils.IsHostileTarget(character, targetHint)
			and isValidCloneAttackTarget(character, targetHint, 140, root.Position)
		then
			explicitTarget = targetHint
		end
		if not explicitTarget then
			return false
		end
	end

	local windupTime = 0.22
	local cloneLifetime = 5.0
	local recoveryTime = 0.18
	local skinId = (character:GetAttribute("SkinId") :: string?) or "Default"
	local template = getOrBuildCloneTemplate(ctx.CreateCharacterRig, skinId)

	local function spawnSingleCloneModel(spawnPos: Vector3, lookDir: Vector3, nameSuffix: string, rayExclude: { Instance }, spawnedClones: { Model }): (Model?, BasePart?, Humanoid?)
		local clone = template:Clone()
		clone.Name = character.Name .. nameSuffix
		clone:SetAttribute("IsShadowClone", true)
		clone:SetAttribute("IsDefenseClone", defenseBarrier)

		local ownerVal = Instance.new("ObjectValue")
		ownerVal.Name = "CloneOwner"
		ownerVal.Value = character
		ownerVal.Parent = clone

		ctx.StateManager.InitCharacter(clone, "Naruto")
		clone:SetAttribute("SkinId", skinId)

		local cRoot = getRoot(clone)
		local cHum = clone:FindFirstChildOfClass("Humanoid")
		if not cRoot or not cHum then
			clone:Destroy()
			return nil, nil, nil
		end

		local casterHum = character:FindFirstChildOfClass("Humanoid")
		cHum.BreakJointsOnDeath = false
		cHum.DisplayName = if casterHum and casterHum.DisplayName ~= "" then casterHum.DisplayName else character.Name

		local curRoot = getRoot(character)
		if curRoot then
			local noCollideCaster = Instance.new("NoCollisionConstraint")
			noCollideCaster.Name = "CloneOwnerNoCollide"
			noCollideCaster.Part0 = cRoot
			noCollideCaster.Part1 = curRoot
			noCollideCaster.Parent = cRoot
		end

		for _, prevClone in spawnedClones do
			local prevRoot = getRoot(prevClone)
			if prevRoot then
				local nc = Instance.new("NoCollisionConstraint")
				nc.Name = "CloneSiblingNoCollide"
				nc.Part0 = cRoot
				nc.Part1 = prevRoot
				nc.Parent = cRoot
			end
		end

		clone:PivotTo(CFrame.lookAt(spawnPos, spawnPos + lookDir))
		clone.Parent = Workspace
		table.insert(spawnedClones, clone)
		table.insert(rayExclude, clone)

		pcall(function()
			cRoot:SetNetworkOwner(nil)
		end)

		vfxRemote:FireAllClients("CloneSmoke", {
			Position = spawnPos,
			Scale = 1.15,
		})

		return clone, cRoot, cHum
	end

	local function createVanishHandler(clone: Model, cRoot: BasePart, fallbackPos: Vector3): (() -> (), () -> boolean)
		local vanished = false
		local function vanish()
			if vanished then
				return
			end
			vanished = true
			local vPos = if cRoot.Parent then cRoot.Position else fallbackPos
			if clone.Parent then
				clone:SetAttribute("GrabLocked", true)
				cRoot.Anchored = true
				cRoot.AssemblyLinearVelocity = Vector3.zero
				for _, d in clone:GetDescendants() do
					if d:IsA("BasePart") then
						d.Transparency = 1
						d.CanCollide = false
						d.CanQuery = false
						d.CanTouch = false
					elseif d:IsA("Decal") or d:IsA("Texture") then
						d.Transparency = 1
					elseif d:IsA("Highlight") then
						d:Destroy()
					end
				end
			end
			vfxRemote:FireAllClients("CloneSmoke", {
				Position = vPos,
				Scale = 1.15,
			})
			task.delay(0.06, function()
				if clone.Parent then
					clone:Destroy()
				end
			end)
		end
		return vanish, function()
			return vanished
		end
	end

	-- MODO DEFESA (Naruto segurando F): mantém o Naruto em Blocking e cria barreira de 3 clones parados em Blocking à frente
	if defenseBarrier then
		ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

		local fwd = safeFlatDir(root.CFrame.LookVector)
		local right = Vector3.new(-fwd.Z, 0, fwd.X).Unit
		local spawnOffsets = {
			right * -2.6 + fwd * 3.6,
			fwd * 4.2,
			right * 2.6 + fwd * 3.6,
		}

		local rayExclude: { Instance } = { character }
		for _, child in Workspace:GetChildren() do
			if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
				table.insert(rayExclude, child)
			end
		end

		local spawnedClones: { Model } = {}
		local spawnClock = os.clock()

		for _, offset in spawnOffsets do
			local desiredPos = root.Position + offset
			local spawnPos = groundCloneSpawnPos(desiredPos, rayExclude)
			local clone, cRoot, cHum = spawnSingleCloneModel(spawnPos, fwd, "_DefenseClone", rayExclude, spawnedClones)
			if clone and cRoot and cHum then
				cHum.MaxHealth = 500
				cHum.Health = 500
				cHum.WalkSpeed = 0
				cHum.JumpPower = 0
				cHum.AutoRotate = false
				cHum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
				cRoot.Anchored = true
				ctx.StateManager.SetState(clone, ctx.Constants.States.Blocking)

				local vanishClone, isVanished = createVanishHandler(clone, cRoot, spawnPos)
				local tankedHit = false
				local checkToken = 0
				local lastHp = cHum.Health

				local function isLockedInCombo(): boolean
					if clone:GetAttribute("GrabLocked") == true then
						return true
					end
					local holdUntil = (clone:GetAttribute("ComboHoldUntil") :: number?) or 0
					return os.clock() < holdUntil
				end

				local function scheduleDefenseCheck(delaySec: number)
					if isVanished() or not clone.Parent then
						return
					end
					checkToken += 1
					local myToken = checkToken
					task.delay(math.max(0.02, delaySec), function()
						if isVanished() or not clone.Parent or checkToken ~= myToken then
							return
						end
						if isLockedInCombo() then
							local holdUntil = (clone:GetAttribute("ComboHoldUntil") :: number?) or 0
							local rem = math.max(0.12, holdUntil - os.clock() + 0.14)
							scheduleDefenseCheck(rem)
							return
						end
						if tankedHit or clone:GetAttribute("DefenseTanked") == true or (os.clock() - spawnClock) >= cloneLifetime then
							vanishClone()
						end
					end)
				end

				cHum.HealthChanged:Connect(function(newHp: number)
					if isVanished() or not clone.Parent then
						return
					end
					if newHp < lastHp - 0.001 then
						tankedHit = true
						clone:SetAttribute("DefenseTanked", true)
						if isLockedInCombo() then
							if newHp < 200 then
								cHum.Health = 500
								lastHp = 500
							else
								lastHp = newHp
							end
						else
							lastHp = newHp
							scheduleDefenseCheck(0.22)
						end
					else
						lastHp = newHp
					end
				end)

				clone:GetAttributeChangedSignal("GrabLocked"):Connect(function()
					if isVanished() or not clone.Parent then
						return
					end
					if clone:GetAttribute("GrabLocked") == true then
						tankedHit = true
						clone:SetAttribute("DefenseTanked", true)
						checkToken += 1
					else
						tankedHit = true
						scheduleDefenseCheck(0.20)
					end
				end)

				clone:GetAttributeChangedSignal("ComboHoldUntil"):Connect(function()
					if isVanished() or not clone.Parent then
						return
					end
					tankedHit = true
					local holdUntil = (clone:GetAttribute("ComboHoldUntil") :: number?) or 0
					scheduleDefenseCheck(math.max(0.18, (holdUntil - os.clock()) + 0.14))
				end)

				clone:GetAttributeChangedSignal("DefenseTanked"):Connect(function()
					if isVanished() or not clone.Parent then
						return
					end
					if clone:GetAttribute("DefenseTanked") == true then
						tankedHit = true
						if not isLockedInCombo() then
							scheduleDefenseCheck(0.22)
						end
					end
				end)

				task.delay(cloneLifetime, function()
					if not isVanished() and clone.Parent then
						scheduleDefenseCheck(0.02)
					end
				end)
			end
		end

		return true
	end

	-- MODO ATAQUE (com alvo mirado pelo mouse)
	local cast = ctx.BeginCast(player, character, "CloneRush", slotIndex, skill.Cooldown, windupTime + recoveryTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "CloneRush",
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
		local initialTarget = explicitTarget

		local fwd = safeFlatDir(aimDir)
		local right = Vector3.new(-fwd.Z, 0, fwd.X).Unit
		local spawnOffsets = {
			right * -4.2 + fwd * 2.5,
			right * 4.2 + fwd * 2.5,
			fwd * 4.8,
		}
		local surroundAngles = { math.rad(-54), math.rad(54), 0 }

		local rayExclude: { Instance } = { character }
		for _, child in Workspace:GetChildren() do
			if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
				table.insert(rayExclude, child)
			end
		end

		local spawnedClones: { Model } = {}
		local targetRoot0 = if initialTarget then getRoot(initialTarget) else nil
		local baseLookDir = if targetRoot0
			then safeFlatDir(targetRoot0.Position - curRoot.Position)
			else fwd

		for idx, offset in spawnOffsets do
			local desiredPos = curRoot.Position + offset
			local spawnPos = groundCloneSpawnPos(desiredPos, rayExclude)
			local clone, cRoot, cHum = spawnSingleCloneModel(spawnPos, baseLookDir, "_ShadowClone", rayExclude, spawnedClones)
			if clone and cRoot and cHum then
				cHum.MaxHealth = 1
				cHum.Health = 1
				cHum.AutoRotate = true

				local vanishClone, isVanished = createVanishHandler(clone, cRoot, spawnPos)

				-- Sumiço imediato em QUALQUER proc de dano (1 HP -> qualquer dano reduz abaixo de 1) ou após 5 segundos
				cHum.HealthChanged:Connect(function(newHp: number)
					if newHp < 0.999 then
						vanishClone()
					end
				end)
				cHum.Died:Connect(vanishClone)
				task.delay(cloneLifetime, vanishClone)

				local surroundAngle = surroundAngles[idx]
				task.spawn(function()
					local activeTarget = initialTarget
					local spawnClock = os.clock()
					while not isVanished() and clone.Parent and character.Parent and cHum.Health > 0 and cRoot.Parent do
						if (os.clock() - spawnClock) >= cloneLifetime or cRoot.Position.Y < -6 then
							vanishClone()
							break
						end

						if not activeTarget
							or not activeTarget.Parent
							or not isValidCloneAttackTarget(character, activeTarget)
							or not ctx.CombatUtils.IsHostileTarget(character, activeTarget)
						then
							activeTarget = resolveMouseCloneTarget(ctx, character, cRoot, cRoot.CFrame.LookVector, nil)
						end

						if activeTarget then
							local tRoot = getRoot(activeTarget)
							if tRoot then
								local toT = Vector3.new(tRoot.Position.X - cRoot.Position.X, 0, tRoot.Position.Z - cRoot.Position.Z)
								local dist = toT.Magnitude
								if dist <= 5.6 then
									cHum:MoveTo(cRoot.Position)
									if dist > 0.05 then
										cRoot.CFrame = CFrame.lookAt(cRoot.Position, Vector3.new(tRoot.Position.X, cRoot.Position.Y, tRoot.Position.Z))
									end
									if ctx.StateManager.CanAct(clone) then
										ctx.ExecuteNpcM1(clone, vfxRemote)
									end
								else
									if ctx.StateManager.GetState(clone) == ctx.Constants.States.Idle then
										cHum.WalkSpeed = 24
										local dirFromT = if dist > 0.1 then (-toT.Unit) else -fwd
										local cosA = math.cos(surroundAngle)
										local sinA = math.sin(surroundAngle)
										local rotSide = Vector3.new(dirFromT.X * cosA - dirFromT.Z * sinA, 0, dirFromT.X * sinA + dirFromT.Z * cosA)
										local moveDest = if dist > 8.5 then (tRoot.Position + rotSide * 3.0) else tRoot.Position
										cHum:MoveTo(moveDest)
									end
								end
							end
						elseif ctx.StateManager.GetState(clone) == ctx.Constants.States.Idle then
							cHum.WalkSpeed = 24
							cHum:MoveTo(spawnPos + fwd * 12)
						end

						task.wait(0.08)
					end
				end)
			end
		end

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)

	return true
end

-- 3: Rasengan (clone molda esfera na mão por ~1s; +30% velocidade em corrida contínua por 5s com hitbox fixa do M1; acerta girando o inimigo contra paredes)
function NarutoSkills.ExecuteRasengan(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	local attHum = character:FindFirstChildOfClass("Humanoid")
	if not root or not attHum then
		return
	end

	local formTime = 2.20
	local holdDuration = 5.0

	local cast = ctx.BeginCast(player, character, "Rasengan", slotIndex, skill.Cooldown, formTime + 0.25, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	-- Impede qualquer deslizamento ou recuo horizontal enquanto molda o Rasengan (sem travar gravidade quando no chão)
	local formHoldBV: BodyVelocity? = nil
	if not cast.IsAirborne then
		root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
		local bv = Instance.new("BodyVelocity")
		bv.Name = "RasenganFormAnchor"
		bv.Velocity = Vector3.zero
		bv.MaxForce = Vector3.new(1e5, 0, 1e5)
		bv.Parent = root
		Debris:AddItem(bv, formTime + 0.1)
		formHoldBV = bv
	end

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "Rasengan",
		Duration = formTime,
		Windup = formTime,
	})

	task.spawn(function()
		local formEnd = os.clock() + formTime
		while os.clock() < formEnd do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			RunService.Heartbeat:Wait()
		end
		if formHoldBV and formHoldBV.Parent then
			formHoldBV:Destroy()
		end
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local curRoot = getRoot(character)
		if not curRoot or attHum.Health <= 0 then
			ctx.CleanupCast(player, character, cast)
			return
		end

		-- Clone desaparece e Naruto recupera movimento livre com +30% de velocidade e esfera fixa na mão
		ctx.ReleaseAirHold(cast)
		character:SetAttribute("RasenganActive", true)
		ctx.CleanupCast(player, character, cast)

		vfxRemote:FireAllClients("RasenganReady", {
			Character = character,
			Duration = holdDuration,
		})

		local m1Size = ctx.Constants.Combat.M1HitboxSize
		local m1Offset = CFrame.new(ctx.Constants.Combat.M1HitboxOffset)
		local hitboxPart = ctx.CreateAttachedHitbox(
			character,
			curRoot,
			m1Offset,
			m1Size,
			"Block",
			Color3.fromRGB(55, 195, 255),
			holdDuration,
			"Rasengan",
			vfxRemote
		)

		local holdStart = os.clock()
		local hitTarget: Model? = nil
		local interrupted = false

		while (os.clock() - holdStart) < holdDuration do
			RunService.Heartbeat:Wait()
			if not character.Parent or not curRoot.Parent or attHum.Health <= 0 then
				interrupted = true
				break
			end
			if character:GetAttribute("GrabLocked") then
				interrupted = true
				break
			end
			local curState = ctx.StateManager.GetState(character)
			if curState == ctx.Constants.States.Stunned or curState == ctx.Constants.States.Ragdolled then
				interrupted = true
				break
			end

			local parts = Workspace:GetPartsInPart(hitboxPart, ctx.ExcludeAttacker(character))
			local found = ctx.FindValidEnemyFromParts(parts, character)
			if found then
				hitTarget = found
				break
			end
		end

		if hitboxPart.Parent then
			hitboxPart:Destroy()
		end
		if curRoot.Parent then
			ctx.ClearAttachedHitbox(vfxRemote, curRoot, "Rasengan")
		end

		character:SetAttribute("RasenganActive", nil)
		if character.Parent and attHum.Health > 0 and ctx.StateManager.GetState(character) == ctx.Constants.States.Idle then
			ctx.StateManager.SetState(character, ctx.Constants.States.Idle)
		end

		if not hitTarget then
			vfxRemote:FireAllClients("RasenganExpire", {
				Character = character,
				Shrink = not interrupted,
			})
			return
		end

		vfxRemote:FireAllClients("RasenganExpire", {
			Character = character,
			Shrink = false,
		})

		local tHum = hitTarget:FindFirstChildOfClass("Humanoid")
		local tRoot = getRoot(hitTarget)
		if not curRoot.Parent or not tHum or tHum.Health <= 0 or not tRoot then
			return
		end

		local isDefClone = ctx.CombatUtils.GetDefenseCloneOwner(hitTarget) ~= nil
		local blocked = (not isDefClone) and ctx.CombatUtils.IsBlockingAttack(curRoot, hitTarget, tRoot)

		if isDefClone then
			ctx.CombatUtils.NotifyDefenseCloneHit(hitTarget, 0.20)
			tHum:TakeDamage(skill.Damage)
			vfxRemote:FireAllClients("SkillImpact", {
				Attacker = character,
				Target = hitTarget,
				SkillId = "Rasengan",
				Duration = 0.22,
				Blocked = false,
			})
			return
		end

		if blocked then
			local bDmg = ctx.CombatUtils.ApplyBlockedDamage(tHum, skill.Damage, true)
			tRoot.AssemblyLinearVelocity = Vector3.zero
			ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.5)
			vfxRemote:FireAllClients("SkillImpact", {
				Attacker = character,
				Target = hitTarget,
				SkillId = "Rasengan",
				Duration = 0.22,
				Blocked = true,
			})
			vfxRemote:FireAllClients("GuardBreak", {
				Attacker = character,
				Target = hitTarget,
				Damage = bDmg,
				Duration = 1.5,
			})
			return
		end

		local isRed = character:GetAttribute("SkinId") == "KyuubiChakra"
		local flyDur = 0.72
		local wallSpinDur = 0.42
		local wallBonusDmg = 8
		local hitDamage = math.max(1, (skill.Damage or 30) - wallBonusDmg)
		local launchDir = safeFlatDir(curRoot.CFrame.LookVector)

		tHum:TakeDamage(hitDamage)
		vfxRemote:FireAllClients("SkillImpact", {
			Attacker = character,
			Target = hitTarget,
			SkillId = "Rasengan",
			Duration = 0.22,
			Blocked = false,
		})
		vfxRemote:FireAllClients("SkillHit", {
			Attacker = character,
			Target = hitTarget,
			SkillId = "Rasengan",
			Damage = hitDamage,
			Heavy = true,
		})

		if tHum.Health <= 0 then
			ctx.ApplyPush(tRoot, launchDir, 44, 16, 0.20)
			return
		end

		ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, flyDur + wallSpinDur + 0.85)
		hitTarget:SetAttribute("GrabLocked", true)
		vfxRemote:FireAllClients("RasenganHitLaunch", {
			Target = hitTarget,
			Duration = flyDur,
			IsRed = isRed,
		})

		local excludeList: { Instance } = { character, hitTarget }
		for _, child in Workspace:GetChildren() do
			if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
				table.insert(excludeList, child)
			elseif child.Name == "AnimeVFX" or child.Name == "AnimeVFXFolder" or child.Name == "HitboxDebug" then
				table.insert(excludeList, child)
			end
		end
		local worldOp = RaycastParams.new()
		worldOp.FilterType = Enum.RaycastFilterType.Exclude
		worldOp.FilterDescendantsInstances = excludeList
		worldOp.RespectCanCollide = true

		local prevAnchored = tRoot.Anchored
		tRoot.Anchored = true
		tRoot.AssemblyLinearVelocity = Vector3.zero
		tRoot.AssemblyAngularVelocity = Vector3.zero

		local launchSpeed = 68
		local flyElapsed = 0
		local hitWall = false

		while flyElapsed < flyDur do
			local dt = RunService.Heartbeat:Wait()
			flyElapsed += dt
			if not hitTarget.Parent or not tRoot.Parent or tHum.Health <= 0 then
				break
			end

			local curPos = tRoot.Position
			local stepDist = launchSpeed * dt
			local wallHit = Workspace:Raycast(curPos, launchDir * (stepDist + 2.4), worldOp)
			if wallHit and wallHit.Instance and wallHit.Instance.CanCollide and math.abs(wallHit.Normal.Y) < 0.65 then
				hitWall = true
				local n = wallHit.Normal
				local pinY = curPos.Y
				local wallFloor = Workspace:Raycast(
					Vector3.new(wallHit.Position.X + n.X * 2.1, curPos.Y + 3, wallHit.Position.Z + n.Z * 2.1),
					Vector3.new(0, -14, 0),
					worldOp
				)
				if wallFloor and pinY < (wallFloor.Position.Y + 3.4) then
					pinY = wallFloor.Position.Y + 3.4
				end
				local pinnedPos = Vector3.new(wallHit.Position.X + n.X * 2.1, pinY, wallHit.Position.Z + n.Z * 2.1)
				tRoot.CFrame = CFrame.lookAt(pinnedPos, pinnedPos - launchDir)

				tHum:TakeDamage(wallBonusDmg)
				vfxRemote:FireAllClients("SkillHit", {
					Attacker = character,
					Target = hitTarget,
					SkillId = "Rasengan",
					Damage = wallBonusDmg,
					Heavy = true,
				})
				vfxRemote:FireAllClients("RasenganHitLaunch", {
					Target = hitTarget,
					Duration = wallSpinDur,
					IsRed = isRed,
				})
				vfxRemote:FireAllClients("RasenganWallImpact", {
					Target = hitTarget,
					HitPos = wallHit.Position,
					WallNormal = n,
					WallColor = wallHit.Instance.Color,
					WallMaterial = wallHit.Instance.Material,
					IsRed = isRed,
				})

				local spinElapsed = 0
				while spinElapsed < wallSpinDur do
					spinElapsed += RunService.Heartbeat:Wait()
					if not hitTarget.Parent or not tRoot.Parent or tHum.Health <= 0 then
						break
					end
					tRoot.CFrame = CFrame.lookAt(pinnedPos, pinnedPos - launchDir)
				end

				if tRoot.Parent then
					tRoot.Anchored = prevAnchored
				end
				hitTarget:SetAttribute("GrabLocked", nil)
				if tRoot.Parent and tHum.Health > 0 then
					ctx.ApplyPush(tRoot, Vector3.new(n.X, 0, n.Z).Unit, 16, 8, 0.14)
					ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 0.75)
				end
				break
			end

			local nextPos = curPos + launchDir * stepDist
			local floorHit = Workspace:Raycast(nextPos + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), worldOp)
			if floorHit and nextPos.Y < (floorHit.Position.Y + 3.4) then
				nextPos = Vector3.new(nextPos.X, floorHit.Position.Y + 3.4, nextPos.Z)
			end
			tRoot.CFrame = CFrame.lookAt(nextPos, nextPos - launchDir)
		end

		if not hitWall then
			if tRoot.Parent then
				tRoot.Anchored = prevAnchored
			end
			hitTarget:SetAttribute("GrabLocked", nil)
			if tRoot.Parent and tHum.Health > 0 then
				ctx.ApplyPush(tRoot, launchDir, 34, 12, 0.16)
				ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 0.65)
			end
		end
	end)
end

-- 4: Fúria da Kyuubi (Grab brutal de chakra vermelho + Rasengan Vermelho)
function NarutoSkills.ExecuteKyuubiFury(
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

	local windupTime = 0.20
	local recoveryTime = 0.22
	local cast = ctx.BeginCast(player, character, "KyuubiFury", slotIndex, skill.Cooldown, windupTime + recoveryTime + 0.1, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "KyuubiFury",
		Duration = windupTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		ctx.ReleaseAirHold(cast)
		local grabDir = ctx.GetSkillAimDirection(character, cast)
		local bv = Instance.new("BodyVelocity")
		bv.Name = "KyuubiLungeBV"
		bv.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		bv.Velocity = grabDir * 44
		bv.Parent = root

		local hitboxPart = ctx.CreateAttachedHitbox(character, root, CFrame.new(0, 0, -3.5), Vector3.new(7.2, 6.8, 8.2), "Block", Color3.fromRGB(235, 32, 38), windupTime, "KyuubiFury", vfxRemote)

		local hitTarget: Model? = nil
		local t0 = os.clock()
		while (os.clock() - t0) < windupTime do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			grabDir = ctx.GetSkillAimDirection(character, cast)
			bv.Velocity = grabDir * 44
			local parts = Workspace:GetPartsInPart(hitboxPart, ctx.ExcludeAttacker(character))
			local found = ctx.FindValidEnemyFromParts(parts, character)
			if found then
				hitTarget = found
				break
			end
			task.wait(0.02)
		end

		hitboxPart:Destroy()
		ctx.ClearAttachedHitbox(vfxRemote, root, "KyuubiFury")
		if bv.Parent then
			bv:Destroy()
		end

		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local curRoot = getRoot(character)
		if not curRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		if not hitTarget then
			vfxRemote:FireAllClients("SkillStop", { Character = character, SkillId = "KyuubiFury", Recovery = recoveryTime })
			ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
			task.delay(recoveryTime, function()
				ctx.CleanupCast(player, character, cast)
			end)
			return
		end

		local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
		local targetRoot = getRoot(hitTarget)
		if not targetHumanoid or targetHumanoid.Health <= 0 or not targetRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		if ctx.CombatUtils.IsBlockingAttack(curRoot, hitTarget, targetRoot) then
			vfxRemote:FireAllClients("GuardBreak", {
				Attacker = character,
				Target = hitTarget,
				Damage = 0,
				Duration = 1.5,
			})
		end

		character:SetAttribute("SkillFreeAim", false)
		character:SetAttribute("GrabLocked", true)
		hitTarget:SetAttribute("GrabLocked", true)

		local flatFwd = safeFlatDir(grabDir)
		local originCF = CFrame.lookAt(curRoot.Position, curRoot.Position + flatFwd)
		local victimStartCF = targetRoot.CFrame
		local finisherTime = ctx.GrabPaths.KyuubiFuryFinisherTime
		local totalDur = ctx.GrabPaths.KyuubiFuryTotalDuration

		local attHum = character:FindFirstChildOfClass("Humanoid")
		local prevAttAR = if attHum then attHum.AutoRotate else true
		local prevTgtAR = targetHumanoid.AutoRotate
		if attHum then
			attHum.AutoRotate = false
		end
		targetHumanoid.AutoRotate = false

		curRoot.AssemblyLinearVelocity = Vector3.zero
		targetRoot.AssemblyLinearVelocity = Vector3.zero
		curRoot.Anchored = true
		targetRoot.Anchored = true
		curRoot.CFrame = originCF

		ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, totalDur + 0.1)
		ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, finisherTime + 1.1)

		vfxRemote:FireAllClients("GrabCutscene", {
			Attacker = character,
			Target = hitTarget,
			SkillId = "KyuubiFury",
			OriginCF = originCF,
			VictimStartCF = victimStartCF,
			ExplosionTime = finisherTime,
			Duration = totalDur,
		})

		local function unlockAtt()
			if character.Parent then
				character:SetAttribute("GrabLocked", nil)
			end
			if attHum and attHum.Parent then
				attHum.AutoRotate = prevAttAR
			end
			if curRoot.Parent then
				curRoot.Anchored = false
				curRoot.AssemblyLinearVelocity = Vector3.zero
			end
		end
		local function unlockTgt()
			if hitTarget and hitTarget.Parent then
				hitTarget:SetAttribute("GrabLocked", nil)
			end
			if targetHumanoid.Parent then
				targetHumanoid.AutoRotate = prevTgtAR
			end
			if targetRoot.Parent then
				targetRoot.Anchored = false
			end
		end

		local grabStart = os.clock()
		local hitsDone = { false, false, false }
		local finished = false
		local hbConn: RBXScriptConnection? = nil

		hbConn = RunService.Heartbeat:Connect(function()
			local elapsed = os.clock() - grabStart
			if not character.Parent or not hitTarget.Parent or (attHum and attHum.Health <= 0) then
				if hbConn then
					hbConn:Disconnect()
					hbConn = nil
				end
				if not finished then
					finished = true
					unlockTgt()
					unlockAtt()
					ctx.CleanupCast(player, character, cast)
				end
				return
			end

			if curRoot.Parent then
				curRoot.CFrame = originCF
				curRoot.AssemblyLinearVelocity = Vector3.zero
			end

			local schedule = {
				{ T = 0.45, Dmg = 9, Heavy = false },
				{ T = 0.80, Dmg = 9, Heavy = false },
				{ T = 1.48, Dmg = skill.Damage - 18, Heavy = true },
			}
			for i, entry in schedule do
				if not hitsDone[i] and elapsed >= entry.T then
					hitsDone[i] = true
					if targetHumanoid.Parent and targetHumanoid.Health > 0 then
						if not entry.Heavy and targetHumanoid.Health > 1 then
							targetHumanoid:TakeDamage(math.min(entry.Dmg, targetHumanoid.Health - 1))
						elseif entry.Heavy then
							targetHumanoid:TakeDamage(entry.Dmg)
						end
					end
					vfxRemote:FireAllClients("SkillHit", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "KyuubiFury",
						Damage = entry.Dmg,
						Heavy = entry.Heavy,
					})
				end
			end

			if elapsed < finisherTime and targetRoot.Parent then
				targetRoot.CFrame = ctx.GrabPaths.GetKyuubiFuryVictimCFrame(originCF, elapsed, victimStartCF)
				targetRoot.AssemblyLinearVelocity = Vector3.zero
			elseif not finished then
				finished = true
				if hbConn then
					hbConn:Disconnect()
					hbConn = nil
				end
				unlockTgt()
				if targetRoot.Parent then
					ctx.ApplyPush(targetRoot, flatFwd, 62, 22, 0.24)
				end
				task.delay(math.max(0.05, totalDur - finisherTime), function()
					unlockAtt()
					ctx.CleanupCast(player, character, cast)
				end)
			end
		end)
	end)
end

return NarutoSkills
