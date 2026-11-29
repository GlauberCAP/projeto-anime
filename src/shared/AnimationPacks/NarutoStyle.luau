--!strict

-- Pacote de animações R15 próprio do Naruto Clássico:
-- Corrida ninja com braços inclinados para trás, taijutsu ágil, Rasengan na palma direita e garras da Kyuubi.

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))
local YujiStyle = require(script.Parent:WaitForChild("YujiStyle"))

export type PoseMap = BrawlerBase.PoseMap

local NarutoStyle = {}

NarutoStyle.AnglesDeg = BrawlerBase.AnglesDeg
NarutoStyle.ElbowBend = BrawlerBase.ElbowBend
NarutoStyle.KneeBend = BrawlerBase.KneeBend
NarutoStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
NarutoStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
NarutoStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
NarutoStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
NarutoStyle.Walk = BrawlerBase.Walk
NarutoStyle.Jump = BrawlerBase.Jump
NarutoStyle.DoubleJump = BrawlerBase.DoubleJump
NarutoStyle.Block = BrawlerBase.Block
NarutoStyle.Dash = BrawlerBase.Dash
NarutoStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
NarutoStyle.Stunned = BrawlerBase.Stunned
NarutoStyle.GuardBroken = BrawlerBase.GuardBroken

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

function NarutoStyle.Idle(_j: any, now: number): PoseMap
	local breath = math.sin(now * 2.4)
	return {
		Root = CFrame.new(0, -0.10 + breath * 0.02, 0) * NarutoStyle.AnglesDeg(-4, 16, 0),
		Waist = NarutoStyle.AnglesDeg(-6 + breath * 1.0, -12, 0),
		Neck = NarutoStyle.AnglesDeg(8, -4, 0),
		RightShoulder = NarutoStyle.AnglesDeg(34 + breath * 1.4, -14, 12),
		RightElbow = NarutoStyle.ElbowBend(78),
		LeftShoulder = NarutoStyle.AnglesDeg(28 - breath * 1.2, 16, -12),
		LeftElbow = NarutoStyle.ElbowBend(84),
		RightHip = NarutoStyle.AnglesDeg(-12, 0, 5),
		RightKnee = NarutoStyle.KneeBend(18),
		LeftHip = NarutoStyle.AnglesDeg(16, 0, -5),
		LeftKnee = NarutoStyle.KneeBend(18),
	}
end

function NarutoStyle.Run(_j: any, now: number, speed: number): PoseMap
	-- Corrida icônica de ninja inclinado para frente com os dois braços jogados para trás
	local cadence = 15.0 * math.clamp(speed / 24, 0.8, 1.35)
	local phase = now * cadence
	local legSin = math.sin(phase)
	local legCos = math.cos(phase)
	local bounce = -math.cos(phase * 2) * 0.12 - 0.18

	return {
		Root = CFrame.new(0, bounce, 0) * NarutoStyle.AnglesDeg(-28, legSin * 6, 0),
		Waist = NarutoStyle.AnglesDeg(-32, 0, 0),
		Neck = NarutoStyle.AnglesDeg(50, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-62, -16, 18),
		RightElbow = NarutoStyle.ElbowBend(12),
		LeftShoulder = NarutoStyle.AnglesDeg(-62, 16, -18),
		LeftElbow = NarutoStyle.ElbowBend(12),
		RightHip = NarutoStyle.AnglesDeg(legSin * 54 + 14, 0, 4),
		RightKnee = NarutoStyle.KneeBend(22 + math.max(0, legCos) * 58 + math.max(0, -legSin) * 34),
		LeftHip = NarutoStyle.AnglesDeg(-legSin * 54 + 14, 0, -4),
		LeftKnee = NarutoStyle.KneeBend(22 + math.max(0, -legCos) * 58 + math.max(0, legSin) * 34),
	}
end

