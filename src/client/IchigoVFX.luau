--!strict

-- VFX próprios do Ichigo Kurosaki (Soul Society - Resgate da Rukia):
-- Rastros de Reiatsu da Zangetsu, Shunpo instantâneo e Getsuga Tensho (azul-celeste na Shikai, negro-carmesim no Bankai).

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local IchigoVFX = {}

local activeVisibilityRestores: { [Model]: () -> () } = {}
local orbitTokens: { [Model]: number } = {}

local REIATSU_CORE = Color3.fromRGB(235, 250, 255)
local REIATSU_BLUE = Color3.fromRGB(65, 195, 255)
local BANKAI_BLACK = Color3.fromRGB(12, 8, 14)
local BANKAI_RED = Color3.fromRGB(225, 28, 52)

local function makeVFXFolder(): Folder
	local existing = Workspace:FindFirstChild("AnimeVFXFolder")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "AnimeVFXFolder"
	folder.Parent = Workspace
	return folder
end

local function isBankaiSkin(character: Model): boolean
	local skin = character:GetAttribute("SkinId")
	return skin == "Bankai" or skin == "HollowMask"
end

function IchigoVFX.AttachSwordTrail(character: Model, duration: number, heavy: boolean?)
	local swordModel = character:FindFirstChild("ZangetsuSword")
	local blade = if swordModel then swordModel:FindFirstChild("BladeBody") else nil
	local bankai = isBankaiSkin(character)
	local coreCol = if bankai then BANKAI_BLACK else REIATSU_CORE
	local edgeCol = if bankai then BANKAI_RED else REIATSU_BLUE

	if blade and blade:IsA("BasePart") then
		local baseAtt = blade:FindFirstChild("SwordBase")
		local tipAtt = blade:FindFirstChild("SwordTip")
		if baseAtt and baseAtt:IsA("Attachment") and tipAtt and tipAtt:IsA("Attachment") then
			local trail = Instance.new("Trail")
			trail.Attachment0 = baseAtt
			trail.Attachment1 = tipAtt
			trail.Lifetime = if heavy then 0.24 else 0.16
			trail.MinLength = 0.04
			trail.FaceCamera = false
			trail.LightEmission = 0.85
			trail.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, edgeCol),
				ColorSequenceKeypoint.new(0.45, coreCol),
				ColorSequenceKeypoint.new(1, edgeCol),
			})
			trail.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.05),
				NumberSequenceKeypoint.new(0.55, 0.35),
				NumberSequenceKeypoint.new(1, 1),
			})
			trail.Parent = blade

			task.delay(duration, function()
				if trail.Parent then
					trail.Enabled = false
				end
				Debris:AddItem(trail, 0.26)
			end)
			return
		end
	end

	AnimeVFX.AttachLimbTrail(character, "RightHand", coreCol, edgeCol, duration, if heavy then 1.2 else 0.85)
end

function IchigoVFX.SpawnM1Reiatsu(character: Model, comboStep: number)
	local isFinisher = comboStep >= 5
	IchigoVFX.AttachSwordTrail(character, if isFinisher then 0.42 else 0.24, isFinisher)
end

function IchigoVFX.SpawnM1Slash(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local bankai = isBankaiSkin(character)
	local coreCol = if bankai then BANKAI_BLACK else REIATSU_CORE
	local edgeCol = if bankai then BANKAI_RED else REIATSU_BLUE

	if comboStep >= 5 then
		local slamPos = root.Position + root.CFrame.LookVector * 3.8 + Vector3.new(0, -1.6, 0)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 1.0, 6.4, 0.85, edgeCol, 0.28)
		AnimeVFX.SpawnGroundCrater(slamPos - Vector3.new(0, 1.0, 0), 4.8, 8)
		AnimeVFX.SpawnGroundCrack(slamPos, root.CFrame.LookVector, 9.5, edgeCol)
		AnimeVFX.SpawnSparkShards(slamPos + Vector3.new(0, 1.0, 0), 10, REIATSU_CORE, edgeCol, 28, 0.72, 0.14)
	else
		local tilt = if comboStep == 1
			then CFrame.Angles(0, 0, math.rad(34))
			elseif comboStep == 2 then CFrame.Angles(0, 0, math.rad(-34))
			elseif comboStep == 3 then CFrame.Angles(0, 0, math.rad(4))
			else CFrame.Angles(0, 0, math.rad(-8))
		local cf = root.CFrame * CFrame.new(0, 0.25, -2.8) * tilt
		AnimeVFX.SpawnCrescentSlash(cf, 1.6, 4.9, 175, 0.68, coreCol, edgeCol, 0.20, if comboStep % 2 == 0 then 36 else -36)
	end
