--!strict
-- VillageTerrain.luau
-- Camada de Terreno, Pavimentação Viária Contínua e Rio Real do mapa "Village":
--   • Consome exclusivamente coordenadas de VillageLayout.luau (zero placas isoladas).
--   • Vale plano em Y = 0 na zona urbana (|X| <= 165, |Z| <= 160) e montanhas multi-oitavas em Terrain (zero esferas lisas).
--   • Praça Central (R = 52) com padrão geométrico em Slate, medalhão central (R = 14) e anel de passeio (R = 52..62).
--   • 4 Avenidas contínuas via buildRoadSegment(p1, p2, width) com calçadas (+0.18), meio-fio e stepping stones até cada porta.
--   • Rio real em Workspace.Terrain (Enum.Material.Water) com muros de contenção em pedra + musgo nas margens.

local Workspace = game:GetService("Workspace")

local VillageLayout = require(script.Parent:WaitForChild("VillageLayout"))

local VillageTerrain = {}

local PALETTE = {
	PlazaStone = Color3.fromRGB(178, 171, 158),
	PlazaBand = Color3.fromRGB(108, 108, 114),
	DuelEarth = Color3.fromRGB(148, 132, 108),
	PromenadeStone = Color3.fromRGB(185, 178, 165),
	RoadBed = Color3.fromRGB(162, 152, 134),
	Sidewalk = Color3.fromRGB(185, 178, 165),
	CurbDark = Color3.fromRGB(108, 106, 102),
	SteppingStone = Color3.fromRGB(144, 142, 138),
	BankWallDark = Color3.fromRGB(80, 84, 92),
	BankWallMid = Color3.fromRGB(106, 110, 116),
	MossGreen = Color3.fromRGB(72, 114, 54),
	TimberDark = Color3.fromRGB(66, 44, 30),
	TimberMid = Color3.fromRGB(106, 70, 44),
	RoofSlate = Color3.fromRGB(40, 46, 60),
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

local function makeRing(
	parent: Instance,
	name: string,
	centerPos: Vector3,
	radius: number,
	segments: number,
	thickness: number,
	height: number,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean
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
			Vector3.new(thickness, height, chord + 0.35),
			CFrame.lookAt(mid, p1),
			color,
			material,
			canCollide,
			false,
			canCollide
		)
	end
end

function VillageTerrain.IsFlatUrbanZone(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	local b = VillageLayout.ValleyBounds
	if math.abs(x) <= (b.UrbanFlatHalfX + m) and math.abs(z) <= (b.UrbanFlatHalfZ + m) then
		return true
	end
	-- Corredor externo frontal do Portão Sul
	if math.abs(x) <= (28 + m) and z >= 135 and z <= (230 + m) then
		return true
	end
	return false
end

function VillageTerrain.RiverCenterX(z: number): number
	return VillageLayout.GetRiverCenterX(z)
end

-- =========================================================================
-- 1. TERRENO ORGÂNICO MULTI-OITAVAS + RIO ESCAVADO EM ENUM.MATERIAL.WATER
-- =========================================================================

local function buildVoxelValleyAndRiver()
	local terrain = Workspace.Terrain
	terrain:Clear()

	pcall(function()
		terrain.Decoration = true
	end)
	pcall(function()
		terrain.WaterColor = Color3.fromRGB(38, 118, 132)
		terrain.WaterTransparency = 0.42
		terrain.WaterReflectance = 0.65
		terrain.WaterWaveSize = 0.18
		terrain.WaterWaveSpeed = 11
	end)

	-- Base do vale perfeitamente plana em Y = 0 (alinhada a múltiplos de 4 studs)
	terrain:FillBlock(CFrame.new(0, -12, 0), Vector3.new(960, 24, 960), Enum.Material.Grass)
	terrain:FillBlock(CFrame.new(0, -28, 0), Vector3.new(960, 16, 960), Enum.Material.Rock)

	-- Zona urbana central nivelada e limpa (|X| <= 168, |Z| <= 164)
	terrain:FillBlock(CFrame.new(0, 48, 0), Vector3.new(336, 96, 328), Enum.Material.Air)

	-- Montanhas assimétricas além da vila usando math.noise multi-oitavas (baixa + alta frequência, ZERO esferas)
	local ridgeBands = {
		{ R = 194, Slices = 56, BaseH = 24, AmpH = 26, ColW = 24 },
		{ R = 232, Slices = 60, BaseH = 52, AmpH = 38, ColW = 32 },
		{ R = 284, Slices = 48, BaseH = 84, AmpH = 48, ColW = 44 },
	}
	for bIdx, band in ridgeBands do
		for s = 1, band.Slices do
			local a = (s / band.Slices) * math.pi * 2 + bIdx * 0.13
			local lowOct = math.noise(math.cos(a) * 1.4, math.sin(a) * 1.4, bIdx * 2.3)
			local midOct = math.noise(math.cos(a) * 3.8 + 4.1, math.sin(a) * 3.8 - 2.7, bIdx)
			local highOct = math.noise(math.cos(a) * 8.2 - 1.9, math.sin(a) * 8.2 + 5.3, bIdx * 1.7)

			local rad = band.R + lowOct * 16 + midOct * 7
			local px = math.cos(a) * rad
			local pz = math.sin(a) * rad

			local rx = VillageLayout.GetRiverCenterX(pz)
			local nearRiverGorge = math.abs(px - rx) < (VillageLayout.River.HalfWidth + band.ColW * 0.7) and math.abs(pz) <= 190

			if not nearRiverGorge and pz > -186 and not VillageTerrain.IsFlatUrbanZone(px, pz, band.ColW * 0.65) then
				local height = math.max(12, band.BaseH + (lowOct + 0.35) * band.AmpH + midOct * 14 + highOct * 6)
				local w = band.ColW + midOct * 8
				local d = band.ColW * (0.85 + math.abs(highOct) * 0.35)
				local yaw = a + lowOct * 0.7 + highOct * 0.35
				local tiltX = highOct * 0.14
				local tiltZ = midOct * 0.14

				local mainMat = if bIdx == 1
					then (if lowOct > 0.15 then Enum.Material.Rock else Enum.Material.LeafyGrass)
					elseif bIdx == 2 then (if lowOct > -0.05 then Enum.Material.Rock else Enum.Material.Slate)
					else (if midOct > 0 then Enum.Material.Slate else Enum.Material.Rock)

				-- Colunas/prismas angulados esculpidos em Terrain (sem PartType.Ball!)
				terrain:FillBlock(
					CFrame.new(px, height * 0.42 - 6, pz) * CFrame.Angles(tiltX, yaw, tiltZ),
					Vector3.new(w, height * 0.88 + 12, d),
					mainMat
				)
				-- Crista superior irregular de vegetação ou ardósia
				local capMat = if height < 62 or highOct > 0.08 then Enum.Material.LeafyGrass else Enum.Material.Slate
				terrain:FillBlock(
					CFrame.new(px + midOct * 5, height * 0.86 - 2, pz + lowOct * 5) * CFrame.Angles(-tiltZ, yaw + 0.5, tiltX),
					Vector3.new(w * 0.72, math.max(8, height * 0.24), d * 0.68),
					capMat
				)
			end
		end
	end

	-- Escavação e preenchimento do Rio Real ao longo de GetRiverCenterX(z)
	local rSpec = VillageLayout.River
	for z = rSpec.MinZ, rSpec.MaxZ, 2.5 do
		local rx = VillageLayout.GetRiverCenterX(z)
		-- 1) Limpa canal com Air
		terrain:FillBlock(CFrame.new(rx, 8.0, z), Vector3.new(rSpec.ChannelWidth, 18.0, 4.0), Enum.Material.Air)
		-- 2) Leito rochoso/arenoso em Y = -10..-6.8
		local bedMat = if math.noise(z * 0.09, 2.1) > 0.05 then Enum.Material.Sand else Enum.Material.Rock
		terrain:FillBlock(CFrame.new(rx, -8.6, z), Vector3.new(rSpec.ChannelWidth + 4, 3.6, 4.0), bedMat)
	end
	for z = rSpec.MinZ, rSpec.MaxZ, 2.5 do
		local rx = VillageLayout.GetRiverCenterX(z)
		-- 3) Volume contínuo de água viva de Y = -7.0 até Y = -0.45
		local waterH = rSpec.WaterSurfaceY - rSpec.BedBottomY
		local waterCenterY = (rSpec.WaterSurfaceY + rSpec.BedBottomY) * 0.5
		terrain:FillBlock(CFrame.new(rx, waterCenterY, z), Vector3.new(rSpec.ChannelWidth, waterH, 4.0), Enum.Material.Water)
	end
