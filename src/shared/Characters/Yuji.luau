--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type SkinConfig = Natsu.SkinConfig
export type CharacterConfig = Natsu.CharacterConfig

local Yuji: CharacterConfig = {
	Id = "Yuji",
	DisplayName = "Yuji Itadori",
	Anime = "Jujutsu Kaisen",
	Classifications = {
		Anime = "JujutsuKaisen",
		FightingStyle = "Fists",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(55, 195, 255),
	VFXStyle = "CursedEnergy",
	AttackSoundStyle = "Punch",
	DefaultElement = "None",
	AwakeningName = "Zona do Fulgor Negro",
	AnimationPack = "YujiStyle",
	Skins = {
		Default = {
			Id = "Default",
			DisplayName = "Uniforme Jujutsu",
			Colors = {
				Head = Color3.fromRGB(245, 206, 178),
				Torso = Color3.fromRGB(245, 206, 178),
				Arms = Color3.fromRGB(245, 206, 178),
				Legs = Color3.fromRGB(245, 206, 178),
			},
			ShirtId = 14608526616,
			PantsId = 14617716776,
			Accessories = {
				Hair = "15368796198",
				Face = "14390768974",
				Neck = "15162421315",
				Front = "15571345938",
			},
		},
		Shibuya = {
			Id = "Shibuya",
			DisplayName = "Incidente de Shibuya",
			Colors = {
				Head = Color3.fromRGB(242, 198, 170),
				Torso = Color3.fromRGB(242, 198, 170),
				Arms = Color3.fromRGB(242, 198, 170),
				Legs = Color3.fromRGB(242, 198, 170),
			},
			ShirtId = 16793378756,
			PantsId = 16800583691,
			Accessories = {
				Hair = "15738984489",
				Face = "106504281137082",
				Neck = "15162799721",
			},
		},
		SukunaVessel = {
			Id = "SukunaVessel",
			DisplayName = "Receptáculo (Sukuna)",
			Colors = {
				Head = Color3.fromRGB(238, 195, 170),
				Torso = Color3.fromRGB(238, 195, 170),
				Arms = Color3.fromRGB(238, 195, 170),
				Legs = Color3.fromRGB(238, 195, 170),
			},
			ShirtId = 16843128292,
			PantsId = 16843137334,
			Accessories = {
				Hair = "15372678418",
				Face = "121591127655421",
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
			Id = "DivergentFist",
			Name = "Punho Divergente",
			Cooldown = 8,
			Damage = 24,
			GuardBreak = false,
			Description = "Avança com soco de Energia Amaldiçoada e eco atrasado. Aperte [1] ou [M1] no instante exato antes do eco para ativar Fulgor Negro (2x dano).",
		},
		{
			Id = "ManjiKick",
			Name = "Chute Manji",
			Cooldown = 10,
			Damage = 26,
			GuardBreak = true,
			Description = "Chute acrobático giratório que quebra defesas. Na Corrida [4], vira uma voadora frontal com os dois pés (10% Fulgor Negro).",
		},
		{
			Id = "CursedRush",
			Name = "Investida Brutal",
			Cooldown = 12,
			Damage = 34,
			GuardBreak = false,
			Description = "Combo fluido de 3 socos pesados em curta distância, com 10% de chance por golpe de ativar Fulgor Negro (2x dano).",
		},
		{
			Id = "CursedSprint",
			Name = "Arrancada Amaldiçoada",
			Cooldown = 12,
			Damage = 26,
			GuardBreak = false,
			Description = "Corre automaticamente para frente (2x vel.). [M1] dá dash-soco (15% Fulgor Negro); [1] Punho Divergente (10%); [2] Voadora Manji (10%).",
		},
	},
}

return Yuji
