--!strict

local AssetService = game:GetService("AssetService")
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

type LayeredAccessorySpec = {
	Id: number,
	Type: string,
	Order: number?,
	Puffiness: number?,
}

type SkinPreset = {
	Id: string,
	DisplayName: string,
	Colors: {
		Head: Color3,
		Torso: Color3,
		Arms: Color3,
		Legs: Color3,
	},
	ShirtId: number?,
	PantsId: number?,
	HeadId: number?,
	HeadBundleId: number?,
	MoodAnimationId: number?,
	HairOffset: Vector3?,
	HatOffset: Vector3?,
	Layered: { LayeredAccessorySpec }?,
	Accessories: {
		Hat: string?,
		Hair: string?,
		Face: string?,
		Neck: string?,
		Shoulders: string?,
		Front: string?,
		Back: string?,
		Waist: string?,
	}?,
}

type BundleHeadData = {
	Head: number,
	MoodAnimation: number,
	Accessories: { any },
}

local bundleHeadCache: { [number]: BundleHeadData } = {}
local skinSwapTokens: { [Model]: number } = {}

local LAYERED_TYPE_MAP: { [string]: Enum.AccessoryType } = {
	Jacket = Enum.AccessoryType.Jacket,
	Shirt = Enum.AccessoryType.Shirt,
	TShirt = Enum.AccessoryType.TShirt,
	Pants = Enum.AccessoryType.Pants,
	Shorts = Enum.AccessoryType.Shorts,
	Sweater = Enum.AccessoryType.Sweater,
	DressSkirt = Enum.AccessoryType.DressSkirt,
}

local function resolveBundleHeadData(bundleId: number, fallbackHeadId: number?, fallbackMoodId: number?): BundleHeadData
	local cached = bundleHeadCache[bundleId]
	if cached then
		return cached
	end

	local headId = fallbackHeadId or 0
	local moodId = fallbackMoodId or 0
	local accessories: { any } = {}

	local okBundle, details = pcall(function()
		return AssetService:GetBundleDetailsAsync(bundleId)
	end)
	if okBundle and typeof(details) == "table" and typeof(details.Items) == "table" then
		local outfitId: number? = nil
		for _, item in details.Items do
			if typeof(item) == "table" and item.Type == "UserOutfit" and typeof(item.Id) == "number" then
				outfitId = item.Id
				break
			end
		end
		if outfitId then
			local okOutfit, outfitDesc = pcall(function()
				return Players:GetHumanoidDescriptionFromOutfitIdAsync(outfitId)
			end)
			if not okOutfit then
				okOutfit, outfitDesc = pcall(function()
					return Players:GetHumanoidDescriptionFromOutfitId(outfitId)
				end)
			end
			if okOutfit and typeof(outfitDesc) == "Instance" and outfitDesc:IsA("HumanoidDescription") then
				if outfitDesc.Head > 0 then
					headId = outfitDesc.Head
				end
				if outfitDesc.MoodAnimation > 0 then
					moodId = outfitDesc.MoodAnimation
				end
				local okAcc, accList = pcall(function()
					return outfitDesc:GetAccessories(false)
				end)
				if okAcc and typeof(accList) == "table" then
					accessories = accList
				end
			end
		end
	end

	local resolved: BundleHeadData = {
		Head = headId,
		MoodAnimation = moodId,
		Accessories = accessories,
	}
	if resolved.Head > 0 then
		bundleHeadCache[bundleId] = resolved
	end
	return resolved
end

local function getCharacterSkin(characterId: string, skinId: string?): SkinPreset?
	local configModule = CharactersFolder:FindFirstChild(characterId)
	if not configModule or not configModule:IsA("ModuleScript") then
		return nil
	end
	local config = require(configModule) :: any
	if not config or not config.Skins then
		return nil
	end
	local targetId = skinId or "Default"
	return config.Skins[targetId] or config.Skins.Default
end

