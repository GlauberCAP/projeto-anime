--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type CharacterConfig = Natsu.CharacterConfig

local Asta: CharacterConfig = {
	Id = "Asta",
	DisplayName = "The Magicless Child",
	Anime = "White Flower",
	Classifications = {
		Anime = "BlackClover",
		FightingStyle = "Sword",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(220, 38, 62),
	VFXStyle = "AntiMagic",
	AttackSoundStyle = "Slash",
	DefaultElement = "AntiMagic",
	AwakeningName = "Devil Union",
	AnimationPack = "AstaStyle",
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	BaseSkills = {
		{
			Id = "BlackHurricane",
			Name = "Black Hurricane",
			Cooldown = 9,
			Damage = 24,
			GuardBreak = false,
			Description = "Spins forward at high speed with the Demon-Slayer Sword, unleashing a cyclone of Anti-Magic (4 hits).",
		},
		{
			Id = "BlackSlash",
			Name = "Anti-Magic Slash",
			Cooldown = 8,
			Damage = 22,
			GuardBreak = true,
			Description = "Launches a massive ranged crescent wave of Anti-Magic that slices through and breaks guards.",
		},
		{
			Id = "BlackMeteorite",
			Name = "Black Meteorite",
			Cooldown = 11,
			Damage = 28,
			GuardBreak = false,
			Description = "Rockets forward like a crimson-black comet, piercing the target with an explosive Anti-Magic impact.",
		},
		{
			Id = "AntiMagicDeflect",
			Name = "Anti-Magic Deflect",
			Cooldown = 11,
			Damage = 0,
			Holdable = true,
			GuardBreak = false,
			Description = "Hold your sword forward up to 5s: reflects energy/magic projectiles back to the caster with zero damage and mitigates physical shots (does not block melee).",
		},
	},
}

return Asta
