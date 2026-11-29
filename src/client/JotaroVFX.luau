--!strict

-- VFX próprios do Jotaro Kujo & Star Platinum (JoJo Parte 3):
-- Clona o Stand R15 pré-montado com peças do catálogo do Roblox, anima suas juntas via PreSimulation (.Transform)
-- e gera efeitos 3D para Star Finger, Star Breaker, Ora Ora Ora e Inalar.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BrawlerBase = require(Shared:WaitForChild("AnimationPacks"):WaitForChild("BrawlerBase"))
local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local JotaroVFX = {}

local STAND_PURPLE = Color3.fromRGB(134, 88, 232)
local STAND_AURA = Color3.fromRGB(186, 108, 255)
local STAND_CORE = Color3.fromRGB(235, 210, 255)
local STAND_GOLD = Color3.fromRGB(242, 198, 72)
local WIND_CYAN = Color3.fromRGB(205, 240, 255)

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

type PoseMap = { [string]: CFrame }

type StandRig = {
	Model: Model,
	Root: BasePart,
	Head: BasePart?,
	RightHand: BasePart?,
	Highlight: Highlight?,
	Joints: { [string]: Instance },
	LastPose: PoseMap,
	PartBaseTrans: { [BasePart]: number },
}

local function makeVFXFolder(): Folder
	local existing = Workspace:FindFirstChild("AnimeVFXFolder")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "AnimeVFXFolder"
	folder.Parent = Workspace
	return folder
end

local function isAnimJoint(inst: Instance?): boolean
	return inst ~= nil and (inst:IsA("AnimationConstraint") or inst:IsA("Motor6D"))
end

local function resolveStandJoints(model: Model): { [string]: Instance }
	local out: { [string]: Instance } = {}
	for _, spec in JOINT_SPECS do
		local part = model:FindFirstChild(spec.Part)
		local joint: Instance? = if part then part:FindFirstChild(spec.Motor) else nil
		if not isAnimJoint(joint) and part then
			joint = part:FindFirstChildWhichIsA("AnimationConstraint") or part:FindFirstChildOfClass("Motor6D")
		end
		if not isAnimJoint(joint) then
			local found = model:FindFirstChild(spec.Motor, true)
			if isAnimJoint(found) then
				joint = found
			end
		end
		if isAnimJoint(joint) then
			out[spec.Key] = joint :: Instance
		end
	end
	return out
end

