--!strict

-- VFX próprios do Asta (Black Clover):
-- Antimagia abissal (negro puro + bordas neon carmesim + raios irregulares + lâmina gigante Black Divider).
-- Construído apenas com geometria 3D, Trails, Beams e Impact Frames (sem partículas padrão do Roblox).

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local AstaVFX = {}

local AM_BLACK = Color3.fromRGB(10, 6, 12)
local AM_CRIMSON = Color3.fromRGB(235, 28, 56)
local AM_BRIGHT = Color3.fromRGB(255, 110, 130)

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

local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material, transparency: number): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function makeDynamicWeldPart(
	parentPart: BasePart,
	parentTarget: Instance,
	name: string,
	size: Vector3,
	localCF: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.CFrame = parentPart.CFrame * localCF
	p.Parent = parentTarget

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = parentPart
	weld.Part1 = p
	weld.Parent = p
	return p
end

function AstaVFX.AttachSwordTrail(character: Model, duration: number, heavy: boolean?)
	local swordModel = character:FindFirstChild("DanmaSword")
	local blade = if swordModel then swordModel:FindFirstChild("BladeBody") else nil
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
			trail.LightEmission = 0.65
			trail.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, AM_CRIMSON),
				ColorSequenceKeypoint.new(0.45, AM_BLACK),
				ColorSequenceKeypoint.new(1, AM_CRIMSON),
			})
			trail.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.06),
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

	AnimeVFX.AttachLimbTrail(character, "RightHand", AM_BLACK, AM_CRIMSON, duration, if heavy then 1.25 else 0.9)
end

function AstaVFX.SpawnM1AntiMagic(character: Model, comboStep: number)
	local isFinisher = comboStep >= 5
	AstaVFX.AttachSwordTrail(character, if isFinisher then 0.44 else 0.26, isFinisher)

	local swordModel = character:FindFirstChild("DanmaSword")
	local blade = if swordModel then swordModel:FindFirstChild("BladeBody") else nil
	local origin = if blade and blade:IsA("BasePart") then blade.Position else nil
	if origin then
		AnimeVFX.SpawnLightningArcs(origin, if isFinisher then 3 else 1, AM_CRIMSON, AM_BLACK, if isFinisher then 2.4 else 1.4, 0.10, 0.14)
	end
end

function AstaVFX.SpawnM1Slash(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local isFinisher = comboStep >= 5
	if isFinisher then
		local slamPos = root.Position + root.CFrame.LookVector * 3.8 + Vector3.new(0, -1.6, 0)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 1.0, 6.4, 0.85, AM_CRIMSON, 0.28)
		AnimeVFX.SpawnGroundCrater(slamPos - Vector3.new(0, 1.0, 0), 4.6, 8)
		AnimeVFX.SpawnGroundCrack(slamPos, root.CFrame.LookVector, 9.0, AM_CRIMSON)
		AnimeVFX.SpawnSparkShards(slamPos + Vector3.new(0, 1.0, 0), 12, AM_CRIMSON, AM_BLACK, 30, 0.78, 0.15)
		AnimeVFX.SpawnLightningArcs(slamPos + Vector3.new(0, 1.2, 0), 5, AM_CRIMSON, AM_BLACK, 3.4, 0.14, 0.18)
	else
		local tilt = if comboStep == 1
			then CFrame.Angles(0, 0, math.rad(36))
			elseif comboStep == 2 then CFrame.Angles(0, 0, math.rad(-34))
			elseif comboStep == 3 then CFrame.Angles(0, 0, math.rad(4))
			else CFrame.Angles(0, 0, math.rad(-8))
		local cf = root.CFrame * CFrame.new(0, 0.25, -2.8) * tilt
		AnimeVFX.SpawnCrescentSlash(
			cf,
			1.6,
			4.7,
			175,
			0.66,
			AM_BLACK,
			AM_CRIMSON,
			0.22,
			if comboStep % 2 == 0 then 36 else -36
		)
		AnimeVFX.SpawnSparkShards(cf.Position, 6, AM_CRIMSON, AM_BLACK, 22, 0.52, 0.08)
	end
end

