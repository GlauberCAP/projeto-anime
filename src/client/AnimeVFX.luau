--!strict

-- Motor de VFX customizado estilo anime/mangá (sem partículas padrão do Roblox).
-- Usa geometria 3D afiada (Wedge, SpecialMesh, arcos segmentados), Trails, Beams,
-- contornos cel-shaded (Highlight), fragmentos de cratera, afterimages e Impact Frames.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = {}

local colorCorrection: ColorCorrectionEffect? = nil
local bloomEffect: BloomEffect? = nil
local speedLinesContainer: Frame? = nil
local speedLineStrips: { Frame } = {}
local impactToken = 0
local speedLinesToken = 0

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

local function safeLookAt(origin: Vector3, target: Vector3): CFrame
	local delta = target - origin
	if delta.Magnitude < 0.001 then
		return CFrame.new(origin)
	end
	local dir = delta.Unit
	local up = if math.abs(dir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
	return CFrame.lookAt(origin, target, up)
end

local function makeUncollidablePart(name: string, size: Vector3, color: Color3, material: Enum.Material, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- Configura iluminação e pós-processamento próprios para estética de anime vibrante
function AnimeVFX.SetupLighting()
	Lighting.Technology = Enum.Technology.Future
	Lighting.Brightness = 2.4
	Lighting.ClockTime = 15.5
	Lighting.Ambient = Color3.fromRGB(62, 66, 86)
	Lighting.OutdoorAmbient = Color3.fromRGB(92, 96, 122)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 244, 228)
	Lighting.ColorShift_Bottom = Color3.fromRGB(58, 66, 94)
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.45

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	atmo.Density = 0.24
	atmo.Offset = 0.15
	atmo.Color = Color3.fromRGB(190, 210, 245)
	atmo.Decay = Color3.fromRGB(110, 130, 165)
	atmo.Glare = 0.12
	atmo.Haze = 1.4

	local bloom = Lighting:FindFirstChild("AnimeBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "AnimeBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.45
	bloom.Size = 18
	bloom.Threshold = 1.05
	bloomEffect = bloom

	local cc = Lighting:FindFirstChild("AnimeColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "AnimeColorCorrection"
		cc.Parent = Lighting
	end
	cc.Brightness = 0.02
	cc.Contrast = 0.14
	cc.Saturation = 0.18
	cc.TintColor = Color3.fromRGB(255, 255, 255)
	colorCorrection = cc
end

-- Registra camada de linhas radiais de velocidade estilo mangá na HUD
function AnimeVFX.RegisterScreenGui(screenGui: ScreenGui)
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

	local lineCount = 28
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
	speedLinesToken += 1
	local myToken = speedLinesToken
	local alphaBase = math.clamp(1 - (intensity or 0.7), 0.1, 0.85)

	speedLinesContainer.Visible = true
	for idx, strip in speedLineStrips do
		strip.BackgroundColor3 = color
		strip.BackgroundTransparency = alphaBase + ((idx % 3) * 0.08)
	end

	task.spawn(function()
		local start = os.clock()
		while os.clock() - start < duration and speedLinesToken == myToken and speedLinesContainer do
			for idx, strip in speedLineStrips do
				local angle = ((idx - 1) / #speedLineStrips) * math.pi * 2 + (math.random() - 0.5) * 0.04
				local dist = 0.48 + math.random() * 0.14
				strip.Position = UDim2.fromScale(0.5 + math.cos(angle) * dist, 0.5 + math.sin(angle) * dist)
				strip.Rotation = math.deg(angle) + 90
			end
			task.wait(0.03)
		end
		if speedLinesToken == myToken and speedLinesContainer then
			speedLinesContainer.Visible = false
		end
	end)
end

-- Impact Frame estilo anime/mangá (contraste alto + linhas radiais + tint dramático por milissegundos)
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
function AnimeVFX.AttachCelOutline(character: Model, outlineColor: Color3?, transparency: number?)
	local existing = character:FindFirstChild("AnimeCelOutline")
	if existing and existing:IsA("Highlight") then
		existing.OutlineColor = outlineColor or Color3.fromRGB(14, 12, 20)
		existing.OutlineTransparency = transparency or 0.35
		return existing
	end

	local hl = Instance.new("Highlight")
	hl.Name = "AnimeCelOutline"
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.FillTransparency = 1
	hl.OutlineColor = outlineColor or Color3.fromRGB(14, 12, 20)
	hl.OutlineTransparency = transparency or 0.35
	hl.Adornee = character
	hl.Parent = character
	return hl
end

-- Flash luminoso no contorno e corpo do alvo ao acertar golpe
function AnimeVFX.FlashCharacterRim(character: Model, color: Color3, duration: number)
	local flash = Instance.new("Highlight")
	flash.Name = "AnimeHitFlash"
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.FillColor = color
	flash.FillTransparency = 0.45
	flash.OutlineColor = Color3.fromRGB(255, 255, 255)
	flash.OutlineTransparency = 0.1
	flash.Adornee = character
	flash.Parent = character

	TweenService:Create(
		flash,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ FillTransparency = 1, OutlineTransparency = 1 }
	):Play()
	Debris:AddItem(flash, duration + 0.02)
end

-- Rastro de movimento contínuo (Trail) preso a um membro (punho, pé, joelho)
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

-- Arco de corte/impacto estilo anime: lâmina curva afiada nas pontas com núcleo branco e borda colorida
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
	local folder = makeVFXFolder()
	local segCount = 10
	local halfArc = math.rad(arcDegrees * 0.5)
	local spinRad = math.rad(spinDegrees or 26)

	local outerSegs: { Part } = {}
	local coreSegs: { Part } = {}

	for i = 1, segCount do
		local outer = makeUncollidablePart("SlashOuter", Vector3.new(0.1, 0.1, 0.1), colorOuter, Enum.Material.Neon, 0.15)
		outer.Parent = folder
		table.insert(outerSegs, outer)

		local core = makeUncollidablePart("SlashCore", Vector3.new(0.1, 0.1, 0.1), colorCore, Enum.Material.Neon, 0.05)
		core.Parent = folder
		table.insert(coreSegs, core)
	end

	local startClock = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / duration, 0, 1)
		if p >= 1 then
			conn:Disconnect()
			for _, s in outerSegs do
				s:Destroy()
			end
			for _, s in coreSegs do
				s:Destroy()
			end
			return
		end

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

			-- Ponta fina (0 nas extremidades) e larga no centro como lâmina desenhada à mão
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
	end)
end

-- Anel oco afiado segmentado (substitui cilindros planos por anéis nítidos de choque)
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

-- Explosão cel-shaded em 2 camadas + agulhas/estilhaços radiais (sem esfera simples solta)
function AnimeVFX.SpawnCelBurst(
	position: Vector3,
	startSize: number,
	endSize: number,
	colorCore: Color3,
	colorOuter: Color3,
	duration: number,
	shardCount: number?
)
	local folder = makeVFXFolder()

	local outer = makeUncollidablePart("CelBurstOuter", Vector3.new(startSize, startSize, startSize), colorOuter, Enum.Material.Neon, 0.18)
	local outerMesh = Instance.new("SpecialMesh")
	outerMesh.MeshType = Enum.MeshType.Sphere
	outerMesh.Parent = outer
	outer.CFrame = CFrame.new(position)
	outer.Parent = folder

	local inner = makeUncollidablePart("CelBurstCore", Vector3.new(startSize * 0.62, startSize * 0.62, startSize * 0.62), colorCore, Enum.Material.Neon, 0.05)
	local innerMesh = Instance.new("SpecialMesh")
	innerMesh.MeshType = Enum.MeshType.Sphere
	innerMesh.Parent = inner
	inner.CFrame = CFrame.new(position)
	inner.Parent = folder

	TweenService:Create(
		outer,
		TweenInfo.new(duration, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Size = Vector3.new(endSize, endSize, endSize), Transparency = 1 }
	):Play()
	TweenService:Create(
		inner,
		TweenInfo.new(duration * 0.78, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Size = Vector3.new(endSize * 0.72, endSize * 0.72, endSize * 0.72), Transparency = 1 }
	):Play()

	Debris:AddItem(outer, duration + 0.04)
	Debris:AddItem(inner, duration + 0.04)

	if (shardCount or 0) > 0 then
		AnimeVFX.SpawnSparkShards(position, shardCount :: number, colorCore, colorOuter, endSize * 2.2, endSize * 0.25, 0.15)
	end
end

-- Agulhas afiadas de faísca / energia voando em alta velocidade (substitui partículas padrão)
function AnimeVFX.SpawnSparkShards(
	origin: Vector3,
	count: number,
	colorCore: Color3,
	colorEdge: Color3,
	speed: number,
	scale: number,
	upwardBias: number?
)
	local folder = makeVFXFolder()
	local up = upwardBias or 0

	for i = 1, count do
		local dir = Vector3.new(math.random() - 0.5, (math.random() - 0.35) + up, math.random() - 0.5)
		if dir.Magnitude < 0.05 then
			dir = Vector3.new(0, 1, 0)
		end
		dir = dir.Unit

		local life = 0.18 + math.random() * 0.16
		local travel = speed * life * (0.7 + math.random() * 0.6)
		local len = (1.6 + math.random() * 2.2) * scale
		local thick = (0.14 + math.random() * 0.1) * scale

		local shard = makeUncollidablePart(
			"SparkShard",
			Vector3.new(thick, thick, len),
			if i % 2 == 0 then colorCore else colorEdge,
			Enum.Material.Neon,
			0.08
		)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = shard

		local startPos = origin + dir * (0.4 * scale)
		local endPos = origin + dir * travel
		shard.CFrame = safeLookAt(startPos, endPos)
		shard.Parent = folder

		TweenService:Create(
			shard,
			TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				CFrame = safeLookAt(endPos, endPos + dir),
				Size = Vector3.new(0.03, 0.03, len * 0.35),
				Transparency = 1,
			}
		):Play()
		Debris:AddItem(shard, life + 0.03)
	end
