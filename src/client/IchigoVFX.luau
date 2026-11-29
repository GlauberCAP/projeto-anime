--!strict

-- VFX próprios do Ichigo Kurosaki (Soul Society - Resgate da Rukia):
-- Rastros de Reiatsu da Zangetsu, Shunpo instantâneo e Getsuga Tensho (azul-celeste na Shikai, negro-carmesim no Bankai).

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local IchigoVFX = {}

local REIATSU_CORE = Color3.fromRGB(235, 250, 255)
local REIATSU_BLUE = Color3.fromRGB(65, 195, 255)
local BANKAI_BLACK = Color3.fromRGB(12, 8, 14)
local BANKAI_RED = Color3.fromRGB(225, 28, 52)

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

local function isBankaiSkin(character: Model): boolean
	local skin = character:GetAttribute("SkinId")
	return skin == "Bankai" or skin == "HollowMask"
end

function IchigoVFX.AttachSwordTrail(character: Model, duration: number, heavy: boolean?)
	local swordModel = character:FindFirstChild("ZangetsuSword")
	local blade = if swordModel then swordModel:FindFirstChild("BladeBody") else nil
	local bankai = isBankaiSkin(character)
	local coreCol = if bankai then BANKAI_BLACK else REIATSU_CORE
	local edgeCol = if bankai then BANKAI_RED else REIATSU_BLUE

	if blade and blade:IsA("BasePart") then
		local baseAtt = blade:FindFirstChild("SwordBase")
		local tipAtt = blade:FindFirstChild("SwordTip")
		if baseAtt and baseAtt:IsA("Attachment") and tipAtt and tipAtt:IsA("Attachment") then
			local trail = Instance.new("Trail")
			trail.Attachment0 = baseAtt
			trail.Attachment1 = tipAtt
			trail.Lifetime = if heavy then 0.24 else 0.16
			trail.MinLength = 0.04
			trail.FaceCamera = false
			trail.LightEmission = 0.85
			trail.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, edgeCol),
				ColorSequenceKeypoint.new(0.45, coreCol),
				ColorSequenceKeypoint.new(1, edgeCol),
			})
			trail.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.05),
				NumberSequenceKeypoint.new(0.55, 0.35),
				NumberSequenceKeypoint.new(1, 1),
			})
			trail.Parent = blade

			task.delay(duration, function()
				if trail.Parent then
					trail.Enabled = false
				end
				Debris:AddItem(trail, 0.26)
			end)
			return
		end
	end

	AnimeVFX.AttachLimbTrail(character, "RightHand", coreCol, edgeCol, duration, if heavy then 1.2 else 0.85)
end

function IchigoVFX.SpawnM1Reiatsu(character: Model, comboStep: number)
	local isFinisher = comboStep >= 5
	IchigoVFX.AttachSwordTrail(character, if isFinisher then 0.42 else 0.24, isFinisher)
end

function IchigoVFX.SpawnM1Slash(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local bankai = isBankaiSkin(character)
	local coreCol = if bankai then BANKAI_BLACK else REIATSU_CORE
	local edgeCol = if bankai then BANKAI_RED else REIATSU_BLUE

	if comboStep >= 5 then
		local slamPos = root.Position + root.CFrame.LookVector * 3.8 + Vector3.new(0, -1.6, 0)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 1.0, 6.4, 0.85, edgeCol, 0.28)
		AnimeVFX.SpawnGroundCrater(slamPos - Vector3.new(0, 1.0, 0), 4.8, 8)
		AnimeVFX.SpawnGroundCrack(slamPos, root.CFrame.LookVector, 9.5, edgeCol)
		AnimeVFX.SpawnSparkShards(slamPos + Vector3.new(0, 1.0, 0), 10, REIATSU_CORE, edgeCol, 28, 0.72, 0.14)
	else
		local tilt = if comboStep == 1
			then CFrame.Angles(0, 0, math.rad(34))
			elseif comboStep == 2 then CFrame.Angles(0, 0, math.rad(-34))
			elseif comboStep == 3 then CFrame.Angles(0, 0, math.rad(4))
			else CFrame.Angles(0, 0, math.rad(-8))
		local cf = root.CFrame * CFrame.new(0, 0.25, -2.8) * tilt
		AnimeVFX.SpawnCrescentSlash(cf, 1.6, 4.9, 175, 0.68, coreCol, edgeCol, 0.20, if comboStep % 2 == 0 then 36 else -36)
	end
end

