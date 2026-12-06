--!strict
-- TrainingGroundsBuilder.luau
-- Reconstrói e amplia o Campo de Treinamento (Konoha Training Grounds #3) em padrão comercial anime:
-- • Área jogável expandida (~265×265 studs a oeste do rio + Pradaria Leste explorável após a ponte).
-- • Rio largo e contínuo em Enum.Material.Water alinhado em Y = 0 (sem poças secas isoladas).
-- • Cachoeira de 52 studs desimpedida em desfiladeiro Norte-Leste via Beams multicamadas, ParticleEmitters e Sound 3D.
-- • Árvores detalhadas (Sakuras + Floresta) com raízes, troncos segmentados, galhos e 16 clusters assimétricos (ZERO esferas).
-- • Arquitetura completa: Torre com mãos-francesas, escada com longarinas e pilares, Torii detalhado e Ponte Vermelha arqueada.
-- • Horizonte contínuo de 1400×1400 com 4 anéis de montanhas Perlin + névoa atmosférica anti-void.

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
	Color3.fromRGB(52, 102, 48),
	Color3.fromRGB(74, 126, 58),
}

local SAKURA_PINKS = {
	Color3.fromRGB(244, 146, 182),
	Color3.fromRGB(255, 190, 214),
	Color3.fromRGB(255, 228, 238),
}

-- =========================================================================
-- FUNÇÕES MATEMÁTICAS DE TOPOGRAFIA, RIO E PONTE
-- =========================================================================

local function riverCenterX(z: number): number
	-- Meandro amplo: passa exatamente em X = 148 na ponte (Z = 0) e na bacia da cachoeira (Z = -150)
	return 148 + math.sin(z * (math.pi / 150)) * 11.5 + math.sin(z * 0.045) * 2.0
end

local function riverHalfWidth(z: number): number
	local base = 14.5 + math.noise(z * 0.042, 3.1) * 2.4
	if z < -124 then
		local poolFactor = math.clamp((-124 - z) / 22, 0, 1)
		base += poolFactor * 9.5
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

local function isReservedFlatPad(x: number, z: number): boolean
	-- Grande planície central de treinamento até a margem oeste do rio
	if x >= -135 and x <= 132 and z >= -135 and z <= 130 then
		return true
	end
	-- Pradaria Leste explorável após atravessar a Ponte Vermelha
	if x >= 166 and x <= 212 and math.abs(z) <= 88 then
		return true
	end
	-- Torre de observação, escada e estandes de shuriken (ala Oeste)
	if x >= -156 and x <= -104 and z >= -34 and z <= 84 then
		return true
	end
	-- Entrada Sul cerimonial (Torii, Mural e Pavilhão)
	if x >= -66 and x <= 68 and z >= 96 and z <= 148 then
		return true
	end
	-- Cabeceiras da ponte sobre o rio
	if x >= 112 and x <= 186 and math.abs(z) <= 18 then
		return true
	end
	return false
end

local function bridgeDeckY(x: number): number
	local u = math.clamp((x - 148) / 25.0, -1, 1)
	return 0.30 + 6.4 * (1 - u * u)
end

-- =========================================================================
-- HELPERS DE CONSTRUÇÃO (ZERO ESFERAS EM COPAS, ARBUSTOS OU MONTANHAS)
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
		if castShadow ~= nil then castShadow else true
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
	respawnDelay: number?,
	minTier: string?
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
	p:SetAttribute("DestructionRespawn", respawnDelay or 10)
	if minTier then
		p:SetAttribute("MinBreakTier", minTier)
	end
	p.Parent = parent
	CollectionService:AddTag(p, Constants.Destruction.Tag)
	return p
end

local function sampleTerrainY(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 180, z), Vector3.new(0, -210, 0), params)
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
	local stoneDark = Color3.fromRGB(98, 102, 108)
	local stoneMid = Color3.fromRGB(124, 126, 128)
	local mossTone = Color3.fromRGB(84, 114, 68)

	makePart(m, "Footing", Vector3.new(3.6, 3.2, 3.6), baseCF * CFrame.new(0, -1.2, 0), stoneDark, Enum.Material.Slate, true, true)
	makePart(m, "Pedestal", Vector3.new(2.7, 0.75, 2.7), baseCF * CFrame.new(0, 0.75, 0), stoneMid, Enum.Material.Cobblestone, true, true)
	makeCylinder(m, "Column", 1.25, 3.4, baseCF * CFrame.new(0, 2.7, 0), stoneMid, Enum.Material.Slate, true, true)
	makePart(m, "MidPlate", Vector3.new(2.5, 0.48, 2.5), baseCF * CFrame.new(0, 4.55, 0), stoneDark, Enum.Material.Slate, true, true)

	local glowCore = makePart(m, "FlameCore", Vector3.new(1.25, 1.3, 1.25), baseCF * CFrame.new(0, 5.4, 0), Color3.fromRGB(255, 206, 118), Enum.Material.Neon, false, false, false)
	for _, off in {
		Vector3.new(-0.78, 5.4, -0.78),
		Vector3.new(0.78, 5.4, -0.78),
		Vector3.new(-0.78, 5.4, 0.78),
		Vector3.new(0.78, 5.4, 0.78),
	} do
		makePart(m, "Mullion", Vector3.new(0.3, 1.45, 0.3), baseCF * CFrame.new(off), stoneDark, Enum.Material.Slate, true, true)
	end

	local light = Instance.new("PointLight")
	light.Name = "LanternLight"
	light.Color = Color3.fromRGB(255, 198, 114)
	light.Brightness = 1.7
	light.Range = 22
	light.Shadows = false
	light.Parent = glowCore

	makePart(m, "RoofBase", Vector3.new(3.4, 0.38, 3.4), baseCF * CFrame.new(0, 6.2, 0), stoneDark, Enum.Material.Slate, true, true)
	for side = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(side * 90), 0)
		makeWedge(m, "RoofSlope_" .. tostring(side), Vector3.new(3.5, 1.0, 1.85), baseCF * rot * CFrame.new(0, 6.8, -0.88), stoneMid, Enum.Material.Slate, false, true, false)
	end
	makeWedge(m, "MossCap", Vector3.new(1.7, 0.25, 1.3), baseCF * CFrame.new(-0.4, 6.72, -1.0) * CFrame.Angles(0, math.rad(25), 0), mossTone, Enum.Material.LeafyGrass, false, true, false)
	makeCylinder(m, "FinialNeck", 0.58, 0.58, baseCF * CFrame.new(0, 7.55, 0), stoneDark, Enum.Material.Slate, false, true, false)
	makeWedge(m, "FinialTip", Vector3.new(0.48, 0.68, 0.48), baseCF * CFrame.new(0, 8.05, 0), mossTone, Enum.Material.Slate, false, true, false)
end

-- =========================================================================
-- CAMADA 6: ILUMINAÇÃO CINEMATOGRÁFICA ANIME E PASTA LIGHTINGCONFIG
-- =========================================================================

