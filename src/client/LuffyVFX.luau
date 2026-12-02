--!strict

-- VFX próprios do Monkey D. Luffy (Pré-Timeskip):
-- Braços e pernas de borracha esticando elásticos (Pistol, Bazooka, Gatling, Whip) - 100% geometria 3D sem ParticleEmitter.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local LuffyVFX = {}

local RUBBER_TAN = Color3.fromRGB(246, 200, 164)
local GEAR2_PINK = Color3.fromRGB(255, 174, 170)
local WIND_WHITE = Color3.fromRGB(242, 246, 255)
local VEST_RED = Color3.fromRGB(235, 58, 52)

local function makeVFXFolder(): Folder
	local existing = Workspace:FindFirstChild("AnimeVFXFolder")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "AnimeVFXFolder"
	folder.Parent = Workspace
	return folder
end

local function getSkinColor(character: Model): (Color3, Color3)
	if character:GetAttribute("SkinId") == "GearSecond" then
		return GEAR2_PINK, Color3.fromRGB(255, 195, 200)
	end
	return RUBBER_TAN, WIND_WHITE
end

local function makePart(name: string, size: Vector3, col: Color3, mat: Enum.Material, trans: number, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = col
	p.Material = mat
	p.Transparency = trans
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = makeVFXFolder()
	return p
end

function LuffyVFX.SpawnM1Rubber(character: Model, comboStep: number)
	local limbName = if comboStep == 2
		then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
		elseif comboStep == 4 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")
	local _, trailCol = getSkinColor(character)
	local isFinisher = comboStep >= 5
	AnimeVFX.AttachLimbTrail(character, limbName, trailCol, VEST_RED, if isFinisher then 0.34 else 0.20, if isFinisher then 0.95 else 0.65)
end

-- Estica o braço direito gigante até `range` e recua com efeito sonoro/círculos de pressão
function LuffyVFX.SpawnGomuPistol(character: Model, aimDir: Vector3, range: number, duration: number)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local skinCol, auraCol = getSkinColor(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local armShaft = makePart("GomuPistolArm", Vector3.new(0.68, 0.68, 1.0), skinCol, Enum.Material.SmoothPlastic, 0.05)
	local fist = makePart("GomuPistolFist", Vector3.new(1.55, 1.55, 1.75), skinCol, Enum.Material.SmoothPlastic, 0.02, Enum.PartType.Ball)
	local shockFired = false
	local startClock = os.clock()

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.08, duration), 0, 1)
		if not character.Parent or not root.Parent then
			conn:Disconnect()
			armShaft:Destroy()
			fist:Destroy()
			return
		end

		local shoulderPos = (root.CFrame * CFrame.new(1.15, 0.45, -0.4)).Position
		-- Estica muito rápido até 40% e volta elástico
		local ext = if p < 0.38
			then 1 - ((1 - (p / 0.38)) ^ 3)
			else math.max(0, 1 - ((p - 0.38) / 0.62) ^ 1.5)
		local reach = math.max(1.2, range * ext)
		local fistPos = shoulderPos + dir * reach

		armShaft.Size = Vector3.new(0.62, 0.62, reach)
		armShaft.CFrame = CFrame.lookAt((shoulderPos + fistPos) * 0.5, fistPos)
		fist.CFrame = CFrame.lookAt(fistPos, fistPos + dir)

		if not shockFired and ext > 0.45 then
			shockFired = true
			AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(shoulderPos + dir * 2.5, shoulderPos + dir * 5) * CFrame.Angles(math.rad(90), 0, 0), 1.0, 6.8, 0.65, auraCol, 0.22)
		end

		if p >= 1 then
			conn:Disconnect()
			armShaft:Destroy()
			fist:Destroy()
		end
	end)
end

