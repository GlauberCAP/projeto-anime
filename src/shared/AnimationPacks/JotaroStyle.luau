--!strict

-- Pacote de animações R15 do Jotaro Kujo (JoJo Parte 3):
-- Postura estoica com mão no bolso/boné e poses icônicas de comando para Star Platinum.

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))

export type PoseMap = BrawlerBase.PoseMap

local JotaroStyle = {}

JotaroStyle.AnglesDeg = BrawlerBase.AnglesDeg
JotaroStyle.ElbowBend = BrawlerBase.ElbowBend
JotaroStyle.KneeBend = BrawlerBase.KneeBend
JotaroStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
JotaroStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
JotaroStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
JotaroStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
JotaroStyle.Walk = BrawlerBase.Walk
JotaroStyle.Run = BrawlerBase.Run
JotaroStyle.Jump = BrawlerBase.Jump
JotaroStyle.DoubleJump = BrawlerBase.DoubleJump
JotaroStyle.Block = BrawlerBase.Block
JotaroStyle.Dash = BrawlerBase.Dash
JotaroStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
JotaroStyle.Stunned = BrawlerBase.Stunned
JotaroStyle.GuardBroken = BrawlerBase.GuardBroken

function JotaroStyle.Idle(_j: any, now: number): PoseMap
	local breath = math.sin(now * 2.1)
	return {
		Root = CFrame.new(0, -0.06 + breath * 0.015, 0) * JotaroStyle.AnglesDeg(-2, -16, 4),
		Waist = JotaroStyle.AnglesDeg(-4 + breath * 0.8, 12, -4),
		Neck = JotaroStyle.AnglesDeg(6, 6, 0),
		-- Mão esquerda casual no bolso do sobretudo e direita pronta/ajustada à frente
		RightShoulder = JotaroStyle.AnglesDeg(16 + breath * 1.1, -8, 14),
		RightElbow = JotaroStyle.ElbowBend(46),
		LeftShoulder = JotaroStyle.AnglesDeg(-12, 16, -12),
		LeftElbow = JotaroStyle.ElbowBend(64),
		RightHip = JotaroStyle.AnglesDeg(-8, 0, 6),
		RightKnee = JotaroStyle.KneeBend(14),
		LeftHip = JotaroStyle.AnglesDeg(12, 0, -6),
		LeftKnee = JotaroStyle.KneeBend(12),
	}
end

function JotaroStyle.GetM1Keyframes(j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	return BrawlerBase.GetM1Keyframes(j, step)
end

function JotaroStyle.GetSkillKeyframes(_j: any, skillId: string, now: number): (PoseMap, PoseMap, PoseMap)
	local idle = JotaroStyle.Idle(_j, now)
	if skillId == "StarFinger" then
		local wind: PoseMap = {
			Root = CFrame.new(0, -0.10, 0) * JotaroStyle.AnglesDeg(-4, -22, 0),
			Waist = JotaroStyle.AnglesDeg(-6, -18, 0),
			Neck = JotaroStyle.AnglesDeg(8, 36, 0),
			RightShoulder = JotaroStyle.AnglesDeg(56, 22, -14),
			RightElbow = JotaroStyle.ElbowBend(84),
			LeftShoulder = JotaroStyle.AnglesDeg(-14, 16, -12),
			LeftElbow = JotaroStyle.ElbowBend(68),
		}
		local point: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.08) * JotaroStyle.AnglesDeg(-8, 18, 0),
			Waist = JotaroStyle.AnglesDeg(-8, 22, 0),
			Neck = JotaroStyle.AnglesDeg(12, -34, 0),
			RightShoulder = JotaroStyle.AnglesDeg(90, 0, 0),
			RightElbow = JotaroStyle.ElbowBend(4),
			LeftShoulder = JotaroStyle.AnglesDeg(-14, 16, -12),
			LeftElbow = JotaroStyle.ElbowBend(68),
		}
		return wind, point, idle
	elseif skillId == "StarBreaker" or skillId == "OraBarrage" then
		local commandPose: PoseMap = {
			Root = CFrame.new(0, -0.10, 0) * JotaroStyle.AnglesDeg(-6, -14, 0),
			Waist = JotaroStyle.AnglesDeg(-6, 22, 0),
			Neck = JotaroStyle.AnglesDeg(8, -8, 0),
			RightShoulder = JotaroStyle.AnglesDeg(90, 6, 0),
			RightElbow = JotaroStyle.ElbowBend(6),
			LeftShoulder = JotaroStyle.AnglesDeg(-14, 18, -14),
			LeftElbow = JotaroStyle.ElbowBend(70),
		}
		return commandPose, commandPose, idle
	elseif skillId == "StarInhale" then
		local brace: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.08) * JotaroStyle.AnglesDeg(-10, 0, 0),
			Waist = JotaroStyle.AnglesDeg(-10, 0, 0),
			Neck = JotaroStyle.AnglesDeg(16, 0, 0),
			RightShoulder = JotaroStyle.AnglesDeg(-16, -18, 28),
			RightElbow = JotaroStyle.ElbowBend(48),
			LeftShoulder = JotaroStyle.AnglesDeg(-16, 18, -28),
			LeftElbow = JotaroStyle.ElbowBend(48),
			RightHip = JotaroStyle.AnglesDeg(-18, 0, 10),
			RightKnee = JotaroStyle.KneeBend(34),
			LeftHip = JotaroStyle.AnglesDeg(22, 0, -10),
			LeftKnee = JotaroStyle.KneeBend(30),
		}
		return brace, brace, idle
	end
	return idle, idle, idle
end

function JotaroStyle.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	if skillId == "StarFinger" or skillId == "StarBreaker" then
		local _, cmd = JotaroStyle.GetSkillKeyframes(nil, skillId, os.clock())
		return cmd
	end
	return JotaroStyle.Idle(nil, os.clock())
end

return JotaroStyle
