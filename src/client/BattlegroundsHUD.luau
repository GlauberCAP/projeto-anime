--!strict

-- Interface moderna e limpa estilo Anime Battlegrounds (vidro escuro + acento dinâmico do personagem).
-- Mantém a tela superior livre, exibe apenas o essencial em combate e agrupa configurações em gaveta discreta.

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

local COLORS = {
	GlassBg = Color3.fromRGB(13, 15, 22),
	CardBg = Color3.fromRGB(20, 23, 33),
	CardElevated = Color3.fromRGB(28, 32, 46),
	KeycapBg = Color3.fromRGB(34, 38, 52),
	TextPrimary = Color3.fromRGB(244, 246, 252),
	TextMuted = Color3.fromRGB(162, 170, 192),
	HealthGreen = Color3.fromRGB(48, 214, 124),
	HealthAmber = Color3.fromRGB(245, 182, 48),
	HealthRed = Color3.fromRGB(235, 58, 72),
	HealthTrail = Color3.fromRGB(255, 238, 200),
	Border = Color3.fromRGB(255, 255, 255),
	SwitchOff = Color3.fromRGB(44, 48, 64),
	SwitchOn = Color3.fromRGB(48, 196, 118),
	AlertCrimson = Color3.fromRGB(255, 48, 78),
	AlertGold = Color3.fromRGB(255, 224, 92),
}

local function addCorner(parent: GuiObject, radiusPx: number): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radiusPx)
	corner.Parent = parent
	return corner
end