function AstaVFX.SpawnBlackHurricane(character: Model, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	AstaVFX.AttachSwordTrail(character, duration, true)
	AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.2, 0), Color3.fromRGB(35, 22, 30), 6)

	task.spawn(function()
		local start = os.clock()
		local stepIdx = 0
		while (os.clock() - start) < (duration - 0.16) and character.Parent and root.Parent do
			stepIdx += 1
			local rotY = math.rad(stepIdx * 108)
			local tilt = CFrame.Angles(math.rad((stepIdx % 2 == 0) and 4 or -4), rotY, math.rad((stepIdx % 3 - 1) * 6))
			-- Cortes horizontais amplos acompanhando a hitbox real de ~8.6 studs de raio
			AnimeVFX.SpawnCrescentSlash(
				CFrame.new(root.Position + Vector3.new(0, 0.25, 0)) * tilt,
				2.8,
				8.6,
				255,
				1.18,
				AM_BLACK,
				AM_CRIMSON,
				0.22,
				155
			)
			AnimeVFX.SpawnShockwaveRing(
				CFrame.new(root.Position - Vector3.new(0, 2.0, 0)),
				2.2,
				8.4,
				0.65,
				if stepIdx % 2 == 0 then AM_CRIMSON else AM_BLACK,
				0.22
			)
			AnimeVFX.SpawnLightningArcs(root.Position, 2, AM_CRIMSON, AM_BLACK, 5.8, 0.14, 0.15)
			AnimeVFX.SpawnSparkShards(root.Position, 6, AM_CRIMSON, AM_BLACK, 34, 0.68, 0.10)
			if stepIdx % 2 == 1 then
				AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.2, 0), Color3.fromRGB(48, 32, 40), 4)
			end
			task.wait(0.10)
		end

		if character.Parent and root.Parent then
			AnimeVFX.SpawnShockwaveRing(CFrame.new(root.Position - Vector3.new(0, 1.8, 0)), 2.5, 10.2, 1.0, AM_CRIMSON, 0.30)
			AnimeVFX.SpawnGroundCrater(root.Position, 6.4, 8)
		end
	end)
end

local activeSlashWaves: { [string]: (Vector3?) -> () } = {}

function AstaVFX.StopAntiMagicSlashWave(projId: string, hitPos: Vector3?)
	local stopFn = activeSlashWaves[projId]
	if stopFn then
		activeSlashWaves[projId] = nil
		stopFn(hitPos)
	end
end

function AstaVFX.SpawnDeflectFlash(defender: Model, pos: Vector3, reflected: boolean)
	AnimeVFX.FlashCharacterRim(defender, AM_CRIMSON, 0.24)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(pos) * CFrame.Angles(math.rad(90), 0, 0), 0.9, 7.2, 0.72, AM_CRIMSON, 0.22)
	AnimeVFX.SpawnLightningArcs(pos, if reflected then 8 else 5, AM_CRIMSON, AM_BLACK, 4.2, 0.18, 0.22)
	AnimeVFX.SpawnSparkShards(pos, 10, AM_CRIMSON, AM_BLACK, 38, 0.52, 0.08)
end

