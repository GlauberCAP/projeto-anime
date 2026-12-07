--!strict

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local GrabPaths = require(Shared:WaitForChild("GrabPaths"))
local CharacterRegistry = require(Shared:WaitForChild("Characters"))
local Localization = require(Shared:WaitForChild("Localization"))
local ServerModeConfig = require(Shared:WaitForChild("ServerModeConfig"))
local StatusEffects = require(Shared:WaitForChild("StatusEffects"))

local R15Animator = require(script:WaitForChild("R15Animator"))
local MovementController = require(script:WaitForChild("MovementController"))
local AnimeVFX = require(script:WaitForChild("AnimeVFX"))
local CombatVFX = require(script:WaitForChild("CombatVFX"))
local YujiVFX = require(script:WaitForChild("YujiVFX"))
local AstaVFX = require(script:WaitForChild("AstaVFX"))
local GokuVFX = require(script:WaitForChild("GokuVFX"))
local NarutoVFX = require(script:WaitForChild("NarutoVFX"))
local SasukeVFX = require(script:WaitForChild("SasukeVFX"))
local IchigoVFX = require(script:WaitForChild("IchigoVFX"))
local CombatSFX = require(script:WaitForChild("CombatSFX"))
local StatusEffectVFX = require(script:WaitForChild("StatusEffectVFX"))
local BattlegroundsHUD = require(script:WaitForChild("BattlegroundsHUD"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local combatActionRemote = Remotes:WaitForChild(Constants.Remotes.CombatAction) :: RemoteEvent
local combatVfxRemote = Remotes:WaitForChild(Constants.Remotes.CombatVFX) :: RemoteEvent
local useSkillRemote = Remotes:WaitForChild(Constants.Remotes.UseSkill) :: RemoteEvent

local localPlayer = Players.LocalPlayer
Localization.SetLanguage("en")
CombatSFX.Init()
local isSprinting = false
local sprintToggleMode = true -- true = Alternar com Shift (padrão), false = Segurar Shift
local isShiftLock = false
local smoothedCamOffset = Vector3.zero
local shakeAmplitude = 0
local landCamDip = 0
local combatFovKick = 0
local combatFovKickDecay = 8.0
local kameCamMode: "None" | "Charge" | "Fire" = "None"
local kameCamStartAt = 0
local kameCamDuration = 0
local kameCamFov = 0
local kameCamOwner: Model? = nil
local movementController: MovementController.MovementControllerInstance? = nil
local wasFreeAim = false
local lastAimSyncClock = 0
local lastUtilityAimClock = 0
local noCooldowns = false
local showDamageNumbers = true
local showHitboxes = false
local performanceMode = false
local hasLoadedInitialSettings = false

local function pushClientSettingsToServer()
	if not hasLoadedInitialSettings then
		return
	end
	combatActionRemote:FireServer("SaveSettings", {
		SprintToggleMode = sprintToggleMode,
		ShiftLock = isShiftLock,
		DamageNumbers = showDamageNumbers,
		PerformanceMode = performanceMode,
	})
end
type BufferedCommand = {
	Kind: "M1" | "Dash" | "Skill",
	SlotIndex: number?,
	MoveDir: Vector3?,
	SpaceHeld: boolean?,
	ExpiresAt: number,
}
local pendingBuffer: BufferedCommand? = nil
local lastLocalM1Clock = 0
local localDashReadyAt = 0
local localEvasiveReadyAt = 0
local localParryReadyAt = 0
local wallHopsUsed = 0
local lastLocalWallHopAt = 0
local lastHudTickAt = 0
local isSpaceHeld = false
local isBlockHeld = false
local isWindowFocused = true
local lastBlockSyncAt = 0
local blackFlashWindowUntil = 0
local blackFlashWatchUntil = 0
local heldSkillSlots: { [number]: boolean } = {}
local isOrbitingLocal = false
local orbitFollowTarget: Model? = nil
local orbitFollowUntil = 0
local lastNonZeroMoveDir = Vector3.new(0, 0, -1)
local lastShunpoCutAt: { [Model]: number } = {}
local sasukeCounterToken = 0
local masteryVariantEnabled = false
local lastElimSfxByTarget: { [Model]: number } = {}
local watchedCosmeticChars: { [Model]: boolean } = {}
local localOrbit: {
	Target: Model,
	Radius: number,
	Theta: number,
	AngularSpeed: number,
	LastClock: number,
	WallParams: RaycastParams,
}? = nil
local canDoubleJump = false

local function buildOrbitWallParams(caster: Model, target: Model): RaycastParams
	local op = RaycastParams.new()
	op.FilterType = Enum.RaycastFilterType.Exclude
	local excluded: { Instance } = { caster, target }
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(excluded, child)
		end
	end
	local vfxFolder = Workspace:FindFirstChild("AnimeVFX") or Workspace:FindFirstChild("VFX")
	if vfxFolder then
		table.insert(excluded, vfxFolder)
	end
	op.FilterDescendantsInstances = excluded
	return op
end
local hasDoubleJumped = false
local airToken = 0
local tryDoubleJump: () -> ()

local function getCharacterAndHumanoid(): (Model?, Humanoid?)
	local character = localPlayer.Character
	if not character then
		return nil, nil
	end
	return character, character:FindFirstChildOfClass("Humanoid")
end

local function findMouseAimTarget(maxPerpRadius: number?): (Model?, Vector3?)
	local cam = Workspace.CurrentCamera
	local char = localPlayer.Character
	local myRoot = if char then (char:FindFirstChild("HumanoidRootPart") :: BasePart?) else nil
	if not cam then
		return nil, nil
	end

	local mouseLoc = UserInputService:GetMouseLocation()
	local ray = cam:ViewportPointToRay(mouseLoc.X, mouseLoc.Y)
	local rayDir = ray.Direction.Unit

	-- 1. Tentativa direta pelo raio do mouse
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = if char then { char } else {}
	local rayHit = Workspace:Raycast(ray.Origin, rayDir * 140, rayParams)
	if rayHit and rayHit.Instance then
		local hitModel = rayHit.Instance:FindFirstAncestorOfClass("Model")
		if hitModel and hitModel ~= char and not hitModel:GetAttribute("IsShadowClone") then
			local hum = hitModel:FindFirstChildOfClass("Humanoid")
			local tRoot = hitModel:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and hum.Health > 0 and tRoot and myRoot then
				local toT = tRoot.Position - myRoot.Position
				return hitModel, if toT.Magnitude > 0.05 then toT.Unit else cam.CFrame.LookVector
			end
		end
	end

	-- 2. Proximidade ao raio do cursor (seleção responsiva mesmo na beira do corpo/silhueta)
	local bestModel: Model? = nil
	local bestPerp = maxPerpRadius or 15.0
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child ~= char and not child:GetAttribute("IsShadowClone") then
			local hum = child:FindFirstChildOfClass("Humanoid")
			local tRoot = child:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and hum.Health > 0 and tRoot then
				local fromCam = tRoot.Position - ray.Origin
				local along = fromCam:Dot(rayDir)
				if along > 0 and along <= 140 then
					local perp = (fromCam - rayDir * along).Magnitude
					local withinRange = not myRoot or (tRoot.Position - myRoot.Position).Magnitude <= 95
					if withinRange and perp < bestPerp then
						bestPerp = perp
						bestModel = child
					end
				end
			end
		end
	end

	if bestModel and myRoot then
		local tRoot = bestModel:FindFirstChild("HumanoidRootPart") :: BasePart
		local toT = tRoot.Position - myRoot.Position
		return bestModel, if toT.Magnitude > 0.05 then toT.Unit else cam.CFrame.LookVector
	end
	return nil, cam.CFrame.LookVector
end

local function triggerSkillSlot(slotIndex: number, isPressed: boolean)
	local activeChar = localPlayer.Character
	local activeCharId = if activeChar then (activeChar:GetAttribute("CharacterId") :: string?) else nil
	local isKuramaStretchRasengan = isPressed
		and slotIndex == 1
		and activeChar ~= nil
		and activeCharId == "Naruto"
		and activeChar:GetAttribute("Awakened") == true
		and activeChar:GetAttribute("RasenganActive") == true
	if
		isPressed
		and activeChar
		and not isKuramaStretchRasengan
		and (activeChar:GetAttribute("RasenganActive") == true or activeChar:GetAttribute("ChidoriActive") == true)
	then
		return
	end
	if isPressed and (slotIndex == 1 or slotIndex == 4) then
		local now = os.clock()
		if now <= blackFlashWindowUntil or now <= blackFlashWatchUntil then
			blackFlashWindowUntil = 0
			blackFlashWatchUntil = 0
			combatActionRemote:FireServer("BlackFlashTrigger")
			return
		end
	end

	if isPressed then
		heldSkillSlots[slotIndex] = true
	else
		heldSkillSlots[slotIndex] = false
	end

	local cam = Workspace.CurrentCamera
	local isUtility = slotIndex == 0
	local aimVec: Vector3? = if (isPressed or isUtility) and cam then cam.CFrame.LookVector else nil
	local targetHint: Model? = nil
	local char = activeChar
	local charId = activeCharId
	local needsAimTarget = isUtility or (
		isPressed and (
			slotIndex == 4
			or (slotIndex == 1 and (charId == "Luffy" or charId == "Sasuke" or charId == "Naruto"))
			or (slotIndex == 2 and (charId == "Naruto" or charId == "Goku"))
			or (slotIndex == 5 and charId == "Sasuke")
		)
	)
	if needsAimTarget then
		local perp = if isUtility
			then 15.0
			elseif slotIndex == 1 and (charId == "Sasuke" or charId == "Naruto") then 14.0
			elseif slotIndex == 1 and charId == "Luffy" then 13.5
			elseif slotIndex == 2 and charId == "Naruto" then 11.5
			elseif slotIndex == 2 then 16.0
			elseif slotIndex == 5 and charId == "Sasuke" then 22.0
			else 15.0
		local foundTarget, mouseAim = findMouseAimTarget(perp)
		targetHint = foundTarget
		if mouseAim then
			aimVec = mouseAim
		end
	end

	local moveVec: Vector3? = nil
	if isPressed then
		local _, hum = getCharacterAndHumanoid()
		moveVec = if hum and hum.MoveDirection.Magnitude > 0.1 then hum.MoveDirection else lastNonZeroMoveDir
	end

	useSkillRemote:FireServer(slotIndex, isPressed, aimVec, targetHint, moveVec)
end

local hudController: BattlegroundsHUD.HUDController? = nil
local refreshHUDForCharacter: () -> ()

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

local function getActiveConfig(): any
	return CharacterRegistry.Get(getActiveCharacterId())
end

local function applySasukeCounterSpeedBoost()
	local mc = movementController
	local localChar = localPlayer.Character
	if not mc or not localChar or mc.Character ~= localChar then
		return
	end
	if getActiveCharacterId() ~= "Sasuke" then
		return
	end
	sasukeCounterToken += 1
	local myTok = sasukeCounterToken
	mc:SetSpeedModifier("SasukeCounter", 1.18)
	task.delay(2.0, function()
		if sasukeCounterToken == myTok and movementController and movementController.Character == localPlayer.Character then
			movementController:ClearSpeedModifier("SasukeCounter")
		end
	end)
end

local function refreshCharacterCosmetics(character: Model)
	if not character.Parent or character:GetAttribute("CharacterId") == "Dummy" then
		return
	end
	local charId = character:GetAttribute("CharacterId") :: string?
	local isAwk = character:GetAttribute("Awakened") == true
	local cfg = if charId then CharacterRegistry.Get(charId) else getActiveConfig()
	local themeCol = cfg.AccentColor
	if charId == "Naruto" and isAwk then
		themeCol = Color3.fromRGB(255, 68, 28)
	elseif charId == "Ichigo" and isAwk then
		themeCol = Color3.fromRGB(238, 32, 62)
	elseif charId == "Yuji" and isAwk then
		themeCol = Color3.fromRGB(255, 34, 64)
	end
	AnimeVFX.RefreshMasteryAura(character, themeCol)
	local streak = (character:GetAttribute("KillStreak") :: number?) or 0
	local bountyText = Localization.Format("Bounty_HeadLabel", nil, math.max(5, math.floor(streak)))
	AnimeVFX.RefreshBountyVisual(character, bountyText)
end

local function refreshAllCharacterCosmetics()
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			refreshCharacterCosmetics(child)
		end
	end
end

local function attachCharacterCosmeticWatcher(character: Model)
	if watchedCosmeticChars[character] or character:GetAttribute("CharacterId") == "Dummy" then
		return
	end
	watchedCosmeticChars[character] = true
	refreshCharacterCosmetics(character)

	local function refreshSelf()
		refreshCharacterCosmetics(character)
	end
	character:GetAttributeChangedSignal("MasteryLevel"):Connect(refreshSelf)
	character:GetAttributeChangedSignal("CharacterId"):Connect(refreshSelf)
	character:GetAttributeChangedSignal("Awakened"):Connect(refreshSelf)
	character:GetAttributeChangedSignal("BountyActive"):Connect(refreshSelf)
	character:GetAttributeChangedSignal("KillStreak"):Connect(refreshSelf)
	character:GetAttributeChangedSignal("MasteryVariantEnabled"):Connect(refreshSelf)

	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Connect(refreshSelf)
	end
	character.ChildAdded:Connect(function(ch: Instance)
		if ch.Name == "DanmaSword" or ch.Name == "ZangetsuSword" then
			task.defer(refreshSelf)
		end
	end)
	character.Destroying:Connect(function()
		watchedCosmeticChars[character] = nil
	end)
end

refreshHUDForCharacter = function()
	if hudController then
		hudController.RefreshCharacter()
	end
end

local function getBaseCameraOffset(): Vector3
	return if isShiftLock then Vector3.new(1.75, 0.35, 0) else Vector3.zero
end

local function applyShiftLockVisuals()
	UserInputService.MouseBehavior = if isShiftLock
		then Enum.MouseBehavior.LockCenter
		else Enum.MouseBehavior.Default

	local _, humanoid = getCharacterAndHumanoid()
	if humanoid and not movementController then
		humanoid.AutoRotate = not isShiftLock
	end
	if hudController then
		hudController.SyncOptions()
	end
	pushClientSettingsToServer()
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
			if not movementController then
				humanoid.AutoRotate = not isShiftLock
			end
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
	if movementController then
		movementController:SyncImmediateSpeed(isSprinting)
		return
	end
	local character, humanoid = getCharacterAndHumanoid()
	if not character or not humanoid then
		return
	end
	if character:GetAttribute("GokuExhausted") == true or character:GetAttribute("Status_Paralyze") == true then
		humanoid.WalkSpeed = 0
		return
	end
	local awakeMult = if character:GetAttribute("Awakened") == true
		then (if character:GetAttribute("CharacterId") == "Luffy"
			then Constants.Awakening.LuffySpeedMultiplier
			elseif character:GetAttribute("CharacterId") == "Naruto"
				then Constants.Awakening.NarutoSpeedMultiplier
			else Constants.Awakening.SpeedMultiplier)
		else 1.0
	if character:GetAttribute("YujiSprinting") == true then
		humanoid.WalkSpeed = Constants.Movement.SprintSpeed * 2.0 * awakeMult
		return
	end
	local state = (character:GetAttribute("State") :: string?) or Constants.States.Idle
	if state == Constants.States.Idle then
		if character:GetAttribute("RasenganActive") == true or character:GetAttribute("ChidoriActive") == true then
			humanoid.WalkSpeed = Constants.Movement.SprintSpeed * 1.30 * awakeMult
		else
			local baseSpd = if isSprinting then Constants.Movement.SprintSpeed else Constants.Movement.WalkSpeed
			humanoid.WalkSpeed = baseSpd * awakeMult
		end
	end
end

local function isM1JumpSuppressed(character: Model?): boolean
	if not character then
		return false
	end
	if character:GetAttribute("Status_Paralyze") == true then
		return true
	end
	if (os.clock() - lastLocalM1Clock) <= 0.72 then
		return true
	end
	local lockUntil = character:GetAttribute("M1LockUntil")
	if typeof(lockUntil) == "number" and os.clock() < lockUntil then
		return true
	end
	local state = (character:GetAttribute("State") :: string?) or Constants.States.Idle
	if state == Constants.States.Attacking
		or state == Constants.States.Blocking
		or state == Constants.States.Stunned
		or state == Constants.States.Ragdolled
	then
		return true
	end
	return false
end

local function syncLocalJumpSuppression()
	local character, humanoid = getCharacterAndHumanoid()
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	if character:GetAttribute("PhysicsRagdoll") == true then
		humanoid.Jump = false
		return
	end
	local suppressed = isM1JumpSuppressed(character)
	local jumpingEnabled = humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping)
	if suppressed then
		if jumpingEnabled then
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		end
		humanoid.Jump = false
		humanoid.JumpPower = 0
	else
		if not jumpingEnabled then
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
		local gokuExhausted = character:GetAttribute("GokuExhausted") == true
		local isKurama = character:GetAttribute("CharacterId") == "Naruto" and character:GetAttribute("Awakened") == true
		humanoid.JumpPower = if gokuExhausted then 0 elseif isKurama then 44 else 50
	end
end

local function createBasicHUD()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local hud = BattlegroundsHUD.Create(playerGui, {
		GetCharacterId = getActiveCharacterId,
		GetConfig = getActiveConfig,
		IsAwakened = function(): boolean
			local char = localPlayer.Character
			return char ~= nil and char:GetAttribute("Awakened") == true
		end,
		SelectCharacter = function(charId: string)
			combatActionRemote:FireServer("SelectCharacter", {
				CharacterId = charId,
			})
		end,
		UseSkill = function(slotIndex: number, isPressed: boolean)
			triggerSkillSlot(slotIndex, isPressed)
		end,
		UseUtility = function(isPressed: boolean)
			triggerSkillSlot(0, isPressed)
		end,
		TriggerAwaken = function()
			combatActionRemote:FireServer("Awaken")
		end,
		ToggleSprintMode = function(): boolean
			sprintToggleMode = not sprintToggleMode
			if not sprintToggleMode and not UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
				isSprinting = false
				updateSprintSpeed()
			end
			pushClientSettingsToServer()
			return sprintToggleMode
		end,
		ToggleShiftLock = function(): boolean
			isShiftLock = not isShiftLock
			applyShiftLockVisuals()
			return isShiftLock
		end,
		ToggleNoCooldown = function(): boolean
			if not ServerModeConfig.IsTrainingMode(Workspace) then
				noCooldowns = false
				return false
			end
			noCooldowns = not noCooldowns
			combatActionRemote:FireServer("ToggleNoCooldown", noCooldowns)
			if noCooldowns and hudController then
				hudController.ClearCooldowns()
				localDashReadyAt = 0
				localEvasiveReadyAt = 0
				localParryReadyAt = 0
			end
			return noCooldowns
		end,
		ToggleDamageNumbers = function(): boolean
			showDamageNumbers = not showDamageNumbers
			pushClientSettingsToServer()
			return showDamageNumbers
		end,
		ToggleHitboxes = function(): boolean
			if not ServerModeConfig.IsTrainingMode(Workspace) then
				showHitboxes = false
				return false
			end
			showHitboxes = not showHitboxes
			combatActionRemote:FireServer("ToggleHitboxDebug", showHitboxes)
			return showHitboxes
		end,
		TogglePerformanceMode = function(): boolean
			performanceMode = not performanceMode
			AnimeVFX.SetPerformanceMode(performanceMode)
			StatusEffectVFX.SetPerformanceMode(performanceMode)
			refreshAllCharacterCosmetics()
			pushClientSettingsToServer()
			return performanceMode
		end,
		ToggleMasteryVariant = function(): boolean
			local mLvl = (localPlayer:GetAttribute("MasteryLevel") :: number?) or 0
			if mLvl < 10 then
				masteryVariantEnabled = false
				combatActionRemote:FireServer("SetMasteryVariant", false)
				return false
			end
			masteryVariantEnabled = not masteryVariantEnabled
			combatActionRemote:FireServer("SetMasteryVariant", masteryVariantEnabled)
			return masteryVariantEnabled
		end,
		SpawnTestNpc = function(characterId: string, slotIndex: number, awakened: boolean)
			if not ServerModeConfig.IsTrainingMode(Workspace) then
				return
			end
			combatActionRemote:FireServer("SpawnTestNpc", {
				CharacterId = characterId,
				SlotIndex = slotIndex,
				Awakened = awakened,
			})
		end,
		ClearTestNpcs = function()
			if not ServerModeConfig.IsTrainingMode(Workspace) then
				return
			end
			combatActionRemote:FireServer("ClearTestNpcs")
		end,
		SwitchServerMode = function()
			combatActionRemote:FireServer("SwitchServerMode")
		end,
		GetStates = function()
			return {
				IsTrainingMode = ServerModeConfig.IsTrainingMode(Workspace),
				SprintToggleMode = sprintToggleMode,
				ShiftLock = isShiftLock,
				NoCooldowns = noCooldowns,
				DamageNumbers = showDamageNumbers,
				ShowHitboxes = showHitboxes,
				PerformanceMode = performanceMode,
				MasteryVariant = masteryVariantEnabled,
			}
		end,
	})
	hudController = hud
	AnimeVFX.RegisterScreenGui(hud.ScreenGui)
	task.delay(0.5, function()
		combatActionRemote:FireServer("RequestProgression")
	end)
end

local function shakeCamera(intensity: number)
	shakeAmplitude = math.max(shakeAmplitude, math.min(2.2, intensity))
end

local function spawnHitEffect(target: Model, color: Color3, isFinisher: boolean)
	local root = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not root then
		return
	end

	local pos = root.Position
	AnimeVFX.FlashCharacterRim(target, color, if isFinisher then 0.26 else 0.14)
	AnimeVFX.EmitTemplate("Punch", CFrame.new(pos), color, Color3.new(1, 1, 1), if isFinisher then 1.18 else 0.82)
end

local DMG_POOL_SIZE = 16
local DMG_HIDE_POS = Vector3.new(0, -5000, 0)
type DamagePopupSlot = {
	Anchor: Part,
	Gui: BillboardGui,
	Label: TextLabel,
	StartPos: Vector3,
	StartClock: number,
	Duration: number,
	Active: boolean,
}
local dmgPool: { DamagePopupSlot } = {}
local dmgCursor = 1

local function initDamagePopupPool()
	if #dmgPool > 0 then
		return
	end
	local folder = Workspace:FindFirstChild("DamagePopupPool")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "DamagePopupPool"
		folder.Parent = Workspace
	end
	AnimeVFX.RegisterRaycastIgnore(folder)

	for i = 1, DMG_POOL_SIZE do
		local anchor = Instance.new("Part")
		anchor.Name = "DmgNode_" .. tostring(i)
		anchor.Size = Vector3.new(0.2, 0.2, 0.2)
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.CastShadow = false
		anchor.Transparency = 1
		anchor.Position = DMG_HIDE_POS
		anchor.Parent = folder

		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(140, 44)
		gui.AlwaysOnTop = true
		gui.Enabled = false
		gui.Adornee = anchor
		gui.Parent = anchor

		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = ""
		label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
		label.TextStrokeTransparency = 0.15
		label.Font = Enum.Font.GothamBlack
		label.TextSize = 18
		label.Parent = gui

		dmgPool[i] = {
			Anchor = anchor,
			Gui = gui,
			Label = label,
			StartPos = DMG_HIDE_POS,
			StartClock = 0,
			Duration = 0.65,
			Active = false,
		}
	end

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for _, slot in dmgPool do
			if not slot.Active then
				continue
			end
			local p = math.clamp((now - slot.StartClock) / slot.Duration, 0, 1)
			if p >= 1 then
				slot.Active = false
				slot.Gui.Enabled = false
				slot.Anchor.Position = DMG_HIDE_POS
			else
				local rise = (1 - (1 - p) ^ 2) * 2.4
				slot.Anchor.Position = slot.StartPos + Vector3.new(0, rise, 0)
				local fade = p * p
				slot.Label.TextTransparency = fade
				slot.Label.TextStrokeTransparency = 0.15 + 0.85 * fade
			end
		end
	end)
end

