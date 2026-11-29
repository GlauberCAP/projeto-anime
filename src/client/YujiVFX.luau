--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local YujiVFX = {}

local function createCursedEmitter(parent: Instance, rate: number, isBlackFlash: boolean): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	if isBlackFlash then
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 35, 70)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(20, 5, 10)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 10, 30)),
		})
	else
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(165, 245, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(40, 180, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(15, 70, 190)),
		})
	end
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.4, 1.15),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.2, 0.38)
	emitter.Speed = NumberRange.new(3, 8)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.LightEmission = if isBlackFlash then 0.65 else 1
	emitter.Rate = rate
	emitter.Parent = parent
	return emitter
end

function YujiVFX.AttachLimbEnergy(character: Model, limbName: string, duration: number, isBlackFlash: boolean?)
	local limb = character:FindFirstChild(limbName) :: BasePart?
	if not limb then
		return
	end

	local bf = isBlackFlash == true
	local glow = Instance.new("Part")
	glow.Name = "CursedEnergy_" .. limbName
	glow.Shape = Enum.PartType.Ball
	glow.Size = if bf then Vector3.new(1.25, 1.25, 1.25) else Vector3.new(1.0, 1.0, 1.0)
	glow.Material = Enum.Material.Neon
	glow.Color = if bf then Color3.fromRGB(220, 20, 50) else Color3.fromRGB(45, 195, 255)
	glow.Transparency = 0.28
	glow.CanCollide = false
	glow.Massless = true
	glow.CFrame = limb.CFrame
	glow.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = glow
	weld.Parent = glow

	local light = Instance.new("PointLight")
	light.Color = glow.Color
	light.Range = 12
	light.Brightness = 2.6
	light.Parent = glow

	local emitter = createCursedEmitter(glow, if bf then 110 else 85, bf)

	task.delay(duration, function()
		emitter.Enabled = false
		if glow.Parent then
			TweenService:Create(
				glow,
				TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 }
			):Play()
			Debris:AddItem(glow, 0.24)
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

	local limb = character:FindFirstChild(limbName) :: BasePart?
	if not limb then
		return
	end

	local isFinisher = comboStep >= 5
	local aura = Instance.new("Part")
	aura.Shape = Enum.PartType.Ball
	aura.Size = if isFinisher then Vector3.new(0.9, 0.9, 0.9) else Vector3.new(0.55, 0.55, 0.55)
	aura.Material = Enum.Material.Neon
	aura.Color = if isFinisher then Color3.fromRGB(95, 225, 255) else Color3.fromRGB(45, 185, 255)
	aura.Transparency = 0.4
	aura.CanCollide = false
	aura.Massless = true
	aura.CFrame = limb.CFrame
	aura.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = aura
	weld.Parent = aura

	TweenService:Create(
		aura,
		TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = aura.Size * 1.45, Transparency = 1 }
	):Play()
	Debris:AddItem(aura, 0.28)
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

	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.08, 1.5, 1.5)
	ring.Material = Enum.Material.Neon
	ring.Color = if isFinisher then Color3.fromRGB(120, 235, 255) else Color3.fromRGB(45, 185, 255)
	ring.Transparency = 0.55
	ring.Anchored = true
	ring.CanCollide = false
	ring.CFrame = root.CFrame * CFrame.new(0, if comboStep == 2 then 0.5 else 0.2, -2.6) * tilt * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	local targetSize = if isFinisher then Vector3.new(0.06, 6.4, 6.4) else Vector3.new(0.05, 4.0, 4.0)
	TweenService:Create(
		ring,
		TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = targetSize,
			Transparency = 1,
			CFrame = ring.CFrame * CFrame.new(0, 0, -1.0),
		}
	):Play()

	Debris:AddItem(ring, 0.26)
end

