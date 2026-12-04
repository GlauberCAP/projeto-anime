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

export type SkinAccessories = {
	Hat: string?,
	Hair: string?,
	Face: string?,
	Neck: string?,
	Shoulders: string?,
	Front: string?,
	Back: string?,
	Waist: string?,
}

export type LayeredAccessoryConfig = {
	Id: number,
	Type: string,
	Order: number?,
	Puffiness: number?,
}

export type SkinConfig = {
	Id: string,
	DisplayName: string,
	Colors: {
		Head: Color3,
		Torso: Color3,
		Arms: Color3,
		Legs: Color3,
	},
	ShirtId: number?,
	PantsId: number?,
	HeadId: number?,
	HeadBundleId: number?,
	MoodAnimationId: number?,
	HairOffset: Vector3?,
	HatOffset: Vector3?,
	Layered: { LayeredAccessoryConfig }?,
	Accessories: SkinAccessories?,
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
	Skins: { [string]: SkinConfig },
	Animations: CharacterAnimations,
	BaseSkills: { SkillInfo },
	AwakenedSkills: { SkillInfo }?,
	Utility: UtilityConfig?,
}

local Natsu: CharacterConfig = {
	Id = "Natsu",
	DisplayName = "Natsu Dragneel",
	Anime = "Fairy Tail",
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
	AnimationPack = "BrawlerBase",
	Skins = {
		Default = {
			Id = "Default",
			DisplayName = "Clássico (Cachecol)",
			Colors = {
				Head = Color3.fromRGB(245, 205, 175),
				Torso = Color3.fromRGB(245, 205, 175),
				Arms = Color3.fromRGB(245, 205, 175),
				Legs = Color3.fromRGB(245, 205, 175),
			},
			ShirtId = 238423173,
			PantsId = 238423248,
			Accessories = {
				Hair = "17228987145",
				Face = "18645670356",
				Neck = "18645766399",
				Front = "18645752637",
				Back = "18645714991",
				Shoulders = "18645745016",
				Waist = "18645758885",
			},
		},
		Tartaros = {
			Id = "Tartaros",
			DisplayName = "Arco Tartaros",
			Colors = {
				Head = Color3.fromRGB(245, 205, 175),
				Torso = Color3.fromRGB(245, 205, 175),
				Arms = Color3.fromRGB(245, 205, 175),
				Legs = Color3.fromRGB(245, 205, 175),
			},
			ShirtId = 1344042689,
			PantsId = 238423248,
			Accessories = {
				Hair = "17228987145",
				Face = "18645683248",
				Neck = "18645766399",
				Waist = "18645758885",
			},
		},
		DragonForce = {
			Id = "DragonForce",
			DisplayName = "Dragon Force",
			Colors = {
				Head = Color3.fromRGB(255, 198, 165),
				Torso = Color3.fromRGB(255, 198, 165),
				Arms = Color3.fromRGB(255, 175, 130),
				Legs = Color3.fromRGB(245, 198, 165),
			},
			ShirtId = 238423173,
			PantsId = 238423248,
			Accessories = {
				Hair = "17228987145",
				Face = "18645683248",
				Neck = "18645766399",
				Front = "18645752637",
				Back = "18645714991",
				Waist = "18645758885",
			},
		},
	},
	-- Cole IDs R15 do Animation Editor / Moon Animator aqui (ex: "rbxassetid://123456") para substituir as animações procedurais
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	BaseSkills = {
		{
			Id = "IronFist",
			Name = "Punho de Ferro do Dragão de Fogo",
			Cooldown = 8,
			Damage = 25,
			GuardBreak = true,
			StatusEffect = "Fire",
			Description = "Incendeia o punho, avança cercado por chamas e soca o inimigo (quebra defesa), aplicando Queimadura (15 de dano em 5s).",
		},
		{
			Id = "Roar",
			Name = "Rugido do Dragão de Fogo",
			Cooldown = 12,
			Damage = 35,
			GuardBreak = false,
			Holdable = true,
			MaxHoldDuration = 5,
			StatusEffect = "Fire",
			Description = "Segure para cuspir fogo (até 5s) em cone estilo shotgun: 35 perto, 20 médio, 15 longe + aplica Queimadura (15 de dano em 5s).",
		},
		{
			Id = "ExplodingFlameBlade",
			Name = "Lâmina da Chama Explosiva",
			Cooldown = 14,
			Damage = 40,
			GuardBreak = false,
			StatusEffect = "Fire",
			Description = "Agarra o inimigo pela barriga, arremessa para o alto e explode em chamas, aplicando Queimadura (15 de dano em 5s).",
		},
		{
			Id = "WingAttack",
			Name = "Ataque das Asas do Dragão de Fogo",
			Cooldown = 10,
			Damage = 30,
			GuardBreak = false,
			StatusEffect = "Fire",
			Description = "Cruza os braços em X e açoita dois chicotes gigantes de fogo à frente: 30 de dano + chão incendiado + Queimadura (15 de dano em 5s).",
		},
	},
}

return Natsu
