--!strict
-- AnimationController.luau
-- Máquina de estados inteligente de animação (R15) integrada ao Animator nativo do Roblox.
-- Gerencia os 6 estados de locomoção (Idle, Walking, Running, Jumping, Falling, Landing),
-- prioridades (AnimationPriority), fadeTime, controle dinâmico de velocidade (sem foot sliding),
-- arbitragem limpa com o sistema de combate e canais prontos para expansão futura
-- (Dash, Air Dash, Double Jump, Esquiva, Block, Knockback, Stun, Combos, Skills, Transformações).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementAnimationConfig = require(script.Parent:WaitForChild("MovementAnimationConfig"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

export type LocomotionState = MovementAnimationConfig.LocomotionState
export type AnimationChannelName = MovementAnimationConfig.AnimationChannelName

export type LocomotionSnapshot = {
	State: LocomotionState,
	PrevState: LocomotionState,
	StateElapsed: number,
	FlatSpeed: number,
	SmoothedFlatSpeed: number,
	VerticalSpeed: number,
	IsAirborne: boolean,
	IsMovingInput: boolean,
	JumpElapsed: number,
	FallElapsed: number,
	PeakFallSpeed: number,
	LandingProgress: number,
	LandingStrength: number,
	LandingDuration: number,
	IsCombatLocked: boolean,
	HasNativeTrackForState: boolean,
}

export type BindOptions = {
	DriveNativeTracks: boolean?,
}

export type PlayChannelOptions = {
	FadeIn: number?,
	Weight: number?,
	Speed: number?,
	Looped: boolean?,
	Priority: Enum.AnimationPriority?,
}

export type StateChangedCallback = (newState: LocomotionState, prevState: LocomotionState, snapshot: LocomotionSnapshot) -> ()

export type ControllerInstance = {
	Character: Model,
	Humanoid: Humanoid,
	RootPart: BasePart,
	Animator: Animator?,
	DriveNativeTracks: boolean,

	State: LocomotionState,
	PrevState: LocomotionState,
	StateChangedAt: number,

	Step: (self: ControllerInstance, dt: number, now: number?, isSprintingHint: boolean?) -> LocomotionSnapshot,
	GetState: (self: ControllerInstance) -> LocomotionState,
	GetSnapshot: (self: ControllerInstance) -> LocomotionSnapshot,
	IsLocomotionLocked: (self: ControllerInstance) -> boolean,
	HasActiveNativeLocomotionTrack: (self: ControllerInstance) -> boolean,
	ReloadAnimations: (self: ControllerInstance) -> (),

	-- Hooks preparados para expansão futura (Dash, Air Dash, Double Jump, Esquiva, Block, Stun, Combos, Skills, Transformações)
	PushLock: (self: ControllerInstance, reason: string) -> (),
	PopLock: (self: ControllerInstance, reason: string) -> (),
	PlayChannel: (self: ControllerInstance, channel: AnimationChannelName, animationOrId: Animation | string, options: PlayChannelOptions?) -> AnimationTrack?,
	StopChannel: (self: ControllerInstance, channel: AnimationChannelName, fadeTime: number?) -> (),
	OnStateChanged: (self: ControllerInstance, callback: StateChangedCallback) -> () -> (),
	NotifyJumpImpulse: (self: ControllerInstance, now: number?) -> (),
	Destroy: (self: ControllerInstance) -> (),
}

type InternalController = ControllerInstance & {
	_destroyed: boolean,
	_connections: { RBXScriptConnection },
	_listeners: { StateChangedCallback },
	_locks: { [string]: boolean },
	_lockCount: number,
	_tracks: { [LocomotionState]: AnimationTrack },
	_trackIds: { [LocomotionState]: string },
	_activeLocomotionTrack: AnimationTrack?,
	_activeLocomotionState: LocomotionState?,
	_lastTrackSpeed: number,
	_channelTracks: { [AnimationChannelName]: AnimationTrack },
	_channelAnimations: { [AnimationChannelName]: Animation },
	_wasLocked: boolean,

	_smoothedFlatSpeed: number,
	_flatSpeed: number,
	_verticalSpeed: number,
	_isMovingInput: boolean,
	_isAirborne: boolean,
	_wasAirborne: boolean,
	_lastGroundedAt: number,
	_jumpStartAt: number,
	_fallStartAt: number,
	_peakFallSpeed: number,
	_landingStartAt: number,
	_landingDuration: number,
	_landingStrength: number,
	_lastNow: number,
	_snapshot: LocomotionSnapshot,
}

local AnimationController = {}
AnimationController.States = MovementAnimationConfig.States
AnimationController.Channels = MovementAnimationConfig.Channels
AnimationController.Config = MovementAnimationConfig

local registry: { [Model]: InternalController } = {}

local function getMovementFolder(): Folder?
	local animationsFolder = ReplicatedStorage:FindFirstChild("Animations")
	if not animationsFolder then
		return nil
	end
	local movementFolder = animationsFolder:FindFirstChild("Movement")
	if movementFolder and movementFolder:IsA("Folder") then
		return movementFolder
	end
	return nil
end

local function ensureAnimator(humanoid: Humanoid, allowCreate: boolean): Animator?
	local existing = humanoid:FindFirstChildOfClass("Animator")
	if existing then
		return existing
	end
	if allowCreate then
		local animator = Instance.new("Animator")
		animator.Parent = humanoid
		return animator
	end
	return nil
end

local function resolveAnimationId(character: Model, state: LocomotionState): (string?, Animation?)
	local spec = MovementAnimationConfig.StateSpecs[state]
	if not spec then
		return nil, nil
	end

	-- 1) Override específico do personagem (se configurado com ID real)
	local charId = character:GetAttribute("CharacterId")
	if typeof(charId) == "string" then
		local charMap = MovementAnimationConfig.CharacterOverrides[charId]
		if charMap then
			local overrideId = charMap[state]
			if MovementAnimationConfig.IsValidAnimationId(overrideId) then
				return overrideId, nil
			end
		end
	end

	-- 2) Objeto Animation em ReplicatedStorage.Animations.Movement.<AssetName>
	local folder = getMovementFolder()
	if folder then
		local animObj = folder:FindFirstChild(spec.AssetName)
		if animObj and animObj:IsA("Animation") and MovementAnimationConfig.IsValidAnimationId(animObj.AnimationId) then
			return animObj.AnimationId, animObj
		end
	end

	-- 3) Configuração global em MovementAnimationConfig.StateSpecs
	if MovementAnimationConfig.IsValidAnimationId(spec.AnimationId) then
		return spec.AnimationId, nil
	end

	return nil, nil
