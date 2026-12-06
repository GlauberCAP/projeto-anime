--!strict

-- VFX próprios do Sasuke Uchiha (Naruto Clássico):
-- * Shuriken / Kunai em leque shotgun + Fūma Shuriken com fio ninja retrátil;
-- * Jutsu Bola de Fogo seguindo a paleta de chamas 4-tons (FIRE_WHITE / CORE / MID / OUTER) e cunhas 3D do Natsu;
-- * Chidori na mão esquerda com arcos elétricos estridentes;
-- * Shishi Rendan (Rajada de Leões) com cortes aéreos inclinados e impacto no chão.
-- Zero ParticleEmitter — 100% geometria 3D + pool do AnimeVFX.

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local GrabPaths = require(Shared:WaitForChild("GrabPaths"))

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))
local CombatSFX = require(script.Parent:WaitForChild("CombatSFX"))

local SasukeVFX = {}

local CHIDORI_WHITE = Color3.fromRGB(235, 250, 255)
local CHIDORI_BLUE = Color3.fromRGB(78, 165, 255)
local UCHIHA_INK = Color3.fromRGB(16, 18, 28)
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLES_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local function scaleSasukeCount(rawCount: number): number
	if AnimeVFX.IsPerformanceMode() then
		return math.max(1, math.round(rawCount * 0.6))
	end
	return rawCount
end

local sasukeRayCache: RaycastParams? = nil

local function getSasukeGroundRayParams(character: Model?): RaycastParams
	local rp = sasukeRayCache
	if not rp then
		rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.RespectCanCollide = true
		sasukeRayCache = rp
	end
	local excl: { Instance } = {}
	if character then
		table.insert(excl, character)
	end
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

local function makeChidoriAtt(parent: BasePart, localPos: Vector3, tangentDir: Vector3, normalDir: Vector3): Attachment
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

local function spawnChidoriBeamRing(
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
	host.Name = "ChidoriSmoothRing"
	host.Size = Vector3.new(0.2, 0.2, 0.2)
	host.Transparency = 1
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.CFrame = centerCF
	host.Parent = Workspace:FindFirstChild("AnimeVFXFolder") or Workspace

	local aTop = makeChidoriAtt(host, Vector3.new(0, startR, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, -1))
	local aBot = makeChidoriAtt(host, Vector3.new(0, -startR, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1))
	local segs = if AnimeVFX.IsPerformanceMode() then 16 else 22
	local colSeq = ColorSequence.new(coreCol, edgeCol)
	local beams: { Beam } = {}
	for i, pair in { { aTop, aBot }, { aBot, aTop } } do
		local b = Instance.new("Beam")
		b.Name = "ChidoriRingHalf_" .. tostring(i)
		b.Attachment0 = pair[1]
		b.Attachment1 = pair[2]
		b.Color = colSeq
		b.Transparency = NumberSequence.new(startTrans)
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = 4.5
		b.Width0 = startW
		b.Width1 = startW
		b.CurveSize0 = startR * 1.32
		b.CurveSize1 = startR * 1.32
		b.Segments = segs
		b.FaceCamera = false
		b.ZOffset = 0.25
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
		local r = math.max(0.05, startR + (endR - startR) * ease)
		local w = math.max(0.02, startW + (endW - startW) * ease)
		local trans = startTrans + (1 - startTrans) * (p ^ 1.2)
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

local function attachChidoriArmSparks(part: BasePart, intense: boolean): (ParticleEmitter, ParticleEmitter)
	local perf = AnimeVFX.IsPerformanceMode()
	local glints = Instance.new("ParticleEmitter")
	glints.Name = "ChidoriSparkles"
	glints.Texture = SPARKLES_TEXTURE
	glints.Color = ColorSequence.new(Color3.new(1, 1, 1), CHIDORI_BLUE)
	glints.LightEmission = 1
	glints.Brightness = 4.6
	glints.Speed = NumberRange.new(4, 12)
	glints.SpreadAngle = Vector2.new(180, 180)
	glints.Lifetime = NumberRange.new(0.08, 0.14)
	glints.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, if intense then 0.55 else 0.35),
		NumberSequenceKeypoint.new(1.0, 0.04),
	})
	glints.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.05),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	glints.Rate = if perf then (if intense then 14 else 6) else (if intense then 26 else 12)
	glints.Enabled = true
	glints.Parent = part

	local needles = Instance.new("ParticleEmitter")
	needles.Name = "ChidoriNeedles"
	needles.Orientation = Enum.ParticleOrientation.VelocityParallel
	needles.Color = ColorSequence.new(Color3.new(1, 1, 1), CHIDORI_BLUE)
	needles.LightEmission = 1
	needles.Brightness = 4.8
	needles.Squash = NumberSequence.new(2.2)
	needles.Drag = 8
	needles.Speed = NumberRange.new(14, 28)
	needles.SpreadAngle = Vector2.new(180, 180)
	needles.Lifetime = NumberRange.new(0.10, 0.18)
	needles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, if intense then 0.22 else 0.14),
		NumberSequenceKeypoint.new(1.0, 0.02),
	})
	needles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.05),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	needles.Rate = if perf then (if intense then 16 else 8) else (if intense then 30 else 14)
	needles.Enabled = true
	needles.Parent = part
	return glints, needles
end

local FIRE_WHITE = Color3.fromRGB(255, 250, 220)
local FIRE_CORE = Color3.fromRGB(255, 240, 155)
local FIRE_MID = Color3.fromRGB(255, 130, 28)
local FIRE_OUTER = Color3.fromRGB(235, 55, 15)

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

local function easeOutCubic(t: number): number
	local inv = 1 - math.clamp(t, 0, 1)
	return 1 - inv * inv * inv
end

function SasukeVFX.SpawnM1Taijutsu(character: Model, comboStep: number)
	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	local limbName = if comboStep == 2
		then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
		elseif comboStep == 4 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")
	AnimeVFX.AttachLimbTrail(character, limbName, CHIDORI_WHITE, CHIDORI_BLUE, if isFinisher then 0.26 else 0.18, if isFinisher then 0.85 else 0.58)
end

-- ============================================================================
-- SKILL 1: KUNAI & SHURIKEN SHOTGUN + FŪMA SHURIKEN COM FIO NINJA
-- ============================================================================

type RigPartEntry = AnimeVFX.WeaponRigEntry

local KUNAI_IRON = Color3.fromRGB(54, 58, 70)
local KUNAI_STEEL = Color3.fromRGB(220, 226, 236)
local SHURIKEN_DARK = Color3.fromRGB(40, 44, 54)
local WIND_TRAIL_HEAD = Color3.fromRGB(236, 242, 250)
local WIND_TRAIL_TAIL = Color3.fromRGB(170, 192, 218)

local function createShotgunRig(isKunai: boolean, parent: Instance, initialCF: CFrame): (Model, BasePart, { RigPartEntry }, Trail)
	if isKunai then
		return AnimeVFX.CreateAnimeKunaiRig(parent, initialCF, WIND_TRAIL_HEAD, WIND_TRAIL_TAIL)
	end
	return AnimeVFX.CreateAnimeShurikenRig(parent, initialCF, WIND_TRAIL_HEAD, WIND_TRAIL_TAIL)
end

local function createFuumaRig(parent: Instance, scale: number): (Model, Part)
	local s = scale or 1.0
	local model = Instance.new("Model")
	model.Name = "SasukeFuumaModel"

	local hub = Instance.new("Part")
	hub.Name = "FuumaHub"
	hub.Shape = Enum.PartType.Cylinder
	hub.Size = Vector3.new(0.22 * s, 0.96 * s, 0.96 * s)
	hub.Transparency = 1
	hub.Color = SHURIKEN_DARK
	hub.Material = Enum.Material.Metal
	hub.CanCollide = false
	hub.CanQuery = false
	hub.CanTouch = false
	hub.Massless = true
	hub.CastShadow = false
	hub.CFrame = CFrame.Angles(0, 0, math.rad(90))
	hub.Parent = model

	local function weldPart(p: BasePart, localCF: CFrame, col: Color3)
		p.Color = col
		p.Material = Enum.Material.Metal
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = hub.CFrame * localCF
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = hub
		w.Part1 = p
		w.Parent = p
	end

	local function attachPart(name: string, size: Vector3, localCF: CFrame, col: Color3): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		weldPart(p, localCF, col)
		return p
	end

	local function attachWedge(name: string, size: Vector3, localCF: CFrame, col: Color3): WedgePart
		local w = Instance.new("WedgePart")
		w.Name = name
		w.Size = size
		weldPart(w, localCF, col)
		return w
	end

	-- Anel central aberto da Fūma Shuriken no plano Y-Z de hub
	local ringR = 0.44 * s
	for k = 0, 7 do
		local ringCF = CFrame.Angles(math.rad(k * 45), 0, 0) * CFrame.new(0, ringR, 0)
		attachPart("CenterRing" .. k, Vector3.new(0.16 * s, 0.16 * s, 0.38 * s), ringCF, SHURIKEN_DARK)
	end

	-- 4 lâminas gigantes curvas da Demon Wind Shuriken (metal escuro + gume prateado em cunha)
	for i = 0, 3 do
		local dirCF = CFrame.Angles(math.rad(i * 90), 0, 0)
		attachPart("BladeSpine" .. i, Vector3.new(0.13 * s, 1.30 * s, 0.32 * s), dirCF * CFrame.new(0, 1.00 * s, 0.22 * s) * CFrame.Angles(math.rad(22), 0, 0), SHURIKEN_DARK)
		attachWedge("BladeEdge" .. i, Vector3.new(0.065 * s, 0.34 * s, 1.56 * s), dirCF * CFrame.new(0, 1.98 * s, 0.62 * s) * CFrame.Angles(math.rad(126), 0, 0), KUNAI_STEEL)
		attachWedge("BladeCoreTip" .. i, Vector3.new(0.105 * s, 0.22 * s, 1.12 * s), dirCF * CFrame.new(0, 1.78 * s, 0.50 * s) * CFrame.Angles(math.rad(124), 0, 0), KUNAI_IRON)
	end

	model.PrimaryPart = hub
	model.Parent = parent
	return model, hub
