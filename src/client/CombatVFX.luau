--!strict
-- CombatVFX.luau
-- Sistema modular client-side de VFX de combate estilo anime em alto contraste.
-- Regras visuais garantidas em todos os efeitos:
-- • Camadas de alto contraste: núcleo/borda luminosa (LightEmission = 1, Brightness 2..5) + contorno/traço escuro (LightEmission = 0).
-- • Explosão rápida nos primeiros 0.04s–0.08s via TweenService (Enum.EasingStyle.Expo / Quint Out) + dissipação suave.
-- • Execução 100% no Cliente e limpeza automática via Debris / cooldowns curtos, mantendo 60 FPS constantes.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRegistry = require(Shared:WaitForChild("Characters"))

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

export type ColorTheme = {
	primaryColor: Color3,
	secondaryColor: Color3,
	darkOutlineColor: Color3,
}

export type CriticalVariant = "Default" | "BlackFlash"

local CombatVFX = {}

local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local WHITE_TEXTURE = "rbxasset://textures/Blank.png"

local DEFAULT_DARK_INK = Color3.fromRGB(10, 8, 16)
local DEFAULT_THEME: ColorTheme = {
	primaryColor = Color3.fromRGB(255, 224, 128),
	secondaryColor = Color3.fromRGB(255, 148, 56),
	darkOutlineColor = DEFAULT_DARK_INK,
}

local BLACK_FLASH_THEME: ColorTheme = {
	primaryColor = Color3.fromRGB(255, 24, 52),
	secondaryColor = Color3.fromRGB(170, 12, 34),
	darkOutlineColor = Color3.fromRGB(4, 3, 6),
}

local vfxFolderCache: Folder? = nil
local rayParamsCache: RaycastParams? = nil
local localBfToken = 0

local function getVFXFolder(): Folder
	if vfxFolderCache and vfxFolderCache.Parent then
		return vfxFolderCache
	end
	local existing = Workspace:FindFirstChild("CombatVFXFolder")
	if existing and existing:IsA("Folder") then
		vfxFolderCache = existing
		AnimeVFX.RegisterRaycastIgnore(existing)
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "CombatVFXFolder"
	folder.Parent = Workspace
	vfxFolderCache = folder
	AnimeVFX.RegisterRaycastIgnore(folder)
	return folder
end

local function getRayParams(): RaycastParams
	if rayParamsCache then
		return rayParamsCache
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { getVFXFolder() }
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(exclude, child)
		elseif child.Name == "AnimeVFXFolder" or child.Name == "AnimeVFXPool" or child.Name == "HitboxDebug" then
			table.insert(exclude, child)
		end
	end
	rp.FilterDescendantsInstances = exclude
	rp.RespectCanCollide = true
	rayParamsCache = rp
	return rp
end

local function resolveTheme(theme: ColorTheme?): ColorTheme
	if theme then
		return {
			primaryColor = theme.primaryColor or DEFAULT_THEME.primaryColor,
			secondaryColor = theme.secondaryColor or DEFAULT_THEME.secondaryColor,
			darkOutlineColor = theme.darkOutlineColor or DEFAULT_DARK_INK,
		}
	end
	return DEFAULT_THEME
end

local function safeLookAt(origin: Vector3, target: Vector3): CFrame
	local delta = target - origin
	if delta.Magnitude < 1e-4 then
		return CFrame.new(origin)
	end
	local dir = delta.Unit
	local up = if math.abs(dir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
	return CFrame.lookAt(origin, target, up)
end

local function makeSurfaceBasis(normal: Vector3): (Vector3, Vector3, Vector3)
	local n = if normal.Magnitude > 1e-3 then normal.Unit else Vector3.yAxis
	local ref = if math.abs(n:Dot(Vector3.yAxis)) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local tangU = n:Cross(ref).Unit
	local tangV = n:Cross(tangU).Unit
	return n, tangU, tangV
end

local function makeVfxPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Locked = true
	p.Parent = parent
	return p
end

local function makeVfxWedge(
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
	w.CFrame = cf
	w.Color = color
	w.Material = material
	w.Transparency = transparency
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.Locked = true
	w.Parent = parent
	return w
end

-- Cria um Attachment com Eixo X tangente (direção de curva) e SecondaryAxis Y perpendicular ao plano do corte
local function makeBeamAttachment(parent: BasePart, localPos: Vector3, tangentDir: Vector3, planeNormal: Vector3): Attachment
	local att = Instance.new("Attachment")
	local t = tangentDir.Unit
	local n = planeNormal.Unit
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

-- Arco de Beam plano/curvado afunilando nas duas pontas com camada luminosa + contorno escuro anime
local function spawnBeamCrescentLayer(
	carrier: BasePart,
	name: string,
	radius: number,
	arcDegrees: number,
	widthPeak: number,
	widthEdge: number,
	curveRatio: number,
	colorStart: Color3,
	colorEnd: Color3,
	lightEmission: number,
	brightness: number,
	startTrans: number,
	zOffset: number,
	duration: number
)
	local halfRad = math.rad(arcDegrees * 0.5)
	local attLeft = makeBeamAttachment(
		carrier,
		Vector3.new(math.sin(-halfRad) * radius, 0, -math.cos(-halfRad) * radius),
		Vector3.new(math.cos(-halfRad), 0, math.sin(-halfRad)),
		Vector3.yAxis
	)
	local attMid = makeBeamAttachment(
		carrier,
		Vector3.new(0, 0, -radius),
		Vector3.new(1, 0, 0),
		Vector3.yAxis
	)
	local attRight = makeBeamAttachment(
		carrier,
		Vector3.new(math.sin(halfRad) * radius, 0, -math.cos(halfRad) * radius),
		Vector3.new(math.cos(halfRad), 0, math.sin(halfRad)),
		Vector3.yAxis
	)

	local segCurve = radius * math.tan(halfRad * 0.5) * 0.66 * curveRatio
	local transSeq = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, math.clamp(startTrans + 0.35, 0, 1)),
		NumberSequenceKeypoint.new(0.18, startTrans),
		NumberSequenceKeypoint.new(0.82, startTrans),
		NumberSequenceKeypoint.new(1.0, math.clamp(startTrans + 0.35, 0, 1)),
	})
	local colSeq = ColorSequence.new(colorStart, colorEnd)

	local function buildHalfBeam(tag: string, a0: Attachment, a1: Attachment, w0: number, w1: number)
		local b = Instance.new("Beam")
		b.Name = name .. "_" .. tag
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Texture = WHITE_TEXTURE
		b.TextureMode = Enum.TextureMode.Stretch
		b.Color = colSeq
		b.Transparency = transSeq
		b.LightEmission = lightEmission
		b.LightInfluence = if lightEmission > 0 then 0 else 1
		b.Brightness = brightness
		b.Segments = 14
		b.FaceCamera = false
		b.ZOffset = zOffset
		b.CurveSize0 = segCurve
		b.CurveSize1 = segCurve
		b.Width0 = w0 * 0.35
		b.Width1 = w1 * 0.35
		b.Parent = carrier

		-- Explosão inicial em 0.055s (Expo Out) e afunilamento suave até zero
		local burstTw = TweenService:Create(b, TweenInfo.new(0.055, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			Width0 = w0,
			Width1 = w1,
		})
		burstTw:Play()

		task.delay(0.055, function()
			if not b.Parent then
				return
			end
			TweenService:Create(b, TweenInfo.new(math.max(0.06, duration - 0.055), Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Width0 = 0.01,
				Width1 = 0.01,
				Brightness = if lightEmission > 0 then 0.5 else brightness,
			}):Play()
		end)
	end

	buildHalfBeam("L", attLeft, attMid, widthEdge, widthPeak)
	buildHalfBeam("R", attMid, attRight, widthPeak, widthEdge)
end

