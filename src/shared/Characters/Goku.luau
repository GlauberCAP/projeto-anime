--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type SkinConfig = Natsu.SkinConfig
export type CharacterConfig = Natsu.CharacterConfig

local Goku: CharacterConfig = {
	Id = "Goku",
	DisplayName = "Son Goku",
	Anime = "Dragon Ball Z",
	Classifications = {
		Anime = "DragonBall",
		FightingStyle = "Fists",
	},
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
				Head = Color3.fromRGB(232, 194, 162),
				Torso = Color3.fromRGB(232, 194, 162),
				Arms = Color3.fromRGB(232, 194, 162),
				Legs = Color3.fromRGB(232, 194, 162),
			},
			ShirtId = 16304387227,
			PantsId = 16304309783,
			Accessories = {
				Hair = "14144052869",
				Face = "133112210640453",
			},
		},
		BattleDamaged = {
			Id = "BattleDamaged",
			DisplayName = "Batalha Contra Vegeta",
			Colors = {
				Head = Color3.fromRGB(238, 196, 160),
				Torso = Color3.fromRGB(238, 196, 160),
				Arms = Color3.fromRGB(238, 196, 160),
				Legs = Color3.fromRGB(238, 196, 160),
			},
			ShirtId = 16185207807,
			PantsId = 16304309783,
			Accessories = {
				Hair = "14144052869",
				Face = "137735854569521",
			},
		},
		Kaioken = {
			Id = "Kaioken",
			DisplayName = "Kaioken x3",
			Colors = {
				Head = Color3.fromRGB(242, 188, 158),
				Torso = Color3.fromRGB(242, 188, 158),
				Arms = Color3.fromRGB(242, 188, 158),
				Legs = Color3.fromRGB(242, 188, 158),
			},
			ShirtId = 16185207807,
			PantsId = 16304309783,
			Accessories = {
				Hair = "14144052869",
				Face = "137735854569521",
			},
		},
	},
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	Utility = {
		Id = "KiBlast",
		Name = "Ki Blast",
		Cooldown = 15,
		Damage = 5,
		GuardBreak = false,
		Holdable = true,
		MaxHoldDuration = 1.25,
		MaxCharges = 5,
		Description = "5 cargas individuais (15s cada) com mira automática: toque para disparar rajadas rápidas de Ki em movimento (5 de dano, bloqueável) ou segure e solte para lançar uma esfera maior e lenta (10 de dano, quebra defesa).",
	},
	BaseSkills = {
		{
			Id = "MeteorFlurry",
			Name = "Combo Meteoro",
			Cooldown = 8,
			Damage = 34,
			GuardBreak = false,
			Description = "Avança desferindo uma enxurrada contínua de socos e chutes por ~3s que mantém o inimigo preso no ritmo do combo.",
		},
		{
			Id = "KaiokenAssault",
			Name = "Ataque Kaioken",
			Cooldown = 12,
			Damage = 28,
			GuardBreak = false,
			Description = "Voa até o alvo na mira do mouse, arremessa para cima, segura com uma mão e lança. Segure [2] ao fim para ativar Forma Kaioken (10s: 2x dano + dreno de vida + exaustão).",
		},
		{
			Id = "Kamehameha",
			Name = "Kamehameha",
			Cooldown = 12,
			Damage = 48,
			Holdable = true,
			GuardBreak = true,
			Description = "Segure [3] até 3s para carregar potência e largura máxima; disparo contínuo dura sempre 2s e quebra defesas.",
		},
		{
			Id = "SuperSpeedDodge",
			Name = "Velocidade Máxima",
			Cooldown = 14,
			Damage = 0,
			GuardBreak = false,
			Description = "Por 5s desvia automaticamente de socos e projéteis atravessando-o (golpes em área ainda acertam). Aperte [4] novamente para teleportar atrás do inimigo mirado.",
		},
	},
}

return Goku
