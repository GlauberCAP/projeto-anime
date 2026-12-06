--!strict

-- VFX próprios do Naruto Clássico (fumaça de clones Kage Bunshin, Rasengan espiral azul e Manto da Kyuubi) - 100% em pool/geometria 3D.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GrabPaths = require(Shared:WaitForChild("GrabPaths"))
local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))
local CombatSFX = require(script.Parent:WaitForChild("CombatSFX"))

local NarutoVFX = {}

local CHAKRA_CORE = Color3.fromRGB(220, 248, 255)
local CHAKRA_BLUE = Color3.fromRGB(55, 185, 255)
local FOX_ORANGE = Color3.fromRGB(255, 138, 35)
local KYUUBI_RED = Color3.fromRGB(235, 32, 38)
local KYUUBI_CORE = Color3.fromRGB(255, 145, 70)
local KYUUBI_ORANGE = Color3.fromRGB(255, 68, 22)
local KURAMA_SLIT_DARK = Color3.fromRGB(14, 12, 18)
local SMOKE_WHITE = Color3.fromRGB(236, 240, 248)
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

local function scaleNarutoCount(rawCount: number): number
	if AnimeVFX.IsPerformanceMode() then
		return math.max(1, math.round(rawCount * 0.6))
	end
	return rawCount
end

local function makeRasenganAtt(parent: BasePart, localPos: Vector3, tangentDir: Vector3, normalDir: Vector3): Attachment
	local att = Instance.new("Attachment")
	local t = if tangentDir.Magnitude > 1e-4 then tangentDir.Unit else Vector3.xAxis
	local n = if normalDir.Magnitude > 1e-4 then normalDir.Unit else Vector3.yAxis
	local zAxis = t:Cross(n)
	if zAxis.Magnitude < 1e-4 then
		zAxis = Vector3.zAxis
	else
		zAxis = zAxis.Unit
	end
	local orthoN = zAxis:Cross(t).Unit
	att.CFrame = CFrame.fromMatrix(localPos, t, orthoN, zAxis)
	att.Parent = parent
	return att
end

local function spawnRasenganBeamRing(
	centerCF: CFrame,
	startR: number,
	endR: number,
	startW: number,
	endW: number,
	coreCol: Color3,
	edgeCol: Color3,
	startTrans: number,
	duration: number,
	spinSpeedRad: number?,
	slideDelta: Vector3?
)
	local host = Instance.new("Part")
	host.Name = "NarutoSmoothVortexRing"
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	host.Transparency = 1
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.CFrame = centerCF
	host.Parent = Workspace:FindFirstChild("AnimeVFXFolder") or Workspace

	local aTop = makeRasenganAtt(host, Vector3.new(0, startR, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, -1))
	local aBot = makeRasenganAtt(host, Vector3.new(0, -startR, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1))
	local segs = if AnimeVFX.IsPerformanceMode() then 16 else 22
	local colSeq = ColorSequence.new(coreCol, edgeCol)
	local beams: { Beam } = {}
	for i, pair in { { aTop, aBot }, { aBot, aTop } } do
		local b = Instance.new("Beam")
		b.Name = "VortexRingHalf_" .. tostring(i)
		b.Attachment0 = pair[1]
		b.Attachment1 = pair[2]
		b.Color = colSeq
		b.Transparency = NumberSequence.new(startTrans)
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = 4.0
		b.Width0 = startW
		b.Width1 = startW
		b.CurveSize0 = startR * 1.32
		b.CurveSize1 = startR * 1.32
		b.Segments = segs
		b.FaceCamera = false
		b.ZOffset = 0.20
		b.Parent = host
		table.insert(beams, b)
	end

	local spinRate = spinSpeedRad or 0
	local dur = math.max(0.06, duration)
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - t0
		local p = math.clamp(elapsed / dur, 0, 1)
		if p >= 1 or not host.Parent then
			conn:Disconnect()
			if host.Parent then
				host:Destroy()
			end
			return
		end
		local ease = 1 - ((1 - p) ^ 3.5)
		local r = math.max(0.05, startR + (endR - startR) * ease)
		local w = math.max(0.02, startW + (endW - startW) * ease)
		local trans = startTrans + (1 - startTrans) * (p ^ 1.25)
		aTop.Position = Vector3.new(0, r, 0)
		aBot.Position = Vector3.new(0, -r, 0)
		local nextCF = centerCF
		if spinRate ~= 0 then
			nextCF = nextCF * CFrame.Angles(0, 0, spinRate * elapsed)
		end
		if slideDelta then
			nextCF = nextCF + slideDelta * ease
		end
		host.CFrame = nextCF
		for _, b in beams do
			b.CurveSize0 = r * 1.32
			b.CurveSize1 = r * 1.32
			b.Width0 = w
			b.Width1 = w
			b.Transparency = NumberSequence.new(trans)
		end
	end)
end

local function attachRasenganWindRibbons(orbPart: Part, radius: number, coreCol: Color3, mainCol: Color3): { { A0: Attachment, A1: Attachment, Tilt: CFrame, Speed: number } }
	local loops: { { A0: Attachment, A1: Attachment, Tilt: CFrame, Speed: number } } = {}
	local segs = if AnimeVFX.IsPerformanceMode() then 14 else 20
	local tilts = {
		{ Tilt = CFrame.Angles(math.rad(28), 0, math.rad(18)), Speed = 24, RMult = 1.04 },
		{ Tilt = CFrame.Angles(math.rad(-32), math.rad(65), math.rad(-22)), Speed = -28, RMult = 1.14 },
	}
	for idx, cfg in tilts do
		local r = radius * cfg.RMult
		local p0 = cfg.Tilt:PointToWorldSpace(Vector3.new(0, r, 0))
		local t0 = cfg.Tilt:VectorToWorldSpace(Vector3.new(1, 0, 0))
		local n0 = cfg.Tilt:VectorToWorldSpace(Vector3.new(0, 0, -1))
		local p1 = cfg.Tilt:PointToWorldSpace(Vector3.new(0, -r, 0))
		local t1 = cfg.Tilt:VectorToWorldSpace(Vector3.new(-1, 0, 0))
		local a0 = makeRasenganAtt(orbPart, p0, t0, n0)
		local a1 = makeRasenganAtt(orbPart, p1, t1, n0)
		for side = 1, 2 do
			local b = Instance.new("Beam")
			b.Name = "RasenganWindRibbon_" .. tostring(idx) .. "_" .. tostring(side)
			b.Attachment0 = if side == 1 then a0 else a1
			b.Attachment1 = if side == 1 then a1 else a0
			b.Color = ColorSequence.new(coreCol, mainCol)
			b.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.55),
				NumberSequenceKeypoint.new(0.5, 0.14),
				NumberSequenceKeypoint.new(1.0, 0.55),
			})
			b.LightEmission = 1
			b.LightInfluence = 0
			b.Brightness = 3.8
			b.Width0 = 0.14
			b.Width1 = 0.14
			b.CurveSize0 = r * 1.32
			b.CurveSize1 = r * 1.32
			b.Segments = segs
			b.FaceCamera = true
			b.Parent = orbPart
		end
		table.insert(loops, { A0 = a0, A1 = a1, Tilt = cfg.Tilt, Speed = cfg.Speed })
	end
	return loops
end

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

local function easeOutCubic(t: number): number
	local inv = 1 - math.clamp(t, 0, 1)
	return 1 - inv * inv * inv
end

local function easeInOutCubic(t: number): number
	local c = math.clamp(t, 0, 1)
	if c < 0.5 then
		return 4 * c * c * c
	end
	return 1 - ((-2 * c + 2) ^ 3) / 2
end

local function easeOutQuint(t: number): number
	local inv = 1 - math.clamp(t, 0, 1)
	return 1 - inv * inv * inv * inv * inv
end

local function makeCloakPart(
	name: string,
	size: Vector3,
	color: Color3,
	transparency: number,
	material: Enum.Material,
	shape: Enum.PartType?,
	useWedge: boolean?
): BasePart
	local p: BasePart
	if useWedge then
		p = Instance.new("WedgePart")
	else
		local norm = Instance.new("Part")
		if shape then
			norm.Shape = shape
		end
		p = norm
	end
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	return p
end

local function weldCloakPart(parentPart: BasePart, part: BasePart, localCF: CFrame, rigParent: Instance)
	part.CFrame = parentPart.CFrame * localCF
	part.Parent = rigParent
	local wc = Instance.new("WeldConstraint")
	wc.Part0 = parentPart
	wc.Part1 = part
	wc.Parent = part
end

type ShroudShellEntry = {
	Inner: BasePart,
	Outer: BasePart,
	BaseInnerSize: Vector3,
	BaseOuterSize: Vector3,
	DelayFrac: number,
}

type BlisterEntry = {
	Part: BasePart,
	BaseSize: Vector3,
	Phase: number,
}

type TailSegEntry = {
	Inner: Part,
	Outer: Part,
	Radius: number,
}

type KuramaCloakState = {
	Character: Model,
	RigModel: Model,
	Root: BasePart,
	LowerTorso: BasePart,
	UpperTorso: BasePart,
	StartedAt: number,
	Duration: number,
	PoseDuration: number,
	RoarFired: boolean,
	ClimaxAt: number,
	NextBubbleAt: number,
	NextRoarRingAt: number,
	NextRunTrailAt: number,
	Shells: { ShroudShellEntry },
	Blisters: { BlisterEntry },
	TailSegs: { TailSegEntry },
	FaceParts: { { Part: BasePart, BaseTrans: number } },
	EarParts: { { Part: BasePart, BaseTrans: number } },
	ClawParts: { { Part: BasePart, BaseTrans: number } },
	Light: PointLight?,
}

local activeKuramaCloaks: { [Model]: KuramaCloakState } = {}
local kuramaLoopConn: RBXScriptConnection? = nil

