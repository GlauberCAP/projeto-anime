--!strict

-- VFX próprios do Naruto Clássico (fumaça de clones Kage Bunshin, Rasengan espiral azul e Manto da Kyuubi) - 100% em pool/geometria 3D.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GrabPaths = require(Shared:WaitForChild("GrabPaths"))
local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))
local CombatSFX = require(script.Parent:WaitForChild("CombatSFX"))

local NarutoVFX = {}

local CHAKRA_CORE = Color3.fromRGB(220, 248, 255)
local CHAKRA_BLUE = Color3.fromRGB(55, 185, 255)
local FOX_ORANGE = Color3.fromRGB(255, 138, 35)
local KYUUBI_RED = Color3.fromRGB(235, 32, 38)
local KYUUBI_CORE = Color3.fromRGB(255, 145, 70)
local SMOKE_WHITE = Color3.fromRGB(236, 240, 248)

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

type CloneJointEntry = {
	Joint: Instance,
	RestC0: CFrame,
	IsMotor6D: boolean,
}

type CloneJointMap = { [string]: CloneJointEntry }

local function clonePuppetFromAttacker(attacker: Model, startCF: CFrame): (Model?, BasePart?, CloneJointMap)
	local joints: CloneJointMap = {}
	if not attacker.Parent then
		return nil, nil, joints
	end
	local prevArch = attacker.Archivable
	attacker.Archivable = true
	local ok, cloneOrErr = pcall(function()
		return attacker:Clone()
	end)
	attacker.Archivable = prevArch
	if not ok or typeof(cloneOrErr) ~= "Instance" or not cloneOrErr:IsA("Model") then
		return nil, nil, joints
	end

	local clone = cloneOrErr :: Model
	clone.Name = "NarutoVFXClone"
	local cloneParts: { BasePart } = {}
	for _, d in clone:GetDescendants() do
		if
			d:IsA("Script")
			or d:IsA("LocalScript")
			or d:IsA("Sound")
			or d:IsA("BodyMover")
			or d:IsA("LinearVelocity")
			or d:IsA("AngularVelocity")
			or d:IsA("AlignPosition")
			or d:IsA("AlignOrientation")
			or d:IsA("VectorForce")
		then
			d:Destroy()
		elseif d:IsA("Animator") then
			for _, tr in d:GetPlayingAnimationTracks() do
				tr:Stop(0)
			end
		elseif d:IsA("Folder") or d:IsA("Highlight") then
			if d.Name:sub(1, 7) == "DebugHB" or d.Name == "CelOutline" or d.Name == "AnimeCelOutline" then
				d:Destroy()
			end
		elseif d:IsA("BasePart") then
			if d.Name:find("Hitbox") then
				d:Destroy()
				continue
			end
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false
			table.insert(cloneParts, d)
		elseif d:IsA("Motor6D") then
			joints[d.Name] = {
				Joint = d,
				RestC0 = d.C0,
				IsMotor6D = true,
			}
			d.Transform = CFrame.identity
		elseif d:IsA("AnimationConstraint") then
			joints[d.Name] = {
				Joint = d,
				RestC0 = CFrame.identity,
				IsMotor6D = false,
			}
			(d :: any).Transform = CFrame.identity
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.AutoRotate = false
			d.PlatformStand = true
			d.BreakJointsOnDeath = false
			pcall(function()
				(d :: any).EvaluateStateMachine = false
			end)
			d:ChangeState(Enum.HumanoidStateType.Physics)
		end
	end

	local cRoot = clone:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not cRoot then
		clone:Destroy()
		return nil, nil, joints
	end
	cRoot.Anchored = true
	cRoot.Transparency = 1
	cRoot.CFrame = startCF
	clone.Parent = makeVFXFolder()

	-- Humanoid pode tentar reativar CanCollide no torso/cabeça em alguns frames; garante CanCollide = false continuamente
	local noCollideConn: RBXScriptConnection
	noCollideConn = RunService.Stepped:Connect(function()
		if not clone.Parent then
			noCollideConn:Disconnect()
			return
		end
		for _, part in cloneParts do
			if part.Parent and part.CanCollide then
				part.CanCollide = false
			end
		end
	end)
	clone.Destroying:Connect(function()
		if noCollideConn.Connected then
			noCollideConn:Disconnect()
		end
	end)

	return clone, cRoot, joints
end

local function degAngles(rx: number, ry: number, rz: number): CFrame
	return CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
end

local function lerpCloneJoints(
	joints: CloneJointMap,
	poseA: { [string]: CFrame },
	poseB: { [string]: CFrame },
	t: number
)
	local alpha = math.clamp(t, 0, 1)
	local direct = (poseA == poseB) or alpha >= 0.999
	for name, entry in joints do
		local joint = entry.Joint
		if joint.Parent then
			local offset = if direct
				then (poseB[name] or CFrame.identity)
				else (poseA[name] or CFrame.identity):Lerp(poseB[name] or CFrame.identity, alpha)
			if entry.IsMotor6D then
				local motor = joint :: Motor6D
				motor.Transform = CFrame.identity
				motor.C0 = entry.RestC0 * offset
			else
				(joint :: any).Transform = offset
			end
		end
	end
end

local function applyCloneJointPose(joints: CloneJointMap, pose: { [string]: CFrame })
	lerpCloneJoints(joints, pose, pose, 1)
end

local function easeOutCubic(t: number): number
	local inv = 1 - math.clamp(t, 0, 1)
	return 1 - inv * inv * inv
end

local function easeInOutCubic(t: number): number
	local c = math.clamp(t, 0, 1)
	if c < 0.5 then
		return 4 * c * c * c
	end
	return 1 - ((-2 * c + 2) ^ 3) / 2
end

local function easeOutQuint(t: number): number
	local inv = 1 - math.clamp(t, 0, 1)
	return 1 - inv * inv * inv * inv * inv
end

function NarutoVFX.SpawnM1Taijutsu(character: Model, comboStep: number)
	local limbName = if comboStep == 2
		then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
		elseif comboStep == 4 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")
	local isKyuubi = character:GetAttribute("SkinId") == "KyuubiChakra"
	local edge = if isKyuubi then KYUUBI_RED else FOX_ORANGE
	AnimeVFX.AttachLimbTrail(character, limbName, CHAKRA_CORE, edge, if comboStep >= 5 then 0.34 else 0.22, if comboStep >= 5 then 0.95 else 0.68)
end

function NarutoVFX.SpawnSmokePoof(origin: Vector3, scale: number?)
	local sc = scale or 1.0
	AnimeVFX.SpawnDustBurst(origin - Vector3.new(0, 0.5, 0), SMOKE_WHITE, math.clamp(math.round(8 * sc), 6, 12))
	AnimeVFX.SpawnDustBurst(origin + Vector3.new(0, 1.15, 0), Color3.fromRGB(224, 228, 238), math.clamp(math.round(7 * sc), 5, 10))
	AnimeVFX.SpawnShockwaveRing(CFrame.new(origin), 0.7 * sc, 5.2 * sc, 0.55 * sc, SMOKE_WHITE, 0.24)
end

function NarutoVFX.SpawnCloneRush(character: Model, startPos: Vector3, aimDir: Vector3, range: number, duration: number)
	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
	local right = dir:Cross(Vector3.new(0, 1, 0))
	if right.Magnitude < 0.05 then
		right = Vector3.new(1, 0, 0)
	end
	right = right.Unit

	NarutoVFX.SpawnSmokePoof(startPos, 1.3)
	for _, sideOffset in { -3.8, 0, 3.8 } do
		local cOrigin = startPos + right * sideOffset
		NarutoVFX.SpawnSmokePoof(cOrigin, 0.95)
		task.spawn(function()
			for step = 1, 4 do
				local p = step / 4
				local pos = cOrigin + dir * (range * p)
				AnimeVFX.SpawnCelBurst(pos, 1.2, 3.0, SMOKE_WHITE, FOX_ORANGE, 0.16, 4)
				AnimeVFX.SpawnCrescentSlash(CFrame.lookAt(pos, pos + dir), 0.9, 2.8, 130, 0.4, CHAKRA_CORE, FOX_ORANGE, 0.16, 20)
				task.wait(duration / 4.2)
			end
		end)
	end
end

type ActiveOrbState = {
	Core: Part,
	Shell: Part,
	Hand: BasePart,
	Conn: RBXScriptConnection?,
	Closed: boolean,
}

local activeRasenganOrbs: { [Model]: ActiveOrbState } = {}
local activeRasenganSpins: { [Model]: number } = {}

