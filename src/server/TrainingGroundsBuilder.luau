--!strict
-- TrainingGroundsBuilder.luau
-- Reconstrói o Campo de Treinamento (Konoha Training Grounds #3) em camadas modulares:
--   1) Terreno orgânico 1400x1400 via Workspace.Terrain (FillBall, FillCylinder, FillBlock + math.noise),
--      mantendo a área central perfeitamente plana em Y = 0 e respeitando o contorno oval anti-void.
--   2) Rio escavado em Enum.Material.Water + Cachoeira animada com 6 Beams sobrepostos, espuma na base,
--      pedras com musgo e Sound 3D suave em loop.
--   3) Árvores e Sakuras orgânicas (troncos segmentados, raízes, galhos, 14 clusters assimétricos — ZERO esferas),
--      arbustos baixos, rochas variadas e lanternas Tōrō destrutíveis fora do centro.
--   4) Arquitetura completa sem peças flutuando (Torre com escada de 3 longarinas e pilares, Torii curvo
--      com 2 lanternas laterais, Ponte Vermelha arqueada com pilares no rio, Pavilhão, Mural, Troncos
--      clássicos, Cavaletes tripé de Shuriken e pilares/caixas/lanternas com tag Constants.Destruction.Tag).
--   5) Iluminação Anime (Future, ClockTime 15.5, Atmosphere, SunRays, Bloom, ColorCorrection) e pastas limpas.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))

local TrainingGroundsBuilder = {}

local WATERFALL_BEAM_TEXTURE = "rbxassetid://4787437624"
local PARTICLE_SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local PARTICLE_SPARKLE_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local WATERFALL_SOUND_ID = "rbxassetid://9120549564"

local FOREST_GREENS = {
	Color3.fromRGB(36, 78, 42),
	Color3.fromRGB(54, 106, 50),
	Color3.fromRGB(78, 132, 62),
}

local SAKURA_PINKS = {
	Color3.fromRGB(242, 138, 178),
	Color3.fromRGB(255, 190, 214),
	Color3.fromRGB(255, 236, 242),
}

-- =========================================================================
-- FUNÇÕES MATEMÁTICAS DE TOPOGRAFIA, RIO E PONTE
-- =========================================================================

local function riverCenterX(z: number): number
	-- Meandro suave: passa por X = 148 na Ponte Vermelha (Z = 0) e na bacia da cachoeira (Z = -144)
	return 148 + math.sin(z * (math.pi / 150)) * 11.5 + math.sin(z * 0.045) * 2.0
end

local function riverHalfWidth(z: number): number
	local base = 14.5 + math.noise(z * 0.042, 3.1) * 2.4
	if z < -122 then
		local poolFactor = math.clamp((-122 - z) / 24, 0, 1)
		base += poolFactor * 10.5
	end
	return base
end

local function distanceToSegmentSq(px: number, pz: number, ax: number, az: number, bx: number, bz: number): number
	local abx = bx - ax
	local abz = bz - az
	local apx = px - ax
	local apz = pz - az
	local abLenSq = abx * abx + abz * abz
	if abLenSq <= 1e-5 then
		return apx * apx + apz * apz
	end
	local t = math.clamp((apx * abx + apz * abz) / abLenSq, 0, 1)
	local dx = apx - abx * t
	local dz = apz - abz * t
	return dx * dx + dz * dz
end

local function isReservedFlatPad(x: number, z: number, margin: number?): boolean
	local m = margin or 0
	-- Grande planície central de combate plana em Y = 0 até a margem oeste do rio
	if x >= (-135 - m) and x <= (130 + m) and z >= (-134 - m) and z <= (130 + m) then
		return true
	end
	-- Pradaria Leste explorável após atravessar a Ponte Vermelha
	if x >= (166 - m) and x <= (212 + m) and math.abs(z) <= (86 + m) then
		return true
	end
	-- Ala Oeste: Torre de observação, escada e cavaletes de shuriken
	if x >= (-158 - m) and x <= (-104 + m) and z >= (-36 - m) and z <= (86 + m) then
		return true
	end
	-- Entrada Sul cerimonial: Portal Torii, Mural e Pavilhão
	if x >= (-68 - m) and x <= (68 + m) and z >= (96 - m) and z <= (150 + m) then
		return true
	end
	-- Cabeceiras da Ponte Vermelha
	if x >= (112 - m) and x <= (186 + m) and math.abs(z) <= (20 + m) then
		return true
	end
	return false
end

local function bridgeDeckY(x: number): number
	local u = math.clamp((x - 148) / 25.0, -1, 1)
	return 0.30 + 6.4 * (1 - u * u)
end

-- =========================================================================
-- HELPERS DE CONSTRUÇÃO (ZERO PartType.Ball EM COPAS OU MONTANHAS)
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
	castShadow: boolean?,
	canQuery: boolean?
): Part
	local delta = b - a
	local length = delta.Magnitude
	local mid = (a + b) * 0.5
	local cf = if length > 1e-4 then CFrame.lookAt(mid, b) else CFrame.new(mid)
	return makePart(
		parent,
		name,
		Vector3.new(width, height, math.max(length, 0.15)),
		cf,
		color,
		material,
		canCollide,
		if castShadow ~= nil then castShadow else true,
		canQuery
	)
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
	-- Cilindro tem eixo circular ao longo do X local; gira +90° no Y para alinhar X ao eixo Z (a -> b)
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
	p:SetAttribute("VoxelMinSize", minVoxel or 2.0)
	p:SetAttribute("DestructionRespawn", respawnDelay or 10)
	if minTier then
		p:SetAttribute("MinBreakTier", minTier)
	end
	p.Parent = parent
	-- Registra a tag por último para o DestructionService salvar Size/CFrame/Transparency finais
	CollectionService:AddTag(p, Constants.Destruction.Tag)
	return p
end

local function sampleTerrainY(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 190, z), Vector3.new(0, -230, 0), params)
	if hit then
		return hit.Position.Y
	end
	return 0
end

local function makeToroLantern(parent: Instance, name: string, groundPos: Vector3, yawDeg: number)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local baseCF = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	local stoneDark = Color3.fromRGB(94, 98, 104)
	local stoneMid = Color3.fromRGB(122, 125, 128)
	local mossTone = Color3.fromRGB(80, 114, 62)

	-- Base enterrada no terreno para jamais flutuar mesmo em margens irregulares
	makePart(m, "Footing", Vector3.new(3.8, 3.6, 3.8), baseCF * CFrame.new(0, -1.5, 0), stoneDark, Enum.Material.Slate, true, true)
	makeDestructiblePart(m, "Pedestal", Vector3.new(2.7, 0.78, 2.7), baseCF * CFrame.new(0, 0.65, 0), stoneMid, Enum.Material.Cobblestone, 1.8, 12)
	makeDestructiblePart(m, "Column", Vector3.new(1.25, 3.4, 1.25), baseCF * CFrame.new(0, 2.7, 0), stoneMid, Enum.Material.Slate, 1.8, 12)
	makeDestructiblePart(m, "MidPlate", Vector3.new(2.6, 0.50, 2.6), baseCF * CFrame.new(0, 4.6, 0), stoneDark, Enum.Material.Slate, 1.8, 12)

	-- Núcleo luminoso interno + caixa de vidro destrutível (Tier Light)
	local glowCore = makePart(m, "FlameCore", Vector3.new(0.85, 0.95, 0.85), baseCF * CFrame.new(0, 5.45, 0), Color3.fromRGB(255, 206, 118), Enum.Material.Neon, false, false, false)
	makeDestructiblePart(m, "FireboxGlass", Vector3.new(1.55, 1.35, 1.55), baseCF * CFrame.new(0, 5.45, 0), Color3.fromRGB(255, 214, 146), Enum.Material.Glass, 1.6, 10, "Light", 0.35)
	for _, off in {
		Vector3.new(-0.82, 5.45, -0.82),
		Vector3.new(0.82, 5.45, -0.82),
		Vector3.new(-0.82, 5.45, 0.82),
		Vector3.new(0.82, 5.45, 0.82),
	} do
		makePart(m, "Mullion", Vector3.new(0.28, 1.48, 0.28), baseCF * CFrame.new(off), stoneDark, Enum.Material.Slate, true, true)
	end

	local light = Instance.new("PointLight")
	light.Name = "LanternLight"
	light.Color = Color3.fromRGB(255, 198, 114)
	light.Brightness = 1.45
	light.Range = 22
	light.Shadows = false
	light.Parent = glowCore

	makeDestructiblePart(m, "RoofBase", Vector3.new(3.5, 0.42, 3.5), baseCF * CFrame.new(0, 6.28, 0), stoneDark, Enum.Material.Slate, 2.0, 12)
	for side = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(side * 90), 0)
		makeWedge(m, "RoofSlope_" .. tostring(side), Vector3.new(3.6, 1.05, 1.9), baseCF * rot * CFrame.new(0, 6.9, -0.9), stoneMid, Enum.Material.Slate, false, true, false)
	end
	makeWedge(m, "MossCap", Vector3.new(1.75, 0.26, 1.35), baseCF * CFrame.new(-0.4, 6.76, -1.05) * CFrame.Angles(0, math.rad(25), 0), mossTone, Enum.Material.LeafyGrass, false, true, false)
	makeCylinder(m, "FinialNeck", 0.56, 0.56, baseCF * CFrame.new(0, 7.62, 0), stoneDark, Enum.Material.Slate, false, true, false)
	makeWedge(m, "FinialTip", Vector3.new(0.46, 0.68, 0.46), baseCF * CFrame.new(0, 8.12, 0), mossTone, Enum.Material.Slate, false, true, false)
end

-- =========================================================================
-- 5. ILUMINAÇÃO ANIME (Future, Atmosphere, SunRays, Bloom, ColorCorrection)
-- =========================================================================