end

-- =========================================================================
-- 2. MUROS DE CONTENÇÃO EM PEDRA COM MUSGO NAS MARGENS DO RIO
-- =========================================================================

local function isAtBridgeHead(z: number): boolean
	for _, b in VillageLayout.Bridges do
		if math.abs(z - b.CenterZ) <= (b.Width * 0.5 + 1.5) then
			return true
		end
	end
	return false
end

local function buildRiverRetainingWalls(parent: Instance)
	local bankModel = Instance.new("Model")
	bankModel.Name = "RiverRetainingWalls"
	bankModel.Parent = parent

	local stepZ = 6.0
	local halfW = VillageLayout.River.HalfWidth
	for z = -152, 148, stepZ do
		local zNext = z + stepZ
		local rx0 = VillageLayout.GetRiverCenterX(z)
		local rx1 = VillageLayout.GetRiverCenterX(zNext)
		local zMid = (z + zNext) * 0.5

		for _, side in { -1, 1 } do
			local p0 = Vector3.new(rx0 + side * (halfW + 0.6), -1.8, z)
			local p1 = Vector3.new(rx1 + side * (halfW + 0.6), -1.8, zNext)
			local segLen = (p1 - p0).Magnitude + 0.35
			local segCF = CFrame.lookAt((p0 + p1) * 0.5, p1)

			-- Base submersa contínua do muro de contenção
			makePart(bankModel, "BankLower", Vector3.new(1.8, 3.8, segLen), segCF, PALETTE.BankWallDark, Enum.Material.Cobblestone, true, true)

			if not isAtBridgeHead(zMid) then
				-- Fiada superior escalonada em Slate + detalhes de musgo e rochas naturais
				makePart(bankModel, "BankCoping", Vector3.new(1.5, 0.55, segLen * 0.96), segCF * CFrame.new(side * 0.15, 2.1, 0), PALETTE.BankWallMid, Enum.Material.Slate, true, true)
				if math.noise(zMid * 0.14, side * 3.1) > -0.05 then
					makePart(bankModel, "BankMoss", Vector3.new(1.1, 0.16, segLen * 0.65), segCF * CFrame.new(side * 0.2, 2.42, 0), PALETTE.MossGreen, Enum.Material.LeafyGrass, false, false, false)
				end
				if (math.floor(math.abs(z)) % 18) == 0 then
					local rockYaw = (z * 13) % 360
					makeWedge(bankModel, "BankRock", Vector3.new(2.4, 1.5, 2.0), segCF * CFrame.new(-side * 0.85, 1.3, 0) * CFrame.Angles(0, math.rad(rockYaw), 0), PALETTE.BankWallDark, Enum.Material.Rock, true, true)
				end
			end
		end
	end
