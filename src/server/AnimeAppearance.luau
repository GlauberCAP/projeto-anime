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

local function removeDragonForceScales(character: Model)
	for _, desc in character:GetChildren() do
		if desc:IsA("BasePart") and desc.Name:sub(1, 12) == "DragonScale_" then
			desc:Destroy()
		end
	end
end

local function applyDragonForceScales(character: Model)
	removeDragonForceScales(character)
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
local function applyAstaWeapon(character: Model, isAwakened: boolean?)
	local existingSword = character:FindFirstChild("DanmaSword")
	if existingSword then
		existingSword:Destroy()
	end

	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not hand then
		return
	end

	local isDevilUnion = isAwakened == true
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
--   • Base (Shikai): Zangetsu enorme em "triângulo" sem guarda, cabo branco enfaixado e faixa longa
--   • Awakened (Bankai): Tensa Zangetsu (katana esguia inteira negra com guarda em cruz e corrente)
local function applyIchigoWeapon(character: Model, isBankai: boolean?)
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
	local bladeMain: BasePart

	if isBankai == true then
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
	else
		-- Zangetsu Shikai fiel ao modelo 96956157887189 com ZERO Z-fighting:
		-- banda preta (dorso) e banda cinza/aço (fio) ficam em faixas Y completamente separadas
		-- (sem partes cinzas escondidas dentro do preto) e cada estágio usa afinamento distal em X
		-- para que nenhuma face lateral de segmentos vizinhos compartilhe o mesmo plano.
		local spineDark = Color3.fromRGB(11, 11, 15)
		local steelBevel = Color3.fromRGB(124, 130, 138)
		local steelRazor = Color3.fromRGB(178, 185, 194)
		local wrapCloth = Color3.fromRGB(158, 155, 146)
		local wrapDark = Color3.fromRGB(24, 24, 29)

		-- Cabo fino cinza-linho alinhado ao dorso (+Y = 0.03) com alargamento na espiga e faixas em X sem sobreposição plana
		addPart(hand, character, "Handle", Vector3.new(0.122, 0.148, 1.28), gripOffset * CFrame.new(0, 0.03, 0.10), wrapCloth, Enum.Material.Fabric, nil, swordModel)
		addPart(hand, character, "PommelCap", Vector3.new(0.128, 0.156, 0.045), gripOffset * CFrame.new(0, 0.03, 0.74), wrapDark, Enum.Material.Metal, nil, swordModel)
		for idx = 1, 8 do
			local zWrap = -0.44 + (idx - 1) * 0.16
			addPart(
				hand,
				character,
				"WrapX_" .. tostring(idx) .. "A",
				Vector3.new(0.129, 0.156, 0.022),
				gripOffset * CFrame.new(0, 0.03, zWrap) * CFrame.Angles(math.rad(27), 0, 0),
				wrapDark,
				Enum.Material.Fabric,
				nil,
				swordModel
			)
			addPart(
				hand,
				character,
				"WrapX_" .. tostring(idx) .. "B",
				Vector3.new(0.134, 0.156, 0.022),
				gripOffset * CFrame.new(0, 0.03, zWrap) * CFrame.Angles(math.rad(-27), 0, 0),
				wrapDark,
				Enum.Material.Fabric,
				nil,
				swordModel
			)
		end

		-- Espiga alargada (tang) e garganta côncava em U (choil): preto no topo e aço cinza só na faixa inferior do calcanhar
		addPart(hand, character, "TangFlareCloth", Vector3.new(0.126, 0.13, 0.24), gripOffset * CFrame.new(0, 0.02, -0.58) * CFrame.Angles(math.rad(-14), 0, 0), wrapCloth, Enum.Material.Fabric, nil, swordModel)
		addPart(hand, character, "TangNeckSpine", Vector3.new(0.144, 0.21, 0.56), gripOffset * CFrame.new(0, -0.005, -0.88), spineDark, Enum.Material.Metal, nil, swordModel)
		addWedge(hand, swordModel, "HeelBlackCore", Vector3.new(0.140, 0.37, 0.24), gripOffset * CFrame.new(0, -0.295, -1.04) * CFrame.Angles(0, math.pi, 0), spineDark, Enum.Material.Metal)
		addWedge(hand, swordModel, "HeelSteelTalon", Vector3.new(0.086, 0.46, 0.30), gripOffset * CFrame.new(0, -0.71, -1.01) * CFrame.Angles(0, math.pi, 0), steelBevel, Enum.Material.Metal)

		-- Curva em arco elegante (6 segmentos contínuos + ponta pontiaguda) espelhando a silhueta de 96956157887189
		local nodes = {
			{ z = -1.16, top = 0.10, bot = -0.94 },
			{ z = -2.02, top = 0.13, bot = -0.86 },
			{ z = -2.90, top = 0.19, bot = -0.72 },
			{ z = -3.78, top = 0.28, bot = -0.51 },
			{ z = -4.64, top = 0.40, bot = -0.22 },
			{ z = -5.44, top = 0.55, bot = 0.15 },
		}

		local spineRatio = 0.56
		for i = 1, #nodes - 1 do
			local a = nodes[i]
			local b = nodes[i + 1]
			local dz = a.z - b.z

			local aSplit = a.top - (a.top - a.bot) * spineRatio
			local bSplit = b.top - (b.top - b.bot) * spineRatio

			-- 1) Faixa EXCLUSIVAMENTE preta (dorso): vai do topo `top` até a linha divisória `split`
			local dySpine = b.top - a.top
			local spineAngle = math.atan2(dySpine, dz)
			local segLen = math.sqrt(dz * dz + dySpine * dySpine) + 0.015
			local spineCF = gripOffset * CFrame.new(0, (a.top + b.top) * 0.5, (a.z + b.z) * 0.5) * CFrame.Angles(spineAngle, 0, 0)

			local cosSpine = math.cos(spineAngle)
			local sp0 = (a.top - aSplit) * cosSpine
			local sp1 = (b.top - bSplit) * cosSpine
			local dsp = math.max(0.012, sp0 - sp1)

			-- Afinamento distal em X por segmento elimina qualquer Z-fighting nas junções da curva
			local spineThick = 0.136 - (i - 1) * 0.008
			addPart(hand, character, "SpineRect_" .. tostring(i), Vector3.new(spineThick, sp1, segLen), spineCF * CFrame.new(0, -sp1 * 0.5, 0), spineDark, Enum.Material.Metal, nil, swordModel)
			addWedge(hand, swordModel, "SpineTaper_" .. tostring(i), Vector3.new(spineThick - 0.002, dsp, segLen), spineCF * CFrame.new(0, -(sp1 + dsp * 0.5), 0) * CFrame.Angles(0, 0, math.pi), spineDark, Enum.Material.Metal)

			-- 2) Faixa EXCLUSIVAMENTE cinza/aço (bisel + fio): começa exatamente em `split`, zero sobreposição no preto
			local dySplit = bSplit - aSplit
			local splitAngle = math.atan2(dySplit, dz)
			local steelLen = math.sqrt(dz * dz + dySplit * dySplit) + 0.015
			local steelCF = gripOffset * CFrame.new(0, (aSplit + bSplit) * 0.5, (a.z + b.z) * 0.5) * CFrame.Angles(splitAngle, 0, 0)

			local cosSplit = math.cos(splitAngle)
			local st0 = (aSplit - a.bot) * cosSplit
			local st1 = (bSplit - b.bot) * cosSplit
			local dst = math.max(0.012, st0 - st1)

			local bevelThick = 0.082 - (i - 1) * 0.006
			addPart(hand, character, "SteelRect_" .. tostring(i), Vector3.new(bevelThick, st1, steelLen), steelCF * CFrame.new(0, -st1 * 0.5, 0), steelBevel, Enum.Material.Metal, nil, swordModel)
			addWedge(hand, swordModel, "SteelTaper_" .. tostring(i), Vector3.new(bevelThick - 0.002, dst, steelLen), steelCF * CFrame.new(0, -(st1 + dst * 0.5), 0) * CFrame.Angles(0, 0, math.pi), steelBevel, Enum.Material.Metal)

			-- Fio externo afiado (aço claro levemente deslocado fora do bisel principal, nunca coplanar)
			local dyEdge = b.bot - a.bot
			local edgeAngle = math.atan2(dyEdge, dz)
			local edgeLen = math.sqrt(dz * dz + dyEdge * dyEdge) + 0.015
			local edgeCF = gripOffset * CFrame.new(0, (a.bot + b.bot) * 0.5 - 0.015, (a.z + b.z) * 0.5) * CFrame.Angles(edgeAngle, 0, 0)
			addPart(hand, character, "SteelRazorRim_" .. tostring(i), Vector3.new(0.032 - (i - 1) * 0.003, 0.042, edgeLen), edgeCF, steelRazor, Enum.Material.Metal, nil, swordModel)
		end

		-- Estágio final até a ponta curva pontiaguda (z = -5.44 .. -6.46, top = +0.76), também com bandas preta e cinza separadas
		local lastNode = nodes[#nodes]
		local tipZ = -6.46
		local tipTop = 0.76
		local dzTip = lastNode.z - tipZ
		local dyTipSpine = tipTop - lastNode.top
		local tipAngle = math.atan2(dyTipSpine, dzTip)
		local tipLen = math.sqrt(dzTip * dzTip + dyTipSpine * dyTipSpine) + 0.015
		local tipCF = gripOffset * CFrame.new(0, (lastNode.top + tipTop) * 0.5, (lastNode.z + tipZ) * 0.5) * CFrame.Angles(tipAngle, 0, 0)

		local lastSplit = lastNode.top - (lastNode.top - lastNode.bot) * spineRatio
		local tipSpW = (lastNode.top - lastSplit) * math.cos(tipAngle)
		addWedge(hand, swordModel, "TipSpineWedge", Vector3.new(0.094, tipSpW, tipLen), tipCF * CFrame.new(0, -tipSpW * 0.5, 0) * CFrame.Angles(0, 0, math.pi), spineDark, Enum.Material.Metal)

		local dyTipSplit = tipTop - lastSplit
		local tipSteelAngle = math.atan2(dyTipSplit, dzTip)
		local tipSteelLen = math.sqrt(dzTip * dzTip + dyTipSplit * dyTipSplit) + 0.015
		local tipStW = (lastSplit - lastNode.bot) * math.cos(tipSteelAngle)
		local tipSteelCF = gripOffset * CFrame.new(0, (lastSplit + tipTop) * 0.5, (lastNode.z + tipZ) * 0.5) * CFrame.Angles(tipSteelAngle, 0, 0)
		addWedge(hand, swordModel, "TipSteelWedge", Vector3.new(0.052, tipStW, tipSteelLen), tipSteelCF * CFrame.new(0, -tipStW * 0.5, 0) * CFrame.Angles(0, 0, math.pi), steelBevel, Enum.Material.Metal)

		-- Carrier invisível `BladeBody` para os rastros `SwordBase`/`SwordTip` em `IchigoVFX`
		bladeMain = addPart(hand, character, "BladeBody", Vector3.new(0.05, 0.05, 5.28), gripOffset * CFrame.new(0, -0.02, -3.80), spineDark, Enum.Material.Metal, nil, swordModel)
		bladeMain.Transparency = 1
		bladeMain.CastShadow = false
	end

	local halfLen = bladeMain.Size.Z * 0.48
	local baseAtt = Instance.new("Attachment")
	baseAtt.Name = "SwordBase"
	baseAtt.Position = if isBankai == true then Vector3.new(0, 0, halfLen) else Vector3.new(0, -0.45, halfLen)
	baseAtt.Parent = bladeMain

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "SwordTip"
	tipAtt.Position = if isBankai == true then Vector3.new(0, 0, -halfLen) else Vector3.new(0, 0.72, -halfLen)
	tipAtt.Parent = bladeMain
end

function AnimeAppearance.SetAwakened(character: Model, characterId: string, isAwakened: boolean)
	if characterId == "Natsu" then
		if isAwakened then
			applyDragonForceScales(character)
		else
			removeDragonForceScales(character)
		end
	elseif characterId == "Asta" then
		applyAstaWeapon(character, isAwakened)
	elseif characterId == "Ichigo" then
		applyIchigoWeapon(character, isAwakened)
	end
end

function AnimeAppearance.Apply(character: Model, characterId: string)
	if characterId == "Dummy" then
		applyDummyAppearance(character)
	elseif characterId == "Asta" then
		applyAstaWeapon(character, false)
	elseif characterId == "Ichigo" then
		applyIchigoWeapon(character, false)
	end
end

return AnimeAppearance
