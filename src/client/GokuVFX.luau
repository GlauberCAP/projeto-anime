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

type KaiokenTintSnapshot = {
	Token: number,
	ExpireAt: number,
	Parts: { { Part: BasePart, Color: Color3 } },
	BodyColors: { { Obj: BodyColors, Head: Color3, LeftArm: Color3, LeftLeg: Color3, RightArm: Color3, RightLeg: Color3, Torso: Color3 } },
	Shirts: { { Obj: Shirt, Color: Color3 } },
	Pants: { { Obj: Pants, Color: Color3 } },
	Meshes: { { Obj: SpecialMesh, VertexColor: Vector3 } },
	Light: PointLight?,
}

local activeKaiokenAssaultTints: { [Model]: KaiokenTintSnapshot } = {}

local function restoreKaiokenTintSnapshot(character: Model, snap: KaiokenTintSnapshot)
	for _, item in snap.Parts do
		if item.Part.Parent then
			item.Part.Color = item.Color
		end
	end
	for _, item in snap.BodyColors do
		if item.Obj.Parent then
			item.Obj.HeadColor3 = item.Head
			item.Obj.LeftArmColor3 = item.LeftArm
			item.Obj.LeftLegColor3 = item.LeftLeg
			item.Obj.RightArmColor3 = item.RightArm
			item.Obj.RightLegColor3 = item.RightLeg
			item.Obj.TorsoColor3 = item.Torso
		end
	end
	for _, item in snap.Shirts do
		if item.Obj.Parent then
			item.Obj.Color3 = item.Color
		end
	end
	for _, item in snap.Pants do
		if item.Obj.Parent then
			item.Obj.Color3 = item.Color
		end
	end
	for _, item in snap.Meshes do
		if item.Obj.Parent then
			item.Obj.VertexColor = item.VertexColor
		end
	end
	if snap.Light and snap.Light.Parent then
		snap.Light:Destroy()
	end
	AnimeVFX.SetCharacterPersistentGlow(character, false)
end

local function stopKaiokenAssaultTint(character: Model, expectedToken: number?)
	local snap = activeKaiokenAssaultTints[character]
	if not snap then
		return
	end
	if expectedToken and snap.Token ~= expectedToken then
		return
	end
	activeKaiokenAssaultTints[character] = nil
	restoreKaiokenTintSnapshot(character, snap)
end

local function applyCrimsonTintToSnapshot(snap: KaiokenTintSnapshot)
	local skinCrimson = Color3.fromRGB(232, 68, 76)
	local clothCrimson = Color3.fromRGB(255, 58, 68)
	local armorCrimson = Color3.fromRGB(220, 42, 54)
	for _, item in snap.Parts do
		if item.Part.Parent then
			item.Part.Color = item.Color:Lerp(armorCrimson, 0.78)
		end
	end
	for _, item in snap.BodyColors do
		if item.Obj.Parent then
			item.Obj.HeadColor3 = skinCrimson
			item.Obj.LeftArmColor3 = skinCrimson
			item.Obj.LeftLegColor3 = skinCrimson
			item.Obj.RightArmColor3 = skinCrimson
			item.Obj.RightLegColor3 = skinCrimson
			item.Obj.TorsoColor3 = skinCrimson
		end
	end
	for _, item in snap.Shirts do
		if item.Obj.Parent then
			item.Obj.Color3 = clothCrimson
		end
	end
	for _, item in snap.Pants do
		if item.Obj.Parent then
			item.Obj.Color3 = clothCrimson
		end
	end
	for _, item in snap.Meshes do
		if item.Obj.Parent then
			item.Obj.VertexColor = Vector3.new(2.3, 0.32, 0.38)
		end
	end
end

