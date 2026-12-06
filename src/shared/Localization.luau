--!strict

-- Central localization module (English-only).
-- Shared across Server and Client so all UI, tooltips, skills, quests, mastery tiers,
-- status effects, toasts, and combat popups stay 100% consistent in English.

export type Language = "en" | "pt"

type LangPair = {
	en: string,
	pt: string,
}

type SkillLangPair = {
	Name: LangPair,
	Description: LangPair,
}

local Localization = {}

Localization.DefaultLanguage = "en" :: Language
local currentLanguage: Language = "en"

function Localization.Normalize(_raw: any): Language
	return "en"
end

function Localization.GetLanguage(): Language
	return "en"
end

function Localization.SetLanguage(_lang: any): Language
	currentLanguage = "en"
	return "en"
end

function Localization.ToggleLanguage(): Language
	currentLanguage = "en"
	return "en"
end

function Localization.GetPlayerLanguage(_player: any): Language
	return "en"
end

local function pick(pair: LangPair?, _lang: Language?, fallback: string?): string
	if pair then
		return pair.en
	end
	return fallback or ""
end

local UI_STRINGS: { [string]: LangPair } = {
	-- Top-left dock & Popovers
	Top_MasteryBtn = { en = "[J] Mastery", pt = "[J] Maestria" },
	Settings_Title = { en = "Settings", pt = "Configurações" },
	Settings_Language = { en = "Language", pt = "Idioma" },
	Settings_LangValue = { en = "English", pt = "Português" },
	Settings_Sprint = { en = "Sprint (Shift)", pt = "Correr (Shift)" },
	Settings_SprintToggle = { en = "Toggle", pt = "Alternar" },
	Settings_SprintHold = { en = "Hold", pt = "Segurar" },
	Settings_ShiftLock = { en = "ShiftLock (C)", pt = "ShiftLock (C)" },
	Settings_DamageNumbers = { en = "Damage Numbers", pt = "Números de Dano" },
	Settings_ShowControls = { en = "Show Controls", pt = "Mostrar Controles" },
	Settings_NoCooldown = { en = "No Cooldown", pt = "Sem Cooldown" },
	Settings_ShowHitboxes = { en = "Show Hitboxes", pt = "Ver Hitboxes" },
	Settings_PerformanceMode = { en = "Low VFX (FPS+)", pt = "Modo Leve (FPS+)" },
	Settings_On = { en = "ON", pt = "ON" },
	Settings_Off = { en = "OFF", pt = "OFF" },
	Settings_ServerHeader = { en = "Server Mode", pt = "Modo de Servidor" },
	Settings_ModePublicBadge = { en = "PUBLIC ARENA", pt = "ARENA PÚBLICA" },
	Settings_ModeTrainingBadge = { en = "TRAINING (SOLO)", pt = "TREINAMENTO (SOLO)" },
	Settings_EnterTrainingBtn = { en = "Enter Training Mode (1P)", pt = "Ir ao Modo Treinamento (1P)" },
	Settings_ReturnPublicBtn = { en = "Return to Public Server", pt = "Voltar ao Servidor Público" },
	Settings_TeleportingBtn = { en = "Connecting...", pt = "Conectando..." },

	-- Server teleport toasts
	Toast_TrainingTeleportTitle = { en = "TRAINING GROUNDS", pt = "MODO TREINAMENTO" },
	Toast_TrainingTeleportSub = { en = "Creating isolated 1-player server...", pt = "Criando servidor isolado de 1 jogador..." },
	Toast_PublicTeleportTitle = { en = "PUBLIC ARENA", pt = "ARENA PÚBLICA" },
	Toast_PublicTeleportSub = { en = "Joining public server...", pt = "Entrando em servidor público..." },
	Toast_TeleportErrorSub = { en = "Teleport unavailable right now. Try again shortly.", pt = "Teleporte indisponível no momento." },
	Toast_StudioTrainingSub = { en = "Studio Preview: Training options unlocked!", pt = "Preview Studio: Opções de treino liberadas!" },
	Toast_StudioPublicSub = { en = "Studio Preview: Public server restrictions active!", pt = "Preview Studio: Restrições públicas ativas!" },

	-- Test NPC spawner inside Settings
	Npc_Header = { en = "Test NPC (Repeat Skill)", pt = "NPC de Teste (Repetir Skill)" },
	Npc_NoSkills = { en = "No skills", pt = "Sem skills" },
	Npc_SpawnBtn = { en = "Summon NPC", pt = "Summonar NPC" },
	Npc_ClearBtn = { en = "Clear NPCs", pt = "Limpar NPCs" },
	Npc_ClearedBtn = { en = "Cleared!", pt = "Limpos!" },
	Npc_AwakenedTag = { en = "Awk", pt = "Desp" },

	-- Skill tooltips
	Tip_Damage = { en = "Damage %d", pt = "Dano %d" },
	Tip_Cooldown = { en = "Cooldown %s", pt = "Recarga %s" },
	Tip_Charges = { en = "%d Charges", pt = "%d Cargas" },
	Tip_GuardBreak = { en = "Guard Break", pt = "Quebra Defesa" },
	Tip_Holdable = { en = "Hold", pt = "Segurar" },
	Slot_UsePrefix = { en = "[USE] %s", pt = "[USAR] %s" },

	-- Bottom HUD, Controls, Vitals & Mobility
	Controls_Hint = {
		en = "M1 Attack  •  F Block/Parry  •  Q Dash/Evasive  •  G Awaken  •  J Mastery  •  2x Space Jump/Wall-Hop",
		pt = "M1 Golpe  •  F Block/Parry  •  Q Dash/Evasiva  •  G Despertar  •  J Maestria  •  2x Espaço Pulo/Wall-Hop",
	},
	Awaken_Fallback = { en = "Awakening", pt = "Despertar" },
	Awaken_Active = { en = "ACTIVE!", pt = "ATIVO!" },
	Awaken_Ready = { en = "READY!", pt = "PRONTO!" },
	Awaken_CutIn = { en = "★ AWAKENING: %s ★", pt = "★ DESPERTAR: %s ★" },
	Awaken_ReadyToastTitle = { en = "AWAKENING READY! [G]", pt = "DESPERTAR PRONTO! [G]" },
	Mob_DashReady = { en = "Dash [Q] • OK", pt = "Dash [Q] • OK" },
	Mob_DashCd = { en = "Dash %.1fs", pt = "Dash %.1fs" },
	Mob_EvasiveReady = { en = "Evasive • OK", pt = "Evasiva • OK" },
	Mob_EvasiveCd = { en = "Evasive %.1fs", pt = "Evasiva %.1fs" },
	Mob_ParryReady = { en = "Parry [F] • OK", pt = "Parry [F] • OK" },
	Mob_ParryCd = { en = "Parry %.1fs", pt = "Parry %.1fs" },

	-- Black Flash & Combo Counter
	BlackFlash_Prompt = {
		en = "BLACK FLASH — PRESS [1] OR [M1]",
		pt = "FULGOR NEGRO — APERTE [1] OU [M1]",
	},
	BlackFlash_CritArmed = {
		en = "BLACK FLASH CRITICAL!",
		pt = "FULGOR NEGRO CRÍTICO!",
	},
	Combo_OneHit = { en = "1 HIT", pt = "1 HIT" },
	Combo_MultiHits = { en = "%d HITS", pt = "%d HITS" },
	Combo_Damage = { en = "%d damage", pt = "%d de dano" },
	Combo_TrainingDPS = { en = "DPS %.1f  •  Best: %d HITS", pt = "DPS %.1f  •  Recorde: %d HITS" },

	-- Floating combat popups
	Popup_Crit = { en = "CRIT!", pt = "CRÍTICO!" },
	Popup_GuardBreak = { en = "GUARD BREAK!", pt = "QUEBRA!" },
	Popup_Evasive = { en = "EVASIVE", pt = "EVASIVA" },
	Popup_Parry = { en = "PARRY!", pt = "PARRY!" },
	Popup_Clash = { en = "CLASH!", pt = "CLASH!" },
	Popup_ClashMulti = { en = "CLASH x%d!", pt = "CLASH x%d!" },

	-- Character Select Menu
	CharMenu_TitleAll = { en = "Characters (%d)", pt = "Personagens (%d)" },
	CharMenu_TitleFiltered = { en = "Characters (%d/%d)", pt = "Personagens (%d/%d)" },
	CharMenu_AllFilter = { en = "All", pt = "Todos" },
	CharMenu_Empty = { en = "No characters match this filter.", pt = "Nenhum personagem nessa combinação." },
	CharMenu_ClearFilters = { en = "Clear filters", pt = "Limpar filtros" },
	CharMenu_MasteryShort = { en = "Mst. %d", pt = "Mst. %d" },
	CharMenu_PassivePrefix = { en = "Passive: %s", pt = "Passiva: %s" },
	CharMenu_MasteryVariantBtn = { en = "Mastery Variant (Mst. 10)", pt = "Variante Maestria (Mst. 10)" },
	CharMenu_MasteryVariantLocked = { en = "Mastery Variant • Unlock Mst. 10", pt = "Variante Maestria • Nv. 10" },

	-- Mastery & Quests Menu
	QuestMenu_Title = { en = "Mastery & Quests", pt = "Maestria & Missões" },
	QuestMenu_MasteryTag = { en = "Mastery %d • %s", pt = "Maestria %d • %s" },
	QuestMenu_SummaryTitle = { en = "%s  •  Mastery %d", pt = "%s  •  Maestria %d" },
	QuestMenu_DailyOne = { en = "1 day streak", pt = "1 dia seguido" },
	QuestMenu_DailyMany = { en = "%d day streak", pt = "%d dias seguidos" },
	QuestMenu_ActiveStats = { en = "%s  •  %d KOs  •  %d dmg", pt = "%s  •  %d abates  •  %d de dano" },
	QuestMenu_XPBar = { en = "%d / %d Mastery XP", pt = "%d / %d Maestria XP" },
	QuestMenu_RosterHeader = { en = "Character Mastery", pt = "Maestria por Personagem" },
	QuestMenu_RowLevel = { en = "Lv. %d • %s", pt = "Nv. %d • %s" },
	QuestMenu_DailyHeader = {
		en = "Daily Quests (+Mastery for active fighter)",
		pt = "Missões Diárias (+Maestria para o lutador ativo)",
	},
	QuestMenu_DefaultQuest = { en = "Daily Quest", pt = "Missão Diária" },
	QuestMenu_Completed = { en = "COMPLETED", pt = "CONCLUÍDA" },
	QuestMenu_Progress = { en = "%d/%d (+%d Mst.)", pt = "%d/%d (+%d Mst.)" },

	-- Progression Toasts & Kill Feed
	Toast_MasteryUpTitle = { en = "MASTERY LV. %d — %s", pt = "MAESTRIA Nv. %d — %s" },
	Toast_MasteryNewRank = { en = "New Rank: %s!", pt = "Nova Patente: %s!" },
	Toast_MasteryNextXP = { en = "Rank: %s  •  Next: %d XP", pt = "Patente: %s  •  Próx.: %d XP" },
	Toast_MasteryXPGain = { en = "+%d Mastery XP (%s)", pt = "+%d Maestria XP (%s)" },
	Toast_QuestDone = { en = "QUEST COMPLETE: %s", pt = "MISSÃO CONCLUÍDA: %s" },
	Toast_DailyBonus = { en = "DAILY BONUS (%d DAY STREAK!)", pt = "BÔNUS DIÁRIO (%d DIAS SEGUIDOS!)" },
	Toast_BountyClaimedTitle = { en = "BOUNTY CLAIMED!", pt = "RECOMPENSA COLETADA!" },
	Toast_BountyClaimedSub = {
		en = "%s (%dx) • 2x Mst. XP (+%d) • +25 Awakening",
		pt = "%s (%dx) • 2x XP Maestria (+%d) • +25 Despertar",
	},
	Bounty_HeadLabel = { en = "★ BOUNTY %dx", pt = "★ PROCURADO %dx" },
	KillFeed_Eliminated = { en = "ELIMINATED!", pt = "ELIMINADO!" },
	KillFeed_Streak = { en = "  •  %dx Streak!", pt = "  •  Sequência %dx!" },
	KillFeed_DefaultMove = { en = "Hit", pt = "Golpe" },

	-- Sharingan Toasts
	Sharingan_Title = { en = "SHARINGAN", pt = "SHARINGAN" },
	Sharingan_ActivatedTitle = { en = "SHARINGAN ACTIVATED", pt = "SHARINGAN ATIVADO" },
	Sharingan_ActivatedSub = {
		en = "30s • 5 Dodges • [R] Copy (1x)",
		pt = "30s • 5 Esquivas • [R] Copiar (1x)",
	},
	Sharingan_CopiedTitle = { en = "SHARINGAN COPIED!", pt = "SHARINGAN COPIOU!" },
	Sharingan_CopiedSub = {
		en = "%s • Press/hold [R] to cast (1x)",
		pt = "%s • Aperte/segure [R] para usar (1x)",
	},
	Sharingan_NoTarget = {
		en = "Aim at an enemy to copy their skill!",
		pt = "Mire em um inimigo para copiar sua habilidade!",
	},
	Sharingan_NoStored = {
		en = "No copied skill stored.",
		pt = "Nenhuma habilidade copiada armazenada.",
	},
	Sharingan_LimitReached = {
		en = "Limit reached: 1 copy and 1 cast per activation.",
		pt = "Limite atingido: 1 cópia e 1 uso por ativação.",
	},
	Sharingan_CannotCopyGeneric = {
		en = "Cannot copy %s",
		pt = "Não é possível copiar %s",
	},
	Sharingan_Reason_NoRecent = {
		en = "No recent skill to copy.",
		pt = "Nenhuma habilidade recente para copiar.",
	},
	Sharingan_Reason_Sharingan = {
		en = "Cannot copy another Sharingan.",
		pt = "Não é possível copiar outro Sharingan.",
	},
	Sharingan_Reason_Kurama = {
		en = "Nine-Tails Cloak techniques cannot be copied!",
		pt = "Técnicas do Manto da Kyuubi não podem ser copiadas!",
	},
	Sharingan_Reason_Special = {
		en = "Special techniques from other universes cannot be copied!",
		pt = "Técnica especial de outro universo não pode ser copiada!",
	},

	-- Generic move names for KillFeed
	Move_5thM1 = { en = "5th M1", pt = "5º M1" },
	Move_Combat = { en = "Combat", pt = "Combate" },
}

