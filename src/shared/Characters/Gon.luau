--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type CharacterConfig = Natsu.CharacterConfig

local Gon: CharacterConfig = {
	Id = "Gon",
	DisplayName = "Gon Freecss",
	Anime = "Hunter x Hunter",
	Classifications = {
		Anime = "HunterXHunter",
		FightingStyle = "Fists",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(255, 196, 48),
	VFXStyle = "NenAmber",
	AttackSoundStyle = "Punch",
	DefaultElement = "Energy",
	AwakeningName = "Maximum Ren",
	AnimationPack = "GonStyle",
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	BaseSkills = {
		{
			Id = "JajankenRock",
			Name = "Jajanken: Rock",
			Cooldown = 9,
			Damage = 32,
			GuardBreak = true,
			Description = "Focuses explosive golden Nen into the right fist and lunges forward with a guard-breaking punch.",
		},
		{
			Id = "JajankenPaper",
			Name = "Jajanken: Paper",
			Cooldown = 8,
			Damage = 24,
			GuardBreak = false,
			Description = "Emits a concentrated Nen orb from an open palm, firing it as an explosive ranged projectile.",
		},
		{
			Id = "JajankenScissors",
			Name = "Jajanken: Scissors",
			Cooldown = 9,
			Damage = 26,
			GuardBreak = false,
			Description = "Shapes aura into a long golden Nen blade from the fingers and slashes in a wide arc ahead.",
		},
		{
			Id = "FloorFlip",
			Name = "Floor Flip",
			Cooldown = 13,
			Damage = 34,
			GuardBreak = true,
			Description = "Digs hands beneath the arena floor and rips up massive slabs, launching guard-breaking debris that knocks foes skyward.",
		},
	},
}

return Gon
