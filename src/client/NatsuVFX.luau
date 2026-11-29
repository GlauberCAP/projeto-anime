--!strict

-- VFX próprios do Natsu Dragneel (Fairy Tail): fogo estilizado de dragão com lâminas Wedge,
-- Trails contínuos, arcos crescentes bicolores, Beams e zero partículas padrão do Roblox.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local GrabPaths = require(Shared:WaitForChild("GrabPaths"))

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local NatsuVFX = {}

local FIRE_CORE = Color3.fromRGB(255, 240, 155)
local FIRE_MID = Color3.fromRGB(255, 130, 28)
local FIRE_OUTER = Color3.fromRGB(235, 55, 15)

function NatsuVFX.SpawnM1Fire(character: Model, comboStep: number)
	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	local limbName = if comboStep == 2 or comboStep == 4
		then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")

	AnimeVFX.AttachLimbTrail(character, limbName, FIRE_CORE, FIRE_OUTER, if isFinisher then 0.36 else 0.24, if isFinisher then 1.05 else 0.72)

	local limb = character:FindFirstChild(limbName) :: BasePart?
	if limb then
		AnimeVFX.SpawnFlameTongues(limb.Position, if isFinisher then 5 else 2, FIRE_CORE, FIRE_MID, if isFinisher then 0.55 else 0.36, 4.5, 0.5)
	end
end

function NatsuVFX.SpawnM1Slash(character: Model, comboStep: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local isFinisher = comboStep >= Constants.Combat.MaxCombo
	local tilt = if comboStep == 1
		then CFrame.Angles(0, 0, math.rad(-14))
		elseif comboStep == 2 then CFrame.Angles(0, 0, math.rad(14))
		elseif comboStep == 3 then CFrame.Angles(0, 0, math.rad(-75))
		elseif comboStep == 4 then CFrame.Angles(0, 0, math.rad(20))
		else CFrame.identity

	local cf = root.CFrame * CFrame.new(0, if comboStep == 4 then -0.35 else 0.25, -2.4) * tilt
	if isFinisher then
		AnimeVFX.SpawnShockwaveRing(cf * CFrame.Angles(math.rad(90), 0, 0), 0.9, 5.2, 0.75, FIRE_OUTER, 0.26)
		AnimeVFX.SpawnSparkShards(cf.Position, 10, FIRE_CORE, FIRE_MID, 26, 0.75, 0.1)
	else
		AnimeVFX.SpawnCrescentSlash(cf, 1.3, 3.6, 155, 0.52, FIRE_CORE, FIRE_MID, 0.20, if comboStep == 2 then -30 else 30)
		AnimeVFX.SpawnSparkShards(cf.Position, 4, FIRE_CORE, FIRE_OUTER, 18, 0.45, 0.1)
	end
end

function NatsuVFX.AttachHandFire(character: Model, limbName: string, duration: number)
	local limb = character:FindFirstChild(limbName) :: BasePart?
	if not limb then
		return
	end

	local core = Instance.new("Part")
	core.Name = "SkillHandFlame_" .. limbName
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(0.85, 0.85, 0.85)
	core.Material = Enum.Material.Neon
	core.Color = FIRE_CORE
	core.Transparency = 0.2
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Massless = true
	core.CFrame = limb.CFrame
	core.Parent = character

	local coreMesh = Instance.new("SpecialMesh")
	coreMesh.MeshType = Enum.MeshType.Sphere
	coreMesh.Parent = core

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = limb
	weld.Part1 = core
	weld.Parent = core

	-- Coroa pontuda de chamas ao redor do punho
	local shell = Instance.new("Part")
	shell.Name = "SkillHandCrown_" .. limbName
	shell.Size = Vector3.new(1.25, 1.45, 1.25)
	shell.Material = Enum.Material.Neon
	shell.Color = FIRE_OUTER
	shell.Transparency = 0.36
	shell.CanCollide = false
	shell.CanQuery = false
	shell.CanTouch = false
	shell.CastShadow = false
	shell.Massless = true
	shell.CFrame = limb.CFrame
	shell.Parent = character

	local wedge = Instance.new("SpecialMesh")
	wedge.MeshType = Enum.MeshType.Wedge
	wedge.Parent = shell

	local sWeld = Instance.new("WeldConstraint")
	sWeld.Part0 = limb
	sWeld.Part1 = shell
	sWeld.Parent = shell

	local light = Instance.new("PointLight")
	light.Color = FIRE_MID
	light.Range = 14
	light.Brightness = 3.2
	light.Parent = core

	AnimeVFX.AttachLimbTrail(character, limbName, FIRE_CORE, FIRE_OUTER, duration, 1.15)

	task.spawn(function()
		local start = os.clock()
		while (os.clock() - start) < duration and character.Parent and limb.Parent do
			AnimeVFX.SpawnFlameTongues(limb.Position, 2, FIRE_CORE, FIRE_OUTER, 0.48, 5.2, 0.45)
			task.wait(0.055)
		end
		if core.Parent then
			TweenService:Create(core, TweenInfo.new(0.16), { Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1 }):Play()
			Debris:AddItem(core, 0.18)
		end
		if shell.Parent then
			TweenService:Create(shell, TweenInfo.new(0.16), { Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1 }):Play()
			Debris:AddItem(shell, 0.18)
		end
	end)
end

function NatsuVFX.SpawnIronFistHand(character: Model, duration: number)
	local handName = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
	NatsuVFX.AttachHandFire(character, handName, duration)
end

function NatsuVFX.SpawnIronFistDash(character: Model, duration: number, shouldContinue: () -> boolean)
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not torso then
		return
	end

	AnimeVFX.FlashSpeedLines(FIRE_MID, duration, 0.55)

	task.spawn(function()
		local start = os.clock()
		local tickIdx = 0
		while (os.clock() - start) < duration and character.Parent and shouldContinue() do
			if tickIdx % 2 == 0 then
				AnimeVFX.SpawnAfterimage(character, FIRE_OUTER, 0.22)
			end
			AnimeVFX.SpawnFlameTongues(torso.Position, 3, FIRE_CORE, FIRE_MID, 0.72, 6.5, 1.6)
			AnimeVFX.SpawnSparkShards(torso.Position, 3, FIRE_CORE, FIRE_OUTER, 22, 0.55, 0.05)
			tickIdx += 1
			task.wait(0.04)
		end
	end)
end

function NatsuVFX.SpawnEnemyFlameTrail(target: Model)
	local targetTorso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
	if not targetTorso then
		return
	end

	local pos = targetTorso.Position
	AnimeVFX.PlayImpactFrame(Color3.fromRGB(255, 175, 95), 0.055, false)
	AnimeVFX.FlashCharacterRim(target, FIRE_MID, 0.35)
	AnimeVFX.SpawnCelBurst(pos, 2.2, 11.5, FIRE_CORE, FIRE_OUTER, 0.34, 18)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(pos), 1.5, 11.0, 0.9, FIRE_MID, 0.32)
	AnimeVFX.SpawnGroundCrater(pos, 5.2, 8)
	AnimeVFX.SpawnGroundCrack(pos, targetTorso.CFrame.LookVector, 10.0, FIRE_MID)
	AnimeVFX.SpawnDustBurst(pos - Vector3.new(0, 1.4, 0), Color3.fromRGB(185, 130, 95), 5)

	task.spawn(function()
		local start = os.clock()
		while target.Parent and (os.clock() - start) < 0.85 do
			AnimeVFX.SpawnFlameTongues(targetTorso.Position, 3, FIRE_CORE, FIRE_OUTER, 0.85, 6.0, 1.1)
			AnimeVFX.SpawnSparkShards(targetTorso.Position, 3, FIRE_CORE, FIRE_MID, 18, 0.5, 0.1)
			task.wait(0.045)
		end
	end)
