--!strict
-- VillageNature.luau
-- Vegetação estilizada anime (Etapa 3 de 3) lendo exclusivamente VillageLayout.luau:
--   • ZERO Enum.PartType.Ball em folhas ou copas.
--   • buildStylizedAnimeTree: 5 raízes em WedgePart enterradas até Y = -1.2, tronco de 4 segmentos
--     afinados (2.4 -> 1.3 studs, inclinação orgânica 3°–7°), 5 galhos primários (32°–55°) +
--     2 sub-galhos secundários por galho e 42 clusters achatados sobrepostos formando nuvem coesa.
--   • Canteiros cercados por meio-fio de pedra na Av. Norte, bosque de 22 árvores na crista do penhasco
--     e cinturão florestal atrás dos muros da vila.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local VillageLayout = require(script.Parent:WaitForChild("VillageLayout"))

local VillageNature = {}

local TRUNK_WOOD = Color3.fromRGB(74, 52, 38)
local ROOT_WOOD = Color3.fromRGB(62, 43, 31)

local SAKURA_PALETTE = {
	Inner = Color3.fromRGB(232, 146, 174),
	Main = Color3.fromRGB(248, 178, 200),
	Top = Color3.fromRGB(255, 214, 228),
}

local GREEN_PALETTE = {
	Inner = Color3.fromRGB(48, 88, 42),
	Main = Color3.fromRGB(66, 118, 52),
	Top = Color3.fromRGB(96, 148, 66),
}

local STONE_CURB = {
	Dark = Color3.fromRGB(82, 86, 94),
	Light = Color3.fromRGB(122, 126, 134),
	Soil = Color3.fromRGB(84, 58, 42),
}

local ROCK_TONES = {
	Color3.fromRGB(88, 92, 100),
	Color3.fromRGB(108, 112, 118),
	Color3.fromRGB(72, 76, 84),
}

local function detHash(seed: number, salt: number): number
	local v = math.sin(seed * 12.9898 + salt * 78.233) * 43758.5453
	return v - math.floor(v)
end

local function detRange(seed: number, salt: number, minVal: number, maxVal: number): number
	return minVal + detHash(seed, salt) * (maxVal - minVal)
end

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

local function makeCylinderSegment(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	diameter: number,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean,
	castShadow: boolean
): Part
	local delta = b - a
	local length = math.max(delta.Magnitude, 0.16)
	local mid = (a + b) * 0.5
	local cf = if delta.Magnitude > 1e-4 then CFrame.lookAt(mid, b) else CFrame.new(mid)
	local p = makePart(
		parent,
		name,
		Vector3.new(length, diameter, diameter),
		cf * CFrame.Angles(0, math.rad(90), 0),
		color,
		material,
		canCollide,
		castShadow,
		canCollide
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- Cluster achatado e largo de folhagem (ZERO PartType.Ball, proporções X=3.2..5.8, Y=1.4..2.6, Z=3.0..5.4)
local function spawnCanopyPad(
	parent: Instance,
	name: string,
	center: Vector3,
	scale: number,
	widthMul: number,
	seed: number,
	salt: number,
	tier: "Inner" | "Main" | "Top",
	treeType: "Sakura" | "Green",
	useWedge: boolean
)
	local sx = detRange(seed, salt + 1, 3.6, 5.8) * scale * widthMul
	local sy = detRange(seed, salt + 2, 1.45, 2.55) * scale
	local sz = detRange(seed, salt + 3, 3.2, 5.4) * scale * widthMul

	local pitch = math.rad(detRange(seed, salt + 4, -18, 18))
	local yaw = math.rad(detRange(seed, salt + 5, 0, 360))
	local roll = math.rad(detRange(seed, salt + 6, -18, 18))
	local cf = CFrame.new(center) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, roll)

	local color: Color3
	local mat: Enum.Material
	if treeType == "Sakura" then
		color = if tier == "Inner"
			then SAKURA_PALETTE.Inner
			elseif tier == "Top" then SAKURA_PALETTE.Top
			else SAKURA_PALETTE.Main
		mat = if tier == "Top" then Enum.Material.SmoothPlastic else Enum.Material.Grass
	else
		color = if tier == "Inner"
			then GREEN_PALETTE.Inner
			elseif tier == "Top" then GREEN_PALETTE.Top
			else GREEN_PALETTE.Main
		mat = Enum.Material.LeafyGrass
	end

	if useWedge then
		makeWedge(parent, name, Vector3.new(sx, sy * 1.12, sz), cf, color, mat, false, true, false)
	else
		makePart(parent, name, Vector3.new(sx, sy, sz), cf, color, mat, false, true, false)
	end
