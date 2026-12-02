--!strict

-- Sistema central de Progressão, Retenção Diária, Kill Siphon, Killstreaks e Carga de Despertar:
--   • Persiste Level, XP, TotalKills, BestStreak, DailyStreak e Missões Diárias via DataStoreService (com fallback seguro no Studio).
--   • Alimenta leaderstats (Kills, Streak, Level) e títulos desbloqueáveis por nível.
--   • Carrega a barra de Despertar ("Awakening" 0..100) ao causar/receber dano, acertar Parries e eliminar oponentes.
--   • Recompensa eliminações com Siphon (+35 HP instantâneos), bônus de Streak e Kill Feed em tempo real.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local CharacterRegistry = require(Shared:WaitForChild("Characters"))

export type QuestDef = {
	Id: string,
	Title: string,
	Goal: number,
	XPReward: number,
}

export type PlayerProfile = {
	Level: number,
	XP: number,
	TotalKills: number,
	SessionStreak: number,
	BestStreak: number,
	DailyDayId: number,
	DailyStreak: number,
	QuestProgress: { [number]: number },
	QuestClaimed: { [number]: boolean },
	Dirty: boolean,
}

type HitTag = {
	Attacker: Model,
	MoveName: string,
	At: number,
}

local ProgressionService = {}

local DATASTORE_NAME = "AnimeBattlegrounds_PlayerV1"
local QUEST_POOL: { QuestDef } = {
	{ Id = "Damage", Title = "Causar 350 de dano em combate", Goal = 350, XPReward = 85 },
	{ Id = "Eliminations", Title = "Derrotar 4 oponentes ou dummies", Goal = 4, XPReward = 95 },
	{ Id = "ParryOrBreak", Title = "Acertar 3 Parries ou Quebras de Defesa", Goal = 3, XPReward = 90 },
	{ Id = "Destruction", Title = "Destruir 12 estruturas do cenário", Goal = 12, XPReward = 80 },
	{ Id = "Awakening", Title = "Ativar o Despertar [G] 1 vez", Goal = 1, XPReward = 110 },
	{ Id = "Finishers", Title = "Acertar 5 5º M1 ou Clashes", Goal = 5, XPReward = 80 },
}

local RANK_TIERS = {
	{ MinLevel = 18, Title = "Lenda Shenanigans" },
	{ MinLevel = 12, Title = "Yonkou" },
	{ MinLevel = 8, Title = "Classe S" },
	{ MinLevel = 5, Title = "Caçador Pro" },
	{ MinLevel = 3, Title = "Lutador" },
	{ MinLevel = 1, Title = "Novato" },
}

local profiles: { [Player]: PlayerProfile } = {}
local lastHitMap: { [Model]: HitTag } = {}
local awakeningTokens: { [Model]: number } = {}
local cachedStore: GlobalDataStore? = nil
local storeResolved = false
local cachedVfxRemote: RemoteEvent? = nil
local initialized = false

local function getVfxRemote(): RemoteEvent?
	if cachedVfxRemote and cachedVfxRemote.Parent then
		return cachedVfxRemote
	end
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if remotes then
		local found = remotes:FindFirstChild(Constants.Remotes.CombatVFX)
		if found and found:IsA("RemoteEvent") then
			cachedVfxRemote = found
			return found
		end
	end
	return nil
end

local function getStore(): GlobalDataStore?
	if storeResolved then
		return cachedStore
	end
	storeResolved = true
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok and result then
		cachedStore = result
	end
	return cachedStore
end

local function getCurrentDayId(): number
	return math.floor(os.time() / 86400)
end

local function getTodayQuests(dayId: number): { QuestDef }
	local count = #QUEST_POOL
	local idx1 = (dayId % count) + 1
	local idx2 = ((dayId * 3 + 1) % count) + 1
	if idx2 == idx1 then
		idx2 = (idx1 % count) + 1
	end
	local idx3 = ((dayId * 5 + 2) % count) + 1
	while idx3 == idx1 or idx3 == idx2 do
		idx3 = (idx3 % count) + 1
	end
	return { QUEST_POOL[idx1], QUEST_POOL[idx2], QUEST_POOL[idx3] }
end

local function getRequiredXP(level: number): number
	return 100 + math.max(0, level - 1) * 45
end

