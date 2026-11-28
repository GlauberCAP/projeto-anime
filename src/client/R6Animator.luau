--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local NatsuConfig = require(Shared:WaitForChild("Characters"):WaitForChild("Natsu"))

local R6Animator = {}

type JointMap = {
	RootJoint: Motor6D?,
	RightShoulder: Motor6D?,
	LeftShoulder: Motor6D?,
	RightHip: Motor6D?,
	LeftHip: Motor6D?,
	Neck: Motor6D?,
}

type TrackedRig = {
	Character: Model,
	Humanoid: Humanoid,
	RootPart: BasePart,
	Animator: Animator?,
	Joints: JointMap,
	Defaults: { [Motor6D]: CFrame },
	Tracks: { [string]: AnimationTrack },
	ActionName: string?,
	ActionEnd: number,
	ActionDuration: number,
	HitstopEnd: number,
	ComboStep: number,
}

local rigs: { [Model]: TrackedRig } = {}

local function easeOutQuart(t: number): number
	local inv = 1 - t
	return 1 - inv * inv * inv * inv
end

local function easeOutBack(t: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * ((t - 1) ^ 3) + c1 * ((t - 1) ^ 2)
end

local function easeInOutSine(t: number): number
	return -(math.cos(math.pi * t) - 1) / 2
end

local function captureDefaults(rig: TrackedRig)
	for _, joint in rig.Joints :: { [string]: Motor6D? } do
		if joint then
			rig.Defaults[joint] = joint.C0
		end
	end
end

local function findR6Joints(character: Model): JointMap?
	local root = character:FindFirstChild("HumanoidRootPart")
	local torso = character:FindFirstChild("Torso")
	if not root or not torso then
		return nil
	end

	return {
		RootJoint = root:FindFirstChild("RootJoint") :: Motor6D?,
		RightShoulder = torso:FindFirstChild("Right Shoulder") :: Motor6D?,
		LeftShoulder = torso:FindFirstChild("Left Shoulder") :: Motor6D?,
		RightHip = torso:FindFirstChild("Right Hip") :: Motor6D?,
		LeftHip = torso:FindFirstChild("Left Hip") :: Motor6D?,
		Neck = torso:FindFirstChild("Neck") :: Motor6D?,
	}
end

local function spawnSlashVFX(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	local tilt = if comboStep == 1
		then CFrame.Angles(0, 0, math.rad(-18))
		elseif comboStep == 2 then CFrame.Angles(0, 0, math.rad(18))
		elseif comboStep == 3 then CFrame.Angles(0, 0, math.rad(-68))
		else CFrame.Angles(math.rad(10), 0, 0)

	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.18, 2.4, 2.4)
	ring.Material = Enum.Material.Neon
	ring.Color = if isFinisher then Color3.fromRGB(255, 70, 15) else Color3.fromRGB(255, 145, 40)
	ring.Transparency = 0.25
	ring.Anchored = true
	ring.CanCollide = false
	ring.CFrame = root.CFrame * CFrame.new(0, 0.2, -2.5) * tilt * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	local targetSize = if isFinisher then Vector3.new(0.12, 8.5, 8.5) else Vector3.new(0.1, 5.4, 5.4)
	TweenService:Create(
		ring,
		TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = targetSize,
			Transparency = 1,
			CFrame = ring.CFrame * CFrame.new(0, 0, -1.2),
		}
	):Play()

	Debris:AddItem(ring, 0.2)
end

local function spawnFistFlame(character: Model, limbName: string, isFinisher: boolean)
	local limb = character:FindFirstChild(limbName) :: BasePart?
	if not limb then
		return
	end

	local flame = Instance.new("Part")
	flame.Shape = Enum.PartType.Ball
	flame.Size = if isFinisher then Vector3.new(1.5, 1.5, 1.5) else Vector3.new(0.95, 0.95, 0.95)
	flame.Material = Enum.Material.Neon
	flame.Color = if isFinisher then Color3.fromRGB(255, 75, 15) else Color3.fromRGB(255, 130, 30)
	flame.Transparency = 0.18
	flame.CanCollide = false
	flame.Massless = true
	flame.CFrame = limb.CFrame * CFrame.new(0, -1, 0)
	flame.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = flame
	weld.Parent = flame

	TweenService:Create(
		flame,
		TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = flame.Size * 1.45, Transparency = 1 }
	):Play()

	Debris:AddItem(flame, 0.22)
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

