--!strict

-- VFX próprios do Sasuke Uchiha (Naruto Clássico):
-- * Shuriken / Kunai em leque shotgun + Fūma Shuriken com fio ninja retrátil;
-- * Jutsu Bola de Fogo seguindo a paleta de chamas 4-tons (FIRE_WHITE / CORE / MID / OUTER) e cunhas 3D do Natsu;
-- * Chidori na mão esquerda com arcos elétricos estridentes;
-- * Shishi Rendan (Rajada de Leões) com cortes aéreos inclinados e impacto no chão.
-- Zero ParticleEmitter — 100% geometria 3D + pool do AnimeVFX.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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
	AnimeVFX.AttachLimbTrail(character, limbName, CHIDORI_WHITE, CHIDORI_BLUE, if isFinisher then 0.34 else 0.22, if isFinisher then 0.96 else 0.68)
end

function SasukeVFX.SpawnM1Slash(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	local tilt = if comboStep == 1
		then CFrame.Angles(0, 0, math.rad(-16))
		elseif comboStep == 2 then CFrame.Angles(0, 0, math.rad(16))
		elseif comboStep == 3 then CFrame.Angles(0, 0, math.rad(-68))
		elseif comboStep == 4 then CFrame.Angles(0, 0, math.rad(22))
		else CFrame.identity
	local cf = root.CFrame * CFrame.new(0, 0.25, -2.5) * tilt
	if isFinisher then
		AnimeVFX.SpawnShockwaveRing(cf * CFrame.Angles(math.rad(90), 0, 0), 0.9, 5.2, 0.72, CHIDORI_BLUE, 0.24)
		AnimeVFX.SpawnSparkShards(cf.Position, 8, CHIDORI_WHITE, CHIDORI_BLUE, 24, 0.65, 0.1)
	else
		AnimeVFX.SpawnCrescentSlash(cf, 1.3, 3.6, 155, 0.50, CHIDORI_WHITE, CHIDORI_BLUE, 0.18, if comboStep == 2 then -30 else 30)
	end
end

-- ============================================================================
-- SKILL 1: KUNAI & SHURIKEN SHOTGUN + FŪMA SHURIKEN COM FIO NINJA
-- ============================================================================

type RigPartEntry = {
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

local function attachWeaponTrail(part: BasePart, p0: Vector3, p1: Vector3, c0: Color3, c1: Color3, lifetime: number): Trail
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

local function createKunaiRig(parent: Instance, initialCF: CFrame): (Model, BasePart, { RigPartEntry }, Trail)
	local model = Instance.new("Model")
	model.Name = "SasukeKunaiModel"
	local entries: { RigPartEntry } = {}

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

	-- Cabo cilíndrico branco enrolado (eixo local X do Cylinder alinhado ao eixo Z)
	local handle = makePart("KunaiHandle", Vector3.new(0.72, 0.11, 0.11), CFrame.new(0, 0, 0.40) * CFrame.Angles(0, math.rad(90), 0), KUNAI_WRAP, Enum.Material.Fabric, Enum.PartType.Cylinder)
	makePart("HandleStrapA", Vector3.new(0.07, 0.122, 0.122), CFrame.new(0, 0, 0.12) * CFrame.Angles(0, math.rad(90), 0), KUNAI_STRAP, Enum.Material.Metal, Enum.PartType.Cylinder)
	makePart("HandleStrapB", Vector3.new(0.07, 0.122, 0.122), CFrame.new(0, 0, 0.68) * CFrame.Angles(0, math.rad(90), 0), KUNAI_STRAP, Enum.Material.Metal, Enum.PartType.Cylinder)
	makePart("KunaiCollar", Vector3.new(0.16, 0.09, 0.08), CFrame.new(0, 0, 0.02), SHURIKEN_DARK, Enum.Material.Metal)

	-- Argola oca do pomo no final do cabo (+Z), aberta no plano X-Z
	local ringR = 0.125
	local ringCenter = Vector3.new(0, 0, 0.90)
	for i = 0, 7 do
		local ang = math.rad(i * 45)
		local segCF = CFrame.new(ringCenter) * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0, -ringR)
		makePart("PommelRing" .. i, Vector3.new(0.115, 0.055, 0.052), segCF, SHURIKEN_DARK, Enum.Material.Metal)
	end

	-- Lâmina em losango afiada: núcleo escuro + fio de corte prateado polido apontando para -Z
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
	local trail = attachWeaponTrail(trailPivot, Vector3.new(-0.19, 0, 0), Vector3.new(0.19, 0, 0), WIND_TRAIL_HEAD, WIND_TRAIL_TAIL, 0.14)

	model.PrimaryPart = handle
	model.Parent = parent
	return model, handle, entries, trail
end

local function createSmallShurikenRig(parent: Instance, initialCF: CFrame): (Model, BasePart, { RigPartEntry }, Trail)
	local model = Instance.new("Model")
	model.Name = "SasukeSmallShurikenModel"
	local entries: { RigPartEntry } = {}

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

	-- Núcleo invisível para referência de posição e rastro de vento plano no disco X-Z
	local core = makePart("ShurikenCore", Vector3.new(0.14, 0.04, 0.14), CFrame.identity, SHURIKEN_DARK)
	core.Transparency = 1

	-- Anel central oco (furo característico das shurikens clássicas do anime)
	local ringR = 0.18
	for k = 0, 7 do
		local segCF = CFrame.Angles(0, math.rad(k * 45), 0) * CFrame.new(0, 0, -ringR)
		makePart("CenterRing" .. k, Vector3.new(0.165, 0.068, 0.072), segCF, SHURIKEN_DARK)
	end

	-- 4 pontas coplanares em forma de estrela metálica: corpo escuro + gume prateado afiado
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

	local trail = attachWeaponTrail(core, Vector3.new(-0.34, 0, 0), Vector3.new(0.34, 0, 0), WIND_TRAIL_HEAD, WIND_TRAIL_TAIL, 0.14)

	model.PrimaryPart = core
	model.Parent = parent
	return model, core, entries, trail
end

local function createShotgunRig(isKunai: boolean, parent: Instance, initialCF: CFrame): (Model, BasePart, { RigPartEntry }, Trail)
	if isKunai then
		return createKunaiRig(parent, initialCF)
	end
	return createSmallShurikenRig(parent, initialCF)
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
		SasukeVFX.StopShotgunProjectile(item.ProjId, nil)
		local origin = item.Origin or startPos
		local dir = if item.Dir.Magnitude > 0.05 then item.Dir.Unit else Vector3.new(0, 0, -1)
		local baseRot = CFrame.lookAt(origin, origin + dir).Rotation
		local isKunai = item.IsKunai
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
		activeShotgunProjs[item.ProjId] = st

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
				SasukeVFX.StopShotgunProjectile(item.ProjId, nil)
			end
		end)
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
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hand then
		return
	end

	local vfxFolder = makeVFXFolder()
	local previewCore = Instance.new("Part")
	previewCore.Name = "ChidoriChargeCore"
	previewCore.Shape = Enum.PartType.Ball
	previewCore.Size = Vector3.new(0.12, 0.12, 0.12)
	previewCore.Color = CHIDORI_WHITE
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

	local t0 = os.clock()
	local lastArcAt = 0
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
				AnimeVFX.SpawnShockwaveRing(CFrame.new(palm), 0.85, 5.4, 0.55, CHIDORI_BLUE, 0.22)
				AnimeVFX.SpawnLightningArcs(palm, 8, CHIDORI_WHITE, CHIDORI_BLUE, 3.6, 0.10, 0.18)
				AnimeVFX.SpawnSparkShards(palm, 12, CHIDORI_WHITE, CHIDORI_BLUE, 26, 0.42, 0.05)
			end
			cleanup()
			return
		end

		local palmPos = (hand.CFrame * CFrame.new(0, -0.44, -0.06)).Position
		previewCore.CFrame = CFrame.new(palmPos)
		previewShell.CFrame = CFrame.new(palmPos)

		if p < 0.36 then
			-- Fase 1: pequenas faíscas surgindo discretamente na mão apontada para o chão
			previewCore.Transparency = 1
			previewShell.Transparency = 1
			light.Brightness = 0.6 + p * 2.5
			if (now - lastArcAt) >= 0.11 then
				lastArcAt = now
				AnimeVFX.SpawnLightningArcs(palmPos, 2, CHIDORI_WHITE, CHIDORI_BLUE, 0.95 + p * 0.9, 0.036, 0.09)
				if math.random() < 0.65 then
					AnimeVFX.SpawnSparkShards(palmPos, 2, CHIDORI_WHITE, CHIDORI_BLUE, 10, 0.20, 0)
				end
			end
		elseif p < 0.75 then
			-- Fase 2: faíscas intensificando cada vez mais rápido + pequeno ponto de luz concentrado
			local sub = math.clamp((p - 0.36) / 0.39, 0, 1)
			local tinySz = 0.16 + 0.24 * sub
			previewCore.Size = Vector3.new(tinySz, tinySz, tinySz)
			previewShell.Size = Vector3.new(tinySz * 1.65, tinySz * 1.65, tinySz * 1.65)
			previewCore.Transparency = 0.68 - 0.42 * sub
			previewShell.Transparency = 0.84 - 0.34 * sub
			light.Range = 16 + 4 * sub
			light.Brightness = 1.6 + 2.4 * sub

			local interval = 0.072 - 0.042 * sub
			if (now - lastArcAt) >= interval then
				lastArcAt = now
				AnimeVFX.SpawnLightningArcs(palmPos, if sub > 0.5 then 4 else 3, CHIDORI_WHITE, CHIDORI_BLUE, 1.55 + sub * 1.35, 0.055 + 0.025 * sub, 0.11)
				AnimeVFX.SpawnSparkShards(palmPos, 3, CHIDORI_WHITE, CHIDORI_BLUE, 15, 0.24, 0)
			end
			if root and root.Parent and (now - lastGroundSparkAt) >= 0.16 then
				lastGroundSparkAt = now
				local gPos = Vector3.new(palmPos.X, root.Position.Y - 2.6, palmPos.Z)
				AnimeVFX.SpawnLightningArcs(gPos, 2, CHIDORI_WHITE, CHIDORI_BLUE, 1.8, 0.045, 0.10)
			end
		else
			-- Fase 3: CLARÃO repentino surgindo na mão (Chidori completo condensado)
			local sub = math.clamp((p - 0.75) / 0.25, 0, 1)
			if not didFlash then
				didFlash = true
				AnimeVFX.FlashCharacterRim(character, CHIDORI_WHITE, 0.32)
				AnimeVFX.SpawnCelBurst(palmPos, 1.0, 6.2, CHIDORI_WHITE, CHIDORI_BLUE, 0.24, 14)
				AnimeVFX.SpawnShockwaveRing(CFrame.new(palmPos) * CFrame.Angles(math.rad(90), 0, 0), 0.5, 4.8, 0.45, CHIDORI_WHITE, 0.20)
				AnimeVFX.SpawnLightningArcs(palmPos, 7, CHIDORI_WHITE, CHIDORI_BLUE, 3.1, 0.085, 0.16)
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

			if (now - lastArcAt) >= 0.032 then
				lastArcAt = now
				AnimeVFX.SpawnLightningArcs(palmPos, 5, CHIDORI_WHITE, CHIDORI_BLUE, 3.0 + sub * 0.6, 0.082, 0.12)
				AnimeVFX.SpawnCrescentSlash(
					CFrame.new(palmPos) * CFrame.Angles(math.random() * 6.28, math.random() * 6.28, math.random() * 6.28),
					0.85,
					2.1,
					130,
					0.24,
					CHIDORI_WHITE,
					CHIDORI_BLUE,
					0.10,
					42
				)
			end
		end
	end)
