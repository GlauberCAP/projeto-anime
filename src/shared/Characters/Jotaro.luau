--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type SkinConfig = Natsu.SkinConfig
export type CharacterConfig = Natsu.CharacterConfig

local Jotaro: CharacterConfig = {
	Id = "Jotaro",
	DisplayName = "Jotaro Kujo",
	Anime = "JoJo Parte 3",
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(168, 92, 255),
	VFXStyle = "StandViolet",
	AttackSoundStyle = "Punch",
	DefaultElement = "Energy",
	AwakeningName = "Star Platinum: The World",
	AnimationPack = "JotaroStyle",
	Skins = {
		Default = {
			Id = "Default",
			DisplayName = "Parte 3 (Preto Clássico)",
			Colors = {
				Head = Color3.fromRGB(246, 206, 178),
				Torso = Color3.fromRGB(26, 28, 36),
				Arms = Color3.fromRGB(26, 28, 36),
				Legs = Color3.fromRGB(22, 24, 32),
			},
		},
		MangaBlue = {
			Id = "MangaBlue",
			DisplayName = "Parte 3 (Sobretudo Azul)",
			Colors = {
				Head = Color3.fromRGB(246, 206, 178),
				Torso = Color3.fromRGB(28, 52, 98),
				Arms = Color3.fromRGB(28, 52, 98),
				Legs = Color3.fromRGB(24, 42, 82),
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
			Id = "StarFinger",
			Name = "Star Finger",
			Cooldown = 7,
			Damage = 22,
			GuardBreak = false,
			Description = "Invoca Star Platinum à frente para estender os dedos em velocidade extrema e perfurar o alvo à distância.",
		},
		{
			Id = "StarBreaker",
			Name = "Star Breaker",
			Cooldown = 10,
			Damage = 30,
			GuardBreak = true,
			Description = "Star Platinum concentra energia violeta e desfere um golpe esmagador capaz de estilhaçar defesas e o solo.",
		},
		{
			Id = "OraBarrage",
			Name = "Ora Ora Ora",
			Cooldown = 11,
			Damage = 30,
			GuardBreak = false,
			Description = "Star Platinum surge adiante liberando uma enxurrada furiosa de socos que termina com um gancho devastador.",
		},
		{
			Id = "StarInhale",
			Name = "Inalar",
			Cooldown = 12,
			Damage = 14,
			GuardBreak = false,
			Description = "Star Platinum suga o ar com força descomunal, puxando todos os inimigos dentro do cone de vácuo para perto de Jotaro.",
		},
	},
}

return Jotaro
