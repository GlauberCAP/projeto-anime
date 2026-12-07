--!strict
-- VillageNature.luau
-- Camada 3 do mapa "Village": Árvores e cerejeiras volumosas (troncos segmentados, raízes,
-- 4-5 galhos principais e 16-18 clusters assimétricos em cada copa), arbustos em camadas,
-- tufos de vegetação, pedras irregulares nas margens e marcadores de pétalas 3D para o cliente.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local VillageTerrain = require(script.Parent:WaitForChild("VillageTerrain"))

local VillageNature = {}

local FOREST_GREENS = {
	Color3.fromRGB(36, 82, 44),
	Color3.fromRGB(56, 112, 54),
	Color3.fromRGB(82, 138, 66),
}

local SAKURA_PINKS = {
	Color3.fromRGB(255, 192, 214),
	Color3.fromRGB(240, 140, 178),
	Color3.fromRGB(255, 232, 240),
}

local ROCK_TONES = {
	Color3.fromRGB(88, 92, 100),
	Color3.fromRGB(108, 112, 118),
	Color3.fromRGB(72, 76, 84),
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

local function makeCylinderBeam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	diameter: number,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean,
	castShadow: boolean,
	canQuery: boolean?
): Part
	local delta = b - a
	local length = math.max(delta.Magnitude, 0.15)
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
		canQuery
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function makeFoliagePuff(
	parent: Instance,
	name: string,
	pos: Vector3,
	size: Vector3,
	rot: CFrame,
	color: Color3,
	material: Enum.Material
)
	-- Esfera volumosa assimétrica (nunca disco achatado nem bola única lisa)
	local p = makePart(parent, name, size, CFrame.new(pos) * rot, color, material, false, true, false)
	p.Shape = Enum.PartType.Ball
end

local function sampleGroundY(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 260, z), Vector3.new(0, -320, 0), params)
	if hit then
		return hit.Position.Y
	end
	return 0
end

-- =========================================================================
-- 1. GERADOR DE ÁRVORES RICAS (TRONCO CURVO + RAÍZES + 16-18 CLUSTERS)
-- =========================================================================

