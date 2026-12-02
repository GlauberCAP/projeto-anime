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
	LeftHand: BasePart?,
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
		LeftHand = lHand,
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
		LeftHand = (clone:FindFirstChild("LeftHand") or clone:FindFirstChild("LeftLowerArm")) :: BasePart?,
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

local function isCharacterInterrupted(character: Model): boolean
	local st = character:GetAttribute("State")
	return st == "Stunned" or st == "Ragdolled"
end

local function makeOraSlotPart(
	parent: Instance,
	name: string,
	size: Vector3,
	col: Color3,
	trans: number,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = col
	p.Material = Enum.Material.Neon
	p.Transparency = trans
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = CFrame.new(0, -5000, 0)
	p.Parent = parent
	return p
end

type OraArmSlot = {
	Forearm: Part,
	Fist: Part,
	SpeedStreak: Part,
	Active: boolean,
	StartAt: number,
	Life: number,
	Side: number,
	SpreadX: number,
	SpreadY: number,
	MaxReach: number,
	PeakShocked: boolean,
}

-- 3: Ora Ora Ora — Star Platinum emerge, desfere rajada multi-ângulo com braços espectrais e finaliza com Uppercut ascendente
function JotaroVFX.SpawnOraBarrage(character: Model, aimDir: Vector3, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local initDir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
	local initPitchY = initDir.Y
	local stand = spawnStarPlatinumStand(CFrame.lookAt(root.Position + initDir * 1.1 + Vector3.new(0, 0.45, 0), root.Position + initDir * 14))
	AnimeVFX.FlashCharacterRim(character, STAND_AURA, 0.22)

	local perf = AnimeVFX.IsPerformanceMode()
	local slotCount = if perf then 6 else 10
	local spawnInterval = if perf then 0.028 else 0.016
	local hideCF = CFrame.new(0, -5000, 0)

	local slots: { OraArmSlot } = {}
	for i = 1, slotCount do
		local isGold = (i % 3 == 0)
		local forearm = makeOraSlotPart(stand.Model, "OraForearm_" .. i, Vector3.new(0.52, 0.52, 1.0), STAND_PURPLE, 0.34)
		local fist = makeOraSlotPart(
			stand.Model,
			"OraFist_" .. i,
			Vector3.new(1.28, 1.28, 1.82),
			if isGold then STAND_GOLD else STAND_AURA,
			0.16,
			Enum.PartType.Ball
		)
		local streak = makeOraSlotPart(
			stand.Model,
			"OraStreak_" .. i,
			Vector3.new(0.14, 0.14, 2.5),
			if isGold then STAND_GOLD else STAND_CORE,
			0.24
		)
		table.insert(slots, {
			Forearm = forearm,
			Fist = fist,
			SpeedStreak = streak,
			Active = false,
			StartAt = 0,
			Life = 0.095,
			Side = if i % 2 == 0 then 1 else -1,
			SpreadX = 0,
			SpreadY = 0,
			MaxReach = 9.5,
			PeakShocked = false,
		})
	end

	local startClock = os.clock()
	local totalDur = math.max(0.26, duration)
	local emergeEnd = 0.08
	local coilStart = math.max(0.20, totalDur - 0.24)
	local uppercutStart = math.max(coilStart + 0.05, totalDur - 0.17)
	local lastSpawnAt = -1
	local nextSlotIdx = 1
	local nextSide = 1
	local punchCounter = 0
	local uppercutBurstDone = false

	local conn: RBXScriptConnection
	conn = RunService.PreSimulation:Connect(function(dt: number)
		local now = os.clock()
		local elapsed = now - startClock
		local p = math.clamp(elapsed / totalDur, 0, 1)
		if p >= 1 or not character.Parent or not root.Parent or isCharacterInterrupted(character) then
			conn:Disconnect()
			stand.Model:Destroy()
			return
		end

		local look = root.CFrame.LookVector
		local liveDir = look
		if character:GetAttribute("SkillFreeAim") == true and math.abs(initPitchY) > 0.08 then
			local flat = Vector3.new(look.X, 0, look.Z)
			local flatMag = flat.Magnitude
			if flatMag > 0.05 then
				local horizScale = math.sqrt(math.max(0.08, 1 - initPitchY * initPitchY))
				liveDir = ((flat / flatMag) * horizScale + Vector3.new(0, initPitchY, 0)).Unit
			end
		end
		local flatForward = Vector3.new(liveDir.X, 0, liveDir.Z)
		if flatForward.Magnitude < 0.05 then
			flatForward = Vector3.new(0, 0, -1)
		else
			flatForward = flatForward.Unit
		end

		-- Fase 1 (0..0.08s): Materialização explosiva saindo das costas/ombro do Jotaro
		-- Fase 2 (0.08s..coilStart): Rajada multi-harmônica agressiva
		-- Fase 3 (coilStart..totalDur): Agachada + Uppercut ascendente devastador sincronizado com o 13º golpe!
		if elapsed < coilStart then
			local emergeT = if elapsed < emergeEnd then BrawlerBase.EaseOutQuint(elapsed / emergeEnd) else 1
			local forwardDist = 1.05 + 2.35 * emergeT
			local hoverBob = math.sin(elapsed * 18) * 0.11
			local sideShift = (1 - emergeT) * 0.65
			local standOrigin = root.Position
				+ flatForward * forwardDist
				+ root.CFrame.RightVector * sideShift
				+ Vector3.new(0, 0.56 + hoverBob + liveDir.Y * 1.4, 0)
			local baseCF = CFrame.lookAt(standOrigin, standOrigin + liveDir * 12)

			if stand.Highlight and elapsed < emergeEnd then
				stand.Highlight.FillTransparency = 0.46 + 0.38 * emergeT
			end

			local f1 = elapsed * 58
			local f2 = elapsed * 39 + 0.85
			local f3 = elapsed * 31 + 1.9
			local rWave = math.sin(f1)
			local lWave = -rWave
			local pitchScatter = math.sin(f2)
			local hookScatter = math.cos(f3)
			local rThrust = (math.clamp(rWave * 0.5 + 0.5, 0, 1)) ^ 0.72
			local lThrust = (math.clamp(lWave * 0.5 + 0.5, 0, 1)) ^ 0.72

			applyStandPose(stand, baseCF, {
				Root = CFrame.new(0, -0.06, -0.14 * emergeT) * BrawlerBase.AnglesDeg(16 * emergeT, -rWave * 14, hookScatter * 4),
				Waist = BrawlerBase.AnglesDeg(12, rWave * 30, -rWave * 6),
				Neck = BrawlerBase.AnglesDeg(-12, -rWave * 16, 0),
				RightShoulder = BrawlerBase.AnglesDeg(
					18 + rThrust * 88 + pitchScatter * 18,
					-6 + hookScatter * 18 - rThrust * 10,
					16 - rThrust * 24
				),
				RightElbow = BrawlerBase.ElbowBend(102 - rThrust * 96),
				RightWrist = BrawlerBase.AnglesDeg(-6, 0, -rThrust * 32),
				LeftShoulder = BrawlerBase.AnglesDeg(
					18 + lThrust * 88 - pitchScatter * 18,
					6 + hookScatter * 18 + lThrust * 10,
					-16 + lThrust * 24
				),
				LeftElbow = BrawlerBase.ElbowBend(102 - lThrust * 96),
				LeftWrist = BrawlerBase.AnglesDeg(-6, 0, lThrust * 32),
				RightHip = BrawlerBase.AnglesDeg(-32, 0, 11),
				RightKnee = BrawlerBase.KneeBend(54),
				RightAnkle = BrawlerBase.AnglesDeg(-18, 0, 0),
				LeftHip = BrawlerBase.AnglesDeg(26, 0, -11),
				LeftKnee = BrawlerBase.KneeBend(34),
				LeftAnkle = BrawlerBase.AnglesDeg(-22, 0, 0),
			}, 1)

			-- Dispara braços espectrais em cone 3D de alta cadência
			if elapsed >= 0.03 and (elapsed - lastSpawnAt) >= spawnInterval then
				lastSpawnAt = elapsed
				local slot = slots[nextSlotIdx]
				nextSlotIdx = (nextSlotIdx % slotCount) + 1
				nextSide = -nextSide
				punchCounter += 1

				local radial = (math.random() ^ 0.72)
				local angle = math.random() * math.pi * 2
				slot.Active = true
				slot.StartAt = now
				slot.Life = 0.082 + math.random() * 0.028
				slot.Side = nextSide
				slot.SpreadX = math.cos(angle) * 3.7 * radial + nextSide * 0.45
				slot.SpreadY = math.sin(angle) * 2.2 * radial + 0.35
				slot.MaxReach = 7.8 + math.random() * 3.8
				slot.PeakShocked = false
			end
		elseif elapsed < uppercutStart then
			-- Agacha e torce o tronco preparando o gancho ascendente final
			local coilU = BrawlerBase.EaseOutCubic(math.clamp((elapsed - coilStart) / math.max(0.03, uppercutStart - coilStart), 0, 1))
			local standOrigin = root.Position + flatForward * (3.4 - 0.35 * coilU) + Vector3.new(0, 0.56 - 0.42 * coilU, 0)
			local baseCF = CFrame.lookAt(standOrigin, standOrigin + liveDir * 12)
			if stand.Highlight then
				stand.Highlight.FillTransparency = 0.84 - 0.38 * coilU
			end

			applyStandPose(stand, baseCF, {
				Root = CFrame.new(0, -0.18 * coilU, 0.12 * coilU) * BrawlerBase.AnglesDeg(12, -34 * coilU, 6 * coilU),
				Waist = BrawlerBase.AnglesDeg(16 * coilU, -28 * coilU, 0),
				Neck = BrawlerBase.AnglesDeg(-8, 32 * coilU, 0),
				RightShoulder = BrawlerBase.AnglesDeg(-32 * coilU, -22 * coilU, 26),
				RightElbow = BrawlerBase.ElbowBend(98),
				RightWrist = BrawlerBase.AnglesDeg(-18, 0, 0),
				LeftShoulder = BrawlerBase.AnglesDeg(36, 24, -22),
				LeftElbow = BrawlerBase.ElbowBend(76),
				RightHip = BrawlerBase.AnglesDeg(-38, 0, 14),
				RightKnee = BrawlerBase.KneeBend(68),
				LeftHip = BrawlerBase.AnglesDeg(28, 0, -14),
				LeftKnee = BrawlerBase.KneeBend(52),
			}, math.clamp(dt * 34, 0, 1))
		else
			-- Explosão do Uppercut final ("OOORAAA!!") lançando o inimigo para o alto + dissolução astral
			local upSpan = math.max(0.08, totalDur - uppercutStart)
			local upU = math.clamp((elapsed - uppercutStart) / upSpan, 0, 1)
			local snapU = BrawlerBase.EaseOutQuint(math.clamp(upU / 0.48, 0, 1))
			local driftBack = if upU > 0.55 then ((upU - 0.55) / 0.45) * 1.1 else 0
			local standOrigin = root.Position
				+ flatForward * (3.05 + 1.25 * snapU - driftBack)
				+ Vector3.new(0, 0.14 + 1.05 * snapU, 0)
			local baseCF = CFrame.lookAt(standOrigin, standOrigin + flatForward * 12)

			applyStandPose(stand, baseCF, {
				Root = CFrame.new(0, 0.08 * snapU, -0.16 * snapU) * BrawlerBase.AnglesDeg(-12 * snapU, 26 * snapU, -6 * snapU),
				Waist = BrawlerBase.AnglesDeg(-16 * snapU, 34 * snapU, -8 * snapU),
				Neck = BrawlerBase.AnglesDeg(-14 * snapU, -24 * snapU, 0),
				RightShoulder = BrawlerBase.AnglesDeg(-32 + 174 * snapU, -22 + 30 * snapU, 26 - 38 * snapU),
				RightElbow = BrawlerBase.ElbowBend(98 - 88 * snapU),
				RightWrist = BrawlerBase.AnglesDeg(-12, 0, -28 * snapU),
				LeftShoulder = BrawlerBase.AnglesDeg(-38 * snapU, 18, -28),
				LeftElbow = BrawlerBase.ElbowBend(64),
				RightHip = BrawlerBase.AnglesDeg(22 * snapU, 0, 10),
				RightKnee = BrawlerBase.KneeBend(18),
				LeftHip = BrawlerBase.AnglesDeg(-28 * snapU, 0, -10),
				LeftKnee = BrawlerBase.KneeBend(44),
			}, 1)

			if not uppercutBurstDone and upU >= 0.16 then
				uppercutBurstDone = true
				local fistPos = if stand.RightHand then stand.RightHand.Position else (standOrigin + flatForward * 2.2 + Vector3.new(0, 1.8, 0))
				local slashCF = CFrame.lookAt(standOrigin + flatForward * 2.4 + Vector3.new(0, 0.8, 0), standOrigin + flatForward * 10 + Vector3.new(0, 1.6, 0))
					* CFrame.Angles(0, 0, math.rad(90))
				AnimeVFX.SpawnCrescentSlash(slashCF, 2.2, 6.8, 175, 1.35, STAND_GOLD, STAND_AURA, 0.28, 120)
				local upDir = (flatForward * 0.72 + Vector3.new(0, 0.69, 0)).Unit
				AnimeVFX.SpawnShockwaveRing(
					CFrame.lookAt(fistPos, fistPos + upDir) * CFrame.Angles(math.rad(90), 0, 0),
					1.4,
					10.5,
					0.85,
					STAND_GOLD,
					0.26
				)
				AnimeVFX.SpawnCelBurst(fistPos, STAND_GOLD, STAND_AURA, 2.2, if perf then 6 else 10, 0.22)
				if not perf then
					AnimeVFX.SpawnLightningArcs(fistPos, 5, STAND_GOLD, STAND_CORE, 5.2, 0.14, 0.20)
				end
			end

			if upU > 0.42 then
				setStandFadeAlpha(stand, (upU - 0.42) / 0.58)
			end
		end

		-- Atualiza todos os braços/punhos astrais ativos no pool do Stand
		local standCF = stand.Root.CFrame
		local rightVec = standCF.RightVector
		local upVec = standCF.UpVector
		for idx, slot in slots do
			if not slot.Active then
				continue
			end
			local u = (now - slot.StartAt) / slot.Life
			if u >= 1 or elapsed >= uppercutStart then
				slot.Active = false
				slot.Forearm.CFrame = hideCF
				slot.Fist.CFrame = hideCF
				slot.SpeedStreak.CFrame = hideCF
				continue
			end

			local shoulderOrigin = (standCF * CFrame.new(slot.Side * 1.15, 0.42, -0.25)).Position
				+ rightVec * (slot.SpreadX * 0.18)
				+ upVec * (slot.SpreadY * 0.18)
			local targetPos = standCF.Position + liveDir * slot.MaxReach + rightVec * slot.SpreadX + upVec * slot.SpreadY

			local ext: number
			if u < 0.46 then
				local k = 1 - (u / 0.46)
				ext = 1 - (k * k * k)
			else
				local k = (u - 0.46) / 0.54
				ext = math.max(0.08, 1 - (k ^ 1.7))
			end

			local tipPos = shoulderOrigin:Lerp(targetPos, ext)
			local delta = tipPos - shoulderOrigin
			local len = math.max(0.5, delta.Magnitude)
			local armDir = if delta.Magnitude > 0.02 then delta.Unit else liveDir
			local fade = if u > 0.58 then ((u - 0.58) / 0.42) else 0

			slot.Forearm.Size = Vector3.new(0.50 - ext * 0.12, 0.50 - ext * 0.12, len)
			slot.Forearm.Transparency = 0.30 + fade * 0.68
			slot.Forearm.CFrame = CFrame.lookAt((shoulderOrigin + tipPos) * 0.5, tipPos)

			local fistStretch = 1.45 + ext * 0.52
			slot.Fist.Size = Vector3.new(1.26, 1.26, fistStretch)
			slot.Fist.Transparency = 0.12 + fade * 0.85
			slot.Fist.CFrame = CFrame.lookAt(tipPos, tipPos + armDir)

			local streakStart = shoulderOrigin + rightVec * (slot.Side * 0.28) + upVec * 0.16
			local streakTip = tipPos + armDir * 0.85 + rightVec * (slot.Side * 0.28) + upVec * 0.16
			local streakLen = math.max(0.8, (streakTip - streakStart).Magnitude)
			slot.SpeedStreak.Size = Vector3.new(0.13, 0.13, streakLen)
			slot.SpeedStreak.Transparency = 0.20 + fade * 0.78
			slot.SpeedStreak.CFrame = CFrame.lookAt((streakStart + streakTip) * 0.5, streakTip)

			if not slot.PeakShocked and u >= 0.44 then
				slot.PeakShocked = true
				if (idx + punchCounter) % (if perf then 4 else 2) == 0 then
					local ringCol = if (idx % 3 == 0) then STAND_GOLD else STAND_CORE
					AnimeVFX.SpawnShockwaveRing(
						CFrame.lookAt(tipPos, tipPos + armDir) * CFrame.Angles(math.rad(90), 0, 0),
						0.50,
						3.2,
						0.30,
						ringCol,
						0.11
					)
				end
			end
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
