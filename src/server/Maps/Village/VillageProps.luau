--!strict
-- VillageProps.luau
-- Etapa 2 do mapa "Village": Vida urbana e props interativos nas calçadas, esquinas e perímetro:
--   • Postes de madeira com fios elétricos suspensos em Beam preto curvo.
--   • Lanternas Tōrō de pedra e postes de lanterna de papel com PointLight suave (desligáveis em PerformanceMode).
--   • Quadros de avisos cobertos com mini telhado, bancos de madeira, cercas baixas de bambu/madeira,
--     vasos/floreiras, pilhas de caixas e barris integrados ao DestructionService.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local VillageProps = {}

local EXTRA_LIGHT_TAG = "VillageExtraLight"

local PALETTE = {
	TimberPole = Color3.fromRGB(68, 46, 32),
	TimberMid = Color3.fromRGB(118, 78, 50),
	TimberLight = Color3.fromRGB(148, 106, 68),
	BambooGreen = Color3.fromRGB(116, 132, 74),
	StoneDark = Color3.fromRGB(72, 76, 86),
	StoneMid = Color3.fromRGB(104, 108, 118),
	MetalDark = Color3.fromRGB(54, 58, 66),
	MetalGrey = Color3.fromRGB(118, 124, 134),
	CeramicWhite = Color3.fromRGB(228, 232, 238),
	SlateRoof = Color3.fromRGB(46, 54, 72),
	CrimsonPaper = Color3.fromRGB(184, 48, 40),
	WarmPaper = Color3.fromRGB(252, 224, 158),
	LanternGlow = Color3.fromRGB(255, 200, 112),
	FlowerLeaf = Color3.fromRGB(74, 126, 58),
	FlowerBloom = Color3.fromRGB(246, 152, 186),
	Parchment = Color3.fromRGB(238, 224, 190),
	InkText = Color3.fromRGB(46, 34, 26),
}

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean,
	castShadow: boolean,
	canQuery: boolean?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = canCollide
	p.CanQuery = if canQuery ~= nil then canQuery else canCollide
	p.CanTouch = false
	p.CastShadow = castShadow
	p.Locked = true
	p.Parent = parent
	return p
end

local function makeWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean,
	castShadow: boolean,
	canQuery: boolean?
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Anchored = true
	w.CanCollide = canCollide
	w.CanQuery = if canQuery ~= nil then canQuery else canCollide
	w.CanTouch = false
	w.CastShadow = castShadow
	w.Locked = true
	w.Parent = parent
	return w
end

