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

local function createKunaiRig(parent: Instance): (Model, Part)
	local model = Instance.new("Model")
	model.Name = "SasukeKunaiModel"
	local core = Instance.new("Part")
	core.Name = "KunaiCore"
	core.Size = Vector3.new(0.16, 0.16, 0.85)
	core.Color = Color3.fromRGB(32, 34, 46)
	core.Material = Enum.Material.Fabric
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.Massless = true
	core.CastShadow = false
	core.Parent = model

	local function addPart(name: string, size: Vector3, localCF: CFrame, col: Color3, mat: Enum.Material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = col
		p.Material = mat
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = core.CFrame * localCF
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = core
		w.Part1 = p
		w.Parent = p
		return p
	end

	addPart("KunaiRing", Vector3.new(0.24, 0.24, 0.14), CFrame.new(0, 0, 0.50), Color3.fromRGB(185, 194, 210), Enum.Material.Metal)
	addPart("KunaiBlade", Vector3.new(0.32, 0.08, 0.95), CFrame.new(0, 0, -0.78), Color3.fromRGB(165, 176, 196), Enum.Material.Metal)
	addPart("KunaiTip", Vector3.new(0.20, 0.07, 0.52), CFrame.new(0, 0, -1.25), CHIDORI_WHITE, Enum.Material.Neon)

	model.PrimaryPart = core
	model.Parent = parent
	return model, core
end

local function createSmallShurikenRig(parent: Instance): (Model, Part)
	local model = Instance.new("Model")
	model.Name = "SasukeSmallShurikenModel"

	local hub = Instance.new("Part")
	hub.Name = "ShurikenHub"
	hub.Shape = Enum.PartType.Cylinder
	hub.Size = Vector3.new(0.10, 0.42, 0.42)
	hub.Color = Color3.fromRGB(36, 40, 52)
	hub.Material = Enum.Material.Metal
	hub.CanCollide = false
	hub.CanQuery = false
	hub.CanTouch = false
	hub.Massless = true
	hub.CastShadow = false
	hub.CFrame = CFrame.Angles(0, 0, math.rad(90))
	hub.Parent = model

	for i = 0, 3 do
		local rot = CFrame.Angles(math.rad(i * 90), 0, 0)
		local p = Instance.new("Part")
		p.Name = "Point" .. tostring(i)
		p.Size = Vector3.new(0.06, 0.62, 0.22)
		p.Color = Color3.fromRGB(205, 216, 232)
		p.Material = Enum.Material.Metal
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = hub.CFrame * rot * CFrame.new(0, 0.44, 0.08) * CFrame.Angles(math.rad(-20), 0, 0)
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = hub
		w.Part1 = p
		w.Parent = p
	end

	model.PrimaryPart = hub
	model.Parent = parent
	return model, hub
end

local function createFuumaRig(parent: Instance, scale: number): (Model, Part)
	local s = scale or 1.0
	local model = Instance.new("Model")
	model.Name = "SasukeFuumaModel"

	local steelCol = Color3.fromRGB(220, 228, 242)
	local darkIron = Color3.fromRGB(26, 28, 40)
	local hub = Instance.new("Part")
	hub.Name = "FuumaHub"
	hub.Shape = Enum.PartType.Cylinder
	hub.Size = Vector3.new(0.22 * s, 0.96 * s, 0.96 * s)
	hub.Color = darkIron
	hub.Material = Enum.Material.Metal
	hub.CanCollide = false
	hub.CanQuery = false
	hub.CanTouch = false
	hub.Massless = true
	hub.CastShadow = false
	hub.CFrame = CFrame.Angles(0, 0, math.rad(90))
	hub.Parent = model

	local function attachPart(name: string, size: Vector3, localCF: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape or Enum.PartType.Block
		p.Size = size
		p.Color = col
		p.Material = mat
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
		return p
	end

	attachPart("CenterRivet", Vector3.new(0.28 * s, 0.44 * s, 0.44 * s), CFrame.identity, CHIDORI_BLUE, Enum.Material.Neon, Enum.PartType.Cylinder)
	for i = 0, 3 do
		local dirCF = CFrame.Angles(math.rad(i * 90), 0, 0)
		attachPart("BladeSpine" .. i, Vector3.new(0.14 * s, 1.65 * s, 0.36 * s), dirCF * CFrame.new(0, 1.38 * s, 0.24 * s) * CFrame.Angles(math.rad(-22), 0, 0), darkIron, Enum.Material.Metal)
		attachPart("BladeEdge" .. i, Vector3.new(0.08 * s, 1.85 * s, 0.16 * s), dirCF * CFrame.new(0, 1.56 * s, 0.36 * s) * CFrame.Angles(math.rad(-26), 0, 0), steelCol, Enum.Material.Metal)
		attachPart("BladeTip" .. i, Vector3.new(0.07 * s, 0.72 * s, 0.20 * s), dirCF * CFrame.new(0, 2.24 * s, 0.68 * s) * CFrame.Angles(math.rad(-42), 0, 0), CHIDORI_BLUE, Enum.Material.Neon)
	end

	model.PrimaryPart = hub
	model.Parent = parent
	return model, hub
end

local activeShotgunProjs: { [string]: { Model: Model, Core: Part, Conn: RBXScriptConnection?, Done: boolean } } = {}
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
	local pPos = hitPos or (if st.Core.Parent then st.Core.Position else nil)
	if st.Model.Parent then
		st.Model:Destroy()
	end
	if pPos then
		AnimeVFX.SpawnSparkShards(pPos, 5, CHIDORI_WHITE, CHIDORI_BLUE, 18, 0.28, 0)
	end
end

function SasukeVFX.SpawnShotgunVolley(
	startPos: Vector3,
	distance: number,
	duration: number,
	items: { { ProjId: string, Dir: Vector3, IsKunai: boolean } }
)
	local folder = makeVFXFolder()
	AnimeVFX.SpawnCrescentSlash(CFrame.lookAt(startPos, startPos + (if items[1] then items[1].Dir else Vector3.new(0, 0, -1))), 1.0, 4.2, 95, 0.55, CHIDORI_WHITE, CHIDORI_BLUE, 0.16, 18)

	for _, item in items do
		SasukeVFX.StopShotgunProjectile(item.ProjId, nil)
		local dir = if item.Dir.Magnitude > 0.05 then item.Dir.Unit else Vector3.new(0, 0, -1)
		local model, core = if item.IsKunai then createKunaiRig(folder) else createSmallShurikenRig(folder)
		core.Anchored = true

		local st = {
			Model = model,
			Core = core,
			Conn = nil :: RBXScriptConnection?,
			Done = false,
		}
		activeShotgunProjs[item.ProjId] = st

		local t0 = os.clock()
		local baseRot = CFrame.lookAt(startPos, startPos + dir).Rotation
		local isKunai = item.IsKunai
		st.Conn = RunService.RenderStepped:Connect(function()
			if st.Done then
				return
			end
			local elapsed = os.clock() - t0
			local p = math.clamp(elapsed / math.max(0.04, duration), 0, 1)
			local pos = startPos + dir * (distance * p)
			if isKunai then
				core.CFrame = CFrame.new(pos) * baseRot * CFrame.Angles(0, 0, elapsed * math.rad(1100))
			else
				core.CFrame = CFrame.new(pos) * baseRot * CFrame.Angles(0, elapsed * math.rad(1750), math.rad(90))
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
	if not hand then
		return
	end

	local vfxFolder = makeVFXFolder()
	local previewCore = Instance.new("Part")
	previewCore.Name = "ChidoriChargeCore"
	previewCore.Shape = Enum.PartType.Ball
	previewCore.Size = Vector3.new(0.15, 0.15, 0.15)
	previewCore.Color = CHIDORI_WHITE
	previewCore.Material = Enum.Material.Neon
	previewCore.Transparency = 0.9
	previewCore.Anchored = true
	previewCore.CanCollide = false
	previewCore.CanQuery = false
	previewCore.CanTouch = false
	previewCore.CastShadow = false
	previewCore.Parent = vfxFolder

	local previewShell = Instance.new("Part")
	previewShell.Name = "ChidoriChargeShell"
	previewShell.Shape = Enum.PartType.Ball
	previewShell.Size = Vector3.new(0.25, 0.25, 0.25)
	previewShell.Color = CHIDORI_BLUE
	previewShell.Material = Enum.Material.Neon
	previewShell.Transparency = 0.9
	previewShell.Anchored = true
	previewShell.CanCollide = false
	previewShell.CanQuery = false
	previewShell.CanTouch = false
	previewShell.CastShadow = false
	previewShell.Parent = vfxFolder

	local light = Instance.new("PointLight")
	light.Color = CHIDORI_BLUE
	light.Range = 18
	light.Brightness = 3.8
	light.Parent = previewCore

	local t0 = os.clock()
	local lastArcAt = 0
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
				local palm = (hand.CFrame * CFrame.new(0, -0.4, -0.05)).Position
				AnimeVFX.SpawnShockwaveRing(CFrame.new(palm), 0.7, 4.2, 0.45, CHIDORI_BLUE, 0.22)
				AnimeVFX.SpawnSparkShards(palm, 10, CHIDORI_WHITE, CHIDORI_BLUE, 20, 0.4, 0.05)
			end
			cleanup()
			return
		end

		local palmPos = (hand.CFrame * CFrame.new(0, -0.42, -0.06)).Position
		local grow = easeOutCubic(p)
		local pulse = 1 + math.sin(elapsed * 38) * 0.14
		local coreSz = (0.3 + 0.85 * grow) * pulse
		local shellSz = (0.5 + 1.35 * grow) * pulse

		previewCore.Size = Vector3.new(coreSz, coreSz, coreSz)
		previewShell.Size = Vector3.new(shellSz, shellSz, shellSz)
		previewCore.CFrame = CFrame.new(palmPos)
		previewShell.CFrame = CFrame.new(palmPos)
		previewCore.Transparency = 0.75 - 0.70 * grow
		previewShell.Transparency = 0.88 - 0.56 * grow

		if (now - lastArcAt) >= (0.095 - 0.05 * grow) then
			lastArcAt = now
			AnimeVFX.SpawnLightningArcs(palmPos, if grow > 0.5 then 4 else 2, CHIDORI_WHITE, CHIDORI_BLUE, 1.8 + grow * 1.9, 0.06 + grow * 0.04, 0.11)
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
	orbCore.Size = Vector3.new(1.12, 1.12, 1.12)
	orbCore.Color = CHIDORI_WHITE
	orbCore.Material = Enum.Material.Neon
	orbCore.Transparency = 0.05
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
	orbShell.Size = Vector3.new(1.72, 1.72, 1.72)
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
	light.Range = 20
	light.Brightness = 4.2
	light.Parent = orbCore

	local w1 = Instance.new("WeldConstraint")
	w1.Part0 = hand
	w1.Part1 = orbCore
	w1.Parent = orbCore

	local w2 = Instance.new("WeldConstraint")
	w2.Part0 = hand
	w2.Part1 = orbShell
	w2.Parent = orbShell

	AnimeVFX.AttachLimbTrail(character, hand.Name, CHIDORI_WHITE, CHIDORI_BLUE, holdDuration, 1.0)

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
	st.Conn = RunService.RenderStepped:Connect(function()
		if st.Closed or not character.Parent or not hand.Parent then
			SasukeVFX.DismissChidoriHand(character, false)
			return
		end
		local now = os.clock()
		local elapsed = now - t0
		local pulse = 1 + math.sin(elapsed * 32) * 0.10
		if orbShell.Parent then
			orbShell.Size = Vector3.new(1.72, 1.72, 1.72) * pulse
		end
		if (now - lastBurst) >= 0.048 and orbCore.Parent then
			lastBurst = now
			AnimeVFX.SpawnLightningArcs(orbCore.Position, 3, CHIDORI_WHITE, CHIDORI_BLUE, 2.8, 0.085, 0.11)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(orbCore.Position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), 0.72, 2.25, 0.24, CHIDORI_BLUE, 0.13)
		end
		if elapsed >= holdDuration + 0.5 then
			SasukeVFX.DismissChidoriHand(character, true)
		end
	end)
end

function SasukeVFX.SpawnChidoriImpact(target: Model, pos: Vector3, aimDir: Vector3)
	AnimeVFX.PlayImpactFrame(CHIDORI_BLUE, 0.065, true)
	AnimeVFX.FlashSpeedLines(CHIDORI_BLUE, 0.28, 0.75)
	AnimeVFX.FlashCharacterRim(target, CHIDORI_WHITE, 0.40)
	AnimeVFX.SpawnCelBurst(pos, 2.0, 12.0, CHIDORI_WHITE, CHIDORI_BLUE, 0.34, 18)
	AnimeVFX.SpawnLightningArcs(pos, 10, CHIDORI_WHITE, CHIDORI_BLUE, 6.2, 0.12, 0.24)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(pos), 1.4, 12.5, 1.0, CHIDORI_BLUE, 0.28)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(pos) * CFrame.Angles(math.rad(68), math.random() * 3.14, 0), 1.1, 9.6, 0.75, CHIDORI_WHITE, 0.24)
	AnimeVFX.SpawnGroundCrater(pos - Vector3.new(0, 1.8, 0), 5.4, 8)
	AnimeVFX.SpawnGroundCrack(pos - Vector3.new(0, 1.8, 0), aimDir, 10.5, CHIDORI_BLUE)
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
	local airTopY = math.max(12.8, dropY + 13.8)
	local airMidY = math.max(10.0, dropY + 10.6)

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
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 1.0, -3.4) * CFrame.Angles(0, 0, math.rad(78)), 1.4, 5.4, 175, 0.75, CHIDORI_WHITE, CHIDORI_BLUE, 0.22, 34)
			AnimeVFX.SpawnDustBurst(originCF.Position - Vector3.new(0, 2.0, 0), nil, 8)
			AnimeVFX.SpawnSparkShards(p, 8, CHIDORI_WHITE, CHIDORI_BLUE, 22, 0.42, 0.1)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, CHIDORI_BLUE, 0.18)
			end
		end

		if not kageDone and u >= F.KageBuyo then
			kageDone = true
			local p = (originCF * CFrame.new(0, airTopY, -6.4)).Position
			AnimeVFX.SpawnAfterimage(attacker, UCHIHA_INK, 0.22)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(p) * CFrame.Angles(math.rad(14), 0, 0), 0.9, 5.2, 0.45, Color3.fromRGB(220, 238, 255), 0.20)
		end

		if not strike1Done and u >= F.AirStrike1 then
			strike1Done = true
			local p = (originCF * CFrame.new(0.2, airMidY + 1.2, -8.2)).Position
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0.2, airMidY + 1.2, -7.8) * CFrame.Angles(0, 0, math.rad(18)), 1.2, 4.6, 155, 0.55, CHIDORI_WHITE, CHIDORI_BLUE, 0.18, -28)
			AnimeVFX.SpawnSparkShards(p, 6, CHIDORI_WHITE, CHIDORI_BLUE, 20, 0.36, 0.1)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, CHIDORI_WHITE, 0.12)
			end
		end

		if not strike2Done and u >= F.AirStrike2 then
			strike2Done = true
			local p = (originCF * CFrame.new(-0.2, airMidY + 0.4, -8.3)).Position
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(-0.2, airMidY + 0.4, -7.8) * CFrame.Angles(0, 0, math.rad(-24)), 1.2, 4.8, 165, 0.58, CHIDORI_WHITE, CHIDORI_BLUE, 0.18, 28)
			AnimeVFX.SpawnSparkShards(p, 6, CHIDORI_WHITE, CHIDORI_BLUE, 22, 0.38, 0.1)
		end

		if not strike3Done and u >= F.AirStrike3 then
			strike3Done = true
			local p = (originCF * CFrame.new(0, airMidY - 0.5, -8.4)).Position
			AnimeVFX.SpawnShockwaveRing(CFrame.new(p), 1.0, 5.8, 0.55, CHIDORI_BLUE, 0.22)
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, airMidY - 0.4, -7.8) * CFrame.Angles(0, 0, math.rad(72)), 1.4, 5.4, 180, 0.65, CHIDORI_WHITE, CHIDORI_BLUE, 0.20, 36)
		end

		if not apexDone and u >= F.SlamApex then
			apexDone = true
			local topP = (originCF * CFrame.new(0, airTopY + 1.8, -7.8)).Position
			AnimeVFX.SpawnShockwaveRing(CFrame.new(topP) * CFrame.Angles(math.rad(72), 0, 0), 1.1, 6.2, 0.50, CHIDORI_WHITE, 0.18)
		end

		if not smashDone and u >= F.HeelSmash then
			smashDone = true
			local slamPos = (originCF * CFrame.new(0, dropY - 2.6, -8.8)).Position
			AnimeVFX.PlayImpactFrame(CHIDORI_BLUE, 0.085, true)
			AnimeVFX.FlashSpeedLines(CHIDORI_BLUE, 0.36, 0.85)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, CHIDORI_WHITE, 0.40)
			end
			AnimeVFX.SpawnCelBurst(slamPos + Vector3.new(0, 1.3, 0), 2.4, 14.0, CHIDORI_WHITE, CHIDORI_BLUE, 0.40, 20)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 1.8, 16.5, 1.35, CHIDORI_BLUE, 0.38)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos + Vector3.new(0, 0.8, 0)), 1.4, 12.8, 1.0, CHIDORI_WHITE, 0.34)
			AnimeVFX.SpawnDustBurst(slamPos, Color3.fromRGB(230, 236, 245), 14)
			AnimeVFX.SpawnGroundCrater(slamPos, 6.6, 12)
			AnimeVFX.SpawnGroundCrack(slamPos, originCF.LookVector, 13.0, CHIDORI_BLUE)
		end

		if u >= 1 then
			conn:Disconnect()
		end
	end)
end

return SasukeVFX
