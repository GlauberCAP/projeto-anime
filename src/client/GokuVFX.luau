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
		AnimeVFX.EmitTemplate("Punch", cf, col, KI_CORE, 1.30)
	else
		AnimeVFX.EmitTemplate("PunchWind", cf * CFrame.Angles(0, 0, math.rad(if comboStep % 2 == 0 then 20 else -20)), col, KI_CORE, 1.0)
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

local KI_ELECTRIC = Color3.fromRGB(32, 132, 255)
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLES_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"

local kameRayParamsCache: RaycastParams? = nil

local function getKameEnvRayParams(character: Model?): RaycastParams
	local rp = kameRayParamsCache
	if not rp then
		rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		rp.RespectCanCollide = true
		kameRayParamsCache = rp
	end
	local exclude: { Instance } = {}
	if character then
		table.insert(exclude, character)
	end
	local vfxFolder = Workspace:FindFirstChild("AnimeVFXFolder")
	if vfxFolder then
		table.insert(exclude, vfxFolder)
	end
	local combatVfx = Workspace:FindFirstChild("CombatVFXFolder")
	if combatVfx then
		table.insert(exclude, combatVfx)
	end
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(exclude, child)
		elseif child.Name == "AnimeVFXPool" or child.Name == "HitboxDebug" then
			table.insert(exclude, child)
		end
	end
	rp.FilterDescendantsInstances = exclude
	return rp
end

local function makeSurfaceBasis(axis: Vector3): (Vector3, Vector3, Vector3)
	local fwd = if axis.Magnitude > 1e-4 then axis.Unit else Vector3.new(0, 0, -1)
	local ref = if math.abs(fwd.Y) < 0.92 then Vector3.new(0, 1, 0) else Vector3.new(0, 0, 1)
	local right = fwd:Cross(ref).Unit
	local up = right:Cross(fwd).Unit
	return fwd, right, up
end

local function makeOrientedAttachment(parent: BasePart, localPos: Vector3, tangentDir: Vector3, normalDir: Vector3): Attachment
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

-- Anel circular fino e liso em Beam (>= 16 segmentos, sem hexágonos)
local function spawnSmoothBeamRing(
	centerCF: CFrame,
	startRadius: number,
	endRadius: number,
	startWidth: number,
	endWidth: number,
	coreCol: Color3,
	edgeCol: Color3,
	startTrans: number,
	duration: number,
	slideStep: Vector3?
)
	local host = makePart("KameSmoothRingHost", Vector3.new(0.2, 0.2, 0.2), edgeCol, 1, nil)
	host.CFrame = centerCF
	host.Parent = makeSubFolder("KameRings")

	local r0 = math.max(0.05, startRadius)
	local aTop = makeOrientedAttachment(host, Vector3.new(0, r0, 0), Vector3.new(1, 0, 0), Vector3.new(0, 0, -1))
	local aBot = makeOrientedAttachment(host, Vector3.new(0, -r0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1))

	local segCount = if AnimeVFX.IsPerformanceMode() then 16 else 22
	local colSeq = ColorSequence.new(coreCol, edgeCol)
	local beams: { Beam } = {}
	for i, pair in { { aTop, aBot }, { aBot, aTop } } do
		local b = Instance.new("Beam")
		b.Name = "SmoothRingHalf_" .. tostring(i)
		b.Attachment0 = pair[1]
		b.Attachment1 = pair[2]
		b.Color = colSeq
		b.Transparency = NumberSequence.new(startTrans)
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Brightness = 3.8
		b.Width0 = startWidth
		b.Width1 = startWidth
		b.CurveSize0 = r0 * 1.32
		b.CurveSize1 = r0 * 1.32
		b.Segments = segCount
		b.FaceCamera = false
		b.ZOffset = 0.20
		b.Parent = host
		table.insert(beams, b)
	end

	local dur = math.max(0.06, duration)
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - t0
		local p = math.clamp(elapsed / dur, 0, 1)
		if p >= 1 or not host.Parent then
			conn:Disconnect()
			if host.Parent and host.Parent:IsA("Folder") then
				host.Parent:Destroy()
			elseif host.Parent then
				host:Destroy()
			end
			return
		end
		local ease = 1 - ((1 - p) ^ 3.2)
		local r = math.max(0.05, startRadius + (endRadius - startRadius) * ease)
		local w = math.max(0.02, startWidth + (endWidth - startWidth) * ease)
		local trans = startTrans + (1 - startTrans) * (p ^ 1.35)
		aTop.Position = Vector3.new(0, r, 0)
		aBot.Position = Vector3.new(0, -r, 0)
		if slideStep then
			host.CFrame = centerCF + slideStep * ease
		end
		for _, b in beams do
			if b.Parent then
				b.CurveSize0 = r * 1.32
				b.CurveSize1 = r * 1.32
				b.Width0 = w
				b.Width1 = w
				b.Transparency = NumberSequence.new(trans)
			end
		end
	end)
end