end

function IchigoVFX.SpawnShunpoDash(character: Model, duration: number)
	-- Rastro discreto preparado na espada para quando o Ichigo reaparecer no corte
	task.delay(math.max(0.02, duration * 0.75), function()
		if character.Parent then
			IchigoVFX.AttachSwordTrail(character, 0.24, true)
		end
	end)
end

-- Shunpo autêntico de Bleach: o personagem some momentaneamente e deixa apenas "riscos pretos" finos no lugar de origem
function IchigoVFX.RestoreVisibility(character: Model)
	local restore = activeVisibilityRestores[character]
	if restore then
		activeVisibilityRestores[character] = nil
		restore()
	end
end

local function hideCharacterTemporarily(character: Model): () -> ()
	IchigoVFX.RestoreVisibility(character)

	local savedPartT: { [BasePart]: number } = {}
	local savedDecalT: { [Decal]: number } = {}
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") then
			if desc.Transparency < 0.99 then
				savedPartT[desc] = desc.Transparency
				desc.Transparency = 1
			end
		elseif desc:IsA("Decal") or desc:IsA("Texture") then
			if (desc :: Decal).Transparency < 0.99 then
				savedDecalT[desc :: Decal] = (desc :: Decal).Transparency
				;(desc :: Decal).Transparency = 1
			end
		end
	end
	local outline = character:FindFirstChild("AnimeCelOutline")
	local outlineWasEnabled = false
	if outline and outline:IsA("Highlight") then
		outlineWasEnabled = outline.Enabled
		outline.Enabled = false
	end

	local restored = false
	local function restoreNow()
		if restored then
			return
		end
		restored = true
		if activeVisibilityRestores[character] == restoreNow then
			activeVisibilityRestores[character] = nil
		end
		for part, origT in savedPartT do
			if part.Parent then
				part.Transparency = origT
			end
		end
		for dec, origT in savedDecalT do
			if dec.Parent then
				dec.Transparency = origT
			end
		end
		if outline and outline:IsA("Highlight") and outline.Parent then
			outline.Enabled = outlineWasEnabled
		end
	end
	activeVisibilityRestores[character] = restoreNow
	return restoreNow
end

