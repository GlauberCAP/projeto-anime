--!strict
-- MovementController.luau
-- Controlador de movimentação estilo Anime Arena (terceira pessoa) para o jogador local.
-- Responsável por:
--   • Aceleração e desaceleração suaves com sensação de peso (sem troca robótica de WalkSpeed)
--   • Peso de pivô em mudanças bruscas de direção e absorção tátil de aterrissagem
--   • Rotação natural em terceira pessoa alinhada à direção da câmera (e suporte total a ShiftLock)
--   • Contribuição aditiva de câmera (FOV de corrida, leve inclinação lateral, elevação de salto e dip de pouso)
--   • Integração limpa com o AnimationController (FSM de 6 estados) e total compatibilidade com combate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Modules = Shared:WaitForChild("Modules")

local Constants = require(Shared:WaitForChild("Constants"))
local MovementAnimationConfig = require(Modules:WaitForChild("MovementAnimationConfig"))
local AnimationController = require(Modules:WaitForChild("AnimationController"))

export type StepContext = {
	IsShiftLock: boolean,
	IsSprinting: boolean,
	LastLocalM1Clock: number,
	HasExternalRotationControl: boolean,
}

export type CameraFeelOutput = {
	OffsetDelta: Vector3,
	FovDelta: number,
	LandingDip: number,
}

export type MovementControllerInstance = {
	Character: Model,
	Humanoid: Humanoid,
	RootPart: BasePart,
	AnimController: AnimationController.ControllerInstance,

	Step: (self: MovementControllerInstance, dt: number, ctx: StepContext) -> (AnimationController.LocomotionSnapshot, CameraFeelOutput),
	SyncImmediateSpeed: (self: MovementControllerInstance, isSprinting: boolean) -> (),
	NotifyJump: (self: MovementControllerInstance) -> (),
	NotifyLandingImpact: (self: MovementControllerInstance, strength: number) -> (),
	PulseFOV: (self: MovementControllerInstance, deltaDegrees: number, holdDuration: number?, decayRate: number?) -> (),

	-- Hooks prontos para sistemas futuros (Dash, Air Dash, Double Jump, Esquiva, Block, Stun, Transformações)
	SetSpeedModifier: (self: MovementControllerInstance, tag: string, multiplier: number) -> (),
	ClearSpeedModifier: (self: MovementControllerInstance, tag: string) -> (),
	SetMovementLocked: (self: MovementControllerInstance, reason: string, locked: boolean) -> (),
	GetSnapshot: (self: MovementControllerInstance) -> AnimationController.LocomotionSnapshot,
	Destroy: (self: MovementControllerInstance) -> (),
}

type InternalMovementController = MovementControllerInstance & {
	_destroyed: boolean,
	_connections: { RBXScriptConnection },
	_unsubState: (() -> ())?,
	_speedModifiers: { [string]: number },
	_moveLocks: { [string]: boolean },
	_moveLockCount: number,

	_currentWalkSpeed: number,
	_prevMoveDir: Vector3,
	_reversalUntil: number,
	_currentFovDelta: number,
	_fovPunch: number,
	_fovPunchTarget: number,
	_fovPunchHoldUntil: number,
	_fovPunchDecayRate: number,
	_smoothedMotionOffset: Vector3,
	_jumpCamLift: number,
	_landCamDip: number,
	_wasCombatControlled: boolean,
	_camOutput: CameraFeelOutput,
}

local MovementController = {}

local function getHorizontalUnit(vec: Vector3): Vector3?
	local flat = Vector3.new(vec.X, 0, vec.Z)
	if flat.Magnitude < 0.05 then
		return nil
	end
	return flat.Unit
end

local function toHorizontalLocal(rootCF: CFrame, worldVec: Vector3): Vector3
	local flatLook = Vector3.new(rootCF.LookVector.X, 0, rootCF.LookVector.Z)
	if flatLook.Magnitude < 0.05 then
		local up = rootCF.UpVector
		flatLook = Vector3.new(up.X, 0, up.Z)
	end
	local fwd = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)
	local right = Vector3.new(-fwd.Z, 0, fwd.X)
	return Vector3.new(worldVec:Dot(right), worldVec.Y, -worldVec:Dot(fwd))
end

