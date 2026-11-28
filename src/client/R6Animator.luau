--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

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
	Joints: JointMap,
	Defaults: { [Motor6D]: CFrame },
	ActionName: string?,
	ActionEnd: number,
	ActionDuration: number,
	ComboStep: number,
}

local rigs: { [Model]: TrackedRig } = {}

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

local function spawnFistFlame(character: Model, limbName: string)
	local limb = character:FindFirstChild(limbName) :: BasePart?
	if not limb then
		return
	end

	local flame = Instance.new("Part")
	flame.Shape = Enum.PartType.Ball
	flame.Size = Vector3.new(1.1, 1.1, 1.1)
	flame.Material = Enum.Material.Neon
	flame.Color = Color3.fromRGB(255, 110, 25)
	flame.Transparency = 0.25
	flame.CanCollide = false
	flame.Massless = true
	flame.CFrame = limb.CFrame * CFrame.new(0, -0.9, 0)
	flame.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = flame
	weld.Parent = flame

	Debris:AddItem(flame, 0.18)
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
		Joints = joints,
		Defaults = {},
		ActionName = nil,
		ActionEnd = 0,
		ActionDuration = 0.25,
		ComboStep = 1,
	}
	captureDefaults(rig)
	rigs[character] = rig

	character.Destroying:Connect(function()
		rigs[character] = nil
	end)
end

function R6Animator.PlayM1(character: Model, comboStep: number)
	R6Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local duration = if comboStep >= Constants.Combat.MaxCombo then 0.38 else 0.24
	rig.ActionName = "M1"
	rig.ComboStep = comboStep
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration

	if comboStep == 1 or comboStep == 3 then
		spawnFistFlame(character, "Right Arm")
	elseif comboStep == 2 then
		spawnFistFlame(character, "Left Arm")
	else
		spawnFistFlame(character, "Right Arm")
		spawnFistFlame(character, "Left Arm")
	end
end

local function applyPose(rig: TrackedRig, offsets: { [Motor6D?]: CFrame }, alpha: number)
	for joint, defaultC0 in rig.Defaults do
		local targetOffset = offsets[joint] or CFrame.identity
		local goalC0 = defaultC0 * targetOffset
		joint.C0 = joint.C0:Lerp(goalC0, alpha)
	end
end

local function computeActionOffsets(rig: TrackedRig, now: number): { [Motor6D?]: CFrame }?
	if not rig.ActionName or now >= rig.ActionEnd then
		rig.ActionName = nil
		return nil
	end

	local j = rig.Joints
	local elapsed = rig.ActionDuration - (rig.ActionEnd - now)
	local p = math.clamp(elapsed / rig.ActionDuration, 0, 1)
	-- Curva rápida de ida e volta para o soco ter impacto
	local swing = math.sin(math.min(p * 1.35, 1) * math.pi)
	local step = rig.ComboStep

	if step == 1 then
		-- Jab direito
		return {
			[j.RootJoint] = CFrame.Angles(0, 0, math.rad(-26 * swing)),
			[j.RightShoulder] = CFrame.Angles(0, math.rad(15 * swing), math.rad(95 * swing)),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(25 * swing)),
		}
	elseif step == 2 then
		-- Cruzado esquerdo
		return {
			[j.RootJoint] = CFrame.Angles(0, 0, math.rad(28 * swing)),
			[j.LeftShoulder] = CFrame.Angles(0, math.rad(-15 * swing), math.rad(-98 * swing)),
			[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(-25 * swing)),
		}
	elseif step == 3 then
		-- Gancho direito (uppercut)
		return {
			[j.RootJoint] = CFrame.Angles(math.rad(-10 * swing), 0, math.rad(-22 * swing)),
			[j.RightShoulder] = CFrame.Angles(math.rad(-12 * swing), 0, math.rad(135 * swing)),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(30 * swing)),
		}
	else
		-- Finisher com os dois punhos
		return {
			[j.RootJoint] = CFrame.Angles(math.rad(18 * swing), 0, 0),
			[j.RightShoulder] = CFrame.Angles(math.rad(12 * swing), 0, math.rad(115 * swing)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(12 * swing), 0, math.rad(-115 * swing)),
		}
	end
end

local function computeStateOffsets(rig: TrackedRig, now: number): { [Motor6D?]: CFrame }
	local j = rig.Joints
	local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle

	if state == Constants.States.Blocking then
		return {
			[j.RootJoint] = CFrame.Angles(0, 0, math.rad(12)),
			[j.RightShoulder] = CFrame.Angles(math.rad(38), 0, math.rad(82)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-38), 0, math.rad(-82)),
		}
	elseif state == Constants.States.Dashing then
		return {
			[j.RootJoint] = CFrame.Angles(math.rad(22), 0, 0),
			[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(-42)),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(42)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-28)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(32)),
		}
	elseif state == Constants.States.Stunned or state == Constants.States.Ragdolled then
		return {
			[j.RootJoint] = CFrame.Angles(math.rad(-22), 0, 0),
			[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(35)),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(-35)),
			[j.Neck] = CFrame.Angles(math.rad(-20), 0, 0),
		}
	end

	-- Locomoção padrão R6 (parado, andando, correndo ou no ar)
	local velocity = rig.RootPart.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local humState = rig.Humanoid:GetState()

	if humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall then
		return {
			[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(125)),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(-125)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(22)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(12)),
		}
	elseif flatSpeed > 2 then
		local freq = if flatSpeed > 20 then 14 else 10
		local amp = math.clamp(flatSpeed / 24, 0.35, 1) * 48
		local swing = math.sin(now * freq) * amp
		return {
			[j.RootJoint] = CFrame.Angles(math.rad(if flatSpeed > 20 then 10 else 4), 0, 0),
			[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(-swing)),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(-swing)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(swing)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(swing)),
		}
	end

	-- Idle com leve respiração de guarda
	local breath = math.sin(now * 2.5) * 3
	return {
		[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(8 + breath)),
		[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(-8 - breath)),
	}
end

function R6Animator.Start()
	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		local alpha = math.clamp(dt * 24, 0, 1)

		for character, rig in rigs do
			if not character.Parent or rig.Humanoid.Health <= 0 then
				continue
			end

			local actionOffsets = computeActionOffsets(rig, now)
			if actionOffsets then
				applyPose(rig, actionOffsets, math.clamp(dt * 32, 0, 1))
			else
				applyPose(rig, computeStateOffsets(rig, now), alpha)
			end
		end
	end)
end

return R6Animator