end

local function isCharacterCombatLocked(self: InternalController): boolean
	if self._lockCount > 0 then
		return true
	end

	local char = self.Character
	local combatState = (char:GetAttribute("State") :: string?) or Constants.States.Idle
	if combatState ~= Constants.States.Idle then
		return true
	end

	if
		char:GetAttribute("PhysicsRagdoll") == true
		or char:GetAttribute("SurfacePinned") == true
		or char:GetAttribute("GrabLocked") == true
		or char:GetAttribute("RasenganActive") == true
		or char:GetAttribute("ChidoriActive") == true
		or char:GetAttribute("YujiSprinting") == true
		or char:GetAttribute("FuumaTransformed") == true
	then
		return true
	end

	-- Modo Kurama quadrúpede usa locomoção procedural própria
	if char:GetAttribute("CharacterId") == "Naruto" and char:GetAttribute("Awakened") == true then
		return true
	end

	-- Verifica se algum canal de prioridade superior que trava locomoção está tocando
	for chName, chTrack in self._channelTracks do
		local chSpec = MovementAnimationConfig.Channels[chName]
		if chSpec and chSpec.LocksLocomotion and chTrack.IsPlaying then
			return true
		end
	end

	return false
end

local function stopActiveLocomotionTrack(self: InternalController, fadeTime: number)
	local active = self._activeLocomotionTrack
	if active then
		if active.IsPlaying then
			active:Stop(fadeTime)
		end
		self._activeLocomotionTrack = nil
		self._activeLocomotionState = nil
		self._lastTrackSpeed = 1.0
	end