local function computeAwakeningMultiplier(character: Model): number
	if character:GetAttribute("Awakened") ~= true then
		return 1.0
	end
	local charId = character:GetAttribute("CharacterId")
	if charId == "Luffy" then
		return Constants.Awakening.LuffySpeedMultiplier
	elseif charId == "Naruto" then
		return Constants.Awakening.NarutoSpeedMultiplier
	end
	return Constants.Awakening.SpeedMultiplier
end

local function computeExternalSpeedMultiplier(self: InternalMovementController): number
	local mult = 1.0
	for _, m in self._speedModifiers do
		mult *= m
	end
	return math.clamp(mult, 0, 3.0)
end

local function rotateRootYawSmooth(root: BasePart, desiredDir: Vector3, turnRate: number, dt: number, snap: boolean)
	local pos = root.Position
	local targetYaw = math.atan2(-desiredDir.X, -desiredDir.Z)
	if snap then
		root.CFrame = CFrame.new(pos) * CFrame.fromAxisAngle(Vector3.yAxis, targetYaw)
		return
	end

	local curFlat = getHorizontalUnit(root.CFrame.LookVector)
	if not curFlat then
		root.CFrame = CFrame.new(pos) * CFrame.fromAxisAngle(Vector3.yAxis, targetYaw)
		return
	end

	-- Interpolação angular pura no eixo Y: imune a flip/wobble de quatérnio em inversões exatas de 180°
	local curYaw = math.atan2(-curFlat.X, -curFlat.Z)
	local dYaw = math.atan2(math.sin(targetYaw - curYaw), math.cos(targetYaw - curYaw))

	-- Impulsiona levemente a taxa de giro em inversões bruscas (>110°) para manter resposta ágil sem teleporte
	local effectiveRate = turnRate
	if math.abs(dYaw) > 1.92 then
		effectiveRate *= MovementAnimationConfig.Movement.TurnRateReversalBoost
	end

	local alpha = 1 - math.exp(-dt * effectiveRate)
	local nextYaw = curYaw + dYaw * alpha
	root.CFrame = CFrame.new(pos) * CFrame.fromAxisAngle(Vector3.yAxis, nextYaw)
end