end

function SasukeVFX.AttachChidoriHand(character: Model, holdDuration: number)
	SasukeVFX.DismissChidoriHand(character, false)
	local hand = (character:FindFirstChild("LeftHand") or character:FindFirstChild("LeftLowerArm")) :: BasePart?
	if not hand then
		return
	end

	local folder = makeVFXFolder()
	local orbCore = Instance.new("Part")
	orbCore.Name = "ChidoriCore"
	orbCore.Shape = Enum.PartType.Ball
	orbCore.Size = Vector3.new(1.18, 1.18, 1.18)
	orbCore.Color = CHIDORI_WHITE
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
	orbShell.Transparency = 0.30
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

	AnimeVFX.AttachLimbTrail(character, hand.Name, CHIDORI_WHITE, CHIDORI_BLUE, holdDuration, 1.15)

	local st: ActiveChidoriState = {
		Core = orbCore,
		Shell = orbShell,
		Hand = hand,
		Conn = nil,
		Closed = false,
	}
	activeChidoris[character] = st

	local t0 = os.clock()
	local lastBurst = 0
	local lastSparks = 0
	st.Conn = RunService.RenderStepped:Connect(function()
		if st.Closed or not character.Parent or not hand.Parent then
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
		if (now - lastBurst) >= 0.036 and orbCore.Parent then
			lastBurst = now
			AnimeVFX.SpawnLightningArcs(orbCore.Position, 5, CHIDORI_WHITE, CHIDORI_BLUE, 3.25, 0.09, 0.11)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(orbCore.Position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), 0.72, 2.45, 0.24, CHIDORI_BLUE, 0.12)
		end
		if (now - lastSparks) >= 0.085 and orbCore.Parent then
			lastSparks = now
			AnimeVFX.SpawnSparkShards(orbCore.Position, 3, CHIDORI_WHITE, CHIDORI_BLUE, 20, 0.22, 0.02)
		end
		if elapsed >= holdDuration + 0.5 then
			SasukeVFX.DismissChidoriHand(character, true)
		end
	end)