local function configureLighting(rootModel: Model)
	pcall(function()
		(Lighting :: any).Technology = Enum.Technology.Future
	end)
	pcall(function()
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.25
		Lighting.ClockTime = 15.5
		Lighting.Brightness = 2.70
		Lighting.Ambient = Color3.fromRGB(82, 95, 92)
		Lighting.OutdoorAmbient = Color3.fromRGB(118, 136, 136)
		Lighting.ColorShift_Top = Color3.fromRGB(255, 240, 212)
		Lighting.ColorShift_Bottom = Color3.fromRGB(72, 90, 96)
		Lighting.EnvironmentDiffuseScale = 0.70
		Lighting.EnvironmentSpecularScale = 0.50
	end)

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	atmo.Density = 0.25
	atmo.Offset = 0.14
	atmo.Color = Color3.fromRGB(198, 224, 255)
	atmo.Decay = Color3.fromRGB(124, 154, 194)
	atmo.Glare = 0.20
	atmo.Haze = 1.4

	local rays = Lighting:FindFirstChild("AnimeSunRays") :: SunRaysEffect?
	if not rays then
		rays = Instance.new("SunRaysEffect")
		rays.Name = "AnimeSunRays"
		rays.Parent = Lighting
	end
	rays.Intensity = 0.10
	rays.Spread = 0.60

	local bloom = Lighting:FindFirstChild("AnimeBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "AnimeBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.30
	bloom.Size = 18
	bloom.Threshold = 1.15

	local cc = Lighting:FindFirstChild("AnimeColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "AnimeColorCorrection"
		cc.Parent = Lighting
	end
	cc.Brightness = 0.02
	cc.Contrast = 0.08
	cc.Saturation = 0.12
	cc.TintColor = Color3.fromRGB(255, 255, 255)

	rootModel:SetAttribute("LightingTechnology", "Future")
	rootModel:SetAttribute("ClockTime", 15.5)
	rootModel:SetAttribute("ShadowSoftness", 0.25)
	rootModel:SetAttribute("AtmosphereDensity", 0.25)
	rootModel:SetAttribute("AtmosphereHaze", 1.4)
	rootModel:SetAttribute("BloomIntensity", 0.30)
	rootModel:SetAttribute("ColorCorrectionSaturation", 0.12)
	rootModel:SetAttribute("ColorCorrectionContrast", 0.08)
end

-- =========================================================================
-- 1 & 2. TERRENO ORGÂNICO + RIO ESCAVADO E PADRÃO HÍDRICO
-- =========================================================================

local function buildTerrainAndRiver()
	local terrain = Workspace.Terrain
	terrain:Clear()
	pcall(function()
		terrain.Decoration = true
	end)
	pcall(function()
		terrain.WaterWaveSize = 0.25
		terrain.WaterWaveSpeed = 14
		terrain.WaterTransparency = 0.35
		terrain.WaterReflectance = 0.7
		terrain.WaterColor = Color3.fromRGB(48, 155, 195)
	end)

	-- 1. Planície base 1400×1400 estritamente alinhada com topo em Y = 0
	terrain:FillBlock(CFrame.new(0, -14, 0), Vector3.new(1400, 28, 1400), Enum.Material.Grass)
	terrain:FillBlock(CFrame.new(0, -24, 0), Vector3.new(1400, 12, 1400), Enum.Material.Rock)

	-- 2. Arena central plana em Y = 0 misturando Ground e Mud com transição orgânica para LeafyGrass e Grass
	for x = -132, 128, 4 do
		for z = -132, 132, 4 do
			local radial = math.sqrt(x * x + z * z)
			local edgeNoise = math.noise(x * 0.032, z * 0.032) * 18 + math.noise(x * 0.095, z * 0.095) * 6.5
			local arenaMetric = radial + edgeNoise

			local pathBridge = distanceToSegmentSq(x, z, 28, 0, 124, 0)
			local pathTorii = distanceToSegmentSq(x, z, 0, 24, 0, 144)
			local pathPosts = distanceToSegmentSq(x, z, 0, -24, 0, -120)
			local pathTower = distanceToSegmentSq(x, z, -36, 12, -130, 28)
			local pathEasels = distanceToSegmentSq(x, z, -96, 32, -110, 74)
			local pathNotice = distanceToSegmentSq(x, z, -8, 44, -42, 108)
			local pathPav = distanceToSegmentSq(x, z, 10, 44, 46, 108)
			local minPathSq = math.min(pathBridge, pathTorii, pathPosts, pathTower, pathEasels, pathNotice, pathPav)

			local mat: Enum.Material? = nil
			if arenaMetric < 56 or minPathSq < 38 then
				local mudBlend = math.noise(x * 0.08 + 7.4, z * 0.08 - 3.1)
				mat = if mudBlend > 0.20 then Enum.Material.Mud else Enum.Material.Ground
			elseif arenaMetric < 74 or minPathSq < 82 then
				local fringeBlend = math.noise(x * 0.12 - 2.3, z * 0.12 + 5.7)
				if fringeBlend > -0.10 then
					mat = Enum.Material.LeafyGrass
				elseif fringeBlend > -0.35 then
					mat = Enum.Material.Ground
				end
			elseif arenaMetric < 90 then
				if math.noise(x * 0.10 + 1.1, z * 0.10 - 2.2) > 0.05 then
					mat = Enum.Material.LeafyGrass
				end
			end

			if mat then
				terrain:FillBlock(CFrame.new(x + 2, -2, z + 2), Vector3.new(4, 4, 4), mat)
			end
		end
	end

	-- Trilha leste da Pradaria após a Ponte Vermelha (plana em Y = 0)
	for x = 172, 206, 4 do
		for z = -22, 22, 4 do
			local d = math.abs(z) + math.noise(x * 0.12, z * 0.12) * 4.5
			if d < 9.5 then
				local mudMix = math.noise(x * 0.09, z * 0.09)
				terrain:FillBlock(CFrame.new(x + 2, -2, z + 2), Vector3.new(4, 4, 4), if mudMix > 0.25 then Enum.Material.Mud else Enum.Material.Ground)
			elseif d < 16.0 then
				terrain:FillBlock(CFrame.new(x + 2, -2, z + 2), Vector3.new(4, 4, 4), Enum.Material.LeafyGrass)
			end
		end
	end

	-- Círculos nivelados de terra batida (Mud) sob os 3 troncos clássicos de treino (topo estrito em Y = 0)
	for _, px in { -10, 0, 10 } do
		terrain:FillCylinder(CFrame.new(px, -1.5, -114), 3.0, 3.6, Enum.Material.Mud)
	end

	-- 3. Relevo natural suave nas margens do vale (FillBall e FillCylinder com math.noise, preservando áreas planas)
	local marginKnollCount = 54
	for i = 1, marginKnollCount do
		local a = (i / marginKnollCount) * math.pi * 2 + 0.13
		local r = 152 + math.noise(math.cos(a) * 2.2, math.sin(a) * 2.2) * 22
		local kx = math.cos(a) * r + 14
		local kz = math.sin(a) * r
		local ballR = 11 + math.abs(math.noise(i * 0.71, 2.3)) * 10
		local rx = riverCenterX(kz)
		local clearRiver = math.abs(kx - rx) > (riverHalfWidth(kz) + ballR + 5) or kz <= -165 or kz >= 235
		local clearWaterfall = not (math.abs(kx - 148) < 34 and kz >= -172 and kz <= -120)

		if clearRiver and clearWaterfall and not isReservedFlatPad(kx, kz, ballR + 4) then
			local nMat = math.noise(kx * 0.06, kz * 0.06)
			local mat = if nMat > 0.18 then Enum.Material.LeafyGrass elseif nMat > -0.25 then Enum.Material.Grass else Enum.Material.Ground
			local crownY = -ballR * 0.42 + math.abs(math.noise(kx * 0.04, kz * 0.04)) * 4.5
			terrain:FillBall(Vector3.new(kx, crownY, kz), ballR, mat)
			terrain:FillCylinder(CFrame.new(kx, -3.5, kz), 7.0, ballR * 1.15, Enum.Material.Grass)
		end
	end

	-- 4. Montanhas e cristas irregulares em 4 anéis usando FillBall, FillCylinder, FillBlock e math.noise
	local bandSpecs = {
		{ R = 204, Slices = 48, BaseH = 16, AmpH = 18, BaseW = 25 },
		{ R = 266, Slices = 52, BaseH = 40, AmpH = 34, BaseW = 35 },
		{ R = 348, Slices = 44, BaseH = 72, AmpH = 48, BaseW = 48 },
		{ R = 452, Slices = 36, BaseH = 104, AmpH = 56, BaseW = 66 },
	}
	for bIdx, bSpec in bandSpecs do
		for step = 1, bSpec.Slices do
			local a = (step / bSpec.Slices) * math.pi * 2 + bIdx * 0.09
			local rJitter = math.noise(math.cos(a) * 1.85, math.sin(a) * 1.85, bIdx * 3.1) * (16 + bIdx * 5)
			local radius = bSpec.R + rJitter
			local x = math.cos(a) * radius + 12
			local z = math.sin(a) * radius

			local rx = riverCenterX(z)
			local clearRiver = math.abs(x - rx) > (riverHalfWidth(z) + bSpec.BaseW * 0.92) or z <= -166 or z >= 235
			local inWaterfallChute = math.abs(x - 148) < 30 and z >= -172 and z <= -120

			if clearRiver and not inWaterfallChute and not isReservedFlatPad(x, z, bSpec.BaseW * 0.65) then
				local n1 = math.noise(x * 0.015, z * 0.015, bIdx * 1.7)
				local n2 = math.noise(x * 0.044 + 6.4, z * 0.044 - 5.1, bIdx)
				local height = math.max(8, bSpec.BaseH + (n1 + 0.35) * bSpec.AmpH + n2 * 12)
				local footprint = bSpec.BaseW + n2 * 6.5
				local coreMat = if bIdx >= 2 then Enum.Material.Rock else Enum.Material.Grass
				local ridgeMat = if bIdx == 1
					then Enum.Material.LeafyGrass
					elseif bIdx == 2 then (if n1 > 0.08 then Enum.Material.Rock else Enum.Material.LeafyGrass)
					else (if n1 > 0 then Enum.Material.Slate else Enum.Material.Basalt)

				-- Base ampla ancorada com FillBlock/FillCylinder e picos orgânicos esculpidos com FillBall assimétricos
				if bIdx <= 2 then
					terrain:FillBlock(CFrame.new(x, height * 0.22 - 4, z) * CFrame.Angles(0, a + n2 * 0.6, 0), Vector3.new(footprint * 1.4, height * 0.48 + 8, footprint * 1.25), coreMat)
				end
				terrain:FillCylinder(CFrame.new(x, height * 0.38 - 3, z), height * 0.72 + 6, footprint * 0.92, coreMat)

				-- Ombros e cristas irregulares via FillBall sobrepostos com variação Perlin
				for lobe = 1, 2 do
					local la = a + lobe * 2.2 + n2 * 1.4
					local lOff = footprint * (0.28 + lobe * 0.12)
					local lx = x + math.cos(la) * lOff
					local lz = z + math.sin(la) * lOff
					local lr = footprint * (0.58 - lobe * 0.10) + math.abs(n1) * 4.5
					local ly = height * (0.55 + (2 - lobe) * 0.16) - lr * 0.35
					terrain:FillBall(Vector3.new(lx, ly, lz), lr, if lobe == 1 then ridgeMat else coreMat)
				end
				terrain:FillBall(Vector3.new(x + n2 * 5, height - footprint * 0.22, z + n1 * 5), footprint * 0.46, ridgeMat)
			end
		end
	end

	-- 5. Maciço rochoso do desfiladeiro da Cachoeira ao Norte-Leste (atrás de Z = -163)
	terrain:FillBlock(CFrame.new(148, 26, -184), Vector3.new(56, 62, 36), Enum.Material.Slate)
	terrain:FillCylinder(CFrame.new(116, 26, -162), 58, 19, Enum.Material.Rock)
	terrain:FillCylinder(CFrame.new(180, 26, -162), 58, 19, Enum.Material.Rock)
	terrain:FillBall(Vector3.new(114, 42, -172), 18, Enum.Material.Rock)
	terrain:FillBall(Vector3.new(182, 43, -172), 18, Enum.Material.Rock)
	terrain:FillBall(Vector3.new(98, 30, -160), 17, Enum.Material.LeafyGrass)
	terrain:FillBall(Vector3.new(198, 31, -158), 17, Enum.Material.LeafyGrass)
	terrain:FillCylinder(CFrame.new(116, 56, -162), 5, 16, Enum.Material.LeafyGrass)
	terrain:FillCylinder(CFrame.new(180, 56, -162), 5, 16, Enum.Material.LeafyGrass)

	-- Canal alimentador superior da cachoeira (Y = 44..48.5)
	terrain:FillBlock(CFrame.new(148, 52, -184), Vector3.new(20, 14, 38), Enum.Material.Air)
	terrain:FillBlock(CFrame.new(148, 43.5, -184), Vector3.new(20, 4, 38), Enum.Material.Rock)
	terrain:FillBlock(CFrame.new(148, 46.8, -184), Vector3.new(18, 3.2, 36), Enum.Material.Water)

	-- Recorte limpo de Air em frente à queda para manter os 6 Beams 100% visíveis
	terrain:FillBlock(CFrame.new(148, 30, -151), Vector3.new(26, 64, 28), Enum.Material.Air)

	-- 6. Escavação e preenchimento contínuo do rio em 4 passagens ordenadas
	-- Passagem 1: limpa canal e lagoa de impacto com Air
	terrain:FillCylinder(CFrame.new(148, 13, -142), 40, 28.0, Enum.Material.Air)
	for z = -152, 236, 3 do
		local rx = riverCenterX(z)
		local hw = riverHalfWidth(z)
		terrain:FillCylinder(CFrame.new(rx, 12, z), 38, hw + 2.2, Enum.Material.Air)
	end

	-- Passagem 2: assenta o leito pedregoso e arenoso abaixo da coluna de água (Y = -12..-6)
	terrain:FillCylinder(CFrame.new(148, -10.5, -142), 7.0, 30.5, Enum.Material.Rock)
	for z = -152, 236, 3 do
		local rx = riverCenterX(z)
		local hw = riverHalfWidth(z)
		local bedMat = if math.noise(z * 0.11, 2.4) > 0.05 then Enum.Material.Sand else Enum.Material.Rock
		terrain:FillCylinder(CFrame.new(rx, -9.0, z), 6.0, hw + 3.6, bedMat)
	end

	-- Passagem 3: bordas naturais de areia e grama musgosa esculpidas com FillBall fora do leito
	for z = -150, 234, 4 do
		local rx = riverCenterX(z)
		local hw = riverHalfWidth(z)
		for _, side in { -1, 1 } do
			local bankX = rx + side * (hw + 3.4)
			local bankMat = if math.noise(bankX * 0.14, z * 0.14) > 0.02 then Enum.Material.LeafyGrass else Enum.Material.Sand
			terrain:FillCylinder(CFrame.new(bankX, -2.0, z), 4.0, 2.0, bankMat)
			if math.abs(z) > 16 and z > -126 and math.noise(z * 0.21, side * 4.1) > 0.25 then
				terrain:FillBall(Vector3.new(bankX + side * 2.2, -1.6, z), 2.8, bankMat)
			end
		end
	end

	-- Passagem 4 (POR ÚLTIMO): preenche toda a água de Y = -6 até Y = 0 sem cortes nem blocos azuis
	terrain:FillCylinder(CFrame.new(148, -3.5, -142), 7.0, 27.4, Enum.Material.Water)
	for z = -152, 236, 2.5 do
		local rx = riverCenterX(z)
		local hw = riverHalfWidth(z)
		terrain:FillCylinder(CFrame.new(rx, -3.0, z), 6.0, hw + 2.0, Enum.Material.Water)
	end
end

-- =========================================================================
-- 2. CACHOEIRA ANIMADA (6 BEAMS SOBREPOSTOS, ESPUMA, PEDRAS, SOUND 3D SUAVE)
-- =========================================================================

local function buildWaterfallAndWaterVFX(waterFolder: Folder)
	local model = Instance.new("Model")
	model.Name = "WaterfallSystem"
	model.Parent = waterFolder

	-- Laje rochosa do vertedouro no topo (Z = -164) e ressalto intermediário com musgo
	makePart(model, "SpillwayLip", Vector3.new(23, 3.6, 7.2), CFrame.new(148, 45.6, -163.5) * CFrame.Angles(math.rad(16), 0, 0), Color3.fromRGB(68, 72, 78), Enum.Material.Slate, true, true)
	makeWedge(model, "MidCliffStep", Vector3.new(24, 9.0, 12.0), CFrame.new(148, 19.5, -160.5) * CFrame.Angles(0, math.rad(180), 0), Color3.fromRGB(76, 80, 86), Enum.Material.Rock, true, true)
	makePart(model, "MidMossShelf", Vector3.new(6.8, 2.2, 5.2), CFrame.new(134.5, 22.8, -162.5), Color3.fromRGB(76, 80, 86), Enum.Material.Rock, true, true)
	makePart(model, "MidMossStep", Vector3.new(6.2, 0.75, 4.6), CFrame.new(134.5, 24.1, -162.5), Color3.fromRGB(78, 118, 56), Enum.Material.LeafyGrass, false, true, false)

	-- Paredes anguladas de apoio atrás dos Beams (sem cubos empilhados)
	makeWedge(model, "BackCliffL", Vector3.new(16, 48, 12), CFrame.new(137, 24, -166) * CFrame.Angles(0, math.rad(175), 0), Color3.fromRGB(60, 64, 72), Enum.Material.Slate, true, true)
	makeWedge(model, "BackCliffR", Vector3.new(16, 48, 12), CFrame.new(159, 24, -166) * CFrame.Angles(0, math.rad(-175), 0), Color3.fromRGB(60, 64, 72), Enum.Material.Slate, true, true)

	local emitterPart = makePart(model, "WaterfallEmitter", Vector3.new(1, 1, 1), CFrame.new(148, 24, -155), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, false, false)
	emitterPart.Transparency = 1

	local function makeBeamAttachment(name: string, worldPos: Vector3, rightVec: Vector3): Attachment
		local att = Instance.new("Attachment")
		att.Name = name
		local r = rightVec.Unit
		local up = Vector3.new(1, 0, 0)
		local back = r:Cross(up)
		if back.Magnitude < 1e-4 then
			up = Vector3.new(0, 0, 1)
			back = r:Cross(up)
		end
		att.WorldCFrame = CFrame.fromMatrix(worldPos, r, up.Unit, back.Unit)
		att.Parent = emitterPart
		return att
	end

	local attTop = makeBeamAttachment("TopLip", Vector3.new(148, 47.2, -161.2), Vector3.new(0, -0.22, 0.98))
	local attMid = makeBeamAttachment("MidCascade", Vector3.new(148, 24.0, -153.6), Vector3.new(0, -0.62, 0.78))
	local attPool = makeBeamAttachment("PoolImpact", Vector3.new(148, -0.3, -145.5), Vector3.new(0, -1.0, 0.18))
	local attTopW = makeBeamAttachment("TopLipW", Vector3.new(144.2, 47.0, -161.0), Vector3.new(0, -0.24, 0.97))
	local attPoolW = makeBeamAttachment("PoolImpactW", Vector3.new(143.6, -0.3, -145.2), Vector3.new(0, -1.0, 0.18))
	local attTopE = makeBeamAttachment("TopLipE", Vector3.new(151.8, 47.0, -161.0), Vector3.new(0, -0.24, 0.97))
	local attPoolE = makeBeamAttachment("PoolImpactE", Vector3.new(152.4, -0.3, -145.2), Vector3.new(0, -1.0, 0.18))

	-- 6 Beams sobrepostos com fluxo contínuo rápido, larguras variadas e NumberSequence de transparência
	local beamConfigs = {
		{
			Name = "MainTorrent",
			A0 = attTop,
			A1 = attPool,
			Tex = WATERFALL_BEAM_TEXTURE,
			W0 = 16.5,
			W1 = 23.5,
			C0 = 9.0,
			C1 = 4.6,
			Speed = 4.6,
			Len = 1.6,
			Emit = 0.35,
			ZOff = 0.0,
			Col = ColorSequence.new(Color3.fromRGB(186, 238, 255), Color3.fromRGB(255, 255, 255)),
			Trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.42),
				NumberSequenceKeypoint.new(0.14, 0.08),
				NumberSequenceKeypoint.new(0.84, 0.12),
				NumberSequenceKeypoint.new(1.0, 0.52),
			}),
		},
		{
			Name = "FastCoreStream",
			A0 = attTop,
			A1 = attPool,
			Tex = WATERFALL_BEAM_TEXTURE,
			W0 = 11.8,
			W1 = 16.2,
			C0 = 8.4,
			C1 = 4.0,
			Speed = 5.8,
			Len = 1.4,
			Emit = 0.44,
			ZOff = 0.2,
			Col = ColorSequence.new(Color3.fromRGB(224, 250, 255), Color3.fromRGB(255, 255, 255)),
			Trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.48),
				NumberSequenceKeypoint.new(0.22, 0.12),
				NumberSequenceKeypoint.new(0.78, 0.16),
				NumberSequenceKeypoint.new(1.0, 0.58),
			}),
		},
		{
			Name = "UpperDropCore",
			A0 = attTop,
			A1 = attMid,
			Tex = WATERFALL_BEAM_TEXTURE,
			W0 = 15.0,
			W1 = 19.2,
			C0 = 5.5,
			C1 = 2.6,
			Speed = 5.2,
			Len = 1.4,
			Emit = 0.40,
			ZOff = 0.35,
			Col = ColorSequence.new(Color3.fromRGB(224, 250, 255), Color3.fromRGB(255, 255, 255)),
			Trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.30),
				NumberSequenceKeypoint.new(0.5, 0.10),
				NumberSequenceKeypoint.new(1.0, 0.42),
			}),
		},
		{
			Name = "LowerDropCore",
			A0 = attMid,
			A1 = attPool,
			Tex = WATERFALL_BEAM_TEXTURE,
			W0 = 19.2,
			W1 = 27.0,
			C0 = 4.8,
			C1 = 2.8,
			Speed = 6.2,
			Len = 1.5,
			Emit = 0.42,
			ZOff = 0.50,
			Col = ColorSequence.new(Color3.fromRGB(232, 252, 255), Color3.fromRGB(255, 255, 255)),
			Trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.24),
				NumberSequenceKeypoint.new(0.72, 0.14),
				NumberSequenceKeypoint.new(1.0, 0.54),
			}),
		},
		{
			Name = "WestFoamRibbon",
			A0 = attTopW,
			A1 = attPoolW,
			Tex = PARTICLE_SMOKE_TEXTURE,
			W0 = 9.5,
			W1 = 15.0,
			C0 = 8.2,
			C1 = 4.2,
			Speed = 4.0,
			Len = 2.2,
			Emit = 0.45,
			ZOff = 0.65,
			Col = ColorSequence.new(Color3.fromRGB(235, 252, 255), Color3.fromRGB(255, 255, 255)),
			Trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.54),
				NumberSequenceKeypoint.new(0.45, 0.28),
				NumberSequenceKeypoint.new(1.0, 0.66),
			}),
		},
		{
			Name = "EastFoamRibbon",
			A0 = attTopE,
			A1 = attPoolE,
			Tex = PARTICLE_SMOKE_TEXTURE,
			W0 = 9.8,
			W1 = 15.6,
			C0 = 8.6,
			C1 = 4.4,
			Speed = 4.4,
			Len = 2.3,
			Emit = 0.45,
			ZOff = 0.72,
			Col = ColorSequence.new(Color3.fromRGB(235, 252, 255), Color3.fromRGB(255, 255, 255)),
			Trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.52),
				NumberSequenceKeypoint.new(0.5, 0.26),
				NumberSequenceKeypoint.new(1.0, 0.64),
			}),
		},
	}

	for _, cfg in beamConfigs do
		local b = Instance.new("Beam")
		b.Name = cfg.Name
		b.Attachment0 = cfg.A0
		b.Attachment1 = cfg.A1
		b.Texture = cfg.Tex
		b.TextureMode = Enum.TextureMode.Wrap
		b.TextureSpeed = cfg.Speed
		b.TextureLength = cfg.Len
		b.Width0 = cfg.W0
		b.Width1 = cfg.W1
		b.CurveSize0 = cfg.C0
		b.CurveSize1 = cfg.C1
		b.Segments = 24
		b.FaceCamera = true
		b.LightEmission = cfg.Emit
		b.LightInfluence = 0.55
		b.ZOffset = cfg.ZOff
		b.Color = cfg.Col
		b.Transparency = cfg.Trans
		b.Parent = emitterPart
	end

	-- Espuma animada na base da cachoeira, respingo no ressalto e ondulações na água
	local plungeBase = makePart(model, "WaterfallPlungeVFX", Vector3.new(22, 0.6, 12), CFrame.new(148, 0.25, -144.5), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, false, false)
	plungeBase.Transparency = 1

	local foam = Instance.new("ParticleEmitter")
	foam.Name = "SplashFoam"
	foam.Texture = PARTICLE_SMOKE_TEXTURE
	foam.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(210, 244, 255))
	foam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 3.2),
		NumberSequenceKeypoint.new(0.45, 7.0),
		NumberSequenceKeypoint.new(1.0, 10.2),
	})
	foam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.24),
		NumberSequenceKeypoint.new(0.6, 0.45),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	foam.Lifetime = NumberRange.new(0.85, 1.55)
	foam.Rate = 42
	foam.Speed = NumberRange.new(6.0, 13.0)
	foam.SpreadAngle = Vector2.new(75, 75)
	foam.Acceleration = Vector3.new(0, -20, 0)
	foam.RotSpeed = NumberRange.new(-90, 90)
	foam.Rotation = NumberRange.new(0, 360)
	foam.Parent = plungeBase

	local mist = Instance.new("ParticleEmitter")
	mist.Name = "RisingMist"
	mist.Texture = PARTICLE_SMOKE_TEXTURE
	mist.Color = ColorSequence.new(Color3.fromRGB(240, 252, 255))
	mist.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 7.5),
		NumberSequenceKeypoint.new(1.0, 20.0),
	})
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.86),
		NumberSequenceKeypoint.new(0.28, 0.60),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	mist.Lifetime = NumberRange.new(2.2, 3.8)
	mist.Rate = 18
	mist.Speed = NumberRange.new(2.8, 6.8)
	mist.SpreadAngle = Vector2.new(60, 60)
	mist.Acceleration = Vector3.new(0, 2.5, 2.8)
	mist.RotSpeed = NumberRange.new(-30, 30)
	mist.Parent = plungeBase

	local ripples = Instance.new("ParticleEmitter")
	ripples.Name = "SurfaceRipples"
	ripples.Texture = PARTICLE_SPARKLE_TEXTURE
	ripples.Color = ColorSequence.new(Color3.fromRGB(224, 250, 255))
	ripples.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ripples.EmissionDirection = Enum.NormalId.Top
	ripples.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 5.0),
		NumberSequenceKeypoint.new(0.5, 18.0),
		NumberSequenceKeypoint.new(1.0, 32.0),
	})
	ripples.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.32),
		NumberSequenceKeypoint.new(0.7, 0.68),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	ripples.Lifetime = NumberRange.new(1.4, 2.2)
	ripples.Rate = 12
	ripples.Speed = NumberRange.new(0.2, 0.35)
	ripples.Parent = plungeBase

	local midSplashPart = makePart(model, "MidStepSplash", Vector3.new(18, 0.8, 6), CFrame.new(148, 24.2, -153.5), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, false, false)
	midSplashPart.Transparency = 1
	local midFoam = foam:Clone()
	midFoam.Rate = 22
	midFoam.Parent = midSplashPart

	-- Som 3D de cachoeira em loop bem suave (sem competir com CombatSFX)
	local sound = Instance.new("Sound")
	sound.Name = "WaterfallLoop"
	sound.SoundId = WATERFALL_SOUND_ID
	sound.Looped = true
	sound.Playing = true
	sound.Volume = 0.24
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 18
	sound.RollOffMaxDistance = 210
	sound.Parent = plungeBase

	-- Pedras facetadas com musgo nas margens e no entorno da bacia (zero cubos idênticos)
	for idx = 1, 32 do
		local rz = -132 + idx * 10.2
		local rx = riverCenterX(rz)
		local hw = riverHalfWidth(rz)
		local onEast = (idx % 2 == 0)
		local inWater = (idx % 5 == 0) and math.abs(rz) > 18
		local rockX = if inWater
			then rx + (if onEast then 5.2 else -5.4)
			else rx + (if onEast then hw + 2.6 else -(hw + 2.6))
		local rockY = if inWater then -1.25 else -0.60
		local rSize = 3.0 + (idx % 4) * 1.35
		local rockPos = Vector3.new(rockX, rockY, rz)
		local rockRot = CFrame.Angles(math.rad((idx * 17) % 12 - 6), math.rad(idx * 41), math.rad((idx * 13) % 10 - 5))

		makeWedge(model, "RiverRockMain_" .. tostring(idx), Vector3.new(rSize * 1.4, rSize * 1.15, rSize * 1.25), CFrame.new(rockPos) * rockRot, Color3.fromRGB(90, 94, 100), Enum.Material.Rock, true, true)
		makeWedge(model, "RiverRockSpur_" .. tostring(idx), Vector3.new(rSize * 0.95, rSize * 0.72, rSize * 0.95), CFrame.new(rockPos + Vector3.new(0, rSize * 0.16, 0)) * rockRot * CFrame.Angles(0, math.rad(115), 0), Color3.fromRGB(106, 110, 115), Enum.Material.Slate, false, true, false)
		makePart(model, "RiverMoss_" .. tostring(idx), Vector3.new(rSize * 0.85, 0.32, rSize * 0.72), CFrame.new(rockPos + Vector3.new(0, rSize * 0.34, 0)) * rockRot, Color3.fromRGB(76, 122, 54), Enum.Material.LeafyGrass, false, true, false)
	end
