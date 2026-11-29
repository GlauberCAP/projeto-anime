--!strict

-- HUD estilo Anime Battlegrounds:
-- • Superior esquerdo: engrenagem de configurações + seletor de personagem [M]
-- • Inferior centro: barra de habilidades [1..4] + alertas de combate
-- • Inferior direito: card do personagem com barra de vida estilizada
-- • Inferior esquerdo: lembrete discreto de controles

local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
	UpdateHealth: (humanoid: Humanoid) -> (),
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
	TrackWell = Color3.fromRGB(10, 11, 15),
	InkBorder = Color3.fromRGB(7, 8, 12),
	MenuBorder = Color3.fromRGB(48, 52, 68),
	RowBg = Color3.fromRGB(26, 28, 37),
	TextMain = Color3.fromRGB(242, 244, 248),
	TextDim = Color3.fromRGB(170, 176, 192),
	HpGreenTop = Color3.fromRGB(78, 228, 132),
	HpGreenBot = Color3.fromRGB(32, 162, 82),
	HpYellowTop = Color3.fromRGB(252, 198, 64),
	HpYellowBot = Color3.fromRGB(204, 136, 24),
	HpRedTop = Color3.fromRGB(245, 72, 84),
	HpRedBot = Color3.fromRGB(178, 34, 48),
	HpTrail = Color3.fromRGB(255, 242, 210),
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

-- Ícone geométrico nítido de engrenagem (evita depender de emoji ou asset externo)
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