end

function SasukeVFX.SpawnChidoriImpact(target: Model, pos: Vector3, aimDir: Vector3)
	local fwd = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local pierceCF = CFrame.lookAt(pos, pos + fwd)
	AnimeVFX.PlayImpactFrame(CHIDORI_BLUE, 0.075, true)
	AnimeVFX.FlashSpeedLines(CHIDORI_BLUE, 0.34, 0.86)
	AnimeVFX.FlashCharacterRim(target, CHIDORI_WHITE, 0.48)
	AnimeVFX.SpawnCelBurst(pos, 2.4, 14.0, CHIDORI_WHITE, CHIDORI_BLUE, 0.38, 22)
	AnimeVFX.SpawnLightningArcs(pos, 14, CHIDORI_WHITE, CHIDORI_BLUE, 7.6, 0.13, 0.28)
	AnimeVFX.SpawnShockwaveRing(pierceCF, 1.5, 14.5, 1.15, CHIDORI_BLUE, 0.30)
	AnimeVFX.SpawnShockwaveRing(pierceCF * CFrame.Angles(math.rad(68), math.random() * 3.14, 0), 1.2, 11.0, 0.85, CHIDORI_WHITE, 0.26)
	AnimeVFX.SpawnCrescentSlash(pierceCF * CFrame.Angles(0, 0, math.rad(28)), 2.0, 7.4, 175, 0.85, CHIDORI_WHITE, CHIDORI_BLUE, 0.22, 42)
	AnimeVFX.SpawnSparkShards(pos, 14, CHIDORI_WHITE, CHIDORI_BLUE, 34, 0.45, 0.08)
	AnimeVFX.SpawnGroundCrater(pos - Vector3.new(0, 1.8, 0), 6.2, 10)
	AnimeVFX.SpawnGroundCrack(pos - Vector3.new(0, 1.8, 0), fwd, 13.5, CHIDORI_BLUE)