function GokuVFX.StartKaiokenAssaultTint(character: Model, maxDuration: number): number
	local existing = activeKaiokenAssaultTints[character]
	if existing then
		existing.Token += 1
		existing.ExpireAt = os.clock() + maxDuration
		applyCrimsonTintToSnapshot(existing)
		AnimeVFX.SetCharacterPersistentGlow(character, true, KAI_RED, 0.38, Color3.fromRGB(255, 195, 180), 0.08, 18, 0.14)
		local token = existing.Token
		task.delay(maxDuration + 0.05, function()
			stopKaiokenAssaultTint(character, token)
		end)
		return token
	end

	local snap: KaiokenTintSnapshot = {
		Token = 1,
		ExpireAt = os.clock() + maxDuration,
		Parts = {},
		BodyColors = {},
		Shirts = {},
		Pants = {},
		Meshes = {},
		Light = nil,
	}

	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") then
			table.insert(snap.Parts, { Part = desc, Color = desc.Color })
		elseif desc:IsA("BodyColors") then
			table.insert(snap.BodyColors, {
				Obj = desc,
				Head = desc.HeadColor3,
				LeftArm = desc.LeftArmColor3,
				LeftLeg = desc.LeftLegColor3,
				RightArm = desc.RightArmColor3,
				RightLeg = desc.RightLegColor3,
				Torso = desc.TorsoColor3,
			})
		elseif desc:IsA("Shirt") then
			table.insert(snap.Shirts, { Obj = desc, Color = desc.Color3 })
		elseif desc:IsA("Pants") then
			table.insert(snap.Pants, { Obj = desc, Color = desc.Color3 })
		elseif desc:IsA("SpecialMesh") then
			table.insert(snap.Meshes, { Obj = desc, VertexColor = desc.VertexColor })
		end
	end

	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if torso then
		local light = Instance.new("PointLight")
		light.Name = "KaiokenAssaultGlow"
		light.Color = KAI_RED
		light.Range = 22
		light.Brightness = 3.2
		light.Parent = torso
		snap.Light = light
	end

	activeKaiokenAssaultTints[character] = snap
	applyCrimsonTintToSnapshot(snap)
	AnimeVFX.SetCharacterPersistentGlow(character, true, KAI_RED, 0.38, Color3.fromRGB(255, 195, 180), 0.08, 18, 0.14)

	local token = snap.Token
	task.delay(maxDuration + 0.05, function()
		stopKaiokenAssaultTint(character, token)
	end)
	return token
end

function GokuVFX.StopKaiokenAssaultTint(character: Model)
	stopKaiokenAssaultTint(character, nil)
end

local function raycastFloor(samplePos: Vector3, extraExclude: { Instance }): Vector3
	local filter: { Instance } = {}
	for _, inst in extraExclude do
		table.insert(filter, inst)
	end
	local vfxFolder = Workspace:FindFirstChild("AnimeVFXFolder")
	if vfxFolder then
		table.insert(filter, vfxFolder)
	end
	local auraFolder = Workspace:FindFirstChild("GokuKaiokenAura")
	if auraFolder then
		table.insert(filter, auraFolder)
	end
	for _, child in Workspace:GetDescendants() do
		if child:IsA("Humanoid") and child.Parent then
			table.insert(filter, child.Parent)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = filter
	local result = Workspace:Raycast(samplePos + Vector3.new(0, 6, 0), Vector3.new(0, -28, 0), params)
	if result then
		return result.Position
	end
	return samplePos
end

