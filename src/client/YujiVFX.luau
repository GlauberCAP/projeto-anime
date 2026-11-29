--!strict

-- VFX próprios do Yuji Itadori (Jujutsu Kaisen):
-- Energia Amaldiçoada ciano cortante + Fulgor Negro (Black Flash) com raios negros/carmesim,
-- Impact Frames, Afterimages, Trails e zero partículas padrão do Roblox.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local YujiVFX = {}

local CE_CORE = Color3.fromRGB(205, 250, 255)
local CE_CYAN = Color3.fromRGB(45, 195, 255)
local CE_DEEP = Color3.fromRGB(20, 90, 225)
local BF_BLACK = Color3.fromRGB(8, 2, 6)
local BF_CRIMSON = Color3.fromRGB(255, 24, 58)

function YujiVFX.AttachLimbEnergy(character: Model, limbName: string, duration: number, isBlackFlash: boolean?)
	local limb = character:FindFirstChild(limbName) :: BasePart?
	if not limb then
		return
	end

	local bf = isBlackFlash == true
	local colorA = if bf then BF_CRIMSON else CE_CORE
	local colorB = if bf then BF_BLACK else CE_CYAN

	local glow = Instance.new("Part")
	glow.Name = "CursedEnergy_" .. limbName
	glow.Size = if bf then Vector3.new(1.05, 1.05, 1.05) else Vector3.new(0.8, 0.8, 0.8)
	glow.Material = Enum.Material.Neon
	glow.Color = if bf then BF_CRIMSON else CE_CYAN
	glow.Transparency = 0.3
	glow.CanCollide = false
	glow.CanQuery = false
	glow.CanTouch = false
	glow.CastShadow = false
	glow.Massless = true
	glow.CFrame = limb.CFrame
	glow.Parent = character

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = glow

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = glow
	weld.Parent = glow

	local light = Instance.new("PointLight")
	light.Color = glow.Color
	light.Range = if bf then 16 else 12
	light.Brightness = 3
	light.Parent = glow

	AnimeVFX.AttachLimbTrail(character, limbName, colorA, if bf then BF_CRIMSON else CE_DEEP, duration, if bf then 1.2 else 0.9)

	task.spawn(function()
		local start = os.clock()
		while (os.clock() - start) < duration and character.Parent and limb.Parent do
			AnimeVFX.SpawnLightningArcs(limb.Position, if bf then 2 else 1, colorA, colorB, if bf then 2.4 else 1.5, 0.12, 0.14)
			AnimeVFX.SpawnSparkShards(limb.Position, 2, colorA, colorB, 14, 0.4, 0)
			task.wait(0.065)
		end
		if glow.Parent then
			TweenService:Create(glow, TweenInfo.new(0.16), { Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1 }):Play()
			Debris:AddItem(glow, 0.18)
		end
	end)
end

function YujiVFX.SpawnM1Energy(character: Model, comboStep: number)
	local limbName = if comboStep == 1
		then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		elseif comboStep == 2 then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
		elseif comboStep == 3 then (if character:FindFirstChild("RightLowerArm") then "RightLowerArm" else "RightHand")
		elseif comboStep == 4 then (if character:FindFirstChild("RightLowerLeg") then "RightLowerLeg" else "RightUpperLeg")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")

	local isFinisher = comboStep >= 5
	AnimeVFX.AttachLimbTrail(character, limbName, CE_CORE, CE_CYAN, if isFinisher then 0.36 else 0.24, if isFinisher then 1.05 else 0.75)

	local limb = character:FindFirstChild(limbName) :: BasePart?
	if limb then
		AnimeVFX.SpawnLightningArcs(limb.Position, if isFinisher then 3 else 1, CE_CORE, CE_CYAN, if isFinisher then 2.2 else 1.3, 0.10, 0.14)
	end
end

