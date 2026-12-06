--!strict

-- VFX próprios do Monkey D. Luffy (Pré-Timeskip):
-- Braços e pernas de borracha esticando elásticos (Pistol, Bazooka, Gatling, Whip) - 100% geometria 3D sem ParticleEmitter.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local LuffyVFX = {}

local RUBBER_TAN = Color3.fromRGB(246, 200, 164)
local GEAR2_PINK = Color3.fromRGB(255, 142, 150)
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

local function isGearSecondActive(character: Model): boolean
	return character:GetAttribute("Awakened") == true
end

local function getSkinColor(character: Model): (Color3, Color3)
	if isGearSecondActive(character) then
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

-- Controle de M1 elástico por personagem (implementação completa logo abaixo das medições R15)
local m1RubberTokens: { [Model]: number } = {}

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

local function colorsAlmostEqual(a: Color3, b: Color3): boolean
	return (math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B)) < 0.04
end

-- Resolve a cor de pele real do avatar R15 (preservando também o tom rosado dinâmico do Gear Second)
local function resolveAvatarSkinColor(
	character: Model,
	refPart: BasePart?,
	extremityPart: BasePart?,
	side: string,
	isLeg: boolean
): (Color3, Enum.Material)
	local fallbackCol = getSkinColor(character)
	local mat = if refPart then refPart.Material else Enum.Material.SmoothPlastic
	local bc = character:FindFirstChildOfClass("BodyColors")
	local head = character:FindFirstChild("Head") :: BasePart?
	local rHand = character:FindFirstChild("RightHand") :: BasePart?
	local lHand = character:FindFirstChild("LeftHand") :: BasePart?

	local headCol = if head then head.Color elseif bc then bc.HeadColor3 else nil
	local handCol = if rHand then rHand.Color elseif lHand then lHand.Color elseif bc then bc.RightArmColor3 else nil

	if not isLeg then
		local armCol = if extremityPart
			then extremityPart.Color
			elseif refPart then refPart.Color
			elseif bc then (if side == "Left" then bc.LeftArmColor3 else bc.RightArmColor3)
			else nil
		return armCol or headCol or fallbackCol, mat
	end

	local legCol = if refPart
		then refPart.Color
		elseif extremityPart then extremityPart.Color
		elseif bc then (if side == "Left" then bc.LeftLegColor3 else bc.RightLegColor3)
		else nil
	if legCol and ((headCol and colorsAlmostEqual(legCol, headCol)) or (handCol and colorsAlmostEqual(legCol, handCol))) then
		return legCol, mat
	end
	return handCol or headCol or legCol or fallbackCol, mat
end

local function measureArmParts(character: Model, side: "Right" | "Left"): ArmParts
	local upper = character:FindFirstChild(side .. "UpperArm") :: BasePart?
	local lower = character:FindFirstChild(side .. "LowerArm") :: BasePart?
	local hand = character:FindFirstChild(side .. "Hand") :: BasePart?
	local refPart = lower or upper or hand
	local col, mat = resolveAvatarSkinColor(character, refPart, hand, side, false)

	local w = if refPart then math.max(0.14, refPart.Size.X) else 0.95
	local d = if refPart then math.max(0.14, refPart.Size.Z) else 0.95
	local lowerLen = if lower then lower.Size.Y elseif upper then upper.Size.Y * 0.92 else 0.80
	local handLen = if hand then hand.Size.Y else 0.35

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
		if cloned:IsA("MeshPart") then
			cloned.TextureID = ""
		end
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
		then math.max(arm.HandLen * 1.15, arm.Width * 0.48)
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
	local overlap = math.clamp(arm.Width * 0.16, 0.04, 0.14)
	local fistOverlap = math.clamp(arm.Width * 0.10, 0.03, 0.08)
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

