--!strict

-- Motor de VFX customizado estilo anime/mangá com Pool de Objetos e Scheduler único em RenderStepped.
-- Zero Instance.new / TweenService / Debris dentro de rajadas de combate e CastShadow = false em todos os VFX.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = {}

local POOL_HIDE_CF = CFrame.new(0, -5000, 0)
local MAX_POOL_PER_KIND = 96
local MAX_ACTIVE_EFFECTS = 220
local MAX_ACTIVE_HIGHLIGHTS = 22
local performanceMode = false

local DEFAULT_OUTLINE_COLOR = Color3.fromRGB(14, 12, 20)
local DEFAULT_OUTLINE_TRANS = 0.35

local colorCorrection: ColorCorrectionEffect? = nil
local bloomEffect: BloomEffect? = nil
local speedLinesContainer: Frame? = nil
local speedLineStrips: { Frame } = {}
local impactToken = 0
local speedLinesEnd = 0
local speedLinesColor = Color3.new(1, 1, 1)
local speedLinesAlpha = 0.3

local vfxFolderCache: Folder? = nil
local poolFolderCache: Folder? = nil

type PoolKind = "Block" | "Wedge" | "Sphere"
local pools: { [PoolKind]: { Part } } = {
	Block = {},
	Wedge = {},
	Sphere = {},
}

-- Lista de exclusão para raycasts de cratera mantida sem varrer o Workspace a cada golpe
local raycastExclude: { Instance } = {}
local baseExcludeSet: { [Instance]: boolean } = {}
local cachedRayParams = RaycastParams.new()
cachedRayParams.FilterType = Enum.RaycastFilterType.Exclude

local function addToRayExclude(inst: Instance?)
	if not inst or baseExcludeSet[inst] then
		return
	end
	baseExcludeSet[inst] = true
	table.insert(raycastExclude, inst)
	cachedRayParams.FilterDescendantsInstances = raycastExclude
end

local function makeVFXFolder(): Folder
	if vfxFolderCache and vfxFolderCache.Parent then
		return vfxFolderCache
	end
	local existing = Workspace:FindFirstChild("AnimeVFXFolder")
	if existing and existing:IsA("Folder") then
		vfxFolderCache = existing
		addToRayExclude(existing)
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "AnimeVFXFolder"
	folder.Parent = Workspace
	vfxFolderCache = folder
	addToRayExclude(folder)
	return folder
end

local function getPoolFolder(): Folder
	if poolFolderCache and poolFolderCache.Parent then
		return poolFolderCache
	end
	local existing = Workspace:FindFirstChild("AnimeVFXPool")
	if existing and existing:IsA("Folder") then
		poolFolderCache = existing
		addToRayExclude(existing)
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "AnimeVFXPool"
	folder.Parent = Workspace
	poolFolderCache = folder
	addToRayExclude(folder)
	return folder
end

function AnimeVFX.RegisterRaycastIgnore(inst: Instance)
	addToRayExclude(inst)
	inst.Destroying:Connect(function()
		if baseExcludeSet[inst] then
			baseExcludeSet[inst] = nil
			local idx = table.find(raycastExclude, inst)
			if idx then
				table.remove(raycastExclude, idx)
				cachedRayParams.FilterDescendantsInstances = raycastExclude
			end
		end
	end)
end

local function safeLookAt(origin: Vector3, target: Vector3): CFrame
	local delta = target - origin
	if delta.Magnitude < 0.001 then
		return CFrame.new(origin)
	end
	local dir = delta.Unit
	local up = if math.abs(dir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
	return CFrame.lookAt(origin, target, up)
end

local function createPooledPart(kind: PoolKind): Part
	local p = Instance.new("Part")
	p.Name = "VFX_" .. kind
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Material = Enum.Material.Neon
	p.Transparency = 1
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = POOL_HIDE_CF

	if kind == "Wedge" then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Wedge
		m.Parent = p
	elseif kind == "Sphere" then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end

	p.Parent = getPoolFolder()
	return p
end

local function acquirePart(kind: PoolKind, size: Vector3, color: Color3, material: Enum.Material, transparency: number): Part
	local list = pools[kind]
	local count = #list
	local p: Part
	if count > 0 then
		p = list[count]
		list[count] = nil
	else
		p = createPooledPart(kind)
	end
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	return p
end

local function releasePart(kind: PoolKind, p: Part)
	if not p.Parent then
		return
	end
	p.Transparency = 1
	p.CFrame = POOL_HIDE_CF
	local list = pools[kind]
	if #list < MAX_POOL_PER_KIND then
		table.insert(list, p)
	else
		p:Destroy()
	end
end

-- ============================================================================
-- SCHEDULER ÚNICO (RenderStepped) PARA TODOS OS EFEITOS POOLED
-- ============================================================================
type ActiveTask = {
	Start: number,
	Duration: number,
	Update: (elapsed: number, p: number) -> boolean?,
	Cleanup: () -> (),
}

local activeTasks: { ActiveTask } = {}
local trackedOutlines: { [Highlight]: Model } = {}
local lastOutlineBudgetAt = 0
local activeRimFlashes: {
	[Highlight]: {
		Start: number,
		Duration: number,
		Color: Color3,
		OrigColor: Color3,
		OrigTrans: number,
	}
} = {}
local persistentRimStates: {
	[Highlight]: {
		FillColor: Color3,
		FillTransparency: number,
		OutlineColor: Color3,
		OutlineTransparency: number,
		OrigOutlineColor: Color3,
		OrigOutlineTrans: number,
		PulseSpeed: number,
		PulseAmp: number,
		StartedAt: number,
	}
} = {}
local schedulerStarted = false

local function refreshOutlineBudget(now: number)
	if (now - lastOutlineBudgetAt) < 0.25 then
		return
	end
	lastOutlineBudgetAt = now

	local cam = Workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local localChar = Players.LocalPlayer and Players.LocalPlayer.Character

	local list: { { Hl: Highlight, Score: number } } = {}
	for hl, char in trackedOutlines do
		if not hl.Parent or not char.Parent then
			trackedOutlines[hl] = nil
			continue
		end
		if char == localChar or activeRimFlashes[hl] ~= nil or persistentRimStates[hl] ~= nil then
			table.insert(list, { Hl = hl, Score = -1 })
		else
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local d = if root then (root.Position - camPos).Magnitude else 9999
			table.insert(list, { Hl = hl, Score = d })
		end
	end

	if #list <= MAX_ACTIVE_HIGHLIGHTS then
		for _, entry in list do
			if not entry.Hl.Enabled then
				entry.Hl.Enabled = true
			end
		end
		return
	end

	table.sort(list, function(a, b)
		return a.Score < b.Score
	end)
	for i, entry in list do
		entry.Hl.Enabled = (i <= MAX_ACTIVE_HIGHLIGHTS)
	end
end

local function startScheduler()
	if schedulerStarted then
		return
	end
	schedulerStarted = true

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		refreshOutlineBudget(now)

		-- 1) Atualiza tasks de VFX ativas (swap-remove para O(1))
		local idx = 1
		while idx <= #activeTasks do
			local item = activeTasks[idx]
			local elapsed = now - item.Start
			local p = math.clamp(elapsed / item.Duration, 0, 1)
			local keepGoing = (p < 1)
			if keepGoing then
				local res = item.Update(elapsed, p)
				if res == false then
					keepGoing = false
				end
			end

			if not keepGoing then
				item.Cleanup()
				local last = #activeTasks
				activeTasks[idx] = activeTasks[last]
				activeTasks[last] = nil
			else
				idx += 1
			end
		end

		-- 2) Atualiza flashes de contorno e aura persistente (reutilizando AnimeCelOutline sem criar novos Highlights)
		for hl, state in activeRimFlashes do
			if not hl.Parent then
				activeRimFlashes[hl] = nil
				continue
			end
			local persist = persistentRimStates[hl]
			local p = math.clamp((now - state.Start) / state.Duration, 0, 1)
			if p >= 1 then
				if persist then
					hl.FillColor = persist.FillColor
					hl.FillTransparency = persist.FillTransparency
					hl.OutlineColor = persist.OutlineColor
					hl.OutlineTransparency = persist.OutlineTransparency
				else
					hl.FillTransparency = 1
					hl.OutlineColor = state.OrigColor
					hl.OutlineTransparency = state.OrigTrans
				end
				activeRimFlashes[hl] = nil
			else
				local targetFillTrans = if persist then persist.FillTransparency else 1
				local targetOutCol = if persist then persist.OutlineColor else state.OrigColor
				local targetOutTrans = if persist then persist.OutlineTransparency else state.OrigTrans
				hl.FillTransparency = 0.42 + p * (targetFillTrans - 0.42)
				hl.OutlineColor = state.Color:Lerp(targetOutCol, p)
				hl.OutlineTransparency = 0.08 + p * (targetOutTrans - 0.08)
			end
		end

		for hl, persist in persistentRimStates do
			if not hl.Parent then
				persistentRimStates[hl] = nil
				continue
			end
			if activeRimFlashes[hl] == nil then
				local wave = if persist.PulseAmp > 0 then math.sin((now - persist.StartedAt) * persist.PulseSpeed) * persist.PulseAmp else 0
				hl.FillColor = persist.FillColor
				hl.FillTransparency = math.clamp(persist.FillTransparency + wave, 0.2, 0.95)
				hl.OutlineColor = persist.OutlineColor
				hl.OutlineTransparency = persist.OutlineTransparency
			end
		end

		-- 3) Linhas de velocidade estilo mangá
		if speedLinesContainer and speedLinesContainer.Visible then
			if now >= speedLinesEnd then
				speedLinesContainer.Visible = false
			else
				for sIdx, strip in speedLineStrips do
					local angle = ((sIdx - 1) / #speedLineStrips) * math.pi * 2 + (math.random() - 0.5) * 0.04
					local dist = 0.48 + math.random() * 0.14
					strip.Position = UDim2.fromScale(0.5 + math.cos(angle) * dist, 0.5 + math.sin(angle) * dist)
					strip.BackgroundTransparency = speedLinesAlpha + (sIdx % 3) * 0.08
				end
			end
		end
	end)
