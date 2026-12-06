--!strict

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local CharactersFolder = Shared:WaitForChild("Characters")
local AnimeAppearance = require(script.Parent:WaitForChild("AnimeAppearance"))

local COMBAT_CHAR_GROUP = "CombatCharacters"
pcall(function()
	PhysicsService:RegisterCollisionGroup(COMBAT_CHAR_GROUP)
	PhysicsService:CollisionGroupSetCollidable(COMBAT_CHAR_GROUP, COMBAT_CHAR_GROUP, false)
end)

local RigBuilder = {}

local playerDescriptionCache: { [number]: HumanoidDescription } = {}

local function applyStandardBattlegroundsScale(desc: HumanoidDescription)
	-- Escala padrão para dummies e fallback neutro sem UserId válido
	desc.BodyTypeScale = 0
	desc.ProportionScale = 0
	desc.HeightScale = 1
	desc.WidthScale = 1
	desc.DepthScale = 1
	desc.HeadScale = 1
end

local function copyDescriptionScales(src: HumanoidDescription, dst: HumanoidDescription)
	dst.BodyTypeScale = src.BodyTypeScale
	dst.ProportionScale = src.ProportionScale
	dst.HeightScale = src.HeightScale
	dst.WidthScale = src.WidthScale
	dst.DepthScale = src.DepthScale
	dst.HeadScale = src.HeadScale
end

local function copyDescriptionBodyParts(src: HumanoidDescription, dst: HumanoidDescription)
	if src.Head > 0 then
		dst.Head = src.Head
	end
	if src.Torso > 0 then
		dst.Torso = src.Torso
	end
	if src.RightArm > 0 then
		dst.RightArm = src.RightArm
	end
	if src.LeftArm > 0 then
		dst.LeftArm = src.LeftArm
	end
	if src.RightLeg > 0 then
		dst.RightLeg = src.RightLeg
	end
	if src.LeftLeg > 0 then
		dst.LeftLeg = src.LeftLeg
	end
end

local function buildNeutralR15Description(isDummy: boolean): HumanoidDescription
	local desc = Instance.new("HumanoidDescription")
	applyStandardBattlegroundsScale(desc)

	if isDummy then
		desc.HeadColor = Color3.fromRGB(232, 200, 155)
		desc.TorsoColor = Color3.fromRGB(165, 115, 70)
		desc.RightArmColor = Color3.fromRGB(220, 185, 140)
		desc.LeftArmColor = Color3.fromRGB(220, 185, 140)
		desc.RightLegColor = Color3.fromRGB(95, 95, 105)
		desc.LeftLegColor = Color3.fromRGB(95, 95, 105)
	else
		-- Visual neutro padrão Roblox para testes locais sem UserId válido
		local skinCol = Color3.fromRGB(235, 202, 168)
		local torsoCol = Color3.fromRGB(72, 116, 178)
		local legCol = Color3.fromRGB(58, 66, 82)
		desc.HeadColor = skinCol
		desc.RightArmColor = skinCol
		desc.LeftArmColor = skinCol
		desc.TorsoColor = torsoCol
		desc.RightLegColor = legCol
		desc.LeftLegColor = legCol
	end

	return desc
end

local function buildPlayerR15Description(player: Player): HumanoidDescription
	local userId = player.UserId
	if userId <= 0 then
		return buildNeutralR15Description(false)
	end

	local cached = playerDescriptionCache[userId]
	if not cached then
		local ok, loadedDesc = pcall(function()
			return Players:GetHumanoidDescriptionFromUserIdAsync(userId)
		end)
		if not ok then
			ok, loadedDesc = pcall(function()
				return (Players :: any):GetHumanoidDescriptionFromUserId(userId)
			end)
		end
		if ok and typeof(loadedDesc) == "Instance" and loadedDesc:IsA("HumanoidDescription") then
			cached = loadedDesc:Clone()
			playerDescriptionCache[userId] = cached
		end
	end

	if cached then
		return cached:Clone()
	end

	return buildNeutralR15Description(false)
end

local function configureCombatPart(part: BasePart, character: Model)
	part.CollisionGroup = COMBAT_CHAR_GROUP
	local inAccessory = part:FindFirstAncestorOfClass("Accessory") ~= nil
	if inAccessory or part.Name:find("Hitbox") ~= nil then
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum and part:IsDescendantOf(character) and part.Parent and part.Parent:IsA("Accessory") then
		part.CanCollide = false
	end