local function makeRasenganOrbParts(hand: BasePart, isRedKyuubi: boolean?, scaleFactor: number?): (Part, Part)
	local sc = scaleFactor or 1
	local mainCol = if isRedKyuubi then KYUUBI_RED else CHAKRA_BLUE
	local coreCol = if isRedKyuubi then KYUUBI_CORE else CHAKRA_CORE

	local orbCore = Instance.new("Part")
	orbCore.Name = "RasenganCore"
	orbCore.Shape = Enum.PartType.Ball
	orbCore.Size = Vector3.new(1.18, 1.18, 1.18) * sc
	orbCore.Color = coreCol
	orbCore.Material = Enum.Material.Neon
	orbCore.Transparency = 0.08
	orbCore.CanCollide = false
	orbCore.CanQuery = false
	orbCore.CanTouch = false
	orbCore.CastShadow = false
	orbCore.Massless = true
	orbCore.CFrame = hand.CFrame * CFrame.new(0, -0.42, -0.08)
	orbCore.Parent = makeVFXFolder()

	local orbShell = Instance.new("Part")
	orbShell.Name = "RasenganShell"
	orbShell.Shape = Enum.PartType.Ball
	orbShell.Size = Vector3.new(1.80, 1.80, 1.80) * sc
	orbShell.Color = mainCol
	orbShell.Material = Enum.Material.Neon
	orbShell.Transparency = 0.38
	orbShell.CanCollide = false
	orbShell.CanQuery = false
	orbShell.CanTouch = false
	orbShell.CastShadow = false
	orbShell.Massless = true
	orbShell.CFrame = orbCore.CFrame
	orbShell.Parent = orbCore.Parent

	local w1 = Instance.new("WeldConstraint")
	w1.Part0 = hand
	w1.Part1 = orbCore
	w1.Parent = orbCore

	local w2 = Instance.new("WeldConstraint")
	w2.Part0 = hand
	w2.Part1 = orbShell
	w2.Parent = orbShell

	return orbCore, orbShell
end

function NarutoVFX.DismissRasenganOrb(character: Model, shrink: boolean)
	local state = activeRasenganOrbs[character]
	if not state or state.Closed then
		return
	end
	state.Closed = true
	activeRasenganOrbs[character] = nil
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
	local startTime = os.clock()
	local shrinkDur = 0.28
	local shrinkConn: RBXScriptConnection
	shrinkConn = RunService.RenderStepped:Connect(function()
		local u = math.clamp((os.clock() - startTime) / shrinkDur, 0, 1)
		local s = math.max(0.02, 1 - (u ^ 1.35))
		if core.Parent then
			core.Size = startCoreSz * s
			core.Transparency = math.clamp(0.08 + u * 0.92, 0, 1)
		end
		if shell.Parent then
			shell.Size = startShellSz * s
			shell.Transparency = math.clamp(0.38 + u * 0.62, 0, 1)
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

-- Formação fiel do Rasengan: clone surge em frente à mão direita dando soquinhos alternados enquanto partículas de vento azuis aceleram, multiplicam e engrossam até condensar na esfera
function NarutoVFX.SpawnRasenganCharge(character: Model, formDuration: number, isStoppedFn: (() -> boolean)?)
	NarutoVFX.DismissRasenganOrb(character, false)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not root or not hand then
		return
	end

	local isRed = character:GetAttribute("SkinId") == "KyuubiChakra"
	local mainCol = if isRed then KYUUBI_RED else CHAKRA_BLUE
	local coreCol = if isRed then KYUUBI_CORE else CHAKRA_CORE
	local vfxFolder = makeVFXFolder()

	-- Invoca clone visual ao lado direito do Naruto, do outro lado do Rasengan (Naruto à esquerda, Rasengan no meio, Clone à direita)
	local initPalm = (hand.CFrame * CFrame.new(0, -0.4, -0.08)).Position
	local lookFlat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local baseFwd = if lookFlat.Magnitude > 0.05 then lookFlat.Unit else Vector3.new(0, 0, -1)
	local baseRight = baseFwd:Cross(Vector3.new(0, 1, 0)).Unit
	local clonePos = root.Position + baseRight * 5.25 + baseFwd * 0.6
	local cloneCF = CFrame.lookAt(clonePos, Vector3.new(initPalm.X, clonePos.Y, initPalm.Z))
	NarutoVFX.SpawnSmokePoof(cloneCF.Position, 1.05)
	CombatSFX.PlaySmokePoof(cloneCF.Position)
	local cloneModel, cloneRoot, cloneJoints = clonePuppetFromAttacker(character, cloneCF)

	-- Partículas de vento azuis em órbita espiral na mão (vão ficando mais numerosas, mais rápidas e mais grossas)
	type WindRibbon = {
		Part: Part,
		Angle: number,
		Tilt: CFrame,
		SpeedBias: number,
		RadiusFrac: number,
		BaseLen: number,
		UnlockAt: number,
	}
	local ribbons: { WindRibbon } = {}
	local maxRibbons = 26
	for i = 1, maxRibbons do
		local ribbon = Instance.new("Part")
		ribbon.Name = "RasenganWindParticle"
		ribbon.Shape = Enum.PartType.Block
		ribbon.Size = Vector3.new(0.06, 0.06, 0.5)
		ribbon.Color = if i % 3 == 0 then coreCol else mainCol
		ribbon.Material = Enum.Material.Neon
		ribbon.Transparency = 1
		ribbon.Anchored = true
		ribbon.CanCollide = false
		ribbon.CanQuery = false
		ribbon.CanTouch = false
		ribbon.CastShadow = false
		ribbon.Parent = vfxFolder

		local tilt = CFrame.Angles((math.random() - 0.5) * 2.4, math.random() * math.pi * 2, (math.random() - 0.5) * 2.4)
		table.insert(ribbons, {
			Part = ribbon,
			Angle = math.random() * math.pi * 2,
			Tilt = tilt,
			SpeedBias = 0.8 + math.random() * 0.5,
			RadiusFrac = 0.72 + math.random() * 0.45,
			BaseLen = 0.65 + math.random() * 0.55,
			UnlockAt = ((i - 1) / maxRibbons) * 0.82,
		})
	end

	local previewCore = Instance.new("Part")
	previewCore.Name = "RasenganChargeCore"
	previewCore.Shape = Enum.PartType.Ball
	previewCore.Size = Vector3.new(0.1, 0.1, 0.1)
	previewCore.Color = coreCol
	previewCore.Material = Enum.Material.Neon
	previewCore.Transparency = 1
	previewCore.Anchored = true
	previewCore.CanCollide = false
	previewCore.CanQuery = false
	previewCore.CanTouch = false
	previewCore.CastShadow = false
	previewCore.Parent = vfxFolder

	local previewShell = Instance.new("Part")
	previewShell.Name = "RasenganChargeShell"
	previewShell.Shape = Enum.PartType.Ball
	previewShell.Size = Vector3.new(0.15, 0.15, 0.15)
	previewShell.Color = mainCol
	previewShell.Material = Enum.Material.Neon
	previewShell.Transparency = 1
	previewShell.Anchored = true
	previewShell.CanCollide = false
	previewShell.CanQuery = false
	previewShell.CanTouch = false
	previewShell.CastShadow = false
	previewShell.Parent = vfxFolder

	local chargeStart = os.clock()
	local lastClock = chargeStart
	local wavePhase = 0
	local finished = false
	local renderConn: RBXScriptConnection

	local function cleanupCharge(spawnSmokeOnClone: boolean)
		if finished then
			return
		end
		finished = true
		renderConn:Disconnect()
		for _, r in ribbons do
			if r.Part.Parent then
				r.Part:Destroy()
			end
		end
		if previewCore.Parent then
			previewCore:Destroy()
		end
		if previewShell.Parent then
			previewShell:Destroy()
		end
		if cloneModel and cloneModel.Parent then
			if spawnSmokeOnClone and cloneRoot and cloneRoot.Parent then
				NarutoVFX.SpawnSmokePoof(cloneRoot.Position, 1.0)
				CombatSFX.PlaySmokePoof(cloneRoot.Position)
			end
			cloneModel:Destroy()
		end
	end

	renderConn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local dt = math.clamp(now - lastClock, 0, 0.05)
		lastClock = now
		local elapsed = now - chargeStart
		local p = math.clamp(elapsed / math.max(0.1, formDuration), 0, 1)

		if not character.Parent or not hand.Parent or (isStoppedFn and isStoppedFn()) then
			cleanupCharge(true)
			return
		end

		local palmPos = (hand.CFrame * CFrame.new(0, -0.42, -0.08)).Position

		-- Clone à direita do Rasengan movimenta os braços alternadamente para trás e para frente em direção à esfera
		if cloneModel and cloneModel.Parent and cloneRoot and cloneRoot.Parent then
			local curLookFlat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			local fwd = if curLookFlat.Magnitude > 0.05 then curLookFlat.Unit else baseFwd
			local right = fwd:Cross(Vector3.new(0, 1, 0)).Unit
			local targetPos = root.Position + right * 5.25 + fwd * 0.6
			cloneRoot.CFrame = CFrame.lookAt(targetPos, Vector3.new(palmPos.X, targetPos.Y, palmPos.Z))

			wavePhase += (8.5 + 5.5 * p) * dt
			local wave = math.sin(wavePhase)
			local rFwd = (wave + 1) * 0.5
			local lFwd = (-wave + 1) * 0.5
			applyCloneJointPose(cloneJoints, {
				Root = CFrame.new(0, -0.18, 0) * degAngles(-10, wave * 9, 0),
				Waist = degAngles(-14, -wave * 13, 0),
				Neck = degAngles(14, 0, 0),
				RightShoulder = degAngles(22 + rFwd * 66, -14 + rFwd * 20, 20 - rFwd * 14),
				RightElbow = degAngles(90 - rFwd * 66, 0, 0),
				RightWrist = degAngles(8 * rFwd, 0, -12 * rFwd),
				LeftShoulder = degAngles(22 + lFwd * 66, 14 - lFwd * 20, -20 + lFwd * 14),
				LeftElbow = degAngles(90 - lFwd * 66, 0, 0),
				LeftWrist = degAngles(8 * lFwd, 0, 12 * lFwd),
				RightHip = degAngles(22, 0, 8),
				RightKnee = degAngles(-34, 0, 0),
				LeftHip = degAngles(-18, 0, -8),
				LeftKnee = degAngles(-28, 0, 0),
			})
		end

		-- Vento azul girando progressivamente mais rápido, denso e grosso na mão
		local angSpeed = 5 + 34 * (p ^ 1.75)
		local thickness = 0.05 + 0.24 * (p ^ 1.35)
		local lenScale = 0.65 + 0.95 * p
		local orbitRadius = 2.05 - 1.20 * easeOutCubic(p)

		for _, r in ribbons do
			if p < r.UnlockAt then
				r.Part.Transparency = 1
				continue
			end
			local localAppear = math.clamp((p - r.UnlockAt) / 0.14, 0, 1)
			r.Angle += angSpeed * r.SpeedBias * dt
			local rad = orbitRadius * r.RadiusFrac
			local localPos = Vector3.new(math.cos(r.Angle) * rad, 0, math.sin(r.Angle) * rad)
			local tangent = Vector3.new(-math.sin(r.Angle), 0, math.cos(r.Angle))
			local worldPos = palmPos + r.Tilt:VectorToWorldSpace(localPos)
			local worldTang = r.Tilt:VectorToWorldSpace(tangent)
			local segLen = r.BaseLen * lenScale * (0.75 + 0.35 * p)
			r.Part.Size = Vector3.new(thickness, thickness * 0.72, segLen)
			r.Part.CFrame = CFrame.lookAt(worldPos, worldPos + worldTang)
			r.Part.Transparency = 0.78 - 0.66 * localAppear * (0.4 + 0.6 * p)
		end

		-- Núcleo esférico condensando a partir da metade da carga até formar a esfera completa
		if p >= 0.42 then
			local sphereT = easeOutCubic(math.clamp((p - 0.42) / 0.58, 0, 1))
			local coreSz = 1.18 * sphereT
			local shellSz = 1.80 * sphereT
			previewCore.Size = Vector3.new(coreSz, coreSz, coreSz)
			previewShell.Size = Vector3.new(shellSz, shellSz, shellSz)
			previewCore.CFrame = CFrame.new(palmPos)
			previewShell.CFrame = CFrame.new(palmPos)
			previewCore.Transparency = 0.85 - 0.77 * sphereT
			previewShell.Transparency = 0.92 - 0.54 * sphereT
		end

		if p >= 1 then
			AnimeVFX.SpawnShockwaveRing(CFrame.new(palmPos) * CFrame.Angles(math.rad(90), 0, 0), 0.7, 3.6, 0.45, mainCol, 0.22)
			AnimeVFX.SpawnSparkShards(palmPos, 8, coreCol, mainCol, 18, 0.38, 0)
			cleanupCharge(true)
		end
	end)