local function spawnDamageNumber(target: Model, damage: number, color: Color3, isHeavy: boolean, tagText: string?)
	if not showDamageNumbers or (damage <= 0 and not tagText) then
		return
	end
	local head = (target:FindFirstChild("Head") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not head then
		return
	end
	if #dmgPool == 0 then
		initDamagePopupPool()
	end

	local slot = dmgPool[dmgCursor]
	dmgCursor = (dmgCursor % DMG_POOL_SIZE) + 1

	local numText = if damage > 0
		then (if math.abs(damage - math.round(damage)) < 0.05 then tostring(math.round(damage)) else string.format("%.1f", damage))
		else ""
	local displayText = if tagText
		then (if numText ~= "" then ("%s  %s"):format(tagText, numText) else tagText)
		else numText

	local pos = head.Position + Vector3.new((math.random() - 0.5) * 2.2, 1.4 + math.random() * 0.7, (math.random() - 0.5) * 1.4)
	slot.StartPos = pos
	slot.StartClock = os.clock()
	slot.Duration = if isHeavy then 0.74 else 0.62
	slot.Active = true

	slot.Anchor.Position = pos
	slot.Label.Text = displayText
	slot.Label.TextColor3 = color
	slot.Label.TextSize = if isHeavy then 23 else 18
	slot.Label.TextTransparency = 0
	slot.Label.TextStrokeTransparency = 0.15
	slot.Gui.Enabled = true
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
	box.CastShadow = false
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
	-- Compõe de forma limpa e aditiva com o FOV dinâmico de movimentação no RenderStepped (sem conflito de Tweens)
	if math.abs(boost) >= math.abs(combatFovKick) or (boost * combatFovKick < 0) then
		combatFovKick = boost
	else
		combatFovKick = math.clamp(combatFovKick + boost * 0.45, -10, 16)
	end
	combatFovKickDecay = 3.2 / math.max(0.08, duration)
end

local function isLocalInvolved(attacker: Model?, target: Model?): boolean
	local localChar = localPlayer.Character
	return localChar ~= nil and (localChar == attacker or localChar == target)
end

local function pulseCombatFOV(deltaDegrees: number, holdDuration: number?)
	local localChar = localPlayer.Character
	if movementController and movementController.Character == localChar then
		movementController:PulseFOV(deltaDegrees, holdDuration or 0.05, 16)
	else
		kickFOV(deltaDegrees, (holdDuration or 0.05) + 0.12)
	end
end

local function canM1DashCancelNow(character: Model?, nowClock: number): boolean
	if not character then
		return false
	end
	local st = (character:GetAttribute("State") :: string?) or Constants.States.Idle
	if st ~= Constants.States.Attacking or character:GetAttribute("M1Attacking") ~= true then
		return false
	end
	local m1Step = character:GetAttribute("M1ComboStep")
	if m1Step ~= 3 and m1Step ~= 4 then
		return false
	end
	local cancelAt = character:GetAttribute("M1DashCancelAt")
	return typeof(cancelAt) == "number" and nowClock >= cancelAt
end

local function isSkillSlotKeyHeld(slotIdx: number): boolean
	if slotIdx == 0 then
		return UserInputService:IsKeyDown(Enum.KeyCode.E)
	elseif slotIdx == 1 then
		return UserInputService:IsKeyDown(Enum.KeyCode.One)
	elseif slotIdx == 2 then
		return UserInputService:IsKeyDown(Enum.KeyCode.Two)
	elseif slotIdx == 3 then
		return UserInputService:IsKeyDown(Enum.KeyCode.Three)
	elseif slotIdx == 4 then
		return UserInputService:IsKeyDown(Enum.KeyCode.Four)
	elseif slotIdx == 5 then
		return UserInputService:IsKeyDown(Enum.KeyCode.R)
	end
	return false
end

local function tryFlushBufferedCommand(character: Model?): boolean
	local cmd = pendingBuffer
	if not cmd or not character or not character.Parent then
		pendingBuffer = nil
		return false
	end

	local now = os.clock()
	if now > cmd.ExpiresAt then
		pendingBuffer = nil
		return false
	end

	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		pendingBuffer = nil
		return false
	end

	local state = (character:GetAttribute("State") :: string?) or Constants.States.Idle
	if
		state == Constants.States.Stunned
		or state == Constants.States.Ragdolled
		or character:GetAttribute("SurfacePinned") == true
		or character:GetAttribute("GrabLocked") == true
	then
		pendingBuffer = nil
		return false
	end
	local gbUntil = character:GetAttribute("GuardBrokenUntil")
	if typeof(gbUntil) == "number" and now < gbUntil then
		pendingBuffer = nil
		return false
	end

	if cmd.Kind == "Dash" then
		if character:GetAttribute("RasenganActive") == true or character:GetAttribute("ChidoriActive") == true then
			pendingBuffer = nil
			return false
		end
		if state == Constants.States.Idle or state == Constants.States.Blocking or canM1DashCancelNow(character, now) then
			if not noCooldowns and now < localDashReadyAt then
				return false
			end
			pendingBuffer = nil
			local dir = if hum.MoveDirection.Magnitude > 0.05 then hum.MoveDirection else (cmd.MoveDir or Vector3.zero)
			combatActionRemote:FireServer("Dash", dir)
			return true
		end
		return false
	elseif cmd.Kind == "M1" then
		if character:GetAttribute("RasenganActive") == true or character:GetAttribute("ChidoriActive") == true then
			pendingBuffer = nil
			return false
		end
		local canDashM1 = state == Constants.States.Dashing and character:GetAttribute("DashDirection") == "Forward"
		if state == Constants.States.Idle or canDashM1 then
			pendingBuffer = nil
			local spaceNow = cmd.SpaceHeld == true or isSpaceHeld or UserInputService:IsKeyDown(Enum.KeyCode.Space)
			lastLocalM1Clock = now
			combatActionRemote:FireServer("M1", { SpaceHeld = spaceNow })
			return true
		end
		return false
	elseif cmd.Kind == "Skill" and cmd.SlotIndex ~= nil then
		if state == Constants.States.Idle then
			local slotIdx = cmd.SlotIndex
			pendingBuffer = nil
			local isAwk = character:GetAttribute("Awakened") == true
			if slotIdx == 0 then
				if hudController then
					hudController.PulseUtility()
				end
			elseif hudController then
				hudController.PulseSkill(slotIdx)
			end
			triggerSkillSlot(slotIdx, true)
			local skill = if slotIdx == 0
				then CharacterRegistry.ResolveUtility(getActiveConfig(), isAwk)
				else CharacterRegistry.ResolveSkill(getActiveConfig(), slotIdx, isAwk)
			if skill and skill.Holdable and not isSkillSlotKeyHeld(slotIdx) then
				heldSkillSlots[slotIdx] = false
				useSkillRemote:FireServer(slotIdx, false)
			end
			return true
		end
		return false
	end

	return false
end

type SkillVisualSpec = {
	Spark: Color3,
	Damage: Color3,
	HeavyImpactFrame: boolean?,
	HeavyDust: boolean?,
}

type SkillAudioRule = {
	Style: CombatSFX.AttackStyle,
	Element: CombatSFX.ElementType,
	ExplosionOnHeavy: boolean?,
}

local SKILL_VISUALS: { [string]: SkillVisualSpec } = {
	-- Natsu
	IronFist = { Spark = Color3.fromRGB(255, 110, 25), Damage = Color3.fromRGB(255, 150, 40) },
	Roar = { Spark = Color3.fromRGB(255, 110, 25), Damage = Color3.fromRGB(255, 150, 40) },
	ExplodingFlameBlade = { Spark = Color3.fromRGB(255, 105, 22), Damage = Color3.fromRGB(255, 145, 38) },
	WingAttack = { Spark = Color3.fromRGB(255, 100, 20), Damage = Color3.fromRGB(255, 140, 35), HeavyImpactFrame = true, HeavyDust = true },
	-- Yuji
	DivergentFist = { Spark = Color3.fromRGB(55, 205, 255), Damage = Color3.fromRGB(85, 220, 255) },
	ManjiKick = { Spark = Color3.fromRGB(55, 205, 255), Damage = Color3.fromRGB(85, 220, 255), HeavyImpactFrame = true, HeavyDust = true },
	ManjiDropkick = { Spark = Color3.fromRGB(55, 205, 255), Damage = Color3.fromRGB(85, 220, 255), HeavyImpactFrame = true, HeavyDust = true },
	CursedRush = { Spark = Color3.fromRGB(55, 205, 255), Damage = Color3.fromRGB(85, 220, 255) },
	CursedSprint = { Spark = Color3.fromRGB(55, 205, 255), Damage = Color3.fromRGB(85, 220, 255) },
	-- Asta
	BlackHurricane = { Spark = Color3.fromRGB(235, 28, 56), Damage = Color3.fromRGB(255, 75, 100), HeavyImpactFrame = true, HeavyDust = true },
	BlackSlash = { Spark = Color3.fromRGB(235, 28, 56), Damage = Color3.fromRGB(255, 75, 100), HeavyImpactFrame = true, HeavyDust = true },
	BlackMeteorite = { Spark = Color3.fromRGB(235, 28, 56), Damage = Color3.fromRGB(255, 75, 100), HeavyImpactFrame = true },
	AntiMagicDeflect = { Spark = Color3.fromRGB(220, 18, 45), Damage = Color3.fromRGB(255, 55, 85) },
	-- Goku
	MeteorFlurry = { Spark = Color3.fromRGB(255, 210, 65), Damage = Color3.fromRGB(255, 228, 105), HeavyDust = true },
	KiBarrage = { Spark = Color3.fromRGB(255, 210, 65), Damage = Color3.fromRGB(255, 228, 105) },
	KaiokenAssault = { Spark = Color3.fromRGB(255, 42, 55), Damage = Color3.fromRGB(255, 95, 105), HeavyImpactFrame = true, HeavyDust = true },
	Kamehameha = { Spark = Color3.fromRGB(65, 195, 255), Damage = Color3.fromRGB(115, 225, 255), HeavyImpactFrame = true, HeavyDust = true },
	SuperSpeedDodge = { Spark = Color3.fromRGB(40, 40, 48), Damage = Color3.fromRGB(210, 215, 230) },
	-- Naruto
	UzumakiBarrage = { Spark = Color3.fromRGB(255, 155, 40), Damage = Color3.fromRGB(255, 185, 75), HeavyImpactFrame = true, HeavyDust = true },
	CloneRush = { Spark = Color3.fromRGB(255, 155, 40), Damage = Color3.fromRGB(255, 185, 75) },
	Rasengan = { Spark = Color3.fromRGB(95, 205, 255), Damage = Color3.fromRGB(130, 225, 255), HeavyImpactFrame = true, HeavyDust = true },
	KyuubiFury = { Spark = Color3.fromRGB(255, 45, 30), Damage = Color3.fromRGB(255, 90, 55), HeavyImpactFrame = true, HeavyDust = true },
	FuumaShuriken = { Spark = Color3.fromRGB(205, 228, 255), Damage = Color3.fromRGB(235, 245, 255), HeavyImpactFrame = true },
	FuumaKick = { Spark = Color3.fromRGB(255, 180, 65), Damage = Color3.fromRGB(255, 210, 95), HeavyImpactFrame = true, HeavyDust = true },
	FuumaKunai = { Spark = Color3.fromRGB(220, 232, 250), Damage = Color3.fromRGB(240, 248, 255) },
	KuramaStretchGrab = { Spark = Color3.fromRGB(255, 58, 34), Damage = Color3.fromRGB(255, 95, 55), HeavyImpactFrame = true, HeavyDust = true },
	KuramaStretchRasengan = { Spark = Color3.fromRGB(115, 138, 255), Damage = Color3.fromRGB(255, 95, 65), HeavyImpactFrame = true, HeavyDust = true },
	KuramaUndergroundGrab = { Spark = Color3.fromRGB(255, 62, 32), Damage = Color3.fromRGB(255, 110, 55), HeavyImpactFrame = true, HeavyDust = true },
	KuramaRushCombo = { Spark = Color3.fromRGB(255, 45, 30), Damage = Color3.fromRGB(255, 90, 55), HeavyImpactFrame = true, HeavyDust = true },
	KuramaRoar = { Spark = Color3.fromRGB(255, 42, 32), Damage = Color3.fromRGB(255, 95, 60), HeavyImpactFrame = true, HeavyDust = true },
	-- Ichigo
	ShunpoStrike = { Spark = Color3.fromRGB(65, 195, 255), Damage = Color3.fromRGB(125, 225, 255), HeavyImpactFrame = true },
	GetsugaTensho = { Spark = Color3.fromRGB(65, 195, 255), Damage = Color3.fromRGB(125, 225, 255), HeavyImpactFrame = true, HeavyDust = true },
	GetsugaGround = { Spark = Color3.fromRGB(65, 195, 255), Damage = Color3.fromRGB(125, 225, 255), HeavyImpactFrame = true, HeavyDust = true },
	ShunpoOrbit = { Spark = Color3.fromRGB(65, 195, 255), Damage = Color3.fromRGB(125, 225, 255) },
	-- Luffy
	GomuPistol = { Spark = Color3.fromRGB(255, 110, 85), Damage = Color3.fromRGB(255, 170, 120) },
	GomuBazooka = { Spark = Color3.fromRGB(255, 85, 70), Damage = Color3.fromRGB(255, 145, 95), HeavyImpactFrame = true, HeavyDust = true },
	GomuGatling = { Spark = Color3.fromRGB(255, 120, 85), Damage = Color3.fromRGB(255, 180, 110) },
	GomuWhip = { Spark = Color3.fromRGB(255, 185, 65), Damage = Color3.fromRGB(255, 220, 95), HeavyImpactFrame = true, HeavyDust = true },
	GomuYari = { Spark = Color3.fromRGB(255, 130, 165), Damage = Color3.fromRGB(255, 190, 212), HeavyImpactFrame = true, HeavyDust = true },
	-- Jotaro
	StarFinger = { Spark = Color3.fromRGB(165, 95, 255), Damage = Color3.fromRGB(205, 150, 255), HeavyImpactFrame = true },
	StarBreaker = { Spark = Color3.fromRGB(145, 75, 255), Damage = Color3.fromRGB(190, 130, 255), HeavyImpactFrame = true, HeavyDust = true },
	OraBarrage = { Spark = Color3.fromRGB(160, 85, 255), Damage = Color3.fromRGB(200, 140, 255) },
	StarInhale = { Spark = Color3.fromRGB(165, 215, 255), Damage = Color3.fromRGB(205, 235, 255) },
	-- Gon
	JajankenRock = { Spark = Color3.fromRGB(255, 185, 35), Damage = Color3.fromRGB(255, 215, 85), HeavyImpactFrame = true, HeavyDust = true },
	JajankenPaper = { Spark = Color3.fromRGB(255, 165, 45), Damage = Color3.fromRGB(255, 205, 105), HeavyImpactFrame = true },
	JajankenScissors = { Spark = Color3.fromRGB(255, 220, 70), Damage = Color3.fromRGB(255, 240, 125), HeavyImpactFrame = true },
	FloorFlip = { Spark = Color3.fromRGB(255, 190, 50), Damage = Color3.fromRGB(255, 225, 95), HeavyImpactFrame = true, HeavyDust = true },
	-- Sasuke
	SasukeShuriken = { Spark = Color3.fromRGB(165, 215, 255), Damage = Color3.fromRGB(205, 235, 255) },
	FireballJutsu = { Spark = Color3.fromRGB(255, 115, 30), Damage = Color3.fromRGB(255, 175, 55), HeavyImpactFrame = true, HeavyDust = true },
	Chidori = { Spark = Color3.fromRGB(92, 205, 255), Damage = Color3.fromRGB(220, 245, 255), HeavyImpactFrame = true, HeavyDust = true },
	ShishiRendan = { Spark = Color3.fromRGB(92, 185, 255), Damage = Color3.fromRGB(185, 225, 255), HeavyImpactFrame = true, HeavyDust = true },
	-- Utilitários [E]
	UtilityKunai = { Spark = Color3.fromRGB(255, 205, 125), Damage = Color3.fromRGB(255, 225, 155) },
	UtilityShuriken = { Spark = Color3.fromRGB(185, 225, 255), Damage = Color3.fromRGB(215, 240, 255) },
	KiBlast = { Spark = Color3.fromRGB(255, 210, 65), Damage = Color3.fromRGB(255, 230, 120) },
}

local SKILL_AUDIO: { [string]: SkillAudioRule } = {
	-- Natsu: mãos em chama = tocha/fogueira; Rugido = lança-chamas; explosão APENAS no dano do 3 e no final do 4
	IronFist = { Style = "Punch", Element = "Fire" },
	Roar = { Style = "Punch", Element = "None" },
	ExplodingFlameBlade = { Style = "Punch", Element = "Fire", ExplosionOnHeavy = true },
	WingAttack = { Style = "Punch", Element = "None" },
	-- Yuji: soco seco (BlackFlash usa PlayBlackFlash com som elétrico separado)
	DivergentFist = { Style = "Punch", Element = "Energy" },
	ManjiKick = { Style = "Punch", Element = "None" },
	ManjiDropkick = { Style = "Punch", Element = "Energy" },
	CursedRush = { Style = "Punch", Element = "None" },
	CursedSprint = { Style = "Punch", Element = "Energy" },
	-- Asta: cortes de espada de anime + camada AntiMagic
	BlackHurricane = { Style = "Slash", Element = "AntiMagic" },
	BlackSlash = { Style = "Slash", Element = "AntiMagic" },
	BlackMeteorite = { Style = "Slash", Element = "AntiMagic" },
	AntiMagicDeflect = { Style = "Slash", Element = "AntiMagic" },
	-- Goku: golpes marciais + pressão de Ki; explosão apenas em Kamehameha
	MeteorFlurry = { Style = "Punch", Element = "Energy" },
	KiBarrage = { Style = "Punch", Element = "Energy" },
	KaiokenAssault = { Style = "Punch", Element = "Energy" },
	Kamehameha = { Style = "Punch", Element = "Energy", ExplosionOnHeavy = true },
	-- Naruto: taijutsu seco / vento no Rasengan / chamas da Kyuubi
	UzumakiBarrage = { Style = "Punch", Element = "Wind" },
	CloneRush = { Style = "Punch", Element = "None" },
	Rasengan = { Style = "Punch", Element = "Wind", ExplosionOnHeavy = true },
	KyuubiFury = { Style = "Slash", Element = "Fire", ExplosionOnHeavy = true },
	FuumaShuriken = { Style = "Slash", Element = "Wind" },
	FuumaKick = { Style = "Punch", Element = "None" },
	FuumaKunai = { Style = "Slash", Element = "Wind" },
	KuramaStretchGrab = { Style = "Slash", Element = "Fire", ExplosionOnHeavy = true },
	KuramaStretchRasengan = { Style = "Punch", Element = "Fire", ExplosionOnHeavy = true },
	KuramaUndergroundGrab = { Style = "Punch", Element = "Fire", ExplosionOnHeavy = true },
	KuramaRushCombo = { Style = "Punch", Element = "Fire", ExplosionOnHeavy = true },
	KuramaRoar = { Style = "Punch", Element = "Fire", ExplosionOnHeavy = true },
	-- Ichigo: cortes de espada de anime + Reiatsu; explosão única disparada no clímax do GetsugaGround (3)
	ShunpoStrike = { Style = "Slash", Element = "Energy" },
	GetsugaTensho = { Style = "Slash", Element = "Energy" },
	GetsugaGround = { Style = "Slash", Element = "Energy" },
	ShunpoOrbit = { Style = "Slash", Element = "Energy" },
	-- Luffy: pressão de vento/borracha nos golpes elásticos
	GomuPistol = { Style = "Punch", Element = "Wind" },
	GomuBazooka = { Style = "Punch", Element = "Wind" },
	GomuGatling = { Style = "Punch", Element = "Wind" },
	GomuWhip = { Style = "Punch", Element = "Wind" },
	GomuYari = { Style = "Punch", Element = "Wind", ExplosionOnHeavy = true },
	-- Jotaro: impactos densos de Stand com pressão de energia
	StarFinger = { Style = "Punch", Element = "Energy" },
	StarBreaker = { Style = "Punch", Element = "Energy", ExplosionOnHeavy = true },
	OraBarrage = { Style = "Punch", Element = "Energy" },
	StarInhale = { Style = "Punch", Element = "Wind" },
	-- Gon: aura Nen dourada; explosão pesada em Pedra e Erguer o Piso
	JajankenRock = { Style = "Punch", Element = "Energy", ExplosionOnHeavy = true },
	JajankenPaper = { Style = "Punch", Element = "Energy", ExplosionOnHeavy = true },
	JajankenScissors = { Style = "Slash", Element = "Energy" },
	FloorFlip = { Style = "Punch", Element = "None", ExplosionOnHeavy = true },
	-- Sasuke: arremessos ninja, Bola de Fogo explosiva (explosão própria no SasukeFireballExplode), Chidori elétrico (som próprio no ChidoriImpact), Shishi Rendan taijutsu seco
	SasukeShuriken = { Style = "Slash", Element = "Wind" },
	FireballJutsu = { Style = "Punch", Element = "Fire" },
	Chidori = { Style = "Punch", Element = "Lightning" },
	ShishiRendan = { Style = "Punch", Element = "None" },
	-- Utilitários [E]
	UtilityKunai = { Style = "Slash", Element = "Wind" },
	UtilityShuriken = { Style = "Slash", Element = "Wind" },
	KiBlast = { Style = "Punch", Element = "Energy" },
}

local function getM1Palette(attCfg: CharacterRegistry.CharacterConfig, attacker: Model?, isFinisher: boolean): (Color3, Color3)
	local isAwk = attacker ~= nil and attacker:GetAttribute("Awakened") == true
	local style = attCfg.VFXStyle
	if style == "CursedEnergy" then
		return if isFinisher then Color3.fromRGB(45, 200, 255) else Color3.fromRGB(115, 230, 255),
			if isFinisher then Color3.fromRGB(95, 225, 255) else Color3.fromRGB(160, 240, 255)
	elseif style == "AntiMagic" then
		return if isFinisher then Color3.fromRGB(235, 30, 58) else Color3.fromRGB(255, 75, 98),
			if isFinisher then Color3.fromRGB(255, 50, 78) else Color3.fromRGB(255, 125, 145)
	elseif style == "SaiyanKi" then
		if isAwk or (attacker ~= nil and attacker:GetAttribute("GokuKaioken") == true) then
			return if isFinisher then Color3.fromRGB(255, 42, 55) else Color3.fromRGB(255, 95, 105),
				if isFinisher then Color3.fromRGB(255, 65, 80) else Color3.fromRGB(255, 150, 145)
		end
		return if isFinisher then Color3.fromRGB(255, 195, 45) else Color3.fromRGB(255, 225, 110),
			if isFinisher then Color3.fromRGB(255, 215, 65) else Color3.fromRGB(255, 240, 145)
	elseif style == "ShinobiChakra" then
		if isAwk then
			return if isFinisher then Color3.fromRGB(255, 45, 28) else Color3.fromRGB(255, 90, 55),
				if isFinisher then Color3.fromRGB(255, 75, 45) else Color3.fromRGB(255, 140, 90)
		end
		return if isFinisher then Color3.fromRGB(255, 145, 35) else Color3.fromRGB(145, 220, 255),
			if isFinisher then Color3.fromRGB(255, 175, 65) else Color3.fromRGB(255, 215, 130)
	elseif style == "Reiatsu" then
		if isAwk then
			return if isFinisher then Color3.fromRGB(235, 28, 56) else Color3.fromRGB(255, 75, 105),
				if isFinisher then Color3.fromRGB(255, 55, 85) else Color3.fromRGB(255, 125, 145)
		end
		return if isFinisher then Color3.fromRGB(55, 190, 255) else Color3.fromRGB(125, 220, 255),
			if isFinisher then Color3.fromRGB(95, 215, 255) else Color3.fromRGB(165, 235, 255)
	elseif style == "Rubber" then
		if isAwk then
			return if isFinisher then Color3.fromRGB(255, 75, 95) else Color3.fromRGB(255, 125, 140),
				if isFinisher then Color3.fromRGB(255, 120, 135) else Color3.fromRGB(255, 185, 195)
		end
		return if isFinisher then Color3.fromRGB(255, 155, 65) else Color3.fromRGB(255, 205, 125),
			if isFinisher then Color3.fromRGB(255, 195, 95) else Color3.fromRGB(255, 235, 175)
	elseif style == "StandViolet" then
		return if isFinisher then Color3.fromRGB(165, 85, 255) else Color3.fromRGB(195, 135, 255),
			if isFinisher then Color3.fromRGB(205, 145, 255) else Color3.fromRGB(225, 185, 255)
	elseif style == "NenAmber" then
		if isAwk then
			return if isFinisher then Color3.fromRGB(95, 255, 125) else Color3.fromRGB(165, 255, 175),
				if isFinisher then Color3.fromRGB(155, 255, 165) else Color3.fromRGB(215, 255, 205)
		end
		return if isFinisher then Color3.fromRGB(255, 185, 45) else Color3.fromRGB(255, 215, 95),
			if isFinisher then Color3.fromRGB(255, 220, 95) else Color3.fromRGB(255, 240, 155)
	elseif style == "UchihaLightning" then
		return if isFinisher then Color3.fromRGB(78, 175, 255) else Color3.fromRGB(145, 215, 255),
			if isFinisher then Color3.fromRGB(155, 225, 255) else Color3.fromRGB(210, 242, 255)
	end
	return if isFinisher then Color3.fromRGB(255, 85, 25) else Color3.fromRGB(255, 205, 105),
		if isFinisher then Color3.fromRGB(255, 95, 45) else Color3.fromRGB(255, 235, 130)
end

local function isSlashStyle(styleValue: string?, attacker: Instance?): boolean
	if styleValue == "Slash" then
		return true
	end
	if typeof(attacker) == "Instance" and attacker:IsA("Model") then
		local charId = attacker:GetAttribute("CharacterId") :: string?
		if charId == "Asta" or charId == "Ichigo" then
			return true
		end
		local attCfg = CharacterRegistry.Get(charId)
		return attCfg.AttackSoundStyle == "Slash"
	end
	return false
end

local function resolveCharacterAccentColor(attCfg: CharacterRegistry.CharacterConfig, charId: string?, isAwk: boolean): Color3
	if charId == "Dummy" then
		return Color3.fromRGB(255, 205, 115)
	elseif charId == "Naruto" and isAwk then
		return Color3.fromRGB(255, 58, 34)
	elseif charId == "Ichigo" and isAwk then
		return Color3.fromRGB(238, 32, 62)
	elseif charId == "Asta" and isAwk then
		return Color3.fromRGB(235, 32, 58)
	elseif charId == "Yuji" and isAwk then
		return Color3.fromRGB(255, 34, 64)
	elseif charId == "Goku" and isAwk then
		return Color3.fromRGB(255, 58, 72)
	elseif attCfg and typeof(attCfg.AccentColor) == "Color3" then
		return attCfg.AccentColor
	end
	return Color3.fromRGB(235, 245, 255)
end

local function isMasteryVariantActiveFor(character: Model?): boolean
	if performanceMode or not character then
		return false
	end
	local mLvl = character:GetAttribute("MasteryLevel")
	return typeof(mLvl) == "number" and mLvl >= 10 and character:GetAttribute("MasteryVariantEnabled") == true
end

local function resolveM1AndDashAccent(character: Model?, cfg: CharacterRegistry.CharacterConfig, charId: string?, isAwk: boolean): (Color3, Color3?)
	local base = resolveCharacterAccentColor(cfg, charId, isAwk)
	if isMasteryVariantActiveFor(character) then
		local vPrimary, vSecondary = AnimeVFX.GetMasteryVariantPalette(charId, base)
		return vPrimary, vSecondary
	end
	return base, nil
end

local clientUptiltToken = 0
local localAirSuspendUntil = 0

local function syncClientTempAirSuspend(character: Model, root: BasePart)
	local suspended = character:GetAttribute("AirSuspended") == true or os.clock() < localAirSuspendUntil
	if character:GetAttribute("PhysicsRagdoll") == true or character:GetAttribute("GrabLocked") == true then
		suspended = false
		localAirSuspendUntil = 0
	end
	local serverForce = root:FindFirstChild("AirSuspendForce")
	local tempForce = root:FindFirstChild("ClientTempAirSuspend")
	local tempAtt = root:FindFirstChild("ClientTempAirSuspendAtt")
	if not suspended or serverForce ~= nil then
		if tempForce then
			tempForce:Destroy()
		end
		if tempAtt then
			tempAtt:Destroy()
		end
		return
	end

	local mass = if root.AssemblyMass > 0.5 then root.AssemblyMass else 18

	local att: Attachment
	if tempAtt and tempAtt:IsA("Attachment") then
		att = tempAtt
	else
		local newAtt = Instance.new("Attachment")
		newAtt.Name = "ClientTempAirSuspendAtt"
		newAtt.Position = Vector3.zero
		newAtt.Parent = root
		att = newAtt
	end

	local vf: VectorForce
	if tempForce and tempForce:IsA("VectorForce") then
		vf = tempForce
	else
		local newVF = Instance.new("VectorForce")
		newVF.Name = "ClientTempAirSuspend"
		newVF.Attachment0 = att
		newVF.ApplyAtCenterOfMass = true
		newVF.RelativeTo = Enum.ActuatorRelativeTo.World
		newVF.Parent = root
		vf = newVF
	end
	vf.Force = Vector3.new(0, mass * Workspace.Gravity, 0)
end

local function runClientUptiltRise(character: Model, apexY: number, riseSpeed: number, riseTime: number)
	local hum = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root or hum.Health <= 0 then
		return
	end

	clientUptiltToken += 1
	local myToken = clientUptiltToken
	localAirSuspendUntil = os.clock() + 1.45

	local oldBV = root:FindFirstChild("ClientUptiltRiseBV")
	if oldBV then
		oldBV:Destroy()
	end

	-- Descola os pés do chão no dono da física para evitar que o estado Running prenda o jogador no piso
	root.CFrame = root.CFrame + Vector3.new(0, 0.90, 0)
	hum:ChangeState(Enum.HumanoidStateType.Freefall)
	syncClientTempAirSuspend(character, root)

	local needDist = math.max(2.0, apexY - root.Position.Y)
	local clampedTime = math.max(0.12, riseTime)
	local computedSpeed = math.clamp(math.max(riseSpeed, needDist / clampedTime), 64, 130)

	local curVel = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(curVel.X * 0.4, computedSpeed, curVel.Z * 0.4)

	local bv = Instance.new("BodyVelocity")
	bv.Name = "ClientUptiltRiseBV"
	bv.MaxForce = Vector3.new(0, 2.5e5, 0)
	bv.Velocity = Vector3.new(0, computedSpeed, 0)
	bv.Parent = root

	task.spawn(function()
		local started = os.clock()
		while character.Parent and root.Parent and hum.Parent and hum.Health > 0 and clientUptiltToken == myToken do
			if character:GetAttribute("PhysicsRagdoll") == true or character:GetAttribute("GrabLocked") == true then
				break
			end
			local elapsed = os.clock() - started
			local remY = apexY - root.Position.Y
			if remY <= 0.18 or elapsed >= clampedTime + 0.24 then
				break
			end
			bv.Velocity = Vector3.new(0, math.clamp(remY * 18, 14, computedSpeed), 0)
			local st = hum:GetState()
			if st == Enum.HumanoidStateType.Running or st == Enum.HumanoidStateType.Landed then
				hum:ChangeState(Enum.HumanoidStateType.Freefall)
			end
			syncClientTempAirSuspend(character, root)
			RunService.Heartbeat:Wait()
		end

		if bv.Parent then
			bv:Destroy()
		end
		if character.Parent and root.Parent and hum.Parent and hum.Health > 0 and clientUptiltToken == myToken then
			local endVel = root.AssemblyLinearVelocity
			if character:GetAttribute("PhysicsRagdoll") ~= true then
				local diffY = apexY - root.Position.Y
				if math.abs(diffY) > 0.20 and diffY > -4.0 and diffY < 16.0 then
					root.CFrame = root.CFrame + Vector3.new(0, diffY, 0)
				end
				root.AssemblyLinearVelocity = Vector3.new(endVel.X * 0.35, 0, endVel.Z * 0.35)
			end
			syncClientTempAirSuspend(character, root)
		end
	end)
end

local function runClientVictimFollowUptilt(character: Model, attacker: Model, predictedApexY: number, moveDuration: number)
	local hum = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local attRoot = attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root or not attRoot or hum.Health <= 0 then
		return
	end

	clientUptiltToken += 1
	local myToken = clientUptiltToken
	localAirSuspendUntil = os.clock() + 1.50

	for _, child in root:GetChildren() do
		if child:IsA("BodyVelocity") then
			child:Destroy()
		end
	end
	root.AssemblyLinearVelocity = Vector3.zero
	hum:ChangeState(Enum.HumanoidStateType.Freefall)
	syncClientTempAirSuspend(character, root)

	local startPos = root.Position
	local fallbackFwdRaw = Vector3.new(attRoot.CFrame.LookVector.X, 0, attRoot.CFrame.LookVector.Z)
	local fallbackFwd = if fallbackFwdRaw.Magnitude > 0.05 then fallbackFwdRaw.Unit else Vector3.new(0, 0, -1)

	task.spawn(function()
		local started = os.clock()
		local firstStep = true
		while character.Parent and root.Parent and hum.Parent and hum.Health > 0 and attacker.Parent and attRoot.Parent and clientUptiltToken == myToken do
			if character:GetAttribute("PhysicsRagdoll") == true or character:GetAttribute("GrabLocked") == true then
				break
			end
			if not firstStep and root.AssemblyLinearVelocity.Magnitude > 24 then
				break
			end
			firstStep = false

			local elapsed = os.clock() - started
			local alpha = math.clamp(elapsed / moveDuration, 0, 1)
			local eased = 1 - (1 - alpha) ^ 3

			local curAttPos = attRoot.Position
			local rawFwd = Vector3.new(attRoot.CFrame.LookVector.X, 0, attRoot.CFrame.LookVector.Z)
			local fwd = if rawFwd.Magnitude > 0.05 then rawFwd.Unit else fallbackFwd

			local predictedY = startPos.Y + (predictedApexY - startPos.Y) * eased
			local liveBlend = math.clamp((elapsed - 0.08) / math.max(0.08, moveDuration - 0.08), 0, 1)
			local desiredY = predictedY * (1 - liveBlend) + curAttPos.Y * liveBlend

			local targetGoal = Vector3.new(curAttPos.X + fwd.X * 3.8, desiredY, curAttPos.Z + fwd.Z * 3.8)
			local posXZ = Vector3.new(
				startPos.X + (targetGoal.X - startPos.X) * eased,
				desiredY,
				startPos.Z + (targetGoal.Z - startPos.Z) * eased
			)

			local lookAtAtt = Vector3.new(curAttPos.X, posXZ.Y, curAttPos.Z)
			if (lookAtAtt - posXZ).Magnitude > 0.1 then
				root.CFrame = CFrame.lookAt(posXZ, lookAtAtt)
			else
				root.CFrame = CFrame.new(posXZ)
			end
			root.AssemblyLinearVelocity = Vector3.zero
			syncClientTempAirSuspend(character, root)

			if alpha >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
	end)
end

combatVfxRemote.OnClientEvent:Connect(function(eventType: string, data: { [string]: any })
	if eventType == "M1Swing" and typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then
		local step = (data.ComboStep :: number?) or 1
		local variant = data.Variant :: string?
		local attackerModel = data.Attacker :: Model
		local attRoot = attackerModel:FindFirstChild("HumanoidRootPart") :: BasePart?
		local attCharId = attackerModel:GetAttribute("CharacterId") :: string?
		local isDummy = attCharId == "Dummy"
		local isAwk = attackerModel:GetAttribute("Awakened") == true
		local attCfg = if not isDummy then CharacterRegistry.Get(attCharId) else nil
		local isSword = (not isDummy)
			and (attCharId == "Asta" or attCharId == "Ichigo" or (attCfg ~= nil and attCfg.AttackSoundStyle == "Slash"))
		local isFinisher = step >= Constants.Combat.MaxCombo
		local isKuramaM1 = attCharId == "Naruto" and isAwk
		local swingElem: CombatSFX.ElementType = if isKuramaM1 then "Fire" else "None"

		-- 1) ÁUDIO SEMPRE PRIMEIRO (blindado contra qualquer erro de animação ou VFX)
		if attRoot then
			pcall(function()
				CombatSFX.PlaySwing(attRoot.Position, isSword or isKuramaM1, isFinisher, swingElem)
				if isFinisher then
					if isSword or isKuramaM1 then
						CombatSFX.PlaySwordDraw(attRoot.Position, if isKuramaM1 then "Fire" else "None")
					else
						CombatSFX.PlayGuardRaise(attRoot.Position)
					end
					if attCharId == "Natsu" or isKuramaM1 then
						CombatSFX.PlayNatsuHandIgnite(attRoot.Position)
					end
				end
			end)
		end

		-- 2) ANIMAÇÃO + VFX ISOLADOS EM task.spawn + pcall
		local parryCounter = data.ParryCounter == true
		local speedScale = (data.SpeedScale :: number?) or 1.0
		task.spawn(function()
			local okAnim, errAnim = pcall(function()
				R15Animator.PlayM1(attackerModel, step, variant, speedScale)
			end)
			if not okAnim then
				warn("[M1Swing Anim Error]", errAnim)
			end

			if not attRoot or not attRoot.Parent then
				return
			end

			local okVfx, errVfx = pcall(function()
				local swingTheme = CombatVFX.GetCharacterTheme(attackerModel, attCharId, isAwk)
				local resolvedAccent, variantSub = resolveM1AndDashAccent(attackerModel, attCfg :: any, attCharId, isAwk)
				local accentCol = resolvedAccent
				local mLvl = (attackerModel:GetAttribute("MasteryLevel") :: number?) or 0
				local counterGold: Color3? = if parryCounter then Color3.fromRGB(255, 224, 92) else nil
				if counterGold then
					accentCol = counterGold
					AnimeVFX.FlashCharacterRim(attackerModel, counterGold, 0.22)
				end

				if isKuramaM1 then
					if isFinisher then
						task.delay(0.08 / speedScale, function()
							if attRoot.Parent then
								pcall(function()
									local kCF = attRoot.CFrame * CFrame.new(0, 0.25, -3.5) * CFrame.Angles(0, 0, math.rad(-16))
									AnimeVFX.EmitTemplate("BetterSlash", kCF, counterGold or accentCol, variantSub or swingTheme.secondaryColor, 1.08)
									if mLvl >= 3 and not performanceMode then
										AnimeVFX.SpawnMasteryFinisherRing((attRoot.CFrame * CFrame.new(0, 0.25, -3.0)).Position, accentCol)
									end
								end)
							end
						end)
					else
						local slashAngles = { -26, 154, -8, 38 }
						local flipAng = slashAngles[((step - 1) % #slashAngles) + 1] or -20
						local kCF = attRoot.CFrame * CFrame.new(0, 0.2, -3.1) * CFrame.Angles(0, 0, math.rad(flipAng))
						AnimeVFX.EmitTemplate("RegularSlash", kCF, counterGold or accentCol, variantSub or swingTheme.secondaryColor, 1.04)
					end
				elseif isSword then
					local slashDelay = (if isFinisher then 0.12 else 0.04) / speedScale
					task.delay(slashDelay, function()
						if attackerModel.Parent and attRoot.Parent then
							pcall(function()
								local swordPrimary = counterGold or (if variantSub then accentCol else swingTheme.primaryColor)
								local swordSecondary = variantSub or swingTheme.secondaryColor
								if isFinisher then
									local finTilt = if attCharId == "Asta" then -84 else -14
									local finCF = attRoot.CFrame * CFrame.new(0, 0.28, -3.5) * CFrame.Angles(0, 0, math.rad(finTilt))
									AnimeVFX.EmitTemplate("BetterSlash", finCF, swordPrimary, swordSecondary, 1.12)
								else
									local swordAngles = if attCharId == "Asta" then { -42, 146, 4, 172 } else { -28, 156, 132, 8 }
									local ang = swordAngles[((step - 1) % #swordAngles) + 1] or -24
									local slashCF = attRoot.CFrame * CFrame.new(0, 0.25, -3.1) * CFrame.Angles(0, 0, math.rad(ang))
									AnimeVFX.EmitTemplate("RegularSlash", slashCF, swordPrimary, swordSecondary, 1.04)
								end
								if isFinisher and mLvl >= 3 and not performanceMode then
									AnimeVFX.SpawnMasteryFinisherRing((attRoot.CFrame * CFrame.new(0, 0.25, -3.0)).Position, swordPrimary)
								end
							end)
						end
					end)
				else
					local punchTilt = ({ -16, 164, 78, -42, 4 })[((step - 1) % 5) + 1] or 0
					local punchWindCF = attRoot.CFrame * CFrame.new(0, 0.25, -2.5) * CFrame.Angles(0, 0, math.rad(punchTilt))
					if isFinisher then
						task.delay(0.08 / speedScale, function()
							if attRoot.Parent then
								pcall(function()
									local pCF = attRoot.CFrame * CFrame.new(0, 0.25, -2.6) * CFrame.Angles(0, 0, math.rad(punchTilt))
									AnimeVFX.EmitTemplate("PunchWind", pCF, accentCol, variantSub or swingTheme.secondaryColor, 1.32)
									if mLvl >= 3 and not performanceMode then
										AnimeVFX.SpawnMasteryFinisherRing(pCF.Position, accentCol)
									end
								end)
							end
						end)
					else
						AnimeVFX.EmitTemplate("PunchWind", punchWindCF, accentCol, variantSub or swingTheme.secondaryColor, 1.0)
					end
				end
			end)
			if not okVfx then
				warn("[M1Swing VFX Error]", errVfx)
			end
		end)
	elseif eventType == "M1Hit" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local targetModel = data.Target :: Model
		local isFinisher = data.Finisher == true
		local noStun = data.NoStun == true
		local isCrit = data.Critical == true
		local hitstop = (data.Hitstop :: number?) or (if isCrit then 0.11 elseif isFinisher then 0.07 else 0.03)
		local attackerModel = if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then data.Attacker :: Model else nil
		local tgtRoot = targetModel:FindFirstChild("HumanoidRootPart") :: BasePart?

		local attCharId = if attackerModel then attackerModel:GetAttribute("CharacterId") :: string? else nil
		local isDummy = attCharId == "Dummy"
		local isAwk = attackerModel ~= nil and attackerModel:GetAttribute("Awakened") == true
		local attCfg = if attackerModel and not isDummy then CharacterRegistry.Get(attCharId) else getActiveConfig()
		local isSword = (not isDummy)
			and (attCharId == "Asta" or attCharId == "Ichigo" or attCfg.AttackSoundStyle == "Slash")
		local isKuramaM1 = (attCharId == "Naruto") and isAwk
		local attackStyle: CombatSFX.AttackStyle = if isKuramaM1 or isSword
			then "Slash"
			elseif isDummy then "Punch"
			else ((attCfg.AttackSoundStyle :: CombatSFX.AttackStyle?) or "Punch")
		local m1Elem: CombatSFX.ElementType = if isKuramaM1 then "Fire" else "None"

		-- 1) ÁUDIO DE ACERTO SEMPRE PRIMEIRO
		if attackerModel == localPlayer.Character and not noCooldowns and typeof(data.AttackerDashCooldownRemaining) == "number" then
			localDashReadyAt = os.clock() + (data.AttackerDashCooldownRemaining :: number)
		end
		if tgtRoot then
			pcall(function()
				CombatSFX.PlayImpact(tgtRoot.Position, {
					Style = attackStyle,
					Heavy = isFinisher,
					ComboStep = data.ComboStep :: number?,
					Element = m1Elem,
					HasExplosion = false,
				})
			end)
		end

		-- 2) HITSTOP, REAÇÃO DE ANIMAÇÃO, VFX E UI BLINDADOS
		task.spawn(function()
			local okHit, errHit = pcall(function()
				if attackerModel then
					R15Animator.TriggerHitstop(attackerModel, hitstop)
				end
				if not noStun then
					R15Animator.TriggerHitstop(targetModel, hitstop)
					R15Animator.PlayHitReaction(
						targetModel,
						(data.HitReaction :: string?) or (if data.AirSlam then "HitDown" elseif data.Uptilt or data.HighLauncher then "HitUppercut" else "HitGut"),
						if isFinisher then 0.24 else 0.17,
						true
					)
				else
					AnimeVFX.FlashCharacterRim(targetModel, Color3.fromRGB(220, 236, 255), 0.16)
				end

				if not isFinisher and data.Uptilt ~= true then
					local localChar = localPlayer.Character
					if localChar and (attackerModel == localChar or targetModel == localChar) and localChar:GetAttribute("AirSuspended") == true then
						local lRoot = localChar:FindFirstChild("HumanoidRootPart") :: BasePart?
						if lRoot and lRoot.AssemblyLinearVelocity.Y < -2 then
							local lv = lRoot.AssemblyLinearVelocity
							lRoot.AssemblyLinearVelocity = Vector3.new(lv.X * 0.5, 0, lv.Z * 0.5)
						end
					end
				end

				local color, dmgCol
				if isDummy then
					color = if isFinisher then Color3.fromRGB(255, 190, 80) else Color3.fromRGB(255, 225, 145)
					dmgCol = Color3.fromRGB(255, 230, 135)
				else
					color, dmgCol = getM1Palette(attCfg, attackerModel, isFinisher)
				end

				local m1Theme = CombatVFX.GetCharacterTheme(attackerModel, attCharId, isAwk)
				local accentCol, variantSub = resolveM1AndDashAccent(attackerModel, attCfg, attCharId, isAwk)
				local isParryCounterHit = data.ParryCounter == true
				if isParryCounterHit then
					accentCol = Color3.fromRGB(255, 224, 92)
					color = accentCol
				end
				local attMasteryLvl = if attackerModel then ((attackerModel:GetAttribute("MasteryLevel") :: number?) or 0) else 0
				AnimeVFX.FlashCharacterRim(targetModel, color, if isFinisher then 0.24 else 0.14)
				if tgtRoot then
					local attOrigin = if typeof(data.AttackerPos) == "Vector3"
						then (data.AttackerPos :: Vector3)
						elseif attackerModel and attackerModel.PrimaryPart then attackerModel.PrimaryPart.Position
						else (tgtRoot.Position - tgtRoot.CFrame.LookVector * 3.5)
					local strikeDelta = Vector3.new(tgtRoot.Position.X - attOrigin.X, (tgtRoot.Position.Y - attOrigin.Y) * 0.4, tgtRoot.Position.Z - attOrigin.Z)
					local strikeDir = if strikeDelta.Magnitude > 0.05 then strikeDelta.Unit else -tgtRoot.CFrame.LookVector
					local hitCF = CFrame.lookAt(tgtRoot.Position - strikeDir * 0.4, tgtRoot.Position + strikeDir)

					if attackStyle == "Slash" then
						local stepNum = (data.ComboStep :: number?) or 1
						local slashAngles = { -28, 152, -10, 42 }
						local sPrimary = if isParryCounterHit or variantSub then accentCol else m1Theme.primaryColor
						local sSecondary = variantSub or m1Theme.secondaryColor
						if isFinisher then
							AnimeVFX.EmitTemplate("BetterSlash", hitCF * CFrame.Angles(0, 0, math.rad(-18)), sPrimary, sSecondary, 0.98)
						else
							local ang = slashAngles[((stepNum - 1) % #slashAngles) + 1] or -24
							AnimeVFX.EmitTemplate("RegularSlash", hitCF * CFrame.Angles(0, 0, math.rad(ang)), sPrimary, sSecondary, 0.88)
						end
						if isCrit then
							AnimeVFX.EmitTemplate("Critical", CFrame.new(tgtRoot.Position), accentCol, Color3.new(1, 1, 1), 1.0)
						end
					else
						local pSecondary = if isParryCounterHit then accentCol else (variantSub or m1Theme.secondaryColor)
						local pScale = if isFinisher or isCrit then 1.38 elseif isParryCounterHit then 1.18 else 1.0
						AnimeVFX.EmitTemplate("Punch", CFrame.lookAt(tgtRoot.Position, tgtRoot.Position + strikeDir), accentCol, pSecondary, pScale)
						if isCrit then
							AnimeVFX.EmitTemplate("Critical", CFrame.new(tgtRoot.Position), accentCol, Color3.new(1, 1, 1), 1.0)
						end
					end
					if isFinisher and attMasteryLvl >= 3 and not performanceMode then
						AnimeVFX.SpawnMasteryFinisherRing(tgtRoot.Position, accentCol)
					end
				end
				if isFinisher and (data.Attacker == localPlayer.Character or targetModel == localPlayer.Character) then
					AnimeVFX.PlayImpactFrame(color, 0.045, false)
				end
				if isFinisher and tgtRoot then
					AnimeVFX.SpawnDustBurst(tgtRoot.Position - Vector3.new(0, 2.0, 0), nil, 5)
				end
				local cloneOwnerVal = if attackerModel then attackerModel:FindFirstChild("CloneOwner") else nil
				local isOwnClone = cloneOwnerVal ~= nil and cloneOwnerVal:IsA("ObjectValue") and cloneOwnerVal.Value == localPlayer.Character
				if (data.Attacker == localPlayer.Character or isOwnClone) and typeof(data.Damage) == "number" then
					local dmg = data.Damage :: number
					spawnDamageNumber(targetModel, dmg, dmgCol, isFinisher)
					if hudController then
						hudController.RegisterComboHit(dmg, color)
					end
				end
				if isLocalInvolved(attackerModel, targetModel) then
					if isFinisher or isCrit then
						pulseCombatFOV(if isCrit then -7.0 else -6.0, 0.05)
						shakeCamera(if isCrit then 1.05 else 0.72)
					else
						shakeCamera(0.22)
					end
				end
			end)
			if not okHit then
				warn("[M1Hit VFX/Anim Error]", errHit)
			end
		end)
	elseif eventType == "BlockedHit" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local targetModel = data.Target :: Model
		local tgtRoot = targetModel:FindFirstChild("HumanoidRootPart") :: BasePart?
		if tgtRoot then
			pcall(function()
				local blockedSword = isSlashStyle(data.Style :: string?, data.Attacker)
				CombatSFX.PlayBlock(tgtRoot.Position, false, blockedSword)
			end)
		end
		task.spawn(function()
			local okBlk, errBlk = pcall(function()
				spawnHitEffect(targetModel, Color3.fromRGB(110, 190, 255), false)
				AnimeVFX.SpawnBlockShield(targetModel, false)
				R15Animator.PlayHitReaction(targetModel, "BlockRecoil", 0.20, false)
				if data.FootSmoke == true then
					local pushDir = if typeof(data.PushDir) == "Vector3" then data.PushDir :: Vector3 else nil
					R15Animator.PlayBlockSkidSmoke(targetModel, pushDir)
				end
				if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") and data.SkillId == "ShunpoStrike" then
					lastShunpoCutAt[data.Attacker] = os.clock()
				end
				local cloneOwnerVal = if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model")
					then (data.Attacker :: Model):FindFirstChild("CloneOwner")
					else nil
				local isOwnClone = cloneOwnerVal ~= nil and cloneOwnerVal:IsA("ObjectValue") and cloneOwnerVal.Value == localPlayer.Character
				if (data.Attacker == localPlayer.Character or isOwnClone) and typeof(data.Damage) == "number" then
					spawnDamageNumber(targetModel, data.Damage :: number, Color3.fromRGB(135, 205, 255), false)
				end
				if data.Attacker == localPlayer.Character or targetModel == localPlayer.Character then
					shakeCamera(0.28)
				end
			end)
			if not okBlk then
				warn("[BlockedHit VFX/Anim Error]", errBlk)
			end
		end)
	elseif eventType == "Dash" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local dashChar = data.Character :: Model
		local dashCharId = dashChar:GetAttribute("CharacterId") :: string?
		local dashIsAwk = dashChar:GetAttribute("Awakened") == true
		local dashCfg = if dashCharId and dashCharId ~= "Dummy" then CharacterRegistry.Get(dashCharId) else nil
		if
			data.Soru == true
			and typeof(data.FromPos) == "Vector3"
			and typeof(data.ToPos) == "Vector3"
			and typeof(data.AimDir) == "Vector3"
		then
			local fromPos = data.FromPos :: Vector3
			local toPos = data.ToPos :: Vector3
			local aimDir = data.AimDir :: Vector3
			local vanishDur = (data.VanishDuration :: number?) or 0.11
			pcall(function()
				CombatSFX.PlayDash(fromPos, "Wind")
			end)
			task.delay(vanishDur, function()
				if dashChar.Parent then
					pcall(function()
						CombatSFX.PlaySwing(toPos, false, false, "Wind")
					end)
				end
			end)
			task.spawn(function()
				local okDash, errDash = pcall(function()
					R15Animator.PlaySoruDash(dashChar, fromPos, toPos, aimDir, vanishDur)
					local dashRoot = dashChar:FindFirstChild("HumanoidRootPart") :: BasePart?
					if dashRoot then
						local dashAccent = resolveM1AndDashAccent(dashChar, dashCfg :: any, dashCharId, dashIsAwk)
						local backCF = CFrame.lookAt(dashRoot.Position - aimDir.Unit * 1.15, dashRoot.Position - aimDir.Unit * 2.15)
						AnimeVFX.EmitTemplate("Dash", backCF, dashAccent, Color3.fromRGB(242, 248, 255), if data.DashCancel == true then 1.2 else 1.0)
					end
				end)
				if not okDash then
					warn("[Dash Soru VFX Error]", errDash)
				end
			end)
			if dashChar == localPlayer.Character then
				if not noCooldowns then
					localDashReadyAt = os.clock() + Constants.Movement.DashCooldown
				end
				kickFOV(if data.DashCancel then 9 else 8, 0.22)
				AnimeVFX.FlashSpeedLines(Color3.fromRGB(255, 168, 195), 0.20, 0.58)
			end
		else
			local dirLabel = (data.Direction :: string?) or "Forward"
			local dashRoot = dashChar:FindFirstChild("HumanoidRootPart") :: BasePart?
			if dashRoot then
				pcall(function()
					CombatSFX.PlayDash(dashRoot.Position, nil)
				end)
			end
			task.spawn(function()
				local okDash, errDash = pcall(function()
					R15Animator.PlayDash(dashChar, dirLabel)
					if dashRoot then
						local moveDir = if typeof(data.MoveDir) == "Vector3" and (data.MoveDir :: Vector3).Magnitude > 0.05
							then (data.MoveDir :: Vector3).Unit
							elseif dirLabel == "Back" then -dashRoot.CFrame.LookVector
							elseif dirLabel == "Left" then -dashRoot.CFrame.RightVector
							elseif dirLabel == "Right" then dashRoot.CFrame.RightVector
							else dashRoot.CFrame.LookVector
						local dashAccent = resolveM1AndDashAccent(dashChar, dashCfg :: any, dashCharId, dashIsAwk)
						local backCF = CFrame.lookAt(dashRoot.Position - moveDir * 1.15, dashRoot.Position - moveDir * 2.15)
						AnimeVFX.EmitTemplate("Dash", backCF, dashAccent, Color3.fromRGB(242, 248, 255), if data.DashCancel == true then 1.2 else 1.0)
					end
				end)
				if not okDash then
					warn("[Dash VFX Error]", errDash)
				end
			end)
			if dashChar == localPlayer.Character then
				if not noCooldowns then
					localDashReadyAt = os.clock() + Constants.Movement.DashCooldown
				end
				kickFOV(if data.DashCancel then 7 else 6, 0.26)
				AnimeVFX.FlashSpeedLines(getActiveConfig().AccentColor, 0.22, 0.45)
			end
		end
	elseif eventType == "DoubleJump" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		if data.Character ~= localPlayer.Character then
			R15Animator.PlayDoubleJump(data.Character, (data.Direction :: string?) or "Forward")
			local djRoot = data.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if djRoot then
				CombatSFX.PlayJump(djRoot.Position, true)
			end
		end
	elseif eventType == "SkillCooldown" and typeof(data.Slot) == "number" and typeof(data.Cooldown) == "number" then
		if hudController then
			hudController.StartCooldown(data.Slot :: number, data.Cooldown :: number)
		end
	elseif eventType == "SkillCast" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local skillId = (data.SkillId :: string?) or ""
		local dur = (data.Duration :: number?) or 1.28
		local windup = (data.Windup :: number?) or 0.28
		R15Animator.PlaySkill(data.Character, skillId, dur, windup, data.Jet == true)
		local castRoot = data.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if castRoot then
			local function isCharInterrupted(): boolean
				local st = data.Character:GetAttribute("State")
				return st == Constants.States.Stunned or st == Constants.States.Ragdolled
			end
			local function playAt(delaySec: number, fn: (Vector3) -> ())
				task.delay(delaySec, function()
					if castRoot.Parent and not isCharInterrupted() then
						fn(castRoot.Position)
					end
				end)
			end

			-- Natsu: volumes suaves/limpos só para ele — tocha/fogueira ao incendiar mãos e lança-chamas no 2 (sai junto/antes do fogo)
			if skillId == "Roar" then
				CombatSFX.PlayNatsuFlamethrowerIgnite(castRoot.Position)
				task.delay(math.max(0.05, windup - 0.15), function()
					if castRoot.Parent and not isCharInterrupted() then
						CombatSFX.StartNatsuFlamethrower(data.Character, "RoarFlamethrower", castRoot, math.max(0.45, dur - windup + 0.22), isCharInterrupted)
					end
				end)
			elseif skillId == "WingAttack" then
				CombatSFX.PlayNatsuHandIgnite(castRoot.Position)
				CombatSFX.StartNatsuCampfire(data.Character, "WingFire", castRoot, dur, 0.95, isCharInterrupted)
				playAt(1.48, function(p)
					CombatSFX.PlayDash(p, "Fire")
				end)
			elseif skillId == "IronFist" then
				CombatSFX.PlayNatsuHandIgnite(castRoot.Position)
				CombatSFX.StartNatsuCampfire(data.Character, "IronFire", castRoot, dur, 0.90, isCharInterrupted)
			elseif skillId == "ExplodingFlameBlade" then
				CombatSFX.PlayNatsuHandIgnite(castRoot.Position)
				CombatSFX.StartNatsuCampfire(data.Character, "EFBCast", castRoot, dur, 0.90, isCharInterrupted)

			-- Yuji: tensão corporal, acrobacia do Manji Kick e estática crescente do Black Flash
			elseif skillId == "DivergentFist" then
				CombatSFX.PlayGuardRaise(castRoot.Position)
				CombatSFX.PlayCharge(castRoot.Position, "Energy")
			elseif skillId == "ManjiKick" or skillId == "ManjiDropkick" then
				CombatSFX.PlayJump(castRoot.Position, true)
				playAt(math.max(0.10, windup * 0.65), function(p)
					CombatSFX.PlaySwing(p, false, true, "Wind")
				end)
			elseif skillId == "CursedRush" then
				CombatSFX.PlayGuardRaise(castRoot.Position)
				CombatSFX.PlayDash(castRoot.Position, "Energy")
			elseif skillId == "CursedSprint" then
				CombatSFX.PlayDash(castRoot.Position, "Energy")
			elseif skillId == "BlackFlash" then
				CombatSFX.PlayCharge(castRoot.Position, "Lightning")
				CombatSFX.StartLoop("BFCharge", data.Character, "WindGustLoop", castRoot, windup, 0.42, 1.36, isCharInterrupted)

			-- Asta: saque pesado da lâmina + pressão Anti-Magia desde t = 0 e cortes contínuos no furacão
			elseif skillId == "BlackHurricane" then
				CombatSFX.PlaySwordDraw(castRoot.Position, "AntiMagic")
				CombatSFX.StartLoop("HurricaneSpin", data.Character, "WindGustLoop", castRoot, dur, 0.66, 1.12, isCharInterrupted)
				for idx, delayT in { 0.16, 0.42, 0.68, 0.94 } do
					playAt(delayT, function(p)
						CombatSFX.PlaySwing(p, true, idx == 4, "AntiMagic")
					end)
				end
			elseif skillId == "BlackSlash" then
				CombatSFX.PlaySwordDraw(castRoot.Position, "AntiMagic")
				playAt(windup * 0.78, function(p)
					CombatSFX.PlaySwing(p, true, true, "AntiMagic")
				end)
			elseif skillId == "BlackMeteorite" then
				CombatSFX.PlayCharge(castRoot.Position, "AntiMagic")
				CombatSFX.PlaySwordDraw(castRoot.Position, "AntiMagic")
			elseif skillId == "AntiMagicDeflect" then
				CombatSFX.PlayGuardRaise(castRoot.Position)
				CombatSFX.PlaySwordDraw(castRoot.Position, "AntiMagic")

			-- Goku: pressão pura de Ki (zero eletricidade)
			elseif skillId == "MeteorFlurry" then
				CombatSFX.PlayCharge(castRoot.Position, "Energy")
				CombatSFX.StartLoop("MeteorFlurrySwing", data.Character, "AirWhooshLoop", castRoot, dur, 0.56, 1.32, isCharInterrupted)
			elseif skillId == "KiBarrage" or skillId == "KaiokenAssault" then
				CombatSFX.PlayCharge(castRoot.Position, "Energy")
				if skillId == "KaiokenAssault" then
					CombatSFX.StartLoop("KaiokenAura", data.Character, "WindGustLoop", castRoot, dur, 0.46, 1.28, isCharInterrupted)
				end
			elseif skillId == "GokuExhausted" then
				CombatSFX.StopLoop(data.Character, "GokuKaiokenAura", 0.2)

			-- Naruto: arrancada ágil inicial no Combo Uzumaki + fumaça/vórtice nas demais
			elseif skillId == "UzumakiBarrage" then
				CombatSFX.PlayGuardRaise(castRoot.Position)
			elseif skillId == "CloneRush" then
				CombatSFX.PlaySmokePoof(castRoot.Position)
				CombatSFX.PlayCharge(castRoot.Position, "Wind")
			elseif skillId == "Rasengan" then
				CombatSFX.PlayCharge(castRoot.Position, "Wind")
				CombatSFX.StartLoop("RasenganForm", data.Character, "AirWhooshLoop", castRoot, dur, 0.42, 1.05, isCharInterrupted)
			elseif skillId == "KyuubiFury" then
				CombatSFX.PlayCharge(castRoot.Position, "Fire")
				CombatSFX.StartLoop("KyuubiAura", data.Character, "FireStreamLoop", castRoot, dur, 0.44, 1.12, isCharInterrupted)
			elseif skillId == "FuumaShuriken" then
				CombatSFX.PlayGuardRaise(castRoot.Position)
				CombatSFX.PlayCharge(castRoot.Position, "Wind")
			elseif skillId == "FuumaThrow" then
				playAt(windup, function(p)
					CombatSFX.PlaySwing(p, true, true, "Wind")
				end)
			elseif skillId == "FuumaKick" then
				playAt(windup, function(p)
					CombatSFX.PlaySwing(p, false, true, "None")
				end)
			elseif skillId == "FuumaKunai" then
				playAt(windup, function(p)
					CombatSFX.PlaySwing(p, true, false, "Wind")
				end)
			elseif skillId == "KuramaStretchGrab" or skillId == "KuramaStretchRasengan" then
				CombatSFX.PlayCharge(castRoot.Position, "Fire")
				playAt(windup, function(p)
					CombatSFX.PlaySwing(p, skillId == "KuramaStretchGrab", true, "Fire")
				end)
			elseif skillId == "KuramaUndergroundGrab" then
				CombatSFX.PlayCharge(castRoot.Position, "Fire")
				playAt(windup, function(p)
					CombatSFX.PlayLand(p, true)
					CombatSFX.PlayDestruction(p, 0.7)
				end)
			elseif skillId == "KuramaRushCombo" then
				CombatSFX.PlayCharge(castRoot.Position, "Fire")
			elseif skillId == "KuramaRoar" then
				CombatSFX.PlayCharge(castRoot.Position, "Fire")

			-- Sasuke: saque de shuriken/kunai, puxão de fio ninja, Bola de Fogo, Chidori elétrico e Shishi Rendan
			elseif skillId == "SasukeShuriken" then
				CombatSFX.PlayGuardRaise(castRoot.Position)
			elseif skillId == "SasukeShotgunThrow" then
				playAt(windup, function(p)
					CombatSFX.PlaySwing(p, true, false, "Wind")
				end)
			elseif skillId == "SasukeFuumaThrow" then
				playAt(windup, function(p)
					CombatSFX.PlaySwing(p, true, true, "Wind")
				end)
			elseif skillId == "SasukeWirePull" then
				CombatSFX.PlaySwordDraw(castRoot.Position, "Wind")
				playAt(windup, function(p)
					CombatSFX.PlayDash(p, "Wind")
				end)
			elseif skillId == "FireballJutsu" then
				CombatSFX.PlayNatsuHandIgnite(castRoot.Position)
				playAt(windup, function(p)
					CombatSFX.PlayDash(p, "Fire")
					CombatSFX.PlaySwing(p, false, true, "Fire")
				end)
			elseif skillId == "Chidori" then
				CombatSFX.StartChidoriBuild(data.Character, castRoot, dur, isCharInterrupted)
			elseif skillId == "ShishiRendan" then
				CombatSFX.PlayGuardRaise(castRoot.Position)

			-- Ichigo: pressão de Reiatsu / saque da Zangetsu desde t = 0 + corte de chegada no Shunpo (se não houver hit antes)
			elseif skillId == "ShunpoStrike" then
				CombatSFX.PlaySwordDraw(castRoot.Position, "Energy")
				playAt(0.22, function(p)
					if (os.clock() - (lastShunpoCutAt[data.Character] or 0)) > 0.32 then
						CombatSFX.PlaySwing(p, true, true, "Energy")
					end
				end)
			elseif skillId == "GetsugaTensho" then
				CombatSFX.PlaySwordDraw(castRoot.Position, "Energy")
				CombatSFX.PlayCharge(castRoot.Position, "Energy")
				playAt(windup * 0.78, function(p)
					CombatSFX.PlaySwing(p, true, true, "Energy")
				end)
			elseif skillId == "GetsugaGround" then
				CombatSFX.PlaySwordDraw(castRoot.Position, "Energy")
				CombatSFX.PlayCharge(castRoot.Position, "Energy")
				playAt(0.28, function(p)
					CombatSFX.PlayImpact(p, { Style = "Slash", Heavy = false, Element = "Energy" })
				end)
				playAt(windup, function(p)
					CombatSFX.PlayExplosion(p, true, "Energy")
				end)
			elseif skillId == "ShunpoOrbit" then
				CombatSFX.PlaySwordDraw(castRoot.Position, "Energy")

			-- Luffy: estalo de borracha, rajada de vento e impacto elástico
			elseif skillId == "GomuPistol" then
				CombatSFX.PlayGuardRaise(castRoot.Position)
				playAt(windup, function(p)
					CombatSFX.PlaySwing(p, false, true, "Wind")
				end)
			elseif skillId == "GomuBazooka" then
				CombatSFX.PlayCharge(castRoot.Position, "Wind")
				playAt(windup, function(p)
					CombatSFX.PlaySwing(p, false, true, "Wind")
				end)
			elseif skillId == "GomuGatling" then
				CombatSFX.PlayGuardRaise(castRoot.Position)
				R15Animator.PlayGomuGatlingWindup(data.Character, windup, isCharInterrupted)
				CombatSFX.StartLoop("GomuGatling", data.Character, "AirWhooshLoop", castRoot, dur, 0.56, 1.38, isCharInterrupted)
			elseif skillId == "GomuWhip" then
				CombatSFX.PlayCharge(castRoot.Position, "Wind")
				playAt(windup, function(p)
					CombatSFX.PlaySwing(p, false, true, "Wind")
					if data.Character == localPlayer.Character then
						AnimeVFX.FlashSpeedLines(Color3.fromRGB(220, 240, 255), 0.22, 0.42)
					end
				end)
				playAt(windup + 0.14, function(p)
					CombatSFX.PlayDash(p, "Wind")
				end)
			elseif skillId == "GomuYari" then
				CombatSFX.PlayGuardRaise(castRoot.Position)

			-- Jotaro: manifestação do Star Platinum, rajada Ora e sucção de vento
			elseif skillId == "StarFinger" or skillId == "StarBreaker" then
				CombatSFX.PlayCharge(castRoot.Position, "Energy")
				playAt(windup, function(p)
					CombatSFX.PlaySwing(p, false, true, "Energy")
				end)
			elseif skillId == "OraBarrage" then
				CombatSFX.PlayCharge(castRoot.Position, "Energy")
				R15Animator.PlayOraBarrageWindup(data.Character, windup, isCharInterrupted)
				CombatSFX.StartLoop("OraBarrage", data.Character, "WindGustLoop", castRoot, dur, 0.58, 1.36, isCharInterrupted)
			elseif skillId == "StarInhale" then
				CombatSFX.StartLoop("StarInhale", data.Character, "WindGustLoop", castRoot, dur, 0.62, 0.72, isCharInterrupted)

			-- Gon: carga densa de Nen no Jajanken e arranque do chão
			elseif skillId == "JajankenRock" or skillId == "JajankenPaper" or skillId == "JajankenScissors" then
				CombatSFX.PlayCharge(castRoot.Position, "Energy")
				CombatSFX.StartLoop("JajankenCharge", data.Character, "WindGustLoop", castRoot, windup, 0.44, 1.25, isCharInterrupted)
				playAt(windup, function(p)
					CombatSFX.PlaySwing(p, skillId == "JajankenScissors", skillId ~= "JajankenPaper", "Energy")
				end)
			elseif skillId == "FloorFlip" then
				CombatSFX.PlayGuardRaise(castRoot.Position)
				CombatSFX.PlayCharge(castRoot.Position, "Energy")
			end
		end
		if data.Character == localPlayer.Character then
			if skillId == "Roar" or skillId == "BlackHurricane" or skillId == "GomuGatling" or skillId == "OraBarrage" then
				task.delay(windup, function()
					shakeCamera(0.45)
					kickFOV(5, 0.42)
				end)
			elseif skillId == "ManjiKick" or skillId == "BlackSlash" or skillId == "GetsugaTensho" or skillId == "JajankenScissors" then
				task.delay(windup, function()
					shakeCamera(0.6)
					kickFOV(6, 0.25)
				end)
			elseif skillId == "StarBreaker" or skillId == "GomuWhip" then
				task.delay(windup, function()
					shakeCamera(0.95)
					kickFOV(8, 0.26)
				end)
			elseif skillId == "GetsugaGround" then
				task.delay(0.28, function()
					shakeCamera(0.42)
				end)
				task.delay(windup, function()
					shakeCamera(1.35)
					kickFOV(10, 0.32)
				end)
			end
		end
	elseif eventType == "SkillStop" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local skillId = (data.SkillId :: string?) or ""
		local recovery = (data.Recovery :: number?) or 0.22
		R15Animator.StopSkill(data.Character, skillId, recovery)
		if (skillId == "GomuGatling" or skillId == "OraBarrage") and data.Interrupted ~= true then
			local stopRoot = data.Character:FindFirstChild("HumanoidRootPart")
			if stopRoot and stopRoot:IsA("BasePart") then
				CombatSFX.PlaySwing(stopRoot.Position, false, true, if skillId == "OraBarrage" then "Energy" else "Wind")
			end
		end
		if data.Character == localPlayer.Character and skillId == "ShunpoOrbit" then
			isOrbitingLocal = false
			localOrbit = nil
			local _, hum = getCharacterAndHumanoid()
			if hum then
				hum.AutoRotate = not isShiftLock
			end
		end
		-- Encerra qualquer loop contínuo do personagem se a skill terminar ou for interrompida
		CombatSFX.StopLoop(data.Character, nil, 0.14)
	elseif eventType == "SkillDashStart" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local skillId = (data.SkillId :: string?) or ""
		local dur = (data.Duration :: number?) or 0.42
		local dashRoot = data.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if dashRoot and skillId ~= "ShunpoStrike" then
			local dashRule = SKILL_AUDIO[skillId]
			CombatSFX.PlayDash(dashRoot.Position, if dashRule then dashRule.Element else nil)
		end
		R15Animator.PlaySkillDashStart(data.Character, skillId, dur, data.Critical == true, data.BurstTime :: number?)
		if data.Character == localPlayer.Character then
			local fovKick = if skillId == "BlackFlash" or skillId == "KaiokenAssault" then 10 elseif skillId == "UzumakiBarrage" or skillId == "ShishiRendan" then 6 elseif skillId == "KuramaRushCombo" then 9 else 8
			kickFOV(fovKick, if skillId == "UzumakiBarrage" or skillId == "ShishiRendan" then 0.25 else 0.35)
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
		local vis = SKILL_VISUALS[skillId]
		local sparkColor = if vis then vis.Spark else Color3.fromRGB(255, 110, 25)
		local dmgColor = if vis then vis.Damage else Color3.fromRGB(255, 150, 40)
		if typeof(data.Attacker) == "Instance" and (
			data.Attacker:GetAttribute("SharinganCopyNoCursed") == true
			or data.Attacker:GetAttribute("SharinganCopyNoSpecialVFX") == true
		) then
			sparkColor = Color3.fromRGB(235, 238, 245)
			dmgColor = Color3.fromRGB(255, 242, 220)
		end

		local tgtRoot = data.Target:FindFirstChild("HumanoidRootPart") :: BasePart?
		local attackerModel = if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then data.Attacker :: Model else nil
		local skillTheme = CombatVFX.GetCharacterTheme(attackerModel)
		local rule = SKILL_AUDIO[skillId]

		-- Áudio primeiro e protegido contra qualquer erro visual
		if tgtRoot then
			pcall(function()
				if skillId == "CursedRush" and isHeavy then
					CombatSFX.PlayBlackFlash(tgtRoot.Position, true)
				elseif skillId == "Roar" or (skillId == "WingAttack" and not isHeavy) then
					-- Ticks contínuos de fogo/queimadura: chiado sutil sem socos repetidos nem explosão
					CombatSFX.PlayNatsuBurnTick(tgtRoot.Position, skillId == "Roar" and isHeavy)
				else
					if skillId == "ShunpoStrike" then
						CombatSFX.PlaySwing(tgtRoot.Position, true, true, "None")
					end
					CombatSFX.PlayImpact(tgtRoot.Position, {
						Style = if rule then rule.Style else "Punch",
						Heavy = isHeavy,
						Element = if rule then rule.Element else "None",
						HasExplosion = isHeavy and rule ~= nil and rule.ExplosionOnHeavy == true,
						ExplosionScale = if skillId == "ExplodingFlameBlade" then 0.54 else 1.0,
					})
				end
			end)
		end

		task.spawn(function()
			local okSkill, errSkill = pcall(function()
				AnimeVFX.FlashCharacterRim(data.Target, sparkColor, if isHeavy then 0.26 else 0.14)
				if tgtRoot then
					local attRoot = if attackerModel then attackerModel:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
					local hitDir = if attRoot
						then Vector3.new(tgtRoot.Position.X - attRoot.Position.X, (tgtRoot.Position.Y - attRoot.Position.Y) * 0.4, tgtRoot.Position.Z - attRoot.Position.Z)
						else -tgtRoot.CFrame.LookVector
					local safeDir = if hitDir.Magnitude > 0.05 then hitDir.Unit else -tgtRoot.CFrame.LookVector
					local hitCF = CFrame.lookAt(tgtRoot.Position - safeDir * 0.35, tgtRoot.Position + safeDir)

					if rule and rule.Style == "Slash" then
						if isHeavy or skillId == "BlackSlash" or skillId == "GetsugaTensho" or skillId == "ShunpoStrike" or skillId == "GetsugaGround" then
							CombatVFX.BetterSlash(hitCF * CFrame.Angles(0, 0, math.rad(28)), skillTheme, 1.15)
						else
							CombatVFX.RegularSlash(hitCF, skillTheme, 1.0, (math.random() - 0.5) * 90)
						end
					else
						CombatVFX.PunchWithWind(hitCF, safeDir, skillTheme, isHeavy)
					end
					if isHeavy then
						CombatVFX.CriticalVFX(tgtRoot.Position, skillTheme, "Default", attackerModel, data.Target)
					end
				else
					spawnHitEffect(data.Target, sparkColor, isHeavy)
				end

				if skillId == "BlackSlash" or (skillId == "BlackHurricane" and isHeavy) then
					AstaVFX.SpawnBlackSlashImpact(data.Target)
				elseif skillId == "ShunpoStrike" then
					if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then
						lastShunpoCutAt[data.Attacker] = os.clock()
					end
				elseif skillId == "Rasengan" then
					local isRed = typeof(data.Attacker) == "Instance" and data.Attacker:GetAttribute("Awakened") == true
					NarutoVFX.SpawnRasenganImpact(data.Target, isRed)
				end

				if tgtRoot and isHeavy and vis and vis.HeavyDust then
					AnimeVFX.SpawnDustBurst(tgtRoot.Position - Vector3.new(0, 2.0, 0), nil, 5)
				end
			end)
			if not okSkill then
				warn("[SkillHit VFX Error]", errSkill)
			end
		end)

		if data.Attacker == localPlayer.Character then
			if isHeavy and vis and vis.HeavyImpactFrame then
				AnimeVFX.PlayImpactFrame(sparkColor, 0.05, false)
			end
			if typeof(data.Damage) == "number" then
				local dmg = data.Damage :: number
				spawnDamageNumber(data.Target, dmg, dmgColor, isHeavy)
				if hudController then
					hudController.RegisterComboHit(dmg, dmgColor)
				end
			end
			if isHeavy then
				shakeCamera(0.65)
			end
		end
	elseif eventType == "DivergentEcho" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local suppressCursed = typeof(data.Attacker) == "Instance" and data.Attacker:GetAttribute("SharinganCopyNoCursed") == true
		if not suppressCursed then
			YujiVFX.SpawnDivergentEchoBurst(data.Target)
		else
			spawnHitEffect(data.Target, Color3.fromRGB(235, 238, 245), true)
		end
		local tgtRoot = data.Target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if tgtRoot then
			CombatSFX.PlayImpact(tgtRoot.Position, {
				Style = "Punch",
				Heavy = true,
				Element = if suppressCursed then "None" else "Energy",
				HasExplosion = false,
			})
		end
		if data.Attacker == localPlayer.Character or data.Target == localPlayer.Character then
			shakeCamera(0.85)
			kickFOV(5, 0.22)
		end
		if data.Attacker == localPlayer.Character and typeof(data.Damage) == "number" then
			local dmg = data.Damage :: number
			local echoColor = if suppressCursed then Color3.fromRGB(255, 242, 220) else Color3.fromRGB(120, 240, 255)
			spawnDamageNumber(data.Target, dmg, echoColor, true)
			if hudController then
				hudController.RegisterComboHit(dmg, echoColor)
			end
		end
	elseif eventType == "BlackFlashArm" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		if data.Character == localPlayer.Character then
			local armDur = (data.Duration :: number?) or 0.35
			blackFlashWatchUntil = os.clock() + armDur
			blackFlashWindowUntil = 0
		end
	elseif eventType == "BlackFlashWindow" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local dur = (data.Duration :: number?) or 0.14
		YujiVFX.SpawnBlackFlashTimingRing(data.Character, dur)
		if data.Character == localPlayer.Character then
			blackFlashWatchUntil = 0
			blackFlashWindowUntil = os.clock() + dur + 0.015
		end
		if hudController then
			hudController.ShowBlackFlashPrompt(dur)
		end
	elseif eventType == "BlackFlashCritArmed" then
		blackFlashWindowUntil = 0
		blackFlashWatchUntil = 0
		if hudController then
			hudController.ShowBlackFlashArmed()
		end
	elseif eventType == "BlackFlashMissed" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		if data.Character == localPlayer.Character then
			blackFlashWindowUntil = 0
			blackFlashWatchUntil = 0
		end
	elseif eventType == "BlackFlashHit" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local targetModel = data.Target :: Model
		local isCrit = data.Critical == true
		local bfHitstop = (data.Hitstop :: number?) or Constants.Combat.YujiBlackFlashHitstop
		local tgtRoot = targetModel:FindFirstChild("HumanoidRootPart") :: BasePart?
		local attackerModel = if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then data.Attacker :: Model else nil
		if tgtRoot then
			pcall(function()
				CombatSFX.PlayBlackFlash(tgtRoot.Position, true)
			end)
		end
		task.spawn(function()
			local okBf, errBf = pcall(function()
				if attackerModel then
					R15Animator.TriggerHitstop(attackerModel, bfHitstop)
				end
				R15Animator.TriggerHitstop(targetModel, bfHitstop)
				if data.NoStun ~= true then
					R15Animator.PlayHitReaction(targetModel, if data.Finisher then "HitDown" else "HitGut", bfHitstop + 0.08, true)
				end
				if tgtRoot then
					local bfCrimson = Color3.fromRGB(255, 22, 52)
					AnimeVFX.SpawnCriticalImpact(tgtRoot.Position, bfCrimson, "BlackFlash", attackerModel, targetModel)
				end
				if data.Attacker == localPlayer.Character and typeof(data.Damage) == "number" then
					local dmg = data.Damage :: number
					local bfColor = if isCrit then Color3.fromRGB(255, 35, 70) else Color3.fromRGB(255, 95, 115)
					spawnDamageNumber(targetModel, dmg, bfColor, true, if isCrit then Localization.T("Popup_Crit") else nil)
					if hudController then
						hudController.RegisterComboHit(dmg, bfColor)
					end
				end
				if isLocalInvolved(attackerModel, targetModel) then
					pulseCombatFOV(-7.0, 0.05)
					shakeCamera(1.15)
				end
			end)
			if not okBf then
				warn("[BlackFlashHit VFX/Anim Error]", errBf)
			end
		end)
	elseif eventType == "AntiMagicSlashWave"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local dist = (data.Distance :: number?) or 46
		local dur = (data.Duration :: number?) or 0.56
		CombatSFX.PlaySwing(data.StartPos :: Vector3, true, true, "AntiMagic")
		R15Animator.PlayAntiMagicSlashWave(data.StartPos :: Vector3, data.AimDir :: Vector3, dist, dur, data.ProjId :: string?)
	elseif eventType == "KiShot"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local dist = (data.Distance :: number?) or 54
		local dur = (data.Duration :: number?) or 0.38
		local isBig = data.Big == true
		CombatSFX.PlaySwing(data.StartPos :: Vector3, false, isBig, "Energy")
		R15Animator.PlayKiShot(data.StartPos :: Vector3, data.AimDir :: Vector3, dist, dur, data.Kaioken == true, data.ProjId :: string?, isBig)
	elseif eventType == "ProjectileCancel" and typeof(data.ProjId) == "string" then
		R15Animator.CancelProjectile(data.ProjId :: string, if typeof(data.HitPos) == "Vector3" then data.HitPos else nil)
	elseif eventType == "ProjectileClash" and typeof(data.Pos) == "Vector3" then
		local pos = data.Pos :: Vector3
		local col = if typeof(data.Color) == "Color3" then (data.Color :: Color3) else Color3.fromRGB(255, 200, 110)
		local isErase = data.AntiMagicErase == true
		local clashKind = (data.ClashKind :: string?) or "Standard"
		if clashKind == "Metal" then
			CombatSFX.PlayMetalClash(pos)
			AnimeVFX.SpawnMetalClash(pos)
		elseif clashKind == "MetalMixed" then
			CombatSFX.PlayMetalMixedClash(pos)
			AnimeVFX.SpawnMetalClash(pos)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(pos), 0.7, 6.2, 0.5, col, 0.22)
		else
			CombatSFX.PlayExplosion(pos, false, if isErase then "AntiMagic" else "Energy", 0.58)
			AnimeVFX.SpawnCelBurst(pos, 1.8, if isErase then 8.5 else 11.0, Color3.fromRGB(255, 240, 210), col, 0.28, 16)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(pos), 1.0, 10.5, 0.75, col, 0.28)
			AnimeVFX.SpawnSparkShards(pos, 10, Color3.fromRGB(255, 245, 220), col, 38, 0.45, 0.1)
		end
		if typeof(data.CancelledIds) == "table" then
			for _, id in (data.CancelledIds :: { string }) do
				R15Animator.CancelProjectile(id, pos)
			end
		end
	elseif eventType == "UtilitySync" then
		if hudController then
			if data.Reset == true then
				hudController.SyncUtilityState(nil, 1, 15, {})
			else
				hudController.SyncUtilityState(
					data.UtilityId :: string?,
					(data.MaxCharges :: number?) or 1,
					(data.Cooldown :: number?) or 15,
					if typeof(data.RemDurations) == "table" then (data.RemDurations :: { number }) else {}
				)
			end
		end
	elseif eventType == "UtilityCast" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local uKind = (data.Kind :: string?) or "ThrowRight"
		local uDur = (data.Duration :: number?) or 0.22
		local uElem = ((data.Element :: string?) or "Wind") :: CombatSFX.ElementType
		local uRoot = data.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if uRoot then
			CombatSFX.PlaySwing(uRoot.Position, uKind == "ThrowRight", false, uElem)
		end
		R15Animator.PlayUpperBodyAction(data.Character, uKind, uDur)
	elseif
		eventType == "UtilityMetalThrow"
		and typeof(data.ProjId) == "string"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		R15Animator.PlayUtilityMetalThrow(
			data.ProjId :: string,
			data.IsKunai == true,
			data.StartPos :: Vector3,
			data.AimDir :: Vector3,
			(data.Distance :: number?) or 88,
			(data.Duration :: number?) or 0.67,
			data.IsRed == true
		)
	elseif eventType == "UtilityKiChargeStart" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local uRoot = data.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if uRoot then
			CombatSFX.PlayCharge(uRoot.Position, "Energy")
		end
		R15Animator.PlayUtilityKiCharge(data.Character, true, data.MaxHold :: number?, data.Kaioken == true, data.ReadyHold :: number?)
	elseif eventType == "UtilityKiChargeEnd" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		if data.Character == localPlayer.Character then
			heldSkillSlots[0] = false
		end
		R15Animator.PlayUtilityKiCharge(data.Character, false)
	elseif eventType == "AstaDeflect" and typeof(data.Defender) == "Instance" and data.Defender:IsA("Model") and typeof(data.Pos) == "Vector3" then
		local pos = data.Pos :: Vector3
		CombatSFX.PlaySwing(pos, true, data.Reflected == true, "AntiMagic")
		CombatSFX.PlayGuardRaise(pos)
		R15Animator.PlayAstaDeflect(data.Defender, pos, data.Reflected == true)
		if data.Defender == localPlayer.Character then
			shakeCamera(0.75)
			kickFOV(5, 0.20)
		end
	elseif eventType == "KamehamehaCharge" and typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then
		local maxHold = (data.MaxHold :: number?) or 3.0
		local attRoot = data.Attacker:FindFirstChild("HumanoidRootPart") :: BasePart?
		if attRoot then
			CombatSFX.PlayCharge(attRoot.Position, "Energy")
			CombatSFX.StartLoop("KamehamehaCharge", data.Attacker, "EnergyBeamLoop", attRoot, maxHold, 0.52, 1.18, function()
				local st = (data.Attacker :: Model):GetAttribute("State")
				return st == Constants.States.Stunned or st == Constants.States.Ragdolled
			end)
		end
		if data.Attacker == localPlayer.Character then
			kameCamMode = "Charge"
			kameCamStartAt = os.clock()
			kameCamDuration = maxHold
			kameCamOwner = data.Attacker
		end
		R15Animator.PlayKamehamehaCharge(data.Attacker, maxHold)
	elseif eventType == "KamehamehaChargeEnd" and typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then
		CombatSFX.StopLoop(data.Attacker, "KamehamehaCharge", 0.08)
		if data.Attacker == localPlayer.Character and data.Aborted == true and kameCamMode == "Charge" then
			kameCamMode = "None"
			kameCamOwner = nil
		end
		R15Animator.StopKamehamehaCharge(data.Attacker, data.Aborted == true)
	elseif eventType == "KamehamehaStart"
		and typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model")
		and typeof(data.OriginPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local originPos = data.OriginPos :: Vector3
		local chargeTime = (data.ChargeTime :: number?) or 0
		local range = (data.Range :: number?) or 54
		local dur = (data.Duration :: number?) or 2.0
		local scaleMult = data.ScaleMult :: number?
		local exactDiam = data.BeamDiam :: number?
		local wallStopPos = if typeof(data.WallStopPos) == "Vector3" then data.WallStopPos else nil
		local wallStopNormal = if typeof(data.WallStopNormal) == "Vector3" then data.WallStopNormal else nil
		CombatSFX.StopLoop(data.Attacker, "KamehamehaCharge", 0.05)
		R15Animator.PlayKamehameha(data.Attacker, originPos, data.AimDir :: Vector3, chargeTime, range, dur, scaleMult, exactDiam, wallStopPos, wallStopNormal)
		local function launchBeamAudio()
			CombatSFX.PlayExplosion(originPos, true, "Energy")
			CombatSFX.StartLoop("KamehamehaBeam", data.Attacker, "EnergyBeamLoop", originPos, dur, 0.78, 0.96)
			if data.Attacker == localPlayer.Character then
				kameCamMode = "Fire"
				kameCamStartAt = os.clock()
				kameCamDuration = dur
				kameCamOwner = data.Attacker
				shakeCamera(1.45)
			end
		end
		if chargeTime <= 0.01 then
			launchBeamAudio()
		else
			CombatSFX.PlayCharge(originPos, "Energy")
			task.delay(chargeTime, launchBeamAudio)
		end
	elseif eventType == "GokuKaiokenStart" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local dur = (data.Duration :: number?) or 15.0
		R15Animator.PlayKaiokenStart(data.Character, dur)
		local kRoot = data.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if kRoot then
			CombatSFX.PlayCharge(kRoot.Position, "Energy")
		end
		if data.Character == localPlayer.Character then
			shakeCamera(0.95)
			kickFOV(9, 0.32)
		end
	elseif eventType == "GokuKaiokenEnd" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		CombatSFX.StopLoop(data.Character, "GokuKaiokenAura", 0.20)
	elseif eventType == "GokuSuperSpeedStart" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local dur = (data.Duration :: number?) or 5.0
		R15Animator.PlaySuperSpeedStart(data.Character, dur)
		local sRoot = data.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if sRoot then
			CombatSFX.PlayDash(sRoot.Position, "Wind")
		end
		if data.Character == localPlayer.Character then
			kickFOV(8, 0.25)
			AnimeVFX.FlashSpeedLines(Color3.fromRGB(24, 24, 30), 0.30, 0.55)
		end
	elseif eventType == "GokuSuperSpeedEnd" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		-- Atributo GokuSuperSpeed limpa a aura visual e devolve transparência automaticamente
	elseif eventType == "GokuSpeedDodge" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local side = (data.Side :: string?) or "Left"
		local style = (data.Style :: string?) or "LeanBack"
		local dur = (data.Duration :: number?) or 0.24
		R15Animator.PlaySpeedDodge(data.Target, side, dur, style, data.SuppressVFX == true)
		local dRoot = data.Target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if dRoot then
			CombatSFX.PlaySwing(dRoot.Position, false, false, "Wind")
		end
		if data.Target == localPlayer.Character then
			applySasukeCounterSpeedBoost()
		end
	elseif eventType == "GokuTeleportFlash"
		and typeof(data.FromPos) == "Vector3"
		and typeof(data.ToPos) == "Vector3"
	then
		CombatSFX.PlayDash(data.FromPos :: Vector3, nil)
		CombatSFX.PlayDash(data.ToPos :: Vector3, nil)
		GokuVFX.SpawnTeleportFlash(data.FromPos :: Vector3, data.ToPos :: Vector3)
		if data.Attacker == localPlayer.Character then
			kickFOV(9, 0.22)
		end
	elseif eventType == "KaiokenTeleportStep"
		and typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model")
		and typeof(data.FromPos) == "Vector3"
		and typeof(data.ToPos) == "Vector3"
	then
		local fromPos = data.FromPos :: Vector3
		local toPos = data.ToPos :: Vector3
		local isFinal = data.IsFinal == true
		GokuVFX.SpawnKaiokenZigZagStep(data.Attacker, fromPos, toPos, isFinal)
		CombatSFX.PlayDash(toPos, "Energy")
		if data.Attacker == localPlayer.Character then
			kickFOV(if isFinal then 8 else 4, 0.14)
		end
	elseif eventType == "SpiritBomb"
		and typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model")
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.ImpactPos) == "Vector3"
	then
		local startPos = data.StartPos :: Vector3
		local impactPos = data.ImpactPos :: Vector3
		local chargeTime = (data.ChargeTime :: number?) or 0.68
		local travelTime = (data.TravelTime :: number?) or 0.44
		CombatSFX.PlayCharge(startPos, "Energy")
		CombatSFX.StartLoop("SpiritBombHum", data.Attacker, "EnergyBeamLoop", startPos, chargeTime + travelTime, 0.56, 0.88)
		R15Animator.PlaySpiritBomb(data.Attacker, chargeTime, startPos, impactPos, travelTime)
		task.delay(chargeTime + travelTime, function()
			CombatSFX.PlayExplosion(impactPos, true, "Energy")
			if data.Attacker == localPlayer.Character then
				shakeCamera(1.55)
				kickFOV(11, 0.38)
			end
		end)
	elseif eventType == "CloneSmoke" and typeof(data.Position) == "Vector3" then
		local pos = data.Position :: Vector3
		NarutoVFX.SpawnSmokePoof(pos, (data.Scale :: number?) or 1.15)
		CombatSFX.PlaySmokePoof(pos)
	elseif eventType == "RasenganReady" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local dur = (data.Duration :: number?) or 5.0
		R15Animator.PlayRasenganReady(data.Character, dur)
		local rRoot = data.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if rRoot then
			CombatSFX.StartLoop("RasenganSpin", data.Character, "AirWhooshLoop", rRoot, dur, 0.62, 1.18, function()
				return not data.Character.Parent
			end)
		end
		if data.Character == localPlayer.Character then
			kickFOV(5, 0.30)
		end
	elseif eventType == "RasenganExpire" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		CombatSFX.StopLoop(data.Character, "RasenganSpin", 0.15)
		R15Animator.PlayRasenganExpire(data.Character, data.Shrink == true)
	elseif eventType == "RasenganHitLaunch" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local dur = (data.Duration :: number?) or 0.72
		R15Animator.PlayRasenganSpin(data.Target, dur, data.IsRed == true)
		local tRoot = data.Target:FindFirstChild("HumanoidRootPart") :: BasePart?
		if tRoot then
			CombatSFX.StartLoop("RasenganLaunchWhoosh", data.Target, "WindGustLoop", tRoot, dur, 0.56, 1.24, function()
				return not data.Target.Parent
			end)
		end
	elseif eventType == "RasenganWallImpact" and typeof(data.HitPos) == "Vector3" and typeof(data.WallNormal) == "Vector3" then
		local hitPos = data.HitPos :: Vector3
		local wallNormal = data.WallNormal :: Vector3
		R15Animator.PlayRasenganWallImpact(hitPos, wallNormal, data.WallColor, data.WallMaterial, data.IsRed == true)
		local elem = if data.IsRed == true then "Fire" else "Wind"
		CombatSFX.PlayImpact(hitPos, { Style = "Explosion", Heavy = true, HasExplosion = true, Element = elem })
		CombatSFX.PlayExplosion(hitPos, true, elem)
		local localRoot = if localPlayer.Character then localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if data.Target == localPlayer.Character or (localRoot and (localRoot.Position - hitPos).Magnitude <= 55) then
			shakeCamera(1.55)
			kickFOV(10, 0.34)
		end
	elseif eventType == "ChidoriReady" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local dur = (data.Duration :: number?) or 5.0
		R15Animator.PlayChidoriReady(data.Character, dur)
		local cRoot = data.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if cRoot then
			CombatSFX.StartChidoriRunChirps(data.Character, cRoot, dur)
		end
		if data.Character == localPlayer.Character then
			kickFOV(6, 0.30)
		end
	elseif eventType == "ChidoriExpire" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		CombatSFX.StopChidoriChirps(data.Character)
		R15Animator.PlayChidoriExpire(data.Character, data.Shrink == true)
	elseif eventType == "ChidoriImpact"
		and typeof(data.Target) == "Instance"
		and data.Target:IsA("Model")
		and typeof(data.Position) == "Vector3"
	then
		local hitPos = data.Position :: Vector3
		local aimDir = if typeof(data.AimDir) == "Vector3" then data.AimDir :: Vector3 else Vector3.new(0, 0, -1)
		R15Animator.PlayChidoriImpact(data.Target :: Model, hitPos, aimDir)
		CombatSFX.PlayChidoriStrike(hitPos)
		local localRoot = if localPlayer.Character then localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if data.Attacker == localPlayer.Character or data.Target == localPlayer.Character or (localRoot and (localRoot.Position - hitPos).Magnitude <= 55) then
			shakeCamera(1.60)
			kickFOV(11, 0.36)
		end
	elseif eventType == "SasukeShotgunStart"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.Items) == "table"
	then
		local startPos = data.StartPos :: Vector3
		CombatSFX.PlayDash(startPos, "Wind")
		R15Animator.PlaySasukeShotgunStart(
			startPos,
			(data.Distance :: number?) or 48,
			(data.Duration :: number?) or 0.62,
			data.Items :: { { ProjId: string, Origin: Vector3?, Dir: Vector3, IsKunai: boolean } }
		)
	elseif eventType == "SasukeShotgunProjEnd" and typeof(data.ProjId) == "string" then
		R15Animator.StopSasukeShotgunProjectile(data.ProjId :: string, if typeof(data.HitPos) == "Vector3" then data.HitPos else nil)
	elseif eventType == "SasukeFuumaStart"
		and typeof(data.ProjId) == "string"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local startPos = data.StartPos :: Vector3
		CombatSFX.PlayDash(startPos, "Wind")
		R15Animator.PlaySasukeFuumaStart(
			data.ProjId :: string,
			startPos,
			data.AimDir :: Vector3,
			(data.Distance :: number?) or 84,
			(data.Duration :: number?) or 1.31
		)
	elseif eventType == "SasukeFuumaStick"
		and typeof(data.ProjId) == "string"
		and typeof(data.Target) == "Instance" and data.Target:IsA("Model")
		and typeof(data.AimDir) == "Vector3"
	then
		R15Animator.StickSasukeFuumaProjectile(
			data.ProjId :: string,
			data.Target :: Model,
			data.AimDir :: Vector3,
			(data.Duration :: number?) or 0.65
		)
	elseif eventType == "SasukeFuumaGrindTick" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local tModel = data.Target :: Model
		local aimDir = if typeof(data.AimDir) == "Vector3" then data.AimDir :: Vector3 else Vector3.new(0, 0, -1)
		R15Animator.SpawnSasukeFuumaGrindBurst(tModel, aimDir)
		local tRoot = tModel:FindFirstChild("HumanoidRootPart") :: BasePart?
		if tRoot then
			CombatSFX.PlayImpact(tRoot.Position, { Style = "Slash", Heavy = false, Element = "Wind" })
		end
	elseif eventType == "SasukeFuumaRedirect"
		and typeof(data.ProjId) == "string"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.OriginPos) == "Vector3"
		and typeof(data.NewDir) == "Vector3"
	then
		local originPos = data.OriginPos :: Vector3
		CombatSFX.PlayDash(originPos, "Wind")
		R15Animator.PlaySasukeFuumaRedirect(
			data.ProjId :: string,
			data.Character :: Model,
			originPos,
			data.NewDir :: Vector3,
			(data.Distance :: number?) or 78,
			(data.Duration :: number?) or 0.90
		)
	elseif eventType == "SasukeFuumaEnd" and typeof(data.ProjId) == "string" then
		R15Animator.StopSasukeFuumaProjectile(data.ProjId :: string, if typeof(data.HitPos) == "Vector3" then data.HitPos else nil)
	elseif eventType == "SasukeFireballStart"
		and typeof(data.ProjId) == "string"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local startPos = data.StartPos :: Vector3
		CombatSFX.PlayDash(startPos, "Fire")
		R15Animator.PlaySasukeFireballStart(
			data.ProjId :: string,
			startPos,
			data.AimDir :: Vector3,
			(data.Distance :: number?) or 78,
			(data.Duration :: number?) or 1.22
		)
	elseif eventType == "SasukeFireballExplode"
		and typeof(data.ProjId) == "string"
		and typeof(data.HitPos) == "Vector3"
	then
		local hitPos = data.HitPos :: Vector3
		local radius = (data.Radius :: number?) or 12.5
		R15Animator.PlaySasukeFireballExplode(data.ProjId :: string, hitPos, radius)
		CombatSFX.PlayExplosion(hitPos, true, "Fire")
		local localRoot = if localPlayer.Character then localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if data.Character == localPlayer.Character or (localRoot and (localRoot.Position - hitPos).Magnitude <= 62) then
			shakeCamera(1.35)
			kickFOV(8, 0.28)
		end
	elseif eventType == "FuumaDenseSmoke" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		R15Animator.PlayFuumaDenseSmoke(data.Character, (data.Duration :: number?) or 0.85)
	elseif eventType == "FuumaHandHold" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		R15Animator.PlayFuumaHandHold(data.Character, (data.Duration :: number?) or 0.20, data.IsRed == true)
	elseif eventType == "FuumaProjStart"
		and typeof(data.ProjId) == "string"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local startPos = data.StartPos :: Vector3
		CombatSFX.PlayDash(startPos, "Wind")
		R15Animator.PlayFuumaProjectile(
			data.ProjId :: string,
			startPos,
			data.AimDir :: Vector3,
			(data.Distance :: number?) or 76,
			(data.Duration :: number?) or 0.90,
			data.IsRed == true
		)
	elseif eventType == "FuumaProjEnd" and typeof(data.ProjId) == "string" then
		R15Animator.StopFuumaProjectile(data.ProjId :: string, if typeof(data.HitPos) == "Vector3" then data.HitPos else nil)
	elseif eventType == "FuumaProjStick"
		and typeof(data.ProjId) == "string"
		and typeof(data.Target) == "Instance" and data.Target:IsA("Model")
		and typeof(data.AimDir) == "Vector3"
	then
		R15Animator.StickFuumaProjectile(
			data.ProjId :: string,
			data.Target :: Model,
			data.AimDir :: Vector3,
			(data.Duration :: number?) or 0.50,
			data.IsRed == true
		)
	elseif eventType == "FuumaGrindTick" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local tModel = data.Target :: Model
		local aimDir = if typeof(data.AimDir) == "Vector3" then data.AimDir :: Vector3 else Vector3.new(0, 0, -1)
		R15Animator.SpawnFuumaGrindBurst(tModel, aimDir, data.IsRed == true)
		local tRoot = tModel:FindFirstChild("HumanoidRootPart") :: BasePart?
		if tRoot then
			CombatSFX.PlayImpact(tRoot.Position, { Style = "Slash", Heavy = false, Element = "Wind" })
		end
	elseif eventType == "FuumaTransformStart" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local rRoot = data.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if rRoot then
			CombatSFX.PlaySmokePoof(rRoot.Position)
			CombatSFX.StartLoop("FuumaSpin", data.Character, "AirWhooshLoop", rRoot, 1.2, 0.60, 1.24, function()
				return not data.Character.Parent
			end)
		end
		R15Animator.PlayFuumaTransform(data.Character, true, data.IsRed == true, false)
		if data.Character == localPlayer.Character then
			kickFOV(8, 0.25)
		end
	elseif eventType == "FuumaTransformEnd" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		CombatSFX.StopLoop(data.Character, "FuumaSpin", 0.12)
		R15Animator.PlayFuumaTransform(data.Character, false, data.IsRed == true, data.Smoke ~= false)
	elseif eventType == "FuumaKunaiStart"
		and typeof(data.ProjId) == "string"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local startPos = data.StartPos :: Vector3
		CombatSFX.PlayDash(startPos, "Wind")
		R15Animator.PlayKunaiProjectile(
			data.ProjId :: string,
			startPos,
			data.AimDir :: Vector3,
			(data.Distance :: number?) or 36,
			(data.Duration :: number?) or 0.30,
			data.IsRed == true
		)
	elseif eventType == "FuumaKunaiEnd" and typeof(data.ProjId) == "string" then
		R15Animator.StopKunaiProjectile(data.ProjId :: string, if typeof(data.HitPos) == "Vector3" then data.HitPos else nil)
	elseif eventType == "CloneRush"
		and typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model")
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local startPos = data.StartPos :: Vector3
		local dist = (data.Distance :: number?) or 34
		local dur = (data.Duration :: number?) or 0.56
		CombatSFX.PlayDash(startPos, "Wind")
		R15Animator.PlayCloneRush(data.Attacker, startPos, data.AimDir :: Vector3, dist, dur)
	elseif eventType == "ShunpoBlink"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.VanishPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local vanishPos = data.VanishPos :: Vector3
		local vanishDur = (data.VanishDuration :: number?) or 0.14
		CombatSFX.PlayDash(vanishPos, nil)
		R15Animator.PlayShunpoBlink(data.Character, vanishPos, data.AimDir :: Vector3, vanishDur, data.NoSlash == true)
		if data.Character == localPlayer.Character then
			kickFOV(9, 0.20)
		end
	elseif eventType == "ShunpoOrbitStart"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.VanishPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local vanishPos = data.VanishPos :: Vector3
		if data.Character == localPlayer.Character then
			isOrbitingLocal = true
			if typeof(data.OrbitTarget) == "Instance" and data.OrbitTarget:IsA("Model") then
				local targetModel = data.OrbitTarget :: Model
				local localCaster = data.Character :: Model
				localOrbit = {
					Target = targetModel,
					Radius = (data.OrbitRadius :: number?) or 16.5,
					Theta = (data.StartTheta :: number?) or 0,
					AngularSpeed = (data.AngularSpeed :: number?) or (175 / 16.5),
					LastClock = os.clock(),
					WallParams = buildOrbitWallParams(localCaster, targetModel),
				}
			else
				localOrbit = nil
			end
		end
		CombatSFX.PlayDash(vanishPos, nil)
		R15Animator.PlayOrbitStart(data.Character, vanishPos, data.AimDir :: Vector3)
	elseif eventType == "ShunpoOrbitFlash"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.TargetPos) == "Vector3"
	then
		local visDur = (data.VisibleDuration :: number?) or 0.065
		local ghostDur = (data.AfterimageDuration :: number?) or 0.72
		R15Animator.PlayOrbitFlash(data.Character, data.TargetPos :: Vector3, visDur, ghostDur)
		task.delay(visDur, function()
			local rootP = (data.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
			if rootP and ((data.Character :: Model):GetAttribute("State") == Constants.States.Attacking) then
				CombatSFX.PlayDash(rootP.Position, nil)
			end
		end)
	elseif eventType == "ShunpoOrbitEnd" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		R15Animator.EndShunpoOrbit(data.Character)
		if data.Character == localPlayer.Character then
			isOrbitingLocal = false
			localOrbit = nil
			local curChar, hum = getCharacterAndHumanoid()
			if hum then
				hum.AutoRotate = not isShiftLock
			end
			if data.Interrupted ~= true and curChar then
				local curRoot = curChar:FindFirstChild("HumanoidRootPart") :: BasePart?
				if curRoot then
					curRoot.AssemblyLinearVelocity = Vector3.new(0, curRoot.AssemblyLinearVelocity.Y, 0)
				end
			end
		end
	elseif eventType == "OrbitFollowUpAim" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		isOrbitingLocal = false
		localOrbit = nil
		orbitFollowTarget = data.Target
		orbitFollowUntil = os.clock() + ((data.Duration :: number?) or 0.36)
	elseif eventType == "GetsugaWave"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local startPos = data.StartPos :: Vector3
		local dist = (data.Distance :: number?) or 52
		local dur = (data.Duration :: number?) or 0.58
		CombatSFX.PlaySwing(startPos, true, true, "Energy")
		R15Animator.PlayGetsugaWave(startPos, data.AimDir :: Vector3, dist, dur, data.Bankai == true, data.ProjId :: string?)
		if data.Attacker == localPlayer.Character then
			shakeCamera(0.75)
			kickFOV(6, 0.24)
		end
	elseif eventType == "WingWhipFirePatches" and typeof(data.Patches) == "table" then
		local patches = data.Patches :: { { Pos: Vector3, Normal: Vector3, Radius: number } }
		local dur = (data.Duration :: number?) or 5.0
		if #patches > 0 then
			local avgPos = Vector3.zero
			for _, p in patches do
				avgPos += p.Pos
			end
			avgPos /= #patches
			CombatSFX.PlayExplosion(avgPos, true, "None", 0.52)
			CombatSFX.StartNatsuCampfire(Workspace, "WingGroundBlaze", avgPos, math.max(1.0, dur), 0.78)
			R15Animator.PlayWingWhipFirePatches(patches, dur)
		end
		if data.Attacker == localPlayer.Character then
			shakeCamera(1.15)
			kickFOV(8, 0.28)
		end
	elseif eventType == "WingGroundFire"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
		and typeof(data.SlamPos) == "Vector3"
	then
		local startPos = data.StartPos :: Vector3
		local slamPos = data.SlamPos :: Vector3
		local length = (data.Length :: number?) or 22.0
		local width = (data.Width :: number?) or 10.2
		local dur = (data.Duration :: number?) or 5.0
		local isGrounded = data.IsGrounded == true
		task.delay(if isGrounded then 0.08 else 0.22, function()
			-- Única explosão do 4 do Natsu (somente aqui no impacto final) + fogueira baixa contínua no chão
			CombatSFX.PlayExplosion(slamPos, true, "None", 0.52)
			CombatSFX.StartNatsuCampfire(Workspace, "WingGroundBlaze", (startPos + slamPos) * 0.5, math.max(1.0, dur), 0.78)
		end)
		R15Animator.PlayWingGroundFire(
			startPos,
			data.AimDir :: Vector3,
			slamPos,
			length,
			width,
			dur,
			isGrounded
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
		local originCF = data.OriginCF :: CFrame
		local explosionTime = (data.ExplosionTime :: number?) or 2.65
		local dur = (data.Duration :: number?) or 3.05
		local dropY = (data.GroundDropY :: number?) or 0
		R15Animator.PlayGrabCutscene(
			data.Attacker,
			data.Target,
			skillId,
			originCF,
			data.VictimStartCF :: CFrame,
			explosionTime,
			dur,
			dropY
		)
		local sfxPos = originCF.Position
		if skillId == "BlackDivider" or skillId == "TensaGetsuga" then
			local elem: CombatSFX.ElementType = if skillId == "BlackDivider" then "AntiMagic" else "Energy"
			CombatSFX.PlaySwing(sfxPos, true, true, elem)
			task.delay(0.24, function()
				CombatSFX.PlaySwing(sfxPos, true, true, elem)
			end)
		elseif skillId == "UzumakiBarrage" then
			CombatSFX.PlaySmokePoof(sfxPos)
			local F = GrabPaths.UzumakiBarrageFractions
			local punchPos = (originCF * CFrame.new(0, 0.8, -4.4)).Position
			local vaultPos = (originCF * CFrame.new(0, 1.4, -5.8)).Position
			local kickPos = (originCF * CFrame.new(0, 3.2, -12.0)).Position
			local slamPos = (originCF * CFrame.new(0, dropY - 2.65, -11.0)).Position

			task.delay(dur * F.PunchHit, function()
				CombatSFX.PlaySwing(punchPos, false, true, "None")
				CombatSFX.PlayImpact(punchPos, { Style = "Punch", Heavy = true, Element = "None" })
			end)
			task.delay(dur * F.VaultPush, function()
				CombatSFX.PlayJump(vaultPos, true)
			end)
			task.delay(dur * F.CloneKick1, function()
				CombatSFX.PlaySwing(kickPos, false, false, "Wind")
				CombatSFX.PlayImpact(kickPos, { Style = "Punch", Heavy = false, Element = "Wind" })
			end)
			task.delay(dur * F.CloneKick2, function()
				CombatSFX.PlaySwing(kickPos, false, true, "Wind")
				CombatSFX.PlayImpact(kickPos, { Style = "Punch", Heavy = true, Element = "Wind" })
			end)
			task.delay(dur * F.SlamStart, function()
				CombatSFX.PlayDash((originCF * CFrame.new(0, 12.0, -9.8)).Position, "Wind")
			end)
			task.delay(dur * F.FinisherImpact, function()
				CombatSFX.PlayImpact(slamPos, { Style = "Punch", Heavy = true, Element = "Wind", HasExplosion = true, ExplosionScale = 0.78 })
				CombatSFX.PlayLand(slamPos, true)
			end)

			if data.Attacker == localPlayer.Character or data.Target == localPlayer.Character then
				shakeCamera(0.45)
				task.delay(dur * F.PunchHit, function()
					shakeCamera(0.75)
					kickFOV(5, 0.18)
				end)
				task.delay(dur * F.CloneKick1, function()
					shakeCamera(0.65)
				end)
				task.delay(dur * F.CloneKick2, function()
					shakeCamera(0.9)
					kickFOV(7, 0.24)
				end)
				task.delay(dur * F.FinisherImpact, function()
					shakeCamera(1.55)
					kickFOV(11, 0.36)
				end)
			end
		elseif skillId == "ShishiRendan" then
			local F = GrabPaths.ShishiRendanFractions
			local airTopY = math.max(13.2, dropY + 14.2)
			local airMidY = math.max(9.8, dropY + 10.6)
			local upkickPos = (originCF * CFrame.new(0, 1.0, -3.5)).Position
			local handGroundPos = (originCF * CFrame.new(0, dropY - 2.8, -2.8)).Position
			local kagePos = (originCF * CFrame.new(0, airTopY - 1.5, -6.1)).Position
			local airPunch1Pos = (originCF * CFrame.new(0.15, airMidY + 1.5, -7.8)).Position
			local airPunch2Pos = (originCF * CFrame.new(-0.15, dropY + 6.5, -8.2)).Position
			local axePos = (originCF * CFrame.new(0, dropY + 4.5, -8.1)).Position
			local slamPos = (originCF * CFrame.new(0, dropY - 2.6, -8.5)).Position

			CombatSFX.PlayDash(sfxPos, "None")
			task.delay(dur * F.Launcher, function()
				CombatSFX.PlaySwing(upkickPos, false, true, "Wind")
				CombatSFX.PlayImpact(upkickPos, { Style = "Punch", Heavy = true, Element = "None" })
			end)
			task.delay(dur * F.HandPlant, function()
				CombatSFX.PlayLand(handGroundPos, false)
				CombatSFX.PlayDash(handGroundPos, "Wind")
			end)
			task.delay(dur * F.KageBuyo, function()
				CombatSFX.PlayDash(kagePos, "Wind")
			end)
			task.delay(dur * F.AirPunch1, function()
				CombatSFX.PlaySwing(airPunch1Pos, false, true, "None")
				CombatSFX.PlayImpact(airPunch1Pos, { Style = "Punch", Heavy = true, Element = "None" })
			end)
			task.delay(dur * F.AirPunch2, function()
				CombatSFX.PlaySwing(airPunch2Pos, false, true, "Wind")
				CombatSFX.PlayImpact(airPunch2Pos, { Style = "Punch", Heavy = true, Element = "None" })
			end)
			task.delay(dur * F.AxeChamber, function()
				CombatSFX.PlaySwing(axePos, false, true, "Wind")
			end)
			task.delay(dur * F.HeelSmash, function()
				CombatSFX.PlayImpact(slamPos, { Style = "Punch", Heavy = true, Element = "Wind", HasExplosion = true, ExplosionScale = 0.72 })
				CombatSFX.PlayLand(slamPos, true)
			end)

			if data.Attacker == localPlayer.Character or data.Target == localPlayer.Character then
				shakeCamera(0.45)
				task.delay(dur * F.Launcher, function()
					shakeCamera(0.85)
					kickFOV(6, 0.20)
				end)
				task.delay(dur * F.HandPlant, function()
					shakeCamera(0.40)
					kickFOV(5, 0.16)
				end)
				task.delay(dur * F.AirPunch1, function()
					shakeCamera(0.78)
					kickFOV(4, 0.16)
				end)
				task.delay(dur * F.AirPunch2, function()
					shakeCamera(0.92)
					kickFOV(6, 0.20)
				end)
				task.delay(dur * F.HeelSmash, function()
					shakeCamera(1.65)
					kickFOV(12, 0.36)
				end)
			end
		elseif skillId == "KaiokenAssault" then
			local F = GrabPaths.KaiokenAssaultFractions
			local airY = math.max(0, dropY + 7.2)
			local orbitPos = (originCF * CFrame.new(2.0, airY, -4.0)).Position
			local spinePos = (originCF * CFrame.new(0, airY, -4.4)).Position
			local landPos = (originCF * CFrame.new(0, dropY - 2.95, -4.0)).Position
			local tossPos = (originCF * CFrame.new(0, dropY - 2.95, -8.4)).Position

			CombatSFX.PlayDash(orbitPos, "Energy")
			task.delay(dur * F.OrbitEnd, function()
				CombatSFX.PlaySwing(spinePos, false, true, "Energy")
				CombatSFX.PlayImpact(spinePos, { Style = "Punch", Heavy = true, Element = "Energy" })
			end)
			task.delay(dur * 0.34, function()
				CombatSFX.PlayDash(spinePos, "None")
			end)
			task.delay(dur * F.LandImpact, function()
				CombatSFX.PlayLand(landPos, true)
			end)
			task.delay(dur * F.HoldEnd, function()
				CombatSFX.PlaySwing(landPos, false, true, "None")
			end)
			task.delay(explosionTime, function()
				CombatSFX.PlayImpact(tossPos, { Style = "Punch", Heavy = true, Element = "Energy", HasExplosion = true, ExplosionScale = 0.65 })
				CombatSFX.PlayLand(tossPos, true)
			end)
		elseif skillId == "ExplodingFlameBlade" then
			CombatSFX.StopLoop(data.Attacker, nil, 0.06)
			CombatSFX.PlayImpact(sfxPos, { Style = "Punch", Heavy = true, Element = "None" })
			CombatSFX.StartNatsuCampfire(data.Attacker, "EFBGrab", sfxPos, explosionTime, 0.92)
			for _, beatTime in { 0.45, 0.85, 1.14, 1.50 } do
				task.delay(beatTime, function()
					if beatTime >= 1.10 then
						CombatSFX.PlayNatsuHandIgnite(sfxPos)
					else
						CombatSFX.PlaySwing(sfxPos, false, true, "None")
					end
				end)
			end
		elseif skillId == "KuramaRushCombo" then
			local F = GrabPaths.KuramaRushFractions
			CombatSFX.StopLoop(data.Attacker, nil, 0.06)
			local hitFrontPos = (originCF * CFrame.new(0, 0.4, -4.4)).Position
			task.delay(dur * F.Punch1, function()
				CombatSFX.PlaySwing(hitFrontPos, false, false, "Fire")
				CombatSFX.PlayImpact(hitFrontPos, { Style = "Punch", Heavy = false, Element = "Fire" })
			end)
			task.delay(dur * F.Punch2, function()
				CombatSFX.PlaySwing(hitFrontPos, false, false, "Fire")
				CombatSFX.PlayImpact(hitFrontPos, { Style = "Punch", Heavy = false, Element = "Fire" })
			end)
			task.delay(dur * F.KneeFinisher, function()
				CombatSFX.PlaySwing(hitFrontPos, false, true, "Fire")
				CombatSFX.PlayImpact(hitFrontPos, { Style = "Punch", Heavy = true, Element = "Fire", HasExplosion = true, ExplosionScale = 0.72 })
			end)
		else
			local beatElement: CombatSFX.ElementType = if skillId == "KyuubiFury"
				then "Fire"
				else "None"
			local isSlashGrab = (skillId == "KyuubiFury")
			CombatSFX.PlayImpact(sfxPos, { Style = if isSlashGrab then "Slash" else "Punch", Heavy = false, Element = beatElement })
			for _, beatTime in { 0.22, 0.45, 0.72 } do
				task.delay(beatTime, function()
					CombatSFX.PlaySwing(sfxPos, isSlashGrab, beatTime > 0.6, beatElement)
				end)
			end
		end
		if data.Attacker == localPlayer.Character or data.Target == localPlayer.Character then
			if skillId == "CursedRush" or skillId == "KyuubiFury" then
				shakeCamera(0.45)
				task.delay(0.45, function()
					shakeCamera(0.65)
					kickFOV(5, 0.2)
				end)
				task.delay(0.80, function()
					shakeCamera(0.75)
					kickFOV(6, 0.22)
				end)
				task.delay(explosionTime, function()
					shakeCamera(1.35)
					kickFOV(9, 0.32)
				end)
			elseif skillId == "BlackDivider" or skillId == "TensaGetsuga" then
				shakeCamera(0.5)
				task.delay(0.24, function()
					shakeCamera(0.75)
					kickFOV(6, 0.22)
				end)
				task.delay(explosionTime, function()
					shakeCamera(1.55)
					kickFOV(11, 0.34)
				end)
			elseif skillId == "KaiokenAssault" then
				local F = GrabPaths.KaiokenAssaultFractions
				shakeCamera(0.35)
				task.delay(dur * F.OrbitEnd, function()
					shakeCamera(1.05)
					kickFOV(7, 0.24)
				end)
				task.delay(dur * F.LandImpact, function()
					shakeCamera(0.90)
					kickFOV(4, 0.18)
				end)
				task.delay(explosionTime, function()
					shakeCamera(1.45)
					kickFOV(10, 0.32)
				end)
			elseif skillId == "KuramaRushCombo" then
				local F = GrabPaths.KuramaRushFractions
				shakeCamera(0.40)
				task.delay(dur * F.Punch1, function()
					shakeCamera(0.70)
					kickFOV(4, 0.16)
				end)
				task.delay(dur * F.Punch2, function()
					shakeCamera(0.78)
					kickFOV(5, 0.16)
				end)
				task.delay(dur * F.KneeFinisher, function()
					shakeCamera(1.50)
					kickFOV(11, 0.34)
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
		local targetModel = data.Target :: Model
		local gbDur = (data.Duration :: number?) or 1.5
		local attackerModel = if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then data.Attacker :: Model else nil
		local tgtRoot = targetModel:FindFirstChild("HumanoidRootPart") :: BasePart?
		if tgtRoot then
			pcall(function()
				CombatSFX.PlayGuardBreak(tgtRoot.Position)
			end)
		end
		task.spawn(function()
			local okGb, errGb = pcall(function()
				if attackerModel then
					R15Animator.TriggerHitstop(attackerModel, 0.11)
				end
				R15Animator.TriggerHitstop(targetModel, 0.11)
				R15Animator.PlayGuardBreak(targetModel, gbDur)
				AnimeVFX.FlashCharacterRim(targetModel, Color3.fromRGB(255, 65, 50), 0.26)
				AnimeVFX.SpawnBlockShield(targetModel, true)
				if tgtRoot then
					local gbCharId = if attackerModel then attackerModel:GetAttribute("CharacterId") :: string? else nil
					local gbIsAwk = attackerModel ~= nil and attackerModel:GetAttribute("Awakened") == true
					local gbCfg = if gbCharId and gbCharId ~= "Dummy" then CharacterRegistry.Get(gbCharId) else nil
					local gbAccent = resolveCharacterAccentColor(gbCfg :: any, gbCharId, gbIsAwk)
					AnimeVFX.EmitTemplate("Critical", CFrame.new(tgtRoot.Position), gbAccent, Color3.new(1, 1, 1), 1.10)
				end
				if data.Attacker == localPlayer.Character and typeof(data.Damage) == "number" then
					local dmg = data.Damage :: number
					local gbColor = Color3.fromRGB(255, 75, 75)
					spawnDamageNumber(targetModel, dmg, gbColor, true, Localization.T("Popup_GuardBreak"))
					if hudController then
						hudController.RegisterComboHit(dmg, gbColor)
					end
				end
				if isLocalInvolved(attackerModel, targetModel) then
					pulseCombatFOV(-6.5, 0.05)
					shakeCamera(0.85)
				end
			end)
			if not okGb then
				warn("[GuardBreak VFX/Anim Error]", errGb)
			end
		end)
	elseif eventType == "GomuPistol"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.AimDir) == "Vector3"
	then
		local range = (data.Range :: number?) or 36
		local dur = (data.Duration :: number?) or 0.28
		local isJet = data.Jet == true or (data.Character :: Model):GetAttribute("Awakened") == true
		R15Animator.PlayGomuPistol(data.Character, data.AimDir :: Vector3, range, dur, isJet)
		if data.Character == localPlayer.Character then
			kickFOV(if isJet then 8 else 6, 0.22)
			if isJet then
				shakeCamera(0.45)
				AnimeVFX.FlashSpeedLines(Color3.fromRGB(255, 175, 200), 0.16, 0.45)
			end
		end
	elseif eventType == "GomuBazookaDash"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.AimDir) == "Vector3"
	then
		local dur = (data.Duration :: number?) or 0.13
		R15Animator.PlayGomuBazookaDash(data.Character, data.AimDir :: Vector3, dur)
		local dashRoot = (data.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
		if dashRoot then
			CombatSFX.PlayDash(dashRoot.Position, "Wind")
		end
		if data.Character == localPlayer.Character then
			kickFOV(7, 0.18)
		end
	elseif eventType == "GomuBazookaSlam"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.AimDir) == "Vector3"
	then
		local dur = (data.Duration :: number?) or 0.36
		local isJet = data.Jet == true or (data.Character :: Model):GetAttribute("Awakened") == true
		R15Animator.PlayGomuBazookaSlam(data.Character, data.AimDir :: Vector3, dur, isJet)
		local rootP = (data.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
		if rootP then
			CombatSFX.PlayImpact(rootP.Position, { Style = "Punch", Heavy = true, Element = "Wind" })
		end
		if data.Character == localPlayer.Character then
			shakeCamera(if isJet then 1.1 else 0.95)
			kickFOV(if isJet then 10 else 9, 0.24)
		end
	elseif eventType == "GomuGatling"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.AimDir) == "Vector3"
	then
		local dur = (data.Duration :: number?) or 1.08
		local castChar = data.Character :: Model
		local isJet = data.Jet == true or castChar:GetAttribute("Awakened") == true
		R15Animator.PlayGomuGatling(castChar, data.AimDir :: Vector3, dur, isJet)
		if castChar == localPlayer.Character then
			local slCol = if isJet then Color3.fromRGB(255, 182, 206) else Color3.fromRGB(245, 248, 255)
			AnimeVFX.FlashSpeedLines(slCol, math.min(0.85, dur * 0.8), if isJet then 0.38 else 0.30)
			task.spawn(function()
				local t0 = os.clock()
				while (os.clock() - t0) < math.max(0.1, dur - 0.16) do
					if not castChar.Parent or castChar:GetAttribute("State") ~= Constants.States.Attacking then
						return
					end
					if (os.clock() - t0) >= 0.14 and castChar:GetAttribute("GomuGatlingChanneling") ~= true then
						break
					end
					shakeCamera(0.22)
					task.wait(0.11)
				end
				if castChar.Parent and castChar:GetAttribute("State") == Constants.States.Attacking then
					shakeCamera(0.88)
					kickFOV(7.5, 0.24)
				end
			end)
		end
	elseif eventType == "GomuYariTele"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.FromPos) == "Vector3"
		and typeof(data.ToPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local fromPos = data.FromPos :: Vector3
		local toPos = data.ToPos :: Vector3
		local aimDir = data.AimDir :: Vector3
		local hangTime = (data.HangTime :: number?) or 0.14
		local yariChar = data.Character :: Model
		CombatSFX.PlayDash(fromPos, "Wind")
		R15Animator.PlayGomuYariTele(yariChar, fromPos, toPos, aimDir, hangTime)
		if yariChar == localPlayer.Character then
			kickFOV(9, 0.24)
			AnimeVFX.FlashSpeedLines(Color3.fromRGB(255, 178, 204), 0.22, 0.55)
		end
	elseif eventType == "GomuYariStrike"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.OriginPos) == "Vector3"
		and typeof(data.ImpactPos) == "Vector3"
		and typeof(data.FloorPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local yariChar = data.Character :: Model
		local originPos = data.OriginPos :: Vector3
		local impactPos = data.ImpactPos :: Vector3
		local floorPos = data.FloorPos :: Vector3
		local aimDir = data.AimDir :: Vector3
		local dur = (data.Duration :: number?) or 0.24
		CombatSFX.PlaySwing(originPos, false, true, "Wind")
		R15Animator.PlayGomuYariStrike(yariChar, originPos, impactPos, floorPos, aimDir, dur)
		task.delay(dur * 0.18, function()
			if not yariChar.Parent then
				return
			end
			local st = yariChar:GetAttribute("State")
			if st == Constants.States.Stunned or st == Constants.States.Dead then
				return
			end
			CombatSFX.PlayImpact(impactPos, { Style = "Punch", Heavy = true, Element = "Wind", HasExplosion = true })
			CombatSFX.PlayExplosion(floorPos, true, "Wind", 0.72)
			if yariChar == localPlayer.Character then
				shakeCamera(1.25)
				kickFOV(11, 0.28)
				AnimeVFX.PlayImpactFrame(Color3.fromRGB(255, 130, 165), 0.055, false)
			end
		end)
	elseif eventType == "StarFinger"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.AimDir) == "Vector3"
	then
		local range = (data.Range :: number?) or 30
		local dur = (data.Duration :: number?) or 0.30
		R15Animator.PlayStarFinger(data.Character, data.AimDir :: Vector3, range, dur)
		if data.Character == localPlayer.Character then
			kickFOV(6, 0.22)
		end
	elseif eventType == "StarBreaker"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.AimDir) == "Vector3"
	then
		local windup = (data.Windup :: number?) or 0.30
		local dur = (data.Duration :: number?) or 0.78
		R15Animator.PlayStarBreaker(data.Character, data.AimDir :: Vector3, windup, dur)
	elseif eventType == "OraBarrage"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.AimDir) == "Vector3"
	then
		local dur = (data.Duration :: number?) or 1.10
		local castChar = data.Character :: Model
		R15Animator.PlayOraBarrage(castChar, data.AimDir :: Vector3, dur)
		if castChar == localPlayer.Character then
			AnimeVFX.FlashSpeedLines(Color3.fromRGB(205, 145, 255), math.min(0.88, dur * 0.82), 0.34)
			task.spawn(function()
				local t0 = os.clock()
				while (os.clock() - t0) < math.max(0.1, dur - 0.16) do
					if not castChar.Parent or castChar:GetAttribute("State") ~= Constants.States.Attacking then
						return
					end
					if (os.clock() - t0) >= 0.14 and castChar:GetAttribute("OraBarrageChanneling") ~= true then
						break
					end
					shakeCamera(0.24)
					task.wait(0.11)
				end
				if castChar.Parent and castChar:GetAttribute("State") == Constants.States.Attacking then
					shakeCamera(0.95)
					kickFOV(8.5, 0.26)
				end
			end)
		end
	elseif eventType == "StarInhale"
		and typeof(data.Character) == "Instance" and data.Character:IsA("Model")
		and typeof(data.AimDir) == "Vector3"
	then
		local range = (data.Range :: number?) or 36
		local dur = (data.Duration :: number?) or 1.00
		R15Animator.PlayStarInhale(data.Character, data.AimDir :: Vector3, range, dur)
		if data.Character == localPlayer.Character then
			kickFOV(-6, dur * 0.8)
		end
	elseif eventType == "JajankenRockImpact"
		and typeof(data.Position) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local pos = data.Position :: Vector3
		CombatSFX.PlayExplosion(pos, true, "Energy", 0.78)
		R15Animator.PlayJajankenRockImpact(pos, data.AimDir :: Vector3)
		shakeCamera(1.15)
		kickFOV(9, 0.26)
	elseif eventType == "JajankenPaperStart"
		and typeof(data.ProjId) == "string"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local startPos = data.StartPos :: Vector3
		CombatSFX.PlayDash(startPos, "Energy")
		R15Animator.PlayJajankenPaper(
			data.ProjId :: string,
			startPos,
			data.AimDir :: Vector3,
			(data.Distance :: number?) or 64,
			(data.Duration :: number?) or 0.72
		)
	elseif eventType == "JajankenPaperEnd" and typeof(data.ProjId) == "string" then
		local hitPos = if typeof(data.HitPos) == "Vector3" then data.HitPos else nil
		R15Animator.StopJajankenPaper(data.ProjId :: string, hitPos)
		if hitPos then
			CombatSFX.PlayExplosion(hitPos, false, "Energy", 0.62)
		end
	elseif eventType == "FloorFlip" and typeof(data.OriginCF) == "CFrame" then
		local originCF = data.OriginCF :: CFrame
		local slabColor = if typeof(data.SlabColor) == "Color3" then data.SlabColor else Color3.fromRGB(132, 136, 144)
		local slabMat = if typeof(data.SlabMaterial) == "EnumItem" then data.SlabMaterial :: Enum.Material else Enum.Material.Slate
		CombatSFX.PlayExplosion(originCF.Position, true, "None", 0.75)
		R15Animator.PlayFloorFlip(originCF, slabColor, slabMat, (data.Distance :: number?) or 34, (data.Duration :: number?) or 0.85)
		shakeCamera(1.2)
		kickFOV(9, 0.28)
	elseif eventType == "AirUptilt" then
		local att = if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then data.Attacker else nil
		local tgt = if typeof(data.Target) == "Instance" and data.Target:IsA("Model") then data.Target else nil
		local localChar = localPlayer.Character
		local riseTime = (data.RiseTime :: number?) or 0.22
		local followMoveTime = (data.FollowMoveTime :: number?) or 0.30
		local apexY = data.TargetApexY :: number?
		if localChar and apexY then
			if att == localChar then
				runClientUptiltRise(localChar, apexY, (data.AttackerRiseSpeed :: number?) or 66, riseTime)
			elseif tgt == localChar and att then
				runClientVictimFollowUptilt(localChar, att, apexY, followMoveTime)
			end
		elseif localChar and (att == localChar or tgt == localChar) then
			local hum = localChar:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				hum:ChangeState(Enum.HumanoidStateType.Freefall)
			end
		end
		local attRoot = if att then att:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local tgtRoot = if tgt then tgt:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if attRoot then
			CombatSFX.PlayJump(attRoot.Position, true)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(attRoot.Position - Vector3.new(0, 2.0, 0)), 1.0, 6.2, 0.65, Color3.fromRGB(220, 240, 255), 0.28)
			AnimeVFX.SpawnDustBurst(attRoot.Position - Vector3.new(0, 2.3, 0), nil, 5)
		end
		if tgtRoot then
			AnimeVFX.SpawnShockwaveRing(CFrame.new(tgtRoot.Position - Vector3.new(0, 1.5, 0)), 1.1, 7.2, 0.75, Color3.fromRGB(255, 240, 180), 0.30)
			AnimeVFX.SpawnSparkShards(tgtRoot.Position, 6, Color3.fromRGB(255, 255, 255), Color3.fromRGB(165, 225, 255), 22, 0.55, -0.35)
		end
	elseif eventType == "AirSlamStart" then
		local tgt = if typeof(data.Target) == "Instance" and data.Target:IsA("Model") then data.Target else nil
		local tgtRoot = if tgt then tgt:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if tgtRoot then
			CombatSFX.PlayDash(tgtRoot.Position, "None")
			AnimeVFX.SpawnShockwaveRing(CFrame.new(tgtRoot.Position) * CFrame.Angles(math.rad(65), 0, 0), 1.2, 7.6, 0.85, Color3.fromRGB(255, 210, 130), 0.28)
			AnimeVFX.SpawnSparkShards(tgtRoot.Position, 7, Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 185, 95), 26, 0.60, 0.2)
		end
	elseif eventType == "AirLauncher" then
		local tgt = if typeof(data.Target) == "Instance" and data.Target:IsA("Model") then data.Target else nil
		local att = if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then data.Attacker else nil
		if tgt and tgt == localPlayer.Character then
			local lRoot = tgt:FindFirstChild("HumanoidRootPart") :: BasePart?
			if lRoot then
				lRoot.AssemblyLinearVelocity = Vector3.new(0, 96, 0)
			end
		end
		local tgtRoot = if tgt then tgt:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if tgtRoot then
			CombatSFX.PlayJump(tgtRoot.Position, true)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(tgtRoot.Position - Vector3.new(0, 1.8, 0)), 1.4, 9.6, 0.95, Color3.fromRGB(255, 235, 160), 0.34)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(tgtRoot.Position + Vector3.new(0, 1.2, 0)), 1.0, 6.8, 0.70, Color3.fromRGB(255, 255, 255), 0.26)
			AnimeVFX.SpawnDustBurst(tgtRoot.Position - Vector3.new(0, 2.3, 0), nil, 7)
			AnimeVFX.SpawnSparkShards(tgtRoot.Position, 9, Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 195, 95), 34, 0.65, -0.5)
		end
		if att == localPlayer.Character or tgt == localPlayer.Character then
			shakeCamera(0.85)
			kickFOV(6, 0.20)
		end
	elseif eventType == "GroundSlamImpact" and typeof(data.Position) == "Vector3" then
		local pos = data.Position :: Vector3
		local normal = if typeof(data.Normal) == "Vector3" and (data.Normal :: Vector3).Magnitude > 0.1
			then (data.Normal :: Vector3).Unit
			else Vector3.new(0, 1, 0)
		local surfColor = if typeof(data.SurfaceColor) == "Color3" then data.SurfaceColor :: Color3 else nil
		local surfMat = if typeof(data.SurfaceMaterial) == "EnumItem" then data.SurfaceMaterial :: Enum.Material else nil

		pcall(function()
			CombatSFX.PlayDestruction(pos, 80)
		end)

		task.spawn(function()
			local okSurf, errSurf = pcall(function()
				if typeof(data.Target) == "Instance" and data.Target:IsA("Model") and data.WallBounce ~= true then
					local pinCF = if typeof(data.PinCFrame) == "CFrame" then data.PinCFrame :: CFrame else nil
					if pinCF then
						R15Animator.ApplySurfacePin(data.Target :: Model, pinCF)
					end
				end

				local attackerModel = if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then data.Attacker :: Model else nil
				local impCharId = if attackerModel then attackerModel:GetAttribute("CharacterId") :: string? else nil
				local impIsAwk = attackerModel ~= nil and attackerModel:GetAttribute("Awakened") == true
				local impCfg = if impCharId and impCharId ~= "Dummy" then CharacterRegistry.Get(impCharId) else nil
				local accentCol = resolveCharacterAccentColor(impCfg :: any, impCharId, impIsAwk)
				AnimeVFX.SpawnSurfaceImpact(pos, normal, surfColor, surfMat, accentCol, 1.0)

				if data.Attacker == localPlayer.Character and typeof(data.Target) == "Instance" and data.Target:IsA("Model") and typeof(data.BonusDamage) == "number" and (data.BonusDamage :: number) > 0 then
					local bDmg = data.BonusDamage :: number
					spawnDamageNumber(data.Target :: Model, bDmg, Color3.fromRGB(255, 215, 110), true)
					if hudController then
						hudController.RegisterComboHit(bDmg, Color3.fromRGB(255, 195, 95))
					end
				end

				local localRoot = if localPlayer.Character then localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if (data.Attacker == localPlayer.Character) or (data.Target == localPlayer.Character) or (localRoot and (localRoot.Position - pos).Magnitude <= 55) then
					shakeCamera(1.05)
					kickFOV(7, 0.22)
				end
			end)
			if not okSurf then
				warn("[GroundSlamImpact VFX/Anim Error]", errSurf)
			end
		end)
	elseif eventType == "M1Clash" and typeof(data.Position) == "Vector3" then
		local pos = data.Position :: Vector3
		local sparkOnly = data.SparkOnly == true
		local chainCount = math.max(1, (data.ChainCount :: number?) or 1)
		local isChainBreak = (data.ChainBreak == true) or (chainCount >= 3)
		local clashScale = if chainCount >= 3 then 1.40 elseif chainCount == 2 then 1.25 else 1.0
		local clashHitstop = (data.Hitstop :: number?) or 0.07
		local clashCol = if chainCount >= 3 then Color3.fromRGB(255, 165, 65) elseif chainCount == 2 then Color3.fromRGB(255, 206, 92) else Color3.fromRGB(255, 224, 115)

		pcall(function()
			CombatSFX.PlayClash(pos, chainCount)
		end)

		task.spawn(function()
			local okClash, errClash = pcall(function()
				AnimeVFX.SpawnClashSparks(pos, clashCol, clashScale)
				if sparkOnly then
					if data.Attacker == localPlayer.Character or data.Target == localPlayer.Character then
						shakeCamera(0.32)
					end
					return
				end

				local attModel = if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then data.Attacker :: Model else nil
				local tgtModel = if typeof(data.Target) == "Instance" and data.Target:IsA("Model") then data.Target :: Model else nil
				if attModel then
					R15Animator.TriggerHitstop(attModel, clashHitstop)
				end
				if tgtModel then
					R15Animator.TriggerHitstop(tgtModel, clashHitstop)
				end

				if isChainBreak then
					local function emitSlideDust(fighter: Model?)
						if not fighter then
							return
						end
						local fRoot = fighter:FindFirstChild("HumanoidRootPart") :: BasePart?
						if fRoot then
							AnimeVFX.SpawnDustBurst(fRoot.Position - Vector3.new(0, 2.3, 0), Color3.fromRGB(220, 224, 232), 6)
							for puff = 1, 2 do
								task.delay(puff * 0.08, function()
									if fRoot.Parent then
										AnimeVFX.SpawnDustBurst(fRoot.Position - Vector3.new(0, 2.3, 0), Color3.fromRGB(215, 220, 228), 4)
									end
								end)
							end
						end
					end
					emitSlideDust(attModel)
					emitSlideDust(tgtModel)
				end

				if isLocalInvolved(attModel, tgtModel) then
					shakeCamera(if isChainBreak then 1.05 elseif chainCount == 2 then 0.72 else 0.50)
					kickFOV(if isChainBreak then 8.5 elseif chainCount == 2 then 6.5 else 4.5, 0.18)
					if isChainBreak then
						AnimeVFX.PlayImpactFrame(clashCol, 0.06, false)
					end
					local labelTarget = tgtModel or attModel
					if labelTarget then
						local clashTag = if chainCount > 1
							then Localization.Format("Popup_ClashMulti", nil, chainCount)
							else Localization.T("Popup_Clash")
						spawnDamageNumber(labelTarget, 0, clashCol, true, clashTag)
					end
				end
			end)
			if not okClash then
				warn("[M1Clash VFX Error]", errClash)
			end
		end)
	elseif eventType == "PerfectDash" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local dashChar = data.Character :: Model
		local dashRoot = dashChar:FindFirstChild("HumanoidRootPart") :: BasePart?
		local pos = if typeof(data.Position) == "Vector3"
			then (data.Position :: Vector3)
			elseif dashRoot then dashRoot.Position
			else nil
		if pos then
			pcall(function()
				CombatSFX.PlayDash(pos, "Wind")
			end)
		end
		if dashChar == localPlayer.Character and not noCooldowns and typeof(data.DashCooldownRemaining) == "number" then
			localDashReadyAt = os.clock() + (data.DashCooldownRemaining :: number)
		end
		task.spawn(function()
			local okPd, errPd = pcall(function()
				AnimeVFX.SpawnAfterimage(dashChar, Color3.fromRGB(185, 238, 255), 0.30)
				if pos then
					AnimeVFX.SpawnShockwaveRing(
						CFrame.new(pos) * CFrame.Angles(math.rad(90), 0, 0),
						0.70,
						4.80,
						0.30,
						Color3.fromRGB(220, 246, 255),
						0.22
					)
				end
				if dashChar == localPlayer.Character then
					kickFOV(5.5, 0.16)
					AnimeVFX.FlashSpeedLines(Color3.fromRGB(190, 240, 255), 0.18, 0.48)
				end
			end)
			if not okPd then
				warn("[PerfectDash VFX Error]", errPd)
			end
		end)
	elseif eventType == "ElementalReaction" and typeof(data.Position) == "Vector3" then
		local pos = data.Position :: Vector3
		local reaction = data.Reaction :: string?
		local tgtModel = if typeof(data.Target) == "Instance" and data.Target:IsA("Model") then data.Target :: Model else nil
		if reaction == "Overload" then
			pcall(function()
				CombatSFX.PlayExplosion(pos, true, "Fire", 0.72)
			end)
			task.spawn(function()
				local okOv, errOv = pcall(function()
					AnimeVFX.SpawnCelBurst(pos, 2.0, 11.5, Color3.fromRGB(255, 136, 36), Color3.fromRGB(72, 224, 255), 0.34, 14)
					if tgtModel and data.Attacker == localPlayer.Character and typeof(data.BonusDamage) == "number" then
						spawnDamageNumber(tgtModel, data.BonusDamage :: number, Color3.fromRGB(255, 165, 65), true)
						if hudController then
							hudController.RegisterComboHit(data.BonusDamage :: number, Color3.fromRGB(255, 150, 55))
						end
					end
					if data.Attacker == localPlayer.Character or tgtModel == localPlayer.Character then
						shakeCamera(0.75)
						kickFOV(5.5, 0.18)
					end
				end)
				if not okOv then
					warn("[ElementalReaction Overload Error]", errOv)
				end
			end)
		elseif reaction == "WaterConductivity" then
			pcall(function()
				CombatSFX.PlayImpact(pos, { Style = "Punch", Heavy = false, Element = "Lightning", HasExplosion = false })
			end)
			task.spawn(function()
				local okWc, errWc = pcall(function()
					AnimeVFX.SpawnLightningArcs(pos, 7, Color3.fromRGB(110, 225, 255), Color3.fromRGB(245, 252, 255), 5.2, 0.16, 0.28)
					AnimeVFX.SpawnShockwaveRing(CFrame.new(pos), 0.8, 5.4, 0.34, Color3.fromRGB(125, 230, 255), 0.24)
				end)
				if not okWc then
					warn("[ElementalReaction Water Error]", errWc)
				end
			end)
		end
	elseif eventType == "Evasive" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		R15Animator.PlayEvasive(data.Character, (data.Direction :: string?) or "Back")
		local pos = if typeof(data.Position) == "Vector3" then data.Position :: Vector3 else nil
		if pos then
			CombatSFX.PlayEvasive(pos)
		end
		if data.Character == localPlayer.Character then
			if not noCooldowns then
				localEvasiveReadyAt = os.clock() + ((data.Cooldown :: number?) or Constants.Combat.EvasiveCooldown)
			end
			kickFOV(8, 0.24)
			shakeCamera(0.55)
			AnimeVFX.FlashSpeedLines(Color3.fromRGB(165, 235, 255), 0.24, 0.55)
			if pos then
				spawnDamageNumber(data.Character, 0, Color3.fromRGB(165, 235, 255), false, Localization.T("Popup_Evasive"))
			end
		end
	elseif eventType == "PerfectBlock" and typeof(data.Position) == "Vector3" then
		local pos = data.Position :: Vector3
		local targetChar = if typeof(data.Target) == "Instance" and data.Target:IsA("Model") then data.Target else nil
		local attackerChar = if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then data.Attacker else nil
		AnimeVFX.SpawnPerfectBlock(pos, targetChar)
		CombatSFX.PlayPerfectBlock(pos)
		if targetChar then
			R15Animator.TriggerHitstop(targetChar, 0.085)
			R15Animator.PlayParry(targetChar)
			spawnDamageNumber(targetChar, 0, Color3.fromRGB(255, 224, 98), true, Localization.T("Popup_Parry"))
			if targetChar == localPlayer.Character then
				if not noCooldowns then
					localParryReadyAt = os.clock() + ((data.Cooldown :: number?) or Constants.Combat.PerfectBlockCooldown)
				end
				applySasukeCounterSpeedBoost()
			end
		end
		if attackerChar then
			R15Animator.TriggerHitstop(attackerChar, 0.085)
			R15Animator.PlayHitReaction(attackerChar, "ParriedStagger", 0.28, true)
		end
		if targetChar == localPlayer.Character or attackerChar == localPlayer.Character then
			shakeCamera(0.75)
			kickFOV(6, 0.18)
			AnimeVFX.PlayImpactFrame(Color3.fromRGB(255, 224, 98), 0.035, false)
		end
	elseif eventType == "AwakeningStart" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local awkChar = data.Character :: Model
		local charId = if typeof(data.CharacterId) == "string" then data.CharacterId :: string else (awkChar:GetAttribute("CharacterId") :: string?)
		local accent = if typeof(data.AccentColor) == "Color3" then data.AccentColor :: Color3 else Color3.fromRGB(255, 175, 55)
		local awkName = Localization.GetAwakeningName(charId or "", if typeof(data.AwakeningName) == "string" then data.AwakeningName else nil)
		local vfxStyle = if typeof(data.VFXStyle) == "string" then data.VFXStyle :: string else nil
		local dur = (data.Duration :: number?) or Constants.Awakening.Duration
		local poseDur = (data.PoseDuration :: number?) or 0.92
		local cRoot = awkChar:FindFirstChild("HumanoidRootPart") :: BasePart?
		if vfxStyle == "Rubber" or charId == "Luffy" then
			local g2Color = Color3.fromRGB(255, 118, 152)
			if cRoot then
				CombatSFX.PlayCharge(cRoot.Position, "Wind")
			end
			R15Animator.PlayGearSecondAwaken(awkChar, dur, poseDur)
			task.delay(poseDur * 0.52, function()
				if not awkChar.Parent or awkChar:GetAttribute("Awakened") ~= true then
					return
				end
				local peakRoot = awkChar:FindFirstChild("HumanoidRootPart") :: BasePart?
				if peakRoot then
					CombatSFX.PlayAwakening(peakRoot.Position)
					CombatSFX.PlaySwing(peakRoot.Position, false, true, "Wind")
				end
				if awkChar == localPlayer.Character then
					AnimeVFX.PlayImpactFrame(g2Color, 0.075, false)
					AnimeVFX.FlashSpeedLines(Color3.fromRGB(255, 185, 208), 0.45, 0.78)
					shakeCamera(1.35)
					kickFOV(12, 0.38)
				end
			end)
			if awkChar == localPlayer.Character then
				shakeCamera(0.45)
				refreshHUDForCharacter()
				if hudController then
					hudController.ShowAwakeningCutIn(awkName, g2Color)
				end
			end
		elseif charId == "Naruto" then
			local kuramaCol = Color3.fromRGB(235, 32, 38)
			if cRoot then
				CombatSFX.PlayCharge(cRoot.Position, "Fire")
			end
			R15Animator.PlayKuramaAwaken(awkChar, dur, poseDur)
			task.delay(poseDur * 0.48, function()
				if not awkChar.Parent or awkChar:GetAttribute("Awakened") ~= true then
					return
				end
				local peakRoot = awkChar:FindFirstChild("HumanoidRootPart") :: BasePart?
				if peakRoot then
					CombatSFX.PlayAwakening(peakRoot.Position)
					CombatSFX.PlayExplosion(peakRoot.Position, true, "Fire")
				end
				if awkChar == localPlayer.Character then
					AnimeVFX.PlayImpactFrame(kuramaCol, 0.085, false)
					AnimeVFX.FlashSpeedLines(Color3.fromRGB(255, 110, 60), 0.45, 0.85)
					shakeCamera(1.45)
					kickFOV(12, 0.38)
				end
			end)
			if awkChar == localPlayer.Character then
				shakeCamera(0.45)
				refreshHUDForCharacter()
				if hudController then
					hudController.ShowAwakeningCutIn(awkName, kuramaCol)
				end
			end
		elseif charId == "Goku" then
			local kaiCol = Color3.fromRGB(255, 42, 55)
			if cRoot then
				CombatSFX.PlayAwakening(cRoot.Position)
			end
			if awkChar == localPlayer.Character then
				AnimeVFX.PlayImpactFrame(kaiCol, 0.065, false)
				AnimeVFX.FlashSpeedLines(kaiCol, 0.38, 0.65)
				refreshHUDForCharacter()
				if hudController then
					hudController.ShowAwakeningCutIn(awkName, kaiCol)
				end
			end
		else
			if cRoot then
				CombatSFX.PlayAwakening(cRoot.Position)
			end
			if charId == "Sasuke" then
				R15Animator.PlaySharinganAwaken(awkChar)
			end
			AnimeVFX.StartAwakeningAura(awkChar, accent, vfxStyle, dur)
			if awkChar == localPlayer.Character then
				AnimeVFX.PlayImpactFrame(accent, 0.065, false)
				AnimeVFX.FlashSpeedLines(accent, 0.38, 0.65)
				shakeCamera(1.25)
				kickFOV(11, 0.36)
				if hudController then
					hudController.ShowAwakeningCutIn(awkName, accent)
				end
			end
		end
	elseif eventType == "AwakeningEnd" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		R15Animator.StopGearSecondAwaken(data.Character :: Model)
		R15Animator.StopKuramaAwaken(data.Character :: Model)
		if data.Character == localPlayer.Character then
			updateSprintSpeed()
			refreshHUDForCharacter()
		end
	elseif eventType == "KuramaCloakRepel" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local dir = if typeof(data.Direction) == "Vector3" then data.Direction :: Vector3 else Vector3.new(0, 0, -1)
		local repelled = data.Repelled == true
		NarutoVFX.SpawnKuramaShroudRepel(data.Target :: Model, dir, repelled)
		local rRoot = (data.Target :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
		if rRoot then
			CombatSFX.PlayImpact(rRoot.Position, { Style = "Punch", Heavy = repelled, Element = "Fire" })
		end
	elseif eventType == "KuramaWhipStretch" then
		NarutoVFX.SpawnKuramaWhipStretch(data)
	elseif eventType == "KuramaWhipHit" and typeof(data.HitPos) == "Vector3" then
		local hitPos = data.HitPos :: Vector3
		local hasRas = data.HasRasengan == true
		NarutoVFX.SpawnKuramaWhipHit(hitPos, hasRas)
		CombatSFX.PlayImpact(hitPos, {
			Style = if hasRas then "Explosion" else "Slash",
			Heavy = true,
			HasExplosion = hasRas,
			Element = "Fire",
		})
		if hasRas then
			CombatSFX.PlayExplosion(hitPos, true, "Fire")
		end
		local localRoot = if localPlayer.Character then localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if data.Attacker == localPlayer.Character or data.Target == localPlayer.Character or (localRoot and (localRoot.Position - hitPos).Magnitude <= 46) then
			shakeCamera(if hasRas then 1.40 else 1.05)
			kickFOV(if hasRas then 9 else 6, 0.24)
		end
	elseif eventType == "KuramaUndergroundStart" then
		NarutoVFX.SpawnKuramaUnderground(data)
		if typeof(data.StartPos) == "Vector3" then
			CombatSFX.PlayDash(data.StartPos :: Vector3, "Fire")
		end
	elseif eventType == "KuramaUndergroundGrabHit" and typeof(data.BurstPos) == "Vector3" then
		local burstPos = data.BurstPos :: Vector3
		NarutoVFX.SpawnKuramaUndergroundGrabHit(data)
		CombatSFX.PlayDestruction(burstPos, 0.9)
		CombatSFX.PlayImpact(burstPos, { Style = "Punch", Heavy = true, Element = "Fire" })
		local localRoot = if localPlayer.Character then localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if data.Character == localPlayer.Character or data.Target == localPlayer.Character or (localRoot and (localRoot.Position - burstPos).Magnitude <= 42) then
			shakeCamera(0.95)
			kickFOV(6, 0.22)
		end
	elseif eventType == "KuramaUndergroundBurst" and typeof(data.Position) == "Vector3" then
		local bPos = data.Position :: Vector3
		local bDir = if typeof(data.Direction) == "Vector3" then data.Direction :: Vector3 else Vector3.new(0, 0, -1)
		NarutoVFX.SpawnKuramaUndergroundBurst(bPos, bDir)
		CombatSFX.PlayExplosion(bPos, true, "Fire", 0.72)
		local localRoot = if localPlayer.Character then localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if localRoot and (localRoot.Position - bPos).Magnitude <= 42 then
			shakeCamera(1.35)
			kickFOV(9, 0.28)
		end
	elseif eventType == "KuramaKneeBounce" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local dir = if typeof(data.Direction) == "Vector3" then data.Direction :: Vector3 else Vector3.new(0, 0, -1)
		NarutoVFX.SpawnKuramaKneeBounce(data.Target :: Model, dir, (data.Duration :: number?) or 1.65)
	elseif eventType == "KuramaRoarWave" and typeof(data.Origin) == "Vector3" then
		local roarOrigin = data.Origin :: Vector3
		local roarRadius = (data.Radius :: number?) or 24
		local shakeRadius = (data.ShakeRadius :: number?) or 78
		local windup = (data.Windup :: number?) or 0.16
		NarutoVFX.SpawnKuramaRoarWave(roarOrigin, roarRadius, windup)
		task.delay(windup, function()
			CombatSFX.PlayAwakening(roarOrigin)
			CombatSFX.PlayExplosion(roarOrigin, true, "Fire", 0.78)
			local localRoot = if localPlayer.Character then localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
			if localRoot then
				local dist = (localRoot.Position - roarOrigin).Magnitude
				if dist <= shakeRadius then
					local falloff = math.clamp(1 - (dist / shakeRadius) * 0.65, 0.35, 1.0)
					shakeCamera(1.80 * falloff)
					kickFOV(10 * falloff, 0.32)
				end
			end
		end)
	elseif eventType == "StatusEffectApplied" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") and typeof(data.StatusId) == "string" then
		StatusEffectVFX.OnApplied(data.Target :: Model, data.StatusId :: string)
	elseif eventType == "StatusEffectTick" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") and typeof(data.StatusId) == "string" then
		local tgt = data.Target :: Model
		local stId = data.StatusId :: string
		StatusEffectVFX.OnTick(tgt, stId)
		if data.Attacker == localPlayer.Character and typeof(data.Damage) == "number" then
			local def = StatusEffects.Get(stId)
			local dmgCol = if def then def.PrimaryColor else Color3.fromRGB(255, 130, 28)
			spawnDamageNumber(tgt, data.Damage :: number, dmgCol, false)
		end
	elseif eventType == "StatusEffectEnded" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") and typeof(data.StatusId) == "string" then
		StatusEffectVFX.OnEnded(data.Target :: Model, data.StatusId :: string)
	elseif eventType == "ResetAllCooldowns" then
		if hudController then
			hudController.ClearCooldowns()
		end
	elseif eventType == "WallHop" and typeof(data.Position) == "Vector3" and typeof(data.Normal) == "Vector3" then
		local hopChar = if typeof(data.Character) == "Instance" and data.Character:IsA("Model") then data.Character else nil
		local accent = if hopChar and hopChar == localPlayer.Character then getActiveConfig().AccentColor else Color3.fromRGB(210, 232, 255)
		AnimeVFX.SpawnWallHopBurst(data.Position :: Vector3, data.Normal :: Vector3, accent)
		if hopChar and hopChar ~= localPlayer.Character then
			R15Animator.PlayWallHop(hopChar, data.Normal :: Vector3)
			CombatSFX.PlayJump(data.Position :: Vector3, true)
		end
	elseif eventType == "KillFinisher" then
		local kfTarget = if typeof(data.Target) == "Instance" and data.Target:IsA("Model") then data.Target :: Model else nil
		local kfAttacker = if typeof(data.Attacker) == "Instance" and data.Attacker:IsA("Model") then data.Attacker :: Model else nil
		local kfAccent = if typeof(data.AccentColor) == "Color3"
			then (data.AccentColor :: Color3)
			else CharacterRegistry.Get(if typeof(data.CharacterId) == "string" then data.CharacterId :: string else nil).AccentColor
		local kfPos = if typeof(data.Position) == "Vector3" then (data.Position :: Vector3) else nil
		if not kfPos and kfTarget then
			local tr = kfTarget:FindFirstChild("HumanoidRootPart") :: BasePart?
			if tr then
				kfPos = tr.Position
			end
		end
		if kfPos then
			local nowKf = os.clock()
			local lastElim = if kfTarget then lastElimSfxByTarget[kfTarget] else nil
			if not lastElim or (nowKf - lastElim) > 0.15 then
				if kfTarget then
					lastElimSfxByTarget[kfTarget] = nowKf
				end
				pcall(function()
					CombatSFX.PlayElimination(kfPos :: Vector3)
				end)
			end
		end
		task.spawn(function()
			pcall(function()
				AnimeVFX.PlayImpactFrame(kfAccent, 0.07, false)
				pulseCombatFOV(-6.5, 0.06)
				shakeCamera(0.75)
				if kfPos then
					AnimeVFX.SpawnKillFinisherTrail(kfTarget, kfPos :: Vector3, kfAccent)
				end
			end)
		end)
		if kfAttacker ~= nil or kfTarget ~= nil then
			-- Mantém tabela limpa após fim do frame
			task.delay(0.5, function()
				if kfTarget then
					lastElimSfxByTarget[kfTarget] = nil
				end
			end)
		end
	elseif eventType == "Elimination" then
		local killerChar = if typeof(data.KillerChar) == "Instance" and data.KillerChar:IsA("Model") then data.KillerChar else nil
		local vicPos = if typeof(data.VictimPos) == "Vector3" then data.VictimPos :: Vector3 else nil
		if killerChar then
			AnimeVFX.SpawnSiphonHeal(killerChar)
		end
		if vicPos then
			AnimeVFX.SpawnShockwaveRing(CFrame.new(vicPos), 1.0, 9.0, 0.9, Color3.fromRGB(255, 218, 92), 0.30)
			local isLocalKillSide = (killerChar == localPlayer.Character) or (data.VictimName == localPlayer.DisplayName)
			local nowEl = os.clock()
			local recentlyPlayed = false
			for m, t in lastElimSfxByTarget do
				if (nowEl - t) <= 0.18 and (m == localPlayer.Character or isLocalKillSide) then
					recentlyPlayed = true
					break
				end
			end
			if not recentlyPlayed then
				CombatSFX.PlayElimination(vicPos)
			end
		end
		local isSelfKiller = (killerChar ~= nil and killerChar == localPlayer.Character)
		if isSelfKiller then
			shakeCamera(0.80)
			kickFOV(7, 0.22)
		end
		if hudController then
			hudController.PushKillFeed(
				tostring(data.KillerName or "Fighter"),
				tostring(data.VictimName or "Target"),
				Localization.GetMoveDisplayName(if typeof(data.MoveName) == "string" then data.MoveName else nil),
				tonumber(data.Streak) or 0,
				isSelfKiller,
				tonumber(data.SiphonHeal) or 0,
				tonumber(data.XPGained) or 0,
				if typeof(data.KillerCharName) == "string" then data.KillerCharName else nil
			)
		end
	elseif eventType == "MasteryLevelUp" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local mChar = data.Character :: Model
		local mRoot = mChar:FindFirstChild("HumanoidRootPart") :: BasePart?
		local mCfg = CharacterRegistry.Get(if typeof(data.CharacterId) == "string" then data.CharacterId else nil)
		local mColor = mCfg.AccentColor:Lerp(Color3.fromRGB(255, 224, 96), 0.35)
		AnimeVFX.FlashCharacterRim(mChar, mColor, 0.55)
		if mRoot then
			AnimeVFX.SpawnCelBurst(mRoot.Position, 1.4, 5.8, Color3.fromRGB(255, 248, 210), mColor, 0.35, 10)
			AnimeVFX.SpawnShockwaveRing(CFrame.new(mRoot.Position - Vector3.new(0, 2.2, 0)), 1.0, 9.5, 0.9, mColor, 0.42)
			CombatSFX.PlayAwakening(mRoot.Position)
		end
	elseif eventType == "SyncProgression" then
		if not hasLoadedInitialSettings and typeof(data) == "table" and typeof(data.Settings) == "table" then
			local st = data.Settings
			if typeof(st.SprintToggleMode) == "boolean" then
				sprintToggleMode = st.SprintToggleMode
			end
			if typeof(st.DamageNumbers) == "boolean" then
				showDamageNumbers = st.DamageNumbers
			end
			if typeof(st.PerformanceMode) == "boolean" then
				performanceMode = st.PerformanceMode
				AnimeVFX.SetPerformanceMode(performanceMode)
				StatusEffectVFX.SetPerformanceMode(performanceMode)
			end
			if typeof(st.ShiftLock) == "boolean" and st.ShiftLock ~= isShiftLock then
				isShiftLock = st.ShiftLock
				applyShiftLockVisuals()
			elseif hudController then
				hudController.SyncOptions()
			end
			hasLoadedInitialSettings = true
		elseif not hasLoadedInitialSettings then
			hasLoadedInitialSettings = true
		end
		if hudController then
			masteryVariantEnabled = localPlayer:GetAttribute("MasteryVariantEnabled") == true and ((localPlayer:GetAttribute("MasteryLevel") :: number?) or 0) >= 10
			hudController.SyncProgression(data)
			hudController.RefreshCharacter()
			hudController.SyncOptions()
		end
	elseif eventType == "SharinganStart" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local dur = (data.Duration :: number?) or 30.0
		local isLocal = data.Character == localPlayer.Character
		SasukeVFX.StartSharinganVisual(data.Character, dur, isLocal)
		local sRoot = data.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if sRoot then
			CombatSFX.PlayCharge(sRoot.Position, "Energy")
		end
		if isLocal then
			kickFOV(5, 0.25)
			AnimeVFX.FlashSpeedLines(Color3.fromRGB(220, 28, 38), 0.24, 0.38)
		end
	elseif eventType == "SharinganEnd" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		SasukeVFX.StopSharinganVisual(data.Character)
		if data.Character == localPlayer.Character and hudController then
			hudController.SetSlotOverrideLabel(5, nil)
		end
	elseif eventType == "SharinganCopy" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local copyTgt = if typeof(data.Target) == "Instance" and data.Target:IsA("Model") then data.Target else nil
		SasukeVFX.SpawnSharinganCopyFlash(data.Character, copyTgt)
		local sRoot = data.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if sRoot then
			CombatSFX.PlayCharge(sRoot.Position, "Energy")
		end
		if data.Character == localPlayer.Character then
			kickFOV(4, 0.18)
			local skillId = tostring(data.SkillId or "")
			local wasAwk = data.WasAwakened == true
			local fallbackName = tostring(data.SkillName or skillId)
			if hudController then
				local localizedSkill = Localization.GetSkillName(skillId, wasAwk, fallbackName)
				hudController.SetSlotOverrideLabel(5, Localization.Format("Slot_UsePrefix", nil, localizedSkill))
			end
		end
	elseif eventType == "SharinganCopiedUse" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		if data.Character == localPlayer.Character and hudController then
			hudController.SetSlotOverrideLabel(5, nil)
		end
	elseif eventType == "ProgressionToast" then
		if hudController then
			local accent = if data.Kind == "MasteryUp"
				then (if typeof(data.CharacterId) == "string" then CharacterRegistry.Get(data.CharacterId).AccentColor else Color3.fromRGB(255, 218, 84))
				elseif data.Kind == "BountyClaimed" then Color3.fromRGB(255, 196, 62)
				elseif data.Kind == "AwakeningReady" then getActiveConfig().AccentColor
				elseif data.Kind == "Sharingan" then Color3.fromRGB(225, 34, 46)
				else Color3.fromRGB(72, 245, 152)
			hudController.ShowToast(tostring(data.Title or ""), tostring(data.Subtitle or ""), accent)
		end
	elseif eventType == "WorldDestruction" and typeof(data.Position) == "Vector3" and typeof(data.Chunks) == "table" then
		local pos = data.Position :: Vector3
		AnimeVFX.SpawnWorldDestruction(pos, data.Chunks)
		CombatSFX.PlayDestruction(pos, data.Power :: number?)
		local localRoot = if localPlayer.Character then localPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if localRoot and (localRoot.Position - pos).Magnitude <= 50 then
			shakeCamera(0.82)
		end
	elseif eventType == "WorldRestore" and typeof(data.Position) == "Vector3" then
		AnimeVFX.SpawnDustBurst(data.Position :: Vector3, Color3.fromRGB(190, 220, 255), 4)
	elseif eventType == "DebugHitbox" then
		spawnDebugHitbox(data)
	elseif eventType == "ClearDebugHitbox" and typeof(data.AttachTo) == "Instance" and typeof(data.Tag) == "string" then
		local found = (data.AttachTo :: Instance):FindFirstChild("DebugHB_" .. (data.Tag :: string))
		if found then
			found:Destroy()
		end
	end
end)

