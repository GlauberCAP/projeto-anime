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

local function makeSubFolder(name: string): Folder
	local sub = Instance.new("Folder")
	sub.Name = name
	sub.Parent = makeVFXFolder()
	return sub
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

	local isKaioken = character:GetAttribute("GokuKaioken") == true or character:GetAttribute("SkinId") == "Kaioken"
	local edgeCol = if isKaioken then KAI_RED else KI_GOLD
	AnimeVFX.AttachLimbTrail(character, limbName, KI_CORE, edgeCol, if isFinisher then 0.36 else 0.22, if isFinisher then 1.0 else 0.7)
end

function GokuVFX.SpawnM1Burst(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local isKaioken = character:GetAttribute("GokuKaioken") == true or character:GetAttribute("SkinId") == "Kaioken"
	local col = if isKaioken then KAI_RED else KI_GOLD
	local cf = root.CFrame * CFrame.new(0, 0.25, -2.5)
	if comboStep >= 5 then
		AnimeVFX.SpawnShockwaveRing(cf * CFrame.Angles(math.rad(90), 0, 0), 0.9, 5.8, 0.75, col, 0.26)
		AnimeVFX.SpawnSparkShards(cf.Position, 10, KI_CORE, col, 26, 0.65, 0.1)
	else
		AnimeVFX.SpawnCrescentSlash(cf * CFrame.Angles(0, 0, math.rad(if comboStep % 2 == 0 then 20 else -20)), 1.2, 3.6, 150, 0.48, KI_CORE, col, 0.18, 28)
	end
end

local activeKiShots: { [string]: (Vector3?) -> () } = {}
local activeUtilityCharges: { [Model]: () -> () } = {}

function GokuVFX.StopKiShot(projId: string, hitPos: Vector3?)
	local fn = activeKiShots[projId]
	if fn then
		activeKiShots[projId] = nil
		fn(hitPos)
	end
end

function GokuVFX.StopUtilityKiCharge(character: Model)
	local stopFn = activeUtilityCharges[character]
	if stopFn then
		activeUtilityCharges[character] = nil
		stopFn()
	end
end

function GokuVFX.StartUtilityKiCharge(character: Model, maxHold: number, isKaioken: boolean)
	GokuVFX.StopUtilityKiCharge(character)
	local folder = makeSubFolder("UtilKiChargeVFX")
	local outerCol = if isKaioken then KAI_RED else KI_GOLD
	local core = makePart("UtilKiCore", Vector3.new(0.75, 0.75, 0.75), KI_CORE, 0.05, Enum.PartType.Ball)
	local shell = makePart("UtilKiShell", Vector3.new(1.25, 1.25, 1.25), outerCol, 0.30, Enum.PartType.Ball)
	local ring = makePart("UtilKiRing", Vector3.new(1.9, 0.14, 1.9), outerCol, 0.25, Enum.PartType.Cylinder)
	local light = Instance.new("PointLight")
	light.Color = outerCol
	light.Range = 12
	light.Brightness = 2.2
	light.Parent = core
	core.Parent = folder
	shell.Parent = folder
	ring.Parent = folder

	local stopped = false
	local start = os.clock()
	local lastArc = 0
	local conn: RBXScriptConnection

	local function cleanup()
		if stopped then
			return
		end
		stopped = true
		activeUtilityCharges[character] = nil
		if conn then
			conn:Disconnect()
		end
		if folder.Parent then
			folder:Destroy()
		end
	end
	activeUtilityCharges[character] = cleanup

	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - start
		if stopped or not character.Parent or elapsed >= (maxHold + 1.5) then
			cleanup()
			return
		end
		local rHand = character:FindFirstChild("RightHand") :: BasePart?
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local palmPos = if rHand
			then rHand.Position
			elseif root then (root.CFrame * CFrame.new(1.3, 0.35, -0.4)).Position
			else nil
		if not palmPos then
			cleanup()
			return
		end

		local t = math.clamp(elapsed / 0.45, 0, 1)
		local pulse = math.sin(elapsed * 26) * 0.10
		local cSz = 0.68 + t * 0.62 + pulse
		local sSz = 1.15 + t * 1.05 + pulse * 1.4
		core.Size = Vector3.new(cSz, cSz, cSz)
		shell.Size = Vector3.new(sSz, sSz, sSz)
		ring.Size = Vector3.new(0.10, sSz * 1.35, sSz * 1.35)
		core.Position = palmPos
		shell.Position = palmPos
		ring.CFrame = CFrame.new(palmPos) * CFrame.Angles(elapsed * 5.2, elapsed * 6.8, math.rad(90))
		light.Range = 10 + t * 10
		light.Brightness = 1.8 + t * 1.8

		if (os.clock() - lastArc) >= 0.085 then
			lastArc = os.clock()
			AnimeVFX.SpawnSparkShards(palmPos, 2, KI_CORE, outerCol, 12, 0.22, 0.03)
		end
	end)