end

-- Línguas de fogo esculpidas com WedgePart (silhueta pontuda de chama de anime)
function AnimeVFX.SpawnFlameTongues(
	origin: Vector3,
	count: number,
	colorCore: Color3,
	colorOuter: Color3,
	scale: number,
	riseSpeed: number,
	spread: number
)
	local folder = makeVFXFolder()
	for i = 1, count do
		local offset = Vector3.new((math.random() - 0.5) * spread, math.random() * 0.4, (math.random() - 0.5) * spread)
		local p = origin + offset
		local life = 0.24 + math.random() * 0.16
		local isCore = (i % 3 == 0)

		local blade = makeUncollidablePart(
			"AnimeFlameTongue",
			Vector3.new(0.65 * scale, 1.85 * scale, 0.65 * scale),
			if isCore then colorCore else colorOuter,
			Enum.Material.Neon,
			if isCore then 0.1 else 0.22
		)
		local wedge = Instance.new("SpecialMesh")
		wedge.MeshType = Enum.MeshType.Wedge
		wedge.Parent = blade

		local yaw = math.random() * math.pi * 2
		local tilt = (math.random() - 0.5) * 0.45
		blade.CFrame = CFrame.new(p) * CFrame.Angles(tilt, yaw, tilt * 0.6)
		blade.Parent = folder

		local drift = Vector3.new((math.random() - 0.5) * spread * 0.8, riseSpeed * life, (math.random() - 0.5) * spread * 0.8)
		TweenService:Create(
			blade,
			TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				CFrame = blade.CFrame + drift,
				Size = Vector3.new(0.12 * scale, 2.7 * scale, 0.12 * scale),
				Transparency = 1,
			}
		):Play()
		Debris:AddItem(blade, life + 0.03)
	end
