--!strict
-- VillageTerrain.luau
-- Camada 1 do mapa "Village": Terreno orgânico, praça central perfeitamente plana em Y = 0,
-- caminhos de terra batida/pedra, rio lateral vivo com margens naturais, colinas periféricas
-- e muro tradicional de madeira escura + pedra (eliminando paredes brancas chapadas e lombadas no centro).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local VillageTerrain = {}

local PALETTE = {
	PlazaTileMain = Color3.fromRGB(168, 162, 150),
	PlazaTileAlt = Color3.fromRGB(154, 148, 136),
	PlazaSeam = Color3.fromRGB(108, 106, 102),
	CurbSlate = Color3.fromRGB(84, 88, 96),
	CurbCobble = Color3.fromRGB(118, 118, 122),
	RoadEarth = Color3.fromRGB(152, 128, 96),
	RoadStone = Color3.fromRGB(132, 130, 126),
	BedGrass = Color3.fromRGB(78, 126, 58),
	TimberDark = Color3.fromRGB(68, 44, 30),
	TimberMid = Color3.fromRGB(108, 72, 46),
	StoneDark = Color3.fromRGB(76, 80, 90),
	StoneMid = Color3.fromRGB(106, 110, 118),
	RoofDarkSlate = Color3.fromRGB(38, 44, 58),
	GoldTrim = Color3.fromRGB(214, 172, 74),
	LanternGlow = Color3.fromRGB(255, 206, 120),
	CrateWood = Color3.fromRGB(146, 104, 66),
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
	respawnDelay: number?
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
	p.CanCollide = true
	p.CanQuery = true
	p.CanTouch = false
	p.CastShadow = true
	p.Locked = true
	p:SetAttribute("Destructible", true)
	p:SetAttribute("VoxelMinSize", minVoxel or 2.2)
	p:SetAttribute("DestructionRespawn", respawnDelay or 14)
	p.Parent = parent
	CollectionService:AddTag(p, Constants.Destruction.Tag)
	return p
end

local function makeRing(
	parent: Instance,
	name: string,
	centerPos: Vector3,
	radius: number,
	segments: number,
	thickness: number,
	color: Color3,
	material: Enum.Material
)
	for i = 1, segments do
		local a0 = ((i - 1) / segments) * math.pi * 2
		local a1 = (i / segments) * math.pi * 2
		local p0 = centerPos + Vector3.new(math.cos(a0) * radius, 0, math.sin(a0) * radius)
		local p1 = centerPos + Vector3.new(math.cos(a1) * radius, 0, math.sin(a1) * radius)
		local chord = (p1 - p0).Magnitude
		local mid = (p0 + p1) * 0.5
		makePart(
			parent,
			name .. "_" .. tostring(i),
			Vector3.new(thickness, 0.06, chord + 0.35),
			CFrame.lookAt(mid, p1),
			color,
			material,
			false,
			false,
			false
		)
	end
end

function VillageTerrain.IsFlatVillagePad(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	if math.abs(x) <= (504 + m) and z >= (-376 - m) and z <= (456 + m) then
		return true
	end
	if math.abs(x) <= (72 + m) and z >= (420 - m) and z <= (640 + m) then
		return true
	end
	return false
end

function VillageTerrain.RiverCenterX(z: number): number
	-- Meandro suave do canal/rio lateral em X ~ 236 (mantendo pontes livres em Z = -160, 0, +180)
	return 236 + math.sin(z * 0.0085) * 4.5
end

-- =========================================================================
-- 1. TERRENO ORGÂNICO EM WORKSPACE.TERRAIN (ALINHADO A MÚLTIPLOS DE 4)
-- =========================================================================

local function buildVoxelTerrain()
	local terrain = Workspace.Terrain
	terrain:Clear()

	pcall(function()
		terrain.Decoration = true
	end)
	pcall(function()
		terrain.WaterWaveSize = 0.22
		terrain.WaterWaveSpeed = 12
		terrain.WaterTransparency = 0.38
		terrain.WaterReflectance = 0.65
		terrain.WaterColor = Color3.fromRGB(48, 158, 198)
	end)

	-- Planície base 2800x2800 com topo exato em Y = 0 (alinhado à grade de 4 studs)
	terrain:FillBlock(CFrame.new(0, -16, 0), Vector3.new(2800, 32, 2800), Enum.Material.Grass)
	terrain:FillBlock(CFrame.new(0, -28, 0), Vector3.new(2800, 16, 2800), Enum.Material.Rock)

	-- Piso urbano contínuo e perfeitamente plano sob a vila (zero mistura de voxel irregular no centro)
	terrain:FillBlock(CFrame.new(0, -2, 40), Vector3.new(980, 4, 832), Enum.Material.Ground)
	-- Áreas ajardinadas do Parque Leste em grama viva plana em Y = 0
	terrain:FillBlock(CFrame.new(172, -2, 20), Vector3.new(64, 4, 660), Enum.Material.LeafyGrass)
	-- Garante que a praça central e toda a zona de spawn/dummies fiquem 100% niveladas e limpas em Y = 0
	terrain:FillBlock(CFrame.new(0, 64, 0), Vector3.new(264, 128, 264), Enum.Material.Air)
	terrain:FillBlock(CFrame.new(0, -2, 0), Vector3.new(264, 4, 264), Enum.Material.Ground)

	-- Escavação orgânica do rio lateral (X ~ 236, Z = -364..+400) + leito arenoso/rochoso + água viva
	for z = -364, 400, 8 do
		local rx = VillageTerrain.RiverCenterX(z)
		terrain:FillCylinder(CFrame.new(rx, 8, z), 22, 20, Enum.Material.Air)
		terrain:FillCylinder(CFrame.new(rx, -8, z), 6, 22, if math.noise(z * 0.05, 1.3) > 0 then Enum.Material.Sand else Enum.Material.Rock)
		terrain:FillCylinder(CFrame.new(rx, -3, z), 6, 18.5, Enum.Material.Water)

		-- Margens naturais de areia e LeafyGrass ao longo do rio (fora dos trechos das pontes)
		if math.abs(z + 160) > 22 and math.abs(z) > 22 and math.abs(z - 180) > 22 then
			for _, side in { -1, 1 } do
				local bankX = rx + side * 20.5
				local bankMat = if math.noise(bankX * 0.08, z * 0.08) > 0.1 then Enum.Material.LeafyGrass else Enum.Material.Sand
				terrain:FillCylinder(CFrame.new(bankX, -2, z), 4, 4.5, bankMat)
			end
		end
	end

	-- Colinas suaves ao redor do perímetro (Leste, Oeste, Sul) eliminando qualquer parede chapada
	local knollCount = 56
	for i = 1, knollCount do
		local a = (i / knollCount) * math.pi * 2 + 0.14
		local r = 532 + math.noise(math.cos(a) * 2.2, math.sin(a) * 2.2) * 32
		local kx = math.cos(a) * r
		local kz = math.sin(a) * r
		local ballR = 26 + math.abs(math.noise(i * 0.67, 1.9)) * 18
		if not VillageTerrain.IsFlatVillagePad(kx, kz, ballR + 10) and kz > -390 then
			local nMat = math.noise(kx * 0.025, kz * 0.025)
			local mat = if nMat > 0.12 then Enum.Material.LeafyGrass elseif nMat > -0.22 then Enum.Material.Grass else Enum.Material.Ground
			local crownY = -ballR * 0.35 + math.abs(math.noise(kx * 0.02, kz * 0.02)) * 14
			terrain:FillBall(Vector3.new(kx, crownY, kz), ballR, mat)
			terrain:FillCylinder(CFrame.new(kx, -4, kz), 8, ballR * 1.15, Enum.Material.Grass)
		end
	end

	-- Cordilheira rochosa orgânica fechando o horizonte em 3 anéis (Oeste, Leste, Sul e flancos Norte)
	local ringSpecs = {
		{ R = 608, Slices = 44, BaseH = 54, AmpH = 44, BaseW = 72 },
		{ R = 772, Slices = 48, BaseH = 112, AmpH = 68, BaseW = 98 },
		{ R = 964, Slices = 36, BaseH = 172, AmpH = 88, BaseW = 132 },
	}
	for rIdx, spec in ringSpecs do
		for s = 1, spec.Slices do
			local a = (s / spec.Slices) * math.pi * 2 + rIdx * 0.11
			local r = spec.R + math.noise(math.cos(a) * 2.0, math.sin(a) * 2.0, rIdx * 2.1) * 42
			local px = math.cos(a) * r
			local pz = math.sin(a) * r
			if not VillageTerrain.IsFlatVillagePad(px, pz, spec.BaseW * 0.72) and pz > -460 then
				local n1 = math.noise(px * 0.009, pz * 0.009, rIdx)
				local n2 = math.noise(px * 0.022 + 4.1, pz * 0.022 - 3.7, rIdx)
				local h = math.max(26, spec.BaseH + (n1 + 0.35) * spec.AmpH + n2 * 18)
				local footprint = spec.BaseW + n2 * 14
				local coreMat = if rIdx >= 2 then Enum.Material.Rock else Enum.Material.Grass
				local ridgeMat = if rIdx == 1
					then Enum.Material.LeafyGrass
					elseif rIdx == 2 then (if n1 > 0.06 then Enum.Material.Rock else Enum.Material.LeafyGrass)
					else (if n1 > 0 then Enum.Material.Slate else Enum.Material.Basalt)

				terrain:FillCylinder(CFrame.new(px, h * 0.36 - 6, pz), h * 0.76 + 12, footprint * 0.92, coreMat)
				for lobe = 1, 2 do
					local la = a + lobe * 2.1 + n2 * 1.3
					local lx = px + math.cos(la) * footprint * (0.30 + lobe * 0.12)
					local lz = pz + math.sin(la) * footprint * (0.30 + lobe * 0.12)
					local lr = footprint * (0.56 - lobe * 0.08) + math.abs(n1) * 10
					local ly = h * (0.56 + (2 - lobe) * 0.15) - lr * 0.32
					terrain:FillBall(Vector3.new(lx, ly, lz), lr, if lobe == 1 then ridgeMat else coreMat)
				end
				terrain:FillBall(Vector3.new(px + n2 * 8, h - footprint * 0.20, pz + n1 * 8), footprint * 0.48, ridgeMat)
			end
		end
	end
end

-- =========================================================================
-- 2. PAVIMENTAÇÃO DETALHADA DA PRAÇA, MEIO-FIO CHANFRADO, CAMINHOS E CANTEIROS
-- =========================================================================

local function buildBeveledCurbRun(parent: Instance, name: string, centerPos: Vector3, lengthX: number, widthZ: number, yawDeg: number)
	local cf = CFrame.new(centerPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makePart(parent, name .. "_Core", Vector3.new(lengthX, 0.55, widthZ), cf * CFrame.new(0, 0.275, 0), PALETTE.CurbSlate, Enum.Material.Slate, true, true)
	makeWedge(parent, name .. "_BevelF", Vector3.new(lengthX, 0.55, 0.7), cf * CFrame.new(0, 0.275, widthZ * 0.5 + 0.35) * CFrame.Angles(0, math.rad(180), 0), PALETTE.CurbCobble, Enum.Material.Cobblestone, true, false)
	makeWedge(parent, name .. "_BevelB", Vector3.new(lengthX, 0.55, 0.7), cf * CFrame.new(0, 0.275, -widthZ * 0.5 - 0.35), PALETTE.CurbCobble, Enum.Material.Cobblestone, true, false)
end

local function buildCentralPlazaAndRoads(parent: Instance, propsFolder: Folder)
	local m = Instance.new("Model")
	m.Name = "PlazaAndRoads"
	m.Parent = parent

	-- Laje central perfeitamente plana (CanCollide = false sobre o terreno sólido Y = 0 -> zero degrau/lombada)
	makePart(m, "PlazaBaseSlab", Vector3.new(236, 0.08, 236), CFrame.new(0, 0.02, 0), PALETTE.PlazaTileMain, Enum.Material.Pavement, false, false, false)

	-- Divisões arquitetônicas da praça em lajotas claras/escuras e juntas em pedra
	for gx = -2, 2 do
		for gz = -2, 2 do
			if (gx + gz) % 2 == 0 then
				makePart(m, string.format("PlazaQuad_%d_%d", gx, gz), Vector3.new(44, 0.05, 44), CFrame.new(gx * 46, 0.04, gz * 46), PALETTE.PlazaTileAlt, Enum.Material.Cobblestone, false, false, false)
			end
		end
	end
	for i = -2, 2 do
		local off = i * 46
		makePart(m, "PlazaSeamNS_" .. tostring(i), Vector3.new(1.1, 0.06, 234), CFrame.new(off, 0.045, 0), PALETTE.PlazaSeam, Enum.Material.Slate, false, false, false)
		makePart(m, "PlazaSeamEW_" .. tostring(i), Vector3.new(234, 0.06, 1.1), CFrame.new(0, 0.045, off), PALETTE.PlazaSeam, Enum.Material.Slate, false, false, false)
	end

	-- Anéis cerimoniais rentes ao chão (sem obstáculo no spawn/dummies)
	makeCylinder(m, "CenterStoneMedallion", 28, 0.06, CFrame.new(0, 0.045, 0), PALETTE.StoneDark, Enum.Material.Slate, false, false, false)
	makeRing(m, "CenterGoldRing", Vector3.new(0, 0.06, 0), 14.5, 28, 0.65, PALETTE.GoldTrim, Enum.Material.SmoothPlastic)
	makeRing(m, "MidDuelRing", Vector3.new(0, 0.06, 0), 48, 40, 1.0, PALETTE.CurbCobble, Enum.Material.Cobblestone)
	makeRing(m, "OuterPlazaRing", Vector3.new(0, 0.06, 0), 96, 56, 1.5, PALETTE.StoneDark, Enum.Material.Slate)

	-- Caminhos principais de terra batida e pedra ligando Praça -> Mansão Norte, Portão Sul, Oeste e Leste
	makePart(m, "NorthMansionApproach", Vector3.new(44, 0.08, 92), CFrame.new(0, 0.03, -164), PALETTE.RoadStone, Enum.Material.Cobblestone, false, false, false)
	makePart(m, "NorthApproachTrimL", Vector3.new(1.8, 0.35, 92), CFrame.new(-22.8, 0.16, -164), PALETTE.CurbSlate, Enum.Material.Slate, true, false)
	makePart(m, "NorthApproachTrimR", Vector3.new(1.8, 0.35, 92), CFrame.new(22.8, 0.16, -164), PALETTE.CurbSlate, Enum.Material.Slate, true, false)

	makePart(m, "SouthGateRoad", Vector3.new(48, 0.08, 326), CFrame.new(0, 0.03, 281), PALETTE.RoadEarth, Enum.Material.Cobblestone, false, false, false)
	makePart(m, "SouthRoadTrimL", Vector3.new(2.0, 0.35, 322), CFrame.new(-25.0, 0.16, 280), PALETTE.CurbSlate, Enum.Material.Slate, true, false)
	makePart(m, "SouthRoadTrimR", Vector3.new(2.0, 0.35, 322), CFrame.new(25.0, 0.16, 280), PALETTE.CurbSlate, Enum.Material.Slate, true, false)

	makePart(m, "WestCrosstownRoad", Vector3.new(350, 0.08, 40), CFrame.new(-294, 0.03, 0), PALETTE.RoadStone, Enum.Material.Cobblestone, false, false, false)
	makePart(m, "EastParkWalkway", Vector3.new(96, 0.08, 34), CFrame.new(166, 0.03, 0), PALETTE.RoadEarth, Enum.Material.Cobblestone, false, false, false)
	makePart(m, "WestMarketAve", Vector3.new(32, 0.08, 600), CFrame.new(-195, 0.03, 45), PALETTE.RoadStone, Enum.Material.Cobblestone, false, false, false)
	makePart(m, "WestMidAve", Vector3.new(30, 0.08, 600), CFrame.new(-305, 0.03, 45), PALETTE.RoadEarth, Enum.Material.Ground, false, false, false)

	-- Meio-fio chanfrado em pedra nas 4 entradas da Praça (deixando aberturas de 48 studs livres)
	for _, side in { -1, 1 } do
		buildBeveledCurbRun(m, "PlazaCurbN_" .. tostring(side), Vector3.new(side * 71, 0, -118), 90, 2.2, 0)
		buildBeveledCurbRun(m, "PlazaCurbS_" .. tostring(side), Vector3.new(side * 71, 0, 118), 90, 2.2, 0)
		buildBeveledCurbRun(m, "PlazaCurbW_" .. tostring(side), Vector3.new(-118, 0, side * 71), 90, 2.2, 90)
		buildBeveledCurbRun(m, "PlazaCurbE_" .. tostring(side), Vector3.new(118, 0, side * 71), 90, 2.2, 90)
	end

	-- 4 Canteiros gramados com borda de pedra nos cantos da Praça (em X/Z = ±100, totalmente fora da zona de luta)
	for idx, spec in {
		{ X = -100, Z = -100, Yaw = 45 },
		{ X = 100, Z = -100, Yaw = -45 },
		{ X = -100, Z = 100, Yaw = 135 },
		{ X = 100, Z = 100, Yaw = -135 },
	} do
		local bedCF = CFrame.new(spec.X, 0, spec.Z) * CFrame.Angles(0, math.rad(spec.Yaw), 0)
		makePart(m, "GardenBedRim_" .. tostring(idx), Vector3.new(26, 1.3, 26), bedCF * CFrame.new(0, 0.65, 0), PALETTE.CurbSlate, Enum.Material.Slate, true, true)
		makePart(m, "GardenBedSoil_" .. tostring(idx), Vector3.new(23, 1.45, 23), bedCF * CFrame.new(0, 0.68, 0), PALETTE.BedGrass, Enum.Material.LeafyGrass, true, true)
		makeDestructiblePart(propsFolder, "PlazaCornerWall_" .. tostring(idx), Vector3.new(18, 3.6, 2.2), bedCF * CFrame.new(0, 1.8, -16), PALETTE.StoneMid, Enum.Material.Cobblestone, 2.2, 16)
	end
end

-- =========================================================================
-- 3. MURO PERIMETRAL TRADICIONAL (MADEIRA ESCURA + PEDRA, ZERO PAREDE BRANCA)
-- =========================================================================

local function buildTraditionalPerimeterWall(parent: Instance)
	local wallModel = Instance.new("Model")
	wallModel.Name = "TraditionalPerimeterFences"
	wallModel.Parent = parent

	for _, side in { -1, 1 } do
		local tag = if side < 0 then "W" else "E"
		local wallX = side * 498
		local segCount = 26
		local segLen = 32
		local startZ = -362

		for i = 1, segCount do
			local cz = startZ + (i - 0.5) * segLen
			-- Base em pedra rústica + corpo em madeira escura + telhadinho inclinado de ardósia
			makePart(wallModel, string.format("FenceStone_%s_%d", tag, i), Vector3.new(5.6, 5.2, segLen + 0.4), CFrame.new(wallX, 2.2, cz), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
			makePart(wallModel, string.format("FenceTimber_%s_%d", tag, i), Vector3.new(4.0, 9.6, segLen), CFrame.new(wallX, 9.4, cz), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)
			makePart(wallModel, string.format("FencePost_%s_%d", tag, i), Vector3.new(5.0, 15.6, 2.2), CFrame.new(wallX, 7.8, cz - segLen * 0.5), PALETTE.TimberDark, Enum.Material.Wood, true, true)
			makeWedge(wallModel, string.format("FenceCapIn_%s_%d", tag, i), Vector3.new(segLen + 0.6, 2.2, 3.8), CFrame.new(wallX - side * 1.8, 15.3, cz) * CFrame.Angles(0, math.rad(if side < 0 then -90 else 90), 0), PALETTE.RoofDarkSlate, Enum.Material.Slate, true, true)
			makeWedge(wallModel, string.format("FenceCapOut_%s_%d", tag, i), Vector3.new(segLen + 0.6, 2.2, 3.8), CFrame.new(wallX + side * 1.8, 15.3, cz) * CFrame.Angles(0, math.rad(if side < 0 then 90 else -90), 0), PALETTE.RoofDarkSlate, Enum.Material.Slate, true, true)
			makePart(wallModel, string.format("FenceRidge_%s_%d", tag, i), Vector3.new(1.0, 0.7, segLen + 0.6), CFrame.new(wallX, 16.5, cz), PALETTE.TimberDark, Enum.Material.Wood, false, true)
		end
	end
end

function VillageTerrain.Build(archFolder: Folder, propsFolder: Folder)
	buildVoxelTerrain()
	buildCentralPlazaAndRoads(archFolder, propsFolder)
	buildTraditionalPerimeterWall(archFolder)
end

return VillageTerrain