end

-- =========================================================================
-- 3. PRAÇA CENTRAL (R = 52), ANEL DE PASSEIO (52..62) E 4 AVENIDAS CONTÍNUAS
-- =========================================================================

local function isInAvenueMouth(angleRad: number): boolean
	-- Aberturas das 4 avenidas nos ângulos 0 (+X), pi/2 (+Z), pi (-X), -pi/2 (-Z)
	local dirs = {
		{ Vec = Vector2.new(0, -1), HalfSpan = 13.0 }, -- Norte (W=24)
		{ Vec = Vector2.new(0, 1), HalfSpan = 12.0 },  -- Sul (W=22)
		{ Vec = Vector2.new(-1, 0), HalfSpan = 10.0 }, -- Oeste (W=18)
		{ Vec = Vector2.new(1, 0), HalfSpan = 10.0 },  -- Leste (W=18)
	}
	local pt = Vector2.new(math.cos(angleRad) * 57, math.sin(angleRad) * 57)
	for _, d in dirs do
		local forwardDot = pt.X * d.Vec.X + pt.Y * d.Vec.Y
		if forwardDot > 36 then
			local perp = math.abs(pt.X * (-d.Vec.Y) + pt.Y * d.Vec.X)
			if perp <= d.HalfSpan then
				return true
			end
		end
	end
	return false