-- Anel 3D segmentado em alta definição com explosão Expo/Quint
local function spawnAnimeRing(
	parent: Instance,
	name: string,
	centerCF: CFrame,
	startRadius: number,
	endRadius: number,
	thicknessStart: number,
	heightStart: number,
	color: Color3,
	lightEmission: number,
	material: Enum.Material,
	startTrans: number,
	duration: number,
	segments: number?
)
	local segCount = segments or 14
	local burstDur = math.min(0.065, duration * 0.32)
	local fadeDur = math.max(0.05, duration - burstDur)
	local segs: { Part } = {}

	for i = 1, segCount do
		local a0 = ((i - 1) / segCount) * math.pi * 2
		local a1 = (i / segCount) * math.pi * 2
		local midA = (a0 + a1) * 0.5
		local pStart0 = (centerCF * CFrame.new(math.cos(a0) * startRadius, 0, math.sin(a0) * startRadius)).Position
		local pStart1 = (centerCF * CFrame.new(math.cos(a1) * startRadius, 0, math.sin(a1) * startRadius)).Position
		local chord0 = (pStart1 - pStart0).Magnitude + 0.14
		local mid0 = (pStart0 + pStart1) * 0.5
		local seg = makeVfxPart(
			parent,
			name .. "_" .. tostring(i),
			Vector3.new(thicknessStart, heightStart, chord0),
			safeLookAt(mid0, pStart1),
			color,
			material,
			startTrans
		)
		segs[i] = seg

		local midR = startRadius + (endRadius - startRadius) * 0.72
		local pBurst0 = (centerCF * CFrame.new(math.cos(a0) * midR, 0, math.sin(a0) * midR)).Position
		local pBurst1 = (centerCF * CFrame.new(math.cos(a1) * midR, 0, math.sin(a1) * midR)).Position
		local chordBurst = (pBurst1 - pBurst0).Magnitude + 0.16
		local midBurst = (pBurst0 + pBurst1) * 0.5

		local pEnd0 = (centerCF * CFrame.new(math.cos(a0) * endRadius, 0, math.sin(a0) * endRadius)).Position
		local pEnd1 = (centerCF * CFrame.new(math.cos(a1) * endRadius, 0, math.sin(a1) * endRadius)).Position
		local chordEnd = (pEnd1 - pEnd0).Magnitude + 0.18
		local midEnd = (pEnd0 + pEnd1) * 0.5

		local twBurst = TweenService:Create(seg, TweenInfo.new(burstDur, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			CFrame = safeLookAt(midBurst, pBurst1),
			Size = Vector3.new(thicknessStart * 0.85, heightStart * 0.85, chordBurst),
		})
		twBurst:Play()

		task.delay(burstDur, function()
			if not seg.Parent then
				return
			end
			local _rotKeep = midA
			TweenService:Create(seg, TweenInfo.new(fadeDur, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				CFrame = safeLookAt(midEnd, pEnd1),
				Size = Vector3.new(0.05, 0.05, chordEnd),
				Transparency = 1,
			}):Play()
		end)

		local _unused = lightEmission
	end
end

-- =========================================================================
-- TEMA DE CORES CUSTOMIZÁVEL POR PERSONAGEM
-- =========================================================================

function CombatVFX.GetCharacterTheme(character: Model?, characterIdOverride: string?, isAwakenedOverride: boolean?): ColorTheme
	local charId = characterIdOverride or (if character then (character:GetAttribute("CharacterId") :: string?) else nil)
	if charId == "Dummy" then
		return {
			primaryColor = Color3.fromRGB(255, 212, 118),
			secondaryColor = Color3.fromRGB(255, 146, 52),
			darkOutlineColor = DEFAULT_DARK_INK,
		}
	end

	local isAwk = if isAwakenedOverride ~= nil
		then isAwakenedOverride
		else (character ~= nil and character:GetAttribute("Awakened") == true)
	local cfg = CharacterRegistry.Get(charId)
	local style = cfg.VFXStyle

	if style == "AntiMagic" then
		return {
			primaryColor = if isAwk then Color3.fromRGB(235, 32, 58) else Color3.fromRGB(185, 24, 46),
			secondaryColor = Color3.fromRGB(108, 12, 26),
			darkOutlineColor = Color3.fromRGB(5, 4, 9),
		}
	elseif style == "Reiatsu" then
		if isAwk then
			return {
				primaryColor = Color3.fromRGB(238, 32, 62),
				secondaryColor = Color3.fromRGB(162, 18, 42),
				darkOutlineColor = Color3.fromRGB(6, 5, 10),
			}
		end
		return {
			primaryColor = Color3.fromRGB(122, 222, 255),
			secondaryColor = Color3.fromRGB(235, 248, 255),
			darkOutlineColor = Color3.fromRGB(8, 12, 22),
		}
	elseif style == "CursedEnergy" then
		if isAwk then
			return {
				primaryColor = Color3.fromRGB(255, 34, 64),
				secondaryColor = Color3.fromRGB(78, 214, 255),
				darkOutlineColor = Color3.fromRGB(6, 5, 10),
			}
		end
		return {
			primaryColor = Color3.fromRGB(64, 212, 255),
			secondaryColor = Color3.fromRGB(28, 126, 230),
			darkOutlineColor = Color3.fromRGB(7, 9, 16),
		}
	elseif style == "SaiyanKi" then
		if isAwk or (character ~= nil and character:GetAttribute("GokuKaioken") == true) then
			return {
				primaryColor = Color3.fromRGB(255, 58, 72),
				secondaryColor = Color3.fromRGB(255, 135, 65),
				darkOutlineColor = Color3.fromRGB(14, 6, 10),
			}
		end
		return {
			primaryColor = Color3.fromRGB(255, 246, 205),
			secondaryColor = Color3.fromRGB(255, 216, 86),
			darkOutlineColor = Color3.fromRGB(16, 13, 10),
		}
	elseif style == "ShinobiChakra" then
		if isAwk then
			return {
				primaryColor = Color3.fromRGB(255, 52, 30),
				secondaryColor = Color3.fromRGB(255, 138, 42),
				darkOutlineColor = Color3.fromRGB(10, 5, 6),
			}
		end
		return {
			primaryColor = Color3.fromRGB(255, 152, 46),
			secondaryColor = Color3.fromRGB(255, 242, 220),
			darkOutlineColor = Color3.fromRGB(14, 10, 14),
		}
	elseif style == "UchihaLightning" then
		return {
			primaryColor = Color3.fromRGB(132, 118, 255),
			secondaryColor = Color3.fromRGB(224, 238, 255),
			darkOutlineColor = Color3.fromRGB(10, 8, 18),
		}
	elseif style == "Fire" or style == "Flame" then
		return {
			primaryColor = Color3.fromRGB(255, 132, 42),
			secondaryColor = Color3.fromRGB(255, 62, 28),
			darkOutlineColor = Color3.fromRGB(16, 8, 8),
		}
	elseif style == "Rubber" then
		return {
			primaryColor = if isAwk then Color3.fromRGB(255, 112, 138) else Color3.fromRGB(255, 248, 224),
			secondaryColor = Color3.fromRGB(255, 208, 66),
			darkOutlineColor = Color3.fromRGB(14, 10, 14),
		}
	elseif style == "StandViolet" then
		return {
			primaryColor = Color3.fromRGB(184, 96, 255),
			secondaryColor = Color3.fromRGB(74, 236, 255),
			darkOutlineColor = Color3.fromRGB(10, 6, 18),
		}
	elseif style == "NenAmber" then
		return {
			primaryColor = Color3.fromRGB(98, 244, 118),
			secondaryColor = Color3.fromRGB(255, 214, 72),
			darkOutlineColor = Color3.fromRGB(10, 14, 10),
		}
	end

	return {
		primaryColor = cfg.AccentColor,
		secondaryColor = Color3.fromRGB(255, 235, 185),
		darkOutlineColor = DEFAULT_DARK_INK,
	}
end

-- =========================================================================
-- 1. REGULAR SLASH (M1s 1–4 de personagens de espada)
-- =========================================================================

