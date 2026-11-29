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
--   • Default / SoulSociety / HollowMask: Zangetsu enorme em "triângulo" sem guarda, cabo branco enfaixado e faixa longa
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
	local bladeMain: BasePart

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
	baseAtt.Position = if skinId == "Bankai" then Vector3.new(0, 0, halfLen) else Vector3.new(0, -0.45, halfLen)
	baseAtt.Parent = bladeMain

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "SwordTip"
	tipAtt.Position = if skinId == "Bankai" then Vector3.new(0, 0, -halfLen) else Vector3.new(0, 0.72, -halfLen)
	tipAtt.Parent = bladeMain
end

local function addAnimeFace(
	head: BasePart,
	irisColor: Color3,
	hasLeftEyeScar: boolean,
	seriousBrow: boolean,
	smileWidth: number?
)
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
	gui.LightInfluence = 0.65
	gui.Parent = head

	for idx, xPos in { 0.32, 0.68 } do
		local side = if idx == 1 then -1 else 1
		local eyeWhite = Instance.new("Frame")
		eyeWhite.AnchorPoint = Vector2.new(0.5, 0.5)
		eyeWhite.Position = UDim2.fromScale(xPos, 0.48)
		eyeWhite.Size = UDim2.fromScale(0.18, 0.16)
		eyeWhite.BackgroundColor3 = Color3.fromRGB(248, 250, 255)
		eyeWhite.BorderSizePixel = 0
		eyeWhite.Parent = gui
		local ec = Instance.new("UICorner")
		ec.CornerRadius = UDim.new(0.28, 0)
		ec.Parent = eyeWhite

		local iris = Instance.new("Frame")
		iris.AnchorPoint = Vector2.new(0.5, 0.5)
		iris.Position = UDim2.fromScale(0.5, 0.54)
		iris.Size = UDim2.fromScale(0.62, 0.72)
		iris.BackgroundColor3 = irisColor
		iris.BorderSizePixel = 0
		iris.Parent = eyeWhite
		local ic = Instance.new("UICorner")
		ic.CornerRadius = UDim.new(1, 0)
		ic.Parent = iris

		local pupil = Instance.new("Frame")
		pupil.AnchorPoint = Vector2.new(0.5, 0.5)
		pupil.Position = UDim2.fromScale(0.5, 0.52)
		pupil.Size = UDim2.fromScale(0.52, 0.52)
		pupil.BackgroundColor3 = Color3.fromRGB(16, 16, 22)
		pupil.BorderSizePixel = 0
		pupil.Parent = iris
		local pc = Instance.new("UICorner")
		pc.CornerRadius = UDim.new(1, 0)
		pc.Parent = pupil

		local brow = Instance.new("Frame")
		brow.AnchorPoint = Vector2.new(0.5, 0.5)
		brow.Position = UDim2.fromScale(xPos, if seriousBrow then 0.36 else 0.35)
		brow.Size = UDim2.fromScale(0.22, 0.045)
		brow.Rotation = if seriousBrow then (side * -14) else (side * -6)
		brow.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
		brow.BorderSizePixel = 0
		brow.Parent = gui
	end

	if hasLeftEyeScar then
		local scar = Instance.new("Frame")
		scar.AnchorPoint = Vector2.new(0.5, 0.5)
		scar.Position = UDim2.fromScale(0.32, 0.63)
		scar.Size = UDim2.fromScale(0.16, 0.032)
		scar.Rotation = -8
		scar.BackgroundColor3 = Color3.fromRGB(92, 42, 42)
		scar.BorderSizePixel = 0
		scar.Parent = gui
		for _, sx in { 0.32, 0.68 } do
			local st = Instance.new("Frame")
			st.AnchorPoint = Vector2.new(0.5, 0.5)
			st.Position = UDim2.fromScale(sx, 0.5)
			st.Size = UDim2.fromScale(0.14, 2.2)
			st.BackgroundColor3 = Color3.fromRGB(92, 42, 42)
			st.BorderSizePixel = 0
			st.Parent = scar
		end
	end

	local mouth = Instance.new("Frame")
	mouth.AnchorPoint = Vector2.new(0.5, 0.5)
	mouth.Position = UDim2.fromScale(0.5, 0.72)
	mouth.Size = UDim2.fromScale(smileWidth or 0.24, 0.042)
	mouth.BackgroundColor3 = Color3.fromRGB(48, 28, 28)
	mouth.BorderSizePixel = 0
	mouth.Parent = gui