end

-- Mantém o Rasengan ativo girando na mão direita pelos 5s enquanto o Naruto corre livremente
function NarutoVFX.AttachRasenganOrb(character: Model, holdDuration: number, isRedKyuubi: boolean?)
	NarutoVFX.DismissRasenganOrb(character, false)
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not hand then
		return
	end

	local red = if isRedKyuubi ~= nil then isRedKyuubi else (character:GetAttribute("SkinId") == "KyuubiChakra")
	local mainCol = if red then KYUUBI_RED else CHAKRA_BLUE
	local coreCol = if red then KYUUBI_CORE else CHAKRA_CORE
	local orbCore, orbShell = makeRasenganOrbParts(hand, red, 1.0)
	AnimeVFX.AttachLimbTrail(character, hand.Name, coreCol, mainCol, holdDuration, 0.95)

	local state: ActiveOrbState = {
		Core = orbCore,
		Shell = orbShell,
		Hand = hand,
		Conn = nil,
		Closed = false,
	}
	activeRasenganOrbs[character] = state

	local startClock = os.clock()
	local lastBurst = 0
	state.Conn = RunService.RenderStepped:Connect(function()
		if state.Closed or not character.Parent or not hand.Parent then
			NarutoVFX.DismissRasenganOrb(character, false)
			return
		end
		local now = os.clock()
		local elapsed = now - startClock
		local pulse = 1 + math.sin(elapsed * 24) * 0.06
		if orbShell.Parent then
			orbShell.Size = Vector3.new(1.80, 1.80, 1.80) * pulse
		end
		if (now - lastBurst) >= 0.055 and orbCore.Parent then
			lastBurst = now
			AnimeVFX.SpawnLightningArcs(orbCore.Position, 2, coreCol, mainCol, 2.0, 0.08, 0.11)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(orbCore.Position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), 0.72, 2.15, 0.25, mainCol, 0.14)
		end
		if elapsed >= holdDuration + 0.5 then
			NarutoVFX.DismissRasenganOrb(character, true)
		end
	end)
end

-- Efeito azul em espiral girando junto ao corpo do inimigo arremessado para trás pelo Rasengan
function NarutoVFX.SpawnRasenganSpinTarget(target: Model, totalDuration: number, isRedKyuubi: boolean?)
	local token = (activeRasenganSpins[target] or 0) + 1
	activeRasenganSpins[target] = token

	local red = isRedKyuubi == true
	local mainCol = if red then KYUUBI_RED else CHAKRA_BLUE
	local coreCol = if red then KYUUBI_CORE else CHAKRA_CORE
	local startClock = os.clock()

	task.spawn(function()
		local tickIdx = 0
		while (os.clock() - startClock) < totalDuration and activeRasenganSpins[target] == token and target.Parent do
			local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
			if not torso then
				break
			end
			local tRoot = target:FindFirstChild("HumanoidRootPart") :: BasePart?
			local centerPart = tRoot or torso
			tickIdx += 1
			local pos = centerPart.Position
			local rootRot = if tRoot then tRoot.CFrame.Rotation else torso.CFrame.Rotation
			local spinClock = (os.clock() * 19) % (math.pi * 2)
			local depthOffset = centerPart.CFrame.LookVector * (((tickIdx % 2) * 2 - 1) * 0.45)
			local planeCF = CFrame.new(pos + depthOffset) * rootRot * CFrame.Angles(math.rad(90), spinClock, 0)
			AnimeVFX.SpawnCrescentSlash(planeCF, 1.5, 4.3, 240, 0.54, coreCol, mainCol, 0.16, 48)
			if tickIdx % 2 == 0 then
				AnimeVFX.SpawnSparkShards(pos, 4, coreCol, mainCol, 20, 0.38, 0)
			end
			task.wait(0.045)
		end
	end)
end