function CombatVFX.RegularSlash(cframe: CFrame, colorTheme: ColorTheme?, scale: number?, flipAngle: number?)
	local theme = resolveTheme(colorTheme)
	local s = math.max(0.35, scale or 1.0)
	local roll = math.rad(flipAngle or 0)
	local perf = AnimeVFX.IsPerformanceMode()

	local rootFolder = getVFXFolder()
	local fxModel = Instance.new("Model")
	fxModel.Name = "RegularSlash"
	fxModel.Parent = rootFolder
	Debris:AddItem(fxModel, 0.36)

	local baseCF = cframe * CFrame.Angles(0, 0, roll)
	local startSweepCF = baseCF * CFrame.Angles(0, math.rad(-28), 0)
	local endSweepCF = baseCF * CFrame.Angles(0, math.rad(22), 0)

	local carrier = makeVfxPart(fxModel, "SlashCarrier", Vector3.new(0.2, 0.2, 0.2), startSweepCF, theme.primaryColor, Enum.Material.SmoothPlastic, 1)
	local radius = 4.6 * s
	local arcDeg = 182

	-- Camada 1: borda externa brilhante branca -> cor principal (LightEmission = 1, Brightness 3.8)
	spawnBeamCrescentLayer(carrier, "BrightRim", radius, arcDeg, 1.05 * s, 0.04, 1.0, Color3.new(1, 1, 1), theme.primaryColor, 1, 3.8, 0.04, 0.20, 0.22)
	-- Camada 2: rastro interno escuro anime (LightEmission = 0) acompanhando a curvatura
	spawnBeamCrescentLayer(carrier, "InkTrail", radius * 0.87, arcDeg - 6, 1.45 * s, 0.05, 0.96, theme.darkOutlineColor, theme.darkOutlineColor, 0, 1.0, 0.22, -0.08, 0.24)
	-- Camada 3: fio secundário luminoso entre o corte e o traço escuro
	spawnBeamCrescentLayer(carrier, "AccentStreak", radius * 0.94, arcDeg - 14, 0.42 * s, 0.02, 0.98, theme.secondaryColor, theme.primaryColor, 1, 2.8, 0.14, 0.08, 0.21)

	-- Lâminas crescentes 3D em cunha afilada para leitura nítida até de ângulos rasos
	local segs = if perf then 6 else 8
	local halfRad = math.rad(arcDeg * 0.5)
	for i = 1, segs do
		local u0 = (i - 1) / segs
		local u1 = i / segs
		local uMid = (u0 + u1) * 0.5
		local taper = math.sin(uMid * math.pi) ^ 0.85
		local a0 = -halfRad + u0 * halfRad * 2
		local a1 = -halfRad + u1 * halfRad * 2
		local p0 = Vector3.new(math.sin(a0) * radius, 0, -math.cos(a0) * radius)
		local p1 = Vector3.new(math.sin(a1) * radius, 0, -math.cos(a1) * radius)
		local chord = (p1 - p0).Magnitude + 0.15
		local localMid = (p0 + p1) * 0.5

		local blade = makeVfxWedge(
			fxModel,
			"EdgeWedge_" .. tostring(i),
			Vector3.new(0.45 * s * taper, 0.14 * s * taper, chord),
			startSweepCF * safeLookAt(localMid, p1),
			if uMid > 0.35 and uMid < 0.65 then Color3.new(1, 1, 1) else theme.primaryColor,
			Enum.Material.Neon,
			0.12
		)
		local destPos = (endSweepCF * CFrame.new(localMid * 1.16)).Position
		local destNext = (endSweepCF * CFrame.new(p1 * 1.16)).Position
		TweenService:Create(blade, TweenInfo.new(0.06, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			CFrame = safeLookAt(destPos, destNext),
			Size = Vector3.new(0.82 * s * taper, 0.18 * s * taper, chord * 1.14),
		}):Play()
		task.delay(0.06, function()
			if blade.Parent then
				TweenService:Create(blade, TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Transparency = 1,
					Size = Vector3.new(0.05, 0.05, chord * 1.2),
				}):Play()
			end
		end)
	end

	-- Varredura rápida do arco principal com TweenService (Expo Out)
	TweenService:Create(carrier, TweenInfo.new(0.19, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
		CFrame = endSweepCF,
	}):Play()

	-- 4 a 8 faíscas luminosas alongadas (Squash) saindo pela tangente do corte
	local sparkAngles = if perf then { -0.42, 0.0, 0.42 } else { -0.68, -0.24, 0.24, 0.68 }
	for idx, frac in sparkAngles do
		local ang = frac * halfRad * 2
		local spPos = (baseCF * CFrame.new(math.sin(ang) * radius, 0, -math.cos(ang) * radius)).Position
		local tanDir = (baseCF:VectorToWorldSpace(Vector3.new(math.cos(ang), 0, math.sin(ang)))).Unit
		local spHolder = makeVfxPart(fxModel, "TangSpark_" .. tostring(idx), Vector3.new(0.2, 0.2, 0.2), safeLookAt(spPos, spPos + tanDir), theme.primaryColor, Enum.Material.SmoothPlastic, 1)
		local emit = Instance.new("ParticleEmitter")
		emit.Texture = SPARK_TEXTURE
		emit.Color = ColorSequence.new(Color3.new(1, 1, 1), theme.primaryColor)
		emit.LightEmission = 1
		emit.Brightness = 3.6
		emit.Squash = NumberSequence.new(1.8)
		emit.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.36 * s),
			NumberSequenceKeypoint.new(1.0, 0.05 * s),
		})
		emit.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.05),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		emit.Speed = NumberRange.new(16 * s, 28 * s)
		emit.SpreadAngle = Vector2.new(18, 18)
		emit.Lifetime = NumberRange.new(0.14, 0.24)
		emit.EmissionDirection = Enum.NormalId.Front
		emit.Drag = 4.5
		emit.Parent = spHolder
		emit:Emit(2)
	end
end

-- =========================================================================
-- 2. BETTER SLASH (5º M1 finalizador e skills de espada)
-- =========================================================================

function CombatVFX.BetterSlash(cframe: CFrame, colorTheme: ColorTheme?, scale: number?)
	local theme = resolveTheme(colorTheme)
	local s = math.max(0.45, scale or 1.0) * 1.38
	local perf = AnimeVFX.IsPerformanceMode()

	local rootFolder = getVFXFolder()
	local fxModel = Instance.new("Model")
	fxModel.Name = "BetterSlash"
	fxModel.Parent = rootFolder
	Debris:AddItem(fxModel, 0.52)

	local startSweepCF = cframe * CFrame.Angles(0, math.rad(-36), 0)
	local endSweepCF = cframe * CFrame.Angles(0, math.rad(34), 0)

	local carrier = makeVfxPart(fxModel, "BetterSlashCarrier", Vector3.new(0.2, 0.2, 0.2), startSweepCF, theme.primaryColor, Enum.Material.SmoothPlastic, 1)
	local radius = 5.4 * s
	local arcDeg = 236

	-- Camada 1: lâmina principal branca/primária ultra luminosa (Brightness 4.6)
	spawnBeamCrescentLayer(carrier, "HeavyBrightRim", radius, arcDeg, 1.85 * s, 0.05, 1.0, Color3.new(1, 1, 1), theme.primaryColor, 1, 4.6, 0.02, 0.30, 0.32)
	-- Camada 2: duas faixas escuras anime de tinta/fumaça acompanhando a lâmina (LightEmission = 0)
	spawnBeamCrescentLayer(carrier, "HeavyInkTrailA", radius * 0.85, arcDeg - 6, 2.55 * s, 0.06, 0.96, theme.darkOutlineColor, theme.darkOutlineColor, 0, 1.0, 0.14, -0.10, 0.36)
	spawnBeamCrescentLayer(carrier, "HeavyInkTrailB", radius * 0.72, arcDeg - 18, 1.35 * s, 0.05, 0.92, theme.darkOutlineColor, theme.darkOutlineColor, 0, 1.0, 0.32, -0.25, 0.32)
	-- Camada 3: fios secundários de energia envolvendo o arco
	spawnBeamCrescentLayer(carrier, "EnergyThreadOuter", radius * 1.06, arcDeg - 12, 0.55 * s, 0.02, 1.02, theme.secondaryColor, Color3.new(1, 1, 1), 1, 3.6, 0.10, 0.18, 0.30)

	TweenService:Create(carrier, TweenInfo.new(0.26, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
		CFrame = endSweepCF,
	}):Play()

	-- Anel de choque fino expandindo no plano do corte
	spawnAnimeRing(fxModel, "SlashShock", cframe, 1.4 * s, radius * 1.15, 0.42 * s, 0.22 * s, theme.primaryColor, 1, Enum.Material.Neon, 0.12, 0.28, if perf then 10 else 16)
	spawnAnimeRing(fxModel, "SlashInkShock", cframe, 1.1 * s, radius * 1.04, 0.58 * s, 0.18 * s, theme.darkOutlineColor, 0, Enum.Material.SmoothPlastic, 0.28, 0.26, if perf then 10 else 14)

	-- Partículas de estrelas e faíscas brilhantes girando nas pontas e no ápice do corte
	local halfRad = math.rad(arcDeg * 0.5)
	for idx, ang in { -halfRad * 0.88, 0, halfRad * 0.88 } do
		local tipPos = (cframe * CFrame.new(math.sin(ang) * radius, 0, -math.cos(ang) * radius)).Position
		local tanDir = (cframe:VectorToWorldSpace(Vector3.new(math.cos(ang), 0, math.sin(ang)))).Unit
		local emitterPart = makeVfxPart(fxModel, "TipEmitter_" .. tostring(idx), Vector3.new(0.2, 0.2, 0.2), safeLookAt(tipPos, tipPos + tanDir), theme.primaryColor, Enum.Material.SmoothPlastic, 1)

		local starSparks = Instance.new("ParticleEmitter")
		starSparks.Texture = SPARK_TEXTURE
		starSparks.Color = ColorSequence.new(Color3.new(1, 1, 1), theme.secondaryColor)
		starSparks.LightEmission = 1
		starSparks.Brightness = 4.2
		starSparks.Squash = NumberSequence.new(1.9)
		starSparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.55 * s),
			NumberSequenceKeypoint.new(1.0, 0.05 * s),
		})
		starSparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.0),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		starSparks.Speed = NumberRange.new(18 * s, 34 * s)
		starSparks.SpreadAngle = Vector2.new(28, 28)
		starSparks.Lifetime = NumberRange.new(0.20, 0.34)
		starSparks.RotSpeed = NumberRange.new(-320, 320)
		starSparks.EmissionDirection = Enum.NormalId.Front
		starSparks.Drag = 4.0
		starSparks.Parent = emitterPart
		starSparks:Emit(if perf then 5 else 8)

		local darkWisps = Instance.new("ParticleEmitter")
		darkWisps.Texture = SMOKE_TEXTURE
		darkWisps.Color = ColorSequence.new(theme.darkOutlineColor)
		darkWisps.LightEmission = 0
		darkWisps.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.85 * s),
			NumberSequenceKeypoint.new(1.0, 1.85 * s),
		})
		darkWisps.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.38),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		darkWisps.Speed = NumberRange.new(8 * s, 16 * s)
		darkWisps.SpreadAngle = Vector2.new(35, 35)
		darkWisps.Lifetime = NumberRange.new(0.24, 0.38)
		darkWisps.RotSpeed = NumberRange.new(-160, 160)
		darkWisps.Drag = 5.0
		darkWisps.Parent = emitterPart
		darkWisps:Emit(if perf then 2 else 4)
	end