end

-- ============================================================================
-- SKILL 4: RAJADA DE LEÕES / SHISHI RENDAN (Dc2HrGjWwos)
-- ============================================================================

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
	local airMidY = math.max(10.0, dropY + 10.6)

	AnimeVFX.AttachLimbTrail(attacker, if attacker:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg", CHIDORI_WHITE, CHIDORI_BLUE, total * 0.92, 0.95)
	AnimeVFX.AttachLimbTrail(attacker, if attacker:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm", CHIDORI_WHITE, CHIDORI_BLUE, total * 0.65, 0.72)

	local upkickDone = false
	local kageDone = false
	local strike1Done = false
	local strike2Done = false
	local strike3Done = false
	local apexDone = false
	local smashDone = false

	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - t0
		local u = math.clamp(elapsed / total, 0, 1)

		if not upkickDone and u >= F.Upkick then
			upkickDone = true
			local p = (originCF * CFrame.new(0, 1.1, -4.0)).Position
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 1.0, -3.4) * CFrame.Angles(0, 0, math.rad(82)), 1.4, 5.8, 175, 0.80, CHIDORI_WHITE, CHIDORI_BLUE, 0.22, 36)
			AnimeVFX.SpawnDustBurst(originCF.Position - Vector3.new(0, 2.0, 0), nil, 8)
			AnimeVFX.SpawnSparkShards(p, 8, CHIDORI_WHITE, CHIDORI_BLUE, 24, 0.42, 0.1)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, CHIDORI_BLUE, 0.18)
			end
		end

		if not kageDone and u >= F.KageBuyo then
			kageDone = true
			local p = (originCF * CFrame.new(0, airTopY + 0.35, -6.3)).Position
			AnimeVFX.SpawnAfterimage(attacker, UCHIHA_INK, 0.22)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(p) * CFrame.Angles(math.rad(14), 0, 0), 0.9, 5.4, 0.48, Color3.fromRGB(220, 238, 255), 0.20)
		end

		if not strike1Done and u >= F.AirStrike1 then
			strike1Done = true
			local p = (originCF * CFrame.new(0.28, airMidY + 1.3, -8.3)).Position
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0.2, airMidY + 1.3, -7.8) * CFrame.Angles(0, 0, math.rad(18)), 1.2, 4.8, 155, 0.58, CHIDORI_WHITE, CHIDORI_BLUE, 0.18, -28)
			AnimeVFX.SpawnSparkShards(p, 6, CHIDORI_WHITE, CHIDORI_BLUE, 20, 0.36, 0.1)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, CHIDORI_WHITE, 0.14)
			end
		end

		if not strike2Done and u >= F.AirStrike2 then
			strike2Done = true
			local p = (originCF * CFrame.new(-0.24, airMidY + 0.2, -8.5)).Position
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(-0.2, airMidY + 0.2, -7.8) * CFrame.Angles(0, 0, math.rad(-24)), 1.2, 5.0, 165, 0.60, CHIDORI_WHITE, CHIDORI_BLUE, 0.18, 28)
			AnimeVFX.SpawnSparkShards(p, 7, CHIDORI_WHITE, CHIDORI_BLUE, 22, 0.38, 0.1)
		end

		if not strike3Done and u >= F.AirStrike3 then
			strike3Done = true
			local p = (originCF * CFrame.new(0, airMidY - 1.1, -8.8)).Position
			AnimeVFX.SpawnShockwaveRing(CFrame.new(p), 1.0, 6.2, 0.55, CHIDORI_BLUE, 0.22)
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, airMidY - 0.8, -8.0) * CFrame.Angles(0, 0, math.rad(76)), 1.4, 5.6, 180, 0.68, CHIDORI_WHITE, CHIDORI_BLUE, 0.20, 38)
		end

		if not apexDone and u >= F.SlamApex then
			apexDone = true
			local topP = (originCF * CFrame.new(0, airTopY + 1.9, -8.8)).Position
			AnimeVFX.SpawnAfterimage(attacker, UCHIHA_INK, 0.20)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(topP) * CFrame.Angles(math.rad(76), 0, 0), 1.1, 6.8, 0.54, CHIDORI_WHITE, 0.20)
		end

		if not smashDone and u >= F.HeelSmash then
			smashDone = true
			local slamPos = (originCF * CFrame.new(0, dropY - 2.6, -8.8)).Position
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
			for r = 1, 8 do
				local ang = (r / 8) * math.pi * 2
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

return SasukeVFX
