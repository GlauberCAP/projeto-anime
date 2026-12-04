--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type SkinConfig = Natsu.SkinConfig
export type CharacterConfig = Natsu.CharacterConfig

local Sasuke: CharacterConfig = {
	Id = "Sasuke",
	DisplayName = "Sasuke Uchiha",
	Anime = "Naruto Clássico",
	Classifications = {
		Anime = "Naruto",
		FightingStyle = "Fists",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(78, 152, 255),
	VFXStyle = "UchihaLightning",
	AttackSoundStyle = "Punch",
	DefaultElement = "Lightning",
	AwakeningName = "Sharingan",
	AnimationPack = "SasukeStyle",
	Skins = {
		Default = {
			Id = "Default",
			DisplayName = "Genin da Folha (Clássico)",
			Colors = {
				Head = Color3.fromRGB(246, 212, 184),
				Torso = Color3.fromRGB(246, 212, 184),
				Arms = Color3.fromRGB(246, 212, 184),
				Legs = Color3.fromRGB(246, 212, 184),
			},
			ShirtId = 7675508200,
			PantsId = 7675516654,
			Accessories = {
				Hair = "14457857134",
				Face = "88523068819662",
			},
		},
		Sharingan = {
			Id = "Sharingan",
			DisplayName = "Sharingan (Desperto)",
			Colors = {
				Head = Color3.fromRGB(246, 212, 184),
				Torso = Color3.fromRGB(246, 212, 184),
				Arms = Color3.fromRGB(246, 212, 184),
				Legs = Color3.fromRGB(246, 212, 184),
			},
			ShirtId = 7675508200,
			PantsId = 7675516654,
			HeadBundleId = 220514041532351,
			HeadId = 128875185007328,
			MoodAnimationId = 14618207727,
			Accessories = {
				Hair = "14457857134",
			},
		},
	},
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	Utility = {
		Id = "UtilityShuriken",
		Name = "Shuriken",
		Cooldown = 15,
		Damage = 5,
		GuardBreak = false,
		Description = "Arremessa uma shuriken de 4 pontas em movimento com mira automática sob o mouse; causa 5 de dano à distância e interrompe habilidades canalizadas.",
	},
	BaseSkills = {
		{
			Id = "SasukeShuriken",
			Name = "Arremesso Uchiha (Shuriken)",
			Cooldown = 8,
			Damage = 24,
			GuardBreak = false,
			Holdable = true,
			Description = "Toque 1 para arremessar uma rajada em leque de kunais e shurikens (cada projétil com dano próprio). Segure 1 para lançar uma Fūma Shuriken teleguiada no alvo sob o mouse; se errar, aperte 1 de novo para puxar o fio ninja e redirecioná-la automaticamente.",
		},
		{
			Id = "FireballJutsu",
			Name = "Estilo Fogo: Jutsu Bola de Fogo",
			Cooldown = 10,
			Damage = 24,
			GuardBreak = true,
			Description = "Executa os selos de mão e assopra uma gigantesca esfera de fogo que explode em área ao atingir alvos ou estruturas, quebra defesas e incendeia inimigos (15 de dano ao longo de 5s).",
		},
		{
			Id = "Chidori",
			Name = "Chidori",
			Cooldown = 12,
			Damage = 28,
			GuardBreak = true,
			Description = "Concentra mil pássaros de relâmpagos na palma esquerda; ganhe +30% de velocidade por 5s e atinja o inimigo para quebrar a defesa e paralisá-lo com choques elétricos por 1,5s.",
		},
		{
			Id = "ShishiRendan",
			Name = "Rajada de Leões (Shishi Rendan)",
			Cooldown = 14,
			Damage = 32,
			GuardBreak = false,
			Description = "Chute ascendente lança o oponente ao alto, surge logo atrás com a Sombra da Folha Dançante, desfere uma sequência de golpes no ar e esmaga o inimigo no chão com um chute de calcanhar.",
		},
	},
}

return Sasuke
