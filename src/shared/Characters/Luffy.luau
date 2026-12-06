--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type CharacterConfig = Natsu.CharacterConfig

local Luffy: CharacterConfig = {
	Id = "Luffy",
	DisplayName = "Monkey D. Luffy",
	Anime = "One Piece (Pre-Timeskip)",
	Classifications = {
		Anime = "OnePiece",
		FightingStyle = "Fists",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(235, 58, 52),
	VFXStyle = "Rubber",
	AttackSoundStyle = "Punch",
	DefaultElement = "Wind",
	AwakeningName = "Gear Second",
	AnimationPack = "LuffyStyle",
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	BaseSkills = {
		{
			Id = "GomuPistol",
			Name = "Gomu Gomu no Pistol",
			Cooldown = 7,
			Damage = 22,
			GuardBreak = false,
			Description = "Stretches the right fist like rubber at high speed to punch enemies from long range.",
		},
		{
			Id = "GomuBazooka",
			Name = "Gomu Gomu no Bazooka",
			Cooldown = 10,
			Damage = 28,
			GuardBreak = true,
			Description = "Stretches both arms backward building elastic tension and fires a guard-breaking double palm blast.",
		},
		{
			Id = "GomuGatling",
			Name = "Gomu Gomu no Gatling Gun",
			Cooldown = 11,
			Damage = 35,
			GuardBreak = false,
			Holdable = true,
			MaxHoldDuration = 5,
			Description = "Hold to unleash a continuous rapid-fire barrage (up to 5s) of high-pressure stretched punches forward.",
		},
		{
			Id = "GomuWhip",
			Name = "Gomu Gomu no Whip",
			Cooldown = 13,
			Damage = 30,
			GuardBreak = true,
			Description = "Stretches the leg in a sweeping 270-degree arc that breaks guards and hurls all nearby enemies away.",
		},
	},
	AwakenedSkills = {
		{
			Id = "GomuPistol",
			Name = "Gomu Gomu no Jet Pistol",
			Cooldown = 7,
			Damage = 22,
			GuardBreak = false,
			Description = "Fires a supersonic jet punch with shockwave streaks that hits the target almost instantly.",
		},
		{
			Id = "GomuBazooka",
			Name = "Gomu Gomu no Jet Bazooka",
			Cooldown = 10,
			Damage = 28,
			GuardBreak = true,
			Description = "Rushes in with Soru flash-step and blasts the opponent with a guard-breaking supersonic double palm impact.",
		},
		{
			Id = "GomuGatling",
			Name = "Gomu Gomu no Jet Gatling",
			Cooldown = 11,
			Damage = 35,
			GuardBreak = false,
			Holdable = true,
			MaxHoldDuration = 5,
			Description = "Hold up to 5s to unleash a relentless storm of near-invisible supersonic punches ahead.",
		},
		{
			Id = "GomuYari",
			Name = "Gomu Gomu no Yari",
			Cooldown = 12,
			Damage = 32,
			GuardBreak = true,
			Description = "Teleports above the enemy and drops down driving both feet together like a guard-breaking supersonic spear.",
		},
	},
}

return Luffy
