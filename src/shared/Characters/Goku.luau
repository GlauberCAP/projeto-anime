--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type SkinConfig = Natsu.SkinConfig
export type CharacterConfig = Natsu.CharacterConfig

local Goku: CharacterConfig = {
	Id = "Goku",
	DisplayName = "Son Goku",
	Anime = "Dragon Ball Z",
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(255, 145, 35),
	VFXStyle = "SaiyanKi",
	AttackSoundStyle = "Punch",
	DefaultElement = "Energy",
	AwakeningName = "Kaioken x4",
	AnimationPack = "GokuStyle",
	Skins = {
		Default = {
			Id = "Default",
			DisplayName = "Gi Tartaruga (Saga Saiyajin)",
			Colors = {
				Head = Color3.fromRGB(238, 206, 208),
				Torso = Color3.fromRGB(238, 206, 208),
				Arms = Color3.fromRGB(238, 206, 208),
				Legs = Color3.fromRGB(238, 206, 208),
			},
			ShirtId = 16304387227,
			PantsId = 16304309783,
			Accessories = {
				Hair = "14144052869",
				Face = "104648325235553",
			},
		},
		BattleDamaged = {
			Id = "BattleDamaged",
			DisplayName = "Batalha Contra Vegeta",
			Colors = {
				Head = Color3.fromRGB(238, 206, 208),
				Torso = Color3.fromRGB(238, 206, 208),
				Arms = Color3.fromRGB(238, 206, 208),
				Legs = Color3.fromRGB(238, 206, 208),
			},
			ShirtId = 16185207807,
			PantsId = 16304309783,
			Accessories = {
				Hair = "14144052869",
				Face = "115796463340971",
			},
		},
		Kaioken = {
			Id = "Kaioken",
			DisplayName = "Kaioken x3",
			Colors = {
				Head = Color3.fromRGB(246, 198, 200),
				Torso = Color3.fromRGB(246, 198, 200),
				Arms = Color3.fromRGB(246, 198, 200),
				Legs = Color3.fromRGB(246, 198, 200),
			},
			ShirtId = 16185207807,
			PantsId = 16304309783,
			Accessories = {
				Hair = "14144052869",
				Face = "115796463340971",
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
			Id = "KiBarrage",
			Name = "Rajada de Ki",
			Cooldown = 7,
			Damage = 20,
			GuardBreak = false,
			Description = "Dispara 4 esferas velozes de Ki em sequência à distância contra o oponente.",
		},
		{
			Id = "KaiokenAssault",
			Name = "Kaioken x3",
			Cooldown = 10,
			Damage = 28,
			GuardBreak = false,
			Description = "Envolve o corpo na aura carmesim do Kaioken e dispara numa blitz veloz com sequência devastadora de golpes.",
		},
		{
			Id = "Kamehameha",
			Name = "Kamehameha",
			Cooldown = 12,
			Damage = 34,
			GuardBreak = true,
			Description = "Concentra Ki nas mãos na cintura e dispara um feixe azul colossal que atravessa e quebra defesas.",
		},
		{
			Id = "SpiritBomb",
			Name = "Genki Dama",
			Cooldown = 16,
			Damage = 42,
			GuardBreak = true,
			Description = "Reúne energia pura acima da cabeça e arremessa uma esfera gigante que detona em onda de choque e quebra defesas.",
		},
	},
}

return Goku
