--!strict

-- Padrão central de Frame Data do combate base, reações direcionais e contrato de destruição de cenário.

export type HitReactionKind = "HitRight" | "HitLeft" | "HitUppercut" | "HitGut" | "HitDown" | "BlockRecoil"
export type DestructionTier = "None" | "Light" | "Heavy" | "Shatter"

export type M1MoveSpec = {
	Step: number,
	Startup: number,
	ActiveDuration: number,
	Endlag: number,
	DashCancelAt: number,
	Hitstop: number,
	HitReaction: HitReactionKind,
	DestructionTier: DestructionTier,
	DestructionRadius: number,
	DestructionPower: number,
}

export type DestructionImpactRequest = {
	Position: Vector3,
	Direction: Vector3?,
	Normal: Vector3?,
	Radius: number,
	Power: number,
	Tier: DestructionTier?,
	Cause: string?,
	Attacker: Model?,
	VfxRemote: RemoteEvent?,
	IgnoreCooldown: boolean?,
}

export type DestructionProfile = {
	Tier: DestructionTier,
	Radius: number,
	Power: number,
}

export type CharacterPassiveDef = {
	Name: { en: string, pt: string },
	Summary: { en: string, pt: string },
}

local CombatData = {}

CombatData.DestructionTierRank = {
	None = 0,
	Light = 1,
	Heavy = 2,
	Shatter = 3,
} :: { [string]: number }

-- Dureza padrão por material do cenário (determina o nível mínimo de golpe/projétil necessário para quebrar)
local MATERIAL_BREAK_TIER: { [Enum.Material]: DestructionTier } = {
	[Enum.Material.Glass] = "Light",
	[Enum.Material.Ice] = "Light",
	[Enum.Material.Wood] = "Light",
	[Enum.Material.WoodPlanks] = "Light",
	[Enum.Material.Fabric] = "Light",
	[Enum.Material.Grass] = "Light",
	[Enum.Material.LeafyGrass] = "Light",
	[Enum.Material.Sand] = "Light",
	[Enum.Material.Snow] = "Light",
	[Enum.Material.Plastic] = "Light",
	[Enum.Material.SmoothPlastic] = "Light",
	[Enum.Material.Slate] = "Heavy",
	[Enum.Material.Brick] = "Heavy",
	[Enum.Material.Cobblestone] = "Heavy",
	[Enum.Material.Granite] = "Heavy",
	[Enum.Material.Limestone] = "Heavy",
	[Enum.Material.Sandstone] = "Heavy",
	[Enum.Material.Asphalt] = "Heavy",
	[Enum.Material.Pavement] = "Heavy",
	[Enum.Material.Rock] = "Heavy",
	[Enum.Material.Basalt] = "Heavy",
	[Enum.Material.CrackedLava] = "Heavy",
	[Enum.Material.Plaster] = "Heavy",
	[Enum.Material.Concrete] = "Heavy",
	[Enum.Material.Metal] = "Shatter",
	[Enum.Material.DiamondPlate] = "Shatter",
	[Enum.Material.CorrodedMetal] = "Shatter",
	[Enum.Material.Foil] = "Shatter",
	[Enum.Material.ForceField] = "Shatter",
	[Enum.Material.Marble] = "Shatter",
}

function CombatData.GetMaterialBreakTier(material: Enum.Material): DestructionTier
	return MATERIAL_BREAK_TIER[material] or "Heavy"
end

-- Tabela de Frame Data para os 5 golpes base do M1 (estilo Battlegrounds responsivo)
CombatData.M1Steps = {
	[1] = {
		Step = 1,
		Startup = 0.06,
		ActiveDuration = 0.08,
		Endlag = 0.35,
		DashCancelAt = 0.14,
		Hitstop = 0.03,
		HitReaction = "HitRight",
		DestructionTier = "None",
		DestructionRadius = 0,
		DestructionPower = 0,
	},
	[2] = {
		Step = 2,
		Startup = 0.06,
		ActiveDuration = 0.08,
		Endlag = 0.35,
		DashCancelAt = 0.14,
		Hitstop = 0.03,
		HitReaction = "HitLeft",
		DestructionTier = "None",
		DestructionRadius = 0,
		DestructionPower = 0,
	},
	[3] = {
		Step = 3,
		Startup = 0.065,
		ActiveDuration = 0.085,
		Endlag = 0.37,
		DashCancelAt = 0.15,
		Hitstop = 0.03,
		HitReaction = "HitUppercut",
		DestructionTier = "None",
		DestructionRadius = 0,
		DestructionPower = 0,
	},
	[4] = {
		Step = 4,
		Startup = 0.065,
		ActiveDuration = 0.085,
		Endlag = 0.38,
		DashCancelAt = 0.15,
		Hitstop = 0.03,
		HitReaction = "HitGut",
		DestructionTier = "None",
		DestructionRadius = 0,
		DestructionPower = 0,
	},
	[5] = {
		Step = 5,
		Startup = 0.18,
		ActiveDuration = 0.10,
		Endlag = 0.68,
		DashCancelAt = 0.34,
		Hitstop = 0.07,
		HitReaction = "HitGut",
		DestructionTier = "Heavy",
		DestructionRadius = 5.4,
		DestructionPower = 68,
	},
} :: { [number]: M1MoveSpec }

