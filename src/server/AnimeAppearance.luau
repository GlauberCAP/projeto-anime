--!strict

-- Constrói cabelos, rostos expressivos em vetor UI e trajes 3D estilo anime diretamente no rig R15,
-- sem depender de roupas, rostos ou acessórios pré-prontos do catálogo do Roblox.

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
	meshType: Enum.MeshType?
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
	part.Parent = character

	if meshType then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = meshType
		mesh.Parent = part
	end

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = parentPart
	weld.Part1 = part
	weld.Parent = part

	return part
end

local function buildAnimeFace(
	head: BasePart,
	eyeColor: Color3,
	hairBrowColor: Color3,
	options: {
		IsSukuna: boolean?,
		HasScar: boolean?,
		GlowEyes: boolean?,
		IsDummy: boolean?,
	}
)
	-- Remove o rosto padrão do Roblox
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
	gui.LightInfluence = if options.GlowEyes then 0.1 else 0.7
	gui.Parent = head

	if options.IsDummy then
		-- Visor estilizado de boneco de treino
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
		return
	end

	local function makeEye(xPos: number, sideSign: number, yPos: number?, scaleY: number?)
		local y = yPos or 0.49
		local sy = scaleY or 1

		local sclera = Instance.new("Frame")
		sclera.AnchorPoint = Vector2.new(0.5, 0.5)
		sclera.Position = UDim2.fromScale(xPos, y)
		sclera.Size = UDim2.fromScale(0.22, 0.17 * sy)
		sclera.BackgroundColor3 = Color3.fromRGB(250, 250, 255)
		sclera.BorderSizePixel = 0
		sclera.Parent = gui

		local sCorner = Instance.new("UICorner")
		sCorner.CornerRadius = UDim.new(0.28, 0)
		sCorner.Parent = sclera

		-- Íris expressiva
		local iris = Instance.new("Frame")
		iris.AnchorPoint = Vector2.new(0.5, 0.5)
		iris.Position = UDim2.fromScale(0.5 + sideSign * -0.05, 0.52)
		iris.Size = UDim2.fromScale(0.58, 0.78)
		iris.BackgroundColor3 = eyeColor
		iris.BorderSizePixel = 0
		iris.Parent = sclera
		local iCorner = Instance.new("UICorner")
		iCorner.CornerRadius = UDim.new(0.42, 0)
		iCorner.Parent = iris

		-- Pupila escura
		local pupil = Instance.new("Frame")
		pupil.AnchorPoint = Vector2.new(0.5, 0.5)
		pupil.Position = UDim2.fromScale(0.5, 0.52)
		pupil.Size = UDim2.fromScale(0.45, 0.5)
		pupil.BackgroundColor3 = Color3.fromRGB(14, 10, 18)
		pupil.BorderSizePixel = 0
		pupil.Parent = iris
		local pCorner = Instance.new("UICorner")
		pCorner.CornerRadius = UDim.new(1, 0)
		pCorner.Parent = pupil

		-- Brilho branco estilo anime no canto superior do olho
		local shine = Instance.new("Frame")
		shine.AnchorPoint = Vector2.new(0.5, 0.5)
		shine.Position = UDim2.fromScale(0.28, 0.28)
		shine.Size = UDim2.fromScale(0.3, 0.28)
		shine.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		shine.BorderSizePixel = 0
		shine.Parent = iris
		local shCorner = Instance.new("UICorner")
		shCorner.CornerRadius = UDim.new(1, 0)
		shCorner.Parent = shine

		-- Cílio superior grosso e angulado
		local lash = Instance.new("Frame")
		lash.AnchorPoint = Vector2.new(0.5, 0.5)
		lash.Position = UDim2.fromScale(xPos, y - 0.08 * sy)
		lash.Size = UDim2.fromScale(0.25, 0.045 * sy)
		lash.Rotation = sideSign * -8
		lash.BackgroundColor3 = Color3.fromRGB(16, 12, 20)
		lash.BorderSizePixel = 0
		lash.Parent = gui

		-- Sobrancelha estilizada
		if not yPos then
			local brow = Instance.new("Frame")
			brow.AnchorPoint = Vector2.new(0.5, 0.5)
			brow.Position = UDim2.fromScale(xPos, 0.34)
			brow.Size = UDim2.fromScale(0.24, 0.042)
			brow.Rotation = sideSign * -12
			brow.BackgroundColor3 = hairBrowColor
			brow.BorderSizePixel = 0
			brow.Parent = gui
		end
	end

	makeEye(0.32, -1)
	makeEye(0.68, 1)

	-- Olhos extras e marcas faciais do Sukuna
	if options.IsSukuna then
		makeEye(0.31, -1, 0.64, 0.52)
		makeEye(0.69, 1, 0.64, 0.52)

		for _, xPos in { 0.17, 0.83 } do
			local mark = Instance.new("Frame")
			mark.AnchorPoint = Vector2.new(0.5, 0.5)
			mark.Position = UDim2.fromScale(xPos, 0.55)
			mark.Size = UDim2.fromScale(0.09, 0.16)
			mark.Rotation = if xPos < 0.5 then 16 else -16
			mark.BackgroundColor3 = Color3.fromRGB(18, 14, 22)
			mark.BorderSizePixel = 0
			mark.Parent = gui
		end

		local foreheadMark = Instance.new("Frame")
		foreheadMark.AnchorPoint = Vector2.new(0.5, 0.5)
		foreheadMark.Position = UDim2.fromScale(0.5, 0.22)
		foreheadMark.Size = UDim2.fromScale(0.26, 0.045)
		foreheadMark.BackgroundColor3 = Color3.fromRGB(18, 14, 22)
		foreheadMark.BorderSizePixel = 0
		foreheadMark.Parent = gui
	end

	-- Cicatriz no rosto (Yuji Shibuya)
	if options.HasScar then
		local scar = Instance.new("Frame")
		scar.AnchorPoint = Vector2.new(0.5, 0.5)
		scar.Position = UDim2.fromScale(0.71, 0.65)
		scar.Size = UDim2.fromScale(0.14, 0.028)
		scar.Rotation = -28
		scar.BackgroundColor3 = Color3.fromRGB(175, 85, 85)
		scar.BorderSizePixel = 0
		scar.Parent = gui
	end

	-- Sorriso confiante estilo shonen
	local mouth = Instance.new("Frame")
	mouth.AnchorPoint = Vector2.new(0.5, 0.5)
	mouth.Position = UDim2.fromScale(0.5, 0.77)
	mouth.Size = UDim2.fromScale(0.22, 0.036)
	mouth.Rotation = -4
	mouth.BackgroundColor3 = Color3.fromRGB(28, 18, 22)
	mouth.BorderSizePixel = 0
	mouth.Parent = gui
	local mCorner = Instance.new("UICorner")
	mCorner.CornerRadius = UDim.new(1, 0)
	mCorner.Parent = mouth