-- Impacto vertical contra parede (cratera, rachaduras radiais, ondas de choque e poeira na vertical)
function NarutoVFX.SpawnRasenganWallImpact(
	hitPos: Vector3,
	wallNormal: Vector3,
	wallColor: Color3?,
	wallMaterial: Enum.Material?,
	isRedKyuubi: boolean?
)
	local n = if wallNormal.Magnitude > 0.05 then wallNormal.Unit else Vector3.new(0, 0, 1)
	local ref = if math.abs(n.Y) < 0.92 then Vector3.new(0, 1, 0) else Vector3.new(0, 0, 1)
	local tangU = ref:Cross(n).Unit
	local tangV = n:Cross(tangU).Unit
	local wallPlaneCF = CFrame.fromMatrix(hitPos + n * 0.25, tangU, n, tangV)

	local red = isRedKyuubi == true
	local mainCol = if red then KYUUBI_RED else CHAKRA_BLUE
	local coreCol = if red then KYUUBI_CORE else CHAKRA_CORE

	AnimeVFX.PlayImpactFrame(mainCol, 0.085, true)
	AnimeVFX.FlashSpeedLines(mainCol, 0.38, 0.88)
	AnimeVFX.SpawnCelBurst(hitPos + n * 0.8, 2.4, 15.0, coreCol, mainCol, 0.42, 22)
	AnimeVFX.SpawnShockwaveRing(wallPlaneCF, 1.8, 16.5, 1.35, mainCol, 0.38)
	AnimeVFX.SpawnShockwaveRing(wallPlaneCF + n * 0.65, 1.4, 12.8, 1.05, SMOKE_WHITE, 0.34)
	AnimeVFX.SpawnSurfaceDustBurst(hitPos, n, SMOKE_WHITE, 12)
	AnimeVFX.SpawnSurfaceDustBurst(hitPos + n * 0.3, n, Color3.fromRGB(205, 198, 188), 8)
	AnimeVFX.SpawnSurfaceCrater(hitPos, n, 10.2, 14, wallColor, wallMaterial)
	for r = 1, 8 do
		local ang = (r / 8) * math.pi * 2
		local radialDir = tangU * math.cos(ang) + tangV * math.sin(ang)
		AnimeVFX.SpawnSurfaceCrack(hitPos + n * 0.08, n, radialDir, 14.5, mainCol)
	end
	AnimeVFX.SpawnSparkShards(hitPos + n * 0.9, 14, coreCol, mainCol, 36, 0.65, 0)
end

function NarutoVFX.SpawnRasenganImpact(target: Model, isRedKyuubi: boolean?)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end
	local pos = torso.Position
	local mainCol = if isRedKyuubi then KYUUBI_RED else CHAKRA_BLUE
	local coreCol = if isRedKyuubi then KYUUBI_CORE else CHAKRA_CORE

	AnimeVFX.PlayImpactFrame(mainCol, 0.065, isRedKyuubi == true)
	AnimeVFX.FlashCharacterRim(target, mainCol, 0.38)
	AnimeVFX.SpawnCelBurst(pos, 2.4, 13.5, coreCol, mainCol, 0.36, 18)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(pos), 1.6, 13.5, 1.1, mainCol, 0.34)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(pos) * CFrame.Angles(math.rad(65), math.rad(25), 0), 1.2, 10.5, 0.85, coreCol, 0.30)
end

-- VFX da entrada da Skill 1: arrancada inicial estilo Q seguida de passos da corrida ninja padrão
function NarutoVFX.SpawnUzumakiApproachDash(
	character: Model,
	duration: number,
	burstTime: number?,
	isDone: () -> boolean
)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local isKyuubi = character:GetAttribute("SkinId") == "KyuubiChakra"
	local accent = if isKyuubi then KYUUBI_RED else FOX_ORANGE
	local safeDur = math.max(0.05, duration)
	local burst = math.min(safeDur, math.max(0.05, burstTime or GrabPaths.UzumakiBarrageApproachBurstTime))

	-- Arrancada (Q): anel de ar, poeira nos pés e afterimage do impulso inicial
	local startFeet = root.Position - Vector3.new(0, 2.2, 0)
	AnimeVFX.SpawnShockwaveRing(root.CFrame * CFrame.Angles(math.rad(90), 0, 0), 0.8, 4.4, 0.5, accent, 0.24)
	AnimeVFX.SpawnDustBurst(startFeet, SMOKE_WHITE, 5)

	task.spawn(function()
		local startClock = os.clock()
		local afterimageCount = 0
		local stepTick = 0
		while (os.clock() - startClock) < duration and not isDone() and character.Parent and root.Parent do
			local elapsed = os.clock() - startClock
			if elapsed < burst then
				if afterimageCount < 2 and (afterimageCount == 0 or elapsed >= burst * 0.52) then
					afterimageCount += 1
					AnimeVFX.SpawnAfterimage(character, accent, 0.20)
				end
				task.wait(0.04)
			else
				stepTick += 1
				AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.35, 0), Color3.fromRGB(220, 224, 232), 2)
				task.wait(0.14)
			end
		end
	end)
end

local CLONE_POSE_GUARD: { [string]: CFrame } = {
	Root = CFrame.new(0, -0.14, 0) * degAngles(-6, 14, 0),
	Waist = degAngles(-6, -12, 0),
	Neck = degAngles(8, -10, 0),
	RightShoulder = degAngles(44, -12, 16),
	RightElbow = degAngles(82, 0, 0),
	LeftShoulder = degAngles(52, 14, -16),
	LeftElbow = degAngles(78, 0, 0),
	RightHip = degAngles(-16, 0, 6),
	RightKnee = degAngles(-28, 0, 0),
	LeftHip = degAngles(18, 0, -6),
	LeftKnee = degAngles(-22, 0, 0),
}

local CLONE_POSE_VAULT_STEP: { [string]: CFrame } = {
	Root = CFrame.new(0, -0.58, 0) * degAngles(-26, 0, 0),
	Waist = degAngles(-22, 0, 0),
	Neck = degAngles(28, 0, 0),
	RightShoulder = degAngles(68, 22, -26),
	RightElbow = degAngles(58, 0, 0),
	LeftShoulder = degAngles(68, -22, 26),
	LeftElbow = degAngles(58, 0, 0),
	RightHip = degAngles(52, 0, 12),
	RightKnee = degAngles(-84, 0, 0),
	LeftHip = degAngles(52, 0, -12),
	LeftKnee = degAngles(-84, 0, 0),
}

local CLONE_POSE_VAULT_ABSORB: { [string]: CFrame } = {
	Root = CFrame.new(0, -0.82, 0) * degAngles(-34, 0, 0),
	Waist = degAngles(-28, 0, 0),
	Neck = degAngles(34, 0, 0),
	RightShoulder = degAngles(54, 24, -34),
	RightElbow = degAngles(76, 0, 0),
	LeftShoulder = degAngles(54, -24, 34),
	LeftElbow = degAngles(76, 0, 0),
	RightHip = degAngles(64, 0, 14),
	RightKnee = degAngles(-96, 0, 0),
	LeftHip = degAngles(64, 0, -14),
	LeftKnee = degAngles(-96, 0, 0),
}

local function makeRunPose(tSec: number): { [string]: CFrame }
	local s = math.sin(tSec * 20)
	local c = math.cos(tSec * 20)
	return {
		Root = CFrame.new(0, -0.22 - c * 0.08, 0) * degAngles(-26, s * 6, 0),
		Waist = degAngles(-28, 0, 0),
		Neck = degAngles(44, 0, 0),
		RightShoulder = degAngles(-58, -14, 16),
		RightElbow = degAngles(14, 0, 0),
		LeftShoulder = degAngles(-58, 14, -16),
		LeftElbow = degAngles(14, 0, 0),
		RightHip = degAngles(s * 54 + 12, 0, 4),
		RightKnee = degAngles(-(22 + math.max(0, c) * 52), 0, 0),
		LeftHip = degAngles(-s * 54 + 12, 0, -4),
		LeftKnee = degAngles(-(22 + math.max(0, -c) * 52), 0, 0),
	}
end

local CLONE_POSE_KICK_CHAMBER: { [string]: CFrame } = {
	Root = CFrame.new(0, -0.10, 0.06) * degAngles(10, -12, 0),
	Waist = degAngles(8, -10, 0),
	Neck = degAngles(12, 12, 0),
	RightShoulder = degAngles(-18, 0, 26),
	RightElbow = degAngles(52, 0, 0),
	LeftShoulder = degAngles(52, 0, -24),
	LeftElbow = degAngles(64, 0, 0),
	RightHip = degAngles(76, 0, 8),
	RightKnee = degAngles(-92, 0, 0),
	LeftHip = degAngles(-14, 0, -6),
	LeftKnee = degAngles(-34, 0, 0),
}

local CLONE_POSE_UPKICK: { [string]: CFrame } = {
	Root = CFrame.new(0, 0.14, -0.1) * degAngles(28, -22, 0),
	Waist = degAngles(22, -16, 0),
	Neck = degAngles(12, 18, 0),
	RightShoulder = degAngles(-36, 0, 38),
	RightElbow = degAngles(24, 0, 0),
	LeftShoulder = degAngles(52, 0, -30),
	LeftElbow = degAngles(42, 0, 0),
	RightHip = degAngles(106, 0, 6),
	RightKnee = degAngles(-8, 0, 0),
	LeftHip = degAngles(-28, 0, -6),
	LeftKnee = degAngles(-48, 0, 0),
}