local function buildRichTree(
	parent: Instance,
	name: string,
	groundPos: Vector3,
	height: number,
	trunkRadius: number,
	isSakura: boolean,
	seed: number,
	emitPetals: boolean?
)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local barkMain = if isSakura then Color3.fromRGB(82, 58, 52) else Color3.fromRGB(92, 62, 42)
	local barkDark = Color3.fromRGB(64, 44, 32)
	local palette = if isSakura then SAKURA_PINKS else FOREST_GREENS
	local s = height / 18

	local leanX = math.noise(seed * 1.6, 0.8) * 3.2 * s
	local leanZ = math.noise(0.8, seed * 2.1) * 3.2 * s

	-- 4 Raízes curvas penetrando no solo
	for r = 1, 4 do
		local ra = (r / 4) * math.pi * 2 + seed * 0.65
		local rStart = groundPos + Vector3.new(math.cos(ra) * trunkRadius * 0.4, 2.2 * s, math.sin(ra) * trunkRadius * 0.4)
		local rEnd = groundPos + Vector3.new(math.cos(ra) * (trunkRadius * 2.8 + 1.6), -4.2, math.sin(ra) * (trunkRadius * 2.8 + 1.6))
		makeCylinderBeam(m, "Root_" .. tostring(r), rStart, rEnd, trunkRadius * 0.78, barkDark, Enum.Material.Wood, true, true)
	end

	-- Tronco curvo em 3 segmentos afinando para o topo
	local p0 = groundPos + Vector3.new(0, -4.2, 0)
	local p1 = groundPos + Vector3.new(leanX * 0.30, height * 0.34, leanZ * 0.30)
	local p2 = groundPos + Vector3.new(leanX * 0.72, height * 0.68, leanZ * 0.72)
	local p3 = groundPos + Vector3.new(leanX, height * 0.96, leanZ)

	makeCylinderBeam(m, "TrunkSeg1", p0, p1, trunkRadius * 2.05, barkMain, Enum.Material.Wood, true, true)
	makeCylinderBeam(m, "TrunkSeg2", p1:Lerp(p0, 0.08), p2, trunkRadius * 1.56, barkMain, Enum.Material.Wood, true, true)
	makeCylinderBeam(m, "TrunkSeg3", p2:Lerp(p1, 0.08), p3, trunkRadius * 1.12, barkMain, Enum.Material.Wood, false, true)

	local function clusterColor(idx: number): Color3
		return palette[((idx + math.floor(seed * 3)) % #palette) + 1]
	end
	local function clusterMat(idx: number): Enum.Material
		return if idx % 2 == 0 then Enum.Material.LeafyGrass else Enum.Material.Grass
	end

	-- 2 clusters centrais no ápice + 5 galhos principais com 2 clusters cada (10) + 5 clusters externos = 17 clusters assimétricos
	makeFoliagePuff(
		m,
		"CrownApex_1",
		p3 + Vector3.new(0, 1.4 * s, 0),
		Vector3.new(8.2 * s, 6.4 * s, 7.6 * s),
		CFrame.Angles(0.08, seed, -0.06),
		clusterColor(1),
		clusterMat(1)
	)
	makeFoliagePuff(
		m,
		"CrownApex_2",
		p3 + Vector3.new(1.1 * s, 3.2 * s, -0.8 * s),
		Vector3.new(6.8 * s, 5.6 * s, 6.4 * s),
		CFrame.Angles(-0.1, seed * 1.5, 0.09),
		clusterColor(3),
		clusterMat(2)
	)

	local branchCount = 5
	for b = 1, branchCount do
		local ba = (b / branchCount) * math.pi * 2 + seed * 1.13
		local spread = height * (0.34 + (b % 2) * 0.07)
		local bRise = height * (0.18 + (b % 3) * 0.05)
		local origin = if b <= 2 then p2 else p2:Lerp(p3, 0.55)
		local tip = origin + Vector3.new(math.cos(ba) * spread, bRise, math.sin(ba) * spread)
		makeCylinderBeam(m, "Branch_" .. tostring(b), origin, tip, trunkRadius * 0.68, barkDark, Enum.Material.Wood, false, true, false)

		local rot = CFrame.Angles(math.rad((b * 13) % 16 - 8), ba, math.rad((b * 11) % 14 - 7))
		makeFoliagePuff(
			m,
			"BranchCrown_" .. tostring(b),
			tip + Vector3.new(0, 0.9 * s, 0),
			Vector3.new(7.2 * s, 5.6 * s, 6.6 * s),
			rot,
			clusterColor(b),
			clusterMat(b)
		)

		local subA = ba + 0.58
		local subOrigin = origin:Lerp(tip, 0.48)
		local subTip = origin + Vector3.new(math.cos(subA) * spread * 0.88, bRise * 1.24, math.sin(subA) * spread * 0.88)
		makeCylinderBeam(m, "SubBranch_" .. tostring(b), subOrigin, subTip, trunkRadius * 0.44, barkDark, Enum.Material.Wood, false, true, false)
		makeFoliagePuff(
			m,
			"SubCrown_" .. tostring(b),
			subTip + Vector3.new(0, 0.8 * s, 0),
			Vector3.new(6.0 * s, 4.9 * s, 5.6 * s),
			rot * CFrame.Angles(0.12, 0.7, -0.09),
			clusterColor(b + 1),
			clusterMat(b + 1)
		)

		-- Cluster externo lateral para silhueta irregular e sombra interna rica
		local outPos = tip + Vector3.new(math.cos(ba - 0.42) * 2.2 * s, -0.7 * s + (b % 2) * 1.4 * s, math.sin(ba - 0.42) * 2.2 * s)
		makeFoliagePuff(
			m,
			"OuterCanopy_" .. tostring(b),
			outPos,
			Vector3.new(5.5 * s, 4.6 * s, 5.2 * s),
			CFrame.Angles(-0.12, ba + 1.1, 0.14),
			clusterColor(b + 2),
			clusterMat(b + 2)
		)
	end

	-- Marcador leve para pétalas 3D animadas no cliente (zero ParticleEmitter, respeita PerformanceMode)
	if isSakura and emitPetals then
		local anchor = makePart(
			m,
			"SakuraPetalSource",
			Vector3.new(1, 1, 1),
			CFrame.new(p3 + Vector3.new(0, 1.2 * s, 0)),
			SAKURA_PINKS[1],
			Enum.Material.SmoothPlastic,
			false,
			false,
			false
		)
		anchor.Transparency = 1
		anchor:SetAttribute("CanopyRadius", 9.0 * s)
		CollectionService:AddTag(anchor, "SakuraPetalSource")
	end
end

-- =========================================================================
-- 2. ARBUSTOS EM CAMADAS, TUFOS DE VEGETAÇÃO E PEDRAS IRREGULARES
-- =========================================================================

local function buildLayeredBush(parent: Instance, name: string, pos: Vector3, scale: number, hasBlossoms: boolean, seed: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	makeFoliagePuff(m, "BushCore", pos + Vector3.new(0, 0.8 * scale, 0), Vector3.new(3.6 * scale, 2.8 * scale, 3.4 * scale), CFrame.Angles(0, seed, 0), FOREST_GREENS[1], Enum.Material.LeafyGrass)
	for i = 1, 6 do
		local a = (i / 6) * math.pi * 2 + seed
		local off = Vector3.new(math.cos(a) * 1.35 * scale, (0.65 + (i % 2) * 0.35) * scale, math.sin(a) * 1.35 * scale)
		local sz = Vector3.new((2.8 + (i % 2) * 0.6) * scale, (2.2 + (i % 3) * 0.4) * scale, 2.7 * scale)
		makeFoliagePuff(m, "BushPuff_" .. tostring(i), pos + off, sz, CFrame.Angles(0.12, a, -0.1), FOREST_GREENS[((i + math.floor(seed)) % 3) + 1], if i % 2 == 0 then Enum.Material.Grass else Enum.Material.LeafyGrass)
	end
	if hasBlossoms then
		for f = 1, 4 do
			local fa = f * 1.65 + seed
			makeFoliagePuff(m, "Blossom_" .. tostring(f), pos + Vector3.new(math.cos(fa) * 1.1 * scale, 1.85 * scale, math.sin(fa) * 1.1 * scale), Vector3.new(0.95, 0.85, 0.95) * scale, CFrame.Angles(0, fa, 0), SAKURA_PINKS[1], Enum.Material.LeafyGrass)
		end
	end
end

local function buildGrassTuft(parent: Instance, name: string, pos: Vector3, scale: number, seed: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	for b = 1, 4 do
		local a = (b / 4) * math.pi * 2 + seed
		makeWedge(
			m,
			"Blade_" .. tostring(b),
			Vector3.new(0.45 * scale, 1.6 * scale, 1.3 * scale),
			CFrame.new(pos + Vector3.new(math.cos(a) * 0.55 * scale, 0.55 * scale, math.sin(a) * 0.55 * scale)) * CFrame.Angles(math.rad(-14), a, 0),
			FOREST_GREENS[((b + math.floor(seed)) % 3) + 1],
			Enum.Material.LeafyGrass,
			false,
			false,
			false
		)
	end
end

local function buildIrregularRockCluster(parent: Instance, name: string, groundPos: Vector3, scale: number, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local cf = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makeWedge(m, "RockMain", Vector3.new(5.4 * scale, 3.6 * scale, 4.8 * scale), cf * CFrame.new(0, 0.9 * scale, 0) * CFrame.Angles(math.rad(6), 0, math.rad(-5)), ROCK_TONES[1], Enum.Material.Rock, true, true)
	makeWedge(m, "RockSpurA", Vector3.new(3.8 * scale, 2.6 * scale, 3.4 * scale), cf * CFrame.new(-1.6 * scale, 0.65 * scale, 1.1 * scale) * CFrame.Angles(0, math.rad(72), math.rad(8)), ROCK_TONES[2], Enum.Material.Slate, true, true)
	makeWedge(m, "RockSpurB", Vector3.new(3.2 * scale, 2.1 * scale, 3.0 * scale), cf * CFrame.new(1.5 * scale, 0.5 * scale, -0.9 * scale) * CFrame.Angles(0, math.rad(-110), math.rad(-6)), ROCK_TONES[3], Enum.Material.Rock, false, true, false)
	makePart(m, "MossCap", Vector3.new(3.0 * scale, 0.42 * scale, 2.4 * scale), cf * CFrame.new(-0.3 * scale, 1.75 * scale, 0.4 * scale) * CFrame.Angles(math.rad(-8), math.rad(20), 0), FOREST_GREENS[2], Enum.Material.LeafyGrass, false, true, false)
end

-- =========================================================================
-- 3. DISTRIBUIÇÃO PELAS BORDAS DA PRAÇA, RIO, COLINAS E PENHASCO
-- =========================================================================

function VillageNature.Build(foliageFolder: Folder)
	local treesModel = Instance.new("Model")
	treesModel.Name = "VillageTrees"
	treesModel.Parent = foliageFolder

	-- Cerejeiras perto da praça (nos canteiros de canto + avenida sul + parque do rio) com pétalas 3D sutis
	local plazaSakuras = {
		{ Pos = Vector3.new(-100, 1.0, -100), H = 24, R = 1.25, Petals = true },
		{ Pos = Vector3.new(100, 1.0, -100), H = 24, R = 1.25, Petals = true },
		{ Pos = Vector3.new(-100, 1.0, 100), H = 25, R = 1.28, Petals = true },
		{ Pos = Vector3.new(100, 1.0, 100), H = 25, R = 1.28, Petals = true },
		{ Pos = Vector3.new(-42, 0, 168), H = 22, R = 1.18, Petals = true },
		{ Pos = Vector3.new(42, 0, 168), H = 22, R = 1.18, Petals = true },
		{ Pos = Vector3.new(-42, 0, 290), H = 23, R = 1.20, Petals = false },
		{ Pos = Vector3.new(42, 0, 290), H = 23, R = 1.20, Petals = false },
		{ Pos = Vector3.new(-42, 0, 392), H = 22, R = 1.18, Petals = false },
		{ Pos = Vector3.new(42, 0, 392), H = 22, R = 1.18, Petals = false },
		{ Pos = Vector3.new(-88, 0, -242), H = 24, R = 1.24, Petals = true },
		{ Pos = Vector3.new(88, 0, -242), H = 24, R = 1.24, Petals = true },
		{ Pos = Vector3.new(192, 0, -270), H = 24, R = 1.22, Petals = false },
		{ Pos = Vector3.new(196, 0, -128), H = 23, R = 1.18, Petals = false },
		{ Pos = Vector3.new(196, 0, -34), H = 22, R = 1.16, Petals = true },
		{ Pos = Vector3.new(196, 0, 36), H = 22, R = 1.16, Petals = true },
		{ Pos = Vector3.new(196, 0, 146), H = 23, R = 1.18, Petals = false },
		{ Pos = Vector3.new(196, 0, 224), H = 23, R = 1.20, Petals = false },
		{ Pos = Vector3.new(196, 0, 330), H = 24, R = 1.22, Petals = false },
	}
	for idx, sp in plazaSakuras do
		local gy = if sp.Pos.Y > 0.1 then sp.Pos.Y else sampleGroundY(sp.Pos.X, sp.Pos.Z)
		buildRichTree(treesModel, "SakuraTree_" .. tostring(idx), Vector3.new(sp.Pos.X, gy, sp.Pos.Z), sp.H, sp.R, true, idx * 1.47, sp.Petals)
	end

	-- Árvores verdes no parque, nas extremidades da vila e no topo ondulado do Penhasco Norte
	local heroGreens = {
		{ X = 146, Z = -325, H = 26, R = 1.3 },
		{ X = 146, Z = 190, H = 25, R = 1.25 },
		{ X = 146, Z = 355, H = 26, R = 1.3 },
		{ X = -445, Z = -45, H = 25, R = 1.25 },
		{ X = -445, Z = 360, H = 26, R = 1.3 },
		{ X = 445, Z = 95, H = 26, R = 1.3 },
		{ X = 445, Z = 360, H = 26, R = 1.3 },
		{ X = -140, Z = 515, H = 28, R = 1.38 },
		{ X = -72, Z = 520, H = 27, R = 1.32 },
		{ X = 72, Z = 520, H = 27, R = 1.32 },
		{ X = 140, Z = 515, H = 28, R = 1.38 },
	}
	for idx, sp in heroGreens do
		local gy = sampleGroundY(sp.X, sp.Z)
		buildRichTree(treesModel, "VillageForestTree_" .. tostring(idx), Vector3.new(sp.X, gy, sp.Z), sp.H, sp.R, false, idx * 2.13, false)
	end

	-- Árvores no topo irregular do Penhasco Norte (usando sampleGroundY no terreno real ondulado)
	for idx, cx in { -320, -252, -162, -62, 54, 158, 256, 326 } do
		local cz = -476 - (idx % 2) * 16
		local gy = sampleGroundY(cx, cz)
		if gy > 80 then
			buildRichTree(treesModel, "CliffCrestTree_" .. tostring(idx), Vector3.new(cx, gy, cz), 28 + (idx % 3) * 3, 1.4, false, idx * 1.9, false)
		end
	end

	-- Denso cinturão florestal orgânico ao longo das colinas Oeste, Leste e Sul
	local forestTotal = 42
	for i = 1, forestTotal do
		local a = (i / forestTotal) * math.pi * 2 + 0.08
		local rad = 528 + math.noise(i * 0.72, 2.5) * 26
		local fx = math.cos(a) * rad
		local fz = math.sin(a) * rad
		if not VillageTerrain.IsFlatVillagePad(fx, fz, 14) and fz > -390 then
			local gy = sampleGroundY(fx, fz)
			buildRichTree(treesModel, "PerimeterForest_" .. tostring(i), Vector3.new(fx, gy, fz), 26 + (i % 4) * 3, 1.35, false, i * 1.71, false)
		end
	end

	-- Arbustos em camadas, tufos de vegetação e pedras irregulares nas bordas da praça e ao longo do rio
	local decorModel = Instance.new("Model")
	decorModel.Name = "BushesTuftsAndRocks"
	decorModel.Parent = foliageFolder

	local bushSpots = {
		{ X = -108, Z = -90, S = 1.2, Blos = true },
		{ X = -90, Z = -108, S = 1.1, Blos = false },
		{ X = 108, Z = -90, S = 1.2, Blos = true },
		{ X = 90, Z = -108, S = 1.1, Blos = false },
		{ X = -108, Z = 90, S = 1.2, Blos = true },
		{ X = 108, Z = 90, S = 1.2, Blos = true },
		{ X = 166, Z = -140, S = 1.3, Blos = false },
		{ X = 166, Z = -24, S = 1.2, Blos = true },
		{ X = 166, Z = 26, S = 1.2, Blos = false },
		{ X = 166, Z = 152, S = 1.3, Blos = true },
		{ X = -34, Z = 138, S = 1.1, Blos = false },
		{ X = 34, Z = 138, S = 1.1, Blos = false },
	}
	for idx, b in bushSpots do
		local gy = sampleGroundY(b.X, b.Z)
		buildLayeredBush(decorModel, "Shrub_" .. tostring(idx), Vector3.new(b.X, gy, b.Z), b.S, b.Blos, idx * 1.35)
		buildGrassTuft(decorModel, "GrassTuft_" .. tostring(idx), Vector3.new(b.X + 3.2, gy, b.Z - 2.4), 1.1, idx * 2.1)
	end

	-- Pedras variadas ao longo das margens naturais do rio (longe das 3 pontes)
	for idx = 1, 22 do
		local rz = -340 + idx * 32
		if math.abs(rz + 160) > 24 and math.abs(rz) > 24 and math.abs(rz - 180) > 24 then
			local rx = VillageTerrain.RiverCenterX(rz)
			local side = if idx % 2 == 0 then 1 else -1
			local rockX = rx + side * (17.8 + (idx % 3) * 1.4)
			local gy = sampleGroundY(rockX, rz)
			buildIrregularRockCluster(decorModel, "RiverBankRock_" .. tostring(idx), Vector3.new(rockX, gy - 0.3, rz), 0.9 + (idx % 3) * 0.28, idx * 37)
			if idx % 2 == 0 then
				buildGrassTuft(decorModel, "RiverGrass_" .. tostring(idx), Vector3.new(rockX + side * 2.8, gy, rz + 2.2), 1.2, idx * 1.7)
			end
		end
	end
end

return VillageNature