type SkillSlotRefs = {
	Button: TextButton,
	Scale: UIScale,
	AccentLine: Frame,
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
	local lastHealthValue: number? = nil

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
	-- CANTO SUPERIOR ESQUERDO (Engrenagem + Seleção de Personagem)
	-- Posição abaixo da TopBar do Roblox para nunca colidir com Menu/Chat
	-- =========================================================================
	local topLeftDock = Instance.new("Frame")
	topLeftDock.Name = "TopLeftActions"
	topLeftDock.AnchorPoint = Vector2.new(0, 0)
	topLeftDock.Position = UDim2.fromOffset(14, 62)
	topLeftDock.Size = UDim2.fromOffset(180, 34)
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
	fightersBtn.Size = UDim2.fromOffset(132, 34)
	fightersBtn.BackgroundColor3 = PALETTE.SlotBg
	fightersBtn.BackgroundTransparency = 0.1
	fightersBtn.Text = "Personagens [M]"
	fightersBtn.TextColor3 = PALETTE.TextMain
	fightersBtn.Font = Enum.Font.GothamBold
	fightersBtn.TextSize = 11
	fightersBtn.AutoButtonColor = false
	fightersBtn.Selectable = false
	fightersBtn.ClipsDescendants = true
	fightersBtn.LayoutOrder = 2
	fightersBtn.Parent = topLeftDock
	addCorner(fightersBtn, 4)
	addOutline(fightersBtn, PALETTE.InkBorder, 1.5, 0)

	local fightersAccent = Instance.new("Frame")
	fightersAccent.AnchorPoint = Vector2.new(0, 1)
	fightersAccent.Position = UDim2.fromScale(0, 1)
	fightersAccent.Size = UDim2.new(1, 0, 0, 2)
	fightersAccent.BackgroundColor3 = callbacks.GetConfig().AccentColor
	fightersAccent.BorderSizePixel = 0
	fightersAccent.Parent = fightersBtn

	-- =========================================================================
	-- HOTBAR DE HABILIDADES (Base Central)
	-- =========================================================================
	local skillBar = Instance.new("Frame")
	skillBar.Name = "SkillBar"
	skillBar.AnchorPoint = Vector2.new(0.5, 1)
	skillBar.Position = UDim2.new(0.5, 0, 1, -14)
	skillBar.Size = UDim2.fromOffset(380, 54)
	skillBar.BackgroundTransparency = 1
	skillBar.ZIndex = 5
	skillBar.Parent = screenGui

	local skillLayout = Instance.new("UIListLayout")
	skillLayout.FillDirection = Enum.FillDirection.Horizontal
	skillLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	skillLayout.Padding = UDim.new(0, 6)
	skillLayout.Parent = skillBar

	local skillSlots: { [number]: SkillSlotRefs } = {}
	local skillCooldownEnd: { [number]: number } = { 0, 0, 0, 0 }

	for i = 1, 4 do
		local btn = Instance.new("TextButton")
		btn.Name = "SkillSlot_" .. tostring(i)
		btn.Size = UDim2.fromOffset(90, 52)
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

		local accentLine = Instance.new("Frame")
		accentLine.AnchorPoint = Vector2.new(0, 1)
		accentLine.Position = UDim2.fromScale(0, 1)
		accentLine.Size = UDim2.new(1, 0, 0, 2)
		accentLine.BackgroundColor3 = PALETTE.TextMain
		accentLine.BorderSizePixel = 0
		accentLine.ZIndex = 3
		accentLine.Parent = btn

		local keyLabel = Instance.new("TextLabel")
		keyLabel.Position = UDim2.fromOffset(6, 3)
		keyLabel.Size = UDim2.fromOffset(14, 14)
		keyLabel.BackgroundTransparency = 1
		keyLabel.Text = tostring(i)
		keyLabel.TextColor3 = PALETTE.TextDim
		keyLabel.TextStrokeColor3 = PALETTE.InkBorder
		keyLabel.TextStrokeTransparency = 0.35
		keyLabel.Font = Enum.Font.GothamBlack
		keyLabel.TextSize = 10
		keyLabel.TextXAlignment = Enum.TextXAlignment.Left
		keyLabel.ZIndex = 2
		keyLabel.Parent = btn

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Position = UDim2.fromOffset(6, 15)
		nameLabel.Size = UDim2.new(1, -12, 1, -19)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Text = "-"
		nameLabel.TextColor3 = PALETTE.TextMain
		nameLabel.TextStrokeColor3 = PALETTE.InkBorder
		nameLabel.TextStrokeTransparency = 0.4
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextSize = 11
		nameLabel.TextScaled = true
		nameLabel.TextWrapped = true
		nameLabel.TextXAlignment = Enum.TextXAlignment.Center
		nameLabel.TextYAlignment = Enum.TextYAlignment.Center
		nameLabel.ZIndex = 2
		nameLabel.Parent = btn

		local textConstraint = Instance.new("UITextSizeConstraint")
		textConstraint.MinTextSize = 8
		textConstraint.MaxTextSize = 11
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
		cdFill.AnchorPoint = Vector2.new(0, 1)
		cdFill.Position = UDim2.fromScale(0, 1)
		cdFill.Size = UDim2.fromScale(1, 1)
		cdFill.BackgroundColor3 = Color3.fromRGB(8, 9, 13)
		cdFill.BackgroundTransparency = 0.25
		cdFill.BorderSizePixel = 0
		cdFill.ZIndex = 5
		cdFill.Parent = cdVeil

		local cdText = Instance.new("TextLabel")
		cdText.Size = UDim2.fromScale(1, 1)
		cdText.BackgroundTransparency = 1
		cdText.Text = ""
		cdText.TextColor3 = PALETTE.TextMain
		cdText.TextStrokeColor3 = PALETTE.InkBorder
		cdText.TextStrokeTransparency = 0.2
		cdText.Font = Enum.Font.GothamBlack
		cdText.TextSize = 14
		cdText.ZIndex = 6
		cdText.Parent = cdVeil

		btn.MouseEnter:Connect(function()
			tweenProp(btn, 0.1, { BackgroundColor3 = PALETTE.SlotHover })
		end)
		btn.MouseLeave:Connect(function()
			tweenProp(btn, 0.12, { BackgroundColor3 = PALETTE.SlotBg })
			local skill = callbacks.GetConfig().BaseSkills[i]
			if skill and skill.Holdable then
				callbacks.UseSkill(i, false)
			end
		end)
		btn.MouseButton1Down:Connect(function()
			tweenProp(scale, 0.07, { Scale = 0.95 })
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
			NameLabel = nameLabel,
			CooldownVeil = cdVeil,
			CooldownFill = cdFill,
			CooldownText = cdText,
			Token = 0,
		}
	end

	-- =========================================================================
	-- HUD DO PERSONAGEM & BARRA DE VIDA MELHORADA (Canto Inferior Direito)
	-- =========================================================================
	local characterHud = Instance.new("Frame")
	characterHud.Name = "CharacterHUD"
	characterHud.AnchorPoint = Vector2.new(1, 1)
	characterHud.Position = UDim2.new(1, -14, 1, -14)
	characterHud.Size = UDim2.fromOffset(286, 68)
	characterHud.BackgroundColor3 = PALETTE.PanelBg
	characterHud.BackgroundTransparency = 0.1
	characterHud.ClipsDescendants = true
	characterHud.ZIndex = 5
	characterHud.Parent = screenGui
	addCorner(characterHud, 4)
	addOutline(characterHud, PALETTE.InkBorder, 1.5, 0)

	-- Faixa lateral esquerda na cor do personagem
	local charSideStripe = Instance.new("Frame")
	charSideStripe.Size = UDim2.new(0, 4, 1, 0)
	charSideStripe.BackgroundColor3 = callbacks.GetConfig().AccentColor
	charSideStripe.BorderSizePixel = 0
	charSideStripe.ZIndex = 6
	charSideStripe.Parent = characterHud

	local hudInner = Instance.new("Frame")
	hudInner.Position = UDim2.fromOffset(12, 8)
	hudInner.Size = UDim2.new(1, -22, 1, -16)
	hudInner.BackgroundTransparency = 1
	hudInner.ZIndex = 6
	hudInner.Parent = characterHud

	local charNameLabel = Instance.new("TextLabel")
	charNameLabel.Size = UDim2.new(0.66, 0, 0, 18)
	charNameLabel.BackgroundTransparency = 1
	charNameLabel.Text = "Natsu Dragneel"
	charNameLabel.TextColor3 = PALETTE.TextMain
	charNameLabel.TextStrokeColor3 = PALETTE.InkBorder
	charNameLabel.TextStrokeTransparency = 0.25
	charNameLabel.Font = Enum.Font.GothamBlack
	charNameLabel.TextSize = 14
	charNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	charNameLabel.Parent = hudInner

	local skinSubLabel = Instance.new("TextLabel")
	skinSubLabel.Position = UDim2.fromOffset(0, 17)
	skinSubLabel.Size = UDim2.new(0.68, 0, 0, 13)
	skinSubLabel.BackgroundTransparency = 1
	skinSubLabel.Text = "Clássico (Cachecol)"
	skinSubLabel.TextColor3 = PALETTE.TextDim
	skinSubLabel.Font = Enum.Font.GothamMedium
	skinSubLabel.TextSize = 10
	skinSubLabel.TextXAlignment = Enum.TextXAlignment.Left
	skinSubLabel.Parent = hudInner

	local hpTagLabel = Instance.new("TextLabel")
	hpTagLabel.AnchorPoint = Vector2.new(1, 0)
	hpTagLabel.Position = UDim2.new(1, 0, 0, 1)
	hpTagLabel.Size = UDim2.fromOffset(80, 12)
	hpTagLabel.BackgroundTransparency = 1
	hpTagLabel.Text = "VIDA"
	hpTagLabel.TextColor3 = PALETTE.TextDim
	hpTagLabel.Font = Enum.Font.GothamBold
	hpTagLabel.TextSize = 9
	hpTagLabel.TextXAlignment = Enum.TextXAlignment.Right
	hpTagLabel.Parent = hudInner

	local hpValueLabel = Instance.new("TextLabel")
	hpValueLabel.AnchorPoint = Vector2.new(1, 0)
	hpValueLabel.Position = UDim2.new(1, 0, 0, 12)
	hpValueLabel.Size = UDim2.fromOffset(90, 17)
	hpValueLabel.BackgroundTransparency = 1
	hpValueLabel.Text = "100 / 100"
	hpValueLabel.TextColor3 = PALETTE.TextMain
	hpValueLabel.TextStrokeColor3 = PALETTE.InkBorder
	hpValueLabel.TextStrokeTransparency = 0.25
	hpValueLabel.Font = Enum.Font.GothamBlack
	hpValueLabel.TextSize = 13
	hpValueLabel.TextXAlignment = Enum.TextXAlignment.Right
	hpValueLabel.Parent = hudInner

	-- Barra de Vida aprimorada: trilho fundo, borda dupla, trilha de dano, gradiente limpo, brilho de borda superior e marcas de segmento
	local hpFrameOuter = Instance.new("Frame")
	hpFrameOuter.Name = "HealthBarOuter"
	hpFrameOuter.AnchorPoint = Vector2.new(0, 1)
	hpFrameOuter.Position = UDim2.fromScale(0, 1)
	hpFrameOuter.Size = UDim2.new(1, 0, 0, 17)
	hpFrameOuter.BackgroundColor3 = PALETTE.TrackWell
	hpFrameOuter.BorderSizePixel = 0
	hpFrameOuter.ClipsDescendants = true
	hpFrameOuter.Parent = hudInner
	addCorner(hpFrameOuter, 3)
	addOutline(hpFrameOuter, PALETTE.InkBorder, 1.5, 0)

	local hpTrail = Instance.new("Frame")
	hpTrail.Name = "DamageTrail"
	hpTrail.Size = UDim2.fromScale(1, 1)
	hpTrail.BackgroundColor3 = PALETTE.HpTrail
	hpTrail.BorderSizePixel = 0
	hpTrail.ZIndex = 1
	hpTrail.Parent = hpFrameOuter

	local hpFill = Instance.new("Frame")
	hpFill.Name = "Fill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = Color3.new(1, 1, 1)
	hpFill.BorderSizePixel = 0
	hpFill.ClipsDescendants = true
	hpFill.ZIndex = 2
	hpFill.Parent = hpFrameOuter

	local hpFillGradient = Instance.new("UIGradient")
	hpFillGradient.Rotation = 90
	hpFillGradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, PALETTE.HpGreenTop),
		ColorSequenceKeypoint.new(1, PALETTE.HpGreenBot),
	})
	hpFillGradient.Parent = hpFill

	local hpTopHighlight = Instance.new("Frame")
	hpTopHighlight.Name = "TopHighlight"
	hpTopHighlight.Size = UDim2.new(1, 0, 0, 2)
	hpTopHighlight.BackgroundColor3 = Color3.new(1, 1, 1)
	hpTopHighlight.BackgroundTransparency = 0.72
	hpTopHighlight.BorderSizePixel = 0
	hpTopHighlight.ZIndex = 3
	hpTopHighlight.Parent = hpFill

	local hpBottomShadow = Instance.new("Frame")
	hpBottomShadow.Name = "BottomShadow"
	hpBottomShadow.AnchorPoint = Vector2.new(0, 1)
	hpBottomShadow.Position = UDim2.fromScale(0, 1)
	hpBottomShadow.Size = UDim2.new(1, 0, 0, 2)
	hpBottomShadow.BackgroundColor3 = PALETTE.InkBorder
	hpBottomShadow.BackgroundTransparency = 0.7
	hpBottomShadow.BorderSizePixel = 0
	hpBottomShadow.ZIndex = 3
	hpBottomShadow.Parent = hpFill

	local hpHitFlash = Instance.new("Frame")
	hpHitFlash.Name = "HitFlash"
	hpHitFlash.Size = UDim2.fromScale(1, 1)
	hpHitFlash.BackgroundColor3 = Color3.new(1, 1, 1)
	hpHitFlash.BackgroundTransparency = 1
	hpHitFlash.BorderSizePixel = 0
	hpHitFlash.ZIndex = 4
	hpHitFlash.Parent = hpFrameOuter

	for _, pct in { 0.25, 0.5, 0.75 } do
		local divider = Instance.new("Frame")
		divider.AnchorPoint = Vector2.new(0.5, 0)
		divider.Position = UDim2.fromScale(pct, 0)
		divider.Size = UDim2.new(0, 1, 1, 0)
		divider.BackgroundColor3 = PALETTE.InkBorder
		divider.BackgroundTransparency = 0.52
		divider.BorderSizePixel = 0
		divider.ZIndex = 5
		divider.Parent = hpFrameOuter
	end

	-- =========================================================================
	-- AVISO DO FULGOR NEGRO (Acima da hotbar central)
	-- =========================================================================
	local bfBanner = Instance.new("TextLabel")
	bfBanner.Name = "BlackFlashBanner"
	bfBanner.AnchorPoint = Vector2.new(0.5, 1)
	bfBanner.Position = UDim2.new(0.5, 0, 1, -78)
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
	-- CONTADOR DE COMBO (Esquerda central)
	-- =========================================================================
	local comboFrame = Instance.new("Frame")
	comboFrame.Name = "ComboCounter"
	comboFrame.AnchorPoint = Vector2.new(0, 0.5)
	comboFrame.Position = UDim2.new(0, 24, 0.58, 0)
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
	-- CONTROLES FLUTUANTES DISCRETOS (Canto Inferior Esquerdo)
	-- =========================================================================
	local controlsHint = Instance.new("Frame")
	controlsHint.Name = "ControlsHint"
	controlsHint.AnchorPoint = Vector2.new(0, 1)
	controlsHint.Position = UDim2.new(0, 14, 1, -14)
	controlsHint.Size = UDim2.fromOffset(200, 46)
	controlsHint.BackgroundTransparency = 1
	controlsHint.ZIndex = 5
	controlsHint.Parent = screenGui

	local controlsLine1 = Instance.new("TextLabel")
	controlsLine1.Size = UDim2.new(1, 0, 0, 15)
	controlsLine1.BackgroundTransparency = 1
	controlsLine1.Text = "M1 Golpe   •   F Block   •   Q Dash"
	controlsLine1.TextColor3 = PALETTE.TextMain
	controlsLine1.TextTransparency = 0.18
	controlsLine1.TextStrokeColor3 = PALETTE.InkBorder
	controlsLine1.TextStrokeTransparency = 0.28
	controlsLine1.Font = Enum.Font.GothamBold
	controlsLine1.TextSize = 11
	controlsLine1.TextXAlignment = Enum.TextXAlignment.Left
	controlsLine1.Parent = controlsHint

	local controlsLine2 = Instance.new("TextLabel")
	controlsLine2.Position = UDim2.fromOffset(0, 16)
	controlsLine2.Size = UDim2.new(1, 0, 0, 15)
	controlsLine2.BackgroundTransparency = 1
	controlsLine2.Text = "Shift Correr   •   C Câmera"
	controlsLine2.TextColor3 = PALETTE.TextMain
	controlsLine2.TextTransparency = 0.25
	controlsLine2.TextStrokeColor3 = PALETTE.InkBorder
	controlsLine2.TextStrokeTransparency = 0.28
	controlsLine2.Font = Enum.Font.GothamMedium
	controlsLine2.TextSize = 11
	controlsLine2.TextXAlignment = Enum.TextXAlignment.Left
	controlsLine2.Parent = controlsHint

	local controlsLine3 = Instance.new("TextLabel")
	controlsLine3.Position = UDim2.fromOffset(0, 32)
	controlsLine3.Size = UDim2.new(1, 0, 0, 15)
	controlsLine3.BackgroundTransparency = 1
	controlsLine3.Text = "2x Espaço Pulo Duplo"
	controlsLine3.TextColor3 = PALETTE.TextMain
	controlsLine3.TextTransparency = 0.25
	controlsLine3.TextStrokeColor3 = PALETTE.InkBorder
	controlsLine3.TextStrokeTransparency = 0.28
	controlsLine3.Font = Enum.Font.GothamMedium
	controlsLine3.TextSize = 11
	controlsLine3.TextXAlignment = Enum.TextXAlignment.Left
	controlsLine3.Parent = controlsHint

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
	charMenu.Size = UDim2.fromOffset(296, 0)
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
		local tabWidth = math.floor((276 - (countChars - 1) * 6) / countChars)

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
			cTitle.TextXAlignment = Enum.TextXAlignment.Left
			cTitle.Parent = tabBtn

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
	end)
	fightersBtn.MouseLeave:Connect(function()
		tweenProp(fightersBtn, 0.12, { BackgroundColor3 = PALETTE.SlotBg })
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
				refs.CooldownFill.Size = UDim2.fromScale(1, ratio)
				refs.CooldownText.Text = string.format("%.1f", left)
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
		local activeSkinId = callbacks.GetSkinId()
		local skinCfg = cfg.Skins[activeSkinId] or cfg.Skins.Default

		charNameLabel.Text = cfg.DisplayName
		skinSubLabel.Text = if skinCfg then skinCfg.DisplayName else cfg.Anime
		charSideStripe.BackgroundColor3 = accent
		fightersAccent.BackgroundColor3 = accent
		lastHealthValue = nil

		clearCooldowns()
		for i = 1, 4 do
			local refs = skillSlots[i]
			local skill = cfg.BaseSkills[i]
			if refs then
				refs.AccentLine.BackgroundColor3 = accent
				refs.NameLabel.Text = if skill then skill.Name else "-"
			end
		end

		syncOptions()
		if charMenu.Visible then
			rebuildCharacterMenu()
		end
	end

	local function updateHealth(humanoid: Humanoid)
		local maxH = math.max(1, humanoid.MaxHealth)
		local currentH = math.clamp(humanoid.Health, 0, maxH)
		local ratio = math.clamp(currentH / maxH, 0, 1)

		local topCol: Color3
		local botCol: Color3
		if ratio > 0.5 then
			topCol = PALETTE.HpGreenTop
			botCol = PALETTE.HpGreenBot
		elseif ratio > 0.25 then
			topCol = PALETTE.HpYellowTop
			botCol = PALETTE.HpYellowBot
		else
			topCol = PALETTE.HpRedTop
			botCol = PALETTE.HpRedBot
		end

		hpFillGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, topCol),
			ColorSequenceKeypoint.new(1, botCol),
		})

		tweenProp(hpFill, 0.14, { Size = UDim2.fromScale(ratio, 1) })
		tweenProp(hpTrail, 0.48, { Size = UDim2.fromScale(ratio, 1) })
		hpValueLabel.Text = ("%d / %d"):format(math.ceil(currentH), math.round(maxH))

		if lastHealthValue ~= nil and currentH < lastHealthValue - 0.1 then
			hpHitFlash.BackgroundTransparency = 0.45
			tweenProp(hpHitFlash, 0.2, { BackgroundTransparency = 1 })
		end
		lastHealthValue = currentH
	end

	local function pulseSkill(slotIndex: number)
		local refs = skillSlots[slotIndex]
		if not refs then
			return
		end
		refs.Scale.Scale = 0.94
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
		UpdateHealth = updateHealth,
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