local CLONE_POSE_UPKICK_ALT: { [string]: CFrame } = {
	Root = CFrame.new(0, 0.18, -0.12) * degAngles(32, 22, 0),
	Waist = degAngles(24, 16, 0),
	Neck = degAngles(12, -18, 0),
	RightShoulder = degAngles(54, 0, 30),
	RightElbow = degAngles(42, 0, 0),
	LeftShoulder = degAngles(-36, 0, -38),
	LeftElbow = degAngles(24, 0, 0),
	RightHip = degAngles(-28, 0, 6),
	RightKnee = degAngles(-48, 0, 0),
	LeftHip = degAngles(110, 0, -6),
	LeftKnee = degAngles(-6, 0, 0),
}

-- Cutscene completa Naruto Rendan (vs Kiba 6:45):
-- Invoca 4 clones ao redor -> soco envia alvo atrás na direção de 3 clones -> usa o 4º clone de impulso para o ar ->
-- os 3 clones chutam o alvo ao alto na direção do Naruto original -> chute de calcanhar até o chão com fumaça e piso rachando.
function NarutoVFX.SpawnUzumakiCutscene(
	attacker: Model,
	target: Model,
	originCF: CFrame,
	totalDuration: number,
	groundDropY: number?
)
	local total = math.max(0.4, totalDuration or GrabPaths.UzumakiBarrageTotalDuration)
	local F = GrabPaths.UzumakiBarrageFractions
	local dropY = groundDropY or 0
	local isKyuubi = attacker:GetAttribute("SkinId") == "KyuubiChakra"
	local accentCol = if isKyuubi then KYUUBI_RED else FOX_ORANGE

	-- Geometria local dos 4 clones relativa a originCF
	local backSlots = {
		{
			Spawn = originCF * CFrame.new(-4.4, 0, -14.2) * CFrame.Angles(0, math.rad(-24), 0),
			Kick1 = originCF * CFrame.new(-2.1, 0.85, -11.6) * CFrame.Angles(0, math.rad(-20), 0),
			Kick2 = originCF * CFrame.new(-1.5, 3.6, -11.4) * CFrame.Angles(0, math.rad(-16), 0),
		},
		{
			Spawn = originCF * CFrame.new(0.0, 0, -15.6),
			Kick1 = originCF * CFrame.new(0.0, 0.45, -13.2),
			Kick2 = originCF * CFrame.new(0.0, 3.2, -12.6),
		},
		{
			Spawn = originCF * CFrame.new(4.4, 0, -14.2) * CFrame.Angles(0, math.rad(24), 0),
			Kick1 = originCF * CFrame.new(2.1, 0.85, -11.6) * CFrame.Angles(0, math.rad(20), 0),
			Kick2 = originCF * CFrame.new(1.5, 3.6, -11.4) * CFrame.Angles(0, math.rad(16), 0),
		},
	}
	local vaultSpawnCF = originCF * CFrame.new(-2.8, 0, -4.8)
	local vaultReadyCF = originCF * CFrame.new(0, 0, -5.8)

	NarutoVFX.SpawnSmokePoof(originCF.Position, 1.15)

	type PuppetEntry = {
		Model: Model,
		Root: BasePart,
		Joints: CloneJointMap,
		Kind: string,
		Index: number,
		Vanished: boolean,
	}
	local puppets: { PuppetEntry } = {}

	local function destroyPuppetWithSmoke(entry: PuppetEntry)
		if entry.Vanished then
			return
		end
		entry.Vanished = true
		local pos = if entry.Root.Parent then entry.Root.Position else originCF.Position
		NarutoVFX.SpawnSmokePoof(pos, 1.05)
		CombatSFX.PlaySmokePoof(pos)
		if entry.Model.Parent then
			entry.Model:Destroy()
		end
	end

	-- 0.05 * total: os 4 clones surgem em fumaça cercando a luta
	task.delay(total * 0.05, function()
		if not attacker.Parent then
			return
		end
		for idx, slot in backSlots do
			local targetLook = (originCF * CFrame.new(0, 0, -5.5)).Position
			local startLookCF = CFrame.lookAt(slot.Spawn.Position, Vector3.new(targetLook.X, slot.Spawn.Position.Y, targetLook.Z))
			slot.Spawn = startLookCF
			NarutoVFX.SpawnSmokePoof(startLookCF.Position, 1.05)
			CombatSFX.PlaySmokePoof(startLookCF.Position)
			local cm, cr, cj = clonePuppetFromAttacker(attacker, startLookCF)
			if cm and cr then
				applyCloneJointPose(cj, CLONE_POSE_GUARD)
				table.insert(puppets, {
					Model = cm,
					Root = cr,
					Joints = cj,
					Kind = "BackKicker",
					Index = idx,
					Vanished = false,
				})
			end
		end

		NarutoVFX.SpawnSmokePoof(vaultSpawnCF.Position, 1.0)
		local vm, vr, vj = clonePuppetFromAttacker(attacker, vaultSpawnCF)
		if vm and vr then
			applyCloneJointPose(vj, CLONE_POSE_GUARD)
			table.insert(puppets, {
				Model = vm,
				Root = vr,
				Joints = vj,
				Kind = "VaultClone",
				Index = 4,
				Vanished = false,
			})
		end
	end)

	-- Animação contínua por RenderStepped sincronizada às frações `F`
	local cutStart = os.clock()
	local punchFxFired = false
	local vaultFxFired = false
	local kick1FxFired = false
	local kick2FxFired = false
	local slamFxFired = false
	local renderConn: RBXScriptConnection

	renderConn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - cutStart
		local u = math.clamp(elapsed / total, 0, 1)

		for _, p in puppets do
			if p.Vanished or not p.Model.Parent or not p.Root.Parent then
				continue
			end
			if p.Kind == "VaultClone" then
				if u >= F.VaultPush then
					destroyPuppetWithSmoke(p)
				elseif u < 0.21 then
					local t = math.clamp((u - 0.05) / 0.16, 0, 1)
					p.Root.CFrame = vaultSpawnCF:Lerp(vaultReadyCF, easeOutCubic(t))
					local runPose = makeRunPose(elapsed)
					if t < 0.35 then
						lerpCloneJoints(p.Joints, CLONE_POSE_GUARD, runPose, easeOutCubic(t / 0.35))
					else
						applyCloneJointPose(p.Joints, runPose)
					end
				elseif u < 0.27 then
					local t = math.clamp((u - 0.21) / 0.06, 0, 1)
					p.Root.CFrame = vaultReadyCF
					lerpCloneJoints(p.Joints, makeRunPose(elapsed), CLONE_POSE_VAULT_STEP, easeOutCubic(t))
				else
					p.Root.CFrame = vaultReadyCF
					local absorbStart = F.VaultPush - 0.045
					if u >= absorbStart then
						local absorbT = math.clamp((u - absorbStart) / 0.045, 0, 1)
						lerpCloneJoints(p.Joints, CLONE_POSE_VAULT_STEP, CLONE_POSE_VAULT_ABSORB, easeOutCubic(absorbT))
					else
						applyCloneJointPose(p.Joints, CLONE_POSE_VAULT_STEP)
					end
				end
			elseif p.Kind == "BackKicker" then
				local slot = backSlots[p.Index]
				if u >= F.CloneKick2 + 0.07 then
					destroyPuppetWithSmoke(p)
				elseif u < 0.30 then
					p.Root.CFrame = slot.Spawn
					applyCloneJointPose(p.Joints, CLONE_POSE_GUARD)
				elseif u < F.CloneKick1 then
					local t = math.clamp((u - 0.30) / math.max(0.01, F.CloneKick1 - 0.30), 0, 1)
					p.Root.CFrame = slot.Spawn:Lerp(slot.Kick1, easeOutCubic(t))
					local runPose = makeRunPose(elapsed)
					if t < 0.22 then
						lerpCloneJoints(p.Joints, CLONE_POSE_GUARD, runPose, easeOutCubic(t / 0.22))
					elseif t < 0.56 then
						applyCloneJointPose(p.Joints, runPose)
					elseif t < 0.80 then
						lerpCloneJoints(p.Joints, runPose, CLONE_POSE_KICK_CHAMBER, easeOutCubic((t - 0.56) / 0.24))
					else
						lerpCloneJoints(p.Joints, CLONE_POSE_KICK_CHAMBER, CLONE_POSE_UPKICK, easeOutQuint((t - 0.80) / 0.20))
					end
				elseif u < F.CloneKick2 then
					local t = math.clamp((u - F.CloneKick1) / math.max(0.01, F.CloneKick2 - F.CloneKick1), 0, 1)
					local jumpArc = math.sin(t * math.pi) * 0.45
					p.Root.CFrame = slot.Kick1:Lerp(slot.Kick2, easeInOutCubic(t)) + Vector3.new(0, jumpArc, 0)
					if t < 0.48 then
						lerpCloneJoints(p.Joints, CLONE_POSE_UPKICK, CLONE_POSE_KICK_CHAMBER, easeInOutCubic(t / 0.48))
					else
						lerpCloneJoints(p.Joints, CLONE_POSE_KICK_CHAMBER, CLONE_POSE_UPKICK_ALT, easeOutQuint((t - 0.48) / 0.52))
					end
				else
					p.Root.CFrame = slot.Kick2
					applyCloneJointPose(p.Joints, CLONE_POSE_UPKICK_ALT)
				end
			end
		end

		if not punchFxFired and u >= F.PunchHit then
			punchFxFired = true
			local hitPos = (originCF * CFrame.new(0, 0.8, -4.4)).Position
			AnimeVFX.SpawnShockwaveRing(originCF * CFrame.new(0, 0.8, -4.4) * CFrame.Angles(math.rad(90), 0, 0), 0.8, 4.6, 0.45, accentCol, 0.20)
			AnimeVFX.SpawnSparkShards(hitPos, 8, CHAKRA_CORE, accentCol, 24, 0.45, 0.12)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, accentCol, 0.16)
			end
		end

		if not vaultFxFired and u >= F.VaultPush then
			vaultFxFired = true
			local vPos = (originCF * CFrame.new(0, 1.4, -5.8)).Position
			AnimeVFX.SpawnShockwaveRing(CFrame.new(vPos), 0.7, 5.2, 0.45, SMOKE_WHITE, 0.22)
		end

		if not kick1FxFired and u >= F.CloneKick1 then
			kick1FxFired = true
			local kPos = (originCF * CFrame.new(0, 1.8, -12.0)).Position
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 1.8, -12.0) * CFrame.Angles(0, 0, math.rad(72)), 1.2, 4.8, 155, 0.55, CHAKRA_CORE, accentCol, 0.20, 26)
			AnimeVFX.SpawnSparkShards(kPos, 8, CHAKRA_CORE, accentCol, 24, 0.45, 0.12)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, accentCol, 0.16)
			end
		end

		if not kick2FxFired and u >= F.CloneKick2 then
			kick2FxFired = true
			local kPos2 = (originCF * CFrame.new(0, 4.6, -12.0)).Position
			AnimeVFX.SpawnShockwaveRing(CFrame.new(kPos2), 1.0, 6.4, 0.65, accentCol, 0.22)
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 4.6, -11.8) * CFrame.Angles(0, 0, math.rad(88)), 1.4, 5.4, 175, 0.65, CHAKRA_CORE, accentCol, 0.22, 32)
			AnimeVFX.SpawnSparkShards(kPos2, 10, CHAKRA_CORE, accentCol, 28, 0.52, 0.14)
		end

		if not slamFxFired and u >= F.FinisherImpact then
			slamFxFired = true
			local slamPos = (originCF * CFrame.new(0, dropY - 2.65, -11.0)).Position
			AnimeVFX.PlayImpactFrame(accentCol, 0.085, true)
			AnimeVFX.FlashSpeedLines(accentCol, 0.38, 0.88)
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, accentCol, 0.45)
			end

			AnimeVFX.SpawnCelBurst(slamPos + Vector3.new(0, 1.4, 0), 2.4, 14.0, CHAKRA_CORE, accentCol, 0.42, 20)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 1.8, 16.5, 1.35, accentCol, 0.38)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos + Vector3.new(0, 0.8, 0)), 1.4, 13.0, 1.05, SMOKE_WHITE, 0.34)

			-- Fumaça/poeira se espalhando e chão quebrando (padrão BlackDivider / GetsugaGround)
			AnimeVFX.SpawnDustBurst(slamPos, SMOKE_WHITE, 12)
			AnimeVFX.SpawnDustBurst(slamPos + Vector3.new(0, 0.4, 0), Color3.fromRGB(205, 198, 188), 10)
			AnimeVFX.SpawnGroundCrater(slamPos - Vector3.new(0, 0.35, 0), 10.5, 14)
			for r = 1, 8 do
				local ang = (r / 8) * math.pi * 2
				local rDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
				AnimeVFX.SpawnGroundCrack(slamPos + Vector3.new(0, 0.1, 0), rDir, 15.5, accentCol)
			end
			AnimeVFX.SpawnSparkShards(slamPos + Vector3.new(0, 1.2, 0), 12, CHAKRA_CORE, accentCol, 34, 0.65, 0.18)
		end

		if u >= 1 then
			renderConn:Disconnect()
			for _, p in puppets do
				if not p.Vanished and p.Model.Parent then
					p.Model:Destroy()
				end
			end
		end
	end)
