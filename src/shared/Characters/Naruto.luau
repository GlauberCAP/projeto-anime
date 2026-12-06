--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type CharacterConfig = Natsu.CharacterConfig

local Naruto: CharacterConfig = {
	Id = "Naruto",
	DisplayName = "Naruto Uzumaki",
	Anime = "Classic Naruto",
	Classifications = {
		Anime = "Naruto",
		FightingStyle = "Fists",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(255, 138, 35),
	VFXStyle = "ShinobiChakra",
	AttackSoundStyle = "Punch",
	DefaultElement = "Wind",
	AwakeningName = "Nine-Tails Cloak",
	AnimationPack = "NarutoStyle",
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	DisableUtilityOnAwaken = true,
	Utility = {
		Id = "UtilityKunai",
		Name = "Kunai",
		Cooldown = 15,
		Damage = 5,
		GuardBreak = false,
		Description = "Throws a kunai while moving with cursor auto-aim; deals 5 ranged damage and interrupts channeled skills.",
	},
	BaseSkills = {
		{
			Id = "UzumakiBarrage",
			Name = "Uzumaki Barrage",
			Cooldown = 8,
			Damage = 24,
			GuardBreak = false,
			Description = "Rushes toward the target; on hit summons 4 clones to juggle the enemy skyward, vaults off the 4th clone, and slams them into the ground.",
		},
		{
			Id = "CloneRush",
			Name = "Multi Shadow Clone Jutsu",
			Cooldown = 9,
			Damage = 22,
			GuardBreak = false,
			Description = "Aiming at a target summons 3 clones in smoke to chase and strike them. Holding Block [F] summons 3 clones ahead as a defensive barrier.",
		},
		{
			Id = "Rasengan",
			Name = "Rasengan",
			Cooldown = 11,
			Damage = 30,
			GuardBreak = true,
			Description = "Summons a clone to form a spiraling sphere of blue chakra in your hand; gain +30% speed for 5s and strike to send targets spinning into walls.",
		},
		{
			Id = "FuumaShuriken",
			Name = "Demon Wind Shuriken",
			Cooldown = 14,
			Damage = 20,
			GuardBreak = false,
			Holdable = true,
			Description = "Tap [4] to throw a blockable Fūma Shuriken in smoke. Hold [4] to transform into the shuriken while a decoy clone advances; land it for a guard-breaking kick or throw a kunai nearby.",
		},
	},
	AwakenedSkills = {
		{
			Id = "KuramaStretchGrab",
			Name = "Stretching Chakra Arm",
			Cooldown = 8,
			Damage = 26,
			GuardBreak = false,
			Description = "Extends the crimson cloak arm like a guided whip to grab and hurl enemies into terrain. Use after [3] Rasengan to fire it at long range (puts both on cooldown).",
		},
		{
			Id = "KuramaUndergroundGrab",
			Name = "Kurama Subterranean Grab",
			Cooldown = 10,
			Damage = 28,
			GuardBreak = true,
			Description = "Plunges a chakra arm underground beneath the enemy; erupts a giant claw that grabs, yanks them airborne, and finishes with a point-blank strike.",
		},
		{
			Id = "Rasengan",
			Name = "Kurama Rasengan",
			Cooldown = 11,
			Damage = 34,
			GuardBreak = true,
			Description = "Forms a crimson-wrapped violet Rasengan one-handed without a clone. Press [1] while active to launch it at long range by stretching your chakra arm.",
		},
		{
			Id = "KuramaRushCombo",
			Name = "Kurama Feral Rush",
			Cooldown = 12,
			Damage = 32,
			GuardBreak = false,
			Description = "Roars and sprints hunched at blinding speed; chains a left gut punch, right chest blow, and ferocious rising knee sending the enemy flying.",
		},
		{
			Id = "KuramaRoar",
			Name = "Kurama Roar",
			Cooldown = 14,
			Damage = 10,
			GuardBreak = false,
			Description = "[R] Unleashes a ferocious roar that shakes nearby players' screens and stuns close enemies (blockable).",
		},
	},
}

return Naruto