end

local function applyLuffyAppearance(character: Model, skinId: string?)
	local skinTone = if skinId == "GearSecond" then Color3.fromRGB(255, 174, 170) else Color3.fromRGB(246, 200, 164)
	local vestRed = Color3.fromRGB(206, 36, 42)
	local strawCol = Color3.fromRGB(238, 204, 114)
	local shortsBlue = Color3.fromRGB(36, 86, 164)
	local goldBtn = Color3.fromRGB(240, 198, 72)

	local head = character:FindFirstChild("Head") :: BasePart?
	local upperTorso = character:FindFirstChild("UpperTorso") :: BasePart?
	local lowerTorso = character:FindFirstChild("LowerTorso") :: BasePart?

	if head then
		addAnimeFace(head, Color3.fromRGB(28, 24, 22), true, false, 0.30)
		local hatModel = Instance.new("Model")
		hatModel.Name = "LuffyCostumeHead"
		hatModel.Parent = character

		-- Tufos de cabelo preto nas têmporas e nuca sob o chapéu de palha
		addPart(head, character, "HairBack", Vector3.new(1.18, 0.56, 0.55), CFrame.new(0, 0.14, 0.36), Color3.fromRGB(20, 20, 24), Enum.Material.SmoothPlastic, nil, hatModel)
		addPart(head, character, "HairBangL", Vector3.new(0.32, 0.38, 0.28), CFrame.new(-0.46, 0.22, -0.36) * CFrame.Angles(0, 0, math.rad(16)), Color3.fromRGB(20, 20, 24), Enum.Material.SmoothPlastic, nil, hatModel)
		addPart(head, character, "HairBangR", Vector3.new(0.32, 0.38, 0.28), CFrame.new(0.46, 0.22, -0.36) * CFrame.Angles(0, 0, math.rad(-16)), Color3.fromRGB(20, 20, 24), Enum.Material.SmoothPlastic, nil, hatModel)

		-- Chapéu de Palha com aba larga, faixa vermelha e copa
		local hatBaseCF = CFrame.new(0, 0.52, 0.04) * CFrame.Angles(math.rad(-8), 0, 0)
		addPart(head, character, "StrawBrim", Vector3.new(0.12, 2.38, 2.38), hatBaseCF * CFrame.Angles(0, 0, math.rad(90)), strawCol, Enum.Material.Fabric, Enum.PartType.Cylinder, hatModel)
		addPart(head, character, "StrawBand", Vector3.new(0.24, 1.38, 1.38), hatBaseCF * CFrame.new(0, 0.14, 0) * CFrame.Angles(0, 0, math.rad(90)), vestRed, Enum.Material.Fabric, Enum.PartType.Cylinder, hatModel)
		addPart(head, character, "StrawCrown", Vector3.new(0.54, 1.28, 1.28), hatBaseCF * CFrame.new(0, 0.38, 0) * CFrame.Angles(0, 0, math.rad(90)), strawCol, Enum.Material.Fabric, Enum.PartType.Cylinder, hatModel)
	end

	if upperTorso then
		local torsoModel = Instance.new("Model")
		torsoModel.Name = "LuffyCostumeTorso"
		torsoModel.Parent = character
		-- Colete vermelho aberto na frente mostrando o peito + botões dourados
		addPart(upperTorso, character, "VestBack", Vector3.new(2.06, 1.44, 0.36), CFrame.new(0, 0, 0.36), vestRed, Enum.Material.Fabric, nil, torsoModel)
		addPart(upperTorso, character, "VestSideL", Vector3.new(0.68, 1.44, 1.06), CFrame.new(-0.70, 0, 0), vestRed, Enum.Material.Fabric, nil, torsoModel)
		addPart(upperTorso, character, "VestSideR", Vector3.new(0.68, 1.44, 1.06), CFrame.new(0.70, 0, 0), vestRed, Enum.Material.Fabric, nil, torsoModel)
		addPart(upperTorso, character, "VestTrimL", Vector3.new(0.14, 1.46, 0.14), CFrame.new(-0.34, 0, -0.49), goldBtn, Enum.Material.Metal, nil, torsoModel)
		addPart(upperTorso, character, "VestTrimR", Vector3.new(0.14, 1.46, 0.14), CFrame.new(0.34, 0, -0.49), goldBtn, Enum.Material.Metal, nil, torsoModel)
	end

	if lowerTorso then
		lowerTorso.Color = shortsBlue
		addPart(lowerTorso, character, "YellowSash", Vector3.new(2.08, 0.34, 1.08), CFrame.new(0, 0.16, 0), Color3.fromRGB(246, 206, 56), Enum.Material.Fabric)
	end

	for _, legName in { "RightLowerLeg", "LeftLowerLeg", "RightFoot", "LeftFoot" } do
		local part = character:FindFirstChild(legName)
		if part and part:IsA("BasePart") then
			part.Color = skinTone
		end
	end
	for _, upperName in { "RightUpperLeg", "LeftUpperLeg" } do
		local uLeg = character:FindFirstChild(upperName)
		if uLeg and uLeg:IsA("BasePart") then
			uLeg.Color = shortsBlue
			addPart(uLeg, character, "ShortsCuff_" .. upperName, Vector3.new(1.06, 0.24, 1.06), CFrame.new(0, -0.42, 0), Color3.fromRGB(244, 246, 252), Enum.Material.Fabric)
		end
	end
	for _, footName in { "RightFoot", "LeftFoot" } do
		local foot = character:FindFirstChild(footName)
		if foot and foot:IsA("BasePart") then
			addPart(foot, character, "SandalSole_" .. footName, Vector3.new(1.04, 0.16, 1.08), CFrame.new(0, -0.18, 0), Color3.fromRGB(168, 120, 66), Enum.Material.Wood)
		end
	end
