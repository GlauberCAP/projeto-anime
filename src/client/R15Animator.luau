--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local AnimationPacks = require(Shared:WaitForChild("AnimationPacks"))
local CharactersFolder = Shared:WaitForChild("Characters")
local NatsuConfig = require(CharactersFolder:WaitForChild("Natsu"))

local R15Animator = {}

type JointMap = {
	Root: Motor6D?,
	Waist: Motor6D?,
	Neck: Motor6D?,
	RightShoulder: Motor6D?,
	RightElbow: Motor6D?,
	RightWrist: Motor6D?,
	LeftShoulder: Motor6D?,
	LeftElbow: Motor6D?,
	LeftWrist: Motor6D?,
	RightHip: Motor6D?,
	RightKnee: Motor6D?,
	RightAnkle: Motor6D?,
	LeftHip: Motor6D?,
	LeftKnee: Motor6D?,
	LeftAnkle: Motor6D?,
}

type TrackedRig = {
	Character: Model,
	Humanoid: Humanoid,
	RootPart: BasePart,
	Animator: Animator?,
	Joints: JointMap,
	Defaults: { [Motor6D]: CFrame },
	LastPose: { [Motor6D?]: CFrame },
	ActionStartPose: { [Motor6D?]: CFrame }?,
	Tracks: { [string]: AnimationTrack },
	ActionName: string?,
	ActionEnd: number,
	ActionDuration: number,
	HitstopEnd: number,
	HitstopFreezeAt: number,
	ComboStep: number,
}

local rigs: { [Model]: TrackedRig } = {}

local function getPackForCharacter(character: Model): any
	local charId = (character:GetAttribute("CharacterId") :: string?) or "Natsu"
	local configModule = CharactersFolder:FindFirstChild(charId)
	if configModule and configModule:IsA("ModuleScript") then
		local config = require(configModule) :: any
		if config and config.AnimationPack and AnimationPacks[config.AnimationPack] then
			return AnimationPacks[config.AnimationPack]
		end
	end
	return AnimationPacks.BrawlerBase
end

local function captureDefaults(rig: TrackedRig)
	for _, joint in rig.Joints :: { [string]: Motor6D? } do
		if joint and not rig.Defaults[joint] then
			rig.Defaults[joint] = joint.C0
		end
	end
end

local function getMotor(character: Model, partName: string, motorName: string): Motor6D?
	local part = character:FindFirstChild(partName)
	if not part then
		return nil
	end
	local motor = part:FindFirstChild(motorName)
	if motor and motor:IsA("Motor6D") then
		return motor
	end
	return nil
end

local function findR15Joints(character: Model): JointMap?
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local lowerTorso = character:FindFirstChild("LowerTorso")
	local upperTorso = character:FindFirstChild("UpperTorso")
	if not rootPart or not lowerTorso or not upperTorso then
		return nil
	end

	return {
		Root = getMotor(character, "LowerTorso", "Root"),
		Waist = getMotor(character, "UpperTorso", "Waist"),
		Neck = getMotor(character, "Head", "Neck"),
		RightShoulder = getMotor(character, "RightUpperArm", "RightShoulder"),
		RightElbow = getMotor(character, "RightLowerArm", "RightElbow"),
		RightWrist = getMotor(character, "RightHand", "RightWrist"),
		LeftShoulder = getMotor(character, "LeftUpperArm", "LeftShoulder"),
		LeftElbow = getMotor(character, "LeftLowerArm", "LeftElbow"),
		LeftWrist = getMotor(character, "LeftHand", "LeftWrist"),
		RightHip = getMotor(character, "RightUpperLeg", "RightHip"),
		RightKnee = getMotor(character, "RightLowerLeg", "RightKnee"),
		RightAnkle = getMotor(character, "RightFoot", "RightAnkle"),
		LeftHip = getMotor(character, "LeftUpperLeg", "LeftHip"),
		LeftKnee = getMotor(character, "LeftLowerLeg", "LeftKnee"),
		LeftAnkle = getMotor(character, "LeftFoot", "LeftAnkle"),
	}
