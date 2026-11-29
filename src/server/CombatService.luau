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

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function isPlayerOrClone(model: Model): boolean
	return Players:GetPlayerFromCharacter(model) ~= nil or model:GetAttribute("IsShadowClone") == true
end

local function applyKnockback(targetRoot: BasePart, direction: Vector3, power: number, upward: number)
	local bodyVelocity = Instance.new("BodyVelocity")
	bodyVelocity.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	bodyVelocity.Velocity = direction * power + Vector3.new(0, upward, 0)
	bodyVelocity.Parent = targetRoot
	Debris:AddItem(bodyVelocity, 0.18)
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

function CombatService.ExecuteM1(character: Model, vfxRemote: RemoteEvent, isNpc: boolean?)
	if not StateManager.CanAct(character) or character:GetAttribute("GrabLocked") or character:GetAttribute("RasenganActive") then
		return
	end

	local root = getRoot(character)
	if not root then
		return
	end

	local now = os.clock()
	local prevM1 = lastM1Clock[character] or 0
	if now - prevM1 < (Constants.Combat.M1Cooldown - 0.03) then
		return
	end

	local combo = (character:GetAttribute("Combo") :: number?) or 0
	if now - prevM1 > Constants.Combat.ComboResetTime then
		combo = 0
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
			end
		end)
	end

	local wasYujiSprinting = not isNpc
		and character:GetAttribute("CharacterId") == "Yuji"
		and character:GetAttribute("YujiSprinting") == true
	if wasYujiSprinting then
		character:SetAttribute("YujiSprinting", false)
	end

	local attackDuration = if isFinisher then Constants.Combat.M1Endlag else Constants.Combat.M1Cooldown
	StateManager.SetState(character, Constants.States.Attacking, attackDuration)

	-- Jogador avança um pouco; na Arrancada do Yuji [4], dá um dash rápido para frente antes do soco
	if not isNpc then
		local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flatLook.Magnitude > 0.05 then
			local lunge = Instance.new("BodyVelocity")
			lunge.MaxForce = Vector3.new(5.5e4, 0, 5.5e4)
			local spd = if wasYujiSprinting then 64 elseif isFinisher then 22 else 7
			lunge.Velocity = flatLook.Unit * spd
			lunge.Parent = root
			Debris:AddItem(lunge, if wasYujiSprinting then 0.16 else 0.1)
		end
	end

	vfxRemote:FireAllClients("M1Swing", {
		Attacker = character,
		ComboStep = comboStep,
		Finisher = isFinisher,
	})
	if wasYujiSprinting then
		vfxRemote:FireAllClients("Dash", {
			Character = character,
			Direction = "Forward",
		})
	end

	local hitDelay = if isFinisher then 0.28 elseif wasYujiSprinting then 0.13 else 0.10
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

		local hits = CombatUtils.SortAndFilterDefenseBarriers(
			currentRoot.Position,
			queryHitbox(character, Constants.Combat.M1HitboxSize, Constants.Combat.M1HitboxOffset, vfxRemote, isFinisher)
		)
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
				-- Apenas o 5º ataque do M1 quebra defesa (sem repulsão: o inimigo fica parado no lugar)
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

			-- M1s do Yuji têm 5% de chance de Fulgor Negro (2x dano), ou 15% quando vindo da Corrida [4]
			local bfTriggered = false
			if isYuji then
				local bfChance = if wasYujiSprinting then 0.15 else 0.05
				if math.random() < bfChance then
					bfTriggered = true
					damage *= 2
				end
			end

			local stun = if isFinisher then Constants.Combat.M1FinisherStun else Constants.Combat.M1StunDuration
			targetHumanoid:TakeDamage(damage)
			StateManager.SetState(target, Constants.States.Stunned, if bfTriggered then math.max(stun, 0.72) else stun, isFinisher)

			if bfTriggered then
				applyKnockback(targetRoot, knockDir, if isFinisher then 68 else 26, if isFinisher then 22 else 8)
				vfxRemote:FireAllClients("BlackFlashHit", {
					Attacker = character,
					Target = target,
					Damage = damage,
					Critical = true,
				})
			else
				if isFinisher then
					applyKnockback(targetRoot, knockDir, 55, 18)
				else
					applyKnockback(targetRoot, knockDir, 5, 0)
				end

				vfxRemote:FireAllClients("M1Hit", {
					Attacker = character,
					Target = target,
					Damage = damage,
					Finisher = isFinisher,
				})
			end
		end
	end)
end

function CombatService.HandleM1(player: Player, vfxRemote: RemoteEvent)
	local character = player.Character
	if not character or character:GetAttribute("RasenganActive") then
		return
	end
	CombatService.ExecuteM1(character, vfxRemote, false)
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
											applyKnockback(tRoot, aimDir, 44, 16)
										end
										if tHum.Parent and tHum.Health > 0 then
											StateManager.SetState(hitTarget, Constants.States.Stunned, 0.95)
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