local function spawnLandingPebbles(groundPos: Vector3, count: number)
	local folder = makeSubFolder("LandingPebblesVFX")
	local rockColors = {
		Color3.fromRGB(115, 108, 98),
		Color3.fromRGB(138, 126, 112),
		Color3.fromRGB(92, 86, 80),
	}
	type PebbleState = {
		Part: Part,
		Pos: Vector3,
		Vel: Vector3,
		RotSpeed: Vector3,
		FloorY: number,
		Bounced: boolean,
	}
	local pebbles: { PebbleState } = {}
	for i = 1, count do
		local angle = (i / count) * math.pi * 2 + (math.random() - 0.5) * 0.45
		local radius = 1.1 + math.random() * 1.4
		local sz = Vector3.new(0.24 + math.random() * 0.36, 0.18 + math.random() * 0.28, 0.24 + math.random() * 0.38)
		local pebble = makePart("LandingPebble", sz, rockColors[(i % #rockColors) + 1], 0.0, Enum.PartType.Block)
		pebble.Material = Enum.Material.Slate
		pebble.CastShadow = true
		local startPos = groundPos + Vector3.new(math.cos(angle) * radius, 0.16, math.sin(angle) * radius)
		pebble.CFrame = CFrame.new(startPos) * CFrame.Angles(math.random() * 3, math.random() * 3, math.random() * 3)
		pebble.Parent = folder
		local speedOut = 9.0 + math.random() * 12.0
		local speedUp = 9.5 + math.random() * 10.5
		table.insert(pebbles, {
			Part = pebble,
			Pos = startPos,
			Vel = Vector3.new(math.cos(angle) * speedOut, speedUp, math.sin(angle) * speedOut),
			RotSpeed = Vector3.new((math.random() - 0.5) * 14, (math.random() - 0.5) * 14, (math.random() - 0.5) * 14),
			FloorY = groundPos.Y + sz.Y * 0.45,
			Bounced = false,
		})
	end

	local startClock = os.clock()
	local lastClock = startClock
	local duration = 0.78
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local dt = math.clamp(now - lastClock, 0.001, 0.05)
		lastClock = now
		local elapsed = now - startClock
		if elapsed >= duration or not folder.Parent then
			conn:Disconnect()
			folder:Destroy()
			return
		end
		local fadeAlpha = math.clamp((elapsed - 0.48) / (duration - 0.48), 0, 1)
		for _, pState in pebbles do
			pState.Vel += Vector3.new(0, -48 * dt, 0)
			pState.Pos += pState.Vel * dt
			if pState.Pos.Y <= pState.FloorY then
				pState.Pos = Vector3.new(pState.Pos.X, pState.FloorY, pState.Pos.Z)
				if not pState.Bounced and math.abs(pState.Vel.Y) > 3.0 then
					pState.Bounced = true
					pState.Vel = Vector3.new(pState.Vel.X * 0.48, math.abs(pState.Vel.Y) * 0.34, pState.Vel.Z * 0.48)
				else
					pState.Vel = Vector3.new(pState.Vel.X * 0.72, 0, pState.Vel.Z * 0.72)
				end
			end
			pState.Part.CFrame = CFrame.new(pState.Pos)
				* CFrame.Angles(pState.RotSpeed.X * elapsed, pState.RotSpeed.Y * elapsed, pState.RotSpeed.Z * elapsed)
			pState.Part.Transparency = fadeAlpha
		end
	end)
end

function GokuVFX.SpawnM1Ki(character: Model, comboStep: number)
	local isFinisher = comboStep >= 5
	local limbName = if comboStep == 2
		then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
		elseif comboStep == 4 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")

	local isKaioken = character:GetAttribute("GokuKaioken") == true or character:GetAttribute("Awakened") == true
	local edgeCol = if isKaioken then KAI_RED else KI_GOLD
	AnimeVFX.AttachLimbTrail(character, limbName, KI_CORE, edgeCol, if isFinisher then 0.36 else 0.22, if isFinisher then 1.0 else 0.7)
end

function GokuVFX.SpawnM1Burst(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local isKaioken = character:GetAttribute("GokuKaioken") == true or character:GetAttribute("Awakened") == true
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
local activeKameCharges: { [Model]: () -> () } = {}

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

function GokuVFX.StartUtilityKiCharge(character: Model, maxHold: number, isKaioken: boolean, readyHold: number?)
	GokuVFX.StopUtilityKiCharge(character)
	local folder = makeSubFolder("UtilKiChargeVFX")
	local outerCol = if isKaioken then KAI_RED else KI_GOLD
	local core = makePart("UtilKiCore", Vector3.new(0.55, 0.55, 0.55), KI_CORE, 0.05, Enum.PartType.Ball)
	local shell = makePart("UtilKiShell", Vector3.new(0.95, 0.95, 0.95), outerCol, 0.30, Enum.PartType.Ball)
	local ring = makePart("UtilKiRing", Vector3.new(1.5, 0.14, 1.5), outerCol, 0.25, Enum.PartType.Cylinder)
	local light = Instance.new("PointLight")
	light.Color = outerCol
	light.Range = 10
	light.Brightness = 1.8
	light.Parent = core
	core.Parent = folder
	shell.Parent = folder
	ring.Parent = folder

	local readyAt = math.max(0.15, readyHold or 0.80)
	local overchargeDur = math.max(0.5, maxHold - readyAt)
	local readyFlashFired = false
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

		local t = math.clamp(elapsed / readyAt, 0, 1)
		local isReady = elapsed >= readyAt
		local extraU = if isReady then math.clamp((elapsed - readyAt) / overchargeDur, 0, 1) else 0
		if isReady and not readyFlashFired then
			readyFlashFired = true
			AnimeVFX.FlashCharacterRim(character, outerCol, 0.22)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(palmPos) * CFrame.Angles(math.rad(90), 0, 0), 0.7, 3.6, 0.42, outerCol, 0.20)
			AnimeVFX.SpawnSparkShards(palmPos, 6, KI_CORE, outerCol, 18, 0.34, 0.04)
		end

		local pulse = math.sin(elapsed * (if isReady then 30 else 20)) * (if isReady then 0.12 else 0.07)
		local cSz = 0.52 + t * 0.66 + extraU * 0.28 + pulse
		local sSz = 0.90 + t * 1.05 + extraU * 0.46 + pulse * 1.4
		core.Size = Vector3.new(cSz, cSz, cSz)
		shell.Size = Vector3.new(sSz, sSz, sSz)
		ring.Size = Vector3.new(0.10, sSz * 1.35, sSz * 1.35)
		core.Position = palmPos
		shell.Position = palmPos
		local spinRate = if isReady then 8.2 else 4.6
		ring.CFrame = CFrame.new(palmPos) * CFrame.Angles(elapsed * spinRate, elapsed * (spinRate * 1.25), math.rad(90))
		light.Range = 9 + t * 8 + extraU * 5
		light.Brightness = 1.6 + t * 1.6 + extraU * 0.8

		local arcInterval = if isReady then 0.065 else 0.105
		if (os.clock() - lastArc) >= arcInterval then
			lastArc = os.clock()
			AnimeVFX.SpawnSparkShards(palmPos, if isReady then 3 else 2, KI_CORE, outerCol, if isReady then 15 else 11, 0.24, 0.03)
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

local KAIOKEN_SILHOUETTE_LIMBS: { [string]: boolean } = {
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	LeftHand = true,
	RightUpperArm = true,
	RightLowerArm = true,
	RightHand = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
	LeftFoot = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	RightFoot = true,
}

function GokuVFX.SpawnKaiokenZigZagStep(character: Model, fromPos: Vector3, toPos: Vector3, isFinal: boolean)
	GokuVFX.StartKaiokenAssaultTint(character, 0.45)

	local segVec = toPos - fromPos
	local segDist = segVec.Magnitude
	local dir = if segDist > 0.05 then segVec.Unit else Vector3.new(0, 0, -1)
	local lookCF = CFrame.lookAt(fromPos, fromPos + dir)
	local ringTilt = CFrame.Angles(math.rad(90), 0, 0)

	local folder = makeSubFolder("KaiokenZigZagVFX")
	local ghostParts: { Part } = {}
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		for _, child in character:GetChildren() do
			if child:IsA("BasePart") and KAIOKEN_SILHOUETTE_LIMBS[child.Name] and child.Transparency < 1 then
				local ghost = makePart("KaiokenZGhost", child.Size * 0.96, KAI_RED, 0.36, Enum.PartType.Block)
				ghost.CFrame = lookCF * root.CFrame:ToObjectSpace(child.CFrame)
				ghost.Parent = folder
				table.insert(ghostParts, ghost)
			end
		end
	end

	local coreBeam: Part? = nil
	local outerBeam: Part? = nil
	if segDist > 0.4 then
		local midPos = (fromPos + toPos) * 0.5
		local beamCF = CFrame.lookAt(midPos, toPos)
		coreBeam = makePart("KaiokenZCoreBeam", Vector3.new(0.36, 0.36, segDist), KAI_CORE, 0.04, Enum.PartType.Block)
		outerBeam = makePart("KaiokenZOuterBeam", Vector3.new(1.05, 1.05, segDist), KAI_RED, 0.34, Enum.PartType.Block)
		if coreBeam and outerBeam then
			coreBeam.CFrame = beamCF
			outerBeam.CFrame = beamCF
			coreBeam.Parent = folder
			outerBeam.Parent = folder
		end
	end

	AnimeVFX.SpawnShockwaveRing(lookCF * ringTilt, 0.9, 6.4, 0.52, KAI_RED, 0.22)
	AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(toPos, toPos + dir) * ringTilt, 1.1, if isFinal then 8.4 else 6.8, 0.58, KAI_CORE, 0.22)
	AnimeVFX.SpawnLightningArcs((fromPos + toPos) * 0.5, 3, KAI_CORE, KAI_RED, 4.4, 0.16, 0.20)
	AnimeVFX.SpawnFlameTongues(toPos, if isFinal then 7 else 4, KAI_CORE, KAI_RED, 0.42, 6.6, 1.3)

	local startClock = os.clock()
	local totalFade = 0.28
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - startClock) / totalFade, 0, 1)
		if alpha >= 1 or not folder.Parent then
			conn:Disconnect()
			folder:Destroy()
			return
		end
		if coreBeam and outerBeam and segDist > 0.4 then
			local shrink = 1 - alpha
			coreBeam.Size = Vector3.new(math.max(0.05, 0.36 * shrink), math.max(0.05, 0.36 * shrink), segDist)
			outerBeam.Size = Vector3.new(math.max(0.08, 1.05 * shrink), math.max(0.08, 1.05 * shrink), segDist)
			coreBeam.Transparency = 0.04 + 0.96 * alpha
			outerBeam.Transparency = 0.34 + 0.66 * alpha
		end
		local ghostTrans = 0.36 + 0.64 * alpha
		for _, ghost in ghostParts do
			ghost.Transparency = ghostTrans
		end
	end)
