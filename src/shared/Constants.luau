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
	ComboResetTime = 1.45,
	M1Cooldown = 0.35,
	M1Endlag = 0.68,
	M1Damage = 5,
	M1FinisherDamage = 8,
	M1StunDuration = 0.68,
	M1FinisherStun = 1.05,
	M1HitboxSize = Vector3.new(5.6, 5.8, 6.2),
	M1HitboxOffset = Vector3.new(0, 0, -3.6),
	AirUptiltHeight = 14.5,
	AirLauncherHeight = 38.0,
	EnablePhysicsRagdoll = false,
	BlockDamageMultiplier = 0.2,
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