local function buildR15Description(_player: Player?, characterId: string, skinId: string?): HumanoidDescription
	local desc = Instance.new("HumanoidDescription")

	-- Proporções consistentes estilo Battlegrounds R15 (hitboxes e animações uniformes em todas as skins)
	desc.BodyTypeScale = 0
	desc.ProportionScale = 0
	desc.HeightScale = 1
	desc.WidthScale = 1
	desc.DepthScale = 1
	desc.HeadScale = 1

	local skin = getCharacterSkin(characterId, skinId)
	if skin then
		desc.HeadColor = skin.Colors.Head
		desc.TorsoColor = skin.Colors.Torso
		desc.RightArmColor = skin.Colors.Arms
		desc.LeftArmColor = skin.Colors.Arms
		desc.RightLegColor = skin.Colors.Legs
		desc.LeftLegColor = skin.Colors.Legs

		if skin.ShirtId and skin.ShirtId > 0 then
			desc.Shirt = skin.ShirtId
		end
		if skin.PantsId and skin.PantsId > 0 then
			desc.Pants = skin.PantsId
		end

		local combinedAccessories: { any } = {}
		if skin.HeadBundleId and skin.HeadBundleId > 0 then
			local bundleData = resolveBundleHeadData(skin.HeadBundleId, skin.HeadId, skin.MoodAnimationId)
			if bundleData.Head > 0 then
				desc.Head = bundleData.Head
			end
			if bundleData.MoodAnimation > 0 then
				desc.MoodAnimation = bundleData.MoodAnimation
			end
			for _, accEntry in bundleData.Accessories do
				table.insert(combinedAccessories, accEntry)
			end
		elseif skin.HeadId and skin.HeadId > 0 then
			desc.Head = skin.HeadId
			if skin.MoodAnimationId and skin.MoodAnimationId > 0 then
				desc.MoodAnimation = skin.MoodAnimationId
			end
		end

		local acc = skin.Accessories
		if acc then
			if acc.Hat and acc.Hat ~= "" then
				desc.HatAccessory = acc.Hat
			end
			if acc.Hair and acc.Hair ~= "" then
				desc.HairAccessory = acc.Hair
			end
			if acc.Face and acc.Face ~= "" then
				desc.FaceAccessory = acc.Face
			end
			if acc.Neck and acc.Neck ~= "" then
				desc.NeckAccessory = acc.Neck
			end
			if acc.Shoulders and acc.Shoulders ~= "" then
				desc.ShouldersAccessory = acc.Shoulders
			end
			if acc.Front and acc.Front ~= "" then
				desc.FrontAccessory = acc.Front
			end
			if acc.Back and acc.Back ~= "" then
				desc.BackAccessory = acc.Back
			end
			if acc.Waist and acc.Waist ~= "" then
				desc.WaistAccessory = acc.Waist
			end
		end

		-- Layered Clothing (Jacket, Pants, etc.) deforma nativamente com todas as articulações R15 sem atravessar o torso
		if skin.Layered and #skin.Layered > 0 then
			for index, item in skin.Layered do
				local accType = LAYERED_TYPE_MAP[item.Type]
				if accType and item.Id > 0 then
					table.insert(combinedAccessories, {
						AssetId = item.Id,
						AccessoryType = accType,
						IsLayered = true,
						Order = item.Order or index,
						Puffiness = item.Puffiness or 0.4,
					})
				end
			end
		end
		if #combinedAccessories > 0 then
			pcall(function()
				desc:SetAccessories(combinedAccessories, false)
			end)
		end
	end

	return desc
end

local function offsetAccessoryAttachment(accessory: Accessory, handle: BasePart, headPart: BasePart, offset: Vector3)
	-- Verifica Welds/Motor6Ds tanto no acessório quanto na Head do personagem
	local adjusted = false
	for _, holder in { accessory :: Instance, headPart :: Instance } do
		for _, child in holder:GetDescendants() do
			if child:IsA("Weld") or child:IsA("Motor6D") then
				if (child.Part0 == handle and child.Part1 == headPart) then
					child.C1 = CFrame.new(offset) * child.C1
					adjusted = true
				elseif (child.Part0 == headPart and child.Part1 == handle) then
					child.C0 = CFrame.new(offset) * child.C0
					adjusted = true
				end
			elseif child:IsA("RigidConstraint") then
				local a0 = child.Attachment0
				local a1 = child.Attachment1
				if a0 and a1 then
					if a0.Parent == headPart and a1:IsDescendantOf(accessory) then
						a1.CFrame = a1.CFrame * a0.CFrame:Inverse() * CFrame.new(-offset) * a0.CFrame
						adjusted = true
					elseif a1.Parent == headPart and a0:IsDescendantOf(accessory) then
						a0.CFrame = a0.CFrame * a1.CFrame:Inverse() * CFrame.new(-offset) * a1.CFrame
						adjusted = true
					end
				end
			end
		end
		if adjusted then
			break
		end
	end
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

