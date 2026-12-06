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
					if character.Parent then
						ctx.CombatUtils.RestoreUprightRoot(character)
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
					if hitTarget and hitTarget.Parent then
						ctx.CombatUtils.RestoreUprightRoot(hitTarget)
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
									ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "UzumakiBarrage", cast.ActivationId)
								elseif isLast then
									targetHumanoid:TakeDamage(dmg)
									ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "UzumakiBarrage", cast.ActivationId)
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
						if targetRoot.Parent then
							targetRoot.CFrame = ctx.GrabPaths.GetUzumakiBarrageVictimCFrame(originCF, finisherTime, victimStartCF, totalDur, groundDropY)
							targetRoot.AssemblyLinearVelocity = Vector3.zero
						end
						unlockTgt()
						if hitTarget.Parent and targetRoot.Parent and targetHumanoid.Parent and targetHumanoid.Health > 0 then
							targetRoot.AssemblyLinearVelocity = Vector3.zero
							ctx.CombatUtils.SlamAndPinTarget(character, hitTarget, targetRoot, vfxRemote, {
								PinDuration = 1.65,
								PeelDuration = 0.35,
								BonusImpactDamage = 0,
							})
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

local cloneTemplateCache: { [Player]: Model } = {}

local function getOrBuildCloneTemplate(createRigFn: (Player?, string) -> Model, player: Player): Model
	local cached = cloneTemplateCache[player]
	if cached then
		return cached
	end
	local template = createRigFn(player, "Naruto")
	for _, desc in template:GetDescendants() do
		if desc:IsA("Script") or desc:IsA("LocalScript") then
			desc:Destroy()
		else
			desc.Archivable = true
		end
	end
	template.Archivable = true
	cloneTemplateCache[player] = template
	return template
end

function NarutoSkills.PrewarmPlayerClone(createRigFn: (Player?, string) -> Model, player: Player)
	if not player.Parent then
		return
	end
	pcall(getOrBuildCloneTemplate, createRigFn, player)
end

function NarutoSkills.ClearPlayer(player: Player)
	local cached = cloneTemplateCache[player]
	cloneTemplateCache[player] = nil
	if cached then
		cached:Destroy()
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

local function getCharacterGroundOffset(character: Model?): number
	if not character then
		return 3.0
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	local r = getRoot(character)
	if hum and r then
		return r.Size.Y * 0.5 + hum.HipHeight
	end
	return 3.0
end

local function groundCloneSpawnPos(desiredPos: Vector3, excludeModels: { Instance }, groundHeightOffset: number?): Vector3
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = excludeModels
	local offsetY = groundHeightOffset or 3.0
	local hit = Workspace:Raycast(desiredPos + Vector3.new(0, math.max(8, offsetY + 4), 0), Vector3.new(0, -28, 0), rayParams)
	if hit then
		return Vector3.new(desiredPos.X, hit.Position.Y + offsetY, desiredPos.Z)
	end
	return desiredPos
end

local function buildWorldRayParams(extraExcludes: { Instance }?): RaycastParams
	local excludeList: { Instance } = {}
	if extraExcludes then
		for _, inst in extraExcludes do
			table.insert(excludeList, inst)
		end
	end
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(excludeList, child)
		elseif child.Name == "AnimeVFX" or child.Name == "AnimeVFXFolder" or child.Name == "HitboxDebug" then
			table.insert(excludeList, child)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludeList
	params.RespectCanCollide = true
	return params
end

local function spawnCloneFromTemplate(
	ctx: any,
	character: Model,
	template: Model,
	spawnPos: Vector3,
	lookDir: Vector3,
	nameSuffix: string,
	defenseBarrier: boolean,
	rayExclude: { Instance },
	spawnedClones: { Model },
	vfxRemote: RemoteEvent,
	skipSmoke: boolean?
): (Model?, BasePart?, Humanoid?)
	local clone = template:Clone()
	clone.Name = character.Name .. nameSuffix
	clone:SetAttribute("IsShadowClone", true)
	clone:SetAttribute("IsDefenseClone", defenseBarrier)

	local ownerVal = Instance.new("ObjectValue")
	ownerVal.Name = "CloneOwner"
	ownerVal.Value = character
	ownerVal.Parent = clone

	ctx.StateManager.InitCharacter(clone, "Naruto")
	clone:SetAttribute("Awakened", character:GetAttribute("Awakened") == true)

	for _, desc in clone:GetDescendants() do
		if desc:IsA("BasePart") and (desc:FindFirstAncestorOfClass("Accessory") ~= nil or desc.Name:find("Hitbox") ~= nil) then
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			desc.Massless = true
		end
	end

	local cRoot = getRoot(clone)
	local cHum = clone:FindFirstChildOfClass("Humanoid")
	if not cRoot or not cHum then
		clone:Destroy()
		return nil, nil, nil
	end

	local casterHum = character:FindFirstChildOfClass("Humanoid")
	cHum.BreakJointsOnDeath = false
	cHum.DisplayName = if casterHum and casterHum.DisplayName ~= "" then casterHum.DisplayName else character.Name

	local colliderNames = { "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head" }
	for _, cName in colliderNames do
		local cPart = clone:FindFirstChild(cName)
		if cPart and cPart:IsA("BasePart") then
			for _, pName in colliderNames do
				local pPart = character:FindFirstChild(pName)
				if pPart and pPart:IsA("BasePart") then
					local noCollideCaster = Instance.new("NoCollisionConstraint")
					noCollideCaster.Name = "CloneOwnerNoCollide"
					noCollideCaster.Part0 = cPart
					noCollideCaster.Part1 = pPart
					noCollideCaster.Parent = cRoot
				end
			end
		end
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

	if not skipSmoke then
		vfxRemote:FireAllClients("CloneSmoke", {
			Position = spawnPos,
			Scale = 1.15,
		})
	end

	return clone, cRoot, cHum
end

local function createCloneVanishHandler(
	clone: Model,
	cRoot: BasePart,
	fallbackPos: Vector3,
	vfxRemote: RemoteEvent
): (() -> (), () -> boolean)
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
	local template = getOrBuildCloneTemplate(ctx.CreateCharacterRig, player)

	local function spawnSingleCloneModel(spawnPos: Vector3, lookDir: Vector3, nameSuffix: string, rayExclude: { Instance }, spawnedClones: { Model }): (Model?, BasePart?, Humanoid?)
		return spawnCloneFromTemplate(ctx, character, template, spawnPos, lookDir, nameSuffix, defenseBarrier, rayExclude, spawnedClones, vfxRemote, false)
	end

	local function createVanishHandler(clone: Model, cRoot: BasePart, fallbackPos: Vector3): (() -> (), () -> boolean)
		return createCloneVanishHandler(clone, cRoot, fallbackPos, vfxRemote)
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
		local cloneGroundOffset = getCharacterGroundOffset(character)

		for _, offset in spawnOffsets do
			local desiredPos = root.Position + offset
			local spawnPos = groundCloneSpawnPos(desiredPos, rayExclude, cloneGroundOffset)
			local clone, cRoot, cHum = spawnSingleCloneModel(
				spawnPos, fwd, "_DefenseClone", rayExclude, spawnedClones)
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

		local cloneGroundOffset = getCharacterGroundOffset(character)
		for idx, offset in spawnOffsets do
			local desiredPos = curRoot.Position + offset
			local spawnPos = groundCloneSpawnPos(desiredPos, rayExclude, cloneGroundOffset)
			local clone, cRoot, cHum = spawnSingleCloneModel(
				spawnPos, baseLookDir, "_ShadowClone", rayExclude, spawnedClones)
			if clone and cRoot and cHum then
				clone:SetAttribute("SkillActivationId", cast.ActivationId)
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
-- 3: Rasengan (Clone cria +2,2s e desaparece; Naruto Base corre livre +30% por 5s e lança o inimigo até bater na parede)
-- No Manto da Kurama (1 Cauda): molda em 1,15s sem clone e pode disparar à distância pressionando [1].
local function applyRasenganTargetImpact(
	ctx: any,
	character: Model,
	activationId: any,
	skillDamage: number,
	isRed: boolean,
	curRoot: BasePart,
	hitTarget: Model,
	launchDir: Vector3,
	vfxRemote: RemoteEvent
)
	local tHum = hitTarget:FindFirstChildOfClass("Humanoid")
	local tRoot = getRoot(hitTarget)
	if not curRoot.Parent or not tHum or tHum.Health <= 0 or not tRoot then
		return
	end

	if ctx.CombatUtils.TryTriggerSuperSpeedDodge(curRoot, hitTarget, vfxRemote, false, true) then
		return
	end

	local isDefClone = ctx.CombatUtils.GetDefenseCloneOwner(hitTarget) ~= nil
	local blocked = (not isDefClone) and ctx.CombatUtils.IsBlockingAttack(curRoot, hitTarget, tRoot)

	if isDefClone then
		ctx.CombatUtils.NotifyDefenseCloneHit(hitTarget, 0.20)
		tHum:TakeDamage(skillDamage)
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
		local bDmg = ctx.CombatUtils.ApplyBlockedDamage(tHum, skillDamage, true)
		tRoot.AssemblyLinearVelocity = Vector3.zero
		ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.5)
		ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "Rasengan", activationId)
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

	local flyDur = 0.72
	local wallSpinDur = 0.42
	local wallBonusDmg = 8
	local hitDamage = math.max(1, (skillDamage or 30) - wallBonusDmg)
	local flatLaunch = safeFlatDir(launchDir)

	tHum:TakeDamage(hitDamage)
	ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "Rasengan", activationId)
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
		ctx.ApplyPush(tRoot, flatLaunch, 44, 16, 0.20, true)
		return
	end

	ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, flyDur + wallSpinDur + 0.85)
	hitTarget:SetAttribute("GrabLocked", true)
	hitTarget:SetAttribute("CustomKnockbackAnim", true)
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
		local wallHit = Workspace:Raycast(curPos, flatLaunch * (stepDist + 2.4), worldOp)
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
			tRoot.CFrame = CFrame.lookAt(pinnedPos, pinnedPos - flatLaunch)

			tHum:TakeDamage(wallBonusDmg)
			ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "Rasengan", activationId)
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
				tRoot.CFrame = CFrame.lookAt(pinnedPos, pinnedPos - flatLaunch)
			end

			if tRoot.Parent then
				tRoot.Anchored = prevAnchored
				tRoot.AssemblyLinearVelocity = Vector3.zero
			end
			if hitTarget.Parent then
				hitTarget:SetAttribute("GrabLocked", nil)
				hitTarget:SetAttribute("CustomKnockbackAnim", nil)
			end
			if hitTarget.Parent and tRoot.Parent and tHum.Parent and tHum.Health > 0 then
				ctx.CombatUtils.PinTargetToSurface(
					character,
					hitTarget,
					tRoot,
					wallHit.Position,
					n,
					wallHit.Instance.Color,
					wallHit.Instance.Material,
					{
						PinDuration = 1.65,
						PeelDuration = 0.35,
						BonusImpactDamage = 0,
						SkipImpactVFX = true,
						VfxRemote = vfxRemote,
					}
				)
			end
			break
		end

		local nextPos = curPos + flatLaunch * stepDist
		local floorHit = Workspace:Raycast(nextPos + Vector3.new(0, 3, 0), Vector3.new(0, -14, 0), worldOp)
		if floorHit and nextPos.Y < (floorHit.Position.Y + 3.4) then
			nextPos = Vector3.new(nextPos.X, floorHit.Position.Y + 3.4, nextPos.Z)
		end
		tRoot.CFrame = CFrame.lookAt(nextPos, nextPos - flatLaunch)
	end

	if not hitWall then
		if tRoot.Parent then
			tRoot.Anchored = prevAnchored
		end
		hitTarget:SetAttribute("GrabLocked", nil)
		if tRoot.Parent and tHum.Health > 0 then
			ctx.ApplyPush(tRoot, flatLaunch, 34, 12, 0.16, true)
			ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 0.65)
		end
		hitTarget:SetAttribute("CustomKnockbackAnim", nil)
	end
