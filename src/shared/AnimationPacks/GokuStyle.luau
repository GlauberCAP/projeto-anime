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

function GokuStyle.GetM1Keyframes(_j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local guard: PoseMap = GokuStyle.Idle(_j, 0)

	if step == 1 then
		-- M1-1: Jab rápido de direita saindo da guarda Saiyajin
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.16, 0.04) * GokuStyle.AnglesDeg(-4, 10, 0),
			Waist = GokuStyle.AnglesDeg(-6, -12, 0),
			Neck = GokuStyle.AnglesDeg(8, 2, 0),
			RightShoulder = GokuStyle.AnglesDeg(34, -8, 12),
			RightElbow = GokuStyle.ElbowBend(96),
			LeftShoulder = GokuStyle.AnglesDeg(36, 22, -16),
			LeftElbow = GokuStyle.ElbowBend(88),
			RightHip = GokuStyle.AnglesDeg(-18, 0, 6),
			RightKnee = GokuStyle.KneeBend(26),
			LeftHip = GokuStyle.AnglesDeg(22, 0, -6),
			LeftKnee = GokuStyle.KneeBend(24),
		}
		local pRootRot = GokuStyle.AnglesDeg(-10, 14, 0)
		local pWaistRot = GokuStyle.AnglesDeg(-10, 16, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.26) * pRootRot,
			Waist = pWaistRot,
			Neck = GokuStyle.AnglesDeg(16, -24, 0),
			RightShoulder = (pRootRot * pWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0),
			RightElbow = GokuStyle.ElbowBend(2),
			RightWrist = CFrame.identity,
			LeftShoulder = GokuStyle.AnglesDeg(24, 24, -18),
			LeftElbow = GokuStyle.ElbowBend(96),
			RightHip = GokuStyle.AnglesDeg(26, 0, 6),
			RightKnee = GokuStyle.KneeBend(26),
			LeftHip = GokuStyle.AnglesDeg(-22, 0, -6),
			LeftKnee = GokuStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.18) * GokuStyle.AnglesDeg(-8, 10, 0),
			Waist = GokuStyle.AnglesDeg(-8, 10, 0),
			Neck = GokuStyle.AnglesDeg(10, -16, 0),
			RightShoulder = GokuStyle.AnglesDeg(78, 8, 6),
			RightElbow = GokuStyle.ElbowBend(22),
			LeftShoulder = GokuStyle.AnglesDeg(28, 22, -16),
			LeftElbow = GokuStyle.ElbowBend(90),
			RightHip = GokuStyle.AnglesDeg(18, 0, 6),
			RightKnee = GokuStyle.KneeBend(22),
			LeftHip = GokuStyle.AnglesDeg(-16, 0, -6),
			LeftKnee = GokuStyle.KneeBend(18),
		}
		return guard, windup, peak, follow
	elseif step == 2 then
		-- M1-2: Cruzado frontal forte com a esquerda
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.06) * GokuStyle.AnglesDeg(-4, 28, 0),
			Waist = GokuStyle.AnglesDeg(-6, 22, 0),
			Neck = GokuStyle.AnglesDeg(10, -36, 0),
			RightShoulder = GokuStyle.AnglesDeg(48, -14, 14),
			RightElbow = GokuStyle.ElbowBend(74),
			LeftShoulder = GokuStyle.AnglesDeg(-34, 16, -18),
			LeftElbow = GokuStyle.ElbowBend(94),
			RightHip = GokuStyle.AnglesDeg(20, 0, 6),
			RightKnee = GokuStyle.KneeBend(26),
			LeftHip = GokuStyle.AnglesDeg(-18, 0, -6),
			LeftKnee = GokuStyle.KneeBend(26),
		}
		local pRootRot = GokuStyle.AnglesDeg(-12, -24, 0)
		local pWaistRot = GokuStyle.AnglesDeg(-12, -22, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.30) * pRootRot,
			Waist = pWaistRot,
			Neck = GokuStyle.AnglesDeg(18, 36, 0),
			RightShoulder = GokuStyle.AnglesDeg(24, -18, 20),
			RightElbow = GokuStyle.ElbowBend(88),
			LeftShoulder = (pRootRot * pWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0),
			LeftElbow = GokuStyle.ElbowBend(2),
			LeftWrist = CFrame.identity,
			RightHip = GokuStyle.AnglesDeg(-24, 0, 6),
			RightKnee = GokuStyle.KneeBend(18),
			LeftHip = GokuStyle.AnglesDeg(30, 0, -6),
			LeftKnee = GokuStyle.KneeBend(28),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.20) * GokuStyle.AnglesDeg(-8, -18, 0),
			Waist = GokuStyle.AnglesDeg(-8, -16, 0),
			Neck = GokuStyle.AnglesDeg(12, 26, 0),
			RightShoulder = GokuStyle.AnglesDeg(32, -16, 16),
			RightElbow = GokuStyle.ElbowBend(76),
			LeftShoulder = GokuStyle.AnglesDeg(82, -10, -6),
			LeftElbow = GokuStyle.ElbowBend(18),
			RightHip = GokuStyle.AnglesDeg(-18, 0, 6),
			RightKnee = GokuStyle.KneeBend(18),
			LeftHip = GokuStyle.AnglesDeg(22, 0, -6),
			LeftKnee = GokuStyle.KneeBend(22),
		}
		return guard, windup, peak, follow
	elseif step == 3 then
		-- M1-3: Chute lateral seco no tronco (Yoko Geri)
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.16, 0.04) * GokuStyle.AnglesDeg(2, 34, 8),
			Waist = GokuStyle.AnglesDeg(2, 16, 6),
			Neck = GokuStyle.AnglesDeg(6, -38, 0),
			RightShoulder = GokuStyle.AnglesDeg(46, -16, 20),
			RightElbow = GokuStyle.ElbowBend(84),
			LeftShoulder = GokuStyle.AnglesDeg(38, 18, -18),
			LeftElbow = GokuStyle.ElbowBend(82),
			RightHip = GokuStyle.AnglesDeg(78, 8, 24),
			RightKnee = GokuStyle.KneeBend(104),
			LeftHip = GokuStyle.AnglesDeg(-12, 0, -6),
			LeftKnee = GokuStyle.KneeBend(22),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.02, -0.14) * GokuStyle.AnglesDeg(8, 62, 24),
			Waist = GokuStyle.AnglesDeg(8, 20, 12),
			Neck = GokuStyle.AnglesDeg(-4, -64, 0),
			RightShoulder = GokuStyle.AnglesDeg(36, -20, 26),
			RightElbow = GokuStyle.ElbowBend(78),
			LeftShoulder = GokuStyle.AnglesDeg(-24, 14, -26),
			LeftElbow = GokuStyle.ElbowBend(64),
			RightHip = GokuStyle.AnglesDeg(82, 12, 42),
			RightKnee = GokuStyle.KneeBend(8),
			LeftHip = GokuStyle.AnglesDeg(-16, 0, -6),
			LeftKnee = GokuStyle.KneeBend(16),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.08, -0.08) * GokuStyle.AnglesDeg(4, 46, 14),
			Waist = GokuStyle.AnglesDeg(4, 14, 8),
			Neck = GokuStyle.AnglesDeg(2, -48, 0),
			RightShoulder = GokuStyle.AnglesDeg(42, -16, 18),
			RightElbow = GokuStyle.ElbowBend(78),
			LeftShoulder = GokuStyle.AnglesDeg(-10, 14, -20),
			LeftElbow = GokuStyle.ElbowBend(74),
			RightHip = GokuStyle.AnglesDeg(54, 8, 22),
			RightKnee = GokuStyle.KneeBend(64),
			LeftHip = GokuStyle.AnglesDeg(-12, 0, -6),
			LeftKnee = GokuStyle.KneeBend(18),
		}
		return guard, windup, peak, follow
	elseif step == 4 then
		-- M1-4: Chute alto giratório (Ura Mawashi / Gancho aéreo rápido com a perna esquerda)
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.14, 0.04) * GokuStyle.AnglesDeg(4, -38, -10),
			Waist = GokuStyle.AnglesDeg(4, -22, -6),
			Neck = GokuStyle.AnglesDeg(6, 46, 0),
			RightShoulder = GokuStyle.AnglesDeg(38, -18, 20),
			RightElbow = GokuStyle.ElbowBend(80),
			LeftShoulder = GokuStyle.AnglesDeg(48, 16, -20),
			LeftElbow = GokuStyle.ElbowBend(82),
			RightHip = GokuStyle.AnglesDeg(-10, 0, 6),
			RightKnee = GokuStyle.KneeBend(22),
			LeftHip = GokuStyle.AnglesDeg(66, -12, -22),
			LeftKnee = GokuStyle.KneeBend(92),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.12, -0.14) * GokuStyle.AnglesDeg(14, -58, -26),
			Waist = GokuStyle.AnglesDeg(12, -24, -12),
			Neck = GokuStyle.AnglesDeg(-8, 60, 0),
			RightShoulder = GokuStyle.AnglesDeg(22, -26, 30),
			RightElbow = GokuStyle.ElbowBend(66),
			LeftShoulder = GokuStyle.AnglesDeg(-30, 16, -28),
			LeftElbow = GokuStyle.ElbowBend(56),
			RightHip = GokuStyle.AnglesDeg(-18, 0, 6),
			RightKnee = GokuStyle.KneeBend(16),
			LeftHip = GokuStyle.AnglesDeg(104, 14, -22),
			LeftKnee = GokuStyle.KneeBend(8),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, 0.02, -0.08) * GokuStyle.AnglesDeg(6, -42, -16),
			Waist = GokuStyle.AnglesDeg(6, -16, -8),
			Neck = GokuStyle.AnglesDeg(0, 44, 0),
			RightShoulder = GokuStyle.AnglesDeg(34, -18, 22),
			RightElbow = GokuStyle.ElbowBend(74),
			LeftShoulder = GokuStyle.AnglesDeg(-16, 16, -22),
			LeftElbow = GokuStyle.ElbowBend(68),
			RightHip = GokuStyle.AnglesDeg(-12, 0, 6),
			RightKnee = GokuStyle.KneeBend(18),
			LeftHip = GokuStyle.AnglesDeg(64, 6, -14),
			LeftKnee = GokuStyle.KneeBend(62),
		}
		return guard, windup, peak, follow
	else
		-- M1-5 (Finalizador): Soco pesado com rotação completa do quadril lançando o alvo
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.26, 0.14) * GokuStyle.AnglesDeg(0, -34, 0),
			Waist = GokuStyle.AnglesDeg(-10, -44, 0),
			Neck = GokuStyle.AnglesDeg(12, 64, 0),
			RightShoulder = GokuStyle.AnglesDeg(-54, -14, 18),
			RightElbow = GokuStyle.ElbowBend(96),
			LeftShoulder = GokuStyle.AnglesDeg(78, -6, -8),
			LeftElbow = GokuStyle.ElbowBend(28),
			RightHip = GokuStyle.AnglesDeg(-28, 0, 8),
			RightKnee = GokuStyle.KneeBend(34),
			LeftHip = GokuStyle.AnglesDeg(28, 0, -8),
			LeftKnee = GokuStyle.KneeBend(32),
		}
		local pRootRot = GokuStyle.AnglesDeg(-14, 24, 0)
		local pWaistRot = GokuStyle.AnglesDeg(-18, 34, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.44) * pRootRot,
			Waist = pWaistRot,
			Neck = GokuStyle.AnglesDeg(26, -48, 0),
			RightShoulder = (pRootRot * pWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0),
			RightElbow = GokuStyle.ElbowBend(0),
			RightWrist = CFrame.identity,
			LeftShoulder = GokuStyle.AnglesDeg(-38, 6, -24),
			LeftElbow = GokuStyle.ElbowBend(56),
			RightHip = GokuStyle.AnglesDeg(42, 0, 8),
			RightKnee = GokuStyle.KneeBend(36),
			LeftHip = GokuStyle.AnglesDeg(-38, 0, -8),
			LeftKnee = GokuStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.34) * GokuStyle.AnglesDeg(-10, 32, 0),
			Waist = GokuStyle.AnglesDeg(-12, 38, 0),
			Neck = GokuStyle.AnglesDeg(18, -54, 0),
			RightShoulder = GokuStyle.AnglesDeg(86, 14, 8),
			RightElbow = GokuStyle.ElbowBend(12),
			RightWrist = CFrame.identity,
			LeftShoulder = GokuStyle.AnglesDeg(-28, 8, -20),
			LeftElbow = GokuStyle.ElbowBend(64),
			RightHip = GokuStyle.AnglesDeg(32, 0, 8),
			RightKnee = GokuStyle.KneeBend(28),
			LeftHip = GokuStyle.AnglesDeg(-28, 0, -8),
			LeftKnee = GokuStyle.KneeBend(20),
		}
		return guard, windup, peak, follow
	end