local function getRankTitle(level: number): string
	for _, entry in RANK_TIERS do
		if level >= entry.MinLevel then
			return entry.Title
		end
	end
	return "Novato"
end

local function resolveRealCharacter(model: Model?): Model?
	if not model then
		return nil
	end
	local cloneOwner = model:FindFirstChild("CloneOwner")
	if cloneOwner and cloneOwner:IsA("ObjectValue") and cloneOwner.Value and cloneOwner.Value:IsA("Model") then
		return cloneOwner.Value
	end
	return model
end

local function getCharacterDisplayName(model: Model): string
	local player = Players:GetPlayerFromCharacter(model)
	if player then
		return player.DisplayName
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum and hum.DisplayName ~= "" then
		return hum.DisplayName
	end
	return model.Name
end

local function syncLeaderstatsAndAttributes(player: Player, profile: PlayerProfile)
	local reqXP = getRequiredXP(profile.Level)
	local title = getRankTitle(profile.Level)

	player:SetAttribute("Level", profile.Level)
	player:SetAttribute("XP", math.floor(profile.XP))
	player:SetAttribute("XPRequired", reqXP)
	player:SetAttribute("RankTitle", title)
	player:SetAttribute("DailyStreak", profile.DailyStreak)
	player:SetAttribute("TotalKills", profile.TotalKills)

	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local killsVal = ls:FindFirstChild("Kills") :: IntValue?
		local streakVal = ls:FindFirstChild("Streak") :: IntValue?
		local levelVal = ls:FindFirstChild("Level") :: IntValue?
		if killsVal then
			killsVal.Value = profile.TotalKills
		end
		if streakVal then
			streakVal.Value = profile.SessionStreak
		end
		if levelVal then
			levelVal.Value = profile.Level
		end
	end

	local vfxRemote = getVfxRemote()
	if vfxRemote then
		local todayQuests = getTodayQuests(profile.DailyDayId)
		local questPayload = {}
		for i = 1, 3 do
			local q = todayQuests[i]
			table.insert(questPayload, {
				Title = q.Title,
				Progress = math.min(q.Goal, math.floor(profile.QuestProgress[i] or 0)),
				Goal = q.Goal,
				XPReward = q.XPReward,
				Completed = profile.QuestClaimed[i] == true,
			})
		end
		vfxRemote:FireClient(player, "SyncProgression", {
			Level = profile.Level,
			XP = math.floor(profile.XP),
			XPRequired = reqXP,
			RankTitle = title,
			DailyStreak = profile.DailyStreak,
			TotalKills = profile.TotalKills,
			Streak = profile.SessionStreak,
			Quests = questPayload,
		})
	end
end

local function saveProfile(player: Player)
	local profile = profiles[player]
	if not profile or not profile.Dirty or player.UserId <= 0 then
		return
	end
	local store = getStore()
	if not store then
		return
	end
	profile.Dirty = false
	local dataToSave = {
		Level = profile.Level,
		XP = math.floor(profile.XP),
		TotalKills = profile.TotalKills,
		BestStreak = profile.BestStreak,
		DailyDayId = profile.DailyDayId,
		DailyStreak = profile.DailyStreak,
		QuestProgress = profile.QuestProgress,
		QuestClaimed = profile.QuestClaimed,
	}
	task.spawn(function()
		pcall(function()
			store:SetAsync("Player_" .. tostring(player.UserId), dataToSave)
		end)
	end)
end

local function grantXP(player: Player, amount: number, reasonText: string?)
	local profile = profiles[player]
	if not profile or amount <= 0 then
		return
	end

	profile.XP += amount
	local leveledUp = false
	while profile.XP >= getRequiredXP(profile.Level) do
		profile.XP -= getRequiredXP(profile.Level)
		profile.Level += 1
		leveledUp = true
	end
	profile.Dirty = true
	syncLeaderstatsAndAttributes(player, profile)

	local vfxRemote = getVfxRemote()
	if vfxRemote then
		if leveledUp then
			vfxRemote:FireClient(player, "ProgressionToast", {
				Kind = "LevelUp",
				Title = ("NÍVEL %d ALCANÇADO!"):format(profile.Level),
				Subtitle = ("Novo Título: %s"):format(getRankTitle(profile.Level)),
			})
			saveProfile(player)
		elseif reasonText then
			vfxRemote:FireClient(player, "ProgressionToast", {
				Kind = "QuestDone",
				Title = reasonText,
				Subtitle = ("+%d XP"):format(math.round(amount)),
			})
		end
	end
