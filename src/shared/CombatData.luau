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
		Hitstop = 0.042,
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
		Hitstop = 0.042,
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
		Hitstop = 0.046,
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
		Hitstop = 0.050,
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
		Hitstop = 0.088,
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

return CombatData
