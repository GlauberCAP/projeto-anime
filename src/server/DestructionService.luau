--!strict

-- Sistema modular de Destruição de Cenário inspirado em Jujutsu Shenanigans (JJS / Voxel Carving):
--   • Indexa automaticamente peças marcadas com CollectionService tag "Destructible" (ou atributo Destructible = true).
--   • Subdivide dinamicamente apenas a região atingida (octree/BSP iterativo com limite seguro de blocos),
--     preservando colisão real nos fragmentos restantes sem criar física pesada no servidor.
--   • Envia pacotes enxutos ("WorldDestruction") aos clientes para animar destroços 3D com o Object Pool do AnimeVFX.
--   • Regenera estruturas destruídas automaticamente após Constants.Destruction.RespawnDelay (ou atributo DestructionRespawn).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local CombatData = require(Shared:WaitForChild("CombatData"))
local ProgressionService = require(script.Parent:WaitForChild("ProgressionService"))

export type DebrisPayloadItem = {
	Pos: Vector3,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material,
	Vel: Vector3,
}

type SavedPartState = {
	Color: Color3,
	Material: Enum.Material,
	Transparency: number,
	CanCollide: boolean,
	CanQuery: boolean,
	CastShadow: boolean,
	Size: Vector3,
	CFrame: CFrame,
	Parent: Instance?,
}

type RootRecord = {
	Part: BasePart,
	Saved: SavedPartState,
	HP: number,
	MaxHP: number,
	MinTier: string,
	VoxelSize: number,
	RespawnDelay: number,
	Broken: boolean,
	Remnants: { BasePart },
	RespawnToken: number,
}

type VoxelBox = {
	Center: Vector3,
	Size: Vector3,
}

local DestructionService = {}

local DESTRUCTIBLE_TAG = Constants.Destruction.Tag
local rootRecords: { [BasePart]: RootRecord } = {}
local remnantToRoot: { [BasePart]: RootRecord } = {}
local activePieces: { BasePart } = {}
local lastImpactAtByRoot: { [RootRecord]: number } = {}
local cachedVfxRemote: RemoteEvent? = nil
local initialized = false

local function getVfxRemote(): RemoteEvent?
	if cachedVfxRemote and cachedVfxRemote.Parent then
		return cachedVfxRemote
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local found = remotes:FindFirstChild(Constants.Remotes.CombatVFX)
		if found and found:IsA("RemoteEvent") then
			cachedVfxRemote = found
			return found
		end
	end
	return nil
end

local function removeFromActivePieces(part: BasePart)
	local idx = table.find(activePieces, part)
	if idx then
		local n = #activePieces
		activePieces[idx] = activePieces[n]
		activePieces[n] = nil
	end
end

local function clearRemnants(rec: RootRecord)
	for _, rem in rec.Remnants do
		remnantToRoot[rem] = nil
		removeFromActivePieces(rem)
		if rem.Parent then
			rem:Destroy()
		end
	end
	table.clear(rec.Remnants)
end

local function restoreRootRecord(rec: RootRecord)
	rec.RespawnToken += 1
	clearRemnants(rec)

	local part = rec.Part
	if part.Parent then
		part.Size = rec.Saved.Size
		part.CFrame = rec.Saved.CFrame
		part.Color = rec.Saved.Color
		part.Material = rec.Saved.Material
		part.Transparency = rec.Saved.Transparency
		part.CanCollide = rec.Saved.CanCollide
		part.CanQuery = rec.Saved.CanQuery
		part.CastShadow = rec.Saved.CastShadow
		if not table.find(activePieces, part) then
			table.insert(activePieces, part)
		end
	end

	rec.Broken = false
	rec.HP = rec.MaxHP
end

