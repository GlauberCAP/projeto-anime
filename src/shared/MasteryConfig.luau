--!strict

-- Configuração centralizada do sistema de Maestria por personagem.
-- Define a curva de XP, patentes/títulos de maestria, taxas de ganho em combate
-- e estrutura base para recompensas/desbloqueios futuros por nível de maestria.

export type MasteryTierInfo = {
	MinLevel: number,
	Title: string,
	Color: Color3,
}

export type CharacterMasteryData = {
	Level: number,
	XP: number,
	TotalXP: number,
	DamageDealt: number,
	Eliminations: number,
}

local MasteryConfig = {}

MasteryConfig.StartingLevel = 1

MasteryConfig.Tiers = {
	{ MinLevel = 30, Title = "Lenda", Color = Color3.fromRGB(255, 84, 112) },
	{ MinLevel = 20, Title = "Grão-Mestre", Color = Color3.fromRGB(255, 146, 52) },
	{ MinLevel = 12, Title = "Mestre", Color = Color3.fromRGB(255, 214, 72) },
	{ MinLevel = 8, Title = "Veterano", Color = Color3.fromRGB(182, 112, 255) },
	{ MinLevel = 5, Title = "Adepto", Color = Color3.fromRGB(72, 224, 142) },
	{ MinLevel = 3, Title = "Praticante", Color = Color3.fromRGB(82, 192, 255) },
	{ MinLevel = 1, Title = "Iniciante", Color = Color3.fromRGB(188, 196, 214) },
} :: { MasteryTierInfo }

MasteryConfig.Rewards = {
	XPPerDamageRatio = 0.22,
	PlayerKillXP = 40,
	DummyKillXP = 20,
	ShutdownBonusPerStreak = 12,
	ParryXP = 14,
	GuardBreakXP = 12,
	FinisherOrClashXP = 5,
	AwakeningXP = 18,
}

function MasteryConfig.GetRequiredXP(level: number): number
	local lvl = math.max(MasteryConfig.StartingLevel, math.floor(level))
	local step = lvl - MasteryConfig.StartingLevel
	return 100 + step * 55 + step * step * 5
end

function MasteryConfig.GetTier(level: number): MasteryTierInfo
	local lvl = math.max(MasteryConfig.StartingLevel, math.floor(level))
	for _, entry in MasteryConfig.Tiers do
		if lvl >= entry.MinLevel then
			return entry
		end
	end
	return MasteryConfig.Tiers[#MasteryConfig.Tiers]
end

function MasteryConfig.CreateEmptyEntry(): CharacterMasteryData
	return {
		Level = MasteryConfig.StartingLevel,
		XP = 0,
		TotalXP = 0,
		DamageDealt = 0,
		Eliminations = 0,
	}
end

return MasteryConfig
