--!strict

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local AnimationPacks = require(Shared:WaitForChild("AnimationPacks"))
local CharactersFolder = Shared:WaitForChild("Characters")
local NatsuConfig = require(CharactersFolder:WaitForChild("Natsu"))

local R15Animator = {}

local JOINT_SPECS = {
	{ Key = "Root", Part = "LowerTorso", Motor = "Root" },
	{ Key = "Waist", Part = "UpperTorso", Motor = "Waist" },
	{ Key = "Neck", Part = "Head", Motor = "Neck" },
	{ Key = "RightShoulder", Part = "RightUpperArm", Motor = "RightShoulder" },
	{ Key = "RightElbow", Part = "RightLowerArm", Motor = "RightElbow" },
	{ Key = "RightWrist", Part = "RightHand", Motor = "RightWrist" },
	{ Key = "LeftShoulder", Part = "LeftUpperArm", Motor = "LeftShoulder" },
	{ Key = "LeftElbow", Part = "LeftLowerArm", Motor = "LeftElbow" },
	{ Key = "LeftWrist", Part = "LeftHand", Motor = "LeftWrist" },
	{ Key = "RightHip", Part = "RightUpperLeg", Motor = "RightHip" },
	{ Key = "RightKnee", Part = "RightLowerLeg", Motor = "RightKnee" },
	{ Key = "RightAnkle", Part = "RightFoot", Motor = "RightAnkle" },
	{ Key = "LeftHip", Part = "LeftUpperLeg", Motor = "LeftHip" },
	{ Key = "LeftKnee", Part = "LeftLowerLeg", Motor = "LeftKnee" },
	{ Key = "LeftAnkle", Part = "LeftFoot", Motor = "LeftAnkle" },
}

type JointInstance = Instance

type TrackedRig = {
	Character: Model,
	Humanoid: Humanoid,
	RootPart: BasePart,
	Animator: Animator?,
	Joints: { [string]: JointInstance },
	JointCount: number,
	LastPose: { [string]: CFrame },
	ActionStartPose: { [string]: CFrame }?,
	Tracks: { [string]: AnimationTrack },
	ActionName: string?,
	ActionEnd: number,
	ActionDuration: number,
	HitstopEnd: number,
	HitstopFreezeAt: number,
	ComboStep: number,
	DashDirection: string,
	DoubleJumpDirection: string,
	SkillId: string,
	SkillWindup: number,
	SkillStopped: boolean,
	GuardBrokenEnd: number,
	RunningSound: Sound?,
	DefaultRunningVolume: number,
	LoggedCount: boolean,
}

local rigs: { [Model]: TrackedRig } = {}

local function isAnimJoint(inst: Instance?): boolean
	return inst ~= nil and (inst:IsA("AnimationConstraint") or inst:IsA("Motor6D"))
end

local function getPackForCharacter(character: Model): any
	local charId = (character:GetAttribute("CharacterId") :: string?) or "Natsu"
	local configModule = CharactersFolder:FindFirstChild(charId)
	if configModule and configModule:IsA("ModuleScript") then
		local config = require(configModule) :: any
		if config and config.AnimationPack and AnimationPacks[config.AnimationPack] then
			return AnimationPacks[config.AnimationPack]
		end
	end
	return AnimationPacks.BrawlerBase
end

local function refreshJoints(rig: TrackedRig)
	local count = 0
	for _, spec in JOINT_SPECS do
		local existing = rig.Joints[spec.Key]
		if existing and existing.Parent then
			count += 1
			continue
		end

		local part = rig.Character:FindFirstChild(spec.Part)
		local joint: Instance? = if part then part:FindFirstChild(spec.Motor) else nil
		if not isAnimJoint(joint) and part then
			joint = part:FindFirstChildWhichIsA("AnimationConstraint") or part:FindFirstChildOfClass("Motor6D")
		end
		if not isAnimJoint(joint) then
			local found = rig.Character:FindFirstChild(spec.Motor, true)
			if isAnimJoint(found) then
				joint = found
			end
		end

		if isAnimJoint(joint) then
			rig.Joints[spec.Key] = joint :: JointInstance
			count += 1
		end
	end
	rig.JointCount = count

	if not rig.LoggedCount and count > 0 then
		rig.LoggedCount = true
		local sample = rig.Joints.Waist or rig.Joints.RightShoulder
		local kind = if sample then sample.ClassName else "Unknown"
		print(("[R15Animator] %s vinculado (%d/15 juntas, tipo: %s)"):format(rig.Character.Name, count, kind))
	end
end