local function spawnJetStreaksBurst(
	origin: Vector3,
	dir: Vector3,
	length: number,
	count: number,
	spreadRadius: number,
	duration: number,
	twinParallel: boolean?
)
	local folder = makeVFXFolder()
	local uDir = if dir.Magnitude > 0.05 then dir.Unit else Vector3.new(0, 0, -1)
	local right = uDir:Cross(Vector3.yAxis)
	if right.Magnitude < 0.05 then
		right = Vector3.xAxis
	else
		right = right.Unit
	end
	local up = right:Cross(uDir).Unit

	local model = Instance.new("Model")
	model.Name = "Gear2JetStreaks"
	model.Parent = folder

	type StreakItem = {
		Part: Part,
		StartPos: Vector3,
		EndPos: Vector3,
		W: number,
		L: number,
		BaseTrans: number,
		Rot: CFrame,
	}
	local items: { StreakItem } = {}
	local colors = {
		Color3.fromRGB(255, 250, 253),
		Color3.fromRGB(255, 118, 152),
		Color3.fromRGB(255, 198, 216),
		Color3.fromRGB(32, 18, 28),
	}

	for i = 1, count do
		local sideOff = if twinParallel
			then ((if i % 2 == 0 then 1 else -1) * (1.15 + (math.random() - 0.5) * 0.7))
			else ((math.random() - 0.5) * spreadRadius * 2)
		local upOff = (math.random() - 0.5) * spreadRadius * 1.4
		local basePos = origin + right * sideOff + up * upOff
		local pitchJ = math.rad((math.random() - 0.5) * 5)
		local yawJ = math.rad((math.random() - 0.5) * 6)
		local rot = CFrame.lookAt(Vector3.zero, uDir) * CFrame.Angles(pitchJ, yawJ, 0)
		local segDir = rot.LookVector

		local isCore = (i == 1 or i == 2)
		local w = if isCore then (0.20 + math.random() * 0.08) else (0.06 + math.random() * 0.08)
		local l = if isCore then math.max(8, length * 0.72) else math.max(4.5, length * (0.28 + math.random() * 0.42))
		local col = if isCore then colors[1] else colors[((i - 1) % #colors) + 1]
		local baseT = if col == colors[4] then 0.16 else (0.04 + math.random() * 0.12)

		local p = Instance.new("Part")
		p.Name = "JetStreak_" .. i
		p.Shape = Enum.PartType.Block
		p.Color = col
		p.Material = if col == colors[4] then Enum.Material.SmoothPlastic else Enum.Material.Neon
		p.Transparency = baseT
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Size = Vector3.new(w, w, l * 0.4)
		p.CFrame = CFrame.new(basePos) * rot
		p.Parent = model

		local startOffset = if isCore then l * 0.42 else (math.random() * 4.0)
		local travelSpan = math.max(4, length - l * 0.35)
		table.insert(items, {
			Part = p,
			StartPos = basePos + segDir * startOffset,
			EndPos = basePos + segDir * travelSpan,
			W = w,
			L = l,
			BaseTrans = baseT,
			Rot = rot,
		})
	end

	local t0 = os.clock()
	local dur = math.max(0.10, duration)
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local p = math.clamp((os.clock() - t0) / dur, 0, 1)
		if p >= 1 then
			conn:Disconnect()
			if model.Parent then
				model:Destroy()
			end
			return
		end
		local shootEase = 1 - ((1 - math.min(1, p / 0.45)) ^ 3)
		local thin = math.max(0.12, 1 - p * 0.85)
		local lenScale = if p < 0.35 then (0.55 + (p / 0.35) * 0.70) else (1.25 - (p - 0.35) * 0.55)
		local fade = (p ^ 1.35)
		for _, it in items do
			local pos = it.StartPos:Lerp(it.EndPos, shootEase)
			it.Part.Size = Vector3.new(it.W * thin, it.W * thin, math.max(0.5, it.L * lenScale))
			it.Part.CFrame = CFrame.new(pos) * it.Rot
			it.Part.Transparency = math.clamp(it.BaseTrans + (1 - it.BaseTrans) * fade, 0, 1)
		end
	end)
end

-- Estica o braço direito do próprio boneco em alinhamento perfeito até `range` (ou dispara riscos supersônicos no Gear Second)
function LuffyVFX.SpawnGomuPistol(character: Model, aimDir: Vector3, range: number, duration: number, isJet: boolean?)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local _, auraCol = getSkinColor(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	if isJet == true or character:GetAttribute("Awakened") == true then
		local shoulderOrigin = (root.CFrame * CFrame.new(1.15, 0.32, -0.8)).Position
		local jetPink = Color3.fromRGB(255, 128, 160)
		local jetWhite = Color3.fromRGB(255, 248, 252)
		spawnJetStreaksBurst(shoulderOrigin, dir, range, 9, 1.35, math.max(0.18, duration * 0.85), false)
		for _, d in { 2.8, range * 0.42, range * 0.86 } do
			local rPos = shoulderOrigin + dir * d
			AnimeVFX.SpawnShockwaveRing(
				CFrame.lookAt(rPos, rPos + dir) * CFrame.Angles(math.rad(90), 0, 0),
				0.9,
				if d > 20 then 7.2 else 5.2,
				0.65,
				if d > 20 then jetWhite else jetPink,
				0.18
			)
		end
		AnimeVFX.SpawnCelBurst(shoulderOrigin + dir * (range * 0.90), 1.4, 7.0, jetWhite, jetPink, 0.20, 8)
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

-- Carregamento dos dois braços (ou concentração de pressão supersônica no Gear Second)
function LuffyVFX.SpawnGomuBazookaCharge(character: Model, duration: number, isStoppedFn: (() -> boolean)?, isJet: boolean?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local _, auraCol = getSkinColor(character)

	if isJet == true or character:GetAttribute("Awakened") == true then
		local jetPink = Color3.fromRGB(255, 128, 160)
		AnimeVFX.FlashCharacterRim(character, jetPink, math.max(0.14, duration))
		AnimeVFX.SpawnShockwaveRing(
			CFrame.lookAt(root.Position, root.Position + root.CFrame.LookVector) * CFrame.Angles(math.rad(90), 0, 0),
			3.8,
			0.9,
			0.38,
			jetPink,
			math.max(0.12, duration * 0.85)
		)
		return
	end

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

-- Dash relâmpago antes do impacto do Jet Bazooka
function LuffyVFX.SpawnGomuBazookaDash(character: Model, aimDir: Vector3, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
	local jetPink = Color3.fromRGB(255, 130, 162)
	AnimeVFX.SpawnShockwaveRing(
		CFrame.lookAt(root.Position, root.Position + dir) * CFrame.Angles(math.rad(90), 0, 0),
		1.0,
		7.2,
		0.7,
		jetPink,
		0.18
	)
	spawnJetStreaksBurst(root.Position - dir * 1.5, dir, 18.0, 8, 1.8, math.max(0.14, duration + 0.06), false)
	AnimeVFX.SpawnAfterimage(character, jetPink, 0.16)
end

-- Disparo frontal duplo das duas palmas (ou riscos duplos supersônicos no Gear Second)
function LuffyVFX.SpawnGomuBazookaSlam(character: Model, aimDir: Vector3, duration: number, isJet: boolean?)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local _, auraCol = getSkinColor(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	if isJet == true or character:GetAttribute("Awakened") == true then
		local jetPink = Color3.fromRGB(255, 122, 156)
		local jetWhite = Color3.fromRGB(255, 248, 252)
		local launchPos = root.Position + Vector3.new(0, 0.35, 0) + dir * 1.4
		spawnJetStreaksBurst(launchPos, dir, 17.5, 12, 2.2, math.max(0.22, duration * 0.9), true)
		AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(launchPos + dir * 3.0, launchPos + dir * 8) * CFrame.Angles(math.rad(90), 0, 0), 1.4, 12.8, 1.1, jetPink, 0.26)
		AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(launchPos + dir * 8.0, launchPos + dir * 14) * CFrame.Angles(math.rad(90), 0, 0), 1.2, 10.5, 0.9, jetWhite, 0.22)
		AnimeVFX.SpawnCelBurst(launchPos + dir * 7.5, 2.0, 11.5, jetWhite, jetPink, 0.24, 12)
		AnimeVFX.FlashCharacterRim(character, jetWhite, 0.20)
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

type LegParts = {
	UpperLeg: BasePart?,
	LowerLeg: BasePart?,
	Foot: BasePart?,
	Width: number,
	Depth: number,
	Color: Color3,
	Material: Enum.Material,
}

local function measureLegParts(character: Model, side: string): LegParts
	local upperLeg = character:FindFirstChild(side .. "UpperLeg") :: BasePart?
	local lowerLeg = character:FindFirstChild(side .. "LowerLeg") :: BasePart?
	local foot = character:FindFirstChild(side .. "Foot") :: BasePart?
	local refPart = lowerLeg or upperLeg or foot
	local col, mat = resolveAvatarSkinColor(character, refPart, foot, side, true)
	local width = if lowerLeg then lowerLeg.Size.X elseif upperLeg then upperLeg.Size.X * 0.92 elseif foot then foot.Size.X else 0.90
	local depth = if lowerLeg then lowerLeg.Size.Z elseif upperLeg then upperLeg.Size.Z * 0.92 elseif foot then foot.Size.Z else 0.90
	return {
		UpperLeg = upperLeg,
		LowerLeg = lowerLeg,
		Foot = foot,
		Width = math.max(0.14, width),
		Depth = math.max(0.14, depth),
		Color = col,
		Material = mat,
	}
end

local function createClonedFootPart(
	footPart: BasePart?,
	legW: number,
	legD: number,
	col: Color3,
	mat: Enum.Material,
	parent: Instance,
	name: string
): BasePart
	if footPart and footPart:IsA("BasePart") then
		local cloned = footPart:Clone()
		for _, child in cloned:GetChildren() do
			child:Destroy()
		end
		cloned.Name = name
		if cloned:IsA("MeshPart") then
			cloned.TextureID = ""
		end
		cloned.Color = col
		cloned.Material = mat
		cloned.LocalTransparencyModifier = 0
		cloned.Transparency = 0
		cloned.CanCollide = false
		cloned.CanQuery = false
		cloned.CanTouch = false
		cloned.CastShadow = false
		cloned.Anchored = true
		cloned.CFrame = CFrame.new(0, -5000, 0)
		cloned.Parent = parent
		return cloned
	end
	return makeChildPart(parent, name, Vector3.new(legW * 1.04, math.max(0.22, legW * 0.54), legD * 1.28), col, mat, 0, Enum.PartType.Block)
end

-- Estica braços/pernas de borracha em cada M1 respeitando exatamente o limite da hitbox (~6.2 studs à frente)
function LuffyVFX.SpawnM1Rubber(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local nextToken = (m1RubberTokens[character] or 0) + 1
	m1RubberTokens[character] = nextToken

	local _, trailCol = getSkinColor(character)
	local isFinisher = comboStep >= 5
	local limbTrailName = if comboStep == 3
		then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
		elseif comboStep == 2 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")
	AnimeVFX.AttachLimbTrail(character, limbTrailName, trailCol, if isFinisher then Color3.fromRGB(255, 224, 96) else VEST_RED, if isFinisher then 0.36 else 0.22, if isFinisher then 0.95 else 0.65)

	if isGearSecondActive(character) then
		local origin = (root.CFrame * CFrame.new(0.95, 0.25, -0.7)).Position
		local aimDir = root.CFrame.LookVector
		if comboStep == 4 then
			spawnJetStreaksBurst(origin, aimDir, 6.2, 6, 0.95, 0.22, false)
		else
			spawnJetStreaksBurst(origin, aimDir, if isFinisher then 6.5 else 5.8, if isFinisher then 7 else 4, if isFinisher then 1.15 else 0.85, if isFinisher then 0.32 else 0.20, false)
		end
		return
	end

	local container = Instance.new("Folder")
	container.Name = "LuffyM1RubberVFX"
	container.Parent = makeVFXFolder()

	nextHideToken += 1
	local hideTok = nextHideToken
	local hiddenParts: { BasePart } = {}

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
		releaseTokenHides(hiddenParts, hideTok)
		if container.Parent then
			container:Destroy()
		end
	end

	if comboStep == 3 then
		-- M1-3: Rasteira / chute circular elástico horizontal (Gomu Gomu Whip curto dentro da hitbox)
		local leg = measureLegParts(character, "Right")
		hideLimbForToken(leg.LowerLeg, hideTok, hiddenParts)
		hideLimbForToken(leg.Foot, hideTok, hiddenParts)

		local shaft = makeChildPart(container, "WhipM1Shaft", Vector3.new(leg.Width, leg.Depth, 1.4), leg.Color, leg.Material, 0, Enum.PartType.Block)
		local footPart = createClonedFootPart(leg.Foot, leg.Width, leg.Depth, leg.Color, leg.Material, container, "WhipM1Foot")
		local duration = 0.34
		local shockFired = false

		conn = RunService.RenderStepped:Connect(function()
			local elapsed = os.clock() - startClock
			local p = math.clamp(elapsed / duration, 0, 1)
			if p >= 1 or m1RubberTokens[character] ~= nextToken or not character.Parent or not root.Parent or isCharacterInterrupted(character) then
				cleanup()
				return
			end

			local whipP = if p < 0.16 then 0 else math.clamp((p - 0.16) / 0.84, 0, 1)
			local ext = if whipP <= 0
				then 0
				elseif whipP < 0.34 then (1 - ((1 - (whipP / 0.34)) ^ 3))
				else math.max(0, 1 - TweenService:GetValue((whipP - 0.34) / 0.66, Enum.EasingStyle.Back, Enum.EasingDirection.Out))

			local reach = 1.6 + 4.0 * ext
			local sweepAng = math.rad(-72 + 144 * whipP)
			local hipPivot = (root.CFrame * CFrame.new(0.55, -0.52, -0.35)).Position
			local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			if flatLook.Magnitude < 0.05 then
				flatLook = Vector3.new(0, 0, -1)
			end
			local sweepDir = (CFrame.lookAt(Vector3.zero, flatLook) * CFrame.Angles(0, sweepAng, 0)).LookVector
			local tipPos = hipPivot + sweepDir * reach

			shaft.Size = Vector3.new(leg.Width * 0.94, leg.Depth * 0.94, math.max(0.6, reach - 0.35))
			shaft.CFrame = CFrame.lookAt(hipPivot + sweepDir * ((reach - 0.35) * 0.5), tipPos)
			footPart.CFrame = CFrame.lookAt(tipPos, tipPos + sweepDir) * CFrame.Angles(math.rad(-90), 0, 0)

			if not shockFired and whipP > 0.36 then
				shockFired = true
				AnimeVFX.SpawnShockwaveRing(
					CFrame.lookAt(tipPos, tipPos + sweepDir) * CFrame.Angles(math.rad(90), 0, 0),
					leg.Width * 1.1,
					4.4,
					0.5,
					WIND_WHITE,
					0.16
				)
			end
		end)
		return
	elseif comboStep == 4 then
		-- M1-4: Sequência rápida de dois jabs elásticos curtos (mini Gatling visual dentro da hitbox)
		local armL = measureArmParts(character, "Left")
		local armR = measureArmParts(character, "Right")
		hideLimbForToken(armL.Hand, hideTok, hiddenParts)
		hideLimbForToken(armR.Hand, hideTok, hiddenParts)

		local extL = createWeldedArmExtension(container, armL, "MiniGatlingL", -1, false)
		local extR = createWeldedArmExtension(container, armR, "MiniGatlingR", 1, false)
		local duration = 0.34
		local pop1 = false
		local pop2 = false

		conn = RunService.RenderStepped:Connect(function()
			local elapsed = os.clock() - startClock
			local p = math.clamp(elapsed / duration, 0, 1)
			if p >= 1 or m1RubberTokens[character] ~= nextToken or not character.Parent or not root.Parent or isCharacterInterrupted(character) then
				cleanup()
				return
			end

			local jab1P = math.clamp(p / 0.56, 0, 1)
			local ext1 = if p > 0.56
				then 0
				elseif jab1P < 0.42 then (1 - ((1 - (jab1P / 0.42)) ^ 3))
				else math.max(0, 1 - TweenService:GetValue((jab1P - 0.42) / 0.58, Enum.EasingStyle.Back, Enum.EasingDirection.Out))

			local jab2P = math.clamp((p - 0.36) / 0.64, 0, 1)
			local ext2 = if p < 0.36
				then 0
				elseif jab2P < 0.40 then (1 - ((1 - (jab2P / 0.40)) ^ 3))
				else math.max(0, 1 - TweenService:GetValue((jab2P - 0.40) / 0.60, Enum.EasingStyle.Back, Enum.EasingDirection.Out))

			local aimDir = root.CFrame.LookVector
			updateWeldedArmExtension(extL, root, aimDir, 0.14 + 3.0 * ext1, if ext1 > 0.04 then 0 else 1, nil)
			updateWeldedArmExtension(extR, root, aimDir, 0.14 + 3.3 * ext2, if ext2 > 0.04 then 0 else 1, nil)

			if not pop1 and ext1 > 0.65 then
				pop1 = true
				AnimeVFX.SpawnShockwaveRing(
					CFrame.lookAt(extL.Fist.Position, extL.Fist.Position + aimDir) * CFrame.Angles(math.rad(90), 0, 0),
					0.8,
					3.4,
					0.45,
					WIND_WHITE,
					0.14
				)
			end
			if not pop2 and ext2 > 0.65 then
				pop2 = true
				AnimeVFX.SpawnShockwaveRing(
					CFrame.lookAt(extR.Fist.Position, extR.Fist.Position + aimDir) * CFrame.Angles(math.rad(90), 0, 0),
					0.8,
					3.8,
					0.5,
					WIND_WHITE,
					0.14
				)
			end
		end)
		return
	end

	-- M1-1 (direito), M1-2 (esquerdo) e M1-5 (Pistol pesado frontal com puxada de antecipação)
	local side: "Right" | "Left" = if comboStep == 2 then "Left" else "Right"
	local arm = measureArmParts(character, side)
	hideLimbForToken(arm.Hand, hideTok, hiddenParts)

	local extObj = createWeldedArmExtension(container, arm, "M1Pistol_" .. side, if side == "Right" then 1 else -1, false)
	updateWeldedArmExtension(extObj, root, root.CFrame.LookVector, 0.14, 0, nil)

	local duration = if isFinisher then 0.60 else 0.34
	local launchDelay = if isFinisher then 0.14 else 0.06
	local maxExtraReach = if isFinisher then 4.5 else 3.7
	local shockFired = false

	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / duration, 0, 1)
		if p >= 1 or m1RubberTokens[character] ~= nextToken or not character.Parent or not root.Parent or isCharacterInterrupted(character) then
			cleanup()
			return
		end

		local shootP = if elapsed < launchDelay
			then 0
			else math.clamp((elapsed - launchDelay) / math.max(0.06, duration - launchDelay), 0, 1)
		local ext = if shootP <= 0
			then 0
			elseif shootP < 0.32 then (1 - ((1 - (shootP / 0.32)) ^ 3))
			else math.max(0, 1 - TweenService:GetValue((shootP - 0.32) / 0.68, Enum.EasingStyle.Back, Enum.EasingDirection.Out))

		local dir = root.CFrame.LookVector
		updateWeldedArmExtension(extObj, root, dir, 0.14 + maxExtraReach * ext, 0, nil)

		if not shockFired and ext > 0.55 then
			shockFired = true
			local ringPos = extObj.Fist.Position
			AnimeVFX.SpawnShockwaveRing(
				CFrame.lookAt(ringPos, ringPos + dir) * CFrame.Angles(math.rad(90), 0, 0),
				arm.Width * (if isFinisher then 1.25 else 0.95),
				if isFinisher then 5.4 else 3.6,
				if isFinisher then 0.72 else 0.45,
				if isFinisher then Color3.fromRGB(255, 224, 96) else WIND_WHITE,
				if isFinisher then 0.22 else 0.15
			)
		end
	end)
end

-- Windup enxuto do Gatling Gun: concentra pressão de vento ao redor do corpo antes da rajada multiplicada
function LuffyVFX.SpawnGomuGatlingWindup(character: Model, windup: number, _isStoppedFn: (() -> boolean)?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local _, auraCol = getSkinColor(character)
	AnimeVFX.FlashCharacterRim(character, auraCol, math.max(0.12, windup))
	AnimeVFX.SpawnShockwaveRing(
		CFrame.lookAt(root.Position, root.Position + root.CFrame.LookVector) * CFrame.Angles(math.rad(90), 0, 0),
		3.2,
		0.9,
		0.32,
		auraCol,
		math.max(0.10, windup)
	)
end

type GatlingArmSlot = {
	Arm: Part,
	Fist: BasePart,
	WindStreak: Part,
	Width: number,
	Depth: number,
	FistH: number,
	Active: boolean,
	StartAt: number,
	Life: number,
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

-- Efeito de braços se multiplicando (ou riscos supersônicos de Jet Gatling) encaixado na hitbox (10.0 x 6.8 x 15.5, Z = 1.0..16.5)
function LuffyVFX.SpawnGomuGatling(
	character: Model,
	aimDir: Vector3,
	duration: number,
	isStoppedFn: (() -> boolean)?,
	isJet: boolean?
)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local _, auraCol = getSkinColor(character)
	local isGear2 = isGearSecondActive(character)
	local jetMode = isJet == true or character:GetAttribute("Awakened") == true
	local armR = measureArmParts(character, "Right")
	local armL = measureArmParts(character, "Left")
	local skinCol = armR.Color

	local perf = AnimeVFX.IsPerformanceMode()
	local slotCount = if jetMode then (if perf then 18 else 32) else (if perf then 14 else 26)
	local spawnInterval = if jetMode then (if perf then 0.018 else 0.012) else (if perf then 0.022 else 0.016)
	local spawnPerBatch = if perf then 1 else 2
	local hideCF = CFrame.new(0, -5000, 0)

	local container = Instance.new("Folder")
	container.Name = if jetMode then "GomuJetGatlingStreaks" else "GomuGatlingMultipliedArms"
	container.Parent = makeVFXFolder()

	local jetColors = {
		Color3.fromRGB(255, 250, 253),
		Color3.fromRGB(255, 118, 152),
		Color3.fromRGB(255, 202, 220),
		Color3.fromRGB(28, 16, 26),
	}

	local slots: { GatlingArmSlot } = {}
	for i = 1, slotCount do
		local sideArm = if i % 2 == 0 then armR else armL
		local slotW = sideArm.Width
		local slotD = sideArm.Depth
		local slotCol = sideArm.Color
		local slotMat = sideArm.Material
		local slotFistH = math.max(sideArm.HandLen * 1.35, slotW * 0.58)
		local armSeg: Part
		local fistPart: BasePart
		local windStreak: Part

		if jetMode then
			local jCol = jetColors[((i - 1) % #jetColors) + 1]
			local jMat = if jCol == jetColors[4] then Enum.Material.SmoothPlastic else Enum.Material.Neon
			armSeg = makeChildPart(container, "JetGatStreak_" .. i, Vector3.new(0.11, 3.8, 0.11), jCol, jMat, 0.06)
			fistPart = makeChildPart(container, "JetGatTip_" .. i, Vector3.new(0.20, 0.52, 0.20), jetColors[1], Enum.Material.Neon, 0.08)
			windStreak = makeChildPart(container, "JetGatLine_" .. i, Vector3.new(0.05, 4.6, 0.05), jetColors[2], Enum.Material.Neon, 0.24)
		else
			armSeg = makeChildPart(container, "GatMultArm_" .. i, Vector3.new(slotW, 2.4, slotD), slotCol, slotMat, 0.14)
			local refHand = sideArm.Hand
			if refHand and refHand:IsA("BasePart") then
				local cloned = refHand:Clone()
				for _, child in cloned:GetChildren() do
					child:Destroy()
				end
				cloned.Name = "GatMultFist_" .. i
				if cloned:IsA("MeshPart") then
					cloned.TextureID = ""
				end
				cloned.Size = Vector3.new(slotW * 1.04, slotFistH, slotD * 1.04)
				cloned.Color = slotCol
				cloned.Material = slotMat
				cloned.LocalTransparencyModifier = 0
				cloned.Transparency = 0.08
				cloned.CanCollide = false
				cloned.CanQuery = false
				cloned.CanTouch = false
				cloned.CastShadow = false
				cloned.Anchored = true
				cloned.CFrame = hideCF
				cloned.Parent = container
				fistPart = cloned
			else
				fistPart = makeChildPart(container, "GatMultFist_" .. i, Vector3.new(slotW * 1.04, slotFistH, slotD * 1.04), slotCol, slotMat, 0.08)
			end

			windStreak = makeChildPart(
				container,
				"GatMultWind_" .. i,
				Vector3.new(slotW * 1.18, 2.8, slotD * 1.18),
				if isGear2 then VEST_RED else auraCol,
				Enum.Material.Neon,
				0.72
			)
		end

		table.insert(slots, {
			Arm = armSeg,
			Fist = fistPart,
			WindStreak = windStreak,
			Width = slotW,
			Depth = slotD,
			FistH = slotFistH,
			Active = false,
			StartAt = 0,
			Life = 0.095,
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

	local startClock = os.clock()
	local totalDur = math.max(0.24, duration)
	local maxChannelDur = math.max(0.12, totalDur - 0.18)
	local lastSpawnAt = -1
	local nextSlotIdx = 1
	local nextSide = 1
	local punchCounter = 0
	local lastDustAt = 0
	local stopping = false
	local stopAtClock = 0
	local finisherBurstDone = false
	local finished = false

	AnimeVFX.SpawnShockwaveRing(
		CFrame.lookAt(root.Position + root.CFrame.LookVector * 2.2, root.Position + root.CFrame.LookVector * 8) * CFrame.Angles(math.rad(90), 0, 0),
		1.2,
		7.8,
		0.7,
		if jetMode then Color3.fromRGB(255, 132, 166) else auraCol,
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
		if container.Parent then
			container:Destroy()
		end
	end

	local function activateMultipliedArm(
		slot: GatlingArmSlot,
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
		-- Limites calculados para todas as pontas ficarem dentro da hitbox (X +-4.7, Y +-3.0, Z 1..16.5)
		local offX = side * (0.95 + math.abs(math.cos(angle)) * spreadRadiusX * radial)
		local offY = math.sin(angle) * spreadRadiusY * radial
		slot.Active = true
		slot.StartAt = now
		slot.Life = life
		slot.BaseOffsetX = offX
		slot.BaseOffsetY = offY
		slot.BaseDepthZ = depthMin + math.random() * (depthMax - depthMin)
		slot.YawOffset = side * (0.04 + radial * 0.08)
		slot.PitchOffset = math.sin(angle) * radial * 0.08
		slot.ArmLen = if jetMode then (3.6 + math.random() * 1.8) else (2.45 + math.random() * 0.90)
		slot.SurgeDist = surgeDist
		slot.BaseAlpha = if jetMode then (0.04 + math.random() * 0.12) else (0.08 + math.random() * 0.14)
		slot.PeakShocked = false
	end

	conn = RunService.RenderStepped:Connect(function()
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

		local liveDir = if root.CFrame.LookVector.Magnitude > 0.05 then root.CFrame.LookVector.Unit else aimDir.Unit
		local right = liveDir:Cross(Vector3.new(0, 1, 0))
		if right.Magnitude < 0.05 then
			right = root.CFrame.RightVector
		else
			right = right.Unit
		end
		local up = right:Cross(liveDir).Unit

		-- Spawna múltiplos socos (ou riscos supersônicos no Gear Second) dentro da caixa exata da hitbox (Z = 1.0..16.5)
		if not stopping and (elapsed - lastSpawnAt) >= spawnInterval then
			lastSpawnAt = elapsed
			for _ = 1, spawnPerBatch do
				local slot = slots[nextSlotIdx]
				nextSlotIdx = (nextSlotIdx % slotCount) + 1
				nextSide = -nextSide
				punchCounter += 1
				if jetMode then
					activateMultipliedArm(slot, now, nextSide, 0.2, 6.8, 2.55, 2.1, 4.2, 0.068 + math.random() * 0.024)
				else
					activateMultipliedArm(slot, now, nextSide, 0.2, 9.6, 2.35, 2.0, 3.2, 0.082 + math.random() * 0.030)
				end
			end
		end

		if not perf and not stopping and (elapsed - lastDustAt) >= 0.16 then
			lastDustAt = elapsed
			AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.35, 0) - liveDir * 0.6, nil, 4)
		end

		-- Clímax final ao soltar ou completar 5s
		if stopping and not finisherBurstDone then
			finisherBurstDone = true
			local burstCount = if jetMode then (if perf then 5 else 8) else (if perf then 4 else 6)
			for b = 1, burstCount do
				local slot = slots[nextSlotIdx]
				nextSlotIdx = (nextSlotIdx % slotCount) + 1
				local bSide = if b % 2 == 0 then 1 else -1
				if jetMode then
					activateMultipliedArm(slot, now, bSide, 3.8, 6.8, 2.3, 1.7, 4.6, 0.16)
				else
					activateMultipliedArm(slot, now, bSide, 5.2, 9.4, 2.1, 1.5, 4.1, 0.17)
				end
				slot.BaseAlpha = 0.04
			end
			local slamOrigin = root.Position + liveDir * 12.2 + up * 0.30
			local ringCF = CFrame.lookAt(slamOrigin, slamOrigin + liveDir) * CFrame.Angles(math.rad(90), 0, 0)
			local burstCol = if jetMode then Color3.fromRGB(255, 132, 166) else auraCol
			AnimeVFX.SpawnShockwaveRing(ringCF, 1.6, 10.6, 0.95, burstCol, 0.24)
			AnimeVFX.SpawnCelBurst(slamOrigin, 1.9, 9.6, burstCol, if isGear2 then VEST_RED else skinCol, 0.22, if perf then 6 else 10)
			AnimeVFX.FlashCharacterRim(character, burstCol, 0.18)
		end

		-- Centro vertical exato da hitbox (+0.3 acima do root)
		local boxCenterOrigin = root.Position + up * 0.30

		for idx, slot in slots do
			if not slot.Active then
				continue
			end
			local u = (now - slot.StartAt) / slot.Life
			if u >= 1 then
				slot.Active = false
				slot.Arm.CFrame = hideCF
				slot.Fist.CFrame = hideCF
				slot.WindStreak.CFrame = hideCF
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

			if jetMode then
				local thin = math.max(0.28, 1 - u * 0.65)
				slot.Arm.Size = Vector3.new(0.11 * thin, slot.ArmLen * (0.75 + snapEase * 0.35), 0.11 * thin)
				slot.Arm.Transparency = trans
				slot.Arm.CFrame = CFrame.new(armCenter) * segRot

				slot.Fist.Size = Vector3.new(0.22 * thin, 0.56, 0.22 * thin)
				slot.Fist.Transparency = math.clamp(trans + 0.08, 0, 1)
				slot.Fist.CFrame = CFrame.new(tipPos) * segRot

				local sideShift = right * (0.14 * (if idx % 2 == 0 then 1 else -1))
				slot.WindStreak.Size = Vector3.new(0.05 * thin, slot.ArmLen * 1.18, 0.05 * thin)
				slot.WindStreak.Transparency = math.clamp(trans + 0.18, 0, 1)
				slot.WindStreak.CFrame = CFrame.new(armCenter + sideShift - punchDir * 0.35) * segRot
			else
				slot.Arm.Size = Vector3.new(slot.Width, slot.ArmLen, slot.Depth)
				slot.Arm.Transparency = trans
				slot.Arm.CFrame = CFrame.new(armCenter) * segRot

				slot.Fist.Transparency = math.clamp(trans * 0.85, 0, 1)
				slot.Fist.CFrame = CFrame.new(tipPos + punchDir * (slot.FistH * 0.42)) * segRot

				if u < 0.72 then
					local windFade = u / 0.72
					slot.WindStreak.Size = Vector3.new(slot.Width * 1.18, slot.ArmLen * 1.15, slot.Depth * 1.18)
					slot.WindStreak.Transparency = 0.70 + windFade * 0.28
					slot.WindStreak.CFrame = CFrame.new(armCenter - punchDir * 0.28) * segRot
				else
					slot.WindStreak.CFrame = hideCF
				end
			end

			if not slot.PeakShocked and u >= 0.32 then
				slot.PeakShocked = true
				if (idx + punchCounter) % (if perf then 4 else 3) == 0 then
					AnimeVFX.SpawnShockwaveRing(
						CFrame.lookAt(tipPos + punchDir * 0.4, tipPos + punchDir * 1.4) * CFrame.Angles(math.rad(90), 0, 0),
						0.60,
						if jetMode then 3.4 else 3.0,
						0.28,
						if jetMode then Color3.fromRGB(255, 138, 170) else auraCol,
						0.11
					)
				end
			end
		end
	end)
end

-- Perna de borracha curva em cilindros + pé real + rastro contínuo e vórtices circulares de vento (Gomu Gomu no Whip)
function LuffyVFX.SpawnGomuWhip(character: Model, windup: number, totalDuration: number, radius: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local legR = measureLegParts(character, "Right")
	local _, auraCol = getSkinColor(character)
	local isGear2 = isGearSecondActive(character)
	local windCol = if isGear2 then Color3.fromRGB(255, 146, 184) else Color3.fromRGB(190, 232, 255)
	local coreWhite = Color3.fromRGB(255, 252, 246)

	local container = Instance.new("Folder")
	container.Name = "GomuWhipVFX"
	container.Parent = makeVFXFolder()

	nextHideToken += 1
	local myToken = nextHideToken
	local hiddenParts: { BasePart } = {}
	hideLimbForToken(legR.LowerLeg, myToken, hiddenParts)
	hideLimbForToken(legR.Foot, myToken, hiddenParts)

	local SEG_COUNT = 6
	local TRAIL_SLOTS = 10
	local hideCF = CFrame.new(0, -5000, 0)
	local baseW = math.max(0.14, legR.Width * 1.04)
	local baseD = math.max(0.14, legR.Depth * 1.04)

	local segments: { Part } = {}
	for i = 1, SEG_COUNT do
		segments[i] = makeChildPart(container, "WhipSeg" .. tostring(i), Vector3.new(1, baseD, baseW), legR.Color, legR.Material, 0.02, Enum.PartType.Cylinder)
	end
	local joints: { Part } = {}
	for i = 1, SEG_COUNT - 1 do
		joints[i] = makeChildPart(container, "WhipJoint" .. tostring(i), Vector3.new(baseD, baseD, baseW), legR.Color, legR.Material, 0.02, Enum.PartType.Ball)
	end

	local footPart = createClonedFootPart(legR.Foot, legR.Width, legR.Depth, legR.Color, legR.Material, container, "GomuWhipFoot")
	local baseFootSize = footPart.Size

	local trailOuters: { Part } = {}
	local trailCores: { Part } = {}
	for i = 1, TRAIL_SLOTS do
		trailOuters[i] = makeChildPart(container, "WhipTrailOut" .. tostring(i), Vector3.new(0.4, 0.16, 1), windCol, Enum.Material.Neon, 0.25, Enum.PartType.Block)
		trailCores[i] = makeChildPart(container, "WhipTrailCore" .. tostring(i), Vector3.new(0.2, 0.20, 1), coreWhite, Enum.Material.Neon, 0.10, Enum.PartType.Block)
	end

	local startClock = os.clock()
	local totalDur = math.max(0.24, totalDuration)
	local sweepStart = math.max(0.06, windup)
	local sweepEnd = math.max(sweepStart + 0.18, totalDur - 0.09)
	local startYaw = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z)

	local windupFired = false
	local sweepFired = false
	local pulse1Fired = false
	local pulse2Fired = false
	local tipHistory: { Vector3 } = {}
	local finished = false
	local conn: RBXScriptConnection

	local function hideVisuals()
		for i = 1, SEG_COUNT do
			segments[i].CFrame = hideCF
		end
		for i = 1, SEG_COUNT - 1 do
			joints[i].CFrame = hideCF
		end
		footPart.CFrame = hideCF
		for i = 1, TRAIL_SLOTS do
			trailOuters[i].CFrame = hideCF
			trailCores[i].CFrame = hideCF
		end
	end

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

	local function orientCylinderSegment(part: Part, p0: Vector3, p1: Vector3, diamW: number, diamD: number)
		local seg = p1 - p0
		local len = math.max(0.18, seg.Magnitude)
		local xAxis = if len > 0.001 then seg.Unit else Vector3.xAxis
		local refUp = if math.abs(xAxis.Y) > 0.94 then Vector3.zAxis else Vector3.yAxis
		local zAxis = xAxis:Cross(refUp).Unit
		local yAxis = zAxis:Cross(xAxis).Unit
		part.Size = Vector3.new(len + math.min(diamW, diamD) * 0.10, diamD, diamW)
		part.CFrame = CFrame.fromMatrix((p0 + p1) * 0.5, xAxis, yAxis, zAxis)
	end

	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / totalDur, 0, 1)
		if p >= 1 or not character.Parent or not root.Parent or isCharacterInterrupted(character) then
			cleanup()
			return
		end

		if elapsed < sweepStart then
			hideVisuals()
			if not windupFired then
				windupFired = true
				AnimeVFX.FlashCharacterRim(character, windCol, sweepStart)
				AnimeVFX.SpawnShockwaveRing(CFrame.new(root.Position - Vector3.new(0, 1.4, 0)), 4.6, 1.2, 0.45, windCol, math.max(0.08, sweepStart))
			end
			return
		end

		local hipBasePos = if legR.UpperLeg and legR.UpperLeg.Parent
			then legR.UpperLeg.CFrame:PointToWorldSpace(Vector3.new(0, -legR.UpperLeg.Size.Y * 0.36, 0))
			else (root.Position + Vector3.new(0, -0.55, 0))

		local sweepT = math.clamp((elapsed - sweepStart) / math.max(0.08, sweepEnd - sweepStart), 0, 1)
		local retractT = if elapsed > sweepEnd
			then math.clamp((elapsed - sweepEnd) / math.max(0.04, totalDur - sweepEnd), 0, 1)
			else 0

		local angleU = 1 - ((1 - sweepT) ^ 2.15)
		local ext: number
		if retractT > 0 then
			ext = math.max(0.04, (1 - retractT) ^ 1.8) * 0.32
		elseif sweepT < 0.24 then
			ext = 1 - ((1 - sweepT / 0.24) ^ 2.2)
		elseif sweepT < 0.72 then
			local midU = (sweepT - 0.24) / 0.48
			ext = 1 - (midU * midU) * 0.16
		else
			local endU = (sweepT - 0.72) / 0.28
			ext = 0.84 * (1 - endU * 0.62)
		end

		local tipYaw = startYaw - math.rad(130) + math.rad(325) * angleU
		local curLen = math.max(1.6, radius * ext)
		local lagMaxDeg = 34 * (0.45 + 0.55 * (1 - sweepT))
		local tipArcY = math.sin(angleU * math.pi) * 1.15 - 0.35

		local pts: { Vector3 } = table.create(SEG_COUNT + 1)
		for i = 0, SEG_COUNT do
			local u = i / SEG_COUNT
			local lagDeg = lagMaxDeg * math.sin(u * math.pi)
			local ang = tipYaw - math.rad(lagDeg)
			local r = curLen * u
			local ptY = hipBasePos.Y + tipArcY * (u ^ 0.9) + math.sin(u * math.pi) * math.cos(sweepT * math.pi * 2) * 0.42
			pts[i + 1] = Vector3.new(hipBasePos.X - math.sin(ang) * r, ptY, hipBasePos.Z - math.cos(ang) * r)
		end

		for i = 1, SEG_COUNT do
			local uMid = (i - 0.5) / SEG_COUNT
			local taper = 1.02 - 0.16 * uMid
			orientCylinderSegment(segments[i], pts[i], pts[i + 1], baseW * taper, baseD * taper)
		end
		for i = 1, SEG_COUNT - 1 do
			local uKnot = i / SEG_COUNT
			local taper = 1.02 - 0.16 * uKnot
			local jointD = baseD * taper
			joints[i].Size = Vector3.new(jointD, jointD, baseW * taper)
			joints[i].CFrame = CFrame.new(pts[i + 1])
		end

		local tipPos = pts[SEG_COUNT + 1]
		local prevPt = pts[SEG_COUNT]
		local legVec = tipPos - prevPt
		local legOut = if legVec.Magnitude > 0.05 then Vector3.new(legVec.X, 0, legVec.Z).Unit else Vector3.new(-math.sin(tipYaw), 0, -math.cos(tipYaw))
		local sweepTang = Vector3.new(-math.cos(tipYaw), 0, math.sin(tipYaw))
		local footScale = 1 + 0.28 * ext
		footPart.Size = baseFootSize * footScale
		footPart.CFrame = CFrame.lookAt(tipPos, tipPos + (sweepTang * 0.85 + legOut * 0.52).Unit, Vector3.yAxis)
			* CFrame.Angles(0, 0, math.rad(-14))

		if retractT == 0 then
			table.insert(tipHistory, 1, tipPos)
			if #tipHistory > (TRAIL_SLOTS + 1) then
				table.remove(tipHistory)
			end
		elseif #tipHistory > 0 then
			table.remove(tipHistory)
		end

		for i = 1, TRAIL_SLOTS do
			local pA = tipHistory[i]
			local pB = tipHistory[i + 1]
			if pA and pB and (pB - pA).Magnitude > 0.05 then
				local segVec = pB - pA
				local segLen = segVec.Magnitude
				local fwd = segVec.Unit
				local radRight = Vector3.yAxis:Cross(fwd)
				if radRight.Magnitude < 0.01 then
					radRight = Vector3.xAxis
				else
					radRight = radRight.Unit
				end
				local upAxis = fwd:Cross(radRight).Unit
				local trailCF = CFrame.fromMatrix((pA + pB) * 0.5, radRight, upAxis, -fwd)
				local age = (i - 1) / TRAIL_SLOTS
				local fadeW = (1 - age) ^ 1.25
				local bladeW = math.max(0.14, 2.35 * fadeW)

				trailOuters[i].Size = Vector3.new(bladeW, 0.16, segLen + 0.35)
				trailOuters[i].CFrame = trailCF
				trailOuters[i].Transparency = 0.22 + age * 0.76

				trailCores[i].Size = Vector3.new(bladeW * 0.42, 0.20, segLen + 0.25)
				trailCores[i].CFrame = trailCF
				trailCores[i].Transparency = 0.08 + age * 0.90
			else
				trailOuters[i].CFrame = hideCF
				trailCores[i].CFrame = hideCF
			end
		end

		if not sweepFired then
			sweepFired = true
			AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.2, 0), Color3.fromRGB(228, 236, 248), 14)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(root.Position - Vector3.new(0, 1.8, 0)), 1.6, radius * 0.95, 0.95, windCol, 0.24)
			AnimeVFX.SpawnCrescentSlash(
				CFrame.new(hipBasePos) * CFrame.Angles(math.rad(3), startYaw - math.rad(25), 0),
				radius * 0.38,
				radius * 1.06,
				285,
				1.75,
				coreWhite,
				windCol,
				0.24,
				300
			)
			AnimeVFX.SpawnCrescentSlash(
				CFrame.new(hipBasePos) * CFrame.Angles(math.rad(-7), startYaw + math.rad(20), math.rad(5)),
				radius * 0.48,
				radius * 1.14,
				240,
				1.15,
				windCol,
				VEST_RED,
				0.26,
				270
			)
		end

		if not pulse1Fired and sweepT >= 0.28 then
			pulse1Fired = true
			AnimeVFX.SpawnCrescentSlash(
				CFrame.new(hipBasePos + Vector3.new(0, 0.55, 0)) * CFrame.Angles(math.rad(6), tipYaw + math.rad(30), math.rad(-4)),
				radius * 0.52,
				radius * 1.18,
				165,
				1.25,
				coreWhite,
				windCol,
				0.22,
				220
			)
			AnimeVFX.SpawnShockwaveRing(
				CFrame.new(root.Position) * CFrame.Angles(math.rad(10), tipYaw, 0),
				2.4,
				radius * 0.72,
				0.65,
				windCol,
				0.20
			)
		end

		if not pulse2Fired and sweepT >= 0.56 then
			pulse2Fired = true
			AnimeVFX.SpawnCrescentSlash(
				CFrame.new(hipBasePos - Vector3.new(0, 0.2, 0)) * CFrame.Angles(math.rad(-8), tipYaw + math.rad(15), math.rad(6)),
				radius * 0.64,
				radius * 1.26,
				150,
				1.35,
				coreWhite,
				auraCol,
				0.24,
				200
			)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(hipBasePos), radius * 0.58, radius * 1.18, 1.05, windCol, 0.25)
			AnimeVFX.SpawnSparkShards(tipPos, 8, coreWhite, windCol, 12, 0.35, 0.16)
		end
	end)
end

-- ============================================================================
-- GEAR SECOND: POSE + PELE ROSADA BRILHANTE + VAPOR VOLUMÉTRICO 3D (POOLED)
-- ============================================================================
local MAX_STEAM_POOL = 210
local STEAM_HIDE_CF = CFrame.new(0, -5000, 0)
local STEAM_WHITE = Color3.fromRGB(252, 248, 252)
local STEAM_ROSE = Color3.fromRGB(255, 214, 226)
local STEAM_MIST = Color3.fromRGB(242, 228, 236)
local GEAR2_FLUSH_SKIN = Color3.fromRGB(255, 138, 148)
local GEAR2_GLOW_FILL = Color3.fromRGB(255, 92, 132)
local GEAR2_GLOW_RIM = Color3.fromRGB(255, 188, 210)

local STEAM_BODY_LIMBS = {
	"UpperTorso",
	"RightUpperArm",
	"LeftUpperArm",
	"RightLowerArm",
	"LeftLowerArm",
	"RightUpperLeg",
	"LeftUpperLeg",
	"Head",
}

local R15_SKIN_PARTS = {
	"Head",
	"LowerTorso",
	"UpperTorso",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
}

type SteamPuff = {
	Part: Part,
	Start: number,
	Duration: number,
	Origin: Vector3,
	Vel: Vector3,
	Accel: Vector3,
	StartSize: Vector3,
	EndSize: Vector3,
	StartTrans: number,
	CurlPhase: number,
	CurlSpeed: number,
	CurlRadius: number,
	AlignToVel: boolean,
	FixedRot: CFrame,
}

type Gear2SkinPartRec = {
	Part: BasePart,
	OrigColor: Color3,
	OrigReflectance: number,
}

type Gear2FaceMeshRec = {
	Mesh: SpecialMesh,
	OrigVertexColor: Vector3,
}

type Gear2State = {
	Character: Model,
	StartedAt: number,
	Duration: number,
	PoseDuration: number,
	ClimaxAt: number,
	Pump1Fired: boolean,
	Pump2Fired: boolean,
	ClimaxFired: boolean,
	NextEmitAt: number,
	LimbIdx: number,
	BodyColorsInst: BodyColors?,
	OrigHeadCol: Color3?,
	OrigTorsoCol: Color3?,
	OrigRArmCol: Color3?,
	OrigLArmCol: Color3?,
	OrigRLegCol: Color3?,
	OrigLLegCol: Color3?,
	SkinParts: { Gear2SkinPartRec },
	FaceMeshes: { Gear2FaceMeshRec },
	Light: PointLight?,
}

local steamPool: { Part } = {}
local steamPoolFolderCache: Folder? = nil
local activeSteamPuffs: { SteamPuff } = {}
local activeGear2Modes: { [Model]: Gear2State } = {}
local steamConn: RBXScriptConnection? = nil

local function getSteamPoolFolder(): Folder
	if steamPoolFolderCache and steamPoolFolderCache.Parent then
		return steamPoolFolderCache
	end
	local vfxRoot = makeVFXFolder()
	local existing = vfxRoot:FindFirstChild("Gear2SteamPool")
	if existing and existing:IsA("Folder") then
		steamPoolFolderCache = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "Gear2SteamPool"
	folder.Parent = vfxRoot
	steamPoolFolderCache = folder
	return folder
end

local function acquireSteamSphere(color: Color3, size: Vector3, trans: number): Part
	local n = #steamPool
	local p: Part
	if n > 0 then
		p = steamPool[n]
		steamPool[n] = nil
	else
		p = Instance.new("Part")
		p.Name = "Gear2SteamOrb"
		p.Material = Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = STEAM_HIDE_CF

		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		p.Parent = getSteamPoolFolder()
	end
	p.Color = color
	p.Size = size
	p.Transparency = trans
	return p
end

local function releaseSteamSphere(p: Part)
	if not p.Parent then
		return
	end
	p.Transparency = 1
	p.CFrame = STEAM_HIDE_CF
	if #steamPool < MAX_STEAM_POOL then
		table.insert(steamPool, p)
	else
		p:Destroy()
	end
end

local function safeAlignedCF(pos: Vector3, dir: Vector3): CFrame
	if dir.Magnitude < 0.001 then
		return CFrame.new(pos)
	end
	local u = dir.Unit
	local upRef = if math.abs(u.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
	return CFrame.lookAt(pos, pos + u, upRef) * CFrame.Angles(math.rad(-90), 0, 0)
end

local function addSteamPuff(
	origin: Vector3,
	vel: Vector3,
	accel: Vector3,
	startSize: Vector3,
	endSize: Vector3,
	color: Color3,
	startTrans: number,
	duration: number,
	curlRadius: number?,
	curlSpeed: number?,
	alignToVel: boolean?
)
	local perf = AnimeVFX.IsPerformanceMode()
	local maxCap = if perf then 90 else MAX_STEAM_POOL
	if #activeSteamPuffs >= maxCap then
		return
	end
	local orb = acquireSteamSphere(color, startSize, 1)
	local rot = CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28)
	table.insert(activeSteamPuffs, {
		Part = orb,
		Start = os.clock(),
		Duration = math.max(0.12, duration),
		Origin = origin,
		Vel = vel,
		Accel = accel,
		StartSize = startSize,
		EndSize = endSize,
		StartTrans = startTrans,
		CurlPhase = math.random() * math.pi * 2,
		CurlSpeed = curlSpeed or (3.0 + math.random() * 2.8),
		CurlRadius = curlRadius or 0,
		AlignToVel = alignToVel == true,
		FixedRot = rot,
	})
end

local function spawnSteamCloudCluster(
	origin: Vector3,
	vel: Vector3,
	accel: Vector3,
	scale: number,
	duration: number,
	curlRadius: number,
	transBoost: number?,
	skipHalo: boolean?
)
	local perf = AnimeVFX.IsPerformanceMode()
	local tb = transBoost or 0
	local s0 = (0.36 + math.random() * 0.14) * scale
	local s1 = (1.55 + math.random() * 0.65) * scale

	-- Lóbulo central luminoso
	addSteamPuff(
		origin,
		vel,
		accel,
		Vector3.new(s0, s0 * 0.92, s0),
		Vector3.new(s1 * 1.12, s1 * 0.92, s1 * 1.12),
		STEAM_WHITE,
		math.clamp(0.30 + tb, 0.1, 0.94),
		duration,
		curlRadius,
		3.6 + math.random() * 2.0,
		false
	)

	-- Lóbulo secundário deslocado formando silhueta orgânica de nuvem
	local crownOffset = Vector3.new((math.random() - 0.5) * 0.55, 0.26 + math.random() * 0.25, (math.random() - 0.5) * 0.55) * scale
	local crownVel = vel + Vector3.new((math.random() - 0.5) * 1.6, 0.8 + math.random() * 1.1, (math.random() - 0.5) * 1.6)
	addSteamPuff(
		origin + crownOffset,
		crownVel,
		accel * 1.08,
		Vector3.new(s0 * 0.82, s0, s0 * 0.82),
		Vector3.new(s1 * 0.90, s1 * 1.16, s1 * 0.90),
		STEAM_ROSE,
		math.clamp(0.38 + tb, 0.1, 0.94),
		duration * 0.94,
		curlRadius * 1.15,
		4.2 + math.random() * 2.2,
		false
	)

	-- Véu externo suave para suavizar as bordas do vapor
	if not perf and not skipHalo then
		addSteamPuff(
			origin + Vector3.new(0, 0.12 * scale, 0),
			vel * 0.92,
			accel * 0.95,
			Vector3.new(s0 * 1.25, s0 * 1.15, s0 * 1.25),
			Vector3.new(s1 * 1.38, s1 * 1.25, s1 * 1.38),
			STEAM_MIST,
			math.clamp(0.62 + tb, 0.1, 0.95),
			duration * 1.06,
			curlRadius * 0.85,
			3.0,
			false
		)
	end
end

local function spawnSteamWisp(
	origin: Vector3,
	vel: Vector3,
	accel: Vector3,
	scale: number,
	duration: number,
	curlRadius: number,
	transBoost: number?
)
	addSteamPuff(
		origin,
		vel,
		accel,
		Vector3.new(0.22, 0.85, 0.22) * scale,
		Vector3.new(0.46, 2.55, 0.46) * scale,
		STEAM_WHITE,
		math.clamp(0.50 + (transBoost or 0), 0.1, 0.94),
		duration,
		curlRadius,
		5.4 + math.random() * 2.4,
		true
	)
end

local function spawnFloorMistRing(rootPos: Vector3, ringCount: number, radialSpeed: number, scale: number, duration: number)
	local groundBase = Vector3.new(rootPos.X, rootPos.Y - 2.15, rootPos.Z)
	for i = 1, ringCount do
		local ang = ((i - 1) / ringCount) * math.pi * 2 + (math.random() - 0.5) * 0.26
		local flatDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local pPos = groundBase + flatDir * (0.95 + math.random() * 0.55)
		local speed = radialSpeed * (0.82 + math.random() * 0.36)
		local vel = flatDir * speed + Vector3.new(0, 1.2 + math.random() * 1.6, 0)
		local accel = -flatDir * (speed * 1.35) + Vector3.new(0, 9.5 + math.random() * 5.0, 0)
		spawnSteamCloudCluster(pPos, vel, accel, scale * (0.85 + math.random() * 0.35), duration * (0.88 + math.random() * 0.24), 0.45)
	end
end

local function spawnGear2EruptionVFX(character: Model, root: BasePart)
	local pos = root.Position
	local floorPos = Vector3.new(pos.X, pos.Y - 2.25, pos.Z)
	local perf = AnimeVFX.IsPerformanceMode()

	AnimeVFX.FlashCharacterRim(character, Color3.fromRGB(255, 182, 206), 0.28)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(floorPos), 1.3, 15.5, 1.25, STEAM_WHITE, 0.34)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(pos) * CFrame.Angles(math.rad(78), 0, 0), 1.0, 10.8, 0.85, GEAR2_GLOW_RIM, 0.28)

	-- Domo rápido de vapor comprimido expandindo ao redor do corpo
	addSteamPuff(
		pos,
		Vector3.zero,
		Vector3.new(0, 1.2, 0),
		Vector3.new(1.8, 1.8, 1.8),
		Vector3.new(10.6, 9.2, 10.6),
		STEAM_ROSE,
		0.66,
		0.38,
		0,
		0,
		false
	)

	-- Onda radial densa no chão subindo em rolo nas bordas
	spawnFloorMistRing(pos, if perf then 8 else 16, 20.5, 1.35, 0.85)

	-- Plumas e nuvens de vapor fervendo subindo em coluna ao redor do Luffy
	local geyserCount = if perf then 5 else 10
	for i = 1, geyserCount do
		local ang = ((i - 1) / geyserCount) * math.pi * 2 + math.random() * 0.4
		local flatDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local origin = pos + flatDir * (0.8 + math.random() * 0.9) + Vector3.new(0, -0.6 + math.random() * 1.4, 0)
		spawnSteamCloudCluster(
			origin,
			flatDir * (2.6 + math.random() * 2.5) + Vector3.new(0, 7.5 + math.random() * 4.5, 0),
			Vector3.new(0, 7.5 + math.random() * 4.0, 0),
			1.08 + math.random() * 0.32,
			0.75 + math.random() * 0.24,
			0.85
		)
		spawnSteamWisp(
			origin + Vector3.new(0, 0.4, 0),
			flatDir * (1.8 + math.random() * 1.8) + Vector3.new(0, 11.5 + math.random() * 5.5, 0),
			Vector3.new(0, 6.0, 0),
			1.25 + math.random() * 0.35,
			0.54 + math.random() * 0.18,
			0.75
		)
	end