local function buildKuramaCloakRig(character: Model): KuramaCloakState?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local upperTorso = character:FindFirstChild("UpperTorso") :: BasePart?
	local lowerTorso = (character:FindFirstChild("LowerTorso") or upperTorso or root) :: BasePart?
	if not root or not upperTorso or not lowerTorso then
		return nil
	end

	local rigModel = Instance.new("Model")
	rigModel.Name = "NarutoKuramaCloakRig"
	rigModel.Parent = makeVFXFolder()

	local shells: { ShroudShellEntry } = {}
	local blisters: { BlisterEntry } = {}
	local earParts: { { Part: BasePart, BaseTrans: number } } = {}
	local faceParts: { { Part: BasePart, BaseTrans: number } } = {}
	local clawParts: { { Part: BasePart, BaseTrans: number } } = {}

	local r15Parts = {
		"Head",
		"UpperTorso",
		"LowerTorso",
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

	for idx, limbName in r15Parts do
		local limb = character:FindFirstChild(limbName)
		if limb and limb:IsA("BasePart") then
			local sz = limb.Size
			local isHead = (limbName == "Head")
			local shape = if isHead then Enum.PartType.Ball else Enum.PartType.Block
			local inPad = if isHead then Vector3.new(0.28, 0.24, 0.28) else Vector3.new(0.22, 0.16, 0.22)
			local outPad = if isHead then Vector3.new(0.50, 0.44, 0.50) else Vector3.new(0.42, 0.34, 0.42)
			local innerSize = sz + inPad
			local outerSize = sz + outPad
			local inner = makeCloakPart("CloakInner_" .. limbName, innerSize, KYUUBI_ORANGE, 1, Enum.Material.Neon, shape, false)
			local outer = makeCloakPart("CloakOuter_" .. limbName, outerSize, KYUUBI_RED, 1, Enum.Material.Neon, shape, false)
			weldCloakPart(limb, inner, CFrame.identity, rigModel)
			weldCloakPart(limb, outer, CFrame.identity, rigModel)
			local delayFrac = if limbName == "UpperTorso" or limbName == "LowerTorso"
				then 0.0
				elseif limbName:find("Upper") then 0.09
				elseif limbName:find("Lower") then 0.16
				else 0.22
			table.insert(shells, {
				Inner = inner,
				Outer = outer,
				BaseInnerSize = innerSize,
				BaseOuterSize = outerSize,
				DelayFrac = delayFrac,
			})

			-- Bolhas pulsantes na superfície do manto (textura líquida fervente)
			if limbName == "UpperTorso" or limbName == "RightUpperArm" or limbName == "LeftUpperArm" or limbName == "LowerTorso" then
				local bCount = if limbName == "UpperTorso" then 3 else 2
				for b = 1, bCount do
					local rad = 0.28 + (b % 2) * 0.12
					local bSize = Vector3.new(rad, rad * 1.15, rad)
					local blister = makeCloakPart("ChakraBlister", bSize, if b % 2 == 0 then KYUUBI_CORE else KYUUBI_RED, 1, Enum.Material.Neon, Enum.PartType.Ball, false)
					local ox = ((b % 3) - 1) * (sz.X * 0.32)
					local oy = ((b % 2) - 0.5) * (sz.Y * 0.35)
					local oz = if idx % 2 == 0 then sz.Z * 0.48 else -sz.Z * 0.48
					weldCloakPart(limb, blister, CFrame.new(ox, oy, oz), rigModel)
					table.insert(blisters, {
						Part = blister,
						BaseSize = bSize,
						Phase = idx * 1.1 + b * 1.7,
					})
				end
			end
		end
	end

	-- Cabeça: 2 Orelhas Pontudas de Raposa + Olhos Carmesim Fenda Vertical + Presas + Bigodes Selvagens
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local hs = head.Size
		for _, sideSign in { -1, 1 } do
			local earTilt = CFrame.Angles(math.rad(-12), math.rad(sideSign * -12), math.rad(-sideSign * 18))
			local earCF = CFrame.new(sideSign * hs.X * 0.34, hs.Y * 0.62, hs.Z * 0.04) * earTilt
			local outerEar = makeCloakPart(
				"FoxEarOuter",
				Vector3.new(0.42 * hs.X, 0.94 * hs.Y, 0.44 * hs.Z),
				KYUUBI_RED,
				1,
				Enum.Material.Neon,
				nil,
				true
			)
			local innerEar = makeCloakPart(
				"FoxEarInner",
				Vector3.new(0.24 * hs.X, 0.68 * hs.Y, 0.26 * hs.Z),
				KYUUBI_CORE,
				1,
				Enum.Material.Neon,
				nil,
				true
			)
			local earDirCF = if sideSign > 0 then earCF else (earCF * CFrame.Angles(0, math.rad(180), 0))
			weldCloakPart(head, outerEar, earDirCF, rigModel)
			weldCloakPart(head, innerEar, earDirCF * CFrame.new(0, -0.04, -0.05), rigModel)
			table.insert(earParts, { Part = outerEar, BaseTrans = 0.24 })
			table.insert(earParts, { Part = innerEar, BaseTrans = 0.14 })

			-- Olhos vermelho-carmesim + pupila vertical em fenda + sobrancelha feroz
			local zFront = -hs.Z * 0.515
			local eyeX = sideSign * hs.X * 0.19
			local eyeY = hs.Y * 0.08
			local eyeAngle = CFrame.Angles(0, 0, math.rad(-sideSign * 16))
			local eyeGlow = makeCloakPart("KuramaEye", Vector3.new(0.20 * hs.X, 0.12 * hs.Y, 0.04), Color3.fromRGB(255, 22, 34), 1, Enum.Material.Neon, Enum.PartType.Block, false)
			local slit = makeCloakPart("KuramaSlit", Vector3.new(0.042 * hs.X, 0.135 * hs.Y, 0.048), KURAMA_SLIT_DARK, 1, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
			local brow = makeCloakPart("KuramaBrow", Vector3.new(0.24 * hs.X, 0.048 * hs.Y, 0.05), KURAMA_SLIT_DARK, 1, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
			weldCloakPart(head, eyeGlow, CFrame.new(eyeX, eyeY, zFront) * eyeAngle, rigModel)
			weldCloakPart(head, slit, CFrame.new(eyeX, eyeY, zFront - 0.008) * eyeAngle, rigModel)
			weldCloakPart(head, brow, CFrame.new(eyeX, eyeY + hs.Y * 0.085, zFront - 0.01) * CFrame.Angles(0, 0, math.rad(-sideSign * 22)), rigModel)
			table.insert(faceParts, { Part = eyeGlow, BaseTrans = 0.02 })
			table.insert(faceParts, { Part = slit, BaseTrans = 0.0 })
			table.insert(faceParts, { Part = brow, BaseTrans = 0.05 })

			-- Canino / Presa alongada + linha de rosnado feroz
			local fang = makeCloakPart("KuramaFang", Vector3.new(0.065 * hs.X, 0.14 * hs.Y, 0.055), Color3.fromRGB(248, 245, 240), 1, Enum.Material.SmoothPlastic, nil, true)
			weldCloakPart(head, fang, CFrame.new(sideSign * hs.X * 0.13, -hs.Y * 0.25, zFront - 0.012) * CFrame.Angles(math.rad(180), 0, 0), rigModel)
			table.insert(faceParts, { Part = fang, BaseTrans = 0.02 })

			-- 3 bigodes grossos e selvagens em cada bochecha
			for w = 1, 3 do
				local wY = -hs.Y * (0.04 + (w - 1) * 0.075)
				local wRot = CFrame.Angles(0, math.rad(-sideSign * 14), math.rad(sideSign * ((w - 2) * 11 - 4)))
				local whisker = makeCloakPart(
					"KuramaWhisker",
					Vector3.new(0.27 * hs.X, 0.052 * hs.Y, 0.045),
					KURAMA_SLIT_DARK,
					1,
					Enum.Material.SmoothPlastic,
					Enum.PartType.Block,
					false
				)
				weldCloakPart(head, whisker, CFrame.new(sideSign * hs.X * 0.33, wY, zFront - 0.004) * wRot, rigModel)
				table.insert(faceParts, { Part = whisker, BaseTrans = 0.04 })
			end
		end

		local snarlMouth = makeCloakPart("KuramaSnarl", Vector3.new(0.32 * hs.X, 0.048 * hs.Y, 0.046), KURAMA_SLIT_DARK, 1, Enum.Material.SmoothPlastic, Enum.PartType.Block, false)
		weldCloakPart(head, snarlMouth, CFrame.new(0, -hs.Y * 0.20, -hs.Z * 0.515), rigModel)
		table.insert(faceParts, { Part = snarlMouth, BaseTrans = 0.06 })
	end

	-- Mãos: Unhas alongadas em garras envoltas por energia vermelha nas pontas dos dedos
	for _, handName in { "RightHand", "LeftHand" } do
		local hand = (character:FindFirstChild(handName) or character:FindFirstChild(if handName == "RightHand" then "RightLowerArm" else "LeftLowerArm"))
		if hand and hand:IsA("BasePart") then
			local hSz = hand.Size
			for f = 1, 4 do
				local offsetX = ((f - 2.5) / 1.5) * (hSz.X * 0.40)
				local nailCore = makeCloakPart("ClawNailCore", Vector3.new(0.065, 0.52, 0.065), KYUUBI_CORE, 1, Enum.Material.Neon, Enum.PartType.Block, false)
				local nailAura = makeCloakPart("ClawNailAura", Vector3.new(0.13, 0.70, 0.13), KYUUBI_RED, 1, Enum.Material.Neon, Enum.PartType.Block, false)
				local clawCF = CFrame.new(offsetX, -hSz.Y * 0.52 - 0.18, -hSz.Z * 0.18) * CFrame.Angles(math.rad(-22), 0, math.rad(offsetX * 14))
				weldCloakPart(hand, nailCore, clawCF, rigModel)
				weldCloakPart(hand, nailAura, clawCF * CFrame.new(0, -0.05, 0), rigModel)
				table.insert(clawParts, { Part = nailCore, BaseTrans = 0.08 })
				table.insert(clawParts, { Part = nailAura, BaseTrans = 0.34 })
			end
		end
	end

	-- 1 Cauda longa, grossa e ondulante de chakra vermelho atrás das costas (9 segmentos articulados)
	local tailSegs: { TailSegEntry } = {}
	local radii = { 0.62, 0.84, 1.02, 1.14, 1.18, 1.10, 0.94, 0.74, 0.50 }
	for sIdx, rad in radii do
		local tInner = makeCloakPart("TailInner_" .. tostring(sIdx), Vector3.new(rad * 1.12, rad * 1.12, rad * 1.45), KYUUBI_ORANGE, 1, Enum.Material.Neon, Enum.PartType.Ball, false)
		local tOuter = makeCloakPart("TailOuter_" .. tostring(sIdx), Vector3.new(rad * 1.48, rad * 1.48, rad * 1.85), KYUUBI_RED, 1, Enum.Material.Neon, Enum.PartType.Ball, false)
		tInner.Anchored = true
		tOuter.Anchored = true
		tInner.Parent = rigModel
		tOuter.Parent = rigModel
		table.insert(tailSegs, {
			Inner = tInner :: Part,
			Outer = tOuter :: Part,
			Radius = rad,
		})
	end

	local light = Instance.new("PointLight")
	light.Name = "KuramaCloakLight"
	light.Color = KYUUBI_RED
	light.Range = 22
	light.Brightness = 0
	light.Parent = upperTorso

	return {
		Character = character,
		RigModel = rigModel,
		Root = root,
		LowerTorso = lowerTorso,
		UpperTorso = upperTorso,
		StartedAt = os.clock(),
		Duration = 90,
		PoseDuration = 1.05,
		RoarFired = false,
		ClimaxAt = 0.52,
		NextBubbleAt = os.clock() + 0.03,
		NextRoarRingAt = os.clock() + 0.54,
		NextRunTrailAt = os.clock(),
		Shells = shells,
		Blisters = blisters,
		TailSegs = tailSegs,
		FaceParts = faceParts,
		EarParts = earParts,
		ClawParts = clawParts,
		Light = light,
	}
end

local function emitKuramaBubble(pos: Vector3, upBias: number, scale: number)
	local folder = makeVFXFolder()
	local r = (0.35 + math.random() * 0.45) * scale
	local bubble = makeCloakPart("ChakraBubblePop", Vector3.new(r, r, r), if math.random() > 0.4 then KYUUBI_RED else KYUUBI_ORANGE, 0.24, Enum.Material.Neon, Enum.PartType.Ball, false)
	bubble.Anchored = true
	bubble.Position = pos
	bubble.Parent = folder
	local drift = Vector3.new((math.random() - 0.5) * 4.5, upBias + math.random() * 4.0, (math.random() - 0.5) * 4.5)
	local startT = os.clock()
	local life = 0.28 + math.random() * 0.14
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local p = (os.clock() - startT) / life
		if p >= 1 or not bubble.Parent then
			conn:Disconnect()
			if bubble.Parent then
				bubble:Destroy()
			end
			return
		end
		bubble.Position = pos + drift * p
		local s = r * (1 + p * 0.95)
		bubble.Size = Vector3.new(s, s, s)
		bubble.Transparency = 0.24 + 0.76 * (p ^ 1.3)
	end)
end

local function updateSingleKuramaCloak(state: KuramaCloakState, now: number)
	local elapsed = now - state.StartedAt
	local envAlpha = math.clamp(elapsed / math.max(0.28, state.PoseDuration * 0.45), 0, 1)
	local pulse = math.sin(now * 13) * 0.04
	local swell = 0.78 + 0.22 * envAlpha + pulse * 0.5

	for _, s in state.Shells do
		if s.Inner.Parent and s.Outer.Parent then
			local startT = state.PoseDuration * s.DelayFrac
			local localAlpha = math.clamp((elapsed - startT) / math.max(0.18, state.PoseDuration * 0.24), 0, 1)
			local localSwell = 0.68 + 0.32 * localAlpha + pulse * 0.5
			s.Inner.Size = s.BaseInnerSize * (localSwell + 0.03 * math.sin(now * 16 + s.BaseInnerSize.Y))
			s.Outer.Size = s.BaseOuterSize * (localSwell + 0.05 * math.cos(now * 14 + s.BaseOuterSize.X))
			s.Inner.Transparency = 1 - (1 - 0.66) * localAlpha + pulse * 0.4
			s.Outer.Transparency = 1 - (1 - 0.76) * localAlpha + pulse * 0.5
		end
	end

	for _, b in state.Blisters do
		if b.Part.Parent then
			local throb = 0.80 + 0.42 * (0.5 + 0.5 * math.sin(now * 10.5 + b.Phase))
			b.Part.Size = b.BaseSize * throb * envAlpha
			b.Part.Transparency = 1 - (1 - 0.36) * envAlpha
		end
	end

	local featureAlpha = math.clamp((elapsed - state.PoseDuration * 0.18) / (state.PoseDuration * 0.34), 0, 1)
	for _, f in state.FaceParts do
		if f.Part.Parent then
			f.Part.Transparency = 1 - (1 - f.BaseTrans) * featureAlpha
		end
	end
	for _, e in state.EarParts do
		if e.Part.Parent then
			e.Part.Transparency = 1 - (1 - e.BaseTrans) * envAlpha
		end
	end
	for _, c in state.ClawParts do
		if c.Part.Parent then
			c.Part.Transparency = 1 - (1 - c.BaseTrans) * envAlpha
		end
	end

	if state.Light and state.Light.Parent then
		state.Light.Brightness = 3.1 * envAlpha + math.sin(now * 12) * 0.4
	end

	-- Atualiza 1 Cauda longa e ondulante atrás das costas
	local ltCF = state.LowerTorso.CFrame
	local basePos = (ltCF * CFrame.new(0, -0.05, state.LowerTorso.Size.Z * 0.50)).Position
	local backDir = -ltCF.LookVector
	local upDir = ltCF.UpVector
	local rightDir = ltCF.RightVector
	local flatSpd = Vector3.new(state.Root.AssemblyLinearVelocity.X, 0, state.Root.AssemblyLinearVelocity.Z).Magnitude
	local waveFreq = 5.4 + math.clamp(flatSpd / 20, 0, 3.2)

	local curPos = basePos
	for idx, seg in state.TailSegs do
		if seg.Inner.Parent and seg.Outer.Parent then
			local waveSide = math.sin(now * waveFreq - idx * 0.62) * (0.20 + idx * 0.14)
			local waveUp = math.cos(now * (waveFreq * 0.72) - idx * 0.55) * 0.18 + (0.28 + idx * 0.04)
			local stepVec = (backDir + rightDir * waveSide + upDir * waveUp).Unit * 0.88
			local nextPos = curPos + stepVec
			local segCF = CFrame.lookAt(curPos, nextPos)
			local rPulse = 1 + 0.08 * math.sin(now * 16 - idx * 0.9)
			seg.Inner.Size = Vector3.new(seg.Radius * 1.12, seg.Radius * 1.12, seg.Radius * 1.50) * rPulse
			seg.Outer.Size = Vector3.new(seg.Radius * 1.48, seg.Radius * 1.48, seg.Radius * 1.90) * rPulse
			seg.Inner.CFrame = segCF
			seg.Outer.CFrame = segCF
			seg.Inner.Transparency = 1 - (1 - 0.44) * envAlpha
			seg.Outer.Transparency = 1 - (1 - 0.68) * envAlpha
			curPos = nextPos
		end
	end

	-- Explosão da aura e rugido feroz na ativação
	if not state.RoarFired and elapsed >= state.ClimaxAt then
		state.RoarFired = true
		local pos = state.Root.Position
		AnimeVFX.SetCharacterPersistentGlow(state.Character, true, KYUUBI_RED, 0.74, Color3.fromRGB(255, 130, 52), 0.10, 6.5, 0.06)
		AnimeVFX.FlashCharacterRim(state.Character, KYUUBI_CORE, 0.42)
		AnimeVFX.SpawnCelBurst(pos, 2.4, 15.0, KYUUBI_CORE, KYUUBI_RED, 0.42, 20)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(pos - Vector3.new(0, 2.2, 0)), 1.6, 16.5, 1.35, KYUUBI_RED, 0.40)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(pos) * CFrame.Angles(math.rad(90), 0, 0), 1.4, 12.5, 1.0, KYUUBI_CORE, 0.34)
		AnimeVFX.SpawnFlameTongues(pos - Vector3.new(0, 1.5, 0), 8, KYUUBI_CORE, KYUUBI_RED, 0.95, 12.5, 2.4)
		AnimeVFX.SpawnSparkShards(pos, 14, KYUUBI_CORE, KYUUBI_RED, 34, 0.72, 0.25)
	end

	-- Ondas sonoras vermelhas durante o rugido (0.52..0.78 de PoseDuration)
	if state.RoarFired and elapsed < (state.PoseDuration * 0.80) and now >= state.NextRoarRingAt then
		state.NextRoarRingAt = now + 0.09
		local head = state.Character:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			local mouthCF = head.CFrame * CFrame.new(0, -0.1, -0.8) * CFrame.Angles(math.rad(90), 0, 0)
			AnimeVFX.SpawnShockwaveRing(mouthCF, 0.65, 6.2, 0.48, KYUUBI_RED, 0.24)
		end
	end

	-- Emissão contínua de bolhas ferventes, chamas e faíscas vermelhas do manto
	if now >= state.NextBubbleAt then
		state.NextBubbleAt = now + (if elapsed < state.PoseDuration * 0.35 then 0.032 else 0.075)
		local srcPos = state.UpperTorso.Position + Vector3.new((math.random() - 0.5) * 2.2, (math.random() - 0.5) * 1.8, (math.random() - 0.5) * 2.2)
		emitKuramaBubble(srcPos, if elapsed < state.ClimaxAt then 7.5 else 4.2, if elapsed < state.ClimaxAt then 1.25 else 0.92)
		if math.random() < 0.42 then
			AnimeVFX.SpawnFlameTongues(state.UpperTorso.Position - Vector3.new(0, 0.6, 0), 1, KYUUBI_CORE, KYUUBI_RED, 0.46, 5.4, 1.1)
		end
		if math.random() < 0.30 then
			AnimeVFX.SpawnSparkShards(state.UpperTorso.Position, 2, KYUUBI_CORE, KYUUBI_RED, 16, 0.28, 0.05)
		end
	end

	-- Rastro espesso de energia vermelha em corridas e saltos rasantes
	if flatSpd > 14 and now >= state.NextRunTrailAt then
		state.NextRunTrailAt = now + 0.07
		local folder = makeVFXFolder()
		local streak = makeCloakPart(
			"KuramaRunStreak",
			Vector3.new(0.45, 0.45, 5.2 + math.random() * 2.4),
			if math.random() > 0.35 then KYUUBI_RED else KYUUBI_ORANGE,
			0.38,
			Enum.Material.Neon,
			Enum.PartType.Block,
			false
		)
		streak.Anchored = true
		local back = -state.Root.CFrame.LookVector
		local off = Vector3.new((math.random() - 0.5) * 2.2, -0.3 + (math.random() - 0.5) * 1.4, (math.random() - 0.5) * 2.2)
		local p = state.Root.Position + off
		streak.CFrame = CFrame.lookAt(p, p + back * 6.0)
		streak.Parent = folder
		Debris:AddItem(streak, 0.22)
		AnimeVFX.SpawnAfterimage(state.Character, KYUUBI_RED, 0.18)
	end
end

function NarutoVFX.StopKuramaCloakMode(character: Model)
	local st = activeKuramaCloaks[character]
	if not st then
		return
	end
	activeKuramaCloaks[character] = nil
	if st.Light and st.Light.Parent then
		st.Light:Destroy()
	end
	if st.RigModel and st.RigModel.Parent then
		st.RigModel:Destroy()
	end
	if character.Parent then
		AnimeVFX.SetCharacterPersistentGlow(character, false)
	end
end

local function ensureKuramaCloakLoop()
	if kuramaLoopConn then
		return
	end
	kuramaLoopConn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local toRemove: { Model } = {}
		for char, st in activeKuramaCloaks do
			local elapsed = now - st.StartedAt
			local hum = char:FindFirstChildOfClass("Humanoid")
			if
				not char.Parent
				or not st.Root.Parent
				or (hum ~= nil and hum.Health <= 0)
				or elapsed >= (st.Duration + 0.4)
				or (elapsed > 0.70 and char:GetAttribute("Awakened") ~= true)
			then
				table.insert(toRemove, char)
			else
				updateSingleKuramaCloak(st, now)
			end
		end
		for _, char in toRemove do
			NarutoVFX.StopKuramaCloakMode(char)
		end
		if next(activeKuramaCloaks) == nil and kuramaLoopConn then
			kuramaLoopConn:Disconnect()
			kuramaLoopConn = nil
		end
	end)
end

function NarutoVFX.StartKuramaCloakMode(character: Model, duration: number, poseDuration: number?)
	NarutoVFX.StopKuramaCloakMode(character)
	local state = buildKuramaCloakRig(character)
	if not state then
		return
	end
	state.Duration = math.max(1.0, duration)
	state.PoseDuration = math.max(0.55, poseDuration or 1.05)
	state.ClimaxAt = state.PoseDuration * 0.48
	activeKuramaCloaks[character] = state
	AnimeVFX.SetCharacterPersistentGlow(character, true, KYUUBI_RED, 0.80, KYUUBI_CORE, 0.16, 5.5, 0.05)
	AnimeVFX.AttachLimbTrail(character, "UpperTorso", KYUUBI_CORE, KYUUBI_RED, state.Duration, 2.6)
	ensureKuramaCloakLoop()
end

-- Estica membros e garras gigantes de chakra vermelho para atacar à média distância (14-16 studs)
function NarutoVFX.SpawnKuramaClawStretch(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = (character:FindFirstChild("UpperTorso") or root) :: BasePart?
	if not root or not torso then
		return
	end

	local isFinisher = comboStep >= 5
	local armsToStretch: { string } = if isFinisher
		then { "RightShoulderAttachment", "LeftShoulderAttachment" }
		elseif (comboStep == 2 or comboStep == 4) then { "LeftShoulderAttachment" }
		else { "RightShoulderAttachment" }

	local folder = makeVFXFolder()
	local maxReach = if isFinisher then 15.2 else 13.4
	local totalDur = if isFinisher then 0.42 else 0.28

	type StretchArmRec = {
		Core: Part,
		Sheath: Part,
		Paw: Part,
		Claws: { Part },
		SideX: number,
	}
	local recs: { StretchArmRec } = {}
	for _, armTag in armsToStretch do
		local sideX = if armTag:sub(1, 5) == "Right" then 1.35 else -1.35
		local core = makeCloakPart("KuramaStretchCore", Vector3.new(0.85, 0.85, 2.0), KYUUBI_CORE, 0.16, Enum.Material.Neon, Enum.PartType.Block, false) :: Part
		local sheath = makeCloakPart("KuramaStretchSheath", Vector3.new(1.55, 1.55, 2.4), KYUUBI_RED, 0.46, Enum.Material.Neon, Enum.PartType.Block, false) :: Part
		local paw = makeCloakPart("KuramaStretchPaw", Vector3.new(1.85, 1.35, 1.95), KYUUBI_RED, 0.36, Enum.Material.Neon, Enum.PartType.Ball, false) :: Part
		core.Anchored = true
		sheath.Anchored = true
		paw.Anchored = true
		core.Parent = folder
		sheath.Parent = folder
		paw.Parent = folder

		local clawList: { Part } = {}
		for c = 1, 4 do
			local claw = makeCloakPart("KuramaBigClaw", Vector3.new(0.18, 0.18, 2.35), if c % 2 == 0 then KYUUBI_CORE else KYUUBI_RED, 0.12, Enum.Material.Neon, Enum.PartType.Block, false) :: Part
			claw.Anchored = true
			claw.Parent = folder
			table.insert(clawList, claw)
		end
		table.insert(recs, {
			Core = core,
			Sheath = sheath,
			Paw = paw,
			Claws = clawList,
			SideX = sideX,
		})
	end

	-- Arco de garra na ponta máxima + bolhas
	local slashFired = false
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local p = (os.clock() - t0) / totalDur
		if p >= 1 or not character.Parent or not root.Parent then
			conn:Disconnect()
			for _, rec in recs do
				rec.Core:Destroy()
				rec.Sheath:Destroy()
				rec.Paw:Destroy()
				for _, c in rec.Claws do
					c:Destroy()
				end
			end
			return
		end

		local extAlpha = if p < 0.32
			then easeOutQuint(p / 0.32)
			elseif p < 0.56 then 1
			else math.max(0, 1 - easeOutCubic((p - 0.56) / 0.44))
		local curLen = math.max(2.0, maxReach * extAlpha)
		local fadeTrans = math.max(0, (p - 0.65) / 0.35)
		local baseRot = root.CFrame.Rotation
		local fwd = root.CFrame.LookVector

		for _, rec in recs do
			local startPos = (root.CFrame * CFrame.new(rec.SideX, -0.35, -0.8)).Position
			local midPos = startPos + fwd * (curLen * 0.5)
			local tipPos = startPos + fwd * curLen
			local armCF = CFrame.new(midPos) * baseRot

			rec.Core.Size = Vector3.new(0.80, 0.80, curLen)
			rec.Sheath.Size = Vector3.new(1.52, 1.52, curLen + 0.4)
			rec.Core.CFrame = armCF
			rec.Sheath.CFrame = armCF
			rec.Core.Transparency = 0.16 + 0.84 * fadeTrans
			rec.Sheath.Transparency = 0.46 + 0.54 * fadeTrans

			local pawCF = CFrame.new(tipPos) * baseRot
			rec.Paw.CFrame = pawCF
			rec.Paw.Transparency = 0.36 + 0.64 * fadeTrans
			for idx, claw in rec.Claws do
				local cx = ((idx - 2.5) / 1.5) * 0.68
				claw.CFrame = pawCF * CFrame.new(cx, -0.1, -1.25) * CFrame.Angles(math.rad(-8), math.rad(cx * -12), 0)
				claw.Transparency = 0.12 + 0.88 * fadeTrans
			end

			if not slashFired and p >= 0.30 then
				AnimeVFX.SpawnCrescentSlash(
					pawCF * CFrame.Angles(0, 0, math.rad(if isFinisher then 0 elseif rec.SideX > 0 then -28 else 28)),
					1.6,
					if isFinisher then 6.2 else 4.6,
					150,
					0.62,
					KYUUBI_CORE,
					KYUUBI_RED,
					0.20,
					if rec.SideX > 0 then 36 else -36
				)
				emitKuramaBubble(tipPos, 3.5, 1.1)
			end
		end
		if p >= 0.30 then
			slashFired = true
		end
	end)