local function spawnSlashVFX(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	local tilt = if comboStep == 1
		then CFrame.Angles(0, 0, math.rad(-14))
		elseif comboStep == 2 then CFrame.Angles(0, 0, math.rad(14))
		elseif comboStep == 3 then CFrame.Angles(0, 0, math.rad(-75))
		elseif comboStep == 4 then CFrame.Angles(0, 0, math.rad(20))
		else CFrame.identity

	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.08, 1.5, 1.5)
	ring.Material = Enum.Material.Neon
	ring.Color = if isFinisher then Color3.fromRGB(255, 70, 15) else Color3.fromRGB(255, 145, 40)
	ring.Transparency = 0.62
	ring.Anchored = true
	ring.CanCollide = false
	ring.CFrame = root.CFrame * CFrame.new(0, if comboStep == 4 then -0.4 else 0.25, -2.6) * tilt * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	local targetSize = if isFinisher then Vector3.new(0.06, 6.2, 6.2) else Vector3.new(0.05, 3.8, 3.8)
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

local function spawnFistFlame(character: Model, limbName: string, isFinisher: boolean)
	local limb = character:FindFirstChild(limbName) :: BasePart?
	if not limb then
		return
	end

	local flame = Instance.new("Part")
	flame.Shape = Enum.PartType.Ball
	flame.Size = if isFinisher then Vector3.new(0.75, 0.75, 0.75) else Vector3.new(0.45, 0.45, 0.45)
	flame.Material = Enum.Material.Neon
	flame.Color = if isFinisher then Color3.fromRGB(255, 75, 15) else Color3.fromRGB(255, 130, 30)
	flame.Transparency = 0.55
	flame.CanCollide = false
	flame.Massless = true
	flame.CFrame = limb.CFrame
	flame.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = flame
	weld.Parent = flame

	TweenService:Create(
		flame,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = flame.Size * 1.3, Transparency = 1 }
	):Play()

	Debris:AddItem(flame, 0.3)
end

local function spawnDoubleJumpVFX(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.12, 1.8, 1.8)
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 195, 110)
	ring.Transparency = 0.45
	ring.Anchored = true
	ring.CanCollide = false
	ring.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	TweenService:Create(
		ring,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Size = Vector3.new(0.05, 6.2, 6.2),
			Transparency = 1,
		}
	):Play()

	Debris:AddItem(ring, 0.3)
end

