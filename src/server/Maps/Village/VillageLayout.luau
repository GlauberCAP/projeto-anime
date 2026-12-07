--!strict
-- VillageLayout.luau
-- Fonte única da verdade (Planta Baixa Matemática) do mapa "Village":
--   • Praça Central (R = 52) + Anel de passeio (R = 52..62) em Y = 0.
--   • 4 Avenidas Principais contínuas + alamedas conectadas (zero placas isoladas).
--   • Equação exata do rio GetRiverCenterX(z) e 2 pontes conectadas às vias.
--   • 27 lotes urbanos (BuildingPlots) alinhados matematicamente a 2.5 studs das calçadas.
--   • Monumento integrado ao penhasco Norte (5 rostos em X = -72, -36, 0, +36, +72, Y = 48..54, Z = -158).
--   • Âncoras espaciais exatas para árvores (canteiros da Av. Norte, rio, jardins, crista com 22 árvores e cinturão florestal),
--     8 grupos simétricos da borda da praça (R = 54.6..59), cercas entre lotes, quadros de avisos e props destrutíveis.

export type BuildingType = "Traditional" | "Shop" | "Townhouse" | "NoodleKiosk"

export type IntersectionSpec = {
	Center: Vector3,
	SizeX: number,
	SizeZ: number,
}

export type RoadSegmentSpec = {
	Id: string,
	P1: Vector3,
	P2: Vector3,
	Width: number,
	HasSidewalks: boolean,
}

export type BridgeSpec = {
	Id: string,
	CenterZ: number,
	CenterX: number,
	SpanX: number,
	Width: number,
	Style: "MainRed" | "WoodFootbridge",
}

export type BuildingPlot = {
	Id: string,
	Type: BuildingType,
	Pos: Vector3,
	Yaw: number,
	Width: number,
	Depth: number,
	Floors: number,
	PaletteKey: "Cream" | "Beige" | "Ochre" | "Sage" | "Brick",
	RoofKey: "Slate" | "Crimson" | "DarkSlate",
	DoorPos: Vector3,
	SidewalkPos: Vector3,
	HasExternalStair: boolean?,
	ShopLabel: string?,
}

export type TreeSpot = {
	Pos: Vector3,
	Scale: number,
	TreeType: "Sakura" | "Green",
	EmitPetals: boolean,
	HasStoneCurb: boolean?,
}

export type PlazaEdgeGroupSpec = {
	AngleDeg: number,
	BenchRadius: number,
	LanternRadius: number,
	PlanterRadius: number,
	HasMiniSakura: boolean,
}

export type FenceSpanSpec = {
	Id: string,
	P1: Vector3,
	P2: Vector3,
}

export type PropSpot = {
	Pos: Vector3,
	Yaw: number,
	Kind: "ToroLantern" | "NoticeBoard" | "CrateStack" | "WindowPlanter" | "FoundationShrub",
	Variant: number?,
}

local VillageLayout = {}

-- =========================================================================
-- 1. CONSTANTES DE TERRENO, PRAÇA E MARCOS PRINCIPAIS
-- =========================================================================

VillageLayout.ValleyBounds = {
	MinX = -240,
	MaxX = 240,
	MinZ = -220,
	MaxZ = 220,
	UrbanFlatHalfX = 165,
	UrbanFlatHalfZ = 160,
	PlayableHalfX = 168,
	PlayableMinZ = -172,
	PlayableMaxZ = 162,
}

VillageLayout.Plaza = {
	Center = Vector3.new(0, 0, 0),
	CombatRadius = 52,
	FreeAuditRadius = 50,
	PromenadeInnerRadius = 52,
	PromenadeOuterRadius = 62,
	MedallionRadius = 14,
	SidewalkWidth = 3.5,
	CurbWidth = 0.5,
	SidewalkHeight = 0.18,
	PromenadeHeight = 0.12,
}

VillageLayout.River = {
	MinZ = -175,
	MaxZ = 175,
	ChannelWidth = 22,
	HalfWidth = 11,
	BedBottomY = -7.0,
	BankTopY = -0.35,
	WaterSurfaceY = -0.45,
}

function VillageLayout.GetRiverCenterX(z: number): number
	return 86 + math.sin(z * 0.022) * 12
end

VillageLayout.Mansion = {
	StairBaseZ = -108,
	TerraceStartZ = -122,
	TerraceCenter = Vector3.new(0, 0, -141),
	TerraceSize = Vector3.new(94, 6.5, 38),
	TowerCenter = Vector3.new(0, 6.5, -138),
	TowerDiameter = 28,
	TowerHeight = 34,
}

VillageLayout.Monument = {
	CliffFrontZ = -155,
	CliffBackZ = -195,
	CliffWidth = 230,
	CliffHeight = 92,
	FaceZ = -158,
	BustXs = { -72, -36, 0, 36, 72 },
	BustYs = { 50.0, 52.0, 49.5, 53.0, 50.5 },
}

