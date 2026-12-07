--!strict
-- VillageArchitecture.luau
-- Engenharia Arquitetônica 3D (Etapa 2 de 3) do mapa "Village", lendo exclusivamente VillageLayout.luau:
--   • ZERO escadas flutuantes: buildGroundedStaircase com 2 longarinas enterradas (-0.8), degraus apoiados,
--     corrimão com balaústres, plataforma com 2 pilares até Y = -2.0 e porta real no 2º andar.
--   • ZERO passarelas aéreas entre prédios e TODAS as fundações enterradas até Y = -2.0.
--   • Marcenaria real: buildRecessedWindow (grade kumiko 2x3 + vidro fosco/shoji + hisashi),
--     buildJapaneseDoor (soleira enterrada, folhas hikido, mãos-francesas e lanterna suave) e
--     buildKawaraRoof (caibros taruki a cada 2.4, nervuras kawara a cada 2.2, cumeeira e onigawara).
--   • Mansão Heroica (torre dodecagonal 2 níveis + medalhão "火"), 4 arquétipos de casas + loja de macarrão,
--     Portão Sul (Z = +145, folhas a 35° + guarita) e 2 pontes arqueadas com giboshi arredondados.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local VillageLayout = require(script.Parent:WaitForChild("VillageLayout"))

local VillageArchitecture = {}

local EXTRA_LIGHT_TAG = "VillageExtraLight"

local PALETTE = {
	-- Rebocos naturais (zero branco estourado)
	PlasterCream = Color3.fromRGB(224, 212, 186),
	PlasterBeige = Color3.fromRGB(212, 196, 168),
	PlasterOchre = Color3.fromRGB(205, 178, 140),
	PlasterWarmGrey = Color3.fromRGB(198, 194, 184),
	PlasterBrick = Color3.fromRGB(172, 114, 92),

	-- Madeiras estruturais
	TimberDark = Color3.fromRGB(66, 44, 30),
	TimberCedar = Color3.fromRGB(112, 74, 46),
	TimberPolished = Color3.fromRGB(138, 96, 58),

	-- Telhados e laqueados
	RoofNavy = Color3.fromRGB(36, 44, 58),
	RoofNavyRib = Color3.fromRGB(26, 32, 44),
	RoofCrimson = Color3.fromRGB(132, 42, 38),
	RoofCrimsonRib = Color3.fromRGB(104, 30, 28),
	RoofGraphite = Color3.fromRGB(54, 58, 66),
	RoofGraphiteRib = Color3.fromRGB(40, 44, 50),
	LacquerPillar = Color3.fromRGB(158, 36, 32),
	BridgeRed = Color3.fromRGB(165, 34, 30),
	GateMossGreen = Color3.fromRGB(58, 86, 62),

	-- Pedras, metais e vidros
	StoneDark = Color3.fromRGB(74, 78, 86),
	StoneMid = Color3.fromRGB(106, 110, 118),
	StoneLight = Color3.fromRGB(142, 144, 148),
	ConcreteGrey = Color3.fromRGB(128, 130, 134),
	MetalGrey = Color3.fromRGB(118, 124, 132),
	MetalDark = Color3.fromRGB(52, 56, 64),
	BronzeGold = Color3.fromRGB(198, 156, 68),
	ShojiGlow = Color3.fromRGB(255, 206, 132),
	FrostedGlass = Color3.fromRGB(238, 226, 202),
	DarkGlass = Color3.fromRGB(48, 56, 68),
	LanternLight = Color3.fromRGB(255, 198, 122),
	NorenCream = Color3.fromRGB(234, 224, 200),
	AwningWine = Color3.fromRGB(136, 42, 40),
	AwningMoss = Color3.fromRGB(64, 92, 66),
}

local WALL_BY_KEY = {
	Cream = PALETTE.PlasterCream,
	Beige = PALETTE.PlasterBeige,
	Ochre = PALETTE.PlasterOchre,
	Sage = PALETTE.PlasterWarmGrey,
	Brick = PALETTE.PlasterBrick,
}

local ROOF_BY_KEY = {
	Slate = { Main = PALETTE.RoofNavy, Rib = PALETTE.RoofNavyRib },
	Crimson = { Main = PALETTE.RoofCrimson, Rib = PALETTE.RoofCrimsonRib },
	DarkSlate = { Main = PALETTE.RoofGraphite, Rib = PALETTE.RoofGraphiteRib },
}

-- =========================================================================
-- PRIMITIVAS GEOMÉTRICAS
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
	local length = math.max(delta.Magnitude, 0.12)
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
	p:SetAttribute("VoxelMinSize", minVoxel or 2.0)
	p:SetAttribute("DestructionRespawn", respawnDelay or 14)
	p.Parent = parent
	CollectionService:AddTag(p, Constants.Destruction.Tag)
	return p
end

local function attachSoftLight(host: BasePart, brightness: number, range: number)
	local light = Instance.new("PointLight")
	light.Color = PALETTE.LanternLight
	light.Brightness = math.min(brightness, 1.2)
	light.Range = range
	light.Shadows = false
	light.Parent = host
	CollectionService:AddTag(light, EXTRA_LIGHT_TAG)
end

-- =========================================================================
-- AS 4 FUNÇÕES OBRIGATÓRIAS DE MARCENARIA, TELHADO E ESCADA ATERRADA
-- =========================================================================

