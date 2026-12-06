--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type CharacterConfig = Natsu.CharacterConfig

local Yuji: CharacterConfig = {
	Id = "Yuji",
	DisplayName = "Yuji Itadori",
	Anime = "Jujutsu Kaisen",
	Classifications = {
		Anime = "JujutsuKaisen",
		FightingStyle = "Fists",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(55, 195, 255),
	VFXStyle = "CursedEnergy",
	AttackSoundStyle = "Punch",
	DefaultElement = "None",
	AwakeningName = "Black Flash Zone",
	AnimationPack = "YujiStyle",
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	BaseSkills = {
		{
			Id = "DivergentFist",
			Name = "Divergent Fist",
			Cooldown = 8,
			Damage = 24,
			GuardBreak = false,
			Description = "Lunges with a Cursed Energy punch and delayed shockwave. Press [1] or [M1] right before impact for Black Flash (2x damage).",
		},
		{
			Id = "ManjiKick",
			Name = "Manji Kick",
			Cooldown = 10,
			Damage = 26,
			GuardBreak = true,
			Description = "Acrobatic spinning kick that breaks guards. During Cursed Sprint [4], becomes a flying double dropkick (10% Black Flash).",
		},
		{
			Id = "CursedRush",
			Name = "Brutal Rush",
			Cooldown = 12,
			Damage = 34,
			GuardBreak = false,
			Description = "Fluid 3-hit close-range heavy punch combo with a 10% chance per strike to trigger Black Flash (2x damage).",
		},
		{
			Id = "CursedSprint",
			Name = "Cursed Sprint",
			Cooldown = 12,
			Damage = 26,
			GuardBreak = false,
			Description = "Auto-sprints forward at 2x speed. [M1] dash-punch (15% Black Flash); [1] Divergent Fist (10%); [2] Manji Dropkick (10%).",
		},
	},
}

return Yuji