VillageLayout.SouthGate = {
	GateZ = 145,
	OpeningWidth = 22,
	WallHalfSpanX = 166,
}

-- =========================================================================
-- 2. PONTES E MALHA VIÁRIA CONTÍNUA (ZERO PLACAS SOLTAS)
-- =========================================================================

VillageLayout.Bridges = {
	{
		Id = "MainRedBridge",
		CenterZ = 0,
		CenterX = VillageLayout.GetRiverCenterX(0), -- 86.0
		SpanX = 28,
		Width = 16,
		Style = "MainRed",
	},
	{
		Id = "NorthWoodBridge",
		CenterZ = -72,
		CenterX = VillageLayout.GetRiverCenterX(-72), -- ~74.0
		SpanX = 26,
		Width = 11,
		Style = "WoodFootbridge",
	},
} :: { BridgeSpec }

VillageLayout.RoadSegments = {
	-- 1) Avenida Norte: anel da praça (-52) até a base da escadaria da Mansão (-108)
	{
		Id = "Ave_North",
		P1 = Vector3.new(0, 0, -52),
		P2 = Vector3.new(0, 0, -108),
		Width = 24,
		HasSidewalks = true,
	},
	-- 2) Avenida Sul: anel da praça (+52) até o vão central do Portão Sul (+145, seguindo até +162)
	{
		Id = "Ave_South",
		P1 = Vector3.new(0, 0, 52),
		P2 = Vector3.new(0, 0, 145),
		Width = 22,
		HasSidewalks = true,
	},
	{
		Id = "Ave_SouthGateThreshold",
		P1 = Vector3.new(0, 0, 145),
		P2 = Vector3.new(0, 0, 162),
		Width = 22,
		HasSidewalks = false,
	},
	-- 3) Avenida Oeste: anel da praça (-52) até cruzamento (-104.5), cruzamento (-112) e extensão até -140
	{
		Id = "Ave_West_Inner",
		P1 = Vector3.new(-52, 0, 0),
		P2 = Vector3.new(-104.5, 0, 0),
		Width = 18,
		HasSidewalks = true,
	},
	{
		Id = "Ave_West_Outer",
		P1 = Vector3.new(-119.5, 0, 0),
		P2 = Vector3.new(-140, 0, 0),
		Width = 18,
		HasSidewalks = true,
	},
	{
		Id = "St_WestNorth",
		P1 = Vector3.new(-112, 0, -9),
		P2 = Vector3.new(-112, 0, -95),
		Width = 15,
		HasSidewalks = true,
	},
	{
		Id = "St_WestSouth",
		P1 = Vector3.new(-112, 0, 9),
		P2 = Vector3.new(-112, 0, 95),
		Width = 15,
		HasSidewalks = true,
	},
	-- 4) Avenida Leste: anel da praça (+52) até Ponte Vermelha (+72), cabeceira Leste (+100..+111) e extensão (+125..+150)
	{
		Id = "Ave_East_WestBank",
		P1 = Vector3.new(52, 0, 0),
		P2 = Vector3.new(72, 0, 0),
		Width = 18,
		HasSidewalks = true,
	},
	{
		Id = "Ave_East_BridgeApproach",
		P1 = Vector3.new(100, 0, 0),
		P2 = Vector3.new(111, 0, 0),
		Width = 18,
		HasSidewalks = true,
	},
	{
		Id = "Ave_East_Outer",
		P1 = Vector3.new(125, 0, 0),
		P2 = Vector3.new(150, 0, 0),
		Width = 18,
		HasSidewalks = true,
	},
	-- Alameda marginal ao rio (X = +118, Z de -85 até +85, dividida no cruzamento Z = 0)
	{
		Id = "St_RiverMarginal_North",
		P1 = Vector3.new(118, 0, -9),
		P2 = Vector3.new(118, 0, -85),
		Width = 14,
		HasSidewalks = true,
	},
	{
		Id = "St_RiverMarginal_South",
		P1 = Vector3.new(118, 0, 9),
		P2 = Vector3.new(118, 0, 85),
		Width = 14,
		HasSidewalks = true,
	},
	-- Travessa secundária conectando calçada Leste da Av. Norte (+16) -> Ponte Norte (-72) -> Alameda Marginal (+107)
	{
		Id = "Path_NorthBridge_West",
		P1 = Vector3.new(16, 0, -72),
		P2 = Vector3.new(61, 0, -72),
		Width = 8,
		HasSidewalks = false,
	},
	{
		Id = "Path_NorthBridge_East",
		P1 = Vector3.new(87, 0, -72),
		P2 = Vector3.new(107, 0, -72),
		Width = 8,
		HasSidewalks = false,
	},
} :: { RoadSegmentSpec }

VillageLayout.Intersections = {
	{ Center = Vector3.new(-112, 0, 0), SizeX = 15, SizeZ = 18 },
	{ Center = Vector3.new(118, 0, 0), SizeX = 14, SizeZ = 18 },
} :: { IntersectionSpec }

