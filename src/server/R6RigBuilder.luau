--!strict

local R6RigBuilder = {}

local function splitArm(character: Model, torso: BasePart, armName: string, forearmName: string, shoulderName: string, elbowName: string, sideSign: number)
	local arm = character:FindFirstChild(armName) :: BasePart?
	local shoulder = torso:FindFirstChild(shoulderName) :: Motor6D?
	if not arm or not shoulder then
		return
	end

	-- Remove meshes de pacote R6 nos braços para a articulação do cotovelo dobrar limpo
	for _, child in character:GetChildren() do
		if child:IsA("CharacterMesh") then
			if (sideSign > 0 and child.BodyPart == Enum.BodyPart.RightArm)
				or (sideSign < 0 and child.BodyPart == Enum.BodyPart.LeftArm)
			then
				child:Destroy()
			end
		end
	end

	-- Mantém os mesmos 2 studs totais de altura divididos em bíceps (1) + antebraço (1)
	arm.Size = Vector3.new(1, 1.04, 1)
	shoulder.C1 = CFrame.new(-0.5 * sideSign, 0, 0) * CFrame.Angles(0, math.rad(90 * sideSign), 0)

	local forearm = Instance.new("Part")
	forearm.Name = forearmName
	forearm.Size = Vector3.new(0.96, 1.02, 0.96)
	forearm.Color = arm.Color
	forearm.Material = arm.Material
	forearm.TopSurface = Enum.SurfaceType.Smooth
	forearm.BottomSurface = Enum.SurfaceType.Smooth
	forearm.CanCollide = false
	forearm.Massless = true
	forearm.CFrame = arm.CFrame * CFrame.new(0, -1, 0)
	forearm.Parent = character

	local elbow = Instance.new("Motor6D")
	elbow.Name = elbowName
	elbow.Part0 = arm
	elbow.Part1 = forearm
	elbow.C0 = CFrame.new(0, -0.5, 0)
	elbow.C1 = CFrame.new(0, 0.5, 0)
	elbow.Parent = arm
end

function R6RigBuilder.AddElbows(character: Model)
	if character:GetAttribute("HasElbows") then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local torso = character:FindFirstChild("Torso") :: BasePart?
	if not humanoid or not torso or humanoid.RigType ~= Enum.HumanoidRigType.R6 then
		return
	end

	character:SetAttribute("HasElbows", true)
	splitArm(character, torso, "Right Arm", "Right Forearm", "Right Shoulder", "Right Elbow", 1)
	splitArm(character, torso, "Left Arm", "Left Forearm", "Left Shoulder", "Left Elbow", -1)
end

return R6RigBuilder
