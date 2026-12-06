--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type CharacterConfig = Natsu.CharacterConfig

local Sasuke: CharacterConfig = {
	Id = "Sasuke",
	DisplayName = "The Last of the Clan",
	Anime = "Ninja World",
	Classifications = {
		Anime = "Naruto",
		FightingStyle = "Fists",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(78, 152, 255),
	VFXStyle = "UchihaLightning",
	AttackSoundStyle = "Punch",
	DefaultElement = "Lightning",
	AwakeningName = "Sharingan",
	AnimationPack = "SasukeStyle",
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	Utility = {
		Id = "UtilityShuriken",
		Name = "Shuriken",
		Cooldown = 15,
		Damage = 5,
		GuardBreak = false,
		Description = "Throws a 4-point shuriken while moving with cursor auto-aim; deals 5 ranged damage and interrupts channeled skills.",
	},
	BaseSkills = {
		{
			Id = "SasukeShuriken",
			Name = "Uchiha Shuriken Style",
			Cooldown = 8,
			Damage = 24,
			GuardBreak = false,
			Holdable = true,
			Description = "Tap [1] to fan out kunai and shuriken (each deals damage). Hold [1] to throw a guided Fūma Shuriken; if it misses, press [1] again to yank the ninja wire and redirect it.",
		},
		{
			Id = "FireballJutsu",
			Name = "Fire Style: Fireball Jutsu",
			Cooldown = 10,
			Damage = 24,
			GuardBreak = true,
			Description = "Weaves hand signs and breathes a giant fireball that explodes in an area on hit, breaking guards and inflicting Burn (15 dmg over 5s).",
		},
		{
			Id = "Chidori",
			Name = "Chidori",
			Cooldown = 12,
			Damage = 28,
			GuardBreak = true,
			Description = "Gathers a thousand chirping bolts in the left palm; gain +30% speed for 5s and strike to break guards and paralyze enemies for 1.5s.",
		},
		{
			Id = "ShishiRendan",
			Name = "Lions Barrage (Shishi Rendan)",
			Cooldown = 14,
			Damage = 32,
			GuardBreak = false,
			Description = "Upward launcher kick sends the foe skyward, chases with Shadow of the Dancing Leaf, lands two descending punches, and slams them down with an axe kick.",
		},
		{
			Id = "Sharingan",
			Name = "Sharingan",
			Cooldown = 30,
			Damage = 0,
			GuardBreak = false,
			Description = "[R] Activates Sharingan for 30s (30s cooldown starts on end): dodges up to 5 melee/projectile attacks, highlights enemies and skills through smoke (not walls). Press [R] aiming at an enemy to copy (1x), then press/hold [R] to cast (1x).",
		},
	},
}

return Sasuke