local MASTERY_TIERS: { { MinLevel: number, Label: LangPair } } = {
	{ MinLevel = 30, Label = { en = "Legend", pt = "Lenda" } },
	{ MinLevel = 20, Label = { en = "Grandmaster", pt = "Grão-Mestre" } },
	{ MinLevel = 12, Label = { en = "Master", pt = "Mestre" } },
	{ MinLevel = 8, Label = { en = "Veteran", pt = "Veterano" } },
	{ MinLevel = 5, Label = { en = "Adept", pt = "Adepto" } },
	{ MinLevel = 3, Label = { en = "Practitioner", pt = "Praticante" } },
	{ MinLevel = 1, Label = { en = "Beginner", pt = "Iniciante" } },
}

local STATUS_LABELS: { [string]: { DisplayName: LangPair, ShortLabel: LangPair } } = {
	Fire = {
		DisplayName = { en = "Burning", pt = "Em Chamas" },
		ShortLabel = { en = "BURN", pt = "FOGO" },
	},
	Paralyze = {
		DisplayName = { en = "Paralyzed", pt = "Paralisia" },
		ShortLabel = { en = "PARALYZE", pt = "PARALISIA" },
	},
}

local CLASSIFICATION_CATEGORIES: { [string]: LangPair } = {
	Anime = { en = "Anime", pt = "Animes" },
	FightingStyle = { en = "Fighting Style", pt = "Estilo de luta" },
}

