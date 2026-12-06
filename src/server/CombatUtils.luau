--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local StateManager = require(script.Parent:WaitForChild("StateManager"))
local RagdollService = require(script.Parent:WaitForChild("RagdollService"))
local DestructionService = require(script.Parent:WaitForChild("DestructionService"))
local WorldCache = require(script.Parent:WaitForChild("WorldCache"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))
local StatusEffectService = require(script.Parent:WaitForChild("StatusEffectService"))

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

type SuperWeaveState = {
	Step: number,
	LastAt: number,
}
local superSpeedWeaveState: { [Model]: SuperWeaveState } = {}
local lastKuramaCloakRepelAt: { [Model]: number } = {}
local airSuspendTokens: { [Model]: number } = {}
local surfaceImpactTokens: { [Model]: number } = {}
local lastPerfectDashTriggerAt: { [Model]: number } = {}
local cachedVfxRemote: RemoteEvent? = nil

export type KnockbackOpts = {
	Ragdoll: boolean?,
	RagdollDuration: number?,
	ForceBreak: boolean?,
	KeepAirSuspend: boolean?,
	PreserveAirOnLight: boolean?,
	MonitorSurfaceImpact: boolean?,
	AllowGroundImpact: boolean?,
	AllowWallImpact: boolean?,
	WaitForDescent: boolean?,
	WallBounce: boolean?,
	PinDuration: number?,
	PeelDuration: number?,
	BonusImpactDamage: number?,
	Attacker: Model?,
	VfxRemote: RemoteEvent?,
}

export type SurfaceImpactOpts = {
	Attacker: Model?,
	AllowGroundImpact: boolean?,
	AllowWallImpact: boolean?,
	WaitForDescent: boolean?,
	WallBounce: boolean?,
	PinDuration: number?,
	PeelDuration: number?,
	BonusImpactDamage: number?,
	VfxRemote: RemoteEvent?,
}

export type SurfacePinOpts = {
	PinDuration: number?,
	PeelDuration: number?,
	BonusImpactDamage: number?,
	SkipImpactVFX: boolean?,
	VfxRemote: RemoteEvent?,
	ImpactDir: Vector3?,
}

local function getVfxRemote(): RemoteEvent?
	if cachedVfxRemote and cachedVfxRemote.Parent then
		return cachedVfxRemote
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local found = remotes:FindFirstChild(Constants.Remotes.CombatVFX)
		if found and found:IsA("RemoteEvent") then
			cachedVfxRemote = found
			return found
		end
	end
	return nil
end

local function buildWorldSurfaceRayParams(extraExclude: { Instance }?): RaycastParams
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = WorldCache.GetExcludedInstances(extraExclude)
	rp.RespectCanCollide = true
	return rp
end

function CombatUtils.HasWorldLineOfSight(fromPos: Vector3, toPos: Vector3, extraExclude: { Instance }?): boolean
	local delta = toPos - fromPos
	if delta.Magnitude < 0.15 then
		return true
	end
	local rp = buildWorldSurfaceRayParams(extraExclude)
	local hit = Workspace:Raycast(fromPos, delta, rp)
	return hit == nil or not hit.Instance.CanCollide
end

local function getCharacterMass(character: Model): number
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and root.AssemblyMass > 0.5 then
		return root.AssemblyMass
	end
	local total = 0
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") and not desc.Massless then
			total += desc.Mass
		end
	end
	return math.max(1, total)
end

-- Remove a suspensão antigravidade do alvo (ex: ao encerrar combo aéreo, sofrer Slam, Ragdoll ou pousar)
function CombatUtils.ClearAirSuspend(character: Model)
	airSuspendTokens[character] = (airSuspendTokens[character] or 0) + 1
	character:SetAttribute("AirSuspended", nil)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local vf = root:FindFirstChild("AirSuspendForce")
		if vf then
			vf:Destroy()
		end
		local att = root:FindFirstChild("AirSuspendAtt")
		if att then
			att:Destroy()
		end
		local damp = root:FindFirstChild("AirVertDamp")
		if damp then
			damp:Destroy()
		end
		local pullVF = root:FindFirstChild("M1PlanePullForce")
		if pullVF then
			pullVF:Destroy()
		end
		local pullAtt = root:FindFirstChild("M1PlanePullAtt")
		if pullAtt then
			pullAtt:Destroy()
		end
	end
end

