--!strict

-- Sistema centralizado de classificações de personagens ("Animes" e "Estilo de luta").
-- Para adicionar novos animes ou estilos de luta em atualizações futuras
-- (ex.: Kicks = "Pés", Spear = "Lança", Scythe = "Foice", Staff = "Bastão", DualBlades = "Lâminas Duplas"),
-- adicione o novo ID nos tipos/tabelas abaixo e atribua no arquivo do personagem.

export type AnimeId =
	"FairyTail"
	| "JujutsuKaisen"
	| "BlackClover"
	| "DragonBall"
	| "Naruto"
	| "Bleach"
	| "OnePiece"
	| "JoJo"
	| "HunterXHunter"

export type FightingStyleId =
	"Fists"
	| "Sword"

export type ClassificationEntry = {
	Id: string,
	DisplayName: string,
	ShortLabel: string,
	Color: Color3,
	Description: string,
}

export type CharacterClassifications = {
	Anime: AnimeId,
	FightingStyle: FightingStyleId,
}

local Classifications = {}

Classifications.CategoryLabels = {
	Anime = "Anime",
	FightingStyle = "Fighting Style",
}

Classifications.AnimeOrder = {
	"FairyTail",
	"JujutsuKaisen",
	"BlackClover",
	"DragonBall",
	"Naruto",
	"Bleach",
	"OnePiece",
	"JoJo",
	"HunterXHunter",
} :: { AnimeId }

Classifications.Animes = {
	FairyTail = {
		Id = "FairyTail",
		DisplayName = "Fairy Magic",
		ShortLabel = "Fairy Magic",
		Color = Color3.fromRGB(255, 130, 48),
		Description = "Characters from the Fairy Magic universe.",
	},
	JujutsuKaisen = {
		Id = "JujutsuKaisen",
		DisplayName = "Jutsu",
		ShortLabel = "Jutsu",
		Color = Color3.fromRGB(58, 195, 255),
		Description = "Characters from the Jutsu universe.",
	},
	BlackClover = {
		Id = "BlackClover",
		DisplayName = "White Flower",
		ShortLabel = "White Flower",
		Color = Color3.fromRGB(220, 46, 68),
		Description = "Characters from the White Flower universe.",
	},
	DragonBall = {
		Id = "DragonBall",
		DisplayName = "Dragon Cubes",
		ShortLabel = "Dragon Cubes",
		Color = Color3.fromRGB(255, 152, 38),
		Description = "Characters from the Dragon Cubes universe.",
	},
	Naruto = {
		Id = "Naruto",
		DisplayName = "Ninja World",
		ShortLabel = "Ninja World",
		Color = Color3.fromRGB(255, 142, 42),
		Description = "Characters from the Ninja World universe.",
	},
	Bleach = {
		Id = "Bleach",
		DisplayName = "Soul World",
		ShortLabel = "Soul World",
		Color = Color3.fromRGB(72, 194, 255),
		Description = "Characters from the Soul World universe.",
	},
	OnePiece = {
		Id = "OnePiece",
		DisplayName = "Two Pieces",
		ShortLabel = "Two Pieces",
		Color = Color3.fromRGB(238, 64, 58),
		Description = "Characters from the Two Pieces universe.",
	},
	JoJo = {
		Id = "JoJo",
		DisplayName = "Very Bizarre",
		ShortLabel = "Very Bizarre",
		Color = Color3.fromRGB(172, 96, 255),
		Description = "Characters from the Very Bizarre universe.",
	},
	HunterXHunter = {
		Id = "HunterXHunter",
		DisplayName = "H vs H",
		ShortLabel = "H vs H",
		Color = Color3.fromRGB(250, 198, 52),
		Description = "Characters from the H vs H universe.",
	},
} :: { [AnimeId]: ClassificationEntry }

Classifications.FightingStyleOrder = {
	"Fists",
	"Sword",
} :: { FightingStyleId }

Classifications.FightingStyles = {
	Fists = {
		Id = "Fists",
		DisplayName = "Fists",
		ShortLabel = "Fists",
		Color = Color3.fromRGB(255, 170, 66),
		Description = "Close-quarters combat focused on fists, strikes, and direct impact.",
	},
	Sword = {
		Id = "Sword",
		DisplayName = "Sword",
		ShortLabel = "Sword",
		Color = Color3.fromRGB(108, 206, 255),
		Description = "Armed sword combat with extended-range slashes and blade techniques.",
	},
} :: { [FightingStyleId]: ClassificationEntry }

function Classifications.GetAnime(animeId: AnimeId): ClassificationEntry
	return Classifications.Animes[animeId] or Classifications.Animes.FairyTail
end

function Classifications.GetFightingStyle(styleId: FightingStyleId): ClassificationEntry
	return Classifications.FightingStyles[styleId] or Classifications.FightingStyles.Fists
end

return Classifications