end

function GokuVFX.SpawnKaiokenDash(character: Model, duration: number, stillDashing: () -> boolean)
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end

	local isTeleportMode = character:GetAttribute("Awakened") == true
	local tintToken = GokuVFX.StartKaiokenAssaultTint(character, duration + 0.45)
	AnimeVFX.FlashCharacterRim(character, KAI_RED, duration + 0.35)
	AnimeVFX.AttachLimbTrail(character, "UpperTorso", KAI_CORE, KAI_RED, duration, if isTeleportMode then 3.1 else 2.5)
	AnimeVFX.AttachLimbTrail(character, "RightHand", KAI_CORE, KAI_RED, duration, 0.85)
	AnimeVFX.AttachLimbTrail(character, "LeftHand", KAI_CORE, KAI_RED, duration, 0.85)
	AnimeVFX.SpawnCelBurst(torso.Position, 1.5, 9.6, KAI_CORE, KAI_RED, 0.30, 14)
	AnimeVFX.SpawnShockwaveRing(torso.CFrame, 1.0, 9.5, 0.65, KAI_RED, 0.28)
	AnimeVFX.SpawnFlameTongues(torso.Position, 10, KAI_CORE, KAI_RED, 0.62, 8.8, 1.8)

	local shroudFolder = makeSubFolder("KaiokenProjectileVFX")
	local innerShell = makePart("KaiokenProjectileCore", Vector3.new(3.2, 3.2, 5.4), KAI_CORE, 0.56, Enum.PartType.Ball)
	local outerShell = makePart("KaiokenProjectileAura", Vector3.new(4.6, 4.6, 7.6), KAI_RED, 0.68, Enum.PartType.Ball)
	innerShell.Parent = shroudFolder
	outerShell.Parent = shroudFolder

	local lastStep = os.clock()
	local startClock = lastStep
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local elapsed = now - startClock
		if elapsed >= duration or not stillDashing() or not character.Parent or not torso.Parent then
			conn:Disconnect()
			shroudFolder:Destroy()
			task.delay(0.08, function()
				stopKaiokenAssaultTint(character, tintToken)
			end)
			return
		end

		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local refCF = if root then root.CFrame else torso.CFrame
		local pulse = 1 + math.sin(elapsed * 38) * 0.12
		innerShell.Size = Vector3.new(3.1, 3.1, 5.4) * pulse
		outerShell.Size = Vector3.new(4.5, 4.5, 7.8) * pulse
		innerShell.CFrame = refCF
		outerShell.CFrame = refCF * CFrame.new(0, 0, 0.45)

		if (now - lastStep) >= 0.045 then
			lastStep = now
			if not isTeleportMode then
				AnimeVFX.SpawnAfterimage(character, KAI_RED, 0.22)
				AnimeVFX.SpawnShockwaveRing(refCF * CFrame.Angles(math.rad(90), 0, 0), 1.4, 5.6, 0.35, KAI_RED, 0.18)
			end
			AnimeVFX.SpawnLightningArcs(torso.Position, 2, KAI_CORE, KAI_RED, 3.4, 0.12, 0.16)
			AnimeVFX.SpawnFlameTongues(torso.Position, 3, KAI_CORE, KAI_RED, 0.40, 6.2, 1.1)
		end
	end)