end

local function emitContinuousBodySteam(character: Model, state: Gear2State, root: BasePart, elapsed: number)
	local perf = AnimeVFX.IsPerformanceMode()
	local limbCount = #STEAM_BODY_LIMBS
	state.LimbIdx = (state.LimbIdx % limbCount) + 1
	local limbName = STEAM_BODY_LIMBS[state.LimbIdx]
	local limbInst = character:FindFirstChild(limbName)
	local limbPart = if limbInst and limbInst:IsA("BasePart") then limbInst else root

	-- Após o fim da animação de transformação, afina o vapor contínuo para fios/nuvens mais leves e limpos
	local thinBlend = math.clamp((elapsed - state.PoseDuration) / 0.35, 0, 1)
	local scaleMult = 0.78 - 0.36 * thinBlend
	local transBoost = 0.22 * thinBlend
	local skipHalo = thinBlend >= 0.5

	local spawnPos = limbPart.Position
		+ Vector3.new((math.random() - 0.5) * 0.58, (math.random() - 0.35) * 0.55, (math.random() - 0.5) * 0.58)

	local vel = root.AssemblyLinearVelocity
	local horizVel = Vector3.new(vel.X, 0, vel.Z)
	local speed = horizVel.Magnitude

	local baseVel = Vector3.new((math.random() - 0.5) * 1.6, 3.0 + math.random() * 2.4, (math.random() - 0.5) * 1.6)
		+ horizVel * 0.12
	local accel = Vector3.new(0, 5.2 + math.random() * 3.0, 0)
	if not skipHalo or state.LimbIdx % 2 == 1 then
		spawnSteamCloudCluster(
			spawnPos,
			baseVel,
			accel,
			scaleMult * (0.85 + math.random() * 0.28),
			0.48 + math.random() * 0.18,
			0.42,
			transBoost,
			skipHalo
		)
	end

	if state.LimbIdx % 2 == 0 or thinBlend > 0.35 or not perf then
		spawnSteamWisp(
			spawnPos + Vector3.new(0, 0.18, 0),
			baseVel + Vector3.new(0, 4.4 + math.random() * 2.2, 0),
			Vector3.new(0, 4.2, 0),
			(0.76 - 0.24 * thinBlend) + math.random() * 0.18,
			0.40 + math.random() * 0.14,
			0.40,
			transBoost * 0.45
		)
	end

	-- Rastro aerodinâmico contínuo mais fino ao correr em alta velocidade
	if speed > 18 then
		local trailBack = -(horizVel.Unit)
		local wakePos = root.Position
			+ trailBack * 0.9
			+ Vector3.new((math.random() - 0.5) * 0.95, (math.random() - 0.5) * 1.0, (math.random() - 0.5) * 0.95)
		local wakeVel = trailBack * (5.5 + math.min(12, speed * 0.22)) + Vector3.new(0, 2.0 + math.random() * 1.4, 0)
		spawnSteamWisp(wakePos, wakeVel * 1.25, Vector3.new(0, 2.2, 0), 0.62, 0.28, 0.18, 0.12)
	end
