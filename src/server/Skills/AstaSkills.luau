--!strict

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AstaSkills = {}

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- 1: Furacão Negro (ciclone de golpes giratórios em avanço com a Danma)
function AstaSkills.ExecuteBlackHurricane(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	if not root then
		return
	end

	local windupTime = 0.16
	local spinTime = 0.96
	local recoveryTime = 0.22
	local totalDur = windupTime + spinTime + recoveryTime
	local pulseInterval = 0.24
	local pulseCount = 4
	local perPulseDmg = 6

	local cast = ctx.BeginCast(player, character, "BlackHurricane", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "BlackHurricane",
		Duration = totalDur,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local currentRoot = getRoot(character)
		if not currentRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		ctx.ReleaseAirHold(cast)

		local moveDir = ctx.GetSkillAimDirection(character, cast)
		local spinBV = Instance.new("BodyVelocity")
		spinBV.Name = "BlackHurricaneBV"
		spinBV.MaxForce = Vector3.new(1e5, if cast.IsAirborne then 1e5 else 0, 1e5)
		spinBV.Velocity = moveDir * 32
		spinBV.Parent = currentRoot
		-- Failsafe contra queda infinita no void caso algo interrompa o loop
		Debris:AddItem(spinBV, spinTime + 0.14)

		local cycloneRadius = 8.8
		local hitboxSize = Vector3.new(cycloneRadius * 2, 7.6, cycloneRadius * 2)
		local hitboxPart = ctx.CreateAttachedHitbox(character, currentRoot, CFrame.new(0, 0.2, 0), hitboxSize, "Block", Color3.fromRGB(220, 38, 62), spinTime, "BlackHurricane", vfxRemote)

		for pulse = 1, pulseCount do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end

			moveDir = ctx.GetSkillAimDirection(character, cast)
			spinBV.Velocity = moveDir * 32

			local latestRoot = getRoot(character)
			if latestRoot then
				local boxCF = CFrame.new(latestRoot.Position + Vector3.new(0, 0.2, 0))
				local rawHits = ctx.CollectModelsInOrientedBox(character, boxCF, hitboxSize)
				local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(latestRoot.Position, rawHits)
				local pulseHold = (pulseCount - pulse) * pulseInterval + 0.18
				for _, model in hits do
					local hum = model:FindFirstChildOfClass("Humanoid")
					local tRoot = getRoot(model)
					if hum and hum.Health > 0 and tRoot and not model:GetAttribute("GrabLocked") then
						local delta = tRoot.Position - latestRoot.Position
						local away = Vector3.new(delta.X, 0, delta.Z)
						-- Filtro cilíndrico para acompanhar exatamente o giro da espada na horizontal
						if away.Magnitude > (cycloneRadius + 1.5) or math.abs(delta.Y) > 5.4 then
							continue
						end
						-- Ataque em área (ciclone): ainda acerta Goku em Velocidade Máxima
						ctx.CombatUtils.NotifyDefenseCloneHit(model, pulseHold)
						local isFinalPulse = (pulse == pulseCount)
						local blocked = ctx.CombatUtils.IsBlockingAttack(latestRoot, model, tRoot)

						local pushDir = if away.Magnitude > 0.05 then away.Unit else latestRoot.CFrame.LookVector

						local pulseDmg = perPulseDmg * (if model:GetAttribute("Awakened") == true then 1.15 else 1.0)
						if blocked then
							local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(hum, pulseDmg, false)
							if isFinalPulse then
								ctx.ApplyPush(tRoot, pushDir, 18, 0, 0.12)
							end
							vfxRemote:FireAllClients("BlockedHit", {
								Attacker = character,
								Target = model,
								Damage = blockedDmg,
							})
						else
							hum:TakeDamage(pulseDmg)
							ctx.ProgressionService.RegisterSkillHit(character, model, "BlackHurricane", cast.ActivationId)
							ctx.StateManager.SetState(model, ctx.Constants.States.Stunned, if isFinalPulse then 0.85 else 0.45)
							if isFinalPulse then
								ctx.ApplyPush(tRoot, pushDir, 46, 16, 0.18)
							else
								-- Puxa levemente para dentro do ciclone nos 3 primeiros cortes
								local pullDir = -pushDir
								ctx.ApplyPush(tRoot, pullDir, 14, 0, 0.10)
							end
							vfxRemote:FireAllClients("SkillHit", {
								Attacker = character,
								Target = model,
								SkillId = "BlackHurricane",
								Damage = pulseDmg,
								Heavy = isFinalPulse,
							})
						end
					end
				end
			end

			if pulse < pulseCount then
				task.wait(pulseInterval)
			end
		end

		if hitboxPart.Parent then
			hitboxPart:Destroy()
		end
		if currentRoot.Parent then
			ctx.ClearAttachedHitbox(vfxRemote, currentRoot, "BlackHurricane")
		end
		if spinBV.Parent then
			spinBV:Destroy()
		end

		local endRoot = getRoot(character)
		if endRoot then
			endRoot.AssemblyLinearVelocity = Vector3.zero
			if cast.IsAirborne then
				ctx.ReattachAirHold(character, endRoot, cast)
			end
		end

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 2: Corte de Antimagia (onda crescente à distância que quebra defesas)
-- 2: Corte de Antimagia (onda crescente à distância que apaga projéteis de Magia/Energia e se anula contra Físicos)
function AstaSkills.ExecuteBlackSlash(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	if not root then
		return
	end

	local windupTime = 0.22
	local recoveryTime = 0.24
	local cast = ctx.BeginCast(player, character, "BlackSlash", slotIndex, skill.Cooldown, windupTime + recoveryTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "BlackSlash",
		Duration = windupTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local currentRoot = getRoot(character)
		if not currentRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local startPos = currentRoot.Position + aimDir * 2.2 + Vector3.new(0, 0.35, 0)
		local travelDistance = 52
		local travelDuration = 0.48
		local boxSize = Vector3.new(10.0, 6.4, 6.2)

		local function spawnSlashWave(ownerChar: Model, origLauncher: Model?, origPos: Vector3, dirVec: Vector3, reflectCount: number)
			local projId = ctx.ProjectileService.NextId("BlackSlash")
			vfxRemote:FireAllClients("AntiMagicSlashWave", {
				ProjId = projId,
				Attacker = ownerChar,
				StartPos = origPos,
				AimDir = dirVec,
				Distance = travelDistance,
				Duration = travelDuration,
			})

			ctx.ProjectileService.Spawn({
				Id = projId,
				Owner = ownerChar,
				OriginalLauncher = origLauncher or ownerChar,
				SkillId = "BlackSlash",
				ActivationId = if reflectCount == 0 then cast.ActivationId else nil,
				-- Corte de Antimagia (IsAntiMagic = true):
				-- Apaga projéteis "MagicEnergy" e segue reto; se anula com projéteis "Physical" (ex: Shuriken/Kunai).
				-- Somente some ao colidir com personagem/NPC ou projétil físico ou alcance máximo.
				Category = ctx.CombatUtils.DamageCategories.MagicEnergy,
				IsAntiMagic = true,
				ReflectCount = reflectCount,
				Origin = origPos,
				Direction = dirVec,
				Speed = travelDistance / travelDuration,
				MaxDistance = travelDistance,
				HitboxSize = boxSize,
				ClashRadius = 4.2,
				DebugColor = Color3.fromRGB(220, 38, 62),
				Damage = skill.Damage,
				GuardBreak = true,
				StunDuration = 0.9,
				Heavy = true,
				PushHoriz = 46,
				PushUp = 14,
				PushDur = 0.18,
				CheckWorld = true,
				BreakTier = "Shatter",
				PierceDestructible = true,
				MaxWallPierces = 5,
				CarveRadius = 5.4,
				VfxRemote = vfxRemote,
				ApplyPushFn = ctx.ApplyPush,
				OnReflect = function(defender, reflectOrigin, reflectDir, nextReflect, originalLauncher)
					spawnSlashWave(defender, originalLauncher, reflectOrigin, reflectDir, nextReflect)
				end,
			})
		end

		spawnSlashWave(character, character, startPos, aimDir, 0)

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 3: Meteoro Negro (voo explosivo em alta velocidade perfurando o alvo)
function AstaSkills.ExecuteBlackMeteorite(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	if not root then
		return
	end

	local windupTime = 0.18
	local dashTime = 0.44
	local impactHoldTime = 0.28
	local recoveryTime = 0.20

	local cast = ctx.BeginCast(player, character, "BlackMeteorite", slotIndex, skill.Cooldown, windupTime + dashTime + impactHoldTime, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "BlackMeteorite",
		Duration = windupTime + dashTime + recoveryTime,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		ctx.RunPathDashSkill({
			Player = player,
			Character = character,
			Cast = cast,
			VfxRemote = vfxRemote,
			SkillId = "BlackMeteorite",
			DashSpeed = 82,
			DashTime = dashTime,
			Width = 15.0,
			Height = 12.0,
			BackPad = 2.5,
			EndPad = 2.0 + ctx.Constants.Combat.M1HitboxSize.Z,
			DebugColor = Color3.fromRGB(220, 38, 62),
			BVName = "BlackMeteoriteBV",
			StopOnHit = true,
			OnFinish = function(hitTarget, approachOrigin, dashDir)
				if hitTarget then
					local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
					local targetRoot = getRoot(hitTarget)
					if targetHumanoid and targetRoot and ctx.CombatUtils.TryTriggerSuperSpeedDodge(approachOrigin, hitTarget, vfxRemote, false) then
						vfxRemote:FireAllClients("SkillStop", {
							Character = character,
							SkillId = "BlackMeteorite",
							Recovery = recoveryTime,
						})
						ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
						task.delay(recoveryTime, function()
							ctx.CleanupCast(player, character, cast)
						end)
						return
					end
					local blocked = targetRoot ~= nil and ctx.CombatUtils.IsBlockingAttack(approachOrigin, hitTarget, targetRoot)

					vfxRemote:FireAllClients("SkillImpact", {
						Attacker = character,
						Target = hitTarget,
						SkillId = "BlackMeteorite",
						Duration = impactHoldTime,
						Blocked = blocked,
					})

					if targetHumanoid and targetRoot then
						local knockDir = if cast.IsAirborne
							then Vector3.new(dashDir.X, math.max(0.08, dashDir.Y), dashDir.Z).Unit
							else Vector3.new(dashDir.X, 0, dashDir.Z).Unit

						local meteoriteDmg = skill.Damage * (if hitTarget:GetAttribute("Awakened") == true then 1.15 else 1.0)
						if blocked then
							local blockedDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, meteoriteDmg, false)
							ctx.ApplyPush(targetRoot, knockDir, 18, 0, 0.12)
							vfxRemote:FireAllClients("BlockedHit", {
								Attacker = character,
								Target = hitTarget,
								Damage = blockedDmg,
								Style = "Slash",
							})
						else
							targetHumanoid:TakeDamage(meteoriteDmg)
							ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "BlackMeteorite", cast.ActivationId)
							ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.05)
							ctx.ApplyPush(targetRoot, knockDir, 50, 16, 0.2)
							vfxRemote:FireAllClients("SkillHit", {
								Attacker = character,
								Target = hitTarget,
								SkillId = "BlackMeteorite",
								Damage = meteoriteDmg,
								Heavy = true,
							})
						end
					end

					ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, impactHoldTime)
					task.delay(impactHoldTime, function()
						ctx.CleanupCast(player, character, cast)
					end)
				else
					vfxRemote:FireAllClients("SkillStop", {
						Character = character,
						SkillId = "BlackMeteorite",
						Recovery = recoveryTime,
					})
					ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
					task.delay(recoveryTime, function()
						ctx.CleanupCast(player, character, cast)
					end)
				end
			end,
		})
	end)
end

-- 4: Defesa Antimagia (Segurar por até 5s: rebate projéteis "MagicEnergy" ao lançador sem dano;
-- projéteis "Physical" funcionam apenas como block comum; golpes corpo a corpo / não-projéteis causam dano completo)
function AstaSkills.ExecuteAntiMagicDeflect(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	if not root then
		return
	end

	local maxHoldDur = 5.0
	local windupTime = 0.12
	local cast = ctx.BeginCast(player, character, "AntiMagicDeflect", slotIndex, skill.Cooldown, maxHoldDur + 0.15, initialAimDir)
	character:SetAttribute("AstaSwordBlock", true)

	local hum = character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = ctx.Constants.Movement.BlockWalkSpeed
		hum.JumpPower = 0
	end

	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "AntiMagicDeflect",
		Duration = maxHoldDur,
		Windup = windupTime,
	})

	task.spawn(function()
		local startClock = os.clock()
		while (os.clock() - startClock) < maxHoldDur do
			if cast.Released or not ctx.IsSlotHeld(player, slotIndex) then
				break
			end
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			RunService.Heartbeat:Wait()
		end

		if character.Parent then
			character:SetAttribute("AstaSwordBlock", false)
		end
		vfxRemote:FireAllClients("SkillStop", {
			Character = character,
			SkillId = "AntiMagicDeflect",
			Recovery = 0.14,
		})
		ctx.CleanupCast(player, character, cast)
	end)
end

return AstaSkills