-- 1) Janela recuada real com moldura (+0.32), parapeito (+0.55) com apoios, shoji/vidro fosco, grade kumiko 2x3 e hisashi
local function buildRecessedWindow(
	parent: Instance,
	wallCF: CFrame,
	localPos: Vector3,
	width: number,
	height: number,
	hasWarmGlow: boolean,
	hasHisashi: boolean?
)
	local cf = wallCF * CFrame.new(localPos)
	local frameW = 0.22
	local frameD = 0.52 -- sobressai +0.32 à frente da face externa da parede

	-- Moldura perimetral em madeira escura
	makePart(parent, "WinTopFrame", Vector3.new(width + frameW * 2, frameW, frameD), cf * CFrame.new(0, height * 0.5 - frameW * 0.5, 0.06), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)
	makePart(parent, "WinLeftFrame", Vector3.new(frameW, height - frameW, frameD), cf * CFrame.new(-width * 0.5 + frameW * 0.5, 0, 0.06), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)
	makePart(parent, "WinRightFrame", Vector3.new(frameW, height - frameW, frameD), cf * CFrame.new(width * 0.5 - frameW * 0.5, 0, 0.06), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)

	-- Parapeito inferior mais largo (+0.6) sobressaindo +0.55 studs + 2 apoios inferiores
	makePart(parent, "WinSill", Vector3.new(width + 0.6, 0.24, 0.75), cf * CFrame.new(0, -height * 0.5 - 0.06, 0.18), PALETTE.TimberCedar, Enum.Material.WoodPlanks, true, true)
	for _, sx in { -width * 0.34, width * 0.34 } do
		makeWedge(parent, "WinCorbel", Vector3.new(0.20, 0.36, 0.42), cf * CFrame.new(sx, -height * 0.5 - 0.36, 0.21) * CFrame.Angles(math.rad(180), math.rad(180), 0), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
	end

	-- Vidro / Shoji recuado sem estourar luz
	local innerW = math.max(0.4, width - 0.35)
	local innerH = math.max(0.4, height - 0.35)
	if hasWarmGlow then
		local glowPane = makePart(parent, "WinWarmCore", Vector3.new(innerW, innerH, 0.10), cf * CFrame.new(0, 0, -0.14), PALETTE.ShojiGlow, Enum.Material.Neon, false, false, false)
		glowPane.Transparency = 0.35
		local frost = makePart(parent, "WinFrostedGlass", Vector3.new(innerW, innerH, 0.08), cf * CFrame.new(0, 0, -0.05), PALETTE.FrostedGlass, Enum.Material.Glass, false, false, false)
		frost.Transparency = 0.55
	else
		local darkPane = makePart(parent, "WinDarkGlass", Vector3.new(innerW, innerH, 0.12), cf * CFrame.new(0, 0, -0.08), PALETTE.DarkGlass, Enum.Material.Glass, false, false, false)
		darkPane.Reflectance = 0.25
		darkPane.Transparency = 0.12
	end

	-- Grade kumiko fina (0.09 studs) dividindo em 2x3 quadrantes (1 barra vertical + 2 horizontais)
	makePart(parent, "KumikoV", Vector3.new(0.09, innerH, 0.10), cf * CFrame.new(0, 0, 0.03), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
	makePart(parent, "KumikoH1", Vector3.new(innerW, 0.09, 0.10), cf * CFrame.new(0, -innerH / 6, 0.03), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
	makePart(parent, "KumikoH2", Vector3.new(innerW, 0.09, 0.10), cf * CFrame.new(0, innerH / 6, 0.03), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)

	-- Beiral protetor inclinado (hisashi) nas janelas térreas
	if hasHisashi then
		makeWedge(parent, "WinHisashi", Vector3.new(width + 0.9, 0.48, 1.05), cf * CFrame.new(0, height * 0.5 + 0.32, 0.48) * CFrame.Angles(0, math.rad(180), 0), PALETTE.RoofGraphite, Enum.Material.Slate, false, true, false)
	end
end

-- 2) Porta japonesa hikido de 2 folhas + soleira enterrada + marquise com mãos-francesas + lanterna suave
local function buildJapaneseDoor(
	parent: Instance,
	wallCF: CFrame,
	localPos: Vector3,
	width: number,
	height: number,
	isGroundDoor: boolean,
	withHoodAndLantern: boolean?
)
	local cf = wallCF * CFrame.new(localPos)
	local doorBottomWorldY = (cf * CFrame.new(0, -height * 0.5, 0)).Position.Y

	-- Soleira/degrau de pedra cinza enterrada até Y = -2.0 quando no térreo
	if isGroundDoor then
		local stepTopY = 0.45
		local buriedBottomY = -2.0
		local stepH = stepTopY - buriedBottomY
		local localCenterY = (stepTopY + buriedBottomY) * 0.5 - (doorBottomWorldY + height * 0.5)
		makePart(parent, "DoorThresholdStone", Vector3.new(width + 1.0, stepH, 1.8), cf * CFrame.new(0, localCenterY, 0.8), PALETTE.StoneMid, Enum.Material.Cobblestone, true, true)
	else
		makePart(parent, "UpperDoorThreshold", Vector3.new(width + 0.6, 0.25, 0.7), cf * CFrame.new(0, -height * 0.5 + 0.1, 0.2), PALETTE.TimberDark, Enum.Material.Wood, true, false)
	end

	-- Batente espesso (0.35 de relevo)
	makePart(parent, "DoorJambTop", Vector3.new(width + 0.6, 0.32, 0.55), cf * CFrame.new(0, height * 0.5 + 0.1, 0.12), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	makePart(parent, "DoorJambL", Vector3.new(0.32, height + 0.2, 0.55), cf * CFrame.new(-width * 0.5 - 0.12, 0, 0.12), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	makePart(parent, "DoorJambR", Vector3.new(0.32, height + 0.2, 0.55), cf * CFrame.new(width * 0.5 + 0.12, 0, 0.12), PALETTE.TimberDark, Enum.Material.Wood, true, true)

	-- Duas folhas de porta de correr (hikido): metade inferior em madeira com réguas + metade superior em shoji fosco + puxadores
	local leafW = width * 0.49
	for _, side in { -1, 1 } do
		local lx = side * (width * 0.245)
		local lz = if side < 0 then -0.04 else 0.02
		-- Painel inferior sólido + 2 réguas horizontais em relevo
		makePart(parent, "HikidoLower", Vector3.new(leafW, height * 0.48, 0.16), cf * CFrame.new(lx, -height * 0.25, lz), PALETTE.TimberCedar, Enum.Material.WoodPlanks, true, true)
		makePart(parent, "HikidoSlat1", Vector3.new(leafW - 0.18, 0.12, 0.22), cf * CFrame.new(lx, -height * 0.15, lz + 0.04), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
		makePart(parent, "HikidoSlat2", Vector3.new(leafW - 0.18, 0.12, 0.22), cf * CFrame.new(lx, -height * 0.34, lz + 0.04), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)

		-- Metade superior com shoji fosco e moldura
		local shoji = makePart(parent, "HikidoShoji", Vector3.new(leafW - 0.2, height * 0.46, 0.12), cf * CFrame.new(lx, height * 0.24, lz), PALETTE.FrostedGlass, Enum.Material.Glass, true, false)
		shoji.Transparency = 0.35
		makePart(parent, "HikidoMidRail", Vector3.new(leafW, 0.16, 0.20), cf * CFrame.new(lx, 0, lz + 0.02), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
		makePart(parent, "HikidoStileOut", Vector3.new(0.16, height * 0.96, 0.20), cf * CFrame.new(lx + side * (leafW * 0.5 - 0.08), 0, lz + 0.02), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
		makePart(parent, "HikidoStileIn", Vector3.new(0.14, height * 0.96, 0.20), cf * CFrame.new(lx - side * (leafW * 0.5 - 0.07), 0, lz + 0.02), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)

		-- Puxador metálico escuro
		makePart(parent, "DoorPull", Vector3.new(0.12, 0.55, 0.08), cf * CFrame.new(lx - side * (leafW * 0.34), -0.15, lz + 0.11), PALETTE.MetalDark, Enum.Material.Metal, false, false, false)
	end

	-- Marquise inclinada com 2 mãos-francesas a 45° e 1 lanterna suave (Brightness = 0.7, Range = 10)
	if withHoodAndLantern ~= false then
		local hoodY = height * 0.5 + 0.65
		makeWedge(parent, "DoorCanopy", Vector3.new(width + 1.6, 0.65, 1.9), cf * CFrame.new(0, hoodY, 0.9) * CFrame.Angles(0, math.rad(180), 0), PALETTE.RoofGraphite, Enum.Material.Slate, true, true)
		for _, sx in { -width * 0.5 - 0.1, width * 0.5 + 0.1 } do
			makePart(parent, "DoorKneeBrace", Vector3.new(0.20, 1.35, 0.20), cf * CFrame.new(sx, hoodY - 0.58, 0.58) * CFrame.Angles(math.rad(45), 0, 0), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)
		end
		local cordPos = cf * CFrame.new(width * 0.42, hoodY - 0.42, 1.15)
		makePart(parent, "LanternHook", Vector3.new(0.08, 0.4, 0.08), cordPos * CFrame.new(0, 0.35, 0), PALETTE.MetalDark, Enum.Material.Metal, false, false, false)
		local lantern = makeCylinder(parent, "EntryLantern", 0.72, 1.05, cordPos, PALETTE.LanternLight, Enum.Material.Neon, false, false, false)
		lantern.Transparency = 0.15
		attachSoftLight(lantern, 0.7, 10)
	end
end

-- 3) Telhado japonês Kawara com beiral largo (+4.4), caibros taruki (2.4), nervuras kawara (2.2), cumeeira e onigawara
local function buildKawaraRoof(
	parent: Instance,
	baseCF: CFrame,
	roofY: number,
	width: number,
	depth: number,
	ridgeHeight: number,
	roofSpec: { Main: Color3, Rib: Color3 }
)
	local totalW = width + 4.4
	local totalD = depth + 4.4
	local slopeRun = totalD * 0.5
	local hyp = math.sqrt(slopeRun * slopeRun + ridgeHeight * ridgeHeight)
	local pitchRad = math.atan2(ridgeHeight, slopeRun)

	-- Forro escuro sob o beiral + fechamento triangular dos frontões (zero frestas)
	makePart(parent, "RoofSoffit", Vector3.new(totalW - 0.2, 0.24, totalD - 0.2), baseCF * CFrame.new(0, roofY - 0.12, 0), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	for _, sx in { -1, 1 } do
		local gx = sx * (width * 0.5 - 0.15)
		makeWedge(parent, "GableF", Vector3.new(0.45, ridgeHeight, depth * 0.5), baseCF * CFrame.new(gx, roofY + ridgeHeight * 0.5, depth * 0.25) * CFrame.Angles(0, math.rad(180), 0), PALETTE.PlasterBeige, Enum.Material.SmoothPlastic, true, true)
		makeWedge(parent, "GableB", Vector3.new(0.45, ridgeHeight, depth * 0.5), baseCF * CFrame.new(gx, roofY + ridgeHeight * 0.5, -depth * 0.25), PALETTE.PlasterBeige, Enum.Material.SmoothPlastic, true, true)
	end

	-- Duas águas principais perfeitamente unidas no centro
	makeWedge(parent, "RoofSlopeF", Vector3.new(totalW, ridgeHeight, slopeRun), baseCF * CFrame.new(0, roofY + ridgeHeight * 0.5, slopeRun * 0.5) * CFrame.Angles(0, math.rad(180), 0), roofSpec.Main, Enum.Material.Slate, true, true)
	makeWedge(parent, "RoofSlopeB", Vector3.new(totalW, ridgeHeight, slopeRun), baseCF * CFrame.new(0, roofY + ridgeHeight * 0.5, -slopeRun * 0.5), roofSpec.Main, Enum.Material.Slate, true, true)

	-- Caibros de madeira visíveis sob os beirais (taruki espaçados a cada ~2.4 studs)
	local tarukiSteps = math.max(3, math.floor(totalW / 2.4))
	for i = 0, tarukiSteps do
		local rx = -totalW * 0.5 + 0.4 + (i / tarukiSteps) * (totalW - 0.8)
		makePart(parent, "TarukiF", Vector3.new(0.22, 0.26, 2.3), baseCF * CFrame.new(rx, roofY - 0.22, totalD * 0.5 - 1.15), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
		makePart(parent, "TarukiB", Vector3.new(0.22, 0.26, 2.3), baseCF * CFrame.new(rx, roofY - 0.22, -totalD * 0.5 + 1.15), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
	end

	-- Nervuras finas simulando fiadas de telhas kawara a cada ~2.2 studs
	local ribSteps = math.max(3, math.floor((totalW - 0.8) / 2.2))
	for i = 0, ribSteps do
		local rx = -totalW * 0.5 + 0.4 + (i / ribSteps) * (totalW - 0.8)
		makePart(
			parent,
			"KawaraRibF",
			Vector3.new(0.18, 0.14, hyp),
			baseCF * CFrame.new(rx, roofY + ridgeHeight * 0.5 + 0.06, slopeRun * 0.5) * CFrame.Angles(-pitchRad, 0, 0),
			roofSpec.Rib,
			Enum.Material.Slate,
			false,
			false,
			false
		)
		makePart(
			parent,
			"KawaraRibB",
			Vector3.new(0.18, 0.14, hyp),
			baseCF * CFrame.new(rx, roofY + ridgeHeight * 0.5 + 0.06, -slopeRun * 0.5) * CFrame.Angles(pitchRad, 0, 0),
			roofSpec.Rib,
			Enum.Material.Slate,
			false,
			false,
			false
		)
	end

	-- Cumeeira grossa + peças terminais erguidas (onigawara) nas duas pontas
	makePart(parent, "KawaraRidge", Vector3.new(totalW + 0.5, 0.72, 0.95), baseCF * CFrame.new(0, roofY + ridgeHeight + 0.22, 0), roofSpec.Rib, Enum.Material.Slate, true, true)
	for _, endSide in { -1, 1 } do
		makeWedge(
			parent,
			"Onigawara",
			Vector3.new(1.05, 1.1, 1.35),
			baseCF * CFrame.new(endSide * (totalW * 0.5 + 0.38), roofY + ridgeHeight + 0.62, 0) * CFrame.Angles(0, math.rad(if endSide < 0 then 90 else -90), 0),
			roofSpec.Rib,
			Enum.Material.Slate,
			false,
			true,
			false
		)
	end
end

-- 4) Escada externa 100% aterrada (2 longarinas enterradas até -0.8, degraus com espelho apoiados, corrimão com balaústres e plataforma com 2 pilares até -2.0)
local function buildGroundedStaircase(
	parent: Instance,
	bottomPos: Vector3,
	topDeckCF: CFrame,
	width: number,
	deckDepth: number
)
	local stairModel = Instance.new("Model")
	stairModel.Name = "GroundedStaircase"
	stairModel.Parent = parent

	local deckPos = topDeckCF.Position
	local deckY = deckPos.Y
	-- Borda frontal da plataforma onde a escada encaixa (+Z local do topDeckCF)
	local topEdgeCenter = (topDeckCF * CFrame.new(0, -0.18, deckDepth * 0.5)).Position
	local groundStart = Vector3.new(bottomPos.X, 0, bottomPos.Z)

	-- Plataforma superior + 2 pilares verticais descendo até Y = -2.0
	makePart(stairModel, "UpperPlatformDeck", Vector3.new(width + 0.4, 0.42, deckDepth), topDeckCF, PALETTE.TimberCedar, Enum.Material.WoodPlanks, true, true)
	makePart(stairModel, "PlatformEdgeBeam", Vector3.new(width + 0.5, 0.65, 0.45), topDeckCF * CFrame.new(0, -0.25, deckDepth * 0.5 - 0.2), PALETTE.TimberDark, Enum.Material.Wood, true, true)

	local pillarH = deckY + 2.0
	local pillarCenterY = (deckY - 2.0) * 0.5
	for _, sx in { -1, 1 } do
		local pWorld = (topDeckCF * CFrame.new(sx * (width * 0.5 - 0.15), 0, -deckDepth * 0.5 + 0.25)).Position
		makePart(stairModel, "PlatformSupportPillar", Vector3.new(0.55, pillarH, 0.55), CFrame.new(pWorld.X, pillarCenterY, pWorld.Z), PALETTE.TimberDark, Enum.Material.Wood, true, true)
		local pFrontWorld = (topDeckCF * CFrame.new(sx * (width * 0.5 - 0.15), 0, deckDepth * 0.5 - 0.25)).Position
		makePart(stairModel, "PlatformFrontPillar", Vector3.new(0.55, pillarH, 0.55), CFrame.new(pFrontWorld.X, pillarCenterY, pFrontWorld.Z), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	end

	-- Guarda-corpo nos lados livres da plataforma (-Z traseiro e face externa oposta à parede)
	makePart(stairModel, "PlatformBackRail", Vector3.new(width + 0.4, 0.26, 0.26), topDeckCF * CFrame.new(0, 2.5, -deckDepth * 0.5 + 0.15), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	for b = -1, 1 do
		makePart(stairModel, "PlatformBackBal", Vector3.new(0.18, 2.4, 0.18), topDeckCF * CFrame.new(b * (width * 0.35), 1.3, -deckDepth * 0.5 + 0.15), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)
	end
	makePart(stairModel, "PlatformOuterRail", Vector3.new(0.26, 0.26, deckDepth), topDeckCF * CFrame.new(-width * 0.5 + 0.05, 2.5, 0), PALETTE.TimberDark, Enum.Material.Wood, true, true)

	-- Base de pedra enterrada no pé da escada (Y = -2.0..+0.15)
	local horizDir = Vector3.new(topEdgeCenter.X - groundStart.X, 0, topEdgeCenter.Z - groundStart.Z)
	local runDir = if horizDir.Magnitude > 1e-3 then horizDir.Unit else topDeckCF.LookVector * -1
	local stairBasis = CFrame.lookAt(groundStart, groundStart + runDir)
	makePart(stairModel, "BottomFootingStone", Vector3.new(width + 0.8, 2.2, 2.0), stairBasis * CFrame.new(0, -0.95, 0), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)

	-- 2 Longarinas laterais inclinadas maciças enterradas até Y = -0.8 + viga central
	local rightVec = stairBasis.RightVector
	for _, side in { -1, 1 } do
		local lat = rightVec * (side * (width * 0.5 - 0.16))
		local botBuried = groundStart + lat + Vector3.new(0, -0.8, 0) - runDir * 0.4
		local topSocket = topEdgeCenter + lat + Vector3.new(0, -0.15, 0)
		makeBeamPart(stairModel, "Stringer_" .. tostring(side), botBuried, topSocket, 0.34, 0.82, PALETTE.TimberDark, Enum.Material.Wood, true, true)

		-- Mourões e corrimão diagonal contínuo com balaústres
		local botPostPos = groundStart + lat
		makePart(stairModel, "BotNewel_" .. tostring(side), Vector3.new(0.36, 3.8, 0.36), CFrame.new(botPostPos.X, 0.9, botPostPos.Z), PALETTE.TimberDark, Enum.Material.Wood, true, true)
		local railStart = botPostPos + Vector3.new(0, 2.6, 0)
		local railEnd = topEdgeCenter + lat + Vector3.new(0, 2.65, 0)
		makeBeamPart(stairModel, "Handrail_" .. tostring(side), railStart, railEnd, 0.24, 0.24, PALETTE.TimberCedar, Enum.Material.Wood, true, true)
	end
	makeBeamPart(stairModel, "CenterStringer", groundStart + Vector3.new(0, -0.8, 0), topEdgeCenter + Vector3.new(0, -0.22, 0), 0.32, 0.72, PALETTE.TimberDark, Enum.Material.Wood, true, true)

	-- Degraus apoiados fisicamente sobre as longarinas + espelhos (risers) e balaústres verticais
	local stepCount = math.max(8, math.floor(deckY / 0.82))
	local horizLen = horizDir.Magnitude
	local treadDepth = (horizLen / stepCount) + 0.22
	for s = 1, stepCount do
		local t = s / stepCount
		local stepY = t * deckY
		local stepCenter = groundStart + runDir * ((s - 0.5) / stepCount * horizLen)
		makePart(stairModel, "Tread_" .. tostring(s), Vector3.new(width, 0.28, treadDepth), CFrame.lookAt(Vector3.new(stepCenter.X, stepY - 0.14, stepCenter.Z), Vector3.new(stepCenter.X, stepY - 0.14, stepCenter.Z) + runDir), PALETTE.TimberPolished, Enum.Material.WoodPlanks, true, true)
		makePart(stairModel, "Riser_" .. tostring(s), Vector3.new(width - 0.24, (deckY / stepCount) + 0.1, 0.18), CFrame.lookAt(Vector3.new(stepCenter.X, stepY - (deckY / stepCount) * 0.5, stepCenter.Z) - runDir * (treadDepth * 0.42), Vector3.new(stepCenter.X, stepY - (deckY / stepCount) * 0.5, stepCenter.Z) + runDir), PALETTE.TimberDark, Enum.Material.Wood, true, false)

		if s % 2 == 1 then
			for _, side in { -1, 1 } do
				local bPos = stepCenter + rightVec * (side * (width * 0.5 - 0.16))
				makePart(stairModel, string.format("StairBal_%d_%d", s, side), Vector3.new(0.16, 2.55, 0.16), CFrame.new(bPos.X, stepY + 1.25, bPos.Z), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
			end
		end
	end
end

-- Fundação enterrada até Y = -2.0 + estrutura externa de madeira com relevo +0.32
local function buildHouseShell(
	parent: Instance,
	baseCF: CFrame,
	w: number,
	h: number,
	d: number,
	plinthTopY: number,
	wallColor: Color3,
	floors: number
)
	-- Fundação enterrada de Y = -2.0 até plinthTopY
	local foundH = plinthTopY + 2.0
	local foundCenterY = (plinthTopY - 2.0) * 0.5
	makePart(parent, "BuriedFoundation", Vector3.new(w + 0.7, foundH, d + 0.7), baseCF * CFrame.new(0, foundCenterY, 0), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makePart(parent, "FoundationLedge", Vector3.new(w + 0.95, 0.32, d + 0.95), baseCF * CFrame.new(0, plinthTopY - 0.12, 0), PALETTE.StoneMid, Enum.Material.Slate, true, true)

	local bodyY = plinthTopY + h * 0.5
	makePart(parent, "PlasterWalls", Vector3.new(w, h, d), baseCF * CFrame.new(0, bodyY, 0), wallColor, Enum.Material.SmoothPlastic, true, true)

	-- Pilares nos 4 cantos + pilastras + vigas entre andares (+0.32 studs de relevo)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			makePart(parent, "CornerTimber", Vector3.new(0.64, h + 0.2, 0.64), baseCF * CFrame.new(sx * (w * 0.5), bodyY, sz * (d * 0.5)), PALETTE.TimberDark, Enum.Material.Wood, true, true)
		end
	end
	for f = 1, floors do
		local by = plinthTopY + (f / floors) * h
		makePart(parent, "BeltTimber_" .. tostring(f), Vector3.new(w + 0.64, 0.48, d + 0.64), baseCF * CFrame.new(0, by - 0.2, 0), PALETTE.TimberDark, Enum.Material.Wood, false, true)
	end
	for _, sx in { -w * 0.25, w * 0.25 } do
		makePart(parent, "StudF", Vector3.new(0.32, h, 0.36), baseCF * CFrame.new(sx, bodyY, d * 0.5 + 0.14), PALETTE.TimberDark, Enum.Material.Wood, false, true)
		makePart(parent, "StudB", Vector3.new(0.32, h, 0.36), baseCF * CFrame.new(sx, bodyY, -d * 0.5 - 0.14), PALETTE.TimberDark, Enum.Material.Wood, false, true)
	end
end

-- Lanterna monumental de pedra para a escadaria da Mansão (enterrada até Y = -2.0)
local function buildMansionStoneLantern(parent: Instance, name: string, pos: Vector3)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local baseBottom = math.min(-2.0, pos.Y - 2.0)
	local footH = pos.Y + 0.7 - baseBottom
	makePart(m, "BuriedFoot", Vector3.new(2.8, footH, 2.8), CFrame.new(pos.X, (pos.Y + 0.7 + baseBottom) * 0.5, pos.Z), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makeCylinder(m, "Shaft", 1.15, 2.8, CFrame.new(pos.X, pos.Y + 2.1, pos.Z), PALETTE.StoneMid, Enum.Material.Slate, true, true)
	makePart(m, "Platform", Vector3.new(2.4, 0.42, 2.4), CFrame.new(pos.X, pos.Y + 3.7, pos.Z), PALETTE.StoneDark, Enum.Material.Slate, true, true)
	local firebox = makePart(m, "Firebox", Vector3.new(1.2, 1.1, 1.2), CFrame.new(pos.X, pos.Y + 4.45, pos.Z), PALETTE.ShojiGlow, Enum.Material.Neon, false, false, false)
	firebox.Transparency = 0.25
	attachSoftLight(firebox, 0.75, 13)
	for side = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(side * 90), 0)
		makeWedge(m, "Cap_" .. tostring(side), Vector3.new(3.0, 0.85, 1.5), CFrame.new(pos.X, pos.Y + 5.4, pos.Z) * rot * CFrame.new(0, 0, -0.75), PALETTE.StoneDark, Enum.Material.Slate, false, true, false)
	end
end

-- Telhado cônico/dodecagonal (12 segmentos angulados + caibros radiais)
local function buildDodecagonalConeRoof(
	parent: Instance,
	centerPos: Vector3,
	eaveRadius: number,
	coneHeight: number,
	roofColor: Color3
)
	local sides = 12
	local chordW = 2 * eaveRadius * math.tan(math.pi / sides) * 1.06
	for i = 1, sides do
		local a = ((i - 0.5) / sides) * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local midPos = centerPos + dir * (eaveRadius * 0.5) + Vector3.new(0, coneHeight * 0.5, 0)
		local inwardCF = CFrame.lookAt(midPos, centerPos + Vector3.new(0, coneHeight * 0.5, 0)) * CFrame.Angles(0, math.rad(180), 0)
		makeWedge(parent, "ConeSector_" .. tostring(i), Vector3.new(chordW, coneHeight, eaveRadius), inwardCF, roofColor, Enum.Material.Slate, true, true)

		local rafterPos = centerPos + dir * (eaveRadius * 0.72) + Vector3.new(0, -0.18, 0)
		makePart(parent, "ConeTaruki_" .. tostring(i), Vector3.new(0.26, 0.28, eaveRadius * 0.58), CFrame.lookAt(rafterPos, centerPos + Vector3.new(0, -0.18, 0)), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
	end
end

-- =========================================================================
-- 1. MANSÃO HEROICA (X = 0, Z = -126..138, TORRE 28x34, MEDALHÃO "火")
-- =========================================================================

function VillageArchitecture.BuildCouncilMansion(archFolder: Folder, _propsFolder: Folder)
	local m = Instance.new("Model")
	m.Name = "CouncilMansion"
	m.Parent = archFolder

	local spec = VillageLayout.Mansion
	local terraceY = spec.TerraceSize.Y -- 6.5
	local cx = spec.TowerCenter.X -- 0
	local cz = spec.TowerCenter.Z -- -138

	-- A. Terraço enterrado até Y = -2.0 + Escadaria Monumental de 14 degraus largos (largura 22, de Z = -108 até -122)
	local terraceH = terraceY + 2.0
	makePart(m, "TerraceBuriedCore", Vector3.new(spec.TerraceSize.X, terraceH, spec.TerraceSize.Z), CFrame.new(spec.TerraceCenter.X, (terraceY - 2.0) * 0.5, spec.TerraceCenter.Z), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makePart(m, "TerraceTopSlab", Vector3.new(spec.TerraceSize.X + 1.4, 0.55, spec.TerraceSize.Z + 1.4), CFrame.new(spec.TerraceCenter.X, terraceY - 0.25, spec.TerraceCenter.Z), PALETTE.StoneLight, Enum.Material.Slate, true, true)

	local stairSteps = 14
	local stairRun = math.abs(spec.TerraceStartZ - spec.StairBaseZ) -- 14 studs (-108..-122)
	local stepD = stairRun / stairSteps
	for s = 1, stairSteps do
		local topH = (s / stairSteps) * terraceY
		local stepFullH = topH + 2.0
		local sz = spec.StairBaseZ - (s - 0.5) * stepD
		makePart(m, "GrandStep_" .. tostring(s), Vector3.new(22, stepFullH, stepD + 0.15), CFrame.new(cx, (topH - 2.0) * 0.5, sz), PALETTE.StoneLight, Enum.Material.Cobblestone, true, true)
	end

	-- Laterais maciças de pedra chanfrada + 2 lanternas na base e 2 no topo
	for _, side in { -1, 1 } do
		local cheekX = side * 12.2
		makePart(m, "CheekBase_" .. tostring(side), Vector3.new(2.4, 3.4, stairRun + 1.2), CFrame.new(cheekX, -0.3, (spec.StairBaseZ + spec.TerraceStartZ) * 0.5), PALETTE.StoneDark, Enum.Material.Slate, true, true)
		makeWedge(m, "CheekSlope_" .. tostring(side), Vector3.new(2.4, terraceY + 0.8, stairRun), CFrame.new(cheekX, (terraceY + 0.8) * 0.5 + 0.4, (spec.StairBaseZ + spec.TerraceStartZ) * 0.5) * CFrame.Angles(0, math.rad(180), 0), PALETTE.StoneMid, Enum.Material.Slate, true, true)
		buildMansionStoneLantern(m, "StairBaseLantern_" .. tostring(side), Vector3.new(side * 14.8, 0, spec.StairBaseZ + 0.8))
		buildMansionStoneLantern(m, "StairTopLantern_" .. tostring(side), Vector3.new(side * 14.8, terraceY, spec.TerraceStartZ - 0.6))
	end

	-- B. Pórtico de Entrada (Z ~ -123): 4 pilares vermelhos em bases octogonais, portas monumentais e luz controlada
	local porticoZ = cz + 15.8 -- -122.2
	makePart(m, "PorticoFloor", Vector3.new(17.5, 0.5, 7.2), CFrame.new(cx, terraceY + 0.2, porticoZ), PALETTE.StoneMid, Enum.Material.Slate, true, true)
	for idx, px in { -6.4, -2.4, 2.4, 6.4 } do
		-- Base octogonal (2 blocos cruzados a 45°)
		makePart(m, "OctBaseA_" .. tostring(idx), Vector3.new(1.5, 0.9, 1.5), CFrame.new(cx + px, terraceY + 0.65, porticoZ + 2.6), PALETTE.StoneMid, Enum.Material.Slate, true, true)
		makePart(m, "OctBaseB_" .. tostring(idx), Vector3.new(1.5, 0.9, 1.5), CFrame.new(cx + px, terraceY + 0.65, porticoZ + 2.6) * CFrame.Angles(0, math.rad(45), 0), PALETTE.StoneMid, Enum.Material.Slate, true, true)
		makeCylinder(m, "PorticoRedPillar_" .. tostring(idx), 1.05, 8.6, CFrame.new(cx + px, terraceY + 5.3, porticoZ + 2.6), PALETTE.LacquerPillar, Enum.Material.SmoothPlastic, true, true)
	end
	makePart(m, "PorticoLintel", Vector3.new(16.8, 1.0, 6.8), CFrame.new(cx, terraceY + 9.9, porticoZ + 0.4), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	buildKawaraRoof(m, CFrame.new(cx, 0, porticoZ + 0.4), terraceY + 10.4, 15.0, 6.2, 2.8, ROOF_BY_KEY.Crimson)

	-- Portas duplas monumentais com grade dourada/escura + iluminação quente controlada (Brightness = 0.85, Range = 14)
	local porticoWallCF = CFrame.new(cx, terraceY, cz + 14.0)
	makePart(m, "MansionDoorFrame", Vector3.new(7.4, 8.2, 0.9), porticoWallCF * CFrame.new(0, 4.1, 0), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	for _, side in { -1, 1 } do
		local dx = side * 1.65
		makePart(m, "MansionDoorLeaf", Vector3.new(3.1, 7.4, 0.45), porticoWallCF * CFrame.new(dx, 3.7, 0.1), PALETTE.TimberCedar, Enum.Material.WoodPlanks, true, true)
		for g = -1, 2 do
			makePart(m, "GoldDoorBar", Vector3.new(2.7, 0.12, 0.52), porticoWallCF * CFrame.new(dx, 2.2 + g * 1.35, 0.12), PALETTE.BronzeGold, Enum.Material.Metal, false, false, false)
		end
	end
	for _, lx in { -4.4, 4.4 } do
		local lamp = makeCylinder(m, "PorticoChochin", 1.0, 1.45, CFrame.new(cx + lx, terraceY + 8.1, porticoZ + 1.8), PALETTE.RoofCrimson, Enum.Material.Neon, false, false, false)
		lamp.Transparency = 0.2
		attachSoftLight(lamp, 0.85, 14)
	end

	-- C. Torre Cilíndrica Central (diâmetro = 28, altura = 34 acima do terraço)
	local towerD = spec.TowerDiameter -- 28
	local towerR = towerD * 0.5 -- 14
	local drum1H = 22.0
	makeCylinder(m, "TowerStoneRing", towerD + 1.4, 1.4, CFrame.new(cx, terraceY + 0.6, cz), PALETTE.StoneMid, Enum.Material.Cobblestone, true, true)
	makeCylinder(m, "TowerMainCylinder", towerD, drum1H, CFrame.new(cx, terraceY + drum1H * 0.5, cz), PALETTE.PlasterCream, Enum.Material.SmoothPlastic, true, true)

	-- 12 colunas verticais de madeira escura espaçadas uniformemente (relevo = 0.45 studs)
	for i = 1, 12 do
		local a = ((i - 1) / 12) * math.pi * 2 + (math.pi / 12)
		local colPos = Vector3.new(cx + math.cos(a) * (towerR + 0.12), terraceY + drum1H * 0.5, cz + math.sin(a) * (towerR + 0.12))
		makePart(m, "TowerColumn_" .. tostring(i), Vector3.new(0.95, drum1H + 0.4, 0.72), CFrame.lookAt(colPos, Vector3.new(cx, colPos.Y, cz)), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	end

	-- Anéis horizontais moldados + janelas recuadas radiais no 2º andar
	makeCylinder(m, "TowerBeltMid", towerD + 0.75, 0.65, CFrame.new(cx, terraceY + 11.2, cz), PALETTE.TimberDark, Enum.Material.Wood, false, true)
	makeCylinder(m, "TowerBeltTop", towerD + 0.85, 0.75, CFrame.new(cx, terraceY + drum1H - 0.3, cz), PALETTE.TimberDark, Enum.Material.Wood, false, true)

	for i = 1, 10 do
		local a = (i / 10) * math.pi * 2 + math.pi * 0.5
		-- Pula a face frontal exata (+Z, sin(a) > 0.85) onde fica o medalhão "火"
		if math.sin(a) < 0.82 then
			local wCenter = Vector3.new(cx + math.cos(a) * towerR, terraceY + 16.2, cz + math.sin(a) * towerR)
			local wCF = CFrame.lookAt(wCenter, wCenter + Vector3.new(math.cos(a), 0, math.sin(a)))
			buildRecessedWindow(m, wCF, Vector3.zero, 2.6, 3.4, true, false)
		end
	end

	-- Varanda circular no 2º andar (24 segmentos de corrimão vermelho + balaústres a cada 15°)
	local balY = terraceY + 11.6
	local balR = towerR + 3.2 -- 17.2
	makeCylinder(m, "CircularBalconyFloor", balR * 2 + 0.6, 0.65, CFrame.new(cx, balY, cz), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	for seg = 1, 24 do
		local a0 = ((seg - 1) / 24) * math.pi * 2
		local a1 = (seg / 24) * math.pi * 2
		local p0 = Vector3.new(cx + math.cos(a0) * balR, balY + 2.2, cz + math.sin(a0) * balR)
		local p1 = Vector3.new(cx + math.cos(a1) * balR, balY + 2.2, cz + math.sin(a1) * balR)
		makeBeamPart(m, "BalRailTop_" .. tostring(seg), p0, p1, 0.32, 0.28, PALETTE.BridgeRed, Enum.Material.Wood, true, true)
		makeBeamPart(m, "BalRailMid_" .. tostring(seg), p0 - Vector3.new(0, 1.0, 0), p1 - Vector3.new(0, 1.0, 0), 0.20, 0.20, PALETTE.BridgeRed, Enum.Material.Wood, false, false)
		makePart(m, "Baluster15Deg_" .. tostring(seg), Vector3.new(0.24, 2.1, 0.24), CFrame.new(p0.X, balY + 1.15, p0.Z), PALETTE.TimberDark, Enum.Material.Wood, false, true)
	end

	-- Medalhão Real circular (diâmetro = 6.5) com Kanji "火" em SurfaceGui frontal (AlwaysOnTop = false, LightInfluence = 0.5)
	local medY = terraceY + 16.6
	local medRim = makePart(m, "MedallionWoodGoldRim", Vector3.new(0.65, 6.8, 6.8), CFrame.new(cx, medY, cz + towerR + 0.25) * CFrame.Angles(0, math.rad(-90), 0), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)
	medRim.Shape = Enum.PartType.Cylinder
	local medGold = makePart(m, "MedallionGoldBezel", Vector3.new(0.75, 6.5, 6.5), CFrame.new(cx, medY, cz + towerR + 0.32) * CFrame.Angles(0, math.rad(-90), 0), PALETTE.BronzeGold, Enum.Material.Metal, false, true, false)
	medGold.Shape = Enum.PartType.Cylinder
	local medDisc = makePart(m, "MedallionFace", Vector3.new(0.84, 5.8, 5.8), CFrame.new(cx, medY, cz + towerR + 0.40) * CFrame.Angles(0, math.rad(-90), 0), Color3.fromRGB(238, 224, 184), Enum.Material.SmoothPlastic, false, true, false)
	medDisc.Shape = Enum.PartType.Cylinder

	local crestGui = Instance.new("SurfaceGui")
	crestGui.Name = "MansionKanjiGui"
	crestGui.Face = Enum.NormalId.Right
	crestGui.AlwaysOnTop = false
	crestGui.LightInfluence = 0.5
	crestGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	crestGui.PixelsPerStud = 48
	crestGui.Parent = medDisc

	local ringFrame = Instance.new("Frame")
	ringFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	ringFrame.Position = UDim2.fromScale(0.5, 0.5)
	ringFrame.Size = UDim2.fromScale(0.86, 0.86)
	ringFrame.BackgroundColor3 = Color3.fromRGB(238, 224, 184)
	ringFrame.BorderSizePixel = 0
	ringFrame.Parent = crestGui
	local rCorner = Instance.new("UICorner")
	rCorner.CornerRadius = UDim.new(1, 0)
	rCorner.Parent = ringFrame
	local rStroke = Instance.new("UIStroke")
	rStroke.Color = Color3.fromRGB(168, 24, 24)
	rStroke.Thickness = 9
	rStroke.Parent = ringFrame

	local kanjiLbl = Instance.new("TextLabel")
	kanjiLbl.AnchorPoint = Vector2.new(0.5, 0.5)
	kanjiLbl.Position = UDim2.fromScale(0.5, 0.52)
	kanjiLbl.Size = UDim2.fromScale(0.78, 0.78)
	kanjiLbl.BackgroundTransparency = 1
	kanjiLbl.Text = "火"
	kanjiLbl.TextColor3 = Color3.fromRGB(168, 24, 24)
	kanjiLbl.Font = Enum.Font.GothamBlack
	kanjiLbl.TextScaled = true
	kanjiLbl.Parent = ringFrame

	-- Telhado cônico/dodecagonal vermelho-carmesim em 2 níveis + pináculo dourado (totalizando ~34 studs de torre)
	local cone1Y = terraceY + drum1H
	buildDodecagonalConeRoof(m, Vector3.new(cx, cone1Y, cz), towerR + 3.4, 4.6, PALETTE.RoofCrimson)

	local upperCupolaH = 5.2
	makeCylinder(m, "TowerUpperCupola", 18.0, upperCupolaH, CFrame.new(cx, cone1Y + 3.4 + upperCupolaH * 0.5, cz), PALETTE.PlasterBeige, Enum.Material.SmoothPlastic, true, true)
	local cone2Y = cone1Y + 3.4 + upperCupolaH
	buildDodecagonalConeRoof(m, Vector3.new(cx, cone2Y, cz), 12.2, 4.4, PALETTE.RoofCrimson)
	makeCylinder(m, "SpireCollar", 3.2, 1.1, CFrame.new(cx, cone2Y + 4.4, cz), PALETTE.BronzeGold, Enum.Material.Metal, false, true, false)
	makeCylinder(m, "SpirePinacle", 0.75, 4.2, CFrame.new(cx, cone2Y + 6.8, cz), PALETTE.BronzeGold, Enum.Material.Metal, false, true, false)

	-- D. Alas Laterais Simétricas (2 andares, 3 janelas detalhadas por andar, marquise vermelha, mureta e bandeiras)
	for _, side in { -1, 1 } do
		local wx = side * 29.5
		local wz = cz - 1.0
		local wingW, wingH, wingD = 26, 16.5, 20
		local wingCF = CFrame.new(wx, terraceY, wz)
		buildHouseShell(m, wingCF, wingW, wingH, wingD, 0.8, PALETTE.PlasterCream, 2)

		local frontFaceCF = wingCF * CFrame.new(0, 0, wingD * 0.5)
		for _, jx in { -7.8, 0, 7.8 } do
			buildRecessedWindow(m, frontFaceCF, Vector3.new(jx, 4.6, 0), 3.1, 3.6, true, false)
			buildRecessedWindow(m, frontFaceCF, Vector3.new(jx, 12.8, 0), 3.1, 3.6, true, false)
		end

		-- Marquise vermelha entre 1º e 2º andar com suportes diagonais de madeira
		makeWedge(m, "WingMarquise", Vector3.new(wingW + 1.0, 1.15, 2.4), frontFaceCF * CFrame.new(0, 8.8, 1.15) * CFrame.Angles(0, math.rad(180), 0), PALETTE.RoofCrimson, Enum.Material.Slate, true, true)
		for b = -3, 3 do
			makePart(m, "MarquiseSupport", Vector3.new(0.24, 1.1, 0.24), frontFaceCF * CFrame.new(b * 3.6, 8.0, 0.75) * CFrame.Angles(math.rad(45), 0, 0), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
		end

		-- Mureta perimetral baixa + telhado Kawara escuro
		local wingTopY = 0.8 + wingH
		makePart(m, "WingParapetF", Vector3.new(wingW + 0.8, 1.2, 0.55), wingCF * CFrame.new(0, wingTopY + 0.5, wingD * 0.5 - 0.1), PALETTE.StoneMid, Enum.Material.Slate, true, true)
		buildKawaraRoof(m, wingCF, wingTopY + 0.9, wingW - 1.2, wingD - 1.2, 4.4, ROOF_BY_KEY.Slate)

		-- Bandeira vertical vermelha pendurada na extremidade externa de cada ala
		local bannerX = side * (wingW * 0.5 - 1.8)
		makePart(m, "WingBannerRod", Vector3.new(2.4, 0.25, 0.25), frontFaceCF * CFrame.new(bannerX, 15.2, 0.65), PALETTE.BronzeGold, Enum.Material.Metal, false, true, false)
		makePart(m, "WingBannerCloth", Vector3.new(1.85, 8.4, 0.14), frontFaceCF * CFrame.new(bannerX, 10.8, 0.68), PALETTE.BridgeRed, Enum.Material.Fabric, false, true, false)
	end
end

-- =========================================================================
-- 2. OS 4 ARQUÉTIPOS RICOS DE CASAS + LOJA DE MACARRÃO
-- =========================================================================

-- Tipo A: Casa Tradicional Japonesa (Machiya, 2 andares + varanda 2º andar + porta shoji abrindo para a varanda)
local function buildMachiyaHouse(parent: Instance, plot: VillageLayout.BuildingPlot)
	local m = Instance.new("Model")
	m.Name = plot.Id
	m.Parent = parent

	local w, d = plot.Width, plot.Depth
	local h = 16.4
	local plinthH = 1.1
	local baseCF = CFrame.new(plot.Pos.X, 0, plot.Pos.Z) * CFrame.Angles(0, math.rad(plot.Yaw), 0)
	local frontWallCF = baseCF * CFrame.new(0, 0, d * 0.5)

	buildHouseShell(m, baseCF, w, h, d, plinthH, WALL_BY_KEY[plot.PaletteKey], 2)

	-- Térreo: porta japonesa à esquerda + janela recuada com hisashi à direita
	buildJapaneseDoor(m, frontWallCF, Vector3.new(-w * 0.22, plinthH + 3.2, 0), 3.8, 6.4, true, true)
	buildRecessedWindow(m, frontWallCF, Vector3.new(w * 0.24, plinthH + 4.0, 0), 3.6, 3.6, true, true)

	-- 2º andar: varanda de madeira com guarda-corpo + porta shoji real de acesso + 2 janelas laterais
	local balY = plinthH + h * 0.50
	local balD = 2.3
	makePart(m, "BalconyFloor", Vector3.new(w * 0.88, 0.42, balD), frontWallCF * CFrame.new(0, balY, balD * 0.5), PALETTE.TimberCedar, Enum.Material.WoodPlanks, true, true)
	for b = -2, 2 do
		makePart(m, "BalconyKnee", Vector3.new(0.24, 1.3, 0.24), frontWallCF * CFrame.new(b * (w * 0.18), balY - 0.65, 0.7) * CFrame.Angles(math.rad(45), 0, 0), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)
	end
	makePart(m, "BalconyTopRail", Vector3.new(w * 0.88, 0.24, 0.26), frontWallCF * CFrame.new(0, balY + 2.2, balD - 0.14), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	makePart(m, "BalconySideRailL", Vector3.new(0.24, 0.24, balD), frontWallCF * CFrame.new(-w * 0.44 + 0.12, balY + 2.2, balD * 0.5), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	makePart(m, "BalconySideRailR", Vector3.new(0.24, 0.24, balD), frontWallCF * CFrame.new(w * 0.44 - 0.12, balY + 2.2, balD * 0.5), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	for p = -4, 4 do
		makePart(m, "BalPost_" .. tostring(p), Vector3.new(0.18, 2.0, 0.18), frontWallCF * CFrame.new(p * (w * 0.095), balY + 1.15, balD - 0.14), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)
	end

	-- Porta shoji dando acesso real à varanda no 2º andar + janelas recuadas ao lado
	buildJapaneseDoor(m, frontWallCF, Vector3.new(0, balY + 3.0, 0), 3.4, 5.6, false, false)
	buildRecessedWindow(m, frontWallCF, Vector3.new(-w * 0.31, balY + 3.8, 0), 2.6, 3.2, true, false)
	buildRecessedWindow(m, frontWallCF, Vector3.new(w * 0.31, balY + 3.8, 0), 2.6, 3.2, true, false)

	-- Janelas laterais no 2º andar
	buildRecessedWindow(m, baseCF * CFrame.new(-w * 0.5, 0, 0) * CFrame.Angles(0, math.rad(-90), 0), Vector3.new(0, balY + 3.8, 0), 3.2, 3.2, false, false)
	buildRecessedWindow(m, baseCF * CFrame.new(w * 0.5, 0, 0) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(0, balY + 3.8, 0), 3.2, 3.2, false, false)

	buildKawaraRoof(m, baseCF, plinthH + h, w, d, 4.5, ROOF_BY_KEY[plot.RoofKey])
end

-- Tipo B: Comércio / Loja de Vila (vitrine ampla, toldo de lona com hastes, 4 faixas noren, placa vertical SurfaceGui, AC e tubulação)
local function buildShopBuilding(parent: Instance, propsFolder: Folder, plot: VillageLayout.BuildingPlot)
	local m = Instance.new("Model")
	m.Name = plot.Id
	m.Parent = parent

	local w, d = plot.Width, plot.Depth
	local h = 16.8
	local plinthH = 1.0
	local baseCF = CFrame.new(plot.Pos.X, 0, plot.Pos.Z) * CFrame.Angles(0, math.rad(plot.Yaw), 0)
	local frontWallCF = baseCF * CFrame.new(0, 0, d * 0.5)

	buildHouseShell(m, baseCF, w, h, d, plinthH, WALL_BY_KEY[plot.PaletteKey], 2)

	-- Térreo comercial: porta japonesa + vitrine ampla + 4 cortinas noren + toldo de lona com hastes metálicas
	buildJapaneseDoor(m, frontWallCF, Vector3.new(-w * 0.24, plinthH + 3.2, 0), 3.6, 6.3, true, false)
	buildRecessedWindow(m, frontWallCF, Vector3.new(w * 0.20, plinthH + 3.9, 0), w * 0.42, 4.2, true, false)

	local awningTone = if plot.RoofKey == "Crimson" then PALETTE.AwningWine else PALETTE.AwningMoss
	for n = 1, 4 do
		local nx = -w * 0.24 + (n - 2.5) * 0.95
		local nCol = if n % 2 == 0 then PALETTE.NorenCream else awningTone
		makePart(m, "ShopNoren_" .. tostring(n), Vector3.new(0.84, 1.7, 0.12), frontWallCF * CFrame.new(nx, plinthH + 5.7, 0.45), nCol, Enum.Material.Fabric, false, true, false)
	end

	-- Toldo inclinado de lona (listrado ou vinho/musgo) + 2 hastes metálicas diagonais de apoio
	for st = -2, 2 do
		local stW = (w - 1.0) / 5
		local stCol = if (plot.RoofKey == "Slate" and st % 2 ~= 0) then PALETTE.NorenCream else awningTone
		makeDestructiblePart(
			propsFolder,
			string.format("%s_Awning_%d", plot.Id, st),
			Vector3.new(stW + 0.04, 0.28, 2.3),
			frontWallCF * CFrame.new(st * stW, plinthH + 7.4, 1.1) * CFrame.Angles(math.rad(18), 0, 0),
			stCol,
			Enum.Material.Fabric,
			1.8,
			14
		)
	end
	for _, rx in { -w * 0.42, w * 0.42 } do
		makePart(m, "AwningRod", Vector3.new(0.12, 0.12, 2.35), frontWallCF * CFrame.new(rx, plinthH + 6.4, 1.05) * CFrame.Angles(math.rad(-26), 0, 0), PALETTE.MetalDark, Enum.Material.Metal, false, false, false)
	end

	-- Placa vertical de madeira na esquina com texto em SurfaceGui
	local signBoard = makePart(m, "CornerSignBoard", Vector3.new(1.1, 4.4, 0.26), frontWallCF * CFrame.new(w * 0.5 + 0.55, plinthH + 10.6, 0.25), PALETTE.TimberCedar, Enum.Material.WoodPlanks, false, true, false)
	makePart(m, "SignBracketTop", Vector3.new(0.9, 0.16, 0.16), frontWallCF * CFrame.new(w * 0.5 + 0.15, plinthH + 12.4, 0.25), PALETTE.MetalDark, Enum.Material.Metal, false, false, false)
	makePart(m, "SignBracketBot", Vector3.new(0.9, 0.16, 0.16), frontWallCF * CFrame.new(w * 0.5 + 0.15, plinthH + 8.8, 0.25), PALETTE.MetalDark, Enum.Material.Metal, false, false, false)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sGui = Instance.new("SurfaceGui")
		sGui.Face = face
		sGui.AlwaysOnTop = false
		sGui.LightInfluence = 0.6
		sGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sGui.PixelsPerStud = 36
		sGui.Parent = signBoard
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(0.86, 0.9)
		lbl.Position = UDim2.fromScale(0.07, 0.05)
		lbl.BackgroundTransparency = 1
		lbl.Text = plot.ShopLabel or "MARKET"
		lbl.TextColor3 = PALETTE.NorenCream
		lbl.Font = Enum.Font.GothamBold
		lbl.TextWrapped = true
		lbl.TextScaled = true
		lbl.Parent = sGui
	end

	-- 2º andar residencial + AC metálico e tubulação lateral
	buildRecessedWindow(m, frontWallCF, Vector3.new(-w * 0.26, plinthH + h * 0.74, 0), 3.1, 3.4, true, false)
	buildRecessedWindow(m, frontWallCF, Vector3.new(w * 0.26, plinthH + h * 0.74, 0), 3.1, 3.4, true, false)

	local rightSideCF = baseCF * CFrame.new(w * 0.5, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
	makeCylinder(m, "SideConduitPipe", 0.42, h * 0.92, rightSideCF * CFrame.new(-d * 0.25, plinthH + h * 0.48, 0.24), PALETTE.MetalGrey, Enum.Material.Metal, false, true, false)
	makePart(m, "ACUnitBody", Vector3.new(2.2, 1.55, 1.15), rightSideCF * CFrame.new(d * 0.15, plinthH + 9.4, 0.58), Color3.fromRGB(196, 200, 204), Enum.Material.Metal, true, true)
	makeCylinder(m, "ACFanGrille", 1.15, 0.16, rightSideCF * CFrame.new(d * 0.15 - 0.35, plinthH + 9.4, 1.12) * CFrame.Angles(math.rad(90), 0, 0), PALETTE.MetalDark, Enum.Material.Metal, false, false, false)

	buildKawaraRoof(m, baseCF, plinthH + h, w, d, 4.3, ROOF_BY_KEY[plot.RoofKey])
end

-- Tipo C: Sobrado Urbano (teto plano com mureta + capa de pedra, caixa d'água em tripé, dutos e escada aterrada opcional com porta no 2º andar)
local function buildUrbanTownhouse(parent: Instance, plot: VillageLayout.BuildingPlot)
	local m = Instance.new("Model")
	m.Name = plot.Id
	m.Parent = parent

	local w, d = plot.Width, plot.Depth
	local h = 17.0
	local plinthH = 1.1
	local baseCF = CFrame.new(plot.Pos.X, 0, plot.Pos.Z) * CFrame.Angles(0, math.rad(plot.Yaw), 0)
	local frontWallCF = baseCF * CFrame.new(0, 0, d * 0.5)

	buildHouseShell(m, baseCF, w, h, d, plinthH, WALL_BY_KEY[plot.PaletteKey], 2)

	buildJapaneseDoor(m, frontWallCF, Vector3.new(0, plinthH + 3.2, 0), 3.6, 6.3, true, true)
	buildRecessedWindow(m, frontWallCF, Vector3.new(-w * 0.30, plinthH + 4.0, 0), 2.8, 3.3, true, true)
	buildRecessedWindow(m, frontWallCF, Vector3.new(w * 0.30, plinthH + 4.0, 0), 2.8, 3.3, true, true)
	buildRecessedWindow(m, frontWallCF, Vector3.new(-w * 0.28, plinthH + h * 0.74, 0), 3.2, 3.5, true, false)
	buildRecessedWindow(m, frontWallCF, Vector3.new(w * 0.28, plinthH + h * 0.74, 0), 3.2, 3.5, true, false)

	-- Teto plano rodeado por mureta de concreto com capa de pedra
	local roofY = plinthH + h
	makePart(m, "RoofDeck", Vector3.new(w + 0.6, 0.7, d + 0.6), baseCF * CFrame.new(0, roofY + 0.35, 0), PALETTE.StoneDark, Enum.Material.Concrete, true, true)
	for _, pSpec in {
		{ Pos = Vector3.new(0, roofY + 1.5, d * 0.5), Size = Vector3.new(w + 0.6, 1.7, 0.65) },
		{ Pos = Vector3.new(0, roofY + 1.5, -d * 0.5), Size = Vector3.new(w + 0.6, 1.7, 0.65) },
		{ Pos = Vector3.new(-w * 0.5, roofY + 1.5, 0), Size = Vector3.new(0.65, 1.7, d) },
		{ Pos = Vector3.new(w * 0.5, roofY + 1.5, 0), Size = Vector3.new(0.65, 1.7, d) },
	} do
		makePart(m, "RoofParapet", pSpec.Size, baseCF * CFrame.new(pSpec.Pos), WALL_BY_KEY[plot.PaletteKey], Enum.Material.Concrete, true, true)
		makePart(m, "ParapetStoneCap", pSpec.Size * Vector3.new(1.04, 0.16, 1.12), baseCF * CFrame.new(pSpec.Pos + Vector3.new(0, 0.95, 0)), PALETTE.StoneMid, Enum.Material.Slate, true, false)
	end

	-- Caixa d'água cilíndrica metálica sobre tripé + dutos de ventilação no telhado
	local tankCenter = baseCF * CFrame.new(-w * 0.22, roofY + 0.7, -d * 0.18)
	for leg = 1, 3 do
		local la = (leg / 3) * math.pi * 2
		local foot = (tankCenter * CFrame.new(math.cos(la) * 1.9, 0, math.sin(la) * 1.9)).Position
		local head = (tankCenter * CFrame.new(math.cos(la) * 1.35, 2.2, math.sin(la) * 1.35)).Position
		makeBeamPart(m, "TripodLeg_" .. tostring(leg), foot, head, 0.30, 0.30, PALETTE.MetalDark, Enum.Material.Metal, true, true)
	end
	makeCylinder(m, "WaterTankDrum", 3.9, 4.4, tankCenter * CFrame.new(0, 4.3, 0), PALETTE.MetalGrey, Enum.Material.Metal, true, true)
	makeCylinder(m, "WaterTankCap", 4.15, 0.32, tankCenter * CFrame.new(0, 6.6, 0), PALETTE.MetalDark, Enum.Material.Metal, false, true, false)

	-- Duto metálico em L de ventilação
	makePart(m, "RoofVentDuct", Vector3.new(1.8, 1.4, 3.8), baseCF * CFrame.new(w * 0.22, roofY + 1.4, 0.5), PALETTE.MetalGrey, Enum.Material.Metal, true, true)
	makePart(m, "RoofVentHood", Vector3.new(2.1, 1.1, 1.6), baseCF * CFrame.new(w * 0.22, roofY + 2.4, 1.8), PALETTE.MetalDark, Enum.Material.Metal, true, true)

	-- Escada externa 100% aterrada (somente nos lotes marcados) levando a uma PORTA REAL no 2º andar
	if plot.HasExternalStair then
		local secondFloorY = plinthH + h * 0.52
		local stairWidth = 3.0
		local deckDepth = 3.6
		local sideWallCF = baseCF * CFrame.new(-w * 0.5, 0, 0) * CFrame.Angles(0, math.rad(-90), 0)

		-- Plataforma encostada na face externa -X do prédio na altura do 2º andar
		local topDeckCF = baseCF * CFrame.new(-w * 0.5 - stairWidth * 0.5 - 0.15, secondFloorY, -d * 0.18)
		local bottomWorld = (baseCF * CFrame.new(-w * 0.5 - stairWidth * 0.5 - 0.15, 0, d * 0.42)).Position
		buildGroundedStaircase(m, bottomWorld, topDeckCF, stairWidth, deckDepth)

		-- Porta real no 2º andar abrindo exatamente sobre a plataforma!
		buildJapaneseDoor(m, sideWallCF, Vector3.new(-d * 0.18, secondFloorY + 3.0, 0), 3.2, 5.8, false, false)
	end
end

-- Tipo D: Loja de Macarrão na esquina Sudoeste (balcão polido, 5 bancos, 5 cortinas noren, 2 chochin, prateleiras com tigelas e vapor 3D)
local function buildNoodleCornerStand(parent: Instance, propsFolder: Folder, plot: VillageLayout.BuildingPlot)
	local m = Instance.new("Model")
	m.Name = "VillageNoodleStand"
	m.Parent = parent

	local w, d = plot.Width, plot.Depth
	local h = 10.6
	local plinthH = 0.85
	local baseCF = CFrame.new(plot.Pos.X, 0, plot.Pos.Z) * CFrame.Angles(0, math.rad(plot.Yaw), 0)

	-- Fundação enterrada até Y = -2.0
	local foundH = plinthH + 2.0
	makePart(m, "BuriedDeck", Vector3.new(w + 1.0, foundH, d + 1.4), baseCF * CFrame.new(0, (plinthH - 2.0) * 0.5, 0.2), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makePart(m, "FloorTile", Vector3.new(w + 0.6, 0.25, d + 1.0), baseCF * CFrame.new(0, plinthH, 0.2), PALETTE.StoneMid, Enum.Material.Slate, true, true)

	-- Paredes internas, pilares frontais e cozinha iluminada sem estourar
	makePart(m, "BackWall", Vector3.new(w - 0.4, h, 0.9), baseCF * CFrame.new(0, plinthH + h * 0.5, -d * 0.5 + 0.45), PALETTE.PlasterCream, Enum.Material.SmoothPlastic, true, true)
	makePart(m, "SideWallL", Vector3.new(0.9, h, d), baseCF * CFrame.new(-w * 0.5 + 0.45, plinthH + h * 0.5, 0), PALETTE.TimberCedar, Enum.Material.WoodPlanks, true, true)
	makePart(m, "SideWallR", Vector3.new(0.9, h, d), baseCF * CFrame.new(w * 0.5 - 0.45, plinthH + h * 0.5, 0), PALETTE.TimberCedar, Enum.Material.WoodPlanks, true, true)
	makePart(m, "FrontPostL", Vector3.new(0.75, h, 0.75), baseCF * CFrame.new(-w * 0.5 + 0.45, plinthH + h * 0.5, d * 0.5), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	makePart(m, "FrontPostR", Vector3.new(0.75, h, 0.75), baseCF * CFrame.new(w * 0.5 - 0.45, plinthH + h * 0.5, d * 0.5), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	makePart(m, "HeaderBeam", Vector3.new(w, 1.2, 0.8), baseCF * CFrame.new(0, plinthH + h - 0.6, d * 0.5), PALETTE.TimberDark, Enum.Material.Wood, true, true)

	-- Prateleiras internas visíveis atrás do balcão com tigelas empilhadas + panela de caldo + vapor 3D sutil
	for sIdx, sy in { plinthH + 4.4, plinthH + 6.4 } do
		makePart(m, "KitchenShelf_" .. tostring(sIdx), Vector3.new(w - 3.0, 0.24, 1.3), baseCF * CFrame.new(0, sy, -d * 0.5 + 1.5), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)
		for b = -2, 2 do
			makeCylinder(m, string.format("BowlStack_%d_%d", sIdx, b), 0.75, 0.55, baseCF * CFrame.new(b * 2.2, sy + 0.38, -d * 0.5 + 1.5), PALETTE.NorenCream, Enum.Material.SmoothPlastic, false, false, false)
			makeCylinder(m, string.format("BowlRim_%d_%d", sIdx, b), 0.82, 0.14, baseCF * CFrame.new(b * 2.2, sy + 0.66, -d * 0.5 + 1.5), PALETTE.RoofCrimson, Enum.Material.SmoothPlastic, false, false, false)
		end
	end
	makePart(m, "StoveCounter", Vector3.new(w - 2.4, 2.7, 2.0), baseCF * CFrame.new(0, plinthH + 1.35, -d * 0.5 + 2.0), PALETTE.StoneDark, Enum.Material.Slate, true, true)
	makeCylinder(m, "BrothPot", 1.9, 1.5, baseCF * CFrame.new(-2.4, plinthH + 3.4, -d * 0.5 + 2.0), PALETTE.MetalGrey, Enum.Material.Metal, false, true, false)
	for wisp = 1, 3 do
		local steam = makePart(
			m,
			"SteamWisp3D_" .. tostring(wisp),
			Vector3.new(0.85 + wisp * 0.28, 0.7 + wisp * 0.22, 0.85 + wisp * 0.28),
			baseCF * CFrame.new(-2.4 + (wisp - 2) * 0.35, plinthH + 4.3 + wisp * 0.95, -d * 0.5 + 2.1) * CFrame.Angles(0.2 * wisp, 0.5 * wisp, 0),
			Color3.fromRGB(245, 245, 248),
			Enum.Material.SmoothPlastic,
			false,
			false,
			false
		)
		steam.Shape = Enum.PartType.Ball
		steam.Transparency = 0.78 + wisp * 0.05
	end
	makeCylinder(m, "ExhaustPipe", 1.15, 6.8, baseCF * CFrame.new(w * 0.30, plinthH + 12.2, -d * 0.30), PALETTE.MetalDark, Enum.Material.Metal, true, true)

	-- Balcão em madeira polida + 5 bancos redondos de madeira na frente
	makeDestructiblePart(propsFolder, "NoodleServiceCounter", Vector3.new(w - 2.0, 2.8, 1.9), baseCF * CFrame.new(0, plinthH + 1.4, d * 0.5 - 2.0), PALETTE.TimberPolished, Enum.Material.Wood, 1.6, 12)
	for s = -2, 2 do
		local sx = s * 2.6
		makeCylinder(m, "StoolLeg_" .. tostring(s), 0.36, 1.5, baseCF * CFrame.new(sx, plinthH + 0.75, d * 0.5 + 0.15), PALETTE.TimberDark, Enum.Material.Wood, true, true)
		makeCylinder(m, "StoolSeat_" .. tostring(s), 1.32, 0.32, baseCF * CFrame.new(sx, plinthH + 1.6, d * 0.5 + 0.15), PALETTE.TimberPolished, Enum.Material.Wood, true, true)
	end

	-- 5 cortinas noren creme penduradas com caligrafia genérica de macarrão ("麺", sem marca registrada)
	local norenChars = { "味", "拉", "麺", "処", "香" }
	for n = 1, 5 do
		local nx = (n - 3) * 2.85
		local curtain = makePart(m, "Noren_" .. tostring(n), Vector3.new(2.55, 2.3, 0.14), baseCF * CFrame.new(nx, plinthH + 7.6, d * 0.5 + 0.15), PALETTE.NorenCream, Enum.Material.Fabric, false, true, false)
		local nGui = Instance.new("SurfaceGui")
		nGui.Face = Enum.NormalId.Front
		nGui.AlwaysOnTop = false
		nGui.LightInfluence = 0.5
		nGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		nGui.PixelsPerStud = 36
		nGui.Parent = curtain
		local cLbl = Instance.new("TextLabel")
		cLbl.Size = UDim2.fromScale(0.7, 0.7)
		cLbl.Position = UDim2.fromScale(0.15, 0.15)
		cLbl.BackgroundTransparency = 1
		cLbl.Text = norenChars[n]
		cLbl.TextColor3 = Color3.fromRGB(132, 32, 28)
		cLbl.Font = Enum.Font.GothamBlack
		cLbl.TextScaled = true
		cLbl.Parent = nGui
	end

	-- Toldo inclinado vermelho-tijolo + 2 lanternas cilíndricas vermelhas (chochin, Brightness = 0.9)
	makeWedge(m, "BrickRedAwning", Vector3.new(w + 0.6, 0.95, 2.5), baseCF * CFrame.new(0, plinthH + 9.2, d * 0.5 + 1.2) * CFrame.Angles(0, math.rad(180), 0), PALETTE.RoofCrimson, Enum.Material.Fabric, true, true)
	for _, side in { -1, 1 } do
		local lx = side * (w * 0.5 - 0.6)
		local chochin = makeCylinder(m, "RedChochin_" .. tostring(side), 1.25, 2.0, baseCF * CFrame.new(lx, plinthH + 6.8, d * 0.5 + 0.95), PALETTE.BridgeRed, Enum.Material.Neon, false, false, false)
		chochin.Transparency = 0.15
		makeCylinder(m, "ChochinCapT", 1.32, 0.18, baseCF * CFrame.new(lx, plinthH + 7.85, d * 0.5 + 0.95), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
		makeCylinder(m, "ChochinCapB", 1.32, 0.18, baseCF * CFrame.new(lx, plinthH + 5.75, d * 0.5 + 0.95), PALETTE.TimberDark, Enum.Material.Wood, false, false, false)
		attachSoftLight(chochin, 0.9, 13)
	end

	buildKawaraRoof(m, baseCF, plinthH + h, w, d, 3.8, ROOF_BY_KEY.Crimson)
end

-- =========================================================================
-- 3. PORTÃO PRINCIPAL SUL (Z = +145) E PONTES ARQUEADAS COM GIBOSHI REDONDOS
-- =========================================================================

local function buildBridgeFromSpec(parent: Instance, spec: VillageLayout.BridgeSpec)
	local m = Instance.new("Model")
	m.Name = spec.Id
	m.Parent = parent

	local xStart = spec.CenterX - spec.SpanX * 0.5
	local xEnd = spec.CenterX + spec.SpanX * 0.5
	local width = spec.Width
	local halfW = width * 0.5
	local archH = if spec.Style == "MainRed" then 2.9 else 2.0
	local railCol = if spec.Style == "MainRed" then PALETTE.BridgeRed else PALETTE.TimberCedar

	-- Cabeceiras em pedra enterradas até Y = -2.6
	makePart(m, "AbutmentW", Vector3.new(3.8, 2.9, width + 1.6), CFrame.new(xStart - 0.8, -1.25, spec.CenterZ), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)
	makePart(m, "AbutmentE", Vector3.new(3.8, 2.9, width + 1.6), CFrame.new(xEnd + 0.8, -1.25, spec.CenterZ), PALETTE.StoneDark, Enum.Material.Cobblestone, true, true)

	-- Pilares de madeira escura fincados até o fundo do rio (Y = -8.5)
	for pIdx, tFrac in { 0.24, 0.76 } do
		local px = xStart + (xEnd - xStart) * tFrac
		local u = (tFrac - 0.5) * 2
		local py = 0.12 + archH * (1 - u * u)
		local pHeight = py + 8.5
		for _, sz in { spec.CenterZ - halfW + 0.75, spec.CenterZ + halfW - 0.75 } do
			makePart(m, string.format("RiverPier_%d_%d", pIdx, if sz < spec.CenterZ then 1 else 2), Vector3.new(1.15, pHeight, 1.15), CFrame.new(px, py - 0.35 - pHeight * 0.5, sz), PALETTE.TimberDark, Enum.Material.Wood, true, true)
		end
		makeBeamPart(m, "PierCrossTie_" .. tostring(pIdx), Vector3.new(px, py - 2.1, spec.CenterZ - halfW), Vector3.new(px, py - 2.1, spec.CenterZ + halfW), 0.72, 0.72, PALETTE.TimberDark, Enum.Material.Wood, true, true)
	end

	-- Arco suave contínuo: tábuas individuais alternando 2 tons + 2 grandes vigas curvas estruturais + guarda-corpos duplos
	local segs = 24
	for i = 0, segs do
		local t = i / segs
		local u = (t - 0.5) * 2
		local px = xStart + (xEnd - xStart) * t
		local py = 0.12 + archH * (1 - u * u)
		local uPrev = math.max(-1, u - (2 / segs))
		local uNext = math.min(1, u + (2 / segs))
		local pyPrev = 0.12 + archH * (1 - uPrev * uPrev)
		local pyNext = 0.12 + archH * (1 - uNext * uNext)
		local slope = math.atan2(pyNext - pyPrev, (uNext - uPrev) * spec.SpanX * 0.5)
		local plankCol = if i % 2 == 0 then PALETTE.TimberPolished else PALETTE.TimberCedar
		makePart(m, "Plank_" .. tostring(i), Vector3.new(spec.SpanX / segs + 0.14, 0.36, width), CFrame.new(px, py, spec.CenterZ) * CFrame.Angles(0, 0, slope), plankCol, Enum.Material.WoodPlanks, true, true)

		if i < segs then
			local nx = xStart + (xEnd - xStart) * ((i + 1) / segs)
			local nu = (((i + 1) / segs) - 0.5) * 2
			local ny = 0.12 + archH * (1 - nu * nu)

			-- 2 Grandes vigas curvas estruturais por baixo
			for _, zOff in { -halfW + 1.4, halfW - 1.4 } do
				makeBeamPart(m, "CurvedGirder_" .. tostring(i), Vector3.new(px, py - 0.55, spec.CenterZ + zOff), Vector3.new(nx, ny - 0.55, spec.CenterZ + zOff), 0.85, 0.95, PALETTE.TimberDark, Enum.Material.Wood, true, true)
			end

			-- Guarda-corpo com travessas duplas + postes verticais
			for _, sideZ in { spec.CenterZ - halfW + 0.32, spec.CenterZ + halfW - 0.32 } do
				makeBeamPart(m, "RailTop_" .. tostring(i), Vector3.new(px, py + 2.65, sideZ), Vector3.new(nx, ny + 2.65, sideZ), 0.38, 0.34, railCol, Enum.Material.Wood, true, true)
				makeBeamPart(m, "RailMid_" .. tostring(i), Vector3.new(px, py + 1.45, sideZ), Vector3.new(nx, ny + 1.45, sideZ), 0.24, 0.24, railCol, Enum.Material.Wood, false, true)
				if i % 2 == 0 then
					makePart(m, "RailPost_" .. tostring(i), Vector3.new(0.26, 2.55, 0.26), CFrame.new(px, py + 1.35, sideZ), railCol, Enum.Material.Wood, false, true)
				end
			end
		end
	end

	-- Ornamentos giboshi clássicos arredondados em bronze/dourado (cilindro + esfera pequena, ZERO cones/espinhos!)
	for _, tFrac in { 0.0, 0.33, 0.67, 1.0 } do
		local nx = xStart + (xEnd - xStart) * tFrac
		local u = (tFrac - 0.5) * 2
		local ny = 0.12 + archH * (1 - u * u)
		for _, sideZ in { spec.CenterZ - halfW + 0.32, spec.CenterZ + halfW - 0.32 } do
			makePart(m, "NewelPost", Vector3.new(0.68, 3.3, 0.68), CFrame.new(nx, ny + 1.65, sideZ), railCol, Enum.Material.Wood, true, true)
			makeCylinder(m, "GiboshiCollar", 0.78, 0.32, CFrame.new(nx, ny + 3.45, sideZ), PALETTE.BronzeGold, Enum.Material.Metal, false, true, false)
			local bulb = makePart(m, "GiboshiSphere", Vector3.new(0.72, 0.72, 0.72), CFrame.new(nx, ny + 3.92, sideZ), PALETTE.BronzeGold, Enum.Material.Metal, false, true, false)
			bulb.Shape = Enum.PartType.Ball
		end
	end
end

local function buildSouthVillageGate(archFolder: Folder)
	local gateModel = Instance.new("Model")
	gateModel.Name = "SouthVillageGateAndWalls"
	gateModel.Parent = archFolder

	local gSpec = VillageLayout.SouthGate
	local gz = gSpec.GateZ -- 145
	local openHalf = gSpec.OpeningWidth * 0.5 -- 11

	-- Dois grandes pilares maciços verde-musgo escuro (RGB(58, 86, 62)) com molduras de concreto cinza enterrados até Y = -2.0
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "W" else "E"
		local pillarX = side * (openHalf + 4.8) -- ±15.8
		makePart(gateModel, "GatePillarConcreteBase_" .. tag, Vector3.new(10.6, 5.2, 11.6), CFrame.new(pillarX, 0.6, gz), PALETTE.ConcreteGrey, Enum.Material.Concrete, true, true)
		makePart(gateModel, "GateMossPillar_" .. tag, Vector3.new(9.2, 23.0, 10.0), CFrame.new(pillarX, 14.5, gz), PALETTE.GateMossGreen, Enum.Material.Concrete, true, true)
		makePart(gateModel, "GateConcreteFrameF_" .. tag, Vector3.new(9.8, 23.2, 1.1), CFrame.new(pillarX, 14.5, gz - 4.7), PALETTE.ConcreteGrey, Enum.Material.Concrete, true, true)
		makePart(gateModel, "GateConcreteFrameB_" .. tag, Vector3.new(9.8, 23.2, 1.1), CFrame.new(pillarX, 14.5, gz + 4.7), PALETTE.ConcreteGrey, Enum.Material.Concrete, true, true)

		-- Grandes folhas de portão abertas em 35°
		local doorW = openHalf + 0.6 -- 11.6
		local hingeCF = CFrame.new(side * openHalf, 9.6, gz - 1.0) * CFrame.Angles(0, math.rad(side * 35), 0)
		local leafCF = hingeCF * CFrame.new(-side * (doorW * 0.5), 0, 0)
		makePart(gateModel, "GateLeaf_" .. tag, Vector3.new(doorW, 19.2, 1.5), leafCF, PALETTE.GateMossGreen, Enum.Material.WoodPlanks, true, true)
		makePart(gateModel, "GateLeafFrameT_" .. tag, Vector3.new(doorW + 0.2, 1.2, 1.8), leafCF * CFrame.new(0, 8.6, 0), PALETTE.TimberDark, Enum.Material.Wood, false, true)
		makePart(gateModel, "GateLeafFrameM_" .. tag, Vector3.new(doorW + 0.2, 1.1, 1.8), leafCF * CFrame.new(0, 0, 0), PALETTE.TimberDark, Enum.Material.Wood, false, true)
		makePart(gateModel, "GateLeafFrameB_" .. tag, Vector3.new(doorW + 0.2, 1.2, 1.8), leafCF * CFrame.new(0, -8.6, 0), PALETTE.TimberDark, Enum.Material.Wood, false, true)

		-- Muro contínuo de madeira e concreto fechando o perímetro Sul até X = ±166 (enterrado até Y = -2.0)
		local wallStart = openHalf + 9.8 -- 20.8
		local wallLen = gSpec.WallHalfSpanX - wallStart -- 145.2
		local wallCenterX = side * (wallStart + wallLen * 0.5)
		makePart(gateModel, "SouthWallConcreteBase_" .. tag, Vector3.new(wallLen, 5.2, 6.8), CFrame.new(wallCenterX, 0.6, gz), PALETTE.ConcreteGrey, Enum.Material.Concrete, true, true)
		makePart(gateModel, "SouthWallTimber_" .. tag, Vector3.new(wallLen, 10.5, 5.4), CFrame.new(wallCenterX, 8.4, gz), PALETTE.TimberCedar, Enum.Material.WoodPlanks, true, true)
		makePart(gateModel, "SouthWallCap_" .. tag, Vector3.new(wallLen, 1.2, 6.6), CFrame.new(wallCenterX, 14.2, gz), PALETTE.RoofGraphite, Enum.Material.Slate, true, true)
	end

	-- Guarita / Cabine de Controle lateral (lado Oeste interno do portão, livre de lotes) com porta, janelas recuadas e telhado Kawara
	local boothCF = CFrame.new(-(openHalf + 14.5), 0, gz - 9.8) * CFrame.Angles(0, math.rad(90), 0)
	buildHouseShell(gateModel, boothCF, 10.5, 8.4, 8.6, 0.9, PALETTE.PlasterCream, 1)
	buildJapaneseDoor(gateModel, boothCF * CFrame.new(0, 0, 4.3), Vector3.new(-2.4, 3.8, 0), 3.0, 5.8, true, true)
	buildRecessedWindow(gateModel, boothCF * CFrame.new(0, 0, 4.3), Vector3.new(2.3, 4.6, 0), 3.8, 3.0, true, true)
	buildRecessedWindow(gateModel, boothCF * CFrame.new(5.25, 0, 0) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(0, 4.6, 0), 3.6, 3.0, true, false)
	buildKawaraRoof(gateModel, boothCF, 9.3, 10.5, 8.6, 2.8, ROOF_BY_KEY.Slate)

	-- Grande arco / viga superior ligando os pilares + telhado Kawara verde + placa com kanji genérico "門" (Portão) em SurfaceGui
	makePart(gateModel, "GateOverheadArch", Vector3.new(43, 4.4, 9.4), CFrame.new(0, 23.8, gz), PALETTE.TimberDark, Enum.Material.Wood, true, true)
	buildKawaraRoof(gateModel, CFrame.new(0, 0, gz), 26.0, 42, 9.4, 4.2, { Main = PALETTE.GateMossGreen, Rib = PALETTE.RoofGraphiteRib })

	local plaque = makePart(gateModel, "GateSignPlaque", Vector3.new(9.6, 4.2, 0.65), CFrame.new(0, 23.8, gz - 4.85), PALETTE.PlasterCream, Enum.Material.SmoothPlastic, false, true, false)
	makePart(gateModel, "GateSignFrame", Vector3.new(10.4, 4.9, 0.5), CFrame.new(0, 23.8, gz - 4.75), PALETTE.TimberDark, Enum.Material.Wood, false, true, false)
	local pGui = Instance.new("SurfaceGui")
	pGui.Face = Enum.NormalId.Back -- local +Z olha para Sul; face Norte interna da vila é Front (-Z)!
	pGui.AlwaysOnTop = false
	pGui.LightInfluence = 0.5
	pGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	pGui.PixelsPerStud = 36
	pGui.Parent = plaque
	-- Coloca em Front (-Z, voltada para dentro da vila) e Back (+Z, voltada para quem chega de fora)
	pGui.Face = Enum.NormalId.Front
	local gLbl = Instance.new("TextLabel")
	gLbl.Size = UDim2.fromScale(0.88, 0.84)
	gLbl.Position = UDim2.fromScale(0.06, 0.08)
	gLbl.BackgroundTransparency = 1
	gLbl.Text = "門"
	gLbl.TextColor3 = PALETTE.TimberDark
	gLbl.Font = Enum.Font.GothamBlack
	gLbl.TextScaled = true
	gLbl.Parent = pGui
	local pGuiOut = pGui:Clone()
	pGuiOut.Face = Enum.NormalId.Back
	pGuiOut.Parent = plaque

	-- Limites invisíveis de segurança do vale
	local b = VillageLayout.ValleyBounds
	for idx, c in {
		{ Pos = Vector3.new(0, 56, b.PlayableMinZ - 2), Size = Vector3.new(350, 120, 6) },
		{ Pos = Vector3.new(0, 56, b.PlayableMaxZ + 2), Size = Vector3.new(350, 120, 6) },
		{ Pos = Vector3.new(-b.PlayableHalfX - 2, 56, 0), Size = Vector3.new(6, 120, 350) },
		{ Pos = Vector3.new(b.PlayableHalfX + 2, 56, 0), Size = Vector3.new(6, 120, 350) },
	} do
		local clip = makePart(gateModel, "PerimeterBound_" .. tostring(idx), c.Size, CFrame.new(c.Pos), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, true, false, false)
		clip.Transparency = 1
	end
end

function VillageArchitecture.BuildVillageHouses(archFolder: Folder, propsFolder: Folder)
	local townModel = Instance.new("Model")
	townModel.Name = "VillageDistricts"
	townModel.Parent = archFolder

	for _, plot in VillageLayout.BuildingPlots do
		if plot.Type == "NoodleKiosk" then
			buildNoodleCornerStand(townModel, propsFolder, plot)
		elseif plot.Type == "Shop" then
			buildShopBuilding(townModel, propsFolder, plot)
		elseif plot.Type == "Townhouse" then
			buildUrbanTownhouse(townModel, plot)
		else
			buildMachiyaHouse(townModel, plot)
		end
	end

	for _, bridgeSpec in VillageLayout.Bridges do
		buildBridgeFromSpec(townModel, bridgeSpec)
	end

	buildSouthVillageGate(archFolder)
end

return VillageArchitecture