end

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

	local isKurama = (character:GetAttribute("CharacterId") == "Naruto") and (character:GetAttribute("Awakened") == true)
	local formTime = if isKurama then 1.15 else 2.20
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

		-- Clone desaparece (ou na Kurama já moldou direto) e Naruto recupera movimento livre com +30% de velocidade e esfera fixa na mão
		ctx.ReleaseAirHold(cast)
		character:SetAttribute("RasenganStretchFired", nil)
		character:SetAttribute("RasenganCastCooldown", skill.Cooldown)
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
		local stretchFired = false

		while (os.clock() - holdStart) < holdDuration do
			RunService.Heartbeat:Wait()
			if character:GetAttribute("RasenganStretchFired") == true then
				stretchFired = true
				break
			end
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
		character:SetAttribute("RasenganCastCooldown", nil)
		if stretchFired then
			character:SetAttribute("RasenganStretchFired", nil)
			return
		end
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

		applyRasenganTargetImpact(
			ctx,
			character,
			cast.ActivationId,
			skill.Damage or 30,
			character:GetAttribute("Awakened") == true,
			curRoot,
			hitTarget,
			safeFlatDir(curRoot.CFrame.LookVector),
			vfxRemote
		)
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
			if hitTarget and hitTarget.Parent then
				ctx.CombatUtils.RestoreUprightRoot(hitTarget)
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
							ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "KyuubiFury", cast.ActivationId)
						elseif entry.Heavy then
							targetHumanoid:TakeDamage(entry.Dmg)
							ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "KyuubiFury", cast.ActivationId)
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

-- Mantém a shuriken colada no inimigo por 0,5s aplicando 5 tics bloqueáveis de dano de corte a cada 0,10s
local function runFuumaGrindTicks(
	ctx: any,
	attacker: Model,
	target: Model,
	aimDir: Vector3,
	totalDamage: number,
	isRed: boolean,
	vfxRemote: RemoteEvent,
	onFrame: ((tRoot: BasePart) -> ())?,
	activationId: number?
): boolean
	local tHum = target:FindFirstChildOfClass("Humanoid")
	local tRoot = getRoot(target)
	if not tHum or tHum.Health <= 0 or not tRoot then
		return false
	end

	local tickCount = 5
	local tickInterval = 0.10
	local perTickDmg = math.max(1, math.round(totalDamage / tickCount))
	local pushDir = safeFlatDir(aimDir)
	local anyUnblocked = false

	for tick = 1, tickCount do
		if not attacker.Parent or not target.Parent or not tRoot.Parent or tHum.Health <= 0 then
			break
		end
		if onFrame then
			onFrame(tRoot)
		end

		local blockOrigin = CFrame.new(tRoot.Position - pushDir * 6.0)
		local blocked = ctx.CombatUtils.IsBlockingAttack(blockOrigin, target, tRoot)
		if blocked then
			local bDmg = ctx.CombatUtils.ApplyBlockedDamage(tHum, perTickDmg, false)
			vfxRemote:FireAllClients("BlockedHit", {
				Attacker = attacker,
				Target = target,
				Damage = bDmg,
			})
			vfxRemote:FireAllClients("SkillImpact", {
				Attacker = attacker,
				Target = target,
				SkillId = "FuumaShuriken",
				Duration = 0.12,
				Blocked = true,
			})
		else
			anyUnblocked = true
			tHum:TakeDamage(perTickDmg)
			ctx.ProgressionService.RegisterSkillHit(attacker, target, "FuumaShuriken", activationId)
			ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 0.70)
			tRoot.AssemblyLinearVelocity = Vector3.zero
			vfxRemote:FireAllClients("SkillHit", {
				Attacker = attacker,
				Target = target,
				SkillId = "FuumaShuriken",
				Damage = perTickDmg,
				Heavy = (tick == tickCount),
			})
			vfxRemote:FireAllClients("FuumaGrindTick", {
				Target = target,
				AimDir = pushDir,
				IsRed = isRed,
			})
		end

		local waitUntil = os.clock() + tickInterval
		while os.clock() < waitUntil do
			RunService.Heartbeat:Wait()
			if not attacker.Parent or not target.Parent or not tRoot.Parent or tHum.Health <= 0 then
				break
			end
			if onFrame then
				onFrame(tRoot)
			end
		end
	end

	return anyUnblocked
end

local function runBlockableProjectile(
	ctx: any,
	attacker: Model,
	startPos: Vector3,
	aimDir: Vector3,
	opts: {
		ProjId: string,
		SkillId: string,
		ActivationId: number?,
		Damage: number,
		Distance: number,
		Duration: number,
		BoxSize: Vector3,
		DebugColor: Color3,
		StunDuration: number,
		PushHoriz: number,
		PushUp: number,
		EndEvent: string,
		HeavyHit: boolean,
		StickEvent: string?,
		StickDuration: number?,
		IsRed: boolean?,
		BreakTier: string?,
		PierceDestructible: boolean?,
		CarveRadius: number?,
	},
	vfxRemote: RemoteEvent
)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local speed = opts.Distance / math.max(0.04, opts.Duration)

	ctx.ProjectileService.Spawn({
		Id = opts.ProjId,
		Owner = attacker,
		OriginalLauncher = attacker,
		SkillId = opts.SkillId,
		ActivationId = opts.ActivationId,
		-- Projéteis físicos (Fuuma Shuriken e Kunai):
		-- * Se anulam e explodem mutuamente ao colidir com Corte de Antimagia do Asta ou outros projéteis;
		-- * Na Skill 4 do Asta (Defesa Antimagia), funcionam apenas como block comum do jogo.
		Category = ctx.CombatUtils.DamageCategories.Physical,
		IsMetal = true,
		IsAntiMagic = false,
		Origin = startPos,
		Direction = dir,
		Speed = speed,
		MaxDistance = opts.Distance,
		HitboxSize = opts.BoxSize,
		ClashRadius = math.max(opts.BoxSize.X, opts.BoxSize.Y, opts.BoxSize.Z) * 0.42,
		DebugColor = opts.DebugColor,
		Damage = opts.Damage,
		GuardBreak = false,
		StunDuration = opts.StunDuration,
		Heavy = opts.HeavyHit,
		PushHoriz = opts.PushHoriz,
		PushUp = opts.PushUp,
		PushDur = 0.18,
		BlockPushHoriz = 16,
		CheckWorld = true,
		BreakTier = opts.BreakTier or "None",
		PierceDestructible = opts.PierceDestructible == true,
		CarveRadius = opts.CarveRadius or 2.8,
		VfxRemote = vfxRemote,
		ApplyPushFn = ctx.ApplyPush,
		OnHitTarget = function(target: Model, curPos: Vector3, proj: any): boolean
			local tHum = target:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(target)
			if not tHum or tHum.Health <= 0 or not tRoot then
				return false
			end
			local projActId = if proj then proj.ActivationId else opts.ActivationId

			local isDefClone = ctx.CombatUtils.GetDefenseCloneOwner(target) ~= nil
			if isDefClone then
				ctx.CombatUtils.NotifyDefenseCloneHit(target, if opts.StickDuration then opts.StickDuration else 0.22)
				tHum:TakeDamage(opts.Damage)
				vfxRemote:FireAllClients(opts.EndEvent, {
					ProjId = opts.ProjId,
					HitPos = tRoot.Position,
					Target = target,
					Blocked = false,
				})
				return true
			end

			local pushDir = safeFlatDir(dir)
			if opts.StickEvent and opts.StickDuration and opts.StickDuration > 0 then
				vfxRemote:FireAllClients(opts.StickEvent, {
					ProjId = opts.ProjId,
					Target = target,
					AimDir = dir,
					Duration = opts.StickDuration,
					IsRed = opts.IsRed == true,
				})
				task.spawn(function()
					local anyUnblocked = runFuumaGrindTicks(ctx, attacker, target, dir, opts.Damage, opts.IsRed == true, vfxRemote, nil, projActId)
					if anyUnblocked and target.Parent and tRoot.Parent and tHum.Health > 0 then
						ctx.ApplyPush(tRoot, pushDir, opts.PushHoriz, opts.PushUp, 0.18)
					end
					vfxRemote:FireAllClients(opts.EndEvent, {
						ProjId = opts.ProjId,
						HitPos = if tRoot.Parent then tRoot.Position else curPos,
						Target = target,
						Blocked = not anyUnblocked,
					})
				end)
				return true
			end

			local blockOrigin = CFrame.new(curPos - dir * 6.0)
			local blocked = ctx.CombatUtils.IsBlockingAttack(blockOrigin, target, tRoot)
			if blocked then
				local bDmg = ctx.CombatUtils.ApplyBlockedDamage(tHum, opts.Damage, false)
				ctx.ApplyPush(tRoot, pushDir, 16, 0, 0.12)
				vfxRemote:FireAllClients("BlockedHit", {
					Attacker = attacker,
					Target = target,
					Damage = bDmg,
				})
				vfxRemote:FireAllClients("SkillImpact", {
					Attacker = attacker,
					Target = target,
					SkillId = opts.SkillId,
					Duration = 0.18,
					Blocked = true,
				})
			else
				tHum:TakeDamage(opts.Damage)
				ctx.ProgressionService.RegisterSkillHit(attacker, target, opts.SkillId, projActId)
				ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, opts.StunDuration)
				ctx.ApplyPush(tRoot, pushDir, opts.PushHoriz, opts.PushUp, 0.18)
				vfxRemote:FireAllClients("SkillHit", {
					Attacker = attacker,
					Target = target,
					SkillId = opts.SkillId,
					Damage = opts.Damage,
					Heavy = opts.HeavyHit,
				})
				vfxRemote:FireAllClients("SkillImpact", {
					Attacker = attacker,
					Target = target,
					SkillId = opts.SkillId,
					Duration = 0.20,
					Blocked = false,
				})
			end
			vfxRemote:FireAllClients(opts.EndEvent, {
				ProjId = opts.ProjId,
				HitPos = tRoot.Position,
				Target = target,
				Blocked = blocked,
			})
			return true
		end,
		OnHitWorld = function(hitPos: Vector3): boolean
			vfxRemote:FireAllClients(opts.EndEvent, {
				ProjId = opts.ProjId,
				HitPos = hitPos,
				IsWall = true,
			})
			return true
		end,
		OnCancelled = function(cancelPos: Vector3)
			vfxRemote:FireAllClients(opts.EndEvent, {
				ProjId = opts.ProjId,
				HitPos = cancelPos,
				IsWall = false,
			})
		end,
	})
