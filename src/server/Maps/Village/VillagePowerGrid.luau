--!strict
-- VillagePowerGrid.luau
-- Rede elétrica aérea do mapa "Village" consumindo rotas exatas de VillageLayout.PowerGridChains:
--   • Postes alinhados exatamente à borda externa das calçadas das 4 avenidas (nunca soltos na grama).
--   • Base de concreto enterrada (-1.5..+0.8), poste de madeira escura afinando de 0.85 para 0.65 (altura 21),
--     2 travessas horizontais (Y = 17.5 e Y = 19.6, largura 4.8) com braçadeiras e mãos-francesas a 45°,
--     3 isoladores cerâmicos e transformador metálico em 1 a cada 3 postes.
--   • 3 Beams pretos finos (Width = 0.08, LightEmission = 0, Segments = 14) com catenária real entre postes consecutivos.

local VillageLayout = require(script.Parent:WaitForChild("VillageLayout"))

local VillagePowerGrid = {}

local PALETTE = {
	ConcreteBase = Color3.fromRGB(132, 134, 138),
	AgedWood = Color3.fromRGB(64, 44, 31),
	CrossarmWood = Color3.fromRGB(88, 60, 40),
	MetalBand = Color3.fromRGB(56, 60, 68),
	TransformerGrey = Color3.fromRGB(122, 128, 136),
	JunctionDark = Color3.fromRGB(72, 76, 84),
	CeramicLight = Color3.fromRGB(224, 228, 234),
	WireBlack = Color3.fromRGB(16, 16, 18),
}

type PoleNode = {
	Model: Model,
	Host: Part,
	Attachments: { Attachment },
}

local function makePart(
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

local function makeCylinder(
	parent: Instance,
	name: string,
	diameter: number,
	height: number,
	baseCF: CFrame,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean,
	castShadow: boolean
): Part
	local p = makePart(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		baseCF * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		canCollide,
		castShadow
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function makeCatenaryAttachment(host: Part, name: string, worldPos: Vector3): Attachment
	local att = Instance.new("Attachment")
	att.Name = name
	-- Eixo RightVector apontando estritamente para baixo (-Y) para que CurveSize0 > 0 e CurveSize1 < 0 gerem barriga natural para baixo
	att.WorldCFrame = CFrame.fromMatrix(worldPos, Vector3.new(0, -1, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, 1))
	att.Parent = host
	return att
end

local function buildPoleAtWaypoint(
	parent: Instance,
	name: string,
	pos: Vector3,
	tangentDir: Vector3,
	hasTransformer: boolean
): PoleNode
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent

	local flatDir = Vector3.new(tangentDir.X, 0, tangentDir.Z)
	if flatDir.Magnitude < 1e-4 then
		flatDir = Vector3.new(0, 0, -1)
	else
		flatDir = flatDir.Unit
	end
	local baseCF = CFrame.lookAt(Vector3.new(pos.X, 0, pos.Z), Vector3.new(pos.X, 0, pos.Z) + flatDir)

	-- 1) Base cilíndrica de concreto enterrada (Y = -1.5 até +0.8 -> altura = 2.3, centro Y = -0.35)
	makeCylinder(m, "ConcreteFooting", 1.12, 2.3, baseCF * CFrame.new(0, -0.35, 0), PALETTE.ConcreteBase, Enum.Material.Concrete, true, true)

	-- 2) Poste cilíndrico de madeira escura envelhecida (altura = 21 studs, afinando de 0.85 na base para 0.65 no topo)
	local lowerShaft = makeCylinder(m, "PoleLower", 0.85, 11.2, baseCF * CFrame.new(0, 5.6, 0), PALETTE.AgedWood, Enum.Material.Wood, true, true)
	local upperShaft = makeCylinder(m, "PoleUpper", 0.65, 10.2, baseCF * CFrame.new(0, 16.0, 0), PALETTE.AgedWood, Enum.Material.Wood, true, true)

	-- 3) Duas travessas horizontais (Y = 17.5 e Y = 19.6, largura = 4.8 studs) + braçadeiras metálicas + 2 mãos-francesas a 45°
	for idx, armY in { 17.5, 19.6 } do
		makePart(m, "Crossarm_" .. tostring(idx), Vector3.new(4.8, 0.36, 0.36), baseCF * CFrame.new(0, armY, -0.42), PALETTE.CrossarmWood, Enum.Material.Wood, false, true)
		makeCylinder(m, "CollarBand_" .. tostring(idx), 0.74, 0.24, baseCF * CFrame.new(0, armY, 0), PALETTE.MetalBand, Enum.Material.Metal, false, false)

		-- Duas mãos-francesas diagonais (45°) ligando o poste à travessa
		for _, side in { -1, 1 } do
			makePart(
				m,
				string.format("DiagBrace_%d_%d", idx, side),
				Vector3.new(1.55, 0.14, 0.14),
				baseCF * CFrame.new(side * 0.78, armY - 0.58, -0.38) * CFrame.Angles(0, 0, math.rad(side * -45)),
				PALETTE.MetalBand,
				Enum.Material.Metal,
				false,
				false
			)
		end
	end

	-- 4) Três isoladores cerâmicos pequenos sobre a travessa superior (Y = 19.6), cada um com Attachment
	local attachments: { Attachment } = {}
	for i, xOff in { -1.95, 0.0, 1.95 } do
		makeCylinder(m, "CeramicInsulator_" .. tostring(i), 0.28, 0.48, baseCF * CFrame.new(xOff, 20.0, -0.42), PALETTE.CeramicLight, Enum.Material.SmoothPlastic, false, false)
		local tipWorld = (baseCF * CFrame.new(xOff, 20.24, -0.42)).Position
		table.insert(attachments, makeCatenaryAttachment(upperShaft, "WireAtt_" .. tostring(i), tipWorld))
	end

	-- 5) Em 1 a cada 3 postes: transformador cilíndrico metálico cinza + suporte lateral + caixa de junção
	if hasTransformer then
		makePart(m, "TransformerBracket", Vector3.new(0.45, 1.6, 1.1), baseCF * CFrame.new(0, 14.8, 0.55), PALETTE.MetalBand, Enum.Material.Metal, false, false)
		makeCylinder(m, "TransformerDrum", 1.55, 2.5, baseCF * CFrame.new(0, 14.8, 1.18), PALETTE.TransformerGrey, Enum.Material.Metal, true, true)
		makeCylinder(m, "TransformerCap", 1.65, 0.22, baseCF * CFrame.new(0, 16.1, 1.18), PALETTE.MetalBand, Enum.Material.Metal, false, false)
		makePart(m, "JunctionBox", Vector3.new(0.75, 1.15, 0.55), baseCF * CFrame.new(0.48, 12.2, 0.2), PALETTE.JunctionDark, Enum.Material.Metal, false, true)
	end

	local _ = lowerShaft
	return {
		Model = m,
		Host = upperShaft,
		Attachments = attachments,
	}