function NarutoStyle.GetM1Keyframes(j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	return BrawlerBase.GetM1Keyframes(j, step)
end

function NarutoStyle.GetSkillKeyframes(_j: any, skillId: string, _now: number): (PoseMap, PoseMap, PoseMap)
	if skillId == "CloneRush" then
		-- Selo cruzado de Kage Bunshin na frente do peito
		local seal: PoseMap = {
			Root = CFrame.new(0, -0.14, 0) * NarutoStyle.AnglesDeg(-6, 0, 0),
			Waist = NarutoStyle.AnglesDeg(-6, 0, 0),
			Neck = NarutoStyle.AnglesDeg(10, 0, 0),
			RightShoulder = NarutoStyle.AnglesDeg(64, 34, -22),
			RightElbow = NarutoStyle.ElbowBend(96),
			LeftShoulder = NarutoStyle.AnglesDeg(64, -34, 22),
			LeftElbow = NarutoStyle.ElbowBend(96),
		}
		local release: PoseMap = {
			Root = CFrame.new(0, -0.18, -0.22) * NarutoStyle.AnglesDeg(-14, 0, 0),
			Waist = NarutoStyle.AnglesDeg(-14, 0, 0),
			RightShoulder = NarutoStyle.AnglesDeg(86, -18, 12),
			RightElbow = NarutoStyle.ElbowBend(22),
			LeftShoulder = NarutoStyle.AnglesDeg(86, 18, -12),
			LeftElbow = NarutoStyle.ElbowBend(22),
		}
		return seal, release, NarutoStyle.Idle(_j, os.clock())
	elseif skillId == "Rasengan" then
		local charge: PoseMap = {
			Root = CFrame.new(0, -0.24, 0.08) * NarutoStyle.AnglesDeg(-16, -24, 0),
			Waist = NarutoStyle.AnglesDeg(-16, -20, 0),
			Neck = NarutoStyle.AnglesDeg(24, 28, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-48, -16, 14),
			RightElbow = NarutoStyle.ElbowBend(24),
			LeftShoulder = NarutoStyle.AnglesDeg(48, -18, -16),
			LeftElbow = NarutoStyle.ElbowBend(74),
		}
		local dashHold: PoseMap = {
			Root = CFrame.new(0, -0.22, -0.24) * NarutoStyle.AnglesDeg(-26, -12, 0),
			Waist = NarutoStyle.AnglesDeg(-22, -16, 0),
			Neck = NarutoStyle.AnglesDeg(36, 14, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-58, -14, 16),
			RightElbow = NarutoStyle.ElbowBend(20),
			LeftShoulder = NarutoStyle.AnglesDeg(54, 10, -14),
			LeftElbow = NarutoStyle.ElbowBend(64),
		}
		return charge, dashHold, NarutoStyle.Idle(_j, os.clock())
	end

	local idle = NarutoStyle.Idle(_j, _now)
	return idle, idle, idle
end

function NarutoStyle.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	if skillId == "Rasengan" then
		return {
			Root = CFrame.new(0, -0.20, -0.34) * NarutoStyle.AnglesDeg(-16, 26, 0),
			Waist = NarutoStyle.AnglesDeg(-18, 28, 0),
			Neck = NarutoStyle.AnglesDeg(26, -34, 0),
			RightShoulder = NarutoStyle.AnglesDeg(96, 12, 8),
			RightElbow = NarutoStyle.ElbowBend(10),
			LeftShoulder = NarutoStyle.AnglesDeg(-36, 0, -24),
			LeftElbow = NarutoStyle.ElbowBend(46),
			RightHip = NarutoStyle.AnglesDeg(36, 0, 8),
			RightKnee = NarutoStyle.KneeBend(38),
			LeftHip = NarutoStyle.AnglesDeg(-32, 0, -8),
			LeftKnee = NarutoStyle.KneeBend(18),
		}
	end
	return NarutoStyle.Idle(_j, os.clock())
end

function NarutoStyle.GetUzumakiBarrageAttackerPose(_j: any, elapsed: number): PoseMap
	local idle = NarutoStyle.Idle(_j, elapsed)
	local kickUp: PoseMap = {
		Root = CFrame.new(0, 0.2, -0.1) * NarutoStyle.AnglesDeg(16, -24, 0),
		Waist = NarutoStyle.AnglesDeg(14, -20, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-24, 0, 26),
		LeftShoulder = NarutoStyle.AnglesDeg(46, 0, -22),
		RightHip = NarutoStyle.AnglesDeg(86, 0, 8),
		RightKnee = NarutoStyle.KneeBend(20),
	}
	local airRush: PoseMap = {
		Root = CFrame.new(0, 3.8, -0.2) * NarutoStyle.AnglesDeg(-14, math.sin(elapsed * 26) * 28, 0),
		Waist = NarutoStyle.AnglesDeg(-16, math.cos(elapsed * 26) * 24, 0),
		RightShoulder = NarutoStyle.AnglesDeg(94, 0, 12),
		RightElbow = NarutoStyle.ElbowBend(18),
		LeftShoulder = NarutoStyle.AnglesDeg(94, 0, -12),
		LeftElbow = NarutoStyle.ElbowBend(18),
		RightHip = NarutoStyle.AnglesDeg(-18, 0, 6),
		RightKnee = NarutoStyle.KneeBend(68),
	}
	local heelDrop: PoseMap = {
		Root = CFrame.new(0, -0.2, -0.35) * NarutoStyle.AnglesDeg(-28, 12, 0),
		Waist = NarutoStyle.AnglesDeg(-26, 0, 0),
		RightHip = NarutoStyle.AnglesDeg(78, 0, 8),
		RightKnee = NarutoStyle.KneeBend(14),
		LeftHip = NarutoStyle.AnglesDeg(-30, 0, -8),
		LeftKnee = NarutoStyle.KneeBend(34),
	}

	if elapsed < 0.25 then
		return lerpPose(idle, kickUp, NarutoStyle.EaseOutCubic(elapsed / 0.25))
	elseif elapsed < 1.05 then
		return airRush
	elseif elapsed < 1.32 then
		return lerpPose(airRush, heelDrop, NarutoStyle.EaseOutQuint((elapsed - 1.05) / 0.27))
	else
		return lerpPose(heelDrop, idle, NarutoStyle.EaseInOutSine(math.clamp((elapsed - 1.32) / 0.34, 0, 1)))
	end
end

function NarutoStyle.GetUzumakiBarrageVictimPose(_j: any, elapsed: number): PoseMap
	return BrawlerBase.GetExplodingFlameBladeVictimPose(_j, elapsed)
end

function NarutoStyle.GetKyuubiFuryAttackerPose(_j: any, elapsed: number): PoseMap
	local idle = NarutoStyle.Idle(_j, elapsed)
	local feralGrab: PoseMap = {
		Root = CFrame.new(0, -0.28, -0.22) * NarutoStyle.AnglesDeg(-24, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-28, 0, 0),
		Neck = NarutoStyle.AnglesDeg(34, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(68, 22, 18),
		RightElbow = NarutoStyle.ElbowBend(44),
		LeftShoulder = NarutoStyle.AnglesDeg(68, -22, -18),
		LeftElbow = NarutoStyle.ElbowBend(44),
		RightHip = NarutoStyle.AnglesDeg(34, 0, 10),
		RightKnee = NarutoStyle.KneeBend(56),
		LeftHip = NarutoStyle.AnglesDeg(34, 0, -10),
		LeftKnee = NarutoStyle.KneeBend(56),
	}
	local feralSlam: PoseMap = {
		Root = CFrame.new(0, -0.34, -0.44) * NarutoStyle.AnglesDeg(-30, 22, 0),
		Waist = NarutoStyle.AnglesDeg(-34, 24, 0),
		Neck = NarutoStyle.AnglesDeg(42, -26, 0),
		RightShoulder = NarutoStyle.AnglesDeg(86, 16, 8),
		RightElbow = NarutoStyle.ElbowBend(10),
		LeftShoulder = NarutoStyle.AnglesDeg(-38, 0, -24),
		LeftElbow = NarutoStyle.ElbowBend(38),
		RightHip = NarutoStyle.AnglesDeg(46, 0, 8),
		RightKnee = NarutoStyle.KneeBend(56),
		LeftHip = NarutoStyle.AnglesDeg(-36, 0, -8),
		LeftKnee = NarutoStyle.KneeBend(24),
	}

	if elapsed < 0.22 then
		return lerpPose(idle, feralGrab, NarutoStyle.EaseOutCubic(elapsed / 0.22))
	elseif elapsed < 1.24 then
		return feralGrab
	elseif elapsed < 1.56 then
		return lerpPose(feralGrab, feralSlam, NarutoStyle.EaseOutQuint((elapsed - 1.24) / 0.32))
	else
		return lerpPose(feralSlam, idle, NarutoStyle.EaseInOutSine(math.clamp((elapsed - 1.56) / 0.38, 0, 1)))
	end
end

function NarutoStyle.GetKyuubiFuryVictimPose(j: any, elapsed: number): PoseMap
	return YujiStyle.GetCursedRushVictimPose(j, elapsed)
end

return NarutoStyle