local function stepLocomotionSpeed(
	self: InternalMovementController,
	dt: number,
	now: number,
	ctx: StepContext,
	snap: AnimationController.LocomotionSnapshot
)
	local char = self.Character
	local hum = self.Humanoid
	local cfg = MovementAnimationConfig.Movement

	-- Estados de travamento absoluto (sem inércia artificial)
	if
		char:GetAttribute("GokuExhausted") == true
		or char:GetAttribute("Status_Paralyze") == true
		or self._moveLockCount > 0
	then
		self._currentWalkSpeed = 0
		hum.WalkSpeed = 0
		self._wasCombatControlled = true
		return
	end

	local awakeMult = computeAwakeningMultiplier(char)
	local extMult = computeExternalSpeedMultiplier(self)

	-- Habilidade especial contínua YujiSprinting: acelera explosivamente até 2x SprintSpeed
	if char:GetAttribute("YujiSprinting") == true then
		local target = Constants.Movement.SprintSpeed * 2.0 * awakeMult * extMult
		local stepRate = 95 * dt
		self._currentWalkSpeed = math.min(target, math.max(self._currentWalkSpeed, Constants.Movement.SprintSpeed) + stepRate)
		hum.WalkSpeed = self._currentWalkSpeed
		self._wasCombatControlled = false
		return
	end

	-- Se está em combate (Attacking, Blocking, Dashing, Stunned, Ragdolled), preserva integralmente a velocidade do StateManager
	local combatState = (char:GetAttribute("State") :: string?) or Constants.States.Idle
	if combatState ~= Constants.States.Idle then
		self._currentWalkSpeed = hum.WalkSpeed
		self._wasCombatControlled = true
		return
	end

	-- Rasengan / Chidori correndo: mantém o bônus de +30% com aceleração ágil
	local isChanneledRush = char:GetAttribute("RasenganActive") == true or char:GetAttribute("ChidoriActive") == true
	local walkBase = Constants.Movement.WalkSpeed * awakeMult * extMult
	local sprintBase = Constants.Movement.SprintSpeed * awakeMult * extMult
	local targetBase = if isChanneledRush
		then (Constants.Movement.SprintSpeed * 1.30 * awakeMult * extMult)
		elseif ctx.IsSprinting then sprintBase
		else walkBase

	local moveDir = getHorizontalUnit(hum.MoveDirection)
	local hasMoveInput = moveDir ~= nil

	if self._wasCombatControlled then
		self._wasCombatControlled = false
		-- Retomada fluida ao sair de ataque/block/dash sem travar em 0
		self._currentWalkSpeed = math.max(hum.WalkSpeed, math.min(walkBase * 0.65, 10.5))
	end

	-- Detecta inversão brusca de direção em alta velocidade para transmitir peso e apoio no solo
	if hasMoveInput and moveDir then
		if
			not snap.IsAirborne
			and self._prevMoveDir.Magnitude > 0.5
			and snap.FlatSpeed >= cfg.ReversalMinSpeed
			and self._prevMoveDir:Dot(moveDir) <= cfg.ReversalDotThreshold
		then
			self._reversalUntil = now + cfg.ReversalDuration
		end
		self._prevMoveDir = moveDir
	else
		self._prevMoveDir = Vector3.zero
	end

	if hasMoveInput then
		local effectiveTarget = targetBase

		-- Peso sutil na inversão brusca (planta o pé e arranca na nova direção)
		if now < self._reversalUntil and not snap.IsAirborne then
			local rem = math.clamp((self._reversalUntil - now) / cfg.ReversalDuration, 0, 1)
			local revFactor = 1 - (1 - cfg.ReversalSlowFactor) * rem
			effectiveTarget *= revFactor
		end

		-- Absorção sutil de impacto ao aterrissar de quedas maiores (mantém fluidez sem congelar)
		if snap.State == "Landing" and snap.LandingStrength > 0.28 then
			local landFactor = cfg.LandingSpeedFactorMin
				+ (cfg.LandingSpeedFactorMax - cfg.LandingSpeedFactorMin) * snap.LandingStrength
			local recoveryWeight = 1 - snap.LandingProgress
			effectiveTarget *= (1 - (1 - landFactor) * recoveryWeight)
		end

		-- Garante arranque imediato responsivo (nunca parece morto no 1º frame ao tocar WASD)
		local startupFloor = math.min(effectiveTarget, math.max(7.5, walkBase * 0.52))
		if self._currentWalkSpeed < startupFloor then
			self._currentWalkSpeed = startupFloor
		end

		if self._currentWalkSpeed < effectiveTarget then
			local accelRate = if isChanneledRush
				then 84.0
				elseif self._currentWalkSpeed < walkBase - 0.5 then cfg.WalkAccelRate
				else cfg.SprintAccelRate
			self._currentWalkSpeed = math.min(effectiveTarget, self._currentWalkSpeed + accelRate * dt)
		elseif self._currentWalkSpeed > effectiveTarget then
			local decelRate = if now < self._reversalUntil then cfg.StopBrakeRate * 1.15 else cfg.DecelRate
			self._currentWalkSpeed = math.max(effectiveTarget, self._currentWalkSpeed - decelRate * dt)
		end
	else
		-- Desaceleração natural ao soltar o teclado (mantém piso mínimo para o próximo arranque ser responsivo)
		local idleFloor = math.min(walkBase * 0.52, 8.5)
		if self._currentWalkSpeed > idleFloor then
			self._currentWalkSpeed = math.max(idleFloor, self._currentWalkSpeed - cfg.StopBrakeRate * dt)
		else
			self._currentWalkSpeed = idleFloor
		end
	end

	hum.WalkSpeed = self._currentWalkSpeed
end