end

function GokuVFX.StopKamehamehaCharge(character: Model)
	local stopFn = activeKameCharges[character]
	if stopFn then
		activeKameCharges[character] = nil
		stopFn()
	end
end

function GokuVFX.SpawnKamehamehaCharge(character: Model, maxHold: number, isStopped: () -> boolean)
	GokuVFX.StopKamehamehaCharge(character)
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

		local cleaned = false
		local function cleanup()
			if cleaned then
				return
			end
			cleaned = true
			if activeKameCharges[character] == cleanup then
				activeKameCharges[character] = nil
			end
			if chargeFolder.Parent then
				chargeFolder:Destroy()
			end
		end
		activeKameCharges[character] = cleanup

		local start = os.clock()
		local lastArc = 0
		while not cleaned and character.Parent and not isStopped() and (os.clock() - start) < maxHold do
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

		cleanup()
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

-- Aura contínua vermelha ardente do Kaioken (15s na skill ou 90s no Despertar)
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
			local blinkAlpha = if (step % 2 == 0) then 0.34 else 0.0
			for part, orig in savedTrans do
				if part.Parent then
					part.Transparency = math.max(orig, blinkAlpha)
				end
			end

			local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
			if torso then
				-- Linhas sutis de velocidade acompanhando o estado de percepção extrema
				for s = 1, 2 do
					local offset = Vector3.new((math.random() - 0.5) * 3.8, (math.random() - 0.5) * 3.6, (math.random() - 0.5) * 3.8)
					local streak = makePart("SpeedLineBlack", Vector3.new(0.08, 0.08, 3.2 + math.random() * 2.0), Color3.fromRGB(22, 24, 30), 0.24, Enum.PartType.Block)
					streak.Material = Enum.Material.SmoothPlastic
					streak.CFrame = CFrame.new(torso.Position + offset) * torso.CFrame.Rotation
					streak.Parent = folder
					Debris:AddItem(streak, 0.11)
				end
			end
			task.wait(0.065)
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

