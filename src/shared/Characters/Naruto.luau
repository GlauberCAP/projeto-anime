--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type SkinConfig = Natsu.SkinConfig
export type CharacterConfig = Natsu.CharacterConfig

local Naruto: CharacterConfig = {
	Id = "Naruto",
	DisplayName = "Naruto Uzumaki",
	Anime = "Naruto Clássico",
	Classifications = {
		Anime = "Naruto",
		FightingStyle = "Fists",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(255, 138, 35),
	VFXStyle = "ShinobiChakra",
	AttackSoundStyle = "Punch",
	DefaultElement = "Wind",
	AwakeningName = "Manto da Kyuubi",
	AnimationPack = "NarutoStyle",
	Skins = {
		Default = {
			Id = "Default",
			DisplayName = "Genin da Folha (Clássico)",
			Colors = {
				Head = Color3.fromRGB(248, 212, 182),
				Torso = Color3.fromRGB(248, 212, 182),
				Arms = Color3.fromRGB(248, 212, 182),
				Legs = Color3.fromRGB(248, 212, 182),
			},
			ShirtId = 5847097002,
			PantsId = 5847098261,
			Accessories = {
				Hair = "14777992630",
				Face = "13613434810",
			},
		},
		KyuubiChakra = {
			Id = "KyuubiChakra",
			DisplayName = "Chakra da Raposa (1 Cauda)",
			Colors = {
				Head = Color3.fromRGB(248, 206, 178),
				Torso = Color3.fromRGB(248, 206, 178),
				Arms = Color3.fromRGB(248, 206, 178),
				Legs = Color3.fromRGB(248, 206, 178),
			},
			ShirtId = 9897118651,
			PantsId = 9897469286,
			Accessories = {
				Hair = "14777992630",
				Face = "13613434810",
			},
		},
	},
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	Utility = {
		Id = "UtilityKunai",
		Name = "Kunai",
		Cooldown = 15,
		Damage = 5,
		GuardBreak = false,
		Description = "Arremessa uma kunai em movimento com mira automática sob o mouse; causa 5 de dano à distância e interrompe habilidades canalizadas.",
	},
	BaseSkills = {
		{
			Id = "UzumakiBarrage",
			Name = "Combo Uzumaki",
			Cooldown = 8,
			Damage = 24,
			GuardBreak = false,
			Description = "Arranca em velocidade e corre na direção do alvo; ao alcançá-lo, invoca 4 clones cercando a luta, soca-o para 3 clones chutarem ao alto, usa o 4º como impulso e finaliza esmagando o inimigo no chão.",
		},
		{
			Id = "CloneRush",
			Name = "Multi Clones das Sombras",
			Cooldown = 9,
			Damage = 22,
			GuardBreak = false,
			Description = "Mirando em um alvo, invoca 3 clones em fumaça que o perseguem e atacam. Segurando defesa (F), invoca os 3 clones à frente em barreira defensiva protegendo o Naruto.",
		},
		{
			Id = "Rasengan",
			Name = "Rasengan",
			Cooldown = 11,
			Damage = 30,
			GuardBreak = true,
			Description = "Invoca um clone que molda uma esfera espiral de chakra azul em sua mão; ganhe +30% de velocidade por 5s e acerte o alvo para arremessá-lo girando contra obstáculos e paredes.",
		},
		{
			Id = "FuumaShuriken",
			Name = "Shuriken Vento Demoníaco",
			Cooldown = 14,
			Damage = 20,
			GuardBreak = false,
			Holdable = true,
			Description = "Toque 4 para invocar e lançar uma Fūma Shuriken bloqueável em cortina de fumaça. Segure 4 para se transformar na shuriken enquanto um clone anda como isca; acerte para destransformar com chute quebra-defesa ou arremesse uma kunai ao passar perto.",
		},
	},
}

return Naruto