end

function GokuVFX.SpawnKiShot(startPos: Vector3, aimDir: Vector3, distance: number, duration: number, isKaioken: boolean, projId: string?, isBig: boolean?)
	local shotFolder = makeSubFolder("KiShotVFX")
	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
	local outerCol = if isKaioken then KAI_RED else KI_GOLD
	local scale = if isBig then 1.92 else 1.0

	local core = makePart("KiOrbCore", Vector3.new(1.2, 1.2, 1.2) * scale, KI_CORE, 0.05, Enum.PartType.Ball)
	local shell = makePart("KiOrbShell", Vector3.new(1.85, 1.85, 1.85) * scale, outerCol, 0.32, Enum.PartType.Ball)
	core.Parent = shotFolder
	shell.Parent = shotFolder

	local coronaRing: Part? = nil
	if isBig then
		local r = makePart("KiOrbCorona", Vector3.new(0.16, 4.6, 4.6), outerCol, 0.38, Enum.PartType.Cylinder)
		r.Parent = shotFolder
		coronaRing = r
		local l = Instance.new("PointLight")
		l.Color = outerCol
		l.Range = 18
		l.Brightness = 2.8
		l.Parent = core
	end

	AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(startPos, startPos + dir) * CFrame.Angles(math.rad(90), 0, 0), 0.6 * scale, 2.8 * scale, 0.38 * scale, outerCol, 0.18)

	local start = os.clock()
	local stopped = false
	local lastRingAt = 0
	local conn: RBXScriptConnection

	local function finishKi(hitPos: Vector3?)
		if stopped then
			return
		end
		stopped = true
		if projId then
			activeKiShots[projId] = nil
		end
		conn:Disconnect()
		if shotFolder.Parent then
			shotFolder:Destroy()
		end
		if hitPos then
			local bScale = if isBig then 1.85 else 1.0
			AnimeVFX.SpawnCelBurst(hitPos, 1.0 * bScale, 4.8 * bScale, KI_CORE, outerCol, if isBig then 0.30 else 0.22, if isBig then 14 else 10)
			AnimeVFX.SpawnSparkShards(hitPos, if isBig then 10 else 6, KI_CORE, outerCol, if isBig then 36 else 28, if isBig then 0.48 else 0.36, 0.06)
			if isBig then
				AnimeVFX.SpawnShockwaveRing(CFrame.new(hitPos), 1.4, 9.5, 0.85, outerCol, 0.28)
			end
		end
	end

	if projId then
		activeKiShots[projId] = finishKi
	end

	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - start
		local p = math.clamp(elapsed / math.max(0.04, duration), 0, 1)
		if p >= 1 then
			finishKi(nil)
			return
		end
		local pos = startPos + dir * (distance * p)
		core.CFrame = CFrame.new(pos)
		shell.CFrame = CFrame.new(pos)
		if isBig then
			local pulse = 1 + math.sin(elapsed * 22) * 0.08
			core.Size = Vector3.new(2.3, 2.3, 2.3) * pulse
			shell.Size = Vector3.new(3.55, 3.55, 3.55) * pulse
			if coronaRing and coronaRing.Parent then
				coronaRing.CFrame = CFrame.new(pos) * CFrame.Angles(elapsed * 6.5, elapsed * 8.2, math.rad(90))
			end
			if (elapsed - lastRingAt) >= 0.16 then
				lastRingAt = elapsed
				AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(pos, pos + dir) * CFrame.Angles(math.rad(90), 0, 0), 1.0, 3.8, 0.32, outerCol, 0.22)
			end
		end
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