local FIGHTING_STYLES: { [string]: LangPair } = {
	Fists = { en = "Fists", pt = "Punhos" },
	Sword = { en = "Sword", pt = "Espada" },
}

local QUEST_TITLES: { [string]: LangPair } = {
	Damage = { en = "Deal 350 damage in combat", pt = "Causar 350 de dano em combate" },
	Eliminations = { en = "Defeat 4 opponents or dummies", pt = "Derrotar 4 oponentes ou dummies" },
	ParryOrBreak = { en = "Land 3 Parries or Guard Breaks", pt = "Acertar 3 Parries ou Quebras de Defesa" },
	Destruction = { en = "Destroy 12 arena structures", pt = "Destruir 12 estruturas do cenário" },
	Awakening = { en = "Activate Awakening [G] 1 time", pt = "Ativar o Despertar [G] 1 vez" },
	Finishers = { en = "Land 5 5th M1s or Clashes", pt = "Acertar 5 5º M1 ou Clashes" },
}

local CHARACTER_ANIMES: { [string]: LangPair } = {
	Natsu = { en = "Fairy Magic", pt = "Magia de Fada" },
	Yuji = { en = "Jutsu", pt = "Jutsu" },
	Asta = { en = "White Flower", pt = "White Flower" },
	Goku = { en = "Dragon Cubes", pt = "Cubos do Dragão" },
	Naruto = { en = "Ninja World", pt = "Mundo Ninja" },
	Sasuke = { en = "Ninja World", pt = "Mundo Ninja" },
	Ichigo = { en = "Soul World", pt = "Mundo das Almas" },
	Luffy = { en = "Two Pieces", pt = "Duas Partes" },
	Jotaro = { en = "Very Bizarre", pt = "Muito Bizarro" },
	Gon = { en = "H vs H", pt = "H vs H" },
}

