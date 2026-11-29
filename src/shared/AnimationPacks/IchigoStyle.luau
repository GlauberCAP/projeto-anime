--!strict

-- Pacote de animações R15 próprio do Ichigo Kurosaki (Soul Society - Resgate da Rukia):
-- Guarda de Shinigami com Zangetsu na mão direita, 5 cortes de esgrima rápidos e poses do Getsuga Tensho / Tensa Getsuga.

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))
local AstaStyle = require(script.Parent:WaitForChild("AstaStyle"))

export type PoseMap = BrawlerBase.PoseMap

local IchigoStyle = {}

IchigoStyle.AnglesDeg = BrawlerBase.AnglesDeg
IchigoStyle.ElbowBend = BrawlerBase.ElbowBend
IchigoStyle.KneeBend = BrawlerBase.KneeBend
IchigoStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
IchigoStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
IchigoStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
IchigoStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
IchigoStyle.Walk = AstaStyle.Walk
IchigoStyle.Run = AstaStyle.Run
IchigoStyle.Jump = BrawlerBase.Jump
IchigoStyle.DoubleJump = BrawlerBase.DoubleJump
IchigoStyle.Block = AstaStyle.Block
IchigoStyle.Dash = BrawlerBase.Dash
IchigoStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
IchigoStyle.Stunned = BrawlerBase.Stunned
IchigoStyle.GuardBroken = BrawlerBase.GuardBroken

function IchigoStyle.Idle(_j: any, now: number): PoseMap
	local breath = math.sin(now * 2.1)
	return {
		Root = CFrame.new(0, -0.10 + breath * 0.02, 0) * IchigoStyle.AnglesDeg(-4, 20, 0),
		Waist = IchigoStyle.AnglesDeg(-5 + breath * 1.0, -16, 0),
		Neck = IchigoStyle.AnglesDeg(8, -4, 0),
		RightShoulder = IchigoStyle.AnglesDeg(-18 + breath * 1.2, -16, 20),
		RightElbow = IchigoStyle.ElbowBend(28),
		RightWrist = IchigoStyle.AnglesDeg(-26, 8, -18),
		LeftShoulder = IchigoStyle.AnglesDeg(22 - breath * 1.2, 10, -10),
		LeftElbow = IchigoStyle.ElbowBend(56),
		RightHip = IchigoStyle.AnglesDeg(-12, 0, 5),
		RightKnee = IchigoStyle.KneeBend(18),
		LeftHip = IchigoStyle.AnglesDeg(16, 0, -5),
		LeftKnee = IchigoStyle.KneeBend(16),
	}
end

function IchigoStyle.GetM1Keyframes(j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	-- Herda os 5 arcos nítidos de corte horizontal/diagonal/esmagamento do espadão AstaStyle
	return AstaStyle.GetM1Keyframes(j, step)
end

function IchigoStyle.GetSkillKeyframes(_j: any, skillId: string, _now: number): (PoseMap, PoseMap, PoseMap)
	if skillId == "GetsugaTensho" then
		return AstaStyle.GetSkillKeyframes(_j, "BlackSlash", _now)
	elseif skillId == "ShunpoStrike" then
		local prep: PoseMap = {
			Root = CFrame.new(0, -0.26, 0.08) * IchigoStyle.AnglesDeg(-18, -32, 0),
			Waist = IchigoStyle.AnglesDeg(-18, -24, 0),
			RightShoulder = IchigoStyle.AnglesDeg(18, -48, 72),
			RightElbow = IchigoStyle.ElbowBend(16),
			RightWrist = IchigoStyle.AnglesDeg(-76, 0, 0),
		}
		local cut: PoseMap = {
			Root = CFrame.new(0, -0.16, -0.36) * IchigoStyle.AnglesDeg(-12, 46, 0),
			Waist = IchigoStyle.AnglesDeg(-14, 42, 0),
			RightShoulder = IchigoStyle.AnglesDeg(24, 62, 68),
			RightElbow = IchigoStyle.ElbowBend(8),
			RightWrist = IchigoStyle.AnglesDeg(-82, 0, 0),
		}
		return prep, cut, IchigoStyle.Idle(_j, os.clock())
	elseif skillId == "CrescentFlurry" then
		local spinAngle = math.sin(_now * 28)
		local pA: PoseMap = {
			Root = CFrame.new(0, -0.16, -0.12) * IchigoStyle.AnglesDeg(-10, spinAngle * 36, 0),
			Waist = IchigoStyle.AnglesDeg(-12, spinAngle * 30, 0),
			RightShoulder = IchigoStyle.AnglesDeg(28, spinAngle * 56, 76),
			RightElbow = IchigoStyle.ElbowBend(10),
			RightWrist = IchigoStyle.AnglesDeg(-82, 0, 0),
			LeftShoulder = IchigoStyle.AnglesDeg(34, -20, -18),
			LeftElbow = IchigoStyle.ElbowBend(56),
		}
		return pA, pA, IchigoStyle.Idle(_j, _now)
	end

	local idle = IchigoStyle.Idle(_j, _now)
	return idle, idle, idle
end

function IchigoStyle.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	if skillId == "ShunpoStrike" then
		return {
			Root = CFrame.new(0, -0.18, -0.44) * IchigoStyle.AnglesDeg(-12, 46, 0),
			Waist = IchigoStyle.AnglesDeg(-14, 42, 0),
			Neck = IchigoStyle.AnglesDeg(12, -38, 0),
			RightShoulder = IchigoStyle.AnglesDeg(22, 64, 72),
			RightElbow = IchigoStyle.ElbowBend(8),
			RightWrist = IchigoStyle.AnglesDeg(-84, 0, 0),
			LeftShoulder = IchigoStyle.AnglesDeg(-28, 0, -24),
			LeftElbow = IchigoStyle.ElbowBend(44),
			RightHip = IchigoStyle.AnglesDeg(34, 0, 8),
			RightKnee = IchigoStyle.KneeBend(34),
			LeftHip = IchigoStyle.AnglesDeg(-36, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(14),
		}
	end
	return IchigoStyle.Idle(_j, os.clock())
end

function IchigoStyle.GetTensaGetsugaAttackerPose(j: any, elapsed: number): PoseMap
	return AstaStyle.GetBlackDividerAttackerPose(j, elapsed)
end

function IchigoStyle.GetTensaGetsugaVictimPose(j: any, elapsed: number): PoseMap
	return AstaStyle.GetBlackDividerVictimPose(j, elapsed)
end

return IchigoStyle