end

local function applyJotaroAppearance(character: Model, skinId: string?)
	local coatCol = if skinId == "MangaBlue" then Color3.fromRGB(28, 52, 98) else Color3.fromRGB(24, 26, 34)
	local innerGreen = Color3.fromRGB(32, 134, 88)
	local goldCol = Color3.fromRGB(242, 198, 66)

	local head = character:FindFirstChild("Head") :: BasePart?
	local upperTorso = character:FindFirstChild("UpperTorso") :: BasePart?
	local lowerTorso = character:FindFirstChild("LowerTorso") :: BasePart?

	if head then
		addAnimeFace(head, Color3.fromRGB(52, 168, 145), false, true, 0.18)
		local hatModel = Instance.new("Model")
		hatModel.Name = "JotaroHatAndHair"
		hatModel.Parent = character

		addPart(head, character, "JotaroCapCrown", Vector3.new(1.26, 0.56, 1.24), CFrame.new(0, 0.48, 0.04), coatCol, Enum.Material.Fabric, nil, hatModel)
		addPart(head, character, "JotaroCapVisor", Vector3.new(1.24, 0.12, 0.72), CFrame.new(0, 0.26, -0.66) * CFrame.Angles(math.rad(-14), 0, 0), coatCol, Enum.Material.Fabric, nil, hatModel)
		addPart(head, character, "JotaroCapStarBadge", Vector3.new(0.28, 0.28, 0.08), CFrame.new(-0.24, 0.48, -0.60), goldCol, Enum.Material.Metal, nil, hatModel)
		addPart(head, character, "JotaroCapPalmBadge", Vector3.new(0.22, 0.30, 0.08), CFrame.new(0.24, 0.48, -0.60), goldCol, Enum.Material.Metal, nil, hatModel)
		-- Cabelo preto fundido na parte traseira rasgada do boné
		addWedge(head, hatModel, "HairMerge1", Vector3.new(0.50, 0.62, 0.56), CFrame.new(-0.34, 0.26, 0.56) * CFrame.Angles(math.rad(-25), 0, math.rad(-10)), Color3.fromRGB(20, 20, 26), Enum.Material.SmoothPlastic)
		addWedge(head, hatModel, "HairMerge2", Vector3.new(0.50, 0.62, 0.56), CFrame.new(0.34, 0.26, 0.56) * CFrame.Angles(math.rad(-25), 0, math.rad(10)), Color3.fromRGB(20, 20, 26), Enum.Material.SmoothPlastic)
		addWedge(head, hatModel, "HairMergeC", Vector3.new(0.54, 0.68, 0.62), CFrame.new(0, 0.28, 0.62) * CFrame.Angles(math.rad(-22), 0, 0), Color3.fromRGB(20, 20, 26), Enum.Material.SmoothPlastic)
	end

	if upperTorso then
		local torsoModel = Instance.new("Model")
		torsoModel.Name = "JotaroGakuranCoat"
		torsoModel.Parent = character
		-- Gola alta + camisa verde por dentro + corrente dourada icônica
		addPart(upperTorso, character, "GreenInnerShirt", Vector3.new(0.86, 1.42, 1.04), CFrame.identity, innerGreen, Enum.Material.Fabric, nil, torsoModel)
		addPart(upperTorso, character, "CoatLeft", Vector3.new(0.62, 1.46, 1.08), CFrame.new(-0.72, 0, 0), coatCol, Enum.Material.Fabric, nil, torsoModel)
		addPart(upperTorso, character, "CoatRight", Vector3.new(0.62, 1.46, 1.08), CFrame.new(0.72, 0, 0), coatCol, Enum.Material.Fabric, nil, torsoModel)
		addPart(upperTorso, character, "CoatBack", Vector3.new(2.06, 1.46, 0.34), CFrame.new(0, 0, 0.38), coatCol, Enum.Material.Fabric, nil, torsoModel)
		addPart(upperTorso, character, "CoatCollarL", Vector3.new(0.24, 0.56, 0.88), CFrame.new(-0.56, 0.72, 0.06), coatCol, Enum.Material.Fabric, nil, torsoModel)
		addPart(upperTorso, character, "CoatCollarR", Vector3.new(0.24, 0.56, 0.88), CFrame.new(0.56, 0.72, 0.06), coatCol, Enum.Material.Fabric, nil, torsoModel)
		addPart(upperTorso, character, "CoatCollarB", Vector3.new(1.32, 0.56, 0.22), CFrame.new(0, 0.72, 0.42), coatCol, Enum.Material.Fabric, nil, torsoModel)
		addPart(upperTorso, character, "GoldChain", Vector3.new(0.62, 0.14, 0.14), CFrame.new(-0.22, 0.34, -0.56) * CFrame.Angles(0, 0, math.rad(-26)), goldCol, Enum.Material.Metal, nil, torsoModel)
	end

	if lowerTorso then
		addPart(lowerTorso, character, "CoatTailBack", Vector3.new(2.06, 1.24, 0.26), CFrame.new(0, -0.44, 0.44), coatCol, Enum.Material.Fabric)
		addPart(lowerTorso, character, "CoatTailL", Vector3.new(0.46, 1.24, 1.06), CFrame.new(-0.84, -0.44, 0.04), coatCol, Enum.Material.Fabric)
		addPart(lowerTorso, character, "CoatTailR", Vector3.new(0.46, 1.24, 1.06), CFrame.new(0.84, -0.44, 0.04), coatCol, Enum.Material.Fabric)
		addPart(lowerTorso, character, "TwinBelt", Vector3.new(2.08, 0.26, 1.08), CFrame.new(0, 0.14, 0), goldCol, Enum.Material.Metal)
	end