end

-- Aplica exatamente os atributos do 5º golpe do M1 no chute surpresa ao destransformar da Fūma Shuriken
local function applyM1FinisherKick(
	ctx: any,
	attacker: Model,
	attackerRoot: BasePart,
	target: Model,
	kickDir: Vector3,
	vfxRemote: RemoteEvent,
	activationId: number?
)
	local tHum = target:FindFirstChildOfClass("Humanoid")
	local tRoot = getRoot(target)
	if not tHum or tHum.Health <= 0 or not tRoot then
		return
	end

	if ctx.CombatUtils.TryTriggerSuperSpeedDodge(attackerRoot, target, vfxRemote, false) then
		return
	end

	local kickDmg = ctx.Constants.Combat.M1FinisherDamage
	local kickStun = ctx.Constants.Combat.M1FinisherStun
	if ctx.CombatUtils.IsBlockingAttack(attackerRoot, target, tRoot) then
		local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(tHum, kickDmg, true)
		tRoot.AssemblyLinearVelocity = Vector3.zero
		ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 1.5)
		ctx.ProgressionService.RegisterSkillHit(attacker, target, "FuumaShuriken", activationId)
		vfxRemote:FireAllClients("GuardBreak", {
			Attacker = attacker,
			Target = target,
			Damage = blockedDmg,
			Duration = 1.5,
		})
		return
	end

	tHum:TakeDamage(kickDmg)
	ctx.ProgressionService.RegisterSkillHit(attacker, target, "FuumaShuriken", activationId)
	ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, kickStun)
	ctx.ApplyPush(tRoot, safeFlatDir(kickDir), 55, 18, 0.22)
	vfxRemote:FireAllClients("M1Hit", {
		Attacker = attacker,
		Target = target,
		Damage = kickDmg,
		Finisher = true,
	})
end

