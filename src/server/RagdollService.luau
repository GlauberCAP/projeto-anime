--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Constants = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Constants"))

local RagdollService = {}

type JointLimitSpec = {
	Upper: number,
	TwistL: number,
	TwistU: number,
}

type RagdollRecord = {
	DisabledMotors: { Motor6D },
	CreatedInstances: { Instance },
	SavedCanCollide: { { Part: BasePart, CanCollide: boolean } },
	PrevPlatformStand: boolean,
	PrevAutoRotate: boolean,
	PrevRootCanCollide: boolean,
}

local JOINT_LIMITS: { [string]: JointLimitSpec } = {
	Neck = { Upper = 55, TwistL = -45, TwistU = 45 },
	Waist = { Upper = 55, TwistL = -40, TwistU = 40 },
	RightShoulder = { Upper = 115, TwistL = -90, TwistU = 90 },
	RightElbow = { Upper = 95, TwistL = -25, TwistU = 25 },
	RightWrist = { Upper = 50, TwistL = -30, TwistU = 30 },
	LeftShoulder = { Upper = 115, TwistL = -90, TwistU = 90 },
	LeftElbow = { Upper = 95, TwistL = -25, TwistU = 25 },
	LeftWrist = { Upper = 50, TwistL = -30, TwistU = 30 },
	RightHip = { Upper = 105, TwistL = -55, TwistU = 55 },
	RightKnee = { Upper = 95, TwistL = -20, TwistU = 20 },
	RightAnkle = { Upper = 45, TwistL = -25, TwistU = 25 },
	LeftHip = { Upper = 105, TwistL = -55, TwistU = 55 },
	LeftKnee = { Upper = 95, TwistL = -20, TwistU = 20 },
	LeftAnkle = { Upper = 45, TwistL = -25, TwistU = 25 },
}

local FLOPPY_LIMBS: { string } = {
	"Head",
	"UpperTorso",
	"LeftUpperArm",
	"LeftLowerArm",
	"RightUpperArm",
	"RightLowerArm",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"RightUpperLeg",
	"RightLowerLeg",
}

local COLLIDE_PARTS: { [string]: boolean } = {
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
	RightUpperArm = true,
	RightLowerArm = true,
	LeftUpperArm = true,
	LeftLowerArm = true,
	RightUpperLeg = true,
	RightLowerLeg = true,
	LeftUpperLeg = true,
	LeftLowerLeg = true,
}

local NO_COLLIDE_PAIRS: { { string } } = {
	{ "UpperTorso", "LowerTorso" },
	{ "UpperTorso", "Head" },
	{ "LowerTorso", "Head" },
	{ "UpperTorso", "RightUpperArm" },
	{ "UpperTorso", "LeftUpperArm" },
	{ "LowerTorso", "RightUpperArm" },
	{ "LowerTorso", "LeftUpperArm" },
	{ "LowerTorso", "RightLowerArm" },
	{ "LowerTorso", "LeftLowerArm" },
	{ "Head", "RightUpperArm" },
	{ "Head", "LeftUpperArm" },
	{ "LowerTorso", "RightUpperLeg" },
	{ "LowerTorso", "LeftUpperLeg" },
	{ "UpperTorso", "RightUpperLeg" },
	{ "UpperTorso", "LeftUpperLeg" },
	{ "RightUpperArm", "RightLowerArm" },
	{ "LeftUpperArm", "LeftLowerArm" },
	{ "RightUpperLeg", "RightLowerLeg" },
	{ "LeftUpperLeg", "LeftLowerLeg" },
	{ "RightUpperLeg", "LeftUpperLeg" },
	{ "RightLowerLeg", "LeftLowerLeg" },
}

type PinRecord = {
	PrevAnchored: boolean,
	Normal: Vector3,
	PrevPlatformStand: boolean,
	PrevAutoRotate: boolean,
}

local activeRecords: { [Model]: RagdollRecord } = {}
local pinTokens: { [Model]: number } = {}
local pinnedRecords: { [Model]: PinRecord } = {}

local function getRigAttachments(motor: Motor6D, record: RagdollRecord): (Attachment?, Attachment?)
	local p0 = motor.Part0
	local p1 = motor.Part1
	if not p0 or not p1 then
		return nil, nil
	end

	local attName = motor.Name .. "RigAttachment"
	local att0 = p0:FindFirstChild(attName)
	local att1 = p1:FindFirstChild(attName)

	local a0: Attachment? = if att0 and att0:IsA("Attachment") then att0 else nil
	local a1: Attachment? = if att1 and att1:IsA("Attachment") then att1 else nil

	if not a0 then
		local temp0 = Instance.new("Attachment")
		temp0.Name = "RagdollTempAtt0_" .. motor.Name
		temp0.CFrame = motor.C0
		temp0.Parent = p0
		table.insert(record.CreatedInstances, temp0)
		a0 = temp0
	end
	if not a1 then
		local temp1 = Instance.new("Attachment")
		temp1.Name = "RagdollTempAtt1_" .. motor.Name
		temp1.CFrame = motor.C1
		temp1.Parent = p1
		table.insert(record.CreatedInstances, temp1)
		a1 = temp1
	end

	return a0, a1
