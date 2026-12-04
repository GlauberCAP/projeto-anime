--!strict

local Classifications = require(script:WaitForChild("Classifications"))
local Natsu = require(script:WaitForChild("Natsu"))
local Yuji = require(script:WaitForChild("Yuji"))
local Asta = require(script:WaitForChild("Asta"))
local Goku = require(script:WaitForChild("Goku"))
local Naruto = require(script:WaitForChild("Naruto"))
local Sasuke = require(script:WaitForChild("Sasuke"))
local Ichigo = require(script:WaitForChild("Ichigo"))
local Luffy = require(script:WaitForChild("Luffy"))
local Jotaro = require(script:WaitForChild("Jotaro"))
local Gon = require(script:WaitForChild("Gon"))

export type AnimeId = Classifications.AnimeId
export type FightingStyleId = Classifications.FightingStyleId
export type ClassificationEntry = Classifications.ClassificationEntry
export type CharacterClassifications = Classifications.CharacterClassifications
export type CharacterConfig = Natsu.CharacterConfig
export type SkinConfig = Natsu.SkinConfig
export type SkillInfo = Natsu.SkillInfo
export type UtilityConfig = Natsu.UtilityConfig

local CharacterRegistry = {}

CharacterRegistry.Classifications = Classifications
CharacterRegistry.Order = { "Natsu", "Yuji", "Asta", "Goku", "Naruto", "Sasuke", "Ichigo", "Luffy", "Jotaro", "Gon" }

CharacterRegistry.ById = {
	Natsu = Natsu,
	Yuji = Yuji,
	Asta = Asta,
	Goku = Goku,
	Naruto = Naruto,
	Sasuke = Sasuke,
	Ichigo = Ichigo,
	Luffy = Luffy,
	Jotaro = Jotaro,
	Gon = Gon,
} :: { [string]: Natsu.CharacterConfig }

function CharacterRegistry.Get(characterId: string?): Natsu.CharacterConfig
	if characterId and CharacterRegistry.ById[characterId] then
		return CharacterRegistry.ById[characterId]
	end
	return Natsu
end

function CharacterRegistry.ResolveSkills(cfg: Natsu.CharacterConfig, isAwakened: boolean?): { Natsu.SkillInfo }
	if isAwakened and cfg.AwakenedSkills then
		return cfg.AwakenedSkills
	end
	return cfg.BaseSkills
end

function CharacterRegistry.ResolveSkill(cfg: Natsu.CharacterConfig, slotIndex: number, isAwakened: boolean?): Natsu.SkillInfo?
	return CharacterRegistry.ResolveSkills(cfg, isAwakened)[slotIndex]
end

function CharacterRegistry.ResolveUtility(cfg: Natsu.CharacterConfig, _isAwakened: boolean?): Natsu.UtilityConfig?
	return cfg.Utility
end

function CharacterRegistry.GetAnimeInfo(characterId: string?): ClassificationEntry
	local cfg = CharacterRegistry.Get(characterId)
	return Classifications.GetAnime(cfg.Classifications.Anime)
end

function CharacterRegistry.GetFightingStyleInfo(characterId: string?): ClassificationEntry
	local cfg = CharacterRegistry.Get(characterId)
	return Classifications.GetFightingStyle(cfg.Classifications.FightingStyle)
end

function CharacterRegistry.IsFromAnime(characterId: string?, animeId: AnimeId): boolean
	local cfg = CharacterRegistry.Get(characterId)
	return cfg.Classifications.Anime == animeId
end

function CharacterRegistry.HasFightingStyle(characterId: string?, styleId: FightingStyleId): boolean
	local cfg = CharacterRegistry.Get(characterId)
	return cfg.Classifications.FightingStyle == styleId
end

function CharacterRegistry.Filter(animeId: AnimeId?, styleId: FightingStyleId?): { string }
	local result: { string } = {}
	for _, charId in CharacterRegistry.Order do
		local cfg = CharacterRegistry.ById[charId]
		if cfg then
			local matchAnime = (animeId == nil) or (cfg.Classifications.Anime == animeId)
			local matchStyle = (styleId == nil) or (cfg.Classifications.FightingStyle == styleId)
			if matchAnime and matchStyle then
				table.insert(result, charId)
			end
		end
	end
	return result
end

function CharacterRegistry.GetByAnime(animeId: AnimeId): { string }
	return CharacterRegistry.Filter(animeId, nil)
end

function CharacterRegistry.GetByFightingStyle(styleId: FightingStyleId): { string }
	return CharacterRegistry.Filter(nil, styleId)
end

function CharacterRegistry.GetAvailableAnimes(): { ClassificationEntry }
	local present: { [string]: boolean } = {}
	for _, charId in CharacterRegistry.Order do
		local cfg = CharacterRegistry.ById[charId]
		if cfg then
			present[cfg.Classifications.Anime] = true
		end
	end
	local list: { ClassificationEntry } = {}
	for _, animeId in Classifications.AnimeOrder do
		if present[animeId] then
			table.insert(list, Classifications.GetAnime(animeId))
		end
	end
	return list
end

function CharacterRegistry.GetAvailableFightingStyles(): { ClassificationEntry }
	local present: { [string]: boolean } = {}
	for _, charId in CharacterRegistry.Order do
		local cfg = CharacterRegistry.ById[charId]
		if cfg then
			present[cfg.Classifications.FightingStyle] = true
		end
	end
	local list: { ClassificationEntry } = {}
	for _, styleId in Classifications.FightingStyleOrder do
		if present[styleId] then
			table.insert(list, Classifications.GetFightingStyle(styleId))
		end
	end
	return list
end

function CharacterRegistry.GetSkinList(characterId: string): { Natsu.SkinConfig }
	local cfg = CharacterRegistry.Get(characterId)
	local list: { Natsu.SkinConfig } = {}
	for _, skin in cfg.Skins do
		table.insert(list, skin)
	end
	table.sort(list, function(a, b)
		if a.Id == "Default" then
			return true
		end
		if b.Id == "Default" then
			return false
		end
		return a.DisplayName < b.DisplayName
	end)
	return list
end

return CharacterRegistry