end

function ProgressionService.RecordQuestAction(actor: Instance?, questId: string, amount: number?)
	if not actor then
		return
	end
	local player: Player? = nil
	if actor:IsA("Player") then
		player = actor
	elseif actor:IsA("Model") then
		local realChar = resolveRealCharacter(actor)
		if realChar then
			player = Players:GetPlayerFromCharacter(realChar)
		end
	end
	if not player then
		return
	end

	local profile = profiles[player]
	if not profile then
		return
	end

	local todayId = getCurrentDayId()
	if profile.DailyDayId ~= todayId then
		profile.DailyDayId = todayId
		profile.QuestProgress = { [1] = 0, [2] = 0, [3] = 0 }
		profile.QuestClaimed = { [1] = false, [2] = false, [3] = false }
	end

	local delta = amount or 1
	local quests = getTodayQuests(profile.DailyDayId)
	local changed = false

	for idx = 1, 3 do
		local q = quests[idx]
		if q.Id == questId and not profile.QuestClaimed[idx] then
			local prev = profile.QuestProgress[idx] or 0
			local nextVal = math.min(q.Goal, prev + delta)
			if nextVal ~= prev then
				profile.QuestProgress[idx] = nextVal
				profile.Dirty = true
				changed = true
				if nextVal >= q.Goal then
					profile.QuestClaimed[idx] = true
					grantXP(player, q.XPReward, "MISSÃO CONCLUÍDA: " .. q.Title)
					saveProfile(player)
					return
				end
			end
		end
	end

	if changed then
		syncLeaderstatsAndAttributes(player, profile)
	end
end

function ProgressionService.AddAwakening(character: Model?, delta: number)
	local realChar = resolveRealCharacter(character)
	if not realChar or not realChar.Parent or delta <= 0 then
		return
	end
	if realChar:GetAttribute("CharacterId") == "Dummy" or realChar:GetAttribute("Awakened") == true then
		return
	end

	local prev = (realChar:GetAttribute("Awakening") :: number?) or 0
	if prev >= Constants.Awakening.MaxCharge then
		return
	end
	local nextCharge = math.clamp(prev + delta, 0, Constants.Awakening.MaxCharge)
	realChar:SetAttribute("Awakening", nextCharge)

	if prev < Constants.Awakening.MaxCharge and nextCharge >= Constants.Awakening.MaxCharge then
		local player = Players:GetPlayerFromCharacter(realChar)
		local vfxRemote = getVfxRemote()
		if player and vfxRemote then
			local charId = (realChar:GetAttribute("CharacterId") :: string?) or "Natsu"
			local cfg = CharacterRegistry.Get(charId)
			vfxRemote:FireClient(player, "ProgressionToast", {
				Kind = "AwakeningReady",
				Title = "DESPERTAR PRONTO! [G]",
				Subtitle = cfg.AwakeningName,
			})
		end
	end
end

function ProgressionService.TagHit(attacker: Model?, target: Model?, moveName: string?)
	local realAttacker = resolveRealCharacter(attacker)
	if not realAttacker or not target or realAttacker == target then
		return
	end
	local resolvedMove = moveName
	if not resolvedMove or resolvedMove == "" then
		local activeSkill = realAttacker:GetAttribute("ActiveSkillId")
		resolvedMove = if typeof(activeSkill) == "string" and activeSkill ~= "" then activeSkill else "Combate"
	end
	lastHitMap[target] = {
		Attacker = realAttacker,
		MoveName = resolvedMove,
		At = os.clock(),
	}
end

function ProgressionService.CanAwaken(character: Model, allowInstantFromNoCD: boolean): boolean
	if character:GetAttribute("Awakened") == true or character:GetAttribute("GrabLocked") == true then
		return false
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false
	end
	local charge = (character:GetAttribute("Awakening") :: number?) or 0
	return allowInstantFromNoCD or charge >= Constants.Awakening.MaxCharge
end