end

local function buildRecoveryRayParams(character: Model): RaycastParams
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { character }
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:FindFirstChildOfClass("Humanoid") then
			table.insert(exclude, child)
		elseif child.Name == "AnimeVFX" or child.Name == "VFX" or child.Name == "HitboxDebug" then
			table.insert(exclude, child)
		end
	end
	rp.FilterDescendantsInstances = exclude
	rp.RespectCanCollide = true
	return rp
end

function RagdollService.IsRagdolled(character: Model): boolean
	return activeRecords[character] ~= nil or character:GetAttribute("PhysicsRagdoll") == true
end

function RagdollService.IsPinned(character: Model): boolean
	return pinnedRecords[character] ~= nil or character:GetAttribute("SurfacePinned") == true
end

function RagdollService.ClearPin(character: Model)
	pinTokens[character] = (pinTokens[character] or 0) + 1
	character:SetAttribute("SurfacePinned", nil)
	local rec = pinnedRecords[character]
	if not rec then
		return
	end
	pinnedRecords[character] = nil

	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = character:FindFirstChildOfClass("Humanoid")
	if root and root.Parent then
		root.Anchored = rec.PrevAnchored
		local n = rec.Normal
		local hip = if hum then hum.HipHeight else 2.0
		if math.abs(n.Y) < 0.55 then
			root.CFrame = root.CFrame + n * 0.9
			if not activeRecords[character] then
				local look = root.CFrame.LookVector
				local flat = Vector3.new(look.X, 0, look.Z)
				local dir = if flat.Magnitude > 0.05 then flat.Unit else n
				root.CFrame = CFrame.lookAt(root.Position, root.Position + Vector3.new(dir.X, 0, dir.Z))
				root.AssemblyAngularVelocity = Vector3.zero
			end
			root.AssemblyLinearVelocity = n * 8 + Vector3.new(0, 4, 0)
		else
			local floorRay = Workspace:Raycast(root.Position + Vector3.new(0, 4.0, 0), Vector3.new(0, -10, 0), buildRecoveryRayParams(character))
			local standPos = root.Position
			if floorRay then
				local minY = floorRay.Position.Y + root.Size.Y * 0.5 + (if activeRecords[character] then hip * 0.65 else hip + 0.15)
				if standPos.Y < minY then
					standPos = Vector3.new(standPos.X, minY, standPos.Z)
				end
			end
			if not activeRecords[character] then
				local look = root.CFrame.UpVector
				local flat = Vector3.new(look.X, 0, look.Z)
				local dir = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
				root.CFrame = CFrame.lookAt(standPos, standPos + dir)
				root.AssemblyAngularVelocity = Vector3.zero
			else
				root.CFrame = CFrame.new(standPos) * root.CFrame.Rotation
			end
			root.AssemblyLinearVelocity = Vector3.new(0, 4, 0)
		end
	end

	if hum and hum.Parent and not activeRecords[character] then
		hum.AutoRotate = rec.PrevAutoRotate
		hum.PlatformStand = rec.PrevPlatformStand
		hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
		hum:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

local function applyLimbDangleImpulse(character: Model)
	for _, limbName in FLOPPY_LIMBS do
		local limb = character:FindFirstChild(limbName)
		if limb and limb:IsA("BasePart") then
			limb.AssemblyAngularVelocity = Vector3.new(
				(math.random() - 0.5) * 18,
				(math.random() - 0.5) * 14,
				(math.random() - 0.5) * 18
			)
		end
	end
end

function RagdollService.ApplyTumble(character: Model, dir: Vector3?)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	applyLimbDangleImpulse(character)
	if not dir or dir.Magnitude < 0.05 then
		return
	end
	local u = dir.Unit
	if math.abs(u.Y) > 0.90 then
		-- Lançamento reto para cima: giro leve no próprio eixo para capotar no ar sem deslizar na horizontal ao cair
		local axis = root.CFrame.RightVector
		if axis.Magnitude > 0.01 then
			root.AssemblyAngularVelocity = axis.Unit * 5.2
		end
		return
	end
	-- Impulso angular proporcional ao knockback faz o corpo capotar naturalmente durante a repulsão
	local spinAxis = Vector3.new(u.Z * 1.1, (math.random() - 0.5) * 0.65, -u.X * 1.1)
	if spinAxis.Magnitude > 0.01 then
		root.AssemblyAngularVelocity = spinAxis.Unit * (8.5 + math.random() * 4.5)
	end