end

function NarutoVFX.SpawnKyuubiFuryCutscene(attacker: Model, target: Model, originCF: CFrame, finisherTime: number)
	AnimeVFX.FlashCharacterRim(attacker, KYUUBI_RED, finisherTime + 0.3)
	AnimeVFX.SpawnFlameTongues(originCF.Position, 7, KYUUBI_CORE, KYUUBI_RED, 0.65, 8.0, 1.8)

	for _, tSlash in { 0.45, 0.80 } do
		task.delay(tSlash, function()
			if target.Parent then
				local p = (originCF * CFrame.new(0, 1.0, -3.2)).Position
				AnimeVFX.FlashCharacterRim(target, KYUUBI_RED, 0.22)
				AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 1.0, -3.0) * CFrame.Angles(0, 0, math.rad(if tSlash < 0.6 then 36 else -36)), 1.6, 6.0, 180, 0.85, KYUUBI_CORE, KYUUBI_RED, 0.22, 42)
				AnimeVFX.SpawnSparkShards(p, 10, KYUUBI_CORE, KYUUBI_RED, 28, 0.58, 0.12)
			end
		end)
	end

	task.delay(finisherTime, function()
		local slamPos = (originCF * CFrame.new(0, -1.6, -4.2)).Position
		AnimeVFX.PlayImpactFrame(KYUUBI_RED, 0.085, true)
		AnimeVFX.FlashSpeedLines(KYUUBI_RED, 0.38, 0.85)
		AnimeVFX.SpawnCelBurst(slamPos + Vector3.new(0, 1.4, 0), 2.8, 15.0, KYUUBI_CORE, KYUUBI_RED, 0.42, 22)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 2.0, 15.0, 1.25, KYUUBI_RED, 0.38)
		AnimeVFX.SpawnGroundCrater(slamPos, 7.6, 12)
		AnimeVFX.SpawnGroundCrack(originCF.Position, originCF.LookVector, 16.0, KYUUBI_RED)
		AnimeVFX.SpawnDustBurst(slamPos, nil, 8)
	end)
end

-- 4: Fūma Shuriken (Vento Demoníaco), Fumaça Densa, Disfarce de Shuriken e Kunai
local function createFuumaShurikenRig(parent: Instance, scale: number, isRedKyuubi: boolean?): (Model, Part)
	local s = scale or 1
	local model = Instance.new("Model")
	model.Name = "FuumaShurikenModel"

	local steelCol = Color3.fromRGB(218, 226, 240)
	local darkIron = Color3.fromRGB(36, 40, 52)
	local rivetCol = Color3.fromRGB(215, 178, 86)
	local trimCol = if isRedKyuubi then KYUUBI_RED else Color3.fromRGB(165, 225, 255)

	local hub = Instance.new("Part")
	hub.Name = "FuumaHub"
	hub.Shape = Enum.PartType.Cylinder
	hub.Size = Vector3.new(0.22 * s, 0.96 * s, 0.96 * s)
	hub.Color = darkIron
	hub.Material = Enum.Material.Metal
	hub.Transparency = 0
	hub.CanCollide = false
	hub.CanQuery = false
	hub.CanTouch = false
	hub.Massless = true
	hub.CastShadow = false
	hub.CFrame = CFrame.new(0, 0, 0) * CFrame.Angles(0, 0, math.rad(90))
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

	-- Núcleo interno em anel + rebite central
	attachPart("CenterRivet", Vector3.new(0.28 * s, 0.42 * s, 0.42 * s), CFrame.identity, rivetCol, Enum.Material.Metal, Enum.PartType.Cylinder)

	-- 4 lâminas curvas em formato de moinho Fūma (rotacionadas de 90° em 90° no plano do disco)
	for i = 0, 3 do
		local ang = math.rad(i * 90)
		local dirCF = CFrame.Angles(ang, 0, 0) -- no hub rotacionado (0,0,90), X local aponta no eixo do cilindro (vertical Y)
		local spineCF = dirCF * CFrame.new(0, 1.38 * s, 0.24 * s) * CFrame.Angles(math.rad(-22), 0, 0)
		local edgeCF = dirCF * CFrame.new(0, 1.56 * s, 0.36 * s) * CFrame.Angles(math.rad(-26), 0, 0)
		local tipCF = dirCF * CFrame.new(0, 2.24 * s, 0.68 * s) * CFrame.Angles(math.rad(-42), 0, 0)
		attachPart("BladeSpine" .. i, Vector3.new(0.14 * s, 1.65 * s, 0.36 * s), spineCF, darkIron, Enum.Material.Metal)
		attachPart("BladeEdge" .. i, Vector3.new(0.08 * s, 1.85 * s, 0.16 * s), edgeCF, steelCol, Enum.Material.Metal)
		attachPart("BladeTip" .. i, Vector3.new(0.07 * s, 0.72 * s, 0.20 * s), tipCF, trimCol, Enum.Material.Neon)
	end

	model.PrimaryPart = hub
	model.Parent = parent
	return model, hub