end

function AnimeVFX.PrewarmPool()
	startScheduler()
	getPoolFolder()
	makeVFXFolder()

	for _ = 1, 36 do
		if #pools.Block < 36 then
			table.insert(pools.Block, createPooledPart("Block"))
		end
	end
	for _ = 1, 24 do
		if #pools.Wedge < 24 then
			table.insert(pools.Wedge, createPooledPart("Wedge"))
		end
	end
	for _ = 1, 28 do
		if #pools.Sphere < 28 then
			table.insert(pools.Sphere, createPooledPart("Sphere"))
		end
	end
end

-- Configura iluminação e pós-processamento próprios para estética de anime vibrante
function AnimeVFX.ApplyEnvironmentLighting(isTrainingGrounds: boolean)
	pcall(function()
		(Lighting :: any).Technology = Enum.Technology.Future
	end)

	pcall(function()
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.25
		if isTrainingGrounds then
			-- Pôr de tarde dourado cinematográfico estilo Campo de Treinamento #3
			Lighting.Brightness = 2.75
			Lighting.ClockTime = 15.5
			Lighting.Ambient = Color3.fromRGB(80, 94, 92)
			Lighting.OutdoorAmbient = Color3.fromRGB(118, 136, 138)
			Lighting.ColorShift_Top = Color3.fromRGB(255, 240, 212)
			Lighting.ColorShift_Bottom = Color3.fromRGB(72, 92, 98)
			Lighting.EnvironmentDiffuseScale = 0.72
			Lighting.EnvironmentSpecularScale = 0.52
		else
			-- Fim de tarde dramático na Arena Pública
			Lighting.Brightness = 2.65
			Lighting.ClockTime = 16.0
			Lighting.Ambient = Color3.fromRGB(64, 68, 90)
			Lighting.OutdoorAmbient = Color3.fromRGB(98, 102, 130)
			Lighting.ColorShift_Top = Color3.fromRGB(255, 240, 218)
			Lighting.ColorShift_Bottom = Color3.fromRGB(56, 64, 96)
			Lighting.EnvironmentDiffuseScale = 0.72
			Lighting.EnvironmentSpecularScale = 0.50
		end
	end)

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	if isTrainingGrounds then
		atmo.Density = 0.34
		atmo.Offset = 0.14
		atmo.Color = Color3.fromRGB(196, 224, 255)
		atmo.Decay = Color3.fromRGB(122, 152, 194)
		atmo.Glare = 0.22
		atmo.Haze = 1.95
	else
		atmo.Density = 0.20
		atmo.Offset = 0.14
		atmo.Color = Color3.fromRGB(192, 212, 248)
		atmo.Decay = Color3.fromRGB(115, 134, 172)
		atmo.Glare = 0.14
		atmo.Haze = 1.15
	end

	local rays = Lighting:FindFirstChild("AnimeSunRays") :: SunRaysEffect?
	if not rays then
		rays = Instance.new("SunRaysEffect")
		rays.Name = "AnimeSunRays"
		rays.Parent = Lighting
	end
	rays.Intensity = if isTrainingGrounds then 0.12 else 0.08
	rays.Spread = 0.65

	local bloom = Lighting:FindFirstChild("AnimeBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "AnimeBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = if isTrainingGrounds then 0.35 else 0.44
	bloom.Size = 18
	bloom.Threshold = if isTrainingGrounds then 1.15 else 1.05
	bloomEffect = bloom

	local cc = Lighting:FindFirstChild("AnimeColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "AnimeColorCorrection"
		cc.Parent = Lighting
	end
	cc.Brightness = 0.02
	cc.Contrast = if isTrainingGrounds then 0.08 else 0.16
	cc.Saturation = if isTrainingGrounds then 0.15 else 0.20
	cc.TintColor = Color3.fromRGB(255, 255, 255)
	colorCorrection = cc
end

function AnimeVFX.SetupLighting()
	startScheduler()
	AnimeVFX.PrewarmPool()
	AnimeVFX.ApplyEnvironmentLighting(Workspace:GetAttribute("ServerMode") == "Training")
end

function AnimeVFX.RegisterScreenGui(screenGui: ScreenGui)
	startScheduler()
	if speedLinesContainer and speedLinesContainer.Parent then
		speedLinesContainer:Destroy()
	end
	speedLineStrips = {}

	local container = Instance.new("Frame")
	container.Name = "AnimeSpeedLines"
	container.Size = UDim2.fromScale(1, 1)
	container.BackgroundTransparency = 1
	container.Visible = false
	container.ZIndex = 1
	container.Parent = screenGui
	speedLinesContainer = container

	local lineCount = 24
	for i = 1, lineCount do
		local angle = ((i - 1) / lineCount) * math.pi * 2
		local strip = Instance.new("Frame")
		strip.Name = "SpeedLine_" .. tostring(i)
		strip.AnchorPoint = Vector2.new(0.5, 0.5)
		local dist = 0.52 + (i % 3) * 0.06
		strip.Position = UDim2.fromScale(0.5 + math.cos(angle) * dist, 0.5 + math.sin(angle) * dist)
		strip.Size = UDim2.new(0, if i % 2 == 0 then 3 else 5, 0.45, 0)
		strip.Rotation = math.deg(angle) + 90
		strip.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		strip.BackgroundTransparency = 0.35
		strip.BorderSizePixel = 0
		strip.Parent = container

		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.55, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		grad.Parent = strip

		table.insert(speedLineStrips, strip)
	end
end

function AnimeVFX.FlashSpeedLines(color: Color3, duration: number, intensity: number?)
	if not speedLinesContainer then
		return
	end
	speedLinesColor = color
	speedLinesAlpha = math.clamp(1 - (intensity or 0.7), 0.1, 0.85)
	speedLinesEnd = os.clock() + duration
	speedLinesContainer.Visible = true
	for _, strip in speedLineStrips do
		strip.BackgroundColor3 = speedLinesColor
	end
end

function AnimeVFX.PlayImpactFrame(tintColor: Color3, duration: number, invertLook: boolean?)
	local cc = colorCorrection
	local bloom = bloomEffect
	if not cc then
		return
	end

	impactToken += 1
	local myToken = impactToken

	cc.Brightness = if invertLook then -0.18 else 0.08
	cc.Contrast = if invertLook then 1.9 else 1.2
	cc.Saturation = if invertLook then -0.85 else -0.45
	cc.TintColor = tintColor
	if bloom then
		bloom.Intensity = 0.95
	end

	AnimeVFX.FlashSpeedLines(tintColor, duration + 0.08, 0.85)

	task.delay(duration, function()
		if impactToken ~= myToken then
			return
		end
		TweenService:Create(
			cc,
			TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Brightness = 0.02,
				Contrast = 0.14,
				Saturation = 0.18,
				TintColor = Color3.fromRGB(255, 255, 255),
			}
		):Play()
		if bloom then
			TweenService:Create(
				bloom,
				TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Intensity = 0.45 }
			):Play()
		end
	end)
end