function GokuVFX.SpawnKamehamehaCharge(character: Model, maxHold: number, isStopped: () -> boolean)
	task.spawn(function()
		local chargeFolder = makeSubFolder("KameChargeVFX")
		local core = makePart("KameChargeCore", Vector3.new(0.8, 0.8, 0.8), KI_CORE, 0.05, Enum.PartType.Ball)
		local shell = makePart("KameChargeShell", Vector3.new(1.3, 1.3, 1.3), KI_CYAN, 0.32, Enum.PartType.Ball)
		local glow = Instance.new("PointLight")
		glow.Color = KI_CYAN
		glow.Range = 16
		glow.Brightness = 2.6
		glow.Parent = core
		core.Parent = chargeFolder
		shell.Parent = chargeFolder

		local start = os.clock()
		local lastArc = 0
		while character.Parent and not isStopped() and (os.clock() - start) < maxHold do
			local frac = math.clamp((os.clock() - start) / 3.0, 0, 1)
			local rHand = character:FindFirstChild("RightHand") :: BasePart?
			local lHand = character:FindFirstChild("LeftHand") :: BasePart?
			local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
			local orbPos = if rHand and lHand
				then (rHand.Position + lHand.Position) * 0.5
				elseif torso then (torso.CFrame * CFrame.new(0.7, -0.35, -0.6)).Position
				else Vector3.zero

			local sz = 1.0 + frac * 3.4 + math.sin(os.clock() * 26) * 0.14
			core.Position = orbPos
			shell.Position = orbPos
			core.Size = Vector3.new(sz * 0.56, sz * 0.56, sz * 0.56)
			shell.Size = Vector3.new(sz, sz, sz)
			glow.Range = 14 + frac * 18
			glow.Brightness = 2.4 + frac * 2.5

			if (os.clock() - lastArc) >= 0.085 then
				lastArc = os.clock()
				AnimeVFX.SpawnLightningArcs(orbPos, 3, KI_CORE, KI_CYAN, 1.8 + frac * 3.0, 0.10, 0.12)
				if frac > 0.35 then
					AnimeVFX.SpawnShockwaveRing(CFrame.new(orbPos), sz * 0.8, 0.4, 0.35, KI_CYAN, 0.18)
				end
			end
			RunService.RenderStepped:Wait()
		end

		if chargeFolder.Parent then
			chargeFolder:Destroy()
		end
	end)
end

