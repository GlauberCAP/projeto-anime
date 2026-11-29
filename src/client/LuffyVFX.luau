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

-- Rajada frenética de dezenas de socos elásticos (Gomu Gomu no Gatling Gun)
function LuffyVFX.SpawnGomuGatling(character: Model, aimDir: Vector3, duration: number)
	local skinCol, auraCol = getSkinColor(character)
	local startClock = os.clock()
	task.spawn(function()
		while (os.clock() - startClock) < duration and character.Parent do
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root then
				break
			end
			local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
			local right = dir:Cross(Vector3.new(0, 1, 0))
			if right.Magnitude < 0.05 then
				right = Vector3.new(1, 0, 0)
			end
			right = right.Unit
			local up = right:Cross(dir).Unit

			local ox = (math.random() - 0.5) * 4.4
			local oy = (math.random() - 0.5) * 3.0 + 0.3
			local len = 9.5 + math.random() * 6.0
			local origin = root.Position + right * ox + up * oy + dir * 1.4
			local endPos = origin + dir * len

			local shaft = makePart("GatlingArm", Vector3.new(0.46, 0.46, len), skinCol, Enum.Material.SmoothPlastic, 0.22)
			shaft.CFrame = CFrame.lookAt((origin + endPos) * 0.5, endPos)
			local fist = makePart("GatlingFist", Vector3.new(1.25, 1.25, 1.35), skinCol, Enum.Material.SmoothPlastic, 0.12, Enum.PartType.Ball)
			fist.CFrame = CFrame.new(endPos)
			AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(endPos, endPos + dir) * CFrame.Angles(math.rad(90), 0, 0), 0.5, 2.8, 0.3, auraCol, 0.12)
			Debris:AddItem(shaft, 0.09)
			Debris:AddItem(fist, 0.10)
			task.wait(0.042)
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