-- Carregamento dos dois braços esticando para trás (Gomu Gomu no Bazooka)
function LuffyVFX.SpawnGomuBazookaCharge(character: Model, duration: number, isStoppedFn: (() -> boolean)?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local skinCol, auraCol = getSkinColor(character)
	local armR = makePart("BazookaWindR", Vector3.new(0.62, 0.62, 1.0), skinCol, Enum.Material.SmoothPlastic, 0.06)
	local fistR = makePart("BazookaFistWindR", Vector3.new(1.25, 1.25, 1.25), skinCol, Enum.Material.SmoothPlastic, 0.04, Enum.PartType.Ball)
	local armL = makePart("BazookaWindL", Vector3.new(0.62, 0.62, 1.0), skinCol, Enum.Material.SmoothPlastic, 0.06)
	local fistL = makePart("BazookaFistWindL", Vector3.new(1.25, 1.25, 1.25), skinCol, Enum.Material.SmoothPlastic, 0.04, Enum.PartType.Ball)

	local startClock = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.05, duration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent or (isStoppedFn and isStoppedFn()) then
			conn:Disconnect()
			armR:Destroy()
			fistR:Destroy()
			armL:Destroy()
			fistL:Destroy()
			return
		end
		local backDist = 2.0 + 14.0 * (1 - ((1 - p) ^ 2))
		local backDir = -root.CFrame.LookVector
		for idx, pair in { { A = armR, F = fistR, X = 1.2 }, { A = armL, F = fistL, X = -1.2 } } do
			local sh = (root.CFrame * CFrame.new(pair.X, 0.45, 0.2)).Position
			local tip = sh + backDir * backDist + root.CFrame.RightVector * (pair.X * 0.6)
			local len = math.max(0.6, (tip - sh).Magnitude)
			pair.A.Size = Vector3.new(0.58, 0.58, len)
			pair.A.CFrame = CFrame.lookAt((sh + tip) * 0.5, tip)
			pair.F.CFrame = CFrame.new(tip)
			if idx == 1 and math.floor(elapsed * 18) > math.floor((elapsed - 0.016) * 18) then
				AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(tip, sh) * CFrame.Angles(math.rad(90), 0, 0), 0.7, 2.8, 0.3, auraCol, 0.14)
			end
		end
	end)
end

-- Disparo frontal duplo das duas palmas esticadas (Bazooka Slam)
function LuffyVFX.SpawnGomuBazookaSlam(character: Model, aimDir: Vector3, duration: number)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)
	local skinCol, auraCol = getSkinColor(character)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local armR = makePart("BazookaSlamArmR", Vector3.new(0.75, 0.75, 1.0), skinCol, Enum.Material.SmoothPlastic, 0.04)
	local palmR = makePart("BazookaSlamPalmR", Vector3.new(1.75, 1.75, 0.8), skinCol, Enum.Material.SmoothPlastic, 0.02, Enum.PartType.Ball)
	local armL = makePart("BazookaSlamArmL", Vector3.new(0.75, 0.75, 1.0), skinCol, Enum.Material.SmoothPlastic, 0.04)
	local palmL = makePart("BazookaSlamPalmL", Vector3.new(1.75, 1.75, 0.8), skinCol, Enum.Material.SmoothPlastic, 0.02, Enum.PartType.Ball)

	local impactCenter = root.Position + dir * 6.5
	AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(impactCenter, impactCenter + dir) * CFrame.Angles(math.rad(90), 0, 0), 1.6, 12.5, 1.1, auraCol, 0.30)
	AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.2, 0), nil, 8)

	local startClock = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.06, duration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent then
			conn:Disconnect()
			armR:Destroy()
			palmR:Destroy()
			armL:Destroy()
			palmL:Destroy()
			return
		end
		local reach = 13.5 * (if p < 0.4 then (p / 0.4) else math.max(0, 1 - (p - 0.4) / 0.6))
		for _, spec in { { A = armR, P = palmR, X = 1.0 }, { A = armL, P = palmL, X = -1.0 } } do
			local sh = (root.CFrame * CFrame.new(spec.X, 0.45, -0.4)).Position
			local tip = sh + dir * math.max(1.2, reach)
			local len = math.max(0.6, (tip - sh).Magnitude)
			spec.A.Size = Vector3.new(0.72, 0.72, len)
			spec.A.CFrame = CFrame.lookAt((sh + tip) * 0.5, tip)
			spec.P.CFrame = CFrame.lookAt(tip, tip + dir)
		end
	end)
end

local function isCharacterInterrupted(character: Model): boolean
	local st = character:GetAttribute("State")
	return st == "Stunned" or st == "Ragdolled"
end