-- Cancela apenas a velocidade vertical (sem travar X/Z nem congelar o personagem contra forças externas)
function CombatUtils.DampAirVertical(character: Model, onlyDownward: boolean?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local vel = root.AssemblyLinearVelocity
	if onlyDownward and vel.Y >= -1.5 then
		return
	end
	local oldDamp = root:FindFirstChild("AirVertDamp")
	if oldDamp then
		oldDamp:Destroy()
	end
	local bv = Instance.new("BodyVelocity")
	bv.Name = "AirVertDamp"
	bv.MaxForce = Vector3.new(0, 8.5e4, 0)
	bv.Velocity = Vector3.zero
	bv.Parent = root
	Debris:AddItem(bv, 0.06)
end

-- Mantém gravidade ZERO via VectorForce para combos aéreos sem prender X/Y/Z:
-- explosões, projéteis e repulsões externas ainda movimentam o alvo livremente!
function CombatUtils.SetAirSuspend(character: Model, duration: number, cancelFallVelocity: boolean?, startGraceSec: number?)
	if not character.Parent or character:GetAttribute("GrabLocked") == true then
		return
	end
	if StateManager.GetState(character) == Constants.States.Ragdolled then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end

	local token = (airSuspendTokens[character] or 0) + 1
	airSuspendTokens[character] = token
	character:SetAttribute("AirSuspended", true)

	local att = root:FindFirstChild("AirSuspendAtt") :: Attachment?
	if not att or not att:IsA("Attachment") then
		att = Instance.new("Attachment")
		att.Name = "AirSuspendAtt"
		att.Position = Vector3.zero
		att.Parent = root
	end

	local vf = root:FindFirstChild("AirSuspendForce") :: VectorForce?
	if not vf or not vf:IsA("VectorForce") then
		vf = Instance.new("VectorForce")
		vf.Name = "AirSuspendForce"
		vf.Attachment0 = att
		vf.ApplyAtCenterOfMass = true
		vf.RelativeTo = Enum.ActuatorRelativeTo.World
		vf.Parent = root
	end
	vf.Force = Vector3.new(0, getCharacterMass(character) * Workspace.Gravity, 0)

	if cancelFallVelocity then
		CombatUtils.DampAirVertical(character, true)
	end

	local grace = startGraceSec or 0.20
	task.spawn(function()
		local started = os.clock()
		while character.Parent and airSuspendTokens[character] == token do
			local elapsed = os.clock() - started
			if elapsed >= duration then
				break
			end
			local curHum = character:FindFirstChildOfClass("Humanoid")
			local curRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not curHum or curHum.Health <= 0 or not curRoot then
				break
			end
			if character:GetAttribute("GrabLocked") == true or StateManager.GetState(character) == Constants.States.Ragdolled then
				break
			end
			if elapsed >= grace and curHum.FloorMaterial ~= Enum.Material.Air and curRoot.AssemblyLinearVelocity.Y <= 2.5 then
				break
			end
			local curVF = curRoot:FindFirstChild("AirSuspendForce")
			if curVF and curVF:IsA("VectorForce") then
				curVF.Force = Vector3.new(0, getCharacterMass(character) * Workspace.Gravity, 0)
			end
			RunService.Heartbeat:Wait()
		end

		if airSuspendTokens[character] == token then
			CombatUtils.ClearAirSuspend(character)
		end
	end)
end

-- Se o personagem está no ar ao aplicar ou receber golpe não-arremessador, suspende a gravidade sem congelá-lo
function CombatUtils.SuspendInAirIfAirborne(character: Model, duration: number?, cancelFallVelocity: boolean?): boolean
	if not character.Parent or character:GetAttribute("GrabLocked") == true then
		return false
	end
	if StateManager.GetState(character) == Constants.States.Ragdolled then
		return false
	end
	if character:GetAttribute("AirSuspended") == true or StateManager.IsCharacterAirborne(character) then
		CombatUtils.SetAirSuspend(character, duration or 0.92, if cancelFallVelocity == nil then true else cancelFallVelocity, 0.16)
		return true
	end
	return false
end

function CombatUtils.CancelSurfaceMonitor(target: Model)
	surfaceImpactTokens[target] = (surfaceImpactTokens[target] or 0) + 1
	RagdollService.ClearPin(target)
	CombatUtils.ClearAirSuspend(target)
end

-- Endireita o HumanoidRootPart na vertical (pitch = 0, roll = 0), limpa velocidade angular e garante altura segura acima do chão.
function CombatUtils.RestoreUprightRoot(character: Model)
	if not character.Parent then
		return
	end
	if character:GetAttribute("GrabLocked") == true
		or character:GetAttribute("SurfacePinned") == true
		or character:GetAttribute("PhysicsRagdoll") == true
	then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not root or not root.Parent or root.Anchored or not hum or not hum.Parent or hum.Health <= 0 then
		return
	end

	local look = root.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 0.05 then
		local up = root.CFrame.UpVector
		flatLook = Vector3.new(up.X, 0, up.Z)
	end
	local flatDir = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)

	local pos = root.Position
	local rp = buildWorldSurfaceRayParams({ character })
	local floorHit = Workspace:Raycast(pos + Vector3.new(0, 3.5, 0), Vector3.new(0, -9.5, 0), rp)
	if floorHit then
		local minStandY = floorHit.Position.Y + root.Size.Y * 0.5 + hum.HipHeight + 0.08
		if pos.Y < minStandY then
			pos = Vector3.new(pos.X, minStandY, pos.Z)
		end
	end

	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(pos, pos + flatDir)
	hum.PlatformStand = false
	local curState = hum:GetState()
	if curState == Enum.HumanoidStateType.FallingDown
		or curState == Enum.HumanoidStateType.Physics
		or curState == Enum.HumanoidStateType.Ragdoll
	then
		hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

-- Prende imediatamente o alvo na superfície atingida (parede ou chão), gerando cratera e dano bônus
function CombatUtils.PinTargetToSurface(
	attacker: Model?,
	target: Model,
	targetRoot: BasePart,
	hitPos: Vector3,
	hitNormal: Vector3,
	surfColor: Color3?,
	surfMaterial: Enum.Material?,
	opts: SurfacePinOpts?
): CFrame?
	local hum = target:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	if target:GetAttribute("GrabLocked") == true or target:GetAttribute("CustomKnockbackAnim") == true then
		return nil
	end

	surfaceImpactTokens[target] = (surfaceImpactTokens[target] or 0) + 1
	CombatUtils.ClearAirSuspend(target)
	for _, child in targetRoot:GetChildren() do
		if child:IsA("BodyVelocity") then
			child:Destroy()
		end
	end

	local pinDuration = (opts and opts.PinDuration) or 1.60
	local peelDuration = (opts and opts.PeelDuration) or 0.40
	local bonusDamage = if opts and opts.BonusImpactDamage ~= nil then opts.BonusImpactDamage else 0
	local vfxRemote = (opts and opts.VfxRemote) or getVfxRemote()

	StateManager.SetState(target, Constants.States.Ragdolled, pinDuration + peelDuration, true)
	local pinCF = RagdollService.PinToSurface(target, hitPos, hitNormal, pinDuration, peelDuration)
	if bonusDamage > 0 and hum.Health > 0 then
		hum:TakeDamage(bonusDamage)
	end

	local impactDir = (opts and opts.ImpactDir) or -hitNormal
	DestructionService.TriggerImpact({
		Position = hitPos,
		Normal = hitNormal,
		Direction = impactDir,
		Radius = 3.5,
		Power = 62,
		Tier = "Heavy",
		Cause = "SurfacePin",
		Attacker = attacker,
		VfxRemote = vfxRemote,
	})

	if vfxRemote and not (opts and opts.SkipImpactVFX) then
		vfxRemote:FireAllClients("GroundSlamImpact", {
			Position = hitPos,
			Normal = hitNormal,
			SurfaceColor = surfColor or Color3.fromRGB(115, 118, 128),
			SurfaceMaterial = surfMaterial or Enum.Material.Concrete,
			Target = target,
			Attacker = attacker,
			ImpactDir = (opts and opts.ImpactDir) or -hitNormal,
			PinCFrame = pinCF,
			BonusDamage = bonusDamage,
		})
	end
	return pinCF