end

-- =========================================================================
-- 3. PUNCH WITH WIND (Socos/Chutes + Rastro de Vento curvo)
-- =========================================================================

function CombatVFX.PunchWithWind(cframe: CFrame, direction: Vector3, colorTheme: ColorTheme?, isHeavy: boolean?)
	local theme = resolveTheme(colorTheme)
	local heavy = isHeavy == true
	local mult = if heavy then 1.5 else 1.0
	local perf = AnimeVFX.IsPerformanceMode()

	local dir = if direction.Magnitude > 1e-3 then direction.Unit else cframe.LookVector
	local pos = cframe.Position
	local orientedCF = safeLookAt(pos, pos + dir)

	local rootFolder = getVFXFolder()
	local fxModel = Instance.new("Model")
	fxModel.Name = "PunchWithWind"
	fxModel.Parent = rootFolder
	Debris:AddItem(fxModel, if heavy then 0.48 else 0.36)

	-- (a) IMPACTO DE SOCO (Punch):
	-- Flash estrelado central em camadas (estrela brilhante + disco branco/cor + halo de tinta escura)
	local discFlash = makeVfxPart(
		fxModel,
		"PunchFlashDisc",
		Vector3.new(0.7 * mult, 0.7 * mult, 0.2),
		orientedCF,
		Color3.new(1, 1, 1),
		Enum.Material.Neon,
		0.05
	)
	local darkHalo = makeVfxPart(
		fxModel,
		"PunchInkHalo",
		Vector3.new(0.95 * mult, 0.95 * mult, 0.14),
		orientedCF * CFrame.new(0, 0, 0.08),
		theme.darkOutlineColor,
		Enum.Material.SmoothPlastic,
		0.24
	)

	TweenService:Create(discFlash, TweenInfo.new(0.055, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
		Size = Vector3.new(3.6 * mult, 3.6 * mult, 0.32 * mult),
	}):Play()
	TweenService:Create(darkHalo, TweenInfo.new(0.06, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
		Size = Vector3.new(4.3 * mult, 4.3 * mult, 0.20 * mult),
	}):Play()
	task.delay(0.055, function()
		if discFlash.Parent then
			TweenService:Create(discFlash, TweenInfo.new(0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.1, 0.1, 0.1),
				Transparency = 1,
			}):Play()
		end
		if darkHalo.Parent then
			TweenService:Create(darkHalo, TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Size = Vector3.new(5.2 * mult, 5.2 * mult, 0.08),
				Transparency = 1,
			}):Play()
		end
	end)

	-- Cruz estrelada brilhante rotacionando no impacto
	for starIdx = 1, 2 do
		local starBar = makeVfxPart(
			fxModel,
			"FlashStar_" .. tostring(starIdx),
			Vector3.new(0.24 * mult, 2.2 * mult, 0.24 * mult),
			orientedCF * CFrame.Angles(0, 0, math.rad(starIdx * 90 - 45)),
			theme.primaryColor,
			Enum.Material.Neon,
			0.05
		)
		TweenService:Create(starBar, TweenInfo.new(0.055, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.32 * mult, 5.0 * mult, 0.32 * mult),
		}):Play()
		task.delay(0.055, function()
			if starBar.Parent then
				TweenService:Create(starBar, TweenInfo.new(0.13, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Transparency = 1,
					Size = Vector3.new(0.04, 5.8 * mult, 0.04),
				}):Play()
			end
		end)
	end

	-- 6 a 12 linhas radiais escuras/pretas pontudas de impacto de anime
	local inkSpikeCount = if heavy then (if perf then 8 else 11) else (if perf then 6 else 8)
	local rng = Random.new(math.floor(os.clock() * 1000))
	for i = 1, inkSpikeCount do
		local theta = ((i - 1) / inkSpikeCount) * math.pi * 2 + rng:NextNumber(-0.18, 0.18)
		local radOut = (orientedCF.RightVector * math.cos(theta) + orientedCF.UpVector * math.sin(theta)).Unit
		local spikeDir = (radOut * 0.88 + dir * 0.45).Unit
		local sLen0 = 0.85 * mult
		local sLen1 = rng:NextNumber(2.8, 4.4) * mult
		local pStart = pos + spikeDir * (0.4 * mult)
		local pEnd = pos + spikeDir * (2.6 * mult)
		local spikeRot = safeLookAt(Vector3.zero, spikeDir).Rotation

		local inkSpike = makeVfxWedge(
			fxModel,
			"InkImpactLine_" .. tostring(i),
			Vector3.new(0.12 * mult, 0.24 * mult, sLen0),
			CFrame.new(pStart) * spikeRot,
			theme.darkOutlineColor,
			Enum.Material.SmoothPlastic,
			0.12
		)
		TweenService:Create(inkSpike, TweenInfo.new(0.06, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(pEnd) * spikeRot,
			Size = Vector3.new(0.08 * mult, 0.34 * mult, sLen1),
		}):Play()
		task.delay(0.06, function()
			if inkSpike.Parent then
				TweenService:Create(inkSpike, TweenInfo.new(0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					CFrame = CFrame.new(pEnd + spikeDir * (1.4 * mult)) * spikeRot,
					Size = Vector3.new(0.02, 0.04, sLen1 * 1.15),
					Transparency = 1,
				}):Play()
			end
		end)
	end

	-- Faíscas brilhantes + 3 a 5 gotículas de ar / detritos voando para fora
	local sparkAnchor = makeVfxPart(fxModel, "PunchSparks", Vector3.new(0.2, 0.2, 0.2), orientedCF, theme.primaryColor, Enum.Material.SmoothPlastic, 1)
	local spEmit = Instance.new("ParticleEmitter")
	spEmit.Texture = SPARK_TEXTURE
	spEmit.Color = ColorSequence.new(Color3.new(1, 1, 1), theme.primaryColor)
	spEmit.LightEmission = 1
	spEmit.Brightness = 3.6
	spEmit.Squash = NumberSequence.new(1.6)
	spEmit.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.38 * mult),
		NumberSequenceKeypoint.new(1.0, 0.04),
	})
	spEmit.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.0),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	spEmit.Speed = NumberRange.new(14 * mult, 28 * mult)
	spEmit.SpreadAngle = Vector2.new(65, 65)
	spEmit.Lifetime = NumberRange.new(0.14, 0.26)
	spEmit.Drag = 4.5
	spEmit.Parent = sparkAnchor
	spEmit:Emit(if heavy then 10 else 6)

	local dropletCount = if heavy then 5 else 4
	for d = 1, dropletCount do
		local da = rng:NextNumber(0, math.pi * 2)
		local rVec = (orientedCF.RightVector * math.cos(da) + orientedCF.UpVector * math.sin(da)).Unit
		local dDir = (rVec * 0.78 + dir * 0.62).Unit
		local drop = makeVfxWedge(
			fxModel,
			"AirDroplet_" .. tostring(d),
			Vector3.new(0.16 * mult, 0.16 * mult, 0.55 * mult),
			safeLookAt(pos, pos + dDir),
			Color3.fromRGB(235, 246, 255),
			Enum.Material.Neon,
			0.25
		)
		local outPos = pos + dDir * rng:NextNumber(3.4 * mult, 5.8 * mult)
		TweenService:Create(drop, TweenInfo.new(0.22, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			CFrame = safeLookAt(outPos, outPos + dDir),
			Size = Vector3.new(0.04, 0.04, 0.25),
			Transparency = 1,
		}):Play()
	end

	-- (b) RASTRO DE VENTO (Mini Wind Slash): ~52% do RegularSlash, translúcido e curvado na direção do golpe
	local windRoll = rng:NextNumber(-42, 42)
	local windCF = orientedCF * CFrame.Angles(0, 0, math.rad(windRoll))
	local windCarrier = makeVfxPart(fxModel, "MiniWindSlash", Vector3.new(0.2, 0.2, 0.2), windCF * CFrame.new(0, 0, 1.2 * mult), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	local windRadius = 2.4 * mult
	spawnBeamCrescentLayer(windCarrier, "WindRibbon", windRadius, 142, 0.85 * mult, 0.04, 0.96, Color3.fromRGB(245, 252, 255), theme.secondaryColor, 1, 2.4, 0.36, 0.14, 0.22)
	spawnBeamCrescentLayer(windCarrier, "WindEdgeInk", windRadius * 0.86, 134, 0.52 * mult, 0.03, 0.94, theme.darkOutlineColor, theme.darkOutlineColor, 0, 1.0, 0.58, -0.06, 0.22)
	TweenService:Create(windCarrier, TweenInfo.new(0.20, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
		CFrame = windCF * CFrame.new(0, 0, -2.4 * mult) * CFrame.Angles(0, math.rad(22), 0),
	}):Play()

	-- Anel de onda de choque cônico para frente quando isHeavy = true (5º M1)
	if heavy then
		local coneCF = orientedCF * CFrame.Angles(math.rad(90), 0, 0)
		spawnAnimeRing(fxModel, "HeavyConePrimary", coneCF * CFrame.new(0, -1.2, 0), 0.7, 5.2, 0.55, 0.9, theme.primaryColor, 1, Enum.Material.Neon, 0.08, 0.25, 14)
		spawnAnimeRing(fxModel, "HeavyConeInk", coneCF * CFrame.new(0, -0.8, 0), 0.9, 5.9, 0.65, 0.4, theme.darkOutlineColor, 0, Enum.Material.SmoothPlastic, 0.26, 0.27, 14)
		local coneAdvCF = coneCF * CFrame.new(0, -3.4, 0)
		local forwardRing = makeVfxPart(fxModel, "ConeFlashTip", Vector3.new(1.2, 1.2, 0.2), orientedCF * CFrame.new(0, 0, -1.5), Color3.new(1, 1, 1), Enum.Material.Neon, 0.18)
		local _keepCone = coneAdvCF
		TweenService:Create(forwardRing, TweenInfo.new(0.18, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			CFrame = orientedCF * CFrame.new(0, 0, -4.4),
			Size = Vector3.new(4.8, 4.8, 0.08),
			Transparency = 1,
		}):Play()
	end
end

-- =========================================================================
-- 4. GROUND IMPACT (Colisão de knockback com chão ou parede via surfaceNormal)
-- =========================================================================

function CombatVFX.GroundImpact(
	hitPosition: Vector3,
	surfaceNormal: Vector3,
	material: Enum.Material?,
	colorTheme: ColorTheme?,
	intensity: number?,
	surfaceColor: Color3?
)
	local theme = resolveTheme(colorTheme)
	local inten = math.clamp(intensity or 1.0, 0.6, 2.2)
	local n, tangU, tangV = makeSurfaceBasis(surfaceNormal)
	local surfMat = material or Enum.Material.Slate
	local surfCol = surfaceColor or Color3.fromRGB(108, 112, 122)
	local perf = AnimeVFX.IsPerformanceMode()

	local rootFolder = getVFXFolder()
	local fxModel = Instance.new("Model")
	fxModel.Name = "GroundImpact"
	fxModel.Parent = rootFolder
	Debris:AddItem(fxModel, 3.4)

	local surfCF = CFrame.lookAt(hitPosition + n * 0.14, hitPosition + n * 0.14 + tangU, n)

	-- 1. Flash rápido + silhueta escura no ponto de impacto
	local flashPart = makeVfxPart(fxModel, "ImpactFlash", Vector3.new(1.8 * inten, 0.35, 1.8 * inten), surfCF, Color3.new(1, 1, 1), Enum.Material.Neon, 0.05)
	local inkFlash = makeVfxPart(fxModel, "ImpactInkSplash", Vector3.new(2.2 * inten, 0.2, 2.2 * inten), surfCF * CFrame.new(0, -0.05, 0), theme.darkOutlineColor, Enum.Material.SmoothPlastic, 0.2)
	TweenService:Create(flashPart, TweenInfo.new(0.06, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
		Size = Vector3.new(7.5 * inten, 0.25, 7.5 * inten),
	}):Play()
	TweenService:Create(inkFlash, TweenInfo.new(0.07, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
		Size = Vector3.new(9.2 * inten, 0.15, 9.2 * inten),
	}):Play()
	task.delay(0.065, function()
		if flashPart.Parent then
			TweenService:Create(flashPart, TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Transparency = 1,
				Size = Vector3.new(9.5 * inten, 0.05, 9.5 * inten),
			}):Play()
		end
		if inkFlash.Parent then
			TweenService:Create(inkFlash, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Transparency = 1,
				Size = Vector3.new(11.0 * inten, 0.05, 11.0 * inten),
			}):Play()
		end
	end)

	-- 2. Anel de onda de choque rente à superfície (luminoso + contorno escuro)
	spawnAnimeRing(fxModel, "SurfShockBright", surfCF, 1.2 * inten, 11.5 * inten, 0.85 * inten, 0.35 * inten, theme.primaryColor, 1, Enum.Material.Neon, 0.08, 0.30, if perf then 12 else 18)
	spawnAnimeRing(fxModel, "SurfShockInk", surfCF * CFrame.new(0, -0.04, 0), 1.4 * inten, 12.6 * inten, 0.95 * inten, 0.22 * inten, theme.darkOutlineColor, 0, Enum.Material.SmoothPlastic, 0.24, 0.33, if perf then 12 else 16)

	-- 3. Nuvem radial de poeira/fumaça estilizada alinhada à superfície (ParticleEmitter em anel)
	local dustCount = if perf then 6 else 10
	for i = 1, dustCount do
		local ang = ((i - 1) / dustCount) * math.pi * 2
		local tanDir = (tangU * math.cos(ang) + tangV * math.sin(ang)).Unit
		local dPos = hitPosition + tanDir * (2.0 * inten) + n * 0.25
		local emitterHost = makeVfxPart(fxModel, "DustRingNode_" .. tostring(i), Vector3.new(0.2, 0.2, 0.2), safeLookAt(dPos, dPos + (tanDir * 0.85 + n * 0.32).Unit), surfCol, Enum.Material.SmoothPlastic, 1)
		local pEmit = Instance.new("ParticleEmitter")
		pEmit.Texture = SMOKE_TEXTURE
		pEmit.Color = ColorSequence.new(surfCol, Color3.fromRGB(225, 224, 228))
		pEmit.LightEmission = 0.05
		pEmit.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1.8 * inten),
			NumberSequenceKeypoint.new(0.5, 3.4 * inten),
			NumberSequenceKeypoint.new(1.0, 5.2 * inten),
		})
		pEmit.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.28),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		pEmit.Speed = NumberRange.new(8 * inten, 16 * inten)
		pEmit.SpreadAngle = Vector2.new(25, 20)
		pEmit.Lifetime = NumberRange.new(0.42, 0.72)
		pEmit.EmissionDirection = Enum.NormalId.Front
		pEmit.Drag = 4.2
		pEmit.RotSpeed = NumberRange.new(-90, 90)
		pEmit.Parent = emitterHost
		pEmit:Emit(2)
	end

	-- 4. Linhas radiais de impacto de anime rente ao plano atingido
	local rng = Random.new(math.floor(os.clock() * 1000) + 17)
	local lineCount = if perf then 6 else 9
	for i = 1, lineCount do
		local a = ((i - 1) / lineCount) * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local tanDir = (tangU * math.cos(a) + tangV * math.sin(a)).Unit
		local spikeDir = (tanDir * 0.92 + n * 0.25).Unit
		local sStart = hitPosition + spikeDir * (0.8 * inten) + n * 0.15
		local sMid = hitPosition + spikeDir * (4.2 * inten) + n * 0.3
		local line = makeVfxWedge(fxModel, "ImpactRay_" .. tostring(i), Vector3.new(0.16 * inten, 0.34 * inten, 1.6 * inten), safeLookAt(sStart, sStart + spikeDir), theme.darkOutlineColor, Enum.Material.SmoothPlastic, 0.12)
		TweenService:Create(line, TweenInfo.new(0.07, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			CFrame = safeLookAt(sMid, sMid + spikeDir),
			Size = Vector3.new(0.10 * inten, 0.46 * inten, 5.2 * inten),
		}):Play()
		task.delay(0.07, function()
			if line.Parent then
				TweenService:Create(line, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					CFrame = safeLookAt(sMid + spikeDir * (2.5 * inten), sMid + spikeDir * (3.5 * inten)),
					Transparency = 1,
					Size = Vector3.new(0.03, 0.05, 5.6 * inten),
				}):Play()
			end
		end)
	end

	-- 5. Rachadura radial escura temporária com SurfaceGui (fade out após ~2.6s)
	local crackPad = makeVfxPart(
		fxModel,
		"ImpactCrackDecal",
		Vector3.new(13.0 * inten, 0.06, 13.0 * inten),
		surfCF * CFrame.new(0, -0.08, 0),
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic,
		1
	)
	local crackGui = Instance.new("SurfaceGui")
	crackGui.Face = Enum.NormalId.Top
	crackGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	crackGui.PixelsPerStud = 24
	crackGui.AlwaysOnTop = false
	crackGui.Parent = crackPad

	local crackRays: { Frame } = {}
	for r = 1, 8 do
		local angDeg = (r / 8) * 360 + rng:NextNumber(-14, 14)
		local ray = Instance.new("Frame")
		ray.AnchorPoint = Vector2.new(0, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.fromScale(rng:NextNumber(0.32, 0.48), rng:NextNumber(0.025, 0.048))
		ray.Rotation = angDeg
		ray.BackgroundColor3 = theme.darkOutlineColor
		ray.BackgroundTransparency = 0.08
		ray.BorderSizePixel = 0
		ray.Parent = crackGui
		table.insert(crackRays, ray)

		-- Fio brilhante fino de impacto na base de cada fissura
		local ember = Instance.new("Frame")
		ember.AnchorPoint = Vector2.new(0, 0.5)
		ember.Position = UDim2.fromScale(0, 0.5)
		ember.Size = UDim2.fromScale(0.65, 0.35)
		ember.BackgroundColor3 = theme.primaryColor
		ember.BackgroundTransparency = 0.25
		ember.BorderSizePixel = 0
		ember.Parent = ray
		TweenService:Create(ember, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			BackgroundTransparency = 1,
		}):Play()
	end
	task.delay(1.75, function()
		for _, r in crackRays do
			if r.Parent then
				TweenService:Create(r, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					BackgroundTransparency = 1,
				}):Play()
			end
		end
	end)

	-- 6. Cratera física temporária de pedras em anel com material/cor da superfície atingida
	local craterRocks = if perf then 7 else 10
	local craterRadius = 4.6 * inten
	for i = 1, craterRocks do
		local a = ((i - 1) / craterRocks) * math.pi * 2 + rng:NextNumber(-0.18, 0.18)
		local r = craterRadius * rng:NextNumber(0.72, 1.08)
		local radial = tangU * math.cos(a) + tangV * math.sin(a)
		local rockPos = hitPosition + radial * r - n * 0.45
		local rSize = Vector3.new(rng:NextNumber(1.1, 2.0) * inten, rng:NextNumber(0.85, 1.45) * inten, rng:NextNumber(1.3, 2.2) * inten)
		local lookIn = CFrame.lookAt(rockPos, hitPosition, n).Rotation * CFrame.Angles(math.rad(-rng:NextNumber(32, 54)), 0, math.rad(rng:NextNumber(-14, 14)))
		local wedge = makeVfxWedge(fxModel, "CraterRock_" .. tostring(i), rSize, CFrame.new(rockPos - n * 0.8) * lookIn, surfCol, surfMat, 0)
		TweenService:Create(wedge, TweenInfo.new(0.08, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			CFrame = CFrame.new(rockPos + n * (0.45 * inten)) * lookIn,
		}):Play()
		task.delay(2.05, function()
			if wedge.Parent then
				TweenService:Create(wedge, TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					CFrame = CFrame.new(rockPos - n * 1.1) * lookIn,
					Transparency = 1,
				}):Play()
			end
		end)
	end

	-- 7. 6 a 12 detritos/pedras arremessados com simulação física leve (~2.5s) usando cor & material do chão/parede
	local debrisCount = if perf then 6 else 10
	local rp = getRayParams()
	type DebrisRock = {
		Part: Part,
		Pos: Vector3,
		Vel: Vector3,
		RotVel: Vector3,
		Bounced: boolean,
	}
	local chunks: { DebrisRock } = {}
	for d = 1, debrisCount do
		local a = rng:NextNumber(0, math.pi * 2)
		local tangent = (tangU * math.cos(a) + tangV * math.sin(a)).Unit
		local launchVel = (tangent * rng:NextNumber(12, 26) + n * rng:NextNumber(18, 36)) * inten
		local sz = Vector3.new(rng:NextNumber(0.45, 0.95), rng:NextNumber(0.35, 0.78), rng:NextNumber(0.48, 0.98)) * inten
		local startPos = hitPosition + tangent * rng:NextNumber(0.8, 2.4) + n * 0.4
		local rockPart = makeVfxPart(
			fxModel,
			"FlyingDebris_" .. tostring(d),
			sz,
			CFrame.new(startPos) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0),
			surfCol,
			surfMat,
			0
		)
		table.insert(chunks, {
			Part = rockPart,
			Pos = startPos,
			Vel = launchVel,
			RotVel = Vector3.new(rng:NextNumber(-9, 9), rng:NextNumber(-9, 9), rng:NextNumber(-9, 9)),
			Bounced = false,
		})
	end

	task.spawn(function()
		local elapsed = 0
		local maxLife = 2.45
		local prevClock = os.clock()
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local now = os.clock()
			local dt = math.min(now - prevClock, 0.05)
			prevClock = now
			elapsed += dt
			if elapsed >= maxLife or not fxModel.Parent then
				conn:Disconnect()
				return
			end
			local alphaFade = if elapsed > 1.85 then math.clamp((elapsed - 1.85) / (maxLife - 1.85), 0, 1) else 0
			for _, c in chunks do
				if c.Part.Parent then
					c.Vel += Vector3.new(0, -68 * dt, 0)
					local nextPos = c.Pos + c.Vel * dt
					if not c.Bounced and c.Vel.Y < -2 then
						local hit = Workspace:Raycast(c.Pos, nextPos - c.Pos + Vector3.new(0, -0.4, 0), rp)
						if hit and hit.Instance.CanCollide then
							c.Bounced = true
							nextPos = hit.Position + hit.Normal * (c.Part.Size.Y * 0.45)
							c.Vel = c.Vel - hit.Normal * (1.35 * c.Vel:Dot(hit.Normal))
							c.Vel = Vector3.new(c.Vel.X * 0.55, math.max(4, c.Vel.Y), c.Vel.Z * 0.55)
						end
					elseif c.Bounced then
						c.Vel = Vector3.new(c.Vel.X * (1 - 2.4 * dt), c.Vel.Y, c.Vel.Z * (1 - 2.4 * dt))
					end
					c.Pos = nextPos
					c.Part.CFrame = CFrame.new(c.Pos) * (c.Part.CFrame.Rotation * CFrame.Angles(c.RotVel.X * dt, c.RotVel.Y * dt, c.RotVel.Z * dt))
					c.Part.Transparency = alphaFade
				end
			end
		end)
	end)