end

-- Pulso da armadura viva de chakra repelindo e absorvendo ataques no manto
function NarutoVFX.SpawnKuramaShroudRepel(target: Model, dirVec: Vector3, repelled: boolean)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end
	local dir = if dirVec.Magnitude > 0.05 then dirVec.Unit else torso.CFrame.LookVector
	AnimeVFX.FlashCharacterRim(target, KYUUBI_CORE, 0.20)
	local ringPos = torso.Position + dir * 1.1
	AnimeVFX.SpawnShockwaveRing(
		CFrame.lookAt(ringPos, ringPos + dir) * CFrame.Angles(math.rad(90), 0, 0),
		0.9,
		if repelled then 6.6 else 4.4,
		0.65,
		KYUUBI_RED,
		0.22
	)
	AnimeVFX.SpawnCelBurst(ringPos, 0.85, if repelled then 4.6 else 3.2, KYUUBI_CORE, KYUUBI_RED, 0.18, 10)
	AnimeVFX.SpawnSparkShards(ringPos, if repelled then 9 else 5, KYUUBI_CORE, KYUUBI_RED, 26, 0.30, 0.08)
	emitKuramaBubble(torso.Position, 4.5, 1.15)
end

type CloneJointEntry = {
	Joint: Instance,
	RestC0: CFrame,
	IsMotor6D: boolean,
}

type CloneJointMap = { [string]: CloneJointEntry }

local function clonePuppetFromAttacker(attacker: Model, startCF: CFrame): (Model?, BasePart?, CloneJointMap)
	local joints: CloneJointMap = {}
	if not attacker.Parent then
		return nil, nil, joints
	end
	local prevArch = attacker.Archivable
	attacker.Archivable = true
	local ok, cloneOrErr = pcall(function()
		return attacker:Clone()
	end)
	attacker.Archivable = prevArch
	if not ok or typeof(cloneOrErr) ~= "Instance" or not cloneOrErr:IsA("Model") then
		return nil, nil, joints
	end

	local clone = cloneOrErr :: Model
	clone.Name = "NarutoVFXClone"
	local cloneParts: { BasePart } = {}
	for _, d in clone:GetDescendants() do
		if
			d:IsA("Script")
			or d:IsA("LocalScript")
			or d:IsA("Sound")
			or d:IsA("BodyMover")
			or d:IsA("LinearVelocity")
			or d:IsA("AngularVelocity")
			or d:IsA("AlignPosition")
			or d:IsA("AlignOrientation")
			or d:IsA("VectorForce")
		then
			d:Destroy()
		elseif d:IsA("Animator") then
			for _, tr in d:GetPlayingAnimationTracks() do
				tr:Stop(0)
			end
		elseif d:IsA("Folder") or d:IsA("Highlight") then
			if d.Name:sub(1, 7) == "DebugHB" or d.Name == "CelOutline" or d.Name == "AnimeCelOutline" then
				d:Destroy()
			end
		elseif d:IsA("BasePart") then
			if d.Name:find("Hitbox") then
				d:Destroy()
				continue
			end
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false
			d.LocalTransparencyModifier = 0
			table.insert(cloneParts, d)
		elseif d:IsA("Motor6D") then
			if d.Parent and d.Parent.Parent == clone and not d:FindFirstAncestorOfClass("Accessory") then
				joints[d.Name] = {
					Joint = d,
					RestC0 = d.C0,
					IsMotor6D = true,
				}
				d.Transform = CFrame.identity
			end
		elseif d:IsA("AnimationConstraint") then
			if d.Parent and d.Parent.Parent == clone and not d:FindFirstAncestorOfClass("Accessory") then
				joints[d.Name] = {
					Joint = d,
					RestC0 = CFrame.identity,
					IsMotor6D = false,
				}
				(d :: any).Transform = CFrame.identity
			end
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.AutoRotate = false
			d.PlatformStand = true
			d.BreakJointsOnDeath = false
			pcall(function()
				(d :: any).EvaluateStateMachine = false
			end)
			d:ChangeState(Enum.HumanoidStateType.Physics)
		end
	end

	local cRoot = clone:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not cRoot then
		clone:Destroy()
		return nil, nil, joints
	end
	cRoot.Anchored = true
	cRoot.Transparency = 1
	cRoot.CFrame = startCF
	clone.Parent = makeVFXFolder()

	-- Humanoid pode tentar reativar CanCollide no torso/cabeça em alguns frames; garante CanCollide = false continuamente
	local noCollideConn: RBXScriptConnection
	noCollideConn = RunService.Stepped:Connect(function()
		if not clone.Parent then
			noCollideConn:Disconnect()
			return
		end
		for _, part in cloneParts do
			if part.Parent and part.CanCollide then
				part.CanCollide = false
			end
		end
	end)
	clone.Destroying:Connect(function()
		if noCollideConn.Connected then
			noCollideConn:Disconnect()
		end
	end)

	return clone, cRoot, joints
end

local function degAngles(rx: number, ry: number, rz: number): CFrame
	return CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
end

local function lerpCloneJoints(
	joints: CloneJointMap,
	poseA: { [string]: CFrame },
	poseB: { [string]: CFrame },
	t: number
)
	local alpha = math.clamp(t, 0, 1)
	local direct = (poseA == poseB) or alpha >= 0.999
	for name, entry in joints do
		local joint = entry.Joint
		if joint.Parent then
			local offset = if direct
				then (poseB[name] or CFrame.identity)
				else (poseA[name] or CFrame.identity):Lerp(poseB[name] or CFrame.identity, alpha)
			if entry.IsMotor6D then
				local motor = joint :: Motor6D
				motor.Transform = CFrame.identity
				motor.C0 = entry.RestC0 * offset
			else
				(joint :: any).Transform = offset
			end
		end
	end
end

local function applyCloneJointPose(joints: CloneJointMap, pose: { [string]: CFrame })
	lerpCloneJoints(joints, pose, pose, 1)
end

-- Passiva Kurama (M1): 3 riscos vermelhos paralelos em formato de garras rasgando o ar
function NarutoVFX.SpawnKuramaThreeClawSlash(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local forward = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	if forward.Magnitude < 0.05 then
		forward = Vector3.new(0, 0, -1)
	else
		forward = forward.Unit
	end
	local baseRot = CFrame.lookAt(Vector3.zero, forward)
	local roll = if comboStep >= 5
		then 0
		elseif (comboStep % 2 == 0) then -28
		else 28
	local centerPos = root.Position + forward * 3.1 + Vector3.new(0, 0.25, 0)
	local planeCF = CFrame.new(centerPos) * baseRot * CFrame.Angles(0, 0, math.rad(roll))
	local radius = if comboStep >= 5 then 5.6 else 4.2
	local spinDir = if comboStep % 2 == 0 then 38 else -38

	-- 3 linhas de corte vermelhas curvas em Beam lembrando garras
	for _, offset in { -0.58, 0, 0.58 } do
		local lineCF = planeCF * CFrame.new(0, offset, radius * 0.48)
		AnimeVFX.SpawnThinSlashArc(
			lineCF,
			radius,
			142,
			if offset == 0 then 0.34 else 0.24,
			KYUUBI_CORE,
			KYUUBI_RED,
			0.16,
			spinDir
		)
	end
	emitKuramaBubble(centerPos + forward * 1.4, 3.2, 0.95)
end

function NarutoVFX.SpawnM1Taijutsu(character: Model, comboStep: number)
	local isKyuubi = character:GetAttribute("Awakened") == true
	if isKyuubi then
		NarutoVFX.SpawnKuramaClawStretch(character, comboStep)
	end
	local limbName = if comboStep == 2
		then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
		elseif comboStep == 4 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")
	local edge = if isKyuubi then KYUUBI_RED else FOX_ORANGE
	AnimeVFX.AttachLimbTrail(character, limbName, CHAKRA_CORE, edge, if comboStep >= 5 then 0.34 else 0.22, if comboStep >= 5 then 0.95 else 0.68)
end

function NarutoVFX.SpawnSmokePoof(origin: Vector3, scale: number?)
	local sc = scale or 1.0
	local host = Instance.new("Part")
	host.Name = "CloneSmokePoofHost"
	host.Size = Vector3.new(0.8 * sc, 1.4 * sc, 0.8 * sc)
	host.Transparency = 1
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.CFrame = CFrame.new(origin + Vector3.new(0, 0.5, 0))
	host.Parent = makeVFXFolder()
	Debris:AddItem(host, 0.85)

	local puff = Instance.new("ParticleEmitter")
	puff.Name = "ClassicClonePoof"
	puff.Texture = SMOKE_TEXTURE
	puff.Color = ColorSequence.new(Color3.fromRGB(242, 244, 248), Color3.fromRGB(185, 190, 200))
	puff.LightEmission = 0
	puff.Drag = 6
	puff.Lifetime = NumberRange.new(0.35, 0.55)
	puff.Speed = NumberRange.new(6 * sc, 14 * sc)
	puff.SpreadAngle = Vector2.new(145, 145)
	puff.RotSpeed = NumberRange.new(-160, 160)
	puff.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.6 * sc),
		NumberSequenceKeypoint.new(1.0, 4.5 * sc),
	})
	puff.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.14),
		NumberSequenceKeypoint.new(0.55, 0.44),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	puff.Enabled = false
	puff.Parent = host
	puff:Emit(scaleNarutoCount(14))
end

function NarutoVFX.SpawnCloneRush(character: Model, startPos: Vector3, aimDir: Vector3, range: number, duration: number)
	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
	local right = dir:Cross(Vector3.new(0, 1, 0))
	if right.Magnitude < 0.05 then
		right = Vector3.new(1, 0, 0)
	end
	right = right.Unit

	NarutoVFX.SpawnSmokePoof(startPos, 1.3)
	for _, sideOffset in { -3.8, 0, 3.8 } do
		local cOrigin = startPos + right * sideOffset
		NarutoVFX.SpawnSmokePoof(cOrigin, 0.95)
		task.spawn(function()
			for step = 1, 4 do
				local p = step / 4
				local pos = cOrigin + dir * (range * p)
				AnimeVFX.SpawnCelBurst(pos, 1.2, 3.0, SMOKE_WHITE, FOX_ORANGE, 0.16, 4)
				AnimeVFX.SpawnCrescentSlash(CFrame.lookAt(pos, pos + dir), 0.9, 2.8, 130, 0.4, CHAKRA_CORE, FOX_ORANGE, 0.16, 20)
				task.wait(duration / 4.2)
			end
		end)
	end
end

local RASENGAN_KURAMA_CORE = Color3.fromRGB(165, 222, 255)
local RASENGAN_KURAMA_PURPLE = Color3.fromRGB(98, 116, 255)

type ActiveOrbState = {
	Core: Part,
	Shell: Part,
	Mantle: Part?,
	Hand: BasePart,
	Conn: RBXScriptConnection?,
	Closed: boolean,
}

local activeRasenganOrbs: { [Model]: ActiveOrbState } = {}
local activeRasenganSpins: { [Model]: number } = {}

local function makeRasenganOrbParts(hand: BasePart, isRedKyuubi: boolean?, scaleFactor: number?): (Part, Part, Part?)
	local sc = scaleFactor or 1
	local mainCol = if isRedKyuubi then RASENGAN_KURAMA_PURPLE else CHAKRA_BLUE
	local coreCol = if isRedKyuubi then RASENGAN_KURAMA_CORE else CHAKRA_CORE

	local orbCore = Instance.new("Part")
	orbCore.Name = "RasenganCore"
	orbCore.Shape = Enum.PartType.Ball
	orbCore.Size = Vector3.new(1.12, 1.12, 1.12) * sc
	orbCore.Color = Color3.new(1, 1, 1)
	orbCore.Material = Enum.Material.Neon
	orbCore.Transparency = 0.02
	orbCore.CanCollide = false
	orbCore.CanQuery = false
	orbCore.CanTouch = false
	orbCore.CastShadow = false
	orbCore.Massless = true
	orbCore.CFrame = hand.CFrame * CFrame.new(0, -0.42, -0.08)
	orbCore.Parent = makeVFXFolder()

	local orbShell = Instance.new("Part")
	orbShell.Name = "RasenganShell"
	orbShell.Shape = Enum.PartType.Ball
	orbShell.Size = Vector3.new(1.78, 1.78, 1.78) * sc
	orbShell.Color = mainCol
	orbShell.Material = Enum.Material.Neon
	orbShell.Transparency = if isRedKyuubi then 0.42 else 0.48
	orbShell.CanCollide = false
	orbShell.CanQuery = false
	orbShell.CanTouch = false
	orbShell.CastShadow = false
	orbShell.Massless = true
	orbShell.CFrame = orbCore.CFrame
	orbShell.Parent = orbCore.Parent

	local orbMantle: Part? = nil
	if isRedKyuubi then
		local mantle = Instance.new("Part")
		mantle.Name = "RasenganKuramaMantle"
		mantle.Shape = Enum.PartType.Ball
		mantle.Size = Vector3.new(2.38, 2.38, 2.38) * sc
		mantle.Color = KYUUBI_RED
		mantle.Material = Enum.Material.Neon
		mantle.Transparency = 0.56
		mantle.CanCollide = false
		mantle.CanQuery = false
		mantle.CanTouch = false
		mantle.CastShadow = false
		mantle.Massless = true
		mantle.CFrame = orbCore.CFrame
		mantle.Parent = orbCore.Parent
		local w3 = Instance.new("WeldConstraint")
		w3.Part0 = hand
		w3.Part1 = mantle
		w3.Parent = mantle
		orbMantle = mantle
	end

	local w1 = Instance.new("WeldConstraint")
	w1.Part0 = hand
	w1.Part1 = orbCore
	w1.Parent = orbCore

	local w2 = Instance.new("WeldConstraint")
	w2.Part0 = hand
	w2.Part1 = orbShell
	w2.Parent = orbShell

	return orbCore, orbShell, orbMantle
end

function NarutoVFX.DismissRasenganOrb(character: Model, shrink: boolean)
	local state = activeRasenganOrbs[character]
	if not state or state.Closed then
		return
	end
	state.Closed = true
	activeRasenganOrbs[character] = nil
	if state.Conn then
		state.Conn:Disconnect()
		state.Conn = nil
	end

	local core = state.Core
	local shell = state.Shell
	local mantle = state.Mantle
	if not shrink then
		if core.Parent then
			core:Destroy()
		end
		if shell.Parent then
			shell:Destroy()
		end
		if mantle and mantle.Parent then
			mantle:Destroy()
		end
		return
	end

	local startCoreSz = core.Size
	local startShellSz = shell.Size
	local startMantleSz = if mantle then mantle.Size else Vector3.zero
	local startTime = os.clock()
	local shrinkDur = 0.28
	local shrinkConn: RBXScriptConnection
	shrinkConn = RunService.RenderStepped:Connect(function()
		local u = math.clamp((os.clock() - startTime) / shrinkDur, 0, 1)
		local s = math.max(0.02, 1 - (u ^ 1.35))
		if core.Parent then
			core.Size = startCoreSz * s
			core.Transparency = math.clamp(0.08 + u * 0.92, 0, 1)
		end
		if shell.Parent then
			shell.Size = startShellSz * s
			shell.Transparency = math.clamp(0.38 + u * 0.62, 0, 1)
		end
		if mantle and mantle.Parent then
			mantle.Size = startMantleSz * s
			mantle.Transparency = math.clamp(0.56 + u * 0.44, 0, 1)
		end
		if u >= 1 then
			shrinkConn:Disconnect()
			if core.Parent then
				core:Destroy()
			end
			if shell.Parent then
				shell:Destroy()
			end
			if mantle and mantle.Parent then
				mantle:Destroy()
			end
		end
	end)
end