-- 4: Shuriken Vento Demoníaco (Toque 4: Fūma Shuriken bloqueável | Segurar 4: Transformação em Shuriken + Clone isca andando na última direção)
function NarutoSkills.ExecuteFuumaShuriken(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent,
	lastMoveDir: Vector3?
)
	local root = getRoot(character)
	local attHum = character:FindFirstChildOfClass("Humanoid")
	if not root or not attHum then
		return
	end

	local walkDir = if lastMoveDir and lastMoveDir.Magnitude > 0.1
		then safeFlatDir(lastMoveDir)
		elseif attHum.MoveDirection.Magnitude > 0.1 then safeFlatDir(attHum.MoveDirection)
		else safeFlatDir(root.CFrame.LookVector)

	local smokeTime = 0.85
	local throwWind = 0.18
	local throwRec = 0.22
	local isRed = character:GetAttribute("Awakened") == true

	local cast = ctx.BeginCast(player, character, "FuumaShuriken", slotIndex, skill.Cooldown, smokeTime + 3.2, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	local formHoldBV: BodyVelocity? = nil
	if not cast.IsAirborne then
		root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
		local bv = Instance.new("BodyVelocity")
		bv.Name = "FuumaSmokeAnchor"
		bv.Velocity = Vector3.zero
		bv.MaxForce = Vector3.new(1e5, 0, 1e5)
		bv.Parent = root
		Debris:AddItem(bv, smokeTime + 0.35)
		formHoldBV = bv
	end

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "FuumaShuriken",
		Duration = smokeTime,
		Windup = smokeTime,
	})
	vfxRemote:FireAllClients("FuumaDenseSmoke", {
		Character = character,
		Duration = smokeTime,
	})

	task.spawn(function()
		local smokeEnd = os.clock() + smokeTime
		while os.clock() < smokeEnd do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			RunService.Heartbeat:Wait()
		end

		if not ctx.IsCastAlive(player, character, cast) then
			if formHoldBV and formHoldBV.Parent then
				formHoldBV:Destroy()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		local curRoot = getRoot(character)
		if not curRoot or attHum.Health <= 0 then
			if formHoldBV and formHoldBV.Parent then
				formHoldBV:Destroy()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		local isHoldTransform = not cast.Released
		local projId = ("%s_%.3f"):format(character.Name, os.clock())

		-- TOQUE 4: Apenas invoca a Fūma Shuriken e arremessa normalmente (bloqueável)
		if not isHoldTransform then
			vfxRemote:FireAllClients("FuumaHandHold", {
				Character = character,
				Duration = throwWind + 0.04,
				IsRed = isRed,
			})
			vfxRemote:FireAllClients("SkillCast", {
				Character = character,
				SkillId = "FuumaThrow",
				Duration = throwWind + throwRec,
				Windup = throwWind,
			})

			local windEnd = os.clock() + throwWind
			while os.clock() < windEnd do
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

			local throwRoot = getRoot(character)
			if not throwRoot then
				ctx.CleanupCast(player, character, cast)
				return
			end
			local aimDir = ctx.GetSkillAimDirection(character, cast)
			local startPos = throwRoot.Position + aimDir * 2.8 + Vector3.new(0, 0.35, 0)
			local dist = 76
			local flyDur = 0.90

			vfxRemote:FireAllClients("FuumaProjStart", {
				ProjId = projId,
				Attacker = character,
				StartPos = startPos,
				AimDir = aimDir,
				Distance = dist,
				Duration = flyDur,
				IsRed = isRed,
			})

			runBlockableProjectile(ctx, character, startPos, aimDir, {
				ProjId = projId,
				SkillId = "FuumaShuriken",
				ActivationId = cast.ActivationId,
				Damage = skill.Damage,
				Distance = dist,
				Duration = flyDur,
				BoxSize = Vector3.new(5.6, 3.2, 5.6),
				DebugColor = Color3.fromRGB(200, 220, 255),
				StunDuration = 0.85,
				PushHoriz = 40,
				PushUp = 14,
				EndEvent = "FuumaProjEnd",
				HeavyHit = true,
				StickEvent = "FuumaProjStick",
				StickDuration = 0.50,
				IsRed = isRed,
				BreakTier = "Light",
				PierceDestructible = false,
				CarveRadius = 2.8,
			}, vfxRemote)

			task.delay(throwRec, function()
				ctx.CleanupCast(player, character, cast)
			end)
			return
		end

		-- SEGURAR 4: Henge no Jutsu — Naruto original vira a Fūma Shuriken e um Clone fica no lugar arremessando e andando na última direção
		local template = getOrBuildCloneTemplate(ctx.CreateCharacterRig, player)
		local rayExclude: { Instance } = { character }
		for _, child in Workspace:GetChildren() do
			if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
				table.insert(rayExclude, child)
			end
		end
		local spawnedClones: { Model } = {}
		local aimAtCast = ctx.GetSkillAimDirection(character, cast)
		local cloneGroundOffset = getCharacterGroundOffset(character)
		local decoyPos = if cast.IsAirborne then curRoot.Position else groundCloneSpawnPos(curRoot.Position, rayExclude, cloneGroundOffset)
		local decoyClone, decoyRoot, decoyHum = spawnCloneFromTemplate(
			ctx,
			character,
			template,
			decoyPos,
			safeFlatDir(aimAtCast),
			"_FuumaDecoy",
			false,
			rayExclude,
			spawnedClones,
			vfxRemote,
			true
		)

		local decoyVanish: (() -> ())? = nil
		local isDecoyVanished: (() -> boolean)? = nil
		if decoyClone and decoyRoot and decoyHum then
			decoyHum.MaxHealth = 1
			decoyHum.Health = 1
			decoyHum.AutoRotate = true
			local dv, iv = createCloneVanishHandler(decoyClone, decoyRoot, decoyPos, vfxRemote)
			decoyVanish = dv
			isDecoyVanished = iv
			decoyHum.HealthChanged:Connect(function(newHp: number)
				if newHp < 0.999 then
					dv()
				end
			end)
			decoyHum.Died:Connect(dv)

			vfxRemote:FireAllClients("FuumaHandHold", {
				Character = decoyClone,
				Duration = throwWind + 0.04,
				IsRed = isRed,
			})
			vfxRemote:FireAllClients("SkillCast", {
				Character = decoyClone,
				SkillId = "FuumaThrow",
				Duration = throwWind + 0.24,
				Windup = throwWind,
			})

			task.spawn(function()
				task.wait(throwWind + 0.20)
				while not iv() and decoyClone.Parent and decoyRoot.Parent and decoyHum.Health > 0 do
					if character:GetAttribute("FuumaTransformed") ~= true then
						break
					end
					if decoyRoot.Position.Y < -6 then
						dv()
						break
					end
					decoyHum.WalkSpeed = ctx.Constants.Movement.WalkSpeed
					decoyHum:MoveTo(decoyRoot.Position + walkDir * 48)
					task.wait(0.10)
				end
			end)
		end

		local windEnd = os.clock() + throwWind
		while os.clock() < windEnd do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			RunService.Heartbeat:Wait()
		end
		if formHoldBV and formHoldBV.Parent then
			formHoldBV:Destroy()
		end
		if not ctx.IsCastAlive(player, character, cast) then
			if decoyVanish then
				decoyVanish()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		local launchRoot = getRoot(character)
		if not launchRoot then
			if decoyVanish then
				decoyVanish()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		local flyDir = ctx.GetSkillAimDirection(character, cast)
		local flatFlyDir = safeFlatDir(flyDir)

		ctx.ReleaseAirHold(cast)
		character:SetAttribute("SkillFreeAim", false)
		character:SetAttribute("FuumaTransformed", true)

		local flySpeed = 84
		local maxRange = 76
		local maxFlyDur = maxRange / flySpeed
		launchRoot.CFrame = ctx.SafeLookAt(launchRoot.Position, flyDir)

		local flightGyro = Instance.new("BodyGyro")
		flightGyro.Name = "FuumaFlightGyro"
		flightGyro.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
		flightGyro.P = 4.5e4
		flightGyro.D = 900
		flightGyro.CFrame = ctx.SafeLookAt(launchRoot.Position, flyDir)
		flightGyro.Parent = launchRoot

		local flightBV = Instance.new("BodyVelocity")
		flightBV.Name = "FuumaFlightBV"
		flightBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
		flightBV.Velocity = flyDir * flySpeed
		flightBV.Parent = launchRoot

		local shurikenHB = ctx.CreateAttachedHitbox(
			character,
			launchRoot,
			CFrame.identity,
			Vector3.new(5.6, 3.2, 5.6),
			"Block",
			Color3.fromRGB(205, 228, 255),
			maxFlyDur + 0.1,
			"FuumaTransformed",
			vfxRemote
		)

		vfxRemote:FireAllClients("FuumaTransformStart", {
			Character = character,
			IsRed = isRed,
		})

		local cleanedTransform = false
		local function untransformNaruto(playSmoke: boolean)
			if cleanedTransform then
				return
			end
			cleanedTransform = true
			if flightGyro.Parent then
				flightGyro:Destroy()
			end
			if flightBV.Parent then
				flightBV:Destroy()
			end
			if shurikenHB.Parent then
				shurikenHB:Destroy()
			end
			if launchRoot.Parent then
				ctx.ClearAttachedHitbox(vfxRemote, launchRoot, "FuumaTransformed")
				launchRoot.AssemblyLinearVelocity = Vector3.zero
			end
			character:SetAttribute("FuumaTransformed", nil)
			vfxRemote:FireAllClients("FuumaTransformEnd", {
				Character = character,
				Smoke = playSmoke,
			})
			-- Só após o Naruto original voltar ao normal é que o clone isca desaparece em fumaça
			if decoyVanish and (not isDecoyVanished or not isDecoyVanished()) then
				decoyVanish()
			end
		end

		local worldOp = buildWorldRayParams({ character })
		local flyStartPos = launchRoot.Position
		local prevFlyPos = flyStartPos
		local flyStart = os.clock()
		local enteredNearZone: { [Model]: boolean } = {}
		local hitTarget: Model? = nil
		local nearMissTarget: Model? = nil
		local hitWall = false

		while (os.clock() - flyStart) < maxFlyDur do
			local dt = RunService.Heartbeat:Wait()
			if not character.Parent or not launchRoot.Parent or attHum.Health <= 0 then
				untransformNaruto(true)
				ctx.CleanupCast(player, character, cast)
				return
			end
			local curState = ctx.StateManager.GetState(character)
			if curState == ctx.Constants.States.Stunned or curState == ctx.Constants.States.Ragdolled then
				untransformNaruto(true)
				ctx.CleanupCast(player, character, cast)
				return
			end

			local curPos = launchRoot.Position
			local targetVel = flyDir * flySpeed
			local floorRay = Workspace:Raycast(curPos + Vector3.new(0, 3.0, 0), Vector3.new(0, -10.0, 0), worldOp)
			if floorRay and curPos.Y < (floorRay.Position.Y + 2.8) and targetVel.Y < 0 then
				targetVel = Vector3.new(targetVel.X, 12, targetVel.Z)
			end
			flightBV.Velocity = targetVel

			local segVec = curPos - prevFlyPos
			local stepProbe = if segVec.Magnitude > 0.05 then segVec.Magnitude else (flySpeed * dt)
			local wallHit = Workspace:Raycast(curPos, flyDir * (stepProbe + 2.6), worldOp)
			prevFlyPos = curPos
			if wallHit and wallHit.Instance and wallHit.Instance.CanCollide and math.abs(wallHit.Normal.Y) < 0.65 then
				hitWall = true
				break
			end

			-- Colisão externa com outros projéteis (Naruto transformado conta como projétil "Physical")
			local clashed, _, clashPos = ctx.ProjectileService.CheckExternalClash(
				character,
				curPos,
				3.2,
				ctx.CombatUtils.DamageCategories.Physical,
				vfxRemote
			)
			if clashed then
				untransformNaruto(true)
				if launchRoot.Parent and cast.IsAirborne then
					ctx.ReattachAirHold(character, launchRoot, cast)
				end
				ctx.StateManager.SetState(character, ctx.Constants.States.Stunned, 0.45)
				vfxRemote:FireAllClients("CloneSmoke", { Position = clashPos or curPos, Scale = 1.45 })
				task.delay(0.45, function()
					ctx.CleanupCast(player, character, cast)
				end)
				return
			end

			local parts = Workspace:GetPartsInPart(shurikenHB, ctx.ExcludeAttacker(character))
			local candidates = ctx.CombatUtils.SortAndFilterDefenseBarriers(flyStartPos, ctx.CollectModelsInOrientedBox(character, shurikenHB.CFrame, Vector3.new(5.6, 3.2, 5.6)), {})
			if #candidates == 0 then
				local found = ctx.FindValidEnemyFromParts(parts, character)
				if found then
					candidates = { found }
				end
			end

			for _, cand in candidates do
				if not cand:GetAttribute("GrabLocked") then
					local cHum = cand:FindFirstChildOfClass("Humanoid")
					if cHum and cHum.Health > 0 then
						if ctx.CombatUtils.TryTriggerSuperSpeedDodge(curPos, cand, vfxRemote, false) then
							continue
						end
						hitTarget = cand
						break
					end
				end
			end
			if hitTarget then
				break
			end

			-- Detecta se passou raspando perto de um inimigo e já cruzou o plano lateral dele (esquiva / erro por perto -> Kunai!)
			local bestPassTarget: Model? = nil
			local bestPassPerp = 13.5
			for _, child in Workspace:GetChildren() do
				if child:IsA("Model")
					and child ~= character
					and not child:GetAttribute("IsShadowClone")
					and not child:GetAttribute("GrabLocked")
					and ctx.CombatUtils.IsHostileTarget(character, child)
				then
					local eHum = child:FindFirstChildOfClass("Humanoid")
					local eRoot = getRoot(child)
					if eHum and eHum.Health > 0 and eRoot then
						local rel = eRoot.Position - curPos
						local fwdDist = rel:Dot(flyDir)
						local perpDist = (rel - flyDir * fwdDist).Magnitude
						if perpDist <= 13.5 and fwdDist >= -4.0 and fwdDist <= 16.0 then
							enteredNearZone[child] = true
						elseif enteredNearZone[child] and perpDist <= 15.0 and fwdDist < -4.2 and fwdDist > -16.0 then
							if perpDist < bestPassPerp then
								bestPassPerp = perpDist
								bestPassTarget = child
							end
						end
					end
				end
			end
			if bestPassTarget then
				nearMissTarget = bestPassTarget
				break
			end

			if (curPos - flyStartPos).Magnitude >= maxRange then
				break
			end
		end

		if not hitTarget and not nearMissTarget then
			-- Verifica último caso no fim do alcance / parede se algum alvo da zona próxima ainda está perto
			local endPos = if launchRoot.Parent then launchRoot.Position else flyStartPos
			local closestDist = 20.0
			for model in enteredNearZone do
				if model.Parent and not model:GetAttribute("GrabLocked") then
					local eHum = model:FindFirstChildOfClass("Humanoid")
					local eRoot = getRoot(model)
					if eHum and eHum.Health > 0 and eRoot then
						local d = (eRoot.Position - endPos).Magnitude
						if d <= closestDist then
							closestDist = d
							nearMissTarget = model
						end
					end
				end
			end
		end

		-- RESULTADO 1: Acertou inimigo transformado -> cortes bloqueáveis -> revela Naruto -> chute GuardBreak estilo 5º M1
		if hitTarget then
			local tHum = hitTarget:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(hitTarget)
			if tHum and tHum.Health > 0 and tRoot then
				local isDefClone = ctx.CombatUtils.GetDefenseCloneOwner(hitTarget) ~= nil
				if isDefClone then
					ctx.CombatUtils.NotifyDefenseCloneHit(hitTarget, 0.25)
					tHum:TakeDamage(skill.Damage)
					untransformNaruto(true)
					ctx.ApplyPush(launchRoot, -flatFlyDir, 20, 8, 0.14)
					task.delay(0.18, function()
						ctx.CleanupCast(player, character, cast)
					end)
					return
				end

				-- Fica 0,5s colado girando no inimigo dando tics múltiplos de corte antes de destransformar e chutar
				if flightBV.Parent then
					flightBV:Destroy()
				end
				if flightGyro.Parent then
					flightGyro:Destroy()
				end
				local prevAnchored = launchRoot.Anchored
				launchRoot.Anchored = true
				launchRoot.AssemblyLinearVelocity = Vector3.zero

				runFuumaGrindTicks(ctx, character, hitTarget, flyDir, skill.Damage, isRed, vfxRemote, function(liveRoot: BasePart)
					if launchRoot.Parent and liveRoot.Parent then
						local stickPos = liveRoot.Position - flatFlyDir * 2.1
						launchRoot.CFrame = CFrame.lookAt(Vector3.new(stickPos.X, liveRoot.Position.Y + 0.35, stickPos.Z), liveRoot.Position)
					end
				end, cast.ActivationId)

				if launchRoot.Parent then
					launchRoot.Anchored = prevAnchored
				end
				if not character.Parent or not launchRoot.Parent or attHum.Health <= 0 then
					untransformNaruto(true)
					ctx.CleanupCast(player, character, cast)
					return
				end

				-- Após os 0,5s colado cortando, destransforma diante do inimigo e executa o chute GuardBreak estilo 5º M1
				if tRoot.Parent then
					local revealPos = tRoot.Position - flatFlyDir * 3.4
					launchRoot.CFrame = CFrame.lookAt(Vector3.new(revealPos.X, math.max(tRoot.Position.Y, revealPos.Y), revealPos.Z), tRoot.Position)
				end
				untransformNaruto(true)
				if cast.IsAirborne then
					ctx.ReattachAirHold(character, launchRoot, cast)
				end

				local kickWind = 0.13
				local kickRec = 0.22
				vfxRemote:FireAllClients("SkillCast", {
					Character = character,
					SkillId = "FuumaKick",
					Duration = kickWind + kickRec,
					Windup = kickWind,
				})

				task.delay(kickWind, function()
					if character.Parent and launchRoot.Parent and attHum.Health > 0 and tRoot.Parent and tHum.Health > 0 then
						if (tRoot.Position - launchRoot.Position).Magnitude <= 8.5 then
							local kickDir = safeFlatDir(tRoot.Position - launchRoot.Position)
							applyM1FinisherKick(ctx, character, launchRoot, hitTarget, kickDir, vfxRemote, cast.ActivationId)
							vfxRemote:FireAllClients("SkillImpact", {
								Attacker = character,
								Target = hitTarget,
								SkillId = "FuumaKick",
								Duration = kickRec,
								Blocked = false,
							})
						end
					end
				end)

				task.delay(kickWind + kickRec, function()
					ctx.CleanupCast(player, character, cast)
				end)
				return
			end
		end

		-- RESULTADO 2: Passou perto sem acertar -> revela Naruto e arremessa uma kunai no inimigo
		if nearMissTarget and nearMissTarget.Parent then
			local nRoot = getRoot(nearMissTarget)
			local nHum = nearMissTarget:FindFirstChildOfClass("Humanoid")
			if nRoot and nHum and nHum.Health > 0 and launchRoot.Parent then
				untransformNaruto(true)
				if cast.IsAirborne then
					ctx.ReattachAirHold(character, launchRoot, cast)
				end
				local flatFace = safeFlatDir(nRoot.Position - launchRoot.Position)
				launchRoot.CFrame = CFrame.lookAt(launchRoot.Position, launchRoot.Position + flatFace)

				local kWind = 0.14
				local kRec = 0.20
				vfxRemote:FireAllClients("SkillCast", {
					Character = character,
					SkillId = "FuumaKunai",
					Duration = kWind + kRec,
					Windup = kWind,
				})

				task.delay(kWind, function()
					if not character.Parent or not launchRoot.Parent or attHum.Health <= 0 then
						ctx.CleanupCast(player, character, cast)
						return
					end
					local liveRoot = getRoot(nearMissTarget :: Model)
					local aimTargetPos = if liveRoot then liveRoot.Position else nRoot.Position
					local kDelta = aimTargetPos - launchRoot.Position
					local kDir = if kDelta.Magnitude > 0.05 then kDelta.Unit else flatFace
					local kStart = launchRoot.Position + kDir * 2.2 + Vector3.new(0, 0.4, 0)
					local kDist = math.clamp(kDelta.Magnitude + 18, 28, 48)
					local kDur = kDist / 118
					local kProjId = projId .. "_kunai"

					vfxRemote:FireAllClients("FuumaKunaiStart", {
						ProjId = kProjId,
						Attacker = character,
						StartPos = kStart,
						AimDir = kDir,
						Distance = kDist,
						Duration = kDur,
						IsRed = isRed,
					})

					runBlockableProjectile(ctx, character, kStart, kDir, {
						ProjId = kProjId,
						SkillId = "FuumaKunai",
						ActivationId = cast.ActivationId,
						Damage = 12,
						Distance = kDist,
						Duration = kDur,
						BoxSize = Vector3.new(3.8, 3.8, 4.4),
						DebugColor = Color3.fromRGB(255, 220, 120),
						StunDuration = 0.65,
						PushHoriz = 26,
						PushUp = 8,
						EndEvent = "FuumaKunaiEnd",
						HeavyHit = false,
						BreakTier = "None",
						PierceDestructible = false,
					}, vfxRemote)

					task.delay(kRec, function()
						ctx.CleanupCast(player, character, cast)
					end)
				end)
				return
			end
		end

		-- RESULTADO 3: Errou longe / bateu em parede -> apenas destransforma e desaparece clone
		untransformNaruto(true)
		if launchRoot.Parent and cast.IsAirborne then
			ctx.ReattachAirHold(character, launchRoot, cast)
		end
		if hitWall then
			vfxRemote:FireAllClients("CloneSmoke", { Position = launchRoot.Position, Scale = 1.25 })
		end
		task.delay(0.16, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- =========================================================================
-- SKILLSET TRANSFORMADO DA KURAMA (MANTO DE 1 CAUDA)
-- =========================================================================

local function easeOutCubicLocal(t: number): number
	local inv = 1 - math.clamp(t, 0, 1)
	return 1 - inv * inv * inv
end

local function evalCubicBezierPos(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local u = math.clamp(t, 0, 1)
	local inv = 1 - u
	return p0 * (inv * inv * inv)
		+ p1 * (3 * inv * inv * u)
		+ p2 * (3 * inv * u * u)
		+ p3 * (u * u * u)
end

-- [1] Kurama (Transformed): Braço de Chakra Extensível (ou Rasengan à Longa Distância se [3] ativo)
function NarutoSkills.ExecuteKuramaStretchGrab(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	local attHum = character:FindFirstChildOfClass("Humanoid")
	if not root or not attHum then
		return
	end

	local hasRasengan = (character:GetAttribute("RasenganActive") == true)
	local rasCooldown = (character:GetAttribute("RasenganCastCooldown") :: number?) or 11
	local skillId = if hasRasengan then "KuramaStretchRasengan" else "KuramaStretchGrab"

	if hasRasengan then
		character:SetAttribute("RasenganStretchFired", true)
		character:SetAttribute("RasenganActive", nil)
		character:SetAttribute("RasenganCastCooldown", nil)
		vfxRemote:FireAllClients("RasenganExpire", {
			Character = character,
			Shrink = false,
		})
	end

	local windupTime = if hasRasengan then 0.14 else 0.16
	local extendTime = if hasRasengan then 0.22 else 0.24
	local grabHoldTime = if hasRasengan then 0.0 else 0.12
	local retractTime = if hasRasengan then 0.18 else 0.20
	local totalDuration = windupTime + extendTime + grabHoldTime + retractTime + 0.06

	local cast = ctx.BeginCast(player, character, skillId, slotIndex, skill.Cooldown, totalDuration, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)
	if hasRasengan then
		ctx.StartCooldown(player, "Rasengan", 3, rasCooldown, vfxRemote)
	end

	local aimDir = ctx.GetSkillAimDirection(character, cast)
	if aimDir.Magnitude < 0.05 then
		aimDir = root.CFrame.LookVector
	end
	aimDir = aimDir.Unit

	local aimTarget = resolveMouseCloneTarget(ctx, character, root, aimDir, targetHint)
	if aimTarget then
		local tRoot = getRoot(aimTarget)
		if not tRoot or (tRoot.Position - root.Position).Magnitude > 54 then
			aimTarget = nil
		end
	end

	local maxReach = 46
	local startPos = root.Position + root.CFrame.RightVector * 1.15 - Vector3.new(0, 0.25, 0)
	local initialEndPos = startPos + aimDir * maxReach
	if aimTarget then
		local tRoot = getRoot(aimTarget)
		if tRoot then
			local toT = tRoot.Position - startPos
			local dist = math.clamp(toT.Magnitude + 1.5, 10, maxReach)
			aimDir = toT.Unit
			initialEndPos = startPos + aimDir * dist
		end
	end

	local faceDir = if cast.IsAirborne then aimDir else safeFlatDir(aimDir)
	root.CFrame = ctx.SafeLookAt(root.Position, faceDir)
	local originCF = root.CFrame

	local holdBV: BodyVelocity? = nil
	if not cast.IsAirborne then
		root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
		local bv = Instance.new("BodyVelocity")
		bv.Name = "KuramaStretchAnchor"
		bv.Velocity = Vector3.zero
		bv.MaxForce = Vector3.new(1e5, 0, 1e5)
		bv.Parent = root
		Debris:AddItem(bv, totalDuration + 0.1)
		holdBV = bv
	end

	local sideRight = originCF.RightVector
	local sideSign = if hasRasengan then 1 else -1
	local reachVec = initialEndPos - startPos
	local curveAmp = math.clamp(reachVec.Magnitude * 0.16, 2.5, 6.2)
	local ctrl1 = startPos + reachVec * 0.34 + sideRight * (curveAmp * sideSign) + Vector3.new(0, 1.8, 0)
	local ctrl2 = startPos + reachVec * 0.72 - sideRight * (curveAmp * 0.65 * sideSign) + Vector3.new(0, 0.8, 0)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = skillId,
		Duration = totalDuration,
		Windup = windupTime,
		ExtendDur = extendTime,
		RetractDur = retractTime,
		HasRasengan = hasRasengan,
	})
	vfxRemote:FireAllClients("KuramaWhipStretch", {
		Character = character,
		StartPos = startPos,
		EndPos = initialEndPos,
		Ctrl1 = ctrl1,
		Ctrl2 = ctrl2,
		Target = aimTarget,
		Windup = windupTime,
		ExtendDur = extendTime,
		RetractDur = retractTime,
		HasRasengan = hasRasengan,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) or not root.Parent then
			if holdBV and holdBV.Parent then
				holdBV:Destroy()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		local hitTarget: Model? = nil
		local prevTip = root.Position + aimDir * 0.5
		local elapsed = 0
		local debugColor = if hasRasengan then Color3.fromRGB(115, 138, 255) else Color3.fromRGB(255, 55, 35)

		while elapsed < extendTime do
			local dt = RunService.Heartbeat:Wait()
			elapsed += dt
			if not ctx.IsCastAlive(player, character, cast) or not root.Parent then
				break
			end

			local curEnd = initialEndPos
			if aimTarget and aimTarget.Parent then
				local tHum = aimTarget:FindFirstChildOfClass("Humanoid")
				local tRoot = getRoot(aimTarget)
				if tHum and tHum.Health > 0 and tRoot then
					local toT = tRoot.Position - startPos
					if toT.Magnitude <= (maxReach + 4) then
						curEnd = tRoot.Position
					end
				end
			end

			local alpha = easeOutCubicLocal(elapsed / math.max(0.05, extendTime))
			local tipPos = evalCubicBezierPos(startPos, ctrl1, ctrl2, curEnd, alpha)
			local segVec = tipPos - prevTip
			local segDir = if segVec.Magnitude > 0.05 then segVec.Unit else aimDir
			local midPos = prevTip:Lerp(tipPos, 0.5)
			local sweepLen = math.max(6.4, segVec.Magnitude + 4.4)
			local sweepCF = ctx.SafeLookAt(midPos, segDir)
			local sweepSize = Vector3.new(6.2, 5.8, sweepLen)
			ctx.HitboxDebugger.EmitBox(vfxRemote, sweepCF, sweepSize, debugColor, 0.14)
			local rawHits = ctx.CollectModelsInOrientedBox(character, sweepCF, sweepSize)
			local sweepBox = ctx.CombatUtils.SortAndFilterDefenseBarriers(midPos, rawHits)
			for _, candidate in sweepBox do
				local cHum = candidate:FindFirstChildOfClass("Humanoid")
				if cHum and cHum.Health > 0 then
					hitTarget = candidate
					break
				end
			end
			if hitTarget then
				break
			end
			prevTip = tipPos
		end

		if hitTarget and hitTarget.Parent and root.Parent then
			local tHum = hitTarget:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(hitTarget)
			if tHum and tHum.Health > 0 and tRoot then
				local strikeDir = safeFlatDir(tRoot.Position - root.Position)
				if hasRasengan then
					ctx.HitboxDebugger.EmitSphere(
						vfxRemote,
						CFrame.new(tRoot.Position),
						Vector3.new(9.5, 9.5, 9.5),
						Color3.fromRGB(115, 138, 255),
						0.28
					)
					vfxRemote:FireAllClients("KuramaWhipHit", {
						Attacker = character,
						Target = hitTarget,
						HitPos = tRoot.Position,
						HasRasengan = true,
					})
					applyRasenganTargetImpact(
						ctx,
						character,
						cast.ActivationId,
						34,
						true,
						root,
						hitTarget,
						strikeDir,
						vfxRemote
					)
				else
					local isDefClone = ctx.CombatUtils.GetDefenseCloneOwner(hitTarget) ~= nil
					local blocked = (not isDefClone) and ctx.CombatUtils.IsBlockingAttack(originCF, hitTarget, tRoot)
					if isDefClone then
						ctx.CombatUtils.NotifyDefenseCloneHit(hitTarget, 0.20)
						tHum:TakeDamage(skill.Damage)
						vfxRemote:FireAllClients("KuramaWhipHit", {
							Attacker = character,
							Target = hitTarget,
							HitPos = tRoot.Position,
							HasRasengan = false,
						})
					elseif blocked then
						local bDmg = ctx.CombatUtils.ApplyBlockedDamage(tHum, skill.Damage, false)
						ctx.ApplyPush(tRoot, strikeDir, 16, 0, 0.12)
						vfxRemote:FireAllClients("BlockedHit", {
							Attacker = character,
							Target = hitTarget,
							Damage = bDmg,
							Style = "Slash",
						})
					else
						vfxRemote:FireAllClients("KuramaWhipHit", {
							Attacker = character,
							Target = hitTarget,
							HitPos = tRoot.Position,
							HasRasengan = false,
						})
						hitTarget:SetAttribute("GrabLocked", true)
						ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 0.55)
						tRoot.AssemblyLinearVelocity = Vector3.zero
						task.wait(grabHoldTime)
						if hitTarget.Parent and tHum.Health > 0 and tRoot.Parent then
							tHum:TakeDamage(skill.Damage)
							ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "KuramaStretchGrab", cast.ActivationId)
							vfxRemote:FireAllClients("SkillHit", {
								Attacker = character,
								Target = hitTarget,
								SkillId = "KuramaStretchGrab",
								Damage = skill.Damage,
								Heavy = true,
							})
							hitTarget:SetAttribute("GrabLocked", nil)
							local throwDir = (strikeDir * 0.92 + Vector3.new(0, -0.38, 0)).Unit
							ctx.CombatUtils.ApplyKnockback(tRoot, throwDir, 76, 16, 0.24, {
								Ragdoll = true,
								AllowGroundImpact = true,
								MonitorSurfaceImpact = true,
								Attacker = character,
								BonusImpactDamage = 6,
								VfxRemote = vfxRemote,
							})
						else
							hitTarget:SetAttribute("GrabLocked", nil)
						end
					end
				end
			end
		end

		task.wait(retractTime)
		if holdBV and holdBV.Parent then
			holdBV:Destroy()
		end
		ctx.CleanupCast(player, character, cast)
	end)
