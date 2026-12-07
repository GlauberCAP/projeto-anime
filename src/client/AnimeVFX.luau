--!strict

-- Motor de VFX híbrido estilo Battlegrounds / Anime:
--   • Combate básico usa templates de ReplicatedStorage.VFXTemplates via AnimeVFX.EmitTemplate (com fallback em ParticleEmitter + Beam curvo fino).
--   • Habilidades complexas seguem utilizando Pool de Objetos + Scheduler único em RenderStepped.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
	local arenaMapId = Workspace:GetAttribute("ArenaMapId")
	local isVillageArena = (not isTrainingGrounds) and (arenaMapId == nil or arenaMapId == "Village")

	pcall(function()
		(Lighting :: any).Technology = Enum.Technology.Future
	end)

	pcall(function()
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.25
		if isTrainingGrounds then
			-- Pôr de tarde dourado cinematográfico no Campo de Treinamento
			Lighting.Brightness = 2.75
			Lighting.ClockTime = 15.5
			Lighting.Ambient = Color3.fromRGB(80, 94, 92)
			Lighting.OutdoorAmbient = Color3.fromRGB(118, 136, 138)
			Lighting.ColorShift_Top = Color3.fromRGB(255, 240, 212)
			Lighting.ColorShift_Bottom = Color3.fromRGB(72, 92, 98)
			Lighting.EnvironmentDiffuseScale = 0.72
			Lighting.EnvironmentSpecularScale = 0.52
		elseif isVillageArena then
			-- Tarde cinematográfica em fim de tarde (ClockTime = 16.0) no mapa "Village"
			Lighting.ShadowSoftness = 0.28
			Lighting.Brightness = 2.72
			Lighting.ClockTime = 16.0
			Lighting.Ambient = Color3.fromRGB(88, 92, 102)
			Lighting.OutdoorAmbient = Color3.fromRGB(130, 134, 146)
			Lighting.ColorShift_Top = Color3.fromRGB(255, 234, 198)
			Lighting.ColorShift_Bottom = Color3.fromRGB(76, 84, 106)
			Lighting.EnvironmentDiffuseScale = 0.72
			Lighting.EnvironmentSpecularScale = 0.48
		else
			-- Fim de tarde dramático padrão para futuros cenários escuros da Arena Pública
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
	elseif isVillageArena then
		atmo.Density = 0.26
		atmo.Offset = 0.14
		atmo.Color = Color3.fromRGB(220, 224, 240)
		atmo.Decay = Color3.fromRGB(150, 154, 178)
		atmo.Glare = 0.22
		atmo.Haze = 1.6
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
	rays.Intensity = if isTrainingGrounds then 0.12 elseif isVillageArena then 0.10 else 0.08
	rays.Spread = if isVillageArena then 0.62 else 0.65

	local bloom = Lighting:FindFirstChild("AnimeBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "AnimeBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = if isTrainingGrounds then 0.35 elseif isVillageArena then 0.25 else 0.44
	bloom.Size = 18
	bloom.Threshold = if isTrainingGrounds then 1.15 elseif isVillageArena then 1.4 else 1.05
	bloomEffect = bloom

	local cc = Lighting:FindFirstChild("AnimeColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "AnimeColorCorrection"
		cc.Parent = Lighting
	end
	cc.Brightness = 0.02
	cc.Contrast = if isTrainingGrounds then 0.08 elseif isVillageArena then 0.08 else 0.16
	cc.Saturation = if isTrainingGrounds then 0.15 elseif isVillageArena then 0.12 else 0.20
	cc.TintColor = if isVillageArena then Color3.fromRGB(255, 250, 244) else Color3.fromRGB(255, 255, 255)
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

	local halfW = math.min(1.1, width or 0.68) * 0.5
	local att0 = Instance.new("Attachment")
	att0.Position = Vector3.new(0, halfW, 0)
	att0.Parent = limb

	local att1 = Instance.new("Attachment")
	att1.Position = Vector3.new(0, -halfW, 0)
	att1.Parent = limb

	local trail = Instance.new("Trail")
	trail.Attachment0 = att0
	trail.Attachment1 = att1
	trail.Lifetime = 0.12
	trail.MinLength = 0.05
	trail.FaceCamera = false
	trail.LightEmission = 1
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, colorCore),
		ColorSequenceKeypoint.new(0.45, colorEdge),
		ColorSequenceKeypoint.new(1, colorEdge),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.5, 0.4),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.10),
		NumberSequenceKeypoint.new(0.6, 0.50),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Parent = limb

	task.delay(duration, function()
		if trail.Parent then
			trail.Enabled = false
		end
		Debris:AddItem(trail, 0.16)
		Debris:AddItem(att0, 0.16)
		Debris:AddItem(att1, 0.16)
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

local ANIME_BLACK_INK = Color3.fromRGB(10, 10, 14)

local function createVfxFolderObj(name: string, life: number): Folder
	local holder = Instance.new("Folder")
	holder.Name = name
	holder.Parent = makeVFXFolder()
	Debris:AddItem(holder, life)
	return holder
end

local function makeExpoPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function makeExpoWedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number
): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Size = size
	w.Color = color
	w.Material = material
	w.Transparency = transparency
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.CFrame = cf
	w.Parent = parent
	return w
end

local function tweenExpo(inst: Instance, duration: number, props: { [string]: any })
	TweenService:Create(inst, TweenInfo.new(duration, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), props):Play()
end

-- Fagulhas, feixe em X de contraste e anel vertical ao colidir dois golpes M1 (M1 Clash Chain)
function AnimeVFX.SpawnClashSparks(pos: Vector3, accentColor: Color3?, scale: number?)
	startScheduler()
	local s = math.max(0.65, scale or 1.0)
	local edge = accentColor or Color3.fromRGB(255, 215, 110)
	local core = Color3.fromRGB(255, 252, 240)
	local cam = Workspace.CurrentCamera
	local basisCF = if cam then CFrame.lookAt(pos, cam.CFrame.Position) else CFrame.new(pos)

	-- Anel de choque vertical (estilo CriticalImpact) + anel inclinado
	AnimeVFX.SpawnShockwaveRing(basisCF * CFrame.Angles(math.rad(90), 0, 0), 0.75 * s, 6.2 * s, 0.74 * s, edge, 0.24)
	AnimeVFX.SpawnShockwaveRing(basisCF * CFrame.Angles(math.rad(68), math.rad(28), 0), 0.62 * s, 5.2 * s, 0.54 * s, core, 0.20)

	-- Feixe cruzado em X brilhante (branco neon + contorno preto nanquim)
	local holder = createVfxFolderObj("AnimeClashCross", 0.30)
	local flash = makeExpoPart(holder, "ClashFlash", Vector3.new(1.0 * s, 1.0 * s, 1.0 * s), CFrame.new(pos), core, Enum.Material.Neon, 0.05, Enum.PartType.Ball)
	tweenExpo(flash, 0.14, { Size = Vector3.new(4.2 * s, 4.2 * s, 4.2 * s), Transparency = 1 })
	for _, angDeg in { 42, -42 } do
		local bladeCF = basisCF * CFrame.Angles(0, 0, math.rad(angDeg))
		local inkBlade = makeExpoPart(holder, "ClashXInk", Vector3.new(0.42 * s, 2.4 * s, 0.26 * s), bladeCF * CFrame.new(0, 0, 0.06), ANIME_BLACK_INK, Enum.Material.SmoothPlastic, 0.12)
		local coreBlade = makeExpoPart(holder, "ClashXCore", Vector3.new(0.24 * s, 2.2 * s, 0.20 * s), bladeCF, core, Enum.Material.Neon, 0.04)
		tweenExpo(inkBlade, 0.22, { Size = Vector3.new(0.08, 8.2 * s, 0.10), Transparency = 1 })
		tweenExpo(coreBlade, 0.20, { Size = Vector3.new(0.05, 7.6 * s, 0.07), Transparency = 1 })
	end

	-- 10-14 faíscas 3D voando em 360° + poeira nos pés
	AnimeVFX.SpawnSparkShards(pos, 12, core, edge, 34 * s, 0.78 * s, -0.12)
	AnimeVFX.SpawnDustBurst(pos - Vector3.new(0, 1.8, 0), Color3.fromRGB(220, 224, 232), math.round(6 * math.min(s, 1.5)))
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

local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLES_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local function scaleEmitCount(count: number): number
	if performanceMode then
		return math.max(1, math.round(count * 0.6))
	end
	return count
end

local function makeSlashAttachment(parent: BasePart, localPos: Vector3, tangentDir: Vector3, planeNormal: Vector3): Attachment
	local att = Instance.new("Attachment")
	local t = if tangentDir.Magnitude > 1e-4 then tangentDir.Unit else Vector3.xAxis
	local n = if planeNormal.Magnitude > 1e-4 then planeNormal.Unit else Vector3.yAxis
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

