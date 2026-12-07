--!strict
-- VillageMap.luau
-- Orquestrador modular de engenharia 3D do mapa "Village" guiado exclusivamente por VillageLayout.luau:
--   1) VillageLayout       (fonte única da verdade de todas as coordenadas)
--   2) VillageTerrain      (vale orgânico multi-oitavas, praça R=52, 4 avenidas contínuas e rio real)
--   3) VillageMonument     (formação geológica integrada Z=-155..-195 + 5 rostos esculpidos na própria rocha)
--   4) VillageArchitecture (Mansão Heroica + 27 edificações + 2 pontes + Portão Sul)
--   5) VillagePowerGrid    (postes alinhados às calçadas + 3 cabos aéreos em Beam curvo por vão)
--   6) VillageProps        (8 grupos simétricos na praça, 14 cercas entre lotes, 2 quadros de avisos e destrutíveis)
--   7) VillageNature       (árvores estilizadas de 42 clusters achatados sem esferas + bosque de 22 árvores na crista)
--   8) VillageLighting     (iluminação anime equilibrada, ClockTime = 15.8, Bloom Threshold = 1.8)
--   9) Auditoria automática obrigatória no fim do Build()

local VillageSubmodules = script.Parent:WaitForChild("Village")
local VillageLayout = require(VillageSubmodules:WaitForChild("VillageLayout"))
local VillageLighting = require(VillageSubmodules:WaitForChild("VillageLighting"))
local VillageTerrain = require(VillageSubmodules:WaitForChild("VillageTerrain"))
local VillagePowerGrid = require(VillageSubmodules:WaitForChild("VillagePowerGrid"))
local VillageMonument = require(VillageSubmodules:WaitForChild("VillageMonument"))
local VillageArchitecture = require(VillageSubmodules:WaitForChild("VillageArchitecture"))
local VillageNature = require(VillageSubmodules:WaitForChild("VillageNature"))
local VillageProps = require(VillageSubmodules:WaitForChild("VillageProps"))

export type ArenaMapDefinition = {
	Id: string,
	UsesTerrain: boolean,
	SpawnPoints: { CFrame },
	IsInsideBounds: (pos: Vector3) -> boolean,
	Build: (arenaRoot: Model) -> (),
}

local VillageMap = {} :: ArenaMapDefinition
VillageMap.Id = "Village"
VillageMap.UsesTerrain = true

VillageMap.SpawnPoints = {
	CFrame.lookAt(Vector3.new(0, 4, 10), Vector3.new(0, 4, -20)),
	CFrame.lookAt(Vector3.new(-22, 4, 12), Vector3.new(0, 4, -12)),
	CFrame.lookAt(Vector3.new(22, 4, 12), Vector3.new(0, 4, -12)),
	CFrame.lookAt(Vector3.new(0, 4, 34), Vector3.new(0, 4, 0)),
	CFrame.lookAt(Vector3.new(-32, 4, 0), Vector3.new(0, 4, -16)),
	CFrame.lookAt(Vector3.new(32, 4, 0), Vector3.new(0, 4, -16)),
	CFrame.lookAt(Vector3.new(-24, 4, 26), Vector3.new(0, 4, 0)),
	CFrame.lookAt(Vector3.new(24, 4, 26), Vector3.new(0, 4, 0)),
}

local function closestHorizontalDistanceToOrigin(part: BasePart): number
	local half = part.Size * 0.5
	local localOrigin = part.CFrame:PointToObjectSpace(Vector3.new(0, part.Position.Y, 0))
	local clampedLocal = Vector3.new(
		math.clamp(localOrigin.X, -half.X, half.X),
		math.clamp(localOrigin.Y, -half.Y, half.Y),
		math.clamp(localOrigin.Z, -half.Z, half.Z)
	)
	local worldClosest = part.CFrame:PointToWorldSpace(clampedLocal)
	return Vector2.new(worldClosest.X, worldClosest.Z).Magnitude
end