end

local function applyGear2SkinProgress(state: Gear2State, alpha: number, now: number)
	local a = math.clamp(alpha, 0, 1)
	local pulse = if a >= 0.95 then 0.5 + 0.5 * math.sin((now - state.StartedAt) * 5.2) else 0
	local flushTarget = GEAR2_FLUSH_SKIN:Lerp(Color3.fromRGB(255, 162, 172), pulse * 0.18)

	for _, rec in state.SkinParts do
		if rec.Part.Parent then
			rec.Part.Color = rec.OrigColor:Lerp(flushTarget, a)
			rec.Part.Reflectance = rec.OrigReflectance + (0.075 - rec.OrigReflectance) * a
		end
	end

	local bc = state.BodyColorsInst
	if bc and bc.Parent then
		if state.OrigHeadCol then
			bc.HeadColor3 = state.OrigHeadCol:Lerp(flushTarget, a)
		end
		if state.OrigTorsoCol then
			bc.TorsoColor3 = state.OrigTorsoCol:Lerp(flushTarget, a)
		end
		if state.OrigRArmCol then
			bc.RightArmColor3 = state.OrigRArmCol:Lerp(flushTarget, a)
		end
		if state.OrigLArmCol then
			bc.LeftArmColor3 = state.OrigLArmCol:Lerp(flushTarget, a)
		end
		if state.OrigRLegCol then
			bc.RightLegColor3 = state.OrigRLegCol:Lerp(flushTarget, a)
		end
		if state.OrigLLegCol then
			bc.LeftLegColor3 = state.OrigLLegCol:Lerp(flushTarget, a)
		end
	end

	local targetVertex = Vector3.new(1.06, 0.84, 0.86)
	for _, fm in state.FaceMeshes do
		if fm.Mesh.Parent then
			fm.Mesh.VertexColor = fm.OrigVertexColor:Lerp(targetVertex, a)
		end
	end

	if state.Light and state.Light.Parent then
		state.Light.Brightness = 2.0 * a + pulse * 0.35
	end
