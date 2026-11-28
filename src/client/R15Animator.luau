--!strict

local ContentProvider = game:GetService("ContentProvider")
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
	Joints: { [string]: JointInstance },
	JointCount: number,
	LastPose: { [string]: CFrame },
	ActionStartPose: { [string]: CFrame }?,
	Tracks: { [string]: AnimationTrack },
	ActionName: string?,
	ActionEnd: number,
	ActionDuration: number,
	HitstopEnd: number,
	HitstopFreezeAt: number,
	ComboStep: number,
	DashDirection: string,
	DoubleJumpDirection: string,
	RunningSound: Sound?,
	DefaultRunningVolume: number,
	LoggedCount: boolean,
}

local rigs: { [Model]: TrackedRig } = {}

local function isAnimJoint(inst: Instance?): boolean
	return inst ~= nil and (inst:IsA("AnimationConstraint") or inst:IsA("Motor6D"))
end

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

	if not rig.LoggedCount and count > 0 then
		rig.LoggedCount = true
		local sample = rig.Joints.Waist or rig.Joints.RightShoulder
		local kind = if sample then sample.ClassName else "Unknown"
		print(("[R15Animator] %s vinculado (%d/15 juntas, tipo: %s)"):format(rig.Character.Name, count, kind))
	end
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

local function spawnDoubleJumpVFX(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.12, 1.8, 1.8)
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 195, 110)
	ring.Transparency = 0.45
	ring.Anchored = true
	ring.CanCollide = false
	ring.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	TweenService:Create(
		ring,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(0.05, 6.2, 6.2),
			Transparency = 1,
		}
	):Play()

	Debris:AddItem(ring, 0.3)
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

	local rig: TrackedRig = {
		Character = character,
		Humanoid = humanoid,
		RootPart = root,
		Animator = humanoid:FindFirstChildOfClass("Animator"),
		Joints = {},
		JointCount = 0,
		LastPose = {},
		ActionStartPose = nil,
		Tracks = {},
		ActionName = nil,
		ActionEnd = 0,
		ActionDuration = 0.48,
		HitstopEnd = 0,
		HitstopFreezeAt = 0,
		ComboStep = 1,
		DashDirection = "Forward",
		DoubleJumpDirection = "Forward",
		RunningSound = nil,
		DefaultRunningVolume = 0.65,
		LoggedCount = false,
	}
	refreshJoints(rig)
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

	local slashDelay = if isFinisher then 0.24 else 0.09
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

	local duration = if isFinisher then 0.76 else 0.48
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "M1"
	rig.ComboStep = comboStep
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration
end

function R15Animator.PlayDash(character: Model, direction: string)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local dir = direction or "Forward"
	local duration = if dir == "Back" then 0.52 else 0.44
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "Dash"
	rig.DashDirection = dir
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration
end

