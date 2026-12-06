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
	return character:GetAttribute("Awakened") == true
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
			-- Reduz largura útil entre SwordBase e SwordTip para acompanhar apenas o fio da lâmina sem triângulos gigantes
			local edgeInner = Instance.new("Attachment")
			edgeInner.Name = "SwordTrailInner"
			edgeInner.Position = tipAtt.Position:Lerp(baseAtt.Position, if heavy then 0.22 else 0.15)
			edgeInner.Parent = blade

			local edgeOuter = Instance.new("Attachment")
			edgeOuter.Name = "SwordTrailOuter"
			edgeOuter.Position = tipAtt.Position
			edgeOuter.Parent = blade

			local trail = Instance.new("Trail")
			trail.Attachment0 = edgeInner
			trail.Attachment1 = edgeOuter
			trail.Lifetime = 0.12
			trail.MinLength = 0.05
			trail.FaceCamera = false
			trail.LightEmission = 0.85
			trail.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, edgeCol),
				ColorSequenceKeypoint.new(0.45, coreCol),
				ColorSequenceKeypoint.new(1, edgeCol),
			})
			trail.WidthScale = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.9),
				NumberSequenceKeypoint.new(0.5, 0.4),
				NumberSequenceKeypoint.new(1.0, 0.0),
			})
			trail.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.22),
				NumberSequenceKeypoint.new(0.55, 0.62),
				NumberSequenceKeypoint.new(1.0, 1.0),
			})
			trail.Parent = blade

			task.delay(duration, function()
				if trail.Parent then
					trail.Enabled = false
				end
				Debris:AddItem(trail, 0.16)
				Debris:AddItem(edgeInner, 0.16)
				Debris:AddItem(edgeOuter, 0.16)
			end)
			return
		end
	end

	AnimeVFX.AttachLimbTrail(character, "RightHand", coreCol, edgeCol, duration, if heavy then 0.85 else 0.58)
end

function IchigoVFX.SpawnM1Reiatsu(character: Model, comboStep: number)
	-- Rastro de corte principal do M1 vem exclusivamente via AnimeVFX.EmitTemplate("RegularSlash" / "BetterSlash")
	local swordModel = character:FindFirstChild("ZangetsuSword")
	local blade = if swordModel then swordModel:FindFirstChild("BladeBody") else nil
	local tipAtt = if blade then blade:FindFirstChild("SwordTip") else nil
	if tipAtt and tipAtt:IsA("Attachment") and comboStep >= 5 then
		local bankai = isBankaiSkin(character)
		local pCol = if bankai then BANKAI_RED else REIATSU_BLUE
		AnimeVFX.EmitTemplate("Critical", CFrame.new(tipAtt.WorldPosition), pCol, REIATSU_CORE, 0.55)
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

local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local DARK_CONTRAST_INK = Color3.fromRGB(10, 12, 22)

local function scaleIchigoCount(rawCount: number): number
	if AnimeVFX.IsPerformanceMode() then
		return math.max(1, math.round(rawCount * 0.6))
	end
	return rawCount
end

local ichigoRayCache: RaycastParams? = nil

local function getIchigoGroundRayParams(character: Model): RaycastParams
	local rp = ichigoRayCache
	if not rp then
		rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.RespectCanCollide = true
		ichigoRayCache = rp
	end
	local excl: { Instance } = { character }
	for _, n in { "AnimeVFXFolder", "CombatVFXFolder", "AnimeVFXPool", "HitboxDebug" } do
		local f = Workspace:FindFirstChild(n)
		if f then
			table.insert(excl, f)
		end
	end
	for _, c in Workspace:GetChildren() do
		if c:IsA("Model") and c:FindFirstChildOfClass("Humanoid") then
			table.insert(excl, c)
		end
	end
	rp.FilterDescendantsInstances = excl
	return rp
end

local function makeOrientAtt(parent: BasePart, localPos: Vector3, tangentDir: Vector3, normalDir: Vector3): Attachment
	local att = Instance.new("Attachment")
	local t = if tangentDir.Magnitude > 1e-4 then tangentDir.Unit else Vector3.xAxis
	local n = if normalDir.Magnitude > 1e-4 then normalDir.Unit else Vector3.yAxis
	local zAxis = t:Cross(n)
	if zAxis.Magnitude < 1e-4 then
		zAxis = Vector3.zAxis
	else
		zAxis = zAxis.Unit
	end
	local orthoN = zAxis:Cross(t).Unit
	att.CFrame = CFrame.fromMatrix(localPos, t, orthoN, zAxis)
	att.Parent = parent
	return att