end

-- Canteiro octagonal cercado por meio-fio de pedra (enterrado até Y = -1.5)
local function buildTreeStoneCurb(parent: Instance, basePos: Vector3, scale: number)
	local curbModel = Instance.new("Model")
	curbModel.Name = "StoneTreePlanter"
	curbModel.Parent = parent

	local radius = 2.65 * scale
	local sides = 8
	local segLen = 2 * radius * math.tan(math.pi / sides) + 0.24
	for i = 1, sides do
		local a = ((i - 0.5) / sides) * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local segCenter = Vector3.new(basePos.X, -0.48, basePos.Z) + dir * radius
		local cf = CFrame.lookAt(segCenter, Vector3.new(basePos.X, -0.48, basePos.Z))
		makePart(curbModel, "CurbWall_" .. tostring(i), Vector3.new(segLen, 2.04, 0.56), cf, STONE_CURB.Dark, Enum.Material.Cobblestone, true, true)
		makePart(curbModel, "CurbCap_" .. tostring(i), Vector3.new(segLen + 0.12, 0.20, 0.68), cf * CFrame.new(0, 1.06, 0), STONE_CURB.Light, Enum.Material.Slate, true, false)
	end

	local soil = makePart(
		curbModel,
		"PlanterSoil",
		Vector3.new(1.85, radius * 1.88, radius * 1.88),
		CFrame.new(basePos.X, -0.55, basePos.Z) * CFrame.Angles(0, 0, math.rad(90)),
		STONE_CURB.Soil,
		Enum.Material.Ground,
		true,
		false
	)
	soil.Shape = Enum.PartType.Cylinder

	for t = 1, 3 do
		local ta = (t / 3) * math.pi * 2 + 0.4
		makeWedge(
			curbModel,
			"PlanterGrassTuft_" .. tostring(t),
			Vector3.new(1.1, 0.55, 0.85),
			CFrame.new(basePos.X + math.cos(ta) * (radius * 0.58), 0.55, basePos.Z + math.sin(ta) * (radius * 0.58))
				* CFrame.Angles(0, ta, math.rad(8)),
			GREEN_PALETTE.Main,
			Enum.Material.LeafyGrass,
			false,
			false,
			false
		)
	end
end