local function playDoubleJumpSound(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local nativeJump = root:FindFirstChild("Jumping")
	if nativeJump and nativeJump:IsA("Sound") then
		nativeJump:Play()
		return
	end

	local jump = Instance.new("Sound")
	jump.Name = "DoubleJumpSFX"
	jump.SoundId = Constants.Sounds.DoubleJump
	jump.Volume = 0.65
	jump.PlaybackSpeed = 1
	jump.RollOffMaxDistance = 80
	jump.Parent = root
	jump:Play()
	Debris:AddItem(jump, 1.0)
end

local function spawnRoarFlamethrowerVFX(character: Model, windup: number, duration: number)
	task.spawn(function()
		local head = character:FindFirstChild("Head") :: BasePart?
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not head and not root then
			return
		end

		-- Brilho inicial na boca enquanto puxa o ar
		local charge = Instance.new("Part")
		charge.Shape = Enum.PartType.Ball
		charge.Size = Vector3.new(0.6, 0.6, 0.6)
		charge.Material = Enum.Material.Neon
		charge.Color = Color3.fromRGB(255, 190, 60)
		charge.Transparency = 0.25
		charge.CanCollide = false
		charge.Massless = true
		local anchor = head or root :: BasePart
		charge.CFrame = anchor.CFrame * CFrame.new(0, -0.1, -0.65)
		charge.Parent = character

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = anchor
		weld.Part1 = charge
		weld.Parent = charge

		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 140, 35)
		light.Range = 14
		light.Brightness = 3
		light.Parent = charge

		TweenService:Create(
			charge,
			TweenInfo.new(windup, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(2.6, 2.6, 2.6), Transparency = 0.1 }
		):Play()

		task.wait(windup)
		if not character.Parent or (character:GetAttribute("State") :: string?) ~= Constants.States.Attacking then
			charge:Destroy()
			return
		end
		charge:Destroy()

		-- Jato contínuo de lança-chamas abrindo em cone por toda a duração do rugido
		local fireTime = math.max(0.2, duration - windup - 0.22)
		local startClock = os.clock()
		local stepIdx = 0

		while os.clock() - startClock < fireTime do
			local rig = rigs[character]
			if not character.Parent
				or (rig and rig.SkillStopped)
				or (character:GetAttribute("State") :: string?) ~= Constants.States.Attacking
			then
				break
			end

			local currentHead = character:FindFirstChild("Head") :: BasePart?
			local currentRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not currentRoot then
				break
			end

			local mouthCF = if currentHead
				then currentHead.CFrame * CFrame.new(0, -0.1, -0.6)
				else currentRoot.CFrame * CFrame.new(0, 1.35, -0.8)

			local isFreeAim = character:GetAttribute("SkillFreeAim") == true
			local aimDir: Vector3
			if isFreeAim then
				aimDir = currentRoot.CFrame.LookVector.Unit
			else
				local flat = Vector3.new(currentRoot.CFrame.LookVector.X, 0, currentRoot.CFrame.LookVector.Z)
				aimDir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
			end

			local origin = mouthCF.Position
			local safeUp = if math.abs(aimDir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
			local aimCF = CFrame.lookAt(origin, origin + aimDir, safeUp)
			local spreadX = (math.random() - 0.5) * 21.0
			local spreadY = (math.random() - 0.5) * (if isFreeAim then 17.0 else 9.0)
			local travelDist = 44 + math.random() * 8
			local targetPos = origin + aimDir * travelDist + aimCF.RightVector * spreadX + aimCF.UpVector * spreadY

			-- Bola de fogo gigante (escala dobrada) formando o cone do lança-chamas
			local puff = Instance.new("Part")
			puff.Shape = Enum.PartType.Ball
			puff.Size = Vector3.new(2.2, 2.2, 2.2)
			puff.Material = Enum.Material.Neon
			puff.Color = if stepIdx % 2 == 0
				then Color3.fromRGB(255, 200, 65)
				else Color3.fromRGB(255, 95, 20)
			puff.Transparency = 0.2
			puff.Anchored = true
			puff.CanCollide = false
			puff.CFrame = CFrame.new(origin)
			puff.Parent = Workspace

			local endScale = 9.2 + math.random() * 4.8
			local life = 0.42 + math.random() * 0.1
			TweenService:Create(
				puff,
				TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{
					CFrame = CFrame.new(targetPos),
					Size = Vector3.new(endScale, endScale, endScale),
					Color = Color3.fromRGB(220, 45, 10),
					Transparency = 1,
				}
			):Play()
			Debris:AddItem(puff, life + 0.02)

			-- Anel de fogo expandindo ao longo do cone a cada 3 ticks
			if stepIdx % 3 == 0 then
				local ring = Instance.new("Part")
				ring.Shape = Enum.PartType.Cylinder
				ring.Size = Vector3.new(0.3, 4.4, 4.4)
				ring.Material = Enum.Material.Neon
				ring.Color = Color3.fromRGB(255, 130, 30)
				ring.Transparency = 0.45
				ring.Anchored = true
				ring.CanCollide = false
				ring.CFrame = CFrame.lookAt(origin + aimDir * 2.5, origin + aimDir * 12, safeUp)
					* CFrame.Angles(0, math.rad(90), 0)
				ring.Parent = Workspace

				TweenService:Create(
					ring,
					TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{
						CFrame = CFrame.lookAt(origin + aimDir * 42, origin + aimDir * 52, safeUp)
							* CFrame.Angles(0, math.rad(90), 0),
						Size = Vector3.new(0.22, 26.0, 26.0),
						Transparency = 1,
					}
				):Play()
				Debris:AddItem(ring, 0.47)
			end

			stepIdx += 1
			task.wait(0.03)
		end
	end)
end

local function createFireEmitter(parent: Instance, rate: number, speedMin: number, speedMax: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 130)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 125, 25)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 35, 10)),
	})
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.4, 1.4),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(0.25, 0.45)
	emitter.Speed = NumberRange.new(speedMin, speedMax)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.LightEmission = 1
	emitter.Rate = rate
	emitter.Parent = parent
	return emitter
end

local function spawnIronFistHandVFX(character: Model, maxDuration: number)
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	if not hand then
		return
	end

	local glow = Instance.new("Part")
	glow.Name = "IronFistHandFlame"
	glow.Shape = Enum.PartType.Ball
	glow.Size = Vector3.new(1.1, 1.1, 1.1)
	glow.Material = Enum.Material.Neon
	glow.Color = Color3.fromRGB(255, 120, 25)
	glow.Transparency = 0.25
	glow.CanCollide = false
	glow.Massless = true
	glow.CFrame = hand.CFrame
	glow.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = glow
	weld.Parent = glow

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 130, 30)
	light.Range = 12
	light.Brightness = 3
	light.Parent = glow

	local emitter = createFireEmitter(glow, 85, 3, 7)

	task.delay(maxDuration, function()
		emitter.Enabled = false
		if glow.Parent then
			TweenService:Create(
				glow,
				TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 }
			):Play()
			Debris:AddItem(glow, 0.25)
		end
	end)