function YujiVFX.SpawnDashTrail(character: Model, duration: number, isBlackFlash: boolean?)
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end

	local bf = isBlackFlash == true
	local emitter = createCursedEmitter(torso, if bf then 160 else 120, bf)
	emitter.Name = "YujiDashAura"
	emitter:Emit(16)

	task.spawn(function()
		local start = os.clock()
		while (os.clock() - start) < duration and character.Parent do
			local spark = Instance.new("Part")
			spark.Shape = Enum.PartType.Ball
			spark.Size = Vector3.new(1.1, 1.1, 1.1)
			spark.Material = Enum.Material.Neon
			spark.Color = if bf then Color3.fromRGB(255, 25, 55) else Color3.fromRGB(55, 200, 255)
			spark.Transparency = 0.35
			spark.Anchored = true
			spark.CanCollide = false
			spark.CFrame = torso.CFrame * CFrame.new((math.random() - 0.5) * 2.4, (math.random() - 0.5) * 2.0, (math.random() - 0.5) * 1.8)
			spark.Parent = Workspace

			TweenService:Create(
				spark,
				TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 }
			):Play()
			Debris:AddItem(spark, 0.22)
			task.wait(0.035)
		end
		if emitter.Parent then
			emitter.Enabled = false
			Debris:AddItem(emitter, 0.5)
		end
	end)
end

function YujiVFX.SpawnDivergentChargeOnTarget(target: Model, duration: number)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end

	local pulse = Instance.new("Part")
	pulse.Shape = Enum.PartType.Ball
	pulse.Size = Vector3.new(1.8, 1.8, 1.8)
	pulse.Material = Enum.Material.Neon
	pulse.Color = Color3.fromRGB(55, 205, 255)
	pulse.Transparency = 0.45
	pulse.CanCollide = false
	pulse.Massless = true
	pulse.CFrame = torso.CFrame
	pulse.Parent = target

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = pulse
	weld.Parent = pulse

	local em = createCursedEmitter(pulse, 120, false)
	TweenService:Create(
		pulse,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Size = Vector3.new(3.2, 3.2, 3.2), Transparency = 0.2 }
	):Play()

	task.delay(duration, function()
		em.Enabled = false
		Debris:AddItem(pulse, 0.25)
	end)
end

function YujiVFX.SpawnDivergentEchoBurst(target: Model)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end

	local pos = torso.Position
	local burst = Instance.new("Part")
	burst.Shape = Enum.PartType.Ball
	burst.Size = Vector3.new(2.5, 2.5, 2.5)
	burst.Material = Enum.Material.Neon
	burst.Color = Color3.fromRGB(115, 235, 255)
	burst.Transparency = 0.15
	burst.Anchored = true
	burst.CanCollide = false
	burst.CFrame = CFrame.new(pos)
	burst.Parent = Workspace
	TweenService:Create(
		burst,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(10.5, 10.5, 10.5), Transparency = 1 }
	):Play()
	Debris:AddItem(burst, 0.3)

	for r = 1, 2 do
		local ring = Instance.new("Part")
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.22, 2.5, 2.5)
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(45, 185, 255)
		ring.Transparency = 0.2
		ring.Anchored = true
		ring.CanCollide = false
		ring.CFrame = CFrame.new(pos) * (if r == 1 then CFrame.Angles(0, 0, math.rad(90)) else CFrame.Angles(math.rad(65), math.rad(25), 0))
		ring.Parent = Workspace
		TweenService:Create(
			ring,
			TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(0.1, 13.5, 13.5), Transparency = 1 }
		):Play()
		Debris:AddItem(ring, 0.34)
	end
end

function YujiVFX.SpawnManjiKickArc(character: Model)
	local foot = (character:FindFirstChild("RightFoot") or character:FindFirstChild("RightLowerLeg")) :: BasePart?
	if foot then
		YujiVFX.AttachLimbEnergy(character, foot.Name, 0.65, false)
	end

	task.delay(0.34, function()
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not character.Parent or not root then
			return
		end

		local arc = Instance.new("Part")
		arc.Shape = Enum.PartType.Cylinder
		arc.Size = Vector3.new(0.26, 3.0, 3.0)
		arc.Material = Enum.Material.Neon
		arc.Color = Color3.fromRGB(115, 235, 255)
		arc.Transparency = 0.22
		arc.Anchored = true
		arc.CanCollide = false
		arc.CFrame = root.CFrame * CFrame.new(0, 0.8, -3.2) * CFrame.Angles(math.rad(-18), 0, math.rad(24))
		arc.Parent = Workspace

		TweenService:Create(
			arc,
			TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(0.14, 12.5, 12.5), Transparency = 1 }
		):Play()
		Debris:AddItem(arc, 0.3)
	end)
