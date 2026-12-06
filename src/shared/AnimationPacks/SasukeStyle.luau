--!strict

-- Pacote de animações R15 próprio do Sasuke Uchiha (Naruto Clássico):
-- Postura ninja Uchiha, corrida inclinada ágil, selos manuais do Katon, Chidori na palma esquerda (braço apoiado),
-- puxada de fio ninja e coreografia completa de Shishi Rendan (Rajada de Leões).

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))
local GrabPaths = require(script.Parent.Parent:WaitForChild("GrabPaths"))

export type PoseMap = BrawlerBase.PoseMap

local SasukeStyle = {}

SasukeStyle.AnglesDeg = BrawlerBase.AnglesDeg
SasukeStyle.ElbowBend = BrawlerBase.ElbowBend
SasukeStyle.KneeBend = BrawlerBase.KneeBend
SasukeStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
SasukeStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
SasukeStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
SasukeStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
SasukeStyle.Walk = BrawlerBase.Walk
SasukeStyle.Jump = BrawlerBase.Jump
SasukeStyle.DoubleJump = BrawlerBase.DoubleJump
SasukeStyle.Block = BrawlerBase.Block
SasukeStyle.Dash = BrawlerBase.Dash
SasukeStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
SasukeStyle.Stunned = BrawlerBase.Stunned
SasukeStyle.GuardBroken = BrawlerBase.GuardBroken

local function lerpPose(a: PoseMap, b: PoseMap, t: number): PoseMap
	local out: PoseMap = {}
	for k, v in a do
		out[k] = v:Lerp(b[k] or CFrame.identity, t)
	end
	for k, v in b do
		if not out[k] then
			out[k] = CFrame.identity:Lerp(v, t)
		end
	end
	return out
end

function SasukeStyle.Idle(_j: any, now: number): PoseMap
	local breath = math.sin(now * 2.3)
	return {
		Root = CFrame.new(0, -0.09 + breath * 0.018, 0) * SasukeStyle.AnglesDeg(-3, -24, 0),
		Waist = SasukeStyle.AnglesDeg(-5 + breath * 0.8, 16, 0),
		Neck = SasukeStyle.AnglesDeg(7, 8, 0),
		RightShoulder = SasukeStyle.AnglesDeg(-14 + breath * 1.1, -18, 14),
		RightElbow = SasukeStyle.ElbowBend(46),
		LeftShoulder = SasukeStyle.AnglesDeg(28 - breath * 1.1, 14, -14),
		LeftElbow = SasukeStyle.ElbowBend(68),
		RightHip = SasukeStyle.AnglesDeg(16, 0, 5),
		RightKnee = SasukeStyle.KneeBend(18),
		LeftHip = SasukeStyle.AnglesDeg(-12, 0, -5),
		LeftKnee = SasukeStyle.KneeBend(16),
	}
end

function SasukeStyle.Run(_j: any, now: number, speed: number, overridePhase: number?): PoseMap
	local cadence = 15.2 * math.clamp(speed / 24, 0.8, 1.35)
	local phase = if overridePhase ~= nil then overridePhase else (now * cadence)
	local legSin = math.sin(phase)
	local legCos = math.cos(phase)
	local bounce = -math.cos(phase * 2) * 0.11 - 0.18

	return {
		Root = CFrame.new(legCos * 0.03, bounce, 0) * SasukeStyle.AnglesDeg(-28, legSin * 6, legCos * 2.0),
		Waist = SasukeStyle.AnglesDeg(-30, -legSin * 4, -legCos * 2.0),
		Neck = SasukeStyle.AnglesDeg(48, legSin * 2, 0),
		RightShoulder = SasukeStyle.AnglesDeg(-64 - legCos * 3, -18, 20),
		RightElbow = SasukeStyle.ElbowBend(12),
		LeftShoulder = SasukeStyle.AnglesDeg(-60 + legCos * 3, 18, -20),
		LeftElbow = SasukeStyle.ElbowBend(14),
		RightHip = SasukeStyle.AnglesDeg(legSin * 54 + 14, 0, 4),
		RightKnee = SasukeStyle.KneeBend(22 + math.max(0, legCos) * 58 + math.max(0, -legSin) * 34),
		RightAnkle = SasukeStyle.AnglesDeg(-legSin * 18 + math.max(0, legCos) * 14, 0, 0),
		LeftHip = SasukeStyle.AnglesDeg(-legSin * 54 + 14, 0, -4),
		LeftKnee = SasukeStyle.KneeBend(22 + math.max(0, -legCos) * 58 + math.max(0, legSin) * 34),
		LeftAnkle = SasukeStyle.AnglesDeg(legSin * 18 + math.max(0, -legCos) * 14, 0, 0),
	}
end

