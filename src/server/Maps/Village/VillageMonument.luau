--!strict
-- VillageMonument.luau
-- Monumento Geológico Integrado à Montanha Norte (Etapa 3 de 3), lendo exclusivamente VillageLayout.luau:
--   • Formação geológica contínua e irregular (Z = -155..-195, largura ~230, altura ~92) com base em
--     Workspace.Terrain (Rock/Slate), contrafortes gigantes de WedgeParts em ângulo natural (70°–82°)
--     e crista superior orgânica ondulada coberta de Grass/LeafyGrass (coroada pelas 22+ árvores de VillageNature).
--   • 5 rostos esculpidos na própria rocha em X = -72, -36, 0, +36, +72, Y = 48..54, Z = -158:
--     mesma família cromática do penhasco (118,122,128 / 96,100,108 / 74,78,86 apenas nas cavidades),
--     ZERO caixas escuras quadradas, ZERO lajes retas sobre as cabeças e transição orgânica em cunhas.

local Workspace = game:GetService("Workspace")

local VillageLayout = require(script.Parent:WaitForChild("VillageLayout"))

local VillageMonument = {}

local CLIFF_STONE = {
	Lit = Color3.fromRGB(118, 122, 128),
	Base = Color3.fromRGB(96, 100, 108),
	Cavity = Color3.fromRGB(74, 78, 86),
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
	p.Reflectance = 0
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
	w.Reflectance = 0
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

-- 1. Paredão Geológico Contínuo (Z = -155..-195, largura 230, altura ~92) + Crista Orgânica Ondulada
local function buildIntegratedMountainCliff(parent: Instance)
	local terrain = Workspace.Terrain
	local spec = VillageLayout.Monument
	local halfSpan = spec.CliffWidth * 0.5 -- 115

	-- A. Maciço rochoso em Workspace.Terrain (Rock/Slate) com ondulação multi-oitavas
	for ix = -11, 11 do
		local x = (ix / 11) * (halfSpan + 12)
		local nLow = math.noise(ix * 0.28, 1.9)
		local nHigh = math.noise(ix * 0.77 + 4.3, 3.1)
		local crestH = spec.CliffHeight + nLow * 9 + nHigh * 5 -- ~82..104, média 92
		local colW = 24 + math.abs(nHigh) * 7
		local frontOffset = if math.abs(x) <= 52 then -6.5 else (-1.5 - math.abs(ix) * 0.35)
		local coreZ = spec.FaceZ + frontOffset - 18 -- ~ -178..-184

		terrain:FillBlock(
			CFrame.new(x, crestH * 0.46 - 6, coreZ) * CFrame.Angles(nHigh * 0.08, nLow * 0.22, nLow * 0.07),
			Vector3.new(colW, crestH * 0.94 + 14, 34),
			Enum.Material.Rock
		)
		terrain:FillBlock(
			CFrame.new(x + nHigh * 3.5, crestH * 0.42 - 4, coreZ + 11) * CFrame.Angles(-nLow * 0.06, nHigh * 0.18, 0),
			Vector3.new(colW * 0.88, crestH * 0.84 + 10, 18),
			Enum.Material.Slate
		)

		-- Topo da montanha ondulado e orgânico coberto de Grass/LeafyGrass (zero régua horizontal!)
		local capY = crestH + 1.5 + nLow * 3.5
		terrain:FillBlock(
			CFrame.new(x - nLow * 3, capY, coreZ - 2) * CFrame.Angles(0.07 + nHigh * 0.06, ix * 0.33, nLow * 0.11),
			Vector3.new(colW * 0.94, 9 + math.abs(nLow) * 6, 30),
			if ix % 2 == 0 then Enum.Material.LeafyGrass else Enum.Material.Grass
		)
	end

	-- Preserva o pátio traseiro e a varanda circular da Mansão livres de voxels invasivos (Z > -160.5, |X| <= 51, Y < 45)
	terrain:FillBlock(CFrame.new(0, 25, -138), Vector3.new(104, 46, 45), Enum.Material.Air)

	-- B. Contrafortes gigantes escalonados de WedgeParts em ângulo natural (70°–82°: altura 76..92, avanço 15..26)
	local buttressModel = Instance.new("Model")
	buttressModel.Name = "GeologicalButtresses"
	buttressModel.Parent = parent

	local buttressSpecs = {
		-- Flanco Oeste (ao lado da Mansão, descendo até Z = -154)
		{ X = -114, ToeZ = -153.5, H = 86, Run = 24, W = 24, Yaw = 12, Tone = CLIFF_STONE.Base },
		{ X = -92, ToeZ = -154.0, H = 90, Run = 21, W = 24, Yaw = 7, Tone = CLIFF_STONE.Lit },
		{ X = -72, ToeZ = -155.0, H = 88, Run = 18, W = 26, Yaw = 3, Tone = CLIFF_STONE.Base },
		{ X = -54, ToeZ = -155.5, H = 91, Run = 19, W = 22, Yaw = 6, Tone = CLIFF_STONE.Lit },
		-- Atrás da Mansão (base recuada em Z = -161 subindo a ~78° até a zona dos rostos e crista)
		{ X = -34, ToeZ = -161.0, H = 92, Run = 17, W = 24, Yaw = -3, Tone = CLIFF_STONE.Base },
		{ X = -12, ToeZ = -161.2, H = 90, Run = 16, W = 24, Yaw = 2, Tone = CLIFF_STONE.Lit },
		{ X = 12, ToeZ = -161.2, H = 91, Run = 16, W = 24, Yaw = -2, Tone = CLIFF_STONE.Base },
		{ X = 34, ToeZ = -161.0, H = 92, Run = 17, W = 24, Yaw = 3, Tone = CLIFF_STONE.Lit },
		-- Flanco Leste (ao lado da Mansão, descendo até Z = -154)
		{ X = 54, ToeZ = -155.5, H = 91, Run = 19, W = 22, Yaw = -6, Tone = CLIFF_STONE.Base },
		{ X = 72, ToeZ = -155.0, H = 88, Run = 18, W = 26, Yaw = -3, Tone = CLIFF_STONE.Lit },
		{ X = 92, ToeZ = -154.0, H = 90, Run = 21, W = 24, Yaw = -7, Tone = CLIFF_STONE.Base },
		{ X = 114, ToeZ = -153.5, H = 86, Run = 24, W = 24, Yaw = -12, Tone = CLIFF_STONE.Lit },
	}

	for idx, b in buttressSpecs do
		-- A rampa inclinada do WedgePart olha para +Z (vila) quando rotacionada 180° em Y; ângulo = atan2(H, Run) ~ 74°..80°
		local centerZ = b.ToeZ - b.Run * 0.5
		makeWedge(
			buttressModel,
			"PrimaryButtress_" .. tostring(idx),
			Vector3.new(b.W, b.H + 4, b.Run),
			CFrame.new(b.X, b.H * 0.5 - 2, centerZ) * CFrame.Angles(0, math.rad(180 + b.Yaw), 0),
			b.Tone,
			Enum.Material.Rock,
			true,
			true
		)

		-- Escalonamento inferior secundário (71°–76°) quebrando linhas retas na saia do penhasco
		local skirtH = b.H * 0.44
		local skirtRun = b.Run * 0.62
		makeWedge(
			buttressModel,
			"LowerEscarpment_" .. tostring(idx),
			Vector3.new(b.W * 0.76, skirtH + 3, skirtRun),
			CFrame.new(b.X + (idx % 2 == 0 and 3.5 or -3.5), skirtH * 0.5 - 2, b.ToeZ - skirtRun * 0.42)
				* CFrame.Angles(0, math.rad(180 - b.Yaw * 0.8), math.rad(idx % 2 == 0 and 3 or -3)),
			if b.Tone == CLIFF_STONE.Lit then CLIFF_STONE.Base else CLIFF_STONE.Lit,
			Enum.Material.Slate,
			true,
			true
		)
	end

	-- Nervuras rochosas naturais entre os 5 rostos (X = -54, -18, +18, +54) fundindo os planos do penhasco
	for rIdx, rx in { -90, -54, -18, 18, 54, 90 } do
		local ribH = 44 + (rIdx % 3) * 4
		makeWedge(
			buttressModel,
			"InterFaceCrag_" .. tostring(rIdx),
			Vector3.new(11.5, ribH, 11.0),
			CFrame.new(rx, 51 + (rIdx % 2) * 2, spec.FaceZ - 3.5)
				* CFrame.Angles(0, math.rad(180 + (rIdx % 2 == 0 and 11 or -11)), math.rad(rIdx % 2 == 0 and 4 or -4)),
			if rIdx % 2 == 0 then CLIFF_STONE.Base else CLIFF_STONE.Lit,
			Enum.Material.Rock,
			true,
			true
		)
	end
end

-- 2. Rosto Esculpido Diretamente na Rocha do Penhasco (ZERO caixa escura, ZERO teto reto acima da cabeça!)
local function buildIntegratedCliffFace(parent: Instance, idx: number, centerPos: Vector3, variant: number)
	local m = Instance.new("Model")
	m.Name = "CliffElderSculpture_" .. tostring(idx)
	m.Parent = parent

	local s = 0.42
	local yawTilt = (3 - idx) * 2.5 -- leve convergência natural voltada para o centro do vale
	local cf = CFrame.new(centerPos) * CFrame.Angles(math.rad(3), math.rad(yawTilt), 0)

	local function sc(x: number, y: number, z: number): Vector3
		return Vector3.new(x * s, y * s, z * s)
	end
	local function off(x: number, y: number, z: number): CFrame
		return CFrame.new(x * s, y * s, z * s)
	end

	-- A. Cunhas de fusão orgânica com o penhasco (laterais, base do pescoço e topo inclinado para trás — SEM teto reto!)
	makeWedge(m, "RockBlendLeft", sc(13, 52, 16), cf * off(-21, 1, -3) * CFrame.Angles(0, math.rad(-118), math.rad(-5)), CLIFF_STONE.Base, Enum.Material.Rock, true, true)
	makeWedge(m, "RockBlendRight", sc(13, 52, 16), cf * off(21, 1, -3) * CFrame.Angles(0, math.rad(118), math.rad(5)), CLIFF_STONE.Base, Enum.Material.Rock, true, true)
	makeWedge(m, "UpperCragBlendL", sc(16, 18, 16), cf * off(-9, 31, -5) * CFrame.Angles(0, math.rad(172), math.rad(8)), CLIFF_STONE.Base, Enum.Material.Rock, true, true)
	makeWedge(m, "UpperCragBlendR", sc(16, 18, 16), cf * off(9, 31, -5) * CFrame.Angles(0, math.rad(-172), math.rad(-8)), CLIFF_STONE.Lit, Enum.Material.Rock, true, true)
	makeWedge(m, "CollarRockSlope", sc(36, 18, 14), cf * off(0, -24, -1) * CFrame.Angles(0, math.rad(180), 0), CLIFF_STONE.Base, Enum.Material.Rock, true, true)
	makePart(m, "NeckColumn", sc(18, 14, 13), cf * off(0, -16, -2), CLIFF_STONE.Base, Enum.Material.Slate, true, true)

	-- B. Anatomia Facial Proporcional e Limpa (mesma pedra do penhasco)
	-- Massa craniana e testa iluminada
	makePart(m, "HeadMass", sc(29, 31, 15), cf * off(0, 4, -2.5), CLIFF_STONE.Base, Enum.Material.Slate, true, true)
	makePart(m, "ForeheadLit", sc(25, 10, 7), cf * off(0, 14.8, 3.8), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)

	-- Arcada superciliar contínua e expressiva
	makePart(m, "GlabellaBrow", sc(5.6, 3.0, 4.4), cf * off(0, 9.8, 6.8), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
	makeWedge(m, "BrowRidgeL", sc(10.8, 3.0, 4.6), cf * off(-6.6, 10.0, 6.6) * CFrame.Angles(math.rad(10), math.rad(180), math.rad(-5)), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
	makeWedge(m, "BrowRidgeR", sc(10.8, 3.0, 4.6), cf * off(6.6, 10.0, 6.6) * CFrame.Angles(math.rad(10), math.rad(180), math.rad(5)), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)

	-- Cavidades orbitais sutis (Cavity apenas no fundo) + plano da pálpebra/íris em pedra
	makePart(m, "EyeSocketL", sc(8.0, 3.4, 2.6), cf * off(-6.6, 6.8, 5.2), CLIFF_STONE.Cavity, Enum.Material.Rock, false, true)
	makePart(m, "EyeSocketR", sc(8.0, 3.4, 2.6), cf * off(6.6, 6.8, 5.2), CLIFF_STONE.Cavity, Enum.Material.Rock, false, true)
	makePart(m, "EyePlaneL", sc(5.4, 1.8, 1.6), cf * off(-6.4, 6.7, 6.2), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
	makePart(m, "EyePlaneR", sc(5.4, 1.8, 1.6), cf * off(6.4, 6.7, 6.2), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)

	-- Maçãs do rosto inclinadas e têmporas chanfradas
	makeWedge(m, "CheekPlaneL", sc(9.6, 11.2, 6.8), cf * off(-9.6, 1.8, 5.2) * CFrame.Angles(0, math.rad(-115), math.rad(-7)), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
	makeWedge(m, "CheekPlaneR", sc(9.6, 11.2, 6.8), cf * off(9.6, 1.8, 5.2) * CFrame.Angles(0, math.rad(115), math.rad(7)), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)

	-- Nariz em pirâmide estreita (dorso central + duas abas laterais inclinadas + sombra inferior discreta)
	makeWedge(m, "NoseBridge", sc(3.6, 10.4, 5.2), cf * off(0, 3.8, 8.2) * CFrame.Angles(0, math.rad(180), 0), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
	makeWedge(m, "NoseWingL", sc(2.2, 7.6, 3.6), cf * off(-1.9, 2.2, 7.2) * CFrame.Angles(0, math.rad(-105), 0), CLIFF_STONE.Base, Enum.Material.Slate, false, true)
	makeWedge(m, "NoseWingR", sc(2.2, 7.6, 3.6), cf * off(1.9, 2.2, 7.2) * CFrame.Angles(0, math.rad(105), 0), CLIFF_STONE.Base, Enum.Material.Slate, false, true)
	makePart(m, "UnderNoseShadow", sc(3.8, 1.1, 2.4), cf * off(0, -1.8, 7.8), CLIFF_STONE.Cavity, Enum.Material.Rock, false, true)

	-- Boca esculpida limpa (sem blocos pretos exagerados!)
	makeWedge(m, "UpperLipPlane", sc(7.6, 2.0, 2.4), cf * off(0, -3.4, 7.2) * CFrame.Angles(0, math.rad(180), 0), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
	makePart(m, "MouthCrease", sc(7.2, 0.85, 1.4), cf * off(0, -4.7, 7.1), CLIFF_STONE.Cavity, Enum.Material.Rock, false, true)
	makePart(m, "LowerLipPlane", sc(5.8, 1.4, 1.9), cf * off(0, -5.9, 7.0), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)

	-- Queixo afilado e mandíbula angulada com WedgeParts + sombra sob o queixo
	makeWedge(m, "TaperedChinFront", sc(7.6, 5.6, 4.8), cf * off(0, -9.4, 6.1) * CFrame.Angles(math.rad(180), math.rad(180), 0), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
	makeWedge(m, "ChinTaperL", sc(6.5, 5.4, 6.8), cf * off(-4.6, -9.4, 4.8) * CFrame.Angles(math.rad(180), math.rad(118), 0), CLIFF_STONE.Base, Enum.Material.Slate, false, true)
	makeWedge(m, "ChinTaperR", sc(6.5, 5.4, 6.8), cf * off(4.6, -9.4, 4.8) * CFrame.Angles(math.rad(180), math.rad(-118), 0), CLIFF_STONE.Base, Enum.Material.Slate, false, true)
	makeWedge(m, "JawAngleL", sc(10.5, 10.6, 9.5), cf * off(-8.8, -6.2, 2.6) * CFrame.Angles(math.rad(180), math.rad(96), 0), CLIFF_STONE.Base, Enum.Material.Slate, true, true)
	makeWedge(m, "JawAngleR", sc(10.5, 10.6, 9.5), cf * off(8.8, -6.2, 2.6) * CFrame.Angles(math.rad(180), math.rad(-96), 0), CLIFF_STONE.Base, Enum.Material.Slate, true, true)
	makePart(m, "UnderChinCavity", sc(8.4, 2.2, 4.4), cf * off(0, -12.4, 3.6), CLIFF_STONE.Cavity, Enum.Material.Rock, false, true)

	-- C. Os 5 Penteados e Acessórios Icônicos integrados sem placas quadradas sobrando no topo
	if variant == 1 then
		-- 1º Ancião: faixa frontal esculpida + cabelos longos lisos emoldurando o rosto
		makePart(m, "CarvedBand", sc(28.5, 4.6, 10.5), cf * off(0, 16.4, 2.8), CLIFF_STONE.Base, Enum.Material.Rock, false, true)
		makePart(m, "BandEmblemPlate", sc(11.5, 3.6, 1.6), cf * off(0, 16.4, 8.1), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
		makeWedge(m, "CrownSlopeL", sc(14.5, 9.5, 15.0), cf * off(-7.2, 22.8, -1.2) * CFrame.Angles(0, math.rad(165), math.rad(8)), CLIFF_STONE.Base, Enum.Material.Rock, true, true)
		makeWedge(m, "CrownSlopeR", sc(14.5, 9.5, 15.0), cf * off(7.2, 22.8, -1.2) * CFrame.Angles(0, math.rad(-165), math.rad(-8)), CLIFF_STONE.Base, Enum.Material.Rock, true, true)
		for _, side in { -1, 1 } do
			local tag = if side < 0 then "L" else "R"
			makeWedge(m, "UpperHairLock_" .. tag, sc(6.8, 20.0, 10.5), cf * off(side * 15.4, 7.0, 2.4) * CFrame.Angles(0, math.rad(180), math.rad(-side * 5)), CLIFF_STONE.Base, Enum.Material.Rock, false, true)
			makeWedge(m, "LowerHairLock_" .. tag, sc(6.2, 21.0, 9.5), cf * off(side * 16.2, -11.5, 2.0) * CFrame.Angles(math.rad(180), math.rad(180), math.rad(side * 4)), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
		end
	elseif variant == 2 then
		-- 2º Ancião: protetor facial lateral/mandibular + mechas espetadas integradas à encosta
		makePart(m, "ForeheadGuard", sc(28.0, 4.4, 10.2), cf * off(0, 16.0, 2.8), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
		for sp = -3, 3 do
			local spikeH = 16.5 - math.abs(sp) * 1.8
			makeWedge(
				m,
				"HairSpike_" .. tostring(sp),
				sc(5.2, spikeH, 11.5),
				cf * off(sp * 4.1, 24.0 - math.abs(sp) * 0.8, -1.5) * CFrame.Angles(math.rad(-16), math.rad(180), math.rad(-sp * 9)),
				if sp % 2 == 0 then CLIFF_STONE.Lit else CLIFF_STONE.Base,
				Enum.Material.Slate,
				false,
				true
			)
		end
		for _, side in { -1, 1 } do
			local tag = if side < 0 then "L" else "R"
			makePart(m, "CheekArmor_" .. tag, sc(3.6, 17.5, 8.2), cf * off(side * 13.8, 3.8, 4.8), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
			makeWedge(m, "JawArmor_" .. tag, sc(3.8, 8.5, 9.4), cf * off(side * 10.6, -7.6, 5.8) * CFrame.Angles(0, math.rad(side * 90), math.rad(side * 26)), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
		end
	elseif variant == 3 then
		-- 3º Ancião: elmo cerimonial angulado + abas laterais + cavanhaque pontudo esculpido
		makeWedge(m, "HelmSlopeL", sc(16.0, 12.0, 16.0), cf * off(-7.8, 21.5, -0.5) * CFrame.Angles(0, math.rad(162), math.rad(10)), CLIFF_STONE.Base, Enum.Material.Rock, true, true)
		makeWedge(m, "HelmSlopeR", sc(16.0, 12.0, 16.0), cf * off(7.8, 21.5, -0.5) * CFrame.Angles(0, math.rad(-162), math.rad(-10)), CLIFF_STONE.Base, Enum.Material.Rock, true, true)
		makePart(m, "HelmVisorBand", sc(29.5, 4.2, 10.8), cf * off(0, 15.8, 3.6), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
		makeWedge(m, "HelmCenterCrest", sc(5.0, 9.5, 11.5), cf * off(0, 25.5, 1.2) * CFrame.Angles(0, math.rad(180), 0), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
		for _, side in { -1, 1 } do
			local tag = if side < 0 then "L" else "R"
			makeWedge(m, "HelmFlap_" .. tag, sc(4.4, 19.5, 9.8), cf * off(side * 14.6, 2.5, 2.4) * CFrame.Angles(0, math.rad(side * 90), 0), CLIFF_STONE.Base, Enum.Material.Slate, false, true)
		end
		makeWedge(m, "PointedGoatee", sc(5.2, 10.2, 4.4), cf * off(0, -13.5, 7.2) * CFrame.Angles(math.rad(180), math.rad(180), 0), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
	elseif variant == 4 then
		-- 4º Ancião: cabelo espetado dinâmico + duas longas franjas laterais afiadas em cunha
		makePart(m, "ForeheadProtector", sc(27.5, 4.2, 9.8), cf * off(0, 16.0, 3.0), CLIFF_STONE.Base, Enum.Material.Rock, false, true)
		for sp = -3, 3 do
			local ang = sp * 13
			makeWedge(
				m,
				"SweptSpike_" .. tostring(sp),
				sc(6.2, 18.0 - math.abs(sp) * 1.4, 12.0),
				cf * off(sp * 5.2, 23.0 - math.abs(sp) * 1.8, -2.0) * CFrame.Angles(math.rad(-14), math.rad(180), math.rad(-ang)),
				if sp % 2 == 0 then CLIFF_STONE.Lit else CLIFF_STONE.Base,
				Enum.Material.Slate,
				false,
				true
			)
		end
		for _, side in { -1, 1 } do
			local tag = if side < 0 then "L" else "R"
			makeWedge(m, "FramingBang_" .. tag, sc(4.8, 22.0, 5.8), cf * off(side * 13.2, 2.8, 7.2) * CFrame.Angles(math.rad(180), math.rad(180), math.rad(side * 7)), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
			makeWedge(m, "InnerForeheadBang_" .. tag, sc(4.0, 9.8, 3.8), cf * off(side * 4.4, 12.8, 8.4) * CFrame.Angles(math.rad(180), math.rad(180), math.rad(side * 14)), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
		end
	else
		-- 5ª Anciã: franja repartida ao centro em cunhas suaves + mechas longas laterais + pequeno losango na testa
		makeWedge(m, "CrownPartL", sc(15.0, 10.5, 14.5), cf * off(-7.4, 21.8, -0.8) * CFrame.Angles(0, math.rad(165), math.rad(9)), CLIFF_STONE.Base, Enum.Material.Slate, true, true)
		makeWedge(m, "CrownPartR", sc(15.0, 10.5, 14.5), cf * off(7.4, 21.8, -0.8) * CFrame.Angles(0, math.rad(-165), math.rad(-9)), CLIFF_STONE.Base, Enum.Material.Slate, true, true)
		for _, side in { -1, 1 } do
			local tag = if side < 0 then "L" else "R"
			makeWedge(m, "SweptBang_" .. tag, sc(10.6, 10.2, 5.4), cf * off(side * 7.2, 14.6, 7.2) * CFrame.Angles(math.rad(180), math.rad(180), math.rad(side * 18)), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
			makeWedge(m, "SideTailUpper_" .. tag, sc(5.4, 19.5, 8.2), cf * off(side * 14.4, 2.2, 5.2) * CFrame.Angles(0, math.rad(180), math.rad(-side * 5)), CLIFF_STONE.Base, Enum.Material.Rock, false, true)
			makeWedge(m, "SideTailLower_" .. tag, sc(4.6, 13.5, 7.2), cf * off(side * 16.0, -12.6, 3.2) * CFrame.Angles(math.rad(180), math.rad(180), math.rad(side * 8)), CLIFF_STONE.Lit, Enum.Material.Slate, false, true)
		end
		makePart(m, "ForeheadDiamond", sc(2.2, 2.2, 1.4), cf * off(0, 14.6, 7.5) * CFrame.Angles(0, 0, math.rad(45)), CLIFF_STONE.Cavity, Enum.Material.Rock, false, true)
	end
end

function VillageMonument.Build(archFolder: Folder)
	local monumentModel = Instance.new("Model")
	monumentModel.Name = "IntegratedCliffMonument"
	monumentModel.Parent = archFolder

	buildIntegratedMountainCliff(monumentModel)

	local spec = VillageLayout.Monument
	for idx, bx in spec.BustXs do
		local by = spec.BustYs[idx] or 50.0
		buildIntegratedCliffFace(monumentModel, idx, Vector3.new(bx, by, spec.FaceZ), idx)
	end
end

return VillageMonument
