--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type SkinConfig = Natsu.SkinConfig
export type CharacterConfig = Natsu.CharacterConfig

local Jotaro: CharacterConfig = {
	Id = "Jotaro",
	DisplayName = "Jotaro Kujo",
	Anime = "JoJo Parte 3",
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
	Skins = {
		Default = {
			Id = "Default",
			DisplayName = "Parte 3 (Preto Clássico)",
			Colors = {
				Head = Color3.fromRGB(246, 212, 184),
				Torso = Color3.fromRGB(246, 212, 184),
				Arms = Color3.fromRGB(246, 212, 184),
				Legs = Color3.fromRGB(246, 212, 184),
			},
			ShirtId = 103072741376725,
			PantsId = 95486060480749,
			HatOffset = Vector3.new(0, -0.26, -0.04),
			Accessories = {
				Hat = "79191432423000",
				Face = "138301754106377",
				Back = "81223641005928",
			},
		},
		MangaBlue = {
			Id = "MangaBlue",
			DisplayName = "Parte 3 (Sobretudo Azul)",
			Colors = {
				Head = Color3.fromRGB(242, 198, 141),
				Torso = Color3.fromRGB(242, 198, 141),
				Arms = Color3.fromRGB(242, 198, 141),
				Legs = Color3.fromRGB(242, 198, 141),
			},
			ShirtId = 18478404939,
			PantsId = 18507629034,
			HatOffset = Vector3.new(0, -0.24, -0.04),
			Accessories = {
				Hat = "100843927503332",
				Face = "138883278134333",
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
