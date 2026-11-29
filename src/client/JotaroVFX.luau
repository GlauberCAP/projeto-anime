--!strict

-- VFX próprios do Jotaro Kujo & Star Platinum (JoJo Parte 3):
-- Manifestação 3D do Stand Star Platinum, Star Finger, Star Breaker, Ora Ora Ora e Inalar (vácuo).

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local JotaroVFX = {}

local STAND_PURPLE = Color3.fromRGB(134, 88, 232)
local STAND_AURA = Color3.fromRGB(186, 108, 255)
local STAND_CORE = Color3.fromRGB(235, 210, 255)
local STAND_GOLD = Color3.fromRGB(242, 198, 72)
local STAND_HAIR = Color3.fromRGB(48, 32, 88)
local WIND_CYAN = Color3.fromRGB(205, 240, 255)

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

type StandRig = {
	Model: Model,
	Root: Part,
	Torso: Part,
	RightArm: Part,
	LeftArm: Part,
}

-- Constrói o Stand Star Platinum estilizado em geometria 3D translúcida
local function createStarPlatinumRig(originCF: CFrame, alpha: number?): StandRig
	local tr = alpha or 0.22
	local model = Instance.new("Model")
	model.Name = "StarPlatinumStand"

	local function part(name: string, size: Vector3, cf: CFrame, col: Color3, mat: Enum.Material, pTrans: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = col
		p.Material = mat
		p.Transparency = pTrans or tr
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = cf
		p.Parent = model
		return p
	end

	local root = part("StandRoot", Vector3.new(1, 1, 1), originCF, STAND_PURPLE, Enum.Material.Neon, 1)
	local torso = part("StandTorso", Vector3.new(2.25, 2.3, 1.25), originCF * CFrame.new(0, 0.6, 0), STAND_PURPLE, Enum.Material.SmoothPlastic, tr)
	-- Peitoral, ombreiras douradas, cachecol roxo e cabeça com cabelo espetado
	part("StandChest", Vector3.new(2.35, 0.9, 1.32), torso.CFrame * CFrame.new(0, 0.45, 0), STAND_AURA, Enum.Material.Neon, tr + 0.16)
	part("StandScarf", Vector3.new(2.15, 0.46, 1.44), torso.CFrame * CFrame.new(0, 1.15, 0), Color3.fromRGB(92, 48, 178), Enum.Material.Fabric, tr)
	part("StandPauldronL", Vector3.new(0.85, 0.56, 1.24), torso.CFrame * CFrame.new(-1.55, 0.96, 0), STAND_GOLD, Enum.Material.Metal, tr)
	part("StandPauldronR", Vector3.new(0.85, 0.56, 1.24), torso.CFrame * CFrame.new(1.55, 0.96, 0), STAND_GOLD, Enum.Material.Metal, tr)

	local head = part("StandHead", Vector3.new(1.18, 1.22, 1.18), torso.CFrame * CFrame.new(0, 1.82, 0), STAND_PURPLE, Enum.Material.SmoothPlastic, tr)
	for _, x in { -0.24, 0.24 } do
		part("StandEye", Vector3.new(0.20, 0.12, 0.10), head.CFrame * CFrame.new(x, 0.08, -0.58), Color3.fromRGB(115, 255, 195), Enum.Material.Neon, 0.05)
	end
	for k = -2, 2 do
		part("StandSpike" .. k, Vector3.new(0.32, 0.96, 0.44), head.CFrame * CFrame.new(k * 0.24, 0.92, 0.12) * CFrame.Angles(math.rad(-14), 0, math.rad(k * 10)), STAND_HAIR, Enum.Material.SmoothPlastic, tr)
	end

	local rArm = part("StandArmR", Vector3.new(0.88, 2.2, 0.88), torso.CFrame * CFrame.new(1.62, 0.2, -0.4) * CFrame.Angles(math.rad(72), 0, 0), STAND_PURPLE, Enum.Material.Neon, tr + 0.08)
	local lArm = part("StandArmL", Vector3.new(0.88, 2.2, 0.88), torso.CFrame * CFrame.new(-1.62, 0.2, -0.4) * CFrame.Angles(math.rad(72), 0, 0), STAND_PURPLE, Enum.Material.Neon, tr + 0.08)

	model.Parent = makeVFXFolder()
	return {
		Model = model,
		Root = root,
		Torso = torso,
		RightArm = rArm,
		LeftArm = lArm,
	}
end

local function positionStandRelative(stand: StandRig, baseCF: CFrame, armROffset: CFrame, armLOffset: CFrame)
	stand.Root.CFrame = baseCF
	stand.Torso.CFrame = baseCF * CFrame.new(0, 0.6, 0)
	stand.RightArm.CFrame = stand.Torso.CFrame * armROffset
	stand.LeftArm.CFrame = stand.Torso.CFrame * armLOffset
	for _, child in stand.Model:GetChildren() do
		if child:IsA("BasePart") then
			if child.Name == "StandChest" then
				child.CFrame = stand.Torso.CFrame * CFrame.new(0, 0.45, 0)
			elseif child.Name == "StandScarf" then
				child.CFrame = stand.Torso.CFrame * CFrame.new(0, 1.15, 0)
			elseif child.Name == "StandPauldronL" then
				child.CFrame = stand.Torso.CFrame * CFrame.new(-1.55, 0.96, 0)
			elseif child.Name == "StandPauldronR" then
				child.CFrame = stand.Torso.CFrame * CFrame.new(1.55, 0.96, 0)
			elseif child.Name == "StandHead" then
				child.CFrame = stand.Torso.CFrame * CFrame.new(0, 1.82, 0)
			end
		end
	end
end

function JotaroVFX.SpawnM1Stand(character: Model, comboStep: number)
	local limbName = if comboStep == 2
		then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
		elseif comboStep == 4 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")
	local isFinisher = comboStep >= 5
	AnimeVFX.AttachLimbTrail(character, limbName, STAND_CORE, STAND_AURA, if isFinisher then 0.34 else 0.20, if isFinisher then 0.95 else 0.68)
end

-- 1: Star Finger — Star Platinum surge estendendo dois dedos luminosos roxos até 30 studs
function JotaroVFX.SpawnStarFinger(character: Model, aimDir: Vector3, range: number, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
	local standCF = CFrame.lookAt(root.Position + dir * 2.2 + Vector3.new(0, 0.4, 0), root.Position + dir * 10)
	local stand = createStarPlatinumRig(standCF, 0.18)

	local finger1 = Instance.new("Part")
	finger1.Name = "StarFingerBeam1"
	finger1.Color = STAND_AURA
	finger1.Material = Enum.Material.Neon
	finger1.Transparency = 0.06
	finger1.Anchored = true
	finger1.CanCollide = false
	finger1.CanQuery = false
	finger1.CanTouch = false
	finger1.CastShadow = false
	finger1.Parent = stand.Model

	local finger2 = finger1:Clone()
	finger2.Name = "StarFingerBeam2"
	finger2.Color = STAND_CORE
	finger2.Parent = stand.Model

	local startClock = os.clock()
	local flashRing = false
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.08, duration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent then
			conn:Disconnect()
			stand.Model:Destroy()
			return
		end
		local baseCF = CFrame.lookAt(root.Position + dir * 2.0 + Vector3.new(0, 0.35, 0), root.Position + dir * 12)
		positionStandRelative(
			stand,
			baseCF,
			CFrame.new(1.4, 0.55, -1.1) * CFrame.Angles(math.rad(90), 0, 0),
			CFrame.new(-1.5, -0.1, 0.2) * CFrame.Angles(math.rad(15), 0, 0)
		)
		local ext = if p < 0.35 then 1 - ((1 - (p / 0.35)) ^ 3) else math.max(0, 1 - (p - 0.35) / 0.65)
		local len = math.max(1.2, range * ext)
		local origin = (stand.RightArm.CFrame * CFrame.new(0, -1.0, 0)).Position
		local tip = origin + dir * len
		local rightOff = baseCF.RightVector * 0.14

		finger1.Size = Vector3.new(0.24, 0.24, len)
		finger1.CFrame = CFrame.lookAt((origin + tip) * 0.5 + rightOff, tip + rightOff)
		finger2.Size = Vector3.new(0.22, 0.22, len)
		finger2.CFrame = CFrame.lookAt((origin + tip) * 0.5 - rightOff, tip - rightOff)

		if not flashRing and ext > 0.5 then
			flashRing = true
			AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(origin + dir * 2, tip) * CFrame.Angles(math.rad(90), 0, 0), 0.7, 5.2, 0.5, STAND_AURA, 0.20)
		end
	end)