end

local activeShotgunProjs: { [string]: { Model: Model, Core: BasePart, Entries: { RigPartEntry }, Trail: Trail, Conn: RBXScriptConnection?, Done: boolean } } = {}
local activeFuumaProjs: { [string]: { Model: Model, Hub: Part, Conn: RBXScriptConnection?, Done: boolean } } = {}

function SasukeVFX.StopShotgunProjectile(projId: string, hitPos: Vector3?)
	local st = activeShotgunProjs[projId]
	if not st or st.Done then
		return
	end
	st.Done = true
	activeShotgunProjs[projId] = nil
	if st.Conn then
		st.Conn:Disconnect()
		st.Conn = nil
	end
	local pPos = hitPos or (if st.Core and st.Core.Parent then st.Core.Position else nil)
	if st.Trail and st.Trail.Parent then
		st.Trail.Enabled = false
	end
	if st.Entries then
		for _, e in st.Entries do
			if e.Part.Parent then
				e.Part.Transparency = 1
			end
		end
	end
	if st.Model and st.Model.Parent then
		Debris:AddItem(st.Model, 0.20)
	end
	if pPos then
		AnimeVFX.SpawnSparkShards(pPos, 6, WIND_TRAIL_HEAD, WIND_TRAIL_TAIL, 20, 0.26, 0)
	end
end

local function launchShotgunProjectileItem(
	folder: Folder,
	origin: Vector3,
	rawDir: Vector3,
	distance: number,
	duration: number,
	isKunai: boolean,
	projId: string
)
	SasukeVFX.StopShotgunProjectile(projId, nil)
	local dir = if rawDir.Magnitude > 0.05 then rawDir.Unit else Vector3.new(0, 0, -1)
	local baseRot = CFrame.lookAt(origin, origin + dir).Rotation
	local initCF = if isKunai
		then CFrame.new(origin) * baseRot
		else CFrame.new(origin) * baseRot * CFrame.Angles(0, 0, math.rad(16))
	local model, core, entries, trail = createShotgunRig(isKunai, folder, initCF)

	local st = {
		Model = model,
		Core = core,
		Entries = entries,
		Trail = trail,
		Conn = nil :: RBXScriptConnection?,
		Done = false,
	}
	activeShotgunProjs[projId] = st

	local t0 = os.clock()
	st.Conn = RunService.RenderStepped:Connect(function()
		if st.Done then
			return
		end
		local elapsed = os.clock() - t0
		local p = math.clamp(elapsed / math.max(0.04, duration), 0, 1)
		local pos = origin + dir * (distance * p)
		local rootCF = if isKunai
			then CFrame.new(pos) * baseRot * CFrame.Angles(0, 0, elapsed * math.rad(720))
			else CFrame.new(pos) * baseRot * CFrame.Angles(0, 0, math.rad(16)) * CFrame.Angles(0, elapsed * math.rad(2100), 0)
		for _, e in entries do
			if e.Part.Parent then
				e.Part.CFrame = rootCF * e.Offset
			end
		end
		if p >= 1 then
			SasukeVFX.StopShotgunProjectile(projId, nil)
		end
	end)
end

function SasukeVFX.SpawnSingleShuriken(projId: string, startPos: Vector3, aimDir: Vector3, distance: number, duration: number)
	local folder = makeVFXFolder()
	AnimeVFX.SpawnSparkShards(startPos, 4, WIND_TRAIL_HEAD, WIND_TRAIL_TAIL, 16, 0.18, 0.02)
	launchShotgunProjectileItem(folder, startPos, aimDir, distance, duration, false, projId)
end

function SasukeVFX.SpawnShotgunVolley(
	startPos: Vector3,
	distance: number,
	duration: number,
	items: { { ProjId: string, Origin: Vector3?, Dir: Vector3, IsKunai: boolean } }
)
	local folder = makeVFXFolder()
	AnimeVFX.SpawnCrescentSlash(CFrame.lookAt(startPos, startPos + (if items[1] then items[1].Dir else Vector3.new(0, 0, -1))), 1.0, 4.4, 105, 0.48, WIND_TRAIL_HEAD, WIND_TRAIL_TAIL, 0.16, 20)
	AnimeVFX.SpawnSparkShards(startPos, 6, WIND_TRAIL_HEAD, WIND_TRAIL_TAIL, 20, 0.22, 0.03)

	for _, item in items do
		launchShotgunProjectileItem(folder, item.Origin or startPos, item.Dir, distance, duration, item.IsKunai, item.ProjId)
	end
end

function SasukeVFX.StopFuumaProjectile(projId: string, hitPos: Vector3?)
	local st = activeFuumaProjs[projId]
	if not st or st.Done then
		return
	end
	st.Done = true
	activeFuumaProjs[projId] = nil
	if st.Conn then
		st.Conn:Disconnect()
		st.Conn = nil
	end
	local pPos = hitPos or (if st.Hub.Parent then st.Hub.Position else nil)
	if st.Model.Parent then
		st.Model:Destroy()
	end
	if pPos then
		AnimeVFX.SpawnCrescentSlash(CFrame.new(pPos) * CFrame.Angles(math.rad(16), math.random() * 6.28, math.rad(28)), 1.5, 5.6, 185, 0.70, CHIDORI_WHITE, CHIDORI_BLUE, 0.22, 42)
		AnimeVFX.SpawnSparkShards(pPos, 9, CHIDORI_WHITE, CHIDORI_BLUE, 24, 0.40, 0)
	end
end

local function driveFuumaSegment(
	projId: string,
	state: { Model: Model, Hub: Part, Conn: RBXScriptConnection?, Done: boolean },
	startPos: Vector3,
	aimDir: Vector3,
	distance: number,
	duration: number
)
	if state.Conn then
		state.Conn:Disconnect()
		state.Conn = nil
	end
	state.Done = false
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local startClock = os.clock()
	local lastTrail = 0
	local baseRot = CFrame.lookAt(startPos, startPos + dir).Rotation
	state.Conn = RunService.RenderStepped:Connect(function()
		if state.Done or not state.Hub.Parent then
			return
		end
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.05, duration), 0, 1)
		local pos = startPos + dir * (distance * p)
		local spinAngle = elapsed * math.rad(1680)
		state.Hub.CFrame = CFrame.new(pos) * baseRot * CFrame.Angles(0, 0, math.rad(14)) * CFrame.Angles(0, spinAngle, math.rad(90))
		if (os.clock() - lastTrail) >= 0.05 then
			lastTrail = os.clock()
			AnimeVFX.SpawnCrescentSlash(
				CFrame.new(pos) * baseRot * CFrame.Angles(0, spinAngle * 0.5, math.rad(14)),
				2.0,
				3.4,
				195,
				0.34,
				CHIDORI_WHITE,
				CHIDORI_BLUE,
				0.12,
				34
			)
		end
		if p >= 1 then
			SasukeVFX.StopFuumaProjectile(projId, nil)
		end
	end)
end

function SasukeVFX.SpawnFuumaProjectile(projId: string, startPos: Vector3, aimDir: Vector3, distance: number, duration: number)
	local existing = activeFuumaProjs[projId]
	if existing and not existing.Done and existing.Hub.Parent then
		AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(startPos, startPos + aimDir) * CFrame.Angles(math.rad(90), 0, 0), 0.9, 5.2, 0.45, CHIDORI_BLUE, 0.20)
		driveFuumaSegment(projId, existing, startPos, aimDir, distance, duration)
		return
	end
	SasukeVFX.StopFuumaProjectile(projId, nil)
	local model, hub = createFuumaRig(makeVFXFolder(), 1.0)
	hub.Anchored = true
	local st = {
		Model = model,
		Hub = hub,
		Conn = nil :: RBXScriptConnection?,
		Done = false,
	}
	activeFuumaProjs[projId] = st
	driveFuumaSegment(projId, st, startPos, aimDir, distance, duration)
end

-- Cola a Fūma Shuriken do Sasuke girando na guarda do inimigo bloqueando até expirar ou ele soltar o block
function SasukeVFX.StickFuumaProjectile(projId: string, target: Model, aimDir: Vector3, duration: number)
	local st = activeFuumaProjs[projId]
	if st and not st.Done and st.Hub.Parent then
		if st.Conn then
			st.Conn:Disconnect()
			st.Conn = nil
		end
	else
		SasukeVFX.StopFuumaProjectile(projId, nil)
		local model, hub = createFuumaRig(makeVFXFolder(), 1.0)
		hub.Anchored = true
		st = {
			Model = model,
			Hub = hub,
			Conn = nil,
			Done = false,
		}
		activeFuumaProjs[projId] = st
	end

	local s = st :: { Model: Model, Hub: Part, Conn: RBXScriptConnection?, Done: boolean }
	s.Done = false
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local baseRot = CFrame.lookAt(Vector3.zero, dir).Rotation
	local startClock = os.clock()

	s.Conn = RunService.RenderStepped:Connect(function()
		if s.Done then
			return
		end
		local elapsed = os.clock() - startClock
		local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if elapsed >= duration or not target.Parent or not tRoot or not s.Hub.Parent then
			SasukeVFX.StopFuumaProjectile(projId, if tRoot then tRoot.Position else nil)
			return
		end
		local spinAngle = elapsed * math.rad(2250)
		local stickPos = tRoot.Position - dir * 1.18 + Vector3.new(0, 0.35, 0)
		s.Hub.CFrame = CFrame.new(stickPos) * baseRot * CFrame.Angles(0, 0, math.rad(14)) * CFrame.Angles(0, spinAngle, math.rad(90))
	end)