end

-- =========================================================================
-- 3. PENHASCOS ESCULPIDOS + ÁRVORES/SAKURAS ORGÂNICAS + ARBUSTOS, ROCHAS E TŌRŌ
-- =========================================================================

local function buildCarvedCliffs(foliageFolder: Folder)
	local cliffsModel = Instance.new("Model")
	cliffsModel.Name = "SculptedCliffs"
	cliffsModel.Parent = foliageFolder

	local cliffSpecs = {
		{ Pos = Vector3.new(124, 22, -158), Size = Vector3.new(18, 46, 16), Yaw = 26, Pitch = 6, Col = Color3.fromRGB(82, 86, 94) },
		{ Pos = Vector3.new(108, 17, -154), Size = Vector3.new(16, 36, 15), Yaw = 40, Pitch = 6, Col = Color3.fromRGB(74, 78, 86) },
		{ Pos = Vector3.new(172, 23, -158), Size = Vector3.new(18, 48, 16), Yaw = -26, Pitch = 6, Col = Color3.fromRGB(82, 86, 94) },
		{ Pos = Vector3.new(188, 18, -152), Size = Vector3.new(17, 38, 15), Yaw = -40, Pitch = 6, Col = Color3.fromRGB(74, 78, 86) },
		{ Pos = Vector3.new(-62, 14, -152), Size = Vector3.new(26, 30, 18), Yaw = 16, Pitch = 6, Col = Color3.fromRGB(78, 82, 90) },
		{ Pos = Vector3.new(42, 15, -156), Size = Vector3.new(28, 32, 18), Yaw = -14, Pitch = 7, Col = Color3.fromRGB(84, 88, 96) },
		{ Pos = Vector3.new(-120, 15, -138), Size = Vector3.new(24, 32, 18), Yaw = 28, Pitch = 6, Col = Color3.fromRGB(76, 80, 88) },
	}

	for idx, spec in cliffSpecs do
		local cf = CFrame.new(spec.Pos) * CFrame.Angles(math.rad(spec.Pitch), math.rad(spec.Yaw), math.rad((idx % 2 == 0) and 4 or -4))
		makeWedge(cliffsModel, "CliffFaceA_" .. tostring(idx), spec.Size, cf, spec.Col, Enum.Material.Slate, true, true)
		makeWedge(cliffsModel, "CliffFaceB_" .. tostring(idx), spec.Size * Vector3.new(0.84, 0.76, 0.88), cf * CFrame.new(spec.Size.X * 0.22, -spec.Size.Y * 0.14, spec.Size.Z * 0.12) * CFrame.Angles(0, math.rad(38), 0), Color3.fromRGB(68, 72, 80), Enum.Material.Rock, true, true)
		local ridgeCF = cf * CFrame.new(0, spec.Size.Y * 0.45, spec.Size.Z * 0.36)
		makeWedge(cliffsModel, "CliffMoss_" .. tostring(idx), Vector3.new(spec.Size.X * 0.80, 1.5, spec.Size.Z * 0.38), ridgeCF, Color3.fromRGB(74, 118, 54), Enum.Material.LeafyGrass, false, true, false)
	end