-- Formação fiel do Rasengan: clone surge em frente à mão direita dando soquinhos alternados enquanto partículas de vento azuis aceleram, multiplicam e engrossam até condensar na esfera
-- No Manto da Kurama: molda direto sem clone com esfera azul-arroxeada envolta pelo manto vermelho
function NarutoVFX.SpawnRasenganCharge(character: Model, formDuration: number, isStoppedFn: (() -> boolean)?)
	NarutoVFX.DismissRasenganOrb(character, false)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not root or not hand then
		return
	end

	local isRed = character:GetAttribute("Awakened") == true
	local mainCol = if isRed then RASENGAN_KURAMA_PURPLE else CHAKRA_BLUE
	local coreCol = if isRed then RASENGAN_KURAMA_CORE else CHAKRA_CORE
	local vfxFolder = makeVFXFolder()

	local initPalm = (hand.CFrame * CFrame.new(0, -0.4, -0.08)).Position
	local lookFlat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local baseFwd = if lookFlat.Magnitude > 0.05 then lookFlat.Unit else Vector3.new(0, 0, -1)
	local baseRight = baseFwd:Cross(Vector3.new(0, 1, 0)).Unit
	local cloneModel: Model? = nil
	local cloneRoot: BasePart? = nil
	local cloneJoints: CloneJointMap = {}
	if not isRed then
		local clonePos = root.Position + baseRight * 5.25 + baseFwd * 0.6
		local cloneCF = CFrame.lookAt(clonePos, Vector3.new(initPalm.X, clonePos.Y, initPalm.Z))
		NarutoVFX.SpawnSmokePoof(cloneCF.Position, 1.05)
		CombatSFX.PlaySmokePoof(cloneCF.Position)
		cloneModel, cloneRoot, cloneJoints = clonePuppetFromAttacker(character, cloneCF)
	end

	-- Partículas de vento/chakra em órbita espiral na mão (vão ficando mais numerosas, mais rápidas e mais grossas)
	type WindRibbon = {
		Part: Part,
		Angle: number,
		Tilt: CFrame,
		SpeedBias: number,
		RadiusFrac: number,
		BaseLen: number,
		UnlockAt: number,
	}
	local ribbons: { WindRibbon } = {}
	local maxRibbons = scaleNarutoCount(24)
	for i = 1, maxRibbons do
		local ribbon = Instance.new("Part")
		ribbon.Name = "RasenganWindParticle"
		ribbon.Shape = Enum.PartType.Cylinder
		ribbon.Size = Vector3.new(0.45, 0.05, 0.05)
		ribbon.Color = if isRed and (i % 2 == 0) then KYUUBI_RED elseif (i % 3 == 0) then Color3.new(1, 1, 1) else mainCol
		ribbon.Material = Enum.Material.Neon
		ribbon.Transparency = 1
		ribbon.Anchored = true
		ribbon.CanCollide = false
		ribbon.CanQuery = false
		ribbon.CanTouch = false
		ribbon.CastShadow = false
		ribbon.Parent = vfxFolder

		local tilt = CFrame.Angles((math.random() - 0.5) * 2.4, math.random() * math.pi * 2, (math.random() - 0.5) * 2.4)
		table.insert(ribbons, {
			Part = ribbon,
			Angle = math.random() * math.pi * 2,
			Tilt = tilt,
			SpeedBias = 0.8 + math.random() * 0.5,
			RadiusFrac = 0.72 + math.random() * 0.45,
			BaseLen = 0.65 + math.random() * 0.55,
			UnlockAt = ((i - 1) / maxRibbons) * 0.82,
		})
	end

	local previewCore = Instance.new("Part")
	previewCore.Name = "RasenganChargeCore"
	previewCore.Shape = Enum.PartType.Ball
	previewCore.Size = Vector3.new(0.1, 0.1, 0.1)
	previewCore.Color = coreCol
	previewCore.Material = Enum.Material.Neon
	previewCore.Transparency = 1
	previewCore.Anchored = true
	previewCore.CanCollide = false
	previewCore.CanQuery = false
	previewCore.CanTouch = false
	previewCore.CastShadow = false
	previewCore.Parent = vfxFolder

	local previewShell = Instance.new("Part")
	previewShell.Name = "RasenganChargeShell"
	previewShell.Shape = Enum.PartType.Ball
	previewShell.Size = Vector3.new(0.15, 0.15, 0.15)
	previewShell.Color = mainCol
	previewShell.Material = Enum.Material.Neon
	previewShell.Transparency = 1
	previewShell.Anchored = true
	previewShell.CanCollide = false
	previewShell.CanQuery = false
	previewShell.CanTouch = false
	previewShell.CastShadow = false
	previewShell.Parent = vfxFolder

	local previewMantle: Part? = nil
	if isRed then
		local mantle = Instance.new("Part")
		mantle.Name = "RasenganChargeMantle"
		mantle.Shape = Enum.PartType.Ball
		mantle.Size = Vector3.new(0.2, 0.2, 0.2)
		mantle.Color = KYUUBI_RED
		mantle.Material = Enum.Material.Neon
		mantle.Transparency = 1
		mantle.Anchored = true
		mantle.CanCollide = false
		mantle.CanQuery = false
		mantle.CanTouch = false
		mantle.CastShadow = false
		mantle.Parent = vfxFolder
		previewMantle = mantle
	end

	local chargeStart = os.clock()
	local lastClock = chargeStart
	local wavePhase = 0
	local finished = false
	local renderConn: RBXScriptConnection

	local function cleanupCharge(spawnSmokeOnClone: boolean)
		if finished then
			return
		end
		finished = true
		renderConn:Disconnect()
		for _, r in ribbons do
			if r.Part.Parent then
				r.Part:Destroy()
			end
		end
		if previewCore.Parent then
			previewCore:Destroy()
		end
		if previewShell.Parent then
			previewShell:Destroy()
		end
		if previewMantle and previewMantle.Parent then
			previewMantle:Destroy()
		end
		if cloneModel and cloneModel.Parent then
			if spawnSmokeOnClone and cloneRoot and cloneRoot.Parent then
				NarutoVFX.SpawnSmokePoof(cloneRoot.Position, 1.0)
				CombatSFX.PlaySmokePoof(cloneRoot.Position)
			end
			cloneModel:Destroy()
		end
	end

	renderConn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local dt = math.clamp(now - lastClock, 0, 0.05)
		lastClock = now
		local elapsed = now - chargeStart
		local p = math.clamp(elapsed / math.max(0.1, formDuration), 0, 1)

		if not character.Parent or not hand.Parent or (isStoppedFn and isStoppedFn()) then
			cleanupCharge(true)
			return
		end

		local palmPos = (hand.CFrame * CFrame.new(0, -0.42, -0.08)).Position

		-- Clone à direita do Rasengan movimenta os braços alternadamente para trás e para frente em direção à esfera
		if cloneModel and cloneModel.Parent and cloneRoot and cloneRoot.Parent then
			local curLookFlat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			local fwd = if curLookFlat.Magnitude > 0.05 then curLookFlat.Unit else baseFwd
			local right = fwd:Cross(Vector3.new(0, 1, 0)).Unit
			local targetPos = root.Position + right * 5.25 + fwd * 0.6
			cloneRoot.CFrame = CFrame.lookAt(targetPos, Vector3.new(palmPos.X, targetPos.Y, palmPos.Z))

			wavePhase += (8.5 + 5.5 * p) * dt
			local wave = math.sin(wavePhase)
			local rFwd = (wave + 1) * 0.5
			local lFwd = (-wave + 1) * 0.5
			applyCloneJointPose(cloneJoints, {
				Root = CFrame.new(0, -0.18, 0) * degAngles(-10, wave * 9, 0),
				Waist = degAngles(-14, -wave * 13, 0),
				Neck = degAngles(14, 0, 0),
				RightShoulder = degAngles(22 + rFwd * 66, -14 + rFwd * 20, 20 - rFwd * 14),
				RightElbow = degAngles(90 - rFwd * 66, 0, 0),
				RightWrist = degAngles(8 * rFwd, 0, -12 * rFwd),
				LeftShoulder = degAngles(22 + lFwd * 66, 14 - lFwd * 20, -20 + lFwd * 14),
				LeftElbow = degAngles(90 - lFwd * 66, 0, 0),
				LeftWrist = degAngles(8 * lFwd, 0, 12 * lFwd),
				RightHip = degAngles(22, 0, 8),
				RightKnee = degAngles(-34, 0, 0),
				LeftHip = degAngles(-18, 0, -8),
				LeftKnee = degAngles(-28, 0, 0),
			})
		end

		-- Vento girando progressivamente mais rápido, denso e grosso na mão
		local angSpeed = 5 + 34 * (p ^ 1.75)
		local thickness = 0.05 + 0.24 * (p ^ 1.35)
		local lenScale = 0.65 + 0.95 * p
		local orbitRadius = 2.05 - 1.20 * easeOutCubic(p)

		for _, r in ribbons do
			if p < r.UnlockAt then
				r.Part.Transparency = 1
				continue
			end
			local localAppear = math.clamp((p - r.UnlockAt) / 0.14, 0, 1)
			r.Angle += angSpeed * r.SpeedBias * dt
			local rad = orbitRadius * r.RadiusFrac
			local localPos = Vector3.new(math.cos(r.Angle) * rad, 0, math.sin(r.Angle) * rad)
			local tangent = Vector3.new(-math.sin(r.Angle), 0, math.cos(r.Angle))
			local worldPos = palmPos + r.Tilt:VectorToWorldSpace(localPos)
			local worldTang = r.Tilt:VectorToWorldSpace(tangent)
			local segLen = r.BaseLen * lenScale * (0.75 + 0.35 * p)
			r.Part.Size = Vector3.new(segLen, thickness * 0.72, thickness * 0.72)
			r.Part.CFrame = CFrame.lookAt(worldPos, worldPos + worldTang) * CFrame.Angles(0, math.rad(90), 0)
			r.Part.Transparency = 0.78 - 0.66 * localAppear * (0.4 + 0.6 * p)
		end

		-- Núcleo esférico condensando a partir da metade da carga até formar a esfera completa
		if p >= 0.42 then
			local sphereT = easeOutCubic(math.clamp((p - 0.42) / 0.58, 0, 1))
			local coreSz = 1.12 * sphereT
			local shellSz = 1.78 * sphereT
			previewCore.Size = Vector3.new(coreSz, coreSz, coreSz)
			previewShell.Size = Vector3.new(shellSz, shellSz, shellSz)
			previewCore.CFrame = CFrame.new(palmPos)
			previewShell.CFrame = CFrame.new(palmPos)
			previewCore.Transparency = 0.85 - 0.82 * sphereT
			previewShell.Transparency = 0.92 - 0.44 * sphereT
			if previewMantle then
				local mantleSz = 2.38 * sphereT
				previewMantle.Size = Vector3.new(mantleSz, mantleSz, mantleSz)
				previewMantle.CFrame = CFrame.new(palmPos)
				previewMantle.Transparency = 0.94 - 0.38 * sphereT
			end
		end

		if p >= 1 then
			spawnRasenganBeamRing(CFrame.new(palmPos) * CFrame.Angles(math.rad(90), 0, 0), 0.7, 3.6, 0.36, 0.04, Color3.new(1, 1, 1), if isRed then KYUUBI_RED else mainCol, 0.16, 0.22, 6.0, nil)
			AnimeVFX.SpawnSparkShards(palmPos, scaleNarutoCount(8), coreCol, mainCol, 18, 0.32, 0)
			if isRed then
				emitKuramaBubble(palmPos, 2.2, 0.8)
			end
			cleanupCharge(true)
		end
	end)
end

-- Mantém o Rasengan ativo girando na mão direita pelos 5s enquanto o Naruto corre livremente
function NarutoVFX.AttachRasenganOrb(character: Model, holdDuration: number, isRedKyuubi: boolean?)
	NarutoVFX.DismissRasenganOrb(character, false)
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not hand then
		return
	end

	local red = if isRedKyuubi ~= nil then isRedKyuubi else (character:GetAttribute("Awakened") == true)
	local mainCol = if red then RASENGAN_KURAMA_PURPLE else CHAKRA_BLUE
	local coreCol = if red then RASENGAN_KURAMA_CORE else CHAKRA_CORE
	local orbCore, orbShell, orbMantle = makeRasenganOrbParts(hand, red, 1.0)
	local windLoops = attachRasenganWindRibbons(orbCore, 0.92, Color3.new(1, 1, 1), mainCol)
	local orbSwirl = Instance.new("ParticleEmitter")
	orbSwirl.Name = "RasenganFastWindMotes"
	orbSwirl.Orientation = Enum.ParticleOrientation.VelocityParallel
	orbSwirl.Color = ColorSequence.new(Color3.new(1, 1, 1), mainCol)
	orbSwirl.LightEmission = 1
	orbSwirl.Brightness = 4
	orbSwirl.Squash = NumberSequence.new(2.0)
	orbSwirl.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.14),
		NumberSequenceKeypoint.new(1.0, 0.02),
	})
	orbSwirl.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.15),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	orbSwirl.Speed = NumberRange.new(10, 18)
	orbSwirl.SpreadAngle = Vector2.new(180, 180)
	orbSwirl.Lifetime = NumberRange.new(0.10, 0.16)
	orbSwirl.Rate = if AnimeVFX.IsPerformanceMode() then 16 else 28
	orbSwirl.Parent = orbCore
	AnimeVFX.AttachLimbTrail(character, hand.Name, mainCol, if red then KYUUBI_RED else mainCol, holdDuration, 0.95)

	local state: ActiveOrbState = {
		Core = orbCore,
		Shell = orbShell,
		Mantle = orbMantle,
		Hand = hand,
		Conn = nil,
		Closed = false,
	}
	activeRasenganOrbs[character] = state

	local startClock = os.clock()
	local lastBurst = 0
	state.Conn = RunService.RenderStepped:Connect(function()
		if state.Closed or not character.Parent or not hand.Parent then
			NarutoVFX.DismissRasenganOrb(character, false)
			return
		end
		local now = os.clock()
		local elapsed = now - startClock
		local pulse = 1 + math.sin(elapsed * 24) * 0.06
		if orbShell.Parent then
			orbShell.Size = Vector3.new(1.78, 1.78, 1.78) * pulse
		end
		if orbMantle and orbMantle.Parent then
			local mPulse = 1 + math.cos(elapsed * 19) * 0.08
			orbMantle.Size = Vector3.new(2.38, 2.38, 2.38) * mPulse
		end
		for loopIdx, lp in windLoops do
			if lp.A0.Parent and lp.A1.Parent then
				local ang = elapsed * lp.Speed + loopIdx
				local r = 0.92 * (1.02 + loopIdx * 0.09)
				local dirVec = lp.Tilt:VectorToWorldSpace(Vector3.new(math.cos(ang), 0, math.sin(ang)))
				local tangVec = lp.Tilt:VectorToWorldSpace(Vector3.new(-math.sin(ang), 0, math.cos(ang)))
				local normVec = lp.Tilt:VectorToWorldSpace(Vector3.new(0, 1, 0))
				local z0 = tangVec:Cross(normVec).Unit
				local y0 = z0:Cross(tangVec).Unit
				lp.A0.CFrame = CFrame.fromMatrix(dirVec * r, tangVec, y0, z0)
				lp.A1.CFrame = CFrame.fromMatrix(-dirVec * r, -tangVec, y0, -z0)
			end
		end
		if (now - lastBurst) >= 0.085 and orbCore.Parent then
			lastBurst = now
			AnimeVFX.SpawnLightningArcs(orbCore.Position, scaleNarutoCount(2), coreCol, mainCol, 1.75, 0.05, 0.10)
			if red then
				emitKuramaBubble(orbCore.Position, 1.6, 0.65)
			end
		end
		if elapsed >= holdDuration + 0.5 then
			NarutoVFX.DismissRasenganOrb(character, true)
		end
	end)
end

-- Efeito azul em espiral girando junto ao corpo do inimigo arremessado para trás pelo Rasengan
function NarutoVFX.SpawnRasenganSpinTarget(target: Model, totalDuration: number, isRedKyuubi: boolean?)
	local token = (activeRasenganSpins[target] or 0) + 1
	activeRasenganSpins[target] = token

	local red = isRedKyuubi == true
	local mainCol = if red then RASENGAN_KURAMA_PURPLE else CHAKRA_BLUE
	local coreCol = if red then RASENGAN_KURAMA_CORE else CHAKRA_CORE
	local startClock = os.clock()

	task.spawn(function()
		local tickIdx = 0
		while (os.clock() - startClock) < totalDuration and activeRasenganSpins[target] == token and target.Parent do
			local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
			if not torso then
				break
			end
			local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
			local centerPart = tRoot or torso
			tickIdx += 1
			local pos = centerPart.Position
			local rootRot = if tRoot then tRoot.CFrame.Rotation else torso.CFrame.Rotation
			local spinClock = (os.clock() * 19) % (math.pi * 2)
			local depthOffset = centerPart.CFrame.LookVector * (((tickIdx % 2) * 2 - 1) * 0.45)
			local planeCF = CFrame.new(pos + depthOffset) * rootRot * CFrame.Angles(math.rad(90), spinClock, 0)
			AnimeVFX.SpawnThinSlashArc(planeCF, 3.8, 230, 0.56, coreCol, mainCol, 0.16, 48)
			if tickIdx % 2 == 0 then
				AnimeVFX.SpawnSparkShards(pos, scaleNarutoCount(4), coreCol, mainCol, 20, 0.34, 0)
			end
			task.wait(0.045)
		end
	end)
end

