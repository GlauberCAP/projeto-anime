--!strict

-- Pacote de animações R15 próprio do Goku (Saga dos Saiyajins / Kaioken):
-- Postura marcial clássica Saiyajin, corrida acelerada, 5 golpes de artes marciais e poses do Kamehameha / Genki Dama.

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))

export type PoseMap = BrawlerBase.PoseMap

local GokuStyle = {}

GokuStyle.AnglesDeg = BrawlerBase.AnglesDeg
GokuStyle.ElbowBend = BrawlerBase.ElbowBend
GokuStyle.KneeBend = BrawlerBase.KneeBend
GokuStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
GokuStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
GokuStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
GokuStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
GokuStyle.Walk = BrawlerBase.Walk
GokuStyle.Run = BrawlerBase.Run
GokuStyle.Jump = BrawlerBase.Jump
GokuStyle.DoubleJump = BrawlerBase.DoubleJump
GokuStyle.Block = BrawlerBase.Block
GokuStyle.Dash = BrawlerBase.Dash
GokuStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
GokuStyle.Stunned = BrawlerBase.Stunned
GokuStyle.GuardBroken = BrawlerBase.GuardBroken

function GokuStyle.Idle(_j: any, now: number): PoseMap
	local breath = math.sin(now * 2.5)
	local bob = breath * 0.025
	-- Postura icônica de Goku na Saga Saiyajin: mão direita estendida à frente e esquerda guardada no peito
	return {
		Root = CFrame.new(0, -0.14 + bob, 0) * GokuStyle.AnglesDeg(-4, 24, 0),
		Waist = GokuStyle.AnglesDeg(-6 + breath * 1.1, -20, 0),
		Neck = GokuStyle.AnglesDeg(8, -6, 0),
		RightShoulder = GokuStyle.AnglesDeg(48 + breath * 1.4, -18, 10),
		RightElbow = GokuStyle.ElbowBend(44),
		RightWrist = GokuStyle.AnglesDeg(0, -12, 0),
		LeftShoulder = GokuStyle.AnglesDeg(28 - breath * 1.2, 24, -14),
		LeftElbow = GokuStyle.ElbowBend(92),
		RightHip = GokuStyle.AnglesDeg(-20, 0, 6),
		RightKnee = GokuStyle.KneeBend(28),
		LeftHip = GokuStyle.AnglesDeg(24, 0, -6),
		LeftKnee = GokuStyle.KneeBend(26),
	}
end