end

local function spawnIronFistDashVFX(character: Model, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = (character:FindFirstChild("UpperTorso") or root) :: BasePart?
	if not torso or not root then
		return
	end

	local old = torso:FindFirstChild("IronFistDashAura")
	if old then
		old:Destroy()
	end

	-- Partículas de fogo ao redor do jogador durante o dash (a aura-hitbox frontal fica invisível por padrão)
	local emitter = createFireEmitter(torso, 140, 8, 16)
	emitter.Name = "IronFistDashAura"
	emitter:Emit(18)

	task.spawn(function()
		local start = os.clock()
		while (os.clock() - start) < duration do
			local rig = rigs[character]
			if not character.Parent
				or (rig and rig.ActionName == "SkillImpact")
				or (character:GetAttribute("State") :: string?) ~= Constants.States.Attacking
			then
				break
			end
			local spark = Instance.new("Part")
			spark.Shape = Enum.PartType.Ball
			spark.Size = Vector3.new(1.3, 1.3, 1.3)
			spark.Material = Enum.Material.Neon
			spark.Color = Color3.fromRGB(255, 140, 30)
			spark.Transparency = 0.35
			spark.Anchored = true
			spark.CanCollide = false
			spark.CFrame = torso.CFrame * CFrame.new((math.random() - 0.5) * 2.6, (math.random() - 0.5) * 2.2, (math.random() - 0.5) * 2.0)
			spark.Parent = Workspace

			TweenService:Create(
				spark,
				TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1 }
			):Play()
			Debris:AddItem(spark, 0.24)
			task.wait(0.035)
		end
		if emitter.Parent then
			emitter.Enabled = false
			Debris:AddItem(emitter, 0.5)
		end
	end)
end

local function spawnGuardBreakStarsVFX(target: Model, duration: number)
	local head = (target:FindFirstChild("Head") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not head then
		return
	end

	local starParts: { Part } = {}
	local starCount = 4

	for i = 1, starCount do
		local starHolder = Instance.new("Part")
		starHolder.Name = "GuardBreakStar"
		starHolder.Size = Vector3.new(0.2, 0.2, 0.2)
		starHolder.Anchored = true
		starHolder.CanCollide = false
		starHolder.Transparency = 1
		starHolder.Parent = Workspace

		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(32, 32)
		gui.AlwaysOnTop = true
		gui.Adornee = starHolder
		gui.Parent = starHolder

		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "★"
		label.TextColor3 = Color3.fromRGB(255, 225, 65)
		label.TextStrokeColor3 = Color3.fromRGB(40, 20, 0)
		label.TextStrokeTransparency = 0.1
		label.Font = Enum.Font.GothamBlack
		label.TextScaled = true
		label.Parent = gui

		table.insert(starParts, starHolder)
	end

	local startClock = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		if elapsed >= duration or not target.Parent or not head.Parent then
			conn:Disconnect()
			for _, p in starParts do
				p:Destroy()
			end
			return
		end

		local center = head.Position + Vector3.new(0, 1.15, 0)
		local radius = 1.45
		for idx, star in starParts do
			local angle = elapsed * 5.2 + ((idx - 1) * (math.pi * 2 / starCount))
			star.Position = center + Vector3.new(math.cos(angle) * radius, math.sin(elapsed * 8 + idx) * 0.1, math.sin(angle) * radius)
		end
	end)
end

