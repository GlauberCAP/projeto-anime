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
local CharacterRegistry = require(Shared:WaitForChild("Characters"))

local R15Animator = require(script:WaitForChild("R15Animator"))
local AnimeVFX = require(script:WaitForChild("AnimeVFX"))
local YujiVFX = require(script:WaitForChild("YujiVFX"))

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
local blackFlashWindowUntil = 0
local canDoubleJump = false
local hasDoubleJumped = false
local airToken = 0
local tryDoubleJump: () -> ()

local sprintModeButton: TextButton? = nil
local shiftLockButton: TextButton? = nil
local noCooldownButton: TextButton? = nil
local damageNumbersButton: TextButton? = nil
local hitboxDebugButton: TextButton? = nil
local charMenuButton: TextButton? = nil
local characterMenuFrame: Frame? = nil
local hudHeaderLabel: TextLabel? = nil
local blackFlashBanner: TextLabel? = nil
local hpFillBar: Frame? = nil
local hpTrailBar: Frame? = nil
local hpValueLabel: TextLabel? = nil
local hpHeaderAccent: UIStroke? = nil
local crosshairFrame: Frame? = nil
local skillSlots: { [number]: TextLabel } = {}
local skillCooldownEnd: { [number]: number } = {}
local refreshHUDForCharacter: () -> ()
local rebuildCharacterMenu: () -> ()
local updateHealthBar: (Humanoid) -> ()

local function getActiveCharacterId(): string
	local char = localPlayer.Character
	if char then
		local id = char:GetAttribute("CharacterId")
		if typeof(id) == "string" and CharacterRegistry.ById[id] then
			return id
		end
	end
	local sel = localPlayer:GetAttribute("SelectedCharacter")
	if typeof(sel) == "string" and CharacterRegistry.ById[sel] then
		return sel
	end
	return "Natsu"
end

local function getActiveSkinId(): string
	local char = localPlayer.Character
	if char then
		local skin = char:GetAttribute("SkinId")
		if typeof(skin) == "string" then
			return skin
		end
	end
	local sel = localPlayer:GetAttribute("SelectedSkin")
	if typeof(sel) == "string" then
		return sel
	end
	return "Default"
end

local function getActiveConfig(): any
	return CharacterRegistry.Get(getActiveCharacterId())
