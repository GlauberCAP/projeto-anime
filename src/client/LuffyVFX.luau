--!strict

-- VFX próprios do Monkey D. Luffy (Pré-Timeskip):
-- Braços e pernas de borracha esticando elásticos (Pistol, Bazooka, Gatling, Whip) - 100% geometria 3D sem ParticleEmitter.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local LuffyVFX = {}

local RUBBER_TAN = Color3.fromRGB(246, 200, 164)
local GEAR2_PINK = Color3.fromRGB(255, 174, 170)
local WIND_WHITE = Color3.fromRGB(242, 246, 255)
local VEST_RED = Color3.fromRGB(235, 58, 52)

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

local function getSkinColor(character: Model): (Color3, Color3)
	if character:GetAttribute("SkinId") == "GearSecond" then
		return GEAR2_PINK, Color3.fromRGB(255, 195, 200)
	end
	return RUBBER_TAN, WIND_WHITE
end

local function makePart(name: string, size: Vector3, col: Color3, mat: Enum.Material, trans: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = col
	p.Material = mat
	p.Transparency = trans
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = makeVFXFolder()
	return p
end

function LuffyVFX.SpawnM1Rubber(character: Model, comboStep: number)
	local limbName = if comboStep == 2
		then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
		elseif comboStep == 4 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")
	local _, trailCol = getSkinColor(character)
	local isFinisher = comboStep >= 5
	AnimeVFX.AttachLimbTrail(character, limbName, trailCol, VEST_RED, if isFinisher then 0.34 else 0.20, if isFinisher then 0.95 else 0.65)
end

local nextHideToken = 0
local hiddenLimbTokens: { [BasePart]: { [number]: boolean } } = {}
local hiddenCleanupHooked: { [BasePart]: boolean } = {}

type ArmParts = {
	UpperArm: BasePart?,
	LowerArm: BasePart?,
	Hand: BasePart?,
	Width: number,
	Depth: number,
	LowerLen: number,
	HandLen: number,
	Color: Color3,
	Material: Enum.Material,
}

type WeldedArmExt = {
	Arm: ArmParts,
	Shaft: Part,
	Fist: BasePart,
	ShaftWeld: Weld?,
	FistWeld: Weld?,
	FistBaseY: number,
	SideSign: number,
}

local function hideLimbForToken(part: BasePart?, token: number, listOut: { BasePart })
	if not part or not part.Parent then
		return
	end
	local bucket = hiddenLimbTokens[part]
	if not bucket then
		bucket = {}
		hiddenLimbTokens[part] = bucket
		if not hiddenCleanupHooked[part] then
			hiddenCleanupHooked[part] = true
			part.Destroying:Connect(function()
				hiddenLimbTokens[part] = nil
				hiddenCleanupHooked[part] = nil
			end)
		end
	end
	bucket[token] = true
	part.LocalTransparencyModifier = 1
	table.insert(listOut, part)
end

local function releaseTokenHides(parts: { BasePart }, token: number)
	for _, part in parts do
		local bucket = hiddenLimbTokens[part]
		if bucket then
			bucket[token] = nil
			if next(bucket) == nil then
				hiddenLimbTokens[part] = nil
				if part.Parent then
					part.LocalTransparencyModifier = 0
				end
			end
		elseif part.Parent then
			part.LocalTransparencyModifier = 0
		end
	end
end

local function isCharacterInterrupted(character: Model): boolean
	local st = character:GetAttribute("State")
	return st == "Stunned" or st == "Ragdolled" or character:GetAttribute("GrabLocked") == true
end

local function measureArmParts(character: Model, side: "Right" | "Left"): ArmParts
	local upper = character:FindFirstChild(side .. "UpperArm") :: BasePart?
	local lower = character:FindFirstChild(side .. "LowerArm") :: BasePart?
	local hand = character:FindFirstChild(side .. "Hand") :: BasePart?
	local refPart = lower or upper
	local fallbackCol = getSkinColor(character)

	local w = if refPart then math.max(0.75, refPart.Size.X) else 0.95
	local d = if refPart then math.max(0.75, refPart.Size.Z) else 0.95
	local lowerLen = if lower then lower.Size.Y else 0.80
	local handLen = if hand then hand.Size.Y else 0.35
	local col = if refPart then refPart.Color else fallbackCol
	local mat = if refPart then refPart.Material else Enum.Material.SmoothPlastic

	return {
		UpperArm = upper,
		LowerArm = lower,
		Hand = hand,
		Width = w,
		Depth = d,
		LowerLen = lowerLen,
		HandLen = handLen,
		Color = col,
		Material = mat,
	}
end

local function createWeldedArmExtension(
	container: Instance,
	arm: ArmParts,
	namePrefix: string,
	sideSign: number,
	isPalm: boolean?
): WeldedArmExt
	local shaft = Instance.new("Part")
	shaft.Name = namePrefix .. "_Shaft"
	shaft.Shape = Enum.PartType.Block
	shaft.Size = Vector3.new(arm.Width, 0.25, arm.Depth)
	shaft.Color = arm.Color
	shaft.Material = arm.Material
	shaft.TopSurface = Enum.SurfaceType.Smooth
	shaft.BottomSurface = Enum.SurfaceType.Smooth
	shaft.Transparency = 0
	shaft.CanCollide = false
	shaft.CanQuery = false
	shaft.CanTouch = false
	shaft.CastShadow = false
	shaft.Massless = true
	shaft.Anchored = arm.LowerArm == nil

	local fist: BasePart
	if arm.Hand and arm.Hand:IsA("BasePart") then
		local cloned = arm.Hand:Clone()
		for _, child in cloned:GetChildren() do
			child:Destroy()
		end
		cloned.Name = namePrefix .. "_Fist"
		cloned.Color = arm.Color
		cloned.Material = arm.Material
		cloned.LocalTransparencyModifier = 0
		cloned.Transparency = 0
		cloned.CanCollide = false
		cloned.CanQuery = false
		cloned.CanTouch = false
		cloned.CastShadow = false
		cloned.Massless = true
		cloned.Anchored = arm.LowerArm == nil
		fist = cloned
	else
		local fb = Instance.new("Part")
		fb.Name = namePrefix .. "_Fist"
		fb.Shape = Enum.PartType.Block
		fb.Color = arm.Color
		fb.Material = arm.Material
		fb.TopSurface = Enum.SurfaceType.Smooth
		fb.BottomSurface = Enum.SurfaceType.Smooth
		fb.Transparency = 0
		fb.CanCollide = false
		fb.CanQuery = false
		fb.CanTouch = false
		fb.CastShadow = false
		fb.Massless = true
		fb.Anchored = arm.LowerArm == nil
		fist = fb
	end

	local fistY = if isPalm
		then math.max(arm.HandLen * 1.15, 0.42)
		else math.max(arm.HandLen * 1.35, arm.Width * 0.56)
	local fistW = if isPalm then arm.Width * 1.12 else arm.Width * 1.03
	local fistD = if isPalm then arm.Depth * 1.08 else arm.Depth * 1.03
	fist.Size = Vector3.new(fistW, fistY, fistD)

	shaft.Parent = container
	fist.Parent = container

	local shaftWeld: Weld? = nil
	local fistWeld: Weld? = nil
	if arm.LowerArm then
		shaft.CFrame = arm.LowerArm.CFrame
		fist.CFrame = arm.LowerArm.CFrame

		local sw = Instance.new("Weld")
		sw.Name = namePrefix .. "_ShaftWeld"
		sw.Part0 = arm.LowerArm
		sw.Part1 = shaft
		sw.Parent = shaft
		shaftWeld = sw

		local fw = Instance.new("Weld")
		fw.Name = namePrefix .. "_FistWeld"
		fw.Part0 = arm.LowerArm
		fw.Part1 = fist
		fw.Parent = fist
		fistWeld = fw
	end

	return {
		Arm = arm,
		Shaft = shaft,
		Fist = fist,
		ShaftWeld = shaftWeld,
		FistWeld = fistWeld,
		FistBaseY = fistY,
		SideSign = sideSign,
	}
end

local function updateWeldedArmExtension(
	ext: WeldedArmExt,
	characterRoot: BasePart,
	fallbackDir: Vector3,
	stretchLen: number,
	trans: number?,
	palmTiltDeg: number?
)
	local arm = ext.Arm
	local effLen = math.max(0.14, stretchLen)
	local overlap = 0.14
	local fistOverlap = 0.08
	local alpha = trans or 0

	ext.Shaft.Size = Vector3.new(arm.Width, effLen + overlap, arm.Depth)
	ext.Shaft.Transparency = alpha
	ext.Fist.Transparency = alpha

	if ext.ShaftWeld and ext.FistWeld and arm.LowerArm and arm.LowerArm.Parent then
		local wristY = -arm.LowerLen * 0.5
		ext.ShaftWeld.C0 = CFrame.new(0, wristY - (effLen - overlap) * 0.5, 0)
		local tipY = wristY - effLen
		if palmTiltDeg then
			ext.FistWeld.C0 = CFrame.new(0, tipY - (ext.FistBaseY * 0.34 - fistOverlap), 0)
				* CFrame.Angles(math.rad(palmTiltDeg), 0, 0)
		else
			ext.FistWeld.C0 = CFrame.new(0, tipY - (ext.FistBaseY * 0.5 - fistOverlap), 0)
		end
		return
	end

	-- Fallback caso LowerArm não esteja replicado ainda
	local dir = if fallbackDir.Magnitude > 0.05 then fallbackDir.Unit else characterRoot.CFrame.LookVector
	local sh = (characterRoot.CFrame * CFrame.new(ext.SideSign * 1.45, 0.5, 0)).Position
	local tip = sh + dir * (arm.LowerLen + effLen)
	local look = CFrame.lookAt((sh + tip) * 0.5, tip) * CFrame.Angles(math.rad(90), 0, 0)
	ext.Shaft.Size = Vector3.new(arm.Width, effLen + arm.LowerLen, arm.Depth)
	ext.Shaft.CFrame = look
	ext.Fist.CFrame = CFrame.lookAt(tip, tip + dir) * CFrame.Angles(math.rad(90), 0, 0)
end

-- Estica o braço direito do próprio boneco em alinhamento perfeito até `range` e recua elástico
function LuffyVFX.SpawnGomuPistol(character: Model, aimDir: Vector3, range: number, duration: number)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local _, auraCol = getSkinColor(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local arm = measureArmParts(character, "Right")
	local container = Instance.new("Folder")
	container.Name = "GomuPistolVFX"
	container.Parent = makeVFXFolder()

	nextHideToken += 1
	local myToken = nextHideToken
	local hiddenParts: { BasePart } = {}
	hideLimbForToken(arm.Hand, myToken, hiddenParts)

	local extObj = createWeldedArmExtension(container, arm, "GomuPistol", 1, false)
	updateWeldedArmExtension(extObj, root, dir, 0.16, 0, nil)

	local maxExtraReach = math.max(6, range - (arm.LowerLen + 0.9))
	local shockFired = false
	local startClock = os.clock()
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
		releaseTokenHides(hiddenParts, myToken)
		if container.Parent then
			container:Destroy()
		end
	end

	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.08, duration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent or isCharacterInterrupted(character) then
			cleanup()
			return
		end

		local launchDelay = 0.025
		local shootP = if elapsed < launchDelay
			then 0
			else math.clamp((elapsed - launchDelay) / math.max(0.06, duration - launchDelay), 0, 1)
		local ext = if shootP <= 0
			then 0
			elseif shootP < 0.38 then (1 - ((1 - (shootP / 0.38)) ^ 3))
			else math.max(0, 1 - ((shootP - 0.38) / 0.62) ^ 1.5)
		local stretchLen = math.max(0.16, maxExtraReach * ext)
		updateWeldedArmExtension(extObj, root, dir, stretchLen, 0, nil)

		if not shockFired and ext > 0.40 then
			shockFired = true
			local ringPos = if arm.LowerArm and arm.LowerArm.Parent
				then (arm.LowerArm.CFrame * CFrame.new(0, -(arm.LowerLen * 0.5 + 1.8), 0)).Position
				else (root.Position + dir * 2.5)
			AnimeVFX.SpawnShockwaveRing(
				CFrame.lookAt(ringPos, ringPos + dir) * CFrame.Angles(math.rad(90), 0, 0),
				arm.Width * 1.15,
				6.6,
				0.65,
				auraCol,
				0.22
			)
		end
	end)
end

-- Carregamento dos dois braços esticando para trás colados aos antebraços (Gomu Gomu no Bazooka)
function LuffyVFX.SpawnGomuBazookaCharge(character: Model, duration: number, isStoppedFn: (() -> boolean)?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local _, auraCol = getSkinColor(character)
	local armR = measureArmParts(character, "Right")
	local armL = measureArmParts(character, "Left")

	local container = Instance.new("Folder")
	container.Name = "BazookaWindupVFX"
	container.Parent = makeVFXFolder()

	nextHideToken += 1
	local myToken = nextHideToken
	local hiddenParts: { BasePart } = {}
	hideLimbForToken(armR.Hand, myToken, hiddenParts)
	hideLimbForToken(armL.Hand, myToken, hiddenParts)

	local extR = createWeldedArmExtension(container, armR, "BazookaWindR", 1, false)
	local extL = createWeldedArmExtension(container, armL, "BazookaWindL", -1, false)
	local backDir0 = -root.CFrame.LookVector
	updateWeldedArmExtension(extR, root, backDir0, 0.25, 0, nil)
	updateWeldedArmExtension(extL, root, backDir0, 0.25, 0, nil)

	local startClock = os.clock()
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
		releaseTokenHides(hiddenParts, myToken)
		if container.Parent then
			container:Destroy()
		end
	end

	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.05, duration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent or isCharacterInterrupted(character) or (isStoppedFn and isStoppedFn()) then
			cleanup()
			return
		end

		local chargeDelay = 0.05
		local stretchP = if elapsed < chargeDelay
			then 0
			else math.clamp((elapsed - chargeDelay) / math.max(0.05, duration - chargeDelay), 0, 1)
		local backLen = if stretchP <= 0 then 0.25 else (0.6 + 13.8 * (1 - ((1 - stretchP) ^ 2)))
		local backDir = -root.CFrame.LookVector
		updateWeldedArmExtension(extR, root, backDir, backLen, 0, nil)
		updateWeldedArmExtension(extL, root, backDir, backLen, 0, nil)

		if math.floor(elapsed * 18) > math.floor((elapsed - 0.016) * 18) then
			local tipPos = extR.Fist.Position
			AnimeVFX.SpawnShockwaveRing(
				CFrame.lookAt(tipPos, root.Position) * CFrame.Angles(math.rad(90), 0, 0),
				armR.Width * 0.85,
				2.8,
				0.3,
				auraCol,
				0.14
			)
		end
	end)
end

-- Disparo frontal duplo das duas palmas esticadas (Bazooka Slam)
function LuffyVFX.SpawnGomuBazookaSlam(character: Model, aimDir: Vector3, duration: number)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local _, auraCol = getSkinColor(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local armR = measureArmParts(character, "Right")
	local armL = measureArmParts(character, "Left")

	local container = Instance.new("Folder")
	container.Name = "BazookaSlamVFX"
	container.Parent = makeVFXFolder()

	nextHideToken += 1
	local myToken = nextHideToken
	local hiddenParts: { BasePart } = {}
	hideLimbForToken(armR.Hand, myToken, hiddenParts)
	hideLimbForToken(armL.Hand, myToken, hiddenParts)

	local extR = createWeldedArmExtension(container, armR, "BazookaSlamR", 1, true)
	local extL = createWeldedArmExtension(container, armL, "BazookaSlamL", -1, true)
	updateWeldedArmExtension(extR, root, dir, 0.25, 0, -78)
	updateWeldedArmExtension(extL, root, dir, 0.25, 0, -78)

	local impactCenter = root.Position + dir * 6.5
	AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(impactCenter, impactCenter + dir) * CFrame.Angles(math.rad(90), 0, 0), 1.6, 12.5, 1.1, auraCol, 0.30)
	AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.2, 0), nil, 8)

	local startClock = os.clock()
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
		releaseTokenHides(hiddenParts, myToken)
		if container.Parent then
			container:Destroy()
		end
	end

	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.06, duration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent or isCharacterInterrupted(character) then
			cleanup()
			return
		end
		local slamDelay = 0.028
		local shootP = if elapsed < slamDelay
			then 0
			else math.clamp((elapsed - slamDelay) / math.max(0.06, duration - slamDelay), 0, 1)
		local reach = if shootP <= 0
			then 0.20
			else (12.4 * (if shootP < 0.4 then (shootP / 0.4) else math.max(0, 1 - (shootP - 0.4) / 0.6)))
		updateWeldedArmExtension(extR, root, dir, reach, 0, -78)
		updateWeldedArmExtension(extL, root, dir, reach, 0, -78)
	end)