end

function LuffyVFX.StopGearSecondMode(character: Model)
	local state = activeGear2Modes[character]
	if not state then
		return
	end
	activeGear2Modes[character] = nil

	for _, rec in state.SkinParts do
		if rec.Part.Parent then
			rec.Part.Color = rec.OrigColor
			rec.Part.Reflectance = rec.OrigReflectance
		end
	end

	local bc = state.BodyColorsInst
	if bc and bc.Parent then
		if state.OrigHeadCol then
			bc.HeadColor3 = state.OrigHeadCol
		end
		if state.OrigTorsoCol then
			bc.TorsoColor3 = state.OrigTorsoCol
		end
		if state.OrigRArmCol then
			bc.RightArmColor3 = state.OrigRArmCol
		end
		if state.OrigLArmCol then
			bc.LeftArmColor3 = state.OrigLArmCol
		end
		if state.OrigRLegCol then
			bc.RightLegColor3 = state.OrigRLegCol
		end
		if state.OrigLLegCol then
			bc.LeftLegColor3 = state.OrigLLegCol
		end
	end

	for _, fm in state.FaceMeshes do
		if fm.Mesh.Parent then
			fm.Mesh.VertexColor = fm.OrigVertexColor
		end
	end

	if state.Light and state.Light.Parent then
		state.Light:Destroy()
	end
	if character.Parent then
		AnimeVFX.SetCharacterPersistentGlow(character, false)
	end