local function fadeBeamSequence(transSeq: NumberSequence, alpha: number): NumberSequence
	local kps = table.create(#transSeq.Keypoints)
	for _, kp in transSeq.Keypoints do
		table.insert(kps, NumberSequenceKeypoint.new(kp.Time, kp.Value + (1 - kp.Value) * alpha))
	end
	return NumberSequence.new(kps)
end

local function spawnCurvedArcBeam(
	host: BasePart,
	name: string,
	radius: number,
	arcDegrees: number,
	widthPeak: number,
	widthTip: number,
	colorStart: Color3,
	colorEnd: Color3,
	lightEmission: number,
	brightness: number,
	transSeq: NumberSequence,
	zOffset: number,
	duration: number
)
	startScheduler()
	local halfRad = math.rad(arcDegrees * 0.5)
	local attLeft = makeSlashAttachment(
		host,
		Vector3.new(math.sin(-halfRad) * radius, 0, -math.cos(-halfRad) * radius),
		Vector3.new(math.cos(-halfRad), 0, math.sin(-halfRad)),
		Vector3.yAxis
	)
	local attMid = makeSlashAttachment(
		host,
		Vector3.new(0, 0, -radius),
		Vector3.new(1, 0, 0),
		Vector3.yAxis
	)
	local attRight = makeSlashAttachment(
		host,
		Vector3.new(math.sin(halfRad) * radius, 0, -math.cos(halfRad) * radius),
		Vector3.new(math.cos(halfRad), 0, math.sin(halfRad)),
		Vector3.yAxis
	)

	local segCurve = radius * math.tan(halfRad * 0.5) * 0.66
	local colSeq = ColorSequence.new(colorStart, colorEnd)

	local function buildHalf(tag: string, a0: Attachment, a1: Attachment, w0: number, w1: number)
		local b = Instance.new("Beam")
		b.Name = name .. "_" .. tag
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Color = colSeq
		b.Transparency = transSeq
		b.LightEmission = lightEmission
		b.LightInfluence = if lightEmission > 0 then 0 else 1
		b.Brightness = brightness
		b.Segments = if performanceMode then 10 else 16
		b.FaceCamera = false
		b.ZOffset = zOffset
		b.CurveSize0 = segCurve
		b.CurveSize1 = segCurve
		b.Width0 = math.max(0.05, w0 * 0.45)
		b.Width1 = math.max(0.05, w1 * 0.45)
		b.Parent = host

		local dur = math.max(0.08, duration)
		local expandEnd = 0.22
		table.insert(activeTasks, {
			Start = os.clock(),
			Duration = dur,
			Update = function(_elapsed: number, p: number)
				if not b.Parent then
					return false
				end
				if p <= expandEnd then
					local q = p / expandEnd
					local ease = 1 - ((1 - q) ^ 4)
					b.Width0 = w0 * (0.45 + 0.55 * ease)
					b.Width1 = w1 * (0.45 + 0.55 * ease)
					b.Transparency = transSeq
				else
					local q = (p - expandEnd) / (1 - expandEnd)
					local fade = 1 - ((1 - q) ^ 3)
					b.Width0 = math.max(0.01, w0 * (1 - 0.92 * fade))
					b.Width1 = math.max(0.01, w1 * (1 - 0.92 * fade))
					b.Transparency = fadeBeamSequence(transSeq, fade)
				end
				return true
			end,
			Cleanup = function()
				if b.Parent then
					b.Enabled = false
				end
			end,
		})
	end

	buildHalf("L", attLeft, attMid, widthTip, widthPeak)
	buildHalf("R", attMid, attRight, widthPeak, widthTip)
end

local function makeVfxAnchor(name: string, cf: CFrame, life: number): Part
	local p = makeExpoPart(makeVFXFolder(), name, Vector3.new(0.2, 0.2, 0.2), cf, ANIME_BLACK_INK, Enum.Material.SmoothPlastic, 1)
	Debris:AddItem(p, life)
	return p
end

local function spawnThinShockRing(
	centerCF: CFrame,
	startR: number,
	endR: number,
	startWidth: number,
	colStart: Color3,
	colEnd: Color3,
	lightEmission: number,
	brightness: number,
	zOffset: number,
	duration: number,
	startTrans: number?
)
	startScheduler()
	local dur = math.max(0.08, duration)
	local host = makeVfxAnchor("ThinShockRing", centerCF, dur + 0.14)
	local aTop = makeSlashAttachment(host, Vector3.new(0, startR, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, -1))
	local aBot = makeSlashAttachment(host, Vector3.new(0, -startR, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1))
	local baseTrans = startTrans or 0.10
	local colSeq = ColorSequence.new(colStart, colEnd)

	local beams: { Beam } = {}
	for idx, pair in { { aTop, aBot }, { aBot, aTop } } do
		local b = Instance.new("Beam")
		b.Name = "ShockRing_" .. tostring(idx)
		b.Attachment0 = pair[1]
		b.Attachment1 = pair[2]
		b.Color = colSeq
		b.Transparency = NumberSequence.new(baseTrans)
		b.LightEmission = lightEmission
		b.LightInfluence = if lightEmission > 0 then 0 else 1
		b.Brightness = brightness
		b.ZOffset = zOffset
		b.Width0 = startWidth
		b.Width1 = startWidth
		b.CurveSize0 = startR * 1.32
		b.CurveSize1 = startR * 1.32
		b.Segments = if performanceMode then 10 else 16
		b.FaceCamera = false
		b.Parent = host
		table.insert(beams, b)
	end

	table.insert(activeTasks, {
		Start = os.clock(),
		Duration = dur,
		Update = function(_elapsed: number, p: number)
			if not host.Parent then
				return false
			end
			local ease = 1 - ((1 - p) ^ 4)
			local r = startR + (endR - startR) * ease
			aTop.Position = Vector3.new(0, r, 0)
			aBot.Position = Vector3.new(0, -r, 0)
			local trans = baseTrans + (1 - baseTrans) * ease
			local w = math.max(0.02, startWidth * (1 - 0.80 * ease))
			for _, b in beams do
				if b.Parent then
					b.CurveSize0 = r * 1.32
					b.CurveSize1 = r * 1.32
					b.Width0 = w
					b.Width1 = w
					b.Transparency = NumberSequence.new(trans)
				end
			end
			return true
		end,
		Cleanup = function()
			for _, b in beams do
				if b.Parent then
					b.Enabled = false
				end
			end
		end,
	})
end

function AnimeVFX.SpawnThinSlashArc(
	cf: CFrame,
	radius: number,
	arcDegrees: number,
	widthPeak: number,
	coreColor: Color3,
	edgeColor: Color3,
	duration: number,
	spinDegrees: number?
)
	local host = makeVfxAnchor("ThinSlashArc", cf, duration + 0.14)
	local brightTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.18, 0.05),
		NumberSequenceKeypoint.new(0.82, 0.05),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	local inkTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.20, 0.20),
		NumberSequenceKeypoint.new(0.80, 0.20),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	spawnCurvedArcBeam(host, "ThinArcNeon", radius, arcDegrees, widthPeak, 0.05, coreColor, edgeColor, 1, 4, brightTrans, 0.25, duration)
	spawnCurvedArcBeam(host, "ThinArcInk", radius * 0.91, arcDegrees - 6, widthPeak * 1.35, 0.05, ANIME_BLACK_INK, ANIME_BLACK_INK, 0, 1, inkTrans, -0.25, duration + 0.03)
	if spinDegrees and math.abs(spinDegrees) > 1 then
		TweenService:Create(host, TweenInfo.new(duration, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			CFrame = cf * CFrame.Angles(0, math.rad(spinDegrees), 0),
		}):Play()
	end
end