end

local function createKunaiRig(parent: Instance, isRedKyuubi: boolean?): (Model, Part)
	local model = Instance.new("Model")
	model.Name = "NarutoKunaiModel"
	local edgeCol = if isRedKyuubi then KYUUBI_CORE else Color3.fromRGB(228, 236, 248)

	local core = Instance.new("Part")
	core.Name = "KunaiCore"
	core.Size = Vector3.new(0.16, 0.16, 0.85)
	core.Color = Color3.fromRGB(38, 38, 46)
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

	addPart("KunaiRing", Vector3.new(0.24, 0.24, 0.14), CFrame.new(0, 0, 0.50), Color3.fromRGB(185, 192, 206), Enum.Material.Metal)
	addPart("KunaiBlade", Vector3.new(0.32, 0.08, 0.95), CFrame.new(0, 0, -0.78), Color3.fromRGB(165, 174, 192), Enum.Material.Metal)
	addPart("KunaiTip", Vector3.new(0.20, 0.07, 0.52), CFrame.new(0, 0, -1.25), edgeCol, Enum.Material.Neon)

	model.PrimaryPart = core
	model.Parent = parent
	return model, core
end

-- Cortina de fumaça densa ao redor do corpo todo por ~0.85s impossibilitando enxergar a troca/invocação
function NarutoVFX.SpawnDenseSmokeScreen(character: Model, totalDuration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local dur = math.max(0.45, totalDuration)
	local folder = makeVFXFolder()
	local origin = root.Position

	type PuffNode = {
		Part: Part,
		Offset: Vector3,
		StartSize: number,
		FullSize: number,
		DriftDir: Vector3,
	}
	local puffs: { PuffNode } = {}
	local puffCount = 20
	for i = 1, puffCount do
		local theta = (i / puffCount) * math.pi * 2 + (i % 3) * 0.4
		local tierY = if i <= 7 then -1.4 elseif i <= 15 then 0.6 else 2.2
		local rad = if i % 4 == 0 then 0.6 else (1.4 + (i % 3) * 0.85)
		local offset = Vector3.new(math.cos(theta) * rad, tierY, math.sin(theta) * rad)
		local fullSz = 3.2 + (i % 4) * 0.75

		local puff = Instance.new("Part")
		puff.Name = "FuumaSmokePuff"
		puff.Shape = Enum.PartType.Ball
		puff.Size = Vector3.new(1.0, 1.0, 1.0)
		puff.Color = if i % 3 == 0 then Color3.fromRGB(214, 218, 228) elseif i % 2 == 0 then SMOKE_WHITE else Color3.fromRGB(228, 232, 240)
		puff.Material = Enum.Material.SmoothPlastic
		puff.Transparency = 0.04
		puff.Anchored = true
		puff.CanCollide = false
		puff.CanQuery = false
		puff.CanTouch = false
		puff.CastShadow = false
		puff.CFrame = CFrame.new(origin + offset * 0.3)
		puff.Parent = folder

		table.insert(puffs, {
			Part = puff,
			Offset = offset,
			StartSize = fullSz * 0.38,
			FullSize = fullSz,
			DriftDir = (offset + Vector3.new(0, 0.35, 0)).Unit,
		})
	end

	AnimeVFX.SpawnShockwaveRing(CFrame.new(origin - Vector3.new(0, 2.0, 0)), 1.0, 8.8, 0.8, SMOKE_WHITE, 0.28)
	CombatSFX.PlaySmokePoof(origin)

	local startClock = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / dur, 0, 1)
		local anchorPos = if root.Parent then root.Position else origin

		for _, n in puffs do
			if not n.Part.Parent then
				continue
			end
			if p < 0.14 then
				local u = easeOutCubic(p / 0.14)
				local sz = n.StartSize + (n.FullSize - n.StartSize) * u
				n.Part.Size = Vector3.new(sz, sz, sz)
				n.Part.CFrame = CFrame.new(anchorPos + n.Offset * (0.35 + 0.65 * u))
				n.Part.Transparency = 0.02
			elseif p < 0.74 then
				local breathe = math.sin(elapsed * 7 + n.Offset.X) * 0.18
				local sz = n.FullSize + breathe
				n.Part.Size = Vector3.new(sz, sz, sz)
				n.Part.CFrame = CFrame.new(anchorPos + n.Offset + n.DriftDir * ((p - 0.14) * 0.65))
				n.Part.Transparency = 0.02
			else
				local u = math.clamp((p - 0.74) / 0.26, 0, 1)
				local sz = n.FullSize * (1 + u * 0.55)
				n.Part.Size = Vector3.new(sz, sz, sz)
				n.Part.CFrame = CFrame.new(anchorPos + n.Offset + n.DriftDir * (0.39 + u * 4.2))
				n.Part.Transparency = 0.02 + u * 0.98
			end
		end

		if p >= 1 then
			conn:Disconnect()
			for _, n in puffs do
				if n.Part.Parent then
					n.Part:Destroy()
				end
			end
		end
	end)
end

-- Anexa a Fūma Shuriken na mão direita antes do arremesso
function NarutoVFX.AttachFuumaHand(character: Model, holdDuration: number, isRedKyuubi: boolean?)
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not hand then
		return
	end
	local model, hub = createFuumaShurikenRig(makeVFXFolder(), 0.88, isRedKyuubi)
	hub.Anchored = false
	hub.CFrame = hand.CFrame * CFrame.new(0, -0.5, 0) * CFrame.Angles(0, math.rad(90), math.rad(90))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = hub
	weld.Parent = hub

	Debris:AddItem(model, math.max(0.05, holdDuration))
end

local activeFuumaProjs: { [string]: { Model: Model, Hub: Part, Conn: RBXScriptConnection?, Done: boolean, IsRed: boolean } } = {}
local activeFuumaTransforms: {
	[Model]: {
		Model: Model,
		Hub: Part,
		Conn: RBXScriptConnection?,
		SavedParts: { { Part: BasePart, Trans: number } },
		SavedDecals: { { Decal: Decal, Trans: number } },
		Outline: Highlight?,
		OutlineWasEnabled: boolean,
	},
} = {}
local activeKunaiProjs: { [string]: { Model: Model, Core: Part, Conn: RBXScriptConnection?, Done: boolean, IsRed: boolean } } = {}

function NarutoVFX.StopFuumaProjectile(projId: string, hitPos: Vector3?)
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
		local mainCol = if st.IsRed then KYUUBI_RED else CHAKRA_BLUE
		local coreCol = if st.IsRed then KYUUBI_CORE else SMOKE_WHITE
		AnimeVFX.SpawnCrescentSlash(CFrame.new(pPos) * CFrame.Angles(math.rad(18), math.random() * 6.28, math.rad(28)), 1.4, 5.2, 180, 0.65, coreCol, mainCol, 0.20, 42)
		AnimeVFX.SpawnSparkShards(pPos, 9, coreCol, Color3.fromRGB(220, 230, 245), 24, 0.42, 0)
	end
end