local function syncBlockingState(forceSend: boolean?)
	local character, humanoid = getCharacterAndHumanoid()
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end

	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local wantsBlock = isWindowFocused
		and not typing
		and (character:GetAttribute("RasenganActive") ~= true)
		and (character:GetAttribute("ChidoriActive") ~= true)
		and (isBlockHeld or UserInputService:IsKeyDown(Enum.KeyCode.F))
	local state = (character:GetAttribute("State") :: string?) or Constants.States.Idle
	local now = os.clock()

	if wantsBlock then
		if state == Constants.States.Idle and (forceSend or now - lastBlockSyncAt >= 0.12) then
			lastBlockSyncAt = now
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				CombatSFX.PlayGuardRaise(root.Position)
			end
			combatActionRemote:FireServer("Block", true)
		end
	else
		if (state == Constants.States.Blocking or forceSend) and (forceSend or now - lastBlockSyncAt >= 0.12) then
			lastBlockSyncAt = now
			combatActionRemote:FireServer("Block", false)
		end
	end
end

ContextActionService:BindActionAtPriority("AnimeBlockHold", function(_actionName: string, actionState: Enum.UserInputState, _inputObj: InputObject)
	if actionState == Enum.UserInputState.Begin then
		if UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		if not isBlockHeld then
			isBlockHeld = true
			syncBlockingState(true)
		end
		return Enum.ContextActionResult.Sink
	elseif actionState == Enum.UserInputState.End or actionState == Enum.UserInputState.Cancel then
		if isBlockHeld then
			isBlockHeld = false
			syncBlockingState(true)
		end
		return Enum.ContextActionResult.Pass
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.ContextActionPriority.High.Value + 500, Enum.KeyCode.F)

