--!strict

-- HUD estilo Anime Battlegrounds:
-- • Superior esquerdo: engrenagem de configurações + silhueta de personagem [M]
-- • Inferior direito: skills [1..4] empilhadas na vertical
-- • Inferior centro: linha discreta de controles (deixa canto inferior esquerdo livre pro Chat)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRegistry = require(Shared:WaitForChild("Characters"))

local BattlegroundsHUD = {}

export type Callbacks = {
	GetCharacterId: () -> string,
	GetSkinId: () -> string,
	GetConfig: () -> any,
	SelectCharacter: (charId: string, skinId: string) -> (),
	UseSkill: (slotIndex: number, isPressed: boolean) -> (),
	ToggleSprintMode: () -> boolean,
	ToggleShiftLock: () -> boolean,
	ToggleNoCooldown: () -> boolean,
	ToggleDamageNumbers: () -> boolean,
	ToggleHitboxes: () -> boolean,
	GetStates: () -> {
		SprintToggleMode: boolean,
		ShiftLock: boolean,
		NoCooldowns: boolean,
		DamageNumbers: boolean,
		ShowHitboxes: boolean,
	},
}

export type HUDController = {
	ScreenGui: ScreenGui,
	RefreshCharacter: () -> (),
	SyncOptions: () -> (),
	StartCooldown: (slotIndex: number, duration: number) -> (),
	ClearCooldowns: () -> (),
	PulseSkill: (slotIndex: number) -> (),
	ShowBlackFlashPrompt: (duration: number) -> (),
	ShowBlackFlashArmed: () -> (),
	RegisterComboHit: (damage: number, accentOverride: Color3?) -> (),
	ToggleCharacterMenu: () -> (),
	ClosePopovers: () -> (),
}

local PALETTE = {
	PanelBg = Color3.fromRGB(16, 17, 23),
	SlotBg = Color3.fromRGB(20, 22, 29),
	SlotHover = Color3.fromRGB(30, 33, 44),
	InkBorder = Color3.fromRGB(7, 8, 12),
	MenuBorder = Color3.fromRGB(48, 52, 68),
	RowBg = Color3.fromRGB(26, 28, 37),
	TextMain = Color3.fromRGB(242, 244, 248),
	TextDim = Color3.fromRGB(170, 176, 192),
	ToggleOn = Color3.fromRGB(44, 168, 96),
	ToggleOff = Color3.fromRGB(48, 52, 66),
	ToggleBlue = Color3.fromRGB(52, 118, 196),
	AlertRed = Color3.fromRGB(255, 58, 82),
	AlertGold = Color3.fromRGB(255, 218, 84),
}

local function addCorner(parent: GuiObject, radiusPx: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radiusPx)
	c.Parent = parent
end

