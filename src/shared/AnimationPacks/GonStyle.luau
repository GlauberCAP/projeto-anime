--!strict

-- Pacote de animações R15 do Gon Freecss (Hunter x Hunter):
-- Postura marcial ágil e poses fiéis de Jajanken (Pedra/Papel/Tesoura) e Erguer o Piso.

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))

export type PoseMap = BrawlerBase.PoseMap

local GonStyle = {}

GonStyle.AnglesDeg = BrawlerBase.AnglesDeg
GonStyle.ElbowBend = BrawlerBase.ElbowBend
GonStyle.KneeBend = BrawlerBase.KneeBend
GonStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
GonStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
GonStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
GonStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
GonStyle.Walk = BrawlerBase.Walk
GonStyle.Run = BrawlerBase.Run
GonStyle.Jump = BrawlerBase.Jump
GonStyle.DoubleJump = BrawlerBase.DoubleJump
GonStyle.Block = BrawlerBase.Block
GonStyle.Dash = BrawlerBase.Dash
GonStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
GonStyle.Stunned = BrawlerBase.Stunned
GonStyle.GuardBroken = BrawlerBase.GuardBroken

function GonStyle.Idle(_j: any, now: number): PoseMap
	local breath = math.sin(now * 2.7)
	return {
		Root = CFrame.new(0, -0.10 + breath * 0.02, 0) * GonStyle.AnglesDeg(-4, 22, 0),
		Waist = GonStyle.AnglesDeg(-6 + breath * 1.1, -18, 0),
		Neck = GonStyle.AnglesDeg(8, -4, 0),
		RightShoulder = GonStyle.AnglesDeg(46 + breath * 1.4, -14, 14),
		RightElbow = GonStyle.ElbowBend(82),
		LeftShoulder = GonStyle.AnglesDeg(42 - breath * 1.2, 18, -14),
		LeftElbow = GonStyle.ElbowBend(86),
		RightHip = GonStyle.AnglesDeg(-14, 0, 6),
		RightKnee = GonStyle.KneeBend(22),
		LeftHip = GonStyle.AnglesDeg(18, 0, -6),
		LeftKnee = GonStyle.KneeBend(20),
	}
end

