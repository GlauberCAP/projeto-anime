--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared:WaitForChild("Localization"))

local SasukeSkills = {}

type FuumaWireState = {
	ProjId: string,
	ExpiresAt: number,
	Redirected: boolean,
}

local activeFuumaWireByChar: { [Model]: FuumaWireState } = {}
local wireCleanupHooked: { [Model]: boolean } = {}

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function safeFlatDir(dir: Vector3): Vector3
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.05 then
		return Vector3.new(0, 0, -1)
	end
	return flat.Unit
end

local function findMouseOrAimEnemy(
	ctx: any,
	attacker: Model,
	originPos: Vector3,
	aimDir: Vector3,
	targetHint: Model?,
	maxDist: number
): Model?
	if
		targetHint
		and targetHint.Parent
		and targetHint ~= attacker
		and ctx.CombatUtils.IsHostileTarget(attacker, targetHint)
		and not targetHint:GetAttribute("GrabLocked")
		and not targetHint:GetAttribute("IsShadowClone")
	then
		local hHum = targetHint:FindFirstChildOfClass("Humanoid")
		local hRoot = getRoot(targetHint)
		if hHum and hHum.Health > 0 and hRoot and (hRoot.Position - originPos).Magnitude <= maxDist then
			return targetHint
		end
	end

	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
	local best: Model? = nil
	local bestScore = math.huge
	for _, child in Workspace:GetChildren() do
		if
			child:IsA("Model")
			and child ~= attacker
			and ctx.CombatUtils.IsHostileTarget(attacker, child)
			and not child:GetAttribute("GrabLocked")
			and not child:GetAttribute("IsShadowClone")
		then
			local hum = child:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(child)
			if hum and hum.Health > 0 and tRoot then
				local delta = tRoot.Position - originPos
				if delta.Magnitude <= maxDist then
					local along = delta:Dot(dir)
					if along >= -4 then
						local perp = (delta - dir * math.max(0, along)).Magnitude
						if perp <= 22 then
							local score = perp * 2.2 + delta.Magnitude * 0.25
							if score < bestScore then
								bestScore = score
								best = child
							end
						end
					end
				end
			end
		end
	end
	return best
end

local function clearFuumaWireState(character: Model, projIdOpt: string?)
	local cur = activeFuumaWireByChar[character]
	if not cur then
		if character.Parent and character:GetAttribute("SasukeWireReady") ~= nil then
			character:SetAttribute("SasukeWireReady", nil)
		end
		return
	end
	if projIdOpt and cur.ProjId ~= projIdOpt then
		return
	end
	activeFuumaWireByChar[character] = nil
	if character.Parent then
		character:SetAttribute("SasukeWireReady", nil)
	end
end

local function registerFuumaWireState(character: Model, projId: string, duration: number)
	activeFuumaWireByChar[character] = {
		ProjId = projId,
		ExpiresAt = os.clock() + duration + 0.15,
		Redirected = false,
	}
	if character.Parent then
		character:SetAttribute("SasukeWireReady", true)
	end
	if not wireCleanupHooked[character] then
		wireCleanupHooked[character] = true
		character.Destroying:Connect(function()
			activeFuumaWireByChar[character] = nil
			wireCleanupHooked[character] = nil
		end)
	end
end

function SasukeSkills.HasPendingWire(character: Model): boolean
	local st = activeFuumaWireByChar[character]
	if not st or st.Redirected or os.clock() > st.ExpiresAt then
		if st and os.clock() > st.ExpiresAt then
			clearFuumaWireState(character, st.ProjId)
		end
		return false
	end
	return true
end

function SasukeSkills.TryRedirectFuuma(
	ctx: any,
	_player: Player,
	character: Model,
	initialAimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent
): boolean
	local st = activeFuumaWireByChar[character]
	if not st or st.Redirected or os.clock() > st.ExpiresAt then
		clearFuumaWireState(character, nil)
		return false
	end

	local root = getRoot(character)
	local projPos = ctx.ProjectileService.GetPos(st.ProjId)
	if not root or not projPos or not ctx.ProjectileService.IsAlive(st.ProjId) then
		clearFuumaWireState(character, st.ProjId)
		return false
	end

	local aimDir = if initialAimDir and initialAimDir.Magnitude > 0.05 then initialAimDir.Unit else root.CFrame.LookVector
	local targetModel = findMouseOrAimEnemy(ctx, character, root.Position, aimDir, targetHint, 115)

	local newDir: Vector3
	if targetModel then
		local tRoot = getRoot(targetModel)
		if tRoot and (tRoot.Position - projPos).Magnitude > 0.05 then
			newDir = (tRoot.Position - projPos).Unit
		else
			newDir = aimDir
		end
	else
		local fallbackPoint = root.Position + aimDir * 58
		local toPoint = fallbackPoint - projPos
		newDir = if toPoint.Magnitude > 0.05 then toPoint.Unit else aimDir
	end

	local redirectSpeed = 86
	local redirectDist = 78
	local ok, curPos, finalDir, remDist = ctx.ProjectileService.Redirect(st.ProjId, newDir, redirectDist, redirectSpeed)
	if not ok or not curPos or not finalDir or not remDist then
		clearFuumaWireState(character, st.ProjId)
		return false
	end

	st.Redirected = true
	character:SetAttribute("SasukeWireReady", nil)

	local toProjFlat = safeFlatDir(curPos - root.Position)
	root.CFrame = ctx.SafeLookAt(root.Position, toProjFlat)

	local remDur = remDist / redirectSpeed
	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "SasukeWirePull",
		Duration = 0.24,
		Windup = 0.07,
	})
	vfxRemote:FireAllClients("SasukeFuumaRedirect", {
		ProjId = st.ProjId,
		Character = character,
		OriginPos = curPos,
		NewDir = finalDir,
		Distance = remDist,
		Duration = remDur,
	})
	return true
end

