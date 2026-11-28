--!strict

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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
local sprintToggleMode = true -- true = Alternar com Shift (padrão), false = Segurar Shift
local isShiftLock = false
local wasFreeAim = false
local lastAimSyncClock = 0
local noCooldowns = false
local showDamageNumbers = true
local showHitboxes = false
local m1BufferUntil = 0
local canDoubleJump = false
local hasDoubleJumped = false
local airToken = 0
local tryDoubleJump: () -> ()

local sprintModeButton: TextButton? = nil
local shiftLockButton: TextButton? = nil
local noCooldownButton: TextButton? = nil
local damageNumbersButton: TextButton? = nil
local hitboxDebugButton: TextButton? = nil
local crosshairFrame: Frame? = nil
local skillSlots: { [number]: TextLabel } = {}
local skillCooldownEnd: { [number]: number } = {}

local function getCharacterAndHumanoid(): (Model?, Humanoid?)
	local character = localPlayer.Character
	if not character then
		return nil, nil
	end
	return character, character:FindFirstChildOfClass("Humanoid")
end

local function getBaseCameraOffset(): Vector3
	return if isShiftLock then Vector3.new(1.75, 0.35, 0) else Vector3.zero
end

local function applyShiftLockVisuals()
	if shiftLockButton then
		shiftLockButton.Text = if isShiftLock then "ShiftLock [C]: ON" else "ShiftLock [C]: OFF"
		shiftLockButton.BackgroundColor3 = if isShiftLock
			then Color3.fromRGB(220, 105, 30)
			else Color3.fromRGB(24, 24, 30)
	end
	if crosshairFrame then
		crosshairFrame.Visible = isShiftLock
	end
	UserInputService.MouseBehavior = if isShiftLock
		then Enum.MouseBehavior.LockCenter
		else Enum.MouseBehavior.Default

	local _, humanoid = getCharacterAndHumanoid()
	if humanoid then
		humanoid.AutoRotate = not isShiftLock
		humanoid.CameraOffset = getBaseCameraOffset()
	end
end

local function applySprintButtonVisuals()
	if not sprintModeButton then
		return
	end
	sprintModeButton.Text = if sprintToggleMode
		then "Correr [Shift]: Alternar"
		else "Correr [Shift]: Segurar"
	sprintModeButton.BackgroundColor3 = if sprintToggleMode
		then Color3.fromRGB(45, 115, 195)
		else Color3.fromRGB(24, 24, 30)
end

local function applyNoCooldownVisuals()
	if not noCooldownButton then
		return
	end
	noCooldownButton.Text = if noCooldowns
		then "Desativar CD: ON"
		else "Desativar CD: OFF"
	noCooldownButton.BackgroundColor3 = if noCooldowns
		then Color3.fromRGB(45, 165, 85)
		else Color3.fromRGB(24, 24, 30)
end

local function applyDamageNumbersVisuals()
	if not damageNumbersButton then
		return
	end
	damageNumbersButton.Text = if showDamageNumbers
		then "Números Dano: ON"
		else "Números Dano: OFF"
	damageNumbersButton.BackgroundColor3 = if showDamageNumbers
		then Color3.fromRGB(190, 125, 25)
		else Color3.fromRGB(24, 24, 30)
end