local function spawnShunpoStreaks(vanishPos: Vector3, aimDir: Vector3)
	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
	local folder = makeVFXFolder()
	local originCF = CFrame.lookAt(vanishPos, vanishPos + dir)
	local streakModel = Instance.new("Model")
	streakModel.Name = "ShunpoBlackStreaks"
	streakModel.Parent = folder

	type StreakInfo = {
		Part: Part,
		BaseCF: CFrame,
		W: number,
		H: number,
		L: number,
		Drift: Vector3,
	}
	local streaks: { StreakInfo } = {}
	local streakCount = 14
	local inkBlack = Color3.fromRGB(5, 5, 8)

	for i = 1, streakCount do
		local st = Instance.new("Part")
		st.Color = inkBlack
		st.Material = Enum.Material.SmoothPlastic
		st.Transparency = 0.04
		st.Anchored = true
		st.CanCollide = false
		st.CanQuery = false
		st.CanTouch = false
		st.CastShadow = false

		local ox = (math.random() - 0.5) * 3.0
		local oy = (math.random() - 0.5) * 3.8
		local oz = (math.random() - 0.5) * 1.4
		local isVertical = (i % 3 == 0)
		local w = 0.05 + math.random() * 0.04
		local h = if isVertical then (3.4 + math.random() * 2.4) else (0.06 + math.random() * 0.05)
		local l = if isVertical then (0.08 + math.random() * 0.06) else (3.6 + math.random() * 3.2)
		local tilt = CFrame.Angles(
			math.rad((math.random() - 0.5) * 16),
			math.rad((math.random() - 0.5) * 18),
			math.rad((math.random() - 0.5) * 12)
		)
		local baseCF = originCF * CFrame.new(ox, oy, oz) * tilt
		st.Size = Vector3.new(w, h, l)
		st.CFrame = baseCF
		st.Parent = streakModel

		table.insert(streaks, {
			Part = st,
			BaseCF = baseCF,
			W = w,
			H = h,
			L = l,
			Drift = (dir * (2.2 + math.random() * 2.5)) + Vector3.new(0, (math.random() - 0.4) * 1.2, 0),
		})
	end

	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.08, 3.8, 3.8)
	ring.CFrame = CFrame.new(vanishPos - Vector3.new(0, 2.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Color = inkBlack
	ring.Material = Enum.Material.SmoothPlastic
	ring.Transparency = 0.18
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Parent = streakModel

	local life = 0.40
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - t0
		local p = math.clamp(elapsed / life, 0, 1)
		if p >= 1 then
			conn:Disconnect()
			streakModel:Destroy()
			return
		end
		local stretch = if p < 0.25 then (0.85 + p * 1.4) else (1.20 - (p - 0.25) * 0.55)
		local thin = math.max(0.15, 1 - p * 0.82)
		local fade = p ^ 1.35
		for _, info in streaks do
			info.Part.Size = Vector3.new(info.W * thin, info.H * thin, info.L * stretch)
			info.Part.CFrame = info.BaseCF + info.Drift * (p * 0.35)
			info.Part.Transparency = math.clamp(0.04 + fade * 0.96, 0, 1)
		end
		local ringR = 3.8 * (1 + p * 0.6)
		ring.Size = Vector3.new(0.06, ringR, ringR)
		ring.Transparency = math.clamp(0.18 + fade * 0.82, 0, 1)
	end)
end

function IchigoVFX.SpawnShunpoBlink(character: Model, vanishPos: Vector3, aimDir: Vector3, vanishDuration: number, noSlash: boolean?)
	local restoreNow = hideCharacterTemporarily(character)
	spawnShunpoStreaks(vanishPos, aimDir)

	task.delay(vanishDuration, function()
		if activeVisibilityRestores[character] ~= restoreNow then
			return
		end
		restoreNow()
		local reappearRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if reappearRoot and not noSlash then
			local bankai = isBankaiSkin(character)
			local edgeCol = if bankai then BANKAI_RED else REIATSU_BLUE
			local coreCol = if bankai then BANKAI_BLACK else REIATSU_CORE
			AnimeVFX.SpawnCrescentSlash(reappearRoot.CFrame * CFrame.new(0, 0.2, -2.5) * CFrame.Angles(0, 0, math.rad(28)), 1.5, 5.2, 175, 0.65, coreCol, edgeCol, 0.20, 32)
		end
	end)
end

-- Órbita contínua da Skill 4: fica invisível em velocidade e pisca visível brevemente; ao sumir de volta deixa pós-imagem e riscos pretos
function IchigoVFX.StartContinuousOrbitInvis(character: Model, vanishPos: Vector3, aimDir: Vector3)
	orbitTokens[character] = (orbitTokens[character] or 0) + 1
	spawnShunpoStreaks(vanishPos, aimDir)
	hideCharacterTemporarily(character)
end

function IchigoVFX.StopContinuousOrbitInvis(character: Model)
	orbitTokens[character] = nil
	IchigoVFX.RestoreVisibility(character)
end

function IchigoVFX.FlashOrbitVisibleAndClone(character: Model, targetPos: Vector3, visibleDuration: number, afterimageDuration: number)
	local tok = orbitTokens[character]
	if not tok then
		return
	end
	IchigoVFX.RestoreVisibility(character)

	task.delay(visibleDuration, function()
		if orbitTokens[character] ~= tok or not character.Parent then
			return
		end
		local curRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not curRoot then
			return
		end
		-- No momento em que pisca de volta para invisível, grava sua silhueta na direção da órbita (cabeça olhando o inimigo) + riscos do Shunpo
		IchigoVFX.SpawnOrbitAfterimage(character, curRoot.CFrame, targetPos, afterimageDuration)
		spawnShunpoStreaks(curRoot.Position, curRoot.CFrame.LookVector)
		hideCharacterTemporarily(character)
	end)
end

-- Pós-imagem rápida do cerco Shunpo (estilo luta Ichigo vs Byakuya: silhueta atrasada + Zangetsu apontada para o alvo)
local ORBIT_LIMBS: { [string]: boolean } = {
	UpperTorso = true,
	LowerTorso = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
}

function IchigoVFX.SpawnOrbitAfterimage(character: Model, ghostCF: CFrame, targetPos: Vector3, duration: number)
	local curRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not curRoot then
		return
	end
	local folder = makeVFXFolder()
	local ghostModel = Instance.new("Model")
	ghostModel.Name = "IchigoSpeedAfterimage"
	ghostModel.Parent = folder

	local bankai = isBankaiSkin(character)
	local ghostBodyCol = if bankai then Color3.fromRGB(22, 14, 24) else Color3.fromRGB(16, 22, 34)
	local ghostRimCol = if bankai then BANKAI_RED else REIATSU_BLUE
	local ghostHairCol = Color3.fromRGB(215, 112, 38)

	-- Corpo da pós-imagem mantém EXATAMENTE a direção que o Ichigo estava indo (`ghostCF`);
	-- apenas a cabeça vira lateralmente olhando para o inimigo
	local posedCF = ghostCF
	local rootInv = curRoot.CFrame:Inverse()

	local ghostParts: { { Part: BasePart, BaseT: number } } = {}
	local function addGhostBox(name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, baseT: number)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = col
		p.Material = mat
		p.Transparency = baseT
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = ghostModel
		table.insert(ghostParts, { Part = p, BaseT = baseT })
	end

	for _, child in character:GetChildren() do
		if child:IsA("BasePart") and ORBIT_LIMBS[child.Name] then
			local relCF = rootInv * child.CFrame
			addGhostBox(child.Name, child.Size * 0.96, posedCF * relCF, ghostBodyCol, Enum.Material.SmoothPlastic, 0.34)
		end
	end

	local headWorldPos = (posedCF * CFrame.new(0, 1.52, -0.05)).Position
	local flatHeadLook = Vector3.new(targetPos.X, headWorldPos.Y, targetPos.Z)
	local headCF = if (flatHeadLook - headWorldPos).Magnitude > 0.05
		then CFrame.lookAt(headWorldPos, flatHeadLook)
		else (posedCF * CFrame.new(0, 1.52, -0.05))
	addGhostBox("GhostHead", Vector3.new(1.06, 1.08, 1.06), headCF, ghostBodyCol, Enum.Material.SmoothPlastic, 0.36)
	addGhostBox("GhostHair", Vector3.new(1.28, 0.72, 1.30), headCF * CFrame.new(0, 0.40, 0.03), ghostHairCol, Enum.Material.SmoothPlastic, 0.42)

	local rightHand = character:FindFirstChild("RightHand") :: BasePart?
	local swordCF = if rightHand
		then (posedCF * (rootInv * rightHand.CFrame) * CFrame.new(0, -0.22, -2.55) * CFrame.Angles(0, 0, math.pi))
		else (posedCF * CFrame.new(1.25, -0.15, 2.35) * CFrame.Angles(math.rad(16), 0, math.pi))

	local swordWedge = Instance.new("WedgePart")
	swordWedge.Name = "GhostZangetsu"
	swordWedge.Size = Vector3.new(0.10, 0.84, 5.10)
	swordWedge.CFrame = swordCF
	swordWedge.Color = ghostRimCol
	swordWedge.Material = Enum.Material.Neon
	swordWedge.Transparency = 0.42
	swordWedge.Anchored = true
	swordWedge.CanCollide = false
	swordWedge.CanQuery = false
	swordWedge.CanTouch = false
	swordWedge.CastShadow = false
	swordWedge.Parent = ghostModel
	table.insert(ghostParts, { Part = swordWedge, BaseT = 0.42 })

	local startClock = os.clock()
	local life = math.max(0.25, duration)
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local p = math.clamp((os.clock() - startClock) / life, 0, 1)
		if p >= 1 then
			conn:Disconnect()
			ghostModel:Destroy()
			return
		end
		local fadeEase = p ^ 1.45
		for _, item in ghostParts do
			item.Part.Transparency = math.clamp(item.BaseT + (1 - item.BaseT) * fadeEase, 0, 1)
		end
	end)