end

local function ensureSteamLoop()
	if steamConn then
		return
	end
	steamConn = RunService.RenderStepped:Connect(function()
		local now = os.clock()

		-- 1) Atualiza todas as nuvens/fios de vapor 3D no pool
		local idx = 1
		while idx <= #activeSteamPuffs do
			local puff = activeSteamPuffs[idx]
			local elapsed = now - puff.Start
			local p = elapsed / puff.Duration
			if p >= 1 or not puff.Part.Parent then
				releaseSteamSphere(puff.Part)
				local last = #activeSteamPuffs
				activeSteamPuffs[idx] = activeSteamPuffs[last]
				activeSteamPuffs[last] = nil
			else
				local easeOut = 1 - ((1 - p) ^ 2.6)
				local curlX = math.cos(puff.CurlPhase + elapsed * puff.CurlSpeed) * puff.CurlRadius * p
				local curlZ = math.sin(puff.CurlPhase + elapsed * puff.CurlSpeed) * puff.CurlRadius * p
				local pos = puff.Origin + puff.Vel * elapsed + puff.Accel * (0.5 * elapsed * elapsed) + Vector3.new(curlX, 0, curlZ)
				puff.Part.Size = puff.StartSize:Lerp(puff.EndSize, easeOut)

				if puff.AlignToVel then
					local instVel = puff.Vel + puff.Accel * elapsed
					puff.Part.CFrame = safeAlignedCF(pos, instVel)
				else
					puff.Part.CFrame = CFrame.new(pos) * puff.FixedRot
				end

				local fadeIn = math.clamp(p / 0.08, 0, 1)
				local fadeOutT = math.clamp((p - 0.14) / 0.86, 0, 1)
				local smoothOut = fadeOutT * fadeOutT * (3 - 2 * fadeOutT)
				local baseAlpha = puff.StartTrans + (1 - puff.StartTrans) * smoothOut
				puff.Part.Transparency = 1 - (1 - baseAlpha) * fadeIn

				idx += 1
			end
		end

		-- 2) Atualiza transformações Gear Second ativas e emissão contínua de vapor
		local perf = AnimeVFX.IsPerformanceMode()
		local emitStep = if perf then 0.085 else 0.044
		local toStop: { Model } = {}

		for char, state in activeGear2Modes do
			local elapsed = now - state.StartedAt
			local hum = char:FindFirstChildOfClass("Humanoid")
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if
				not char.Parent
				or not root
				or (hum ~= nil and hum.Health <= 0)
				or elapsed >= (state.Duration + 0.35)
				or (elapsed > 0.65 and char:GetAttribute("Awakened") ~= true)
			then
				table.insert(toStop, char)
				continue
			end

			if not state.Pump1Fired and elapsed >= 0.06 then
				state.Pump1Fired = true
				AnimeVFX.FlashCharacterRim(char, Color3.fromRGB(255, 130, 160), 0.18)
				spawnFloorMistRing(root.Position, if perf then 4 else 7, 10.5, 0.88, 0.56)
			end
			if not state.Pump2Fired and elapsed >= 0.27 then
				state.Pump2Fired = true
				AnimeVFX.FlashCharacterRim(char, Color3.fromRGB(255, 145, 175), 0.20)
				spawnFloorMistRing(root.Position, if perf then 5 else 8, 12.5, 0.96, 0.60)
			end
			if not state.ClimaxFired and elapsed >= state.ClimaxAt then
				state.ClimaxFired = true
				AnimeVFX.SetCharacterPersistentGlow(char, true, GEAR2_GLOW_FILL, 0.63, GEAR2_GLOW_RIM, 0.08, 4.8, 0.045)
				spawnGear2EruptionVFX(char, root)
			end

			local flushProgress = math.clamp((elapsed - 0.12) / math.max(0.18, state.ClimaxAt - 0.08), 0, 1)
			applyGear2SkinProgress(state, flushProgress, now)

			if now >= state.NextEmitAt then
				local stepSec = if elapsed >= state.PoseDuration
					then (if perf then 0.11 else 0.064)
					elseif elapsed < state.ClimaxAt then emitStep * 1.4
					else emitStep
				state.NextEmitAt = now + stepSec
				emitContinuousBodySteam(char, state, root, elapsed)
			end
		end

		for _, char in toStop do
			LuffyVFX.StopGearSecondMode(char)
		end

		if #activeSteamPuffs == 0 and next(activeGear2Modes) == nil and steamConn then
			steamConn:Disconnect()
			steamConn = nil
		end
	end)