-- =========================================================================
-- 3. GERADORES MATEMÁTICOS DE LOTES ALINHADOS ÀS CALÇADAS (2.5 STUDS)
-- =========================================================================

local SIDEWALK_TOTAL_OFFSET = 4.0 -- 0.5 meio-fio + 3.5 calçada
local DOOR_SETBACK_FROM_SIDEWALK = 2.5

local function plotOnNSRoad(
	id: string,
	bType: BuildingType,
	roadX: number,
	roadWidth: number,
	sideSign: number,
	alongZ: number,
	width: number,
	depth: number,
	floors: number,
	paletteKey: "Cream" | "Beige" | "Ochre" | "Sage" | "Brick",
	roofKey: "Slate" | "Crimson" | "DarkSlate",
	hasExternalStair: boolean?,
	shopLabel: string?
): BuildingPlot
	local sidewalkEdgeX = roadX + sideSign * (roadWidth * 0.5 + SIDEWALK_TOTAL_OFFSET)
	local doorX = sidewalkEdgeX + sideSign * DOOR_SETBACK_FROM_SIDEWALK
	local centerX = doorX + sideSign * (depth * 0.5)
	local yaw = if sideSign < 0 then 90 else -90
	return {
		Id = id,
		Type = bType,
		Pos = Vector3.new(centerX, 0, alongZ),
		Yaw = yaw,
		Width = width,
		Depth = depth,
		Floors = floors,
		PaletteKey = paletteKey,
		RoofKey = roofKey,
		DoorPos = Vector3.new(doorX, 0, alongZ),
		SidewalkPos = Vector3.new(sidewalkEdgeX, 0, alongZ),
		HasExternalStair = hasExternalStair,
		ShopLabel = shopLabel,
	}
end

local function plotOnEWRoad(
	id: string,
	bType: BuildingType,
	roadZ: number,
	roadWidth: number,
	sideSign: number,
	alongX: number,
	width: number,
	depth: number,
	floors: number,
	paletteKey: "Cream" | "Beige" | "Ochre" | "Sage" | "Brick",
	roofKey: "Slate" | "Crimson" | "DarkSlate",
	hasExternalStair: boolean?,
	shopLabel: string?
): BuildingPlot
	local sidewalkEdgeZ = roadZ + sideSign * (roadWidth * 0.5 + SIDEWALK_TOTAL_OFFSET)
	local doorZ = sidewalkEdgeZ + sideSign * DOOR_SETBACK_FROM_SIDEWALK
	local centerZ = doorZ + sideSign * (depth * 0.5)
	local yaw = if sideSign < 0 then 0 else 180
	return {
		Id = id,
		Type = bType,
		Pos = Vector3.new(alongX, 0, centerZ),
		Yaw = yaw,
		Width = width,
		Depth = depth,
		Floors = floors,
		PaletteKey = paletteKey,
		RoofKey = roofKey,
		DoorPos = Vector3.new(alongX, 0, doorZ),
		SidewalkPos = Vector3.new(alongX, 0, sidewalkEdgeZ),
		HasExternalStair = hasExternalStair,
		ShopLabel = shopLabel,
	}
end