end

local activeGetsugaWaves: { [string]: (Vector3?) -> () } = {}

function IchigoVFX.StopGetsugaWave(projId: string, hitPos: Vector3?)
	local fn = activeGetsugaWaves[projId]
	if fn then
		activeGetsugaWaves[projId] = nil
		fn(hitPos)
	end
end

-- Projétil Getsuga Tensho evoluído: gigante, mais espesso no dorso (+Z), gume fino cortante à frente (-Z) em formato de lua crescente
function IchigoVFX.SpawnGetsugaWave(startPos: Vector3, aimDir: Vector3, travelDistance: number, duration: number, bankaiColors: boolean, projId: string?)
	local folder = makeVFXFolder()
	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
	local baseCF = CFrame.lookAt(startPos, startPos + dir)
	local coreCol = if bankaiColors then BANKAI_BLACK else REIATSU_CORE
	local edgeCol = if bankaiColors then BANKAI_RED else REIATSU_BLUE

	local waveModel = Instance.new("Model")
	waveModel.Name = "GetsugaWaveVFX"
	waveModel.Parent = folder

	local segCount = 11
	local arcRad = math.rad(134)
	local radius = 8.4
	local segParts: { { Part: BasePart, LocalOffset: CFrame, BaseT: number } } = {}

	local function addMirroredBevelPair(localPos: Vector3, segRot: CFrame, wingW: number, halfThick: number, depth: number, zOff: number, col: Color3, mat: Enum.Material, trans: number)
		for _, isBottom in { false, true } do
			local w = Instance.new("WedgePart")
			w.Size = Vector3.new(wingW, halfThick, depth)
			w.Color = col
			w.Material = mat
			w.Transparency = trans
			w.Anchored = true
			w.CanCollide = false
			w.CanQuery = false
			w.CanTouch = false
			w.CastShadow = false
			w.Parent = waveModel

			local ySign = if isBottom then -1 else 1
			local rotFlip = if isBottom then CFrame.Angles(0, 0, math.pi) else CFrame.identity
			local localCF = CFrame.new(localPos) * segRot * CFrame.new(0, ySign * halfThick * 0.5, zOff) * rotFlip
			table.insert(segParts, { Part = w, LocalOffset = localCF, BaseT = trans })
		end
	end

	for i = 1, segCount do
		local u = (i - 1) / (segCount - 1) - 0.5
		local angle = u * arcRad
		local taper = math.sin(((i - 0.5) / segCount) * math.pi) ^ 0.72
		local localPos = Vector3.new(math.sin(angle) * radius, 0, -math.cos(angle) * radius + radius * 0.52)
		local segRot = CFrame.Angles(0, -angle, 0)

		local wingW = 2.68 * taper + 0.55
		addMirroredBevelPair(localPos, segRot, wingW, 1.05 * taper + 0.16, 5.4 * taper + 1.1, 0.25, edgeCol, Enum.Material.Neon, 0.10)
		local coreMat = if bankaiColors then Enum.Material.SmoothPlastic else Enum.Material.Neon
		addMirroredBevelPair(localPos, segRot, wingW * 0.88, 0.62 * taper + 0.10, 4.6 * taper + 0.9, -0.10, coreCol, coreMat, 0.0)
	end

	AnimeVFX.SpawnCrescentSlash(baseCF * CFrame.Angles(0, 0, math.rad(70)), 2.2, 10.4, 165, 1.25, coreCol, edgeCol, 0.26, 30)
	AnimeVFX.SpawnShockwaveRing(baseCF * CFrame.Angles(math.rad(90), 0, 0), 1.8, 9.8, 0.95, edgeCol, 0.26)

	local startClock = os.clock()
	local lastSpark = 0
	local stopped = false
	local conn: RBXScriptConnection

	local function finishGetsuga(hitPos: Vector3?)
		if stopped then
			return
		end
		stopped = true
		if projId then
			activeGetsugaWaves[projId] = nil
		end
		conn:Disconnect()
		waveModel:Destroy()
		if hitPos then
			AnimeVFX.SpawnCelBurst(hitPos, 2.2, 11.0, coreCol, edgeCol, 0.28, 16)
			AnimeVFX.SpawnSparkShards(hitPos, 10, REIATSU_CORE, edgeCol, 36, 0.42, 0.10)
		end
	end

	if projId then
		activeGetsugaWaves[projId] = finishGetsuga
	end

	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / duration, 0, 1)
		if p >= 1 then
			finishGetsuga(nil)
			return
		end
		local curOrigin = startPos + dir * (travelDistance * p)
		local curCF = CFrame.lookAt(curOrigin, curOrigin + dir) * CFrame.Angles(0, 0, math.rad(70))
		local fade = if p > 0.78 then ((p - 0.78) / 0.22) else 0
		for _, entry in segParts do
			entry.Part.CFrame = curCF * entry.LocalOffset
			entry.Part.Transparency = math.clamp(entry.BaseT + (1 - entry.BaseT) * fade, 0, 1)
		end
		if os.clock() - lastSpark >= 0.048 then
			lastSpark = os.clock()
			AnimeVFX.SpawnSparkShards(curOrigin, 3, REIATSU_CORE, edgeCol, 22, 0.34, 0.18)
			if curOrigin.Y < 9.5 then
				AnimeVFX.SpawnDustBurst(Vector3.new(curOrigin.X, 0.2, curOrigin.Z), nil, 3)
			end
		end
	end)
