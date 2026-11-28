--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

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

local function easeOutCubic(t: number): number
	local inv = 1 - t
	return 1 - inv * inv * inv
end

local function easeInOutQuad(t: number): number
	if t < 0.5 then
		return 2 * t * t
	end
	return 1 - ((-2 * t + 2) ^ 2) / 2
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
	flame.Transparency = 0.2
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
		{ Size = flame.Size * 1.4, Transparency = 1 }
	):Play()

	Debris:AddItem(flame, 0.22)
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
		ActionDuration = 0.28,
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

	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	local duration = if isFinisher then 0.44 else 0.30
	rig.ActionName = "M1"
	rig.ComboStep = comboStep
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration

	if comboStep == 1 or comboStep == 3 then
		spawnFistFlame(character, "Right Arm", false)
	elseif comboStep == 2 then
		spawnFistFlame(character, "Left Arm", false)
	else
		spawnFistFlame(character, "Right Arm", true)
		spawnFistFlame(character, "Left Arm", true)
	end
end

local function applyPose(rig: TrackedRig, offsets: { [Motor6D?]: CFrame }, alpha: number)
	for joint, defaultC0 in rig.Defaults do
		local targetOffset = offsets[joint] or CFrame.identity
		local goalC0 = defaultC0 * targetOffset
		joint.C0 = joint.C0:Lerp(goalC0, alpha)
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

local function computeM1Keyframes(rig: TrackedRig, step: number): ({ [Motor6D?]: CFrame }, { [Motor6D?]: CFrame }, { [Motor6D?]: CFrame })
	local j = rig.Joints

	-- Postura base de guarda para transição natural
	local guardPose = {
		[j.RootJoint] = CFrame.new(0, 0, -0.05) * CFrame.Angles(math.rad(6), 0, math.rad(16)),
		[j.Neck] = CFrame.Angles(math.rad(-4), 0, math.rad(-16)),
		[j.RightShoulder] = CFrame.Angles(math.rad(18), math.rad(12), math.rad(42)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(-22), math.rad(-12), math.rad(-54)),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(-16)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-18)),
	}

	if step == 1 then
		-- M1-1: Jab direito rápido com rotação de tronco e passo
		local windup = {
			[j.RootJoint] = CFrame.new(0, -0.1, -0.08) * CFrame.Angles(math.rad(-4), 0, math.rad(28)),
			[j.Neck] = CFrame.Angles(math.rad(4), 0, math.rad(-28)),
			[j.RightShoulder] = CFrame.Angles(math.rad(8), 0, math.rad(-28)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-26), 0, math.rad(-68)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-24)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-22)),
		}
		local strike = {
			[j.RootJoint] = CFrame.new(0, 0.35, -0.12) * CFrame.Angles(math.rad(16), math.rad(5), math.rad(-42)),
			[j.Neck] = CFrame.Angles(math.rad(-10), 0, math.rad(42)),
			[j.RightShoulder] = CFrame.Angles(math.rad(16), math.rad(18), math.rad(102)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-14), 0, math.rad(-25)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(26)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(20)),
		}
		return guardPose, windup, strike
	elseif step == 2 then
		-- M1-2: Cruzado esquerdo potente
		local windup = {
			[j.RootJoint] = CFrame.new(0, -0.05, -0.1) * CFrame.Angles(math.rad(-2), 0, math.rad(-35)),
			[j.Neck] = CFrame.Angles(0, 0, math.rad(35)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-10), 0, math.rad(32)),
			[j.RightShoulder] = CFrame.Angles(math.rad(25), 0, math.rad(62)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(20)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(22)),
		}
		local strike = {
			[j.RootJoint] = CFrame.new(0, 0.38, -0.14) * CFrame.Angles(math.rad(18), math.rad(-8), math.rad(48)),
			[j.Neck] = CFrame.Angles(math.rad(-12), 0, math.rad(-48)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-28), math.rad(-22), math.rad(-98)),
			[j.RightShoulder] = CFrame.Angles(math.rad(22), 0, math.rad(20)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-24)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-28)),
		}
		return guardPose, windup, strike
	elseif step == 3 then
		-- M1-3: Uppercut direito ascendente
		local windup = {
			[j.RootJoint] = CFrame.new(0, -0.1, -0.28) * CFrame.Angles(math.rad(16), 0, math.rad(34)),
			[j.Neck] = CFrame.Angles(math.rad(-14), 0, math.rad(-34)),
			[j.RightShoulder] = CFrame.Angles(math.rad(-10), 0, math.rad(-38)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-28), 0, math.rad(-58)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-28)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-26)),
		}
		local strike = {
			[j.RootJoint] = CFrame.new(0, 0.35, 0.14) * CFrame.Angles(math.rad(-12), math.rad(8), math.rad(-38)),
			[j.Neck] = CFrame.Angles(math.rad(8), 0, math.rad(38)),
			[j.RightShoulder] = CFrame.Angles(math.rad(14), math.rad(12), math.rad(146)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-16), 0, math.rad(24)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(28)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(18)),
		}
		return guardPose, windup, strike
	else
		-- M1-4: Finisher pesado com os dois punhos flamejantes
		local windup = {
			[j.RootJoint] = CFrame.new(0, -0.22, -0.24) * CFrame.Angles(math.rad(-18), 0, 0),
			[j.Neck] = CFrame.Angles(math.rad(14), 0, 0),
			[j.RightShoulder] = CFrame.Angles(math.rad(-15), 0, math.rad(-48)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(15), 0, math.rad(48)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-22)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(22)),
		}
		local strike = {
			[j.RootJoint] = CFrame.new(0, 0.55, -0.18) * CFrame.Angles(math.rad(26), 0, 0),
			[j.Neck] = CFrame.Angles(math.rad(-18), 0, 0),
			[j.RightShoulder] = CFrame.Angles(math.rad(20), math.rad(16), math.rad(112)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-20), math.rad(-16), math.rad(-112)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(26)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(22)),
		}
		return guardPose, windup, strike
	end