-- Função obrigatória: árvore estilizada de anime com 42 clusters facetados e ZERO esferas
local function buildStylizedAnimeTree(
	parent: Instance,
	basePos: Vector3,
	treeType: "Sakura" | "Green",
	scale: number,
	seed: number,
	emitPetals: boolean?,
	hasStoneCurb: boolean?
)
	local m = Instance.new("Model")
	m.Name = string.format("%sAnimeTree_%d", treeType, math.floor(seed * 100))
	m.Parent = parent

	if hasStoneCurb then
		buildTreeStoneCurb(m, basePos, scale)
	end

	-- 1) 5 raízes em WedgePart saindo em ângulos irregulares e enterradas até Y = -1.2 (base estendida a -1.5)
	for r = 1, 5 do
		local baseAng = ((r - 1) / 5) * math.pi * 2
		local jitter = detRange(seed, r * 7, -0.26, 0.26)
		local ra = baseAng + jitter
		local rootLen = detRange(seed, r * 11, 2.2, 3.0) * scale
		local rootH = detRange(seed, r * 13, 2.3, 2.8)
		local rootW = detRange(seed, r * 17, 0.72, 0.98) * scale
		local dir = Vector3.new(math.cos(ra), 0, math.sin(ra))
		local rootCenter = Vector3.new(basePos.X, basePos.Y + rootH * 0.5 - 1.35, basePos.Z) + dir * (rootLen * 0.56)
		local rootCF = CFrame.lookAt(rootCenter, rootCenter + dir) * CFrame.Angles(0, math.rad(180), 0)
		makeWedge(m, "RootWedge_" .. tostring(r), Vector3.new(rootW, rootH, rootLen), rootCF, ROOT_WOOD, Enum.Material.Wood, true, true)
	end

	-- 2) Tronco com 4 segmentos empilhados (diâmetro 2.4 -> 1.3 * scale, inclinação orgânica 3°–7° por segmento)
	local segDiameters = { 2.4 * scale, 2.02 * scale, 1.66 * scale, 1.30 * scale }
	local segLengths = { 3.1 * scale, 2.9 * scale, 2.7 * scale, 2.4 * scale }
	local leanAzimuth = detRange(seed, 31, 0, math.pi * 2)

	local nodes: { Vector3 } = { basePos + Vector3.new(0, -1.2, 0) }
	local accumTilt = 0
	for seg = 1, 4 do
		local stepTiltDeg = detRange(seed, 40 + seg * 3, 3.2, 6.8)
		accumTilt += math.rad(stepTiltDeg)
		local twist = leanAzimuth + detRange(seed, 60 + seg * 5, -0.35, 0.35)
		local dir = Vector3.new(
			math.sin(accumTilt) * math.cos(twist),
			math.cos(accumTilt),
			math.sin(accumTilt) * math.sin(twist)
		).Unit
		local prev = nodes[seg]
		local nextNode = prev + dir * segLengths[seg]
		nodes[seg + 1] = nextNode

		local startPt = if seg == 1 then prev else prev:Lerp(nodes[seg - 1], 0.12)
		makeCylinderSegment(
			m,
			"TrunkSeg_" .. tostring(seg),
			startPt,
			nextNode,
			segDiameters[seg],
			TRUNK_WOOD,
			Enum.Material.Wood,
			seg <= 3,
			true
		)
	end

	local forkBase = nodes[4]
	local trunkTop = nodes[5]
	local canopyScale = scale * 1.18

	-- 3) 4 almofadas internas centrais preenchendo o miolo da copa (zero vazios no centro)
	for c = 1, 4 do
		local ca = (c / 4) * math.pi * 2 + seed
		local cOff = Vector3.new(math.cos(ca) * 1.6 * scale, (0.4 + (c % 2) * 0.9) * scale, math.sin(ca) * 1.6 * scale)
		local tier: "Inner" | "Main" = if c <= 2 then "Inner" else "Main"
		spawnCanopyPad(m, "CoreCanopy_" .. tostring(c), trunkTop + cOff, canopyScale, 1.24, seed, 100 + c * 10, tier, treeType, c % 2 == 0)
	end

	-- 4) 5 galhos primários (32°–55°) + 2 sub-galhos secundários por galho + 35 clusters densos sobrepostos
	for b = 1, 5 do
		local ba = ((b - 1) / 5) * math.pi * 2 + detRange(seed, 150 + b * 7, -0.22, 0.22)
		local tiltFromVert = math.rad(detRange(seed, 180 + b * 9, 34, 54)) -- 32°–55°
		local bLen = detRange(seed, 210 + b * 11, 5.2, 6.6) * scale
		local bOrigin = if b % 2 == 1 then forkBase:Lerp(trunkTop, 0.55) else trunkTop:Lerp(forkBase, 0.22)
		local bDir = Vector3.new(
			math.sin(tiltFromVert) * math.cos(ba),
			math.cos(tiltFromVert),
			math.sin(tiltFromVert) * math.sin(ba)
		).Unit
		local bTip = bOrigin + bDir * bLen
		makeCylinderSegment(m, "PrimaryBranch_" .. tostring(b), bOrigin, bTip, 0.88 * scale, TRUNK_WOOD, Enum.Material.Wood, false, true)

		-- 3 camadas sobrepostas na ponta de cada galho primário (sombra inferior, corpo largo, topo iluminado)
		spawnCanopyPad(m, string.format("PriInner_%d", b), bTip + Vector3.new(0, -0.55 * scale, 0), canopyScale, 1.14, seed, 300 + b * 20, "Inner", treeType, false)
		spawnCanopyPad(m, string.format("PriMain_%d", b), bTip + Vector3.new(0, 0.35 * scale, 0), canopyScale, 1.22, seed, 310 + b * 20, "Main", treeType, b % 2 == 0)
		spawnCanopyPad(m, string.format("PriTop_%d", b), bTip + Vector3.new(0, 1.15 * scale, 0), canopyScale, 1.02, seed, 315 + b * 20, "Top", treeType, true)

		-- 2 sub-galhos secundários entrando dentro da nuvem de folhagem
		for sb = 1, 2 do
			local sideSign = if sb == 1 then -1 else 1
			local subOrigin = bOrigin:Lerp(bTip, if sb == 1 then 0.52 else 0.72)
			local subAz = ba + sideSign * detRange(seed, 400 + b * 13 + sb * 5, 0.42, 0.68)
			local subTilt = math.rad(detRange(seed, 440 + b * 17 + sb * 7, 32, 52))
			local subLen = detRange(seed, 480 + b * 19 + sb * 9, 2.8, 3.8) * scale
			local subDir = Vector3.new(
				math.sin(subTilt) * math.cos(subAz),
				math.cos(subTilt),
				math.sin(subTilt) * math.sin(subAz)
			).Unit
			local subTip = subOrigin + subDir * subLen
			makeCylinderSegment(
				m,
				string.format("SubBranch_%d_%d", b, sb),
				subOrigin,
				subTip,
				0.52 * scale,
				ROOT_WOOD,
				Enum.Material.Wood,
				false,
				true
			)

			local lowerTier: "Inner" | "Main" = if sb == 1 then "Inner" else "Main"
			local upperTier: "Main" | "Top" = if sb == 1 then "Main" else "Top"
			spawnCanopyPad(
				m,
				string.format("SubPadA_%d_%d", b, sb),
				subTip + Vector3.new(0, -0.20 * scale, 0),
				canopyScale,
				1.08,
				seed,
				520 + b * 30 + sb * 10,
				lowerTier,
				treeType,
				sb == 2
			)
			spawnCanopyPad(
				m,
				string.format("SubPadB_%d_%d", b, sb),
				subTip + Vector3.new(0, 0.72 * scale, 0),
				canopyScale,
				0.96,
				seed,
				525 + b * 30 + sb * 10,
				upperTier,
				treeType,
				sb == 1
			)
		end
	end

	-- 5) 3 clusters superiores coroando o domo iluminado pelo sol (total = 42 clusters por árvore)
	for topIdx = 1, 3 do
		local ta = (topIdx / 3) * math.pi * 2 + seed * 0.7
		local topCenter = trunkTop + Vector3.new(math.cos(ta) * 1.35 * scale, (3.1 + topIdx * 0.35) * scale, math.sin(ta) * 1.35 * scale)
		spawnCanopyPad(m, "SunCrown_" .. tostring(topIdx), topCenter, canopyScale, 1.06, seed, 700 + topIdx * 15, "Top", treeType, topIdx % 2 == 1)
	end

	-- Âncora 3D de queda suave de pétalas rosadas com vento lateral (gerenciada por VillageAmbient.client.luau, geometria 3D pura)
	if treeType == "Sakura" and emitPetals then
		local petalAnchor = makePart(
			m,
			"SakuraPetalSource",
			Vector3.new(1, 1, 1),
			CFrame.new(trunkTop + Vector3.new(0, 1.5 * scale, 0)),
			SAKURA_PALETTE.Main,
			Enum.Material.SmoothPlastic,
			false,
			false,
			false
		)
		petalAnchor.Transparency = 1
		petalAnchor:SetAttribute("CanopyRadius", 8.5 * scale)
		CollectionService:AddTag(petalAnchor, "SakuraPetalSource")
	end