local function makeCylinder(
	parent: Instance,
	name: string,
	diameter: number,
	height: number,
	baseCF: CFrame,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean,
	castShadow: boolean,
	canQuery: boolean?
): Part
	local p = makePart(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		baseCF * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		canCollide,
		castShadow,
		canQuery
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function makeDestructiblePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	minVoxel: number?,
	respawnDelay: number?,
	minTier: string?,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	if transparency then
		p.Transparency = transparency
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = true
	p.CanQuery = true
	p.CanTouch = false
	p.CastShadow = (transparency or 0) < 0.2
	p.Locked = true
	p:SetAttribute("Destructible", true)
	p:SetAttribute("VoxelMinSize", minVoxel or 1.8)
	p:SetAttribute("DestructionRespawn", respawnDelay or 14)
	if minTier then
		p:SetAttribute("MinBreakTier", minTier)
	end
	p.Parent = parent
	CollectionService:AddTag(p, Constants.Destruction.Tag)
	return p
end

local function attachExtraPointLight(host: BasePart, brightness: number, range: number)
	local light = Instance.new("PointLight")
	light.Color = PALETTE.LanternGlow
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = host
	CollectionService:AddTag(light, EXTRA_LIGHT_TAG)
end

-- =========================================================================
-- 1. POSTES DE MADEIRA E FIOS ELÉTRICOS CURVOS EM BEAM PRETO
-- =========================================================================

type PoleWireHooks = {
	Host: Part,
	LeftHook: Attachment,
	RightHook: Attachment,
}

local function makeDownwardAttachment(host: Part, name: string, worldPos: Vector3): Attachment
	local att = Instance.new("Attachment")
	att.Name = name
	-- RightVector apontando para baixo (-Y) para CurveSize0 > 0 e CurveSize1 < 0 curvarem o fio para baixo
	att.WorldCFrame = CFrame.fromMatrix(worldPos, Vector3.new(0, -1, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1))
	att.Parent = host
	return att
end

local function buildUtilityPole(parent: Instance, name: string, groundPos: Vector3, yawDeg: number, withTransformer: boolean): PoleWireHooks
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local baseCF = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local poleH = 26

	makePart(m, "StoneCollar", Vector3.new(2.0, 1.4, 2.0), baseCF * CFrame.new(0, 0.5, 0), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	local shaft = makeCylinder(m, "TimberPole", 1.15, poleH + 2, baseCF * CFrame.new(0, poleH * 0.5 - 1, 0), PALETTE.TimberPole, Enum.Material.Wood, true, true)

	-- Travessa superior de madeira + isoladores cerâmicos
	makePart(m, "CrossarmTop", Vector3.new(7.4, 0.55, 0.55), baseCF * CFrame.new(0, 23.6, 0), PALETTE.TimberMid, Enum.Material.Wood, false, true)
	makePart(m, "CrossarmBraceL", Vector3.new(2.4, 0.25, 0.25), baseCF * CFrame.new(-1.8, 22.7, 0) * CFrame.Angles(0, 0, math.rad(36)), PALETTE.MetalDark, Enum.Material.Metal, false, false, false)
	makePart(m, "CrossarmBraceR", Vector3.new(2.4, 0.25, 0.25), baseCF * CFrame.new(1.8, 22.7, 0) * CFrame.Angles(0, 0, math.rad(-36)), PALETTE.MetalDark, Enum.Material.Metal, false, false, false)

	for _, ix in { -3.1, 0, 3.1 } do
		makeCylinder(m, "Insulator", 0.45, 0.75, baseCF * CFrame.new(ix, 24.15, 0), PALETTE.CeramicWhite, Enum.Material.SmoothPlastic, false, false, false)
	end

	-- Travessa secundária + transformador cilíndrico metálico opcional
	makePart(m, "CrossarmLow", Vector3.new(4.8, 0.45, 0.45), baseCF * CFrame.new(0, 20.6, 0), PALETTE.TimberMid, Enum.Material.Wood, false, true)
	if withTransformer then
		makeCylinder(m, "TransformerDrum", 2.1, 3.4, baseCF * CFrame.new(0, 18.2, 1.4), PALETTE.MetalGrey, Enum.Material.Metal, true, true)
		makePart(m, "TransformerBracket", Vector3.new(0.8, 1.4, 1.4), baseCF * CFrame.new(0, 18.2, 0.7), PALETTE.MetalDark, Enum.Material.Metal, false, false, false)
	end

	local leftHookPos = (baseCF * CFrame.new(-3.1, 24.45, 0)).Position
	local rightHookPos = (baseCF * CFrame.new(3.1, 24.45, 0)).Position
	return {
		Host = shaft,
		LeftHook = makeDownwardAttachment(shaft, "WireHookL", leftHookPos),
		RightHook = makeDownwardAttachment(shaft, "WireHookR", rightHookPos),
	}
end

local function connectUtilitySpan(a: PoleWireHooks, b: PoleWireHooks, sagAmount: number)
	local dist = (a.LeftHook.WorldPosition - b.LeftHook.WorldPosition).Magnitude
	local sag = math.clamp(dist * 0.032, 1.4, sagAmount)
	for idx, pair in {
		{ a.LeftHook, b.LeftHook },
		{ a.RightHook, b.RightHook },
	} do
		local wire = Instance.new("Beam")
		wire.Name = "PowerWire_" .. tostring(idx)
		wire.Attachment0 = pair[1]
		wire.Attachment1 = pair[2]
		wire.Color = ColorSequence.new(Color3.fromRGB(16, 16, 20))
		wire.Transparency = NumberSequence.new(0)
		wire.Width0 = 0.14
		wire.Width1 = 0.14
		wire.CurveSize0 = sag
		wire.CurveSize1 = -sag
		wire.Segments = 10
		wire.FaceCamera = true
		wire.LightInfluence = 0.5
		wire.Parent = a.Host
	end
end

-- =========================================================================
-- 2. LANTERNAS DE PEDRA (TŌRŌ) E POSTES DE LANTERNA DE PAPEL
-- =========================================================================

local function buildDestructibleToroLantern(parent: Instance, name: string, groundPos: Vector3, yawDeg: number, withLight: boolean)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local baseCF = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makePart(m, "Footing", Vector3.new(3.6, 3.0, 3.6), baseCF * CFrame.new(0, -1.2, 0), PALETTE.StoneDark, Enum.Material.Slate, true, true)
	makeDestructiblePart(m, "Pedestal", Vector3.new(2.6, 0.78, 2.6), baseCF * CFrame.new(0, 0.62, 0), PALETTE.StoneMid, Enum.Material.Cobblestone, 1.8, 14)
	makeDestructiblePart(m, "Column", Vector3.new(1.25, 3.4, 1.25), baseCF * CFrame.new(0, 2.7, 0), PALETTE.StoneMid, Enum.Material.Slate, 1.8, 14)
	makeDestructiblePart(m, "MidPlate", Vector3.new(2.5, 0.48, 2.5), baseCF * CFrame.new(0, 4.65, 0), PALETTE.StoneDark, Enum.Material.Slate, 1.8, 14)

	local glowCore = makePart(m, "FlameCore", Vector3.new(0.85, 0.95, 0.85), baseCF * CFrame.new(0, 5.45, 0), PALETTE.LanternGlow, Enum.Material.Neon, false, false, false)
	makeDestructiblePart(m, "FireboxGlass", Vector3.new(1.5, 1.3, 1.5), baseCF * CFrame.new(0, 5.45, 0), Color3.fromRGB(255, 214, 146), Enum.Material.Glass, 1.6, 12, "Light", 0.35)

	if withLight then
		attachExtraPointLight(glowCore, 1.2, 22)
	end

	makeDestructiblePart(m, "RoofBase", Vector3.new(3.4, 0.42, 3.4), baseCF * CFrame.new(0, 6.26, 0), PALETTE.StoneDark, Enum.Material.Slate, 2.0, 14)
	for side = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(side * 90), 0)
		makeWedge(m, "RoofSlope_" .. tostring(side), Vector3.new(3.5, 1.0, 1.85), baseCF * rot * CFrame.new(0, 6.85, -0.88), PALETTE.StoneMid, Enum.Material.Slate, false, true, false)
	end
end

local function buildPaperLanternPost(parent: Instance, name: string, groundPos: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local baseCF = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makePart(m, "Base", Vector3.new(1.6, 1.2, 1.6), baseCF * CFrame.new(0, 0.6, 0), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makeDestructiblePart(m, "Post", Vector3.new(0.75, 10.5, 0.75), baseCF * CFrame.new(0, 6.0, 0), PALETTE.TimberPole, Enum.Material.Wood, 1.8, 14)
	makePart(m, "Arm", Vector3.new(0.45, 0.45, 2.8), baseCF * CFrame.new(0, 10.8, 1.1), PALETTE.TimberMid, Enum.Material.Wood, false, true)
	local lantern = makeCylinder(m, "PaperLantern", 1.5, 2.2, baseCF * CFrame.new(0, 9.2, 2.1), PALETTE.WarmPaper, Enum.Material.Neon, false, false, false)
	attachExtraPointLight(lantern, 1.25, 24)
	makePart(m, "LanternCap", Vector3.new(1.8, 0.32, 1.8), baseCF * CFrame.new(0, 10.4, 2.1), PALETTE.CrimsonPaper, Enum.Material.Slate, false, true, false)
end

-- =========================================================================
-- 3. QUADRO DE AVISOS, BANCOS, CERCAS, FLOREIRAS, CAIXAS E BARRIS DESTRUTÍVEIS
-- =========================================================================

local function buildNoticeBoard(parent: Instance, name: string, groundPos: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local cf = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makePart(m, "FootL", Vector3.new(1.4, 1.2, 1.4), cf * CFrame.new(-4.8, 0.6, 0), PALETTE.StoneDark, Enum.Material.Slate, true, true)
	makePart(m, "FootR", Vector3.new(1.4, 1.2, 1.4), cf * CFrame.new(4.8, 0.6, 0), PALETTE.StoneDark, Enum.Material.Slate, true, true)
	makePart(m, "PostL", Vector3.new(0.8, 9.2, 0.8), cf * CFrame.new(-4.8, 5.0, 0), PALETTE.TimberPole, Enum.Material.Wood, true, true)
	makePart(m, "PostR", Vector3.new(0.8, 9.2, 0.8), cf * CFrame.new(4.8, 5.0, 0), PALETTE.TimberPole, Enum.Material.Wood, true, true)

	local board = makePart(m, "BoardPanel", Vector3.new(8.8, 5.4, 0.65), cf * CFrame.new(0, 5.6, 0), PALETTE.TimberLight, Enum.Material.WoodPlanks, true, true)
	makeWedge(m, "MiniRoofF", Vector3.new(11.4, 1.6, 2.4), cf * CFrame.new(0, 9.6, 1.1) * CFrame.Angles(0, math.rad(180), 0), PALETTE.SlateRoof, Enum.Material.Slate, false, true, false)
	makeWedge(m, "MiniRoofB", Vector3.new(11.4, 1.6, 2.4), cf * CFrame.new(0, 9.6, -1.1), PALETTE.SlateRoof, Enum.Material.Slate, false, true, false)

	local gui = Instance.new("SurfaceGui")
	gui.Name = "NoticeBoardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 32
	gui.Parent = board

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.92, 0.86)
	label.Position = UDim2.fromScale(0.04, 0.07)
	label.BackgroundColor3 = PALETTE.Parchment
	label.BorderSizePixel = 0
	label.Text = "VILLAGE NOTICE BOARD\nCOMBAT ARENA RULES\nKEEP THE PLAZA CLEAR FOR DUELS"
	label.TextColor3 = PALETTE.InkText
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = gui
end

local function buildDestructibleBench(parent: Instance, name: string, groundPos: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local cf = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makeDestructiblePart(m, "BenchLegL", Vector3.new(0.7, 1.5, 2.2), cf * CFrame.new(-2.8, 0.75, 0), PALETTE.TimberPole, Enum.Material.Wood, 1.6, 12)
	makeDestructiblePart(m, "BenchLegR", Vector3.new(0.7, 1.5, 2.2), cf * CFrame.new(2.8, 0.75, 0), PALETTE.TimberPole, Enum.Material.Wood, 1.6, 12)
	makeDestructiblePart(m, "BenchSeat", Vector3.new(7.4, 0.48, 2.4), cf * CFrame.new(0, 1.65, 0), PALETTE.TimberLight, Enum.Material.WoodPlanks, 1.8, 12)
	makeDestructiblePart(m, "BenchBack", Vector3.new(7.4, 1.6, 0.42), cf * CFrame.new(0, 2.7, -1.0) * CFrame.Angles(math.rad(-10), 0, 0), PALETTE.TimberMid, Enum.Material.WoodPlanks, 1.8, 12)
end

local function buildDestructibleBambooFence(parent: Instance, name: string, groundPos: Vector3, spanLen: number, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local cf = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local postCount = math.max(3, math.floor(spanLen / 5) + 1)
	for i = 0, postCount - 1 do
		local x = -spanLen * 0.5 + (i / (postCount - 1)) * spanLen
		makeDestructiblePart(m, "Post_" .. tostring(i), Vector3.new(0.55, 3.6, 0.55), cf * CFrame.new(x, 1.8, 0), PALETTE.TimberPole, Enum.Material.Wood, 1.6, 14)
	end
	makeDestructiblePart(m, "RailTop", Vector3.new(spanLen, 0.42, 0.38), cf * CFrame.new(0, 2.8, 0), PALETTE.BambooGreen, Enum.Material.Wood, 1.8, 14)
	makeDestructiblePart(m, "RailLow", Vector3.new(spanLen, 0.42, 0.38), cf * CFrame.new(0, 1.4, 0), PALETTE.BambooGreen, Enum.Material.Wood, 1.8, 14)
end

local function buildDestructiblePlanter(parent: Instance, name: string, groundPos: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local cf = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makeDestructiblePart(m, "PlanterBox", Vector3.new(4.2, 1.8, 2.4), cf * CFrame.new(0, 0.9, 0), PALETTE.TimberMid, Enum.Material.WoodPlanks, 1.8, 14)
	makePart(m, "PlanterSoil", Vector3.new(3.6, 0.35, 1.8), cf * CFrame.new(0, 1.75, 0), PALETTE.TimberPole, Enum.Material.Ground, false, false, false)
	for i = -1, 1 do
		local bush = makePart(m, "Foliage_" .. tostring(i), Vector3.new(1.4, 1.3, 1.4), cf * CFrame.new(i * 1.1, 2.35, 0), PALETTE.FlowerLeaf, Enum.Material.LeafyGrass, false, true, false)
		bush.Shape = Enum.PartType.Ball
		local bloom = makePart(m, "Bloom_" .. tostring(i), Vector3.new(0.55, 0.45, 0.55), cf * CFrame.new(i * 1.1, 2.85, 0.25), PALETTE.FlowerBloom, Enum.Material.SmoothPlastic, false, false, false)
		bloom.Shape = Enum.PartType.Ball
	end
end

local function buildCrateAndBarrelStack(parent: Instance, name: string, groundPos: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local cf = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makeDestructiblePart(m, "CrateA", Vector3.new(3.4, 3.4, 3.4), cf * CFrame.new(-1.8, 1.7, 0), PALETTE.TimberLight, Enum.Material.WoodPlanks, 1.8, 12)
	makeDestructiblePart(m, "CrateB", Vector3.new(3.0, 3.0, 3.0), cf * CFrame.new(1.8, 1.5, 0.4) * CFrame.Angles(0, math.rad(18), 0), PALETTE.TimberMid, Enum.Material.WoodPlanks, 1.8, 12)
	makeDestructiblePart(m, "CrateTop", Vector3.new(2.6, 2.6, 2.6), cf * CFrame.new(-1.5, 4.7, 0.1) * CFrame.Angles(0, math.rad(-14), 0), PALETTE.TimberLight, Enum.Material.WoodPlanks, 1.8, 12)

	-- Barris de madeira cilíndricos destrutíveis ao lado das caixas
	for idx, off in { Vector3.new(2.2, 1.7, -2.2), Vector3.new(0.0, 1.7, -2.6) } do
		local barrel = makeDestructiblePart(m, "WoodBarrel_" .. tostring(idx), Vector3.new(3.4, 2.4, 2.4), cf * CFrame.new(off) * CFrame.Angles(0, 0, math.rad(90)), PALETTE.TimberMid, Enum.Material.WoodPlanks, 1.8, 12)
		barrel.Shape = Enum.PartType.Cylinder
	end
end

-- =========================================================================
-- CONSTRUTOR PRINCIPAL DE PROPS DA VILA
-- =========================================================================

function VillageProps.Build(propsFolder: Folder)
	-- A. Linhas de postes de madeira + fios curvos em Beam preto
	local polesModel = Instance.new("Model")
	polesModel.Name = "UtilityPolesAndWires"
	polesModel.Parent = propsFolder

	-- Linha 1: Avenida Comercial Oeste (X = -176)
	local westMainPoles: { PoleWireHooks } = {}
	for idx, pz in { -240, -150, -60, 26, 110, 198, 286, 374 } do
		table.insert(westMainPoles, buildUtilityPole(polesModel, "WestPole_" .. tostring(idx), Vector3.new(-176, 0, pz), 0, idx % 3 == 1))
	end
	for i = 1, #westMainPoles - 1 do
		connectUtilitySpan(westMainPoles[i], westMainPoles[i + 1], 3.0)
	end

	-- Linha 2: Rua Média Oeste (X = -296)
	local westMidPoles: { PoleWireHooks } = {}
	for idx, pz in { -220, -120, -20, 80, 180, 280 } do
		table.insert(westMidPoles, buildUtilityPole(polesModel, "MidWestPole_" .. tostring(idx), Vector3.new(-296, 0, pz), 0, idx % 2 == 0))
	end
	for i = 1, #westMidPoles - 1 do
		connectUtilitySpan(westMidPoles[i], westMidPoles[i + 1], 3.2)
	end

	-- Linha 3: Passeio do Canal Leste (X = 204)
	local eastPoles: { PoleWireHooks } = {}
	for idx, pz in { -240, -135, -30, 75, 185, 290 } do
		table.insert(eastPoles, buildUtilityPole(polesModel, "EastCanalPole_" .. tostring(idx), Vector3.new(204, 0, pz), 180, idx % 3 == 2))
	end
	for i = 1, #eastPoles - 1 do
		connectUtilitySpan(eastPoles[i], eastPoles[i + 1], 3.2)
	end

	-- Linha 4: Avenida do Portão Sul (X = ±32)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "W" else "E"
		local avePoles: { PoleWireHooks } = {}
		for idx, pz in { 145, 235, 325, 405 } do
			table.insert(avePoles, buildUtilityPole(polesModel, string.format("SouthAvePole_%s_%d", tag, idx), Vector3.new(side * 32, 0, pz), 0, idx == 2))
		end
		for i = 1, #avePoles - 1 do
			connectUtilitySpan(avePoles[i], avePoles[i + 1], 2.8)
		end
	end

	-- B. Lanternas Tōrō de pedra e Postes com lanterna de papel (calçadas e bordas da praça)
	local lanternsModel = Instance.new("Model")
	lanternsModel.Name = "StreetLanterns"
	lanternsModel.Parent = propsFolder

	for idx, spec in {
		{ Pos = Vector3.new(-86, 0, -86), Yaw = 45, Light = true },
		{ Pos = Vector3.new(86, 0, -86), Yaw = -45, Light = true },
		{ Pos = Vector3.new(-86, 0, 86), Yaw = 135, Light = true },
		{ Pos = Vector3.new(86, 0, 86), Yaw = -135, Light = true },
		{ Pos = Vector3.new(-27.5, 0, -200), Yaw = 0, Light = true },
		{ Pos = Vector3.new(27.5, 0, -200), Yaw = 0, Light = true },
		{ Pos = Vector3.new(204, 0, -178), Yaw = 90, Light = false },
		{ Pos = Vector3.new(204, 0, -18), Yaw = 90, Light = true },
		{ Pos = Vector3.new(204, 0, 18), Yaw = 90, Light = true },
		{ Pos = Vector3.new(204, 0, 198), Yaw = 90, Light = false },
	} do
		buildDestructibleToroLantern(lanternsModel, "ToroLantern_" .. tostring(idx), spec.Pos, spec.Yaw, spec.Light)
	end

	for idx, spec in {
		{ Pos = Vector3.new(-170, 0, -28), Yaw = 90 },
		{ Pos = Vector3.new(-170, 0, 28), Yaw = 90 },
		{ Pos = Vector3.new(-170, 0, 148), Yaw = 90 },
		{ Pos = Vector3.new(-28, 0, 132), Yaw = 90 },
		{ Pos = Vector3.new(28, 0, 132), Yaw = -90 },
		{ Pos = Vector3.new(-28, 0, 280), Yaw = 90 },
		{ Pos = Vector3.new(28, 0, 280), Yaw = -90 },
	} do
		buildPaperLanternPost(lanternsModel, "PaperLanternPost_" .. tostring(idx), spec.Pos, spec.Yaw)
	end

	-- C. Quadros de avisos, bancos, cercas baixas de bambu, floreiras, caixotes e barris destrutíveis
	local streetLife = Instance.new("Model")
	streetLife.Name = "StreetLifeAndDestructibles"
	streetLife.Parent = propsFolder

	buildNoticeBoard(streetLife, "PlazaSouthNoticeBoard", Vector3.new(44, 0, 128), 160)
	buildNoticeBoard(streetLife, "MarketNoticeBoard", Vector3.new(-168, 0, -16), 90)
	buildNoticeBoard(streetLife, "BridgeNoticeBoard", Vector3.new(192, 0, -22), -90)

	for idx, b in {
		{ Pos = Vector3.new(-80, 0, -108), Yaw = 0 },
		{ Pos = Vector3.new(80, 0, -108), Yaw = 0 },
		{ Pos = Vector3.new(-80, 0, 108), Yaw = 180 },
		{ Pos = Vector3.new(80, 0, 108), Yaw = 180 },
		{ Pos = Vector3.new(182, 0, -56), Yaw = 90 },
		{ Pos = Vector3.new(182, 0, 56), Yaw = 90 },
		{ Pos = Vector3.new(-166, 0, 62), Yaw = 90 },
	} do
		buildDestructibleBench(streetLife, "VillageBench_" .. tostring(idx), b.Pos, b.Yaw)
	end

	for idx, f in {
		{ Pos = Vector3.new(-124, 0, -68), Len = 24, Yaw = 90 },
		{ Pos = Vector3.new(124, 0, -68), Len = 24, Yaw = 90 },
		{ Pos = Vector3.new(305, 0, -48), Len = 28, Yaw = 90 },
		{ Pos = Vector3.new(305, 0, 48), Len = 28, Yaw = 90 },
		{ Pos = Vector3.new(-386, 0, -120), Len = 24, Yaw = 90 },
		{ Pos = Vector3.new(-386, 0, 160), Len = 24, Yaw = 90 },
	} do
		buildDestructibleBambooFence(streetLife, "BambooFence_" .. tostring(idx), f.Pos, f.Len, f.Yaw)
	end

	for idx, p in {
		{ Pos = Vector3.new(-136, 0, 30), Yaw = 90 },
		{ Pos = Vector3.new(-136, 0, 78), Yaw = 90 },
		{ Pos = Vector3.new(-166, 0, -192), Yaw = 90 },
		{ Pos = Vector3.new(-166, 0, 132), Yaw = 90 },
		{ Pos = Vector3.new(172, 0, -196), Yaw = 90 },
		{ Pos = Vector3.new(172, 0, 74), Yaw = 90 },
	} do
		buildDestructiblePlanter(streetLife, "StreetPlanter_" .. tostring(idx), p.Pos, p.Yaw)
	end

	for idx, s in {
		{ Pos = Vector3.new(-112, 0, 36), Yaw = 12 },
		{ Pos = Vector3.new(-112, 0, -36), Yaw = -18 },
		{ Pos = Vector3.new(112, 0, 36), Yaw = 24 },
		{ Pos = Vector3.new(112, 0, -36), Yaw = -12 },
		{ Pos = Vector3.new(-166, 0, -96), Yaw = 8 },
		{ Pos = Vector3.new(-166, 0, 204), Yaw = -22 },
		{ Pos = Vector3.new(-228, 0, -54), Yaw = 16 },
		{ Pos = Vector3.new(314, 0, -24), Yaw = 0 },
		{ Pos = Vector3.new(314, 0, 24), Yaw = 180 },
	} do
		buildCrateAndBarrelStack(streetLife, "SupplyStack_" .. tostring(idx), s.Pos, s.Yaw)
	end
end

return VillageProps