local function scaleNumberSeq(seq: NumberSequence, mult: number): NumberSequence
	if math.abs(mult - 1) < 0.01 then
		return seq
	end
	local kps = table.create(#seq.Keypoints)
	for _, kp in seq.Keypoints do
		table.insert(kps, NumberSequenceKeypoint.new(kp.Time, kp.Value * mult, kp.Envelope * mult))
	end
	return NumberSequence.new(kps)
end

local function shouldKeepDarkInk(inst: Instance, colSeq: ColorSequence): boolean
	if inst:GetAttribute("KeepBlack") == true then
		return true
	end
	local maxV = 0
	for _, kp in colSeq.Keypoints do
		local _, _, v = kp.Value:ToHSV()
		if v > maxV then
			maxV = v
		end
	end
	return maxV < 0.15
end

local function fadeBeamOutViaScheduler(beam: Beam, duration: number)
	local baseTrans = beam.Transparency
	local baseW0 = beam.Width0
	local baseW1 = beam.Width1
	table.insert(activeTasks, {
		Start = os.clock(),
		Duration = math.max(0.08, duration),
		Update = function(_elapsed: number, p: number)
			if not beam.Parent then
				return false
			end
			local ease = 1 - ((1 - p) ^ 3)
			beam.Width0 = math.max(0.005, baseW0 * (1 - 0.85 * ease))
			beam.Width1 = math.max(0.005, baseW1 * (1 - 0.85 * ease))
			local faded = table.create(#baseTrans.Keypoints)
			for _, kp in baseTrans.Keypoints do
				table.insert(faded, NumberSequenceKeypoint.new(kp.Time, kp.Value + (1 - kp.Value) * ease))
			end
			beam.Transparency = NumberSequence.new(faded)
			return true
		end,
		Cleanup = function()
			if beam.Parent then
				beam.Enabled = false
			end
		end,
	})
end

local function makeVfxAnchor(name: string, cf: CFrame, life: number): Part
	local p = makeExpoPart(makeVFXFolder(), name, Vector3.new(0.2, 0.2, 0.2), cf, ANIME_BLACK_INK, Enum.Material.SmoothPlastic, 1)
	Debris:AddItem(p, life)
	return p
end

local function emitFallbackSlash(cf: CFrame, primaryCol: Color3, secondaryCol: Color3, s: number, isHeavy: boolean)
	startScheduler()
	local spinDir = if math.random() > 0.5 then 1 else -1
	local radius = (if isHeavy then 6.8 else 4.5) * s
	local arcDeg = if isHeavy then 216 else 172
	local dur = if isHeavy then 0.22 else 0.16
	local inkDur = if isHeavy then 0.24 else 0.20
	local startSweep = cf * CFrame.new(0, 0, radius * 0.58) * CFrame.Angles(0, math.rad(-26 * spinDir), 0)
	local endSweep = cf * CFrame.new(0, 0, radius * 0.58) * CFrame.Angles(0, math.rad(28 * spinDir), 0)

	local host = makeVfxAnchor(if isHeavy then "FallbackBetterSlash" else "FallbackRegularSlash", startSweep, inkDur + 0.24)

	local brightTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.18, 0.05),
		NumberSequenceKeypoint.new(0.82, 0.05),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	local inkTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.20, 0.20),
		NumberSequenceKeypoint.new(0.80, 0.20),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})

	if isHeavy then
		-- 3 Beams curvos sobrepostos (núcleo branco Brightness = 5 + cor do personagem + faixa preta mais larga)
		spawnCurvedArcBeam(host, "SlashCore", radius, arcDeg, 0.58 * s, 0.05, Color3.new(1, 1, 1), Color3.new(1, 1, 1), 1, 5, brightTrans, 0.30, dur)
		spawnCurvedArcBeam(host, "SlashNeon", radius * 0.98, arcDeg, 1.15 * s, 0.05, Color3.new(1, 1, 1), primaryCol, 1, 4, brightTrans, 0.25, dur)
		spawnCurvedArcBeam(host, "SlashInk", radius * 0.89, arcDeg - 6, 1.65 * s, 0.05, ANIME_BLACK_INK, ANIME_BLACK_INK, 0, 1, inkTrans, -0.25, inkDur)
		-- 1 anel fino de choque expandindo rápido em 0.22s
		spawnThinShockRing(cf, 1.4 * s, radius, 0.34 * s, Color3.new(1, 1, 1), secondaryCol, 1, 4, 0.25, 0.22, 0.12)
		spawnThinShockRing(cf * CFrame.new(0, 0, 0.06), 1.5 * s, radius * 1.04, 0.44 * s, ANIME_BLACK_INK, ANIME_BLACK_INK, 0, 1, -0.25, 0.22, 0.24)
	else
		-- Beam 1 (brilho) + Beam 2 (tinta preta)
		spawnCurvedArcBeam(host, "SlashBright", radius, arcDeg, 0.68 * s, 0.05, Color3.new(1, 1, 1), primaryCol, 1, 4, brightTrans, 0.25, dur)
		spawnCurvedArcBeam(host, "SlashInk", radius * 0.90, arcDeg - 6, 0.98 * s, 0.05, ANIME_BLACK_INK, ANIME_BLACK_INK, 0, 1, inkTrans, -0.25, inkDur)
	end

	TweenService:Create(host, TweenInfo.new(dur, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
		CFrame = endSweep,
	}):Play()

	-- Partículas rápidas de faísca com textura padrão nativa do ParticleEmitter
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "SlashSparks"
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Color = ColorSequence.new(Color3.new(1, 1, 1), secondaryCol)
	sparks.LightEmission = 1
	sparks.Brightness = 4
	sparks.ZOffset = 0.25
	sparks.Squash = NumberSequence.new(1.8)
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.28 * s),
		NumberSequenceKeypoint.new(1.0, 0.04 * s),
	})
	sparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.05),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	sparks.Speed = NumberRange.new((if isHeavy then 30 else 26) * s, (if isHeavy then 46 else 42) * s)
	sparks.Drag = 7
	sparks.Lifetime = NumberRange.new(0.18, if isHeavy then 0.24 else 0.18)
	sparks.SpreadAngle = Vector2.new(62, 24)
	sparks.EmissionDirection = Enum.NormalId.Front
	sparks.Enabled = false
	sparks.Parent = host
	sparks:Emit(scaleEmitCount(if isHeavy then 14 else 8))
end

local function emitFallbackPunchWind(cf: CFrame, primaryCol: Color3, secondaryCol: Color3, s: number)
	startScheduler()
	local isHeavy = s >= 1.20
	local dur = 0.14
	local radius = if isHeavy then 4.4 else 2.8
	local arcCF = cf * CFrame.new(0, 0, radius * 0.45)
	local host = makeVfxAnchor("FallbackPunchWind", arcCF, dur + 0.18)

	local windTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.22, 0.25),
		NumberSequenceKeypoint.new(0.78, 0.25),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	local inkTrans = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.0),
		NumberSequenceKeypoint.new(0.25, 0.42),
		NumberSequenceKeypoint.new(0.75, 0.42),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	local windWhite = Color3.fromRGB(235, 245, 255)
	spawnCurvedArcBeam(host, "WindArc", radius, 146, if isHeavy then 0.56 else 0.40, 0.05, windWhite, primaryCol, 1, 4, windTrans, 0.25, dur)
	spawnCurvedArcBeam(host, "WindInk", radius * 0.90, 138, if isHeavy then 0.72 else 0.52, 0.05, ANIME_BLACK_INK, ANIME_BLACK_INK, 0, 1, inkTrans, -0.25, dur + 0.03)

	TweenService:Create(host, TweenInfo.new(dur, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
		CFrame = arcCF * CFrame.new(0, 0, -0.65 * s),
	}):Play()

	-- 5 partículas finas de risco de vento (VelocityParallel, Squash = 2.0, Speed = 20..34, Drag = 8, Lifetime = 0.14)
	local streaks = Instance.new("ParticleEmitter")
	streaks.Name = "WindStreaks"
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Color = ColorSequence.new(windWhite, secondaryCol)
	streaks.LightEmission = 1
	streaks.Brightness = 4
	streaks.ZOffset = 0.25
	streaks.Squash = NumberSequence.new(2.0)
	streaks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.16 * s),
		NumberSequenceKeypoint.new(1.0, 0.02 * s),
	})
	streaks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.12),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	streaks.Speed = NumberRange.new(20 * s, 34 * s)
	streaks.Drag = 8
	streaks.Lifetime = NumberRange.new(0.14, 0.14)
	streaks.SpreadAngle = Vector2.new(26, 20)
	streaks.EmissionDirection = Enum.NormalId.Front
	streaks.Enabled = false
	streaks.Parent = host
	streaks:Emit(scaleEmitCount(5))
end