local function makeParticleHost(parent: Instance, name: string, cf: CFrame): Part
	local p = makePart(name, Vector3.new(0.2, 0.2, 0.2), KI_CYAN, 1, nil)
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function scaleCount(rawCount: number): number
	if AnimeVFX.IsPerformanceMode() then
		return math.max(1, math.round(rawCount * 0.6))
	end
	return rawCount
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
		local perf = AnimeVFX.IsPerformanceMode()
		local chargeFolder = makeSubFolder("KameChargeVFX")

		-- Núcleo em 3 camadas entre as mãos (menor que o tronco, nunca tampando o rosto)
		local core = makePart("KameChargeCore", Vector3.new(0.45, 0.45, 0.45), Color3.fromRGB(255, 255, 255), 0.0, Enum.PartType.Ball)
		local mid = makePart("KameChargeMid", Vector3.new(0.75, 0.75, 0.75), Color3.fromRGB(95, 224, 255), 0.26, Enum.PartType.Ball)
		local outerHalo = makePart("KameChargeOuter", Vector3.new(1.10, 1.10, 1.10), KI_CYAN, 0.62, Enum.PartType.Ball)
		local glow = Instance.new("PointLight")
		glow.Color = KI_CYAN
		glow.Range = 14
		glow.Brightness = 2.6
		glow.Parent = core
		core.Parent = chargeFolder
		mid.Parent = chargeFolder
		outerHalo.Parent = chargeFolder

		-- Highlight azul-ciano sutil no corpo do Goku escalando com frac
		local bodyHl = Instance.new("Highlight")
		bodyHl.Name = "KameChargeHighlight"
		bodyHl.FillColor = KI_CYAN
		bodyHl.OutlineColor = KI_CORE
		bodyHl.FillTransparency = 0.94
		bodyHl.OutlineTransparency = 0.76
		bodyHl.DepthMode = Enum.HighlightDepthMode.Occluded
		bodyHl.Adornee = character
		bodyHl.Parent = chargeFolder

		-- Nós ao redor (6..10 studs) sugando partículas finas de Ki PARA DENTRO das mãos
		local suctionCount = scaleCount(6)
		local suctionNodes: { { Host: Part, Emitter: ParticleEmitter, Azimuth: number, Elev: number, Dist: number } } = {}
		for i = 1, suctionCount do
			local host = makeParticleHost(chargeFolder, "KiSuctionNode_" .. tostring(i), CFrame.identity)
			local em = Instance.new("ParticleEmitter")
			em.Name = "InwardKiPull"
			em.Orientation = Enum.ParticleOrientation.VelocityParallel
			em.Color = ColorSequence.new(Color3.new(1, 1, 1), KI_CYAN)
			em.LightEmission = 1
			em.Brightness = 4.2
			em.ZOffset = 0.25
			em.Squash = NumberSequence.new(2.2)
			em.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.20),
				NumberSequenceKeypoint.new(0.7, 0.14),
				NumberSequenceKeypoint.new(1.0, 0.02),
			})
			em.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.85),
				NumberSequenceKeypoint.new(0.25, 0.08),
				NumberSequenceKeypoint.new(1.0, 0.95),
			})
			em.EmissionDirection = Enum.NormalId.Front
			em.SpreadAngle = Vector2.new(8, 8)
			em.Lifetime = NumberRange.new(0.22, 0.22)
			em.Speed = NumberRange.new(30, 38)
			em.Rate = 6
			em.Enabled = true
			em.Parent = host
			table.insert(suctionNodes, {
				Host = host,
				Emitter = em,
				Azimuth = ((i - 1) / suctionCount) * math.pi * 2,
				Elev = ((i % 3) - 1) * 0.42,
				Dist = 6.2 + (i % 3) * 1.4,
			})
		end

		-- Vento/poeira sutil nos pés quando próximo ao solo
		local footHost = makeParticleHost(chargeFolder, "ChargeGroundWind", CFrame.identity)
		local footDust = Instance.new("ParticleEmitter")
		footDust.Name = "ChargeFootDust"
		footDust.Texture = SMOKE_TEXTURE
		footDust.LightEmission = 0
		footDust.Color = ColorSequence.new(Color3.fromRGB(220, 232, 245), Color3.fromRGB(162, 174, 190))
		footDust.EmissionDirection = Enum.NormalId.Top
		footDust.SpreadAngle = Vector2.new(78, 78)
		footDust.Speed = NumberRange.new(5, 11)
		footDust.Drag = 4.5
		footDust.RotSpeed = NumberRange.new(-140, 140)
		footDust.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1.0),
			NumberSequenceKeypoint.new(1.0, 2.8),
		})
		footDust.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.62),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		footDust.Lifetime = NumberRange.new(0.35, 0.52)
		footDust.Rate = 10
		footDust.Enabled = false
		footDust.Parent = footHost

		type FloatPebble = { Part: Part, Origin: Vector3, MaxLift: number, Phase: number, Speed: number }
		local pebbles: { FloatPebble } = {}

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
		local lastArc = 0.0
		local lastRing = 0.0
		local lastPebbleSpawn = 0.0
		local maxPebbles = if perf then 4 else 8
		local rp = getKameEnvRayParams(character)

		while not cleaned and character.Parent and not isStopped() and (os.clock() - start) < maxHold do
			local now = os.clock()
			local elapsed = now - start
			local frac = math.clamp(elapsed / 3.0, 0, 1)

			local rHand = character:FindFirstChild("RightHand") :: BasePart?
			local lHand = character:FindFirstChild("LeftHand") :: BasePart?
			local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
			local root = (character:FindFirstChild("HumanoidRootPart") or torso) :: BasePart?
			local orbPos = if rHand and lHand
				then (rHand.Position + lHand.Position) * 0.5
				elseif torso then (torso.CFrame * CFrame.new(0.85, -0.35, -0.45)).Position
				else Vector3.zero

			-- Tamanho máximo do halo externo limitado (~2.3 studs) para jamais cobrir rosto ou tronco
			local pulseA = math.sin(now * 28) * 0.06
			local pulseB = math.sin(now * 37 + 1.3) * 0.08
			local coreDiam = (0.48 + frac * 0.62) + pulseA
			local midDiam = (0.82 + frac * 0.96) + pulseB
			local outerDiam = (1.18 + frac * 1.16) - pulseA * 0.8

			core.Position = orbPos
			mid.Position = orbPos
			outerHalo.Position = orbPos
			core.Size = Vector3.new(coreDiam, coreDiam, coreDiam)
			mid.Size = Vector3.new(midDiam, midDiam, midDiam)
			outerHalo.Size = Vector3.new(outerDiam, outerDiam, outerDiam)
			mid.Transparency = 0.28 - frac * 0.10
			outerHalo.Transparency = 0.66 - frac * 0.14
			glow.Range = 12 + frac * 16
			glow.Brightness = 2.4 + frac * 2.6

			-- Highlight crescendo suavemente com frac
			bodyHl.FillTransparency = 0.94 - frac * 0.28
			bodyHl.OutlineTransparency = 0.74 - frac * 0.56

			-- Posiciona nós de sucção orbitando entre 6 e 10 studs apontando exatamente para orbPos
			for _, node in suctionNodes do
				local a = node.Azimuth + elapsed * (2.6 + frac * 2.2)
				local curDist = node.Dist + math.sin(elapsed * 4 + node.Azimuth) * 0.9 + frac * 1.2
				local offset = Vector3.new(math.cos(a) * math.cos(node.Elev), math.sin(node.Elev), math.sin(a) * math.cos(node.Elev)) * curDist
				local srcPos = orbPos + offset
				node.Host.CFrame = CFrame.lookAt(srcPos, orbPos)
				local travelSpeed = curDist / 0.22
				node.Emitter.Speed = NumberRange.new(travelSpeed * 0.9, travelSpeed * 1.1)
				node.Emitter.Rate = (if perf then 4 else 7) + frac * (if perf then 9 else 16)
			end

			-- Reação no solo: poeira sutil ao redor dos pés + pedrinhas levitando 1..2 studs quando frac > 0.45
			if root then
				local gHit = Workspace:Raycast(root.Position, Vector3.new(0, -5.2, 0), rp)
				if gHit and gHit.Instance and gHit.Instance.CanCollide then
					footHost.CFrame = CFrame.new(gHit.Position + Vector3.new(0, 0.20, 0))
					footDust.Color = ColorSequence.new(gHit.Instance.Color:Lerp(Color3.fromRGB(228, 236, 246), 0.52), gHit.Instance.Color)
					footDust.Rate = (if perf then 5 else 9) + frac * (if perf then 8 else 14)
					footDust.Enabled = true

					if frac > 0.45 and #pebbles < maxPebbles and (now - lastPebbleSpawn) >= 0.14 then
						lastPebbleSpawn = now
						local pAng = math.random() * math.pi * 2
						local pRad = 2.0 + math.random() * 4.2
						local spawnP = gHit.Position + Vector3.new(math.cos(pAng) * pRad, 0.15, math.sin(pAng) * pRad)
						local pSz = 0.22 + math.random() * 0.24
						local peb = makePart("KameFloatPebble", Vector3.new(pSz, pSz * 0.78, pSz * 0.9), gHit.Instance.Color, 0.05, nil)
						peb.Material = gHit.Instance.Material
						peb.CFrame = CFrame.new(spawnP) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
						peb.Parent = chargeFolder
						table.insert(pebbles, {
							Part = peb,
							Origin = spawnP,
							MaxLift = 1.0 + math.random() * 1.0,
							Phase = now,
							Speed = 0.7 + math.random() * 0.6,
						})
					end
				else
					footDust.Enabled = false
				end
			end

			for idx = #pebbles, 1, -1 do
				local peb = pebbles[idx]
				if not peb.Part.Parent then
					table.remove(pebbles, idx)
				else
					local age = now - peb.Phase
					if age > 1.35 then
						peb.Part:Destroy()
						table.remove(pebbles, idx)
					else
						local liftFrac = math.clamp(age / 1.0, 0, 1)
						local yOff = peb.MaxLift * (1 - (1 - liftFrac) ^ 2) + math.sin(now * 6 + peb.Phase) * 0.08
						peb.Part.CFrame = CFrame.new(peb.Origin + Vector3.new(0, yOff, 0))
							* CFrame.Angles(age * peb.Speed * 2.2, age * peb.Speed * 3.1, 0)
						if age > 1.05 then
							peb.Part.Transparency = 0.05 + ((age - 1.05) / 0.30) * 0.95
						end
					end
				end
			end

			if (now - lastArc) >= 0.085 then
				lastArc = now
				AnimeVFX.SpawnLightningArcs(orbPos, scaleCount(3), Color3.new(1, 1, 1), KI_CYAN, 1.4 + frac * 2.4, 0.09, 0.12)
			end
			if frac > 0.25 and (now - lastRing) >= 0.14 then
				lastRing = now
				local lookCF = CFrame.lookAt(orbPos, orbPos + (if root then root.CFrame.LookVector else Vector3.new(0, 0, -1)))
				spawnSmoothBeamRing(lookCF, outerDiam * 1.5 + 1.2, 0.18, 0.24, 0.03, Color3.new(1, 1, 1), KI_CYAN, 0.22, 0.19, nil)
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
		AnimeVFX.SpawnCelBurst(rightHand.Position, 0.6, 2.2 * scale, KI_CORE, KI_CYAN, chargeTime, scaleCount(6))
		AnimeVFX.SpawnLightningArcs(rightHand.Position, scaleCount(4), KI_CORE, KI_CYAN, 2.2, 0.08, chargeTime)
	end

	local function spawnBeamBody()
		if not character.Parent then
			return
		end
		local perf = AnimeVFX.IsPerformanceMode()
		local beamFolder = makeSubFolder("KameBeamVFX")
		local dir, rightAxis, upAxis = makeSurfaceBasis(aimDir)

		local rHand = character:FindFirstChild("RightHand") :: BasePart?
		local lHand = character:FindFirstChild("LeftHand") :: BasePart?
		local charRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local defaultPalmPos = if charRoot
			then (charRoot.Position + dir * 2.0 + Vector3.new(0, 0.25, 0))
			else (originPos - dir * 0.4)
		local palmPos = if rHand and lHand and ((rHand.Position + lHand.Position) * 0.5 - defaultPalmPos).Magnitude < 2.0
			then (rHand.Position + lHand.Position) * 0.5
			else defaultPalmPos

		-- Desloca o início visual do feixe para 2.4 studs à frente das mãos/peito, jamais engolindo o Goku
		local beamStart = defaultPalmPos + dir * 2.4

		local maxEndpoint = if wallStopPos then wallStopPos else (originPos + dir * math.max(4.0, range))
		local forwardSpan = (maxEndpoint - beamStart):Dot(dir)
		if forwardSpan < 1.5 and wallStopPos then
			-- Parede extremamente colada no personagem: recua beamStart ligeiramente sem encostar no tronco
			beamStart = wallStopPos - dir * 1.5
			forwardSpan = 1.5
		end
		local totalLen = math.max(2.0, forwardSpan)

		local outerDiam = exactDiam or (3.9 + 6.4 * scale)
		local midDiam = outerDiam * 0.72
		local innerDiam = outerDiam * 0.40
		-- Muzzle reduzido (~45% menor que o antigo 0.95 / 1.45) + funil entre palmas e início do cilindro
		local muzDiam = math.max(1.4, outerDiam * 0.52)
		local palmOrbDiam = math.clamp(1.0 + 0.45 * scale, 1.0, 2.15)

		local innerCyl = makePart("KameCore", Vector3.new(2.0, innerDiam, innerDiam), Color3.fromRGB(255, 255, 255), 0.0, Enum.PartType.Cylinder)
		local midCyl = makePart("KameMid", Vector3.new(2.0, midDiam, midDiam), Color3.fromRGB(145, 232, 255), 0.22, Enum.PartType.Cylinder)
		local outerCyl = makePart("KameOuter", Vector3.new(2.0, outerDiam, outerDiam), KI_ELECTRIC, 0.52, Enum.PartType.Cylinder)
		local kameHeadOuter = makePart("KameHead", Vector3.new(outerDiam, outerDiam, outerDiam), KI_CYAN, 0.44, Enum.PartType.Ball)
		local kameHeadCore = makePart("KameHeadCore", Vector3.new(midDiam * 0.85, midDiam * 0.85, midDiam * 0.85), Color3.new(1, 1, 1), 0.04, Enum.PartType.Ball)

		local palmOrb = makePart("KamePalmOrb", Vector3.new(palmOrbDiam, palmOrbDiam, palmOrbDiam), Color3.new(1, 1, 1), 0.04, Enum.PartType.Ball)
		local muzzle = makePart("KameMuzzle", Vector3.new(muzDiam, muzDiam, muzDiam), KI_CORE, 0.18, Enum.PartType.Ball)
		local muzzleGlow = makePart("KameMuzzleOuter", Vector3.new(muzDiam * 1.32, muzDiam * 1.32, muzDiam * 1.32), KI_CYAN, 0.54, Enum.PartType.Ball)

		local beamLight = Instance.new("PointLight")
		beamLight.Color = KI_CYAN
		beamLight.Range = 28 + 14 * scale
		beamLight.Brightness = 4.2
		beamLight.Parent = muzzle

		innerCyl.Parent = beamFolder
		midCyl.Parent = beamFolder
		outerCyl.Parent = beamFolder
		kameHeadOuter.Parent = beamFolder
		kameHeadCore.Parent = beamFolder
		palmOrb.Parent = beamFolder
		muzzle.Parent = beamFolder
		muzzleGlow.Parent = beamFolder

		-- Funil/cone conectando a esfera pequena entre as palmas até o bocal afilado do feixe em 2 planos cruzados
		local funnelHost = makeParticleHost(beamFolder, "KameFunnelHost", CFrame.identity)
		local funnelA0 = makeOrientedAttachment(funnelHost, palmPos, dir, upAxis)
		local funnelA1 = makeOrientedAttachment(funnelHost, beamStart, dir, upAxis)
		local funnelB0 = makeOrientedAttachment(funnelHost, palmPos, dir, rightAxis)
		local funnelB1 = makeOrientedAttachment(funnelHost, beamStart, dir, rightAxis)
		local funnelBeams: { Beam } = {}
		for idx, pair in { { funnelA0, funnelA1 }, { funnelB0, funnelB1 } } do
			local fBright = Instance.new("Beam")
			fBright.Name = "KameFunnelBright_" .. tostring(idx)
			fBright.Attachment0 = pair[1]
			fBright.Attachment1 = pair[2]
			fBright.Color = ColorSequence.new(Color3.new(1, 1, 1), KI_CYAN)
			fBright.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.08),
				NumberSequenceKeypoint.new(1.0, 0.28),
			})
			fBright.LightEmission = 1
			fBright.LightInfluence = 0
			fBright.Brightness = 4.2
			fBright.Width0 = palmOrbDiam * 0.72
			fBright.Width1 = outerDiam * 0.88
			fBright.Segments = 4
			fBright.FaceCamera = false
			fBright.Parent = funnelHost
			table.insert(funnelBeams, fBright)
		end

		-- Clarão rápido de compressão + expansão nas mãos em 0.06s
		local handFlash = makeParticleHost(beamFolder, "KameHandFlash", CFrame.new(palmPos))
		local flashEm = Instance.new("ParticleEmitter")
		flashEm.Name = "PalmLaunchFlash"
		flashEm.Color = ColorSequence.new(Color3.new(1, 1, 1), KI_CYAN)
		flashEm.LightEmission = 1
		flashEm.Brightness = 5
		flashEm.ZOffset = 0.25
		flashEm.Lifetime = NumberRange.new(0.06, 0.06)
		flashEm.Speed = NumberRange.new(0, 0)
		flashEm.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, palmOrbDiam * 0.7),
			NumberSequenceKeypoint.new(0.45, palmOrbDiam * 0.42),
			NumberSequenceKeypoint.new(1.0, outerDiam * 0.62),
		})
		flashEm.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.02),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		flashEm.Enabled = false
		flashEm.Parent = handFlash
		flashEm:Emit(1)

		-- Anel liso frontal abrindo do funil + anel de contrapressão atrás das costas do Goku
		local forwardLook = CFrame.lookAt(beamStart, beamStart + dir)
		spawnSmoothBeamRing(forwardLook, palmOrbDiam * 0.65, outerDiam * 0.62, 0.36, 0.05, Color3.new(1, 1, 1), KI_CYAN, 0.16, 0.20, dir * 1.4)
		if charRoot then
			local backPos = charRoot.Position - dir * 1.35
			local backCF = CFrame.lookAt(backPos, backPos - dir)
			local isAir = (charRoot.Position.Y > 4.2) or (Workspace:Raycast(charRoot.Position, Vector3.new(0, -4.6, 0), getKameEnvRayParams(character)) == nil)
			spawnSmoothBeamRing(
				backCF,
				1.2,
				if isAir then (6.6 + 2.2 * scale) else (5.2 + 1.8 * scale),
				if isAir then 0.45 else 0.34,
				0.04,
				Color3.new(1, 1, 1),
				KI_CYAN,
				0.20,
				0.24,
				-dir * 2.2
			)
		end

		-- 2 Hélices / Espirais de Ki em movimento (Segmentos finos de Beam suave)
		local helixNodeCount = if perf then 12 else 18
		local helixHost = makeParticleHost(beamFolder, "KameHelixHost", CFrame.identity)
		local helixAttsA: { Attachment } = table.create(helixNodeCount)
		local helixAttsB: { Attachment } = table.create(helixNodeCount)
		local helixBeamsA: { Beam } = table.create(helixNodeCount - 1)
		local helixBeamsB: { Beam } = table.create(helixNodeCount - 1)
		for i = 1, helixNodeCount do
			local aA = Instance.new("Attachment")
			aA.Parent = helixHost
			helixAttsA[i] = aA
			local aB = Instance.new("Attachment")
			aB.Parent = helixHost
			helixAttsB[i] = aB
		end
		for i = 1, helixNodeCount - 1 do
			local edgeFade0 = if i == 1 then 0.45 else 0.14
			local edgeFade1 = if i == helixNodeCount - 1 then 0.65 else 0.14
			local tSeq = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, edgeFade0),
				NumberSequenceKeypoint.new(1.0, edgeFade1),
			})
			local bA = Instance.new("Beam")
			bA.Attachment0 = helixAttsA[i]
			bA.Attachment1 = helixAttsA[i + 1]
			bA.Color = ColorSequence.new(Color3.new(1, 1, 1), KI_CYAN)
			bA.Transparency = tSeq
			bA.LightEmission = 1
			bA.LightInfluence = 0
			bA.Brightness = 4
			bA.Segments = 3
			bA.FaceCamera = true
			bA.Width0 = 0.38 * math.max(0.75, scale * 0.7)
			bA.Width1 = 0.38 * math.max(0.75, scale * 0.7)
			bA.Parent = helixHost
			helixBeamsA[i] = bA

			local bB = Instance.new("Beam")
			bB.Attachment0 = helixAttsB[i]
			bB.Attachment1 = helixAttsB[i + 1]
			bB.Color = ColorSequence.new(KI_CYAN, KI_ELECTRIC)
			bB.Transparency = tSeq
			bB.LightEmission = 1
			bB.LightInfluence = 0
			bB.Brightness = 3.6
			bB.Segments = 3
			bB.FaceCamera = true
			bB.Width0 = 0.44 * math.max(0.75, scale * 0.7)
			bB.Width1 = 0.44 * math.max(0.75, scale * 0.7)
			bB.Parent = helixHost
			helixBeamsB[i] = bB
		end

		-- Emissor de riscos finos de velocidade ao longo do feixe (VelocityParallel + Squash)
		local streamHost = makeParticleHost(beamFolder, "BeamVelocityStreaksHost", CFrame.lookAt(beamStart, beamStart + dir))
		local beamStreaks = Instance.new("ParticleEmitter")
		beamStreaks.Name = "BeamVelocityStreaks"
		beamStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
		beamStreaks.Color = ColorSequence.new(Color3.new(1, 1, 1), KI_CYAN)
		beamStreaks.LightEmission = 1
		beamStreaks.Brightness = 4.2
		beamStreaks.ZOffset = 0.25
		beamStreaks.Squash = NumberSequence.new(2.6)
		beamStreaks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, math.clamp(outerDiam * 0.055, 0.22, 0.55)),
			NumberSequenceKeypoint.new(1.0, 0.04),
		})
		beamStreaks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.12),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		beamStreaks.EmissionDirection = Enum.NormalId.Front
		beamStreaks.SpreadAngle = Vector2.new(12, 12)
		beamStreaks.Speed = NumberRange.new(36, 56)
		beamStreaks.Lifetime = NumberRange.new(math.clamp(totalLen / 46, 0.24, 0.65), math.clamp(totalLen / 38, 0.30, 0.80))
		beamStreaks.Rate = if perf then 22 else 38
		beamStreaks.Enabled = true
		beamStreaks.Parent = streamHost

		-- Reação no solo: poeira contínua + riscos de vento para trás dos pés do Goku
		local groundDustHost = makeParticleHost(beamFolder, "BeamGroundDust", CFrame.identity)
		local groundDust = Instance.new("ParticleEmitter")
		groundDust.Name = "KameGroundDust"
		groundDust.Texture = SMOKE_TEXTURE
		groundDust.LightEmission = 0
		groundDust.Color = ColorSequence.new(Color3.fromRGB(220, 232, 245), Color3.fromRGB(165, 174, 188))
		groundDust.EmissionDirection = Enum.NormalId.Top
		groundDust.SpreadAngle = Vector2.new(68, 68)
		groundDust.Speed = NumberRange.new(10, 18)
		groundDust.Drag = 4.8
		groundDust.RotSpeed = NumberRange.new(-150, 150)
		groundDust.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1.3),
			NumberSequenceKeypoint.new(1.0, 3.6),
		})
		groundDust.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.45),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		groundDust.Lifetime = NumberRange.new(0.38, 0.58)
		groundDust.Rate = if perf then 10 else 18
		groundDust.Enabled = false
		groundDust.Parent = groundDustHost

		local backWindHost = makeParticleHost(beamFolder, "BeamBackWind", CFrame.lookAt(palmPos, palmPos - dir))
		local backWindStreaks = Instance.new("ParticleEmitter")
		backWindStreaks.Name = "FootBackWindStreaks"
		backWindStreaks.Orientation = Enum.ParticleOrientation.VelocityParallel
		backWindStreaks.Color = ColorSequence.new(KI_CORE, KI_CYAN)
		backWindStreaks.LightEmission = 1
		backWindStreaks.Brightness = 3.2
		backWindStreaks.Squash = NumberSequence.new(2.2)
		backWindStreaks.Speed = NumberRange.new(22, 34)
		backWindStreaks.Drag = 6
		backWindStreaks.EmissionDirection = Enum.NormalId.Front
		backWindStreaks.SpreadAngle = Vector2.new(26, 16)
		backWindStreaks.Lifetime = NumberRange.new(0.18, 0.28)
		backWindStreaks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.16),
			NumberSequenceKeypoint.new(1.0, 0.02),
		})
		backWindStreaks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.25),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		backWindStreaks.Rate = if perf then 12 else 22
		backWindStreaks.Enabled = false
		backWindStreaks.Parent = backWindHost

		-- Impacto dramático na parede/pilar quando wallStopPos existir
		local wallDomeCore: Part? = nil
		local wallDomeShell: Part? = nil
		local wallLight: PointLight? = nil
		local wallSparksEmitter: ParticleEmitter? = nil
		local wallDustEmitter: ParticleEmitter? = nil
		local wallImpactHost: Part? = nil
		local wallFinalBurstDone = false
		local wNorm = if wallStopNormal and wallStopNormal.Magnitude > 0.05 then wallStopNormal.Unit else -dir
		local _, wTangU, _wTangV = makeSurfaceBasis(wNorm)

		if wallStopPos then
			local domeCF = CFrame.lookAt(wallStopPos + wNorm * 0.08, wallStopPos + wNorm * 1.08, wTangU)
			wallDomeCore = makePart("KameWallDomeCore", Vector3.new(outerDiam * 0.65, outerDiam * 0.65, outerDiam * 0.28), Color3.new(1, 1, 1), 0.06, Enum.PartType.Ball)
			wallDomeShell = makePart("KameWallDomeShell", Vector3.new(outerDiam * 1.12, outerDiam * 1.12, outerDiam * 0.44), KI_CYAN, 0.42, Enum.PartType.Ball)
			wallDomeCore.CFrame = domeCF
			wallDomeShell.CFrame = domeCF
			wallDomeCore.Parent = beamFolder
			wallDomeShell.Parent = beamFolder

			local wLight = Instance.new("PointLight")
			wLight.Color = KI_CYAN
			wLight.Range = 24 + 14 * scale
			wLight.Brightness = 4.8
			wLight.Parent = wallDomeCore
			wallLight = wLight

			wallImpactHost = makeParticleHost(beamFolder, "KameWallSplashHost", CFrame.lookAt(wallStopPos + wNorm * 0.20, wallStopPos + wNorm * 0.20 + wTangU, wNorm))

			-- Faíscas espirrando paralelamente à superfície da parede em 360°
			local wSparks = Instance.new("ParticleEmitter")
			wSparks.Name = "WallParallelSparks"
			wSparks.Orientation = Enum.ParticleOrientation.VelocityParallel
			wSparks.Color = ColorSequence.new(Color3.new(1, 1, 1), KI_CYAN)
			wSparks.LightEmission = 1
			wSparks.Brightness = 4.4
			wSparks.ZOffset = 0.25
			wSparks.Squash = NumberSequence.new(2.2)
			wSparks.Drag = 5.5
			wSparks.EmissionDirection = Enum.NormalId.Top
			wSparks.SpreadAngle = Vector2.new(88, 88)
			wSparks.Speed = NumberRange.new(22 * scale, 42 * scale)
			wSparks.Lifetime = NumberRange.new(0.20, 0.34)
			wSparks.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.28 * scale),
				NumberSequenceKeypoint.new(1.0, 0.04),
			})
			wSparks.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.05),
				NumberSequenceKeypoint.new(1.0, 1.0),
			})
			wSparks.Rate = if perf then 28 else 48
			wSparks.Enabled = false
			wSparks.Parent = wallImpactHost
			wallSparksEmitter = wSparks

			local wDust = Instance.new("ParticleEmitter")
			wDust.Name = "WallImpactDust"
			wDust.Texture = SMOKE_TEXTURE
			wDust.LightEmission = 0
			wDust.Color = ColorSequence.new(Color3.fromRGB(220, 234, 248), Color3.fromRGB(152, 162, 178))
			wDust.EmissionDirection = Enum.NormalId.Top
			wDust.SpreadAngle = Vector2.new(78, 78)
			wDust.Speed = NumberRange.new(12 * scale, 24 * scale)
			wDust.Drag = 4.5
			wDust.RotSpeed = NumberRange.new(-150, 150)
			wDust.Lifetime = NumberRange.new(0.40, 0.65)
			wDust.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 1.4 * scale),
				NumberSequenceKeypoint.new(1.0, 4.4 * scale),
			})
			wDust.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.32),
				NumberSequenceKeypoint.new(1.0, 1.0),
			})
			wDust.Rate = if perf then 14 else 24
			wDust.Enabled = false
			wDust.Parent = wallImpactHost
			wallDustEmitter = wDust
		end

		-- Emissor para dissipação vaporosa nas mãos nos últimos 20%
		local endVaporHost = makeParticleHost(beamFolder, "PalmVaporHost", CFrame.new(palmPos))
		local palmVapor = Instance.new("ParticleEmitter")
		palmVapor.Name = "PalmDissipationSmoke"
		palmVapor.Texture = SMOKE_TEXTURE
		palmVapor.LightEmission = 0
		palmVapor.Color = ColorSequence.new(KI_CORE, KI_CYAN)
		palmVapor.EmissionDirection = Enum.NormalId.Top
		palmVapor.SpreadAngle = Vector2.new(35, 35)
		palmVapor.Speed = NumberRange.new(4, 9)
		palmVapor.Drag = 4
		palmVapor.Lifetime = NumberRange.new(0.35, 0.55)
		palmVapor.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.85),
			NumberSequenceKeypoint.new(1.0, 2.2),
		})
		palmVapor.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.42),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		palmVapor.Enabled = false
		palmVapor.Parent = endVaporHost

		local endSparks = Instance.new("ParticleEmitter")
		endSparks.Name = "PalmDissipationSparks"
		endSparks.Texture = SPARKLES_TEXTURE
		endSparks.Color = ColorSequence.new(Color3.new(1, 1, 1), KI_CYAN)
		endSparks.LightEmission = 1
		endSparks.Brightness = 4
		endSparks.Speed = NumberRange.new(6, 14)
		endSparks.Drag = 5
		endSparks.SpreadAngle = Vector2.new(65, 65)
		endSparks.Lifetime = NumberRange.new(0.22, 0.38)
		endSparks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.45),
			NumberSequenceKeypoint.new(1.0, 0.05),
		})
		endSparks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.15),
			NumberSequenceKeypoint.new(1.0, 1.0),
		})
		endSparks.Enabled = false
		endSparks.Parent = endVaporHost

		local startClock = os.clock()
		local lastBeamRing = 0.0
		local lastWallRing = 0.0
		local lastArcTime = 0.0
		local vaporFired = false
		local wallInitialBurstDone = false
		local rp = getKameEnvRayParams(character)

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

			-- Extensão rápida nos primeiros 0.12s (Quint Out) de 2.0 studs até totalLen
			local extendFrac = math.clamp(elapsed / 0.12, 0, 1)
			local extendEase = 1 - ((1 - extendFrac) ^ 5)
			local curLen = 2.0 + (totalLen - 2.0) * extendEase
			local curEndPos = beamStart + dir * curLen
			local curCenter = beamStart + dir * (curLen * 0.5)
			local beamCF = CFrame.lookAt(curCenter, curCenter + dir) * CFrame.Angles(0, math.rad(90), 0)

			-- Frequências distintas de pulsação nas 3 camadas + dissipação fluida nos últimos 20%
			local fadeFrac = if p > 0.80 then (p - 0.80) / 0.20 else 0
			local coreShrink = if fadeFrac > 0 then math.max(0, 1 - fadeFrac * 1.35) else 1
			local outerShrink = if fadeFrac > 0 then (1 - fadeFrac * 0.45) else 1

			local pulseIn = 1 + math.sin(elapsed * 44) * 0.08
			local pulseMid = 1 + math.sin(elapsed * 53 + 1.1) * 0.10
			local pulseOut = 1 + math.sin(elapsed * 37 + 2.3) * 0.12

			local rIn = innerDiam * pulseIn * coreShrink
			local rMid = midDiam * pulseMid * (1 - fadeFrac * 0.75)
			local rOut = outerDiam * pulseOut * outerShrink

			innerCyl.CFrame = beamCF
			midCyl.CFrame = beamCF
			outerCyl.CFrame = beamCF
			innerCyl.Size = Vector3.new(curLen, math.max(0.06, rIn), math.max(0.06, rIn))
			midCyl.Size = Vector3.new(curLen, math.max(0.10, rMid), math.max(0.10, rMid))
			outerCyl.Size = Vector3.new(curLen, math.max(0.18, rOut), math.max(0.18, rOut))

			innerCyl.Transparency = fadeFrac ^ 0.7
			midCyl.Transparency = 0.22 + 0.78 * (fadeFrac ^ 0.85)
			outerCyl.Transparency = 0.52 + 0.48 * (fadeFrac ^ 1.1)

			-- Cabeça hemisférica/esfera brilhante na ponta dianteira viajando junto até o alvo
			kameHeadOuter.CFrame = CFrame.new(curEndPos)
			kameHeadCore.CFrame = CFrame.new(curEndPos)
			kameHeadOuter.Size = Vector3.new(rOut, rOut, rOut) * (1.06 - 0.06 * extendEase)
			kameHeadCore.Size = Vector3.new(rMid * 0.85, rMid * 0.85, rMid * 0.85)
			kameHeadOuter.Transparency = 0.44 + 0.56 * fadeFrac
			kameHeadCore.Transparency = 0.04 + 0.96 * (fadeFrac ^ 0.75)

			-- Muzzle pequeno reduzido + esfera entre as palmas + funil acompanhando as mãos
			local curPalmPos = if rHand and lHand and rHand.Parent and lHand.Parent and elapsed < 0.85
				then (((rHand.Position + lHand.Position) * 0.5):Lerp(defaultPalmPos, if elapsed < 0.08 then (1 - elapsed / 0.08) * 0.35 else 0.15))
				else defaultPalmPos
			if elapsed < 0.08 and handFlash.Parent then
				handFlash.CFrame = CFrame.new(curPalmPos)
			end
			palmOrb.CFrame = CFrame.new(curPalmPos)
			palmOrb.Size = Vector3.new(palmOrbDiam, palmOrbDiam, palmOrbDiam) * pulseIn * (1 - fadeFrac * 0.85)
			palmOrb.Transparency = 0.04 + 0.96 * fadeFrac
			funnelA0.WorldPosition = curPalmPos
			funnelB0.WorldPosition = curPalmPos
			muzzle.CFrame = CFrame.new(beamStart)
			muzzleGlow.CFrame = CFrame.new(beamStart)
			muzzle.Size = Vector3.new(muzDiam, muzDiam, muzDiam) * pulseMid * (1 - fadeFrac * 0.65)
			muzzleGlow.Size = Vector3.new(muzDiam * 1.32, muzDiam * 1.32, muzDiam * 1.32) * pulseOut * outerShrink
			muzzle.Transparency = 0.18 + 0.82 * fadeFrac
			muzzleGlow.Transparency = 0.54 + 0.46 * fadeFrac
			beamLight.Brightness = 4.2 * (1 - fadeFrac)

			for _, fb in funnelBeams do
				fb.Width0 = math.max(0.05, palmOrbDiam * 0.72 * (1 - fadeFrac * 0.8))
				fb.Width1 = math.max(0.08, outerDiam * 0.88 * outerShrink)
				local fAlpha = fadeFrac ^ 0.9
				fb.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.08 + 0.92 * fAlpha),
					NumberSequenceKeypoint.new(1.0, 0.28 + 0.72 * fAlpha),
				})
			end

			-- Atualiza 2 hélices de Ki girando e avançando em alta velocidade pela casca do feixe
			local helixRadius = rOut * 0.58
			for i = 1, helixNodeCount do
				local u = (i - 1) / (helixNodeCount - 1)
				local distAlong = u * curLen
				local angle = u * (totalLen * 0.28) - elapsed * 24
				local radial = rightAxis * math.cos(angle) + upAxis * math.sin(angle)
				local basePos = beamStart + dir * distAlong
				helixAttsA[i].WorldPosition = basePos + radial * helixRadius
				helixAttsB[i].WorldPosition = basePos - radial * helixRadius
			end
			if fadeFrac > 0 then
				local hTrans = NumberSequence.new(0.14 + 0.86 * fadeFrac)
				for i = 1, helixNodeCount - 1 do
					helixBeamsA[i].Transparency = hTrans
					helixBeamsB[i].Transparency = hTrans
				end
			end

			if fadeFrac > 0.25 then
				beamStreaks.Enabled = false
			end

			-- Reação contínua no solo perto dos pés e da trajetória inicial do raio
			if charRoot then
				local gHit = Workspace:Raycast(charRoot.Position, Vector3.new(0, -5.2, 0), rp)
				if not gHit then
					gHit = Workspace:Raycast(beamStart + dir * math.min(6, curLen * 0.4), Vector3.new(0, -6.5, 0), rp)
				end
				if gHit and gHit.Instance and gHit.Instance.CanCollide and p < 0.85 then
					groundDustHost.CFrame = CFrame.new(gHit.Position + Vector3.new(0, 0.22, 0))
					groundDust.Color = ColorSequence.new(gHit.Instance.Color:Lerp(Color3.fromRGB(225, 236, 248), 0.45), gHit.Instance.Color)
					groundDust.Enabled = true
					backWindHost.CFrame = CFrame.lookAt(gHit.Position + Vector3.new(0, 0.75, 0), gHit.Position + Vector3.new(0, 0.75, 0) - dir)
					backWindStreaks.Enabled = true
				else
					groundDust.Enabled = false
					backWindStreaks.Enabled = false
				end
			end

			-- Anéis de pressão lisos e proporcionais (1.25x o diâmetro do feixe) deslizando rápido ao longo do feixe
			if (elapsed - lastBeamRing) >= 0.11 and p < 0.80 then
				lastBeamRing = elapsed
				local slideR = outerDiam * 0.625 -- 1.25x o raio/diâmetro do feixe
				local spawnAt = beamStart + dir * math.min(2.5, curLen * 0.15)
				local slideSpan = dir * math.min(18, math.max(4, curLen * 0.75))
				spawnSmoothBeamRing(
					CFrame.lookAt(spawnAt, spawnAt + dir),
					slideR * 0.82,
					slideR * 1.12,
					math.clamp(outerDiam * 0.06, 0.24, 0.56),
					0.04,
					Color3.new(1, 1, 1),
					KI_CYAN,
					0.25,
					0.24,
					slideSpan
				)
			end

			if (elapsed - lastArcTime) >= 0.12 and p < 0.80 then
				lastArcTime = elapsed
				AnimeVFX.SpawnLightningArcs(
					beamStart + dir * (math.random() * math.max(1, curLen * 0.85)),
					scaleCount(2),
					KI_CORE,
					KI_CYAN,
					rOut * 0.68,
					0.12,
					0.14
				)
			end

			-- Impacto contínuo e dramático na parede/pilar quando a ponta atingir wallStopPos
			if wallStopPos and extendFrac >= 0.88 then
				if wallDomeCore and wallDomeShell and wallLight and wallImpactHost then
					local domePulse = 1 + math.sin(elapsed * 48) * 0.14
					local wFade = 1 - fadeFrac
					wallDomeCore.Size = Vector3.new(outerDiam * 0.65, outerDiam * 0.65, outerDiam * 0.28) * domePulse * wFade
					wallDomeShell.Size = Vector3.new(outerDiam * 1.12, outerDiam * 1.12, outerDiam * 0.44) * domePulse * wFade
					wallDomeCore.Transparency = 0.06 + 0.94 * fadeFrac
					wallDomeShell.Transparency = 0.42 + 0.58 * fadeFrac
					wallLight.Brightness = 4.8 * wFade

					if not wallInitialBurstDone then
						wallInitialBurstDone = true
						if wallSparksEmitter then
							wallSparksEmitter:Emit(scaleCount(18))
						end
						if wallDustEmitter then
							wallDustEmitter:Emit(scaleCount(10))
						end
					end

					if wallSparksEmitter then
						wallSparksEmitter.Enabled = (p < 0.85)
					end
					if wallDustEmitter then
						wallDustEmitter.Enabled = (p < 0.85)
					end

					if (elapsed - lastWallRing) >= 0.14 and p < 0.85 then
						lastWallRing = elapsed
						local wallRingCF = CFrame.lookAt(wallStopPos + wNorm * 0.14, wallStopPos + wNorm * 1.14, wTangU)
						spawnSmoothBeamRing(wallRingCF, outerDiam * 0.35, outerDiam * 1.25, 0.42, 0.04, Color3.new(1, 1, 1), KI_CYAN, 0.22, 0.24, nil)
					end

					if p >= 0.85 and not wallFinalBurstDone then
						wallFinalBurstDone = true
						local wallRingCF = CFrame.lookAt(wallStopPos + wNorm * 0.16, wallStopPos + wNorm * 1.16, wTangU)
						spawnSmoothBeamRing(wallRingCF, outerDiam * 0.45, outerDiam * 1.50, 0.55, 0.04, Color3.new(1, 1, 1), KI_CYAN, 0.12, 0.28, nil)
						if wallSparksEmitter then
							wallSparksEmitter:Emit(scaleCount(16))
						end
						if wallDustEmitter then
							wallDustEmitter:Emit(scaleCount(12))
						end
					end
				end
			end

			-- Últimos 20%: solta rastro vaporoso de fumaça leve e faíscas subindo das mãos do Goku
			if p >= 0.80 and not vaporFired then
				vaporFired = true
				local vaporPos = if rHand and lHand and rHand.Parent and lHand.Parent
					then (rHand.Position + lHand.Position) * 0.5
					else defaultPalmPos
				endVaporHost.CFrame = CFrame.new(vaporPos)
				palmVapor:Emit(scaleCount(6))
				endSparks:Emit(scaleCount(8))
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
