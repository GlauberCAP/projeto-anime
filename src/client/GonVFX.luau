--!strict

-- VFX próprios do Gon Freecss (Hunter x Hunter):
-- Nen Dourado/Âmbar de Jajanken (Pedra, Papel, Tesoura) e Erguer o Piso com placas da arena - 100% em 3D sem ParticleEmitter.

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

local GonVFX = {}

local NEN_GOLD = Color3.fromRGB(255, 196, 48)
local NEN_ORANGE = Color3.fromRGB(255, 118, 28)
local NEN_CORE = Color3.fromRGB(255, 245, 175)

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

function GonVFX.SpawnM1Nen(character: Model, comboStep: number)
	local limbName = if comboStep == 2
		then (if character:FindFirstChild("RightFoot") then "RightFoot" else "RightLowerLeg")
		elseif comboStep == 4 then (if character:FindFirstChild("LeftHand") then "LeftHand" else "LeftLowerArm")
		else (if character:FindFirstChild("RightHand") then "RightHand" else "RightLowerArm")
	local isFinisher = comboStep >= 5
	AnimeVFX.AttachLimbTrail(character, limbName, NEN_CORE, NEN_GOLD, if isFinisher then 0.34 else 0.20, if isFinisher then 1.0 else 0.68)
end

-- Aura concentrada de Jajanken no punho direito durante a carga ("Primeiro vem Pedra...")
function GonVFX.SpawnJajankenCharge(character: Model, duration: number, variant: string, isStoppedFn: (() -> boolean)?)
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hand or not root then
		return
	end

	local mainCol = if variant == "Paper" then NEN_ORANGE else NEN_GOLD
	local core = Instance.new("Part")
	core.Name = "JajankenNenCore"
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(0.4, 0.4, 0.4)
	core.Color = NEN_CORE
	core.Material = Enum.Material.Neon
	core.Transparency = 0.08
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Parent = makeVFXFolder()

	local shell = core:Clone()
	shell.Name = "JajankenNenShell"
	shell.Color = mainCol
	shell.Transparency = 0.36
	shell.Parent = core.Parent

	AnimeVFX.SpawnShockwaveRing(CFrame.new(root.Position - Vector3.new(0, 2.2, 0)), 0.8, 6.2, 0.55, mainCol, 0.26)

	local startClock = os.clock()
	local lastArc = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.05, duration), 0, 1)
		if p >= 1 or not character.Parent or not hand.Parent or (isStoppedFn and isStoppedFn()) then
			conn:Disconnect()
			core:Destroy()
			shell:Destroy()
			return
		end
		local scale = 0.4 + 1.0 * (1 - ((1 - p) ^ 2)) + math.sin(elapsed * 28) * 0.12
		core.Size = Vector3.new(1.3, 1.3, 1.3) * scale
		shell.Size = Vector3.new(2.05, 2.05, 2.05) * scale
		core.CFrame = CFrame.new(hand.Position)
		shell.CFrame = CFrame.new(hand.Position)

		if (os.clock() - lastArc) >= 0.06 then
			lastArc = os.clock()
			AnimeVFX.SpawnSparkShards(hand.Position, 3, NEN_CORE, mainCol, 14, 0.24, 0)
		end
	end)
end

-- 1: Explosão massiva dourada de Jajanken: Pedra
function GonVFX.SpawnJajankenRockImpact(pos: Vector3, aimDir: Vector3)
	AnimeVFX.PlayImpactFrame(NEN_GOLD, 0.08, true)
	AnimeVFX.FlashSpeedLines(NEN_GOLD, 0.34, 0.82)
	AnimeVFX.SpawnCelBurst(pos, 2.4, 14.5, NEN_CORE, NEN_ORANGE, 0.38, 22)
	AnimeVFX.SpawnShockwaveRing(CFrame.lookAt(pos, pos + aimDir) * CFrame.Angles(math.rad(90), 0, 0), 1.6, 13.5, 1.15, NEN_GOLD, 0.32)
	AnimeVFX.SpawnGroundCrater(pos, 6.8, 12)
	AnimeVFX.SpawnGroundCrack(pos, aimDir, 15.0, NEN_GOLD)
end

local activePaperProjs: { [string]: { Core: Part, Shell: Part, Conn: RBXScriptConnection?, Done: boolean } } = {}