-- Impacto vertical contra parede (cratera, rachaduras radiais, ondas de choque e poeira na vertical)
function NarutoVFX.SpawnRasenganWallImpact(
	hitPos: Vector3,
	wallNormal: Vector3,
	wallColor: Color3?,
	wallMaterial: Enum.Material?,
	isRedKyuubi: boolean?
)
	local n = if wallNormal.Magnitude > 0.05 then wallNormal.Unit else Vector3.new(0, 0, 1)
	local ref = if math.abs(n.Y) < 0.92 then Vector3.new(0, 1, 0) else Vector3.new(0, 0, 1)
	local tangU = ref:Cross(n).Unit
	local tangV = n:Cross(tangU).Unit
	local wallPlaneCF = CFrame.fromMatrix(hitPos + n * 0.25, tangU, n, tangV)

	local red = isRedKyuubi == true
	local mainCol = if red then RASENGAN_KURAMA_PURPLE else CHAKRA_BLUE
	local coreCol = if red then RASENGAN_KURAMA_CORE else CHAKRA_CORE

	AnimeVFX.PlayImpactFrame(mainCol, 0.085, true)
	AnimeVFX.FlashSpeedLines(mainCol, 0.38, 0.88)
	AnimeVFX.SpawnCelBurst(hitPos + n * 0.8, 2.4, 15.0, coreCol, mainCol, 0.42, 22)
	AnimeVFX.SpawnShockwaveRing(wallPlaneCF, 1.8, 16.5, 1.35, mainCol, 0.38)
	AnimeVFX.SpawnShockwaveRing(wallPlaneCF + n * 0.65, 1.4, 12.8, 1.05, SMOKE_WHITE, 0.34)
	AnimeVFX.SpawnSurfaceDustBurst(hitPos, n, SMOKE_WHITE, 12)
	AnimeVFX.SpawnSurfaceDustBurst(hitPos + n * 0.3, n, Color3.fromRGB(205, 198, 188), 8)
	AnimeVFX.SpawnSurfaceCrater(hitPos, n, 10.2, 14, wallColor, wallMaterial)
	for r = 1, 8 do
		local ang = (r / 8) * math.pi * 2
		local radialDir = tangU * math.cos(ang) + tangV * math.sin(ang)
		AnimeVFX.SpawnSurfaceCrack(hitPos + n * 0.08, n, radialDir, 14.5, mainCol)
	end
	AnimeVFX.SpawnSparkShards(hitPos + n * 0.9, 14, coreCol, mainCol, 36, 0.65, 0)
end

function NarutoVFX.SpawnRasenganImpact(target: Model, isRedKyuubi: boolean?)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end
	local pos = torso.Position
	local mainCol = if isRedKyuubi then RASENGAN_KURAMA_PURPLE else CHAKRA_BLUE
	local coreCol = if isRedKyuubi then RASENGAN_KURAMA_CORE else CHAKRA_CORE
	local ringCol = if isRedKyuubi then KYUUBI_RED else mainCol

	local hVel = torso.AssemblyLinearVelocity
	local flatVel = Vector3.new(hVel.X, 0, hVel.Z)
	local knockDir = if flatVel.Magnitude > 1.5 then flatVel.Unit else -torso.CFrame.LookVector

	AnimeVFX.PlayImpactFrame(if isRedKyuubi then KYUUBI_RED else mainCol, 0.065, isRedKyuubi == true)
	AnimeVFX.FlashCharacterRim(target, mainCol, 0.38)

	-- Vórtice espiralado de vento com anéis lisos (16+ segmentos) + riscos VelocityParallel + poeira arrastada
	spawnRasenganBeamRing(CFrame.lookAt(pos, pos + Vector3.new(0, 1, 0)), 1.2, 12.8, 0.72, 0.06, Color3.new(1, 1, 1), ringCol, 0.10, 0.34, 9.5, knockDir * 1.8)
	spawnRasenganBeamRing(CFrame.lookAt(pos, pos + knockDir) * CFrame.Angles(math.rad(18), 0, 0), 1.0, 9.6, 0.54, 0.05, coreCol, ringCol, 0.16, 0.28, -11.0, knockDir * 2.4)

	local vortexHost = Instance.new("Part")
	vortexHost.Name = "RasenganImpactVortexHost"
	vortexHost.Size = Vector3.new(0.2, 0.2, 0.2)
	vortexHost.Transparency = 1
	vortexHost.Anchored = true
	vortexHost.CanCollide = false
	vortexHost.CanQuery = false
	vortexHost.CanTouch = false
	vortexHost.CastShadow = false
	vortexHost.CFrame = CFrame.lookAt(pos, pos + knockDir)
	vortexHost.Parent = makeVFXFolder()
	Debris:AddItem(vortexHost, 0.90)

	local flash = Instance.new("ParticleEmitter")
	flash.Color = ColorSequence.new(Color3.new(1, 1, 1), ringCol)
	flash.LightEmission = 1
	flash.Brightness = 5
	flash.Speed = NumberRange.new(0, 0)
	flash.Lifetime = NumberRange.new(0.10, 0.10)
	flash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.2),
		NumberSequenceKeypoint.new(1.0, 5.2),
	})
	flash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.05),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	flash.Enabled = false
	flash.Parent = vortexHost
	flash:Emit(1)

	local vortexStreaks = Instance.new("ParticleEmitter")
	vortexStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	vortexStreaks.Color = ColorSequence.new(Color3.new(1, 1, 1), ringCol)
	vortexStreaks.LightEmission = 1
	vortexStreaks.Brightness = 4.2
	vortexStreaks.Squash = NumberSequence.new(2.2)
	vortexStreaks.Drag = 7
	vortexStreaks.SpreadAngle = Vector2.new(120, 120)
	vortexStreaks.Speed = NumberRange.new(24, 42)
	vortexStreaks.Lifetime = NumberRange.new(0.18, 0.26)
	vortexStreaks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.28),
		NumberSequenceKeypoint.new(1.0, 0.03),
	})
	vortexStreaks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.05),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	vortexStreaks.Enabled = false
	vortexStreaks.Parent = vortexHost
	vortexStreaks:Emit(scaleNarutoCount(18))

	local trailDust = Instance.new("ParticleEmitter")
	trailDust.Texture = SMOKE_TEXTURE
	trailDust.LightEmission = 0
	trailDust.Color = ColorSequence.new(SMOKE_WHITE, Color3.fromRGB(168, 174, 186))
	trailDust.EmissionDirection = Enum.NormalId.Front
	trailDust.SpreadAngle = Vector2.new(38, 28)
	trailDust.Speed = NumberRange.new(18, 34)
	trailDust.Drag = 5
	trailDust.RotSpeed = NumberRange.new(-150, 150)
	trailDust.Lifetime = NumberRange.new(0.38, 0.58)
	trailDust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.6),
		NumberSequenceKeypoint.new(1.0, 4.4),
	})
	trailDust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.30),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	trailDust.Enabled = false
	trailDust.Parent = vortexHost
	trailDust:Emit(scaleNarutoCount(12))
end

-- VFX da entrada da Skill 1: arrancada inicial estilo Q seguida de passos da corrida ninja padrão
function NarutoVFX.SpawnUzumakiApproachDash(
	character: Model,
	duration: number,
	burstTime: number?,
	isDone: () -> boolean
)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local isKyuubi = character:GetAttribute("Awakened") == true
	local accent = if isKyuubi then KYUUBI_RED else FOX_ORANGE
	local safeDur = math.max(0.05, duration)
	local burst = math.min(safeDur, math.max(0.05, burstTime or GrabPaths.UzumakiBarrageApproachBurstTime))

	-- Arrancada (Q): anel de ar, poeira nos pés e afterimage do impulso inicial
	local startFeet = root.Position - Vector3.new(0, 2.2, 0)
	AnimeVFX.SpawnShockwaveRing(root.CFrame * CFrame.Angles(math.rad(90), 0, 0), 0.8, 4.4, 0.5, accent, 0.24)
	AnimeVFX.SpawnDustBurst(startFeet, SMOKE_WHITE, 5)

	task.spawn(function()
		local startClock = os.clock()
		local afterimageCount = 0
		local stepTick = 0
		while (os.clock() - startClock) < duration and not isDone() and character.Parent and root.Parent do
			local elapsed = os.clock() - startClock
			if elapsed < burst then
				if afterimageCount < 2 and (afterimageCount == 0 or elapsed >= burst * 0.52) then
					afterimageCount += 1
					AnimeVFX.SpawnAfterimage(character, accent, 0.20)
				end
				task.wait(0.04)
			else
				stepTick += 1
				AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.35, 0), Color3.fromRGB(220, 224, 232), 2)
				task.wait(0.14)
			end
		end
	end)
end

local CLONE_POSE_GUARD: { [string]: CFrame } = {
	Root = CFrame.new(0, -0.14, 0) * degAngles(-6, 14, 0),
	Waist = degAngles(-6, -12, 0),
	Neck = degAngles(8, -10, 0),
	RightShoulder = degAngles(44, -12, 16),
	RightElbow = degAngles(82, 0, 0),
	LeftShoulder = degAngles(52, 14, -16),
	LeftElbow = degAngles(78, 0, 0),
	RightHip = degAngles(-16, 0, 6),
	RightKnee = degAngles(-28, 0, 0),
	LeftHip = degAngles(18, 0, -6),
	LeftKnee = degAngles(-22, 0, 0),
}

local CLONE_POSE_VAULT_STEP: { [string]: CFrame } = {
	Root = CFrame.new(0, -0.58, 0) * degAngles(-26, 0, 0),
	Waist = degAngles(-22, 0, 0),
	Neck = degAngles(28, 0, 0),
	RightShoulder = degAngles(68, 22, -26),
	RightElbow = degAngles(58, 0, 0),
	LeftShoulder = degAngles(68, -22, 26),
	LeftElbow = degAngles(58, 0, 0),
	RightHip = degAngles(52, 0, 12),
	RightKnee = degAngles(-84, 0, 0),
	LeftHip = degAngles(52, 0, -12),
	LeftKnee = degAngles(-84, 0, 0),
}

local CLONE_POSE_VAULT_ABSORB: { [string]: CFrame } = {
	Root = CFrame.new(0, -0.82, 0) * degAngles(-34, 0, 0),
	Waist = degAngles(-28, 0, 0),
	Neck = degAngles(34, 0, 0),
	RightShoulder = degAngles(54, 24, -34),
	RightElbow = degAngles(76, 0, 0),
	LeftShoulder = degAngles(54, -24, 34),
	LeftElbow = degAngles(76, 0, 0),
	RightHip = degAngles(64, 0, 14),
	RightKnee = degAngles(-96, 0, 0),
	LeftHip = degAngles(64, 0, -14),
	LeftKnee = degAngles(-96, 0, 0),
}

local function makeRunPose(tSec: number): { [string]: CFrame }
	local s = math.sin(tSec * 20)
	local c = math.cos(tSec * 20)
	return {
		Root = CFrame.new(0, -0.22 - c * 0.08, 0) * degAngles(-26, s * 6, 0),
		Waist = degAngles(-28, 0, 0),
		Neck = degAngles(44, 0, 0),
		RightShoulder = degAngles(-58, -14, 16),
		RightElbow = degAngles(14, 0, 0),
		LeftShoulder = degAngles(-58, 14, -16),
		LeftElbow = degAngles(14, 0, 0),
		RightHip = degAngles(s * 54 + 12, 0, 4),
		RightKnee = degAngles(-(22 + math.max(0, c) * 52), 0, 0),
		LeftHip = degAngles(-s * 54 + 12, 0, -4),
		LeftKnee = degAngles(-(22 + math.max(0, -c) * 52), 0, 0),
	}
end

local CLONE_POSE_KICK_CHAMBER: { [string]: CFrame } = {
	Root = CFrame.new(0, -0.10, 0.06) * degAngles(10, -12, 0),
	Waist = degAngles(8, -10, 0),
	Neck = degAngles(12, 12, 0),
	RightShoulder = degAngles(-18, 0, 26),
	RightElbow = degAngles(52, 0, 0),
	LeftShoulder = degAngles(52, 0, -24),
	LeftElbow = degAngles(64, 0, 0),
	RightHip = degAngles(76, 0, 8),
	RightKnee = degAngles(-92, 0, 0),
	LeftHip = degAngles(-14, 0, -6),
	LeftKnee = degAngles(-34, 0, 0),
}

local CLONE_POSE_UPKICK: { [string]: CFrame } = {
	Root = CFrame.new(0, 0.14, -0.1) * degAngles(28, -22, 0),
	Waist = degAngles(22, -16, 0),
	Neck = degAngles(12, 18, 0),
	RightShoulder = degAngles(-36, 0, 38),
	RightElbow = degAngles(24, 0, 0),
	LeftShoulder = degAngles(52, 0, -30),
	LeftElbow = degAngles(42, 0, 0),
	RightHip = degAngles(106, 0, 6),
	RightKnee = degAngles(-8, 0, 0),
	LeftHip = degAngles(-28, 0, -6),
	LeftKnee = degAngles(-48, 0, 0),
}

local CLONE_POSE_UPKICK_ALT: { [string]: CFrame } = {
	Root = CFrame.new(0, 0.18, -0.12) * degAngles(32, 22, 0),
	Waist = degAngles(24, 16, 0),
	Neck = degAngles(12, -18, 0),
	RightShoulder = degAngles(54, 0, 30),
	RightElbow = degAngles(42, 0, 0),
	LeftShoulder = degAngles(-36, 0, -38),
	LeftElbow = degAngles(24, 0, 0),
	RightHip = degAngles(-28, 0, 6),
	RightKnee = degAngles(-48, 0, 0),
	LeftHip = degAngles(110, 0, -6),
	LeftKnee = degAngles(-6, 0, 0),
}