end

local function buildIrregularRock(parent: Instance, name: string, groundPos: Vector3, scale: number, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local cf = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makeWedge(m, "RockMain", Vector3.new(4.2 * scale, 2.8 * scale, 3.6 * scale), cf * CFrame.new(0, 0.7 * scale, 0) * CFrame.Angles(math.rad(6), 0, math.rad(-5)), ROCK_TONES[1], Enum.Material.Rock, true, true)
	makeWedge(m, "RockFacet", Vector3.new(2.9 * scale, 1.9 * scale, 2.6 * scale), cf * CFrame.new(-1.2 * scale, 0.5 * scale, 0.8 * scale) * CFrame.Angles(0, math.rad(68), math.rad(8)), ROCK_TONES[2], Enum.Material.Slate, true, true)
	makePart(m, "MossCap", Vector3.new(2.2 * scale, 0.32 * scale, 1.8 * scale), cf * CFrame.new(-0.2 * scale, 1.35 * scale, 0.3 * scale) * CFrame.Angles(math.rad(-8), math.rad(18), 0), GREEN_PALETTE.Main, Enum.Material.LeafyGrass, false, true, false)
end

local function sampleGroundY(x: number, z: number, fallbackY: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 220, z), Vector3.new(0, -260, 0), params)
	if hit then
		return hit.Position.Y
	end
	return fallbackY
