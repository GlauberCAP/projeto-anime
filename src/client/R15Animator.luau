--!strict

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Modules = Shared:WaitForChild("Modules")
local Constants = require(Shared:WaitForChild("Constants"))
local GrabPaths = require(Shared:WaitForChild("GrabPaths"))
local AnimationPacks = require(Shared:WaitForChild("AnimationPacks"))
local CharacterRegistry = require(Shared:WaitForChild("Characters"))
local MovementAnimationConfig = require(Modules:WaitForChild("MovementAnimationConfig"))
local AnimationController = require(Modules:WaitForChild("AnimationController"))
local BiomechanicsIK = require(Modules:WaitForChild("BiomechanicsIK"))

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))
local NatsuVFX = require(script.Parent:WaitForChild("NatsuVFX"))
local YujiVFX = require(script.Parent:WaitForChild("YujiVFX"))
local AstaVFX = require(script.Parent:WaitForChild("AstaVFX"))
local GokuVFX = require(script.Parent:WaitForChild("GokuVFX"))
local NarutoVFX = require(script.Parent:WaitForChild("NarutoVFX"))
local IchigoVFX = require(script.Parent:WaitForChild("IchigoVFX"))
local LuffyVFX = require(script.Parent:WaitForChild("LuffyVFX"))
local JotaroVFX = require(script.Parent:WaitForChild("JotaroVFX"))
local GonVFX = require(script.Parent:WaitForChild("GonVFX"))
local SasukeVFX = require(script.Parent:WaitForChild("SasukeVFX"))

local R15Animator = {}

local JOINT_SPECS = {
	{ Key = "Root", Part = "LowerTorso", Motor = "Root" },
	{ Key = "Waist", Part = "UpperTorso", Motor = "Waist" },
	{ Key = "Neck", Part = "Head", Motor = "Neck" },
	{ Key = "RightShoulder", Part = "RightUpperArm", Motor = "RightShoulder" },
	{ Key = "RightElbow", Part = "RightLowerArm", Motor = "RightElbow" },
	{ Key = "RightWrist", Part = "RightHand", Motor = "RightWrist" },
	{ Key = "LeftShoulder", Part = "LeftUpperArm", Motor = "LeftShoulder" },
	{ Key = "LeftElbow", Part = "LeftLowerArm", Motor = "LeftElbow" },
	{ Key = "LeftWrist", Part = "LeftHand", Motor = "LeftWrist" },
	{ Key = "RightHip", Part = "RightUpperLeg", Motor = "RightHip" },
	{ Key = "RightKnee", Part = "RightLowerLeg", Motor = "RightKnee" },
	{ Key = "RightAnkle", Part = "RightFoot", Motor = "RightAnkle" },
	{ Key = "LeftHip", Part = "LeftUpperLeg", Motor = "LeftHip" },
	{ Key = "LeftKnee", Part = "LeftLowerLeg", Motor = "LeftKnee" },
	{ Key = "LeftAnkle", Part = "LeftFoot", Motor = "LeftAnkle" },
}

type JointInstance = Instance

type TrackedRig = {
	Character: Model,
	Humanoid: Humanoid,
	RootPart: BasePart,
	Animator: Animator?,
	Config: any,
	Pack: any,
	Joints: { [string]: JointInstance },
	JointCount: number,
	LastPose: { [string]: CFrame },
	WorkPose: { [string]: CFrame },
	ScratchPoseA: { [string]: CFrame },
	ScratchPoseB: { [string]: CFrame },
	ScratchPoseC: { [string]: CFrame },
	ExitFromPose: { [string]: CFrame },
	ExitBlendStart: number,
	ExitBlendEnd: number,
	ActionStartPose: { [string]: CFrame }?,
	Tracks: { [string]: AnimationTrack },
	ActionName: string?,
	ActionEnd: number,
	ActionDuration: number,
	HitstopEnd: number,
	HitstopFreezeAt: number,
	ComboStep: number,
	M1Variant: string,
	DashDirection: string,
	DoubleJumpDirection: string,
	WallHopSide: string,
	ParryIsSword: boolean,
	SkillId: string,
	SkillWindup: number,
	SkillAimPitch: number,
	SkillStopped: boolean,
	RasenganActiveUntil: number?,
	ChidoriActiveUntil: number?,
	GuardBrokenEnd: number,
	HitReactionKind: string?,
	HitReactionStart: number,
	HitReactionEnd: number,
	UpperOverlayKind: string?,
	UpperOverlayStart: number,
	UpperOverlayEnd: number,
	UpperOverlayDuration: number,
	KiChargeOverlayUntil: number?,
	GrabOriginCF: CFrame?,
	VictimStartCF: CFrame?,
	GrabTotalDuration: number?,
	GrabDropY: number?,
	GrabStartedAt: number,
	GrabSawLock: boolean,
	DodgeEnd: number?,
	DodgeDuration: number?,
	DodgeSide: string?,
	DodgeStyle: string?,
	LocoPhase: number,
	CyclePhase: number,
	RunAlphaSmoothed: number,
	SmoothedAccel: number,
	GroundPitchRad: number,
	LastGroundProbeAt: number,
	RigDims: BiomechanicsIK.RigDimensions?,
	PrevLocoState: string,
	LocoBlendFrom: { [string]: CFrame },
	LocoBlendStart: number,
	LocoBlendEnd: number,
	TurnShufflePhase: number,
	SmoothedLocalDir: Vector3,
	SmoothedFlatSpeed: number,
	PrevFlatSpeed: number,
	PrevYaw: number,
	SmoothedYawRate: number,
	WasAirborne: boolean,
	PeakFallSpeed: number,
	LandStart: number,
	LandStrength: number,
	StopPlantStart: number,
	StopPlantStrength: number,
	RunningSound: Sound?,
	DefaultRunningVolume: number,
	LoggedCount: boolean,
}

local rigs: { [Model]: TrackedRig } = {}

local function isAnimJoint(inst: Instance?): boolean
	return inst ~= nil and (inst:IsA("AnimationConstraint") or inst:IsA("Motor6D"))
end

local function refreshRigPackCache(rig: TrackedRig)
	local charId = (rig.Character:GetAttribute("CharacterId") :: string?) or "Natsu"
	local cfg = CharacterRegistry.Get(charId)
	rig.Config = cfg
	if cfg and cfg.AnimationPack and AnimationPacks[cfg.AnimationPack] then
		rig.Pack = AnimationPacks[cfg.AnimationPack]
	else
		rig.Pack = AnimationPacks.BrawlerBase
	end
end

local function getCharacterConfig(character: Model): any
	local rig = rigs[character]
	if rig and rig.Config then
		return rig.Config
	end
	local charId = (character:GetAttribute("CharacterId") :: string?) or "Natsu"
	return CharacterRegistry.Get(charId)
end

local function getPackForCharacter(character: Model): any
	local rig = rigs[character]
	if rig and rig.Pack then
		return rig.Pack
	end
	local config = getCharacterConfig(character)
	if config and config.AnimationPack and AnimationPacks[config.AnimationPack] then
		return AnimationPacks[config.AnimationPack]
	end
	return AnimationPacks.BrawlerBase
end

local function refreshJoints(rig: TrackedRig)
	local count = 0
	for _, spec in JOINT_SPECS do
		local existing = rig.Joints[spec.Key]
		if existing and existing.Parent then
			count += 1
			continue
		end

		local part = rig.Character:FindFirstChild(spec.Part)
		local joint: Instance? = if part then part:FindFirstChild(spec.Motor) else nil
		if not isAnimJoint(joint) and part then
			joint = part:FindFirstChildWhichIsA("AnimationConstraint") or part:FindFirstChildOfClass("Motor6D")
		end
		if not isAnimJoint(joint) then
			local found = rig.Character:FindFirstChild(spec.Motor, true)
			if isAnimJoint(found) then
				joint = found
			end
		end

		if isAnimJoint(joint) then
			rig.Joints[spec.Key] = joint :: JointInstance
			count += 1
		end
	end
	rig.JointCount = count

	if count >= 12 then
		rig.RigDims = BiomechanicsIK.MeasureRigDimensions(rig.Character, rig.Humanoid, rig.RootPart, rig.Joints)
	end

	if not rig.LoggedCount and count > 0 then
		rig.LoggedCount = true
		local sample = rig.Joints.Waist or rig.Joints.RightShoulder
		local kind = if sample then sample.ClassName else "Unknown"
		print(("[R15Animator] %s bound (%d/15 joints, type: %s)"):format(rig.Character.Name, count, kind))
	end
end