-- Cutscene completa Naruto Rendan (vs Kiba 6:45):
-- Invoca 4 clones ao redor -> soco envia alvo atrás na direção de 3 clones -> usa o 4º clone de impulso para o ar ->
-- os 3 clones chutam o alvo ao alto na direção do Naruto original -> chute de calcanhar até o chão com fumaça e piso rachando.
function NarutoVFX.SpawnUzumakiCutscene(
	attacker: Model,
	target: Model,
	originCF: CFrame,
	totalDuration: number,
	groundDropY: number?
)
	local total = math.max(0.4, totalDuration or GrabPaths.UzumakiBarrageTotalDuration)
	local F = GrabPaths.UzumakiBarrageFractions
	local dropY = groundDropY or 0
	local isKyuubi = attacker:GetAttribute("Awakened") == true
	local accentCol = if isKyuubi then KYUUBI_RED else FOX_ORANGE

	-- Geometria local dos 4 clones relativa a originCF
	local backSlots = {
		{
			Spawn = originCF * CFrame.new(-4.4, 0, -14.2) * CFrame.Angles(0, math.rad(-24), 0),
			Kick1 = originCF * CFrame.new(-2.1, 0.85, -11.6) * CFrame.Angles(0, math.rad(-20), 0),
			Kick2 = originCF * CFrame.new(-1.5, 3.6, -11.4) * CFrame.Angles(0, math.rad(-16), 0),
		},
		{
			Spawn = originCF * CFrame.new(0.0, 0, -15.6),
			Kick1 = originCF * CFrame.new(0.0, 0.45, -13.2),
			Kick2 = originCF * CFrame.new(0.0, 3.2, -12.6),
		},
		{
			Spawn = originCF * CFrame.new(4.4, 0, -14.2) * CFrame.Angles(0, math.rad(24), 0),
			Kick1 = originCF * CFrame.new(2.1, 0.85, -11.6) * CFrame.Angles(0, math.rad(20), 0),
			Kick2 = originCF * CFrame.new(1.5, 3.6, -11.4) * CFrame.Angles(0, math.rad(16), 0),
		},
	}
	local vaultSpawnCF = originCF * CFrame.new(-2.8, 0, -4.8)
	local vaultReadyCF = originCF * CFrame.new(0, 0, -5.8)

	NarutoVFX.SpawnSmokePoof(originCF.Position, 1.15)

	type PuppetEntry = {
		Model: Model,
		Root: BasePart,
		Joints: CloneJointMap,
		Kind: string,
		Index: number,
		Vanished: boolean,
	}
	local puppets: { PuppetEntry } = {}

	local function destroyPuppetWithSmoke(entry: PuppetEntry)
		if entry.Vanished then
			return
		end
		entry.Vanished = true
		local pos = if entry.Root.Parent then entry.Root.Position else originCF.Position
		NarutoVFX.SpawnSmokePoof(pos, 1.05)
		CombatSFX.PlaySmokePoof(pos)
		if entry.Model.Parent then
			entry.Model:Destroy()
		end
	end

	-- 0.05 * total: os 4 clones surgem em fumaça cercando a luta
	task.delay(total * 0.05, function()
		if not attacker.Parent then
			return
		end
		for idx, slot in backSlots do
			local targetLook = (originCF * CFrame.new(0, 0, -5.5)).Position
			local startLookCF = CFrame.lookAt(slot.Spawn.Position, Vector3.new(targetLook.X, slot.Spawn.Position.Y, targetLook.Z))
			slot.Spawn = startLookCF
			NarutoVFX.SpawnSmokePoof(startLookCF.Position, 1.05)
			CombatSFX.PlaySmokePoof(startLookCF.Position)
			local cm, cr, cj = clonePuppetFromAttacker(attacker, startLookCF)
			if cm and cr then
				applyCloneJointPose(cj, CLONE_POSE_GUARD)
				table.insert(puppets, {
					Model = cm,
					Root = cr,
					Joints = cj,
					Kind = "BackKicker",
					Index = idx,
					Vanished = false,
				})
			end
		end

		NarutoVFX.SpawnSmokePoof(vaultSpawnCF.Position, 1.0)
		local vm, vr, vj = clonePuppetFromAttacker(attacker, vaultSpawnCF)
		if vm and vr then
			applyCloneJointPose(vj, CLONE_POSE_GUARD)
			table.insert(puppets, {
				Model = vm,
				Root = vr,
				Joints = vj,
				Kind = "VaultClone",
				Index = 4,
				Vanished = false,
			})
		end
	end)

	-- Animação contínua por RenderStepped sincronizada às frações `F`
	local cutStart = os.clock()
	local punchFxFired = false
	local vaultFxFired = false
	local kick1FxFired = false
	local kick2FxFired = false
	local slamFxFired = false
	local renderConn: RBXScriptConnection

	renderConn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - cutStart
		local u = math.clamp(elapsed / total, 0, 1)

		for _, p in puppets do
			if p.Vanished or not p.Model.Parent or not p.Root.Parent then
				continue
			end
			if p.Kind == "VaultClone" then
				if u >= F.VaultPush then
					destroyPuppetWithSmoke(p)
				elseif u < 0.21 then
					local t = math.clamp((u - 0.05) / 0.16, 0, 1)
					p.Root.CFrame = vaultSpawnCF:Lerp(vaultReadyCF, easeOutCubic(t))
					local runPose = makeRunPose(elapsed)
					if t < 0.35 then
						lerpCloneJoints(p.Joints, CLONE_POSE_GUARD, runPose, easeOutCubic(t / 0.35))
					else
						applyCloneJointPose(p.Joints, runPose)
					end
				elseif u < 0.27 then
					local t = math.clamp((u - 0.21) / 0.06, 0, 1)
					p.Root.CFrame = vaultReadyCF
					lerpCloneJoints(p.Joints, makeRunPose(elapsed), CLONE_POSE_VAULT_STEP, easeOutCubic(t))
				else
					p.Root.CFrame = vaultReadyCF
					local absorbStart = F.VaultPush - 0.045
					if u >= absorbStart then
						local absorbT = math.clamp((u - absorbStart) / 0.045, 0, 1)
						lerpCloneJoints(p.Joints, CLONE_POSE_VAULT_STEP, CLONE_POSE_VAULT_ABSORB, easeOutCubic(absorbT))
					else
						applyCloneJointPose(p.Joints, CLONE_POSE_VAULT_STEP)
					end
				end
			elseif p.Kind == "BackKicker" then
				local slot = backSlots[p.Index]
				if u >= F.CloneKick2 + 0.07 then
					destroyPuppetWithSmoke(p)
				elseif u < 0.30 then
					p.Root.CFrame = slot.Spawn
					applyCloneJointPose(p.Joints, CLONE_POSE_GUARD)
				elseif u < F.CloneKick1 then
					local t = math.clamp((u - 0.30) / math.max(0.01, F.CloneKick1 - 0.30), 0, 1)
					p.Root.CFrame = slot.Spawn:Lerp(slot.Kick1, easeOutCubic(t))
					local runPose = makeRunPose(elapsed)
					if t < 0.22 then
						lerpCloneJoints(p.Joints, CLONE_POSE_GUARD, runPose, easeOutCubic(t / 0.22))
					elseif t < 0.56 then
						applyCloneJointPose(p.Joints, runPose)
					elseif t < 0.80 then
						lerpCloneJoints(p.Joints, runPose, CLONE_POSE_KICK_CHAMBER, easeOutCubic((t - 0.56) / 0.24))
					else
						lerpCloneJoints(p.Joints, CLONE_POSE_KICK_CHAMBER, CLONE_POSE_UPKICK, easeOutQuint((t - 0.80) / 0.20))
					end
				elseif u < F.CloneKick2 then
					local t = math.clamp((u - F.CloneKick1) / math.max(0.01, F.CloneKick2 - F.CloneKick1), 0, 1)
					local jumpArc = math.sin(t * math.pi) * 0.45
					p.Root.CFrame = slot.Kick1:Lerp(slot.Kick2, easeInOutCubic(t)) + Vector3.new(0, jumpArc, 0)
					if t < 0.48 then
						lerpCloneJoints(p.Joints, CLONE_POSE_UPKICK, CLONE_POSE_KICK_CHAMBER, easeInOutCubic(t / 0.48))
					else
						lerpCloneJoints(p.Joints, CLONE_POSE_KICK_CHAMBER, CLONE_POSE_UPKICK_ALT, easeOutQuint((t - 0.48) / 0.52))
					end
				else
					p.Root.CFrame = slot.Kick2
					applyCloneJointPose(p.Joints, CLONE_POSE_UPKICK_ALT)
				end
			end
		end

		if not punchFxFired and u >= F.PunchHit then
			punchFxFired = true
			local hitPos = (originCF * CFrame.new(0, 0.8, -4.4)).Position
			AnimeVFX.SpawnShockwaveRing(originCF * CFrame.new(0, 0.8, -4.4) * CFrame.Angles(math.rad(90), 0, 0), 0.8, 4.6, 0.45, accentCol, 0.20)
			AnimeVFX.SpawnSparkShards(hitPos, 8, CHAKRA_CORE, accentCol, 24, 0.45, 0.12)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, accentCol, 0.16)
			end
		end

		if not vaultFxFired and u >= F.VaultPush then
			vaultFxFired = true
			local vPos = (originCF * CFrame.new(0, 1.4, -5.8)).Position
			AnimeVFX.SpawnShockwaveRing(CFrame.new(vPos), 0.7, 5.2, 0.45, SMOKE_WHITE, 0.22)
		end

		if not kick1FxFired and u >= F.CloneKick1 then
			kick1FxFired = true
			local kPos = (originCF * CFrame.new(0, 1.8, -12.0)).Position
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 1.8, -12.0) * CFrame.Angles(0, 0, math.rad(72)), 1.2, 4.8, 155, 0.55, CHAKRA_CORE, accentCol, 0.20, 26)
			AnimeVFX.SpawnSparkShards(kPos, 8, CHAKRA_CORE, accentCol, 24, 0.45, 0.12)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, accentCol, 0.16)
			end
		end

		if not kick2FxFired and u >= F.CloneKick2 then
			kick2FxFired = true
			local kPos2 = (originCF * CFrame.new(0, 4.6, -12.0)).Position
			AnimeVFX.SpawnShockwaveRing(CFrame.new(kPos2), 1.0, 6.4, 0.65, accentCol, 0.22)
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 4.6, -11.8) * CFrame.Angles(0, 0, math.rad(88)), 1.4, 5.4, 175, 0.65, CHAKRA_CORE, accentCol, 0.22, 32)
			AnimeVFX.SpawnSparkShards(kPos2, 10, CHAKRA_CORE, accentCol, 28, 0.52, 0.14)
		end

		if not slamFxFired and u >= F.FinisherImpact then
			slamFxFired = true
			local slamPos = (originCF * CFrame.new(0, dropY - 2.65, -11.0)).Position
			AnimeVFX.PlayImpactFrame(accentCol, 0.085, true)
			AnimeVFX.FlashSpeedLines(accentCol, 0.38, 0.88)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, accentCol, 0.45)
			end

			AnimeVFX.SpawnCelBurst(slamPos + Vector3.new(0, 1.4, 0), 2.4, 14.0, CHAKRA_CORE, accentCol, 0.42, 20)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 1.8, 16.5, 1.35, accentCol, 0.38)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos + Vector3.new(0, 0.8, 0)), 1.4, 13.0, 1.05, SMOKE_WHITE, 0.34)

			-- Fumaça/poeira se espalhando e chão quebrando (padrão BlackDivider / GetsugaGround)
			AnimeVFX.SpawnDustBurst(slamPos, SMOKE_WHITE, 12)
			AnimeVFX.SpawnDustBurst(slamPos + Vector3.new(0, 0.4, 0), Color3.fromRGB(205, 198, 188), 10)
			AnimeVFX.SpawnGroundCrater(slamPos - Vector3.new(0, 0.35, 0), 10.5, 14)
			for r = 1, 8 do
				local ang = (r / 8) * math.pi * 2
				local rDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
				AnimeVFX.SpawnGroundCrack(slamPos + Vector3.new(0, 0.1, 0), rDir, 15.5, accentCol)
			end
			AnimeVFX.SpawnSparkShards(slamPos + Vector3.new(0, 1.2, 0), 12, CHAKRA_CORE, accentCol, 34, 0.65, 0.18)
		end

		if u >= 1 then
			renderConn:Disconnect()
			for _, p in puppets do
				if not p.Vanished and p.Model.Parent then
					p.Model:Destroy()
				end
			end
		end
	end)
end

function NarutoVFX.SpawnKyuubiFuryCutscene(attacker: Model, target: Model, originCF: CFrame, finisherTime: number)
	AnimeVFX.FlashCharacterRim(attacker, KYUUBI_RED, finisherTime + 0.3)
	AnimeVFX.SpawnFlameTongues(originCF.Position, 7, KYUUBI_CORE, KYUUBI_RED, 0.65, 8.0, 1.8)

	for _, tSlash in { 0.45, 0.80 } do
		task.delay(tSlash, function()
			if target.Parent then
				local p = (originCF * CFrame.new(0, 1.0, -3.2)).Position
				AnimeVFX.FlashCharacterRim(target, KYUUBI_RED, 0.22)
				AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 1.0, -3.0) * CFrame.Angles(0, 0, math.rad(if tSlash < 0.6 then 36 else -36)), 1.6, 6.0, 180, 0.85, KYUUBI_CORE, KYUUBI_RED, 0.22, 42)
				AnimeVFX.SpawnSparkShards(p, 10, KYUUBI_CORE, KYUUBI_RED, 28, 0.58, 0.12)
			end
		end)
	end

	task.delay(finisherTime, function()
		local slamPos = (originCF * CFrame.new(0, -1.6, -4.2)).Position
		AnimeVFX.PlayImpactFrame(KYUUBI_RED, 0.085, true)
		AnimeVFX.FlashSpeedLines(KYUUBI_RED, 0.38, 0.85)
		AnimeVFX.SpawnCelBurst(slamPos + Vector3.new(0, 1.4, 0), 2.8, 15.0, KYUUBI_CORE, KYUUBI_RED, 0.42, 22)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 2.0, 15.0, 1.25, KYUUBI_RED, 0.38)
		AnimeVFX.SpawnGroundCrater(slamPos, 7.6, 12)
		AnimeVFX.SpawnGroundCrack(originCF.Position, originCF.LookVector, 16.0, KYUUBI_RED)
		AnimeVFX.SpawnDustBurst(slamPos, nil, 8)
	end)
end

-- 4: Fūma Shuriken (Vento Demoníaco), Fumaça Densa, Disfarce de Shuriken e Kunai
local function createFuumaShurikenRig(parent: Instance, scale: number, isRedKyuubi: boolean?): (Model, Part)
	local s = scale or 1
	local model = Instance.new("Model")
	model.Name = "FuumaShurikenModel"

	local steelCol = Color3.fromRGB(218, 226, 240)
	local darkIron = Color3.fromRGB(36, 40, 52)
	local rivetCol = Color3.fromRGB(215, 178, 86)
	local trimCol = if isRedKyuubi then KYUUBI_RED else Color3.fromRGB(165, 225, 255)

	local hub = Instance.new("Part")
	hub.Name = "FuumaHub"
	hub.Shape = Enum.PartType.Cylinder
	hub.Size = Vector3.new(0.22 * s, 0.96 * s, 0.96 * s)
	hub.Color = darkIron
	hub.Material = Enum.Material.Metal
	hub.Transparency = 0
	hub.CanCollide = false
	hub.CanQuery = false
	hub.CanTouch = false
	hub.Massless = true
	hub.CastShadow = false
	hub.CFrame = CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(90))
	hub.Parent = model

	local function attachPart(name: string, size: Vector3, localCF: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape or Enum.PartType.Block
		p.Size = size
		p.Color = col
		p.Material = mat
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = hub.CFrame * localCF
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = hub
		w.Part1 = p
		w.Parent = p
		return p
	end

	-- Núcleo interno em anel + rebite central
	attachPart("CenterRivet", Vector3.new(0.28 * s, 0.42 * s, 0.42 * s), CFrame.identity, rivetCol, Enum.Material.Metal, Enum.PartType.Cylinder)

	-- 4 lâminas curvas em formato de moinho Fūma (rotacionadas de 90° em 90° no plano do disco)
	for i = 0, 3 do
		local ang = math.rad(i * 90)
		local dirCF = CFrame.Angles(ang, 0, 0) -- no hub rotacionado (0,0,90), X local aponta no eixo do cilindro (vertical Y)
		local spineCF = dirCF * CFrame.new(0, 1.38 * s, 0.24 * s) * CFrame.Angles(math.rad(-22), 0, 0)
		local edgeCF = dirCF * CFrame.new(0, 1.56 * s, 0.36 * s) * CFrame.Angles(math.rad(-26), 0, 0)
		local tipCF = dirCF * CFrame.new(0, 2.24 * s, 0.68 * s) * CFrame.Angles(math.rad(-42), 0, 0)
		attachPart("BladeSpine" .. i, Vector3.new(0.14 * s, 1.65 * s, 0.36 * s), spineCF, darkIron, Enum.Material.Metal)
		attachPart("BladeEdge" .. i, Vector3.new(0.08 * s, 1.85 * s, 0.16 * s), edgeCF, steelCol, Enum.Material.Metal)
		attachPart("BladeTip" .. i, Vector3.new(0.07 * s, 0.72 * s, 0.20 * s), tipCF, trimCol, Enum.Material.Neon)
	end

	model.PrimaryPart = hub
	model.Parent = parent
	return model, hub
end

-- Cortina de fumaça densa ao redor do corpo todo por ~0.85s impossibilitando enxergar a troca/invocação
function NarutoVFX.SpawnDenseSmokeScreen(character: Model, totalDuration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local dur = math.max(0.45, totalDuration)
	local folder = makeVFXFolder()
	local origin = root.Position

	type PuffNode = {
		Part: Part,
		Offset: Vector3,
		StartSize: number,
		FullSize: number,
		DriftDir: Vector3,
	}
	local puffs: { PuffNode } = {}
	local puffCount = 20
	for i = 1, puffCount do
		local theta = (i / puffCount) * math.pi * 2 + (i % 3) * 0.4
		local tierY = if i <= 7 then -1.4 elseif i <= 15 then 0.6 else 2.2
		local rad = if i % 4 == 0 then 0.6 else (1.4 + (i % 3) * 0.85)
		local offset = Vector3.new(math.cos(theta) * rad, tierY, math.sin(theta) * rad)
		local fullSz = 3.2 + (i % 4) * 0.75

		local puff = Instance.new("Part")
		puff.Name = "FuumaSmokePuff"
		puff.Shape = Enum.PartType.Ball
		puff.Size = Vector3.new(1.0, 1.0, 1.0)
		puff.Color = if i % 3 == 0 then Color3.fromRGB(214, 218, 228) elseif i % 2 == 0 then SMOKE_WHITE else Color3.fromRGB(228, 232, 240)
		puff.Material = Enum.Material.SmoothPlastic
		puff.Transparency = 0.04
		puff.Anchored = true
		puff.CanCollide = false
		puff.CanQuery = false
		puff.CanTouch = false
		puff.CastShadow = false
		puff.CFrame = CFrame.new(origin + offset * 0.3)
		puff.Parent = folder

		table.insert(puffs, {
			Part = puff,
			Offset = offset,
			StartSize = fullSz * 0.38,
			FullSize = fullSz,
			DriftDir = (offset + Vector3.new(0, 0.35, 0)).Unit,
		})
	end

	AnimeVFX.SpawnShockwaveRing(CFrame.new(origin - Vector3.new(0, 2.0, 0)), 1.0, 8.8, 0.8, SMOKE_WHITE, 0.28)
	CombatSFX.PlaySmokePoof(origin)

	local startClock = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / dur, 0, 1)
		local anchorPos = if root.Parent then root.Position else origin

		for _, n in puffs do
			if not n.Part.Parent then
				continue
			end
			if p < 0.14 then
				local u = easeOutCubic(p / 0.14)
				local sz = n.StartSize + (n.FullSize - n.StartSize) * u
				n.Part.Size = Vector3.new(sz, sz, sz)
				n.Part.CFrame = CFrame.new(anchorPos + n.Offset * (0.35 + 0.65 * u))
				n.Part.Transparency = 0.02
			elseif p < 0.74 then
				local breathe = math.sin(elapsed * 7 + n.Offset.X) * 0.18
				local sz = n.FullSize + breathe
				n.Part.Size = Vector3.new(sz, sz, sz)
				n.Part.CFrame = CFrame.new(anchorPos + n.Offset + n.DriftDir * ((p - 0.14) * 0.65))
				n.Part.Transparency = 0.02
			else
				local u = math.clamp((p - 0.74) / 0.26, 0, 1)
				local sz = n.FullSize * (1 + u * 0.55)
				n.Part.Size = Vector3.new(sz, sz, sz)
				n.Part.CFrame = CFrame.new(anchorPos + n.Offset + n.DriftDir * (0.39 + u * 4.2))
				n.Part.Transparency = 0.02 + u * 0.98
			end
		end

		if p >= 1 then
			conn:Disconnect()
			for _, n in puffs do
				if n.Part.Parent then
					n.Part:Destroy()
				end
			end
		end
	end)
end

-- Anexa a Fūma Shuriken na mão direita antes do arremesso
function NarutoVFX.AttachFuumaHand(character: Model, holdDuration: number, isRedKyuubi: boolean?)
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not hand then
		return
	end
	local model, hub = createFuumaShurikenRig(makeVFXFolder(), 0.88, isRedKyuubi)
	hub.Anchored = false
	hub.CFrame = hand.CFrame * CFrame.new(0, -0.5, 0) * CFrame.Angles(0, math.rad(90), math.rad(90))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = hub
	weld.Parent = hub

	Debris:AddItem(model, math.max(0.05, holdDuration))
end

local activeFuumaProjs: { [string]: { Model: Model, Hub: Part, Conn: RBXScriptConnection?, Done: boolean, IsRed: boolean } } = {}
local activeFuumaTransforms: {
	[Model]: {
		Model: Model,
		Hub: Part,
		Conn: RBXScriptConnection?,
		SavedParts: { { Part: BasePart, Trans: number } },
		SavedDecals: { { Decal: Decal, Trans: number } },
		Outline: Highlight?,
		OutlineWasEnabled: boolean,
	},
} = {}
local activeKunaiProjs: { [string]: { Model: Model, Core: BasePart, Entries: { AnimeVFX.WeaponRigEntry }, Trail: Trail, Conn: RBXScriptConnection?, Done: boolean, IsRed: boolean } } = {}

function NarutoVFX.StopFuumaProjectile(projId: string, hitPos: Vector3?)
	local st = activeFuumaProjs[projId]
	if not st or st.Done then
		return
	end
	st.Done = true
	activeFuumaProjs[projId] = nil
	if st.Conn then
		st.Conn:Disconnect()
		st.Conn = nil
	end
	local pPos = hitPos or (if st.Hub.Parent then st.Hub.Position else nil)
	if st.Model.Parent then
		st.Model:Destroy()
	end
	if pPos then
		local mainCol = if st.IsRed then KYUUBI_RED else CHAKRA_BLUE
		local coreCol = if st.IsRed then KYUUBI_CORE else SMOKE_WHITE
		AnimeVFX.SpawnCrescentSlash(CFrame.new(pPos) * CFrame.Angles(math.rad(18), math.random() * 6.28, math.rad(28)), 1.4, 5.2, 180, 0.65, coreCol, mainCol, 0.20, 42)
		AnimeVFX.SpawnSparkShards(pPos, 9, coreCol, Color3.fromRGB(220, 230, 245), 24, 0.42, 0)
	end
