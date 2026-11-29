--!strict

-- VFX próprios do Goku (Saga dos Saiyajins / Kaioken) - efeitos procedurais em pool e RenderStepped leve.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local GokuVFX = {}

local KI_CORE = Color3.fromRGB(235, 250, 255)
local KI_CYAN = Color3.fromRGB(55, 195, 255)
local KI_GOLD = Color3.fromRGB(255, 200, 70)
local KAI_RED = Color3.fromRGB(245, 34, 52)
local KAI_CORE = Color3.fromRGB(255, 165, 175)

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

local function makePart(name: string, size: Vector3, color: Color3, transparency: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.Neon
	p.Transparency = transparency
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

function GokuVFX.SpawnM1Ki(character: Model, comboStep: number)
	local isFinisher = comboStep >= 5
	local limbName = if comboStep == 2
		then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
		elseif comboStep == 4 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")

	local isKaioken = character:GetAttribute("SkinId") == "Kaioken"
	local edgeCol = if isKaioken then KAI_RED else KI_GOLD
	AnimeVFX.AttachLimbTrail(character, limbName, KI_CORE, edgeCol, if isFinisher then 0.36 else 0.22, if isFinisher then 1.0 else 0.7)
end

function GokuVFX.SpawnM1Burst(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local isKaioken = character:GetAttribute("SkinId") == "Kaioken"
	local col = if isKaioken then KAI_RED else KI_GOLD
	local cf = root.CFrame * CFrame.new(0, 0.25, -2.5)
	if comboStep >= 5 then
		AnimeVFX.SpawnShockwaveRing(cf * CFrame.Angles(math.rad(90), 0, 0), 0.9, 5.8, 0.75, col, 0.26)
		AnimeVFX.SpawnSparkShards(cf.Position, 10, KI_CORE, col, 26, 0.65, 0.1)
	else
		AnimeVFX.SpawnCrescentSlash(cf * CFrame.Angles(0, 0, math.rad(if comboStep % 2 == 0 then 20 else -20)), 1.2, 3.6, 150, 0.48, KI_CORE, col, 0.18, 28)
	end
end

function GokuVFX.SpawnKiShot(startPos: Vector3, aimDir: Vector3, distance: number, duration: number, isKaioken: boolean)
	local folder = makeVFXFolder()
	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
	local outerCol = if isKaioken then KAI_RED else KI_GOLD

	local core = makePart("KiOrbCore", Vector3.new(1.2, 1.2, 1.2), KI_CORE, 0.05, Enum.PartType.Ball)
	local shell = makePart("KiOrbShell", Vector3.new(1.85, 1.85, 1.85), outerCol, 0.35, Enum.PartType.Ball)
	core.Parent = folder
	shell.Parent = folder

	AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(startPos, startPos + dir) * CFrame.Angles(math.rad(90), 0, 0), 0.6, 2.8, 0.38, outerCol, 0.18)

	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local p = math.clamp((os.clock() - start) / duration, 0, 1)
		if p >= 1 then
			conn:Disconnect()
			core:Destroy()
			shell:Destroy()
			return
		end
		local pos = startPos + dir * (distance * p)
		core.CFrame = CFrame.new(pos)
		shell.CFrame = CFrame.new(pos)
		shell.Transparency = 0.35 + 0.65 * math.max(0, (p - 0.7) / 0.3)
	end)
end

function GokuVFX.SpawnKaiokenDash(character: Model, duration: number, stillDashing: () -> boolean)
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end

	AnimeVFX.FlashCharacterRim(character, KAI_RED, duration + 0.25)
	AnimeVFX.AttachLimbTrail(character, "UpperTorso", KAI_CORE, KAI_RED, duration, 2.0)
	AnimeVFX.SpawnFlameTongues(torso.Position, 6, KAI_CORE, KAI_RED, 0.55, 7.5, 1.6)

	task.spawn(function()
		local start = os.clock()
		while (os.clock() - start) < duration and stillDashing() and character.Parent and torso.Parent do
			AnimeVFX.SpawnAfterimage(character, KAI_RED, 0.20)
			AnimeVFX.SpawnLightningArcs(torso.Position, 2, KAI_CORE, KAI_RED, 3.0, 0.11, 0.14)
			AnimeVFX.SpawnFlameTongues(torso.Position, 2, KAI_CORE, KAI_RED, 0.38, 5.2, 0.9)
			task.wait(0.055)
		end
	end)
end

