--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local StateManager = require(script.Parent:WaitForChild("StateManager"))
local CombatUtils = require(script.Parent:WaitForChild("CombatUtils"))
local RigBuilder = require(script.Parent:WaitForChild("RigBuilder"))
local HitboxDebugger = require(script.Parent:WaitForChild("HitboxDebugger"))

local CombatService = {}

local lastM1Clock: { [Model]: number } = {}
local lastDashClock: { [Model]: number } = {}

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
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
	if not StateManager.CanAct(character) or character:GetAttribute("GrabLocked") then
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

	local attackDuration = if isFinisher then Constants.Combat.M1Endlag else Constants.Combat.M1Cooldown
	StateManager.SetState(character, Constants.States.Attacking, attackDuration)

	-- Jogador avança um pouco; dummy atacante permanece no posto para testes consistentes
	if not isNpc then
		local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flatLook.Magnitude > 0.05 then
			local lunge = Instance.new("BodyVelocity")
			lunge.MaxForce = Vector3.new(3.5e4, 0, 3.5e4)
			lunge.Velocity = flatLook.Unit * (if isFinisher then 22 else 7)
			lunge.Parent = root
			Debris:AddItem(lunge, 0.1)
		end
	end

	vfxRemote:FireAllClients("M1Swing", {
		Attacker = character,
		ComboStep = comboStep,
		Finisher = isFinisher,
	})

	local hitDelay = if isFinisher then 0.28 else 0.10
	task.delay(hitDelay, function()
		if not character.Parent or StateManager.GetState(character) ~= Constants.States.Attacking then
			return
		end
		local currentRoot = getRoot(character)
		if not currentRoot then
			return
		end

		local hits = queryHitbox(character, Constants.Combat.M1HitboxSize, Constants.Combat.M1HitboxOffset, vfxRemote, isFinisher)
		for _, target in hits do
			local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
			local targetRoot = getRoot(target)
			if not targetHumanoid or not targetRoot then
				continue
			end

			local damage = if isFinisher then Constants.Combat.M1FinisherDamage else Constants.Combat.M1Damage
			local knockDir = currentRoot.CFrame.LookVector

			if CombatUtils.IsBlockingAttack(currentRoot, target, targetRoot) then
				local blockedDmg = CombatUtils.ApplyBlockedDamage(targetHumanoid, damage, isFinisher)
				-- Apenas o 5º ataque do M1 quebra defesa (sem repulsão: o inimigo fica parado no lugar)
				if isFinisher then
					targetRoot.AssemblyLinearVelocity = Vector3.zero
					StateManager.SetState(target, Constants.States.Stunned, 1.5)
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

			local stun = if isFinisher then Constants.Combat.M1FinisherStun else Constants.Combat.M1StunDuration
			targetHumanoid:TakeDamage(damage)
			StateManager.SetState(target, Constants.States.Stunned, stun)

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
	end)
end

function CombatService.HandleM1(player: Player, vfxRemote: RemoteEvent)
	local character = player.Character
	if not character then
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
		if not character:GetAttribute("GrabLocked") and StateManager.CanAct(character) then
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
	if not character then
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
		else "TrainingDummy"

	local lookTarget = Vector3.new(position.X, position.Y, position.Z + 10)
	dummy:PivotTo(CFrame.lookAt(position, lookTarget))
	dummy.Parent = Workspace

	local humanoid = dummy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayName = if dummyMode == "Attacking"
			then "Dummy Atacante (M1)"
			elseif dummyMode == "Blocking" then "Dummy Defendendo"
			elseif dummyMode == "Walking" then "Dummy Andando"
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
	end
end

return CombatService