local function stepCharacterRotation(
	self: InternalMovementController,
	dt: number,
	now: number,
	ctx: StepContext,
	snap: AnimationController.LocomotionSnapshot
)
	local char = self.Character
	local hum = self.Humanoid
	local root = self.RootPart
	local cam = Workspace.CurrentCamera
	local cfg = MovementAnimationConfig.Movement

	-- Cede imediatamente se algum sistema de combate/cutscene/ragdoll controla a rotação
	if ctx.HasExternalRotationControl then
		return
	end

	if char:GetAttribute("FuumaTransformed") == true then
		hum.AutoRotate = false
		return
	end

	if char:GetAttribute("PhysicsRagdoll") == true or char:GetAttribute("SurfacePinned") == true then
		hum.AutoRotate = false
		hum.PlatformStand = true
		return
	end

	if char:GetAttribute("RotationLocked") == true or char:GetAttribute("GrabLocked") == true or root.Anchored then
		hum.AutoRotate = false
		return
	end

	-- Garante desbloqueio imediato de PlatformStand se saiu de Ragdoll/Pin/Grab
	if hum.PlatformStand then
		hum.PlatformStand = false
	end

	local combatState = (char:GetAttribute("State") :: string?) or Constants.States.Idle

	-- Modo 1: ShiftLock ativo (mira horizontal alinhada à câmera em terceira pessoa)
	if ctx.IsShiftLock then
		if hum.AutoRotate then
			hum.AutoRotate = false
		end
		if combatState == Constants.States.Stunned or combatState == Constants.States.Ragdolled then
			return
		end
		if cam then
			local flatCamLook = getHorizontalUnit(cam.CFrame.LookVector)
			if flatCamLook then
				local snapAim = combatState == Constants.States.Attacking
					or combatState == Constants.States.Dashing
					or (now - ctx.LastLocalM1Clock) <= 0.16
				rotateRootYawSmooth(root, flatCamLook, cfg.TurnRateShiftLock, dt, snapAim)
			end
		end
		return
	end

	-- Modo 2: Terceira pessoa livre (sem ShiftLock)
	-- Em locomoção normal (State == Idle), substitui o AutoRotate padrão brusco do Roblox por rotação suave e natural
	if combatState == Constants.States.Idle then
		if hum.AutoRotate then
			hum.AutoRotate = false
		end
		local flatMove = getHorizontalUnit(hum.MoveDirection)
		if flatMove then
			local turnRate = if snap.IsAirborne
				then cfg.TurnRateAir
				elseif snap.State == "Running" or snap.SmoothedFlatSpeed >= cfg.RunExitSpeed then cfg.TurnRateRun
				else cfg.TurnRateWalk
			rotateRootYawSmooth(root, flatMove, turnRate, dt, false)
		else
			-- Garante que o tronco permaneça perfeitamente ereto mesmo parado após rampas/saltos
			if root.CFrame.UpVector.Y < 0.995 then
				local flatLook = getHorizontalUnit(root.CFrame.LookVector)
				if flatLook then
					rotateRootYawSmooth(root, flatLook, 22, dt, false)
				end
			end
		end
		return
	end

	-- Durante ataques/block/dash sem ShiftLock, não interfere na orientação do combate
	if combatState == Constants.States.Blocking then
		if not hum.AutoRotate then
			hum.AutoRotate = true
		end
	elseif hum.AutoRotate then
		hum.AutoRotate = false
	end
end