end

function NarutoVFX.SpawnFuumaProjectile(projId: string, startPos: Vector3, aimDir: Vector3, distance: number, duration: number, isRedKyuubi: boolean?)
	NarutoVFX.StopFuumaProjectile(projId, nil)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local model, hub = createFuumaShurikenRig(makeVFXFolder(), 1.0, isRedKyuubi)
	hub.Anchored = true

	local state = {
		Model = model,
		Hub = hub,
		Conn = nil :: RBXScriptConnection?,
		Done = false,
		IsRed = isRedKyuubi == true,
	}
	activeFuumaProjs[projId] = state

	local startClock = os.clock()
	local lastTrail = 0
	local baseRot = CFrame.lookAt(startPos, startPos + dir).Rotation
	state.Conn = RunService.RenderStepped:Connect(function()
		if state.Done then
			return
		end
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.05, duration), 0, 1)
		local pos = startPos + dir * (distance * p)
		local spinAngle = elapsed * math.rad(1550)
		-- Disco girando em plano horizontal inclinado voando no ar
		hub.CFrame = CFrame.new(pos) * baseRot * CFrame.Angles(0, 0, math.rad(14)) * CFrame.Angles(0, spinAngle, math.rad(90))

		if (os.clock() - lastTrail) >= 0.055 then
			lastTrail = os.clock()
			AnimeVFX.SpawnCrescentSlash(
				CFrame.new(pos) * baseRot * CFrame.Angles(0, spinAngle * 0.5, math.rad(14)),
				2.0,
				3.4,
				200,
				0.34,
				SMOKE_WHITE,
				if state.IsRed then KYUUBI_RED else CHAKRA_CORE,
				0.12,
				34
			)
		end

		if p >= 1 then
			NarutoVFX.StopFuumaProjectile(projId, nil)
		end
	end)
end

-- Cola a Fūma Shuriken normal girando no torso do inimigo durante 0.5s aplicando cortes contínuos
function NarutoVFX.StickFuumaProjectile(projId: string, target: Model, aimDir: Vector3, duration: number, isRedKyuubi: boolean?)
	local st = activeFuumaProjs[projId]
	if st then
		if st.Conn then
			st.Conn:Disconnect()
			st.Conn = nil
		end
	else
		local model, hub = createFuumaShurikenRig(makeVFXFolder(), 1.0, isRedKyuubi)
		hub.Anchored = true
		st = {
			Model = model,
			Hub = hub,
			Conn = nil,
			Done = false,
			IsRed = isRedKyuubi == true,
		}
		activeFuumaProjs[projId] = st
	end

	local s = st :: { Model: Model, Hub: Part, Conn: RBXScriptConnection?, Done: boolean, IsRed: boolean }
	s.Done = false
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local baseRot = CFrame.lookAt(Vector3.zero, dir).Rotation
	local startClock = os.clock()

	s.Conn = RunService.RenderStepped:Connect(function()
		if s.Done then
			return
		end
		local elapsed = os.clock() - startClock
		local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if elapsed >= duration or not target.Parent or not tRoot or not s.Hub.Parent then
			NarutoVFX.StopFuumaProjectile(projId, if tRoot then tRoot.Position else nil)
			return
		end
		local spinAngle = elapsed * math.rad(2200)
		local stickPos = tRoot.Position - dir * 1.15 + Vector3.new(0, 0.35, 0)
		s.Hub.CFrame = CFrame.new(stickPos) * baseRot * CFrame.Angles(0, 0, math.rad(14)) * CFrame.Angles(0, spinAngle, math.rad(90))
	end)
end

function NarutoVFX.SpawnFuumaGrindBurst(target: Model, aimDir: Vector3, isRedKyuubi: boolean?)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else torso.CFrame.LookVector
	local pos = torso.Position - dir * 0.75
	local red = isRedKyuubi == true
	local mainCol = if red then KYUUBI_RED else CHAKRA_BLUE
	local coreCol = if red then KYUUBI_CORE else SMOKE_WHITE
	local tiltRot = CFrame.Angles((math.random() - 0.5) * 1.1, math.random() * math.pi * 2, (math.random() - 0.5) * 1.1)
	AnimeVFX.SpawnCrescentSlash(CFrame.new(pos) * tiltRot, 1.3, 4.1, 190, 0.45, coreCol, mainCol, 0.14, 38)
	AnimeVFX.SpawnSparkShards(pos, 5, coreCol, Color3.fromRGB(220, 232, 245), 22, 0.28, 0)
end

-- Esconde o corpo do Naruto enquanto transformado em Fūma Shuriken gigante giratória e revela com fumaça ao voltar
function NarutoVFX.SetFuumaTransformed(character: Model, active: boolean, isRedKyuubi: boolean?, playSmoke: boolean?)
	local existing = activeFuumaTransforms[character]
	if not active then
		if existing then
			activeFuumaTransforms[character] = nil
			if existing.Conn then
				existing.Conn:Disconnect()
				existing.Conn = nil
			end
			if existing.Model.Parent then
				existing.Model:Destroy()
			end
			for _, rec in existing.SavedParts do
				if rec.Part.Parent then
					rec.Part.Transparency = rec.Trans
				end
			end
			for _, rec in existing.SavedDecals do
				if rec.Decal.Parent then
					rec.Decal.Transparency = rec.Trans
				end
			end
			if existing.Outline and existing.Outline.Parent then
				existing.Outline.Enabled = existing.OutlineWasEnabled
			end
		end
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if playSmoke ~= false and root then
			NarutoVFX.SpawnSmokePoof(root.Position, 1.35)
			CombatSFX.PlaySmokePoof(root.Position)
		end
		return
	end

	if existing then
		NarutoVFX.SetFuumaTransformed(character, false, isRedKyuubi, false)
	end

	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local savedParts: { { Part: BasePart, Trans: number } } = {}
	local savedDecals = {}
	local outline: Highlight? = nil
	local outlineWasEnabled = true
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(savedParts, { Part = d, Trans = d.Transparency })
			d.Transparency = 1
		elseif d:IsA("Decal") then
			table.insert(savedDecals, { Decal = d, Trans = d.Transparency })
			d.Transparency = 1
		elseif d:IsA("Highlight") and (d.Name == "AnimeCelOutline" or d.Name == "CelOutline") then
			outline = d
			outlineWasEnabled = d.Enabled
			d.Enabled = false
		end
	end

	local red = isRedKyuubi == true
	local model, hub = createFuumaShurikenRig(makeVFXFolder(), 1.08, red)
	hub.Anchored = true

	local state = {
		Model = model,
		Hub = hub,
		Conn = nil :: RBXScriptConnection?,
		SavedParts = savedParts,
		SavedDecals = savedDecals,
		Outline = outline,
		OutlineWasEnabled = outlineWasEnabled,
	}
	activeFuumaTransforms[character] = state

	local startClock = os.clock()
	local lastTrail = 0
	state.Conn = RunService.RenderStepped:Connect(function()
		if not character.Parent or not root.Parent then
			NarutoVFX.SetFuumaTransformed(character, false, red, false)
			return
		end
		local elapsed = os.clock() - startClock
		local spinAngle = elapsed * math.rad(1650)
		hub.CFrame = root.CFrame * CFrame.Angles(0, 0, math.rad(14)) * CFrame.Angles(0, spinAngle, math.rad(90))
		if (os.clock() - lastTrail) >= 0.05 then
			lastTrail = os.clock()
			AnimeVFX.SpawnCrescentSlash(
				CFrame.new(root.Position) * root.CFrame.Rotation * CFrame.Angles(0, spinAngle * 0.5, math.rad(14)),
				2.1,
				3.6,
				200,
				0.36,
				SMOKE_WHITE,
				if red then KYUUBI_RED else CHAKRA_CORE,
				0.13,
				36
			)
		end
	end)
end

function NarutoVFX.StopKunaiProjectile(projId: string, hitPos: Vector3?)
	local st = activeKunaiProjs[projId]
	if not st or st.Done then
		return
	end
	st.Done = true
	activeKunaiProjs[projId] = nil
	if st.Conn then
		st.Conn:Disconnect()
		st.Conn = nil
	end
	local pPos = hitPos or (if st.Core and st.Core.Parent then st.Core.Position else nil)
	if st.Trail and st.Trail.Parent then
		st.Trail.Enabled = false
	end
	if st.Entries then
		for _, e in st.Entries do
			if e.Part.Parent then
				e.Part.Transparency = 1
			end
		end
	end
	if st.Model and st.Model.Parent then
		game:GetService("Debris"):AddItem(st.Model, 0.18)
	end
	if pPos then
		local mainCol = if st.IsRed then KYUUBI_RED else CHAKRA_BLUE
		AnimeVFX.SpawnSparkShards(pPos, 6, SMOKE_WHITE, mainCol, 22, 0.28, 0)
	end
end

function NarutoVFX.SpawnKunaiProjectile(projId: string, startPos: Vector3, aimDir: Vector3, distance: number, duration: number, isRedKyuubi: boolean?)
	NarutoVFX.StopKunaiProjectile(projId, nil)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local baseRot = CFrame.lookAt(startPos, startPos + dir).Rotation
	local initCF = CFrame.new(startPos) * baseRot
	local trailHead = if isRedKyuubi then KYUUBI_CORE else Color3.fromRGB(236, 242, 250)
	local trailTail = if isRedKyuubi then KYUUBI_RED else Color3.fromRGB(165, 200, 232)
	local model, core, entries, trail = AnimeVFX.CreateAnimeKunaiRig(makeVFXFolder(), initCF, trailHead, trailTail)

	local state = {
		Model = model,
		Core = core,
		Entries = entries,
		Trail = trail,
		Conn = nil :: RBXScriptConnection?,
		Done = false,
		IsRed = isRedKyuubi == true,
	}
	activeKunaiProjs[projId] = state

	local startClock = os.clock()
	state.Conn = RunService.RenderStepped:Connect(function()
		if state.Done then
			return
		end
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.04, duration), 0, 1)
		local pos = startPos + dir * (distance * p)
		local rootCF = CFrame.new(pos) * baseRot * CFrame.Angles(0, 0, elapsed * math.rad(720))
		for _, e in entries do
			if e.Part.Parent then
				e.Part.CFrame = rootCF * e.Offset
			end
		end
		if p >= 1 then
			NarutoVFX.StopKunaiProjectile(projId, nil)
		end
	end)
end

-- =========================================================================
-- VFX SKILLSET TRANSFORMADO DA KURAMA (MANTO DE 1 CAUDA)
-- =========================================================================

local function evalBezierVfx(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local u = math.clamp(t, 0, 1)
	local inv = 1 - u
	return p0 * (inv * inv * inv)
		+ p1 * (3 * inv * inv * u)
		+ p2 * (3 * inv * u * u)
		+ p3 * (u * u * u)
end

local function makeKyuubiPawRig(folder: Folder, hasRasengan: boolean?): (Part, Part?, Part?, Part?, { Part })
	local palm = Instance.new("Part")
	palm.Name = "KuramaWhipPalm"
	palm.Shape = Enum.PartType.Ball
	palm.Size = Vector3.new(2.3, 1.9, 2.5)
	palm.Color = KYUUBI_RED
	palm.Material = Enum.Material.Neon
	palm.Transparency = 0.25
	palm.Anchored = true
	palm.CanCollide = false
	palm.CanQuery = false
	palm.CanTouch = false
	palm.CastShadow = false
	palm.Parent = folder

	local claws: { Part } = {}
	if not hasRasengan then
		for i = 1, 4 do
			local c = Instance.new("WedgePart")
			c.Name = "KuramaWhipClaw" .. tostring(i)
			c.Size = Vector3.new(0.28, 0.36, 1.85)
			c.Color = KYUUBI_CORE
			c.Material = Enum.Material.Neon
			c.Transparency = 0.08
			c.Anchored = true
			c.CanCollide = false
			c.CanQuery = false
			c.CanTouch = false
			c.CastShadow = false
			c.Parent = folder
			table.insert(claws, c)
		end
		return palm, nil, nil, nil, claws
	end

	local rCore = Instance.new("Part")
	rCore.Name = "KuramaWhipRasenganCore"
	rCore.Shape = Enum.PartType.Ball
	rCore.Size = Vector3.new(1.38, 1.38, 1.38)
	rCore.Color = RASENGAN_KURAMA_CORE
	rCore.Material = Enum.Material.Neon
	rCore.Transparency = 0.06
	rCore.Anchored = true
	rCore.CanCollide = false
	rCore.CanQuery = false
	rCore.CanTouch = false
	rCore.CastShadow = false
	rCore.Parent = folder

	local rShell = Instance.new("Part")
	rShell.Name = "KuramaWhipRasenganShell"
	rShell.Shape = Enum.PartType.Ball
	rShell.Size = Vector3.new(2.05, 2.05, 2.05)
	rShell.Color = RASENGAN_KURAMA_PURPLE
	rShell.Material = Enum.Material.Neon
	rShell.Transparency = 0.30
	rShell.Anchored = true
	rShell.CanCollide = false
	rShell.CanQuery = false
	rShell.CanTouch = false
	rShell.CastShadow = false
	rShell.Parent = folder

	local rMantle = Instance.new("Part")
	rMantle.Name = "KuramaWhipRasenganMantle"
	rMantle.Shape = Enum.PartType.Ball
	rMantle.Size = Vector3.new(2.72, 2.72, 2.72)
	rMantle.Color = KYUUBI_RED
	rMantle.Material = Enum.Material.Neon
	rMantle.Transparency = 0.50
	rMantle.Anchored = true
	rMantle.CanCollide = false
	rMantle.CanQuery = false
	rMantle.CanTouch = false
	rMantle.CastShadow = false
	rMantle.Parent = folder

	return palm, rCore, rShell, rMantle, claws
end

-- [1] Kurama: Braço de Chakra Extensível articulado (com garra gigante ou Rasengan azul-arroxeado+vermelho na ponta)
function NarutoVFX.SpawnKuramaWhipStretch(opts: { [string]: any })
	local character = opts.Character :: Model?
	if not character then
		return
	end
	local vfxFolder = makeVFXFolder()
	local startPos = (opts.StartPos :: Vector3?) or Vector3.zero
	local endPos = (opts.EndPos :: Vector3?) or (startPos + Vector3.new(0, 0, -32))
	local ctrl1 = (opts.Ctrl1 :: Vector3?) or startPos:Lerp(endPos, 0.33)
	local ctrl2 = (opts.Ctrl2 :: Vector3?) or startPos:Lerp(endPos, 0.66)
	local target = opts.Target :: Model?
	local windup = (opts.Windup :: number?) or 0.16
	local extendDur = (opts.ExtendDur :: number?) or 0.24
	local retractDur = (opts.RetractDur :: number?) or 0.20
	local hasRasengan = opts.HasRasengan == true

	local segCount = 14
	local cores: { Part } = {}
	local sheaths: { Part } = {}
	for i = 1, segCount do
		local c = Instance.new("Part")
		c.Name = "KuramaWhipCore" .. tostring(i)
		c.Shape = Enum.PartType.Block
		c.Color = KYUUBI_CORE
		c.Material = Enum.Material.Neon
		c.Transparency = 0.14
		c.Anchored = true
		c.CanCollide = false
		c.CanQuery = false
		c.CanTouch = false
		c.CastShadow = false
		c.Parent = vfxFolder
		table.insert(cores, c)

		local s = Instance.new("Part")
		s.Name = "KuramaWhipSheath" .. tostring(i)
		s.Shape = Enum.PartType.Block
		s.Color = KYUUBI_RED
		s.Material = Enum.Material.Neon
		s.Transparency = 0.44
		s.Anchored = true
		s.CanCollide = false
		s.CanQuery = false
		s.CanTouch = false
		s.CastShadow = false
		s.Parent = vfxFolder
		table.insert(sheaths, s)
	end

	local palm, rCore, rShell, rMantle, claws = makeKyuubiPawRig(vfxFolder, hasRasengan)
	local t0 = os.clock()
	local lastBubble = 0
	local totalT = windup + extendDur + 0.10 + retractDur
	local conn: RBXScriptConnection

	local function destroyAll()
		for _, p in cores do
			if p.Parent then
				p:Destroy()
			end
		end
		for _, p in sheaths do
			if p.Parent then
				p:Destroy()
			end
		end
		if palm.Parent then
			palm:Destroy()
		end
		if rCore and rCore.Parent then
			rCore:Destroy()
		end
		if rShell and rShell.Parent then
			rShell:Destroy()
		end
		if rMantle and rMantle.Parent then
			rMantle:Destroy()
		end
		for _, c in claws do
			if c.Parent then
				c:Destroy()
			end
		end
	end

	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local elapsed = now - t0
		if elapsed >= totalT or not character.Parent then
			conn:Disconnect()
			destroyAll()
			return
		end

		local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm") or character:FindFirstChild("UpperTorso")) :: BasePart?
		local liveStart = if hand and hand.Parent then hand.Position else startPos
		local liveEnd = endPos
		if target and target.Parent then
			local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
			if tRoot and (tRoot.Position - liveStart).Magnitude <= 50 then
				liveEnd = tRoot.Position
			end
		end

		local reachFrac = 0.06
		local fade = 0
		if elapsed < windup then
			reachFrac = 0.06 + 0.08 * (elapsed / math.max(0.04, windup))
		elseif elapsed < (windup + extendDur) then
			reachFrac = math.max(0.10, easeOutCubic((elapsed - windup) / math.max(0.04, extendDur)))
		elseif elapsed < (windup + extendDur + 0.10) then
			reachFrac = 1.0
		else
			local rLin = math.clamp((elapsed - windup - extendDur - 0.10) / math.max(0.04, retractDur), 0, 1)
			reachFrac = math.max(0.02, 1 - easeOutCubic(rLin))
			fade = rLin
		end

		local tipPos = liveStart
		for i = 1, segCount do
			local f0 = ((i - 1) / segCount) * reachFrac
			local f1 = (i / segCount) * reachFrac
			local wobble = math.sin(now * 26 + i * 0.65) * 0.28 * reachFrac
			local perp = (liveEnd - liveStart):Cross(Vector3.new(0, 1, 0))
			local sideVec = if perp.Magnitude > 0.05 then perp.Unit * wobble else Vector3.zero
			local pA = evalBezierVfx(liveStart, ctrl1, ctrl2, liveEnd, f0) + sideVec
			local pB = evalBezierVfx(liveStart, ctrl1, ctrl2, liveEnd, f1) + sideVec
			if i == segCount then
				tipPos = pB
			end
			local diff = pB - pA
			local segLen = math.max(0.45, diff.Magnitude + 0.25)
			local dir = if diff.Magnitude > 0.02 then diff.Unit else Vector3.new(0, 0, -1)
			local segCF = CFrame.lookAt(pA:Lerp(pB, 0.5), pA:Lerp(pB, 0.5) + dir)
			local taper = 0.78 + (i / segCount) * 0.42
			cores[i].Size = Vector3.new(0.75 * taper, 0.75 * taper, segLen)
			cores[i].CFrame = segCF
			cores[i].Transparency = 0.14 + 0.86 * fade

			sheaths[i].Size = Vector3.new(1.42 * taper, 1.42 * taper, segLen + 0.16)
			sheaths[i].CFrame = segCF
			sheaths[i].Transparency = 0.44 + 0.56 * fade
		end

		local tipDir = if (liveEnd - tipPos).Magnitude > 0.05 then (liveEnd - tipPos).Unit else (liveEnd - liveStart).Unit
		local palmCF = CFrame.lookAt(tipPos, tipPos + tipDir)
		palm.CFrame = palmCF
		palm.Transparency = 0.25 + 0.75 * fade
		if hasRasengan and rCore and rShell and rMantle then
			local orbPos = tipPos + tipDir * 1.15
			local pulse = 1 + math.sin(now * 28) * 0.08
			rCore.CFrame = CFrame.new(orbPos)
			rShell.CFrame = CFrame.new(orbPos) * CFrame.Angles(now * 9, now * 6, 0)
			rMantle.CFrame = CFrame.new(orbPos)
			rShell.Size = Vector3.new(2.05, 2.05, 2.05) * pulse
			rMantle.Size = Vector3.new(2.72, 2.72, 2.72) * pulse
			rCore.Transparency = 0.06 + 0.94 * fade
			rShell.Transparency = 0.30 + 0.70 * fade
			rMantle.Transparency = 0.50 + 0.50 * fade
		else
			for idx, c in claws do
				local cx = ((idx - 2.5) / 1.5) * 0.78
				c.CFrame = palmCF * CFrame.new(cx, -0.08, -1.45) * CFrame.Angles(math.rad(-10), math.rad(cx * -14), 0)
				c.Transparency = 0.08 + 0.92 * fade
			end
		end

		if (now - lastBubble) >= 0.045 and reachFrac > 0.15 then
			lastBubble = now
			emitKuramaBubble(tipPos, 2.2, 0.85)
			if hasRasengan then
				AnimeVFX.SpawnLightningArcs(tipPos + tipDir * 1.15, 2, RASENGAN_KURAMA_CORE, RASENGAN_KURAMA_PURPLE, 2.4, 0.08, 0.10)
			end
		end
	end)
