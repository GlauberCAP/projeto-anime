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
	Anime = "Animes",
	FightingStyle = "Estilo de luta",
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
		DisplayName = "Fairy Tail",
		ShortLabel = "Fairy Tail",
		Color = Color3.fromRGB(255, 130, 48),
		Description = "Personagens do universo de Fairy Tail.",
	},
	JujutsuKaisen = {
		Id = "JujutsuKaisen",
		DisplayName = "Jujutsu Kaisen",
		ShortLabel = "JJK",
		Color = Color3.fromRGB(58, 195, 255),
		Description = "Personagens do universo de Jujutsu Kaisen.",
	},
	BlackClover = {
		Id = "BlackClover",
		DisplayName = "Black Clover",
		ShortLabel = "Black Clover",
		Color = Color3.fromRGB(220, 46, 68),
		Description = "Personagens do universo de Black Clover.",
	},
	DragonBall = {
		Id = "DragonBall",
		DisplayName = "Dragon Ball",
		ShortLabel = "Dragon Ball",
		Color = Color3.fromRGB(255, 152, 38),
		Description = "Personagens do universo de Dragon Ball.",
	},
	Naruto = {
		Id = "Naruto",
		DisplayName = "Naruto",
		ShortLabel = "Naruto",
		Color = Color3.fromRGB(255, 142, 42),
		Description = "Personagens do universo de Naruto.",
	},
	Bleach = {
		Id = "Bleach",
		DisplayName = "Bleach",
		ShortLabel = "Bleach",
		Color = Color3.fromRGB(72, 194, 255),
		Description = "Personagens do universo de Bleach.",
	},
	OnePiece = {
		Id = "OnePiece",
		DisplayName = "One Piece",
		ShortLabel = "One Piece",
		Color = Color3.fromRGB(238, 64, 58),
		Description = "Personagens do universo de One Piece.",
	},
	JoJo = {
		Id = "JoJo",
		DisplayName = "JoJo's Bizarre Adventure",
		ShortLabel = "JoJo",
		Color = Color3.fromRGB(172, 96, 255),
		Description = "Personagens do universo de JoJo's Bizarre Adventure.",
	},
	HunterXHunter = {
		Id = "HunterXHunter",
		DisplayName = "Hunter x Hunter",
		ShortLabel = "HxH",
		Color = Color3.fromRGB(250, 198, 52),
		Description = "Personagens do universo de Hunter x Hunter.",
	},
} :: { [AnimeId]: ClassificationEntry }

Classifications.FightingStyleOrder = {
	"Fists",
	"Sword",
} :: { FightingStyleId }

Classifications.FightingStyles = {
	Fists = {
		Id = "Fists",
		DisplayName = "Punhos",
		ShortLabel = "Punhos",
		Color = Color3.fromRGB(255, 170, 66),
		Description = "Combate corpo a corpo focado em punhos, socos e impacto direto.",
	},
	Sword = {
		Id = "Sword",
		DisplayName = "Espada",
		ShortLabel = "Espada",
		Color = Color3.fromRGB(108, 206, 255),
		Description = "Combate armado com espada, cortes de alcance estendido e técnicas de lâmina.",
	},
} :: { [FightingStyleId]: ClassificationEntry }

function Classifications.GetAnime(animeId: AnimeId): ClassificationEntry
	return Classifications.Animes[animeId] or Classifications.Animes.FairyTail
end

function Classifications.GetFightingStyle(styleId: FightingStyleId): ClassificationEntry
	return Classifications.FightingStyles[styleId] or Classifications.FightingStyles.Fists
end

return Classifications