end

local function buildDetailedTree(
	parent: Instance,
	name: string,
	groundPos: Vector3,
	height: number,
	trunkRadius: number,
	isSakura: boolean,
	seed: number
)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent

	local barkCol = if isSakura then Color3.fromRGB(82, 58, 52) else Color3.fromRGB(92, 62, 42)
	local barkDark = Color3.fromRGB(68, 46, 34)
	local palette = if isSakura then SAKURA_PINKS else FOREST_GREENS
	local s = height / 14

	local leanX = math.noise(seed * 1.7, 0.5) * 2.4
	local leanZ = math.noise(0.5, seed * 2.3) * 2.4

	-- Raízes cilíndricas apoiadas e cravadas fundo no terreno (-4.6)
	for r = 1, 4 do
		local ra = (r / 4) * math.pi * 2 + seed * 0.7
		local rootStart = groundPos + Vector3.new(math.cos(ra) * trunkRadius * 0.35, 1.8, math.sin(ra) * trunkRadius * 0.35)
		local rootEnd = groundPos + Vector3.new(math.cos(ra) * (trunkRadius * 2.5 + 1.4), -4.6, math.sin(ra) * (trunkRadius * 2.5 + 1.4))
		makeCylinderBeam(model, "Root_" .. tostring(r), rootStart, rootEnd, trunkRadius * 0.76, barkDark, Enum.Material.Wood, true, true)
	end

	-- 3 segmentos inclinados de tronco cilíndrico em Wood
	local p0 = groundPos + Vector3.new(0, -4.6, 0)
	local p1 = groundPos + Vector3.new(leanX * 0.32, height * 0.36, leanZ * 0.32)
	local p2 = groundPos + Vector3.new(leanX * 0.72, height * 0.70, leanZ * 0.72)
	local p3 = groundPos + Vector3.new(leanX, height, leanZ)

	makeCylinderBeam(model, "TrunkSeg1", p0, p1, trunkRadius * 2.0, barkCol, Enum.Material.Wood, true, true)
	makeCylinderBeam(model, "TrunkSeg2", p1:Lerp(p0, 0.08), p2, trunkRadius * 1.58, barkCol, Enum.Material.Wood, true, true)
	makeCylinderBeam(model, "TrunkSeg3", p2:Lerp(p1, 0.08), p3, trunkRadius * 1.18, barkCol, Enum.Material.Wood, false, true)

	-- Clusters assimétricos rotacionados em LeafyGrass/Grass (14 por árvore — ZERO PartType.Ball)
	local function addLeafCluster(cName: string, pos: Vector3, size: Vector3, rot: CFrame, idxColor: number, branchOrigin: Vector3?)
		if branchOrigin then
			makeCylinderBeam(model, "Twig_" .. cName, branchOrigin, pos, trunkRadius * 0.36, barkDark, Enum.Material.Wood, false, true, false)
		end
		local tone = palette[((idxColor + math.floor(seed)) % #palette) + 1]
		local cMat = if (idxColor % 2 == 0) then Enum.Material.Grass else Enum.Material.LeafyGrass
		if idxColor % 3 == 0 then
			makeWedge(model, cName, size * Vector3.new(1.06, 1.15, 1.04), CFrame.new(pos) * rot, tone, cMat, false, true, false)
		else
			makePart(model, cName, size, CFrame.new(pos) * rot, tone, cMat, false, true, false)
		end
	end

	-- 2 clusters centrais coroando o ápice do tronco
	addLeafCluster("CrownCore_1", p3 + Vector3.new(0, 0.9 * s, 0), Vector3.new(8.0 * s, 4.2 * s, 7.6 * s), CFrame.Angles(math.rad(4), seed * 0.8, math.rad(-3)), 1, nil)
	addLeafCluster("CrownCore_2", p3 + Vector3.new(0.4 * s, 2.7 * s, -0.3 * s), Vector3.new(6.2 * s, 3.6 * s, 5.8 * s), CFrame.Angles(math.rad(-7), seed * 1.4 + 0.7, math.rad(6)), 2, nil)

	-- 4 galhos bifurcados principais + 4 sub-galhos -> 8 clusters ligados diretamente às pontas + 4 clusters externos (total = 14)
	local branchAnchors: { Vector3 } = {}
	for b = 1, 4 do
		local ba = (b / 4) * math.pi * 2 + seed * 1.1
		local bSpread = height * (0.34 + ((b % 2) * 0.06))
		local bHeight = height * (0.22 + ((b % 3) * 0.05))
		local origin = if b <= 2 then p2 else p2:Lerp(p3, 0.55)
		local branchTip = origin + Vector3.new(math.cos(ba) * bSpread, bHeight, math.sin(ba) * bSpread)
		makeCylinderBeam(model, "Branch_" .. tostring(b), origin, branchTip, trunkRadius * 0.74, barkDark, Enum.Material.Wood, false, true, false)
		table.insert(branchAnchors, branchTip)

		local lobeRot = CFrame.Angles(math.rad(((b * 11) % 14) - 7), ba, math.rad(((b * 9) % 12) - 6))
		addLeafCluster("BranchLobe_" .. tostring(b), branchTip + Vector3.new(0, 0.65 * s, 0), Vector3.new(6.8 * s, 3.7 * s, 6.2 * s), lobeRot, b, nil)

		local subA = ba + 0.54
		local subOrigin = origin:Lerp(branchTip, 0.48)
		local subTip = origin + Vector3.new(math.cos(subA) * bSpread * 0.84, bHeight * 1.18, math.sin(subA) * bSpread * 0.84)
		makeCylinderBeam(model, "SubBranch_" .. tostring(b), subOrigin, subTip, trunkRadius * 0.48, barkDark, Enum.Material.Wood, false, true, false)
		table.insert(branchAnchors, subTip)

		addLeafCluster("SubLobe_" .. tostring(b), subTip + Vector3.new(0, 0.55 * s, 0), Vector3.new(5.8 * s, 3.3 * s, 5.4 * s), lobeRot * CFrame.Angles(0, 0.6, math.rad(8)), b + 1, nil)
	end

	for c = 1, 4 do
		local anchor = branchAnchors[((c * 2 - 1) % #branchAnchors) + 1]
		local ca = c * 2.39996 + seed
		local offR = (1.1 + ((c * 0.7) % 1.0)) * s
		local offY = (if c % 2 == 0 then 1.15 else -0.25) * s
		local pos = anchor + Vector3.new(math.cos(ca) * offR, offY, math.sin(ca) * offR)
		local sz = Vector3.new((5.6 + (c % 3) * 0.8) * s, (3.2 + (c % 2) * 0.6) * s, (5.2 + ((c + 1) % 3) * 0.7) * s)
		local rot = CFrame.Angles(math.rad(((c * 17) % 18) - 9), math.rad((c * 47 + seed * 30) % 360), math.rad(((c * 13) % 16) - 8))
		addLeafCluster("OuterCluster_" .. tostring(c), pos, sz, rot, c + 2, anchor)
	end

	if isSakura then
		local emitterAnchor = makePart(model, "PetalEmitterAnchor", Vector3.new(height * 0.55, 0.4, height * 0.55), CFrame.new(p3 + Vector3.new(0, 1.5, 0)), SAKURA_PINKS[2], Enum.Material.SmoothPlastic, false, false, false)
		emitterAnchor.Transparency = 1
		local petals = Instance.new("ParticleEmitter")
		petals.Name = "SakuraPetals"
		petals.Texture = PARTICLE_SPARKLE_TEXTURE
		petals.Color = ColorSequence.new(SAKURA_PINKS[2], SAKURA_PINKS[3])
		petals.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.34),
			NumberSequenceKeypoint.new(0.5, 0.48),
			NumberSequenceKeypoint.new(1.0, 0.24),
		})
		petals.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.18),
			NumberSequenceKeypoint.new(0.85, 0.28),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		petals.Lifetime = NumberRange.new(4.5, 7.0)
		petals.Rate = 4
		petals.Speed = NumberRange.new(0.4, 1.2)
		petals.SpreadAngle = Vector2.new(35, 35)
		petals.Acceleration = Vector3.new(2.0, -1.65, 1.25)
		petals.RotSpeed = NumberRange.new(-60, 60)
		petals.Parent = emitterAnchor
	end
end

local function buildShrub(parent: Instance, name: string, pos: Vector3, scale: number, isFlowering: boolean, seed: number)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent

	makePart(model, "BushCore", Vector3.new(2.4 * scale, 1.7 * scale, 2.4 * scale), CFrame.new(pos + Vector3.new(0, 0.35 * scale, 0)) * CFrame.Angles(0, seed, 0), FOREST_GREENS[1], Enum.Material.LeafyGrass, false, true, false)

	for i = 1, 5 do
		local a = (i / 5) * math.pi * 2 + seed
		local off = Vector3.new(math.cos(a) * 0.9 * scale, (0.30 + (i % 2) * 0.22) * scale, math.sin(a) * 0.9 * scale)
		local sz = Vector3.new(2.1 * scale, 1.5 * scale, 2.0 * scale)
		local rot = CFrame.Angles(math.rad((i * 15) % 16 - 8), math.rad(i * 68), math.rad((i * 11) % 14 - 7))
		local tone = FOREST_GREENS[((i + math.floor(seed)) % 3) + 1]
		local mat = if i % 2 == 0 then Enum.Material.Grass else Enum.Material.LeafyGrass
		if i % 2 == 0 then
			makeWedge(model, "BushW_" .. tostring(i), sz, CFrame.new(pos + off) * rot, tone, mat, false, true, false)
		else
			makePart(model, "BushP_" .. tostring(i), sz, CFrame.new(pos + off) * rot, tone, mat, false, true, false)
		end
	end

	if isFlowering then
		for f = 1, 3 do
			local fa = f * 2.1 + seed
			makeWedge(model, "Blossom_" .. tostring(f), Vector3.new(0.60, 0.36, 0.60) * scale, CFrame.new(pos + Vector3.new(math.cos(fa) * 0.58 * scale, 0.82 * scale, math.sin(fa) * 0.58 * scale)) * CFrame.Angles(0, fa, 0), SAKURA_PINKS[2], Enum.Material.LeafyGrass, false, false, false)
		end
	end
end