end

-- [2] Kurama (Transformed): Agarrão Subterrâneo da Kurama
function NarutoSkills.ExecuteKuramaUndergroundGrab(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	local attHum = character:FindFirstChildOfClass("Humanoid")
	if not root or not attHum then
		return
	end

	local windupTime = 0.20
	local travelTime = 0.32
	local pullTime = 0.24
	local strikeDelay = 0.22
	local recoveryTime = 0.22
	local totalDuration = windupTime + travelTime + pullTime + strikeDelay + recoveryTime

	local cast = ctx.BeginCast(player, character, "KuramaUndergroundGrab", slotIndex, skill.Cooldown, totalDuration, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	local aimDir = ctx.GetSkillAimDirection(character, cast)
	local flatAim = safeFlatDir(aimDir)
	root.CFrame = ctx.SafeLookAt(root.Position, flatAim)
	local originCF = root.CFrame

	local holdBV: BodyVelocity? = nil
	if not cast.IsAirborne then
		root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
		local bv = Instance.new("BodyVelocity")
		bv.Name = "KuramaGroundPlungeAnchor"
		bv.Velocity = Vector3.zero
		bv.MaxForce = Vector3.new(1e5, 0, 1e5)
		bv.Parent = root
		Debris:AddItem(bv, totalDuration + 0.1)
		holdBV = bv
	end

	local lockedTarget = resolveMouseCloneTarget(ctx, character, root, flatAim, targetHint)
	if lockedTarget then
		local tRoot = getRoot(lockedTarget)
		if not tRoot or (tRoot.Position - root.Position).Magnitude > 50 then
			lockedTarget = nil
		end
	end

	local rayExclude: { Instance } = { character }
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(rayExclude, child)
		elseif child.Name == "AnimeVFX" or child.Name == "AnimeVFXFolder" or child.Name == "HitboxDebug" then
			table.insert(rayExclude, child)
		end
	end
	local floorRayParams = RaycastParams.new()
	floorRayParams.FilterType = Enum.RaycastFilterType.Exclude
	floorRayParams.FilterDescendantsInstances = rayExclude
	floorRayParams.RespectCanCollide = true

	local function snapGround(pos: Vector3): Vector3
		local hit = Workspace:Raycast(pos + Vector3.new(0, 10, 0), Vector3.new(0, -45, 0), floorRayParams)
		if hit then
			return hit.Position
		end
		return Vector3.new(pos.X, root.Position.Y - 3.0, pos.Z)
	end

	local plungePos = snapGround(originCF.Position + flatAim * 2.4)
	local defaultEnd = snapGround(originCF.Position + flatAim * 36)
	if lockedTarget then
		local tRoot = getRoot(lockedTarget)
		if tRoot then
			defaultEnd = snapGround(tRoot.Position)
		end
	end

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "KuramaUndergroundGrab",
		Duration = totalDuration,
		Windup = windupTime,
		TravelDur = travelTime,
	})
	vfxRemote:FireAllClients("KuramaUndergroundStart", {
		Character = character,
		StartPos = plungePos,
		EndPos = defaultEnd,
		Target = lockedTarget,
		Windup = windupTime,
		TravelDur = travelTime,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) or not root.Parent then
			if holdBV and holdBV.Parent then
				holdBV:Destroy()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		local travelElapsed = 0
		local lastDebugStep = -1
		while travelElapsed < travelTime do
			local dt = RunService.Heartbeat:Wait()
			travelElapsed += dt
			if not ctx.IsCastAlive(player, character, cast) or not root.Parent then
				if holdBV and holdBV.Parent then
					holdBV:Destroy()
				end
				ctx.CleanupCast(player, character, cast)
				return
			end
			local frac = math.clamp(travelElapsed / math.max(0.05, travelTime), 0, 1)
			local stepIdx = math.floor(frac * 4)
			if stepIdx > lastDebugStep then
				lastDebugStep = stepIdx
				local curTargetPos = defaultEnd
				if lockedTarget and lockedTarget.Parent then
					local lHum = lockedTarget:FindFirstChildOfClass("Humanoid")
					local lRoot = getRoot(lockedTarget)
					if lHum and lHum.Health > 0 and lRoot and (lRoot.Position - root.Position).Magnitude <= 52 then
						curTargetPos = snapGround(lRoot.Position)
					end
				end
				local pathPos = plungePos:Lerp(curTargetPos, easeOutCubicLocal(frac))
				ctx.HitboxDebugger.EmitBox(
					vfxRemote,
					CFrame.new(pathPos + Vector3.new(0, 1.0, 0)),
					Vector3.new(5.2, 2.2, 5.2),
					Color3.fromRGB(255, 115, 35),
					0.14
				)
			end
		end

		local burstPos = defaultEnd
		if lockedTarget and lockedTarget.Parent then
			local tHum = lockedTarget:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(lockedTarget)
			if tHum and tHum.Health > 0 and tRoot and (tRoot.Position - root.Position).Magnitude <= 52 then
				burstPos = snapGround(tRoot.Position)
			end
		end

		local burstCF = CFrame.new(burstPos + Vector3.new(0, 4.0, 0))
		local burstSize = Vector3.new(12.0, 10.5, 12.0)
		ctx.HitboxDebugger.EmitBox(vfxRemote, burstCF, burstSize, Color3.fromRGB(255, 65, 30), 0.34)
		local rawModels = ctx.CollectModelsInOrientedBox(character, burstCF, burstSize)
		local models = ctx.CombatUtils.SortAndFilterDefenseBarriers(burstPos, rawModels)
		local hitTarget: Model? = nil
		local bestDist = math.huge
		for _, candidate in models do
			local cHum = candidate:FindFirstChildOfClass("Humanoid")
			local cRoot = getRoot(candidate)
			if cHum and cHum.Health > 0 and cRoot then
				local d = (cRoot.Position - burstPos).Magnitude
				if d < bestDist then
					bestDist = d
					hitTarget = candidate
				end
			end
		end

		if not hitTarget or not hitTarget.Parent then
			vfxRemote:FireAllClients("KuramaUndergroundGrabHit", {
				Character = character,
				Target = nil,
				BurstPos = burstPos,
				PullDur = pullTime,
				StrikeDelay = strikeDelay,
			})
			task.wait(0.28)
			if holdBV and holdBV.Parent then
				holdBV:Destroy()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		local tHum = hitTarget:FindFirstChildOfClass("Humanoid")
		local tRoot = getRoot(hitTarget)
		if not tHum or tHum.Health <= 0 or not tRoot then
			if holdBV and holdBV.Parent then
				holdBV:Destroy()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		local isDefClone = ctx.CombatUtils.GetDefenseCloneOwner(hitTarget) ~= nil
		local blocked = (not isDefClone) and ctx.CombatUtils.IsBlockingAttack(originCF, hitTarget, tRoot)

		if isDefClone then
			ctx.CombatUtils.NotifyDefenseCloneHit(hitTarget, 0.20)
			tHum:TakeDamage(skill.Damage)
			vfxRemote:FireAllClients("KuramaUndergroundGrabHit", {
				Character = character,
				Target = hitTarget,
				BurstPos = burstPos,
				PullDur = pullTime,
				StrikeDelay = strikeDelay,
			})
			task.wait(0.28)
			if holdBV and holdBV.Parent then
				holdBV:Destroy()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		if blocked then
			local bDmg = ctx.CombatUtils.ApplyBlockedDamage(tHum, skill.Damage, true)
			tRoot.AssemblyLinearVelocity = Vector3.zero
			ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.35)
			ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "KuramaUndergroundGrab", cast.ActivationId)
			vfxRemote:FireAllClients("KuramaUndergroundGrabHit", {
				Character = character,
				Target = nil,
				BurstPos = burstPos,
				PullDur = pullTime,
				StrikeDelay = strikeDelay,
			})
			vfxRemote:FireAllClients("GuardBreak", {
				Attacker = character,
				Target = hitTarget,
				Damage = bDmg,
				Duration = 1.35,
			})
			task.wait(0.26)
			if holdBV and holdBV.Parent then
				holdBV:Destroy()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		-- Erupção da garra + imobilização + puxão aéreo até a frente do Naruto + golpe brutal!
		local eruptDmg = 10
		local finishDmg = math.max(1, (skill.Damage or 28) - eruptDmg)
		tHum:TakeDamage(eruptDmg)
		ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "KuramaUndergroundGrab", cast.ActivationId)

		vfxRemote:FireAllClients("SkillHit", {
			Attacker = character,
			Target = hitTarget,
			SkillId = "KuramaUndergroundGrab",
			Damage = eruptDmg,
			Heavy = false,
		})
		vfxRemote:FireAllClients("KuramaUndergroundGrabHit", {
			Character = character,
			Target = hitTarget,
			BurstPos = burstPos,
			PullDur = pullTime,
			StrikeDelay = strikeDelay,
		})

		if tHum.Health <= 0 then
			ctx.ApplyPush(tRoot, flatAim, 24, 18, 0.16)
			task.wait(0.26)
			if holdBV and holdBV.Parent then
				holdBV:Destroy()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		local prevTgtAR = tHum.AutoRotate
		tHum.AutoRotate = false
		hitTarget:SetAttribute("GrabLocked", true)
		hitTarget:SetAttribute("CustomKnockbackAnim", true)
		local prevAnchored = tRoot.Anchored
		tRoot.Anchored = true
		tRoot.AssemblyLinearVelocity = Vector3.zero
		ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, pullTime + strikeDelay + 0.85)

		local pullStartPos = tRoot.Position
		local destCF = root.CFrame * CFrame.new(0, 0.3, -4.3) * CFrame.Angles(0, math.pi, 0)
		local elapsed = 0
		while elapsed < pullTime do
			local dt = RunService.Heartbeat:Wait()
			elapsed += dt
			if not character.Parent or not hitTarget.Parent or not tRoot.Parent or attHum.Health <= 0 or tHum.Health <= 0 then
				break
			end
			local t = easeOutCubicLocal(elapsed / math.max(0.05, pullTime))
			local arcY = math.sin(t * math.pi) * 5.2
			local curPos = pullStartPos:Lerp(destCF.Position, t) + Vector3.new(0, arcY, 0)
			tRoot.CFrame = CFrame.lookAt(curPos, curPos - safeFlatDir(destCF.Position - root.Position))
		end

		if hitTarget.Parent and tRoot.Parent and tHum.Health > 0 and character.Parent and attHum.Health > 0 then
			tRoot.CFrame = root.CFrame * CFrame.new(0, 0.3, -4.3) * CFrame.Angles(0, math.pi, 0)
			task.wait(strikeDelay * 0.45)
			if hitTarget.Parent and tRoot.Parent and tHum.Health > 0 and root.Parent then
				local punchCF = ctx.SafeLookAt(root.Position, flatAim) * CFrame.new(0, 0.2, -3.4)
				ctx.HitboxDebugger.EmitBox(vfxRemote, punchCF, Vector3.new(5.8, 5.4, 6.2), Color3.fromRGB(255, 40, 35), 0.24)
				tHum:TakeDamage(finishDmg)
				ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "KuramaUndergroundGrab", cast.ActivationId)
				vfxRemote:FireAllClients("SkillHit", {
					Attacker = character,
					Target = hitTarget,
					SkillId = "KuramaUndergroundGrab",
					Damage = finishDmg,
					Heavy = true,
				})
				vfxRemote:FireAllClients("KuramaUndergroundBurst", {
					Position = tRoot.Position,
					Direction = flatAim,
				})
			end
		end

		if tRoot.Parent then
			tRoot.Anchored = prevAnchored
		end
		if tHum.Parent then
			tHum.AutoRotate = prevTgtAR
		end
		if hitTarget.Parent then
			hitTarget:SetAttribute("GrabLocked", nil)
			hitTarget:SetAttribute("CustomKnockbackAnim", nil)
			if tRoot.Parent and tHum.Health > 0 then
				ctx.CombatUtils.RestoreUprightRoot(hitTarget)
				ctx.CombatUtils.ApplyKnockback(tRoot, flatAim, 74, 20, 0.24, {
					Ragdoll = true,
					AllowGroundImpact = true,
					MonitorSurfaceImpact = true,
					Attacker = character,
					BonusImpactDamage = 6,
					VfxRemote = vfxRemote,
				})
			end
		end

		task.wait(recoveryTime)
		if holdBV and holdBV.Parent then
			holdBV:Destroy()
		end
		ctx.CleanupCast(player, character, cast)
	end)