-- Contorno cel-shaded de tinta escura em todo personagem
function AnimeVFX.AttachCelOutline(character: Model, outlineColor: Color3?, transparency: number?): Highlight
	AnimeVFX.RegisterRaycastIgnore(character)

	local existing = character:FindFirstChild("AnimeCelOutline")
	if existing and existing:IsA("Highlight") then
		existing.OutlineColor = outlineColor or DEFAULT_OUTLINE_COLOR
		existing.OutlineTransparency = transparency or DEFAULT_OUTLINE_TRANS
		trackedOutlines[existing] = character
		return existing
	end

	local hl = Instance.new("Highlight")
	hl.Name = "AnimeCelOutline"
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillTransparency = 1
	hl.OutlineColor = outlineColor or DEFAULT_OUTLINE_COLOR
	hl.OutlineTransparency = transparency or DEFAULT_OUTLINE_TRANS
	hl.Adornee = character
	hl.Parent = character
	trackedOutlines[hl] = character
	return hl
end

-- Reaproveita o Highlight existente do personagem para flash de impacto (zero alocação de Highlight)
function AnimeVFX.FlashCharacterRim(character: Model, color: Color3, duration: number)
	startScheduler()
	local hl = AnimeVFX.AttachCelOutline(character)
	local existingFlash = activeRimFlashes[hl]
	local persist = persistentRimStates[hl]
	local origColor = if existingFlash
		then existingFlash.OrigColor
		elseif persist then persist.OrigOutlineColor
		else hl.OutlineColor
	local origTrans = if existingFlash
		then existingFlash.OrigTrans
		elseif persist then persist.OrigOutlineTrans
		else hl.OutlineTransparency

	hl.FillColor = color
	hl.FillTransparency = 0.42
	hl.OutlineColor = color
	hl.OutlineTransparency = 0.08

	activeRimFlashes[hl] = {
		Start = os.clock(),
		Duration = math.max(0.05, duration),
		Color = color,
		OrigColor = origColor,
		OrigTrans = origTrans,
	}
end

-- Mantém um brilho/aura persistente no Highlight do personagem (ex: Gear Second rosado brilhante)
function AnimeVFX.SetCharacterPersistentGlow(
	character: Model,
	active: boolean,
	fillColor: Color3?,
	fillTransparency: number?,
	outlineColor: Color3?,
	outlineTransparency: number?,
	pulseSpeed: number?,
	pulseAmp: number?
)
	startScheduler()
	local existingHl = character:FindFirstChild("AnimeCelOutline")
	if not active then
		if existingHl and existingHl:IsA("Highlight") then
			local persist = persistentRimStates[existingHl]
			persistentRimStates[existingHl] = nil
			if not activeRimFlashes[existingHl] then
				existingHl.FillTransparency = 1
				existingHl.OutlineColor = if persist then persist.OrigOutlineColor else DEFAULT_OUTLINE_COLOR
				existingHl.OutlineTransparency = if persist then persist.OrigOutlineTrans else DEFAULT_OUTLINE_TRANS
			elseif persist then
				activeRimFlashes[existingHl].OrigColor = persist.OrigOutlineColor
				activeRimFlashes[existingHl].OrigTrans = persist.OrigOutlineTrans
			end
		end
		return
	end

	local hl = AnimeVFX.AttachCelOutline(character)
	local prevPersist = persistentRimStates[hl]
	local existingFlash = activeRimFlashes[hl]
	local origOutCol = if prevPersist
		then prevPersist.OrigOutlineColor
		elseif existingFlash then existingFlash.OrigColor
		else hl.OutlineColor
	local origOutTrans = if prevPersist
		then prevPersist.OrigOutlineTrans
		elseif existingFlash then existingFlash.OrigTrans
		else hl.OutlineTransparency

	local fCol = fillColor or Color3.fromRGB(255, 92, 132)
	local fTrans = fillTransparency or 0.63
	local oCol = outlineColor or Color3.fromRGB(255, 188, 210)
	local oTrans = outlineTransparency or 0.10

	persistentRimStates[hl] = {
		FillColor = fCol,
		FillTransparency = fTrans,
		OutlineColor = oCol,
		OutlineTransparency = oTrans,
		OrigOutlineColor = origOutCol,
		OrigOutlineTrans = origOutTrans,
		PulseSpeed = pulseSpeed or 0,
		PulseAmp = pulseAmp or 0,
		StartedAt = os.clock(),
	}
	if not activeRimFlashes[hl] then
		hl.FillColor = fCol
		hl.FillTransparency = fTrans
		hl.OutlineColor = oCol
		hl.OutlineTransparency = oTrans
	end
end

function AnimeVFX.AttachLimbTrail(
	character: Model,
	limbName: string,
	colorCore: Color3,
	colorEdge: Color3,
	duration: number,
	width: number?
)
	local limb = character:FindFirstChild(limbName) :: BasePart?
	if not limb then
		return
	end

	local halfW = (width or 0.75) * 0.5
	local att0 = Instance.new("Attachment")
	att0.Position = Vector3.new(0, halfW, 0)
	att0.Parent = limb

	local att1 = Instance.new("Attachment")
	att1.Position = Vector3.new(0, -halfW, 0)
	att1.Parent = limb

	local trail = Instance.new("Trail")
	trail.Attachment0 = att0
	trail.Attachment1 = att1
	trail.Lifetime = 0.18
	trail.MinLength = 0.05
	trail.FaceCamera = false
	trail.LightEmission = 1
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colorCore),
		ColorSequenceKeypoint.new(0.45, colorEdge),
		ColorSequenceKeypoint.new(1, colorEdge),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.7),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.6, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Parent = limb

	task.delay(duration, function()
		if trail.Parent then
			trail.Enabled = false
		end
		Debris:AddItem(trail, 0.22)
		Debris:AddItem(att0, 0.22)
		Debris:AddItem(att1, 0.22)
	end)
end

-- Arco de corte/impacto estilo anime usando partes do Pool e o Scheduler único
function AnimeVFX.SpawnCrescentSlash(
	centerCF: CFrame,
	startRadius: number,
	endRadius: number,
	arcDegrees: number,
	thickness: number,
	colorCore: Color3,
	colorOuter: Color3,
	duration: number,
	spinDegrees: number?
)
	startScheduler()
	local segCount = 8
	local halfArc = math.rad(arcDegrees * 0.5)
	local spinRad = math.rad(spinDegrees or 26)

	local outerSegs: { Part } = {}
	local coreSegs: { Part } = {}

	for i = 1, segCount do
		outerSegs[i] = acquirePart("Block", Vector3.new(0.1, 0.1, 0.1), colorOuter, Enum.Material.Neon, 0.15)
		coreSegs[i] = acquirePart("Block", Vector3.new(0.1, 0.1, 0.1), colorCore, Enum.Material.Neon, 0.05)
	end

	table.insert(activeTasks, {
		Start = os.clock(),
		Duration = math.max(0.04, duration),
		Update = function(_elapsed: number, p: number)
			local ease = 1 - ((1 - p) ^ 3)
			local curRadius = startRadius + (endRadius - startRadius) * ease
			local curCF = centerCF * CFrame.Angles(0, spinRad * ease, 0)
			local fade = p * p

			for i = 1, segCount do
				local u0 = (i - 1) / segCount
				local u1 = i / segCount
				local uMid = (u0 + u1) * 0.5
				local a0 = -halfArc + u0 * (halfArc * 2)
				local a1 = -halfArc + u1 * (halfArc * 2)

				local taper = math.sin(uMid * math.pi) ^ 0.75
				local p0 = (curCF * CFrame.new(math.sin(a0) * curRadius, 0, -math.cos(a0) * curRadius)).Position
				local p1 = (curCF * CFrame.new(math.sin(a1) * curRadius, 0, -math.cos(a1) * curRadius)).Position
				local chord = (p1 - p0).Magnitude
				local segCF = safeLookAt((p0 + p1) * 0.5, p1)

				local wOuter = math.max(0.05, thickness * taper * (1 - fade * 0.55))
				local hOuter = math.max(0.04, thickness * 0.28 * taper)
				local oSeg = outerSegs[i]
				oSeg.Size = Vector3.new(wOuter, hOuter, chord + 0.12)
				oSeg.CFrame = segCF
				oSeg.Transparency = 0.12 + fade * 0.88

				local cSeg = coreSegs[i]
				cSeg.Size = Vector3.new(wOuter * 0.45, hOuter * 1.25, chord + 0.08)
				cSeg.CFrame = segCF
				cSeg.Transparency = 0.05 + fade * 0.95
			end
			return true
		end,
		Cleanup = function()
			for i = 1, segCount do
				releasePart("Block", outerSegs[i])
				releasePart("Block", coreSegs[i])
			end
		end,
	})
end