local AWAKENING_NAMES: { [string]: LangPair } = {
	Natsu = { en = "Dragon Force", pt = "Dragon Force" },
	Yuji = { en = "Black Flash Zone", pt = "Zona do Fulgor Negro" },
	Asta = { en = "Devil Union", pt = "União Demoníaca" },
	Goku = { en = "Kaioken x4", pt = "Kaioken x4" },
	Naruto = { en = "Nine-Tails Cloak", pt = "Manto da Kyuubi" },
	Sasuke = { en = "Sharingan", pt = "Sharingan" },
	Ichigo = { en = "Bankai: Tensa Zangetsu", pt = "Bankai: Tensa Zangetsu" },
	Luffy = { en = "Gear Second", pt = "Gear Second" },
	Jotaro = { en = "Star Platinum: The World", pt = "Star Platinum: The World" },
	Gon = { en = "Maximum Ren", pt = "Ren Máximo" },
}

local SKILL_TEXTS: { [string]: SkillLangPair } = {
	-- Natsu
	IronFist = {
		Name = { en = "Fire Dragon's Iron Fist", pt = "Punho de Ferro do Dragão de Fogo" },
		Description = {
			en = "Ignites the fist, dashes forward wreathed in flames, and slams the enemy (Guard Break), inflicting Burn (15 dmg over 5s).",
			pt = "Incendeia o punho, avança cercado por chamas e soca o inimigo (quebra defesa), aplicando Queimadura (15 de dano em 5s).",
		},
	},
	Roar = {
		Name = { en = "Fire Dragon's Roar", pt = "Rugido do Dragão de Fogo" },
		Description = {
			en = "Hold to breathe a shotgun-style cone of fire (up to 5s): 35 close, 20 mid, 15 far + inflicts Burn (15 dmg over 5s).",
			pt = "Segure para cuspir fogo (até 5s) em cone estilo shotgun: 35 perto, 20 médio, 15 longe + aplica Queimadura (15 de dano em 5s).",
		},
	},
	ExplodingFlameBlade = {
		Name = { en = "Exploding Flame Blade", pt = "Lâmina da Chama Explosiva" },
		Description = {
			en = "Grabs the opponent by the gut, launches them skyward, and detonates in flames, inflicting Burn (15 dmg over 5s).",
			pt = "Agarra o inimigo pela barriga, arremessa para o alto e explode em chamas, aplicando Queimadura (15 de dano em 5s).",
		},
	},
	WingAttack = {
		Name = { en = "Fire Dragon's Wing Attack", pt = "Ataque das Asas do Dragão de Fogo" },
		Description = {
			en = "Crosses both arms and lashes two giant fire whips forward: 30 damage + scorched ground + Burn (15 dmg over 5s).",
			pt = "Cruza os braços em X e açoita dois chicotes gigantes de fogo à frente: 30 de dano + chão incendiado + Queimadura (15 de dano em 5s).",
		},
	},

	-- Yuji
	DivergentFist = {
		Name = { en = "Divergent Fist", pt = "Punho Divergente" },
		Description = {
			en = "Lunges with a Cursed Energy punch and delayed shockwave. Press [1] or [M1] right before impact for Black Flash (2x damage).",
			pt = "Avança com soco de Energia Amaldiçoada e eco atrasado. Aperte [1] ou [M1] no instante exato antes do eco para ativar Fulgor Negro (2x dano).",
		},
	},
	ManjiKick = {
		Name = { en = "Manji Kick", pt = "Chute Manji" },
		Description = {
			en = "Acrobatic spinning kick that breaks guards. During Cursed Sprint [4], becomes a flying double dropkick (10% Black Flash).",
			pt = "Chute acrobático giratório que quebra defesas. Na Corrida [4], vira uma voadora frontal com os dois pés (10% Fulgor Negro).",
		},
	},
	CursedRush = {
		Name = { en = "Brutal Rush", pt = "Investida Brutal" },
		Description = {
			en = "Fluid 3-hit close-range heavy punch combo with a 10% chance per strike to trigger Black Flash (2x damage).",
			pt = "Combo fluido de 3 socos pesados em curta distância, com 10% de chance por golpe de ativar Fulgor Negro (2x dano).",
		},
	},
	CursedSprint = {
		Name = { en = "Cursed Sprint", pt = "Arrancada Amaldiçoada" },
		Description = {
			en = "Auto-sprints forward at 2x speed. [M1] dash-punch (15% Black Flash); [1] Divergent Fist (10%); [2] Manji Dropkick (10%).",
			pt = "Corre automaticamente para frente (2x vel.). [M1] dá dash-soco (15% Fulgor Negro); [1] Punho Divergente (10%); [2] Voadora Manji (10%).",
		},
	},

	-- Asta
	BlackHurricane = {
		Name = { en = "Black Hurricane", pt = "Furacão Negro" },
		Description = {
			en = "Spins forward at high speed with the Demon-Slayer Sword, unleashing a cyclone of Anti-Magic (4 hits).",
			pt = "Avança girando em alta velocidade com a Danma liberando um ciclone de Antimagia ao redor (4 golpes).",
		},
	},
	BlackSlash = {
		Name = { en = "Anti-Magic Slash", pt = "Corte de Antimagia" },
		Description = {
			en = "Launches a massive ranged crescent wave of Anti-Magic that slices through and breaks guards.",
			pt = "Desfere uma onda crescente gigante de Antimagia à distância que atravessa e quebra defesas.",
		},
	},
	BlackMeteorite = {
		Name = { en = "Black Meteorite", pt = "Meteoro Negro" },
		Description = {
			en = "Rockets forward like a crimson-black comet, piercing the target with an explosive Anti-Magic impact.",
			pt = "Dispara como um cometa negro-carmesim perfurando o inimigo com impacto explosivo de Antimagia.",
		},
	},
	AntiMagicDeflect = {
		Name = { en = "Anti-Magic Deflect", pt = "Defesa Antimagia" },
		Description = {
			en = "Hold your sword forward up to 5s: reflects energy/magic projectiles back to the caster with zero damage and mitigates physical shots (does not block melee).",
			pt = "Segura a espada à frente por até 5s: rebate projéteis mágicos ou de energia ao lançador sem sofrer dano e reduz projéteis físicos (não bloqueia corpo a corpo).",
		},
	},

	-- Goku
	KiBlast = {
		Name = { en = "Ki Blast", pt = "Ki Blast" },
		Description = {
			en = "5 individual charges (15s each) with auto-aim: tap for rapid Ki shots while moving (5 dmg, blockable) or hold 1s+ (auto-fires at 3s) for a large slow sphere (10 dmg, guard break).",
			pt = "5 cargas individuais (15s cada) com mira automática: toque para disparar rajadas rápidas de Ki em movimento (5 de dano, bloqueável) ou segure por ao menos 1s (dispara sozinho após 3s) para lançar uma esfera maior e lenta (10 de dano, quebra defesa).",
		},
	},
	MeteorFlurry = {
		Name = { en = "Meteor Combo", pt = "Combo Meteoro" },
		Description = {
			en = "Advances with an unrelenting ~3s barrage of punches and kicks that locks the opponent into the combo rhythm.",
			pt = "Avança desferindo uma enxurrada contínua de socos e chutes por ~3s que mantém o inimigo preso no ritmo do combo.",
		},
	},
	KaiokenAssault = {
		Name = { en = "Kaioken Assault", pt = "Ataque Kaioken" },
		Description = {
			en = "Flies to the aimed target, launches them upward, grabs with one hand, and hurls them away. Hold [2] at the end to activate Kaioken Form (15s: 2x dmg + HP drain + exhaustion).",
			pt = "Voa até o alvo na mira do mouse, arremessa para cima, segura com uma mão e lança. Segure [2] ao fim para ativar Forma Kaioken (15s: 2x dano + dreno de vida + exaustão).",
		},
	},
	Kamehameha = {
		Name = { en = "Kamehameha", pt = "Kamehameha" },
		Description = {
			en = "Hold [3] up to 3s to charge maximum power and beam width; continuous blast lasts 2s and breaks guards.",
			pt = "Segure [3] até 3s para carregar potência e largura máxima; disparo contínuo dura sempre 2s e quebra defesas.",
		},
	},
	SuperSpeedDodge = {
		Name = { en = "Max Speed", pt = "Velocidade Máxima" },
		Description = {
			en = "For 5s automatically weaves past punches and projectiles (AoE attacks still hit). Press [4] again to teleport behind the aimed enemy.",
			pt = "Por 5s desvia automaticamente de socos e projéteis atravessando-o (golpes em área ainda acertam). Aperte [4] novamente para teleportar atrás do inimigo mirado.",
		},
	},

	-- Naruto
	UtilityKunai = {
		Name = { en = "Kunai", pt = "Kunai" },
		Description = {
			en = "Throws a kunai while moving with cursor auto-aim; deals 5 ranged damage and interrupts channeled skills.",
			pt = "Arremessa uma kunai em movimento com mira automática sob o mouse; causa 5 de dano à distância e interrompe habilidades canalizadas.",
		},
	},
	UzumakiBarrage = {
		Name = { en = "Uzumaki Barrage", pt = "Combo Uzumaki" },
		Description = {
			en = "Rushes toward the target; on hit summons 4 clones to juggle the enemy skyward, vaults off the 4th clone, and slams them into the ground.",
			pt = "Arranca em velocidade e corre na direção do alvo; ao alcançá-lo, invoca 4 clones cercando a luta, soca-o para 3 clones chutarem ao alto, usa o 4º como impulso e finaliza esmagando o inimigo no chão.",
		},
	},
	CloneRush = {
		Name = { en = "Multi Shadow Clone Jutsu", pt = "Multi Clones das Sombras" },
		Description = {
			en = "Aiming at a target summons 3 clones in smoke to chase and strike them. Holding Block [F] summons 3 clones ahead as a defensive barrier.",
			pt = "Mirando em um alvo, invoca 3 clones em fumaça que o perseguem e atacam. Segurando defesa (F), invoca os 3 clones à frente em barreira defensiva protegendo você.",
		},
	},
	Rasengan = {
		Name = { en = "Rasengan", pt = "Rasengan" },
		Description = {
			en = "Summons a clone to form a spiraling sphere of blue chakra in your hand; gain +30% speed for 5s and strike to send targets spinning into walls.",
			pt = "Invoca um clone que molda uma esfera espiral de chakra azul em sua mão; ganhe +30% de velocidade por 5s e acerte o alvo para arremessá-lo girando contra obstáculos e paredes.",
		},
	},
	Rasengan_Awakened = {
		Name = { en = "Kurama Rasengan", pt = "Rasengan da Kurama" },
		Description = {
			en = "Forms a crimson-wrapped violet Rasengan one-handed without a clone. Press [1] while active to launch it at long range by stretching your chakra arm.",
			pt = "Molda sem clone em um só braço esticado um Rasengan azul-arroxeado envolto em chakra vermelho. Pressione [1] com ele ativo para dispará-lo à distância esticando o braço.",
		},
	},
	FuumaShuriken = {
		Name = { en = "Demon Wind Shuriken", pt = "Shuriken Vento Demoníaco" },
		Description = {
			en = "Tap [4] to throw a blockable Fūma Shuriken in smoke. Hold [4] to transform into the shuriken while a decoy clone advances; land it for a guard-breaking kick or throw a kunai nearby.",
			pt = "Toque 4 para invocar e lançar uma Fūma Shuriken bloqueável em cortina de fumaça. Segure 4 para se transformar na shuriken enquanto um clone anda como isca; acerte para destransformar com chute quebra-defesa ou arremesse uma kunai ao passar perto.",
		},
	},
	KuramaStretchGrab = {
		Name = { en = "Stretching Chakra Arm", pt = "Braço de Chakra Extensível" },
		Description = {
			en = "Extends the crimson cloak arm like a guided whip to grab and hurl enemies into terrain. Use after [3] Rasengan to fire it at long range (puts both on cooldown).",
			pt = "Estica o braço do manto vermelho como um chicote flexível guiado até o alvo, agarrando e arremessando-o contra o terreno. Use após [3] Rasengan para disparar o Rasengan à longa distância (coloca ambos em cooldown).",
		},
	},
	KuramaUndergroundGrab = {
		Name = { en = "Kurama Subterranean Grab", pt = "Agarrão Subterrâneo da Kurama" },
		Description = {
			en = "Plunges a chakra arm underground beneath the enemy; erupts a giant claw that grabs, yanks them airborne, and finishes with a point-blank strike.",
			pt = "Enfia o braço de chakra no solo enviando energia subterrânea até os pés do inimigo; irrompe uma garra gigante que o agarra, puxa pelo ar e finaliza com um golpe brutal à queima-roupa.",
		},
	},
	KuramaRushCombo = {
		Name = { en = "Kurama Feral Rush", pt = "Investida Feral da Kurama" },
		Description = {
			en = "Roars and sprints hunched at blinding speed; chains a left gut punch, right chest blow, and ferocious rising knee sending the enemy flying.",
			pt = "Solta um rugido e dispara inclinado para frente em altíssima velocidade; conecta soco esquerdo no abdômen, soco direito no peito e joelhada ascendente violenta lançando o inimigo longe.",
		},
	},
	KuramaRoar = {
		Name = { en = "Kurama Roar", pt = "Rugido da Kurama" },
		Description = {
			en = "[R] Unleashes a ferocious roar that shakes nearby players' screens and stuns close enemies (blockable).",
			pt = "[R] Solta um rugido feroz que faz a tela dos jogadores ao redor tremer e atordoa os inimigos próximos (bloqueável).",
		},
	},

	-- Sasuke
	UtilityShuriken = {
		Name = { en = "Shuriken", pt = "Shuriken" },
		Description = {
			en = "Throws a 4-point shuriken while moving with cursor auto-aim; deals 5 ranged damage and interrupts channeled skills.",
			pt = "Arremessa uma shuriken de 4 pontas em movimento com mira automática sob o mouse; causa 5 de dano à distância e interrompe habilidades canalizadas.",
		},
	},
	SasukeShuriken = {
		Name = { en = "Uchiha Shuriken Style", pt = "Arremesso Uchiha (Shuriken)" },
		Description = {
			en = "Tap [1] to fan out kunai and shuriken (each deals damage). Hold [1] to throw a guided Fūma Shuriken; if it misses, press [1] again to yank the ninja wire and redirect it.",
			pt = "Toque 1 para arremessar uma rajada em leque de kunais e shurikens (cada projétil com dano próprio). Segure 1 para lançar uma Fūma Shuriken teleguiada no alvo sob o mouse; se errar, aperte 1 de novo para puxar o fio ninja e redirecioná-la automaticamente.",
		},
	},
	FireballJutsu = {
		Name = { en = "Fire Style: Fireball Jutsu", pt = "Estilo Fogo: Jutsu Bola de Fogo" },
		Description = {
			en = "Weaves hand signs and breathes a giant fireball that explodes in an area on hit, breaking guards and inflicting Burn (15 dmg over 5s).",
			pt = "Executa os selos de mão e assopra uma gigantesca esfera de fogo que explode em área ao atingir alvos ou estruturas, quebra defesas e incendeia inimigos (15 de dano ao longo de 5s).",
		},
	},
	Chidori = {
		Name = { en = "Chidori", pt = "Chidori" },
		Description = {
			en = "Gathers a thousand chirping bolts in the left palm; gain +30% speed for 5s and strike to break guards and paralyze enemies for 1.5s.",
			pt = "Concentra mil pássaros de relâmpagos na palma esquerda; ganhe +30% de velocidade por 5s e atinja o inimigo para quebrar a defesa e paralisá-lo com choques elétricos por 1,5s.",
		},
	},
	ShishiRendan = {
		Name = { en = "Lions Barrage (Shishi Rendan)", pt = "Rajada de Leões (Shishi Rendan)" },
		Description = {
			en = "Upward launcher kick sends the foe skyward, chases with Shadow of the Dancing Leaf, lands two descending punches, and slams them down with an axe kick.",
			pt = "Chute ascendente lança o oponente ao alto, surge logo atrás com a Sombra da Folha Dançante, desfere uma sequência de golpes no ar e esmaga o inimigo no chão com um chute de calcanhar.",
		},
	},
	Sharingan = {
		Name = { en = "Sharingan", pt = "Sharingan" },
		Description = {
			en = "[R] Activates Sharingan for 30s (30s cooldown starts on end): dodges up to 5 melee/projectile attacks, highlights enemies and skills through smoke (not walls). Press [R] aiming at an enemy to copy (1x), then press/hold [R] to cast (1x).",
			pt = "[R] Ativa o Sharingan por 30s (cooldown de 30s inicia ao desativar): desvia de até 5 golpes ou projéteis, destaca inimigos e habilidades através de fumaça (sem ver através de paredes). Aperte [R] mirando no inimigo para copiar (1x) e aperte/segure [R] novamente para usar a habilidade copiada (1x).",
		},
	},

	-- Ichigo
	ShunpoStrike = {
		Name = { en = "Flash Step (Shunpo)", pt = "Passo Relâmpago (Shunpo)" },
		Description = {
			en = "Dashes forward with Shunpo leaving an afterimage and delivers a rapid slash with Zangetsu.",
			pt = "Avança em alta velocidade com Shunpo deixando pós-imagem e aplicando corte rápido de Zangetsu.",
		},
	},
	GetsugaTensho = {
		Name = { en = "Getsuga Tensho", pt = "Getsuga Tensho" },
		Description = {
			en = "Focuses Reiatsu into Zangetsu and unleashes a massive crescent energy slash that breaks guards.",
			pt = "Concentra Reiatsu na Zangetsu e dispara uma crescente cortante massiva com fio fino à frente e dorso espesso.",
		},
	},
	GetsugaGround = {
		Name = { en = "Getsuga: Ground Impact", pt = "Getsuga: Impacto Terrestre" },
		Description = {
			en = "Drives Zangetsu into the earth, charging the blade with blue Reiatsu and blasting everything around.",
			pt = "Crava a Zangetsu no chão à frente fazendo a lâmina brilhar em azul e explodindo tudo ao redor em Reiatsu.",
		},
	},
	ShunpoOrbit = {
		Name = { en = "Shunpo Surround", pt = "Cerco Relâmpago (Shunpo)" },
		Description = {
			en = "Orbits the aimed target with rapid Shunpo afterimages for 1.5s. Lets you chain 1 skill (auto-aims) or escape with [Q].",
			pt = "Circula o alvo mirado com Shunpos ultrarrápidos deixando pós-imagens por 1,5s. Permite usar 1 skill (2 mira automático) ou recuar com Shunpo no Q.",
		},
	},

	-- Luffy
	GomuPistol = {
		Name = { en = "Gomu Gomu no Pistol", pt = "Gomu Gomu no Pistol" },
		Description = {
			en = "Stretches the right fist like rubber at high speed to punch enemies from long range.",
			pt = "Estica o punho direito como borracha em alta velocidade para atingir o inimigo à longa distância.",
		},
	},
	GomuPistol_Awakened = {
		Name = { en = "Gomu Gomu no Jet Pistol", pt = "Gomu Gomu no Jet Pistol" },
		Description = {
			en = "Fires a supersonic jet punch with shockwave streaks that hits the target almost instantly.",
			pt = "Dispara um soco a jato em super velocidade com riscos supersônicos que atingem o alvo instantaneamente.",
		},
	},
	GomuBazooka = {
		Name = { en = "Gomu Gomu no Bazooka", pt = "Gomu Gomu no Bazooka" },
		Description = {
			en = "Stretches both arms backward building elastic tension and fires a guard-breaking double palm blast.",
			pt = "Estica os dois braços para trás acumulando tensão elástica e dispara impacto duplo com as palmas que quebra defesas.",
		},
	},
	GomuBazooka_Awakened = {
		Name = { en = "Gomu Gomu no Jet Bazooka", pt = "Gomu Gomu no Jet Bazooka" },
		Description = {
			en = "Rushes in with Soru flash-step and blasts the opponent with a guard-breaking supersonic double palm impact.",
			pt = "Avança com um dash relâmpago (Soru) e explode o oponente com impacto duplo supersônico que quebra defesas.",
		},
	},
	GomuGatling = {
		Name = { en = "Gomu Gomu no Gatling Gun", pt = "Gomu Gomu no Gatling Gun" },
		Description = {
			en = "Hold to unleash a continuous rapid-fire barrage (up to 5s) of high-pressure stretched punches forward.",
			pt = "Segure para desferir uma rajada contínua (até 5s) de socos multiplicados em alta pressão à frente.",
		},
	},
	GomuGatling_Awakened = {
		Name = { en = "Gomu Gomu no Jet Gatling", pt = "Gomu Gomu no Jet Gatling" },
		Description = {
			en = "Hold up to 5s to unleash a relentless storm of near-invisible supersonic punches ahead.",
			pt = "Segure por até 5s para disparar uma tempestade de riscos supersônicos invisíveis à frente.",
		},
	},
	GomuWhip = {
		Name = { en = "Gomu Gomu no Whip", pt = "Gomu Gomu no Whip" },
		Description = {
			en = "Stretches the leg in a sweeping 270-degree arc that breaks guards and hurls all nearby enemies away.",
			pt = "Estica a perna em um arco gigante de 270 graus que varre e arremessa todos os inimigos ao redor.",
		},
	},
	GomuYari = {
		Name = { en = "Gomu Gomu no Yari", pt = "Gomu Gomu no Yari" },
		Description = {
			en = "Teleports above the enemy and drops down driving both feet together like a guard-breaking supersonic spear.",
			pt = "Teleporta acima do inimigo e despenca cravando os dois pés juntos como uma lança supersônica que quebra defesas.",
		},
	},

	-- Jotaro
	StarFinger = {
		Name = { en = "Star Finger", pt = "Star Finger" },
		Description = {
			en = "Summons Star Platinum ahead to extend its fingers at extreme speed and pierce targets at range.",
			pt = "Invoca Star Platinum à frente para estender os dedos em velocidade extrema e perfurar o alvo à distância.",
		},
	},
	StarBreaker = {
		Name = { en = "Star Breaker", pt = "Star Breaker" },
		Description = {
			en = "Star Platinum channels violet energy into a devastating smash that shatters guards and the ground.",
			pt = "Star Platinum concentra energia violeta e desfere um golpe esmagador capaz de estilhaçar defesas e o solo.",
		},
	},
	OraBarrage = {
		Name = { en = "Ora Ora Ora", pt = "Ora Ora Ora" },
		Description = {
			en = "Hold for Star Platinum to unleash a continuous barrage (up to 5s) of high-pressure punches ending with a heavy finisher.",
			pt = "Segure para Star Platinum desferir uma rajada contínua (até 5s) de socos multiplicados em alta pressão à frente, finalizando com um impacto pesado.",
		},
	},
	StarInhale = {
		Name = { en = "Inhale", pt = "Inalar" },
		Description = {
			en = "Star Platinum inhales with tremendous force, pulling every enemy inside the vacuum cone toward The Possessed.",
			pt = "Star Platinum suga o ar com força descomunal, puxando todos os inimigos dentro do cone de vácuo para perto de O Possuído.",
		},
	},

	-- Gon
	JajankenRock = {
		Name = { en = "Jajanken: Rock", pt = "Jajanken: Pedra" },
		Description = {
			en = "Focuses explosive golden Nen into the right fist and lunges forward with a guard-breaking punch.",
			pt = "Concentra Nen dourado explosivo no punho direito e avança com um soco devastador que quebra defesas.",
		},
	},
	JajankenPaper = {
		Name = { en = "Jajanken: Paper", pt = "Jajanken: Papel" },
		Description = {
			en = "Emits a concentrated Nen orb from an open palm, firing it as an explosive ranged projectile.",
			pt = "Emite uma esfera concentrada de Nen com a palma aberta, disparando-a como projétil explosivo à distância.",
		},
	},
	JajankenScissors = {
		Name = { en = "Jajanken: Scissors", pt = "Jajanken: Tesoura" },
		Description = {
			en = "Shapes aura into a long golden Nen blade from the fingers and slashes in a wide arc ahead.",
			pt = "Transforma a aura em uma lâmina longa de Nen dourado nos dedos e corta em arco largo à sua frente.",
		},
	},
	FloorFlip = {
		Name = { en = "Floor Flip", pt = "Erguer o Piso" },
		Description = {
			en = "Digs hands beneath the arena floor and rips up massive slabs, launching guard-breaking debris that knocks foes skyward.",
			pt = "Crava as mãos sob o chão e arranca placas enormes da arena, lançando estilhaços que quebram defesas e arremessam ao alto.",
		},
	},
}