end

-- =========================================================================
-- 5. DASH VFX (Anel duplo perpendicular + Speed Lines + Trails nos braços/torso)
-- =========================================================================

function CombatVFX.DashVFX(rootPart: BasePart, moveDirection: Vector3, colorTheme: ColorTheme?)
	if not rootPart or not rootPart.Parent then
		return
	end
	local theme = resolveTheme(colorTheme)
	local perf = AnimeVFX.IsPerformanceMode()

	local flatDir = Vector3.new(moveDirection.X, moveDirection.Y * 0.35, moveDirection.Z)
	local dir = if flatDir.Magnitude > 1e-3 then flatDir.Unit else rootPart.CFrame.LookVector
	local oppDir = -dir
	local spawnCenter = rootPart.Position - dir * 1.1

	local rootFolder = getVFXFolder()
	local fxModel = Instance.new("Model")
	fxModel.Name = "DashVFX"
	fxModel.Parent = rootFolder
	Debris:AddItem(fxModel, 0.55)

	-- Anel duplo perpendicular à direção do movimento (branco/brilhante fino + contorno escuro sutil)
	local ringBaseCF = safeLookAt(spawnCenter, spawnCenter + dir) * CFrame.Angles(math.rad(90), 0, 0)
	spawnAnimeRing(fxModel, "DashRingBright", ringBaseCF, 0.85, 5.4, 0.32, 0.22, Color3.new(1, 1, 1), 1, Enum.Material.Neon, 0.08, 0.22, if perf then 10 else 14)
	spawnAnimeRing(fxModel, "DashRingInk", ringBaseCF * CFrame.new(0, 0.08, 0), 1.05, 6.0, 0.38, 0.16, theme.darkOutlineColor, 0, Enum.Material.SmoothPlastic, 0.32, 0.24, if perf then 10 else 14)

	-- Segundo pulso menor de vento logo à frente do ponto de partida
	spawnAnimeRing(fxModel, "DashRingAccent", ringBaseCF * CFrame.new(0, -1.6, 0), 0.55, 3.8, 0.24, 0.18, theme.primaryColor, 1, Enum.Material.Neon, 0.15, 0.18, 12)

	-- 8 a 14 linhas de velocidade (speed lines / riscos finos) disparando na direção oposta ao dash
	local streakCount = if perf then 8 else 12
	local perpCF = safeLookAt(spawnCenter, spawnCenter + oppDir)
	local rng = Random.new(math.floor(os.clock() * 1000) + 31)
	for i = 1, streakCount do
		local a = ((i - 1) / streakCount) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local radR = rng:NextNumber(1.1, 3.2)
		local off = (perpCF.RightVector * math.cos(a) + perpCF.UpVector * math.sin(a)) * radR
		local startPos = spawnCenter + off
		local isInk = (i % 4 == 0)
		local streakColor = if isInk
			then theme.darkOutlineColor
			elseif (i % 2 == 0) then Color3.new(1, 1, 1)
			else theme.secondaryColor

		local streak = makeVfxPart(
			fxModel,
			"DashStreak_" .. tostring(i),
			Vector3.new(0.08, 0.08, rng:NextNumber(1.2, 2.2)),
			safeLookAt(startPos, startPos + oppDir),
			streakColor,
			if isInk then Enum.Material.SmoothPlastic else Enum.Material.Neon,
			if isInk then 0.30 else 0.12
		)
		local endPos = startPos + oppDir * rng:NextNumber(7.5, 13.5)
		TweenService:Create(streak, TweenInfo.new(0.18, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			CFrame = safeLookAt(endPos, endPos + oppDir),
			Size = Vector3.new(0.02, 0.02, rng:NextNumber(4.5, 7.5)),
			Transparency = 1,
		}):Play()
	end

	-- Trails temporários no torso e braços durante o dash
	local char = rootPart.Parent
	if char and char:IsA("Model") then
		local limbNames = { "UpperTorso", "LeftLowerArm", "RightLowerArm" }
		local trailColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.35, theme.primaryColor),
			ColorSequenceKeypoint.new(1.0, theme.darkOutlineColor),
		})
		for _, limbName in limbNames do
			local limb = char:FindFirstChild(limbName)
			if limb and limb:IsA("BasePart") then
				local halfY = math.max(0.35, limb.Size.Y * 0.42)
				local a0 = Instance.new("Attachment")
				a0.Name = "DashTrailA0"
				a0.Position = Vector3.new(0, halfY, 0)
				a0.Parent = limb

				local a1 = Instance.new("Attachment")
				a1.Name = "DashTrailA1"
				a1.Position = Vector3.new(0, -halfY, 0)
				a1.Parent = limb

				local tr = Instance.new("Trail")
				tr.Name = "DashTempTrail"
				tr.Attachment0 = a0
				tr.Attachment1 = a1
				tr.Color = trailColor
				tr.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.18),
					NumberSequenceKeypoint.new(1.0, 1.0),
				})
				tr.LightEmission = 1
				tr.Brightness = 2.6
				tr.Lifetime = 0.22
				tr.MinLength = 0.08
				tr.WidthScale = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 1.0),
					NumberSequenceKeypoint.new(1.0, 0.05),
				})
				tr.Parent = limb

				task.delay(0.32, function()
					if tr.Parent then
						tr.Enabled = false
					end
				end)
				Debris:AddItem(tr, 0.58)
				Debris:AddItem(a0, 0.60)
				Debris:AddItem(a1, 0.60)
			end
		end
	end