end

function YujiVFX.SpawnCursedRushCutscene(attacker: Model, _target: Model, originCF: CFrame, finisherTime: number)
	-- Flash de pegada na gola
	local grabFlash = Instance.new("Part")
	grabFlash.Shape = Enum.PartType.Cylinder
	grabFlash.Size = Vector3.new(0.16, 2.2, 2.2)
	grabFlash.Material = Enum.Material.Neon
	grabFlash.Color = Color3.fromRGB(55, 200, 255)
	grabFlash.Transparency = 0.3
	grabFlash.Anchored = true
	grabFlash.CanCollide = false
	grabFlash.CFrame = originCF * CFrame.new(0, 0.4, -2.5) * CFrame.Angles(0, math.rad(90), 0)
	grabFlash.Parent = Workspace
	TweenService:Create(
		grabFlash,
		TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.08, 6.2, 6.2), Transparency = 1 }
	):Play()
	Debris:AddItem(grabFlash, 0.26)

	local rightHand = if attacker:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
	YujiVFX.AttachLimbEnergy(attacker, rightHand, finisherTime + 0.1, false)

	-- Impacto final do esmagamento no chão
	task.delay(finisherTime, function()
		local slamPos = (originCF * CFrame.new(0, -1.8, -3.95)).Position
		local shock = Instance.new("Part")
		shock.Shape = Enum.PartType.Cylinder
		shock.Size = Vector3.new(0.32, 3.5, 3.5)
		shock.Material = Enum.Material.Neon
		shock.Color = Color3.fromRGB(70, 215, 255)
		shock.Transparency = 0.18
		shock.Anchored = true
		shock.CanCollide = false
		shock.CFrame = CFrame.new(slamPos) * CFrame.Angles(0, 0, math.rad(90))
		shock.Parent = Workspace
		TweenService:Create(
			shock,
			TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(0.15, 18.0, 18.0), Transparency = 1 }
		):Play()
		Debris:AddItem(shock, 0.4)

		local dome = Instance.new("Part")
		dome.Shape = Enum.PartType.Ball
		dome.Size = Vector3.new(3.0, 3.0, 3.0)
		dome.Material = Enum.Material.Neon
		dome.Color = Color3.fromRGB(165, 245, 255)
		dome.Transparency = 0.25
		dome.Anchored = true
		dome.CanCollide = false
		dome.CFrame = CFrame.new(slamPos + Vector3.new(0, 1.2, 0))
		dome.Parent = Workspace
		TweenService:Create(
			dome,
			TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(12.5, 12.5, 12.5), Transparency = 1 }
		):Play()
		Debris:AddItem(dome, 0.34)
	end)
end

function YujiVFX.SpawnBlackFlashTimingRing(character: Model, duration: number)
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not hand then
		return
	end

	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.16, 6.2, 6.2)
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 30, 65)
	ring.Transparency = 0.2
	ring.Anchored = true
	ring.CanCollide = false
	ring.Parent = Workspace

	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - start
		if elapsed >= duration or not hand.Parent or not ring.Parent then
			conn:Disconnect()
			ring:Destroy()
			return
		end
		local t = elapsed / duration
		local size = 6.2 * (1 - t * 0.8)
		ring.Size = Vector3.new(0.14, size, size)
		ring.CFrame = hand.CFrame * CFrame.Angles(0, math.rad(90), 0)
	end)
end

