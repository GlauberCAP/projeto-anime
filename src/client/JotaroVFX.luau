--!strict

-- VFX do estilo Stand (Jotaro Kujo):
-- Clona o Stand R15 roxo procedural pré-montado pelo servidor, anima suas juntas via PreSimulation (.Transform)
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

type ActiveM1Stand = {
	Stand: StandRig,
	Conn: RBXScriptConnection,
	AuraShell: Part?,
	ComboStep: number,
	ActionStart: number,
	ActionDuration: number,
	LastM1At: number,
	BurstIdx: number,
	RingFired: boolean,
	WindFired: boolean,
}

local activeM1Stands: { [Model]: ActiveM1Stand } = {}

function JotaroVFX.DismissM1Stand(character: Model)
	local existing = activeM1Stands[character]
	if not existing then
		return
	end
	activeM1Stands[character] = nil
	if existing.Conn.Connected then
		existing.Conn:Disconnect()
	end
	if existing.AuraShell and existing.AuraShell.Parent then
		existing.AuraShell:Destroy()
	end
	if existing.Stand.Model.Parent then
		existing.Stand.Model:Destroy()
	end
end

local function spawnStandPunchGhost(originPos: Vector3, dir: Vector3, isLeft: boolean)
	local folder = makeVFXFolder()
	local ghost = Instance.new("Part")
	ghost.Name = "StandM1OraGhost"
	ghost.Shape = Enum.PartType.Block
	ghost.Size = Vector3.new(0.85, 0.85, 2.5)
	ghost.Color = if isLeft then STAND_AURA else STAND_CORE
	ghost.Material = Enum.Material.Neon
	ghost.Transparency = 0.28
	ghost.Anchored = true
	ghost.CanCollide = false
	ghost.CanQuery = false
	ghost.CanTouch = false
	ghost.CastShadow = false
	local startPos = originPos + dir * 0.4
	ghost.CFrame = CFrame.lookAt(startPos, startPos + dir)
	ghost.Parent = folder
	Debris:AddItem(ghost, 0.12)
end