end

-- =========================================================================
-- 6. CRITICAL VFX ("Default" e "BlackFlash" / Fulgor Negro do Yuji)
-- =========================================================================

local function spawnZigZagBolt(parent: Instance, origin: Vector3, dir: Vector3, maxLen: number, thickness: number, color: Color3, isGlowing: boolean, duration: number, rng: Random)
	local _, tangU, tangV = makeSurfaceBasis(dir)
	local segs = 4
	local curPos = origin
	local stepLen = maxLen / segs

	for s = 1, segs do
		local jitter = if s < segs
			then (tangU * rng:NextNumber(-1.35, 1.35) + tangV * rng:NextNumber(-1.35, 1.35))
			else Vector3.zero
		local nextPos = origin + dir * (stepLen * s) + jitter
		local segDelta = nextPos - curPos
		local segLen = math.max(0.1, segDelta.Magnitude)
		local segMid = (curPos + nextPos) * 0.5
		local seg = makeVfxPart(
			parent,
			"ZigZag_" .. tostring(s),
			Vector3.new(thickness * 0.4, thickness * 0.4, segLen + 0.08),
			safeLookAt(segMid, nextPos),
			color,
			if isGlowing then Enum.Material.Neon else Enum.Material.SmoothPlastic,
			0.02
		)
		TweenService:Create(seg, TweenInfo.new(0.045, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			Size = Vector3.new(thickness, thickness, segLen + 0.14),
		}):Play()
		task.delay(0.05 + s * 0.018, function()
			if seg.Parent then
				TweenService:Create(seg, TweenInfo.new(math.max(0.06, duration - 0.06), Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Size = Vector3.new(0.02, 0.02, segLen * 1.1),
					Transparency = 1,
				}):Play()
			end
		end)
		curPos = nextPos
	end