-- 1: Técnica de Shuriken (Toque = leque shotgun de 6 kunais/shurikens; Segurar = Fūma Shuriken com mira + fio ao reativar)
function SasukeSkills.ExecuteSasukeShuriken(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	if not root then
		return
	end

	local holdThreshold = 0.26
	local throwRec = 0.18
	local cast = ctx.BeginCast(player, character, "SasukeShuriken", slotIndex, skill.Cooldown, holdThreshold + 0.55, initialAimDir)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "SasukeShuriken",
		Duration = holdThreshold + 0.22,
		Windup = holdThreshold,
	})

	task.spawn(function()
		local waitEnd = os.clock() + holdThreshold
		while os.clock() < waitEnd do
			if not ctx.IsCastAlive(player, character, cast) or cast.Released then
				break
			end
			RunService.Heartbeat:Wait()
		end

		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local curRoot = getRoot(character)
		if not curRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

		local baseAim = ctx.GetSkillAimDirection(character, cast)
		local horizFwd = safeFlatDir(baseAim)
		if not cast.IsAirborne then
			curRoot.CFrame = ctx.SafeLookAt(curRoot.Position, horizFwd)
		end

		local isFuumaHold = not cast.Released
		if not isFuumaHold then
			vfxRemote:FireAllClients("SkillCast", {
				Character = character,
				SkillId = "SasukeShotgunThrow",
				Duration = 0.26,
				Windup = 0.08,
			})

			local spreadYawDeg = { -18, -10.5, -3.5, 3.5, 10.5, 18 }
			local spreadPitchDeg = { -2.2, 1.8, -0.8, 0.8, -1.8, 2.2 }
			local startBase = curRoot.Position + baseAim * 2.45 + Vector3.new(0, 0.42, 0)
			local volleyDist = 48
			local volleyDur = 0.62
			local volleySpeed = volleyDist / volleyDur
			local perHitDmg = math.max(1, math.round((skill.Damage or 24) / #spreadYawDeg))
			local batchVisual: { { ProjId: string, Origin: Vector3, Dir: Vector3, IsKunai: boolean } } = {}

			local baseCF = CFrame.lookAt(startBase, startBase + baseAim)
			for idx = 1, #spreadYawDeg do
				local yawRad = math.rad(spreadYawDeg[idx])
				local pitchRad = math.rad(spreadPitchDeg[idx])
				local pDir = (baseCF * CFrame.Angles(pitchRad, yawRad, 0)).LookVector
				local pOrigin = startBase + baseCF.RightVector * ((idx - 3.5) * 0.46)
				local projId = ctx.ProjectileService.NextId("SasukeThrow")
				local isKunai = (idx % 2 == 0)

				table.insert(batchVisual, {
					ProjId = projId,
					Origin = pOrigin,
					Dir = pDir,
					IsKunai = isKunai,
				})

				ctx.ProjectileService.Spawn({
					Id = projId,
					Owner = character,
					OriginalLauncher = character,
					SkillId = "SasukeShuriken",
					ActivationId = cast.ActivationId,
					Category = ctx.CombatUtils.DamageCategories.Physical,
					IsMetal = true,
					IsAntiMagic = false,
					Origin = pOrigin,
					Direction = pDir,
					Speed = volleySpeed,
					MaxDistance = volleyDist,
					HitboxSize = Vector3.new(2.2, 2.2, 2.5),
					ClashRadius = 1.0,
					DebugColor = Color3.fromRGB(165, 210, 255),
					Damage = perHitDmg,
					GuardBreak = false,
					StunDuration = 0.36,
					Heavy = false,
					PushHoriz = 12,
					PushUp = 2,
					PushDur = 0.10,
					BlockPushHoriz = 4,
					CheckWorld = true,
					BreakTier = "Light",
					PierceDestructible = false,
					CarveRadius = 2.4,
					VfxRemote = vfxRemote,
					ApplyPushFn = ctx.ApplyPush,
					OnCancelled = function(endPos: Vector3, _reason: string)
						vfxRemote:FireAllClients("SasukeShotgunProjEnd", {
							ProjId = projId,
							HitPos = endPos,
						})
					end,
				})
			end

			vfxRemote:FireAllClients("SasukeShotgunStart", {
				Character = character,
				StartPos = startBase,
				Distance = volleyDist,
				Duration = volleyDur,
				Items = batchVisual,
			})

			task.delay(throwRec, function()
				ctx.CleanupCast(player, character, cast)
			end)
			return
		end

		-- SEGURAR 1: Carrega Fūma Shuriken e arremessa com mira automática no alvo do mouse + redirecionamento por fio + grind em block
		vfxRemote:FireAllClients("SkillCast", {
			Character = character,
			SkillId = "SasukeFuumaThrow",
			Duration = 0.34,
			Windup = 0.12,
		})

		local startPos = curRoot.Position + baseAim * 2.8 + Vector3.new(0, 0.4, 0)
		local autoTarget = findMouseOrAimEnemy(ctx, character, curRoot.Position, baseAim, targetHint, 100)
		local flyDir = baseAim
		if autoTarget then
			local tRoot = getRoot(autoTarget)
			if tRoot and (tRoot.Position - startPos).Magnitude > 0.05 then
				flyDir = (tRoot.Position - startPos).Unit
			end
		end

		local fuumaDist = 84
		local fuumaSpeed = 64
		local fuumaDur = fuumaDist / fuumaSpeed
		local projId = ctx.ProjectileService.NextId("SasukeFuuma")
		local baseFuumaDmg = math.max(16, math.round((skill.Damage or 24) * 0.92))

		registerFuumaWireState(character, projId, fuumaDur + 0.9)

		local function spawnSasukeFuumaSegment(
			segOrigin: Vector3,
			segDir: Vector3,
			segDist: number,
			segSpeed: number,
			segActId: number?,
			overrideFullDmg: number?,
			ignoreSet: { [Model]: boolean }?
		)
			local stuckOnBlock = false
			ctx.ProjectileService.Spawn({
				Id = projId,
				Owner = character,
				OriginalLauncher = character,
				SkillId = "SasukeShuriken",
				ActivationId = segActId,
				Category = ctx.CombatUtils.DamageCategories.Physical,
				IsMetal = true,
				IsAntiMagic = false,
				Origin = segOrigin,
				Direction = segDir,
				Speed = segSpeed,
				MaxDistance = segDist,
				HitboxSize = Vector3.new(5.4, 3.0, 5.4),
				ClashRadius = 2.6,
				DebugColor = Color3.fromRGB(110, 195, 255),
				Damage = overrideFullDmg or baseFuumaDmg,
				GuardBreak = false,
				StunDuration = 0.85,
				Heavy = true,
				PushHoriz = 42,
				PushUp = 14,
				PushDur = 0.18,
				BlockPushHoriz = 16,
				CheckWorld = true,
				BreakTier = "Heavy",
				PierceDestructible = false,
				CarveRadius = 4.2,
				IgnoreTargets = ignoreSet,
				VfxRemote = vfxRemote,
				ApplyPushFn = ctx.ApplyPush,
				OnHitTarget = function(target: Model, curPos: Vector3, proj: any): boolean
					clearFuumaWireState(character, projId)
					local hitRoot = getRoot(target)
					local hitHum = target:FindFirstChildOfClass("Humanoid")
					if not hitRoot or not hitHum or hitHum.Health <= 0 then
						return true
					end

					local activeDir = if proj and proj.Dir.Magnitude > 0.05 then proj.Dir.Unit else segDir
					local fullDmg = overrideFullDmg or (baseFuumaDmg * ctx.CombatUtils.GetDamageMultiplier(character))

					if ctx.CombatUtils.TryTriggerPerfectDash(curPos, target, vfxRemote, false) then
						return true
					end
					if ctx.CombatUtils.GetDefenseCloneOwner(target) ~= nil then
						ctx.CombatUtils.NotifyDefenseCloneHit(target, 0.24)
						hitHum:TakeDamage(fullDmg)
						vfxRemote:FireAllClients("SkillHit", {
							Attacker = character,
							Target = target,
							SkillId = "SasukeShuriken",
							Damage = fullDmg,
							Heavy = true,
						})
						return true
					end

					local blockOrigin = CFrame.new(curPos - activeDir * 6.0)
					local isBlocked = ctx.CombatUtils.IsBlockingAttack(blockOrigin, target, hitRoot)
					if not isBlocked then
						hitHum:TakeDamage(fullDmg)
						ctx.ProgressionService.RegisterSkillHit(character, target, "SasukeShuriken", if proj then proj.ActivationId else segActId)
						ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 0.85)
						ctx.ApplyPush(hitRoot, safeFlatDir(activeDir), 42, 14, 0.18)
						vfxRemote:FireAllClients("SkillHit", {
							Attacker = character,
							Target = target,
							SkillId = "SasukeShuriken",
							Damage = fullDmg,
							Heavy = true,
						})
						vfxRemote:FireAllClients("SkillImpact", {
							Attacker = character,
							Target = target,
							SkillId = "SasukeShuriken",
							Duration = 0.20,
							Blocked = false,
						})
						return true
					end

					-- Inimigo bloqueou: Fūma Shuriken trava no escudo aplicando 20% em ticks;
					-- se soltar o block antes do fim, desprende causando os 80%+ restantes e continua sua trajetória normal!
					stuckOnBlock = true
					local remainingDist = if proj then math.max(14, proj.MaxDistance - proj.Traveled) else math.max(14, segDist * 0.5)
					local carrySpeed = if proj then proj.Speed else segSpeed
					local projActId = if proj then proj.ActivationId else segActId

					local stickDuration = 0.60
					local tickCount = 5
					local tickInterval = stickDuration / tickCount
					local maxBlockedDmg = fullDmg * ctx.Constants.Combat.BlockDamageMultiplier
					local perTickDmg = maxBlockedDmg / tickCount

					vfxRemote:FireAllClients("SasukeFuumaStick", {
						ProjId = projId,
						Target = target,
						AimDir = activeDir,
						Duration = stickDuration + 0.08,
					})

					task.spawn(function()
						local dealtDmg = 0
						local releasedBlock = false

						local function isStillBlockingTarget(): boolean
							if not character.Parent or not target.Parent or not hitRoot.Parent or hitHum.Health <= 0 then
								return false
							end
							if ctx.StateManager.GetState(target) ~= ctx.Constants.States.Blocking then
								return false
							end
							return ctx.CombatUtils.IsBlockingAttack(CFrame.new(hitRoot.Position - activeDir * 6.0), target, hitRoot)
						end

						for _tick = 1, tickCount do
							if not character.Parent or not target.Parent or not hitRoot.Parent or hitHum.Health <= 0 then
								break
							end
							if not isStillBlockingTarget() then
								releasedBlock = true
								break
							end

							local stepDmg = math.min(perTickDmg, math.max(0, maxBlockedDmg - dealtDmg))
							if stepDmg > 0 and hitHum.Health > 1 then
								local applied = math.min(stepDmg, hitHum.Health - 1)
								if applied > 0 then
									hitHum:TakeDamage(applied)
									dealtDmg += applied
								end
							end
							ctx.ApplyPush(hitRoot, safeFlatDir(activeDir), 4, 0, 0.08)
							vfxRemote:FireAllClients("BlockedHit", {
								Attacker = character,
								Target = target,
								Damage = stepDmg,
							})
							vfxRemote:FireAllClients("SkillImpact", {
								Attacker = character,
								Target = target,
								SkillId = "SasukeShuriken",
								Duration = 0.12,
								Blocked = true,
							})
							vfxRemote:FireAllClients("SasukeFuumaGrindTick", {
								Target = target,
								AimDir = activeDir,
							})

							local waitEnd = os.clock() + tickInterval
							while os.clock() < waitEnd do
								RunService.Heartbeat:Wait()
								if not target.Parent or not hitRoot.Parent or hitHum.Health <= 0 then
									break
								end
								if not isStillBlockingTarget() then
									releasedBlock = true
									break
								end
							end
							if releasedBlock or not target.Parent or not hitRoot.Parent or hitHum.Health <= 0 then
								break
							end
						end

						if releasedBlock and character.Parent and target.Parent and hitRoot.Parent and hitHum.Health > 0 then
							local remainingDmg = math.max(0, fullDmg - dealtDmg)
							if remainingDmg > 0 then
								hitHum:TakeDamage(remainingDmg)
							end
							ctx.ProgressionService.RegisterSkillHit(character, target, "SasukeShuriken", projActId)
							ctx.StateManager.SetState(target, ctx.Constants.States.Stunned, 0.85)
							ctx.ApplyPush(hitRoot, safeFlatDir(activeDir), 42, 14, 0.18)
							vfxRemote:FireAllClients("SkillHit", {
								Attacker = character,
								Target = target,
								SkillId = "SasukeShuriken",
								Damage = remainingDmg,
								Heavy = true,
							})
							vfxRemote:FireAllClients("SkillImpact", {
								Attacker = character,
								Target = target,
								SkillId = "SasukeShuriken",
								Duration = 0.22,
								Blocked = false,
							})

							local continueOrigin = hitRoot.Position + activeDir * 1.6
							local continueDur = remainingDist / math.max(1, carrySpeed)
							local nextIgnore: { [Model]: boolean } = {}
							if ignoreSet then
								for m, v in ignoreSet do
									nextIgnore[m] = v
								end
							end
							nextIgnore[target] = true

							vfxRemote:FireAllClients("SasukeFuumaStart", {
								ProjId = projId,
								Character = character,
								StartPos = continueOrigin,
								AimDir = activeDir,
								Distance = remainingDist,
								Duration = continueDur,
							})
							spawnSasukeFuumaSegment(continueOrigin, activeDir, remainingDist, carrySpeed, projActId, fullDmg, nextIgnore)
							return
						end

						vfxRemote:FireAllClients("SasukeFuumaEnd", {
							ProjId = projId,
							HitPos = if hitRoot.Parent then (hitRoot.Position - activeDir * 1.15) else curPos,
						})
					end)

					return true
				end,
				OnCancelled = function(endPos: Vector3, reason: string)
					if stuckOnBlock and reason == "TargetHit" then
						return
					end
					clearFuumaWireState(character, projId)
					vfxRemote:FireAllClients("SasukeFuumaEnd", {
						ProjId = projId,
						HitPos = endPos,
					})
				end,
			})
		end

		spawnSasukeFuumaSegment(startPos, flyDir, fuumaDist, fuumaSpeed, cast.ActivationId, nil, nil)

		vfxRemote:FireAllClients("SasukeFuumaStart", {
			ProjId = projId,
			Character = character,
			StartPos = startPos,
			AimDir = flyDir,
			Distance = fuumaDist,
			Duration = fuumaDur,
		})

		task.delay(0.22, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 2: Estilo Fogo: Jutsu Bola de Fogo (esfera gigante explosiva em área com GuardBreak, Status Fire 15/5s e Destruição)
function SasukeSkills.ExecuteFireballJutsu(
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

	local windupTime = 0.42
	local recoveryTime = 0.24
	local totalDur = windupTime + recoveryTime
	local cast = ctx.BeginCast(player, character, "FireballJutsu", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "FireballJutsu",
		Duration = totalDur,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local curRoot = getRoot(character)
		if not curRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		if not cast.IsAirborne then
			curRoot.CFrame = ctx.SafeLookAt(curRoot.Position, safeFlatDir(aimDir))
		end

		local startPos = curRoot.Position + aimDir * 3.2 + Vector3.new(0, 1.3, 0)
		local range = 78
		local speed = 64
		local flyDur = range / speed
		local explodeRadius = 12.5
		local fbDmg = skill.Damage or 24

		local function launchFireballProjectile(
			projOwner: Model,
			launcher: Model,
			origin: Vector3,
			dir: Vector3,
			reflectCount: number,
			activationId: number?
		)
			local projId = ctx.ProjectileService.NextId("Fireball")
			local detonated = false

			local function detonateAt(centerPos: Vector3)
				if detonated then
					return
				end
				detonated = true

				vfxRemote:FireAllClients("SasukeFireballExplode", {
					ProjId = projId,
					Character = projOwner,
					HitPos = centerPos,
					Radius = explodeRadius,
				})

				if ctx.DestructionService then
					ctx.DestructionService.TriggerImpact({
						Position = centerPos,
						Direction = dir,
						Radius = 10.5,
						Power = 96,
						Tier = "Shatter",
						Cause = "FireballJutsu",
						Attacker = projOwner,
						VfxRemote = vfxRemote,
						IgnoreCooldown = true,
					})
				end

				local aoeCF = CFrame.new(centerPos)
				local aoeBox = Vector3.new(explodeRadius * 2, explodeRadius * 2, explodeRadius * 2)
				ctx.HitboxDebugger.EmitBox(vfxRemote, aoeCF, aoeBox, Color3.fromRGB(255, 115, 30), 0.24)

				local rawHits = ctx.CollectModelsInOrientedBox(projOwner, aoeCF, aoeBox)
				local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(centerPos, rawHits)
				for _, target in hits do
					local tRoot = getRoot(target)
					if not tRoot or (tRoot.Position - centerPos).Magnitude > (explodeRadius + 2.2) then
						continue
					end
					if not ctx.CombatUtils.HasWorldLineOfSight(centerPos + Vector3.new(0, 0.5, 0), tRoot.Position, { projOwner, target }) then
						continue
					end
					local away = tRoot.Position - centerPos
					local pushDir = if away.Magnitude > 0.05 then safeFlatDir(away) else safeFlatDir(dir)
					ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, projOwner, target, CFrame.new(centerPos), vfxRemote, {
						SkillId = "FireballJutsu",
						ActivationId = activationId,
						Damage = fbDmg,
						GuardBreak = true,
						StunDuration = 0.92,
						PushDir = pushDir,
						PushHoriz = 64,
						PushUp = 26,
						PushDur = 0.24,
						Heavy = true,
						IsAreaAttack = true,
						StatusEffect = "Fire",
						StatusEffectOpts = { SourceSkillId = "FireballJutsu" },
					})
				end
			end

			vfxRemote:FireAllClients("SasukeFireballStart", {
				ProjId = projId,
				Character = projOwner,
				StartPos = origin,
				AimDir = dir,
				Distance = range,
				Duration = flyDur,
			})

			ctx.ProjectileService.Spawn({
				Id = projId,
				Owner = projOwner,
				OriginalLauncher = launcher,
				SkillId = "FireballJutsu",
				ActivationId = activationId,
				Category = ctx.CombatUtils.DamageCategories.MagicEnergy,
				IsAntiMagic = false,
				ReflectCount = reflectCount,
				Origin = origin,
				Direction = dir,
				Speed = speed,
				MaxDistance = range,
				HitboxSize = Vector3.new(7.4, 7.4, 7.4),
				ClashRadius = 4.2,
				DebugColor = Color3.fromRGB(255, 115, 30),
				Damage = fbDmg,
				GuardBreak = true,
				StunDuration = 0.92,
				Heavy = true,
				PushHoriz = 64,
				PushUp = 26,
				PushDur = 0.24,
				CheckWorld = true,
				BreakTier = "Shatter",
				PierceDestructible = false,
				CarveRadius = 6.0,
				VfxRemote = vfxRemote,
				ApplyPushFn = ctx.ApplyPush,
				OnHitTarget = function(_target: Model, curPos: Vector3): boolean
					detonateAt(curPos)
					return true
				end,
				OnHitWorld = function(hitPos: Vector3): boolean
					detonateAt(hitPos)
					return true
				end,
				OnReflect = function(defender: Model, reflectOrigin: Vector3, reflectDir: Vector3, nextReflect: number, origLauncher: Model?)
					launchFireballProjectile(defender, origLauncher or launcher, reflectOrigin, reflectDir, nextReflect, nil)
				end,
				OnCancelled = function(endPos: Vector3, reason: string)
					if reason ~= "Reflected" then
						detonateAt(endPos)
					else
						vfxRemote:FireAllClients("SasukeFireballExplode", {
							ProjId = projId,
							Character = projOwner,
							HitPos = endPos,
							Radius = 5.0,
						})
					end
				end,
			})
		end

		launchFireballProjectile(character, character, startPos, aimDir, 0, cast.ActivationId)

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 3: Chidori (padrão Rasengan: carrega na mão esquerda, +30% velocidade por 5s, quebra defesa e paralisa 1,5s sem repulsão espiral)
function SasukeSkills.ExecuteChidori(
	ctx: any,
	player: Player,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	local attHum = character:FindFirstChildOfClass("Humanoid")
	if not root or not attHum then
		return
	end

	local formTime = 2.20
	local holdDuration = 5.0

	local cast = ctx.BeginCast(player, character, "Chidori", slotIndex, skill.Cooldown, formTime + 0.25, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	local formHoldBV: BodyVelocity? = nil
	if not cast.IsAirborne then
		root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
		local bv = Instance.new("BodyVelocity")
		bv.Name = "ChidoriFormAnchor"
		bv.Velocity = Vector3.zero
		bv.MaxForce = Vector3.new(1e5, 0, 1e5)
		bv.Parent = root
		Debris:AddItem(bv, formTime + 0.1)
		formHoldBV = bv
	end

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "Chidori",
		Duration = formTime,
		Windup = formTime,
	})

	task.spawn(function()
		local formEnd = os.clock() + formTime
		while os.clock() < formEnd do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			RunService.Heartbeat:Wait()
		end
		if formHoldBV and formHoldBV.Parent then
			formHoldBV:Destroy()
		end
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local curRoot = getRoot(character)
		if not curRoot or attHum.Health <= 0 then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local chidoriActId = cast.ActivationId
		ctx.ReleaseAirHold(cast)
		character:SetAttribute("ChidoriActive", true)
		ctx.CleanupCast(player, character, cast)

		vfxRemote:FireAllClients("ChidoriReady", {
			Character = character,
			Duration = holdDuration,
		})

		local m1Size = ctx.Constants.Combat.M1HitboxSize
		local m1Offset = CFrame.new(ctx.Constants.Combat.M1HitboxOffset)
		local hitboxPart = ctx.CreateAttachedHitbox(
			character,
			curRoot,
			m1Offset,
			m1Size,
			"Block",
			Color3.fromRGB(92, 205, 255),
			holdDuration,
			"Chidori",
			vfxRemote
		)

		local holdStart = os.clock()
		local hitTarget: Model? = nil
		local interrupted = false

		while (os.clock() - holdStart) < holdDuration do
			RunService.Heartbeat:Wait()
			if not character.Parent or not curRoot.Parent or attHum.Health <= 0 then
				interrupted = true
				break
			end
			if character:GetAttribute("GrabLocked") then
				interrupted = true
				break
			end
			local curState = ctx.StateManager.GetState(character)
			if curState == ctx.Constants.States.Stunned or curState == ctx.Constants.States.Ragdolled then
				interrupted = true
				break
			end

			local parts = Workspace:GetPartsInPart(hitboxPart, ctx.ExcludeAttacker(character))
			local found = ctx.FindValidEnemyFromParts(parts, character)
			if found then
				hitTarget = found
				break
			end
		end

		if hitboxPart.Parent then
			hitboxPart:Destroy()
		end
		if curRoot.Parent then
			ctx.ClearAttachedHitbox(vfxRemote, curRoot, "Chidori")
		end

		character:SetAttribute("ChidoriActive", nil)
		if character.Parent and attHum.Health > 0 and ctx.StateManager.GetState(character) == ctx.Constants.States.Idle then
			ctx.StateManager.SetState(character, ctx.Constants.States.Idle)
		end

		if not hitTarget then
			vfxRemote:FireAllClients("ChidoriExpire", {
				Character = character,
				Shrink = not interrupted,
			})
			return
		end

		vfxRemote:FireAllClients("ChidoriExpire", {
			Character = character,
			Shrink = false,
		})

		local tHum = hitTarget:FindFirstChildOfClass("Humanoid")
		local tRoot = getRoot(hitTarget)
		if not curRoot.Parent or not tHum or tHum.Health <= 0 or not tRoot then
			return
		end

		if ctx.CombatUtils.TryTriggerSuperSpeedDodge(curRoot, hitTarget, vfxRemote, false) then
			return
		end

		local isDefClone = ctx.CombatUtils.GetDefenseCloneOwner(hitTarget) ~= nil
		if isDefClone then
			ctx.CombatUtils.NotifyDefenseCloneHit(hitTarget, 0.20)
			tHum:TakeDamage(skill.Damage or 28)
			vfxRemote:FireAllClients("SkillImpact", {
				Attacker = character,
				Target = hitTarget,
				SkillId = "Chidori",
				Duration = 0.24,
				Blocked = false,
			})
			return
		end

		local strikeDir = safeFlatDir(curRoot.CFrame.LookVector)
		if ctx.DestructionService then
			ctx.DestructionService.TriggerImpact({
				Position = tRoot.Position,
				Direction = strikeDir,
				Radius = 7.4,
				Power = 90,
				Tier = "Shatter",
				Cause = "Chidori",
				Attacker = character,
				VfxRemote = vfxRemote,
			})
		end

		local blocked = ctx.CombatUtils.IsBlockingAttack(curRoot, hitTarget, tRoot)
		if blocked then
			local bDmg = ctx.CombatUtils.ApplyBlockedDamage(tHum, skill.Damage or 28, true)
			tRoot.AssemblyLinearVelocity = Vector3.zero
			ctx.StatusEffectService.TriggerElementalHit(hitTarget, character, "Lightning", vfxRemote)
			ctx.StatusEffectService.Apply(hitTarget, character, "Paralyze", {
				Duration = 1.5,
				SourceSkillId = "Chidori",
				SkipElementalTrigger = true,
			})
			ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.5, true)
			ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "Chidori", chidoriActId)
			vfxRemote:FireAllClients("SkillImpact", {
				Attacker = character,
				Target = hitTarget,
				SkillId = "Chidori",
				Duration = 0.24,
				Blocked = true,
			})
			vfxRemote:FireAllClients("GuardBreak", {
				Attacker = character,
				Target = hitTarget,
				Damage = bDmg,
				Duration = 1.5,
			})
			vfxRemote:FireAllClients("ChidoriImpact", {
				Attacker = character,
				Target = hitTarget,
				Position = tRoot.Position,
				AimDir = strikeDir,
			})
			return
		end

		local dmg = (skill.Damage or 28) * ctx.CombatUtils.GetDamageMultiplier(character)
		tHum:TakeDamage(dmg)
		ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "Chidori", chidoriActId)
		tRoot.AssemblyLinearVelocity = Vector3.zero
		ctx.ApplyPush(tRoot, strikeDir, 14, 0, 0.08, true)

		if tHum.Health > 0 then
			ctx.StatusEffectService.TriggerElementalHit(hitTarget, character, "Lightning", vfxRemote)
			ctx.StatusEffectService.Apply(hitTarget, character, "Paralyze", {
				Duration = 1.5,
				SourceSkillId = "Chidori",
				SkipElementalTrigger = true,
			})
			ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, 1.5, true)
		end

		vfxRemote:FireAllClients("SkillImpact", {
			Attacker = character,
			Target = hitTarget,
			SkillId = "Chidori",
			Duration = 0.26,
			Blocked = false,
		})
		vfxRemote:FireAllClients("ChidoriImpact", {
			Attacker = character,
			Target = hitTarget,
			Position = tRoot.Position,
			AimDir = strikeDir,
		})
		vfxRemote:FireAllClients("SkillHit", {
			Attacker = character,
			Target = hitTarget,
			SkillId = "Chidori",
			Damage = dmg,
			Heavy = true,
		})
	end)