end

local function computeTrackPlaybackSpeed(state: LocomotionState, flatSpeed: number): number
	local spec = MovementAnimationConfig.StateSpecs[state]
	if not spec or not spec.ReferenceSpeed or spec.ReferenceSpeed <= 0 then
		return 1.0
	end
	local rawRatio = flatSpeed / spec.ReferenceSpeed
	local minSpd = spec.MinPlaybackSpeed or 0.5
	local maxSpd = spec.MaxPlaybackSpeed or 1.6
	return math.clamp(rawRatio, minSpd, maxSpd)
end

local function applyNativeLocomotionTrack(self: InternalController, fromState: LocomotionState?, toState: LocomotionState, forceFade: number?)
	if not self.DriveNativeTracks or self._destroyed then
		return
	end

	local nextTrack = self._tracks[toState]
	local fadeTime = forceFade or MovementAnimationConfig.GetTransitionFade(fromState, toState)
	local current = self._activeLocomotionTrack

	-- Evita reiniciar uma animação contínua já ativa no mesmo estado
	if current ~= nil and current == nextTrack and self._activeLocomotionState == toState and current.IsPlaying then
		return
	end

	if current and current ~= nextTrack and current.IsPlaying then
		current:Stop(fadeTime)
	end

	if nextTrack then
		local playbackSpeed = computeTrackPlaybackSpeed(toState, self._smoothedFlatSpeed)
		nextTrack:Play(fadeTime, 1.0, playbackSpeed)
		self._activeLocomotionTrack = nextTrack
		self._activeLocomotionState = toState
		self._lastTrackSpeed = playbackSpeed
	else
		self._activeLocomotionTrack = nil
		self._activeLocomotionState = nil
		self._lastTrackSpeed = 1.0
	end
end

local function syncActiveTrackSpeed(self: InternalController)
	if not self.DriveNativeTracks then
		return
	end
	local track = self._activeLocomotionTrack
	local activeState = self._activeLocomotionState
	if not track or not activeState or not track.IsPlaying then
		return
	end
	if activeState ~= "Walking" and activeState ~= "Running" then
		return
	end

	local targetSpeed = computeTrackPlaybackSpeed(activeState, self._smoothedFlatSpeed)
	if math.abs(targetSpeed - self._lastTrackSpeed) >= 0.02 then
		track:AdjustSpeed(targetSpeed)
		self._lastTrackSpeed = targetSpeed
	end
end

local function updateSnapshot(self: InternalController, now: number, locked: boolean): LocomotionSnapshot
	local snap = self._snapshot
	local landProg = 0
	if self.State == "Landing" and self._landingDuration > 0.001 then
		landProg = math.clamp((now - self._landingStartAt) / self._landingDuration, 0, 1)
	end

	snap.State = self.State
	snap.PrevState = self.PrevState
	snap.StateElapsed = math.max(0, now - self.StateChangedAt)
	snap.FlatSpeed = self._flatSpeed
	snap.SmoothedFlatSpeed = self._smoothedFlatSpeed
	snap.VerticalSpeed = self._verticalSpeed
	snap.IsAirborne = self._isAirborne
	snap.IsMovingInput = self._isMovingInput
	snap.JumpElapsed = if self.State == "Jumping" then math.max(0, now - self._jumpStartAt) else 0
	snap.FallElapsed = if self.State == "Falling" then math.max(0, now - self._fallStartAt) else 0
	snap.PeakFallSpeed = self._peakFallSpeed
	snap.LandingProgress = landProg
	snap.LandingStrength = if self.State == "Landing" then self._landingStrength else 0
	snap.LandingDuration = if self.State == "Landing" then self._landingDuration else 0
	snap.IsCombatLocked = locked
	snap.HasNativeTrackForState = self:HasActiveNativeLocomotionTrack()
	return snap
end