end

local function buildSpikyAnimeHair(head: BasePart, character: Model, mainColor: Color3, undercutColor: Color3?, isGlowing: boolean?)
	local mat = if isGlowing then Enum.Material.Neon else Enum.Material.SmoothPlastic

	-- Base do cabelo cobrindo topo e nuca
	addPart(head, character, "AnimeHairCap", Vector3.new(1.28, 0.42, 1.28), CFrame.new(0, 0.48, 0.03), mainColor, mat)
	addPart(head, character, "AnimeHairBack", Vector3.new(1.26, 0.72, 0.36), CFrame.new(0, 0.14, 0.48), undercutColor or mainColor, Enum.Material.SmoothPlastic)

	if undercutColor then
		addPart(head, character, "AnimeHairSideL", Vector3.new(0.18, 0.58, 0.85), CFrame.new(-0.56, 0.12, 0.14), undercutColor, Enum.Material.SmoothPlastic)
		addPart(head, character, "AnimeHairSideR", Vector3.new(0.18, 0.58, 0.85), CFrame.new(0.56, 0.12, 0.14), undercutColor, Enum.Material.SmoothPlastic)
	end

	-- Mechas frontais (franja espetada sobre a testa)
	local frontSpikes = {
		{ Pos = Vector3.new(-0.36, 0.44, -0.58), Size = Vector3.new(0.26, 0.58, 0.28), Rot = Vector3.new(155, -18, 12) },
		{ Pos = Vector3.new(-0.12, 0.48, -0.60), Size = Vector3.new(0.28, 0.64, 0.28), Rot = Vector3.new(150, -4, 4) },
		{ Pos = Vector3.new(0.16, 0.46, -0.60), Size = Vector3.new(0.28, 0.62, 0.28), Rot = Vector3.new(152, 8, -8) },
		{ Pos = Vector3.new(0.40, 0.40, -0.54), Size = Vector3.new(0.24, 0.54, 0.26), Rot = Vector3.new(148, 22, -16) },
	}
	for i, sp in frontSpikes do
		addPart(
			head,
			character,
			"HairFrontSpike_" .. tostring(i),
			sp.Size,
			CFrame.new(sp.Pos) * CFrame.Angles(math.rad(sp.Rot.X), math.rad(sp.Rot.Y), math.rad(sp.Rot.Z)),
			mainColor,
			mat,
			nil,
			Enum.MeshType.Wedge
		)
	end

	-- Mechas laterais e superiores espetadas
	local crownSpikes = {
		{ Pos = Vector3.new(-0.48, 0.66, -0.10), Size = Vector3.new(0.32, 0.68, 0.42), Rot = Vector3.new(-15, 0, 38) },
		{ Pos = Vector3.new(0.48, 0.66, -0.10), Size = Vector3.new(0.32, 0.68, 0.42), Rot = Vector3.new(-15, 0, -38) },
		{ Pos = Vector3.new(-0.22, 0.78, 0.14), Size = Vector3.new(0.36, 0.72, 0.48), Rot = Vector3.new(-30, -16, 16) },
		{ Pos = Vector3.new(0.22, 0.78, 0.14), Size = Vector3.new(0.36, 0.72, 0.48), Rot = Vector3.new(-30, 16, -16) },
		{ Pos = Vector3.new(0, 0.84, -0.08), Size = Vector3.new(0.40, 0.68, 0.46), Rot = Vector3.new(-20, 0, 0) },
		{ Pos = Vector3.new(-0.36, 0.42, 0.58), Size = Vector3.new(0.30, 0.64, 0.36), Rot = Vector3.new(-115, -24, 10) },
		{ Pos = Vector3.new(0.36, 0.42, 0.58), Size = Vector3.new(0.30, 0.64, 0.36), Rot = Vector3.new(-115, 24, -10) },
		{ Pos = Vector3.new(0, 0.48, 0.64), Size = Vector3.new(0.36, 0.70, 0.38), Rot = Vector3.new(-122, 0, 0) },
	}
	for i, sp in crownSpikes do
		addPart(
			head,
			character,
			"HairCrownSpike_" .. tostring(i),
			sp.Size,
			CFrame.new(sp.Pos) * CFrame.Angles(math.rad(sp.Rot.X), math.rad(sp.Rot.Y), math.rad(sp.Rot.Z)),
			mainColor,
			mat,
			nil,
			Enum.MeshType.Wedge
		)
	end