local function scheduleRespawn(rec: RootRecord)
	if rec.RespawnDelay <= 0 then
		return
	end
	rec.RespawnToken += 1
	local myToken = rec.RespawnToken
	local delaySec = rec.RespawnDelay
	task.delay(delaySec, function()
		if rec.RespawnToken ~= myToken then
			return
		end
		if not rec.Part.Parent then
			rootRecords[rec.Part] = nil
			return
		end
		restoreRootRecord(rec)
		local remote = getVfxRemote()
		if remote then
			remote:FireAllClients("WorldRestore", {
				Position = rec.Part.Position,
				Size = rec.Saved.Size,
				Color = rec.Saved.Color,
			})
		end
	end)
end

local function registerPart(inst: Instance)
	if not inst:IsA("BasePart") or rootRecords[inst] or remnantToRoot[inst] then
		return
	end
	local hpAttr = inst:GetAttribute("DestructionHP")
	local maxHp = if typeof(hpAttr) == "number" and hpAttr > 0 then hpAttr else 1
	local minTierAttr = inst:GetAttribute("MinBreakTier")
	local minTier = if typeof(minTierAttr) == "string" then minTierAttr else CombatData.GetMaterialBreakTier(inst.Material)
	local voxelAttr = inst:GetAttribute("VoxelMinSize")
	local voxelSize = if typeof(voxelAttr) == "number" and voxelAttr >= 1.6
		then voxelAttr
		else Constants.Destruction.MinVoxelSize
	local respawnAttr = inst:GetAttribute("DestructionRespawn")
	local respawnDelay = if typeof(respawnAttr) == "number" and respawnAttr >= 0
		then respawnAttr
		else Constants.Destruction.RespawnDelay

	local rec: RootRecord = {
		Part = inst,
		Saved = {
			Color = inst.Color,
			Material = inst.Material,
			Transparency = inst.Transparency,
			CanCollide = inst.CanCollide,
			CanQuery = inst.CanQuery,
			CastShadow = inst.CastShadow,
			Size = inst.Size,
			CFrame = inst.CFrame,
			Parent = inst.Parent,
		},
		HP = maxHp,
		MaxHP = maxHp,
		MinTier = minTier,
		VoxelSize = voxelSize,
		RespawnDelay = respawnDelay,
		Broken = false,
		Remnants = {},
		RespawnToken = 0,
	}
	rootRecords[inst] = rec
	table.insert(activePieces, inst)

	inst.Destroying:Connect(function()
		clearRemnants(rec)
		removeFromActivePieces(inst)
		rootRecords[inst] = nil
		lastImpactAtByRoot[rec] = nil
	end)
end

local function isBlockPart(part: BasePart): boolean
	if not part:IsA("Part") then
		return false
	end
	return part.Shape == Enum.PartType.Block
end