end

-- 2: Star Breaker — Star Platinum carrega e esmaga punho devastador quebrando o solo e a defesa
function JotaroVFX.SpawnStarBreaker(character: Model, aimDir: Vector3, windup: number, totalDuration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
	local stand = createStarPlatinumRig(CFrame.lookAt(root.Position + dir * 2.4, root.Position + dir * 10), 0.16)
	local startClock = os.clock()
	local slammed = false

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.1, totalDuration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent then
			conn:Disconnect()
			stand.Model:Destroy()
			return
		end
		local baseCF = CFrame.lookAt(root.Position + dir * (2.2 + 2.0 * math.min(1, elapsed / math.max(0.1, windup))), root.Position + dir * 14)
		if elapsed < windup then
			local armBack = CFrame.new(1.6, 0.5, 0.7) * CFrame.Angles(math.rad(-42), 0, 0)
			positionStandRelative(stand, baseCF, armBack, CFrame.new(-1.5, 0.4, -0.5) * CFrame.Angles(math.rad(68), 0, 0))
			if math.random() < 0.35 then
				AnimeVFX.SpawnLightningArcs((stand.RightArm.Position), 2, STAND_CORE, STAND_AURA, 2.2, 0.09, 0.12)
			end
		else
			positionStandRelative(stand, baseCF, CFrame.new(1.1, 0.4, -1.6) * CFrame.Angles(math.rad(92), 0, 0), CFrame.new(-1.5, 0.1, 0.2))
			if not slammed then
				slammed = true
				local slamPos = baseCF.Position + dir * 4.5
				AnimeVFX.PlayImpactFrame(STAND_AURA, 0.075, true)
				AnimeVFX.FlashSpeedLines(STAND_AURA, 0.32, 0.8)
				AnimeVFX.SpawnCelBurst(slamPos, 2.2, 13.5, STAND_CORE, STAND_AURA, 0.38, 20)
				AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos - Vector3.new(0, 1.5, 0)), 1.5, 13.5, 1.1, STAND_AURA, 0.32)
				AnimeVFX.SpawnGroundCrater(slamPos, 7.2, 12)
				AnimeVFX.SpawnGroundCrack(baseCF.Position, dir, 15.0, STAND_AURA)
			end
		end
	end)