end

local function triggerBlackFlashImpactFrame(duration: number)
	local cc = Lighting:FindFirstChild("AnimeColorCorrection") :: ColorCorrectionEffect?
	local bloom = Lighting:FindFirstChild("AnimeBloom") :: BloomEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "BlackFlashImpactCC"
		cc.Parent = Lighting
		Debris:AddItem(cc, duration + 0.35)
	end
	local targetCC = cc :: ColorCorrectionEffect

	localBfToken += 1
	local myToken = localBfToken

	targetCC.Brightness = -0.22
	targetCC.Contrast = 2.0
	targetCC.Saturation = -0.92
	targetCC.TintColor = Color3.fromRGB(255, 42, 68)
	if bloom then
		bloom.Intensity = 1.15
	end
	AnimeVFX.FlashSpeedLines(Color3.fromRGB(255, 24, 52), duration + 0.10, 0.92)

	task.delay(duration, function()
		if localBfToken ~= myToken then
			return
		end
		TweenService:Create(targetCC, TweenInfo.new(0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Brightness = 0.02,
			Contrast = 0.08,
			Saturation = 0.15,
			TintColor = Color3.fromRGB(255, 255, 255),
		}):Play()
		if bloom then
			TweenService:Create(bloom, TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
				Intensity = 0.35,
			}):Play()
		end
	end)
end

