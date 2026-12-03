--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type SkinConfig = Natsu.SkinConfig
export type CharacterConfig = Natsu.CharacterConfig

local Asta: CharacterConfig = {
	Id = "Asta",
	DisplayName = "Asta",
	Anime = "Black Clover",
	Classifications = {
		Anime = "BlackClover",
		FightingStyle = "Sword",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(220, 38, 62),
	VFXStyle = "AntiMagic",
	AttackSoundStyle = "Slash",
	DefaultElement = "AntiMagic",
	AwakeningName = "União Demoníaca",
	AnimationPack = "AstaStyle",
	Skins = {
		Default = {
			Id = "Default",
			DisplayName = "Touros Negros (Clássico)",
			Colors = {
				Head = Color3.fromRGB(246, 210, 182),
				Torso = Color3.fromRGB(246, 210, 182),
				Arms = Color3.fromRGB(246, 210, 182),
				Legs = Color3.fromRGB(246, 210, 182),
			},
			ShirtId = 5183643507,
			PantsId = 5183635811,
			Accessories = {
				Hat = "97884358620098",
				Hair = "102270373130916",
				Face = "18956125465",
				Shoulders = "18955955541",
				Waist = "18956037797",
			},
		},
		Timeskip = {
			Id = "Timeskip",
			DisplayName = "Pós-Timeskip (Reino Heart)",
			Colors = {
				Head = Color3.fromRGB(247, 222, 196),
				Torso = Color3.fromRGB(247, 222, 196),
				Arms = Color3.fromRGB(247, 222, 196),
				Legs = Color3.fromRGB(247, 222, 196),
			},
			ShirtId = 4683997938,
			PantsId = 130071828580164,
			Accessories = {
				-- 84077589402150 é AssetType 8 (Hat), por isso deve ficar em Hat e nunca em Hair
				Hat = "84077589402150",
				Face = "126874114164516",
				Back = "18955936707",
				Waist = "18956037797",
			},
		},
		DevilUnion = {
			Id = "DevilUnion",
			DisplayName = "União Demoníaca",
			Colors = {
				Head = Color3.fromRGB(240, 206, 184),
				Torso = Color3.fromRGB(22, 22, 28),
				Arms = Color3.fromRGB(22, 22, 28),
				Legs = Color3.fromRGB(22, 22, 28),
			},
			ShirtId = 109764333994813,
			PantsId = 139657112506939,
			Accessories = {
				Hat = "133761349687846",
				Hair = "95545396888625",
				Face = "18956131289",
				Shoulders = "137491051560942,105563677763377",
				Front = "123833707684079",
				Back = "129881582463350",
				Waist = "76919689466096",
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
			Id = "BlackHurricane",
			Name = "Furacão Negro",
			Cooldown = 9,
			Damage = 24,
			GuardBreak = false,
			Description = "Avança girando em alta velocidade com a Danma liberando um ciclone de Antimagia ao redor (4 golpes).",
		},
		{
			Id = "BlackSlash",
			Name = "Corte de Antimagia",
			Cooldown = 8,
			Damage = 22,
			GuardBreak = true,
			Description = "Desfere uma onda crescente gigante de Antimagia à distância que atravessa e quebra defesas.",
		},
		{
			Id = "BlackMeteorite",
			Name = "Meteoro Negro",
			Cooldown = 11,
			Damage = 28,
			GuardBreak = false,
			Description = "Dispara como um cometa negro-carmesim perfurando o inimigo com impacto explosivo de Antimagia.",
		},
		{
			Id = "AntiMagicDeflect",
			Name = "Defesa Antimagia",
			Cooldown = 11,
			Damage = 0,
			Holdable = true,
			GuardBreak = false,
			Description = "Segura a espada à frente por até 5s: rebate projéteis mágicos ou de energia ao lançador sem sofrer dano e reduz projéteis físicos (não bloqueia corpo a corpo).",
		},
	},
}

return Asta
