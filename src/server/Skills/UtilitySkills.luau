--!strict

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local UtilitySkills = {}

type UtilityChargeState = {
	Key: string,
	Cooldown: number,
	MaxCharges: number,
	ReadyAt: { number },
}

type UtilityHoldState = {
	Token: number,
	UtilityId: string,
	Released: boolean,
	Charging: boolean,
	AimDir: Vector3?,
	TargetHint: Model?,
}

local utilityCharges: { [Player]: UtilityChargeState } = {}
local utilityHolds: { [Player]: UtilityHoldState } = {}
local lastRapidFireAt: { [Player]: number } = {}
local kiHandFlip: { [Model]: boolean } = {}
local holdTokenCounter = 0

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function ensureChargeState(player: Player, utility: any): UtilityChargeState
	local maxCharges = math.max(1, utility.MaxCharges or 1)
	local cd = math.max(0.5, utility.Cooldown or 15)
	local cur = utilityCharges[player]
	if cur and cur.Key == utility.Id and cur.MaxCharges == maxCharges then
		cur.Cooldown = cd
		return cur
	end
	local readyAt: { number } = {}
	for i = 1, maxCharges do
		readyAt[i] = 0
	end
	local created: UtilityChargeState = {
		Key = utility.Id,
		Cooldown = cd,
		MaxCharges = maxCharges,
		ReadyAt = readyAt,
	}
	utilityCharges[player] = created
	return created
end

local function sendUtilitySync(player: any, st: UtilityChargeState, vfxRemote: RemoteEvent)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not player.Parent then
		return
	end
	local now = os.clock()
	local remList: { number } = {}
	for i = 1, st.MaxCharges do
		table.insert(remList, math.max(0, (st.ReadyAt[i] or 0) - now))
	end
	vfxRemote:FireClient(player, "UtilitySync", {
		UtilityId = st.Key,
		MaxCharges = st.MaxCharges,
		Cooldown = st.Cooldown,
		RemDurations = remList,
	})
end

local function findAvailableChargeSlot(st: UtilityChargeState, now: number): number?
	for i = 1, st.MaxCharges do
		if now >= (st.ReadyAt[i] or 0) then
			return i
		end
	end
	return nil
end

local function peekAvailableCharge(player: Player, utility: any, isNoCooldown: boolean): boolean
	if isNoCooldown then
		return true
	end
	local st = ensureChargeState(player, utility)
	return findAvailableChargeSlot(st, os.clock()) ~= nil
end

local function consumeCharge(player: Player, utility: any, isNoCooldown: boolean, vfxRemote: RemoteEvent): boolean
	local st = ensureChargeState(player, utility)
	if isNoCooldown then
		for i = 1, st.MaxCharges do
			st.ReadyAt[i] = 0
		end
		sendUtilitySync(player, st, vfxRemote)
		return true
	end
	local now = os.clock()
	local idx = findAvailableChargeSlot(st, now)
	if not idx then
		return false
	end
	st.ReadyAt[idx] = now + st.Cooldown
	sendUtilitySync(player, st, vfxRemote)
	return true
end

local function resolveUtilityActorChar(actor: any): (boolean, Model?)
	if typeof(actor) ~= "Instance" then
		return false, nil
	end
	if actor:IsA("Player") then
		return true, actor.Character
	end
	if actor:IsA("Model") then
		return false, actor
	end
	return false, nil
end

local function cancelPendingHold(player: any, vfxRemote: RemoteEvent?)
	local hold = utilityHolds[player]
	if not hold then
		return
	end
	utilityHolds[player] = nil
	local _, char = resolveUtilityActorChar(player)
	if hold.Charging and vfxRemote and char then
		vfxRemote:FireAllClients("UtilityKiChargeEnd", {
			Character = char,
		})
	end
end

function UtilitySkills.ClearPlayer(player: any, vfxRemote: RemoteEvent?)
	cancelPendingHold(player, vfxRemote)
	utilityCharges[player] = nil
	lastRapidFireAt[player] = nil
	local isPlayer = resolveUtilityActorChar(player)
	if isPlayer and vfxRemote and player.Parent then
		vfxRemote:FireClient(player, "UtilitySync", {
			Reset = true,
		})
	end
end

function UtilitySkills.ResetCooldowns(player: any, utility: any?, vfxRemote: RemoteEvent?)
	utilityCharges[player] = nil
	lastRapidFireAt[player] = nil
	local isPlayer = resolveUtilityActorChar(player)
	if not isPlayer or not vfxRemote or not player.Parent then
		return
	end
	if utility then
		local st = ensureChargeState(player, utility)
		sendUtilitySync(player, st, vfxRemote)
	else
		vfxRemote:FireClient(player, "UtilitySync", {
			Reset = true,
		})
	end