end

-- 4: Rajada de Leões / Shishi Rendan (chute ascendente -> Kage Buyō atrás no ar -> combo aéreo -> chute de calcanhar esmagando no chão)
function SasukeSkills.ExecuteShishiRendan(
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

	local windupTime = 0.08
	local burstTime = 0.14
	local dashTime = 0.44
	local recoveryTime = 0.18
	local maxApproachDuration = windupTime + dashTime + recoveryTime + 0.20

	local cast = ctx.BeginCast(player, character, "ShishiRendan", slotIndex, skill.Cooldown, maxApproachDuration, initialAimDir, true)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "ShishiRendan",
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
			SkillId = "ShishiRendan",
			DashSpeed = ctx.Constants.Movement.SprintSpeed * 1.18,
			DashTime = dashTime,
			InitialBurstSpeed = ctx.Constants.Movement.DashSpeed,
			InitialBurstTime = burstTime,
			Width = 4.2,
			Height = 6.0,
			BackPad = 1.5,
			EndPad = ctx.Constants.Combat.M1HitboxSize.Z,
			DebugColor = Color3.fromRGB(78, 152, 255),
			BVName = "ShishiApproachDash",
			StopOnHit = true,
			DashStartData = {
				BurstTime = burstTime,
				RunSpeed = ctx.Constants.Movement.SprintSpeed * 1.18,
			},
			OnFinish = function(hitTarget: Model?, approachOrigin: CFrame, dashDir: Vector3)
				if not hitTarget then
					vfxRemote:FireAllClients("SkillStop", {
						Character = character,
						SkillId = "ShishiRendan",
						Recovery = recoveryTime,
					})
					ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
					task.delay(recoveryTime, function()
						ctx.CleanupCast(player, character, cast)
					end)
					return
				end

				local currentRoot = getRoot(character)
				local targetHumanoid = hitTarget:FindFirstChildOfClass("Humanoid")
				local targetRoot = getRoot(hitTarget)
				if not currentRoot or not targetHumanoid or targetHumanoid.Health <= 0 or not targetRoot then
					ctx.CleanupCast(player, character, cast)
					return
				end

				if ctx.CombatUtils.IsBlockingAttack(approachOrigin, hitTarget, targetRoot) then
					local bDmg = ctx.CombatUtils.ApplyBlockedDamage(targetHumanoid, skill.Damage or 32, false)
					ctx.ApplyPush(targetRoot, safeFlatDir(dashDir), 18, 0, 0.12)
					vfxRemote:FireAllClients("BlockedHit", {
						Attacker = character,
						Target = hitTarget,
						Damage = bDmg,
						Style = "Punch",
					})
					vfxRemote:FireAllClients("SkillStop", {
						Character = character,
						SkillId = "ShishiRendan",
						Recovery = recoveryTime,
					})
					ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, recoveryTime)
					task.delay(recoveryTime, function()
						ctx.CleanupCast(player, character, cast)
					end)
					return
				end

				ctx.ReleaseAirHold(cast)
				character:SetAttribute("SkillFreeAim", false)
				character:SetAttribute("GrabLocked", true)
				hitTarget:SetAttribute("GrabLocked", true)

				local flatFwd = safeFlatDir(dashDir)
				local originCF = CFrame.lookAt(currentRoot.Position, currentRoot.Position + flatFwd)
				local victimStartCF = targetRoot.CFrame
				local totalDur = ctx.GrabPaths.ShishiRendanTotalDuration
				local F = ctx.GrabPaths.ShishiRendanFractions
				local finisherTime = totalDur * F.HeelSmash

				local rayExclude: { Instance } = { character, hitTarget }
				for _, child in Workspace:GetChildren() do
					if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
						table.insert(rayExclude, child)
					end
				end
				local slamProbe = (originCF * CFrame.new(0, 4, -8.5)).Position
				local floorOp = RaycastParams.new()
				floorOp.FilterType = Enum.RaycastFilterType.Exclude
				floorOp.FilterDescendantsInstances = rayExclude
				local floorHit = Workspace:Raycast(slamProbe, Vector3.new(0, -44, 0), floorOp)
				local groundDropY = if floorHit
					then math.clamp((floorHit.Position.Y + 3.0) - originCF.Position.Y, -24, 2)
					else 0

				local attHum = character:FindFirstChildOfClass("Humanoid")
				local prevAttAR = if attHum then attHum.AutoRotate else true
				local prevTgtAR = targetHumanoid.AutoRotate
				if attHum then
					attHum.AutoRotate = false
				end
				targetHumanoid.AutoRotate = false

				currentRoot.AssemblyLinearVelocity = Vector3.zero
				targetRoot.AssemblyLinearVelocity = Vector3.zero
				currentRoot.Anchored = true
				targetRoot.Anchored = true
				currentRoot.CFrame = originCF

				ctx.StateManager.SetState(character, ctx.Constants.States.Attacking, totalDur + 0.1)
				ctx.StateManager.SetState(hitTarget, ctx.Constants.States.Stunned, finisherTime + 1.15)

				vfxRemote:FireAllClients("GrabCutscene", {
					Attacker = character,
					Target = hitTarget,
					SkillId = "ShishiRendan",
					OriginCF = originCF,
					VictimStartCF = victimStartCF,
					ExplosionTime = finisherTime,
					Duration = totalDur,
					GroundDropY = groundDropY,
				})

				local function unlockAtt()
					if character.Parent then
						character:SetAttribute("GrabLocked", nil)
					end
					if attHum and attHum.Parent then
						attHum.AutoRotate = prevAttAR
					end
					if currentRoot.Parent then
						currentRoot.Anchored = false
						currentRoot.AssemblyLinearVelocity = Vector3.zero
					end
					if character.Parent then
						ctx.CombatUtils.RestoreUprightRoot(character)
					end
				end
				local function unlockTgt()
					if hitTarget and hitTarget.Parent then
						hitTarget:SetAttribute("GrabLocked", nil)
					end
					if targetHumanoid.Parent then
						targetHumanoid.AutoRotate = prevTgtAR
					end
					if targetRoot.Parent then
						targetRoot.Anchored = false
					end
					if hitTarget and hitTarget.Parent then
						ctx.CombatUtils.RestoreUprightRoot(hitTarget)
					end
				end

				local grabStart = os.clock()
				local hitMask = { false, false, false, false }
				local beats = {
					totalDur * F.Launcher,
					totalDur * F.AirPunch1,
					totalDur * F.AirPunch2,
					finisherTime,
				}
				local beatDamages = { 7, 5, 6, 14 }
				local victimReleased = false
				local cutsceneEnded = false
				local hbConn: RBXScriptConnection? = nil

				hbConn = RunService.Heartbeat:Connect(function()
					local elapsed = os.clock() - grabStart
					if not character.Parent or not hitTarget.Parent or (attHum and attHum.Health <= 0) then
						if hbConn then
							hbConn:Disconnect()
							hbConn = nil
						end
						if not cutsceneEnded then
							cutsceneEnded = true
							unlockTgt()
							unlockAtt()
							ctx.CleanupCast(player, character, cast)
						end
						return
					end

					if currentRoot.Parent then
						currentRoot.CFrame = ctx.GrabPaths.GetShishiRendanAttackerCFrame(originCF, elapsed, totalDur, groundDropY)
						currentRoot.AssemblyLinearVelocity = Vector3.zero
					end

					for bIdx, tBeat in beats do
						if not hitMask[bIdx] and elapsed >= tBeat then
							hitMask[bIdx] = true
							local isLast = (bIdx == #beats)
							local dmg = beatDamages[bIdx]
							if targetHumanoid.Parent and targetHumanoid.Health > 0 then
								if not isLast and targetHumanoid.Health > 1 then
									targetHumanoid:TakeDamage(math.min(dmg, targetHumanoid.Health - 1))
								elseif isLast then
									targetHumanoid:TakeDamage(dmg)
								end
								ctx.ProgressionService.RegisterSkillHit(character, hitTarget, "ShishiRendan", cast.ActivationId)
								vfxRemote:FireAllClients("SkillHit", {
									Attacker = character,
									Target = hitTarget,
									SkillId = "ShishiRendan",
									Damage = dmg,
									Heavy = isLast,
								})
							end
							if isLast and ctx.DestructionService then
								local slamPos = (originCF * CFrame.new(0, groundDropY - 2.6, -8.5)).Position
								ctx.DestructionService.TriggerImpact({
									Position = slamPos,
									Direction = -Vector3.yAxis,
									Radius = 9.0,
									Power = 92,
									Tier = "Heavy",
									Cause = "ShishiRendan",
									Attacker = character,
									VfxRemote = vfxRemote,
								})
							end
						end
					end

					if elapsed < finisherTime and targetRoot.Parent then
						targetRoot.CFrame = ctx.GrabPaths.GetShishiRendanVictimCFrame(originCF, elapsed, victimStartCF, totalDur, groundDropY)
						targetRoot.AssemblyLinearVelocity = Vector3.zero
					elseif not victimReleased then
						victimReleased = true
						if targetRoot.Parent then
							targetRoot.CFrame = ctx.GrabPaths.GetShishiRendanVictimCFrame(originCF, finisherTime, victimStartCF, totalDur, groundDropY)
							targetRoot.AssemblyLinearVelocity = Vector3.zero
						end
						unlockTgt()
						if hitTarget.Parent and targetRoot.Parent and targetHumanoid.Parent and targetHumanoid.Health > 0 then
							targetRoot.AssemblyLinearVelocity = Vector3.zero
							ctx.CombatUtils.SlamAndPinTarget(character, hitTarget, targetRoot, vfxRemote, {
								PinDuration = 1.65,
								PeelDuration = 0.35,
								BonusImpactDamage = 0,
							})
						end
					end

					if elapsed >= totalDur then
						if hbConn then
							hbConn:Disconnect()
							hbConn = nil
						end
						if not cutsceneEnded then
							cutsceneEnded = true
							if not victimReleased then
								victimReleased = true
								unlockTgt()
							end
							unlockAtt()
							ctx.CleanupCast(player, character, cast)
						end
					end
				end)
			end,
		})
	end)