end

function NarutoVFX.SpawnKuramaWhipHit(hitPos: Vector3, hasRasengan: boolean?)
	if hasRasengan then
		AnimeVFX.SpawnCelBurst(hitPos, 2.2, 9.6, RASENGAN_KURAMA_CORE, RASENGAN_KURAMA_PURPLE, 0.30, 14)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(hitPos), 1.4, 14.5, 1.35, KYUUBI_RED, 0.32)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(hitPos) * CFrame.Angles(math.rad(65), 0, math.rad(22)), 1.0, 11.2, 0.9, RASENGAN_KURAMA_PURPLE, 0.28)
		AnimeVFX.SpawnSparkShards(hitPos, 14, RASENGAN_KURAMA_CORE, KYUUBI_RED, 42, 0.42, 0.10)
	else
		AnimeVFX.SpawnCelBurst(hitPos, 1.4, 7.2, KYUUBI_CORE, KYUUBI_RED, 0.24, 12)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(hitPos), 1.0, 10.2, 0.95, KYUUBI_RED, 0.26)
		AnimeVFX.SpawnSparkShards(hitPos, 12, KYUUBI_CORE, KYUUBI_RED, 34, 0.36, 0.08)
	end
	emitKuramaBubble(hitPos, 4.5, 1.25)
end

-- [2] Kurama: Onda subterrânea de energia e rachaduras até os pés do alvo
function NarutoVFX.SpawnKuramaUnderground(opts: { [string]: any })
	local startPos = (opts.StartPos :: Vector3?) or Vector3.zero
	local endPos = (opts.EndPos :: Vector3?) or (startPos + Vector3.new(0, 0, -28))
	local target = opts.Target :: Model?
	local windup = (opts.Windup :: number?) or 0.20
	local travelDur = (opts.TravelDur :: number?) or 0.32

	AnimeVFX.SpawnGroundCrater(startPos, 3.8, 5)
	AnimeVFX.SpawnDustBurst(startPos + Vector3.new(0, 0.5, 0), KYUUBI_ORANGE, 7)

	task.delay(windup, function()
		local t0 = os.clock()
		local lastStep = 0
		local prevPos = startPos
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local now = os.clock()
			local p = math.clamp((now - t0) / math.max(0.05, travelDur), 0, 1)
			local liveEnd = endPos
			if target and target.Parent then
				local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
				if tRoot then
					liveEnd = Vector3.new(tRoot.Position.X, endPos.Y, tRoot.Position.Z)
				end
			end
			local curPos = startPos:Lerp(liveEnd, easeOutCubic(p))
			if (now - lastStep) >= 0.05 then
				lastStep = now
				local segDir = if (curPos - prevPos).Magnitude > 0.1 then (curPos - prevPos).Unit else (liveEnd - startPos).Unit
				AnimeVFX.SpawnGroundCrack(curPos, segDir, 5.2, KYUUBI_RED)
				AnimeVFX.SpawnDustBurst(curPos + Vector3.new(0, 0.4, 0), FOX_ORANGE, 4)
				emitKuramaBubble(curPos + Vector3.new(0, 0.9, 0), 2.0, 0.9)
				prevPos = curPos
			end
			if p >= 1 then
				conn:Disconnect()
			end
		end)
	end)
end

-- [2] Kurama: Garra gigante irrompe do solo agarrando e puxando o oponente
function NarutoVFX.SpawnKuramaUndergroundGrabHit(opts: { [string]: any })
	local character = opts.Character :: Model?
	local target = opts.Target :: Model?
	local burstPos = (opts.BurstPos :: Vector3?) or Vector3.zero
	local pullDur = (opts.PullDur :: number?) or 0.24

	AnimeVFX.SpawnGroundCrater(burstPos, 6.2, 8)
	AnimeVFX.SpawnDustBurst(burstPos + Vector3.new(0, 0.9, 0), KYUUBI_ORANGE, 9)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(burstPos + Vector3.new(0, 0.4, 0)), 1.5, 11.5, 1.1, KYUUBI_RED, 0.28)
	AnimeVFX.SpawnCelBurst(burstPos + Vector3.new(0, 2.2, 0), 1.8, 7.6, KYUUBI_CORE, KYUUBI_RED, 0.24, 12)

	local vfxFolder = makeVFXFolder()
	local col = Instance.new("Part")
	col.Name = "KuramaEarthArm"
	col.Shape = Enum.PartType.Cylinder
	col.Color = KYUUBI_RED
	col.Material = Enum.Material.Neon
	col.Transparency = 0.34
	col.Anchored = true
	col.CanCollide = false
	col.CanQuery = false
	col.CanTouch = false
	col.CastShadow = false
	col.Size = Vector3.new(7.5, 2.6, 2.6)
	col.CFrame = CFrame.new(burstPos + Vector3.new(0, 3.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	col.Parent = vfxFolder

	local palm, _, _, _, claws = makeKyuubiPawRig(vfxFolder, false)
	palm.Size = Vector3.new(3.4, 2.6, 3.4)
	for _, c in claws do
		c.Size = Vector3.new(0.45, 0.55, 2.45)
	end

	local t0 = os.clock()
	local totalT = pullDur + 0.26
	local lastTrail = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local elapsed = now - t0
		local fade = math.clamp((elapsed - pullDur) / 0.26, 0, 1)
		local rise = math.min(1, elapsed / 0.12)
		local palmPos = burstPos + Vector3.new(0, 1.2 + rise * 4.8, 0)
		local pullDir = Vector3.new(0, 1, 0)

		if target and target.Parent then
			local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
			if tRoot and elapsed <= pullDur + 0.12 then
				palmPos = tRoot.Position
				if character and character.Parent then
					local cRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
					if cRoot then
						local toC = cRoot.Position - palmPos
						if toC.Magnitude > 0.2 then
							pullDir = toC.Unit
						end
					end
				end
			end
		end

		col.Transparency = 0.34 + 0.66 * fade
		local mid = burstPos:Lerp(palmPos, 0.5)
		local span = math.max(2.0, (palmPos - burstPos).Magnitude)
		col.Size = Vector3.new(span, 2.4, 2.4)
		col.CFrame = CFrame.lookAt(mid, palmPos) * CFrame.Angles(0, math.rad(90), 0)

		local pCF = CFrame.lookAt(palmPos, palmPos + pullDir)
		palm.CFrame = pCF
		palm.Transparency = 0.28 + 0.72 * fade
		for idx, c in claws do
			local cx = ((idx - 2.5) / 1.5) * 0.95
			c.CFrame = pCF * CFrame.new(cx, -0.1, -1.65) * CFrame.Angles(math.rad(-22), math.rad(cx * -18), 0)
			c.Transparency = 0.10 + 0.90 * fade
		end

		if (now - lastTrail) >= 0.04 and elapsed < pullDur then
			lastTrail = now
			emitKuramaBubble(palmPos, 2.6, 0.9)
		end

		if elapsed >= totalT then
			conn:Disconnect()
			if col.Parent then
				col:Destroy()
			end
			if palm.Parent then
				palm:Destroy()
			end
			for _, c in claws do
				if c.Parent then
					c:Destroy()
				end
			end
		end
	end)
end

function NarutoVFX.SpawnKuramaUndergroundBurst(pos: Vector3, dir: Vector3)
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	local fwd = if flatDir.Magnitude > 0.05 then flatDir.Unit else Vector3.new(0, 0, -1)
	AnimeVFX.SpawnCelBurst(pos, 1.8, 8.8, KYUUBI_CORE, KYUUBI_RED, 0.26, 14)
	AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(pos, pos + fwd) * CFrame.Angles(math.rad(90), 0, 0), 1.0, 12.2, 1.1, KYUUBI_RED, 0.28)
	AnimeVFX.SpawnFlameWedgeBurst(CFrame.lookAt(pos, pos + fwd), 12, KYUUBI_CORE, KYUUBI_RED, 0.30, 8.5)
	AnimeVFX.SpawnSparkShards(pos, 14, KYUUBI_CORE, KYUUBI_RED, 42, 0.36, 0.08)
	emitKuramaBubble(pos, 4.2, 1.2)
end

-- [4] Kurama: Dash explosivo com onda radial + poeira sob os pés + linhas de velocidade
function NarutoVFX.SpawnKuramaRushDash(character: Model, duration: number, _burstTime: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local feetPos = root.Position - Vector3.new(0, 2.7, 0)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(feetPos), 1.4, 13.5, 1.15, KYUUBI_RED, 0.26)
	AnimeVFX.SpawnDustBurst(feetPos, Color3.fromRGB(220, 185, 160), 9)
	AnimeVFX.SpawnSparkShards(root.Position, 10, KYUUBI_CORE, KYUUBI_RED, 30, 0.28, 0.06)

	local t0 = os.clock()
	local lastEmit = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local elapsed = now - t0
		if elapsed >= duration or not character.Parent or not root.Parent then
			conn:Disconnect()
			return
		end
		if (now - lastEmit) >= 0.045 then
			lastEmit = now
			local fwd = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			local uFwd = if fwd.Magnitude > 0.05 then fwd.Unit else Vector3.new(0, 0, -1)
			local footNow = root.Position - Vector3.new(0, 2.6, 0)
			AnimeVFX.SpawnDustBurst(footNow, FOX_ORANGE, 3)
			AnimeVFX.SpawnGroundCrack(footNow, -uFwd, 3.2, KYUUBI_RED)
			emitKuramaBubble(root.Position - uFwd * 1.4, 2.2, 0.8)
		end
	end)
end

-- [4] Kurama Cutscene: 2 impactos secos nos socos + explosão vermelha na joelhada ascendente
function NarutoVFX.SpawnKuramaRushCutscene(attacker: Model, target: Model, originCF: CFrame, totalDuration: number)
	local total = math.max(0.4, totalDuration)
	local F = GrabPaths.KuramaRushFractions
	local tPunch1 = total * F.Punch1
	local tPunch2 = total * F.Punch2
	local tKnee = total * F.KneeFinisher

	task.delay(tPunch1, function()
		if target.Parent then
			local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
			if tRoot then
				local p = tRoot.Position + Vector3.new(0, -0.15, 0)
				AnimeVFX.SpawnCelBurst(p, 1.1, 5.2, KYUUBI_CORE, KYUUBI_RED, 0.16, 8)
				AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(p, p + originCF.LookVector) * CFrame.Angles(math.rad(90), 0, 0), 0.7, 5.8, 0.65, KYUUBI_CORE, 0.16)
			end
		end
	end)

	task.delay(tPunch2, function()
		if target.Parent then
			local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
			if tRoot then
				local p = tRoot.Position + Vector3.new(0, 0.45, 0)
				AnimeVFX.SpawnCelBurst(p, 1.2, 5.8, KYUUBI_CORE, KYUUBI_RED, 0.16, 10)
				AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(p, p + originCF.LookVector) * CFrame.Angles(math.rad(90), 0, 0), 0.8, 6.4, 0.70, KYUUBI_RED, 0.18)
			end
		end
	end)

	task.delay(tKnee, function()
		if attacker.Parent and target.Parent then
			local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hitP = if tRoot then tRoot.Position else (originCF * CFrame.new(0, 0.6, -4.4)).Position
			AnimeVFX.SpawnCelBurst(hitP, 2.0, 9.5, KYUUBI_CORE, KYUUBI_RED, 0.28, 14)
			AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(hitP, hitP + originCF.LookVector) * CFrame.Angles(math.rad(68), 0, 0), 1.2, 13.8, 1.25, KYUUBI_RED, 0.28)
			AnimeVFX.SpawnCrescentSlash(CFrame.lookAt(hitP, hitP + originCF.LookVector) * CFrame.Angles(0, 0, math.rad(90)), 1.6, 7.2, 150, 0.45, KYUUBI_CORE, KYUUBI_RED, 0.22, 34)
			AnimeVFX.SpawnSparkShards(hitP, 16, KYUUBI_CORE, KYUUBI_RED, 44, 0.40, 0.10)
			emitKuramaBubble(hitP, 4.5, 1.3)
		end
	end)
end

-- [4] Kurama Vítima Arremessada: rastro aéreo + quicando/deslizando na superfície ao cair
function NarutoVFX.SpawnKuramaKneeBounce(target: Model, direction: Vector3, duration: number)
	local t0 = os.clock()
	local lastEmit = 0
	local flatDir = Vector3.new(direction.X, 0, direction.Z)
	local fwd = if flatDir.Magnitude > 0.05 then flatDir.Unit else Vector3.new(0, 0, -1)
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local elapsed = now - t0
		if elapsed >= duration or not target.Parent then
			conn:Disconnect()
			return
		end
		local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not tRoot then
			conn:Disconnect()
			return
		end
		if (now - lastEmit) >= 0.06 then
			lastEmit = now
			local ray = Workspace:Raycast(tRoot.Position, Vector3.new(0, -4.4, 0))
			if ray then
				AnimeVFX.SpawnDustBurst(ray.Position + Vector3.new(0, 0.35, 0), Color3.fromRGB(215, 200, 185), 5)
				AnimeVFX.SpawnGroundCrack(ray.Position, fwd, 4.2, KYUUBI_RED)
			else
				AnimeVFX.SpawnShockwaveRing(CFrame.new(tRoot.Position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), 0.8, 3.2, 0.35, KYUUBI_RED, 0.14)
			end
		end
	end)
end

-- [R] Kurama: Rugido feroz com ondas sônicas carmesim em expansão radial
function NarutoVFX.SpawnKuramaRoarWave(origin: Vector3, radius: number, windup: number)
	task.delay(math.max(0.05, windup), function()
		AnimeVFX.SpawnCelBurst(origin + Vector3.new(0, 1.4, 0), 2.4, radius * 0.72, KYUUBI_CORE, KYUUBI_RED, 0.36, 16)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(origin - Vector3.new(0, 2.2, 0)), 2.2, radius * 2.15, 1.5, KYUUBI_RED, 0.38)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(origin + Vector3.new(0, 0.8, 0)) * CFrame.Angles(math.rad(68), math.rad(15), 0), 1.8, radius * 1.9, 1.15, KYUUBI_CORE, 0.32)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(origin + Vector3.new(0, 0.8, 0)) * CFrame.Angles(math.rad(-68), math.rad(-15), 0), 1.8, radius * 1.9, 1.15, KYUUBI_ORANGE, 0.32)
		AnimeVFX.SpawnFlameWedgeBurst(CFrame.new(origin), 16, KYUUBI_CORE, KYUUBI_RED, 0.38, radius * 0.68)
		AnimeVFX.SpawnSparkShards(origin + Vector3.new(0, 1.2, 0), 18, KYUUBI_CORE, KYUUBI_RED, 48, 0.45, 0.12)
		emitKuramaBubble(origin + Vector3.new(0, 1.8, 0), 8.0, 1.65)
	end)
end

return NarutoVFX
