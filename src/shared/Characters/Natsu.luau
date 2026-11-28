--!strict

export type SkillInfo = {
	Id: string,
	Name: string,
	Cooldown: number,
	Damage: number,
	GuardBreak: boolean,
	Description: string,
}

export type CharacterAnimations = {
	M1: { string },
	Block: string,
	Dash: string,
}

export type CharacterConfig = {
	Id: string,
	DisplayName: string,
	Anime: string,
	MaxHealth: number,
	AwakeningName: string,
	AnimationPack: string,
	Animations: CharacterAnimations,
	BaseSkills: { SkillInfo },
}

local Natsu: CharacterConfig = {
	Id = "Natsu",
	DisplayName = "Natsu Dragneel",
	Anime = "Fairy Tail",
	MaxHealth = 100,
	AwakeningName = "Dragon Force",
	AnimationPack = "BrawlerBase",
	-- Cole IDs do Animation Editor / Moon Animator aqui (ex: "rbxassetid://123456") para substituir as animações procedurais
	Animations = {
		M1 = { "", "", "", "", "" },
		Block = "",
		Dash = "",
	},
	BaseSkills = {
		{
			Id = "IronFist",
			Name = "Punho de Ferro do Dragão de Fogo",
			Cooldown = 8,
			Damage = 18,
			GuardBreak = false,
			Description = "Avança envolto em chamas e desfere um soco flamejante.",
		},
		{
			Id = "Roar",
			Name = "Rugido do Dragão de Fogo",
			Cooldown = 12,
			Damage = 24,
			GuardBreak = true,
			Description = "Dispara uma rajada contínua de fogo pela boca, quebrando defesas.",
		},
		{
			Id = "WingAttack",
			Name = "Ataque das Asas do Dragão de Fogo",
			Cooldown = 10,
			Damage = 16,
			GuardBreak = false,
			Description = "Cria duas asas de fogo que golpeiam e lançam inimigos próximos.",
		},
		{
			Id = "Talon",
			Name = "Garra do Dragão de Fogo",
			Cooldown = 9,
			Damage = 15,
			GuardBreak = false,
			Description = "Salta e aplica um chute flamejante giratório com knockback.",
		},
	},
}

return Natsu