end

local function makeChildPart(
	parent: Instance,
	name: string,
	size: Vector3,
	col: Color3,
	mat: Enum.Material,
	trans: number,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = col
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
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

-- Puxada elástica rápida dos dois punhos para trás no windup do Gatling Gun
function LuffyVFX.SpawnGomuGatlingWindup(character: Model, windup: number, isStoppedFn: (() -> boolean)?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local _, auraCol = getSkinColor(character)
	local armR = measureArmParts(character, "Right")
	local armL = measureArmParts(character, "Left")

	local container = Instance.new("Folder")
	container.Name = "GatlingWindupVFX"
	container.Parent = makeVFXFolder()

	nextHideToken += 1
	local myToken = nextHideToken
	local hiddenParts: { BasePart } = {}
	hideLimbForToken(armR.Hand, myToken, hiddenParts)
	hideLimbForToken(armL.Hand, myToken, hiddenParts)

	local extR = createWeldedArmExtension(container, armR, "GatWindR", 1, false)
	local extL = createWeldedArmExtension(container, armL, "GatWindL", -1, false)
	local backDir0 = -root.CFrame.LookVector
	updateWeldedArmExtension(extR, root, backDir0, 0.20, 0, nil)
	updateWeldedArmExtension(extL, root, backDir0, 0.20, 0, nil)

	AnimeVFX.FlashCharacterRim(character, auraCol, math.max(0.12, windup))
	local startClock = os.clock()
	local dur = math.max(0.06, windup)
	local ringFired = false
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
		releaseTokenHides(hiddenParts, myToken)
		if container.Parent then
			container:Destroy()
		end
	end

	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / dur, 0, 1)
		if p >= 1 or not character.Parent or not root.Parent or isCharacterInterrupted(character) or (isStoppedFn and isStoppedFn()) then
			cleanup()
			return
		end

		local windDelay = 0.035
		local pullP = if elapsed < windDelay
			then 0
			else math.clamp((elapsed - windDelay) / math.max(0.04, dur - windDelay), 0, 1)
		local pull = if pullP <= 0 then 0.20 else (0.6 + 4.6 * (1 - ((1 - pullP) ^ 3)))
		local backDir = -root.CFrame.LookVector
		updateWeldedArmExtension(extR, root, backDir, pull, 0, nil)
		updateWeldedArmExtension(extL, root, backDir, pull, 0, nil)

		if not ringFired and p > 0.35 then
			ringFired = true
			AnimeVFX.SpawnShockwaveRing(
				CFrame.lookAt(root.Position, root.Position - backDir) * CFrame.Angles(math.rad(90), 0, 0),
				3.6,
				1.1,
				0.35,
				auraCol,
				0.14
			)
		end
	end)