UserInputService.WindowFocusReleased:Connect(function()
	isWindowFocused = false
	if isBlockHeld then
		isBlockHeld = false
		syncBlockingState(true)
	end
	if isSpaceHeld then
		isSpaceHeld = false
		combatActionRemote:FireServer("SpaceHold", false)
	end
	if heldSkillSlots[0] then
		triggerSkillSlot(0, false)
	end
end)

UserInputService.WindowFocused:Connect(function()
	isWindowFocused = true
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if UserInputService:GetFocusedTextBox() then
		return
	end

	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if gameProcessed then
			return
		end
		local character = localPlayer.Character
		if character and (character:GetAttribute("RasenganActive") == true or character:GetAttribute("ChidoriActive") == true) then
			return
		end
		local now = os.clock()
		if now <= blackFlashWindowUntil or now <= blackFlashWatchUntil then
			blackFlashWindowUntil = 0
			blackFlashWatchUntil = 0
			combatActionRemote:FireServer("BlackFlashTrigger")
			return
		end
		lastLocalM1Clock = now
		syncLocalJumpSuppression()
		local spaceNow = isSpaceHeld or UserInputService:IsKeyDown(Enum.KeyCode.Space)
		local state = if character then (character:GetAttribute("State") :: string?) else nil
		local canDashM1 = character ~= nil
			and state == Constants.States.Dashing
			and character:GetAttribute("DashDirection") == "Forward"
		if state == Constants.States.Idle or state == nil or canDashM1 then
			pendingBuffer = nil
			combatActionRemote:FireServer("M1", { SpaceHeld = spaceNow })
		else
			pendingBuffer = {
				Kind = "M1",
				SpaceHeld = spaceNow,
				ExpiresAt = now + Constants.Combat.InputBufferWindow,
			}
		end
	elseif input.KeyCode == Enum.KeyCode.Space then
		isSpaceHeld = true
		combatActionRemote:FireServer("SpaceHold", true)
		local character = localPlayer.Character
		if isM1JumpSuppressed(character) then
			syncLocalJumpSuppression()
		elseif not gameProcessed then
			tryDoubleJump()
		end
	elseif input.KeyCode == Enum.KeyCode.F then
		if not isBlockHeld then
			isBlockHeld = true
			syncBlockingState(true)
		end
	elseif input.KeyCode == Enum.KeyCode.Q then
		local character, humanoid = getCharacterAndHumanoid()
		if character and (character:GetAttribute("RasenganActive") == true or character:GetAttribute("ChidoriActive") == true) then
			return
		end
		local moveDir = if humanoid then humanoid.MoveDirection else Vector3.zero
		local state = if character then (character:GetAttribute("State") :: string?) else nil
		local isPinned = character ~= nil and character:GetAttribute("SurfacePinned") == true
		if state == Constants.States.Stunned or state == Constants.States.Ragdolled or isPinned then
			pendingBuffer = nil
			combatActionRemote:FireServer("Evasive", moveDir)
		elseif character ~= nil and state == Constants.States.Attacking then
			local now = os.clock()
			if canM1DashCancelNow(character, now) then
				pendingBuffer = nil
				combatActionRemote:FireServer("Dash", moveDir)
			else
				pendingBuffer = {
					Kind = "Dash",
					MoveDir = moveDir,
					ExpiresAt = now + Constants.Combat.InputBufferWindow,
				}
			end
		elseif state == Constants.States.Idle or state == Constants.States.Blocking or state == nil then
			pendingBuffer = nil
			combatActionRemote:FireServer("Dash", moveDir)
		else
			pendingBuffer = {
				Kind = "Dash",
				MoveDir = moveDir,
				ExpiresAt = os.clock() + Constants.Combat.InputBufferWindow,
			}
		end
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
		if hudController then
			hudController.ToggleCharacterMenu()
		end
	elseif input.KeyCode == Enum.KeyCode.J then
		if hudController then
			hudController.ToggleQuestMenu()
		end
	elseif input.KeyCode == Enum.KeyCode.G then
		combatActionRemote:FireServer("Awaken")
	elseif input.KeyCode == Enum.KeyCode.E then
		local curChar = localPlayer.Character
		local isAwk = curChar ~= nil and curChar:GetAttribute("Awakened") == true
		if CharacterRegistry.ResolveUtility(getActiveConfig(), isAwk) then
			local st = if curChar then (curChar:GetAttribute("State") :: string?) else nil
			if st == Constants.States.Idle or st == nil then
				pendingBuffer = nil
				if hudController then
					hudController.PulseUtility()
				end
				triggerSkillSlot(0, true)
			else
				pendingBuffer = {
					Kind = "Skill",
					SlotIndex = 0,
					ExpiresAt = os.clock() + Constants.Combat.InputBufferWindow,
				}
			end
		end
	elseif
		input.KeyCode == Enum.KeyCode.One
		or input.KeyCode == Enum.KeyCode.Two
		or input.KeyCode == Enum.KeyCode.Three
		or input.KeyCode == Enum.KeyCode.Four
		or input.KeyCode == Enum.KeyCode.R
	then
		local slotIdx = if input.KeyCode == Enum.KeyCode.One
			then 1
			elseif input.KeyCode == Enum.KeyCode.Two then 2
			elseif input.KeyCode == Enum.KeyCode.Three then 3
			elseif input.KeyCode == Enum.KeyCode.Four then 4
			else 5
		local curChar = localPlayer.Character
		local isAwk = curChar ~= nil and curChar:GetAttribute("Awakened") == true
		if slotIdx ~= 5 or CharacterRegistry.ResolveSkill(getActiveConfig(), 5, isAwk) then
			local st = if curChar then (curChar:GetAttribute("State") :: string?) else nil
			local bfReady = (slotIdx == 1 or slotIdx == 4) and (os.clock() <= blackFlashWindowUntil or os.clock() <= blackFlashWatchUntil)
			if st == Constants.States.Idle or st == nil or bfReady then
				pendingBuffer = nil
				if hudController then
					hudController.PulseSkill(slotIdx)
				end
				triggerSkillSlot(slotIdx, true)
			else
				pendingBuffer = {
					Kind = "Skill",
					SlotIndex = slotIdx,
					ExpiresAt = os.clock() + Constants.Combat.InputBufferWindow,
				}
			end
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input.KeyCode == Enum.KeyCode.Space then
		isSpaceHeld = false
		combatActionRemote:FireServer("SpaceHold", false)
	elseif input.KeyCode == Enum.KeyCode.F then
		if isBlockHeld then
			isBlockHeld = false
			syncBlockingState(true)
		end
	elseif input.KeyCode == Enum.KeyCode.LeftShift then
		if not sprintToggleMode then
			isSprinting = false
			updateSprintSpeed()
		end
	elseif input.KeyCode == Enum.KeyCode.E then
		if heldSkillSlots[0] then
			triggerSkillSlot(0, false)
		end
	elseif
		input.KeyCode == Enum.KeyCode.One
		or input.KeyCode == Enum.KeyCode.Two
		or input.KeyCode == Enum.KeyCode.Three
		or input.KeyCode == Enum.KeyCode.Four
		or input.KeyCode == Enum.KeyCode.R
	then
		local releaseSlot = if input.KeyCode == Enum.KeyCode.One
			then 1
			elseif input.KeyCode == Enum.KeyCode.Two then 2
			elseif input.KeyCode == Enum.KeyCode.Three then 3
			elseif input.KeyCode == Enum.KeyCode.Four then 4
			else 5
		local curChar = localPlayer.Character
		local isAwk = curChar ~= nil and curChar:GetAttribute("Awakened") == true
		local skill = CharacterRegistry.ResolveSkill(getActiveConfig(), releaseSlot, isAwk)
		if heldSkillSlots[releaseSlot] or (skill and skill.Holdable) then
			heldSkillSlots[releaseSlot] = false
			useSkillRemote:FireServer(releaseSlot, false)
		end
	end
end)

