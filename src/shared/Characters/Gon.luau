--!strict

local Natsu = require(script.Parent:WaitForChild("Natsu"))

export type SkillInfo = Natsu.SkillInfo
export type SkinConfig = Natsu.SkinConfig
export type CharacterConfig = Natsu.CharacterConfig

local Gon: CharacterConfig = {
	Id = "Gon",
	DisplayName = "Gon Freecss",
	Anime = "Hunter x Hunter",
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
				Head = Color3.fromRGB(246, 206, 178),
				Torso = Color3.fromRGB(28, 128, 66),
				Arms = Color3.fromRGB(246, 206, 178),
				Legs = Color3.fromRGB(246, 206, 178),
			},
		},
		NenSurge = {
			Id = "NenSurge",
			DisplayName = "Nen Desperto (Dourado)",
			Colors = {
				Head = Color3.fromRGB(252, 212, 180),
				Torso = Color3.fromRGB(22, 102, 54),
				Arms = Color3.fromRGB(252, 212, 180),
				Legs = Color3.fromRGB(252, 212, 180),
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