end

local function configureCombatRig(character: Model)
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") then
			configureCombatPart(desc, character)
		end
	end

	if not character:GetAttribute("CombatColHooked") then
		character:SetAttribute("CombatColHooked", true)
		character.DescendantAdded:Connect(function(inst: Instance)
			if inst:IsA("BasePart") then
				configureCombatPart(inst, character)
			end
		end)
	end
end

local function createFallbackR15(): Model
	local model = Instance.new("Model")

	local function makePart(name: string, size: Vector3, pos: Vector3, transparency: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Position = pos
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = (name == "LowerTorso" or name == "UpperTorso" or name == "Head")
		p.Transparency = transparency or 0
		p.Parent = model
		return p
	end

	local function link(name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = p0
		m.Part1 = p1
		m.C0 = c0
		m.C1 = c1
		m.Parent = p1
	end

	local root = makePart("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), 1)
	local lowerTorso = makePart("LowerTorso", Vector3.new(2, 0.4, 1), Vector3.new(0, 2.2, 0))
	local upperTorso = makePart("UpperTorso", Vector3.new(2, 1.6, 1), Vector3.new(0, 3.2, 0))
	local head = makePart("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 4.6, 0))

	local rUA = makePart("RightUpperArm", Vector3.new(1, 0.9, 1), Vector3.new(1.5, 3.55, 0))
	local rLA = makePart("RightLowerArm", Vector3.new(0.95, 0.8, 0.95), Vector3.new(1.5, 2.7, 0))
	local rH = makePart("RightHand", Vector3.new(0.9, 0.35, 0.9), Vector3.new(1.5, 2.15, 0))

	local lUA = makePart("LeftUpperArm", Vector3.new(1, 0.9, 1), Vector3.new(-1.5, 3.55, 0))
	local lLA = makePart("LeftLowerArm", Vector3.new(0.95, 0.8, 0.95), Vector3.new(-1.5, 2.7, 0))
	local lH = makePart("LeftHand", Vector3.new(0.9, 0.35, 0.9), Vector3.new(-1.5, 2.15, 0))

	local rUL = makePart("RightUpperLeg", Vector3.new(1, 0.9, 1), Vector3.new(0.5, 1.55, 0))
	local rLL = makePart("RightLowerLeg", Vector3.new(0.95, 0.85, 0.95), Vector3.new(0.5, 0.68, 0))
	local rF = makePart("RightFoot", Vector3.new(0.95, 0.3, 1.05), Vector3.new(0.5, 0.15, 0))

	local lUL = makePart("LeftUpperLeg", Vector3.new(1, 0.9, 1), Vector3.new(-0.5, 1.55, 0))
	local lLL = makePart("LeftLowerLeg", Vector3.new(0.95, 0.85, 0.95), Vector3.new(-0.5, 0.68, 0))
	local lF = makePart("LeftFoot", Vector3.new(0.95, 0.3, 1.05), Vector3.new(-0.5, 0.15, 0))

	link("Root", root, lowerTorso, CFrame.new(0, -0.8, 0), CFrame.new(0, 0, 0))
	link("Waist", lowerTorso, upperTorso, CFrame.new(0, 0.2, 0), CFrame.new(0, -0.8, 0))
	link("Neck", upperTorso, head, CFrame.new(0, 0.8, 0), CFrame.new(0, -0.6, 0))

	link("RightShoulder", upperTorso, rUA, CFrame.new(1.5, 0.6, 0), CFrame.new(0, 0.25, 0))
	link("RightElbow", rUA, rLA, CFrame.new(0, -0.45, 0), CFrame.new(0, 0.4, 0))
	link("RightWrist", rLA, rH, CFrame.new(0, -0.4, 0), CFrame.new(0, 0.175, 0))

	link("LeftShoulder", upperTorso, lUA, CFrame.new(-1.5, 0.6, 0), CFrame.new(0, 0.25, 0))
	link("LeftElbow", lUA, lLA, CFrame.new(0, -0.45, 0), CFrame.new(0, 0.4, 0))
	link("LeftWrist", lLA, lH, CFrame.new(0, -0.4, 0), CFrame.new(0, 0.175, 0))

	link("RightHip", lowerTorso, rUL, CFrame.new(0.5, -0.2, 0), CFrame.new(0, 0.45, 0))
	link("RightKnee", rUL, rLL, CFrame.new(0, -0.45, 0), CFrame.new(0, 0.425, 0))
	link("RightAnkle", rLL, rF, CFrame.new(0, -0.425, 0), CFrame.new(0, 0.15, 0))

	link("LeftHip", lowerTorso, lUL, CFrame.new(-0.5, -0.2, 0), CFrame.new(0, 0.45, 0))
	link("LeftKnee", lUL, lLL, CFrame.new(0, -0.45, 0), CFrame.new(0, 0.425, 0))
	link("LeftAnkle", lLL, lF, CFrame.new(0, -0.425, 0), CFrame.new(0, 0.15, 0))

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = 2.0
	humanoid.Parent = model
	model.PrimaryPart = root

	return model
end

local function createR15FromDescWithFallback(desc: HumanoidDescription): Model
	local ok, modelOrErr = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)

	if not ok or typeof(modelOrErr) ~= "Instance" or not modelOrErr:IsA("Model") then
		local coreDesc = Instance.new("HumanoidDescription")
		copyDescriptionScales(desc, coreDesc)
		copyDescriptionBodyParts(desc, coreDesc)
		coreDesc.HeadColor = desc.HeadColor
		coreDesc.TorsoColor = desc.TorsoColor
		coreDesc.RightArmColor = desc.RightArmColor
		coreDesc.LeftArmColor = desc.LeftArmColor
		coreDesc.RightLegColor = desc.RightLegColor
		coreDesc.LeftLegColor = desc.LeftLegColor
		coreDesc.Shirt = desc.Shirt
		coreDesc.Pants = desc.Pants
		coreDesc.GraphicTShirt = desc.GraphicTShirt
		coreDesc.Face = desc.Face
		coreDesc.HatAccessory = desc.HatAccessory
		coreDesc.HairAccessory = desc.HairAccessory
		coreDesc.FaceAccessory = desc.FaceAccessory
		coreDesc.NeckAccessory = desc.NeckAccessory
		coreDesc.ShouldersAccessory = desc.ShouldersAccessory
		coreDesc.FrontAccessory = desc.FrontAccessory
		coreDesc.BackAccessory = desc.BackAccessory
		coreDesc.WaistAccessory = desc.WaistAccessory
		if desc.MoodAnimation > 0 then
			coreDesc.MoodAnimation = desc.MoodAnimation
		end
		local okLayered, layeredEntries = pcall(function()
			return desc:GetAccessories(false)
		end)
		if okLayered and typeof(layeredEntries) == "table" and #layeredEntries > 0 then
			pcall(function()
				coreDesc:SetAccessories(layeredEntries, false)
			end)
		end

		ok, modelOrErr = pcall(function()
			return Players:CreateHumanoidModelFromDescription(coreDesc, Enum.HumanoidRigType.R15)
		end)
		if not ok or typeof(modelOrErr) ~= "Instance" or not modelOrErr:IsA("Model") then
			local minimalDesc = Instance.new("HumanoidDescription")
			copyDescriptionScales(desc, minimalDesc)
			copyDescriptionBodyParts(desc, minimalDesc)
			minimalDesc.HeadColor = desc.HeadColor
			minimalDesc.TorsoColor = desc.TorsoColor
			minimalDesc.RightArmColor = desc.RightArmColor
			minimalDesc.LeftArmColor = desc.LeftArmColor
			minimalDesc.RightLegColor = desc.RightLegColor
			minimalDesc.LeftLegColor = desc.LeftLegColor
			minimalDesc.Shirt = desc.Shirt
			minimalDesc.Pants = desc.Pants
			ok, modelOrErr = pcall(function()
				return Players:CreateHumanoidModelFromDescription(minimalDesc, Enum.HumanoidRigType.R15)
			end)
		end
	end

	if ok and typeof(modelOrErr) == "Instance" and modelOrErr:IsA("Model") then
		return modelOrErr
	end
	return createFallbackR15()
end

function RigBuilder.ClearPlayerCache(player: Player)
	if player.UserId > 0 then
		playerDescriptionCache[player.UserId] = nil
	end
end

function RigBuilder.CreateCharacterRig(player: Player?, characterId: string): Model
	local desc = if player
		then buildPlayerR15Description(player)
		else buildNeutralR15Description(characterId == "Dummy")
	local character = createR15FromDescWithFallback(desc)

	-- Remove qualquer script Animate padrão para não disputar com o animador customizado R15
	local defaultAnimate = character:FindFirstChild("Animate")
	if defaultAnimate then
		defaultAnimate:Destroy()
	end

	local targetMaxHealth = Constants.DefaultMaxHealth
	local configModule = CharactersFolder:FindFirstChild(characterId)
	if configModule and configModule:IsA("ModuleScript") then
		local config = require(configModule) :: any
		if config and typeof(config.MaxHealth) == "number" then
			targetMaxHealth = config.MaxHealth
		end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.MaxHealth = targetMaxHealth
		humanoid.Health = targetMaxHealth
		if not humanoid:FindFirstChildOfClass("Animator") then
			local anim = Instance.new("Animator")
			anim.Parent = humanoid
		end
	end

	character:SetAttribute("CharacterId", characterId)
	configureCombatRig(character)
	AnimeAppearance.Apply(character, characterId)
	character.Archivable = true
	return character
end

local function addStandDetailPart(
	parentPart: BasePart,
	model: Model,
	name: string,
	size: Vector3,
	localCF: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Transparency = transparency
	if shape then
		part.Shape = shape
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.CFrame = parentPart.CFrame * localCF
	part.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = parentPart
	weld.Part1 = part
	weld.Parent = part

	return part
end

local standPrewarmStarted = false

-- Pré-gera um Stand espiritual R15 puramente procedural (roxo astral + armadura geométrica, zero itens de catálogo)
function RigBuilder.PrewarmStandTemplates()
	if standPrewarmStarted then
		return
	end
	standPrewarmStarted = true

	local folder = ReplicatedStorage:FindFirstChild("StandTemplates")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "StandTemplates"
		folder.Parent = ReplicatedStorage
	end
	if folder:FindFirstChild("StarPlatinum") then
		return
	end

	local standBody = Color3.fromRGB(154, 108, 232)
	local standDark = Color3.fromRGB(76, 46, 152)
	local standArmor = Color3.fromRGB(118, 74, 212)
	local standGold = Color3.fromRGB(242, 198, 72)
	local standGlow = Color3.fromRGB(220, 178, 255)

	local desc = Instance.new("HumanoidDescription")
	desc.BodyTypeScale = 0
	desc.ProportionScale = 0
	desc.HeightScale = 1.12
	desc.WidthScale = 1.14
	desc.DepthScale = 1.12
	desc.HeadScale = 1.0
	desc.HeadColor = standBody
	desc.TorsoColor = standDark
	desc.RightArmColor = standBody
	desc.LeftArmColor = standBody
	desc.RightLegColor = standDark
	desc.LeftLegColor = standDark

	local standModel = createR15FromDescWithFallback(desc)
	standModel.Name = "StarPlatinum"

	for _, child in standModel:GetDescendants() do
		if child:IsA("LuaSourceContainer") then
			child:Destroy()
		end
	end

	local humanoid = standModel:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.BreakJointsOnDeath = false
		humanoid.PlatformStand = true
		humanoid.AutoRotate = false
		if not humanoid:FindFirstChildOfClass("Animator") then
			local anim = Instance.new("Animator")
			anim.Parent = humanoid
		end
	end

	local head = standModel:FindFirstChild("Head") :: BasePart?
	if head then
		for _, child in head:GetChildren() do
			if child:IsA("Decal") then
				child:Destroy()
			end
		end
		addStandDetailPart(head, standModel, "StandVisorBand", Vector3.new(1.24, 0.24, 0.86), CFrame.new(0, 0.14, -0.22), standDark, Enum.Material.SmoothPlastic, 0.16)
		addStandDetailPart(head, standModel, "StandEyeL", Vector3.new(0.24, 0.12, 0.10), CFrame.new(-0.24, 0.14, -0.63), standGold, Enum.Material.Neon, 0.05)
		addStandDetailPart(head, standModel, "StandEyeR", Vector3.new(0.24, 0.12, 0.10), CFrame.new(0.24, 0.14, -0.63), standGold, Enum.Material.Neon, 0.05)
		addStandDetailPart(head, standModel, "StandCrestCenter", Vector3.new(0.22, 0.56, 0.28), CFrame.new(0, 0.66, -0.44) * CFrame.Angles(math.rad(16), 0, 0), standGold, Enum.Material.Neon, 0.10)
		addStandDetailPart(head, standModel, "StandCrestBack", Vector3.new(0.92, 0.52, 0.88), CFrame.new(0, 0.34, 0.24) * CFrame.Angles(math.rad(-14), 0, 0), standArmor, Enum.Material.SmoothPlastic, 0.18)
	end

	local upperTorso = standModel:FindFirstChild("UpperTorso") :: BasePart?
	if upperTorso then
		addStandDetailPart(upperTorso, standModel, "StandChestArmor", Vector3.new(2.26, 1.32, 1.24), CFrame.new(0, 0.12, 0), standArmor, Enum.Material.SmoothPlastic, 0.18)
		addStandDetailPart(upperTorso, standModel, "StandCoreEmblem", Vector3.new(0.36, 0.36, 0.16), CFrame.new(0, 0.20, -0.62) * CFrame.Angles(0, 0, math.rad(45)), standGold, Enum.Material.Neon, 0.08)
		addStandDetailPart(upperTorso, standModel, "StandCollar", Vector3.new(1.52, 0.30, 1.26), CFrame.new(0, 0.78, 0.06), standGlow, Enum.Material.Neon, 0.24)
	end

	local lowerTorso = standModel:FindFirstChild("LowerTorso") :: BasePart?
	if lowerTorso then
		addStandDetailPart(lowerTorso, standModel, "StandBelt", Vector3.new(2.14, 0.38, 1.22), CFrame.identity, standGold, Enum.Material.SmoothPlastic, 0.16)
		addStandDetailPart(lowerTorso, standModel, "StandLoinFront", Vector3.new(0.76, 1.05, 0.18), CFrame.new(0, -0.52, -0.58) * CFrame.Angles(math.rad(8), 0, 0), standArmor, Enum.Material.SmoothPlastic, 0.22)
	end

	for _, side in { "Right", "Left" } do
		local sideSign = if side == "Right" then 1 else -1
		local ua = standModel:FindFirstChild(side .. "UpperArm") :: BasePart?
		local la = standModel:FindFirstChild(side .. "LowerArm") :: BasePart?
		local hand = standModel:FindFirstChild(side .. "Hand") :: BasePart?
		if ua then
			addStandDetailPart(ua, standModel, side .. "Pauldron", Vector3.new(1.24, 0.62, 1.26), CFrame.new(sideSign * 0.12, 0.26, 0) * CFrame.Angles(0, 0, math.rad(sideSign * -14)), standArmor, Enum.Material.SmoothPlastic, 0.18)
			addStandDetailPart(ua, standModel, side .. "PauldronRim", Vector3.new(1.28, 0.16, 1.30), CFrame.new(sideSign * 0.12, 0.02, 0) * CFrame.Angles(0, 0, math.rad(sideSign * -14)), standGold, Enum.Material.Neon, 0.12)
		end
		if la then
			addStandDetailPart(la, standModel, side .. "Gauntlet", Vector3.new(1.12, 0.86, 1.12), CFrame.identity, standArmor, Enum.Material.SmoothPlastic, 0.18)
		end
		if hand then
			addStandDetailPart(hand, standModel, side .. "KnuckleGlow", Vector3.new(0.98, 0.44, 0.98), CFrame.identity, standGlow, Enum.Material.Neon, 0.18)
		end
	end

	configureCombatRig(standModel)

	local root = standModel:FindFirstChild("HumanoidRootPart")
	for _, descObj in standModel:GetDescendants() do
		if descObj:IsA("BasePart") then
			descObj.CanCollide = false
			descObj.CanQuery = false
			descObj.CanTouch = false
			descObj.Massless = true
			descObj.CastShadow = false
			if descObj == root then
				descObj.Anchored = true
				descObj.Transparency = 1
			else
				descObj.Anchored = false
				if descObj.Parent == standModel and descObj.Transparency < 0.01 then
					descObj.Transparency = 0.14
				end
			end
		end
	end

	standModel.Archivable = true
	standModel.Parent = folder
end

return RigBuilder