VillageLayout.BuildingPlots = {
	-- Quarteirão Noroeste (6 lotes)
	plotOnNSRoad("NW_NorthAve_1", "Shop", 0, 24, -1, -68, 17, 17, 2, "Cream", "Slate", false, "TEA HOUSE"),
	plotOnNSRoad("NW_NorthAve_2", "Townhouse", 0, 24, -1, -91, 17, 17, 2, "Ochre", "Slate", true, nil),
	plotOnEWRoad("NW_WestAve_1", "Shop", 0, 18, -1, -76, 18, 17, 2, "Beige", "Crimson", false, "SCROLLS"),
	plotOnNSRoad("NW_WestNorth_E1", "Traditional", -112, 15, 1, -56, 18, 17, 2, "Cream", "Slate", false, nil),
	plotOnNSRoad("NW_WestNorth_W1", "Townhouse", -112, 15, -1, -36, 17, 17, 2, "Sage", "Slate", true, nil),
	plotOnNSRoad("NW_WestNorth_W2", "Traditional", -112, 15, -1, -66, 18, 17, 2, "Cream", "Crimson", false, nil),

	-- Quarteirão Sudoeste (7 lotes incluindo Barraca de Lámen na esquina X=-68)
	plotOnEWRoad("SW_NoodleCorner", "NoodleKiosk", 0, 18, 1, -68, 17, 14, 1, "Cream", "Crimson", false, "NOODLES"),
	plotOnEWRoad("SW_WestAve_2", "Shop", 0, 18, 1, -90, 16, 16, 2, "Beige", "Slate", false, "TOOLS"),
	plotOnNSRoad("SW_SouthAve_1", "Shop", 0, 22, -1, 68, 17, 17, 2, "Cream", "Crimson", false, "BAKERY"),
	plotOnNSRoad("SW_SouthAve_2", "Townhouse", 0, 22, -1, 91, 17, 17, 2, "Ochre", "Slate", false, nil),
	plotOnNSRoad("SW_SouthAve_3", "Traditional", 0, 22, -1, 114, 17, 17, 2, "Beige", "Slate", false, nil),
	plotOnNSRoad("SW_WestSouth_W1", "Townhouse", -112, 15, -1, 38, 17, 17, 2, "Cream", "Slate", true, nil),
	plotOnNSRoad("SW_WestSouth_W2", "Shop", -112, 15, -1, 68, 18, 17, 2, "Sage", "Crimson", false, "HERBS"),

	-- Quarteirão Nordeste (4 lotes)
	plotOnNSRoad("NE_NorthAve_1", "Traditional", 0, 24, 1, -86, 15, 16, 2, "Cream", "Slate", false, nil),
	plotOnNSRoad("NE_NorthAve_2", "Traditional", 0, 24, 1, -104, 14, 16, 2, "Beige", "Crimson", false, nil),
	{
		Id = "NE_BridgePath_N",
		Type = "Traditional",
		Pos = Vector3.new(45, 0, -86),
		Yaw = 0,
		Width = 15,
		Depth = 15,
		Floors = 2,
		PaletteKey = "Sage",
		RoofKey = "Slate",
		DoorPos = Vector3.new(45, 0, -78.5),
		SidewalkPos = Vector3.new(45, 0, -76.0),
	},
	{
		Id = "NE_BridgePath_S",
		Type = "Traditional",
		Pos = Vector3.new(50, 0, -58),
		Yaw = 180,
		Width = 15,
		Depth = 15,
		Floors = 2,
		PaletteKey = "Cream",
		RoofKey = "DarkSlate",
		DoorPos = Vector3.new(50, 0, -65.5),
		SidewalkPos = Vector3.new(50, 0, -68.0),
	},

	-- Quarteirão Sudeste (4 lotes)
	plotOnNSRoad("SE_SouthAve_1", "Shop", 0, 22, 1, 64, 16, 17, 2, "Beige", "Slate", false, "TAILOR"),
	plotOnNSRoad("SE_SouthAve_2", "Traditional", 0, 22, 1, 85, 16, 17, 2, "Cream", "Crimson", false, nil),
	plotOnNSRoad("SE_SouthAve_3", "Townhouse", 0, 22, 1, 106, 16, 17, 2, "Ochre", "Slate", false, nil),
	plotOnNSRoad("SE_SouthAve_4", "Traditional", 0, 22, 1, 126, 15, 17, 2, "Sage", "Slate", false, nil),

	-- Bairro Leste Além-Rio (6 lotes)
	plotOnNSRoad("ER_River_N3", "Traditional", 118, 14, 1, -72, 16, 17, 2, "Cream", "Slate", false, nil),
	plotOnNSRoad("ER_River_N2", "Traditional", 118, 14, 1, -48, 16, 17, 2, "Beige", "Crimson", false, nil),
	plotOnNSRoad("ER_River_N1", "Shop", 118, 14, 1, -24, 15, 17, 2, "Brick", "DarkSlate", false, "INN"),
	plotOnNSRoad("ER_River_S1", "Shop", 118, 14, 1, 24, 15, 17, 2, "Ochre", "Slate", false, "SMITHY"),
	plotOnNSRoad("ER_River_S2", "Traditional", 118, 14, 1, 48, 16, 17, 2, "Cream", "DarkSlate", false, nil),
	plotOnNSRoad("ER_River_S3", "Traditional", 118, 14, 1, 72, 16, 17, 2, "Sage", "Crimson", false, nil),
} :: { BuildingPlot }

-- =========================================================================
-- 4. ROTAS DE REDE ELÉTRICA (BORDA EXTERNA DAS CALÇADAS, R > 55)
-- =========================================================================

VillageLayout.PowerGridChains = {
	-- Rota 1: Av. Norte Oeste -> Curva NO -> Av. Oeste Norte -> Rua Oeste-Norte
	{
		Vector3.new(-15.85, 0, -104),
		Vector3.new(-15.85, 0, -78),
		Vector3.new(-15.85, 0, -55),
		Vector3.new(-43.5, 0, -43.5),
		Vector3.new(-55, 0, -12.85),
		Vector3.new(-82, 0, -12.85),
		Vector3.new(-100.65, 0, -12.85),
		Vector3.new(-100.65, 0, -44),
		Vector3.new(-100.65, 0, -82),
	},
	-- Rota 2: Av. Sul Oeste -> Curva SO -> Av. Oeste Sul -> Rua Oeste-Sul
	{
		Vector3.new(-14.85, 0, 138),
		Vector3.new(-14.85, 0, 102),
		Vector3.new(-14.85, 0, 68),
		Vector3.new(-43.5, 0, 43.5),
		Vector3.new(-55, 0, 12.85),
		Vector3.new(-80, 0, 12.85),
		Vector3.new(-100.65, 0, 12.85),
		Vector3.new(-100.65, 0, 44),
		Vector3.new(-100.65, 0, 82),
	},
	-- Rota 3: Av. Sul Leste -> Curva SE -> Travessia Ponte Vermelha -> Alameda Marginal Sul
	{
		Vector3.new(14.85, 0, 138),
		Vector3.new(14.85, 0, 102),
		Vector3.new(14.85, 0, 68),
		Vector3.new(43.5, 0, 43.5),
		Vector3.new(58, 0, 12.85),
		Vector3.new(107.15, 0, 12.85),
		Vector3.new(107.15, 0, 46),
		Vector3.new(107.15, 0, 80),
	},
	-- Rota 4: Av. Norte Leste -> Curva NE -> Travessia Norte do Rio -> Alameda Marginal Norte
	{
		Vector3.new(15.85, 0, -104),
		Vector3.new(15.85, 0, -68),
		Vector3.new(43.5, 0, -43.5),
		Vector3.new(58, 0, -12.85),
		Vector3.new(107.15, 0, -12.85),
		Vector3.new(107.15, 0, -46),
		Vector3.new(107.15, 0, -80),
	},
} :: { { Vector3 } }