function GokuVFX.SpawnKamehameha(
	character: Model,
	originPos: Vector3,
	aimDir: Vector3,
	chargeTime: number,
	range: number,
	beamDuration: number,
	scaleMult: number?,
	exactDiam: number?,
	wallStopPos: Vector3?,
	wallStopNormal: Vector3?
)
	local scale = scaleMult or 1.0
	local rightHand = (character:FindFirstChild("RightHand") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if chargeTime > 0.02 and rightHand then
		AnimeVFX.SpawnCelBurst(rightHand.Position, 0.7, 2.8 * scale, KI_CORE, KI_CYAN, chargeTime, 6)
		AnimeVFX.SpawnLightningArcs(rightHand.Position, 4, KI_CORE, KI_CYAN, 2.6, 0.09, chargeTime)
	end

	local function spawnBeamBody()
		if not character.Parent then
			return
		end
		local beamFolder = makeSubFolder("KameBeamVFX")
		local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
		local safeRange = math.max(2.0, range)
		local beamStart = originPos
		local beamCenter = beamStart + dir * (safeRange * 0.5)
		local beamCF = CFrame.lookAt(beamCenter, beamCenter + dir) * CFrame.Angles(0, math.rad(90), 0)

		local outerDiam = exactDiam or (3.9 + 6.4 * scale)
		local midDiam = outerDiam * 0.72
		local innerDiam = outerDiam * 0.42
		local muzDiam = outerDiam * 0.95

		local innerCyl = makePart("KameCore", Vector3.new(safeRange, innerDiam, innerDiam), Color3.fromRGB(255, 255, 255), 0.0, Enum.PartType.Cylinder)
		local midCyl = makePart("KameMid", Vector3.new(safeRange, midDiam, midDiam), KI_CORE, 0.16, Enum.PartType.Cylinder)
		local outerCyl = makePart("KameOuter", Vector3.new(safeRange, outerDiam, outerDiam), KI_CYAN, 0.42, Enum.PartType.Cylinder)
		local muzzle = makePart("KameMuzzle", Vector3.new(muzDiam, muzDiam, muzDiam), KI_CORE, 0.14, Enum.PartType.Ball)
		local muzzleGlow = makePart("KameMuzzleOuter", Vector3.new(muzDiam * 1.45, muzDiam * 1.45, muzDiam * 1.45), KI_CYAN, 0.46, Enum.PartType.Ball)
		local beamLight = Instance.new("PointLight")
		beamLight.Color = KI_CYAN
		beamLight.Range = 28 + 16 * scale
		beamLight.Brightness = 4.2
		beamLight.Parent = muzzle

		innerCyl.CFrame = beamCF
		midCyl.CFrame = beamCF
		outerCyl.CFrame = beamCF
		muzzle.CFrame = CFrame.new(beamStart)
		muzzleGlow.CFrame = CFrame.new(beamStart)
		innerCyl.Parent = beamFolder
		midCyl.Parent = beamFolder
		outerCyl.Parent = beamFolder
		muzzle.Parent = beamFolder
		muzzleGlow.Parent = beamFolder

		local lookRay = CFrame.lookAt(beamStart, beamStart + dir)
		AnimeVFX.PlayImpactFrame(Color3.fromRGB(165, 235, 255), 0.055, false)
		AnimeVFX.SpawnCelBurst(beamStart, 1.8 * scale, 9.5 * scale, KI_CORE, KI_CYAN, 0.34, 16)
		AnimeVFX.SpawnShockwaveRing(lookRay * CFrame.Angles(math.rad(90), 0, 0), 1.4, 8.5 * scale + 3.0, 1.1, KI_CYAN, 0.36)
		AnimeVFX.SpawnDustBurst(beamStart - Vector3.new(0, 2.2, 0), nil, 8)

		if wallStopPos then
			local wNorm = wallStopNormal or -dir
			local wallRot = CFrame.lookAt(wallStopPos, wallStopPos + wNorm) * CFrame.Angles(math.rad(90), 0, 0)
			AnimeVFX.SpawnCelBurst(wallStopPos, 1.6 * scale, 9.0 * scale, KI_CORE, KI_CYAN, 0.36, 14)
			AnimeVFX.SpawnShockwaveRing(wallRot, 1.2, outerDiam * 1.35, 1.1, KI_CYAN, 0.34)
			AnimeVFX.SpawnSparkShards(wallStopPos, 10, KI_CORE, KI_CYAN, 32, 0.48, 0.20)
		end

		local startClock = os.clock()
		local lastRing = 0
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local elapsed = os.clock() - startClock
			local p = math.clamp(elapsed / beamDuration, 0, 1)
			if p >= 1 then
				conn:Disconnect()
				if beamFolder.Parent then
					beamFolder:Destroy()
				end
				return
			end
			local pulse = 1 + math.sin(elapsed * 46) * 0.11
			local shrink = if p > 0.80 then (1 - (p - 0.80) / 0.20) else 1
			local rIn = innerDiam * pulse * shrink
			local rMid = midDiam * pulse * shrink
			local rOut = outerDiam * pulse * shrink
			innerCyl.Size = Vector3.new(safeRange, math.max(0.15, rIn), math.max(0.15, rIn))
			midCyl.Size = Vector3.new(safeRange, math.max(0.2, rMid), math.max(0.2, rMid))
			outerCyl.Size = Vector3.new(safeRange, math.max(0.25, rOut), math.max(0.25, rOut))
			outerCyl.Transparency = 0.42 + 0.58 * (1 - shrink)
			midCyl.Transparency = 0.16 + 0.84 * (1 - shrink)
			innerCyl.Transparency = 0.0 + 1.0 * (1 - shrink)
			muzzle.Size = Vector3.new(muzDiam, muzDiam, muzDiam) * pulse * shrink
			muzzleGlow.Size = Vector3.new(muzDiam * 1.45, muzDiam * 1.45, muzDiam * 1.45) * pulse * shrink
			beamLight.Brightness = 4.2 * shrink

			if (elapsed - lastRing) >= 0.14 and p < 0.82 then
				lastRing = elapsed
				local span = math.max(4, safeRange * 0.78)
				local ringPos = beamStart + dir * ((elapsed * 28) % span)
				AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(ringPos, ringPos + dir) * CFrame.Angles(math.rad(90), 0, 0), rIn * 0.9, rOut * 1.55, 0.7, KI_CYAN, 0.22)
				AnimeVFX.SpawnLightningArcs(beamStart + dir * (math.random() * safeRange * 0.65), 2, KI_CORE, KI_CYAN, rOut * 0.65, 0.14, 0.16)
				if wallStopPos then
					local wNorm = wallStopNormal or -dir
					AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(wallStopPos, wallStopPos + wNorm) * CFrame.Angles(math.rad(90), 0, 0), 0.9, rOut * 1.2, 0.7, KI_CYAN, 0.22)
				end
			end
		end)
	end

	if chargeTime <= 0.01 then
		spawnBeamBody()
	else
		task.delay(chargeTime, spawnBeamBody)
	end