local function spawnEnemyFlameTrailVFX(target: Model)
	local targetTorso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not targetTorso then
		return
	end

	-- Explosão inicial do impacto do punho
	local burst = Instance.new("Part")
	burst.Shape = Enum.PartType.Ball
	burst.Size = Vector3.new(2.2, 2.2, 2.2)
	burst.Material = Enum.Material.Neon
	burst.Color = Color3.fromRGB(255, 120, 25)
	burst.Transparency = 0.2
	burst.Anchored = true
	burst.CanCollide = false
	burst.CFrame = targetTorso.CFrame
	burst.Parent = Workspace
	TweenService:Create(
		burst,
		TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(7.5, 7.5, 7.5), Transparency = 1 }
	):Play()
	Debris:AddItem(burst, 0.3)

	-- Rastro contínuo de chamas atrás do inimigo arremessado
	local emitter = createFireEmitter(targetTorso, 110, 2, 6)
	emitter.Lifetime = NumberRange.new(0.35, 0.6)

	task.spawn(function()
		local start = os.clock()
		while target.Parent and (os.clock() - start) < 0.85 do
			local puff = Instance.new("Part")
			puff.Shape = Enum.PartType.Ball
			puff.Size = Vector3.new(1.8, 1.8, 1.8)
			puff.Material = Enum.Material.Neon
			puff.Color = Color3.fromRGB(255, 100, 20)
			puff.Transparency = 0.3
			puff.Anchored = true
			puff.CanCollide = false
			puff.CFrame = targetTorso.CFrame
			puff.Parent = Workspace

			TweenService:Create(
				puff,
				TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.new(3.2, 3.2, 3.2), Color = Color3.fromRGB(200, 35, 10), Transparency = 1 }
			):Play()
			Debris:AddItem(puff, 0.34)
			task.wait(0.04)
		end
		if emitter.Parent then
			emitter.Enabled = false
			Debris:AddItem(emitter, 0.6)
		end
	end)
end

local function getOrLoadTrack(rig: TrackedRig, key: string, animId: string): AnimationTrack?
	if animId == "" then
		return nil
	end
	if rig.Tracks[key] then
		return rig.Tracks[key]
	end

	local animator = rig.Animator
	if not animator then
		animator = rig.Humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = rig.Humanoid
		end
		rig.Animator = animator
	end

	local anim = Instance.new("Animation")
	anim.AnimationId = animId
	local track = animator:LoadAnimation(anim)
	rig.Tracks[key] = track
	return track
end

function R15Animator.BindCharacter(character: Model)
	if rigs[character] then
		refreshJoints(rigs[character])
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local isR15 = humanoid ~= nil
		and (humanoid.RigType == Enum.HumanoidRigType.R15 or character:FindFirstChild("UpperTorso") ~= nil)
	if not humanoid or not root or not isR15 then
		return
	end

	local animateScript = character:FindFirstChild("Animate")
	if animateScript and animateScript:IsA("LocalScript") then
		animateScript.Enabled = false
	end

	local rig: TrackedRig = {
		Character = character,
		Humanoid = humanoid,
		RootPart = root,
		Animator = humanoid:FindFirstChildOfClass("Animator"),
		Joints = {},
		JointCount = 0,
		LastPose = {},
		ActionStartPose = nil,
		Tracks = {},
		ActionName = nil,
		ActionEnd = 0,
		ActionDuration = 0.48,
		HitstopEnd = 0,
		HitstopFreezeAt = 0,
		ComboStep = 1,
		DashDirection = "Forward",
		DoubleJumpDirection = "Forward",
		SkillId = "",
		SkillWindup = 0.28,
		SkillStopped = false,
		GuardBrokenEnd = 0,
		RunningSound = nil,
		DefaultRunningVolume = 0.65,
		LoggedCount = false,
	}
	refreshJoints(rig)
	rigs[character] = rig

	character.Destroying:Connect(function()
		rigs[character] = nil
	end)
end

function R15Animator.TriggerHitstop(character: Model, duration: number)
	local rig = rigs[character]
	if not rig then
		return
	end
	local now = os.clock()
	rig.HitstopFreezeAt = now
	rig.HitstopEnd = now + duration
	rig.ActionEnd += duration

	for _, track in rig.Tracks do
		if track.IsPlaying then
			track:AdjustSpeed(0.05)
			task.delay(duration, function()
				if track.IsPlaying then
					track:AdjustSpeed(1)
				end
			end)
		end
	end
end

function R15Animator.PlayM1(character: Model, comboStep: number)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	local rightFist = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
	local leftFist = if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm"

	if comboStep == 2 or comboStep == 4 then
		spawnFistFlame(character, leftFist, false)
	else
		spawnFistFlame(character, rightFist, isFinisher)
	end

	local slashDelay = if isFinisher then 0.24 else 0.09
	task.delay(slashDelay, function()
		if character.Parent then
			spawnSlashVFX(character, comboStep)
		end
	end)

	local customId = NatsuConfig.Animations.M1[comboStep] or ""
	local track = getOrLoadTrack(rig, "M1_" .. tostring(comboStep), customId)
	if track then
		track.Priority = Enum.AnimationPriority.Action2
		track:Play(0.05, 1, 1.0)
		return
	end

	local duration = if isFinisher then 0.76 else 0.48
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "M1"
	rig.ComboStep = comboStep
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration
end