local function createFallbackStandModel(originCF: CFrame): StandRig
	local model = Instance.new("Model")
	model.Name = "StarPlatinumStand"

	local function makePart(name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, tr: number): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = col
		p.Material = mat
		p.Transparency = tr
		p.Anchored = name == "HumanoidRootPart"
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = cf
		p.Parent = model
		return p
	end

	local root = makePart("HumanoidRootPart", Vector3.new(2, 2, 1), originCF, STAND_PURPLE, Enum.Material.Neon, 1)
	local lowerTorso = makePart("LowerTorso", Vector3.new(2, 0.4, 1), originCF, STAND_PURPLE, Enum.Material.SmoothPlastic, 0.14)
	local torso = makePart("UpperTorso", Vector3.new(2.2, 1.8, 1.2), originCF * CFrame.new(0, 1.0, 0), STAND_PURPLE, Enum.Material.SmoothPlastic, 0.14)
	local head = makePart("Head", Vector3.new(1.18, 1.2, 1.18), torso.CFrame * CFrame.new(0, 1.5, 0), STAND_PURPLE, Enum.Material.SmoothPlastic, 0.14)
	local rHand = makePart("RightHand", Vector3.new(0.88, 2.0, 0.88), torso.CFrame * CFrame.new(1.5, 0.1, 0), STAND_PURPLE, Enum.Material.Neon, 0.18)
	local lHand = makePart("LeftHand", Vector3.new(0.88, 2.0, 0.88), torso.CFrame * CFrame.new(-1.5, 0.1, 0), STAND_PURPLE, Enum.Material.Neon, 0.18)

	local function link(name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = p0
		m.Part1 = p1
		m.C0 = c0
		m.C1 = c1
		m.Parent = p1
	end

	link("Root", root, lowerTorso, CFrame.new(0, -0.8, 0), CFrame.identity)
	link("Waist", lowerTorso, torso, CFrame.new(0, 0.2, 0), CFrame.new(0, -0.9, 0))
	link("Neck", torso, head, CFrame.new(0, 0.9, 0), CFrame.new(0, -0.6, 0))
	link("RightShoulder", torso, rHand, CFrame.new(1.5, 0.6, 0), CFrame.new(0, 0.7, 0))
	link("LeftShoulder", torso, lHand, CFrame.new(-1.5, 0.6, 0), CFrame.new(0, 0.7, 0))

	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R15
	hum.PlatformStand = true
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.Parent = model
	local anim = Instance.new("Animator")
	anim.Parent = hum

	model.PrimaryPart = root
	model.Parent = makeVFXFolder()
	return {
		Model = model,
		Root = root,
		Head = head,
		RightHand = rHand,
		Highlight = nil,
		Joints = resolveStandJoints(model),
		LastPose = {},
		PartBaseTrans = {
			[lowerTorso] = 0.14,
			[torso] = 0.14,
			[head] = 0.14,
			[rHand] = 0.18,
			[lHand] = 0.18,
		},
	}
end

-- Instancia o Star Platinum R15 completo pré-construído pelo servidor a partir do catálogo
local function spawnStarPlatinumStand(originCF: CFrame): StandRig
	local folder = ReplicatedStorage:FindFirstChild("StandTemplates")
	local template = if folder then folder:FindFirstChild("StarPlatinum") else nil
	if not template or not template:IsA("Model") then
		return createFallbackStandModel(originCF)
	end

	local clone = template:Clone()
	local root = clone:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		clone:Destroy()
		return createFallbackStandModel(originCF)
	end

	local hum = clone:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.PlatformStand = true
		hum.AutoRotate = false
		if not hum:FindFirstChildOfClass("Animator") then
			local anim = Instance.new("Animator")
			anim.Parent = hum
		end
	end

	local partBaseTrans: { [BasePart]: number } = {}
	for _, desc in clone:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			desc.Massless = true
			desc.CastShadow = false
			if desc == root then
				desc.Anchored = true
				desc.Transparency = 1
			else
				desc.Anchored = false
				partBaseTrans[desc] = desc.Transparency
			end
		end
	end

	clone:PivotTo(originCF)

	local hl = Instance.new("Highlight")
	hl.Name = "StandAuraHighlight"
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillColor = STAND_AURA
	hl.FillTransparency = 0.84
	hl.OutlineColor = STAND_CORE
	hl.OutlineTransparency = 0.20
	hl.Adornee = clone
	hl.Parent = clone

	clone.Parent = makeVFXFolder()
	AnimeVFX.SpawnShockwaveRing(originCF * CFrame.new(0, -0.5, 0), 0.8, 5.4, 0.5, STAND_AURA, 0.22)

	return {
		Model = clone,
		Root = root,
		Head = clone:FindFirstChild("Head") :: BasePart?,
		RightHand = (clone:FindFirstChild("RightHand") or clone:FindFirstChild("RightLowerArm")) :: BasePart?,
		Highlight = hl,
		Joints = resolveStandJoints(clone),
		LastPose = {},
		PartBaseTrans = partBaseTrans,
	}
end

local function applyStandPose(stand: StandRig, baseCF: CFrame, poseMap: PoseMap, alpha: number)
	stand.Root.CFrame = baseCF
	for jointName, joint in stand.Joints do
		if not joint.Parent then
			continue
		end
		local targetOffset = poseMap[jointName] or CFrame.identity
		local prevOffset = stand.LastPose[jointName] or CFrame.identity
		local blended = if alpha >= 1 then targetOffset else prevOffset:Lerp(targetOffset, alpha)
		stand.LastPose[jointName] = blended
		local animJoint: any = joint
		animJoint.Transform = blended
	end
end

local function setStandFadeAlpha(stand: StandRig, fadeOutAlpha: number)
	local a = math.clamp(fadeOutAlpha, 0, 1)
	for part, baseT in stand.PartBaseTrans do
		if part.Parent then
			part.Transparency = baseT + (1 - baseT) * a
		end
	end
	if stand.Highlight then
		stand.Highlight.FillTransparency = 0.84 + 0.16 * a
		stand.Highlight.OutlineTransparency = 0.20 + 0.80 * a
	end
end

function JotaroVFX.SpawnM1Stand(character: Model, comboStep: number)
	local limbName = if comboStep == 2
		then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
		elseif comboStep == 4 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")
	local isFinisher = comboStep >= 5
	AnimeVFX.AttachLimbTrail(character, limbName, STAND_CORE, STAND_AURA, if isFinisher then 0.34 else 0.20, if isFinisher then 0.95 else 0.68)
end

-- 1: Star Finger — Star Platinum surge estendendo os dedos luminosos roxos até 30 studs
function JotaroVFX.SpawnStarFinger(character: Model, aimDir: Vector3, range: number, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
	local stand = spawnStarPlatinumStand(CFrame.lookAt(root.Position + dir * 2.2 + Vector3.new(0, 0.4, 0), root.Position + dir * 12))

	local finger1 = Instance.new("Part")
	finger1.Name = "StarFingerBeam1"
	finger1.Color = STAND_AURA
	finger1.Material = Enum.Material.Neon
	finger1.Transparency = 0.06
	finger1.Anchored = true
	finger1.CanCollide = false
	finger1.CanQuery = false
	finger1.CanTouch = false
	finger1.CastShadow = false
	finger1.Parent = stand.Model

	local finger2 = finger1:Clone()
	finger2.Name = "StarFingerBeam2"
	finger2.Color = STAND_CORE
	finger2.Parent = stand.Model

	local drawBackPose: PoseMap = {
		Waist = BrawlerBase.AnglesDeg(-8, -24, 0),
		Neck = BrawlerBase.AnglesDeg(6, 22, 0),
		RightShoulder = BrawlerBase.AnglesDeg(42, 18, -14),
		RightElbow = BrawlerBase.ElbowBend(82),
		LeftShoulder = BrawlerBase.AnglesDeg(-12, 18, -14),
		LeftElbow = BrawlerBase.ElbowBend(68),
		RightHip = BrawlerBase.AnglesDeg(-18, 0, 8),
		RightKnee = BrawlerBase.KneeBend(34),
		LeftHip = BrawlerBase.AnglesDeg(16, 0, -8),
		LeftKnee = BrawlerBase.KneeBend(28),
	}

	local thrustPose: PoseMap = {
		Root = CFrame.new(0, -0.08, -0.10) * BrawlerBase.AnglesDeg(-6, 0, 0),
		Waist = BrawlerBase.AnglesDeg(6, 26, 0),
		Neck = BrawlerBase.AnglesDeg(2, -24, 0),
		RightShoulder = BrawlerBase.AnglesDeg(92, 0, -4),
		RightElbow = BrawlerBase.ElbowBend(2),
		LeftShoulder = BrawlerBase.AnglesDeg(-18, 18, -18),
		LeftElbow = BrawlerBase.ElbowBend(72),
		RightHip = BrawlerBase.AnglesDeg(-22, 0, 8),
		RightKnee = BrawlerBase.KneeBend(38),
		LeftHip = BrawlerBase.AnglesDeg(14, 0, -8),
		LeftKnee = BrawlerBase.KneeBend(26),
	}

	local startClock = os.clock()
	local flashRing = false
	local conn: RBXScriptConnection
	conn = RunService.PreSimulation:Connect(function(dt: number)
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.08, duration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent then
			conn:Disconnect()
			stand.Model:Destroy()
			return
		end

		local rightOff = Vector3.new(dir.Z, 0, -dir.X)
		local lateral = if rightOff.Magnitude > 0.01 then rightOff.Unit * 0.85 else Vector3.zero
		local standPos = root.Position + dir * 2.2 + lateral + Vector3.new(0, 0.55, 0)
		local baseCF = CFrame.lookAt(standPos, standPos + dir)
		local pose = if p < 0.16 then drawBackPose else thrustPose
		applyStandPose(stand, baseCF, pose, math.clamp(dt * 26, 0, 1))

		if p > 0.72 then
			setStandFadeAlpha(stand, (p - 0.72) / 0.28)
		end

		local ext = if p < 0.35 then 1 - ((1 - (p / 0.35)) ^ 3) else math.max(0, 1 - (p - 0.35) / 0.65)
		local len = math.max(1.2, range * ext)
		local origin = if stand.RightHand then (stand.RightHand.CFrame * CFrame.new(0, -0.2, 0)).Position else (baseCF.Position + dir * 1.4)
		local tip = origin + dir * len
		local beamRight = baseCF.RightVector * 0.13

		finger1.Size = Vector3.new(0.24, 0.24, len)
		finger1.CFrame = CFrame.lookAt((origin + tip) * 0.5 + beamRight, tip + beamRight)
		finger2.Size = Vector3.new(0.22, 0.22, len)
		finger2.CFrame = CFrame.lookAt((origin + tip) * 0.5 - beamRight, tip - beamRight)

		if not flashRing and ext > 0.5 then
			flashRing = true
			AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(origin + dir * 2, tip) * CFrame.Angles(math.rad(90), 0, 0), 0.7, 5.2, 0.5, STAND_AURA, 0.20)
		end
	end)
end

-- 2: Star Breaker — Star Platinum puxa o punho com relâmpagos e esmaga quebrando guarda e solo
function JotaroVFX.SpawnStarBreaker(character: Model, aimDir: Vector3, windup: number, totalDuration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
	local stand = spawnStarPlatinumStand(CFrame.lookAt(root.Position + dir * 2.4, root.Position + dir * 12))
	local startClock = os.clock()
	local slammed = false

	local chargePose: PoseMap = {
		Root = CFrame.new(0, -0.14, 0.12) * BrawlerBase.AnglesDeg(-6, -24, 0),
		Waist = BrawlerBase.AnglesDeg(-12, -34, 0),
		Neck = BrawlerBase.AnglesDeg(8, 32, 0),
		RightShoulder = BrawlerBase.AnglesDeg(-54, -18, 28),
		RightElbow = BrawlerBase.ElbowBend(78),
		LeftShoulder = BrawlerBase.AnglesDeg(74, -22, -16),
		LeftElbow = BrawlerBase.ElbowBend(38),
		RightHip = BrawlerBase.AnglesDeg(-24, 0, 12),
		RightKnee = BrawlerBase.KneeBend(42),
		LeftHip = BrawlerBase.AnglesDeg(24, 0, -12),
		LeftKnee = BrawlerBase.KneeBend(30),
	}

	local impactPose: PoseMap = {
		Root = CFrame.new(0, -0.10, -0.22) * BrawlerBase.AnglesDeg(10, 18, 0),
		Waist = BrawlerBase.AnglesDeg(18, 38, 0),
		Neck = BrawlerBase.AnglesDeg(-12, -30, 0),
		RightShoulder = BrawlerBase.AnglesDeg(94, 0, 0),
		RightElbow = BrawlerBase.ElbowBend(2),
		LeftShoulder = BrawlerBase.AnglesDeg(-32, 18, -26),
		LeftElbow = BrawlerBase.ElbowBend(58),
		RightHip = BrawlerBase.AnglesDeg(22, 0, 10),
		RightKnee = BrawlerBase.KneeBend(28),
		LeftHip = BrawlerBase.AnglesDeg(-30, 0, -10),
		LeftKnee = BrawlerBase.KneeBend(46),
	}

	local conn: RBXScriptConnection
	conn = RunService.PreSimulation:Connect(function(dt: number)
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.1, totalDuration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent then
			conn:Disconnect()
			stand.Model:Destroy()
			return
		end

		local liveDir = if root.Parent then root.CFrame.LookVector else dir
		local lungeDist = 2.2 + 2.4 * math.min(1, elapsed / math.max(0.1, windup))
		local baseCF = CFrame.lookAt(root.Position + liveDir * lungeDist + Vector3.new(0, 0.50, 0), root.Position + liveDir * 16)
		if elapsed < windup then
			applyStandPose(stand, baseCF, chargePose, math.clamp(dt * 18, 0, 1))
			if stand.RightHand and math.random() < 0.38 then
				AnimeVFX.SpawnLightningArcs(stand.RightHand.Position, 2, STAND_CORE, STAND_AURA, 2.2, 0.09, 0.12)
			end
		else
			applyStandPose(stand, baseCF, impactPose, math.clamp(dt * 34, 0, 1))
			if not slammed then
				slammed = true
				local slamPos = baseCF.Position + liveDir * 4.5
				AnimeVFX.PlayImpactFrame(STAND_AURA, 0.075, true)
				AnimeVFX.FlashSpeedLines(STAND_AURA, 0.32, 0.8)
				AnimeVFX.SpawnCelBurst(slamPos, 2.2, 13.5, STAND_CORE, STAND_AURA, 0.38, 20)
				AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos - Vector3.new(0, 1.5, 0)), 1.5, 13.5, 1.1, STAND_AURA, 0.32)
				AnimeVFX.SpawnGroundCrater(slamPos, 7.2, 12)
				AnimeVFX.SpawnGroundCrack(baseCF.Position, liveDir, 15.0, STAND_AURA)
			end
			if p > 0.74 then
				setStandFadeAlpha(stand, (p - 0.74) / 0.26)
			end
		end
	end)
