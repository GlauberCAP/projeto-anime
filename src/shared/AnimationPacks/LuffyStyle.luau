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

function LuffyStyle.GetGomuGatlingPose(_j: any, elapsed: number, windup: number?, totalDur: number?): PoseMap
	local w = math.max(0.08, windup or 0.14)
	local dur = math.max(w + 0.30, totalDur or 1.30)
	local finStart = math.max(w + 0.16, dur - 0.26)

	-- Fase 1: Puxada elástica dupla para trás (armazenando tensão nos dois braços antes da metralhadora)
	if elapsed < w then
		local t = LuffyStyle.EaseOutCubic(math.clamp(elapsed / w, 0, 1))
		return {
			Root = CFrame.new(0, -0.26 * t, 0.22 * t) * LuffyStyle.AnglesDeg(12 * t, 0, 0),
			Waist = LuffyStyle.AnglesDeg(14 * t, 0, 0),
			Neck = LuffyStyle.AnglesDeg(-10 * t, 0, 0),
			RightShoulder = LuffyStyle.AnglesDeg(-68 * t, -18 * t, 28 * t),
			RightElbow = LuffyStyle.ElbowBend(44 * t),
			RightWrist = LuffyStyle.AnglesDeg(-18 * t, 0, 0),
			LeftShoulder = LuffyStyle.AnglesDeg(-68 * t, 18 * t, -28 * t),
			LeftElbow = LuffyStyle.ElbowBend(44 * t),
			LeftWrist = LuffyStyle.AnglesDeg(-18 * t, 0, 0),
			RightHip = LuffyStyle.AnglesDeg(-24 * t, 0, 12 * t),
			RightKnee = LuffyStyle.KneeBend(42 * t),
			LeftHip = LuffyStyle.AnglesDeg(26 * t, 0, -12 * t),
			LeftKnee = LuffyStyle.KneeBend(38 * t),
		}
	end

	-- Fase 3: Disparo duplo pesado no último tick + retorno elástico suave para o Idle
	if elapsed >= finStart then
		local finSpan = math.max(0.12, dur - finStart)
		local u = math.clamp((elapsed - finStart) / finSpan, 0, 1)
		local slamPose: PoseMap = {
			Root = CFrame.new(0, -0.25, -0.32) * LuffyStyle.AnglesDeg(-26, 0, 0),
			Waist = LuffyStyle.AnglesDeg(-20, 0, 0),
			Neck = LuffyStyle.AnglesDeg(34, 0, 0),
			RightShoulder = LuffyStyle.AnglesDeg(98, -6, -14),
			RightElbow = LuffyStyle.ElbowBend(2),
			RightWrist = LuffyStyle.AnglesDeg(-12, 0, -24),
			LeftShoulder = LuffyStyle.AnglesDeg(98, 6, 14),
			LeftElbow = LuffyStyle.ElbowBend(2),
			LeftWrist = LuffyStyle.AnglesDeg(-12, 0, 24),
			RightHip = LuffyStyle.AnglesDeg(32, 0, 10),
			RightKnee = LuffyStyle.KneeBend(46),
			LeftHip = LuffyStyle.AnglesDeg(-30, 0, -10),
			LeftKnee = LuffyStyle.KneeBend(22),
		}
		if u < 0.42 then
			return slamPose
		end
		local recT = LuffyStyle.EaseInOutSine((u - 0.42) / 0.58)
		local idle = LuffyStyle.Idle(nil, elapsed)
		local out: PoseMap = {}
		for k, cf in slamPose do
			local target = idle[k] or CFrame.identity
			out[k] = cf:Lerp(target, recT)
		end
		return out
	end

	-- Fase 2: Rajada frenética multi-harmônica com pistão alternado de ombros/quadril/punhos
	local tRush = elapsed - w
	local p1 = math.sin(tRush * 58)
	local p2 = math.sin(tRush * 37 + 1.1)
	local p3 = math.cos(tRush * 43 + 0.5)
	local rExt = (0.5 + 0.5 * p1) ^ 0.72
	local lExt = (0.5 - 0.5 * p1) ^ 0.72
	local kneeBounce = math.abs(p1) * 0.035

	return {
		Root = CFrame.new(0, -0.26 + kneeBounce, -0.18 + p1 * 0.04) * LuffyStyle.AnglesDeg(-22, -p1 * 16, p2 * 4),
		Waist = LuffyStyle.AnglesDeg(-16 + p3 * 4, p1 * 24, -p1 * 6),
		Neck = LuffyStyle.AnglesDeg(32, -p1 * 8, 0),
		RightShoulder = LuffyStyle.AnglesDeg(28 + rExt * 78 + p2 * 16, -8 + p3 * 12, 18 - rExt * 24),
		RightElbow = LuffyStyle.ElbowBend(84 - rExt * 80),
		RightWrist = LuffyStyle.AnglesDeg(-8, 0, -rExt * 28),
		LeftShoulder = LuffyStyle.AnglesDeg(28 + lExt * 78 - p2 * 16, 8 + p3 * 12, -18 + lExt * 24),
		LeftElbow = LuffyStyle.ElbowBend(84 - lExt * 80),
		LeftWrist = LuffyStyle.AnglesDeg(-8, 0, lExt * 28),
		RightHip = LuffyStyle.AnglesDeg(-26 + p1 * 6, 0, 12),
		RightKnee = LuffyStyle.KneeBend(44 - kneeBounce * 80),
		LeftHip = LuffyStyle.AnglesDeg(30 - p1 * 6, 0, -12),
		LeftKnee = LuffyStyle.KneeBend(38 - kneeBounce * 60),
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