function SasukeStyle.GetM1Keyframes(_j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local guard: PoseMap = SasukeStyle.Idle(_j, 0)

	if step == 1 then
		-- M1-1: Chute baixo rápido de precisão (Guarda Uchiha mantida)
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.14, 0.04) * SasukeStyle.AnglesDeg(2, -22, 4),
			Waist = SasukeStyle.AnglesDeg(-2, -12, 0),
			Neck = SasukeStyle.AnglesDeg(6, 26, 0),
			RightShoulder = SasukeStyle.AnglesDeg(28, -14, 14),
			RightElbow = SasukeStyle.ElbowBend(78),
			LeftShoulder = SasukeStyle.AnglesDeg(36, 18, -16),
			LeftElbow = SasukeStyle.ElbowBend(82),
			RightHip = SasukeStyle.AnglesDeg(38, -8, 12),
			RightKnee = SasukeStyle.KneeBend(82),
			LeftHip = SasukeStyle.AnglesDeg(-10, 0, -6),
			LeftKnee = SasukeStyle.KneeBend(18),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.06, -0.18) * SasukeStyle.AnglesDeg(6, -12, 10),
			Waist = SasukeStyle.AnglesDeg(2, -10, 4),
			Neck = SasukeStyle.AnglesDeg(0, 16, 0),
			RightShoulder = SasukeStyle.AnglesDeg(-12, 8, 18),
			RightElbow = SasukeStyle.ElbowBend(68),
			LeftShoulder = SasukeStyle.AnglesDeg(42, 16, -18),
			LeftElbow = SasukeStyle.ElbowBend(78),
			RightHip = SasukeStyle.AnglesDeg(62, 12, 22),
			RightKnee = SasukeStyle.KneeBend(8),
			LeftHip = SasukeStyle.AnglesDeg(-14, 0, -6),
			LeftKnee = SasukeStyle.KneeBend(16),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.10) * SasukeStyle.AnglesDeg(2, -16, 4),
			Waist = SasukeStyle.AnglesDeg(0, -12, 2),
			Neck = SasukeStyle.AnglesDeg(4, 20, 0),
			RightShoulder = SasukeStyle.AnglesDeg(12, -8, 14),
			RightElbow = SasukeStyle.ElbowBend(72),
			LeftShoulder = SasukeStyle.AnglesDeg(38, 16, -16),
			LeftElbow = SasukeStyle.ElbowBend(80),
			RightHip = SasukeStyle.AnglesDeg(36, 6, 12),
			RightKnee = SasukeStyle.KneeBend(48),
			LeftHip = SasukeStyle.AnglesDeg(-12, 0, -6),
			LeftKnee = SasukeStyle.KneeBend(18),
		}
		return guard, windup, peak, follow
	elseif step == 2 then
		-- M1-2: Golpe de palma rápido e seco com a mão esquerda
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.16, 0.04) * SasukeStyle.AnglesDeg(-4, 24, 0),
			Waist = SasukeStyle.AnglesDeg(-6, 18, 0),
			Neck = SasukeStyle.AnglesDeg(10, -30, 0),
			RightShoulder = SasukeStyle.AnglesDeg(32, -14, 14),
			RightElbow = SasukeStyle.ElbowBend(76),
			LeftShoulder = SasukeStyle.AnglesDeg(-30, 12, -16),
			LeftElbow = SasukeStyle.ElbowBend(104),
			RightHip = SasukeStyle.AnglesDeg(18, 0, 6),
			RightKnee = SasukeStyle.KneeBend(24),
			LeftHip = SasukeStyle.AnglesDeg(-16, 0, -6),
			LeftKnee = SasukeStyle.KneeBend(24),
		}
		local pRootRot = SasukeStyle.AnglesDeg(-10, -24, 0)
		local pWaistRot = SasukeStyle.AnglesDeg(-10, -20, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.28) * pRootRot,
			Waist = pWaistRot,
			Neck = SasukeStyle.AnglesDeg(16, 36, 0),
			RightShoulder = SasukeStyle.AnglesDeg(-20, -10, 18),
			RightElbow = SasukeStyle.ElbowBend(78),
			LeftShoulder = (pRootRot * pWaistRot):Inverse() * CFrame.Angles(math.rad(92), 0, 0),
			LeftElbow = SasukeStyle.ElbowBend(4),
			LeftWrist = SasukeStyle.AnglesDeg(-66, 0, 0),
			RightHip = SasukeStyle.AnglesDeg(-24, 0, 6),
			RightKnee = SasukeStyle.KneeBend(18),
			LeftHip = SasukeStyle.AnglesDeg(28, 0, -6),
			LeftKnee = SasukeStyle.KneeBend(26),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.18) * SasukeStyle.AnglesDeg(-6, -18, 0),
			Waist = SasukeStyle.AnglesDeg(-6, -14, 0),
			Neck = SasukeStyle.AnglesDeg(10, 26, 0),
			RightShoulder = SasukeStyle.AnglesDeg(18, -12, 14),
			RightElbow = SasukeStyle.ElbowBend(76),
			LeftShoulder = SasukeStyle.AnglesDeg(82, -10, -6),
			LeftElbow = SasukeStyle.ElbowBend(18),
			LeftWrist = SasukeStyle.AnglesDeg(-48, 0, 0),
			RightHip = SasukeStyle.AnglesDeg(-16, 0, 6),
			RightKnee = SasukeStyle.KneeBend(18),
			LeftHip = SasukeStyle.AnglesDeg(20, 0, -6),
			LeftKnee = SasukeStyle.KneeBend(20),
		}
		return guard, windup, peak, follow
	elseif step == 3 then
		-- M1-3: Chute giratório acrobático Uchiha em arco diagonal alto
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.16, 0.04) * SasukeStyle.AnglesDeg(4, 34, 10),
			Waist = SasukeStyle.AnglesDeg(4, 18, 6),
			Neck = SasukeStyle.AnglesDeg(6, -42, 0),
			RightShoulder = SasukeStyle.AnglesDeg(36, -16, 20),
			RightElbow = SasukeStyle.ElbowBend(72),
			LeftShoulder = SasukeStyle.AnglesDeg(42, 18, -22),
			LeftElbow = SasukeStyle.ElbowBend(70),
			RightHip = SasukeStyle.AnglesDeg(64, -12, 26),
			RightKnee = SasukeStyle.KneeBend(96),
			LeftHip = SasukeStyle.AnglesDeg(-12, 0, -6),
			LeftKnee = SasukeStyle.KneeBend(20),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.14, -0.16) * SasukeStyle.AnglesDeg(14, 60, 28),
			Waist = SasukeStyle.AnglesDeg(12, 22, 12),
			Neck = SasukeStyle.AnglesDeg(-8, -64, 0),
			RightShoulder = SasukeStyle.AnglesDeg(-28, 16, 32),
			RightElbow = SasukeStyle.ElbowBend(52),
			LeftShoulder = SasukeStyle.AnglesDeg(26, -24, -32),
			LeftElbow = SasukeStyle.ElbowBend(54),
			RightHip = SasukeStyle.AnglesDeg(104, -14, 30),
			RightKnee = SasukeStyle.KneeBend(8),
			LeftHip = SasukeStyle.AnglesDeg(-18, 0, -6),
			LeftKnee = SasukeStyle.KneeBend(16),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, 0.02, -0.10) * SasukeStyle.AnglesDeg(6, 44, 16),
			Waist = SasukeStyle.AnglesDeg(6, 16, 8),
			Neck = SasukeStyle.AnglesDeg(0, -46, 0),
			RightShoulder = SasukeStyle.AnglesDeg(-14, 12, 22),
			RightElbow = SasukeStyle.ElbowBend(64),
			LeftShoulder = SasukeStyle.AnglesDeg(34, 12, -22),
			LeftElbow = SasukeStyle.ElbowBend(68),
			RightHip = SasukeStyle.AnglesDeg(62, -6, 16),
			RightKnee = SasukeStyle.KneeBend(58),
			LeftHip = SasukeStyle.AnglesDeg(-12, 0, -6),
			LeftKnee = SasukeStyle.KneeBend(18),
		}
		return guard, windup, peak, follow
	elseif step == 4 then
		-- M1-4: Golpe reverso ágil com o dorso da mão / cutelo pelo flanco
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.16, 0.06) * SasukeStyle.AnglesDeg(-4, 42, 0),
			Waist = SasukeStyle.AnglesDeg(-6, 32, 0),
			Neck = SasukeStyle.AnglesDeg(10, -52, 0),
			RightShoulder = SasukeStyle.AnglesDeg(68, 48, -32),
			RightElbow = SasukeStyle.ElbowBend(84),
			LeftShoulder = SasukeStyle.AnglesDeg(-22, 12, -20),
			LeftElbow = SasukeStyle.ElbowBend(74),
			RightHip = SasukeStyle.AnglesDeg(20, 0, 6),
			RightKnee = SasukeStyle.KneeBend(24),
			LeftHip = SasukeStyle.AnglesDeg(-18, 0, -6),
			LeftKnee = SasukeStyle.KneeBend(22),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.28) * SasukeStyle.AnglesDeg(-10, -36, 0),
			Waist = SasukeStyle.AnglesDeg(-10, -30, 0),
			Neck = SasukeStyle.AnglesDeg(16, 48, 0),
			RightShoulder = SasukeStyle.AnglesDeg(86, -46, 36),
			RightElbow = SasukeStyle.ElbowBend(8),
			RightWrist = SasukeStyle.AnglesDeg(-24, 24, 12),
			LeftShoulder = SasukeStyle.AnglesDeg(34, 18, -22),
			LeftElbow = SasukeStyle.ElbowBend(78),
			RightHip = SasukeStyle.AnglesDeg(-24, 0, 6),
			RightKnee = SasukeStyle.KneeBend(18),
			LeftHip = SasukeStyle.AnglesDeg(28, 0, -6),
			LeftKnee = SasukeStyle.KneeBend(26),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.18) * SasukeStyle.AnglesDeg(-6, -26, 0),
			Waist = SasukeStyle.AnglesDeg(-6, -22, 0),
			Neck = SasukeStyle.AnglesDeg(10, 36, 0),
			RightShoulder = SasukeStyle.AnglesDeg(78, -58, 28),
			RightElbow = SasukeStyle.ElbowBend(18),
			LeftShoulder = SasukeStyle.AnglesDeg(28, 16, -18),
			LeftElbow = SasukeStyle.ElbowBend(74),
			RightHip = SasukeStyle.AnglesDeg(-16, 0, 6),
			RightKnee = SasukeStyle.KneeBend(18),
			LeftHip = SasukeStyle.AnglesDeg(20, 0, -6),
			LeftKnee = SasukeStyle.KneeBend(22),
		}
		return guard, windup, peak, follow
	else
		-- M1-5 (Finalizador): Chute giratório cortante descendente/frontal de alta precisão
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.10) * SasukeStyle.AnglesDeg(6, -34, -12),
			Waist = SasukeStyle.AnglesDeg(4, -22, -6),
			Neck = SasukeStyle.AnglesDeg(4, 48, 0),
			RightShoulder = SasukeStyle.AnglesDeg(32, -18, 24),
			RightElbow = SasukeStyle.ElbowBend(68),
			LeftShoulder = SasukeStyle.AnglesDeg(48, 16, -22),
			LeftElbow = SasukeStyle.ElbowBend(70),
			RightHip = SasukeStyle.AnglesDeg(78, -14, 24),
			RightKnee = SasukeStyle.KneeBend(92),
			LeftHip = SasukeStyle.AnglesDeg(-14, 0, -8),
			LeftKnee = SasukeStyle.KneeBend(24),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.14, -0.32) * SasukeStyle.AnglesDeg(18, 56, 26),
			Waist = SasukeStyle.AnglesDeg(14, 24, 10),
			Neck = SasukeStyle.AnglesDeg(-12, -62, 0),
			RightShoulder = SasukeStyle.AnglesDeg(-34, 20, 34),
			RightElbow = SasukeStyle.ElbowBend(48),
			LeftShoulder = SasukeStyle.AnglesDeg(32, -26, -34),
			LeftElbow = SasukeStyle.ElbowBend(52),
			RightHip = SasukeStyle.AnglesDeg(108, 14, 24),
			RightKnee = SasukeStyle.KneeBend(4),
			LeftHip = SasukeStyle.AnglesDeg(-20, 0, -8),
			LeftKnee = SasukeStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.04, -0.20) * SasukeStyle.AnglesDeg(6, 68, 12),
			Waist = SasukeStyle.AnglesDeg(4, 22, 6),
			Neck = SasukeStyle.AnglesDeg(0, -64, 0),
			RightShoulder = SasukeStyle.AnglesDeg(-18, 14, 24),
			RightElbow = SasukeStyle.ElbowBend(62),
			LeftShoulder = SasukeStyle.AnglesDeg(36, 14, -22),
			LeftElbow = SasukeStyle.ElbowBend(66),
			RightHip = SasukeStyle.AnglesDeg(64, 8, 14),
			RightKnee = SasukeStyle.KneeBend(58),
			LeftHip = SasukeStyle.AnglesDeg(-14, 0, -8),
			LeftKnee = SasukeStyle.KneeBend(22),
		}
		return guard, windup, peak, follow
	end