end

function GokuStyle.GetSkillKeyframes(_j: any, skillId: string, _now: number): (PoseMap, PoseMap, PoseMap)
	if skillId == "Kamehameha" then
		-- Concha firme na cintura direita com joelhos dobrados -> empurrão duplo dos braços -> recuperação relaxada
		local prep: PoseMap = {
			Root = CFrame.new(0, -0.34, 0.14) * GokuStyle.AnglesDeg(-14, -36, -6),
			Waist = GokuStyle.AnglesDeg(-16, -24, -8),
			Neck = GokuStyle.AnglesDeg(18, 52, 6),
			RightShoulder = GokuStyle.AnglesDeg(-22, 26, -12),
			RightElbow = GokuStyle.ElbowBend(104),
			RightWrist = GokuStyle.AnglesDeg(16, 20, -14),
			LeftShoulder = GokuStyle.AnglesDeg(54, -55, 45),
			LeftElbow = GokuStyle.ElbowBend(64),
			LeftWrist = GokuStyle.AnglesDeg(14, -22, 16),
			RightHip = GokuStyle.AnglesDeg(28, 0, 10),
			RightKnee = GokuStyle.KneeBend(52),
			LeftHip = GokuStyle.AnglesDeg(-20, 0, -10),
			LeftKnee = GokuStyle.KneeBend(46),
		}
		local fire: PoseMap = {
			Root = CFrame.new(0, -0.24, -0.26) * GokuStyle.AnglesDeg(-14, 0, 0),
			Waist = GokuStyle.AnglesDeg(-14, 0, 0),
			Neck = GokuStyle.AnglesDeg(20, 0, 0),
			RightShoulder = GokuStyle.AnglesDeg(90, -6, -30),
			RightElbow = GokuStyle.ElbowBend(10),
			RightWrist = GokuStyle.AnglesDeg(-24, 14, -8),
			LeftShoulder = GokuStyle.AnglesDeg(90, 6, 30),
			LeftElbow = GokuStyle.ElbowBend(10),
			LeftWrist = GokuStyle.AnglesDeg(-24, -14, 8),
			RightHip = GokuStyle.AnglesDeg(34, 0, 8),
			RightKnee = GokuStyle.KneeBend(42),
			LeftHip = GokuStyle.AnglesDeg(-28, 0, -8),
			LeftKnee = GokuStyle.KneeBend(28),
		}
		local rec: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.08) * GokuStyle.AnglesDeg(-6, 10, 0),
			Waist = GokuStyle.AnglesDeg(-6, -8, 0),
			Neck = GokuStyle.AnglesDeg(10, 0, 0),
			RightShoulder = GokuStyle.AnglesDeg(42, 4, -8),
			RightElbow = GokuStyle.ElbowBend(42),
			LeftShoulder = GokuStyle.AnglesDeg(42, -4, 8),
			LeftElbow = GokuStyle.ElbowBend(42),
			RightHip = GokuStyle.AnglesDeg(16, 0, 6),
			RightKnee = GokuStyle.KneeBend(24),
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