end

local function applyNatsuAppearance(character: Model, skinId: string)
	local head = character:FindFirstChild("Head") :: BasePart?
	local upperTorso = character:FindFirstChild("UpperTorso") :: BasePart?
	local lowerTorso = character:FindFirstChild("LowerTorso") :: BasePart?
	local rUA = character:FindFirstChild("RightUpperArm") :: BasePart?
	local lLA = character:FindFirstChild("LeftLowerArm") :: BasePart?
	local rLA = character:FindFirstChild("RightLowerArm") :: BasePart?
	local rFoot = character:FindFirstChild("RightFoot") :: BasePart?
	local lFoot = character:FindFirstChild("LeftFoot") :: BasePart?

	local isDragonForce = (skinId == "DragonForce")
	local isTartaros = (skinId == "Tartaros")

	local hairColor = if isDragonForce then Color3.fromRGB(255, 115, 155) else Color3.fromRGB(255, 138, 178)
	local eyeColor = if isDragonForce then Color3.fromRGB(255, 165, 40) else Color3.fromRGB(92, 54, 34)
	if head then
		buildAnimeFace(head, eyeColor, Color3.fromRGB(215, 95, 135), { GlowEyes = isDragonForce })
		buildSpikyAnimeHair(head, character, hairColor, nil, isDragonForce)
	end

	-- Cachecol quadriculado de Igneel (icônico do Natsu)
	if upperTorso then
		local scarfWhite = Color3.fromRGB(244, 244, 248)
		local scarfGray = Color3.fromRGB(196, 202, 214)
		local segs = 10
		for i = 1, segs do
			local angle = ((i - 1) / segs) * math.pi * 2
			local x = math.cos(angle) * 0.72
			local z = math.sin(angle) * 0.62
			local col = if i % 2 == 0 then scarfWhite else scarfGray
			addPart(
				upperTorso,
				character,
				"IgneelScarf_" .. tostring(i),
				Vector3.new(0.46, 0.38, 0.42),
				CFrame.new(x, 0.72, z) * CFrame.Angles(0, -angle, 0),
				col
			)
		end

		-- Ponta longa do cachecol pendurada nas costas
		for t = 1, 4 do
			local col = if t % 2 == 0 then scarfWhite else scarfGray
			addPart(
				upperTorso,
				character,
				"IgneelScarfTail_" .. tostring(t),
				Vector3.new(0.42, 0.36, 0.18),
				CFrame.new(-0.36, 0.66 - t * 0.34, 0.62 + t * 0.05) * CFrame.Angles(math.rad(14), 0, math.rad(-8)),
				col
			)
		end

		-- Colete aberto preto e dourado (ou peito exposto no Tartaros / escamas no Dragon Force)
		local vestColor = if isDragonForce
			then Color3.fromRGB(36, 18, 22)
			elseif isTartaros then Color3.fromRGB(135, 28, 32)
			else Color3.fromRGB(22, 22, 30)
		local goldColor = Color3.fromRGB(235, 188, 56)

		-- Lados esquerdo e direito do colete deixando o peito à mostra no centro
		for _, side in { -1, 1 } do
			addPart(upperTorso, character, "NatsuVestSide", Vector3.new(0.56, 1.38, 1.08), CFrame.new(side * 0.68, -0.02, 0), vestColor)
			addPart(upperTorso, character, "NatsuVestGoldTrim", Vector3.new(0.10, 1.40, 1.10), CFrame.new(side * 0.40, -0.02, 0), goldColor)
		end
		addPart(upperTorso, character, "NatsuVestBack", Vector3.new(1.5, 1.38, 0.24), CFrame.new(0, -0.02, 0.44), vestColor)
	end

	-- Emblema da Fairy Tail no ombro/braço direito
	if rUA then
		addPart(rUA, character, "FairyTailMark", Vector3.new(0.10, 0.34, 0.34), CFrame.new(0.48, 0.05, 0), Color3.fromRGB(225, 45, 55))
	end

	-- Munhequeira preta no antebraço esquerdo
	if lLA then
		addPart(lLA, character, "NatsuWristband", Vector3.new(1.02, 0.34, 1.02), CFrame.new(0, -0.22, 0), Color3.fromRGB(22, 22, 28))
	end

	-- Escamas brilhantes no Dragon Force
	if isDragonForce then
		for _, limb in { rLA, lLA } do
			if limb then
				for k = 1, 3 do
					addPart(
						limb,
						character,
						"DragonScale_" .. tostring(k),
						Vector3.new(0.24, 0.22, 0.24),
						CFrame.new(0.46, 0.24 - k * 0.22, 0) * CFrame.Angles(0, 0, math.rad(45)),
						Color3.fromRGB(255, 115, 35),
						Enum.Material.Neon
					)
				end
			end
		end
	end

	-- Faixa preta/dourada na cintura
	if lowerTorso then
		addPart(lowerTorso, character, "NatsuWaistSash", Vector3.new(2.08, 0.34, 1.08), CFrame.new(0, 0.04, 0), Color3.fromRGB(22, 22, 30))
		addPart(lowerTorso, character, "NatsuSashGold", Vector3.new(2.10, 0.10, 1.10), CFrame.new(0, 0.16, 0), Color3.fromRGB(235, 188, 56))
	end

	-- Sandálias
	for _, foot in { rFoot, lFoot } do
		if foot then
			addPart(foot, character, "SandalSole", Vector3.new(1.02, 0.14, 1.12), CFrame.new(0, -0.10, 0), Color3.fromRGB(32, 28, 30))
		end
	end