local function makeChildPart(
	parent: Instance,
	name: string,
	size: Vector3,
	col: Color3,
	mat: Enum.Material,
	trans: number,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = col
	p.Material = mat
	p.Transparency = trans
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = CFrame.new(0, -5000, 0)
	p.Parent = parent
	return p
end

-- Puxada elástica rápida dos dois punhos para trás no windup do Gatling Gun
function LuffyVFX.SpawnGomuGatlingWindup(character: Model, windup: number, isStoppedFn: (() -> boolean)?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local skinCol, auraCol = getSkinColor(character)
	local container = Instance.new("Folder")
	container.Name = "GatlingWindupVFX"
	container.Parent = makeVFXFolder()

	local armR = makeChildPart(container, "GatWindArmR", Vector3.new(0.56, 0.56, 1.0), skinCol, Enum.Material.SmoothPlastic, 0.06)
	local fistR = makeChildPart(container, "GatWindFistR", Vector3.new(1.30, 1.30, 1.35), skinCol, Enum.Material.SmoothPlastic, 0.02, Enum.PartType.Ball)
	local armL = makeChildPart(container, "GatWindArmL", Vector3.new(0.56, 0.56, 1.0), skinCol, Enum.Material.SmoothPlastic, 0.06)
	local fistL = makeChildPart(container, "GatWindFistL", Vector3.new(1.30, 1.30, 1.35), skinCol, Enum.Material.SmoothPlastic, 0.02, Enum.PartType.Ball)

	AnimeVFX.FlashCharacterRim(character, auraCol, math.max(0.12, windup))
	local startClock = os.clock()
	local dur = math.max(0.06, windup)
	local ringFired = false

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / dur, 0, 1)
		if p >= 1 or not character.Parent or not root.Parent or isCharacterInterrupted(character) or (isStoppedFn and isStoppedFn()) then
			conn:Disconnect()
			container:Destroy()
			return
		end

		local pull = 1.6 + 4.8 * (1 - ((1 - p) ^ 3))
		local backDir = -root.CFrame.LookVector
		local rightVec = root.CFrame.RightVector
		local upVec = root.CFrame.UpVector

		for idx, spec in { { A = armR, F = fistR, Side = 1 }, { A = armL, F = fistL, Side = -1 } } do
			local sh = (root.CFrame * CFrame.new(spec.Side * 1.1, 0.42, 0.15)).Position
			local tip = sh + backDir * pull + rightVec * (spec.Side * 0.85) - upVec * 0.15
			local len = math.max(0.5, (tip - sh).Magnitude)
			spec.A.Size = Vector3.new(0.54, 0.54, len)
			spec.A.CFrame = CFrame.lookAt((sh + tip) * 0.5, tip)
			spec.F.CFrame = CFrame.lookAt(tip, sh)
			if not ringFired and idx == 1 and p > 0.35 then
				ringFired = true
				AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(root.Position, root.Position - backDir) * CFrame.Angles(math.rad(90), 0, 0), 3.6, 1.1, 0.35, auraCol, 0.14)
			end
		end
	end)
end

type GatlingArmSlot = {
	Shaft: Part,
	Fist: Part,
	MachCap: Part,
	Active: boolean,
	StartAt: number,
	Life: number,
	Side: number,
	SpreadX: number,
	SpreadY: number,
	MaxReach: number,
	PeakShocked: boolean,
}

