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
local CharacterRegistry = require(Shared:WaitForChild("Characters"))

local R15Animator = require(script:WaitForChild("R15Animator"))
local AnimeVFX = require(script:WaitForChild("AnimeVFX"))
local YujiVFX = require(script:WaitForChild("YujiVFX"))
local BattlegroundsHUD = require(script:WaitForChild("BattlegroundsHUD"))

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
local isBlockHeld = false
local isWindowFocused = true
local lastBlockSyncAt = 0
local blackFlashWindowUntil = 0
local canDoubleJump = false
local hasDoubleJumped = false
local airToken = 0
local tryDoubleJump: () -> ()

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

refreshHUDForCharacter = function()
	if hudController then
		hudController.RefreshCharacter()
	end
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
	UserInputService.MouseBehavior = if isShiftLock
		then Enum.MouseBehavior.LockCenter
		else Enum.MouseBehavior.Default

	local _, humanoid = getCharacterAndHumanoid()
	if humanoid then
		humanoid.AutoRotate = not isShiftLock
		humanoid.CameraOffset = getBaseCameraOffset()
	end
	if hudController then
		hudController.SyncOptions()
	end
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
	local hud = BattlegroundsHUD.Create(playerGui, {
		GetCharacterId = getActiveCharacterId,
		GetSkinId = getActiveSkinId,
		GetConfig = getActiveConfig,
		SelectCharacter = function(charId: string, skinId: string)
			combatActionRemote:FireServer("SelectCharacter", {
				CharacterId = charId,
				SkinId = skinId,
			})
		end,
		UseSkill = function(slotIndex: number, isPressed: boolean)
			if slotIndex == 4 and isPressed and os.clock() <= blackFlashWindowUntil then
				blackFlashWindowUntil = 0
				combatActionRemote:FireServer("BlackFlashTrigger")
				return
			end
			local cam = Workspace.CurrentCamera
			useSkillRemote:FireServer(
				slotIndex,
				isPressed,
				if isPressed and cam then cam.CFrame.LookVector else nil
			)
		end,
		ToggleSprintMode = function(): boolean
			sprintToggleMode = not sprintToggleMode
			if not sprintToggleMode and not UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
				isSprinting = false
				updateSprintSpeed()
			end
			return sprintToggleMode
		end,
		ToggleShiftLock = function(): boolean
			isShiftLock = not isShiftLock
			applyShiftLockVisuals()
			return isShiftLock
		end,
		ToggleNoCooldown = function(): boolean
			noCooldowns = not noCooldowns
			combatActionRemote:FireServer("ToggleNoCooldown", noCooldowns)
			if noCooldowns and hudController then
				hudController.ClearCooldowns()
			end
			return noCooldowns
		end,
		ToggleDamageNumbers = function(): boolean
			showDamageNumbers = not showDamageNumbers
			return showDamageNumbers
		end,
		ToggleHitboxes = function(): boolean
			showHitboxes = not showHitboxes
			combatActionRemote:FireServer("ToggleHitboxDebug", showHitboxes)
			return showHitboxes
		end,
		GetStates = function()
			return {
				SprintToggleMode = sprintToggleMode,
				ShiftLock = isShiftLock,
				NoCooldowns = noCooldowns,
				DamageNumbers = showDamageNumbers,
				ShowHitboxes = showHitboxes,
			}
		end,
	})
	hudController = hud
	AnimeVFX.RegisterScreenGui(hud.ScreenGui)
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
		local isAntiMagic = attCfg.VFXStyle == "AntiMagic"
		local color = if isFinisher
			then (if isCursed then Color3.fromRGB(45, 200, 255) elseif isAntiMagic then Color3.fromRGB(235, 30, 58) else Color3.fromRGB(255, 85, 25))
			else (if isCursed then Color3.fromRGB(115, 230, 255) elseif isAntiMagic then Color3.fromRGB(255, 75, 98) else Color3.fromRGB(255, 205, 105))
		spawnHitEffect(data.Target, color, isFinisher)
		if isFinisher and (data.Attacker == localPlayer.Character or data.Target == localPlayer.Character) then
			AnimeVFX.PlayImpactFrame(color, 0.045, false)
		end
		if data.Attacker == localPlayer.Character and typeof(data.Damage) == "number" then
			local dmg = data.Damage :: number
			local dmgCol = if isAntiMagic
				then (if isFinisher then Color3.fromRGB(255, 50, 78) else Color3.fromRGB(255, 125, 145))
				else (if isFinisher then Color3.fromRGB(255, 95, 45) else Color3.fromRGB(255, 235, 130))
			spawnDamageNumber(data.Target, dmg, dmgCol, isFinisher)
			if hudController then
				hudController.RegisterComboHit(dmg, color)
			end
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
		if hudController then
			hudController.StartCooldown(data.Slot :: number, data.Cooldown :: number)
		end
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
		elseif data.Character == localPlayer.Character and skillId == "BlackSlash" then
			task.delay(windup, function()
				shakeCamera(0.55)
				kickFOV(6, 0.24)
			end)
		elseif data.Character == localPlayer.Character and skillId == "BlackHurricane" then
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
		local isAntiMagic = skillId == "BlackHurricane" or skillId == "BlackSlash" or skillId == "BlackMeteorite" or skillId == "BlackDivider"
		local sparkColor = if isCursed
			then Color3.fromRGB(55, 205, 255)
			elseif isAntiMagic then Color3.fromRGB(235, 28, 56)
			else Color3.fromRGB(255, 110, 25)
		local dmgColor = if isCursed
			then Color3.fromRGB(85, 220, 255)
			elseif isAntiMagic then Color3.fromRGB(255, 75, 100)
			else Color3.fromRGB(255, 150, 40)
		spawnHitEffect(data.Target, sparkColor, isHeavy)
		if data.Attacker == localPlayer.Character then
			if typeof(data.Damage) == "number" then
				local dmg = data.Damage :: number
				spawnDamageNumber(data.Target, dmg, dmgColor, isHeavy)
				if hudController then
					hudController.RegisterComboHit(dmg, dmgColor)
				end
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
			local dmg = data.Damage :: number
			local echoColor = Color3.fromRGB(120, 240, 255)
			spawnDamageNumber(data.Target, dmg, echoColor, true)
			if hudController then
				hudController.RegisterComboHit(dmg, echoColor)
			end
		end
	elseif eventType == "BlackFlashWindow" and typeof(data.Character) == "Instance" and data.Character:IsA("Model") then
		local dur = (data.Duration :: number?) or 0.34
		YujiVFX.SpawnBlackFlashTimingRing(data.Character, dur)
		blackFlashWindowUntil = os.clock() + dur + 0.04
		if hudController then
			hudController.ShowBlackFlashPrompt(dur)
		end
	elseif eventType == "BlackFlashCritArmed" then
		blackFlashWindowUntil = 0
		if hudController then
			hudController.ShowBlackFlashArmed()
		end
	elseif eventType == "BlackFlashHit" and typeof(data.Target) == "Instance" and data.Target:IsA("Model") then
		local isCrit = data.Critical == true
		if data.Attacker == localPlayer.Character and typeof(data.Damage) == "number" then
			local dmg = data.Damage :: number
			local bfColor = if isCrit then Color3.fromRGB(255, 35, 70) else Color3.fromRGB(255, 95, 115)
			spawnDamageNumber(data.Target, dmg, bfColor, true)
			if hudController then
				hudController.RegisterComboHit(dmg, bfColor)
			end
		end
		if data.Target == localPlayer.Character then
			shakeCamera(1.3)
		end
	elseif eventType == "AntiMagicSlashWave"
		and typeof(data.StartPos) == "Vector3"
		and typeof(data.AimDir) == "Vector3"
	then
		local dist = (data.Distance :: number?) or 46
		local dur = (data.Duration :: number?) or 0.56
		R15Animator.PlayAntiMagicSlashWave(data.StartPos :: Vector3, data.AimDir :: Vector3, dist, dur)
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
			elseif skillId == "BlackDivider" then
				shakeCamera(0.5)
				task.delay(0.24, function()
					shakeCamera(0.75)
					kickFOV(6, 0.22)
				end)
				task.delay(1.26, function()
					shakeCamera(1.55)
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
		local gbDur = (data.Duration :: number?) or 1.5
		R15Animator.PlayGuardBreak(data.Target, gbDur)
		spawnHitEffect(data.Target, Color3.fromRGB(255, 65, 50), true)
		if data.Attacker == localPlayer.Character and typeof(data.Damage) == "number" then
			local dmg = data.Damage :: number
			local gbColor = Color3.fromRGB(255, 75, 75)
			spawnDamageNumber(data.Target, dmg, gbColor, true)
			if hudController then
				hudController.RegisterComboHit(dmg, gbColor)
			end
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

local function syncBlockingState(forceSend: boolean?)
	local character, humanoid = getCharacterAndHumanoid()
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end

	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local wantsBlock = isWindowFocused and not typing and (isBlockHeld or UserInputService:IsKeyDown(Enum.KeyCode.F))
	local state = (character:GetAttribute("State") :: string?) or Constants.States.Idle
	local now = os.clock()

	if wantsBlock then
		if state == Constants.States.Idle and (forceSend or now - lastBlockSyncAt >= 0.12) then
			lastBlockSyncAt = now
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
		if not gameProcessed then
			tryDoubleJump()
		end
	elseif input.KeyCode == Enum.KeyCode.F then
		if not isBlockHeld then
			isBlockHeld = true
			syncBlockingState(true)
		end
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
		if hudController then
			hudController.ToggleCharacterMenu()
		end
	elseif input.KeyCode == Enum.KeyCode.One then
		if hudController then
			hudController.PulseSkill(1)
		end
		local cam = Workspace.CurrentCamera
		useSkillRemote:FireServer(1, true, if cam then cam.CFrame.LookVector else nil)
	elseif input.KeyCode == Enum.KeyCode.Two then
		if hudController then
			hudController.PulseSkill(2)
		end
		local cam = Workspace.CurrentCamera
		useSkillRemote:FireServer(2, true, if cam then cam.CFrame.LookVector else nil)
	elseif input.KeyCode == Enum.KeyCode.Three then
		if hudController then
			hudController.PulseSkill(3)
		end
		local cam = Workspace.CurrentCamera
		useSkillRemote:FireServer(3, true, if cam then cam.CFrame.LookVector else nil)
	elseif input.KeyCode == Enum.KeyCode.Four then
		if hudController then
			hudController.PulseSkill(4)
		end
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
		if isBlockHeld then
			isBlockHeld = false
			syncBlockingState(true)
		end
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
	syncBlockingState(false)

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
	if state == Constants.States.Idle then
		if isBlockHeld or (isWindowFocused and not UserInputService:GetFocusedTextBox() and UserInputService:IsKeyDown(Enum.KeyCode.F)) then
			syncBlockingState(true)
			return
		end
		if os.clock() <= m1BufferUntil then
			m1BufferUntil = 0
			combatActionRemote:FireServer("M1")
		end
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
	isBlockHeld = isWindowFocused and not UserInputService:GetFocusedTextBox() and UserInputService:IsKeyDown(Enum.KeyCode.F)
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

AnimeVFX.SetupLighting()
R15Animator.Start()
createBasicHUD()
refreshHUDForCharacter()

if localPlayer.Character then
	bindCharacter(localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(bindCharacter)