end

local function resolveFallbackDir(root: BasePart, aimDir: Vector3?): Vector3
	if aimDir and aimDir.Magnitude > 0.05 then
		return aimDir.Unit
	end
	return root.CFrame.LookVector
end

-- Utilitário Ninja [E]: Naruto (Kunai) / Sasuke (Shuriken de 4 pontas)
-- Movimento totalmente livre, cooldown de 15s, 5 de dano, mira automática e colisão metálica entre projéteis.
local function launchNinjaUtility(
	ctx: any,
	player: any,
	character: Model,
	utility: any,
	aimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent,
	skipConsume: boolean?
)
	local root = getRoot(character)
	if not root then
		return
	end

	local isNoCd = skipConsume == true or ctx.NoCooldowns[player] == true
	if not skipConsume then
		if not consumeCharge(player, utility, isNoCd, vfxRemote) then
			return
		end
	end

	local fallbackDir = resolveFallbackDir(root, aimDir)
	local handSide = root.CFrame.RightVector * 0.75
	local startPos = root.Position + fallbackDir * 2.1 + handSide + Vector3.new(0, 0.55, 0)
	local flyDir = ctx.CombatUtils.ResolveAutoAimDirection(character, startPos, fallbackDir, targetHint, 92, 22)

	local distance = 88
	local speed = 132
	local duration = distance / speed
	local isKunai = utility.Id == "UtilityKunai"
	local projId = ctx.ProjectileService.NextId(if isKunai then "UtilKunai" else "UtilShuriken")
	local isRed = character:GetAttribute("Awakened") == true

	vfxRemote:FireAllClients("UtilityCast", {
		Character = character,
		Kind = "ThrowRight",
		Duration = 0.24,
		Element = "Wind",
	})
	vfxRemote:FireAllClients("UtilityMetalThrow", {
		ProjId = projId,
		Attacker = character,
		IsKunai = isKunai,
		IsRed = isRed,
		StartPos = startPos,
		AimDir = flyDir,
		Distance = distance,
		Duration = duration,
	})

	ctx.ProjectileService.Spawn({
		Id = projId,
		Owner = character,
		OriginalLauncher = character,
		SkillId = utility.Id,
		Category = ctx.CombatUtils.DamageCategories.Physical,
		IsMetal = true,
		IsAntiMagic = false,
		Origin = startPos,
		Direction = flyDir,
		Speed = speed,
		MaxDistance = distance,
		HitboxSize = Vector3.new(2.5, 2.5, 3.2),
		ClashRadius = 1.35,
		DebugColor = if isKunai then Color3.fromRGB(255, 195, 110) else Color3.fromRGB(165, 215, 255),
		Damage = utility.Damage or 5,
		GuardBreak = utility.GuardBreak == true,
		StunDuration = 0.45,
		Heavy = false,
		PushHoriz = 10,
		PushUp = 0,
		PushDur = 0.12,
		BlockPushHoriz = 4,
		CheckWorld = true,
		BreakTier = "Light",
		PierceDestructible = false,
		CarveRadius = 1.6,
		VfxRemote = vfxRemote,
		ApplyPushFn = ctx.ApplyPush,
	})
end