end

function SasukeVFX.SpawnFuumaGrindBurst(target: Model, aimDir: Vector3)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else torso.CFrame.LookVector
	local pos = torso.Position - dir * 0.78
	local tiltRot = CFrame.Angles((math.random() - 0.5) * 1.1, math.random() * math.pi * 2, (math.random() - 0.5) * 1.1)
	AnimeVFX.SpawnCrescentSlash(CFrame.new(pos) * tiltRot, 1.3, 4.2, 190, 0.45, CHIDORI_WHITE, CHIDORI_BLUE, 0.14, 38)
	AnimeVFX.SpawnSparkShards(pos, 5, CHIDORI_WHITE, Color3.fromRGB(220, 234, 250), 22, 0.28, 0)
end

-- Puxa fio ninja brilhante ligando a mão do Sasuke à Fūma Shuriken e muda a trajetória no ar
function SasukeVFX.RedirectFuumaProjectile(
	projId: string,
	attacker: Model,
	originPos: Vector3,
	newDir: Vector3,
	distance: number,
	duration: number
)
	local st = activeFuumaProjs[projId]
	if not st or st.Done or not st.Hub.Parent then
		local model, hub = createFuumaRig(makeVFXFolder(), 1.0)
		hub.Anchored = true
		st = {
			Model = model,
			Hub = hub,
			Conn = nil,
			Done = false,
		}
		activeFuumaProjs[projId] = st
	end

	local validSt = st :: { Model: Model, Hub: Part, Conn: RBXScriptConnection?, Done: boolean }
	driveFuumaSegment(projId, validSt, originPos, newDir, distance, duration)

	-- Explosão circular de pivô quando o fio tensiona no ar
	AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(originPos, originPos + newDir) * CFrame.Angles(math.rad(90), 0, 0), 0.9, 5.0, 0.45, CHIDORI_BLUE, 0.20)
	AnimeVFX.SpawnSparkShards(originPos, 7, CHIDORI_WHITE, CHIDORI_BLUE, 18, 0.32, 0.05)

	-- Linha visível do fio ninja preso entre a mão do Sasuke e a Fūma Shuriken em movimento
	local folder = makeVFXFolder()
	local wireLine = Instance.new("Part")
	wireLine.Name = "SasukeNinjaWire"
	wireLine.Color = Color3.fromRGB(225, 238, 255)
	wireLine.Material = Enum.Material.Neon
	wireLine.Transparency = 0.06
	wireLine.Anchored = true
	wireLine.CanCollide = false
	wireLine.CanQuery = false
	wireLine.CanTouch = false
	wireLine.CastShadow = false
	wireLine.Parent = folder

	local wireLife = 0.28
	local t0 = os.clock()
	local wireConn: RBXScriptConnection
	wireConn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - t0
		local p = math.clamp(elapsed / wireLife, 0, 1)
		local hand = (attacker:FindFirstChild("RightHand") or attacker:FindFirstChild("RightLowerArm") or attacker:FindFirstChild("HumanoidRootPart")) :: BasePart?
		if p >= 1 or not attacker.Parent or not hand or not wireLine.Parent or validSt.Done or not validSt.Hub.Parent then
			wireConn:Disconnect()
			if wireLine.Parent then
				wireLine:Destroy()
			end
			return
		end
		local handPos = hand.Position
		local shurikenPos = validSt.Hub.Position
		local delta = shurikenPos - handPos
		local len = math.max(0.2, delta.Magnitude)
		local thick = math.max(0.03, 0.095 * (1 - p * 0.5))
		wireLine.Size = Vector3.new(thick, thick, len)
		wireLine.CFrame = CFrame.lookAt((handPos + shurikenPos) * 0.5, shurikenPos)
		wireLine.Transparency = 0.06 + (p ^ 1.6) * 0.94
	end)
end

-- ============================================================================
-- SKILL 2: JUTSU BOLA DE FOGO (PADRÃO DE CHAMAS 4-TONS + CUNHAS 3D DO NATSU)
-- ============================================================================

local activeFireballs: { [string]: { Model: Model, Core: Part, Conn: RBXScriptConnection?, Done: boolean } } = {}

function SasukeVFX.SpawnFireballCharge(character: Model, windup: number)
	local head = (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not head then
		return
	end
	AnimeVFX.FlashCharacterRim(character, FIRE_MID, math.max(0.18, windup))
	task.spawn(function()
		local t0 = os.clock()
		local dur = math.max(0.15, windup)
		while (os.clock() - t0) < dur and character.Parent and head.Parent do
			local mouthPos = head.CFrame:PointToWorldSpace(Vector3.new(0, -0.1, -0.7))
			AnimeVFX.SpawnFlameTongues(mouthPos, 2, FIRE_WHITE, FIRE_MID, 0.55, 5.2, 0.7)
			AnimeVFX.SpawnShockwaveRing(head.CFrame * CFrame.new(0, -0.1, -0.7) * CFrame.Angles(math.rad(90), 0, 0), 2.8, 0.6, 0.3, FIRE_MID, 0.14)
			task.wait(0.08)
		end
	end)
end

function SasukeVFX.DestroyFireballProjectile(projId: string)
	local st = activeFireballs[projId]
	if not st or st.Done then
		return
	end
	st.Done = true
	activeFireballs[projId] = nil
	if st.Conn then
		st.Conn:Disconnect()
		st.Conn = nil
	end
	if st.Model.Parent then
		st.Model:Destroy()
	end
end

function SasukeVFX.SpawnFireballProjectile(projId: string, startPos: Vector3, aimDir: Vector3, distance: number, duration: number)
	SasukeVFX.DestroyFireballProjectile(projId)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local folder = makeVFXFolder()

	local model = Instance.new("Model")
	model.Name = "SasukeFireballModel"
	model.Parent = folder

	local core = Instance.new("Part")
	core.Name = "FireCore"
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(3.2, 3.2, 3.2)
	core.Color = FIRE_WHITE
	core.Material = Enum.Material.Neon
	core.Transparency = 0.04
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.CFrame = CFrame.new(startPos)
	core.Parent = model

	local midShell = Instance.new("Part")
	midShell.Name = "FireMid"
	midShell.Shape = Enum.PartType.Ball
	midShell.Size = Vector3.new(4.9, 4.9, 4.9)
	midShell.Color = FIRE_CORE
	midShell.Material = Enum.Material.Neon
	midShell.Transparency = 0.24
	midShell.Anchored = true
	midShell.CanCollide = false
	midShell.CanQuery = false
	midShell.CanTouch = false
	midShell.CastShadow = false
	midShell.CFrame = CFrame.new(startPos)
	midShell.Parent = model

	local outerShell = Instance.new("Part")
	outerShell.Name = "FireOuter"
	outerShell.Shape = Enum.PartType.Ball
	outerShell.Size = Vector3.new(6.8, 6.8, 6.8)
	outerShell.Color = FIRE_OUTER
	outerShell.Material = Enum.Material.Neon
	outerShell.Transparency = 0.44
	outerShell.Anchored = true
	outerShell.CanCollide = false
	outerShell.CanQuery = false
	outerShell.CanTouch = false
	outerShell.CastShadow = false
	outerShell.CFrame = CFrame.new(startPos)
	outerShell.Parent = model

	local light = Instance.new("PointLight")
	light.Color = FIRE_MID
	light.Range = 28
	light.Brightness = 4.2
	light.Parent = core

	AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(startPos, startPos + dir) * CFrame.Angles(math.rad(90), 0, 0), 1.4, 8.6, 0.85, FIRE_CORE, 0.24)

	local st = {
		Model = model,
		Core = core,
		Conn = nil :: RBXScriptConnection?,
		Done = false,
	}
	activeFireballs[projId] = st

	local t0 = os.clock()
	local lastTrail = 0
	st.Conn = RunService.RenderStepped:Connect(function()
		if st.Done then
			return
		end
		local elapsed = os.clock() - t0
		local p = math.clamp(elapsed / math.max(0.05, duration), 0, 1)
		local pos = startPos + dir * (distance * p)
		local pulse = 1 + math.sin(elapsed * 22) * 0.08
		local grow = if p < 0.14 then (0.45 + 0.55 * easeOutCubic(p / 0.14)) else 1.0

		core.Size = Vector3.new(3.2, 3.2, 3.2) * grow * pulse
		midShell.Size = Vector3.new(4.9, 4.9, 4.9) * grow * (2 - pulse * 0.92)
		outerShell.Size = Vector3.new(6.8, 6.8, 6.8) * grow * pulse
		core.CFrame = CFrame.new(pos)
		midShell.CFrame = CFrame.new(pos)
		outerShell.CFrame = CFrame.new(pos)

		if (os.clock() - lastTrail) >= 0.045 then
			lastTrail = os.clock()
			AnimeVFX.SpawnFlameTongues(pos - dir * 1.4, 2, FIRE_CORE, FIRE_OUTER, 1.35, 8.5, 2.8)
			AnimeVFX.SpawnFlameWedgeBurst(pos, pos - dir * 7.5, -dir, FIRE_CORE, FIRE_OUTER, 4.4, 0.22)
		end
		if p >= 1 then
			SasukeVFX.DestroyFireballProjectile(projId)
		end
	end)