-- Onda de Corte de Antimagia à distância
function AstaVFX.SpawnAntiMagicSlashWave(startPos: Vector3, aimDir: Vector3, travelDistance: number, duration: number, projId: string?)
	local folder = makeVFXFolder()
	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
	local baseCF = CFrame.lookAt(startPos, startPos + dir)

	local waveModel = Instance.new("Model")
	waveModel.Name = "BlackSlashWaveVFX"
	waveModel.Parent = folder

	local segCount = 9
	local arcRad = math.rad(122)
	local radius = 4.6
	local segParts: { { Part: Part, LocalOffset: CFrame } } = {}

	for i = 1, segCount do
		local u = (i - 1) / (segCount - 1) - 0.5
		local angle = u * arcRad
		local taper = math.sin(((i - 0.5) / segCount) * math.pi) ^ 0.68

		local localPos = Vector3.new(math.sin(angle) * radius, 0, -math.cos(angle) * radius + radius * 0.58)
		local segRot = CFrame.Angles(0, -angle, 0)

		local outer = makePart("WaveEdge", Vector3.new(1.25 * taper, 0.38 * taper + 0.08, 2.4 * taper + 0.6), AM_CRIMSON, Enum.Material.Neon, 0.06)
		outer.Parent = waveModel
		table.insert(segParts, { Part = outer, LocalOffset = CFrame.new(localPos) * segRot })

		local core = makePart("WaveCore", Vector3.new(1.02 * taper, 0.50 * taper + 0.14, 1.75 * taper + 0.4), AM_BLACK, Enum.Material.SmoothPlastic, 0)
		core.Parent = waveModel
		table.insert(segParts, { Part = core, LocalOffset = CFrame.new(localPos + Vector3.new(0, 0.02, 0.18)) * segRot })

		if i % 2 == 1 then
			local wake = makePart("WaveWake", Vector3.new(0.45 * taper + 0.12, 0.20, 3.6 * taper + 1.0), AM_CRIMSON, Enum.Material.Neon, 0.34)
			wake.Parent = waveModel
			table.insert(segParts, { Part = wake, LocalOffset = CFrame.new(localPos + Vector3.new(0, 0, 2.1)) * segRot })
		end
	end

	AnimeVFX.SpawnCrescentSlash(baseCF * CFrame.Angles(0, 0, math.rad(12)), 1.6, 6.0, 145, 0.9, AM_BLACK, AM_CRIMSON, 0.24, 24)
	AnimeVFX.SpawnShockwaveRing(baseCF * CFrame.Angles(math.rad(90), 0, 0), 1.2, 6.2, 0.72, AM_CRIMSON, 0.24)
	AnimeVFX.SpawnLightningArcs(startPos, 5, AM_CRIMSON, AM_BLACK, 3.8, 0.14, 0.18)

	local startClock = os.clock()
	local lastSpark = 0
	local stopped = false
	local conn: RBXScriptConnection

	local function finishWave(hitPos: Vector3?)
		if stopped then
			return
		end
		stopped = true
		if projId then
			activeSlashWaves[projId] = nil
		end
		conn:Disconnect()
		waveModel:Destroy()
		if hitPos then
			AnimeVFX.SpawnCelBurst(hitPos, 1.5, 7.5, AM_BLACK, AM_CRIMSON, 0.24, 12)
			AnimeVFX.SpawnSparkShards(hitPos, 8, AM_CRIMSON, AM_BLACK, 32, 0.4, 0.08)
		end
	end

	if projId then
		activeSlashWaves[projId] = finishWave
	end

	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / duration, 0, 1)
		if p >= 1 then
			finishWave(nil)
			return
		end

		local curOrigin = startPos + dir * (travelDistance * p)
		local curCF = CFrame.lookAt(curOrigin, curOrigin + dir) * CFrame.Angles(0, 0, math.rad(12))
		local alphaFade = if p > 0.78 then ((p - 0.78) / 0.22) else 0

		for _, entry in segParts do
			entry.Part.CFrame = curCF * entry.LocalOffset
			entry.Part.Transparency = math.clamp(alphaFade, 0, 1)
		end

		if os.clock() - lastSpark >= 0.055 then
			lastSpark = os.clock()
			AnimeVFX.SpawnLightningArcs(curOrigin, 2, AM_CRIMSON, AM_BLACK, 3.4, 0.10, 0.14)
			AnimeVFX.SpawnSparkShards(curOrigin, 3, AM_CRIMSON, AM_BLACK, 22, 0.52, 0.06)
			if curOrigin.Y < 7.5 then
				AnimeVFX.SpawnDustBurst(Vector3.new(curOrigin.X, 0.2, curOrigin.Z), Color3.fromRGB(48, 32, 42), 2)
			end
		end
	end)
end

function AstaVFX.SpawnBlackSlashImpact(target: Model)
	local root = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not root then
		return
	end
	local pos = root.Position
	AnimeVFX.FlashCharacterRim(target, AM_CRIMSON, 0.26)
	AnimeVFX.SpawnCrescentSlash(CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(28)), 1.4, 6.2, 195, 0.85, AM_BLACK, AM_CRIMSON, 0.26, 36)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(pos) * CFrame.Angles(math.rad(90), 0, 0), 1.0, 7.2, 0.85, AM_CRIMSON, 0.26)
	AnimeVFX.SpawnLightningArcs(pos, 5, AM_CRIMSON, AM_BLACK, 4.0, 0.14, 0.20)