local function buildSculptedRockCluster(parent: Instance, name: string, groundPos: Vector3, scale: number, yawDeg: number)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent

	local cf = CFrame.new(groundPos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	makeWedge(model, "MainRock", Vector3.new(4.8 * scale, 3.2 * scale, 4.2 * scale), cf * CFrame.new(0, 0.85 * scale, 0) * CFrame.Angles(math.rad(6), 0, math.rad(-5)), Color3.fromRGB(92, 96, 104), Enum.Material.Rock, true, true)
	makeWedge(model, "SideFacet", Vector3.new(3.4 * scale, 2.2 * scale, 3.0 * scale), cf * CFrame.new(-1.4 * scale, 0.55 * scale, 0.9 * scale) * CFrame.Angles(0, math.rad(65), math.rad(8)), Color3.fromRGB(108, 112, 118), Enum.Material.Slate, true, true)
	makePart(model, "MossCap", Vector3.new(2.8 * scale, 0.38 * scale, 2.2 * scale), cf * CFrame.new(-0.3 * scale, 1.55 * scale, 0.4 * scale) * CFrame.Angles(math.rad(-8), math.rad(18), 0), Color3.fromRGB(76, 120, 54), Enum.Material.LeafyGrass, false, true, false)
end

local function buildFoliage(foliageFolder: Folder)
	local treesModel = Instance.new("Model")
	treesModel.Name = "Trees"
	treesModel.Parent = foliageFolder

	-- Cerejeiras (Sakuras) ao redor do perímetro externo e Pradaria Leste
	local sakuraSpecs = {
		{ Pos = Vector3.new(-58, 0, 118), H = 21.0, R = 1.18 },
		{ Pos = Vector3.new(62, 0, 118), H = 22.0, R = 1.22 },
		{ Pos = Vector3.new(112, 0, 26), H = 20.5, R = 1.14 },
		{ Pos = Vector3.new(112, 0, -28), H = 21.5, R = 1.18 },
		{ Pos = Vector3.new(114, 0, -82), H = 19.5, R = 1.08 },
		{ Pos = Vector3.new(182, 0, -24), H = 22.0, R = 1.22 },
		{ Pos = Vector3.new(184, 0, 28), H = 20.5, R = 1.15 },
		{ Pos = Vector3.new(196, 0, 72), H = 22.5, R = 1.24 },
		{ Pos = Vector3.new(-116, 0, -56), H = 21.0, R = 1.16 },
		{ Pos = Vector3.new(-108, 0, 94), H = 20.0, R = 1.12 },
		{ Pos = Vector3.new(54, 0, -124), H = 21.5, R = 1.18 },
		{ Pos = Vector3.new(-54, 0, -124), H = 20.5, R = 1.14 },
		{ Pos = Vector3.new(0, 0, -138), H = 22.0, R = 1.20 },
	}
	for idx, sp in sakuraSpecs do
		local gy = sampleTerrainY(sp.Pos.X, sp.Pos.Z)
		buildDetailedTree(treesModel, "SakuraTree_" .. tostring(idx), Vector3.new(sp.Pos.X, gy, sp.Pos.Z), sp.H, sp.R, true, idx * 1.37)
	end

	-- Dupla cortina densa de floresta ao redor do vale (R = 164 e R = 204)
	for ring = 1, 2 do
		local count = if ring == 1 then 40 else 48
		local rBase = if ring == 1 then 164 else 204
		for idx = 1, count do
			local a = (idx / count) * math.pi * 2 + ring * 0.11
			local radius = rBase + math.noise(idx * 0.65, ring * 2.1) * 10.0
			local tx = math.cos(a) * radius + 12
			local tz = math.sin(a) * radius
			local rx = riverCenterX(tz)

			local clearRiver = math.abs(tx - rx) > riverHalfWidth(tz) + 9.0
			local clearWaterfall = not (math.abs(tx - 148) < 28 and tz < -120 and tz > -176)
			local clearToriiRoad = not (math.abs(tx) < 26 and tz > 105)
			local clearWatchtower = not (tx < -104 and tx > -162 and tz > -40 and tz < 82)
			local clearBridge = not (math.abs(tz) < 20 and tx > 112 and tx < 214)
			local clearEastMeadow = not (tx > 168 and tx < 212 and math.abs(tz) < 78)

			if clearRiver and clearWaterfall and clearToriiRoad and clearWatchtower and clearBridge and clearEastMeadow then
				local h = 21.0 + ((idx * 3 + ring * 5) % 9) * 1.45
				local r = 1.12 + ((idx + ring) % 3) * 0.16
				local gy = sampleTerrainY(tx, tz)
				buildDetailedTree(treesModel, string.format("ForestTree_R%d_%d", ring, idx), Vector3.new(tx, gy, tz), h, r, false, idx * 2.13 + ring * 9)
			end
		end
	end

	-- Arbustos baixos, rochas variadas e lanternas Tōrō fora do centro de combate
	local decorModel = Instance.new("Model")
	decorModel.Name = "ShrubsRocksAndLanterns"
	decorModel.Parent = foliageFolder

	local shrubSpots = {
		Vector3.new(-74, 0, -110),
		Vector3.new(-32, 0, -124),
		Vector3.new(32, 0, -124),
		Vector3.new(78, 0, -110),
		Vector3.new(108, 0, 58),
		Vector3.new(106, 0, -64),
		Vector3.new(-92, 0, 102),
		Vector3.new(-24, 0, 118),
		Vector3.new(24, 0, 118),
		Vector3.new(118, 0, 11.5),
		Vector3.new(118, 0, -11.5),
		Vector3.new(178, 0, 11.5),
		Vector3.new(178, 0, -11.5),
		Vector3.new(-120, 0, 12),
		Vector3.new(-120, 0, 34),
		Vector3.new(196, 0, -16),
		Vector3.new(196, 0, 16),
	}
	for idx, pos in shrubSpots do
		local gy = sampleTerrainY(pos.X, pos.Z)
		buildShrub(decorModel, "Shrub_" .. tostring(idx), Vector3.new(pos.X, gy, pos.Z), 1.0 + (idx % 3) * 0.25, idx % 3 == 0, idx * 1.7)
	end

	local rockSpots = {
		{ X = -104, Z = -96, S = 1.25, Yaw = 20 },
		{ X = 104, Z = -98, S = 1.35, Yaw = -32 },
		{ X = -98, Z = 86, S = 1.20, Yaw = 48 },
		{ X = 98, Z = 88, S = 1.30, Yaw = -15 },
		{ X = 186, Z = -58, S = 1.28, Yaw = 34 },
		{ X = 188, Z = 58, S = 1.32, Yaw = -44 },
		{ X = 114, Z = -52, S = 1.15, Yaw = 12 },
		{ X = 112, Z = 44, S = 1.18, Yaw = 68 },
	}
	for idx, r in rockSpots do
		local gy = sampleTerrainY(r.X, r.Z)
		buildSculptedRockCluster(decorModel, "ScenicRock_" .. tostring(idx), Vector3.new(r.X, gy, r.Z), r.S, r.Yaw)
	end

	local lanternSpots = {
		{ Pos = Vector3.new(120, 0, -9.5), Yaw = 0 },
		{ Pos = Vector3.new(120, 0, 9.5), Yaw = 0 },
		{ Pos = Vector3.new(176, 0, -9.5), Yaw = 180 },
		{ Pos = Vector3.new(176, 0, 9.5), Yaw = 180 },
		{ Pos = Vector3.new(-121, 0, 29), Yaw = 20 },
		{ Pos = Vector3.new(-22, 0, -112), Yaw = 0 },
		{ Pos = Vector3.new(22, 0, -112), Yaw = 0 },
	}
	for idx, l in lanternSpots do
		local gy = sampleTerrainY(l.Pos.X, l.Pos.Z)
		makeToroLantern(decorModel, "ToroLantern_" .. tostring(idx), Vector3.new(l.Pos.X, gy, l.Pos.Z), l.Yaw)
	end
end

-- =========================================================================
-- 4. ARQUITETURA DETALHADA (TORRE + ESCADA, TORII, PONTE VERMELHA, PAVILHÃO)
-- =========================================================================

local function buildWatchtowerAndStairs(archFolder: Folder)
	local model = Instance.new("Model")
	model.Name = "WatchtowerAndStairs"
	model.Parent = archFolder

	local woodDark = Color3.fromRGB(82, 52, 34)
	local woodMid = Color3.fromRGB(122, 82, 52)
	local woodPlank = Color3.fromRGB(144, 102, 68)
	local stoneCol = Color3.fromRGB(102, 106, 112)
	local roofCol = Color3.fromRGB(44, 52, 70)

	local cx, cz = -132, -14
	local deckY = 12.2
	local halfW, halfD = 8.4, 7.8

	makePart(model, "TowerPlinth", Vector3.new(20.5, 3.6, 19.5), CFrame.new(cx, -1.0, cz), stoneCol, Enum.Material.Cobblestone, true, true)

	local corners = {
		Vector3.new(cx - halfW, 0, cz - halfD),
		Vector3.new(cx + halfW, 0, cz - halfD),
		Vector3.new(cx - halfW, 0, cz + halfD),
		Vector3.new(cx + halfW, 0, cz + halfD),
	}
	for idx, cPos in corners do
		makePart(model, "PillarShoe_" .. tostring(idx), Vector3.new(2.3, 1.1, 2.3), CFrame.new(cPos.X, 1.2, cPos.Z), stoneCol, Enum.Material.Slate, true, true)
		makePart(model, "TowerPillar_" .. tostring(idx), Vector3.new(1.45, 23.0, 1.45), CFrame.new(cPos.X, 9.5, cPos.Z), woodDark, Enum.Material.Wood, true, true)
	end

	local bays = {
		{ corners[1], corners[2] },
		{ corners[3], corners[4] },
		{ corners[1], corners[3] },
		{ corners[2], corners[4] },
	}
	for bIdx, bay in bays do
		local a, b = bay[1], bay[2]
		makeBeamPart(model, "BraceA_" .. tostring(bIdx), a + Vector3.new(0, 1.6, 0), b + Vector3.new(0, 11.0, 0), 0.6, 0.6, woodMid, Enum.Material.Wood, false, true)
		makeBeamPart(model, "BraceB_" .. tostring(bIdx), b + Vector3.new(0, 1.6, 0), a + Vector3.new(0, 11.0, 0), 0.6, 0.6, woodMid, Enum.Material.Wood, false, true)
		makeBeamPart(model, "DeckGirder_" .. tostring(bIdx), a + Vector3.new(0, deckY - 0.6, 0), b + Vector3.new(0, deckY - 0.6, 0), 0.95, 1.1, woodDark, Enum.Material.Wood, true, true)
		makeBeamPart(model, "EaveBeam_" .. tostring(bIdx), a + Vector3.new(0, 20.6, 0), b + Vector3.new(0, 20.6, 0), 0.9, 1.0, woodDark, Enum.Material.Wood, false, true)
	end

	for j = -3, 3 do
		makePart(model, "DeckJoist_" .. tostring(j), Vector3.new(0.7, 0.85, halfD * 2), CFrame.new(cx + j * 2.5, deckY - 0.55, cz), woodDark, Enum.Material.Wood, true, true)
	end
	for p = 0, 13 do
		local pz = cz - halfD + 0.65 + p * 1.14
		makePart(model, "DeckPlank_" .. tostring(p), Vector3.new(halfW * 2 + 1.2, 0.44, 0.98), CFrame.new(cx, deckY, pz), woodPlank, Enum.Material.WoodPlanks, true, true)
	end

	-- Guarda-corpo firme contornando a plataforma e conectando sem vão ao topo da escada
	local railHeight = 3.2
	local function makeRailingSpan(spanName: string, pStart: Vector3, pEnd: Vector3, balusters: number)
		makeBeamPart(model, spanName .. "_Top", pStart + Vector3.new(0, railHeight, 0), pEnd + Vector3.new(0, railHeight, 0), 0.5, 0.44, woodMid, Enum.Material.Wood, true, true)
		makeBeamPart(model, spanName .. "_Curb", pStart + Vector3.new(0, 0.45, 0), pEnd + Vector3.new(0, 0.45, 0), 0.44, 0.38, woodDark, Enum.Material.Wood, true, true)
		for i = 0, balusters do
			local t = i / balusters
			local pos = pStart:Lerp(pEnd, t)
			makePart(model, spanName .. "_Bal_" .. tostring(i), Vector3.new(0.3, railHeight - 0.3, 0.3), CFrame.new(pos + Vector3.new(0, railHeight * 0.5, 0)), woodMid, Enum.Material.Wood, false, true)
		end
	end

	local deckTop = Vector3.new(0, deckY + 0.2, 0)
	makeRailingSpan("Rail_North", corners[1] + deckTop, corners[2] + deckTop, 9)
	makeRailingSpan("Rail_West", corners[1] + deckTop, corners[3] + deckTop, 9)
	makeRailingSpan("Rail_East", corners[2] + deckTop, corners[4] + deckTop, 9)
	makeRailingSpan("Rail_SouthW", corners[3] + deckTop, Vector3.new(cx - 3.3, deckY + 0.2, cz + halfD), 3)
	makeRailingSpan("Rail_SouthE", Vector3.new(cx + 3.3, deckY + 0.2, cz + halfD), corners[4] + deckTop, 3)

	-- Telhado japonês inclinado estilo Kirizuma (2 águas limpas + frontões fechados + beirais em WedgePart + caibros)
	local roofBaseY = 20.8
	local ridgeLen = halfD * 2 + 6.4 -- 22.0
	local slopeRun = halfW + 3.6 -- 12.0
	local roofH = 6.6

	makeWedge(model, "RoofSlope_W", Vector3.new(ridgeLen, roofH, slopeRun), CFrame.new(cx - slopeRun * 0.5, roofBaseY + roofH * 0.5, cz) * CFrame.Angles(0, math.rad(90), 0), roofCol, Enum.Material.Slate, true, true)
	makeWedge(model, "RoofSlope_E", Vector3.new(ridgeLen, roofH, slopeRun), CFrame.new(cx + slopeRun * 0.5, roofBaseY + roofH * 0.5, cz) * CFrame.Angles(0, math.rad(-90), 0), roofCol, Enum.Material.Slate, true, true)

	-- Beirais curvados externos em WedgePart + caibros visíveis apoiados nas vigas do telhado
	makeWedge(model, "RoofEave_W", Vector3.new(ridgeLen + 1.4, 1.35, 3.6), CFrame.new(cx - slopeRun - 1.35, roofBaseY - 0.15, cz) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(14), 0, 0), roofCol, Enum.Material.Slate, false, true)
	makeWedge(model, "RoofEave_E", Vector3.new(ridgeLen + 1.4, 1.35, 3.6), CFrame.new(cx + slopeRun + 1.35, roofBaseY - 0.15, cz) * CFrame.Angles(0, math.rad(-90), 0) * CFrame.Angles(math.rad(14), 0, 0), roofCol, Enum.Material.Slate, false, true)

	for r = -3, 3 do
		local rz = cz + r * 2.9
		makePart(model, "Rafter_W_" .. tostring(r), Vector3.new(4.4, 0.42, 0.36), CFrame.new(cx - halfW - 1.9, roofBaseY - 0.45, rz) * CFrame.Angles(0, 0, math.rad(18)), woodDark, Enum.Material.Wood, false, true)
		makePart(model, "Rafter_E_" .. tostring(r), Vector3.new(4.4, 0.42, 0.36), CFrame.new(cx + halfW + 1.9, roofBaseY - 0.45, rz) * CFrame.Angles(0, 0, math.rad(-18)), woodDark, Enum.Material.Wood, false, true)
	end

	-- Fechamento triangular completo dos frontões Norte/Sul sob o telhado + viga de cumeeira
	for _, endSign in { -1, 1 } do
		local endZ = cz + endSign * (halfD - 0.2)
		local tag = if endSign < 0 then "N" else "S"
		makePart(model, "GableBase_" .. tag, Vector3.new(halfW * 2, 1.65, 0.75), CFrame.new(cx, roofBaseY + 0.825, endZ), woodMid, Enum.Material.WoodPlanks, true, true)
		makeWedge(model, "GableInfill_W_" .. tag, Vector3.new(0.75, 4.4, halfW), CFrame.new(cx - halfW * 0.5, roofBaseY + 1.65 + 2.2, endZ) * CFrame.Angles(0, math.rad(90), 0), woodMid, Enum.Material.WoodPlanks, true, true)
		makeWedge(model, "GableInfill_E_" .. tag, Vector3.new(0.75, 4.4, halfW), CFrame.new(cx + halfW * 0.5, roofBaseY + 1.65 + 2.2, endZ) * CFrame.Angles(0, math.rad(-90), 0), woodMid, Enum.Material.WoodPlanks, true, true)
		makeWedge(model, "Onigawara_" .. tag, Vector3.new(1.5, 1.4, 1.4), CFrame.new(cx, roofBaseY + roofH + 0.7, cz + endSign * (ridgeLen * 0.5 + 0.4)) * CFrame.Angles(0, if endSign < 0 then 0 else math.rad(180), 0), Color3.fromRGB(34, 40, 54), Enum.Material.Slate, false, true)
	end
	makePart(model, "RidgeBeam", Vector3.new(1.3, 1.15, ridgeLen + 1.2), CFrame.new(cx, roofBaseY + roofH + 0.25, cz), woodDark, Enum.Material.Wood, true, true)
	makePart(model, "RidgeTileCap", Vector3.new(1.6, 0.55, ridgeLen + 1.4), CFrame.new(cx, roofBaseY + roofH + 0.85, cz), Color3.fromRGB(34, 40, 54), Enum.Material.Slate, false, true)

	-- Escada contínua com 3 longarinas inclinadas (L, Centro, R), pilares médios no solo, degraus apoiados e corrimãos
	local stairBotZ = cz + halfD + 22.0
	local stairTopZ = cz + halfD
	makePart(model, "StairLandingStone", Vector3.new(9.2, 2.2, 4.8), CFrame.new(cx, -1.0, stairBotZ + 1.2), stoneCol, Enum.Material.Cobblestone, true, true)

	local midZ = (stairBotZ + stairTopZ) * 0.5
	local midY = deckY * 0.5
	makePart(model, "StairMidPost_L", Vector3.new(1.05, midY + 3.0, 1.05), CFrame.new(cx - 3.3, (midY - 3.0) * 0.5, midZ), woodDark, Enum.Material.Wood, true, true)
	makePart(model, "StairMidPost_R", Vector3.new(1.05, midY + 3.0, 1.05), CFrame.new(cx + 3.3, (midY - 3.0) * 0.5, midZ), woodDark, Enum.Material.Wood, true, true)
	makePart(model, "StairMidCrossBeam", Vector3.new(7.8, 0.9, 1.0), CFrame.new(cx, midY - 0.65, midZ), woodDark, Enum.Material.Wood, true, true)
	makeBeamPart(model, "StairMidKnee_L", Vector3.new(cx - 3.3, 1.2, midZ), Vector3.new(cx - 3.3, midY + 1.2, midZ - 3.2), 0.55, 0.55, woodMid, Enum.Material.Wood, false, true)
	makeBeamPart(model, "StairMidKnee_R", Vector3.new(cx + 3.3, 1.2, midZ), Vector3.new(cx + 3.3, midY + 1.2, midZ - 3.2), 0.55, 0.55, woodMid, Enum.Material.Wood, false, true)

	-- Longarina central sob o centro de todos os degraus + duas longarinas laterais estruturais
	makeBeamPart(model, "StairStringer_C", Vector3.new(cx, -0.35, stairBotZ), Vector3.new(cx, deckY - 0.55, stairTopZ), 0.7, 1.1, woodDark, Enum.Material.Wood, true, true)
	for _, sOff in { -3.3, 3.3 } do
		local tag = if sOff < 0 then "L" else "R"
		local botPt = Vector3.new(cx + sOff, -0.15, stairBotZ)
		local topPt = Vector3.new(cx + sOff, deckY - 0.2, stairTopZ)
		makeBeamPart(model, "StairStringer_" .. tag, botPt, topPt, 0.72, 1.38, woodDark, Enum.Material.Wood, true, true)

		local railBot = Vector3.new(cx + sOff, 3.4, stairBotZ)
		local railTop = Vector3.new(cx + sOff, deckY + 3.4, stairTopZ)
		makePart(model, "StairBotNewel_" .. tag, Vector3.new(0.7, 4.8, 0.7), CFrame.new(cx + sOff, 1.4, stairBotZ + 0.1), woodDark, Enum.Material.Wood, true, true)
		makePart(model, "StairTopNewel_" .. tag, Vector3.new(0.7, 4.0, 0.7), CFrame.new(cx + sOff, deckY + 1.8, stairTopZ), woodDark, Enum.Material.Wood, true, true)
		makeBeamPart(model, "StairHandrail_" .. tag, railBot, railTop, 0.45, 0.38, woodMid, Enum.Material.Wood, true, true)

		for b = 1, 8 do
			local t = b / 9
			local bx = cx + sOff
			local by = t * deckY
			local bz = stairBotZ + (stairTopZ - stairBotZ) * t
			makePart(model, string.format("StairBal_%s_%d", tag, b), Vector3.new(0.26, 3.3, 0.26), CFrame.new(bx, by + 1.65, bz), woodMid, Enum.Material.Wood, false, true)
		end
	end

	local treadCount = 21
	for i = 1, treadCount do
		local t = (i - 0.3) / treadCount
		local ty = t * deckY
		local tz = stairBotZ + (stairTopZ - stairBotZ) * t
		makePart(model, "StairTread_" .. tostring(i), Vector3.new(6.2, 0.48, 1.52), CFrame.new(cx, ty + 0.22, tz), woodPlank, Enum.Material.WoodPlanks, true, true)
	end