end

-- 3: Ora Ora Ora — Star Platinum avança na frente desferindo rajada frenética de punhos
function JotaroVFX.SpawnOraBarrage(character: Model, aimDir: Vector3, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
	local stand = spawnStarPlatinumStand(CFrame.lookAt(root.Position + dir * 3.0, root.Position + dir * 14))
	local startClock = os.clock()
	local lastFist = 0

	local conn: RBXScriptConnection
	conn = RunService.PreSimulation:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.1, duration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent then
			conn:Disconnect()
			stand.Model:Destroy()
			return
		end

		local liveDir = if root.Parent then root.CFrame.LookVector else dir
		local hoverBob = math.sin(elapsed * 14) * 0.14
		local baseCF = CFrame.lookAt(root.Position + liveDir * 3.1 + Vector3.new(0, 0.55 + hoverBob, 0), root.Position + liveDir * 15)
		local osc = math.sin(elapsed * 46)
		local rExtend = math.max(0, osc)
		local lExtend = math.max(0, -osc)

		applyStandPose(stand, baseCF, {
			Root = CFrame.new(0, 0, -0.08) * BrawlerBase.AnglesDeg(8, 0, 0),
			Waist = BrawlerBase.AnglesDeg(10, osc * 24, 0),
			Neck = BrawlerBase.AnglesDeg(-6, -osc * 14, 0),
			RightShoulder = BrawlerBase.AnglesDeg(46 + rExtend * 48, -osc * 12, 12),
			RightElbow = BrawlerBase.ElbowBend(86 - rExtend * 80),
			LeftShoulder = BrawlerBase.AnglesDeg(46 + lExtend * 48, -osc * 12, -12),
			LeftElbow = BrawlerBase.ElbowBend(86 - lExtend * 80),
			RightHip = BrawlerBase.AnglesDeg(-26, 0, 10),
			RightKnee = BrawlerBase.KneeBend(48),
			LeftHip = BrawlerBase.AnglesDeg(18, 0, -10),
			LeftKnee = BrawlerBase.KneeBend(34),
		}, 1)

		if p > 0.82 then
			setStandFadeAlpha(stand, (p - 0.82) / 0.18)
		end

		if (os.clock() - lastFist) >= 0.045 then
			lastFist = os.clock()
			local rightVec = baseCF.RightVector
			local upVec = baseCF.UpVector
			local ox = (math.random() - 0.5) * 3.8
			local oy = (math.random() - 0.5) * 2.4 + 0.5
			local fStart = baseCF.Position + rightVec * ox + upVec * oy + liveDir * 1.4
			local fEnd = fStart + liveDir * (6.2 + math.random() * 4.0)

			local fist = Instance.new("Part")
			fist.Name = "OraSpiritFist"
			fist.Shape = Enum.PartType.Ball
			fist.Size = Vector3.new(1.35, 1.35, 1.85)
			fist.Color = if math.random() < 0.3 then STAND_GOLD else STAND_AURA
			fist.Material = Enum.Material.Neon
			fist.Transparency = 0.25
			fist.Anchored = true
			fist.CanCollide = false
			fist.CanQuery = false
			fist.CanTouch = false
			fist.CastShadow = false
			fist.CFrame = CFrame.lookAt((fStart + fEnd) * 0.5, fEnd)
			fist.Parent = makeVFXFolder()

			AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(fEnd, fEnd + liveDir) * CFrame.Angles(math.rad(90), 0, 0), 0.5, 2.8, 0.28, STAND_CORE, 0.12)
			Debris:AddItem(fist, 0.09)
		end
	end)
