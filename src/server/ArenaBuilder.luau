--!strict

-- Construtor estático da Arena de Combate Anime (geometria ancorada, sem custo por frame e livre de obstáculos no centro).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local ServerModeConfig = require(Shared:WaitForChild("ServerModeConfig"))
local TrainingGroundsBuilder = require(script.Parent:WaitForChild("TrainingGroundsBuilder"))

local ArenaBuilder = {}

local function makeStaticPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean,
	castShadow: boolean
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
	p.CanQuery = canCollide
	p.CanTouch = false
	p.CastShadow = castShadow
	p.Locked = true
	p.Parent = parent
	return p
end

local function makeRing(parent: Instance, name: string, centerPos: Vector3, radius: number, segments: number, thickness: number, color: Color3, material: Enum.Material)
	for i = 1, segments do
		local a0 = ((i - 1) / segments) * math.pi * 2
		local a1 = (i / segments) * math.pi * 2
		local p0 = centerPos + Vector3.new(math.cos(a0) * radius, 0, math.sin(a0) * radius)
		local p1 = centerPos + Vector3.new(math.cos(a1) * radius, 0, math.sin(a1) * radius)
		local chord = (p1 - p0).Magnitude
		local mid = (p0 + p1) * 0.5
		makeStaticPart(
			parent,
			name .. "_" .. tostring(i),
			Vector3.new(thickness, 0.08, chord + 0.25),
			CFrame.lookAt(mid, p1),
			color,
			material,
			false,
			false
		)
	end
end

local function styleBaseplate(isTraining: boolean)
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		if isTraining then
			-- Training Grounds usa Workspace.Terrain organico com rio escavado; oculta o Baseplate para nao enterrar a agua
			baseplate.Transparency = 1
			baseplate.CanCollide = false
			baseplate.CanQuery = false
			baseplate.CanTouch = false
			baseplate.CastShadow = false
		else
			baseplate.Transparency = 0
			baseplate.CanCollide = true
			baseplate.CanQuery = true
			baseplate.CanTouch = true
			baseplate.CastShadow = true
			baseplate.Color = Color3.fromRGB(61, 64, 77)
			baseplate.Material = Enum.Material.SmoothPlastic
		end
	end

	if not isTraining then
		Workspace.Terrain:Clear()
		-- Terrain.Decoration exige permissao PluginOrOpenCloud em runtime; ignora com pcall para nao travar o boot
		pcall(function()
			Workspace.Terrain.Decoration = false
		end)
	end
end