local function emitFallbackPunch(cf: CFrame, primaryCol: Color3, secondaryCol: Color3, s: number)
	local isHeavy = s >= 1.25
	local m = if isHeavy then 1.5 else s
	local host = makeVfxAnchor("FallbackPunch", cf, 0.45)

	-- 1) Flash central brilhante (LightEmission = 1, Brightness = 5, Lifetime = 0.08, Size = 0.6 -> 3.6, Emit(1))
	local flash = Instance.new("ParticleEmitter")
	flash.Name = "CenterFlash"
	flash.Color = ColorSequence.new(Color3.new(1, 1, 1), primaryCol)
	flash.LightEmission = 1
	flash.Brightness = 5
	flash.ZOffset = 0.25
	flash.Lifetime = NumberRange.new(0.08, 0.08)
	flash.Speed = NumberRange.new(0, 0)
	flash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.6 * m),
		NumberSequenceKeypoint.new(1.0, 3.6 * m),
	})
	flash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.02),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	flash.Enabled = false
	flash.Parent = host
	flash:Emit(1)

	-- Brilho sutil de estrela no ponto do soco
	local starGlint = Instance.new("ParticleEmitter")
	starGlint.Name = "PunchSparkle"
	starGlint.Texture = SPARKLES_TEXTURE
	starGlint.Color = ColorSequence.new(Color3.new(1, 1, 1), secondaryCol)
	starGlint.LightEmission = 1
	starGlint.Brightness = 4
	starGlint.ZOffset = 0.25
	starGlint.Lifetime = NumberRange.new(0.10, 0.10)
	starGlint.Speed = NumberRange.new(0, 0)
	starGlint.RotSpeed = NumberRange.new(-180, 180)
	starGlint.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.9 * m),
		NumberSequenceKeypoint.new(1.0, 2.8 * m),
	})
	starGlint.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.15),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	starGlint.Enabled = false
	starGlint.Parent = host
	starGlint:Emit(1)

	-- 2) Linhas radiais de impacto anime em 360° (2 ParticleEmitters: Tinta Preta ZOffset=-0.25 + Neon ZOffset=0.25)
	local inkRays = Instance.new("ParticleEmitter")
	inkRays.Name = "PunchInkRays"
	inkRays.Orientation = Enum.ParticleOrientation.VelocityParallel
	inkRays.Color = ColorSequence.new(ANIME_BLACK_INK)
	inkRays.LightEmission = 0
	inkRays.ZOffset = -0.25
	inkRays.Squash = NumberSequence.new(2.2)
	inkRays.Drag = 9
	inkRays.Lifetime = NumberRange.new(0.15, 0.15)
	inkRays.Speed = NumberRange.new(22 * m, 38 * m)
	inkRays.SpreadAngle = Vector2.new(180, 180)
	inkRays.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.28 * m),
		NumberSequenceKeypoint.new(1.0, 0.04 * m),
	})
	inkRays.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.05),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	inkRays.Enabled = false
	inkRays.Parent = host
	inkRays:Emit(scaleEmitCount(if isHeavy then 12 else 6))

	local neonRays = Instance.new("ParticleEmitter")
	neonRays.Name = "PunchNeonRays"
	neonRays.Orientation = Enum.ParticleOrientation.VelocityParallel
	neonRays.Color = ColorSequence.new(Color3.new(1, 1, 1), primaryCol)
	neonRays.LightEmission = 1
	neonRays.Brightness = 4
	neonRays.ZOffset = 0.25
	neonRays.Squash = NumberSequence.new(2.2)
	neonRays.Drag = 9
	neonRays.Lifetime = NumberRange.new(0.15, 0.15)
	neonRays.Speed = NumberRange.new(22 * m, 38 * m)
	neonRays.SpreadAngle = Vector2.new(180, 180)
	neonRays.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.22 * m),
		NumberSequenceKeypoint.new(1.0, 0.03 * m),
	})
	neonRays.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.04),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	neonRays.Enabled = false
	neonRays.Parent = host
	neonRays:Emit(scaleEmitCount(if isHeavy then 12 else 6))

	-- 3) 1 anel fino de pressão perpendicular à direção do soco expandindo rápido em 0.18s
	spawnThinShockRing(cf, 0.7 * m, 3.8 * m, 0.26 * m, Color3.new(1, 1, 1), primaryCol, 1, 4, 0.25, 0.18, 0.10)
	spawnThinShockRing(cf * CFrame.new(0, 0, 0.05), 0.75 * m, 4.0 * m, 0.34 * m, ANIME_BLACK_INK, ANIME_BLACK_INK, 0, 1, -0.25, 0.18, 0.22)

	-- No 5º M1 (isHeavy): segundo anel concêntrico + leve puff de fumaça (smoke_main.dds, Emit(4))
	if isHeavy then
		spawnThinShockRing(cf * CFrame.new(0, 0, -0.2), 1.1 * m, 5.2 * m, 0.30 * m, secondaryCol, Color3.new(1, 1, 1), 1, 4, 0.25, 0.18, 0.16)
		local puff = Instance.new("ParticleEmitter")
		puff.Name = "HeavyPunchSmoke"
		puff.Texture = SMOKE_TEXTURE
		puff.Color = ColorSequence.new(ANIME_BLACK_INK, Color3.fromRGB(168, 172, 184))
		puff.LightEmission = 0
		puff.ZOffset = -0.25
		puff.Drag = 6
		puff.Lifetime = NumberRange.new(0.24, 0.34)
		puff.Speed = NumberRange.new(8 * m, 15 * m)
		puff.SpreadAngle = Vector2.new(140, 140)
		puff.RotSpeed = NumberRange.new(-140, 140)
		puff.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1.1 * m),
			NumberSequenceKeypoint.new(1.0, 2.7 * m),
		})
		puff.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.26),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		puff.Enabled = false
		puff.Parent = host
		puff:Emit(scaleEmitCount(4))
	end
end

