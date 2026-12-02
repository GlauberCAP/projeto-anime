--!strict

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local GrabPaths = require(Shared:WaitForChild("GrabPaths"))
local AnimationPacks = require(Shared:WaitForChild("AnimationPacks"))
local CharacterRegistry = require(Shared:WaitForChild("Characters"))

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))
local NatsuVFX = require(script.Parent:WaitForChild("NatsuVFX"))
local YujiVFX = require(script.Parent:WaitForChild("YujiVFX"))
local AstaVFX = require(script.Parent:WaitForChild("AstaVFX"))
local GokuVFX = require(script.Parent:WaitForChild("GokuVFX"))
local NarutoVFX = require(script.Parent:WaitForChild("NarutoVFX"))
local IchigoVFX = require(script.Parent:WaitForChild("IchigoVFX"))
local LuffyVFX = require(script.Parent:WaitForChild("LuffyVFX"))
local JotaroVFX = require(script.Parent:WaitForChild("JotaroVFX"))
local GonVFX = require(script.Parent:WaitForChild("GonVFX"))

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
	Config: any,
	Pack: any,
	Joints: { [string]: JointInstance },
	JointCount: number,
	LastPose: { [string]: CFrame },
	WorkPose: { [string]: CFrame },
	ActionStartPose: { [string]: CFrame }?,
	Tracks: { [string]: AnimationTrack },
	ActionName: string?,
	ActionEnd: number,
	ActionDuration: number,
	HitstopEnd: number,
	HitstopFreezeAt: number,
	ComboStep: number,
	M1Variant: string,
	DashDirection: string,
	DoubleJumpDirection: string,
	SkillId: string,
	SkillWindup: number,
	SkillStopped: boolean,
	RasenganActiveUntil: number?,
	GuardBrokenEnd: number,
	HitReactionKind: string?,
	HitReactionStart: number,
	HitReactionEnd: number,
	GrabOriginCF: CFrame?,
	VictimStartCF: CFrame?,
	GrabTotalDuration: number?,
	GrabDropY: number?,
	DodgeEnd: number?,
	DodgeDuration: number?,
	DodgeSide: string?,
	RunningSound: Sound?,
	DefaultRunningVolume: number,
	LoggedCount: boolean,
}

local rigs: { [Model]: TrackedRig } = {}

local function isAnimJoint(inst: Instance?): boolean
	return inst ~= nil and (inst:IsA("AnimationConstraint") or inst:IsA("Motor6D"))
end

local function refreshRigPackCache(rig: TrackedRig)
	local charId = (rig.Character:GetAttribute("CharacterId") :: string?) or "Natsu"
	local cfg = CharacterRegistry.Get(charId)
	rig.Config = cfg
	if cfg and cfg.AnimationPack and AnimationPacks[cfg.AnimationPack] then
		rig.Pack = AnimationPacks[cfg.AnimationPack]
	else
		rig.Pack = AnimationPacks.BrawlerBase
	end
end

local function getCharacterConfig(character: Model): any
	local rig = rigs[character]
	if rig and rig.Config then
		return rig.Config
	end
	local charId = (character:GetAttribute("CharacterId") :: string?) or "Natsu"
	return CharacterRegistry.Get(charId)
end

local function getPackForCharacter(character: Model): any
	local rig = rigs[character]
	if rig and rig.Pack then
		return rig.Pack
	end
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