end

-- Monitora colisões de alta velocidade ou quedas pesadas contra paredes e chão,
-- gerando efeitos de impacto (cratera/rachadura) e prendendo o inimigo na superfície por alguns segundos
function CombatUtils.MonitorSurfaceImpact(
	target: Model,
	targetRoot: BasePart,
	initialDir: Vector3,
	opts: SurfaceImpactOpts?
)
	local token = (surfaceImpactTokens[target] or 0) + 1
	surfaceImpactTokens[target] = token

	local allowWall = if opts and opts.AllowWallImpact ~= nil then opts.AllowWallImpact else true
	local allowGroundExplicit = opts ~= nil and opts.AllowGroundImpact == true
	local strictNoGround = opts ~= nil and opts.AllowGroundImpact == false
	local waitForDescent = opts ~= nil and opts.WaitForDescent == true
	local wallBounce = opts ~= nil and opts.WallBounce == true
	local pinDuration = (opts and opts.PinDuration) or 1.60
	local peelDuration = (opts and opts.PeelDuration) or 0.45
	local bonusDamage = if opts and opts.BonusImpactDamage ~= nil then opts.BonusImpactDamage else 4
	local vfxRemote = (opts and opts.VfxRemote) or getVfxRemote()
	local attacker = if opts then opts.Attacker else nil
	local ex: { Instance } = { target }
	if attacker and attacker.Parent then
		table.insert(ex, attacker)
	end

	task.spawn(function()
		local rp = buildWorldSurfaceRayParams(ex)
		local started = os.clock()
		local prevPos = targetRoot.Position
		local prevVel = targetRoot.AssemblyLinearVelocity

		local function acceptSurfaceHit(hit: RaycastResult?): RaycastResult?
			if not hit or not hit.Instance or not hit.Instance.CanCollide then
				return nil
			end
			if strictNoGround and math.abs(hit.Normal.Y) >= 0.55 then
				return nil
			end
			return hit
		end

		while target.Parent and targetRoot.Parent and surfaceImpactTokens[target] == token do
			local elapsed = os.clock() - started
			if elapsed >= 1.85 then
				break
			end
			local hum = target:FindFirstChildOfClass("Humanoid")
			if not hum or hum.Health <= 0 then
				break
			end
			if target:GetAttribute("GrabLocked") == true or target:GetAttribute("CustomKnockbackAnim") == true then
				break
			end
			if StateManager.GetState(target) ~= Constants.States.Ragdolled then
				break
			end

			local curPos = targetRoot.Position
			local vel = targetRoot.AssemblyLinearVelocity
			local seg = curPos - prevPos

			local res: RaycastResult? = nil
			if seg.Magnitude > 0.05 then
				res = acceptSurfaceHit(Workspace:Raycast(prevPos, seg + seg.Unit * 2.4, rp))
			end
			if not res and vel.Magnitude > 10 then
				res = acceptSurfaceHit(Workspace:Raycast(curPos, vel.Unit * math.clamp(vel.Magnitude * 0.055, 2.6, 6.2), rp))
			end
			if not res and elapsed < 0.24 and initialDir.Magnitude > 0.05 and math.abs(initialDir.Y) < 0.78 then
				res = acceptSurfaceHit(Workspace:Raycast(curPos, initialDir.Unit * 3.2, rp))
			end
			if not res and not strictNoGround and (allowGroundExplicit or vel.Y <= -36) then
				res = acceptSurfaceHit(Workspace:Raycast(curPos, Vector3.new(0, -3.6, 0), rp))
			end

			local chosenHit: RaycastResult? = nil
			if res and elapsed >= 0.02 then
				if math.abs(res.Normal.Y) < 0.55 then
					if allowWall then
						local intoWall = math.max(-vel:Dot(res.Normal), -prevVel:Dot(res.Normal))
						local fastAlongInitial = initialDir.Magnitude > 0.05 and (-initialDir.Unit:Dot(res.Normal) > 0.30) and elapsed < 0.26
						if intoWall >= 11 or vel.Magnitude >= 15 or prevVel.Magnitude >= 16 or fastAlongInitial then
							chosenHit = res
						end
					end
				elseif not strictNoGround then
					local downSpeed = math.max(-vel.Y, -prevVel.Y)
					if allowGroundExplicit then
						if waitForDescent then
							if (elapsed >= 0.18 and downSpeed >= 10) or (elapsed >= 0.24 and hum.FloorMaterial ~= Enum.Material.Air) then
								chosenHit = res
							end
						elseif (elapsed >= 0.04 and downSpeed >= 12) or (hum.FloorMaterial ~= Enum.Material.Air and elapsed >= 0.07) then
							chosenHit = res
						end
					elseif downSpeed >= 40 then
						chosenHit = res
					end
				end
			end

			if chosenHit then
				local isVerticalWall = math.abs(chosenHit.Normal.Y) < 0.55
				if wallBounce and isVerticalWall then
					surfaceImpactTokens[target] = (surfaceImpactTokens[target] or 0) + 1
					CombatUtils.ClearAirSuspend(target)
					for _, child in targetRoot:GetChildren() do
						if child:IsA("BodyVelocity") then
							child:Destroy()
						end
					end

					RagdollService.ClearPin(target)
					StateManager.SetState(target, Constants.States.Stunned, 0.65, true)
					if bonusDamage > 0 and hum.Health > 0 then
						if attacker and attacker.Parent then
							ProgressionService.TagHit(attacker, target, "WallBounce")
						end
						hum:TakeDamage(bonusDamage)
					end

					DestructionService.TriggerImpact({
						Position = chosenHit.Position,
						Normal = chosenHit.Normal,
						Direction = initialDir,
						Radius = 3.2,
						Power = 42,
						Tier = "Light",
						Cause = "WallBounce",
						Attacker = attacker,
						VfxRemote = vfxRemote,
					})

					if vfxRemote then
						vfxRemote:FireAllClients("GroundSlamImpact", {
							Position = chosenHit.Position,
							Normal = chosenHit.Normal,
							SurfaceColor = chosenHit.Instance.Color,
							SurfaceMaterial = chosenHit.Instance.Material,
							Target = target,
							Attacker = attacker,
							ImpactDir = initialDir,
							PinCFrame = nil,
							BonusDamage = bonusDamage,
							WallBounce = true,
						})
					end

					local wallNorm = chosenHit.Normal
					local flatNorm = Vector3.new(wallNorm.X, 0, wallNorm.Z)
					local bounceDir = if flatNorm.Magnitude > 0.05
						then flatNorm.Unit
						else Vector3.new(-initialDir.X, 0, -initialDir.Z).Unit
					local bounceVel = bounceDir * 18 + Vector3.new(0, 14, 0)
					targetRoot.AssemblyLinearVelocity = bounceVel
					local bv = Instance.new("BodyVelocity")
					bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
					bv.Velocity = bounceVel
					bv.Parent = targetRoot
					Debris:AddItem(bv, 0.18)
				else
					CombatUtils.PinTargetToSurface(
						attacker,
						target,
						targetRoot,
						chosenHit.Position,
						chosenHit.Normal,
						chosenHit.Instance.Color,
						chosenHit.Instance.Material,
						{
							PinDuration = pinDuration,
							PeelDuration = peelDuration,
							BonusImpactDamage = bonusDamage,
							VfxRemote = vfxRemote,
							ImpactDir = initialDir,
						}
					)
				end
				break
			end

			prevPos = curPos
			prevVel = vel
			RunService.Heartbeat:Wait()
		end
	end)