function ProgressionService.StartAwakeningState(character: Model, onEnded: (() -> ())?)
	local nextToken = (awakeningTokens[character] or 0) + 1
	awakeningTokens[character] = nextToken

	local duration = Constants.Awakening.Duration
	character:SetAttribute("Awakening", Constants.Awakening.MaxCharge)
	character:SetAttribute("Awakened", true)

	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		hum.Health = math.min(hum.MaxHealth, hum.Health + Constants.Awakening.HealAmount)
	end

	ProgressionService.RecordQuestAction(character, "Awakening", 1)

	task.spawn(function()
		local started = os.clock()
		while character.Parent and awakeningTokens[character] == nextToken do
			local elapsed = os.clock() - started
			if elapsed >= duration then
				break
			end
			local curHum = character:FindFirstChildOfClass("Humanoid")
			if not curHum or curHum.Health <= 0 then
				break
			end
			local remRatio = math.clamp(1 - (elapsed / duration), 0, 1)
			character:SetAttribute("Awakening", remRatio * Constants.Awakening.MaxCharge)
			task.wait(0.10)
		end

		if awakeningTokens[character] == nextToken and character.Parent then
			character:SetAttribute("Awakened", false)
			character:SetAttribute("Awakening", 0)
			if onEnded then
				onEnded()
			end
		end
	end)
end

function ProgressionService.HookCharacter(character: Model)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end

	local prevHealth = hum.Health
	local eliminatedHandled = false

	hum.HealthChanged:Connect(function(newHealth: number)
		local deltaLoss = prevHealth - newHealth
		prevHealth = math.max(0, newHealth)

		if deltaLoss > 0.05 then
			local tag = lastHitMap[character]
			local validTag = if tag and (os.clock() - tag.At) <= 5.0 and tag.Attacker.Parent then tag else nil

			-- Carrega Despertar ao receber dano de combate real (ignora auto-dreno do Kaioken)
			if validTag then
				ProgressionService.AddAwakening(character, deltaLoss * Constants.Awakening.GainPerDamageTaken)
				ProgressionService.AddAwakening(validTag.Attacker, deltaLoss * Constants.Awakening.GainPerDamageDealt)
				ProgressionService.RecordQuestAction(validTag.Attacker, "Damage", deltaLoss)
			end
		end

		if newHealth <= 0 and not eliminatedHandled then
			eliminatedHandled = true

			local vicPlayer = Players:GetPlayerFromCharacter(character)
			local victimPrevStreak = 0
			if vicPlayer and profiles[vicPlayer] then
				victimPrevStreak = profiles[vicPlayer].SessionStreak
				profiles[vicPlayer].SessionStreak = 0
				character:SetAttribute("KillStreak", 0)
				syncLeaderstatsAndAttributes(vicPlayer, profiles[vicPlayer])
			end

			local tag = lastHitMap[character]
			local validTag = if tag and (os.clock() - tag.At) <= 8.0 and tag.Attacker.Parent then tag else nil
			if validTag then
				local killerChar = validTag.Attacker
				local killerHum = killerChar:FindFirstChildOfClass("Humanoid")
				local healed = 0
				if killerHum and killerHum.Health > 0 then
					local before = killerHum.Health
					killerHum.Health = math.min(killerHum.MaxHealth, killerHum.Health + Constants.Combat.SiphonHealOnKill)
					healed = math.round(killerHum.Health - before)
				end

				ProgressionService.AddAwakening(killerChar, Constants.Awakening.GainOnKill)
				ProgressionService.RecordQuestAction(killerChar, "Eliminations", 1)

				local killerPlayer = Players:GetPlayerFromCharacter(killerChar)
				local newStreak = 0
				local xpEarned = if vicPlayer then 35 else 18
				if victimPrevStreak >= 3 then
					xpEarned += victimPrevStreak * 12
				end

				if killerPlayer and profiles[killerPlayer] then
					local kProf = profiles[killerPlayer]
					if vicPlayer then
						kProf.TotalKills += 1
						kProf.SessionStreak += 1
						if kProf.SessionStreak > kProf.BestStreak then
							kProf.BestStreak = kProf.SessionStreak
						end
						newStreak = kProf.SessionStreak
						killerChar:SetAttribute("KillStreak", newStreak)
					else
						newStreak = kProf.SessionStreak
					end
					grantXP(killerPlayer, xpEarned, nil)
				end

				local vfxRemote = getVfxRemote()
				local vicRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if vfxRemote then
					vfxRemote:FireAllClients("Elimination", {
						KillerChar = killerChar,
						KillerName = getCharacterDisplayName(killerChar),
						VictimName = getCharacterDisplayName(character),
						MoveName = validTag.MoveName,
						VictimPos = if vicRoot then vicRoot.Position else Vector3.zero,
						SiphonHeal = healed,
						XPGained = xpEarned,
						Streak = newStreak,
						ShutdownStreak = victimPrevStreak,
						IsDummy = (vicPlayer == nil),
					})
				end
			end
		end
	end)

	character.Destroying:Connect(function()
		lastHitMap[character] = nil
		awakeningTokens[character] = nil
	end)