local function toHorizontalLocal(rootCF: CFrame, worldVec: Vector3): Vector3
	local flatLook = Vector3.new(rootCF.LookVector.X, 0, rootCF.LookVector.Z)
	if flatLook.Magnitude < 0.05 then
		local up = rootCF.UpVector
		flatLook = Vector3.new(up.X, 0, up.Z)
	end
	local fwd = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)
	local right = Vector3.new(-fwd.Z, 0, fwd.X)
	return Vector3.new(worldVec:Dot(right), worldVec.Y, -worldVec:Dot(fwd))
end

local function restoreLocalUpright(character: Model, humanoid: Humanoid, liftOffset: number?)
	if not character.Parent or not humanoid.Parent or humanoid.Health <= 0 then
		return
	end
	if character:GetAttribute("GrabLocked") == true
		or character:GetAttribute("SurfacePinned") == true
		or character:GetAttribute("PhysicsRagdoll") == true
	then
		return
	end

	local rootP = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if rootP and rootP.Parent and not rootP.Anchored then
		local cam = Workspace.CurrentCamera
		local flat = Vector3.new(rootP.CFrame.LookVector.X, 0, rootP.CFrame.LookVector.Z)
		if flat.Magnitude < 0.05 then
			local up = rootP.CFrame.UpVector
			flat = Vector3.new(up.X, 0, up.Z)
		end
		if flat.Magnitude < 0.05 and cam then
			local camLook = cam.CFrame.LookVector
			flat = Vector3.new(camLook.X, 0, camLook.Z)
		end
		local uprightDir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)

		local pos = rootP.Position + Vector3.new(0, liftOffset or 0, 0)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		local ex: { Instance } = { character }
		local vfxF = Workspace:FindFirstChild("AnimeVFXFolder")
		local poolF = Workspace:FindFirstChild("AnimeVFXPool")
		if vfxF then
			table.insert(ex, vfxF)
		end
		if poolF then
			table.insert(ex, poolF)
		end
		rp.FilterDescendantsInstances = ex
		rp.RespectCanCollide = true

		local floorHit = Workspace:Raycast(pos + Vector3.new(0, 3.0, 0), Vector3.new(0, -9.0, 0), rp)
		if floorHit then
			local minStandY = floorHit.Position.Y + rootP.Size.Y * 0.5 + humanoid.HipHeight + 0.08
			if pos.Y < minStandY then
				pos = Vector3.new(pos.X, minStandY, pos.Z)
			end
		end

		rootP.AssemblyAngularVelocity = Vector3.zero
		rootP.CFrame = CFrame.lookAt(pos, pos + uprightDir)
	end

	humanoid.PlatformStand = false
	if not movementController then
		humanoid.AutoRotate = not isShiftLock
	end
	humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
	local curHumState = humanoid:GetState()
	if curHumState == Enum.HumanoidStateType.FallingDown
		or curHumState == Enum.HumanoidStateType.Physics
		or curHumState == Enum.HumanoidStateType.Ragdoll
	then
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