end

-- Raios angulares em zigue-zague (para Energia Amaldiçoada e Fulgor Negro)
function AnimeVFX.SpawnLightningArcs(
	origin: Vector3,
	boltCount: number,
	colorA: Color3,
	colorB: Color3,
	reach: number,
	thickness: number,
	duration: number
)
	local folder = makeVFXFolder()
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
			local bolt = makeUncollidablePart(
				"AnimeLightningBolt",
				Vector3.new(thickness, thickness, dist + 0.08),
				if isAlt then colorB else colorA,
				if colorB == Color3.fromRGB(10, 4, 8) and isAlt then Enum.Material.SmoothPlastic else Enum.Material.Neon,
				0.05
			)
			bolt.CFrame = safeLookAt((p0 + p1) * 0.5, p1)
			bolt.Parent = folder
			TweenService:Create(
				bolt,
				TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.new(thickness * 0.15, thickness * 0.15, dist * 1.15), Transparency = 1 }
			):Play()
			Debris:AddItem(bolt, duration + 0.04)
			p0 = p1
		end
	end
end

-- Cratera / estilhaços do chão respeitando a cor e o material do piso abaixo
function AnimeVFX.SpawnGroundCrater(position: Vector3, radius: number, rockCount: number)
	local excluded: { Instance } = {}
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(excluded, child)
		end
	end
	local vfxFolder = Workspace:FindFirstChild("AnimeVFXFolder")
	if vfxFolder then
		table.insert(excluded, vfxFolder)
	end

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = excluded

	local result = Workspace:Raycast(position + Vector3.new(0, 4, 0), Vector3.new(0, -18, 0), rayParams)
	if not result then
		return
	end

	local floorPos = result.Position
	local floorColor = result.Instance.Color
	local floorMat = result.Instance.Material
	local folder = makeVFXFolder()

	for i = 1, rockCount do
		local angle = ((i - 1) / rockCount) * math.pi * 2 + (math.random() - 0.5) * 0.35
		local rad = radius * (0.65 + math.random() * 0.45)
		local rockPos = floorPos + Vector3.new(math.cos(angle) * rad, -0.35, math.sin(angle) * rad)

		local rock = makeUncollidablePart(
			"CraterRock",
			Vector3.new(1.1 + math.random() * 1.2, 0.8 + math.random() * 0.9, 1.4 + math.random() * 1.2),
			floorColor,
			floorMat,
			0
		)
		local wedge = Instance.new("SpecialMesh")
		wedge.MeshType = Enum.MeshType.Wedge
		wedge.Parent = rock

		local outCF = safeLookAt(rockPos, floorPos) * CFrame.Angles(math.rad(-36 - math.random() * 24), 0, math.rad((math.random() - 0.5) * 20))
		rock.CFrame = outCF
		rock.Parent = folder

		TweenService:Create(
			rock,
			TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ CFrame = outCF + Vector3.new(0, 0.55, 0) }
		):Play()

		task.delay(1.15, function()
			if rock.Parent then
				TweenService:Create(
					rock,
					TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ CFrame = rock.CFrame - Vector3.new(0, 1.4, 0), Transparency = 1 }
				):Play()
			end
		end)
		Debris:AddItem(rock, 1.65)
	end
end

local AFTERIMAGE_LIMBS = {
	Head = true,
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
	RightFoot = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
}

-- Silhueta fantasma (Afterimage) para dashes e investidas em alta velocidade
function AnimeVFX.SpawnAfterimage(character: Model, tintColor: Color3, duration: number)
	local folder = makeVFXFolder()
	local ghost = Instance.new("Model")
	ghost.Name = "AnimeAfterimage"

	for _, child in character:GetChildren() do
		if child:IsA("BasePart") and AFTERIMAGE_LIMBS[child.Name] and child.Transparency < 1 then
			local clone = makeUncollidablePart(child.Name, child.Size, tintColor, Enum.Material.Neon, 0.52)
			clone.CFrame = child.CFrame
			clone.Parent = ghost

			TweenService:Create(
				clone,
				TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Transparency = 1 }
			):Play()
		end
	end

	ghost.Parent = folder
	Debris:AddItem(ghost, duration + 0.04)
end

return AnimeVFX