function GokuVFX.SpawnKamehameha(character: Model, originPos: Vector3, aimDir: Vector3, chargeTime: number, range: number, beamDuration: number)
	local rightHand = (character:FindFirstChild("RightHand") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if rightHand then
		AnimeVFX.SpawnCelBurst(rightHand.Position, 0.6, 2.6, KI_CORE, KI_CYAN, chargeTime, 6)
		AnimeVFX.SpawnLightningArcs(rightHand.Position, 4, KI_CORE, KI_CYAN, 2.4, 0.09, chargeTime)
	end

	task.delay(chargeTime, function()
		if not character.Parent then
			return
		end
		local folder = makeVFXFolder()
		local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local beamStart = if root then (root.Position + dir * 2.2 + Vector3.new(0, 0.2, 0)) else originPos
		local beamCenter = beamStart + dir * (range * 0.5)
		local beamCF = CFrame.lookAt(beamCenter, beamCenter + dir) * CFrame.Angles(0, math.rad(90), 0)

		local innerCyl = makePart("KameCore", Vector3.new(range, 2.6, 2.6), KI_CORE, 0.04, Enum.PartType.Cylinder)
		local outerCyl = makePart("KameOuter", Vector3.new(range, 4.8, 4.8), KI_CYAN, 0.28, Enum.PartType.Cylinder)
		local muzzle = makePart("KameMuzzle", Vector3.new(5.6, 5.6, 5.6), KI_CYAN, 0.18, Enum.PartType.Ball)
		innerCyl.CFrame = beamCF
		outerCyl.CFrame = beamCF
		muzzle.CFrame = CFrame.new(beamStart)
		innerCyl.Parent = folder
		outerCyl.Parent = folder
		muzzle.Parent = folder

		local lookRay = CFrame.lookAt(beamStart, beamStart + dir)
		AnimeVFX.SpawnShockwaveRing(lookRay * CFrame.Angles(math.rad(90), 0, 0), 1.4, 9.5, 1.0, KI_CYAN, 0.34)
		AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(beamStart + dir * (range * 0.45), beamStart + dir * range) * CFrame.Angles(math.rad(90), 0, 0), 1.6, 8.2, 0.85, KI_CORE, 0.36)
		AnimeVFX.SpawnDustBurst(beamStart - Vector3.new(0, 2.2, 0), nil, 7)

		local startClock = os.clock()
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local elapsed = os.clock() - startClock
			local p = math.clamp(elapsed / beamDuration, 0, 1)
			if p >= 1 then
				conn:Disconnect()
				innerCyl:Destroy()
				outerCyl:Destroy()
				muzzle:Destroy()
				return
			end
			local pulse = 1 + math.sin(elapsed * 42) * 0.12
			local shrink = if p > 0.72 then (1 - (p - 0.72) / 0.28) else 1
			local rIn = 2.6 * pulse * shrink
			local rOut = 4.8 * pulse * shrink
			innerCyl.Size = Vector3.new(range, math.max(0.2, rIn), math.max(0.2, rIn))
			outerCyl.Size = Vector3.new(range, math.max(0.3, rOut), math.max(0.3, rOut))
			outerCyl.Transparency = 0.28 + 0.72 * (1 - shrink)
			innerCyl.Transparency = 0.04 + 0.96 * (1 - shrink)
			muzzle.Size = Vector3.new(5.6, 5.6, 5.6) * pulse * shrink
		end)
	end)
end

function GokuVFX.SpawnSpiritBomb(character: Model, chargeTime: number, startPos: Vector3, impactPos: Vector3, travelTime: number)
	local folder = makeVFXFolder()
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local orbPos = if root then (root.Position + Vector3.new(0, 10.5, 0)) else (startPos + Vector3.new(0, 10.5, 0))

	local core = makePart("SpiritCore", Vector3.new(1.5, 1.5, 1.5), KI_CORE, 0.05, Enum.PartType.Ball)
	local shell = makePart("SpiritShell", Vector3.new(2.2, 2.2, 2.2), KI_CYAN, 0.34, Enum.PartType.Ball)
	core.Position = orbPos
	shell.Position = orbPos
	core.Parent = folder
	shell.Parent = folder

	local startClock = os.clock()
	local lastSpark = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		if elapsed < chargeTime then
			local u = math.clamp(elapsed / chargeTime, 0, 1)
			local sz = 2.0 + 11.5 * (u ^ 0.8)
			local curBase = if character.Parent and root and root.Parent then (root.Position + Vector3.new(0, 11.0, 0)) else orbPos
			core.Position = curBase
			shell.Position = curBase
			core.Size = Vector3.new(sz * 0.72, sz * 0.72, sz * 0.72)
			shell.Size = Vector3.new(sz, sz, sz)
			if os.clock() - lastSpark >= 0.09 then
				lastSpark = os.clock()
				AnimeVFX.SpawnLightningArcs(curBase, 2, KI_CORE, KI_CYAN, sz * 0.65, 0.14, 0.14)
			end
			return
		end

		local flyP = math.clamp((elapsed - chargeTime) / math.max(0.05, travelTime), 0, 1)
		if flyP < 1 then
			local flyStart = if character.Parent and root and root.Parent then (root.Position + Vector3.new(0, 11.0, 0)) else orbPos
			local pos = flyStart:Lerp(impactPos, flyP)
			core.Position = pos
			shell.Position = pos
			return
		end

		conn:Disconnect()
		core:Destroy()
		shell:Destroy()

		-- Detonação colossal da Genki Dama
		AnimeVFX.PlayImpactFrame(KI_CYAN, 0.085, true)
		AnimeVFX.FlashSpeedLines(KI_CYAN, 0.40, 0.85)
		AnimeVFX.SpawnCelBurst(impactPos + Vector3.new(0, 2.0, 0), 4.0, 24.0, KI_CORE, KI_CYAN, 0.48, 22)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(impactPos), 2.2, 20.0, 1.5, KI_CYAN, 0.42)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(impactPos + Vector3.new(0, 1.0, 0)) * CFrame.Angles(math.rad(45), math.rad(25), 0), 2.0, 16.0, 1.2, KI_CORE, 0.36)
		AnimeVFX.SpawnGroundCrater(impactPos, 9.5, 12)
		AnimeVFX.SpawnGroundCrack(impactPos, (impactPos - startPos), 18.0, KI_CYAN)
		AnimeVFX.SpawnLightningArcs(impactPos + Vector3.new(0, 2.0, 0), 10, KI_CORE, KI_CYAN, 8.5, 0.22, 0.30)
		AnimeVFX.SpawnDustBurst(impactPos, nil, 10)
	end)
end

return GokuVFX