function GonStyle.GetM1Keyframes(j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	return BrawlerBase.GetM1Keyframes(j, step)
end

local function makeJajankenPrep(): PoseMap
	-- Pose clássica de Jajanken: punho direito recuado no quadril enquanto a mão esquerda segura o pulso direito
	return {
		Root = CFrame.new(0, -0.26, 0.10) * GonStyle.AnglesDeg(-12, -32, 0),
		Waist = GonStyle.AnglesDeg(-12, -24, 0),
		Neck = GonStyle.AnglesDeg(20, 48, 0),
		RightShoulder = GonStyle.AnglesDeg(-32, -16, 20),
		RightElbow = GonStyle.ElbowBend(98),
		LeftShoulder = GonStyle.AnglesDeg(54, 44, -28),
		LeftElbow = GonStyle.ElbowBend(74),
		RightHip = GonStyle.AnglesDeg(-20, 0, 10),
		RightKnee = GonStyle.KneeBend(38),
		LeftHip = GonStyle.AnglesDeg(26, 0, -10),
		LeftKnee = GonStyle.KneeBend(34),
	}
end

function GonStyle.GetSkillKeyframes(_j: any, skillId: string, now: number): (PoseMap, PoseMap, PoseMap)
	local idle = GonStyle.Idle(_j, now)
	if skillId == "JajankenRock" then
		local prep = makeJajankenPrep()
		local punch: PoseMap = {
			Root = CFrame.new(0, -0.22, -0.24) * GonStyle.AnglesDeg(-16, 28, 0),
			Waist = GonStyle.AnglesDeg(-20, 28, 0),
			Neck = GonStyle.AnglesDeg(28, -48, 0),
			RightShoulder = GonStyle.AnglesDeg(90, 0, 0),
			RightElbow = GonStyle.ElbowBend(0),
			LeftShoulder = GonStyle.AnglesDeg(-42, 0, -24),
			LeftElbow = GonStyle.ElbowBend(46),
			RightHip = GonStyle.AnglesDeg(36, 0, 8),
			RightKnee = GonStyle.KneeBend(42),
			LeftHip = GonStyle.AnglesDeg(-36, 0, -8),
			LeftKnee = GonStyle.KneeBend(18),
		}
		return prep, punch, idle
	elseif skillId == "JajankenPaper" then
		local prep = makeJajankenPrep()
		local palm: PoseMap = {
			Root = CFrame.new(0, -0.18, -0.18) * GonStyle.AnglesDeg(-12, 22, 0),
			Waist = GonStyle.AnglesDeg(-14, 24, 0),
			Neck = GonStyle.AnglesDeg(20, -40, 0),
			RightShoulder = GonStyle.AnglesDeg(90, 0, 0),
			RightElbow = GonStyle.ElbowBend(0),
			RightWrist = GonStyle.AnglesDeg(-54, 0, 0),
			LeftShoulder = GonStyle.AnglesDeg(-30, 12, -22),
			LeftElbow = GonStyle.ElbowBend(52),
		}
		return prep, palm, idle
	elseif skillId == "JajankenScissors" then
		local prep = makeJajankenPrep()
		local slash: PoseMap = {
			Root = CFrame.new(0, -0.18, -0.18) * GonStyle.AnglesDeg(-12, 34, 0),
			Waist = GonStyle.AnglesDeg(-14, 34, 0),
			Neck = GonStyle.AnglesDeg(20, -52, 0),
			RightShoulder = GonStyle.AnglesDeg(86, 38, -28),
			RightElbow = GonStyle.ElbowBend(8),
			LeftShoulder = GonStyle.AnglesDeg(-32, 16, -24),
			LeftElbow = GonStyle.ElbowBend(44),
		}
		return prep, slash, idle
	elseif skillId == "FloorFlip" then
		-- Afunda os dedos sob o piso e depois ergue violentamente para cima lançando a placa de pedra
		local dig: PoseMap = {
			Root = CFrame.new(0, -0.46, -0.08) * GonStyle.AnglesDeg(-26, 0, 0),
			Waist = GonStyle.AnglesDeg(-26, 0, 0),
			Neck = GonStyle.AnglesDeg(34, 0, 0),
			RightShoulder = GonStyle.AnglesDeg(64, 8, -8),
			RightElbow = GonStyle.ElbowBend(14),
			LeftShoulder = GonStyle.AnglesDeg(64, -8, 8),
			LeftElbow = GonStyle.ElbowBend(14),
			RightHip = GonStyle.AnglesDeg(46, 0, 10),
			RightKnee = GonStyle.KneeBend(64),
			LeftHip = GonStyle.AnglesDeg(-34, 0, -10),
			LeftKnee = GonStyle.KneeBend(58),
		}
		local heave: PoseMap = {
			Root = CFrame.new(0, 0.12, -0.16) * GonStyle.AnglesDeg(16, 0, 0),
			Waist = GonStyle.AnglesDeg(14, 0, 0),
			Neck = GonStyle.AnglesDeg(6, 0, 0),
			RightShoulder = GonStyle.AnglesDeg(146, 0, 14),
			RightElbow = GonStyle.ElbowBend(12),
			LeftShoulder = GonStyle.AnglesDeg(146, 0, -14),
			LeftElbow = GonStyle.ElbowBend(12),
			RightHip = GonStyle.AnglesDeg(16, 0, 8),
			RightKnee = GonStyle.KneeBend(20),
			LeftHip = GonStyle.AnglesDeg(-18, 0, -8),
			LeftKnee = GonStyle.KneeBend(20),
		}
		return dig, heave, idle
	end
	return idle, idle, idle
end

function GonStyle.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	local _, hitPose = GonStyle.GetSkillKeyframes(nil, skillId, os.clock())
	return hitPose
end

return GonStyle