function ArenaBuilder.Build(isTrainingOverride: boolean?)
	-- Mantém toda SpawnLocation intangível e invisível (evita degrau sólido e deslize no centro da arena)
	for _, obj in Workspace:GetDescendants() do
		if obj:IsA("SpawnLocation") then
			obj.Anchored = true
			obj.CanCollide = false
			obj.CanQuery = false
			obj.CanTouch = false
			obj.Transparency = 1
			for _, child in obj:GetDescendants() do
				if child:IsA("Decal") or child:IsA("Texture") then
					child.Transparency = 1
				end
			end
		end
	end

	local existingArena = Workspace:FindFirstChild("BattleArena")
	if existingArena then
		existingArena:Destroy()
	end
	local existingTraining = Workspace:FindFirstChild("TrainingGrounds")
	if existingTraining then
		existingTraining:Destroy()
	end

	local isTraining = if isTrainingOverride ~= nil
		then isTrainingOverride
		else ServerModeConfig.IsTrainingMode(Workspace)

	styleBaseplate(isTraining)
	if isTraining then
		local ok, err = xpcall(TrainingGroundsBuilder.Build, debug.traceback)
		if not ok then
			warn("[ArenaBuilder] Falha ao construir TrainingGrounds:", err)
			styleBaseplate(false)
		else
			return
		end
	end

	local arena = Instance.new("Model")
	arena.Name = "BattleArena"
	arena.Parent = Workspace

	-- Disco central estilizado de combate (plano no Y = 0.02 para não atrapalhar caminhada nem habilidades)
	local arenaFloor = makeStaticPart(
		arena,
		"MainDojoFloor",
		Vector3.new(0.18, 136, 136),
		CFrame.new(0, 0.02, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(44, 48, 60),
		Enum.Material.Slate,
		false,
		false
	)
	arenaFloor.Shape = Enum.PartType.Cylinder

	-- Medalhão central + linhas cruzadas de duelo estilo arena anime
	local centerCore = makeStaticPart(
		arena,
		"CenterArenaCore",
		Vector3.new(0.08, 18, 18),
		CFrame.new(0, 0.09, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(34, 38, 48),
		Enum.Material.SmoothPlastic,
		false,
		false
	)
	centerCore.Shape = Enum.PartType.Cylinder
	makeRing(arena, "CenterCrestRing", Vector3.new(0, 0.12, 0), 9.2, 20, 0.28, Color3.fromRGB(115, 126, 158), Enum.Material.SmoothPlastic)
	makeStaticPart(arena, "ArenaAxisNS", Vector3.new(0.32, 0.06, 128), CFrame.new(0, 0.10, 0), Color3.fromRGB(68, 74, 94), Enum.Material.SmoothPlastic, false, false)
	makeStaticPart(arena, "ArenaAxisEW", Vector3.new(128, 0.06, 0.32), CFrame.new(0, 0.10, 0), Color3.fromRGB(68, 74, 94), Enum.Material.SmoothPlastic, false, false)

	-- Anéis geométricos limpos e muro baixo chanfrado ao redor do perímetro (sem bloquear visão)
	makeRing(arena, "InnerDuelRing", Vector3.new(0, 0.12, 0), 26, 28, 0.55, Color3.fromRGB(98, 108, 134), Enum.Material.SmoothPlastic)
	makeRing(arena, "OuterArenaBorder", Vector3.new(0, 0.12, 0), 66, 36, 1.45, Color3.fromRGB(76, 82, 104), Enum.Material.Concrete)

	-- Parede ampla de impacto na parte norte da arena para testar colisões (ex: Rasengan) sem atrapalhar os dummies
	local impactWall = makeStaticPart(arena, "ImpactTestWall", Vector3.new(36, 16, 3.2), CFrame.new(0, 8, -44), Color3.fromRGB(48, 53, 68), Enum.Material.Concrete, true, true)
	impactWall.Name = "ImpactTestWall"
	makeStaticPart(arena, "ImpactWallCap", Vector3.new(37.4, 1.2, 4.0), CFrame.new(0, 16.4, -44), Color3.fromRGB(30, 34, 44), Enum.Material.Slate, true, false)
	makeStaticPart(arena, "ImpactWallBase", Vector3.new(37.4, 1.0, 4.2), CFrame.new(0, 0.5, -44), Color3.fromRGB(30, 34, 44), Enum.Material.Slate, true, false)
	makeStaticPart(arena, "ImpactWallTrim", Vector3.new(35.2, 0.45, 3.45), CFrame.new(0, 15.6, -44), Color3.fromRGB(55, 195, 255), Enum.Material.Neon, false, false)

	local wallSegs = 28
	local wallRadius = 68.2
	for i = 1, wallSegs do
		local a0 = ((i - 1) / wallSegs) * math.pi * 2
		local a1 = (i / wallSegs) * math.pi * 2
		local p0 = Vector3.new(math.cos(a0) * wallRadius, 1.1, math.sin(a0) * wallRadius)
		local p1 = Vector3.new(math.cos(a1) * wallRadius, 1.1, math.sin(a1) * wallRadius)
		local chord = (p1 - p0).Magnitude
		local mid = (p0 + p1) * 0.5
		makeStaticPart(arena, "PerimeterCurb_" .. tostring(i), Vector3.new(1.6, 2.2, chord + 0.35), CFrame.lookAt(mid, p1), Color3.fromRGB(32, 35, 44), Enum.Material.Slate, true, false)
	end

	-- Marcações discretas nas estações dos 4 Dummies de treino
	local dummyPads = {
		{ Pos = Vector3.new(0, 0.11, -18), Color = Color3.fromRGB(235, 195, 80) },
		{ Pos = Vector3.new(18, 0.11, -18), Color = Color3.fromRGB(225, 65, 75) },
		{ Pos = Vector3.new(-18, 0.11, -18), Color = Color3.fromRGB(75, 170, 245) },
		{ Pos = Vector3.new(0, 0.11, 18), Color = Color3.fromRGB(95, 235, 165) },
	}
	for idx, pad in dummyPads do
		local plate = makeStaticPart(
			arena,
			"DummyPad_" .. tostring(idx),
			Vector3.new(0.08, 6.2, 6.2),
			CFrame.new(pad.Pos) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(34, 38, 48),
			Enum.Material.SmoothPlastic,
			false,
			false
		)
		plate.Shape = Enum.PartType.Cylinder
		makeRing(arena, "DummyPadRing_" .. tostring(idx), pad.Pos + Vector3.new(0, 0.03, 0), 3.1, 12, 0.24, pad.Color, Enum.Material.Neon)
	end

	-- 8 Portais/Pilares estilo Anime Dojo ao redor da arena (bem afastados para nunca bloquear câmera ou lutas)
	local themeColors = {
		Color3.fromRGB(255, 130, 40),  -- Natsu
		Color3.fromRGB(55, 195, 255),  -- Yuji
		Color3.fromRGB(220, 38, 62),   -- Asta
	}
	local pillarCount = 8
	local pillarRadius = 75
	for i = 1, pillarCount do
		local angle = ((i - 1) / pillarCount) * math.pi * 2 + (math.pi / pillarCount)
		local px = math.cos(angle) * pillarRadius
		local pz = math.sin(angle) * pillarRadius
		local lookCenter = CFrame.lookAt(Vector3.new(px, 0, pz), Vector3.new(0, 0, 0))
		local accentCol = themeColors[((i - 1) % #themeColors) + 1]

		makeStaticPart(arena, "PillarBase_" .. tostring(i), Vector3.new(7.2, 2.0, 6.6), lookCenter * CFrame.new(0, 1.0, 0), Color3.fromRGB(30, 33, 42), Enum.Material.Slate, true, false)
		makeStaticPart(arena, "PillarShaft_" .. tostring(i), Vector3.new(4.2, 22, 4.0), lookCenter * CFrame.new(0, 13.0, 0), Color3.fromRGB(24, 27, 35), Enum.Material.SmoothPlastic, true, true)
		makeStaticPart(arena, "PillarCrossbar_" .. tostring(i), Vector3.new(11.4, 1.4, 2.2), lookCenter * CFrame.new(0, 19.6, 0), Color3.fromRGB(36, 40, 52), Enum.Material.Slate, true, false)
		makeStaticPart(arena, "PillarRoof_" .. tostring(i), Vector3.new(13.6, 1.8, 5.4), lookCenter * CFrame.new(0, 24.6, 0), Color3.fromRGB(22, 24, 32), Enum.Material.Slate, true, false)
		makeStaticPart(arena, "PillarRoofAccent_" .. tostring(i), Vector3.new(14.0, 0.35, 5.8), lookCenter * CFrame.new(0, 23.6, 0), accentCol, Enum.Material.Neon, false, false)
		makeStaticPart(arena, "PillarTrim_" .. tostring(i), Vector3.new(1.8, 17, 0.22), lookCenter * CFrame.new(0, 12.2, -2.04), accentCol, Enum.Material.Neon, false, false)
	end

	-- Estruturas destrutíveis de treino (JJS-style Voxel Carving): pilares, paredes, pavilhões verticais, lanternas e caixas
	local function makeDestructible(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, minVoxel: number?): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = cf
		part.Color = color
		part.Material = mat
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Anchored = true
		part.CanCollide = true
		part.CanQuery = true
		part.CanTouch = false
		part.CastShadow = true
		part.Locked = true
		part:SetAttribute("Destructible", true)
		part:SetAttribute("VoxelMinSize", minVoxel or 2.8)
		part.Parent = arena
		CollectionService:AddTag(part, Constants.Destruction.Tag)
		return part
	end

	local destructibleBlocks = {
		{ Name = "DestructiblePillar_W", Size = Vector3.new(8, 14, 8), Pos = Vector3.new(-34, 7.1, -18), Color = Color3.fromRGB(66, 70, 86), Mat = Enum.Material.Concrete },
		{ Name = "DestructiblePillar_E", Size = Vector3.new(8, 14, 8), Pos = Vector3.new(34, 7.1, -18), Color = Color3.fromRGB(66, 70, 86), Mat = Enum.Material.Concrete },
		{ Name = "DestructibleWall_SW", Size = Vector3.new(14, 10, 4.5), Pos = Vector3.new(-24, 5.1, 36), Color = Color3.fromRGB(58, 63, 78), Mat = Enum.Material.Slate },
		{ Name = "DestructibleWall_SE", Size = Vector3.new(14, 10, 4.5), Pos = Vector3.new(24, 5.1, 36), Color = Color3.fromRGB(58, 63, 78), Mat = Enum.Material.Slate },
	}
	for _, spec in destructibleBlocks do
		makeDestructible(spec.Name, spec.Size, CFrame.new(spec.Pos), spec.Color, spec.Mat, 2.8)
	end

	-- 2 Pavilhões Dojo elevados nas alas Leste/Oeste (permitem Wall-Hop para o telhado + colunas de madeira e teto destrutíveis)
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "W" else "E"
		local cx = side * 48
		local woodCol = Color3.fromRGB(116, 74, 46)
		local roofCol = Color3.fromRGB(40, 45, 60)
		for idx, off in {
			Vector3.new(-5.5, 5.1, -4.8),
			Vector3.new(5.5, 5.1, -4.8),
			Vector3.new(-5.5, 5.1, 4.8),
			Vector3.new(5.5, 5.1, 4.8),
		} do
			makeDestructible("DojoPavilionCol_" .. tag .. tostring(idx), Vector3.new(2.4, 10.0, 2.4), CFrame.new(cx + off.X, off.Y, off.Z), woodCol, Enum.Material.WoodPlanks, 2.4)
		end
		-- Parede traseira de madeira para facilitar Wall-Hop vertical suave
		makeDestructible("DojoPavilionScreen_" .. tag, Vector3.new(2.0, 10.0, 9.2), CFrame.new(cx + side * 5.2, 5.1, 0), Color3.fromRGB(136, 92, 58), Enum.Material.WoodPlanks, 2.6)
		makeDestructible("DojoPavilionRoof_" .. tag, Vector3.new(15.0, 1.8, 13.0), CFrame.new(cx, 11.0, 0), roofCol, Enum.Material.Slate, 3.2)
	end

	-- Caixas de madeira destrutíveis (quebram até com projéteis leves como Shuriken)
	local crateSpecs = {
		{ Pos = Vector3.new(0, 1.9, 38), Size = Vector3.new(3.6, 3.6, 3.6) },
		{ Pos = Vector3.new(3.9, 1.7, 38.4), Size = Vector3.new(3.2, 3.2, 3.2) },
		{ Pos = Vector3.new(-3.8, 1.7, 38.2), Size = Vector3.new(3.2, 3.2, 3.2) },
		{ Pos = Vector3.new(0, 5.1, 38.1), Size = Vector3.new(3.0, 2.8, 3.0) },
	}
	for idx, c in crateSpecs do
		makeDestructible("DojoWoodCrate_" .. tostring(idx), c.Size, CFrame.new(c.Pos) * CFrame.Angles(0, math.rad(idx * 14), 0), Color3.fromRGB(142, 96, 56), Enum.Material.WoodPlanks, 2.0)
	end

	-- Lanternas tradicionais Tōrō nas diagonais externas (pedra + vidro iluminado destrutível)
	for idx, lPos in {
		Vector3.new(-28, 0, -4),
		Vector3.new(28, 0, -4),
		Vector3.new(-38, 0, 28),
		Vector3.new(38, 0, 28),
	} do
		makeDestructible("DojoLanternBase_" .. tostring(idx), Vector3.new(2.6, 4.2, 2.6), CFrame.new(lPos + Vector3.new(0, 2.2, 0)), Color3.fromRGB(78, 84, 100), Enum.Material.Slate, 2.2)
		local glass = makeDestructible("DojoLanternGlass_" .. tostring(idx), Vector3.new(2.0, 2.2, 2.0), CFrame.new(lPos + Vector3.new(0, 5.4, 0)), Color3.fromRGB(255, 200, 115), Enum.Material.Glass, 1.8)
		glass.Transparency = 0.25
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 195, 110)
		light.Range = 14
		light.Brightness = 1.4
		light.Parent = glass
		makeDestructible("DojoLanternCap_" .. tostring(idx), Vector3.new(3.4, 1.0, 3.4), CFrame.new(lPos + Vector3.new(0, 7.0, 0)), Color3.fromRGB(52, 56, 70), Enum.Material.Slate, 2.2)
	end
end

return ArenaBuilder