function R15Animator.PlayDash(character: Model, direction: string)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local dir = direction or "Forward"
	local duration = if dir == "Back" then 0.52 else 0.44
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "Dash"
	rig.DashDirection = dir
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration
end

function R15Animator.PlayDoubleJump(character: Model, direction: string?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	spawnDoubleJumpVFX(character)
	playDoubleJumpSound(character)
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "DoubleJump"
	rig.DoubleJumpDirection = direction or "Forward"
	rig.ActionDuration = 0.54
	rig.ActionEnd = os.clock() + 0.54
end

function R15Animator.PlaySkill(character: Model, skillId: string, duration: number, windup: number)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	rig.SkillStopped = false
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "Skill"
	rig.SkillId = skillId
	rig.SkillWindup = windup
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration

	if skillId == "Roar" then
		spawnRoarFlamethrowerVFX(character, windup, duration)
	elseif skillId == "IronFist" then
		spawnIronFistHandVFX(character, duration)
	end
end

function R15Animator.PlaySkillDashStart(character: Model, skillId: string, duration: number)
	if skillId == "IronFist" then
		spawnIronFistDashVFX(character, duration)
	end
end

function R15Animator.PlaySkillImpact(character: Model, target: Model?, skillId: string, duration: number, blocked: boolean)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if rig then
		local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
		local oldAura = if torso then torso:FindFirstChild("IronFistDashAura") else nil
		if oldAura and oldAura:IsA("ParticleEmitter") then
			oldAura.Enabled = false
		end

		rig.ActionStartPose = table.clone(rig.LastPose)
		rig.ActionName = "SkillImpact"
		rig.SkillId = skillId
		rig.ActionDuration = duration
		rig.ActionEnd = os.clock() + duration
		R15Animator.TriggerHitstop(character, 0.085)
	end

	if target then
		R15Animator.TriggerHitstop(target, 0.085)
		if skillId == "IronFist" and not blocked then
			spawnEnemyFlameTrailVFX(target)
		end
	end
end

function R15Animator.PlayGuardBreak(character: Model, duration: number)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if rig then
		rig.ActionName = nil
		rig.ActionStartPose = nil
		rig.GuardBrokenEnd = os.clock() + duration
	end
	spawnGuardBreakStarsVFX(character, duration)
end

function R15Animator.StopSkill(character: Model, skillId: string, recovery: number)
	local rig = rigs[character]
	if not rig or rig.ActionName ~= "Skill" or rig.SkillId ~= skillId then
		return
	end

	rig.SkillStopped = true
	local now = os.clock()
	local elapsed = math.max(rig.SkillWindup + 0.14, rig.ActionDuration - (rig.ActionEnd - now))
	local rec = math.max(0.05, recovery)
	rig.ActionDuration = elapsed + rec
	rig.ActionEnd = now + rec
end

local function applyPose(rig: TrackedRig, offsets: { [string]: CFrame }, alpha: number)
	for jointName, joint in rig.Joints do
		if not joint.Parent then
			continue
		end
		local targetOffset = offsets[jointName] or CFrame.identity
		local prevOffset = rig.LastPose[jointName] or CFrame.identity
		local blendedOffset = if alpha >= 1 then targetOffset else prevOffset:Lerp(targetOffset, alpha)
		rig.LastPose[jointName] = blendedOffset
		-- .Transform funciona tanto em AnimationConstraint (Avatar Joint Upgrade) quanto em Motor6D legado
		local animJoint: any = joint
		animJoint.Transform = blendedOffset
	end
end

local function lerpPoseTables(
	a: { [string]: CFrame },
	b: { [string]: CFrame },
	t: number
): { [string]: CFrame }
	local result: { [string]: CFrame } = {}
	for _, spec in JOINT_SPECS do
		local key = spec.Key
		local cfA = a[key] or CFrame.identity
		local cfB = b[key] or CFrame.identity
		result[key] = cfA:Lerp(cfB, t)
	end
	return result
end

local function computeActionOffsets(rig: TrackedRig, now: number): { [string]: CFrame }?
	if not rig.ActionName then
		return nil
	end
	local animClock = now
	if now < rig.HitstopEnd then
		animClock = rig.HitstopFreezeAt
	elseif now >= rig.ActionEnd then
		rig.ActionName = nil
		rig.ActionStartPose = nil
		return nil
	end

	local pack = getPackForCharacter(rig.Character)
	local elapsed = rig.ActionDuration - (rig.ActionEnd - animClock)
	local p = math.clamp(elapsed / rig.ActionDuration, 0, 1)

	if rig.ActionName == "SkillImpact" then
		local impactPose = pack.GetSkillImpactPose(rig.Joints, rig.SkillId)
		local idlePose = pack.Idle(rig.Joints, animClock)
		local startPose = rig.ActionStartPose or idlePose
		if p < 0.22 then
			local t = pack.EaseOutCubic(p / 0.22)
			return lerpPoseTables(startPose, impactPose, t)
		elseif p < 0.72 then
			return impactPose
		else
			local t = pack.EaseInOutSine((p - 0.72) / 0.28)
			return lerpPoseTables(impactPose, idlePose, t)
		end
	end

	if rig.ActionName == "Skill" then
		local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
		if state == Constants.States.Stunned or state == Constants.States.Ragdolled then
			rig.ActionName = nil
			rig.ActionStartPose = nil
			return nil
		end

		local prepPose, channelPose, recoveryPose = pack.GetSkillKeyframes(rig.Joints, rig.SkillId, animClock)
		local idlePose = pack.Idle(rig.Joints, animClock)
		local startPose = rig.ActionStartPose or idlePose
		local windup = rig.SkillWindup
		local recoverStart = if rig.SkillStopped
			then math.max(windup + 0.14, rig.ActionDuration - 0.22)
			else math.max(windup + 0.14, rig.ActionDuration - 0.22)

		if elapsed < windup then
			local t = pack.EaseOutCubic(math.clamp(elapsed / windup, 0, 1))
			return lerpPoseTables(startPose, prepPose, t)
		elseif elapsed < windup + 0.14 then
			local t = pack.EaseOutCubic(math.clamp((elapsed - windup) / 0.14, 0, 1))
			return lerpPoseTables(prepPose, channelPose, t)
		elseif elapsed < recoverStart then
			return channelPose
		else
			local rem = math.max(0.01, rig.ActionDuration - recoverStart)
			local u = math.clamp((elapsed - recoverStart) / rem, 0, 1)
			if u < 0.55 then
				return lerpPoseTables(channelPose, recoveryPose, pack.EaseInOutSine(u / 0.55))
			end
			return lerpPoseTables(recoveryPose, idlePose, pack.EaseInOutSine((u - 0.55) / 0.45))
		end
	end

	if rig.ActionName == "DoubleJump" then
		local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
		if state ~= Constants.States.Idle then
			rig.ActionName = nil
			rig.ActionStartPose = nil
			return nil
		end

		local flipPose = pack.DoubleJump(rig.Joints, p, rig.DoubleJumpDirection)
		if p < 0.15 and rig.ActionStartPose then
			local blendT = pack.EaseOutCubic(p / 0.15)
			return lerpPoseTables(rig.ActionStartPose, flipPose, blendT)
		end
		return flipPose
	end

	if rig.ActionName == "Dash" then
		local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
		if state == Constants.States.Blocking or state == Constants.States.Stunned or state == Constants.States.Ragdolled then
			rig.ActionName = nil
			rig.ActionStartPose = nil
			return nil
		end

		local takeoffPose, midPose, landingPose = pack.GetDashKeyframes(rig.Joints, rig.DashDirection)
		local idlePose = pack.Idle(rig.Joints, animClock)
		local startPose = rig.ActionStartPose or idlePose

		if p < 0.16 then
			local t = pack.EaseOutCubic(p / 0.16)
			return lerpPoseTables(startPose, takeoffPose, t)
		elseif p < 0.62 then
			local t = pack.EaseOutCubic((p - 0.16) / 0.46)
			return lerpPoseTables(takeoffPose, midPose, t)
		elseif p < 0.84 then
			local t = pack.EaseInOutCubic((p - 0.62) / 0.22)
			return lerpPoseTables(midPose, landingPose, t)
		else
			local t = pack.EaseInOutSine((p - 0.84) / 0.16)
			return lerpPoseTables(landingPose, idlePose, t)
		end
	end

	local guardPose, windupPose, peakPose, followPose = pack.GetM1Keyframes(rig.Joints, rig.ComboStep)
	local startPose = rig.ActionStartPose or guardPose

	if rig.ComboStep >= Constants.Combat.MaxCombo then
		-- Finisher (0.76s): 0.16s preparação -> 0.18s esticando o braço -> 0.25s segurando reto -> 0.17s retorno
		if elapsed < 0.16 then
			local t = pack.EaseOutCubic(elapsed / 0.16)
			return lerpPoseTables(startPose, windupPose, t)
		elseif elapsed < 0.34 then
			local t = pack.EaseOutCubic((elapsed - 0.16) / 0.18)
			return lerpPoseTables(windupPose, peakPose, t)
		elseif elapsed < 0.59 then
			local t = pack.EaseInOutSine((elapsed - 0.34) / 0.25)
			return lerpPoseTables(peakPose, followPose, t)
		else
			local t = pack.EaseInOutSine(math.clamp((elapsed - 0.59) / (rig.ActionDuration - 0.59), 0, 1))
			return lerpPoseTables(followPose, guardPose, t)
		end
	end

	if p < 0.24 then
		local t = pack.EaseOutCubic(p / 0.24)
		return lerpPoseTables(startPose, windupPose, t)
	elseif p < 0.46 then
		local t = pack.EaseOutQuint((p - 0.24) / 0.22)
		return lerpPoseTables(windupPose, peakPose, t)
	elseif p < 0.72 then
		local t = pack.EaseInOutCubic((p - 0.46) / 0.26)
		return lerpPoseTables(peakPose, followPose, t)
	else
		local t = pack.EaseInOutSine((p - 0.72) / 0.28)
		return lerpPoseTables(followPose, guardPose, t)
	end
end

local function computeStateOffsets(rig: TrackedRig, now: number): { [string]: CFrame }
	local pack = getPackForCharacter(rig.Character)
	local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle

	if state == Constants.States.Blocking then
		return pack.Block(rig.Joints)
	elseif state == Constants.States.Dashing then
		local dashDir = (rig.Character:GetAttribute("DashDirection") :: string?) or "Forward"
		return pack.Dash(rig.Joints, dashDir)
	elseif state == Constants.States.Stunned or state == Constants.States.Ragdolled then
		if now < rig.GuardBrokenEnd then
			return pack.GuardBroken(rig.Joints, now)
		end
		return pack.Stunned(rig.Joints, now)
	end

	local velocity = rig.RootPart.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local humState = rig.Humanoid:GetState()

	if humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall then
		return pack.Jump(rig.Joints)
	elseif flatSpeed > 2 then
		if flatSpeed > 20 then
			return pack.Run(rig.Joints, now, flatSpeed)
		end
		return pack.Walk(rig.Joints, now, flatSpeed)
	end

	return pack.Idle(rig.Joints, now)
end

local function updateFootstepSound(rig: TrackedRig)
	local running = rig.RunningSound
	if not running or not running.Parent then
		local found = rig.RootPart:FindFirstChild("Running")
		if found and found:IsA("Sound") then
			running = found
			rig.RunningSound = found
			if found.Volume > 0 then
				rig.DefaultRunningVolume = found.Volume
			end
		else
			return
		end
	end

	local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
	if state == Constants.States.Attacking or rig.ActionName == "M1" then
		running.Volume = 0
		if running.IsPlaying then
			running:Stop()
		end
		return
	end

	running.Volume = rig.DefaultRunningVolume
	local vel = rig.RootPart.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	if flatSpeed > 20 then
		-- Correndo: velocidade normal do som de passos do Roblox
		running.PlaybackSpeed = 1.85
	else
		-- Andando normal: som de caminhada mais lento
		running.PlaybackSpeed = 1.15
	end
end

function R15Animator.Start()
	-- Pré-carrega o som de pulo para tocar sem atraso no primeiro pulo duplo
	task.spawn(function()
		local s = Instance.new("Sound")
		s.SoundId = Constants.Sounds.DoubleJump
		pcall(function()
			ContentProvider:PreloadAsync({ s })
		end)
		s:Destroy()
	end)

	-- PreSimulation (Stepped) roda após o Animator e antes da simulação física, evitando que .Transform seja sobrescrito
	RunService.PreSimulation:Connect(function(dt: number)
		local now = os.clock()
		local stateAlpha = math.clamp(dt * 12, 0, 1)

		for character, rig in rigs do
			if not character.Parent or rig.Humanoid.Health <= 0 then
				continue
			end

			if rig.JointCount < #JOINT_SPECS then
				refreshJoints(rig)
			end

			local actionOffsets = computeActionOffsets(rig, now)
			if actionOffsets then
				applyPose(rig, actionOffsets, 1)
			else
				applyPose(rig, computeStateOffsets(rig, now), stateAlpha)
			end
		end
	end)

	-- Heartbeat roda depois do RbxCharacterSounds para controlar velocidade e silêncio dos passos
	RunService.Heartbeat:Connect(function()
		for character, rig in rigs do
			if character.Parent and rig.Humanoid.Health > 0 then
				updateFootstepSound(rig)
			end
		end
	end)
end

return R15Animator