end

function NatsuVFX.SpawnRoarFlamethrower(character: Model, windup: number, duration: number, isStopped: () -> boolean)
	task.spawn(function()
		local head = character:FindFirstChild("Head") :: BasePart?
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not head and not root then
			return
		end

		local anchor = (head or root) :: BasePart
		local charge = Instance.new("Part")
		charge.Shape = Enum.PartType.Ball
		charge.Size = Vector3.new(0.5, 0.5, 0.5)
		charge.Material = Enum.Material.Neon
		charge.Color = FIRE_CORE
		charge.Transparency = 0.2
		charge.CanCollide = false
		charge.CanQuery = false
		charge.CanTouch = false
		charge.CastShadow = false
		charge.Massless = true
		charge.CFrame = anchor.CFrame * CFrame.new(0, -0.1, -0.65)
		charge.Parent = character

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = anchor
		weld.Part1 = charge
		weld.Parent = charge

		local light = Instance.new("PointLight")
		light.Color = FIRE_MID
		light.Range = 16
		light.Brightness = 3.2
		light.Parent = charge

		TweenService:Create(charge, TweenInfo.new(windup, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(2.2, 2.2, 2.2) }):Play()
		task.wait(windup)
		if charge.Parent then
			charge:Destroy()
		end

		if not character.Parent or (character:GetAttribute("State") :: string?) ~= Constants.States.Attacking then
			return
		end

		local fireTime = math.max(0.2, duration - windup - 0.22)
		local startClock = os.clock()
		local stepIdx = 0

		while os.clock() - startClock < fireTime do
			if not character.Parent or isStopped() or (character:GetAttribute("State") :: string?) ~= Constants.States.Attacking then
				break
			end

			local currentHead = character:FindFirstChild("Head") :: BasePart?
			local currentRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not currentRoot then
				break
			end

			local mouthCF = if currentHead
				then currentHead.CFrame * CFrame.new(0, -0.1, -0.6)
				else currentRoot.CFrame * CFrame.new(0, 1.35, -0.8)

			local isFreeAim = character:GetAttribute("SkillFreeAim") == true
			local aimDir: Vector3
			if isFreeAim then
				aimDir = currentRoot.CFrame.LookVector.Unit
			else
				local flat = Vector3.new(currentRoot.CFrame.LookVector.X, 0, currentRoot.CFrame.LookVector.Z)
				aimDir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
			end

			local origin = mouthCF.Position
			local safeUp = if math.abs(aimDir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
			local aimCF = CFrame.lookAt(origin, origin + aimDir, safeUp)
			local spreadX = (math.random() - 0.5) * 19.0
			local spreadY = (math.random() - 0.5) * (if isFreeAim then 16.0 else 8.5)
			local travelDist = 44 + math.random() * 6
			local targetPos = origin + aimDir * travelDist + aimCF.RightVector * spreadX + aimCF.UpVector * spreadY

			-- Lâminas de fogo em cunha usando Pool (zero Instance.new / Tween por tick)
			local startCol = if stepIdx % 2 == 0 then FIRE_CORE else FIRE_MID
			local life = 0.36 + math.random() * 0.08
			local endScale = 5.4 + math.random() * 2.2
			AnimeVFX.SpawnFlameWedgeBurst(origin, targetPos, aimDir, startCol, FIRE_OUTER, endScale, life)

			-- Anéis ocos e faíscas periódicos sem sobrecarga
			if stepIdx % 6 == 0 then
				local ringStartCF = CFrame.lookAt(origin + aimDir * 3.0, origin + aimDir * 12, safeUp) * CFrame.Angles(math.rad(90), 0, 0)
				AnimeVFX.SpawnShockwaveRing(ringStartCF, 1.4, 11.5, 0.72, FIRE_MID, 0.34)
				AnimeVFX.SpawnSparkShards(origin + aimDir * 4.0, 4, FIRE_CORE, FIRE_OUTER, 42, 0.72, 0)
			end

			stepIdx += 1
			task.wait(0.036)
		end
	end)
end

function NatsuVFX.SpawnWingAttackWhips(character: Model, duration: number)
	task.delay(0.55, function()
		if not character.Parent or (character:GetAttribute("State") :: string?) ~= Constants.States.Attacking then
			return
		end
		local rightHand = if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
		local leftHand = if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm"
		NatsuVFX.AttachHandFire(character, rightHand, 2.25)
		NatsuVFX.AttachHandFire(character, leftHand, 2.25)
	end)

	task.delay(1.50, function()
		if not character.Parent or (character:GetAttribute("State") :: string?) ~= Constants.States.Attacking then
			return
		end

		local vfxFolder = Instance.new("Folder")
		vfxFolder.Name = "WingAttackColumnsVFX"
		vfxFolder.Parent = Workspace

		local nodeCount = 14
		local segLen = 2.25
		local columns: {
			{
				Side: number,
				HandName: string,
				FallbackName: string,
				Nodes: { Vector3 },
				OuterSegs: { Part },
				CoreSegs: { Part },
				Tip: Part,
			}
		} = {}

		local handSpecs = {
			{ Side = 1, Hand = "RightHand", Fallback = "RightLowerArm" },
			{ Side = -1, Hand = "LeftHand", Fallback = "LeftLowerArm" },
		}

		for idx, spec in handSpecs do
			local handPart = (character:FindFirstChild(spec.Hand) or character:FindFirstChild(spec.Fallback)) :: BasePart?
			local startPos = if handPart then handPart.Position else Vector3.zero
			local nodes: { Vector3 } = {}
			local outerSegs: { Part } = {}
			local coreSegs: { Part } = {}

			for i = 1, nodeCount do
				local u = i / nodeCount
				nodes[i] = startPos + Vector3.new(spec.Side * i * 0.25, 0, i * 0.25)

				-- Penas de chama afiladas com SpecialMesh Wedge sem sombras pesadas
				local outer = Instance.new("Part")
				outer.Size = Vector3.new(3.6 - u * 1.4, 2.4 - u * 0.8, segLen * 1.35)
				outer.Material = Enum.Material.Neon
				outer.Color = if i % 2 == 0 then FIRE_OUTER else FIRE_MID
				outer.Transparency = 0.44
				outer.Anchored = true
				outer.CanCollide = false
				outer.CanQuery = false
				outer.CanTouch = false
				outer.CastShadow = false
				outer.Parent = vfxFolder
				local oMesh = Instance.new("SpecialMesh")
				oMesh.MeshType = Enum.MeshType.Wedge
				oMesh.Parent = outer
				table.insert(outerSegs, outer)

				local core = Instance.new("Part")
				core.Size = Vector3.new(1.5 - u * 0.5, 1.2 - u * 0.4, segLen * 1.25)
				core.Material = Enum.Material.Neon
				core.Color = FIRE_CORE
				core.Transparency = 0.16
				core.Anchored = true
				core.CanCollide = false
				core.CanQuery = false
				core.CanTouch = false
				core.CastShadow = false
				core.Parent = vfxFolder
				local cMesh = Instance.new("SpecialMesh")
				cMesh.MeshType = Enum.MeshType.Wedge
				cMesh.Parent = core
				table.insert(coreSegs, core)
			end

			local tip = Instance.new("Part")
			tip.Size = Vector3.new(2.8, 3.2, 2.8)
			tip.Material = Enum.Material.Neon
			tip.Color = FIRE_CORE
			tip.Transparency = 0.25
			tip.Anchored = true
			tip.CanCollide = false
			tip.CanQuery = false
			tip.CanTouch = false
			tip.CastShadow = false
			tip.Parent = vfxFolder
			local tMesh = Instance.new("SpecialMesh")
			tMesh.MeshType = Enum.MeshType.Wedge
			tMesh.Parent = tip

			if idx == 1 then
				local tipLight = Instance.new("PointLight")
				tipLight.Color = FIRE_MID
				tipLight.Range = 22
				tipLight.Brightness = 3.0
				tipLight.Parent = tip
			end

			table.insert(columns, {
				Side = spec.Side,
				HandName = spec.Hand,
				FallbackName = spec.Fallback,
				Nodes = nodes,
				OuterSegs = outerSegs,
				CoreSegs = coreSegs,
				Tip = tip,
			})
		end

		local startClock = os.clock() - 1.50
		local lastPlume = 0
		local endTime = math.min(duration - 0.35, 3.05)
		local conn: RBXScriptConnection

		conn = RunService.RenderStepped:Connect(function(dt: number)
			local elapsed = os.clock() - startClock
			if elapsed >= endTime or not character.Parent then
				conn:Disconnect()
				vfxFolder:Destroy()
				return
			end

			local currentRoot = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not currentRoot then
				conn:Disconnect()
				vfxFolder:Destroy()
				return
			end

			local isFreeAim = character:GetAttribute("SkillFreeAim") == true
			local aimDir: Vector3
			if isFreeAim then
				aimDir = currentRoot.CFrame.LookVector.Unit
			else
				local flat = Vector3.new(currentRoot.CFrame.LookVector.X, 0, currentRoot.CFrame.LookVector.Z)
				aimDir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
			end
			local safeUp = if math.abs(aimDir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
			local rightVec = aimDir:Cross(safeUp).Unit
			local upVec = rightVec:Cross(aimDir).Unit

			local reachScale = math.clamp((elapsed - 1.50) / 0.36, 0.12, 1)
			local fadeT = if elapsed > 2.60 then math.clamp((elapsed - 2.60) / (endTime - 2.60), 0, 1) else 0
			local slamPhaseT = if elapsed > 2.15 then math.clamp((elapsed - 2.15) / 0.37, 0, 1) else 0
			local safeDt = math.clamp(dt, 1 / 240, 0.05)
			local spawnPlumes = (elapsed - lastPlume) >= 0.03 and fadeT < 0.4
			if spawnPlumes then
				lastPlume = elapsed
			end

			for _, col in columns do
				local handPart = (character:FindFirstChild(col.HandName) or character:FindFirstChild(col.FallbackName)) :: BasePart?
				if not handPart then
					continue
				end

				local handPos = handPart.Position
				local columnDir: Vector3
				if elapsed < 2.15 then
					columnDir = (rightVec * (col.Side * 0.88) - aimDir * 0.45).Unit
				else
					local laneTip = currentRoot.Position + rightVec * (col.Side * 3.8) + aimDir * 29.0 - Vector3.new(0, 0.5, 0)
					columnDir = (laneTip - handPos).Unit
				end

				local prevPos = handPos
				for i = 1, nodeCount do
					local u = i / nodeCount
					local organicWave = math.sin(elapsed * 18 + u * 6.5 + col.Side) * 0.65 * (1 - fadeT)
					local swirlY = math.cos(elapsed * 21 - i * 1.4) * 0.45 * (1 - fadeT)
					local wingSweepArc = rightVec * (col.Side * math.sin(u * math.pi) * (1 - slamPhaseT) * 4.8)
					local desiredPos = handPos
						+ columnDir * (i * segLen * reachScale)
						+ wingSweepArc
						+ upVec * (organicWave + swirlY)

					local followSpeed = 30 * ((1 - u) ^ 1.95) + 4.0
					if elapsed >= 2.48 then
						followSpeed *= 1.45
					end
					local alpha = 1 - math.exp(-safeDt * followSpeed)
					local updated = col.Nodes[i]:Lerp(desiredPos, alpha)

					local delta = updated - prevPos
					local dist = delta.Magnitude
					local targetSegLen = segLen * reachScale
					if dist > 0.005 then
						updated = prevPos + delta.Unit * targetSegLen
					else
						updated = prevPos + columnDir * targetSegLen
					end
					col.Nodes[i] = updated

					local flicker = 1 + math.sin(elapsed * 26 + i * 1.9 + col.Side * 2) * 0.22
					local twistRoll = elapsed * 5 + i * 0.7
					local midPos = (prevPos + updated) * 0.5
					local segCF = CFrame.lookAt(midPos, updated) * CFrame.Angles(0, 0, twistRoll)

					local baseDiam = (3.8 - u * 1.35) * flicker * (1 - fadeT * 0.85)
					local outer = col.OuterSegs[i]
					outer.Size = Vector3.new(baseDiam * 1.08, baseDiam * 0.82, targetSegLen * 1.45)
					outer.CFrame = segCF
					outer.Transparency = 0.44 + fadeT * 0.56

					local coreDiam = baseDiam * 0.44
					local core = col.CoreSegs[i]
					core.Size = Vector3.new(coreDiam, coreDiam * 0.85, targetSegLen * 1.25)
					core.CFrame = segCF
					core.Transparency = 0.16 + fadeT * 0.84

					if spawnPlumes and (i % 5 == 0 or i == nodeCount) then
						AnimeVFX.SpawnFlameTongues(midPos, 1, FIRE_CORE, FIRE_OUTER, 0.95, 7.5, 1.4)
					end

					prevPos = updated
				end

				col.Tip.CFrame = CFrame.new(prevPos) * CFrame.Angles(0, elapsed * 6, 0)
				col.Tip.Transparency = 0.25 + fadeT * 0.75
			end
		end)
	end)
end

function NatsuVFX.PlayWingGroundFire(
	startPos: Vector3,
	aimDir: Vector3,
	slamPos: Vector3,
	length: number,
	width: number,
	duration: number,
	isGrounded: boolean
)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local safeUp = if math.abs(dir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
	local rightVec = dir:Cross(safeUp).Unit

	AnimeVFX.PlayImpactFrame(Color3.fromRGB(255, 165, 85), 0.05, false)
	AnimeVFX.SpawnCelBurst(slamPos, 4.5, 18.0, FIRE_CORE, FIRE_OUTER, 0.36, 22)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(slamPos), 3.0, width * 1.25, 1.2, FIRE_MID, 0.38)
	if isGrounded then
		AnimeVFX.SpawnGroundCrater(slamPos, 8.0, 12)
	end

	local fireY = if isGrounded then startPos.Y + 0.08 else startPos.Y
	local roadFolder = Instance.new("Folder")
	roadFolder.Name = "WingGroundFireRoad"
	roadFolder.Parent = Workspace

	local laneOffset = width * 0.27
	local streakParts: { Part } = {}
	local lights: { PointLight } = {}

	-- Trilhas longitudinais de brasa em cunha/faixa (sem discos circulares planos)
	for laneSign = -1, 1, 2 do
		for i = 1, 7 do
			local frac = (i - 0.5) / 7
			local alongDist = 1.5 + frac * (length - 2.5)
			local pos = (if isGrounded then Vector3.new(startPos.X, fireY, startPos.Z) else startPos)
				+ dir * alongDist
				+ rightVec * (laneSign * laneOffset + (math.random() - 0.5) * 1.1)

			local streak = Instance.new("Part")
			streak.Size = Vector3.new(2.8 + math.random() * 1.4, 0.16, length / 5.5)
			streak.Material = Enum.Material.Neon
			streak.Color = if i % 2 == 0 then FIRE_OUTER else FIRE_MID
			streak.Transparency = 0.52
			streak.Anchored = true
			streak.CanCollide = false
			streak.CanQuery = false
			streak.CanTouch = false
			streak.CastShadow = false
			streak.CFrame = CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, math.rad((math.random() - 0.5) * 14), 0)
			streak.Parent = roadFolder
			table.insert(streakParts, streak)

			if i == 2 or i == 5 then
				local light = Instance.new("PointLight")
				light.Color = FIRE_MID
				light.Range = 24
				light.Brightness = 2.6
				light.Parent = streak
				table.insert(lights, light)
			end
		end
	end

	task.spawn(function()
		local start = os.clock()
		while roadFolder.Parent and (os.clock() - start) < duration do
			local laneSign = if math.random() > 0.5 then 1 else -1
			local along = 1.0 + math.random() * (length - 1.5)
			local sideJitter = (math.random() - 0.5) * (width * 0.42)
			local basePos = if isGrounded then Vector3.new(startPos.X, fireY, startPos.Z) else startPos
			local fxPos = basePos + dir * along + rightVec * (laneSign * laneOffset + sideJitter)

			AnimeVFX.SpawnFlameTongues(fxPos, 2, FIRE_CORE, FIRE_OUTER, 1.35, 9.5, 1.1)
			if math.random() > 0.55 then
				AnimeVFX.SpawnSparkShards(fxPos, 2, FIRE_CORE, FIRE_MID, 18, 0.55, 0.4)
			end
			task.wait(0.045)
		end

		for _, light in lights do
			TweenService:Create(light, TweenInfo.new(0.4), { Brightness = 0 }):Play()
		end
		for _, s in streakParts do
			TweenService:Create(s, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
		end
		Debris:AddItem(roadFolder, 0.45)
	end)
end

function NatsuVFX.SpawnExplodingFlameBlade(
	attacker: Model,
	target: Model,
	originCF: CFrame,
	victimStartCF: CFrame,
	explosionTime: number
)
	AnimeVFX.SpawnCrescentSlash(originCF * CFrame.new(0, 0.3, -2.2), 1.4, 4.6, 180, 0.65, FIRE_CORE, FIRE_MID, 0.24, 30)
	AnimeVFX.SpawnSparkShards((originCF * CFrame.new(0, 0.5, -2.2)).Position, 8, FIRE_CORE, FIRE_OUTER, 24, 0.6, 0.1)

	task.delay(0.86, function()
		if not attacker.Parent then
			return
		end
		local rightHand = if attacker:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm"
		local leftHand = if attacker:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm"
		local burnDur = math.max(0.4, (explosionTime - 0.86) + 0.14)
		NatsuVFX.AttachHandFire(attacker, rightHand, burnDur)
		NatsuVFX.AttachHandFire(attacker, leftHand, burnDur)
	end)

	task.delay(1.14, function()
		if not attacker.Parent then
			return
		end
		AnimeVFX.SpawnShockwaveRing(originCF * CFrame.new(0, 5.0, -0.3), 1.5, 8.5, 0.8, FIRE_MID, 0.30)
	end)

	task.delay(1.48, function()
		if not attacker.Parent then
			return
		end

		local vfxFolder = Instance.new("Folder")
		vfxFolder.Name = "ExplodingFlameBladeVFX"
		vfxFolder.Parent = Workspace

		local tierCount = 6
		local segsPerTier = 8
		local tornadoSegs: { { Part: Part, Tier: number, Slot: number } } = {}
		for t = 1, tierCount do
			for s = 1, segsPerTier do
				local arc = Instance.new("Part")
				arc.Size = Vector3.new(0.62, 1.05, 2.4)
				arc.Material = Enum.Material.Neon
				arc.Color = if (t + s) % 2 == 0 then FIRE_OUTER else FIRE_CORE
				arc.Transparency = 0.28
				arc.Anchored = true
				arc.CanCollide = false
				arc.CanQuery = false
				arc.CanTouch = false
				arc.CastShadow = false
				arc.Parent = vfxFolder
				table.insert(tornadoSegs, { Part = arc, Tier = t, Slot = s })
			end
		end

		local spiralRibbonCount = 3
		local spiralSegCount = 10
		local spiralRibbons: { { Part } } = {}
		for rIdx = 1, spiralRibbonCount do
			spiralRibbons[rIdx] = {}
			for _ = 1, spiralSegCount do
				local seg = Instance.new("Part")
				seg.Size = Vector3.new(0.72, 0.72, 1)
				seg.Material = Enum.Material.Neon
				seg.Color = if rIdx % 2 == 0 then FIRE_OUTER else FIRE_MID
				seg.Transparency = 0.22
				seg.Anchored = true
				seg.CanCollide = false
				seg.CanQuery = false
				seg.CanTouch = false
				seg.CastShadow = false
				seg.Parent = vfxFolder
				table.insert(spiralRibbons[rIdx], seg)
			end
		end

		local dnaSegCount = 14
		local strandColors = { FIRE_CORE, FIRE_OUTER }
		local strands: { { Part } } = { {}, {} }
		local strandTips: { Part } = {}

		for sIdx = 1, 2 do
			for _ = 1, dnaSegCount do
				local seg = Instance.new("Part")
				seg.Size = Vector3.new(0.65, 0.65, 1)
				seg.Material = Enum.Material.Neon
				seg.Color = strandColors[sIdx]
				seg.Transparency = 1
				seg.Anchored = true
				seg.CanCollide = false
				seg.CanQuery = false
				seg.CanTouch = false
				seg.CastShadow = false
				seg.Parent = vfxFolder
				table.insert(strands[sIdx], seg)
			end

			local tip = Instance.new("Part")
			tip.Size = Vector3.new(1.8, 2.2, 1.8)
			tip.Material = Enum.Material.Neon
			tip.Color = strandColors[sIdx]
			tip.Transparency = 1
			tip.Anchored = true
			tip.CanCollide = false
			tip.CanQuery = false
			tip.CanTouch = false
			tip.CastShadow = false
			tip.Parent = vfxFolder
			local tipMesh = Instance.new("SpecialMesh")
			tipMesh.MeshType = Enum.MeshType.Wedge
			tipMesh.Parent = tip

			if sIdx == 1 then
				local tipLight = Instance.new("PointLight")
				tipLight.Color = FIRE_MID
				tipLight.Range = 20
				tipLight.Brightness = 3
				tipLight.Parent = tip
			end
			table.insert(strandTips, tip)
		end

		local lastEmberSpawn = 0
		local dnaStartElapsed = 1.70
		local startClock = os.clock() - 1.48
		local cleaned = false

		local function getTargetTorsoPos(elapsed: number): Vector3
			local torso = (target:FindFirstChild("UpperTorso") or target:FindFirstChild("HumanoidRootPart")) :: BasePart?
			if target.Parent and torso then
				return torso.Position
			end
			return GrabPaths.GetExplodingFlameBladeVictimCFrame(originCF, elapsed, victimStartCF).Position
		end

		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			local elapsed = os.clock() - startClock
			if elapsed >= explosionTime or not attacker.Parent then
				if cleaned then
					return
				end
				cleaned = true
				conn:Disconnect()

				local blastPos = getTargetTorsoPos(explosionTime)
				AnimeVFX.PlayImpactFrame(Color3.fromRGB(255, 195, 110), 0.07, true)
				AnimeVFX.SpawnCelBurst(blastPos, 4.0, 26.0, FIRE_CORE, FIRE_OUTER, 0.45, 28)
				AnimeVFX.SpawnShockwaveRing(CFrame.new(blastPos), 3.0, 24.0, 1.4, FIRE_CORE, 0.42)
				AnimeVFX.SpawnShockwaveRing(CFrame.new(blastPos) * CFrame.Angles(math.rad(40), math.rad(25), 0), 2.5, 22.0, 1.2, FIRE_OUTER, 0.44)
				AnimeVFX.SpawnFlameTongues(blastPos, 14, FIRE_CORE, FIRE_OUTER, 1.8, 12, 4.0)
				AnimeVFX.SpawnGroundCrater(originCF.Position, 7.5, 10)

				if target.Parent then
					NatsuVFX.SpawnEnemyFlameTrail(target)
				end

				local basePos = originCF.Position
				task.spawn(function()
					local fadeStart = os.clock()
					local fadeDur = 0.28
					while vfxFolder.Parent do
						local p = math.clamp((os.clock() - fadeStart) / fadeDur, 0, 1)
						for _, item in tornadoSegs do
							local seg = item.Part
							local outVec = Vector3.new(seg.Position.X - basePos.X, 2, seg.Position.Z - basePos.Z)
							local outDir = if outVec.Magnitude > 0.05 then outVec.Unit else Vector3.new(0, 1, 0)
							seg.Position += outDir * 0.45
							seg.Transparency = 0.26 + 0.74 * p
						end
						for rIdx = 1, spiralRibbonCount do
							for _, seg in spiralRibbons[rIdx] do
								seg.Transparency = 0.22 + 0.78 * p
							end
						end
						for sIdx = 1, 2 do
							for _, seg in strands[sIdx] do
								seg.Transparency = 0.08 + 0.92 * p
							end
							strandTips[sIdx].Transparency = 0.05 + 0.95 * p
						end
						if p >= 1 then
							break
						end
						RunService.RenderStepped:Wait()
					end
					if vfxFolder.Parent then
						vfxFolder:Destroy()
					end
				end)
				return
			end

			local targetPos = getTargetTorsoPos(elapsed)
			local tornadoBase = originCF.Position - Vector3.new(0, 3.6, 0)
			local rawAxis = targetPos - tornadoBase
			local tornadoDir = if rawAxis.Magnitude > 0.05 then rawAxis.Unit else Vector3.new(0, 1, 0)
			local tornadoTop = targetPos + tornadoDir * 3.4
			local safeUp = if math.abs(tornadoDir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
			local tornadoRight = tornadoDir:Cross(safeUp).Unit
			local tornadoUp = tornadoRight:Cross(tornadoDir).Unit

			local spinClock = elapsed - 1.48
			local ringScale = math.clamp(spinClock / 0.25, 0.2, 1)

			for _, item in tornadoSegs do
				local frac = (item.Tier - 1) / (tierCount - 1)
				local slide = (frac + (spinClock * 1.45)) % 1
				local tierCenter = tornadoBase:Lerp(tornadoTop, slide)
				local rad = (6.0 + slide * 7.2) * ringScale
				local theta = ((item.Slot - 1) / segsPerTier) * math.pi * 2 + spinClock * 10.5 + item.Tier * 0.55

				local radial = tornadoRight * math.cos(theta) + tornadoUp * math.sin(theta)
				local pos = tierCenter + radial * rad
				local tangent = (-tornadoRight * math.sin(theta) + tornadoUp * math.cos(theta) + tornadoDir * 0.26).Unit
				local arcLen = math.max(1.2, (2 * math.pi * rad / segsPerTier) * 0.72)

				local seg = item.Part
				seg.Size = Vector3.new(0.55, 0.95 + slide * 0.55, arcLen)
				seg.Transparency = 0.26 + (slide * 0.26)
				seg.CFrame = CFrame.lookAt(pos, pos + tangent, tornadoDir)
			end

			for rIdx = 1, spiralRibbonCount do
				local basePhase = ((rIdx - 1) / spiralRibbonCount) * math.pi * 2
				local prevP: Vector3? = nil
				for k = 0, spiralSegCount do
					local u = k / spiralSegCount
					local rad = (6.0 + u * 7.2) * ringScale
					local angle = basePhase + u * (2.2 * math.pi * 2) + spinClock * 12
					local radial = tornadoRight * math.cos(angle) + tornadoUp * math.sin(angle)
					local pt = tornadoBase:Lerp(tornadoTop, u) + radial * rad
					if prevP then
						local seg = spiralRibbons[rIdx][k]
						local delta = pt - prevP
						local dist = delta.Magnitude
						if dist > 0.01 then
							seg.Size = Vector3.new(0.6, 0.6, dist + 0.18)
							seg.CFrame = CFrame.lookAt((prevP + pt) * 0.5, pt)
							seg.Transparency = 0.22 + u * 0.22
						end
					end
					prevP = pt
				end
			end

			if (elapsed - lastEmberSpawn) >= 0.035 then
				lastEmberSpawn = elapsed
				local sFrac = math.random() * 0.85
				local angle = spinClock * 16 + sFrac * 8
				local rad = (6.0 + sFrac * 7.2) * ringScale
				local startP = tornadoBase:Lerp(tornadoTop, sFrac)
					+ (tornadoRight * math.cos(angle) + tornadoUp * math.sin(angle)) * rad
				AnimeVFX.SpawnFlameTongues(startP, 2, FIRE_CORE, FIRE_OUTER, 1.0, 9.0, 1.0)
			end

			if elapsed >= dnaStartElapsed then
				local dnaProgress = math.clamp((elapsed - dnaStartElapsed) / math.max(0.1, explosionTime - dnaStartElapsed), 0.03, 1)
				local handsOrigin = originCF * Vector3.new(0, 1.65, -1.7)
				local dnaVec = targetPos - handsOrigin
				local dnaDir = if dnaVec.Magnitude > 0.05 then dnaVec.Unit else Vector3.new(0, 1, 0)
				local dnaSafeUp = if math.abs(dnaDir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
				local dnaRight = dnaDir:Cross(dnaSafeUp).Unit
				local dnaUp = dnaRight:Cross(dnaDir).Unit

				for sIdx = 1, 2 do
					local phaseOffset = (sIdx - 1) * math.pi
					local prevPt: Vector3? = nil
					for k = 0, dnaSegCount do
						local u = (k / dnaSegCount) * dnaProgress
						local twist = u * (3.25 * math.pi * 2) - elapsed * 13 + phaseOffset
						local helixRad = (math.sin(u * math.pi) * 3.1 + (1 - u) * 0.65) * (1 - (u * u * 0.65))
						local pt = handsOrigin:Lerp(targetPos, u)
							+ (dnaRight * math.cos(twist) + dnaUp * math.sin(twist)) * helixRad

						if prevPt then
							local seg = strands[sIdx][k]
							local delta = pt - prevPt
							local dist = delta.Magnitude
							if dist > 0.005 then
								seg.Size = Vector3.new(0.58, 0.58, dist + 0.16)
								seg.CFrame = CFrame.lookAt((prevPt + pt) * 0.5, pt)
								seg.Transparency = 0.08
							end
						end
						prevPt = pt
					end

					if prevPt then
						local tip = strandTips[sIdx]
						tip.CFrame = CFrame.new(prevPt) * CFrame.Angles(0, elapsed * 8, 0)
						tip.Transparency = 0.05
					end
				end
			end
		end)
	end)
end

return NatsuVFX