local function spawnDodgeMotionBlur(target: Model, blurDir: Vector3, dur: number, strongBlur: boolean)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	local head = target:FindFirstChild("Head") :: BasePart?
	if not torso then
		return
	end

	local unitDir = if blurDir.Magnitude > 0.05 then blurDir.Unit else torso.CFrame.RightVector
	local folder = makeSubFolder("SuperSpeedBlurVFX")

	-- Rastro leve 3D de motion blur acompanhando a direção da inclinação do tronco/cabeça
	local blurCount = if strongBlur then 4 else 3
	local baseTrans = if strongBlur then 0.62 else 0.72
	local smears: { { Part: Part, Ref: BasePart, LagDist: number, BaseSize: Vector3, BaseTrans: number } } = {}
	for i = 1, blurCount do
		local ref = if i == 2 and head then head else torso
		local sz = Vector3.new(ref.Size.X * 1.04, ref.Size.Y * 0.96, ref.Size.Z * 1.18 + 0.55)
		local col = if i % 2 == 1 then Color3.fromRGB(36, 40, 52) else Color3.fromRGB(195, 212, 235)
		local p = makePart("WeaveMotionBlur", sz, col, baseTrans + i * 0.05, Enum.PartType.Block)
		p.CFrame = CFrame.lookAt(ref.Position - unitDir * (i * 0.45), ref.Position + unitDir * 4.0)
		p.Parent = folder
		table.insert(smears, {
			Part = p,
			Ref = ref,
			LagDist = i * (if strongBlur then 0.62 else 0.44),
			BaseSize = sz,
			BaseTrans = baseTrans + i * 0.05,
		})
	end

	-- Linhas de velocidade finas alinhadas diretamente no vetor de esquiva/inclinação do corpo
	for idx = 1, (if strongBlur then 6 else 4) do
		local off = Vector3.new((math.random() - 0.5) * 1.8, (math.random() - 0.5) * 2.4, (math.random() - 0.5) * 1.6)
		local col = if idx % 3 == 0 then Color3.fromRGB(220, 230, 248) else Color3.fromRGB(18, 20, 26)
		local streak = makePart("WeaveSpeedStreak", Vector3.new(0.08, 0.08, 3.8 + math.random() * 2.4), col, 0.14, Enum.PartType.Block)
		streak.Material = Enum.Material.SmoothPlastic
		local pos = torso.Position + off
		streak.CFrame = CFrame.lookAt(pos, pos + unitDir * 6.0)
		streak.Parent = folder
		Debris:AddItem(streak, 0.18)
	end

	local startClock = os.clock()
	local blurLife = math.max(0.16, dur * 0.78)
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - startClock) / blurLife, 0, 1)
		if alpha >= 1 or not folder.Parent or not target.Parent or not torso.Parent then
			conn:Disconnect()
			folder:Destroy()
			return
		end
		for _, s in smears do
			if s.Ref.Parent then
				local pPos = s.Ref.Position - unitDir * (s.LagDist * (0.45 + alpha * 0.95))
				s.Part.CFrame = CFrame.lookAt(pPos, pPos + unitDir * 4.0)
				s.Part.Size = Vector3.new(s.BaseSize.X * (1 - alpha * 0.25), s.BaseSize.Y * (1 - alpha * 0.25), s.BaseSize.Z + alpha * 0.8)
				s.Part.Transparency = s.BaseTrans + (1 - s.BaseTrans) * alpha
			end
		end
	end)