CombatData.DestructionProfiles = {
	M1Finisher = { Tier = "Heavy", Radius = 5.4, Power = 68 },
	AirSlam = { Tier = "Heavy", Radius = 5.8, Power = 74 },
	SurfacePin = { Tier = "Heavy", Radius = 4.6, Power = 64 },
	LightSkill = { Tier = "Light", Radius = 4.5, Power = 48 },
	HeavySkill = { Tier = "Heavy", Radius = 7.2, Power = 82 },
	ShatterSkill = { Tier = "Shatter", Radius = 9.5, Power = 105 },
} :: { [string]: DestructionProfile }

function CombatData.GetM1Spec(step: number, variant: string?, isSprintStrike: boolean?): M1MoveSpec
	local base = CombatData.M1Steps[math.clamp(step, 1, 5)] or CombatData.M1Steps[1]
	local reaction: HitReactionKind = base.HitReaction
	if variant == "Uptilt" or variant == "HighLauncher" then
		reaction = "HitUppercut"
	elseif variant == "AirSlam" then
		reaction = "HitDown"
	end

	local startup = base.Startup
	local activeDur = base.ActiveDuration
	local endlag = base.Endlag
	if isSprintStrike then
		startup = 0.08
		activeDur = 0.09
		endlag = 0.42
	end

	return {
		Step = base.Step,
		Startup = startup,
		ActiveDuration = activeDur,
		Endlag = endlag,
		DashCancelAt = base.DashCancelAt,
		Hitstop = base.Hitstop,
		HitReaction = reaction,
		DestructionTier = base.DestructionTier,
		DestructionRadius = base.DestructionRadius,
		DestructionPower = base.DestructionPower,
	}
end

CombatData.CharacterPassives = {
	Natsu = {
		Name = { en = "Dragon Ember", pt = "Brasa do Dragão" },
		Summary = {
			en = "5th M1 inflicts short Burn (1.5s Fire).",
			pt = "5º M1 aplica Fire curto (1,5s de queimadura).",
		},
	},
	Yuji = {
		Name = { en = "Divergent Spark", pt = "Faísca Divergente" },
		Summary = {
			en = "5th M1 has a passive chance to trigger Black Flash.",
			pt = "5º M1 tem chance passiva de disparar Fulgor Negro.",
		},
	},
	Goku = {
		Name = { en = "Instant Rhythm", pt = "Ritmo Instantâneo" },
		Summary = {
			en = "Landing 5th M1 reduces Dash cooldown by 0.35s.",
			pt = "Acertar o 5º M1 reduz 0,35s do cooldown do Dash.",
		},
	},
	Naruto = {
		Name = { en = "Kurama Flow", pt = "Fluxo de Kurama" },
		Summary = {
			en = "M1 4 and M1 5 grant +25% bonus Awakening charge.",
			pt = "Acertar M1 4 ou M1 5 concede +25% de carga extra de Awakening.",
		},
	},
	Sasuke = {
		Name = { en = "Sharingan Reflex", pt = "Reflexo Sharingan" },
		Summary = {
			en = "Parry or Sharingan dodge grants +18% move speed for 2.0s.",
			pt = "Parry ou esquiva do Sharingan garante +18% de velocidade por 2,0s.",
		},
	},
	Luffy = {
		Name = { en = "Elastic Launch", pt = "Impulso Elástico" },
		Summary = {
			en = "5th M1 applies +15% horizontal knockback for Wall Bounces.",
			pt = "5º M1 aplica +15% de knockback horizontal (facilita Wall Bounce).",
		},
	},
	Jotaro = {
		Name = { en = "Stand Precision", pt = "Precisão do Stand" },
		Summary = {
			en = "Landing M1 1–4 in sequence speeds up 5th M1 startup by 15%.",
			pt = "Acertar os 4 primeiros M1s seguidos reduz o startup do 5º M1 em 15%.",
		},
	},
	Gon = {
		Name = { en = "Rock Breaker", pt = "Quebra-Rocha" },
		Summary = {
			en = "5th M1 deals +20% guard damage and adds +0.3s Guard Break stun.",
			pt = "5º M1 causa +20% de dano na guarda e +0,3s de stun no Guard Break.",
		},
	},
	Asta = {
		Name = { en = "Anti-Awaken Edge", pt = "Gume Anti-Despertar" },
		Summary = {
			en = "Sword slashes deal +15% bonus damage to Awakened foes.",
			pt = "Cortes causam +15% de dano contra alvos em modo Awakened.",
		},
	},
	Ichigo = {
		Name = { en = "Shunpo Cadence", pt = "Cadência Shunpo" },
		Summary = {
			en = "M1 1–4 attack 5% faster right after performing a Dash.",
			pt = "M1 1–4 têm cadência 5% mais ágil logo após um Dash.",
		},
	},
} :: { [string]: CharacterPassiveDef }

function CombatData.GetPassiveSummary(charId: string?, lang: string?): string
	if typeof(charId) ~= "string" then
		return ""
	end
	local def = CombatData.CharacterPassives[charId]
	if not def then
		return ""
	end
	local usePt = (lang == "pt")
	return if usePt then def.Summary.pt else def.Summary.en
end

return CombatData