end

function VillageNature.Build(foliageFolder: Folder)
	local urbanTrees = Instance.new("Model")
	urbanTrees.Name = "PlannedVillageTrees"
	urbanTrees.Parent = foliageFolder

	-- 1) Sakuras em canteiros da Av. Norte, margens do rio e jardins internos dos quarteirões
	for idx, sp in VillageLayout.TreeSpots do
		local gy = if sp.HasStoneCurb then 0 else sampleGroundY(sp.Pos.X, sp.Pos.Z, sp.Pos.Y)
		buildStylizedAnimeTree(
			urbanTrees,
			Vector3.new(sp.Pos.X, gy, sp.Pos.Z),
			sp.TreeType,
			sp.Scale,
			idx * 1.618,
			sp.EmitPetals,
			sp.HasStoneCurb
		)
	end

	-- 2) Bosque de 22 árvores verdes coroando o topo ondulado do Penhasco do Monumento
	local crestForest = Instance.new("Model")
	crestForest.Name = "MonumentCrestForest"
	crestForest.Parent = foliageFolder

	for idx, sp in VillageLayout.CliffCrestTreeSpots do
		local gy = sampleGroundY(sp.Pos.X, sp.Pos.Z, sp.Pos.Y)
		buildStylizedAnimeTree(
			crestForest,
			Vector3.new(sp.Pos.X, math.max(gy, 78), sp.Pos.Z),
			sp.TreeType,
			sp.Scale,
			100 + idx * 1.732,
			false,
			false
		)
	end

	-- 3) Cinturão denso de floresta verde atrás dos muros Oeste, Leste e Sul
	local perimeterForest = Instance.new("Model")
	perimeterForest.Name = "PerimeterForestBelt"
	perimeterForest.Parent = foliageFolder

	for idx, sp in VillageLayout.PerimeterForestSpots do
		local gy = sampleGroundY(sp.Pos.X, sp.Pos.Z, sp.Pos.Y)
		buildStylizedAnimeTree(
			perimeterForest,
			Vector3.new(sp.Pos.X, gy, sp.Pos.Z),
			sp.TreeType,
			sp.Scale,
			240 + idx * 1.414,
			false,
			false
		)
	end

	-- 4) Rochas musgosas ao longo das margens do rio (lidas de VillageLayout.RiverRockZs)
	local riverRocks = Instance.new("Model")
	riverRocks.Name = "RiverBankRocks"
	riverRocks.Parent = foliageFolder

	for idx, rz in VillageLayout.RiverRockZs do
		local rx = VillageLayout.GetRiverCenterX(rz)
		local side = if idx % 2 == 0 then 1 else -1
		local rockX = rx + side * 12.6
		buildIrregularRock(riverRocks, "RiverBankRock_" .. tostring(idx), Vector3.new(rockX, -0.3, rz), 0.78 + (idx % 3) * 0.16, idx * 41)
	end
end

return VillageNature