function AnimeVFX.SpawnShockwaveRing(
	centerCF: CFrame,
	startRadius: number,
	endRadius: number,
	thickness: number,
	color: Color3,
	duration: number
)
	AnimeVFX.SpawnCrescentSlash(centerCF, startRadius, endRadius, 355, thickness, Color3.fromRGB(255, 255, 255), color, duration, 18)
end

-- Explosão cel-shaded em 2 camadas + estilhaços radiais (pooled, sem Tweens)
function AnimeVFX.SpawnCelBurst(
	position: Vector3,
	startSize: number,
	endSize: number,
	colorCore: Color3,
	colorOuter: Color3,
	duration: number,
	shardCount: number?
)
	startScheduler()
	local outer = acquirePart("Sphere", Vector3.new(startSize, startSize, startSize), colorOuter, Enum.Material.Neon, 0.18)
	local inner = acquirePart("Sphere", Vector3.new(startSize * 0.62, startSize * 0.62, startSize * 0.62), colorCore, Enum.Material.Neon, 0.05)
	outer.CFrame = CFrame.new(position)
	inner.CFrame = CFrame.new(position)

	table.insert(activeTasks, {
		Start = os.clock(),
		Duration = math.max(0.04, duration),
		Update = function(_elapsed: number, p: number)
			local ease = 1 - ((1 - p) ^ 4)
			local curOut = startSize + (endSize - startSize) * ease
			outer.Size = Vector3.new(curOut, curOut, curOut)
			outer.Transparency = 0.18 + p * 0.82

			local pIn = math.clamp(p / 0.78, 0, 1)
			local easeIn = 1 - ((1 - pIn) ^ 4)
			local startIn = startSize * 0.62
			local curIn = startIn + (endSize * 0.72 - startIn) * easeIn
			inner.Size = Vector3.new(curIn, curIn, curIn)
			inner.Transparency = 0.05 + pIn * 0.95
			return true
		end,
		Cleanup = function()
			releasePart("Sphere", outer)
			releasePart("Sphere", inner)
		end,
	})

	if (shardCount or 0) > 0 then
		AnimeVFX.SpawnSparkShards(position, shardCount :: number, colorCore, colorOuter, endSize * 2.2, endSize * 0.25, 0.15)
	end
end

-- Agulhas afiadas de faísca usando Pool e Scheduler único
function AnimeVFX.SpawnSparkShards(
	origin: Vector3,
	count: number,
	colorCore: Color3,
	colorEdge: Color3,
	speed: number,
	scale: number,
	upwardBias: number?
)
	startScheduler()
	local budget = if performanceMode then 110 else MAX_ACTIVE_EFFECTS
	if #activeTasks >= budget then
		return
	end

	local effCount = if performanceMode then math.max(2, math.ceil(count * 0.5)) else count
	local up = upwardBias or 0
	for i = 1, effCount do
		local dir = Vector3.new(math.random() - 0.5, (math.random() - 0.35) + up, math.random() - 0.5)
		if dir.Magnitude < 0.05 then
			dir = Vector3.new(0, 1, 0)
		end
		dir = dir.Unit

		local life = 0.18 + math.random() * 0.15
		local travel = speed * life * (0.7 + math.random() * 0.6)
		local len = (1.6 + math.random() * 2.0) * scale
		local thick = (0.14 + math.random() * 0.1) * scale
		local startPos = origin + dir * (0.4 * scale)
		local delta = dir * travel

		local shard = acquirePart(
			"Sphere",
			Vector3.new(thick, thick, len),
			if i % 2 == 0 then colorCore else colorEdge,
			Enum.Material.Neon,
			0.08
		)
		local rotCF = safeLookAt(startPos, startPos + dir).Rotation
		shard.CFrame = CFrame.new(startPos) * rotCF

		table.insert(activeTasks, {
			Start = os.clock(),
			Duration = life,
			Update = function(_elapsed: number, p: number)
				local ease = 1 - ((1 - p) ^ 2)
				local pos = startPos + delta * ease
				shard.CFrame = CFrame.new(pos) * rotCF
				shard.Size = Vector3.new(thick * (1 - 0.75 * ease), thick * (1 - 0.75 * ease), len * (1 - 0.6 * ease))
				shard.Transparency = 0.08 + p * 0.92
				return true
			end,
			Cleanup = function()
				releasePart("Sphere", shard)
			end,
		})
	end
end

-- Línguas de fogo esculpidas com Wedge + núcleo incandescente e mudança de cor (pooled)
function AnimeVFX.SpawnFlameTongues(
	origin: Vector3,
	count: number,
	colorCore: Color3,
	colorOuter: Color3,
	scale: number,
	riseSpeed: number,
	spread: number
)
	startScheduler()
	if #activeTasks >= MAX_ACTIVE_EFFECTS then
		return
	end

	for i = 1, count do
		local p0 = origin + Vector3.new((math.random() - 0.5) * spread, math.random() * 0.4, (math.random() - 0.5) * spread)
		local life = 0.24 + math.random() * 0.16
		local isCore = (i % 2 == 1)
		local baseW = (if isCore then 0.52 else 0.88) * scale
		local baseH = (if isCore then 1.65 else 2.35) * scale
		local startTrans = if isCore then 0.05 else 0.24
		local drift = Vector3.new((math.random() - 0.5) * spread * 0.95, riseSpeed * life, (math.random() - 0.5) * spread * 0.95)
		local yaw = math.random() * math.pi * 2
		local tilt = (math.random() - 0.5) * 0.55
		local spinDir = if i % 2 == 0 then 2.8 else -2.8
		local rotCF = CFrame.Angles(tilt, yaw, tilt * 0.6)
		local startCol = if isCore then Color3.fromRGB(255, 250, 220) else colorCore
		local endCol = if isCore then colorCore else colorOuter

		local blade = acquirePart(
			"Wedge",
			Vector3.new(baseW, baseH, baseW),
			startCol,
			Enum.Material.Neon,
			startTrans
		)
		blade.CFrame = CFrame.new(p0) * rotCF

		table.insert(activeTasks, {
			Start = os.clock(),
			Duration = life,
			Update = function(_elapsed: number, p: number)
				local ease = 1 - ((1 - p) ^ 2)
				local w = baseW * (1 - 0.85 * ease)
				local h = baseH * (1 + 0.62 * ease)
				blade.CFrame = CFrame.new(p0 + drift * ease) * rotCF * CFrame.Angles(0, spinDir * ease, 0)
				blade.Size = Vector3.new(w, h, w)
				blade.Color = startCol:Lerp(endCol, math.min(1, p * 1.25))
				blade.Transparency = startTrans + (1 - startTrans) * (p ^ 1.35)
				return true
			end,
			Cleanup = function()
				releasePart("Wedge", blade)
			end,
		})
	end
end

-- Cunhas de cone de fogo para habilidades contínuas (Roar/Chicotes) usando o pool sem alocação por frame
function AnimeVFX.SpawnFlameWedgeBurst(
	origin: Vector3,
	targetPos: Vector3,
	aimDir: Vector3,
	startColor: Color3,
	endColor: Color3,
	endScale: number,
	duration: number
)
	startScheduler()
	if #activeTasks >= MAX_ACTIVE_EFFECTS then
		return
	end

	local startRot = CFrame.lookAt(origin, targetPos).Rotation * CFrame.Angles(math.rad(-90), 0, math.random() * 6.28)
	local endRot = CFrame.lookAt(targetPos, targetPos + aimDir).Rotation * CFrame.Angles(math.rad(-90), 0, math.random() * 6.28)
	local startSize = Vector3.new(1.9, 3.2, 2.3)
	local endSize = Vector3.new(endScale * 1.08, endScale * 1.62, endScale * 1.08)

	local blade = acquirePart("Wedge", startSize, startColor, Enum.Material.Neon, 0.14)
	blade.CFrame = CFrame.new(origin) * startRot

	table.insert(activeTasks, {
		Start = os.clock(),
		Duration = duration,
		Update = function(_elapsed: number, p: number)
			local ease = 1 - ((1 - p) ^ 2)
			local pos = origin:Lerp(targetPos, ease)
			blade.CFrame = CFrame.new(pos) * startRot:Lerp(endRot, ease)
			blade.Size = startSize:Lerp(endSize, ease)
			blade.Color = startColor:Lerp(endColor, math.min(1, p * 1.15))
			blade.Transparency = 0.14 + 0.86 * (p ^ 1.25)
			return true
		end,
		Cleanup = function()
			releasePart("Wedge", blade)
		end,
	})
end