end

function SasukeVFX.SpawnFireballExplode(projId: string, hitPos: Vector3, radius: number)
	SasukeVFX.DestroyFireballProjectile(projId)
	local r = math.max(8.0, radius)
	AnimeVFX.SpawnCelBurst(hitPos, 3.0, r * 1.55, FIRE_WHITE, FIRE_OUTER, 0.42, 22)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(hitPos), 2.0, r * 1.35, 1.35, FIRE_MID, 0.36)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(hitPos) * CFrame.Angles(math.rad(68), math.random() * 3.14, 0), 1.6, r * 1.15, 1.0, FIRE_CORE, 0.30)
	AnimeVFX.SpawnFlameTongues(hitPos, 10, FIRE_WHITE, FIRE_OUTER, 1.55, 11.5, r * 0.45)
	AnimeVFX.SpawnGroundCrater(hitPos - Vector3.new(0, 1.2, 0), r * 0.48, 10)
	AnimeVFX.SpawnDustBurst(hitPos - Vector3.new(0, 1.0, 0), Color3.fromRGB(165, 118, 92), 8)
end

-- ============================================================================
-- SKILL 3: CHIDORI (MOLDAGEM NA MÃO ESQUERDA + ARCOS ELÉTRICOS + CORRIDA LIVRE)
-- ============================================================================

type ActiveChidoriState = {
	Core: Part,
	Shell: Part,
	Hand: BasePart,
	GroundHost: Part?,
	ArmEmitters: { ParticleEmitter }?,
	Conn: RBXScriptConnection?,
	Closed: boolean,
}

local activeChidoris: { [Model]: ActiveChidoriState } = {}

function SasukeVFX.DismissChidoriHand(character: Model, shrink: boolean)
	local state = activeChidoris[character]
	if not state or state.Closed then
		return
	end
	state.Closed = true
	activeChidoris[character] = nil
	if state.Conn then
		state.Conn:Disconnect()
		state.Conn = nil
	end
	if state.ArmEmitters then
		for _, em in state.ArmEmitters do
			if em.Parent then
				em.Enabled = false
				Debris:AddItem(em, 0.25)
			end
		end
	end
	if state.GroundHost and state.GroundHost.Parent then
		Debris:AddItem(state.GroundHost, 0.45)
	end

	local core = state.Core
	local shell = state.Shell
	if not shrink then
		if core.Parent then
			core:Destroy()
		end
		if shell.Parent then
			shell:Destroy()
		end
		return
	end

	local startCoreSz = core.Size
	local startShellSz = shell.Size
	local t0 = os.clock()
	local shrinkDur = 0.24
	local shrinkConn: RBXScriptConnection
	shrinkConn = RunService.RenderStepped:Connect(function()
		local u = math.clamp((os.clock() - t0) / shrinkDur, 0, 1)
		local s = math.max(0.02, 1 - (u ^ 1.35))
		if core.Parent then
			core.Size = startCoreSz * s
			core.Transparency = math.clamp(0.05 + u * 0.95, 0, 1)
		end
		if shell.Parent then
			shell.Size = startShellSz * s
			shell.Transparency = math.clamp(0.32 + u * 0.68, 0, 1)
		end
		if u >= 1 then
			shrinkConn:Disconnect()
			if core.Parent then
				core:Destroy()
			end
			if shell.Parent then
				shell:Destroy()
			end
		end
	end)
end

function SasukeVFX.SpawnChidoriCharge(character: Model, formDuration: number, isStoppedFn: (() -> boolean)?)
	SasukeVFX.DismissChidoriHand(character, false)
	local hand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("LeftLowerArm")) :: BasePart?
	local forearm = character:FindFirstChild("LeftLowerArm") :: BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hand then
		return
	end

	local vfxFolder = makeVFXFolder()
	local previewCore = Instance.new("Part")
	previewCore.Name = "ChidoriChargeCore"
	previewCore.Shape = Enum.PartType.Ball
	previewCore.Size = Vector3.new(0.12, 0.12, 0.12)
	previewCore.Color = Color3.new(1, 1, 1)
	previewCore.Material = Enum.Material.Neon
	previewCore.Transparency = 1
	previewCore.Anchored = true
	previewCore.CanCollide = false
	previewCore.CanQuery = false
	previewCore.CanTouch = false
	previewCore.CastShadow = false
	previewCore.Parent = vfxFolder

	local previewShell = Instance.new("Part")
	previewShell.Name = "ChidoriChargeShell"
	previewShell.Shape = Enum.PartType.Ball
	previewShell.Size = Vector3.new(0.20, 0.20, 0.20)
	previewShell.Color = CHIDORI_BLUE
	previewShell.Material = Enum.Material.Neon
	previewShell.Transparency = 1
	previewShell.Anchored = true
	previewShell.CanCollide = false
	previewShell.CanQuery = false
	previewShell.CanTouch = false
	previewShell.CastShadow = false
	previewShell.Parent = vfxFolder

	local light = Instance.new("PointLight")
	light.Color = CHIDORI_BLUE
	light.Range = 14
	light.Brightness = 0
	light.Parent = previewCore

	local sparkGlints, sparkNeedles = attachChidoriArmSparks(previewCore, false)
	sparkGlints.Enabled = false
	sparkNeedles.Enabled = false

	local t0 = os.clock()
	local lastArcAt = 0
	local lastArmArcAt = 0
	local lastGroundSparkAt = 0
	local didFlash = false
	local conn: RBXScriptConnection
	local finished = false

	local function cleanup()
		if finished then
			return
		end
		finished = true
		if conn.Connected then
			conn:Disconnect()
		end
		if previewCore.Parent then
			previewCore:Destroy()
		end
		if previewShell.Parent then
			previewShell:Destroy()
		end
	end

	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local elapsed = now - t0
		local p = math.clamp(elapsed / math.max(0.1, formDuration), 0, 1)
		if not character.Parent or not hand.Parent or (isStoppedFn and isStoppedFn()) or p >= 1 then
			if p >= 1 and hand.Parent then
				local palm = (hand.CFrame * CFrame.new(0, -0.44, -0.06)).Position
				spawnChidoriBeamRing(CFrame.new(palm), 0.85, 5.2, 0.36, 0.04, Color3.new(1, 1, 1), CHIDORI_BLUE, 0.14, 0.20)
				AnimeVFX.SpawnLightningArcs(palm, scaleSasukeCount(8), Color3.new(1, 1, 1), CHIDORI_BLUE, 3.4, 0.068, 0.16)
			end
			cleanup()
			return
		end

		local palmPos = (hand.CFrame * CFrame.new(0, -0.44, -0.06)).Position
		previewCore.CFrame = CFrame.new(palmPos)
		previewShell.CFrame = CFrame.new(palmPos)

		-- Arcos elétricos finos e nervosos subindo pelo braço/antebraço esquerdo durante a carga
		if forearm and forearm.Parent and (now - lastArmArcAt) >= 0.045 then
			lastArmArcAt = now
			AnimeVFX.SpawnLightningArcs(forearm.Position, scaleSasukeCount(2), Color3.new(1, 1, 1), CHIDORI_BLUE, 1.35 + p * 0.65, 0.045, 0.08)
		end

		if p < 0.36 then
			-- Fase 1: pequenas faíscas surgindo discretamente na mão apontada para o chão
			previewCore.Transparency = 1
			previewShell.Transparency = 1
			sparkGlints.Enabled = true
			sparkNeedles.Enabled = false
			light.Brightness = 0.6 + p * 2.5
			if (now - lastArcAt) >= 0.095 then
				lastArcAt = now
				AnimeVFX.SpawnLightningArcs(palmPos, scaleSasukeCount(3), Color3.new(1, 1, 1), CHIDORI_BLUE, 0.95 + p * 0.9, 0.036, 0.085)
			end
		elseif p < 0.75 then
			-- Fase 2: faíscas intensificando cada vez mais rápido + pequeno ponto de luz concentrado
			local sub = math.clamp((p - 0.36) / 0.39, 0, 1)
			local tinySz = 0.16 + 0.24 * sub
			previewCore.Size = Vector3.new(tinySz, tinySz, tinySz)
			previewShell.Size = Vector3.new(tinySz * 1.65, tinySz * 1.65, tinySz * 1.65)
			previewCore.Transparency = 0.68 - 0.42 * sub
			previewShell.Transparency = 0.84 - 0.34 * sub
			sparkGlints.Enabled = true
			sparkNeedles.Enabled = true
			light.Range = 16 + 4 * sub
			light.Brightness = 1.6 + 2.4 * sub

			local interval = 0.065 - 0.038 * sub
			if (now - lastArcAt) >= interval then
				lastArcAt = now
				AnimeVFX.SpawnLightningArcs(palmPos, scaleSasukeCount(if sub > 0.5 then 5 else 3), Color3.new(1, 1, 1), CHIDORI_BLUE, 1.65 + sub * 1.35, 0.048 + 0.018 * sub, 0.095)
			end
			if root and root.Parent and (now - lastGroundSparkAt) >= 0.14 then
				lastGroundSparkAt = now
				local gPos = Vector3.new(palmPos.X, root.Position.Y - 2.6, palmPos.Z)
				AnimeVFX.SpawnLightningArcs(gPos, scaleSasukeCount(2), Color3.new(1, 1, 1), CHIDORI_BLUE, 1.8, 0.042, 0.09)
			end
		else
			-- Fase 3: CLARÃO repentino surgindo na mão (Chidori completo condensado)
			local sub = math.clamp((p - 0.75) / 0.25, 0, 1)
			sparkGlints.Enabled = true
			sparkNeedles.Enabled = true
			sparkNeedles.Rate = if AnimeVFX.IsPerformanceMode() then 16 else 28
			if not didFlash then
				didFlash = true
				AnimeVFX.FlashCharacterRim(character, CHIDORI_WHITE, 0.32)
				spawnChidoriBeamRing(CFrame.new(palmPos) * CFrame.Angles(math.rad(90), 0, 0), 0.5, 4.8, 0.32, 0.04, Color3.new(1, 1, 1), CHIDORI_BLUE, 0.12, 0.20)
				AnimeVFX.SpawnLightningArcs(palmPos, scaleSasukeCount(8), Color3.new(1, 1, 1), CHIDORI_BLUE, 3.2, 0.062, 0.14)
			end

			local popEase = easeOutCubic(math.clamp(sub / 0.28, 0, 1))
			local pulse = 1 + math.sin(elapsed * 52) * 0.15
			local coreSz = (0.65 + 0.62 * popEase) * pulse
			local shellSz = (1.10 + 0.92 * popEase) * pulse
			previewCore.Size = Vector3.new(coreSz, coreSz, coreSz)
			previewShell.Size = Vector3.new(shellSz, shellSz, shellSz)
			previewCore.Transparency = 0.04
			previewShell.Transparency = 0.28 + math.sin(elapsed * 44) * 0.08
			light.Range = 24
			light.Brightness = 6.2 - 1.2 * sub

			if (now - lastArcAt) >= 0.028 then
				lastArcAt = now
				AnimeVFX.SpawnLightningArcs(palmPos, scaleSasukeCount(6), Color3.new(1, 1, 1), CHIDORI_BLUE, 3.0 + sub * 0.6, 0.058, 0.10)
			end
		end
	end)