end

function LuffyVFX.StartGearSecondMode(character: Model, duration: number, poseDuration: number?)
	LuffyVFX.StopGearSecondMode(character)

	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local lightHost = (character:FindFirstChild("UpperTorso") or root) :: BasePart

	local skinParts: { Gear2SkinPartRec } = {}
	for _, partName in R15_SKIN_PARTS do
		local p = character:FindFirstChild(partName)
		if p and p:IsA("BasePart") then
			table.insert(skinParts, {
				Part = p,
				OrigColor = p.Color,
				OrigReflectance = p.Reflectance,
			})
		end
	end

	local faceMeshes: { Gear2FaceMeshRec } = {}
	for _, desc in character:GetDescendants() do
		if desc:IsA("Accessory") then
			local isFaceAcc = desc.AccessoryType == Enum.AccessoryType.Face or desc:FindFirstChild("FaceAttachment", true) ~= nil
			if isFaceAcc then
				for _, child in desc:GetDescendants() do
					if child:IsA("SpecialMesh") then
						table.insert(faceMeshes, {
							Mesh = child,
							OrigVertexColor = child.VertexColor,
						})
					end
				end
			end
		end
	end

	local bc = character:FindFirstChildOfClass("BodyColors")
	local light = Instance.new("PointLight")
	light.Name = "GearSecondLight"
	light.Color = Color3.fromRGB(255, 130, 155)
	light.Range = 13
	light.Brightness = 0
	light.Parent = lightHost

	local poseDur = poseDuration or 0.92
	local climaxAt = math.max(0.24, poseDur * 0.52)

	activeGear2Modes[character] = {
		Character = character,
		StartedAt = os.clock(),
		Duration = math.max(1.0, duration),
		PoseDuration = poseDur,
		ClimaxAt = climaxAt,
		Pump1Fired = false,
		Pump2Fired = false,
		ClimaxFired = false,
		NextEmitAt = os.clock() + 0.04,
		LimbIdx = 0,
		BodyColorsInst = bc,
		OrigHeadCol = if bc then bc.HeadColor3 else nil,
		OrigTorsoCol = if bc then bc.TorsoColor3 else nil,
		OrigRArmCol = if bc then bc.RightArmColor3 else nil,
		OrigLArmCol = if bc then bc.LeftArmColor3 else nil,
		OrigRLegCol = if bc then bc.RightLegColor3 else nil,
		OrigLLegCol = if bc then bc.LeftLegColor3 else nil,
		SkinParts = skinParts,
		FaceMeshes = faceMeshes,
		Light = light,
	}

	AnimeVFX.SetCharacterPersistentGlow(character, true, GEAR2_GLOW_FILL, 0.78, GEAR2_GLOW_RIM, 0.16, 4.8, 0.04)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(root.Position - Vector3.new(0, 2.2, 0)), 0.7, 5.2, 0.45, STEAM_ROSE, 0.24)
	ensureSteamLoop()
end

local activeSoruRestores: { [Model]: () -> () } = {}

local function restoreSoruVisibility(character: Model)
	local fn = activeSoruRestores[character]
	if fn then
		activeSoruRestores[character] = nil
		fn()
	end
end

local function hideCharacterSoruTemporarily(character: Model): () -> ()
	restoreSoruVisibility(character)

	local savedPartT: { [BasePart]: number } = {}
	local savedDecalT: { [Decal]: number } = {}
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") then
			if desc.Transparency < 0.99 then
				savedPartT[desc] = desc.Transparency
				desc.Transparency = 1
			end
		elseif desc:IsA("Decal") or desc:IsA("Texture") then
			if (desc :: Decal).Transparency < 0.99 then
				savedDecalT[desc :: Decal] = (desc :: Decal).Transparency
				;(desc :: Decal).Transparency = 1
			end
		end
	end

	local outline = character:FindFirstChild("AnimeCelOutline")
	local outlineWasEnabled = false
	if outline and outline:IsA("Highlight") then
		outlineWasEnabled = outline.Enabled
		outline.Enabled = false
	end

	local restored = false
	local function restoreNow()
		if restored then
			return
		end
		restored = true
		if activeSoruRestores[character] == restoreNow then
			activeSoruRestores[character] = nil
		end
		for part, origT in savedPartT do
			if part.Parent then
				part.Transparency = origT
			end
		end
		for dec, origT in savedDecalT do
			if dec.Parent then
				dec.Transparency = origT
			end
		end
		if outline and outline:IsA("Highlight") and outline.Parent then
			outline.Enabled = outlineWasEnabled
		end
	end
	activeSoruRestores[character] = restoreNow
	return restoreNow
end

local function spawnSoruOriginStreaks(originPos: Vector3, aimDir: Vector3)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local folder = makeVFXFolder()
	local originCF = CFrame.lookAt(originPos, originPos + dir)
	local streakModel = Instance.new("Model")
	streakModel.Name = "Gear2SoruStreaks"
	streakModel.Parent = folder

	type SoruStreak = {
		Part: Part,
		BaseCF: CFrame,
		W: number,
		H: number,
		L: number,
		Drift: Vector3,
		BaseTrans: number,
	}
	local items: { SoruStreak } = {}
	local palette = {
		Color3.fromRGB(16, 12, 20),
		Color3.fromRGB(255, 118, 152),
		Color3.fromRGB(255, 248, 252),
	}

	for i = 1, 14 do
		local col = palette[((i - 1) % #palette) + 1]
		local isInk = col == palette[1]
		local st = Instance.new("Part")
		st.Color = col
		st.Material = if isInk then Enum.Material.SmoothPlastic else Enum.Material.Neon
		st.TopSurface = Enum.SurfaceType.Smooth
		st.BottomSurface = Enum.SurfaceType.Smooth
		st.Transparency = if isInk then 0.06 else 0.14
		st.Anchored = true
		st.CanCollide = false
		st.CanQuery = false
		st.CanTouch = false
		st.CastShadow = false

		local ox = (math.random() - 0.5) * 3.0
		local oy = (math.random() - 0.5) * 3.6
		local oz = (math.random() - 0.5) * 1.4
		local isVert = (i % 4 == 0)
		local w = 0.05 + math.random() * 0.04
		local h = if isVert then (3.2 + math.random() * 2.2) else (0.06 + math.random() * 0.05)
		local l = if isVert then (0.08 + math.random() * 0.06) else (3.8 + math.random() * 3.2)
		local tilt = CFrame.Angles(
			math.rad((math.random() - 0.5) * 14),
			math.rad((math.random() - 0.5) * 16),
			math.rad((math.random() - 0.5) * 10)
		)
		local baseCF = originCF * CFrame.new(ox, oy, oz) * tilt
		st.Size = Vector3.new(w, h, l)
		st.CFrame = baseCF
		st.Parent = streakModel

		table.insert(items, {
			Part = st,
			BaseCF = baseCF,
			W = w,
			H = h,
			L = l,
			Drift = dir * (2.5 + math.random() * 3.0) + Vector3.new(0, (math.random() - 0.4) * 1.2, 0),
			BaseTrans = st.Transparency,
		})
	end

	AnimeVFX.SpawnShockwaveRing(CFrame.new(originPos - Vector3.new(0, 2.2, 0)), 0.7, 5.2, 0.45, Color3.fromRGB(22, 16, 26), 0.24)
	spawnFloorMistRing(originPos, 5, 11.5, 0.52, 0.36)

	local life = 0.34
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local p = math.clamp((os.clock() - t0) / life, 0, 1)
		if p >= 1 then
			conn:Disconnect()
			if streakModel.Parent then
				streakModel:Destroy()
			end
			return
		end
		local stretch = if p < 0.25 then (0.85 + p * 1.5) else (1.22 - (p - 0.25) * 0.55)
		local thin = math.max(0.15, 1 - p * 0.82)
		local fade = p ^ 1.35
		for _, it in items do
			it.Part.Size = Vector3.new(it.W * thin, it.H * thin, it.L * stretch)
			it.Part.CFrame = it.BaseCF + it.Drift * (p * 0.35)
			it.Part.Transparency = math.clamp(it.BaseTrans + fade * (1 - it.BaseTrans), 0, 1)
		end
	end)
end

-- Teleporte Soru (Dash Q do Luffy em Gear Second, semelhante ao Shunpo do Ichigo)
function LuffyVFX.SpawnSoruBlink(character: Model, fromPos: Vector3, toPos: Vector3, aimDir: Vector3, vanishDuration: number)
	local restoreNow = hideCharacterSoruTemporarily(character)
	spawnSoruOriginStreaks(fromPos, aimDir)

	task.delay(math.max(0.04, vanishDuration), function()
		if activeSoruRestores[character] == restoreNow then
			restoreNow()
		end
		local arrRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local arrPos = if arrRoot and arrRoot.Parent then arrRoot.Position else toPos
		local jetPink = Color3.fromRGB(255, 132, 166)
		AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(arrPos, arrPos + aimDir) * CFrame.Angles(math.rad(90), 0, 0), 0.9, 5.8, 0.5, jetPink, 0.18)
		spawnJetStreaksBurst(arrPos - aimDir * 1.8, aimDir, 10.5, 6, 1.3, 0.18, false)
	end)
