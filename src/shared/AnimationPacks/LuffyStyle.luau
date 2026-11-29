--!strict

-- Pacote de animações R15 do Monkey D. Luffy (Pré-Timeskip):
-- Postura elástica confiante e golpes Gomu Gomu (Pistol, Bazooka, Gatling, Whip).

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))

export type PoseMap = BrawlerBase.PoseMap

local LuffyStyle = {}

LuffyStyle.AnglesDeg = BrawlerBase.AnglesDeg
LuffyStyle.ElbowBend = BrawlerBase.ElbowBend
LuffyStyle.KneeBend = BrawlerBase.KneeBend
LuffyStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
LuffyStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
LuffyStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
LuffyStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
LuffyStyle.Walk = BrawlerBase.Walk
LuffyStyle.Run = BrawlerBase.Run
LuffyStyle.Jump = BrawlerBase.Jump
LuffyStyle.DoubleJump = BrawlerBase.DoubleJump
LuffyStyle.Block = BrawlerBase.Block
LuffyStyle.Dash = BrawlerBase.Dash
LuffyStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
LuffyStyle.Stunned = BrawlerBase.Stunned
LuffyStyle.GuardBroken = BrawlerBase.GuardBroken

function LuffyStyle.Idle(_j: any, now: number): PoseMap
	local breath = math.sin(now * 2.8)
	return {
		Root = CFrame.new(0, -0.12 + breath * 0.025, 0) * LuffyStyle.AnglesDeg(-4, 20, 0),
		Waist = LuffyStyle.AnglesDeg(-6 + breath * 1.2, -16, 0),
		Neck = LuffyStyle.AnglesDeg(8, -6, 0),
		RightShoulder = LuffyStyle.AnglesDeg(28 + breath * 1.6, -12, 16),
		RightElbow = LuffyStyle.ElbowBend(64),
		LeftShoulder = LuffyStyle.AnglesDeg(36 - breath * 1.4, 18, -16),
		LeftElbow = LuffyStyle.ElbowBend(78),
		RightHip = LuffyStyle.AnglesDeg(-14, 0, 7),
		RightKnee = LuffyStyle.KneeBend(22),
		LeftHip = LuffyStyle.AnglesDeg(18, 0, -7),
		LeftKnee = LuffyStyle.KneeBend(20),
	}
end