end

local function spawnGroundBeamRing(
	centerCF: CFrame,
	startR: number,
	endR: number,
	startW: number,
	endW: number,
	coreCol: Color3,
	edgeCol: Color3,
	startTrans: number,
	duration: number
)
	local host = Instance.new("Part")
	host.Name = "IchigoSmoothRing"
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	host.Transparency = 1
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.CFrame = centerCF
	host.Parent = makeVFXFolder()

	local aTop = makeOrientAtt(host, Vector3.new(0, startR, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, -1))
	local aBot = makeOrientAtt(host, Vector3.new(0, -startR, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1))
	local segs = if AnimeVFX.IsPerformanceMode() then 16 else 24
	local colSeq = ColorSequence.new(coreCol, edgeCol)
	local beams: { Beam } = {}
	for i, pair in { { aTop, aBot }, { aBot, aTop } } do
		local b = Instance.new("Beam")
		b.Name = "GroundRingHalf_" .. tostring(i)
		b.Attachment0 = pair[1]
		b.Attachment1 = pair[2]
		b.Color = colSeq
		b.Transparency = NumberSequence.new(startTrans)
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = 4.0
		b.Width0 = startW
		b.Width1 = startW
		b.CurveSize0 = startR * 1.32
		b.CurveSize1 = startR * 1.32
		b.Segments = segs
		b.FaceCamera = false
		b.ZOffset = 0.20
		b.Parent = host
		table.insert(beams, b)
	end

	local dur = math.max(0.06, duration)
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local p = math.clamp((os.clock() - t0) / dur, 0, 1)
		if p >= 1 or not host.Parent then
			conn:Disconnect()
			if host.Parent then
				host:Destroy()
			end
			return
		end
		local ease = 1 - ((1 - p) ^ 4)
		local r = startR + (endR - startR) * ease
		local w = math.max(0.02, startW + (endW - startW) * ease)
		local trans = startTrans + (1 - startTrans) * (p ^ 1.25)
		aTop.Position = Vector3.new(0, r, 0)
		aBot.Position = Vector3.new(0, -r, 0)
		for _, b in beams do
			b.CurveSize0 = r * 1.32
			b.CurveSize1 = r * 1.32
			b.Width0 = w
			b.Width1 = w
			b.Transparency = NumberSequence.new(trans)
		end
	end)
end