end

-- Aplica repulsão centralizada (com Ragdoll automático para golpes/skills com knockback forte e preservação de AirSuspend para hits leves no ar)
function CombatUtils.ApplyKnockback(
	targetRoot: BasePart,
	direction: Vector3,
	power: number,
	upward: number,
	duration: number?,
	opts: KnockbackOpts?
)
	local target = targetRoot.Parent
	local targetModel = if target and target:IsA("Model") then target else nil
	local targetHum = if targetModel then targetModel:FindFirstChildOfClass("Humanoid") else nil

	local shouldRagdoll = false
	if targetModel and targetHum and targetHum.Health > 0 then
		if targetModel:GetAttribute("GrabLocked") ~= true and targetModel:GetAttribute("CustomKnockbackAnim") ~= true then
			if opts and opts.Ragdoll == true then
				shouldRagdoll = true
			elseif opts and opts.Ragdoll == false then
				shouldRagdoll = false
			else
				shouldRagdoll = (power >= 30 or math.abs(upward) >= 12)
			end
		end
	end

	if shouldRagdoll and targetModel then
		RagdollService.ClearPin(targetModel)
		surfaceImpactTokens[targetModel] = (surfaceImpactTokens[targetModel] or 0) + 1
		if not (opts and opts.KeepAirSuspend) then
			CombatUtils.ClearAirSuspend(targetModel)
		end
		local ragdollDur = (opts and opts.RagdollDuration) or math.clamp(1.85 + power / 115, 1.90, 2.85)
		local fb = if opts and opts.ForceBreak ~= nil then opts.ForceBreak else true
		StateManager.SetState(targetModel, Constants.States.Ragdolled, ragdollDur, fb, direction)
	elseif targetModel and (not opts or opts.PreserveAirOnLight ~= false) and not (opts and opts.KeepAirSuspend) then
		if StateManager.GetState(targetModel) ~= Constants.States.Blocking and power < 30 and math.abs(upward) < 12 then
			CombatUtils.SuspendInAirIfAirborne(targetModel, 0.92, true)
		end
	end

	local pushDir = if direction.Magnitude > 0.001 then direction.Unit else Vector3.zero
	if power > 0 or upward ~= 0 then
		local hasVertical = (upward ~= 0) or (math.abs(pushDir.Y) > 0.02)
		local bv = Instance.new("BodyVelocity")
		bv.MaxForce = Vector3.new(1e5, if hasVertical then 1e5 else 0, 1e5)
		bv.Velocity = pushDir * power + Vector3.new(0, upward, 0)
		bv.Parent = targetRoot
		Debris:AddItem(bv, duration or 0.16)
	end

	if shouldRagdoll and targetModel and (not opts or opts.MonitorSurfaceImpact ~= false) then
		local isDownwardLaunch = (upward <= -10) or (pushDir.Magnitude > 0.05 and pushDir.Y <= -0.35)
		local launchVector = pushDir * power + Vector3.new(0, upward, 0)
		local launchDir = if launchVector.Magnitude > 0.05 then launchVector.Unit else Vector3.new(0, -1, 0)
		CombatUtils.MonitorSurfaceImpact(targetModel, targetRoot, launchDir, {
			Attacker = opts and opts.Attacker,
			AllowGroundImpact = if opts and opts.AllowGroundImpact ~= nil then opts.AllowGroundImpact else isDownwardLaunch,
			AllowWallImpact = if opts and opts.AllowWallImpact ~= nil then opts.AllowWallImpact else true,
			WaitForDescent = opts and opts.WaitForDescent,
			WallBounce = opts and opts.WallBounce,
			PinDuration = opts and opts.PinDuration,
			PeelDuration = opts and opts.PeelDuration,
			BonusImpactDamage = opts and opts.BonusImpactDamage,
			VfxRemote = opts and opts.VfxRemote,
		})
	end