end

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
	AnimeVFX.RegisterScreenGui(screenGui)

	-- Barra de Vida estilo Anime / Fighting Game com trilha branca de dano atrasado
	local hpContainer = Instance.new("Frame")
	hpContainer.Name = "AnimeHealthBar"
	hpContainer.Size = UDim2.fromOffset(440, 22)
	hpContainer.Position = UDim2.new(0.5, -220, 1, -138)
	hpContainer.BackgroundColor3 = Color3.fromRGB(16, 16, 22)
	hpContainer.BackgroundTransparency = 0.1
	hpContainer.Parent = screenGui

	local hpCorner = Instance.new("UICorner")
	hpCorner.CornerRadius = UDim.new(0, 6)
	hpCorner.Parent = hpContainer

	local hpStroke = Instance.new("UIStroke")
	hpStroke.Color = Color3.fromRGB(70, 75, 95)
	hpStroke.Thickness = 1.5
	hpStroke.Parent = hpContainer
	hpHeaderAccent = hpStroke

	local hpTrail = Instance.new("Frame")
	hpTrail.Name = "DamageTrail"
	hpTrail.Size = UDim2.fromScale(1, 1)
	hpTrail.BackgroundColor3 = Color3.fromRGB(255, 245, 210)
	hpTrail.BorderSizePixel = 0
	hpTrail.Parent = hpContainer
	local hpTrailCorner = Instance.new("UICorner")
	hpTrailCorner.CornerRadius = UDim.new(0, 5)
	hpTrailCorner.Parent = hpTrail
	hpTrailBar = hpTrail

	local hpFill = Instance.new("Frame")
	hpFill.Name = "Fill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = Color3.fromRGB(55, 210, 115)
	hpFill.BorderSizePixel = 0
	hpFill.Parent = hpContainer
	local hpFillCorner = Instance.new("UICorner")
	hpFillCorner.CornerRadius = UDim.new(0, 5)
	hpFillCorner.Parent = hpFill
	local hpGrad = Instance.new("UIGradient")
	hpGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 200, 215)),
	})
	hpGrad.Rotation = 90
	hpGrad.Parent = hpFill
	hpFillBar = hpFill

	local hpText = Instance.new("TextLabel")
	hpText.Size = UDim2.fromScale(1, 1)
	hpText.BackgroundTransparency = 1
	hpText.TextColor3 = Color3.fromRGB(255, 255, 255)
	hpText.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	hpText.TextStrokeTransparency = 0.2
	hpText.Font = Enum.Font.GothamBlack
	hpText.TextSize = 12
	hpText.Text = "100 / 100"
	hpText.ZIndex = 3
	hpText.Parent = hpContainer
	hpValueLabel = hpText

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
	header.Size = UDim2.fromOffset(500, 28)
	header.Position = UDim2.new(0.5, -250, 1, -110)
	header.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	header.BackgroundTransparency = 0.25
	header.TextColor3 = Color3.fromRGB(255, 160, 70)
	header.Font = Enum.Font.GothamBold
	header.TextSize = 13
	header.Text = "Natsu Dragneel | M1: Golpe | F: Block | Q: Dash | Shift: Correr | C: Câmera | M: Personagens"
	header.Parent = screenGui
	hudHeaderLabel = header

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = header

	local bfBanner = Instance.new("TextLabel")
	bfBanner.Size = UDim2.fromOffset(360, 32)
	bfBanner.Position = UDim2.new(0.5, -180, 1, -176)
	bfBanner.BackgroundColor3 = Color3.fromRGB(16, 12, 20)
	bfBanner.BackgroundTransparency = 0.15
	bfBanner.TextColor3 = Color3.fromRGB(255, 45, 75)
	bfBanner.Font = Enum.Font.GothamBlack
	bfBanner.TextSize = 15
	bfBanner.Text = "⚡ FULGOR NEGRO — APERTE [4] OU [M1]!"
	bfBanner.Visible = false
	bfBanner.Parent = screenGui
	local bfCorner = Instance.new("UICorner")
	bfCorner.CornerRadius = UDim.new(0, 8)
	bfCorner.Parent = bfBanner
	local bfStroke = Instance.new("UIStroke")
	bfStroke.Color = Color3.fromRGB(255, 40, 70)
	bfStroke.Thickness = 2
	bfStroke.Parent = bfBanner
	blackFlashBanner = bfBanner

	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(440, 64)
	bar.Position = UDim2.new(0.5, -220, 1, -76)
	bar.BackgroundTransparency = 1
	bar.Parent = screenGui

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = bar

	for i = 1, 4 do
		local slot = Instance.new("TextLabel")
		slot.Size = UDim2.fromOffset(102, 56)
		slot.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
		slot.BackgroundTransparency = 0.2
		slot.TextColor3 = Color3.fromRGB(245, 245, 245)
		slot.Font = Enum.Font.GothamMedium
		slot.TextSize = 11
		slot.TextWrapped = true
		slot.Text = ("[%d]"):format(i)
		slot.Parent = bar

		local slotCorner = Instance.new("UICorner")
		slotCorner.CornerRadius = UDim.new(0, 8)
		slotCorner.Parent = slot
		skillSlots[i] = slot
	end

	-- Menu flutuante de Seleção de Personagem e Skins (tecla M ou botão no painel)
	local charMenu = Instance.new("Frame")
	charMenu.Name = "CharacterSelectMenu"
	charMenu.Size = UDim2.fromOffset(300, 0)
	charMenu.AutomaticSize = Enum.AutomaticSize.Y
	charMenu.AnchorPoint = Vector2.new(0, 1)
	charMenu.Position = UDim2.new(1, -508, 1, -18)
	charMenu.BackgroundColor3 = Color3.fromRGB(16, 16, 22)
	charMenu.BackgroundTransparency = 0.08
	charMenu.Visible = false
	charMenu.Parent = screenGui
	characterMenuFrame = charMenu

	local menuCorner = Instance.new("UICorner")
	menuCorner.CornerRadius = UDim.new(0, 10)
	menuCorner.Parent = charMenu

	local menuStroke = Instance.new("UIStroke")
	menuStroke.Color = Color3.fromRGB(65, 70, 90)
	menuStroke.Thickness = 1.5
	menuStroke.Parent = charMenu

	function rebuildCharacterMenu()
		for _, child in charMenu:GetChildren() do
			if not child:IsA("UICorner") and not child:IsA("UIStroke") then
				child:Destroy()
			end
		end

		local padding = Instance.new("UIPadding")
		padding.PaddingTop = UDim.new(0, 10)
		padding.PaddingBottom = UDim.new(0, 10)
		padding.PaddingLeft = UDim.new(0, 12)
		padding.PaddingRight = UDim.new(0, 12)
		padding.Parent = charMenu

		local listLayout = Instance.new("UIListLayout")
		listLayout.FillDirection = Enum.FillDirection.Vertical
		listLayout.Padding = UDim.new(0, 6)
		listLayout.Parent = charMenu

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, 0, 0, 22)
		title.BackgroundTransparency = 1
		title.Text = "SELECIONAR PERSONAGEM [M]"
		title.TextColor3 = Color3.fromRGB(240, 240, 250)
		title.Font = Enum.Font.GothamBlack
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Parent = charMenu

		local activeCharId = getActiveCharacterId()
		local activeSkinId = getActiveSkinId()

		for _, charId in CharacterRegistry.Order do
			local cfg = CharacterRegistry.Get(charId)
			local isSelected = (charId == activeCharId)

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, 0, 0, 42)
			btn.BackgroundColor3 = if isSelected then cfg.AccentColor else Color3.fromRGB(30, 32, 42)
			btn.BackgroundTransparency = if isSelected then 0.2 else 0.1
			btn.Text = ("  %s (%s)%s"):format(cfg.DisplayName, cfg.Anime, if isSelected then "  ✓" else "")
			btn.TextColor3 = Color3.fromRGB(255, 255, 255)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 12
			btn.TextXAlignment = Enum.TextXAlignment.Left
			btn.AutoButtonColor = true
			btn.Parent = charMenu

			local btnCorner = Instance.new("UICorner")
			btnCorner.CornerRadius = UDim.new(0, 8)
			btnCorner.Parent = btn

			btn.MouseButton1Click:Connect(function()
				combatActionRemote:FireServer("SelectCharacter", {
					CharacterId = charId,
					SkinId = "Default",
				})
				charMenu.Visible = false
			end)
		end

		local skinHeader = Instance.new("TextLabel")
		skinHeader.Size = UDim2.new(1, 0, 0, 20)
		skinHeader.BackgroundTransparency = 1
		skinHeader.Text = "SKINS (" .. getActiveConfig().DisplayName .. ")"
		skinHeader.TextColor3 = Color3.fromRGB(190, 195, 215)
		skinHeader.Font = Enum.Font.GothamBold
		skinHeader.TextSize = 11
		skinHeader.TextXAlignment = Enum.TextXAlignment.Left
		skinHeader.Parent = charMenu

		for _, skin in CharacterRegistry.GetSkinList(activeCharId) do
			local isSkinSelected = (skin.Id == activeSkinId)
			local sBtn = Instance.new("TextButton")
			sBtn.Size = UDim2.new(1, 0, 0, 28)
			sBtn.BackgroundColor3 = if isSkinSelected then Color3.fromRGB(65, 130, 210) else Color3.fromRGB(28, 28, 36)
			sBtn.Text = ("  %s%s"):format(skin.DisplayName, if isSkinSelected then " ✓" else "")
			sBtn.TextColor3 = Color3.fromRGB(235, 235, 245)
			sBtn.Font = Enum.Font.GothamMedium
			sBtn.TextSize = 11
			sBtn.TextXAlignment = Enum.TextXAlignment.Left
			sBtn.Parent = charMenu

			local sCorner = Instance.new("UICorner")
			sCorner.CornerRadius = UDim.new(0, 6)
			sCorner.Parent = sBtn

			sBtn.MouseButton1Click:Connect(function()
				combatActionRemote:FireServer("SelectCharacter", {
					CharacterId = activeCharId,
					SkinId = skin.Id,
				})
				charMenu.Visible = false
			end)
		end
	end

	function updateHealthBar(humanoid: Humanoid)
		local maxH = math.max(1, humanoid.MaxHealth)
		local ratio = math.clamp(humanoid.Health / maxH, 0, 1)
		if hpFillBar then
			hpFillBar.Size = UDim2.fromScale(ratio, 1)
			hpFillBar.BackgroundColor3 = if ratio > 0.5
				then Color3.fromRGB(55, 210, 115)
				elseif ratio > 0.25 then Color3.fromRGB(240, 180, 45)
				else Color3.fromRGB(225, 50, 65)
		end
		if hpTrailBar then
			TweenService:Create(
				hpTrailBar,
				TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = UDim2.fromScale(ratio, 1) }
			):Play()
		end
		if hpValueLabel then
			hpValueLabel.Text = ("%d / %d"):format(math.ceil(math.max(0, humanoid.Health)), math.round(maxH))
		end
	end

	function refreshHUDForCharacter()
		local cfg = getActiveConfig()
		if hudHeaderLabel then
			hudHeaderLabel.Text = ("%s | M1: Golpe | F: Block | Q: Dash | Shift: Correr | C: Câmera | M: Personagens"):format(cfg.DisplayName)
			hudHeaderLabel.TextColor3 = cfg.AccentColor
		end
		if hpHeaderAccent then
			hpHeaderAccent.Color = cfg.AccentColor
		end
		for i = 1, 4 do
			skillCooldownEnd[i] = 0
			local slot = skillSlots[i]
			local skill = cfg.BaseSkills[i]
			if slot then
				slot.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
				slot.Text = if skill then ("[%d]\n%s"):format(i, skill.Name) else ("[%d]\n-"):format(i)
			end
		end
		rebuildCharacterMenu()
	end

	-- Painel lateral direito de opções rápidas
	local controlsPanel = Instance.new("Frame")
	controlsPanel.Size = UDim2.fromOffset(180, 234)
	controlsPanel.Position = UDim2.new(1, -196, 1, -252)
	controlsPanel.BackgroundTransparency = 1
	controlsPanel.Parent = screenGui

	local panelLayout = Instance.new("UIListLayout")
	panelLayout.FillDirection = Enum.FillDirection.Vertical
	panelLayout.Padding = UDim.new(0, 6)
	panelLayout.Parent = controlsPanel

	local charBtn = Instance.new("TextButton")
	charBtn.Size = UDim2.fromOffset(180, 34)
	charBtn.BackgroundColor3 = Color3.fromRGB(80, 55, 165)
	charBtn.BackgroundTransparency = 0.12
	charBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	charBtn.Font = Enum.Font.GothamBold
	charBtn.TextSize = 12
	charBtn.Text = "Personagens [M]"
	charBtn.AutoButtonColor = true
	charBtn.Parent = controlsPanel
	local charBtnCorner = Instance.new("UICorner")
	charBtnCorner.CornerRadius = UDim.new(0, 8)
	charBtnCorner.Parent = charBtn
	charMenuButton = charBtn

	charBtn.MouseButton1Click:Connect(function()
		rebuildCharacterMenu()
		charMenu.Visible = not charMenu.Visible
	end)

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
			local cfg = getActiveConfig()
			for i, skill in cfg.BaseSkills do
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
	local root = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not root then
		return
	end

	local pos = root.Position
	AnimeVFX.FlashCharacterRim(target, color, if isFinisher then 0.26 else 0.14)
	AnimeVFX.SpawnCelBurst(
		pos,
		if isFinisher then 1.6 else 0.9,
		if isFinisher then 6.2 else 3.4,
		Color3.fromRGB(255, 255, 255),
		color,
		if isFinisher then 0.22 else 0.16,
		if isFinisher then 12 else 6
	)
	AnimeVFX.SpawnCrescentSlash(
		root.CFrame * CFrame.Angles(math.rad((math.random() - 0.5) * 70), math.rad((math.random() - 0.5) * 60), math.rad((math.random() - 0.5) * 90)),
		0.7,
		if isFinisher then 4.5 else 2.6,
		150,
		if isFinisher then 0.65 else 0.4,
		Color3.fromRGB(255, 255, 255),
		color,
		0.18,
		24
	)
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

		local attCfg = if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model")
			then CharacterRegistry.Get(data.Attacker:GetAttribute("CharacterId") :: string?)
			else getActiveConfig()
		local isCursed = attCfg.VFXStyle == "CursedEnergy"
		local color = if isFinisher
			then (if isCursed then Color3.fromRGB(45, 200, 255) else Color3.fromRGB(255, 85, 25))
			else (if isCursed then Color3.fromRGB(115, 230, 255) else Color3.fromRGB(255, 205, 105))
		spawnHitEffect(data.Target, color, isFinisher)
		if isFinisher and (data.Attacker == localPlayer.Character or data.Target == localPlayer.Character) then
			AnimeVFX.PlayImpactFrame(color, 0.045, false)
		end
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
			AnimeVFX.FlashSpeedLines(getActiveConfig().AccentColor, 0.22, 0.45)
		end
	elseif eventType == "DoubleJump" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		if data.Character ~= localPlayer.Character then
			R15Animator.PlayDoubleJump(data.Character, (data.Direction :: string?) or "Forward")
		end
	elseif eventType == "SkillCooldown" and typeof(data.Slot) == "number" and typeof(data.Cooldown) == "number" then
		local slotIdx = data.Slot :: number
		local cd = data.Cooldown :: number
		local castCharId = getActiveCharacterId()
		skillCooldownEnd[slotIdx] = os.clock() + cd
		task.spawn(function()
			local slot = skillSlots[slotIdx]
			local skill = CharacterRegistry.Get(castCharId).BaseSkills[slotIdx]
			if not slot or not skill then
				return
			end
			slot.BackgroundColor3 = Color3.fromRGB(55, 28, 24)
			while os.clock() < (skillCooldownEnd[slotIdx] or 0) and getActiveCharacterId() == castCharId do
				local left = math.max(0, (skillCooldownEnd[slotIdx] or 0) - os.clock())
				slot.Text = ("[%d] %.1fs\n%s"):format(slotIdx, left, skill.Name)
				task.wait(0.1)
			end
			if getActiveCharacterId() == castCharId then
				slot.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
				slot.Text = ("[%d]\n%s"):format(slotIdx, skill.Name)
			end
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
		elseif data.Character == localPlayer.Character and skillId == "ManjiKick" then
			task.delay(0.36, function()
				shakeCamera(0.65)
				kickFOV(6, 0.25)
			end)
		end
	elseif eventType == "SkillStop" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local skillId = (data.SkillId :: string?) or ""
		local recovery = (data.Recovery :: number?) or 0.22
		R15Animator.StopSkill(data.Character, skillId, recovery)
	elseif eventType == "SkillDashStart" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local skillId = (data.SkillId :: string?) or ""
		local dur = (data.Duration :: number?) or 0.42
		R15Animator.PlaySkillDashStart(data.Character, skillId, dur, data.Critical == true)
		if data.Character == localPlayer.Character then
			kickFOV(if skillId == "BlackFlash" then 10 else 8, 0.35)
		end
	elseif eventType == "SkillImpact" and typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then
		local skillId = (data.SkillId :: string?) or ""
		local dur = (data.Duration :: number?) or 0.34
		local target = if typeof(data.Target) == "Instance" and data.Target:IsA("Model") then data.Target else nil
		local isCrit = data.Critical == true
		R15Animator.PlaySkillImpact(data.Attacker, target, skillId, dur, data.Blocked == true, isCrit)
		if data.Attacker == localPlayer.Character then
			if skillId == "BlackFlash" then
				shakeCamera(if isCrit then 1.6 else 1.2)
				kickFOV(if isCrit then 12 else 9, 0.28)
			else
				shakeCamera(1.15)
				kickFOV(7, 0.2)
			end
		end
	elseif eventType == "SkillHit" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local isHeavy = data.Heavy == true
		local skillId = (data.SkillId :: string?) or ""
		local isCursed = skillId == "DivergentFist" or skillId == "ManjiKick" or skillId == "CursedRush"
		local sparkColor = if isCursed then Color3.fromRGB(55, 205, 255) else Color3.fromRGB(255, 110, 25)
		local dmgColor = if isCursed then Color3.fromRGB(85, 220, 255) else Color3.fromRGB(255, 150, 40)
		spawnHitEffect(data.Target, sparkColor, isHeavy)
		if data.Attacker == localPlayer.Character then
			if typeof(data.Damage) == "number" then
				spawnDamageNumber(data.Target, data.Damage :: number, dmgColor, isHeavy)
			end
			if isHeavy then
				shakeCamera(0.6)
			end
		end
	elseif eventType == "DivergentEcho" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		YujiVFX.SpawnDivergentEchoBurst(data.Target)
		if data.Attacker == localPlayer.Character or data.Target == localPlayer.Character then
			shakeCamera(0.85)
			kickFOV(5, 0.22)
		end
		if data.Attacker == localPlayer.Character and typeof(data.Damage) == "number" then
			spawnDamageNumber(data.Target, data.Damage :: number, Color3.fromRGB(120, 240, 255), true)
		end
	elseif eventType == "BlackFlashWindow" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local dur = (data.Duration :: number?) or 0.34
		YujiVFX.SpawnBlackFlashTimingRing(data.Character, dur)
		blackFlashWindowUntil = os.clock() + dur + 0.04
		if blackFlashBanner then
			blackFlashBanner.Text = "⚡ FULGOR NEGRO — APERTE [4] OU [M1]!"
			blackFlashBanner.TextColor3 = Color3.fromRGB(255, 65, 95)
			blackFlashBanner.Visible = true
			task.delay(dur + 0.05, function()
				if blackFlashBanner and os.clock() >= blackFlashWindowUntil then
					blackFlashBanner.Visible = false
				end
			end)
		end
	elseif eventType == "BlackFlashCritArmed" then
		blackFlashWindowUntil = 0
		if blackFlashBanner then
			blackFlashBanner.Text = "★ FULGOR NEGRO CRÍTICO ARMADO! ★"
			blackFlashBanner.TextColor3 = Color3.fromRGB(255, 225, 90)
			blackFlashBanner.Visible = true
			task.delay(0.45, function()
				if blackFlashBanner then
					blackFlashBanner.Visible = false
				end
			end)
		end
	elseif eventType == "BlackFlashHit" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local isCrit = data.Critical == true
		if data.Attacker == localPlayer.Character and typeof(data.Damage) == "number" then
			spawnDamageNumber(data.Target, data.Damage :: number, if isCrit then Color3.fromRGB(255, 35, 70) else Color3.fromRGB(255, 95, 115), true)
		end
		if data.Target == localPlayer.Character then
			shakeCamera(1.3)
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
			if skillId == "CursedRush" then
				shakeCamera(0.45)
				task.delay(0.45, function()
					shakeCamera(0.65)
					kickFOV(5, 0.2)
				end)
				task.delay(0.78, function()
					shakeCamera(0.75)
					kickFOV(6, 0.22)
				end)
				task.delay(explosionTime, function()
					shakeCamera(1.35)
					kickFOV(9, 0.32)
				end)
			else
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
		if os.clock() <= blackFlashWindowUntil then
			blackFlashWindowUntil = 0
			combatActionRemote:FireServer("BlackFlashTrigger")
			return
		end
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
	elseif input.KeyCode == Enum.KeyCode.M then
		if characterMenuFrame then
			rebuildCharacterMenu()
			characterMenuFrame.Visible = not characterMenuFrame.Visible
		end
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
		if os.clock() <= blackFlashWindowUntil then
			blackFlashWindowUntil = 0
			combatActionRemote:FireServer("BlackFlashTrigger")
			return
		end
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
		local skill = getActiveConfig().BaseSkills[2]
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
	blackFlashWindowUntil = 0
	airToken += 1
	character:GetAttributeChangedSignal("State"):Connect(onStateChanged)
	character:GetAttributeChangedSignal("CharacterId"):Connect(refreshHUDForCharacter)
	character:GetAttributeChangedSignal("SkinId"):Connect(refreshHUDForCharacter)
	refreshHUDForCharacter()
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	character:WaitForChild("UpperTorso", 5)
	character:WaitForChild("HumanoidRootPart", 5)
	if humanoid then
		attachCameraToHumanoid(humanoid)
		R15Animator.BindCharacter(character)
		updateSprintSpeed()
		updateHealthBar(humanoid)
		humanoid.HealthChanged:Connect(function()
			updateHealthBar(humanoid)
		end)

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

AnimeVFX.SetupLighting()
R15Animator.Start()
createBasicHUD()
refreshHUDForCharacter()
if localPlayer.Character then
	local hum = localPlayer.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		updateHealthBar(hum)
	end
end
