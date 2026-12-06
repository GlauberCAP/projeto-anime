--!strict

local Constants = {}

Constants.DefaultMaxHealth = 100

Constants.States = {
	Idle = "Idle",
	Attacking = "Attacking",
	Blocking = "Blocking",
	Dashing = "Dashing",
	Stunned = "Stunned",
	Ragdolled = "Ragdolled",
}

Constants.Movement = {
	WalkSpeed = 16,
	SprintSpeed = 24,
	AttackWalkSpeed = 8,
	BlockWalkSpeed = 8,
	DashSpeed = 52,
	DashDuration = 0.40,
	DashCooldown = 1.35,
}

Constants.Combat = {
	MaxCombo = 5,
	ComboResetTime = 0.92,
	M1Cooldown = 0.35,
	M1Endlag = 0.68,
	M1Damage = 5,
	M1FinisherDamage = 8,
	M1StunDuration = 0.68,
	M1FinisherStun = 1.05,
	M1StunImmunityComboWindow = 3.5,
	M1StunImmunityDuration = 2.5,
	M1HitboxSize = Vector3.new(5.6, 5.8, 6.2),
	M1HitboxOffset = Vector3.new(0, 0, -3.6),
	YujiBlackFlashChance = 0.0,
	YujiBlackFlashFinisherChance = 0.22,
	YujiBlackFlashAwakenedChance = 0.22,
	YujiBlackFlashMultiplier = 1.45,
	YujiBlackFlashAwakeningBonus = 12,
	YujiBlackFlashHitstop = 0.11,
	AirUptiltHeight = 14.5,
	AirLauncherHeight = 38.0,
	EnablePhysicsRagdoll = false,
	BlockDamageMultiplier = 0.2,
	-- Padrões fluidos base (Buffer 0.15s, Dash Cancel no M1 3/4, Evasiva, Clash, Parry)
	InputBufferWindow = 0.15,
	M1DashCancelDelay = 0.15,
	EvasiveCooldown = 12.0,
	EvasiveBurstSpeed = 64,
	EvasiveDuration = 0.30,
	ClashWindow = 0.18,
	ClashChainWindow = 0.38,
	ClashHitboxScale = 1.10,
	ClashKnockback = 7,
	ClashIdealDistance = 4.6,
	ClashExchangeImmunity = 0.72,
	PerfectBlockWindow = 0.18,
	PerfectBlockStun = 2.25,
	PerfectBlockCooldown = 10.0,
	SiphonHealOnKill = 35,
}

Constants.Awakening = {
	MaxCharge = 100,
	Duration = 90.0,
	DamageMultiplier = 1.35,
	SpeedMultiplier = 1.22,
	NarutoSpeedMultiplier = 2.05,
	LuffySpeedMultiplier = 2.50,
	CooldownMultiplier = 0.75,
	HealAmount = 35,
	GainPerDamageDealt = 100 / 300,
	GainPerDamageTaken = 100 / 400,
	GainOnKill = 0,
	GainOnParry = 0,
	GainOnClash = 0,
}

Constants.Parkour = {
	MaxWallHops = 2,
	WallDetectRange = 3.6,
	WallHopUpVelocity = 54,
	WallHopAwayVelocity = 18,
	WallHopCooldown = 0.28,
}

Constants.Destruction = {
	Tag = "Destructible",
	MinVoxelSize = 2.8,
	MaxSubBlocksPerPart = 44,
	MaxDebrisPerImpact = 14,
	RespawnDelay = 18.0,
	ImpactCooldown = 0.08,
}

Constants.Remotes = {
	CombatAction = "CombatAction",
	CombatVFX = "CombatVFX",
	UseSkill = "UseSkill",
}

Constants.Sounds = {
	DoubleJump = "rbxasset://sounds/action_jump.mp3",
}

return Constants