-- Ki Blast [E] (Goku e futuros personagens de Dragon Ball):
-- * 5 cargas individuais com recarga de 15s cada;
-- * Toque rápido (spam em movimento): 5 de dano, rápido, bloqueável, alterna as mãos com mira automática;
-- * Segurar e soltar: consome 1 carga, dispara esfera maior e mais lenta (10 de dano, GuardBreak, mira automática).
local function spawnKiBlastSegment(
	ctx: any,
	ownerChar: Model,
	origLauncher: Model?,
	origPos: Vector3,
	dirVec: Vector3,
	isChargedBig: boolean,
	reflectCount: number,
	utilityId: string,
	vfxRemote: RemoteEvent
)
	local distance = if isChargedBig then 76 else 78
	local speed = if isChargedBig then 38 else 122
	local duration = distance / speed
	local isKaioken = (reflectCount > 0)
		or (ownerChar:GetAttribute("GokuKaioken") == true)
		or (ownerChar:GetAttribute("Awakened") == true)
	local projId = ctx.ProjectileService.NextId(if isChargedBig then "UtilBigKi" else "UtilKi")

	vfxRemote:FireAllClients("KiShot", {
		ProjId = projId,
		Attacker = ownerChar,
		StartPos = origPos,
		AimDir = dirVec,
		Distance = distance,
		Duration = duration,
		Kaioken = isKaioken,
		Big = isChargedBig,
	})

	ctx.ProjectileService.Spawn({
		Id = projId,
		Owner = ownerChar,
		OriginalLauncher = origLauncher or ownerChar,
		SkillId = utilityId,
		Category = ctx.CombatUtils.DamageCategories.MagicEnergy,
		IsMetal = false,
		IsAntiMagic = false,
		ReflectCount = reflectCount,
		Origin = origPos,
		Direction = dirVec,
		Speed = speed,
		MaxDistance = distance,
		HitboxSize = if isChargedBig then Vector3.new(5.6, 5.6, 6.4) else Vector3.new(3.4, 3.4, 4.0),
		ClashRadius = if isChargedBig then 2.9 else 1.85,
		DebugColor = if isChargedBig then Color3.fromRGB(255, 165, 45) else Color3.fromRGB(255, 215, 75),
		Damage = if isChargedBig then 10 else 5,
		GuardBreak = isChargedBig,
		StunDuration = if isChargedBig then 0.65 else 0.42,
		Heavy = isChargedBig,
		PushHoriz = if isChargedBig then 38 else 12,
		PushUp = if isChargedBig then 10 else 0,
		PushDur = if isChargedBig then 0.22 else 0.14,
		BlockPushHoriz = if isChargedBig then 18 else 5,
		CheckWorld = true,
		BreakTier = if isChargedBig then "Medium" else "Light",
		PierceDestructible = false,
		CarveRadius = if isChargedBig then 4.0 else 2.2,
		VfxRemote = vfxRemote,
		ApplyPushFn = ctx.ApplyPush,
		OnReflect = function(defender, reflectOrigin, reflectDir, nextReflect, originalLauncher)
			spawnKiBlastSegment(ctx, defender, originalLauncher, reflectOrigin, reflectDir, isChargedBig, nextReflect, utilityId, vfxRemote)
		end,
	})
end

local function handleKiBlastUtility(
	ctx: any,
	player: Player,
	character: Model,
	utility: any,
	aimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent
)
	local isNoCd = ctx.NoCooldowns[player] == true
	local now = os.clock()
	if (now - (lastRapidFireAt[player] or 0)) < 0.11 then
		return
	end
	if not peekAvailableCharge(player, utility, isNoCd) then
		return
	end

	cancelPendingHold(player, vfxRemote)
	local holdStartedAt = os.clock()
	holdTokenCounter += 1
	local myToken = holdTokenCounter
	local holdState: UtilityHoldState = {
		Token = myToken,
		UtilityId = utility.Id,
		Released = false,
		Charging = false,
		AimDir = aimDir,
		TargetHint = targetHint,
	}
	utilityHolds[player] = holdState

	task.spawn(function()
		local tapThreshold = 0.20
		local minBigHold = 1.0
		local maxHold = utility.MaxHoldDuration or 3.0
		local thresholdAt = holdStartedAt + tapThreshold
		while os.clock() < thresholdAt do
			local hum = character:FindFirstChildOfClass("Humanoid")
			if
				holdState.Released
				or utilityHolds[player] ~= holdState
				or not character.Parent
				or not hum
				or hum.Health <= 0
				or not ctx.StateManager.CanAct(character)
				or character:GetAttribute("GokuExhausted") == true
			then
				break
			end
			RunService.Heartbeat:Wait()
		end

		local hum = character:FindFirstChildOfClass("Humanoid")
		if
			utilityHolds[player] ~= holdState
			or not character.Parent
			or not hum
			or hum.Health <= 0
			or not ctx.StateManager.CanAct(character)
			or character:GetAttribute("GokuExhausted") == true
		then
			if utilityHolds[player] == holdState then
				utilityHolds[player] = nil
			end
			return
		end

		local function fireKiNow(isBig: boolean, forceRightHand: boolean)
			local curRoot = getRoot(character)
			if not curRoot then
				return
			end
			if not consumeCharge(player, utility, ctx.NoCooldowns[player] == true, vfxRemote) then
				return
			end
			lastRapidFireAt[player] = os.clock()

			local useRight = forceRightHand
			if not forceRightHand then
				kiHandFlip[character] = not kiHandFlip[character]
				useRight = kiHandFlip[character] == true
			end

			local fallbackDir = resolveFallbackDir(curRoot, holdState.AimDir)
			local sideOffset = curRoot.CFrame.RightVector * (if useRight then 0.85 else -0.85)
			local startPos = curRoot.Position + fallbackDir * 2.1 + sideOffset + Vector3.new(0, 0.45, 0)
			local flyDir = ctx.CombatUtils.ResolveAutoAimDirection(character, startPos, fallbackDir, holdState.TargetHint, 90, 22)

			vfxRemote:FireAllClients("UtilityCast", {
				Character = character,
				Kind = if useRight then "KiTapR" else "KiTapL",
				Duration = if isBig then 0.28 else 0.19,
				Element = "Energy",
			})
			spawnKiBlastSegment(ctx, character, character, startPos, flyDir, isBig, 0, utility.Id, vfxRemote)
		end

		-- Toque rápido: dispara na hora o Ki Blast leve de 5 de dano
		if holdState.Released then
			utilityHolds[player] = nil
			fireKiNow(false, false)
			return
		end

		-- Segurando [E]: carrega esfera de Ki na mão sem prender o movimento; precisa segurar >= 1s para virar grande e sai sozinho aos 3s
		holdState.Charging = true
		local isKaioken = (character:GetAttribute("GokuKaioken") == true) or (character:GetAttribute("Awakened") == true)
		local readyVisualDur = math.max(0.15, minBigHold - (os.clock() - holdStartedAt))
		vfxRemote:FireAllClients("UtilityKiChargeStart", {
			Character = character,
			MaxHold = maxHold,
			ReadyHold = readyVisualDur,
			Kaioken = isKaioken,
		})

		local timedOutAutoFire = false
		while not holdState.Released do
			if (os.clock() - holdStartedAt) >= maxHold then
				timedOutAutoFire = true
				break
			end
			local curHum = character:FindFirstChildOfClass("Humanoid")
			if
				utilityHolds[player] ~= holdState
				or not character.Parent
				or not curHum
				or curHum.Health <= 0
				or not ctx.StateManager.CanAct(character)
				or character:GetAttribute("GokuExhausted") == true
				or character:GetAttribute("GrabLocked") == true
			then
				break
			end
			RunService.Heartbeat:Wait()
		end

		vfxRemote:FireAllClients("UtilityKiChargeEnd", {
			Character = character,
		})
		local canFireCleanly = (holdState.Released or timedOutAutoFire) and utilityHolds[player] == holdState
		if utilityHolds[player] == holdState then
			utilityHolds[player] = nil
		end

		local endHum = character:FindFirstChildOfClass("Humanoid")
		if
			not canFireCleanly
			or not character.Parent
			or not endHum
			or endHum.Health <= 0
			or not ctx.StateManager.CanAct(character)
			or character:GetAttribute("GokuExhausted") == true
		then
			return
		end

		local heldElapsed = os.clock() - holdStartedAt
		local fireBig = timedOutAutoFire or heldElapsed >= minBigHold
		fireKiNow(fireBig, fireBig)
	end)