function GonVFX.StopJajankenPaper(projId: string, hitPos: Vector3?)
	local st = activePaperProjs[projId]
	if not st or st.Done then
		return
	end
	st.Done = true
	activePaperProjs[projId] = nil
	if st.Conn then
		st.Conn:Disconnect()
		st.Conn = nil
	end
	local pPos = hitPos or (if st.Core.Parent then st.Core.Position else nil)
	if st.Core.Parent then
		st.Core:Destroy()
	end
	if st.Shell.Parent then
		st.Shell:Destroy()
	end
	if pPos then
		AnimeVFX.SpawnCelBurst(pPos, 1.8, 10.5, NEN_CORE, NEN_ORANGE, 0.32, 16)
		AnimeVFX.SpawnShockwaveRing(CFrame.new(pPos), 1.0, 9.0, 0.85, NEN_GOLD, 0.26)
	end
end

-- 2: Projétil de Nen dourado/laranja (Jajanken: Papel)
function GonVFX.SpawnJajankenPaper(projId: string, startPos: Vector3, aimDir: Vector3, distance: number, duration: number)
	GonVFX.StopJajankenPaper(projId, nil)
	local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else Vector3.new(0, 0, -1)

	local core = Instance.new("Part")
	core.Name = "JajankenPaperCore"
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(2.2, 2.2, 2.2)
	core.Color = NEN_CORE
	core.Material = Enum.Material.Neon
	core.Transparency = 0.06
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.CFrame = CFrame.new(startPos)
	core.Parent = makeVFXFolder()

	local shell = core:Clone()
	shell.Name = "JajankenPaperShell"
	shell.Size = Vector3.new(3.2, 3.2, 3.2)
	shell.Color = NEN_ORANGE
	shell.Transparency = 0.36
	shell.Parent = core.Parent

	local state = { Core = core, Shell = shell, Conn = nil :: RBXScriptConnection?, Done = false }
	activePaperProjs[projId] = state

	local startClock = os.clock()
	local lastRing = 0
	local baseRot = CFrame.lookAt(startPos, startPos + dir).Rotation
	state.Conn = RunService.RenderStepped:Connect(function()
		if state.Done then
			return
		end
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.05, duration), 0, 1)
		local pos = startPos + dir * (distance * p)
		local pulse = 1 + math.sin(elapsed * 22) * 0.08
		core.CFrame = CFrame.new(pos)
		shell.CFrame = CFrame.new(pos)
		shell.Size = Vector3.new(3.2, 3.2, 3.2) * pulse
		if (os.clock() - lastRing) >= 0.08 then
			lastRing = os.clock()
			AnimeVFX.SpawnShockwaveRing(CFrame.new(pos) * baseRot * CFrame.Angles(math.rad(90), 0, 0), 1.6, 4.2, 0.35, NEN_GOLD, 0.16)
		end
		if p >= 1 then
			GonVFX.StopJajankenPaper(projId, nil)
		end
	end)
end

-- 3: Lâmina longa de Nen na mão direita e corte horizontal amplo (Jajanken: Tesoura)
function GonVFX.SpawnJajankenScissors(character: Model, aimDir: Vector3, windup: number, totalDuration: number)
	local hand = (character:FindFirstChild("RightHand") or character:FindFirstChild("RightLowerArm")) :: BasePart?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hand or not root then
		return
	end

	local blade = Instance.new("Part")
	blade.Name = "JajankenScissorsBlade"
	blade.Size = Vector3.new(0.24, 0.56, 7.6)
	blade.Color = NEN_GOLD
	blade.Material = Enum.Material.Neon
	blade.Transparency = 0.10
	blade.CanCollide = false
	blade.CanQuery = false
	blade.CanTouch = false
	blade.Massless = true
	blade.CastShadow = false
	blade.CFrame = hand.CFrame * CFrame.new(0, -4.1, 0) * CFrame.Angles(math.rad(90), 0, 0)
	blade.Parent = makeVFXFolder()

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = blade
	weld.Parent = blade

	Debris:AddItem(blade, math.max(0.1, totalDuration))

	task.delay(windup, function()
		if not character.Parent or not root.Parent then
			return
		end
		local dir = if aimDir.Magnitude > 0.05 then aimDir.Unit else root.CFrame.LookVector
		local slashCF = CFrame.lookAt(root.Position + dir * 2.2, root.Position + dir * 10) * CFrame.Angles(0, 0, math.rad(-12))
		AnimeVFX.SpawnCrescentSlash(slashCF, 3.2, 11.5, 165, 1.35, NEN_CORE, NEN_GOLD, 0.28, 85)
		AnimeVFX.SpawnSparkShards(root.Position + dir * 5.0, 10, NEN_CORE, NEN_GOLD, 28, 0.42, 0)
	end)