local function runPostBuildAudit(arenaRoot: Model, archFolder: Folder, foliageFolder: Folder)
	local totalParts = 0
	local connectedBeams = 0
	local foliageBallCount = 0
	local combatRadiusViolations = 0
	local firstViolationName: string? = nil

	local freeRadius = VillageLayout.Plaza.FreeAuditRadius -- 50

	for _, desc in arenaRoot:GetDescendants() do
		if desc:IsA("BasePart") then
			totalParts += 1

			if desc:IsDescendantOf(foliageFolder) and desc:IsA("Part") and desc.Shape == Enum.PartType.Ball then
				foliageBallCount += 1
			end

			-- Ignora apenas lajes rasteiras de pavimentação no nível do chão (Y <= 0.22)
			local topY = desc.Position.Y + desc.Size.Y * 0.5
			if topY > 0.22 and desc.Transparency < 0.99 then
				local dist = closestHorizontalDistanceToOrigin(desc)
				if dist < freeRadius then
					combatRadiusViolations += 1
					if not firstViolationName then
						firstViolationName = string.format("%s (R=%.2f)", desc:GetFullName(), dist)
					end
				end
			end
		elseif desc:IsA("Beam") then
			if desc.Attachment0 ~= nil and desc.Attachment1 ~= nil then
				connectedBeams += 1
			end
		end
	end

	local builtHouses = 0
	if archFolder:FindFirstChild("CouncilMansion") then
		builtHouses += 1
	end
	local districts = archFolder:FindFirstChild("VillageDistricts")
	if districts then
		local bridgeIds: { [string]: boolean } = {}
		for _, b in VillageLayout.Bridges do
			bridgeIds[b.Id] = true
		end
		for _, child in districts:GetChildren() do
			if child:IsA("Model") and not bridgeIds[child.Name] then
				builtHouses += 1
			end
		end
	end

	print(
		string.format(
			"[VillageMap Audit] Peças totais: %d | Construções principais (Mansão + Casas/Lojas): %d | Cabos elétricos (Beams): %d | Esferas em Foliage: %d | Construções em R < %d: %d",
			totalParts,
			builtHouses,
			connectedBeams,
			foliageBallCount,
			freeRadius,
			combatRadiusViolations
		)
	)

	assert(
		foliageBallCount == 0,
		string.format("[VillageMap Audit] Violação: %d partes PartType.Ball encontradas dentro de Foliage!", foliageBallCount)
	)
	assert(
		combatRadiusViolations == 0,
		string.format(
			"[VillageMap Audit] Violação: %d construções dentro do raio livre de combate (R < %d)! Primeira: %s",
			combatRadiusViolations,
			freeRadius,
			firstViolationName or "N/A"
		)
	)
end

function VillageMap.IsInsideBounds(pos: Vector3): boolean
	if pos.Y < -14 then
		return false
	end
	local b = VillageLayout.ValleyBounds
	if math.abs(pos.X) > b.PlayableHalfX then
		return false
	end
	if pos.Z < b.PlayableMinZ or pos.Z > b.PlayableMaxZ then
		return false
	end
	return true
end

function VillageMap.Build(arenaRoot: Model)
	local archFolder = Instance.new("Folder")
	archFolder.Name = "Architecture"
	archFolder.Parent = arenaRoot

	local foliageFolder = Instance.new("Folder")
	foliageFolder.Name = "Foliage"
	foliageFolder.Parent = arenaRoot

	local propsFolder = Instance.new("Folder")
	propsFolder.Name = "Props"
	propsFolder.Parent = arenaRoot

	VillageLighting.Apply(arenaRoot)
	VillageTerrain.Build(archFolder)
	VillageMonument.Build(archFolder)
	VillageArchitecture.BuildCouncilMansion(archFolder, propsFolder)
	VillageArchitecture.BuildVillageHouses(archFolder, propsFolder)
	VillagePowerGrid.Build(propsFolder)
	VillageProps.Build(propsFolder)
	VillageNature.Build(foliageFolder)

	runPostBuildAudit(arenaRoot, archFolder, foliageFolder)
end

return VillageMap