local function emitFallbackGroundImpact(
	cf: CFrame,
	primaryCol: Color3,
	secondaryCol: Color3,
	s: number,
	surfOpts: { SurfaceColor: Color3?, SurfaceMaterial: Enum.Material? }?
)
	startScheduler()
	local n = if cf.UpVector.Magnitude > 0.05 then cf.UpVector.Unit else Vector3.new(0, 1, 0)
	local _, tangU, tangV = makeSurfaceBasis(n)
	local surfCol = (surfOpts and surfOpts.SurfaceColor) or secondaryCol or Color3.fromRGB(132, 136, 144)
	local surfMat = (surfOpts and surfOpts.SurfaceMaterial) or Enum.Material.Concrete
	local pos = cf.Position
	local alignedCF = CFrame.lookAt(pos + n * 0.08, pos + n * 0.08 + tangU, n)
	local ringSurfaceCF = CFrame.lookAt(pos + n * 0.12, pos + n * 1.12, tangU)
	local host = makeVfxAnchor("FallbackGroundImpact", alignedCF, 4.75)

	-- 1) Flash central + 2 anéis finos de onda de choque expandindo rente à parede/chão em 0.24s (Expo)
	local flash = Instance.new("ParticleEmitter")
	flash.Name = "SurfaceFlash"
	flash.Color = ColorSequence.new(Color3.new(1, 1, 1), primaryCol)
	flash.LightEmission = 1
	flash.Brightness = 4
	flash.ZOffset = 0.25
	flash.Lifetime = NumberRange.new(0.10, 0.10)
	flash.Speed = NumberRange.new(0, 0)
	flash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.2 * s),
		NumberSequenceKeypoint.new(1.0, 4.8 * s),
	})
	flash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.08),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	flash.Enabled = false
	flash.Parent = host
	flash:Emit(1)

	spawnThinShockRing(ringSurfaceCF, 0.9 * s, 6.2 * s, 0.42 * s, Color3.new(1, 1, 1), primaryCol, 1, 4, 0.25, 0.24, 0.08)
	spawnThinShockRing(ringSurfaceCF * CFrame.new(0, 0, -0.06), 1.05 * s, 6.8 * s, 0.55 * s, ANIME_BLACK_INK, ANIME_BLACK_INK, 0, 1, -0.25, 0.24, 0.20)

	-- 2) Nuvem radial de poeira saindo em cone na direção da normal (smoke_main.dds, Emit(12))
	local dust = Instance.new("ParticleEmitter")
	dust.Name = "SurfaceDustCloud"
	dust.Texture = SMOKE_TEXTURE
	dust.LightEmission = 0
	dust.ZOffset = -0.25
	dust.Color = ColorSequence.new(surfCol:Lerp(Color3.fromRGB(205, 208, 214), 0.48), surfCol)
	dust.Drag = 5.5
	dust.Lifetime = NumberRange.new(0.45, 0.65)
	dust.Speed = NumberRange.new(14 * s, 26 * s)
	dust.EmissionDirection = Enum.NormalId.Top
	dust.SpreadAngle = Vector2.new(68, 68)
	dust.RotSpeed = NumberRange.new(-140, 140)
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.4 * s),
		NumberSequenceKeypoint.new(1.0, 4.2 * s),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.22),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	dust.Enabled = false
	dust.Parent = host
	dust:Emit(scaleEmitCount(12))

	-- 3) 12 riscos radiais de impacto (VelocityParallel, preto + branco neon)
	local inkSparks = Instance.new("ParticleEmitter")
	inkSparks.Name = "SurfaceInkSparks"
	inkSparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	inkSparks.EmissionDirection = Enum.NormalId.Top
	inkSparks.SpreadAngle = Vector2.new(74, 74)
	inkSparks.LightEmission = 0
	inkSparks.ZOffset = -0.25
	inkSparks.Squash = NumberSequence.new(2.1)
	inkSparks.Drag = 6
	inkSparks.Lifetime = NumberRange.new(0.18, 0.26)
	inkSparks.Speed = NumberRange.new(22 * s, 36 * s)
	inkSparks.Color = ColorSequence.new(ANIME_BLACK_INK)
	inkSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.28 * s),
		NumberSequenceKeypoint.new(1.0, 0.04 * s),
	})
	inkSparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.08),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	inkSparks.Enabled = false
	inkSparks.Parent = host
	inkSparks:Emit(scaleEmitCount(6))

	local neonSparks = Instance.new("ParticleEmitter")
	neonSparks.Name = "SurfaceNeonSparks"
	neonSparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	neonSparks.EmissionDirection = Enum.NormalId.Top
	neonSparks.SpreadAngle = Vector2.new(74, 74)
	neonSparks.LightEmission = 1
	neonSparks.Brightness = 4
	neonSparks.ZOffset = 0.25
	neonSparks.Squash = NumberSequence.new(2.1)
	neonSparks.Drag = 6
	neonSparks.Lifetime = NumberRange.new(0.18, 0.26)
	neonSparks.Speed = NumberRange.new(22 * s, 36 * s)
	neonSparks.Color = ColorSequence.new(Color3.new(1, 1, 1), primaryCol)
	neonSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.24 * s),
		NumberSequenceKeypoint.new(1.0, 0.03 * s),
	})
	neonSparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.05),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	neonSparks.Enabled = false
	neonSparks.Parent = host
	neonSparks:Emit(scaleEmitCount(6))

	-- 4) 6 a 8 linhas finas e escuras de rachadura rentes à superfície com fade-out após 4s
	local crackCount = if performanceMode then 6 else 8
	local crackLines: { Part } = {}
	for i = 1, crackCount do
		local ang = ((i - 1) / crackCount) * math.pi * 2 + (math.random() - 0.5) * 0.35
		local tanDir = (tangU * math.cos(ang) + tangV * math.sin(ang)).Unit
		local cLen = (2.6 + math.random() * 2.2) * s
		local cPos = pos + n * 0.035 + tanDir * (cLen * 0.52 + 0.35 * s)
		local cCF = CFrame.lookAt(cPos, cPos + tanDir, n)
		local crack = makeExpoPart(
			host,
			"SurfaceCrackLine_" .. tostring(i),
			Vector3.new(0.11 * s, 0.04, cLen),
			cCF,
			ANIME_BLACK_INK,
			Enum.Material.SmoothPlastic,
			0.12
		)
		table.insert(crackLines, crack)
	end
	task.delay(4.0, function()
		for _, crack in crackLines do
			if crack.Parent then
				TweenService:Create(crack, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Transparency = 1,
				}):Play()
			end
		end
	end)

	-- 5) 8 a 10 pedrinhas 3D pequenas com surfaceColor e surfaceMaterial reais voando na direção da normal
	local fragTotal = if performanceMode then 8 else 10
	local fragFolder = makeVfxAnchor("SurfaceFragments", alignedCF, 0.90)
	local fragStates: { { Part: Part, Pos: Vector3, Vel: Vector3, Rot: CFrame, Spin: CFrame } } = {}
	for i = 1, fragTotal do
		local ang = ((i - 1) / fragTotal) * math.pi * 2 + (math.random() - 0.5) * 0.45
		local tanDir = (tangU * math.cos(ang) + tangV * math.sin(ang)).Unit
		local fPos = pos + tanDir * (0.75 * s) + n * 0.35
		local launchVel = (n * (14 + math.random() * 14) + tanDir * (11 + math.random() * 13)) * math.sqrt(s)
		local sz = Vector3.new(0.36 + math.random() * 0.38, 0.32 + math.random() * 0.34, 0.42 + math.random() * 0.42) * s
		local rCF = CFrame.new(fPos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		local frag = makeExpoPart(fragFolder, "SurfFrag_" .. tostring(i), sz, rCF, surfCol, surfMat, 0.04)
		table.insert(fragStates, {
			Part = frag,
			Pos = fPos,
			Vel = launchVel,
			Rot = rCF.Rotation,
			Spin = CFrame.Angles((math.random() - 0.5) * 0.26, (math.random() - 0.5) * 0.26, (math.random() - 0.5) * 0.26),
		})
	end

	local t0 = os.clock()
	local floorRefY = pos.Y - 2.6
	local fragConn: RBXScriptConnection
	fragConn = RunService.RenderStepped:Connect(function(dt: number)
		local elapsed = os.clock() - t0
		if elapsed >= 0.78 or not fragFolder.Parent then
			fragConn:Disconnect()
			return
		end
		local fadeAlpha = math.clamp((elapsed - 0.46) / 0.32, 0, 1)
		for _, st in fragStates do
			if st.Part.Parent then
				st.Vel += Vector3.new(0, -64 * dt, 0)
				st.Pos += st.Vel * dt
				if st.Pos.Y < floorRefY and st.Vel.Y < 0 then
					st.Pos = Vector3.new(st.Pos.X, floorRefY, st.Pos.Z)
					st.Vel = Vector3.new(st.Vel.X * 0.65, -st.Vel.Y * 0.42, st.Vel.Z * 0.65)
				end
				st.Rot *= st.Spin
				st.Part.CFrame = CFrame.new(st.Pos) * st.Rot
				st.Part.Transparency = 0.04 + fadeAlpha * 0.96
			end
		end
	end)
end

local function emitFallbackDash(cf: CFrame, primaryCol: Color3, secondaryCol: Color3, s: number)
	startScheduler()
	local dur = 0.16
	local host = makeVfxAnchor("FallbackDash", cf, dur + 0.28)
	local startR = 1.2 * s
	local endR = 5.5 * s

	-- Anel duplo fino de vento perpendicular à direção do dash (1.2 -> 5.5 studs em 0.16s)
	spawnThinShockRing(cf, startR, endR, 0.28 * s, Color3.new(1, 1, 1), secondaryCol, 1, 4, 0.25, dur, 0.12)
	spawnThinShockRing(cf * CFrame.new(0, 0, 0.06), startR * 1.05, endR * 1.04, 0.36 * s, ANIME_BLACK_INK, ANIME_BLACK_INK, 0, 1, -0.25, dur, 0.24)

	-- 10 linhas finas de velocidade (VelocityParallel, Squash = 2.2, Speed = 26..40 oposta ao dash, Drag = 7, Lifetime = 0.18)
	local streaks = Instance.new("ParticleEmitter")
	streaks.Name = "DashWindLines"
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Color = ColorSequence.new(Color3.new(1, 1, 1), primaryCol)
	streaks.LightEmission = 1
	streaks.Brightness = 4
	streaks.ZOffset = 0.25
	streaks.Squash = NumberSequence.new(2.2)
	streaks.Drag = 7
	streaks.Lifetime = NumberRange.new(0.18, 0.18)
	streaks.Speed = NumberRange.new(26, 40)
	streaks.SpreadAngle = Vector2.new(22, 22)
	streaks.EmissionDirection = Enum.NormalId.Front
	streaks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.18 * s),
		NumberSequenceKeypoint.new(1.0, 0.02 * s),
	})
	streaks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.12),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	streaks.Enabled = false
	streaks.Parent = host
	streaks:Emit(scaleEmitCount(10))

	-- 3 puffs leves de poeira nos pés (smoke_main.dds) apenas se estiver no chão
	local groundRay = Workspace:Raycast(cf.Position, Vector3.new(0, -4.6, 0), cachedRayParams)
	if groundRay and groundRay.Instance and groundRay.Instance.CanCollide then
		local footHost = makeVfxAnchor("DashFootDustHost", CFrame.new(groundRay.Position + Vector3.new(0, 0.25, 0)), 0.42)
		local footDust = Instance.new("ParticleEmitter")
		footDust.Name = "DashFootDust"
		footDust.Texture = SMOKE_TEXTURE
		footDust.LightEmission = 0
		footDust.ZOffset = -0.25
		footDust.Color = ColorSequence.new(groundRay.Instance.Color:Lerp(Color3.fromRGB(220, 224, 232), 0.55), groundRay.Instance.Color)
		footDust.Drag = 6
		footDust.Lifetime = NumberRange.new(0.26, 0.36)
		footDust.Speed = NumberRange.new(7, 13)
		footDust.EmissionDirection = Enum.NormalId.Top
		footDust.SpreadAngle = Vector2.new(72, 72)
		footDust.RotSpeed = NumberRange.new(-140, 140)
		footDust.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.9),
			NumberSequenceKeypoint.new(1.0, 2.2),
		})
		footDust.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.30),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		footDust.Enabled = false
		footDust.Parent = footHost
		footDust:Emit(scaleEmitCount(3))
	end
end

