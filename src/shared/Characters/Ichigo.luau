--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type CharacterConfig = Natsu.CharacterConfig

local Ichigo: CharacterConfig = {
	Id = "Ichigo",
	DisplayName = "Red-Haired Reaper",
	Anime = "Soul World",
	Classifications = {
		Anime = "Bleach",
		FightingStyle = "Sword",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(65, 190, 255),
	VFXStyle = "Reiatsu",
	AttackSoundStyle = "Slash",
	DefaultElement = "Energy",
	AwakeningName = "Bankai: Tensa Zangetsu",
	AnimationPack = "IchigoStyle",
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	BaseSkills = {
		{
			Id = "ShunpoStrike",
			Name = "Flash Step (Shunpo)",
			Cooldown = 7,
			Damage = 20,
			GuardBreak = false,
			Description = "Dashes forward with Shunpo leaving an afterimage and delivers a rapid slash with Zangetsu.",
		},
		{
			Id = "GetsugaTensho",
			Name = "Getsuga Tensho",
			Cooldown = 9,
			Damage = 26,
			GuardBreak = true,
			Description = "Focuses Reiatsu into Zangetsu and unleashes a massive crescent energy slash that breaks guards.",
		},
		{
			Id = "GetsugaGround",
			Name = "Getsuga: Ground Impact",
			Cooldown = 11,
			Damage = 30,
			GuardBreak = true,
			Description = "Drives Zangetsu into the earth, charging the blade with blue Reiatsu and blasting everything around.",
		},
		{
			Id = "ShunpoOrbit",
			Name = "Shunpo Surround",
			Cooldown = 14,
			Damage = 0,
			GuardBreak = false,
			Description = "Orbits the aimed target with rapid Shunpo afterimages for 1.5s. Lets you chain 1 skill (auto-aims) or escape with [Q].",
		},
	},
}

return Ichigo