function R6Animator.BindCharacter(character: Model)
	if rigs[character] then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.RigType ~= Enum.HumanoidRigType.R6 then
		return
	end

	local joints = findR6Joints(character)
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
		Tracks = {},
		ActionName = nil,
		ActionEnd = 0,
		ActionDuration = 0.28,
		HitstopEnd = 0,
		ComboStep = 1,
	}
	captureDefaults(rig)
	rigs[character] = rig

	character.Destroying:Connect(function()
		rigs[character] = nil
	end)
end

function R6Animator.TriggerHitstop(character: Model, duration: number)
	local rig = rigs[character]
	if not rig then
		return
	end
	local now = os.clock()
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

function R6Animator.PlayM1(character: Model, comboStep: number)
	R6Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	if comboStep == 1 or comboStep == 3 then
		spawnFistFlame(character, "Right Arm", false)
	elseif comboStep == 2 then
		spawnFistFlame(character, "Left Arm", false)
	else
		spawnFistFlame(character, "Right Arm", true)
		spawnFistFlame(character, "Left Arm", true)
	end
	spawnSlashVFX(character, comboStep)

	-- Se houver AnimationId real configurado em Natsu.luau, toca ela direto
	local customId = NatsuConfig.Animations.M1[comboStep] or ""
	local track = getOrLoadTrack(rig, "M1_" .. tostring(comboStep), customId)
	if track then
		track.Priority = Enum.AnimationPriority.Action2
		track:Play(0.05, 1, 1.15)
		return
	end

	local duration = if isFinisher then 0.42 else 0.28
	rig.ActionName = "M1"
	rig.ComboStep = comboStep
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration
end

local function applyPose(rig: TrackedRig, offsets: { [Motor6D?]: CFrame }, alpha: number)
	for joint, defaultC0 in rig.Defaults do
		local targetOffset = offsets[joint] or CFrame.identity
		local goalC0 = defaultC0 * targetOffset
		joint.C0 = if alpha >= 1 then goalC0 else joint.C0:Lerp(goalC0, alpha)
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