end

-- Skill 3: Crava a Zangetsu no chão à frente, a espada brilha em azul e detona um Getsuga circular em área
function IchigoVFX.SpawnGetsugaGround(character: Model, slamTime: number, blastTime: number, totalDuration: number)
	local folder = makeVFXFolder()
	IchigoVFX.AttachSwordTrail(character, slamTime + 0.12, true)

	task.delay(math.max(0.02, slamTime - 0.06), function()
		if not character.Parent then
			return
		end
		local swordModel = character:FindFirstChild("ZangetsuSword")
		if swordModel and swordModel:IsA("Model") then
			local glow = Instance.new("Highlight")
			glow.Name = "GetsugaGroundSwordGlow"
			glow.Adornee = swordModel
			glow.FillColor = REIATSU_BLUE
			glow.OutlineColor = REIATSU_CORE
			glow.FillTransparency = 0.08
			glow.OutlineTransparency = 0
			glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			glow.Parent = swordModel
			Debris:AddItem(glow, math.max(0.25, totalDuration - slamTime + 0.1))

			local bladeBody = swordModel:FindFirstChild("BladeBody") :: BasePart?
			if bladeBody then
				local pLight = Instance.new("PointLight")
				pLight.Color = REIATSU_BLUE
				pLight.Range = 22
				pLight.Brightness = 5.5
				pLight.Parent = bladeBody
				Debris:AddItem(pLight, math.max(0.25, totalDuration - slamTime + 0.1))
			end
		end

		local curRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if curRoot then
			local strikePos = (curRoot.CFrame * CFrame.new(0, -2.90, -1.38)).Position
			AnimeVFX.SpawnShockwaveRing(CFrame.new(strikePos), 0.6, 8.5, 0.65, REIATSU_BLUE, 0.22)
			AnimeVFX.SpawnGroundCrack(strikePos, curRoot.CFrame.LookVector, 9.0, REIATSU_BLUE)
			AnimeVFX.SpawnSparkShards(strikePos + Vector3.new(0, 0.5, 0), 10, REIATSU_CORE, REIATSU_BLUE, 26, 0.45, 0.16)
		end
	end)

	task.delay(blastTime, function()
		if not character.Parent then
			return
		end
		local curRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not curRoot then
			return
		end

		local blastOrigin = (curRoot.CFrame * CFrame.new(0, -1.8, -1.2)).Position
		AnimeVFX.PlayImpactFrame(REIATSU_BLUE, 0.085, false)
		AnimeVFX.FlashSpeedLines(REIATSU_BLUE, 0.34, 0.78)
		AnimeVFX.FlashCharacterRim(character, REIATSU_BLUE, 0.45)

		AnimeVFX.SpawnCelBurst(blastOrigin + Vector3.new(0, 2.2, 0), 3.0, 21.0, REIATSU_CORE, REIATSU_BLUE, 0.46, 26)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(blastOrigin), 2.2, 22.0, 1.5, REIATSU_BLUE, 0.40)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(blastOrigin + Vector3.new(0, 1.4, 0)), 1.6, 17.5, 1.2, REIATSU_CORE, 0.34)
		AnimeVFX.SpawnGroundCrater(blastOrigin - Vector3.new(0, 0.4, 0), 11.5, 14)

		local spikeModel = Instance.new("Model")
		spikeModel.Name = "GetsugaGroundPillar"
		spikeModel.Parent = folder

		local pillar = Instance.new("Part")
		pillar.Shape = Enum.PartType.Cylinder
		pillar.Size = Vector3.new(28, 7.5, 7.5)
		pillar.CFrame = CFrame.new(blastOrigin + Vector3.new(0, 12, 0)) * CFrame.Angles(0, 0, math.rad(90))
		pillar.Color = REIATSU_BLUE
		pillar.Material = Enum.Material.Neon
		pillar.Transparency = 0.22
		pillar.Anchored = true
		pillar.CanCollide = false
		pillar.CanQuery = false
		pillar.CanTouch = false
		pillar.CastShadow = false
		pillar.Parent = spikeModel

		local corePillar = Instance.new("Part")
		corePillar.Shape = Enum.PartType.Cylinder
		corePillar.Size = Vector3.new(30, 3.8, 3.8)
		corePillar.CFrame = pillar.CFrame
		corePillar.Color = REIATSU_CORE
		corePillar.Material = Enum.Material.Neon
		corePillar.Transparency = 0.08
		corePillar.Anchored = true
		corePillar.CanCollide = false
		corePillar.CanQuery = false
		corePillar.CanTouch = false
		corePillar.CastShadow = false
		corePillar.Parent = spikeModel

		for r = 1, 8 do
			local ang = (r / 8) * math.pi * 2
			local rDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
			AnimeVFX.SpawnGroundCrack(blastOrigin, rDir, 16.5, REIATSU_BLUE)
			AnimeVFX.SpawnCrescentSlash(
				CFrame.lookAt(blastOrigin + Vector3.new(0, 1.5, 0), blastOrigin + Vector3.new(0, 1.5, 0) + rDir) * CFrame.Angles(0, 0, math.rad(82)),
				2.0,
				15.0,
				135,
				1.1,
				REIATSU_CORE,
				REIATSU_BLUE,
				0.34,
				22
			)
		end
		AnimeVFX.SpawnSparkShards(blastOrigin + Vector3.new(0, 2.5, 0), 18, REIATSU_CORE, REIATSU_BLUE, 44, 0.72, 0.24)
		AnimeVFX.SpawnDustBurst(blastOrigin, Color3.fromRGB(165, 200, 230), 8)

		local p0 = os.clock()
		local pConn: RBXScriptConnection
		pConn = RunService.RenderStepped:Connect(function()
			local u = math.clamp((os.clock() - p0) / 0.42, 0, 1)
			if u >= 1 then
				pConn:Disconnect()
				spikeModel:Destroy()
				return
			end
			local widen = 1 + math.sin(u * math.pi * 0.65) * 1.45
			pillar.Size = Vector3.new(28 * (1 + u * 0.45), 7.5 * widen, 7.5 * widen)
			pillar.Transparency = math.clamp(0.22 + (u ^ 1.3) * 0.78, 0, 1)
			corePillar.Size = Vector3.new(30 * (1 + u * 0.45), 3.8 * widen * 0.85, 3.8 * widen * 0.85)
			corePillar.Transparency = math.clamp(0.08 + (u ^ 1.2) * 0.92, 0, 1)
		end)
	end)