end

local function applyYujiAppearance(character: Model, skinId: string)
	local head = character:FindFirstChild("Head") :: BasePart?
	local upperTorso = character:FindFirstChild("UpperTorso") :: BasePart?
	local lowerTorso = character:FindFirstChild("LowerTorso") :: BasePart?
	local rUA = character:FindFirstChild("RightUpperArm") :: BasePart?
	local lUA = character:FindFirstChild("LeftUpperArm") :: BasePart?
	local rLA = character:FindFirstChild("RightLowerArm") :: BasePart?
	local lLA = character:FindFirstChild("LeftLowerArm") :: BasePart?
	local rFoot = character:FindFirstChild("RightFoot") :: BasePart?
	local lFoot = character:FindFirstChild("LeftFoot") :: BasePart?

	local isSukuna = (skinId == "SukunaVessel")
	local isShibuya = (skinId == "Shibuya")

	local eyeColor = if isSukuna then Color3.fromRGB(245, 32, 55) else Color3.fromRGB(115, 74, 46)
	local hairMain = Color3.fromRGB(248, 152, 174)
	local hairUndercut = Color3.fromRGB(28, 22, 26)
	if head then
		buildAnimeFace(head, eyeColor, Color3.fromRGB(215, 110, 136), {
			IsSukuna = isSukuna,
			HasScar = isShibuya,
			GlowEyes = isSukuna,
		})
		buildSpikyAnimeHair(head, character, hairMain, hairUndercut, false)
	end

	if isSukuna then
		-- Quimono branco/preto do Sukuna + marcas tribais negras
		if upperTorso then
			addPart(upperTorso, character, "SukunaKimonoL", Vector3.new(1.1, 1.44, 1.10), CFrame.new(-0.46, 0, 0), Color3.fromRGB(240, 236, 228))
			addPart(upperTorso, character, "SukunaKimonoR", Vector3.new(1.1, 1.44, 1.10), CFrame.new(0.46, 0, 0), Color3.fromRGB(240, 236, 228))
			addPart(upperTorso, character, "SukunaCollarTrim", Vector3.new(0.32, 1.38, 1.14), CFrame.new(0, 0.04, -0.02) * CFrame.Angles(0, 0, math.rad(16)), Color3.fromRGB(22, 18, 26))
			addPart(upperTorso, character, "SukunaChestMark", Vector3.new(1.2, 0.24, 1.15), CFrame.new(0, 0.36, 0), Color3.fromRGB(18, 14, 22))
		end
		if lowerTorso then
			addPart(lowerTorso, character, "SukunaObiSash", Vector3.new(2.12, 0.44, 1.12), CFrame.new(0, 0, 0), Color3.fromRGB(24, 18, 28))
		end
		-- Tatuagens negras nos braços
		for _, arm in { rUA, lUA, rLA, lLA } do
			if arm then
				addPart(arm, character, "SukunaBand1", Vector3.new(1.04, 0.16, 1.04), CFrame.new(0, 0.14, 0), Color3.fromRGB(18, 14, 22))
				addPart(arm, character, "SukunaBand2", Vector3.new(1.04, 0.14, 1.04), CFrame.new(0, -0.18, 0), Color3.fromRGB(18, 14, 22))
			end
		end
	else
		-- Uniforme Jujutsu Tech azul-marinho escuro + capuz/gola vermelha icônica do Yuji
		local jacketColor = if isShibuya then Color3.fromRGB(32, 28, 40) else Color3.fromRGB(24, 32, 58)
		local hoodRed = Color3.fromRGB(205, 42, 48)
		local goldColor = Color3.fromRGB(238, 194, 62)

		if upperTorso then
			addPart(upperTorso, character, "YujiJacket", Vector3.new(2.06, 1.46, 1.08), CFrame.new(0, -0.02, 0), jacketColor)
			-- Botão dourado espiral da Escola Jujutsu
			addPart(upperTorso, character, "JujutsuButton", Vector3.new(0.10, 0.22, 0.22), CFrame.new(-0.18, 0.48, -0.56) * CFrame.Angles(0, math.rad(90), 0), goldColor, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			-- Gola alta vermelha do capuz ao redor do pescoço
			for i = 1, 8 do
				local angle = ((i - 1) / 8) * math.pi * 2
				local x = math.cos(angle) * 0.72
				local z = math.sin(angle) * 0.60
				addPart(upperTorso, character, "YujiHoodCollar_" .. tostring(i), Vector3.new(0.46, 0.34, 0.42), CFrame.new(x, 0.72, z) * CFrame.Angles(0, -angle, 0), hoodRed)
			end
			-- Capuz dobrado atrás das costas
			addPart(upperTorso, character, "YujiBackHood", Vector3.new(1.22, 0.42, 0.38), CFrame.new(0, 0.56, 0.62) * CFrame.Angles(math.rad(14), 0, 0), hoodRed)
		end

		-- Mangas da jaqueta + punhos vermelhos dobrados
		for _, ua in { rUA, lUA } do
			if ua then
				addPart(ua, character, "YujiSleeveUpper", Vector3.new(1.04, 0.88, 1.04), CFrame.new(0, 0, 0), jacketColor)
			end
		end
		for _, la in { rLA, lLA } do
			if la then
				addPart(la, character, "YujiSleeveLower", Vector3.new(1.00, 0.74, 1.00), CFrame.new(0, 0.04, 0), jacketColor)
				addPart(la, character, "YujiCuff", Vector3.new(1.02, 0.18, 1.02), CFrame.new(0, -0.26, 0), if isShibuya then Color3.fromRGB(235, 232, 228) else hoodRed)
			end
		end
	end

	-- Tênis vermelhos icônicos do Yuji
	local shoeRed = if isSukuna then Color3.fromRGB(28, 22, 30) else Color3.fromRGB(215, 40, 48)
	for _, foot in { rFoot, lFoot } do
		if foot then
			addPart(foot, character, "YujiSneaker", Vector3.new(1.02, 0.24, 1.12), CFrame.new(0, 0.02, -0.02), shoeRed)
			addPart(foot, character, "YujiSneakerSole", Vector3.new(1.04, 0.10, 1.14), CFrame.new(0, -0.12, -0.02), Color3.fromRGB(244, 244, 250))
		end
	end
end

local function applyDummyAppearance(character: Model)
	local head = character:FindFirstChild("Head") :: BasePart?
	local upperTorso = character:FindFirstChild("UpperTorso") :: BasePart?
	if head then
		buildAnimeFace(head, Color3.fromRGB(245, 200, 90), Color3.fromRGB(28, 30, 38), { IsDummy = true })
	end
	if upperTorso then
		addPart(upperTorso, character, "DummyArmor", Vector3.new(2.04, 1.42, 1.04), CFrame.identity, Color3.fromRGB(46, 50, 62))
		addPart(upperTorso, character, "DummyTargetOuter", Vector3.new(0.12, 0.72, 0.72), CFrame.new(0, 0.08, -0.52) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(235, 195, 80), Enum.Material.Neon, Enum.PartType.Cylinder)
		addPart(upperTorso, character, "DummyTargetInner", Vector3.new(0.14, 0.36, 0.36), CFrame.new(0, 0.08, -0.52) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(28, 32, 42), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	end
end

function AnimeAppearance.Apply(character: Model, characterId: string, skinId: string?)
	-- Remove roupas/acessórios padrão que porventura tenham vindo do Roblox
	for _, child in character:GetChildren() do
		if child:IsA("Accessory") or child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic") then
			child:Destroy()
		end
	end

	local skin = skinId or "Default"
	if characterId == "Natsu" then
		applyNatsuAppearance(character, skin)
	elseif characterId == "Yuji" then
		applyYujiAppearance(character, skin)
	else
		applyDummyAppearance(character)
	end
end

return AnimeAppearance