end

-- =========================================================================
-- [R] SHARINGAN (SASUKE): 30s ativo, 5 esquivas auto, visão de fumaça e cópia!
-- =========================================================================

type CopiedSharinganSkill = {
	SkillId: string,
	SkillName: string,
	SourceCharId: string,
	SourceSlot: number,
	SourceWasAwakened: boolean,
	Eval: any,
}

local sharinganTokens: { [Model]: number } = {}
local copiedSkillByCharacter: { [Model]: CopiedSharinganSkill } = {}

local function findSharinganCopyTarget(
	ctx: any,
	attacker: Model,
	originPos: Vector3,
	aimDir: Vector3,
	targetHint: Model?,
	maxDist: number
): Model?
	if
		targetHint
		and targetHint.Parent
		and targetHint ~= attacker
		and ctx.CombatUtils.IsHostileTarget(attacker, targetHint)
		and not targetHint:GetAttribute("IsShadowClone")
	then
		local hHum = targetHint:FindFirstChildOfClass("Humanoid")
		local hRoot = getRoot(targetHint)
		if hHum and hHum.Health > 0 and hRoot and (hRoot.Position - originPos).Magnitude <= maxDist then
			return targetHint
		end
	end

	local dir = if aimDir.Magnitude > 0.01 then aimDir.Unit else Vector3.new(0, 0, -1)
	local best: Model? = nil
	local bestScore = math.huge
	for _, child in Workspace:GetChildren() do
		if
			child:IsA("Model")
			and child ~= attacker
			and ctx.CombatUtils.IsHostileTarget(attacker, child)
			and not child:GetAttribute("IsShadowClone")
		then
			local hum = child:FindFirstChildOfClass("Humanoid")
			local tRoot = getRoot(child)
			if hum and hum.Health > 0 and tRoot then
				local delta = tRoot.Position - originPos
				if delta.Magnitude <= maxDist then
					local along = delta:Dot(dir)
					if along >= -4 then
						local perp = (delta - dir * math.max(0, along)).Magnitude
						if perp <= 24 then
							local score = perp * 2.2 + delta.Magnitude * 0.25
							if score < bestScore then
								bestScore = score
								best = child
							end
						end
					end
				end
			end
		end
	end
	return best