end

function RagdollService.Enable(character: Model, tumbleDir: Vector3?)
	if not Constants.Combat.EnablePhysicsRagdoll then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end

	if activeRecords[character] then
		character:SetAttribute("PhysicsRagdoll", true)
		if tumbleDir and not RagdollService.IsPinned(character) then
			RagdollService.ApplyTumble(character, tumbleDir)
		end
		return
	end

	local record: RagdollRecord = {
		DisabledMotors = {},
		CreatedInstances = {},
		SavedCanCollide = {},
		PrevPlatformStand = humanoid.PlatformStand,
		PrevAutoRotate = humanoid.AutoRotate,
		PrevRootCanCollide = root.CanCollide,
	}
	activeRecords[character] = record
	character:SetAttribute("PhysicsRagdoll", true)

	-- Mantém LowerTorso.Root ativo para o HumanoidRootPart acompanhar o torso (câmera, hitbox e impactos no chão)
	local lowerTorso = character:FindFirstChild("LowerTorso")
	if lowerTorso then
		local rootJoint = lowerTorso:FindFirstChild("Root")
		if rootJoint and rootJoint:IsA("Motor6D") then
			rootJoint.Transform = CFrame.identity
		end
	end

	for _, desc in character:GetDescendants() do
		if desc:IsA("Motor6D") then
			local limitSpec = JOINT_LIMITS[desc.Name]
			if limitSpec then
				local a0, a1 = getRigAttachments(desc, record)
				if a0 and a1 then
					local socket = Instance.new("BallSocketConstraint")
					socket.Name = "RagdollSocket_" .. desc.Name
					socket.Attachment0 = a0
					socket.Attachment1 = a1
					socket.LimitsEnabled = true
					socket.UpperAngle = limitSpec.Upper
					socket.TwistLimitsEnabled = true
					socket.TwistLowerAngle = limitSpec.TwistL
					socket.TwistUpperAngle = limitSpec.TwistU
					socket.MaxFrictionTorque = 0
					socket.Restitution = 0.25
					socket.Parent = desc.Parent
					table.insert(record.CreatedInstances, socket)

					desc.Transform = CFrame.identity
					desc.Enabled = false
					table.insert(record.DisabledMotors, desc)
				end
			end
		elseif desc:IsA("BasePart") then
			if desc == root then
				root.CanCollide = false
			elseif COLLIDE_PARTS[desc.Name] then
				table.insert(record.SavedCanCollide, {
					Part = desc,
					CanCollide = desc.CanCollide,
				})
				desc.CanCollide = true
			end
		end
	end

	for _, pair in NO_COLLIDE_PAIRS do
		local p0 = character:FindFirstChild(pair[1])
		local p1 = character:FindFirstChild(pair[2])
		if p0 and p0:IsA("BasePart") and p1 and p1:IsA("BasePart") then
			local nc = Instance.new("NoCollisionConstraint")
			nc.Name = "RagdollNoCollide_" .. pair[1] .. "_" .. pair[2]
			nc.Part0 = p0
			nc.Part1 = p1
			nc.Parent = root
			table.insert(record.CreatedInstances, nc)
		end
	end

	humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)

	RagdollService.ApplyTumble(character, tumbleDir)
end

function RagdollService.PinToSurface(
	character: Model,
	hitPos: Vector3,
	hitNormal: Vector3,
	pinDuration: number?,
	_peelDuration: number?
): CFrame?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil
	end
	if character:GetAttribute("GrabLocked") == true or character:GetAttribute("CustomKnockbackAnim") == true then
		return nil
	end

	RagdollService.ClearPin(character)
	if Constants.Combat.EnablePhysicsRagdoll and not RagdollService.IsRagdolled(character) then
		RagdollService.Enable(character)
	end

	local n = if hitNormal.Magnitude > 0.05 then hitNormal.Unit else Vector3.new(0, 1, 0)
	local isWall = math.abs(n.Y) < 0.55
	local pinCF: CFrame
	if isWall then
		local embedPos = hitPos + n * 0.65
		local tilt = CFrame.Angles(math.rad(-12), 0, math.rad((math.random() - 0.5) * 26))
		pinCF = CFrame.lookAt(embedPos, embedPos + n) * tilt
	else
		local embedPos = hitPos + n * 0.60
		local ang = math.random() * math.pi * 2
		local randUp = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local ref = if math.abs(n:Dot(randUp)) > 0.96 then Vector3.new(1, 0, 0) else randUp
		pinCF = CFrame.lookAt(embedPos, embedPos + n, ref)
	end

	local token = (pinTokens[character] or 0) + 1
	pinTokens[character] = token
	pinnedRecords[character] = {
		PrevAnchored = false,
		Normal = n,
		PrevPlatformStand = humanoid.PlatformStand,
		PrevAutoRotate = humanoid.AutoRotate,
	}
	character:SetAttribute("SurfacePinned", true)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	humanoid.PlatformStand = true
	humanoid.AutoRotate = false
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	root.CFrame = pinCF
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	if Constants.Combat.EnablePhysicsRagdoll then
		applyLimbDangleImpulse(character)
	end

	local pinSec = pinDuration or 1.60
	task.delay(pinSec, function()
		if character.Parent and pinTokens[character] == token then
			RagdollService.ClearPin(character)
		end
	end)

	return pinCF