local function spawnZigZagFloorCracks(strikePos: Vector3, groundNormal: Vector3, count: number, maxReach: number, edgeCol: Color3, life: number)
	local folder = makeVFXFolder()
	local holder = Instance.new("Model")
	holder.Name = "GetsugaZigZagCracks"
	holder.Parent = folder
	Debris:AddItem(holder, life + 0.5)

	local n = if groundNormal.Magnitude > 0.05 then groundNormal.Unit else Vector3.new(0, 1, 0)
	local ref = if math.abs(n.Y) < 0.92 then Vector3.new(0, 1, 0) else Vector3.new(0, 0, 1)
	local tangU = ref:Cross(n).Unit
	local tangV = n:Cross(tangU).Unit

	local crackParts: { { Part: Part, BaseT: number } } = {}
	for i = 1, count do
		local baseAng = (i / count) * math.pi * 2 + (math.random() - 0.5) * 0.52
		local curReach = maxReach * (0.62 + math.random() * 0.48)
		local segs = 3 + (i % 2)
		local curPos = strikePos + n * 0.04
		local curAng = baseAng
		for s = 1, segs do
			curAng += (math.random() - 0.5) * 0.58
			local segDir = (tangU * math.cos(curAng) + tangV * math.sin(curAng)).Unit
			local segLen = (curReach / segs) * (0.75 + math.random() * 0.5)
			local nextPos = curPos + segDir * segLen
			local midPos = (curPos + nextPos) * 0.5
			local taper = 1 - ((s - 1) / segs) * 0.55

			local darkFissure = Instance.new("Part")
			darkFissure.Size = Vector3.new(0.24 * taper, 0.06, segLen + 0.10)
			darkFissure.Color = DARK_CONTRAST_INK
			darkFissure.Material = Enum.Material.SmoothPlastic
			darkFissure.Transparency = 0.08
			darkFissure.Anchored = true
			darkFissure.CanCollide = false
			darkFissure.CanQuery = false
			darkFissure.CanTouch = false
			darkFissure.CastShadow = false
			darkFissure.CFrame = CFrame.lookAt(midPos, nextPos, n)
			darkFissure.Parent = holder
			table.insert(crackParts, { Part = darkFissure, BaseT = 0.08 })

			local neonThread = Instance.new("Part")
			neonThread.Size = Vector3.new(0.08 * taper, 0.075, segLen + 0.06)
			neonThread.Color = edgeCol
			neonThread.Material = Enum.Material.Neon
			neonThread.Transparency = 0.14
			neonThread.Anchored = true
			neonThread.CanCollide = false
			neonThread.CanQuery = false
			neonThread.CanTouch = false
			neonThread.CastShadow = false
			neonThread.CFrame = darkFissure.CFrame * CFrame.new(0, 0.015, 0)
			neonThread.Parent = holder
			table.insert(crackParts, { Part = neonThread, BaseT = 0.14 })

			curPos = nextPos
		end
	end

	task.delay(life, function()
		local fadeT0 = os.clock()
		local fadeConn: RBXScriptConnection
		fadeConn = RunService.RenderStepped:Connect(function()
			local u = math.clamp((os.clock() - fadeT0) / 0.42, 0, 1)
			for _, item in crackParts do
				if item.Part.Parent then
					item.Part.Transparency = item.BaseT + (1 - item.BaseT) * u
				end
			end
			if u >= 1 or not holder.Parent then
				fadeConn:Disconnect()
			end
		end)
	end)
end

