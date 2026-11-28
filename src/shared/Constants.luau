--!strict

local Constants = {}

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
	DashSpeed = 50,
	DashDuration = 0.44,
	DashCooldown = 1.6,
}

Constants.Combat = {
	MaxCombo = 5,
	ComboResetTime = 1.5,
	M1Cooldown = 0.42,
	M1Endlag = 0.78,
	M1Damage = 5,
	M1FinisherDamage = 8,
	M1StunDuration = 0.55,
	M1FinisherStun = 1.0,
	M1HitboxSize = Vector3.new(5, 5, 5.5),
	M1HitboxOffset = Vector3.new(0, 0, -3.5),
}

Constants.Remotes = {
	CombatAction = "CombatAction",
	CombatVFX = "CombatVFX",
	UseSkill = "UseSkill",
}

Constants.Sounds = {
	-- ID público da biblioteca oficial de SFX do Roblox (pode trocar por outro da Creator Store se preferir)
	DoubleJump = "rbxassetid://9113081793",
}

return Constants
