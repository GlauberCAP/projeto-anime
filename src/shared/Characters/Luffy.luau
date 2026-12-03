--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type SkinConfig = Natsu.SkinConfig
export type CharacterConfig = Natsu.CharacterConfig

local Luffy: CharacterConfig = {
	Id = "Luffy",
	DisplayName = "Monkey D. Luffy",
	Anime = "One Piece (Pré-Timeskip)",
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
	Skins = {
		Default = {
			Id = "Default",
			DisplayName = "Pré-Timeskip (Chapéu de Palha)",
			Colors = {
				Head = Color3.fromRGB(246, 200, 164),
				Torso = Color3.fromRGB(246, 200, 164),
				Arms = Color3.fromRGB(246, 200, 164),
				Legs = Color3.fromRGB(246, 200, 164),
			},
			ShirtId = 18184009596,
			PantsId = 18431191944,
			Accessories = {
				Hair = "14103619177",
				Face = "14377842328",
			},
		},
		GearSecond = {
			Id = "GearSecond",
			DisplayName = "Gear Second (Vapor Rosado)",
			Colors = {
				Head = Color3.fromRGB(255, 142, 150),
				Torso = Color3.fromRGB(255, 142, 150),
				Arms = Color3.fromRGB(255, 142, 150),
				Legs = Color3.fromRGB(255, 142, 150),
			},
			ShirtId = 18184009596,
			PantsId = 18431191944,
			Accessories = {
				Hair = "14103619177",
				Face = "13584003386",
			},
		},
	},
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
			Description = "Estica o punho direito como borracha em alta velocidade para atingir o inimigo à longa distância.",
		},
		{
			Id = "GomuBazooka",
			Name = "Gomu Gomu no Bazooka",
			Cooldown = 10,
			Damage = 28,
			GuardBreak = true,
			Description = "Estica os dois braços para trás acumulando tensão elástica e dispara impacto duplo com as palmas que quebra defesas.",
		},
		{
			Id = "GomuGatling",
			Name = "Gomu Gomu no Gatling Gun",
			Cooldown = 11,
			Damage = 35,
			GuardBreak = false,
			Holdable = true,
			MaxHoldDuration = 5,
			Description = "Segure para desferir uma rajada contínua (até 5s) de socos multiplicados em alta pressão à frente.",
		},
		{
			Id = "GomuWhip",
			Name = "Gomu Gomu no Whip",
			Cooldown = 13,
			Damage = 30,
			GuardBreak = true,
			Description = "Estica a perna em um arco gigante de 270 graus que varre e arremessa todos os inimigos ao redor.",
		},
	},
	AwakenedSkills = {
		{
			Id = "GomuPistol",
			Name = "Gomu Gomu no Jet Pistol",
			Cooldown = 7,
			Damage = 22,
			GuardBreak = false,
			Description = "Dispara um soco a jato em super velocidade com riscos supersônicos que atingem o alvo instantaneamente.",
		},
		{
			Id = "GomuBazooka",
			Name = "Gomu Gomu no Jet Bazooka",
			Cooldown = 10,
			Damage = 28,
			GuardBreak = true,
			Description = "Avança com um dash relâmpago (Soru) e explode o oponente com impacto duplo supersônico que quebra defesas.",
		},
		{
			Id = "GomuGatling",
			Name = "Gomu Gomu no Jet Gatling",
			Cooldown = 11,
			Damage = 35,
			GuardBreak = false,
			Holdable = true,
			MaxHoldDuration = 5,
			Description = "Segure por até 5s para disparar uma tempestade de riscos supersônicos invisíveis à frente.",
		},
		{
			Id = "GomuYari",
			Name = "Gomu Gomu no Yari",
			Cooldown = 12,
			Damage = 32,
			GuardBreak = true,
			Description = "Teleporta acima do inimigo e despenca cravando os dois pés juntos como uma lança supersônica que quebra defesas.",
		},
	},
}

return Luffy