end

function IchigoVFX.SpawnTensaGetsugaCutscene(attacker: Model, target: Model, originCF: CFrame, finisherTime: number)
	local bankai = isBankaiSkin(attacker)
	local coreCol = if bankai then BANKAI_BLACK else REIATSU_CORE
	local edgeCol = if bankai then BANKAI_RED else REIATSU_BLUE

	IchigoVFX.AttachSwordTrail(attacker, finisherTime + 0.3, true)

	for _, tCut in { 0.24, 0.56, 0.88 } do
		task.delay(tCut, function()
			if attacker.Parent then
				local p = (originCF * CFrame.new(0, 2.2, -3.5)).Position
				AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 2.2, -3.4) * CFrame.Angles(0, 0, math.rad((tCut * 180) % 120 - 60)), 1.6, 6.8, 195, 0.9, coreCol, edgeCol, 0.24, 48)
				AnimeVFX.SpawnSparkShards(p, 8, REIATSU_CORE, edgeCol, 28, 0.55, 0.15)
				if tCut < 0.6 then
					AnimeVFX.SpawnAfterimage(attacker, edgeCol, 0.22)
				end
			end
		end)
	end

	task.delay(finisherTime, function()
		local slamPos = (originCF * CFrame.new(0, -1.6, -4.4)).Position
		AnimeVFX.PlayImpactFrame(edgeCol, 0.085, true)
		AnimeVFX.FlashSpeedLines(edgeCol, 0.38, 0.85)
		if target.Parent then
			AnimeVFX.FlashCharacterRim(target, edgeCol, 0.42)
		end
		AnimeVFX.SpawnCelBurst(slamPos + Vector3.new(0, 1.5, 0), 2.5, 14.0, coreCol, edgeCol, 0.42, 20)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 1.6, 13.0, 1.2, edgeCol, 0.36)
		AnimeVFX.SpawnGroundCrater(slamPos - Vector3.new(0, 0.8, 0), 7.2, 12)
		AnimeVFX.SpawnGroundCrack(originCF.Position, originCF.LookVector, 17.0, edgeCol)
		AnimeVFX.SpawnLightningArcs(slamPos + Vector3.new(0, 1.8, 0), 8, REIATSU_CORE, edgeCol, 5.8, 0.18, 0.26)
	end)
end

return IchigoVFX
