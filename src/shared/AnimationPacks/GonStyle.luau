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

function GonStyle.GetM1Keyframes(_j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local guard: PoseMap = GonStyle.Idle(_j, 0)

	if step == 1 then
		-- M1-1: Soco direto enérgico com a direita avançando o peso
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.06) * GonStyle.AnglesDeg(-4, -26, 0),
			Waist = GonStyle.AnglesDeg(-6, -22, 0),
			Neck = GonStyle.AnglesDeg(10, 36, 0),
			RightShoulder = GonStyle.AnglesDeg(-36, -12, 14),
			RightElbow = GonStyle.ElbowBend(104),
			LeftShoulder = GonStyle.AnglesDeg(54, 10, -14),
			LeftElbow = GonStyle.ElbowBend(56),
			RightHip = GonStyle.AnglesDeg(-18, 0, 6),
			RightKnee = GonStyle.KneeBend(28),
			LeftHip = GonStyle.AnglesDeg(22, 0, -6),
			LeftKnee = GonStyle.KneeBend(26),
		}
		local pRootRot = GonStyle.AnglesDeg(-12, 22, 0)
		local pWaistRot = GonStyle.AnglesDeg(-12, 20, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.30) * pRootRot,
			Waist = pWaistRot,
			Neck = GonStyle.AnglesDeg(18, -34, 0),
			RightShoulder = (pRootRot * pWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0),
			RightElbow = GonStyle.ElbowBend(2),
			RightWrist = CFrame.identity,
			LeftShoulder = GonStyle.AnglesDeg(-26, 8, -22),
			LeftElbow = GonStyle.ElbowBend(74),
			RightHip = GonStyle.AnglesDeg(30, 0, 6),
			RightKnee = GonStyle.KneeBend(28),
			LeftHip = GonStyle.AnglesDeg(-26, 0, -6),
			LeftKnee = GonStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.20) * GonStyle.AnglesDeg(-8, 16, 0),
			Waist = GonStyle.AnglesDeg(-8, 14, 0),
			Neck = GonStyle.AnglesDeg(12, -22, 0),
			RightShoulder = GonStyle.AnglesDeg(82, 8, 6),
			RightElbow = GonStyle.ElbowBend(18),
			LeftShoulder = GonStyle.AnglesDeg(-16, 10, -18),
			LeftElbow = GonStyle.ElbowBend(70),
			RightHip = GonStyle.AnglesDeg(22, 0, 6),
			RightKnee = GonStyle.KneeBend(22),
			LeftHip = GonStyle.AnglesDeg(-18, 0, -6),
			LeftKnee = GonStyle.KneeBend(18),
		}
		return guard, windup, peak, follow
	elseif step == 2 then
		-- M1-2: Chute frontal ágil com a esquerda
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.20, 0.04) * GonStyle.AnglesDeg(2, -16, -4),
			Waist = GonStyle.AnglesDeg(2, -10, -2),
			Neck = GonStyle.AnglesDeg(6, 20, 0),
			RightShoulder = GonStyle.AnglesDeg(42, -14, 18),
			RightElbow = GonStyle.ElbowBend(76),
			LeftShoulder = GonStyle.AnglesDeg(34, 14, -18),
			LeftElbow = GonStyle.ElbowBend(80),
			RightHip = GonStyle.AnglesDeg(-10, 0, 6),
			RightKnee = GonStyle.KneeBend(22),
			LeftHip = GonStyle.AnglesDeg(62, 0, -8),
			LeftKnee = GonStyle.KneeBend(98),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.04, -0.16) * GonStyle.AnglesDeg(10, -14, -8),
			Waist = GonStyle.AnglesDeg(8, -10, -4),
			Neck = GonStyle.AnglesDeg(-4, 18, 0),
			RightShoulder = GonStyle.AnglesDeg(34, -14, 22),
			RightElbow = GonStyle.ElbowBend(72),
			LeftShoulder = GonStyle.AnglesDeg(-24, 10, -24),
			LeftElbow = GonStyle.ElbowBend(64),
			RightHip = GonStyle.AnglesDeg(-16, 0, 6),
			RightKnee = GonStyle.KneeBend(16),
			LeftHip = GonStyle.AnglesDeg(92, 0, -8),
			LeftKnee = GonStyle.KneeBend(8),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.06, -0.10) * GonStyle.AnglesDeg(4, -12, -4),
			Waist = GonStyle.AnglesDeg(2, -8, -2),
			Neck = GonStyle.AnglesDeg(2, 16, 0),
			RightShoulder = GonStyle.AnglesDeg(36, -12, 18),
			RightElbow = GonStyle.ElbowBend(74),
			LeftShoulder = GonStyle.AnglesDeg(-12, 10, -18),
			LeftElbow = GonStyle.ElbowBend(72),
			RightHip = GonStyle.AnglesDeg(-12, 0, 6),
			RightKnee = GonStyle.KneeBend(20),
			LeftHip = GonStyle.AnglesDeg(56, 0, -8),
			LeftKnee = GonStyle.KneeBend(58),
		}
		return guard, windup, peak, follow
	elseif step == 3 then
		-- M1-3: Soco direto firme com a esquerda girando o tronco
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.06) * GonStyle.AnglesDeg(-4, 28, 0),
			Waist = GonStyle.AnglesDeg(-6, 22, 0),
			Neck = GonStyle.AnglesDeg(10, -38, 0),
			RightShoulder = GonStyle.AnglesDeg(52, -12, 14),
			RightElbow = GonStyle.ElbowBend(58),
			LeftShoulder = GonStyle.AnglesDeg(-36, 12, -14),
			LeftElbow = GonStyle.ElbowBend(104),
			RightHip = GonStyle.AnglesDeg(22, 0, 6),
			RightKnee = GonStyle.KneeBend(26),
			LeftHip = GonStyle.AnglesDeg(-18, 0, -6),
			LeftKnee = GonStyle.KneeBend(28),
		}
		local pRootRot = GonStyle.AnglesDeg(-12, -24, 0)
		local pWaistRot = GonStyle.AnglesDeg(-12, -20, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.30) * pRootRot,
			Waist = pWaistRot,
			Neck = GonStyle.AnglesDeg(18, 36, 0),
			RightShoulder = GonStyle.AnglesDeg(-26, -8, 22),
			RightElbow = GonStyle.ElbowBend(74),
			LeftShoulder = (pRootRot * pWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0),
			LeftElbow = GonStyle.ElbowBend(2),
			LeftWrist = CFrame.identity,
			RightHip = GonStyle.AnglesDeg(-26, 0, 6),
			RightKnee = GonStyle.KneeBend(18),
			LeftHip = GonStyle.AnglesDeg(30, 0, -6),
			LeftKnee = GonStyle.KneeBend(28),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.20) * GonStyle.AnglesDeg(-8, -16, 0),
			Waist = GonStyle.AnglesDeg(-8, -14, 0),
			Neck = GonStyle.AnglesDeg(12, 24, 0),
			RightShoulder = GonStyle.AnglesDeg(-16, -10, 18),
			RightElbow = GonStyle.ElbowBend(70),
			LeftShoulder = GonStyle.AnglesDeg(82, -8, -6),
			LeftElbow = GonStyle.ElbowBend(18),
			RightHip = GonStyle.AnglesDeg(-18, 0, 6),
			RightKnee = GonStyle.KneeBend(18),
			LeftHip = GonStyle.AnglesDeg(22, 0, -6),
			LeftKnee = GonStyle.KneeBend(22),
		}
		return guard, windup, peak, follow
	elseif step == 4 then
		-- M1-4: Chute frontal alto com impulso energético pela direita
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.22, 0.04) * GonStyle.AnglesDeg(4, 18, 6),
			Waist = GonStyle.AnglesDeg(4, 12, 4),
			Neck = GonStyle.AnglesDeg(6, -24, 0),
			RightShoulder = GonStyle.AnglesDeg(34, -14, 18),
			RightElbow = GonStyle.ElbowBend(78),
			LeftShoulder = GonStyle.AnglesDeg(44, 14, -18),
			LeftElbow = GonStyle.ElbowBend(76),
			RightHip = GonStyle.AnglesDeg(66, 0, 8),
			RightKnee = GonStyle.KneeBend(98),
			LeftHip = GonStyle.AnglesDeg(-12, 0, -6),
			LeftKnee = GonStyle.KneeBend(22),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.08, -0.16) * GonStyle.AnglesDeg(12, 16, 10),
			Waist = GonStyle.AnglesDeg(10, 10, 6),
			Neck = GonStyle.AnglesDeg(-6, -20, 0),
			RightShoulder = GonStyle.AnglesDeg(-26, 10, 24),
			RightElbow = GonStyle.ElbowBend(64),
			LeftShoulder = GonStyle.AnglesDeg(34, 14, -22),
			LeftElbow = GonStyle.ElbowBend(72),
			RightHip = GonStyle.AnglesDeg(98, 0, 10),
			RightKnee = GonStyle.KneeBend(6),
			LeftHip = GonStyle.AnglesDeg(-18, 0, -6),
			LeftKnee = GonStyle.KneeBend(16),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.04, -0.10) * GonStyle.AnglesDeg(4, 12, 6),
			Waist = GonStyle.AnglesDeg(4, 8, 4),
			Neck = GonStyle.AnglesDeg(0, -16, 0),
			RightShoulder = GonStyle.AnglesDeg(-12, 10, 18),
			RightElbow = GonStyle.ElbowBend(72),
			LeftShoulder = GonStyle.AnglesDeg(36, 12, -18),
			LeftElbow = GonStyle.ElbowBend(72),
			RightHip = GonStyle.AnglesDeg(58, 0, 8),
			RightKnee = GonStyle.KneeBend(60),
			LeftHip = GonStyle.AnglesDeg(-12, 0, -6),
			LeftKnee = GonStyle.KneeBend(20),
		}
		return guard, windup, peak, follow
	else
		-- M1-5 (Finalizador): Soco direto concentrado em pose de Jajanken com onda de vento e knockback
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.26, 0.14) * GonStyle.AnglesDeg(-10, -34, 0),
			Waist = GonStyle.AnglesDeg(-12, -26, 0),
			Neck = GonStyle.AnglesDeg(18, 50, 0),
			RightShoulder = GonStyle.AnglesDeg(-54, -12, 16),
			RightElbow = GonStyle.ElbowBend(116),
			LeftShoulder = GonStyle.AnglesDeg(48, -26, 24),
			LeftElbow = GonStyle.ElbowBend(86),
			RightHip = GonStyle.AnglesDeg(-26, 0, 10),
			RightKnee = GonStyle.KneeBend(36),
			LeftHip = GonStyle.AnglesDeg(30, 0, -10),
			LeftKnee = GonStyle.KneeBend(36),
		}
		local pRootRot = GonStyle.AnglesDeg(-16, 22, 0)
		local pWaistRot = GonStyle.AnglesDeg(-16, 28, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.44) * pRootRot,
			Waist = pWaistRot,
			Neck = GonStyle.AnglesDeg(24, -44, 0),
			RightShoulder = (pRootRot * pWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0),
			RightElbow = GonStyle.ElbowBend(0),
			RightWrist = CFrame.identity,
			LeftShoulder = GonStyle.AnglesDeg(-36, 8, -24),
			LeftElbow = GonStyle.ElbowBend(58),
			RightHip = GonStyle.AnglesDeg(42, 0, 10),
			RightKnee = GonStyle.KneeBend(38),
			LeftHip = GonStyle.AnglesDeg(-38, 0, -10),
			LeftKnee = GonStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.32) * GonStyle.AnglesDeg(-10, 26, 0),
			Waist = GonStyle.AnglesDeg(-10, 28, 0),
			Neck = GonStyle.AnglesDeg(16, -44, 0),
			RightShoulder = GonStyle.AnglesDeg(86, 10, 6),
			RightElbow = GonStyle.ElbowBend(12),
			RightWrist = CFrame.identity,
			LeftShoulder = GonStyle.AnglesDeg(-24, 8, -20),
			LeftElbow = GonStyle.ElbowBend(64),
			RightHip = GonStyle.AnglesDeg(32, 0, 8),
			RightKnee = GonStyle.KneeBend(28),
			LeftHip = GonStyle.AnglesDeg(-26, 0, -8),
			LeftKnee = GonStyle.KneeBend(20),
		}
		return guard, windup, peak, follow
	end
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