end

local function connectPolePair(poleA: PoleNode, poleB: PoleNode)
	local dist = (poleA.Attachments[2].WorldPosition - poleB.Attachments[2].WorldPosition).Magnitude
	local sag = math.clamp(dist * 0.045, 0.9, 2.6)

	for w = 1, 3 do
		local beam = Instance.new("Beam")
		beam.Name = "OverheadWire_" .. tostring(w)
		beam.Attachment0 = poleA.Attachments[w]
		beam.Attachment1 = poleB.Attachments[w]
		beam.Width0 = 0.08
		beam.Width1 = 0.08
		beam.Color = ColorSequence.new(PALETTE.WireBlack)
		beam.Transparency = NumberSequence.new(0)
		beam.LightEmission = 0
		beam.LightInfluence = 0.35
		beam.Segments = 14
		beam.FaceCamera = true
		beam.CurveSize0 = sag
		beam.CurveSize1 = -sag
		beam.Parent = poleA.Host
	end
end

function VillagePowerGrid.BuildPowerLineChain(parent: Instance, chainName: string, waypoints: { Vector3 })
	if #waypoints == 0 then
		return
	end
	local chainFolder = Instance.new("Model")
	chainFolder.Name = chainName
	chainFolder.Parent = parent

	local poles: { PoleNode } = {}
	for i, wp in waypoints do
		local prevPt = if i > 1 then waypoints[i - 1] else wp
		local nextPt = if i < #waypoints then waypoints[i + 1] else wp
		local tangent = nextPt - prevPt
		if tangent.Magnitude < 1e-4 then
			tangent = Vector3.new(0, 0, -1)
		end
		local withTransformer = (i % 3 == 1)
		local node = buildPoleAtWaypoint(chainFolder, string.format("%s_Pole_%d", chainName, i), wp, tangent, withTransformer)
		table.insert(poles, node)
	end

	for i = 1, #poles - 1 do
		connectPolePair(poles[i], poles[i + 1])
	end
end

function VillagePowerGrid.Build(propsFolder: Folder)
	local gridModel = Instance.new("Model")
	gridModel.Name = "VillagePowerGrid"
	gridModel.Parent = propsFolder

	for idx, chain in VillageLayout.PowerGridChains do
		VillagePowerGrid.BuildPowerLineChain(gridModel, "PowerChain_" .. tostring(idx), chain)
	end
end

return VillagePowerGrid
