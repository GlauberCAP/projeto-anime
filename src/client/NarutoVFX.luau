--!strict

-- VFX próprios do Naruto Clássico (fumaça de clones Kage Bunshin, Rasengan espiral azul e Manto da Kyuubi) - 100% em pool/geometria 3D.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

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

function NarutoVFX.SpawnUzumakiCutscene(attacker: Model, target: Model, originCF: CFrame, finisherTime: number)
	NarutoVFX.SpawnSmokePoof(originCF.Position, 1.2)
	task.delay(0.18, function()
		if attacker.Parent then
			NarutoVFX.SpawnSmokePoof((originCF * CFrame.new(-1.8, 3.8, -2.5)).Position, 0.9)
			NarutoVFX.SpawnSmokePoof((originCF * CFrame.new(1.8, 3.8, -2.5)).Position, 0.9)
		end
	end)
	for _, tHit in { 0.48, 0.72, 0.94 } do
		task.delay(tHit, function()
			if target.Parent then
				AnimeVFX.FlashCharacterRim(target, FOX_ORANGE, 0.16)
				AnimeVFX.SpawnSparkShards((originCF * CFrame.new(0, 4.8, -3.4)).Position, 8, CHAKRA_CORE, FOX_ORANGE, 24, 0.5, 0.1)
			end
		end)
	end
	task.delay(finisherTime, function()
		local slamPos = (originCF * CFrame.new(0, -1.6, -4.1)).Position
		AnimeVFX.PlayImpactFrame(FOX_ORANGE, 0.065, false)
		AnimeVFX.SpawnCelBurst(slamPos + Vector3.new(0, 1.0, 0), 2.4, 12.0, SMOKE_WHITE, FOX_ORANGE, 0.34, 16)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 1.6, 12.0, 1.0, FOX_ORANGE, 0.32)
		AnimeVFX.SpawnGroundCrater(slamPos, 6.4, 10)
		AnimeVFX.SpawnGroundCrack(originCF.Position, originCF.LookVector, 12.5, FOX_ORANGE)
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