end

function SasukeStyle.GetSkillKeyframes(j: any, skillId: string, now: number): (PoseMap, PoseMap, PoseMap)
	local idle = SasukeStyle.Idle(j, now)

	if skillId == "SasukeShuriken" then
		local crouchReach: PoseMap = {
			Root = CFrame.new(0, -0.22, 0.08) * SasukeStyle.AnglesDeg(-12, -32, 0),
			Waist = SasukeStyle.AnglesDeg(-12, -26, 0),
			Neck = SasukeStyle.AnglesDeg(16, 48, 0),
			RightShoulder = SasukeStyle.AnglesDeg(-28, -28, 34),
			RightElbow = SasukeStyle.ElbowBend(86),
			LeftShoulder = SasukeStyle.AnglesDeg(56, 18, -18),
			LeftElbow = SasukeStyle.ElbowBend(52),
			RightHip = SasukeStyle.AnglesDeg(22, 0, 8),
			RightKnee = SasukeStyle.KneeBend(42),
			LeftHip = SasukeStyle.AnglesDeg(-16, 0, -8),
			LeftKnee = SasukeStyle.KneeBend(34),
		}
		return crouchReach, crouchReach, idle
	elseif skillId == "SasukeShotgunThrow" then
		local crossCock: PoseMap = {
			Root = CFrame.new(0, -0.14, 0) * SasukeStyle.AnglesDeg(-8, -26, 0),
			Waist = SasukeStyle.AnglesDeg(-8, -18, 0),
			Neck = SasukeStyle.AnglesDeg(12, 34, 0),
			RightShoulder = SasukeStyle.AnglesDeg(78, 34, -22),
			RightElbow = SasukeStyle.ElbowBend(92),
			LeftShoulder = SasukeStyle.AnglesDeg(78, -34, 22),
			LeftElbow = SasukeStyle.ElbowBend(92),
		}
		local fanRelease: PoseMap = {
			Root = CFrame.new(0, -0.16, -0.18) * SasukeStyle.AnglesDeg(-14, 16, 0),
			Waist = SasukeStyle.AnglesDeg(-12, 12, 0),
			Neck = SasukeStyle.AnglesDeg(16, -24, 0),
			RightShoulder = SasukeStyle.AnglesDeg(86, -42, 42),
			RightElbow = SasukeStyle.ElbowBend(12),
			LeftShoulder = SasukeStyle.AnglesDeg(86, 42, -42),
			LeftElbow = SasukeStyle.ElbowBend(12),
		}
		return crossCock, fanRelease, idle
	elseif skillId == "SasukeFuumaThrow" then
		local drawBack: PoseMap = {
			Root = CFrame.new(0, -0.16, 0.06) * SasukeStyle.AnglesDeg(-8, -42, 0),
			Waist = SasukeStyle.AnglesDeg(-10, -34, 0),
			Neck = SasukeStyle.AnglesDeg(12, 56, 0),
			RightShoulder = SasukeStyle.AnglesDeg(124, -22, 48),
			RightElbow = SasukeStyle.ElbowBend(18),
			LeftShoulder = SasukeStyle.AnglesDeg(62, 16, -24),
			LeftElbow = SasukeStyle.ElbowBend(54),
		}
		local snapThrow: PoseMap = {
			Root = CFrame.new(0, -0.18, -0.22) * SasukeStyle.AnglesDeg(-14, 38, 0),
			Waist = SasukeStyle.AnglesDeg(-14, 34, 0),
			Neck = SasukeStyle.AnglesDeg(16, -56, 0),
			RightShoulder = SasukeStyle.AnglesDeg(88, 38, -24),
			RightElbow = SasukeStyle.ElbowBend(8),
			LeftShoulder = SasukeStyle.AnglesDeg(-34, 14, -22),
			LeftElbow = SasukeStyle.ElbowBend(32),
		}
		return drawBack, snapThrow, idle
	elseif skillId == "SasukeWirePull" then
		local reachOut: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.14) * SasukeStyle.AnglesDeg(-10, 14, 0),
			Waist = SasukeStyle.AnglesDeg(-8, 12, 0),
			Neck = SasukeStyle.AnglesDeg(10, -18, 0),
			RightShoulder = SasukeStyle.AnglesDeg(92, -12, 14),
			RightElbow = SasukeStyle.ElbowBend(16),
			LeftShoulder = SasukeStyle.AnglesDeg(28, 16, -22),
			LeftElbow = SasukeStyle.ElbowBend(64),
		}
		local yankBack: PoseMap = {
			Root = CFrame.new(0, -0.22, 0.24) * SasukeStyle.AnglesDeg(12, -46, 0),
			Waist = SasukeStyle.AnglesDeg(10, -36, 0),
			Neck = SasukeStyle.AnglesDeg(-6, 56, 0),
			RightShoulder = SasukeStyle.AnglesDeg(-36, -34, 52),
			RightElbow = SasukeStyle.ElbowBend(88),
			LeftShoulder = SasukeStyle.AnglesDeg(44, 18, -28),
			LeftElbow = SasukeStyle.ElbowBend(68),
		}
		return reachOut, yankBack, idle
	elseif skillId == "Chidori" then
		local wind: PoseMap = {
			Root = CFrame.new(0, -0.28, 0.08) * SasukeStyle.AnglesDeg(-16, 24, 0),
			Waist = SasukeStyle.AnglesDeg(-14, 22, 0),
			Neck = SasukeStyle.AnglesDeg(20, -28, 0),
			LeftShoulder = SasukeStyle.AnglesDeg(-28, 16, -24),
			LeftElbow = SasukeStyle.ElbowBend(34),
			RightShoulder = SasukeStyle.AnglesDeg(46, 22, 14),
			RightElbow = SasukeStyle.ElbowBend(74),
		}
		local thrust = SasukeStyle.GetSkillImpactPose(j, "Chidori")
		return wind, thrust, idle
	end

	return idle, idle, idle