end

function SasukeVFX.AttachChidoriHand(character: Model, holdDuration: number)
	SasukeVFX.DismissChidoriHand(character, false)
	local hand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("LeftLowerArm")) :: BasePart?
	local forearm = character:FindFirstChild("LeftLowerArm") :: BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hand then
		return
	end

	local folder = makeVFXFolder()
	local orbCore = Instance.new("Part")
	orbCore.Name = "ChidoriCore"
	orbCore.Shape = Enum.PartType.Ball
	orbCore.Size = Vector3.new(1.18, 1.18, 1.18)
	orbCore.Color = Color3.new(1, 1, 1)
	orbCore.Material = Enum.Material.Neon
	orbCore.Transparency = 0.04
	orbCore.CanCollide = false
	orbCore.CanQuery = false
	orbCore.CanTouch = false
	orbCore.CastShadow = false
	orbCore.Massless = true
	orbCore.CFrame = hand.CFrame * CFrame.new(0, -0.42, -0.06)
	orbCore.Parent = folder

	local orbShell = Instance.new("Part")
	orbShell.Name = "ChidoriShell"
	orbShell.Shape = Enum.PartType.Ball
	orbShell.Size = Vector3.new(1.88, 1.88, 1.88)
	orbShell.Color = CHIDORI_BLUE
	orbShell.Material = Enum.Material.Neon
	orbShell.Transparency = 0.34
	orbShell.CanCollide = false
	orbShell.CanQuery = false
	orbShell.CanTouch = false
	orbShell.CastShadow = false
	orbShell.Massless = true
	orbShell.CFrame = orbCore.CFrame
	orbShell.Parent = folder

	local light = Instance.new("PointLight")
	light.Color = CHIDORI_BLUE
	light.Range = 24
	light.Brightness = 5.4
	light.Parent = orbCore

	local w1 = Instance.new("WeldConstraint")
	w1.Part0 = hand
	w1.Part1 = orbCore
	w1.Parent = orbCore

	local w2 = Instance.new("WeldConstraint")
	w2.Part0 = hand
	w2.Part1 = orbShell
	w2.Parent = orbShell

	attachChidoriArmSparks(orbCore, true)
	local armEmitters: { ParticleEmitter } = {}
	if forearm and forearm ~= hand then
		local armGlint, armNeedle = attachChidoriArmSparks(forearm, false)
		Debris:AddItem(armGlint, holdDuration + 0.5)
		Debris:AddItem(armNeedle, holdDuration + 0.5)
		table.insert(armEmitters, armGlint)
		table.insert(armEmitters, armNeedle)
	end

	AnimeVFX.AttachLimbTrail(character, hand.Name, Color3.new(1, 1, 1), CHIDORI_BLUE, holdDuration, 1.05)

	local groundHost = Instance.new("Part")
	groundHost.Name = "ChidoriGroundDragHost"
	groundHost.Size = Vector3.new(0.2, 0.2, 0.2)
	groundHost.Transparency = 1
	groundHost.Anchored = true
	groundHost.CanCollide = false
	groundHost.CanQuery = false
	groundHost.CanTouch = false
	groundHost.CastShadow = false
	groundHost.Parent = folder
	Debris:AddItem(groundHost, holdDuration + 0.65)

	local groundDust = Instance.new("ParticleEmitter")
	groundDust.Texture = SMOKE_TEXTURE
	groundDust.LightEmission = 0
	groundDust.Color = ColorSequence.new(Color3.fromRGB(205, 215, 228), Color3.fromRGB(145, 152, 166))
	groundDust.EmissionDirection = Enum.NormalId.Top
	groundDust.SpreadAngle = Vector2.new(65, 65)
	groundDust.Speed = NumberRange.new(6, 13)
	groundDust.Drag = 6
	groundDust.RotSpeed = NumberRange.new(-150, 150)
	groundDust.Lifetime = NumberRange.new(0.28, 0.42)
	groundDust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.9),
		NumberSequenceKeypoint.new(1.0, 2.3),
	})
	groundDust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.36),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	groundDust.Enabled = false
	groundDust.Parent = groundHost

	local st: ActiveChidoriState = {
		Core = orbCore,
		Shell = orbShell,
		Hand = hand,
		GroundHost = groundHost,
		ArmEmitters = armEmitters,
		Conn = nil,
		Closed = false,
	}
	activeChidoris[character] = st

	local rp = getSasukeGroundRayParams(character)
	local t0 = os.clock()
	local lastBurst = 0
	local lastGroundDrag = 0
	st.Conn = RunService.RenderStepped:Connect(function()
		if st.Closed or not character.Parent or not hand.Parent then
			if groundHost.Parent then
				groundHost:Destroy()
			end
			SasukeVFX.DismissChidoriHand(character, false)
			return
		end
		local now = os.clock()
		local elapsed = now - t0
		local pulse = 1 + math.sin(elapsed * 42) * 0.14
		if orbCore.Parent then
			orbCore.Size = Vector3.new(1.18, 1.18, 1.18) * (1 + math.cos(elapsed * 48) * 0.08)
		end
		if orbShell.Parent then
			orbShell.Size = Vector3.new(1.88, 1.88, 1.88) * pulse
		end

		-- Arcos elétricos nervosos e finos na mão + antebraço esquerdo
		if (now - lastBurst) >= 0.032 and orbCore.Parent then
			lastBurst = now
			AnimeVFX.SpawnLightningArcs(orbCore.Position, scaleSasukeCount(5), Color3.new(1, 1, 1), CHIDORI_BLUE, 3.05, 0.056, 0.095)
			if forearm and forearm.Parent then
				AnimeVFX.SpawnLightningArcs(forearm.Position, scaleSasukeCount(2), Color3.new(1, 1, 1), CHIDORI_BLUE, 1.55, 0.044, 0.085)
			end
		end

		-- Arrasto elétrico no chão durante a corrida (~0.08s) quando próximo ao solo
		if (now - lastGroundDrag) >= 0.08 and root and root.Parent then
			lastGroundDrag = now
			local probeOrigin = Vector3.new(orbCore.Position.X, math.max(orbCore.Position.Y, root.Position.Y), orbCore.Position.Z)
			local gRay = Workspace:Raycast(probeOrigin, Vector3.new(0, -5.4, 0), rp)
			if gRay and gRay.Instance and gRay.Instance.CanCollide and root.AssemblyLinearVelocity.Magnitude > 4 then
				groundHost.CFrame = CFrame.new(gRay.Position + Vector3.new(0, 0.16, 0))
				groundDust.Color = ColorSequence.new(gRay.Instance.Color:Lerp(Color3.fromRGB(220, 230, 244), 0.50), gRay.Instance.Color)
				groundDust:Emit(scaleSasukeCount(4))
				AnimeVFX.SpawnLightningArcs(gRay.Position + Vector3.new(0, 0.18, 0), scaleSasukeCount(3), Color3.new(1, 1, 1), CHIDORI_BLUE, 2.4, 0.048, 0.10)
			end
		end

		if elapsed >= holdDuration + 0.5 then
			if groundHost.Parent then
				groundHost:Destroy()
			end
			SasukeVFX.DismissChidoriHand(character, true)
		end
	end)
end