end

local function applyGonAppearance(character: Model, skinId: string?)
	local greenCoat = if skinId == "NenSurge" then Color3.fromRGB(22, 102, 54) else Color3.fromRGB(28, 128, 66)
	local skinTone = if skinId == "NenSurge" then Color3.fromRGB(252, 212, 180) else Color3.fromRGB(246, 206, 178)
	local trimOrange = Color3.fromRGB(238, 108, 36)
	local hairBlack = Color3.fromRGB(18, 22, 20)
	local hairGreenTip = Color3.fromRGB(22, 92, 50)

	local head = character:FindFirstChild("Head") :: BasePart?
	local upperTorso = character:FindFirstChild("UpperTorso") :: BasePart?
	local lowerTorso = character:FindFirstChild("LowerTorso") :: BasePart?

	if head then
		addAnimeFace(head, Color3.fromRGB(168, 98, 42), false, false, 0.24)
		local hairModel = Instance.new("Model")
		hairModel.Name = "GonSpikyHair"
		hairModel.Parent = character

		addPart(head, character, "HairBase", Vector3.new(1.20, 0.56, 1.18), CFrame.new(0, 0.46, 0.04), hairBlack, Enum.Material.SmoothPlastic, nil, hairModel)
		local spikes = {
			{ X = 0, Z = -0.18, Rx = -12, Rz = 0, H = 1.28 },
			{ X = -0.34, Z = -0.10, Rx = -14, Rz = 16, H = 1.18 },
			{ X = 0.34, Z = -0.10, Rx = -14, Rz = -16, H = 1.18 },
			{ X = -0.22, Z = 0.24, Rx = -24, Rz = 12, H = 1.24 },
			{ X = 0.22, Z = 0.24, Rx = -24, Rz = -12, H = 1.24 },
			{ X = 0, Z = 0.34, Rx = -28, Rz = 0, H = 1.32 },
		}
		for idx, sp in spikes do
			local cf = CFrame.new(sp.X, 0.96, sp.Z) * CFrame.Angles(math.rad(sp.Rx), 0, math.rad(sp.Rz))
			addWedge(head, hairModel, "GonSpikeB_" .. idx, Vector3.new(0.42, sp.H * 0.65, 0.44), cf, hairBlack, Enum.Material.SmoothPlastic)
			addWedge(head, hairModel, "GonSpikeG_" .. idx, Vector3.new(0.38, sp.H * 0.45, 0.40), cf * CFrame.new(0, sp.H * 0.42, 0), hairGreenTip, Enum.Material.SmoothPlastic)
		end
	end

	if upperTorso then
		local tModel = Instance.new("Model")
		tModel.Name = "GonJacketTorso"
		tModel.Parent = character
		addPart(upperTorso, character, "WhiteInnerTee", Vector3.new(0.72, 1.38, 1.04), CFrame.identity, Color3.fromRGB(244, 246, 250), Enum.Material.Fabric, nil, tModel)
		addPart(upperTorso, character, "JacketL", Vector3.new(0.68, 1.44, 1.08), CFrame.new(-0.68, 0, 0), greenCoat, Enum.Material.Fabric, nil, tModel)
		addPart(upperTorso, character, "JacketR", Vector3.new(0.68, 1.44, 1.08), CFrame.new(0.68, 0, 0), greenCoat, Enum.Material.Fabric, nil, tModel)
		addPart(upperTorso, character, "JacketTrimL", Vector3.new(0.14, 1.46, 0.14), CFrame.new(-0.34, 0, -0.50), trimOrange, Enum.Material.Fabric, nil, tModel)
		addPart(upperTorso, character, "JacketTrimR", Vector3.new(0.14, 1.46, 0.14), CFrame.new(0.34, 0, -0.50), trimOrange, Enum.Material.Fabric, nil, tModel)
		addPart(upperTorso, character, "JacketTrimHem", Vector3.new(2.08, 0.16, 1.10), CFrame.new(0, -0.66, 0), trimOrange, Enum.Material.Fabric, nil, tModel)
	end

	if lowerTorso then
		lowerTorso.Color = greenCoat
	end
	for _, armName in { "RightUpperArm", "LeftUpperArm" } do
		local arm = character:FindFirstChild(armName)
		if arm and arm:IsA("BasePart") then
			arm.Color = greenCoat
			addPart(arm, character, "SleeveTrim_" .. armName, Vector3.new(1.04, 0.14, 1.04), CFrame.new(0, -0.34, 0), Color3.fromRGB(244, 246, 250), Enum.Material.Fabric)
		end
	end
	for _, legName in { "RightUpperLeg", "LeftUpperLeg" } do
		local leg = character:FindFirstChild(legName)
		if leg and leg:IsA("BasePart") then
			leg.Color = greenCoat
		end
	end
	for _, legName in { "RightLowerLeg", "LeftLowerLeg" } do
		local leg = character:FindFirstChild(legName)
		if leg and leg:IsA("BasePart") then
			leg.Color = skinTone
		end
	end
	for _, footName in { "RightFoot", "LeftFoot" } do
		local foot = character:FindFirstChild(footName)
		if foot and foot:IsA("BasePart") then
			foot.Color = greenCoat
			addPart(foot, character, "BootTop_" .. footName, Vector3.new(1.04, 0.22, 1.04), CFrame.new(0, 0.18, 0), Color3.fromRGB(244, 246, 250), Enum.Material.Fabric)
		end
	end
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
	elseif characterId == "Luffy" then
		applyLuffyAppearance(character, skinId)
	elseif characterId == "Jotaro" then
		applyJotaroAppearance(character, skinId)
	elseif characterId == "Gon" then
		applyGonAppearance(character, skinId)
	end
end

return AnimeAppearance