end

-- Aura contínua vermelha ardente do Kaioken (10s)
function GokuVFX.StartKaiokenAura(character: Model, duration: number)
	task.spawn(function()
		local folder = Instance.new("Folder")
		folder.Name = "GokuKaiokenAura"
		folder.Parent = Workspace

		local hl = Instance.new("Highlight")
		hl.Name = "KaiokenHighlight"
		hl.FillColor = KAI_RED
		hl.OutlineColor = Color3.fromRGB(255, 195, 165)
		hl.FillTransparency = 0.62
		hl.OutlineTransparency = 0.12
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Adornee = character
		hl.Parent = folder

		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local light = Instance.new("PointLight")
		light.Color = KAI_RED
		light.Range = 20
		light.Brightness = 2.8
		if root then
			light.Parent = root
		end

		local start = os.clock()
		while character.Parent and character:GetAttribute("GokuKaioken") == true and (os.clock() - start) < (duration + 0.5) do
			local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
			if torso then
				AnimeVFX.SpawnFlameTongues(torso.Position - Vector3.new(0, 1.4, 0), 3, Color3.fromRGB(255, 225, 200), KAI_RED, 0.95, 11.5, 2.2)
				if math.random() > 0.45 then
					AnimeVFX.SpawnLightningArcs(torso.Position, 2, KAI_CORE, KAI_RED, 3.6, 0.12, 0.14)
				end
			end
			task.wait(0.065)
		end

		if light.Parent then
			light:Destroy()
		end
		if folder.Parent then
			folder:Destroy()
		end
	end)
end

-- Modo Velocidade Máxima (5s): linhas pretas de velocidade + efeito piscando rápido no corpo
function GokuVFX.StartSuperSpeedMode(character: Model, duration: number)
	task.spawn(function()
		local folder = Instance.new("Folder")
		folder.Name = "GokuSuperSpeedVFX"
		folder.Parent = Workspace

		local savedTrans: { [BasePart]: number } = {}
		local function captureParts()
			for _, desc in character:GetDescendants() do
				if desc:IsA("BasePart") and desc.Name ~= "HumanoidRootPart" and not desc.Name:find("Hitbox") and savedTrans[desc] == nil then
					savedTrans[desc] = desc.Transparency
				end
			end
		end
		captureParts()

		local start = os.clock()
		local step = 0
		while character.Parent and character:GetAttribute("GokuSuperSpeed") == true and (os.clock() - start) < (duration + 0.5) do
			step += 1
			local blinkAlpha = if (step % 2 == 0) then 0.52 else 0.0
			for part, orig in savedTrans do
				if part.Parent then
					part.Transparency = math.max(orig, blinkAlpha)
				end
			end

			local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
			if torso then
				-- Linhas pretas finas de velocidade riscando ao redor do Goku
				for s = 1, 2 do
					local offset = Vector3.new((math.random() - 0.5) * 4.2, (math.random() - 0.5) * 4.0, (math.random() - 0.5) * 4.2)
					local streak = makePart("SpeedLineBlack", Vector3.new(0.11, 0.11, 3.8 + math.random() * 2.4), Color3.fromRGB(16, 16, 20), 0.12, Enum.PartType.Block)
					streak.Material = Enum.Material.SmoothPlastic
					streak.CFrame = CFrame.new(torso.Position + offset) * torso.CFrame.Rotation
					streak.Parent = folder
					Debris:AddItem(streak, 0.12)
				end
			end
			task.wait(0.055)
		end

		for part, orig in savedTrans do
			if part.Parent then
				part.Transparency = orig
			end
		end
		if folder.Parent then
			folder:Destroy()
		end
	end)