-- Subdivisão iterativa estilo octree/BSP: corta apenas a zona próxima ao impacto e mantém o resto sólido
local function subdivideAndCarve(
	targetPart: BasePart,
	hitWorldPos: Vector3,
	radius: number,
	minVoxelSize: number,
	maxBlocks: number
): ({ VoxelBox }, { VoxelBox })
	local kept: { VoxelBox } = {}
	local broken: { VoxelBox } = {}

	if not isBlockPart(targetPart) then
		table.insert(broken, {
			Center = Vector3.zero,
			Size = targetPart.Size,
		})
		return kept, broken
	end

	local size = targetPart.Size
	if math.max(size.X, size.Y, size.Z) <= minVoxelSize * 1.15 then
		table.insert(broken, {
			Center = Vector3.zero,
			Size = size,
		})
		return kept, broken
	end

	local localHit = targetPart.CFrame:PointToObjectSpace(hitWorldPos)
	local stack: { VoxelBox } = {
		{
			Center = Vector3.zero,
			Size = size,
		},
	}
	local splitCount = 0

	while #stack > 0 do
		local n = #stack
		local box = stack[n]
		stack[n] = nil

		local half = box.Size * 0.5
		local minC = box.Center - half
		local maxC = box.Center + half

		local clamped = Vector3.new(
			math.clamp(localHit.X, minC.X, maxC.X),
			math.clamp(localHit.Y, minC.Y, maxC.Y),
			math.clamp(localHit.Z, minC.Z, maxC.Z)
		)
		local minDist = (localHit - clamped).Magnitude

		if minDist > radius then
			table.insert(kept, box)
			continue
		end

		local farX = math.max(math.abs(localHit.X - minC.X), math.abs(localHit.X - maxC.X))
		local farY = math.max(math.abs(localHit.Y - minC.Y), math.abs(localHit.Y - maxC.Y))
		local farZ = math.max(math.abs(localHit.Z - minC.Z), math.abs(localHit.Z - maxC.Z))
		local maxDist = Vector3.new(farX, farY, farZ).Magnitude

		if maxDist <= radius * 0.98 then
			table.insert(broken, box)
			continue
		end

		local maxAxisLen = math.max(box.Size.X, box.Size.Y, box.Size.Z)
		if maxAxisLen <= minVoxelSize or splitCount >= maxBlocks then
			if (localHit - box.Center).Magnitude <= radius * 0.92 then
				table.insert(broken, box)
			else
				table.insert(kept, box)
			end
			continue
		end

		splitCount += 1
		if box.Size.X >= box.Size.Y and box.Size.X >= box.Size.Z then
			local sx = box.Size.X * 0.5
			local offset = Vector3.new(sx * 0.5, 0, 0)
			local childSize = Vector3.new(sx, box.Size.Y, box.Size.Z)
			table.insert(stack, { Center = box.Center - offset, Size = childSize })
			table.insert(stack, { Center = box.Center + offset, Size = childSize })
		elseif box.Size.Y >= box.Size.X and box.Size.Y >= box.Size.Z then
			local sy = box.Size.Y * 0.5
			local offset = Vector3.new(0, sy * 0.5, 0)
			local childSize = Vector3.new(box.Size.X, sy, box.Size.Z)
			table.insert(stack, { Center = box.Center - offset, Size = childSize })
			table.insert(stack, { Center = box.Center + offset, Size = childSize })
		else
			local sz = box.Size.Z * 0.5
			local offset = Vector3.new(0, 0, sz * 0.5)
			local childSize = Vector3.new(box.Size.X, box.Size.Y, sz)
			table.insert(stack, { Center = box.Center - offset, Size = childSize })
			table.insert(stack, { Center = box.Center + offset, Size = childSize })
		end
	end

	return kept, broken
end

local function createRemnantPart(rec: RootRecord, template: BasePart, localBox: VoxelBox): Part
	local rem = Instance.new("Part")
	rem.Name = template.Name .. "_Chunk"
	rem.Size = localBox.Size
	rem.CFrame = template.CFrame * CFrame.new(localBox.Center)
	rem.Color = rec.Saved.Color
	rem.Material = rec.Saved.Material
	rem.Transparency = rec.Saved.Transparency
	rem.TopSurface = Enum.SurfaceType.Smooth
	rem.BottomSurface = Enum.SurfaceType.Smooth
	rem.Anchored = true
	rem.CanCollide = true
	rem.CanQuery = true
	rem.CanTouch = false
	rem.CastShadow = rec.Saved.CastShadow
	rem.Locked = true
	rem.Parent = template.Parent or Workspace

	remnantToRoot[rem] = rec
	table.insert(rec.Remnants, rem)
	table.insert(activePieces, rem)
	return rem
end

function DestructionService.Init()
	if initialized then
		return
	end
	initialized = true

	for _, inst in CollectionService:GetTagged(DESTRUCTIBLE_TAG) do
		registerPart(inst)
	end
	CollectionService:GetInstanceAddedSignal(DESTRUCTIBLE_TAG):Connect(function(inst: Instance)
		registerPart(inst)
	end)

	-- Descobre também peças já colocadas em Workspace que possuam atributo Destructible = true
	for _, desc in Workspace:GetDescendants() do
		if desc:IsA("BasePart") and desc:GetAttribute("Destructible") == true then
			registerPart(desc)
		end
	end
	Workspace.DescendantAdded:Connect(function(desc: Instance)
		if desc:IsA("BasePart") and desc:GetAttribute("Destructible") == true then
			registerPart(desc)
		end
	end)