function YujiVFX.SpawnBlackFlashBurst(target: Model, isCrit: boolean)
	local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end

	local pos = torso.Position
	local scale = if isCrit then 1.35 else 1.0

	-- Núcleo negro absoluto + aura vermelho-carmesim (assinatura do Fulgor Negro)
	local blackCore = Instance.new("Part")
	blackCore.Shape = Enum.PartType.Ball
	blackCore.Size = Vector3.new(3.2, 3.2, 3.2) * scale
	blackCore.Material = Enum.Material.SmoothPlastic
	blackCore.Color = Color3.fromRGB(5, 2, 4)
	blackCore.Transparency = 0
	blackCore.Anchored = true
	blackCore.CanCollide = false
	blackCore.CFrame = CFrame.new(pos)
	blackCore.Parent = Workspace
	TweenService:Create(
		blackCore,
		TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(16, 16, 16) * scale, Transparency = 1 }
	):Play()
	Debris:AddItem(blackCore, 0.44)

	local crimsonHalo = Instance.new("Part")
	crimsonHalo.Shape = Enum.PartType.Ball
	crimsonHalo.Size = Vector3.new(4.2, 4.2, 4.2) * scale
	crimsonHalo.Material = Enum.Material.Neon
	crimsonHalo.Color = Color3.fromRGB(255, 20, 55)
	crimsonHalo.Transparency = 0.25
	crimsonHalo.Anchored = true
	crimsonHalo.CanCollide = false
	crimsonHalo.CFrame = CFrame.new(pos)
	crimsonHalo.Parent = Workspace
	TweenService:Create(
		crimsonHalo,
		TweenInfo.new(0.46, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(23, 23, 23) * scale, Transparency = 1 }
	):Play()
	Debris:AddItem(crimsonHalo, 0.48)

	for r = 1, 2 do
		local ring = Instance.new("Part")
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.28, 4.0, 4.0) * scale
		ring.Material = Enum.Material.Neon
		ring.Color = if r == 1 then Color3.fromRGB(255, 25, 60) else Color3.fromRGB(15, 5, 10)
		ring.Transparency = 0.15
		ring.Anchored = true
		ring.CanCollide = false
		ring.CFrame = CFrame.new(pos) * CFrame.Angles(math.rad(r * 45), math.rad(r * 35), math.rad(90))
		ring.Parent = Workspace
		TweenService:Create(
			ring,
			TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(0.14, 24, 24) * scale, Transparency = 1 }
		):Play()
		Debris:AddItem(ring, 0.47)
	end

	-- Raios negros e carmesim em zigue-zague rasgando o espaço ao redor do impacto
	local boltCount = if isCrit then 14 else 9
	for b = 1, boltCount do
		local dir = Vector3.new(math.random() - 0.5, (math.random() - 0.3) * 0.8, math.random() - 0.5).Unit
		local p0 = pos + dir * 1.5
		for seg = 1, 3 do
			local jitter = Vector3.new((math.random() - 0.5) * 3.5, (math.random() - 0.5) * 3.5, (math.random() - 0.5) * 3.5)
			local p1 = p0 + dir * (4.2 * scale) + jitter
			local delta = p1 - p0
			local len = delta.Magnitude
			local bolt = Instance.new("Part")
			bolt.Shape = Enum.PartType.Block
			bolt.Size = Vector3.new(0.35 * scale, 0.35 * scale, len)
			bolt.Material = if seg % 2 == 0 then Enum.Material.SmoothPlastic else Enum.Material.Neon
			bolt.Color = if seg % 2 == 0 then Color3.fromRGB(10, 4, 8) else Color3.fromRGB(255, 20, 55)
			bolt.Transparency = 0.05
			bolt.Anchored = true
			bolt.CanCollide = false
			bolt.CFrame = CFrame.lookAt((p0 + p1) * 0.5, p1)
			bolt.Parent = Workspace
			TweenService:Create(
				bolt,
				TweenInfo.new(0.32 + seg * 0.04, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.new(0.05, 0.05, len * 1.15), Transparency = 1 }
			):Play()
			Debris:AddItem(bolt, 0.46)
			p0 = p1
		end
	end
end

return YujiVFX