end

-- Bola de Fogo (Katon): selos manuais rápidos -> dedos perto da boca soprando esfera gigante
function SasukeStyle.GetFireballPose(_j: any, elapsed: number, windup: number?, totalDur: number?): PoseMap
	local w = math.max(0.18, windup or 0.42)
	local dur = math.max(w + 0.16, totalDur or 0.66)
	local idle = SasukeStyle.Idle(nil, elapsed)

	local tigerSeal: PoseMap = {
		Root = CFrame.new(0, -0.14, 0) * SasukeStyle.AnglesDeg(-6, 0, 0),
		Waist = SasukeStyle.AnglesDeg(-4, 0, 0),
		Neck = SasukeStyle.AnglesDeg(8, 0, 0),
		RightShoulder = SasukeStyle.AnglesDeg(76, 36, -24),
		RightElbow = SasukeStyle.ElbowBend(96),
		LeftShoulder = SasukeStyle.AnglesDeg(76, -36, 24),
		LeftElbow = SasukeStyle.ElbowBend(96),
		RightHip = SasukeStyle.AnglesDeg(-10, 0, 6),
		RightKnee = SasukeStyle.KneeBend(22),
		LeftHip = SasukeStyle.AnglesDeg(14, 0, -6),
		LeftKnee = SasukeStyle.KneeBend(22),
	}

	local inhaleBlowPrep: PoseMap = {
		Root = CFrame.new(0, -0.18, 0.08) * SasukeStyle.AnglesDeg(10, 0, 0),
		Waist = SasukeStyle.AnglesDeg(12, 0, 0),
		Neck = SasukeStyle.AnglesDeg(14, 0, 0),
		RightShoulder = SasukeStyle.AnglesDeg(102, 44, -18),
		RightElbow = SasukeStyle.ElbowBend(112),
		LeftShoulder = SasukeStyle.AnglesDeg(44, -12, -26),
		LeftElbow = SasukeStyle.ElbowBend(78),
		RightHip = SasukeStyle.AnglesDeg(16, 0, 8),
		RightKnee = SasukeStyle.KneeBend(28),
		LeftHip = SasukeStyle.AnglesDeg(-14, 0, -8),
		LeftKnee = SasukeStyle.KneeBend(24),
	}

	local fireBlastPose: PoseMap = {
		Root = CFrame.new(0, -0.18, -0.18) * SasukeStyle.AnglesDeg(-14, -8, 0),
		Waist = SasukeStyle.AnglesDeg(-12, 8, 0),
		Neck = SasukeStyle.AnglesDeg(22, 0, 0),
		RightShoulder = SasukeStyle.AnglesDeg(98, 42, -16),
		RightElbow = SasukeStyle.ElbowBend(104),
		LeftShoulder = SasukeStyle.AnglesDeg(-28, 12, -24),
		LeftElbow = SasukeStyle.ElbowBend(42),
		RightHip = SasukeStyle.AnglesDeg(28, 0, 8),
		RightKnee = SasukeStyle.KneeBend(34),
		LeftHip = SasukeStyle.AnglesDeg(-24, 0, -8),
		LeftKnee = SasukeStyle.KneeBend(22),
	}

	local sealEnd = w * 0.62
	local blowStart = w * 0.96
	local recStart = math.max(w + 0.12, dur - 0.14)

	if elapsed < sealEnd then
		return lerpPose(idle, tigerSeal, SasukeStyle.EaseOutCubic(math.clamp(elapsed / math.max(0.06, sealEnd * 0.65), 0, 1)))
	elseif elapsed < blowStart then
		local t = math.clamp((elapsed - sealEnd) / math.max(0.05, blowStart - sealEnd), 0, 1)
		return lerpPose(tigerSeal, inhaleBlowPrep, SasukeStyle.EaseInOutCubic(t))
	elseif elapsed < recStart then
		local snapU = math.clamp((elapsed - blowStart) / 0.045, 0, 1)
		return lerpPose(inhaleBlowPrep, fireBlastPose, SasukeStyle.EaseOutQuint(snapU))
	else
		local recU = math.clamp((elapsed - recStart) / math.max(0.05, dur - recStart), 0, 1)
		return lerpPose(fireBlastPose, idle, SasukeStyle.EaseInOutSine(recU))
	end