function R15Animator.PlayDoubleJump(character: Model, direction: string?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	spawnDoubleJumpVFX(character)
	playDoubleJumpSound(character)
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "DoubleJump"
	rig.DoubleJumpDirection = direction or "Forward"
	rig.ActionDuration = 0.54
	rig.ActionEnd = os.clock() + 0.54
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
		-- .Transform funciona tanto em AnimationConstraint (Avatar Joint Upgrade) quanto em Motor6D legado
		local animJoint: any = joint
		animJoint.Transform = blendedOffset
	end
end

local function lerpPoseTables(
	a: { [string]: CFrame },
	b: { [string]: CFrame },
	t: number
): { [string]: CFrame }
	local result: { [string]: CFrame } = {}
	for _, spec in JOINT_SPECS do
		local key = spec.Key
		local cfA = a[key] or CFrame.identity
		local cfB = b[key] or CFrame.identity
		result[key] = cfA:Lerp(cfB, t)
	end
	return result
end

local function computeActionOffsets(rig: TrackedRig, now: number): { [string]: CFrame }?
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

	if rig.ActionName == "DoubleJump" then
		local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
		if state ~= Constants.States.Idle then
			rig.ActionName = nil
			rig.ActionStartPose = nil
			return nil
		end

		local flipPose = pack.DoubleJump(rig.Joints, p, rig.DoubleJumpDirection)
		if p < 0.15 and rig.ActionStartPose then
			local blendT = pack.EaseOutCubic(p / 0.15)
			return lerpPoseTables(rig.ActionStartPose, flipPose, blendT)
		end
		return flipPose
	end

	if rig.ActionName == "Dash" then
		local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
		if state == Constants.States.Blocking or state == Constants.States.Stunned or state == Constants.States.Ragdolled then
			rig.ActionName = nil
			rig.ActionStartPose = nil
			return nil
		end

		local takeoffPose, midPose, landingPose = pack.GetDashKeyframes(rig.Joints, rig.DashDirection)
		local idlePose = pack.Idle(rig.Joints, animClock)
		local startPose = rig.ActionStartPose or idlePose

		if p < 0.16 then
			local t = pack.EaseOutCubic(p / 0.16)
			return lerpPoseTables(startPose, takeoffPose, t)
		elseif p < 0.62 then
			local t = pack.EaseOutCubic((p - 0.16) / 0.46)
			return lerpPoseTables(takeoffPose, midPose, t)
		elseif p < 0.84 then
			local t = pack.EaseInOutCubic((p - 0.62) / 0.22)
			return lerpPoseTables(midPose, landingPose, t)
		else
			local t = pack.EaseInOutSine((p - 0.84) / 0.16)
			return lerpPoseTables(landingPose, idlePose, t)
		end
	end

	local guardPose, windupPose, peakPose, followPose = pack.GetM1Keyframes(rig.Joints, rig.ComboStep)
	local startPose = rig.ActionStartPose or guardPose

	if rig.ComboStep >= Constants.Combat.MaxCombo then
		-- Finisher (0.76s): 0.16s preparação -> 0.18s esticando o braço -> 0.25s segurando reto -> 0.17s retorno
		if elapsed < 0.16 then
			local t = pack.EaseOutCubic(elapsed / 0.16)
			return lerpPoseTables(startPose, windupPose, t)
		elseif elapsed < 0.34 then
			local t = pack.EaseOutCubic((elapsed - 0.16) / 0.18)
			return lerpPoseTables(windupPose, peakPose, t)
		elseif elapsed < 0.59 then
			local t = pack.EaseInOutSine((elapsed - 0.34) / 0.25)
			return lerpPoseTables(peakPose, followPose, t)
		else
			local t = pack.EaseInOutSine(math.clamp((elapsed - 0.59) / (rig.ActionDuration - 0.59), 0, 1))
			return lerpPoseTables(followPose, guardPose, t)
		end
	end

	if p < 0.24 then
		local t = pack.EaseOutCubic(p / 0.24)
		return lerpPoseTables(startPose, windupPose, t)
	elseif p < 0.46 then
		local t = pack.EaseOutQuint((p - 0.24) / 0.22)
		return lerpPoseTables(windupPose, peakPose, t)
	elseif p < 0.72 then
		local t = pack.EaseInOutCubic((p - 0.46) / 0.26)
		return lerpPoseTables(peakPose, followPose, t)
	else
		local t = pack.EaseInOutSine((p - 0.72) / 0.28)
		return lerpPoseTables(followPose, guardPose, t)
	end
end

local function computeStateOffsets(rig: TrackedRig, now: number): { [string]: CFrame }
	local pack = getPackForCharacter(rig.Character)
	local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle

	if state == Constants.States.Blocking then
		return pack.Block(rig.Joints)
	elseif state == Constants.States.Dashing then
		local dashDir = (rig.Character:GetAttribute("DashDirection") :: string?) or "Forward"
		return pack.Dash(rig.Joints, dashDir)
	elseif state == Constants.States.Stunned or state == Constants.States.Ragdolled then
		return pack.Stunned(rig.Joints, now)
	end

	local velocity = rig.RootPart.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local humState = rig.Humanoid:GetState()

	if humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall then
		return pack.Jump(rig.Joints)
	elseif flatSpeed > 2 then
		if flatSpeed > 20 then
			return pack.Run(rig.Joints, now, flatSpeed)
		end
		return pack.Walk(rig.Joints, now, flatSpeed)
	end

	return pack.Idle(rig.Joints, now)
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

	running.Volume = rig.DefaultRunningVolume
	local vel = rig.RootPart.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	if flatSpeed > 20 then
		-- Correndo: velocidade normal do som de passos do Roblox
		running.PlaybackSpeed = 1.85
	else
		-- Andando normal: som de caminhada mais lento
		running.PlaybackSpeed = 1.15
	end
end

function R15Animator.Start()
	-- Pré-carrega o som de pulo para tocar sem atraso no primeiro pulo duplo
	task.spawn(function()
		local s = Instance.new("Sound")
		s.SoundId = Constants.Sounds.DoubleJump
		pcall(function()
			ContentProvider:PreloadAsync({ s })
		end)
		s:Destroy()
	end)

	-- PreSimulation (Stepped) roda após o Animator e antes da simulação física, evitando que .Transform seja sobrescrito
	RunService.PreSimulation:Connect(function(dt: number)
		local now = os.clock()
		local stateAlpha = math.clamp(dt * 12, 0, 1)

		for character, rig in rigs do
			if not character.Parent or rig.Humanoid.Health <= 0 then
				continue
			end

			if rig.JointCount < #JOINT_SPECS then
				refreshJoints(rig)
			end

			local actionOffsets = computeActionOffsets(rig, now)
			if actionOffsets then
				applyPose(rig, actionOffsets, 1)
			else
				applyPose(rig, computeStateOffsets(rig, now), stateAlpha)
			end
		end
	end)

	-- Heartbeat roda depois do RbxCharacterSounds para controlar velocidade e silêncio dos passos
	RunService.Heartbeat:Connect(function()
		for character, rig in rigs do
			if character.Parent and rig.Humanoid.Health > 0 then
				updateFootstepSound(rig)
			end
		end
	end)
end

return R15Animator