end

-- [4] Kurama (Transformed): Investida Feral da Kurama (Dash inclinado + Esquerda Abdômen + Direita Peito + Joelhada Esquerda Ascendente)
function NarutoSkills.ExecuteKuramaRushCombo(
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

	local windupTime = 0.16
	local burstTime = 0.14
	local dashTime = 0.44
	local recoveryTime = 0.16
	local maxApproachDuration = windupTime + dashTime + recoveryTime + 0.20

	local cast = ctx.BeginCast(player, character, "KuramaRushCombo", slotIndex, skill.Cooldown, maxApproachDuration, initialAimDir, true)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "KuramaRushCombo",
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
			SkillId = "KuramaRushCombo",
			DashSpeed = 68,
			DashTime = dashTime,
			InitialBurstSpeed = 88,
			InitialBurstTime = burstTime,
			Width = 5.6,
			Height = 6.2,
			BackPad = 1.6,
			EndPad = ctx.Constants.Combat.M1HitboxSize.Z + 1.0,
			DebugColor = Color3.fromRGB(255, 52, 24),
			BVName = "KuramaRushApproachDash",
			StopOnHit = true,
			DashStartData = {
				BurstTime = burstTime,
				RunSpeed = 68,
			},
			OnFinish = function(hitTarget, approachOrigin, dashDir, _finalRoot)
				if not hitTarget then
					vfxRemote:FireAllClients("SkillStop", {
						Character = character,
						SkillId = "KuramaRushCombo",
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
					ctx.ApplyPush(targetRoot, safeFlatDir(dashDir), 22, 0, 0.14)
					vfxRemote:FireAllClients("BlockedHit", {
						Attacker = character,
						Target = hitTarget,
						Damage = bDmg,
						Style = "Punch",
					})
					vfxRemote:FireAllClients("SkillStop", {
						Character = character,
						SkillId = "KuramaRushCombo",
						Recovery = recoveryTime,
					})
					ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
					task.delay(recoveryTime, function()
						ctx.CleanupCast(player, character, cast)
					end)
					return
				end

				character:SetAttribute("GrabLocked", true)
				hitTarget:SetAttribute("GrabLocked", true)

				local flatFwd = safeFlatDir(dashDir)
				local originCF = CFrame.lookAt(currentRoot.Position, currentRoot.Position + flatFwd)
				local victimStartCF = targetRoot.CFrame
				local F = ctx.GrabPaths.KuramaRushFractions
				local totalDur = ctx.GrabPaths.KuramaRushTotalDuration
				local finisherTime = ctx.GrabPaths.KuramaRushFinisherTime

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

				ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, totalDur + 0.12)
				ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, finisherTime + 1.05)

				vfxRemote:FireAllClients("GrabCutscene", {
					Attacker = character,
					Target = hitTarget,
					SkillId = "KuramaRushCombo",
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
					if currentRoot.Parent then
						currentRoot.Anchored = false
						currentRoot.AssemblyLinearVelocity = Vector3.zero
					end
					if character.Parent then
						ctx.CombatUtils.RestoreUprightRoot(character)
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
					if hitTarget and hitTarget.Parent then
						ctx.CombatUtils.RestoreUprightRoot(hitTarget)
					end
				end

				local grabStart = os.clock()
				local hitMask = { false, false, false }
				local beats = {
					{ T = totalDur * F.Punch1, Dmg = 8, Heavy = false },
					{ T = totalDur * F.Punch2, Dmg = 9, Heavy = false },
					{ T = finisherTime, Dmg = math.max(1, (skill.Damage or 32) - 17), Heavy = true },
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
						currentRoot.CFrame = ctx.GrabPaths.GetKuramaRushAttackerCFrame(originCF, elapsed, totalDur)
						currentRoot.AssemblyLinearVelocity = Vector3.zero
					end

					for i, entry in beats do
						if not hitMask[i] and elapsed >= entry.T then
							hitMask[i] = true
							if targetHumanoid.Parent and targetHumanoid.Health > 0 then
								if not entry.Heavy and targetHumanoid.Health > 1 then
									targetHumanoid:TakeDamage(math.min(entry.Dmg, targetHumanoid.Health - 1))
									ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "KuramaRushCombo", cast.ActivationId)
								elseif entry.Heavy then
									targetHumanoid:TakeDamage(entry.Dmg)
									ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "KuramaRushCombo", cast.ActivationId)
								end
							end
							vfxRemote:FireAllClients("SkillHit", {
								Attacker = character,
								Target = hitTarget,
								SkillId = "KuramaRushCombo",
								Damage = entry.Dmg,
								Heavy = entry.Heavy,
							})
						end
					end

					if not victimReleased and elapsed < finisherTime and targetRoot.Parent then
						targetRoot.CFrame = ctx.GrabPaths.GetKuramaRushVictimCFrame(originCF, elapsed, victimStartCF, totalDur)
						targetRoot.AssemblyLinearVelocity = Vector3.zero
					elseif not victimReleased then
						victimReleased = true
						unlockTgt()
						if targetRoot.Parent then
							vfxRemote:FireAllClients("KuramaKneeBounce", {
								Target = hitTarget,
								Direction = flatFwd,
								Duration = 1.65,
							})
							ctx.CombatUtils.ApplyKnockback(targetRoot, flatFwd, 84, 24, 0.24, {
								Ragdoll = true,
								AllowGroundImpact = true,
								MonitorSurfaceImpact = true,
								Attacker = character,
								BonusImpactDamage = 6,
								VfxRemote = vfxRemote,
							})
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

-- [R / Slot 5] Kurama (Transformed): Rugido da Kurama (Treme tela ao redor + Atordoa inimigos próximos)
function NarutoSkills.ExecuteKuramaRoar(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	_initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	local attHum = character:FindFirstChildOfClass("Humanoid")
	if not root or not attHum then
		return
	end

	local windupTime = 0.16
	local totalDuration = 0.62
	local stunRadius = 24
	local shakeRadius = 78

	local cast = ctx.BeginCast(player, character, "KuramaRoar", slotIndex, skill.Cooldown, totalDuration, nil)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	local holdBV: BodyVelocity? = nil
	if not cast.IsAirborne then
		root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
		local bv = Instance.new("BodyVelocity")
		bv.Name = "KuramaRoarAnchor"
		bv.Velocity = Vector3.zero
		bv.MaxForce = Vector3.new(1e5, 0, 1e5)
		bv.Parent = root
		Debris:AddItem(bv, totalDuration + 0.1)
		holdBV = bv
	end

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "KuramaRoar",
		Duration = totalDuration,
		Windup = windupTime,
	})
	vfxRemote:FireAllClients("KuramaRoarWave", {
		Character = character,
		Origin = root.Position,
		Radius = stunRadius,
		ShakeRadius = shakeRadius,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) or not root.Parent then
			if holdBV and holdBV.Parent then
				holdBV:Destroy()
			end
			ctx.CleanupCast(player, character, cast)
			return
		end

		local centerPos = root.Position
		ctx.HitboxDebugger.EmitSphere(
			vfxRemote,
			CFrame.new(centerPos),
			Vector3.new(stunRadius * 2, stunRadius * 2, stunRadius * 2),
			Color3.fromRGB(255, 42, 35),
			0.36
		)
		for _, child in Workspace:GetChildren() do
			if child:IsA("Model") and child ~= character and ctx.CombatUtils.IsHostileTarget(character, child) then
				local tHum = child:FindFirstChildOfClass("Humanoid")
				local tRoot = getRoot(child)
				if tHum and tHum.Health > 0 and tRoot then
					local delta = tRoot.Position - centerPos
					if delta.Magnitude <= stunRadius then
						local pushDir = safeFlatDir(delta)
						local isDefClone = ctx.CombatUtils.GetDefenseCloneOwner(child) ~= nil
						local blocked = (not isDefClone) and ctx.CombatUtils.IsBlockingAttack(root.CFrame, child, tRoot)
						if isDefClone then
							ctx.CombatUtils.NotifyDefenseCloneHit(child, 0.20)
							tHum:TakeDamage(skill.Damage)
						elseif blocked then
							local bDmg = ctx.CombatUtils.ApplyBlockedDamage(tHum, skill.Damage, false)
							ctx.ApplyPush(tRoot, pushDir, 16, 0, 0.12)
							ctx.ProgressionService.RegisterSkillHit(character, child, "KuramaRoar", cast.ActivationId)
							vfxRemote:FireAllClients("BlockedHit", {
								Attacker = character,
								Target = child,
								Damage = bDmg,
								Style = "Punch",
							})
						else
							tHum:TakeDamage(skill.Damage)
							ctx.StateManager.SetState(child, ctx.Constants.States.Stunned, 1.65)
							ctx.ApplyPush(tRoot, pushDir, 28, 8, 0.16)
							ctx.ProgressionService.RegisterSkillHit(character, child, "KuramaRoar", cast.ActivationId)
							vfxRemote:FireAllClients("SkillHit", {
								Attacker = character,
								Target = child,
								SkillId = "KuramaRoar",
								Damage = skill.Damage,
								Heavy = true,
							})
						end
					end
				end
			end
		end

		task.wait(math.max(0.05, totalDuration - windupTime))
		if holdBV and holdBV.Parent then
			holdBV:Destroy()
		end
		ctx.CleanupCast(player, character, cast)
	end)
end

return NarutoSkills