end

-- Preparação icônica do Chidori: Sasuke ajoelha no chão, estica o braço esquerdo apontando para baixo e segura o punho/antebraço com a mão direita
function SasukeStyle.GetChidoriFormPose(_j: any, elapsed: number, windup: number): PoseMap
	local dur = math.max(windup, 0.05)
	local alpha = math.clamp(elapsed / dur, 0, 1)
	local enter = SasukeStyle.EaseOutCubic(math.clamp(elapsed / 0.34, 0, 1))
	local chargeSurge = math.clamp((alpha - 0.35) / 0.65, 0, 1)
	local flashKick = if alpha >= 0.75 then math.sin(math.clamp((alpha - 0.75) / 0.14, 0, 1) * math.pi) else 0
	local vib = math.sin(elapsed * 48) * (0.8 + 2.2 * chargeSurge) * enter

	local rootRot = SasukeStyle.AnglesDeg((-10 - flashKick * 4) * enter, 24 * enter, 0)
	local waistRot = SasukeStyle.AnglesDeg((-22 - flashKick * 5) * enter, 18 * enter, 0)
	local armPointDown = CFrame.Angles(math.rad((14 + vib * 0.45) * enter), math.rad(10 * enter), math.rad(-14 * enter))
	local leftShoulder = (rootRot * waistRot):Inverse() * armPointDown

	return {
		Root = CFrame.new(0, -1.02 * enter, 0.12 * enter) * rootRot,
		Waist = waistRot,
		Neck = SasukeStyle.AnglesDeg(28 * enter, -36 * enter, 0),
		-- Braço esquerdo esticado apontando para o chão enquanto acumula faíscas -> clarão
		LeftShoulder = leftShoulder,
		LeftElbow = SasukeStyle.ElbowBend(4),
		LeftWrist = SasukeStyle.AnglesDeg(-12 * enter, 0, 8 * enter),
		-- Braço direito cruza por cima para segurar firmemente o antebraço/punho esquerdo
		RightShoulder = SasukeStyle.AnglesDeg((44 + vib * 0.25) * enter, 54 * enter, -30 * enter),
		RightElbow = SasukeStyle.ElbowBend(58 * enter),
		RightWrist = SasukeStyle.AnglesDeg(0, -18 * enter, -14 * enter),
		-- Joelho direito erguido à frente e joelho esquerdo dobrado no chão
		RightHip = SasukeStyle.AnglesDeg(86 * enter, -6 * enter, 14 * enter),
		RightKnee = SasukeStyle.KneeBend(98 * enter),
		RightAnkle = SasukeStyle.AnglesDeg(-12 * enter, 0, 0),
		LeftHip = SasukeStyle.AnglesDeg(-34 * enter, 0, -10 * enter),
		LeftKnee = SasukeStyle.KneeBend(92 * enter),
		LeftAnkle = SasukeStyle.AnglesDeg(-28 * enter, 0, 0),
	}
end

-- Braço esquerdo estendido segurando o Chidori igual ao Naruto segurando o Rasengan
function SasukeStyle.GetChidoriIdlePose(j: any, now: number): PoseMap
	local pose = SasukeStyle.Idle(j, now)
	local tremor = math.sin(now * 34) * 1.1
	pose.Waist = SasukeStyle.AnglesDeg(-8, 12, 0)
	pose.Neck = SasukeStyle.AnglesDeg(8, -12, 0)
	pose.LeftShoulder = SasukeStyle.AnglesDeg(78 + tremor, 6, -6)
	pose.LeftElbow = SasukeStyle.ElbowBend(4)
	pose.LeftWrist = SasukeStyle.AnglesDeg(-10, 0, 0)
	return pose
end

function SasukeStyle.GetChidoriRunPose(j: any, now: number, speed: number): PoseMap
	local pose = SasukeStyle.Run(j, now, speed)
	local rootRot = (pose.Root or CFrame.identity).Rotation
	local waistRot = (pose.Waist or CFrame.identity).Rotation
	pose.LeftShoulder = (rootRot * waistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0)
	pose.LeftElbow = SasukeStyle.ElbowBend(0)
	pose.LeftWrist = CFrame.identity
	return pose
end

function SasukeStyle.GetSkillImpactPose(j: any, skillId: string): PoseMap
	if skillId == "Chidori" then
		return {
			Root = CFrame.new(0, -0.22, -0.36) * SasukeStyle.AnglesDeg(-18, -26, 0),
			Waist = SasukeStyle.AnglesDeg(-18, -28, 0),
			Neck = SasukeStyle.AnglesDeg(28, 34, 0),
			LeftShoulder = SasukeStyle.AnglesDeg(96, -12, -8),
			LeftElbow = SasukeStyle.ElbowBend(8),
			RightShoulder = SasukeStyle.AnglesDeg(-38, 0, 26),
			RightElbow = SasukeStyle.ElbowBend(46),
			RightHip = SasukeStyle.AnglesDeg(-32, 0, 8),
			RightKnee = SasukeStyle.KneeBend(20),
			LeftHip = SasukeStyle.AnglesDeg(38, 0, -8),
			LeftKnee = SasukeStyle.KneeBend(40),
		}
	elseif skillId == "SasukeShuriken" or skillId == "SasukeShotgunThrow" or skillId == "SasukeFuumaThrow" or skillId == "SasukeWirePull" then
		local _, hitPose = SasukeStyle.GetSkillKeyframes(j, skillId, os.clock())
		return hitPose
	end
	return SasukeStyle.Idle(j, os.clock())
end

function SasukeStyle.GetShishiRendanApproachPose(
	_j: any,
	elapsed: number,
	windup: number,
	totalDuration: number,
	animClock: number
): PoseMap
	local idle = SasukeStyle.Idle(_j, animClock)
	local takeoffDash, midDash = SasukeStyle.GetDashKeyframes(_j, "Forward")
	local runPose = SasukeStyle.Run(_j, animClock, 28)

	local w = math.max(0.04, windup)
	local burstT = 0.14
	local dashT = 0.44
	local blendToRun = 0.10

	if elapsed < w then
		return lerpPose(idle, takeoffDash, SasukeStyle.EaseOutCubic(math.clamp(elapsed / w, 0, 1)))
	elseif elapsed < w + burstT then
		return lerpPose(takeoffDash, midDash, SasukeStyle.EaseOutCubic(math.clamp((elapsed - w) / burstT, 0, 1)))
	elseif elapsed < w + dashT then
		local runElapsed = elapsed - (w + burstT)
		if runElapsed < blendToRun then
			return lerpPose(midDash, runPose, SasukeStyle.EaseOutCubic(runElapsed / blendToRun))
		end
		return runPose
	else
		local rem = math.max(0.05, totalDuration - (w + dashT))
		return lerpPose(runPose, idle, SasukeStyle.EaseInOutSine(math.clamp((elapsed - (w + dashT)) / rem, 0, 1)))
	end
