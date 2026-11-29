--!strict

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local GrabPaths = require(Shared:WaitForChild("GrabPaths"))
local AnimationPacks = require(Shared:WaitForChild("AnimationPacks"))
local CharacterRegistry = require(Shared:WaitForChild("Characters"))
local YujiVFX = require(script.Parent:WaitForChild("YujiVFX"))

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
	GrabOriginCF: CFrame?,
	VictimStartCF: CFrame?,
	RunningSound: Sound?,
	DefaultRunningVolume: number,
	LoggedCount: boolean,
}

local rigs: { [Model]: TrackedRig } = {}

local function isAnimJoint(inst: Instance?): boolean
	return inst ~= nil and (inst:IsA("AnimationConstraint") or inst:IsA("Motor6D"))
end

local function getCharacterConfig(character: Model): any
	local charId = (character:GetAttribute("CharacterId") :: string?) or "Natsu"
	return CharacterRegistry.Get(charId)
end

local function getPackForCharacter(character: Model): any
	local config = getCharacterConfig(character)
	if config and config.AnimationPack and AnimationPacks[config.AnimationPack] then
		return AnimationPacks[config.AnimationPack]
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

local function attachHandFire(character: Model, limbName: string, duration: number)
	local limb = character:FindFirstChild(limbName) :: BasePart?
	if not limb then
		return
	end

	local glow = Instance.new("Part")
	glow.Name = "SkillHandFlame_" .. limbName
	glow.Shape = Enum.PartType.Ball
	glow.Size = Vector3.new(1.1, 1.1, 1.1)
	glow.Material = Enum.Material.Neon
	glow.Color = Color3.fromRGB(255, 120, 25)
	glow.Transparency = 0.25
	glow.CanCollide = false
	glow.Massless = true
	glow.CFrame = limb.CFrame
	glow.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = glow
	weld.Parent = glow

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 130, 30)
	light.Range = 12
	light.Brightness = 3
	light.Parent = glow

	local emitter = createFireEmitter(glow, 85, 3, 7)

	task.delay(duration, function()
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

local function spawnIronFistHandVFX(character: Model, maxDuration: number)
	local handName = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
	attachHandFire(character, handName, maxDuration)
end

local function spawnWingAttackWhipsVFX(character: Model, duration: number)
	-- Etapa 2 (0.55s): Incendeia as duas mãos mantendo o X
	task.delay(0.55, function()
		if not character.Parent or (character:GetAttribute("State") :: string?) ~= Constants.States.Attacking then
			return
		end
		local rightHand = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
		local leftHand = if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm"
		attachHandFire(character, rightHand, 2.25)
		attachHandFire(character, leftHand, 2.25)
	end)

	-- Etapa 4 (1.50s): Surgem duas colunas orgânicas de fogo na horizontal com comportamento de chicote
	task.delay(1.50, function()
		if not character.Parent or (character:GetAttribute("State") :: string?) ~= Constants.States.Attacking then
			return
		end

		local vfxFolder = Instance.new("Folder")
		vfxFolder.Name = "WingAttackColumnsVFX"
		vfxFolder.Parent = Workspace

		local nodeCount = 18
		local segLen = 1.78 -- ~32 studs de alcance visual acompanhando +50% da hitbox
		local columns: {
			{
				Side: number,
				HandName: string,
				FallbackName: string,
				Nodes: { Vector3 },
				OuterSegs: { Part },
				CoreSegs: { Part },
				Emitters: { ParticleEmitter },
				Tip: Part,
			}
		} = {}

		local handSpecs = {
			{ Side = 1, Hand = "RightHand", Fallback = "RightLowerArm" },
			{ Side = -1, Hand = "LeftHand", Fallback = "LeftLowerArm" },
		}

		for _, spec in handSpecs do
			local handPart = (character:FindFirstChild(spec.Hand) or character:FindFirstChild(spec.Fallback)) :: BasePart?
			local startPos = if handPart then handPart.Position else Vector3.zero
			local nodes: { Vector3 } = {}
			local outerSegs: { Part } = {}
			local coreSegs: { Part } = {}
			local emitters: { ParticleEmitter } = {}

			for i = 1, nodeCount do
				local u = i / nodeCount
				nodes[i] = startPos + Vector3.new(spec.Side * i * 0.25, 0, i * 0.25)

				-- Esferas orgânicas irregulares e translúcidas quebrando qualquer aparência de cilindros empilhados
				local outer = Instance.new("Part")
				outer.Shape = Enum.PartType.Ball
				local diam = 4.2 - u * 1.4
				outer.Size = Vector3.new(diam, diam * 0.85, segLen * 1.35)
				outer.Material = Enum.Material.Neon
				outer.Color = if i % 3 == 0
					then Color3.fromRGB(255, 85, 18)
					elseif i % 3 == 1 then Color3.fromRGB(255, 130, 25)
					else Color3.fromRGB(255, 65, 12)
				outer.Transparency = 0.56
				outer.Anchored = true
				outer.CanCollide = false
				outer.CanQuery = false
				outer.Parent = vfxFolder
				table.insert(outerSegs, outer)

				-- Núcleo fino e ondulante de chama viva no interior
				local core = Instance.new("Part")
				core.Shape = Enum.PartType.Ball
				local coreDiam = diam * 0.42
				core.Size = Vector3.new(coreDiam, coreDiam * 0.9, segLen * 1.2)
				core.Material = Enum.Material.Neon
				core.Color = Color3.fromRGB(255, 225, 100)
				core.Transparency = 0.24
				core.Anchored = true
				core.CanCollide = false
				core.CanQuery = false
				core.Parent = vfxFolder
				table.insert(coreSegs, core)

				-- Emissores de fogo distribuídos ao longo de toda a coluna
				if i % 3 == 0 then
					local em = createFireEmitter(outer, 70, 5, 12)
					em.Lifetime = NumberRange.new(0.22, 0.45)
					em.Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1.5),
						NumberSequenceKeypoint.new(0.45, 2.3),
						NumberSequenceKeypoint.new(1, 0),
					})
					table.insert(emitters, em)
				end
			end

			local tip = Instance.new("Part")
			tip.Shape = Enum.PartType.Ball
			tip.Size = Vector3.new(4.2, 4.2, 4.2)
			tip.Material = Enum.Material.Neon
			tip.Color = Color3.fromRGB(255, 200, 75)
			tip.Transparency = 0.35
			tip.Anchored = true
			tip.CanCollide = false
			tip.CanQuery = false
			tip.Parent = vfxFolder

			local tipLight = Instance.new("PointLight")
			tipLight.Color = Color3.fromRGB(255, 130, 30)
			tipLight.Range = 20
			tipLight.Brightness = 3
			tipLight.Parent = tip

			local tipEm = createFireEmitter(tip, 110, 6, 15)
			table.insert(emitters, tipEm)

			table.insert(columns, {
				Side = spec.Side,
				HandName = spec.Hand,
				FallbackName = spec.Fallback,
				Nodes = nodes,
				OuterSegs = outerSegs,
				CoreSegs = coreSegs,
				Emitters = emitters,
				Tip = tip,
			})
		end

		local startClock = os.clock() - 1.50
		local lastPlume = 0
		local endTime = math.min(duration - 0.35, 3.05)
		local conn: RBXScriptConnection

		conn = RunService.RenderStepped:Connect(function(dt: number)
			local elapsed = os.clock() - startClock
			if elapsed >= endTime or not character.Parent then
				conn:Disconnect()
				vfxFolder:Destroy()
				return
			end

			local currentRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not currentRoot then
				conn:Disconnect()
				vfxFolder:Destroy()
				return
			end

			local isFreeAim = character:GetAttribute("SkillFreeAim") == true
			local aimDir: Vector3
			if isFreeAim then
				aimDir = currentRoot.CFrame.LookVector.Unit
			else
				local flat = Vector3.new(currentRoot.CFrame.LookVector.X, 0, currentRoot.CFrame.LookVector.Z)
				aimDir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
			end
			local safeUp = if math.abs(aimDir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
			local rightVec = aimDir:Cross(safeUp).Unit
			local upVec = rightVec:Cross(aimDir).Unit

			local reachScale = math.clamp((elapsed - 1.50) / 0.36, 0.12, 1)
			local fadeT = if elapsed > 2.60 then math.clamp((elapsed - 2.60) / (endTime - 2.60), 0, 1) else 0
			local slamPhaseT = if elapsed > 2.15 then math.clamp((elapsed - 2.15) / 0.37, 0, 1) else 0
			local safeDt = math.clamp(dt, 1 / 240, 0.05)
			local spawnPlumes = (elapsed - lastPlume) >= 0.025 and fadeT < 0.4
			if spawnPlumes then
				lastPlume = elapsed
			end

			for _, col in columns do
				local handPart = (character:FindFirstChild(col.HandName) or character:FindFirstChild(col.FallbackName)) :: BasePart?
				if not handPart then
					continue
				end

				local handPos = handPart.Position

				-- Etapa 4 (1.50..2.15): Colunas horizontais saindo bem abertas dos braços como asas horizontais
				-- Etapa 5 (2.15..2.52): Açoitam para frente em duas retas paralelas cobrindo toda a nova área +50%
				local columnDir: Vector3
				if elapsed < 2.15 then
					columnDir = (rightVec * (col.Side * 0.88) - aimDir * 0.45).Unit
				else
					local laneTip = currentRoot.Position + rightVec * (col.Side * 3.8) + aimDir * 29.0 - Vector3.new(0, 0.5, 0)
					columnDir = (laneTip - handPos).Unit
				end

				local prevPos = handPos
				for i = 1, nodeCount do
					local u = i / nodeCount
					local organicWave = math.sin(elapsed * 18 + u * 6.5 + col.Side) * 0.65 * (1 - fadeT)
					local swirlY = math.cos(elapsed * 21 - i * 1.4) * 0.45 * (1 - fadeT)
					local wingSweepArc = rightVec * (col.Side * math.sin(u * math.pi) * (1 - slamPhaseT) * 4.8)
					local desiredPos = handPos
						+ columnDir * (i * segLen * reachScale)
						+ wingSweepArc
						+ upVec * (organicWave + swirlY)

					-- Perto da mão acompanha rápido; quanto mais perto da ponta, maior o delay como um chicote
					local followSpeed = 30 * ((1 - u) ^ 1.95) + 4.0
					if elapsed >= 2.48 then
						followSpeed = followSpeed * 1.45
					end
					local alpha = 1 - math.exp(-safeDt * followSpeed)
					local updated = col.Nodes[i]:Lerp(desiredPos, alpha)

					local delta = updated - prevPos
					local dist = delta.Magnitude
					local targetSegLen = segLen * reachScale
					if dist > 0.005 then
						updated = prevPos + delta.Unit * targetSegLen
					else
						updated = prevPos + columnDir * targetSegLen
					end
					col.Nodes[i] = updated

					-- Turbulência amorfa por segmento (largura/altura oscilando e inclinação orgânica)
					local flicker = 1 + math.sin(elapsed * 26 + i * 1.9 + col.Side * 2) * 0.22
					local twistRoll = elapsed * 6 + i * 0.85
					local midPos = (prevPos + updated) * 0.5
					local segCF = CFrame.lookAt(midPos, updated) * CFrame.Angles(0, 0, twistRoll)

					local baseDiam = (4.2 - u * 1.35) * flicker * (1 - fadeT * 0.85)
					local outer = col.OuterSegs[i]
					outer.Size = Vector3.new(baseDiam * 1.08, baseDiam * 0.86, targetSegLen * 1.45)
					outer.CFrame = segCF
					outer.Transparency = 0.54 + fadeT * 0.46

					local coreDiam = baseDiam * 0.42
					local core = col.CoreSegs[i]
					core.Size = Vector3.new(coreDiam, coreDiam * 0.9, targetSegLen * 1.25)
					core.CFrame = segCF
					core.Transparency = 0.22 + fadeT * 0.78

					-- Línguas soltas de fogo desprendendo da coluna (forma amorfa orgânica)
					if spawnPlumes and (i % 4 == 0 or i == nodeCount) then
						local plume = Instance.new("Part")
						plume.Shape = Enum.PartType.Ball
						local pSize = 2.0 + math.random() * 1.6
						plume.Size = Vector3.new(pSize, pSize * 1.35, pSize * 0.9)
						plume.Material = Enum.Material.Neon
						plume.Color = if math.random() > 0.45 then Color3.fromRGB(255, 125, 22) else Color3.fromRGB(255, 205, 65)
						plume.Transparency = 0.35
						plume.Anchored = true
						plume.CanCollide = false
						plume.CanQuery = false
						plume.CFrame = CFrame.new(midPos + Vector3.new((math.random() - 0.5) * 1.8, (math.random() - 0.5) * 1.2, (math.random() - 0.5) * 1.8))
							* CFrame.Angles(math.random() * 3, math.random() * 3, math.random() * 3)
						plume.Parent = Workspace
						TweenService:Create(
							plume,
							TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
							{
								CFrame = plume.CFrame + Vector3.new((math.random() - 0.5) * 2.5, 2.2 + math.random() * 1.8, (math.random() - 0.5) * 2.5),
								Size = plume.Size * 1.65,
								Color = Color3.fromRGB(195, 35, 10),
								Transparency = 1,
							}
						):Play()
						Debris:AddItem(plume, 0.3)
					end

					prevPos = updated
				end

				col.Tip.CFrame = CFrame.new(prevPos)
				col.Tip.Transparency = 0.35 + fadeT * 0.65
				if fadeT > 0.25 then
					for _, em in col.Emitters do
						em.Enabled = false
					end
				end
			end
		end)
	end)