end

-- Derruba/crava o alvo diretamente no chão abaixo da sua posição (ou lança reto para baixo se estiver alto no ar)
function CombatUtils.SlamAndPinTarget(
	attacker: Model?,
	target: Model,
	targetRoot: BasePart,
	vfxRemote: RemoteEvent?,
	opts: SurfacePinOpts?
)
	local ex: { Instance } = { target }
	if attacker and attacker.Parent then
		table.insert(ex, attacker)
	end
	local rp = buildWorldSurfaceRayParams(ex)
	local floorHit = Workspace:Raycast(targetRoot.Position + Vector3.new(0, 4.0, 0), Vector3.new(0, -12.0, 0), rp)
	if floorHit and floorHit.Instance and floorHit.Instance.CanCollide then
		CombatUtils.PinTargetToSurface(
			attacker,
			target,
			targetRoot,
			floorHit.Position,
			floorHit.Normal,
			floorHit.Instance.Color,
			floorHit.Instance.Material,
			{
				PinDuration = opts and opts.PinDuration,
				PeelDuration = opts and opts.PeelDuration,
				BonusImpactDamage = opts and opts.BonusImpactDamage,
				SkipImpactVFX = opts and opts.SkipImpactVFX,
				VfxRemote = vfxRemote,
				ImpactDir = Vector3.new(0, -1, 0),
			}
		)
		return
	end

	targetRoot.AssemblyLinearVelocity = Vector3.zero
	CombatUtils.ApplyKnockback(targetRoot, Vector3.new(0, -1, 0), 0, -78, 0.22, {
		Ragdoll = true,
		RagdollDuration = 2.10,
		ForceBreak = true,
		AllowGroundImpact = true,
		AllowWallImpact = true,
		PinDuration = (opts and opts.PinDuration) or 1.60,
		PeelDuration = (opts and opts.PeelDuration) or 0.40,
		BonusImpactDamage = if opts and opts.BonusImpactDamage ~= nil then opts.BonusImpactDamage else 0,
		Attacker = attacker,
		VfxRemote = vfxRemote,
	})
end

function CombatUtils.GetDamageMultiplier(attacker: Model?, target: Model?, isSlash: boolean?): number
	if not attacker then
		return 1
	end
	local baseMult = 1
	local mult = attacker:GetAttribute("DamageMultiplier")
	if typeof(mult) == "number" and mult > 0 then
		baseMult = mult
	end
	if attacker:GetAttribute("Awakened") == true and attacker:GetAttribute("GokuKaioken") ~= true then
		baseMult *= Constants.Awakening.DamageMultiplier
	end
	-- Passiva Asta: cortes causam +15% de dano contra alvos em modo Awakened
	if target and attacker:GetAttribute("CharacterId") == "Asta" and target:GetAttribute("Awakened") == true and isSlash ~= false then
		baseMult *= 1.15
	end
	return baseMult
end

function CombatUtils.IsPerfectBlock(targetCharacter: Model, attackKind: ("M1" | "Skill" | "Projectile")?): boolean
	-- Por padrão, Parry funciona SOMENTE em M1; skills e projéteis exigem característica específica do personagem
	if attackKind == "Skill" and targetCharacter:GetAttribute("CanParrySkills") ~= true then
		return false
	elseif attackKind == "Projectile" and targetCharacter:GetAttribute("CanParryProjectiles") ~= true then
		return false
	end
	local started = targetCharacter:GetAttribute("BlockStartedAt")
	if typeof(started) ~= "number" then
		return false
	end
	local now = os.clock()
	local defenderPlr = Players:GetPlayerFromCharacter(targetCharacter)
	local noCD = defenderPlr ~= nil and defenderPlr:GetAttribute("NoCooldowns") == true
	if not noCD then
		local readyAt = targetCharacter:GetAttribute("ParryReadyAt")
		if typeof(readyAt) == "number" and now < readyAt then
			return false
		end
	end
	return (now - started) <= Constants.Combat.PerfectBlockWindow
end

-- Executa Parry bem-sucedido: aplica cooldown de 10s no defensor e stuna o atacante no lugar
-- com a mesma duração de stun do combo completo de M1, sem arremessá-lo para trás.
function CombatUtils.TriggerPerfectBlock(
	defender: Model,
	attacker: Model?,
	impactPos: Vector3,
	vfxRemote: RemoteEvent
)
	local now = os.clock()
	defender:SetAttribute("BlockStartedAt", 0)
	defender:SetAttribute("ParryCounterUntil", now + 1.15)
	local defenderPlr = Players:GetPlayerFromCharacter(defender)
	local noCD = defenderPlr ~= nil and defenderPlr:GetAttribute("NoCooldowns") == true
	if not noCD then
		defender:SetAttribute("ParryReadyAt", now + Constants.Combat.PerfectBlockCooldown)
	end

	if attacker and attacker.Parent then
		local attHum = attacker:FindFirstChildOfClass("Humanoid")
		local attRoot = attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
		if attHum and attHum.Health > 0 then
			StateManager.SetState(attacker, Constants.States.Stunned, Constants.Combat.PerfectBlockStun, true)
			if attRoot then
				for _, child in attRoot:GetChildren() do
					if child:IsA("BodyVelocity") then
						child:Destroy()
					end
				end
				local vel = attRoot.AssemblyLinearVelocity
				attRoot.AssemblyLinearVelocity = Vector3.new(0, math.min(vel.Y, 0), 0)
			end
		end
	end

	ProgressionService.AddAwakening(defender, Constants.Awakening.GainOnParry)
	ProgressionService.RecordQuestAction(defender, "ParryOrBreak", 1)
	vfxRemote:FireAllClients("PerfectBlock", {
		Attacker = attacker,
		Target = defender,
		Position = impactPos,
		Cooldown = Constants.Combat.PerfectBlockCooldown,
	})
end