end

-- Coreografia fiel ao Shishi Rendan (Dc2HrGjWwos): chute ascendente -> Kage Buyō atrás no ar -> rajada aérea -> chute de calcanhar até o chão
function SasukeStyle.GetShishiRendanAttackerPose(_j: any, elapsed: number, totalDuration: number?): PoseMap
	local total = totalDuration or GrabPaths.ShishiRendanTotalDuration
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local F = GrabPaths.ShishiRendanFractions
	local idle = SasukeStyle.Idle(_j, elapsed)

	local crouchEntry: PoseMap = {
		Root = CFrame.new(0, -0.34, -0.06) * SasukeStyle.AnglesDeg(-18, -22, 0),
		Waist = SasukeStyle.AnglesDeg(-14, -18, 0),
		Neck = SasukeStyle.AnglesDeg(22, 22, 0),
		RightShoulder = SasukeStyle.AnglesDeg(-28, 0, 26),
		RightElbow = SasukeStyle.ElbowBend(42),
		LeftShoulder = SasukeStyle.AnglesDeg(42, 0, -24),
		LeftElbow = SasukeStyle.ElbowBend(64),
		RightHip = SasukeStyle.AnglesDeg(56, 0, 8),
		RightKnee = SasukeStyle.KneeBend(78),
		LeftHip = SasukeStyle.AnglesDeg(-22, 0, -8),
		LeftKnee = SasukeStyle.KneeBend(56),
	}

	-- Golpe 1: Chute ascendente vertical no tronco lançando o alvo ao alto
	local upkickPeak: PoseMap = {
		Root = CFrame.new(0, 0.22, -0.20) * SasukeStyle.AnglesDeg(40, 14, -10),
		Waist = SasukeStyle.AnglesDeg(22, 10, -6),
		Neck = SasukeStyle.AnglesDeg(-24, -12, 0),
		RightShoulder = SasukeStyle.AnglesDeg(-44, 0, 42),
		RightElbow = SasukeStyle.ElbowBend(28),
		LeftShoulder = SasukeStyle.AnglesDeg(-32, 0, -42),
		LeftElbow = SasukeStyle.ElbowBend(34),
		RightHip = SasukeStyle.AnglesDeg(122, 0, 4),
		RightKnee = SasukeStyle.KneeBend(4),
		RightAnkle = SasukeStyle.AnglesDeg(-24, 0, 0),
		LeftHip = SasukeStyle.AnglesDeg(-32, 0, -8),
		LeftKnee = SasukeStyle.KneeBend(42),
	}

	-- Apoio rápido de uma mão no chão em postura agachada para pegar impulso
	local handPlantPush: PoseMap = {
		Root = CFrame.new(0, -1.06, -0.08) * SasukeStyle.AnglesDeg(-36, -24, 10),
		Waist = SasukeStyle.AnglesDeg(-22, -16, -6),
		Neck = SasukeStyle.AnglesDeg(48, 28, -4),
		RightShoulder = SasukeStyle.AnglesDeg(-36, 0, 32),
		RightElbow = SasukeStyle.ElbowBend(56),
		LeftShoulder = SasukeStyle.AnglesDeg(74, 10, -16),
		LeftElbow = SasukeStyle.ElbowBend(4),
		LeftWrist = SasukeStyle.AnglesDeg(-74, 0, 0),
		RightHip = SasukeStyle.AnglesDeg(64, 0, 10),
		RightKnee = SasukeStyle.KneeBend(96),
		LeftHip = SasukeStyle.AnglesDeg(46, 0, -12),
		LeftKnee = SasukeStyle.KneeBend(88),
	}

	-- Salto em altíssima velocidade colando atrás/abaixo do inimigo no ar
	local kageBuyoTuck: PoseMap = {
		Root = CFrame.new(0, -0.10, 0) * SasukeStyle.AnglesDeg(-22, 0, 0),
		Waist = SasukeStyle.AnglesDeg(-20, 0, 0),
		Neck = SasukeStyle.AnglesDeg(28, 0, 0),
		RightShoulder = SasukeStyle.AnglesDeg(36, 12, 32),
		RightElbow = SasukeStyle.ElbowBend(76),
		LeftShoulder = SasukeStyle.AnglesDeg(36, -12, -32),
		LeftElbow = SasukeStyle.ElbowBend(76),
		RightHip = SasukeStyle.AnglesDeg(56, 0, 8),
		RightKnee = SasukeStyle.KneeBend(78),
		LeftHip = SasukeStyle.AnglesDeg(34, 0, -8),
		LeftKnee = SasukeStyle.KneeBend(72),
	}

	-- Acima do oponente no ar armando o giro de tronco para o soco descendente
	local overheadWindup: PoseMap = {
		Root = CFrame.new(0, 0, -0.12) * SasukeStyle.AnglesDeg(-24, 28, 0),
		Waist = SasukeStyle.AnglesDeg(-18, 32, 0),
		Neck = SasukeStyle.AnglesDeg(30, -34, 0),
		RightShoulder = SasukeStyle.AnglesDeg(142, 16, 18),
		RightElbow = SasukeStyle.ElbowBend(82),
		LeftShoulder = SasukeStyle.AnglesDeg(46, -12, -24),
		LeftElbow = SasukeStyle.ElbowBend(58),
		RightHip = SasukeStyle.AnglesDeg(26, 0, 8),
		RightKnee = SasukeStyle.KneeBend(56),
		LeftHip = SasukeStyle.AnglesDeg(-18, 0, -8),
		LeftKnee = SasukeStyle.KneeBend(42),
	}

	-- Golpe 2: Soco forte de cima para baixo no estômago do inimigo
	local downPunch1: PoseMap = {
		Root = CFrame.new(0, -0.06, -0.22) * SasukeStyle.AnglesDeg(-18, -32, 0),
		Waist = SasukeStyle.AnglesDeg(-22, -30, 0),
		Neck = SasukeStyle.AnglesDeg(32, 36, 0),
		RightShoulder = SasukeStyle.AnglesDeg(104, -14, 10),
		RightElbow = SasukeStyle.ElbowBend(6),
		LeftShoulder = SasukeStyle.AnglesDeg(-34, 12, -26),
		LeftElbow = SasukeStyle.ElbowBend(68),
		RightHip = SasukeStyle.AnglesDeg(34, 0, 8),
		RightKnee = SasukeStyle.KneeBend(62),
		LeftHip = SasukeStyle.AnglesDeg(-22, 0, -8),
		LeftKnee = SasukeStyle.KneeBend(46),
	}

	-- Preparação girando o lado oposto em queda para o 2º soco pesado
	local fallWindup2: PoseMap = {
		Root = CFrame.new(0, -0.06, -0.14) * SasukeStyle.AnglesDeg(-20, -24, 0),
		Waist = SasukeStyle.AnglesDeg(-16, -28, 0),
		Neck = SasukeStyle.AnglesDeg(30, 32, 0),
		LeftShoulder = SasukeStyle.AnglesDeg(144, -14, -18),
		LeftElbow = SasukeStyle.ElbowBend(80),
		RightShoulder = SasukeStyle.AnglesDeg(38, 12, 22),
		RightElbow = SasukeStyle.ElbowBend(52),
		RightHip = SasukeStyle.AnglesDeg(-18, 0, 8),
		RightKnee = SasukeStyle.KneeBend(46),
		LeftHip = SasukeStyle.AnglesDeg(30, 0, -8),
		LeftKnee = SasukeStyle.KneeBend(60),
	}

	-- Golpe 3: Segundo soco pesado no tronco no meio da descida
	local downPunch2: PoseMap = {
		Root = CFrame.new(0, -0.08, -0.24) * SasukeStyle.AnglesDeg(-22, 34, 0),
		Waist = SasukeStyle.AnglesDeg(-24, 34, 0),
		Neck = SasukeStyle.AnglesDeg(34, -38, 0),
		LeftShoulder = SasukeStyle.AnglesDeg(108, 14, -10),
		LeftElbow = SasukeStyle.ElbowBend(6),
		RightShoulder = SasukeStyle.AnglesDeg(-36, -12, 26),
		RightElbow = SasukeStyle.ElbowBend(66),
		RightHip = SasukeStyle.AnglesDeg(-24, 0, 8),
		RightKnee = SasukeStyle.KneeBend(44),
		LeftHip = SasukeStyle.AnglesDeg(38, 0, -8),
		LeftKnee = SasukeStyle.KneeBend(64),
	}

	-- Perna esticada bem acima da cabeça após mortal frontal preparando o axe kick
	local axeLegHigh: PoseMap = {
		Root = CFrame.new(0, 0.14, 0) * SasukeStyle.AnglesDeg(22, -16, 0),
		Waist = SasukeStyle.AnglesDeg(18, -12, 0),
		Neck = SasukeStyle.AnglesDeg(-12, 16, 0),
		RightShoulder = SasukeStyle.AnglesDeg(-38, 0, 48),
		RightElbow = SasukeStyle.ElbowBend(22),
		LeftShoulder = SasukeStyle.AnglesDeg(76, 0, -32),
		LeftElbow = SasukeStyle.ElbowBend(32),
		RightHip = SasukeStyle.AnglesDeg(132, 0, 4),
		RightKnee = SasukeStyle.KneeBend(2),
		RightAnkle = SasukeStyle.AnglesDeg(-28, 0, 0),
		LeftHip = SasukeStyle.AnglesDeg(-32, 0, -6),
		LeftKnee = SasukeStyle.KneeBend(46),
	}

	-- Golpe 4: Chute machado (axe kick) descendo o calcanhar direto contra o peito/abdômen no chão
	local axeKickSmash: PoseMap = {
		Root = CFrame.new(0, -0.18, -0.22) * SasukeStyle.AnglesDeg(-44, 14, 0),
		Waist = SasukeStyle.AnglesDeg(-34, 10, 0),
		Neck = SasukeStyle.AnglesDeg(46, -12, 0),
		RightShoulder = SasukeStyle.AnglesDeg(-54, 0, 52),
		RightElbow = SasukeStyle.ElbowBend(18),
		LeftShoulder = SasukeStyle.AnglesDeg(-44, 0, -48),
		LeftElbow = SasukeStyle.ElbowBend(24),
		RightHip = SasukeStyle.AnglesDeg(54, 0, 6),
		RightKnee = SasukeStyle.KneeBend(4),
		RightAnkle = SasukeStyle.AnglesDeg(-28, 0, 0),
		LeftHip = SasukeStyle.AnglesDeg(-42, 0, -6),
		LeftKnee = SasukeStyle.KneeBend(64),
	}

	local ninjaLandCrouch: PoseMap = {
		Root = CFrame.new(0, -0.42, -0.06) * SasukeStyle.AnglesDeg(-26, 8, 0),
		Waist = SasukeStyle.AnglesDeg(-22, 6, 0),
		Neck = SasukeStyle.AnglesDeg(34, -8, 0),
		RightShoulder = SasukeStyle.AnglesDeg(68, 12, 18),
		RightElbow = SasukeStyle.ElbowBend(14),
		LeftShoulder = SasukeStyle.AnglesDeg(-48, -14, -26),
		LeftElbow = SasukeStyle.ElbowBend(24),
		RightHip = SasukeStyle.AnglesDeg(54, 0, 12),
		RightKnee = SasukeStyle.KneeBend(82),
		LeftHip = SasukeStyle.AnglesDeg(-18, 0, -10),
		LeftKnee = SasukeStyle.KneeBend(68),
	}

	local prepCut = F.Launcher * 0.40
	if u < prepCut then
		return lerpPose(idle, crouchEntry, SasukeStyle.EaseOutCubic(math.clamp(u / prepCut, 0, 1)))
	elseif u < F.Launcher then
		return lerpPose(crouchEntry, upkickPeak, SasukeStyle.EaseOutQuint(math.clamp((u - prepCut) / (F.Launcher - prepCut), 0, 1)))
	elseif u < F.HandPlant then
		local t = math.clamp((u - F.Launcher) / (F.HandPlant - F.Launcher), 0, 1)
		return lerpPose(upkickPeak, handPlantPush, SasukeStyle.EaseOutCubic(t))
	elseif u < F.KageBuyo then
		local t = math.clamp((u - F.HandPlant) / (F.KageBuyo - F.HandPlant), 0, 1)
		return lerpPose(handPlantPush, kageBuyoTuck, SasukeStyle.EaseOutQuint(t))
	elseif u < F.VaultTop then
		local t = math.clamp((u - F.KageBuyo) / (F.VaultTop - F.KageBuyo), 0, 1)
		local p = lerpPose(kageBuyoTuck, overheadWindup, SasukeStyle.EaseInOutCubic(t))
		p.Waist = (p.Waist or CFrame.identity) * SasukeStyle.AnglesDeg(0, math.sin(t * math.pi) * 28, -math.sin(t * math.pi) * 24)
		return p
	elseif u < F.AirPunch1 then
		local t = math.clamp((u - F.VaultTop) / (F.AirPunch1 - F.VaultTop), 0, 1)
		return lerpPose(overheadWindup, downPunch1, SasukeStyle.EaseOutQuint(t))
	elseif u < F.AirPunch2 then
		local t = math.clamp((u - F.AirPunch1) / (F.AirPunch2 - F.AirPunch1), 0, 1)
		if t < 0.42 then
			return lerpPose(downPunch1, fallWindup2, SasukeStyle.EaseOutCubic(t / 0.42))
		end
		return lerpPose(fallWindup2, downPunch2, SasukeStyle.EaseOutQuint((t - 0.42) / 0.58))
	elseif u < F.AxeChamber then
		-- Mortal frontal rápido próximo ao solo encerrando com a perna esticada bem acima da cabeça
		local t = math.clamp((u - F.AirPunch2) / math.max(0.01, F.AxeChamber - F.AirPunch2), 0, 1)
		if t < 0.62 then
			local flipU = t / 0.62
			local flipPose: PoseMap = table.clone(kageBuyoTuck)
			flipPose.Root = CFrame.new(0, 0.08, 0) * SasukeStyle.AnglesDeg(-22 - SasukeStyle.EaseInOutCubic(flipU) * 356, 0, 0)
			return flipPose
		end
		local prepAxeT = (t - 0.62) / 0.38
		return lerpPose(kageBuyoTuck, axeLegHigh, SasukeStyle.EaseOutQuint(prepAxeT))
	elseif u < F.HeelSmash then
		local t = math.clamp((u - F.AxeChamber) / math.max(0.01, F.HeelSmash - F.AxeChamber), 0, 1)
		return lerpPose(axeLegHigh, axeKickSmash, SasukeStyle.EaseOutQuint(t))
	elseif u < F.HeelSmash + 0.070 then
		local t = math.clamp((u - F.HeelSmash) / 0.070, 0, 1)
		local p = lerpPose(axeKickSmash, ninjaLandCrouch, SasukeStyle.EaseOutCubic(t))
		if t < 0.78 then
			p.Root = CFrame.new(0, -0.15, 0) * SasukeStyle.AnglesDeg(-36 + SasukeStyle.EaseOutCubic(t / 0.78) * 320, 8 * t, 0)
		end
		return p
	else
		return lerpPose(ninjaLandCrouch, idle, SasukeStyle.EaseInOutSine(math.clamp((u - (F.HeelSmash + 0.070)) / (1 - (F.HeelSmash + 0.070)), 0, 1)))
	end
