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
		latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, latestRoot.Position + horizDir)
		ctx.ApplyPush(latestRoot, horizDir, 40, 0, 0.14)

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
		latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, latestRoot.Position + horizDir)

		local startPos = latestRoot.Position + aimDir * 2.8 + Vector3.new(0, 0.3, 0)
		local projId = ("JajankenPaper_%d_%d"):format(player.UserId, math.floor(os.clock() * 1000))

		vfxRemote:FireAllClients("JajankenPaperStart", {
			ProjId = projId,
			StartPos = startPos,
			AimDir = aimDir,
			Distance = maxDistance,
			Duration = travelDur,
		})

		-- Varredura do projétil independente da recuperação do Gon
		task.spawn(function()
			local wallParams = RaycastParams.new()
			wallParams.FilterType = Enum.RaycastFilterType.Exclude
			local excluded: { Instance } = { character }
			for _, obj in Workspace:GetChildren() do
				if obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then
					table.insert(excluded, obj)
				end
			end
			wallParams.FilterDescendantsInstances = excluded

			local traveled = 0
			local currentPos = startPos
			local exploded = false

			while traveled < maxDistance and not exploded do
				local dt = RunService.Heartbeat:Wait()
				local stepDist = math.min(projSpeed * dt, maxDistance - traveled)
				local nextPos = currentPos + aimDir * stepDist

				local wallRay = Workspace:Raycast(currentPos, aimDir * stepDist, wallParams)
				local segEnd = if wallRay then wallRay.Position else nextPos
				local segVec = segEnd - currentPos
				local segLen = math.max(0.5, segVec.Magnitude)
				local segMid = (currentPos + segEnd) * 0.5
				local segCF = CFrame.lookAt(segMid, segMid + aimDir)
				local sweepSize = Vector3.new(5.6, 5.6, segLen + 2.6)

				ctx.HitboxDebugger.EmitBox(vfxRemote, segCF, sweepSize, Color3.fromRGB(255, 175, 45), 0.10)

				local rawHits = ctx.CollectModelsInOrientedBox(character, segCF, sweepSize)
				local hits = ctx.CombatUtils.SortAndFilterDefenseBarriers(currentPos, rawHits)
				if #hits > 0 then
					exploded = true
					local splashCF = CFrame.new(segMid)
					local splashSize = Vector3.new(8.5, 8.5, 8.5)
					local splashRaw = ctx.CollectModelsInOrientedBox(character, splashCF, splashSize)
					local splashHits = ctx.CombatUtils.SortAndFilterDefenseBarriers(segMid, splashRaw)
					if #splashHits == 0 then
						splashHits = hits
					end
					for _, target in splashHits do
						ctx.CombatUtils.ApplySkillStrike(ctx.ApplyPush, character, target, splashCF, vfxRemote, {
							SkillId = "JajankenPaper",
							Damage = skill.Damage,
							GuardBreak = false,
							StunDuration = 0.80,
							PushDir = aimDir,
							PushHoriz = 56,
							PushUp = 16,
							PushDur = 0.20,
							BlockPushHoriz = 18,
							Heavy = true,
						})
					end
					vfxRemote:FireAllClients("JajankenPaperEnd", {
						ProjId = projId,
						HitPos = segMid,
					})
					break
				end

				if wallRay then
					exploded = true
					vfxRemote:FireAllClients("JajankenPaperEnd", {
						ProjId = projId,
						HitPos = wallRay.Position,
					})
					break
				end

				traveled += stepDist
				currentPos = nextPos
			end

			if not exploded then
				vfxRemote:FireAllClients("JajankenPaperEnd", {
					ProjId = projId,
					HitPos = startPos + aimDir * maxDistance,
				})
			end
		end)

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
		latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, latestRoot.Position + horizDir)
		ctx.ApplyPush(latestRoot, horizDir, 28, 0, 0.12)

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
		latestRoot.CFrame = ctx.SafeLookAt(latestRoot.Position, latestRoot.Position + horizDir)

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