end

function R15Animator.PlayWingGroundFire(
	startPos: Vector3,
	aimDir: Vector3,
	slamPos: Vector3,
	length: number,
	width: number,
	duration: number,
	isGrounded: boolean
)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local safeUp = if math.abs(dir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
	local rightVec = dir:Cross(safeUp).Unit

	-- Onda de impacto alongada acompanhando as duas colunas batendo à frente
	local slamBurst = Instance.new("Part")
	slamBurst.Shape = Enum.PartType.Ball
	slamBurst.Size = Vector3.new(5, 5, 5)
	slamBurst.Material = Enum.Material.Neon
	slamBurst.Color = Color3.fromRGB(255, 130, 25)
	slamBurst.Transparency = 0.22
	slamBurst.Anchored = true
	slamBurst.CanCollide = false
	slamBurst.CFrame = CFrame.new(slamPos)
	slamBurst.Parent = Workspace
	TweenService:Create(
		slamBurst,
		TweenInfo.new(0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(width * 1.9, 12, length * 1.15), Transparency = 1 }
	):Play()
	Debris:AddItem(slamBurst, 0.36)

	-- Estrada dupla de chamas no chão (duas trilhas retas suavizadas com bordas orgânicas, sem cara de retângulo seco)
	local fireY = if isGrounded then startPos.Y + 0.10 else startPos.Y
	local roadFolder = Instance.new("Folder")
	roadFolder.Name = "WingGroundFireRoad"
	roadFolder.Parent = Workspace

	local laneOffset = width * 0.27
	local cushionsPerLane = 10
	local padParts: { Part } = {}
	local emitters: { ParticleEmitter } = {}
	local lights: { PointLight } = {}

	for laneSign = -1, 1, 2 do
		for i = 1, cushionsPerLane do
			local frac = (i - 0.5) / cushionsPerLane
			local alongDist = 1.5 + frac * (length - 2.5)
			local jitterX = (math.random() - 0.5) * 1.2
			local pos = Vector3.new(startPos.X, fireY, startPos.Z)
				+ dir * alongDist
				+ rightVec * (laneSign * laneOffset + jitterX)
			if not isGrounded then
				pos = startPos + dir * alongDist + rightVec * (laneSign * laneOffset + jitterX)
			end

			-- Almofadas de brasa bem translúcidas e sobrepostas para suavizar as duas faixas retas
			local diam = 6.2 + math.random() * 2.0
			local cushion = Instance.new("Part")
			cushion.Shape = Enum.PartType.Cylinder
			cushion.Size = Vector3.new(0.20, 1.8, 1.8)
			cushion.Material = Enum.Material.Neon
			cushion.Color = if i % 2 == 0 then Color3.fromRGB(255, 95, 18) else Color3.fromRGB(255, 145, 30)
			cushion.Transparency = 0.68 + (math.random() * 0.14)
			cushion.Anchored = true
			cushion.CanCollide = false
			cushion.CanQuery = false
			cushion.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
			cushion.Parent = roadFolder
			table.insert(padParts, cushion)

			TweenService:Create(
				cushion,
				TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.new(0.20, diam, diam) }
			):Play()

			if i == 3 or i == 8 then
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 115, 25)
				light.Range = 22
				light.Brightness = 2.6
				light.Parent = cushion
				table.insert(lights, light)
			end

			if i % 2 == 1 then
				local em = createFireEmitter(cushion, 65, 5, 12)
				em.Lifetime = NumberRange.new(0.45, 0.85)
				em.Size = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1.4),
					NumberSequenceKeypoint.new(0.45, 2.2),
					NumberSequenceKeypoint.new(1, 0),
				})
				table.insert(emitters, em)
			end
		end
	end

	task.spawn(function()
		local start = os.clock()
		while roadFolder.Parent and (os.clock() - start) < duration do
			local laneSign = if math.random() > 0.5 then 1 else -1
			local along = 1.0 + math.random() * (length - 1.5)
			local sideJitter = (math.random() - 0.5) * (width * 0.44)
			local basePos = Vector3.new(startPos.X, fireY, startPos.Z)
			if not isGrounded then
				basePos = startPos
			end
			local fxPos = basePos + dir * along + rightVec * (laneSign * laneOffset + sideJitter)

			local tongue = Instance.new("Part")
			tongue.Shape = Enum.PartType.Ball
			tongue.Size = Vector3.new(2.2, 2.8, 2.2)
			tongue.Material = Enum.Material.Neon
			tongue.Color = if math.random() > 0.45 then Color3.fromRGB(255, 130, 25) else Color3.fromRGB(255, 200, 60)
			tongue.Transparency = 0.34
			tongue.Anchored = true
			tongue.CanCollide = false
			tongue.CanQuery = false
			tongue.CFrame = CFrame.new(fxPos + Vector3.new(0, 0.5, 0))
			tongue.Parent = Workspace

			local rise = 3.2 + math.random() * 2.6
			TweenService:Create(
				tongue,
				TweenInfo.new(0.40, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{
					CFrame = CFrame.new(fxPos + Vector3.new(0, rise, 0)),
					Size = Vector3.new(3.4, 4.4, 3.4),
					Color = Color3.fromRGB(200, 35, 10),
					Transparency = 1,
				}
			):Play()
			Debris:AddItem(tongue, 0.42)
			task.wait(0.04)
		end

		for _, em in emitters do
			em.Enabled = false
		end
		for _, light in lights do
			TweenService:Create(light, TweenInfo.new(0.4), { Brightness = 0 }):Play()
		end
		for _, cushion in padParts do
			TweenService:Create(cushion, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
		end
		Debris:AddItem(roadFolder, 0.45)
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
		GrabOriginCF = nil,
		VictimStartCF = nil,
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

	local config = getCharacterConfig(character)
	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	if config.VFXStyle == "CursedEnergy" then
		YujiVFX.SpawnM1Energy(character, comboStep)
	else
		local rightFist = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
		local leftFist = if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm"

		if comboStep == 2 or comboStep == 4 then
			spawnFistFlame(character, leftFist, false)
		else
			spawnFistFlame(character, rightFist, isFinisher)
		end
	end

	local slashDelay = if isFinisher then 0.24 else 0.09
	task.delay(slashDelay, function()
		if character.Parent then
			if config.VFXStyle == "CursedEnergy" then
				YujiVFX.SpawnSlashVFX(character, comboStep)
			else
				spawnSlashVFX(character, comboStep)
			end
		end
	end)

	local customId = config.Animations.M1[comboStep] or ""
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
	elseif skillId == "WingAttack" then
		spawnWingAttackWhipsVFX(character, duration)
	elseif skillId == "DivergentFist" then
		local handName = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
		YujiVFX.AttachLimbEnergy(character, handName, duration, false)
	elseif skillId == "ManjiKick" then
		YujiVFX.SpawnManjiKickArc(character)
	elseif skillId == "BlackFlash" then
		local handName = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
		YujiVFX.AttachLimbEnergy(character, handName, duration, true)
	end
end

function R15Animator.PlaySkillDashStart(character: Model, skillId: string, duration: number, critical: boolean?)
	if skillId == "IronFist" then
		spawnIronFistDashVFX(character, duration)
	elseif skillId == "DivergentFist" then
		YujiVFX.SpawnDashTrail(character, duration, false)
	elseif skillId == "BlackFlash" then
		YujiVFX.SpawnDashTrail(character, duration, true)
	end
end

function R15Animator.PlaySkillImpact(character: Model, target: Model?, skillId: string, duration: number, blocked: boolean, critical: boolean?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if rig then
		local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
		if torso then
			for _, auraName in { "IronFistDashAura", "YujiDashAura" } do
				local oldAura = torso:FindFirstChild(auraName)
				if oldAura and oldAura:IsA("ParticleEmitter") then
					oldAura.Enabled = false
				end
			end
		end

		rig.ActionStartPose = table.clone(rig.LastPose)
		rig.ActionName = "SkillImpact"
		rig.SkillId = skillId
		rig.ActionDuration = duration
		rig.ActionEnd = os.clock() + duration
		local hitstopDur = if skillId == "BlackFlash" and critical then 0.14 elseif skillId == "BlackFlash" then 0.10 else 0.085
		R15Animator.TriggerHitstop(character, hitstopDur)
	end

	if target then
		local hitstopDur = if skillId == "BlackFlash" and critical then 0.14 elseif skillId == "BlackFlash" then 0.10 else 0.085
		R15Animator.TriggerHitstop(target, hitstopDur)
		if skillId == "IronFist" and not blocked then
			spawnEnemyFlameTrailVFX(target)
		elseif skillId == "DivergentFist" and not blocked then
			YujiVFX.SpawnDivergentChargeOnTarget(target, 0.38)
		elseif skillId == "BlackFlash" then
			YujiVFX.SpawnBlackFlashBurst(target, critical == true)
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

local function spawnExplodingFlameBladeVFX(
	attacker: Model,
	target: Model,
	originCF: CFrame,
	victimStartCF: CFrame,
	explosionTime: number,
	_totalDuration: number
)
	local grabImpact = Instance.new("Part")
	grabImpact.Shape = Enum.PartType.Cylinder
	grabImpact.Size = Vector3.new(0.16, 2.0, 2.0)
	grabImpact.Material = Enum.Material.Neon
	grabImpact.Color = Color3.fromRGB(255, 165, 50)
	grabImpact.Transparency = 0.25
	grabImpact.Anchored = true
	grabImpact.CanCollide = false
	grabImpact.CFrame = originCF * CFrame.new(0, 0.2, -2.5) * CFrame.Angles(0, math.rad(90), 0)
	grabImpact.Parent = Workspace
	TweenService:Create(
		grabImpact,
		TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.08, 6.2, 6.2), Transparency = 1 }
	):Play()
	Debris:AddItem(grabImpact, 0.26)

	-- Incendeia as DUAS mãos antes de arremessar o inimigo para o alto
	task.delay(0.86, function()
		if not attacker.Parent then
			return
		end
		local rightHand = if attacker:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
		local leftHand = if attacker:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm"
		local burnDur = math.max(0.4, (explosionTime - 0.86) + 0.14)
		attachHandFire(attacker, rightHand, burnDur)
		attachHandFire(attacker, leftHand, burnDur)
	end)

	-- Explosão de impulso ao arremessar o inimigo para o alto
	task.delay(1.14, function()
		if not attacker.Parent then
			return
		end
		local launchRing = Instance.new("Part")
		launchRing.Shape = Enum.PartType.Cylinder
		launchRing.Size = Vector3.new(0.2, 3.0, 3.0)
		launchRing.Material = Enum.Material.Neon
		launchRing.Color = Color3.fromRGB(255, 130, 30)
		launchRing.Transparency = 0.25
		launchRing.Anchored = true
		launchRing.CanCollide = false
		launchRing.CFrame = originCF * CFrame.new(0, 5.2, -0.3) * CFrame.Angles(0, 0, math.rad(90))
		launchRing.Parent = Workspace
		TweenService:Create(
			launchRing,
			TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(0.1, 10.5, 10.5), Transparency = 1 }
		):Play()
		Debris:AddItem(launchRing, 0.34)
	end)

	-- Tornado de fogo (do jogador até o inimigo no ar) + duas cordas de chama em hélice dupla de DNA
	task.delay(1.48, function()
		if not attacker.Parent then
			return
		end

		local vfxFolder = Instance.new("Folder")
		vfxFolder.Name = "ExplodingFlameBladeVFX"
		vfxFolder.Parent = Workspace

		-- Paredes externas do tornado oco (centro 100% vazio em volta do jogador, inimigo e cordas de DNA)
		local tierCount = 8
		local segsPerTier = 10
		local tornadoSegs: { { Part: Part, Tier: number, Slot: number } } = {}
		for t = 1, tierCount do
			for s = 1, segsPerTier do
				local arc = Instance.new("Part")
				arc.Shape = Enum.PartType.Block
				arc.Size = Vector3.new(0.55, 0.95, 2.2)
				arc.Material = Enum.Material.Neon
				arc.Color = if (t + s) % 2 == 0 then Color3.fromRGB(255, 115, 22) else Color3.fromRGB(255, 195, 65)
				arc.Transparency = 0.34
				arc.Anchored = true
				arc.CanCollide = false
				arc.CanQuery = false
				arc.Parent = vfxFolder
				table.insert(tornadoSegs, { Part = arc, Tier = t, Slot = s })
			end
		end

		-- 4 fitas espirais externas subindo pela borda oca do tornado
		local spiralRibbonCount = 4
		local spiralSegCount = 14
		local spiralRibbons: { { Part } } = {}
		for rIdx = 1, spiralRibbonCount do
			spiralRibbons[rIdx] = {}
			for _ = 1, spiralSegCount do
				local seg = Instance.new("Part")
				seg.Shape = Enum.PartType.Block
				seg.Size = Vector3.new(0.65, 0.65, 1)
				seg.Material = Enum.Material.Neon
				seg.Color = if rIdx % 2 == 0 then Color3.fromRGB(255, 85, 20) else Color3.fromRGB(255, 165, 45)
				seg.Transparency = 0.25
				seg.Anchored = true
				seg.CanCollide = false
				seg.CanQuery = false
				seg.Parent = vfxFolder
				table.insert(spiralRibbons[rIdx], seg)
			end
		end

		local dnaSegCount = 22
		local strandColors = {
			Color3.fromRGB(255, 225, 85),
			Color3.fromRGB(255, 70, 18),
		}
		local strands: { { Part } } = { {}, {} }
		local strandTips: { Part } = {}

		for sIdx = 1, 2 do
			for _ = 1, dnaSegCount do
				local seg = Instance.new("Part")
				seg.Shape = Enum.PartType.Block
				seg.Size = Vector3.new(0.58, 0.58, 1)
				seg.Material = Enum.Material.Neon
				seg.Color = strandColors[sIdx]
				seg.Transparency = 1
				seg.Anchored = true
				seg.CanCollide = false
				seg.CanQuery = false
				seg.Parent = vfxFolder
				table.insert(strands[sIdx], seg)
			end

			local tip = Instance.new("Part")
			tip.Shape = Enum.PartType.Ball
			tip.Size = Vector3.new(2.0, 2.0, 2.0)
			tip.Material = Enum.Material.Neon
			tip.Color = strandColors[sIdx]
			tip.Transparency = 1
			tip.Anchored = true
			tip.CanCollide = false
			tip.CanQuery = false
			tip.Parent = vfxFolder

			local tipLight = Instance.new("PointLight")
			tipLight.Color = strandColors[sIdx]
			tipLight.Range = 14
			tipLight.Brightness = 3
			tipLight.Parent = tip

			local tipEmitter = createFireEmitter(tip, 70, 3, 7)
			tipEmitter.Enabled = false
			table.insert(strandTips, tip)
		end

		local lastEmberSpawn = 0
		local dnaStartElapsed = 1.70
		local startClock = os.clock() - 1.48
		local cleaned = false

		local function getTargetTorsoPos(elapsed: number): Vector3
			local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
			if target.Parent and torso then
				return torso.Position
			end
			return GrabPaths.GetExplodingFlameBladeVictimCFrame(originCF, elapsed, victimStartCF).Position
		end

		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local elapsed = os.clock() - startClock
			if elapsed >= explosionTime or not attacker.Parent then
				if cleaned then
					return
				end
				cleaned = true
				conn:Disconnect()

				local blastPos = getTargetTorsoPos(explosionTime)

				-- Explosão dupla das cordas de fogo ao tocar no inimigo
				local core = Instance.new("Part")
				core.Shape = Enum.PartType.Ball
				core.Size = Vector3.new(3.5, 3.5, 3.5)
				core.Material = Enum.Material.Neon
				core.Color = Color3.fromRGB(255, 245, 190)
				core.Transparency = 0.05
				core.Anchored = true
				core.CanCollide = false
				core.CFrame = CFrame.new(blastPos)
				core.Parent = Workspace
				TweenService:Create(
					core,
					TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Size = Vector3.new(19, 19, 19), Transparency = 1 }
				):Play()
				Debris:AddItem(core, 0.38)

				local outerBlast = Instance.new("Part")
				outerBlast.Shape = Enum.PartType.Ball
				outerBlast.Size = Vector3.new(5.5, 5.5, 5.5)
				outerBlast.Material = Enum.Material.Neon
				outerBlast.Color = Color3.fromRGB(255, 85, 15)
				outerBlast.Transparency = 0.2
				outerBlast.Anchored = true
				outerBlast.CanCollide = false
				outerBlast.CFrame = CFrame.new(blastPos)
				outerBlast.Parent = Workspace
				TweenService:Create(
					outerBlast,
					TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Size = Vector3.new(27, 27, 27), Color = Color3.fromRGB(190, 30, 8), Transparency = 1 }
				):Play()
				Debris:AddItem(outerBlast, 0.5)

				for r = 1, 2 do
					local shockRing = Instance.new("Part")
					shockRing.Shape = Enum.PartType.Cylinder
					shockRing.Size = Vector3.new(0.35, 5, 5)
					shockRing.Material = Enum.Material.Neon
					shockRing.Color = Color3.fromRGB(255, 175, 55)
					shockRing.Transparency = 0.15
					shockRing.Anchored = true
					shockRing.CanCollide = false
					shockRing.CFrame = CFrame.new(blastPos)
						* (if r == 1 then CFrame.Angles(0, 0, math.rad(90)) else CFrame.Angles(math.rad(65), math.rad(30), 0))
					shockRing.Parent = Workspace
					TweenService:Create(
						shockRing,
						TweenInfo.new(0.44, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{ Size = Vector3.new(0.15, 29, 29), Transparency = 1 }
					):Play()
					Debris:AddItem(shockRing, 0.46)
				end

				if target.Parent then
					spawnEnemyFlameTrailVFX(target)
				end

				-- Dissipa as cordas de DNA
				for sIdx = 1, 2 do
					for _, seg in strands[sIdx] do
						TweenService:Create(
							seg,
							TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
							{ Size = Vector3.new(0.08, 0.08, seg.Size.Z), Transparency = 1 }
						):Play()
					end
					local tip = strandTips[sIdx]
					local emitter = tip:FindFirstChildOfClass("ParticleEmitter")
					if emitter then
						emitter.Enabled = false
					end
					TweenService:Create(
						tip,
						TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{ Size = Vector3.new(5, 5, 5), Transparency = 1 }
					):Play()
				end

				-- Dissipa as paredes externas do tornado abrindo para fora e sumindo
				local basePos = originCF.Position
				for _, item in tornadoSegs do
					local seg = item.Part
					local outVec = Vector3.new(seg.Position.X - basePos.X, 2, seg.Position.Z - basePos.Z)
					local outDir = if outVec.Magnitude > 0.05 then outVec.Unit else Vector3.new(0, 1, 0)
					TweenService:Create(
						seg,
						TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{ Position = seg.Position + outDir * 9, Transparency = 1 }
					):Play()
				end
				for rIdx = 1, spiralRibbonCount do
					for _, seg in spiralRibbons[rIdx] do
						TweenService:Create(
							seg,
							TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
							{ Size = Vector3.new(0.15, 0.15, seg.Size.Z), Transparency = 1 }
						):Play()
					end
				end

				Debris:AddItem(vfxFolder, 0.45)
				return
			end

			local targetPos = getTargetTorsoPos(elapsed)
			local tornadoBase = originCF.Position - Vector3.new(0, 3.6, 0)
			local rawAxis = targetPos - tornadoBase
			local tornadoDir = if rawAxis.Magnitude > 0.05 then rawAxis.Unit else Vector3.new(0, 1, 0)
			local tornadoTop = targetPos + tornadoDir * 3.4
			local safeUp = if math.abs(tornadoDir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
			local tornadoRight = tornadoDir:Cross(safeUp).Unit
			local tornadoUp = tornadoRight:Cross(tornadoDir).Unit

			local spinClock = elapsed - 1.48
			local ringScale = math.clamp(spinClock / 0.25, 0.2, 1)

			-- Atualiza parede externa oca do tornado apenas ao redor do jogador e do inimigo
			for _, item in tornadoSegs do
				local frac = (item.Tier - 1) / (tierCount - 1)
				local slide = (frac + (spinClock * 1.45)) % 1
				local tierCenter = tornadoBase:Lerp(tornadoTop, slide)
				local rad = (6.0 + slide * 7.2) * ringScale
				local theta = ((item.Slot - 1) / segsPerTier) * math.pi * 2 + spinClock * 10.5 + item.Tier * 0.55

				local radial = tornadoRight * math.cos(theta) + tornadoUp * math.sin(theta)
				local pos = tierCenter + radial * rad
				local tangent = (-tornadoRight * math.sin(theta) + tornadoUp * math.cos(theta) + tornadoDir * 0.26).Unit
				local arcLen = math.max(1.2, (2 * math.pi * rad / segsPerTier) * 0.72)

				local seg = item.Part
				seg.Size = Vector3.new(0.55, 0.95 + slide * 0.55, arcLen)
				seg.Transparency = 0.30 + (slide * 0.26)
				seg.CFrame = CFrame.lookAt(pos, pos + tangent, tornadoDir)
			end

			-- Atualiza as 4 fitas espirais subindo pela borda externa do cone oco
			for rIdx = 1, spiralRibbonCount do
				local basePhase = ((rIdx - 1) / spiralRibbonCount) * math.pi * 2
				local prevP: Vector3? = nil
				for k = 0, spiralSegCount do
					local u = k / spiralSegCount
					local rad = (6.0 + u * 7.2) * ringScale
					local angle = basePhase + u * (2.2 * math.pi * 2) + spinClock * 12
					local radial = tornadoRight * math.cos(angle) + tornadoUp * math.sin(angle)
					local pt = tornadoBase:Lerp(tornadoTop, u) + radial * rad
					if prevP then
						local seg = spiralRibbons[rIdx][k]
						local delta = pt - prevP
						local dist = delta.Magnitude
						if dist > 0.01 then
							seg.Size = Vector3.new(0.6, 0.6, dist + 0.18)
							seg.CFrame = CFrame.lookAt((prevP + pt) * 0.5, pt)
							seg.Transparency = 0.26 + u * 0.22
						end
					end
					prevP = pt
				end
			end

			-- Partículas/espirais de fogo subindo exclusivamente pela parede externa do tornado oco
			if (elapsed - lastEmberSpawn) >= 0.025 then
				lastEmberSpawn = elapsed
				for side = 0, 1 do
					local sFrac = math.random() * 0.9
					local angle = spinClock * 16 + sFrac * 8 + side * math.pi
					local rad = (6.0 + sFrac * 7.2) * ringScale
					local startP = tornadoBase:Lerp(tornadoTop, sFrac)
						+ (tornadoRight * math.cos(angle) + tornadoUp * math.sin(angle)) * rad
					local endSFrac = math.min(1, sFrac + 0.28)
					local endAngle = angle + 2.4
					local endRad = (6.0 + endSFrac * 7.2) * ringScale
					local endP = tornadoBase:Lerp(tornadoTop, endSFrac)
						+ (tornadoRight * math.cos(endAngle) + tornadoUp * math.sin(endAngle)) * endRad

					local ember = Instance.new("Part")
					ember.Shape = Enum.PartType.Ball
					ember.Size = Vector3.new(2.6, 2.6, 2.6)
					ember.Material = Enum.Material.Neon
					ember.Color = if side == 0 then Color3.fromRGB(255, 195, 65) else Color3.fromRGB(255, 90, 20)
					ember.Transparency = 0.3
					ember.Anchored = true
					ember.CanCollide = false
					ember.CanQuery = false
					ember.CFrame = CFrame.new(startP)
					ember.Parent = Workspace
					TweenService:Create(
						ember,
						TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{ CFrame = CFrame.new(endP), Size = Vector3.new(4.2, 4.2, 4.2), Transparency = 1 }
					):Play()
					Debris:AddItem(ember, 0.3)
				end
			end

			-- Cordas de chama entrelaçadas em formato de DNA saindo das mãos até o corpo do inimigo no ar
			if elapsed >= dnaStartElapsed then
				local dnaProgress = math.clamp((elapsed - dnaStartElapsed) / math.max(0.1, explosionTime - dnaStartElapsed), 0.03, 1)
				local handsOrigin = originCF * Vector3.new(0, 1.65, -1.7)
				local dnaVec = targetPos - handsOrigin
				local dnaDir = if dnaVec.Magnitude > 0.05 then dnaVec.Unit else Vector3.new(0, 1, 0)
				local dnaSafeUp = if math.abs(dnaDir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
				local dnaRight = dnaDir:Cross(dnaSafeUp).Unit
				local dnaUp = dnaRight:Cross(dnaDir).Unit

				for sIdx = 1, 2 do
					local phaseOffset = (sIdx - 1) * math.pi
					local prevPt: Vector3? = nil
					for k = 0, dnaSegCount do
						local u = (k / dnaSegCount) * dnaProgress
						local twist = u * (3.25 * math.pi * 2) - elapsed * 13 + phaseOffset
						local helixRad = (math.sin(u * math.pi) * 3.1 + (1 - u) * 0.65) * (1 - (u * u * 0.65))
						local pt = handsOrigin:Lerp(targetPos, u)
							+ (dnaRight * math.cos(twist) + dnaUp * math.sin(twist)) * helixRad

						if prevPt then
							local seg = strands[sIdx][k]
							local delta = pt - prevPt
							local dist = delta.Magnitude
							if dist > 0.005 then
								seg.Size = Vector3.new(0.58, 0.58, dist + 0.16)
								seg.CFrame = CFrame.lookAt((prevPt + pt) * 0.5, pt)
								seg.Transparency = 0.08
							end
						end
						prevPt = pt
					end

					if prevPt then
						local tip = strandTips[sIdx]
						tip.CFrame = CFrame.new(prevPt)
						tip.Transparency = 0.05
						local emitter = tip:FindFirstChildOfClass("ParticleEmitter")
						if emitter then
							emitter.Enabled = true
						end
					end
				end
			end
		end)
	end)
end

function R15Animator.PlayGrabCutscene(
	attacker: Model,
	target: Model,
	skillId: string,
	originCF: CFrame,
	victimStartCF: CFrame,
	explosionTime: number,
	duration: number
)
	R15Animator.BindCharacter(attacker)
	R15Animator.BindCharacter(target)

	local now = os.clock()
	local attRig = rigs[attacker]
	if attRig then
		attRig.SkillStopped = false
		attRig.ActionStartPose = table.clone(attRig.LastPose)
		attRig.ActionName = "GrabAttacker"
		attRig.SkillId = skillId
		attRig.GrabOriginCF = originCF
		attRig.ActionDuration = duration
		attRig.ActionEnd = now + duration
	end

	local tgtRig = rigs[target]
	if tgtRig then
		tgtRig.SkillStopped = false
		tgtRig.GuardBrokenEnd = 0
		tgtRig.ActionStartPose = table.clone(tgtRig.LastPose)
		tgtRig.ActionName = "GrabVictim"
		tgtRig.SkillId = skillId
		tgtRig.GrabOriginCF = originCF
		tgtRig.VictimStartCF = victimStartCF
		tgtRig.ActionDuration = explosionTime
		tgtRig.ActionEnd = now + explosionTime
	end

	if skillId == "ExplodingFlameBlade" then
		spawnExplodingFlameBladeVFX(attacker, target, originCF, victimStartCF, explosionTime, duration)
	elseif skillId == "CursedRush" then
		YujiVFX.SpawnCursedRushCutscene(attacker, target, originCF, explosionTime)
	end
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

	if rig.ActionName == "GrabAttacker" then
		if rig.SkillId == "ExplodingFlameBlade" then
			return pack.GetExplodingFlameBladeAttackerPose(rig.Joints, elapsed)
		elseif rig.SkillId == "CursedRush" then
			return pack.GetCursedRushAttackerPose(rig.Joints, elapsed)
		end
	elseif rig.ActionName == "GrabVictim" then
		if rig.SkillId == "ExplodingFlameBlade" then
			return pack.GetExplodingFlameBladeVictimPose(rig.Joints, elapsed)
		elseif rig.SkillId == "CursedRush" then
			return pack.GetCursedRushVictimPose(rig.Joints, elapsed)
		end
	end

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

		if rig.SkillId == "WingAttack" then
			return pack.GetWingAttackPose(rig.Joints, elapsed)
		elseif rig.SkillId == "ManjiKick" then
			return pack.GetManjiKickPose(rig.Joints, elapsed)
		elseif rig.SkillId == "BlackFlash" then
			return pack.GetBlackFlashPose(rig.Joints, elapsed, rig.SkillWindup)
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

	-- PreRender atualiza a CFrame da vítima do grab a 60/120fps sem engasgo de rede
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for character, rig in rigs do
			if character.Parent
				and rig.Humanoid.Health > 0
				and rig.ActionName == "GrabVictim"
				and rig.GrabOriginCF
				and now < rig.ActionEnd
			then
				local elapsed = math.max(0, rig.ActionDuration - (rig.ActionEnd - now))
				if rig.SkillId == "CursedRush" then
					rig.RootPart.CFrame = GrabPaths.GetCursedRushVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
				else
					rig.RootPart.CFrame = GrabPaths.GetExplodingFlameBladeVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
				end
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
