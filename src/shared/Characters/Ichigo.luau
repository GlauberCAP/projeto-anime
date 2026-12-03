--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type SkinConfig = Natsu.SkinConfig
export type CharacterConfig = Natsu.CharacterConfig

local Ichigo: CharacterConfig = {
	Id = "Ichigo",
	DisplayName = "Ichigo Kurosaki",
	Anime = "Bleach",
	Classifications = {
		Anime = "Bleach",
		FightingStyle = "Sword",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(65, 190, 255),
	VFXStyle = "Reiatsu",
	AttackSoundStyle = "Slash",
	DefaultElement = "Energy",
	AwakeningName = "Bankai: Tensa Zangetsu",
	AnimationPack = "IchigoStyle",
	Skins = {
		Default = {
			Id = "Default",
			DisplayName = "Clássico (Início do Anime)",
			Colors = {
				Head = Color3.fromRGB(246, 212, 184),
				Torso = Color3.fromRGB(246, 212, 184),
				Arms = Color3.fromRGB(246, 212, 184),
				Legs = Color3.fromRGB(246, 212, 184),
			},
			ShirtId = 4783721611,
			PantsId = 4783732008,
			HairOffset = Vector3.new(0, -0.17, -0.02),
			Layered = {
				{ Id = 136649152321240, Type = "Pants", Order = 1, Puffiness = 0.35 },
				{ Id = 11642622831, Type = "Jacket", Order = 2, Puffiness = 0.42 },
			},
			Accessories = {
				Hair = "138003129985820",
				Face = "18641219275",
				Back = "101199925732103",
			},
		},
		SoulSociety = {
			Id = "SoulSociety",
			DisplayName = "Soul Society (Ataduras)",
			Colors = {
				Head = Color3.fromRGB(246, 212, 184),
				Torso = Color3.fromRGB(246, 212, 184),
				Arms = Color3.fromRGB(246, 212, 184),
				Legs = Color3.fromRGB(246, 212, 184),
			},
			ShirtId = 10762429214,
			PantsId = 4783732008,
			HairOffset = Vector3.new(0, -0.17, -0.02),
			Layered = {
				{ Id = 136649152321240, Type = "Pants", Order = 1, Puffiness = 0.35 },
			},
			Accessories = {
				Hair = "138003129985820",
				Face = "18641219275",
				Back = "101199925732103",
			},
		},
		Bankai = {
			Id = "Bankai",
			DisplayName = "Bankai (Tensa Zangetsu)",
			Colors = {
				Head = Color3.fromRGB(246, 212, 184),
				Torso = Color3.fromRGB(246, 212, 184),
				Arms = Color3.fromRGB(246, 212, 184),
				Legs = Color3.fromRGB(246, 212, 184),
			},
			ShirtId = 15798340808,
			PantsId = 121353820196064,
			HairOffset = Vector3.new(0, -0.17, -0.02),
			Layered = {
				{ Id = 136649152321240, Type = "Pants", Order = 1, Puffiness = 0.35 },
			},
			Accessories = {
				Hair = "138003129985820",
				Face = "18641219275",
				Back = "95508587919689",
			},
		},
		HollowMask = {
			Id = "HollowMask",
			DisplayName = "Máscara Hollow",
			Colors = {
				Head = Color3.fromRGB(246, 212, 184),
				Torso = Color3.fromRGB(246, 212, 184),
				Arms = Color3.fromRGB(246, 212, 184),
				Legs = Color3.fromRGB(246, 212, 184),
			},
			ShirtId = 4783721611,
			PantsId = 4783732008,
			Layered = {
				{ Id = 136649152321240, Type = "Pants", Order = 1, Puffiness = 0.35 },
				{ Id = 11642622831, Type = "Jacket", Order = 2, Puffiness = 0.42 },
			},
			Accessories = {
				-- 139669946803055 já integra a máscara Hollow com o cabelo laranja do Ichigo
				Face = "139669946803055",
				Back = "101199925732103",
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
			Id = "ShunpoStrike",
			Name = "Passo Relâmpago (Shunpo)",
			Cooldown = 7,
			Damage = 20,
			GuardBreak = false,
			Description = "Avança em alta velocidade com Shunpo deixando pós-imagem e aplicando corte rápido de Zangetsu.",
		},
		{
			Id = "GetsugaTensho",
			Name = "Getsuga Tensho",
			Cooldown = 9,
			Damage = 26,
			GuardBreak = true,
			Description = "Concentra Reiatsu na Zangetsu e dispara uma crescente cortante massiva com fio fino à frente e dorso espesso.",
		},
		{
			Id = "GetsugaGround",
			Name = "Getsuga: Impacto Terrestre",
			Cooldown = 11,
			Damage = 30,
			GuardBreak = true,
			Description = "Crava a Zangetsu no chão à frente fazendo a lâmina brilhar em azul e explodindo tudo ao redor em Reiatsu.",
		},
		{
			Id = "ShunpoOrbit",
			Name = "Cerco Relâmpago (Shunpo)",
			Cooldown = 14,
			Damage = 0,
			GuardBreak = false,
			Description = "Circula o alvo mirado com Shunpos ultrarrápidos deixando pós-imagens por 1,5s. Permite usar 1 skill (2 mira automático) ou recuar com Shunpo no Q.",
		},
	},
}

return Ichigo