local function playDoubleJumpSound(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local nativeJump = root:FindFirstChild("Jumping")
	if nativeJump and nativeJump:IsA("Sound") then
		nativeJump:Play()
		return
	end

	local jump = Instance.new("Sound")
	jump.Name = "DoubleJumpSFX"
	jump.SoundId = Constants.Sounds.DoubleJump
	jump.Volume = 0.65
	jump.PlaybackSpeed = 1
	jump.RollOffMaxDistance = 80
	jump.Parent = root
	jump:Play()
	Debris:AddItem(jump, 1.0)
end

local function spawnGuardBreakStarsVFX(target: Model, duration: number)
	local head = (target:FindFirstChild("Head") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not head then
		return
	end

	local starParts: { Part } = {}
	local starCount = 4

	for _ = 1, starCount do
		local starHolder = Instance.new("Part")
		starHolder.Name = "GuardBreakStar"
		starHolder.Size = Vector3.new(0.2, 0.2, 0.2)
		starHolder.Anchored = true
		starHolder.CanCollide = false
		starHolder.CanQuery = false
		starHolder.CanTouch = false
		starHolder.CastShadow = false
		starHolder.Transparency = 1
		starHolder.Parent = Workspace

		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(32, 32)
		gui.AlwaysOnTop = true
		gui.Adornee = starHolder
		gui.Parent = starHolder

		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "★"
		label.TextColor3 = Color3.fromRGB(255, 225, 65)
		label.TextStrokeColor3 = Color3.fromRGB(40, 20, 0)
		label.TextStrokeTransparency = 0.1
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.Parent = gui

		table.insert(starParts, starHolder)
	end

	local startClock = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local nowClock = os.clock()
		local elapsed = nowClock - startClock
		local rig = rigs[target]
		local guardBreakEnded = (rig ~= nil and nowClock >= rig.GuardBrokenEnd)
			or target:GetAttribute("SurfacePinned") == true
		if elapsed >= duration or guardBreakEnded or not target.Parent or not head.Parent then
			conn:Disconnect()
			for _, p in starParts do
				p:Destroy()
			end
			return
		end

		local center = head.Position + Vector3.new(0, 1.15, 0)
		local radius = 1.45
		for idx, star in starParts do
			local angle = elapsed * 5.2 + ((idx - 1) * (math.pi * 2 / starCount))
			star.Position = center + Vector3.new(math.cos(angle) * radius, math.sin(elapsed * 8 + idx) * 0.1, math.sin(angle) * radius)
		end
	end)
end

local function getOrLoadTrack(rig: TrackedRig, key: string, animId: string): AnimationTrack?
	if animId == "" then
		return nil
	end
	if rig.Tracks[key] then
		return rig.Tracks[key]
	end

	local animator = rig.Animator
	if not animator then
		animator = rig.Humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = rig.Humanoid
		end
		rig.Animator = animator
	end

	local anim = Instance.new("Animation")
	anim.AnimationId = animId
	local track = animator:LoadAnimation(anim)
	rig.Tracks[key] = track
	return track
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

local function getHorizontalYaw(rootCF: CFrame, fallbackYaw: number): number
	local flatLook = Vector3.new(rootCF.LookVector.X, 0, rootCF.LookVector.Z)
	if flatLook.Magnitude > 0.05 then
		local u = flatLook.Unit
		return math.atan2(-u.X, -u.Z)
	end
	return fallbackYaw
end

local function resetRigLocomotionBasis(rig: TrackedRig)
	if rig.RootPart.Parent then
		rig.PrevYaw = getHorizontalYaw(rig.RootPart.CFrame, rig.PrevYaw)
	end
	rig.SmoothedYawRate = 0
	rig.PrevFlatSpeed = 0
	rig.PeakFallSpeed = 0
	rig.WasAirborne = false
	rig.StopPlantStrength = 0
	local moveDir = rig.Humanoid.MoveDirection
	local flatMove = Vector3.new(moveDir.X, 0, moveDir.Z)
	if flatMove.Magnitude > 0.08 and rig.RootPart.Parent then
		local localDir = toHorizontalLocal(rig.RootPart.CFrame, flatMove.Unit)
		local flatLocal = Vector3.new(localDir.X, 0, localDir.Z)
		if flatLocal.Magnitude > 0.05 then
			rig.SmoothedLocalDir = flatLocal.Unit
			return
		end
	end
	rig.SmoothedLocalDir = Vector3.new(0, 0, -1)
end

local function clearRigActionsForPin(rig: TrackedRig)
	rig.ActionName = nil
	rig.ActionStartPose = nil
	rig.GrabOriginCF = nil
	rig.VictimStartCF = nil
	rig.GrabTotalDuration = nil
	rig.GrabDropY = nil
	rig.GrabSawLock = false
	rig.ActionEnd = 0
	rig.ExitBlendEnd = 0
	rig.LocoBlendEnd = 0
	rig.GuardBrokenEnd = 0
	rig.HitReactionKind = nil
	rig.HitReactionStart = 0
	rig.HitReactionEnd = 0
	rig.LandStrength = 0
	rig.StopPlantStrength = 0
end

local function beginExitCrossfade(rig: TrackedRig, now: number, duration: number)
	for _, spec in JOINT_SPECS do
		local k = spec.Key
		rig.ExitFromPose[k] = rig.LastPose[k] or CFrame.identity
	end
	rig.ExitBlendStart = now
	rig.ExitBlendEnd = now + duration
	rig.LocoBlendEnd = 0
end

local function endRigGrabAction(rig: TrackedRig, now: number)
	beginExitCrossfade(rig, now, 0.12)
	rig.ActionName = nil
	rig.ActionStartPose = nil
	rig.GrabOriginCF = nil
	rig.VictimStartCF = nil
	rig.GrabTotalDuration = nil
	rig.GrabDropY = nil
	rig.GrabSawLock = false
	rig.ActionEnd = 0
	resetRigLocomotionBasis(rig)
end

local activeFaceControlLoops: { [FaceControls]: boolean } = {}

local function startDynamicHeadBlink(character: Model, fc: FaceControls)
	if activeFaceControlLoops[fc] then
		return
	end
	activeFaceControlLoops[fc] = true

	task.spawn(function()
		while character.Parent and fc.Parent do
			local isAwk = character:GetAttribute("Awakened") == true
			pcall(function()
				local ctrl: any = fc
				ctrl.BrowLowererL = if isAwk then 0.28 else 0
				ctrl.BrowLowererR = if isAwk then 0.28 else 0
				ctrl.LeftEyeClosed = 0
				ctrl.RightEyeClosed = 0
			end)
			task.wait(2.4 + math.random() * 2.2)
			if not character.Parent or not fc.Parent then
				break
			end
			pcall(function()
				local ctrl: any = fc
				ctrl.LeftEyeClosed = 1
				ctrl.RightEyeClosed = 1
			end)
			task.wait(0.09)
			pcall(function()
				local ctrl: any = fc
				ctrl.LeftEyeClosed = 0
				ctrl.RightEyeClosed = 0
			end)
		end
		activeFaceControlLoops[fc] = nil
	end)
end

function R15Animator.BindCharacter(character: Model)
	if rigs[character] then
		refreshJoints(rigs[character])
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local isR15 = humanoid ~= nil
		and (humanoid.RigType == Enum.HumanoidRigType.R15 or character:FindFirstChild("UpperTorso") ~= nil)
	if not humanoid or not root or not isR15 then
		return
	end

	local animateScript = character:FindFirstChild("Animate")
	if animateScript and animateScript:IsA("LocalScript") then
		animateScript.Enabled = false
	end

	AnimeVFX.AttachCelOutline(character, Color3.fromRGB(14, 12, 20), 0.32)

	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") and desc:FindFirstAncestorOfClass("Accessory") then
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			desc.Massless = true
		elseif desc:IsA("FaceControls") then
			startDynamicHeadBlink(character, desc)
		end
	end
	character.DescendantAdded:Connect(function(inst: Instance)
		if inst:IsA("BasePart") and inst:FindFirstAncestorOfClass("Accessory") then
			inst.CanCollide = false
			inst.CanQuery = false
			inst.CanTouch = false
			inst.Massless = true
		elseif inst:IsA("Motor6D") or inst:IsA("AnimationConstraint") then
			local existing = rigs[character]
			if existing then
				refreshJoints(existing)
			end
		elseif inst:IsA("FaceControls") then
			startDynamicHeadBlink(character, inst)
		elseif inst:IsA("LocalScript") and inst.Name == "Animate" then
			inst.Enabled = false
		end
	end)

	local initYaw = getHorizontalYaw(root.CFrame, 0)

	local rig: TrackedRig = {
		Character = character,
		Humanoid = humanoid,
		RootPart = root,
		Animator = humanoid:FindFirstChildOfClass("Animator"),
		Config = nil,
		Pack = nil,
		Joints = {},
		JointCount = 0,
		LastPose = {},
		WorkPose = {},
		ScratchPoseA = {},
		ScratchPoseB = {},
		ScratchPoseC = {},
		ExitFromPose = {},
		ExitBlendStart = 0,
		ExitBlendEnd = 0,
		ActionStartPose = nil,
		Tracks = {},
		ActionName = nil,
		ActionEnd = 0,
		ActionDuration = 0.48,
		HitstopEnd = 0,
		HitstopFreezeAt = 0,
		ComboStep = 1,
		M1Variant = "Normal",
		DashDirection = "Forward",
		DoubleJumpDirection = "Forward",
		WallHopSide = "Front",
		ParryIsSword = false,
		SkillId = "",
		SkillWindup = 0.28,
		SkillAimPitch = 0,
		SkillStopped = false,
		GuardBrokenEnd = 0,
		HitReactionKind = nil,
		HitReactionStart = 0,
		HitReactionEnd = 0,
		UpperOverlayKind = nil,
		UpperOverlayStart = 0,
		UpperOverlayEnd = 0,
		UpperOverlayDuration = 0.22,
		KiChargeOverlayUntil = nil,
		GrabOriginCF = nil,
		VictimStartCF = nil,
		GrabTotalDuration = nil,
		GrabDropY = nil,
		GrabStartedAt = 0,
		GrabSawLock = false,
		LocoPhase = 0,
		CyclePhase = 0.02,
		RunAlphaSmoothed = 0,
		SmoothedAccel = 0,
		GroundPitchRad = 0,
		LastGroundProbeAt = 0,
		RigDims = nil,
		PrevLocoState = "Idle",
		LocoBlendFrom = {},
		LocoBlendStart = 0,
		LocoBlendEnd = 0,
		TurnShufflePhase = 0,
		SmoothedLocalDir = Vector3.new(0, 0, -1),
		SmoothedFlatSpeed = 0,
		PrevFlatSpeed = 0,
		PrevYaw = initYaw,
		SmoothedYawRate = 0,
		WasAirborne = false,
		PeakFallSpeed = 0,
		LandStart = 0,
		LandStrength = 0,
		StopPlantStart = 0,
		StopPlantStrength = 0,
		RunningSound = nil,
		DefaultRunningVolume = 0.65,
		LoggedCount = false,
	}
	refreshRigPackCache(rig)
	refreshJoints(rig)
	rigs[character] = rig
	-- Vincula observador de FSM de locomoção (se o jogador local já vinculou com DriveNativeTracks = true, mantém intacto)
	AnimationController.Bind(character, { DriveNativeTracks = false })

	character:GetAttributeChangedSignal("CharacterId"):Connect(function()
		refreshRigPackCache(rig)
	end)

	humanoid:GetPropertyChangedSignal("HipHeight"):Connect(function()
		if rigs[character] == rig and rig.JointCount >= 12 then
			rig.RigDims = BiomechanicsIK.MeasureRigDimensions(rig.Character, rig.Humanoid, rig.RootPart, rig.Joints)
		end
	end)

	character:GetAttributeChangedSignal("GrabLocked"):Connect(function()
		if character:GetAttribute("GrabLocked") == true then
			rig.GrabSawLock = true
		elseif rig.ActionName == "GrabVictim" or rig.ActionName == "GrabAttacker" then
			endRigGrabAction(rig, os.clock())
		else
			resetRigLocomotionBasis(rig)
		end
	end)

	character:GetAttributeChangedSignal("SurfacePinned"):Connect(function()
		if character:GetAttribute("SurfacePinned") == true then
			clearRigActionsForPin(rig)
		else
			resetRigLocomotionBasis(rig)
		end
	end)

	character.Destroying:Connect(function()
		rigs[character] = nil
	end)
end

function R15Animator.TriggerHitstop(character: Model, duration: number)
	local rig = rigs[character]
	if not rig then
		return
	end
	local now = os.clock()
	rig.HitstopFreezeAt = now
	rig.HitstopEnd = now + duration
	rig.ActionEnd += duration

	for _, track in rig.Tracks do
		if track.IsPlaying then
			track:AdjustSpeed(0.05)
			task.delay(duration, function()
				if track.IsPlaying then
					track:AdjustSpeed(1)
				end
			end)
		end
	end
end

function R15Animator.PlayM1(character: Model, comboStep: number, variant: string?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local charId = character:GetAttribute("CharacterId") :: string?
	local config = getCharacterConfig(character)
	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	if charId == "Dummy" then
		local handName = if comboStep == 2
			then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
			elseif comboStep == 4 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
			else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")
		AnimeVFX.AttachLimbTrail(character, handName, Color3.fromRGB(255, 245, 225), Color3.fromRGB(255, 195, 95), if isFinisher then 0.30 else 0.18, 0.55)
	elseif config.VFXStyle == "CursedEnergy" then
		YujiVFX.SpawnM1Energy(character, comboStep)
	elseif config.VFXStyle == "AntiMagic" then
		AstaVFX.SpawnM1AntiMagic(character, comboStep)
	elseif config.VFXStyle == "SaiyanKi" then
		GokuVFX.SpawnM1Ki(character, comboStep)
	elseif config.VFXStyle == "ShinobiChakra" then
		NarutoVFX.SpawnM1Taijutsu(character, comboStep)
	elseif config.VFXStyle == "Reiatsu" then
		IchigoVFX.AttachSwordTrail(character, if isFinisher then 0.56 else 0.34, isFinisher)
		IchigoVFX.SpawnM1Reiatsu(character, comboStep)
	elseif config.VFXStyle == "Rubber" then
		LuffyVFX.SpawnM1Rubber(character, comboStep)
	elseif config.VFXStyle == "StandViolet" then
		JotaroVFX.SpawnM1Stand(character, comboStep)
	elseif config.VFXStyle == "NenAmber" then
		GonVFX.SpawnM1Nen(character, comboStep)
	elseif config.VFXStyle == "UchihaLightning" then
		SasukeVFX.SpawnM1Taijutsu(character, comboStep)
	else
		NatsuVFX.SpawnM1Fire(character, comboStep)
	end

	local slashDelay = if isFinisher then 0.19 else 0.07
	task.delay(slashDelay, function()
		if character.Parent then
			if charId == "Dummy" then
				local dummyRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if dummyRoot then
					AnimeVFX.SpawnCrescentSlash(dummyRoot.CFrame * CFrame.new(0, 0.2, -2.2), 1.0, 3.0, 120, 0.42, Color3.fromRGB(255, 245, 225), Color3.fromRGB(255, 195, 95), 0.15, 24)
				end
			elseif config.VFXStyle == "CursedEnergy" then
				YujiVFX.SpawnSlashVFX(character, comboStep)
			elseif config.VFXStyle == "AntiMagic" then
				AstaVFX.SpawnM1Slash(character, comboStep)
			elseif config.VFXStyle == "SaiyanKi" then
				GokuVFX.SpawnM1Burst(character, comboStep)
			elseif config.VFXStyle == "Reiatsu" then
				IchigoVFX.SpawnM1Slash(character, comboStep)
			elseif config.VFXStyle == "UchihaLightning" then
				SasukeVFX.SpawnM1Slash(character, comboStep)
			elseif config.VFXStyle == "ShinobiChakra" and character:GetAttribute("Awakened") == true then
				NarutoVFX.SpawnKuramaThreeClawSlash(character, comboStep)
			elseif config.VFXStyle == "Fire" or config.VFXStyle == nil then
				NatsuVFX.SpawnM1Slash(character, comboStep)
			end
		end
	end)

	local customId = config.Animations.M1[comboStep] or ""
	local track = getOrLoadTrack(rig, "M1_" .. tostring(comboStep), customId)
	if track then
		track.Priority = Enum.AnimationPriority.Action2
		track:Play(0.05, 1, 1.0)
		return
	end

	local duration = if isFinisher then 0.66 else 0.36
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "M1"
	rig.ComboStep = comboStep
	rig.M1Variant = variant or "Normal"
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration
end

function R15Animator.PlayDash(character: Model, direction: string)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local config = getCharacterConfig(character)
	local accent = if config and config.AccentColor then config.AccentColor else Color3.fromRGB(220, 235, 255)
	AnimeVFX.SpawnShockwaveRing(rig.RootPart.CFrame * CFrame.Angles(math.rad(90), 0, 0), 0.8, 4.4, 0.5, accent, 0.24)
	AnimeVFX.SpawnDustBurst(rig.RootPart.Position - Vector3.new(0, 2.2, 0), Color3.fromRGB(210, 214, 224), 5)
	task.spawn(function()
		for i = 1, 2 do
			if not character.Parent then
				break
			end
			AnimeVFX.SpawnAfterimage(character, accent, 0.20)
			if i < 2 then
				task.wait(0.10)
			end
		end
	end)

	local dir = direction or "Forward"
	local duration = if dir == "Back" then 0.52 else 0.44
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "Dash"
	rig.DashDirection = dir
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration
end

function R15Animator.PlayHitReaction(character: Model, variant: string, duration: number?, cancelCurrentAction: boolean?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end
	local now = os.clock()
	rig.HitReactionKind = variant
	rig.HitReactionStart = now
	rig.HitReactionEnd = now + (duration or 0.28)
	if cancelCurrentAction ~= false and (rig.ActionName == "M1" or rig.ActionName == "Dash") then
		rig.ActionName = nil
		rig.ActionStartPose = nil
	end
end

function R15Animator.PlayEvasive(character: Model, direction: string?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local dir = direction or "Back"
	local duration = Constants.Combat.EvasiveDuration
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "Dash"
	rig.DashDirection = dir
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration
	rig.HitReactionKind = nil
	rig.GuardBrokenEnd = 0

	local config = getCharacterConfig(character)
	local accent = if config and config.AccentColor then config.AccentColor else Color3.fromRGB(165, 235, 255)
	AnimeVFX.SpawnEvasiveBurst(character, accent)
end

function R15Animator.PlayDoubleJump(character: Model, direction: string?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local isKurama = character:GetAttribute("CharacterId") == "Naruto" and character:GetAttribute("Awakened") == true
	local config = getCharacterConfig(character)
	local accent = if isKurama
		then Color3.fromRGB(235, 32, 38)
		elseif config and config.AccentColor then config.AccentColor
		else Color3.fromRGB(255, 200, 120)
	local ringPos = rig.RootPart.Position - Vector3.new(0, 2.2, 0)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(ringPos), 0.7, if isKurama then 6.2 else 5.2, 0.55, accent, 0.26)
	AnimeVFX.SpawnSparkShards(ringPos, if isKurama then 10 else 7, Color3.fromRGB(255, 255, 255), accent, 18, 0.45, -0.25)
	if isKurama then
		AnimeVFX.SpawnFlameTongues(ringPos, 4, Color3.fromRGB(255, 145, 70), accent, 0.45, 5.2, 1.0)
	end
	playDoubleJumpSound(character)

	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "DoubleJump"
	rig.DoubleJumpDirection = direction or "Forward"
	rig.ActionDuration = 0.54
	rig.ActionEnd = os.clock() + 0.54
end

function R15Animator.PlayWallHop(character: Model, wallNormal: Vector3?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local side = "Front"
	if wallNormal and wallNormal.Magnitude > 0.05 and rig.RootPart.Parent then
		local towardWall = -Vector3.new(wallNormal.X, 0, wallNormal.Z)
		if towardWall.Magnitude > 0.05 then
			local localToward = rig.RootPart.CFrame:VectorToObjectSpace(towardWall.Unit)
			if math.abs(localToward.X) > math.abs(localToward.Z) * 1.05 then
				side = if localToward.X > 0 then "Right" else "Left"
			else
				side = if localToward.Z <= 0.25 then "Front" else "Back"
			end
		end
	end

	playDoubleJumpSound(character)
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "WallHop"
	rig.WallHopSide = side
	rig.ActionDuration = 0.48
	rig.ActionEnd = os.clock() + 0.48
end

function R15Animator.PlayParry(character: Model, isSword: boolean?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local swordFlag = isSword == true
	if isSword == nil then
		local cfg = getCharacterConfig(character)
		swordFlag = cfg ~= nil and cfg.AttackSoundStyle == "Slash"
	end

	rig.HitReactionKind = nil
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "Parry"
	rig.ParryIsSword = swordFlag
	rig.ActionDuration = 0.34
	rig.ActionEnd = os.clock() + 0.34
end

function R15Animator.PlaySkill(character: Model, skillId: string, duration: number, windup: number, isJet: boolean?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	-- Arrancada Amaldiçoada do Yuji [4]: aplica trilha sem prender rig.ActionName em "Skill" para manter animação de corrida livre
	if skillId == "CursedSprint" then
		YujiVFX.SpawnDashTrail(character, duration, false)
		return
	end

	rig.SkillStopped = false
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "Skill"
	rig.SkillId = skillId
	rig.SkillWindup = windup
	rig.SkillAimPitch = 0
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration

	local cfg = getCharacterConfig(character)
	if
		skillId ~= "Roar"
		and skillId ~= "FuumaShuriken"
		and skillId ~= "FuumaThrow"
		and skillId ~= "FuumaKick"
		and skillId ~= "FuumaKunai"
		and skillId ~= "SasukeShuriken"
		and skillId ~= "SasukeShotgunThrow"
		and skillId ~= "SasukeFuumaThrow"
		and skillId ~= "SasukeWirePull"
		and skillId ~= "GearSecondAwaken"
		and skillId ~= "KuramaAwaken"
		and skillId ~= "GomuYari"
	then
		local footPos = rig.RootPart.Position - Vector3.new(0, 2.2, 0)
		local accent = if cfg and cfg.AccentColor then cfg.AccentColor else Color3.fromRGB(255, 160, 70)
		AnimeVFX.SpawnDustBurst(footPos, nil, 5)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(footPos), 0.7, 4.4, 0.42, accent, 0.22)
	end

	if skillId == "Roar" then
		NatsuVFX.SpawnRoarFlamethrower(character, windup, duration, function()
			return rig.SkillStopped
		end)
	elseif skillId == "IronFist" then
		NatsuVFX.SpawnIronFistHand(character, duration)
	elseif skillId == "WingAttack" then
		NatsuVFX.SpawnWingAttackWhips(character, duration)
	elseif skillId == "DivergentFist" then
		if character:GetAttribute("SharinganCopyNoCursed") ~= true then
			local handName = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
			YujiVFX.AttachLimbEnergy(character, handName, duration, false)
		else
			local handName = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
			AnimeVFX.AttachLimbTrail(character, handName, Color3.fromRGB(235, 238, 244), Color3.fromRGB(175, 180, 192), duration, 0.48)
		end
	elseif skillId == "ManjiKick" then
		if character:GetAttribute("SharinganCopyNoCursed") ~= true then
			YujiVFX.SpawnManjiKickArc(character)
		elseif rig and rig.RootPart then
			AnimeVFX.SpawnShockwaveRing(rig.RootPart.CFrame * CFrame.Angles(math.rad(90), 0, 0), 0.7, 4.4, 0.36, Color3.fromRGB(225, 228, 235), 0.20)
		end
	elseif skillId == "ManjiDropkick" then
		if character:GetAttribute("SharinganCopyNoCursed") ~= true then
			YujiVFX.SpawnManjiKickArc(character)
			YujiVFX.SpawnDashTrail(character, duration * 0.72, false)
		elseif rig and rig.RootPart then
			AnimeVFX.SpawnDustBurst(rig.RootPart.Position - Vector3.new(0, 2.1, 0), nil, 5)
		end
	elseif skillId == "CursedSprint" then
		if character:GetAttribute("SharinganCopyNoCursed") ~= true then
			YujiVFX.SpawnDashTrail(character, duration, false)
		elseif rig and rig.RootPart then
			AnimeVFX.AttachLimbTrail(character, "LeftFoot", Color3.fromRGB(225, 228, 235), Color3.fromRGB(165, 170, 182), duration, 0.45)
			AnimeVFX.AttachLimbTrail(character, "RightFoot", Color3.fromRGB(225, 228, 235), Color3.fromRGB(165, 170, 182), duration, 0.45)
		end
	elseif skillId == "BlackFlash" then
		local handName = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
		YujiVFX.AttachLimbEnergy(character, handName, duration, true)
	elseif skillId == "BlackHurricane" then
		AstaVFX.SpawnBlackHurricane(character, duration)
	elseif skillId == "BlackSlash" or skillId == "BlackMeteorite" or skillId == "AntiMagicDeflect" then
		AstaVFX.AttachSwordTrail(character, duration, skillId ~= "BlackSlash")
	elseif skillId == "MeteorFlurry" then
		if character:GetAttribute("SharinganCopyNoSpecialVFX") == true then
			local coreCol = Color3.fromRGB(240, 242, 248)
			local edgeCol = Color3.fromRGB(185, 190, 202)
			for _, limb in { "RightHand", "LeftHand", "RightFoot", "LeftFoot" } do
				if character:FindFirstChild(limb) then
					AnimeVFX.AttachLimbTrail(character, limb, coreCol, edgeCol, duration, 0.62)
				end
			end
		else
			local isK = character:GetAttribute("GokuKaioken") == true or character:GetAttribute("Awakened") == true
			local edgeCol = if isK then Color3.fromRGB(255, 42, 55) else Color3.fromRGB(255, 195, 65)
			local coreCol = Color3.fromRGB(255, 245, 200)
			for _, limb in { "RightHand", "LeftHand", "RightFoot", "LeftFoot" } do
				if character:FindFirstChild(limb) then
					AnimeVFX.AttachLimbTrail(character, limb, coreCol, edgeCol, duration, 0.78)
				end
			end
			GokuVFX.SpawnMeteorFlurryAura(character, duration, function()
				return rig.ActionName == "Skill" and rig.SkillId == "MeteorFlurry" and not rig.SkillStopped
			end)
		end
	elseif skillId == "KaiokenAssault" then
		local handName = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
		AnimeVFX.AttachLimbTrail(character, handName, Color3.fromRGB(255, 220, 190), Color3.fromRGB(255, 42, 55), duration, 0.95)
		GokuVFX.SpawnKaiokenDash(character, duration, function()
			return rig.ActionName == "Skill" and rig.SkillId == "KaiokenAssault" and not rig.SkillStopped
		end)
	elseif skillId == "CloneRush" then
		NarutoVFX.SpawnSmokePoof(rig.RootPart.Position, 1.35)
	elseif skillId == "Rasengan" then
		NarutoVFX.SpawnRasenganCharge(character, windup, function()
			return rig.ActionName ~= "Skill" or rig.SkillStopped
		end)
	elseif skillId == "ShunpoStrike" or skillId == "GetsugaTensho" then
		IchigoVFX.AttachSwordTrail(character, duration, skillId ~= "ShunpoStrike")
	elseif skillId == "GetsugaGround" then
		IchigoVFX.SpawnGetsugaGround(character, 0.28, windup, duration)
	elseif skillId == "ShunpoOrbit" then
		IchigoVFX.AttachSwordTrail(character, duration, false)
	elseif skillId == "GomuBazooka" then
		LuffyVFX.SpawnGomuBazookaCharge(character, windup, function()
			return rig.ActionName ~= "Skill" or rig.SkillStopped
		end, isJet)
	elseif skillId == "GomuWhip" then
		LuffyVFX.SpawnGomuWhip(character, windup, duration, 18.5)
	elseif skillId == "JajankenRock" or skillId == "JajankenPaper" then
		local variant = if skillId == "JajankenRock" then "Rock" else "Paper"
		GonVFX.SpawnJajankenCharge(character, windup, variant, function()
			return rig.ActionName ~= "Skill" or rig.SkillStopped
		end)
	elseif skillId == "JajankenScissors" then
		local fwd = if rig.RootPart then rig.RootPart.CFrame.LookVector else Vector3.new(0, 0, -1)
		GonVFX.SpawnJajankenScissors(character, fwd, windup, duration)
	elseif skillId == "FireballJutsu" then
		SasukeVFX.SpawnFireballCharge(character, windup)
	elseif skillId == "Chidori" then
		SasukeVFX.SpawnChidoriCharge(character, windup, function()
			return rig.ActionName ~= "Skill" or rig.SkillStopped
		end)
	end
end

function R15Animator.PlaySkillDashStart(character: Model, skillId: string, duration: number, _critical: boolean?, burstTime: number?)
	local rig = rigs[character]
	if skillId == "IronFist" then
		NatsuVFX.SpawnIronFistDash(character, duration, function()
			return rig == nil or rig.ActionName ~= "SkillImpact"
		end)
	elseif skillId == "DivergentFist" then
		if character:GetAttribute("SharinganCopyNoCursed") ~= true then
			YujiVFX.SpawnDashTrail(character, duration, false)
		elseif rig and rig.RootPart then
			AnimeVFX.SpawnDustBurst(rig.RootPart.Position - Vector3.new(0, 2.2, 0), nil, 4)
		end
	elseif skillId == "BlackFlash" then
		YujiVFX.SpawnDashTrail(character, duration, true)
	elseif skillId == "BlackMeteorite" then
		AstaVFX.SpawnBlackMeteoriteDash(character, duration, function()
			return rig == nil or rig.ActionName ~= "SkillImpact"
		end)
	elseif skillId == "KaiokenAssault" then
		GokuVFX.SpawnKaiokenDash(character, duration, function()
			return rig == nil or rig.ActionName ~= "SkillImpact"
		end)
	elseif skillId == "UzumakiBarrage" then
		NarutoVFX.SpawnUzumakiApproachDash(character, duration, burstTime, function()
			return rig == nil or rig.ActionName ~= "Skill" or rig.SkillStopped
		end)
	elseif skillId == "KuramaRushCombo" then
		NarutoVFX.SpawnKuramaRushDash(character, duration, burstTime or 0.14)
	elseif skillId == "ShishiRendan" then
		if rig and rig.RootPart then
			AnimeVFX.SpawnDustBurst(rig.RootPart.Position - Vector3.new(0, 2.2, 0), nil, 6)
			AnimeVFX.SpawnShockwaveRing(rig.RootPart.CFrame * CFrame.Angles(math.rad(90), 0, 0), 0.9, 5.2, 0.45, Color3.fromRGB(92, 185, 255), 0.20)
		end
	elseif skillId == "ShunpoStrike" then
		IchigoVFX.SpawnShunpoDash(character, duration)
	end
end

function R15Animator.PlaySkillImpact(character: Model, target: Model?, skillId: string, duration: number, blocked: boolean, critical: boolean?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if rig then
		rig.ActionStartPose = table.clone(rig.LastPose)
		rig.ActionName = "SkillImpact"
		rig.SkillId = skillId
		rig.ActionDuration = duration
		rig.ActionEnd = os.clock() + duration
		local hitstopDur = if skillId == "BlackFlash" and critical then 0.14 elseif skillId == "BlackFlash" then 0.10 else 0.085
		R15Animator.TriggerHitstop(character, hitstopDur)
	end

	if target then
		local hitstopDur = if skillId == "BlackFlash" and critical then 0.14 elseif skillId == "BlackFlash" then 0.10 else 0.085
		R15Animator.TriggerHitstop(target, hitstopDur)
		if skillId == "IronFist" and not blocked then
			NatsuVFX.SpawnEnemyFlameTrail(target)
		elseif skillId == "DivergentFist" and not blocked then
			if character:GetAttribute("SharinganCopyNoCursed") ~= true then
				YujiVFX.SpawnDivergentChargeOnTarget(target, 0.38)
			end
		elseif skillId == "BlackFlash" then
			YujiVFX.SpawnBlackFlashBurst(target, critical == true)
		elseif skillId == "BlackMeteorite" and not blocked then
			AstaVFX.SpawnBlackMeteoriteImpact(target)
		elseif skillId == "KaiokenAssault" and not blocked then
			GokuVFX.SpawnM1Burst(character, 5)
		elseif skillId == "Rasengan" and not blocked then
			NarutoVFX.SpawnRasenganImpact(target, character:GetAttribute("Awakened") == true)
		end
	end
end

function R15Animator.PlayAntiMagicSlashWave(startPos: Vector3, aimDir: Vector3, distance: number, duration: number, projId: string?)
	AstaVFX.SpawnAntiMagicSlashWave(startPos, aimDir, distance, duration, projId)
end

function R15Animator.PlayKiShot(startPos: Vector3, aimDir: Vector3, distance: number, duration: number, isKaioken: boolean, projId: string?, isBig: boolean?)
	GokuVFX.SpawnKiShot(startPos, aimDir, distance, duration, isKaioken, projId, isBig)
end

function R15Animator.PlayUtilityMetalThrow(projId: string, isKunai: boolean, startPos: Vector3, aimDir: Vector3, distance: number, duration: number, isRedKyuubi: boolean?)
	if isKunai then
		NarutoVFX.SpawnKunaiProjectile(projId, startPos, aimDir, distance, duration, isRedKyuubi)
	else
		SasukeVFX.SpawnSingleShuriken(projId, startPos, aimDir, distance, duration)
	end
end

function R15Animator.PlayUtilityKiCharge(character: Model, active: boolean, maxHold: number?, isKaioken: boolean?, readyHold: number?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	local now = os.clock()
	if active then
		local dur = maxHold or 3.0
		if rig then
			rig.KiChargeOverlayUntil = now + dur + 0.5
		end
		GokuVFX.StartUtilityKiCharge(character, dur, isKaioken == true, readyHold)
	else
		if rig then
			rig.KiChargeOverlayUntil = nil
		end
		GokuVFX.StopUtilityKiCharge(character)
	end
end

function R15Animator.PlayUpperBodyAction(character: Model, kind: string, duration: number?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end
	local now = os.clock()
	local dur = math.max(0.14, duration or 0.22)
	rig.UpperOverlayKind = kind
	rig.UpperOverlayDuration = dur
	rig.UpperOverlayStart = now
	rig.UpperOverlayEnd = now + dur
end

function R15Animator.PlayAstaDeflect(defender: Model, pos: Vector3, reflected: boolean)
	AstaVFX.SpawnDeflectFlash(defender, pos, reflected)
end

function R15Animator.CancelProjectile(projId: string, hitPos: Vector3?)
	AstaVFX.StopAntiMagicSlashWave(projId, hitPos)
	IchigoVFX.StopGetsugaWave(projId, hitPos)
	GokuVFX.StopKiShot(projId, hitPos)
	GonVFX.StopJajankenPaper(projId, hitPos)
	NarutoVFX.StopFuumaProjectile(projId, hitPos)
	NarutoVFX.StopKunaiProjectile(projId, hitPos)
	SasukeVFX.StopShotgunProjectile(projId, hitPos)
	SasukeVFX.StopFuumaProjectile(projId, hitPos)
	SasukeVFX.DestroyFireballProjectile(projId)
end

function R15Animator.StopKamehamehaCharge(character: Model, aborted: boolean?)
	GokuVFX.StopKamehamehaCharge(character)
	if not aborted then
		return
	end
	local rig = rigs[character]
	if rig and rig.ActionName == "Skill" and rig.SkillId == "Kamehameha" then
		rig.SkillStopped = true
		beginExitCrossfade(rig, os.clock(), 0.10)
		rig.ActionName = nil
		rig.ActionStartPose = nil
	end
end

function R15Animator.PlayKamehamehaCharge(character: Model, maxHold: number)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	GokuVFX.SpawnKamehamehaCharge(character, maxHold, function()
		return rig == nil or rig.SkillStopped or rig.ActionName ~= "Skill" or rig.SkillId ~= "Kamehameha"
	end)
end

function R15Animator.PlayKamehameha(
	character: Model,
	originPos: Vector3,
	aimDir: Vector3,
	chargeTime: number,
	range: number,
	beamDuration: number,
	scaleMult: number?,
	exactDiam: number?,
	wallStopPos: Vector3?,
	wallStopNormal: Vector3?
)
	GokuVFX.StopKamehamehaCharge(character)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if rig then
		local now = os.clock()
		local fireTotal = math.max(0.24, beamDuration) + 0.24
		rig.SkillStopped = false
		rig.ActionStartPose = table.clone(rig.LastPose)
		rig.ActionName = "Skill"
		rig.SkillId = "KamehamehaFire"
		rig.SkillWindup = 0.12
		rig.ActionDuration = fireTotal
		rig.ActionEnd = now + fireTotal
	end
	GokuVFX.SpawnKamehameha(character, originPos, aimDir, chargeTime, range, beamDuration, scaleMult, exactDiam, wallStopPos, wallStopNormal)
end

function R15Animator.PlayKaiokenStart(character: Model, duration: number)
	GokuVFX.StartKaiokenAura(character, duration)
end

function R15Animator.PlaySuperSpeedStart(character: Model, duration: number)
	GokuVFX.StartSuperSpeedMode(character, duration)
end

function R15Animator.PlaySpeedDodge(target: Model, side: string, duration: number, style: string?, suppressVFX: boolean?)
	R15Animator.BindCharacter(target)
	local rig = rigs[target]
	if rig then
		rig.DodgeSide = side
		rig.DodgeStyle = style or "LeanBack"
		rig.DodgeDuration = duration
		rig.DodgeEnd = os.clock() + duration
	end
	if not suppressVFX then
		GokuVFX.SpawnSuperSpeedDodge(target, side, style, duration)
	end
end

function R15Animator.PlaySpiritBomb(character: Model, chargeTime: number, startPos: Vector3, impactPos: Vector3, travelTime: number)
	GokuVFX.SpawnSpiritBomb(character, chargeTime, startPos, impactPos, travelTime)
end

function R15Animator.PlayCloneRush(character: Model, startPos: Vector3, aimDir: Vector3, range: number, duration: number)
	NarutoVFX.SpawnCloneRush(character, startPos, aimDir, range, duration)
end

function R15Animator.PlayRasenganReady(character: Model, duration: number)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if rig then
		if rig.ActionName == "Skill" and rig.SkillId == "Rasengan" then
			rig.ActionName = nil
			rig.ActionStartPose = nil
		end
		rig.RasenganActiveUntil = os.clock() + duration
	end
	local isRed = character:GetAttribute("Awakened") == true
	NarutoVFX.AttachRasenganOrb(character, duration, isRed)
end

function R15Animator.PlayRasenganExpire(character: Model, shrink: boolean)
	local rig = rigs[character]
	if rig then
		rig.RasenganActiveUntil = nil
	end
	NarutoVFX.DismissRasenganOrb(character, shrink)
end

function R15Animator.PlayChidoriReady(character: Model, duration: number)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if rig then
		if rig.ActionName == "Skill" and rig.SkillId == "Chidori" then
			rig.ActionName = nil
			rig.ActionStartPose = nil
		end
		rig.ChidoriActiveUntil = os.clock() + duration
	end
	SasukeVFX.AttachChidoriHand(character, duration)
end

function R15Animator.PlayChidoriExpire(character: Model, shrink: boolean)
	local rig = rigs[character]
	if rig then
		rig.ChidoriActiveUntil = nil
	end
	SasukeVFX.DismissChidoriHand(character, shrink)
end

function R15Animator.PlayChidoriImpact(target: Model, pos: Vector3, aimDir: Vector3)
	SasukeVFX.SpawnChidoriImpact(target, pos, aimDir)
end

function R15Animator.PlaySasukeShotgunStart(
	startPos: Vector3,
	distance: number,
	duration: number,
	items: { { ProjId: string, Origin: Vector3?, Dir: Vector3, IsKunai: boolean } }
)
	SasukeVFX.SpawnShotgunVolley(startPos, distance, duration, items)
end

function R15Animator.StopSasukeShotgunProjectile(projId: string, hitPos: Vector3?)
	SasukeVFX.StopShotgunProjectile(projId, hitPos)
end

function R15Animator.PlaySasukeFuumaStart(projId: string, startPos: Vector3, aimDir: Vector3, distance: number, duration: number)
	SasukeVFX.SpawnFuumaProjectile(projId, startPos, aimDir, distance, duration)
end

function R15Animator.StickSasukeFuumaProjectile(projId: string, target: Model, aimDir: Vector3, duration: number)
	SasukeVFX.StickFuumaProjectile(projId, target, aimDir, duration)
end

function R15Animator.SpawnSasukeFuumaGrindBurst(target: Model, aimDir: Vector3)
	SasukeVFX.SpawnFuumaGrindBurst(target, aimDir)
end

function R15Animator.PlaySasukeFuumaRedirect(
	projId: string,
	attacker: Model,
	originPos: Vector3,
	newDir: Vector3,
	distance: number,
	duration: number
)
	SasukeVFX.RedirectFuumaProjectile(projId, attacker, originPos, newDir, distance, duration)
end

function R15Animator.StopSasukeFuumaProjectile(projId: string, hitPos: Vector3?)
	SasukeVFX.StopFuumaProjectile(projId, hitPos)
end

function R15Animator.PlaySasukeFireballStart(projId: string, startPos: Vector3, aimDir: Vector3, distance: number, duration: number)
	SasukeVFX.SpawnFireballProjectile(projId, startPos, aimDir, distance, duration)
end

function R15Animator.PlaySasukeFireballExplode(projId: string, hitPos: Vector3, radius: number)
	SasukeVFX.SpawnFireballExplode(projId, hitPos, radius)
end

function R15Animator.PlayRasenganSpin(target: Model, duration: number, isRedKyuubi: boolean?)
	R15Animator.BindCharacter(target)
	local rig = rigs[target]
	if rig then
		rig.ActionStartPose = table.clone(rig.LastPose)
		rig.ActionName = "RasenganVictim"
		rig.SkillId = "Rasengan"
		rig.GrabOriginCF = nil
		rig.VictimStartCF = nil
		rig.ActionDuration = duration
		rig.ActionEnd = os.clock() + duration
	end
	NarutoVFX.SpawnRasenganSpinTarget(target, duration, isRedKyuubi)
end

function R15Animator.PlayRasenganWallImpact(
	hitPos: Vector3,
	wallNormal: Vector3,
	wallColor: Color3?,
	wallMaterial: Enum.Material?,
	isRedKyuubi: boolean?
)
	NarutoVFX.SpawnRasenganWallImpact(hitPos, wallNormal, wallColor, wallMaterial, isRedKyuubi)
end

function R15Animator.PlayFuumaDenseSmoke(character: Model, duration: number)
	NarutoVFX.SpawnDenseSmokeScreen(character, duration)
end

function R15Animator.PlayFuumaHandHold(character: Model, duration: number, isRedKyuubi: boolean?)
	NarutoVFX.AttachFuumaHand(character, duration, isRedKyuubi)
end

function R15Animator.PlayFuumaProjectile(
	projId: string,
	startPos: Vector3,
	aimDir: Vector3,
	distance: number,
	duration: number,
	isRedKyuubi: boolean?
)
	NarutoVFX.SpawnFuumaProjectile(projId, startPos, aimDir, distance, duration, isRedKyuubi)
end

function R15Animator.StopFuumaProjectile(projId: string, hitPos: Vector3?)
	NarutoVFX.StopFuumaProjectile(projId, hitPos)
end

function R15Animator.StickFuumaProjectile(
	projId: string,
	target: Model,
	aimDir: Vector3,
	duration: number,
	isRedKyuubi: boolean?
)
	NarutoVFX.StickFuumaProjectile(projId, target, aimDir, duration, isRedKyuubi)
end

function R15Animator.SpawnFuumaGrindBurst(target: Model, aimDir: Vector3, isRedKyuubi: boolean?)
	NarutoVFX.SpawnFuumaGrindBurst(target, aimDir, isRedKyuubi)
end

function R15Animator.PlayFuumaTransform(character: Model, active: boolean, isRedKyuubi: boolean?, playSmoke: boolean?)
	NarutoVFX.SetFuumaTransformed(character, active, isRedKyuubi, playSmoke)
end

function R15Animator.PlayKunaiProjectile(
	projId: string,
	startPos: Vector3,
	aimDir: Vector3,
	distance: number,
	duration: number,
	isRedKyuubi: boolean?
)
	NarutoVFX.SpawnKunaiProjectile(projId, startPos, aimDir, distance, duration, isRedKyuubi)
end

function R15Animator.StopKunaiProjectile(projId: string, hitPos: Vector3?)
	NarutoVFX.StopKunaiProjectile(projId, hitPos)
end

function R15Animator.PlayGetsugaWave(startPos: Vector3, aimDir: Vector3, travelDistance: number, duration: number, bankaiColors: boolean, projId: string?)
	IchigoVFX.SpawnGetsugaWave(startPos, aimDir, travelDistance, duration, bankaiColors, projId)
end

function R15Animator.PlayShunpoBlink(character: Model, vanishPos: Vector3, aimDir: Vector3, vanishDuration: number, noSlash: boolean?)
	IchigoVFX.SpawnShunpoBlink(character, vanishPos, aimDir, vanishDuration, noSlash)
end

function R15Animator.PlayOrbitAfterimage(character: Model, ghostCF: CFrame, targetPos: Vector3, duration: number)
	IchigoVFX.SpawnOrbitAfterimage(character, ghostCF, targetPos, duration)
end

function R15Animator.PlayOrbitStart(character: Model, vanishPos: Vector3, aimDir: Vector3)
	IchigoVFX.StartContinuousOrbitInvis(character, vanishPos, aimDir)
end

function R15Animator.PlayOrbitFlash(character: Model, targetPos: Vector3, visibleDuration: number, afterimageDuration: number)
	IchigoVFX.FlashOrbitVisibleAndClone(character, targetPos, visibleDuration, afterimageDuration)
end

function R15Animator.EndShunpoOrbit(character: Model)
	IchigoVFX.StopContinuousOrbitInvis(character)
end

function R15Animator.PlayGomuPistol(character: Model, aimDir: Vector3, range: number, duration: number, isJet: boolean?)
	local rig = rigs[character]
	if rig and aimDir.Magnitude > 0.05 then
		rig.SkillAimPitch = math.clamp(aimDir.Unit.Y, -0.92, 0.92)
	end
	LuffyVFX.SpawnGomuPistol(character, aimDir, range, duration, isJet)
end

function R15Animator.PlayGomuBazookaDash(character: Model, aimDir: Vector3, duration: number)
	LuffyVFX.SpawnGomuBazookaDash(character, aimDir, duration)
end

function R15Animator.PlayGomuBazookaSlam(character: Model, aimDir: Vector3, duration: number, isJet: boolean?)
	local rig = rigs[character]
	if rig and aimDir.Magnitude > 0.05 then
		rig.SkillAimPitch = math.clamp(aimDir.Unit.Y, -0.92, 0.92)
	end
	LuffyVFX.SpawnGomuBazookaSlam(character, aimDir, duration, isJet)
end

function R15Animator.PlayGomuGatlingWindup(character: Model, windup: number, isStoppedFn: (() -> boolean)?)
	LuffyVFX.SpawnGomuGatlingWindup(character, windup, isStoppedFn)
end

function R15Animator.PlayGomuGatling(character: Model, aimDir: Vector3, duration: number, isJet: boolean?)
	local rig = rigs[character]
	if rig and aimDir.Magnitude > 0.05 then
		rig.SkillAimPitch = math.clamp(aimDir.Unit.Y, -0.92, 0.92)
	end
	LuffyVFX.SpawnGomuGatling(character, aimDir, duration, function(): boolean
		local r = rigs[character]
		return r == nil or r.ActionName ~= "Skill" or r.SkillId ~= "GomuGatling" or r.SkillStopped
	end, isJet)
end

function R15Animator.PlaySoruDash(character: Model, fromPos: Vector3, toPos: Vector3, aimDir: Vector3, vanishDuration: number)
	LuffyVFX.SpawnSoruBlink(character, fromPos, toPos, aimDir, vanishDuration)
end

function R15Animator.PlayGomuYariTele(character: Model, fromPos: Vector3, toPos: Vector3, aimDir: Vector3, hangTime: number)
	LuffyVFX.SpawnGomuYariTele(character, fromPos, toPos, aimDir, hangTime)
end

function R15Animator.PlayGomuYariImpact(character: Model, impactPos: Vector3, floorPos: Vector3, aimDir: Vector3)
	LuffyVFX.SpawnGomuYariImpact(character, impactPos, floorPos, aimDir)
end

function R15Animator.PlayGomuYariStrike(
	character: Model,
	originPos: Vector3,
	impactPos: Vector3,
	floorPos: Vector3,
	aimDir: Vector3,
	duration: number
)
	LuffyVFX.SpawnGomuYariStrike(character, originPos, impactPos, floorPos, aimDir, duration)
end

function R15Animator.PlayBlockSkidSmoke(target: Model, pushDir: Vector3?)
	LuffyVFX.SpawnBlockSkidSmoke(target, pushDir)
end

function R15Animator.PlayGearSecondAwaken(character: Model, duration: number, poseDuration: number?)
	local poseDur = poseDuration or 0.92
	R15Animator.PlaySkill(character, "GearSecondAwaken", poseDur, 0.20)
	LuffyVFX.StartGearSecondMode(character, duration, poseDur)
end

function R15Animator.StopGearSecondAwaken(character: Model)
	LuffyVFX.StopGearSecondMode(character)
end

function R15Animator.PlayKuramaAwaken(character: Model, duration: number, poseDuration: number?)
	local poseDur = poseDuration or 1.05
	R15Animator.PlaySkill(character, "KuramaAwaken", poseDur, 0.22)
	NarutoVFX.StartKuramaCloakMode(character, duration, poseDur)
end

function R15Animator.StopKuramaAwaken(character: Model)
	NarutoVFX.StopKuramaCloakMode(character)
end

function R15Animator.PlaySharinganAwaken(character: Model)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if rig then
		refreshJoints(rig)
	end
	SasukeVFX.SpawnSharinganActivation(character)
end

function R15Animator.PlayStarFinger(character: Model, aimDir: Vector3, range: number, duration: number)
	JotaroVFX.SpawnStarFinger(character, aimDir, range, duration)
end

function R15Animator.PlayStarBreaker(character: Model, aimDir: Vector3, windup: number, totalDuration: number)
	JotaroVFX.SpawnStarBreaker(character, aimDir, windup, totalDuration)
end

function R15Animator.PlayOraBarrageWindup(character: Model, windup: number, isStoppedFn: (() -> boolean)?)
	JotaroVFX.SpawnOraBarrageWindup(character, windup, isStoppedFn)
end

function R15Animator.PlayOraBarrage(character: Model, aimDir: Vector3, duration: number)
	JotaroVFX.SpawnOraBarrage(character, aimDir, duration, function(): boolean
		local r = rigs[character]
		return r == nil or r.ActionName ~= "Skill" or r.SkillId ~= "OraBarrage" or r.SkillStopped
	end)
end

function R15Animator.PlayStarInhale(character: Model, aimDir: Vector3, range: number, duration: number)
	JotaroVFX.SpawnStarInhale(character, aimDir, range, duration)
end

function R15Animator.PlayJajankenRockImpact(pos: Vector3, aimDir: Vector3)
	GonVFX.SpawnJajankenRockImpact(pos, aimDir)
end

function R15Animator.PlayJajankenPaper(projId: string, startPos: Vector3, aimDir: Vector3, distance: number, duration: number)
	GonVFX.SpawnJajankenPaper(projId, startPos, aimDir, distance, duration)
end

function R15Animator.StopJajankenPaper(projId: string, hitPos: Vector3?)
	GonVFX.StopJajankenPaper(projId, hitPos)
end

function R15Animator.PlayFloorFlip(originCF: CFrame, slabColor: Color3, slabMaterial: Enum.Material, distance: number, duration: number)
	GonVFX.SpawnFloorFlip(originCF, slabColor, slabMaterial, distance, duration)
end

function R15Animator.PlayWingWhipFirePatches(patches: { { Pos: Vector3, Normal: Vector3, Radius: number } }, duration: number)
	NatsuVFX.PlayWingWhipFirePatches(patches, duration)
end

function R15Animator.PlayWingGroundFire(
	startPos: Vector3,
	aimDir: Vector3,
	slamPos: Vector3,
	length: number,
	width: number,
	duration: number,
	isGrounded: boolean
)
	NatsuVFX.PlayWingGroundFire(startPos, aimDir, slamPos, length, width, duration, isGrounded)
end

function R15Animator.PlayGuardBreak(character: Model, duration: number)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if rig then
		rig.ActionName = nil
		rig.ActionStartPose = nil
		rig.GuardBrokenEnd = os.clock() + duration
	end
	AnimeVFX.FlashCharacterRim(character, Color3.fromRGB(255, 65, 65), 0.35)
	spawnGuardBreakStarsVFX(character, duration)
end

function R15Animator.StopSkill(character: Model, skillId: string, recovery: number)
	if skillId == "ShunpoOrbit" then
		IchigoVFX.StopContinuousOrbitInvis(character)
	end
	local rig = rigs[character]
	if not rig or rig.ActionName ~= "Skill" or rig.SkillId ~= skillId then
		return
	end

	rig.SkillStopped = true
	local now = os.clock()
	local rec = math.max(0.05, recovery)
	if skillId == "UzumakiBarrage" or skillId == "GomuGatling" or skillId == "OraBarrage" or skillId == "ShishiRendan" or skillId == "KuramaRushCombo" then
		rig.ActionStartPose = table.clone(rig.LastPose)
		rig.ActionDuration = rec
		rig.ActionEnd = now + rec
		return
	end
	local elapsed = math.max(rig.SkillWindup + 0.14, rig.ActionDuration - (rig.ActionEnd - now))
	rig.ActionDuration = elapsed + rec
	rig.ActionEnd = now + rec
end

function R15Animator.PlayGrabCutscene(
	attacker: Model,
	target: Model,
	skillId: string,
	originCF: CFrame,
	victimStartCF: CFrame,
	explosionTime: number,
	duration: number,
	groundDropY: number?
)
	R15Animator.BindCharacter(attacker)
	R15Animator.BindCharacter(target)

	local now = os.clock()
	local attRig = rigs[attacker]
	if attRig then
		attRig.SkillStopped = false
		attRig.ActionStartPose = table.clone(attRig.LastPose)
		attRig.ActionName = "GrabAttacker"
		attRig.SkillId = skillId
		attRig.GrabOriginCF = originCF
		attRig.GrabTotalDuration = duration
		attRig.GrabDropY = groundDropY
		attRig.GrabStartedAt = now
		attRig.GrabSawLock = attacker:GetAttribute("GrabLocked") == true
		attRig.ActionDuration = duration
		attRig.ActionEnd = now + duration
	end

	local tgtRig = rigs[target]
	if tgtRig then
		tgtRig.SkillStopped = false
		tgtRig.GuardBrokenEnd = 0
		tgtRig.ActionStartPose = table.clone(tgtRig.LastPose)
		tgtRig.ActionName = "GrabVictim"
		tgtRig.SkillId = skillId
		tgtRig.GrabOriginCF = originCF
		tgtRig.VictimStartCF = victimStartCF
		tgtRig.GrabTotalDuration = duration
		tgtRig.GrabDropY = groundDropY
		tgtRig.GrabStartedAt = now
		tgtRig.GrabSawLock = target:GetAttribute("GrabLocked") == true
		tgtRig.ActionDuration = explosionTime
		tgtRig.ActionEnd = now + explosionTime
	end

	if skillId == "ExplodingFlameBlade" then
		NatsuVFX.SpawnExplodingFlameBlade(attacker, target, originCF, victimStartCF, explosionTime)
	elseif skillId == "CursedRush" then
		if attacker:GetAttribute("SharinganCopyNoCursed") ~= true then
			YujiVFX.SpawnCursedRushCutscene(attacker, target, originCF, explosionTime)
		end
	elseif skillId == "BlackDivider" then
		AstaVFX.SpawnBlackDividerCutscene(attacker, target, originCF, explosionTime)
	elseif skillId == "UzumakiBarrage" then
		NarutoVFX.SpawnUzumakiCutscene(attacker, target, originCF, duration, groundDropY)
	elseif skillId == "ShishiRendan" then
		SasukeVFX.SpawnShishiRendanCutscene(attacker, target, originCF, duration, groundDropY)
	elseif skillId == "KyuubiFury" then
		NarutoVFX.SpawnKyuubiFuryCutscene(attacker, target, originCF, explosionTime)
	elseif skillId == "TensaGetsuga" then
		IchigoVFX.SpawnTensaGetsugaCutscene(attacker, target, originCF, explosionTime)
	elseif skillId == "KaiokenAssault" then
		GokuVFX.SpawnKaiokenGrabCutscene(attacker, target, originCF, explosionTime, duration, groundDropY)
	elseif skillId == "KuramaRushCombo" then
		NarutoVFX.SpawnKuramaRushCutscene(attacker, target, originCF, duration)
	end
end

local function applyPose(rig: TrackedRig, offsets: { [string]: CFrame }, alpha: number)
	for jointName, joint in rig.Joints do
		if not joint.Parent then
			continue
		end
		local targetOffset = offsets[jointName] or CFrame.identity
		local prevOffset = rig.LastPose[jointName] or CFrame.identity
		local blendedOffset = if alpha >= 1 then targetOffset else prevOffset:Lerp(targetOffset, alpha)
		rig.LastPose[jointName] = blendedOffset
		local animJoint: any = joint
		animJoint.Transform = blendedOffset
	end
end

function R15Animator.ApplySurfacePin(character: Model, pinCF: CFrame?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end
	clearRigActionsForPin(rig)
	if pinCF and rig.RootPart.Parent then
		rig.RootPart.AssemblyLinearVelocity = Vector3.zero
		rig.RootPart.AssemblyAngularVelocity = Vector3.zero
		rig.RootPart.CFrame = pinCF
	end
	applyPose(rig, AnimationPacks.BrawlerBase.SurfacePinned(), 1)
end

local function lerpPoseTables(a: { [string]: CFrame }, b: { [string]: CFrame }, t: number, outPose: { [string]: CFrame }?): { [string]: CFrame }
	local result: { [string]: CFrame } = outPose or {}
	for _, spec in JOINT_SPECS do
		local key = spec.Key
		local cfA = a[key] or CFrame.identity
		local cfB = b[key] or CFrame.identity
		result[key] = cfA:Lerp(cfB, t)
	end
	return result
end

local LOWER_BODY_KEYS = {
	"RightHip",
	"RightKnee",
	"RightAnkle",
	"LeftHip",
	"LeftKnee",
	"LeftAnkle",
}

local UPPER_BODY_KEYS = {
	"Waist",
	"Neck",
	"RightShoulder",
	"RightElbow",
	"RightWrist",
	"LeftShoulder",
	"LeftElbow",
	"LeftWrist",
}

local function copyPoseInto(src: { [string]: CFrame }, dst: { [string]: CFrame }): { [string]: CFrame }
	for _, spec in JOINT_SPECS do
		local k = spec.Key
		dst[k] = src[k] or CFrame.identity
	end
	return dst
end

local function layerUpperOverLower(
	lowerPose: { [string]: CFrame },
	upperPose: { [string]: CFrame },
	rootUpperAlpha: number,
	outPose: { [string]: CFrame }
): { [string]: CFrame }
	local lowerRoot = lowerPose.Root or CFrame.identity
	local upperRoot = upperPose.Root or CFrame.identity
	outPose.Root = lowerRoot:Lerp(upperRoot, rootUpperAlpha)
	for _, k in LOWER_BODY_KEYS do
		outPose[k] = lowerPose[k] or CFrame.identity
	end
	for _, k in UPPER_BODY_KEYS do
		outPose[k] = upperPose[k] or CFrame.identity
	end
	return outPose
end

local function blendLowerBodyInto(
	basePose: { [string]: CFrame },
	legPose: { [string]: CFrame },
	alpha: number,
	outPose: { [string]: CFrame }
): { [string]: CFrame }
	copyPoseInto(basePose, outPose)
	for _, k in LOWER_BODY_KEYS do
		local a = basePose[k] or CFrame.identity
		local b = legPose[k] or CFrame.identity
		outPose[k] = a:Lerp(b, alpha)
	end
	return outPose
end

local function updateRigKinematics(rig: TrackedRig, dt: number, now: number)
	if rig.Character:GetAttribute("GrabLocked") == true
		or rig.ActionName == "GrabVictim"
		or rig.ActionName == "GrabAttacker"
	then
		rig.PrevYaw = getHorizontalYaw(rig.RootPart.CFrame, rig.PrevYaw)
		rig.SmoothedYawRate = 0
		rig.SmoothedFlatSpeed = 0
		rig.PrevFlatSpeed = 0
		rig.WasAirborne = false
		rig.PeakFallSpeed = 0
		return
	end

	local clampedDt = math.clamp(dt, 1 / 240, 0.12)
	local vel = rig.RootPart.AssemblyLinearVelocity
	local flatVel = Vector3.new(vel.X, 0, vel.Z)
	local flatSpeed = flatVel.Magnitude

	-- Calcula aceleração horizontal suavizada (gera inclinação natural ao arrancar e equilíbrio ao frear)
	local rawAccel = math.clamp((flatSpeed - rig.PrevFlatSpeed) / clampedDt, -45, 45)
	rig.SmoothedAccel += (rawAccel - rig.SmoothedAccel) * (1 - math.exp(-clampedDt * 10))

	local spdAlpha = 1 - math.exp(-clampedDt * 20)
	rig.SmoothedFlatSpeed += (flatSpeed - rig.SmoothedFlatSpeed) * spdAlpha

	local humState = rig.Humanoid:GetState()
	local airborne = humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall

	-- Detecta frenagem brusca saindo de corrida para gerar absorção natural nos joelhos
	if not airborne and not rig.ActionName and rig.PrevFlatSpeed > 17.5 and flatSpeed < 5.5 and (rig.PrevFlatSpeed - flatSpeed) > 7.5 then
		rig.StopPlantStart = now
		rig.StopPlantStrength = math.clamp((rig.PrevFlatSpeed - 14) / 18, 0.28, 0.82)
	end
	rig.PrevFlatSpeed = flatSpeed

	-- Atualiza a máquina de estados de locomoção para personagens remotos/NPCs (o jogador local é atualizado pelo MovementController)
	local animCtrl = AnimationController.Get(rig.Character)
	if animCtrl and not animCtrl.DriveNativeTracks then
		animCtrl:Step(clampedDt, now)
	end

	-- Direção local responsiva: prioriza MoveDirection (intenção imediata do jogador no ShiftLock)
	-- e projeta na base horizontal reta (imune a qualquer pitch/roll residual do HumanoidRootPart).
	local moveDir = rig.Humanoid.MoveDirection
	local flatMove = Vector3.new(moveDir.X, 0, moveDir.Z)
	local refWorldDir: Vector3? = if flatMove.Magnitude > 0.08
		then flatMove.Unit
		elseif flatSpeed > 0.55 then flatVel.Unit
		else nil
	if refWorldDir then
		local localDir = toHorizontalLocal(rig.RootPart.CFrame, refWorldDir)
		local flatLocal = Vector3.new(localDir.X, 0, localDir.Z)
		if flatLocal.Magnitude > 0.05 then
			local targetDir = flatLocal.Unit
			local dot = rig.SmoothedLocalDir:Dot(targetDir)
			if dot < -0.82 then
				-- Reversão direta (ex.: W -> S ou A -> D): evita passar pelo vetor nulo no Lerp
				rig.SmoothedLocalDir = targetDir
			else
				local dirAlpha = 1 - math.exp(-clampedDt * 24)
				local nextDir = rig.SmoothedLocalDir:Lerp(targetDir, dirAlpha)
				if nextDir.Magnitude > 0.01 then
					rig.SmoothedLocalDir = nextDir.Unit
				else
					rig.SmoothedLocalDir = targetDir
				end
			end
		end
	end

	-- RunAlpha contínuo e suave (elimina transição brusca entre caminhada e corrida)
	local bBase = AnimationPacks.BrawlerBase
	local targetRunAlpha = bBase.SmoothStep((rig.SmoothedFlatSpeed - 16.5) / 5.5)
	rig.RunAlphaSmoothed += (targetRunAlpha - rig.RunAlphaSmoothed) * (1 - math.exp(-clampedDt * 9.5))

	-- Fase exata de ciclo acoplada à distância geométrica real da passada (velocidade do pé apoiado == 0 no solo!)
	-- Nunca avança o ciclo de caminhada/corrida enquanto o personagem está no ar.
	if not airborne then
		local dims = rig.RigDims
		local cycleDist: number
		if dims and dims.Measured then
			cycleDist = BiomechanicsIK.GetCycleDistance(dims, rig.RunAlphaSmoothed, rig.SmoothedFlatSpeed)
		else
			local mCfg = MovementAnimationConfig.Movement
			cycleDist = (mCfg.WalkStrideDistance + (mCfg.RunStrideDistance - mCfg.WalkStrideDistance) * rig.RunAlphaSmoothed) * 0.55
		end
		if rig.SmoothedFlatSpeed > 0.35 then
			local deltaCycles = (clampedDt * rig.SmoothedFlatSpeed) / math.max(1.5, cycleDist)
			rig.CyclePhase = (rig.CyclePhase + deltaCycles) % 1000
			rig.LocoPhase = (rig.CyclePhase * math.pi * 2) % (math.pi * 200)
		end

		-- Amostra leve da inclinação do terreno sob os pés (rampas/escadas) a cada 60ms
		if (now - rig.LastGroundProbeAt) >= 0.06 then
			rig.LastGroundProbeAt = now
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			local ex: { Instance } = { rig.Character }
			local vfxF = Workspace:FindFirstChild("AnimeVFXFolder")
			local poolF = Workspace:FindFirstChild("AnimeVFXPool")
			if vfxF then
				table.insert(ex, vfxF)
			end
			if poolF then
				table.insert(ex, poolF)
			end
			rp.FilterDescendantsInstances = ex
			rp.RespectCanCollide = true
			local hit = Workspace:Raycast(rig.RootPart.Position, Vector3.new(0, -6.5, 0), rp)
			local targetPitch = 0
			if hit and hit.Normal.Y > 0.55 then
				local localNormal = rig.RootPart.CFrame:VectorToObjectSpace(hit.Normal)
				targetPitch = math.clamp(math.atan2(localNormal.Z, math.max(0.25, localNormal.Y)), math.rad(-22), math.rad(22))
			end
			rig.GroundPitchRad += (targetPitch - rig.GroundPitchRad) * 0.35
		end
	else
		-- No ar, prepara fase limpa de ataque para o primeiro passo após pousar e zera inclinação de rampa
		rig.CyclePhase = 0.02
		rig.GroundPitchRad *= math.exp(-clampedDt * 12)
	end

	-- Velocidade angular (yawRate) para inclinação centrípeta em curvas e pivô de pés parado no ShiftLock
	local yaw = getHorizontalYaw(rig.RootPart.CFrame, rig.PrevYaw)
	local dYaw = math.atan2(math.sin(yaw - rig.PrevYaw), math.cos(yaw - rig.PrevYaw))
	rig.PrevYaw = yaw
	local rawYawRate = math.clamp(dYaw / clampedDt, -10, 10)
	local yawAlpha = 1 - math.exp(-clampedDt * 14)
	rig.SmoothedYawRate += (rawYawRate - rig.SmoothedYawRate) * yawAlpha

	if rig.SmoothedFlatSpeed <= 1.2 and math.abs(rig.SmoothedYawRate) > 0.85 then
		rig.TurnShufflePhase = (rig.TurnShufflePhase + clampedDt * math.min(9.5, math.abs(rig.SmoothedYawRate) * 2.4)) % (math.pi * 200)
	end

	-- Detecta aterrissagem vindo do ar para aplicar compressão dinâmica de pouso nos joelhos/tronco
	if airborne then
		rig.WasAirborne = true
		rig.PeakFallSpeed = math.min(rig.PeakFallSpeed, vel.Y)
	elseif rig.WasAirborne then
		rig.WasAirborne = false
		if rig.PeakFallSpeed < -13.5 then
			rig.LandStart = now
			rig.LandStrength = math.clamp((-rig.PeakFallSpeed - 11.5) / 50, 0.26, 1.0)
		end
		rig.PeakFallSpeed = 0
	end
end

local function isKuramaCloakActive(character: Model): boolean
	return character:GetAttribute("CharacterId") == "Naruto" and character:GetAttribute("Awakened") == true
end

local function getUpperLocomotionStyle(character: Model): string
	local charId = character:GetAttribute("CharacterId")
	if charId == "Naruto" or charId == "Sasuke" then
		return "Shinobi"
	elseif charId == "Asta" or charId == "Ichigo" then
		return "Greatsword"
	elseif charId == "Yuji" then
		return "Parkour"
	end
	return "Standard"
end

local function buildGroundedIdlePose(rig: TrackedRig, pack: any, now: number, outTable: { [string]: CFrame }): { [string]: CFrame }
	local bBase = AnimationPacks.BrawlerBase
	local rawIdle = pack.Idle(rig.Joints, now)
	local out = copyPoseInto(rawIdle, outTable)

	-- Adiciona micro-movimento orgânico vivo (transferência sutil de peso, leve respiração secundária nos ombros/cabeça)
	local sway = math.sin(now * 0.95)
	local microHead = math.sin(now * 0.62)
	local breathLag = math.sin(now * 2.0 - 0.55)
	out.Root = CFrame.new(sway * 0.018, 0, 0) * (out.Root or CFrame.identity) * bBase.AnglesDeg(0, sway * 0.9, -sway * 0.7)
	out.Waist = (out.Waist or CFrame.identity) * bBase.AnglesDeg(breathLag * 0.7, -sway * 0.9, sway * 0.7)
	out.Neck = (out.Neck or CFrame.identity) * bBase.AnglesDeg(-breathLag * 0.6, microHead * 1.8, -sway * 0.3)

	-- Pivô natural de pés quando gira a câmera parado no ShiftLock
	local yawRate = rig.SmoothedYawRate
	if math.abs(yawRate) > 0.95 then
		local turnAmt = math.clamp((math.abs(yawRate) - 0.95) / 5.5, 0, 1)
		local s = math.sin(rig.TurnShufflePhase)
		local c = math.cos(rig.TurnShufflePhase)
		local lagYaw = math.clamp(-yawRate * 1.6, -8, 8)
		out.Waist = (out.Waist or CFrame.identity) * bBase.AnglesDeg(0, lagYaw, 0)
		out.Neck = (out.Neck or CFrame.identity) * bBase.AnglesDeg(0, -lagYaw * 0.75, 0)
		out.RightHip = (out.RightHip or CFrame.identity) * bBase.AnglesDeg(s * 9 * turnAmt, 0, math.max(0, c) * 4 * turnAmt)
		out.RightKnee = (out.RightKnee or CFrame.identity) * bBase.KneeBend(math.max(0, s) * 18 * turnAmt)
		out.LeftHip = (out.LeftHip or CFrame.identity) * bBase.AnglesDeg(-s * 9 * turnAmt, 0, -math.max(0, -c) * 4 * turnAmt)
		out.LeftKnee = (out.LeftKnee or CFrame.identity) * bBase.KneeBend(math.max(0, -s) * 18 * turnAmt)
	end

	-- Resolve contato exato das solas com o chão e nivela tornozelos via FK (elimina flutuação e pés tortos em TODOS os 10 personagens!)
	if rig.RigDims and rig.RigDims.Measured then
		BiomechanicsIK.ApplyGroundContact(rig.RigDims, out, 0.88, rig.GroundPitchRad)
	end
	return out
end

local function computeDirectionalGroundPose(
	rig: TrackedRig,
	pack: any,
	now: number,
	speedOverride: number?
): { [string]: CFrame }
	local bBase = AnimationPacks.BrawlerBase
	local spd = speedOverride or rig.SmoothedFlatSpeed
	local moveAlpha = bBase.SmoothStep((spd - 0.32) / 3.6)

	if isKuramaCloakActive(rig.Character) then
		local kIdle = AnimationPacks.NarutoStyle.GetKuramaIdlePose(rig.Joints, now)
		if moveAlpha <= 0.005 then
			return kIdle
		end
		local kRun = AnimationPacks.NarutoStyle.GetKuramaRunPose(rig.Joints, now, math.max(spd, 24), rig.LocoPhase)
		local strafeComp = rig.SmoothedLocalDir.X
		if math.abs(strafeComp) > 0.12 then
			kRun.Root = (kRun.Root or CFrame.identity) * bBase.AnglesDeg(0, -strafeComp * 16, -strafeComp * 10)
			kRun.Neck = (kRun.Neck or CFrame.identity) * bBase.AnglesDeg(0, strafeComp * 16, strafeComp * 8)
		end
		if moveAlpha < 0.995 then
			return lerpPoseTables(kIdle, kRun, moveAlpha, rig.ScratchPoseB)
		end
		return kRun
	end

	if moveAlpha <= 0.005 then
		return buildGroundedIdlePose(rig, pack, now, rig.ScratchPoseB)
	end

	local dims = rig.RigDims
	if dims and dims.Measured then
		local runAlpha = if speedOverride ~= nil
			then bBase.SmoothStep((spd - 16.5) / 5.5)
			else rig.RunAlphaSmoothed
		local ikPose = BiomechanicsIK.SolveGroundLocomotion(dims, {
			Phase = rig.CyclePhase,
			FlatSpeed = spd,
			RunAlpha = runAlpha,
			MoveDirLocal = rig.SmoothedLocalDir,
			AccelForward = rig.SmoothedAccel,
			YawRate = rig.SmoothedYawRate,
			GroundPitchRad = rig.GroundPitchRad,
			UpperStyle = getUpperLocomotionStyle(rig.Character),
			Now = now,
		}, rig.ScratchPoseA)

		if moveAlpha < 0.995 then
			local idlePose = buildGroundedIdlePose(rig, pack, now, rig.ScratchPoseB)
			return lerpPoseTables(idlePose, ikPose, moveAlpha, rig.ScratchPoseC)
		end
		return ikPose
	end

	-- Fallback seguro caso as dimensões IK ainda não tenham sido medidas
	local runAlpha = rig.RunAlphaSmoothed
	local walkPose = pack.Walk(rig.Joints, now, spd, rig.LocoPhase)
	local fwdPose = if runAlpha <= 0.01
		then walkPose
		elseif runAlpha >= 0.99 then pack.Run(rig.Joints, now, spd, rig.LocoPhase)
		else lerpPoseTables(walkPose, pack.Run(rig.Joints, now, spd, rig.LocoPhase), runAlpha, rig.ScratchPoseA)

	if moveAlpha < 0.995 then
		return lerpPoseTables(pack.Idle(rig.Joints, now), fwdPose, moveAlpha, rig.ScratchPoseB)
	end
	return fwdPose
end

local function applySecondaryBodyMotion(
	rig: TrackedRig,
	basePose: { [string]: CFrame },
	now: number
): { [string]: CFrame }
	local bBase = AnimationPacks.BrawlerBase
	local animCtrl = AnimationController.Get(rig.Character)
	local ikHandlesBanking = rig.RigDims ~= nil and rig.RigDims.Measured and not isKuramaCloakActive(rig.Character)
	local handledByLandingState = animCtrl ~= nil and not isKuramaCloakActive(rig.Character)
	local hasLand = (not handledByLandingState) and (now - rig.LandStart) < 0.24 and rig.LandStrength > 0.01
	local hasStop = (now - rig.StopPlantStart) < 0.20 and rig.StopPlantStrength > 0.01
	local hasBank = (not ikHandlesBanking) and rig.SmoothedFlatSpeed > 3.2 and math.abs(rig.SmoothedYawRate) > 0.14
	if not hasLand and not hasStop and not hasBank then
		return basePose
	end

	local out = copyPoseInto(basePose, rig.ScratchPoseC)

	-- 1. Inclinação centrípeta em curvas (banking proporcional à velocidade e rotação)
	if hasBank then
		local spdFactor = math.clamp(rig.SmoothedFlatSpeed / 24, 0, 1.25)
		local bankDeg = math.clamp(rig.SmoothedYawRate * 1.45 * spdFactor, -9.5, 9.5)
		local leadYaw = math.clamp(rig.SmoothedYawRate * 1.55 * spdFactor, -10, 10)
		out.Root = (out.Root or CFrame.identity) * bBase.AnglesDeg(0, 0, bankDeg * 0.65)
		out.Waist = (out.Waist or CFrame.identity) * bBase.AnglesDeg(0, leadYaw * 0.35, bankDeg * 0.55)
		out.Neck = (out.Neck or CFrame.identity) * bBase.AnglesDeg(0, leadYaw * 0.65, -bankDeg * 0.45)
	end

	-- 2. Absorção elástica de impacto ao pousar no chão (funciona parado ou em corrida contínua)
	if hasLand then
		local u = math.clamp((now - rig.LandStart) / 0.24, 0, 1)
		local env = if u < 0.26
			then bBase.EaseOutCubic(u / 0.26)
			else (1 - bBase.EaseInOutSine((u - 0.26) / 0.74))
		local amp = env * rig.LandStrength
		out.Root = CFrame.new(0, -0.30 * amp, 0) * (out.Root or CFrame.identity) * bBase.AnglesDeg(-6 * amp, 0, 0)
		out.Waist = (out.Waist or CFrame.identity) * bBase.AnglesDeg(-10 * amp, 0, 0)
		out.Neck = (out.Neck or CFrame.identity) * bBase.AnglesDeg(10 * amp, 0, 0)
		out.RightHip = (out.RightHip or CFrame.identity) * bBase.AnglesDeg(22 * amp, 0, 3 * amp)
		out.RightKnee = (out.RightKnee or CFrame.identity) * bBase.KneeBend(36 * amp)
		out.RightAnkle = (out.RightAnkle or CFrame.identity) * bBase.AnglesDeg(12 * amp, 0, 0)
		out.LeftHip = (out.LeftHip or CFrame.identity) * bBase.AnglesDeg(22 * amp, 0, -3 * amp)
		out.LeftKnee = (out.LeftKnee or CFrame.identity) * bBase.KneeBend(36 * amp)
		out.LeftAnkle = (out.LeftAnkle or CFrame.identity) * bBase.AnglesDeg(12 * amp, 0, 0)
		out.RightShoulder = (out.RightShoulder or CFrame.identity) * bBase.AnglesDeg(6 * amp, 0, 10 * amp)
		out.LeftShoulder = (out.LeftShoulder or CFrame.identity) * bBase.AnglesDeg(6 * amp, 0, -10 * amp)
	end

	-- 3. Frenagem atlética ao parar subitamente de correr
	if hasStop then
		local u = math.clamp((now - rig.StopPlantStart) / 0.20, 0, 1)
		local env = if u < 0.28
			then bBase.EaseOutCubic(u / 0.28)
			else (1 - bBase.EaseInOutSine((u - 0.28) / 0.72))
		local amp = env * rig.StopPlantStrength
		out.Root = CFrame.new(0, -0.15 * amp, -0.05 * amp) * (out.Root or CFrame.identity) * bBase.AnglesDeg(4 * amp, 0, 0)
		out.Waist = (out.Waist or CFrame.identity) * bBase.AnglesDeg(-6 * amp, 0, 0)
		out.RightHip = (out.RightHip or CFrame.identity) * bBase.AnglesDeg(14 * amp, 0, 0)
		out.RightKnee = (out.RightKnee or CFrame.identity) * bBase.KneeBend(22 * amp)
		out.LeftHip = (out.LeftHip or CFrame.identity) * bBase.AnglesDeg(10 * amp, 0, 0)
		out.LeftKnee = (out.LeftKnee or CFrame.identity) * bBase.KneeBend(18 * amp)
		if rig.RigDims and rig.RigDims.Measured then
			BiomechanicsIK.ApplyGroundContact(rig.RigDims, out, 0.85, rig.GroundPitchRad)
		end
	end

	return out
end

local function computeLiveRecoveryPose(rig: TrackedRig, pack: any, now: number): { [string]: CFrame }
	local humState = rig.Humanoid:GetState()
	if humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall then
		local vel = rig.RootPart.AssemblyLinearVelocity
		local localFlat = toHorizontalLocal(rig.RootPart.CFrame, Vector3.new(vel.X, 0, vel.Z))
		if isKuramaCloakActive(rig.Character) then
			return AnimationPacks.NarutoStyle.GetKuramaAirPose(rig.Joints, vel.Y, localFlat, now)
		end
		return AnimationPacks.BrawlerBase.GetDynamicAirPose(rig.Joints, vel.Y, localFlat, now)
	end
	return computeDirectionalGroundPose(rig, pack, now)
end

local function computeActionOffsets(rig: TrackedRig, now: number): { [string]: CFrame }?
	if not rig.ActionName then
		return nil
	end
	if rig.ActionName == "GrabAttacker" or rig.ActionName == "GrabVictim" then
		if rig.Character:GetAttribute("GrabLocked") == true then
			rig.GrabSawLock = true
		elseif rig.GrabSawLock or (now - rig.GrabStartedAt) > 0.14 then
			endRigGrabAction(rig, now)
			return nil
		end
	end
	local animClock = now
	if now < rig.HitstopEnd then
		animClock = rig.HitstopFreezeAt
	elseif now >= rig.ActionEnd then
		if rig.ActionName == "GrabAttacker" or rig.ActionName == "GrabVictim" then
			endRigGrabAction(rig, now)
		else
			beginExitCrossfade(rig, now, 0.13)
			rig.ActionName = nil
			rig.ActionStartPose = nil
			rig.GrabOriginCF = nil
		end
		return nil
	end

	local pack = getPackForCharacter(rig.Character)
	local elapsed = rig.ActionDuration - (rig.ActionEnd - animClock)
	local p = math.clamp(elapsed / rig.ActionDuration, 0, 1)

	if rig.ActionName == "GrabAttacker" then
		if rig.SkillId == "ExplodingFlameBlade" then
			return (pack.GetExplodingFlameBladeAttackerPose or AnimationPacks.BrawlerBase.GetExplodingFlameBladeAttackerPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "CursedRush" then
			return (pack.GetCursedRushAttackerPose or AnimationPacks.YujiStyle.GetCursedRushAttackerPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "BlackDivider" then
			return (pack.GetBlackDividerAttackerPose or AnimationPacks.AstaStyle.GetBlackDividerAttackerPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "UzumakiBarrage" then
			local fn = pack.GetUzumakiBarrageAttackerPose or AnimationPacks.NarutoStyle.GetUzumakiBarrageAttackerPose
			local targetPose = fn(rig.Joints, elapsed, rig.GrabTotalDuration)
			if elapsed < 0.09 and rig.ActionStartPose then
				return lerpPoseTables(rig.ActionStartPose, targetPose, pack.EaseOutCubic(elapsed / 0.09), rig.WorkPose)
			end
			return targetPose
		elseif rig.SkillId == "ShishiRendan" then
			local fn = pack.GetShishiRendanAttackerPose or AnimationPacks.SasukeStyle.GetShishiRendanAttackerPose
			local targetPose = fn(rig.Joints, elapsed, rig.GrabTotalDuration)
			if elapsed < 0.09 and rig.ActionStartPose then
				return lerpPoseTables(rig.ActionStartPose, targetPose, pack.EaseOutCubic(elapsed / 0.09), rig.WorkPose)
			end
			return targetPose
		elseif rig.SkillId == "KyuubiFury" then
			return (pack.GetKyuubiFuryAttackerPose or AnimationPacks.NarutoStyle.GetKyuubiFuryAttackerPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "TensaGetsuga" then
			return (pack.GetTensaGetsugaAttackerPose or AnimationPacks.IchigoStyle.GetTensaGetsugaAttackerPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "KaiokenAssault" then
			return (pack.GetKaiokenAssaultAttackerPose or AnimationPacks.GokuStyle.GetKaiokenAssaultAttackerPose)(rig.Joints, elapsed, rig.GrabTotalDuration)
		elseif rig.SkillId == "KuramaRushCombo" then
			local targetPose = AnimationPacks.NarutoStyle.GetKuramaRushAttackerPose(rig.Joints, elapsed, rig.GrabTotalDuration)
			if elapsed < 0.08 and rig.ActionStartPose then
				return lerpPoseTables(rig.ActionStartPose, targetPose, pack.EaseOutCubic(elapsed / 0.08), rig.WorkPose)
			end
			return targetPose
		end
	elseif rig.ActionName == "GrabVictim" then
		if rig.SkillId == "ExplodingFlameBlade" then
			return (pack.GetExplodingFlameBladeVictimPose or AnimationPacks.BrawlerBase.GetExplodingFlameBladeVictimPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "CursedRush" then
			return (pack.GetCursedRushVictimPose or AnimationPacks.YujiStyle.GetCursedRushVictimPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "BlackDivider" then
			return (pack.GetBlackDividerVictimPose or AnimationPacks.AstaStyle.GetBlackDividerVictimPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "UzumakiBarrage" then
			return (pack.GetUzumakiBarrageVictimPose or AnimationPacks.NarutoStyle.GetUzumakiBarrageVictimPose)(rig.Joints, elapsed, rig.GrabTotalDuration)
		elseif rig.SkillId == "ShishiRendan" then
			return (pack.GetShishiRendanVictimPose or AnimationPacks.SasukeStyle.GetShishiRendanVictimPose)(rig.Joints, elapsed, rig.GrabTotalDuration)
		elseif rig.SkillId == "KyuubiFury" then
			return (pack.GetKyuubiFuryVictimPose or AnimationPacks.NarutoStyle.GetKyuubiFuryVictimPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "TensaGetsuga" then
			return (pack.GetTensaGetsugaVictimPose or AnimationPacks.IchigoStyle.GetTensaGetsugaVictimPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "KaiokenAssault" then
			return (pack.GetKaiokenAssaultVictimPose or AnimationPacks.GokuStyle.GetKaiokenAssaultVictimPose)(rig.Joints, elapsed, rig.GrabTotalDuration)
		elseif rig.SkillId == "KuramaRushCombo" then
			return AnimationPacks.NarutoStyle.GetKuramaRushVictimPose(rig.Joints, elapsed, rig.GrabTotalDuration)
		end
	elseif rig.ActionName == "RasenganVictim" then
		return AnimationPacks.NarutoStyle.GetRasenganVictimSpinPose(elapsed)
	end

	if rig.ActionName == "Parry" then
		local bracePose, deflectPose, readyPose = AnimationPacks.BrawlerBase.GetParryKeyframes(rig.Joints, rig.ParryIsSword)
		local startPose = rig.ActionStartPose or bracePose
		if p < 0.16 then
			return lerpPoseTables(startPose, bracePose, pack.EaseOutCubic(p / 0.16), rig.WorkPose)
		elseif p < 0.46 then
			return lerpPoseTables(bracePose, deflectPose, pack.EaseOutQuint((p - 0.16) / 0.30), rig.WorkPose)
		elseif p < 0.76 then
			return lerpPoseTables(deflectPose, readyPose, pack.EaseInOutCubic((p - 0.46) / 0.30), rig.WorkPose)
		else
			local endTarget = if (rig.Character:GetAttribute("State") == Constants.States.Blocking)
				then pack.Block(rig.Joints, animClock)
				else computeLiveRecoveryPose(rig, pack, animClock)
			return lerpPoseTables(readyPose, endTarget, pack.EaseInOutSine((p - 0.76) / 0.24), rig.WorkPose)
		end
	end

	local currentState = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
	if currentState == Constants.States.Blocking and not (rig.ActionName == "Skill" and (rig.SkillId == "GearSecondAwaken" or rig.SkillId == "KuramaAwaken") and elapsed < 0.25) then
		beginExitCrossfade(rig, now, 0.10)
		rig.ActionName = nil
		rig.ActionStartPose = nil
		return nil
	end

	if rig.ActionName == "SkillImpact" then
		local impactPose = pack.GetSkillImpactPose(rig.Joints, rig.SkillId)
		local recPose = computeLiveRecoveryPose(rig, pack, animClock)
		local startPose = rig.ActionStartPose or recPose
		if p < 0.22 then
			return lerpPoseTables(startPose, impactPose, pack.EaseOutCubic(p / 0.22), rig.WorkPose)
		elseif p < 0.72 then
			return impactPose
		else
			return lerpPoseTables(impactPose, recPose, pack.EaseInOutSine((p - 0.72) / 0.28), rig.WorkPose)
		end
	end

	if rig.ActionName == "Skill" then
		local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
		if (state == Constants.States.Stunned or state == Constants.States.Ragdolled) and not ((rig.SkillId == "GearSecondAwaken" or rig.SkillId == "KuramaAwaken") and elapsed < 0.25) then
			beginExitCrossfade(rig, now, 0.08)
			rig.ActionName = nil
			rig.ActionStartPose = nil
			return nil
		end

		if rig.SkillId == "WingAttack" then
			return pack.GetWingAttackPose(rig.Joints, elapsed)
		elseif rig.SkillId == "ManjiKick" then
			return pack.GetManjiKickPose(rig.Joints, elapsed)
		elseif rig.SkillId == "ManjiDropkick" then
			return (pack.GetManjiDropkickPose or pack.GetManjiKickPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "MeteorFlurry" then
			return (pack.GetMeteorFlurryPose or AnimationPacks.GokuStyle.GetMeteorFlurryPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "KaiokenAssault" then
			return (pack.GetKaiokenFlightPose or AnimationPacks.GokuStyle.GetKaiokenFlightPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "GokuExhausted" then
			return (pack.GetExhaustedPose or AnimationPacks.GokuStyle.GetExhaustedPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "Kamehameha" then
			local endPose = computeLiveRecoveryPose(rig, pack, animClock)
			local startPose = rig.ActionStartPose or endPose
			local chargeWind = math.clamp(rig.SkillWindup, 0.08, 0.28)
			local chargePose = (pack.GetKamehamehaChargePose or AnimationPacks.GokuStyle.GetKamehamehaChargePose)(rig.Joints, elapsed)
			if elapsed < chargeWind then
				return lerpPoseTables(startPose, chargePose, pack.EaseOutCubic(elapsed / chargeWind), rig.WorkPose)
			end
			return chargePose
		elseif rig.SkillId == "KamehamehaFire" then
			local endPose = computeLiveRecoveryPose(rig, pack, animClock)
			local startPose = rig.ActionStartPose or endPose
			local thrustDur = math.clamp(rig.SkillWindup, 0.06, 0.18)
			local recStart = math.max(thrustDur + 0.08, rig.ActionDuration - 0.24)
			local firePose = (pack.GetKamehamehaFirePose or AnimationPacks.GokuStyle.GetKamehamehaFirePose)(rig.Joints, elapsed)
			if elapsed < thrustDur then
				return lerpPoseTables(startPose, firePose, pack.EaseOutQuint(elapsed / thrustDur), rig.WorkPose)
			elseif elapsed < recStart then
				return firePose
			else
				local recT = math.clamp((elapsed - recStart) / math.max(0.01, rig.ActionDuration - recStart), 0, 1)
				local _, _, recoveryPose = pack.GetSkillKeyframes(rig.Joints, "Kamehameha", animClock)
				if recT < 0.55 then
					return lerpPoseTables(firePose, recoveryPose, pack.EaseInOutSine(recT / 0.55), rig.WorkPose)
				end
				return lerpPoseTables(recoveryPose, endPose, pack.EaseInOutSine((recT - 0.55) / 0.45), rig.WorkPose)
			end
		elseif rig.SkillId == "BlackFlash" then
			return pack.GetBlackFlashPose(rig.Joints, elapsed, rig.SkillWindup)
		elseif rig.SkillId == "BlackHurricane" then
			return pack.GetBlackHurricanePose(rig.Joints, elapsed, rig.ActionDuration)
		elseif rig.SkillId == "GetsugaGround" then
			return pack.GetGetsugaGroundPose(rig.Joints, elapsed, rig.SkillWindup)
		elseif rig.SkillId == "Rasengan" then
			return (pack.GetRasenganFormPose or AnimationPacks.NarutoStyle.GetRasenganFormPose)(rig.Joints, elapsed, rig.SkillWindup, isKuramaCloakActive(rig.Character))
		elseif rig.SkillId == "KuramaStretchGrab" or rig.SkillId == "KuramaStretchRasengan" then
			return AnimationPacks.NarutoStyle.GetKuramaStretchGrabPose(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration, rig.SkillId == "KuramaStretchRasengan")
		elseif rig.SkillId == "KuramaUndergroundGrab" then
			return AnimationPacks.NarutoStyle.GetKuramaUndergroundPose(rig.Joints, elapsed, rig.SkillWindup, 0.32)
		elseif rig.SkillId == "KuramaRushCombo" then
			if rig.SkillStopped then
				local recPose = computeLiveRecoveryPose(rig, pack, animClock)
				return lerpPoseTables(rig.ActionStartPose or recPose, recPose, pack.EaseInOutSine(p), rig.WorkPose)
			end
			return AnimationPacks.NarutoStyle.GetKuramaRushApproachPose(rig.Joints, animClock, elapsed)
		elseif rig.SkillId == "KuramaRoar" then
			return AnimationPacks.NarutoStyle.GetKuramaRoarPose(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "Chidori" then
			return (pack.GetChidoriFormPose or AnimationPacks.SasukeStyle.GetChidoriFormPose)(rig.Joints, elapsed, rig.SkillWindup)
		elseif rig.SkillId == "FireballJutsu" then
			return (pack.GetFireballPose or AnimationPacks.SasukeStyle.GetFireballPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "FuumaShuriken" then
			return (pack.GetFuumaSealPose or AnimationPacks.NarutoStyle.GetFuumaSealPose)(rig.Joints, elapsed, rig.ActionDuration)
		elseif rig.SkillId == "FuumaThrow" then
			return (pack.GetFuumaThrowPose or AnimationPacks.NarutoStyle.GetFuumaThrowPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "FuumaKick" then
			return (pack.GetFuumaKickPose or AnimationPacks.NarutoStyle.GetFuumaKickPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "FuumaKunai" then
			return (pack.GetFuumaKunaiThrowPose or AnimationPacks.NarutoStyle.GetFuumaKunaiThrowPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "ShunpoOrbit" then
			return pack.GetShunpoOrbitPose(rig.Joints, animClock)
		elseif rig.SkillId == "GomuPistol" then
			return (pack.GetGomuPistolPose or AnimationPacks.LuffyStyle.GetGomuPistolPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration, rig.SkillAimPitch)
		elseif rig.SkillId == "GomuBazooka" then
			return (pack.GetGomuBazookaPose or AnimationPacks.LuffyStyle.GetGomuBazookaPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration, rig.SkillAimPitch)
		elseif rig.SkillId == "GomuGatling" then
			if not rig.SkillStopped and rig.Character:GetAttribute("SkillFreeAim") == true then
				rig.SkillAimPitch = math.clamp(rig.RootPart.CFrame.LookVector.Y, -0.92, 0.92)
			end
			return (pack.GetGomuGatlingPose or AnimationPacks.LuffyStyle.GetGomuGatlingPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration, rig.SkillAimPitch, rig.SkillStopped)
		elseif rig.SkillId == "OraBarrage" then
			return (pack.GetOraBarragePose or AnimationPacks.JotaroStyle.GetOraBarragePose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration, rig.SkillStopped)
		elseif rig.SkillId == "GomuWhip" then
			return (pack.GetGomuWhipPose or AnimationPacks.LuffyStyle.GetGomuWhipPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "GomuYari" then
			return (pack.GetGomuYariPose or AnimationPacks.LuffyStyle.GetGomuYariPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "GearSecondAwaken" then
			return (pack.GetGearSecondTransformPose or AnimationPacks.LuffyStyle.GetGearSecondTransformPose)(rig.Joints, elapsed, rig.ActionDuration)
		elseif rig.SkillId == "KuramaAwaken" then
			return AnimationPacks.NarutoStyle.GetKuramaAwakenPose(rig.Joints, elapsed, rig.ActionDuration)
		elseif rig.SkillId == "UzumakiBarrage" then
			if rig.SkillStopped then
				local recPose = computeLiveRecoveryPose(rig, pack, animClock)
				return lerpPoseTables(rig.ActionStartPose or recPose, recPose, pack.EaseInOutSine(p), rig.WorkPose)
			end
			local approachFn = pack.GetUzumakiApproachPose or AnimationPacks.NarutoStyle.GetUzumakiApproachPose
			return approachFn(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration, animClock)
		elseif rig.SkillId == "ShishiRendan" then
			if rig.SkillStopped then
				local recPose = computeLiveRecoveryPose(rig, pack, animClock)
				return lerpPoseTables(rig.ActionStartPose or recPose, recPose, pack.EaseInOutSine(p), rig.WorkPose)
			end
			local approachFn = pack.GetShishiRendanApproachPose or AnimationPacks.SasukeStyle.GetShishiRendanApproachPose
			return approachFn(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration, animClock)
		elseif rig.SkillId == "BlackMeteorite" then
			local dashPose = pack.GetBlackMeteoriteDashPose(rig.Joints, math.max(0, elapsed - rig.SkillWindup))
			if elapsed < rig.SkillWindup then
				local idlePose = pack.Idle(rig.Joints, animClock)
				local startPose = rig.ActionStartPose or idlePose
				return lerpPoseTables(startPose, dashPose, pack.EaseOutCubic(math.clamp(elapsed / math.max(0.01, rig.SkillWindup), 0, 1)), rig.WorkPose)
			end
			return dashPose
		end

		local prepPose, channelPose, recoveryPose = pack.GetSkillKeyframes(rig.Joints, rig.SkillId, animClock)
		local endPose = computeLiveRecoveryPose(rig, pack, animClock)
		local startPose = rig.ActionStartPose or endPose
		local windup = rig.SkillWindup
		local recoverStart = math.max(windup + 0.14, rig.ActionDuration - 0.22)

		if elapsed < windup then
			return lerpPoseTables(startPose, prepPose, pack.EaseOutCubic(math.clamp(elapsed / windup, 0, 1)), rig.WorkPose)
		elseif elapsed < windup + 0.14 then
			return lerpPoseTables(prepPose, channelPose, pack.EaseOutCubic(math.clamp((elapsed - windup) / 0.14, 0, 1)), rig.WorkPose)
		elseif elapsed < recoverStart then
			return channelPose
		else
			local rem = math.max(0.01, rig.ActionDuration - recoverStart)
			local u = math.clamp((elapsed - recoverStart) / rem, 0, 1)
			if u < 0.55 then
				return lerpPoseTables(channelPose, recoveryPose, pack.EaseInOutSine(u / 0.55), rig.WorkPose)
			end
			return lerpPoseTables(recoveryPose, endPose, pack.EaseInOutSine((u - 0.55) / 0.45), rig.WorkPose)
		end
	end

	if rig.ActionName == "WallHop" then
		local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
		if state ~= Constants.States.Idle then
			beginExitCrossfade(rig, now, 0.08)
			rig.ActionName = nil
			rig.ActionStartPose = nil
			return nil
		end

		local hopPose = AnimationPacks.BrawlerBase.GetWallHopPose(rig.Joints, p, rig.WallHopSide)
		if p < 0.12 and rig.ActionStartPose then
			return lerpPoseTables(rig.ActionStartPose, hopPose, pack.EaseOutCubic(p / 0.12), rig.WorkPose)
		elseif p > 0.84 then
			local airTarget = computeLiveRecoveryPose(rig, pack, animClock)
			return lerpPoseTables(hopPose, airTarget, pack.EaseInOutSine((p - 0.84) / 0.16), rig.WorkPose)
		end
		return hopPose
	end

	if rig.ActionName == "DoubleJump" then
		local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
		if state ~= Constants.States.Idle then
			beginExitCrossfade(rig, now, 0.08)
			rig.ActionName = nil
			rig.ActionStartPose = nil
			return nil
		end

		local flipPose = pack.DoubleJump(rig.Joints, p, rig.DoubleJumpDirection)
		if p < 0.14 and rig.ActionStartPose then
			return lerpPoseTables(rig.ActionStartPose, flipPose, pack.EaseOutCubic(p / 0.14), rig.WorkPose)
		elseif p > 0.84 then
			local airTarget = computeLiveRecoveryPose(rig, pack, animClock)
			return lerpPoseTables(flipPose, airTarget, pack.EaseInOutSine((p - 0.84) / 0.16), rig.WorkPose)
		end
		return flipPose
	end

	if rig.ActionName == "Dash" then
		local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
		if state == Constants.States.Blocking or state == Constants.States.Stunned or state == Constants.States.Ragdolled then
			beginExitCrossfade(rig, now, 0.09)
			rig.ActionName = nil
			rig.ActionStartPose = nil
			return nil
		end

		local takeoffPose, midPose, landingPose = pack.GetDashKeyframes(rig.Joints, rig.DashDirection)
		local endPose = computeLiveRecoveryPose(rig, pack, animClock)
		local startPose = rig.ActionStartPose or endPose

		if p < 0.16 then
			return lerpPoseTables(startPose, takeoffPose, pack.EaseOutCubic(p / 0.16), rig.WorkPose)
		elseif p < 0.60 then
			return lerpPoseTables(takeoffPose, midPose, pack.EaseOutCubic((p - 0.16) / 0.44), rig.WorkPose)
		elseif p < 0.82 then
			return lerpPoseTables(midPose, landingPose, pack.EaseInOutCubic((p - 0.60) / 0.22), rig.WorkPose)
		else
			-- Transição direta da saída do Dash para corrida/andar/ar atual sem frear na pose parada
			return lerpPoseTables(landingPose, endPose, pack.EaseInOutSine((p - 0.82) / 0.18), rig.WorkPose)
		end
	end

	local guardPose, windupPose, peakPose, followPose
	if rig.M1Variant == "Uptilt" or rig.M1Variant == "AirSlam" or rig.M1Variant == "HighLauncher" then
		guardPose, windupPose, peakPose, followPose = AnimationPacks.BrawlerBase.GetAerialVariantKeyframes(rig.Joints, rig.M1Variant)
	elseif isKuramaCloakActive(rig.Character) then
		guardPose, windupPose, peakPose, followPose = AnimationPacks.NarutoStyle.GetKuramaM1Keyframes(rig.Joints, rig.ComboStep)
	else
		guardPose, windupPose, peakPose, followPose = pack.GetM1Keyframes(rig.Joints, rig.ComboStep)
	end
	local startPose = rig.ActionStartPose or guardPose

	local m1Pose: { [string]: CFrame }
	if rig.ComboStep >= Constants.Combat.MaxCombo then
		if elapsed < 0.13 then
			m1Pose = lerpPoseTables(startPose, windupPose, pack.EaseOutCubic(elapsed / 0.13), rig.WorkPose)
		elseif elapsed < 0.26 then
			m1Pose = lerpPoseTables(windupPose, peakPose, pack.EaseOutCubic((elapsed - 0.13) / 0.13), rig.WorkPose)
		elseif elapsed < 0.48 then
			m1Pose = lerpPoseTables(peakPose, followPose, pack.EaseInOutSine((elapsed - 0.26) / 0.22), rig.WorkPose)
		else
			local endTarget = computeLiveRecoveryPose(rig, pack, animClock)
			m1Pose = lerpPoseTables(followPose, endTarget, pack.EaseInOutSine(math.clamp((elapsed - 0.48) / math.max(0.05, rig.ActionDuration - 0.48), 0, 1)), rig.WorkPose)
		end
		return m1Pose
	end

	if p < 0.24 then
		m1Pose = lerpPoseTables(startPose, windupPose, pack.EaseOutCubic(p / 0.24), rig.WorkPose)
	elseif p < 0.46 then
		m1Pose = lerpPoseTables(windupPose, peakPose, pack.EaseOutQuint((p - 0.24) / 0.22), rig.WorkPose)
	elseif p < 0.72 then
		m1Pose = lerpPoseTables(peakPose, followPose, pack.EaseInOutCubic((p - 0.46) / 0.26), rig.WorkPose)
	else
		local endTarget = computeLiveRecoveryPose(rig, pack, animClock)
		m1Pose = lerpPoseTables(followPose, endTarget, pack.EaseInOutSine((p - 0.72) / 0.28), rig.WorkPose)
	end

	-- Passada viva nas pernas ao golpear M1 se movendo no chão (exceto nos chutes dedicados do Yuji e no Manto da Kurama)
	if rig.M1Variant == "Normal" and not rig.WasAirborne and rig.SmoothedFlatSpeed > 1.8 then
		local charId = rig.Character:GetAttribute("CharacterId")
		local isDedicatedKick = (charId == "Yuji" and (rig.ComboStep == 2 or rig.ComboStep == 4))
		if not isDedicatedKick and not isKuramaCloakActive(rig.Character) then
			local footworkPose = computeDirectionalGroundPose(rig, pack, animClock, math.min(rig.SmoothedFlatSpeed, 15))
			local legWeight = math.clamp((rig.SmoothedFlatSpeed - 1.8) / 10, 0, 0.48)
			return blendLowerBodyInto(m1Pose, footworkPose, legWeight, rig.ScratchPoseC)
		end
	end

	return m1Pose
end

local function computeStateOffsets(rig: TrackedRig, now: number): { [string]: CFrame }
	local pack = getPackForCharacter(rig.Character)
	local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle

	if state == Constants.States.Blocking then
		local blockUpper = if isKuramaCloakActive(rig.Character)
			then AnimationPacks.NarutoStyle.GetKuramaBlockPose(rig.Joints, now)
			else pack.Block(rig.Joints, now)
		if rig.HitReactionKind == "BlockRecoil" and now < rig.HitReactionEnd then
			local dur = math.max(0.05, rig.HitReactionEnd - rig.HitReactionStart)
			local u = math.clamp((now - rig.HitReactionStart) / dur, 0, 1)
			local recoilPose = AnimationPacks.BrawlerBase.GetHitReactionPose(rig.Joints, "BlockRecoil", now)
			local alpha = if u < 0.24 then pack.EaseOutCubic(u / 0.24) else (1 - pack.EaseInOutSine((u - 0.24) / 0.76))
			blockUpper = lerpPoseTables(blockUpper, recoilPose, alpha, rig.ScratchPoseC)
		end

		-- Camada inferior de caminhada direcional caso esteja se movendo enquanto segura defesa [F]
		if not rig.WasAirborne and rig.SmoothedFlatSpeed > 0.55 then
			local lowerWalk = computeDirectionalGroundPose(rig, pack, now, math.min(rig.SmoothedFlatSpeed * 1.15, 14))
			return layerUpperOverLower(lowerWalk, blockUpper, 0.45, rig.ScratchPoseC)
		end
		return blockUpper
	elseif state == Constants.States.Dashing then
		local dashDir = (rig.Character:GetAttribute("DashDirection") :: string?) or "Forward"
		return pack.Dash(rig.Joints, dashDir)
	elseif state == Constants.States.Stunned or state == Constants.States.Ragdolled then
		if rig.Character:GetAttribute("GokuExhausted") == true then
			return (pack.GetExhaustedPose or AnimationPacks.GokuStyle.GetExhaustedPose)(rig.Joints, now)
		end
		if rig.Character:GetAttribute("Status_Paralyze") == true then
			local pPose = copyPoseInto(pack.Idle(rig.Joints, now), rig.ScratchPoseC)
			local jitter = math.sin(now * 46) * math.rad(3.5)
			local jitter2 = math.cos(now * 52) * math.rad(3.0)
			pPose.Root = CFrame.new(jitter * 0.8, -0.18, 0) * CFrame.Angles(math.rad(-12), jitter2, jitter)
			pPose.Waist = CFrame.Angles(math.rad(-14) + jitter, jitter2, 0)
			pPose.Neck = CFrame.Angles(math.rad(-8) - jitter, -jitter2, 0)
			pPose.RightShoulder = CFrame.Angles(math.rad(32), 0, math.rad(28)) * CFrame.Angles(jitter, 0, jitter2)
			pPose.LeftShoulder = CFrame.Angles(math.rad(32), 0, math.rad(-28)) * CFrame.Angles(-jitter, 0, -jitter2)
			return pPose
		end
		-- Animação de stun (tonto) toca EXCLUSIVAMENTE ao sofrer GuardBreak; nos demais hits mantém o movimento/pose livre
		if now < rig.GuardBrokenEnd then
			return pack.GuardBroken(rig.Joints, now)
		end
	else
		rig.GuardBrokenEnd = 0
	end

	-- Esquiva em curtíssima distância da Velocidade Máxima do Goku (sobrepõe pose em deslocamento sem travar movimento)
	if rig.DodgeEnd and rig.DodgeDuration and rig.DodgeSide and now < rig.DodgeEnd then
		local u = 1 - ((rig.DodgeEnd - now) / math.max(0.05, rig.DodgeDuration))
		return AnimationPacks.GokuStyle.GetSpeedDodgePose(rig.Joints, rig.DodgeSide, u, rig.DodgeStyle)
	end

	local velocity = rig.RootPart.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude

	-- Arrancada Amaldiçoada do Yuji: sempre aplica animação fluida de corrida na velocidade 2x com IK de contato no solo
	if rig.Character:GetAttribute("YujiSprinting") == true then
		local dims = rig.RigDims
		if dims and dims.Measured then
			return BiomechanicsIK.SolveGroundLocomotion(dims, {
				Phase = rig.CyclePhase,
				FlatSpeed = math.max(flatSpeed, 44),
				RunAlpha = 1.0,
				MoveDirLocal = rig.SmoothedLocalDir,
				AccelForward = rig.SmoothedAccel,
				YawRate = rig.SmoothedYawRate,
				GroundPitchRad = rig.GroundPitchRad,
				UpperStyle = "Parkour",
				Now = now,
			}, rig.ScratchPoseA)
		end
		local sprintPose = pack.Run(rig.Joints, now, math.max(flatSpeed, 48), rig.LocoPhase)
		return applySecondaryBodyMotion(rig, sprintPose, now)
	end
	local humState = rig.Humanoid:GetState()

	local rasenganActive = (rig.Character:GetAttribute("RasenganActive") == true)
		or (rig.RasenganActiveUntil ~= nil and now < rig.RasenganActiveUntil)
	if rasenganActive then
		local kuramaRas = isKuramaCloakActive(rig.Character)
		if humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall then
			local localFlat = toHorizontalLocal(rig.RootPart.CFrame, Vector3.new(velocity.X, 0, velocity.Z))
			local p = copyPoseInto(AnimationPacks.BrawlerBase.GetDynamicAirPose(rig.Joints, velocity.Y, localFlat, now), rig.ScratchPoseC)
			if flatSpeed > 2 or kuramaRas then
				local rootRot = (p.Root or CFrame.identity).Rotation
				local waistRot = (p.Waist or CFrame.identity).Rotation
				p.RightShoulder = (rootRot * waistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0)
				p.RightElbow = pack.ElbowBend(0)
				p.RightWrist = CFrame.identity
			else
				local armPose = AnimationPacks.NarutoStyle.GetRasenganIdlePose(rig.Joints, now, false)
				p.RightShoulder = armPose.RightShoulder
				p.RightElbow = armPose.RightElbow
				p.RightWrist = armPose.RightWrist
			end
			return p
		elseif flatSpeed > 1.5 then
			local rasRun = AnimationPacks.NarutoStyle.GetRasenganRunPose(rig.Joints, now, math.max(flatSpeed, 28), kuramaRas)
			-- Se estiver indo para os lados/trás no ShiftLock com Rasengan ativo, mantém as pernas direcionais sob o tronco do Rasengan
			if not kuramaRas and -rig.SmoothedLocalDir.Z < 0.85 then
				local lowerDir = computeDirectionalGroundPose(rig, pack, now, math.max(flatSpeed, 24))
				return layerUpperOverLower(lowerDir, rasRun, 0.55, rig.ScratchPoseC)
			end
			return applySecondaryBodyMotion(rig, rasRun, now)
		end
		return AnimationPacks.NarutoStyle.GetRasenganIdlePose(rig.Joints, now, kuramaRas)
	end

	local chidoriActive = (rig.Character:GetAttribute("ChidoriActive") == true)
		or (rig.ChidoriActiveUntil ~= nil and now < rig.ChidoriActiveUntil)
	if chidoriActive then
		if humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall then
			local localFlat = toHorizontalLocal(rig.RootPart.CFrame, Vector3.new(velocity.X, 0, velocity.Z))
			local p = copyPoseInto(AnimationPacks.BrawlerBase.GetDynamicAirPose(rig.Joints, velocity.Y, localFlat, now), rig.ScratchPoseC)
			if flatSpeed > 2 then
				local rootRot = (p.Root or CFrame.identity).Rotation
				local waistRot = (p.Waist or CFrame.identity).Rotation
				p.LeftShoulder = (rootRot * waistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0)
				p.LeftElbow = pack.ElbowBend(0)
				p.LeftWrist = CFrame.identity
			else
				local armPose = AnimationPacks.SasukeStyle.GetChidoriIdlePose(rig.Joints, now)
				p.LeftShoulder = armPose.LeftShoulder
				p.LeftElbow = armPose.LeftElbow
				p.LeftWrist = armPose.LeftWrist
			end
			return p
		elseif flatSpeed > 1.5 then
			local chRun = AnimationPacks.SasukeStyle.GetChidoriRunPose(rig.Joints, now, math.max(flatSpeed, 28))
			if -rig.SmoothedLocalDir.Z < 0.85 then
				local lowerDir = computeDirectionalGroundPose(rig, pack, now, math.max(flatSpeed, 24))
				return layerUpperOverLower(lowerDir, chRun, 0.55, rig.ScratchPoseC)
			end
			return applySecondaryBodyMotion(rig, chRun, now)
		end
		return AnimationPacks.SasukeStyle.GetChidoriIdlePose(rig.Joints, now)
	end

	local livePose: { [string]: CFrame }
	local animCtrl = AnimationController.Get(rig.Character)
	local locoSnap = if animCtrl then animCtrl:GetSnapshot() else nil
	local bBase = AnimationPacks.BrawlerBase

	-- Crossfade contextual suave em TODA troca de estado da máquina de locomoção (Idle/Walking/Running/Jumping/Falling/Landing)
	if locoSnap and locoSnap.State ~= rig.PrevLocoState then
		local prevSt = rig.PrevLocoState :: MovementAnimationConfig.LocomotionState
		local curSt = locoSnap.State
		local fadeDur = MovementAnimationConfig.GetTransitionFade(prevSt, curSt)
		-- Para Walk <-> Run a interpolação já é contínua via RunAlphaSmoothed; aplica crossfade explícito nas demais trocas
		if not ((prevSt == "Walking" and curSt == "Running") or (prevSt == "Running" and curSt == "Walking")) then
			copyPoseInto(rig.LastPose, rig.LocoBlendFrom)
			rig.LocoBlendStart = now
			rig.LocoBlendEnd = now + fadeDur
		end
		rig.PrevLocoState = curSt
	end

	if isKuramaCloakActive(rig.Character) then
		if humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall then
			local localFlat = toHorizontalLocal(rig.RootPart.CFrame, Vector3.new(velocity.X, 0, velocity.Z))
			livePose = AnimationPacks.NarutoStyle.GetKuramaAirPose(rig.Joints, velocity.Y, localFlat, now)
		else
			local groundPose = computeDirectionalGroundPose(rig, pack, now)
			livePose = applySecondaryBodyMotion(rig, groundPose, now)
		end
	elseif locoSnap and locoSnap.State == "Jumping" then
		local localFlat = toHorizontalLocal(rig.RootPart.CFrame, Vector3.new(velocity.X, 0, velocity.Z))
		livePose = bBase.GetJumpPose(rig.Joints, locoSnap.JumpElapsed, velocity.Y, localFlat, now)
	elseif locoSnap and locoSnap.State == "Falling" then
		local localFlat = toHorizontalLocal(rig.RootPart.CFrame, Vector3.new(velocity.X, 0, velocity.Z))
		livePose = bBase.GetFallPose(rig.Joints, locoSnap.FallElapsed, velocity.Y, localFlat, now)
	elseif locoSnap and locoSnap.State == "Landing" then
		local landPose = bBase.GetLandingPose(rig.Joints, locoSnap.LandingProgress, locoSnap.LandingStrength, locoSnap.IsMovingInput, now)
		if rig.RigDims and rig.RigDims.Measured then
			BiomechanicsIK.ApplyGroundContact(rig.RigDims, landPose, 0.92, rig.GroundPitchRad)
		end
		if locoSnap.IsMovingInput and rig.SmoothedFlatSpeed > 1.0 then
			local groundPose = computeDirectionalGroundPose(rig, pack, now)
			local exitBlend = bBase.SmoothStep((locoSnap.LandingProgress - 0.22) / 0.78) * 0.85
			livePose = lerpPoseTables(landPose, groundPose, exitBlend, rig.ScratchPoseC)
		else
			local idlePose = buildGroundedIdlePose(rig, pack, now, rig.ScratchPoseB)
			local exitBlend = bBase.SmoothStep((locoSnap.LandingProgress - 0.48) / 0.52) * 0.80
			livePose = lerpPoseTables(landPose, idlePose, exitBlend, rig.ScratchPoseC)
		end
	elseif humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall then
		local localFlat = toHorizontalLocal(rig.RootPart.CFrame, Vector3.new(velocity.X, 0, velocity.Z))
		livePose = bBase.GetDynamicAirPose(rig.Joints, velocity.Y, localFlat, now)
	else
		local groundPose = computeDirectionalGroundPose(rig, pack, now)
		livePose = applySecondaryBodyMotion(rig, groundPose, now)
	end

	-- Aplica o crossfade contextual ativo entre a pose anterior e o novo estado (elimina cortes secos)
	if now < rig.LocoBlendEnd then
		local span = math.max(0.02, rig.LocoBlendEnd - rig.LocoBlendStart)
		local u = math.clamp((now - rig.LocoBlendStart) / span, 0, 1)
		livePose = lerpPoseTables(rig.LocoBlendFrom, livePose, bBase.EaseInOutSine(u), rig.WorkPose)
	end

	-- Reação rápida e nítida de impacto sobre a pose viva (sem travar em pose de stun)
	if rig.HitReactionKind and rig.HitReactionKind ~= "BlockRecoil" and now < rig.HitReactionEnd then
		local dur = math.max(0.05, rig.HitReactionEnd - rig.HitReactionStart)
		local u = math.clamp((now - rig.HitReactionStart) / dur, 0, 1)
		local reactPose = AnimationPacks.BrawlerBase.GetHitReactionPose(rig.Joints, rig.HitReactionKind, now)
		local alpha = if u < 0.16 then pack.EaseOutCubic(u / 0.16) else (1 - pack.EaseInOutSine((u - 0.16) / 0.84))
		return lerpPoseTables(livePose, reactPose, alpha, rig.ScratchPoseC)
	end

	if rig.KiChargeOverlayUntil and now < rig.KiChargeOverlayUntil then
		local baseUpper = copyPoseInto(livePose, rig.ScratchPoseA)
		baseUpper.Waist = AnimationPacks.BrawlerBase.AnglesDeg(-6, -16, 0)
		baseUpper.Neck = AnimationPacks.BrawlerBase.AnglesDeg(6, 16, 0)
		baseUpper.RightShoulder = AnimationPacks.BrawlerBase.AnglesDeg(70, -24, 18)
		baseUpper.RightElbow = AnimationPacks.BrawlerBase.ElbowBend(46)
		baseUpper.RightWrist = AnimationPacks.BrawlerBase.AnglesDeg(-18, 0, 0)
		baseUpper.LeftShoulder = AnimationPacks.BrawlerBase.AnglesDeg(28, 18, -14)
		baseUpper.LeftElbow = AnimationPacks.BrawlerBase.ElbowBend(74)
		return layerUpperOverLower(livePose, baseUpper, 0.25, rig.ScratchPoseC)
	end

	if rig.UpperOverlayKind and now < rig.UpperOverlayEnd then
		local pU = math.clamp((now - rig.UpperOverlayStart) / math.max(0.05, rig.UpperOverlayDuration), 0, 1)
		local targetUpper = copyPoseInto(livePose, rig.ScratchPoseA)
		local blendAlpha = 1.0
		if rig.UpperOverlayKind == "ThrowRight" then
			if pU < 0.28 then
				local u = pack.EaseOutCubic(pU / 0.28)
				targetUpper.Waist = (livePose.Waist or CFrame.identity):Lerp(AnimationPacks.BrawlerBase.AnglesDeg(-6, -24, 0), u)
				targetUpper.Neck = (livePose.Neck or CFrame.identity):Lerp(AnimationPacks.BrawlerBase.AnglesDeg(6, 22, 0), u)
				targetUpper.RightShoulder = (livePose.RightShoulder or CFrame.identity):Lerp(AnimationPacks.BrawlerBase.AnglesDeg(132, -16, 26), u)
				targetUpper.RightElbow = (livePose.RightElbow or CFrame.identity):Lerp(AnimationPacks.BrawlerBase.ElbowBend(64), u)
			elseif pU < 0.62 then
				local u = pack.EaseOutQuint((pU - 0.28) / 0.34)
				targetUpper.Waist = AnimationPacks.BrawlerBase.AnglesDeg(-6, -24, 0):Lerp(AnimationPacks.BrawlerBase.AnglesDeg(-10, 22, 0), u)
				targetUpper.Neck = AnimationPacks.BrawlerBase.AnglesDeg(6, 22, 0):Lerp(AnimationPacks.BrawlerBase.AnglesDeg(8, -20, 0), u)
				targetUpper.RightShoulder = AnimationPacks.BrawlerBase.AnglesDeg(132, -16, 26):Lerp(AnimationPacks.BrawlerBase.AnglesDeg(76, 22, -14), u)
				targetUpper.RightElbow = AnimationPacks.BrawlerBase.ElbowBend(64):Lerp(AnimationPacks.BrawlerBase.ElbowBend(8), u)
				targetUpper.RightWrist = AnimationPacks.BrawlerBase.AnglesDeg(-22 * u, 0, 0)
			else
				blendAlpha = 1 - pack.EaseInOutSine((pU - 0.62) / 0.38)
				targetUpper.Waist = AnimationPacks.BrawlerBase.AnglesDeg(-10, 22, 0)
				targetUpper.Neck = AnimationPacks.BrawlerBase.AnglesDeg(8, -20, 0)
				targetUpper.RightShoulder = AnimationPacks.BrawlerBase.AnglesDeg(76, 22, -14)
				targetUpper.RightElbow = AnimationPacks.BrawlerBase.ElbowBend(8)
				targetUpper.RightWrist = AnimationPacks.BrawlerBase.AnglesDeg(-22, 0, 0)
			end
		elseif rig.UpperOverlayKind == "KiTapR" or rig.UpperOverlayKind == "KiTapL" then
			local isR = rig.UpperOverlayKind == "KiTapR"
			local side = if isR then 1 else -1
			local shKey = if isR then "RightShoulder" else "LeftShoulder"
			local elKey = if isR then "RightElbow" else "LeftElbow"
			local wrKey = if isR then "RightWrist" else "LeftWrist"
			local peakSh = AnimationPacks.BrawlerBase.AnglesDeg(88, 12 * side, -8 * side)
			local peakEl = AnimationPacks.BrawlerBase.ElbowBend(6)
			local peakWr = AnimationPacks.BrawlerBase.AnglesDeg(-24, 0, 0)
			local peakWaist = AnimationPacks.BrawlerBase.AnglesDeg(-6, 16 * side, 0)
			if pU < 0.35 then
				local u = pack.EaseOutQuint(pU / 0.35)
				targetUpper.Waist = (livePose.Waist or CFrame.identity):Lerp(peakWaist, u)
				targetUpper[shKey] = (livePose[shKey] or CFrame.identity):Lerp(peakSh, u)
				targetUpper[elKey] = (livePose[elKey] or CFrame.identity):Lerp(peakEl, u)
				targetUpper[wrKey] = (livePose[wrKey] or CFrame.identity):Lerp(peakWr, u)
			else
				blendAlpha = 1 - pack.EaseInOutSine((pU - 0.35) / 0.65)
				targetUpper.Waist = peakWaist
				targetUpper[shKey] = peakSh
				targetUpper[elKey] = peakEl
				targetUpper[wrKey] = peakWr
			end
		end
		local layered = layerUpperOverLower(livePose, targetUpper, 0.28, rig.ScratchPoseB)
		return lerpPoseTables(livePose, layered, blendAlpha, rig.ScratchPoseC)
	end

	return livePose
end

local function updateFootstepSound(rig: TrackedRig)
	local running = rig.RunningSound
	if not running or not running.Parent then
		local found = rig.RootPart:FindFirstChild("Running")
		if found and found:IsA("Sound") then
			running = found
			rig.RunningSound = found
			if found.Volume > 0 then
				rig.DefaultRunningVolume = found.Volume
			end
		else
			return
		end
	end

	local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
	if state == Constants.States.Attacking or rig.ActionName == "M1" then
		running.Volume = 0
		if running.IsPlaying then
			running:Stop()
		end
		return
	end

	local vel = rig.RootPart.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local speedScale = math.clamp(flatSpeed / 24, 0.35, 1.35)
	running.Volume = rig.DefaultRunningVolume * math.clamp(flatSpeed / 12, 0.25, 1.0)
	running.PlaybackSpeed = 0.85 + speedScale * 0.82
end

local function shouldYieldToNativeAnimator(rig: TrackedRig, now: number): boolean
	if now < rig.ExitBlendEnd then
		return false
	end

	local char = rig.Character
	local combatState = (char:GetAttribute("State") :: string?) or Constants.States.Idle
	if combatState ~= Constants.States.Idle then
		return false
	end

	if
		(rig.DodgeEnd ~= nil and now < (rig.DodgeEnd :: number))
		or now < rig.GuardBrokenEnd
		or (rig.HitReactionKind ~= nil and now < rig.HitReactionEnd)
		or (rig.KiChargeOverlayUntil ~= nil and now < (rig.KiChargeOverlayUntil :: number))
		or (rig.UpperOverlayKind ~= nil and now < rig.UpperOverlayEnd)
		or char:GetAttribute("YujiSprinting") == true
		or char:GetAttribute("RasenganActive") == true
		or (rig.RasenganActiveUntil ~= nil and now < (rig.RasenganActiveUntil :: number))
		or char:GetAttribute("ChidoriActive") == true
		or (rig.ChidoriActiveUntil ~= nil and now < (rig.ChidoriActiveUntil :: number))
		or isKuramaCloakActive(char)
	then
		return false
	end

	return AnimationController.HasActiveNativeTrack(char)
end

local function captureLiveJointTransforms(rig: TrackedRig)
	for jointName, joint in rig.Joints do
		if joint.Parent then
			local animJoint: any = joint
			rig.LastPose[jointName] = animJoint.Transform
		end
	end
end

function R15Animator.Start()
	task.spawn(function()
		local s = Instance.new("Sound")
		s.SoundId = Constants.Sounds.DoubleJump
		pcall(function()
			ContentProvider:PreloadAsync({ s })
		end)
		s:Destroy()
	end)

	local lodTick = 0
	RunService.PreSimulation:Connect(function(dt: number)
		local now = os.clock()
		lodTick += 1
		local stateAlpha = math.clamp(1 - math.exp(-dt * 42), 0, 1)
		local cam = Workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil

		for character, rig in rigs do
			if not character.Parent or rig.Humanoid.Health <= 0 then
				continue
			end

			local effectiveDt = dt
			-- LOD leve para dezenas de personagens distantes fora de combate ativo
			if camPos and not rig.ActionName then
				local distSq = (rig.RootPart.Position - camPos)
				if (distSq.X * distSq.X + distSq.Y * distSq.Y + distSq.Z * distSq.Z) > 18225 then
					if lodTick % 3 ~= 0 then
						continue
					end
					effectiveDt = dt * 3
				end
			end

			if rig.JointCount < #JOINT_SPECS or (rig.Joints.Neck ~= nil and not rig.Joints.Neck.Parent) then
				refreshJoints(rig)
			end

			if character:GetAttribute("SurfacePinned") == true then
				clearRigActionsForPin(rig)
				applyPose(rig, AnimationPacks.BrawlerBase.SurfacePinned(), 1)
				continue
			end

			if character:GetAttribute("PhysicsRagdoll") == true then
				rig.ActionName = nil
				rig.ActionStartPose = nil
				rig.GrabOriginCF = nil
				rig.ExitBlendEnd = 0
				table.clear(rig.LastPose)
				local rootJoint = rig.Joints.Root
				if rootJoint and rootJoint.Parent then
					local animJoint: any = rootJoint
					animJoint.Transform = CFrame.identity
				end
				continue
			end

			updateRigKinematics(rig, effectiveDt, now)

			local actionOffsets = computeActionOffsets(rig, now)
			if actionOffsets then
				applyPose(rig, actionOffsets, 1)
			elseif shouldYieldToNativeAnimator(rig, now) then
				-- Cede o controle de Motor6D.Transform ao Animator nativo do Roblox quando há AnimationTrack real ativa
				captureLiveJointTransforms(rig)
			else
				local targetStatePose = computeStateOffsets(rig, now)
				if now < rig.ExitBlendEnd then
					local span = math.max(0.02, rig.ExitBlendEnd - rig.ExitBlendStart)
					local u = math.clamp((now - rig.ExitBlendStart) / span, 0, 1)
					local crossfaded = lerpPoseTables(
						rig.ExitFromPose,
						targetStatePose,
						AnimationPacks.BrawlerBase.EaseInOutSine(u),
						rig.WorkPose
					)
					applyPose(rig, crossfaded, 1)
				else
					local isDodging = rig.DodgeEnd ~= nil and now < (rig.DodgeEnd :: number)
					local isCrossfading = now < rig.LocoBlendEnd
					local alpha = if isDodging or isCrossfading
						then 1
						elseif effectiveDt ~= dt then math.clamp(1 - math.exp(-effectiveDt * 42), 0, 1)
						else stateAlpha
					applyPose(rig, targetStatePose, alpha)
				end
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for character, rig in rigs do
			if character.Parent
				and rig.Humanoid.Health > 0
				and character:GetAttribute("SurfacePinned") ~= true
				and rig.GrabOriginCF
				and now < rig.ActionEnd
			then
				if character:GetAttribute("GrabLocked") == true then
					rig.GrabSawLock = true
				elseif rig.GrabSawLock or (now - rig.GrabStartedAt) > 0.14 then
					endRigGrabAction(rig, now)
					continue
				end
				local elapsed = math.max(0, rig.ActionDuration - (rig.ActionEnd - now))
				if rig.ActionName == "GrabAttacker" and rig.SkillId == "UzumakiBarrage" then
					rig.RootPart.CFrame = GrabPaths.GetUzumakiBarrageAttackerCFrame(rig.GrabOriginCF, elapsed, rig.GrabTotalDuration, rig.GrabDropY)
				elseif rig.ActionName == "GrabAttacker" and rig.SkillId == "ShishiRendan" then
					rig.RootPart.CFrame = GrabPaths.GetShishiRendanAttackerCFrame(rig.GrabOriginCF, elapsed, rig.GrabTotalDuration, rig.GrabDropY)
				elseif rig.ActionName == "GrabAttacker" and rig.SkillId == "KaiokenAssault" then
					rig.RootPart.CFrame = GrabPaths.GetKaiokenAssaultAttackerCFrame(rig.GrabOriginCF, elapsed, rig.GrabTotalDuration, rig.GrabDropY)
				elseif rig.ActionName == "GrabAttacker" and rig.SkillId == "KuramaRushCombo" then
					rig.RootPart.CFrame = GrabPaths.GetKuramaRushAttackerCFrame(rig.GrabOriginCF, elapsed, rig.GrabTotalDuration)
				elseif rig.ActionName == "GrabVictim" then
					if rig.SkillId == "CursedRush" then
						rig.RootPart.CFrame = GrabPaths.GetCursedRushVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
					elseif rig.SkillId == "BlackDivider" then
						rig.RootPart.CFrame = GrabPaths.GetBlackDividerVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
					elseif rig.SkillId == "UzumakiBarrage" then
						rig.RootPart.CFrame = GrabPaths.GetUzumakiBarrageVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF, rig.GrabTotalDuration, rig.GrabDropY)
					elseif rig.SkillId == "ShishiRendan" then
						rig.RootPart.CFrame = GrabPaths.GetShishiRendanVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF, rig.GrabTotalDuration, rig.GrabDropY)
					elseif rig.SkillId == "KyuubiFury" then
						rig.RootPart.CFrame = GrabPaths.GetKyuubiFuryVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
					elseif rig.SkillId == "TensaGetsuga" then
						rig.RootPart.CFrame = GrabPaths.GetTensaGetsugaVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
					elseif rig.SkillId == "KaiokenAssault" then
						rig.RootPart.CFrame = GrabPaths.GetKaiokenAssaultVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF, rig.GrabTotalDuration, rig.GrabDropY)
					elseif rig.SkillId == "KuramaRushCombo" then
						rig.RootPart.CFrame = GrabPaths.GetKuramaRushVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF, rig.GrabTotalDuration)
					else
						rig.RootPart.CFrame = GrabPaths.GetExplodingFlameBladeVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
					end
				end
			end
		end
	end)

	RunService.Heartbeat:Connect(function()
		for character, rig in rigs do
			if character.Parent and rig.Humanoid.Health > 0 then
				updateFootstepSound(rig)
			end
		end
	end)
end

return R15Animator