end

function UtilitySkills.UpdateAim(player: Player, aimDir: Vector3?, targetHint: Model?)
	local hold = utilityHolds[player]
	if not hold then
		return
	end
	if aimDir and aimDir.Magnitude > 0.05 then
		hold.AimDir = aimDir.Unit
	end
	hold.TargetHint = if targetHint and targetHint.Parent then targetHint else nil
end

function UtilitySkills.HandleUse(
	ctx: any,
	player: any,
	isPressed: boolean,
	aimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent,
	characterOverride: Model?,
	utilityOverride: any?,
	skipConsume: boolean?
)
	if not isPressed then
		local hold = utilityHolds[player]
		if hold then
			if aimDir and aimDir.Magnitude > 0.05 then
				hold.AimDir = aimDir.Unit
			end
			if targetHint then
				hold.TargetHint = targetHint
			end
			hold.Released = true
		end
		return
	end

	local character = characterOverride or (if typeof(player) == "Instance" and player:IsA("Player") then player.Character else nil)
	if not character then
		return
	end
	if
		character:GetAttribute("GrabLocked")
		or character:GetAttribute("RasenganActive")
		or character:GetAttribute("ChidoriActive")
		or character:GetAttribute("FuumaTransformed")
	then
		return
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or not ctx.StateManager.CanAct(character) then
		return
	end

	local utility = utilityOverride
	if not utility then
		local cfg = ctx.GetCharacterConfig(character)
		utility = ctx.CharacterRegistry.ResolveUtility(cfg, character:GetAttribute("Awakened") == true)
	end
	if not utility then
		return
	end

	if utility.Id == "UtilityKunai" or utility.Id == "UtilityShuriken" then
		launchNinjaUtility(ctx, player, character, utility, aimDir, targetHint, vfxRemote, skipConsume)
	elseif utility.Id == "KiBlast" then
		handleKiBlastUtility(ctx, player, character, utility, aimDir, targetHint, vfxRemote)
	end
end

return UtilitySkills