end

function DestructionService.ResetAll()
	for _, rec in rootRecords do
		if rec.Broken then
			restoreRootRecord(rec)
		end
	end
end

function DestructionService.TriggerImpact(req: DestructionImpactRequest): number
	DestructionService.Init()

	local tier = req.Tier or "Heavy"
	local reqRank = CombatData.DestructionTierRank[tier] or 0
	if reqRank <= 0 then
		return 0
	end

	local radius = math.max(1.5, req.Radius)
	local power = math.max(12, req.Power)
	local hitPos = req.Position
	local baseDir = if req.Direction and req.Direction.Magnitude > 0.05
		then req.Direction.Unit
		elseif req.Normal and req.Normal.Magnitude > 0.05 then (-req.Normal.Unit)
		else Vector3.new(0, 1, 0)

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Include
	overlapParams.FilterDescendantsInstances = activePieces
	overlapParams.RespectCanCollide = false

	local hits = Workspace:GetPartBoundsInRadius(hitPos, radius + 1.5, overlapParams)
	if #hits == 0 then
		return 0
	end

	local now = os.clock()
	local debrisBatch: { DebrisPayloadItem } = {}
	local totalBrokenBlocks = 0
	local maxDebris = Constants.Destruction.MaxDebrisPerImpact
	local touchedRoots: { [RootRecord]: boolean } = {}

	for _, hitPart in hits do
		if not hitPart.Parent or not hitPart.CanCollide then
			continue
		end

		local rec = rootRecords[hitPart] or remnantToRoot[hitPart]
		if not rec then
			continue
		end

		local minRank = CombatData.DestructionTierRank[rec.MinTier] or 1
		if reqRank < minRank then
			continue
		end

		if not touchedRoots[rec] then
			touchedRoots[rec] = true
			if not req.IgnoreCooldown then
				local lastHit = lastImpactAtByRoot[rec] or 0
				if (now - lastHit) < Constants.Destruction.ImpactCooldown then
					continue
				end
			end
			lastImpactAtByRoot[rec] = now

			if not rec.Broken and rec.HP > 1 then
				local hpDmg = math.max(1, math.floor(power * 0.25))
				rec.HP -= hpDmg
				if rec.HP > 0 then
					continue
				end
			end
		end

		local kept, broken = subdivideAndCarve(
			hitPart,
			hitPos,
			radius,
			rec.VoxelSize,
			Constants.Destruction.MaxSubBlocksPerPart
		)
		if #broken == 0 then
			continue
		end

		totalBrokenBlocks += #broken

		-- Oculta a peça original ou remove o fragmento antigo substituindo apenas pelas partes intactas
		if hitPart == rec.Part then
			rec.Broken = true
			hitPart.Transparency = 1
			hitPart.CanCollide = false
			hitPart.CanQuery = false
			hitPart.CastShadow = false
			removeFromActivePieces(hitPart)
		else
			remnantToRoot[hitPart] = nil
			removeFromActivePieces(hitPart)
			local remIdx = table.find(rec.Remnants, hitPart)
			if remIdx then
				table.remove(rec.Remnants, remIdx)
			end
			hitPart:Destroy()
		end

		for _, remBox in kept do
			createRemnantPart(rec, hitPart, remBox)
		end

		for _, chunkBox in broken do
			if #debrisBatch >= maxDebris then
				break
			end
			local worldPos = hitPart.CFrame:PointToWorldSpace(chunkBox.Center)
			local radial = worldPos - hitPos
			local radialDir = if radial.Magnitude > 0.05 then radial.Unit else Vector3.new(math.random() - 0.5, 0.6, math.random() - 0.5).Unit
			local launchDir = (baseDir * 0.65 + radialDir * 0.85 + Vector3.new(0, 0.55, 0)).Unit
			local spd = power * (0.42 + math.random() * 0.45)

			-- Se um único bloco médio se estilhaça inteiro, divide visualmente em 3 pedaços menores no cliente
			local splitVisual = if math.max(chunkBox.Size.X, chunkBox.Size.Y, chunkBox.Size.Z) > 4.2 then 2 else 1
			for _ = 1, splitVisual do
				if #debrisBatch >= maxDebris then
					break
				end
				local visSize = if splitVisual > 1
					then chunkBox.Size * Vector3.new(0.58, 0.58, 0.58)
					else chunkBox.Size * Vector3.new(0.86, 0.86, 0.86)
				local jitter = Vector3.new((math.random() - 0.5) * 0.9, math.random() * 0.6, (math.random() - 0.5) * 0.9)
				table.insert(debrisBatch, {
					Pos = worldPos + jitter,
					Size = visSize,
					Color = rec.Saved.Color,
					Material = rec.Saved.Material,
					Vel = (launchDir + Vector3.new((math.random() - 0.5) * 0.45, math.random() * 0.35, (math.random() - 0.5) * 0.45)).Unit * spd,
				})
			end
		end

		scheduleRespawn(rec)
	end

	if #debrisBatch > 0 then
		local remote = req.VfxRemote or getVfxRemote()
		if remote then
			remote:FireAllClients("WorldDestruction", {
				Position = hitPos,
				Radius = radius,
				Power = power,
				Cause = req.Cause or "Impact",
				Chunks = debrisBatch,
			})
		end
	end

	if totalBrokenBlocks > 0 and req.Attacker then
		ProgressionService.RecordQuestAction(req.Attacker, "Destruction", totalBrokenBlocks)
	end

	return totalBrokenBlocks