end

local function buildCentralPlaza(parent: Instance)
	local m = Instance.new("Model")
	m.Name = "CentralPlaza"
	m.Parent = parent

	local pSpec = VillageLayout.Plaza
	-- Piso principal circular R = 52 em Y = 0.02 (colisão limpa e totalmente plana)
	makeCylinder(m, "PlazaMainDisc", pSpec.CombatRadius * 2, 0.04, CFrame.new(0, 0.01, 0), PALETTE.PlazaStone, Enum.Material.Concrete, true, false)

	-- Padrão geométrico japonês em Slate (Y = 0.03): anéis concêntricos e 8 raios sutis
	makeRing(m, "PlazaBandInner", Vector3.new(0, 0.025, 0), 26, 36, 0.85, 0.03, PALETTE.PlazaBand, Enum.Material.Slate, false)
	makeRing(m, "PlazaBandMid", Vector3.new(0, 0.025, 0), 39, 48, 0.95, 0.03, PALETTE.PlazaBand, Enum.Material.Slate, false)
	makeRing(m, "PlazaBandOuter", Vector3.new(0, 0.025, 0), 51.4, 56, 1.15, 0.03, PALETTE.CurbDark, Enum.Material.Slate, false)

	for spoke = 0, 3 do
		local ang = math.rad(spoke * 45)
		makePart(
			m,
			"PlazaSpoke_" .. tostring(spoke),
			Vector3.new(0.85, 0.02, pSpec.CombatRadius * 2 - 1.2),
			CFrame.new(0, 0.026, 0) * CFrame.Angles(0, ang, 0),
			PALETTE.PlazaBand,
			Enum.Material.Slate,
			false,
			false,
			false
		)
	end

	-- Medalhão central discreto para destaque dos duelos (R = 14)
	makeCylinder(m, "DuelMedallion", pSpec.MedallionRadius * 2, 0.035, CFrame.new(0, 0.022, 0), PALETTE.DuelEarth, Enum.Material.Cobblestone, false, false, false)
	makeRing(m, "DuelMedallionRim", Vector3.new(0, 0.028, 0), pSpec.MedallionRadius, 28, 0.9, 0.03, PALETTE.CurbDark, Enum.Material.Slate, false)

	-- Anel de calçadão/passeio (R = 52..62) com meio-fio rebaixado Y = 0.12 e aberturas suaves nas 4 avenidas
	local ringSegs = 48
	local midR = (pSpec.PromenadeInnerRadius + pSpec.PromenadeOuterRadius) * 0.5 -- 57
	local bandW = pSpec.PromenadeOuterRadius - pSpec.PromenadeInnerRadius -- 10
	for i = 1, ringSegs do
		local a0 = ((i - 1) / ringSegs) * math.pi * 2
		local a1 = (i / ringSegs) * math.pi * 2
		local aMid = (a0 + a1) * 0.5
		local p0 = Vector3.new(math.cos(a0) * midR, pSpec.PromenadeHeight * 0.5, math.sin(a0) * midR)
		local p1 = Vector3.new(math.cos(a1) * midR, pSpec.PromenadeHeight * 0.5, math.sin(a1) * midR)
		local chord = (p1 - p0).Magnitude + 0.55
		local segCF = CFrame.lookAt((p0 + p1) * 0.5, p1)

		if isInAvenueMouth(aMid) then
			-- Leito contínuo rebaixado na boca das 4 avenidas (Y = 0.03)
			makePart(m, "AvenueMouth_" .. tostring(i), Vector3.new(bandW + 0.4, 0.06, chord), CFrame.new(segCF.Position.X, 0.015, segCF.Position.Z) * (segCF - segCF.Position), PALETTE.RoadBed, Enum.Material.Cobblestone, true, false)
		else
			makePart(m, "PromenadeWalk_" .. tostring(i), Vector3.new(bandW, pSpec.PromenadeHeight, chord), segCF, PALETTE.PromenadeStone, Enum.Material.Concrete, true, false)
			local curbIn0 = Vector3.new(math.cos(a0) * pSpec.PromenadeInnerRadius, 0.07, math.sin(a0) * pSpec.PromenadeInnerRadius)
			local curbIn1 = Vector3.new(math.cos(a1) * pSpec.PromenadeInnerRadius, 0.07, math.sin(a1) * pSpec.PromenadeInnerRadius)
			makePart(m, "PromenadeCurbIn_" .. tostring(i), Vector3.new(0.55, 0.14, (curbIn1 - curbIn0).Magnitude + 0.25), CFrame.lookAt((curbIn0 + curbIn1) * 0.5, curbIn1), PALETTE.CurbDark, Enum.Material.Slate, true, false)
		end
	end
