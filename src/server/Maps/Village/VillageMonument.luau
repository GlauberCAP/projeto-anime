--!strict
-- VillageMonument.luau
-- Camada 2 do mapa "Village": Montanha orgânica em Terrain + estratos rochosos inclinados
-- e 5 bustos de guardiões esculpidos em relevo profundo (~32–38 peças cada), embutidos
-- em nichos rochosos com 3 tons de cinza-pedra para contraste cinematográfico.

local Workspace = game:GetService("Workspace")

local VillageMonument = {}

local STONE = {
	Highlight = Color3.fromRGB(132, 136, 144),
	Mid = Color3.fromRGB(106, 110, 118),
	Shadow = Color3.fromRGB(74, 78, 86),
	Deep = Color3.fromRGB(54, 58, 66),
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

local function makeWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	canCollide: boolean,
	castShadow: boolean
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Anchored = true
	w.CanCollide = canCollide
	w.CanQuery = canCollide
	w.CanTouch = false
	w.CastShadow = castShadow
	w.Locked = true
	w.Parent = parent
	return w
end

-- =========================================================================
-- 1. CORPO ORGÂNICO DA MONTANHA (WORKSPACE.TERRAIN + ESTRATOS DE ROCHA)
-- =========================================================================

local function buildOrganicCliffBody(parent: Instance)
	local terrain = Workspace.Terrain

	-- Maciço rochoso principal em curva suave atrás da Mansão (Z = -392..-600)
	for ix = -13, 13 do
		local x = ix * 40
		local curveZ = -428 - (ix * ix) * 0.42
		local n1 = math.noise(ix * 0.28, 1.7)
		local n2 = math.noise(ix * 0.62 + 3.1, 4.2)
		local peakH = 186 + n1 * 34 + n2 * 18
		local widthR = 46 + math.abs(n2) * 14

		-- Núcleo da escarpa + ombreiras orgânicas + topo ondulado de grama/folhagem (sem barra reta horizontal!)
		terrain:FillCylinder(CFrame.new(x, peakH * 0.42 - 12, curveZ - 48), peakH * 0.86 + 24, widthR, Enum.Material.Rock)
		terrain:FillCylinder(CFrame.new(x, peakH * 0.35 - 12, curveZ - 18), peakH * 0.72 + 24, widthR * 0.84, Enum.Material.Slate)
		terrain:FillBall(Vector3.new(x + n2 * 12, peakH - 16, curveZ - 58), widthR * 0.76, Enum.Material.Rock)
		terrain:FillBall(Vector3.new(x - n1 * 10, peakH - 2, curveZ - 64), widthR * 0.68, if ix % 2 == 0 then Enum.Material.LeafyGrass else Enum.Material.Grass)
		terrain:FillBall(Vector3.new(x + 14, peakH - 8, curveZ - 36), widthR * 0.52, Enum.Material.Grass)
	end

	-- Contrafortes curvos abraçando os flancos Oeste/Leste do vale para transição natural às colinas
	for _, side in { -1, 1 } do
		for step = 1, 5 do
			local sx = side * (360 + step * 34)
			local sz = -376 + step * 28
			local h = 152 - step * 18 + math.noise(step * 0.9, side) * 14
			terrain:FillCylinder(CFrame.new(sx, h * 0.4, sz), h * 0.84, 38, Enum.Material.Rock)
			terrain:FillBall(Vector3.new(sx, h * 0.82, sz), 30, Enum.Material.Grass)
		end
	end

	-- Recorte limpo em Air na frente do paredão (Z >= -382) mantendo o platô da Mansão totalmente livre
	terrain:FillBlock(CFrame.new(0, 110, -280), Vector3.new(580, 224, 196), Enum.Material.Air)

	-- Estratos rochosos angulados em WedgeParts reforçando a silhueta natural entre os nichos
	local strataModel = Instance.new("Model")
	strataModel.Name = "CliffStrataAndButtresses"
	strataModel.Parent = parent

	for i = -5, 5 do
		local bx = i * 52
		local bz = -404 - math.abs(i) * 2.2
		local shade = if i % 3 == 0 then STONE.Highlight elseif i % 2 == 0 then STONE.Mid else STONE.Shadow
		local h = 172 + (i % 3) * 14
		makeWedge(
			strataModel,
			"StrataLower_" .. tostring(i),
			Vector3.new(64, h * 0.48, 34),
			CFrame.new(bx, h * 0.22, bz + 18) * CFrame.Angles(0, math.rad(180 + (i % 3 - 1) * 9), 0),
			shade,
			Enum.Material.Rock,
			true,
			true
		)
		makeWedge(
			strataModel,
			"StrataUpper_" .. tostring(i),
			Vector3.new(58, 42 + (i % 2) * 14, 38),
			CFrame.new(bx + (i % 2) * 8, 178 + (i % 3) * 8, bz - 10) * CFrame.Angles(math.rad(-8), math.rad(180 + i * 3), 0),
			STONE.Shadow,
			Enum.Material.Slate,
			true,
			true
		)
	end

	-- Esporões diagonais entre os 5 rostos para dar profundidade de cânion esculpido
	for idx, px in { -266, -156, -52, 52, 156, 266 } do
		local rotY = if idx <= 3 then 16 else -16
		local h = 148 + (idx % 2) * 16
		makeWedge(
			strataModel,
			"CliffSpur_" .. tostring(idx),
			Vector3.new(34, h, 38),
			CFrame.new(px, h * 0.48, -396) * CFrame.Angles(0, math.rad(180 + rotY), math.rad((idx % 2 == 0) and 4 or -4)),
			if idx % 2 == 0 then STONE.Mid else STONE.Shadow,
			Enum.Material.Rock,
			true,
			true
		)
		makeWedge(
			strataModel,
			"CliffSpurPeak_" .. tostring(idx),
			Vector3.new(28, 36, 28),
			CFrame.new(px, h + 10, -406) * CFrame.Angles(0, math.rad(180 + rotY * 1.4), 0),
			STONE.Highlight,
			Enum.Material.Slate,
			false,
			true
		)
	end
end

-- =========================================================================
-- 2. CINCO ROSTOS ESCULPIDOS EM RELEVO PROFUNDO (30+ PEÇAS POR ROSTO)
-- =========================================================================

local function buildCarvedGuardianFace(parent: Instance, idx: number, centerPos: Vector3, variant: number)
	local m = Instance.new("Model")
	m.Name = "GuardianBust_" .. tostring(idx)
	m.Parent = parent

	local cf = CFrame.new(centerPos)

	-- A. NICHO ESCULPIDO NA ROCHA (5 peças: fundo escuro, abas laterais, beiral superior e soleira)
	makePart(m, "NicheRecess", Vector3.new(66, 78, 10), cf * CFrame.new(0, 2, -16), STONE.Deep, Enum.Material.Rock, true, true)
	makeWedge(m, "NicheJambL", Vector3.new(14, 78, 18), cf * CFrame.new(-35, 2, -6) * CFrame.Angles(0, math.rad(155), 0), STONE.Shadow, Enum.Material.Rock, true, true)
	makeWedge(m, "NicheJambR", Vector3.new(14, 78, 18), cf * CFrame.new(35, 2, -6) * CFrame.Angles(0, math.rad(-155), 0), STONE.Shadow, Enum.Material.Rock, true, true)
	makeWedge(m, "NicheBrowArch", Vector3.new(74, 18, 24), cf * CFrame.new(0, 44, -4) * CFrame.Angles(math.rad(16), math.rad(180), 0), STONE.Mid, Enum.Material.Slate, true, true)
	makePart(m, "NicheBaseShelf", Vector3.new(70, 14, 24), cf * CFrame.new(0, -34, -4), STONE.Shadow, Enum.Material.Rock, true, true)

	-- B. OMBROS, COLAR E PESCOÇO (5 peças fundidas ao paredão)
	makePart(m, "Shoulders", Vector3.new(58, 16, 20), cf * CFrame.new(0, -28, -5), STONE.Shadow, Enum.Material.Rock, true, true)
	makeWedge(m, "CollarSlopeL", Vector3.new(14, 14, 18), cf * CFrame.new(-20, -17, -1) * CFrame.Angles(0, math.rad(-90), 0), STONE.Mid, Enum.Material.Slate, true, true)
	makeWedge(m, "CollarSlopeR", Vector3.new(14, 14, 18), cf * CFrame.new(20, -17, -1) * CFrame.Angles(0, math.rad(90), 0), STONE.Mid, Enum.Material.Slate, true, true)
	makePart(m, "NeckCore", Vector3.new(22, 16, 16), cf * CFrame.new(0, -17, -4), STONE.Shadow, Enum.Material.Slate, true, true)
	makeWedge(m, "AdamAppleShadow", Vector3.new(10, 8, 8), cf * CFrame.new(0, -16, 4.5) * CFrame.Angles(math.rad(180), math.rad(180), 0), STONE.Deep, Enum.Material.Rock, false, true)

	-- C. ANATOMIA FACIAL EM RELEVO PROFUNDO (18 peças por rosto)
	makePart(m, "CraniumCore", Vector3.new(34, 38, 18), cf * CFrame.new(0, 5, -5), STONE.Mid, Enum.Material.Slate, true, true)
	makePart(m, "ForeheadPlane", Vector3.new(28, 11, 8), cf * CFrame.new(0, 16.5, 4.5), STONE.Highlight, Enum.Material.Slate, false, true)

	-- Sobrancelhas inclinadas + órbitas profundas + pálpebras esculpidas (luz/sombra intensa às 16h)
	makeWedge(m, "BrowL", Vector3.new(12.5, 3.4, 5.2), cf * CFrame.new(-6.6, 10.6, 8.2) * CFrame.Angles(math.rad(12), math.rad(180), math.rad(-6)), STONE.Highlight, Enum.Material.Slate, false, true)
	makeWedge(m, "BrowR", Vector3.new(12.5, 3.4, 5.2), cf * CFrame.new(6.6, 10.6, 8.2) * CFrame.Angles(math.rad(12), math.rad(180), math.rad(6)), STONE.Highlight, Enum.Material.Slate, false, true)
	makePart(m, "EyeSocketL", Vector3.new(9.5, 4.6, 3.6), cf * CFrame.new(-6.8, 7.0, 5.8), STONE.Deep, Enum.Material.Rock, false, true)
	makePart(m, "EyeSocketR", Vector3.new(9.5, 4.6, 3.6), cf * CFrame.new(6.8, 7.0, 5.8), STONE.Deep, Enum.Material.Rock, false, true)
	makePart(m, "EyeBallL", Vector3.new(6.2, 2.2, 1.8), cf * CFrame.new(-6.8, 6.8, 7.2), STONE.Mid, Enum.Material.Slate, false, true)
	makePart(m, "EyeBallR", Vector3.new(6.2, 2.2, 1.8), cf * CFrame.new(6.8, 6.8, 7.2), STONE.Mid, Enum.Material.Slate, false, true)

	-- Maçãs do rosto anguladas + nariz em 3 planos (ponte, ponta e sombra)
	makeWedge(m, "CheekboneL", Vector3.new(10.5, 11.5, 7.2), cf * CFrame.new(-10.5, 2.2, 6.5) * CFrame.Angles(0, math.rad(-118), math.rad(-8)), STONE.Highlight, Enum.Material.Slate, false, true)
	makeWedge(m, "CheekboneR", Vector3.new(10.5, 11.5, 7.2), cf * CFrame.new(10.5, 2.2, 6.5) * CFrame.Angles(0, math.rad(118), math.rad(8)), STONE.Highlight, Enum.Material.Slate, false, true)
	makeWedge(m, "NoseBridge", Vector3.new(4.8, 11.2, 5.6), cf * CFrame.new(0, 4.2, 9.6) * CFrame.Angles(0, math.rad(180), 0), STONE.Highlight, Enum.Material.Slate, false, true)
	makePart(m, "NoseTip", Vector3.new(5.2, 2.8, 4.4), cf * CFrame.new(0, -0.6, 10.6), STONE.Highlight, Enum.Material.Slate, false, true)
	makePart(m, "NoseUnderShadow", Vector3.new(5.0, 1.6, 3.4), cf * CFrame.new(0, -2.2, 9.4), STONE.Deep, Enum.Material.Rock, false, true)

	-- Boca, lábio inferior, maxilar angulado, queixo e orelhas
	makePart(m, "MouthCrease", Vector3.new(9.2, 1.4, 2.0), cf * CFrame.new(0, -5.6, 8.2), STONE.Deep, Enum.Material.Rock, false, true)
	makePart(m, "LowerLip", Vector3.new(6.8, 1.8, 2.2), cf * CFrame.new(0, -7.2, 8.0), STONE.Highlight, Enum.Material.Slate, false, true)
	makePart(m, "ChinBlock", Vector3.new(10.4, 5.2, 6.8), cf * CFrame.new(0, -10.8, 6.8), STONE.Mid, Enum.Material.Slate, false, true)
	makeWedge(m, "JawL", Vector3.new(13, 12, 11), cf * CFrame.new(-9.6, -7.8, 3.2) * CFrame.Angles(math.rad(180), math.rad(96), 0), STONE.Mid, Enum.Material.Slate, true, true)
	makeWedge(m, "JawR", Vector3.new(13, 12, 11), cf * CFrame.new(9.6, -7.8, 3.2) * CFrame.Angles(math.rad(180), math.rad(-96), 0), STONE.Mid, Enum.Material.Slate, true, true)

	-- D. SILHUETAS E ACESSÓRIOS DISTINTOS DE CADA GUARDIÃO (7–12 peças únicas por rosto)
	if variant == 1 then
		-- 1º: Cabelo longo liso descendo dos lados + bandana larga
		makePart(m, "WideHeadband", Vector3.new(33.5, 6.2, 14), cf * CFrame.new(0, 18.2, 3.2), STONE.Shadow, Enum.Material.Rock, false, true)
		makePart(m, "BandPlaque", Vector3.new(14.5, 4.8, 2.0), cf * CFrame.new(0, 18.2, 9.6), STONE.Highlight, Enum.Material.Slate, false, true)
		makePart(m, "HairCrown", Vector3.new(36, 9, 20), cf * CFrame.new(0, 24.5, -2), STONE.Shadow, Enum.Material.Rock, true, true)
		makeWedge(m, "LongLockTopL", Vector3.new(8.5, 22, 13), cf * CFrame.new(-17.5, 8, 2.5) * CFrame.Angles(0, 0, math.rad(6)), STONE.Shadow, Enum.Material.Rock, false, true)
		makeWedge(m, "LongLockTopR", Vector3.new(8.5, 22, 13), cf * CFrame.new(17.5, 8, 2.5) * CFrame.Angles(0, 0, math.rad(-6)), STONE.Shadow, Enum.Material.Rock, false, true)
		makePart(m, "LongLockLowL", Vector3.new(8.2, 24, 12), cf * CFrame.new(-18.5, -12, 1.8) * CFrame.Angles(0, 0, math.rad(3)), STONE.Shadow, Enum.Material.Rock, false, true)
		makePart(m, "LongLockLowR", Vector3.new(8.2, 24, 12), cf * CFrame.new(18.5, -12, 1.8) * CFrame.Angles(0, 0, math.rad(-3)), STONE.Shadow, Enum.Material.Rock, false, true)
	elseif variant == 2 then
		-- 2º: Cabelo espetado para cima + protetor facial lateral (contorno de maxilar/queixo)
		makePart(m, "BrowPlate", Vector3.new(33, 5.2, 13), cf * CFrame.new(0, 17.6, 3.0), STONE.Highlight, Enum.Material.Slate, false, true)
		for s = -3, 3 do
			local spikeH = 20 - math.abs(s) * 2.2
			makeWedge(
				m,
				"SpikyHair_" .. tostring(s),
				Vector3.new(5.6, spikeH, 12.5),
				cf * CFrame.new(s * 4.6, 27.5, -1.5) * CFrame.Angles(math.rad(-14), 0, math.rad(s * -9)),
				if s % 2 == 0 then STONE.Mid else STONE.Shadow,
				Enum.Material.Rock,
				false,
				true
			)
		end
		makePart(m, "SideGuardL", Vector3.new(4.2, 19.5, 9.5), cf * CFrame.new(-15.5, 4.5, 5.2), STONE.Highlight, Enum.Material.Slate, false, true)
		makePart(m, "SideGuardR", Vector3.new(4.2, 19.5, 9.5), cf * CFrame.new(15.5, 4.5, 5.2), STONE.Highlight, Enum.Material.Slate, false, true)
		makeWedge(m, "JawGuardL", Vector3.new(4.4, 9.5, 11), cf * CFrame.new(-12.2, -8.2, 6.2) * CFrame.Angles(0, math.rad(90), math.rad(28)), STONE.Highlight, Enum.Material.Slate, false, true)
		makeWedge(m, "JawGuardR", Vector3.new(4.4, 9.5, 11), cf * CFrame.new(12.2, -8.2, 6.2) * CFrame.Angles(0, math.rad(-90), math.rad(-28)), STONE.Highlight, Enum.Material.Slate, false, true)
	elseif variant == 3 then
		-- 3º: Elmo/protetor completo + bigode e cavanhaque pontudo
		makePart(m, "HelmDome", Vector3.new(38, 12, 22), cf * CFrame.new(0, 22, -1), STONE.Shadow, Enum.Material.Rock, true, true)
		makePart(m, "HelmVisor", Vector3.new(34, 4.8, 13), cf * CFrame.new(0, 17.2, 4.5), STONE.Highlight, Enum.Material.Slate, false, true)
		makePart(m, "HelmCheekL", Vector3.new(5.0, 22, 12), cf * CFrame.new(-16.5, 3, 2.5), STONE.Shadow, Enum.Material.Slate, false, true)
		makePart(m, "HelmCheekR", Vector3.new(5.0, 22, 12), cf * CFrame.new(16.5, 3, 2.5), STONE.Shadow, Enum.Material.Slate, false, true)
		makeWedge(m, "HelmCrest", Vector3.new(6.0, 10, 16), cf * CFrame.new(0, 31, 0), STONE.Highlight, Enum.Material.Slate, false, true)
		makeWedge(m, "MustacheL", Vector3.new(6.8, 2.6, 3.2), cf * CFrame.new(-4.0, -3.6, 9.0) * CFrame.Angles(0, 0, math.rad(14)), STONE.Highlight, Enum.Material.Slate, false, true)
		makeWedge(m, "MustacheR", Vector3.new(6.8, 2.6, 3.2), cf * CFrame.new(4.0, -3.6, 9.0) * CFrame.Angles(0, 0, math.rad(-14)), STONE.Highlight, Enum.Material.Slate, false, true)
		makeWedge(m, "PointedGoatee", Vector3.new(6.4, 12.5, 5.2), cf * CFrame.new(0, -14.8, 8.6) * CFrame.Angles(math.rad(180), math.rad(180), 0), STONE.Highlight, Enum.Material.Slate, false, true)
	elseif variant == 4 then
		-- 4º: Franjas longas e pontudas emoldurando o rosto + cabelo espetado atrás
		makePart(m, "HeadbandBase", Vector3.new(32, 4.6, 12), cf * CFrame.new(0, 17.8, 3.4), STONE.Shadow, Enum.Material.Rock, false, true)
		for s = -3, 3 do
			local ang = s * 14
			makeWedge(
				m,
				"BackFlare_" .. tostring(s),
				Vector3.new(7.2, 22 - math.abs(s) * 1.5, 13),
				cf * CFrame.new(s * 6.4, 24.5 - math.abs(s) * 2.2, -3.5) * CFrame.Angles(math.rad(-10), 0, math.rad(-ang)),
				if s % 2 == 0 then STONE.Highlight else STONE.Mid,
				Enum.Material.Slate,
				false,
				true
			)
		end
		-- Longas franjas pontudas caindo diante das têmporas/bochechas + franja central dividida
		makeWedge(m, "SideBangL", Vector3.new(5.4, 24, 6.2), cf * CFrame.new(-14.6, 3.8, 8.6) * CFrame.Angles(math.rad(180), 0, math.rad(8)), STONE.Highlight, Enum.Material.Slate, false, true)
		makeWedge(m, "SideBangR", Vector3.new(5.4, 24, 6.2), cf * CFrame.new(14.6, 3.8, 8.6) * CFrame.Angles(math.rad(180), 0, math.rad(-8)), STONE.Highlight, Enum.Material.Slate, false, true)
		makeWedge(m, "FrontBangL", Vector3.new(4.8, 12, 4.2), cf * CFrame.new(-4.8, 13.8, 10.0) * CFrame.Angles(math.rad(180), 0, math.rad(14)), STONE.Highlight, Enum.Material.Slate, false, true)
		makeWedge(m, "FrontBangR", Vector3.new(4.8, 12, 4.2), cf * CFrame.new(4.8, 13.8, 10.0) * CFrame.Angles(math.rad(180), 0, math.rad(-14)), STONE.Highlight, Enum.Material.Slate, false, true)
	else
		-- 5º: Franja dividida com mechas laterais + losango central esculpido na testa
		makePart(m, "ForeheadCrown", Vector3.new(34, 9.5, 16), cf * CFrame.new(0, 23.2, -1), STONE.Mid, Enum.Material.Slate, true, true)
		makeWedge(m, "PartedBangL", Vector3.new(12, 10.5, 5.8), cf * CFrame.new(-7.6, 15.2, 8.8) * CFrame.Angles(math.rad(180), 0, math.rad(18)), STONE.Highlight, Enum.Material.Slate, false, true)
		makeWedge(m, "PartedBangR", Vector3.new(12, 10.5, 5.8), cf * CFrame.new(7.6, 15.2, 8.8) * CFrame.Angles(math.rad(180), 0, math.rad(-18)), STONE.Highlight, Enum.Material.Slate, false, true)
		makePart(m, "CheekLockL", Vector3.new(5.5, 22, 8.5), cf * CFrame.new(-15.5, 2.5, 6.2), STONE.Shadow, Enum.Material.Rock, false, true)
		makePart(m, "CheekLockR", Vector3.new(5.5, 22, 8.5), cf * CFrame.new(15.5, 2.5, 6.2), STONE.Shadow, Enum.Material.Rock, false, true)
		makePart(m, "TieTailL", Vector3.new(4.8, 14, 7.5), cf * CFrame.new(-17.8, -14, 3.5) * CFrame.Angles(0, 0, math.rad(8)), STONE.Shadow, Enum.Material.Rock, false, true)
		makePart(m, "TieTailR", Vector3.new(4.8, 14, 7.5), cf * CFrame.new(17.8, -14, 3.5) * CFrame.Angles(0, 0, math.rad(-8)), STONE.Shadow, Enum.Material.Rock, false, true)
		-- Losango central em relevo na testa
		makePart(m, "ForeheadDiamond", Vector3.new(2.6, 2.6, 1.8), cf * CFrame.new(0, 15.6, 8.9) * CFrame.Angles(0, 0, math.rad(45)), STONE.Deep, Enum.Material.Rock, false, true)
	end
end

function VillageMonument.Build(archFolder: Folder)
	local monumentModel = Instance.new("Model")
	monumentModel.Name = "GuardianCliffMonument"
	monumentModel.Parent = archFolder

	buildOrganicCliffBody(monumentModel)

	local bustXs = { -212, -106, 0, 106, 212 }
	for idx, bx in bustXs do
		buildCarvedGuardianFace(monumentModel, idx, Vector3.new(bx, 128, -396), idx)
	end
end

return VillageMonument