end

function SasukeStyle.GetShishiRendanVictimPose(_j: any, elapsed: number, totalDuration: number?): PoseMap
	local total = totalDuration or GrabPaths.ShishiRendanTotalDuration
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local F = GrabPaths.ShishiRendanFractions
	local flail = math.sin(u * 26) * 16

	local stunnedHold: PoseMap = {
		Root = SasukeStyle.AnglesDeg(-8, 0, 0),
		Waist = SasukeStyle.AnglesDeg(-10, 0, 0),
		Neck = SasukeStyle.AnglesDeg(-12, 0, 0),
		RightShoulder = SasukeStyle.AnglesDeg(22, 0, 32),
		RightElbow = SasukeStyle.ElbowBend(46),
		LeftShoulder = SasukeStyle.AnglesDeg(22, 0, -32),
		LeftElbow = SasukeStyle.ElbowBend(46),
	}
	local launchRecoil: PoseMap = {
		Root = SasukeStyle.AnglesDeg(26, 0, 0),
		Waist = SasukeStyle.AnglesDeg(24, 0, 0),
		Neck = SasukeStyle.AnglesDeg(34, 0, 0),
		RightShoulder = SasukeStyle.AnglesDeg(54, 0, 64),
		RightElbow = SasukeStyle.ElbowBend(28),
		LeftShoulder = SasukeStyle.AnglesDeg(54, 0, -64),
		LeftElbow = SasukeStyle.ElbowBend(28),
		RightHip = SasukeStyle.AnglesDeg(26, 0, 12),
		RightKnee = SasukeStyle.KneeBend(44),
		LeftHip = SasukeStyle.AnglesDeg(-14, 0, -12),
		LeftKnee = SasukeStyle.KneeBend(34),
	}
	local airTumble: PoseMap = {
		Root = SasukeStyle.AnglesDeg(12, 0, 0),
		Waist = SasukeStyle.AnglesDeg(16, math.cos(u * 18) * 14, 0),
		Neck = SasukeStyle.AnglesDeg(20, flail * 0.4, 0),
		RightShoulder = SasukeStyle.AnglesDeg(48 + flail, 0, 62),
		RightElbow = SasukeStyle.ElbowBend(34),
		LeftShoulder = SasukeStyle.AnglesDeg(48 - flail, 0, -62),
		LeftElbow = SasukeStyle.ElbowBend(34),
		RightHip = SasukeStyle.AnglesDeg(22 + flail * 0.5, 0, 12),
		RightKnee = SasukeStyle.KneeBend(46),
		LeftHip = SasukeStyle.AnglesDeg(-14 - flail * 0.5, 0, -12),
		LeftKnee = SasukeStyle.KneeBend(38),
	}
	local bellyCrush: PoseMap = {
		Root = SasukeStyle.AnglesDeg(-10, 0, 0),
		Waist = SasukeStyle.AnglesDeg(-28, math.sin(u * 30) * 12, 0),
		Neck = SasukeStyle.AnglesDeg(-16, 0, 0),
		RightShoulder = SasukeStyle.AnglesDeg(44, 0, 66),
		RightElbow = SasukeStyle.ElbowBend(42),
		LeftShoulder = SasukeStyle.AnglesDeg(44, 0, -66),
		LeftElbow = SasukeStyle.ElbowBend(42),
		RightHip = SasukeStyle.AnglesDeg(42, 0, 14),
		RightKnee = SasukeStyle.KneeBend(56),
		LeftHip = SasukeStyle.AnglesDeg(34, 0, -14),
		LeftKnee = SasukeStyle.KneeBend(52),
	}
	local floorSmashPose: PoseMap = {
		Root = SasukeStyle.AnglesDeg(8, 0, 0),
		Waist = SasukeStyle.AnglesDeg(18, 0, 0),
		Neck = SasukeStyle.AnglesDeg(26, 0, 0),
		RightShoulder = SasukeStyle.AnglesDeg(34, 0, 72),
		RightElbow = SasukeStyle.ElbowBend(22),
		LeftShoulder = SasukeStyle.AnglesDeg(34, 0, -72),
		LeftElbow = SasukeStyle.ElbowBend(22),
		RightHip = SasukeStyle.AnglesDeg(-10, 0, 14),
		RightKnee = SasukeStyle.KneeBend(18),
		LeftHip = SasukeStyle.AnglesDeg(-10, 0, -14),
		LeftKnee = SasukeStyle.KneeBend(18),
	}

	if u < F.Launcher then
		return lerpPose(stunnedHold, launchRecoil, SasukeStyle.EaseOutCubic(math.clamp(u / F.Launcher, 0, 1)))
	elseif u < F.VaultTop then
		return lerpPose(launchRecoil, airTumble, SasukeStyle.EaseInOutCubic(math.clamp((u - F.Launcher) / (F.VaultTop - F.Launcher), 0, 1)))
	elseif u < F.AirPunch2 then
		return lerpPose(airTumble, bellyCrush, SasukeStyle.EaseOutCubic(math.clamp((u - F.VaultTop) / (F.AirPunch2 - F.VaultTop), 0, 1)))
	elseif u < F.HeelSmash then
		return lerpPose(bellyCrush, floorSmashPose, SasukeStyle.EaseOutCubic(math.clamp((u - F.AirPunch2) / (F.HeelSmash - F.AirPunch2), 0, 1)))
	else
		return floorSmashPose
	end
end

return SasukeStyle