function GokuStyle.GetMeteorFlurryPose(_j: any, elapsed: number): PoseMap
	-- Velocidade extrema estilo Dragon Ball (~26 golpes/s alternando socos e chutes que quase não se vê a olho nu)
	local beat = elapsed * 26.0
	local phaseIdx = math.floor(beat) % 6
	local jitter = math.sin(elapsed * 78) * 6

	if phaseIdx == 0 then
		return {
			Root = CFrame.new(0, -0.16, -0.22) * GokuStyle.AnglesDeg(-18, -28 + jitter, 0),
			Waist = GokuStyle.AnglesDeg(-14, -32, 0),
			Neck = GokuStyle.AnglesDeg(22, 30, 0),
			LeftShoulder = GokuStyle.AnglesDeg(96, -20, 8),
			LeftElbow = GokuStyle.ElbowBend(4),
			RightShoulder = GokuStyle.AnglesDeg(26, 18, 18),
			RightElbow = GokuStyle.ElbowBend(102),
			RightHip = GokuStyle.AnglesDeg(-24, 0, 8),
			RightKnee = GokuStyle.KneeBend(36),
			LeftHip = GokuStyle.AnglesDeg(32, 0, -8),
			LeftKnee = GokuStyle.KneeBend(26),
		}
	elseif phaseIdx == 1 then
		return {
			Root = CFrame.new(0, -0.16, -0.26) * GokuStyle.AnglesDeg(-20, 28 - jitter, 0),
			Waist = GokuStyle.AnglesDeg(-16, 32, 0),
			Neck = GokuStyle.AnglesDeg(24, -30, 0),
			RightShoulder = GokuStyle.AnglesDeg(98, 18, -8),
			RightElbow = GokuStyle.ElbowBend(4),
			LeftShoulder = GokuStyle.AnglesDeg(24, -18, -18),
			LeftElbow = GokuStyle.ElbowBend(102),
			RightHip = GokuStyle.AnglesDeg(34, 0, 8),
			RightKnee = GokuStyle.KneeBend(26),
			LeftHip = GokuStyle.AnglesDeg(-26, 0, -8),
			LeftKnee = GokuStyle.KneeBend(36),
		}
	elseif phaseIdx == 2 then
		return {
			Root = CFrame.new(0, 0.12, -0.24) * GokuStyle.AnglesDeg(16, 36, -18),
			Waist = GokuStyle.AnglesDeg(10, -24, -10),
			Neck = GokuStyle.AnglesDeg(-14, 12, 16),
			RightShoulder = GokuStyle.AnglesDeg(46, 0, 32),
			RightElbow = GokuStyle.ElbowBend(68),
			LeftShoulder = GokuStyle.AnglesDeg(-24, 0, -32),
			LeftElbow = GokuStyle.ElbowBend(68),
			RightHip = GokuStyle.AnglesDeg(94, 0, 22),
			RightKnee = GokuStyle.KneeBend(6),
			LeftHip = GokuStyle.AnglesDeg(-20, 0, -8),
			LeftKnee = GokuStyle.KneeBend(44),
		}
	elseif phaseIdx == 3 then
		return {
			Root = CFrame.new(0, -0.22, -0.26) * GokuStyle.AnglesDeg(-22, -16, 6),
			Waist = GokuStyle.AnglesDeg(-16, -18, 0),
			Neck = GokuStyle.AnglesDeg(28, 16, 0),
			LeftShoulder = GokuStyle.AnglesDeg(122, -10, 12),
			LeftElbow = GokuStyle.ElbowBend(10),
			RightShoulder = GokuStyle.AnglesDeg(78, 12, -12),
			RightElbow = GokuStyle.ElbowBend(34),
			RightHip = GokuStyle.AnglesDeg(-28, 0, 8),
			RightKnee = GokuStyle.KneeBend(40),
			LeftHip = GokuStyle.AnglesDeg(38, 0, -8),
			LeftKnee = GokuStyle.KneeBend(26),
		}
	elseif phaseIdx == 4 then
		return {
			Root = CFrame.new(0, 0.08, -0.24) * GokuStyle.AnglesDeg(12, -32, 16),
			Waist = GokuStyle.AnglesDeg(10, 24, 10),
			Neck = GokuStyle.AnglesDeg(-12, -12, -14),
			LeftShoulder = GokuStyle.AnglesDeg(46, 0, -32),
			LeftElbow = GokuStyle.ElbowBend(64),
			RightShoulder = GokuStyle.AnglesDeg(-22, 0, 32),
			RightElbow = GokuStyle.ElbowBend(64),
			LeftHip = GokuStyle.AnglesDeg(92, 0, -20),
			LeftKnee = GokuStyle.KneeBend(8),
			RightHip = GokuStyle.AnglesDeg(-18, 0, 8),
			RightKnee = GokuStyle.KneeBend(42),
		}
	else
		return {
			Root = CFrame.new(0, -0.20, -0.28) * GokuStyle.AnglesDeg(-22, 20, -6),
			Waist = GokuStyle.AnglesDeg(-18, 22, 0),
			Neck = GokuStyle.AnglesDeg(28, -20, 0),
			RightShoulder = GokuStyle.AnglesDeg(124, 10, -12),
			RightElbow = GokuStyle.ElbowBend(8),
			LeftShoulder = GokuStyle.AnglesDeg(82, -14, 10),
			LeftElbow = GokuStyle.ElbowBend(28),
			RightHip = GokuStyle.AnglesDeg(38, 0, 8),
			RightKnee = GokuStyle.KneeBend(28),
			LeftHip = GokuStyle.AnglesDeg(-28, 0, -8),
			LeftKnee = GokuStyle.KneeBend(40),
		}
	end