function SasukeVFX.SpawnChidoriImpact(target: Model, pos: Vector3, aimDir: Vector3)
	local fwd = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local pierceCF = CFrame.lookAt(pos, pos + fwd)
	local tgtTorso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	local bodyPos = if tgtTorso then tgtTorso.Position else pos

	AnimeVFX.PlayImpactFrame(CHIDORI_BLUE, 0.075, true)
	AnimeVFX.FlashSpeedLines(CHIDORI_BLUE, 0.34, 0.86)
	AnimeVFX.FlashCharacterRim(target, CHIDORI_WHITE, 0.48)

	local impactHost = Instance.new("Part")
	impactHost.Name = "ChidoriImpactHost"
	impactHost.Size = Vector3.new(0.2, 0.2, 0.2)
	impactHost.Transparency = 1
	impactHost.Anchored = true
	impactHost.CanCollide = false
	impactHost.CanQuery = false
	impactHost.CanTouch = false
	impactHost.CastShadow = false
	impactHost.CFrame = pierceCF
	impactHost.Parent = makeVFXFolder()
	Debris:AddItem(impactHost, 0.85)

	-- Clarão central branco-ciano curto (0.08s)
	local pierceFlash = Instance.new("ParticleEmitter")
	pierceFlash.Color = ColorSequence.new(Color3.new(1, 1, 1), CHIDORI_BLUE)
	pierceFlash.LightEmission = 1
	pierceFlash.Brightness = 5
	pierceFlash.Speed = NumberRange.new(0, 0)
	pierceFlash.Lifetime = NumberRange.new(0.08, 0.08)
	pierceFlash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 1.4),
		NumberSequenceKeypoint.new(1.0, 6.2),
	})
	pierceFlash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.0),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	pierceFlash.Enabled = false
	pierceFlash.Parent = impactHost
	pierceFlash:Emit(1)

	-- Faíscas perfurantes VelocityParallel
	local pierceSparks = Instance.new("ParticleEmitter")
	pierceSparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	pierceSparks.Color = ColorSequence.new(Color3.new(1, 1, 1), CHIDORI_BLUE)
	pierceSparks.LightEmission = 1
	pierceSparks.Brightness = 4.6
	pierceSparks.Squash = NumberSequence.new(2.4)
	pierceSparks.Drag = 6.5
	pierceSparks.SpreadAngle = Vector2.new(165, 165)
	pierceSparks.Speed = NumberRange.new(28, 52)
	pierceSparks.Lifetime = NumberRange.new(0.16, 0.26)
	pierceSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.30),
		NumberSequenceKeypoint.new(1.0, 0.03),
	})
	pierceSparks.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0.0, 0.04),
		NumberSequenceKeypoint.new(1.0, 1.0),
	})
	pierceSparks.Enabled = false
	pierceSparks.Parent = impactHost
	pierceSparks:Emit(scaleSasukeCount(18))

	-- 1 anel liso fino de pressão saindo perpendicularmente à direção da estocada
	spawnChidoriBeamRing(pierceCF, 0.9, 10.5, 0.42, 0.04, Color3.new(1, 1, 1), CHIDORI_BLUE, 0.10, 0.22)

	-- 8 a 10 arcos de relâmpago irregulares envolvendo o corpo atingido e se espalhando brevemente pelo chão
	AnimeVFX.SpawnLightningArcs(bodyPos, scaleSasukeCount(10), Color3.new(1, 1, 1), CHIDORI_BLUE, 5.4, 0.085, 0.24)
	local rp = getSasukeGroundRayParams(target)
	local gRay = Workspace:Raycast(pos + Vector3.new(0, 2.0, 0), Vector3.new(0, -10.0, 0), rp)
	if gRay then
		AnimeVFX.SpawnLightningArcs(gRay.Position + Vector3.new(0, 0.20, 0), scaleSasukeCount(6), Color3.new(1, 1, 1), CHIDORI_BLUE, 6.2, 0.068, 0.22)
		AnimeVFX.SpawnGroundCrack(gRay.Position + Vector3.new(0, 0.08, 0), fwd, 11.5, CHIDORI_BLUE)
	end
end

-- ============================================================================
-- SKILL 4: RAJADA DE LEÕES / SHISHI RENDAN (Dc2HrGjWwos)
-- ============================================================================

local function spawnShishiSpeedStreaks(centerPos: Vector3, flowDir: Vector3, count: number)
	local folder = makeVFXFolder()
	local dirUnit = if flowDir.Magnitude > 0.05 then flowDir.Unit else Vector3.yAxis
	for i = 1, count do
		local off = Vector3.new((math.random() - 0.5) * 4.4, (math.random() - 0.5) * 4.4, (math.random() - 0.5) * 4.4)
		local p = Instance.new("Part")
		p.Name = "ShishiSpeedLine"
		p.Material = Enum.Material.SmoothPlastic
		p.Color = if i % 3 == 0 then CHIDORI_WHITE else Color3.fromRGB(22, 24, 34)
		p.Transparency = if i % 3 == 0 then 0.22 else 0.14
		p.Size = Vector3.new(0.08, 0.08, 4.8 + math.random() * 2.8)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		local pos = centerPos + off
		p.CFrame = CFrame.lookAt(pos, pos + dirUnit * 6.0)
		p.Parent = folder
		Debris:AddItem(p, 0.20)
	end
end

local function spawnDryMeleeFlash(pos: Vector3, impactDir: Vector3)
	AnimeVFX.SpawnCelBurst(pos, 0.72, 4.2, CHIDORI_WHITE, Color3.fromRGB(200, 224, 250), 0.16, 10)
	AnimeVFX.SpawnShockwaveRing(
		CFrame.lookAt(pos, pos + impactDir) * CFrame.Angles(math.rad(90), 0, 0),
		0.5,
		3.8,
		0.42,
		Color3.fromRGB(235, 244, 255),
		0.16
	)
	AnimeVFX.SpawnSparkShards(pos, 6, CHIDORI_WHITE, Color3.fromRGB(165, 200, 245), 18, 0.24, 0.07)
end

function SasukeVFX.SpawnShishiRendanCutscene(
	attacker: Model,
	target: Model,
	originCF: CFrame,
	totalDuration: number,
	groundDropY: number?
)
	local total = math.max(0.4, totalDuration or GrabPaths.ShishiRendanTotalDuration)
	local F = GrabPaths.ShishiRendanFractions
	local dropY = groundDropY or 0
	local airTopY = math.max(13.2, dropY + 14.2)
	local airMidY = math.max(9.8, dropY + 10.6)

	AnimeVFX.AttachLimbTrail(attacker, if attacker:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg", CHIDORI_WHITE, CHIDORI_BLUE, total * 0.92, 0.96)
	AnimeVFX.AttachLimbTrail(attacker, if attacker:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm", CHIDORI_WHITE, CHIDORI_BLUE, total * 0.70, 0.65)
	AnimeVFX.AttachLimbTrail(attacker, if attacker:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm", CHIDORI_WHITE, CHIDORI_BLUE, total * 0.70, 0.65)

	local launcherDone = false
	local handPlantDone = false
	local kageDone = false
	local vaultDone = false
	local punch1Done = false
	local punch2Done = false
	local flipDone = false
	local axeArcDone = false
	local smashDone = false
	local lastFallStreak = 0

	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - t0
		local u = math.clamp(elapsed / total, 0, 1)

		-- Golpe 1: Chute ascendente vertical + linhas de velocidade subindo
		if not launcherDone and u >= F.Launcher then
			launcherDone = true
			local p = (originCF * CFrame.new(0, 1.1, -3.9)).Position
			AnimeVFX.SpawnCrescentSlash(
				originCF * CFrame.new(0, 1.1, -3.3) * CFrame.Angles(0, 0, math.rad(90)),
				1.3,
				5.4,
				175,
				0.72,
				CHIDORI_WHITE,
				CHIDORI_BLUE,
				0.22,
				-44
			)
			spawnShishiSpeedStreaks(p + Vector3.new(0, 2.2, 0), Vector3.yAxis, 8)
			AnimeVFX.SpawnSparkShards(p, 7, CHIDORI_WHITE, CHIDORI_BLUE, 22, 0.36, 0.08)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, CHIDORI_WHITE, 0.16)
			end
		end

		-- Apoio rápido de uma mão no chão + poeira de impulso
		if not handPlantDone and u >= F.HandPlant then
			handPlantDone = true
			local handGround = (originCF * CFrame.new(0, dropY - 2.9, -2.8)).Position
			AnimeVFX.SpawnDustBurst(handGround, nil, 7)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(handGround + Vector3.new(0, 0.12, 0)), 0.7, 4.6, 0.44, Color3.fromRGB(215, 224, 238), 0.18)
			spawnShishiSpeedStreaks(handGround + Vector3.new(0, 4.0, -1.5), Vector3.yAxis, 6)
		end

		-- Perseguição aérea atrás/abaixo do alvo
		if not kageDone and u >= F.KageBuyo then
			kageDone = true
			local p = (originCF * CFrame.new(0, airTopY - 1.5, -6.1)).Position
			AnimeVFX.SpawnAfterimage(attacker, UCHIHA_INK, 0.22)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(p) * CFrame.Angles(math.rad(14), 0, 0), 0.9, 5.2, 0.42, Color3.fromRGB(220, 238, 255), 0.18)
		end

		-- Giro acrobático ao redor até ficar acima
		if not vaultDone and u >= F.VaultTop then
			vaultDone = true
			local p = (originCF * CFrame.new(0, airTopY + 1.8, -7.5)).Position
			AnimeVFX.SpawnAfterimage(attacker, UCHIHA_INK, 0.20)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(p), 0.7, 4.4, 0.36, CHIDORI_WHITE, 0.16)
		end

		-- Golpe 2: Impacto físico seco no estômago de cima para baixo
		if not punch1Done and u >= F.AirPunch1 then
			punch1Done = true
			local p = (originCF * CFrame.new(0.15, airMidY + 1.5, -7.8)).Position
			spawnDryMeleeFlash(p, -Vector3.yAxis)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, CHIDORI_WHITE, 0.14)
			end
		end

		-- Linhas de velocidade durante a queda conjunta
		if u >= F.AirPunch1 and u < F.HeelSmash and (elapsed - lastFallStreak) >= 0.075 then
			lastFallStreak = elapsed
			local torso = (attacker:FindFirstChild("UpperTorso") or attacker:FindFirstChild("HumanoidRootPart")) :: BasePart?
			if torso then
				spawnShishiSpeedStreaks(torso.Position, -Vector3.yAxis, 4)
			end
		end

		-- Golpe 3: Segundo impacto físico seco no meio da queda
		if not punch2Done and u >= F.AirPunch2 then
			punch2Done = true
			local p = (originCF * CFrame.new(-0.15, dropY + 6.5, -8.2)).Position
			spawnDryMeleeFlash(p, -Vector3.yAxis)
			spawnShishiSpeedStreaks(p, -Vector3.yAxis, 8)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, CHIDORI_WHITE, 0.14)
			end
		end

		-- Rastro circular no ar durante o mortal frontal rápido próximo ao solo
		if not flipDone and u >= (F.AirPunch2 + 0.03) then
			flipDone = true
			local flipPos = (originCF * CFrame.new(0, dropY + 5.8, -8.0)).Position
			AnimeVFX.SpawnAfterimage(attacker, UCHIHA_INK, 0.22)
			AnimeVFX.SpawnCrescentSlash(
				CFrame.new(flipPos) * (originCF - originCF.Position) * CFrame.Angles(0, 0, math.rad(90)),
				1.9,
				4.2,
				315,
				0.48,
				CHIDORI_WHITE,
				CHIDORI_BLUE,
				0.24,
				145
			)
		end

		-- Arco vertical descendente acompanhando a perna do chute machado final
		if not axeArcDone and u >= F.AxeChamber then
			axeArcDone = true
			local arcCenter = (originCF * CFrame.new(0, dropY + 2.8, -8.1)).Position
			AnimeVFX.SpawnCrescentSlash(
				CFrame.new(arcCenter) * (originCF - originCF.Position) * CFrame.Angles(math.rad(28), 0, math.rad(90)),
				1.6,
				6.2,
				195,
				0.82,
				CHIDORI_WHITE,
				CHIDORI_BLUE,
				0.24,
				118
			)
		end

		-- Golpe 4: Esmagamento violento contra o chão (onda de choque, poeira e rachaduras)
		if not smashDone and u >= F.HeelSmash then
			smashDone = true
			local slamPos = (originCF * CFrame.new(0, dropY - 2.6, -8.5)).Position
			AnimeVFX.PlayImpactFrame(CHIDORI_BLUE, 0.085, true)
			AnimeVFX.FlashSpeedLines(CHIDORI_BLUE, 0.38, 0.88)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, CHIDORI_WHITE, 0.45)
			end
			AnimeVFX.SpawnCelBurst(slamPos + Vector3.new(0, 1.3, 0), 2.5, 14.5, CHIDORI_WHITE, CHIDORI_BLUE, 0.42, 20)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 1.8, 16.5, 1.35, CHIDORI_BLUE, 0.38)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos + Vector3.new(0, 0.8, 0)), 1.4, 13.0, 1.05, CHIDORI_WHITE, 0.34)
			AnimeVFX.SpawnDustBurst(slamPos, Color3.fromRGB(230, 236, 245), 14)
			AnimeVFX.SpawnGroundCrater(slamPos - Vector3.new(0, 0.25, 0), 8.2, 14)
			for r = 1, 10 do
				local ang = (r / 10) * math.pi * 2
				local rDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
				AnimeVFX.SpawnGroundCrack(slamPos + Vector3.new(0, 0.1, 0), rDir, 14.5, CHIDORI_BLUE)
			end
			AnimeVFX.SpawnSparkShards(slamPos + Vector3.new(0, 1.2, 0), 12, CHIDORI_WHITE, CHIDORI_BLUE, 34, 0.62, 0.18)
		end

		if u >= 1 then
			conn:Disconnect()
		end
	end)