local function applySkinVisualCleanup(
	character: Model,
	colors: { Head: Color3, Torso: Color3, Arms: Color3, Legs: Color3 },
	hideHeadForFace: boolean,
	hairOffset: Vector3?,
	hatOffset: Vector3?
)
	local bodyColors = character:FindFirstChildOfClass("BodyColors")
	if bodyColors then
		bodyColors.HeadColor3 = colors.Head
		bodyColors.TorsoColor3 = colors.Torso
		bodyColors.RightArmColor3 = colors.Arms
		bodyColors.LeftArmColor3 = colors.Arms
		bodyColors.RightLegColor3 = colors.Legs
		bodyColors.LeftLegColor3 = colors.Legs
	end

	local partColors: { [string]: Color3 } = {
		Head = colors.Head,
		LowerTorso = colors.Torso,
		UpperTorso = colors.Torso,
		RightUpperArm = colors.Arms,
		RightLowerArm = colors.Arms,
		RightHand = colors.Arms,
		LeftUpperArm = colors.Arms,
		LeftLowerArm = colors.Arms,
		LeftHand = colors.Arms,
		RightUpperLeg = colors.Legs,
		RightLowerLeg = colors.Legs,
		RightFoot = colors.Legs,
		LeftUpperLeg = colors.Legs,
		LeftLowerLeg = colors.Legs,
		LeftFoot = colors.Legs,
	}

	for partName, color in partColors do
		local part = character:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			part.Color = color
			part.Material = Enum.Material.SmoothPlastic
		end
	end

	-- Se a skin usa rosto 3D completo do catálogo (FaceAccessory), remove o decal padrão e oculta a Head interna
	-- para que bochechas/testa da Head R15 não atravessem o rosto anime; caso contrário, mantém Head visível (ex: DynamicHead)
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		if hideHeadForFace then
			local faceDecal = head:FindFirstChild("face")
			if faceDecal and faceDecal:IsA("Decal") then
				faceDecal:Destroy()
			end
			head.Transparency = 1
			head.CastShadow = false
		else
			head.Transparency = 0
			head.CastShadow = true
		end
	end

	local headPart = character:FindFirstChild("Head")
	local adjustedAccessories: { [Accessory]: boolean } = {}
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") then
			configureCombatPart(desc, character)
			if desc.Parent and desc.Parent:IsA("Accessory") then
				local accessory = desc.Parent :: Accessory
				if headPart and headPart:IsA("BasePart") and not adjustedAccessories[accessory] then
					local offset: Vector3? = nil
					if hairOffset and (accessory.AccessoryType == Enum.AccessoryType.Hair or desc:FindFirstChild("HairAttachment") ~= nil) then
						offset = hairOffset
					elseif hatOffset and (accessory.AccessoryType == Enum.AccessoryType.Hat or desc:FindFirstChild("HatAttachment") ~= nil) then
						offset = hatOffset
					end
					if offset then
						adjustedAccessories[accessory] = true
						offsetAccessoryAttachment(accessory, desc, headPart, offset)
					end
				end
			end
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

function RigBuilder.ApplySkinColors(character: Model, characterId: string, skinId: string?)
	local skin = getCharacterSkin(characterId, skinId)
	local colors = if skin
		then skin.Colors
		else {
			Head = Color3.fromRGB(232, 200, 155),
			Torso = Color3.fromRGB(165, 115, 70),
			Arms = Color3.fromRGB(220, 185, 140),
			Legs = Color3.fromRGB(95, 95, 105),
		}
	local hideHead = skin ~= nil and skin.Accessories ~= nil and skin.Accessories.Face ~= nil and skin.Accessories.Face ~= ""
	applySkinVisualCleanup(
		character,
		colors,
		hideHead,
		if skin then skin.HairOffset else nil,
		if skin then skin.HatOffset else nil
	)

	character:SetAttribute("CharacterId", characterId)
	character:SetAttribute("SkinId", if skin then skin.Id else "Default")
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
		coreDesc.BodyTypeScale = desc.BodyTypeScale
		coreDesc.ProportionScale = desc.ProportionScale
		coreDesc.HeightScale = desc.HeightScale
		coreDesc.WidthScale = desc.WidthScale
		coreDesc.DepthScale = desc.DepthScale
		coreDesc.HeadScale = desc.HeadScale
		coreDesc.HeadColor = desc.HeadColor
		coreDesc.TorsoColor = desc.TorsoColor
		coreDesc.RightArmColor = desc.RightArmColor
		coreDesc.LeftArmColor = desc.LeftArmColor
		coreDesc.RightLegColor = desc.RightLegColor
		coreDesc.LeftLegColor = desc.LeftLegColor
		coreDesc.Shirt = desc.Shirt
		coreDesc.Pants = desc.Pants
		coreDesc.HatAccessory = desc.HatAccessory
		coreDesc.HairAccessory = desc.HairAccessory
		coreDesc.FaceAccessory = desc.FaceAccessory
		if desc.Head > 0 then
			coreDesc.Head = desc.Head
		end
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
			minimalDesc.BodyTypeScale = desc.BodyTypeScale
			minimalDesc.ProportionScale = desc.ProportionScale
			minimalDesc.HeightScale = desc.HeightScale
			minimalDesc.WidthScale = desc.WidthScale
			minimalDesc.DepthScale = desc.DepthScale
			minimalDesc.HeadScale = desc.HeadScale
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

