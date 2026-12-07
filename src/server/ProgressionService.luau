--!strict

-- Sistema central de Maestria por Personagem, Retenção Diária, Kill Siphon, Killstreaks e Carga de Despertar:
--   • Persiste Maestria independente (Level, XP, TotalXP, DamageDealt, Eliminations) para cada personagem em CharacterRegistry.
--   • Alimenta leaderstats (Kills, Streak, Maestria) e atributos replicados do personagem ativo em tempo real.
--   • Carrega a barra de Despertar ("Awakening" 0..100) ao causar/receber dano, acertar Parries e eliminar oponentes.
--   • Recompensa ações técnicas (Parry, GuardBreak, Finisher/Clash, Despertar, Dano e Abates) com XP de Maestria do lutador equipado.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local CharacterRegistry = require(Shared:WaitForChild("Characters"))
local Localization = require(Shared:WaitForChild("Localization"))
local MasteryConfig = require(Shared:WaitForChild("MasteryConfig"))
local ServerModeConfig = require(Shared:WaitForChild("ServerModeConfig"))

export type CharacterMasteryData = MasteryConfig.CharacterMasteryData

export type QuestDef = {
	Id: string,
	Title: string,
	Goal: number,
	XPReward: number,
}

export type PlayerSettings = {
	SprintToggleMode: boolean,
	ShiftLock: boolean,
	DamageNumbers: boolean,
	PerformanceMode: boolean,
}

export type PlayerProfile = {
	ActiveCharacterId: string,
	Language: Localization.Language,
	Masteries: { [string]: CharacterMasteryData },
	TotalKills: number,
	TotalDeaths: number,
	SessionKillsDelta: number,
	SessionDeathsDelta: number,
	SessionStreak: number,
	BestStreak: number,
	DailyDayId: number,
	DailyStreak: number,
	QuestProgress: { [number]: number },
	QuestClaimed: { [number]: boolean },
	Settings: PlayerSettings,
	LoadedFromCloud: boolean,
	Dirty: boolean,
}

type HitTag = {
	Attacker: Model,
	AttackerCharId: string,
	MoveName: string,
	At: number,
}

type AssistRecord = {
	Player: Player,
	CharacterId: string,
	LastDamagedAt: number,
}

type SkillActivationRecord = {
	Owner: Model,
	CharId: string,
	SkillId: string,
	HitTargets: { [Model]: boolean },
	CreatedAt: number,
}

local ProgressionService = {}

local DATASTORE_NAME = "MultiversalWar_MasteryV1"
local LEGACY_DATASTORE_NAME = "AnimeBattlegrounds_MasteryV1"
local QUEST_POOL: { QuestDef } = {
	{ Id = "Damage", Title = "Deal 350 damage in combat", Goal = 350, XPReward = 6 },
	{ Id = "Eliminations", Title = "Defeat 4 opponents or dummies", Goal = 4, XPReward = 8 },
	{ Id = "ParryOrBreak", Title = "Land 3 Parries or Guard Breaks", Goal = 3, XPReward = 7 },
	{ Id = "Destruction", Title = "Destroy 12 arena structures", Goal = 12, XPReward = 6 },
	{ Id = "Awakening", Title = "Activate Awakening [G] 1 time", Goal = 1, XPReward = 8 },
	{ Id = "Finishers", Title = "Land 5 5th M1s or Clashes", Goal = 5, XPReward = 6 },
}

local profiles: { [Player]: PlayerProfile } = {}
local loadingWaiters: { [Player]: { thread } } = {}
local saveInFlight: { [Player]: boolean } = {}
local saveQueuedAfterFlight: { [Player]: boolean } = {}
local lastSaveAt: { [Player]: number } = {}
local delayedSavePending: { [Player]: boolean } = {}
local warnedStudioApiDisabled = false
local isServerClosing = false
local lastHitMap: { [Model]: HitTag } = {}
local assistContributors: { [Model]: { [Player]: AssistRecord } } = {}
local skillActivations: { [number]: SkillActivationRecord } = {}
local nextSkillActivationId = 0
local awakeningTokens: { [Model]: number } = {}
local lastSyncClock: { [Player]: number } = {}
local queuedSyncPending: { [Player]: boolean } = {}
local cachedStore: GlobalDataStore? = nil
local cachedLegacyStore: GlobalDataStore? = nil
local storeResolved = false
local legacyStoreResolved = false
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

local function getLegacyStore(): GlobalDataStore?
	if legacyStoreResolved then
		return cachedLegacyStore
	end
	legacyStoreResolved = true
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(LEGACY_DATASTORE_NAME)
	end)
	if ok and result then
		cachedLegacyStore = result
	end
	return cachedLegacyStore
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

local function resolveValidCharacterId(rawId: string?): string
	if rawId and CharacterRegistry.ById[rawId] then
		return rawId
	end
	return "Natsu"
end

local function ensureMasteryEntry(profile: PlayerProfile, charId: string): CharacterMasteryData
	local validId = resolveValidCharacterId(charId)
	local existing = profile.Masteries[validId]
	if not existing then
		existing = MasteryConfig.CreateEmptyEntry()
		profile.Masteries[validId] = existing
	end
	return existing
end

local function ensureAllProfileMasteries(profile: PlayerProfile)
	for _, charId in CharacterRegistry.Order do
		ensureMasteryEntry(profile, charId)
	end
end

local function resolvePlayerAndCharId(actor: Instance?, charIdOverride: string?): (Player?, string?)
	if not actor then
		return nil, nil
	end
	if actor:IsA("Player") then
		local profile = profiles[actor]
		local fallbackId = if profile then profile.ActiveCharacterId else nil
		local selected = (actor:GetAttribute("SelectedCharacter") :: string?) or fallbackId or "Natsu"
		return actor, resolveValidCharacterId(charIdOverride or selected)
	elseif actor:IsA("Model") then
		local realChar = resolveRealCharacter(actor)
		if not realChar then
			return nil, nil
		end
		local player = Players:GetPlayerFromCharacter(realChar)
		if not player then
			return nil, nil
		end
		local attrCharId = realChar:GetAttribute("CharacterId") :: string?
		local selected = (player:GetAttribute("SelectedCharacter") :: string?) or "Natsu"
		return player, resolveValidCharacterId(charIdOverride or attrCharId or selected)
	end
	return nil, nil