function LuffyStyle.GetM1Keyframes(j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	return BrawlerBase.GetM1Keyframes(j, step)
end

function LuffyStyle.GetSkillKeyframes(_j: any, skillId: string, now: number): (PoseMap, PoseMap, PoseMap)
	local idle = LuffyStyle.Idle(_j, now)
	if skillId == "GomuPistol" then
		local wind: PoseMap = {
			Root = CFrame.new(0, -0.20, 0.14) * LuffyStyle.AnglesDeg(-8, -36, 0),
			Waist = LuffyStyle.AnglesDeg(-12, -26, 0),
			Neck = LuffyStyle.AnglesDeg(14, 52, 0),
			RightShoulder = LuffyStyle.AnglesDeg(-74, -18, 22),
			RightElbow = LuffyStyle.ElbowBend(12),
			LeftShoulder = LuffyStyle.AnglesDeg(54, 16, -22),
			LeftElbow = LuffyStyle.ElbowBend(58),
			RightHip = LuffyStyle.AnglesDeg(-24, 0, 8),
			RightKnee = LuffyStyle.KneeBend(34),
			LeftHip = LuffyStyle.AnglesDeg(26, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(24),
		}
		local fire: PoseMap = {
			Root = CFrame.new(0, -0.20, -0.22) * LuffyStyle.AnglesDeg(-14, 24, 0),
			Waist = LuffyStyle.AnglesDeg(-18, 28, 0),
			Neck = LuffyStyle.AnglesDeg(22, -44, 0),
			RightShoulder = LuffyStyle.AnglesDeg(90, 0, 0),
			RightElbow = LuffyStyle.ElbowBend(0),
			LeftShoulder = LuffyStyle.AnglesDeg(-36, 0, -24),
			LeftElbow = LuffyStyle.ElbowBend(44),
			RightHip = LuffyStyle.AnglesDeg(34, 0, 8),
			RightKnee = LuffyStyle.KneeBend(42),
			LeftHip = LuffyStyle.AnglesDeg(-34, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(16),
		}
		return wind, fire, idle
	elseif skillId == "GomuBazooka" then
		local wind: PoseMap = {
			Root = CFrame.new(0, -0.24, 0.24) * LuffyStyle.AnglesDeg(-16, 0, 0),
			Waist = LuffyStyle.AnglesDeg(10, 0, 0),
			Neck = LuffyStyle.AnglesDeg(6, 0, 0),
			RightShoulder = LuffyStyle.AnglesDeg(-80, -14, 26),
			RightElbow = LuffyStyle.ElbowBend(10),
			LeftShoulder = LuffyStyle.AnglesDeg(-80, 14, -26),
			LeftElbow = LuffyStyle.ElbowBend(10),
			RightHip = LuffyStyle.AnglesDeg(-18, 0, 10),
			RightKnee = LuffyStyle.KneeBend(36),
			LeftHip = LuffyStyle.AnglesDeg(24, 0, -10),
			LeftKnee = LuffyStyle.KneeBend(32),
		}
		local slam: PoseMap = {
			Root = CFrame.new(0, -0.22, -0.28) * LuffyStyle.AnglesDeg(-24, 0, 0),
			Waist = LuffyStyle.AnglesDeg(-20, 0, 0),
			Neck = LuffyStyle.AnglesDeg(32, 0, 0),
			RightShoulder = LuffyStyle.AnglesDeg(92, 6, -12),
			RightElbow = LuffyStyle.ElbowBend(0),
			RightWrist = LuffyStyle.AnglesDeg(-48, 0, 0),
			LeftShoulder = LuffyStyle.AnglesDeg(92, -6, 12),
			LeftElbow = LuffyStyle.ElbowBend(0),
			LeftWrist = LuffyStyle.AnglesDeg(-48, 0, 0),
			RightHip = LuffyStyle.AnglesDeg(34, 0, 8),
			RightKnee = LuffyStyle.KneeBend(44),
			LeftHip = LuffyStyle.AnglesDeg(-32, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(20),
		}
		return wind, slam, idle
	end
	return idle, idle, idle
end

function LuffyStyle.GetGomuGatlingPose(_j: any, elapsed: number): PoseMap
	local vib = math.sin(elapsed * 46)
	local twist = math.sin(elapsed * 32)
	return {
		Root = CFrame.new(0, -0.22, -0.14) * LuffyStyle.AnglesDeg(-18, twist * 14, 0),
		Waist = LuffyStyle.AnglesDeg(-18, -twist * 18, 0),
		Neck = LuffyStyle.AnglesDeg(28, twist * 6, 0),
		RightShoulder = LuffyStyle.AnglesDeg(86 + vib * 14, -10, 14),
		RightElbow = LuffyStyle.ElbowBend(24 + vib * 16),
		LeftShoulder = LuffyStyle.AnglesDeg(86 - vib * 14, 10, -14),
		LeftElbow = LuffyStyle.ElbowBend(24 - vib * 16),
		RightHip = LuffyStyle.AnglesDeg(-24, 0, 10),
		RightKnee = LuffyStyle.KneeBend(40),
		LeftHip = LuffyStyle.AnglesDeg(28, 0, -10),
		LeftKnee = LuffyStyle.KneeBend(36),
	}
end

function LuffyStyle.GetGomuWhipPose(_j: any, elapsed: number, windup: number, totalDur: number): PoseMap
	local w = math.max(0.08, windup)
	if elapsed < w then
		local t = LuffyStyle.EaseOutCubic(elapsed / w)
		return {
			Root = CFrame.new(0, -0.20 * t, 0) * LuffyStyle.AnglesDeg(-10 * t, -42 * t, 0),
			Waist = LuffyStyle.AnglesDeg(-12 * t, -26 * t, 0),
			RightShoulder = LuffyStyle.AnglesDeg(44, 0, 38),
			RightElbow = LuffyStyle.ElbowBend(32),
			LeftShoulder = LuffyStyle.AnglesDeg(44, 0, -38),
			LeftElbow = LuffyStyle.ElbowBend(32),
			RightHip = LuffyStyle.AnglesDeg(-36 * t, 0, 28 * t),
			RightKnee = LuffyStyle.KneeBend(56 * t),
		}
	end
	local spinT = math.clamp((elapsed - w) / math.max(0.12, totalDur - w), 0, 1)
	local yawDeg = -42 + spinT * 315
	return {
		Root = CFrame.new(0, -0.14, 0) * LuffyStyle.AnglesDeg(-8, yawDeg, 18),
		Waist = LuffyStyle.AnglesDeg(8, 12, -16),
		Neck = LuffyStyle.AnglesDeg(6, -12, 0),
		RightShoulder = LuffyStyle.AnglesDeg(22, 0, 56),
		RightElbow = LuffyStyle.ElbowBend(18),
		LeftShoulder = LuffyStyle.AnglesDeg(22, 0, -56),
		LeftElbow = LuffyStyle.ElbowBend(18),
		RightHip = LuffyStyle.AnglesDeg(12, 0, 84),
		RightKnee = LuffyStyle.KneeBend(6),
		LeftHip = LuffyStyle.AnglesDeg(-18, 0, -12),
		LeftKnee = LuffyStyle.KneeBend(28),
	}
end

function LuffyStyle.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	if skillId == "GomuPistol" or skillId == "GomuBazooka" then
		local _, fire = LuffyStyle.GetSkillKeyframes(nil, skillId, os.clock())
		return fire
	end
	return LuffyStyle.Idle(nil, os.clock())
end

return LuffyStyle