end

local function computeActionOffsets(rig: TrackedRig, now: number): { [Motor6D?]: CFrame }?
	if not rig.ActionName or now >= rig.ActionEnd then
		rig.ActionName = nil
		return nil
	end

	local elapsed = rig.ActionDuration - (rig.ActionEnd - now)
	local p = math.clamp(elapsed / rig.ActionDuration, 0, 1)
	local guardPose, windupPose, strikePose = computeM1Keyframes(rig, rig.ComboStep)

	-- 3 fases: 0..0.20 (antecipação), 0.20..0.46 (golpe explosivo), 0.46..1.00 (retorno fluido)
	if p < 0.20 then
		local t = easeOutCubic(p / 0.20)
		return lerpPoseTables(guardPose, windupPose, t, rig.Joints)
	elseif p < 0.46 then
		local t = easeOutCubic((p - 0.20) / 0.26)
		return lerpPoseTables(windupPose, strikePose, t, rig.Joints)
	else
		local t = easeInOutQuad((p - 0.46) / 0.54)
		return lerpPoseTables(strikePose, guardPose, t, rig.Joints)
	end
end

local function computeStateOffsets(rig: TrackedRig, now: number): { [Motor6D?]: CFrame }
	local j = rig.Joints
	local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle

	if state == Constants.States.Blocking then
		return {
			[j.RootJoint] = CFrame.new(0, 0, -0.15) * CFrame.Angles(math.rad(8), 0, math.rad(18)),
			[j.Neck] = CFrame.Angles(math.rad(-6), 0, math.rad(-18)),
			[j.RightShoulder] = CFrame.Angles(math.rad(42), math.rad(15), math.rad(88)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-42), math.rad(-15), math.rad(-88)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-18)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-20)),
		}
	elseif state == Constants.States.Dashing then
		return {
			[j.RootJoint] = CFrame.new(0, 0.1, -0.2) * CFrame.Angles(math.rad(28), 0, 0),
			[j.Neck] = CFrame.Angles(math.rad(-20), 0, 0),
			[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(-48)),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(48)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-32)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(36)),
		}
	elseif state == Constants.States.Stunned or state == Constants.States.Ragdolled then
		local shake = math.sin(now * 38) * 6
		return {
			[j.RootJoint] = CFrame.Angles(math.rad(-24), math.rad(shake), 0),
			[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(36)),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(-36)),
			[j.Neck] = CFrame.Angles(math.rad(-22), 0, math.rad(-shake)),
		}
	end

	-- Locomoção R6
	local velocity = rig.RootPart.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local humState = rig.Humanoid:GetState()

	if humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall then
		return {
			[j.RootJoint] = CFrame.Angles(math.rad(6), 0, 0),
			[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(118)),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(-118)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(26)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(14)),
		}
	elseif flatSpeed > 2 then
		local isSprinting = flatSpeed > 20
		local freq = if isSprinting then 15 else 10
		local amp = math.clamp(flatSpeed / 24, 0.35, 1) * 52
		local swing = math.sin(now * freq) * amp
		local bounce = math.abs(math.sin(now * freq)) * (if isSprinting then 0.14 else 0.06)
		return {
			[j.RootJoint] = CFrame.new(0, 0, bounce) * CFrame.Angles(math.rad(if isSprinting then 14 else 5), 0, math.rad(swing * 0.15)),
			[j.Neck] = CFrame.Angles(math.rad(if isSprinting then -8 else -2), 0, math.rad(-swing * 0.15)),
			[j.RightShoulder] = CFrame.Angles(math.rad(8), 0, math.rad(-swing * 0.9)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-8), 0, math.rad(-swing * 0.9)),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(swing)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(swing)),
		}
	end

	-- Idle de combate (guarda leve + respiração)
	local breath = math.sin(now * 2.8)
	return {
		[j.RootJoint] = CFrame.new(0, 0, breath * 0.04) * CFrame.Angles(math.rad(3), 0, math.rad(12)),
		[j.Neck] = CFrame.Angles(math.rad(-2), 0, math.rad(-12)),
		[j.RightShoulder] = CFrame.Angles(math.rad(14), math.rad(10), math.rad(28 + breath * 3)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(-16), math.rad(-10), math.rad(-38 - breath * 3)),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(-10)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-10)),
	}
end

function R6Animator.Start()
	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		local stateAlpha = math.clamp(dt * 20, 0, 1)

		for character, rig in rigs do
			if not character.Parent or rig.Humanoid.Health <= 0 then
				continue
			end

			local actionOffsets = computeActionOffsets(rig, now)
			if actionOffsets then
				-- Durante o golpe aplica a curva diretamente (com leve suavização) para manter a velocidade de impacto
				applyPose(rig, actionOffsets, math.clamp(dt * 55, 0, 1))
			else
				applyPose(rig, computeStateOffsets(rig, now), stateAlpha)
			end
		end
	end)
end

return R6Animator
