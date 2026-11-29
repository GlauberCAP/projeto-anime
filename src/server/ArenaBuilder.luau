--!strict

-- Construtor estático da Arena de Combate Anime (geometria ancorada, sem custo por frame e livre de obstáculos no centro).

local Workspace = game:GetService("Workspace")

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

function ArenaBuilder.Build()
	local existing = Workspace:FindFirstChild("BattleArena")
	if existing then
		existing:Destroy()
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
		Color3.fromRGB(48, 52, 64),
		Enum.Material.Slate,
		false,
		false
	)
	arenaFloor.Shape = Enum.PartType.Cylinder

	-- Anéis geométricos limpos no chão da arena
	makeRing(arena, "InnerDuelRing", Vector3.new(0, 0.12, 0), 26, 24, 0.55, Color3.fromRGB(94, 102, 126), Enum.Material.SmoothPlastic)
	makeRing(arena, "OuterArenaBorder", Vector3.new(0, 0.12, 0), 66, 32, 1.35, Color3.fromRGB(76, 82, 102), Enum.Material.Concrete)

	-- Marcações discretas nas estações dos 3 Dummies de treino
	local dummyPads = {
		{ Pos = Vector3.new(0, 0.11, -18), Color = Color3.fromRGB(235, 195, 80) },
		{ Pos = Vector3.new(18, 0.11, -18), Color = Color3.fromRGB(225, 65, 75) },
		{ Pos = Vector3.new(-18, 0.11, -18), Color = Color3.fromRGB(75, 170, 245) },
	}
	for idx, pad in dummyPads do
		local plate = makeStaticPart(
			arena,
			"DummyPad_" .. tostring(idx),
			Vector3.new(0.08, 6.2, 6.2),
			CFrame.new(pad.Pos) * CFrame.Angles(0, 0, math.rad(90)),
			Color3.fromRGB(36, 40, 50),
			Enum.Material.SmoothPlastic,
			false,
			false
		)
		plate.Shape = Enum.PartType.Cylinder
		makeRing(arena, "DummyPadRing_" .. tostring(idx), pad.Pos + Vector3.new(0, 0.03, 0), 3.1, 12, 0.22, pad.Color, Enum.Material.Neon)
	end

	-- 8 Pilares perimetrais estilo Anime Dojo ao redor da arena (bem afastados para nunca bloquear câmera ou lutas)
	local themeColors = {
		Color3.fromRGB(255, 130, 40),  -- Natsu
		Color3.fromRGB(55, 195, 255),  -- Yuji
		Color3.fromRGB(220, 38, 62),   -- Asta
	}
	local pillarCount = 8
	local pillarRadius = 74
	for i = 1, pillarCount do
		local angle = ((i - 1) / pillarCount) * math.pi * 2 + (math.pi / pillarCount)
		local px = math.cos(angle) * pillarRadius
		local pz = math.sin(angle) * pillarRadius
		local lookCenter = CFrame.lookAt(Vector3.new(px, 0, pz), Vector3.new(0, 0, 0))
		local accentCol = themeColors[((i - 1) % #themeColors) + 1]

		makeStaticPart(arena, "PillarBase_" .. tostring(i), Vector3.new(6.5, 1.8, 6.5), lookCenter * CFrame.new(0, 0.9, 0), Color3.fromRGB(34, 37, 46), Enum.Material.Slate, true, true)
		makeStaticPart(arena, "PillarShaft_" .. tostring(i), Vector3.new(3.8, 20, 3.8), lookCenter * CFrame.new(0, 11.8, 0), Color3.fromRGB(26, 28, 36), Enum.Material.SmoothPlastic, true, true)
		makeStaticPart(arena, "PillarCap_" .. tostring(i), Vector3.new(5.8, 1.6, 5.2), lookCenter * CFrame.new(0, 22.4, 0), Color3.fromRGB(38, 42, 54), Enum.Material.Slate, true, false)
		makeStaticPart(arena, "PillarTrim_" .. tostring(i), Vector3.new(2.2, 16, 0.22), lookCenter * CFrame.new(0, 11.8, -1.94), accentCol, Enum.Material.Neon, false, false)
	end
end

return ArenaBuilder