end

-- 4: Inalar — Star Platinum suga o ar à frente em vórtice puxando vento e inimigos para perto
function JotaroVFX.SpawnStarInhale(character: Model, aimDir: Vector3, range: number, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
	local stand = spawnStarPlatinumStand(CFrame.lookAt(root.Position + dir * 2.4, root.Position + dir * 12))
	local startClock = os.clock()
	local lastWind = 0

	local conn: RBXScriptConnection
	conn = RunService.PreSimulation:Connect(function(dt: number)
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.1, duration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent then
			conn:Disconnect()
			stand.Model:Destroy()
			return
		end

		local liveDir = if root.Parent then root.CFrame.LookVector else dir
		local chestBreath = math.sin(elapsed * 9) * 4
		local baseCF = CFrame.lookAt(root.Position + liveDir * 2.4 + Vector3.new(0, 0.55, 0), root.Position + liveDir * 14)

		applyStandPose(stand, baseCF, {
			Root = CFrame.new(0, -0.10, 0.08) * BrawlerBase.AnglesDeg(-8, 0, 0),
			Waist = BrawlerBase.AnglesDeg(-16 - chestBreath, 0, 0),
			Neck = BrawlerBase.AnglesDeg(16 + chestBreath * 0.5, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(-28 - chestBreath, -20, 48),
			RightElbow = BrawlerBase.ElbowBend(46),
			LeftShoulder = BrawlerBase.AnglesDeg(-28 - chestBreath, 20, -48),
			LeftElbow = BrawlerBase.ElbowBend(46),
			RightHip = BrawlerBase.AnglesDeg(-22, 0, 12),
			RightKnee = BrawlerBase.KneeBend(38),
			LeftHip = BrawlerBase.AnglesDeg(22, 0, -12),
			LeftKnee = BrawlerBase.KneeBend(34),
		}, math.clamp(dt * 18, 0, 1))

		if p > 0.82 then
			setStandFadeAlpha(stand, (p - 0.82) / 0.18)
		end

		if (os.clock() - lastWind) >= 0.075 then
			lastWind = os.clock()
			local mouthPos = if stand.Head then (stand.Head.Position + liveDir * 0.65) else (baseCF.Position + Vector3.new(0, 1.8, 0) + liveDir * 0.8)
			local spawnDist = 10 + math.random() * (range - 12)
			local spread = (spawnDist / range) * 7.5
			local rightVec = baseCF.RightVector
			local upVec = baseCF.UpVector
			local streamStart = mouthPos + liveDir * spawnDist + rightVec * ((math.random() - 0.5) * 2 * spread) + upVec * ((math.random() - 0.5) * 2 * spread)

			local ribbon = Instance.new("Part")
			ribbon.Name = "InhaleWindStream"
			ribbon.Size = Vector3.new(0.18, 0.18, 3.6)
			ribbon.Color = if math.random() < 0.35 then STAND_AURA else WIND_CYAN
			ribbon.Material = Enum.Material.Neon
			ribbon.Transparency = 0.25
			ribbon.Anchored = true
			ribbon.CanCollide = false
			ribbon.CanQuery = false
			ribbon.CanTouch = false
			ribbon.CastShadow = false
			ribbon.CFrame = CFrame.lookAt(streamStart, mouthPos)
			ribbon.Parent = makeVFXFolder()

			local t0 = os.clock()
			local rDur = 0.22
			local rConn: RBXScriptConnection
			rConn = RunService.RenderStepped:Connect(function()
				local u = math.clamp((os.clock() - t0) / rDur, 0, 1)
				if u >= 1 or not ribbon.Parent then
					rConn:Disconnect()
					if ribbon.Parent then
						ribbon:Destroy()
					end
					return
				end
				local curMouth = if stand.Head and stand.Head.Parent
					then (stand.Head.Position + liveDir * 0.65)
					elseif root.Parent then (root.Position + liveDir * 3.0 + Vector3.new(0, 1.8, 0))
					else mouthPos
				local pos = streamStart:Lerp(curMouth, u * u)
				ribbon.CFrame = CFrame.lookAt(pos, curMouth)
				ribbon.Transparency = 0.22 + u * 0.78
			end)

			AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(mouthPos + liveDir * (range * 0.45), mouthPos) * CFrame.Angles(math.rad(90), 0, 0), 9.5, 1.2, 0.45, WIND_CYAN, 0.24)
		end
	end)
end

return JotaroVFX