local function computeM1Keyframes(rig: TrackedRig, step: number): ({ [Motor6D?]: CFrame }, { [Motor6D?]: CFrame }, { [Motor6D?]: CFrame }, { [Motor6D?]: CFrame })
	local j = rig.Joints

	local guardPose = {
		[j.RootJoint] = CFrame.new(0, 0, -0.08) * CFrame.Angles(math.rad(8), 0, math.rad(18)),
		[j.Neck] = CFrame.Angles(math.rad(-6), 0, math.rad(-18)),
		[j.RightShoulder] = CFrame.Angles(math.rad(20), math.rad(14), math.rad(48)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(-24), math.rad(-14), math.rad(-58)),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(-18)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-18)),
	}

	if step == 1 then
		-- M1-1: Snap Jab direito com torção de quadril e ombro
		local windup = {
			[j.RootJoint] = CFrame.new(0, -0.15, -0.14) * CFrame.Angles(math.rad(-6), math.rad(-5), math.rad(36)),
			[j.Neck] = CFrame.Angles(math.rad(4), 0, math.rad(-36)),
			[j.RightShoulder] = CFrame.Angles(math.rad(12), math.rad(-10), math.rad(-38)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-32), 0, math.rad(-75)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-28)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-26)),
		}
		local peak = {
			[j.RootJoint] = CFrame.new(0, 0.45, -0.16) * CFrame.Angles(math.rad(22), math.rad(8), math.rad(-52)),
			[j.Neck] = CFrame.Angles(math.rad(-14), 0, math.rad(52)),
			[j.RightShoulder] = CFrame.Angles(math.rad(22), math.rad(24), math.rad(108)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-18), 0, math.rad(-28)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(32)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(24)),
		}
		local follow = {
			[j.RootJoint] = CFrame.new(0, 0.25, -0.1) * CFrame.Angles(math.rad(14), math.rad(4), math.rad(-32)),
			[j.Neck] = CFrame.Angles(math.rad(-8), 0, math.rad(32)),
			[j.RightShoulder] = CFrame.Angles(math.rad(18), math.rad(16), math.rad(86)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-20), 0, math.rad(-42)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(16)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(12)),
		}
		return guardPose, windup, peak, follow
	elseif step == 2 then
		-- M1-2: Cruzado esquerdo girando o corpo inteiro
		local windup = {
			[j.RootJoint] = CFrame.new(0, -0.12, -0.14) * CFrame.Angles(math.rad(-4), math.rad(6), math.rad(-42)),
			[j.Neck] = CFrame.Angles(0, 0, math.rad(42)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-14), math.rad(10), math.rad(42)),
			[j.RightShoulder] = CFrame.Angles(math.rad(30), 0, math.rad(72)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(24)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(26)),
		}
		local peak = {
			[j.RootJoint] = CFrame.new(0, 0.48, -0.18) * CFrame.Angles(math.rad(22), math.rad(-10), math.rad(58)),
			[j.Neck] = CFrame.Angles(math.rad(-14), 0, math.rad(-58)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-34), math.rad(-26), math.rad(-104)),
			[j.RightShoulder] = CFrame.Angles(math.rad(24), 0, math.rad(26)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-28)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-34)),
		}
		local follow = {
			[j.RootJoint] = CFrame.new(0, 0.25, -0.1) * CFrame.Angles(math.rad(14), math.rad(-4), math.rad(36)),
			[j.Neck] = CFrame.Angles(math.rad(-8), 0, math.rad(-36)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-26), math.rad(-16), math.rad(-84)),
			[j.RightShoulder] = CFrame.Angles(math.rad(22), 0, math.rad(42)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-14)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-18)),
		}
		return guardPose, windup, peak, follow
	elseif step == 3 then
		-- M1-3: Uppercut ascendente saindo de baixo
		local windup = {
			[j.RootJoint] = CFrame.new(0, -0.1, -0.36) * CFrame.Angles(math.rad(20), 0, math.rad(40)),
			[j.Neck] = CFrame.Angles(math.rad(-16), 0, math.rad(-40)),
			[j.RightShoulder] = CFrame.Angles(math.rad(-12), 0, math.rad(-48)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-30), 0, math.rad(-64)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-34)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-30)),
		}
		local peak = {
			[j.RootJoint] = CFrame.new(0, 0.42, 0.22) * CFrame.Angles(math.rad(-16), math.rad(10), math.rad(-44)),
			[j.Neck] = CFrame.Angles(math.rad(12), 0, math.rad(44)),
			[j.RightShoulder] = CFrame.Angles(math.rad(16), math.rad(16), math.rad(158)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-18), 0, math.rad(32)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(34)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(20)),
		}
		local follow = {
			[j.RootJoint] = CFrame.new(0, 0.2, 0.08) * CFrame.Angles(math.rad(-6), math.rad(4), math.rad(-22)),
			[j.Neck] = CFrame.Angles(math.rad(4), 0, math.rad(22)),
			[j.RightShoulder] = CFrame.Angles(math.rad(18), math.rad(12), math.rad(118)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-20), 0, math.rad(-25)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(16)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(10)),
		}
		return guardPose, windup, peak, follow
	else
		-- M1-4: Finisher pesado com salto e impacto duplo
		local windup = {
			[j.RootJoint] = CFrame.new(0, -0.28, -0.3) * CFrame.Angles(math.rad(-22), 0, 0),
			[j.Neck] = CFrame.Angles(math.rad(18), 0, 0),
			[j.RightShoulder] = CFrame.Angles(math.rad(-18), 0, math.rad(-58)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(18), 0, math.rad(58)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-26)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(26)),
		}
		local peak = {
			[j.RootJoint] = CFrame.new(0, 0.65, -0.22) * CFrame.Angles(math.rad(32), 0, 0),
			[j.Neck] = CFrame.Angles(math.rad(-22), 0, 0),
			[j.RightShoulder] = CFrame.Angles(math.rad(24), math.rad(18), math.rad(116)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-24), math.rad(-18), math.rad(-116)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(32)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(28)),
		}
		local follow = {
			[j.RootJoint] = CFrame.new(0, 0.35, -0.16) * CFrame.Angles(math.rad(18), 0, 0),
			[j.Neck] = CFrame.Angles(math.rad(-12), 0, 0),
			[j.RightShoulder] = CFrame.Angles(math.rad(18), math.rad(14), math.rad(88)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-18), math.rad(-14), math.rad(-88)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(18)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(14)),
		}
		return guardPose, windup, peak, follow
	end
end

local function computeActionOffsets(rig: TrackedRig, now: number): { [Motor6D?]: CFrame }?
	if not rig.ActionName then
		return nil
	end
	if now < rig.HitstopEnd then
		-- Congela no frame exato do impacto (hitstop)
		now = rig.HitstopEnd - 0.01
	end
	if now >= rig.ActionEnd then
		rig.ActionName = nil
		return nil
	end

	local elapsed = rig.ActionDuration - (rig.ActionEnd - now)
	local p = math.clamp(elapsed / rig.ActionDuration, 0, 1)
	local guardPose, windupPose, peakPose, followPose = computeM1Keyframes(rig, rig.ComboStep)

	-- 4 etapas sem dupla interpolação: 0..0.14 (antecipação) -> 0.14..0.34 (explosão) -> 0.34..0.58 (acompanhamento) -> 0.58..1.00 (retorno)
	if p < 0.14 then
		local t = easeOutQuart(p / 0.14)
		return lerpPoseTables(guardPose, windupPose, t, rig.Joints)
	elseif p < 0.34 then
		local t = easeOutBack((p - 0.14) / 0.20)
		return lerpPoseTables(windupPose, peakPose, t, rig.Joints)
	elseif p < 0.58 then
		local t = easeInOutSine((p - 0.34) / 0.24)
		return lerpPoseTables(peakPose, followPose, t, rig.Joints)
	else
		local t = easeInOutSine((p - 0.58) / 0.42)
		return lerpPoseTables(followPose, guardPose, t, rig.Joints)
	end