-- Raios angulares em zigue-zague (pooled)
function AnimeVFX.SpawnLightningArcs(
	origin: Vector3,
	boltCount: number,
	colorA: Color3,
	colorB: Color3,
	reach: number,
	thickness: number,
	duration: number
)
	startScheduler()
	if #activeTasks >= MAX_ACTIVE_EFFECTS then
		return
	end

	for _ = 1, boltCount do
		local dir = Vector3.new(math.random() - 0.5, (math.random() - 0.3) * 0.9, math.random() - 0.5)
		if dir.Magnitude < 0.05 then
			dir = Vector3.new(0, 1, 0)
		end
		dir = dir.Unit

		local p0 = origin + dir * 0.7
		local segs = 3
		for s = 1, segs do
			local jitter = Vector3.new((math.random() - 0.5) * reach * 0.35, (math.random() - 0.5) * reach * 0.35, (math.random() - 0.5) * reach * 0.35)
			local p1 = p0 + dir * (reach / segs) + jitter
			local dist = (p1 - p0).Magnitude
			local isAlt = (s % 2 == 0)
			local usePlastic = (colorB == Color3.fromRGB(10, 4, 8) or colorB == Color3.fromRGB(10, 6, 12)) and isAlt
			local bolt = acquirePart(
				"Block",
				Vector3.new(thickness, thickness, dist + 0.08),
				if isAlt then colorB else colorA,
				if usePlastic then Enum.Material.SmoothPlastic else Enum.Material.Neon,
				0.05
			)
			bolt.CFrame = safeLookAt((p0 + p1) * 0.5, p1)

			table.insert(activeTasks, {
				Start = os.clock(),
				Duration = math.max(0.05, duration),
				Update = function(_elapsed: number, p: number)
					local ease = 1 - ((1 - p) ^ 2)
					local t = thickness * (1 - 0.85 * ease)
					bolt.Size = Vector3.new(t, t, dist * (1 + 0.15 * ease))
					bolt.Transparency = 0.05 + 0.95 * p
					return true
				end,
				Cleanup = function()
					releasePart("Block", bolt)
				end,
			})
			p0 = p1
		end
	end
end

local function makeSurfaceBasis(surfaceNormal: Vector3): (Vector3, Vector3, Vector3)
	local n = if surfaceNormal.Magnitude > 0.01 then surfaceNormal.Unit else Vector3.new(0, 1, 0)
	local ref = if math.abs(n.Y) < 0.92 then Vector3.new(0, 1, 0) else Vector3.new(0, 0, 1)
	local tangU = ref:Cross(n).Unit
	local tangV = n:Cross(tangU).Unit
	return n, tangU, tangV
end

-- Cratera / estilhaços em qualquer superfície (chão horizontal ou parede vertical) usando Pool
function AnimeVFX.SpawnSurfaceCrater(
	surfPos: Vector3,
	surfaceNormal: Vector3,
	radius: number,
	rockCount: number,
	surfColor: Color3?,
	surfMat: Enum.Material?
)
	startScheduler()
	local n, tangU, tangV = makeSurfaceBasis(surfaceNormal)
	local color = surfColor or Color3.fromRGB(72, 76, 88)
	local mat = surfMat or Enum.Material.Concrete

	for i = 1, rockCount do
		local angle = ((i - 1) / rockCount) * math.pi * 2 + (math.random() - 0.5) * 0.35
		local rad = radius * (0.65 + math.random() * 0.45)
		local radialVec = tangU * math.cos(angle) + tangV * math.sin(angle)
		local rockPos = surfPos + radialVec * rad - n * 0.35
		local sz = Vector3.new(1.1 + math.random() * 1.1, 0.8 + math.random() * 0.85, 1.4 + math.random() * 1.1)
		local lookInCF = CFrame.lookAt(rockPos, surfPos, n)
		local baseRot = lookInCF.Rotation * CFrame.Angles(math.rad(-36 - math.random() * 24), 0, math.rad((math.random() - 0.5) * 20))

		local rock = acquirePart("Wedge", sz, color, mat, 0)
		rock.CFrame = CFrame.new(rockPos) * baseRot

		local totalLife = 1.55
		table.insert(activeTasks, {
			Start = os.clock(),
			Duration = totalLife,
			Update = function(elapsed: number, _p: number)
				if elapsed < 0.14 then
					local u = elapsed / 0.14
					local rise = math.sin(u * math.pi * 0.65) * 0.62
					rock.CFrame = CFrame.new(rockPos + n * rise) * baseRot
				elseif elapsed > 1.12 then
					local u = math.clamp((elapsed - 1.12) / (totalLife - 1.12), 0, 1)
					local sink = u * u * 1.4
					rock.CFrame = CFrame.new(rockPos + n * (0.55 - sink)) * baseRot
					rock.Transparency = u
				end
				return true
			end,
			Cleanup = function()
				releasePart("Wedge", rock)
			end,
		})
	end
end

-- Cratera no chão usando Raycast cacheado
function AnimeVFX.SpawnGroundCrater(position: Vector3, radius: number, rockCount: number)
	startScheduler()
	local result = Workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -18, 0), cachedRayParams)
	if not result then
		return
	end
	AnimeVFX.SpawnSurfaceCrater(result.Position, Vector3.new(0, 1, 0), radius, rockCount, result.Instance.Color, result.Instance.Material)
end

-- Rachadura / fissura em qualquer superfície (chão ou parede vertical)
function AnimeVFX.SpawnSurfaceCrack(
	origin: Vector3,
	surfaceNormal: Vector3,
	dir: Vector3,
	length: number,
	glowColor: Color3
)
	startScheduler()
	local n, tangU, _ = makeSurfaceBasis(surfaceNormal)
	local projected = dir - n * dir:Dot(n)
	local fwd = if projected.Magnitude > 0.05 then projected.Unit else tangU
	local sideVec = fwd:Cross(n)
	if sideVec.Magnitude < 0.05 then
		sideVec = tangU
	else
		sideVec = sideVec.Unit
	end

	local segCount = 4
	local segLen = length / segCount
	local curPos = origin + n * 0.05

	for s = 1, segCount do
		local nextPos = curPos + fwd * segLen + sideVec * ((math.random() - 0.5) * 1.6)
		local mid = (curPos + nextPos) * 0.5
		local dist = (nextPos - curPos).Magnitude
		local width = math.max(0.18, 0.52 * (1 - (s - 1) / (segCount + 1)))

		local scar = acquirePart("Block", Vector3.new(width, 0.08, dist + 0.15), Color3.fromRGB(12, 10, 14), Enum.Material.SmoothPlastic, 0.1)
		local glow = acquirePart("Block", Vector3.new(width * 0.45, 0.10, dist), glowColor, Enum.Material.Neon, 0.15)
		local cf = CFrame.lookAt(mid, nextPos, n)
		scar.CFrame = cf
		glow.CFrame = cf

		table.insert(activeTasks, {
			Start = os.clock(),
			Duration = 1.15,
			Update = function(elapsed: number, _p: number)
				if elapsed > 0.65 then
					local u = (elapsed - 0.65) / 0.50
					scar.Transparency = 0.1 + 0.9 * u
					glow.Transparency = 0.15 + 0.85 * u
				end
				return true
			end,
			Cleanup = function()
				releasePart("Block", scar)
				releasePart("Block", glow)
			end,
		})
		curPos = nextPos
	end
end

-- Rachadura no chão usando Raycast cacheado
function AnimeVFX.SpawnGroundCrack(origin: Vector3, dir: Vector3, length: number, glowColor: Color3)
	startScheduler()
	local res = Workspace:Raycast(origin + Vector3.new(0, 4, 0), Vector3.new(0, -16, 0), cachedRayParams)
	local groundOrigin = if res then (Vector3.new(origin.X, res.Position.Y, origin.Z)) else origin
	AnimeVFX.SpawnSurfaceCrack(groundOrigin, Vector3.new(0, 1, 0), dir, length, glowColor)
end

-- Poeira espalhada ao longo da superfície atingida (usado no impacto vertical na parede)
function AnimeVFX.SpawnSurfaceDustBurst(origin: Vector3, surfaceNormal: Vector3, color: Color3?, count: number?)
	startScheduler()
	if #activeTasks >= MAX_ACTIVE_EFFECTS then
		return
	end
	local n, tangU, tangV = makeSurfaceBasis(surfaceNormal)
	local col = color or Color3.fromRGB(205, 208, 218)
	local num = count or 8
	for i = 1, num do
		local angle = ((i - 1) / num) * math.pi * 2 + (math.random() - 0.5) * 0.4
		local tangent = tangU * math.cos(angle) + tangV * math.sin(angle)
		local spreadDir = (tangent * (0.85 + math.random() * 0.3) + n * (0.25 + math.random() * 0.35)).Unit
		local puff = acquirePart("Sphere", Vector3.new(1.0, 0.85, 1.0), col, Enum.Material.SmoothPlastic, 0.32)
		local p0 = origin + tangent * 1.1 + n * 0.35
		puff.CFrame = CFrame.new(p0)

		table.insert(activeTasks, {
			Start = os.clock(),
			Duration = 0.38,
			Update = function(_elapsed: number, p: number)
				local ease = 1 - ((1 - p) ^ 2)
				local sz = 1.0 + 1.45 * ease
				puff.CFrame = CFrame.new(p0 + spreadDir * (3.6 * ease))
				puff.Size = Vector3.new(sz, sz, sz)
				puff.Transparency = 0.32 + 0.68 * p
				return true
			end,
			Cleanup = function()
				releasePart("Sphere", puff)
			end,
		})
	end