local function spawnGuardBreakStarsVFX(target: Model, duration: number)
	local head = (target:FindFirstChild("Head") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not head then
		return
	end

	local starParts: { Part } = {}
	local starCount = 4

	for _ = 1, starCount do
		local starHolder = Instance.new("Part")
		starHolder.Name = "GuardBreakStar"
		starHolder.Size = Vector3.new(0.2, 0.2, 0.2)
		starHolder.Anchored = true
		starHolder.CanCollide = false
		starHolder.Transparency = 1
		starHolder.Parent = game:GetService("Workspace")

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

local function clearRigActionsForPin(rig: TrackedRig)
	rig.ActionName = nil
	rig.ActionStartPose = nil
	rig.GrabOriginCF = nil
	rig.GrabTotalDuration = nil
	rig.ActionEnd = 0
	rig.GuardBrokenEnd = 0
	rig.HitReactionKind = nil
	rig.HitReactionStart = 0
	rig.HitReactionEnd = 0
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

	AnimeVFX.AttachCelOutline(character, Color3.fromRGB(14, 12, 20), 0.32)

	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") and desc:FindFirstAncestorOfClass("Accessory") then
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			desc.Massless = true
		end
	end
	character.DescendantAdded:Connect(function(inst: Instance)
		if inst:IsA("BasePart") and inst:FindFirstAncestorOfClass("Accessory") then
			inst.CanCollide = false
			inst.CanQuery = false
			inst.CanTouch = false
			inst.Massless = true
		end
	end)

	local rig: TrackedRig = {
		Character = character,
		Humanoid = humanoid,
		RootPart = root,
		Animator = humanoid:FindFirstChildOfClass("Animator"),
		Config = nil,
		Pack = nil,
		Joints = {},
		JointCount = 0,
		LastPose = {},
		WorkPose = {},
		ActionStartPose = nil,
		Tracks = {},
		ActionName = nil,
		ActionEnd = 0,
		ActionDuration = 0.48,
		HitstopEnd = 0,
		HitstopFreezeAt = 0,
		ComboStep = 1,
		M1Variant = "Normal",
		DashDirection = "Forward",
		DoubleJumpDirection = "Forward",
		SkillId = "",
		SkillWindup = 0.28,
		SkillStopped = false,
		GuardBrokenEnd = 0,
		HitReactionKind = nil,
		HitReactionStart = 0,
		HitReactionEnd = 0,
		GrabOriginCF = nil,
		VictimStartCF = nil,
		GrabTotalDuration = nil,
		GrabDropY = nil,
		RunningSound = nil,
		DefaultRunningVolume = 0.65,
		LoggedCount = false,
	}
	refreshRigPackCache(rig)
	refreshJoints(rig)
	rigs[character] = rig

	character:GetAttributeChangedSignal("CharacterId"):Connect(function()
		refreshRigPackCache(rig)
	end)

	character:GetAttributeChangedSignal("SurfacePinned"):Connect(function()
		if character:GetAttribute("SurfacePinned") == true then
			clearRigActionsForPin(rig)
		end
	end)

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

function R15Animator.PlayM1(character: Model, comboStep: number, variant: string?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local charId = character:GetAttribute("CharacterId") :: string?
	local config = getCharacterConfig(character)
	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	if charId == "Dummy" then
		local handName = if comboStep == 2
			then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
			elseif comboStep == 4 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
			else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")
		AnimeVFX.AttachLimbTrail(character, handName, Color3.fromRGB(255, 245, 225), Color3.fromRGB(255, 195, 95), if isFinisher then 0.30 else 0.18, 0.55)
	elseif config.VFXStyle == "CursedEnergy" then
		YujiVFX.SpawnM1Energy(character, comboStep)
	elseif config.VFXStyle == "AntiMagic" then
		AstaVFX.SpawnM1AntiMagic(character, comboStep)
	elseif config.VFXStyle == "SaiyanKi" then
		GokuVFX.SpawnM1Ki(character, comboStep)
	elseif config.VFXStyle == "ShinobiChakra" then
		NarutoVFX.SpawnM1Taijutsu(character, comboStep)
	elseif config.VFXStyle == "Reiatsu" then
		IchigoVFX.AttachSwordTrail(character, if isFinisher then 0.56 else 0.34, isFinisher)
		IchigoVFX.SpawnM1Reiatsu(character, comboStep)
	elseif config.VFXStyle == "Rubber" then
		LuffyVFX.SpawnM1Rubber(character, comboStep)
	elseif config.VFXStyle == "StandViolet" then
		JotaroVFX.SpawnM1Stand(character, comboStep)
	elseif config.VFXStyle == "NenAmber" then
		GonVFX.SpawnM1Nen(character, comboStep)
	else
		NatsuVFX.SpawnM1Fire(character, comboStep)
	end

	local slashDelay = if isFinisher then 0.19 else 0.07
	task.delay(slashDelay, function()
		if character.Parent then
			if charId == "Dummy" then
				local dummyRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if dummyRoot then
					AnimeVFX.SpawnCrescentSlash(dummyRoot.CFrame * CFrame.new(0, 0.2, -2.2), 1.0, 3.0, 120, 0.42, Color3.fromRGB(255, 245, 225), Color3.fromRGB(255, 195, 95), 0.15, 24)
				end
			elseif config.VFXStyle == "CursedEnergy" then
				YujiVFX.SpawnSlashVFX(character, comboStep)
			elseif config.VFXStyle == "AntiMagic" then
				AstaVFX.SpawnM1Slash(character, comboStep)
			elseif config.VFXStyle == "SaiyanKi" then
				GokuVFX.SpawnM1Burst(character, comboStep)
			elseif config.VFXStyle == "Reiatsu" then
				IchigoVFX.SpawnM1Slash(character, comboStep)
			elseif config.VFXStyle == "Fire" or config.VFXStyle == nil then
				NatsuVFX.SpawnM1Slash(character, comboStep)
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

	local duration = if isFinisher then 0.66 else 0.36
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "M1"
	rig.ComboStep = comboStep
	rig.M1Variant = variant or "Normal"
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration
end

function R15Animator.PlayDash(character: Model, direction: string)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local config = getCharacterConfig(character)
	local accent = if config and config.AccentColor then config.AccentColor else Color3.fromRGB(220, 235, 255)
	AnimeVFX.SpawnShockwaveRing(rig.RootPart.CFrame * CFrame.Angles(math.rad(90), 0, 0), 0.8, 4.4, 0.5, accent, 0.24)
	AnimeVFX.SpawnDustBurst(rig.RootPart.Position - Vector3.new(0, 2.2, 0), Color3.fromRGB(210, 214, 224), 5)
	task.spawn(function()
		for i = 1, 2 do
			if not character.Parent then
				break
			end
			AnimeVFX.SpawnAfterimage(character, accent, 0.20)
			if i < 2 then
				task.wait(0.10)
			end
		end
	end)

	local dir = direction or "Forward"
	local duration = if dir == "Back" then 0.52 else 0.44
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "Dash"
	rig.DashDirection = dir
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration
end

function R15Animator.PlayHitReaction(character: Model, variant: string, duration: number?, cancelCurrentAction: boolean?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end
	local now = os.clock()
	rig.HitReactionKind = variant
	rig.HitReactionStart = now
	rig.HitReactionEnd = now + (duration or 0.28)
	if cancelCurrentAction ~= false and (rig.ActionName == "M1" or rig.ActionName == "Dash") then
		rig.ActionName = nil
		rig.ActionStartPose = nil
	end
end

function R15Animator.PlayEvasive(character: Model, direction: string?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local dir = direction or "Back"
	local duration = Constants.Combat.EvasiveDuration
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "Dash"
	rig.DashDirection = dir
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration
	rig.HitReactionKind = nil
	rig.GuardBrokenEnd = 0

	local config = getCharacterConfig(character)
	local accent = if config and config.AccentColor then config.AccentColor else Color3.fromRGB(165, 235, 255)
	AnimeVFX.SpawnEvasiveBurst(character, accent)
end

function R15Animator.PlayDoubleJump(character: Model, direction: string?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end

	local config = getCharacterConfig(character)
	local accent = if config and config.AccentColor then config.AccentColor else Color3.fromRGB(255, 200, 120)
	local ringPos = rig.RootPart.Position - Vector3.new(0, 2.2, 0)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(ringPos), 0.7, 5.2, 0.55, accent, 0.26)
	AnimeVFX.SpawnSparkShards(ringPos, 7, Color3.fromRGB(255, 255, 255), accent, 16, 0.45, -0.25)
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

	-- Arrancada Amaldiçoada do Yuji [4]: aplica trilha sem prender rig.ActionName em "Skill" para manter animação de corrida livre
	if skillId == "CursedSprint" then
		YujiVFX.SpawnDashTrail(character, duration, false)
		return
	end

	rig.SkillStopped = false
	rig.ActionStartPose = table.clone(rig.LastPose)
	rig.ActionName = "Skill"
	rig.SkillId = skillId
	rig.SkillWindup = windup
	rig.ActionDuration = duration
	rig.ActionEnd = os.clock() + duration

	local cfg = getCharacterConfig(character)
	if
		skillId ~= "Roar"
		and skillId ~= "FuumaShuriken"
		and skillId ~= "FuumaThrow"
		and skillId ~= "FuumaKick"
		and skillId ~= "FuumaKunai"
	then
		local footPos = rig.RootPart.Position - Vector3.new(0, 2.2, 0)
		local accent = if cfg and cfg.AccentColor then cfg.AccentColor else Color3.fromRGB(255, 160, 70)
		AnimeVFX.SpawnDustBurst(footPos, nil, 5)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(footPos), 0.7, 4.4, 0.42, accent, 0.22)
	end

	if skillId == "Roar" then
		NatsuVFX.SpawnRoarFlamethrower(character, windup, duration, function()
			return rig.SkillStopped
		end)
	elseif skillId == "IronFist" then
		NatsuVFX.SpawnIronFistHand(character, duration)
	elseif skillId == "WingAttack" then
		NatsuVFX.SpawnWingAttackWhips(character, duration)
	elseif skillId == "DivergentFist" then
		local handName = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
		YujiVFX.AttachLimbEnergy(character, handName, duration, false)
	elseif skillId == "ManjiKick" then
		YujiVFX.SpawnManjiKickArc(character)
	elseif skillId == "ManjiDropkick" then
		YujiVFX.SpawnManjiKickArc(character)
		YujiVFX.SpawnDashTrail(character, duration * 0.72, false)
	elseif skillId == "CursedSprint" then
		YujiVFX.SpawnDashTrail(character, duration, false)
	elseif skillId == "BlackFlash" then
		local handName = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
		YujiVFX.AttachLimbEnergy(character, handName, duration, true)
	elseif skillId == "BlackHurricane" then
		AstaVFX.SpawnBlackHurricane(character, duration)
	elseif skillId == "BlackSlash" or skillId == "BlackMeteorite" or skillId == "AntiMagicDeflect" then
		AstaVFX.AttachSwordTrail(character, duration, skillId ~= "BlackSlash")
	elseif skillId == "MeteorFlurry" then
		local isK = character:GetAttribute("GokuKaioken") == true or character:GetAttribute("SkinId") == "Kaioken"
		local edgeCol = if isK then Color3.fromRGB(255, 42, 55) else Color3.fromRGB(255, 195, 65)
		local coreCol = Color3.fromRGB(255, 245, 200)
		for _, limb in { "RightHand", "LeftHand", "RightFoot", "LeftFoot" } do
			if character:FindFirstChild(limb) then
				AnimeVFX.AttachLimbTrail(character, limb, coreCol, edgeCol, duration, 0.78)
			end
		end
		GokuVFX.SpawnMeteorFlurryAura(character, duration, function()
			return rig.ActionName == "Skill" and rig.SkillId == "MeteorFlurry" and not rig.SkillStopped
		end)
	elseif skillId == "KaiokenAssault" then
		local handName = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
		AnimeVFX.AttachLimbTrail(character, handName, Color3.fromRGB(255, 220, 190), Color3.fromRGB(255, 42, 55), duration, 0.95)
		GokuVFX.SpawnKaiokenDash(character, duration, function()
			return rig.ActionName == "Skill" and rig.SkillId == "KaiokenAssault" and not rig.SkillStopped
		end)
	elseif skillId == "CloneRush" then
		NarutoVFX.SpawnSmokePoof(rig.RootPart.Position, 1.35)
	elseif skillId == "Rasengan" then
		NarutoVFX.SpawnRasenganCharge(character, windup, function()
			return rig.ActionName ~= "Skill" or rig.SkillStopped
		end)
	elseif skillId == "ShunpoStrike" or skillId == "GetsugaTensho" then
		IchigoVFX.AttachSwordTrail(character, duration, skillId ~= "ShunpoStrike")
	elseif skillId == "GetsugaGround" then
		IchigoVFX.SpawnGetsugaGround(character, 0.28, windup, duration)
	elseif skillId == "ShunpoOrbit" then
		IchigoVFX.AttachSwordTrail(character, duration, false)
	elseif skillId == "GomuBazooka" then
		LuffyVFX.SpawnGomuBazookaCharge(character, windup, function()
			return rig.ActionName ~= "Skill" or rig.SkillStopped
		end)
	elseif skillId == "GomuWhip" then
		LuffyVFX.SpawnGomuWhip(character, windup, duration, 18.5)
	elseif skillId == "JajankenRock" or skillId == "JajankenPaper" then
		local variant = if skillId == "JajankenRock" then "Rock" else "Paper"
		GonVFX.SpawnJajankenCharge(character, windup, variant, function()
			return rig.ActionName ~= "Skill" or rig.SkillStopped
		end)
	elseif skillId == "JajankenScissors" then
		local fwd = if rig.RootPart then rig.RootPart.CFrame.LookVector else Vector3.new(0, 0, -1)
		GonVFX.SpawnJajankenScissors(character, fwd, windup, duration)
	end
end

function R15Animator.PlaySkillDashStart(character: Model, skillId: string, duration: number, _critical: boolean?, burstTime: number?)
	local rig = rigs[character]
	if skillId == "IronFist" then
		NatsuVFX.SpawnIronFistDash(character, duration, function()
			return rig == nil or rig.ActionName ~= "SkillImpact"
		end)
	elseif skillId == "DivergentFist" then
		YujiVFX.SpawnDashTrail(character, duration, false)
	elseif skillId == "BlackFlash" then
		YujiVFX.SpawnDashTrail(character, duration, true)
	elseif skillId == "BlackMeteorite" then
		AstaVFX.SpawnBlackMeteoriteDash(character, duration, function()
			return rig == nil or rig.ActionName ~= "SkillImpact"
		end)
	elseif skillId == "KaiokenAssault" then
		GokuVFX.SpawnKaiokenDash(character, duration, function()
			return rig == nil or rig.ActionName ~= "SkillImpact"
		end)
	elseif skillId == "UzumakiBarrage" then
		NarutoVFX.SpawnUzumakiApproachDash(character, duration, burstTime, function()
			return rig == nil or rig.ActionName ~= "Skill" or rig.SkillStopped
		end)
	elseif skillId == "ShunpoStrike" then
		IchigoVFX.SpawnShunpoDash(character, duration)
	end
end

function R15Animator.PlaySkillImpact(character: Model, target: Model?, skillId: string, duration: number, blocked: boolean, critical: boolean?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if rig then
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
			NatsuVFX.SpawnEnemyFlameTrail(target)
		elseif skillId == "DivergentFist" and not blocked then
			YujiVFX.SpawnDivergentChargeOnTarget(target, 0.38)
		elseif skillId == "BlackFlash" then
			YujiVFX.SpawnBlackFlashBurst(target, critical == true)
		elseif skillId == "BlackMeteorite" and not blocked then
			AstaVFX.SpawnBlackMeteoriteImpact(target)
		elseif skillId == "KaiokenAssault" and not blocked then
			GokuVFX.SpawnM1Burst(character, 5)
		elseif skillId == "Rasengan" and not blocked then
			local skin = character:GetAttribute("SkinId")
			NarutoVFX.SpawnRasenganImpact(target, skin == "KyuubiChakra")
		end
	end
end

function R15Animator.PlayAntiMagicSlashWave(startPos: Vector3, aimDir: Vector3, distance: number, duration: number, projId: string?)
	AstaVFX.SpawnAntiMagicSlashWave(startPos, aimDir, distance, duration, projId)
end

function R15Animator.PlayKiShot(startPos: Vector3, aimDir: Vector3, distance: number, duration: number, isKaioken: boolean, projId: string?)
	GokuVFX.SpawnKiShot(startPos, aimDir, distance, duration, isKaioken, projId)
end

function R15Animator.PlayAstaDeflect(defender: Model, pos: Vector3, reflected: boolean)
	AstaVFX.SpawnDeflectFlash(defender, pos, reflected)
end

function R15Animator.CancelProjectile(projId: string, hitPos: Vector3?)
	AstaVFX.StopAntiMagicSlashWave(projId, hitPos)
	IchigoVFX.StopGetsugaWave(projId, hitPos)
	GokuVFX.StopKiShot(projId, hitPos)
	GonVFX.StopJajankenPaper(projId, hitPos)
	NarutoVFX.StopFuumaProjectile(projId, hitPos)
	NarutoVFX.StopKunaiProjectile(projId, hitPos)
end

function R15Animator.PlayKamehamehaCharge(character: Model, maxHold: number)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	GokuVFX.SpawnKamehamehaCharge(character, maxHold, function()
		return rig == nil or rig.SkillStopped or rig.ActionName ~= "Skill" or rig.SkillId ~= "Kamehameha"
	end)
end

function R15Animator.PlayKamehameha(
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
	GokuVFX.SpawnKamehameha(character, originPos, aimDir, chargeTime, range, beamDuration, scaleMult, exactDiam, wallStopPos, wallStopNormal)
end

function R15Animator.PlayKaiokenStart(character: Model, duration: number)
	GokuVFX.StartKaiokenAura(character, duration)
end

function R15Animator.PlaySuperSpeedStart(character: Model, duration: number)
	GokuVFX.StartSuperSpeedMode(character, duration)
end

function R15Animator.PlaySpeedDodge(target: Model, side: string, duration: number)
	R15Animator.BindCharacter(target)
	local rig = rigs[target]
	if rig then
		rig.DodgeSide = side
		rig.DodgeDuration = duration
		rig.DodgeEnd = os.clock() + duration
	end
	GokuVFX.SpawnSuperSpeedDodge(target, side)
end

function R15Animator.PlaySpiritBomb(character: Model, chargeTime: number, startPos: Vector3, impactPos: Vector3, travelTime: number)
	GokuVFX.SpawnSpiritBomb(character, chargeTime, startPos, impactPos, travelTime)
end

function R15Animator.PlayCloneRush(character: Model, startPos: Vector3, aimDir: Vector3, range: number, duration: number)
	NarutoVFX.SpawnCloneRush(character, startPos, aimDir, range, duration)
end

function R15Animator.PlayRasenganReady(character: Model, duration: number)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if rig then
		if rig.ActionName == "Skill" and rig.SkillId == "Rasengan" then
			rig.ActionName = nil
			rig.ActionStartPose = nil
		end
		rig.RasenganActiveUntil = os.clock() + duration
	end
	local isRed = character:GetAttribute("SkinId") == "KyuubiChakra"
	NarutoVFX.AttachRasenganOrb(character, duration, isRed)
end

function R15Animator.PlayRasenganExpire(character: Model, shrink: boolean)
	local rig = rigs[character]
	if rig then
		rig.RasenganActiveUntil = nil
	end
	NarutoVFX.DismissRasenganOrb(character, shrink)
end

function R15Animator.PlayRasenganSpin(target: Model, duration: number, isRedKyuubi: boolean?)
	R15Animator.BindCharacter(target)
	local rig = rigs[target]
	if rig then
		rig.ActionStartPose = table.clone(rig.LastPose)
		rig.ActionName = "RasenganVictim"
		rig.SkillId = "Rasengan"
		rig.GrabOriginCF = nil
		rig.VictimStartCF = nil
		rig.ActionDuration = duration
		rig.ActionEnd = os.clock() + duration
	end
	NarutoVFX.SpawnRasenganSpinTarget(target, duration, isRedKyuubi)
end

function R15Animator.PlayRasenganWallImpact(
	hitPos: Vector3,
	wallNormal: Vector3,
	wallColor: Color3?,
	wallMaterial: Enum.Material?,
	isRedKyuubi: boolean?
)
	NarutoVFX.SpawnRasenganWallImpact(hitPos, wallNormal, wallColor, wallMaterial, isRedKyuubi)
end

function R15Animator.PlayFuumaDenseSmoke(character: Model, duration: number)
	NarutoVFX.SpawnDenseSmokeScreen(character, duration)
end

function R15Animator.PlayFuumaHandHold(character: Model, duration: number, isRedKyuubi: boolean?)
	NarutoVFX.AttachFuumaHand(character, duration, isRedKyuubi)
end

function R15Animator.PlayFuumaProjectile(
	projId: string,
	startPos: Vector3,
	aimDir: Vector3,
	distance: number,
	duration: number,
	isRedKyuubi: boolean?
)
	NarutoVFX.SpawnFuumaProjectile(projId, startPos, aimDir, distance, duration, isRedKyuubi)
end

function R15Animator.StopFuumaProjectile(projId: string, hitPos: Vector3?)
	NarutoVFX.StopFuumaProjectile(projId, hitPos)
end

function R15Animator.StickFuumaProjectile(
	projId: string,
	target: Model,
	aimDir: Vector3,
	duration: number,
	isRedKyuubi: boolean?
)
	NarutoVFX.StickFuumaProjectile(projId, target, aimDir, duration, isRedKyuubi)
end

function R15Animator.SpawnFuumaGrindBurst(target: Model, aimDir: Vector3, isRedKyuubi: boolean?)
	NarutoVFX.SpawnFuumaGrindBurst(target, aimDir, isRedKyuubi)
end

function R15Animator.PlayFuumaTransform(character: Model, active: boolean, isRedKyuubi: boolean?, playSmoke: boolean?)
	NarutoVFX.SetFuumaTransformed(character, active, isRedKyuubi, playSmoke)
end

function R15Animator.PlayKunaiProjectile(
	projId: string,
	startPos: Vector3,
	aimDir: Vector3,
	distance: number,
	duration: number,
	isRedKyuubi: boolean?
)
	NarutoVFX.SpawnKunaiProjectile(projId, startPos, aimDir, distance, duration, isRedKyuubi)
end

function R15Animator.StopKunaiProjectile(projId: string, hitPos: Vector3?)
	NarutoVFX.StopKunaiProjectile(projId, hitPos)
end

function R15Animator.PlayGetsugaWave(startPos: Vector3, aimDir: Vector3, travelDistance: number, duration: number, bankaiColors: boolean, projId: string?)
	IchigoVFX.SpawnGetsugaWave(startPos, aimDir, travelDistance, duration, bankaiColors, projId)
end

function R15Animator.PlayShunpoBlink(character: Model, vanishPos: Vector3, aimDir: Vector3, vanishDuration: number, noSlash: boolean?)
	IchigoVFX.SpawnShunpoBlink(character, vanishPos, aimDir, vanishDuration, noSlash)
end

function R15Animator.PlayOrbitAfterimage(character: Model, ghostCF: CFrame, targetPos: Vector3, duration: number)
	IchigoVFX.SpawnOrbitAfterimage(character, ghostCF, targetPos, duration)
end

function R15Animator.PlayOrbitStart(character: Model, vanishPos: Vector3, aimDir: Vector3)
	IchigoVFX.StartContinuousOrbitInvis(character, vanishPos, aimDir)
end

function R15Animator.PlayOrbitFlash(character: Model, targetPos: Vector3, visibleDuration: number, afterimageDuration: number)
	IchigoVFX.FlashOrbitVisibleAndClone(character, targetPos, visibleDuration, afterimageDuration)
end

function R15Animator.EndShunpoOrbit(character: Model)
	IchigoVFX.StopContinuousOrbitInvis(character)
end

function R15Animator.PlayGomuPistol(character: Model, aimDir: Vector3, range: number, duration: number)
	LuffyVFX.SpawnGomuPistol(character, aimDir, range, duration)
end

function R15Animator.PlayGomuBazookaSlam(character: Model, aimDir: Vector3, duration: number)
	LuffyVFX.SpawnGomuBazookaSlam(character, aimDir, duration)
end

function R15Animator.PlayGomuGatlingWindup(character: Model, windup: number, isStoppedFn: (() -> boolean)?)
	LuffyVFX.SpawnGomuGatlingWindup(character, windup, isStoppedFn)
end

function R15Animator.PlayGomuGatling(character: Model, aimDir: Vector3, duration: number)
	LuffyVFX.SpawnGomuGatling(character, aimDir, duration)
end

function R15Animator.PlayStarFinger(character: Model, aimDir: Vector3, range: number, duration: number)
	JotaroVFX.SpawnStarFinger(character, aimDir, range, duration)
end

function R15Animator.PlayStarBreaker(character: Model, aimDir: Vector3, windup: number, totalDuration: number)
	JotaroVFX.SpawnStarBreaker(character, aimDir, windup, totalDuration)
end

function R15Animator.PlayOraBarrage(character: Model, aimDir: Vector3, duration: number)
	JotaroVFX.SpawnOraBarrage(character, aimDir, duration)
end

function R15Animator.PlayStarInhale(character: Model, aimDir: Vector3, range: number, duration: number)
	JotaroVFX.SpawnStarInhale(character, aimDir, range, duration)
end

function R15Animator.PlayJajankenRockImpact(pos: Vector3, aimDir: Vector3)
	GonVFX.SpawnJajankenRockImpact(pos, aimDir)
end

function R15Animator.PlayJajankenPaper(projId: string, startPos: Vector3, aimDir: Vector3, distance: number, duration: number)
	GonVFX.SpawnJajankenPaper(projId, startPos, aimDir, distance, duration)
end

function R15Animator.StopJajankenPaper(projId: string, hitPos: Vector3?)
	GonVFX.StopJajankenPaper(projId, hitPos)
end

function R15Animator.PlayFloorFlip(originCF: CFrame, slabColor: Color3, slabMaterial: Enum.Material, distance: number, duration: number)
	GonVFX.SpawnFloorFlip(originCF, slabColor, slabMaterial, distance, duration)
end

function R15Animator.PlayWingWhipFirePatches(patches: { { Pos: Vector3, Normal: Vector3, Radius: number } }, duration: number)
	NatsuVFX.PlayWingWhipFirePatches(patches, duration)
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
	NatsuVFX.PlayWingGroundFire(startPos, aimDir, slamPos, length, width, duration, isGrounded)
end

function R15Animator.PlayGuardBreak(character: Model, duration: number)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if rig then
		rig.ActionName = nil
		rig.ActionStartPose = nil
		rig.GuardBrokenEnd = os.clock() + duration
	end
	AnimeVFX.FlashCharacterRim(character, Color3.fromRGB(255, 65, 65), 0.35)
	spawnGuardBreakStarsVFX(character, duration)
end

function R15Animator.StopSkill(character: Model, skillId: string, recovery: number)
	if skillId == "ShunpoOrbit" then
		IchigoVFX.StopContinuousOrbitInvis(character)
	end
	local rig = rigs[character]
	if not rig or rig.ActionName ~= "Skill" or rig.SkillId ~= skillId then
		return
	end

	rig.SkillStopped = true
	local now = os.clock()
	local rec = math.max(0.05, recovery)
	if skillId == "UzumakiBarrage" then
		rig.ActionStartPose = table.clone(rig.LastPose)
		rig.ActionDuration = rec
		rig.ActionEnd = now + rec
		return
	end
	local elapsed = math.max(rig.SkillWindup + 0.14, rig.ActionDuration - (rig.ActionEnd - now))
	rig.ActionDuration = elapsed + rec
	rig.ActionEnd = now + rec
end

function R15Animator.PlayGrabCutscene(
	attacker: Model,
	target: Model,
	skillId: string,
	originCF: CFrame,
	victimStartCF: CFrame,
	explosionTime: number,
	duration: number,
	groundDropY: number?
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
		attRig.GrabTotalDuration = duration
		attRig.GrabDropY = groundDropY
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
		tgtRig.GrabTotalDuration = duration
		tgtRig.GrabDropY = groundDropY
		tgtRig.ActionDuration = explosionTime
		tgtRig.ActionEnd = now + explosionTime
	end

	if skillId == "ExplodingFlameBlade" then
		NatsuVFX.SpawnExplodingFlameBlade(attacker, target, originCF, victimStartCF, explosionTime)
	elseif skillId == "CursedRush" then
		YujiVFX.SpawnCursedRushCutscene(attacker, target, originCF, explosionTime)
	elseif skillId == "BlackDivider" then
		AstaVFX.SpawnBlackDividerCutscene(attacker, target, originCF, explosionTime)
	elseif skillId == "UzumakiBarrage" then
		NarutoVFX.SpawnUzumakiCutscene(attacker, target, originCF, duration, groundDropY)
	elseif skillId == "KyuubiFury" then
		NarutoVFX.SpawnKyuubiFuryCutscene(attacker, target, originCF, explosionTime)
	elseif skillId == "TensaGetsuga" then
		IchigoVFX.SpawnTensaGetsugaCutscene(attacker, target, originCF, explosionTime)
	elseif skillId == "KaiokenAssault" then
		GokuVFX.SpawnKaiokenGrabCutscene(attacker, target, originCF, explosionTime)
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
		local animJoint: any = joint
		animJoint.Transform = blendedOffset
	end
end

function R15Animator.ApplySurfacePin(character: Model, pinCF: CFrame?)
	R15Animator.BindCharacter(character)
	local rig = rigs[character]
	if not rig then
		return
	end
	clearRigActionsForPin(rig)
	if pinCF and rig.RootPart.Parent then
		rig.RootPart.AssemblyLinearVelocity = Vector3.zero
		rig.RootPart.AssemblyAngularVelocity = Vector3.zero
		rig.RootPart.CFrame = pinCF
	end
	applyPose(rig, AnimationPacks.BrawlerBase.SurfacePinned(), 1)
end

local function lerpPoseTables(a: { [string]: CFrame }, b: { [string]: CFrame }, t: number, outPose: { [string]: CFrame }?): { [string]: CFrame }
	local result: { [string]: CFrame } = outPose or {}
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
		rig.GrabOriginCF = nil
		return nil
	end

	local pack = getPackForCharacter(rig.Character)
	local elapsed = rig.ActionDuration - (rig.ActionEnd - animClock)
	local p = math.clamp(elapsed / rig.ActionDuration, 0, 1)

	if rig.ActionName == "GrabAttacker" then
		if rig.SkillId == "ExplodingFlameBlade" then
			return (pack.GetExplodingFlameBladeAttackerPose or AnimationPacks.BrawlerBase.GetExplodingFlameBladeAttackerPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "CursedRush" then
			return (pack.GetCursedRushAttackerPose or AnimationPacks.YujiStyle.GetCursedRushAttackerPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "BlackDivider" then
			return (pack.GetBlackDividerAttackerPose or AnimationPacks.AstaStyle.GetBlackDividerAttackerPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "UzumakiBarrage" then
			local fn = pack.GetUzumakiBarrageAttackerPose or AnimationPacks.NarutoStyle.GetUzumakiBarrageAttackerPose
			local targetPose = fn(rig.Joints, elapsed, rig.GrabTotalDuration)
			if elapsed < 0.09 and rig.ActionStartPose then
				return lerpPoseTables(rig.ActionStartPose, targetPose, pack.EaseOutCubic(elapsed / 0.09), rig.WorkPose)
			end
			return targetPose
		elseif rig.SkillId == "KyuubiFury" then
			return (pack.GetKyuubiFuryAttackerPose or AnimationPacks.NarutoStyle.GetKyuubiFuryAttackerPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "TensaGetsuga" then
			return (pack.GetTensaGetsugaAttackerPose or AnimationPacks.IchigoStyle.GetTensaGetsugaAttackerPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "KaiokenAssault" then
			return (pack.GetKaiokenAssaultAttackerPose or AnimationPacks.GokuStyle.GetKaiokenAssaultAttackerPose)(rig.Joints, elapsed)
		end
	elseif rig.ActionName == "GrabVictim" then
		if rig.SkillId == "ExplodingFlameBlade" then
			return (pack.GetExplodingFlameBladeVictimPose or AnimationPacks.BrawlerBase.GetExplodingFlameBladeVictimPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "CursedRush" then
			return (pack.GetCursedRushVictimPose or AnimationPacks.YujiStyle.GetCursedRushVictimPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "BlackDivider" then
			return (pack.GetBlackDividerVictimPose or AnimationPacks.AstaStyle.GetBlackDividerVictimPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "UzumakiBarrage" then
			return (pack.GetUzumakiBarrageVictimPose or AnimationPacks.NarutoStyle.GetUzumakiBarrageVictimPose)(rig.Joints, elapsed, rig.GrabTotalDuration)
		elseif rig.SkillId == "KyuubiFury" then
			return (pack.GetKyuubiFuryVictimPose or AnimationPacks.NarutoStyle.GetKyuubiFuryVictimPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "TensaGetsuga" then
			return (pack.GetTensaGetsugaVictimPose or AnimationPacks.IchigoStyle.GetTensaGetsugaVictimPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "KaiokenAssault" then
			return (pack.GetKaiokenAssaultVictimPose or AnimationPacks.GokuStyle.GetKaiokenAssaultVictimPose)(rig.Joints, elapsed)
		end
	elseif rig.ActionName == "RasenganVictim" then
		return AnimationPacks.NarutoStyle.GetRasenganVictimSpinPose(elapsed)
	end

	local currentState = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle
	if currentState == Constants.States.Blocking then
		rig.ActionName = nil
		rig.ActionStartPose = nil
		return nil
	end

	if rig.ActionName == "SkillImpact" then
		local impactPose = pack.GetSkillImpactPose(rig.Joints, rig.SkillId)
		local idlePose = pack.Idle(rig.Joints, animClock)
		local startPose = rig.ActionStartPose or idlePose
		if p < 0.22 then
			return lerpPoseTables(startPose, impactPose, pack.EaseOutCubic(p / 0.22), rig.WorkPose)
		elseif p < 0.72 then
			return impactPose
		else
			return lerpPoseTables(impactPose, idlePose, pack.EaseInOutSine((p - 0.72) / 0.28), rig.WorkPose)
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
		elseif rig.SkillId == "ManjiDropkick" then
			return (pack.GetManjiDropkickPose or pack.GetManjiKickPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "MeteorFlurry" then
			return (pack.GetMeteorFlurryPose or AnimationPacks.GokuStyle.GetMeteorFlurryPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "KaiokenAssault" then
			return (pack.GetKaiokenFlightPose or AnimationPacks.GokuStyle.GetKaiokenFlightPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "GokuExhausted" then
			return (pack.GetExhaustedPose or AnimationPacks.GokuStyle.GetExhaustedPose)(rig.Joints, elapsed)
		elseif rig.SkillId == "BlackFlash" then
			return pack.GetBlackFlashPose(rig.Joints, elapsed, rig.SkillWindup)
		elseif rig.SkillId == "BlackHurricane" then
			return pack.GetBlackHurricanePose(rig.Joints, elapsed, rig.ActionDuration)
		elseif rig.SkillId == "GetsugaGround" then
			return pack.GetGetsugaGroundPose(rig.Joints, elapsed, rig.SkillWindup)
		elseif rig.SkillId == "Rasengan" then
			return (pack.GetRasenganFormPose or AnimationPacks.NarutoStyle.GetRasenganFormPose)(rig.Joints, elapsed, rig.SkillWindup)
		elseif rig.SkillId == "FuumaShuriken" then
			return (pack.GetFuumaSealPose or AnimationPacks.NarutoStyle.GetFuumaSealPose)(rig.Joints, elapsed, rig.ActionDuration)
		elseif rig.SkillId == "FuumaThrow" then
			return (pack.GetFuumaThrowPose or AnimationPacks.NarutoStyle.GetFuumaThrowPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "FuumaKick" then
			return (pack.GetFuumaKickPose or AnimationPacks.NarutoStyle.GetFuumaKickPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "FuumaKunai" then
			return (pack.GetFuumaKunaiThrowPose or AnimationPacks.NarutoStyle.GetFuumaKunaiThrowPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "ShunpoOrbit" then
			return pack.GetShunpoOrbitPose(rig.Joints, animClock)
		elseif rig.SkillId == "GomuGatling" then
			return (pack.GetGomuGatlingPose or AnimationPacks.LuffyStyle.GetGomuGatlingPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "OraBarrage" then
			return (pack.GetOraBarragePose or AnimationPacks.JotaroStyle.GetOraBarragePose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "GomuWhip" then
			return (pack.GetGomuWhipPose or AnimationPacks.LuffyStyle.GetGomuWhipPose)(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration)
		elseif rig.SkillId == "UzumakiBarrage" then
			if rig.SkillStopped then
				local idlePose = pack.Idle(rig.Joints, animClock)
				return lerpPoseTables(rig.ActionStartPose or idlePose, idlePose, pack.EaseInOutSine(p), rig.WorkPose)
			end
			local approachFn = pack.GetUzumakiApproachPose or AnimationPacks.NarutoStyle.GetUzumakiApproachPose
			return approachFn(rig.Joints, elapsed, rig.SkillWindup, rig.ActionDuration, animClock)
		elseif rig.SkillId == "BlackMeteorite" then
			local dashPose = pack.GetBlackMeteoriteDashPose(rig.Joints, math.max(0, elapsed - rig.SkillWindup))
			if elapsed < rig.SkillWindup then
				local idlePose = pack.Idle(rig.Joints, animClock)
				local startPose = rig.ActionStartPose or idlePose
				return lerpPoseTables(startPose, dashPose, pack.EaseOutCubic(math.clamp(elapsed / math.max(0.01, rig.SkillWindup), 0, 1)), rig.WorkPose)
			end
			return dashPose
		end

		local prepPose, channelPose, recoveryPose = pack.GetSkillKeyframes(rig.Joints, rig.SkillId, animClock)
		local idlePose = pack.Idle(rig.Joints, animClock)
		local startPose = rig.ActionStartPose or idlePose
		local windup = rig.SkillWindup
		local recoverStart = math.max(windup + 0.14, rig.ActionDuration - 0.22)

		if elapsed < windup then
			return lerpPoseTables(startPose, prepPose, pack.EaseOutCubic(math.clamp(elapsed / windup, 0, 1)), rig.WorkPose)
		elseif elapsed < windup + 0.14 then
			return lerpPoseTables(prepPose, channelPose, pack.EaseOutCubic(math.clamp((elapsed - windup) / 0.14, 0, 1)), rig.WorkPose)
		elseif elapsed < recoverStart then
			return channelPose
		else
			local rem = math.max(0.01, rig.ActionDuration - recoverStart)
			local u = math.clamp((elapsed - recoverStart) / rem, 0, 1)
			if u < 0.55 then
				return lerpPoseTables(channelPose, recoveryPose, pack.EaseInOutSine(u / 0.55), rig.WorkPose)
			end
			return lerpPoseTables(recoveryPose, idlePose, pack.EaseInOutSine((u - 0.55) / 0.45), rig.WorkPose)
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
			return lerpPoseTables(rig.ActionStartPose, flipPose, pack.EaseOutCubic(p / 0.15), rig.WorkPose)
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
			return lerpPoseTables(startPose, takeoffPose, pack.EaseOutCubic(p / 0.16), rig.WorkPose)
		elseif p < 0.62 then
			return lerpPoseTables(takeoffPose, midPose, pack.EaseOutCubic((p - 0.16) / 0.46), rig.WorkPose)
		elseif p < 0.84 then
			return lerpPoseTables(midPose, landingPose, pack.EaseInOutCubic((p - 0.62) / 0.22), rig.WorkPose)
		else
			return lerpPoseTables(landingPose, idlePose, pack.EaseInOutSine((p - 0.84) / 0.16), rig.WorkPose)
		end
	end

	local guardPose, windupPose, peakPose, followPose
	if rig.M1Variant == "Uptilt" or rig.M1Variant == "AirSlam" or rig.M1Variant == "HighLauncher" then
		guardPose, windupPose, peakPose, followPose = AnimationPacks.BrawlerBase.GetAerialVariantKeyframes(rig.Joints, rig.M1Variant)
	else
		guardPose, windupPose, peakPose, followPose = pack.GetM1Keyframes(rig.Joints, rig.ComboStep)
	end
	local startPose = rig.ActionStartPose or guardPose

	if rig.ComboStep >= Constants.Combat.MaxCombo then
		if elapsed < 0.13 then
			return lerpPoseTables(startPose, windupPose, pack.EaseOutCubic(elapsed / 0.13), rig.WorkPose)
		elseif elapsed < 0.26 then
			return lerpPoseTables(windupPose, peakPose, pack.EaseOutCubic((elapsed - 0.13) / 0.13), rig.WorkPose)
		elseif elapsed < 0.48 then
			return lerpPoseTables(peakPose, followPose, pack.EaseInOutSine((elapsed - 0.26) / 0.22), rig.WorkPose)
		else
			return lerpPoseTables(followPose, guardPose, pack.EaseInOutSine(math.clamp((elapsed - 0.48) / math.max(0.05, rig.ActionDuration - 0.48), 0, 1)), rig.WorkPose)
		end
	end

	if p < 0.24 then
		return lerpPoseTables(startPose, windupPose, pack.EaseOutCubic(p / 0.24), rig.WorkPose)
	elseif p < 0.46 then
		return lerpPoseTables(windupPose, peakPose, pack.EaseOutQuint((p - 0.24) / 0.22), rig.WorkPose)
	elseif p < 0.72 then
		return lerpPoseTables(peakPose, followPose, pack.EaseInOutCubic((p - 0.46) / 0.26), rig.WorkPose)
	else
		return lerpPoseTables(followPose, guardPose, pack.EaseInOutSine((p - 0.72) / 0.28), rig.WorkPose)
	end
end

local function computeStateOffsets(rig: TrackedRig, now: number): { [string]: CFrame }
	local pack = getPackForCharacter(rig.Character)
	local state = (rig.Character:GetAttribute("State") :: string?) or Constants.States.Idle

	if state == Constants.States.Blocking then
		local blockPose = pack.Block(rig.Joints)
		if rig.HitReactionKind == "BlockRecoil" and now < rig.HitReactionEnd then
			local dur = math.max(0.05, rig.HitReactionEnd - rig.HitReactionStart)
			local u = math.clamp((now - rig.HitReactionStart) / dur, 0, 1)
			local recoilPose = AnimationPacks.BrawlerBase.GetHitReactionPose(rig.Joints, "BlockRecoil", now)
			local alpha = if u < 0.24 then pack.EaseOutCubic(u / 0.24) else (1 - pack.EaseInOutSine((u - 0.24) / 0.76))
			return lerpPoseTables(blockPose, recoilPose, alpha, rig.WorkPose)
		end
		return blockPose
	elseif state == Constants.States.Dashing then
		local dashDir = (rig.Character:GetAttribute("DashDirection") :: string?) or "Forward"
		return pack.Dash(rig.Joints, dashDir)
	elseif state == Constants.States.Stunned or state == Constants.States.Ragdolled then
		if rig.Character:GetAttribute("GokuExhausted") == true then
			return (pack.GetExhaustedPose or AnimationPacks.GokuStyle.GetExhaustedPose)(rig.Joints, now)
		end
		if now < rig.GuardBrokenEnd then
			return pack.GuardBroken(rig.Joints, now)
		end
		local baseStun = pack.Stunned(rig.Joints, now)
		if rig.HitReactionKind and rig.HitReactionKind ~= "BlockRecoil" and now < rig.HitReactionEnd then
			local dur = math.max(0.05, rig.HitReactionEnd - rig.HitReactionStart)
			local u = math.clamp((now - rig.HitReactionStart) / dur, 0, 1)
			local reactPose = AnimationPacks.BrawlerBase.GetHitReactionPose(rig.Joints, rig.HitReactionKind, now)
			local alpha = if u < 0.18 then pack.EaseOutCubic(u / 0.18) else (1 - pack.EaseInOutSine((u - 0.18) / 0.82))
			return lerpPoseTables(baseStun, reactPose, alpha, rig.WorkPose)
		end
		return baseStun
	end

	-- Esquiva lateral da Velocidade Máxima do Goku (sobrepõe pose em deslocamento sem travar movimento)
	if rig.DodgeEnd and rig.DodgeDuration and rig.DodgeSide and now < rig.DodgeEnd then
		local u = 1 - ((rig.DodgeEnd - now) / math.max(0.05, rig.DodgeDuration))
		return AnimationPacks.GokuStyle.GetSpeedDodgePose(rig.Joints, rig.DodgeSide, u)
	end

	local velocity = rig.RootPart.AssemblyLinearVelocity
	local flatSpeed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude

	-- Arrancada Amaldiçoada do Yuji: sempre aplica animação fluida de corrida na velocidade 2x
	if rig.Character:GetAttribute("YujiSprinting") == true then
		return pack.Run(rig.Joints, now, math.max(flatSpeed, 48))
	end
	local humState = rig.Humanoid:GetState()

	local rasenganActive = (rig.Character:GetAttribute("RasenganActive") == true)
		or (rig.RasenganActiveUntil ~= nil and now < rig.RasenganActiveUntil)
	if rasenganActive then
		if humState == Enum.HumanoidStateType.Jumping or humState == Enum.HumanoidStateType.Freefall then
			local p = table.clone(pack.Jump(rig.Joints))
			if flatSpeed > 2 then
				local rootRot = (p.Root or CFrame.identity).Rotation
				local waistRot = (p.Waist or CFrame.identity).Rotation
				p.RightShoulder = (rootRot * waistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0)
				p.RightElbow = pack.ElbowBend(0)
				p.RightWrist = CFrame.identity
			else
				local armPose = AnimationPacks.NarutoStyle.GetRasenganIdlePose(rig.Joints, now)
				p.RightShoulder = armPose.RightShoulder
				p.RightElbow = armPose.RightElbow
				p.RightWrist = armPose.RightWrist
			end
			return p
		elseif flatSpeed > 2 then
			return AnimationPacks.NarutoStyle.GetRasenganRunPose(rig.Joints, now, math.max(flatSpeed, 28))
		end
		return AnimationPacks.NarutoStyle.GetRasenganIdlePose(rig.Joints, now)
	end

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
	running.PlaybackSpeed = if flatSpeed > 20 then 1.85 else 1.15
end

function R15Animator.Start()
	task.spawn(function()
		local s = Instance.new("Sound")
		s.SoundId = Constants.Sounds.DoubleJump
		pcall(function()
			ContentProvider:PreloadAsync({ s })
		end)
		s:Destroy()
	end)

	local lodTick = 0
	RunService.PreSimulation:Connect(function(dt: number)
		local now = os.clock()
		lodTick += 1
		local stateAlpha = math.clamp(dt * 12, 0, 1)
		local cam = Workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else nil

		for character, rig in rigs do
			if not character.Parent or rig.Humanoid.Health <= 0 then
				continue
			end

			-- LOD leve para dezenas de personagens distantes fora de combate ativo
			if camPos and not rig.ActionName then
				local distSq = (rig.RootPart.Position - camPos)
				if (distSq.X * distSq.X + distSq.Y * distSq.Y + distSq.Z * distSq.Z) > 18225 then
					if lodTick % 3 ~= 0 then
						continue
					end
				end
			end

			if rig.JointCount < #JOINT_SPECS then
				refreshJoints(rig)
			end

			if character:GetAttribute("SurfacePinned") == true then
				clearRigActionsForPin(rig)
				applyPose(rig, AnimationPacks.BrawlerBase.SurfacePinned(), 1)
				continue
			end

			if character:GetAttribute("PhysicsRagdoll") == true then
				rig.ActionName = nil
				rig.ActionStartPose = nil
				rig.GrabOriginCF = nil
				table.clear(rig.LastPose)
				local rootJoint = rig.Joints.Root
				if rootJoint and rootJoint.Parent then
					local animJoint: any = rootJoint
					animJoint.Transform = CFrame.identity
				end
				continue
			end

			local actionOffsets = computeActionOffsets(rig, now)
			if actionOffsets then
				applyPose(rig, actionOffsets, 1)
			else
				local isDodging = rig.DodgeEnd ~= nil and now < (rig.DodgeEnd :: number)
				applyPose(rig, computeStateOffsets(rig, now), if isDodging then 1 else stateAlpha)
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for character, rig in rigs do
			if character.Parent
				and rig.Humanoid.Health > 0
				and character:GetAttribute("SurfacePinned") ~= true
				and rig.GrabOriginCF
				and now < rig.ActionEnd
			then
				local elapsed = math.max(0, rig.ActionDuration - (rig.ActionEnd - now))
				if rig.ActionName == "GrabAttacker" and rig.SkillId == "UzumakiBarrage" then
					rig.RootPart.CFrame = GrabPaths.GetUzumakiBarrageAttackerCFrame(rig.GrabOriginCF, elapsed, rig.GrabTotalDuration, rig.GrabDropY)
				elseif rig.ActionName == "GrabVictim" then
					if rig.SkillId == "CursedRush" then
						rig.RootPart.CFrame = GrabPaths.GetCursedRushVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
					elseif rig.SkillId == "BlackDivider" then
						rig.RootPart.CFrame = GrabPaths.GetBlackDividerVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
					elseif rig.SkillId == "UzumakiBarrage" then
						rig.RootPart.CFrame = GrabPaths.GetUzumakiBarrageVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF, rig.GrabTotalDuration, rig.GrabDropY)
					elseif rig.SkillId == "KyuubiFury" then
						rig.RootPart.CFrame = GrabPaths.GetKyuubiFuryVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
					elseif rig.SkillId == "TensaGetsuga" then
						rig.RootPart.CFrame = GrabPaths.GetTensaGetsugaVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
					elseif rig.SkillId == "KaiokenAssault" then
						rig.RootPart.CFrame = GrabPaths.GetKaiokenAssaultVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
					else
						rig.RootPart.CFrame = GrabPaths.GetExplodingFlameBladeVictimCFrame(rig.GrabOriginCF, elapsed, rig.VictimStartCF)
					end
				end
			end
		end
	end)

	RunService.Heartbeat:Connect(function()
		for character, rig in rigs do
			if character.Parent and rig.Humanoid.Health > 0 then
				updateFootstepSound(rig)
			end
		end
	end)
end

return R15Animator