end

local function spawnSlashVFX(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	local tilt = if comboStep == 1
		then CFrame.Angles(0, 0, math.rad(-14))
		elseif comboStep == 2 then CFrame.Angles(0, 0, math.rad(14))
		elseif comboStep == 3 then CFrame.Angles(0, 0, math.rad(-75))
		elseif comboStep == 4 then CFrame.Angles(0, 0, math.rad(20))
		else CFrame.identity

	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.08, 1.5, 1.5)
	ring.Material = Enum.Material.Neon
	ring.Color = if isFinisher then Color3.fromRGB(255, 70, 15) else Color3.fromRGB(255, 145, 40)
	ring.Transparency = 0.62
	ring.Anchored = true
	ring.CanCollide = false
	ring.CFrame = root.CFrame * CFrame.new(0, if comboStep == 4 then -0.4 else 0.25, -2.6) * tilt * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	local targetSize = if isFinisher then Vector3.new(0.06, 6.2, 6.2) else Vector3.new(0.05, 3.8, 3.8)
	TweenService:Create(
		ring,
		TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = targetSize,
			Transparency = 1,
			CFrame = ring.CFrame * CFrame.new(0, 0, -1.0),
		}
	):Play()

	Debris:AddItem(ring, 0.26)
end

local function spawnFistFlame(character: Model, limbName: string, isFinisher: boolean)
	local limb = character:FindFirstChild(limbName) :: BasePart?
	if not limb then
		return
	end

	local flame = Instance.new("Part")
	flame.Shape = Enum.PartType.Ball
	flame.Size = if isFinisher then Vector3.new(0.75, 0.75, 0.75) else Vector3.new(0.45, 0.45, 0.45)
	flame.Material = Enum.Material.Neon
	flame.Color = if isFinisher then Color3.fromRGB(255, 75, 15) else Color3.fromRGB(255, 130, 30)
	flame.Transparency = 0.55
	flame.CanCollide = false
	flame.Massless = true
	flame.CFrame = limb.CFrame
	flame.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = flame
	weld.Parent = flame

	TweenService:Create(
		flame,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = flame.Size * 1.3, Transparency = 1 }
	):Play()

	Debris:AddItem(flame, 0.3)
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

function R15Animator.BindCharacter(character: Model)
	if rigs[character] then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end

	local joints = findR15Joints(character)
	if not joints then
		return
	end

	local rig: TrackedRig = {
		Character = character,
		Humanoid = humanoid,
		RootPart = root,
		Animator = humanoid:FindFirstChildOfClass("Animator"),
		Joints = joints,
		Defaults = {},
		LastPose = {},
		ActionStartPose = nil,
		Tracks = {},
		ActionName = nil,
		ActionEnd = 0,
		ActionDuration = 0.48,
		HitstopEnd = 0,
		HitstopFreezeAt = 0,
		ComboStep = 1,
	}
	captureDefaults(rig)
	rigs[character] = rig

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

function R15Animator.PlayM1(character: Model, comboStep: number)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	local rightFist = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
	local leftFist = if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm"

	if comboStep == 2 or comboStep == 4 then
		spawnFistFlame(character, leftFist, false)
	else
		spawnFistFlame(character, rightFist, isFinisher)
	end

	local slashDelay = if isFinisher then 0.14 else 0.09
	task.delay(slashDelay, function()
		if character.Parent then
			spawnSlashVFX(character, comboStep)
		end
	end)

	local customId = NatsuConfig.Animations.M1[comboStep] or ""
	local track = getOrLoadTrack(rig, "M1_" .. tostring(comboStep), customId)
	if track then
		track.Priority = Enum.AnimationPriority.Action2
		track:Play(0.05, 1, 1.0)
		return
	end

	local duration = if isFinisher then 0.68 else 0.48
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "M1"
	rig.ComboStep = comboStep
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration
end