end

local function buildRoadSegment(parent: Instance, id: string, p1: Vector3, p2: Vector3, width: number, hasSidewalks: boolean)
	local delta = p2 - p1
	local length = delta.Magnitude
	if length < 0.2 then
		return
	end
	local mid = (p1 + p2) * 0.5
	local dirCF = CFrame.lookAt(Vector3.new(mid.X, 0, mid.Z), Vector3.new(p2.X, 0, p2.Z))

	-- Leito principal da via (Y = 0.03, RGB(162, 152, 134), Cobblestone)
	makePart(parent, id .. "_Bed", Vector3.new(width, 0.06, length + 0.4), dirCF * CFrame.new(0, 0.015, 0), PALETTE.RoadBed, Enum.Material.Cobblestone, true, false)

	if hasSidewalks then
		local curbW = VillageLayout.Plaza.CurbWidth -- 0.5
		local sideW = VillageLayout.Plaza.SidewalkWidth -- 3.5
		local sideH = VillageLayout.Plaza.SidewalkHeight -- 0.18
		for _, sSign in { -1, 1 } do
			local tag = if sSign < 0 then "L" else "R"
			local curbX = sSign * (width * 0.5 + curbW * 0.5)
			local walkX = sSign * (width * 0.5 + curbW + sideW * 0.5)
			makePart(parent, string.format("%s_Curb_%s", id, tag), Vector3.new(curbW, sideH + 0.04, length), dirCF * CFrame.new(curbX, (sideH + 0.04) * 0.5, 0), PALETTE.CurbDark, Enum.Material.Slate, true, false)
			makePart(parent, string.format("%s_Sidewalk_%s", id, tag), Vector3.new(sideW, sideH, length), dirCF * CFrame.new(walkX, sideH * 0.5, 0), PALETTE.Sidewalk, Enum.Material.Concrete, true, false)
		end
	else
		-- Bordas discretas de pedra para travessas de pedestres sem calçada larga
		for _, sSign in { -1, 1 } do
			local curbX = sSign * (width * 0.5 + 0.25)
			makePart(parent, id .. "_Edge", Vector3.new(0.5, 0.10, length), dirCF * CFrame.new(curbX, 0.05, 0), PALETTE.CurbDark, Enum.Material.Slate, true, false)
		end
	end
end