local SUPER_WEAVE_STYLES = {
	"LeanBack",
	"RapidPivot",
	"FlankSlip",
	"DuckSlide",
	"FluidExit",
}

local SUPER_WEAVE_DURATIONS: { [string]: number } = {
	LeanBack = 0.24,
	RapidPivot = 0.28,
	FlankSlip = 0.26,
	DuckSlide = 0.28,
	FluidExit = 0.28,
}

local function tryApplyCloseWeaveGlide(
	character: Model,
	root: BasePart,
	flatToAttacker: Vector3,
	sideSign: number,
	dodgeStyle: string
)
	if root.Anchored or character:GetAttribute("GrabLocked") == true then
		return
	end
	if StateManager.GetState(character) ~= Constants.States.Idle then
		return
	end

	local fwd = if flatToAttacker.Magnitude > 0.05 then flatToAttacker.Unit else root.CFrame.LookVector
	local rightVec = Vector3.new(-fwd.Z, 0, fwd.X)

	local function buildSlipDir(sSign: number): Vector3
		if dodgeStyle == "FlankSlip" then
			return (rightVec * (sSign * 0.78) + fwd * 0.62).Unit
		elseif dodgeStyle == "DuckSlide" then
			return (rightVec * (sSign * 0.64) + fwd * 0.77).Unit
		end
		return (rightVec * (sSign * 0.88) - fwd * 0.48).Unit
	end

	local dir: Vector3
	local speed: number
	local dur: number
	if dodgeStyle == "FlankSlip" then
		dir = buildSlipDir(sideSign)
		speed = 23
		dur = 0.13
	elseif dodgeStyle == "DuckSlide" then
		dir = buildSlipDir(sideSign)
		speed = 25
		dur = 0.14
	elseif dodgeStyle == "FluidExit" then
		dir = buildSlipDir(sideSign)
		speed = 27
		dur = 0.16
	else
		return
	end

	local exclude: { Instance } = { character }
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(exclude, child)
		end
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = exclude
	rp.RespectCanCollide = true
	if Workspace:Raycast(root.Position, dir * 4.8, rp) then
		local altDir = buildSlipDir(-sideSign)
		if not Workspace:Raycast(root.Position, altDir * 4.8, rp) then
			dir = altDir
		else
			return
		end
	end

	local prevBV = root:FindFirstChild("SuperSpeedWeaveBV")
	if prevBV then
		prevBV:Destroy()
	end
	local bv = Instance.new("BodyVelocity")
	bv.Name = "SuperSpeedWeaveBV"
	bv.MaxForce = Vector3.new(9e4, 0, 9e4)
	bv.Velocity = dir * speed
	bv.Parent = root
	Debris:AddItem(bv, dur)
end

function CombatUtils.ResetDodgeWeaveState(character: Model)
	superSpeedWeaveState[character] = nil
	lastPerfectDashTriggerAt[character] = nil
end

-- Esquiva Perfeita Universal (Perfect Dash): anula golpes diretos / projéteis / skills não-agarrão dentro da janela de 0.14s do Dash
function CombatUtils.TryTriggerPerfectDash(
	_originRef: BasePart | CFrame | Vector3,
	targetCharacter: Model,
	vfxRemote: RemoteEvent?,
	isGrab: boolean?
): boolean
	if isGrab then
		return false
	end
	if not targetCharacter.Parent or targetCharacter:GetAttribute("GrabLocked") == true then
		return false
	end
	local hum = targetCharacter:FindFirstChildOfClass("Humanoid")
	local tRoot = targetCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or hum.Health <= 0 or not tRoot then
		return false
	end
	local now = os.clock()
	local pdUntil = targetCharacter:GetAttribute("PerfectDashUntil")
	if typeof(pdUntil) ~= "number" or now > pdUntil then
		return false
	end
	local lastAt = lastPerfectDashTriggerAt[targetCharacter]
	if lastAt and (now - lastAt) < 4.0 then
		return false
	end

	targetCharacter:SetAttribute("PerfectDashUntil", nil)
	lastPerfectDashTriggerAt[targetCharacter] = now
	targetCharacter:SetAttribute("PerfectDashCooldownEnd", now + 4.0)

	local cdEnd = targetCharacter:GetAttribute("DashCooldownEnd")
	local curRemaining = if typeof(cdEnd) == "number" then math.max(0, cdEnd - now) else 0
	local newRemaining = curRemaining * 0.5
	targetCharacter:SetAttribute("DashCooldownEnd", now + newRemaining)

	ProgressionService.AddAwakening(targetCharacter, 5)

	local resolvedRemote = vfxRemote or getVfxRemote()
	if resolvedRemote then
		resolvedRemote:FireAllClients("PerfectDash", {
			Character = targetCharacter,
			Position = tRoot.Position,
			DashCooldownRemaining = newRemaining,
		})
	end
	return true
end

