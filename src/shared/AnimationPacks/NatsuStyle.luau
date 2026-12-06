--!strict

-- Pacote de animações R15 do Natsu Dragneel (Fairy Tail - Fire Dragon Slayer):
-- Herda a base feroz do BrawlerBase (locomoção e skills do Dragão de Fogo) e define postura e M1 1–5 exclusivos.

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))

export type PoseMap = BrawlerBase.PoseMap

local NatsuStyle = {}

NatsuStyle.AnglesDeg = BrawlerBase.AnglesDeg
NatsuStyle.ElbowBend = BrawlerBase.ElbowBend
NatsuStyle.KneeBend = BrawlerBase.KneeBend
NatsuStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
NatsuStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
NatsuStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
NatsuStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
NatsuStyle.SmoothStep = BrawlerBase.SmoothStep
NatsuStyle.Walk = BrawlerBase.Walk
NatsuStyle.Run = BrawlerBase.Run
NatsuStyle.WalkBackward = BrawlerBase.WalkBackward
NatsuStyle.StrafeRight = BrawlerBase.StrafeRight
NatsuStyle.StrafeLeft = BrawlerBase.StrafeLeft
NatsuStyle.Jump = BrawlerBase.Jump
NatsuStyle.GetJumpPose = BrawlerBase.GetJumpPose
NatsuStyle.GetFallPose = BrawlerBase.GetFallPose
NatsuStyle.GetLandingPose = BrawlerBase.GetLandingPose
NatsuStyle.GetDynamicAirPose = BrawlerBase.GetDynamicAirPose
NatsuStyle.GetWallHopPose = BrawlerBase.GetWallHopPose
NatsuStyle.GetParryKeyframes = BrawlerBase.GetParryKeyframes
NatsuStyle.DoubleJump = BrawlerBase.DoubleJump
NatsuStyle.Block = BrawlerBase.Block
NatsuStyle.Dash = BrawlerBase.Dash
NatsuStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
NatsuStyle.Stunned = BrawlerBase.Stunned
NatsuStyle.GuardBroken = BrawlerBase.GuardBroken
NatsuStyle.SurfacePinned = BrawlerBase.SurfacePinned
NatsuStyle.GetHitReactionPose = BrawlerBase.GetHitReactionPose
NatsuStyle.GetAerialVariantKeyframes = BrawlerBase.GetAerialVariantKeyframes
NatsuStyle.GetSkillKeyframes = BrawlerBase.GetSkillKeyframes
NatsuStyle.GetExplodingFlameBladeAttackerPose = BrawlerBase.GetExplodingFlameBladeAttackerPose
NatsuStyle.GetExplodingFlameBladeVictimPose = BrawlerBase.GetExplodingFlameBladeVictimPose
NatsuStyle.GetWingAttackPose = BrawlerBase.GetWingAttackPose
NatsuStyle.GetSkillImpactPose = BrawlerBase.GetSkillImpactPose

function NatsuStyle.Idle(_j: any, now: number): PoseMap
	local breath = math.sin(now * 2.9)
	local bob = breath * 0.025
	-- Postura agressiva e solta do Dragon Slayer: ombros baixos prontos pra avançar e punhos acesos
	return {
		Root = CFrame.new(0, -0.14 + bob, 0) * NatsuStyle.AnglesDeg(-8, 18, 0),
		Waist = NatsuStyle.AnglesDeg(-8 + breath * 1.2, -16, 0),
		Neck = NatsuStyle.AnglesDeg(12, -4, 0),
		RightShoulder = NatsuStyle.AnglesDeg(34 + breath * 1.6, -16, 22),
		RightElbow = NatsuStyle.ElbowBend(78),
		LeftShoulder = NatsuStyle.AnglesDeg(42 - breath * 1.4, 20, -20),
		LeftElbow = NatsuStyle.ElbowBend(82),
		RightHip = NatsuStyle.AnglesDeg(-18, 0, 8),
		RightKnee = NatsuStyle.KneeBend(28),
		LeftHip = NatsuStyle.AnglesDeg(22, 0, -8),
		LeftKnee = NatsuStyle.KneeBend(24),
	}
end