end

-- Voo horizontal esticado no Ataque Kaioken: corpo todo reto alinhado na direção das mãos esticadas,
-- com os olhos/frente da cabeça também apontados para o inimigo.
function GokuStyle.GetKaiokenFlightPose(_j: any, elapsed: number): PoseMap
	local roll = math.sin(elapsed * 22) * 3.5
	return {
		Root = CFrame.new(0, 0.72, 0) * GokuStyle.AnglesDeg(-91, 0, roll),
		Waist = GokuStyle.AnglesDeg(-3, 0, 0),
		Neck = GokuStyle.AnglesDeg(86, 0, -roll * 0.6),
		RightShoulder = GokuStyle.AnglesDeg(179, 0, -3),
		RightElbow = GokuStyle.ElbowBend(2),
		RightWrist = CFrame.identity,
		LeftShoulder = GokuStyle.AnglesDeg(179, 0, 3),
		LeftElbow = GokuStyle.ElbowBend(2),
		LeftWrist = CFrame.identity,
		RightHip = GokuStyle.AnglesDeg(4, 0, 3),
		RightKnee = GokuStyle.KneeBend(2),
		RightAnkle = GokuStyle.AnglesDeg(-30, 0, 0),
		LeftHip = GokuStyle.AnglesDeg(4, 0, -3),
		LeftKnee = GokuStyle.KneeBend(2),
		LeftAnkle = GokuStyle.AnglesDeg(-30, 0, 0),
	}
end