function RigBuilder.CreateCharacterRig(player: Player?, characterId: string, skinId: string?): Model
	local desc = buildR15Description(player, characterId, skinId)
	local character = createR15FromDescWithFallback(desc)

	-- Remove qualquer script Animate padrão para não disputar com o animador customizado
	local defaultAnimate = character:FindFirstChild("Animate")
	if defaultAnimate then
		defaultAnimate:Destroy()
	end

	-- Vida padrão de todo personagem/NPC/dummy é 100 (a menos que especificado na config)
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
	end

	RigBuilder.ApplySkinColors(character, characterId, skinId)
	AnimeAppearance.Apply(character, characterId, skinId)
	character.Archivable = true
	return character
end

function RigBuilder.SwapCharacterSkin(character: Model, characterId: string, skinId: string)
	if not character.Parent or not character:IsDescendantOf(game) then
		return
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	local skin = getCharacterSkin(characterId, skinId)
	if not skin then
		return
	end

	local token = (skinSwapTokens[character] or 0) + 1
	skinSwapTokens[character] = token
	if not character:GetAttribute("SkinSwapDestroyingHooked") then
		character:SetAttribute("SkinSwapDestroyingHooked", true)
		character.Destroying:Connect(function()
			skinSwapTokens[character] = nil
		end)
	end

	local desc = buildR15Description(nil, characterId, skin.Id)
	local ok = pcall(function()
		(hum :: any):ApplyDescriptionAsync(desc)
	end)
	if not ok then
		pcall(function()
			hum:ApplyDescription(desc)
		end)
	end

	if not character.Parent or skinSwapTokens[character] ~= token or hum.Health <= 0 then
		return
	end
	if character:GetAttribute("CharacterId") ~= characterId then
		return
	end

	local defaultAnimate = character:FindFirstChild("Animate")
	if defaultAnimate then
		defaultAnimate:Destroy()
	end

	RigBuilder.ApplySkinColors(character, characterId, skin.Id)
	AnimeAppearance.Apply(character, characterId, skin.Id)
end

local bundlePrewarmStarted = false

function RigBuilder.PrewarmBundleSkins()
	if bundlePrewarmStarted then
		return
	end
	bundlePrewarmStarted = true

	for _, mod in CharactersFolder:GetChildren() do
		if mod:IsA("ModuleScript") and mod.Name ~= "Classifications" and mod.Name ~= "init" then
			local ok, cfg = pcall(require, mod)
			if ok and typeof(cfg) == "table" and typeof(cfg.Skins) == "table" then
				for _, skin in cfg.Skins do
					if typeof(skin) == "table" and typeof(skin.HeadBundleId) == "number" and skin.HeadBundleId > 0 then
						pcall(resolveBundleHeadData, skin.HeadBundleId, skin.HeadId, skin.MoodAnimationId)
					end
				end
			end
		end
	end
end

local standPrewarmStarted = false

-- Pré-gera o modelo R15 do Stand Star Platinum usando peças completas do catálogo do Roblox
-- e o armazena em ReplicatedStorage/StandTemplates para clonagem instantânea no cliente.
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

	local standPurple = Color3.fromRGB(168, 158, 212)
	local desc = Instance.new("HumanoidDescription")
	desc.BodyTypeScale = 0
	desc.ProportionScale = 0
	desc.HeightScale = 1.12
	desc.WidthScale = 1.14
	desc.DepthScale = 1.12
	desc.HeadScale = 1.0
	desc.HeadColor = standPurple
	desc.TorsoColor = standPurple
	desc.RightArmColor = standPurple
	desc.LeftArmColor = standPurple
	desc.RightLegColor = standPurple
	desc.LeftLegColor = standPurple
	desc.Shirt = 115950745471142
	desc.Pants = 106965109287177
	desc.HairAccessory = "130685500504358"
	desc.FaceAccessory = "112706924151502,82744760679956"
	desc.NeckAccessory = "101326124255429"
	desc.ShouldersAccessory = "124304749353974,82679306599464,96823628982086,140702923943067"
	desc.WaistAccessory = "103316149282628"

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

	applySkinVisualCleanup(standModel, {
		Head = standPurple,
		Torso = standPurple,
		Arms = standPurple,
		Legs = standPurple,
	}, true, nil, nil)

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
			end
		end
	end

	standModel.Archivable = true
	standModel.Parent = folder
end

return RigBuilder