end

-- Asa única de Antimagia e aura durante o avanço Meteoro Negro
function AstaVFX.SpawnBlackMeteoriteDash(character: Model, duration: number, stillDashing: () -> boolean)
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end

	AstaVFX.AttachSwordTrail(character, duration + 0.12, true)
	AnimeVFX.AttachLimbTrail(character, "UpperTorso", AM_BLACK, AM_CRIMSON, duration, 2.2)

	-- Asa direita negra de Antimagia estilizada durante o voo
	local wingFolder = Instance.new("Folder")
	wingFolder.Name = "BlackMeteoriteWing"
	wingFolder.Parent = character

	local wingParts = {
		{ Size = Vector3.new(2.2, 1.35, 0.22), Offset = CFrame.new(1.55, 0.55, 0.65) * CFrame.Angles(math.rad(18), math.rad(-22), math.rad(20)), Color = AM_BLACK, Mat = Enum.Material.SmoothPlastic },
		{ Size = Vector3.new(2.6, 1.55, 0.18), Offset = CFrame.new(2.95, 1.05, 0.85) * CFrame.Angles(math.rad(22), math.rad(-28), math.rad(34)), Color = AM_BLACK, Mat = Enum.Material.SmoothPlastic },
		{ Size = Vector3.new(2.7, 0.20, 0.26), Offset = CFrame.new(2.85, 1.75, 0.85) * CFrame.Angles(math.rad(22), math.rad(-28), math.rad(34)), Color = AM_CRIMSON, Mat = Enum.Material.Neon },
	}
	for idx, def in wingParts do
		makeDynamicWeldPart(torso, wingFolder, "Wing_" .. tostring(idx), def.Size, def.Offset, def.Color, def.Mat, 0.05)
	end

	task.spawn(function()
		local start = os.clock()
		while (os.clock() - start) < duration and stillDashing() and character.Parent and torso.Parent do
			AnimeVFX.SpawnAfterimage(character, AM_BLACK, 0.22)
			AnimeVFX.SpawnLightningArcs(torso.Position, 2, AM_CRIMSON, AM_BLACK, 3.0, 0.10, 0.14)
			AnimeVFX.SpawnSparkShards(torso.Position, 4, AM_CRIMSON, AM_BLACK, 24, 0.58, 0.05)
			task.wait(0.065)
		end
		if wingFolder.Parent then
			wingFolder:Destroy()
		end
	end)
end

function AstaVFX.SpawnBlackMeteoriteImpact(target: Model)
	local targetRoot = (target:FindFirstChild("HumanoidRootPart") or target:FindFirstChild("UpperTorso")) :: BasePart?
	if not targetRoot then
		return
	end

	local pos = targetRoot.Position
	AnimeVFX.FlashCharacterRim(target, AM_CRIMSON, 0.32)
	AnimeVFX.PlayImpactFrame(AM_CRIMSON, 0.06, false)
	AnimeVFX.SpawnCelBurst(pos, 1.6, 8.8, AM_BLACK, AM_CRIMSON, 0.34, 14)
	AnimeVFX.SpawnCrescentSlash(CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(40)), 1.6, 6.8, 220, 0.9, AM_BLACK, AM_CRIMSON, 0.28, 42)
	AnimeVFX.SpawnCrescentSlash(CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(-40)), 1.6, 6.8, 220, 0.9, AM_BLACK, AM_CRIMSON, 0.28, -42)
	AnimeVFX.SpawnLightningArcs(pos, 6, AM_CRIMSON, AM_BLACK, 4.4, 0.16, 0.2)
end