end

-- Poeira leve de pouso/dash/impacto (pooled)
function AnimeVFX.SpawnDustBurst(origin: Vector3, color: Color3?, count: number?)
	startScheduler()
	local budget = if performanceMode then 110 else MAX_ACTIVE_EFFECTS
	if #activeTasks >= budget then
		return
	end
	local col = color or Color3.fromRGB(205, 208, 218)
	local rawN = count or 6
	local n = if performanceMode then math.max(2, math.ceil(rawN * 0.5)) else rawN
	for i = 1, n do
		local angle = ((i - 1) / n) * math.pi * 2 + (math.random() - 0.5) * 0.4
		local dir = Vector3.new(math.cos(angle), 0.15 + math.random() * 0.25, math.sin(angle)).Unit
		local puff = acquirePart("Sphere", Vector3.new(0.85, 0.6, 0.85), col, Enum.Material.SmoothPlastic, 0.35)
		local p0 = origin + Vector3.new(math.cos(angle) * 0.9, 0.2, math.sin(angle) * 0.9)
		puff.CFrame = CFrame.new(p0)

		table.insert(activeTasks, {
			Start = os.clock(),
			Duration = 0.32,
			Update = function(_elapsed: number, p: number)
				local ease = 1 - ((1 - p) ^ 2)
				local sz = 0.85 + 1.15 * ease
				puff.CFrame = CFrame.new(p0 + dir * (2.6 * ease))
				puff.Size = Vector3.new(sz, sz * 0.68, sz)
				puff.Transparency = 0.35 + 0.65 * p
				return true
			end,
			Cleanup = function()
				releasePart("Sphere", puff)
			end,
		})
	end
end

-- Escudo visual ao bloquear golpe ou quebrar defesa
function AnimeVFX.SpawnBlockShield(target: Model, isGuardBreak: boolean)
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local cf = root.CFrame * CFrame.new(0, 0.35, -1.7) * CFrame.Angles(math.rad(90), 0, 0)
	if isGuardBreak then
		AnimeVFX.SpawnShockwaveRing(cf, 0.9, 5.8, 0.8, Color3.fromRGB(255, 65, 50), 0.30)
		AnimeVFX.SpawnSparkShards(cf.Position, 10, Color3.fromRGB(255, 210, 120), Color3.fromRGB(255, 60, 45), 26, 0.65, 0.15)
	else
		AnimeVFX.SpawnCrescentSlash(root.CFrame * CFrame.new(0, 0.4, -1.35) * CFrame.Angles(math.rad(88), 0, 0), 0.8, 3.0, 200, 0.45, Color3.fromRGB(220, 245, 255), Color3.fromRGB(95, 185, 255), 0.20, 0)
	end
end

local AFTERIMAGE_LIMBS = {
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
	RightUpperArm = true,
	RightLowerArm = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
}

-- Silhueta fantasma leve usando Pool (nunca clona acessórios nem cria Highlights)
function AnimeVFX.SpawnAfterimage(character: Model, tintColor: Color3, duration: number)
	startScheduler()
	if #activeTasks >= MAX_ACTIVE_EFFECTS then
		return
	end

	local clonedParts: { Part } = {}
	for _, child in character:GetChildren() do
		if child:IsA("BasePart") and AFTERIMAGE_LIMBS[child.Name] and child.Transparency < 1 then
			local clone = acquirePart("Block", child.Size * 0.95, tintColor, Enum.Material.Neon, 0.56)
			clone.CFrame = child.CFrame
			table.insert(clonedParts, clone)
		end
	end

	if #clonedParts == 0 then
		return
	end

	table.insert(activeTasks, {
		Start = os.clock(),
		Duration = math.max(0.05, duration),
		Update = function(_elapsed: number, p: number)
			local t = 0.56 + 0.44 * p
			for _, part in clonedParts do
				part.Transparency = t
			end
			return true
		end,
		Cleanup = function()
			for _, part in clonedParts do
				releasePart("Block", part)
			end
		end,
	})
end

-- Fagulhas e ondas de choque ao colidir dois golpes M1 (M1 Clash)
function AnimeVFX.SpawnClashSparks(pos: Vector3, accentColor: Color3?)
	startScheduler()
	local edge = accentColor or Color3.fromRGB(255, 215, 110)
	local core = Color3.fromRGB(255, 252, 240)
	local baseCF = CFrame.new(pos)
	AnimeVFX.SpawnShockwaveRing(baseCF * CFrame.Angles(math.rad(90), 0, 0), 0.7, 6.2, 0.85, edge, 0.24)
	AnimeVFX.SpawnShockwaveRing(baseCF * CFrame.Angles(0, math.rad(45), math.rad(35)), 0.6, 5.4, 0.6, core, 0.20)
	AnimeVFX.SpawnSparkShards(pos, 12, core, edge, 30, 0.72, 0.25)
	AnimeVFX.SpawnDustBurst(pos - Vector3.new(0, 1.8, 0), Color3.fromRGB(220, 224, 232), 6)
end

-- Explosão nítida de evasiva (Ragdoll Cancel / Escape)
function AnimeVFX.SpawnEvasiveBurst(character: Model, accentColor: Color3?)
	startScheduler()
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local col = accentColor or Color3.fromRGB(165, 235, 255)
	local origin = root.Position
	AnimeVFX.SpawnShockwaveRing(root.CFrame * CFrame.Angles(math.rad(90), 0, 0), 0.9, 6.8, 0.8, col, 0.26)
	AnimeVFX.SpawnShockwaveRing(root.CFrame, 0.7, 5.2, 0.55, Color3.fromRGB(255, 255, 255), 0.22)
	AnimeVFX.SpawnSparkShards(origin, 10, Color3.fromRGB(255, 255, 255), col, 24, 0.65, 0.15)
	AnimeVFX.SpawnDustBurst(origin - Vector3.new(0, 2.0, 0), Color3.fromRGB(225, 238, 250), 6)

	task.spawn(function()
		for i = 1, 3 do
			if not character.Parent then
				break
			end
			AnimeVFX.SpawnAfterimage(character, col, 0.22)
			if i < 3 then
				task.wait(0.06)
			end
		end
	end)
end

-- Destroços 3D balísticos pooled para destruição de cenário estilo Jujutsu Shenanigans
function AnimeVFX.SpawnWorldDestruction(
	pos: Vector3,
	chunks: { { Pos: Vector3, Size: Vector3, Color: Color3, Material: Enum.Material, Vel: Vector3 } }
)
	startScheduler()
	AnimeVFX.SpawnDustBurst(pos, Color3.fromRGB(190, 194, 204), 8)
	if #activeTasks >= MAX_ACTIVE_EFFECTS then
		return
	end

	local floorY = math.max(0.25, pos.Y - 3.0)
	local maxChunks = if performanceMode then 6 else 14
	local count = math.min(#chunks, maxChunks)
	for i = 1, count do
		if #activeTasks >= MAX_ACTIVE_EFFECTS then
			break
		end
		local ch = chunks[i]
		local sz = Vector3.new(
			math.clamp(ch.Size.X, 0.6, 3.8),
			math.clamp(ch.Size.Y, 0.6, 3.8),
			math.clamp(ch.Size.Z, 0.6, 3.8)
		)
		local col = ch.Color or Color3.fromRGB(120, 125, 138)
		local mat = ch.Material or Enum.Material.Concrete
		local rock = acquirePart("Block", sz, col, mat, 0.04)
		local p0 = ch.Pos
		local v0 = ch.Vel
		local rot0 = CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28)
		local spinX = (math.random() - 0.5) * 14
		local spinY = (math.random() - 0.5) * 14
		local spinZ = (math.random() - 0.5) * 14
		local dur = 0.85 + math.random() * 0.35
		rock.CFrame = CFrame.new(p0) * rot0

		table.insert(activeTasks, {
			Start = os.clock(),
			Duration = dur,
			Update = function(elapsed: number, p: number)
				local g = 92
				local curPos = Vector3.new(
					p0.X + v0.X * elapsed,
					p0.Y + v0.Y * elapsed - 0.5 * g * elapsed * elapsed,
					p0.Z + v0.Z * elapsed
				)
				if curPos.Y < floorY then
					curPos = Vector3.new(curPos.X, floorY, curPos.Z)
				end
				local rot = rot0 * CFrame.Angles(spinX * elapsed, spinY * elapsed, spinZ * elapsed)
				local scale = if p > 0.72 then math.clamp((1 - p) / 0.28, 0.05, 1) else 1
				rock.Size = sz * scale
				rock.Transparency = if p > 0.75 then 0.04 + 0.96 * ((p - 0.75) / 0.25) else 0.04
				rock.CFrame = CFrame.new(curPos) * rot
				return true
			end,
			Cleanup = function()
				releasePart("Block", rock)
			end,
		})
	end
