--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local NatsuConfig = require(Shared:WaitForChild("Characters"):WaitForChild("Natsu"))

local R15Animator = require(script:WaitForChild("R15Animator"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local combatActionRemote = Remotes:WaitForChild(Constants.Remotes.CombatAction) :: RemoteEvent
local combatVfxRemote = Remotes:WaitForChild(Constants.Remotes.CombatVFX) :: RemoteEvent
local useSkillRemote = Remotes:WaitForChild(Constants.Remotes.UseSkill) :: RemoteEvent

local localPlayer = Players.LocalPlayer
local isSprinting = false
local m1BufferUntil = 0

local function getCharacterAndHumanoid(): (Model?, Humanoid?)
	local character = localPlayer.Character
	if not character then
		return nil, nil
	end
	return character, character:FindFirstChildOfClass("Humanoid")
end

local function attachCameraToHumanoid(humanoid: Humanoid)
	local function apply()
		local cam = Workspace.CurrentCamera
		if cam and humanoid.Parent then
			if cam.CameraType ~= Enum.CameraType.Custom then
				cam.CameraType = Enum.CameraType.Custom
			end
			if cam.CameraSubject ~= humanoid then
				cam.CameraSubject = humanoid
			end
		end
	end

	apply()
	task.spawn(function()
		for _ = 1, 15 do
			task.wait(0.1)
			if not humanoid.Parent then
				break
			end
			apply()
		end
	end)
end

local function updateSprintSpeed()
	local character, humanoid = getCharacterAndHumanoid()
	if not character or not humanoid then
		return
	end
	local state = (character:GetAttribute("State") :: string?) or Constants.States.Idle
	if state == Constants.States.Idle then
		humanoid.WalkSpeed = if isSprinting then Constants.Movement.SprintSpeed else Constants.Movement.WalkSpeed
	end
end

local function createBasicHUD()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("BattlegroundsHUD")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "BattlegroundsHUD"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	local header = Instance.new("TextLabel")
	header.Size = UDim2.fromOffset(360, 28)
	header.Position = UDim2.new(0.5, -180, 1, -110)
	header.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	header.BackgroundTransparency = 0.25
	header.TextColor3 = Color3.fromRGB(255, 160, 70)
	header.Font = Enum.Font.GothamBold
	header.TextSize = 14
	header.Text = "Natsu Dragneel | M1: Golpe | F: Block | Q: Dash | Shift: Correr"
	header.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = header

	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(420, 64)
	bar.Position = UDim2.new(0.5, -210, 1, -76)
	bar.BackgroundTransparency = 1
	bar.Parent = screenGui

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = bar

	for i, skill in NatsuConfig.BaseSkills do
		local slot = Instance.new("TextLabel")
		slot.Size = UDim2.fromOffset(96, 56)
		slot.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
		slot.BackgroundTransparency = 0.2
		slot.TextColor3 = Color3.fromRGB(245, 245, 245)
		slot.Font = Enum.Font.GothamMedium
		slot.TextSize = 11
		slot.TextWrapped = true
		slot.Text = ("[%d]\n%s"):format(i, skill.Name)
		slot.Parent = bar

		local slotCorner = Instance.new("UICorner")
		slotCorner.CornerRadius = UDim.new(0, 8)
		slotCorner.Parent = slot
	end
end

local function shakeCamera(intensity: number)
	local _, humanoid = getCharacterAndHumanoid()
	if not humanoid then
		return
	end

	task.spawn(function()
		for i = 1, 4 do
			local decay = (5 - i) / 4
			humanoid.CameraOffset = Vector3.new(
				(math.random() - 0.5) * intensity * decay,
				(math.random() - 0.5) * intensity * decay,
				0
			)
			task.wait(0.025)
		end
		if humanoid.Parent then
			humanoid.CameraOffset = Vector3.zero
		end
	end)
end

local function spawnHitEffect(target: Model, color: Color3, isFinisher: boolean)
	local root = target:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local spark = Instance.new("Part")
	spark.Shape = Enum.PartType.Ball
	spark.Size = if isFinisher then Vector3.new(3.6, 3.6, 3.6) else Vector3.new(2.2, 2.2, 2.2)
	spark.Anchored = true
	spark.CanCollide = false
	spark.Material = Enum.Material.Neon
	spark.Color = color
	spark.Transparency = 0.3
	spark.CFrame = root.CFrame
	spark.Parent = Workspace
	Debris:AddItem(spark, 0.15)
end

local function kickFOV(boost: number, duration: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	cam.FieldOfView = 70 + boost
	TweenService:Create(
		cam,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ FieldOfView = 70 }
	):Play()
end

combatVfxRemote.OnClientEvent:Connect(function(eventType: string, data: { [string]: any })
	if eventType == "M1Swing" and typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then
		R15Animator.PlayM1(data.Attacker, (data.ComboStep :: number?) or 1)
	elseif eventType == "M1Hit" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local isFinisher = data.Finisher == true
		local hitstop = if isFinisher then 0.085 else 0.045
		if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then
			R15Animator.TriggerHitstop(data.Attacker, hitstop)
		end
		R15Animator.TriggerHitstop(data.Target, hitstop)

		local color = if isFinisher then Color3.fromRGB(255, 90, 30) else Color3.fromRGB(255, 210, 120)
		spawnHitEffect(data.Target, color, isFinisher)
		shakeCamera(if isFinisher then 1.0 else 0.35)
		if isFinisher then
			kickFOV(5, 0.14)
		end
	elseif eventType == "BlockedHit" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		spawnHitEffect(data.Target, Color3.fromRGB(110, 190, 255), false)
	elseif eventType == "Dash" and data.Character == localPlayer.Character then
		kickFOV(6, 0.16)
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		local character = localPlayer.Character
		local state = if character then (character:GetAttribute("State") :: string?) else nil
		if state == Constants.States.Idle or state == nil then
			m1BufferUntil = 0
			combatActionRemote:FireServer("M1")
		else
			m1BufferUntil = os.clock() + 0.22
		end
	elseif input.KeyCode == Enum.KeyCode.F then
		combatActionRemote:FireServer("Block", true)
	elseif input.KeyCode == Enum.KeyCode.Q then
		local _, humanoid = getCharacterAndHumanoid()
		local moveDir = if humanoid then humanoid.MoveDirection else Vector3.zero
		combatActionRemote:FireServer("Dash", moveDir)
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		isSprinting = true
		updateSprintSpeed()
	elseif input.KeyCode == Enum.KeyCode.One then
		useSkillRemote:FireServer(1)
	elseif input.KeyCode == Enum.KeyCode.Two then
		useSkillRemote:FireServer(2)
	elseif input.KeyCode == Enum.KeyCode.Three then
		useSkillRemote:FireServer(3)
	elseif input.KeyCode == Enum.KeyCode.Four then
		useSkillRemote:FireServer(4)
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.F then
		combatActionRemote:FireServer("Block", false)
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		isSprinting = false
		updateSprintSpeed()
	end
end)

local function onStateChanged()
	updateSprintSpeed()
	local character = localPlayer.Character
	if not character then
		return
	end
	local state = (character:GetAttribute("State") :: string?) or Constants.States.Idle
	if state == Constants.States.Idle and os.clock() <= m1BufferUntil then
		m1BufferUntil = 0
		combatActionRemote:FireServer("M1")
	end
end

local function bindCharacter(character: Model)
	character:GetAttributeChangedSignal("State"):Connect(onStateChanged)
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	character:WaitForChild("UpperTorso", 5)
	character:WaitForChild("HumanoidRootPart", 5)
	if humanoid then
		attachCameraToHumanoid(humanoid)
		R15Animator.BindCharacter(character)
	end
end

Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	local _, humanoid = getCharacterAndHumanoid()
	if humanoid then
		attachCameraToHumanoid(humanoid)
	end
end)

-- Faz binding de qualquer personagem R15 no Workspace (players + dummies)
for _, child in Workspace:GetChildren() do
	if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
		R15Animator.BindCharacter(child)
	end
end
Workspace.ChildAdded:Connect(function(child: Instance)
	if child:IsA("Model") then
		task.spawn(function()
			local humanoid = child:WaitForChild("Humanoid", 3)
			child:WaitForChild("UpperTorso", 3)
			child:WaitForChild("HumanoidRootPart", 3)
			if humanoid then
				R15Animator.BindCharacter(child)
			end
		end)
	end
end)

if localPlayer.Character then
	bindCharacter(localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(bindCharacter)

R15Animator.Start()
createBasicHUD()