end

-- 3: Ora Ora Ora — Star Platinum à frente disparando tempestade de punhos roxos/dourados
function JotaroVFX.SpawnOraBarrage(character: Model, aimDir: Vector3, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
	local stand = createStarPlatinumRig(CFrame.lookAt(root.Position + dir * 3.0, root.Position + dir * 12), 0.16)
	local startClock = os.clock()
	local lastFist = 0

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		if elapsed >= duration or not character.Parent or not root.Parent then
			conn:Disconnect()
			stand.Model:Destroy()
			return
		end
		local baseCF = CFrame.lookAt(root.Position + dir * 3.2 + Vector3.new(0, 0.3, 0), root.Position + dir * 14)
		local osc = math.sin(elapsed * 48)
		positionStandRelative(
			stand,
			baseCF,
			CFrame.new(1.3, 0.4, -0.7 - osc * 0.6) * CFrame.Angles(math.rad(88), 0, 0),
			CFrame.new(-1.3, 0.4, -0.7 + osc * 0.6) * CFrame.Angles(math.rad(88), 0, 0)
		)

		if (os.clock() - lastFist) >= 0.045 then
			lastFist = os.clock()
			local rightVec = baseCF.RightVector
			local upVec = baseCF.UpVector
			local ox = (math.random() - 0.5) * 3.8
			local oy = (math.random() - 0.5) * 2.6 + 0.4
			local fStart = baseCF.Position + rightVec * ox + upVec * oy + dir * 1.4
			local fEnd = fStart + dir * (6.5 + math.random() * 4.0)

			local fist = Instance.new("Part")
			fist.Name = "OraSpiritFist"
			fist.Shape = Enum.PartType.Ball
			fist.Size = Vector3.new(1.35, 1.35, 1.85)
			fist.Color = if math.random() < 0.3 then STAND_GOLD else STAND_AURA
			fist.Material = Enum.Material.Neon
			fist.Transparency = 0.25
			fist.Anchored = true
			fist.CanCollide = false
			fist.CanQuery = false
			fist.CanTouch = false
			fist.CastShadow = false
			fist.CFrame = CFrame.lookAt((fStart + fEnd) * 0.5, fEnd)
			fist.Parent = makeVFXFolder()

			AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(fEnd, fEnd + dir) * CFrame.Angles(math.rad(90), 0, 0), 0.5, 2.8, 0.28, STAND_CORE, 0.12)
			Debris:AddItem(fist, 0.09)
		end
	end)