-- =========================================================================
-- 5. ÁRVORES PLANEJADAS (AV. NORTE EM CANTEIROS, RIO, JARDINS, CRISTA 22+ E FLORESTA)
-- =========================================================================

VillageLayout.TreeSpots = {
	-- A. Sakuras ladeando a Avenida Norte até a Mansão (em canteiros cercados por meio-fio de pedra!)
	{ Pos = Vector3.new(-43.0, 0, -56.0), Scale = 0.96, TreeType = "Sakura", EmitPetals = true, HasStoneCurb = true },
	{ Pos = Vector3.new(26.5, 0, -61.5), Scale = 0.88, TreeType = "Sakura", EmitPetals = true, HasStoneCurb = true },
	{ Pos = Vector3.new(-24.0, 0, -112.5), Scale = 0.96, TreeType = "Sakura", EmitPetals = true, HasStoneCurb = true },
	{ Pos = Vector3.new(-43.0, 0, -113.0), Scale = 1.04, TreeType = "Sakura", EmitPetals = true, HasStoneCurb = true },
	{ Pos = Vector3.new(43.0, 0, -113.0), Scale = 1.04, TreeType = "Sakura", EmitPetals = true, HasStoneCurb = true },

	-- B. Sakuras emoldurando os quadrantes Sul da Praça (R ~ 73, fora do raio de combate)
	{ Pos = Vector3.new(-51.5, 0, 51.5), Scale = 1.00, TreeType = "Sakura", EmitPetals = true, HasStoneCurb = true },
	{ Pos = Vector3.new(51.5, 0, 51.5), Scale = 1.00, TreeType = "Sakura", EmitPetals = true, HasStoneCurb = true },

	-- C. Sakuras acompanhando as margens sinuosas do rio
	{ Pos = Vector3.new(58.0, 0, -102.0), Scale = 0.98, TreeType = "Sakura", EmitPetals = true, HasStoneCurb = false },
	{ Pos = Vector3.new(60.0, 0, -38.0), Scale = 0.96, TreeType = "Sakura", EmitPetals = true, HasStoneCurb = false },
	{ Pos = Vector3.new(73.0, 0, 32.0), Scale = 1.00, TreeType = "Sakura", EmitPetals = true, HasStoneCurb = false },
	{ Pos = Vector3.new(76.0, 0, 66.0), Scale = 1.02, TreeType = "Sakura", EmitPetals = true, HasStoneCurb = false },
	{ Pos = Vector3.new(74.0, 0, 102.0), Scale = 0.98, TreeType = "Sakura", EmitPetals = false, HasStoneCurb = false },
	{ Pos = Vector3.new(95.0, 0, -98.0), Scale = 0.96, TreeType = "Sakura", EmitPetals = true, HasStoneCurb = false },
	{ Pos = Vector3.new(113.0, 0, 106.0), Scale = 1.00, TreeType = "Sakura", EmitPetals = false, HasStoneCurb = false },

	-- D. Pequenos jardins internos entre quarteirões (Sakuras + Árvores Verdes)
	{ Pos = Vector3.new(-64.0, 0, -44.0), Scale = 0.96, TreeType = "Sakura", EmitPetals = false, HasStoneCurb = false },
	{ Pos = Vector3.new(-62.0, 0, 56.0), Scale = 0.96, TreeType = "Sakura", EmitPetals = false, HasStoneCurb = false },
	{ Pos = Vector3.new(-78.0, 0, -98.0), Scale = 1.06, TreeType = "Green", EmitPetals = false, HasStoneCurb = false },
	{ Pos = Vector3.new(-82.0, 0, 96.0), Scale = 1.08, TreeType = "Green", EmitPetals = false, HasStoneCurb = false },
	{ Pos = Vector3.new(56.0, 0, 88.0), Scale = 1.04, TreeType = "Green", EmitPetals = false, HasStoneCurb = false },
	{ Pos = Vector3.new(-148.0, 0, -92.0), Scale = 1.12, TreeType = "Green", EmitPetals = false, HasStoneCurb = false },
	{ Pos = Vector3.new(-148.0, 0, 94.0), Scale = 1.12, TreeType = "Green", EmitPetals = false, HasStoneCurb = false },
	{ Pos = Vector3.new(154.0, 0, -92.0), Scale = 1.14, TreeType = "Green", EmitPetals = false, HasStoneCurb = false },
	{ Pos = Vector3.new(154.0, 0, 92.0), Scale = 1.14, TreeType = "Green", EmitPetals = false, HasStoneCurb = false },
} :: { TreeSpot }