function YujiVFX.SpawnSlashVFX(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local isFinisher = comboStep >= 5
	local tilt = if comboStep == 1
		then CFrame.Angles(0, 0, math.rad(10))
		elseif comboStep == 2 then CFrame.Angles(0, 0, math.rad(-14))
		elseif comboStep == 3 then CFrame.Angles(0, 0, math.rad(16))
		elseif comboStep == 4 then CFrame.Angles(0, 0, math.rad(-75))
		else CFrame.identity

	local cf = root.CFrame * CFrame.new(0, if comboStep == 2 then 0.45 else 0.25, -2.4) * tilt
	if isFinisher then
		AnimeVFX.SpawnShockwaveRing(cf * CFrame.Angles(math.rad(90), 0, 0), 0.9, 5.4, 0.75, CE_CYAN, 0.26)
		AnimeVFX.SpawnSparkShards(cf.Position, 12, CE_CORE, CE_CYAN, 28, 0.75, 0.08)
		AnimeVFX.SpawnLightningArcs(cf.Position, 4, CE_CORE, CE_CYAN, 3.0, 0.13, 0.18)
	else
		AnimeVFX.SpawnCrescentSlash(cf, 1.3, 3.8, 165, 0.54, CE_CORE, CE_CYAN, 0.20, if comboStep == 2 then 40 else -28)
		AnimeVFX.SpawnSparkShards(cf.Position, 5, CE_CORE, CE_DEEP, 20, 0.45, 0.08)
	end
end

function YujiVFX.SpawnDashTrail(character: Model, duration: number, isBlackFlash: boolean?)
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end

	local bf = isBlackFlash == true
	local mainColor = if bf then BF_CRIMSON else CE_CYAN
	local altColor = if bf then BF_BLACK else CE_CORE
	AnimeVFX.FlashSpeedLines(mainColor, duration, if bf then 0.8 else 0.55)

	task.spawn(function()
		local start = os.clock()
		local idx = 0
		while (os.clock() - start) < duration and character.Parent do
			if idx % 2 == 0 then
				AnimeVFX.SpawnAfterimage(character, if bf then BF_CRIMSON else CE_CYAN, 0.22)
			end
			AnimeVFX.SpawnLightningArcs(torso.Position, if bf then 3 else 2, mainColor, altColor, 2.4, 0.12, 0.14)
			AnimeVFX.SpawnSparkShards(torso.Position, 3, CE_CORE, mainColor, 24, 0.5, 0)
			idx += 1
			task.wait(0.038)
		end
	end)
end

function YujiVFX.SpawnDivergentChargeOnTarget(target: Model, duration: number)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end

	AnimeVFX.FlashCharacterRim(target, CE_CYAN, duration)

	task.spawn(function()
		local start = os.clock()
		while (os.clock() - start) < duration and target.Parent do
			AnimeVFX.SpawnLightningArcs(torso.Position, 2, CE_CORE, CE_CYAN, 2.2, 0.13, 0.12)
			AnimeVFX.SpawnSparkShards(torso.Position, 2, CE_CORE, CE_CYAN, 10, 0.4, 0.1)
			task.wait(0.06)
		end
	end)
end

function YujiVFX.SpawnDivergentEchoBurst(target: Model)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end

	local pos = torso.Position
	AnimeVFX.PlayImpactFrame(Color3.fromRGB(125, 235, 255), 0.055, false)
	AnimeVFX.FlashCharacterRim(target, CE_CORE, 0.32)
	AnimeVFX.SpawnCelBurst(pos, 2.2, 12.5, CE_CORE, CE_CYAN, 0.32, 18)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(pos), 1.4, 13.0, 1.0, CE_CYAN, 0.30)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(pos) * CFrame.Angles(math.rad(35), math.rad(25), 0), 1.2, 10.5, 0.85, CE_CORE, 0.28)
	AnimeVFX.SpawnLightningArcs(pos, 8, CE_CORE, CE_CYAN, 5.2, 0.18, 0.26)
	AnimeVFX.SpawnGroundCrater(pos, 5.0, 8)
	AnimeVFX.SpawnGroundCrack(pos, torso.CFrame.LookVector, 10.5, CE_CYAN)
end

function YujiVFX.SpawnManjiKickArc(character: Model)
	local foot = (character:FindFirstChild("RightFoot") or character:FindFirstChild("RightLowerLeg")) :: BasePart?
	if foot then
		YujiVFX.AttachLimbEnergy(character, foot.Name, 0.65, false)
	end

	task.delay(0.24, function()
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if character.Parent and root then
			AnimeVFX.SpawnGroundCrater(root.Position, 3.6, 6)
			AnimeVFX.SpawnAfterimage(character, CE_CYAN, 0.22)
		end
	end)

	task.delay(0.35, function()
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not character.Parent or not root then
			return
		end

		local arcCF = root.CFrame * CFrame.new(0, 0.8, -2.5) * CFrame.Angles(math.rad(-22), 0, math.rad(26))
		AnimeVFX.SpawnCrescentSlash(arcCF, 2.2, 7.2, 240, 1.15, CE_CORE, CE_CYAN, 0.30, 85)
		AnimeVFX.SpawnShockwaveRing(arcCF * CFrame.Angles(math.rad(90), 0, 0), 1.6, 8.8, 0.9, CE_CYAN, 0.28)
		AnimeVFX.SpawnSparkShards((root.CFrame * CFrame.new(0, 1.0, -4.0)).Position, 14, CE_CORE, CE_CYAN, 34, 0.7, 0.2)
		AnimeVFX.SpawnLightningArcs((root.CFrame * CFrame.new(0, 1.0, -4.0)).Position, 5, CE_CORE, CE_CYAN, 4.0, 0.15, 0.22)
	end)
end