local function stepCameraFeel(
	self: InternalMovementController,
	dt: number,
	ctx: StepContext,
	snap: AnimationController.LocomotionSnapshot
): CameraFeelOutput
	local cfg = MovementAnimationConfig.Movement
	local root = self.RootPart
	local vel = root.AssemblyLinearVelocity
	local flatVel = Vector3.new(vel.X, 0, vel.Z)
	local flatSpd = flatVel.Magnitude
	local localVel = toHorizontalLocal(root.CFrame, flatVel)

	-- Deslocamento sutil lateral em strafe + rebaixamento leve em corrida rápida
	local strafeX = math.clamp(localVel.X * 0.0095, -cfg.StrafeCameraOffsetMax, cfg.StrafeCameraOffsetMax)
	local sprintRatio = math.clamp((flatSpd - 17.5) / 10.0, 0, 1)
	local sprintY = cfg.SprintCameraDropY * sprintRatio

	local targetMotionOffset = Vector3.new(strafeX, sprintY, 0)
	local offsetAlpha = 1 - math.exp(-dt * 14)
	self._smoothedMotionOffset = self._smoothedMotionOffset:Lerp(targetMotionOffset, offsetAlpha)

	-- Elevação sutil no impulso do salto e amortecimento elástico do pouso
	self._jumpCamLift *= math.exp(-dt * 11)
	if math.abs(self._jumpCamLift) < 0.002 then
		self._jumpCamLift = 0
	end

	self._landCamDip *= math.exp(-dt * 15)
	if math.abs(self._landCamDip) < 0.002 then
		self._landCamDip = 0
	end

	-- FOV dinâmico de velocidade (sensação genuína de velocidade sem exagero enjoativo)
	local targetFov = 0
	if not snap.IsCombatLocked or self.Character:GetAttribute("YujiSprinting") == true or self.Character:GetAttribute("RasenganActive") == true or self.Character:GetAttribute("ChidoriActive") == true then
		if flatSpd > 28.0 then
			local hyperRatio = math.clamp((flatSpd - 24.0) / 22.0, 0, 1)
			targetFov = cfg.SprintFovBonus + (cfg.HyperSprintFovBonus - cfg.SprintFovBonus) * hyperRatio
		elseif flatSpd > 17.5 and (ctx.IsSprinting or snap.State == "Running" or flatSpd > 20.5) then
			targetFov = cfg.SprintFovBonus * math.clamp((flatSpd - 17.5) / 6.5, 0, 1)
		end
	end
	local fovAlpha = 1 - math.exp(-dt * cfg.FovSmoothing)
	self._currentFovDelta += (targetFov - self._currentFovDelta) * fovAlpha
	if math.abs(self._currentFovDelta) < 0.02 then
		self._currentFovDelta = 0
	end

	local curNow = os.clock()
	if curNow < self._fovPunchHoldUntil then
		local punchInAlpha = 1 - math.exp(-dt * 48)
		self._fovPunch += (self._fovPunchTarget - self._fovPunch) * punchInAlpha
	elseif math.abs(self._fovPunch) > 0.02 then
		self._fovPunch *= math.exp(-dt * self._fovPunchDecayRate)
		if math.abs(self._fovPunch) < 0.02 then
			self._fovPunch = 0
		end
	end

	local out = self._camOutput
	out.OffsetDelta = self._smoothedMotionOffset + Vector3.new(0, self._jumpCamLift, 0)
	out.FovDelta = self._currentFovDelta + self._fovPunch
	out.LandingDip = self._landCamDip
	return out
end