end

local function computeStateOffsets(rig: TrackedRig, now: number): { [Motor6D?]: CFrame }
	local j = rig.Joints
	local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle

	if state == Constants.States.Blocking then
		return {
			[j.RootJoint] = CFrame.new(0, 0, -0.16) * CFrame.Angles(math.rad(10), 0, math.rad(20)),
			[j.Neck] = CFrame.Angles(math.rad(-8), 0, math.rad(-20)),
			[j.RightShoulder] = CFrame.Angles(math.rad(44), math.rad(16), math.rad(90)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-44), math.rad(-16), math.rad(-90)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-20)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-22)),
		}
	elseif state == Constants.States.Dashing then
		return {
			[j.RootJoint] = CFrame.new(0, 0.12, -0.24) * CFrame.Angles(math.rad(34), 0, 0),
			[j.Neck] = CFrame.Angles(math.rad(-24), 0, 0),
			[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(-54)),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(54)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-34)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(38)),
		}
	elseif state == Constants.States.Stunned or state == Constants.States.Ragdolled then
		local shake = math.sin(now * 42) * 7
		return {
			[j.RootJoint] = CFrame.Angles(math.rad(-26), math.rad(shake), 0),
			[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(38)),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(-38)),
			[j.Neck] = CFrame.Angles(math.rad(-24), 0, math.rad(-shake)),
		}
	end

	-- Locomoção R6 estilo anime
	local velocity = rig.RootPart.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local humState = rig.Humanoid:GetState()

	if humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall then
		return {
			[j.RootJoint] = CFrame.Angles(math.rad(8), 0, 0),
			[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(122)),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(-122)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(28)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(12)),
		}
	elseif flatSpeed > 2 then
		local isSprinting = flatSpeed > 20
		local freq = if isSprinting then 16 else 10
		local amp = math.clamp(flatSpeed / 24, 0.35, 1) * 58
		local swing = math.sin(now * freq) * amp
		local bounce = math.abs(math.sin(now * freq)) * (if isSprinting then 0.18 else 0.07)

		if isSprinting then
			-- Corrida inclinada para frente (estilo anime)
			return {
				[j.RootJoint] = CFrame.new(0, 0, bounce - 0.12) * CFrame.Angles(math.rad(28), 0, math.rad(swing * 0.18)),
				[j.Neck] = CFrame.Angles(math.rad(-22), 0, math.rad(-swing * 0.18)),
				[j.RightShoulder] = CFrame.Angles(math.rad(-10), 0, math.rad(-52 + swing * 0.25)),
				[j.LeftShoulder] = CFrame.Angles(math.rad(10), 0, math.rad(52 + swing * 0.25)),
				[j.RightHip] = CFrame.Angles(0, 0, math.rad(swing)),
				[j.LeftHip] = CFrame.Angles(0, 0, math.rad(swing)),
			}
		end

		return {
			[j.RootJoint] = CFrame.new(0, 0, bounce) * CFrame.Angles(math.rad(6), 0, math.rad(swing * 0.15)),
			[j.Neck] = CFrame.Angles(math.rad(-3), 0, math.rad(-swing * 0.15)),
			[j.RightShoulder] = CFrame.Angles(math.rad(10), 0, math.rad(-swing * 0.9)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-10), 0, math.rad(-swing * 0.9)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(swing)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(swing)),
		}
	end

	-- Idle de combate
	local breath = math.sin(now * 3.0)
	return {
		[j.RootJoint] = CFrame.new(0, 0, breath * 0.05 - 0.04) * CFrame.Angles(math.rad(5), 0, math.rad(16)),
		[j.Neck] = CFrame.Angles(math.rad(-4), 0, math.rad(-16)),
		[j.RightShoulder] = CFrame.Angles(math.rad(18), math.rad(12), math.rad(42 + breath * 4)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(-20), math.rad(-12), math.rad(-52 - breath * 4)),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(-14)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-14)),
	}
end

function R6Animator.Start()
	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		local stateAlpha = math.clamp(dt * 18, 0, 1)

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

return R6Animator