-- Tenta acionar a esquiva automática em curtíssima distância (Goku Velocidade Máxima ou Sasuke Sharingan).
-- Ataques em área (isAreaAttack = true) e agarrões contra Sharingan (isGrab = true) AINDA atingem normalmente.
function CombatUtils.TryTriggerSuperSpeedDodge(
	originRef: BasePart | CFrame | Vector3,
	targetCharacter: Model,
	vfxRemote: RemoteEvent,
	isAreaAttack: boolean?,
	isGrab: boolean?
): boolean
	if CombatUtils.TryTriggerPerfectDash(originRef, targetCharacter, vfxRemote, isGrab) then
		return true
	end
	if isAreaAttack then
		return false
	end
	local isGokuDodge = targetCharacter:GetAttribute("GokuSuperSpeed") == true
	local shLeft = targetCharacter:GetAttribute("SharinganDodgesLeft")
	local isSharinganDodge = (targetCharacter:GetAttribute("SharinganActive") == true)
		and typeof(shLeft) == "number"
		and (shLeft :: number) > 0
	if isGrab and not isGokuDodge then
		return false
	end
	if (not isGokuDodge and not isSharinganDodge) or targetCharacter:GetAttribute("GrabLocked") == true then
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
	local distToOrigin = flatToOrigin.Magnitude
	local rightDot = if distToOrigin > 0.01 then flatToOrigin.Unit:Dot(tRoot.CFrame.RightVector) else 1
	-- Se o ataque vem da direita (>= 0), o corpo desvia indo para a esquerda ("Left"), e vice-versa
	local sideSign = if rightDot >= 0 then -1 else 1
	local dodgeSide = if sideSign < 0 then "Left" else "Right"

	local sharinganOnly = isSharinganDodge and not isGokuDodge
	local weaveWindow = if sharinganOnly then 0.22 else 0.14
	local now = os.clock()
	local rec = superSpeedWeaveState[targetCharacter]
	local lastAt = if rec then rec.LastAt else 0
	if (now - lastAt) >= weaveWindow then
		local nextStep: number
		if distToOrigin > 11 then
			-- À distância contra projéteis, alterna apenas inclinação para trás e pivô lateral sem deslizar
			nextStep = if rec and rec.Step == 1 and (now - lastAt) <= 1.35 then 2 else 1
		else
			-- Em curtíssima distância, encadeia: 1 Inclinação atrás -> 2 Pivô rápido -> 3 Deslize flanco -> 4 Abaixamento/Duck -> 5 Saída fluida
			nextStep = if rec and (now - lastAt) <= 1.35 then ((rec.Step % 5) + 1) else 1
		end
		superSpeedWeaveState[targetCharacter] = {
			Step = nextStep,
			LastAt = now,
		}
		if sharinganOnly and typeof(shLeft) == "number" then
			local nextLeft = math.max(0, (shLeft :: number) - 1)
			targetCharacter:SetAttribute("SharinganDodgesLeft", nextLeft)
		end

		local dodgeStyle = SUPER_WEAVE_STYLES[nextStep] or "LeanBack"
		local dodgeDur = SUPER_WEAVE_DURATIONS[dodgeStyle] or 0.24

		tryApplyCloseWeaveGlide(targetCharacter, tRoot, flatToOrigin, sideSign, dodgeStyle)
		vfxRemote:FireAllClients("GokuSpeedDodge", {
			Target = targetCharacter,
			Side = dodgeSide,
			Style = dodgeStyle,
			Duration = dodgeDur,
			SuppressVFX = sharinganOnly,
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

-- Manto Vivo da Kurama (Naruto 1 Cauda): absorve parte do dano e repele atacantes próximos com pulso de chakra vermelho
function CombatUtils.TryKuramaCloakAbsorb(
	attacker: Model?,
	targetCharacter: Model,
	rawDamage: number,
	allowRepel: boolean,
	vfxRemote: RemoteEvent?
): (number, boolean)
	if targetCharacter:GetAttribute("CharacterId") ~= "Naruto" or targetCharacter:GetAttribute("Awakened") ~= true then
		return rawDamage, false
	end
	if targetCharacter:GetAttribute("GrabLocked") == true then
		return rawDamage, false
	end
	local state = StateManager.GetState(targetCharacter)
	if state == Constants.States.Stunned or state == Constants.States.Ragdolled then
		return rawDamage, false
	end

	local effectiveDamage = rawDamage * 0.65
	local tRoot = targetCharacter:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not tRoot then
		return effectiveDamage, true
	end

	local now = os.clock()
	local prevAt = lastKuramaCloakRepelAt[targetCharacter] or 0
	if (now - prevAt) >= 0.45 and vfxRemote then
		local originPos = tRoot.Position
		local pushDir = tRoot.CFrame.LookVector
		local attRoot = if attacker and attacker.Parent then attacker:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local didRepel = false
		if allowRepel and attacker and attacker.Parent and attRoot and (now - prevAt) >= 0.72 then
			local delta = attRoot.Position - originPos
			if delta.Magnitude <= 9.5 then
				local flat = Vector3.new(delta.X, 0, delta.Z)
				pushDir = if flat.Magnitude > 0.05 then flat.Unit else tRoot.CFrame.LookVector
				didRepel = true
				local attHum = attacker:FindFirstChildOfClass("Humanoid")
				if attHum and attHum.Health > 2 then
					attHum:TakeDamage(2)
				end
				CombatUtils.ApplyKnockback(attRoot, pushDir, 22, 6, 0.14, { Ragdoll = false })
			end
		end
		lastKuramaCloakRepelAt[targetCharacter] = now
		vfxRemote:FireAllClients("KuramaCloakRepel", {
			Target = targetCharacter,
			Attacker = attacker,
			OriginPos = originPos,
			Direction = pushDir,
			Repelled = didRepel,
		})
	end

	return effectiveDamage, true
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
	BlockPushDur: number?,
	BlockFootSmoke: boolean?,
	Heavy: boolean?,
	ComboHoldSec: number?,
	IsAreaAttack: boolean?,
	IsGrab: boolean?,
	DamageCategory: string?,
	ActivationId: number?,
	StatusEffect: string?,
	StatusEffectOpts: StatusEffectService.ApplyOpts?,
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
	local evasiveImmune = target:GetAttribute("EvasiveIFrameUntil")
	if typeof(evasiveImmune) == "number" and os.clock() < evasiveImmune then
		return false
	end

	if CombatUtils.TryTriggerPerfectDash(originRef, target, vfxRemote, opts.IsGrab) then
		return false
	end
	if CombatUtils.TryTriggerSuperSpeedDodge(originRef, target, vfxRemote, opts.IsAreaAttack, opts.IsGrab) then
		return false
	end

	if opts.ComboHoldSec then
		CombatUtils.NotifyDefenseCloneHit(target, opts.ComboHoldSec)
	end
	ProgressionService.TagHit(attacker, target, opts.SkillId)

	local finalDamage = opts.Damage * CombatUtils.GetDamageMultiplier(attacker, target, opts.SkillId ~= "IronFist")
	local blocked = CombatUtils.IsBlockingAttack(originRef, target, tRoot)
	if blocked then
		if opts.GuardBreak then
			tRoot.AssemblyLinearVelocity = Vector3.zero
			local blockedDmg = CombatUtils.ApplyBlockedDamage(hum, finalDamage, true)
			target:SetAttribute("GuardBrokenUntil", os.clock() + 1.5)
			StateManager.SetState(target, Constants.States.Stunned, 1.5, true)
			ProgressionService.RegisterSkillHit(attacker, target, opts.SkillId, opts.ActivationId)
			ProgressionService.RecordQuestAction(attacker, "ParryOrBreak", 1)
			if opts.StatusEffect then
				local statusOpts = opts.StatusEffectOpts or { SourceSkillId = opts.SkillId }
				StatusEffectService.Apply(target, attacker, opts.StatusEffect, statusOpts)
			end
			vfxRemote:FireAllClients("GuardBreak", {
				Attacker = attacker,
				Target = target,
				Damage = blockedDmg,
				Duration = 1.5,
			})
		elseif CombatUtils.IsPerfectBlock(target, "Skill") then
			CombatUtils.TriggerPerfectBlock(target, attacker, tRoot.Position, vfxRemote)
		else
			local blockedDmg = CombatUtils.ApplyBlockedDamage(hum, finalDamage, false)
			local pushFlat = Vector3.new(opts.PushDir.X, 0, opts.PushDir.Z)
			local bPushDir = if pushFlat.Magnitude > 0.05 then pushFlat.Unit else tRoot.CFrame.LookVector
			if opts.BlockPushHoriz and opts.BlockPushHoriz > 0 then
				CombatUtils.ApplyKnockback(tRoot, bPushDir, opts.BlockPushHoriz, 0, opts.BlockPushDur or 0.14, { Ragdoll = false })
			end
			vfxRemote:FireAllClients("BlockedHit", {
				Attacker = attacker,
				Target = target,
				Damage = blockedDmg,
				FootSmoke = opts.BlockFootSmoke == true,
				PushDir = bPushDir,
			})
		end
		return true
	end

	hum:TakeDamage(finalDamage)
	ProgressionService.RegisterSkillHit(attacker, target, opts.SkillId, opts.ActivationId)
	if opts.StatusEffect then
		local statusOpts = opts.StatusEffectOpts or { SourceSkillId = opts.SkillId }
		StatusEffectService.Apply(target, attacker, opts.StatusEffect, statusOpts)
	end
	StateManager.SetState(target, Constants.States.Stunned, opts.StunDuration or 0.7, opts.GuardBreak == true)
	local horiz = opts.PushHoriz or 0
	local up = opts.PushUp or 0
	if horiz > 0 or up ~= 0 then
		applyPushFn(tRoot, opts.PushDir, horiz, up, opts.PushDur or 0.18)
	else
		CombatUtils.SuspendInAirIfAirborne(target, 0.92, true)
	end
	if StateManager.GetState(attacker) == Constants.States.Attacking then
		CombatUtils.SuspendInAirIfAirborne(attacker, 0.92, true)
	end
	if opts.Heavy or opts.GuardBreak then
		DestructionService.TriggerImpact({
			Position = tRoot.Position,
			Direction = opts.PushDir,
			Radius = if opts.Heavy then 6.2 else 4.5,
			Power = if opts.Heavy then 76 else 54,
			Tier = if opts.GuardBreak then "Heavy" else "Light",
			Cause = opts.SkillId,
			Attacker = attacker,
			VfxRemote = vfxRemote,
		})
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

function CombatUtils.FindMouseOrAimEnemy(
	attacker: Model,
	originPos: Vector3,
	aimDir: Vector3,
	targetHint: Model?,
	maxDist: number,
	maxPerp: number?
): Model?
	if
		targetHint
		and targetHint.Parent
		and targetHint ~= attacker
		and CombatUtils.IsHostileTarget(attacker, targetHint)
		and not targetHint:GetAttribute("GrabLocked")
		and not targetHint:GetAttribute("IsShadowClone")
	then
		local hHum = targetHint:FindFirstChildOfClass("Humanoid")
		local hRoot = targetHint:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hHum and hHum.Health > 0 and hRoot and (hRoot.Position - originPos).Magnitude <= maxDist then
			return targetHint
		end
	end

	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
	local perpLimit = maxPerp or 22
	local best: Model? = nil
	local bestScore = math.huge

	for _, child in Workspace:GetChildren() do
		if
			child:IsA("Model")
			and child ~= attacker
			and CombatUtils.IsHostileTarget(attacker, child)
			and not child:GetAttribute("GrabLocked")
			and not child:GetAttribute("IsShadowClone")
		then
			local hum = child:FindFirstChildOfClass("Humanoid")
			local tRoot = child:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and hum.Health > 0 and tRoot then
				local delta = tRoot.Position - originPos
				if delta.Magnitude <= maxDist then
					local along = delta:Dot(dir)
					if along >= -4 then
						local perp = (delta - dir * math.max(0, along)).Magnitude
						if perp <= perpLimit then
							local score = perp * 2.2 + delta.Magnitude * 0.25
							if score < bestScore then
								bestScore = score
								best = child
							end
						end
					end
				end
			end
		end
	end
	return best
end

function CombatUtils.ResolveAutoAimDirection(
	attacker: Model,
	startPos: Vector3,
	fallbackDir: Vector3,
	targetHint: Model?,
	maxDist: number,
	maxPerp: number?
): (Vector3, Model?)
	local dir = if fallbackDir.Magnitude > 0.01 then fallbackDir.Unit else Vector3.new(0, 0, -1)
	local target = CombatUtils.FindMouseOrAimEnemy(attacker, startPos, dir, targetHint, maxDist, maxPerp)
	if target then
		local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if tRoot then
			local delta = (tRoot.Position + Vector3.new(0, 0.35, 0)) - startPos
			if delta.Magnitude > 0.05 then
				return delta.Unit, target
			end
		end
	end
	return dir, target
end

return CombatUtils