local function transitionState(self: InternalController, nextState: LocomotionState, now: number, locked: boolean)
	if nextState == self.State then
		return
	end

	local prevState = self.State
	self.PrevState = prevState
	self.State = nextState
	self.StateChangedAt = now

	if nextState == "Jumping" then
		self._jumpStartAt = now
	elseif nextState == "Falling" then
		self._fallStartAt = now
	end

	if not locked then
		applyNativeLocomotionTrack(self, prevState, nextState)
	end

	local snap = updateSnapshot(self, now, locked)
	for _, cb in self._listeners do
		cb(nextState, prevState, snap)
	end
end

local function loadLocomotionTracks(self: InternalController)
	if not self.DriveNativeTracks or self._destroyed then
		return
	end

	local animator = ensureAnimator(self.Humanoid, true)
	self.Animator = animator
	if not animator then
		return
	end

	local stateOrder: { LocomotionState } = { "Idle", "Walking", "Running", "Jumping", "Falling", "Landing" }
	for _, state in stateOrder do
		local spec = MovementAnimationConfig.StateSpecs[state]
		local resolvedId, existingAnimObj = resolveAnimationId(self.Character, state)
		local prevId = self._trackIds[state]

		if resolvedId == prevId then
			continue
		end

		-- Limpa track anterior se o ID foi removido ou trocado
		local oldTrack = self._tracks[state]
		if oldTrack then
			if oldTrack.IsPlaying then
				oldTrack:Stop(0.08)
			end
			if self._activeLocomotionTrack == oldTrack then
				self._activeLocomotionTrack = nil
				self._activeLocomotionState = nil
			end
			oldTrack:Destroy()
			self._tracks[state] = nil
			self._trackIds[state] = nil
		end

		if resolvedId then
			local animToLoad: Animation
			local tempCreated = false
			if existingAnimObj then
				animToLoad = existingAnimObj
			else
				animToLoad = Instance.new("Animation")
				animToLoad.Name = "Locomotion_" .. spec.AssetName
				animToLoad.AnimationId = resolvedId
				tempCreated = true
			end

			local ok, loaded = pcall(function()
				return animator:LoadAnimation(animToLoad)
			end)
			if tempCreated then
				animToLoad:Destroy()
			end

			if ok and loaded then
				loaded.Priority = spec.Priority
				loaded.Looped = spec.Looped
				self._tracks[state] = loaded
				self._trackIds[state] = resolvedId
			end
		end
	end

	-- Se já estamos num estado desbloqueado e agora temos uma track nativa válida, ativa suavemente
	if not isCharacterCombatLocked(self) and self._tracks[self.State] then
		applyNativeLocomotionTrack(self, self.PrevState, self.State, 0.14)
	end
end