-- Bosque denso de 22 árvores verdes ao longo da crista ondulada do Monumento Norte
VillageLayout.CliffCrestTreeSpots = {
	{ Pos = Vector3.new(-108, 90, -172), Scale = 0.96, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-96, 93, -184), Scale = 1.05, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-84, 91, -170), Scale = 0.94, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-72, 95, -186), Scale = 1.10, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-60, 92, -172), Scale = 0.98, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-48, 96, -188), Scale = 1.08, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-36, 93, -173), Scale = 0.95, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-24, 97, -187), Scale = 1.12, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-12, 93, -172), Scale = 0.96, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(0, 98, -188), Scale = 1.14, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(12, 93, -172), Scale = 0.96, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(24, 97, -187), Scale = 1.10, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(36, 92, -173), Scale = 0.95, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(48, 96, -188), Scale = 1.08, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(60, 92, -172), Scale = 0.98, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(72, 95, -186), Scale = 1.10, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(84, 91, -171), Scale = 0.94, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(96, 94, -185), Scale = 1.06, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(108, 90, -173), Scale = 0.96, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-66, 98, -196), Scale = 1.15, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(0, 100, -198), Scale = 1.18, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(66, 98, -196), Scale = 1.15, TreeType = "Green", EmitPetals = false },
} :: { TreeSpot }

-- Cinturão denso de floresta verde atrás dos muros Oeste, Leste e Sul da vila
VillageLayout.PerimeterForestSpots = {
	-- Atrás do muro Oeste (X < -174)
	{ Pos = Vector3.new(-180, 0, -142), Scale = 1.18, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-184, 0, -108), Scale = 1.24, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-178, 0, -72), Scale = 1.16, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-186, 0, -36), Scale = 1.22, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-180, 0, 0), Scale = 1.20, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-186, 0, 36), Scale = 1.24, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-178, 0, 72), Scale = 1.16, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-184, 0, 108), Scale = 1.22, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-178, 0, 142), Scale = 1.18, TreeType = "Green", EmitPetals = false },

	-- Atrás do muro Leste (X > +174)
	{ Pos = Vector3.new(180, 0, -142), Scale = 1.18, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(184, 0, -108), Scale = 1.24, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(178, 0, -72), Scale = 1.16, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(186, 0, -36), Scale = 1.22, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(180, 0, 0), Scale = 1.20, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(186, 0, 36), Scale = 1.24, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(178, 0, 72), Scale = 1.16, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(184, 0, 108), Scale = 1.22, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(178, 0, 142), Scale = 1.18, TreeType = "Green", EmitPetals = false },

	-- Atrás do muro do Portão Sul (Z > +156, deixando a estrada central livre)
	{ Pos = Vector3.new(-142, 0, 162), Scale = 1.20, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-106, 0, 166), Scale = 1.24, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-68, 0, 160), Scale = 1.16, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(-34, 0, 162), Scale = 1.14, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(34, 0, 162), Scale = 1.14, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(64, 0, 160), Scale = 1.16, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(124, 0, 164), Scale = 1.22, TreeType = "Green", EmitPetals = false },
	{ Pos = Vector3.new(154, 0, 162), Scale = 1.18, TreeType = "Green", EmitPetals = false },
} :: { TreeSpot }

-- Rochas naturais distribuídas nas margens do rio
VillageLayout.RiverRockZs = { -132, -104, -44, -24, 26, 54, 88, 118 }

-- =========================================================================
-- 6. VIDA URBANA COESA E ÂNCORAS ESPACIAIS VÁLIDAS DE PROPS
-- =========================================================================

-- A. 8 Grupos Simétricos na Borda da Praça Central (R = 55.6..58.2, 100% fora de R < 50!)
VillageLayout.PlazaEdgeGroups = {
	{ AngleDeg = 28, BenchRadius = 56.2, LanternRadius = 57.6, PlanterRadius = 57.8, HasMiniSakura = true },
	{ AngleDeg = 62, BenchRadius = 56.2, LanternRadius = 57.6, PlanterRadius = 57.8, HasMiniSakura = false },
	{ AngleDeg = 118, BenchRadius = 56.2, LanternRadius = 57.6, PlanterRadius = 57.8, HasMiniSakura = false },
	{ AngleDeg = 152, BenchRadius = 56.2, LanternRadius = 57.6, PlanterRadius = 57.8, HasMiniSakura = true },
	{ AngleDeg = 208, BenchRadius = 56.2, LanternRadius = 57.6, PlanterRadius = 57.8, HasMiniSakura = true },
	{ AngleDeg = 242, BenchRadius = 56.2, LanternRadius = 57.6, PlanterRadius = 57.8, HasMiniSakura = false },
	{ AngleDeg = 298, BenchRadius = 56.2, LanternRadius = 57.6, PlanterRadius = 57.8, HasMiniSakura = false },
	{ AngleDeg = 332, BenchRadius = 56.2, LanternRadius = 57.6, PlanterRadius = 57.8, HasMiniSakura = true },
} :: { PlazaEdgeGroupSpec }