end

function GokuVFX.SpawnSuperSpeedDodge(target: Model, side: string, dodgeStyle: string?, duration: number?)
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local style = dodgeStyle or "LeanBack"
	local dur = duration or 0.25
	local dirSign = if side == "Left" then -1 else 1
	local rightVec = root.CFrame.RightVector * dirSign
	local fwdVec = root.CFrame.LookVector

	local blurDir: Vector3
	if style == "LeanBack" then
		blurDir = (-fwdVec + rightVec * 0.45).Unit
	elseif style == "FlankSlip" then
		blurDir = (rightVec * 0.78 + fwdVec * 0.62).Unit
	elseif style == "DuckSlide" then
		blurDir = (rightVec * 0.64 + fwdVec * 0.72 + Vector3.new(0, -0.38, 0)).Unit
	elseif style == "FluidExit" then
		blurDir = (rightVec * 0.88 - fwdVec * 0.46).Unit
	else
		blurDir = rightVec.Unit
	end

	-- Afterimages translúcidos na posição anterior (e múltiplas sombras no pivô rápido esquerda/direita)
	AnimeVFX.SpawnAfterimage(target, Color3.fromRGB(32, 36, 48), 0.28)
	if style == "RapidPivot" then
		task.delay(0.06, function()
			if target.Parent then
				AnimeVFX.SpawnAfterimage(target, Color3.fromRGB(165, 200, 238), 0.24)
			end
		end)
		task.delay(0.13, function()
			if target.Parent then
				AnimeVFX.SpawnAfterimage(target, Color3.fromRGB(38, 44, 60), 0.24)
			end
		end)
	elseif style == "FlankSlip" or style == "DuckSlide" or style == "FluidExit" then
		task.delay(0.09, function()
			if target.Parent then
				AnimeVFX.SpawnAfterimage(target, Color3.fromRGB(40, 44, 58), 0.24)
			end
		end)
	end

	spawnDodgeMotionBlur(target, blurDir, dur, style == "DuckSlide" or style == "RapidPivot")

	-- Anel sutil de deslocamento de ar exatamente no plano de passagem do golpe
	local ringPos = if style == "LeanBack" then (root.Position + Vector3.new(0, 1.4, 0)) else root.Position
	AnimeVFX.SpawnShockwaveRing(
		CFrame.lookAt(ringPos, ringPos + blurDir) * CFrame.Angles(math.rad(90), 0, 0),
		0.55,
		3.6,
		0.32,
		Color3.fromRGB(205, 216, 235),
		0.18
	)
end