end

-- Teleporte acima do inimigo para o Gomu Gomu no Yari (fica pairando no ar antes de esticar as pernas)
function LuffyVFX.SpawnGomuYariTele(
	character: Model,
	fromPos: Vector3,
	toPos: Vector3,
	aimDir: Vector3,
	hangTime: number
)
	LuffyVFX.SpawnSoruBlink(character, fromPos, toPos, aimDir, math.min(0.09, hangTime * 0.68))
end

-- Cratera e onda de impacto do Gomu Gomu no Yari ao atingir o inimigo/solo
function LuffyVFX.SpawnGomuYariImpact(character: Model, impactPos: Vector3, floorPos: Vector3, aimDir: Vector3)
	local jetPink = Color3.fromRGB(255, 124, 158)
	local jetWhite = Color3.fromRGB(255, 248, 252)

	AnimeVFX.FlashCharacterRim(character, jetWhite, 0.24)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(floorPos + Vector3.new(0, 0.15, 0)), 1.4, 15.0, 1.2, jetPink, 0.34)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(impactPos) * CFrame.Angles(math.rad(68), math.random() * math.pi, 0), 1.1, 10.5, 0.85, jetWhite, 0.26)
	AnimeVFX.SpawnCelBurst(impactPos, 2.0, 13.0, jetWhite, jetPink, 0.30, 14)
	AnimeVFX.SpawnGroundCrater(floorPos, 6.2, 10)
	AnimeVFX.SpawnGroundCrack(floorPos, aimDir, 12.0, jetPink)
	spawnFloorMistRing(floorPos + Vector3.new(0, 2.2, 0), 10, 16.0, 0.95, 0.62)
end

-- Estica as duas pernas juntas lá de cima até o solo no estilo Gear Second contra o Blueno (Gomu Gomu no Yari)
function LuffyVFX.SpawnGomuYariStrike(
	character: Model,
	originPos: Vector3,
	impactPos: Vector3,
	floorPos: Vector3,
	aimDir: Vector3,
	duration: number
)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local legR = measureLegParts(character, "Right")
	local legL = measureLegParts(character, "Left")

	local container = Instance.new("Folder")
	container.Name = "GomuYariLegsVFX"
	container.Parent = makeVFXFolder()

	nextHideToken += 1
	local myToken = nextHideToken
	local hiddenParts: { BasePart } = {}
	hideLimbForToken(legR.LowerLeg, myToken, hiddenParts)
	hideLimbForToken(legR.Foot, myToken, hiddenParts)
	hideLimbForToken(legL.LowerLeg, myToken, hiddenParts)
	hideLimbForToken(legL.Foot, myToken, hiddenParts)

	local shaftR = makeChildPart(container, "YariShaftR", Vector3.new(legR.Width, 1.0, legR.Depth), legR.Color, legR.Material, 0, Enum.PartType.Block)
	local shaftL = makeChildPart(container, "YariShaftL", Vector3.new(legL.Width, 1.0, legL.Depth), legL.Color, legL.Material, 0, Enum.PartType.Block)
	local footR = createClonedFootPart(legR.Foot, legR.Width, legR.Depth, legR.Color, legR.Material, container, "YariFootR")
	local footL = createClonedFootPart(legL.Foot, legL.Width, legL.Depth, legL.Color, legL.Material, container, "YariFootL")

	local flatAim = Vector3.new(aimDir.X, 0, aimDir.Z)
	local fwdDir = if flatAim.Magnitude > 0.05 then flatAim.Unit else root.CFrame.LookVector
	local footOffsetR = math.max(0.24, footR.Size.Y * 0.5)
	local footOffsetL = math.max(0.24, footL.Size.Y * 0.5)
	local sideSpread = math.max((legR.Width + legL.Width) * 0.28, 0.18)

	local function alignLegAndFoot(
		shaft: Part,
		foot: BasePart,
		legInfo: LegParts,
		topPos: Vector3,
		botPos: Vector3,
		fwdUnit: Vector3
	)
		local seg = botPos - topPos
		local len = math.max(0.35, seg.Magnitude)
		local upAxis = if len > 0.05 then (-seg.Unit) else Vector3.yAxis
		local rightAxis = upAxis:Cross(-fwdUnit)
		if rightAxis.Magnitude < 0.01 then
			rightAxis = Vector3.xAxis
		else
			rightAxis = rightAxis.Unit
		end
		local backAxis = rightAxis:Cross(upAxis).Unit
		local rot = CFrame.fromMatrix(Vector3.zero, rightAxis, upAxis, backAxis)

		shaft.Size = Vector3.new(legInfo.Width, len, legInfo.Depth)
		shaft.CFrame = rot + ((topPos + botPos) * 0.5)
		foot.CFrame = (rot * CFrame.Angles(math.rad(-10), 0, 0)) + botPos
	end

	local startClock = os.clock()
	local totalDur = math.max(0.14, duration)
	local impactFired = false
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
		local p = math.clamp(elapsed / totalDur, 0, 1)
		if p >= 1 or not character.Parent or not root.Parent or isCharacterInterrupted(character) then
			cleanup()
			return
		end

		local extU: number
		if p < 0.18 then
			extU = math.clamp(p / 0.18, 0.08, 1) ^ 0.62
		elseif p < 0.54 then
			extU = 1
		else
			extU = math.max(0, 1 - (p - 0.54) / 0.46) ^ 1.5
		end

		local lookHoriz = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		local curFwd = if lookHoriz.Magnitude > 0.05 then lookHoriz.Unit else fwdDir
		local curRight = Vector3.new(-curFwd.Z, 0, curFwd.X)

		local topR = if legR.UpperLeg and legR.UpperLeg.Parent
			then legR.UpperLeg.CFrame:PointToWorldSpace(Vector3.new(0, -legR.UpperLeg.Size.Y * 0.42, 0))
			else (root.Position + curRight * 0.46 + Vector3.new(0, -1.35, 0))
		local topL = if legL.UpperLeg and legL.UpperLeg.Parent
			then legL.UpperLeg.CFrame:PointToWorldSpace(Vector3.new(0, -legL.UpperLeg.Size.Y * 0.42, 0))
			else (root.Position - curRight * 0.46 + Vector3.new(0, -1.35, 0))

		local jitterY = if p >= 0.18 and p < 0.54 then math.sin(elapsed * 95) * 0.06 else 0
		local targetBotR = floorPos + curRight * sideSpread + Vector3.new(0, footOffsetR + jitterY, 0)
		local targetBotL = floorPos - curRight * sideSpread + Vector3.new(0, footOffsetL + jitterY, 0)

		local botR = topR:Lerp(targetBotR, extU)
		local botL = topL:Lerp(targetBotL, extU)

		alignLegAndFoot(shaftR, footR, legR, topR, botR, curFwd)
		alignLegAndFoot(shaftL, footL, legL, topL, botL, curFwd)

		if not impactFired and p >= 0.18 then
			impactFired = true
			local topMid = (topR + topL) * 0.5
			local fullDrop = math.max(8.0, (topMid - floorPos).Magnitude)
			spawnJetStreaksBurst(
				Vector3.new(originPos.X, topMid.Y, originPos.Z),
				-Vector3.yAxis,
				math.max(10.0, fullDrop * 0.92),
				14,
				1.35,
				math.max(0.18, totalDur * 0.85),
				true
			)
			AnimeVFX.SpawnShockwaveRing(
				CFrame.lookAt(topMid, topMid - Vector3.yAxis) * CFrame.Angles(math.rad(90), 0, 0),
				1.0,
				7.6,
				0.75,
				Color3.fromRGB(255, 128, 162),
				0.20
			)
			LuffyVFX.SpawnGomuYariImpact(character, impactPos, floorPos, curFwd)
		end
	end)
end

-- Fumaça de atrito nos pés ao ser empurrado para trás defendendo um golpe pesado (Jet Pistol)
function LuffyVFX.SpawnBlockSkidSmoke(target: Model, pushDir: Vector3?)
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local rawFlat = if pushDir then Vector3.new(pushDir.X, 0, pushDir.Z) else -root.CFrame.LookVector
	local pushFlat = if rawFlat.Magnitude > 0.05 then rawFlat.Unit else -root.CFrame.LookVector

	local initFloor = Vector3.new(root.Position.X, root.Position.Y - 2.3, root.Position.Z)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(initFloor), 0.7, 5.2, 0.45, Color3.fromRGB(235, 238, 246), 0.22)

	task.spawn(function()
		local perf = AnimeVFX.IsPerformanceMode()
		local steps = if perf then 3 else 5
		for i = 1, steps do
			if not target.Parent or not root.Parent then
				break
			end
			local lFoot = target:FindFirstChild("LeftFoot") :: BasePart?
			local rFoot = target:FindFirstChild("RightFoot") :: BasePart?
			local points: { Vector3 }
			if lFoot and rFoot then
				points = { lFoot.Position, rFoot.Position }
			else
				local right = root.CFrame.RightVector
				local baseF = root.Position - Vector3.new(0, 2.45, 0)
				points = { baseF - right * 0.55, baseF + right * 0.55 }
			end

			for _, fp in points do
				local skidPos = fp - pushFlat * 0.3 + Vector3.new(0, 0.15, 0)
				local skidVel = -pushFlat * (4.2 + math.random() * 2.6)
					+ Vector3.new((math.random() - 0.5) * 3.0, 2.2 + math.random() * 1.8, (math.random() - 0.5) * 3.0)
				spawnSteamCloudCluster(skidPos, skidVel, Vector3.new(0, 4.5, 0), 0.58 + math.random() * 0.14, 0.38 + math.random() * 0.12, 0.35, 0.06, true)
				if not perf then
					spawnSteamWisp(skidPos, skidVel * 1.15, Vector3.new(0, 3.0, 0), 0.55, 0.26, 0.2, 0.10)
				end
			end
			ensureSteamLoop()

			if i < steps then
				task.wait(0.052)
			end
		end
	end)
end

return LuffyVFX