-- B. 14 Cercas baixas de bambu/madeira ligando exatamente a lateral de uma casa à lateral da vizinha
VillageLayout.FenceSpans = {
	{ Id = "Fence_NW_NorthAve_1_2", P1 = Vector3.new(-20.5, 0, -76.5), P2 = Vector3.new(-20.5, 0, -82.5) },
	{ Id = "Fence_NW_WestNorth_1_2", P1 = Vector3.new(-126.0, 0, -48.5), P2 = Vector3.new(-126.0, 0, -57.0) },
	{ Id = "Fence_SW_WestAve_1_2", P1 = Vector3.new(-76.5, 0, 17.5), P2 = Vector3.new(-82.0, 0, 17.5) },
	{ Id = "Fence_SW_SouthAve_1_2", P1 = Vector3.new(-19.5, 0, 76.5), P2 = Vector3.new(-19.5, 0, 82.5) },
	{ Id = "Fence_SW_SouthAve_2_3", P1 = Vector3.new(-19.5, 0, 99.5), P2 = Vector3.new(-19.5, 0, 105.5) },
	{ Id = "Fence_SW_WestSouth_1_2", P1 = Vector3.new(-126.0, 0, 46.5), P2 = Vector3.new(-126.0, 0, 59.0) },
	{ Id = "Fence_NE_NorthAve_1_2", P1 = Vector3.new(20.5, 0, -93.5), P2 = Vector3.new(20.5, 0, -97.0) },
	{ Id = "Fence_SE_SouthAve_1_2", P1 = Vector3.new(19.5, 0, 72.0), P2 = Vector3.new(19.5, 0, 77.0) },
	{ Id = "Fence_SE_SouthAve_2_3", P1 = Vector3.new(19.5, 0, 93.0), P2 = Vector3.new(19.5, 0, 98.0) },
	{ Id = "Fence_SE_SouthAve_3_4", P1 = Vector3.new(19.5, 0, 114.0), P2 = Vector3.new(19.5, 0, 118.5) },
	{ Id = "Fence_ER_North_3_2", P1 = Vector3.new(129.5, 0, -64.0), P2 = Vector3.new(129.5, 0, -56.0) },
	{ Id = "Fence_ER_North_2_1", P1 = Vector3.new(129.5, 0, -40.0), P2 = Vector3.new(129.5, 0, -31.5) },
	{ Id = "Fence_ER_South_1_2", P1 = Vector3.new(129.5, 0, 31.5), P2 = Vector3.new(129.5, 0, 40.0) },
	{ Id = "Fence_ER_South_2_3", P1 = Vector3.new(129.5, 0, 56.0), P2 = Vector3.new(129.5, 0, 64.0) },
} :: { FenceSpanSpec }

