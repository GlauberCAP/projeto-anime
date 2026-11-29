--!strict

local Natsu = require(script:WaitForChild("Natsu"))
local Yuji = require(script:WaitForChild("Yuji"))
local Asta = require(script:WaitForChild("Asta"))
local Goku = require(script:WaitForChild("Goku"))
local Naruto = require(script:WaitForChild("Naruto"))
local Ichigo = require(script:WaitForChild("Ichigo"))
local Luffy = require(script:WaitForChild("Luffy"))
local Jotaro = require(script:WaitForChild("Jotaro"))
local Gon = require(script:WaitForChild("Gon"))

local CharacterRegistry = {}

CharacterRegistry.Order = { "Natsu", "Yuji", "Asta", "Goku", "Naruto", "Ichigo", "Luffy", "Jotaro", "Gon" }

CharacterRegistry.ById = {
	Natsu = Natsu,
	Yuji = Yuji,
	Asta = Asta,
	Goku = Goku,
	Naruto = Naruto,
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