local function emitFallbackCritical(cf: CFrame, primaryCol: Color3, secondaryCol: Color3, s: number)
	local host = makeVfxAnchor("FallbackCritical", cf, 0.45)

	-- Flash intenso (Brightness = 5)
	local flash = Instance.new("ParticleEmitter")
	flash.Name = "CritFlash"
	flash.Color = ColorSequence.new(Color3.new(1, 1, 1), primaryCol)
	flash.LightEmission = 1
	flash.Brightness = 5
	flash.ZOffset = 0.25
	flash.Lifetime = NumberRange.new(0.10, 0.10)
	flash.Speed = NumberRange.new(0, 0)
	flash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.9 * s),
		NumberSequenceKeypoint.new(1.0, 4.6 * s),
	})
	flash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.02),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	flash.Enabled = false
	flash.Parent = host
	flash:Emit(1)

	-- 2 anéis de choque em sequência (0.04s de diferença) com contraste preto + neon
	spawnThinShockRing(cf * CFrame.Angles(math.rad(16), 0, 0), 0.9 * s, 5.4 * s, 0.34 * s, Color3.new(1, 1, 1), primaryCol, 1, 4, 0.25, 0.20, 0.08)
	spawnThinShockRing(cf * CFrame.Angles(math.rad(16), 0, 0) * CFrame.new(0, 0, -0.05), 1.0 * s, 5.7 * s, 0.42 * s, ANIME_BLACK_INK, ANIME_BLACK_INK, 0, 1, -0.25, 0.20, 0.22)
	task.delay(0.04, function()
		spawnThinShockRing(cf * CFrame.Angles(math.rad(-22), math.rad(18), 0), 1.1 * s, 6.6 * s, 0.30 * s, secondaryCol, primaryCol, 1, 4, 0.25, 0.22, 0.12)
	end)

	-- 14 linhas radiais brilhantes + contraste preto
	local brightRays = Instance.new("ParticleEmitter")
	brightRays.Name = "CritBrightRays"
	brightRays.Orientation = Enum.ParticleOrientation.VelocityParallel
	brightRays.Color = ColorSequence.new(Color3.new(1, 1, 1), primaryCol)
	brightRays.LightEmission = 1
	brightRays.Brightness = 4
	brightRays.ZOffset = 0.25
	brightRays.Squash = NumberSequence.new(2.2)
	brightRays.Drag = 8
	brightRays.Lifetime = NumberRange.new(0.18, 0.22)
	brightRays.Speed = NumberRange.new(26 * s, 44 * s)
	brightRays.SpreadAngle = Vector2.new(180, 180)
	brightRays.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.28 * s),
		NumberSequenceKeypoint.new(1.0, 0.03 * s),
	})
	brightRays.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.04),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	brightRays.Enabled = false
	brightRays.Parent = host
	brightRays:Emit(scaleEmitCount(14))

	local darkRays = Instance.new("ParticleEmitter")
	darkRays.Name = "CritDarkRays"
	darkRays.Orientation = Enum.ParticleOrientation.VelocityParallel
	darkRays.Color = ColorSequence.new(ANIME_BLACK_INK)
	darkRays.LightEmission = 0
	darkRays.ZOffset = -0.25
	darkRays.Squash = NumberSequence.new(2.2)
	darkRays.Drag = 8
	darkRays.Lifetime = NumberRange.new(0.18, 0.22)
	darkRays.Speed = NumberRange.new(24 * s, 40 * s)
	darkRays.SpreadAngle = Vector2.new(180, 180)
	darkRays.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.32 * s),
		NumberSequenceKeypoint.new(1.0, 0.04 * s),
	})
	darkRays.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.10),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	darkRays.Enabled = false
	darkRays.Parent = host
	darkRays:Emit(scaleEmitCount(6))
end

local function emitFallbackBlackFlash(cf: CFrame, primaryCol: Color3, secondaryCol: Color3, s: number)
	local bfCrimson = Color3.fromRGB(255, 22, 52)
	local bfRimCol = primaryCol or bfCrimson
	local host = makeVfxAnchor("FallbackBlackFlash", cf, 0.50)

	-- Núcleo preto absoluto (LightEmission = 0, ZOffset = 0.5)
	local voidCore = Instance.new("ParticleEmitter")
	voidCore.Name = "BlackFlashVoidCore"
	voidCore.Color = ColorSequence.new(ANIME_BLACK_INK, Color3.fromRGB(6, 4, 8))
	voidCore.LightEmission = 0
	voidCore.ZOffset = 0.5
	voidCore.Lifetime = NumberRange.new(0.18, 0.18)
	voidCore.Speed = NumberRange.new(0, 0.2)
	voidCore.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.4 * s),
		NumberSequenceKeypoint.new(0.35, 3.8 * s),
		NumberSequenceKeypoint.new(1.0, 5.2 * s),
	})
	voidCore.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.0),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	voidCore.Enabled = false
	voidCore.Parent = host
	voidCore:Emit(2)

	-- Halo carmesim neon (Brightness = 5, LightEmission = 1, ZOffset = 0.25)
	local crimHalo = Instance.new("ParticleEmitter")
	crimHalo.Name = "BlackFlashCrimsonHalo"
	crimHalo.Color = ColorSequence.new(bfRimCol, secondaryCol)
	crimHalo.LightEmission = 1
	crimHalo.Brightness = 5
	crimHalo.ZOffset = 0.25
	crimHalo.Lifetime = NumberRange.new(0.16, 0.16)
	crimHalo.Speed = NumberRange.new(0, 0.2)
	crimHalo.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.9 * s),
		NumberSequenceKeypoint.new(0.45, 5.0 * s),
		NumberSequenceKeypoint.new(1.0, 6.4 * s),
	})
	crimHalo.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.08),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	crimHalo.Enabled = false
	crimHalo.Parent = host
	crimHalo:Emit(2)

	spawnThinShockRing(cf * CFrame.Angles(math.rad(14), 0, 0), 1.1 * s, 6.8 * s, 0.42 * s, bfRimCol, Color3.new(1, 1, 1), 1, 5, 0.25, 0.22, 0.08)
	spawnThinShockRing(cf * CFrame.Angles(math.rad(-22), math.rad(18), 0), 1.2 * s, 7.2 * s, 0.48 * s, ANIME_BLACK_INK, ANIME_BLACK_INK, 0, 1, -0.25, 0.22, 0.16)

	local sparksRed = Instance.new("ParticleEmitter")
	sparksRed.Name = "BlackFlashRedSparks"
	sparksRed.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparksRed.Color = ColorSequence.new(bfRimCol, Color3.new(1, 1, 1))
	sparksRed.LightEmission = 1
	sparksRed.Brightness = 5
	sparksRed.ZOffset = 0.25
	sparksRed.Squash = NumberSequence.new(2.2)
	sparksRed.Drag = 6
	sparksRed.Lifetime = NumberRange.new(0.20, 0.28)
	sparksRed.Speed = NumberRange.new(28 * s, 46 * s)
	sparksRed.SpreadAngle = Vector2.new(180, 180)
	sparksRed.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.32 * s),
		NumberSequenceKeypoint.new(1.0, 0.04 * s),
	})
	sparksRed.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.04),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	sparksRed.Enabled = false
	sparksRed.Parent = host
	sparksRed:Emit(scaleEmitCount(14))

	local sparksBlack = Instance.new("ParticleEmitter")
	sparksBlack.Name = "BlackFlashInkSparks"
	sparksBlack.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparksBlack.Color = ColorSequence.new(ANIME_BLACK_INK)
	sparksBlack.LightEmission = 0
	sparksBlack.ZOffset = -0.25
	sparksBlack.Squash = NumberSequence.new(2.2)
	sparksBlack.Drag = 6
	sparksBlack.Lifetime = NumberRange.new(0.20, 0.28)
	sparksBlack.Speed = NumberRange.new(26 * s, 44 * s)
	sparksBlack.SpreadAngle = Vector2.new(180, 180)
	sparksBlack.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.38 * s),
		NumberSequenceKeypoint.new(1.0, 0.05 * s),
	})
	sparksBlack.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.06),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	sparksBlack.Enabled = false
	sparksBlack.Parent = host
	sparksBlack:Emit(scaleEmitCount(10))

	-- Arcos elétricos irregulares vermelhos e pretos
	AnimeVFX.SpawnLightningArcs(cf.Position, scaleEmitCount(7), bfCrimson, ANIME_BLACK_INK, 4.8 * s, 0.22 * s, 0.24)
end