end

type GatlingArmSlot = {
	Shaft: Part,
	Fist: Part,
	MachCap: Part,
	Active: boolean,
	StartAt: number,
	Life: number,
	Side: number,
	SpreadX: number,
	SpreadY: number,
	MaxReach: number,
	PeakShocked: boolean,
}

-- Rajada frenética de socos elásticos na mesma grossura dos braços + golpe duplo final soldado aos antebraços
function LuffyVFX.SpawnGomuGatling(character: Model, aimDir: Vector3, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local _, auraCol = getSkinColor(character)
	local isGear2 = character:GetAttribute("SkinId") == "GearSecond"
	local armR = measureArmParts(character, "Right")
	local armL = measureArmParts(character, "Left")
	local baseW = armR.Width
	local baseD = armR.Depth
	local skinCol = armR.Color
	local skinMat = armR.Material

	local perf = AnimeVFX.IsPerformanceMode()
	local slotCount = if perf then 6 else 11
	local spawnInterval = if perf then 0.028 else 0.017
	local hideCF = CFrame.new(0, -5000, 0)

	local container = Instance.new("Folder")
	container.Name = "GomuGatlingVolley"
	container.Parent = makeVFXFolder()

	local fistH = math.max(armR.HandLen * 1.35, baseW * 0.58)
	local slots: { GatlingArmSlot } = {}
	for i = 1, slotCount do
		local shaft = makeChildPart(container, "GatArm_" .. i, Vector3.new(baseW, 1.0, baseD), skinCol, skinMat, 0.08)
		local fist = makeChildPart(container, "GatFist_" .. i, Vector3.new(baseW * 1.04, fistH, baseD * 1.04), skinCol, skinMat, 0.02)
		local machCap = makeChildPart(
			container,
			"GatMach_" .. i,
			Vector3.new(baseW * 1.35, baseD * 1.35, fistH * 1.6),
			if isGear2 then VEST_RED else auraCol,
			Enum.Material.Neon,
			0.66,
			Enum.PartType.Ball
		)
		table.insert(slots, {
			Shaft = shaft,
			Fist = fist,
			MachCap = machCap,
			Active = false,
			StartAt = 0,
			Life = 0.115,
			Side = if i % 2 == 0 then 1 else -1,
			SpreadX = 0,
			SpreadY = 0,
			MaxReach = 15,
			PeakShocked = false,
		})
	end

	-- Golpe duplo final soldado diretamente nos antebraços (escondendo as mãos apenas na fase final)
	nextHideToken += 1
	local myToken = nextHideToken
	local hiddenParts: { BasePart } = {}
	local finArmsCreated = false
	local finExtR: WeldedArmExt? = nil
	local finExtL: WeldedArmExt? = nil

	local initPitchY = if aimDir.Magnitude > 0.05 then aimDir.Unit.Y else 0
	local startClock = os.clock()
	local totalDur = math.max(0.24, duration)
	local finisherStart = math.max(0.12, totalDur - 0.20)
	local lastSpawnAt = -1
	local nextSlotIdx = 1
	local nextSide = 1
	local punchCounter = 0
	local lastDustAt = 0
	local finisherBurstDone = false
	local finished = false

	AnimeVFX.SpawnShockwaveRing(
		CFrame.lookAt(root.Position + root.CFrame.LookVector * 2.2, root.Position + root.CFrame.LookVector * 8) * CFrame.Angles(math.rad(90), 0, 0),
		1.2,
		7.8,
		0.7,
		auraCol,
		0.20
	)

	local conn: RBXScriptConnection
	local function cleanup()
		if finished then
			return
		end
		finished = true
		if conn.Connected then
			conn:Disconnect()
		end
		releaseTokenHides(hiddenParts, myToken)
		if container.Parent then
			container:Destroy()
		end
	end

	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local elapsed = now - startClock
		if elapsed >= totalDur or not character.Parent or not root.Parent or isCharacterInterrupted(character) then
			cleanup()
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

		local right = liveDir:Cross(Vector3.new(0, 1, 0))
		if right.Magnitude < 0.05 then
			right = root.CFrame.RightVector
		else
			right = right.Unit
		end
		local up = right:Cross(liveDir).Unit

		if elapsed < finisherStart and (elapsed - lastSpawnAt) >= spawnInterval then
			lastSpawnAt = elapsed
			local slot = slots[nextSlotIdx]
			nextSlotIdx = (nextSlotIdx % slotCount) + 1
			nextSide = -nextSide
			punchCounter += 1

			local radial = (math.random() ^ 0.75)
			local angle = math.random() * math.pi * 2
			slot.Active = true
			slot.StartAt = now
			slot.Life = 0.095 + math.random() * 0.035
			slot.Side = nextSide
			slot.SpreadX = math.cos(angle) * 4.0 * radial + nextSide * 0.45
			slot.SpreadY = math.sin(angle) * 2.4 * radial + 0.22
			slot.MaxReach = 12.8 + math.random() * 5.2
			slot.PeakShocked = false
		end

		if not perf and elapsed < finisherStart and (elapsed - lastDustAt) >= 0.16 then
			lastDustAt = elapsed
			AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.35, 0) - liveDir * 0.6, nil, 4)
		end

		-- Origem viva nos ombros reais do boneco
		local rShPos = if armR.UpperArm and armR.UpperArm.Parent
			then (armR.UpperArm.CFrame * CFrame.new(0, armR.UpperArm.Size.Y * 0.20, 0)).Position
			else (root.CFrame * CFrame.new(1.45, 0.52, 0)).Position
		local lShPos = if armL.UpperArm and armL.UpperArm.Parent
			then (armL.UpperArm.CFrame * CFrame.new(0, armL.UpperArm.Size.Y * 0.20, 0)).Position
			else (root.CFrame * CFrame.new(-1.45, 0.52, 0)).Position

		for idx, slot in slots do
			if not slot.Active then
				continue
			end
			local u = (now - slot.StartAt) / slot.Life
			if u >= 1 then
				slot.Active = false
				slot.Shaft.CFrame = hideCF
				slot.Fist.CFrame = hideCF
				slot.MachCap.CFrame = hideCF
				continue
			end

			local baseShoulder = if slot.Side > 0 then rShPos else lShPos
			local shoulderOrigin = baseShoulder + right * (slot.SpreadX * 0.12) + up * (slot.SpreadY * 0.12)
			local fullTarget = baseShoulder + liveDir * slot.MaxReach + right * slot.SpreadX + up * slot.SpreadY

			local ext: number
			if u < 0.44 then
				local k = 1 - (u / 0.44)
				ext = 1 - (k * k * k)
			else
				local k = (u - 0.44) / 0.56
				ext = math.max(0.08, 1 - (k ^ 1.55))
			end

			local tipPos = shoulderOrigin:Lerp(fullTarget, ext)
			local delta = tipPos - shoulderOrigin
			local len = math.max(0.65, delta.Magnitude)
			local armDir = if delta.Magnitude > 0.02 then delta.Unit else liveDir

			-- Mesma grossura dos braços do boneco com leve afinamento só no pico elástico
			local wScale = 1.0 - ext * 0.12
			local fade = if u > 0.68 then ((u - 0.68) / 0.32) else 0
			local armCF = CFrame.lookAt((shoulderOrigin + tipPos) * 0.5, tipPos) * CFrame.Angles(math.rad(90), 0, 0)
			slot.Shaft.Size = Vector3.new(baseW * wScale, len, baseD * wScale)
			slot.Shaft.Transparency = 0.12 + fade * 0.84
			slot.Shaft.CFrame = armCF

			local fistScale = if (u >= 0.38 and u <= 0.54) then 1.08 else 1.02
			slot.Fist.Size = Vector3.new(baseW * fistScale, fistH, baseD * fistScale)
			slot.Fist.Transparency = 0.05 + fade * 0.90
			slot.Fist.CFrame = CFrame.lookAt(tipPos, tipPos + armDir) * CFrame.Angles(math.rad(90), 0, 0)

			if u < 0.64 then
				local machFade = u / 0.64
				slot.MachCap.Size = Vector3.new(baseW * 1.28, baseD * 1.28, fistH * 1.75)
				slot.MachCap.Transparency = 0.58 + machFade * 0.40
				slot.MachCap.CFrame = CFrame.lookAt(tipPos - armDir * 0.18, tipPos + armDir)
			else
				slot.MachCap.CFrame = hideCF
			end

			if not slot.PeakShocked and u >= 0.42 then
				slot.PeakShocked = true
				if (idx + punchCounter) % (if perf then 4 else 2) == 0 then
					AnimeVFX.SpawnShockwaveRing(
						CFrame.lookAt(tipPos, tipPos + armDir) * CFrame.Angles(math.rad(90), 0, 0),
						0.65,
						3.4,
						0.32,
						auraCol,
						0.12
					)
				end
			end
		end

		if elapsed >= finisherStart then
			if not finArmsCreated then
				finArmsCreated = true
				hideLimbForToken(armR.Hand, myToken, hiddenParts)
				hideLimbForToken(armL.Hand, myToken, hiddenParts)
				finExtR = createWeldedArmExtension(container, armR, "GatFinR", 1, false)
				finExtL = createWeldedArmExtension(container, armL, "GatFinL", -1, false)
			end

			local finU = math.clamp((elapsed - finisherStart) / math.max(0.08, totalDur - finisherStart), 0, 1)
			local finExt = if finU < 0.38
				then (1 - ((1 - finU / 0.38) ^ 3))
				else math.max(0, 1 - ((finU - 0.38) / 0.62) ^ 1.5)
			local finStretch = math.max(0.16, 15.8 * finExt)

			if finExtR and finExtL then
				updateWeldedArmExtension(finExtR, root, liveDir, finStretch, 0, nil)
				updateWeldedArmExtension(finExtL, root, liveDir, finStretch, 0, nil)
			end

			if not finisherBurstDone and finU >= 0.30 then
				finisherBurstDone = true
				local slamOrigin = root.Position + liveDir * 15.5 + up * 0.32
				local ringCF = CFrame.lookAt(slamOrigin, slamOrigin + liveDir) * CFrame.Angles(math.rad(90), 0, 0)
				AnimeVFX.SpawnShockwaveRing(ringCF, 1.6, 11.8, 0.95, auraCol, 0.26)
				AnimeVFX.SpawnCelBurst(slamOrigin, 2.0, 9.5, auraCol, if isGear2 then VEST_RED else skinCol, 0.24, if perf then 6 else 10)
				AnimeVFX.FlashCharacterRim(character, auraCol, 0.18)
			end
		end
	end)