end

-- 4: Inalar — Star Platinum puxa o ar em vácuo criando anéis de vento entrando na direção do Stand
function JotaroVFX.SpawnStarInhale(character: Model, aimDir: Vector3, range: number, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
	local stand = createStarPlatinumRig(CFrame.lookAt(root.Position + dir * 2.2, root.Position + dir * 12), 0.14)
	local startClock = os.clock()
	local lastWind = 0

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		if elapsed >= duration or not character.Parent or not root.Parent then
			conn:Disconnect()
			stand.Model:Destroy()
			return
		end
		local baseCF = CFrame.lookAt(root.Position + dir * 2.4 + Vector3.new(0, 0.4, 0), root.Position + dir * 12)
		positionStandRelative(
			stand,
			baseCF,
			CFrame.new(1.85, 0.35, 0.3) * CFrame.Angles(math.rad(-25), 0, math.rad(38)),
			CFrame.new(-1.85, 0.35, 0.3) * CFrame.Angles(math.rad(-25), 0, math.rad(-38))
		)

		if (os.clock() - lastWind) >= 0.075 then
			lastWind = os.clock()
			local mouthPos = baseCF.Position + Vector3.new(0, 1.8, 0) + dir * 0.8
			local spawnDist = 10 + math.random() * (range - 12)
			local spread = (spawnDist / range) * 7.5
			local rightVec = baseCF.RightVector
			local upVec = baseCF.UpVector
			local streamStart = mouthPos + dir * spawnDist + rightVec * ((math.random() - 0.5) * 2 * spread) + upVec * ((math.random() - 0.5) * 2 * spread)

			local ribbon = Instance.new("Part")
			ribbon.Name = "InhaleWindStream"
			ribbon.Size = Vector3.new(0.18, 0.18, 3.6)
			ribbon.Color = if math.random() < 0.35 then STAND_AURA else WIND_CYAN
			ribbon.Material = Enum.Material.Neon
			ribbon.Transparency = 0.25
			ribbon.Anchored = true
			ribbon.CanCollide = false
			ribbon.CanQuery = false
			ribbon.CanTouch = false
			ribbon.CastShadow = false
			ribbon.CFrame = CFrame.lookAt(streamStart, mouthPos)
			ribbon.Parent = makeVFXFolder()

			local t0 = os.clock()
			local rDur = 0.22
			local rConn: RBXScriptConnection
			rConn = RunService.RenderStepped:Connect(function()
				local u = math.clamp((os.clock() - t0) / rDur, 0, 1)
				if u >= 1 or not ribbon.Parent then
					rConn:Disconnect()
					if ribbon.Parent then
						ribbon:Destroy()
					end
					return
				end
				local curMouth = if root.Parent then (root.Position + dir * 3.0 + Vector3.new(0, 1.8, 0)) else mouthPos
				local pos = streamStart:Lerp(curMouth, u * u)
				ribbon.CFrame = CFrame.lookAt(pos, curMouth)
				ribbon.Transparency = 0.22 + u * 0.78
			end)

			-- Anel gigante contraindo do cone até a boca do Star Platinum
			AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(mouthPos + dir * (range * 0.45), mouthPos) * CFrame.Angles(math.rad(90), 0, 0), 9.5, 1.2, 0.45, WIND_CYAN, 0.24)
		end
	end)
end

return JotaroVFX