-- Sistema híbrido: busca template pronto em ReplicatedStorage.VFXTemplates ou dispara fallback procedural em ParticleEmitter/Beam
function AnimeVFX.EmitTemplate(
	templateName: string,
	targetCFrame: CFrame,
	primaryColor: Color3?,
	secondaryColor: Color3?,
	scale: number?,
	surfaceOpts: { SurfaceColor: Color3?, SurfaceMaterial: Enum.Material? }?
): boolean
	local s = math.max(0.25, scale or 1.0)
	local pCol = primaryColor or Color3.fromRGB(255, 224, 128)
	local sCol = secondaryColor or pCol

	local templatesFolder = ReplicatedStorage:FindFirstChild("VFXTemplates")
	local template = if templatesFolder then templatesFolder:FindFirstChild(templateName) else nil
	if template then
		startScheduler()
		local vfxFolder = makeVFXFolder()
		local clone = template:Clone()
		local cleanupRoot: Instance = clone
		local placedCF = targetCFrame

		if clone:IsA("Attachment") then
			local host = makeExpoPart(vfxFolder, "VFXTemplateHost_" .. templateName, Vector3.new(0.2, 0.2, 0.2), placedCF, ANIME_BLACK_INK, Enum.Material.SmoothPlastic, 1)
			clone.Position *= s
			clone.Parent = host
			cleanupRoot = host
		elseif clone:IsA("BasePart") then
			clone.Anchored = true
			clone.CanCollide = false
			clone.CanQuery = false
			clone.CanTouch = false
			clone.CastShadow = false
			clone.Size *= s
			for _, desc in clone:GetDescendants() do
				if desc:IsA("Attachment") then
					desc.Position *= s
				end
			end
			clone.CFrame = placedCF
			clone.Parent = vfxFolder
		elseif clone:IsA("Model") then
			local originCF = clone:GetPivot()
			for _, desc in clone:GetDescendants() do
				if desc:IsA("BasePart") then
					desc.Anchored = true
					desc.CanCollide = false
					desc.CanQuery = false
					desc.CanTouch = false
					desc.CastShadow = false
					local rel = originCF:ToObjectSpace(desc.CFrame)
					desc.Size *= s
					desc.CFrame = placedCF * CFrame.new(rel.Position * s) * rel.Rotation
				elseif desc:IsA("Attachment") then
					desc.Position *= s
				end
			end
			clone.Parent = vfxFolder
		else
			local modelWrap = Instance.new("Model")
			modelWrap.Name = "VFXTemplate_" .. templateName
			for _, ch in clone:GetChildren() do
				ch.Parent = modelWrap
			end
			clone:Destroy()
			for _, desc in modelWrap:GetDescendants() do
				if desc:IsA("BasePart") then
					desc.Anchored = true
					desc.CanCollide = false
					desc.CanQuery = false
					desc.CanTouch = false
					desc.CastShadow = false
					desc.Size *= s
					desc.CFrame = placedCF
				elseif desc:IsA("Attachment") then
					desc.Position *= s
				end
			end
			modelWrap.Parent = vfxFolder
			cleanupRoot = modelWrap
		end

		local maxLife = 0.30
		local targets = cleanupRoot:GetDescendants()
		table.insert(targets, cleanupRoot)
		for _, desc in targets do
			if desc:IsA("ParticleEmitter") then
				desc.Enabled = false
				if shouldKeepDarkInk(desc, desc.Color) then
					desc.Color = ColorSequence.new(ANIME_BLACK_INK)
				else
					desc.Color = ColorSequence.new(pCol, sCol)
				end
				desc.Size = scaleNumberSeq(desc.Size, s)
				desc.Speed = NumberRange.new(desc.Speed.Min * s, desc.Speed.Max * s)
				if desc.Acceleration.Magnitude > 0.001 then
					desc.Acceleration *= s
				end
				local rawCount = desc:GetAttribute("EmitCount")
				local count = if typeof(rawCount) == "number" and rawCount > 0 then math.round(rawCount) else 1
				if performanceMode then
					count = math.max(1, math.round(count * 0.6))
				end
				maxLife = math.max(maxLife, desc.Lifetime.Max)
				desc:Emit(count)
			elseif desc:IsA("Beam") then
				if shouldKeepDarkInk(desc, desc.Color) then
					desc.Color = ColorSequence.new(ANIME_BLACK_INK)
				else
					desc.Color = ColorSequence.new(pCol, sCol)
				end
				desc.Width0 *= s
				desc.Width1 *= s
				desc.CurveSize0 *= s
				desc.CurveSize1 *= s
				desc.Enabled = true
				fadeBeamOutViaScheduler(desc, 0.22)
				maxLife = math.max(maxLife, 0.32)
			end
		end

		Debris:AddItem(cleanupRoot, maxLife + 0.25)
		return true
	end

	if templateName == "RegularSlash" then
		emitFallbackSlash(targetCFrame, pCol, sCol, s, false)
	elseif templateName == "BetterSlash" then
		emitFallbackSlash(targetCFrame, pCol, sCol, s, true)
	elseif templateName == "PunchWind" then
		emitFallbackPunchWind(targetCFrame, pCol, sCol, s)
	elseif templateName == "Punch" then
		emitFallbackPunch(targetCFrame, pCol, sCol, s)
	elseif templateName == "GroundImpact" then
		emitFallbackGroundImpact(targetCFrame, pCol, sCol, s, surfaceOpts)
	elseif templateName == "Dash" then
		emitFallbackDash(targetCFrame, pCol, sCol, s)
	elseif templateName == "BlackFlash" then
		emitFallbackBlackFlash(targetCFrame, pCol, sCol, s)
	else
		emitFallbackCritical(targetCFrame, pCol, sCol, s)
	end
	return false
end

-- 1. RegularSlash (M1 1..4 de Espadas - Asta e Ichigo)
function AnimeVFX.SpawnRegularSlash(
	cf: CFrame,
	coreColor: Color3,
	accentColor: Color3,
	scale: number?,
	_spinDir: number?
)
	AnimeVFX.EmitTemplate("RegularSlash", cf, coreColor, accentColor, scale or 1.0)
end

-- 2. BetterSlash (5º M1 e golpes pesados de Espada)
function AnimeVFX.SpawnBetterSlash(
	cf: CFrame,
	coreColor: Color3,
	accentColor: Color3,
	scale: number?
)
	AnimeVFX.EmitTemplate("BetterSlash", cf, coreColor, accentColor, scale or 1.0)
end