-- Skill 3: Crava a Zangetsu no chão à frente, a espada brilha e detona um pilar espiralado de Reiatsu
function IchigoVFX.SpawnGetsugaGround(character: Model, slamTime: number, blastTime: number, totalDuration: number)
	local bankai = isBankaiSkin(character)
	local coreCol = if bankai then BANKAI_BLACK else REIATSU_CORE
	local edgeCol = if bankai then BANKAI_RED else REIATSU_BLUE
	local folder = makeVFXFolder()
	IchigoVFX.AttachSwordTrail(character, slamTime + 0.08, true)

	local function resolvePlantStrike(): (Vector3, Vector3, Color3, Enum.Material)
		local curRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local swordModel = character:FindFirstChild("ZangetsuSword")
		local bladeBody = if swordModel then swordModel:FindFirstChild("BladeBody") else nil
		local probeXZ = if curRoot
			then (curRoot.CFrame * CFrame.new(0, 0, -1.75)).Position
			elseif bladeBody and bladeBody:IsA("BasePart") then bladeBody.Position
			else Vector3.zero
		local rp = getIchigoGroundRayParams(character)
		local ray = Workspace:Raycast(probeXZ + Vector3.new(0, 3.0, 0), Vector3.new(0, -10, 0), rp)
		if ray then
			return ray.Position, ray.Normal, ray.Instance.Color, ray.Instance.Material
		end
		local fallbackY = if curRoot then (curRoot.Position.Y - 2.95) else 0
		return Vector3.new(probeXZ.X, fallbackY, probeXZ.Z), Vector3.new(0, 1, 0), Color3.fromRGB(128, 132, 142), Enum.Material.Slate
	end

	-- Fase 1 -> 2 (Slam): brilho intenso na Zangetsu + faíscas/poeira no ponto de cravada + rachaduras irregulares
	task.delay(math.max(0.02, slamTime - 0.03), function()
		if not character.Parent then
			return
		end
		local swordModel = character:FindFirstChild("ZangetsuSword")
		if swordModel and swordModel:IsA("Model") then
			local glow = Instance.new("Highlight")
			glow.Name = "GetsugaGroundSwordGlow"
			glow.Adornee = swordModel
			glow.FillColor = edgeCol
			glow.OutlineColor = REIATSU_CORE
			glow.FillTransparency = 0.08
			glow.OutlineTransparency = 0
			glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			glow.Parent = swordModel
			Debris:AddItem(glow, math.max(0.28, totalDuration - slamTime + 0.12))

			local bladeBody = swordModel:FindFirstChild("BladeBody") :: BasePart?
			if bladeBody then
				local pLight = Instance.new("PointLight")
				pLight.Color = edgeCol
				pLight.Range = 22
				pLight.Brightness = 5.5
				pLight.Parent = bladeBody
				Debris:AddItem(pLight, math.max(0.28, totalDuration - slamTime + 0.12))
			end
		end

		local strikePos, gNorm, gCol, _ = resolvePlantStrike()
		local slamHost = Instance.new("Part")
		slamHost.Name = "GetsugaSlamContactHost"
		slamHost.Size = Vector3.new(0.2, 0.2, 0.2)
		slamHost.Transparency = 1
		slamHost.Anchored = true
		slamHost.CanCollide = false
		slamHost.CanQuery = false
		slamHost.CanTouch = false
		slamHost.CastShadow = false
		slamHost.CFrame = CFrame.new(strikePos + gNorm * 0.14)
		slamHost.Parent = folder
		Debris:AddItem(slamHost, 1.2)

		local slamSparks = Instance.new("ParticleEmitter")
		slamSparks.Orientation = Enum.ParticleOrientation.VelocityParallel
		slamSparks.Color = ColorSequence.new(Color3.new(1, 1, 1), edgeCol)
		slamSparks.LightEmission = 1
		slamSparks.Brightness = 4.2
		slamSparks.Squash = NumberSequence.new(2.0)
		slamSparks.Drag = 6.5
		slamSparks.EmissionDirection = Enum.NormalId.Top
		slamSparks.SpreadAngle = Vector2.new(68, 68)
		slamSparks.Speed = NumberRange.new(18, 32)
		slamSparks.Lifetime = NumberRange.new(0.18, 0.28)
		slamSparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.26),
			NumberSequenceKeypoint.new(1.0, 0.03),
		})
		slamSparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.05),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		slamSparks.Enabled = false
		slamSparks.Parent = slamHost
		slamSparks:Emit(scaleIchigoCount(12))

		local slamDust = Instance.new("ParticleEmitter")
		slamDust.Texture = SMOKE_TEXTURE
		slamDust.LightEmission = 0
		slamDust.Color = ColorSequence.new(gCol:Lerp(Color3.fromRGB(224, 232, 242), 0.52), gCol)
		slamDust.EmissionDirection = Enum.NormalId.Top
		slamDust.SpreadAngle = Vector2.new(82, 82)
		slamDust.Speed = NumberRange.new(9, 17)
		slamDust.Drag = 5.5
		slamDust.RotSpeed = NumberRange.new(-140, 140)
		slamDust.Lifetime = NumberRange.new(0.35, 0.52)
		slamDust.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1.1),
			NumberSequenceKeypoint.new(1.0, 2.8),
		})
		slamDust.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.34),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		slamDust.Enabled = false
		slamDust.Parent = slamHost
		slamDust:Emit(scaleIchigoCount(8))

		spawnGroundBeamRing(CFrame.lookAt(strikePos + gNorm * 0.12, strikePos + gNorm * 1.12), 0.5, 6.4, 0.32, 0.04, Color3.new(1, 1, 1), edgeCol, 0.18, 0.22)
		spawnZigZagFloorCracks(strikePos, gNorm, 6, 7.6, edgeCol, 1.8)
	end)

	-- Fase 3 (Explosão): pilar branco vivo + 3 espirais em vórtice + 2 anéis suaves + pedrinhas aleatórias + contraste escuro/neon
	task.delay(blastTime, function()
		if not character.Parent then
			return
		end
		local perf = AnimeVFX.IsPerformanceMode()
		local blastOrigin, gNorm, gCol, gMat = resolvePlantStrike()
		local rotY0 = CFrame.lookAt(blastOrigin + gNorm * 0.18, blastOrigin + gNorm * 1.18)

		AnimeVFX.PlayImpactFrame(edgeCol, 0.08, false)
		AnimeVFX.FlashSpeedLines(edgeCol, 0.34, 0.78)
		AnimeVFX.FlashCharacterRim(character, edgeCol, 0.42)

		local blastModel = Instance.new("Model")
		blastModel.Name = "GetsugaGroundReiatsuVortex"
		blastModel.Parent = folder

		-- 2 anéis circulares suaves (16+ segmentos via Beam) sem hexágonos e sem triângulos
		spawnGroundBeamRing(rotY0, 1.4, 21.5, 0.85, 0.08, Color3.new(1, 1, 1), edgeCol, 0.08, 0.38)
		spawnGroundBeamRing(rotY0 * CFrame.new(0, 0, -0.45), 1.0, 16.5, 0.55, 0.05, edgeCol, Color3.new(1, 1, 1), 0.16, 0.30)

		-- Núcleo fino branco super brilhante + 3 faixas espirais em Beam subindo em vórtice
		local corePillar = Instance.new("Part")
		corePillar.Name = "ReiatsuWhiteCorePillar"
		corePillar.Shape = Enum.PartType.Cylinder
		corePillar.Size = Vector3.new(34, 2.8, 2.8)
		corePillar.CFrame = CFrame.new(blastOrigin + Vector3.new(0, 16, 0)) * CFrame.Angles(0, 0, math.rad(90))
		corePillar.Color = Color3.new(1, 1, 1)
		corePillar.Material = Enum.Material.Neon
		corePillar.Transparency = 0.04
		corePillar.Anchored = true
		corePillar.CanCollide = false
		corePillar.CanQuery = false
		corePillar.CanTouch = false
		corePillar.CastShadow = false
		corePillar.Parent = blastModel

		local darkCore = Instance.new("Part")
		darkCore.Name = "ReiatsuDarkCoreVeil"
		darkCore.Shape = Enum.PartType.Cylinder
		darkCore.Size = Vector3.new(28, 4.4, 4.4)
		darkCore.CFrame = CFrame.new(blastOrigin + Vector3.new(0, 13, 0)) * CFrame.Angles(0, 0, math.rad(90))
		darkCore.Color = if bankai then coreCol else DARK_CONTRAST_INK
		darkCore.Material = Enum.Material.SmoothPlastic
		darkCore.Transparency = 0.54
		darkCore.Anchored = true
		darkCore.CanCollide = false
		darkCore.CanQuery = false
		darkCore.CanTouch = false
		darkCore.CastShadow = false
		darkCore.Parent = blastModel

		local spiralCount = if perf then 2 else 3
		local segNodes = if perf then 10 else 15
		local spiralHost = Instance.new("Part")
		spiralHost.Size = Vector3.new(0.2, 0.2, 0.2)
		spiralHost.Transparency = 1
		spiralHost.Anchored = true
		spiralHost.CanCollide = false
		spiralHost.CanQuery = false
		spiralHost.CanTouch = false
		spiralHost.CastShadow = false
		spiralHost.Parent = blastModel

		local spiralAtts: { { Attachment } } = {}
		local spiralBeams: { Beam } = {}
		for sp = 1, spiralCount do
			local atts: { Attachment } = table.create(segNodes)
			for i = 1, segNodes do
				local a = Instance.new("Attachment")
				a.Parent = spiralHost
				atts[i] = a
			end
			spiralAtts[sp] = atts
			for i = 1, segNodes - 1 do
				local b = Instance.new("Beam")
				b.Attachment0 = atts[i]
				b.Attachment1 = atts[i + 1]
				b.Color = if sp == 2 then ColorSequence.new(Color3.new(1, 1, 1), edgeCol) else ColorSequence.new(edgeCol, Color3.new(1, 1, 1))
				b.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, if i == 1 then 0.55 else 0.10),
					NumberSequenceKeypoint.new(1.0, if i == segNodes - 1 then 0.70 else 0.12),
				})
				b.LightEmission = 1
				b.LightInfluence = 0
				b.Brightness = 4.2
				b.FaceCamera = true
				b.Width0 = 0.75
				b.Width1 = 0.65
				b.Segments = 3
				b.Parent = spiralHost
				table.insert(spiralBeams, b)
			end
		end

		-- Contraste anime + velocidade vertical + poeira radial densa
		local burstHost = Instance.new("Part")
		burstHost.Size = Vector3.new(4.2, 0.2, 4.2)
		burstHost.Transparency = 1
		burstHost.Anchored = true
		burstHost.CanCollide = false
		burstHost.CanQuery = false
		burstHost.CanTouch = false
		burstHost.CastShadow = false
		burstHost.CFrame = CFrame.new(blastOrigin + Vector3.new(0, 0.35, 0))
		burstHost.Parent = blastModel

		local risingNeon = Instance.new("ParticleEmitter")
		risingNeon.Name = "ReiatsuUpwardStreaks"
		risingNeon.Orientation = Enum.ParticleOrientation.VelocityParallel
		risingNeon.Color = ColorSequence.new(Color3.new(1, 1, 1), edgeCol)
		risingNeon.LightEmission = 1
		risingNeon.Brightness = 4.4
		risingNeon.ZOffset = 0.25
		risingNeon.Squash = NumberSequence.new(2.5)
		risingNeon.EmissionDirection = Enum.NormalId.Top
		risingNeon.SpreadAngle = Vector2.new(22, 22)
		risingNeon.Speed = NumberRange.new(38, 68)
		risingNeon.Drag = 2.4
		risingNeon.Lifetime = NumberRange.new(0.32, 0.52)
		risingNeon.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.42),
			NumberSequenceKeypoint.new(1.0, 0.05),
		})
		risingNeon.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.05),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		risingNeon.Enabled = false
		risingNeon.Parent = burstHost
		risingNeon:Emit(scaleIchigoCount(28))

		local coreInkStreaks = Instance.new("ParticleEmitter")
		coreInkStreaks.Name = "ReiatsuContrastInk"
		coreInkStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
		coreInkStreaks.Color = ColorSequence.new(DARK_CONTRAST_INK)
		coreInkStreaks.LightEmission = 0
		coreInkStreaks.ZOffset = -0.25
		coreInkStreaks.Squash = NumberSequence.new(2.2)
		coreInkStreaks.EmissionDirection = Enum.NormalId.Top
		coreInkStreaks.SpreadAngle = Vector2.new(64, 64)
		coreInkStreaks.Speed = NumberRange.new(24, 46)
		coreInkStreaks.Drag = 4.5
		coreInkStreaks.Lifetime = NumberRange.new(0.24, 0.38)
		coreInkStreaks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.38),
			NumberSequenceKeypoint.new(1.0, 0.05),
		})
		coreInkStreaks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.14),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		coreInkStreaks.Enabled = false
		coreInkStreaks.Parent = burstHost
		coreInkStreaks:Emit(scaleIchigoCount(14))

		local radialDust = Instance.new("ParticleEmitter")
		radialDust.Name = "BlastRadialDust"
		radialDust.Texture = SMOKE_TEXTURE
		radialDust.LightEmission = 0
		radialDust.Color = ColorSequence.new(gCol:Lerp(Color3.fromRGB(224, 232, 242), 0.48), gCol)
		radialDust.EmissionDirection = Enum.NormalId.Top
		radialDust.SpreadAngle = Vector2.new(86, 86)
		radialDust.Speed = NumberRange.new(18, 36)
		radialDust.Drag = 4.2
		radialDust.RotSpeed = NumberRange.new(-150, 150)
		radialDust.Lifetime = NumberRange.new(0.45, 0.72)
		radialDust.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1.8),
			NumberSequenceKeypoint.new(1.0, 5.2),
		})
		radialDust.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.24),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		radialDust.Enabled = false
		radialDust.Parent = burstHost
		radialDust:Emit(scaleIchigoCount(18))

		-- Pedrinhas de tamanhos e ângulos aleatórios saltando do impacto
		type RockChunk = { Part: Part, Pos: Vector3, Vel: Vector3, Rot: CFrame, Spin: CFrame }
		local rockCount = scaleIchigoCount(12)
		local rocks: { RockChunk } = {}
		for rIdx = 1, rockCount do
			local rAng = math.random() * math.pi * 2
			local rDist = 1.4 + math.random() * 5.2
			local rDir = Vector3.new(math.cos(rAng), 0, math.sin(rAng))
			local startPos = blastOrigin + rDir * rDist + Vector3.new(0, 0.35, 0)
			local sz = Vector3.new(0.32 + math.random() * 0.55, 0.28 + math.random() * 0.48, 0.36 + math.random() * 0.58)
			local rPart = Instance.new("Part")
			rPart.Name = "GetsugaRock_" .. tostring(rIdx)
			rPart.Size = sz
			rPart.Color = gCol
			rPart.Material = gMat
			rPart.Anchored = true
			rPart.CanCollide = false
			rPart.CanQuery = false
			rPart.CanTouch = false
			rPart.CastShadow = false
			local rot0 = CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
			rPart.CFrame = CFrame.new(startPos) * rot0
			rPart.Parent = blastModel
			local vOut = rDir * (14 + math.random() * 22) + Vector3.new(0, 18 + math.random() * 20, 0)
			table.insert(rocks, {
				Part = rPart,
				Pos = startPos,
				Vel = vOut,
				Rot = rot0,
				Spin = CFrame.Angles((math.random() - 0.5) * 0.28, (math.random() - 0.5) * 0.28, (math.random() - 0.5) * 0.28),
			})
		end

		local p0 = os.clock()
		local lastClock = p0
		local pConn: RBXScriptConnection
		pConn = RunService.RenderStepped:Connect(function()
			local now = os.clock()
			local dt = math.clamp(now - lastClock, 0, 0.05)
			lastClock = now
			local elapsed = now - p0
			local u = math.clamp(elapsed / 0.65, 0, 1)
			if u >= 1 or not blastModel.Parent then
				pConn:Disconnect()
				if blastModel.Parent then
					blastModel:Destroy()
				end
				return
			end

			local beamU = math.clamp(elapsed / 0.44, 0, 1)
			local widen = 1 + math.sin(beamU * math.pi * 0.65) * 1.15
			local coreFade = beamU ^ 1.25
			corePillar.Size = Vector3.new(34 * (1 + beamU * 0.35), math.max(0.15, 2.8 * widen * (1 - beamU * 0.6)), math.max(0.15, 2.8 * widen * (1 - beamU * 0.6)))
			corePillar.Transparency = math.clamp(0.04 + coreFade * 0.96, 0, 1)
			darkCore.Size = Vector3.new(28 * (1 + beamU * 0.30), math.max(0.25, 4.4 * widen), math.max(0.25, 4.4 * widen))
			darkCore.Transparency = math.clamp(0.54 + (beamU ^ 1.15) * 0.46, 0, 1)

			-- Atualiza espirais girando em alta velocidade ao subir pelo pilar
			for sp = 1, spiralCount do
				local atts = spiralAtts[sp]
				local phaseOffset = ((sp - 1) / spiralCount) * math.pi * 2
				for i = 1, segNodes do
					local hFrac = (i - 1) / (segNodes - 1)
					local y = hFrac * (28 + 12 * beamU)
					local rad = (2.6 + hFrac * 2.2) * (1 + 0.45 * math.sin(beamU * math.pi))
					local ang = phaseOffset + hFrac * math.pi * 3.4 + elapsed * 18
					atts[i].WorldPosition = blastOrigin + Vector3.new(math.cos(ang) * rad, y, math.sin(ang) * rad)
				end
			end
			if beamU > 0.45 then
				local bFade = (beamU - 0.45) / 0.55
				local sTrans = NumberSequence.new(0.12 + 0.88 * bFade)
				for _, b in spiralBeams do
					b.Transparency = sTrans
					b.Width0 = math.max(0.05, 0.75 * (1 - bFade * 0.8))
					b.Width1 = math.max(0.04, 0.65 * (1 - bFade * 0.8))
				end
			end

			local rockAlpha = math.clamp((u - 0.62) / 0.38, 0, 1)
			for _, rk in rocks do
				if rk.Part.Parent then
					rk.Vel += Vector3.new(0, -68 * dt, 0)
					rk.Pos += rk.Vel * dt
					if rk.Pos.Y < blastOrigin.Y + 0.15 and rk.Vel.Y < 0 then
						rk.Pos = Vector3.new(rk.Pos.X, blastOrigin.Y + 0.15, rk.Pos.Z)
						rk.Vel = Vector3.new(rk.Vel.X * 0.58, -rk.Vel.Y * 0.36, rk.Vel.Z * 0.58)
					end
					rk.Rot *= rk.Spin
					rk.Part.CFrame = CFrame.new(rk.Pos) * rk.Rot
					rk.Part.Transparency = rockAlpha
				end
			end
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