end

function SasukeVFX.SpawnSharinganActivation(character: Model)
	local head = (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not head then
		return
	end
	local sharinganRed = Color3.fromRGB(225, 28, 38)
	local eyeOrigin = head.CFrame * CFrame.new(0, 0.14, -0.52)
	AnimeVFX.SpawnShockwaveRing(eyeOrigin * CFrame.Angles(math.rad(90), 0, 0), 0.25, 3.6, 0.42, sharinganRed, 0.24)
	AnimeVFX.SpawnCelBurst(eyeOrigin.Position, 0.45, 2.8, Color3.fromRGB(255, 195, 195), sharinganRed, 0.22, 8)
	AnimeVFX.SpawnSparkShards(eyeOrigin.Position, 6, Color3.fromRGB(255, 225, 225), sharinganRed, 16, 0.26, 0.04)
end

type SharinganVisualSession = {
	Token: number,
	IsLocal: boolean,
	EyeFolder: Folder?,
	SpinConn: RBXScriptConnection?,
	VisionConn: RBXScriptConnection?,
	HighlightFolder: Folder?,
	ScreenVignette: ScreenGui?,
}

local sharinganSessions: { [Model]: SharinganVisualSession } = {}
local sharinganTokenCounter = 0

local IGNORED_VFX_PREFIXES = {
	"Smoke",
	"Dust",
	"Crater",
	"Crack",
	"Debris",
	"Afterimage",
	"Ghost",
	"TargetRing",
	"Mist",
	"WindRing",
	"ShockRing",
	"Ground",
	"Rim",
}

local function isHighlightableVfxInstance(inst: Instance): boolean
	if not inst:IsA("BasePart") and not inst:IsA("Model") then
		return false
	end
	local n = inst.Name
	for _, prefix in IGNORED_VFX_PREFIXES do
		if string.find(n, prefix, 1, true) ~= nil then
			return false
		end
	end
	if inst:IsA("BasePart") then
		return inst.Transparency < 0.88 and inst.Size.Magnitude > 0.35
	end
	return true
end

local function createSharinganEyesRig(character: Model): (Folder?, { Weld })
	local old = character:FindFirstChild("SasukeSharinganEyes")
	if old then
		old:Destroy()
	end
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil, {}
	end

	local folder = Instance.new("Folder")
	folder.Name = "SasukeSharinganEyes"
	folder.Parent = character

	local hs = head.Size
	local zFront = -hs.Z * 0.515
	local eyeX = hs.X * 0.19
	local eyeY = hs.Y * 0.08
	local irisSize = math.max(0.11, hs.Y * 0.21)
	local spinWelds: { Weld } = {}

	for _, sideSign in { -1, 1 } do
		local iris = Instance.new("Part")
		iris.Name = if sideSign < 0 then "SharinganEyeL" else "SharinganEyeR"
		iris.Shape = Enum.PartType.Cylinder
		iris.Size = Vector3.new(0.045, irisSize, irisSize)
		iris.Material = Enum.Material.Neon
		iris.Color = Color3.fromRGB(220, 22, 34)
		iris.CanCollide = false
		iris.CanQuery = false
		iris.CanTouch = false
		iris.Massless = true
		iris.Parent = folder

		local irisWeld = Instance.new("Weld")
		irisWeld.Name = "EyeBaseOffset"
		irisWeld.Part0 = head
		irisWeld.Part1 = iris
		irisWeld.C0 = CFrame.new(sideSign * eyeX, eyeY, zFront) * CFrame.Angles(0, math.rad(90), 0)
		irisWeld.Parent = iris
		table.insert(spinWelds, irisWeld)

		local pupil = Instance.new("Part")
		pupil.Name = "Pupil"
		pupil.Shape = Enum.PartType.Cylinder
		pupil.Size = Vector3.new(0.055, irisSize * 0.34, irisSize * 0.34)
		pupil.Material = Enum.Material.SmoothPlastic
		pupil.Color = Color3.fromRGB(14, 12, 16)
		pupil.CanCollide = false
		pupil.CanQuery = false
		pupil.CanTouch = false
		pupil.Massless = true
		pupil.Parent = folder

		local pWeld = Instance.new("Weld")
		pWeld.Part0 = iris
		pWeld.Part1 = pupil
		pWeld.C0 = CFrame.new(0.008, 0, 0)
		pWeld.Parent = pupil

		for t = 1, 3 do
			local ang = ((t - 1) / 3) * math.pi * 2
			local rTomoe = irisSize * 0.31
			local tomoe = Instance.new("Part")
			tomoe.Name = "Tomoe" .. tostring(t)
			tomoe.Shape = Enum.PartType.Ball
			tomoe.Size = Vector3.new(0.052, irisSize * 0.16, irisSize * 0.16)
			tomoe.Material = Enum.Material.SmoothPlastic
			tomoe.Color = Color3.fromRGB(14, 12, 16)
			tomoe.CanCollide = false
			tomoe.CanQuery = false
			tomoe.CanTouch = false
			tomoe.Massless = true
			tomoe.Parent = folder

			local tWeld = Instance.new("Weld")
			tWeld.Part0 = iris
			tWeld.Part1 = tomoe
			tWeld.C0 = CFrame.new(0.009, math.cos(ang) * rTomoe, math.sin(ang) * rTomoe)
			tWeld.Parent = tomoe
		end
	end

	return folder, spinWelds
end

local function createSharinganScreenVignette(localPlayer: Player): ScreenGui?
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local existing = playerGui:FindFirstChild("SharinganScreenVignette")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "SharinganScreenVignette"
	gui.DisplayOrder = 1
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.Parent = playerGui

	local edges = {
		{ Pos = UDim2.fromScale(0, 0), Size = UDim2.new(1, 0, 0.12, 0), Rot = 90 },
		{ Pos = UDim2.fromScale(0, 0.88), Size = UDim2.new(1, 0, 0.12, 0), Rot = -90 },
		{ Pos = UDim2.fromScale(0, 0), Size = UDim2.new(0.08, 0, 1, 0), Rot = 0 },
		{ Pos = UDim2.fromScale(0.92, 0), Size = UDim2.new(0.08, 0, 1, 0), Rot = 180 },
	}
	for _, cfg in edges do
		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = Color3.fromRGB(165, 12, 22)
		bar.BorderSizePixel = 0
		bar.Position = cfg.Pos
		bar.Size = cfg.Size
		bar.Parent = gui

		local grad = Instance.new("UIGradient")
		grad.Rotation = cfg.Rot
		grad.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.56),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		grad.Parent = bar
	end

	return gui