-- Atualiza rotação do personagem: mira 3D livre ao usar habilidade no ar, câmera fluida e ShiftLock (C) no plano horizontal
RunService.RenderStepped:Connect(function(dt: number)
	local clampedDt = math.clamp(dt, 1 / 240, 0.10)
	syncBlockingState(false)
	syncLocalJumpSuppression()

	local activeChar, activeHum = getCharacterAndHumanoid()
	local nowClock = os.clock()
	if hudController and (nowClock - lastHudTickAt) >= 0.05 then
		lastHudTickAt = nowClock
		if activeChar and activeHum then
			local awkVal = (activeChar:GetAttribute("Awakening") :: number?) or 0
			local isAwk = activeChar:GetAttribute("Awakened") == true
			local mLvl = localPlayer:GetAttribute("MasteryLevel") :: number?
			local mTitle = if mLvl then Localization.GetMasteryTierTitle(mLvl) else (localPlayer:GetAttribute("MasteryTitle") :: string?)
			hudController.UpdateVitals(activeHum.Health, activeHum.MaxHealth, awkVal, isAwk, mTitle, mLvl)
		end
		local dashLeft = if noCooldowns then 0 else math.max(0, localDashReadyAt - nowClock)
		local evasiveLeft = if noCooldowns then 0 else math.max(0, localEvasiveReadyAt - nowClock)
		local parryLeft = if noCooldowns then 0 else math.max(0, localParryReadyAt - nowClock)
		hudController.UpdateMobilityCooldowns(
			dashLeft,
			Constants.Movement.DashCooldown,
			evasiveLeft,
			Constants.Combat.EvasiveCooldown,
			parryLeft,
			Constants.Combat.PerfectBlockCooldown
		)
		hudController.UpdateStatusEffects(if activeChar then StatusEffects.GetCharacterActive(activeChar) else {})
	end

	if pendingBuffer and activeChar then
		tryFlushBufferedCommand(activeChar)
	end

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

	syncClientTempAirSuspend(character, root)

	if humanoid.MoveDirection.Magnitude > 0.1 then
		lastNonZeroMoveDir = Vector3.new(humanoid.MoveDirection.X, 0, humanoid.MoveDirection.Z).Unit
	end

	local state = (character:GetAttribute("State") :: string?) or Constants.States.Idle
	if state == Constants.States.Stunned or state == Constants.States.Ragdolled then
		isOrbitingLocal = false
		localOrbit = nil
	end

	local externalRotControl = false

	if character:GetAttribute("FuumaTransformed") == true then
		humanoid.AutoRotate = false
		externalRotControl = true
	end

	-- Mira automática no alvo cercado ao encadear skill 1/2 da Órbita Shunpo (sobrepõe câmera/ShiftLock brevemente)
	if not externalRotControl and os.clock() <= orbitFollowUntil and orbitFollowTarget and orbitFollowTarget.Parent then
		local tRoot = orbitFollowTarget:FindFirstChild("HumanoidRootPart") :: BasePart?
		local tHum = orbitFollowTarget:FindFirstChildOfClass("Humanoid")
		if tRoot and tHum and tHum.Health > 0 then
			local lookTarget = Vector3.new(tRoot.Position.X, root.Position.Y, tRoot.Position.Z)
			if (lookTarget - root.Position).Magnitude > 0.05 then
				root.CFrame = CFrame.lookAt(root.Position, lookTarget)
			end
			externalRotControl = true
		end
	end

	if not externalRotControl and isOrbitingLocal and state == Constants.States.Attacking then
		if localOrbit and localOrbit.Target.Parent then
			local tRoot = localOrbit.Target:FindFirstChild("HumanoidRootPart") :: BasePart?
			local tHum = localOrbit.Target:FindFirstChildOfClass("Humanoid")
			if tRoot and tHum and tHum.Health > 0 then
				local now = os.clock()
				local dt = math.clamp(now - localOrbit.LastClock, 0, 0.05)
				localOrbit.LastClock = now
				if dt > 0 then
					localOrbit.Theta += localOrbit.AngularSpeed * dt
				end

				local theta = localOrbit.Theta
				local tNow = tRoot.Position
				local radialDir = Vector3.new(math.cos(theta), 0, math.sin(theta))
				local distR = localOrbit.Radius
				local wallHit = Workspace:Raycast(tNow, radialDir * distR, localOrbit.WallParams)
				if wallHit then
					distR = math.max(4.5, wallHit.Distance - 2.2)
				end

				local destPos = tNow + radialDir * distR
				local floorRay = Workspace:Raycast(destPos + Vector3.new(0, 6, 0), Vector3.new(0, -16, 0), localOrbit.WallParams)
				if floorRay then
					if math.abs(tNow.Y - (floorRay.Position.Y + 3.0)) <= 4.5 then
						destPos = Vector3.new(destPos.X, floorRay.Position.Y + 3.0, destPos.Z)
					else
						destPos = Vector3.new(destPos.X, tNow.Y, destPos.Z)
					end
				end

				local curPos = root.Position
				local toDest = destPos - curPos
				local maxStep = 235 * math.max(dt, 1 / 240)
				local nextPos = if toDest.Magnitude <= maxStep then destPos else (curPos + toDest.Unit * maxStep)
				local tangentDir = Vector3.new(-math.sin(theta), 0, math.cos(theta)).Unit

				humanoid.AutoRotate = false
				root.CFrame = CFrame.lookAt(nextPos, nextPos + tangentDir)
				if dt > 0.001 then
					local stepVel = (nextPos - curPos) / dt
					root.AssemblyLinearVelocity = Vector3.new(stepVel.X, 0, stepVel.Z)
				else
					root.AssemblyLinearVelocity = tangentDir * (localOrbit.AngularSpeed * distR)
				end
				externalRotControl = true
			else
				localOrbit = nil
				isOrbitingLocal = false
				if not movementController then
					humanoid.AutoRotate = not isShiftLock
				end
			end
		end
	end

	if not externalRotControl and heldSkillSlots[0] then
		local utilNow = os.clock()
		if utilNow - lastUtilityAimClock >= 0.06 then
			local utilCfg = CharacterRegistry.ResolveUtility(getActiveConfig(), character:GetAttribute("Awakened") == true)
			if utilCfg and utilCfg.Holdable then
				lastUtilityAimClock = utilNow
				local tgt, mouseAim = findMouseAimTarget(15.0)
				local uAim = mouseAim or cam.CFrame.LookVector
				combatActionRemote:FireServer("UtilityAim", {
					AimDir = uAim,
					TargetHint = tgt,
				})
			end
		end
	end

	local isFreeAim = (not externalRotControl)
		and (character:GetAttribute("SkillFreeAim") == true)
		and state == Constants.States.Attacking

	if isFreeAim then
		wasFreeAim = true
		humanoid.AutoRotate = false
		externalRotControl = true

		-- Proteção instantânea (0ms no dono da física) ao tocar o chão durante mergulho aéreo (ex.: Punho de Ferro no ar)
		local touchingFloor = humanoid.FloorMaterial ~= Enum.Material.Air
		local floorYClient: number? = nil
		if not touchingFloor and root.AssemblyLinearVelocity.Y < -6 then
			local fRp = RaycastParams.new()
			fRp.FilterType = Enum.RaycastFilterType.Exclude
			local fEx: { Instance } = { character }
			local vfxF = Workspace:FindFirstChild("AnimeVFXFolder")
			local poolF = Workspace:FindFirstChild("AnimeVFXPool")
			if vfxF then
				table.insert(fEx, vfxF)
			end
			if poolF then
				table.insert(fEx, poolF)
			end
			fRp.FilterDescendantsInstances = fEx
			fRp.RespectCanCollide = true
			local fHit = Workspace:Raycast(root.Position + Vector3.new(0, 1.0, 0), Vector3.new(0, -(root.Size.Y * 0.5 + humanoid.HipHeight + 2.2), 0), fRp)
			if fHit then
				touchingFloor = true
				floorYClient = fHit.Position.Y
			end
		end

		if touchingFloor then
			for _, child in root:GetChildren() do
				if child:IsA("BodyVelocity") and child.Name ~= "SkillAirHold" and child.MaxForce.Y > 0 and child.Velocity.Y < -2 then
					local flatV = Vector3.new(child.Velocity.X, 0, child.Velocity.Z)
					child.MaxForce = Vector3.new(child.MaxForce.X, 0, child.MaxForce.Z)
					child.Velocity = flatV
				end
			end
			if floorYClient ~= nil then
				local minStandY = floorYClient + root.Size.Y * 0.5 + humanoid.HipHeight + 0.08
				if root.Position.Y < minStandY then
					local curLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
					local uDir = if curLook.Magnitude > 0.05 then curLook.Unit else Vector3.new(0, 0, -1)
					root.CFrame = CFrame.lookAt(Vector3.new(root.Position.X, minStandY, root.Position.Z), Vector3.new(root.Position.X, minStandY, root.Position.Z) + uDir)
				end
			end
		end

		-- Limita a inclinação do corpo (nunca deixa inclinar para dentro do chão ao tocar o piso)
		local camLook = cam.CFrame.LookVector
		local flatCam = Vector3.new(camLook.X, 0, camLook.Z)
		local horizDir = if flatCam.Magnitude > 0.05 then flatCam.Unit else Vector3.new(0, 0, -1)
		local maxDownPitch = if touchingFloor then 0 else -0.92
		local clampedY = math.clamp(camLook.Y, maxDownPitch, 0.92)
		local horizScale = math.sqrt(math.max(0.05, 1 - clampedY * clampedY))
		local safeAimDir = (horizDir * horizScale + Vector3.new(0, clampedY, 0)).Unit

		local gyro = root:FindFirstChild("SkillAirGyro") :: BodyGyro?
		if not gyro then
			gyro = Instance.new("BodyGyro")
			gyro.Name = "SkillAirGyro"
			gyro.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
			gyro.P = 28000
			gyro.D = 500
			gyro.Parent = root
		end
		gyro.CFrame = CFrame.lookAt(Vector3.zero, safeAimDir)

		local now = os.clock()
		if now - lastAimSyncClock >= 0.05 then
			lastAimSyncClock = now
			combatActionRemote:FireServer("SkillAim", camLook)
		end
	elseif wasFreeAim then
		wasFreeAim = false
		local oldGyro = root:FindFirstChild("SkillAirGyro")
		if oldGyro then
			oldGyro:Destroy()
		end
		-- Endireita o personagem na vertical ao terminar a habilidade no ar e garante altura segura acima do chão
		local flat = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if flat.Magnitude <= 0.05 then
			flat = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
		end
		local uprightDir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
		local pos = root.Position

		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		local ex: { Instance } = { character }
		local vfxF = Workspace:FindFirstChild("AnimeVFXFolder")
		local poolF = Workspace:FindFirstChild("AnimeVFXPool")
		if vfxF then
			table.insert(ex, vfxF)
		end
		if poolF then
			table.insert(ex, poolF)
		end
		rp.FilterDescendantsInstances = ex
		rp.RespectCanCollide = true

		local floorHit = Workspace:Raycast(pos + Vector3.new(0, 2.5, 0), Vector3.new(0, -6.5, 0), rp)
		if floorHit then
			local minStandY = floorHit.Position.Y + root.Size.Y * 0.5 + humanoid.HipHeight + 0.08
			if pos.Y < minStandY then
				pos = Vector3.new(pos.X, minStandY, pos.Z)
			end
		end

		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = CFrame.lookAt(pos, pos + uprightDir)
		local curHumState = humanoid:GetState()
		if curHumState == Enum.HumanoidStateType.FallingDown or curHumState == Enum.HumanoidStateType.Ragdoll then
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
		if not movementController then
			humanoid.AutoRotate = not isShiftLock
		end
	end

	-- Yuji Skill 4 (Arrancada Amaldiçoada): corre automaticamente para frente mesmo sem segurar W
	if not externalRotControl
		and character:GetAttribute("YujiSprinting") == true
		and state ~= Constants.States.Stunned
		and state ~= Constants.States.Ragdolled
		and character:GetAttribute("GrabLocked") ~= true
	then
		local runLook = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
		if runLook.Magnitude < 0.05 then
			runLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		end
		if runLook.Magnitude > 0.05 then
			humanoid:Move(runLook.Unit, false)
		end
	end

	-- Controlador unificado de movimentação, rotação suave em terceira pessoa e máquina de estados de animação
	local camFeel: MovementController.CameraFeelOutput? = nil
	if movementController and movementController.Character == character then
		local _locoSnap, feel = movementController:Step(clampedDt, {
			IsShiftLock = isShiftLock,
			IsSprinting = isSprinting,
			LastLocalM1Clock = lastLocalM1Clock,
			HasExternalRotationControl = externalRotControl,
		})
		camFeel = feel
	end

	-- Câmera dinâmica suave unificada (ShiftLock + movimentação anime arena + salto/pouso + FOV + shake de combate)
	do
		local motionOffset = if camFeel then camFeel.OffsetDelta else Vector3.zero
		local targetBase = getBaseCameraOffset() + motionOffset
		smoothedCamOffset = smoothedCamOffset:Lerp(targetBase, 1 - math.exp(-clampedDt * 18))

		landCamDip *= math.exp(-clampedDt * 16)
		if math.abs(landCamDip) < 0.002 then
			landCamDip = 0
		end
		local effectiveLandDip = if camFeel then math.min(landCamDip, camFeel.LandingDip) else landCamDip

		local targetKameFov = 0
		if kameCamMode ~= "None" then
			local curState = character:GetAttribute("State")
			if kameCamOwner ~= character or not character.Parent or curState == Constants.States.Stunned or curState == Constants.States.Ragdolled then
				kameCamMode = "None"
				kameCamOwner = nil
			elseif kameCamMode == "Charge" then
				local cElapsed = os.clock() - kameCamStartAt
				local cFrac = math.clamp(cElapsed / math.max(0.25, kameCamDuration), 0, 1)
				targetKameFov = -4.0 * cFrac
				if cFrac > 0.65 then
					local microTremor = ((cFrac - 0.65) / 0.35) * 0.24
					shakeAmplitude = math.max(shakeAmplitude, microTremor)
				end
			elseif kameCamMode == "Fire" then
				local fElapsed = os.clock() - kameCamStartAt
				local beamDur = math.max(0.25, kameCamDuration)
				if fElapsed >= beamDur then
					kameCamMode = "None"
					kameCamOwner = nil
					targetKameFov = 0
				else
					if fElapsed <= 0.06 then
						local p0 = fElapsed / 0.06
						targetKameFov = 7.0 * (1 - ((1 - p0) ^ 3))
					elseif fElapsed <= 0.24 then
						local p1 = (fElapsed - 0.06) / 0.18
						local smooth = p1 * p1 * (3 - 2 * p1)
						targetKameFov = 7.0 - 4.0 * smooth
					else
						targetKameFov = 3.0
					end
					if fElapsed <= 0.20 then
						shakeAmplitude = math.max(shakeAmplitude, 1.45 * (1 - 0.45 * (fElapsed / 0.20)))
					else
						shakeAmplitude = math.max(shakeAmplitude, 0.18)
					end
				end
			end
		end
		kameCamFov += (targetKameFov - kameCamFov) * (1 - math.exp(-clampedDt * 26))
		if kameCamMode == "None" and math.abs(kameCamFov) < 0.02 then
			kameCamFov = 0
		end

		local shakeVec = Vector3.zero
		if shakeAmplitude > 0.01 then
			shakeVec = Vector3.new(
				(math.random() - 0.5) * shakeAmplitude,
				(math.random() - 0.5) * shakeAmplitude,
				(math.random() - 0.5) * shakeAmplitude * 0.45
			)
			shakeAmplitude *= math.exp(-clampedDt * 22)
			if shakeAmplitude < 0.01 then
				shakeAmplitude = 0
			end
		end

		humanoid.CameraOffset = smoothedCamOffset + Vector3.new(0, effectiveLandDip, 0) + shakeVec

		if math.abs(combatFovKick) > 0.02 then
			combatFovKick *= math.exp(-clampedDt * combatFovKickDecay)
			if math.abs(combatFovKick) < 0.02 then
				combatFovKick = 0
			end
		end
		local moveFovDelta = if camFeel then camFeel.FovDelta else 0
		cam.FieldOfView = math.clamp(70 + moveFovDelta + combatFovKick + kameCamFov, 58, 94)
	end
end)