local function applyHitboxDebugVisuals()
	if not hitboxDebugButton then
		return
	end
	hitboxDebugButton.Text = if showHitboxes
		then "Ver Hitboxes: ON"
		else "Ver Hitboxes: OFF"
	hitboxDebugButton.BackgroundColor3 = if showHitboxes
		then Color3.fromRGB(175, 45, 75)
		else Color3.fromRGB(24, 24, 30)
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
			humanoid.AutoRotate = not isShiftLock
			humanoid.CameraOffset = getBaseCameraOffset()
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
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = playerGui

	-- Mira central para o ShiftLock nativo (tecla C)
	local crosshair = Instance.new("Frame")
	crosshair.Name = "ShiftLockCrosshair"
	crosshair.Size = UDim2.fromOffset(8, 8)
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	crosshair.BackgroundTransparency = 0.15
	crosshair.Visible = isShiftLock
	crosshair.Parent = screenGui

	local crossCorner = Instance.new("UICorner")
	crossCorner.CornerRadius = UDim.new(1, 0)
	crossCorner.Parent = crosshair

	local crossStroke = Instance.new("UIStroke")
	crossStroke.Color = Color3.fromRGB(0, 0, 0)
	crossStroke.Thickness = 1.5
	crossStroke.Parent = crosshair
	crosshairFrame = crosshair

	local header = Instance.new("TextLabel")
	header.Size = UDim2.fromOffset(440, 28)
	header.Position = UDim2.new(0.5, -220, 1, -110)
	header.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	header.BackgroundTransparency = 0.25
	header.TextColor3 = Color3.fromRGB(255, 160, 70)
	header.Font = Enum.Font.GothamBold
	header.TextSize = 13
	header.Text = "Natsu Dragneel | M1: Golpe | F: Block | Q: Dash | Shift: Correr | C: Câmera"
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
		skillSlots[i] = slot
	end

	-- Painel lateral direito de opções rápidas (Modo de Corrida, ShiftLock, Sem Cooldown, Números de Dano e Hitboxes)
	local controlsPanel = Instance.new("Frame")
	controlsPanel.Size = UDim2.fromOffset(180, 194)
	controlsPanel.Position = UDim2.new(1, -196, 1, -212)
	controlsPanel.BackgroundTransparency = 1
	controlsPanel.Parent = screenGui

	local panelLayout = Instance.new("UIListLayout")
	panelLayout.FillDirection = Enum.FillDirection.Vertical
	panelLayout.Padding = UDim.new(0, 6)
	panelLayout.Parent = controlsPanel

	local sprintBtn = Instance.new("TextButton")
	sprintBtn.Size = UDim2.fromOffset(180, 34)
	sprintBtn.BackgroundTransparency = 0.15
	sprintBtn.TextColor3 = Color3.fromRGB(245, 245, 245)
	sprintBtn.Font = Enum.Font.GothamBold
	sprintBtn.TextSize = 12
	sprintBtn.AutoButtonColor = true
	sprintBtn.Parent = controlsPanel
	local sprintCorner = Instance.new("UICorner")
	sprintCorner.CornerRadius = UDim.new(0, 8)
	sprintCorner.Parent = sprintBtn
	sprintModeButton = sprintBtn
	applySprintButtonVisuals()

	sprintBtn.MouseButton1Click:Connect(function()
		sprintToggleMode = not sprintToggleMode
		if not sprintToggleMode and not UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
			isSprinting = false
			updateSprintSpeed()
		end
		applySprintButtonVisuals()
	end)

	local lockBtn = Instance.new("TextButton")
	lockBtn.Size = UDim2.fromOffset(180, 34)
	lockBtn.BackgroundTransparency = 0.15
	lockBtn.TextColor3 = Color3.fromRGB(245, 245, 245)
	lockBtn.Font = Enum.Font.GothamBold
	lockBtn.TextSize = 12
	lockBtn.AutoButtonColor = true
	lockBtn.Parent = controlsPanel
	local lockCorner = Instance.new("UICorner")
	lockCorner.CornerRadius = UDim.new(0, 8)
	lockCorner.Parent = lockBtn
	shiftLockButton = lockBtn
	applyShiftLockVisuals()

	lockBtn.MouseButton1Click:Connect(function()
		isShiftLock = not isShiftLock
		applyShiftLockVisuals()
	end)

	local cdBtn = Instance.new("TextButton")
	cdBtn.Size = UDim2.fromOffset(180, 34)
	cdBtn.BackgroundTransparency = 0.15
	cdBtn.TextColor3 = Color3.fromRGB(245, 245, 245)
	cdBtn.Font = Enum.Font.GothamBold
	cdBtn.TextSize = 12
	cdBtn.AutoButtonColor = true
	cdBtn.Parent = controlsPanel
	local cdCorner = Instance.new("UICorner")
	cdCorner.CornerRadius = UDim.new(0, 8)
	cdCorner.Parent = cdBtn
	noCooldownButton = cdBtn
	applyNoCooldownVisuals()

	cdBtn.MouseButton1Click:Connect(function()
		noCooldowns = not noCooldowns
		applyNoCooldownVisuals()
		combatActionRemote:FireServer("ToggleNoCooldown", noCooldowns)
		if noCooldowns then
			for i, skill in NatsuConfig.BaseSkills do
				skillCooldownEnd[i] = 0
				local slot = skillSlots[i]
				if slot then
					slot.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
					slot.Text = ("[%d]\n%s"):format(i, skill.Name)
				end
			end
		end
	end)

	local dmgBtn = Instance.new("TextButton")
	dmgBtn.Size = UDim2.fromOffset(180, 34)
	dmgBtn.BackgroundTransparency = 0.15
	dmgBtn.TextColor3 = Color3.fromRGB(245, 245, 245)
	dmgBtn.Font = Enum.Font.GothamBold
	dmgBtn.TextSize = 12
	dmgBtn.AutoButtonColor = true
	dmgBtn.Parent = controlsPanel
	local dmgCorner = Instance.new("UICorner")
	dmgCorner.CornerRadius = UDim.new(0, 8)
	dmgCorner.Parent = dmgBtn
	damageNumbersButton = dmgBtn
	applyDamageNumbersVisuals()

	dmgBtn.MouseButton1Click:Connect(function()
		showDamageNumbers = not showDamageNumbers
		applyDamageNumbersVisuals()
	end)

	local hbBtn = Instance.new("TextButton")
	hbBtn.Size = UDim2.fromOffset(180, 34)
	hbBtn.BackgroundTransparency = 0.15
	hbBtn.TextColor3 = Color3.fromRGB(245, 245, 245)
	hbBtn.Font = Enum.Font.GothamBold
	hbBtn.TextSize = 12
	hbBtn.AutoButtonColor = true
	hbBtn.Parent = controlsPanel
	local hbCorner = Instance.new("UICorner")
	hbCorner.CornerRadius = UDim.new(0, 8)
	hbCorner.Parent = hbBtn
	hitboxDebugButton = hbBtn
	applyHitboxDebugVisuals()

	hbBtn.MouseButton1Click:Connect(function()
		showHitboxes = not showHitboxes
		applyHitboxDebugVisuals()
		combatActionRemote:FireServer("ToggleHitboxDebug", showHitboxes)
	end)