-- C. Âncoras de Calçadas, Quadros de Avisos, Caixas/Barris nas laterais de lojas, Jardineiras e Arbustos
VillageLayout.Props = {
	-- Lanternas de pedra (Tōrō) espaçadas regularmente nas esquinas e entradas de pontes/avenidas
	{ Pos = Vector3.new(-16.6, 0, -80.0), Yaw = 90, Kind = "ToroLantern" },
	{ Pos = Vector3.new(16.6, 0, -76.0), Yaw = -90, Kind = "ToroLantern" },
	{ Pos = Vector3.new(-15.6, 0, 80.0), Yaw = 90, Kind = "ToroLantern" },
	{ Pos = Vector3.new(15.6, 0, 80.0), Yaw = -90, Kind = "ToroLantern" },
	{ Pos = Vector3.new(15.6, 0, 136.0), Yaw = -90, Kind = "ToroLantern" },
	{ Pos = Vector3.new(-66.0, 0, -13.6), Yaw = 0, Kind = "ToroLantern" },
	{ Pos = Vector3.new(-99.5, 0, 14.5), Yaw = 180, Kind = "ToroLantern" },
	{ Pos = Vector3.new(69.0, 0, -12.8), Yaw = 0, Kind = "ToroLantern" },
	{ Pos = Vector3.new(69.0, 0, 12.8), Yaw = 180, Kind = "ToroLantern" },
	{ Pos = Vector3.new(105.5, 0, -13.6), Yaw = 0, Kind = "ToroLantern" },
	{ Pos = Vector3.new(105.5, 0, 13.6), Yaw = 180, Kind = "ToroLantern" },

	-- 2 Quadros de Avisos Tradicionais (junto à calçada da Avenida Oeste e da Avenida Sul)
	{ Pos = Vector3.new(-61.5, 0, -13.8), Yaw = 0, Kind = "NoticeBoard", Variant = 1 },
	{ Pos = Vector3.new(-15.6, 0, 127.2), Yaw = 90, Kind = "NoticeBoard", Variant = 2 },

	-- Pilhas organizadas de caixas e barris encostadas nas paredes laterais/traseiras das lojas (zero escadas/ruas!)
	{ Pos = Vector3.new(-27.0, 0, -57.2), Yaw = 0, Kind = "CrateStack", Variant = 1 },
	{ Pos = Vector3.new(-87.2, 0, -24.0), Yaw = -90, Kind = "CrateStack", Variant = 2 },
	{ Pos = Vector3.new(-57.3, 0, 23.5), Yaw = 90, Kind = "CrateStack", Variant = 1 },
	{ Pos = Vector3.new(-90.0, 0, 33.6), Yaw = 180, Kind = "CrateStack", Variant = 2 },
	{ Pos = Vector3.new(-26.0, 0, 57.3), Yaw = 180, Kind = "CrateStack", Variant = 1 },
	{ Pos = Vector3.new(-132.5, 0, 79.2), Yaw = 0, Kind = "CrateStack", Variant = 2 },
	{ Pos = Vector3.new(36.7, 0, 64.0), Yaw = 90, Kind = "CrateStack", Variant = 1 },
	{ Pos = Vector3.new(136.0, 0, -14.3), Yaw = 0, Kind = "CrateStack", Variant = 2 },
	{ Pos = Vector3.new(136.0, 0, 14.3), Yaw = 180, Kind = "CrateStack", Variant = 1 },

	-- Jardineiras sob as janelas térreas das casas e lojas principais
	{ Pos = Vector3.new(-17.4, 0, -64.6), Yaw = 90, Kind = "WindowPlanter" },
	{ Pos = Vector3.new(-17.4, 0, -86.2), Yaw = 90, Kind = "WindowPlanter" },
	{ Pos = Vector3.new(-72.4, 0, -14.4), Yaw = 0, Kind = "WindowPlanter" },
	{ Pos = Vector3.new(-16.4, 0, 71.4), Yaw = 90, Kind = "WindowPlanter" },
	{ Pos = Vector3.new(-16.4, 0, 118.0), Yaw = 90, Kind = "WindowPlanter" },
	{ Pos = Vector3.new(17.4, 0, -82.4), Yaw = -90, Kind = "WindowPlanter" },
	{ Pos = Vector3.new(16.4, 0, 88.8), Yaw = -90, Kind = "WindowPlanter" },
	{ Pos = Vector3.new(16.4, 0, 129.6), Yaw = -90, Kind = "WindowPlanter" },
	{ Pos = Vector3.new(126.4, 0, -44.2), Yaw = -90, Kind = "WindowPlanter" },
	{ Pos = Vector3.new(126.4, 0, 51.8), Yaw = -90, Kind = "WindowPlanter" },

	-- Arbustos em camadas (3–5 peças irregulares de LeafyGrass) encostados nas fundações
	{ Pos = Vector3.new(-18.0, 0, -79.0), Yaw = 25, Kind = "FoundationShrub", Variant = 1 },
	{ Pos = Vector3.new(-36.5, 0, -68.0), Yaw = -40, Kind = "FoundationShrub", Variant = 2 },
	{ Pos = Vector3.new(-66.5, 0, -16.0), Yaw = 15, Kind = "FoundationShrub", Variant = 1 },
	{ Pos = Vector3.new(-58.8, 0, 16.5), Yaw = -30, Kind = "FoundationShrub", Variant = 2 },
	{ Pos = Vector3.new(-17.2, 0, 102.5), Yaw = 50, Kind = "FoundationShrub", Variant = 1 },
	{ Pos = Vector3.new(-35.5, 0, 114.0), Yaw = -20, Kind = "FoundationShrub", Variant = 2 },
	{ Pos = Vector3.new(17.8, 0, -95.0), Yaw = 35, Kind = "FoundationShrub", Variant = 1 },
	{ Pos = Vector3.new(37.5, 0, -86.0), Yaw = -55, Kind = "FoundationShrub", Variant = 2 },
	{ Pos = Vector3.new(17.2, 0, 74.5), Yaw = 18, Kind = "FoundationShrub", Variant = 1 },
	{ Pos = Vector3.new(17.2, 0, 116.0), Yaw = -32, Kind = "FoundationShrub", Variant = 2 },
	{ Pos = Vector3.new(126.8, 0, -60.0), Yaw = 40, Kind = "FoundationShrub", Variant = 1 },
	{ Pos = Vector3.new(126.8, 0, 60.0), Yaw = -28, Kind = "FoundationShrub", Variant = 2 },
} :: { PropSpot }

return VillageLayout