local function addOutline(parent: GuiObject, color: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function tweenProp(inst: Instance, duration: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	TweenService:Create(
		inst,
		TweenInfo.new(duration, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	):Play()
end

-- Move o chat padrão do Roblox para o canto inferior esquerdo para não cobrir os botões superiores
local function repositionRobloxChat()
	task.spawn(function()
		local chatWindow = TextChatService:WaitForChild("ChatWindowConfiguration", 5)
		if chatWindow and chatWindow:IsA("ChatWindowConfiguration") then
			pcall(function()
				chatWindow.HorizontalAlignment = Enum.HorizontalAlignment.Left
				chatWindow.VerticalAlignment = Enum.VerticalAlignment.Bottom
				chatWindow.WidthScale = 0.85
				chatWindow.HeightScale = 0.72
			end)
		end

		pcall(function()
			StarterGui:SetCore("ChatWindowPosition", UDim2.new(0, 14, 1, -220))
		end)
	end)
end

-- Ícone geométrico de engrenagem (sem emoji/asset externo)
local function buildGearIcon(parent: GuiObject): (Frame, { Frame }, Frame)
	local icon = Instance.new("Frame")
	icon.Name = "GearIcon"
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromOffset(18, 18)
	icon.BackgroundTransparency = 1
	icon.Parent = parent

	local inkParts: { Frame } = {}
	for _, angle in { 0, 45, 90, 135 } do
		local tooth = Instance.new("Frame")
		tooth.AnchorPoint = Vector2.new(0.5, 0.5)
		tooth.Position = UDim2.fromScale(0.5, 0.5)
		tooth.Size = UDim2.fromOffset(4, 16)
		tooth.Rotation = angle
		tooth.BackgroundColor3 = PALETTE.TextDim
		tooth.BorderSizePixel = 0
		tooth.ZIndex = 1
		tooth.Parent = icon
		addCorner(tooth, 1)
		table.insert(inkParts, tooth)
	end

	local body = Instance.new("Frame")
	body.AnchorPoint = Vector2.new(0.5, 0.5)
	body.Position = UDim2.fromScale(0.5, 0.5)
	body.Size = UDim2.fromOffset(11, 11)
	body.BackgroundColor3 = PALETTE.TextDim
	body.BorderSizePixel = 0
	body.ZIndex = 2
	body.Parent = icon
	addCorner(body, 11)
	table.insert(inkParts, body)

	local hole = Instance.new("Frame")
	hole.AnchorPoint = Vector2.new(0.5, 0.5)
	hole.Position = UDim2.fromScale(0.5, 0.5)
	hole.Size = UDim2.fromOffset(5, 5)
	hole.BackgroundColor3 = PALETTE.SlotBg
	hole.BorderSizePixel = 0
	hole.ZIndex = 3
	hole.Parent = icon
	addCorner(hole, 5)

	return icon, inkParts, hole
end

-- Silhueta simples de personagem (cabeça + busto/ombros)
local function buildCharacterSilhouette(parent: GuiObject): { Frame }
	local icon = Instance.new("Frame")
	icon.Name = "SilhouetteIcon"
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 9, 0.5, 0)
	icon.Size = UDim2.fromOffset(16, 18)
	icon.BackgroundTransparency = 1
	icon.ClipsDescendants = true
	icon.Parent = parent

	local head = Instance.new("Frame")
	head.AnchorPoint = Vector2.new(0.5, 0)
	head.Position = UDim2.new(0.5, 0, 0, 1)
	head.Size = UDim2.fromOffset(7, 7)
	head.BackgroundColor3 = PALETTE.TextDim
	head.BorderSizePixel = 0
	head.Parent = icon
	addCorner(head, 7)

	local shoulders = Instance.new("Frame")
	shoulders.AnchorPoint = Vector2.new(0.5, 0)
	shoulders.Position = UDim2.new(0.5, 0, 0, 9)
	shoulders.Size = UDim2.fromOffset(14, 12)
	shoulders.BackgroundColor3 = PALETTE.TextDim
	shoulders.BorderSizePixel = 0
	shoulders.Parent = icon
	addCorner(shoulders, 6)

	return { head, shoulders }
end

type SkillSlotRefs = {
	Button: TextButton,
	Scale: UIScale,
	AccentLine: Frame,
	KeyLabel: TextLabel,
	NameLabel: TextLabel,
	CooldownVeil: Frame,
	CooldownFill: Frame,
	CooldownText: TextLabel,
	Token: number,
}

function BattlegroundsHUD.Create(playerGui: PlayerGui, callbacks: Callbacks): HUDController
	local existing = playerGui:FindFirstChild("BattlegroundsHUD")
	if existing then
		existing:Destroy()
	end

	repositionRobloxChat()

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "BattlegroundsHUD"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	local showControlsText = true
	local bfBannerToken = 0
	local comboCount = 0
	local comboDamage = 0
	local comboToken = 0

	-- =========================================================================
	-- MIRA SHIFTLOCK
	-- =========================================================================
	local crosshair = Instance.new("Frame")
	crosshair.Name = "ShiftLockCrosshair"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(6, 6)
	crosshair.BackgroundColor3 = Color3.new(1, 1, 1)
	crosshair.BackgroundTransparency = 0.08
	crosshair.Visible = false
	crosshair.ZIndex = 10
	crosshair.Parent = screenGui
	addCorner(crosshair, 6)
	addOutline(crosshair, PALETTE.InkBorder, 1.5, 0.1)

	-- =========================================================================
	-- CANTO SUPERIOR ESQUERDO (Engrenagem + Silhueta de Personagem [M])
	-- =========================================================================
	local topLeftDock = Instance.new("Frame")
	topLeftDock.Name = "TopLeftActions"
	topLeftDock.AnchorPoint = Vector2.new(0, 0)
	topLeftDock.Position = UDim2.fromOffset(14, 62)
	topLeftDock.Size = UDim2.fromOffset(120, 34)
	topLeftDock.BackgroundTransparency = 1
	topLeftDock.ZIndex = 12
	topLeftDock.Parent = screenGui

	local topLeftLayout = Instance.new("UIListLayout")
	topLeftLayout.FillDirection = Enum.FillDirection.Horizontal
	topLeftLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	topLeftLayout.Padding = UDim.new(0, 6)
	topLeftLayout.Parent = topLeftDock

	local optionsBtn = Instance.new("TextButton")
	optionsBtn.Name = "SettingsGearButton"
	optionsBtn.Size = UDim2.fromOffset(34, 34)
	optionsBtn.BackgroundColor3 = PALETTE.SlotBg
	optionsBtn.BackgroundTransparency = 0.1
	optionsBtn.Text = ""
	optionsBtn.AutoButtonColor = false
	optionsBtn.Selectable = false
	optionsBtn.LayoutOrder = 1
	optionsBtn.Parent = topLeftDock
	addCorner(optionsBtn, 4)
	addOutline(optionsBtn, PALETTE.InkBorder, 1.5, 0)

	local gearIcon, gearInkParts, gearHole = buildGearIcon(optionsBtn)

	local fightersBtn = Instance.new("TextButton")
	fightersBtn.Name = "CharacterSelectButton"
	fightersBtn.Size = UDim2.fromOffset(62, 34)
	fightersBtn.BackgroundColor3 = PALETTE.SlotBg
	fightersBtn.BackgroundTransparency = 0.1
	fightersBtn.Text = ""
	fightersBtn.AutoButtonColor = false
	fightersBtn.Selectable = false
	fightersBtn.ClipsDescendants = true
	fightersBtn.LayoutOrder = 2
	fightersBtn.Parent = topLeftDock
	addCorner(fightersBtn, 4)
	addOutline(fightersBtn, PALETTE.InkBorder, 1.5, 0)

	local silhouetteParts = buildCharacterSilhouette(fightersBtn)

	local fighterKeyLabel = Instance.new("TextLabel")
	fighterKeyLabel.Position = UDim2.fromOffset(29, 0)
	fighterKeyLabel.Size = UDim2.new(1, -35, 1, 0)
	fighterKeyLabel.BackgroundTransparency = 1
	fighterKeyLabel.Text = "[M]"
	fighterKeyLabel.TextColor3 = PALETTE.TextMain
	fighterKeyLabel.TextStrokeColor3 = PALETTE.InkBorder
	fighterKeyLabel.TextStrokeTransparency = 0.35
	fighterKeyLabel.Font = Enum.Font.GothamBlack
	fighterKeyLabel.TextSize = 11
	fighterKeyLabel.TextXAlignment = Enum.TextXAlignment.Left
	fighterKeyLabel.Parent = fightersBtn

	local fightersAccent = Instance.new("Frame")
	fightersAccent.AnchorPoint = Vector2.new(0, 1)
	fightersAccent.Position = UDim2.fromScale(0, 1)
	fightersAccent.Size = UDim2.new(1, 0, 0, 2)
	fightersAccent.BackgroundColor3 = callbacks.GetConfig().AccentColor
	fightersAccent.BorderSizePixel = 0
	fightersAccent.Parent = fightersBtn

	-- =========================================================================
	-- SKILLS NA VERTICAL (Canto Inferior Direito)
	-- =========================================================================
	local skillBar = Instance.new("Frame")
	skillBar.Name = "SkillBar"
	skillBar.AnchorPoint = Vector2.new(1, 1)
	skillBar.Position = UDim2.new(1, -16, 1, -16)
	skillBar.Size = UDim2.fromOffset(188, 194)
	skillBar.BackgroundTransparency = 1
	skillBar.ZIndex = 5
	skillBar.Parent = screenGui

	local skillLayout = Instance.new("UIListLayout")
	skillLayout.FillDirection = Enum.FillDirection.Vertical
	skillLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	skillLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	skillLayout.Padding = UDim.new(0, 6)
	skillLayout.Parent = skillBar

	local skillSlots: { [number]: SkillSlotRefs } = {}
	local skillCooldownEnd: { [number]: number } = { 0, 0, 0, 0 }
	local hoveredSlot: number? = nil

	local skillTooltip = Instance.new("Frame")
	skillTooltip.Name = "SkillTooltip"
	skillTooltip.AnchorPoint = Vector2.new(1, 1)
	skillTooltip.Position = UDim2.new(1, -212, 1, -16)
	skillTooltip.Size = UDim2.fromOffset(238, 0)
	skillTooltip.AutomaticSize = Enum.AutomaticSize.Y
	skillTooltip.BackgroundColor3 = PALETTE.PanelBg
	skillTooltip.BackgroundTransparency = 0.08
	skillTooltip.Visible = false
	skillTooltip.ZIndex = 20
	skillTooltip.Parent = screenGui
	addCorner(skillTooltip, 4)
	addOutline(skillTooltip, PALETTE.InkBorder, 1.5, 0)

	local tipAccent = Instance.new("Frame")
	tipAccent.Name = "TipAccent"
	tipAccent.AnchorPoint = Vector2.new(1, 0)
	tipAccent.Position = UDim2.fromScale(1, 0)
	tipAccent.Size = UDim2.new(0, 3, 1, 0)
	tipAccent.BackgroundColor3 = callbacks.GetConfig().AccentColor
	tipAccent.BorderSizePixel = 0
	tipAccent.ZIndex = 22
	tipAccent.Parent = skillTooltip

	local tipBody = Instance.new("Frame")
	tipBody.Name = "TipBody"
	tipBody.Size = UDim2.new(1, -4, 0, 0)
	tipBody.AutomaticSize = Enum.AutomaticSize.Y
	tipBody.BackgroundTransparency = 1
	tipBody.ZIndex = 21
	tipBody.Parent = skillTooltip

	local tipPad = Instance.new("UIPadding")
	tipPad.PaddingLeft = UDim.new(0, 10)
	tipPad.PaddingRight = UDim.new(0, 8)
	tipPad.PaddingTop = UDim.new(0, 8)
	tipPad.PaddingBottom = UDim.new(0, 9)
	tipPad.Parent = tipBody

	local tipLayout = Instance.new("UIListLayout")
	tipLayout.FillDirection = Enum.FillDirection.Vertical
	tipLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tipLayout.Padding = UDim.new(0, 3)
	tipLayout.Parent = tipBody

	local tipTitle = Instance.new("TextLabel")
	tipTitle.LayoutOrder = 1
	tipTitle.Size = UDim2.new(1, 0, 0, 16)
	tipTitle.BackgroundTransparency = 1
	tipTitle.Text = ""
	tipTitle.TextColor3 = PALETTE.TextMain
	tipTitle.Font = Enum.Font.GothamBlack
	tipTitle.TextSize = 13
	tipTitle.TextXAlignment = Enum.TextXAlignment.Left
	tipTitle.TextTruncate = Enum.TextTruncate.AtEnd
	tipTitle.ZIndex = 22
	tipTitle.Parent = tipBody

	local tipStats = Instance.new("TextLabel")
	tipStats.LayoutOrder = 2
	tipStats.Size = UDim2.new(1, 0, 0, 14)
	tipStats.BackgroundTransparency = 1
	tipStats.Text = ""
	tipStats.TextColor3 = PALETTE.TextDim
	tipStats.Font = Enum.Font.GothamBold
	tipStats.TextSize = 11
	tipStats.TextXAlignment = Enum.TextXAlignment.Left
	tipStats.ZIndex = 22
	tipStats.Parent = tipBody

	local tipDesc = Instance.new("TextLabel")
	tipDesc.LayoutOrder = 3
	tipDesc.Size = UDim2.new(1, 0, 0, 0)
	tipDesc.AutomaticSize = Enum.AutomaticSize.Y
	tipDesc.BackgroundTransparency = 1
	tipDesc.Text = ""
	tipDesc.TextColor3 = PALETTE.TextDim
	tipDesc.Font = Enum.Font.GothamMedium
	tipDesc.TextSize = 11
	tipDesc.TextWrapped = true
	tipDesc.TextXAlignment = Enum.TextXAlignment.Left
	tipDesc.TextYAlignment = Enum.TextYAlignment.Top
	tipDesc.ZIndex = 22
	tipDesc.Parent = tipBody

	local function updateTooltip(slotIndex: number?)
		hoveredSlot = slotIndex
		if not slotIndex then
			skillTooltip.Visible = false
			return
		end
		local cfg = callbacks.GetConfig()
		local skill = cfg.BaseSkills[slotIndex]
		if not skill then
			skillTooltip.Visible = false
			return
		end

		local cdStr = if math.abs(skill.Cooldown - math.round(skill.Cooldown)) < 0.05
			then string.format("%.0fs", skill.Cooldown)
			else string.format("%.1fs", skill.Cooldown)
		local parts = {
			string.format("Dano %d", skill.Damage),
			"Recarga " .. cdStr,
		}
		if skill.GuardBreak then
			table.insert(parts, "Quebra Defesa")
		end
		if skill.Holdable then
			table.insert(parts, "Segurar")
		end

		tipAccent.BackgroundColor3 = cfg.AccentColor
		tipTitle.Text = string.format("[%d] %s", slotIndex, skill.Name)
		tipStats.Text = table.concat(parts, "  •  ")
		tipStats.TextColor3 = cfg.AccentColor
		tipDesc.Text = skill.Description
		skillTooltip.Position = UDim2.new(1, -212, 1, -16 - (4 - slotIndex) * 50)
		skillTooltip.Visible = true
	end

	for i = 1, 4 do
		local btn = Instance.new("TextButton")
		btn.Name = "SkillSlot_" .. tostring(i)
		btn.Size = UDim2.fromOffset(186, 44)
		btn.BackgroundColor3 = PALETTE.SlotBg
		btn.BackgroundTransparency = 0.14
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.Selectable = false
		btn.ClipsDescendants = true
		btn.LayoutOrder = i
		btn.Parent = skillBar
		addCorner(btn, 3)
		addOutline(btn, PALETTE.InkBorder, 1.5, 0)

		local scale = Instance.new("UIScale")
		scale.Scale = 1
		scale.Parent = btn

		-- Faixa vertical na borda direita indicando o elemento/cor do personagem
		local accentLine = Instance.new("Frame")
		accentLine.AnchorPoint = Vector2.new(1, 0)
		accentLine.Position = UDim2.fromScale(1, 0)
		accentLine.Size = UDim2.new(0, 3, 1, 0)
		accentLine.BackgroundColor3 = PALETTE.TextMain
		accentLine.BorderSizePixel = 0
		accentLine.ZIndex = 3
		accentLine.Parent = btn

		local keyLabel = Instance.new("TextLabel")
		keyLabel.AnchorPoint = Vector2.new(0, 0.5)
		keyLabel.Position = UDim2.new(0, 9, 0.5, 0)
		keyLabel.Size = UDim2.fromOffset(18, 22)
		keyLabel.BackgroundTransparency = 1
		keyLabel.Text = tostring(i)
		keyLabel.TextColor3 = PALETTE.TextDim
		keyLabel.TextStrokeColor3 = PALETTE.InkBorder
		keyLabel.TextStrokeTransparency = 0.3
		keyLabel.Font = Enum.Font.GothamBlack
		keyLabel.TextSize = 13
		keyLabel.TextXAlignment = Enum.TextXAlignment.Left
		keyLabel.ZIndex = 2
		keyLabel.Parent = btn

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Position = UDim2.fromOffset(29, 4)
		nameLabel.Size = UDim2.new(1, -39, 1, -8)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Text = "-"
		nameLabel.TextColor3 = PALETTE.TextMain
		nameLabel.TextStrokeColor3 = PALETTE.InkBorder
		nameLabel.TextStrokeTransparency = 0.35
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextSize = 12
		nameLabel.TextScaled = true
		nameLabel.TextWrapped = true
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextYAlignment = Enum.TextYAlignment.Center
		nameLabel.ZIndex = 2
		nameLabel.Parent = btn

		local textConstraint = Instance.new("UITextSizeConstraint")
		textConstraint.MinTextSize = 9
		textConstraint.MaxTextSize = 12
		textConstraint.Parent = nameLabel

		local cdVeil = Instance.new("Frame")
		cdVeil.Name = "CooldownOverlay"
		cdVeil.Size = UDim2.fromScale(1, 1)
		cdVeil.BackgroundColor3 = Color3.fromRGB(6, 7, 10)
		cdVeil.BackgroundTransparency = 0.45
		cdVeil.Visible = false
		cdVeil.ZIndex = 4
		cdVeil.Parent = btn

		local cdFill = Instance.new("Frame")
		cdFill.AnchorPoint = Vector2.new(0, 0)
		cdFill.Position = UDim2.fromScale(0, 0)
		cdFill.Size = UDim2.fromScale(1, 1)
		cdFill.BackgroundColor3 = Color3.fromRGB(8, 9, 13)
		cdFill.BackgroundTransparency = 0.22
		cdFill.BorderSizePixel = 0
		cdFill.ZIndex = 5
		cdFill.Parent = cdVeil

		local cdText = Instance.new("TextLabel")
		cdText.AnchorPoint = Vector2.new(1, 0.5)
		cdText.Position = UDim2.new(1, -10, 0.5, 0)
		cdText.Size = UDim2.fromOffset(48, 24)
		cdText.BackgroundTransparency = 1
		cdText.Text = ""
		cdText.TextColor3 = PALETTE.TextMain
		cdText.TextStrokeColor3 = PALETTE.InkBorder
		cdText.TextStrokeTransparency = 0.2
		cdText.Font = Enum.Font.GothamBlack
		cdText.TextSize = 13
		cdText.TextXAlignment = Enum.TextXAlignment.Right
		cdText.ZIndex = 6
		cdText.Parent = cdVeil

		btn.MouseEnter:Connect(function()
			tweenProp(btn, 0.1, { BackgroundColor3 = PALETTE.SlotHover })
			updateTooltip(i)
		end)
		btn.MouseLeave:Connect(function()
			tweenProp(btn, 0.12, { BackgroundColor3 = PALETTE.SlotBg })
			if hoveredSlot == i then
				updateTooltip(nil)
			end
			local skill = callbacks.GetConfig().BaseSkills[i]
			if skill and skill.Holdable then
				callbacks.UseSkill(i, false)
			end
		end)
		btn.MouseButton1Down:Connect(function()
			tweenProp(scale, 0.07, { Scale = 0.96 })
			callbacks.UseSkill(i, true)
		end)
		btn.MouseButton1Up:Connect(function()
			tweenProp(scale, 0.1, { Scale = 1 })
			local skill = callbacks.GetConfig().BaseSkills[i]
			if skill and skill.Holdable then
				callbacks.UseSkill(i, false)
			end
		end)

		skillSlots[i] = {
			Button = btn,
			Scale = scale,
			AccentLine = accentLine,
			KeyLabel = keyLabel,
			NameLabel = nameLabel,
			CooldownVeil = cdVeil,
			CooldownFill = cdFill,
			CooldownText = cdText,
			Token = 0,
		}
	end

	-- =========================================================================
	-- AVISO DO FULGOR NEGRO
	-- =========================================================================
	local bfBanner = Instance.new("TextLabel")
	bfBanner.Name = "BlackFlashBanner"
	bfBanner.AnchorPoint = Vector2.new(0.5, 1)
	bfBanner.Position = UDim2.new(0.5, 0, 1, -46)
	bfBanner.Size = UDim2.fromOffset(360, 28)
	bfBanner.BackgroundColor3 = PALETTE.PanelBg
	bfBanner.BackgroundTransparency = 0.35
	bfBanner.Text = "FULGOR NEGRO — APERTE [4] OU [M1]"
	bfBanner.TextColor3 = PALETTE.AlertRed
	bfBanner.TextStrokeColor3 = PALETTE.InkBorder
	bfBanner.TextStrokeTransparency = 0.15
	bfBanner.Font = Enum.Font.GothamBlack
	bfBanner.TextSize = 14
	bfBanner.Visible = false
	bfBanner.ZIndex = 12
	bfBanner.Parent = screenGui
	addCorner(bfBanner, 3)

	local bfScale = Instance.new("UIScale")
	bfScale.Scale = 1
	bfScale.Parent = bfBanner

	-- =========================================================================
	-- CONTADOR DE COMBO (Posicionado acima do chat do canto inferior esquerdo)
	-- =========================================================================
	local comboFrame = Instance.new("Frame")
	comboFrame.Name = "ComboCounter"
	comboFrame.AnchorPoint = Vector2.new(0, 0.5)
	comboFrame.Position = UDim2.new(0, 22, 0.45, 0)
	comboFrame.Size = UDim2.fromOffset(180, 48)
	comboFrame.BackgroundTransparency = 1
	comboFrame.Rotation = -4
	comboFrame.Visible = false
	comboFrame.ZIndex = 6
	comboFrame.Parent = screenGui

	local comboScale = Instance.new("UIScale")
	comboScale.Scale = 1
	comboScale.Parent = comboFrame

	local comboCountLabel = Instance.new("TextLabel")
	comboCountLabel.Size = UDim2.new(1, 0, 0, 28)
	comboCountLabel.BackgroundTransparency = 1
	comboCountLabel.Text = "2 HITS"
	comboCountLabel.TextColor3 = PALETTE.TextMain
	comboCountLabel.TextStrokeColor3 = PALETTE.InkBorder
	comboCountLabel.TextStrokeTransparency = 0.18
	comboCountLabel.Font = Enum.Font.GothamBlack
	comboCountLabel.TextSize = 25
	comboCountLabel.TextXAlignment = Enum.TextXAlignment.Left
	comboCountLabel.Parent = comboFrame

	local comboDmgLabel = Instance.new("TextLabel")
	comboDmgLabel.Position = UDim2.fromOffset(2, 28)
	comboDmgLabel.Size = UDim2.new(1, 0, 0, 15)
	comboDmgLabel.BackgroundTransparency = 1
	comboDmgLabel.Text = "15 de dano"
	comboDmgLabel.TextColor3 = PALETTE.TextDim
	comboDmgLabel.TextStrokeColor3 = PALETTE.InkBorder
	comboDmgLabel.TextStrokeTransparency = 0.25
	comboDmgLabel.Font = Enum.Font.GothamBold
	comboDmgLabel.TextSize = 11
	comboDmgLabel.TextXAlignment = Enum.TextXAlignment.Left
	comboDmgLabel.Parent = comboFrame

	-- =========================================================================
	-- LINHA DISCRETA DE CONTROLES (Base central — deixa canto inferior esquerdo livre pro Chat)
	-- =========================================================================
	local controlsHint = Instance.new("TextLabel")
	controlsHint.Name = "ControlsHint"
	controlsHint.AnchorPoint = Vector2.new(0.5, 1)
	controlsHint.Position = UDim2.new(0.5, 0, 1, -10)
	controlsHint.Size = UDim2.fromOffset(480, 18)
	controlsHint.BackgroundTransparency = 1
	controlsHint.Text = "M1 Golpe  •  F Block  •  Q Dash  •  Shift Correr  •  C Câmera  •  2x Espaço Pulo"
	controlsHint.TextColor3 = PALETTE.TextMain
	controlsHint.TextTransparency = 0.24
	controlsHint.TextStrokeColor3 = PALETTE.InkBorder
	controlsHint.TextStrokeTransparency = 0.28
	controlsHint.Font = Enum.Font.GothamMedium
	controlsHint.TextSize = 11
	controlsHint.ZIndex = 5
	controlsHint.Parent = screenGui

	-- =========================================================================
	-- MENU DE CONFIGURAÇÕES (Abre abaixo da engrenagem no canto superior esquerdo)
	-- =========================================================================
	local optionsMenu = Instance.new("Frame")
	optionsMenu.Name = "OptionsPopover"
	optionsMenu.AnchorPoint = Vector2.new(0, 0)
	optionsMenu.Position = UDim2.fromOffset(14, 102)
	optionsMenu.Size = UDim2.fromOffset(238, 0)
	optionsMenu.AutomaticSize = Enum.AutomaticSize.Y
	optionsMenu.BackgroundColor3 = PALETTE.PanelBg
	optionsMenu.BackgroundTransparency = 0.06
	optionsMenu.Visible = false
	optionsMenu.ZIndex = 20
	optionsMenu.Parent = screenGui
	addCorner(optionsMenu, 4)
	addOutline(optionsMenu, PALETTE.MenuBorder, 1.5, 0)

	local optPad = Instance.new("UIPadding")
	optPad.PaddingTop = UDim.new(0, 10)
	optPad.PaddingBottom = UDim.new(0, 10)
	optPad.PaddingLeft = UDim.new(0, 10)
	optPad.PaddingRight = UDim.new(0, 10)
	optPad.Parent = optionsMenu

	local optLayout = Instance.new("UIListLayout")
	optLayout.FillDirection = Enum.FillDirection.Vertical
	optLayout.Padding = UDim.new(0, 5)
	optLayout.Parent = optionsMenu

	local optHeader = Instance.new("Frame")
	optHeader.Size = UDim2.new(1, 0, 0, 20)
	optHeader.BackgroundTransparency = 1
	optHeader.LayoutOrder = 1
	optHeader.Parent = optionsMenu

	local optTitle = Instance.new("TextLabel")
	optTitle.Size = UDim2.new(1, -24, 1, 0)
	optTitle.BackgroundTransparency = 1
	optTitle.Text = "Configurações"
	optTitle.TextColor3 = PALETTE.TextMain
	optTitle.Font = Enum.Font.GothamBlack
	optTitle.TextSize = 13
	optTitle.TextXAlignment = Enum.TextXAlignment.Left
	optTitle.Parent = optHeader

	local optClose = Instance.new("TextButton")
	optClose.AnchorPoint = Vector2.new(1, 0.5)
	optClose.Position = UDim2.new(1, 0, 0.5, 0)
	optClose.Size = UDim2.fromOffset(20, 20)
	optClose.BackgroundColor3 = PALETTE.RowBg
	optClose.Text = "X"
	optClose.TextColor3 = PALETTE.TextDim
	optClose.Font = Enum.Font.GothamBold
	optClose.TextSize = 11
	optClose.AutoButtonColor = false
	optClose.Selectable = false
	optClose.Parent = optHeader
	addCorner(optClose, 3)
	optClose.MouseButton1Click:Connect(function()
		optionsMenu.Visible = false
	end)

	local function createStateRow(order: number, labelText: string, onClick: () -> ()): TextButton
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 28)
		row.BackgroundColor3 = PALETTE.RowBg
		row.BackgroundTransparency = 0.2
		row.BorderSizePixel = 0
		row.LayoutOrder = order
		row.Parent = optionsMenu
		addCorner(row, 3)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(8, 0)
		lbl.Size = UDim2.new(1, -76, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = labelText
		lbl.TextColor3 = PALETTE.TextMain
		lbl.Font = Enum.Font.GothamMedium
		lbl.TextSize = 11
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row

		local statusBtn = Instance.new("TextButton")
		statusBtn.AnchorPoint = Vector2.new(1, 0.5)
		statusBtn.Position = UDim2.new(1, -5, 0.5, 0)
		statusBtn.Size = UDim2.fromOffset(60, 20)
		statusBtn.BackgroundColor3 = PALETTE.ToggleOff
		statusBtn.Text = "OFF"
		statusBtn.TextColor3 = PALETTE.TextMain
		statusBtn.Font = Enum.Font.GothamBold
		statusBtn.TextSize = 10
		statusBtn.AutoButtonColor = false
		statusBtn.Selectable = false
		statusBtn.Parent = row
		addCorner(statusBtn, 3)
		statusBtn.MouseButton1Click:Connect(onClick)

		return statusBtn
	end

	local syncOptions: () -> ()
	local sprintStateBtn = createStateRow(2, "Correr (Shift)", function()
		callbacks.ToggleSprintMode()
		syncOptions()
	end)
	local shiftStateBtn = createStateRow(3, "ShiftLock (C)", function()
		callbacks.ToggleShiftLock()
		syncOptions()
	end)
	local dmgStateBtn = createStateRow(4, "Números de Dano", function()
		callbacks.ToggleDamageNumbers()
		syncOptions()
	end)
	local controlsStateBtn = createStateRow(5, "Mostrar Controles", function()
		showControlsText = not showControlsText
		controlsHint.Visible = showControlsText
		syncOptions()
	end)
	local cdStateBtn = createStateRow(6, "Sem Cooldown", function()
		callbacks.ToggleNoCooldown()
		syncOptions()
	end)
	local hbStateBtn = createStateRow(7, "Ver Hitboxes", function()
		callbacks.ToggleHitboxes()
		syncOptions()
	end)

	local function setBtnState(btn: TextButton, active: boolean, activeText: string?, inactiveText: string?, activeColor: Color3?)
		btn.Text = if active then (activeText or "ON") else (inactiveText or "OFF")
		btn.BackgroundColor3 = if active then (activeColor or PALETTE.ToggleOn) else PALETTE.ToggleOff
	end

	-- =========================================================================
	-- MENU DE PERSONAGENS & SKINS (Abre abaixo dos botões do canto superior esquerdo)
	-- =========================================================================
	local charMenu = Instance.new("Frame")
	charMenu.Name = "CharacterSelectMenu"
	charMenu.AnchorPoint = Vector2.new(0, 0)
	charMenu.Position = UDim2.fromOffset(14, 102)
	charMenu.Size = UDim2.fromOffset(338, 0)
	charMenu.AutomaticSize = Enum.AutomaticSize.Y
	charMenu.BackgroundColor3 = PALETTE.PanelBg
	charMenu.BackgroundTransparency = 0.06
	charMenu.Visible = false
	charMenu.ZIndex = 22
	charMenu.Parent = screenGui
	addCorner(charMenu, 4)
	addOutline(charMenu, PALETTE.MenuBorder, 1.5, 0)

	local function rebuildCharacterMenu()
		for _, child in charMenu:GetChildren() do
			if not child:IsA("UICorner") and not child:IsA("UIStroke") then
				child:Destroy()
			end
		end

		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 10)
		pad.PaddingBottom = UDim.new(0, 10)
		pad.PaddingLeft = UDim.new(0, 10)
		pad.PaddingRight = UDim.new(0, 10)
		pad.Parent = charMenu

		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Vertical
		layout.Padding = UDim.new(0, 6)
		layout.Parent = charMenu

		local headerRow = Instance.new("Frame")
		headerRow.Size = UDim2.new(1, 0, 0, 20)
		headerRow.BackgroundTransparency = 1
		headerRow.Parent = charMenu

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -24, 1, 0)
		title.BackgroundTransparency = 1
		title.Text = "Personagens"
		title.TextColor3 = PALETTE.TextMain
		title.Font = Enum.Font.GothamBlack
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Parent = headerRow

		local closeBtn = Instance.new("TextButton")
		closeBtn.AnchorPoint = Vector2.new(1, 0.5)
		closeBtn.Position = UDim2.new(1, 0, 0.5, 0)
		closeBtn.Size = UDim2.fromOffset(20, 20)
		closeBtn.BackgroundColor3 = PALETTE.RowBg
		closeBtn.Text = "X"
		closeBtn.TextColor3 = PALETTE.TextDim
		closeBtn.Font = Enum.Font.GothamBold
		closeBtn.TextSize = 11
		closeBtn.AutoButtonColor = false
		closeBtn.Selectable = false
		closeBtn.Parent = headerRow
		addCorner(closeBtn, 3)
		closeBtn.MouseButton1Click:Connect(function()
			charMenu.Visible = false
		end)

		local activeCharId = callbacks.GetCharacterId()
		local activeSkinId = callbacks.GetSkinId()
		local activeCfg = callbacks.GetConfig()

		local tabsRow = Instance.new("Frame")
		tabsRow.Size = UDim2.new(1, 0, 0, 42)
		tabsRow.BackgroundTransparency = 1
		tabsRow.Parent = charMenu

		local tabLayout = Instance.new("UIListLayout")
		tabLayout.FillDirection = Enum.FillDirection.Horizontal
		tabLayout.Padding = UDim.new(0, 6)
		tabLayout.Parent = tabsRow

		local countChars = math.max(1, #CharacterRegistry.Order)
		local tabWidth = math.floor((318 - (countChars - 1) * 6) / countChars)

		for _, charId in CharacterRegistry.Order do
			local cfg = CharacterRegistry.Get(charId)
			local isSelected = (charId == activeCharId)

			local tabBtn = Instance.new("TextButton")
			tabBtn.Size = UDim2.fromOffset(tabWidth, 42)
			tabBtn.BackgroundColor3 = if isSelected then PALETTE.RowBg:Lerp(cfg.AccentColor, 0.22) else PALETTE.RowBg
			tabBtn.Text = ""
			tabBtn.AutoButtonColor = false
			tabBtn.Selectable = false
			tabBtn.Parent = tabsRow
			addCorner(tabBtn, 3)
			addOutline(
				tabBtn,
				if isSelected then cfg.AccentColor else PALETTE.InkBorder,
				if isSelected then 1.5 else 1,
				if isSelected then 0 else 0.25
			)

			local cTitle = Instance.new("TextLabel")
			cTitle.Position = UDim2.fromOffset(6, 4)
			cTitle.Size = UDim2.new(1, -12, 0, 17)
			cTitle.BackgroundTransparency = 1
			cTitle.Text = cfg.DisplayName
			cTitle.TextColor3 = PALETTE.TextMain
			cTitle.Font = Enum.Font.GothamBold
			cTitle.TextSize = 11
			cTitle.TextScaled = true
			cTitle.TextXAlignment = Enum.TextXAlignment.Left
			cTitle.Parent = tabBtn

			local cTitleConstraint = Instance.new("UITextSizeConstraint")
			cTitleConstraint.MinTextSize = 8
			cTitleConstraint.MaxTextSize = 11
			cTitleConstraint.Parent = cTitle

			local cSub = Instance.new("TextLabel")
			cSub.Position = UDim2.fromOffset(6, 21)
			cSub.Size = UDim2.new(1, -12, 0, 15)
			cSub.BackgroundTransparency = 1
			cSub.Text = cfg.Anime
			cSub.TextColor3 = if isSelected then cfg.AccentColor else PALETTE.TextDim
			cSub.Font = Enum.Font.GothamMedium
			cSub.TextSize = 10
			cSub.TextXAlignment = Enum.TextXAlignment.Left
			cSub.Parent = tabBtn

			tabBtn.MouseButton1Click:Connect(function()
				callbacks.SelectCharacter(charId, "Default")
				charMenu.Visible = false
			end)
		end

		local skinHeader = Instance.new("TextLabel")
		skinHeader.Size = UDim2.new(1, 0, 0, 16)
		skinHeader.BackgroundTransparency = 1
		skinHeader.Text = "Skins"
		skinHeader.TextColor3 = PALETTE.TextDim
		skinHeader.Font = Enum.Font.GothamBold
		skinHeader.TextSize = 11
		skinHeader.TextXAlignment = Enum.TextXAlignment.Left
		skinHeader.Parent = charMenu

		for _, skin in CharacterRegistry.GetSkinList(activeCharId) do
			local isSkinSelected = (skin.Id == activeSkinId)
			local sBtn = Instance.new("TextButton")
			sBtn.Size = UDim2.new(1, 0, 0, 28)
			sBtn.BackgroundColor3 = if isSkinSelected then PALETTE.RowBg:Lerp(activeCfg.AccentColor, 0.18) else PALETTE.RowBg
			sBtn.Text = "  " .. skin.DisplayName
			sBtn.TextColor3 = if isSkinSelected then PALETTE.TextMain else PALETTE.TextDim
			sBtn.Font = if isSkinSelected then Enum.Font.GothamBold else Enum.Font.GothamMedium
			sBtn.TextSize = 11
			sBtn.TextXAlignment = Enum.TextXAlignment.Left
			sBtn.AutoButtonColor = false
			sBtn.Selectable = false
			sBtn.Parent = charMenu
			addCorner(sBtn, 3)
			if isSkinSelected then
				addOutline(sBtn, activeCfg.AccentColor, 1.2, 0.15)
			end

			sBtn.MouseButton1Click:Connect(function()
				callbacks.SelectCharacter(activeCharId, skin.Id)
				charMenu.Visible = false
			end)
		end
	end

	-- Eventos dos botões do canto superior esquerdo
	fightersBtn.MouseEnter:Connect(function()
		tweenProp(fightersBtn, 0.1, { BackgroundColor3 = PALETTE.SlotHover })
		for _, p in silhouetteParts do
			p.BackgroundColor3 = PALETTE.TextMain
		end
	end)
	fightersBtn.MouseLeave:Connect(function()
		tweenProp(fightersBtn, 0.12, { BackgroundColor3 = PALETTE.SlotBg })
		for _, p in silhouetteParts do
			p.BackgroundColor3 = PALETTE.TextDim
		end
	end)
	fightersBtn.MouseButton1Click:Connect(function()
		optionsMenu.Visible = false
		rebuildCharacterMenu()
		charMenu.Visible = not charMenu.Visible
	end)

	optionsBtn.MouseEnter:Connect(function()
		tweenProp(optionsBtn, 0.1, { BackgroundColor3 = PALETTE.SlotHover })
		gearHole.BackgroundColor3 = PALETTE.SlotHover
		for _, p in gearInkParts do
			p.BackgroundColor3 = PALETTE.TextMain
		end
	end)
	optionsBtn.MouseLeave:Connect(function()
		tweenProp(optionsBtn, 0.12, { BackgroundColor3 = PALETTE.SlotBg })
		gearHole.BackgroundColor3 = PALETTE.SlotBg
		for _, p in gearInkParts do
			p.BackgroundColor3 = PALETTE.TextDim
		end
	end)
	optionsBtn.MouseButton1Click:Connect(function()
		tweenProp(gearIcon, 0.25, { Rotation = gearIcon.Rotation + 60 })
		charMenu.Visible = false
		optionsMenu.Visible = not optionsMenu.Visible
		if optionsMenu.Visible then
			syncOptions()
		end
	end)

	-- =========================================================================
	-- SINCRONIZAÇÃO & MÉTODOS PÚBLICOS
	-- =========================================================================
	syncOptions = function()
		local st = callbacks.GetStates()
		crosshair.Visible = st.ShiftLock

		setBtnState(sprintStateBtn, st.SprintToggleMode, "Alternar", "Segurar", PALETTE.ToggleBlue)
		setBtnState(shiftStateBtn, st.ShiftLock, "ON", "OFF", PALETTE.ToggleOn)
		setBtnState(dmgStateBtn, st.DamageNumbers, "ON", "OFF", PALETTE.ToggleOn)
		setBtnState(controlsStateBtn, showControlsText, "ON", "OFF", PALETTE.ToggleOn)
		setBtnState(cdStateBtn, st.NoCooldowns, "ON", "OFF", PALETTE.ToggleOn)
		setBtnState(hbStateBtn, st.ShowHitboxes, "ON", "OFF", PALETTE.AlertRed)
	end

	local function clearCooldowns()
		for i = 1, 4 do
			local refs = skillSlots[i]
			skillCooldownEnd[i] = 0
			if refs then
				refs.Token += 1
				refs.CooldownVeil.Visible = false
				refs.NameLabel.TextTransparency = 0
				refs.AccentLine.BackgroundTransparency = 0
			end
		end
	end

	local function startCooldown(slotIndex: number, duration: number)
		local refs = skillSlots[slotIndex]
		if not refs or duration <= 0 then
			return
		end
		refs.Token += 1
		local myToken = refs.Token
		skillCooldownEnd[slotIndex] = os.clock() + duration

		refs.CooldownVeil.Visible = true
		refs.CooldownFill.Size = UDim2.fromScale(1, 1)
		refs.NameLabel.TextTransparency = 0.45
		refs.AccentLine.BackgroundTransparency = 0.7

		task.spawn(function()
			while refs.Token == myToken do
				local left = skillCooldownEnd[slotIndex] - os.clock()
				if left <= 0 then
					break
				end
				local ratio = math.clamp(left / duration, 0, 1)
				refs.CooldownFill.Size = UDim2.fromScale(ratio, 1)
				refs.CooldownText.Text = string.format("%.1fs", left)
				task.wait(0.03)
			end
			if refs.Token == myToken then
				refs.CooldownVeil.Visible = false
				refs.NameLabel.TextTransparency = 0
				refs.AccentLine.BackgroundTransparency = 0
			end
		end)
	end

	local function refreshCharacter()
		local cfg = callbacks.GetConfig()
		local accent = cfg.AccentColor :: Color3

		fightersAccent.BackgroundColor3 = accent

		clearCooldowns()
		for i = 1, 4 do
			local refs = skillSlots[i]
			local skill = cfg.BaseSkills[i]
			if refs then
				refs.AccentLine.BackgroundColor3 = accent
				refs.KeyLabel.TextColor3 = accent
				refs.NameLabel.Text = if skill then skill.Name else "-"
			end
		end

		syncOptions()
		if hoveredSlot then
			updateTooltip(hoveredSlot)
		end
		if charMenu.Visible then
			rebuildCharacterMenu()
		end
	end

	local function pulseSkill(slotIndex: number)
		local refs = skillSlots[slotIndex]
		if not refs then
			return
		end
		refs.Scale.Scale = 0.95
		tweenProp(refs.Scale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end

	local function showBlackFlashPrompt(duration: number)
		bfBannerToken += 1
		local myToken = bfBannerToken
		bfBanner.Visible = true
		bfBanner.Text = "FULGOR NEGRO — APERTE [4] OU [M1]"
		bfBanner.TextColor3 = PALETTE.AlertRed
		bfScale.Scale = 0.9
		tweenProp(bfScale, 0.12, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

		task.delay(duration + 0.05, function()
			if bfBannerToken == myToken then
				bfBanner.Visible = false
			end
		end)
	end

	local function showBlackFlashArmed()
		bfBannerToken += 1
		local myToken = bfBannerToken
		bfBanner.Visible = true
		bfBanner.Text = "FULGOR NEGRO CRÍTICO!"
		bfBanner.TextColor3 = PALETTE.AlertGold
		bfScale.Scale = 1.12
		tweenProp(bfScale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

		task.delay(0.5, function()
			if bfBannerToken == myToken then
				bfBanner.Visible = false
			end
		end)
	end

	local function registerComboHit(damage: number, accentOverride: Color3?)
		comboToken += 1
		local myToken = comboToken
		comboCount += 1
		comboDamage += math.max(0, damage)

		local accent = accentOverride or callbacks.GetConfig().AccentColor
		comboFrame.Visible = true
		comboCountLabel.Text = if comboCount == 1 then "1 HIT" else ("%d HITS"):format(comboCount)
		comboCountLabel.TextColor3 = accent
		comboDmgLabel.Text = ("%d de dano"):format(math.round(comboDamage))

		comboScale.Scale = 1.15
		tweenProp(comboScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

		task.delay(2.6, function()
			if comboToken == myToken then
				comboCount = 0
				comboDamage = 0
				comboFrame.Visible = false
			end
		end)
	end

	refreshCharacter()

	return {
		ScreenGui = screenGui,
		RefreshCharacter = refreshCharacter,
		SyncOptions = syncOptions,
		StartCooldown = startCooldown,
		ClearCooldowns = clearCooldowns,
		PulseSkill = pulseSkill,
		ShowBlackFlashPrompt = showBlackFlashPrompt,
		ShowBlackFlashArmed = showBlackFlashArmed,
		RegisterComboHit = registerComboHit,
		ToggleCharacterMenu = function()
			optionsMenu.Visible = false
			rebuildCharacterMenu()
			charMenu.Visible = not charMenu.Visible
		end,
		ClosePopovers = function()
			charMenu.Visible = false
			optionsMenu.Visible = false
		end,
	}
end

return BattlegroundsHUD