function GokuStyle.GetKaiokenAssaultAttackerPose(_j: any, elapsed: number, totalDuration: number?): PoseMap
	local dur = totalDuration or 2.68
	local t = math.clamp(elapsed / dur, 0, 1)
	local idle = GokuStyle.Idle(_j, elapsed)
	local lerpPose = BrawlerBase.LerpPose or function(a: PoseMap, b: PoseMap, alpha: number): PoseMap
		local out: PoseMap = {}
		for k, v in a do
			out[k] = v:Lerp(b[k] or CFrame.identity, alpha)
		end
		for k, v in b do
			if not out[k] then
				out[k] = CFrame.identity:Lerp(v, alpha)
			end
		end
		return out
	end

	-- Arco fechado contornando o flanco direito do inimigo no ar com a mão direita armada
	local orbitCurve: PoseMap = {
		Root = CFrame.new(0, -0.08, 0) * GokuStyle.AnglesDeg(-34, -18, 22),
		Waist = GokuStyle.AnglesDeg(10, 26, 0),
		Neck = GokuStyle.AnglesDeg(26, -12, -10),
		RightShoulder = GokuStyle.AnglesDeg(-22, -18, 34),
		RightElbow = GokuStyle.ElbowBend(78),
		RightWrist = GokuStyle.AnglesDeg(-32, 0, 0),
		LeftShoulder = GokuStyle.AnglesDeg(48, 20, -24),
		LeftElbow = GokuStyle.ElbowBend(52),
		RightHip = GokuStyle.AnglesDeg(-24, 0, 12),
		RightKnee = GokuStyle.KneeBend(56),
		LeftHip = GokuStyle.AnglesDeg(18, 0, -10),
		LeftKnee = GokuStyle.KneeBend(42),
	}

	-- Impacto brutal de palma aberta nas costas/tronco do inimigo paralisado no ar
	local palmStrike: PoseMap = {
		Root = CFrame.new(0, -0.14, -0.18) * GokuStyle.AnglesDeg(-24, -18, 0),
		Waist = GokuStyle.AnglesDeg(-14, 24, 0),
		Neck = GokuStyle.AnglesDeg(28, -8, 0),
		RightShoulder = GokuStyle.AnglesDeg(92, -6, 6),
		RightElbow = GokuStyle.ElbowBend(4),
		RightWrist = GokuStyle.AnglesDeg(-78, 0, 0),
		LeftShoulder = GokuStyle.AnglesDeg(74, 18, -14),
		LeftElbow = GokuStyle.ElbowBend(36),
		RightHip = GokuStyle.AnglesDeg(32, 0, 14),
		RightKnee = GokuStyle.KneeBend(44),
		LeftHip = GokuStyle.AnglesDeg(-36, 0, -14),
		LeftKnee = GokuStyle.KneeBend(26),
	}

	-- Passagem para baixo do corpo erguendo o tronco com a mão direita e o tornozelo com a esquerda
	local liftScoop: PoseMap = {
		Root = CFrame.new(0, -0.18, 0) * GokuStyle.AnglesDeg(-12, 6, 0),
		Waist = GokuStyle.AnglesDeg(-6, -8, 0),
		Neck = GokuStyle.AnglesDeg(14, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(132, -8, -12),
		RightElbow = GokuStyle.ElbowBend(32),
		RightWrist = GokuStyle.AnglesDeg(-68, 0, 0),
		LeftShoulder = GokuStyle.AnglesDeg(122, 8, 12),
		LeftElbow = GokuStyle.ElbowBend(38),
		RightHip = GokuStyle.AnglesDeg(24, 0, 18),
		RightKnee = GokuStyle.KneeBend(46),
		LeftHip = GokuStyle.AnglesDeg(-18, 0, -18),
		LeftKnee = GokuStyle.KneeBend(38),
	}

	-- Pouso firme com pernas afastadas e joelhos flexionados, sustentando o corpo arqueado acima da cabeça
	local overheadLand: PoseMap = {
		Root = CFrame.new(0, -0.34, 0) * GokuStyle.AnglesDeg(-6, 0, 0),
		Waist = GokuStyle.AnglesDeg(6, 0, 0),
		Neck = GokuStyle.AnglesDeg(-10, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(164, 0, -8),
		RightElbow = GokuStyle.ElbowBend(8),
		RightWrist = GokuStyle.AnglesDeg(-82, 0, 0),
		LeftShoulder = GokuStyle.AnglesDeg(158, 0, 5),
		LeftElbow = GokuStyle.ElbowBend(16),
		LeftWrist = GokuStyle.AnglesDeg(12, 0, -18),
		RightHip = GokuStyle.AnglesDeg(26, 0, 24),
		RightKnee = GokuStyle.KneeBend(42),
		RightAnkle = GokuStyle.AnglesDeg(-16, 0, -14),
		LeftHip = GokuStyle.AnglesDeg(22, 0, -24),
		LeftKnee = GokuStyle.KneeBend(42),
		LeftAnkle = GokuStyle.AnglesDeg(-16, 0, 14),
	}

	-- Descarte/arremesso pesado para a frente no chão após segurar sobre os ombros
	local tossForward: PoseMap = {
		Root = CFrame.new(0, -0.28, -0.18) * GokuStyle.AnglesDeg(-28, 12, 0),
		Waist = GokuStyle.AnglesDeg(-24, 16, 0),
		Neck = GokuStyle.AnglesDeg(32, -14, 0),
		RightShoulder = GokuStyle.AnglesDeg(72, 10, -8),
		RightElbow = GokuStyle.ElbowBend(12),
		LeftShoulder = GokuStyle.AnglesDeg(68, -10, 8),
		LeftElbow = GokuStyle.ElbowBend(12),
		RightHip = GokuStyle.AnglesDeg(38, 0, 18),
		RightKnee = GokuStyle.KneeBend(48),
		LeftHip = GokuStyle.AnglesDeg(-18, 0, -18),
		LeftKnee = GokuStyle.KneeBend(34),
	}

	if t < 0.105 then
		return lerpPose(orbitCurve, orbitCurve, 1)
	elseif t < 0.142 then
		return lerpPose(orbitCurve, palmStrike, GokuStyle.EaseOutQuint((t - 0.105) / 0.037))
	elseif t < 0.298 then
		return palmStrike
	elseif t < 0.390 then
		return lerpPose(palmStrike, liftScoop, GokuStyle.EaseInOutCubic((t - 0.298) / 0.092))
	elseif t < 0.493 then
		return lerpPose(liftScoop, overheadLand, GokuStyle.EaseOutCubic((t - 0.390) / 0.103))
	elseif t < 0.791 then
		-- Leve amortecimento nos joelhos logo no impacto do pouso no solo
		if t < 0.545 then
			local dip = math.sin(((t - 0.493) / 0.052) * math.pi)
			local landed: PoseMap = table.clone(overheadLand)
			landed.Root = CFrame.new(0, -0.34 - dip * 0.12, 0) * GokuStyle.AnglesDeg(-6 - dip * 4, 0, 0)
			landed.RightKnee = GokuStyle.KneeBend(42 + dip * 12)
			landed.LeftKnee = GokuStyle.KneeBend(42 + dip * 12)
			return landed
		end
		return overheadLand
	elseif t < 0.873 then
		return lerpPose(overheadLand, tossForward, GokuStyle.EaseOutQuint((t - 0.791) / 0.082))
	elseif t < 0.925 then
		return tossForward
	else
		return lerpPose(tossForward, idle, GokuStyle.EaseInOutSine(math.clamp((t - 0.925) / 0.075, 0, 1)))
	end
end

function GokuStyle.GetKaiokenAssaultVictimPose(_j: any, elapsed: number, totalDuration: number?): PoseMap
	local dur = totalDuration or 2.68
	local t = math.clamp(elapsed / dur, 0, 1)
	local lerpPose = BrawlerBase.LerpPose or function(a: PoseMap, b: PoseMap, alpha: number): PoseMap
		local out: PoseMap = {}
		for k, v in a do
			out[k] = v:Lerp(b[k] or CFrame.identity, alpha)
		end
		for k, v in b do
			if not out[k] then
				out[k] = CFrame.identity:Lerp(v, alpha)
			end
		end
		return out
	end

	local midAirHover: PoseMap = {
		Root = GokuStyle.AnglesDeg(6, 0, 0),
		Waist = GokuStyle.AnglesDeg(-8, 0, 0),
		Neck = GokuStyle.AnglesDeg(10, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(38, 0, 32),
		RightElbow = GokuStyle.ElbowBend(44),
		LeftShoulder = GokuStyle.AnglesDeg(38, 0, -32),
		LeftElbow = GokuStyle.ElbowBend(44),
		RightHip = GokuStyle.AnglesDeg(22, 0, 10),
		RightKnee = GokuStyle.KneeBend(46),
		LeftHip = GokuStyle.AnglesDeg(-12, 0, -10),
		LeftKnee = GokuStyle.KneeBend(36),
	}

	-- Paralisado no ar arqueado para trás pelo golpe nas costas
	local spineShock: PoseMap = {
		Root = GokuStyle.AnglesDeg(18, 0, 0),
		Waist = GokuStyle.AnglesDeg(26, 0, 0),
		Neck = GokuStyle.AnglesDeg(28, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(32, 0, 48),
		RightElbow = GokuStyle.ElbowBend(26),
		LeftShoulder = GokuStyle.AnglesDeg(32, 0, -48),
		LeftElbow = GokuStyle.ElbowBend(26),
		RightHip = GokuStyle.AnglesDeg(-22, 0, 12),
		RightKnee = GokuStyle.KneeBend(34),
		LeftHip = GokuStyle.AnglesDeg(-26, 0, -12),
		LeftKnee = GokuStyle.KneeBend(42),
	}

	-- Corpo arqueado erguido acima dos ombros/cabeça do Goku (tronco e pernas pendendo para trás/baixo)
	local overheadArched: PoseMap = {
		Root = GokuStyle.AnglesDeg(4, 0, 0),
		Waist = GokuStyle.AnglesDeg(24, 0, 0),
		Neck = GokuStyle.AnglesDeg(24, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(-26, 0, 28),
		RightElbow = GokuStyle.ElbowBend(26),
		LeftShoulder = GokuStyle.AnglesDeg(-26, 0, -28),
		LeftElbow = GokuStyle.ElbowBend(26),
		RightHip = GokuStyle.AnglesDeg(-28, 0, 12),
		RightKnee = GokuStyle.KneeBend(30),
		LeftHip = GokuStyle.AnglesDeg(-22, 0, -8),
		LeftKnee = GokuStyle.KneeBend(22),
	}

	local tossedCurl: PoseMap = {
		Root = GokuStyle.AnglesDeg(-24, 0, 0),
		Waist = GokuStyle.AnglesDeg(-28, 0, 0),
		Neck = GokuStyle.AnglesDeg(-18, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(-22, 0, 32),
		RightElbow = GokuStyle.ElbowBend(34),
		LeftShoulder = GokuStyle.AnglesDeg(-22, 0, -32),
		LeftElbow = GokuStyle.ElbowBend(34),
		RightHip = GokuStyle.AnglesDeg(46, 0, 14),
		RightKnee = GokuStyle.KneeBend(68),
		LeftHip = GokuStyle.AnglesDeg(46, 0, -14),
		LeftKnee = GokuStyle.KneeBend(68),
	}

	if t < 0.142 then
		return midAirHover
	elseif t < 0.172 then
		return lerpPose(midAirHover, spineShock, GokuStyle.EaseOutQuint((t - 0.142) / 0.030))
	elseif t < 0.298 then
		local tremor = math.sin(elapsed * 55) * 1.4
		local frozen: PoseMap = table.clone(spineShock)
		frozen.Waist = GokuStyle.AnglesDeg(26 + tremor, 0, 0)
		frozen.Neck = GokuStyle.AnglesDeg(28 - tremor, 0, 0)
		return frozen
	elseif t < 0.435 then
		return lerpPose(spineShock, overheadArched, GokuStyle.EaseInOutCubic((t - 0.298) / 0.137))
	elseif t < 0.791 then
		return overheadArched
	else
		return lerpPose(overheadArched, tossedCurl, GokuStyle.EaseOutCubic(math.clamp((t - 0.791) / 0.082, 0, 1)))
	end
end

function GokuStyle.GetExhaustedPose(_j: any, elapsed: number): PoseMap
	-- Exaustão após Kaioken: ajoelhado apoiado nas mãos arfando por 3s
	local pant = math.sin(elapsed * 7.5) * 3.5
	return {
		Root = CFrame.new(0, -1.18, 0) * GokuStyle.AnglesDeg(-34, 0, 0),
		Waist = GokuStyle.AnglesDeg(-28 + pant, 0, 0),
		Neck = GokuStyle.AnglesDeg(28 - pant * 0.8, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(78, -8, 12),
		RightElbow = GokuStyle.ElbowBend(24),
		LeftShoulder = GokuStyle.AnglesDeg(78, 8, -12),
		LeftElbow = GokuStyle.ElbowBend(24),
		RightHip = GokuStyle.AnglesDeg(64, 0, 8),
		RightKnee = GokuStyle.KneeBend(115),
		LeftHip = GokuStyle.AnglesDeg(64, 0, -8),
		LeftKnee = GokuStyle.KneeBend(115),
	}
end

function GokuStyle.GetSpeedDodgePose(_j: any, side: string, u: number, style: string?): PoseMap
	-- Esquiva em curtíssima distância (Goku vs Nappa): braços relaxados junto ao tronco, postura calma e desvio por centímetros
	local dirSign = if side == "Left" then -1 else 1
	local p = math.clamp(u, 0, 1)
	local env = if p < 0.24
		then GokuStyle.EaseOutQuint(p / 0.24)
		elseif p < 0.68 then 1
		else (1 - GokuStyle.EaseInOutSine((p - 0.68) / 0.32))

	if style == "RapidPivot" then
		-- Pivô de quadril alternando esquerda/direita em altíssima velocidade colado no alvo
		local wave = math.sin(p * math.pi * 2.0) * (1 - p * 0.22)
		local absW = math.abs(wave)
		return {
			Root = CFrame.new(dirSign * wave * 1.45, -0.22 * absW, 0)
				* GokuStyle.AnglesDeg(-4 * absW, -dirSign * wave * 36, -dirSign * wave * 18),
			Waist = GokuStyle.AnglesDeg(-6 * absW, -dirSign * wave * 28, -dirSign * wave * 12),
			Neck = GokuStyle.AnglesDeg(6 * absW, dirSign * wave * 52, dirSign * wave * 14),
			RightShoulder = GokuStyle.AnglesDeg(8, -10 * wave, 6),
			RightElbow = GokuStyle.ElbowBend(42),
			LeftShoulder = GokuStyle.AnglesDeg(8, 10 * wave, -6),
			LeftElbow = GokuStyle.ElbowBend(42),
			RightHip = GokuStyle.AnglesDeg(18 * wave, 0, 10),
			RightKnee = GokuStyle.KneeBend(26 * absW + 8),
			LeftHip = GokuStyle.AnglesDeg(-18 * wave, 0, -10),
			LeftKnee = GokuStyle.KneeBend(26 * absW + 8),
		}
	elseif style == "FlankSlip" then
		-- Baixa o centro de gravidade e desliza rente à lateral externa do ombro/braço do atacante
		return {
			Root = CFrame.new(dirSign * 0.85 * env, -0.78 * env, -0.32 * env)
				* GokuStyle.AnglesDeg(-14 * env, -dirSign * 44 * env, -dirSign * 22 * env),
			Waist = GokuStyle.AnglesDeg(-12 * env, -dirSign * 26 * env, -dirSign * 14 * env),
			Neck = GokuStyle.AnglesDeg(16 * env, dirSign * 58 * env, dirSign * 16 * env),
			RightShoulder = GokuStyle.AnglesDeg(12, -14 * dirSign, 4),
			RightElbow = GokuStyle.ElbowBend(48),
			LeftShoulder = GokuStyle.AnglesDeg(12, 14 * dirSign, -4),
			LeftElbow = GokuStyle.ElbowBend(48),
			RightHip = GokuStyle.AnglesDeg(42 * env, 0, 12),
			RightKnee = GokuStyle.KneeBend(62 * env),
			LeftHip = GokuStyle.AnglesDeg(-24 * env, 0, -12),
			LeftKnee = GokuStyle.KneeBend(46 * env),
		}
	elseif style == "DuckSlide" then
		-- Abaixamento rápido dobrando o tronco para baixo e deslizando na diagonal sob golpes altos
		return {
			Root = CFrame.new(dirSign * 0.72 * env, -1.32 * env, -0.48 * env)
				* GokuStyle.AnglesDeg(-26 * env, -dirSign * 24 * env, -dirSign * 16 * env),
			Waist = GokuStyle.AnglesDeg(-44 * env, -dirSign * 16 * env, -dirSign * 10 * env),
			Neck = GokuStyle.AnglesDeg(48 * env, dirSign * 28 * env, dirSign * 10 * env),
			RightShoulder = GokuStyle.AnglesDeg(-16 * env, -6, 6),
			RightElbow = GokuStyle.ElbowBend(46),
			LeftShoulder = GokuStyle.AnglesDeg(-16 * env, 6, -6),
			LeftElbow = GokuStyle.ElbowBend(46),
			RightHip = GokuStyle.AnglesDeg(56 * env, 0, 14),
			RightKnee = GokuStyle.KneeBend(84 * env),
			LeftHip = GokuStyle.AnglesDeg(32 * env, 0, -14),
			LeftKnee = GokuStyle.KneeBend(76 * env),
		}
	elseif style == "FluidExit" then
		-- Saída fluida da linha de ataque deixando o inimigo socar o ar vazio
		return {
			Root = CFrame.new(dirSign * 0.90 * env, -0.34 * env, 0.14 * env)
				* GokuStyle.AnglesDeg(-8 * env, -dirSign * 30 * env, -dirSign * 14 * env),
			Waist = GokuStyle.AnglesDeg(-6 * env, -dirSign * 18 * env, -dirSign * 8 * env),
			Neck = GokuStyle.AnglesDeg(10 * env, dirSign * 42 * env, dirSign * 10 * env),
			RightShoulder = GokuStyle.AnglesDeg(4, -4, 7),
			RightElbow = GokuStyle.ElbowBend(26),
			LeftShoulder = GokuStyle.AnglesDeg(4, 4, -7),
			LeftElbow = GokuStyle.ElbowBend(26),
			RightHip = GokuStyle.AnglesDeg(24 * env, 0, 10),
			RightKnee = GokuStyle.KneeBend(36 * env),
			LeftHip = GokuStyle.AnglesDeg(-16 * env, 0, -10),
			LeftKnee = GokuStyle.KneeBend(24 * env),
		}
	end

	-- Padrão ("LeanBack"): inclina tronco e cabeça na diagonal para trás tirando rosto e peito por centímetros
	return {
		Root = CFrame.new(dirSign * 0.52 * env, -0.26 * env, 0.28 * env)
			* GokuStyle.AnglesDeg(12 * env, -dirSign * 14 * env, -dirSign * 12 * env),
		Waist = GokuStyle.AnglesDeg(34 * env, -dirSign * 12 * env, -dirSign * 10 * env),
		Neck = GokuStyle.AnglesDeg(20 * env, dirSign * 22 * env, dirSign * 10 * env),
		RightShoulder = GokuStyle.AnglesDeg(-10 * env, -5, 7 + 4 * env),
		RightElbow = GokuStyle.ElbowBend(32),
		LeftShoulder = GokuStyle.AnglesDeg(-10 * env, 5, -7 - 4 * env),
		LeftElbow = GokuStyle.ElbowBend(32),
		RightHip = GokuStyle.AnglesDeg(24 * env, 0, 8),
		RightKnee = GokuStyle.KneeBend(32 * env),
		LeftHip = GokuStyle.AnglesDeg(-14 * env, 0, -8),
		LeftKnee = GokuStyle.KneeBend(24 * env),
	}
end

function GokuStyle.GetKamehamehaChargePose(_j: any, elapsed: number): PoseMap
	local chargeFrac = math.clamp(elapsed / 3.0, 0, 1)
	local amp = 0.35 + 2.15 * chargeFrac
	local trembleA = math.sin(elapsed * 32) * amp
	local trembleB = math.cos(elapsed * 41) * (amp * 0.72)
	return {
		Root = CFrame.new(0, -0.34, 0.14) * GokuStyle.AnglesDeg(-14 + trembleB * 0.45, -36 + trembleA * 0.25, -6),
		Waist = GokuStyle.AnglesDeg(-16 + trembleA * 0.55, -24 + trembleB * 0.30, -8),
		Neck = GokuStyle.AnglesDeg(18, 52, 6),
		RightShoulder = GokuStyle.AnglesDeg(-22 + trembleA, 26 + trembleB * 0.5, -12),
		RightElbow = GokuStyle.ElbowBend(104 + trembleB * 0.9),
		RightWrist = GokuStyle.AnglesDeg(16, 20, -14),
		LeftShoulder = GokuStyle.AnglesDeg(54 + trembleA * 0.9, -55 - trembleB * 0.5, 45),
		LeftElbow = GokuStyle.ElbowBend(64 - trembleB * 0.9),
		LeftWrist = GokuStyle.AnglesDeg(14, -22, 16),
		RightHip = GokuStyle.AnglesDeg(28, 0, 10),
		RightKnee = GokuStyle.KneeBend(52),
		LeftHip = GokuStyle.AnglesDeg(-20, 0, -10),
		LeftKnee = GokuStyle.KneeBend(46),
	}
end

function GokuStyle.GetKamehamehaFirePose(_j: any, elapsed: number, isAirborne: boolean?): PoseMap
	local beamTremble = math.sin(elapsed * 36) * 1.15
	local shoulderRecoil = math.cos(elapsed * 44) * 1.4
	local air = isAirborne == true
	return {
		Root = CFrame.new(0, if air then -0.18 else -0.24, if air then -0.14 else -0.26)
			* GokuStyle.AnglesDeg((if air then -10 else -14) + beamTremble * 0.45, 0, 0),
		Waist = GokuStyle.AnglesDeg((if air then -10 else -14) + beamTremble * 0.55, 0, 0),
		Neck = GokuStyle.AnglesDeg(if air then 16 else 20, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(90 + shoulderRecoil, -6 + beamTremble * 0.55, -30),
		RightElbow = GokuStyle.ElbowBend(10 + beamTremble * 0.8),
		RightWrist = GokuStyle.AnglesDeg(-24, 14, -8),
		LeftShoulder = GokuStyle.AnglesDeg(90 + shoulderRecoil, 6 - beamTremble * 0.55, 30),
		LeftElbow = GokuStyle.ElbowBend(10 - beamTremble * 0.8),
		LeftWrist = GokuStyle.AnglesDeg(-24, -14, 8),
		RightHip = GokuStyle.AnglesDeg(if air then 46 else 34, 0, 8),
		RightKnee = GokuStyle.KneeBend(if air then 52 else 42),
		LeftHip = GokuStyle.AnglesDeg(if air then -32 else -28, 0, -8),
		LeftKnee = GokuStyle.KneeBend(if air then 44 else 28),
	}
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