end

local function setupPlayer(player: Player)
	if profiles[player] then
		return
	end

	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	ls.Parent = player

	local killsVal = Instance.new("IntValue")
	killsVal.Name = "Kills"
	killsVal.Value = 0
	killsVal.Parent = ls

	local streakVal = Instance.new("IntValue")
	streakVal.Name = "Streak"
	streakVal.Value = 0
	streakVal.Parent = ls

	local levelVal = Instance.new("IntValue")
	levelVal.Name = "Level"
	levelVal.Value = 1
	levelVal.Parent = ls

	local todayId = getCurrentDayId()
	local loaded: any = nil
	local store = getStore()
	if store and player.UserId > 0 then
		local ok, res = pcall(function()
			return store:GetAsync("Player_" .. tostring(player.UserId))
		end)
		if ok and typeof(res) == "table" then
			loaded = res
		end
	end

	local savedDay = if loaded and typeof(loaded.DailyDayId) == "number" then loaded.DailyDayId else 0
	local dailyStreak = if loaded and typeof(loaded.DailyStreak) == "number" then loaded.DailyStreak else 1
	local qProg = { [1] = 0, [2] = 0, [3] = 0 }
	local qClaimed = { [1] = false, [2] = false, [3] = false }
	local gotDailyBonus = false

	if savedDay == todayId and loaded then
		if typeof(loaded.QuestProgress) == "table" then
			for i = 1, 3 do
				qProg[i] = tonumber(loaded.QuestProgress[i]) or 0
			end
		end
		if typeof(loaded.QuestClaimed) == "table" then
			for i = 1, 3 do
				qClaimed[i] = loaded.QuestClaimed[i] == true
			end
		end
	elseif savedDay == todayId - 1 then
		dailyStreak += 1
		gotDailyBonus = true
	else
		dailyStreak = 1
		if savedDay > 0 then
			gotDailyBonus = true
		end
	end

	local profile: PlayerProfile = {
		Level = if loaded and typeof(loaded.Level) == "number" and loaded.Level >= 1 then math.floor(loaded.Level) else 1,
		XP = if loaded and typeof(loaded.XP) == "number" and loaded.XP >= 0 then loaded.XP else 0,
		TotalKills = if loaded and typeof(loaded.TotalKills) == "number" then math.floor(loaded.TotalKills) else 0,
		SessionStreak = 0,
		BestStreak = if loaded and typeof(loaded.BestStreak) == "number" then math.floor(loaded.BestStreak) else 0,
		DailyDayId = todayId,
		DailyStreak = dailyStreak,
		QuestProgress = qProg,
		QuestClaimed = qClaimed,
		Dirty = gotDailyBonus,
	}
	profiles[player] = profile
	syncLeaderstatsAndAttributes(player, profile)

	if gotDailyBonus then
		task.delay(2.0, function()
			if player.Parent and profiles[player] then
				grantXP(player, 25 + math.min(50, dailyStreak * 5), ("BÔNUS DIÁRIO (%d DIAS SEGUIDOS!)"):format(dailyStreak))
			end
		end)
	end
end

function ProgressionService.Init()
	if initialized then
		return
	end
	initialized = true

	Players.PlayerAdded:Connect(setupPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(setupPlayer, player)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		saveProfile(player)
		profiles[player] = nil
	end)

	game:BindToClose(function()
		for player in profiles do
			saveProfile(player)
		end
	end)
end

function ProgressionService.RequestSync(player: Player)
	local profile = profiles[player]
	if profile then
		syncLeaderstatsAndAttributes(player, profile)
	end
end

return ProgressionService