end

local function stampCharacterAttributes(player: Player, profile: PlayerProfile)
	local char = player.Character
	if not char or not char.Parent then
		return
	end
	local charAttr = char:GetAttribute("CharacterId") :: string?
	if charAttr == "Dummy" then
		return
	end
	local activeId = resolveValidCharacterId(charAttr or profile.ActiveCharacterId)
	profile.ActiveCharacterId = activeId
	local entry = ensureMasteryEntry(profile, activeId)
	local tier = MasteryConfig.GetTier(entry.Level)
	char:SetAttribute("MasteryLevel", entry.Level)
	char:SetAttribute("MasteryTitle", tier.Title)
	local isPublic = not ServerModeConfig.IsTrainingMode(Workspace)
	local hasBounty = isPublic and profile.SessionStreak >= 5
	char:SetAttribute("BountyActive", if hasBounty then true else nil)
	player:SetAttribute("BountyActive", if hasBounty then true else nil)
	char:SetAttribute("KillStreak", profile.SessionStreak)
	local variantEnabled = player:GetAttribute("MasteryVariantEnabled") == true and entry.Level >= 10
	char:SetAttribute("MasteryVariantEnabled", variantEnabled)
	player:SetAttribute("MasteryVariantEnabled", variantEnabled)
end

local function buildMasterySyncTable(profile: PlayerProfile): { [string]: any }
	ensureAllProfileMasteries(profile)
	local out: { [string]: any } = {}
	for _, charId in CharacterRegistry.Order do
		local entry = ensureMasteryEntry(profile, charId)
		local tier = MasteryConfig.GetTier(entry.Level)
		out[charId] = {
			Level = entry.Level,
			XP = math.floor(entry.XP),
			XPRequired = MasteryConfig.GetRequiredXP(entry.Level),
			TotalXP = math.floor(entry.TotalXP),
			DamageDealt = math.floor(entry.DamageDealt),
			Eliminations = entry.Eliminations,
			Title = tier.Title,
		}
	end
	return out
end

local function syncLeaderstatsAndAttributes(player: Player, profile: PlayerProfile, includeRemoteSync: boolean?)
	local activeCharId = resolveValidCharacterId(profile.ActiveCharacterId)
	profile.ActiveCharacterId = activeCharId
	local entry = ensureMasteryEntry(profile, activeCharId)
	local reqXP = MasteryConfig.GetRequiredXP(entry.Level)
	local tier = MasteryConfig.GetTier(entry.Level)

	player:SetAttribute("Language", profile.Language)
	player:SetAttribute("MasteryCharacterId", activeCharId)
	player:SetAttribute("MasteryLevel", entry.Level)
	player:SetAttribute("MasteryXP", math.floor(entry.XP))
	player:SetAttribute("MasteryXPRequired", reqXP)
	player:SetAttribute("MasteryTitle", Localization.GetMasteryTierTitle(entry.Level, profile.Language))
	player:SetAttribute("DailyStreak", profile.DailyStreak)
	player:SetAttribute("TotalKills", profile.TotalKills)

	stampCharacterAttributes(player, profile)

	local ls = player:FindFirstChild("leaderstats")
	if ls then
		local killsVal = ls:FindFirstChild("Kills") :: IntValue?
		local streakVal = ls:FindFirstChild("Streak") :: IntValue?
		local masteryVal = ls:FindFirstChild("Mastery") :: IntValue?
		if killsVal then
			killsVal.Value = profile.TotalKills
		end
		if streakVal then
			streakVal.Value = profile.SessionStreak
		end
		if masteryVal then
			masteryVal.Value = entry.Level
		end
	end

	if includeRemoteSync == false then
		return
	end

	local vfxRemote = getVfxRemote()
	if vfxRemote then
		lastSyncClock[player] = os.clock()
		queuedSyncPending[player] = false

		local todayQuests = getTodayQuests(profile.DailyDayId)
		local questPayload = {}
		for i = 1, 3 do
			local q = todayQuests[i]
			table.insert(questPayload, {
				Id = q.Id,
				Title = Localization.GetQuestTitle(q.Id, q.Title, profile.Language),
				Progress = math.min(q.Goal, math.floor(profile.QuestProgress[i] or 0)),
				Goal = q.Goal,
				XPReward = q.XPReward,
				Completed = profile.QuestClaimed[i] == true,
			})
		end
		vfxRemote:FireClient(player, "SyncProgression", {
			Language = profile.Language,
			ActiveCharacterId = activeCharId,
			MasteryLevel = entry.Level,
			MasteryXP = math.floor(entry.XP),
			MasteryXPRequired = reqXP,
			MasteryTitle = Localization.GetMasteryTierTitle(entry.Level, profile.Language),
			Masteries = buildMasterySyncTable(profile),
			DailyStreak = profile.DailyStreak,
			TotalKills = profile.TotalKills,
			TotalDeaths = profile.TotalDeaths,
			BestStreak = profile.BestStreak,
			Streak = profile.SessionStreak,
			Settings = profile.Settings,
			Quests = questPayload,
		})
	end
end