local function onStateChanged()
	updateSprintSpeed()
	syncLocalJumpSuppression()
	local character = localPlayer.Character
	if not character then
		return
	end
	local state = (character:GetAttribute("State") :: string?) or Constants.States.Idle
	if state == Constants.States.Idle then
		local hum = character:FindFirstChildOfClass("Humanoid")
		local rootP = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and rootP and rootP.CFrame.UpVector.Y < 0.98 then
			restoreLocalUpright(character, hum)
		end
		if isBlockHeld or (isWindowFocused and not UserInputService:GetFocusedTextBox() and UserInputService:IsKeyDown(Enum.KeyCode.F)) then
			syncBlockingState(true)
			return
		end
		if tryFlushBufferedCommand(character) then
			return
		end
	end
end

function tryDoubleJump()
	if not canDoubleJump then
		return
	end

	local character, humanoid = getCharacterAndHumanoid()
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end

	if isM1JumpSuppressed(character) then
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

	local flatMove = Vector3.new(humanoid.MoveDirection.X, 0, humanoid.MoveDirection.Z)
	-- Parkour estilo JJS: Wall-Hop ao apertar Espaço de frente para paredes/pilares no ar
	if wallHopsUsed < Constants.Parkour.MaxWallHops and (os.clock() - lastLocalWallHopAt) >= Constants.Parkour.WallHopCooldown then
		local probeDir = if flatMove.Magnitude > 0.15
			then flatMove.Unit
			else Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if probeDir.Magnitude > 0.05 then
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			local ex: { Instance } = { character }
			local vfxF = Workspace:FindFirstChild("AnimeVFXFolder")
			local poolF = Workspace:FindFirstChild("AnimeVFXPool")
			if vfxF then
				table.insert(ex, vfxF)
			end
			if poolF then
				table.insert(ex, poolF)
			end
			rp.FilterDescendantsInstances = ex
			rp.RespectCanCollide = true

			local wallHit = Workspace:Raycast(root.Position, probeDir.Unit * Constants.Parkour.WallDetectRange, rp)
			if wallHit and wallHit.Instance and wallHit.Instance.CanCollide and math.abs(wallHit.Normal.Y) <= 0.45 then
				wallHopsUsed += 1
				lastLocalWallHopAt = os.clock()
				local pushAway = wallHit.Normal * Constants.Parkour.WallHopAwayVelocity + probeDir.Unit * 8
				root.AssemblyLinearVelocity = Vector3.new(pushAway.X, Constants.Parkour.WallHopUpVelocity, pushAway.Z)
				if movementController then
					movementController:NotifyJump()
				end
				CombatSFX.PlayJump(root.Position, true)
				R15Animator.PlayWallHop(character, wallHit.Normal)
				shakeCamera(0.28)
				kickFOV(4.5, 0.18)
				combatActionRemote:FireServer("WallHop", wallHit.Normal)
				return
			end
		end
	end

	if hasDoubleJumped then
		return
	end

	hasDoubleJumped = true
	canDoubleJump = false

	local vel = root.AssemblyLinearVelocity
	local flipDir = "Forward"
	if flatMove.Magnitude > 0.1 then
		local localMove = toHorizontalLocal(root.CFrame, flatMove)
		if localMove.Z > 0.35 then
			flipDir = "Back"
		end
	end

	root.AssemblyLinearVelocity = Vector3.new(vel.X, 58, vel.Z)
	if movementController then
		movementController:NotifyJump()
	end
	CombatSFX.PlayJump(root.Position, true)
	R15Animator.PlayDoubleJump(character, flipDir)
	combatActionRemote:FireServer("DoubleJump", flipDir)