local function configureLighting(configFolder: Folder)
	pcall(function()
		(Lighting :: any).Technology = Enum.Technology.Future
	end)
	pcall(function()
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.25
		Lighting.ClockTime = 15.5
		Lighting.Brightness = 2.75
		Lighting.Ambient = Color3.fromRGB(80, 94, 92)
		Lighting.OutdoorAmbient = Color3.fromRGB(118, 136, 138)
		Lighting.ColorShift_Top = Color3.fromRGB(255, 240, 212)
		Lighting.ColorShift_Bottom = Color3.fromRGB(72, 92, 98)
		Lighting.EnvironmentDiffuseScale = 0.72
		Lighting.EnvironmentSpecularScale = 0.52
	end)

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	atmo.Density = 0.34
	atmo.Offset = 0.14
	atmo.Color = Color3.fromRGB(196, 224, 255)
	atmo.Decay = Color3.fromRGB(122, 152, 194)
	atmo.Glare = 0.22
	atmo.Haze = 1.95

	local rays = Lighting:FindFirstChild("AnimeSunRays") :: SunRaysEffect?
	if not rays then
		rays = Instance.new("SunRaysEffect")
		rays.Name = "AnimeSunRays"
		rays.Parent = Lighting
	end
	rays.Intensity = 0.12
	rays.Spread = 0.65

	local bloom = Lighting:FindFirstChild("AnimeBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "AnimeBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.35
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
	cc.Saturation = 0.15
	cc.TintColor = Color3.fromRGB(255, 255, 255)

	configFolder:SetAttribute("Technology", "Future")
	configFolder:SetAttribute("ClockTime", 15.5)
	configFolder:SetAttribute("ShadowSoftness", 0.25)
	configFolder:SetAttribute("AtmosphereDensity", 0.34)
	configFolder:SetAttribute("AtmosphereHaze", 1.95)
	configFolder:SetAttribute("SunRaysIntensity", 0.12)
	configFolder:SetAttribute("BloomIntensity", 0.35)
	configFolder:SetAttribute("ColorCorrectionSaturation", 0.15)
	configFolder:SetAttribute("ColorCorrectionContrast", 0.08)
end

-- =========================================================================
-- CAMADA 1 & RIO: TERRENO 1400x1400, MONTANHAS PERLIN E RIO CHEIO Y = 0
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
		terrain.WaterReflectance = 0.70
		terrain.WaterColor = Color3.fromRGB(36, 152, 178)
	end)

	-- 1. Vale base estendido até ±700 studs (elimina visão ao void em qualquer ângulo)
	terrain:FillBlock(CFrame.new(0, -14, 0), Vector3.new(1400, 28, 1400), Enum.Material.Grass)
	terrain:FillBlock(CFrame.new(0, -24, 0), Vector3.new(1400, 12, 1400), Enum.Material.Rock)

	-- 2. Arena central expandida + trilhas orgânicas (sem bordas recortadas) mantendo Y = 0 plano
	for x = -128, 124, 8 do
		for z = -128, 128, 8 do
			local radial = math.sqrt(x * x + z * z)
			local edgeNoise = math.noise(x * 0.032, z * 0.032) * 18 + math.noise(x * 0.09, z * 0.09) * 6.5
			local arenaMetric = radial + edgeNoise

			local pathBridge = distanceToSegmentSq(x, z, 30, 0, 124, 0)
			local pathTorii = distanceToSegmentSq(x, z, 0, 28, 0, 142)
			local pathPosts = distanceToSegmentSq(x, z, 0, -28, 0, -120)
			local pathTower = distanceToSegmentSq(x, z, -36, 12, -130, 28)
			local pathNotice = distanceToSegmentSq(x, z, -8, 42, -42, 110)
			local pathPav = distanceToSegmentSq(x, z, 10, 42, 46, 110)
			local minPathSq = math.min(pathBridge, pathTorii, pathPosts, pathTower, pathNotice, pathPav)

			local mat: Enum.Material? = nil
			if arenaMetric < 56 or minPathSq < 42 then
				local mudBlend = math.noise(x * 0.075 + 7.4, z * 0.075 - 3.1)
				mat = if mudBlend > 0.22 then Enum.Material.Mud else Enum.Material.Ground
			elseif arenaMetric < 74 or minPathSq < 88 then
				local fringeBlend = math.noise(x * 0.11 - 2.3, z * 0.11 + 5.7)
				mat = if fringeBlend > -0.08 then Enum.Material.LeafyGrass else Enum.Material.Ground
			end

			if mat then
				terrain:FillBlock(CFrame.new(x + 4, -2, z + 4), Vector3.new(8, 4, 8), mat)
			end
		end
	end

	-- Trilha acolhedora na Pradaria Leste depois da Ponte Vermelha
	for x = 172, 204, 8 do
		for z = -20, 20, 8 do
			local d = math.abs(z) + math.noise(x * 0.12, z * 0.12) * 4
			if d < 10 then
				terrain:FillBlock(CFrame.new(x + 4, -2, z + 4), Vector3.new(8, 4, 8), Enum.Material.Ground)
			elseif d < 16 then
				terrain:FillBlock(CFrame.new(x + 4, -2, z + 4), Vector3.new(8, 4, 8), Enum.Material.LeafyGrass)
			end
		end
	end

	-- Pequenos montes de terra sob os 3 troncos de treinamento ao Norte
	for _, px in { -10, 0, 10 } do
		terrain:FillCylinder(CFrame.new(px, -0.2, -114), 2.4, 3.5, Enum.Material.Mud)
	end

	-- 3. Quatro anéis concêntricos de colinas e montanhas Perlin cercando 360 graus contra o void
	local bandSpecs = {
		{ R = 186, Slices = 64, BaseH = 12, AmpH = 16, BaseW = 26 },
		{ R = 248, Slices = 72, BaseH = 38, AmpH = 34, BaseW = 36 },
		{ R = 330, Slices = 72, BaseH = 72, AmpH = 48, BaseW = 50 },
		{ R = 435, Slices = 60, BaseH = 104, AmpH = 54, BaseW = 72 },
	}
	for bIdx, bSpec in bandSpecs do
		for step = 1, bSpec.Slices do
			local a = (step / bSpec.Slices) * math.pi * 2 + bIdx * 0.08
			local rJitter = math.noise(math.cos(a) * 1.9, math.sin(a) * 1.9, bIdx * 3.1) * (16 + bIdx * 5)
			local radius = bSpec.R + rJitter
			local x = math.cos(a) * radius
			local z = math.sin(a) * radius

			local rx = riverCenterX(z)
			local inRiverCorr = math.abs(x - rx) < (riverHalfWidth(z) + bSpec.BaseW * 0.85) and z > -165 and z < 235
			local inWaterfallChute = math.abs(x - 148) < 28 and z >= -168 and z <= -122

			if not inRiverCorr and not inWaterfallChute and not isReservedFlatPad(x, z) then
				local n1 = math.noise(x * 0.015, z * 0.015, bIdx * 1.7)
				local n2 = math.noise(x * 0.042 + 6.4, z * 0.042 - 5.1, bIdx)
				local height = math.max(5, bSpec.BaseH + (n1 + 0.35) * bSpec.AmpH + n2 * 10)
				local footprint = bSpec.BaseW + n2 * 6
				local coreMat = if bIdx >= 2 then Enum.Material.Rock else Enum.Material.Grass
				local capMat = if bIdx == 1
					then Enum.Material.LeafyGrass
					elseif bIdx == 2 then (if n1 > 0.1 then Enum.Material.Rock else Enum.Material.LeafyGrass)
					else (if n1 > 0 then Enum.Material.Slate else Enum.Material.Basalt)

				local trunkH = height * 0.85
				terrain:FillCylinder(CFrame.new(x, trunkH * 0.5 - 4, z), trunkH + 8, footprint, coreMat)
				terrain:FillCylinder(CFrame.new(x, height - 3, z), 6, footprint * 0.72, capMat)
			end
		end
	end

	-- 4. Maciço rochoso do desfiladeiro da Cachoeira ao Norte-Leste (muralha de fundo estritamente atrás de Z = -165)
	terrain:FillBlock(CFrame.new(148, 26, -184), Vector3.new(54, 62, 36), Enum.Material.Slate)
	terrain:FillCylinder(CFrame.new(116, 26, -162), 58, 19, Enum.Material.Rock)
	terrain:FillCylinder(CFrame.new(180, 26, -162), 58, 19, Enum.Material.Rock)
	terrain:FillCylinder(CFrame.new(98, 20, -154), 44, 18, Enum.Material.Rock)
	terrain:FillCylinder(CFrame.new(198, 22, -152), 48, 20, Enum.Material.Rock)
	-- Cobertura de grama e musgo nos topos laterais do desfiladeiro
	terrain:FillCylinder(CFrame.new(116, 55, -162), 5, 16, Enum.Material.LeafyGrass)
	terrain:FillCylinder(CFrame.new(180, 55, -162), 5, 16, Enum.Material.LeafyGrass)

	-- Canal superior alimentando a borda da cachoeira no topo do penhasco (Y = 46..48.5)
	terrain:FillBlock(CFrame.new(148, 52, -184), Vector3.new(20, 14, 38), Enum.Material.Air)
	terrain:FillBlock(CFrame.new(148, 43.5, -184), Vector3.new(20, 4, 38), Enum.Material.Rock)
	terrain:FillBlock(CFrame.new(148, 46.8, -184), Vector3.new(18, 3.2, 36), Enum.Material.Water)

	-- Recorte limpo de Ar na frente da queda (Z = -165..-136) para nenhum voxel tampar os Beams
	terrain:FillBlock(CFrame.new(148, 30, -151), Vector3.new(24, 64, 28), Enum.Material.Air)

	-- 5. Escavação e preenchimento do rio em PASSAGENS SEPARADAS (evita que Air do próximo z apague a água anterior)
	-- Passagem 1: limpa todo o canal do rio e da bacia da cachoeira com Air
	terrain:FillCylinder(CFrame.new(148, 13, -142), 40, 27.5, Enum.Material.Air)
	for z = -152, 232, 3 do
		local rx = riverCenterX(z)
		local hw = riverHalfWidth(z)
		terrain:FillCylinder(CFrame.new(rx, 12, z), 38, hw + 2.0, Enum.Material.Air)
	end

	-- Passagem 2: assenta o leito pedregoso/arenoso estritamente abaixo da água (Y = -12..-6)
	terrain:FillCylinder(CFrame.new(148, -10.5, -142), 7.0, 30.0, Enum.Material.Rock)
	for z = -152, 232, 3 do
		local rx = riverCenterX(z)
		local hw = riverHalfWidth(z)
		local bedMat = if math.noise(z * 0.11, 2.4) > 0.05 then Enum.Material.Sand else Enum.Material.Rock
		terrain:FillCylinder(CFrame.new(rx, -9.0, z), 6.0, hw + 3.5, bedMat)
	end

	-- Passagem 3: bordas arenosas/musgosas externas (estritamente fora da calha da água)
	for z = -152, 232, 3 do
		local rx = riverCenterX(z)
		local hw = riverHalfWidth(z)
		for _, side in { -1, 1 } do
			local bankX = rx + side * (hw + 3.2)
			local bankMat = if math.noise(bankX * 0.14, z * 0.14) > 0.05 then Enum.Material.LeafyGrass else Enum.Material.Sand
			terrain:FillCylinder(CFrame.new(bankX, -2.0, z), 4.0, 1.8, bankMat)
		end
	end

	-- Passagem 4 (POR ÚLTIMO): preenche toda a água de Y = -6 até Y = 0 (rente às margens, contínuo do início ao fim)
	terrain:FillCylinder(CFrame.new(148, -3.5, -142), 7.0, 26.8, Enum.Material.Water)
	for z = -152, 232, 2.5 do
		local rx = riverCenterX(z)
		local hw = riverHalfWidth(z)
		terrain:FillCylinder(CFrame.new(rx, -3.0, z), 6.0, hw + 1.8, Enum.Material.Water)
	end