end

function DestructionService.CanPartBreak(part: BasePart, reqTier: string?): boolean
	DestructionService.Init()
	local tier = reqTier or "None"
	local reqRank = CombatData.DestructionTierRank[tier] or 0
	if reqRank <= 0 then
		return false
	end
	local rec = rootRecords[part] or remnantToRoot[part]
	if not rec then
		return false
	end
	local minRank = CombatData.DestructionTierRank[rec.MinTier] or 2
	return reqRank >= minRank
end

function DestructionService.TryProjectileBreak(
	hitPart: BasePart,
	hitPos: Vector3,
	hitNormal: Vector3,
	dir: Vector3,
	opts: {
		Tier: string?,
		Radius: number,
		Power: number,
		Cause: string?,
		Attacker: Model?,
		VfxRemote: RemoteEvent?,
	}
): (boolean, number)
	local tier = opts.Tier or "None"
	if not DestructionService.CanPartBreak(hitPart, tier) then
		return false, 0
	end
	local broken = DestructionService.TriggerImpact({
		Position = hitPos,
		Normal = hitNormal,
		Direction = dir,
		Radius = opts.Radius,
		Power = opts.Power,
		Tier = tier :: CombatData.DestructionTier,
		Cause = opts.Cause,
		Attacker = opts.Attacker,
		VfxRemote = opts.VfxRemote,
		IgnoreCooldown = true,
	})
	return broken > 0, broken
end

function DestructionService.RestoreAll()
	DestructionService.Init()
	for part, rec in rootRecords do
		if not part.Parent then
			clearRemnants(rec)
			removeFromActivePieces(part)
			rootRecords[part] = nil
			lastImpactAtByRoot[rec] = nil
		elseif rec.Broken or #rec.Remnants > 0 or rec.HP < rec.MaxHP then
			restoreRootRecord(rec)
		end
	end
end

return DestructionService