function NarutoVFX.SpawnFuumaProjectile(projId: string, startPos: Vector3, aimDir: Vector3, distance: number, duration: number, isRedKyuubi: boolean?)
	NarutoVFX.StopFuumaProjectile(projId, nil)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local model, hub = createFuumaShurikenRig(makeVFXFolder(), 1.0, isRedKyuubi)
	hub.Anchored = true

	local state = {
		Model = model,
		Hub = hub,
		Conn = nil :: RBXScriptConnection?,
		Done = false,
		IsRed = isRedKyuubi == true,
	}
	activeFuumaProjs[projId] = state

	local startClock = os.clock()
	local lastTrail = 0
	local baseRot = CFrame.lookAt(startPos, startPos + dir).Rotation
	state.Conn = RunService.RenderStepped:Connect(function()
		if state.Done then
			return
		end
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.05, duration), 0, 1)
		local pos = startPos + dir * (distance * p)
		local spinAngle = elapsed * math.rad(1550)
		-- Disco girando em plano horizontal inclinado voando no ar
		hub.CFrame = CFrame.new(pos) * baseRot * CFrame.Angles(0, 0, math.rad(14)) * CFrame.Angles(0, spinAngle, math.rad(90))

		if (os.clock() - lastTrail) >= 0.055 then
			lastTrail = os.clock()
			AnimeVFX.SpawnCrescentSlash(
				CFrame.new(pos) * baseRot * CFrame.Angles(0, spinAngle * 0.5, math.rad(14)),
				2.0,
				3.4,
				200,
				0.34,
				SMOKE_WHITE,
				if state.IsRed then KYUUBI_RED else CHAKRA_CORE,
				0.12,
				34
			)
		end

		if p >= 1 then
			NarutoVFX.StopFuumaProjectile(projId, nil)
		end
	end)
end

-- Cola a Fūma Shuriken normal girando no torso do inimigo durante 0.5s aplicando cortes contínuos
function NarutoVFX.StickFuumaProjectile(projId: string, target: Model, aimDir: Vector3, duration: number, isRedKyuubi: boolean?)
	local st = activeFuumaProjs[projId]
	if st then
		if st.Conn then
			st.Conn:Disconnect()
			st.Conn = nil
		end
	else
		local model, hub = createFuumaShurikenRig(makeVFXFolder(), 1.0, isRedKyuubi)
		hub.Anchored = true
		st = {
			Model = model,
			Hub = hub,
			Conn = nil,
			Done = false,
			IsRed = isRedKyuubi == true,
		}
		activeFuumaProjs[projId] = st
	end

	local s = st :: { Model: Model, Hub: Part, Conn: RBXScriptConnection?, Done: boolean, IsRed: boolean }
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
			NarutoVFX.StopFuumaProjectile(projId, if tRoot then tRoot.Position else nil)
			return
		end
		local spinAngle = elapsed * math.rad(2200)
		local stickPos = tRoot.Position - dir * 1.15 + Vector3.new(0, 0.35, 0)
		s.Hub.CFrame = CFrame.new(stickPos) * baseRot * CFrame.Angles(0, 0, math.rad(14)) * CFrame.Angles(0, spinAngle, math.rad(90))
	end)
end

function NarutoVFX.SpawnFuumaGrindBurst(target: Model, aimDir: Vector3, isRedKyuubi: boolean?)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else torso.CFrame.LookVector
	local pos = torso.Position - dir * 0.75
	local red = isRedKyuubi == true
	local mainCol = if red then KYUUBI_RED else CHAKRA_BLUE
	local coreCol = if red then KYUUBI_CORE else SMOKE_WHITE
	local tiltRot = CFrame.Angles((math.random() - 0.5) * 1.1, math.random() * math.pi * 2, (math.random() - 0.5) * 1.1)
	AnimeVFX.SpawnCrescentSlash(CFrame.new(pos) * tiltRot, 1.3, 4.1, 190, 0.45, coreCol, mainCol, 0.14, 38)
	AnimeVFX.SpawnSparkShards(pos, 5, coreCol, Color3.fromRGB(220, 232, 245), 22, 0.28, 0)
end

-- Esconde o corpo do Naruto enquanto transformado em Fūma Shuriken gigante giratória e revela com fumaça ao voltar
function NarutoVFX.SetFuumaTransformed(character: Model, active: boolean, isRedKyuubi: boolean?, playSmoke: boolean?)
	local existing = activeFuumaTransforms[character]
	if not active then
		if existing then
			activeFuumaTransforms[character] = nil
			if existing.Conn then
				existing.Conn:Disconnect()
				existing.Conn = nil
			end
			if existing.Model.Parent then
				existing.Model:Destroy()
			end
			for _, rec in existing.SavedParts do
				if rec.Part.Parent then
					rec.Part.Transparency = rec.Trans
				end
			end
			for _, rec in existing.SavedDecals do
				if rec.Decal.Parent then
					rec.Decal.Transparency = rec.Trans
				end
			end
			if existing.Outline and existing.Outline.Parent then
				existing.Outline.Enabled = existing.OutlineWasEnabled
			end
		end
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if playSmoke ~= false and root then
			NarutoVFX.SpawnSmokePoof(root.Position, 1.35)
			CombatSFX.PlaySmokePoof(root.Position)
		end
		return
	end

	if existing then
		NarutoVFX.SetFuumaTransformed(character, false, isRedKyuubi, false)
	end

	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local savedParts: { { Part: BasePart, Trans: number } } = {}
	local savedDecals = {}
	local outline: Highlight? = nil
	local outlineWasEnabled = true
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(savedParts, { Part = d, Trans = d.Transparency })
			d.Transparency = 1
		elseif d:IsA("Decal") then
			table.insert(savedDecals, { Decal = d, Trans = d.Transparency })
			d.Transparency = 1
		elseif d:IsA("Highlight") and (d.Name == "AnimeCelOutline" or d.Name == "CelOutline") then
			outline = d
			outlineWasEnabled = d.Enabled
			d.Enabled = false
		end
	end

	local red = isRedKyuubi == true
	local model, hub = createFuumaShurikenRig(makeVFXFolder(), 1.08, red)
	hub.Anchored = true

	local state = {
		Model = model,
		Hub = hub,
		Conn = nil :: RBXScriptConnection?,
		SavedParts = savedParts,
		SavedDecals = savedDecals,
		Outline = outline,
		OutlineWasEnabled = outlineWasEnabled,
	}
	activeFuumaTransforms[character] = state

	local startClock = os.clock()
	local lastTrail = 0
	state.Conn = RunService.RenderStepped:Connect(function()
		if not character.Parent or not root.Parent then
			NarutoVFX.SetFuumaTransformed(character, false, red, false)
			return
		end
		local elapsed = os.clock() - startClock
		local spinAngle = elapsed * math.rad(1650)
		hub.CFrame = root.CFrame * CFrame.Angles(0, 0, math.rad(14)) * CFrame.Angles(0, spinAngle, math.rad(90))
		if (os.clock() - lastTrail) >= 0.05 then
			lastTrail = os.clock()
			AnimeVFX.SpawnCrescentSlash(
				CFrame.new(root.Position) * root.CFrame.Rotation * CFrame.Angles(0, spinAngle * 0.5, math.rad(14)),
				2.1,
				3.6,
				200,
				0.36,
				SMOKE_WHITE,
				if red then KYUUBI_RED else CHAKRA_CORE,
				0.13,
				36
			)
		end
	end)
end

function NarutoVFX.StopKunaiProjectile(projId: string, hitPos: Vector3?)
	local st = activeKunaiProjs[projId]
	if not st or st.Done then
		return
	end
	st.Done = true
	activeKunaiProjs[projId] = nil
	if st.Conn then
		st.Conn:Disconnect()
		st.Conn = nil
	end
	local pPos = hitPos or (if st.Core.Parent then st.Core.Position else nil)
	if st.Model.Parent then
		st.Model:Destroy()
	end
	if pPos then
		local mainCol = if st.IsRed then KYUUBI_RED else CHAKRA_BLUE
		AnimeVFX.SpawnSparkShards(pPos, 7, SMOKE_WHITE, mainCol, 22, 0.34, 0)
	end
end

function NarutoVFX.SpawnKunaiProjectile(projId: string, startPos: Vector3, aimDir: Vector3, distance: number, duration: number, isRedKyuubi: boolean?)
	NarutoVFX.StopKunaiProjectile(projId, nil)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local model, core = createKunaiRig(makeVFXFolder(), isRedKyuubi)
	core.Anchored = true

	local state = {
		Model = model,
		Core = core,
		Conn = nil :: RBXScriptConnection?,
		Done = false,
		IsRed = isRedKyuubi == true,
	}
	activeKunaiProjs[projId] = state

	local startClock = os.clock()
	local baseRot = CFrame.lookAt(startPos, startPos + dir).Rotation
	state.Conn = RunService.RenderStepped:Connect(function()
		if state.Done then
			return
		end
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.04, duration), 0, 1)
		local pos = startPos + dir * (distance * p)
		core.CFrame = CFrame.new(pos) * baseRot * CFrame.Angles(0, 0, elapsed * math.rad(960))
		if p >= 1 then
			NarutoVFX.StopKunaiProjectile(projId, nil)
		end
	end)
end

return NarutoVFX
