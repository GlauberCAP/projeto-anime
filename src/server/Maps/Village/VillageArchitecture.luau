--!strict
-- VillageArchitecture.luau
-- Etapa 2 do mapa "Village": Arquitetura 3D detalhada em camadas reais (sem "casas caixinha"):
--   • BuildCouncilMansion (80+ peças): escadaria, pórtico de 4 pilares vermelhos, torre cilíndrica
--     com 2 níveis de telhado cônico/octogonal em beiral curvo, medalhão em SurfaceGui e alas de 2 andares.
--   • BuildVillageHouses: 4 modelos arquitetônicos distintos (Casa Tradicional 2 Andares,
--     Comércio de Esquina, Sobrado Urbano com caixa d'água/dutos/AC/escada externa, Quiosque de Macarrão),
--     além de 3 pontes curvas com tábuas individuais, pilares no rio e ponteiras douradas.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local VillageTerrain = require(script.Parent:WaitForChild("VillageTerrain"))

local VillageArchitecture = {}

local EXTRA_LIGHT_TAG = "VillageExtraLight"

local PALETTE = {
	PlasterCream = Color3.fromRGB(234, 221, 194),
	PlasterBeige = Color3.fromRGB(220, 202, 170),
	PlasterOchre = Color3.fromRGB(214, 184, 136),
	PlasterBrick = Color3.fromRGB(186, 120, 96),
	PlasterSage = Color3.fromRGB(194, 202, 184),
	TimberDark = Color3.fromRGB(64, 42, 28),
	TimberMid = Color3.fromRGB(112, 74, 46),
	TimberLight = Color3.fromRGB(148, 106, 68),
	LacquerRed = Color3.fromRGB(178, 38, 34),
	CrimsonRoof = Color3.fromRGB(168, 46, 38),
	SlateRoof = Color3.fromRGB(46, 54, 72),
	SlateDark = Color3.fromRGB(32, 38, 52),
	StoneDark = Color3.fromRGB(72, 76, 86),
	StoneMid = Color3.fromRGB(104, 108, 118),
	StoneLight = Color3.fromRGB(134, 138, 146),
	GateGreen = Color3.fromRGB(64, 98, 74),
	MetalGrey = Color3.fromRGB(122, 128, 138),
	MetalDark = Color3.fromRGB(58, 62, 70),
	GoldTrim = Color3.fromRGB(224, 178, 74),
	ShojiWarm = Color3.fromRGB(246, 218, 158),
	ShojiCool = Color3.fromRGB(198, 214, 224),
	LanternGlow = Color3.fromRGB(255, 198, 110),
	AwningRed = Color3.fromRGB(184, 52, 44),
	AwningCream = Color3.fromRGB(238, 228, 206),
}

-- =========================================================================
-- HELPERS BASE DE GEOMETRIA E RELEVO 3D
-- =========================================================================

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

local function makeBeamPart(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	width: number,
	height: number,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean,
	castShadow: boolean?
): Part
	local delta = b - a
	local length = math.max(delta.Magnitude, 0.15)
	local mid = (a + b) * 0.5
	local cf = if delta.Magnitude > 1e-4 then CFrame.lookAt(mid, b) else CFrame.new(mid)
	return makePart(
		parent,
		name,
		Vector3.new(width, height, length),
		cf,
		color,
		material,
		canCollide,
		if castShadow ~= nil then castShadow else true,
		canCollide
	)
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

local function attachExtraPointLight(host: BasePart, color: Color3, brightness: number, range: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = host
	CollectionService:AddTag(light, EXTRA_LIGHT_TAG)
end

-- =========================================================================
-- HELPERS ARQUITETURAIS COM RELEVO 3D REAL (ZERO "CASAS CAIXINHA")
-- =========================================================================

-- Janela recuada em nicho real com moldura externa (+0.38 studs), grade shoji e parapeito (+0.55 studs)
local function addRecessedWindow(
	parent: Instance,
	name: string,
	wallCenterCF: CFrame,
	winW: number,
	winH: number,
	isWarmLit: boolean,
	gridCols: number?
)
	local cols = gridCols or 2
	local frameThick = 0.28
	local frameDepth = 0.65

	-- Fundo recuado dentro da espessura da parede (-0.32 studs atrás da face externa)
	local glassCol = if isWarmLit then PALETTE.ShojiWarm else PALETTE.ShojiCool
	local glassMat = if isWarmLit then Enum.Material.SmoothPlastic else Enum.Material.Glass
	local pane = makePart(parent, name .. "_Pane", Vector3.new(winW - 0.3, winH - 0.3, 0.18), wallCenterCF * CFrame.new(0, 0, -0.32), glassCol, glassMat, false, false, false)
	if not isWarmLit then
		pane.Transparency = 0.25
	end

	-- Nicho interno escuro simulando profundidade de batente
	makePart(parent, name .. "_RecessTop", Vector3.new(winW, 0.22, 0.55), wallCenterCF * CFrame.new(0, winH * 0.5 - 0.11, -0.15), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)

	-- Moldura externa protuberante em madeira escura (+0.35 studs à frente da parede)
	makePart(parent, name .. "_Lintel", Vector3.new(winW + 0.7, frameThick + 0.1, frameDepth), wallCenterCF * CFrame.new(0, winH * 0.5 + frameThick * 0.4, 0.16), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)
	makePart(parent, name .. "_JambL", Vector3.new(frameThick, winH, frameDepth), wallCenterCF * CFrame.new(-winW * 0.5 - frameThick * 0.35, 0, 0.14), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)
	makePart(parent, name .. "_JambR", Vector3.new(frameThick, winH, frameDepth), wallCenterCF * CFrame.new(winW * 0.5 + frameThick * 0.35, 0, 0.14), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)

	-- Parapeito inferior saliente (+0.55 studs)
	makePart(parent, name .. "_Sill", Vector3.new(winW + 0.95, 0.32, 0.95), wallCenterCF * CFrame.new(0, -winH * 0.5 - 0.14, 0.26), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)

	-- Grade fina em cruz (shoji kumiko) apoiada sobre o vidro recuado
	makePart(parent, name .. "_CrossH", Vector3.new(winW - 0.2, 0.14, 0.20), wallCenterCF * CFrame.new(0, 0, -0.16), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
	for c = 1, cols do
		local xOff = -winW * 0.5 + (c / (cols + 1)) * winW
		makePart(parent, name .. "_CrossV_" .. tostring(c), Vector3.new(0.14, winH - 0.2, 0.20), wallCenterCF * CFrame.new(xOff, 0, -0.16), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
	end
end

-- Parede com núcleo recuado + pilares externos salientes (+0.38 studs) + vigas horizontais
local function addFramedStructure(
	parent: Instance,
	baseCF: CFrame,
	w: number,
	h: number,
	d: number,
	plinthH: number,
	wallColor: Color3,
	floors: number
)
	-- 1) Fundação em pedra elevada + degraus na entrada frontal (+Z)
	makePart(parent, "StoneFoundation", Vector3.new(w + 1.4, plinthH + 1.2, d + 1.4), baseCF * CFrame.new(0, (plinthH - 1.2) * 0.5, 0), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makePart(parent, "FoundationCap", Vector3.new(w + 1.7, 0.42, d + 1.7), baseCF * CFrame.new(0, plinthH, 0), PALETTE.StoneMid, Enum.Material.Slate, true, true)
	makePart(parent, "EntryStep1", Vector3.new(6.8, 0.65, 2.2), baseCF * CFrame.new(0, 0.32, d * 0.5 + 1.4), PALETTE.StoneMid, Enum.Material.Cobblestone, true, true)
	makePart(parent, "EntryStep2", Vector3.new(5.6, 0.65, 1.3), baseCF * CFrame.new(0, 0.96, d * 0.5 + 0.8), PALETTE.StoneLight, Enum.Material.Slate, true, true)

	-- 2) Núcleo de reboco quente ligeiramente recuado para permitir janelas e vigas externas
	local bodyCenterY = plinthH + h * 0.5
	makePart(parent, "PlasterCore", Vector3.new(w - 0.45, h, d - 0.45), baseCF * CFrame.new(0, bodyCenterY, 0), wallColor, Enum.Material.SmoothPlastic, true, true)

	-- 3) Pilares de madeira nos 4 cantos + pilastras intermediárias + vigas horizontais salientes (+0.38 studs)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			makePart(parent, "CornerPost", Vector3.new(1.05, h + 0.4, 1.05), baseCF * CFrame.new(sx * (w * 0.5 - 0.12), bodyCenterY, sz * (d * 0.5 - 0.12)), PALETTE.TimberDark, Enum.Material.Wood, true, true)
		end
	end
	for f = 1, floors do
		local beamY = plinthH + (f / floors) * h
		makePart(parent, "FloorBelt_" .. tostring(f), Vector3.new(w + 0.55, 0.72, d + 0.55), baseCF * CFrame.new(0, beamY - 0.25, 0), PALETTE.TimberDark, Enum.Material.Wood, false, true)
	end
	-- Travessas verticais externas na frente/fundo e laterais para ritmo japonês
	for _, sx in { -w * 0.24, w * 0.24 } do
		makePart(parent, "FrontStud", Vector3.new(0.46, h, 0.52), baseCF * CFrame.new(sx, bodyCenterY, d * 0.5 - 0.05), PALETTE.TimberDark, Enum.Material.Wood, false, true)
		makePart(parent, "BackStud", Vector3.new(0.46, h, 0.52), baseCF * CFrame.new(sx, bodyCenterY, -d * 0.5 + 0.05), PALETTE.TimberDark, Enum.Material.Wood, false, true)
	end
end

-- Telhado japonês em 2 águas com beiral largo (2.2 studs), caibros visíveis embaixo e cumeeira com pontas elevadas
local function addJapanesePitchedRoof(
	parent: Instance,
	baseCF: CFrame,
	roofY: number,
	w: number,
	d: number,
	roofH: number,
	roofColor: Color3
)
	local overhang = 2.3
	local ridgeLen = w + overhang * 2
	local slopeRun = d * 0.5 + overhang

	makeWedge(parent, "RoofSlopeF", Vector3.new(ridgeLen, roofH, slopeRun), baseCF * CFrame.new(0, roofY + roofH * 0.5, slopeRun * 0.5) * CFrame.Angles(0, math.rad(180), 0), roofColor, Enum.Material.Slate, true, true)
	makeWedge(parent, "RoofSlopeB", Vector3.new(ridgeLen, roofH, slopeRun), baseCF * CFrame.new(0, roofY + roofH * 0.5, -slopeRun * 0.5), roofColor, Enum.Material.Slate, true, true)

	-- Caibros / vigas visíveis por baixo dos beirais frontal e traseiro
	local rafterCount = math.max(4, math.floor(w / 4.2))
	for r = 0, rafterCount do
		local rx = -w * 0.5 + (r / rafterCount) * w
		makePart(parent, "RafterF_" .. tostring(r), Vector3.new(0.36, 0.42, overhang + 1.0), baseCF * CFrame.new(rx, roofY - 0.25, d * 0.5 + overhang * 0.42) * CFrame.Angles(math.rad(-14), 0, 0), PALETTE.TimberDark, Enum.Material.Wood, false, true)
		makePart(parent, "RafterB_" .. tostring(r), Vector3.new(0.36, 0.42, overhang + 1.0), baseCF * CFrame.new(rx, roofY - 0.25, -d * 0.5 - overhang * 0.42) * CFrame.Angles(math.rad(14), 0, 0), PALETTE.TimberDark, Enum.Material.Wood, false, true)
	end

	-- Cumeeira grossa no topo com pontas levemente elevadas nas extremidades
	makePart(parent, "RoofRidgeBeam", Vector3.new(ridgeLen + 0.8, 1.05, 1.45), baseCF * CFrame.new(0, roofY + roofH + 0.35, 0), PALETTE.SlateDark, Enum.Material.Metal, true, true)
	for _, endSide in { -1, 1 } do
		makeWedge(parent, "RidgeTip_" .. tostring(endSide), Vector3.new(1.5, 1.45, 2.2), baseCF * CFrame.new(endSide * (ridgeLen * 0.5 + 0.6), roofY + roofH + 0.85, 0) * CFrame.Angles(0, math.rad(if endSide < 0 then 90 else -90), 0), PALETTE.SlateDark, Enum.Material.Metal, false, true)
	end
end

-- =========================================================================
-- 1. MANSÃO DO CONSELHO HEROICA (110+ PEÇAS, 2 NÍVEIS CÔNICOS + PÓRTICO + ALAS)
-- =========================================================================

function VillageArchitecture.BuildCouncilMansion(archFolder: Folder, propsFolder: Folder)
	local m = Instance.new("Model")
	m.Name = "CouncilMansion"
	m.Parent = archFolder

	local cx, cz = 0, -280
	local terraceTop = 8.0

	-- A. Terraço elevado + escadaria monumental com corrimãos baixos em pedra
	makePart(m, "TerraceCore", Vector3.new(168, 9.2, 98), CFrame.new(cx, 3.4, cz - 10), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makePart(m, "TerraceDeck", Vector3.new(170, 0.8, 100), CFrame.new(cx, terraceTop - 0.4, cz - 10), PALETTE.StoneLight, Enum.Material.Slate, true, true)

	local stairSteps = 14
	for s = 1, stairSteps do
		local h = (s / stairSteps) * terraceTop
		local sz = -204 - (s - 0.5) * 2.0
		makePart(m, "GrandStep_" .. tostring(s), Vector3.new(44, h + 1.2, 2.3), CFrame.new(cx, h * 0.5 - 0.6, sz), PALETTE.StoneLight, Enum.Material.Cobblestone, true, true)
	end
	for _, side in { -1, 1 } do
		makePart(m, "StairRailWall_" .. tostring(side), Vector3.new(2.6, 10.6, 29), CFrame.new(side * 23.4, 4.9, -218), PALETTE.StoneDark, Enum.Material.Slate, true, true)
		makePart(m, "StairRailCap_" .. tostring(side), Vector3.new(3.2, 0.6, 29.6), CFrame.new(side * 23.4, 10.4, -218), PALETTE.StoneMid, Enum.Material.Slate, true, true)
	end

	-- B. Pórtico frontal coberto com 4 pilares vermelhos laqueados, bases em pedra e lanternas suspensas
	local porticoZ = cz + 36
	makePart(m, "PorticoLanding", Vector3.new(28, 0.9, 14), CFrame.new(cx, terraceTop + 0.35, porticoZ), PALETTE.StoneDark, Enum.Material.Slate, true, true)
	for _, px in { -10.5, -4.2, 4.2, 10.5 } do
		makePart(m, "PorticoStoneBase", Vector3.new(2.2, 1.4, 2.2), CFrame.new(cx + px, terraceTop + 1.3, porticoZ + 5.2), PALETTE.StoneMid, Enum.Material.Slate, true, true)
		makeCylinder(m, "PorticoRedPillar", 1.55, 11.2, CFrame.new(cx + px, terraceTop + 7.5, porticoZ + 5.2), PALETTE.LacquerRed, Enum.Material.SmoothPlastic, true, true)
	end
	makePart(m, "PorticoHeaderBeam", Vector3.new(27, 1.6, 13), CFrame.new(cx, terraceTop + 13.4, porticoZ), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	addJapanesePitchedRoof(m, CFrame.new(cx, 0, porticoZ), terraceTop + 14.0, 26, 12, 4.8, PALETTE.CrimsonRoof)

	for _, lx in { -7.2, 7.2 } do
		makePart(m, "HangingCord", Vector3.new(0.18, 1.8, 0.18), CFrame.new(cx + lx, terraceTop + 12.1, porticoZ + 3.2), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
		local lantern = makeCylinder(m, "PorticoLantern", 1.8, 2.4, CFrame.new(cx + lx, terraceTop + 10.2, porticoZ + 3.2), PALETTE.CrimsonRoof, Enum.Material.Neon, false, false, false)
		attachExtraPointLight(lantern, PALETTE.LanternGlow, 1.6, 28)
	end

	-- Porta dupla recuada da Mansão
	makePart(m, "EntryDoorFrame", Vector3.new(11, 10.2, 1.8), CFrame.new(cx, terraceTop + 5.2, cz + 29.4), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	makePart(m, "EntryDoorL", Vector3.new(4.2, 8.6, 0.8), CFrame.new(cx - 2.2, terraceTop + 4.5, cz + 29.1), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)
	makePart(m, "EntryDoorR", Vector3.new(4.2, 8.6, 0.8), CFrame.new(cx + 2.2, terraceTop + 4.5, cz + 29.1), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)

	-- C. Torre cilíndrica central detalhada (colunas verticais, molduras, varanda e 2 níveis de telhado cônico/octogonal)
	makeCylinder(m, "TowerPlinth", 62.5, 2.4, CFrame.new(cx, terraceTop + 1.0, cz), PALETTE.StoneMid, Enum.Material.Cobblestone, true, true)
	makeCylinder(m, "TowerDrumLower", 58, 28, CFrame.new(cx, terraceTop + 16, cz), PALETTE.PlasterCream, Enum.Material.SmoothPlastic, true, true)
	makeCylinder(m, "TowerMidBelt", 60.5, 1.4, CFrame.new(cx, terraceTop + 16, cz), PALETTE.TimberDark, Enum.Material.Wood, false, true)

	for i = 1, 16 do
		local a = (i / 16) * math.pi * 2
		local colPos = Vector3.new(cx + math.cos(a) * 29.2, terraceTop + 16, cz + math.sin(a) * 29.2)
		makePart(m, "TowerColumn_" .. tostring(i), Vector3.new(1.5, 28.5, 1.6), CFrame.lookAt(colPos, Vector3.new(cx, terraceTop + 16, cz)), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	end

	-- Varanda panorâmica do 2º pavimento + guarda-corpo e caibros inferiores
	local balY = terraceTop + 30.2
	makeCylinder(m, "TowerBalconyDeck", 70, 1.4, CFrame.new(cx, balY, cz), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	local railSegs = 28
	for i = 1, railSegs do
		local a0 = ((i - 1) / railSegs) * math.pi * 2
		local a1 = (i / railSegs) * math.pi * 2
		local p0 = Vector3.new(cx + math.cos(a0) * 34.4, balY + 3.0, cz + math.sin(a0) * 34.4)
		local p1 = Vector3.new(cx + math.cos(a1) * 34.4, balY + 3.0, cz + math.sin(a1) * 34.4)
		makeBeamPart(m, "BalconyTopRail_" .. tostring(i), p0, p1, 0.5, 0.45, PALETTE.LacquerRed, Enum.Material.Wood, true, true)
		makePart(m, "BalconyBaluster_" .. tostring(i), Vector3.new(0.45, 2.8, 0.45), CFrame.new(p0.X, balY + 1.5, p0.Z), PALETTE.TimberDark, Enum.Material.Wood, false, true)
		if i % 2 == 0 then
			local bCF = CFrame.lookAt(Vector3.new(cx + math.cos(a0) * 31.8, balY - 0.9, cz + math.sin(a0) * 31.8), Vector3.new(cx, balY - 0.9, cz))
			makePart(m, "BalconyBracket_" .. tostring(i), Vector3.new(0.6, 1.0, 5.0), bCF, PALETTE.TimberDark, Enum.Material.Wood, false, true)
		end
	end

	-- Segundo pavimento cilíndrico + janelas recuadas radiais
	local upperCenterY = balY + 9.2
	makeCylinder(m, "TowerDrumUpper", 46, 17, CFrame.new(cx, upperCenterY, cz), PALETTE.PlasterBeige, Enum.Material.SmoothPlastic, true, true)
	makeCylinder(m, "TowerUpperBelt", 48, 1.1, CFrame.new(cx, balY + 17.5, cz), PALETTE.TimberDark, Enum.Material.Wood, false, true)
	for i = 1, 10 do
		local a = (i / 10) * math.pi * 2 + 0.31
		local wPos = Vector3.new(cx + math.cos(a) * 23.0, upperCenterY, cz + math.sin(a) * 23.0)
		local wCF = CFrame.lookAt(wPos, Vector3.new(cx + math.cos(a) * 40, upperCenterY, cz + math.sin(a) * 40))
		addRecessedWindow(m, "UpperTowerWin_" .. tostring(i), wCF, 4.2, 5.2, true, 2)
	end

	-- Medalhão circular tradicional em SurfaceGui nítida (brasão geométrico original sem copyright)
	local medBase = makePart(m, "MedallionRim", Vector3.new(1.0, 11.4, 11.4), CFrame.new(cx, upperCenterY + 0.6, cz + 23.0) * CFrame.Angles(0, math.rad(-90), 0), PALETTE.GoldTrim, Enum.Material.Metal, false, true, false)
	medBase.Shape = Enum.PartType.Cylinder
	local medPlate = makePart(m, "MedallionPlate", Vector3.new(1.1, 9.8, 9.8), CFrame.new(cx, upperCenterY + 0.6, cz + 23.15) * CFrame.Angles(0, math.rad(-90), 0), PALETTE.PlasterCream, Enum.Material.SmoothPlastic, false, true, false)
	medPlate.Shape = Enum.PartType.Cylinder
	local gui = Instance.new("SurfaceGui")
	gui.Name = "MansionCrestGui"
	gui.Face = Enum.NormalId.Right
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 36
	gui.Parent = medPlate

	local crestBg = Instance.new("Frame")
	crestBg.Size = UDim2.fromScale(0.76, 0.76)
	crestBg.Position = UDim2.fromScale(0.12, 0.12)
	crestBg.BackgroundColor3 = PALETTE.LacquerRed
	crestBg.BorderSizePixel = 0
	crestBg.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = crestBg

	local innerDiamond = Instance.new("Frame")
	innerDiamond.AnchorPoint = Vector2.new(0.5, 0.5)
	innerDiamond.Position = UDim2.fromScale(0.5, 0.5)
	innerDiamond.Size = UDim2.fromScale(0.46, 0.46)
	innerDiamond.Rotation = 45
	innerDiamond.BackgroundColor3 = PALETTE.GoldTrim
	innerDiamond.BorderSizePixel = 0
	innerDiamond.Parent = crestBg

	local crestRing = Instance.new("Frame")
	crestRing.AnchorPoint = Vector2.new(0.5, 0.5)
	crestRing.Position = UDim2.fromScale(0.5, 0.5)
	crestRing.Size = UDim2.fromScale(0.24, 0.24)
	crestRing.BackgroundColor3 = PALETTE.PlasterCream
	crestRing.BorderSizePixel = 0
	crestRing.Parent = crestBg
	local innerCorner = Instance.new("UICorner")
	innerCorner.CornerRadius = UDim.new(1, 0)
	innerCorner.Parent = crestRing
	medPlate.Transparency = 0

	-- 2 Níveis de telhado cônico/octogonal vermelho-carmesim com beirais radiais salientes e ponta ornamental
	local roof1Y = balY + 18.0
	local roof1Specs = {
		{ D = 58, H = 2.0, Y = roof1Y + 0.8 },
		{ D = 50, H = 3.2, Y = roof1Y + 3.0 },
		{ D = 38, H = 2.8, Y = roof1Y + 5.6 },
	}
	for idx, tier in roof1Specs do
		makeCylinder(m, "RoofTier1_" .. tostring(idx), tier.D, tier.H, CFrame.new(cx, tier.Y, cz), PALETTE.CrimsonRoof, Enum.Material.Slate, true, true)
	end
	for i = 1, 12 do
		local a = (i / 12) * math.pi * 2
		local eavePos = Vector3.new(cx + math.cos(a) * 26.5, roof1Y + 1.2, cz + math.sin(a) * 26.5)
		makeWedge(m, "RoofRib1_" .. tostring(i), Vector3.new(2.2, 2.8, 9.5), CFrame.lookAt(eavePos, Vector3.new(cx, roof1Y + 1.2, cz)), PALETTE.SlateDark, Enum.Material.Slate, false, true, false)
	end

	-- Segundo nível (coroamento superior + torreão + ponta dourada)
	makeCylinder(m, "LanternDrumTop", 26, 7.5, CFrame.new(cx, roof1Y + 10.2, cz), PALETTE.PlasterBeige, Enum.Material.SmoothPlastic, true, true)
	local roof2Y = roof1Y + 14.0
	makeCylinder(m, "RoofTier2_A", 34, 2.2, CFrame.new(cx, roof2Y + 0.8, cz), PALETTE.CrimsonRoof, Enum.Material.Slate, true, true)
	makeCylinder(m, "RoofTier2_B", 24, 3.0, CFrame.new(cx, roof2Y + 3.2, cz), PALETTE.CrimsonRoof, Enum.Material.Slate, true, true)
	makeCylinder(m, "RoofTier2_C", 13, 2.8, CFrame.new(cx, roof2Y + 5.8, cz), PALETTE.CrimsonRoof, Enum.Material.Slate, true, true)
	makeCylinder(m, "RoofFinialBase", 6.2, 2.2, CFrame.new(cx, roof2Y + 8.0, cz), PALETTE.GoldTrim, Enum.Material.Metal, false, true)
	makeCylinder(m, "RoofFinialSpire", 1.5, 6.2, CFrame.new(cx, roof2Y + 11.4, cz), PALETTE.GoldTrim, Enum.Material.Metal, false, true)

	-- D. Alas laterais de 2 andares com janelas recuadas, marquises, varandas, mureta no topo e bandeiras vermelhas
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "West" else "East"
		local wx = side * 56
		local wz = -282
		local wingCF = CFrame.new(wx, terraceTop, wz)
		addFramedStructure(m, wingCF, 44, 26, 36, 1.4, PALETTE.PlasterCream, 2)

		-- Marquise intermediária entre 1º e 2º andar na fachada Sul
		makeWedge(m, tag .. "MidMarquise", Vector3.new(45, 2.2, 4.6), wingCF * CFrame.new(0, 13.8, 20.0) * CFrame.Angles(0, math.rad(180), 0), PALETTE.CrimsonRoof, Enum.Material.Slate, true, true)
		-- Varanda no 2º andar + guarda-corpo
		makePart(m, tag .. "BalconyDeck", Vector3.new(34, 0.75, 4.8), wingCF * CFrame.new(0, 15.2, 20.2), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)
		makePart(m, tag .. "BalconyRail", Vector3.new(34, 2.5, 0.45), wingCF * CFrame.new(0, 16.6, 22.4), PALETTE.LacquerRed, Enum.Material.Wood, true, true)

		-- Janelas recuadas reais nos 2 andares (frente e lateral externa)
		for _, jx in { -14, -4.5, 4.5, 14 } do
			addRecessedWindow(m, tag .. "WinF1_" .. tostring(jx), wingCF * CFrame.new(jx, 7.6, 17.8), 4.0, 4.8, true, 2)
			addRecessedWindow(m, tag .. "WinF2_" .. tostring(jx), wingCF * CFrame.new(jx, 20.6, 17.8), 4.0, 4.8, true, 2)
		end

		-- Mureta/parapeito no topo das alas + telhado em camadas
		local roofTopY = terraceTop + 27.4
		makePart(m, tag .. "ParapetN", Vector3.new(45.5, 2.6, 1.2), CFrame.new(wx, roofTopY + 1.3, wz - 17.4), PALETTE.StoneLight, Enum.Material.Slate, true, true)
		makePart(m, tag .. "ParapetS", Vector3.new(45.5, 2.6, 1.2), CFrame.new(wx, roofTopY + 1.3, wz + 17.4), PALETTE.StoneLight, Enum.Material.Slate, true, true)
		addJapanesePitchedRoof(m, wingCF, 27.4, 42, 34, 8.6, PALETTE.SlateRoof)

		-- Bandeiras decorativas verticais vermelhas (sem emblemas oficiais)
		for _, bx in { -19.5, 19.5 } do
			makePart(m, tag .. "BannerRod", Vector3.new(3.2, 0.4, 0.4), wingCF * CFrame.new(bx, 24.5, 18.6), PALETTE.GoldTrim, Enum.Material.Metal, false, true)
			makePart(m, tag .. "BannerCloth", Vector3.new(2.5, 10.5, 0.22), wingCF * CFrame.new(bx, 19.0, 18.6), PALETTE.LacquerRed, Enum.Material.Fabric, false, true, false)
			makePart(m, tag .. "BannerTrim", Vector3.new(1.5, 1.5, 0.28), wingCF * CFrame.new(bx, 20.2, 18.65) * CFrame.Angles(0, 0, math.rad(45)), PALETTE.GoldTrim, Enum.Material.Fabric, false, false, false)
		end
	end

	-- Pequenos bancos e caixas junto ao terraço integrados ao DestructionService
	for _, bx in { -34, 34 } do
		makeDestructiblePart(propsFolder, "TerraceSupplyCrate_" .. tostring(bx), Vector3.new(3.4, 3.4, 3.4), CFrame.new(bx, terraceTop + 1.7, -238), PALETTE.TimberLight, Enum.Material.WoodPlanks, 1.8, 14)
	end
end

-- =========================================================================
-- 2. QUATRO MODELOS ARQUITETÔNICOS DISTINTOS DA VILA
-- =========================================================================

-- Modelo 1: Casa Tradicional de 2 Andares (telhado em duas águas + varanda + janelas shoji recuadas)
local function buildTraditionalTwoStoryHouse(
	parent: Instance,
	propsFolder: Folder,
	name: string,
	posXZ: Vector3,
	sizeWHD: Vector3,
	yawDeg: number,
	wallCol: Color3,
	roofCol: Color3
)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local w, h, d = sizeWHD.X, sizeWHD.Y, sizeWHD.Z
	local baseCF = CFrame.new(posXZ.X, 0, posXZ.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local plinthH = 1.4

	addFramedStructure(m, baseCF, w, h, d, plinthH, wallCol, 2)

	-- Porta de correr recuada + pequeno toldo de madeira sobre a porta
	makePart(m, "DoorRecess", Vector3.new(4.8, 7.0, 0.4), baseCF * CFrame.new(0, plinthH + 3.5, d * 0.5 - 0.35), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)
	makePart(m, "DoorFrameL", Vector3.new(0.4, 7.2, 0.8), baseCF * CFrame.new(-2.6, plinthH + 3.6, d * 0.5 + 0.05), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	makePart(m, "DoorFrameR", Vector3.new(0.4, 7.2, 0.8), baseCF * CFrame.new(2.6, plinthH + 3.6, d * 0.5 + 0.05), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	makeDestructiblePart(propsFolder, name .. "_DoorAwning", Vector3.new(7.4, 0.45, 3.0), baseCF * CFrame.new(0, plinthH + 7.6, d * 0.5 + 1.3) * CFrame.Angles(math.rad(16), 0, 0), roofCol, Enum.Material.WoodPlanks, 2.0, 14)

	-- Janelas recuadas no 1º e 2º andar + varanda de madeira no 2º andar
	local winOffsetX = w * 0.30
	addRecessedWindow(m, "Win1L", baseCF * CFrame.new(-winOffsetX, plinthH + 4.2, d * 0.5 - 0.1), 3.6, 4.0, true, 2)
	addRecessedWindow(m, "Win1R", baseCF * CFrame.new(winOffsetX, plinthH + 4.2, d * 0.5 - 0.1), 3.6, 4.0, true, 2)
	addRecessedWindow(m, "Win2L", baseCF * CFrame.new(-winOffsetX, plinthH + h * 0.72, d * 0.5 - 0.1), 3.8, 4.2, true, 2)
	addRecessedWindow(m, "Win2R", baseCF * CFrame.new(winOffsetX, plinthH + h * 0.72, d * 0.5 - 0.1), 3.8, 4.2, true, 2)
	addRecessedWindow(m, "WinSideL", baseCF * CFrame.new(-w * 0.5 + 0.1, plinthH + h * 0.72, 0) * CFrame.Angles(0, math.rad(-90), 0), 4.0, 4.0, false, 2)
	addRecessedWindow(m, "WinSideR", baseCF * CFrame.new(w * 0.5 - 0.1, plinthH + h * 0.72, 0) * CFrame.Angles(0, math.rad(90), 0), 4.0, 4.0, false, 2)

	local balY = plinthH + h * 0.50
	makePart(m, "BalconyDeck", Vector3.new(w * 0.86, 0.65, 4.2), baseCF * CFrame.new(0, balY, d * 0.5 + 2.0), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)
	makePart(m, "BalconyRail", Vector3.new(w * 0.86, 0.35, 0.45), baseCF * CFrame.new(0, balY + 2.4, d * 0.5 + 3.9), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	for b = -3, 3 do
		makePart(m, "BalconyPost_" .. tostring(b), Vector3.new(0.28, 2.2, 0.28), baseCF * CFrame.new(b * (w * 0.12), balY + 1.3, d * 0.5 + 3.9), PALETTE.TimberDark, Enum.Material.Wood, false, true)
	end

	addJapanesePitchedRoof(m, baseCF, plinthH + h, w, d, 5.8, roofCol)
end

-- Modelo 2: Comércio / Loja de Esquina (toldo inclinado, cortina noren, vitrine recuada e luminárias + 2º andar residencial)
local function buildCornerShop(
	parent: Instance,
	propsFolder: Folder,
	name: string,
	posXZ: Vector3,
	sizeWHD: Vector3,
	yawDeg: number,
	wallCol: Color3,
	roofCol: Color3
)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local w, h, d = sizeWHD.X, sizeWHD.Y, sizeWHD.Z
	local baseCF = CFrame.new(posXZ.X, 0, posXZ.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local plinthH = 1.2

	addFramedStructure(m, baseCF, w, h, d, plinthH, wallCol, 2)

	-- Vitrine comercial recuada na metade direita do térreo + entrada com cortina noren à esquerda
	addRecessedWindow(m, "ShopDisplayWindow", baseCF * CFrame.new(w * 0.22, plinthH + 4.2, d * 0.5 - 0.1), w * 0.38, 5.2, true, 3)
	makePart(m, "ShopDoor", Vector3.new(4.6, 7.0, 0.4), baseCF * CFrame.new(-w * 0.24, plinthH + 3.5, d * 0.5 - 0.35), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)

	for n = -1, 1 do
		local nCol = if n == 0 then PALETTE.AwningCream else PALETTE.LacquerRed
		makePart(m, "ShopNoren_" .. tostring(n), Vector3.new(1.5, 2.1, 0.2), baseCF * CFrame.new(-w * 0.24 + n * 1.6, plinthH + 6.4, d * 0.5 + 0.45), nCol, Enum.Material.Fabric, false, true, false)
	end

	-- Toldo comercial inclinado largo sobre a fachada térrea
	makeDestructiblePart(propsFolder, name .. "_ShopAwning", Vector3.new(w - 1.2, 0.55, 4.4), baseCF * CFrame.new(0, plinthH + 8.6, d * 0.5 + 2.0) * CFrame.Angles(math.rad(18), 0, 0), PALETTE.AwningRed, Enum.Material.Fabric, 2.0, 14)

	-- Luminárias quentes da vitrine (respeitam PerformanceMode via tag)
	for _, lx in { -w * 0.38, w * 0.38 } do
		local lamp = makePart(m, "ShopLamp", Vector3.new(0.9, 1.2, 0.9), baseCF * CFrame.new(lx, plinthH + 7.2, d * 0.5 + 1.1), PALETTE.LanternGlow, Enum.Material.Neon, false, false, false)
		attachExtraPointLight(lamp, PALETTE.LanternGlow, 1.15, 20)
	end

	-- 2º andar residencial com janelas shoji e telhado japonês
	addRecessedWindow(m, "UpperShopWinL", baseCF * CFrame.new(-w * 0.26, plinthH + h * 0.74, d * 0.5 - 0.1), 4.0, 4.2, true, 2)
	addRecessedWindow(m, "UpperShopWinR", baseCF * CFrame.new(w * 0.26, plinthH + h * 0.74, d * 0.5 - 0.1), 4.0, 4.2, true, 2)
	addJapanesePitchedRoof(m, baseCF, plinthH + h, w, d, 5.4, roofCol)
end

-- Modelo 3: Sobrado Residencial Urbano (teto plano com mureta, caixa d'água cilíndrica, escada externa, dutos e AC)
local function buildUrbanTownhouse(
	parent: Instance,
	propsFolder: Folder,
	name: string,
	posXZ: Vector3,
	sizeWHD: Vector3,
	yawDeg: number,
	wallCol: Color3
)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local w, h, d = sizeWHD.X, sizeWHD.Y, sizeWHD.Z
	local baseCF = CFrame.new(posXZ.X, 0, posXZ.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local plinthH = 1.4

	addFramedStructure(m, baseCF, w, h, d, plinthH, wallCol, 2)

	makePart(m, "AptDoor", Vector3.new(4.4, 6.8, 0.4), baseCF * CFrame.new(0, plinthH + 3.4, d * 0.5 - 0.35), PALETTE.MetalDark, Enum.Material.Metal, true, true)
	addRecessedWindow(m, "AptWin1L", baseCF * CFrame.new(-w * 0.28, plinthH + 4.4, d * 0.5 - 0.1), 3.8, 4.0, true, 2)
	addRecessedWindow(m, "AptWin1R", baseCF * CFrame.new(w * 0.28, plinthH + 4.4, d * 0.5 - 0.1), 3.8, 4.0, true, 2)
	addRecessedWindow(m, "AptWin2L", baseCF * CFrame.new(-w * 0.28, plinthH + h * 0.72, d * 0.5 - 0.1), 4.2, 4.4, true, 2)
	addRecessedWindow(m, "AptWin2R", baseCF * CFrame.new(w * 0.28, plinthH + h * 0.72, d * 0.5 - 0.1), 4.2, 4.4, true, 2)

	-- Teto plano com mureta (parapeito perimetral jogável)
	local roofY = plinthH + h
	makePart(m, "FlatRoofSlab", Vector3.new(w + 1.0, 1.0, d + 1.0), baseCF * CFrame.new(0, roofY + 0.5, 0), PALETTE.StoneDark, Enum.Material.Concrete, true, true)
	makePart(m, "ParapetF", Vector3.new(w + 1.0, 2.4, 0.9), baseCF * CFrame.new(0, roofY + 2.2, d * 0.5 + 0.05), wallCol, Enum.Material.Concrete, true, true)
	makePart(m, "ParapetB", Vector3.new(w + 1.0, 2.4, 0.9), baseCF * CFrame.new(0, roofY + 2.2, -d * 0.5 - 0.05), wallCol, Enum.Material.Concrete, true, true)
	makePart(m, "ParapetL", Vector3.new(0.9, 2.4, d), baseCF * CFrame.new(-w * 0.5 - 0.05, roofY + 2.2, 0), wallCol, Enum.Material.Concrete, true, true)
	makePart(m, "ParapetR", Vector3.new(0.9, 2.4, d), baseCF * CFrame.new(w * 0.5 + 0.05, roofY + 2.2, 0), wallCol, Enum.Material.Concrete, true, true)

	-- Caixa d'água cilíndrica no telhado apoiada em pés metálicos
	local tankCF = baseCF * CFrame.new(-w * 0.22, roofY + 1.0, -d * 0.18)
	for _, lx in { -1.8, 1.8 } do
		for _, lz in { -1.8, 1.8 } do
			makePart(m, "TankLeg", Vector3.new(0.45, 2.6, 0.45), tankCF * CFrame.new(lx, 1.3, lz), PALETTE.MetalDark, Enum.Material.Metal, true, true)
		end
	end
	makeCylinder(m, "RooftopWaterTank", 5.8, 6.2, tankCF * CFrame.new(0, 5.6, 0), PALETTE.MetalGrey, Enum.Material.Metal, true, true)
	makeCylinder(m, "TankLid", 6.2, 0.45, tankCF * CFrame.new(0, 8.8, 0), PALETTE.MetalDark, Enum.Material.Metal, false, true)

	-- Dutos metálicos verticais + unidades de ar-condicionado na lateral direita (+X)
	makeCylinder(m, "SidePipeA", 0.75, h, baseCF * CFrame.new(w * 0.5 + 0.35, plinthH + h * 0.5, d * 0.25), PALETTE.MetalGrey, Enum.Material.Metal, false, true)
	makeCylinder(m, "SidePipeB", 0.55, h * 0.85, baseCF * CFrame.new(w * 0.5 + 0.35, plinthH + h * 0.45, d * 0.25 - 1.2), PALETTE.MetalDark, Enum.Material.Metal, false, true)
	for _, acY in { plinthH + 6.4, plinthH + h * 0.68 } do
		makePart(m, "ACUnitBox", Vector3.new(1.8, 2.2, 3.2), baseCF * CFrame.new(w * 0.5 + 0.8, acY, -d * 0.16), Color3.fromRGB(214, 218, 222), Enum.Material.Metal, true, true)
		makeCylinder(m, "ACFan", 1.5, 0.25, baseCF * CFrame.new(w * 0.5 + 1.65, acY, -d * 0.16 - 0.5) * CFrame.Angles(0, 0, math.rad(90)), PALETTE.MetalDark, Enum.Material.Metal, false, false, false)
	end

	-- Escada externa metálica/madeira subindo pela lateral esquerda (-X) até a altura do 2º andar / cobertura
	local stairX = -w * 0.5 - 2.2
	local steps = 10
	for s = 1, steps do
		local sy = plinthH + (s / steps) * (h * 0.55)
		local sz = d * 0.36 - (s - 1) * 1.45
		makePart(m, "ExtStep_" .. tostring(s), Vector3.new(3.2, 0.42, 1.5), baseCF * CFrame.new(stairX, sy, sz), PALETTE.MetalDark, Enum.Material.Metal, true, true)
	end
	makePart(m, "ExtLanding", Vector3.new(3.6, 0.5, 4.4), baseCF * CFrame.new(stairX, plinthH + h * 0.55, -d * 0.15), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)
	makeDestructiblePart(propsFolder, name .. "_SideCrate", Vector3.new(3.0, 3.0, 3.0), baseCF * CFrame.new(stairX, 1.5, d * 0.46), PALETTE.TimberLight, Enum.Material.WoodPlanks, 1.8, 12)
end

-- Modelo 4: Quiosque de Macarrão em destaque lateral da praça (toldo listrado, balcão, bancos, noren e lanternas vermelhas)
local function buildNoodleKiosk(parent: Instance, propsFolder: Folder, posXZ: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = "VillageNoodleKiosk"
	m.Parent = parent

	local baseCF = CFrame.new(posXZ.X, 0, posXZ.Z) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local plinthH = 1.0

	makePart(m, "StoneDeck", Vector3.new(24, 1.4, 18), baseCF * CFrame.new(0, 0.3, 0), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makePart(m, "BackWall", Vector3.new(22.5, 11, 1.5), baseCF * CFrame.new(0, plinthH + 5.5, -7.2), PALETTE.PlasterCream, Enum.Material.SmoothPlastic, true, true)
	makePart(m, "SideWallL", Vector3.new(1.5, 11, 15.5), baseCF * CFrame.new(-10.5, plinthH + 5.5, -0.2), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)
	makePart(m, "SideWallR", Vector3.new(1.5, 11, 15.5), baseCF * CFrame.new(10.5, plinthH + 5.5, -0.2), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)
	makePart(m, "KitchenGlowBack", Vector3.new(18, 6.2, 0.35), baseCF * CFrame.new(0, plinthH + 5.4, -6.2), PALETTE.ShojiWarm, Enum.Material.Neon, false, false, false)
	makeCylinder(m, "KitchenChimney", 1.5, 10, baseCF * CFrame.new(6.8, plinthH + 14.5, -5.2), PALETTE.MetalDark, Enum.Material.Metal, true, true)

	-- Balcão de madeira + bancos cilíndricos + cortinas noren penduradas
	makeDestructiblePart(propsFolder, "KioskCounter", Vector3.new(17.5, 3.0, 2.5), baseCF * CFrame.new(0, plinthH + 1.5, 3.8), PALETTE.TimberLight, Enum.Material.WoodPlanks, 1.8, 12)
	for s = -3, 3 do
		makeCylinder(m, "KioskStool_" .. tostring(s), 1.45, 1.85, baseCF * CFrame.new(s * 2.5, plinthH + 0.92, 6.4), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	end
	for n = -3, 3 do
		local nCol = if n % 2 == 0 then PALETTE.AwningRed else PALETTE.AwningCream
		makePart(m, "KioskNoren_" .. tostring(n), Vector3.new(2.8, 2.7, 0.25), baseCF * CFrame.new(n * 2.9, plinthH + 8.4, 7.2), nCol, Enum.Material.Fabric, false, true, false)
	end

	-- Toldo listrado inclinado vermelho & creme
	for st = -3, 3 do
		local stCol = if st % 2 == 0 then PALETTE.AwningRed else PALETTE.AwningCream
		makePart(m, "StripedAwning_" .. tostring(st), Vector3.new(3.1, 0.45, 4.4), baseCF * CFrame.new(st * 3.1, plinthH + 10.6, 8.2) * CFrame.Angles(math.rad(16), 0, 0), stCol, Enum.Material.Fabric, true, true)
	end

	-- Lanternas vermelhas acesas com PointLight suave (respeitando PerformanceMode)
	for _, lx in { -9.2, 0, 9.2 } do
		local lamp = makeCylinder(m, "KioskRedLantern_" .. tostring(lx), 1.75, 2.5, baseCF * CFrame.new(lx, plinthH + 8.0, 8.2), PALETTE.AwningRed, Enum.Material.Neon, false, false, false)
		attachExtraPointLight(lamp, PALETTE.LanternGlow, 1.35, 22)
	end

	addJapanesePitchedRoof(m, baseCF, plinthH + 11.0, 23, 17, 5.2, PALETTE.CrimsonRoof)
end

-- =========================================================================
-- 3. PONTE CURVA DETALHADA SOBRE O RIO (TÁBUAS INDIVIDUAIS + VIGAS + PILARES + GIBOSHI)
-- =========================================================================

local function buildCurvedRiverBridge(parent: Instance, name: string, centerZ: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local centerRx = VillageTerrain.RiverCenterX(centerZ)
	local xStart = centerRx - 27.0
	local xEnd = centerRx + 27.0
	local halfW = 8.4

	-- Cabeceiras em pedra fincadas nas duas margens
	makePart(m, "AbutmentW", Vector3.new(7.5, 4.4, halfW * 2 + 3.2), CFrame.new(xStart - 2.0, -1.6, centerZ), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makePart(m, "AbutmentE", Vector3.new(7.5, 4.4, halfW * 2 + 3.2), CFrame.new(xEnd + 2.0, -1.6, centerZ), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)

	-- Pilares fincados no leito rochoso do rio (Y = -12) com travessas horizontais
	for pIdx, tFrac in { 0.22, 0.42, 0.58, 0.78 } do
		local px = xStart + (xEnd - xStart) * tFrac
		local u = (tFrac - 0.5) * 2
		local py = 0.25 + 4.6 * (1 - u * u)
		local pHeight = py + 12.0
		for _, sz in { centerZ - halfW + 0.8, centerZ + halfW - 0.8 } do
			makePart(m, string.format("RiverPier_%d_%d", pIdx, if sz < centerZ then 1 else 2), Vector3.new(1.5, pHeight, 1.5), CFrame.new(px, py - 0.6 - pHeight * 0.5, sz), PALETTE.TimberDark, Enum.Material.Wood, true, true)
		end
		makeBeamPart(m, "PierCrossTie_" .. tostring(pIdx), Vector3.new(px, py - 2.8, centerZ - halfW), Vector3.new(px, py - 2.8, centerZ + halfW), 0.95, 0.95, PALETTE.TimberDark, Enum.Material.Wood, true, true)
	end

	-- Tábuas individuais do convés + vigas arqueadas por baixo + guarda-corpo vermelho
	local segs = 30
	for i = 0, segs do
		local t = i / segs
		local u = (t - 0.5) * 2
		local px = xStart + (xEnd - xStart) * t
		local py = 0.25 + 4.6 * (1 - u * u)
		local pPrev = 0.25 + 4.6 * (1 - math.max(-1, u - 0.05) ^ 2)
		local pNext = 0.25 + 4.6 * (1 - math.min(1, u + 0.05) ^ 2)
		local slope = math.atan2(pNext - pPrev, 2.4)
		local plankCol = if i % 3 == 0 then PALETTE.TimberLight else PALETTE.TimberMid
		makePart(m, "Plank_" .. tostring(i), Vector3.new(1.55, 0.46, halfW * 2), CFrame.new(px, py, centerZ) * CFrame.Angles(0, 0, slope), plankCol, Enum.Material.WoodPlanks, true, true)

		if i < segs then
			local nx = xStart + (xEnd - xStart) * ((i + 1) / segs)
			local nu = (((i + 1) / segs) - 0.5) * 2
			local ny = 0.25 + 4.6 * (1 - nu * nu)
			for _, zOff in { -6.4, 0, 6.4 } do
				makeBeamPart(m, string.format("ArchBeam_%d_%d", i, math.floor(zOff)), Vector3.new(px, py - 0.65, centerZ + zOff), Vector3.new(nx, ny - 0.65, centerZ + zOff), 0.9, 1.05, PALETTE.TimberDark, Enum.Material.Wood, true, true)
			end
			for _, sideZ in { centerZ - halfW + 0.4, centerZ + halfW - 0.4 } do
				makeBeamPart(m, "RailTop_" .. tostring(i), Vector3.new(px, py + 3.2, sideZ), Vector3.new(nx, ny + 3.2, sideZ), 0.48, 0.44, PALETTE.LacquerRed, Enum.Material.Wood, true, true)
				makeBeamPart(m, "RailMid_" .. tostring(i), Vector3.new(px, py + 1.65, sideZ), Vector3.new(nx, ny + 1.65, sideZ), 0.32, 0.30, PALETTE.CrimsonRoof, Enum.Material.Wood, false, true)
				makePart(m, "Baluster_" .. tostring(i), Vector3.new(0.28, 3.0, 0.28), CFrame.new(px, py + 1.65, sideZ), PALETTE.LacquerRed, Enum.Material.Wood, false, true)
			end
		end
	end

	-- Mourões com ponteiras metálicas douradas (Giboshi)
	for _, tFrac in { 0.03, 0.34, 0.66, 0.97 } do
		local nx = xStart + (xEnd - xStart) * tFrac
		local u = (tFrac - 0.5) * 2
		local ny = 0.25 + 4.6 * (1 - u * u)
		for _, sideZ in { centerZ - halfW + 0.4, centerZ + halfW - 0.4 } do
			makePart(m, "NewelPost", Vector3.new(0.85, 4.3, 0.85), CFrame.new(nx, ny + 2.1, sideZ), PALETTE.LacquerRed, Enum.Material.Wood, true, true)
			makeCylinder(m, "GiboshiBase", 0.96, 0.32, CFrame.new(nx, ny + 4.4, sideZ), PALETTE.GoldTrim, Enum.Material.Metal, false, true, false)
			makePart(m, "GiboshiCap", Vector3.new(0.7, 0.7, 0.7), CFrame.new(nx, ny + 4.85, sideZ) * CFrame.Angles(0, math.rad(45), 0), PALETTE.GoldTrim, Enum.Material.Metal, false, true, false)
			makeWedge(m, "GiboshiTip", Vector3.new(0.52, 0.65, 0.52), CFrame.new(nx, ny + 5.45, sideZ) * CFrame.Angles(0, math.rad(45), 0), PALETTE.GoldTrim, Enum.Material.Metal, false, true, false)
		end
	end
end

-- =========================================================================
-- 4. CONSTRUÇÃO COMPLETA DA VILA AO REDOR DA PRAÇA, PONTES E PORTÃO SUL
-- =========================================================================

local function buildWatchtower(parent: Instance, name: string, centerXZ: Vector3)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	local cx, cz = centerXZ.X, centerXZ.Z

	makePart(m, "Base", Vector3.new(24, 14, 24), CFrame.new(cx, 7, cz), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makePart(m, "Shaft", Vector3.new(17, 24, 17), CFrame.new(cx, 26, cz), PALETTE.PlasterCream, Enum.Material.SmoothPlastic, true, true)
	makePart(m, "LookoutDeck", Vector3.new(26, 1.6, 26), CFrame.new(cx, 38.5, cz), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	addJapanesePitchedRoof(m, CFrame.new(cx, 0, cz), 39.2, 23, 23, 7.6, PALETTE.SlateRoof)
end

local function buildSouthGateAndWalls(archFolder: Folder)
	local gateModel = Instance.new("Model")
	gateModel.Name = "SouthVillageGateAndWalls"
	gateModel.Parent = archFolder

	for _, side in { -1, 1 } do
		local tag = if side < 0 then "W" else "E"
		local wallLen = 450
		local wallCenterX = side * (48 + wallLen * 0.5)
		makePart(gateModel, "WallBase_" .. tag, Vector3.new(wallLen, 22, 14), CFrame.new(wallCenterX, 11, 438), PALETTE.TimberMid, Enum.Material.WoodPlanks, true, true)
		makePart(gateModel, "WallPlinth_" .. tag, Vector3.new(wallLen, 5.4, 15.6), CFrame.new(wallCenterX, 2.4, 438), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
		makePart(gateModel, "WallParapetN_" .. tag, Vector3.new(wallLen, 1.8, 1.4), CFrame.new(wallCenterX, 22.9, 431.7), PALETTE.StoneLight, Enum.Material.Slate, true, true)
		makePart(gateModel, "WallParapetS_" .. tag, Vector3.new(wallLen, 2.4, 1.4), CFrame.new(wallCenterX, 23.2, 444.3), PALETTE.StoneLight, Enum.Material.Slate, true, true)

		for stIdx, stairCenterX in { side * 120, side * 290 } do
			for s = 1, 16 do
				local sy = (s / 16) * 22
				local sx = stairCenterX + side * (s - 8.5) * 1.9
				makePart(gateModel, string.format("WallStep_%s_%d_%d", tag, stIdx, s), Vector3.new(2.2, sy + 1.2, 7.2), CFrame.new(sx, sy * 0.5 - 0.5, 427.2), PALETTE.StoneMid, Enum.Material.Cobblestone, true, true)
			end
			local topX = stairCenterX + side * (16 - 8.5) * 1.9
			makePart(gateModel, string.format("WallStepLanding_%s_%d", tag, stIdx), Vector3.new(8.5, 1.4, 9.0), CFrame.new(topX, 21.6, 431.2), PALETTE.StoneLight, Enum.Material.Cobblestone, true, true)
		end

		local tx = side * 44
		addFramedStructure(gateModel, CFrame.new(tx, 0, 438), 26, 46, 28, 2.0, PALETTE.PlasterCream, 3)
		addJapanesePitchedRoof(gateModel, CFrame.new(tx, 0, 438), 48.0, 26, 28, 9.2, PALETTE.GateGreen)

		local doorAngle = math.rad(side * 62)
		local doorPivot = CFrame.new(side * 30.0, 15.5, 438) * CFrame.Angles(0, doorAngle, 0) * CFrame.new(-side * 13.5, 0, 0)
		makePart(gateModel, "GateDoor_" .. tag, Vector3.new(26.5, 31.0, 2.6), doorPivot, PALETTE.GateGreen, Enum.Material.WoodPlanks, true, true)
		makePart(gateModel, "GateDoorBraceTop_" .. tag, Vector3.new(27.0, 2.2, 3.2), doorPivot * CFrame.new(0, 7.5, 0), PALETTE.TimberDark, Enum.Material.Wood, false, true)
		makePart(gateModel, "GateDoorBraceBot_" .. tag, Vector3.new(27.0, 2.2, 3.2), doorPivot * CFrame.new(0, -7.5, 0), PALETTE.TimberDark, Enum.Material.Wood, false, true)
	end

	makePart(gateModel, "GateBridgeDeck", Vector3.new(62, 5.2, 22), CFrame.new(0, 34, 438), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	addJapanesePitchedRoof(gateModel, CFrame.new(0, 0, 438), 36.6, 58, 22, 6.5, PALETTE.GateGreen)

	local clips = {
		{ Pos = Vector3.new(0, 72, -378), Size = Vector3.new(1040, 160, 8) },
		{ Pos = Vector3.new(0, 72, 478), Size = Vector3.new(1040, 160, 8) },
		{ Pos = Vector3.new(-508, 72, 50), Size = Vector3.new(8, 160, 880) },
		{ Pos = Vector3.new(508, 72, 50), Size = Vector3.new(8, 160, 880) },
	}
	for idx, c in clips do
		local p = makePart(gateModel, "PerimeterBound_" .. tostring(idx), c.Size, CFrame.new(c.Pos), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, true, false, false)
		p.Transparency = 1
	end
end

function VillageArchitecture.BuildVillageHouses(archFolder: Folder, propsFolder: Folder)
	local townModel = Instance.new("Model")
	townModel.Name = "VillageDistricts"
	townModel.Parent = archFolder

	-- Quiosque de macarrão em destaque na lateral Oeste da Praça Central voltado para o Leste (+X)
	buildNoodleKiosk(townModel, propsFolder, Vector3.new(-132, 0, 52), 90)

	-- Faixa 1 Oeste (X = -152): mix de Comércios de Esquina, Sobrados Urbanos e Casas Tradicionais
	buildCornerShop(townModel, propsFolder, "TeaShop_W1", Vector3.new(-152, 0, -210), Vector3.new(28, 18, 22), -90, PALETTE.PlasterCream, PALETTE.SlateRoof)
	buildUrbanTownhouse(townModel, propsFolder, "ScrollApt_W1", Vector3.new(-152, 0, -76), Vector3.new(30, 22, 24), -90, PALETTE.PlasterOchre)
	buildCornerShop(townModel, propsFolder, "LanternStore_W1", Vector3.new(-152, 0, 114), Vector3.new(28, 17, 22), -90, PALETTE.PlasterBeige, PALETTE.SlateRoof)
	buildTraditionalTwoStoryHouse(townModel, propsFolder, "GuildHouse_W1", Vector3.new(-152, 0, 218), Vector3.new(32, 19, 24), -90, PALETTE.PlasterCream, PALETTE.SlateRoof)
	buildCornerShop(townModel, propsFolder, "SouthMarket_W1", Vector3.new(-152, 0, 342), Vector3.new(30, 18, 22), -90, PALETTE.PlasterSage, PALETTE.CrimsonRoof)

	-- Faixa 2 Oeste (X = -248) + Passarela conectando os andares superiores
	buildCornerShop(townModel, propsFolder, "MarketInn_W2", Vector3.new(-248, 0, -212), Vector3.new(32, 20, 26), 90, PALETTE.PlasterCream, PALETTE.CrimsonRoof)
	buildUrbanTownhouse(townModel, propsFolder, "ArmorApt_W2", Vector3.new(-248, 0, -76), Vector3.new(30, 21, 24), 90, PALETTE.PlasterBeige)
	buildTraditionalTwoStoryHouse(townModel, propsFolder, "SilkHouse_W2", Vector3.new(-248, 0, 74), Vector3.new(32, 20, 24), 90, PALETTE.PlasterSage, PALETTE.SlateRoof)
	buildCornerShop(townModel, propsFolder, "BookShop_W2", Vector3.new(-248, 0, 220), Vector3.new(30, 18, 24), 90, PALETTE.PlasterOchre, PALETTE.CrimsonRoof)
	buildTraditionalTwoStoryHouse(townModel, propsFolder, "BakerHouse_W2", Vector3.new(-248, 0, 344), Vector3.new(30, 18, 24), 90, PALETTE.PlasterCream, PALETTE.SlateRoof)

	makePart(townModel, "MarketSkybridge", Vector3.new(74, 1.4, 8.5), CFrame.new(-200, 16.5, -76), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	makePart(townModel, "SkybridgeRailN", Vector3.new(74, 2.2, 0.4), CFrame.new(-200, 18.2, -80), PALETTE.LacquerRed, Enum.Material.Wood, true, true)
	makePart(townModel, "SkybridgeRailS", Vector3.new(74, 2.2, 0.4), CFrame.new(-200, 18.2, -72), PALETTE.LacquerRed, Enum.Material.Wood, true, true)

	-- Faixa 3 Oeste (X = -356)
	buildUrbanTownhouse(townModel, propsFolder, "WestTownhouse_1", Vector3.new(-356, 0, -212), Vector3.new(32, 20, 26), 90, PALETTE.PlasterSage)
	buildTraditionalTwoStoryHouse(townModel, propsFolder, "WestResidence_2", Vector3.new(-356, 0, -76), Vector3.new(34, 22, 28), 90, PALETTE.PlasterCream, PALETTE.CrimsonRoof)
	buildCornerShop(townModel, propsFolder, "WestCraftShop_3", Vector3.new(-356, 0, 76), Vector3.new(32, 19, 26), 90, PALETTE.PlasterBeige, PALETTE.SlateRoof)
	buildUrbanTownhouse(townModel, propsFolder, "WestTownhouse_4", Vector3.new(-356, 0, 222), Vector3.new(34, 22, 26), 90, PALETTE.PlasterCream)
	buildTraditionalTwoStoryHouse(townModel, propsFolder, "WestResidence_5", Vector3.new(-356, 0, 344), Vector3.new(32, 18, 24), 90, PALETTE.PlasterOchre, PALETTE.CrimsonRoof)

	buildWatchtower(townModel, "WestQuarterWatchtower", Vector3.new(-445, 0, -200))
	buildTraditionalTwoStoryHouse(townModel, propsFolder, "WestTrainingHall", Vector3.new(-448, 0, 104), Vector3.new(38, 17, 30), 90, PALETTE.PlasterBeige, PALETTE.SlateDark)
	buildUrbanTownhouse(townModel, propsFolder, "WestBarracks", Vector3.new(-448, 0, 250), Vector3.new(34, 18, 26), 90, PALETTE.PlasterCream)

	-- Bairro Leste: Parque ribeirinho, 3 Pontes Curvas Japonesas, Dojo Marcial e Residências
	local headX = VillageTerrain.RiverCenterX(-364)
	makePart(townModel, "SpillwayWall", Vector3.new(38, 36, 8), CFrame.new(headX, 17, -368), PALETTE.StoneDark, Enum.Material.Slate, true, true)
	makePart(townModel, "SpillwayStream", Vector3.new(26, 35, 1.8), CFrame.new(headX, 16.5, -363.2) * CFrame.Angles(math.rad(-7), 0, 0), Color3.fromRGB(165, 226, 252), Enum.Material.Neon, false, false, false)
	makePart(townModel, "SpillwayFoam", Vector3.new(32, 1.2, 9), CFrame.new(headX, -0.5, -357), Color3.fromRGB(228, 248, 255), Enum.Material.SmoothPlastic, false, false, false)

	buildCurvedRiverBridge(townModel, "NorthRiverBridge", -160)
	buildCurvedRiverBridge(townModel, "CentralRiverBridge", 0)
	buildCurvedRiverBridge(townModel, "SouthRiverBridge", 180)

	buildTraditionalTwoStoryHouse(townModel, propsFolder, "ParkTeahouse_N", Vector3.new(158, 0, -210), Vector3.new(22, 15, 20), -90, PALETTE.PlasterCream, PALETTE.SlateRoof)
	buildTraditionalTwoStoryHouse(townModel, propsFolder, "RiversidePavilion", Vector3.new(158, 0, -76), Vector3.new(20, 15, 18), -90, PALETTE.PlasterBeige, PALETTE.CrimsonRoof)
	buildCornerShop(townModel, propsFolder, "ParkBathhouse", Vector3.new(158, 0, 90), Vector3.new(26, 17, 22), -90, PALETTE.PlasterOchre, PALETTE.SlateRoof)
	buildTraditionalTwoStoryHouse(townModel, propsFolder, "SouthParkHall", Vector3.new(158, 0, 260), Vector3.new(24, 16, 22), -90, PALETTE.PlasterCream, PALETTE.CrimsonRoof)

	makePart(townModel, "DojoCourtyardStone", Vector3.new(96, 0.16, 114), CFrame.new(355, 0.04, 0), PALETTE.StoneMid, Enum.Material.Cobblestone, false, false, false)
	buildTraditionalTwoStoryHouse(townModel, propsFolder, "GrandMartialDojo", Vector3.new(365, 0, 0), Vector3.new(54, 22, 46), -90, PALETTE.PlasterBeige, PALETTE.SlateDark)
	buildTraditionalTwoStoryHouse(townModel, propsFolder, "DojoWing_N", Vector3.new(345, 0, -78), Vector3.new(34, 16, 26), -90, PALETTE.PlasterCream, PALETTE.SlateRoof)
	buildTraditionalTwoStoryHouse(townModel, propsFolder, "DojoWing_S", Vector3.new(345, 0, 78), Vector3.new(34, 16, 26), -90, PALETTE.PlasterCream, PALETTE.SlateRoof)

	buildTraditionalTwoStoryHouse(townModel, propsFolder, "ShrinePavilion_NE", Vector3.new(370, 0, -210), Vector3.new(32, 17, 26), -90, PALETTE.PlasterBrick, PALETTE.SlateDark)
	buildUrbanTownhouse(townModel, propsFolder, "ClanHall_NE", Vector3.new(446, 0, -140), Vector3.new(34, 20, 28), -90, PALETTE.PlasterSage)
	buildTraditionalTwoStoryHouse(townModel, propsFolder, "ClanEstate_SE1", Vector3.new(340, 0, 210), Vector3.new(36, 18, 28), -90, PALETTE.PlasterBeige, PALETTE.SlateRoof)
	buildCornerShop(townModel, propsFolder, "ClanEstate_SE2", Vector3.new(340, 0, 326), Vector3.new(34, 17, 26), -90, PALETTE.PlasterCream, PALETTE.CrimsonRoof)
	buildUrbanTownhouse(townModel, propsFolder, "ClanEstate_SE3", Vector3.new(442, 0, 240), Vector3.new(36, 21, 30), -90, PALETTE.PlasterCream)
	buildWatchtower(townModel, "EastQuarterWatchtower", Vector3.new(445, 0, -270))

	buildSouthGateAndWalls(archFolder)
end

return VillageArchitecture