local function applyPose(rig: TrackedRig, offsets: { [Motor6D?]: CFrame }, alpha: number)
	for joint, defaultC0 in rig.Defaults do
		local targetOffset = offsets[joint] or CFrame.identity
		local prevOffset = rig.LastPose[joint] or CFrame.identity
		local blendedOffset = if alpha >= 1 then targetOffset else prevOffset:Lerp(targetOffset, alpha)
		rig.LastPose[joint] = blendedOffset
		joint.C0 = defaultC0 * blendedOffset
	end
end

local function lerpPoseTables(
	a: { [Motor6D?]: CFrame },
	b: { [Motor6D?]: CFrame },
	t: number,
	joints: JointMap
): { [Motor6D?]: CFrame }
	local result: { [Motor6D?]: CFrame } = {}
	for _, joint in joints :: { [string]: Motor6D? } do
		if joint then
			local cfA = a[joint] or CFrame.identity
			local cfB = b[joint] or CFrame.identity
			result[joint] = cfA:Lerp(cfB, t)
		end
	end
	return result
end

local function computeActionOffsets(rig: TrackedRig, now: number): { [Motor6D?]: CFrame }?
	if not rig.ActionName then
		return nil
	end
	local animClock = now
	if now < rig.HitstopEnd then
		animClock = rig.HitstopFreezeAt
	elseif now >= rig.ActionEnd then
		rig.ActionName = nil
		rig.ActionStartPose = nil
		return nil
	end

	local pack = getPackForCharacter(rig.Character)
	local elapsed = rig.ActionDuration - (rig.ActionEnd - animClock)
	local p = math.clamp(elapsed / rig.ActionDuration, 0, 1)
	local guardPose, windupPose, peakPose, followPose = pack.GetM1Keyframes(rig.Joints, rig.ComboStep)
	local startPose = rig.ActionStartPose or guardPose

	if p < 0.24 then
		local t = pack.EaseOutCubic(p / 0.24)
		return lerpPoseTables(startPose, windupPose, t, rig.Joints)
	elseif p < 0.46 then
		local t = pack.EaseOutQuint((p - 0.24) / 0.22)
		return lerpPoseTables(windupPose, peakPose, t, rig.Joints)
	elseif p < 0.72 then
		local t = pack.EaseInOutCubic((p - 0.46) / 0.26)
		return lerpPoseTables(peakPose, followPose, t, rig.Joints)
	else
		local t = pack.EaseInOutSine((p - 0.72) / 0.28)
		return lerpPoseTables(followPose, guardPose, t, rig.Joints)
	end
end

local function computeStateOffsets(rig: TrackedRig, now: number): { [Motor6D?]: CFrame }
	local pack = getPackForCharacter(rig.Character)
	local j = rig.Joints
	local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle

	if state == Constants.States.Blocking then
		return pack.Block(j)
	elseif state == Constants.States.Dashing then
		return pack.Dash(j)
	elseif state == Constants.States.Stunned or state == Constants.States.Ragdolled then
		return pack.Stunned(j, now)
	end

	local velocity = rig.RootPart.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local humState = rig.Humanoid:GetState()

	if humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall then
		return pack.Jump(j)
	elseif flatSpeed > 2 then
		if flatSpeed > 20 then
			return pack.Run(j, now, flatSpeed)
		end
		return pack.Walk(j, now, flatSpeed)
	end

	return pack.Idle(j, now)
end

function R15Animator.Start()
	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		local stateAlpha = math.clamp(dt * 12, 0, 1)

		for character, rig in rigs do
			if not character.Parent or rig.Humanoid.Health <= 0 then
				continue
			end

			local actionOffsets = computeActionOffsets(rig, now)
			if actionOffsets then
				applyPose(rig, actionOffsets, 1)
			else
				applyPose(rig, computeStateOffsets(rig, now), stateAlpha)
			end
		end
	end)
end

return R15Animator