-- 3. PunchWindArc (Vento obrigatório no swing de socos/chutes Fists)
function AnimeVFX.SpawnPunchWindArc(
	originCF: CFrame,
	comboStep: number,
	accentColor: Color3,
	isHeavy: boolean?
)
	local heavy = isHeavy == true or comboStep >= 5
	local tiltAngles = { -16, 164, 78, -42, 4 }
	local rollDeg = tiltAngles[((comboStep - 1) % #tiltAngles) + 1] or 0
	local cf = originCF * CFrame.Angles(0, 0, math.rad(rollDeg))
	AnimeVFX.EmitTemplate("PunchWind", cf, accentColor, Color3.fromRGB(240, 248, 255), if heavy then 1.32 else 1.0)
end

-- 4. PunchImpact (Impacto no acerto de socos e chutes Fists)
function AnimeVFX.SpawnPunchImpact(
	hitPos: Vector3,
	attackDir: Vector3,
	coreColor: Color3,
	accentColor: Color3,
	isHeavy: boolean?
)
	local dir = if attackDir.Magnitude > 0.05 then attackDir.Unit else Vector3.new(0, 0, -1)
	local cf = safeLookAt(hitPos, hitPos + dir)
	AnimeVFX.EmitTemplate("Punch", cf, accentColor, coreColor, if isHeavy then 1.38 else 1.0)
end

-- 5. SurfaceImpact / GroundImpact (Impacto visual em paredes e slams alinhado à normal)
function AnimeVFX.SpawnSurfaceImpact(
	position: Vector3,
	normal: Vector3,
	surfaceColor: Color3?,
	surfaceMaterial: Enum.Material?,
	accentColor: Color3?,
	intensity: number?
)
	local n, tangU, _ = makeSurfaceBasis(normal)
	local alignedCF = CFrame.lookAt(position, position + tangU, n)
	local acc = accentColor or Color3.fromRGB(255, 210, 110)
	local surf = surfaceColor or Color3.fromRGB(132, 136, 144)
	AnimeVFX.EmitTemplate("GroundImpact", alignedCF, acc, surf, math.clamp(intensity or 1.0, 0.65, 2.2), {
		SurfaceColor = surfaceColor,
		SurfaceMaterial = surfaceMaterial,
	})
end

-- 6. Dash (Anel fino de vento + linhas finas saindo para trás)
function AnimeVFX.SpawnDashWind(rootPart: BasePart, moveDir: Vector3, accentColor: Color3?)
	local dir = if moveDir.Magnitude > 0.05 then moveDir.Unit else rootPart.CFrame.LookVector
	local backPos = rootPart.Position - dir * 1.15
	local cf = safeLookAt(backPos, backPos - dir)
	AnimeVFX.EmitTemplate("Dash", cf, accentColor or Color3.fromRGB(215, 238, 255), Color3.fromRGB(242, 248, 255), 1.0)
end

-- 7. CriticalImpact ("Default" ou "BlackFlash" com ImpactFrame restrito a atacante/alvo)
function AnimeVFX.SpawnCriticalImpact(
	hitPos: Vector3,
	accentColor: Color3?,
	variant: string?,
	attacker: Model?,
	target: Model?
)
	if variant == "BlackFlash" then
		local bfCrimson = Color3.fromRGB(255, 22, 52)
		AnimeVFX.EmitTemplate("BlackFlash", CFrame.new(hitPos), bfCrimson, Color3.fromRGB(255, 110, 130), 1.15)
		local localChar = Players.LocalPlayer and Players.LocalPlayer.Character
		if localChar and (localChar == attacker or localChar == target) then
			AnimeVFX.PlayImpactFrame(bfCrimson, 0.06, true)
		end
		return
	end
	local accCol = accentColor or Color3.fromRGB(255, 214, 96)
	AnimeVFX.EmitTemplate("Critical", CFrame.new(hitPos), accCol, Color3.new(1, 1, 1), 1.0)
end

-- Paleta alternativa "Mastery Variant" (Mst. 10+) para M1 e Dash
local MASTERY_VARIANT_COLORS: { [string]: { Color3 } } = {
	Natsu = { Color3.fromRGB(255, 224, 112), Color3.fromRGB(255, 250, 225) },
	Yuji = { Color3.fromRGB(220, 48, 255), Color3.fromRGB(255, 42, 84) },
	Goku = { Color3.fromRGB(210, 240, 255), Color3.fromRGB(145, 215, 255) },
	Naruto = { Color3.fromRGB(64, 245, 198), Color3.fromRGB(255, 224, 102) },
	Sasuke = { Color3.fromRGB(232, 82, 255), Color3.fromRGB(110, 175, 255) },
	Luffy = { Color3.fromRGB(246, 244, 255), Color3.fromRGB(192, 138, 255) },
	Jotaro = { Color3.fromRGB(255, 208, 74), Color3.fromRGB(185, 115, 255) },
	Gon = { Color3.fromRGB(84, 255, 152), Color3.fromRGB(255, 224, 96) },
	Asta = { Color3.fromRGB(248, 248, 255), Color3.fromRGB(235, 32, 62) },
	Ichigo = { Color3.fromRGB(255, 214, 92), Color3.fromRGB(245, 248, 255) },
}

function AnimeVFX.GetMasteryVariantPalette(charId: string?, fallbackAccent: Color3): (Color3, Color3)
	if typeof(charId) == "string" then
		local entry = MASTERY_VARIANT_COLORS[charId]
		if entry then
			return entry[1], entry[2]
		end
	end
	return fallbackAccent:Lerp(Color3.fromRGB(255, 235, 145), 0.55), Color3.new(1, 1, 1)
end

-- Mst. 3+: anel de contorno luminoso extra no 5º M1 (desativado em PerformanceMode)
function AnimeVFX.SpawnMasteryFinisherRing(pos: Vector3, accentColor: Color3)
	if performanceMode then
		return
	end
	local cf = CFrame.new(pos) * CFrame.Angles(math.rad(18), math.rad(12), 0)
	AnimeVFX.SpawnShockwaveRing(cf, 1.15, 6.4, 0.55, accentColor, 0.24)
	AnimeVFX.SpawnShockwaveRing(cf * CFrame.new(0, 0.08, 0), 1.0, 5.4, 0.34, ANIME_BLACK_INK, 0.20)
end

-- Mst. 5+: brilho sutil nos pulsos ou na lâmina em Idle na cor temática (desativado em PerformanceMode)
function AnimeVFX.RefreshMasteryAura(character: Model, themeColor: Color3?)
	if not character or not character.Parent then
		return
	end
	for _, desc in character:GetDescendants() do
		if desc.Name == "MasteryWristGlowL" or desc.Name == "MasteryWristGlowR" or desc.Name == "MasteryBladeGlow" then
			desc:Destroy()
		end
	end

	if performanceMode then
		return
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return
	end
	local mLvl = character:GetAttribute("MasteryLevel")
	if typeof(mLvl) ~= "number" or mLvl < 5 then
		return
	end

	local col = themeColor or Color3.fromRGB(255, 214, 96)
	local charId = character:GetAttribute("CharacterId") :: string?
	local isSword = (charId == "Asta" or charId == "Ichigo")
	if isSword then
		local swordModel = character:FindFirstChild("DanmaSword") or character:FindFirstChild("ZangetsuSword")
		local blade = if swordModel then swordModel:FindFirstChild("BladeBody") else nil
		if blade and blade:IsA("BasePart") then
			local rail = Instance.new("Part")
			rail.Name = "MasteryBladeGlow"
			rail.Size = blade.Size + Vector3.new(0.08, 0.08, 0.08)
			rail.Color = col
			rail.Material = Enum.Material.Neon
			rail.Transparency = 0.72
			rail.CanCollide = false
			rail.CanQuery = false
			rail.CanTouch = false
			rail.Massless = true
			rail.CastShadow = false
			rail.CFrame = blade.CFrame
			rail.Parent = blade
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = blade
			weld.Part1 = rail
			weld.Parent = rail
			return
		end
	end

	for _, pair in { { "LeftHand", "LeftLowerArm", "MasteryWristGlowL" }, { "RightHand", "RightLowerArm", "MasteryWristGlowR" } } do
		local wrist = (character:FindFirstChild(pair[1]) or character:FindFirstChild(pair[2])) :: BasePart?
		if wrist and wrist:IsA("BasePart") then
			local ring = Instance.new("Part")
			ring.Name = pair[3]
			ring.Shape = Enum.PartType.Cylinder
			ring.Size = Vector3.new(0.14, 0.56, 0.56)
			ring.Color = col
			ring.Material = Enum.Material.Neon
			ring.Transparency = 0.54
			ring.CanCollide = false
			ring.CanQuery = false
			ring.CanTouch = false
			ring.Massless = true
			ring.CastShadow = false
			ring.CFrame = wrist.CFrame * CFrame.Angles(0, 0, math.rad(90))
			ring.Parent = wrist
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = wrist
			weld.Part1 = ring
			weld.Parent = ring
		end
	end
end

-- Rastro extra de faíscas + poeira no corpo arremessado durante Kill Finisher
function AnimeVFX.SpawnKillFinisherTrail(targetModel: Model?, originPos: Vector3, accentColor: Color3)
	AnimeVFX.SpawnSparkShards(originPos, if performanceMode then 8 else 14, Color3.new(1, 1, 1), accentColor, 38, 0.92, 0.25)
	AnimeVFX.SpawnDustBurst(originPos - Vector3.new(0, 1.8, 0), Color3.fromRGB(220, 224, 232), if performanceMode then 4 else 8)
	if not targetModel or not targetModel.Parent then
		return
	end
	local trackPart = (targetModel:FindFirstChild("HumanoidRootPart") or targetModel:FindFirstChild("UpperTorso")) :: BasePart?
	if not trackPart then
		return
	end
	for step = 1, 4 do
		task.delay(step * 0.08, function()
			if trackPart.Parent then
				AnimeVFX.SpawnSparkShards(trackPart.Position, if performanceMode then 3 else 5, Color3.new(1, 1, 1), accentColor, 22, 0.65, 0.15)
				if step % 2 == 0 then
					AnimeVFX.SpawnDustBurst(trackPart.Position, Color3.fromRGB(215, 218, 226), 3)
				end
			end
		end)
	end
end

-- Bounty de Killstreak (5+ abates em servidor público): contorno dourado-avermelhado sutil + ícone discreto acima da cabeça
function AnimeVFX.RefreshBountyVisual(character: Model, bountyLabelText: string?)
	if not character or not character.Parent then
		return
	end
	local existingHL = character:FindFirstChild("BountyHighlight")
	local existingBB = character:FindFirstChild("BountyOverhead")
	local hum = character:FindFirstChildOfClass("Humanoid")
	local isPublic = Workspace:GetAttribute("ServerMode") ~= "Training"
	local active = isPublic and character:GetAttribute("BountyActive") == true and hum ~= nil and hum.Health > 0

	if not active then
		if existingHL then
			existingHL:Destroy()
		end
		if existingBB then
			existingBB:Destroy()
		end
		return
	end

	if not existingHL then
		local hl = Instance.new("Highlight")
		hl.Name = "BountyHighlight"
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillColor = Color3.fromRGB(255, 86, 36)
		hl.FillTransparency = 0.84
		hl.OutlineColor = Color3.fromRGB(255, 214, 68)
		hl.OutlineTransparency = 0.16
		hl.Adornee = character
		hl.Parent = character
	end

	local head = (character:FindFirstChild("Head") or character:FindFirstChild("UpperTorso")) :: BasePart?
	if head and head:IsA("BasePart") then
		if not existingBB then
			local bb = Instance.new("BillboardGui")
			bb.Name = "BountyOverhead"
			bb.Size = UDim2.fromOffset(118, 22)
			bb.StudsOffsetWorldSpace = Vector3.new(0, 2.75, 0)
			bb.AlwaysOnTop = false
			bb.MaxDistance = 95
			bb.Adornee = head
			bb.Parent = character

			local lbl = Instance.new("TextLabel")
			lbl.Name = "Label"
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundColor3 = Color3.fromRGB(24, 14, 16)
			lbl.BackgroundTransparency = 0.25
			lbl.Text = bountyLabelText or "★ BOUNTY"
			lbl.TextColor3 = Color3.fromRGB(255, 216, 78)
			lbl.TextStrokeColor3 = Color3.fromRGB(10, 8, 12)
			lbl.TextStrokeTransparency = 0.15
			lbl.Font = Enum.Font.GothamBlack
			lbl.TextSize = 11
			lbl.Parent = bb

			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, 4)
			c.Parent = lbl
		else
			local lbl = existingBB:FindFirstChild("Label")
			if lbl and lbl:IsA("TextLabel") and bountyLabelText then
				lbl.Text = bountyLabelText
			end
		end
	end
end

return AnimeVFX