end

function AnimeVFX.SetPerformanceMode(enabled: boolean)
	performanceMode = enabled
	pcall(function()
		Lighting.GlobalShadows = not enabled
	end)
end

function AnimeVFX.IsPerformanceMode(): boolean
	return performanceMode
end

-- Parry / Perfect Block (anel dourado-ciano duplo + brilho nítido)
function AnimeVFX.SpawnPerfectBlock(pos: Vector3, target: Model?)
	startScheduler()
	local gold = Color3.fromRGB(255, 224, 98)
	local cyan = Color3.fromRGB(130, 235, 255)
	local cf = CFrame.new(pos)
	AnimeVFX.SpawnShockwaveRing(cf * CFrame.Angles(math.rad(90), 0, 0), 0.8, 6.4, 0.85, gold, 0.24)
	AnimeVFX.SpawnShockwaveRing(cf, 0.7, 5.2, 0.55, cyan, 0.20)
	AnimeVFX.SpawnSparkShards(pos, 12, Color3.new(1, 1, 1), gold, 32, 0.72, 0.20)
	if target then
		AnimeVFX.FlashCharacterRim(target, gold, 0.26)
	end
end

-- Impulso de Wall-Hop / Parkour na parede
function AnimeVFX.SpawnWallHopBurst(pos: Vector3, normal: Vector3, accentColor: Color3?)
	startScheduler()
	local col = accentColor or Color3.fromRGB(215, 235, 255)
	local nUnit = if normal.Magnitude > 0.05 then normal.Unit else Vector3.new(0, 0, 1)
	local ringCF = safeLookAt(pos, pos + nUnit) * CFrame.Angles(math.rad(90), 0, 0)
	AnimeVFX.SpawnShockwaveRing(ringCF, 0.6, 4.8, 0.55, col, 0.22)
	AnimeVFX.SpawnSurfaceDustBurst(pos, nUnit, Color3.fromRGB(215, 220, 230), 5)
end

-- Cura instantânea por eliminação (Kill Siphon)
function AnimeVFX.SpawnSiphonHeal(character: Model)
	startScheduler()
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local healCol = Color3.fromRGB(72, 245, 152)
	AnimeVFX.FlashCharacterRim(character, healCol, 0.35)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(root.Position - Vector3.new(0, 2.2, 0)), 0.9, 5.6, 0.65, healCol, 0.30)
	AnimeVFX.SpawnSparkShards(root.Position, 8, Color3.fromRGB(220, 255, 235), healCol, 18, 0.58, 0.65)
end

-- Explosão e aura contínua do Modo Despertar [G] (100% pooled, zero ParticleEmitter)
function AnimeVFX.StartAwakeningAura(character: Model, accentColor: Color3, vfxStyle: string?, duration: number)
	startScheduler()
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local coreWhite = Color3.fromRGB(255, 252, 245)
	local origin = root.Position
	AnimeVFX.FlashCharacterRim(character, accentColor, 0.55)
	AnimeVFX.SpawnCelBurst(origin, 2.2, 12.5, coreWhite, accentColor, 0.36, 16)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(origin - Vector3.new(0, 2.3, 0)), 1.4, 14.0, 1.2, accentColor, 0.36)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(origin) * CFrame.Angles(math.rad(90), 0, 0), 1.1, 10.5, 0.9, coreWhite, 0.28)
	AnimeVFX.SpawnSparkShards(origin, 14, coreWhite, accentColor, 34, 0.85, 0.35)

	task.spawn(function()
		local started = os.clock()
		while character.Parent
			and character:GetAttribute("Awakened") == true
			and (os.clock() - started) < (duration + 0.4)
		do
			local curRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not curRoot then
				break
			end
			local torsoPos = curRoot.Position
			if vfxStyle == "Fire" then
				AnimeVFX.SpawnFlameTongues(torsoPos - Vector3.new(0, 1.5, 0), if performanceMode then 2 else 3, coreWhite, accentColor, 0.85, 10.5, 2.0)
			elseif vfxStyle == "Rubber" then
				AnimeVFX.SpawnDustBurst(torsoPos - Vector3.new(0, 1.2, 0), Color3.fromRGB(255, 185, 195), if performanceMode then 2 else 3)
			else
				AnimeVFX.SpawnFlameTongues(torsoPos - Vector3.new(0, 1.6, 0), if performanceMode then 1 else 2, coreWhite, accentColor, 0.72, 9.5, 2.1)
				if not performanceMode and math.random() < 0.45 then
					AnimeVFX.SpawnLightningArcs(torsoPos, 2, coreWhite, accentColor, 3.2, 0.11, 0.14)
				end
			end
			task.wait(if performanceMode then 0.14 else 0.085)
		end
	end)
end

export type WeaponRigEntry = {
	Part: BasePart,
	Offset: CFrame,
}

local KUNAI_IRON = Color3.fromRGB(54, 58, 70)
local KUNAI_STEEL = Color3.fromRGB(220, 226, 236)
local KUNAI_WRAP = Color3.fromRGB(238, 240, 244)
local KUNAI_STRAP = Color3.fromRGB(38, 42, 52)
local SHURIKEN_DARK = Color3.fromRGB(40, 44, 54)
local WIND_TRAIL_HEAD = Color3.fromRGB(236, 242, 250)
local WIND_TRAIL_TAIL = Color3.fromRGB(170, 192, 218)

function AnimeVFX.AttachWeaponTrail(part: BasePart, p0: Vector3, p1: Vector3, c0: Color3, c1: Color3, lifetime: number): Trail
	local a0 = Instance.new("Attachment")
	a0.Position = p0
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = p1
	a1.Parent = part

	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Lifetime = lifetime
	tr.MinLength = 0.05
	tr.FaceCamera = true
	tr.LightEmission = 0.25
	tr.Color = ColorSequence.new(c0, c1)
	tr.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.50),
		NumberSequenceKeypoint.new(0.45, 0.72),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	tr.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	tr.Parent = part
	return tr
end