end

local function shakeCamera(intensity: number)
	local _, humanoid = getCharacterAndHumanoid()
	if not humanoid then
		return
	end

	task.spawn(function()
		for i = 1, 4 do
			local decay = (5 - i) / 4
			humanoid.CameraOffset = getBaseCameraOffset()
				+ Vector3.new(
					(math.random() - 0.5) * intensity * decay,
					(math.random() - 0.5) * intensity * decay,
					0
				)
			task.wait(0.025)
		end
		if humanoid.Parent then
			humanoid.CameraOffset = getBaseCameraOffset()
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

local function spawnDamageNumber(target: Model, damage: number, color: Color3, isHeavy: boolean)
	if not showDamageNumbers or damage <= 0 then
		return
	end
	local head = (target:FindFirstChild("Head") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not head then
		return
	end

	local anchor = Instance.new("Part")
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Position = head.Position + Vector3.new((math.random() - 0.5) * 2.2, 1.4 + math.random() * 0.7, (math.random() - 0.5) * 1.4)
	anchor.Parent = Workspace

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(100, 40)
	gui.AlwaysOnTop = true
	gui.Adornee = anchor
	gui.Parent = anchor

	local text = if math.abs(damage - math.round(damage)) < 0.05
		then tostring(math.round(damage))
		else string.format("%.1f", damage)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	label.TextStrokeTransparency = 0.15
	label.Font = Enum.Font.GothamBlack
	label.TextSize = if isHeavy then 24 else 18
	label.Parent = gui

	TweenService:Create(
		anchor,
		TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = anchor.Position + Vector3.new(0, 2.2, 0) }
	):Play()
	TweenService:Create(
		label,
		TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()

	Debris:AddItem(anchor, 0.68)
end

local function spawnDebugHitbox(data: { [string]: any })
	if not showHitboxes then
		return
	end
	local size = data.Size
	if typeof(size) ~= "Vector3" then
		return
	end

	local duration = (data.Duration :: number?) or 0.15
	local color = if typeof(data.Color) == "Color3" then data.Color :: Color3 else Color3.fromRGB(255, 60, 60)

	local box = Instance.new("Part")
	box.Name = if typeof(data.Tag) == "string" then "DebugHB_" .. (data.Tag :: string) else "DebugHitbox"
	box.Shape = if data.Shape == "Ball" then Enum.PartType.Ball else Enum.PartType.Block
	box.Size = size
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.Material = Enum.Material.ForceField
	box.Color = color
	box.Transparency = 0.55

	local attachTo = data.AttachTo
	local localOffset = data.LocalOffset
	if typeof(attachTo) == "Instance" and attachTo:IsA("BasePart") and typeof(localOffset) == "CFrame" then
		box.Anchored = false
		box.Massless = true
		box.CFrame = attachTo.CFrame * localOffset
		box.Parent = attachTo

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = attachTo
		weld.Part1 = box
		weld.Parent = box
	elseif typeof(data.CFrame) == "CFrame" then
		box.Anchored = true
		box.CFrame = data.CFrame
		box.Parent = Workspace
	else
		box:Destroy()
		return
	end

	if data.Shape ~= "Ball" then
		local outline = Instance.new("SelectionBox")
		outline.Adornee = box
		outline.Color3 = color
		outline.LineThickness = 0.04
		outline.SurfaceTransparency = 1
		outline.Parent = box
	end

	Debris:AddItem(box, duration)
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
		if data.Attacker == localPlayer.Character and typeof(data.Damage) == "number" then
			spawnDamageNumber(data.Target, data.Damage :: number, if isFinisher then Color3.fromRGB(255, 95, 45) else Color3.fromRGB(255, 235, 130), isFinisher)
		end
		shakeCamera(if isFinisher then 1.0 else 0.35)
		if isFinisher then
			kickFOV(5, 0.14)
		end
	elseif eventType == "BlockedHit" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		spawnHitEffect(data.Target, Color3.fromRGB(110, 190, 255), false)
		if data.Attacker == localPlayer.Character and typeof(data.Damage) == "number" then
			spawnDamageNumber(data.Target, data.Damage :: number, Color3.fromRGB(135, 205, 255), false)
		end
	elseif eventType == "Dash" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		R15Animator.PlayDash(data.Character, (data.Direction :: string?) or "Forward")
		if data.Character == localPlayer.Character then
			kickFOV(6, 0.26)
		end
	elseif eventType == "DoubleJump" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		if data.Character ~= localPlayer.Character then
			R15Animator.PlayDoubleJump(data.Character, (data.Direction :: string?) or "Forward")
		end
	elseif eventType == "SkillCooldown" and typeof(data.Slot) == "number" and typeof(data.Cooldown) == "number" then
		local slotIdx = data.Slot :: number
		local cd = data.Cooldown :: number
		skillCooldownEnd[slotIdx] = os.clock() + cd
		task.spawn(function()
			local slot = skillSlots[slotIdx]
			local skill = NatsuConfig.BaseSkills[slotIdx]
			if not slot or not skill then
				return
			end
			slot.BackgroundColor3 = Color3.fromRGB(55, 28, 24)
			while os.clock() < (skillCooldownEnd[slotIdx] or 0) do
				local left = math.max(0, (skillCooldownEnd[slotIdx] or 0) - os.clock())
				slot.Text = ("[%d] %.1fs\n%s"):format(slotIdx, left, skill.Name)
				task.wait(0.1)
			end
			slot.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
			slot.Text = ("[%d]\n%s"):format(slotIdx, skill.Name)
		end)
	elseif eventType == "SkillCast" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local skillId = (data.SkillId :: string?) or ""
		local dur = (data.Duration :: number?) or 1.28
		local windup = (data.Windup :: number?) or 0.28
		R15Animator.PlaySkill(data.Character, skillId, dur, windup)
		if data.Character == localPlayer.Character and skillId == "Roar" then
			task.delay(windup, function()
				shakeCamera(0.45)
				kickFOV(5, 0.45)
			end)
		end
	elseif eventType == "SkillStop" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local skillId = (data.SkillId :: string?) or ""
		local recovery = (data.Recovery :: number?) or 0.22
		R15Animator.StopSkill(data.Character, skillId, recovery)
	elseif eventType == "SkillDashStart" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local skillId = (data.SkillId :: string?) or ""
		local dur = (data.Duration :: number?) or 0.42
		R15Animator.PlaySkillDashStart(data.Character, skillId, dur)
		if data.Character == localPlayer.Character then
			kickFOV(8, 0.35)
		end
	elseif eventType == "SkillImpact" and typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then
		local skillId = (data.SkillId :: string?) or ""
		local dur = (data.Duration :: number?) or 0.34
		local target = if typeof(data.Target) == "Instance" and data.Target:IsA("Model") then data.Target else nil
		R15Animator.PlaySkillImpact(data.Attacker, target, skillId, dur, data.Blocked == true)
		if data.Attacker == localPlayer.Character then
			shakeCamera(1.15)
			kickFOV(7, 0.2)
		end
	elseif eventType == "SkillHit" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local isHeavy = data.Heavy == true
		spawnHitEffect(data.Target, Color3.fromRGB(255, 110, 25), isHeavy)
		if data.Attacker == localPlayer.Character then
			if typeof(data.Damage) == "number" then
				spawnDamageNumber(data.Target, data.Damage :: number, Color3.fromRGB(255, 150, 40), isHeavy)
			end
			if isHeavy then
				shakeCamera(0.6)
			end
		end
	elseif eventType == "WingGroundFire"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
		and typeof(data.SlamPos) == "Vector3"
	then
		local length = (data.Length :: number?) or 22.0
		local width = (data.Width :: number?) or 10.2
		local dur = (data.Duration :: number?) or 5.0
		R15Animator.PlayWingGroundFire(
			data.StartPos :: Vector3,
			data.AimDir :: Vector3,
			data.SlamPos :: Vector3,
			length,
			width,
			dur,
			data.IsGrounded == true
		)
		if data.Attacker == localPlayer.Character then
			shakeCamera(1.15)
			kickFOV(8, 0.28)
		end
	elseif eventType == "GrabCutscene"
		and typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model")
		and typeof(data.Target) == "Instance" and data.Target:IsA("Model")
		and typeof(data.OriginCF) == "CFrame"
		and typeof(data.VictimStartCF) == "CFrame"
	then
		local skillId = (data.SkillId :: string?) or "ExplodingFlameBlade"
		local explosionTime = (data.ExplosionTime :: number?) or 2.65
		local dur = (data.Duration :: number?) or 3.05
		R15Animator.PlayGrabCutscene(
			data.Attacker,
			data.Target,
			skillId,
			data.OriginCF :: CFrame,
			data.VictimStartCF :: CFrame,
			explosionTime,
			dur
		)
		if data.Attacker == localPlayer.Character or data.Target == localPlayer.Character then
			shakeCamera(0.45)
			task.delay(1.14, function()
				shakeCamera(0.55)
				kickFOV(5, 0.25)
			end)
			task.delay(1.50, function()
				kickFOV(7, 0.45)
			end)
			task.delay(explosionTime, function()
				shakeCamera(1.45)
				kickFOV(10, 0.35)
			end)
		end
	elseif eventType == "GuardBreak" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local gbDur = (data.Duration :: number?) or 1.5
		R15Animator.PlayGuardBreak(data.Target, gbDur)
		spawnHitEffect(data.Target, Color3.fromRGB(255, 65, 50), true)
		if data.Attacker == localPlayer.Character and typeof(data.Damage) == "number" then
			spawnDamageNumber(data.Target, data.Damage :: number, Color3.fromRGB(255, 75, 75), true)
		end
		shakeCamera(0.7)
	elseif eventType == "DebugHitbox" then
		spawnDebugHitbox(data)
	elseif eventType == "ClearDebugHitbox" and typeof(data.AttachTo) == "Instance" and typeof(data.Tag) == "string" then
		local found = (data.AttachTo :: Instance):FindFirstChild("DebugHB_" .. (data.Tag :: string))
		if found then
			found:Destroy()
		end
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
	elseif input.KeyCode == Enum.KeyCode.Space then
		tryDoubleJump()
	elseif input.KeyCode == Enum.KeyCode.F then
		combatActionRemote:FireServer("Block", true)
	elseif input.KeyCode == Enum.KeyCode.Q then
		local _, humanoid = getCharacterAndHumanoid()
		local moveDir = if humanoid then humanoid.MoveDirection else Vector3.zero
		combatActionRemote:FireServer("Dash", moveDir)
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		if sprintToggleMode then
			isSprinting = not isSprinting
		else
			isSprinting = true
		end
		updateSprintSpeed()
	elseif input.KeyCode == Enum.KeyCode.C then
		isShiftLock = not isShiftLock
		applyShiftLockVisuals()
	elseif input.KeyCode == Enum.KeyCode.One then
		local cam = Workspace.CurrentCamera
		useSkillRemote:FireServer(1, true, if cam then cam.CFrame.LookVector else nil)
	elseif input.KeyCode == Enum.KeyCode.Two then
		local cam = Workspace.CurrentCamera
		useSkillRemote:FireServer(2, true, if cam then cam.CFrame.LookVector else nil)
	elseif input.KeyCode == Enum.KeyCode.Three then
		local cam = Workspace.CurrentCamera
		useSkillRemote:FireServer(3, true, if cam then cam.CFrame.LookVector else nil)
	elseif input.KeyCode == Enum.KeyCode.Four then
		local cam = Workspace.CurrentCamera
		useSkillRemote:FireServer(4, true, if cam then cam.CFrame.LookVector else nil)
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.F then
		combatActionRemote:FireServer("Block", false)
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		if not sprintToggleMode then
			isSprinting = false
			updateSprintSpeed()
		end
	elseif input.KeyCode == Enum.KeyCode.Two then
		local skill = NatsuConfig.BaseSkills[2]
		if skill and skill.Holdable then
			useSkillRemote:FireServer(2, false)
		end
	end
end)

-- Atualiza rotação do personagem: mira 3D livre ao usar habilidade no ar, e ShiftLock (C) no plano horizontal
RunService.RenderStepped:Connect(function()
	if isShiftLock and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end

	local character, humanoid = getCharacterAndHumanoid()
	local cam = Workspace.CurrentCamera
	if not character or not humanoid or not cam or humanoid.Health <= 0 then
		wasFreeAim = false
		return
	end

	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local state = (character:GetAttribute("State") :: string?) or Constants.States.Idle
	local isFreeAim = (character:GetAttribute("SkillFreeAim") == true)
		and state == Constants.States.Attacking

	if isFreeAim then
		wasFreeAim = true
		humanoid.AutoRotate = false

		local gyro = root:FindFirstChild("SkillAirGyro") :: BodyGyro?
		if not gyro then
			gyro = Instance.new("BodyGyro")
			gyro.Name = "SkillAirGyro"
			gyro.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
			gyro.P = 28000
			gyro.D = 500
			gyro.Parent = root
		end
		gyro.CFrame = cam.CFrame.Rotation

		local now = os.clock()
		if now - lastAimSyncClock >= 0.05 then
			lastAimSyncClock = now
			combatActionRemote:FireServer("SkillAim", cam.CFrame.LookVector)
		end
		return
	end

	if wasFreeAim then
		wasFreeAim = false
		local oldGyro = root:FindFirstChild("SkillAirGyro")
		if oldGyro then
			oldGyro:Destroy()
		end
		-- Endireita o personagem na vertical ao terminar a habilidade no ar
		local flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flat.Magnitude > 0.05 then
			local pos = root.Position
			root.CFrame = CFrame.lookAt(pos, pos + flat.Unit)
		end
		humanoid.AutoRotate = not isShiftLock
	end

	if not isShiftLock then
		return
	end

	if state == Constants.States.Stunned or state == Constants.States.Ragdolled then
		return
	end

	local look = cam.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude > 0.05 then
		local pos = root.Position
		root.CFrame = CFrame.lookAt(pos, pos + flatLook.Unit)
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

function tryDoubleJump()
	if not canDoubleJump or hasDoubleJumped then
		return
	end

	local character, humanoid = getCharacterAndHumanoid()
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end

	local state = (character:GetAttribute("State") :: string?) or Constants.States.Idle
	if state ~= Constants.States.Idle then
		return
	end

	local humState = humanoid:GetState()
	if humState ~= Enum.HumanoidStateType.Freefall and humState ~= Enum.HumanoidStateType.Jumping then
		return
	end

	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	hasDoubleJumped = true
	canDoubleJump = false

	local vel = root.AssemblyLinearVelocity
	local flatMove = Vector3.new(humanoid.MoveDirection.X, 0, humanoid.MoveDirection.Z)
	local flipDir = "Forward"
	if flatMove.Magnitude > 0.1 then
		local localMove = root.CFrame:VectorToObjectSpace(flatMove)
		if localMove.Z > 0.35 then
			flipDir = "Back"
		end
	end

	root.AssemblyLinearVelocity = Vector3.new(vel.X, 58, vel.Z)
	R15Animator.PlayDoubleJump(character, flipDir)
	combatActionRemote:FireServer("DoubleJump", flipDir)
end

local function bindCharacter(character: Model)
	canDoubleJump = false
	hasDoubleJumped = false
	airToken += 1
	character:GetAttributeChangedSignal("State"):Connect(onStateChanged)
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	character:WaitForChild("UpperTorso", 5)
	character:WaitForChild("HumanoidRootPart", 5)
	if humanoid then
		attachCameraToHumanoid(humanoid)
		R15Animator.BindCharacter(character)
		updateSprintSpeed()

		humanoid.StateChanged:Connect(function(_oldState, newState)
			if newState == Enum.HumanoidStateType.Jumping or newState == Enum.HumanoidStateType.Freefall then
				if not canDoubleJump and not hasDoubleJumped then
					airToken += 1
					local myToken = airToken
					task.delay(0.12, function()
						if airToken == myToken and not hasDoubleJumped then
							local s = humanoid:GetState()
							if s == Enum.HumanoidStateType.Freefall or s == Enum.HumanoidStateType.Jumping then
								canDoubleJump = true
							end
						end
					end)
				end
			elseif newState == Enum.HumanoidStateType.Landed
				or newState == Enum.HumanoidStateType.Running
				or newState == Enum.HumanoidStateType.RunningNoPhysics
			then
				airToken += 1
				canDoubleJump = false
				hasDoubleJumped = false
			end
		end)
	end
end

UserInputService.JumpRequest:Connect(tryDoubleJump)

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
