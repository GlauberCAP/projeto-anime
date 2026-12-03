--!strict

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GonSkills = {}

local function getRoot(character: Model): BasePart?
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	if f.Magnitude > 0.01 then
		return f.Unit
	end
	local fb = Vector3.new(fallback.X, 0, fallback.Z)
	return if fb.Magnitude > 0.01 then fb.Unit else Vector3.new(0, 0, -1)
end

-- 1: Jajanken: Pedra (carregamento dourado -> avanço + soco fortificado quebra-guarda)
function GonSkills.ExecuteJajankenRock(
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

	local windupTime = 0.48
	local strikeTime = 0.24
	local recoveryTime = 0.24
	local totalDur = windupTime + strikeTime + recoveryTime

	local cast = ctx.BeginCast(player, character, "JajankenRock", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "JajankenRock",
		Duration = totalDur,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local latestRoot = getRoot(character)
		if not latestRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local horizDir = flatUnit(aimDir, latestRoot.CFrame.LookVector)
		latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, horizDir)
		ctx.ApplyPush(latestRoot, horizDir, 40, 0, 0.14, true)

		local impactPos = latestRoot.Position + horizDir * 5.2
		vfxRemote:FireAllClients("JajankenRockImpact", {
			Position = impactPos,
			AimDir = horizDir,
		})

		local boxSize = Vector3.new(9.5, 7.6, 13.5)
		local boxCF = CFrame.lookAt(latestRoot.Position, latestRoot.Position + horizDir) * CFrame.new(0, 0.3, -7.0)
		ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(255, 195, 45), 0.26)

		local rawHits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
		local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(latestRoot.Position, rawHits)
		for _, target in hits do
			ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, latestRoot, vfxRemote, {
				SkillId = "JajankenRock",
				Damage = skill.Damage,
				GuardBreak = true,
				StunDuration = 1.15,
				PushDir = horizDir,
				PushHoriz = 96,
				PushUp = 30,
				PushDur = 0.28,
				Heavy = true,
			})
		end

		task.delay(strikeTime + recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 2: Jajanken: Papel (esfera de Nen emitida à distância que explode ao atingir alvo ou parede)
function GonSkills.ExecuteJajankenPaper(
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

	local windupTime = 0.36
	local recoveryTime = 0.26
	local totalDur = windupTime + recoveryTime
	local maxDistance = 64
	local projSpeed = 88
	local travelDur = maxDistance / projSpeed

	local cast = ctx.BeginCast(player, character, "JajankenPaper", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "JajankenPaper",
		Duration = totalDur,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local latestRoot = getRoot(character)
		if not latestRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local horizDir = flatUnit(aimDir, latestRoot.CFrame.LookVector)
		latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, horizDir)

		local startPos = latestRoot.Position + aimDir * 2.8 + Vector3.new(0, 0.3, 0)

		local function spawnPaperProj(ownerChar: Model, origLauncher: Model?, origPos: Vector3, dirVec: Vector3, reflectCount: number)
			local projId = ctx.ProjectileService.NextId("JajankenPaper")
			vfxRemote:FireAllClients("JajankenPaperStart", {
				ProjId = projId,
				StartPos = origPos,
				AimDir = dirVec,
				Distance = maxDistance,
				Duration = travelDur,
			})

			ctx.ProjectileService.Spawn({
				Id = projId,
				Owner = ownerChar,
				OriginalLauncher = origLauncher or ownerChar,
				SkillId = "JajankenPaper",
				ActivationId = if reflectCount == 0 then cast.ActivationId else nil,
				-- Jajanken Papel é projétil puro de NEN / ENERGIA ("MagicEnergy")
				Category = ctx.CombatUtils.DamageCategories.MagicEnergy,
				IsAntiMagic = false,
				ReflectCount = reflectCount,
				Origin = origPos,
				Direction = dirVec,
				Speed = projSpeed,
				MaxDistance = maxDistance,
				HitboxSize = Vector3.new(5.6, 5.6, 4.2),
				ClashRadius = 3.0,
				DebugColor = Color3.fromRGB(255, 175, 45),
				Damage = skill.Damage,
				GuardBreak = false,
				StunDuration = 0.80,
				Heavy = true,
				PushHoriz = 56,
				PushUp = 16,
				PushDur = 0.20,
				BlockPushHoriz = 18,
				CheckWorld = true,
				BreakTier = "Heavy",
				PierceDestructible = false,
				CarveRadius = 5.4,
				VfxRemote = vfxRemote,
				ApplyPushFn = ctx.ApplyPush,
				OnHitTarget = function(hitTarget: Model, hitPos: Vector3, proj: any): boolean
					local splashCF = CFrame.new(hitPos)
					local splashSize = Vector3.new(8.5, 8.5, 8.5)
					local splashRaw = ctx.CollectModelsInOrientedBox(ownerChar, splashCF, splashSize)
					local splashHits = ctx.CombatUtils.SortAndFilterDefenseBarriers(hitPos, splashRaw)
					if #splashHits == 0 then
						splashHits = { hitTarget }
					end
					for _, t in splashHits do
						ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, ownerChar, t, splashCF, vfxRemote, {
							SkillId = "JajankenPaper",
							Damage = skill.Damage,
							GuardBreak = false,
							StunDuration = 0.80,
							PushDir = dirVec,
							PushHoriz = 56,
							PushUp = 16,
							PushDur = 0.20,
							BlockPushHoriz = 18,
							Heavy = true,
							IsAreaAttack = (t ~= hitTarget),
							ActivationId = if proj then proj.ActivationId else nil,
						})
					end
					vfxRemote:FireAllClients("JajankenPaperEnd", {
						ProjId = projId,
						HitPos = hitPos,
					})
					return true
				end,
				OnHitWorld = function(hitPos: Vector3): boolean
					vfxRemote:FireAllClients("JajankenPaperEnd", {
						ProjId = projId,
						HitPos = hitPos,
					})
					return true
				end,
				OnCancelled = function(cancelPos: Vector3)
					vfxRemote:FireAllClients("JajankenPaperEnd", {
						ProjId = projId,
						HitPos = cancelPos,
					})
				end,
				OnReflect = function(defender, reflectOrigin, reflectDir, nextReflect, originalLauncher)
					spawnPaperProj(defender, originalLauncher, reflectOrigin, reflectDir, nextReflect)
				end,
			})
		end

		spawnPaperProj(character, character, startPos, aimDir, 0)

		task.delay(recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 3: Jajanken: Tesoura (lâmina longa de Nen dourada na mão direita com corte amplo)
function GonSkills.ExecuteJajankenScissors(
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

	local windupTime = 0.32
	local slashTime = 0.26
	local recoveryTime = 0.20
	local totalDur = windupTime + slashTime + recoveryTime
	local bladeRadius = 12.2

	local cast = ctx.BeginCast(player, character, "JajankenScissors", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "JajankenScissors",
		Duration = totalDur,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local latestRoot = getRoot(character)
		if not latestRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local horizDir = flatUnit(aimDir, latestRoot.CFrame.LookVector)
		latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, horizDir)
		ctx.ApplyPush(latestRoot, horizDir, 28, 0, 0.12, true)

		local boxSize = Vector3.new(15.5, 6.8, 13.5)
		local boxCF = CFrame.lookAt(latestRoot.Position, latestRoot.Position + horizDir) * CFrame.new(0, 0.3, -6.5)
		ctx.HitboxDebugger.EmitBox(vfxRemote, boxCF, boxSize, Color3.fromRGB(255, 220, 75), 0.22)

		local rawHits = ctx.CollectModelsInOrientedBox(character, boxCF, boxSize)
		local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(latestRoot.Position, rawHits)
		for _, target in hits do
			local tRoot = getRoot(target)
			if not tRoot then
				continue
			end
			local delta = tRoot.Position - latestRoot.Position
			local awayFlat = Vector3.new(delta.X, 0, delta.Z)
			if awayFlat.Magnitude > bladeRadius or math.abs(delta.Y) > 5.5 then
				continue
			end
			ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, latestRoot, vfxRemote, {
				SkillId = "JajankenScissors",
				Damage = skill.Damage,
				GuardBreak = false,
				StunDuration = 0.86,
				PushDir = horizDir,
				PushHoriz = 62,
				PushUp = 14,
				PushDur = 0.20,
				BlockPushHoriz = 20,
				Heavy = true,
			})
		end

		task.delay(slashTime + recoveryTime, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

-- 4: Erguer o Piso (vs Hisoka — arranca placa gigante da arena e lança destroços à frente)
function GonSkills.ExecuteFloorFlip(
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

	local windupTime = 0.28
	local flipTime = 0.34
	local recoveryTime = 0.24
	local totalDur = windupTime + flipTime + recoveryTime
	local flipDistance = 34

	local cast = ctx.BeginCast(player, character, "FloorFlip", slotIndex, skill.Cooldown, totalDur, initialAimDir)
	ctx.StartCooldown(player, skill.Id, slotIndex, skill.Cooldown, vfxRemote)

	vfxRemote:FireAllClients("SkillCast", {
		Character = character,
		SkillId = "FloorFlip",
		Duration = totalDur,
		Windup = windupTime,
	})

	task.spawn(function()
		task.wait(windupTime)
		if not ctx.IsCastAlive(player, character, cast) then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local latestRoot = getRoot(character)
		if not latestRoot then
			ctx.CleanupCast(player, character, cast)
			return
		end

		local aimDir = ctx.GetSkillAimDirection(character, cast)
		local horizDir = flatUnit(aimDir, latestRoot.CFrame.LookVector)
		latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, horizDir)

		-- Amostra cor e material reais do piso sob o Gon para erguer um pedaço coerente da arena
		local rayParams = RaycastParams.new()
		rayParams.FilterType = Enum.RaycastFilterType.Exclude
		local excluded: { Instance } = { character }
		for _, obj in Workspace:GetChildren() do
			if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then
				table.insert(excluded, obj)
			end
		end
		rayParams.FilterDescendantsInstances = excluded

		local groundRay = Workspace:Raycast(latestRoot.Position + horizDir * 5.0 + Vector3.new(0, 3, 0), Vector3.new(0, -18, 0), rayParams)
		local slabColor = Color3.fromRGB(132, 136, 144)
		local slabMaterial = Enum.Material.Slate
		local originPos = latestRoot.Position
		if groundRay and groundRay.Instance and groundRay.Instance:IsA("BasePart") then
			slabColor = groundRay.Instance.Color
			slabMaterial = groundRay.Instance.Material
			-- SpawnFloorFlip subtrai 2.8 de OriginCF.Position para apoiar a placa no chão
			originPos = Vector3.new(latestRoot.Position.X, groundRay.Position.Y + 2.8, latestRoot.Position.Z)
		end

		local originCF = CFrame.lookAt(originPos, originPos + horizDir)
		vfxRemote:FireAllClients("FloorFlip", {
			OriginCF = originCF,
			SlabColor = slabColor,
			SlabMaterial = slabMaterial,
			Distance = flipDistance,
			Duration = 0.85,
		})

		local waveBoxSize = Vector3.new(14, 11, flipDistance)
		local waveBoxCF = CFrame.lookAt(originPos, originPos + horizDir) * CFrame.new(0, 1.8, -flipDistance * 0.5)
		ctx.HitboxDebugger.EmitBox(vfxRemote, waveBoxCF, waveBoxSize, Color3.fromRGB(255, 190, 55), 0.28)
		if ctx.DestructionService then
			ctx.DestructionService.TriggerImpact({
				Position = originPos + horizDir * (flipDistance * 0.45),
				Direction = horizDir,
				Radius = 11.5,
				Power = 90,
				Tier = "Heavy",
				Cause = "FloorFlip",
				Attacker = character,
				VfxRemote = vfxRemote,
			})
		end

		local hitMap: { [Model]: boolean } = {}
		local launchDir = (horizDir * 0.65 + Vector3.new(0, 0.76, 0)).Unit
		for wave = 1, 2 do
			if not ctx.IsCastAlive(player, character, cast) then
				break
			end
			local curRoot = getRoot(character)
			if curRoot then
				local rawHits = ctx.CollectModelsInOrientedBox(character, waveBoxCF, waveBoxSize)
				local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(originPos, rawHits)
				for _, target in hits do
					if hitMap[target] then
						continue
					end
					local tRoot = getRoot(target)
					if tRoot and not ctx.CombatUtils.HasWorldLineOfSight(originPos + Vector3.new(0, 1.5, 0), tRoot.Position, { character, target }) then
						continue
					end
					if ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, curRoot, vfxRemote, {
						SkillId = "FloorFlip",
						Damage = skill.Damage,
						GuardBreak = true,
						StunDuration = 1.15,
						PushDir = launchDir,
						PushHoriz = 64,
						PushUp = 38,
						PushDur = 0.28,
						Heavy = true,
						IsAreaAttack = true,
					}) then
						hitMap[target] = true
					end
				end
			end
			if wave == 1 then
				task.wait(0.08)
			end
		end

		task.delay(flipTime + recoveryTime - 0.08, function()
			ctx.CleanupCast(player, character, cast)
		end)
	end)
end

return GonSkills