end

function GokuVFX.SpawnSuperSpeedDodge(target: Model, side: string)
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	AnimeVFX.SpawnAfterimage(target, Color3.fromRGB(22, 22, 28), 0.26)
	local dirVec = root.CFrame.RightVector * (if side == "Left" then -1 else 1)
	local folder = makeVFXFolder()
	for idx = 1, 3 do
		local off = Vector3.new((math.random() - 0.5) * 1.4, (idx - 2) * 1.1, (math.random() - 0.5) * 1.2)
		local streak = makePart("DodgeSpeedLine", Vector3.new(0.20, 0.20, 6.4 + math.random() * 2.5), Color3.fromRGB(16, 16, 22), 0.06, Enum.PartType.Block)
		streak.Material = Enum.Material.SmoothPlastic
		streak.CFrame = CFrame.lookAt(root.Position + off, root.Position + off + dirVec * 6.0)
		streak.Parent = folder
		Debris:AddItem(streak, 0.18)
	end
	AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(root.Position, root.Position + dirVec) * CFrame.Angles(math.rad(90), 0, 0), 0.8, 5.2, 0.45, Color3.fromRGB(28, 28, 36), 0.20)
	AnimeVFX.SpawnSparkShards(root.Position, 6, Color3.fromRGB(240, 240, 255), Color3.fromRGB(20, 20, 26), 34, 0.28, 0.05)
end

function GokuVFX.SpawnKaiokenGrabCutscene(attacker: Model, _target: Model, originCF: CFrame, slamTime: number)
	GokuVFX.SpawnKaiokenDash(attacker, math.max(0.25, slamTime - 0.15), function()
		return attacker.Parent ~= nil
	end)
	task.delay(slamTime, function()
		local slamPos = (originCF * CFrame.new(0.35, -2.1, -4.35)).Position
		AnimeVFX.PlayImpactFrame(Color3.fromRGB(255, 85, 95), 0.06, false)
		AnimeVFX.SpawnCelBurst(slamPos + Vector3.new(0, 0.5, 0), 2.2, 13.0, KI_CORE, KAI_RED, 0.34, 18)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 1.8, 14.0, 1.1, KAI_RED, 0.34)
		AnimeVFX.SpawnGroundCrater(slamPos, 6.2, 8)
		AnimeVFX.SpawnDustBurst(slamPos, Color3.fromRGB(165, 130, 110), 8)
	end)
end

function GokuVFX.SpawnTeleportFlash(fromPos: Vector3, toPos: Vector3)
	for _, pos in { fromPos, toPos } do
		AnimeVFX.SpawnShockwaveRing(CFrame.new(pos) * CFrame.Angles(math.rad(90), 0, 0), 0.8, 7.0, 0.55, Color3.fromRGB(22, 22, 28), 0.18)
		AnimeVFX.SpawnCelBurst(pos, 1.0, 5.0, KI_CORE, Color3.fromRGB(22, 22, 28), 0.18, 10)
	end
end

function GokuVFX.SpawnSpiritBomb(character: Model, chargeTime: number, startPos: Vector3, impactPos: Vector3, travelTime: number)
	local bombFolder = makeSubFolder("SpiritBombVFX")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local orbPos = if root then (root.Position + Vector3.new(0, 10.5, 0)) else (startPos + Vector3.new(0, 10.5, 0))

	local core = makePart("SpiritCore", Vector3.new(1.5, 1.5, 1.5), KI_CORE, 0.05, Enum.PartType.Ball)
	local shell = makePart("SpiritShell", Vector3.new(2.2, 2.2, 2.2), KI_CYAN, 0.34, Enum.PartType.Ball)
	core.Position = orbPos
	shell.Position = orbPos
	core.Parent = bombFolder
	shell.Parent = bombFolder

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
		if bombFolder.Parent then
			bombFolder:Destroy()
		end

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