end

local function buildToriiGate(archFolder: Folder)
	local model = Instance.new("Model")
	model.Name = "KonohaToriiGate"
	model.Parent = archFolder

	local vermilion = Color3.fromRGB(186, 42, 34)
	local darkTimber = Color3.fromRGB(48, 38, 36)
	local granite = Color3.fromRGB(64, 68, 76)
	local basalt = Color3.fromRGB(48, 52, 60)
	local goldTrim = Color3.fromRGB(224, 178, 72)

	local gz = 120
	for _, side in { -1, 1 } do
		local px = side * 12.0
		local tag = if side < 0 then "W" else "E"
		makePart(model, "BasePlinth_" .. tag, Vector3.new(5.2, 2.8, 5.2), CFrame.new(px, -1.0, gz), granite, Enum.Material.Slate, true, true)
		makePart(model, "BaseShoe_" .. tag, Vector3.new(4.1, 1.9, 4.1), CFrame.new(px, 1.35, gz), basalt, Enum.Material.Basalt, true, true)
		makeCylinder(model, "Column_" .. tag, 2.95, 22.8, CFrame.new(px, 12.2, gz) * CFrame.Angles(0, 0, math.rad(side * 2.2)), vermilion, Enum.Material.Wood, true, true)
		makePart(model, "Kusabi_" .. tag .. "L", Vector3.new(0.55, 1.7, 2.8), CFrame.new(px + side * 1.65, 17.5, gz), darkTimber, Enum.Material.Wood, false, true)
		makePart(model, "Kusabi_" .. tag .. "U", Vector3.new(0.55, 1.5, 2.8), CFrame.new(px + side * 1.35, 22.1, gz), darkTimber, Enum.Material.Wood, false, true)
	end

	makePart(model, "NukiBeam", Vector3.new(33.5, 1.55, 1.65), CFrame.new(0, 17.5, gz), vermilion, Enum.Material.Wood, true, true)
	makePart(model, "ShimakiBeam", Vector3.new(34.5, 1.45, 2.45), CFrame.new(0, 22.5, gz), vermilion, Enum.Material.Wood, true, true)
	makePart(model, "KasagiCenter", Vector3.new(31.0, 1.7, 3.4), CFrame.new(0, 23.9, gz), darkTimber, Enum.Material.Wood, true, true)

	-- Pontas superiores curvadas para cima (sori) com WedgeParts angulados e invertidos para perfil côncavo real
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "W" else "E"
		local tipRot = CFrame.Angles(0, if side < 0 then math.rad(90) else math.rad(-90), 0)
		makeWedge(model, "KasagiInnerArc_" .. tag, Vector3.new(3.45, 1.75, 4.4), CFrame.new(side * 17.4, 24.3, gz) * tipRot * CFrame.Angles(math.rad(10), 0, 0) * CFrame.Angles(0, 0, math.rad(180)), darkTimber, Enum.Material.Wood, true, true)
		makeWedge(model, "KasagiUpturn_" .. tag, Vector3.new(3.45, 2.1, 4.6), CFrame.new(side * 21.1, 25.35, gz) * tipRot * CFrame.Angles(math.rad(20), 0, 0) * CFrame.Angles(0, 0, math.rad(180)), darkTimber, Enum.Material.Wood, true, true)
		makeWedge(model, "ShimakiTip_" .. tag, Vector3.new(2.45, 1.4, 4.8), CFrame.new(side * 19.2, 23.25, gz) * tipRot * CFrame.Angles(math.rad(14), 0, 0) * CFrame.Angles(0, 0, math.rad(180)), vermilion, Enum.Material.Wood, false, true)
	end

	makePart(model, "Gakuzuka", Vector3.new(1.75, 3.8, 1.9), CFrame.new(0, 20.1, gz), darkTimber, Enum.Material.Wood, true, true)
	makePart(model, "KonohaPlaqueFrame", Vector3.new(4.8, 5.5, 0.8), CFrame.new(0, 20.2, gz - 1.05), goldTrim, Enum.Material.Metal, false, true)
	local plaqueFace = makePart(model, "KonohaPlaquePlate", Vector3.new(4.0, 4.7, 0.35), CFrame.new(0, 20.2, gz - 1.32), Color3.fromRGB(30, 34, 42), Enum.Material.SmoothPlastic, false, false, false)

	local gui = Instance.new("SurfaceGui")
	gui.Name = "CrestGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 36
	gui.Parent = plaqueFace
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "木ノ葉\n#3"
	label.TextColor3 = goldTrim
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = gui

	-- Duas lanternas Tōrō laterais flanqueando o portal Torii (destrutíveis via DestructionService)
	makeToroLantern(model, "ToriiLantern_W", Vector3.new(-17.4, sampleTerrainY(-17.4, gz + 4.5), gz + 4.5), 180)
	makeToroLantern(model, "ToriiLantern_E", Vector3.new(17.4, sampleTerrainY(17.4, gz + 4.5), gz + 4.5), 180)
end