end

-- =========================================================================
-- CAMADA 2: CACHOEIRA DE 52 STUDS (BEAMS, CASCATA DE PARTÍCULAS, SOUND)
-- =========================================================================

local function buildWaterfallAndWaterVFX(waterFolder: Folder)
	local model = Instance.new("Model")
	model.Name = "WaterfallSystem"
	model.Parent = waterFolder

	-- Laje rochosa do vertedouro no topo (Z = -164) e degrau intermediário encaixado no paredão
	makePart(model, "SpillwayLip", Vector3.new(23, 3.6, 7.0), CFrame.new(148, 45.6, -163.5) * CFrame.Angles(math.rad(16), 0, 0), Color3.fromRGB(68, 72, 78), Enum.Material.Slate, true, true)
	makeWedge(model, "MidCliffStep", Vector3.new(24, 9.0, 12.0), CFrame.new(148, 19.5, -160.5) * CFrame.Angles(0, math.rad(180), 0), Color3.fromRGB(76, 80, 86), Enum.Material.Rock, true, true)
	makePart(model, "MidMossShelf", Vector3.new(6.8, 2.2, 5.2), CFrame.new(134.5, 22.8, -162.5), Color3.fromRGB(76, 80, 86), Enum.Material.Rock, true, true)
	makePart(model, "MidMossStep", Vector3.new(6.2, 0.75, 4.6), CFrame.new(134.5, 24.1, -162.5), Color3.fromRGB(78, 118, 56), Enum.Material.LeafyGrass, false, true, false)

	-- Parede rochosa sólida atrás da cortina de água para contraste anime de luz/sombra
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
	local attMid = makeBeamAttachment("MidCascade", Vector3.new(148, 24.2, -153.8), Vector3.new(0, -0.62, 0.78))
	local attPool = makeBeamAttachment("PoolImpact", Vector3.new(148, -0.3, -145.5), Vector3.new(0, -1.0, 0.18))

	local beamConfigs = {
		{
			Name = "MainTorrent",
			A0 = attTop,
			A1 = attPool,
			Tex = WATERFALL_BEAM_TEXTURE,
			W0 = 16.5,
			W1 = 23.0,
			C0 = 9.0,
			C1 = 4.5,
			Speed = 2.6,
			Len = 1.6,
			Emit = 0.35,
			ZOff = 0.0,
			Col = ColorSequence.new(Color3.fromRGB(196, 242, 255), Color3.fromRGB(255, 255, 255)),
			Trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.35),
				NumberSequenceKeypoint.new(0.15, 0.08),
				NumberSequenceKeypoint.new(0.85, 0.10),
				NumberSequenceKeypoint.new(1.0, 0.45),
			}),
		},
		{
			Name = "UpperDropCore",
			A0 = attTop,
			A1 = attMid,
			Tex = WATERFALL_BEAM_TEXTURE,
			W0 = 15.0,
			W1 = 18.8,
			C0 = 5.5,
			C1 = 2.6,
			Speed = 3.1,
			Len = 1.4,
			Emit = 0.40,
			ZOff = 0.3,
			Col = ColorSequence.new(Color3.fromRGB(224, 250, 255), Color3.fromRGB(255, 255, 255)),
			Trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.28),
				NumberSequenceKeypoint.new(0.5, 0.12),
				NumberSequenceKeypoint.new(1.0, 0.40),
			}),
		},
		{
			Name = "LowerDropCore",
			A0 = attMid,
			A1 = attPool,
			Tex = WATERFALL_BEAM_TEXTURE,
			W0 = 18.8,
			W1 = 26.5,
			C0 = 4.8,
			C1 = 2.8,
			Speed = 3.4,
			Len = 1.5,
			Emit = 0.42,
			ZOff = 0.45,
			Col = ColorSequence.new(Color3.fromRGB(232, 252, 255), Color3.fromRGB(255, 255, 255)),
			Trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.22),
				NumberSequenceKeypoint.new(0.75, 0.14),
				NumberSequenceKeypoint.new(1.0, 0.50),
			}),
		},
		{
			Name = "WhitewaterFoamVeil",
			A0 = attTop,
			A1 = attPool,
			Tex = PARTICLE_SMOKE_TEXTURE,
			W0 = 14.0,
			W1 = 21.0,
			C0 = 8.4,
			C1 = 4.2,
			Speed = 2.1,
			Len = 2.4,
			Emit = 0.45,
			ZOff = 0.65,
			Col = ColorSequence.new(Color3.fromRGB(235, 252, 255), Color3.fromRGB(255, 255, 255)),
			Trans = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.45),
				NumberSequenceKeypoint.new(0.5, 0.26),
				NumberSequenceKeypoint.new(1.0, 0.58),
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

	-- Fluxo volumétrico de água em queda ao longo da cortina principal
	local fallCurtain = makePart(model, "FallingWaterSheet", Vector3.new(17, 0.8, 4), CFrame.new(148, 45.8, -159.5), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, false, false)
	fallCurtain.Transparency = 1
	local sheetParticles = Instance.new("ParticleEmitter")
	sheetParticles.Name = "FallingCascadeSpray"
	sheetParticles.Texture = PARTICLE_SMOKE_TEXTURE
	sheetParticles.Color = ColorSequence.new(Color3.fromRGB(230, 250, 255), Color3.fromRGB(255, 255, 255))
	sheetParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 2.8),
		NumberSequenceKeypoint.new(0.5, 4.6),
		NumberSequenceKeypoint.new(1.0, 6.4),
	})
	sheetParticles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.35),
		NumberSequenceKeypoint.new(0.4, 0.25),
		NumberSequenceKeypoint.new(1.0, 0.78),
	})
	sheetParticles.EmissionDirection = Enum.NormalId.Back
	sheetParticles.Lifetime = NumberRange.new(1.5, 1.9)
	sheetParticles.Rate = 45
	sheetParticles.Speed = NumberRange.new(5, 8)
	sheetParticles.SpreadAngle = Vector2.new(16, 12)
	sheetParticles.Acceleration = Vector3.new(0, -34, 4)
	sheetParticles.RotSpeed = NumberRange.new(-40, 40)
	sheetParticles.Parent = fallCurtain

	-- Emissor de espuma, névoa, ondulações e som 3D na bacia da cachoeira
	local plungeBase = makePart(model, "WaterfallPlungeVFX", Vector3.new(22, 0.6, 12), CFrame.new(148, 0.25, -144.5), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, false, false)
	plungeBase.Transparency = 1

	local foam = Instance.new("ParticleEmitter")
	foam.Name = "SplashFoam"
	foam.Texture = PARTICLE_SMOKE_TEXTURE
	foam.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(210, 244, 255))
	foam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 3.4),
		NumberSequenceKeypoint.new(0.45, 7.2),
		NumberSequenceKeypoint.new(1.0, 10.5),
	})
	foam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.22),
		NumberSequenceKeypoint.new(0.6, 0.42),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	foam.Lifetime = NumberRange.new(0.85, 1.55)
	foam.Rate = 64
	foam.Speed = NumberRange.new(6.0, 14.0)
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
		NumberSequenceKeypoint.new(0.0, 8.0),
		NumberSequenceKeypoint.new(1.0, 22.0),
	})
	mist.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.85),
		NumberSequenceKeypoint.new(0.25, 0.56),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	mist.Lifetime = NumberRange.new(2.2, 4.0)
	mist.Rate = 28
	mist.Speed = NumberRange.new(3.0, 7.5)
	mist.SpreadAngle = Vector2.new(60, 60)
	mist.Acceleration = Vector3.new(0, 2.8, 3.0)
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
		NumberSequenceKeypoint.new(0.0, 0.30),
		NumberSequenceKeypoint.new(0.7, 0.65),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	ripples.Lifetime = NumberRange.new(1.4, 2.2)
	ripples.Rate = 14
	ripples.Speed = NumberRange.new(0.2, 0.35)
	ripples.Parent = plungeBase

	local midSplashPart = makePart(model, "MidStepSplash", Vector3.new(18, 0.8, 6), CFrame.new(148, 24.4, -153.5), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, false, false, false)
	midSplashPart.Transparency = 1
	local midFoam = foam:Clone()
	midFoam.Rate = 30
	midFoam.Parent = midSplashPart

	local sound = Instance.new("Sound")
	sound.Name = "WaterfallLoop"
	sound.SoundId = WATERFALL_SOUND_ID
	sound.Looped = true
	sound.Playing = true
	sound.Volume = 0.72
	sound.RollOffMinDistance = 24
	sound.RollOffMaxDistance = 280
	sound.Parent = plungeBase

	-- Pedras irregulares com musgo assentadas no leito e nas margens do rio
	for idx = 1, 30 do
		local rz = -128 + idx * 10.2
		local rx = riverCenterX(rz)
		local hw = riverHalfWidth(rz)
		local onEast = (idx % 2 == 0)
		local inWater = (idx % 5 == 0) and math.abs(rz) > 16
		local rockX = if inWater
			then rx + (if onEast then 5.2 else -5.4)
			else rx + (if onEast then hw + 2.5 else -(hw + 2.5))
		local rockY = if inWater then -1.25 else -0.65
		local rSize = 3.2 + (idx % 4) * 1.4
		local rockPos = Vector3.new(rockX, rockY, rz)
		local rockRot = CFrame.Angles(math.rad((idx * 17) % 12 - 6), math.rad(idx * 41), math.rad((idx * 13) % 10 - 5))

		makePart(model, "RiverRock_" .. tostring(idx), Vector3.new(rSize * 1.35, rSize * 1.15, rSize * 1.15), CFrame.new(rockPos) * rockRot, Color3.fromRGB(92, 96, 102), Enum.Material.Rock, true, true)
		makeWedge(model, "RiverRockFacet_" .. tostring(idx), Vector3.new(rSize * 0.88, rSize * 0.52, rSize * 0.85), CFrame.new(rockPos + Vector3.new(0, rSize * 0.36, 0)) * rockRot, Color3.fromRGB(108, 112, 116), Enum.Material.Slate, false, true, false)
		makePart(model, "RiverMoss_" .. tostring(idx), Vector3.new(rSize * 0.92, 0.35, rSize * 0.78), CFrame.new(rockPos + Vector3.new(0, rSize * 0.44, 0)) * rockRot, Color3.fromRGB(76, 122, 54), Enum.Material.LeafyGrass, false, true, false)
	end