function AnimeVFX.CreateAnimeKunaiRig(
	parent: Instance,
	initialCF: CFrame,
	trailHeadCol: Color3?,
	trailTailCol: Color3?
): (Model, BasePart, { WeaponRigEntry }, Trail)
	local model = Instance.new("Model")
	model.Name = "AnimeKunaiModel"
	local entries: { WeaponRigEntry } = {}

	local function makePart(name: string, size: Vector3, localCF: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape or Enum.PartType.Block
		p.Size = size
		p.Color = col
		p.Material = mat
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = initialCF * localCF
		p.Parent = model
		table.insert(entries, { Part = p, Offset = localCF })
		return p
	end

	local function makeWedge(name: string, size: Vector3, localCF: CFrame, col: Color3): WedgePart
		local w = Instance.new("WedgePart")
		w.Name = name
		w.Size = size
		w.Color = col
		w.Material = Enum.Material.Metal
		w.Anchored = true
		w.CanCollide = false
		w.CanQuery = false
		w.CanTouch = false
		w.Massless = true
		w.CastShadow = false
		w.CFrame = initialCF * localCF
		w.Parent = model
		table.insert(entries, { Part = w, Offset = localCF })
		return w
	end

	local handle = makePart("KunaiHandle", Vector3.new(0.72, 0.11, 0.11), CFrame.new(0, 0, 0.40) * CFrame.Angles(0, math.rad(90), 0), KUNAI_WRAP, Enum.Material.Fabric, Enum.PartType.Cylinder)
	makePart("HandleStrapA", Vector3.new(0.07, 0.122, 0.122), CFrame.new(0, 0, 0.12) * CFrame.Angles(0, math.rad(90), 0), KUNAI_STRAP, Enum.Material.Metal, Enum.PartType.Cylinder)
	makePart("HandleStrapB", Vector3.new(0.07, 0.122, 0.122), CFrame.new(0, 0, 0.68) * CFrame.Angles(0, math.rad(90), 0), KUNAI_STRAP, Enum.Material.Metal, Enum.PartType.Cylinder)
	makePart("KunaiCollar", Vector3.new(0.16, 0.09, 0.08), CFrame.new(0, 0, 0.02), SHURIKEN_DARK, Enum.Material.Metal)

	local ringR = 0.125
	local ringCenter = Vector3.new(0, 0, 0.90)
	for i = 0, 7 do
		local ang = math.rad(i * 45)
		local segCF = CFrame.new(ringCenter) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -ringR)
		makePart("PommelRing" .. i, Vector3.new(0.115, 0.055, 0.052), segCF, SHURIKEN_DARK, Enum.Material.Metal)
	end

	local zShoulder = -0.32
	local frontOutL, frontOutW = 1.06, 0.23
	local rearOutL, rearOutW = 0.34, 0.23
	local zFrontOut = zShoulder - frontOutL * 0.5
	local zRearOut = zShoulder + rearOutL * 0.5
	makeWedge("EdgeFL", Vector3.new(0.038, frontOutW, frontOutL), CFrame.new(-frontOutW * 0.5, 0, zFrontOut) * CFrame.Angles(0, 0, math.rad(90)), KUNAI_STEEL)
	makeWedge("EdgeFR", Vector3.new(0.038, frontOutW, frontOutL), CFrame.new(frontOutW * 0.5, 0, zFrontOut) * CFrame.Angles(0, 0, math.rad(-90)), KUNAI_STEEL)
	makeWedge("EdgeRL", Vector3.new(0.038, rearOutW, rearOutL), CFrame.new(-rearOutW * 0.5, 0, zRearOut) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.rad(-90)), KUNAI_STEEL)
	makeWedge("EdgeRR", Vector3.new(0.038, rearOutW, rearOutL), CFrame.new(rearOutW * 0.5, 0, zRearOut) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.rad(90)), KUNAI_STEEL)

	local frontInL, frontInW = 0.90, 0.135
	local rearInL, rearInW = 0.29, 0.135
	local zFrontIn = zShoulder - frontInL * 0.5
	local zRearIn = zShoulder + rearInL * 0.5
	makeWedge("SpineFL", Vector3.new(0.074, frontInW, frontInL), CFrame.new(-frontInW * 0.5, 0, zFrontIn) * CFrame.Angles(0, 0, math.rad(90)), KUNAI_IRON)
	makeWedge("SpineFR", Vector3.new(0.074, frontInW, frontInL), CFrame.new(frontInW * 0.5, 0, zFrontIn) * CFrame.Angles(0, 0, math.rad(-90)), KUNAI_IRON)
	makeWedge("SpineRL", Vector3.new(0.074, rearInW, rearInL), CFrame.new(-rearInW * 0.5, 0, zRearIn) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.rad(-90)), KUNAI_IRON)
	makeWedge("SpineRR", Vector3.new(0.074, rearInW, rearInL), CFrame.new(rearInW * 0.5, 0, zRearIn) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.rad(90)), KUNAI_IRON)

	local trailPivot = makePart("TrailPivot", Vector3.new(0.04, 0.04, 0.04), CFrame.new(0, 0, -0.34), KUNAI_IRON, Enum.Material.Metal)
	trailPivot.Transparency = 1
	local trail = AnimeVFX.AttachWeaponTrail(
		trailPivot,
		Vector3.new(-0.19, 0, 0),
		Vector3.new(0.19, 0, 0),
		trailHeadCol or WIND_TRAIL_HEAD,
		trailTailCol or WIND_TRAIL_TAIL,
		0.14
	)

	model.PrimaryPart = handle
	model.Parent = parent
	return model, handle, entries, trail
end

function AnimeVFX.CreateAnimeShurikenRig(
	parent: Instance,
	initialCF: CFrame,
	trailHeadCol: Color3?,
	trailTailCol: Color3?
): (Model, BasePart, { WeaponRigEntry }, Trail)
	local model = Instance.new("Model")
	model.Name = "AnimeShurikenModel"
	local entries: { WeaponRigEntry } = {}

	local function makePart(name: string, size: Vector3, localCF: CFrame, col: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = col
		p.Material = Enum.Material.Metal
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = initialCF * localCF
		p.Parent = model
		table.insert(entries, { Part = p, Offset = localCF })
		return p
	end

	local function makeWedge(name: string, size: Vector3, localCF: CFrame, col: Color3): WedgePart
		local w = Instance.new("WedgePart")
		w.Name = name
		w.Size = size
		w.Color = col
		w.Material = Enum.Material.Metal
		w.Anchored = true
		w.CanCollide = false
		w.CanQuery = false
		w.CanTouch = false
		w.Massless = true
		w.CastShadow = false
		w.CFrame = initialCF * localCF
		w.Parent = model
		table.insert(entries, { Part = w, Offset = localCF })
		return w
	end

	local core = makePart("ShurikenCore", Vector3.new(0.14, 0.04, 0.14), CFrame.identity, SHURIKEN_DARK)
	core.Transparency = 1

	local ringR = 0.18
	for k = 0, 7 do
		local segCF = CFrame.Angles(0, math.rad(k * 45), 0) * CFrame.new(0, 0, -ringR)
		makePart("CenterRing" .. k, Vector3.new(0.165, 0.068, 0.072), segCF, SHURIKEN_DARK)
	end

	for i = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(i * 90), 0)
		local outerW, outerL = 0.21, 0.56
		local outerZ = -0.20 - outerL * 0.5
		makeWedge("EdgeL" .. i, Vector3.new(0.036, outerW, outerL), rot * CFrame.new(-outerW * 0.5, 0, outerZ) * CFrame.Angles(0, 0, math.rad(90)), KUNAI_STEEL)
		makeWedge("EdgeR" .. i, Vector3.new(0.036, outerW, outerL), rot * CFrame.new(outerW * 0.5, 0, outerZ) * CFrame.Angles(0, 0, math.rad(-90)), KUNAI_STEEL)

		local innerW, innerL = 0.14, 0.43
		local innerZ = -0.19 - innerL * 0.5
		makeWedge("CoreL" .. i, Vector3.new(0.066, innerW, innerL), rot * CFrame.new(-innerW * 0.5, 0, innerZ) * CFrame.Angles(0, 0, math.rad(90)), KUNAI_IRON)
		makeWedge("CoreR" .. i, Vector3.new(0.066, innerW, innerL), rot * CFrame.new(innerW * 0.5, 0, innerZ) * CFrame.Angles(0, 0, math.rad(-90)), KUNAI_IRON)
	end

	local trail = AnimeVFX.AttachWeaponTrail(
		core,
		Vector3.new(-0.34, 0, 0),
		Vector3.new(0.34, 0, 0),
		trailHeadCol or WIND_TRAIL_HEAD,
		trailTailCol or WIND_TRAIL_TAIL,
		0.14
	)

	model.PrimaryPart = core
	model.Parent = parent
	return model, core, entries, trail
end

-- Fagulha metálica estilo anime (clarão cruzado branco + faíscas rápidas douradas e anel nítido de impacto de aço)
function AnimeVFX.SpawnMetalClash(pos: Vector3)
	startScheduler()
	local flashWhite = Color3.fromRGB(255, 252, 238)
	local sparkAmber = Color3.fromRGB(255, 195, 78)
	local steelBlue = Color3.fromRGB(220, 235, 255)
	local randRot = CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28)

	AnimeVFX.SpawnShockwaveRing(CFrame.new(pos) * randRot, 0.35, 3.9, 0.48, steelBlue, 0.16)
	AnimeVFX.SpawnSparkShards(pos, 14, flashWhite, sparkAmber, 44, 0.36, 0.12)

	for idx = 1, 2 do
		if #activeTasks >= MAX_ACTIVE_EFFECTS then
			break
		end
		local barRot = CFrame.new(pos) * randRot * CFrame.Angles(0, 0, math.rad(if idx == 1 then 32 else -58))
		local p = acquirePart("Block", Vector3.new(0.24, 0.14, 0.24), flashWhite, Enum.Material.Neon, 0.04)
		p.CFrame = barRot
		table.insert(activeTasks, {
			Start = os.clock(),
			Duration = 0.14,
			Update = function(_elapsed: number, t: number)
				local grow = math.sin(math.min(t * 1.4, 1) * math.pi * 0.5)
				p.Size = Vector3.new(0.28 - 0.18 * t, 0.16 * (1 - t * 0.7), 0.5 + grow * 3.8)
				p.Color = if t < 0.45 then flashWhite else sparkAmber
				p.Transparency = 0.04 + t * 0.96
			end,
			Cleanup = function()
				releasePart("Block", p)
			end,
		})
	end
end

return AnimeVFX