local function buildRedArchedBridge(archFolder: Folder)
	local model = Instance.new("Model")
	model.Name = "RedArchedBridge"
	model.Parent = archFolder

	local vermilion = Color3.fromRGB(194, 46, 36)
	local railTrim = Color3.fromRGB(142, 34, 28)
	local deckWood = Color3.fromRGB(136, 94, 62)
	local girderDark = Color3.fromRGB(78, 50, 34)
	local stoneCol = Color3.fromRGB(98, 102, 108)
	local goldCol = Color3.fromRGB(232, 186, 74)

	local bridgeHalfWidth = 6.2
	local xStart, xEnd = 123.0, 173.0

	-- Cabeceiras em pedra enterradas + rampas suaves para subida contínua no arco
	makePart(model, "WestAbutment", Vector3.new(6.8, 3.6, bridgeHalfWidth * 2 + 2.8), CFrame.new(121.2, -1.35, 0), stoneCol, Enum.Material.Cobblestone, true, true)
	makePart(model, "EastAbutment", Vector3.new(6.8, 3.6, bridgeHalfWidth * 2 + 2.8), CFrame.new(174.8, -1.35, 0), stoneCol, Enum.Material.Cobblestone, true, true)
	makeWedge(model, "WestApproachRamp", Vector3.new(bridgeHalfWidth * 2 + 1.2, 0.55, 3.4), CFrame.new(116.4, 0.20, 0) * CFrame.Angles(0, math.rad(90), 0), stoneCol, Enum.Material.Cobblestone, true, false)
	makeWedge(model, "EastApproachRamp", Vector3.new(bridgeHalfWidth * 2 + 1.2, 0.55, 3.4), CFrame.new(179.6, 0.20, 0) * CFrame.Angles(0, math.rad(-90), 0), stoneCol, Enum.Material.Cobblestone, true, false)

	-- Pilares estruturais fincados no leito rochoso do rio (até Y = -10)
	for pIdx, px in { 132, 142, 154, 164 } do
		local py = bridgeDeckY(px)
		for _, sz in { -bridgeHalfWidth + 0.65, bridgeHalfWidth - 0.65 } do
			local pHeight = py + 10.0
			makePart(model, string.format("RiverPier_%d_%d", pIdx, if sz < 0 then 1 else 2), Vector3.new(1.35, pHeight, 1.35), CFrame.new(px, py - 0.45 - pHeight * 0.5, sz), girderDark, Enum.Material.Wood, true, true)
		end
		makeBeamPart(model, "PierCrossTie_" .. tostring(pIdx), Vector3.new(px, py - 2.6, -bridgeHalfWidth), Vector3.new(px, py - 2.6, bridgeHalfWidth), 0.85, 0.85, girderDark, Enum.Material.Wood, true, true)
	end

	local segs = 34
	for i = 0, segs do
		local t = i / segs
		local px = xStart + (xEnd - xStart) * t
		local py = bridgeDeckY(px)
		local pPrev = bridgeDeckY(math.max(xStart, px - 0.5))
		local pNext = bridgeDeckY(math.min(xEnd, px + 0.5))
		local slope = math.atan2(pNext - pPrev, 1.0)
		local plankShade = if i % 3 == 0 then deckWood else Color3.fromRGB(128, 86, 56)
		makePart(model, "ArchPlank_" .. tostring(i), Vector3.new(1.28, 0.44, bridgeHalfWidth * 2), CFrame.new(px, py, 0) * CFrame.Angles(0, 0, slope), plankShade, Enum.Material.WoodPlanks, true, true)

		if i < segs then
			local nx = xStart + (xEnd - xStart) * ((i + 1) / segs)
			local ny = bridgeDeckY(nx)
			for _, zOff in { -5.1, 0, 5.1 } do
				makeBeamPart(model, string.format("ArchBeam_%d_%d", i, math.floor(zOff)), Vector3.new(px, py - 0.6, zOff), Vector3.new(nx, ny - 0.6, zOff), 0.84, 0.96, girderDark, Enum.Material.Wood, true, true)
			end
			for _, sideZ in { -bridgeHalfWidth + 0.35, bridgeHalfWidth - 0.35 } do
				local sideTag = if sideZ < 0 then "N" else "S"
				makeBeamPart(model, string.format("RedRailCurb_%s_%d", sideTag, i), Vector3.new(px, py + 0.25, sideZ), Vector3.new(nx, ny + 0.25, sideZ), 0.44, 0.38, railTrim, Enum.Material.Wood, true, true)
				makeBeamPart(model, string.format("RedRailTop_%s_%d", sideTag, i), Vector3.new(px, py + 3.2, sideZ), Vector3.new(nx, ny + 3.2, sideZ), 0.48, 0.44, vermilion, Enum.Material.Wood, true, true)
				makeBeamPart(model, string.format("RedRailMid_%s_%d", sideTag, i), Vector3.new(px, py + 1.65, sideZ), Vector3.new(nx, ny + 1.65, sideZ), 0.34, 0.3, railTrim, Enum.Material.Wood, false, true)
				makePart(model, string.format("BridgeBal_%s_%d", sideTag, i), Vector3.new(0.26, 3.0, 0.26), CFrame.new(px, py + 1.65, sideZ), vermilion, Enum.Material.Wood, false, true)
			end
		end
	end

	-- Mourões com ponteiras metálicas douradas (Giboshi)
	for nIdx, nx in { 123.8, 139.8, 156.2, 172.2 } do
		local ny = bridgeDeckY(nx)
		for _, sideZ in { -bridgeHalfWidth + 0.35, bridgeHalfWidth - 0.35 } do
			makePart(model, "BridgeNewel_" .. tostring(nIdx), Vector3.new(0.72, 4.1, 0.72), CFrame.new(nx, ny + 2.0, sideZ), vermilion, Enum.Material.Wood, true, true)
			makeCylinder(model, "GiboshiBase", 0.84, 0.28, CFrame.new(nx, ny + 4.15, sideZ), goldCol, Enum.Material.Metal, false, true, false)
			makePart(model, "GiboshiBody", Vector3.new(0.60, 0.60, 0.60), CFrame.new(nx, ny + 4.55, sideZ) * CFrame.Angles(0, math.rad(45), 0), goldCol, Enum.Material.Metal, false, true, false)
			makeWedge(model, "GiboshiTip", Vector3.new(0.46, 0.58, 0.46), CFrame.new(nx, ny + 5.10, sideZ) * CFrame.Angles(0, math.rad(45), 0), goldCol, Enum.Material.Metal, false, true, false)
		end
	end
end

local function buildPavilionAndBoard(archFolder: Folder)
	local model = Instance.new("Model")
	model.Name = "PavilionAndNoticeBoard"
	model.Parent = archFolder

	local woodDark = Color3.fromRGB(84, 54, 36)
	local woodLight = Color3.fromRGB(138, 96, 62)
	local stone = Color3.fromRGB(108, 110, 116)
	local roofCol = Color3.fromRGB(48, 56, 74)

	local px, pz = 46, 108
	local pHalfW, pHalfD = 5.2, 4.6
	makePart(model, "PavilionPlinth", Vector3.new(13.5, 1.8, 12.5), CFrame.new(px, -0.5, pz), stone, Enum.Material.Cobblestone, true, true)
	local pCorners = {
		Vector3.new(px - pHalfW, 0, pz - pHalfD),
		Vector3.new(px + pHalfW, 0, pz - pHalfD),
		Vector3.new(px - pHalfW, 0, pz + pHalfD),
		Vector3.new(px + pHalfW, 0, pz + pHalfD),
	}
	for _, c in pCorners do
		makePart(model, "PavPost", Vector3.new(1.0, 11.4, 1.0), CFrame.new(c.X, 4.3, c.Z), woodDark, Enum.Material.Wood, true, true)
	end
	for _, bay in {
		{ pCorners[1], pCorners[2] },
		{ pCorners[3], pCorners[4] },
		{ pCorners[1], pCorners[3] },
		{ pCorners[2], pCorners[4] },
	} do
		makeBeamPart(model, "PavEaveBeam", bay[1] + Vector3.new(0, 9.8, 0), bay[2] + Vector3.new(0, 9.8, 0), 0.72, 0.78, woodDark, Enum.Material.Wood, false, true)
	end
	makePart(model, "PavBench", Vector3.new(8.0, 0.5, 2.5), CFrame.new(px, 1.9, pz - 1.3), woodLight, Enum.Material.WoodPlanks, true, true)
	makePart(model, "PavBenchLegL", Vector3.new(0.6, 1.9, 2.1), CFrame.new(px - 3.0, 0.9, pz - 1.3), woodDark, Enum.Material.Wood, true, true)
	makePart(model, "PavBenchLegR", Vector3.new(0.6, 1.9, 2.1), CFrame.new(px + 3.0, 0.9, pz - 1.3), woodDark, Enum.Material.Wood, true, true)

	-- Telhado de duas águas limpo no pavilhão (cumeeira alta em Z = pz, beirais baixos ao Norte/Sul)
	local pavRoofH, pavRun = 3.8, 7.6
	makeWedge(model, "PavRoof_N", Vector3.new(15.6, pavRoofH, pavRun), CFrame.new(px, 10.0 + pavRoofH * 0.5, pz - pavRun * 0.5), roofCol, Enum.Material.Slate, true, true)
	makeWedge(model, "PavRoof_S", Vector3.new(15.6, pavRoofH, pavRun), CFrame.new(px, 10.0 + pavRoofH * 0.5, pz + pavRun * 0.5) * CFrame.Angles(0, math.rad(180), 0), roofCol, Enum.Material.Slate, true, true)
	for _, xSide in { -1, 1 } do
		local gx = px + xSide * (pHalfW - 0.15)
		local gTag = if xSide < 0 then "W" else "E"
		makePart(model, "PavGableBase_" .. gTag, Vector3.new(0.65, 1.35, pHalfD * 2), CFrame.new(gx, 10.675, pz), woodLight, Enum.Material.WoodPlanks, false, true)
		makeWedge(model, "PavGable_N_" .. gTag, Vector3.new(0.65, 2.1, pHalfD), CFrame.new(gx, 11.35 + 1.05, pz - pHalfD * 0.5), woodLight, Enum.Material.WoodPlanks, false, true)
		makeWedge(model, "PavGable_S_" .. gTag, Vector3.new(0.65, 2.1, pHalfD), CFrame.new(gx, 11.35 + 1.05, pz + pHalfD * 0.5) * CFrame.Angles(0, math.rad(180), 0), woodLight, Enum.Material.WoodPlanks, false, true)
	end
	makePart(model, "PavRidgeBeam", Vector3.new(15.8, 0.7, 0.9), CFrame.new(px, 10.0 + pavRoofH + 0.15, pz), woodDark, Enum.Material.Wood, false, true)

	local nx, nz = -42, 108
	local nCF = CFrame.new(nx, 0, nz) * CFrame.Angles(0, math.rad(16), 0)
	makePart(model, "BoardPostL", Vector3.new(0.8, 10.8, 0.8), nCF * CFrame.new(-4.8, 3.8, 0), woodDark, Enum.Material.Wood, true, true)
	makePart(model, "BoardPostR", Vector3.new(0.8, 10.8, 0.8), nCF * CFrame.new(4.8, 3.8, 0), woodDark, Enum.Material.Wood, true, true)
	makePart(model, "BoardFootL", Vector3.new(1.45, 1.4, 1.45), nCF * CFrame.new(-4.8, -0.35, 0), stone, Enum.Material.Slate, true, true)
	makePart(model, "BoardFootR", Vector3.new(1.45, 1.4, 1.45), nCF * CFrame.new(4.8, -0.35, 0), stone, Enum.Material.Slate, true, true)
	makePart(model, "BoardTopBeam", Vector3.new(10.6, 0.7, 0.95), nCF * CFrame.new(0, 8.2, 0), woodDark, Enum.Material.Wood, false, true)
	local board = makePart(model, "MissionBoard", Vector3.new(8.8, 5.5, 0.7), nCF * CFrame.new(0, 5.1, 0), woodLight, Enum.Material.WoodPlanks, true, true)
	makeWedge(model, "BoardRoofF", Vector3.new(11.4, 1.55, 2.3), nCF * CFrame.new(0, 9.1, -1.1), roofCol, Enum.Material.Slate, false, true)
	makeWedge(model, "BoardRoofB", Vector3.new(11.4, 1.55, 2.3), nCF * CFrame.new(0, 9.1, 1.1) * CFrame.Angles(0, math.rad(180), 0), roofCol, Enum.Material.Slate, false, true)

	local bGui = Instance.new("SurfaceGui")
	bGui.Name = "NoticesGui"
	bGui.Face = Enum.NormalId.Front
	bGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	bGui.PixelsPerStud = 32
	bGui.Parent = board
	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.fromScale(0.92, 0.88)
	txt.Position = UDim2.fromScale(0.04, 0.06)
	txt.BackgroundColor3 = Color3.fromRGB(238, 224, 190)
	txt.BorderSizePixel = 0
	txt.Text = "TRAINING GROUNDS #3\nTEST YOUR COMBAT SKILLS\nDESTRUCTIBLE TARGETS, LANTERNS & PILLARS"
	txt.TextColor3 = Color3.fromRGB(48, 36, 28)
	txt.Font = Enum.Font.GothamBold
	txt.TextScaled = true
	txt.Parent = bGui
end

-- =========================================================================
-- 4B. PROPS DE TREINO, DESTRUTÍVEIS (CAIXAS, LANTERNAS, PILARES) E LIMITE OVAL
-- =========================================================================