function NatsuStyle.GetM1Keyframes(_j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local guard: PoseMap = NatsuStyle.Idle(_j, 0)

	if step == 1 then
		-- M1-1: Gancho/soco feroz e amplo de direita abrindo pelo lado de fora
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.20, 0.08) * NatsuStyle.AnglesDeg(-4, -36, -6),
			Waist = NatsuStyle.AnglesDeg(-8, -32, 0),
			Neck = NatsuStyle.AnglesDeg(10, 46, 0),
			RightShoulder = NatsuStyle.AnglesDeg(36, -62, 54),
			RightElbow = NatsuStyle.ElbowBend(64),
			LeftShoulder = NatsuStyle.AnglesDeg(46, 18, -16),
			LeftElbow = NatsuStyle.ElbowBend(84),
			RightHip = NatsuStyle.AnglesDeg(-20, 0, 8),
			RightKnee = NatsuStyle.KneeBend(30),
			LeftHip = NatsuStyle.AnglesDeg(22, 0, -8),
			LeftKnee = NatsuStyle.KneeBend(26),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.32) * NatsuStyle.AnglesDeg(-14, 34, 8),
			Waist = NatsuStyle.AnglesDeg(-14, 34, 0),
			Neck = NatsuStyle.AnglesDeg(20, -48, 0),
			RightShoulder = NatsuStyle.AnglesDeg(88, 22, 10),
			RightElbow = NatsuStyle.ElbowBend(14),
			LeftShoulder = NatsuStyle.AnglesDeg(-22, 8, -24),
			LeftElbow = NatsuStyle.ElbowBend(78),
			RightHip = NatsuStyle.AnglesDeg(30, 0, 8),
			RightKnee = NatsuStyle.KneeBend(32),
			LeftHip = NatsuStyle.AnglesDeg(-26, 0, -8),
			LeftKnee = NatsuStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.22) * NatsuStyle.AnglesDeg(-10, 42, 4),
			Waist = NatsuStyle.AnglesDeg(-10, 40, 0),
			Neck = NatsuStyle.AnglesDeg(14, -52, 0),
			RightShoulder = NatsuStyle.AnglesDeg(78, 40, -10),
			RightElbow = NatsuStyle.ElbowBend(28),
			LeftShoulder = NatsuStyle.AnglesDeg(-16, 12, -20),
			LeftElbow = NatsuStyle.ElbowBend(76),
			RightHip = NatsuStyle.AnglesDeg(24, 0, 8),
			RightKnee = NatsuStyle.KneeBend(26),
			LeftHip = NatsuStyle.AnglesDeg(-20, 0, -8),
			LeftKnee = NatsuStyle.KneeBend(18),
		}
		return guard, windup, peak, follow
	elseif step == 2 then
		-- M1-2: Cruzado feroz ascendente de esquerda rasgando a guarda
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.22, 0.08) * NatsuStyle.AnglesDeg(-6, 38, 6),
			Waist = NatsuStyle.AnglesDeg(-8, 34, 0),
			Neck = NatsuStyle.AnglesDeg(12, -48, 0),
			RightShoulder = NatsuStyle.AnglesDeg(38, -22, 18),
			RightElbow = NatsuStyle.ElbowBend(82),
			LeftShoulder = NatsuStyle.AnglesDeg(28, 64, -56),
			LeftElbow = NatsuStyle.ElbowBend(70),
			RightHip = NatsuStyle.AnglesDeg(22, 0, 8),
			RightKnee = NatsuStyle.KneeBend(28),
			LeftHip = NatsuStyle.AnglesDeg(-22, 0, -8),
			LeftKnee = NatsuStyle.KneeBend(28),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.34) * NatsuStyle.AnglesDeg(-14, -36, -8),
			Waist = NatsuStyle.AnglesDeg(-14, -34, 0),
			Neck = NatsuStyle.AnglesDeg(18, 48, 0),
			RightShoulder = NatsuStyle.AnglesDeg(-24, -10, 24),
			RightElbow = NatsuStyle.ElbowBend(72),
			LeftShoulder = NatsuStyle.AnglesDeg(96, -24, -8),
			LeftElbow = NatsuStyle.ElbowBend(16),
			RightHip = NatsuStyle.AnglesDeg(-24, 0, 8),
			RightKnee = NatsuStyle.KneeBend(18),
			LeftHip = NatsuStyle.AnglesDeg(32, 0, -8),
			LeftKnee = NatsuStyle.KneeBend(32),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.24) * NatsuStyle.AnglesDeg(-10, -44, -4),
			Waist = NatsuStyle.AnglesDeg(-10, -40, 0),
			Neck = NatsuStyle.AnglesDeg(14, 52, 0),
			RightShoulder = NatsuStyle.AnglesDeg(-16, -8, 20),
			RightElbow = NatsuStyle.ElbowBend(74),
			LeftShoulder = NatsuStyle.AnglesDeg(108, -34, 6),
			LeftElbow = NatsuStyle.ElbowBend(30),
			RightHip = NatsuStyle.AnglesDeg(-20, 0, 8),
			RightKnee = NatsuStyle.KneeBend(20),
			LeftHip = NatsuStyle.AnglesDeg(24, 0, -8),
			LeftKnee = NatsuStyle.KneeBend(26),
		}
		return guard, windup, peak, follow
	elseif step == 3 then
		-- M1-3: Cotovelada explosiva com avanço curto de ombro direito
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.22, 0.06) * NatsuStyle.AnglesDeg(-6, -30, 0),
			Waist = NatsuStyle.AnglesDeg(-8, -28, 0),
			Neck = NatsuStyle.AnglesDeg(10, 42, 0),
			RightShoulder = NatsuStyle.AnglesDeg(52, -48, 42),
			RightElbow = NatsuStyle.ElbowBend(124),
			LeftShoulder = NatsuStyle.AnglesDeg(54, 14, -12),
			LeftElbow = NatsuStyle.ElbowBend(68),
			RightHip = NatsuStyle.AnglesDeg(-22, 0, 8),
			RightKnee = NatsuStyle.KneeBend(30),
			LeftHip = NatsuStyle.AnglesDeg(24, 0, -8),
			LeftKnee = NatsuStyle.KneeBend(26),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.34) * NatsuStyle.AnglesDeg(-14, 34, 6),
			Waist = NatsuStyle.AnglesDeg(-14, 36, 0),
			Neck = NatsuStyle.AnglesDeg(20, -48, 0),
			RightShoulder = NatsuStyle.AnglesDeg(86, 44, -18),
			RightElbow = NatsuStyle.ElbowBend(122),
			LeftShoulder = NatsuStyle.AnglesDeg(-26, 6, -24),
			LeftElbow = NatsuStyle.ElbowBend(78),
			RightHip = NatsuStyle.AnglesDeg(34, 0, 8),
			RightKnee = NatsuStyle.KneeBend(34),
			LeftHip = NatsuStyle.AnglesDeg(-28, 0, -8),
			LeftKnee = NatsuStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.22) * NatsuStyle.AnglesDeg(-10, 42, 4),
			Waist = NatsuStyle.AnglesDeg(-10, 40, 0),
			Neck = NatsuStyle.AnglesDeg(14, -52, 0),
			RightShoulder = NatsuStyle.AnglesDeg(78, 56, -24),
			RightElbow = NatsuStyle.ElbowBend(112),
			LeftShoulder = NatsuStyle.AnglesDeg(-18, 12, -20),
			LeftElbow = NatsuStyle.ElbowBend(74),
			RightHip = NatsuStyle.AnglesDeg(26, 0, 8),
			RightKnee = NatsuStyle.KneeBend(26),
			LeftHip = NatsuStyle.AnglesDeg(-22, 0, -8),
			LeftKnee = NatsuStyle.KneeBend(18),
		}
		return guard, windup, peak, follow
	elseif step == 4 then
		-- M1-4: Chute baixo-alto girando o tronco pela esquerda
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.20, 0.04) * NatsuStyle.AnglesDeg(4, -26, -8),
			Waist = NatsuStyle.AnglesDeg(6, -18, 0),
			Neck = NatsuStyle.AnglesDeg(6, 30, 0),
			RightShoulder = NatsuStyle.AnglesDeg(42, -16, 20),
			RightElbow = NatsuStyle.ElbowBend(78),
			LeftShoulder = NatsuStyle.AnglesDeg(32, 22, -26),
			LeftElbow = NatsuStyle.ElbowBend(76),
			RightHip = NatsuStyle.AnglesDeg(-8, 0, 6),
			RightKnee = NatsuStyle.KneeBend(22),
			LeftHip = NatsuStyle.AnglesDeg(44, -14, -18),
			LeftKnee = NatsuStyle.KneeBend(84),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.06, -0.16) * NatsuStyle.AnglesDeg(12, -56, -24),
			Waist = NatsuStyle.AnglesDeg(10, -20, -10),
			Neck = NatsuStyle.AnglesDeg(-6, 48, 0),
			RightShoulder = NatsuStyle.AnglesDeg(24, -28, 34),
			RightElbow = NatsuStyle.ElbowBend(64),
			LeftShoulder = NatsuStyle.AnglesDeg(-28, 18, -32),
			LeftElbow = NatsuStyle.ElbowBend(56),
			RightHip = NatsuStyle.AnglesDeg(-16, 0, 8),
			RightKnee = NatsuStyle.KneeBend(16),
			LeftHip = NatsuStyle.AnglesDeg(96, -16, -24),
			LeftKnee = NatsuStyle.KneeBend(10),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.04, -0.10) * NatsuStyle.AnglesDeg(6, -42, -14),
			Waist = NatsuStyle.AnglesDeg(4, -14, -6),
			Neck = NatsuStyle.AnglesDeg(2, 36, 0),
			RightShoulder = NatsuStyle.AnglesDeg(32, -18, 24),
			RightElbow = NatsuStyle.ElbowBend(72),
			LeftShoulder = NatsuStyle.AnglesDeg(-14, 16, -24),
			LeftElbow = NatsuStyle.ElbowBend(66),
			RightHip = NatsuStyle.AnglesDeg(-12, 0, 8),
			RightKnee = NatsuStyle.KneeBend(20),
			LeftHip = NatsuStyle.AnglesDeg(56, -8, -14),
			LeftKnee = NatsuStyle.KneeBend(58),
		}
		return guard, windup, peak, follow
	else
		-- M1-5 (Finalizador): Punho de Ferro do Dragão de Fogo curto quebrando a guarda
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.28, 0.16) * NatsuStyle.AnglesDeg(0, -34, -6),
			Waist = NatsuStyle.AnglesDeg(-8, -36, 0),
			Neck = NatsuStyle.AnglesDeg(10, 56, 0),
			RightShoulder = NatsuStyle.AnglesDeg(-54, -16, 22),
			RightElbow = NatsuStyle.ElbowBend(96),
			LeftShoulder = NatsuStyle.AnglesDeg(76, -8, -10),
			LeftElbow = NatsuStyle.ElbowBend(34),
			RightHip = NatsuStyle.AnglesDeg(-28, 0, 10),
			RightKnee = NatsuStyle.KneeBend(36),
			LeftHip = NatsuStyle.AnglesDeg(28, 0, -10),
			LeftKnee = NatsuStyle.KneeBend(34),
		}
		local peakRootRot = NatsuStyle.AnglesDeg(-14, 18, 0)
		local peakWaistRot = NatsuStyle.AnglesDeg(-18, 28, 0)
		local peakShoulder = (peakRootRot * peakWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.44) * peakRootRot,
			Waist = peakWaistRot,
			Neck = NatsuStyle.AnglesDeg(24, -42, 0),
			RightShoulder = peakShoulder,
			RightElbow = NatsuStyle.ElbowBend(0),
			RightWrist = CFrame.identity,
			LeftShoulder = NatsuStyle.AnglesDeg(-36, 4, -26),
			LeftElbow = NatsuStyle.ElbowBend(56),
			RightHip = NatsuStyle.AnglesDeg(42, 0, 10),
			RightKnee = NatsuStyle.KneeBend(38),
			LeftHip = NatsuStyle.AnglesDeg(-38, 0, -10),
			LeftKnee = NatsuStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.34) * NatsuStyle.AnglesDeg(-10, 26, 0),
			Waist = NatsuStyle.AnglesDeg(-12, 32, 0),
			Neck = NatsuStyle.AnglesDeg(18, -46, 0),
			RightShoulder = NatsuStyle.AnglesDeg(86, 12, 6),
			RightElbow = NatsuStyle.ElbowBend(12),
			RightWrist = CFrame.identity,
			LeftShoulder = NatsuStyle.AnglesDeg(-26, 8, -22),
			LeftElbow = NatsuStyle.ElbowBend(64),
			RightHip = NatsuStyle.AnglesDeg(32, 0, 10),
			RightKnee = NatsuStyle.KneeBend(30),
			LeftHip = NatsuStyle.AnglesDeg(-28, 0, -10),
			LeftKnee = NatsuStyle.KneeBend(22),
		}
		return guard, windup, peak, follow
	end
end

return NatsuStyle