function GokuStyle.GetM1Keyframes(j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	return BrawlerBase.GetM1Keyframes(j, step)
end

function GokuStyle.GetSkillKeyframes(_j: any, skillId: string, _now: number): (PoseMap, PoseMap, PoseMap)
	if skillId == "Kamehameha" then
		-- Concha lateral esquerda na cintura -> empurrão duplo dos braços disparando o feixe azul
		local prep: PoseMap = {
			Root = CFrame.new(0, -0.26, 0.12) * GokuStyle.AnglesDeg(-12, 34, 0),
			Waist = GokuStyle.AnglesDeg(-14, 24, 0),
			Neck = GokuStyle.AnglesDeg(18, -44, 0),
			RightShoulder = GokuStyle.AnglesDeg(14, 48, -32),
			RightElbow = GokuStyle.ElbowBend(78),
			RightWrist = GokuStyle.AnglesDeg(22, 0, 0),
			LeftShoulder = GokuStyle.AnglesDeg(12, -26, -24),
			LeftElbow = GokuStyle.ElbowBend(92),
			LeftWrist = GokuStyle.AnglesDeg(22, 0, 0),
			RightHip = GokuStyle.AnglesDeg(28, 0, 10),
			RightKnee = GokuStyle.KneeBend(38),
			LeftHip = GokuStyle.AnglesDeg(-20, 0, -10),
			LeftKnee = GokuStyle.KneeBend(32),
		}
		local fire: PoseMap = {
			Root = CFrame.new(0, -0.22, -0.26) * GokuStyle.AnglesDeg(-14, 0, 0),
			Waist = GokuStyle.AnglesDeg(-14, 0, 0),
			Neck = GokuStyle.AnglesDeg(22, 0, 0),
			RightShoulder = GokuStyle.AnglesDeg(92, -16, -6),
			RightElbow = GokuStyle.ElbowBend(8),
			RightWrist = GokuStyle.AnglesDeg(-24, 0, 0),
			LeftShoulder = GokuStyle.AnglesDeg(92, 16, 6),
			LeftElbow = GokuStyle.ElbowBend(8),
			LeftWrist = GokuStyle.AnglesDeg(-24, 0, 0),
			RightHip = GokuStyle.AnglesDeg(34, 0, 8),
			RightKnee = GokuStyle.KneeBend(38),
			LeftHip = GokuStyle.AnglesDeg(-28, 0, -8),
			LeftKnee = GokuStyle.KneeBend(22),
		}
		local rec: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.10) * GokuStyle.AnglesDeg(-8, 12, 0),
			Waist = GokuStyle.AnglesDeg(-8, -8, 0),
			Neck = GokuStyle.AnglesDeg(12, 0, 0),
			RightShoulder = GokuStyle.AnglesDeg(56, -8, 6),
			RightElbow = GokuStyle.ElbowBend(34),
			LeftShoulder = GokuStyle.AnglesDeg(56, 8, -6),
			LeftElbow = GokuStyle.ElbowBend(34),
			RightHip = GokuStyle.AnglesDeg(16, 0, 6),
			RightKnee = GokuStyle.KneeBend(22),
			LeftHip = GokuStyle.AnglesDeg(-14, 0, -6),
			LeftKnee = GokuStyle.KneeBend(20),
		}
		return prep, fire, rec
	elseif skillId == "SpiritBomb" then
		-- Braços abertos para o céu reunindo a Genki Dama -> arremesso vigoroso para frente
		local prep: PoseMap = {
			Root = CFrame.new(0, 0.25, 0) * GokuStyle.AnglesDeg(6, 0, 0),
			Waist = GokuStyle.AnglesDeg(10, 0, 0),
			Neck = GokuStyle.AnglesDeg(-22, 0, 0),
			RightShoulder = GokuStyle.AnglesDeg(168, 0, 16),
			RightElbow = GokuStyle.ElbowBend(12),
			LeftShoulder = GokuStyle.AnglesDeg(168, 0, -16),
			LeftElbow = GokuStyle.ElbowBend(12),
			RightHip = GokuStyle.AnglesDeg(-10, 0, 6),
			RightKnee = GokuStyle.KneeBend(18),
			LeftHip = GokuStyle.AnglesDeg(-10, 0, -6),
			LeftKnee = GokuStyle.KneeBend(18),
		}
		local throwPose: PoseMap = {
			Root = CFrame.new(0, -0.22, -0.30) * GokuStyle.AnglesDeg(-20, 0, 0),
			Waist = GokuStyle.AnglesDeg(-24, 0, 0),
			Neck = GokuStyle.AnglesDeg(34, 0, 0),
			RightShoulder = GokuStyle.AnglesDeg(86, 8, 8),
			RightElbow = GokuStyle.ElbowBend(12),
			LeftShoulder = GokuStyle.AnglesDeg(86, -8, -8),
			LeftElbow = GokuStyle.ElbowBend(12),
			RightHip = GokuStyle.AnglesDeg(34, 0, 8),
			RightKnee = GokuStyle.KneeBend(36),
			LeftHip = GokuStyle.AnglesDeg(-30, 0, -8),
			LeftKnee = GokuStyle.KneeBend(18),
		}
		return prep, throwPose, GokuStyle.Idle(_j, os.clock())
	elseif skillId == "KiBarrage" then
		local prep: PoseMap = {
			Root = CFrame.new(0, -0.14, 0) * GokuStyle.AnglesDeg(-8, 18, 0),
			Waist = GokuStyle.AnglesDeg(-8, -14, 0),
			RightShoulder = GokuStyle.AnglesDeg(78, 12, 12),
			RightElbow = GokuStyle.ElbowBend(38),
			LeftShoulder = GokuStyle.AnglesDeg(72, -12, -12),
			LeftElbow = GokuStyle.ElbowBend(42),
		}
		local fire: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.14) * GokuStyle.AnglesDeg(-10, 0, 0),
			Waist = GokuStyle.AnglesDeg(-10, 0, 0),
			RightShoulder = GokuStyle.AnglesDeg(94, -10, 4),
			RightElbow = GokuStyle.ElbowBend(10),
			LeftShoulder = GokuStyle.AnglesDeg(88, 10, -4),
			LeftElbow = GokuStyle.ElbowBend(14),
		}
		return prep, fire, GokuStyle.Idle(_j, os.clock())
	end

	local idle = GokuStyle.Idle(_j, _now)
	return idle, idle, idle
end

function GokuStyle.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	if skillId == "KaiokenAssault" then
		return {
			Root = CFrame.new(0, -0.22, -0.34) * GokuStyle.AnglesDeg(-16, -24, 0),
			Waist = GokuStyle.AnglesDeg(-18, -28, 0),
			Neck = GokuStyle.AnglesDeg(24, 34, 0),
			RightShoulder = GokuStyle.AnglesDeg(96, -12, 8),
			RightElbow = GokuStyle.ElbowBend(10),
			LeftShoulder = GokuStyle.AnglesDeg(-32, 0, -24),
			LeftElbow = GokuStyle.ElbowBend(56),
			RightHip = GokuStyle.AnglesDeg(36, 0, 8),
			RightKnee = GokuStyle.KneeBend(38),
			LeftHip = GokuStyle.AnglesDeg(-32, 0, -8),
			LeftKnee = GokuStyle.KneeBend(16),
		}
	end
	return GokuStyle.Idle(_j, os.clock())
end

return GokuStyle