-- Rajada frenética de dezenas de socos elásticos conectados aos ombros (Gomu Gomu no Gatling Gun)
function LuffyVFX.SpawnGomuGatling(character: Model, aimDir: Vector3, duration: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end

	local skinCol, auraCol = getSkinColor(character)
	local isGear2 = character:GetAttribute("SkinId") == "GearSecond"
	local perf = AnimeVFX.IsPerformanceMode()
	local slotCount = if perf then 6 else 11
	local spawnInterval = if perf then 0.028 else 0.017
	local hideCF = CFrame.new(0, -5000, 0)

	local container = Instance.new("Folder")
	container.Name = "GomuGatlingVolley"
	container.Parent = makeVFXFolder()

	local slots: { GatlingArmSlot } = {}
	for i = 1, slotCount do
		local shaft = makeChildPart(container, "GatArm_" .. i, Vector3.new(0.48, 0.48, 1.0), skinCol, Enum.Material.SmoothPlastic, 0.10)
		local fist = makeChildPart(container, "GatFist_" .. i, Vector3.new(1.32, 1.32, 1.65), skinCol, Enum.Material.SmoothPlastic, 0.04, Enum.PartType.Ball)
		local machCap = makeChildPart(
			container,
			"GatMach_" .. i,
			Vector3.new(1.62, 1.62, 2.05),
			if isGear2 then VEST_RED else auraCol,
			Enum.Material.Neon,
			0.62,
			Enum.PartType.Ball
		)
		table.insert(slots, {
			Shaft = shaft,
			Fist = fist,
			MachCap = machCap,
			Active = false,
			StartAt = 0,
			Life = 0.115,
			Side = if i % 2 == 0 then 1 else -1,
			SpreadX = 0,
			SpreadY = 0,
			MaxReach = 15,
			PeakShocked = false,
		})
	end

	-- Par de braços pesados exclusivos para o golpe duplo final (tick #13)
	local finShaftR = makeChildPart(container, "GatFinArmR", Vector3.new(0.72, 0.72, 1.0), skinCol, Enum.Material.SmoothPlastic, 1)
	local finFistR = makeChildPart(container, "GatFinFistR", Vector3.new(1.85, 1.85, 2.15), skinCol, Enum.Material.SmoothPlastic, 1, Enum.PartType.Ball)
	local finShaftL = makeChildPart(container, "GatFinArmL", Vector3.new(0.72, 0.72, 1.0), skinCol, Enum.Material.SmoothPlastic, 1)
	local finFistL = makeChildPart(container, "GatFinFistL", Vector3.new(1.85, 1.85, 2.15), skinCol, Enum.Material.SmoothPlastic, 1, Enum.PartType.Ball)

	local initPitchY = if aimDir.Magnitude > 0.05 then aimDir.Unit.Y else 0
	local startClock = os.clock()
	local totalDur = math.max(0.24, duration)
	local finisherStart = math.max(0.12, totalDur - 0.16)
	local lastSpawnAt = -1
	local nextSlotIdx = 1
	local nextSide = 1
	local punchCounter = 0
	local lastDustAt = 0
	local finisherBurstDone = false

	AnimeVFX.SpawnShockwaveRing(
		CFrame.lookAt(root.Position + root.CFrame.LookVector * 2.2, root.Position + root.CFrame.LookVector * 8) * CFrame.Angles(math.rad(90), 0, 0),
		1.2,
		7.8,
		0.7,
		auraCol,
		0.20
	)

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local elapsed = now - startClock
		if elapsed >= totalDur or not character.Parent or not root.Parent or isCharacterInterrupted(character) then
			conn:Disconnect()
			container:Destroy()
			return
		end

		-- Direção viva acompanhando a rotação do Luffy em tempo real (com suporte a mira vertical livre)
		local look = root.CFrame.LookVector
		local liveDir = look
		if character:GetAttribute("SkillFreeAim") == true and math.abs(initPitchY) > 0.08 then
			local flat = Vector3.new(look.X, 0, look.Z)
			local flatMag = flat.Magnitude
			if flatMag > 0.05 then
				local horizScale = math.sqrt(math.max(0.08, 1 - initPitchY * initPitchY))
				liveDir = ((flat / flatMag) * horizScale + Vector3.new(0, initPitchY, 0)).Unit
			end
		end

		local right = liveDir:Cross(Vector3.new(0, 1, 0))
		if right.Magnitude < 0.05 then
			right = root.CFrame.RightVector
		else
			right = right.Unit
		end
		local up = right:Cross(liveDir).Unit

		-- Dispara novos punhos elásticos em cone denso enquanto não chegou no golpe final
		if elapsed < finisherStart and (elapsed - lastSpawnAt) >= spawnInterval then
			lastSpawnAt = elapsed
			local slot = slots[nextSlotIdx]
			nextSlotIdx = (nextSlotIdx % slotCount) + 1
			nextSide = -nextSide
			punchCounter += 1

			-- Distribuição cônica orgânica combinando centro letal e bordas largas
			local radial = (math.random() ^ 0.75)
			local angle = math.random() * math.pi * 2
			slot.Active = true
			slot.StartAt = now
			slot.Life = 0.095 + math.random() * 0.035
			slot.Side = nextSide
			slot.SpreadX = math.cos(angle) * 4.2 * radial + nextSide * 0.45
			slot.SpreadY = math.sin(angle) * 2.5 * radial + 0.28
			slot.MaxReach = 12.8 + math.random() * 5.4
			slot.PeakShocked = false
		end

		-- Poeira de recuo nos pés durante a metralhadora
		if not perf and elapsed < finisherStart and (elapsed - lastDustAt) >= 0.16 then
			lastDustAt = elapsed
			AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.35, 0) - liveDir * 0.6, nil, 4)
		end

		-- Atualiza cada braço elástico ativo (estica do ombro -> ápice com compressão de ar -> chicoteia de volta)
		for idx, slot in slots do
			if not slot.Active then
				continue
			end
			local u = (now - slot.StartAt) / slot.Life
			if u >= 1 then
				slot.Active = false
				slot.Shaft.CFrame = hideCF
				slot.Fist.CFrame = hideCF
				slot.MachCap.CFrame = hideCF
				continue
			end

			local shoulderOrigin = (root.CFrame * CFrame.new(slot.Side * 1.05, 0.42, -0.25)).Position
				+ right * (slot.SpreadX * 0.16)
				+ up * (slot.SpreadY * 0.16)
			local fullTarget = root.Position + liveDir * slot.MaxReach + right * slot.SpreadX + up * slot.SpreadY

			local ext: number
			if u < 0.44 then
				local k = 1 - (u / 0.44)
				ext = 1 - (k * k * k)
			else
				local k = (u - 0.44) / 0.56
				ext = math.max(0.06, 1 - (k ^ 1.55))
			end

			local tipPos = shoulderOrigin:Lerp(fullTarget, ext)
			local delta = tipPos - shoulderOrigin
			local len = math.max(0.55, delta.Magnitude)
			local armDir = if delta.Magnitude > 0.02 then delta.Unit else liveDir

			-- Afinamento elástico quando estica ao máximo + squash & stretch do punho
			local thickness = 0.52 - ext * 0.13
			local fade = if u > 0.68 then ((u - 0.68) / 0.32) else 0
			slot.Shaft.Size = Vector3.new(thickness, thickness, len)
			slot.Shaft.Transparency = 0.08 + fade * 0.85
			slot.Shaft.CFrame = CFrame.lookAt((shoulderOrigin + tipPos) * 0.5, tipPos)

			local stretchZ = if u < 0.44 then (1.45 + ext * 0.55) else (1.75 - ((u - 0.44) / 0.56) * 0.45)
			local squashXY = if (u >= 0.38 and u <= 0.54) then 1.48 else 1.28
			slot.Fist.Size = Vector3.new(squashXY, squashXY, stretchZ)
			slot.Fist.Transparency = 0.03 + fade * 0.90
			slot.Fist.CFrame = CFrame.lookAt(tipPos, tipPos + armDir)

			-- Cone de ar supersônico envolvendo o punho no disparo
			if u < 0.64 then
				local machFade = u / 0.64
				slot.MachCap.Size = Vector3.new(squashXY * 1.24, squashXY * 1.24, stretchZ * 1.28)
				slot.MachCap.Transparency = 0.56 + machFade * 0.42
				slot.MachCap.CFrame = CFrame.lookAt(tipPos - armDir * 0.18, tipPos + armDir)
			else
				slot.MachCap.CFrame = hideCF
			end

			if not slot.PeakShocked and u >= 0.42 then
				slot.PeakShocked = true
				if (idx + punchCounter) % (if perf then 4 else 2) == 0 then
					AnimeVFX.SpawnShockwaveRing(
						CFrame.lookAt(tipPos, tipPos + armDir) * CFrame.Angles(math.rad(90), 0, 0),
						0.55,
						3.4,
						0.32,
						auraCol,
						0.12
					)
				end
			end
		end

		-- Clímax do último hit (#13): disparo duplo central pesado lançando onda de choque grande
		if elapsed >= finisherStart then
			local finU = math.clamp((elapsed - finisherStart) / math.max(0.08, totalDur - finisherStart), 0, 1)
			local finExt = if finU < 0.38
				then (1 - ((1 - finU / 0.38) ^ 3))
				else math.max(0.05, 1 - ((finU - 0.38) / 0.62) ^ 1.5)
			local finFade = if finU > 0.65 then ((finU - 0.65) / 0.35) else 0

			for _, spec in { { S = finShaftR, F = finFistR, Side = 1 }, { S = finShaftL, F = finFistL, Side = -1 } } do
				local sh = (root.CFrame * CFrame.new(spec.Side * 1.05, 0.44, -0.30)).Position
				local target = root.Position + liveDir * (18.2 * finExt) + right * (spec.Side * 0.92) + up * 0.32
				local len = math.max(0.8, (target - sh).Magnitude)
				spec.S.Size = Vector3.new(0.68, 0.68, len)
				spec.S.Transparency = 0.04 + finFade * 0.92
				spec.S.CFrame = CFrame.lookAt((sh + target) * 0.5, target)
				spec.F.Transparency = 0.02 + finFade * 0.94
				spec.F.CFrame = CFrame.lookAt(target, target + liveDir)
			end

			if not finisherBurstDone and finU >= 0.30 then
				finisherBurstDone = true
				local slamOrigin = root.Position + liveDir * 15.5 + up * 0.32
				local ringCF = CFrame.lookAt(slamOrigin, slamOrigin + liveDir) * CFrame.Angles(math.rad(90), 0, 0)
				AnimeVFX.SpawnShockwaveRing(ringCF, 1.6, 11.8, 0.95, auraCol, 0.26)
				AnimeVFX.SpawnCelBurst(slamOrigin, auraCol, if isGear2 then VEST_RED else skinCol, 2.2, if perf then 6 else 10, 0.22)
				AnimeVFX.FlashCharacterRim(character, auraCol, 0.18)
			end
		end
	end)