local function scheduleThrottledSync(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local now = os.clock()
	local lastAt = lastSyncClock[player] or 0
	if (now - lastAt) >= 0.20 then
		syncLeaderstatsAndAttributes(player, profile, true)
		return
	end
	syncLeaderstatsAndAttributes(player, profile, false)
	if not queuedSyncPending[player] then
		queuedSyncPending[player] = true
		task.delay(0.22, function()
			if not player.Parent or not queuedSyncPending[player] then
				return
			end
			local latestProfile = profiles[player]
			if latestProfile then
				syncLeaderstatsAndAttributes(player, latestProfile, true)
			else
				queuedSyncPending[player] = false
			end
		end)
	end
end

local MIN_SAVE_INTERVAL = 6.5
local MAX_DATASTORE_RETRIES = 4

local function isStudioApiError(err: any): boolean
	local msg = string.lower(tostring(err or ""))
	return string.find(msg, "studio access", 1, true) ~= nil
		or string.find(msg, "api services", 1, true) ~= nil
		or string.find(msg, "403", 1, true) ~= nil
		or string.find(msg, "502", 1, true) ~= nil
end

local function warnStudioApiOnce(err: any)
	if not warnedStudioApiDisabled then
		warnedStudioApiDisabled = true
		warn("[ProgressionService] Studio API Services disabled — progress stays in session memory until 'Enable Studio Access to API Services' is turned on in Game Settings. (" .. tostring(err) .. ")")
	end
end

local function createDefaultSettings(): PlayerSettings
	return {
		SprintToggleMode = true,
		ShiftLock = false,
		DamageNumbers = true,
		PerformanceMode = false,
	}
end

local function sanitizeSettings(raw: any): PlayerSettings
	local defaults = createDefaultSettings()
	if typeof(raw) ~= "table" then
		return defaults
	end
	return {
		SprintToggleMode = if typeof(raw.SprintToggleMode) == "boolean" then raw.SprintToggleMode else defaults.SprintToggleMode,
		ShiftLock = if typeof(raw.ShiftLock) == "boolean" then raw.ShiftLock else defaults.ShiftLock,
		DamageNumbers = if typeof(raw.DamageNumbers) == "boolean" then raw.DamageNumbers else defaults.DamageNumbers,
		PerformanceMode = if typeof(raw.PerformanceMode) == "boolean" then raw.PerformanceMode else defaults.PerformanceMode,
	}
end

local function buildSaveSnapshot(profile: PlayerProfile): { [string]: any }
	local savedMasteries: { [string]: CharacterMasteryData } = {}
	for charId, entry in profile.Masteries do
		savedMasteries[charId] = {
			Level = math.max(MasteryConfig.StartingLevel, math.floor(entry.Level)),
			XP = math.max(0, math.floor(entry.XP * 10) / 10),
			TotalXP = math.max(0, math.floor(entry.TotalXP)),
			DamageDealt = math.max(0, math.floor(entry.DamageDealt)),
			Eliminations = math.max(0, math.floor(entry.Eliminations)),
		}
	end

	return {
		SchemaVersion = 2,
		UpdatedAt = os.time(),
		ActiveCharacterId = profile.ActiveCharacterId,
		Language = "en",
		Masteries = savedMasteries,
		TotalKills = math.max(0, math.floor(profile.TotalKills)),
		TotalDeaths = math.max(0, math.floor(profile.TotalDeaths)),
		BestStreak = math.max(0, math.floor(profile.BestStreak)),
		DailyDayId = profile.DailyDayId,
		DailyStreak = math.max(1, math.floor(profile.DailyStreak)),
		QuestProgress = {
			[1] = math.floor(profile.QuestProgress[1] or 0),
			[2] = math.floor(profile.QuestProgress[2] or 0),
			[3] = math.floor(profile.QuestProgress[3] or 0),
		},
		QuestClaimed = {
			[1] = profile.QuestClaimed[1] == true,
			[2] = profile.QuestClaimed[2] == true,
			[3] = profile.QuestClaimed[3] == true,
		},
		Settings = table.clone(profile.Settings),
	}
end

-- Mescla monotonicamente com a nuvem via UpdateAsync para NUNCA perder ou sobrescrever progresso
-- mesmo em reconexões rápidas entre servidores ou falhas transitórias de leitura inicial.
local function mergeSnapshotIntoCloud(
	snapshot: { [string]: any },
	oldCloud: any,
	loadedFromCloud: boolean,
	sessionKillsDelta: number,
	sessionDeathsDelta: number
): { [string]: any }
	if typeof(oldCloud) ~= "table" then
		return snapshot
	end

	local merged = table.clone(snapshot)
	local mergedMasteries: { [string]: any } = {}
	local oldMasteries = if typeof(oldCloud.Masteries) == "table" then oldCloud.Masteries else {}
	local newMasteries = snapshot.Masteries :: { [string]: CharacterMasteryData }

	for _, charId in CharacterRegistry.Order do
		local n = newMasteries[charId] or MasteryConfig.CreateEmptyEntry()
		local o = oldMasteries[charId]
		if typeof(o) == "table" then
			local oLvl = if typeof(o.Level) == "number" then math.floor(o.Level) else MasteryConfig.StartingLevel
			local oXP = if typeof(o.XP) == "number" then o.XP else 0
			local oTotXP = if typeof(o.TotalXP) == "number" then math.floor(o.TotalXP) else 0
			local oDmg = if typeof(o.DamageDealt) == "number" then math.floor(o.DamageDealt) else 0
			local oElim = if typeof(o.Eliminations) == "number" then math.floor(o.Eliminations) else 0

			if loadedFromCloud then
				local pickNew = (n.Level > oLvl) or (n.Level == oLvl and n.XP >= oXP)
				mergedMasteries[charId] = {
					Level = math.max(n.Level, oLvl),
					XP = if pickNew then n.XP else oXP,
					TotalXP = math.max(n.TotalXP, oTotXP),
					DamageDealt = math.max(n.DamageDealt, oDmg),
					Eliminations = math.max(n.Eliminations, oElim),
				}
			else
				-- Se a leitura inicial falhou por instabilidade da DataStore, soma o ganho desta sessão ao dado real da nuvem!
				local combinedXP = oXP + n.TotalXP
				local combinedLvl = oLvl
				while combinedXP >= MasteryConfig.GetRequiredXP(combinedLvl) do
					combinedXP -= MasteryConfig.GetRequiredXP(combinedLvl)
					combinedLvl += 1
				end
				mergedMasteries[charId] = {
					Level = combinedLvl,
					XP = math.floor(combinedXP * 10) / 10,
					TotalXP = oTotXP + n.TotalXP,
					DamageDealt = oDmg + n.DamageDealt,
					Eliminations = oElim + n.Eliminations,
				}
			end
		else
			mergedMasteries[charId] = n
		end
	end
	merged.Masteries = mergedMasteries

	local oldKills = if typeof(oldCloud.TotalKills) == "number" then math.floor(oldCloud.TotalKills) else 0
	local oldDeaths = if typeof(oldCloud.TotalDeaths) == "number" then math.floor(oldCloud.TotalDeaths) else 0
	local oldBest = if typeof(oldCloud.BestStreak) == "number" then math.floor(oldCloud.BestStreak) else 0
	local oldDailyStreak = if typeof(oldCloud.DailyStreak) == "number" then math.floor(oldCloud.DailyStreak) else 1

	if loadedFromCloud then
		merged.TotalKills = math.max(snapshot.TotalKills, oldKills)
		merged.TotalDeaths = math.max(snapshot.TotalDeaths, oldDeaths)
	else
		merged.TotalKills = oldKills + math.max(0, sessionKillsDelta)
		merged.TotalDeaths = oldDeaths + math.max(0, sessionDeathsDelta)
	end
	merged.BestStreak = math.max(snapshot.BestStreak, oldBest)
	if snapshot.DailyDayId == oldCloud.DailyDayId then
		merged.DailyStreak = math.max(snapshot.DailyStreak, oldDailyStreak)
	end

	return merged
end

-- Executa salvamento atômico real (UpdateAsync + retries exponenciais).
-- Quando `blocking == true` (PlayerRemoving / BindToClose), aguarda a conclusão antes de retornar.
local function saveProfileNow(player: Player, blocking: boolean): boolean
	local profile = profiles[player]
	if not profile or not profile.Dirty or player.UserId <= 0 then
		return true
	end

	local store = getStore()
	if not store then
		return false
	end

	if saveInFlight[player] then
		saveQueuedAfterFlight[player] = true
		if blocking then
			local waitStart = os.clock()
			while saveInFlight[player] and (os.clock() - waitStart) < 8.0 do
				task.wait(0.1)
			end
		else
			return true
		end
	end

	if not profile.Dirty then
		return true
	end

	saveInFlight[player] = true
	profile.Dirty = false

	local snapshot = buildSaveSnapshot(profile)
	local loadedFromCloud = profile.LoadedFromCloud
	local killsDelta = profile.SessionKillsDelta
	local deathsDelta = profile.SessionDeathsDelta
	local key = "Player_" .. tostring(player.UserId)

	local function performWrite(): boolean
		local success = false
		for attempt = 1, MAX_DATASTORE_RETRIES do
			local ok, err = pcall(function()
				store:UpdateAsync(key, function(oldData: any)
					return mergeSnapshotIntoCloud(snapshot, oldData, loadedFromCloud, killsDelta, deathsDelta)
				end)
			end)
			if ok then
				success = true
				lastSaveAt[player] = os.clock()
				-- Após sincronizar com a nuvem com sucesso, o perfil em memória passa a estar ancorado
				if profiles[player] == profile then
					profile.LoadedFromCloud = true
					profile.SessionKillsDelta = 0
					profile.SessionDeathsDelta = 0
				end
				break
			end
			if isStudioApiError(err) then
				warnStudioApiOnce(err)
				break
			end
			if attempt < MAX_DATASTORE_RETRIES then
				task.wait(0.75 * (2 ^ (attempt - 1)))
			else
				warn("[ProgressionService] Failed to auto-save profile for " .. player.Name .. ": " .. tostring(err))
			end
		end

		if not success and profiles[player] == profile then
			-- Restaura flag Dirty para tentar salvar novamente no próximo ciclo
			profile.Dirty = true
		end

		saveInFlight[player] = nil
		if saveQueuedAfterFlight[player] and profiles[player] == profile and not isServerClosing then
			saveQueuedAfterFlight[player] = nil
			if profile.Dirty then
				task.delay(MIN_SAVE_INTERVAL, function()
					if profiles[player] == profile and profile.Dirty then
						saveProfileNow(player, false)
					end
				end)
			end
		else
			saveQueuedAfterFlight[player] = nil
		end
		return success
	end

	if blocking then
		return performWrite()
	end

	task.spawn(performWrite)
	return true
end

-- Agenda salvamento em segundo plano respeitando o intervalo mínimo de 6.5s por chave da DataStore.
local function saveProfile(player: Player)
	local profile = profiles[player]
	if not profile or not profile.Dirty or player.UserId <= 0 then
		return
	end
	local now = os.clock()
	local elapsed = now - (lastSaveAt[player] or 0)
	if elapsed >= MIN_SAVE_INTERVAL and not saveInFlight[player] then
		saveProfileNow(player, false)
	elseif not delayedSavePending[player] then
		delayedSavePending[player] = true
		local waitSec = math.max(0.5, MIN_SAVE_INTERVAL - elapsed)
		task.delay(waitSec, function()
			delayedSavePending[player] = nil
			if profiles[player] and profiles[player].Dirty and not isServerClosing then
				saveProfileNow(player, false)
			end
		end)
	end
end

local function grantMasteryXP(
	player: Player,
	charId: string,
	amount: number,
	reasonText: string?,
	throttleSync: boolean?
)
	local profile = profiles[player]
	if not profile or amount <= 0 then
		return
	end

	local validCharId = resolveValidCharacterId(charId)
	local entry = ensureMasteryEntry(profile, validCharId)
	local prevTier = MasteryConfig.GetTier(entry.Level)

	entry.XP += amount
	entry.TotalXP += amount

	local leveledUp = false
	while entry.XP >= MasteryConfig.GetRequiredXP(entry.Level) do
		entry.XP -= MasteryConfig.GetRequiredXP(entry.Level)
		entry.Level += 1
		leveledUp = true
	end

	profile.Dirty = true

	if leveledUp or not throttleSync then
		syncLeaderstatsAndAttributes(player, profile, true)
	else
		scheduleThrottledSync(player)
	end

	local vfxRemote = getVfxRemote()
	if vfxRemote then
		local lang = profile.Language
		local cfg = CharacterRegistry.Get(validCharId)
		local newTier = MasteryConfig.GetTier(entry.Level)
		local newTierTitle = Localization.GetMasteryTierTitle(entry.Level, lang)
		if leveledUp then
			local sub = if newTier.Title ~= prevTier.Title
				then Localization.Format("Toast_MasteryNewRank", lang, newTierTitle)
				else Localization.Format("Toast_MasteryNextXP", lang, newTierTitle, MasteryConfig.GetRequiredXP(entry.Level))
			vfxRemote:FireClient(player, "ProgressionToast", {
				Kind = "MasteryUp",
				Title = Localization.Format("Toast_MasteryUpTitle", lang, entry.Level, string.upper(cfg.DisplayName)),
				Subtitle = sub,
				CharacterId = validCharId,
			})
			if player.Character and player.Character.Parent then
				vfxRemote:FireAllClients("MasteryLevelUp", {
					Character = player.Character,
					CharacterId = validCharId,
					Level = entry.Level,
					TierTitle = newTierTitle,
				})
			end
			saveProfile(player)
		elseif reasonText then
			vfxRemote:FireClient(player, "ProgressionToast", {
				Kind = "QuestDone",
				Title = reasonText,
				Subtitle = Localization.Format("Toast_MasteryXPGain", lang, math.round(amount), cfg.DisplayName),
				CharacterId = validCharId,
			})
		end
	end
end

function ProgressionService.SetLanguage(player: Player, _rawLang: any)
	player:SetAttribute("Language", "en")
	local profile = profiles[player]
	if profile then
		profile.Language = "en"
		syncLeaderstatsAndAttributes(player, profile, true)
	end
end

function ProgressionService.SetActiveCharacter(player: Player, characterId: string)
	local profile = profiles[player]
	if not profile then
		return
	end
	local validId = resolveValidCharacterId(characterId)
	if profile.ActiveCharacterId ~= validId then
		profile.ActiveCharacterId = validId
		profile.Dirty = true
		saveProfile(player)
	end
	player:SetAttribute("SelectedCharacter", validId)
	ensureMasteryEntry(profile, validId)
	syncLeaderstatsAndAttributes(player, profile, true)
end

function ProgressionService.UpdateSettings(player: Player, rawSettings: any)
	local profile = profiles[player]
	if not profile or typeof(rawSettings) ~= "table" then
		return
	end
	local nextSettings = sanitizeSettings(rawSettings)
	local cur = profile.Settings
	if
		cur.SprintToggleMode ~= nextSettings.SprintToggleMode
		or cur.ShiftLock ~= nextSettings.ShiftLock
		or cur.DamageNumbers ~= nextSettings.DamageNumbers
		or cur.PerformanceMode ~= nextSettings.PerformanceMode
	then
		profile.Settings = nextSettings
		profile.Dirty = true
		saveProfile(player)
	end
end

function ProgressionService.GetCharacterMastery(player: Player, characterId: string?): CharacterMasteryData?
	local profile = profiles[player]
	if not profile then
		return nil
	end
	local targetId = resolveValidCharacterId(characterId or profile.ActiveCharacterId)
	return ensureMasteryEntry(profile, targetId)
end

local function isNonCombatTargetModel(model: Model?): boolean
	if not model or not model.Parent then
		return true
	end
	if model:GetAttribute("IsShadowClone") == true or model:FindFirstChild("CloneOwner") ~= nil then
		return true
	end
	return false
end

local function pruneExpiredSkillActivations(now: number)
	for actId, rec in skillActivations do
		if (now - rec.CreatedAt) > 45 then
			skillActivations[actId] = nil
		end
	end
end

function ProgressionService.BeginSkillActivation(character: Model?, skillId: string): number
	nextSkillActivationId += 1
	local actId = nextSkillActivationId
	if actId % 50 == 0 then
		pruneExpiredSkillActivations(os.clock())
	end
	if character and character.Parent then
		local realChar = resolveRealCharacter(character) or character
		local charId = resolveValidCharacterId(realChar:GetAttribute("CharacterId") :: string?)
		skillActivations[actId] = {
			Owner = realChar,
			CharId = charId,
			SkillId = skillId,
			HitTargets = {},
			CreatedAt = os.clock(),
		}
		realChar:SetAttribute("ActiveSkillActivationId", actId)
	end
	return actId
end

function ProgressionService.GetActiveSkillActivationId(character: Model?): number?
	if not character then
		return nil
	end
	local realChar = resolveRealCharacter(character) or character
	local attr = realChar:GetAttribute("ActiveSkillActivationId")
	return if typeof(attr) == "number" then attr else nil
end

function ProgressionService.RegisterSkillHit(
	attacker: Model?,
	target: Model?,
	skillId: string?,
	explicitActivationId: number?
)
	local realAttacker = resolveRealCharacter(attacker)
	if not realAttacker or not target or realAttacker == target or isNonCombatTargetModel(target) then
		return
	end

	ProgressionService.TagHit(realAttacker, target, skillId)

	local actId = explicitActivationId
	if not actId and attacker and attacker:GetAttribute("IsShadowClone") == true then
		local cloneAct = attacker:GetAttribute("SkillActivationId")
		if typeof(cloneAct) == "number" then
			actId = cloneAct
		end
	end
	if not actId then
		actId = ProgressionService.GetActiveSkillActivationId(realAttacker)
	end
	if not actId then
		return
	end

	local actRecord = skillActivations[actId]
	if not actRecord or actRecord.HitTargets[target] then
		return
	end
	actRecord.HitTargets[target] = true

	local player, charId = resolvePlayerAndCharId(realAttacker, actRecord.CharId)
	if not player or not charId then
		return
	end
	grantMasteryXP(player, charId, MasteryConfig.Rewards.SkillHitXP, nil, true)
end

function ProgressionService.RecordQuestAction(actor: Instance?, questId: string, amount: number?)
	local player, charId = resolvePlayerAndCharId(actor, nil)
	if not player or not charId then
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
					local qTitle = Localization.GetQuestTitle(q.Id, q.Title, profile.Language)
					grantMasteryXP(player, charId, q.XPReward, Localization.Format("Toast_QuestDone", profile.Language, qTitle), false)
					saveProfile(player)
					return
				end
			end
		end
	end

	if changed then
		if questId == "Damage" then
			scheduleThrottledSync(player)
		else
			syncLeaderstatsAndAttributes(player, profile, true)
		end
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
	if nextCharge >= (Constants.Awakening.MaxCharge - 0.001) then
		nextCharge = Constants.Awakening.MaxCharge
	end
	realChar:SetAttribute("Awakening", nextCharge)

	if prev < Constants.Awakening.MaxCharge and nextCharge >= Constants.Awakening.MaxCharge then
		local player = Players:GetPlayerFromCharacter(realChar)
		local vfxRemote = getVfxRemote()
		if player and vfxRemote then
			local lang = Localization.GetPlayerLanguage(player)
			local charId = (realChar:GetAttribute("CharacterId") :: string?) or "Natsu"
			local cfg = CharacterRegistry.Get(charId)
			vfxRemote:FireClient(player, "ProgressionToast", {
				Kind = "AwakeningReady",
				Title = Localization.T("Awaken_ReadyToastTitle", lang),
				Subtitle = Localization.GetAwakeningName(charId, cfg.AwakeningName, lang),
			})
		end
	end
end

function ProgressionService.TagHit(attacker: Model?, target: Model?, moveName: string?)
	local realAttacker = resolveRealCharacter(attacker)
	if not realAttacker or not target or realAttacker == target or isNonCombatTargetModel(target) then
		return
	end
	local resolvedMove = moveName
	if not resolvedMove or resolvedMove == "" then
		local activeSkill = realAttacker:GetAttribute("ActiveSkillId")
		resolvedMove = if typeof(activeSkill) == "string" and activeSkill ~= "" then activeSkill else "Combat"
	end
	local charId = resolveValidCharacterId(realAttacker:GetAttribute("CharacterId") :: string?)
	lastHitMap[target] = {
		Attacker = realAttacker,
		AttackerCharId = charId,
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
	if isNonCombatTargetModel(character) then
		return
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end

	local ownerPlayer = Players:GetPlayerFromCharacter(character)
	if ownerPlayer and profiles[ownerPlayer] then
		local attrId = character:GetAttribute("CharacterId") :: string?
		if attrId and attrId ~= "Dummy" then
			ProgressionService.SetActiveCharacter(ownerPlayer, attrId)
		end
	end

	local prevHealth = hum.Health
	local eliminatedHandled = false

	hum.HealthChanged:Connect(function(newHealth: number)
		local deltaLoss = prevHealth - newHealth
		prevHealth = math.max(0, newHealth)

		-- Caso o personagem recupere 100% do HP, reseta todas as assistências acumuladas contra ele
		if deltaLoss <= 0 and newHealth >= (hum.MaxHealth - 0.01) then
			assistContributors[character] = nil
			lastHitMap[character] = nil
			return
		end

		if deltaLoss > 0.05 then
			local selfDrainAt = character:GetAttribute("SelfDrainAt")
			local isSelfDrain = typeof(selfDrainAt) == "number" and (os.clock() - selfDrainAt) <= 0.08
			if not isSelfDrain then
				local tag = lastHitMap[character]
				local validTag = if tag and (os.clock() - tag.At) <= 8.0 and tag.Attacker.Parent then tag else nil

				if validTag then
					ProgressionService.AddAwakening(character, deltaLoss * Constants.Awakening.GainPerDamageTaken)
					ProgressionService.AddAwakening(validTag.Attacker, deltaLoss * Constants.Awakening.GainPerDamageDealt)

					local attackerPlayer = Players:GetPlayerFromCharacter(validTag.Attacker)
					if attackerPlayer and profiles[attackerPlayer] then
						local attProf = profiles[attackerPlayer]
						local attEntry = ensureMasteryEntry(attProf, validTag.AttackerCharId)
						attEntry.DamageDealt += deltaLoss
						attProf.Dirty = true
						if attackerPlayer ~= ownerPlayer then
							local bucket = assistContributors[character]
							if not bucket then
								bucket = {}
								assistContributors[character] = bucket
							end
							bucket[attackerPlayer] = {
								Player = attackerPlayer,
								CharacterId = validTag.AttackerCharId,
								LastDamagedAt = os.clock(),
							}
						end
					end
					ProgressionService.RecordQuestAction(validTag.Attacker, "Damage", deltaLoss)
				end
			end
		end

		if newHealth <= 0 and not eliminatedHandled then
			eliminatedHandled = true

			local isPublicMode = not ServerModeConfig.IsTrainingMode(Workspace)
			local vicPlayer = Players:GetPlayerFromCharacter(character)
			local victimPrevStreak = 0
			local victimHadBounty = isPublicMode and character:GetAttribute("BountyActive") == true
			character:SetAttribute("BountyActive", nil)
			if vicPlayer and profiles[vicPlayer] then
				local vProf = profiles[vicPlayer]
				victimPrevStreak = vProf.SessionStreak
				if isPublicMode and victimPrevStreak >= 5 then
					victimHadBounty = true
				end
				vProf.SessionStreak = 0
				vProf.TotalDeaths += 1
				vProf.SessionDeathsDelta += 1
				vProf.Dirty = true
				character:SetAttribute("KillStreak", 0)
				vicPlayer:SetAttribute("BountyActive", nil)
				syncLeaderstatsAndAttributes(vicPlayer, vProf, true)
			end

			local tag = lastHitMap[character]
			local validTag = if tag and (os.clock() - tag.At) <= 10.0 and tag.Attacker.Parent then tag else nil
			local killerPlayer: Player? = nil

			if validTag then
				local killerChar = validTag.Attacker
				local killerCharId = validTag.AttackerCharId
				local killerHum = killerChar:FindFirstChildOfClass("Humanoid")
				local healed = 0
				if killerHum and killerHum.Health > 0 then
					local before = killerHum.Health
					killerHum.Health = math.min(killerHum.MaxHealth, killerHum.Health + Constants.Combat.SiphonHealOnKill)
					healed = math.round(killerHum.Health - before)
				end

				ProgressionService.AddAwakening(killerChar, Constants.Awakening.GainOnKill)
				ProgressionService.RecordQuestAction(killerChar, "Eliminations", 1)

				killerPlayer = Players:GetPlayerFromCharacter(killerChar)
				local newStreak = 0
				local baseXP = MasteryConfig.Rewards.EliminationXP
				local xpEarned = if victimHadBounty and vicPlayer then baseXP * 2 else baseXP

				if killerPlayer and profiles[killerPlayer] then
					local kProf = profiles[killerPlayer]
					if vicPlayer then
						kProf.TotalKills += 1
						kProf.SessionKillsDelta += 1
						kProf.SessionStreak += 1
						if kProf.SessionStreak > kProf.BestStreak then
							kProf.BestStreak = kProf.SessionStreak
						end
						newStreak = kProf.SessionStreak
						killerChar:SetAttribute("KillStreak", newStreak)
						if isPublicMode and newStreak >= 5 then
							killerChar:SetAttribute("BountyActive", true)
							killerPlayer:SetAttribute("BountyActive", true)
						end
					else
						newStreak = kProf.SessionStreak
					end
					local mEntry = ensureMasteryEntry(kProf, killerCharId)
					mEntry.Eliminations += 1
					grantMasteryXP(killerPlayer, killerCharId, xpEarned, nil, false)
				end

				if victimHadBounty and vicPlayer and killerChar ~= character then
					ProgressionService.AddAwakening(killerChar, 25)
				end

				local killerCfg = CharacterRegistry.Get(killerCharId)
				local vfxRemote = getVfxRemote()
				local vicRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local vicPos = if vicRoot then vicRoot.Position else Vector3.zero
				if vfxRemote then
					local killFinisherPayload = {
						Attacker = killerChar,
						Target = character,
						CharacterId = killerCharId,
						AccentColor = killerCfg.AccentColor,
						Position = vicPos,
					}
					if killerPlayer and killerPlayer.Parent then
						vfxRemote:FireClient(killerPlayer, "KillFinisher", killFinisherPayload)
					end
					if vicPlayer and vicPlayer.Parent and vicPlayer ~= killerPlayer then
						vfxRemote:FireClient(vicPlayer, "KillFinisher", killFinisherPayload)
					end
					if victimHadBounty and killerPlayer and killerPlayer.Parent and profiles[killerPlayer] and vicPlayer and killerPlayer ~= vicPlayer then
						local kLang = profiles[killerPlayer].Language
						vfxRemote:FireClient(killerPlayer, "ProgressionToast", {
							Kind = "BountyClaimed",
							Title = Localization.T("Toast_BountyClaimedTitle", kLang),
							Subtitle = Localization.Format("Toast_BountyClaimedSub", kLang, getCharacterDisplayName(character), victimPrevStreak, xpEarned),
							CharacterId = killerCharId,
						})
					end
					vfxRemote:FireAllClients("Elimination", {
						KillerChar = killerChar,
						KillerCharacterId = killerCharId,
						KillerCharName = killerCfg.DisplayName,
						KillerName = getCharacterDisplayName(killerChar),
						VictimName = getCharacterDisplayName(character),
						MoveName = validTag.MoveName,
						VictimPos = vicPos,
						SiphonHeal = healed,
						XPGained = xpEarned,
						Streak = newStreak,
						ShutdownStreak = victimPrevStreak,
						BountyClaimed = victimHadBounty,
						IsDummy = (vicPlayer == nil),
					})
				end
			end

			-- Assistências silenciosas (+3 XP para quem reduziu parte do HP desde o último HP cheio, exceto o autor do golpe final)
			local contribs = assistContributors[character]
			assistContributors[character] = nil
			lastHitMap[character] = nil
			if contribs then
				for assistPlayer, assistRec in contribs do
					if assistPlayer ~= killerPlayer
						and assistPlayer ~= vicPlayer
						and assistPlayer.Parent
						and profiles[assistPlayer]
					then
						grantMasteryXP(assistPlayer, assistRec.CharacterId, MasteryConfig.Rewards.AssistXP, nil, true)
					end
				end
			end
		end
	end)

	character.Destroying:Connect(function()
		lastHitMap[character] = nil
		assistContributors[character] = nil
		awakeningTokens[character] = nil
	end)
end

local function sanitizeLoadedMasteries(raw: any): { [string]: CharacterMasteryData }
	local masteries: { [string]: CharacterMasteryData } = {}
	if typeof(raw) == "table" then
		for charId, data in raw do
			if typeof(charId) == "string" and CharacterRegistry.ById[charId] and typeof(data) == "table" then
				local lvl = if typeof(data.Level) == "number" and data.Level >= MasteryConfig.StartingLevel
					then math.floor(data.Level)
					else MasteryConfig.StartingLevel
				local xp = if typeof(data.XP) == "number" and data.XP >= 0 then data.XP else 0
				local totalXP = if typeof(data.TotalXP) == "number" and data.TotalXP >= 0 then data.TotalXP else xp
				local dmg = if typeof(data.DamageDealt) == "number" and data.DamageDealt >= 0 then data.DamageDealt else 0
				local elims = if typeof(data.Eliminations) == "number" and data.Eliminations >= 0 then math.floor(data.Eliminations) else 0
				masteries[charId] = {
					Level = lvl,
					XP = xp,
					TotalXP = totalXP,
					DamageDealt = dmg,
					Eliminations = elims,
				}
			end
		end
	end
	for _, charId in CharacterRegistry.Order do
		if not masteries[charId] then
			masteries[charId] = MasteryConfig.CreateEmptyEntry()
		end
	end
	return masteries
end

local function setupPlayer(player: Player): PlayerProfile?
	if profiles[player] then
		return profiles[player]
	end

	-- Se outra corrotina já iniciou o carregamento deste jogador, aguarda o término sem duplicar GetAsync
	if loadingWaiters[player] then
		table.insert(loadingWaiters[player], coroutine.running())
		coroutine.yield()
		return profiles[player]
	end
	loadingWaiters[player] = {}

	if not player:FindFirstChild("leaderstats") then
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

		local masteryVal = Instance.new("IntValue")
		masteryVal.Name = "Mastery"
		masteryVal.Value = MasteryConfig.StartingLevel
		masteryVal.Parent = ls
	end

	local todayId = getCurrentDayId()
	local loaded: any = nil
	local loadedFromCloud = false
	local migratedLegacy = false
	local store = getStore()
	if store and player.UserId > 0 then
		local key = "Player_" .. tostring(player.UserId)
		for attempt = 1, MAX_DATASTORE_RETRIES do
			local ok, res = pcall(function()
				return store:GetAsync(key)
			end)
			if ok then
				loadedFromCloud = true
				if typeof(res) == "table" then
					loaded = res
				end
				break
			end
			if isStudioApiError(res) then
				warnStudioApiOnce(res)
				break
			end
			if attempt < MAX_DATASTORE_RETRIES then
				task.wait(0.6 * (2 ^ (attempt - 1)))
			else
				warn("[ProgressionService] Failed to load profile for " .. player.Name .. " after retries: " .. tostring(res))
			end
		end
		if loadedFromCloud and loaded == nil then
			local legacyStore = getLegacyStore()
			if legacyStore then
				local okLeg, resLeg = pcall(function()
					return legacyStore:GetAsync(key)
				end)
				if okLeg and typeof(resLeg) == "table" then
					loaded = resLeg
					migratedLegacy = true
				end
			end
		end
	else
		loadedFromCloud = (player.UserId <= 0)
	end

	if not player.Parent then
		local waiters = loadingWaiters[player]
		loadingWaiters[player] = nil
		if waiters then
			for _, th in waiters do
				task.spawn(th)
			end
		end
		return nil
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

	-- Prioriza o personagem salvo na nuvem antes de usar o fallback padrão ("Natsu")
	local savedChar = if loaded and typeof(loaded.ActiveCharacterId) == "string" then loaded.ActiveCharacterId else nil
	local charAttr = if player.Character then player.Character:GetAttribute("CharacterId") :: string? else nil
	local selectedChar = savedChar
		or charAttr
		or (player:GetAttribute("SelectedCharacter") :: string?)
		or "Natsu"
	local resolvedActiveChar = resolveValidCharacterId(selectedChar)
	player:SetAttribute("SelectedCharacter", resolvedActiveChar)

	local profile: PlayerProfile = {
		ActiveCharacterId = resolvedActiveChar,
		Language = "en",
		Masteries = sanitizeLoadedMasteries(if loaded then loaded.Masteries else nil),
		TotalKills = if loaded and typeof(loaded.TotalKills) == "number" then math.floor(loaded.TotalKills) else 0,
		TotalDeaths = if loaded and typeof(loaded.TotalDeaths) == "number" then math.floor(loaded.TotalDeaths) else 0,
		SessionKillsDelta = 0,
		SessionDeathsDelta = 0,
		SessionStreak = 0,
		BestStreak = if loaded and typeof(loaded.BestStreak) == "number" then math.floor(loaded.BestStreak) else 0,
		DailyDayId = todayId,
		DailyStreak = dailyStreak,
		QuestProgress = qProg,
		QuestClaimed = qClaimed,
		Settings = sanitizeSettings(if loaded then loaded.Settings else nil),
		LoadedFromCloud = loadedFromCloud,
		Dirty = gotDailyBonus or migratedLegacy,
	}
	profiles[player] = profile
	syncLeaderstatsAndAttributes(player, profile, true)

	local waiters = loadingWaiters[player]
	loadingWaiters[player] = nil
	if waiters then
		for _, th in waiters do
			task.spawn(th)
		end
	end

	if gotDailyBonus then
		task.delay(2.0, function()
			if player.Parent and profiles[player] then
				local p = profiles[player]
				local bonusCharId = resolveValidCharacterId((player:GetAttribute("SelectedCharacter") :: string?) or p.ActiveCharacterId)
				grantMasteryXP(
					player,
					bonusCharId,
					4 + math.min(6, dailyStreak),
					Localization.Format("Toast_DailyBonus", p.Language, dailyStreak),
					false
				)
				saveProfile(player)
			end
		end)
	end

	return profile
end

function ProgressionService.LoadPlayerProfile(player: Player): PlayerProfile?
	return setupPlayer(player)
end

function ProgressionService.Init()
	if initialized then
		return
	end
	initialized = true

	Players.PlayerAdded:Connect(function(player: Player)
		setupPlayer(player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(setupPlayer, player)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		-- Bloqueia nesta corrotina até concluir o salvamento final do jogador antes de limpar a memória
		saveProfileNow(player, true)
		profiles[player] = nil
		lastSaveAt[player] = nil
		delayedSavePending[player] = nil
		lastSyncClock[player] = nil
		queuedSyncPending[player] = nil
	end)

	-- Auto-save periódico silencioso em segundo plano a cada 60s (escalonado para não estourar limite de requisições)
	task.spawn(function()
		while not isServerClosing do
			task.wait(60)
			if isServerClosing then
				break
			end
			for player, profile in profiles do
				if player.Parent and profile.Dirty then
					saveProfile(player)
					task.wait(0.25)
				end
			end
		end
	end)

	-- Flush paralelo garantido ao fechar/atualizar o servidor (aguarda todos os saves concluírem antes de encerrar)
	game:BindToClose(function()
		isServerClosing = true
		local pendingCount = 0
		for player, profile in profiles do
			if profile.Dirty and player.UserId > 0 then
				pendingCount += 1
				task.spawn(function()
					saveProfileNow(player, true)
					pendingCount -= 1
				end)
			end
		end
		local closeStart = os.clock()
		while pendingCount > 0 and (os.clock() - closeStart) < 25.0 do
			task.wait(0.1)
		end
	end)
end

function ProgressionService.RequestSync(player: Player)
	local profile = profiles[player]
	if profile then
		syncLeaderstatsAndAttributes(player, profile, true)
	end
end

function ProgressionService.FlushPlayerSave(player: Player): boolean
	return saveProfileNow(player, true)
end

return ProgressionService
