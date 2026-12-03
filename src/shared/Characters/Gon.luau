--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type SkinConfig = Natsu.SkinConfig
export type CharacterConfig = Natsu.CharacterConfig

local Gon: CharacterConfig = {
	Id = "Gon",
	DisplayName = "Gon Freecss",
	Anime = "Hunter x Hunter",
	Classifications = {
		Anime = "HunterXHunter",
		FightingStyle = "Fists",
	},
	MaxHealth = 100,
	AccentColor = Color3.fromRGB(255, 196, 48),
	VFXStyle = "NenAmber",
	AttackSoundStyle = "Punch",
	DefaultElement = "Energy",
	AwakeningName = "Ren Máximo",
	AnimationPack = "GonStyle",
	Skins = {
		Default = {
			Id = "Default",
			DisplayName = "Caçador Clássico",
			Colors = {
				Head = Color3.fromRGB(246, 212, 184),
				Torso = Color3.fromRGB(246, 212, 184),
				Arms = Color3.fromRGB(246, 212, 184),
				Legs = Color3.fromRGB(246, 212, 184),
			},
			ShirtId = 106790680321858,
			PantsId = 77223624272542,
			Accessories = {
				Hair = "92336023985896",
				Face = "75794912611693",
			},
		},
		NenSurge = {
			Id = "NenSurge",
			DisplayName = "Nen Desperto (Dourado)",
			Colors = {
				Head = Color3.fromRGB(246, 212, 184),
				Torso = Color3.fromRGB(246, 212, 184),
				Arms = Color3.fromRGB(246, 212, 184),
				Legs = Color3.fromRGB(246, 212, 184),
			},
			ShirtId = 14555745718,
			PantsId = 14555749568,
			Accessories = {
				Hair = "107648915656382",
				Face = "138959457464660",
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
			Id = "JajankenRock",
			Name = "Jajanken: Pedra",
			Cooldown = 9,
			Damage = 32,
			GuardBreak = true,
			Description = "Concentra Nen dourado explosivo no punho direito e avança com um soco devastador que quebra defesas.",
		},
		{
			Id = "JajankenPaper",
			Name = "Jajanken: Papel",
			Cooldown = 8,
			Damage = 24,
			GuardBreak = false,
			Description = "Emite uma esfera concentrada de Nen com a palma aberta, disparando-a como projétil explosivo à distância.",
		},
		{
			Id = "JajankenScissors",
			Name = "Jajanken: Tesoura",
			Cooldown = 9,
			Damage = 26,
			GuardBreak = false,
			Description = "Transforma a aura em uma lâmina longa de Nen dourado nos dedos e corta em arco largo à sua frente.",
		},
		{
			Id = "FloorFlip",
			Name = "Erguer o Piso",
			Cooldown = 13,
			Damage = 34,
			GuardBreak = true,
			Description = "Crava as mãos sob o chão e arranca placas enormes da arena, lançando estilhaços que quebram defesas e arremessam ao alto.",
		},
	},
}

return Gon