end

function SasukeVFX.StopSharinganVisual(character: Model)
	local session = sharinganSessions[character]
	if session then
		session.Token += 1
		sharinganSessions[character] = nil
		if session.SpinConn then
			session.SpinConn:Disconnect()
			session.SpinConn = nil
		end
		if session.VisionConn then
			session.VisionConn:Disconnect()
			session.VisionConn = nil
		end
		if session.EyeFolder and session.EyeFolder.Parent then
			session.EyeFolder:Destroy()
		end
		if session.HighlightFolder and session.HighlightFolder.Parent then
			session.HighlightFolder:Destroy()
		end
		if session.ScreenVignette and session.ScreenVignette.Parent then
			session.ScreenVignette:Destroy()
		end
		if session.IsLocal then
			local cc = Lighting:FindFirstChild("SasukeSharinganCC")
			if cc and cc:IsA("ColorCorrectionEffect") then
				local tween = TweenService:Create(cc, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					TintColor = Color3.fromRGB(255, 255, 255),
					Contrast = 0,
					Saturation = 0,
					Brightness = 0,
				})
				tween:Play()
				Debris:AddItem(cc, 0.26)
			end
		end
	else
		local leftoverEyes = character:FindFirstChild("SasukeSharinganEyes")
		if leftoverEyes then
			leftoverEyes:Destroy()
		end
	end
end

function SasukeVFX.StartSharinganVisual(character: Model, duration: number, isLocalPlayer: boolean)
	SasukeVFX.StopSharinganVisual(character)
	SasukeVFX.SpawnSharinganActivation(character)

	local eyeFolder, spinWelds = createSharinganEyesRig(character)
	sharinganTokenCounter += 1
	local myToken = sharinganTokenCounter

	local session: SharinganVisualSession = {
		Token = myToken,
		IsLocal = isLocalPlayer,
		EyeFolder = eyeFolder,
		SpinConn = nil,
		VisionConn = nil,
		HighlightFolder = nil,
		ScreenVignette = nil,
	}
	sharinganSessions[character] = session

	local head = character:FindFirstChild("Head") :: BasePart?
	if head and #spinWelds > 0 then
		local baseC0s: { CFrame } = {}
		for i, w in spinWelds do
			baseC0s[i] = w.C0
		end
		local started = os.clock()
		session.SpinConn = RunService.Heartbeat:Connect(function()
			if sharinganSessions[character] ~= session or not character.Parent then
				SasukeVFX.StopSharinganVisual(character)
				return
			end
			local angle = (os.clock() - started) * 2.8
			for i, w in spinWelds do
				if w.Parent then
					w.C0 = baseC0s[i] * CFrame.Angles(angle, 0, 0)
				end
			end
		end)
	end

	if isLocalPlayer then
		local existingCC = Lighting:FindFirstChild("SasukeSharinganCC")
		if existingCC then
			existingCC:Destroy()
		end
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "SasukeSharinganCC"
		cc.TintColor = Color3.fromRGB(255, 255, 255)
		cc.Contrast = 0
		cc.Saturation = 0
		cc.Brightness = 0
		cc.Parent = Lighting
		TweenService:Create(cc, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			TintColor = Color3.fromRGB(255, 202, 208),
			Contrast = 0.08,
			Saturation = 0.14,
			Brightness = -0.02,
		}):Play()

		local lp = Players.LocalPlayer
		if lp then
			session.ScreenVignette = createSharinganScreenVignette(lp)
		end

		local hlFolder = Instance.new("Folder")
		hlFolder.Name = "SasukeSharinganHighlights"
		hlFolder.Parent = makeVFXFolder()
		session.HighlightFolder = hlFolder

		local activeHighlights: { [Instance]: Highlight } = {}
		local lastScan = 0

		session.VisionConn = RunService.Heartbeat:Connect(function()
			if sharinganSessions[character] ~= session or not character.Parent or character:GetAttribute("SharinganActive") ~= true then
				SasukeVFX.StopSharinganVisual(character)
				return
			end

			local now = os.clock()
			if (now - lastScan) < 0.08 then
				return
			end
			lastScan = now

			local charRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not charRoot then
				return
			end
			local origin = charRoot.Position

			local candidates: { { Inst: Instance, Dist: number, IsEnemy: boolean, IsAttacking: boolean } } = {}
			local enemyCount = 0
			for _, child in Workspace:GetChildren() do
				if child:IsA("Model") and child ~= character and child.Name ~= "SasukeSharinganHighlights" then
					local hum = child:FindFirstChildOfClass("Humanoid")
					local cRoot = child:FindFirstChild("HumanoidRootPart") :: BasePart?
					if hum and hum.Health > 0 and cRoot then
						local d = (cRoot.Position - origin).Magnitude
						if d <= 185 then
							table.insert(candidates, {
								Inst = child,
								Dist = d,
								IsEnemy = true,
								IsAttacking = child:GetAttribute("State") == Constants.States.Attacking,
							})
							enemyCount += 1
						end
					end
				end
			end

			local vfxFolder = Workspace:FindFirstChild("AnimeVFXFolder")
			local vfxCandidates: { { Inst: Instance, Dist: number } } = {}
			if vfxFolder then
				for _, item in vfxFolder:GetChildren() do
					if item ~= hlFolder and isHighlightableVfxInstance(item) then
						local p = if item:IsA("BasePart")
							then item.Position
							elseif item:IsA("Model") then item:GetPivot().Position
							else nil
						if p then
							local d = (p - origin).Magnitude
							if d <= 165 then
								table.insert(vfxCandidates, { Inst = item, Dist = d })
							end
						end
					end
				end
			end

			table.sort(candidates, function(a, b)
				return a.Dist < b.Dist
			end)
			table.sort(vfxCandidates, function(a, b)
				return a.Dist < b.Dist
			end)

			local wanted: { [Instance]: { Fill: Color3, Outline: Color3, FillT: number, OutT: number } } = {}
			local maxEnemies = math.min(#candidates, 12)
			for i = 1, maxEnemies do
				local entry = candidates[i]
				local fillCol = if entry.IsAttacking then Color3.fromRGB(255, 55, 55) else Color3.fromRGB(220, 40, 48)
				local outCol = if entry.IsAttacking then Color3.fromRGB(255, 220, 120) else Color3.fromRGB(255, 90, 96)
				wanted[entry.Inst] = {
					Fill = fillCol,
					Outline = outCol,
					FillT = if entry.IsAttacking then 0.62 else 0.78,
					OutT = 0.08,
				}
			end

			local maxVfx = math.min(#vfxCandidates, 26 - math.min(enemyCount, 12))
			for i = 1, maxVfx do
				local item = vfxCandidates[i].Inst
				wanted[item] = {
					Fill = Color3.fromRGB(255, 95, 55),
					Outline = Color3.fromRGB(255, 210, 95),
					FillT = 0.74,
					OutT = 0.14,
				}
			end

			for inst, hl in pairs(activeHighlights) do
				if not inst.Parent or not wanted[inst] then
					hl:Destroy()
					activeHighlights[inst] = nil
				end
			end

			for inst, style in pairs(wanted) do
				local hl = activeHighlights[inst]
				if not hl or not hl.Parent then
					hl = Instance.new("Highlight")
					hl.Name = "SharinganVisionHL"
					hl.DepthMode = Enum.HighlightDepthMode.Occluded
					hl.Adornee = inst
					hl.Parent = hlFolder
					activeHighlights[inst] = hl
				end
				hl.FillColor = style.Fill
				hl.OutlineColor = style.Outline
				hl.FillTransparency = style.FillT
				hl.OutlineTransparency = style.OutT
			end
		end)
	end

	task.delay(duration + 0.5, function()
		if sharinganSessions[character] == session and character:GetAttribute("SharinganActive") ~= true then
			SasukeVFX.StopSharinganVisual(character)
		end
	end)
end

function SasukeVFX.SpawnSharinganCopyFlash(character: Model, target: Model?)
	local head = (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not head then
		return
	end
	local sharinganRed = Color3.fromRGB(230, 28, 38)
	local eyeOrigin = head.CFrame * CFrame.new(0, 0.14, -0.52)
	AnimeVFX.FlashCharacterRim(character, sharinganRed, 0.24)
	AnimeVFX.SpawnShockwaveRing(eyeOrigin * CFrame.Angles(math.rad(90), 0, 0), 0.2, 2.8, 0.35, Color3.fromRGB(255, 180, 185), 0.20)

	if target and target.Parent then
		local tHead = (target:FindFirstChild("Head") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
		if tHead then
			local delta = tHead.Position - eyeOrigin.Position
			if delta.Magnitude > 0.5 then
				local linkCF = CFrame.lookAt((eyeOrigin.Position + tHead.Position) * 0.5, eyeOrigin.Position)
				AnimeVFX.SpawnBeamSegment(
					linkCF.Position,
					(eyeOrigin.Position - tHead.Position).Unit,
					delta.Magnitude,
					0.12,
					sharinganRed,
					0.18
				)
			end
		end
	end
end

return SasukeVFX