-- Cutscene cinematográfica do Divisor Negro (Lâmina colossal + impacto vertical abissal)
function AstaVFX.SpawnBlackDividerCutscene(attacker: Model, target: Model, originCF: CFrame, duration: number)
	local hand = (attacker:FindFirstChild("RightHand") or attacker:FindFirstChild("RightLowerArm")) :: BasePart?
	if hand then
		local giantModel = Instance.new("Model")
		giantModel.Name = "BlackDividerAuraBlade"
		giantModel.Parent = attacker

		-- Extensão colossal da espada feita de Antimagia pura + contorno carmesim
		local bladeCore = makeDynamicWeldPart(
			hand,
			giantModel,
			"DividerCore",
			Vector3.new(0.28, 1.95, 9.6),
			CFrame.new(0, -0.22, -6.2),
			AM_BLACK,
			Enum.Material.SmoothPlastic,
			0.05
		)
		local bladeRim = makeDynamicWeldPart(
			hand,
			giantModel,
			"DividerRim",
			Vector3.new(0.18, 2.24, 9.8),
			CFrame.new(0, -0.22, -6.25),
			AM_CRIMSON,
			Enum.Material.Neon,
			0.18
		)
		local bladeTip = makeDynamicWeldPart(
			hand,
			giantModel,
			"DividerTip",
			Vector3.new(0.22, 1.25, 2.2),
			CFrame.new(0, -0.22, -11.4) * CFrame.Angles(math.rad(45), 0, 0),
			AM_CRIMSON,
			Enum.Material.Neon,
			0.1
		)
		local _ = bladeCore
		local _2 = bladeRim
		local _3 = bladeTip
		Debris:AddItem(giantModel, duration + 0.08)
	end

	AstaVFX.AttachSwordTrail(attacker, duration, true)

	-- 0.24s: Corte ascendente lançando o inimigo ao ar
	task.delay(0.24, function()
		if attacker.Parent then
			local pos = (originCF * CFrame.new(0, 1.4, -3.5)).Position
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 1.4, -3.2) * CFrame.Angles(0, 0, math.rad(72)), 1.8, 6.0, 185, 0.85, AM_BLACK, AM_CRIMSON, 0.28, -45)
			AnimeVFX.SpawnSparkShards(pos, 10, AM_CRIMSON, AM_BLACK, 28, 0.65, 0.25)
		end
	end)

	-- 0.60..1.05s: Raios de Antimagia carregando a lâmina colossal no alto
	task.spawn(function()
		task.wait(0.55)
		local start = os.clock()
		while (os.clock() - start) < 0.50 and attacker.Parent do
			local swordAura = attacker:FindFirstChild("BlackDividerAuraBlade")
			local core = if swordAura then swordAura:FindFirstChild("DividerCore") else nil
			local pos = if core and core:IsA("BasePart") then core.Position else (originCF * CFrame.new(0, 4.5, -1.5)).Position
			AnimeVFX.SpawnLightningArcs(pos, 2, AM_CRIMSON, AM_BLACK, 4.2, 0.10, 0.14)
			task.wait(0.08)
		end
	end)

	-- 1.26s: Esmagamento vertical do Divisor Negro + Impact Frame
	task.delay(1.26, function()
		local slamPos = (originCF * CFrame.new(0, -1.6, -4.4)).Position
		AnimeVFX.PlayImpactFrame(AM_CRIMSON, 0.085, true)
		AnimeVFX.FlashSpeedLines(AM_CRIMSON, 0.36, 0.85)
		if target.Parent then
			AnimeVFX.FlashCharacterRim(target, AM_CRIMSON, 0.42)
		end

		AnimeVFX.SpawnCelBurst(slamPos + Vector3.new(0, 1.4, 0), 2.2, 12.5, AM_BLACK, AM_CRIMSON, 0.42, 18)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 1.4, 11.5, 1.15, AM_CRIMSON, 0.38)
		AnimeVFX.SpawnShockwaveRing(originCF * CFrame.new(0, 1.5, -4.4) * CFrame.Angles(0, math.rad(90), math.rad(90)), 1.4, 9.8, 0.95, AM_BLACK, 0.34)
		AnimeVFX.SpawnGroundCrater(slamPos - Vector3.new(0, 0.8, 0), 6.8, 12)
		AnimeVFX.SpawnGroundCrack(originCF.Position, originCF.LookVector, 16.0, AM_CRIMSON)
		AnimeVFX.SpawnLightningArcs(slamPos + Vector3.new(0, 1.8, 0), 8, AM_CRIMSON, AM_BLACK, 5.4, 0.18, 0.24)
	end)
end

return AstaVFX