function CombatVFX.CriticalVFX(
	hitPosition: Vector3,
	colorTheme: ColorTheme?,
	variant: CriticalVariant?,
	attackerModel: Model?,
	targetModel: Model?
)
	local var: CriticalVariant = variant or "Default"
	local isBlackFlash = (var == "BlackFlash")
	local theme = if isBlackFlash then BLACK_FLASH_THEME else resolveTheme(colorTheme)
	local perf = AnimeVFX.IsPerformanceMode()

	local rootFolder = getVFXFolder()
	local fxModel = Instance.new("Model")
	fxModel.Name = if isBlackFlash then "CriticalVFX_BlackFlash" else "CriticalVFX_Default"
	fxModel.Parent = rootFolder
	Debris:AddItem(fxModel, if isBlackFlash then 0.65 else 0.42)

	local rng = Random.new(math.floor(os.clock() * 1000) + 73)

	if isBlackFlash then
		-- 1. Núcleo preto absoluto com borda vermelho-carmesim neon
		local voidCore = makeVfxPart(fxModel, "BlackFlashVoidCore", Vector3.new(1.4, 1.4, 1.4), CFrame.new(hitPosition), theme.darkOutlineColor, Enum.Material.SmoothPlastic, 0)
		voidCore.Shape = Enum.PartType.Ball
		local crimsonRim = makeVfxPart(fxModel, "BlackFlashCrimsonRim", Vector3.new(1.9, 1.9, 1.9), CFrame.new(hitPosition), theme.primaryColor, Enum.Material.Neon, 0.22)
		crimsonRim.Shape = Enum.PartType.Ball

		TweenService:Create(voidCore, TweenInfo.new(0.065, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			Size = Vector3.new(5.8, 5.8, 5.8),
		}):Play()
		TweenService:Create(crimsonRim, TweenInfo.new(0.065, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			Size = Vector3.new(7.4, 7.4, 7.4),
		}):Play()
		task.delay(0.07, function()
			if voidCore.Parent then
				TweenService:Create(voidCore, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Size = Vector3.new(10.5, 10.5, 10.5),
					Transparency = 1,
				}):Play()
			end
			if crimsonRim.Parent then
				TweenService:Create(crimsonRim, TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Size = Vector3.new(13.0, 13.0, 13.0),
					Transparency = 1,
				}):Play()
			end
		end)

		-- Cruz estrelada preta/carmesim cortando o centro do Black Flash
		local camCF = if Workspace.CurrentCamera then Workspace.CurrentCamera.CFrame else CFrame.new(hitPosition + Vector3.new(0, 0, 10))
		local bfFaceCF = safeLookAt(hitPosition, camCF.Position)
		for cs = 1, 2 do
			local bfStar = makeVfxPart(fxModel, "BFStar_" .. tostring(cs), Vector3.new(0.32, 3.2, 0.32), bfFaceCF * CFrame.Angles(0, 0, math.rad(cs * 90 - 45)), theme.primaryColor, Enum.Material.Neon, 0.05)
			TweenService:Create(bfStar, TweenInfo.new(0.06, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.42, 11.5, 0.42),
			}):Play()
			task.delay(0.06, function()
				if bfStar.Parent then
					TweenService:Create(bfStar, TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Size = Vector3.new(0.04, 14.0, 0.04),
						Transparency = 1,
					}):Play()
				end
			end)
		end

		-- 2. Anéis de distorção escuro-avermelhados em ângulos cruzados
		for r = 1, 3 do
			local rot = if r == 1
				then CFrame.Angles(math.rad(82), 0, 0)
				elseif r == 2 then CFrame.Angles(math.rad(36), math.rad(28), 0)
				else CFrame.Angles(math.rad(-42), math.rad(-24), 0)
			spawnAnimeRing(fxModel, "BFDistortCrimson_" .. tostring(r), CFrame.new(hitPosition) * rot, 1.2, 13.5, 0.95, 0.35, theme.primaryColor, 1, Enum.Material.Neon, 0.08, 0.36, if perf then 10 else 16)
			spawnAnimeRing(fxModel, "BFDistortBlack_" .. tostring(r), CFrame.new(hitPosition) * rot, 1.5, 15.2, 1.15, 0.24, theme.darkOutlineColor, 0, Enum.Material.SmoothPlastic, 0.14, 0.38, if perf then 10 else 14)
		end

		-- 3. Raios e faíscas irregulares pretos e vermelhos estalando em zigue-zague
		local boltCount = if perf then 9 else 14
		for b = 1, boltCount do
			local boltDir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.75, 0.95), rng:NextNumber(-1, 1))
			if boltDir.Magnitude < 0.05 then
				boltDir = Vector3.xAxis
			else
				boltDir = boltDir.Unit
			end
			local isCrimson = (b % 2 == 1)
			spawnZigZagBolt(
				fxModel,
				hitPosition,
				boltDir,
				rng:NextNumber(8.5, 14.5),
				if isCrimson then 0.34 else 0.42,
				if isCrimson then theme.primaryColor else theme.darkOutlineColor,
				isCrimson,
				0.34,
				rng
			)
		end

		-- Faíscas carmesim pontudas extras
		local spNode = makeVfxPart(fxModel, "BFSparks", Vector3.new(0.2, 0.2, 0.2), CFrame.new(hitPosition), theme.primaryColor, Enum.Material.SmoothPlastic, 1)
		local spEmit = Instance.new("ParticleEmitter")
		spEmit.Texture = SPARK_TEXTURE
		spEmit.Color = ColorSequence.new(theme.primaryColor, theme.darkOutlineColor)
		spEmit.LightEmission = 1
		spEmit.Brightness = 4.8
		spEmit.Squash = NumberSequence.new(2.0)
		spEmit.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.72),
			NumberSequenceKeypoint.new(1.0, 0.05),
		})
		spEmit.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.0),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		spEmit.Speed = NumberRange.new(24, 46)
		spEmit.SpreadAngle = Vector2.new(180, 180)
		spEmit.Lifetime = NumberRange.new(0.24, 0.42)
		spEmit.Drag = 3.8
		spEmit.Parent = spNode
		spEmit:Emit(if perf then 14 else 24)

		-- 4. Impact Frame local breve (~0.06s) via ColorCorrection apenas para atacante/alvo local
		local localChar = Players.LocalPlayer and Players.LocalPlayer.Character
		if (attackerModel == nil and targetModel == nil) or (localChar ~= nil and (attackerModel == localChar or targetModel == localChar)) then
			triggerBlackFlashImpactFrame(0.065)
		end
	else
		-- Versão Default: flash estrelado + dois anéis concêntricos (grosso brilhante + fino externo) + partículas pontudas
		local camCF = if Workspace.CurrentCamera then Workspace.CurrentCamera.CFrame else CFrame.new(hitPosition + Vector3.new(0, 0, 10))
		local faceCF = safeLookAt(hitPosition, camCF.Position)

		local inkBack = makeVfxPart(fxModel, "CritInkBack", Vector3.new(1.2, 1.2, 0.16), faceCF * CFrame.new(0, 0, -0.1), theme.darkOutlineColor, Enum.Material.SmoothPlastic, 0.18)
		TweenService:Create(inkBack, TweenInfo.new(0.06, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
			Size = Vector3.new(6.2, 6.2, 0.16),
		}):Play()
		task.delay(0.06, function()
			if inkBack.Parent then
				TweenService:Create(inkBack, TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Size = Vector3.new(7.4, 7.4, 0.05),
					Transparency = 1,
				}):Play()
			end
		end)

		for sIdx = 1, 2 do
			local star = makeVfxWedge(fxModel, "CritStar_" .. tostring(sIdx), Vector3.new(0.4, 2.5, 0.6), faceCF * CFrame.Angles(0, 0, math.rad(sIdx * 90)), Color3.new(1, 1, 1), Enum.Material.Neon, 0.04)
			TweenService:Create(star, TweenInfo.new(0.055, Enum.EasingStyle.Expo, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.65, 6.8, 0.85),
			}):Play()
			task.delay(0.055, function()
				if star.Parent then
					TweenService:Create(star, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
						Size = Vector3.new(0.05, 8.2, 0.1),
						Transparency = 1,
					}):Play()
				end
			end)
		end

		-- Dois anéis concêntricos nítidos (um grosso brilhante + um fino externo) com contorno escuro
		spawnAnimeRing(fxModel, "CritInnerThick", faceCF * CFrame.Angles(math.rad(90), 0, 0), 1.0, 6.6, 0.85, 0.32, theme.primaryColor, 1, Enum.Material.Neon, 0.06, 0.24, if perf then 12 else 16)
		spawnAnimeRing(fxModel, "CritOuterThin", faceCF * CFrame.Angles(math.rad(90), 0, 0), 1.2, 9.2, 0.24, 0.20, Color3.new(1, 1, 1), 1, Enum.Material.Neon, 0.10, 0.28, if perf then 12 else 18)
		spawnAnimeRing(fxModel, "CritOuterInk", faceCF * CFrame.Angles(math.rad(90), 0, 0), 1.3, 9.8, 0.36, 0.16, theme.darkOutlineColor, 0, Enum.Material.SmoothPlastic, 0.28, 0.29, if perf then 12 else 16)

		local spNode = makeVfxPart(fxModel, "CritSparks", Vector3.new(0.2, 0.2, 0.2), CFrame.new(hitPosition), theme.primaryColor, Enum.Material.SmoothPlastic, 1)
		local spEmit = Instance.new("ParticleEmitter")
		spEmit.Texture = SPARK_TEXTURE
		spEmit.Color = ColorSequence.new(Color3.new(1, 1, 1), theme.primaryColor)
		spEmit.LightEmission = 1
		spEmit.Brightness = 4.2
		spEmit.Squash = NumberSequence.new(1.85)
		spEmit.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.58),
			NumberSequenceKeypoint.new(1.0, 0.04),
		})
		spEmit.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.0),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		spEmit.Speed = NumberRange.new(18, 36)
		spEmit.SpreadAngle = Vector2.new(180, 180)
		spEmit.Lifetime = NumberRange.new(0.16, 0.30)
		spEmit.Drag = 4.2
		spEmit.Parent = spNode
		spEmit:Emit(if perf then 10 else 18)
	end
end

return CombatVFX
