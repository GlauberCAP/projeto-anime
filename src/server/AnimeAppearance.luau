--!strict

-- Complementos de aparência:
-- • Dummies estilizados de treino
-- • Escamas neon no antebraço para Natsu (Dragon Force)
-- • Espada Matadora de Demônios (Danma) do Asta acoplada na mão direita com attachments para VFX

local AnimeAppearance = {}

local function addPart(
	parentPart: BasePart,
	character: Model,
	name: string,
	size: Vector3,
	localCF: CFrame,
	color: Color3,
	material: Enum.Material?,
	shape: Enum.PartType?,
	parentTarget: Instance?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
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
	part.Parent = parentTarget or character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = parentPart
	weld.Part1 = part
	weld.Parent = part

	return part
end

local function addWedge(
	parentPart: BasePart,
	parentTarget: Instance,
	name: string,
	size: Vector3,
	localCF: CFrame,
	color: Color3,
	material: Enum.Material?
): WedgePart
	local wedge = Instance.new("WedgePart")
	wedge.Name = name
	wedge.Size = size
	wedge.Color = color
	wedge.Material = material or Enum.Material.Metal
	wedge.TopSurface = Enum.SurfaceType.Smooth
	wedge.BottomSurface = Enum.SurfaceType.Smooth
	wedge.CanCollide = false
	wedge.CanQuery = false
	wedge.CanTouch = false
	wedge.Massless = true
	wedge.CastShadow = false
	wedge.CFrame = parentPart.CFrame * localCF
	wedge.Parent = parentTarget

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = parentPart
	weld.Part1 = wedge
	weld.Parent = wedge

	return wedge
end

local function applyDummyAppearance(character: Model)
	local head = character:FindFirstChild("Head") :: BasePart?
	local upperTorso = character:FindFirstChild("UpperTorso") :: BasePart?
	if head then
		for _, child in head:GetChildren() do
			if child:IsA("Decal") or child.Name == "AnimeFace" then
				child:Destroy()
			end
		end

		local gui = Instance.new("SurfaceGui")
		gui.Name = "AnimeFace"
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 120
		gui.LightInfluence = 0.7
		gui.Parent = head

		local visor = Instance.new("Frame")
		visor.AnchorPoint = Vector2.new(0.5, 0.5)
		visor.Position = UDim2.fromScale(0.5, 0.48)
		visor.Size = UDim2.fromScale(0.68, 0.16)
		visor.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
		visor.BorderSizePixel = 0
		visor.Parent = gui
		local vc = Instance.new("UICorner")
		vc.CornerRadius = UDim.new(0.3, 0)
		vc.Parent = visor

		for _, xPos in { 0.34, 0.66 } do
			local dot = Instance.new("Frame")
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.fromScale(xPos, 0.5)
			dot.Size = UDim2.fromScale(0.14, 0.42)
			dot.BackgroundColor3 = Color3.fromRGB(245, 200, 90)
			dot.BorderSizePixel = 0
			dot.Parent = visor
			local dc = Instance.new("UICorner")
			dc.CornerRadius = UDim.new(1, 0)
			dc.Parent = dot
		end
	end

	if upperTorso then
		addPart(upperTorso, character, "DummyArmor", Vector3.new(2.04, 1.42, 1.04), CFrame.identity, Color3.fromRGB(46, 50, 62))
		addPart(upperTorso, character, "DummyTargetOuter", Vector3.new(0.12, 0.72, 0.72), CFrame.new(0, 0.08, -0.52) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(235, 195, 80), Enum.Material.Neon, Enum.PartType.Cylinder)
		addPart(upperTorso, character, "DummyTargetInner", Vector3.new(0.14, 0.36, 0.36), CFrame.new(0, 0.08, -0.52) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(28, 32, 42), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	end
end

local function applyDragonForceScales(character: Model)
	local rLA = character:FindFirstChild("RightLowerArm") :: BasePart?
	local lLA = character:FindFirstChild("LeftLowerArm") :: BasePart?
	for _, limb in { rLA, lLA } do
		if limb then
			local side = if limb == rLA then 1 else -1
			for k = 1, 3 do
				addPart(
					limb,
					character,
					"DragonScale_" .. tostring(k),
					Vector3.new(0.16, 0.16, 0.16),
					CFrame.new(side * 0.48, 0.24 - k * 0.20, 0) * CFrame.Angles(0, 0, math.rad(45)),
					Color3.fromRGB(255, 115, 35),
					Enum.Material.Neon
				)
			end
		end
	end
end

-- Constrói a Espada Matadora de Demônios (Danma) na mão direita do Asta
local function applyAstaWeapon(character: Model, skinId: string?)
	local existingSword = character:FindFirstChild("DanmaSword")
	if existingSword then
		existingSword:Destroy()
	end

	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not hand then
		return
	end

	local isDevilUnion = skinId == "DevilUnion"
	local bladeDark = if isDevilUnion then Color3.fromRGB(16, 14, 20) else Color3.fromRGB(26, 26, 32)
	local bladeBevel = if isDevilUnion then Color3.fromRGB(38, 22, 28) else Color3.fromRGB(48, 48, 56)
	local guardMetal = Color3.fromRGB(20, 20, 25)
	local wrapColor = Color3.fromRGB(28, 24, 24)
	local veinColor = Color3.fromRGB(225, 28, 56)

	local swordModel = Instance.new("Model")
	swordModel.Name = "DanmaSword"
	swordModel.Parent = character

	local gripOffset = CFrame.new(0, -0.22, 0)

	-- Empunhadura enfaixada e pomo com argola
	addPart(hand, character, "Handle", Vector3.new(1.15, 0.20, 0.20), gripOffset * CFrame.new(0, 0, 0.08) * CFrame.Angles(0, math.rad(90), 0), wrapColor, Enum.Material.Fabric, Enum.PartType.Cylinder, swordModel)

	addPart(hand, character, "Pommel", Vector3.new(0.28, 0.34, 0.26), gripOffset * CFrame.new(0, 0, 0.72), guardMetal, Enum.Material.Metal, nil, swordModel)

	-- Guarda larga angular típica da Danma
	addPart(hand, character, "GuardCore", Vector3.new(0.32, 1.32, 0.28), gripOffset * CFrame.new(0, 0, -0.58), guardMetal, Enum.Material.Metal, nil, swordModel)
	addPart(hand, character, "GuardWingTop", Vector3.new(0.26, 0.34, 0.42), gripOffset * CFrame.new(0, 0.56, -0.68) * CFrame.Angles(math.rad(-25), 0, 0), guardMetal, Enum.Material.Metal, nil, swordModel)
	addPart(hand, character, "GuardWingBot", Vector3.new(0.26, 0.34, 0.42), gripOffset * CFrame.new(0, -0.56, -0.68) * CFrame.Angles(math.rad(25), 0, 0), guardMetal, Enum.Material.Metal, nil, swordModel)

	-- Lâmina colossal desgastada (corpo central + chanfro afiado + veios na União Demoníaca)
	local bladeMain = addPart(hand, character, "BladeBody", Vector3.new(0.14, 0.96, 3.85), gripOffset * CFrame.new(0, 0, -2.62), bladeDark, Enum.Material.Metal, nil, swordModel)
	addPart(hand, character, "BladeSpine", Vector3.new(0.18, 0.24, 3.95), gripOffset * CFrame.new(0, 0, -2.64), bladeBevel, Enum.Material.Metal, nil, swordModel)
	addPart(hand, character, "BladeEdgeTop", Vector3.new(0.07, 0.14, 3.85), gripOffset * CFrame.new(0, 0.52, -2.62), bladeBevel, Enum.Material.Metal, nil, swordModel)
	addPart(hand, character, "BladeEdgeBot", Vector3.new(0.07, 0.14, 3.85), gripOffset * CFrame.new(0, -0.52, -2.62), bladeBevel, Enum.Material.Metal, nil, swordModel)

	-- Ponta pontiaguda simétrica de espadão (-Z é a ponta, +Z é a base na lâmina)
	addWedge(hand, swordModel, "TipTop", Vector3.new(0.13, 0.55, 0.92), gripOffset * CFrame.new(0, 0.275, -5.00), bladeDark, Enum.Material.Metal)
	addWedge(hand, swordModel, "TipBot", Vector3.new(0.13, 0.55, 0.92), gripOffset * CFrame.new(0, -0.275, -5.00) * CFrame.Angles(0, 0, math.pi), bladeDark, Enum.Material.Metal)

	if isDevilUnion then
		addPart(hand, character, "AntiMagicCore", Vector3.new(0.17, 0.10, 3.70), gripOffset * CFrame.new(0, 0, -2.65), veinColor, Enum.Material.Neon, nil, swordModel)
		addPart(hand, character, "GuardCoreGlow", Vector3.new(0.35, 0.24, 0.18), gripOffset * CFrame.new(0, 0, -0.58), veinColor, Enum.Material.Neon, nil, swordModel)
	end

	-- Attachments na lâmina para o motor de VFX desenhar rastros reais da espada
	local baseAtt = Instance.new("Attachment")
	baseAtt.Name = "SwordBase"
	baseAtt.Position = Vector3.new(0, 0, 1.55)
	baseAtt.Parent = bladeMain

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "SwordTip"
	tipAtt.Position = Vector3.new(0, 0, -2.45)
	tipAtt.Parent = bladeMain
end

-- Constrói a Zanpakutou do Ichigo:
--   • Default ("Clássico - Início do Anime"): Zanpakutou gigante selada com guarda retangular bronze e cabo vermelho
--   • SoulSociety: Zangetsu Shikai (cutelo largo negro e prata com ponta contínua e cabo enfaixado branco)
--   • Bankai: Tensa Zangetsu (katana esguia inteira negra com guarda em cruz e corrente)
local function applyIchigoWeapon(character: Model, skinId: string?)
	local existingSword = character:FindFirstChild("ZangetsuSword")
	if existingSword then
		existingSword:Destroy()
	end

	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not hand then
		return
	end

	local swordModel = Instance.new("Model")
	swordModel.Name = "ZangetsuSword"
	swordModel.Parent = character

	local gripOffset = CFrame.new(0, -0.22, 0)
	local bladeMain: Part

	if skinId == "Bankai" then
		local blackMetal = Color3.fromRGB(16, 16, 22)
		local darkEdge = Color3.fromRGB(54, 58, 68)
		local crimsonWrap = Color3.fromRGB(145, 22, 34)

		addPart(hand, character, "Handle", Vector3.new(0.16, 0.16, 1.25), gripOffset * CFrame.new(0, 0, 0.18), crimsonWrap, Enum.Material.Fabric, nil, swordModel)
		addPart(hand, character, "GuardBarA", Vector3.new(0.95, 0.22, 0.12), gripOffset * CFrame.new(0, 0, -0.45), blackMetal, Enum.Material.Metal, nil, swordModel)
		addPart(hand, character, "GuardBarB", Vector3.new(0.22, 0.95, 0.12), gripOffset * CFrame.new(0, 0, -0.45), blackMetal, Enum.Material.Metal, nil, swordModel)
		addPart(hand, character, "ChainLink1", Vector3.new(0.10, 0.22, 0.10), gripOffset * CFrame.new(0, -0.22, 0.85) * CFrame.Angles(math.rad(25), 0, 0), blackMetal, Enum.Material.Metal, nil, swordModel)
		addPart(hand, character, "ChainLink2", Vector3.new(0.10, 0.22, 0.10), gripOffset * CFrame.new(0, -0.42, 0.92) * CFrame.Angles(math.rad(-20), 0, 0), blackMetal, Enum.Material.Metal, nil, swordModel)

		bladeMain = addPart(hand, character, "BladeBody", Vector3.new(0.09, 0.28, 4.45), gripOffset * CFrame.new(0, 0, -2.72), blackMetal, Enum.Material.Metal, nil, swordModel)
		addPart(hand, character, "BladeEdge", Vector3.new(0.06, 0.08, 4.45), gripOffset * CFrame.new(0, -0.16, -2.72), darkEdge, Enum.Material.Metal, nil, swordModel)
		addWedge(hand, swordModel, "BladeTip", Vector3.new(0.09, 0.36, 0.72), gripOffset * CFrame.new(0, -0.02, -5.30) * CFrame.Angles(0, 0, math.pi), blackMetal, Enum.Material.Metal)
	elseif skinId == "SoulSociety" then
		-- Zangetsu Shikai corrigida: dorso negro reto até a ponta + lâmina prateada em cunha contínua
		local spineDark = Color3.fromRGB(20, 22, 28)
		local silverEdge = Color3.fromRGB(216, 224, 238)
		local clothWhite = Color3.fromRGB(236, 238, 242)

		addPart(hand, character, "Handle", Vector3.new(0.18, 0.22, 1.35), gripOffset * CFrame.new(0, 0, 0.20), clothWhite, Enum.Material.Fabric, nil, swordModel)
		addPart(hand, character, "GuardWrap", Vector3.new(0.24, 0.44, 0.18), gripOffset * CFrame.new(0, -0.06, -0.48), clothWhite, Enum.Material.Fabric, nil, swordModel)
		addPart(hand, character, "Tassel", Vector3.new(0.10, 0.12, 0.65), gripOffset * CFrame.new(0, -0.14, 1.05) * CFrame.Angles(math.rad(16), 0, 0), clothWhite, Enum.Material.Fabric, nil, swordModel)

		bladeMain = addPart(hand, character, "BladeBody", Vector3.new(0.12, 0.48, 3.80), gripOffset * CFrame.new(0, 0.08, -2.42), spineDark, Enum.Material.Metal, nil, swordModel)
		addPart(hand, character, "BladeSilver", Vector3.new(0.10, 0.34, 3.80), gripOffset * CFrame.new(0, -0.32, -2.42), silverEdge, Enum.Material.Metal, nil, swordModel)
		-- Ponta contínua com dorso superior preto inclinando e fio inferior prateado acompanhando o corte
		addWedge(hand, swordModel, "TipSpine", Vector3.new(0.12, 0.48, 1.15), gripOffset * CFrame.new(0, 0.08, -4.895) * CFrame.Angles(0, 0, math.pi), spineDark, Enum.Material.Metal)
		addWedge(hand, swordModel, "TipEdge", Vector3.new(0.10, 0.36, 1.15), gripOffset * CFrame.new(0, -0.32, -4.895) * CFrame.Angles(0, 0, math.pi), silverEdge, Enum.Material.Metal)
	else
		-- Espada Clássica do Início do Anime: Katana gigante de Shinigami com guarda retangular bronze e detalhes vermelhos
		local hiltBlack = Color3.fromRGB(22, 22, 26)
		local crimsonWrap = Color3.fromRGB(168, 28, 36)
		local bronzeGold = Color3.fromRGB(184, 146, 72)
		local guardDark = Color3.fromRGB(32, 30, 34)
		local spineDark = Color3.fromRGB(28, 32, 42)
		local silverEdge = Color3.fromRGB(222, 230, 242)

		addPart(hand, character, "Handle", Vector3.new(0.17, 0.19, 1.32), gripOffset * CFrame.new(0, 0, 0.18), hiltBlack, Enum.Material.Fabric, nil, swordModel)
		addPart(hand, character, "HandleWrap", Vector3.new(0.185, 0.205, 0.86), gripOffset * CFrame.new(0, 0, 0.16), crimsonWrap, Enum.Material.Fabric, nil, swordModel)
		addPart(hand, character, "Pommel", Vector3.new(0.20, 0.22, 0.14), gripOffset * CFrame.new(0, 0, 0.88), bronzeGold, Enum.Material.Metal, nil, swordModel)
		addPart(hand, character, "HiltTassel", Vector3.new(0.08, 0.10, 0.56), gripOffset * CFrame.new(0, -0.14, 1.12) * CFrame.Angles(math.rad(18), 0, 0), crimsonWrap, Enum.Material.Fabric, nil, swordModel)

		-- Guarda (Tsuba) retangular clássica bronze e metal escuro + Habaki dourado
		addPart(hand, character, "GuardFrame", Vector3.new(0.46, 0.78, 0.12), gripOffset * CFrame.new(0, -0.02, -0.52), bronzeGold, Enum.Material.Metal, nil, swordModel)
		addPart(hand, character, "GuardInner", Vector3.new(0.36, 0.64, 0.14), gripOffset * CFrame.new(0, -0.02, -0.52), guardDark, Enum.Material.Metal, nil, swordModel)
		addPart(hand, character, "Habaki", Vector3.new(0.16, 0.44, 0.20), gripOffset * CFrame.new(0, -0.02, -0.66), bronzeGold, Enum.Material.Metal, nil, swordModel)

		-- Lâmina longa e imponente de katana gigante com dorso negro, fio prateado e kissaki pontiagudo
		bladeMain = addPart(hand, character, "BladeBody", Vector3.new(0.10, 0.26, 4.15), gripOffset * CFrame.new(0, 0.08, -2.82), spineDark, Enum.Material.Metal, nil, swordModel)
		addPart(hand, character, "BladeEdge", Vector3.new(0.07, 0.18, 4.15), gripOffset * CFrame.new(0, -0.14, -2.82), silverEdge, Enum.Material.Metal, nil, swordModel)
		addWedge(hand, swordModel, "TipSpine", Vector3.new(0.10, 0.26, 0.85), gripOffset * CFrame.new(0, 0.08, -5.32) * CFrame.Angles(0, 0, math.pi), spineDark, Enum.Material.Metal)
		addWedge(hand, swordModel, "TipEdge", Vector3.new(0.07, 0.18, 0.85), gripOffset * CFrame.new(0, -0.14, -5.32) * CFrame.Angles(0, 0, math.pi), silverEdge, Enum.Material.Metal)
	end

	local baseAtt = Instance.new("Attachment")
	baseAtt.Name = "SwordBase"
	baseAtt.Position = Vector3.new(0, 0, 1.65)
	baseAtt.Parent = bladeMain

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "SwordTip"
	tipAtt.Position = Vector3.new(0, 0, -2.55)
	tipAtt.Parent = bladeMain
end

function AnimeAppearance.Apply(character: Model, characterId: string, skinId: string?)
	if characterId == "Dummy" then
		applyDummyAppearance(character)
	elseif characterId == "Natsu" and skinId == "DragonForce" then
		applyDragonForceScales(character)
	elseif characterId == "Asta" then
		applyAstaWeapon(character, skinId)
	elseif characterId == "Ichigo" then
		applyIchigoWeapon(character, skinId)
	end
end

return AnimeAppearance