local function addStroke(parent: GuiObject, color: Color3, thickness: number, transparency: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

local function quickTween(inst: Instance, duration: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	TweenService:Create(
		inst,
		TweenInfo.new(duration, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out),
		props
	):Play()
end

local function makeKeycap(parent: GuiObject, keyText: string, widthPx: number, textColor: Color3?): Frame
	local pill = Instance.new("Frame")
	pill.Size = UDim2.fromOffset(widthPx, 18)
	pill.BackgroundColor3 = COLORS.KeycapBg
	pill.BackgroundTransparency = 0.08
	pill.BorderSizePixel = 0
	pill.Parent = parent
	addCorner(pill, 4)
	addStroke(pill, COLORS.Border, 1, 0.84)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = keyText
	label.TextColor3 = textColor or COLORS.TextPrimary
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 10
	label.Parent = pill

	return pill
end

type SkillSlotRefs = {
	Button: TextButton,
	Scale: UIScale,
	Stroke: UIStroke,
	TopBar: Frame,
	KeyBadge: Frame,
	KeyLabel: TextLabel,
	TagLabel: TextLabel,
	NameLabel: TextLabel,
	CooldownVeil: Frame,
	CooldownFill: Frame,
	CooldownEdge: Frame,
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

	local showControlsLegend = true
	local bfBannerToken = 0
	local comboCount = 0
	local comboDamage = 0
	local comboToken = 0
	local comboBarTween: Tween? = nil

	-- =========================================================================
	-- MIRA SHIFTLOCK (Centro)
	-- =========================================================================
	local crosshair = Instance.new("Frame")
	crosshair.Name = "ShiftLockCrosshair"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(22, 22)
	crosshair.BackgroundTransparency = 1
	crosshair.Visible = false
	crosshair.ZIndex = 10
	crosshair.Parent = screenGui

	local crossDot = Instance.new("Frame")
	crossDot.AnchorPoint = Vector2.new(0.5, 0.5)
	crossDot.Position = UDim2.fromScale(0.5, 0.5)
	crossDot.Size = UDim2.fromOffset(4, 4)
	crossDot.BackgroundColor3 = Color3.new(1, 1, 1)
	crossDot.BorderSizePixel = 0
	crossDot.Parent = crosshair
	addCorner(crossDot, 4)
	addStroke(crossDot, Color3.new(0, 0, 0), 1.2, 0.15)

	local crossTicks: { Frame } = {}
	local tickDefs = {
		{ Pos = UDim2.new(0.5, 0, 0, 2), Size = UDim2.fromOffset(2, 5) },
		{ Pos = UDim2.new(0.5, 0, 1, -2), Size = UDim2.fromOffset(2, 5) },
		{ Pos = UDim2.new(0, 2, 0.5, 0), Size = UDim2.fromOffset(5, 2) },
		{ Pos = UDim2.new(1, -2, 0.5, 0), Size = UDim2.fromOffset(5, 2) },
	}
	for _, def in tickDefs do
		local tick = Instance.new("Frame")
		tick.AnchorPoint = Vector2.new(0.5, 0.5)
		tick.Position = def.Pos
		tick.Size = def.Size
		tick.BackgroundColor3 = Color3.new(1, 1, 1)
		tick.BackgroundTransparency = 0.15
		tick.BorderSizePixel = 0
		tick.Parent = crosshair
		addCorner(tick, 1)
		table.insert(crossTicks, tick)
	end

	-- =========================================================================
	-- DOCK DE COMBATE INFERIOR CENTRAL (Personagem + HP + 4 Skills)
	-- =========================================================================
	local combatDock = Instance.new("Frame")
	combatDock.Name = "CombatDock"
	combatDock.AnchorPoint = Vector2.new(0.5, 1)
	combatDock.Position = UDim2.new(0.5, 0, 1, -16)
	combatDock.Size = UDim2.fromOffset(448, 108)
	combatDock.BackgroundTransparency = 1
	combatDock.ZIndex = 5
	combatDock.Parent = screenGui

	-- Cabeçalho limpo de Nome + HP (sem caixa pesada)
	local hpHeader = Instance.new("Frame")
	hpHeader.Name = "HealthHeader"
	hpHeader.Size = UDim2.new(1, 0, 0, 20)
	hpHeader.BackgroundTransparency = 1
	hpHeader.Parent = combatDock

	local charAccentBar = Instance.new("Frame")
	charAccentBar.AnchorPoint = Vector2.new(0, 0.5)
	charAccentBar.Position = UDim2.new(0, 2, 0.5, 0)
	charAccentBar.Size = UDim2.fromOffset(4, 13)
	charAccentBar.BackgroundColor3 = callbacks.GetConfig().AccentColor
	charAccentBar.BorderSizePixel = 0
	charAccentBar.Parent = hpHeader
	addCorner(charAccentBar, 2)

	local charTitleLabel = Instance.new("TextLabel")
	charTitleLabel.Position = UDim2.fromOffset(12, 0)
	charTitleLabel.Size = UDim2.new(0.68, -12, 1, 0)
	charTitleLabel.BackgroundTransparency = 1
	charTitleLabel.Text = "NATSU DRAGNEEL"
	charTitleLabel.TextColor3 = COLORS.TextPrimary
	charTitleLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
	charTitleLabel.TextStrokeTransparency = 0.55
	charTitleLabel.Font = Enum.Font.GothamBlack
	charTitleLabel.TextSize = 13
	charTitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	charTitleLabel.Parent = hpHeader

	local hpValueLabel = Instance.new("TextLabel")
	hpValueLabel.AnchorPoint = Vector2.new(1, 0)
	hpValueLabel.Position = UDim2.fromScale(1, 0)
	hpValueLabel.Size = UDim2.new(0.32, 0, 1, 0)
	hpValueLabel.BackgroundTransparency = 1
	hpValueLabel.Text = "100 / 100"
	hpValueLabel.TextColor3 = COLORS.TextPrimary
	hpValueLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
	hpValueLabel.TextStrokeTransparency = 0.55
	hpValueLabel.Font = Enum.Font.GothamBold
	hpValueLabel.TextSize = 13
	hpValueLabel.TextXAlignment = Enum.TextXAlignment.Right
	hpValueLabel.Parent = hpHeader

	-- Barra de Vida fina e elegante
	local hpTrack = Instance.new("Frame")
	hpTrack.Name = "HealthTrack"
	hpTrack.Position = UDim2.fromOffset(0, 23)
	hpTrack.Size = UDim2.new(1, 0, 0, 12)
	hpTrack.BackgroundColor3 = COLORS.GlassBg
	hpTrack.BackgroundTransparency = 0.1
	hpTrack.BorderSizePixel = 0
	hpTrack.ClipsDescendants = true
	hpTrack.Parent = combatDock
	addCorner(hpTrack, 6)
	local hpStroke = addStroke(hpTrack, COLORS.Border, 1, 0.84)

	local hpTrail = Instance.new("Frame")
	hpTrail.Name = "DamageTrail"
	hpTrail.Size = UDim2.fromScale(1, 1)
	hpTrail.BackgroundColor3 = COLORS.HealthTrail
	hpTrail.BackgroundTransparency = 0.15
	hpTrail.BorderSizePixel = 0
	hpTrail.ZIndex = 1
	hpTrail.Parent = hpTrack
	addCorner(hpTrail, 6)

	local hpFill = Instance.new("Frame")
	hpFill.Name = "Fill"
	hpFill.Size = UDim2.fromScale(1, 1)
	hpFill.BackgroundColor3 = COLORS.HealthGreen
	hpFill.BorderSizePixel = 0
	hpFill.ZIndex = 2
	hpFill.Parent = hpTrack
	addCorner(hpFill, 6)

	local hpSheen = Instance.new("UIGradient")
	hpSheen.Rotation = 90
	hpSheen.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(178, 192, 212)),
	})
	hpSheen.Parent = hpFill

	for _, pct in { 0.25, 0.5, 0.75 } do
		local notch = Instance.new("Frame")
		notch.AnchorPoint = Vector2.new(0.5, 0)
		notch.Position = UDim2.fromScale(pct, 0)
		notch.Size = UDim2.new(0, 1, 1, 0)
		notch.BackgroundColor3 = Color3.new(0, 0, 0)
		notch.BackgroundTransparency = 0.65
		notch.BorderSizePixel = 0
		notch.ZIndex = 3
		notch.Parent = hpTrack
	end

	-- Barra de 4 Habilidades
	local skillBar = Instance.new("Frame")
	skillBar.Name = "SkillBar"
	skillBar.Position = UDim2.fromOffset(0, 44)
	skillBar.Size = UDim2.new(1, 0, 0, 64)
	skillBar.BackgroundTransparency = 1
	skillBar.Parent = combatDock

	local skillLayout = Instance.new("UIListLayout")
	skillLayout.FillDirection = Enum.FillDirection.Horizontal
	skillLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	skillLayout.Padding = UDim.new(0, 8)
	skillLayout.Parent = skillBar

	local skillSlots: { [number]: SkillSlotRefs } = {}
	local skillCooldownEnd: { [number]: number } = { 0, 0, 0, 0 }

	for i = 1, 4 do
		local btn = Instance.new("TextButton")
		btn.Name = "SkillSlot_" .. tostring(i)
		btn.Size = UDim2.fromOffset(106, 62)
		btn.BackgroundColor3 = COLORS.GlassBg
		btn.BackgroundTransparency = 0.14
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.ClipsDescendants = true
		btn.LayoutOrder = i
		btn.Parent = skillBar
		addCorner(btn, 8)
		local slotStroke = addStroke(btn, COLORS.Border, 1, 0.85)

		local scale = Instance.new("UIScale")
		scale.Scale = 1
		scale.Parent = btn

		local topBar = Instance.new("Frame")
		topBar.Size = UDim2.new(1, 0, 0, 3)
		topBar.BackgroundColor3 = COLORS.TextPrimary
		topBar.BorderSizePixel = 0
		topBar.ZIndex = 2
		topBar.Parent = btn

		local keyBadge = Instance.new("Frame")
		keyBadge.Position = UDim2.fromOffset(7, 8)
		keyBadge.Size = UDim2.fromOffset(19, 17)
		keyBadge.BackgroundColor3 = COLORS.KeycapBg
		keyBadge.BackgroundTransparency = 0.05
		keyBadge.BorderSizePixel = 0
		keyBadge.ZIndex = 2
		keyBadge.Parent = btn
		addCorner(keyBadge, 4)

		local keyLabel = Instance.new("TextLabel")
		keyLabel.Size = UDim2.fromScale(1, 1)
		keyLabel.BackgroundTransparency = 1
		keyLabel.Text = tostring(i)
		keyLabel.TextColor3 = COLORS.TextPrimary
		keyLabel.Font = Enum.Font.GothamBlack
		keyLabel.TextSize = 10
		keyLabel.ZIndex = 3
		keyLabel.Parent = keyBadge

		local tagLabel = Instance.new("TextLabel")
		tagLabel.AnchorPoint = Vector2.new(1, 0)
		tagLabel.Position = UDim2.new(1, -7, 0, 9)
		tagLabel.Size = UDim2.fromOffset(66, 14)
		tagLabel.BackgroundTransparency = 1
		tagLabel.Text = ""
		tagLabel.Font = Enum.Font.GothamBlack
		tagLabel.TextSize = 9
		tagLabel.TextXAlignment = Enum.TextXAlignment.Right
		tagLabel.ZIndex = 2
		tagLabel.Parent = btn

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Position = UDim2.fromOffset(7, 27)
		nameLabel.Size = UDim2.new(1, -14, 1, -31)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Text = "-"
		nameLabel.TextColor3 = COLORS.TextPrimary
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextSize = 11
		nameLabel.TextScaled = true
		nameLabel.TextWrapped = true
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextYAlignment = Enum.TextYAlignment.Center
		nameLabel.ZIndex = 2
		nameLabel.Parent = btn

		local textConstraint = Instance.new("UITextSizeConstraint")
		textConstraint.MinTextSize = 8
		textConstraint.MaxTextSize = 11
		textConstraint.Parent = nameLabel

		-- Véu de recarga vertical suave
		local cdVeil = Instance.new("Frame")
		cdVeil.Name = "CooldownOverlay"
		cdVeil.Size = UDim2.fromScale(1, 1)
		cdVeil.BackgroundColor3 = Color3.fromRGB(6, 7, 12)
		cdVeil.BackgroundTransparency = 0.48
		cdVeil.Visible = false
		cdVeil.ZIndex = 4
		cdVeil.Parent = btn

		local cdFill = Instance.new("Frame")
		cdFill.AnchorPoint = Vector2.new(0, 1)
		cdFill.Position = UDim2.fromScale(0, 1)
		cdFill.Size = UDim2.fromScale(1, 1)
		cdFill.BackgroundColor3 = Color3.fromRGB(8, 10, 16)
		cdFill.BackgroundTransparency = 0.25
		cdFill.BorderSizePixel = 0
		cdFill.ZIndex = 5
		cdFill.Parent = cdVeil

		local cdEdge = Instance.new("Frame")
		cdEdge.Size = UDim2.new(1, 0, 0, 2)
		cdEdge.BackgroundColor3 = Color3.new(1, 1, 1)
		cdEdge.BackgroundTransparency = 0.2
		cdEdge.BorderSizePixel = 0
		cdEdge.ZIndex = 6
		cdEdge.Parent = cdFill

		local cdText = Instance.new("TextLabel")
		cdText.Size = UDim2.fromScale(1, 1)
		cdText.BackgroundTransparency = 1
		cdText.Text = ""
		cdText.TextColor3 = COLORS.TextPrimary
		cdText.TextStrokeColor3 = Color3.new(0, 0, 0)
		cdText.TextStrokeTransparency = 0.25
		cdText.Font = Enum.Font.GothamBlack
		cdText.TextSize = 15
		cdText.ZIndex = 7
		cdText.Parent = cdVeil

		btn.MouseEnter:Connect(function()
			local accent = callbacks.GetConfig().AccentColor
			quickTween(slotStroke, 0.14, { Color = accent, Transparency = 0.35 })
			quickTween(btn, 0.14, { BackgroundColor3 = COLORS.CardElevated })
		end)
		btn.MouseLeave:Connect(function()
			quickTween(slotStroke, 0.16, { Color = COLORS.Border, Transparency = 0.85 })
			quickTween(btn, 0.16, { BackgroundColor3 = COLORS.GlassBg })
			local skill = callbacks.GetConfig().BaseSkills[i]
			if skill and skill.Holdable then
				callbacks.UseSkill(i, false)
			end
		end)
		btn.MouseButton1Down:Connect(function()
			quickTween(scale, 0.08, { Scale = 0.95 })
			callbacks.UseSkill(i, true)
		end)
		btn.MouseButton1Up:Connect(function()
			quickTween(scale, 0.12, { Scale = 1 })
			local skill = callbacks.GetConfig().BaseSkills[i]
			if skill and skill.Holdable then
				callbacks.UseSkill(i, false)
			end
		end)

		skillSlots[i] = {
			Button = btn,
			Scale = scale,
			Stroke = slotStroke,
			TopBar = topBar,
			KeyBadge = keyBadge,
			KeyLabel = keyLabel,
			TagLabel = tagLabel,
			NameLabel = nameLabel,
			CooldownVeil = cdVeil,
			CooldownFill = cdFill,
			CooldownEdge = cdEdge,
			CooldownText = cdText,
			Token = 0,
		}
	end

	-- =========================================================================
	-- BANNER DO FULGOR NEGRO (Flutuante acima da barra de vida)
	-- =========================================================================
	local bfBanner = Instance.new("Frame")
	bfBanner.Name = "BlackFlashBanner"
	bfBanner.AnchorPoint = Vector2.new(0.5, 1)
	bfBanner.Position = UDim2.new(0.5, 0, 1, -134)
	bfBanner.Size = UDim2.fromOffset(360, 34)
	bfBanner.BackgroundColor3 = Color3.fromRGB(16, 10, 18)
	bfBanner.BackgroundTransparency = 0.12
	bfBanner.Visible = false
	bfBanner.ZIndex = 12
	bfBanner.Parent = screenGui
	addCorner(bfBanner, 8)
	local bfStroke = addStroke(bfBanner, COLORS.AlertCrimson, 1.5, 0.1)

	local bfScale = Instance.new("UIScale")
	bfScale.Scale = 1
	bfScale.Parent = bfBanner

	local bfLabel = Instance.new("TextLabel")
	bfLabel.Size = UDim2.fromScale(1, 1)
	bfLabel.BackgroundTransparency = 1
	bfLabel.Text = "⚡ FULGOR NEGRO — APERTE [4] OU [M1]"
	bfLabel.TextColor3 = COLORS.AlertCrimson
	bfLabel.Font = Enum.Font.GothamBlack
	bfLabel.TextSize = 13
	bfLabel.ZIndex = 13
	bfLabel.Parent = bfBanner

	-- =========================================================================
	-- CONTADOR DE COMBO DINÂMICO (Esquerda central — só aparece em combate)
	-- =========================================================================
	local comboFrame = Instance.new("Frame")
	comboFrame.Name = "ComboCounter"
	comboFrame.AnchorPoint = Vector2.new(0, 0.5)
	comboFrame.Position = UDim2.new(0, 22, 0.56, 0)
	comboFrame.Size = UDim2.fromOffset(170, 56)
	comboFrame.BackgroundTransparency = 1
	comboFrame.Visible = false
	comboFrame.ZIndex = 6
	comboFrame.Parent = screenGui

	local comboScale = Instance.new("UIScale")
	comboScale.Scale = 1
	comboScale.Parent = comboFrame

	local comboCountLabel = Instance.new("TextLabel")
	comboCountLabel.Size = UDim2.new(1, 0, 0, 32)
	comboCountLabel.BackgroundTransparency = 1
	comboCountLabel.Text = "2 HITS"
	comboCountLabel.TextColor3 = COLORS.TextPrimary
	comboCountLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
	comboCountLabel.TextStrokeTransparency = 0.35
	comboCountLabel.Font = Enum.Font.GothamBlack
	comboCountLabel.TextSize = 26
	comboCountLabel.TextXAlignment = Enum.TextXAlignment.Left
	comboCountLabel.Parent = comboFrame

	local comboDmgLabel = Instance.new("TextLabel")
	comboDmgLabel.Position = UDim2.fromOffset(0, 31)
	comboDmgLabel.Size = UDim2.new(1, 0, 0, 16)
	comboDmgLabel.BackgroundTransparency = 1
	comboDmgLabel.Text = "20 DANO"
	comboDmgLabel.TextColor3 = COLORS.TextMuted
	comboDmgLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
	comboDmgLabel.TextStrokeTransparency = 0.45
	comboDmgLabel.Font = Enum.Font.GothamBold
	comboDmgLabel.TextSize = 11
	comboDmgLabel.TextXAlignment = Enum.TextXAlignment.Left
	comboDmgLabel.Parent = comboFrame

	local comboBarTrack = Instance.new("Frame")
	comboBarTrack.Position = UDim2.fromOffset(0, 50)
	comboBarTrack.Size = UDim2.fromOffset(118, 3)
	comboBarTrack.BackgroundColor3 = COLORS.GlassBg
	comboBarTrack.BackgroundTransparency = 0.35
	comboBarTrack.BorderSizePixel = 0
	comboBarTrack.Parent = comboFrame
	addCorner(comboBarTrack, 2)

	local comboBarFill = Instance.new("Frame")
	comboBarFill.Size = UDim2.fromScale(1, 1)
	comboBarFill.BackgroundColor3 = callbacks.GetConfig().AccentColor
	comboBarFill.BorderSizePixel = 0
	comboBarFill.Parent = comboBarTrack
	addCorner(comboBarFill, 2)

	-- =========================================================================
	-- GUIA DISCRETO DE TECLAS (Canto Inferior Esquerdo)
	-- =========================================================================
	local controlsHint = Instance.new("Frame")
	controlsHint.Name = "ControlsHint"
	controlsHint.AnchorPoint = Vector2.new(0, 1)
	controlsHint.Position = UDim2.new(0, 14, 1, -16)
	controlsHint.Size = UDim2.fromOffset(208, 0)
	controlsHint.AutomaticSize = Enum.AutomaticSize.Y
	controlsHint.BackgroundColor3 = COLORS.GlassBg
	controlsHint.BackgroundTransparency = 0.38
	controlsHint.BorderSizePixel = 0
	controlsHint.ZIndex = 5
	controlsHint.Parent = screenGui
	addCorner(controlsHint, 8)
	addStroke(controlsHint, COLORS.Border, 1, 0.9)

	local hintPad = Instance.new("UIPadding")
	hintPad.PaddingTop = UDim.new(0, 8)
	hintPad.PaddingBottom = UDim.new(0, 8)
	hintPad.PaddingLeft = UDim.new(0, 10)
	hintPad.PaddingRight = UDim.new(0, 10)
	hintPad.Parent = controlsHint

	local hintLayout = Instance.new("UIListLayout")
	hintLayout.FillDirection = Enum.FillDirection.Vertical
	hintLayout.Padding = UDim.new(0, 5)
	hintLayout.Parent = controlsHint

	local hintPairs = {
		{ { "M1", 24, "Golpe" }, { "F", 20, "Block" } },
		{ { "Q", 20, "Dash" }, { "Shift", 32, "Correr" } },
		{ { "C", 20, "Câmera" }, { "2x Espaço", 52, "Pulo" } },
	}
	for _, pair in hintPairs do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 18)
		row.BackgroundTransparency = 1
		row.Parent = controlsHint

		for idx, item in pair do
			local cell = Instance.new("Frame")
			cell.Position = UDim2.fromScale(if idx == 1 then 0 else 0.5, 0)
			cell.Size = UDim2.new(0.5, 0, 1, 0)
			cell.BackgroundTransparency = 1
			cell.Parent = row

			local keyW = item[2] :: number
			makeKeycap(cell, item[1] :: string, keyW, COLORS.TextPrimary)

			local lbl = Instance.new("TextLabel")
			lbl.Position = UDim2.fromOffset(keyW + 6, 0)
			lbl.Size = UDim2.new(1, -(keyW + 6), 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.Text = item[3] :: string
			lbl.TextColor3 = COLORS.TextMuted
			lbl.Font = Enum.Font.GothamMedium
			lbl.TextSize = 11
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Parent = cell
		end
	end

	-- =========================================================================
	-- DOCK DE AÇÕES INFERIOR DIREITO (Apenas 2 botões elegantes)
	-- =========================================================================
	local actionDock = Instance.new("Frame")
	actionDock.Name = "ActionDock"
	actionDock.AnchorPoint = Vector2.new(1, 1)
	actionDock.Position = UDim2.new(1, -14, 1, -16)
	actionDock.Size = UDim2.fromOffset(230, 36)
	actionDock.BackgroundTransparency = 1
	actionDock.ZIndex = 10
	actionDock.Parent = screenGui

	local actionLayout = Instance.new("UIListLayout")
	actionLayout.FillDirection = Enum.FillDirection.Horizontal
	actionLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	actionLayout.Padding = UDim.new(0, 6)
	actionLayout.Parent = actionDock

	local fightersBtn = Instance.new("TextButton")
	fightersBtn.Name = "FightersButton"
	fightersBtn.Size = UDim2.fromOffset(130, 36)
	fightersBtn.BackgroundColor3 = COLORS.GlassBg
	fightersBtn.BackgroundTransparency = 0.14
	fightersBtn.Text = ""
	fightersBtn.AutoButtonColor = false
	fightersBtn.LayoutOrder = 1
	fightersBtn.Parent = actionDock
	addCorner(fightersBtn, 8)
	local fightersStroke = addStroke(fightersBtn, COLORS.Border, 1, 0.84)

	local fighterDot = Instance.new("Frame")
	fighterDot.AnchorPoint = Vector2.new(0, 0.5)
	fighterDot.Position = UDim2.new(0, 12, 0.5, 0)
	fighterDot.Size = UDim2.fromOffset(8, 8)
	fighterDot.BackgroundColor3 = callbacks.GetConfig().AccentColor
	fighterDot.BorderSizePixel = 0
	fighterDot.Parent = fightersBtn
	addCorner(fighterDot, 8)

	local fightersLabel = Instance.new("TextLabel")
	fightersLabel.Position = UDim2.fromOffset(27, 0)
	fightersLabel.Size = UDim2.new(1, -58, 1, 0)
	fightersLabel.BackgroundTransparency = 1
	fightersLabel.Text = "Lutadores"
	fightersLabel.TextColor3 = COLORS.TextPrimary
	fightersLabel.Font = Enum.Font.GothamBold
	fightersLabel.TextSize = 12
	fightersLabel.TextXAlignment = Enum.TextXAlignment.Left
	fightersLabel.Parent = fightersBtn

	local mKey = makeKeycap(fightersBtn, "M", 20, COLORS.TextMuted)
	mKey.AnchorPoint = Vector2.new(1, 0.5)
	mKey.Position = UDim2.new(1, -9, 0.5, 0)

	local optionsBtn = Instance.new("TextButton")
	optionsBtn.Name = "OptionsButton"
	optionsBtn.Size = UDim2.fromOffset(94, 36)
	optionsBtn.BackgroundColor3 = COLORS.GlassBg
	optionsBtn.BackgroundTransparency = 0.14
	optionsBtn.Text = "⚙  Opções"
	optionsBtn.TextColor3 = COLORS.TextPrimary
	optionsBtn.Font = Enum.Font.GothamBold
	optionsBtn.TextSize = 12
	optionsBtn.AutoButtonColor = false
	optionsBtn.LayoutOrder = 2
	optionsBtn.Parent = actionDock
	addCorner(optionsBtn, 8)
	local optionsStroke = addStroke(optionsBtn, COLORS.Border, 1, 0.84)

	local sandboxDot = Instance.new("Frame")
	sandboxDot.AnchorPoint = Vector2.new(1, 0)
	sandboxDot.Position = UDim2.new(1, -6, 0, 6)
	sandboxDot.Size = UDim2.fromOffset(6, 6)
	sandboxDot.BackgroundColor3 = COLORS.SwitchOn
	sandboxDot.Visible = false
	sandboxDot.BorderSizePixel = 0
	sandboxDot.Parent = optionsBtn
	addCorner(sandboxDot, 6)

	-- =========================================================================
	-- GAVETA DE OPÇÕES & TREINO (Oculta até clicar em Opções)
	-- =========================================================================
	local optionsMenu = Instance.new("Frame")
	optionsMenu.Name = "OptionsPopover"
	optionsMenu.AnchorPoint = Vector2.new(1, 1)
	optionsMenu.Position = UDim2.new(1, -16, 1, -60)
	optionsMenu.Size = UDim2.fromOffset(252, 0)
	optionsMenu.AutomaticSize = Enum.AutomaticSize.Y
	optionsMenu.BackgroundColor3 = COLORS.GlassBg
	optionsMenu.BackgroundTransparency = 0.08
	optionsMenu.Visible = false
	optionsMenu.ZIndex = 20
	optionsMenu.Parent = screenGui
	addCorner(optionsMenu, 10)
	local optionsMenuStroke = addStroke(optionsMenu, COLORS.Border, 1, 0.82)

	local optPad = Instance.new("UIPadding")
	optPad.PaddingTop = UDim.new(0, 12)
	optPad.PaddingBottom = UDim.new(0, 12)
	optPad.PaddingLeft = UDim.new(0, 14)
	optPad.PaddingRight = UDim.new(0, 14)
	optPad.Parent = optionsMenu

	local optLayout = Instance.new("UIListLayout")
	optLayout.FillDirection = Enum.FillDirection.Vertical
	optLayout.Padding = UDim.new(0, 6)
	optLayout.Parent = optionsMenu

	local optTitle = Instance.new("TextLabel")
	optTitle.Size = UDim2.new(1, 0, 0, 18)
	optTitle.BackgroundTransparency = 1
	optTitle.Text = "OPÇÕES & TREINO"
	optTitle.TextColor3 = COLORS.TextMuted
	optTitle.Font = Enum.Font.GothamBlack
	optTitle.TextSize = 10
	optTitle.TextXAlignment = Enum.TextXAlignment.Left
	optTitle.LayoutOrder = 1
	optTitle.Parent = optionsMenu

	local function createToggleRow(order: number, labelText: string, onClick: () -> ()): (TextButton, Frame, Frame, TextLabel?)
		local row = Instance.new("TextButton")
		row.Size = UDim2.new(1, 0, 0, 30)
		row.BackgroundColor3 = COLORS.CardBg
		row.BackgroundTransparency = 0.45
		row.Text = ""
		row.AutoButtonColor = false
		row.LayoutOrder = order
		row.Parent = optionsMenu
		addCorner(row, 6)

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(10, 0)
		lbl.Size = UDim2.new(1, -64, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = labelText
		lbl.TextColor3 = COLORS.TextPrimary
		lbl.Font = Enum.Font.GothamMedium
		lbl.TextSize = 12
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Parent = row

		local track = Instance.new("Frame")
		track.AnchorPoint = Vector2.new(1, 0.5)
		track.Position = UDim2.new(1, -8, 0.5, 0)
		track.Size = UDim2.fromOffset(36, 18)
		track.BackgroundColor3 = COLORS.SwitchOff
		track.BorderSizePixel = 0
		track.Parent = row
		addCorner(track, 9)

		local knob = Instance.new("Frame")
		knob.AnchorPoint = Vector2.new(0, 0.5)
		knob.Position = UDim2.new(0, 2, 0.5, 0)
		knob.Size = UDim2.fromOffset(14, 14)
		knob.BackgroundColor3 = Color3.new(1, 1, 1)
		knob.BorderSizePixel = 0
		knob.Parent = track
		addCorner(knob, 7)

		row.MouseEnter:Connect(function()
			quickTween(row, 0.12, { BackgroundTransparency = 0.15 })
		end)
		row.MouseLeave:Connect(function()
			quickTween(row, 0.12, { BackgroundTransparency = 0.45 })
		end)
		row.MouseButton1Click:Connect(onClick)

		return row, track, knob, lbl
	end

	-- Linha especial de modo texto (Alternar / Segurar) para Correr
	local sprintRow = Instance.new("TextButton")
	sprintRow.Size = UDim2.new(1, 0, 0, 30)
	sprintRow.BackgroundColor3 = COLORS.CardBg
	sprintRow.BackgroundTransparency = 0.45
	sprintRow.Text = ""
	sprintRow.AutoButtonColor = false
	sprintRow.LayoutOrder = 2
	sprintRow.Parent = optionsMenu
	addCorner(sprintRow, 6)

	local sprintLbl = Instance.new("TextLabel")
	sprintLbl.Position = UDim2.fromOffset(10, 0)
	sprintLbl.Size = UDim2.new(1, -82, 1, 0)
	sprintLbl.BackgroundTransparency = 1
	sprintLbl.Text = "Correr [Shift]"
	sprintLbl.TextColor3 = COLORS.TextPrimary
	sprintLbl.Font = Enum.Font.GothamMedium
	sprintLbl.TextSize = 12
	sprintLbl.TextXAlignment = Enum.TextXAlignment.Left
	sprintLbl.Parent = sprintRow

	local sprintPill = Instance.new("TextLabel")
	sprintPill.AnchorPoint = Vector2.new(1, 0.5)
	sprintPill.Position = UDim2.new(1, -8, 0.5, 0)
	sprintPill.Size = UDim2.fromOffset(64, 20)
	sprintPill.BackgroundColor3 = Color3.fromRGB(48, 120, 210)
	sprintPill.Text = "Alternar"
	sprintPill.TextColor3 = Color3.new(1, 1, 1)
	sprintPill.Font = Enum.Font.GothamBold
	sprintPill.TextSize = 10
	sprintPill.Parent = sprintRow
	addCorner(sprintPill, 5)

	sprintRow.MouseEnter:Connect(function()
		quickTween(sprintRow, 0.12, { BackgroundTransparency = 0.15 })
	end)
	sprintRow.MouseLeave:Connect(function()
		quickTween(sprintRow, 0.12, { BackgroundTransparency = 0.45 })
	end)

	local syncOptions: () -> ()
	sprintRow.MouseButton1Click:Connect(function()
		callbacks.ToggleSprintMode()
		syncOptions()
	end)

	local _, shiftTrack, shiftKnob = createToggleRow(3, "ShiftLock [C]", function()
		callbacks.ToggleShiftLock()
		syncOptions()
	end)
	local _, dmgTrack, dmgKnob = createToggleRow(4, "Números de Dano", function()
		callbacks.ToggleDamageNumbers()
		syncOptions()
	end)
	local _, legendTrack, legendKnob = createToggleRow(5, "Guia de Teclas", function()
		showControlsLegend = not showControlsLegend
		controlsHint.Visible = showControlsLegend
		syncOptions()
	end)

	local divider = Instance.new("Frame")
	divider.Size = UDim2.new(1, 0, 0, 1)
	divider.BackgroundColor3 = COLORS.Border
	divider.BackgroundTransparency = 0.9
	divider.BorderSizePixel = 0
	divider.LayoutOrder = 6
	divider.Parent = optionsMenu

	local _, cdTrack, cdKnob = createToggleRow(7, "Sem Cooldown", function()
		callbacks.ToggleNoCooldown()
		syncOptions()
	end)
	local _, hbTrack, hbKnob = createToggleRow(8, "Ver Hitboxes", function()
		callbacks.ToggleHitboxes()
		syncOptions()
	end)

	local function applySwitchVisual(track: Frame, knob: Frame, enabled: boolean, onColor: Color3?)
		quickTween(track, 0.15, {
			BackgroundColor3 = if enabled then (onColor or COLORS.SwitchOn) else COLORS.SwitchOff,
		})
		quickTween(knob, 0.15, {
			Position = if enabled then UDim2.new(1, -16, 0.5, 0) else UDim2.new(0, 2, 0.5, 0),
		})
	end

	-- =========================================================================
	-- MENU DE PERSONAGENS & SKINS (Elevado acima do canto direito)
	-- =========================================================================
	local charMenu = Instance.new("Frame")
	charMenu.Name = "CharacterSelectMenu"
	charMenu.AnchorPoint = Vector2.new(1, 1)
	charMenu.Position = UDim2.new(1, -16, 1, -60)
	charMenu.Size = UDim2.fromOffset(332, 0)
	charMenu.AutomaticSize = Enum.AutomaticSize.Y
	charMenu.BackgroundColor3 = COLORS.GlassBg
	charMenu.BackgroundTransparency = 0.06
	charMenu.Visible = false
	charMenu.ZIndex = 22
	charMenu.Parent = screenGui
	addCorner(charMenu, 12)
	local charMenuStroke = addStroke(charMenu, COLORS.Border, 1.2, 0.78)

	local function rebuildCharacterMenu()
		for _, child in charMenu:GetChildren() do
			if not child:IsA("UICorner") and not child:IsA("UIStroke") then
				child:Destroy()
			end
		end

		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 14)
		pad.PaddingBottom = UDim.new(0, 14)
		pad.PaddingLeft = UDim.new(0, 14)
		pad.PaddingRight = UDim.new(0, 14)
		pad.Parent = charMenu

		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Vertical
		layout.Padding = UDim.new(0, 8)
		layout.Parent = charMenu

		local headerRow = Instance.new("Frame")
		headerRow.Size = UDim2.new(1, 0, 0, 22)
		headerRow.BackgroundTransparency = 1
		headerRow.Parent = charMenu

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -30, 1, 0)
		title.BackgroundTransparency = 1
		title.Text = "SELECIONAR LUTADOR"
		title.TextColor3 = COLORS.TextPrimary
		title.Font = Enum.Font.GothamBlack
		title.TextSize = 13
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Parent = headerRow

		local closeBtn = Instance.new("TextButton")
		closeBtn.AnchorPoint = Vector2.new(1, 0.5)
		closeBtn.Position = UDim2.new(1, 0, 0.5, 0)
		closeBtn.Size = UDim2.fromOffset(22, 22)
		closeBtn.BackgroundColor3 = COLORS.CardElevated
		closeBtn.Text = "✕"
		closeBtn.TextColor3 = COLORS.TextMuted
		closeBtn.Font = Enum.Font.GothamBold
		closeBtn.TextSize = 11
		closeBtn.Parent = headerRow
		addCorner(closeBtn, 6)
		closeBtn.MouseButton1Click:Connect(function()
			charMenu.Visible = false
		end)

		local activeCharId = callbacks.GetCharacterId()
		local activeSkinId = callbacks.GetSkinId()
		local activeCfg = callbacks.GetConfig()
		charMenuStroke.Color = activeCfg.AccentColor

		for _, charId in CharacterRegistry.Order do
			local cfg = CharacterRegistry.Get(charId)
			local isSelected = (charId == activeCharId)

			local card = Instance.new("TextButton")
			card.Size = UDim2.new(1, 0, 0, 48)
			card.BackgroundColor3 = if isSelected then COLORS.CardElevated else COLORS.CardBg
			card.BackgroundTransparency = 0.08
			card.Text = ""
			card.AutoButtonColor = false
			card.ClipsDescendants = true
			card.Parent = charMenu
			addCorner(card, 8)
			local cardStroke = addStroke(
				card,
				if isSelected then cfg.AccentColor else COLORS.Border,
				if isSelected then 1.4 else 1,
				if isSelected then 0.2 else 0.86
			)

			local stripe = Instance.new("Frame")
			stripe.Size = UDim2.new(0, 4, 1, 0)
			stripe.BackgroundColor3 = cfg.AccentColor
			stripe.BorderSizePixel = 0
			stripe.Parent = card

			local cTitle = Instance.new("TextLabel")
			cTitle.Position = UDim2.fromOffset(14, 6)
			cTitle.Size = UDim2.new(1, -84, 0, 18)
			cTitle.BackgroundTransparency = 1
			cTitle.Text = cfg.DisplayName
			cTitle.TextColor3 = COLORS.TextPrimary
			cTitle.Font = Enum.Font.GothamBlack
			cTitle.TextSize = 13
			cTitle.TextXAlignment = Enum.TextXAlignment.Left
			cTitle.Parent = card

			local cSub = Instance.new("TextLabel")
			cSub.Position = UDim2.fromOffset(14, 24)
			cSub.Size = UDim2.new(1, -84, 0, 16)
			cSub.BackgroundTransparency = 1
			cSub.Text = cfg.Anime
			cSub.TextColor3 = COLORS.TextMuted
			cSub.Font = Enum.Font.GothamMedium
			cSub.TextSize = 10
			cSub.TextXAlignment = Enum.TextXAlignment.Left
			cSub.Parent = card

			local badge = Instance.new("TextLabel")
			badge.AnchorPoint = Vector2.new(1, 0.5)
			badge.Position = UDim2.new(1, -10, 0.5, 0)
			badge.Size = UDim2.fromOffset(58, 20)
			badge.BackgroundColor3 = if isSelected then cfg.AccentColor else COLORS.KeycapBg
			badge.BackgroundTransparency = if isSelected then 0.12 else 0.2
			badge.Text = if isSelected then "ATIVO" else "ESCOLHER"
			badge.TextColor3 = if isSelected then Color3.new(1, 1, 1) else COLORS.TextMuted
			badge.Font = Enum.Font.GothamBold
			badge.TextSize = 9
			badge.Parent = card
			addCorner(badge, 5)

			card.MouseEnter:Connect(function()
				quickTween(cardStroke, 0.12, { Color = cfg.AccentColor, Transparency = 0.2 })
			end)
			card.MouseLeave:Connect(function()
				if not isSelected then
					quickTween(cardStroke, 0.14, { Color = COLORS.Border, Transparency = 0.86 })
				end
			end)
			card.MouseButton1Click:Connect(function()
				callbacks.SelectCharacter(charId, "Default")
				charMenu.Visible = false
			end)
		end

		local skinHeader = Instance.new("TextLabel")
		skinHeader.Size = UDim2.new(1, 0, 0, 18)
		skinHeader.BackgroundTransparency = 1
		skinHeader.Text = ("SKINS — %s"):format(string.upper(activeCfg.DisplayName))
		skinHeader.TextColor3 = COLORS.TextMuted
		skinHeader.Font = Enum.Font.GothamBlack
		skinHeader.TextSize = 10
		skinHeader.TextXAlignment = Enum.TextXAlignment.Left
		skinHeader.Parent = charMenu

		for _, skin in CharacterRegistry.GetSkinList(activeCharId) do
			local isSkinSelected = (skin.Id == activeSkinId)
			local sBtn = Instance.new("TextButton")
			sBtn.Size = UDim2.new(1, 0, 0, 32)
			sBtn.BackgroundColor3 = if isSkinSelected then COLORS.CardElevated else COLORS.CardBg
			sBtn.BackgroundTransparency = 0.12
			sBtn.Text = ""
			sBtn.AutoButtonColor = false
			sBtn.Parent = charMenu
			addCorner(sBtn, 7)
			local sStroke = addStroke(
				sBtn,
				if isSkinSelected then activeCfg.AccentColor else COLORS.Border,
				1,
				if isSkinSelected then 0.25 else 0.88
			)

			local swatch = Instance.new("Frame")
			swatch.AnchorPoint = Vector2.new(0, 0.5)
			swatch.Position = UDim2.new(0, 10, 0.5, 0)
			swatch.Size = UDim2.fromOffset(12, 12)
			swatch.BackgroundColor3 = if isSkinSelected then activeCfg.AccentColor else skin.Colors.Arms
			swatch.BorderSizePixel = 0
			swatch.Parent = sBtn
			addCorner(swatch, 6)
			addStroke(swatch, COLORS.Border, 1, 0.65)

			local sLbl = Instance.new("TextLabel")
			sLbl.Position = UDim2.fromOffset(30, 0)
			sLbl.Size = UDim2.new(1, -56, 1, 0)
			sLbl.BackgroundTransparency = 1
			sLbl.Text = skin.DisplayName
			sLbl.TextColor3 = if isSkinSelected then COLORS.TextPrimary else COLORS.TextMuted
			sLbl.Font = if isSkinSelected then Enum.Font.GothamBold else Enum.Font.GothamMedium
			sLbl.TextSize = 11
			sLbl.TextXAlignment = Enum.TextXAlignment.Left
			sLbl.Parent = sBtn

			if isSkinSelected then
				local check = Instance.new("TextLabel")
				check.AnchorPoint = Vector2.new(1, 0.5)
				check.Position = UDim2.new(1, -10, 0.5, 0)
				check.Size = UDim2.fromOffset(18, 18)
				check.BackgroundTransparency = 1
				check.Text = "✓"
				check.TextColor3 = activeCfg.AccentColor
				check.Font = Enum.Font.GothamBlack
				check.TextSize = 12
				check.Parent = sBtn
			end

			sBtn.MouseEnter:Connect(function()
				quickTween(sStroke, 0.12, { Color = activeCfg.AccentColor, Transparency = 0.3 })
			end)
			sBtn.MouseLeave:Connect(function()
				if not isSkinSelected then
					quickTween(sStroke, 0.14, { Color = COLORS.Border, Transparency = 0.88 })
				end
			end)
			sBtn.MouseButton1Click:Connect(function()
				callbacks.SelectCharacter(activeCharId, skin.Id)
				charMenu.Visible = false
			end)
		end
	end

	-- Eventos dos botões de ação
	fightersBtn.MouseEnter:Connect(function()
		quickTween(fightersStroke, 0.12, { Color = callbacks.GetConfig().AccentColor, Transparency = 0.35 })
	end)
	fightersBtn.MouseLeave:Connect(function()
		quickTween(fightersStroke, 0.14, { Color = COLORS.Border, Transparency = 0.84 })
	end)
	fightersBtn.MouseButton1Click:Connect(function()
		optionsMenu.Visible = false
		rebuildCharacterMenu()
		charMenu.Visible = not charMenu.Visible
	end)

	optionsBtn.MouseEnter:Connect(function()
		quickTween(optionsStroke, 0.12, { Color = callbacks.GetConfig().AccentColor, Transparency = 0.35 })
	end)
	optionsBtn.MouseLeave:Connect(function()
		quickTween(optionsStroke, 0.14, { Color = COLORS.Border, Transparency = 0.84 })
	end)
	optionsBtn.MouseButton1Click:Connect(function()
		charMenu.Visible = false
		optionsMenu.Visible = not optionsMenu.Visible
		if optionsMenu.Visible then
			syncOptions()
		end
	end)

	-- =========================================================================
	-- SINCRONIZAÇÃO DE ESTADOS & MÉTODOS PÚBLICOS
	-- =========================================================================
	syncOptions = function()
		local st = callbacks.GetStates()
		local accent = callbacks.GetConfig().AccentColor

		crosshair.Visible = st.ShiftLock
		for _, tick in crossTicks do
			tick.BackgroundColor3 = accent
		end

		sprintPill.Text = if st.SprintToggleMode then "Alternar" else "Segurar"
		sprintPill.BackgroundColor3 = if st.SprintToggleMode
			then Color3.fromRGB(48, 120, 210)
			else Color3.fromRGB(70, 76, 98)

		applySwitchVisual(shiftTrack, shiftKnob, st.ShiftLock, accent)
		applySwitchVisual(dmgTrack, dmgKnob, st.DamageNumbers, COLORS.SwitchOn)
		applySwitchVisual(legendTrack, legendKnob, showControlsLegend, COLORS.SwitchOn)
		applySwitchVisual(cdTrack, cdKnob, st.NoCooldowns, COLORS.SwitchOn)
		applySwitchVisual(hbTrack, hbKnob, st.ShowHitboxes, COLORS.AlertCrimson)

		sandboxDot.Visible = st.NoCooldowns or st.ShowHitboxes
	end

	local function clearCooldowns()
		for i = 1, 4 do
			local refs = skillSlots[i]
			skillCooldownEnd[i] = 0
			if refs then
				refs.Token += 1
				refs.CooldownVeil.Visible = false
				refs.NameLabel.TextTransparency = 0
				refs.TopBar.BackgroundTransparency = 0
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
		refs.TopBar.BackgroundTransparency = 0.65

		task.spawn(function()
			while refs.Token == myToken do
				local left = skillCooldownEnd[slotIndex] - os.clock()
				if left <= 0 then
					break
				end
				local ratio = math.clamp(left / duration, 0, 1)
				refs.CooldownFill.Size = UDim2.fromScale(1, ratio)
				refs.CooldownText.Text = string.format("%.1fs", left)
				task.wait(0.03)
			end
			if refs.Token == myToken then
				refs.CooldownVeil.Visible = false
				refs.NameLabel.TextTransparency = 0
				refs.TopBar.BackgroundTransparency = 0
				local accent = callbacks.GetConfig().AccentColor
				refs.Stroke.Color = accent
				refs.Stroke.Transparency = 0.1
				quickTween(refs.Stroke, 0.35, { Color = COLORS.Border, Transparency = 0.85 })
			end
		end)
	end

	local function refreshCharacter()
		local cfg = callbacks.GetConfig()
		local accent = cfg.AccentColor :: Color3
		local activeSkinId = callbacks.GetSkinId()
		local skinCfg = cfg.Skins[activeSkinId] or cfg.Skins.Default
		local skinName = if skinCfg then skinCfg.DisplayName else ""

		charAccentBar.BackgroundColor3 = accent
		charTitleLabel.Text = if skinName ~= ""
			then ("%s  •  %s"):format(string.upper(cfg.DisplayName), skinName)
			else string.upper(cfg.DisplayName)
		hpStroke.Color = accent
		hpStroke.Transparency = 0.58
		fighterDot.BackgroundColor3 = accent
		optionsMenuStroke.Color = accent

		clearCooldowns()
		for i = 1, 4 do
			local refs = skillSlots[i]
			local skill = cfg.BaseSkills[i]
			if refs then
				refs.TopBar.BackgroundColor3 = accent
				refs.KeyLabel.TextColor3 = accent
				refs.CooldownEdge.BackgroundColor3 = accent
				if skill then
					refs.NameLabel.Text = skill.Name
					if skill.GuardBreak then
						refs.TagLabel.Text = "QUEBRA"
						refs.TagLabel.TextColor3 = COLORS.AlertGold
					elseif skill.Holdable then
						refs.TagLabel.Text = "SEGURE"
						refs.TagLabel.TextColor3 = Color3.fromRGB(115, 215, 255)
					else
						refs.TagLabel.Text = ""
					end
				else
					refs.NameLabel.Text = "-"
					refs.TagLabel.Text = ""
				end
			end
		end

		syncOptions()
		if charMenu.Visible then
			rebuildCharacterMenu()
		end
	end

	local function updateHealth(humanoid: Humanoid)
		local maxH = math.max(1, humanoid.MaxHealth)
		local ratio = math.clamp(humanoid.Health / maxH, 0, 1)
		local fillColor = if ratio > 0.5
			then COLORS.HealthGreen
			elseif ratio > 0.25 then COLORS.HealthAmber
			else COLORS.HealthRed

		quickTween(hpFill, 0.16, {
			Size = UDim2.fromScale(ratio, 1),
			BackgroundColor3 = fillColor,
		})
		quickTween(hpTrail, 0.48, { Size = UDim2.fromScale(ratio, 1) })
		hpValueLabel.Text = ("%d / %d"):format(math.ceil(math.max(0, humanoid.Health)), math.round(maxH))
	end

	local function pulseSkill(slotIndex: number)
		local refs = skillSlots[slotIndex]
		if not refs then
			return
		end
		refs.Scale.Scale = 0.94
		quickTween(refs.Scale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end

	local function showBlackFlashPrompt(duration: number)
		bfBannerToken += 1
		local myToken = bfBannerToken
		bfBanner.Visible = true
		bfStroke.Color = COLORS.AlertCrimson
		bfLabel.Text = "⚡ FULGOR NEGRO — APERTE [4] OU [M1]"
		bfLabel.TextColor3 = COLORS.AlertCrimson
		bfScale.Scale = 0.88
		quickTween(bfScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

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
		bfStroke.Color = COLORS.AlertGold
		bfLabel.Text = "★ FULGOR NEGRO CRÍTICO ARMADO! ★"
		bfLabel.TextColor3 = COLORS.AlertGold
		bfScale.Scale = 1.12
		quickTween(bfScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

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
		comboDmgLabel.Text = ("%d DANO TOTAL"):format(math.round(comboDamage))
		comboBarFill.BackgroundColor3 = accent

		comboScale.Scale = 1.16
		quickTween(comboScale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		if comboBarTween then
			comboBarTween:Cancel()
		end
		comboBarFill.Size = UDim2.fromScale(1, 1)
		local barTween = TweenService:Create(
			comboBarFill,
			TweenInfo.new(2.8, Enum.EasingStyle.Linear),
			{ Size = UDim2.fromScale(0, 1) }
		)
		comboBarTween = barTween
		barTween:Play()

		task.delay(2.85, function()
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