end

-- =========================================================================
-- CAMADA 5: PENHASCOS ESCULPIDOS (FACETAS INCLINADAS + MUSGO, SEM CUBOS)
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
		makeWedge(cliffsModel, "CliffFaceB_" .. tostring(idx), spec.Size * Vector3.new(0.85, 0.78, 0.9), cf * CFrame.new(spec.Size.X * 0.2, -spec.Size.Y * 0.14, spec.Size.Z * 0.12) * CFrame.Angles(0, math.rad(35), 0), Color3.fromRGB(68, 72, 80), Enum.Material.Rock, true, true)
		-- Borda de musgo posicionada diretamente sobre a crista traseira (+Z) onde o penhasco tem altura total
		local ridgeCF = cf * CFrame.new(0, spec.Size.Y * 0.45, spec.Size.Z * 0.36)
		makePart(cliffsModel, "CliffMoss_" .. tostring(idx), Vector3.new(spec.Size.X * 0.82, 1.4, spec.Size.Z * 0.34), ridgeCF, Color3.fromRGB(74, 118, 54), Enum.Material.LeafyGrass, false, true, false)
	end
end

-- =========================================================================
-- CAMADA 3: ÁRVORES DETALHADAS (TRONCO + RAÍZES + GALHOS + 18 CLUSTERS CONECTADOS)
-- =========================================================================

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
	local leafMat = if isSakura then Enum.Material.Fabric else Enum.Material.LeafyGrass
	local s = height / 14

	local basePos = groundPos
	local leanX = math.noise(seed * 1.7, 0.5) * 2.2
	local leanZ = math.noise(0.5, seed * 2.3) * 2.2

	-- Raízes e base do tronco cravadas fundo (-4.8) para nunca flutuarem em encostas
	for r = 1, 4 do
		local ra = (r / 4) * math.pi * 2 + seed * 0.7
		local rootStart = basePos + Vector3.new(math.cos(ra) * trunkRadius * 0.35, 1.8, math.sin(ra) * trunkRadius * 0.35)
		local rootEnd = basePos + Vector3.new(math.cos(ra) * (trunkRadius * 2.4 + 1.4), -4.8, math.sin(ra) * (trunkRadius * 2.4 + 1.4))
		makeBeamPart(model, "Root_" .. tostring(r), rootStart, rootEnd, trunkRadius * 0.72, trunkRadius * 0.68, barkDark, Enum.Material.Wood, true, true)
	end

	local p0 = basePos + Vector3.new(0, -4.5, 0)
	local p1 = basePos + Vector3.new(leanX * 0.35, height * 0.36, leanZ * 0.35)
	local p2 = basePos + Vector3.new(leanX * 0.75, height * 0.70, leanZ * 0.75)
	local p3 = basePos + Vector3.new(leanX, height, leanZ)

	makeBeamPart(model, "TrunkSeg1", p0, p1, trunkRadius * 1.9, trunkRadius * 1.9, barkCol, Enum.Material.Wood, true, true)
	makeBeamPart(model, "TrunkSeg2", p1, p2, trunkRadius * 1.55, trunkRadius * 1.55, barkCol, Enum.Material.Wood, true, true)
	makeBeamPart(model, "TrunkSeg3", p2, p3, trunkRadius * 1.15, trunkRadius * 1.15, barkCol, Enum.Material.Wood, false, true)

	local function addLeafCluster(cName: string, pos: Vector3, size: Vector3, rot: CFrame, idxColor: number, branchOrigin: Vector3?)
		if branchOrigin then
			makeBeamPart(model, "Twig_" .. cName, branchOrigin, pos, trunkRadius * 0.36, trunkRadius * 0.36, barkDark, Enum.Material.Wood, false, true)
		end
		local tone = palette[((idxColor + math.floor(seed)) % #palette) + 1]
		local cMat = if (not isSakura and idxColor % 3 == 0) then Enum.Material.Grass else leafMat
		if idxColor % 4 == 0 then
			makeWedge(model, cName, size * Vector3.new(1, 1.1, 1), CFrame.new(pos) * rot, tone, cMat, false, true, false)
		else
			makePart(model, cName, size, CFrame.new(pos) * rot, tone, cMat, false, true, false)
		end
	end

	-- Núcleo central da copa sobre o topo do tronco (conecta todos os galhos ao centro)
	addLeafCluster("CrownCore_1", p3 + Vector3.new(0, 0.9 * s, 0), Vector3.new(8.2 * s, 4.4 * s, 7.8 * s), CFrame.Angles(0, seed * 0.8, 0), 1, nil)
	addLeafCluster("CrownCore_2", p3 + Vector3.new(0, 2.7 * s, 0), Vector3.new(6.2 * s, 3.6 * s, 5.8 * s), CFrame.Angles(math.rad(6), seed * 1.4 + 0.7, math.rad(-5)), 2, nil)

	-- 4 galhos principais bifurcados + sub-galhos + clusters diretamente montados e ligados por gravetos (ZERO folhas flutuando)
	local branchAnchors: { Vector3 } = {}
	local branchCount = 4
	for b = 1, branchCount do
		local ba = (b / branchCount) * math.pi * 2 + seed * 1.1
		local bSpread = height * (0.34 + ((b % 2) * 0.06))
		local bHeight = height * (0.22 + ((b % 3) * 0.05))
		local origin = if b <= 2 then p2 else p2:Lerp(p3, 0.55)
		local branchTip = origin + Vector3.new(math.cos(ba) * bSpread, bHeight, math.sin(ba) * bSpread)
		makeBeamPart(model, "Branch_" .. tostring(b), origin, branchTip, trunkRadius * 0.72, trunkRadius * 0.72, barkDark, Enum.Material.Wood, false, true)
		table.insert(branchAnchors, branchTip)

		local lobeRot = CFrame.Angles(math.rad(((b * 11) % 14) - 7), ba, math.rad(((b * 9) % 12) - 6))
		addLeafCluster("BranchLobe_" .. tostring(b), branchTip + Vector3.new(0, 0.6 * s, 0), Vector3.new(6.8 * s, 3.8 * s, 6.4 * s), lobeRot, b, nil)

		local subA = ba + 0.52
		local subOrigin = origin:Lerp(branchTip, 0.48)
		local subTip = origin + Vector3.new(math.cos(subA) * bSpread * 0.84, bHeight * 1.18, math.sin(subA) * bSpread * 0.84)
		makeBeamPart(model, "SubBranch_" .. tostring(b), subOrigin, subTip, trunkRadius * 0.48, trunkRadius * 0.48, barkDark, Enum.Material.Wood, false, true)
		table.insert(branchAnchors, subTip)

		addLeafCluster("SubLobe_" .. tostring(b), subTip + Vector3.new(0, 0.5 * s, 0), Vector3.new(5.8 * s, 3.4 * s, 5.5 * s), lobeRot * CFrame.Angles(0, 0.55, 0), b + 1, nil)
	end

	-- 8 clusters extras ligados por gravetos reais e sobrepostos às pontas dos galhos
	for c = 1, 8 do
		local anchor = branchAnchors[((c - 1) % #branchAnchors) + 1]
		local ca = c * 2.39996 + seed
		local offR = (0.9 + ((c * 0.7) % 1.1)) * s
		local offY = (if c % 2 == 0 then 1.05 else -0.35) * s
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
			NumberSequenceKeypoint.new(0.0, 0.36),
			NumberSequenceKeypoint.new(0.5, 0.50),
			NumberSequenceKeypoint.new(1.0, 0.25),
		})
		petals.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.15),
			NumberSequenceKeypoint.new(0.85, 0.25),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		petals.Lifetime = NumberRange.new(4.5, 7.2)
		petals.Rate = 6
		petals.Speed = NumberRange.new(0.4, 1.3)
		petals.SpreadAngle = Vector2.new(35, 35)
		petals.Acceleration = Vector3.new(2.2, -1.65, 1.35)
		petals.RotSpeed = NumberRange.new(-60, 60)
		petals.Parent = emitterAnchor
	end
end

local function buildShrub(parent: Instance, name: string, pos: Vector3, scale: number, isFlowering: boolean, seed: number)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = parent

	-- Núcleo central fincado no solo para sustentar flores e lobos laterais
	makePart(model, "BushCore", Vector3.new(2.4 * scale, 1.7 * scale, 2.4 * scale), CFrame.new(pos + Vector3.new(0, 0.45 * scale, 0)) * CFrame.Angles(0, seed, 0), FOREST_GREENS[1], Enum.Material.LeafyGrass, false, true, false)

	for i = 1, 5 do
		local a = (i / 5) * math.pi * 2 + seed
		local off = Vector3.new(math.cos(a) * 0.9 * scale, (0.35 + (i % 2) * 0.25) * scale, math.sin(a) * 0.9 * scale)
		local sz = Vector3.new(2.1 * scale, 1.5 * scale, 2.0 * scale)
		local rot = CFrame.Angles(math.rad((i * 15) % 16 - 8), math.rad(i * 68), math.rad((i * 11) % 14 - 7))
		local tone = FOREST_GREENS[((i + math.floor(seed)) % 3) + 1]
		if i % 2 == 0 then
			makeWedge(model, "BushW_" .. tostring(i), sz, CFrame.new(pos + off) * rot, tone, Enum.Material.LeafyGrass, false, true, false)
		else
			makePart(model, "BushP_" .. tostring(i), sz, CFrame.new(pos + off) * rot, tone, Enum.Material.LeafyGrass, false, true, false)
		end
	end

	if isFlowering then
		for f = 1, 3 do
			local fa = f * 2.1 + seed
			makePart(model, "Blossom_" .. tostring(f), Vector3.new(0.55, 0.32, 0.55) * scale, CFrame.new(pos + Vector3.new(math.cos(fa) * 0.55 * scale, 0.88 * scale, math.sin(fa) * 0.55 * scale)) * CFrame.Angles(0, fa, 0), SAKURA_PINKS[2], Enum.Material.Fabric, false, false, false)
		end
	end
end

local function buildFoliage(foliageFolder: Folder)
	local treesModel = Instance.new("Model")
	treesModel.Name = "Trees"
	treesModel.Parent = foliageFolder

	-- Cerejeiras icônicas (Sakuras) distribuídas pelo vale ampliado e Pradaria Leste
	local sakuraSpecs = {
		{ Pos = Vector3.new(-38, 0, 120), H = 21.0, R = 1.18 },
		{ Pos = Vector3.new(40, 0, 120), H = 22.0, R = 1.22 },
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

	-- Dupla cortina densa de floresta nas encostas externas (R = 162 e R = 198)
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

	-- Arbustos e lanternas Tōrō emoldurando entradas e margens
	local shrubsModel = Instance.new("Model")
	shrubsModel.Name = "ShrubsAndLanterns"
	shrubsModel.Parent = foliageFolder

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
		buildShrub(shrubsModel, "Shrub_" .. tostring(idx), Vector3.new(pos.X, gy, pos.Z), 1.0 + (idx % 3) * 0.25, idx % 3 == 0, idx * 1.7)
	end

	local lanternSpots = {
		{ Pos = Vector3.new(120, 0, -9.5), Yaw = 0 },
		{ Pos = Vector3.new(120, 0, 9.5), Yaw = 0 },
		{ Pos = Vector3.new(176, 0, -9.5), Yaw = 180 },
		{ Pos = Vector3.new(176, 0, 9.5), Yaw = 180 },
		{ Pos = Vector3.new(-121, 0, 29), Yaw = 20 },
		{ Pos = Vector3.new(-16, 0, 125), Yaw = 0 },
		{ Pos = Vector3.new(16, 0, 125), Yaw = 0 },
		{ Pos = Vector3.new(-22, 0, -112), Yaw = 0 },
		{ Pos = Vector3.new(22, 0, -112), Yaw = 0 },
	}
	for idx, l in lanternSpots do
		local gy = sampleTerrainY(l.Pos.X, l.Pos.Z)
		makeToroLantern(shrubsModel, "ToroLantern_" .. tostring(idx), Vector3.new(l.Pos.X, gy, l.Pos.Z), l.Yaw)
	end
end

-- =========================================================================
-- CAMADA 4: ARQUITETURA E CARPINTARIA COM SUPORTES REAIS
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
	makeRailingSpan("Rail_SouthW", corners[3] + deckTop, Vector3.new(cx - 3.6, deckY + 0.2, cz + halfD), 3)
	makeRailingSpan("Rail_SouthE", Vector3.new(cx + 3.6, deckY + 0.2, cz + halfD), corners[4] + deckTop, 3)

	for side = 0, 3 do
		local rot = CFrame.new(cx, 20.8, cz) * CFrame.Angles(0, math.rad(side * 90), 0)
		local span = if side % 2 == 0 then 23.2 else 22.2
		local depth = if side % 2 == 0 then 11.4 else 11.8
		makeWedge(model, "RoofSlope_" .. tostring(side), Vector3.new(span, 6.2, depth), rot * CFrame.new(0, 3.1, -depth * 0.5), roofCol, Enum.Material.Slate, true, true)
		makeWedge(model, "RoofEave_" .. tostring(side), Vector3.new(span + 1.8, 1.45, 4.0), rot * CFrame.new(0, -0.4, -depth - 1.4) * CFrame.Angles(math.rad(-14), 0, 0), roofCol, Enum.Material.Slate, false, true)
		for r = -3, 3 do
			makePart(model, string.format("Rafter_%d_%d", side, r), Vector3.new(0.34, 0.4, 4.6), rot * CFrame.new(r * 2.8, -0.82, -depth - 0.8) * CFrame.Angles(math.rad(-18), 0, 0), woodDark, Enum.Material.Wood, false, true)
		end
	end
	makePart(model, "RidgeBeam", Vector3.new(6.4, 1.15, 1.25), CFrame.new(cx, 27.1, cz), woodDark, Enum.Material.Wood, true, true)
	makePart(model, "RidgeTileCap", Vector3.new(7.0, 0.6, 1.55), CFrame.new(cx, 27.75, cz), Color3.fromRGB(34, 40, 54), Enum.Material.Slate, false, true)

	local stairBotZ = cz + halfD + 22.0
	local stairTopZ = cz + halfD
	makePart(model, "StairLandingStone", Vector3.new(9.2, 2.0, 4.6), CFrame.new(cx, -0.9, stairBotZ + 1.2), stoneCol, Enum.Material.Cobblestone, true, true)

	local midZ = (stairBotZ + stairTopZ) * 0.5
	local midY = deckY * 0.5
	makePart(model, "StairMidPost_L", Vector3.new(1.05, midY + 2.4, 1.05), CFrame.new(cx - 3.3, (midY - 2.4) * 0.5, midZ), woodDark, Enum.Material.Wood, true, true)
	makePart(model, "StairMidPost_R", Vector3.new(1.05, midY + 2.4, 1.05), CFrame.new(cx + 3.3, (midY - 2.4) * 0.5, midZ), woodDark, Enum.Material.Wood, true, true)
	makePart(model, "StairMidCrossBeam", Vector3.new(7.8, 0.85, 0.95), CFrame.new(cx, midY - 0.6, midZ), woodDark, Enum.Material.Wood, true, true)

	for _, sOff in { -3.3, 3.3 } do
		local tag = if sOff < 0 then "L" else "R"
		local botPt = Vector3.new(cx + sOff, -0.15, stairBotZ)
		local topPt = Vector3.new(cx + sOff, deckY - 0.2, stairTopZ)
		makeBeamPart(model, "StairStringer_" .. tag, botPt, topPt, 0.72, 1.35, woodDark, Enum.Material.Wood, true, true)

		local railBot = Vector3.new(cx + sOff, 3.2, stairBotZ)
		local railTop = Vector3.new(cx + sOff, deckY + 3.2, stairTopZ)
		makePart(model, "StairNewel_" .. tag, Vector3.new(0.7, 4.6, 0.7), CFrame.new(cx + sOff, 1.5, stairBotZ + 0.15), woodDark, Enum.Material.Wood, true, true)
		makeBeamPart(model, "StairHandrail_" .. tag, railBot, railTop, 0.45, 0.38, woodMid, Enum.Material.Wood, true, true)

		for b = 1, 8 do
			local t = b / 9
			local bx = cx + sOff
			local by = t * deckY
			local bz = stairBotZ + (stairTopZ - stairBotZ) * t
			makePart(model, string.format("StairBal_%s_%d", tag, b), Vector3.new(0.26, 3.2, 0.26), CFrame.new(bx, by + 1.6, bz), woodMid, Enum.Material.Wood, false, true)
		end
	end

	local treadCount = 21
	for i = 1, treadCount do
		local t = (i - 0.3) / treadCount
		local ty = t * deckY
		local tz = stairBotZ + (stairTopZ - stairBotZ) * t
		makePart(model, "StairTread_" .. tostring(i), Vector3.new(6.2, 0.48, 1.52), CFrame.new(cx, ty + 0.25, tz), woodPlank, Enum.Material.WoodPlanks, true, true)
	end
end

local function buildToriiGate(archFolder: Folder)
	local model = Instance.new("Model")
	model.Name = "KonohaToriiGate"
	model.Parent = archFolder

	local vermilion = Color3.fromRGB(186, 42, 34)
	local darkTimber = Color3.fromRGB(48, 38, 36)
	local granite = Color3.fromRGB(64, 68, 76)
	local goldTrim = Color3.fromRGB(224, 178, 72)

	local gz = 120
	for _, side in { -1, 1 } do
		local px = side * 12.0
		local tag = if side < 0 then "W" else "E"
		makePart(model, "BasePlinth_" .. tag, Vector3.new(5.0, 2.4, 5.0), CFrame.new(px, -0.8, gz), granite, Enum.Material.Slate, true, true)
		makePart(model, "BaseShoe_" .. tag, Vector3.new(4.0, 1.8, 4.0), CFrame.new(px, 1.3, gz), granite, Enum.Material.Basalt, true, true)
		makeCylinder(model, "Column_" .. tag, 2.95, 22.8, CFrame.new(px, 12.2, gz) * CFrame.Angles(0, 0, math.rad(side * 2.2)), vermilion, Enum.Material.Wood, true, true)
		makePart(model, "Kusabi_" .. tag .. "A", Vector3.new(0.55, 1.7, 2.8), CFrame.new(px + side * 1.65, 17.5, gz), darkTimber, Enum.Material.Wood, false, true)
	end

	makePart(model, "NukiBeam", Vector3.new(33.5, 1.55, 1.65), CFrame.new(0, 17.5, gz), vermilion, Enum.Material.Wood, true, true)
	makePart(model, "ShimakiBeam", Vector3.new(34.5, 1.45, 2.45), CFrame.new(0, 22.5, gz), vermilion, Enum.Material.Wood, true, true)
	makePart(model, "KasagiCenter", Vector3.new(31.0, 1.7, 3.4), CFrame.new(0, 23.9, gz), darkTimber, Enum.Material.Wood, true, true)

	for _, side in { -1, 1 } do
		local tag = if side < 0 then "W" else "E"
		local tipRot = CFrame.Angles(0, if side < 0 then math.rad(90) else math.rad(-90), 0)
		makeWedge(model, "KasagiUpturn_" .. tag, Vector3.new(3.5, 2.7, 7.2), CFrame.new(side * 18.8, 24.55, gz) * tipRot * CFrame.Angles(math.rad(-14), 0, 0), darkTimber, Enum.Material.Wood, true, true)
		makeWedge(model, "ShimakiTip_" .. tag, Vector3.new(2.5, 1.45, 3.8), CFrame.new(side * 18.6, 22.85, gz) * tipRot * CFrame.Angles(math.rad(-12), 0, 0), vermilion, Enum.Material.Wood, false, true)
	end

	makePart(model, "Gakuzuka", Vector3.new(1.75, 3.8, 1.9), CFrame.new(0, 20.1, gz), darkTimber, Enum.Material.Wood, true, true)
	local plaqueFrame = makePart(model, "KonohaPlaqueFrame", Vector3.new(4.8, 5.5, 0.8), CFrame.new(0, 20.2, gz - 1.05), goldTrim, Enum.Material.Metal, false, true)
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
	local _ = plaqueFrame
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

	makePart(model, "WestAbutment", Vector3.new(6.8, 3.4, bridgeHalfWidth * 2 + 2.8), CFrame.new(121.2, -1.25, 0), stoneCol, Enum.Material.Cobblestone, true, true)
	makePart(model, "EastAbutment", Vector3.new(6.8, 3.4, bridgeHalfWidth * 2 + 2.8), CFrame.new(174.8, -1.25, 0), stoneCol, Enum.Material.Cobblestone, true, true)

	-- Pilares cravados no leito do rio (até Y = -9.5) apoiando todo o vão da ponte
	for pIdx, px in { 132, 142, 154, 164 } do
		local py = bridgeDeckY(px)
		for _, sz in { -bridgeHalfWidth + 0.65, bridgeHalfWidth - 0.65 } do
			local pHeight = py + 9.0
			makePart(model, string.format("RiverPier_%d_%d", pIdx, if sz < 0 then 1 else 2), Vector3.new(1.3, pHeight, 1.3), CFrame.new(px, py - 0.45 - pHeight * 0.5, sz), girderDark, Enum.Material.Wood, true, true)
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
				makeBeamPart(model, string.format("ArchBeam_%d_%d", i, math.floor(zOff)), Vector3.new(px, py - 0.6, zOff), Vector3.new(nx, ny - 0.6, zOff), 0.82, 0.92, girderDark, Enum.Material.Wood, true, true)
			end
			for _, sideZ in { -bridgeHalfWidth + 0.35, bridgeHalfWidth - 0.35 } do
				local sideTag = if sideZ < 0 then "N" else "S"
				makeBeamPart(model, string.format("RedRailTop_%s_%d", sideTag, i), Vector3.new(px, py + 3.2, sideZ), Vector3.new(nx, ny + 3.2, sideZ), 0.48, 0.44, vermilion, Enum.Material.Wood, true, true)
				makeBeamPart(model, string.format("RedRailMid_%s_%d", sideTag, i), Vector3.new(px, py + 1.65, sideZ), Vector3.new(nx, ny + 1.65, sideZ), 0.34, 0.3, railTrim, Enum.Material.Wood, false, true)
				makePart(model, string.format("BridgeBal_%s_%d", sideTag, i), Vector3.new(0.26, 3.2, 0.26), CFrame.new(px, py + 1.6, sideZ), vermilion, Enum.Material.Wood, false, true)
			end
		end
	end

	for nIdx, nx in { 123.8, 139.8, 156.2, 172.2 } do
		local ny = bridgeDeckY(nx)
		for _, sideZ in { -bridgeHalfWidth + 0.35, bridgeHalfWidth - 0.35 } do
			local pPos = Vector3.new(nx, ny + 2.0, sideZ)
			makePart(model, "BridgeNewel_" .. tostring(nIdx), Vector3.new(0.72, 4.1, 0.72), CFrame.new(pPos), vermilion, Enum.Material.Wood, true, true)
			makeCylinder(model, "GiboshiBase", 0.82, 0.26, CFrame.new(nx, ny + 4.15, sideZ), goldCol, Enum.Material.Metal, false, true, false)
			makePart(model, "GiboshiBody", Vector3.new(0.6, 0.6, 0.6), CFrame.new(nx, ny + 4.55, sideZ) * CFrame.Angles(0, math.rad(45), 0), goldCol, Enum.Material.Metal, false, true, false)
			makeWedge(model, "GiboshiTip", Vector3.new(0.45, 0.56, 0.45), CFrame.new(nx, ny + 5.08, sideZ) * CFrame.Angles(0, math.rad(45), 0), goldCol, Enum.Material.Metal, false, true, false)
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
	makePart(model, "PavilionPlinth", Vector3.new(13.5, 1.6, 12.5), CFrame.new(px, -0.4, pz), stone, Enum.Material.Cobblestone, true, true)
	for _, off in { Vector3.new(-5.2, 0, -4.6), Vector3.new(5.2, 0, -4.6), Vector3.new(-5.2, 0, 4.6), Vector3.new(5.2, 0, 4.6) } do
		makePart(model, "PavPost", Vector3.new(1.0, 11.2, 1.0), CFrame.new(px + off.X, 4.4, pz + off.Z), woodDark, Enum.Material.Wood, true, true)
	end
	makePart(model, "PavBench", Vector3.new(8.0, 0.5, 2.5), CFrame.new(px, 1.9, pz - 1.3), woodLight, Enum.Material.WoodPlanks, true, true)
	makePart(model, "PavBenchLegL", Vector3.new(0.6, 1.9, 2.1), CFrame.new(px - 3.0, 0.9, pz - 1.3), woodDark, Enum.Material.Wood, true, true)
	makePart(model, "PavBenchLegR", Vector3.new(0.6, 1.9, 2.1), CFrame.new(px + 3.0, 0.9, pz - 1.3), woodDark, Enum.Material.Wood, true, true)
	for s = 0, 3 do
		local rot = CFrame.new(px, 10.0, pz) * CFrame.Angles(0, math.rad(s * 90), 0)
		makeWedge(model, "PavRoof_" .. tostring(s), Vector3.new(15.6, 4.1, 7.8), rot * CFrame.new(0, 2.05, -3.9), roofCol, Enum.Material.Slate, true, true)
	end

	local nx, nz = -42, 108
	local nCF = CFrame.new(nx, 0, nz) * CFrame.Angles(0, math.rad(16), 0)
	makePart(model, "BoardPostL", Vector3.new(0.8, 10.8, 0.8), nCF * CFrame.new(-4.8, 3.8, 0), woodDark, Enum.Material.Wood, true, true)
	makePart(model, "BoardPostR", Vector3.new(0.8, 10.8, 0.8), nCF * CFrame.new(4.8, 3.8, 0), woodDark, Enum.Material.Wood, true, true)
	makePart(model, "BoardFootL", Vector3.new(1.45, 1.3, 1.45), nCF * CFrame.new(-4.8, -0.35, 0), stone, Enum.Material.Slate, true, true)
	makePart(model, "BoardFootR", Vector3.new(1.45, 1.3, 1.45), nCF * CFrame.new(4.8, -0.35, 0), stone, Enum.Material.Slate, true, true)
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
	txt.Text = "TRAINING GROUNDS #3\nTEST YOUR COMBAT SKILLS\nDESTRUCTIBLE TARGETS & POSTS"
	txt.TextColor3 = Color3.fromRGB(48, 36, 28)
	txt.Font = Enum.Font.GothamBold
	txt.TextScaled = true
	txt.Parent = bGui
end

-- =========================================================================
-- PROPS DE TREINO, DESTRUTÍVEIS, CERCAS E BARREIRA OCULTA CONTRA O VOID
-- =========================================================================

local function buildTrainingPropsAndBounds(propsFolder: Folder)
	local postsModel = Instance.new("Model")
	postsModel.Name = "ClassicTrainingPosts"
	postsModel.Parent = propsFolder

	-- 1. Três troncos clássicos de treinamento ao Norte com anéis, rachaduras, cordas e kunais
	for idx, px in { -10, 0, 10 } do
		local height = if idx == 2 then 10.6 else 9.6
		local pos = Vector3.new(px, height * 0.5 - 1.4, -114)
		makeCylinder(postsModel, "Post_" .. tostring(idx), 2.8, height, CFrame.new(pos), Color3.fromRGB(118, 78, 48), Enum.Material.Wood, true, true)
		makeCylinder(postsModel, "GrowthRingOuter_" .. tostring(idx), 2.4, 0.16, CFrame.new(px, height - 1.34, -114), Color3.fromRGB(194, 152, 102), Enum.Material.Wood, false, false, false)
		makeCylinder(postsModel, "GrowthRingInner_" .. tostring(idx), 1.3, 0.18, CFrame.new(px, height - 1.30, -114), Color3.fromRGB(148, 106, 66), Enum.Material.Wood, false, false, false)
		for c = 1, 3 do
			makeCylinder(postsModel, string.format("Rope_%d_%d", idx, c), 3.0, 0.28, CFrame.new(px, 3.6 + c * 0.34, -114), Color3.fromRGB(186, 158, 108), Enum.Material.Fabric, false, true, false)
		end
		makePart(postsModel, "SlashGouge_" .. tostring(idx), Vector3.new(0.24, 2.2, 0.32), CFrame.new(px + 0.65, 5.6, -112.9) * CFrame.Angles(0, 0, math.rad(16)), Color3.fromRGB(58, 38, 24), Enum.Material.Wood, false, false, false)
		local kPos = Vector3.new(px - 0.78, 6.2, -112.6)
		local kCF = CFrame.new(kPos) * CFrame.Angles(math.rad(-22), math.rad(14), math.rad(-18))
		makeWedge(postsModel, "KunaiBlade_" .. tostring(idx), Vector3.new(0.16, 0.5, 1.35), kCF, Color3.fromRGB(168, 176, 188), Enum.Material.Metal, false, true, false)
		makeCylinder(postsModel, "KunaiGrip_" .. tostring(idx), 0.18, 0.95, kCF * CFrame.new(0, 0, 0.95) * CFrame.Angles(math.rad(90), 0, 0), Color3.fromRGB(40, 42, 46), Enum.Material.Fabric, false, false, false)
	end

	-- 2. Esteiras de palha sob os 6 Training Dummies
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

	-- 3. Alvos de Shuriken destrutíveis sobre cavaletes com perna traseira fincada no chão
	local targetsModel = Instance.new("Model")
	targetsModel.Name = "ShurikenTargets"
	targetsModel.Parent = propsFolder

	local woodFrame = Color3.fromRGB(112, 74, 46)
	for idx, tz in { 40, 56, 72 } do
		local tPos = Vector3.new(-112, 0, tz)
		local cf = CFrame.new(tPos) * CFrame.Angles(0, math.rad(-90), 0)

		makeBeamPart(targetsModel, "EaselLegL_" .. tostring(idx), (cf * CFrame.new(-1.65, -1.4, -0.6)).Position, (cf * CFrame.new(-1.05, 7.6, 0.4)).Position, 0.44, 0.44, woodFrame, Enum.Material.Wood, true, true)
		makeBeamPart(targetsModel, "EaselLegR_" .. tostring(idx), (cf * CFrame.new(1.65, -1.4, -0.6)).Position, (cf * CFrame.new(1.05, 7.6, 0.4)).Position, 0.44, 0.44, woodFrame, Enum.Material.Wood, true, true)
		makeBeamPart(targetsModel, "EaselRearStrut_" .. tostring(idx), (cf * CFrame.new(0, -1.4, 2.95)).Position, (cf * CFrame.new(0, 7.1, 0.6)).Position, 0.46, 0.46, woodFrame, Enum.Material.Wood, true, true)
		makePart(targetsModel, "EaselLedge_" .. tostring(idx), Vector3.new(4.4, 0.44, 0.7), cf * CFrame.new(0, 2.7, -0.2), woodFrame, Enum.Material.Wood, true, true)

		local board = makeDestructiblePart(targetsModel, "ShurikenTarget_" .. tostring(idx), Vector3.new(4.5, 4.5, 0.7), cf * CFrame.new(0, 5.05, -0.15) * CFrame.Angles(math.rad(-8), 0, 0), Color3.fromRGB(224, 186, 134), Enum.Material.WoodPlanks, 1.5, 8)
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

	-- 4. Caixas de madeira e rochas destrutíveis espaçadas pela grande arena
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

	-- 5. Cerca de bambu na entrada Sul + barreira invisível atrás das árvores e montanhas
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
	local rxRadius, rzRadius = 216, 192
	local centerOff = Vector3.new(22, 0, -4)
	for i = 1, boundSegments do
		local a1 = (i / boundSegments) * math.pi * 2
		local a2 = ((i + 1) / boundSegments) * math.pi * 2
		local p1 = centerOff + Vector3.new(math.cos(a1) * rxRadius, 36, math.sin(a1) * rzRadius)
		local p2 = centerOff + Vector3.new(math.cos(a2) * rxRadius, 36, math.sin(a2) * rzRadius)
		local clip = makeBeamPart(fenceModel, "ValleyBound_" .. tostring(i), p1, p2, 5.0, 84.0, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, true, false)
		clip.Transparency = 1
		clip.CanQuery = false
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

	local lightingConfigFolder = Instance.new("Folder")
	lightingConfigFolder.Name = "LightingConfig"
	lightingConfigFolder.Parent = root

	configureLighting(lightingConfigFolder)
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