function IchigoVFX.SpawnShunpoDash(character: Model, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local bankai = isBankaiSkin(character)
	local col = if bankai then BANKAI_RED else REIATSU_BLUE

	IchigoVFX.AttachSwordTrail(character, duration + 0.15, true)
	AnimeVFX.SpawnShockwaveRing(root.CFrame * CFrame.Angles(math.rad(90), 0, 0), 0.8, 6.2, 0.65, col, 0.20)
	AnimeVFX.SpawnAfterimage(character, col, 0.26)
	task.delay(duration * 0.45, function()
		if character.Parent then
			AnimeVFX.SpawnAfterimage(character, col, 0.22)
		end
	end)
end

function IchigoVFX.SpawnGetsugaWave(startPos: Vector3, aimDir: Vector3, travelDistance: number, duration: number, bankaiColors: boolean)
	local folder = makeVFXFolder()
	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
	local baseCF = CFrame.lookAt(startPos, startPos + dir)
	local coreCol = if bankaiColors then BANKAI_BLACK else REIATSU_CORE
	local edgeCol = if bankaiColors then BANKAI_RED else REIATSU_BLUE

	local waveModel = Instance.new("Model")
	waveModel.Name = "GetsugaWaveVFX"
	waveModel.Parent = folder

	local segCount = 9
	local arcRad = math.rad(124)
	local radius = 5.0
	local segParts: { { Part: Part, LocalOffset: CFrame } } = {}

	for i = 1, segCount do
		local u = (i - 1) / (segCount - 1) - 0.5
		local angle = u * arcRad
		local taper = math.sin(((i - 0.5) / segCount) * math.pi) ^ 0.65
		local localPos = Vector3.new(math.sin(angle) * radius, 0, -math.cos(angle) * radius + radius * 0.6)
		local segRot = CFrame.Angles(0, -angle, 0)

		local outer = Instance.new("Part")
		outer.Size = Vector3.new(1.35 * taper, 0.42 * taper + 0.10, 2.5 * taper + 0.6)
		outer.Color = edgeCol
		outer.Material = Enum.Material.Neon
		outer.Transparency = 0.06
		outer.Anchored = true
		outer.CanCollide = false
		outer.CanQuery = false
		outer.CanTouch = false
		outer.CastShadow = false
		outer.Parent = waveModel
		table.insert(segParts, { Part = outer, LocalOffset = CFrame.new(localPos) * segRot })

		local core = Instance.new("Part")
		core.Size = Vector3.new(1.0 * taper, 0.52 * taper + 0.14, 1.75 * taper + 0.4)
		core.Color = coreCol
		core.Material = if bankaiColors then Enum.Material.SmoothPlastic else Enum.Material.Neon
		core.Transparency = 0
		core.Anchored = true
		core.CanCollide = false
		core.CanQuery = false
		core.CanTouch = false
		core.CastShadow = false
		core.Parent = waveModel
		table.insert(segParts, { Part = core, LocalOffset = CFrame.new(localPos + Vector3.new(0, 0.02, 0.18)) * segRot })
	end

	AnimeVFX.SpawnCrescentSlash(baseCF * CFrame.Angles(0, 0, math.rad(68)), 1.6, 6.4, 160, 0.95, coreCol, edgeCol, 0.24, 28)
	AnimeVFX.SpawnShockwaveRing(baseCF * CFrame.Angles(math.rad(90), 0, 0), 1.4, 6.6, 0.72, edgeCol, 0.24)

	local startClock = os.clock()
	local lastSpark = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / duration, 0, 1)
		if p >= 1 then
			conn:Disconnect()
			waveModel:Destroy()
			return
		end
		local curOrigin = startPos + dir * (travelDistance * p)
		-- Inclinação diagonal característica do Getsuga Tensho (72°)
		local curCF = CFrame.lookAt(curOrigin, curOrigin + dir) * CFrame.Angles(0, 0, math.rad(72))
		local fade = if p > 0.78 then ((p - 0.78) / 0.22) else 0
		for _, entry in segParts do
			entry.Part.CFrame = curCF * entry.LocalOffset
			entry.Part.Transparency = math.clamp(fade, 0, 1)
		end
		if os.clock() - lastSpark >= 0.055 then
			lastSpark = os.clock()
			AnimeVFX.SpawnLightningArcs(curOrigin, 2, REIATSU_CORE, edgeCol, 3.6, 0.10, 0.14)
			if curOrigin.Y < 7.5 then
				AnimeVFX.SpawnDustBurst(Vector3.new(curOrigin.X, 0.2, curOrigin.Z), nil, 2)
			end
		end
	end)
end

function IchigoVFX.SpawnTensaGetsugaCutscene(attacker: Model, target: Model, originCF: CFrame, finisherTime: number)
	local bankai = isBankaiSkin(attacker)
	local coreCol = if bankai then BANKAI_BLACK else REIATSU_CORE
	local edgeCol = if bankai then BANKAI_RED else REIATSU_BLUE

	IchigoVFX.AttachSwordTrail(attacker, finisherTime + 0.3, true)

	for _, tCut in { 0.24, 0.56, 0.88 } do
		task.delay(tCut, function()
			if attacker.Parent then
				local p = (originCF * CFrame.new(0, 2.2, -3.5)).Position
				AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 2.2, -3.4) * CFrame.Angles(0, 0, math.rad((tCut * 180) % 120 - 60)), 1.6, 6.8, 195, 0.9, coreCol, edgeCol, 0.24, 48)
				AnimeVFX.SpawnSparkShards(p, 8, REIATSU_CORE, edgeCol, 28, 0.55, 0.15)
				if tCut < 0.6 then
					AnimeVFX.SpawnAfterimage(attacker, edgeCol, 0.22)
				end
			end
		end)
	end

	task.delay(finisherTime, function()
		local slamPos = (originCF * CFrame.new(0, -1.6, -4.4)).Position
		AnimeVFX.PlayImpactFrame(edgeCol, 0.085, true)
		AnimeVFX.FlashSpeedLines(edgeCol, 0.38, 0.85)
		if target.Parent then
			AnimeVFX.FlashCharacterRim(target, edgeCol, 0.42)
		end
		AnimeVFX.SpawnCelBurst(slamPos + Vector3.new(0, 1.5, 0), 2.5, 14.0, coreCol, edgeCol, 0.42, 20)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 1.6, 13.0, 1.2, edgeCol, 0.36)
		AnimeVFX.SpawnGroundCrater(slamPos - Vector3.new(0, 0.8, 0), 7.2, 12)
		AnimeVFX.SpawnGroundCrack(originCF.Position, originCF.LookVector, 17.0, edgeCol)
		AnimeVFX.SpawnLightningArcs(slamPos + Vector3.new(0, 1.8, 0), 8, REIATSU_CORE, edgeCol, 5.8, 0.18, 0.26)
	end)
end

return IchigoVFX