end

-- 4: Erguer o Piso (vs Hisoka) — levanta placa gigante do chão e estilhaços lançados à frente
function GonVFX.SpawnFloorFlip(
	originCF: CFrame,
	slabColor: Color3,
	slabMaterial: Enum.Material,
	distance: number,
	duration: number
)
	local fwd = Vector3.new(originCF.LookVector.X, 0, originCF.LookVector.Z)
	fwd = if fwd.Magnitude > 0.05 then fwd.Unit else Vector3.new(0, 0, -1)
	local right = fwd:Cross(Vector3.new(0, 1, 0)).Unit
	local groundPos = originCF.Position - Vector3.new(0, 2.8, 0) + fwd * 5.5
	local folder = makeVFXFolder()

	AnimeVFX.PlayImpactFrame(NEN_GOLD, 0.08, false)
	AnimeVFX.SpawnDustBurst(groundPos, nil, 12)
	AnimeVFX.SpawnGroundCrater(groundPos, 8.2, 12)
	AnimeVFX.SpawnShockwaveRing(CFrame.new(groundPos), 1.8, 14.0, 1.2, NEN_GOLD, 0.34)

	type Chunk = { Part: Part, StartPos: Vector3, Vel: Vector3, Spin: Vector3, StartPitch: number }
	local chunks: { Chunk } = {}

	-- Placa central gigante arrancada do piso tombando para frente
	local mainSlab = Instance.new("Part")
	mainSlab.Name = "FloorFlipMainSlab"
	mainSlab.Size = Vector3.new(10.5, 1.4, 8.5)
	mainSlab.Color = slabColor
	mainSlab.Material = slabMaterial
	mainSlab.Anchored = true
	mainSlab.CanCollide = false
	mainSlab.CanQuery = false
	mainSlab.CanTouch = false
	mainSlab.CastShadow = false
	mainSlab.Parent = folder

	table.insert(chunks, {
		Part = mainSlab,
		StartPos = groundPos + Vector3.new(0, 0.2, 0),
		Vel = fwd * (distance / math.max(0.2, duration)) + Vector3.new(0, 26, 0),
		Spin = Vector3.new(3.6, 0.4, 0),
		StartPitch = math.rad(-28),
	})

	for i = 1, 5 do
		local c = Instance.new("Part")
		c.Name = "FloorFlipChunk" .. i
		c.Size = Vector3.new(2.8 + (i % 3) * 1.1, 1.2 + (i % 2) * 0.6, 2.6 + (i % 2) * 1.2)
		c.Color = slabColor
		c.Material = slabMaterial
		c.Anchored = true
		c.CanCollide = false
		c.CanQuery = false
		c.CanTouch = false
		c.CastShadow = false
		c.Parent = folder
		local sideOff = (i - 3) * 2.6
		table.insert(chunks, {
			Part = c,
			StartPos = groundPos + right * sideOff + fwd * ((i % 2) * 2.2),
			Vel = fwd * ((distance * (0.85 + (i % 3) * 0.14)) / math.max(0.2, duration)) + right * (sideOff * 2.4) + Vector3.new(0, 22 + i * 3, 0),
			Spin = Vector3.new(5 + i, (i % 2 == 0 and 4 or -4), 3),
			StartPitch = 0,
		})
	end

	local startClock = os.clock()
	local baseRot = CFrame.lookAt(groundPos, groundPos + fwd).Rotation
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - startClock
		local p = math.clamp(elapsed / math.max(0.1, duration + 0.15), 0, 1)
		for _, ch in chunks do
			if not ch.Part.Parent then
				continue
			end
			local pos = ch.StartPos + ch.Vel * elapsed + Vector3.new(0, -28 * elapsed * elapsed, 0)
			local rot = baseRot * CFrame.Angles(ch.StartPitch + ch.Spin.X * elapsed, ch.Spin.Y * elapsed, ch.Spin.Z * elapsed)
			ch.Part.CFrame = CFrame.new(pos) * rot
			if p > 0.72 then
				ch.Part.Transparency = (p - 0.72) / 0.28
			end
		end
		if p >= 1 then
			conn:Disconnect()
			for _, ch in chunks do
				if ch.Part.Parent then
					ch.Part:Destroy()
				end
			end
		end
	end)
end

return GonVFX