end

-- Perna esticada giratória varrendo 270 graus em volta do Luffy (Gomu Gomu no Whip)
function LuffyVFX.SpawnGomuWhip(character: Model, windup: number, totalDuration: number, radius: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local skinCol, auraCol = getSkinColor(character)
	local legShaft = makePart("GomuWhipLeg", Vector3.new(0.86, 0.86, 1.0), skinCol, Enum.Material.SmoothPlastic, 0.04)
	local footBall = makePart("GomuWhipFoot", Vector3.new(1.85, 1.2, 2.4), Color3.fromRGB(168, 120, 66), Enum.Material.Wood, 0.02)

	local startClock = os.clock()
	local crescentFired = false
	local startYaw = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z)

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.1, totalDuration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent then
			conn:Disconnect()
			legShaft:Destroy()
			footBall:Destroy()
			return
		end
		if elapsed < windup then
			legShaft.Transparency = 1
			footBall.Transparency = 1
			return
		end
		legShaft.Transparency = 0.04
		footBall.Transparency = 0.02
		local sweepT = math.clamp((elapsed - windup) / math.max(0.08, totalDuration - windup), 0, 1)
		if not crescentFired then
			crescentFired = true
			AnimeVFX.SpawnCrescentSlash(CFrame.new(root.Position) * CFrame.Angles(0, startYaw, 0), radius * 0.45, radius, 250, 1.45, auraCol, VEST_RED, 0.34, 240)
			AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.2, 0), nil, 10)
		end

		local curYaw = startYaw - math.rad(115) + math.rad(275) * sweepT
		local legDir = Vector3.new(-math.sin(curYaw), 0, -math.cos(curYaw))
		local hipPos = root.Position + Vector3.new(0, -0.45, 0)
		local len = radius * math.sin(math.clamp(sweepT * math.pi, 0.15, math.pi * 0.85))
		local tipPos = hipPos + legDir * math.max(4.0, len)
		legShaft.Size = Vector3.new(0.84, 0.84, math.max(2.0, (tipPos - hipPos).Magnitude))
		legShaft.CFrame = CFrame.lookAt((hipPos + tipPos) * 0.5, tipPos)
		footBall.CFrame = CFrame.lookAt(tipPos, tipPos + legDir)
	end)
end

return LuffyVFX