end

-- Perna esticada giratória varrendo 270 graus em volta do Luffy (Gomu Gomu no Whip)
function LuffyVFX.SpawnGomuWhip(character: Model, windup: number, totalDuration: number, radius: number)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local skinCol, auraCol = getSkinColor(character)
	local legShaft = makePart("GomuWhipLeg", Vector3.new(0.86, 0.86, 1.0), skinCol, Enum.Material.SmoothPlastic, 0.04)
	local footBall = makePart("GomuWhipFoot", Vector3.new(1.85, 1.2, 2.4), Color3.fromRGB(168, 120, 66), Enum.Material.Wood, 0.02)

	local startClock = os.clock()
	local crescentFired = false
	local startYaw = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z)

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.1, totalDuration), 0, 1)
		if p >= 1 or not character.Parent or not root.Parent then
			conn:Disconnect()
			legShaft:Destroy()
			footBall:Destroy()
			return
		end
		if elapsed < windup then
			legShaft.Transparency = 1
			footBall.Transparency = 1
			return
		end
		legShaft.Transparency = 0.04
		footBall.Transparency = 0.02
		local sweepT = math.clamp((elapsed - windup) / math.max(0.08, totalDuration - windup), 0, 1)
		if not crescentFired then
			crescentFired = true
			AnimeVFX.SpawnCrescentSlash(CFrame.new(root.Position) * CFrame.Angles(0, startYaw, 0), radius * 0.45, radius, 250, 1.45, auraCol, VEST_RED, 0.34, 240)
			AnimeVFX.SpawnDustBurst(root.Position - Vector3.new(0, 2.2, 0), nil, 10)
		end

		local curYaw = startYaw - math.rad(115) + math.rad(275) * sweepT
		local legDir = Vector3.new(-math.sin(curYaw), 0, -math.cos(curYaw))
		local hipPos = root.Position + Vector3.new(0, -0.45, 0)
		local len = radius * math.sin(math.clamp(sweepT * math.pi, 0.15, math.pi * 0.85))
		local tipPos = hipPos + legDir * math.max(4.0, len)
		legShaft.Size = Vector3.new(0.84, 0.84, math.max(2.0, (tipPos - hipPos).Magnitude))
		legShaft.CFrame = CFrame.lookAt((hipPos + tipPos) * 0.5, tipPos)
		footBall.CFrame = CFrame.lookAt(tipPos, tipPos + legDir)
	end)
end

return LuffyVFX
