--!strict

local Classifications = require(script.Parent:WaitForChild("Classifications"))

export type AnimeId = Classifications.AnimeId
export type FightingStyleId = Classifications.FightingStyleId
export type CharacterClassifications = Classifications.CharacterClassifications

export type SkillInfo = {
	Id: string,
	Name: string,
	Cooldown: number,
	Damage: number,
	GuardBreak: boolean,
	Holdable: boolean?,
	MaxHoldDuration: number?,
	StatusEffect: string?,
	Description: string,
}

export type CharacterAnimations = {
	M1: { string },
	Block: string,
	Dash: string,
}

export type UtilityConfig = {
	Id: string,
	Name: string,
	Cooldown: number,
	Damage: number,
	GuardBreak: boolean,
	Holdable: boolean?,
	MaxHoldDuration: number?,
	MaxCharges: number?,
	Description: string,
}

export type CharacterConfig = {
	Id: string,
	DisplayName: string,
	Anime: string,
	Classifications: CharacterClassifications,
	MaxHealth: number,
	AccentColor: Color3,
	VFXStyle: string,
	AttackSoundStyle: ("Punch" | "Slash")?,
	DefaultElement: ("None" | "Fire" | "Lightning" | "Energy" | "Wind" | "AntiMagic")?,
	AwakeningName: string,
	AnimationPack: string,
	Animations: CharacterAnimations,
	BaseSkills: { SkillInfo },
	AwakenedSkills: { SkillInfo }?,
	Utility: UtilityConfig?,
	AwakenedUtility: UtilityConfig?,
	DisableUtilityOnAwaken: boolean?,
}

local Natsu: CharacterConfig = {
	Id = "Natsu",
	DisplayName = "Son of the Dragon",
	Anime = "Fairy Magic",
	Classifications = {
		Anime = "FairyTail",
		FightingStyle = "Fists",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(255, 130, 40),
	VFXStyle = "Fire",
	AttackSoundStyle = "Punch",
	DefaultElement = "Fire",
	AwakeningName = "Dragon Force",
	AnimationPack = "NatsuStyle",
	-- Cole IDs R15 do Animation Editor / Moon Animator aqui (ex: "rbxassetid://123456") para substituir as animações procedurais
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	BaseSkills = {
		{
			Id = "IronFist",
			Name = "Fire Dragon's Iron Fist",
			Cooldown = 8,
			Damage = 25,
			GuardBreak = true,
			StatusEffect = "Fire",
			Description = "Ignites the fist, dashes forward wreathed in flames, and slams the enemy (Guard Break), inflicting Burn (15 dmg over 5s).",
		},
		{
			Id = "Roar",
			Name = "Fire Dragon's Roar",
			Cooldown = 12,
			Damage = 35,
			GuardBreak = false,
			Holdable = true,
			MaxHoldDuration = 5,
			StatusEffect = "Fire",
			Description = "Hold to breathe a shotgun-style cone of fire (up to 5s): 35 close, 20 mid, 15 far + inflicts Burn (15 dmg over 5s).",
		},
		{
			Id = "ExplodingFlameBlade",
			Name = "Exploding Flame Blade",
			Cooldown = 14,
			Damage = 40,
			GuardBreak = false,
			StatusEffect = "Fire",
			Description = "Grabs the opponent by the gut, launches them skyward, and detonates in flames, inflicting Burn (15 dmg over 5s).",
		},
		{
			Id = "WingAttack",
			Name = "Fire Dragon's Wing Attack",
			Cooldown = 10,
			Damage = 30,
			GuardBreak = false,
			StatusEffect = "Fire",
			Description = "Crosses both arms and lashes two giant fire whips forward: 30 damage + scorched ground + Burn (15 dmg over 5s).",
		},
	},
}

return Natsu