local function buildTrainingPropsAndBounds(propsFolder: Folder)
	local postsModel = Instance.new("Model")
	postsModel.Name = "ClassicTrainingPosts"
	postsModel.Parent = propsFolder

	-- 1. Três troncos clássicos de madeira fincados no chão com cordas e anéis de corte no topo
	for idx, px in { -10, 0, 10 } do
		local height = if idx == 2 then 10.8 else 9.8
		local pos = Vector3.new(px, height * 0.5 - 1.6, -114)
		makeCylinder(postsModel, "Post_" .. tostring(idx), 2.8, height, CFrame.new(pos), Color3.fromRGB(118, 78, 48), Enum.Material.Wood, true, true)
		makeCylinder(postsModel, "GrowthRingOuter_" .. tostring(idx), 2.4, 0.16, CFrame.new(px, height - 1.54, -114), Color3.fromRGB(194, 152, 102), Enum.Material.Wood, false, false, false)
		makeCylinder(postsModel, "GrowthRingInner_" .. tostring(idx), 1.3, 0.18, CFrame.new(px, height - 1.50, -114), Color3.fromRGB(148, 106, 66), Enum.Material.Wood, false, false, false)
		for c = 1, 3 do
			makeCylinder(postsModel, string.format("Rope_%d_%d", idx, c), 3.0, 0.28, CFrame.new(px, 3.6 + c * 0.34, -114), Color3.fromRGB(186, 158, 108), Enum.Material.Fabric, false, true, false)
		end
		makePart(postsModel, "SlashGouge_" .. tostring(idx), Vector3.new(0.24, 2.2, 0.32), CFrame.new(px + 0.65, 5.6, -112.9) * CFrame.Angles(0, 0, math.rad(16)), Color3.fromRGB(58, 38, 24), Enum.Material.Wood, false, false, false)

		local kCF = CFrame.new(px - 0.78, 6.2, -112.5) * CFrame.Angles(math.rad(-22), math.rad(14), math.rad(-18))
		makeWedge(postsModel, "KunaiBlade_" .. tostring(idx), Vector3.new(0.16, 0.50, 1.35), kCF, Color3.fromRGB(168, 176, 188), Enum.Material.Metal, false, true, false)
		makeCylinderBeam(postsModel, "KunaiGrip_" .. tostring(idx), (kCF * CFrame.new(0, 0, 0.62)).Position, (kCF * CFrame.new(0, 0, 1.58)).Position, 0.18, Color3.fromRGB(40, 42, 46), Enum.Material.Fabric, false, false, false)
		makeCylinder(postsModel, "KunaiPommel_" .. tostring(idx), 0.34, 0.12, kCF * CFrame.new(0, 0, 1.72), Color3.fromRGB(168, 176, 188), Enum.Material.Metal, false, false, false)
	end

	-- 2. Esteiras de palha alinhadas sob os 6 Training Dummies do init.server.luau
	local matsModel = Instance.new("Model")
	matsModel.Name = "DummyFloorMats"
	matsModel.Parent = propsFolder
	for idx, dPos in {
		Vector3.new(0, 0.03, -18),
		Vector3.new(18, 0.03, -18),
		Vector3.new(-18, 0.03, -18),
		Vector3.new(-28, 0.03, 18),
		Vector3.new(-42, 0.03, -34),
		Vector3.new(42, 0.03, -34),
	} do
		makeCylinder(matsModel, "DummyMat_" .. tostring(idx), 6.2, 0.08, CFrame.new(dPos), Color3.fromRGB(178, 152, 98), Enum.Material.Fabric, false, false, false)
	end

	-- 3. Alvos de shuriken apoiados em cavaletes com tripé completo tocando o solo
	local targetsModel = Instance.new("Model")
	targetsModel.Name = "ShurikenTargets"
	targetsModel.Parent = propsFolder

	local woodFrame = Color3.fromRGB(112, 74, 46)
	for idx, tz in { 40, 56, 72 } do
		local tPos = Vector3.new(-112, 0, tz)
		local cf = CFrame.new(tPos) * CFrame.Angles(0, math.rad(-90), 0)

		makeBeamPart(targetsModel, "EaselLegL_" .. tostring(idx), (cf * CFrame.new(-1.65, -1.4, -0.6)).Position, (cf * CFrame.new(-1.05, 7.6, 0.4)).Position, 0.44, 0.44, woodFrame, Enum.Material.Wood, true, true)
		makeBeamPart(targetsModel, "EaselLegR_" .. tostring(idx), (cf * CFrame.new(1.65, -1.4, -0.6)).Position, (cf * CFrame.new(1.05, 7.6, 0.4)).Position, 0.44, 0.44, woodFrame, Enum.Material.Wood, true, true)
		makeBeamPart(targetsModel, "EaselRearStrut_" .. tostring(idx), (cf * CFrame.new(0, -1.4, 2.95)).Position, (cf * CFrame.new(0, 7.3, 0.45)).Position, 0.46, 0.46, woodFrame, Enum.Material.Wood, true, true)
		makePart(targetsModel, "EaselApexTie_" .. tostring(idx), Vector3.new(2.5, 0.46, 0.56), cf * CFrame.new(0, 7.35, 0.42), woodFrame, Enum.Material.Wood, true, true)
		makeBeamPart(targetsModel, "EaselRearTie_" .. tostring(idx), (cf * CFrame.new(0, 2.6, 0.05)).Position, (cf * CFrame.new(0, 2.6, 1.95)).Position, 0.36, 0.36, woodFrame, Enum.Material.Wood, false, true)
		makePart(targetsModel, "EaselLedge_" .. tostring(idx), Vector3.new(4.4, 0.44, 0.72), cf * CFrame.new(0, 2.7, -0.2), woodFrame, Enum.Material.Wood, true, true)

		local board = makeDestructiblePart(targetsModel, "ShurikenTarget_" .. tostring(idx), Vector3.new(4.5, 4.5, 0.7), cf * CFrame.new(0, 5.05, -0.15) * CFrame.Angles(math.rad(-8), 0, 0), Color3.fromRGB(224, 186, 134), Enum.Material.WoodPlanks, 1.6, 8)
		local tGui = Instance.new("SurfaceGui")
		tGui.Name = "BullseyeGui"
		tGui.Face = Enum.NormalId.Front
		tGui.Parent = board

		for rIdx, spec in {
			{ Scale = 0.88, Col = Color3.fromRGB(240, 236, 228) },
			{ Scale = 0.62, Col = Color3.fromRGB(198, 46, 38) },
			{ Scale = 0.36, Col = Color3.fromRGB(240, 236, 228) },
			{ Scale = 0.16, Col = Color3.fromRGB(198, 46, 38) },
		} do
			local ring = Instance.new("Frame")
			ring.Name = "Ring_" .. tostring(rIdx)
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = UDim2.fromScale(0.5, 0.5)
			ring.Size = UDim2.fromScale(spec.Scale, spec.Scale)
			ring.BackgroundColor3 = spec.Col
			ring.BorderSizePixel = 0
			ring.Parent = tGui
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = ring
		end
	end

	-- 4. Caixas de madeira, rochas e pilares externos destrutíveis (CollectionService tag Constants.Destruction.Tag)
	local destModel = Instance.new("Model")
	destModel.Name = "DestructibleProps"
	destModel.Parent = propsFolder

	for idx, c in {
		{ X = -74, Z = 84, Size = Vector3.new(3.4, 3.4, 3.4), Yaw = 12 },
		{ X = -70.2, Z = 84.6, Size = Vector3.new(3.1, 3.1, 3.1), Yaw = 34 },
		{ X = -71.8, Z = 80.8, Size = Vector3.new(2.8, 2.8, 2.8), Yaw = -18 },
		{ X = 78, Z = 78, Size = Vector3.new(3.4, 3.4, 3.4), Yaw = -22 },
		{ X = 81.8, Z = 78.5, Size = Vector3.new(3.1, 3.1, 3.1), Yaw = 8 },
		{ X = 190, Z = -38, Size = Vector3.new(3.4, 3.4, 3.4), Yaw = 26 },
	} do
		local gy = sampleTerrainY(c.X, c.Z)
		local cy = gy + c.Size.Y * 0.48
		makeDestructiblePart(destModel, "TrainingCrate_" .. tostring(idx), c.Size, CFrame.new(c.X, cy, c.Z) * CFrame.Angles(0, math.rad(c.Yaw), 0), Color3.fromRGB(148, 100, 58), Enum.Material.WoodPlanks, 1.8, 10)
	end

	-- Pilares externos destrutíveis (fora do miolo de luta para voxel carving / wall-hop)
	for idx, p in {
		{ X = -86, Z = -54, Yaw = 18 },
		{ X = 86, Z = -54, Yaw = -18 },
		{ X = -84, Z = 48, Yaw = -12 },
		{ X = 86, Z = 48, Yaw = 12 },
		{ X = -52, Z = -98, Yaw = 8 },
		{ X = 52, Z = -98, Yaw = -8 },
	} do
		local gy = sampleTerrainY(p.X, p.Z)
		local pCF = CFrame.new(p.X, gy, p.Z) * CFrame.Angles(0, math.rad(p.Yaw), 0)
		makePart(destModel, "OuterPillarPlinth_" .. tostring(idx), Vector3.new(6.4, 2.0, 6.4), pCF * CFrame.new(0, -0.35, 0), Color3.fromRGB(78, 82, 90), Enum.Material.Cobblestone, true, true)
		makeDestructiblePart(destModel, "OuterTrainingPillar_" .. tostring(idx), Vector3.new(4.6, 13.0, 4.6), pCF * CFrame.new(0, 7.1, 0), Color3.fromRGB(102, 106, 114), Enum.Material.Slate, 2.3, 12)
		makeDestructiblePart(destModel, "OuterPillarCap_" .. tostring(idx), Vector3.new(5.8, 1.3, 5.8), pCF * CFrame.new(0, 14.2, 0), Color3.fromRGB(68, 72, 80), Enum.Material.Slate, 2.2, 12)
	end

	for idx, b in {
		{ X = -78, Z = -86, Size = Vector3.new(8.2, 7.2, 7.0), Yaw = 24 },
		{ X = 80, Z = -84, Size = Vector3.new(8.6, 7.6, 7.4), Yaw = -32 },
		{ X = 96, Z = 46, Size = Vector3.new(7.2, 6.4, 6.4), Yaw = 40 },
		{ X = 192, Z = 42, Size = Vector3.new(7.4, 6.6, 6.8), Yaw = -18 },
	} do
		local gy = sampleTerrainY(b.X, b.Z)
		local by = gy + b.Size.Y * 0.42
		makeDestructiblePart(destModel, "PracticeBoulder_" .. tostring(idx), b.Size, CFrame.new(b.X, by, b.Z) * CFrame.Angles(0, math.rad(b.Yaw), 0), Color3.fromRGB(98, 102, 110), Enum.Material.Rock, 2.5, 12)
	end

	-- 5. Cerca de bambu sul + barreira oval respeitando o guardião anti-void (centro (22, 0, -4), Rx=218, Rz=194)
	local fenceModel = Instance.new("Model")
	fenceModel.Name = "NaturalPerimeterBounds"
	fenceModel.Parent = propsFolder

	for _, side in { -1, 1 } do
		for i = 0, 8 do
			local fx = side * (17.5 + i * 5.6)
			local fz = 123 + math.sin(i * 0.45) * 2.0
			makeCylinder(fenceModel, string.format("BambooPost_%d_%d", side, i), 0.46, 5.0, CFrame.new(fx, 1.4, fz), Color3.fromRGB(116, 128, 72), Enum.Material.Wood, true, true)
			if i < 8 then
				local nx = side * (17.5 + (i + 1) * 5.6)
				local nz = 123 + math.sin((i + 1) * 0.45) * 2.0
				makeBeamPart(fenceModel, string.format("BambooRailH_%d_%d", side, i), Vector3.new(fx, 2.6, fz), Vector3.new(nx, 2.6, nz), 0.26, 0.26, Color3.fromRGB(132, 144, 82), Enum.Material.Wood, true, true)
				makeBeamPart(fenceModel, string.format("BambooRailL_%d_%d", side, i), Vector3.new(fx, 1.3, fz), Vector3.new(nx, 1.3, nz), 0.26, 0.26, Color3.fromRGB(132, 144, 82), Enum.Material.Wood, false, true)
			end
		end
	end

	local boundSegments = 48
	local rxRadius, rzRadius = 214, 190
	local centerOff = Vector3.new(22, 0, -4)
	for i = 1, boundSegments do
		local a1 = (i / boundSegments) * math.pi * 2
		local a2 = ((i + 1) / boundSegments) * math.pi * 2
		local p1 = centerOff + Vector3.new(math.cos(a1) * rxRadius, 36, math.sin(a1) * rzRadius)
		local p2 = centerOff + Vector3.new(math.cos(a2) * rxRadius, 36, math.sin(a2) * rzRadius)
		local clip = makeBeamPart(fenceModel, "ValleyBound_" .. tostring(i), p1, p2, 5.0, 84.0, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, true, false, false)
		clip.Transparency = 1
	end
end

-- =========================================================================
-- CONSTRUTOR PRINCIPAL
-- =========================================================================

function TrainingGroundsBuilder.Build()
	local existing = Workspace:FindFirstChild("TrainingGrounds")
	if existing then
		existing:Destroy()
	end

	local root = Instance.new("Model")
	root.Name = "TrainingGrounds"

	local archFolder = Instance.new("Folder")
	archFolder.Name = "Architecture"
	archFolder.Parent = root

	local foliageFolder = Instance.new("Folder")
	foliageFolder.Name = "Foliage"
	foliageFolder.Parent = root

	local waterFolder = Instance.new("Folder")
	waterFolder.Name = "WaterVFX"
	waterFolder.Parent = root

	local propsFolder = Instance.new("Folder")
	propsFolder.Name = "Props"
	propsFolder.Parent = root

	configureLighting(root)
	buildTerrainAndRiver()
	buildWaterfallAndWaterVFX(waterFolder)
	buildCarvedCliffs(foliageFolder)
	buildWatchtowerAndStairs(archFolder)
	buildToriiGate(archFolder)
	buildRedArchedBridge(archFolder)
	buildPavilionAndBoard(archFolder)
	buildFoliage(foliageFolder)
	buildTrainingPropsAndBounds(propsFolder)

	root.Parent = Workspace
end

return TrainingGroundsBuilder
