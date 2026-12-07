--!strict

-- HUD principal de Multiversal War:
-- • Superior esquerdo: engrenagem de configurações + silhueta de personagem [M]
-- • Inferior direito: skills [1..4] empilhadas na vertical
-- • Inferior centro: linha discreta de controles (deixa canto inferior esquerdo livre pro Chat)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRegistry = require(Shared:WaitForChild("Characters"))
local CombatData = require(Shared:WaitForChild("CombatData"))
local Localization = require(Shared:WaitForChild("Localization"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local ServerModeConfig = require(Shared:WaitForChild("ServerModeConfig"))
local StatusEffects = require(Shared:WaitForChild("StatusEffects"))

local BattlegroundsHUD = {}

export type Callbacks = {
	GetCharacterId: () -> string,
	GetConfig: () -> any,
	IsAwakened: (() -> boolean)?,
	SelectCharacter: (charId: string) -> (),
	UseSkill: (slotIndex: number, isPressed: boolean) -> (),
	UseUtility: ((isPressed: boolean) -> ())?,
	TriggerAwaken: () -> (),
	ToggleSprintMode: () -> boolean,
	ToggleShiftLock: () -> boolean,
	ToggleNoCooldown: () -> boolean,
	ToggleDamageNumbers: () -> boolean,
	ToggleHitboxes: () -> boolean,
	TogglePerformanceMode: () -> boolean,
	ToggleMasteryVariant: (() -> boolean)?,
	SpawnTestNpc: ((charId: string, slotIndex: number, awakened: boolean) -> ())?,
	ClearTestNpcs: (() -> ())?,
	SwitchServerMode: (() -> ())?,
	GetStates: () -> {
		IsTrainingMode: boolean?,
		SprintToggleMode: boolean,
		ShiftLock: boolean,
		NoCooldowns: boolean,
		DamageNumbers: boolean,
		ShowHitboxes: boolean,
		PerformanceMode: boolean,
		MasteryVariant: boolean?,
	},
}

export type HUDController = {
	ScreenGui: ScreenGui,
	RefreshCharacter: () -> (),
	SyncOptions: () -> (),
	StartCooldown: (slotIndex: number, duration: number) -> (),
	ClearCooldowns: () -> (),
	SetSlotOverrideLabel: (slotIndex: number, text: string?) -> (),
	PulseSkill: (slotIndex: number) -> (),
	PulseUtility: () -> (),
	SyncUtilityState: (utilityId: string?, maxCharges: number, cooldown: number, remDurations: { number }) -> (),
	ShowBlackFlashPrompt: (duration: number) -> (),
	ShowBlackFlashArmed: () -> (),
	RegisterComboHit: (damage: number, accentOverride: Color3?) -> (),
	UpdateVitals: (hp: number, maxHp: number, awakening: number, isAwakened: boolean, masteryTitle: string?, masteryLevel: number?) -> (),
	UpdateMobilityCooldowns: (dashLeft: number, dashTotal: number, evasiveLeft: number, evasiveTotal: number, parryLeft: number?, parryTotal: number?) -> (),
	UpdateStatusEffects: (statuses: { StatusEffects.ActiveStatusSnapshot }) -> (),
	SyncProgression: (data: any) -> (),
	ShowToast: (title: string, subtitle: string?, accentOverride: Color3?) -> (),
	ShowAwakeningCutIn: (awakeningName: string, accentColor: Color3) -> (),
	PushKillFeed: (killerName: string, victimName: string, moveName: string, streak: number, isSelfKiller: boolean, siphonHeal: number, xpGained: number, killerCharName: string?) -> (),
	ToggleCharacterMenu: () -> (),
	ToggleQuestMenu: () -> (),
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
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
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
	ChargesLabel: TextLabel?,
	RechargeLabel: TextLabel?,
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
	local comboStartClock = 0
	local sessionBestCombo = 0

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
	topLeftDock.Size = UDim2.fromOffset(224, 34)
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

	local questsBtn = Instance.new("TextButton")
	questsBtn.Name = "QuestsButton"
	questsBtn.Size = UDim2.fromOffset(92, 34)
	questsBtn.BackgroundColor3 = PALETTE.SlotBg
	questsBtn.BackgroundTransparency = 0.1
	questsBtn.Text = ""
	questsBtn.AutoButtonColor = false
	questsBtn.Selectable = false
	questsBtn.ClipsDescendants = true
	questsBtn.LayoutOrder = 3
	questsBtn.Parent = topLeftDock
	addCorner(questsBtn, 4)
	addOutline(questsBtn, PALETTE.InkBorder, 1.5, 0)

	local questStar = Instance.new("Frame")
	questStar.AnchorPoint = Vector2.new(0, 0.5)
	questStar.Position = UDim2.new(0, 10, 0.5, 0)
	questStar.Size = UDim2.fromOffset(11, 11)
	questStar.Rotation = 45
	questStar.BackgroundColor3 = PALETTE.AlertGold
	questStar.BorderSizePixel = 0
	questStar.Parent = questsBtn
	addCorner(questStar, 2)

	local questKeyLabel = Instance.new("TextLabel")
	questKeyLabel.Position = UDim2.fromOffset(26, 0)
	questKeyLabel.Size = UDim2.new(1, -30, 1, 0)
	questKeyLabel.BackgroundTransparency = 1
	questKeyLabel.Text = Localization.T("Top_MasteryBtn")
	questKeyLabel.TextColor3 = PALETTE.TextMain
	questKeyLabel.TextStrokeColor3 = PALETTE.InkBorder
	questKeyLabel.TextStrokeTransparency = 0.35
	questKeyLabel.Font = Enum.Font.GothamBlack
	questKeyLabel.TextSize = 10
	questKeyLabel.TextXAlignment = Enum.TextXAlignment.Left
	questKeyLabel.Parent = questsBtn

	-- =========================================================================
	-- SKILLS NA VERTICAL (Canto Inferior Direito: [1..4] + coluna secundária [E] / [R])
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

	local secondarySkillBar = Instance.new("Frame")
	secondarySkillBar.Name = "SecondarySkillBar"
	secondarySkillBar.AnchorPoint = Vector2.new(1, 1)
	secondarySkillBar.Position = UDim2.new(1, -210, 1, -16)
	secondarySkillBar.Size = UDim2.fromOffset(172, 194)
	secondarySkillBar.BackgroundTransparency = 1
	secondarySkillBar.Visible = false
	secondarySkillBar.ZIndex = 5
	secondarySkillBar.Parent = screenGui

	local secondaryLayout = Instance.new("UIListLayout")
	secondaryLayout.FillDirection = Enum.FillDirection.Vertical
	secondaryLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	secondaryLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	secondaryLayout.Padding = UDim.new(0, 6)
	secondaryLayout.Parent = secondarySkillBar

	local skillSlots: { [number]: SkillSlotRefs } = {}
	local skillCooldownEnd: { [number]: number } = { 0, 0, 0, 0, 0 }
	local hoveredSlot: number? = nil
	local hoveredUtility = false

	local utilitySlotRefs: SkillSlotRefs
	local utilityState = {
		UtilityId = nil :: string?,
		MaxCharges = 1,
		Cooldown = 15,
		ReadyAt = { 0 } :: { number },
		Token = 0,
	}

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

	local function formatCooldownStr(cd: number): string
		return if math.abs(cd - math.round(cd)) < 0.05
			then string.format("%.0fs", cd)
			else string.format("%.1fs", cd)
	end

	local function updateTooltip(slotIndex: number?, isUtil: boolean?)
		hoveredSlot = slotIndex
		hoveredUtility = isUtil == true
		if not slotIndex and not hoveredUtility then
			skillTooltip.Visible = false
			return
		end
		local cfg = callbacks.GetConfig()
		local isAwk = if callbacks.IsAwakened then callbacks.IsAwakened() else false
		local tooltipX = if secondarySkillBar.Visible then -390 else -212

		if hoveredUtility then
			local util = CharacterRegistry.ResolveUtility(cfg, isAwk)
			if not util then
				skillTooltip.Visible = false
				return
			end
			local parts = {
				Localization.Format("Tip_Damage", nil, util.Damage),
				Localization.Format("Tip_Cooldown", nil, formatCooldownStr(util.Cooldown)),
			}
			if util.MaxCharges and util.MaxCharges > 1 then
				table.insert(parts, Localization.Format("Tip_Charges", nil, util.MaxCharges))
			end
			if util.Holdable then
				table.insert(parts, Localization.T("Tip_Holdable"))
			end
			tipAccent.BackgroundColor3 = cfg.AccentColor
			tipTitle.Text = "[E] " .. Localization.GetSkillName(util.Id, isAwk, util.Name)
			tipStats.Text = table.concat(parts, "  •  ")
			tipStats.TextColor3 = cfg.AccentColor
			tipDesc.Text = Localization.GetSkillDescription(util.Id, isAwk, util.Description)
			skillTooltip.Position = UDim2.new(1, tooltipX, 1, -16)
			skillTooltip.Visible = true
			return
		end

		local sIdx = slotIndex :: number
		local skill = CharacterRegistry.ResolveSkill(cfg, sIdx, isAwk)
		if not skill then
			skillTooltip.Visible = false
			return
		end

		local parts = {
			Localization.Format("Tip_Damage", nil, skill.Damage),
			Localization.Format("Tip_Cooldown", nil, formatCooldownStr(skill.Cooldown)),
		}
		if skill.GuardBreak then
			table.insert(parts, Localization.T("Tip_GuardBreak"))
		end
		if skill.Holdable then
			table.insert(parts, Localization.T("Tip_Holdable"))
		end

		local keyTag = if sIdx == 5 then "R" else tostring(sIdx)
		local rowOffsetY = if sIdx <= 4 then (-16 - (4 - sIdx) * 50) else -16
		tipAccent.BackgroundColor3 = cfg.AccentColor
		tipTitle.Text = string.format("[%s] %s", keyTag, Localization.GetSkillName(skill.Id, isAwk, skill.Name))
		tipStats.Text = table.concat(parts, "  •  ")
		tipStats.TextColor3 = cfg.AccentColor
		tipDesc.Text = Localization.GetSkillDescription(skill.Id, isAwk, skill.Description)
		skillTooltip.Position = UDim2.new(1, tooltipX, 1, rowOffsetY)
		skillTooltip.Visible = true
	end

	local function createActionSlotButton(
		parentFrame: Instance,
		name: string,
		keyText: string,
		widthPx: number,
		layoutOrder: number,
		withUtilityBadges: boolean
	): SkillSlotRefs
		local btn = Instance.new("TextButton")
		btn.Name = name
		btn.Size = UDim2.fromOffset(widthPx, 44)
		btn.BackgroundColor3 = PALETTE.SlotBg
		btn.BackgroundTransparency = 0.14
		btn.Text = ""
		btn.AutoButtonColor = false
		btn.Selectable = false
		btn.ClipsDescendants = true
		btn.LayoutOrder = layoutOrder
		btn.Parent = parentFrame
		addCorner(btn, 3)
		addOutline(btn, PALETTE.InkBorder, 1.5, 0)

		local scale = Instance.new("UIScale")
		scale.Scale = 1
		scale.Parent = btn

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
		keyLabel.Text = keyText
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
		nameLabel.Size = UDim2.new(1, if withUtilityBadges then -74 else -39, 1, -8)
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

		local chargesLabel: TextLabel? = nil
		local rechargeLabel: TextLabel? = nil
		if withUtilityBadges then
			local chLbl = Instance.new("TextLabel")
			chLbl.Name = "ChargesLabel"
			chLbl.AnchorPoint = Vector2.new(1, 0)
			chLbl.Position = UDim2.new(1, -8, 0, 5)
			chLbl.Size = UDim2.fromOffset(38, 16)
			chLbl.BackgroundTransparency = 1
			chLbl.Text = "5/5"
			chLbl.TextColor3 = PALETTE.AlertGold
			chLbl.TextStrokeColor3 = PALETTE.InkBorder
			chLbl.TextStrokeTransparency = 0.2
			chLbl.Font = Enum.Font.GothamBlack
			chLbl.TextSize = 12
			chLbl.TextXAlignment = Enum.TextXAlignment.Right
			chLbl.Visible = false
			chLbl.ZIndex = 3
			chLbl.Parent = btn
			chargesLabel = chLbl

			local recLbl = Instance.new("TextLabel")
			recLbl.Name = "RechargeLabel"
			recLbl.AnchorPoint = Vector2.new(1, 1)
			recLbl.Position = UDim2.new(1, -8, 1, -4)
			recLbl.Size = UDim2.fromOffset(42, 13)
			recLbl.BackgroundTransparency = 1
			recLbl.Text = ""
			recLbl.TextColor3 = PALETTE.TextDim
			recLbl.TextStrokeColor3 = PALETTE.InkBorder
			recLbl.TextStrokeTransparency = 0.25
			recLbl.Font = Enum.Font.GothamBold
			recLbl.TextSize = 10
			recLbl.TextXAlignment = Enum.TextXAlignment.Right
			recLbl.Visible = false
			recLbl.ZIndex = 3
			recLbl.Parent = btn
			rechargeLabel = recLbl
		end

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

		return {
			Button = btn,
			Scale = scale,
			AccentLine = accentLine,
			KeyLabel = keyLabel,
			NameLabel = nameLabel,
			ChargesLabel = chargesLabel,
			RechargeLabel = rechargeLabel,
			CooldownVeil = cdVeil,
			CooldownFill = cdFill,
			CooldownText = cdText,
			Token = 0,
		}
	end

	for i = 1, 5 do
		local isSlot5 = i == 5
		local refs = createActionSlotButton(
			if isSlot5 then secondarySkillBar else skillBar,
			if isSlot5 then "SkillSlot_R" else ("SkillSlot_" .. tostring(i)),
			if isSlot5 then "R" else tostring(i),
			if isSlot5 then 170 else 186,
			if isSlot5 then 1 else i,
			false
		)
		if isSlot5 then
			refs.Button.Visible = false
		end
		refs.Button.MouseEnter:Connect(function()
			tweenProp(refs.Button, 0.1, { BackgroundColor3 = PALETTE.SlotHover })
			updateTooltip(i, false)
		end)
		refs.Button.MouseLeave:Connect(function()
			tweenProp(refs.Button, 0.12, { BackgroundColor3 = PALETTE.SlotBg })
			if hoveredSlot == i and not hoveredUtility then
				updateTooltip(nil, false)
			end
			local isAwk = if callbacks.IsAwakened then callbacks.IsAwakened() else false
			local skill = CharacterRegistry.ResolveSkill(callbacks.GetConfig(), i, isAwk)
			if skill and skill.Holdable then
				callbacks.UseSkill(i, false)
			end
		end)
		refs.Button.MouseButton1Down:Connect(function()
			tweenProp(refs.Scale, 0.07, { Scale = 0.96 })
			callbacks.UseSkill(i, true)
		end)
		refs.Button.MouseButton1Up:Connect(function()
			tweenProp(refs.Scale, 0.1, { Scale = 1 })
			local isAwk = if callbacks.IsAwakened then callbacks.IsAwakened() else false
			local skill = CharacterRegistry.ResolveSkill(callbacks.GetConfig(), i, isAwk)
			if skill and skill.Holdable then
				callbacks.UseSkill(i, false)
			end
		end)
		skillSlots[i] = refs
	end

	utilitySlotRefs = createActionSlotButton(secondarySkillBar, "UtilitySlot_E", "E", 170, 2, true)
	utilitySlotRefs.Button.Visible = false
	utilitySlotRefs.Button.MouseEnter:Connect(function()
		tweenProp(utilitySlotRefs.Button, 0.1, { BackgroundColor3 = PALETTE.SlotHover })
		updateTooltip(nil, true)
	end)
	utilitySlotRefs.Button.MouseLeave:Connect(function()
		tweenProp(utilitySlotRefs.Button, 0.12, { BackgroundColor3 = PALETTE.SlotBg })
		if hoveredUtility then
			updateTooltip(nil, false)
		end
		if callbacks.UseUtility then
			local isAwk = if callbacks.IsAwakened then callbacks.IsAwakened() else false
			local util = CharacterRegistry.ResolveUtility(callbacks.GetConfig(), isAwk)
			if util and util.Holdable then
				callbacks.UseUtility(false)
			end
		end
	end)
	utilitySlotRefs.Button.MouseButton1Down:Connect(function()
		tweenProp(utilitySlotRefs.Scale, 0.07, { Scale = 0.96 })
		if callbacks.UseUtility then
			callbacks.UseUtility(true)
		end
	end)
	utilitySlotRefs.Button.MouseButton1Up:Connect(function()
		tweenProp(utilitySlotRefs.Scale, 0.1, { Scale = 1 })
		if callbacks.UseUtility then
			local isAwk = if callbacks.IsAwakened then callbacks.IsAwakened() else false
			local util = CharacterRegistry.ResolveUtility(callbacks.GetConfig(), isAwk)
			if util and util.Holdable then
				callbacks.UseUtility(false)
			end
		end
	end)

	-- =========================================================================
	-- AVISO DO FULGOR NEGRO
	-- =========================================================================
	local bfBanner = Instance.new("TextLabel")
	bfBanner.Name = "BlackFlashBanner"
	bfBanner.AnchorPoint = Vector2.new(0.5, 1)
	bfBanner.Position = UDim2.new(0.5, 0, 1, -116)
	bfBanner.Size = UDim2.fromOffset(360, 28)
	bfBanner.BackgroundColor3 = PALETTE.PanelBg
	bfBanner.BackgroundTransparency = 0.35
	bfBanner.Text = Localization.T("BlackFlash_Prompt")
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
	comboFrame.Size = UDim2.fromOffset(224, 66)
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
	comboDmgLabel.Text = Localization.Format("Combo_Damage", nil, 15)
	comboDmgLabel.TextColor3 = PALETTE.TextDim
	comboDmgLabel.TextStrokeColor3 = PALETTE.InkBorder
	comboDmgLabel.TextStrokeTransparency = 0.25
	comboDmgLabel.Font = Enum.Font.GothamBold
	comboDmgLabel.TextSize = 11
	comboDmgLabel.TextXAlignment = Enum.TextXAlignment.Left
	comboDmgLabel.Parent = comboFrame

	local comboTrainingLabel = Instance.new("TextLabel")
	comboTrainingLabel.Position = UDim2.fromOffset(2, 44)
	comboTrainingLabel.Size = UDim2.new(1, 0, 0, 15)
	comboTrainingLabel.BackgroundTransparency = 1
	comboTrainingLabel.Text = ""
	comboTrainingLabel.TextColor3 = Color3.fromRGB(165, 228, 255)
	comboTrainingLabel.TextStrokeColor3 = PALETTE.InkBorder
	comboTrainingLabel.TextStrokeTransparency = 0.25
	comboTrainingLabel.Font = Enum.Font.GothamBold
	comboTrainingLabel.TextSize = 10
	comboTrainingLabel.TextXAlignment = Enum.TextXAlignment.Left
	comboTrainingLabel.Visible = false
	comboTrainingLabel.Parent = comboFrame

	-- =========================================================================
	-- LINHA DISCRETA DE CONTROLES (Base central — deixa canto inferior esquerdo livre pro Chat)
	-- =========================================================================
	local controlsHint = Instance.new("TextLabel")
	controlsHint.Name = "ControlsHint"
	controlsHint.AnchorPoint = Vector2.new(0.5, 1)
	controlsHint.Position = UDim2.new(0.5, 0, 1, -6)
	controlsHint.Size = UDim2.fromOffset(620, 16)
	controlsHint.BackgroundTransparency = 1
	controlsHint.Text = Localization.T("Controls_Hint")
	controlsHint.TextColor3 = PALETTE.TextMain
	controlsHint.TextTransparency = 0.24
	controlsHint.TextStrokeColor3 = PALETTE.InkBorder
	controlsHint.TextStrokeTransparency = 0.28
	controlsHint.Font = Enum.Font.GothamMedium
	controlsHint.TextSize = 11
	controlsHint.ZIndex = 5
	controlsHint.Parent = screenGui

	-- =========================================================================
	-- BARRA CENTRAL DE VIDA, DESPERTAR [G] & INDICADORES DE DASH/EVASIVA
	-- =========================================================================
	local vitalsCluster = Instance.new("Frame")
	vitalsCluster.Name = "VitalsCluster"
	vitalsCluster.AnchorPoint = Vector2.new(0.5, 1)
	vitalsCluster.Position = UDim2.new(0.5, 0, 1, -25)
	vitalsCluster.Size = UDim2.fromOffset(304, 74)
	vitalsCluster.BackgroundTransparency = 1
	vitalsCluster.ZIndex = 8
	vitalsCluster.Parent = screenGui

	local rankTagLabel = Instance.new("TextLabel")
	rankTagLabel.Position = UDim2.fromOffset(2, 0)
	rankTagLabel.Size = UDim2.new(0.64, 0, 0, 14)
	rankTagLabel.BackgroundTransparency = 1
	rankTagLabel.Text = Localization.Format("QuestMenu_MasteryTag", nil, 1, Localization.GetMasteryTierTitle(1))
	rankTagLabel.TextColor3 = MasteryConfig.GetTier(1).Color
	rankTagLabel.TextStrokeColor3 = PALETTE.InkBorder
	rankTagLabel.TextStrokeTransparency = 0.25
	rankTagLabel.Font = Enum.Font.GothamBold
	rankTagLabel.TextSize = 11
	rankTagLabel.TextTruncate = Enum.TextTruncate.AtEnd
	rankTagLabel.TextXAlignment = Enum.TextXAlignment.Left
	rankTagLabel.Parent = vitalsCluster

	local hpValueLabel = Instance.new("TextLabel")
	hpValueLabel.AnchorPoint = Vector2.new(1, 0)
	hpValueLabel.Position = UDim2.new(1, -2, 0, 0)
	hpValueLabel.Size = UDim2.new(0.38, 0, 0, 14)
	hpValueLabel.BackgroundTransparency = 1
	hpValueLabel.Text = "100 / 100"
	hpValueLabel.TextColor3 = PALETTE.TextMain
	hpValueLabel.TextStrokeColor3 = PALETTE.InkBorder
	hpValueLabel.TextStrokeTransparency = 0.25
	hpValueLabel.Font = Enum.Font.GothamBlack
	hpValueLabel.TextSize = 11
	hpValueLabel.TextXAlignment = Enum.TextXAlignment.Right
	hpValueLabel.Parent = vitalsCluster

	local hpBarBg = Instance.new("Frame")
	hpBarBg.Position = UDim2.fromOffset(0, 16)
	hpBarBg.Size = UDim2.new(1, 0, 0, 14)
	hpBarBg.BackgroundColor3 = PALETTE.SlotBg
	hpBarBg.BackgroundTransparency = 0.1
	hpBarBg.ClipsDescendants = true
	hpBarBg.Parent = vitalsCluster
	addCorner(hpBarBg, 4)
	addOutline(hpBarBg, PALETTE.InkBorder, 1.5, 0)

	local hpTrailFill = Instance.new("Frame")
	hpTrailFill.Size = UDim2.fromScale(1, 1)
	hpTrailFill.BackgroundColor3 = Color3.fromRGB(255, 245, 245)
	hpTrailFill.BorderSizePixel = 0
	hpTrailFill.ZIndex = 9
	hpTrailFill.Parent = hpBarBg
	addCorner(hpTrailFill, 4)

	local hpMainFill = Instance.new("Frame")
	hpMainFill.Size = UDim2.fromScale(1, 1)
	hpMainFill.BackgroundColor3 = Color3.fromRGB(58, 214, 118)
	hpMainFill.BorderSizePixel = 0
	hpMainFill.ZIndex = 10
	hpMainFill.Parent = hpBarBg
	addCorner(hpMainFill, 4)

	local awakenBtn = Instance.new("TextButton")
	awakenBtn.Name = "AwakeningBarButton"
	awakenBtn.Position = UDim2.fromOffset(0, 34)
	awakenBtn.Size = UDim2.new(1, 0, 0, 18)
	awakenBtn.BackgroundColor3 = PALETTE.SlotBg
	awakenBtn.BackgroundTransparency = 0.12
	awakenBtn.Text = ""
	awakenBtn.AutoButtonColor = false
	awakenBtn.Selectable = false
	awakenBtn.ClipsDescendants = true
	awakenBtn.Parent = vitalsCluster
	addCorner(awakenBtn, 4)
	local awakenStroke = addOutline(awakenBtn, PALETTE.InkBorder, 1.5, 0)

	local awakenFill = Instance.new("Frame")
	awakenFill.Size = UDim2.fromScale(0, 1)
	awakenFill.BackgroundColor3 = callbacks.GetConfig().AccentColor
	awakenFill.BackgroundTransparency = 0.12
	awakenFill.BorderSizePixel = 0
	awakenFill.ZIndex = 9
	awakenFill.Parent = awakenBtn
	addCorner(awakenFill, 4)

	local awakenNameLabel = Instance.new("TextLabel")
	awakenNameLabel.Position = UDim2.fromOffset(7, 0)
	awakenNameLabel.Size = UDim2.new(0.72, -7, 1, 0)
	awakenNameLabel.BackgroundTransparency = 1
	awakenNameLabel.Text = "[G] " .. Localization.GetAwakeningName(callbacks.GetConfig().Id, callbacks.GetConfig().AwakeningName)
	awakenNameLabel.TextColor3 = PALETTE.TextMain
	awakenNameLabel.TextStrokeColor3 = PALETTE.InkBorder
	awakenNameLabel.TextStrokeTransparency = 0.2
	awakenNameLabel.Font = Enum.Font.GothamBlack
	awakenNameLabel.TextSize = 10
	awakenNameLabel.TextXAlignment = Enum.TextXAlignment.Left
	awakenNameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	awakenNameLabel.ZIndex = 10
	awakenNameLabel.Parent = awakenBtn

	local awakenPctLabel = Instance.new("TextLabel")
	awakenPctLabel.AnchorPoint = Vector2.new(1, 0)
	awakenPctLabel.Position = UDim2.new(1, -7, 0, 0)
	awakenPctLabel.Size = UDim2.new(0.28, 0, 1, 0)
	awakenPctLabel.BackgroundTransparency = 1
	awakenPctLabel.Text = "0%"
	awakenPctLabel.TextColor3 = PALETTE.TextMain
	awakenPctLabel.TextStrokeColor3 = PALETTE.InkBorder
	awakenPctLabel.TextStrokeTransparency = 0.2
	awakenPctLabel.Font = Enum.Font.GothamBlack
	awakenPctLabel.TextSize = 10
	awakenPctLabel.TextXAlignment = Enum.TextXAlignment.Right
	awakenPctLabel.ZIndex = 10
	awakenPctLabel.Parent = awakenBtn

	awakenBtn.MouseButton1Click:Connect(function()
		callbacks.TriggerAwaken()
	end)

	local function createMobilityPill(xScale: number, xOffset: number, wScale: number, wOffset: number, titleText: string, readyCol: Color3): (Frame, Frame, TextLabel)
		local pill = Instance.new("Frame")
		pill.Position = UDim2.new(xScale, xOffset, 0, 56)
		pill.Size = UDim2.new(wScale, wOffset, 0, 16)
		pill.BackgroundColor3 = PALETTE.SlotBg
		pill.BackgroundTransparency = 0.16
		pill.ClipsDescendants = true
		pill.Parent = vitalsCluster
		addCorner(pill, 3)
		addOutline(pill, PALETTE.InkBorder, 1, 0.15)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = readyCol
		fill.BackgroundTransparency = 0.68
		fill.BorderSizePixel = 0
		fill.ZIndex = 9
		fill.Parent = pill

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(4, 0)
		lbl.Size = UDim2.new(1, -8, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = titleText .. " • OK"
		lbl.TextColor3 = PALETTE.TextMain
		lbl.TextStrokeColor3 = PALETTE.InkBorder
		lbl.TextStrokeTransparency = 0.3
		lbl.Font = Enum.Font.GothamBold
		lbl.TextSize = 10
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		lbl.ZIndex = 10
		lbl.Parent = pill
		return pill, fill, lbl
	end

	local _, dashPillFill, dashPillLabel = createMobilityPill(0, 0, 1 / 3, -3, "Dash [Q]", Color3.fromRGB(95, 195, 255))
	local _, evasivePillFill, evasivePillLabel = createMobilityPill(1 / 3, 1, 1 / 3, -2, "Evasive", Color3.fromRGB(145, 235, 255))
	local _, parryPillFill, parryPillLabel = createMobilityPill(2 / 3, 3, 1 / 3, -3, "Parry [F]", Color3.fromRGB(255, 214, 92))

	local statusRow = Instance.new("Frame")
	statusRow.Name = "StatusEffectsRow"
	statusRow.AnchorPoint = Vector2.new(0.5, 1)
	statusRow.Position = UDim2.new(0.5, 0, 1, -104)
	statusRow.Size = UDim2.fromOffset(304, 20)
	statusRow.BackgroundTransparency = 1
	statusRow.Visible = false
	statusRow.ZIndex = 9
	statusRow.Parent = screenGui

	local statusLayout = Instance.new("UIListLayout")
	statusLayout.FillDirection = Enum.FillDirection.Horizontal
	statusLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	statusLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	statusLayout.Padding = UDim.new(0, 6)
	statusLayout.Parent = statusRow

	type StatusBadgeSlot = {
		Frame: Frame,
		Fill: Frame,
		Stroke: UIStroke,
		Label: TextLabel,
	}
	local statusBadgePool: { StatusBadgeSlot } = {}
	for i = 1, 4 do
		local badge = Instance.new("Frame")
		badge.Name = "StatusBadge_" .. tostring(i)
		badge.Size = UDim2.fromOffset(92, 18)
		badge.BackgroundColor3 = PALETTE.SlotBg
		badge.BackgroundTransparency = 0.12
		badge.ClipsDescendants = true
		badge.Visible = false
		badge.ZIndex = 9
		badge.Parent = statusRow
		addCorner(badge, 4)
		local badgeStroke = addOutline(badge, PALETTE.InkBorder, 1.5, 0)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = Color3.fromRGB(255, 130, 28)
		fill.BackgroundTransparency = 0.55
		fill.BorderSizePixel = 0
		fill.ZIndex = 9
		fill.Parent = badge

		local lbl = Instance.new("TextLabel")
		lbl.Position = UDim2.fromOffset(4, 0)
		lbl.Size = UDim2.new(1, -8, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = ""
		lbl.TextColor3 = PALETTE.TextMain
		lbl.TextStrokeColor3 = PALETTE.InkBorder
		lbl.TextStrokeTransparency = 0.2
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextSize = 10
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		lbl.ZIndex = 10
		lbl.Parent = badge

		table.insert(statusBadgePool, {
			Frame = badge,
			Fill = fill,
			Stroke = badgeStroke,
			Label = lbl,
		})
	end

	-- =========================================================================
	-- CUT-IN DE DESPERTAR, TOASTS DE PROGRESSÃO & KILL FEED
	-- =========================================================================
	local cutInBanner = Instance.new("Frame")
	cutInBanner.Name = "AwakeningCutIn"
	cutInBanner.AnchorPoint = Vector2.new(0.5, 0)
	cutInBanner.Position = UDim2.new(0.5, 0, 0, 54)
	cutInBanner.Size = UDim2.fromOffset(420, 40)
	cutInBanner.BackgroundColor3 = PALETTE.PanelBg
	cutInBanner.BackgroundTransparency = 0.08
	cutInBanner.Visible = false
	cutInBanner.ZIndex = 18
	cutInBanner.Parent = screenGui
	addCorner(cutInBanner, 5)
	local cutInStroke = addOutline(cutInBanner, PALETTE.AlertGold, 2, 0)

	local cutInScale = Instance.new("UIScale")
	cutInScale.Scale = 1
	cutInScale.Parent = cutInBanner

	local cutInLabel = Instance.new("TextLabel")
	cutInLabel.Size = UDim2.fromScale(1, 1)
	cutInLabel.BackgroundTransparency = 1
	cutInLabel.Text = "★ " .. string.upper(Localization.T("Awaken_Fallback")) .. " ★"
	cutInLabel.TextColor3 = PALETTE.TextMain
	cutInLabel.TextStrokeColor3 = PALETTE.InkBorder
	cutInLabel.TextStrokeTransparency = 0.1
	cutInLabel.Font = Enum.Font.GothamBlack
	cutInLabel.TextSize = 16
	cutInLabel.ZIndex = 19
	cutInLabel.Parent = cutInBanner

	local toastFrame = Instance.new("Frame")
	toastFrame.Name = "ProgressionToast"
	toastFrame.AnchorPoint = Vector2.new(0.5, 0)
	toastFrame.Position = UDim2.new(0.5, 0, 0, 102)
	toastFrame.Size = UDim2.fromOffset(356, 42)
	toastFrame.BackgroundColor3 = PALETTE.PanelBg
	toastFrame.BackgroundTransparency = 0.10
	toastFrame.Visible = false
	toastFrame.ZIndex = 17
	toastFrame.Parent = screenGui
	addCorner(toastFrame, 4)
	local toastStroke = addOutline(toastFrame, PALETTE.AlertGold, 1.5, 0.1)

	local toastScale = Instance.new("UIScale")
	toastScale.Scale = 1
	toastScale.Parent = toastFrame

	local toastTitle = Instance.new("TextLabel")
	toastTitle.Position = UDim2.fromOffset(10, 4)
	toastTitle.Size = UDim2.new(1, -20, 0, 18)
	toastTitle.BackgroundTransparency = 1
	toastTitle.Text = ""
	toastTitle.TextColor3 = PALETTE.AlertGold
	toastTitle.Font = Enum.Font.GothamBlack
	toastTitle.TextSize = 12
	toastTitle.ZIndex = 18
	toastTitle.Parent = toastFrame

	local toastSub = Instance.new("TextLabel")
	toastSub.Position = UDim2.fromOffset(10, 21)
	toastSub.Size = UDim2.new(1, -20, 0, 16)
	toastSub.BackgroundTransparency = 1
	toastSub.Text = ""
	toastSub.TextColor3 = PALETTE.TextMain
	toastSub.Font = Enum.Font.GothamBold
	toastSub.TextSize = 11
	toastSub.ZIndex = 18
	toastSub.Parent = toastFrame

	local killFeedContainer = Instance.new("Frame")
	killFeedContainer.Name = "KillFeed"
	killFeedContainer.AnchorPoint = Vector2.new(1, 0)
	killFeedContainer.Position = UDim2.new(1, -16, 0, 58)
	killFeedContainer.Size = UDim2.fromOffset(270, 130)
	killFeedContainer.BackgroundTransparency = 1
	killFeedContainer.ZIndex = 10
	killFeedContainer.Parent = screenGui

	local killFeedLayout = Instance.new("UIListLayout")
	killFeedLayout.FillDirection = Enum.FillDirection.Vertical
	killFeedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	killFeedLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	killFeedLayout.Padding = UDim.new(0, 4)
	killFeedLayout.Parent = killFeedContainer

	-- =========================================================================
	-- MENU DE CONFIGURAÇÕES (Abre abaixo da engrenagem no canto superior esquerdo)
	-- =========================================================================
	local optionsMenu = Instance.new("Frame")
	optionsMenu.Name = "OptionsPopover"
	optionsMenu.AnchorPoint = Vector2.new(0, 0)
	optionsMenu.Position = UDim2.fromOffset(14, 102)
	optionsMenu.Size = UDim2.fromOffset(258, 0)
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
	optTitle.Text = Localization.T("Settings_Title")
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

	local function createStateRow(order: number, labelText: string, onClick: () -> ()): (TextButton, TextLabel, Frame)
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
		lbl.Size = UDim2.new(1, -82, 1, 0)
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
		statusBtn.Size = UDim2.fromOffset(68, 20)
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

		return statusBtn, lbl, row
	end

	local syncOptions: () -> ()
	local sprintStateBtn = createStateRow(2, Localization.T("Settings_Sprint"), function()
		callbacks.ToggleSprintMode()
		syncOptions()
	end)
	local shiftStateBtn = createStateRow(3, Localization.T("Settings_ShiftLock"), function()
		callbacks.ToggleShiftLock()
		syncOptions()
	end)
	local dmgStateBtn = createStateRow(4, Localization.T("Settings_DamageNumbers"), function()
		callbacks.ToggleDamageNumbers()
		syncOptions()
	end)
	local controlsStateBtn = createStateRow(5, Localization.T("Settings_ShowControls"), function()
		showControlsText = not showControlsText
		controlsHint.Visible = showControlsText
		syncOptions()
	end)
	local fpsStateBtn = createStateRow(6, Localization.T("Settings_PerformanceMode"), function()
		callbacks.TogglePerformanceMode()
		syncOptions()
	end)
	-- Opções exclusivas do Modo de Treinamento (ocultas no servidor público)
	local cdStateBtn, _, cdRow = createStateRow(7, Localization.T("Settings_NoCooldown"), function()
		callbacks.ToggleNoCooldown()
		syncOptions()
	end)
	local hbStateBtn, _, hbRow = createStateRow(8, Localization.T("Settings_ShowHitboxes"), function()
		callbacks.ToggleHitboxes()
		syncOptions()
	end)

	-- Subseção de NPC de Teste (para testar Sharingan, esquiva e cópia de skills)
	type NpcSkillChoice = {
		Label: string,
		SlotIndex: number,
		Awakened: boolean,
	}

	local function getNpcSkillChoices(charId: string): { NpcSkillChoice }
		local choices: { NpcSkillChoice } = {}
		local cfg = CharacterRegistry.ById[charId]
		if not cfg then
			return choices
		end
		if cfg.BaseSkills then
			for idx, sk in cfg.BaseSkills do
				if sk.Id ~= "Sharingan" then
					table.insert(choices, {
						Label = string.format("[%d] %s", idx, Localization.GetSkillName(sk.Id, false, sk.Name)),
						SlotIndex = idx,
						Awakened = false,
					})
				end
			end
		end
		if cfg.Utility then
			table.insert(choices, {
				Label = "[E] " .. Localization.GetSkillName(cfg.Utility.Id, false, cfg.Utility.Name),
				SlotIndex = 0,
				Awakened = false,
			})
		end
		if cfg.AwakenedSkills then
			local awkTag = Localization.T("Npc_AwakenedTag")
			for idx, sk in cfg.AwakenedSkills do
				table.insert(choices, {
					Label = string.format("[%s %d] %s", awkTag, idx, Localization.GetSkillName(sk.Id, true, sk.Name)),
					SlotIndex = idx,
					Awakened = true,
				})
			end
		end
		return choices
	end

	local npcOrder = CharacterRegistry.Order
	local npcCharIdx = 1
	local npcSkillIdx = 1

	local npcHeader = Instance.new("TextLabel")
	npcHeader.Size = UDim2.new(1, 0, 0, 16)
	npcHeader.BackgroundTransparency = 1
	npcHeader.Text = Localization.T("Npc_Header")
	npcHeader.TextColor3 = PALETTE.AlertGold
	npcHeader.Font = Enum.Font.GothamBold
	npcHeader.TextSize = 11
	npcHeader.TextXAlignment = Enum.TextXAlignment.Left
	npcHeader.LayoutOrder = 10
	npcHeader.Parent = optionsMenu

	local function createCyclerRow(order: number, onStep: (delta: number) -> ()): (TextLabel, Frame)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 26)
		row.BackgroundColor3 = PALETTE.RowBg
		row.BackgroundTransparency = 0.2
		row.BorderSizePixel = 0
		row.LayoutOrder = order
		row.Parent = optionsMenu
		addCorner(row, 3)

		local prevBtn = Instance.new("TextButton")
		prevBtn.Position = UDim2.fromOffset(3, 3)
		prevBtn.Size = UDim2.fromOffset(22, 20)
		prevBtn.BackgroundColor3 = PALETTE.ToggleOff
		prevBtn.Text = "<"
		prevBtn.TextColor3 = PALETTE.TextMain
		prevBtn.Font = Enum.Font.GothamBold
		prevBtn.TextSize = 11
		prevBtn.AutoButtonColor = false
		prevBtn.Selectable = false
		prevBtn.Parent = row
		addCorner(prevBtn, 3)
		prevBtn.MouseButton1Click:Connect(function()
			onStep(-1)
		end)

		local valueLbl = Instance.new("TextLabel")
		valueLbl.Position = UDim2.fromOffset(28, 0)
		valueLbl.Size = UDim2.new(1, -56, 1, 0)
		valueLbl.BackgroundTransparency = 1
		valueLbl.Text = "-"
		valueLbl.TextColor3 = PALETTE.TextMain
		valueLbl.Font = Enum.Font.GothamMedium
		valueLbl.TextSize = 10
		valueLbl.TextTruncate = Enum.TextTruncate.AtEnd
		valueLbl.Parent = row

		local nextBtn = Instance.new("TextButton")
		nextBtn.AnchorPoint = Vector2.new(1, 0)
		nextBtn.Position = UDim2.new(1, -3, 0, 3)
		nextBtn.Size = UDim2.fromOffset(22, 20)
		nextBtn.BackgroundColor3 = PALETTE.ToggleOff
		nextBtn.Text = ">"
		nextBtn.TextColor3 = PALETTE.TextMain
		nextBtn.Font = Enum.Font.GothamBold
		nextBtn.TextSize = 11
		nextBtn.AutoButtonColor = false
		nextBtn.Selectable = false
		nextBtn.Parent = row
		addCorner(nextBtn, 3)
		nextBtn.MouseButton1Click:Connect(function()
			onStep(1)
		end)

		return valueLbl, row
	end

	local npcCharLbl: TextLabel
	local npcCharRow: Frame
	local npcSkillLbl: TextLabel
	local npcSkillRow: Frame

	local function refreshNpcSelectorLabels()
		local charId = npcOrder[npcCharIdx] or "Natsu"
		local cfg = CharacterRegistry.ById[charId]
		npcCharLbl.Text = if cfg then cfg.DisplayName else charId
		local choices = getNpcSkillChoices(charId)
		if #choices == 0 then
			npcSkillLbl.Text = Localization.T("Npc_NoSkills")
			return
		end
		if npcSkillIdx < 1 or npcSkillIdx > #choices then
			npcSkillIdx = 1
		end
		npcSkillLbl.Text = choices[npcSkillIdx].Label
	end

	npcCharLbl, npcCharRow = createCyclerRow(11, function(delta: number)
		if #npcOrder == 0 then
			return
		end
		npcCharIdx = ((npcCharIdx - 1 + delta) % #npcOrder) + 1
		npcSkillIdx = 1
		refreshNpcSelectorLabels()
	end)

	npcSkillLbl, npcSkillRow = createCyclerRow(12, function(delta: number)
		local charId = npcOrder[npcCharIdx] or "Natsu"
		local choices = getNpcSkillChoices(charId)
		if #choices == 0 then
			return
		end
		npcSkillIdx = ((npcSkillIdx - 1 + delta) % #choices) + 1
		refreshNpcSelectorLabels()
	end)

	refreshNpcSelectorLabels()

	local npcActionsRow = Instance.new("Frame")
	npcActionsRow.Size = UDim2.new(1, 0, 0, 26)
	npcActionsRow.BackgroundTransparency = 1
	npcActionsRow.LayoutOrder = 13
	npcActionsRow.Parent = optionsMenu

	local spawnNpcBtn = Instance.new("TextButton")
	spawnNpcBtn.Size = UDim2.new(0.58, -3, 1, 0)
	spawnNpcBtn.Position = UDim2.fromOffset(0, 0)
	spawnNpcBtn.BackgroundColor3 = PALETTE.ToggleOn
	spawnNpcBtn.Text = Localization.T("Npc_SpawnBtn")
	spawnNpcBtn.TextColor3 = PALETTE.TextMain
	spawnNpcBtn.Font = Enum.Font.GothamBold
	spawnNpcBtn.TextSize = 11
	spawnNpcBtn.AutoButtonColor = false
	spawnNpcBtn.Selectable = false
	spawnNpcBtn.Parent = npcActionsRow
	addCorner(spawnNpcBtn, 3)
	spawnNpcBtn.MouseButton1Click:Connect(function()
		local charId = npcOrder[npcCharIdx] or "Natsu"
		local choices = getNpcSkillChoices(charId)
		local picked = choices[npcSkillIdx]
		if picked and callbacks.SpawnTestNpc then
			callbacks.SpawnTestNpc(charId, picked.SlotIndex, picked.Awakened)
		end
	end)

	local clearNpcBtn = Instance.new("TextButton")
	clearNpcBtn.Size = UDim2.new(0.42, -3, 1, 0)
	clearNpcBtn.Position = UDim2.new(0.58, 3, 0, 0)
	clearNpcBtn.BackgroundColor3 = PALETTE.AlertRed
	clearNpcBtn.Text = Localization.T("Npc_ClearBtn")
	clearNpcBtn.TextColor3 = PALETTE.TextMain
	clearNpcBtn.Font = Enum.Font.GothamBold
	clearNpcBtn.TextSize = 11
	clearNpcBtn.AutoButtonColor = false
	clearNpcBtn.Selectable = false
	clearNpcBtn.Parent = npcActionsRow
	addCorner(clearNpcBtn, 3)
	clearNpcBtn.MouseButton1Click:Connect(function()
		if callbacks.ClearTestNpcs then
			callbacks.ClearTestNpcs()
		end
		clearNpcBtn.Text = Localization.T("Npc_ClearedBtn")
		task.delay(0.7, function()
			if clearNpcBtn.Parent then
				clearNpcBtn.Text = Localization.T("Npc_ClearBtn")
			end
		end)
	end)

	-- Seção de seleção de Servidor (Public Arena <-> Training Mode isolado 1P)
	local serverHeaderRow = Instance.new("Frame")
	serverHeaderRow.Size = UDim2.new(1, 0, 0, 18)
	serverHeaderRow.BackgroundTransparency = 1
	serverHeaderRow.LayoutOrder = 14
	serverHeaderRow.Parent = optionsMenu

	local serverHeaderLbl = Instance.new("TextLabel")
	serverHeaderLbl.Size = UDim2.new(0.46, 0, 1, 0)
	serverHeaderLbl.BackgroundTransparency = 1
	serverHeaderLbl.Text = Localization.T("Settings_ServerHeader")
	serverHeaderLbl.TextColor3 = PALETTE.TextDim
	serverHeaderLbl.Font = Enum.Font.GothamBold
	serverHeaderLbl.TextSize = 10
	serverHeaderLbl.TextXAlignment = Enum.TextXAlignment.Left
	serverHeaderLbl.Parent = serverHeaderRow

	local serverModeBadge = Instance.new("TextLabel")
	serverModeBadge.AnchorPoint = Vector2.new(1, 0.5)
	serverModeBadge.Position = UDim2.new(1, 0, 0.5, 0)
	serverModeBadge.Size = UDim2.fromOffset(116, 16)
	serverModeBadge.BackgroundColor3 = PALETTE.ToggleBlue
	serverModeBadge.BackgroundTransparency = 0.15
	serverModeBadge.Text = Localization.T("Settings_ModePublicBadge")
	serverModeBadge.TextColor3 = PALETTE.TextMain
	serverModeBadge.Font = Enum.Font.GothamBold
	serverModeBadge.TextSize = 9
	serverModeBadge.Parent = serverHeaderRow
	addCorner(serverModeBadge, 3)

	local switchServerBtn = Instance.new("TextButton")
	switchServerBtn.Size = UDim2.new(1, 0, 0, 28)
	switchServerBtn.BackgroundColor3 = PALETTE.ToggleOn
	switchServerBtn.Text = Localization.T("Settings_EnterTrainingBtn")
	switchServerBtn.TextColor3 = PALETTE.TextMain
	switchServerBtn.Font = Enum.Font.GothamBold
	switchServerBtn.TextSize = 11
	switchServerBtn.LayoutOrder = 15
	switchServerBtn.AutoButtonColor = false
	switchServerBtn.Selectable = false
	switchServerBtn.Parent = optionsMenu
	addCorner(switchServerBtn, 3)
	switchServerBtn.MouseButton1Click:Connect(function()
		if callbacks.SwitchServerMode then
			switchServerBtn.Text = Localization.T("Settings_TeleportingBtn")
			callbacks.SwitchServerMode()
			task.delay(1.2, function()
				if switchServerBtn.Parent then
					syncOptions()
				end
			end)
		end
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

	local selectedAnimeFilter: CharacterRegistry.AnimeId? = nil
	local selectedStyleFilter: CharacterRegistry.FightingStyleId? = nil

	type MasterySnapshot = {
		Level: number,
		XP: number,
		XPRequired: number,
		TotalXP: number,
		DamageDealt: number,
		Eliminations: number,
		Title: string,
	}

	local masteryCache: { [string]: MasterySnapshot } = {}
	local latestDailyStreak = 1

	local function getMasterySnapshot(charId: string): MasterySnapshot
		local existing = masteryCache[charId]
		if existing then
			return existing
		end
		local baseLvl = MasteryConfig.StartingLevel
		return {
			Level = baseLvl,
			XP = 0,
			XPRequired = MasteryConfig.GetRequiredXP(baseLvl),
			TotalXP = 0,
			DamageDealt = 0,
			Eliminations = 0,
			Title = MasteryConfig.GetTier(baseLvl).Title,
		}
	end

	local function createFilterPill(
		parent: Instance,
		order: number,
		labelText: string,
		isActive: boolean,
		accentColor: Color3,
		onClick: () -> ()
	)
		local pill = Instance.new("TextButton")
		pill.LayoutOrder = order
		pill.Size = UDim2.fromOffset(0, 22)
		pill.AutomaticSize = Enum.AutomaticSize.X
		pill.BackgroundColor3 = if isActive then PALETTE.RowBg:Lerp(accentColor, 0.30) else PALETTE.RowBg
		pill.Text = labelText
		pill.TextColor3 = if isActive then PALETTE.TextMain else PALETTE.TextDim
		pill.Font = if isActive then Enum.Font.GothamBold else Enum.Font.GothamMedium
		pill.TextSize = 10
		pill.AutoButtonColor = false
		pill.Selectable = false
		pill.Parent = parent
		addCorner(pill, 3)
		addOutline(
			pill,
			if isActive then accentColor else PALETTE.InkBorder,
			if isActive then 1.2 else 1,
			if isActive then 0.05 else 0.35
		)

		local pillPad = Instance.new("UIPadding")
		pillPad.PaddingLeft = UDim.new(0, 8)
		pillPad.PaddingRight = UDim.new(0, 8)
		pillPad.Parent = pill

		pill.MouseButton1Click:Connect(onClick)
	end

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
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 6)
		layout.Parent = charMenu

		local activeCharId = callbacks.GetCharacterId()
		local activeCfg = callbacks.GetConfig()
		local filteredIds = CharacterRegistry.Filter(selectedAnimeFilter, selectedStyleFilter)
		local totalCount = #CharacterRegistry.Order

		local headerRow = Instance.new("Frame")
		headerRow.LayoutOrder = 1
		headerRow.Size = UDim2.new(1, 0, 0, 20)
		headerRow.BackgroundTransparency = 1
		headerRow.Parent = charMenu

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -24, 1, 0)
		title.BackgroundTransparency = 1
		title.Text = if #filteredIds == totalCount
			then Localization.Format("CharMenu_TitleAll", nil, totalCount)
			else Localization.Format("CharMenu_TitleFiltered", nil, #filteredIds, totalCount)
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

		-- Filter: Fighting Style
		local styleLabel = Instance.new("TextLabel")
		styleLabel.LayoutOrder = 2
		styleLabel.Size = UDim2.new(1, 0, 0, 14)
		styleLabel.BackgroundTransparency = 1
		styleLabel.Text = Localization.GetClassificationCategory("FightingStyle")
		styleLabel.TextColor3 = PALETTE.TextDim
		styleLabel.Font = Enum.Font.GothamBold
		styleLabel.TextSize = 10
		styleLabel.TextXAlignment = Enum.TextXAlignment.Left
		styleLabel.Parent = charMenu

		local styleScroll = Instance.new("ScrollingFrame")
		styleScroll.LayoutOrder = 3
		styleScroll.Size = UDim2.new(1, 0, 0, 28)
		styleScroll.BackgroundTransparency = 1
		styleScroll.BorderSizePixel = 0
		styleScroll.ScrollBarThickness = 2
		styleScroll.ScrollBarImageColor3 = PALETTE.TextDim
		styleScroll.ScrollingDirection = Enum.ScrollingDirection.X
		styleScroll.CanvasSize = UDim2.fromOffset(0, 0)
		styleScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
		styleScroll.Parent = charMenu

		local stylePad = Instance.new("UIPadding")
		stylePad.PaddingTop = UDim.new(0, 2)
		stylePad.PaddingBottom = UDim.new(0, 2)
		stylePad.PaddingLeft = UDim.new(0, 2)
		stylePad.PaddingRight = UDim.new(0, 2)
		stylePad.Parent = styleScroll

		local styleRowLayout = Instance.new("UIListLayout")
		styleRowLayout.FillDirection = Enum.FillDirection.Horizontal
		styleRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		styleRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
		styleRowLayout.Padding = UDim.new(0, 5)
		styleRowLayout.Parent = styleScroll

		createFilterPill(styleScroll, 1, Localization.T("CharMenu_AllFilter"), selectedStyleFilter == nil, activeCfg.AccentColor, function()
			if selectedStyleFilter ~= nil then
				selectedStyleFilter = nil
				rebuildCharacterMenu()
			end
		end)
		for idxStyle, styleEntry in CharacterRegistry.GetAvailableFightingStyles() do
			local styleId = styleEntry.Id :: CharacterRegistry.FightingStyleId
			createFilterPill(
				styleScroll,
				idxStyle + 1,
				Localization.GetFightingStyleName(styleId),
				selectedStyleFilter == styleId,
				styleEntry.Color,
				function()
					selectedStyleFilter = if selectedStyleFilter == styleId then nil else styleId
					rebuildCharacterMenu()
				end
			)
		end

		-- Filter: Anime
		local animeLabel = Instance.new("TextLabel")
		animeLabel.LayoutOrder = 4
		animeLabel.Size = UDim2.new(1, 0, 0, 14)
		animeLabel.BackgroundTransparency = 1
		animeLabel.Text = Localization.GetClassificationCategory("Anime")
		animeLabel.TextColor3 = PALETTE.TextDim
		animeLabel.Font = Enum.Font.GothamBold
		animeLabel.TextSize = 10
		animeLabel.TextXAlignment = Enum.TextXAlignment.Left
		animeLabel.Parent = charMenu

		local animeScroll = Instance.new("ScrollingFrame")
		animeScroll.LayoutOrder = 5
		animeScroll.Size = UDim2.new(1, 0, 0, 28)
		animeScroll.BackgroundTransparency = 1
		animeScroll.BorderSizePixel = 0
		animeScroll.ScrollBarThickness = 2
		animeScroll.ScrollBarImageColor3 = PALETTE.TextDim
		animeScroll.ScrollingDirection = Enum.ScrollingDirection.X
		animeScroll.CanvasSize = UDim2.fromOffset(0, 0)
		animeScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
		animeScroll.Parent = charMenu

		local animePad = Instance.new("UIPadding")
		animePad.PaddingTop = UDim.new(0, 2)
		animePad.PaddingBottom = UDim.new(0, 2)
		animePad.PaddingLeft = UDim.new(0, 2)
		animePad.PaddingRight = UDim.new(0, 2)
		animePad.Parent = animeScroll

		local animeRowLayout = Instance.new("UIListLayout")
		animeRowLayout.FillDirection = Enum.FillDirection.Horizontal
		animeRowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		animeRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
		animeRowLayout.Padding = UDim.new(0, 5)
		animeRowLayout.Parent = animeScroll

		createFilterPill(animeScroll, 1, Localization.T("CharMenu_AllFilter"), selectedAnimeFilter == nil, activeCfg.AccentColor, function()
			if selectedAnimeFilter ~= nil then
				selectedAnimeFilter = nil
				rebuildCharacterMenu()
			end
		end)
		for idxAnime, animeEntry in CharacterRegistry.GetAvailableAnimes() do
			local animeId = animeEntry.Id :: CharacterRegistry.AnimeId
			createFilterPill(
				animeScroll,
				idxAnime + 1,
				animeEntry.ShortLabel,
				selectedAnimeFilter == animeId,
				animeEntry.Color,
				function()
					selectedAnimeFilter = if selectedAnimeFilter == animeId then nil else animeId
					rebuildCharacterMenu()
				end
			)
		end

		local tabsRow = Instance.new("Frame")
		tabsRow.LayoutOrder = 6
		tabsRow.Size = UDim2.new(1, 0, 0, 0)
		tabsRow.AutomaticSize = Enum.AutomaticSize.Y
		tabsRow.BackgroundTransparency = 1
		tabsRow.Parent = charMenu

		if #filteredIds == 0 then
			local emptyWrap = Instance.new("Frame")
			emptyWrap.Size = UDim2.new(1, 0, 0, 44)
			emptyWrap.BackgroundColor3 = PALETTE.RowBg
			emptyWrap.Parent = tabsRow
			addCorner(emptyWrap, 3)

			local emptyLbl = Instance.new("TextLabel")
			emptyLbl.Position = UDim2.fromOffset(8, 4)
			emptyLbl.Size = UDim2.new(1, -16, 0, 16)
			emptyLbl.BackgroundTransparency = 1
			emptyLbl.Text = Localization.T("CharMenu_Empty")
			emptyLbl.TextColor3 = PALETTE.TextDim
			emptyLbl.Font = Enum.Font.GothamMedium
			emptyLbl.TextSize = 10
			emptyLbl.Parent = emptyWrap

			local resetBtn = Instance.new("TextButton")
			resetBtn.AnchorPoint = Vector2.new(0.5, 1)
			resetBtn.Position = UDim2.new(0.5, 0, 1, -4)
			resetBtn.Size = UDim2.fromOffset(96, 18)
			resetBtn.BackgroundColor3 = PALETTE.RowBg:Lerp(activeCfg.AccentColor, 0.25)
			resetBtn.Text = Localization.T("CharMenu_ClearFilters")
			resetBtn.TextColor3 = PALETTE.TextMain
			resetBtn.Font = Enum.Font.GothamBold
			resetBtn.TextSize = 10
			resetBtn.AutoButtonColor = false
			resetBtn.Selectable = false
			resetBtn.Parent = emptyWrap
			addCorner(resetBtn, 3)
			resetBtn.MouseButton1Click:Connect(function()
				selectedAnimeFilter = nil
				selectedStyleFilter = nil
				rebuildCharacterMenu()
			end)
		else
			local tabGrid = Instance.new("UIGridLayout")
			tabGrid.CellSize = UDim2.fromOffset(102, 56)
			tabGrid.CellPadding = UDim2.fromOffset(6, 6)
			tabGrid.SortOrder = Enum.SortOrder.LayoutOrder
			tabGrid.Parent = tabsRow

			for idxChar, charId in filteredIds do
				local cfg = CharacterRegistry.Get(charId)
				local animeInfo = CharacterRegistry.GetAnimeInfo(charId)
				local styleInfo = CharacterRegistry.GetFightingStyleInfo(charId)
				local isSelected = (charId == activeCharId)

				local tabBtn = Instance.new("TextButton")
				tabBtn.LayoutOrder = idxChar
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
				cTitle.Size = UDim2.new(1, -12, 0, 16)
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
				cSub.Position = UDim2.fromOffset(6, 20)
				cSub.Size = UDim2.new(1, -12, 0, 13)
				cSub.BackgroundTransparency = 1
				cSub.Text = animeInfo.ShortLabel
				cSub.TextColor3 = if isSelected then cfg.AccentColor else PALETTE.TextDim
				cSub.Font = Enum.Font.GothamMedium
				cSub.TextSize = 9
				cSub.TextTruncate = Enum.TextTruncate.AtEnd
				cSub.TextXAlignment = Enum.TextXAlignment.Left
				cSub.Parent = tabBtn

				local styleBadge = Instance.new("TextLabel")
				styleBadge.Position = UDim2.fromOffset(6, 36)
				styleBadge.Size = UDim2.new(0, 0, 0, 15)
				styleBadge.AutomaticSize = Enum.AutomaticSize.X
				styleBadge.BackgroundColor3 = PALETTE.PanelBg:Lerp(styleInfo.Color, 0.22)
				styleBadge.Text = Localization.GetFightingStyleName(styleInfo.Id)
				styleBadge.TextColor3 = styleInfo.Color
				styleBadge.Font = Enum.Font.GothamBold
				styleBadge.TextSize = 9
				styleBadge.Parent = tabBtn
				addCorner(styleBadge, 3)

				local badgePad = Instance.new("UIPadding")
				badgePad.PaddingLeft = UDim.new(0, 5)
				badgePad.PaddingRight = UDim.new(0, 5)
				badgePad.Parent = styleBadge

				local charMastery = getMasterySnapshot(charId)
				local mTier = MasteryConfig.GetTier(charMastery.Level)

				local masteryBadge = Instance.new("TextLabel")
				masteryBadge.AnchorPoint = Vector2.new(1, 0)
				masteryBadge.Position = UDim2.new(1, -6, 0, 36)
				masteryBadge.Size = UDim2.new(0, 0, 0, 15)
				masteryBadge.AutomaticSize = Enum.AutomaticSize.X
				masteryBadge.BackgroundColor3 = PALETTE.PanelBg:Lerp(mTier.Color, 0.22)
				masteryBadge.Text = string.format("Mst. %d", charMastery.Level)
				masteryBadge.TextColor3 = mTier.Color
				masteryBadge.Font = Enum.Font.GothamBlack
				masteryBadge.TextSize = 9
				masteryBadge.Parent = tabBtn
				addCorner(masteryBadge, 3)

				local mBadgePad = Instance.new("UIPadding")
				mBadgePad.PaddingLeft = UDim.new(0, 5)
				mBadgePad.PaddingRight = UDim.new(0, 5)
				mBadgePad.Parent = masteryBadge

				tabBtn.MouseButton1Click:Connect(function()
					callbacks.SelectCharacter(charId)
					charMenu.Visible = false
				end)
			end
		end

		local activeAnimeInfo = CharacterRegistry.GetAnimeInfo(activeCharId)
		local activeStyleInfo = CharacterRegistry.GetFightingStyleInfo(activeCharId)
		local activeMastery = getMasterySnapshot(activeCharId)

		local activeMeta = Instance.new("TextLabel")
		activeMeta.LayoutOrder = 7
		activeMeta.Size = UDim2.new(1, 0, 0, 15)
		activeMeta.BackgroundTransparency = 1
		activeMeta.Text = string.format(
			"%s  •  %s  •  %s  •  %s",
			activeCfg.DisplayName,
			activeAnimeInfo.ShortLabel,
			Localization.GetFightingStyleName(activeStyleInfo.Id),
			Localization.Format("CharMenu_MasteryShort", nil, activeMastery.Level)
		)
		activeMeta.TextColor3 = activeCfg.AccentColor
		activeMeta.Font = Enum.Font.GothamBold
		activeMeta.TextSize = 10
		activeMeta.TextTruncate = Enum.TextTruncate.AtEnd
		activeMeta.TextXAlignment = Enum.TextXAlignment.Left
		activeMeta.Parent = charMenu

		local passiveLbl = Instance.new("TextLabel")
		passiveLbl.LayoutOrder = 8
		passiveLbl.Size = UDim2.new(1, 0, 0, 15)
		passiveLbl.BackgroundTransparency = 1
		passiveLbl.Text = Localization.Format("CharMenu_PassivePrefix", nil, CombatData.GetPassiveSummary(activeCharId, Localization.GetLanguage()))
		passiveLbl.TextColor3 = PALETTE.TextDim
		passiveLbl.Font = Enum.Font.GothamMedium
		passiveLbl.TextSize = 9
		passiveLbl.TextTruncate = Enum.TextTruncate.AtEnd
		passiveLbl.TextXAlignment = Enum.TextXAlignment.Left
		passiveLbl.Parent = charMenu

		for _, childBtn in tabsRow:GetChildren() do
			if childBtn:IsA("TextButton") then
				local cardIdx = childBtn.LayoutOrder
				local previewId = filteredIds[cardIdx]
				if previewId then
					childBtn.MouseEnter:Connect(function()
						local pCfg = CharacterRegistry.Get(previewId)
						local pAnime = CharacterRegistry.GetAnimeInfo(previewId)
						local pStyle = CharacterRegistry.GetFightingStyleInfo(previewId)
						local pMst = getMasterySnapshot(previewId)
						activeMeta.Text = string.format(
							"%s  •  %s  •  %s  •  %s",
							pCfg.DisplayName,
							pAnime.ShortLabel,
							Localization.GetFightingStyleName(pStyle.Id),
							Localization.Format("CharMenu_MasteryShort", nil, pMst.Level)
						)
						activeMeta.TextColor3 = pCfg.AccentColor
						passiveLbl.Text = Localization.Format("CharMenu_PassivePrefix", nil, CombatData.GetPassiveSummary(previewId, Localization.GetLanguage()))
					end)
					childBtn.MouseLeave:Connect(function()
						activeMeta.Text = string.format(
							"%s  •  %s  •  %s  •  %s",
							activeCfg.DisplayName,
							activeAnimeInfo.ShortLabel,
							Localization.GetFightingStyleName(activeStyleInfo.Id),
							Localization.Format("CharMenu_MasteryShort", nil, activeMastery.Level)
						)
						activeMeta.TextColor3 = activeCfg.AccentColor
						passiveLbl.Text = Localization.Format("CharMenu_PassivePrefix", nil, CombatData.GetPassiveSummary(activeCharId, Localization.GetLanguage()))
					end)
				end
			end
		end

		local variantRow = Instance.new("Frame")
		variantRow.LayoutOrder = 9
		variantRow.Size = UDim2.new(1, 0, 0, 24)
		variantRow.BackgroundColor3 = PALETTE.RowBg
		variantRow.BorderSizePixel = 0
		variantRow.Parent = charMenu
		addCorner(variantRow, 3)

		local variantLbl = Instance.new("TextLabel")
		variantLbl.Position = UDim2.fromOffset(8, 0)
		variantLbl.Size = UDim2.new(1, -82, 1, 0)
		variantLbl.BackgroundTransparency = 1
		variantLbl.Text = if activeMastery.Level >= 10
			then Localization.T("CharMenu_MasteryVariantBtn")
			else Localization.T("CharMenu_MasteryVariantLocked")
		variantLbl.TextColor3 = if activeMastery.Level >= 10 then PALETTE.AlertGold else PALETTE.TextDim
		variantLbl.Font = Enum.Font.GothamBold
		variantLbl.TextSize = 10
		variantLbl.TextXAlignment = Enum.TextXAlignment.Left
		variantLbl.Parent = variantRow

		local variantBtn = Instance.new("TextButton")
		variantBtn.AnchorPoint = Vector2.new(1, 0.5)
		variantBtn.Position = UDim2.new(1, -5, 0.5, 0)
		variantBtn.Size = UDim2.fromOffset(64, 18)
		local unlockedVar = activeMastery.Level >= 10
		local isVarOn = unlockedVar and (callbacks.GetStates().MasteryVariant == true)
		variantBtn.BackgroundColor3 = if not unlockedVar
			then PALETTE.SlotBg
			elseif isVarOn then PALETTE.ToggleOn
			else PALETTE.ToggleOff
		variantBtn.Text = if not unlockedVar
			then "Mst. 10"
			elseif isVarOn then Localization.T("Settings_On")
			else Localization.T("Settings_Off")
		variantBtn.TextColor3 = if unlockedVar then PALETTE.TextMain else PALETTE.TextDim
		variantBtn.Font = Enum.Font.GothamBold
		variantBtn.TextSize = 9
		variantBtn.AutoButtonColor = false
		variantBtn.Selectable = false
		variantBtn.Parent = variantRow
		addCorner(variantBtn, 3)

		variantBtn.MouseButton1Click:Connect(function()
			if activeMastery.Level < 10 or not callbacks.ToggleMasteryVariant then
				return
			end
			local nextOn = callbacks.ToggleMasteryVariant()
			variantBtn.BackgroundColor3 = if nextOn then PALETTE.ToggleOn else PALETTE.ToggleOff
			variantBtn.Text = if nextOn then Localization.T("Settings_On") else Localization.T("Settings_Off")
		end)
	end

	-- Eventos dos botões do canto superior esquerdo
	local questMenu = Instance.new("Frame")
	questMenu.Name = "ProgressionPopover"
	questMenu.AnchorPoint = Vector2.new(0, 0)
	questMenu.Position = UDim2.fromOffset(14, 102)
	questMenu.Size = UDim2.fromOffset(312, 0)
	questMenu.AutomaticSize = Enum.AutomaticSize.Y
	questMenu.BackgroundColor3 = PALETTE.PanelBg
	questMenu.BackgroundTransparency = 0.06
	questMenu.Visible = false
	questMenu.ZIndex = 22
	questMenu.Parent = screenGui
	addCorner(questMenu, 4)
	addOutline(questMenu, PALETTE.MenuBorder, 1.5, 0)

	local questPad = Instance.new("UIPadding")
	questPad.PaddingTop = UDim.new(0, 10)
	questPad.PaddingBottom = UDim.new(0, 10)
	questPad.PaddingLeft = UDim.new(0, 10)
	questPad.PaddingRight = UDim.new(0, 10)
	questPad.Parent = questMenu

	local questLayout = Instance.new("UIListLayout")
	questLayout.FillDirection = Enum.FillDirection.Vertical
	questLayout.SortOrder = Enum.SortOrder.LayoutOrder
	questLayout.Padding = UDim.new(0, 6)
	questLayout.Parent = questMenu

	local qHeader = Instance.new("Frame")
	qHeader.Size = UDim2.new(1, 0, 0, 20)
	qHeader.BackgroundTransparency = 1
	qHeader.LayoutOrder = 1
	qHeader.Parent = questMenu

	local qHeaderTitle = Instance.new("TextLabel")
	qHeaderTitle.Size = UDim2.new(1, -24, 1, 0)
	qHeaderTitle.BackgroundTransparency = 1
	qHeaderTitle.Text = Localization.T("QuestMenu_Title")
	qHeaderTitle.TextColor3 = PALETTE.TextMain
	qHeaderTitle.Font = Enum.Font.GothamBlack
	qHeaderTitle.TextSize = 13
	qHeaderTitle.TextXAlignment = Enum.TextXAlignment.Left
	qHeaderTitle.Parent = qHeader

	local qClose = Instance.new("TextButton")
	qClose.AnchorPoint = Vector2.new(1, 0.5)
	qClose.Position = UDim2.new(1, 0, 0.5, 0)
	qClose.Size = UDim2.fromOffset(20, 20)
	qClose.BackgroundColor3 = PALETTE.RowBg
	qClose.Text = "X"
	qClose.TextColor3 = PALETTE.TextDim
	qClose.Font = Enum.Font.GothamBold
	qClose.TextSize = 11
	qClose.AutoButtonColor = false
	qClose.Selectable = false
	qClose.Parent = qHeader
	addCorner(qClose, 3)
	qClose.MouseButton1Click:Connect(function()
		questMenu.Visible = false
	end)

	local rankSummaryBox = Instance.new("Frame")
	rankSummaryBox.Size = UDim2.new(1, 0, 0, 60)
	rankSummaryBox.BackgroundColor3 = PALETTE.RowBg
	rankSummaryBox.BorderSizePixel = 0
	rankSummaryBox.LayoutOrder = 2
	rankSummaryBox.Parent = questMenu
	addCorner(rankSummaryBox, 4)

	local rankSummaryTitle = Instance.new("TextLabel")
	rankSummaryTitle.Position = UDim2.fromOffset(8, 5)
	rankSummaryTitle.Size = UDim2.new(1, -110, 0, 16)
	rankSummaryTitle.BackgroundTransparency = 1
	rankSummaryTitle.Text = Localization.Format("QuestMenu_SummaryTitle", nil, CharacterRegistry.Get("Natsu").DisplayName, 1)
	rankSummaryTitle.TextColor3 = PALETTE.AlertGold
	rankSummaryTitle.Font = Enum.Font.GothamBlack
	rankSummaryTitle.TextSize = 12
	rankSummaryTitle.TextTruncate = Enum.TextTruncate.AtEnd
	rankSummaryTitle.TextXAlignment = Enum.TextXAlignment.Left
	rankSummaryTitle.Parent = rankSummaryBox

	local dailySummarySub = Instance.new("TextLabel")
	dailySummarySub.AnchorPoint = Vector2.new(1, 0)
	dailySummarySub.Position = UDim2.new(1, -8, 0, 5)
	dailySummarySub.Size = UDim2.fromOffset(96, 16)
	dailySummarySub.BackgroundTransparency = 1
	dailySummarySub.Text = Localization.T("QuestMenu_DailyOne")
	dailySummarySub.TextColor3 = PALETTE.TextDim
	dailySummarySub.Font = Enum.Font.GothamBold
	dailySummarySub.TextSize = 10
	dailySummarySub.TextXAlignment = Enum.TextXAlignment.Right
	dailySummarySub.Parent = rankSummaryBox

	local activeStatsLabel = Instance.new("TextLabel")
	activeStatsLabel.Position = UDim2.fromOffset(8, 22)
	activeStatsLabel.Size = UDim2.new(1, -16, 0, 14)
	activeStatsLabel.BackgroundTransparency = 1
	activeStatsLabel.Text = Localization.Format("QuestMenu_ActiveStats", nil, Localization.GetMasteryTierTitle(1), 0, 0)
	activeStatsLabel.TextColor3 = PALETTE.TextDim
	activeStatsLabel.Font = Enum.Font.GothamMedium
	activeStatsLabel.TextSize = 9
	activeStatsLabel.TextTruncate = Enum.TextTruncate.AtEnd
	activeStatsLabel.TextXAlignment = Enum.TextXAlignment.Left
	activeStatsLabel.Parent = rankSummaryBox

	local xpBarBg = Instance.new("Frame")
	xpBarBg.Position = UDim2.fromOffset(8, 39)
	xpBarBg.Size = UDim2.new(1, -16, 0, 13)
	xpBarBg.BackgroundColor3 = PALETTE.SlotBg
	xpBarBg.ClipsDescendants = true
	xpBarBg.Parent = rankSummaryBox
	addCorner(xpBarBg, 3)

	local xpBarFill = Instance.new("Frame")
	xpBarFill.Size = UDim2.fromScale(0, 1)
	xpBarFill.BackgroundColor3 = PALETTE.ToggleBlue
	xpBarFill.BorderSizePixel = 0
	xpBarFill.Parent = xpBarBg

	local xpBarText = Instance.new("TextLabel")
	xpBarText.Size = UDim2.fromScale(1, 1)
	xpBarText.BackgroundTransparency = 1
	xpBarText.Text = Localization.Format("QuestMenu_XPBar", nil, 0, 100)
	xpBarText.TextColor3 = PALETTE.TextMain
	xpBarText.Font = Enum.Font.GothamBold
	xpBarText.TextSize = 9
	xpBarText.ZIndex = 24
	xpBarText.Parent = xpBarBg

	local rosterHeader = Instance.new("TextLabel")
	rosterHeader.LayoutOrder = 3
	rosterHeader.Size = UDim2.new(1, 0, 0, 14)
	rosterHeader.BackgroundTransparency = 1
	rosterHeader.Text = Localization.T("QuestMenu_RosterHeader")
	rosterHeader.TextColor3 = PALETTE.TextDim
	rosterHeader.Font = Enum.Font.GothamBold
	rosterHeader.TextSize = 10
	rosterHeader.TextXAlignment = Enum.TextXAlignment.Left
	rosterHeader.Parent = questMenu

	local rosterScroll = Instance.new("ScrollingFrame")
	rosterScroll.LayoutOrder = 4
	rosterScroll.Size = UDim2.new(1, 0, 0, 118)
	rosterScroll.BackgroundTransparency = 1
	rosterScroll.BorderSizePixel = 0
	rosterScroll.ScrollBarThickness = 3
	rosterScroll.ScrollBarImageColor3 = PALETTE.TextDim
	rosterScroll.CanvasSize = UDim2.fromOffset(0, 0)
	rosterScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rosterScroll.Parent = questMenu

	local rosterListLayout = Instance.new("UIListLayout")
	rosterListLayout.FillDirection = Enum.FillDirection.Vertical
	rosterListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rosterListLayout.Padding = UDim.new(0, 4)
	rosterListLayout.Parent = rosterScroll

	type RosterMasteryRowUI = {
		Row: Frame,
		Stroke: UIStroke,
		NameLabel: TextLabel,
		LevelLabel: TextLabel,
		Fill: Frame,
	}
	local rosterRows: { [string]: RosterMasteryRowUI } = {}
	for idxChar, charId in CharacterRegistry.Order do
		local cfg = CharacterRegistry.Get(charId)
		local styleInfo = CharacterRegistry.GetFightingStyleInfo(charId)

		local rRow = Instance.new("Frame")
		rRow.LayoutOrder = idxChar
		rRow.Size = UDim2.new(1, -6, 0, 26)
		rRow.BackgroundColor3 = PALETTE.RowBg
		rRow.BorderSizePixel = 0
		rRow.Parent = rosterScroll
		addCorner(rRow, 3)
		local rStroke = addOutline(rRow, PALETTE.InkBorder, 1, 0.35)

		local accentBar = Instance.new("Frame")
		accentBar.Size = UDim2.new(0, 3, 1, 0)
		accentBar.BackgroundColor3 = cfg.AccentColor
		accentBar.BorderSizePixel = 0
		accentBar.Parent = rRow

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Position = UDim2.fromOffset(8, 2)
		nameLbl.Size = UDim2.new(0.56, -8, 0, 16)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Text = string.format("%s (%s)", cfg.DisplayName, Localization.GetFightingStyleName(styleInfo.Id))
		nameLbl.TextColor3 = PALETTE.TextMain
		nameLbl.Font = Enum.Font.GothamBold
		nameLbl.TextSize = 10
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Parent = rRow

		local lvlLbl = Instance.new("TextLabel")
		lvlLbl.AnchorPoint = Vector2.new(1, 0)
		lvlLbl.Position = UDim2.new(1, -7, 0, 2)
		lvlLbl.Size = UDim2.new(0.42, 0, 0, 16)
		lvlLbl.BackgroundTransparency = 1
		lvlLbl.Text = Localization.Format("QuestMenu_RowLevel", nil, 1, Localization.GetMasteryTierTitle(1))
		lvlLbl.TextColor3 = MasteryConfig.GetTier(1).Color
		lvlLbl.Font = Enum.Font.GothamBlack
		lvlLbl.TextSize = 9
		lvlLbl.TextTruncate = Enum.TextTruncate.AtEnd
		lvlLbl.TextXAlignment = Enum.TextXAlignment.Right
		lvlLbl.Parent = rRow

		local barBg = Instance.new("Frame")
		barBg.Position = UDim2.fromOffset(8, 20)
		barBg.Size = UDim2.new(1, -14, 0, 3)
		barBg.BackgroundColor3 = PALETTE.SlotBg
		barBg.ClipsDescendants = true
		barBg.Parent = rRow
		addCorner(barBg, 2)

		local barFill = Instance.new("Frame")
		barFill.Size = UDim2.fromScale(0, 1)
		barFill.BackgroundColor3 = cfg.AccentColor
		barFill.BorderSizePixel = 0
		barFill.Parent = barBg

		rosterRows[charId] = {
			Row = rRow,
			Stroke = rStroke,
			NameLabel = nameLbl,
			LevelLabel = lvlLbl,
			Fill = barFill,
		}
	end

	local dailyHeader = Instance.new("TextLabel")
	dailyHeader.LayoutOrder = 5
	dailyHeader.Size = UDim2.new(1, 0, 0, 14)
	dailyHeader.BackgroundTransparency = 1
	dailyHeader.Text = Localization.T("QuestMenu_DailyHeader")
	dailyHeader.TextColor3 = PALETTE.TextDim
	dailyHeader.Font = Enum.Font.GothamBold
	dailyHeader.TextSize = 10
	dailyHeader.TextXAlignment = Enum.TextXAlignment.Left
	dailyHeader.Parent = questMenu

	type QuestRowUI = {
		Row: Frame,
		Title: TextLabel,
		Status: TextLabel,
		Fill: Frame,
	}
	local questRows: { QuestRowUI } = {}
	for qIdx = 1, 3 do
		local qRow = Instance.new("Frame")
		qRow.Size = UDim2.new(1, 0, 0, 38)
		qRow.BackgroundColor3 = PALETTE.RowBg
		qRow.BorderSizePixel = 0
		qRow.LayoutOrder = 5 + qIdx
		qRow.Parent = questMenu
		addCorner(qRow, 4)

		local qTitle = Instance.new("TextLabel")
		qTitle.Position = UDim2.fromOffset(8, 4)
		qTitle.Size = UDim2.new(1, -92, 0, 15)
		qTitle.BackgroundTransparency = 1
		qTitle.Text = Localization.T("QuestMenu_DefaultQuest")
		qTitle.TextColor3 = PALETTE.TextMain
		qTitle.Font = Enum.Font.GothamBold
		qTitle.TextSize = 10
		qTitle.TextTruncate = Enum.TextTruncate.AtEnd
		qTitle.TextXAlignment = Enum.TextXAlignment.Left
		qTitle.Parent = qRow

		local qStatus = Instance.new("TextLabel")
		qStatus.AnchorPoint = Vector2.new(1, 0)
		qStatus.Position = UDim2.new(1, -8, 0, 4)
		qStatus.Size = UDim2.fromOffset(80, 15)
		qStatus.BackgroundTransparency = 1
		qStatus.Text = "0/1"
		qStatus.TextColor3 = PALETTE.AlertGold
		qStatus.Font = Enum.Font.GothamBlack
		qStatus.TextSize = 9
		qStatus.TextXAlignment = Enum.TextXAlignment.Right
		qStatus.Parent = qRow

		local qBg = Instance.new("Frame")
		qBg.Position = UDim2.fromOffset(8, 23)
		qBg.Size = UDim2.new(1, -16, 0, 8)
		qBg.BackgroundColor3 = PALETTE.SlotBg
		qBg.ClipsDescendants = true
		qBg.Parent = qRow
		addCorner(qBg, 3)

		local qFill = Instance.new("Frame")
		qFill.Size = UDim2.fromScale(0, 1)
		qFill.BackgroundColor3 = PALETTE.ToggleOn
		qFill.BorderSizePixel = 0
		qFill.Parent = qBg

		questRows[qIdx] = {
			Row = qRow,
			Title = qTitle,
			Status = qStatus,
			Fill = qFill,
		}
	end

	local lastQuestsCache: { any } = {}

	local function renderQuestRows()
		for idx = 1, 3 do
			local q = lastQuestsCache[idx]
			local ui = questRows[idx]
			if q and ui then
				local qId = if typeof(q.Id) == "string" then q.Id else nil
				ui.Title.Text = if qId
					then Localization.GetQuestTitle(qId, tostring(q.Title or Localization.T("QuestMenu_DefaultQuest")))
					else tostring(q.Title or Localization.T("QuestMenu_DefaultQuest"))
				local goal = math.max(1, tonumber(q.Goal) or 1)
				local prog = math.clamp(tonumber(q.Progress) or 0, 0, goal)
				local done = q.Completed == true
				ui.Fill.Size = UDim2.fromScale(if done then 1 else (prog / goal), 1)
				ui.Fill.BackgroundColor3 = if done then PALETTE.ToggleOn else PALETTE.ToggleBlue
				ui.Status.Text = if done
					then Localization.T("QuestMenu_Completed")
					else Localization.Format("QuestMenu_Progress", nil, prog, goal, tonumber(q.XPReward) or 50)
				ui.Status.TextColor3 = if done then PALETTE.ToggleOn else PALETTE.AlertGold
			end
		end
	end

	local function refreshMasteryPanelVisuals()
		local activeId = callbacks.GetCharacterId()
		local activeCfg = callbacks.GetConfig()
		local snap = getMasterySnapshot(activeId)
		local tier = MasteryConfig.GetTier(snap.Level)
		local tierTitle = Localization.GetMasteryTierTitle(snap.Level)

		rankTagLabel.Text = Localization.Format("QuestMenu_MasteryTag", nil, snap.Level, tierTitle)
		rankTagLabel.TextColor3 = tier.Color

		rankSummaryTitle.Text = Localization.Format("QuestMenu_SummaryTitle", nil, activeCfg.DisplayName, snap.Level)
		rankSummaryTitle.TextColor3 = tier.Color
		dailySummarySub.Text = if latestDailyStreak == 1
			then Localization.T("QuestMenu_DailyOne")
			else Localization.Format("QuestMenu_DailyMany", nil, latestDailyStreak)
		activeStatsLabel.Text = Localization.Format("QuestMenu_ActiveStats", nil, tierTitle, snap.Eliminations, snap.DamageDealt)
		xpBarFill.BackgroundColor3 = activeCfg.AccentColor
		xpBarFill.Size = UDim2.fromScale(math.clamp(snap.XP / math.max(1, snap.XPRequired), 0, 1), 1)
		xpBarText.Text = Localization.Format("QuestMenu_XPBar", nil, snap.XP, snap.XPRequired)

		for _, charId in CharacterRegistry.Order do
			local ui = rosterRows[charId]
			if ui then
				local cfg = CharacterRegistry.Get(charId)
				local styleInfo = CharacterRegistry.GetFightingStyleInfo(charId)
				local s = getMasterySnapshot(charId)
				local rowTier = MasteryConfig.GetTier(s.Level)
				local rowTierTitle = Localization.GetMasteryTierTitle(s.Level)
				local isCur = (charId == activeId)

				ui.Row.BackgroundColor3 = if isCur then PALETTE.RowBg:Lerp(cfg.AccentColor, 0.16) else PALETTE.RowBg
				ui.Stroke.Color = if isCur then cfg.AccentColor else PALETTE.InkBorder
				ui.Stroke.Transparency = if isCur then 0.1 else 0.35
				ui.NameLabel.Text = string.format("%s (%s)", cfg.DisplayName, Localization.GetFightingStyleName(styleInfo.Id))
				ui.NameLabel.TextColor3 = if isCur then PALETTE.TextMain else PALETTE.TextDim
				ui.LevelLabel.Text = Localization.Format("QuestMenu_RowLevel", nil, s.Level, rowTierTitle)
				ui.LevelLabel.TextColor3 = rowTier.Color
				ui.Fill.Size = UDim2.fromScale(math.clamp(s.XP / math.max(1, s.XPRequired), 0, 1), 1)
			end
		end
		renderQuestRows()
	end

	questsBtn.MouseEnter:Connect(function()
		tweenProp(questsBtn, 0.1, { BackgroundColor3 = PALETTE.SlotHover })
	end)
	questsBtn.MouseLeave:Connect(function()
		tweenProp(questsBtn, 0.12, { BackgroundColor3 = PALETTE.SlotBg })
	end)
	questsBtn.MouseButton1Click:Connect(function()
		optionsMenu.Visible = false
		charMenu.Visible = false
		refreshMasteryPanelVisuals()
		questMenu.Visible = not questMenu.Visible
	end)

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
		questMenu.Visible = false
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
		questMenu.Visible = false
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

		setBtnState(
			sprintStateBtn,
			st.SprintToggleMode,
			Localization.T("Settings_SprintToggle"),
			Localization.T("Settings_SprintHold"),
			PALETTE.ToggleBlue
		)
		setBtnState(shiftStateBtn, st.ShiftLock, Localization.T("Settings_On"), Localization.T("Settings_Off"), PALETTE.ToggleOn)
		setBtnState(dmgStateBtn, st.DamageNumbers, Localization.T("Settings_On"), Localization.T("Settings_Off"), PALETTE.ToggleOn)
		setBtnState(controlsStateBtn, showControlsText, Localization.T("Settings_On"), Localization.T("Settings_Off"), PALETTE.ToggleOn)
		setBtnState(fpsStateBtn, st.PerformanceMode, Localization.T("Settings_On"), Localization.T("Settings_Off"), PALETTE.ToggleBlue)

		local isTraining = st.IsTrainingMode == true
		cdRow.Visible = isTraining
		hbRow.Visible = isTraining
		npcHeader.Visible = isTraining
		npcCharRow.Visible = isTraining
		npcSkillRow.Visible = isTraining
		npcActionsRow.Visible = isTraining

		if isTraining then
			setBtnState(cdStateBtn, st.NoCooldowns, Localization.T("Settings_On"), Localization.T("Settings_Off"), PALETTE.ToggleOn)
			setBtnState(hbStateBtn, st.ShowHitboxes, Localization.T("Settings_On"), Localization.T("Settings_Off"), PALETTE.AlertRed)
			serverModeBadge.Text = Localization.T("Settings_ModeTrainingBadge")
			serverModeBadge.BackgroundColor3 = PALETTE.ToggleOn
			switchServerBtn.Text = Localization.T("Settings_ReturnPublicBtn")
			switchServerBtn.BackgroundColor3 = PALETTE.ToggleBlue
		else
			serverModeBadge.Text = Localization.T("Settings_ModePublicBadge")
			serverModeBadge.BackgroundColor3 = PALETTE.ToggleBlue
			switchServerBtn.Text = Localization.T("Settings_EnterTrainingBtn")
			switchServerBtn.BackgroundColor3 = PALETTE.ToggleOn
		end
	end

	local function renderUtilityStateNow()
		local cfg = callbacks.GetConfig()
		local isAwk = if callbacks.IsAwakened then callbacks.IsAwakened() else false
		local util = CharacterRegistry.ResolveUtility(cfg, isAwk)
		if not util then
			utilitySlotRefs.Button.Visible = false
			return
		end
		local maxC = math.max(1, utilityState.MaxCharges)
		local now = os.clock()
		local avail = 0
		local minLeft = math.huge
		for i = 1, maxC do
			local left = math.max(0, (utilityState.ReadyAt[i] or 0) - now)
			if left <= 0.02 then
				avail += 1
			elseif left < minLeft then
				minLeft = left
			end
		end

		if utilitySlotRefs.ChargesLabel then
			utilitySlotRefs.ChargesLabel.Visible = maxC > 1
			utilitySlotRefs.ChargesLabel.Text = string.format("%d/%d", avail, maxC)
			utilitySlotRefs.ChargesLabel.TextColor3 = if avail > 0 then PALETTE.AlertGold else PALETTE.AlertRed
		end
		if utilitySlotRefs.RechargeLabel then
			if avail > 0 and avail < maxC and minLeft < math.huge then
				utilitySlotRefs.RechargeLabel.Visible = true
				utilitySlotRefs.RechargeLabel.Text = string.format("%.1fs", minLeft)
			else
				utilitySlotRefs.RechargeLabel.Visible = false
			end
		end

		if avail == 0 and minLeft < math.huge then
			utilitySlotRefs.CooldownVeil.Visible = true
			utilitySlotRefs.CooldownFill.Size = UDim2.fromScale(math.clamp(minLeft / math.max(0.1, utilityState.Cooldown), 0, 1), 1)
			utilitySlotRefs.CooldownText.Text = string.format("%.1fs", minLeft)
			utilitySlotRefs.NameLabel.TextTransparency = 0.45
			utilitySlotRefs.AccentLine.BackgroundTransparency = 0.7
		else
			utilitySlotRefs.CooldownVeil.Visible = false
			utilitySlotRefs.NameLabel.TextTransparency = 0
			utilitySlotRefs.AccentLine.BackgroundTransparency = 0
		end
	end

	local function syncUtilityState(utilityId: string?, maxCharges: number, cooldown: number, remDurations: { number })
		utilityState.Token += 1
		local myToken = utilityState.Token
		local safeMax = math.max(1, maxCharges)
		utilityState.UtilityId = utilityId
		utilityState.MaxCharges = safeMax
		utilityState.Cooldown = math.max(0.1, cooldown)
		utilityState.ReadyAt = {}
		local now = os.clock()
		local anyCooling = false
		for i = 1, safeMax do
			local rem = math.max(0, remDurations[i] or 0)
			utilityState.ReadyAt[i] = now + rem
			if rem > 0.02 then
				anyCooling = true
			end
		end
		renderUtilityStateNow()

		if anyCooling then
			task.spawn(function()
				while utilityState.Token == myToken do
					renderUtilityStateNow()
					local curNow = os.clock()
					local stillAny = false
					for i = 1, utilityState.MaxCharges do
						if (utilityState.ReadyAt[i] or 0) - curNow > 0.02 then
							stillAny = true
							break
						end
					end
					if not stillAny then
						break
					end
					task.wait(0.04)
				end
				if utilityState.Token == myToken then
					renderUtilityStateNow()
				end
			end)
		end
	end

	local function clearCooldowns()
		for i = 1, 5 do
			local refs = skillSlots[i]
			skillCooldownEnd[i] = 0
			if refs then
				refs.Token += 1
				refs.CooldownVeil.Visible = false
				refs.NameLabel.TextTransparency = 0
				refs.AccentLine.BackgroundTransparency = 0
			end
		end

		local cfg = callbacks.GetConfig()
		local isAwk = if callbacks.IsAwakened then callbacks.IsAwakened() else false
		local util = CharacterRegistry.ResolveUtility(cfg, isAwk)
		if util then
			syncUtilityState(util.Id, util.MaxCharges or 1, util.Cooldown, {})
		else
			utilityState.Token += 1
			utilityState.UtilityId = nil
			utilityState.ReadyAt = { 0 }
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

	local lastRefreshedKey = ""
	local slotOverrideLabels: { [number]: string } = {}

	local function refreshCharacter()
		local cfg = callbacks.GetConfig()
		local accent = cfg.AccentColor :: Color3
		local isAwk = if callbacks.IsAwakened then callbacks.IsAwakened() else false
		local charKey = tostring(cfg.Id)
		local skills = CharacterRegistry.ResolveSkills(cfg, isAwk)
		local util = CharacterRegistry.ResolveUtility(cfg, isAwk)

		fightersAccent.BackgroundColor3 = accent
		awakenFill.BackgroundColor3 = accent
		awakenNameLabel.Text = "[G] " .. Localization.GetAwakeningName(cfg.Id, cfg.AwakeningName)

		if lastRefreshedKey ~= charKey then
			lastRefreshedKey = charKey
			table.clear(slotOverrideLabels)
			clearCooldowns()
		end
		for i = 1, 5 do
			local refs = skillSlots[i]
			local skill = skills[i]
			if refs then
				local overrideText = slotOverrideLabels[i]
				local slotColor = if overrideText then PALETTE.AlertGold else accent
				refs.AccentLine.BackgroundColor3 = slotColor
				refs.KeyLabel.TextColor3 = slotColor
				refs.NameLabel.Text = overrideText
					or (if skill then Localization.GetSkillName(skill.Id, isAwk, skill.Name) else "-")
				if i == 5 then
					refs.Button.Visible = skill ~= nil
				end
			end
		end

		if util then
			utilitySlotRefs.AccentLine.BackgroundColor3 = accent
			utilitySlotRefs.KeyLabel.TextColor3 = accent
			utilitySlotRefs.NameLabel.Text = Localization.GetSkillName(util.Id, isAwk, util.Name)
			utilitySlotRefs.Button.Visible = true
			if utilityState.UtilityId ~= util.Id then
				syncUtilityState(util.Id, util.MaxCharges or 1, util.Cooldown, {})
			else
				renderUtilityStateNow()
			end
		else
			utilitySlotRefs.Button.Visible = false
		end
		secondarySkillBar.Visible = (skills[5] ~= nil) or (util ~= nil)

		syncOptions()
		refreshMasteryPanelVisuals()
		if hoveredSlot or hoveredUtility then
			updateTooltip(hoveredSlot, hoveredUtility)
		end
		if charMenu.Visible then
			rebuildCharacterMenu()
		end
	end

	local function pulseSlotButton(refs: SkillSlotRefs?)
		if not refs then
			return
		end
		refs.Scale.Scale = 0.95
		tweenProp(refs.Scale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end

	local function pulseSkill(slotIndex: number)
		pulseSlotButton(skillSlots[slotIndex])
	end

	local function pulseUtility()
		pulseSlotButton(utilitySlotRefs)
	end

	local function showBlackFlashPrompt(duration: number)
		bfBannerToken += 1
		local myToken = bfBannerToken
		bfBanner.Visible = true
		bfBanner.Text = Localization.T("BlackFlash_Prompt")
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
		bfBanner.Text = Localization.T("BlackFlash_CritArmed")
		bfBanner.TextColor3 = PALETTE.AlertGold
		bfScale.Scale = 1.12
		tweenProp(bfScale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

		task.delay(0.5, function()
			if bfBannerToken == myToken then
				bfBanner.Visible = false
			end
		end)
	end

	local function resolveComboTierVisuals(hits: number): (Color3, Color3)
		if hits >= 15 then
			return Color3.fromRGB(224, 132, 255), Color3.fromRGB(255, 206, 68)
		elseif hits >= 10 then
			return Color3.fromRGB(255, 68, 72), PALETTE.InkBorder
		elseif hits >= 5 then
			return Color3.fromRGB(255, 162, 52), PALETTE.InkBorder
		end
		return Color3.fromRGB(244, 246, 252), PALETTE.InkBorder
	end

	local function registerComboHit(damage: number, _accentOverride: Color3?)
		comboToken += 1
		local myToken = comboToken
		if comboCount == 0 then
			comboStartClock = os.clock()
		end
		comboCount += 1
		comboDamage += math.max(0, damage)
		if comboCount > sessionBestCombo then
			sessionBestCombo = comboCount
		end

		if comboCount >= 2 then
			local mainCol, strokeCol = resolveComboTierVisuals(comboCount)
			comboFrame.Visible = true
			comboCountLabel.TextTransparency = 0
			comboCountLabel.TextStrokeTransparency = 0.16
			comboCountLabel.TextColor3 = mainCol
			comboCountLabel.TextStrokeColor3 = strokeCol
			comboCountLabel.Text = Localization.Format("Combo_MultiHits", nil, comboCount)

			comboDmgLabel.TextTransparency = 0
			comboDmgLabel.TextStrokeTransparency = 0.24
			comboDmgLabel.Text = Localization.Format("Combo_Damage", nil, math.round(comboDamage))

			if ServerModeConfig.IsTrainingMode(Workspace) then
				local elapsed = math.max(0.25, os.clock() - comboStartClock)
				local dps = comboDamage / elapsed
				comboTrainingLabel.Visible = true
				comboTrainingLabel.TextTransparency = 0
				comboTrainingLabel.TextStrokeTransparency = 0.24
				comboTrainingLabel.Text = Localization.Format("Combo_TrainingDPS", nil, dps, sessionBestCombo)
			else
				comboTrainingLabel.Visible = false
			end

			comboScale.Scale = 1.18
			tweenProp(comboScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

			task.delay(2.25, function()
				if comboToken == myToken and comboFrame.Visible then
					tweenProp(comboCountLabel, 0.25, { TextTransparency = 1, TextStrokeTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
					tweenProp(comboDmgLabel, 0.25, { TextTransparency = 1, TextStrokeTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
					tweenProp(comboTrainingLabel, 0.25, { TextTransparency = 1, TextStrokeTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				end
			end)
		else
			comboFrame.Visible = false
		end

		task.delay(2.50, function()
			if comboToken == myToken then
				comboCount = 0
				comboDamage = 0
				comboStartClock = 0
				comboFrame.Visible = false
			end
		end)
	end

	local lastHpRatio = 1.0
	local toastToken = 0
	local cutInToken = 0

	local function updateVitals(hp: number, maxHp: number, awakening: number, isAwakened: boolean, masteryTitle: string?, masteryLevel: number?)
		local safeMax = math.max(1, maxHp)
		local hpRatio = math.clamp(hp / safeMax, 0, 1)
		hpValueLabel.Text = ("%d / %d"):format(math.ceil(math.max(0, hp)), math.round(safeMax))
		hpMainFill.Size = UDim2.fromScale(hpRatio, 1)
		hpMainFill.BackgroundColor3 = if hpRatio > 0.55
			then Color3.fromRGB(58, 214, 118)
			elseif hpRatio > 0.25 then Color3.fromRGB(245, 188, 56)
			else Color3.fromRGB(242, 58, 72)

		if hpRatio < lastHpRatio then
			tweenProp(hpTrailFill, 0.38, { Size = UDim2.fromScale(hpRatio, 1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		else
			hpTrailFill.Size = UDim2.fromScale(hpRatio, 1)
		end
		lastHpRatio = hpRatio

		if masteryLevel then
			local tier = MasteryConfig.GetTier(masteryLevel)
			rankTagLabel.Text = Localization.Format("QuestMenu_MasteryTag", nil, masteryLevel, Localization.GetMasteryTierTitle(masteryLevel))
			rankTagLabel.TextColor3 = tier.Color
		end

		local awkRatio = math.clamp(awakening / 100, 0, 1)
		local accent = callbacks.GetConfig().AccentColor :: Color3
		awakenFill.Size = UDim2.fromScale(awkRatio, 1)
		if isAwakened then
			awakenPctLabel.Text = Localization.T("Awaken_Active")
			awakenPctLabel.TextColor3 = PALETTE.AlertGold
			awakenStroke.Color = PALETTE.AlertGold
			awakenFill.BackgroundColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.25)
		elseif awkRatio >= 1.0 then
			awakenPctLabel.Text = Localization.T("Awaken_Ready")
			awakenPctLabel.TextColor3 = PALETTE.AlertGold
			awakenStroke.Color = PALETTE.AlertGold
			awakenFill.BackgroundColor3 = accent
		else
			awakenPctLabel.Text = ("%d%%"):format(math.floor(awakening))
			awakenPctLabel.TextColor3 = PALETTE.TextMain
			awakenStroke.Color = PALETTE.InkBorder
			awakenFill.BackgroundColor3 = accent
		end
	end

	local function updateMobilityCooldowns(dashLeft: number, dashTotal: number, evasiveLeft: number, evasiveTotal: number, parryLeft: number?, parryTotal: number?)
		if dashLeft <= 0.02 then
			dashPillFill.Size = UDim2.fromScale(1, 1)
			dashPillFill.BackgroundColor3 = Color3.fromRGB(95, 195, 255)
			dashPillLabel.Text = Localization.T("Mob_DashReady")
			dashPillLabel.TextColor3 = PALETTE.TextMain
		else
			local r = 1 - math.clamp(dashLeft / math.max(0.1, dashTotal), 0, 1)
			dashPillFill.Size = UDim2.fromScale(r, 1)
			dashPillFill.BackgroundColor3 = PALETTE.ToggleOff
			dashPillLabel.Text = Localization.Format("Mob_DashCd", nil, dashLeft)
			dashPillLabel.TextColor3 = PALETTE.TextDim
		end

		if evasiveLeft <= 0.02 then
			evasivePillFill.Size = UDim2.fromScale(1, 1)
			evasivePillFill.BackgroundColor3 = Color3.fromRGB(145, 235, 255)
			evasivePillLabel.Text = Localization.T("Mob_EvasiveReady")
			evasivePillLabel.TextColor3 = PALETTE.TextMain
		else
			local r = 1 - math.clamp(evasiveLeft / math.max(0.1, evasiveTotal), 0, 1)
			evasivePillFill.Size = UDim2.fromScale(r, 1)
			evasivePillFill.BackgroundColor3 = PALETTE.ToggleOff
			evasivePillLabel.Text = Localization.Format("Mob_EvasiveCd", nil, evasiveLeft)
			evasivePillLabel.TextColor3 = PALETTE.TextDim
		end

		local pLeft = parryLeft or 0
		local pTotal = parryTotal or 10.0
		if pLeft <= 0.02 then
			parryPillFill.Size = UDim2.fromScale(1, 1)
			parryPillFill.BackgroundColor3 = Color3.fromRGB(255, 214, 92)
			parryPillLabel.Text = Localization.T("Mob_ParryReady")
			parryPillLabel.TextColor3 = PALETTE.TextMain
		else
			local r = 1 - math.clamp(pLeft / math.max(0.1, pTotal), 0, 1)
			parryPillFill.Size = UDim2.fromScale(r, 1)
			parryPillFill.BackgroundColor3 = PALETTE.ToggleOff
			parryPillLabel.Text = Localization.Format("Mob_ParryCd", nil, pLeft)
			parryPillLabel.TextColor3 = PALETTE.TextDim
		end
	end

	local function updateStatusEffects(statuses: { StatusEffects.ActiveStatusSnapshot })
		local count = #statuses
		statusRow.Visible = count > 0
		for i, slot in statusBadgePool do
			local st = statuses[i]
			if st then
				local ratio = math.clamp(st.Remaining / math.max(0.1, st.Duration), 0, 1)
				slot.Frame.Visible = true
				slot.Stroke.Color = st.Def.PrimaryColor
				slot.Fill.BackgroundColor3 = st.Def.PrimaryColor
				slot.Fill.Size = UDim2.fromScale(ratio, 1)
				slot.Label.Text = string.format("%s %.1fs", Localization.GetStatusShort(st.Id), st.Remaining)
			else
				slot.Frame.Visible = false
			end
		end
	end

	local function syncProgression(data: any)
		if typeof(data) ~= "table" then
			return
		end

		if typeof(data.Masteries) == "table" then
			for charId, entry in data.Masteries do
				if typeof(charId) == "string" and typeof(entry) == "table" then
					local lvl = math.max(MasteryConfig.StartingLevel, tonumber(entry.Level) or MasteryConfig.StartingLevel)
					masteryCache[charId] = {
						Level = lvl,
						XP = math.max(0, tonumber(entry.XP) or 0),
						XPRequired = math.max(1, tonumber(entry.XPRequired) or MasteryConfig.GetRequiredXP(lvl)),
						TotalXP = math.max(0, tonumber(entry.TotalXP) or 0),
						DamageDealt = math.max(0, tonumber(entry.DamageDealt) or 0),
						Eliminations = math.max(0, tonumber(entry.Eliminations) or 0),
						Title = tostring(entry.Title or MasteryConfig.GetTier(lvl).Title),
					}
				end
			end
		end

		local activeCharId = tostring(data.ActiveCharacterId or callbacks.GetCharacterId())
		local lvl = math.max(MasteryConfig.StartingLevel, tonumber(data.MasteryLevel) or MasteryConfig.StartingLevel)
		local xp = math.max(0, tonumber(data.MasteryXP) or 0)
		local xpReq = math.max(1, tonumber(data.MasteryXPRequired) or MasteryConfig.GetRequiredXP(lvl))
		local mTitle = tostring(data.MasteryTitle or MasteryConfig.GetTier(lvl).Title)
		latestDailyStreak = math.max(1, tonumber(data.DailyStreak) or 1)

		local prev = getMasterySnapshot(activeCharId)
		masteryCache[activeCharId] = {
			Level = lvl,
			XP = xp,
			XPRequired = xpReq,
			TotalXP = prev.TotalXP,
			DamageDealt = prev.DamageDealt,
			Eliminations = prev.Eliminations,
			Title = mTitle,
		}

		refreshMasteryPanelVisuals()
		if charMenu.Visible then
			rebuildCharacterMenu()
		end

		if typeof(data.Quests) == "table" then
			lastQuestsCache = data.Quests
			renderQuestRows()
		end
	end

	local function showToast(titleText: string, subtitleText: string?, accentOverride: Color3?)
		toastToken += 1
		local myTok = toastToken
		local col = accentOverride or PALETTE.AlertGold
		toastTitle.Text = titleText
		toastTitle.TextColor3 = col
		toastSub.Text = subtitleText or ""
		toastStroke.Color = col
		toastFrame.Visible = true
		toastScale.Scale = 0.88
		tweenProp(toastScale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

		task.delay(3.0, function()
			if toastToken == myTok then
				toastFrame.Visible = false
			end
		end)
	end

	local function showAwakeningCutIn(awakeningName: string, accentColor: Color3)
		cutInToken += 1
		local myTok = cutInToken
		cutInLabel.Text = Localization.Format("Awaken_CutIn", nil, string.upper(awakeningName))
		cutInLabel.TextColor3 = accentColor:Lerp(Color3.new(1, 1, 1), 0.35)
		cutInStroke.Color = accentColor
		cutInBanner.Visible = true
		cutInScale.Scale = 0.82
		tweenProp(cutInScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

		task.delay(2.4, function()
			if cutInToken == myTok then
				cutInBanner.Visible = false
			end
		end)
	end

	local function pushKillFeed(killerName: string, victimName: string, moveName: string, streak: number, isSelfKiller: boolean, siphonHeal: number, xpGained: number, killerCharName: string?)
		local children = killFeedContainer:GetChildren()
		local frameCount = 0
		for _, ch in children do
			if ch:IsA("Frame") then
				frameCount += 1
			end
		end
		if frameCount >= 4 then
			for _, ch in children do
				if ch:IsA("Frame") then
					ch:Destroy()
					break
				end
			end
		end

		local row = Instance.new("Frame")
		row.Size = UDim2.fromOffset(266, 24)
		row.BackgroundColor3 = PALETTE.PanelBg
		row.BackgroundTransparency = 0.16
		row.Parent = killFeedContainer
		addCorner(row, 4)
		addOutline(row, if isSelfKiller then PALETTE.AlertGold else PALETTE.InkBorder, 1, 0.2)

		local streakTag = if streak >= 3 then ("  [%dx]"):format(streak) else ""
		local txt = Instance.new("TextLabel")
		txt.Position = UDim2.fromOffset(8, 0)
		txt.Size = UDim2.new(1, -16, 1, 0)
		txt.BackgroundTransparency = 1
		txt.Text = string.format("%s [%s] %s%s", killerName, moveName, victimName, streakTag)
		txt.TextColor3 = if isSelfKiller then PALETTE.AlertGold else PALETTE.TextMain
		txt.Font = Enum.Font.GothamBold
		txt.TextSize = 10
		txt.TextTruncate = Enum.TextTruncate.AtEnd
		txt.TextXAlignment = Enum.TextXAlignment.Right
		txt.Parent = row

		task.delay(4.5, function()
			if row.Parent then
				row:Destroy()
			end
		end)

		if isSelfKiller then
			local healStr = if siphonHeal > 0 then ("+%d HP  "):format(siphonHeal) else ""
			local charTag = if killerCharName and killerCharName ~= "" then (" (%s)"):format(killerCharName) else ""
			local streakSub = if streak >= 2 then Localization.Format("KillFeed_Streak", nil, streak) else ""
			showToast(
				Localization.T("KillFeed_Eliminated"),
				string.format("%s+%d Mst.%s%s", healStr, xpGained, charTag, streakSub),
				Color3.fromRGB(72, 245, 152)
			)
		end
	end

	local function setSlotOverrideLabel(slotIndex: number, text: string?)
		if text and text ~= "" then
			slotOverrideLabels[slotIndex] = text
		else
			slotOverrideLabels[slotIndex] = nil
		end
		refreshCharacter()
	end

	refreshCharacter()

	return {
		ScreenGui = screenGui,
		RefreshCharacter = refreshCharacter,
		SyncOptions = syncOptions,
		StartCooldown = startCooldown,
		ClearCooldowns = clearCooldowns,
		SetSlotOverrideLabel = setSlotOverrideLabel,
		PulseSkill = pulseSkill,
		PulseUtility = pulseUtility,
		SyncUtilityState = syncUtilityState,
		ShowBlackFlashPrompt = showBlackFlashPrompt,
		ShowBlackFlashArmed = showBlackFlashArmed,
		RegisterComboHit = registerComboHit,
		UpdateVitals = updateVitals,
		UpdateMobilityCooldowns = updateMobilityCooldowns,
		UpdateStatusEffects = updateStatusEffects,
		SyncProgression = syncProgression,
		ShowToast = showToast,
		ShowAwakeningCutIn = showAwakeningCutIn,
		PushKillFeed = pushKillFeed,
		ToggleCharacterMenu = function()
			optionsMenu.Visible = false
			questMenu.Visible = false
			rebuildCharacterMenu()
			charMenu.Visible = not charMenu.Visible
		end,
		ToggleQuestMenu = function()
			optionsMenu.Visible = false
			charMenu.Visible = false
			refreshMasteryPanelVisuals()
			questMenu.Visible = not questMenu.Visible
		end,
		ClosePopovers = function()
			charMenu.Visible = false
			optionsMenu.Visible = false
			questMenu.Visible = false
		end,
	}
end

return BattlegroundsHUD