local function buildStandM1Pose(step: number, elapsed: number, duration: number, burstIdxOut: number): (PoseMap, Vector3, number, boolean)
	local p = math.clamp(elapsed / math.max(0.06, duration), 0, 1)
	local easeOut = BrawlerBase.EaseOutCubic
	local hoverPose: PoseMap = {
		Root = CFrame.new(0, math.sin(elapsed * 3.0) * 0.08, 0) * BrawlerBase.AnglesDeg(-6, -12, 0),
		Waist = BrawlerBase.AnglesDeg(-6, 10, 0),
		Neck = BrawlerBase.AnglesDeg(6, 2, 0),
		RightShoulder = BrawlerBase.AnglesDeg(28, -14, 18),
		RightElbow = BrawlerBase.ElbowBend(78),
		LeftShoulder = BrawlerBase.AnglesDeg(34, 14, -18),
		LeftElbow = BrawlerBase.ElbowBend(82),
		RightHip = BrawlerBase.AnglesDeg(-12, 0, 6),
		RightKnee = BrawlerBase.KneeBend(26),
		LeftHip = BrawlerBase.AnglesDeg(16, 0, -6),
		LeftKnee = BrawlerBase.KneeBend(22),
	}

	if elapsed > duration then
		return hoverPose, Vector3.new(1.85, 0.72, 1.35), burstIdxOut, false
	end

	local isFinisher = step >= 5
	if step == 4 then
		-- M1-4: Mini rajada visual de 3 socos ultra-rápidos ("Ora!") dentro do alcance da hitbox
		local stage = math.clamp(math.floor((p / 0.92) * 3) + 1, 1, 3)
		local subP = math.clamp(((p / 0.92) * 3) - (stage - 1), 0, 1)
		local isRight = (stage % 2 == 1)
		local thrust = if subP < 0.48 then easeOut(subP / 0.48) else (1 - (subP - 0.48) / 0.52)
		local yaw = if isRight then (18 * thrust) else (-18 * thrust)
		local pose: PoseMap = {
			Root = CFrame.new(0, 0.04, -0.15 * thrust) * BrawlerBase.AnglesDeg(-10, yaw, 0),
			Waist = BrawlerBase.AnglesDeg(-10, yaw, 0),
			Neck = BrawlerBase.AnglesDeg(12, -yaw * 1.1, 0),
			RightShoulder = if isRight then BrawlerBase.AnglesDeg(90 * thrust + 18 * (1 - thrust), 6, -4) else BrawlerBase.AnglesDeg(24, -14, 18),
			RightElbow = BrawlerBase.ElbowBend(if isRight then (4 + 86 * (1 - thrust)) else 92),
			LeftShoulder = if not isRight then BrawlerBase.AnglesDeg(90 * thrust + 18 * (1 - thrust), -6, 4) else BrawlerBase.AnglesDeg(24, 14, -18),
			LeftElbow = BrawlerBase.ElbowBend(if not isRight then (4 + 86 * (1 - thrust)) else 92),
			RightHip = BrawlerBase.AnglesDeg(24, 0, 6),
			RightKnee = BrawlerBase.KneeBend(24),
			LeftHip = BrawlerBase.AnglesDeg(-20, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(22),
		}
		return pose, Vector3.new(1.25, 0.42, -1.65), stage, false
	end

	local windFrac = if isFinisher then 0.24 else 0.18
	local strikeFrac = if isFinisher then 0.48 else 0.46
	local windup: PoseMap
	local peak: PoseMap
	local offset: Vector3

	if step == 1 then
		-- M1-1: Direto rápido de direita do Star Platinum
		windup = {
			Root = BrawlerBase.AnglesDeg(-4, -26, 0),
			Waist = BrawlerBase.AnglesDeg(-6, -24, 0),
			Neck = BrawlerBase.AnglesDeg(8, 36, 0),
			RightShoulder = BrawlerBase.AnglesDeg(-36, -12, 16),
			RightElbow = BrawlerBase.ElbowBend(104),
			LeftShoulder = BrawlerBase.AnglesDeg(54, 12, -14),
			LeftElbow = BrawlerBase.ElbowBend(56),
			RightHip = BrawlerBase.AnglesDeg(-18, 0, 6),
			RightKnee = BrawlerBase.KneeBend(28),
			LeftHip = BrawlerBase.AnglesDeg(22, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(24),
		}
		peak = {
			Root = BrawlerBase.AnglesDeg(-12, 20, 0),
			Waist = BrawlerBase.AnglesDeg(-12, 22, 0),
			Neck = BrawlerBase.AnglesDeg(16, -34, 0),
			RightShoulder = BrawlerBase.AnglesDeg(92, -18, 6),
			RightElbow = BrawlerBase.ElbowBend(2),
			LeftShoulder = BrawlerBase.AnglesDeg(-22, 8, -20),
			LeftElbow = BrawlerBase.ElbowBend(74),
			RightHip = BrawlerBase.AnglesDeg(28, 0, 6),
			RightKnee = BrawlerBase.KneeBend(26),
			LeftHip = BrawlerBase.AnglesDeg(-24, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(18),
		}
		offset = Vector3.new(1.20, 0.48, -1.75)
	elseif step == 2 then
		-- M1-2: Gancho de esquerda do Star Platinum
		windup = {
			Root = BrawlerBase.AnglesDeg(-4, 30, 0),
			Waist = BrawlerBase.AnglesDeg(-8, 28, 0),
			Neck = BrawlerBase.AnglesDeg(10, -44, 0),
			RightShoulder = BrawlerBase.AnglesDeg(46, -14, 16),
			RightElbow = BrawlerBase.ElbowBend(74),
			LeftShoulder = BrawlerBase.AnglesDeg(24, 58, -50),
			LeftElbow = BrawlerBase.ElbowBend(82),
			RightHip = BrawlerBase.AnglesDeg(22, 0, 6),
			RightKnee = BrawlerBase.KneeBend(26),
			LeftHip = BrawlerBase.AnglesDeg(-18, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(26),
		}
		peak = {
			Root = BrawlerBase.AnglesDeg(-14, -32, -6),
			Waist = BrawlerBase.AnglesDeg(-12, -30, 0),
			Neck = BrawlerBase.AnglesDeg(18, 46, 0),
			RightShoulder = BrawlerBase.AnglesDeg(-24, -8, 22),
			RightElbow = BrawlerBase.ElbowBend(76),
			LeftShoulder = BrawlerBase.AnglesDeg(92, -34, -8),
			LeftElbow = BrawlerBase.ElbowBend(68),
			RightHip = BrawlerBase.AnglesDeg(-22, 0, 6),
			RightKnee = BrawlerBase.KneeBend(18),
			LeftHip = BrawlerBase.AnglesDeg(30, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(28),
		}
		offset = Vector3.new(-1.05, 0.48, -1.75)
	elseif step == 3 then
		-- M1-3: Cruzado rápido de direita com passo à frente do Stand
		windup = {
			Root = BrawlerBase.AnglesDeg(-6, -34, 0),
			Waist = BrawlerBase.AnglesDeg(-8, -32, 0),
			Neck = BrawlerBase.AnglesDeg(10, 48, 0),
			RightShoulder = BrawlerBase.AnglesDeg(34, -56, 48),
			RightElbow = BrawlerBase.ElbowBend(68),
			LeftShoulder = BrawlerBase.AnglesDeg(48, 16, -16),
			LeftElbow = BrawlerBase.ElbowBend(80),
			RightHip = BrawlerBase.AnglesDeg(-20, 0, 6),
			RightKnee = BrawlerBase.KneeBend(28),
			LeftHip = BrawlerBase.AnglesDeg(24, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(26),
		}
		peak = {
			Root = BrawlerBase.AnglesDeg(-14, 34, 8),
			Waist = BrawlerBase.AnglesDeg(-14, 34, 0),
			Neck = BrawlerBase.AnglesDeg(20, -50, 0),
			RightShoulder = BrawlerBase.AnglesDeg(90, 26, 10),
			RightElbow = BrawlerBase.ElbowBend(14),
			LeftShoulder = BrawlerBase.AnglesDeg(-26, 8, -22),
			LeftElbow = BrawlerBase.ElbowBend(78),
			RightHip = BrawlerBase.AnglesDeg(34, 0, 8),
			RightKnee = BrawlerBase.KneeBend(30),
			LeftHip = BrawlerBase.AnglesDeg(-28, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(18),
		}
		offset = Vector3.new(1.15, 0.46, -2.00)
	else
		-- M1-5 (Finalizador): Uppercut / direto devastador do Star Platinum
		windup = {
			Root = CFrame.new(0, -0.22, 0.14) * BrawlerBase.AnglesDeg(-4, -36, -6),
			Waist = BrawlerBase.AnglesDeg(-12, -38, 0),
			Neck = BrawlerBase.AnglesDeg(14, 58, 0),
			RightShoulder = BrawlerBase.AnglesDeg(-54, -14, 18),
			RightElbow = BrawlerBase.ElbowBend(104),
			LeftShoulder = BrawlerBase.AnglesDeg(78, -8, -10),
			LeftElbow = BrawlerBase.ElbowBend(32),
			RightHip = BrawlerBase.AnglesDeg(-26, 0, 8),
			RightKnee = BrawlerBase.KneeBend(36),
			LeftHip = BrawlerBase.AnglesDeg(28, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(32),
		}
		peak = {
			Root = CFrame.new(0, 0.10, -0.32) * BrawlerBase.AnglesDeg(-10, 28, 6),
			Waist = BrawlerBase.AnglesDeg(-14, 32, 0),
			Neck = BrawlerBase.AnglesDeg(20, -48, 0),
			RightShoulder = BrawlerBase.AnglesDeg(114, -22, 10),
			RightElbow = BrawlerBase.ElbowBend(14),
			LeftShoulder = BrawlerBase.AnglesDeg(-36, 6, -24),
			LeftElbow = BrawlerBase.ElbowBend(56),
			RightHip = BrawlerBase.AnglesDeg(40, 0, 8),
			RightKnee = BrawlerBase.KneeBend(36),
			LeftHip = BrawlerBase.AnglesDeg(-34, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(18),
		}
		offset = Vector3.new(1.10, 0.50, -1.95)
	end

	local offLerp = if p < windFrac
		then Vector3.new(1.65, 0.65, 0.95):Lerp(offset, p / windFrac * 0.35)
		elseif p < strikeFrac then Vector3.new(1.65, 0.65, 0.95):Lerp(offset, 0.35 + 0.65 * easeOut((p - windFrac) / (strikeFrac - windFrac)))
		else offset:Lerp(Vector3.new(1.85, 0.72, 1.35), (p - strikeFrac) / math.max(0.05, 1 - strikeFrac))

	local poseOut = if p < windFrac then windup elseif p < 0.78 then peak else hoverPose
	return poseOut, offLerp, burstIdxOut, (isFinisher and p >= windFrac and p <= strikeFrac)
end

function JotaroVFX.SpawnM1Stand(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local limbName = if comboStep == 2
		then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")
	local isFinisher = comboStep >= 5
	AnimeVFX.AttachLimbTrail(character, limbName, STAND_CORE, STAND_AURA, if isFinisher then 0.34 else 0.20, if isFinisher then 0.85 else 0.55)

	local now = os.clock()
	local existing = activeM1Stands[character]
	if existing and existing.Stand.Model.Parent then
		existing.ComboStep = comboStep
		existing.ActionStart = now
		existing.ActionDuration = if isFinisher then 0.52 else 0.32
		existing.LastM1At = now
		existing.BurstIdx = 0
		existing.RingFired = false
		existing.WindFired = false
		if existing.AuraShell and existing.AuraShell.Parent then
			existing.AuraShell.Transparency = 0.84
		end
		setStandFadeAlpha(existing.Stand, 0)
		return
	end

	local startCF = root.CFrame * CFrame.new(1.85, 0.75, 1.35)
	local stand = spawnStarPlatinumStand(startCF)

	-- Brilho leve em geometria 3D + Highlight (100% sem ParticleEmitter, respeitando PerformanceMode)
	local auraShell: Part? = nil
	if not AnimeVFX.IsPerformanceMode() then
		local auraHost = stand.Model:FindFirstChild("UpperTorso") or stand.Root
		if auraHost and auraHost:IsA("BasePart") then
			local shell = Instance.new("Part")
			shell.Name = "StarPlatinumAura3D"
			shell.Shape = Enum.PartType.Ball
			shell.Size = Vector3.new(2.8, 3.2, 2.6)
			shell.Color = STAND_AURA
			shell.Material = Enum.Material.Neon
			shell.Transparency = 0.84
			shell.CanCollide = false
			shell.CanQuery = false
			shell.CanTouch = false
			shell.Massless = true
			shell.CastShadow = false
			shell.CFrame = auraHost.CFrame
			shell.Parent = stand.Model

			local weld = Instance.new("WeldConstraint")
			weld.Part0 = auraHost
			weld.Part1 = shell
			weld.Parent = shell
			auraShell = shell
		end
	end

	local state: ActiveM1Stand
	state = {
		Stand = stand,
		Conn = nil :: any,
		AuraShell = auraShell,
		ComboStep = comboStep,
		ActionStart = now,
		ActionDuration = if isFinisher then 0.52 else 0.32,
		LastM1At = now,
		BurstIdx = 0,
		RingFired = false,
		WindFired = false,
	}
	activeM1Stands[character] = state

	state.Conn = RunService.PreSimulation:Connect(function(dt: number)
		local st = character:GetAttribute("State")
		if not character.Parent or not root.Parent or not state.Stand.Model.Parent then
			JotaroVFX.DismissM1Stand(character)
			return
		end

		local curNow = os.clock()
		local sinceLast = curNow - state.LastM1At
		if st == "Stunned" or st == "Ragdolled" then
			sinceLast = math.max(sinceLast, 1.15)
		end

		local fadeOut = if sinceLast > 1.0 then math.clamp((sinceLast - 1.0) / 0.25, 0, 1) else 0
		if state.AuraShell and state.AuraShell.Parent then
			local pulse = math.sin(curNow * 10) * 0.03
			state.AuraShell.Transparency = math.clamp(0.84 + pulse + 0.16 * fadeOut, 0, 1)
		end
		if fadeOut >= 1 then
			JotaroVFX.DismissM1Stand(character)
			return
		end

		setStandFadeAlpha(state.Stand, fadeOut)
		local actionElapsed = curNow - state.ActionStart
		local pose, relOff, newBurstIdx, fireHeavyRing = buildStandM1Pose(state.ComboStep, actionElapsed, state.ActionDuration, state.BurstIdx)
		local liveCF = root.CFrame * CFrame.new(relOff)
		applyStandPose(state.Stand, liveCF, pose, math.clamp(dt * 34, 0, 1))

		local fwd = root.CFrame.LookVector
		if state.ComboStep == 4 and actionElapsed <= state.ActionDuration and newBurstIdx > state.BurstIdx then
			state.BurstIdx = newBurstIdx
			local isLeftPunch = (newBurstIdx % 2 == 0)
			local fistOrigin = if isLeftPunch and state.Stand.LeftHand
				then state.Stand.LeftHand.Position
				elseif state.Stand.RightHand then state.Stand.RightHand.Position
				else liveCF.Position
			spawnStandPunchGhost(fistOrigin, fwd, isLeftPunch)
			local clampedFist = root.Position + fwd * math.min(5.2, math.max(1.8, (fistOrigin - root.Position):Dot(fwd) + 0.8)) + Vector3.new(0, 0.25, 0)
			AnimeVFX.SpawnPunchWindArc(CFrame.lookAt(clampedFist, clampedFist + fwd), newBurstIdx, if isLeftPunch then WIND_CYAN else STAND_AURA, false)
		elseif state.ComboStep ~= 4 and not state.WindFired and actionElapsed >= (if state.ComboStep >= 5 then 0.13 else 0.06) then
			state.WindFired = true
			local isLeftPunch = (state.ComboStep == 2)
			local fistOrigin = if isLeftPunch and state.Stand.LeftHand
				then state.Stand.LeftHand.Position
				elseif state.Stand.RightHand then state.Stand.RightHand.Position
				else liveCF.Position
			local punchHeavy = state.ComboStep >= 5
			local reachOffset = math.clamp((fistOrigin - root.Position):Dot(fwd) + 1.1, 2.0, 5.8)
			local arcOrigin = root.Position + fwd * reachOffset + Vector3.new(0, 0.25, 0)
			AnimeVFX.SpawnPunchWindArc(
				CFrame.lookAt(arcOrigin, arcOrigin + fwd),
				state.ComboStep,
				if punchHeavy then WIND_CYAN elseif isLeftPunch then STAND_AURA else Color3.fromRGB(162, 112, 255),
				punchHeavy
			)
		end

		if fireHeavyRing and not state.RingFired then
			state.RingFired = true
			local rPos = (root.CFrame * CFrame.new(0.9, 0.6, -4.0)).Position
			AnimeVFX.SpawnShockwaveRing(
				CFrame.lookAt(rPos, rPos + fwd) * CFrame.Angles(math.rad(90), 0, 0),
				1.1,
				5.6,
				0.65,
				WIND_CYAN,
				0.22
			)
		end
	end)
end

-- 1: Star Finger — Star Platinum surge estendendo os dedos luminosos roxos até 30 studs
function JotaroVFX.SpawnStarFinger(character: Model, aimDir: Vector3, range: number, duration: number)
	JotaroVFX.DismissM1Stand(character)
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
	JotaroVFX.DismissM1Stand(character)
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
	Fist: BasePart,
	SpeedStreak: Part,
	Width: number,
	Depth: number,
	FistH: number,
	Active: boolean,
	StartAt: number,
	Life: number,
	Side: number,
	BaseOffsetX: number,
	BaseOffsetY: number,
	BaseDepthZ: number,
	YawOffset: number,
	PitchOffset: number,
	ArmLen: number,
	SurgeDist: number,
	BaseAlpha: number,
	PeakShocked: boolean,
}

function JotaroVFX.SpawnOraBarrageWindup(character: Model, windup: number, _isStoppedFn: (() -> boolean)?)
	JotaroVFX.DismissM1Stand(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	AnimeVFX.FlashCharacterRim(character, STAND_AURA, math.max(0.12, windup))
	AnimeVFX.SpawnShockwaveRing(
		CFrame.lookAt(root.Position, root.Position + root.CFrame.LookVector) * CFrame.Angles(math.rad(90), 0, 0),
		3.2,
		0.9,
		0.32,
		STAND_AURA,
		math.max(0.10, windup)
	)
end

-- 3: Ora Ora Ora — Star Platinum emerge e libera rajada contínua de socos multiplicados preenchida na hitbox (10.0 x 6.8 x 15.5, Z = 1.0..16.5), finalizando com impacto pesado ao soltar ou completar 5s
function JotaroVFX.SpawnOraBarrage(character: Model, aimDir: Vector3, duration: number, isStoppedFn: (() -> boolean)?)
	JotaroVFX.DismissM1Stand(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local initDir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
	local stand = spawnStarPlatinumStand(CFrame.lookAt(root.Position + initDir * 1.1 + Vector3.new(0, 0.45, 0), root.Position + initDir * 14))
	AnimeVFX.FlashCharacterRim(character, STAND_AURA, 0.22)

	local perf = AnimeVFX.IsPerformanceMode()
	local slotCount = if perf then 14 else 26
	local spawnInterval = if perf then 0.022 else 0.016
	local spawnPerBatch = if perf then 1 else 2
	local hideCF = CFrame.new(0, -5000, 0)

	local function measureStandSide(side: string): (number, number, number, Color3, Enum.Material, Color3, Enum.Material)
		local upper = stand.Model:FindFirstChild(side .. "UpperArm") :: BasePart?
		local lower = stand.Model:FindFirstChild(side .. "LowerArm") :: BasePart?
		local hand = stand.Model:FindFirstChild(side .. "Hand") :: BasePart?
		local ref = lower or upper or hand
		local w = if ref then math.max(0.75, ref.Size.X) else 0.96
		local d = if ref then math.max(0.75, ref.Size.Z) else 0.96
		local hLen = if hand then math.clamp(hand.Size.Y * 1.35, w * 0.56, w * 0.78) else (w * 0.62)
		local armCol = if lower then lower.Color elseif upper then upper.Color else STAND_PURPLE
		local armMat = if ref then ref.Material else Enum.Material.SmoothPlastic
		local handCol = if hand then hand.Color else armCol
		local handMat = if hand then hand.Material else Enum.Material.SmoothPlastic
		return w, d, hLen, armCol, armMat, handCol, handMat
	end

	local rW, rD, rFistH, rArmCol, rArmMat, rHandCol, rHandMat = measureStandSide("Right")
	local lW, lD, lFistH, lArmCol, lArmMat, lHandCol, lHandMat = measureStandSide("Left")

	local slots: { OraArmSlot } = {}
	for i = 1, slotCount do
		local isRight = (i % 2 == 0)
		local slotW = if isRight then rW else lW
		local slotD = if isRight then rD else lD
		local slotFistH = if isRight then rFistH else lFistH
		local armCol = if isRight then rArmCol else lArmCol
		local armMat = if isRight then rArmMat else lArmMat
		local handCol = if isRight then rHandCol else lHandCol
		local handMat = if isRight then rHandMat else lHandMat
		local isGold = (i % 3 == 0)

		local forearm = makeOraSlotPart(stand.Model, "OraForearm_" .. i, Vector3.new(slotW, 2.45, slotD), armCol, 0.14, Enum.PartType.Block)
		forearm.Material = armMat
		local fist = makeOraSlotPart(
			stand.Model,
			"OraFist_" .. i,
			Vector3.new(slotW * 1.04, slotFistH, slotD * 1.04),
			handCol,
			0.08,
			Enum.PartType.Block
		)
		fist.Material = handMat
		local streak = makeOraSlotPart(
			stand.Model,
			"OraStreak_" .. i,
			Vector3.new(slotW * 1.18, 2.8, slotD * 1.18),
			if isGold then STAND_GOLD else STAND_AURA,
			0.72,
			Enum.PartType.Block
		)
		table.insert(slots, {
			Forearm = forearm,
			Fist = fist,
			SpeedStreak = streak,
			Width = slotW,
			Depth = slotD,
			FistH = slotFistH,
			Active = false,
			StartAt = 0,
			Life = 0.095,
			Side = if isRight then 1 else -1,
			BaseOffsetX = 0,
			BaseOffsetY = 0,
			BaseDepthZ = 1.0,
			YawOffset = 0,
			PitchOffset = 0,
			ArmLen = 2.8,
			SurgeDist = 3.2,
			BaseAlpha = 0.12,
			PeakShocked = false,
		})
	end

	AnimeVFX.SpawnShockwaveRing(
		CFrame.lookAt(root.Position + root.CFrame.LookVector * 2.2, root.Position + root.CFrame.LookVector * 8) * CFrame.Angles(math.rad(90), 0, 0),
		1.2,
		7.8,
		0.7,
		STAND_AURA,
		0.20
	)

	local startClock = os.clock()
	local totalDur = math.max(0.24, duration)
	local maxChannelDur = math.max(0.12, totalDur - 0.18)
	local emergeEnd = 0.08
	local lastSpawnAt = -1
	local nextSlotIdx = 1
	local nextSide = 1
	local punchCounter = 0
	local lastDustAt = 0
	local stopping = false
	local stopAtClock = 0
	local finisherBurstDone = false
	local finished = false

	local conn: RBXScriptConnection
	local function cleanup()
		if finished then
			return
		end
		finished = true
		if conn.Connected then
			conn:Disconnect()
		end
		if stand.Model.Parent then
			stand.Model:Destroy()
		end
	end

	local function activateMultipliedStandArm(
		slot: OraArmSlot,
		now: number,
		side: number,
		depthMin: number,
		depthMax: number,
		spreadRadiusX: number,
		spreadRadiusY: number,
		surgeDist: number,
		life: number
	)
		local radial = (math.random() ^ 0.7)
		local angle = math.random() * math.pi * 2
		slot.Active = true
		slot.StartAt = now
		slot.Life = life
		slot.Side = side
		slot.BaseOffsetX = side * (0.95 + math.abs(math.cos(angle)) * spreadRadiusX * radial)
		slot.BaseOffsetY = math.sin(angle) * spreadRadiusY * radial
		slot.BaseDepthZ = depthMin + math.random() * (depthMax - depthMin)
		slot.YawOffset = side * (0.04 + radial * 0.08)
		slot.PitchOffset = math.sin(angle) * radial * 0.08
		slot.ArmLen = 2.6 + math.random() * 1.15
		slot.SurgeDist = surgeDist
		slot.PeakShocked = false
	end

	conn = RunService.PreSimulation:Connect(function()
		local now = os.clock()
		local elapsed = now - startClock
		if not character.Parent or not root.Parent or isCharacterInterrupted(character) then
			cleanup()
			return
		end

		local externalStop = isStoppedFn ~= nil and elapsed > 0.05 and isStoppedFn()
		if not stopping and (externalStop or elapsed >= maxChannelDur) then
			stopping = true
			stopAtClock = now
		end
		if stopping and (now - stopAtClock) >= 0.22 then
			cleanup()
			return
		end

		local liveDir = if root.CFrame.LookVector.Magnitude > 0.05 then root.CFrame.LookVector.Unit else initDir
		local right = liveDir:Cross(Vector3.new(0, 1, 0))
		if right.Magnitude < 0.05 then
			right = root.CFrame.RightVector
		else
			right = right.Unit
		end
		local up = right:Cross(liveDir).Unit
		local flatForward = Vector3.new(liveDir.X, 0, liveDir.Z)
		if flatForward.Magnitude < 0.05 then
			flatForward = Vector3.new(0, 0, -1)
		else
			flatForward = flatForward.Unit
		end

		if not stopping then
			local emergeT = if elapsed < emergeEnd then BrawlerBase.EaseOutQuint(elapsed / emergeEnd) else 1
			local hoverBob = math.sin(elapsed * 18) * 0.11
			local sideShift = (1 - emergeT) * 0.65
			local standOrigin = root.Position
				+ flatForward * (1.05 + 2.35 * emergeT)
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
				RightShoulder = BrawlerBase.AnglesDeg(18 + rThrust * 88 + pitchScatter * 18, -6 + hookScatter * 18 - rThrust * 10, 16 - rThrust * 24),
				RightElbow = BrawlerBase.ElbowBend(102 - rThrust * 96),
				RightWrist = BrawlerBase.AnglesDeg(-6, 0, -rThrust * 32),
				LeftShoulder = BrawlerBase.AnglesDeg(18 + lThrust * 88 - pitchScatter * 18, 6 + hookScatter * 18 + lThrust * 10, -16 + lThrust * 24),
				LeftElbow = BrawlerBase.ElbowBend(102 - lThrust * 96),
				LeftWrist = BrawlerBase.AnglesDeg(-6, 0, lThrust * 32),
				RightHip = BrawlerBase.AnglesDeg(-32, 0, 11),
				RightKnee = BrawlerBase.KneeBend(54),
				RightAnkle = BrawlerBase.AnglesDeg(-18, 0, 0),
				LeftHip = BrawlerBase.AnglesDeg(26, 0, -11),
				LeftKnee = BrawlerBase.KneeBend(34),
				LeftAnkle = BrawlerBase.AnglesDeg(-22, 0, 0),
			}, 1)

			-- Spawna múltiplos braços espectrais em alta cadência preenchendo toda a hitbox (10.0 x 6.8 x 15.5)
			if elapsed >= 0.03 and (elapsed - lastSpawnAt) >= spawnInterval then
				lastSpawnAt = elapsed
				for _ = 1, spawnPerBatch do
					local slot = slots[nextSlotIdx]
					nextSlotIdx = (nextSlotIdx % slotCount) + 1
					nextSide = -nextSide
					punchCounter += 1
					activateMultipliedStandArm(slot, now, nextSide, 0.2, 9.6, 2.35, 2.0, 3.4, 0.082 + math.random() * 0.030)
				end
			end

			if not perf and (elapsed - lastDustAt) >= 0.16 then
				lastDustAt = elapsed
				AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.35, 0) - liveDir * 0.6, nil, 4)
			end
		else
			local fadeU = math.clamp((now - stopAtClock) / 0.22, 0, 1)
			local snapU = BrawlerBase.EaseOutQuint(math.clamp(fadeU / 0.45, 0, 1))
			local standOrigin = root.Position + flatForward * (3.1 + 1.2 * snapU) + Vector3.new(0, 0.35 + 0.85 * snapU, 0)
			local baseCF = CFrame.lookAt(standOrigin, standOrigin + liveDir * 12)

			applyStandPose(stand, baseCF, {
				Root = CFrame.new(0, 0.08 * snapU, -0.16 * snapU) * BrawlerBase.AnglesDeg(-12 * snapU, 26 * snapU, -6 * snapU),
				Waist = BrawlerBase.AnglesDeg(-16 * snapU, 34 * snapU, -8 * snapU),
				Neck = BrawlerBase.AnglesDeg(-14 * snapU, -24 * snapU, 0),
				RightShoulder = BrawlerBase.AnglesDeg(-32 + 174 * snapU, -22 + 30 * snapU, 26 - 38 * snapU),
				RightElbow = BrawlerBase.ElbowBend(98 - 88 * snapU),
				RightWrist = BrawlerBase.AnglesDeg(-12, 0, -28 * snapU),
				LeftShoulder = BrawlerBase.AnglesDeg(22 + 64 * snapU, 18, -16),
				LeftElbow = BrawlerBase.ElbowBend(64 - 48 * snapU),
				RightHip = BrawlerBase.AnglesDeg(22 * snapU, 0, 10),
				RightKnee = BrawlerBase.KneeBend(18),
				LeftHip = BrawlerBase.AnglesDeg(-28 * snapU, 0, -10),
				LeftKnee = BrawlerBase.KneeBend(44),
			}, 1)

			if not finisherBurstDone then
				finisherBurstDone = true
				local burstCount = if perf then 4 else 6
				for b = 1, burstCount do
					local slot = slots[nextSlotIdx]
					nextSlotIdx = (nextSlotIdx % slotCount) + 1
					local bSide = if b % 2 == 0 then 1 else -1
					activateMultipliedStandArm(slot, now, bSide, 5.2, 9.4, 2.1, 1.5, 4.2, 0.17)
					slot.BaseAlpha = 0.04
				end
				local slamOrigin = root.Position + liveDir * 12.2 + up * 0.30
				local ringCF = CFrame.lookAt(slamOrigin, slamOrigin + liveDir) * CFrame.Angles(math.rad(90), 0, 0)
				AnimeVFX.SpawnShockwaveRing(ringCF, 1.6, 10.6, 0.95, STAND_GOLD, 0.24)
				AnimeVFX.SpawnCelBurst(slamOrigin, 1.9, 9.6, STAND_GOLD, STAND_AURA, 0.22, if perf then 6 else 10)
				AnimeVFX.FlashCharacterRim(character, STAND_GOLD, 0.18)
				if not perf then
					AnimeVFX.SpawnLightningArcs(slamOrigin, 4, STAND_GOLD, STAND_CORE, 4.8, 0.14, 0.18)
				end
			end

			if fadeU > 0.35 then
				setStandFadeAlpha(stand, (fadeU - 0.35) / 0.65)
			end
		end

		local boxCenterOrigin = root.Position + up * 0.30
		for idx, slot in slots do
			if not slot.Active then
				continue
			end
			local u = (now - slot.StartAt) / slot.Life
			if u >= 1 then
				slot.Active = false
				slot.Forearm.CFrame = hideCF
				slot.Fist.CFrame = hideCF
				slot.SpeedStreak.CFrame = hideCF
				continue
			end

			local punchDir = (liveDir + right * slot.YawOffset + up * slot.PitchOffset).Unit
			local snapT = math.min(1, u / 0.35)
			local invSnap = 1 - snapT
			local snapEase = 1 - (invSnap * invSnap * invSnap)
			local travel = slot.BaseDepthZ + slot.SurgeDist * snapEase

			local armBackPos = boxCenterOrigin + right * slot.BaseOffsetX + up * slot.BaseOffsetY + punchDir * travel
			local tipPos = armBackPos + punchDir * slot.ArmLen
			local fade = if u < 0.45 then 0 else ((u - 0.45) / 0.55)
			local trans = math.clamp(slot.BaseAlpha + fade * (1 - slot.BaseAlpha), 0, 1)
			local segRot = CFrame.lookAt(Vector3.zero, punchDir) * CFrame.Angles(math.rad(90), 0, 0)
			local armCenter = (armBackPos + tipPos) * 0.5

			slot.Forearm.Size = Vector3.new(slot.Width, slot.ArmLen, slot.Depth)
			slot.Forearm.Transparency = trans
			slot.Forearm.CFrame = CFrame.new(armCenter) * segRot

			slot.Fist.Size = Vector3.new(slot.Width * 1.04, slot.FistH, slot.Depth * 1.04)
			slot.Fist.Transparency = math.clamp(trans * 0.85, 0, 1)
			slot.Fist.CFrame = CFrame.new(tipPos + punchDir * (slot.FistH * 0.42)) * segRot

			if u < 0.72 then
				local windFade = u / 0.72
				slot.SpeedStreak.Size = Vector3.new(slot.Width * 1.18, slot.ArmLen * 1.15, slot.Depth * 1.18)
				slot.SpeedStreak.Transparency = 0.70 + windFade * 0.28
				slot.SpeedStreak.CFrame = CFrame.new(armCenter - punchDir * 0.28) * segRot
			else
				slot.SpeedStreak.CFrame = hideCF
			end

			if not slot.PeakShocked and u >= 0.32 then
				slot.PeakShocked = true
				if (idx + punchCounter) % (if perf then 4 else 3) == 0 then
					local ringCol = if (idx % 3 == 0) then STAND_GOLD else STAND_CORE
					AnimeVFX.SpawnShockwaveRing(
						CFrame.lookAt(tipPos + punchDir * 0.4, tipPos + punchDir * 1.4) * CFrame.Angles(math.rad(90), 0, 0),
						0.60,
						3.2,
						0.28,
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
	JotaroVFX.DismissM1Stand(character)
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