local function buildSteppingStones(parent: Instance)
	local stonesModel = Instance.new("Model")
	stonesModel.Name = "SteppingStones"
	stonesModel.Parent = parent

	-- 1) Pedras de passo ligando a porta de cada um dos 27 lotes diretamente à calçada!
	for idx, plot in VillageLayout.BuildingPlots do
		local a = plot.SidewalkPos
		local b = plot.DoorPos
		for step = 1, 2 do
			local t = step / 3
			local pos = a:Lerp(b, t)
			local yaw = plot.Yaw + (step % 2 == 0 and 8 or -8)
			makePart(
				stonesModel,
				string.format("DoorStep_%d_%d", idx, step),
				Vector3.new(2.2, 0.12, 1.05),
				CFrame.new(pos.X, 0.06, pos.Z) * CFrame.Angles(0, math.rad(yaw), 0),
				PALETTE.SteppingStone,
				Enum.Material.Slate,
				true,
				false
			)
		end
	end

	-- 2) Cruzamentos pavimentados + pedras de travessia nas intersecções
	for idx, inter in VillageLayout.Intersections do
		makePart(
			stonesModel,
			"CrossroadBed_" .. tostring(idx),
			Vector3.new(inter.SizeX + 0.8, 0.06, inter.SizeZ + 0.8),
			CFrame.new(inter.Center.X, 0.015, inter.Center.Z),
			PALETTE.RoadBed,
			Enum.Material.Cobblestone,
			true,
			false
		)
		for s = -2, 2 do
			makePart(
				stonesModel,
				string.format("CrossStone_%d_%d", idx, s),
				Vector3.new(1.5, 0.08, 2.4),
				CFrame.new(inter.Center.X + s * 2.8, 0.035, inter.Center.Z - inter.SizeZ * 0.5),
				PALETTE.SteppingStone,
				Enum.Material.Slate,
				false,
				false,
				false
			)
			makePart(
				stonesModel,
				string.format("CrossStoneS_%d_%d", idx, s),
				Vector3.new(1.5, 0.08, 2.4),
				CFrame.new(inter.Center.X + s * 2.8, 0.035, inter.Center.Z + inter.SizeZ * 0.5),
				PALETTE.SteppingStone,
				Enum.Material.Slate,
				false,
				false,
				false
			)
		end
	end
end

-- Muro tradicional em madeira escura e pedra nas bordas Oeste e Leste da vila (sem paredes brancas!)
local function buildTraditionalPerimeterFence(parent: Instance)
	local fence = Instance.new("Model")
	fence.Name = "TraditionalPerimeterFence"
	fence.Parent = parent

	local halfX = VillageLayout.SouthGate.WallHalfSpanX -- 166
	local startZ = -168
	local segCount = 14
	local segLen = (VillageLayout.SouthGate.GateZ - startZ) / segCount
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "W" else "E"
		local wallX = side * halfX
		for i = 1, segCount do
			local cz = startZ + (i - 0.5) * segLen
			makePart(fence, string.format("Base_%s_%d", tag, i), Vector3.new(3.8, 5.3, segLen + 0.3), CFrame.new(wallX, 0.65, cz), PALETTE.BankWallDark, Enum.Material.Cobblestone, true, true)
			makePart(fence, string.format("Plank_%s_%d", tag, i), Vector3.new(2.6, 6.8, segLen), CFrame.new(wallX, 6.6, cz), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)
			makePart(fence, string.format("Post_%s_%d", tag, i), Vector3.new(3.4, 13.0, 1.6), CFrame.new(wallX, 4.5, cz - segLen * 0.5), PALETTE.TimberDark, Enum.Material.Wood, true, true)
			makeWedge(fence, string.format("CapIn_%s_%d", tag, i), Vector3.new(segLen + 0.4, 1.5, 2.6), CFrame.new(wallX - side * 1.25, 10.7, cz) * CFrame.Angles(0, math.rad(if side < 0 then -90 else 90), 0), PALETTE.RoofSlate, Enum.Material.Slate, true, true)
			makeWedge(fence, string.format("CapOut_%s_%d", tag, i), Vector3.new(segLen + 0.4, 1.5, 2.6), CFrame.new(wallX + side * 1.25, 10.7, cz) * CFrame.Angles(0, math.rad(if side < 0 then 90 else -90), 0), PALETTE.RoofSlate, Enum.Material.Slate, true, true)
		end
	end
end

function VillageTerrain.Build(archFolder: Folder)
	local roadsModel = Instance.new("Model")
	roadsModel.Name = "PlazaRoadsAndRiverBanks"
	roadsModel.Parent = archFolder

	buildVoxelValleyAndRiver()
	buildRiverRetainingWalls(roadsModel)
	buildCentralPlaza(roadsModel)

	for _, seg in VillageLayout.RoadSegments do
		buildRoadSegment(roadsModel, seg.Id, seg.P1, seg.P2, seg.Width, seg.HasSidewalks)
	end

	buildSteppingStones(roadsModel)
	buildTraditionalPerimeterFence(roadsModel)
end

return VillageTerrain