local function createController(character: Model, options: BindOptions?): InternalController?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not rootPart then
		return nil
	end

	local driveNative = if options and options.DriveNativeTracks ~= nil then options.DriveNativeTracks else false
	local now = os.clock()

	local initialSnap: LocomotionSnapshot = {
		State = "Idle",
		PrevState = "Idle",
		StateElapsed = 0,
		FlatSpeed = 0,
		SmoothedFlatSpeed = 0,
		VerticalSpeed = 0,
		IsAirborne = false,
		IsMovingInput = false,
		JumpElapsed = 0,
		FallElapsed = 0,
		PeakFallSpeed = 0,
		LandingProgress = 0,
		LandingStrength = 0,
		LandingDuration = 0,
		IsCombatLocked = false,
		HasNativeTrackForState = false,
	}

	local self = {
		Character = character,
		Humanoid = humanoid,
		RootPart = rootPart,
		Animator = ensureAnimator(humanoid, driveNative),
		DriveNativeTracks = driveNative,

		State = "Idle" :: LocomotionState,
		PrevState = "Idle" :: LocomotionState,
		StateChangedAt = now,

		_destroyed = false,
		_connections = {},
		_listeners = {},
		_locks = {},
		_lockCount = 0,
		_tracks = {},
		_trackIds = {},
		_activeLocomotionTrack = nil,
		_activeLocomotionState = nil,
		_lastTrackSpeed = 1.0,
		_channelTracks = {},
		_channelAnimations = {},
		_wasLocked = false,

		_smoothedFlatSpeed = 0,
		_flatSpeed = 0,
		_verticalSpeed = 0,
		_isMovingInput = false,
		_isAirborne = false,
		_wasAirborne = false,
		_lastGroundedAt = now,
		_jumpStartAt = 0,
		_fallStartAt = 0,
		_peakFallSpeed = 0,
		_landingStartAt = 0,
		_landingDuration = 0,
		_landingStrength = 0,
		_lastNow = now,
		_snapshot = initialSnap,
	} :: any

	function self:GetState(): LocomotionState
		return self.State
	end

	function self:GetSnapshot(): LocomotionSnapshot
		return self._snapshot
	end

	function self:IsLocomotionLocked(): boolean
		return isCharacterCombatLocked(self)
	end

	function self:HasActiveNativeLocomotionTrack(): boolean
		if self._destroyed then
			return false
		end
		if self.DriveNativeTracks then
			local track = self._activeLocomotionTrack
			if track ~= nil and track.IsPlaying and self._activeLocomotionState == self.State then
				return true
			end
			-- Verifica também se algum canal nativo (ex.: Dash/Skill futuro) está rodando via Animator
			for _, chTrack in self._channelTracks do
				if chTrack.IsPlaying then
					return true
				end
			end
			return false
		end

		-- Para personagens remotos/NPCs: detecta tracks nativas replicadas automaticamente pelo Animator do Roblox
		local animator = self.Animator or self.Humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			return false
		end
		self.Animator = animator
		for _, playingTrack in animator:GetPlayingAnimationTracks() do
			if playingTrack.IsPlaying and playingTrack.WeightCurrent > 0.05 then
				return true
			end
		end
		return false
	end

	function self:ReloadAnimations()
		loadLocomotionTracks(self)
	end

	function self:PushLock(reason: string)
		if self._destroyed then
			return
		end
		if not self._locks[reason] then
			self._locks[reason] = true
			self._lockCount += 1
			if self.DriveNativeTracks then
				stopActiveLocomotionTrack(self, 0.08)
			end
		end
	end

	function self:PopLock(reason: string)
		if self._destroyed then
			return
		end
		if self._locks[reason] then
			self._locks[reason] = nil
			self._lockCount = math.max(0, self._lockCount - 1)
		end
	end

	function self:PlayChannel(channel: AnimationChannelName, animationOrId: Animation | string, options: PlayChannelOptions?): AnimationTrack?
		if self._destroyed or not self.DriveNativeTracks then
			return nil
		end

		local spec = MovementAnimationConfig.Channels[channel]
		if not spec then
			return nil
		end

		local animator = ensureAnimator(self.Humanoid, true)
		self.Animator = animator
		if not animator then
			return nil
		end

		local animObj: Animation
		local createdTemp = false
		if typeof(animationOrId) == "string" then
			if not MovementAnimationConfig.IsValidAnimationId(animationOrId) then
				return nil
			end
			animObj = Instance.new("Animation")
			animObj.Name = "Channel_" .. channel
			animObj.AnimationId = animationOrId
			createdTemp = true
		else
			if not MovementAnimationConfig.IsValidAnimationId(animationOrId.AnimationId) then
				return nil
			end
			animObj = animationOrId
		end

		-- Para track anterior do mesmo canal
		self:StopChannel(channel, if options and options.FadeIn then options.FadeIn else spec.DefaultFadeOut)

		local ok, track = pcall(function()
			return animator:LoadAnimation(animObj)
		end)
		if createdTemp then
			animObj:Destroy()
		end
		if not ok or not track then
			return nil
		end

		track.Priority = if options and options.Priority then options.Priority else spec.Priority
		if options and options.Looped ~= nil then
			track.Looped = options.Looped
		end

		local fadeIn = if options and options.FadeIn ~= nil then options.FadeIn else spec.DefaultFadeIn
		local weight = if options and options.Weight ~= nil then options.Weight else 1.0
		local speed = if options and options.Speed ~= nil then options.Speed else 1.0

		if spec.LocksLocomotion then
			stopActiveLocomotionTrack(self, math.min(fadeIn, 0.08))
		end

		self._channelTracks[channel] = track
		track:Play(fadeIn, weight, speed)
		return track
	end

	function self:StopChannel(channel: AnimationChannelName, fadeTime: number?)
		local existing = self._channelTracks[channel]
		if existing then
			local spec = MovementAnimationConfig.Channels[channel]
			local fade = fadeTime or (if spec then spec.DefaultFadeOut else 0.12)
			if existing.IsPlaying then
				existing:Stop(fade)
			end
			existing:Destroy()
			self._channelTracks[channel] = nil
		end
	end

	function self:OnStateChanged(callback: StateChangedCallback): () -> ()
		table.insert(self._listeners, callback)
		local disconnected = false
		return function()
			if disconnected then
				return
			end
			disconnected = true
			local idx = table.find(self._listeners, callback)
			if idx then
				table.remove(self._listeners, idx)
			end
		end
	end

	function self:NotifyJumpImpulse(nowOverride: number?)
		if self._destroyed then
			return
		end
		local t = nowOverride or os.clock()
		self._jumpStartAt = t
		self._wasAirborne = true
		self._isAirborne = true
		self._peakFallSpeed = 0
		transitionState(self, "Jumping", t, isCharacterCombatLocked(self))
	end

	function self:Step(dt: number, nowOverride: number?, isSprintingHint: boolean?): LocomotionSnapshot
		if self._destroyed or not self.Character.Parent or not self.RootPart.Parent or self.Humanoid.Health <= 0 then
			return self._snapshot
		end

		local now = nowOverride or os.clock()
		local clampedDt = math.clamp(dt, 1 / 240, 0.12)
		self._lastNow = now

		local cfg = MovementAnimationConfig.Movement
		local vel = self.RootPart.AssemblyLinearVelocity
		local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		local vertVel = vel.Y

		self._flatSpeed = flatSpeed
		self._verticalSpeed = vertVel
		local speedAlpha = 1 - math.exp(-clampedDt * 22)
		self._smoothedFlatSpeed += (flatSpeed - self._smoothedFlatSpeed) * speedAlpha

		local moveDir = self.Humanoid.MoveDirection
		local hasMoveInput = (moveDir.X * moveDir.X + moveDir.Z * moveDir.Z) > 0.008
		self._isMovingInput = hasMoveInput

		local locked = isCharacterCombatLocked(self)

		-- Detecção robusta de estado aéreo vs chão (evita flicker de Falling em degraus/rampas)
		local humState = self.Humanoid:GetState()
		local isHumJumping = humState == Enum.HumanoidStateType.Jumping
		local isHumFreefall = humState == Enum.HumanoidStateType.Freefall
		local floorContact = self.Humanoid.FloorMaterial ~= Enum.Material.Air

		if floorContact and not isHumJumping then
			self._lastGroundedAt = now
		end

		local airborneNow: boolean
		if isHumJumping then
			airborneNow = true
		elseif isHumFreefall then
			airborneNow = (vertVel < cfg.FallVelocityThreshold) or ((now - self._lastGroundedAt) > cfg.CoyoteGroundGrace)
		else
			airborneNow = false
		end
		self._isAirborne = airborneNow

		-- Arbitragem limpa com combate: pausa tracks de locomoção ao entrar em combate e retoma suave ao sair
		if locked then
			if not self._wasLocked then
				self._wasLocked = true
				if self.DriveNativeTracks then
					stopActiveLocomotionTrack(self, 0.08)
				end
			end
		elseif self._wasLocked then
			self._wasLocked = false
			if self.DriveNativeTracks then
				applyNativeLocomotionTrack(self, nil, self.State, 0.14)
			end
		end

		-- Avaliação da Máquina de Estados (Idle / Walking / Running / Jumping / Falling / Landing)
		local nextState: LocomotionState = self.State

		if airborneNow then
			if not self._wasAirborne then
				self._wasAirborne = true
				self._peakFallSpeed = math.min(0, vertVel)
				if isHumJumping or vertVel >= cfg.JumpAscendVelocity then
					self._jumpStartAt = now
					nextState = "Jumping"
				else
					self._fallStartAt = now
					nextState = "Falling"
				end
			else
				self._peakFallSpeed = math.min(self._peakFallSpeed, vertVel)
				if self.State == "Jumping" then
					if vertVel <= cfg.FallVelocityThreshold then
						nextState = "Falling"
					end
				elseif self.State == "Falling" then
					-- Suporta impulsos no ar (ex.: Double Jump ou mola) reiniciando Jumping limpo
					if isHumJumping or vertVel > 18.0 then
						self._jumpStartAt = now
						self._peakFallSpeed = 0
						nextState = "Jumping"
					end
				else
					nextState = if isHumJumping or vertVel >= cfg.JumpAscendVelocity then "Jumping" else "Falling"
				end
			end
		else
			-- Acabou de tocar o solo vindo do ar?
			if self._wasAirborne then
				self._wasAirborne = false
				local impactSpeed = self._peakFallSpeed
				self._peakFallSpeed = 0
				if impactSpeed <= cfg.MinLandingFallSpeed then
					local fallSpan = math.max(1, math.abs(cfg.HardLandingFallSpeed) - math.abs(cfg.MinLandingFallSpeed))
					local strength = math.clamp((math.abs(impactSpeed) - math.abs(cfg.MinLandingFallSpeed)) / fallSpan, 0.25, 1.0)
					self._landingStartAt = now
					self._landingStrength = strength
					self._landingDuration = cfg.LandingDurationMin + (cfg.LandingDurationMax - cfg.LandingDurationMin) * strength
					nextState = "Landing"
				end
			end

			if nextState == "Landing" then
				local landProg = if self._landingDuration > 0.001
					then math.clamp((now - self._landingStartAt) / self._landingDuration, 0, 1)
					else 1
				local wantsEarlyMoveExit = hasMoveInput
					and self._smoothedFlatSpeed > cfg.MoveEnterSpeed
					and landProg >= cfg.LandingMoveExitFraction
				if landProg >= 1.0 or wantsEarlyMoveExit then
					-- Sai suavemente do Landing direto para Idle, Walking ou Running
					if self._smoothedFlatSpeed >= cfg.RunEnterSpeed or (isSprintingHint == true and self._smoothedFlatSpeed >= 15.2 and hasMoveInput) then
						nextState = "Running"
					elseif self._smoothedFlatSpeed >= cfg.MoveEnterSpeed or hasMoveInput then
						nextState = "Walking"
					else
						nextState = "Idle"
					end
				end
			else
				-- Estados de solo com histerese (sem alternância tremida nos limiares)
				local spd = self._smoothedFlatSpeed
				if self.State == "Running" then
					if spd < cfg.MoveExitSpeed and not hasMoveInput then
						nextState = "Idle"
					elseif spd < cfg.RunExitSpeed and not (isSprintingHint == true and hasMoveInput and spd > 14.5) then
						nextState = "Walking"
					else
						nextState = "Running"
					end
				elseif self.State == "Walking" then
					if spd < cfg.MoveExitSpeed and not hasMoveInput then
						nextState = "Idle"
					elseif spd >= cfg.RunEnterSpeed or (isSprintingHint == true and hasMoveInput and spd >= 16.0) then
						nextState = "Running"
					else
						nextState = "Walking"
					end
				else
					-- Saindo de Idle / Jumping / Falling direto para solo
					if spd >= cfg.RunEnterSpeed or (isSprintingHint == true and hasMoveInput and spd >= 16.0) then
						nextState = "Running"
					elseif spd >= cfg.MoveEnterSpeed or (hasMoveInput and spd > 0.25) then
						nextState = "Walking"
					else
						nextState = "Idle"
					end
				end
			end
		end

		if nextState ~= self.State then
			transitionState(self, nextState, now, locked)
		elseif not locked then
			syncActiveTrackSpeed(self)
		end

		return updateSnapshot(self, now, locked)
	end

	function self:Destroy()
		if self._destroyed then
			return
		end
		self._destroyed = true

		for _, conn in self._connections do
			if conn.Connected then
				conn:Disconnect()
			end
		end
		table.clear(self._connections)
		table.clear(self._listeners)

		stopActiveLocomotionTrack(self, 0.05)
		for state, track in self._tracks do
			if track.IsPlaying then
				track:Stop(0.05)
			end
			track:Destroy()
			self._tracks[state] = nil
		end
		for ch, track in self._channelTracks do
			if track.IsPlaying then
				track:Stop(0.05)
			end
			track:Destroy()
			self._channelTracks[ch] = nil
		end
		if registry[character] == self then
			registry[character] = nil
		end
	end

	-- Ouve mudanças de personagem e edições ao vivo dos objetos Animation no Studio
	table.insert(self._connections, character:GetAttributeChangedSignal("CharacterId"):Connect(function()
		if not self._destroyed and self.DriveNativeTracks then
			loadLocomotionTracks(self)
		end
	end))

	table.insert(self._connections, humanoid.StateChanged:Connect(function(_oldState: Enum.HumanoidStateType, newState: Enum.HumanoidStateType)
		if self._destroyed then
			return
		end
		if newState == Enum.HumanoidStateType.Jumping then
			self:NotifyJumpImpulse(os.clock())
		end
	end))

	if driveNative then
		local function watchMovementFolder(moveFolder: Folder)
			for _, child in moveFolder:GetChildren() do
				if child:IsA("Animation") then
					table.insert(self._connections, child:GetPropertyChangedSignal("AnimationId"):Connect(function()
						if not self._destroyed then
							loadLocomotionTracks(self)
						end
					end))
				end
			end
			table.insert(self._connections, moveFolder.ChildAdded:Connect(function(child: Instance)
				if self._destroyed or not child:IsA("Animation") then
					return
				end
				loadLocomotionTracks(self)
				table.insert(self._connections, child:GetPropertyChangedSignal("AnimationId"):Connect(function()
					if not self._destroyed then
						loadLocomotionTracks(self)
					end
				end))
			end))
		end

		local moveFolder = getMovementFolder()
		if moveFolder then
			watchMovementFolder(moveFolder)
		else
			table.insert(self._connections, ReplicatedStorage.ChildAdded:Connect(function(child: Instance)
				if self._destroyed or child.Name ~= "Animations" then
					return
				end
				task.defer(function()
					if self._destroyed then
						return
					end
					local foundMove = getMovementFolder()
					if foundMove then
						watchMovementFolder(foundMove)
						loadLocomotionTracks(self)
					end
				end)
			end))
		end
		loadLocomotionTracks(self)
	end

	table.insert(self._connections, character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			self:Destroy()
		end
	end))

	registry[character] = self
	return self
end

function AnimationController.Bind(character: Model, options: BindOptions?): ControllerInstance?
	local existing = registry[character]
	if existing and not existing._destroyed then
		-- Se já estava vinculado em modo observador e agora o dono local pediu DriveNativeTracks, promove limpo
		if options and options.DriveNativeTracks == true and not existing.DriveNativeTracks then
			existing:Destroy()
		else
			return existing
		end
	end
	return createController(character, options)
end

function AnimationController.Get(character: Model): ControllerInstance?
	local found = registry[character]
	if found and not found._destroyed then
		return found
	end
	return nil
end

function AnimationController.Unbind(character: Model)
	local existing = registry[character]
	if existing then
		existing:Destroy()
	end
end

function AnimationController.HasActiveNativeTrack(character: Model): boolean
	local found = registry[character]
	if found and not found._destroyed then
		return found:HasActiveNativeLocomotionTrack()
	end
	return false
end

return AnimationController
