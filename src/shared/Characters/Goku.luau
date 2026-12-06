--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type CharacterConfig = Natsu.CharacterConfig

local Goku: CharacterConfig = {
	Id = "Goku",
	DisplayName = "The Space Warrior",
	Anime = "Dragon Cubes",
	Classifications = {
		Anime = "DragonBall",
		FightingStyle = "Fists",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(255, 145, 35),
	VFXStyle = "SaiyanKi",
	AttackSoundStyle = "Punch",
	DefaultElement = "Energy",
	AwakeningName = "Kaioken x4",
	AnimationPack = "GokuStyle",
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	Utility = {
		Id = "KiBlast",
		Name = "Ki Blast",
		Cooldown = 15,
		Damage = 5,
		GuardBreak = false,
		Holdable = true,
		MaxHoldDuration = 3.0,
		MaxCharges = 5,
		Description = "5 individual charges (15s each) with auto-aim: tap for rapid Ki shots while moving (5 dmg, blockable) or hold 1s+ (auto-fires at 3s) for a large slow sphere (10 dmg, guard break).",
	},
	BaseSkills = {
		{
			Id = "MeteorFlurry",
			Name = "Meteor Combo",
			Cooldown = 8,
			Damage = 34,
			GuardBreak = false,
			Description = "Advances with an unrelenting ~3s barrage of punches and kicks that locks the opponent into the combo rhythm.",
		},
		{
			Id = "KaiokenAssault",
			Name = "Kaioken Assault",
			Cooldown = 12,
			Damage = 28,
			GuardBreak = false,
			Description = "Flies to the aimed target, launches them upward, grabs with one hand, and hurls them away. Hold [2] at the end to activate Kaioken Form (15s: 2x dmg + HP drain + exhaustion).",
		},
		{
			Id = "Kamehameha",
			Name = "Kamehameha",
			Cooldown = 12,
			Damage = 48,
			Holdable = true,
			GuardBreak = true,
			Description = "Hold [3] up to 3s to charge maximum power and beam width; continuous blast lasts 2s and breaks guards.",
		},
		{
			Id = "SuperSpeedDodge",
			Name = "Max Speed",
			Cooldown = 14,
			Damage = 0,
			GuardBreak = false,
			Description = "For 5s automatically weaves past punches and projectiles (AoE attacks still hit). Press [4] again to teleport behind the aimed enemy.",
		},
	},
}

return Goku