end

local function bindCharacter(character: Model)
	sasukeCounterToken += 1
	canDoubleJump = false
	hasDoubleJumped = false
	wallHopsUsed = 0
	localParryReadyAt = 0
	pendingBuffer = nil
	blackFlashWindowUntil = 0
	blackFlashWatchUntil = 0
	table.clear(heldSkillSlots)
	isOrbitingLocal = false
	orbitFollowTarget = nil
	orbitFollowUntil = 0
	localOrbit = nil
	isBlockHeld = isWindowFocused and not UserInputService:GetFocusedTextBox() and UserInputService:IsKeyDown(Enum.KeyCode.F)
	airToken += 1
	character:GetAttributeChangedSignal("State"):Connect(onStateChanged)
	character:GetAttributeChangedSignal("AirSuspended"):Connect(function()
		if character:GetAttribute("AirSuspended") ~= true then
			localAirSuspendUntil = 0
		end
	end)
	character:GetAttributeChangedSignal("M1LockUntil"):Connect(syncLocalJumpSuppression)
	character:GetAttributeChangedSignal("RasenganActive"):Connect(updateSprintSpeed)
	character:GetAttributeChangedSignal("ChidoriActive"):Connect(updateSprintSpeed)
	character:GetAttributeChangedSignal("Status_Paralyze"):Connect(function()
		updateSprintSpeed()
		syncLocalJumpSuppression()
	end)
	character:GetAttributeChangedSignal("YujiSprinting"):Connect(updateSprintSpeed)
	character:GetAttributeChangedSignal("GokuExhausted"):Connect(updateSprintSpeed)
	character:GetAttributeChangedSignal("Awakened"):Connect(function()
		updateSprintSpeed()
		refreshHUDForCharacter()
	end)
	character:GetAttributeChangedSignal("CharacterId"):Connect(refreshHUDForCharacter)
	refreshHUDForCharacter()
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	character:WaitForChild("UpperTorso", 5)
	local boundRoot = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if humanoid then
		character:GetAttributeChangedSignal("GrabLocked"):Connect(function()
			if not character.Parent or not humanoid.Parent or humanoid.Health <= 0 then
				return
			end
			if character:GetAttribute("GrabLocked") ~= true then
				restoreLocalUpright(character, humanoid)
			end
		end)
		if boundRoot then
			boundRoot:GetPropertyChangedSignal("Anchored"):Connect(function()
				if not character.Parent or not humanoid.Parent or humanoid.Health <= 0 then
					return
				end
				if not boundRoot.Anchored then
					restoreLocalUpright(character, humanoid)
				end
			end)
		end
		character:GetAttributeChangedSignal("PhysicsRagdoll"):Connect(function()
			if not character.Parent or not humanoid.Parent or humanoid.Health <= 0 then
				return
			end
			if character:GetAttribute("PhysicsRagdoll") == true then
				humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
				humanoid.PlatformStand = true
				humanoid.AutoRotate = false
				humanoid:ChangeState(Enum.HumanoidStateType.Physics)
				for _, limbName in {
					"Head",
					"UpperTorso",
					"LeftUpperArm",
					"LeftLowerArm",
					"RightUpperArm",
					"RightLowerArm",
					"LeftUpperLeg",
					"LeftLowerLeg",
					"RightUpperLeg",
					"RightLowerLeg",
				} do
					local limb = character:FindFirstChild(limbName)
					if limb and limb:IsA("BasePart") then
						limb.AssemblyAngularVelocity = Vector3.new(
							(math.random() - 0.5) * 18,
							(math.random() - 0.5) * 14,
							(math.random() - 0.5) * 18
						)
					end
				end
			else
				restoreLocalUpright(character, humanoid, 0.8)
			end
		end)
		character:GetAttributeChangedSignal("SurfacePinned"):Connect(function()
			if not character.Parent or not humanoid.Parent or humanoid.Health <= 0 then
				return
			end
			if character:GetAttribute("SurfacePinned") == true then
				humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
				humanoid.PlatformStand = true
				humanoid.AutoRotate = false
				humanoid:ChangeState(Enum.HumanoidStateType.Physics)
			elseif character:GetAttribute("PhysicsRagdoll") ~= true then
				restoreLocalUpright(character, humanoid)
			end
		end)
		if movementController then
			movementController:Destroy()
			movementController = nil
		end
		movementController = MovementController.Bind(character)
		attachCameraToHumanoid(humanoid)
		R15Animator.BindCharacter(character)
		updateSprintSpeed()

		local lastAirPeakY = 0
		local isAirborne = false
		humanoid.StateChanged:Connect(function(_oldState, newState)
			local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if newState == Enum.HumanoidStateType.Jumping then
				if rootPart then
					lastAirPeakY = math.max(lastAirPeakY, rootPart.Position.Y)
					if not isAirborne then
						CombatSFX.PlayJump(rootPart.Position, false)
					end
				end
				isAirborne = true
			elseif newState == Enum.HumanoidStateType.Freefall then
				if rootPart then
					lastAirPeakY = math.max(lastAirPeakY, rootPart.Position.Y)
				end
				isAirborne = true
			end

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
				if rootPart and isAirborne then
					local dropHeight = lastAirPeakY - rootPart.Position.Y
					if dropHeight >= 1.8 or newState == Enum.HumanoidStateType.Landed then
						CombatSFX.PlayLand(rootPart.Position, dropHeight >= 16 or hasDoubleJumped)
						if movementController then
							movementController:NotifyLandingImpact(math.clamp(dropHeight / 28, 0.25, 1.0))
						else
							landCamDip = math.min(landCamDip, -math.clamp(dropHeight * 0.015, 0.05, 0.26))
						end
						if dropHeight >= 15 or hasDoubleJumped then
							AnimeVFX.SpawnDustBurst(rootPart.Position - Vector3.new(0, 2.3, 0), nil, 5)
						end
					end
				end
				isAirborne = false
				lastAirPeakY = 0
				airToken += 1
				canDoubleJump = false
				hasDoubleJumped = false
				wallHopsUsed = 0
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
		StatusEffectVFX.BindCharacter(child)
		attachCharacterCosmeticWatcher(child)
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
				StatusEffectVFX.BindCharacter(child)
				attachCharacterCosmeticWatcher(child)
			end
		end)
	end
end)

AnimeVFX.SetupLighting()
CombatSFX.Init()
initDamagePopupPool()
R15Animator.Start()
createBasicHUD()
if hudController then
	hudController.SyncOptions()
end
Workspace:GetAttributeChangedSignal("ServerMode"):Connect(function()
	local isTraining = ServerModeConfig.IsTrainingMode(Workspace)
	if not isTraining then
		noCooldowns = false
		showHitboxes = false
	end
	AnimeVFX.ApplyEnvironmentLighting(isTraining)
	if hudController then
		hudController.SyncOptions()
	end
end)
Workspace:GetAttributeChangedSignal("ArenaMapId"):Connect(function()
	AnimeVFX.ApplyEnvironmentLighting(ServerModeConfig.IsTrainingMode(Workspace))
end)
refreshHUDForCharacter()

if localPlayer.Character then
	bindCharacter(localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(bindCharacter)
