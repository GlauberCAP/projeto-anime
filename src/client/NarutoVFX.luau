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

function NarutoVFX.SpawnRasenganChargeAndDash(character: Model, duration: number, stillActive: () -> boolean)
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not hand then
		return
	end

	local orbCore = Instance.new("Part")
	orbCore.Name = "RasenganCore"
	orbCore.Shape = Enum.PartType.Ball
	orbCore.Size = Vector3.new(1.15, 1.15, 1.15)
	orbCore.Color = CHAKRA_CORE
	orbCore.Material = Enum.Material.Neon
	orbCore.Transparency = 0.08
	orbCore.CanCollide = false
	orbCore.CanQuery = false
	orbCore.CanTouch = false
	orbCore.CastShadow = false
	orbCore.Massless = true
	orbCore.CFrame = hand.CFrame * CFrame.new(0, -0.35, 0)
	orbCore.Parent = character

	local orbShell = Instance.new("Part")
	orbShell.Name = "RasenganShell"
	orbShell.Shape = Enum.PartType.Ball
	orbShell.Size = Vector3.new(1.75, 1.75, 1.75)
	orbShell.Color = CHAKRA_BLUE
	orbShell.Material = Enum.Material.Neon
	orbShell.Transparency = 0.42
	orbShell.CanCollide = false
	orbShell.CanQuery = false
	orbShell.CanTouch = false
	orbShell.CastShadow = false
	orbShell.Massless = true
	orbShell.CFrame = orbCore.CFrame
	orbShell.Parent = character

	local w1 = Instance.new("WeldConstraint")
	w1.Part0 = hand
	w1.Part1 = orbCore
	w1.Parent = orbCore

	local w2 = Instance.new("WeldConstraint")
	w2.Part0 = hand
	w2.Part1 = orbShell
	w2.Parent = orbShell

	AnimeVFX.AttachLimbTrail(character, hand.Name, CHAKRA_CORE, CHAKRA_BLUE, duration, 1.05)

	task.spawn(function()
		local start = os.clock()
		while (os.clock() - start) < duration and stillActive() and character.Parent and hand.Parent do
			AnimeVFX.SpawnLightningArcs(orbCore.Position, 2, CHAKRA_CORE, CHAKRA_BLUE, 2.2, 0.09, 0.12)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(orbCore.Position) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), 0.7, 2.2, 0.28, CHAKRA_BLUE, 0.14)
			task.wait(0.055)
		end
		if orbCore.Parent then
			orbCore:Destroy()
		end
		if orbShell.Parent then
			orbShell:Destroy()
		end
	end)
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
	AnimeVFX.SpawnGroundCrater(pos, 6.2, 10)
	AnimeVFX.SpawnGroundCrack(pos, torso.CFrame.LookVector, 12.0, mainCol)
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

type CloneJointMap = { [string]: Motor6D }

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
	clone.Name = "UzumakiCutsceneClone"
	for _, d in clone:GetDescendants() do
		if d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Sound") or d:IsA("BodyMover") or d:IsA("Animator") then
			d:Destroy()
		elseif d:IsA("Folder") or d:IsA("Highlight") then
			if d.Name:sub(1, 7) == "DebugHB" or d.Name == "CelOutline" then
				d:Destroy()
			end
		elseif d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false
		elseif d:IsA("Motor6D") then
			joints[d.Name] = d
		elseif d:IsA("Humanoid") then
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			d.AutoRotate = false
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
	for name, motor in joints do
		if motor.Parent then
			if direct then
				motor.Transform = poseB[name] or CFrame.identity
			else
				local a = poseA[name] or CFrame.identity
				local b = poseB[name] or CFrame.identity
				motor.Transform = a:Lerp(b, alpha)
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

return NarutoVFX