function Localization.T(key: string, lang: Language?): string
	return pick(UI_STRINGS[key], lang, key)
end

function Localization.Format(key: string, lang: Language?, ...: any): string
	local tmpl = pick(UI_STRINGS[key], lang, key)
	return string.format(tmpl, ...)
end

function Localization.GetMasteryTierTitle(level: number, lang: Language?): string
	local lvl = math.max(1, math.floor(level))
	for _, entry in MASTERY_TIERS do
		if lvl >= entry.MinLevel then
			return pick(entry.Label, lang)
		end
	end
	return pick(MASTERY_TIERS[#MASTERY_TIERS].Label, lang)
end

function Localization.GetStatusName(statusId: string, lang: Language?): string
	local entry = STATUS_LABELS[statusId]
	return if entry then pick(entry.DisplayName, lang) else statusId
end

function Localization.GetStatusShort(statusId: string, lang: Language?): string
	local entry = STATUS_LABELS[statusId]
	return if entry then pick(entry.ShortLabel, lang) else string.upper(statusId)
end

function Localization.GetClassificationCategory(categoryKey: string, lang: Language?): string
	return pick(CLASSIFICATION_CATEGORIES[categoryKey], lang, categoryKey)
end

function Localization.GetFightingStyleName(styleId: string, lang: Language?): string
	return pick(FIGHTING_STYLES[styleId], lang, styleId)
end

function Localization.GetQuestTitle(questId: string, fallback: string?, lang: Language?): string
	return pick(QUEST_TITLES[questId], lang, fallback or questId)
end

function Localization.GetCharacterAnime(charId: string, fallback: string?, lang: Language?): string
	return pick(CHARACTER_ANIMES[charId], lang, fallback or charId)
end

function Localization.GetAwakeningName(charId: string, fallback: string?, lang: Language?): string
	return pick(AWAKENING_NAMES[charId], lang, fallback or Localization.T("Awaken_Fallback", lang))
end

function Localization.GetSkillName(skillId: string, isAwakened: boolean?, fallback: string?, lang: Language?): string
	if isAwakened then
		local awkEntry = SKILL_TEXTS[skillId .. "_Awakened"]
		if awkEntry then
			return pick(awkEntry.Name, lang)
		end
	end
	local entry = SKILL_TEXTS[skillId]
	if entry then
		return pick(entry.Name, lang)
	end
	return fallback or skillId
end

function Localization.GetSkillDescription(skillId: string, isAwakened: boolean?, fallback: string?, lang: Language?): string
	if isAwakened then
		local awkEntry = SKILL_TEXTS[skillId .. "_Awakened"]
		if awkEntry then
			return pick(awkEntry.Description, lang)
		end
	end
	local entry = SKILL_TEXTS[skillId]
	if entry then
		return pick(entry.Description, lang)
	end
	return fallback or ""
end

function Localization.GetMoveDisplayName(rawMoveName: string?, lang: Language?): string
	if not rawMoveName or rawMoveName == "" then
		return Localization.T("KillFeed_DefaultMove", lang)
	end
	if rawMoveName == "5th M1" or rawMoveName == "5º M1" then
		return Localization.T("Move_5thM1", lang)
	end
	if rawMoveName == "Combat" or rawMoveName == "Combate" or rawMoveName == "Hit" or rawMoveName == "Golpe" then
		return Localization.T("Move_Combat", lang)
	end
	local sk = SKILL_TEXTS[rawMoveName]
	if sk then
		return pick(sk.Name, lang)
	end
	local st = STATUS_LABELS[rawMoveName]
	if st then
		return pick(st.DisplayName, lang)
	end
	for _, awkPair in pairs(AWAKENING_NAMES) do
		if rawMoveName == awkPair.en or rawMoveName == awkPair.pt then
			return pick(awkPair, lang)
		end
	end
	return rawMoveName
end

return Localization