function GokuVFX.SpawnKaiokenGrabCutscene(
	attacker: Model,
	target: Model,
	originCF: CFrame,
	finisherTime: number,
	totalDuration: number?,
	groundDropY: number?
)
	local dur = totalDuration or 2.68
	local dropY = groundDropY or 0
	local orbitEnd = dur * 0.142
	local powerDownTime = dur * 0.34
	local landTime = dur * 0.493

	local tintToken = GokuVFX.StartKaiokenAssaultTint(attacker, powerDownTime + 0.15)
	AnimeVFX.AttachLimbTrail(attacker, "UpperTorso", KAI_CORE, KAI_RED, orbitEnd + 0.14, 2.2)
	AnimeVFX.AttachLimbTrail(attacker, "RightHand", KAI_CORE, KAI_RED, orbitEnd + 0.14, 0.8)

	task.spawn(function()
		local startClock = os.clock()
		while (os.clock() - startClock) < orbitEnd and attacker.Parent do
			AnimeVFX.SpawnAfterimage(attacker, KAI_RED, 0.22)
			local torso = (attacker:FindFirstChild("UpperTorso") or attacker:FindFirstChild("HumanoidRootPart")) :: BasePart?
			if torso then
				AnimeVFX.SpawnFlameTongues(torso.Position, 3, KAI_CORE, KAI_RED, 0.34, 5.4, 1.0)
			end
			task.wait(0.048)
		end
	end)

	-- Impacto brutal da palma aberta nas costas paralisando o alvo no ar
	task.delay(orbitEnd, function()
		if not attacker.Parent then
			return
		end
		local tgtTorso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
		local impactPos = if tgtTorso
			then tgtTorso.Position
			else (originCF * CFrame.new(0, math.max(0, dropY + 7.2), -4.0)).Position
		AnimeVFX.PlayImpactFrame(Color3.fromRGB(255, 68, 86), 0.055, false)
		AnimeVFX.FlashCharacterRim(target, KAI_RED, 0.44)
		AnimeVFX.SpawnCelBurst(impactPos, 1.9, 10.5, KAI_CORE, KAI_RED, 0.30, 16)
		AnimeVFX.SpawnShockwaveRing(
			CFrame.lookAt(impactPos, impactPos + originCF.LookVector) * CFrame.Angles(math.rad(90), 0, 0),
			0.9,
			8.8,
			0.65,
			KAI_RED,
			0.28
		)
		AnimeVFX.SpawnLightningArcs(impactPos, 5, KAI_CORE, KAI_RED, 4.6, 0.20, 0.24)
	end)

	-- Goku desativa o Kaioken vermelho ao descer com o inimigo incapacitado
	task.delay(powerDownTime, function()
		if not attacker.Parent then
			return
		end
		stopKaiokenAssaultTint(attacker, tintToken)
		local torso = (attacker:FindFirstChild("UpperTorso") or attacker:FindFirstChild("HumanoidRootPart")) :: BasePart?
		if torso then
			AnimeVFX.SpawnShockwaveRing(torso.CFrame, 1.0, 7.6, 0.45, KAI_RED, 0.28)
		end
	end)

	-- Pouso firme com pernas afastadas: poeira e pequenas pedras subindo ao redor
	task.delay(landTime, function()
		if not attacker.Parent then
			return
		end
		local sampleLand = (originCF * CFrame.new(0, dropY - 2.95, -4.0)).Position
		local groundPos = raycastFloor(sampleLand, { attacker, target })
		AnimeVFX.SpawnShockwaveRing(
			CFrame.new(groundPos + Vector3.new(0, 0.14, 0)),
			1.6,
			12.2,
			0.95,
			Color3.fromRGB(220, 205, 190),
			0.34
		)
		AnimeVFX.SpawnDustBurst(groundPos, Color3.fromRGB(168, 142, 118), 11)
		spawnLandingPebbles(groundPos, 15)
	end)

	-- Finalização arremessando o inimigo contra o chão à frente
	task.delay(finisherTime, function()
		local sampleToss = (originCF * CFrame.new(0, dropY - 2.95, -8.4)).Position
		local tossPos = raycastFloor(sampleToss, { attacker, target })
		AnimeVFX.PlayImpactFrame(Color3.fromRGB(255, 195, 130), 0.05, false)
		AnimeVFX.SpawnCelBurst(tossPos + Vector3.new(0, 0.45, 0), 2.0, 11.5, KI_CORE, Color3.fromRGB(255, 165, 95), 0.30, 16)
		AnimeVFX.SpawnShockwaveRing(
			CFrame.new(tossPos + Vector3.new(0, 0.12, 0)),
			1.6,
			13.0,
			1.0,
			Color3.fromRGB(225, 185, 145),
			0.32
		)
		AnimeVFX.SpawnGroundCrater(tossPos, 6.2, 8)
		AnimeVFX.SpawnDustBurst(tossPos, Color3.fromRGB(165, 130, 110), 9)
		spawnLandingPebbles(tossPos, 9)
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