function YujiVFX.SpawnCursedRushCutscene(attacker: Model, target: Model, originCF: CFrame, finisherTime: number)
	local leftHand = if attacker:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm"
	local rightHand = if attacker:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
	YujiVFX.AttachLimbEnergy(attacker, leftHand, 0.52, false)
	YujiVFX.AttachLimbEnergy(attacker, rightHand, finisherTime + 0.15, false)

	task.delay(0.34, function()
		if target.Parent then
			local pPos = (originCF * CFrame.new(0, 0.4, -2.35)).Position
			AnimeVFX.FlashCharacterRim(target, CE_CYAN, 0.18)
			AnimeVFX.SpawnCelBurst(pPos, 1.4, 6.8, CE_CORE, CE_CYAN, 0.24, 14)
			AnimeVFX.SpawnShockwaveRing(originCF * CFrame.new(0, 0.4, -2.35) * CFrame.Angles(math.rad(90), 0, 0), 0.9, 6.2, 0.65, CE_CYAN, 0.22)
			AnimeVFX.SpawnSparkShards(pPos, 8, CE_CORE, CE_CYAN, 26, 0.45, 0.1)
		end
	end)

	task.delay(0.72, function()
		if target.Parent then
			local pPos = (originCF * CFrame.new(0, 0.35, -2.65)).Position
			AnimeVFX.FlashCharacterRim(target, CE_CORE, 0.20)
			AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 0.5, -2.65) * CFrame.Angles(0, 0, math.rad(-14)), 1.4, 5.8, 175, 0.8, CE_CORE, CE_CYAN, 0.24, 35)
			AnimeVFX.SpawnLightningArcs(pPos, 6, CE_CORE, CE_CYAN, 3.6, 0.14, 0.20)
			AnimeVFX.SpawnSparkShards(pPos, 10, CE_CORE, CE_CYAN, 30, 0.5, 0.12)
		end
	end)

	task.delay(finisherTime, function()
		local slamPos = (originCF * CFrame.new(0, 0.2, -2.85)).Position
		AnimeVFX.PlayImpactFrame(Color3.fromRGB(115, 225, 255), 0.065, false)
		AnimeVFX.SpawnCelBurst(slamPos + Vector3.new(0, 0.5, 0), 2.8, 15.0, CE_CORE, CE_CYAN, 0.34, 24)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos) * CFrame.Angles(math.rad(90), 0, 0), 1.8, 16.0, 1.2, CE_CYAN, 0.36)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos - Vector3.new(0, 1.5, 0)), 2.0, 14.0, 1.0, CE_CORE, 0.32)
		AnimeVFX.SpawnLightningArcs(slamPos, 9, CE_CORE, CE_CYAN, 6.0, 0.18, 0.28)
		AnimeVFX.SpawnGroundCrater(slamPos - Vector3.new(0, 1.8, 0), 6.2, 10)
	end)
end

function YujiVFX.SpawnBlackFlashTimingRing(character: Model, duration: number)
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not hand then
		return
	end

	-- Anel contraindo para o punho indicando a janela exata do Fulgor Negro
	AnimeVFX.SpawnShockwaveRing(hand.CFrame * CFrame.Angles(math.rad(90), 0, 0), 4.6, 0.4, 0.65, BF_CRIMSON, duration)
	AnimeVFX.SpawnLightningArcs(hand.Position, 4, BF_CRIMSON, BF_BLACK, 2.8, 0.12, duration)
end

function YujiVFX.SpawnBlackFlashBurst(target: Model, isCrit: boolean)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end

	local pos = torso.Position
	local scale = if isCrit then 1.35 else 1.0

	-- Impact Frame de alto contraste preto e vermelho carmesim (assinatura do Black Flash no anime)
	AnimeVFX.PlayImpactFrame(Color3.fromRGB(255, 45, 75), if isCrit then 0.085 else 0.06, true)
	AnimeVFX.FlashCharacterRim(target, BF_CRIMSON, 0.45)

	-- Núcleo negro absoluto + borda carmesim distorcida
	AnimeVFX.SpawnCelBurst(pos, 3.0 * scale, 18.0 * scale, BF_BLACK, BF_CRIMSON, 0.44, if isCrit then 26 else 18)

	-- 3 anéis de choque em ângulos cruzados
	for r = 1, 3 do
		local rot = if r == 1
			then CFrame.Angles(math.rad(90), 0, 0)
			elseif r == 2 then CFrame.Angles(math.rad(38), math.rad(30), 0)
			else CFrame.Angles(math.rad(-42), math.rad(-25), 0)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(pos) * rot, 2.0 * scale, 16.0 * scale, 1.3 * scale, if r % 2 == 0 then BF_BLACK else BF_CRIMSON, 0.40)
	end

	-- Raios negros e carmesim rasgando o espaço
	AnimeVFX.SpawnLightningArcs(pos, if isCrit then 18 else 12, BF_CRIMSON, BF_BLACK, 10.5 * scale, 0.30 * scale, 0.42)
	AnimeVFX.SpawnGroundCrater(pos, 7.0 * scale, if isCrit then 12 else 8)
	AnimeVFX.SpawnGroundCrack(pos, torso.CFrame.LookVector, 14.0 * scale, BF_CRIMSON)
	AnimeVFX.SpawnDustBurst(pos - Vector3.new(0, 1.5, 0), Color3.fromRGB(45, 20, 26), if isCrit then 8 else 5)
end

return YujiVFX
