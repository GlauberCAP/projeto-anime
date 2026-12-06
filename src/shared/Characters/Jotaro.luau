--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type CharacterConfig = Natsu.CharacterConfig

local Jotaro: CharacterConfig = {
	Id = "Jotaro",
	DisplayName = "The Possessed",
	Anime = "Very Bizarre",
	Classifications = {
		Anime = "JoJo",
		FightingStyle = "Fists",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(168, 92, 255),
	VFXStyle = "StandViolet",
	AttackSoundStyle = "Punch",
	DefaultElement = "Energy",
	AwakeningName = "Star Platinum: The World",
	AnimationPack = "JotaroStyle",
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	BaseSkills = {
		{
			Id = "StarFinger",
			Name = "Star Finger",
			Cooldown = 7,
			Damage = 22,
			GuardBreak = false,
			Description = "Summons Star Platinum ahead to extend its fingers at extreme speed and pierce targets at range.",
		},
		{
			Id = "StarBreaker",
			Name = "Star Breaker",
			Cooldown = 10,
			Damage = 30,
			GuardBreak = true,
			Description = "Star Platinum channels violet energy into a devastating smash that shatters guards and the ground.",
		},
		{
			Id = "OraBarrage",
			Name = "Ora Ora Ora",
			Cooldown = 11,
			Damage = 35,
			GuardBreak = false,
			Holdable = true,
			MaxHoldDuration = 5,
			Description = "Hold for Star Platinum to unleash a continuous barrage (up to 5s) of high-pressure punches ending with a heavy finisher.",
		},
		{
			Id = "StarInhale",
			Name = "Inhale",
			Cooldown = 12,
			Damage = 14,
			GuardBreak = false,
			Description = "Star Platinum inhales with tremendous force, pulling every enemy inside the vacuum cone toward The Possessed.",
		},
	},
}

return Jotaro
