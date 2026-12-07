--!strict
-- VillageProps.luau
-- Vida urbana coesa e props destrutíveis (Etapa 3 de 3) ancorados exclusivamente em VillageLayout.luau:
--   • Borda da Praça Central (R = 54.6..59): 8 grupos simétricos entre as avenidas (1 canteiro de pedra
--     com arbusto/sakura, 1 banco de madeira apoiado na calçada e 1 lanterna Tōrō com PointLight suave 0.75 / 14).
--   • Calçadas das Avenidas: lanternas Tōrō nas esquinas + 2 quadros de avisos tradicionais com pilares
--     enterrados, telhado em duas águas e pôsteres coloridos em SurfaceGui (Av. Oeste e Av. Sul).
--   • Quintais e Vãos Entre Casas: 14 cercas baixas de bambu/madeira fechando exatamente o vão entre lotes vizinhos,
--     caixas e barris encostados nas paredes laterais de lojas, jardineiras sob janelas e arbustos de fundação.
--   • Integração completa com DestructionService (CollectionService tag + atributo Destructible = true).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local VillageLayout = require(script.Parent:WaitForChild("VillageLayout"))

local VillageProps = {}

local EXTRA_LIGHT_TAG = "VillageExtraLight"

local PALETTE = {
	TimberDark = Color3.fromRGB(68, 46, 32),
	TimberMid = Color3.fromRGB(118, 78, 50),
	TimberLight = Color3.fromRGB(152, 108, 68),
	BambooGreen = Color3.fromRGB(114, 134, 72),
	BambooNode = Color3.fromRGB(88, 106, 54),
	StoneDark = Color3.fromRGB(74, 78, 86),
	StoneMid = Color3.fromRGB(106, 110, 118),
	StoneLight = Color3.fromRGB(134, 138, 146),
	SoilDark = Color3.fromRGB(82, 58, 42),
	SlateRoof = Color3.fromRGB(42, 50, 66),
	IronBand = Color3.fromRGB(54, 58, 64),
	LanternGlow = Color3.fromRGB(255, 202, 124),
	LeafInner = Color3.fromRGB(48, 88, 42),
	LeafMain = Color3.fromRGB(66, 118, 52),
	LeafTop = Color3.fromRGB(96, 148, 66),
	SakuraMain = Color3.fromRGB(248, 178, 200),
	SakuraTop = Color3.fromRGB(255, 214, 228),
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
	p.Reflectance = 0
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
	w.Reflectance = 0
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
	p.Reflectance = 0
	if transparency then
		p.Transparency = transparency
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = true
	p.CanQuery = true
	p.CanTouch = false
	p.CastShadow = (transparency or 0) < 0.25
	p.Locked = true
	p:SetAttribute("Destructible", true)
	p:SetAttribute("VoxelMinSize", minVoxel or 1.6)
	p:SetAttribute("DestructionRespawn", respawnDelay or 14)
	if minTier then
		p:SetAttribute("MinBreakTier", minTier)
	end
	p.Parent = parent
	CollectionService:AddTag(p, Constants.Destruction.Tag)
	return p
end

local function attachSoftLanternLight(host: BasePart)
	local light = Instance.new("PointLight")
	light.Color = PALETTE.LanternGlow
	light.Brightness = 0.75
	light.Range = 14
	light.Shadows = false
	light.Parent = host
	CollectionService:AddTag(light, EXTRA_LIGHT_TAG)
end

-- Arbusto orgânico em camadas (4–5 peças irregulares de LeafyGrass, ZERO PartType.Ball)
local function buildLayeredShrubCluster(parent: Instance, baseCF: CFrame, scale: number, withBlossoms: boolean, seed: number)
	local pieces = {
		{ Off = Vector3.new(0, 0.45 * scale, 0), Size = Vector3.new(2.7, 1.35, 2.4) * scale, Ang = CFrame.Angles(math.rad(6), math.rad(seed * 29), math.rad(-5)), Col = PALETTE.LeafInner, Wedge = false },
		{ Off = Vector3.new(-0.65 * scale, 0.72 * scale, 0.35 * scale), Size = Vector3.new(2.1, 1.15, 1.9) * scale, Ang = CFrame.Angles(math.rad(-11), math.rad(seed * 53 + 40), math.rad(8)), Col = PALETTE.LeafMain, Wedge = true },
		{ Off = Vector3.new(0.68 * scale, 0.68 * scale, -0.32 * scale), Size = Vector3.new(2.2, 1.2, 1.85) * scale, Ang = CFrame.Angles(math.rad(9), math.rad(seed * 71 + 135), math.rad(-10)), Col = PALETTE.LeafMain, Wedge = false },
		{ Off = Vector3.new(0.15 * scale, 1.08 * scale, 0.22 * scale), Size = Vector3.new(1.85, 0.95, 1.7) * scale, Ang = CFrame.Angles(math.rad(-8), math.rad(seed * 97 + 220), math.rad(7)), Col = PALETTE.LeafTop, Wedge = true },
		{ Off = Vector3.new(-0.25 * scale, 0.98 * scale, -0.42 * scale), Size = Vector3.new(1.7, 0.9, 1.55) * scale, Ang = CFrame.Angles(math.rad(12), math.rad(seed * 113 + 300), math.rad(-6)), Col = PALETTE.LeafTop, Wedge = false },
	}
	for idx, pc in pieces do
		if pc.Wedge then
			makeWedge(parent, "ShrubWedge_" .. tostring(idx), pc.Size, baseCF * CFrame.new(pc.Off) * pc.Ang, pc.Col, Enum.Material.LeafyGrass, false, true, false)
		else
			makePart(parent, "ShrubBlock_" .. tostring(idx), pc.Size, baseCF * CFrame.new(pc.Off) * pc.Ang, pc.Col, Enum.Material.LeafyGrass, false, true, false)
		end
	end

	if withBlossoms then
		for b = 1, 3 do
			local ba = (b / 3) * math.pi * 2 + seed
			makeWedge(
				parent,
				"ShrubBlossom_" .. tostring(b),
				Vector3.new(0.72, 0.36, 0.62) * scale,
				baseCF * CFrame.new(math.cos(ba) * 0.62 * scale, 1.28 * scale, math.sin(ba) * 0.62 * scale) * CFrame.Angles(math.rad(10), ba, 0),
				if b % 2 == 0 then PALETTE.SakuraTop else PALETTE.SakuraMain,
				Enum.Material.SmoothPlastic,
				false,
				false,
				false
			)
		end
	end
end

-- Lanterna japonesa de pedra (Tōrō) destrutível com PointLight suave (Brightness = 0.75, Range = 14)
local function buildDestructibleToroLantern(parent: Instance, name: string, groundPos: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local baseCF = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makePart(m, "BuriedFooting", Vector3.new(2.5, 2.2, 2.5), baseCF * CFrame.new(0, -0.85, 0), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makeDestructiblePart(m, "Pedestal", Vector3.new(1.95, 0.58, 1.95), baseCF * CFrame.new(0, 0.52, 0), PALETTE.StoneMid, Enum.Material.Cobblestone, 1.5, 14)
	makeDestructiblePart(m, "Shaft", Vector3.new(0.96, 2.6, 0.96), baseCF * CFrame.new(0, 2.1, 0), PALETTE.StoneMid, Enum.Material.Slate, 1.5, 14)
	makeDestructiblePart(m, "ShelfPlate", Vector3.new(1.9, 0.38, 1.9), baseCF * CFrame.new(0, 3.58, 0), PALETTE.StoneDark, Enum.Material.Slate, 1.5, 14)

	local glowCore = makePart(m, "WarmCore", Vector3.new(0.68, 0.78, 0.68), baseCF * CFrame.new(0, 4.22, 0), PALETTE.LanternGlow, Enum.Material.Neon, false, false, false)
	glowCore.Transparency = 0.25
	makeDestructiblePart(m, "FireboxLattice", Vector3.new(1.18, 1.0, 1.18), baseCF * CFrame.new(0, 4.22, 0), Color3.fromRGB(246, 214, 154), Enum.Material.Glass, 1.4, 12, "Light", 0.45)
	attachSoftLanternLight(glowCore)

	makeDestructiblePart(m, "CapEave", Vector3.new(2.55, 0.32, 2.55), baseCF * CFrame.new(0, 4.88, 0), PALETTE.StoneDark, Enum.Material.Slate, 1.6, 14)
	for side = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(side * 90), 0)
		makeWedge(m, "CapSlope_" .. tostring(side), Vector3.new(2.6, 0.78, 1.3), baseCF * rot * CFrame.new(0, 5.38, -0.65), PALETTE.StoneMid, Enum.Material.Slate, false, true, false)
	end
end

-- Banco de madeira destrutível com pés apoiados fisicamente na calçada (zero flutuação)
local function buildGroundedBench(parent: Instance, name: string, cf: CFrame)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	for _, sx in { -2.2, 2.2 } do
		makePart(m, "FootAnchor", Vector3.new(0.66, 0.9, 1.9), cf * CFrame.new(sx, -0.35, 0), PALETTE.StoneDark, Enum.Material.Slate, true, false)
		makeDestructiblePart(m, "BenchLeg", Vector3.new(0.54, 1.38, 1.75), cf * CFrame.new(sx, 0.72, 0), PALETTE.TimberDark, Enum.Material.Wood, 1.5, 12)
	end
	makeDestructiblePart(m, "SeatPlankF", Vector3.new(5.8, 0.34, 0.88), cf * CFrame.new(0, 1.52, 0.42), PALETTE.TimberLight, Enum.Material.WoodPlanks, 1.5, 12)
	makeDestructiblePart(m, "SeatPlankB", Vector3.new(5.8, 0.34, 0.88), cf * CFrame.new(0, 1.52, -0.50), PALETTE.TimberLight, Enum.Material.WoodPlanks, 1.5, 12)
	makeDestructiblePart(m, "Backrest", Vector3.new(5.8, 1.28, 0.32), cf * CFrame.new(0, 2.38, -0.88) * CFrame.Angles(math.rad(-11), 0, 0), PALETTE.TimberMid, Enum.Material.WoodPlanks, 1.5, 12)
end

-- Canteiro de pedra da borda da praça com arbusto em camadas ou mini-sakura (ZERO PartType.Ball)
local function buildPlazaStonePlanter(parent: Instance, name: string, cf: CFrame, hasMiniSakura: boolean, seed: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	-- Moldura de pedra enterrada até Y = -1.4
	makePart(m, "PlanterBuriedBase", Vector3.new(3.5, 2.3, 3.5), cf * CFrame.new(0, -0.25, 0), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makePart(m, "PlanterRim", Vector3.new(3.8, 0.24, 3.8), cf * CFrame.new(0, 0.98, 0), PALETTE.StoneLight, Enum.Material.Slate, true, true)
	makePart(m, "PlanterSoil", Vector3.new(3.1, 0.22, 3.1), cf * CFrame.new(0, 0.92, 0), PALETTE.SoilDark, Enum.Material.Ground, true, false)

	buildLayeredShrubCluster(m, cf * CFrame.new(0, 0.95, 0), 0.95, hasMiniSakura, seed)

	if hasMiniSakura then
		-- Bonsai/mini-sakura ornamental com tronco inclinado e 6 almofadas achatadas de flores
		local trunkA = (cf * CFrame.new(0, 0.9, 0)).Position
		local trunkB = (cf * CFrame.new(0.35, 4.1, -0.2)).Position
		local mid = (trunkA + trunkB) * 0.5
		local trunk = makePart(m, "MiniSakuraTrunk", Vector3.new(3.4, 0.62, 0.62), CFrame.lookAt(mid, trunkB) * CFrame.Angles(0, math.rad(90), 0), PALETTE.TimberDark, Enum.Material.Wood, true, true)
		trunk.Shape = Enum.PartType.Cylinder

		for c = 1, 6 do
			local ca = (c / 6) * math.pi * 2 + seed
			local padSize = Vector3.new(2.5 + (c % 2) * 0.6, 1.05 + (c % 2) * 0.25, 2.3 + (c % 3) * 0.4)
			local padOff = Vector3.new(0.35 + math.cos(ca) * 1.05, 4.0 + (c % 3) * 0.42, -0.2 + math.sin(ca) * 1.05)
			local padCF = cf * CFrame.new(padOff) * CFrame.Angles(math.rad((c * 11) % 18 - 9), ca, math.rad((c * 7) % 16 - 8))
			local padCol = if c >= 5 then PALETTE.SakuraTop else PALETTE.SakuraMain
			if c % 2 == 0 then
				makeWedge(m, "MiniCrownW_" .. tostring(c), padSize, padCF, padCol, Enum.Material.SmoothPlastic, false, true, false)
			else
				makePart(m, "MiniCrownP_" .. tostring(c), padSize, padCF, padCol, Enum.Material.Grass, false, true, false)
			end
		end
	end
end

-- Quadro de avisos tradicional (2 pilares enterrados até Y = -1.6, telhado de madeira/ardósia e pôsteres coloridos em SurfaceGui)
local function buildTraditionalNoticeBoard(parent: Instance, name: string, groundPos: Vector3, yawDeg: number, variant: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local cf = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	for _, sx in { -3.1, 3.1 } do
		makePart(m, "StoneCollar", Vector3.new(1.05, 2.2, 1.05), cf * CFrame.new(sx, -0.65, 0), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
		makePart(m, "BuriedPost", Vector3.new(0.62, 9.4, 0.62), cf * CFrame.new(sx, 3.1, 0), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	end

	makePart(m, "BoardFrameTop", Vector3.new(6.8, 0.36, 0.66), cf * CFrame.new(0, 6.75, 0), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	makePart(m, "BoardFrameBot", Vector3.new(6.8, 0.36, 0.66), cf * CFrame.new(0, 2.85, 0), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	local backing = makePart(m, "BoardBacking", Vector3.new(6.0, 3.7, 0.44), cf * CFrame.new(0, 4.8, 0), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)

	-- Telhado tradicional de madeira e ardósia em duas águas com cumeeira
	makePart(m, "RoofBeam", Vector3.new(7.6, 0.32, 1.9), cf * CFrame.new(0, 7.35, 0), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	makeWedge(m, "RoofSlopeF", Vector3.new(7.8, 1.15, 1.15), cf * CFrame.new(0, 7.98, 0.58) * CFrame.Angles(0, math.rad(180), 0), PALETTE.SlateRoof, Enum.Material.Slate, false, true, false)
	makeWedge(m, "RoofSlopeB", Vector3.new(7.8, 1.15, 1.15), cf * CFrame.new(0, 7.98, -0.58), PALETTE.SlateRoof, Enum.Material.Slate, false, true, false)
	makePart(m, "RoofRidge", Vector3.new(8.0, 0.34, 0.42), cf * CFrame.new(0, 8.6, 0), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)

	local posters = if variant == 1
		then {
			{ Pos = UDim2.fromScale(0.05, 0.08), Size = UDim2.fromScale(0.28, 0.78), Bg = Color3.fromRGB(242, 228, 194), Accent = Color3.fromRGB(168, 38, 34), Title = "ARENA\nTRIALS", Body = "CENTRAL PLAZA\nOPEN DUELS" },
			{ Pos = UDim2.fromScale(0.36, 0.12), Size = UDim2.fromScale(0.27, 0.74), Bg = Color3.fromRGB(214, 232, 238), Accent = Color3.fromRGB(46, 86, 118), Title = "BOUNTY\nRANK S", Body = "REPORT TO\nCOUNCIL HALL" },
			{ Pos = UDim2.fromScale(0.66, 0.07), Size = UDim2.fromScale(0.29, 0.80), Bg = Color3.fromRGB(238, 214, 178), Accent = Color3.fromRGB(128, 68, 32), Title = "NOODLE\nSPECIAL", Body = "FRESH BROTH\nWEST CORNER" },
		}
		else {
			{ Pos = UDim2.fromScale(0.05, 0.10), Size = UDim2.fromScale(0.30, 0.76), Bg = Color3.fromRGB(224, 236, 212), Accent = Color3.fromRGB(54, 98, 58), Title = "SOUTH\nGATE", Body = "PATROL SHIFT\nAT SUNSET" },
			{ Pos = UDim2.fromScale(0.38, 0.07), Size = UDim2.fromScale(0.26, 0.82), Bg = Color3.fromRGB(244, 226, 196), Accent = Color3.fromRGB(164, 34, 34), Title = "SCROLL\nSHOP", Body = "NEW SUPPLIES\nIN STOCK" },
			{ Pos = UDim2.fromScale(0.67, 0.12), Size = UDim2.fromScale(0.28, 0.72), Bg = Color3.fromRGB(236, 218, 222), Accent = Color3.fromRGB(142, 48, 72), Title = "FESTIVAL", Body = "SAKURA WALK\nBY THE RIVER" },
		}

	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "NoticePosters_" .. face.Name
		gui.Face = face
		gui.AlwaysOnTop = false
		gui.LightInfluence = 0.55
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 38
		gui.Parent = backing

		for pIdx, pInfo in posters do
			local card = Instance.new("Frame")
			card.Name = "Poster_" .. tostring(pIdx)
			card.Position = pInfo.Pos
			card.Size = pInfo.Size
			card.BackgroundColor3 = pInfo.Bg
			card.BorderSizePixel = 0
			card.Parent = gui

			local bar = Instance.new("Frame")
			bar.Size = UDim2.fromScale(1, 0.24)
			bar.BackgroundColor3 = pInfo.Accent
			bar.BorderSizePixel = 0
			bar.Parent = card

			local head = Instance.new("TextLabel")
			head.Size = UDim2.fromScale(0.9, 0.24)
			head.Position = UDim2.fromScale(0.05, 0)
			head.BackgroundTransparency = 1
			head.Text = pInfo.Title
			head.TextColor3 = Color3.fromRGB(248, 244, 236)
			head.Font = Enum.Font.GothamBlack
			head.TextScaled = true
			head.Parent = card

			local body = Instance.new("TextLabel")
			body.Size = UDim2.fromScale(0.88, 0.62)
			body.Position = UDim2.fromScale(0.06, 0.30)
			body.BackgroundTransparency = 1
			body.Text = pInfo.Body
			body.TextColor3 = Color3.fromRGB(48, 38, 30)
			body.Font = Enum.Font.GothamBold
			body.TextScaled = true
			body.Parent = card
		end
	end
end

-- Cerca baixa de bambu e madeira ligando exatamente P1 a P2 (fechando o vão entre casas vizinhas)
local function buildHouseGapFence(parent: Instance, spec: VillageLayout.FenceSpanSpec)
	local delta = spec.P2 - spec.P1
	local spanLen = delta.Magnitude
	if spanLen < 0.8 then
		return
	end

	local m = Instance.new("Model")
	m.Name = spec.Id
	m.Parent = parent

	local mid = (spec.P1 + spec.P2) * 0.5
	local dirCF = CFrame.lookAt(Vector3.new(mid.X, 0, mid.Z), Vector3.new(spec.P2.X, 0, spec.P2.Z))

	-- Mourões enterrados nas extremidades e espaçados a cada ~3.2 studs
	local postSteps = math.max(2, math.floor(spanLen / 3.2) + 1)
	for i = 0, postSteps - 1 do
		local t = if postSteps == 1 then 0.5 else i / (postSteps - 1)
		local zOff = (t - 0.5) * spanLen
		makeDestructiblePart(m, "FencePost_" .. tostring(i), Vector3.new(0.46, 4.1, 0.46), dirCF * CFrame.new(0, 1.05, zOff), PALETTE.TimberDark, Enum.Material.Wood, 1.4, 14)
	end

	-- Travessas horizontais de bambu + ripas verticais
	makeDestructiblePart(m, "BambooRailTop", Vector3.new(0.32, 0.32, spanLen), dirCF * CFrame.new(0, 2.75, 0), PALETTE.BambooGreen, Enum.Material.Wood, 1.4, 14)
	makeDestructiblePart(m, "BambooRailLow", Vector3.new(0.32, 0.32, spanLen), dirCF * CFrame.new(0, 1.25, 0), PALETTE.BambooNode, Enum.Material.Wood, 1.4, 14)

	local slatCount = math.max(3, math.floor(spanLen / 1.15))
	for s = 1, slatCount - 1 do
		local zOff = ((s / slatCount) - 0.5) * spanLen
		local col = if s % 2 == 0 then PALETTE.BambooGreen else PALETTE.TimberMid
		makeDestructiblePart(m, "FenceSlat_" .. tostring(s), Vector3.new(0.18, 2.75, 0.42), dirCF * CFrame.new(0, 1.62, zOff), col, Enum.Material.WoodPlanks, 1.4, 14)
	end
end

-- Pilha organizada de caixas de madeira e barris encostada nas paredes laterais/traseiras de lojas
local function buildShopCrateAndBarrelStack(parent: Instance, name: string, groundPos: Vector3, yawDeg: number, variant: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local cf = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makeDestructiblePart(m, "WoodCrateA", Vector3.new(2.6, 2.6, 2.6), cf * CFrame.new(-1.35, 1.3, 0), PALETTE.TimberLight, Enum.Material.WoodPlanks, 1.5, 12)
	makeDestructiblePart(m, "WoodCrateB", Vector3.new(2.4, 2.4, 2.4), cf * CFrame.new(1.35, 1.2, 0.15) * CFrame.Angles(0, math.rad(12), 0), PALETTE.TimberMid, Enum.Material.WoodPlanks, 1.5, 12)
	if variant == 1 then
		makeDestructiblePart(m, "WoodCrateTop", Vector3.new(2.1, 2.1, 2.1), cf * CFrame.new(-1.2, 3.65, -0.05) * CFrame.Angles(0, math.rad(-10), 0), PALETTE.TimberLight, Enum.Material.WoodPlanks, 1.5, 12)
	end

	local barrelPos = if variant == 1 then Vector3.new(3.4, 1.4, -0.1) else Vector3.new(-3.3, 1.4, 0.1)
	local barrel = makeDestructiblePart(
		m,
		"StorageBarrel",
		Vector3.new(2.8, 1.95, 1.95),
		cf * CFrame.new(barrelPos) * CFrame.Angles(0, 0, math.rad(90)),
		PALETTE.TimberMid,
		Enum.Material.WoodPlanks,
		1.5,
		12
	)
	barrel.Shape = Enum.PartType.Cylinder

	for _, hoopY in { 0.75, 2.05 } do
		local hoop = makePart(
			m,
			"BarrelIronHoop",
			Vector3.new(0.16, 2.02, 2.02),
			cf * CFrame.new(barrelPos.X, hoopY, barrelPos.Z) * CFrame.Angles(0, 0, math.rad(90)),
			PALETTE.IronBand,
			Enum.Material.Metal,
			false,
			false,
			false
		)
		hoop.Shape = Enum.PartType.Cylinder
	end
end

-- Jardineira destrutível sob janelas térreas
local function buildWindowPlanter(parent: Instance, name: string, groundPos: Vector3, yawDeg: number, seed: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local cf = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makeDestructiblePart(m, "PlanterBox", Vector3.new(3.4, 1.35, 1.5), cf * CFrame.new(0, 0.62, 0), PALETTE.TimberDark, Enum.Material.WoodPlanks, 1.4, 14)
	makePart(m, "PlanterSoil", Vector3.new(3.1, 0.18, 1.2), cf * CFrame.new(0, 1.24, 0), PALETTE.SoilDark, Enum.Material.Ground, false, false, false)
	buildLayeredShrubCluster(m, cf * CFrame.new(0, 1.15, 0), 0.62, true, seed)
end

function VillageProps.Build(propsFolder: Folder)
	local urbanLife = Instance.new("Model")
	urbanLife.Name = "CohesiveUrbanProps"
	urbanLife.Parent = propsFolder

	-- 1) Borda da Praça Central (R = 54.6..59): 8 grupos simétricos entre as avenidas
	local plazaRingModel = Instance.new("Model")
	plazaRingModel.Name = "PlazaPromenadeGroups"
	plazaRingModel.Parent = urbanLife

	local promY = VillageLayout.Plaza.PromenadeHeight -- 0.12
	for idx, grp in VillageLayout.PlazaEdgeGroups do
		local a = math.rad(grp.AngleDeg)
		local uRad = Vector3.new(math.cos(a), 0, math.sin(a))
		local uTan = Vector3.new(-math.sin(a), 0, math.cos(a))

		local benchPos = uRad * grp.BenchRadius + Vector3.new(0, promY, 0)
		local benchCF = CFrame.lookAt(benchPos, Vector3.new(0, promY, 0))
		buildGroundedBench(plazaRingModel, "PlazaBench_" .. tostring(idx), benchCF)

		local lanternPos = uRad * grp.LanternRadius + uTan * 4.7 + Vector3.new(0, promY, 0)
		buildDestructibleToroLantern(plazaRingModel, "PlazaToro_" .. tostring(idx), lanternPos, -grp.AngleDeg)

		local planterPos = uRad * grp.PlanterRadius - uTan * 4.9 + Vector3.new(0, promY, 0)
		local planterCF = CFrame.lookAt(planterPos, Vector3.new(0, promY, 0))
		buildPlazaStonePlanter(plazaRingModel, "PlazaStonePlanter_" .. tostring(idx), planterCF, grp.HasMiniSakura, idx * 1.7)
	end

	-- 2) 14 cercas baixas de bambu/madeira fechando os vãos entre casas vizinhas
	local fencesModel = Instance.new("Model")
	fencesModel.Name = "NeighborLotFences"
	fencesModel.Parent = urbanLife

	for _, span in VillageLayout.FenceSpans do
		buildHouseGapFence(fencesModel, span)
	end

	-- 3) Calçadas, Quadros de Avisos, Pilhas de Caixas/Barris, Jardineiras e Arbustos de Fundação
	for idx, item in VillageLayout.Props do
		local tag = string.format("%s_%d", item.Kind, idx)
		if item.Kind == "ToroLantern" then
			buildDestructibleToroLantern(urbanLife, tag, item.Pos, item.Yaw)
		elseif item.Kind == "NoticeBoard" then
			buildTraditionalNoticeBoard(urbanLife, tag, item.Pos, item.Yaw, item.Variant or 1)
		elseif item.Kind == "CrateStack" then
			buildShopCrateAndBarrelStack(urbanLife, tag, item.Pos, item.Yaw, item.Variant or 1)
		elseif item.Kind == "WindowPlanter" then
			buildWindowPlanter(urbanLife, tag, item.Pos, item.Yaw, idx * 1.31)
		elseif item.Kind == "FoundationShrub" then
			local shrubModel = Instance.new("Model")
			shrubModel.Name = tag
			shrubModel.Parent = urbanLife
			local cf = CFrame.new(item.Pos) * CFrame.Angles(0, math.rad(item.Yaw), 0)
			buildLayeredShrubCluster(shrubModel, cf, 0.88 + ((item.Variant or 1) - 1) * 0.14, (item.Variant or 1) == 2, idx * 2.13)
		end
	end
end

return VillageProps