end

function SasukeSkills.DeactivateSharingan(
	ctx: any,
	actor: any,
	character: Model?,
	vfxRemote: RemoteEvent,
	startCooldownOnDeactivate: boolean?
)
	if character then
		sharinganTokens[character] = (sharinganTokens[character] or 0) + 1
		copiedSkillByCharacter[character] = nil
		if character.Parent then
			character:SetAttribute("SharinganActive", nil)
			character:SetAttribute("SharinganDodgesLeft", nil)
			character:SetAttribute("SharinganState", nil)
			character:SetAttribute("SharinganCopiedSkillId", nil)
			character:SetAttribute("SharinganCopiedSkillName", nil)
			character:SetAttribute("SharinganCopyReadyAt", nil)
			character:SetAttribute("SharinganCopyNoCursed", nil)
			character:SetAttribute("SharinganCopyNoSpecialVFX", nil)
			character:SetAttribute("SharinganExecutingCopy", nil)
			ctx.CombatUtils.ResetDodgeWeaveState(character)
			vfxRemote:FireAllClients("SharinganEnd", { Character = character })
		end
	end
	if startCooldownOnDeactivate and actor then
		ctx.StartCooldown(actor, "Sharingan", 5, 30, vfxRemote)
	end
end

function SasukeSkills.ExecuteSharingan(
	ctx: any,
	player: any,
	character: Model,
	skill: any,
	slotIndex: number,
	initialAimDir: Vector3?,
	targetHint: Model?,
	vfxRemote: RemoteEvent
)
	local root = getRoot(character)
	local hum = character:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end

	local lang = Localization.GetPlayerLanguage(player)

	local function notifyToast(title: string, subtitle: string)
		if typeof(player) == "Instance" and player:IsA("Player") and player.Parent then
			vfxRemote:FireClient(player, "ProgressionToast", {
				Kind = "Sharingan",
				Title = title,
				Subtitle = subtitle,
			})
		end
	end

	if character:GetAttribute("SharinganActive") == true then
		local copyReadyAt = character:GetAttribute("SharinganCopyReadyAt")
		if typeof(copyReadyAt) == "number" and os.clock() < copyReadyAt then
			return
		end

		local shState = (character:GetAttribute("SharinganState") :: string?) or "ReadyToCopy"
		local aimDir = if initialAimDir and initialAimDir.Magnitude > 0.05 then initialAimDir.Unit else root.CFrame.LookVector

		-- Step 3: already has a copied skill -> press/hold [R] to cast it ONCE
		if shState == "CopiedStored" then
			local stored = copiedSkillByCharacter[character]
			copiedSkillByCharacter[character] = nil
			character:SetAttribute("SharinganCopiedSkillId", nil)
			character:SetAttribute("SharinganCopiedSkillName", nil)
			character:SetAttribute("SharinganState", "Used")
			if not stored then
				notifyToast(Localization.T("Sharingan_Title", lang), Localization.T("Sharingan_NoStored", lang))
				return
			end

			local resolvedTarget = targetHint or findSharinganCopyTarget(ctx, character, root.Position, aimDir, targetHint, 120)
			vfxRemote:FireAllClients("SharinganCopiedUse", {
				Character = character,
				SkillId = stored.SkillId,
				SkillName = stored.SkillName,
			})

			ctx.ExecuteCopiedSkill(
				player,
				character,
				stored.SkillId,
				stored.SourceCharId,
				stored.SourceSlot,
				stored.SourceWasAwakened,
				aimDir,
				resolvedTarget,
				vfxRemote,
				stored.Eval
			)
			return
		end

		-- Limit: only 1 copied skill and 1 cast per Sharingan activation
		if shState == "Used" then
			notifyToast(Localization.T("Sharingan_Title", lang), Localization.T("Sharingan_LimitReached", lang))
			return
		end

		-- Step 2: Sharingan active -> press [R] aiming at an enemy to COPY (without casting yet)
		local target = findSharinganCopyTarget(ctx, character, root.Position, aimDir, targetHint, 120)
		if not target then
			notifyToast(Localization.T("Sharingan_Title", lang), Localization.T("Sharingan_NoTarget", lang))
			return
		end

		local lastSkillId = target:GetAttribute("LastSkillUsed") :: string?
		local lastCharId = target:GetAttribute("LastSkillCharId") :: string?
		local lastWasAwk = target:GetAttribute("LastSkillWasAwakened") == true
		local lastSlot = target:GetAttribute("LastSkillSlot") :: number?
		local lastSkillName = (target:GetAttribute("LastSkillName") :: string?) or (lastSkillId or "")

		local eval = ctx.SharinganCopyConfig.Evaluate(lastSkillId, lastCharId, lastWasAwk)
		if not eval.CanCopy or not lastSkillId then
			local localizedFallbackName = if lastSkillId and lastSkillId ~= ""
				then Localization.GetSkillName(lastSkillId, lastWasAwk, lastSkillName, lang)
				else lastSkillName
			local reasonMsg = if eval.ReasonKey
				then Localization.T(eval.ReasonKey, lang)
				else Localization.Format("Sharingan_CannotCopyGeneric", lang, localizedFallbackName)
			notifyToast(Localization.T("Sharingan_Title", lang), reasonMsg)
			return
		end

		local localizedSkillName = Localization.GetSkillName(lastSkillId, lastWasAwk, lastSkillName, lang)
		copiedSkillByCharacter[character] = {
			SkillId = lastSkillId,
			SkillName = localizedSkillName,
			SourceCharId = lastCharId or "Sasuke",
			SourceSlot = lastSlot or 1,
			SourceWasAwakened = lastWasAwk,
			Eval = eval,
		}
		character:SetAttribute("SharinganState", "CopiedStored")
		character:SetAttribute("SharinganCopiedSkillId", lastSkillId)
		character:SetAttribute("SharinganCopiedSkillName", localizedSkillName)
		character:SetAttribute("SharinganCopyReadyAt", os.clock() + 0.18)

		notifyToast(
			Localization.T("Sharingan_CopiedTitle", lang),
			Localization.Format("Sharingan_CopiedSub", lang, localizedSkillName)
		)
		vfxRemote:FireAllClients("SharinganCopy", {
			Character = character,
			Target = target,
			SkillId = lastSkillId,
			SkillName = localizedSkillName,
			WasAwakened = lastWasAwk,
		})
		return
	end

	-- Step 1: Activate Sharingan for 30s (30s cooldown starts ONLY when deactivated)
	local duration = 30.0
	local token = (sharinganTokens[character] or 0) + 1
	sharinganTokens[character] = token
	copiedSkillByCharacter[character] = nil

	character:SetAttribute("SharinganActive", true)
	character:SetAttribute("SharinganDodgesLeft", 5)
	character:SetAttribute("SharinganState", "ReadyToCopy")
	character:SetAttribute("SharinganCopiedSkillId", nil)
	character:SetAttribute("SharinganCopiedSkillName", nil)
	character:SetAttribute("SharinganCopyReadyAt", os.clock() + 0.22)
	ctx.CombatUtils.ResetDodgeWeaveState(character)

	vfxRemote:FireAllClients("SharinganStart", {
		Character = character,
		Duration = duration,
	})
	notifyToast(Localization.T("Sharingan_ActivatedTitle", lang), Localization.T("Sharingan_ActivatedSub", lang))

	task.spawn(function()
		local started = os.clock()
		while character.Parent and hum.Parent and hum.Health > 0 and sharinganTokens[character] == token do
			if character:GetAttribute("SharinganActive") ~= true then
				return
			end
			if (os.clock() - started) >= duration then
				break
			end
			task.wait(0.2)
		end

		if sharinganTokens[character] == token then
			SasukeSkills.DeactivateSharingan(ctx, player, character, vfxRemote, true)
		end
	end)
end

return SasukeSkills
