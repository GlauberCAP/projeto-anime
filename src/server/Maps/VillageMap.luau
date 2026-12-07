--!strict
-- VillageMap.luau
-- Orquestrador modular completo do mapa "Village" (~1040x920 studs jogáveis):
--   • Camada 1: VillageTerrain      (terreno orgânico, praça plana Y = 0, rio escavado, muro tradicional)
--   • Camada 2: VillageMonument     (montanha orgânica e 5 bustos esculpidos em relevo profundo)
--   • Camada 3: VillageArchitecture (Mansão do Conselho + 4 estilos de prédios 3D + 3 pontes curvas)
--   • Camada 4: VillageNature       (árvores/sakuras volumosas de 17 clusters, arbustos e rochas)
--   • Camada 5: VillageProps        (postes com fios em Beam, lanternas, quadros, cercas, bancos e caixas)
--   • Camada 6: VillageLighting     (iluminação cinematográfica anime de fim de tarde, ClockTime = 16.0)

local VillageSubmodules = script.Parent:WaitForChild("Village")
local VillageLighting = require(VillageSubmodules:WaitForChild("VillageLighting"))
local VillageTerrain = require(VillageSubmodules:WaitForChild("VillageTerrain"))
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
	CFrame.lookAt(Vector3.new(0, 4, 12), Vector3.new(0, 4, -20)),
	CFrame.lookAt(Vector3.new(-32, 4, 16), Vector3.new(0, 4, -12)),
	CFrame.lookAt(Vector3.new(32, 4, 16), Vector3.new(0, 4, -12)),
	CFrame.lookAt(Vector3.new(0, 4, 64), Vector3.new(0, 4, 0)),
	CFrame.lookAt(Vector3.new(-62, 4, 0), Vector3.new(0, 4, -18)),
	CFrame.lookAt(Vector3.new(62, 4, 0), Vector3.new(0, 4, -18)),
	CFrame.lookAt(Vector3.new(-46, 4, 48), Vector3.new(0, 4, 0)),
	CFrame.lookAt(Vector3.new(46, 4, 48), Vector3.new(0, 4, 0)),
}

function VillageMap.IsInsideBounds(pos: Vector3): boolean
	if pos.Y < -16 then
		return false
	end
	if math.abs(pos.X) > 504 then
		return false
	end
	if pos.Z < -374 or pos.Z > 474 then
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
	VillageTerrain.Build(archFolder, propsFolder)
	VillageMonument.Build(archFolder)
	VillageArchitecture.BuildCouncilMansion(archFolder, propsFolder)
	VillageArchitecture.BuildVillageHouses(archFolder, propsFolder)
	VillageNature.Build(foliageFolder)
	VillageProps.Build(propsFolder)
end

return VillageMap