function MovementController.Bind(character: Model): MovementControllerInstance?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not rootPart then
		return nil
	end

	local animCtrl = AnimationController.Bind(character, { DriveNativeTracks = true })
	if not animCtrl then
		return nil
	end

	local self = {
		Character = character,
		Humanoid = humanoid,
		RootPart = rootPart,
		AnimController = animCtrl,

		_destroyed = false,
		_connections = {},
		_unsubState = nil,
		_speedModifiers = {},
		_moveLocks = {},
		_moveLockCount = 0,

		_currentWalkSpeed = humanoid.WalkSpeed,
		_prevMoveDir = Vector3.zero,
		_reversalUntil = 0,
		_currentFovDelta = 0,
		_fovPunch = 0,
		_fovPunchTarget = 0,
		_fovPunchHoldUntil = 0,
		_fovPunchDecayRate = 16,
		_smoothedMotionOffset = Vector3.zero,
		_jumpCamLift = 0,
		_landCamDip = 0,
		_wasCombatControlled = false,
		_camOutput = {
			OffsetDelta = Vector3.zero,
			FovDelta = 0,
			LandingDip = 0,
		},
	} :: any

	self._unsubState = animCtrl:OnStateChanged(function(newState, _prevState, snapshot)
		if self._destroyed then
			return
		end
		if newState == "Jumping" then
			self._jumpCamLift = MovementAnimationConfig.Movement.JumpCameraLiftY
		elseif newState == "Landing" then
			local dip = -math.clamp(0.10 + snapshot.LandingStrength * 0.24, 0.10, 0.34)
			self._landCamDip = math.min(self._landCamDip, dip)
		end
	end)

	function self:Step(dt: number, ctx: StepContext): (AnimationController.LocomotionSnapshot, CameraFeelOutput)
		if self._destroyed or not self.Character.Parent or not self.RootPart.Parent or self.Humanoid.Health <= 0 then
			return self.AnimController:GetSnapshot(), self._camOutput
		end

		local clampedDt = math.clamp(dt, 1 / 240, 0.10)
		local now = os.clock()

		local snap = self.AnimController:Step(clampedDt, now, ctx.IsSprinting)
		stepLocomotionSpeed(self, clampedDt, now, ctx, snap)
		stepCharacterRotation(self, clampedDt, now, ctx, snap)
		local camOut = stepCameraFeel(self, clampedDt, ctx, snap)
		return snap, camOut
	end

	function self:SyncImmediateSpeed(isSprinting: boolean)
		if self._destroyed or not self.Character.Parent or self.Humanoid.Health <= 0 then
			return
		end
		local char = self.Character
		local hum = self.Humanoid
		if char:GetAttribute("GokuExhausted") == true or char:GetAttribute("Status_Paralyze") == true or self._moveLockCount > 0 then
			self._currentWalkSpeed = 0
			hum.WalkSpeed = 0
			return
		end
		local awakeMult = computeAwakeningMultiplier(char)
		local extMult = computeExternalSpeedMultiplier(self)
		if char:GetAttribute("YujiSprinting") == true then
			self._currentWalkSpeed = Constants.Movement.SprintSpeed * 2.0 * awakeMult * extMult
			hum.WalkSpeed = self._currentWalkSpeed
			return
		end
		local combatState = (char:GetAttribute("State") :: string?) or Constants.States.Idle
		if combatState == Constants.States.Idle then
			if char:GetAttribute("RasenganActive") == true or char:GetAttribute("ChidoriActive") == true then
				self._currentWalkSpeed = Constants.Movement.SprintSpeed * 1.30 * awakeMult * extMult
				hum.WalkSpeed = self._currentWalkSpeed
			else
				local target = (if isSprinting then Constants.Movement.SprintSpeed else Constants.Movement.WalkSpeed) * awakeMult * extMult
				-- Permite aceleração suave ao invés de teleporte brusco quando já está se movendo;
				-- se o WalkSpeed ficou desatualizado após estado de combate, garante um valor seguro de partida.
				if self._currentWalkSpeed > target * 1.35 or self._currentWalkSpeed < 1 then
					self._currentWalkSpeed = math.min(target, Constants.Movement.WalkSpeed * awakeMult * extMult)
					hum.WalkSpeed = self._currentWalkSpeed
				end
			end
		else
			self._currentWalkSpeed = hum.WalkSpeed
		end
	end

	function self:NotifyJump()
		if self._destroyed then
			return
		end
		self._jumpCamLift = MovementAnimationConfig.Movement.JumpCameraLiftY
		self.AnimController:NotifyJumpImpulse(os.clock())
	end

	function self:NotifyLandingImpact(strength: number)
		if self._destroyed then
			return
		end
		local dip = -math.clamp(0.10 + strength * 0.24, 0.10, 0.34)
		self._landCamDip = math.min(self._landCamDip, dip)
	end

	function self:PulseFOV(deltaDegrees: number, holdDuration: number?, decayRate: number?)
		if self._destroyed then
			return
		end
		self._fovPunchTarget = math.clamp(deltaDegrees, -14, 14)
		self._fovPunchHoldUntil = os.clock() + math.max(0.015, holdDuration or 0.05)
		self._fovPunchDecayRate = math.max(4, decayRate or 16)
	end

	function self:SetSpeedModifier(tag: string, multiplier: number)
		self._speedModifiers[tag] = multiplier
	end

	function self:ClearSpeedModifier(tag: string)
		self._speedModifiers[tag] = nil
	end

	function self:SetMovementLocked(reason: string, locked: boolean)
		if locked then
			if not self._moveLocks[reason] then
				self._moveLocks[reason] = true
				self._moveLockCount += 1
			end
		else
			if self._moveLocks[reason] then
				self._moveLocks[reason] = nil
				self._moveLockCount = math.max(0, self._moveLockCount - 1)
			end
		end
	end

	function self:GetSnapshot(): AnimationController.LocomotionSnapshot
		return self.AnimController:GetSnapshot()
	end

	function self:Destroy()
		if self._destroyed then
			return
		end
		self._destroyed = true
		if self._unsubState then
			self._unsubState()
			self._unsubState = nil
		end
		for _, conn in self._connections do
			if conn.Connected then
				conn:Disconnect()
			end
		end
		table.clear(self._connections)
		self.AnimController:Destroy()
	end

	table.insert(self._connections, character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			self:Destroy()
		end
	end))

	return self
end

return MovementController