end

function RagdollService.Disable(character: Model)
	RagdollService.ClearPin(character)
	character:SetAttribute("PhysicsRagdoll", nil)
	local record = activeRecords[character]
	if not record then
		-- Mesmo com EnablePhysicsRagdoll = false, garante que o corpo volte ao eixo vertical ao sair de Ragdolled/grabs
		if character.Parent and character:GetAttribute("GrabLocked") ~= true and character:GetAttribute("SurfacePinned") ~= true then
			local hum = character:FindFirstChildOfClass("Humanoid")
			local rootP = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and hum.Parent and hum.Health > 0 and rootP and rootP.Parent and not rootP.Anchored then
				local tilted = rootP.CFrame.UpVector.Y < 0.985
				if tilted or hum.PlatformStand then
					local look = rootP.CFrame.LookVector
					local flatLook = Vector3.new(look.X, 0, look.Z)
					if flatLook.Magnitude < 0.05 then
						local up = rootP.CFrame.UpVector
						flatLook = Vector3.new(up.X, 0, up.Z)
					end
					local dir = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)
					local targetPos = rootP.Position
					local floorRay = Workspace:Raycast(targetPos + Vector3.new(0, 3.5, 0), Vector3.new(0, -10, 0), buildRecoveryRayParams(character))
					if floorRay then
						local minStandY = floorRay.Position.Y + rootP.Size.Y * 0.5 + hum.HipHeight + 0.08
						if targetPos.Y < minStandY then
							targetPos = Vector3.new(targetPos.X, minStandY, targetPos.Z)
						end
					end
					rootP.AssemblyAngularVelocity = Vector3.zero
					rootP.CFrame = CFrame.lookAt(targetPos, targetPos + dir)
					hum.PlatformStand = false
					local st = hum:GetState()
					if st == Enum.HumanoidStateType.FallingDown
						or st == Enum.HumanoidStateType.Physics
						or st == Enum.HumanoidStateType.Ragdoll
					then
						hum:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
						hum:ChangeState(Enum.HumanoidStateType.GettingUp)
					end
				end
			end
		end
		return
	end
	activeRecords[character] = nil

	for _, inst in record.CreatedInstances do
		if inst and inst.Parent then
			inst:Destroy()
		end
	end

	for _, saved in record.SavedCanCollide do
		if saved.Part and saved.Part.Parent then
			saved.Part.CanCollide = saved.CanCollide
		end
	end

	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and root.Parent then
		root.CanCollide = record.PrevRootCanCollide
	end

	for _, motor in record.DisabledMotors do
		if motor and motor.Parent then
			motor.Transform = CFrame.identity
			motor.Enabled = true
		end
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Parent and humanoid.Health > 0 then
		if root and root.Parent then
			local look = root.CFrame.LookVector
			local flatLook = Vector3.new(look.X, 0, look.Z)
			local dir = if flatLook.Magnitude > 0.05 then flatLook.Unit else Vector3.new(0, 0, -1)

			local targetPos = root.Position + Vector3.new(0, 1.2, 0)
			local floorRay = Workspace:Raycast(root.Position + Vector3.new(0, 3.5, 0), Vector3.new(0, -10, 0), buildRecoveryRayParams(character))
			if floorRay then
				local minStandY = floorRay.Position.Y + root.Size.Y * 0.5 + humanoid.HipHeight + 0.15
				targetPos = Vector3.new(root.Position.X, math.max(root.Position.Y, minStandY), root.Position.Z)
			end

			root.AssemblyAngularVelocity = Vector3.zero
			local curVel = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(curVel.X * 0.25, math.max(0, curVel.Y * 0.25), curVel.Z * 0.25)
			root.CFrame = CFrame.lookAt(targetPos, targetPos + dir)
		end

		humanoid.AutoRotate = true
		humanoid.PlatformStand = false
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, true)
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

return RagdollService
