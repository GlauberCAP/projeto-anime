--!strict

-- Pacote de animações R15 próprio do Asta (Black Clover):
-- Postura de espadachim pesado com espadão na mão direita (Danma), guarda larga com a lâmina,
-- corrida inclinada de alta velocidade, 5 cortes de M1 e coreografias de Antimagia.

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))

export type PoseMap = BrawlerBase.PoseMap

local AstaStyle = {}

AstaStyle.AnglesDeg = BrawlerBase.AnglesDeg
AstaStyle.ElbowBend = BrawlerBase.ElbowBend
AstaStyle.KneeBend = BrawlerBase.KneeBend
AstaStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
AstaStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
AstaStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
AstaStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
AstaStyle.Jump = BrawlerBase.Jump
AstaStyle.DoubleJump = BrawlerBase.DoubleJump
AstaStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
AstaStyle.Stunned = BrawlerBase.Stunned
AstaStyle.GuardBroken = BrawlerBase.GuardBroken

local function lerpPose(a: PoseMap, b: PoseMap, t: number): PoseMap
	local keys: { [string]: boolean } = {}
	for k in a do
		keys[k] = true
	end
	for k in b do
		keys[k] = true
	end
	local out: PoseMap = {}
	for k in keys do
		local cfA = a[k] or CFrame.identity
		local cfB = b[k] or CFrame.identity
		out[k] = cfA:Lerp(cfB, t)
	end
	return out
end

function AstaStyle.Idle(_j: any, now: number): PoseMap
	local breath = math.sin(now * 2.2)
	local bob = breath * 0.024
	return {
		Root = CFrame.new(0, -0.08 + bob, 0) * AstaStyle.AnglesDeg(-3, 14, 0),
		Waist = AstaStyle.AnglesDeg(-5 + breath * 1.1, -12, 0),
		Neck = AstaStyle.AnglesDeg(8 - breath * 0.8, 0, 0),
		RightShoulder = AstaStyle.AnglesDeg(-12 + breath * 1.6, -10, 14),
		RightElbow = AstaStyle.ElbowBend(32 + breath * 1.5),
		RightWrist = AstaStyle.AnglesDeg(-22, 8, -14),
		LeftShoulder = AstaStyle.AnglesDeg(18 - breath * 1.4, -10, -10),
		LeftElbow = AstaStyle.ElbowBend(42 + breath * 1.5),
		LeftWrist = AstaStyle.AnglesDeg(0, 8, 0),
		RightHip = AstaStyle.AnglesDeg(-10, 0, 4),
		RightKnee = AstaStyle.KneeBend(14),
		LeftHip = AstaStyle.AnglesDeg(12, 0, -4),
		LeftKnee = AstaStyle.KneeBend(12),
	}
end

function AstaStyle.Walk(_j: any, now: number, speed: number, overridePhase: number?): PoseMap
	local cadence = 6.4 * math.clamp(speed / 16, 0.5, 1.15)
	local phase = if overridePhase ~= nil then overridePhase else (now * cadence)
	local strideSin = math.sin(phase)
	local strideCos = math.cos(phase)
	local armWave = math.sin(phase - 0.25)

	local rightHip = strideSin * 28 + 4
	local leftHip = -strideSin * 28 + 4
	local rightKnee = 10 + math.max(0, strideCos) * 34 + math.max(0, -strideSin) * 14
	local leftKnee = 10 + math.max(0, -strideCos) * 34 + math.max(0, strideSin) * 14
	local bob = (1 - math.cos(phase * 2)) * 0.045 - 0.05

	return {
		Root = CFrame.new(strideCos * 0.025, bob, 0) * AstaStyle.AnglesDeg(-5, strideSin * 5, strideCos * 1.6),
		Waist = AstaStyle.AnglesDeg(-6, -strideSin * 8, -strideCos * 1.6),
		Neck = AstaStyle.AnglesDeg(9, strideSin * 4, 0),
		-- Mantém a Danma apoiada diagonalmente para trás/lado sem encostar no chão
		RightShoulder = AstaStyle.AnglesDeg(-24 - armWave * 10, -12, 16),
		RightElbow = AstaStyle.ElbowBend(34),
		RightWrist = AstaStyle.AnglesDeg(-20, 6, -12),
		LeftShoulder = AstaStyle.AnglesDeg(armWave * 22 + 4, 0, -8),
		LeftElbow = AstaStyle.ElbowBend(24 + math.max(0, armWave) * 20),
		RightHip = AstaStyle.AnglesDeg(rightHip, 0, 2),
		RightKnee = AstaStyle.KneeBend(rightKnee),
		RightAnkle = AstaStyle.AnglesDeg(-strideSin * 12 + math.max(0, strideCos) * 8, 0, 0),
		LeftHip = AstaStyle.AnglesDeg(leftHip, 0, -2),
		LeftKnee = AstaStyle.KneeBend(leftKnee),
		LeftAnkle = AstaStyle.AnglesDeg(strideSin * 12 + math.max(0, -strideCos) * 8, 0, 0),
	}
end

function AstaStyle.Run(_j: any, now: number, speed: number, overridePhase: number?): PoseMap
	-- Corrida característica do Asta bem inclinado para frente arrastando a espada atrás
	local cadence = 14.0 * math.clamp(speed / 24, 0.8, 1.35)
	local phase = if overridePhase ~= nil then overridePhase else (now * cadence)
	local legSin = math.sin(phase)
	local legCos = math.cos(phase)
	local armSin = math.sin(phase - 0.2)
	local bounce = -math.cos(phase * 2) * 0.12 - 0.16

	return {
		Root = CFrame.new(legCos * 0.03, bounce, 0) * AstaStyle.AnglesDeg(-22, legSin * 10, legCos * 2.2),
		Waist = AstaStyle.AnglesDeg(-30, -armSin * 14, -legCos * 2.2),
		Neck = AstaStyle.AnglesDeg(42, armSin * 8, 0),
		RightShoulder = AstaStyle.AnglesDeg(-56 - armSin * 10, -18, 18),
		RightElbow = AstaStyle.ElbowBend(34),
		RightWrist = AstaStyle.AnglesDeg(-18, 6, -10),
		LeftShoulder = AstaStyle.AnglesDeg(armSin * 60 + 38, -8, -8),
		LeftElbow = AstaStyle.ElbowBend(78 + (0.5 + 0.5 * armSin) * 34),
		RightHip = AstaStyle.AnglesDeg(legSin * 50 + 14, 0, 3),
		RightKnee = AstaStyle.KneeBend(20 + math.max(0, legCos) * 56 + math.max(0, -legSin) * 34),
		RightAnkle = AstaStyle.AnglesDeg(-legSin * 18 + math.max(0, legCos) * 14, 0, 0),
		LeftHip = AstaStyle.AnglesDeg(-legSin * 50 + 14, 0, -3),
		LeftKnee = AstaStyle.KneeBend(20 + math.max(0, -legCos) * 56 + math.max(0, legSin) * 34),
		LeftAnkle = AstaStyle.AnglesDeg(legSin * 18 + math.max(0, -legCos) * 14, 0, 0),
	}
end

function AstaStyle.Block(_j: any, now: number?): PoseMap
	-- Ergue a lâmina larga da Danma na diagonal cobrindo o tronco e escora com a mão esquerda
	local t = now or os.clock()
	local breath = math.sin(t * 2.5)
	return {
		Root = CFrame.new(0, -0.22 + breath * 0.015, 0.04) * AstaStyle.AnglesDeg(-6, 12, 0),
		Waist = AstaStyle.AnglesDeg(-8 + breath * 0.9, -12, 0),
		Neck = AstaStyle.AnglesDeg(10 - breath * 0.7, 0, 0),
		RightShoulder = AstaStyle.AnglesDeg(64 + breath * 1.2, 38, -22),
		RightElbow = AstaStyle.ElbowBend(82),
		RightWrist = AstaStyle.AnglesDeg(10, -24, 68),
		LeftShoulder = AstaStyle.AnglesDeg(70 + breath * 1.2, -30, 22),
		LeftElbow = AstaStyle.ElbowBend(96),
		LeftWrist = AstaStyle.AnglesDeg(12, 16, 0),
		RightHip = AstaStyle.AnglesDeg(20, 0, 7),
		RightKnee = AstaStyle.KneeBend(28),
		LeftHip = AstaStyle.AnglesDeg(-16, 0, -7),
		LeftKnee = AstaStyle.KneeBend(24),
	}
end

function AstaStyle.Dash(j: any, direction: string?): PoseMap
	return BrawlerBase.Dash(j, direction)
end

function AstaStyle.GetM1Keyframes(_j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local swordGuard: PoseMap = {
		Root = CFrame.new(0, -0.14, 0) * AstaStyle.AnglesDeg(-6, 18, 0),
		Waist = AstaStyle.AnglesDeg(-8, -14, 0),
		Neck = AstaStyle.AnglesDeg(10, -4, 0),
		RightShoulder = AstaStyle.AnglesDeg(28, 16, 24),
		RightElbow = AstaStyle.ElbowBend(42),
		RightWrist = AstaStyle.AnglesDeg(-28, 6, -24),
		LeftShoulder = AstaStyle.AnglesDeg(32, -16, -12),
		LeftElbow = AstaStyle.ElbowBend(68),
		RightHip = AstaStyle.AnglesDeg(-14, 0, 5),
		RightKnee = AstaStyle.KneeBend(22),
		LeftHip = AstaStyle.AnglesDeg(18, 0, -5),
		LeftKnee = AstaStyle.KneeBend(18),
	}

	if step == 1 then
		-- M1-1: Talho diagonal amplo de cima-direita até baixo-esquerda
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.16, 0.10) * AstaStyle.AnglesDeg(6, -34, 0),
			Waist = AstaStyle.AnglesDeg(12, -28, 0),
			Neck = AstaStyle.AnglesDeg(-4, 46, 0),
			RightShoulder = AstaStyle.AnglesDeg(148, -16, 26),
			RightElbow = AstaStyle.ElbowBend(24),
			RightWrist = AstaStyle.AnglesDeg(18, 0, -24),
			LeftShoulder = AstaStyle.AnglesDeg(38, -22, -18),
			LeftElbow = AstaStyle.ElbowBend(64),
			RightHip = AstaStyle.AnglesDeg(-22, 0, 6),
			RightKnee = AstaStyle.KneeBend(24),
			LeftHip = AstaStyle.AnglesDeg(24, 0, -6),
			LeftKnee = AstaStyle.KneeBend(26),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.34) * AstaStyle.AnglesDeg(-12, 42, 0),
			Waist = AstaStyle.AnglesDeg(-16, 38, 0),
			Neck = AstaStyle.AnglesDeg(22, -56, 0),
			RightShoulder = AstaStyle.AnglesDeg(32, 48, -28),
			RightElbow = AstaStyle.ElbowBend(10),
			RightWrist = AstaStyle.AnglesDeg(-58, -12, -32),
			LeftShoulder = AstaStyle.AnglesDeg(-36, 0, -26),
			LeftElbow = AstaStyle.ElbowBend(44),
			RightHip = AstaStyle.AnglesDeg(36, 0, 8),
			RightKnee = AstaStyle.KneeBend(34),
			LeftHip = AstaStyle.AnglesDeg(-32, 0, -8),
			LeftKnee = AstaStyle.KneeBend(14),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.20) * AstaStyle.AnglesDeg(-8, 30, 0),
			Waist = AstaStyle.AnglesDeg(-10, 26, 0),
			Neck = AstaStyle.AnglesDeg(14, -40, 0),
			RightShoulder = AstaStyle.AnglesDeg(18, 38, -24),
			RightElbow = AstaStyle.ElbowBend(24),
			RightWrist = AstaStyle.AnglesDeg(-46, -8, -24),
			LeftShoulder = AstaStyle.AnglesDeg(-18, 0, -20),
			LeftElbow = AstaStyle.ElbowBend(42),
			RightHip = AstaStyle.AnglesDeg(24, 0, 6),
			RightKnee = AstaStyle.KneeBend(24),
			LeftHip = AstaStyle.AnglesDeg(-22, 0, -6),
			LeftKnee = AstaStyle.KneeBend(16),
		}
		return swordGuard, windup, peak, follow
	elseif step == 2 then
		-- M1-2: Corte diagonal ascendente rasgando da esquerda-baixo para direita-alto
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.24, 0.06) * AstaStyle.AnglesDeg(-10, 44, 0),
			Waist = AstaStyle.AnglesDeg(-14, 34, 0),
			Neck = AstaStyle.AnglesDeg(14, -52, 0),
			RightShoulder = AstaStyle.AnglesDeg(22, 56, -34),
			RightElbow = AstaStyle.ElbowBend(18),
			RightWrist = AstaStyle.AnglesDeg(-52, 0, 140),
			LeftShoulder = AstaStyle.AnglesDeg(-18, 0, -24),
			LeftElbow = AstaStyle.ElbowBend(48),
			RightHip = AstaStyle.AnglesDeg(24, 0, 6),
			RightKnee = AstaStyle.KneeBend(32),
			LeftHip = AstaStyle.AnglesDeg(-18, 0, -6),
			LeftKnee = AstaStyle.KneeBend(24),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.06, -0.32) * AstaStyle.AnglesDeg(4, -36, 0),
			Waist = AstaStyle.AnglesDeg(14, -34, 0),
			Neck = AstaStyle.AnglesDeg(-10, 48, 0),
			RightShoulder = AstaStyle.AnglesDeg(138, -28, 34),
			RightElbow = AstaStyle.ElbowBend(10),
			RightWrist = AstaStyle.AnglesDeg(-20, 0, 155),
			LeftShoulder = AstaStyle.AnglesDeg(-30, 0, -22),
			LeftElbow = AstaStyle.ElbowBend(54),
			RightHip = AstaStyle.AnglesDeg(-24, 0, 8),
			RightKnee = AstaStyle.KneeBend(16),
			LeftHip = AstaStyle.AnglesDeg(34, 0, -8),
			LeftKnee = AstaStyle.KneeBend(32),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.18) * AstaStyle.AnglesDeg(0, -24, 0),
			Waist = AstaStyle.AnglesDeg(10, -24, 0),
			Neck = AstaStyle.AnglesDeg(-4, 34, 0),
			RightShoulder = AstaStyle.AnglesDeg(114, -22, 28),
			RightElbow = AstaStyle.ElbowBend(28),
			RightWrist = AstaStyle.AnglesDeg(-16, 0, 142),
			LeftShoulder = AstaStyle.AnglesDeg(-16, 0, -18),
			LeftElbow = AstaStyle.ElbowBend(46),
			RightHip = AstaStyle.AnglesDeg(-16, 0, 6),
			RightKnee = AstaStyle.KneeBend(18),
			LeftHip = AstaStyle.AnglesDeg(24, 0, -6),
			LeftKnee = AstaStyle.KneeBend(24),
		}
		return swordGuard, windup, peak, follow
	elseif step == 3 then
		-- M1-3: Varredura horizontal ampla (braço e espada alinhados no plano XZ)
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.08) * AstaStyle.AnglesDeg(-8, -44, 0),
			Waist = AstaStyle.AnglesDeg(-8, -36, 0),
			Neck = AstaStyle.AnglesDeg(10, 56, 0),
			RightShoulder = AstaStyle.AnglesDeg(16, -64, 84),
			RightElbow = AstaStyle.ElbowBend(8),
			RightWrist = AstaStyle.AnglesDeg(-84, 0, 0),
			LeftShoulder = AstaStyle.AnglesDeg(36, 26, -24),
			LeftElbow = AstaStyle.ElbowBend(68),
			RightHip = AstaStyle.AnglesDeg(-20, 0, 6),
			RightKnee = AstaStyle.KneeBend(24),
			LeftHip = AstaStyle.AnglesDeg(24, 0, -6),
			LeftKnee = AstaStyle.KneeBend(26),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.34) * AstaStyle.AnglesDeg(-10, 52, 0),
			Waist = AstaStyle.AnglesDeg(-12, 46, 0),
			Neck = AstaStyle.AnglesDeg(16, -68, 0),
			RightShoulder = AstaStyle.AnglesDeg(22, 68, 72),
			RightElbow = AstaStyle.ElbowBend(6),
			RightWrist = AstaStyle.AnglesDeg(-82, 0, 0),
			LeftShoulder = AstaStyle.AnglesDeg(-36, 0, -26),
			LeftElbow = AstaStyle.ElbowBend(46),
			RightHip = AstaStyle.AnglesDeg(36, 0, 8),
			RightKnee = AstaStyle.KneeBend(34),
			LeftHip = AstaStyle.AnglesDeg(-34, 0, -8),
			LeftKnee = AstaStyle.KneeBend(14),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.20) * AstaStyle.AnglesDeg(-8, 36, 0),
			Waist = AstaStyle.AnglesDeg(-10, 32, 0),
			Neck = AstaStyle.AnglesDeg(12, -48, 0),
			RightShoulder = AstaStyle.AnglesDeg(20, 50, 58),
			RightElbow = AstaStyle.ElbowBend(22),
			RightWrist = AstaStyle.AnglesDeg(-72, 0, 0),
			LeftShoulder = AstaStyle.AnglesDeg(-20, 0, -20),
			LeftElbow = AstaStyle.ElbowBend(42),
			RightHip = AstaStyle.AnglesDeg(24, 0, 6),
			RightKnee = AstaStyle.KneeBend(24),
			LeftHip = AstaStyle.AnglesDeg(-22, 0, -6),
			LeftKnee = AstaStyle.KneeBend(16),
		}
		return swordGuard, windup, peak, follow
	elseif step == 4 then
		-- M1-4: Giro corporal 360° com corte horizontal reverso pesado
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.20, 0.08) * AstaStyle.AnglesDeg(-10, 50, 0),
			Waist = AstaStyle.AnglesDeg(-10, 38, 0),
			Neck = AstaStyle.AnglesDeg(14, -62, 0),
			RightShoulder = AstaStyle.AnglesDeg(24, 58, 74),
			RightElbow = AstaStyle.ElbowBend(10),
			RightWrist = AstaStyle.AnglesDeg(-82, 0, 180),
			LeftShoulder = AstaStyle.AnglesDeg(30, -22, 26),
			LeftElbow = AstaStyle.ElbowBend(64),
			RightHip = AstaStyle.AnglesDeg(26, 0, 8),
			RightKnee = AstaStyle.KneeBend(30),
			LeftHip = AstaStyle.AnglesDeg(-18, 0, -8),
			LeftKnee = AstaStyle.KneeBend(22),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.32) * AstaStyle.AnglesDeg(-10, -310, 0),
			Waist = AstaStyle.AnglesDeg(-10, -38, 0),
			Neck = AstaStyle.AnglesDeg(14, 56, 0),
			RightShoulder = AstaStyle.AnglesDeg(20, -48, 84),
			RightElbow = AstaStyle.ElbowBend(6),
			RightWrist = AstaStyle.AnglesDeg(-84, 0, 180),
			LeftShoulder = AstaStyle.AnglesDeg(46, 36, -24),
			LeftElbow = AstaStyle.ElbowBend(38),
			RightHip = AstaStyle.AnglesDeg(-26, 0, 8),
			RightKnee = AstaStyle.KneeBend(18),
			LeftHip = AstaStyle.AnglesDeg(34, 0, -8),
			LeftKnee = AstaStyle.KneeBend(34),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.20) * AstaStyle.AnglesDeg(-8, -334, 0),
			Waist = AstaStyle.AnglesDeg(-8, -24, 0),
			Neck = AstaStyle.AnglesDeg(12, 36, 0),
			RightShoulder = AstaStyle.AnglesDeg(18, -30, 62),
			RightElbow = AstaStyle.ElbowBend(24),
			RightWrist = AstaStyle.AnglesDeg(-72, 0, 170),
			LeftShoulder = AstaStyle.AnglesDeg(24, 18, -18),
			LeftElbow = AstaStyle.ElbowBend(46),
			RightHip = AstaStyle.AnglesDeg(-18, 0, 6),
			RightKnee = AstaStyle.KneeBend(20),
			LeftHip = AstaStyle.AnglesDeg(24, 0, -6),
			LeftKnee = AstaStyle.KneeBend(24),
		}
		return swordGuard, windup, peak, follow
	else
		-- M1-5 (Finalizador): Salto erguendo a Danma com as duas mãos e esmagamento vertical cravando no solo
		local windup: PoseMap = {
			Root = CFrame.new(0, 0.52, 0.14) * AstaStyle.AnglesDeg(18, 0, 0),
			Waist = AstaStyle.AnglesDeg(24, 0, 0),
			Neck = AstaStyle.AnglesDeg(-14, 0, 0),
			RightShoulder = AstaStyle.AnglesDeg(172, 12, -16),
			RightElbow = AstaStyle.ElbowBend(18),
			RightWrist = AstaStyle.AnglesDeg(22, 0, 0),
			LeftShoulder = AstaStyle.AnglesDeg(166, -18, 18),
			LeftElbow = AstaStyle.ElbowBend(30),
			RightHip = AstaStyle.AnglesDeg(-26, 0, 6),
			RightKnee = AstaStyle.KneeBend(46),
			LeftHip = AstaStyle.AnglesDeg(24, 0, -6),
			LeftKnee = AstaStyle.KneeBend(38),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.36, -0.52) * AstaStyle.AnglesDeg(-34, 8, 0),
			Waist = AstaStyle.AnglesDeg(-36, 6, 0),
			Neck = AstaStyle.AnglesDeg(44, -8, 0),
			RightShoulder = AstaStyle.AnglesDeg(22, 12, 4),
			RightElbow = AstaStyle.ElbowBend(6),
			RightWrist = AstaStyle.AnglesDeg(-68, 0, 0),
			LeftShoulder = AstaStyle.AnglesDeg(32, -20, -14),
			LeftElbow = AstaStyle.ElbowBend(34),
			RightHip = AstaStyle.AnglesDeg(54, 0, 8),
			RightKnee = AstaStyle.KneeBend(60),
			LeftHip = AstaStyle.AnglesDeg(-44, 0, -8),
			LeftKnee = AstaStyle.KneeBend(22),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.26, -0.34) * AstaStyle.AnglesDeg(-22, 6, 0),
			Waist = AstaStyle.AnglesDeg(-24, 4, 0),
			Neck = AstaStyle.AnglesDeg(32, -6, 0),
			RightShoulder = AstaStyle.AnglesDeg(18, 10, 8),
			RightElbow = AstaStyle.ElbowBend(18),
			RightWrist = AstaStyle.AnglesDeg(-54, 0, -6),
			LeftShoulder = AstaStyle.AnglesDeg(24, -14, -10),
			LeftElbow = AstaStyle.ElbowBend(42),
			RightHip = AstaStyle.AnglesDeg(40, 0, 6),
			RightKnee = AstaStyle.KneeBend(46),
			LeftHip = AstaStyle.AnglesDeg(-34, 0, -6),
			LeftKnee = AstaStyle.KneeBend(20),
		}
		return swordGuard, windup, peak, follow
	end
end

function AstaStyle.GetSkillKeyframes(_j: any, skillId: string, _now: number): (PoseMap, PoseMap, PoseMap)
	if skillId == "BlackSlash" then
		local prep: PoseMap = {
			Root = CFrame.new(0, -0.20, 0.14) * AstaStyle.AnglesDeg(-10, -42, 0),
			Waist = AstaStyle.AnglesDeg(-10, -34, 0),
			Neck = AstaStyle.AnglesDeg(18, 56, 0),
			RightShoulder = AstaStyle.AnglesDeg(86, -58, 62),
			RightElbow = AstaStyle.ElbowBend(24),
			RightWrist = AstaStyle.AnglesDeg(0, 0, -82),
			LeftShoulder = AstaStyle.AnglesDeg(34, 24, -16),
			LeftElbow = AstaStyle.ElbowBend(68),
			RightHip = AstaStyle.AnglesDeg(-22, 0, 8),
			RightKnee = AstaStyle.KneeBend(30),
			LeftHip = AstaStyle.AnglesDeg(28, 0, -8),
			LeftKnee = AstaStyle.KneeBend(32),
		}
		local cleave: PoseMap = {
			Root = CFrame.new(0, -0.18, -0.34) * AstaStyle.AnglesDeg(-14, 42, 0),
			Waist = AstaStyle.AnglesDeg(-18, 40, 0),
			Neck = AstaStyle.AnglesDeg(22, -62, 0),
			RightShoulder = AstaStyle.AnglesDeg(88, 56, -24),
			RightElbow = AstaStyle.ElbowBend(10),
			RightWrist = AstaStyle.AnglesDeg(0, -14, -84),
			LeftShoulder = AstaStyle.AnglesDeg(-40, 0, -24),
			LeftElbow = AstaStyle.ElbowBend(46),
			RightHip = AstaStyle.AnglesDeg(40, 0, 8),
			RightKnee = AstaStyle.KneeBend(36),
			LeftHip = AstaStyle.AnglesDeg(-38, 0, -8),
			LeftKnee = AstaStyle.KneeBend(14),
		}
		local recovery: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.14) * AstaStyle.AnglesDeg(-6, 20, 0),
			Waist = AstaStyle.AnglesDeg(-8, 18, 0),
			Neck = AstaStyle.AnglesDeg(12, -26, 0),
			RightShoulder = AstaStyle.AnglesDeg(44, 28, -16),
			RightElbow = AstaStyle.ElbowBend(38),
			RightWrist = AstaStyle.AnglesDeg(-12, 0, -34),
			LeftShoulder = AstaStyle.AnglesDeg(12, -12, -12),
			LeftElbow = AstaStyle.ElbowBend(46),
			RightHip = AstaStyle.AnglesDeg(16, 0, 5),
			RightKnee = AstaStyle.KneeBend(22),
			LeftHip = AstaStyle.AnglesDeg(-12, 0, -5),
			LeftKnee = AstaStyle.KneeBend(18),
		}
		return prep, cleave, recovery
	elseif skillId == "AntiMagicDeflect" then
		-- Segura a Danma horizontalmente à frente do corpo com as duas mãos (postura de deflexão)
		local prep: PoseMap = {
			Root = CFrame.new(0, -0.14, 0) * AstaStyle.AnglesDeg(-6, -12, 0),
			Waist = AstaStyle.AnglesDeg(-8, -10, 0),
			Neck = AstaStyle.AnglesDeg(12, 12, 0),
			RightShoulder = AstaStyle.AnglesDeg(78, 34, -26),
			RightElbow = AstaStyle.ElbowBend(44),
			RightWrist = AstaStyle.AnglesDeg(-18, -14, 62),
			LeftShoulder = AstaStyle.AnglesDeg(74, -38, 28),
			LeftElbow = AstaStyle.ElbowBend(48),
			LeftWrist = AstaStyle.AnglesDeg(0, 12, -20),
			RightHip = AstaStyle.AnglesDeg(22, 0, 7),
			RightKnee = AstaStyle.KneeBend(30),
			LeftHip = AstaStyle.AnglesDeg(-18, 0, -7),
			LeftKnee = AstaStyle.KneeBend(24),
		}
		local hold: PoseMap = {
			Root = CFrame.new(0, -0.20, -0.06) * AstaStyle.AnglesDeg(-10, -14, 0),
			Waist = AstaStyle.AnglesDeg(-10, -10, 0),
			Neck = AstaStyle.AnglesDeg(16, 16, 0),
			RightShoulder = AstaStyle.AnglesDeg(86, 40, -28),
			RightElbow = AstaStyle.ElbowBend(38),
			RightWrist = AstaStyle.AnglesDeg(-16, -18, 72),
			LeftShoulder = AstaStyle.AnglesDeg(82, -44, 28),
			LeftElbow = AstaStyle.ElbowBend(42),
			LeftWrist = AstaStyle.AnglesDeg(0, 16, -24),
			RightHip = AstaStyle.AnglesDeg(26, 0, 8),
			RightKnee = AstaStyle.KneeBend(36),
			LeftHip = AstaStyle.AnglesDeg(-22, 0, -8),
			LeftKnee = AstaStyle.KneeBend(28),
		}
		local idle = AstaStyle.Idle(_j, _now)
		return prep, hold, idle
	end

	-- Fallback para preparo genérico com espada
	local idle = AstaStyle.Idle(_j, os.clock())
	return idle, idle, idle
end

function AstaStyle.GetBlackHurricanePose(_j: any, elapsed: number, duration: number): PoseMap
	local spinEnd = math.max(0.45, duration - 0.18)
	local idle = AstaStyle.Idle(_j, elapsed)
	if elapsed < 0.16 then
		local t = AstaStyle.EaseOutCubic(elapsed / 0.16)
		local wind: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.06) * AstaStyle.AnglesDeg(-6, -34, 0),
			Waist = AstaStyle.AnglesDeg(-6, -24, 0),
			Neck = AstaStyle.AnglesDeg(10, 36, 0),
			RightShoulder = AstaStyle.AnglesDeg(0, -26, 84),
			RightElbow = AstaStyle.ElbowBend(10),
			RightWrist = AstaStyle.AnglesDeg(-86, 0, 0),
			LeftShoulder = AstaStyle.AnglesDeg(44, 24, -40),
			LeftElbow = AstaStyle.ElbowBend(68),
			RightHip = AstaStyle.AnglesDeg(-14, 0, 8),
			RightKnee = AstaStyle.KneeBend(24),
			LeftHip = AstaStyle.AnglesDeg(18, 0, -8),
			LeftKnee = AstaStyle.KneeBend(24),
		}
		return lerpPose(idle, wind, t)
	elseif elapsed < spinEnd then
		local spinTime = elapsed - 0.16
		local yawDeg = spinTime * 1360
		return {
			-- Braço estendido a ~90° para a direita + punho alinhando a Danma (-Z) ao eixo do braço: espada 100% na horizontal
			Root = CFrame.new(0, -0.14, 0) * AstaStyle.AnglesDeg(-4, yawDeg, 0),
			Waist = AstaStyle.AnglesDeg(-4, 10, 0),
			Neck = AstaStyle.AnglesDeg(6, 0, 0),
			RightShoulder = AstaStyle.AnglesDeg(0, 6, 88),
			RightElbow = AstaStyle.ElbowBend(4),
			RightWrist = AstaStyle.AnglesDeg(-88, 0, 0),
			LeftShoulder = AstaStyle.AnglesDeg(34, 24, -44),
			LeftElbow = AstaStyle.ElbowBend(70),
			RightHip = AstaStyle.AnglesDeg(14, 0, 12),
			RightKnee = AstaStyle.KneeBend(26),
			LeftHip = AstaStyle.AnglesDeg(-14, 0, -12),
			LeftKnee = AstaStyle.KneeBend(26),
		}
	else
		local u = math.clamp((elapsed - spinEnd) / math.max(0.01, duration - spinEnd), 0, 1)
		local exitPose: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.10) * AstaStyle.AnglesDeg(-8, 28, 0),
			Waist = AstaStyle.AnglesDeg(-8, 22, 0),
			Neck = AstaStyle.AnglesDeg(12, -30, 0),
			RightShoulder = AstaStyle.AnglesDeg(42, 34, 42),
			RightElbow = AstaStyle.ElbowBend(22),
			RightWrist = AstaStyle.AnglesDeg(-64, 0, -18),
			LeftShoulder = AstaStyle.AnglesDeg(18, -14, -16),
			LeftElbow = AstaStyle.ElbowBend(44),
			RightHip = AstaStyle.AnglesDeg(22, 0, 6),
			RightKnee = AstaStyle.KneeBend(26),
			LeftHip = AstaStyle.AnglesDeg(-18, 0, -6),
			LeftKnee = AstaStyle.KneeBend(20),
		}
		return lerpPose(exitPose, idle, AstaStyle.EaseInOutSine(u))
	end
end

function AstaStyle.GetBlackMeteoriteDashPose(_j: any, elapsed: number): PoseMap
	-- Avanço aerodinâmico horizontal estilo míssil negro com a espada perfurando à frente
	local roll = math.sin(elapsed * 24) * 6
	return {
		Root = CFrame.new(0, -0.08, -0.25) * AstaStyle.AnglesDeg(-58, 0, roll),
		Waist = AstaStyle.AnglesDeg(-18, 0, 0),
		Neck = AstaStyle.AnglesDeg(66, 0, 0),
		RightShoulder = AstaStyle.AnglesDeg(162, 0, 6),
		RightElbow = AstaStyle.ElbowBend(6),
		RightWrist = AstaStyle.AnglesDeg(16, 0, 0),
		LeftShoulder = AstaStyle.AnglesDeg(-34, 0, -24),
		LeftElbow = AstaStyle.ElbowBend(32),
		RightHip = AstaStyle.AnglesDeg(-26, 0, 6),
		RightKnee = AstaStyle.KneeBend(34),
		LeftHip = AstaStyle.AnglesDeg(-18, 0, -6),
		LeftKnee = AstaStyle.KneeBend(18),
	}
end

function AstaStyle.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	if skillId == "BlackMeteorite" then
		return {
			Root = CFrame.new(0, -0.26, -0.34) * AstaStyle.AnglesDeg(-20, 28, 0),
			Waist = AstaStyle.AnglesDeg(-22, 32, 0),
			Neck = AstaStyle.AnglesDeg(32, -46, 0),
			RightShoulder = AstaStyle.AnglesDeg(78, 46, -28),
			RightElbow = AstaStyle.ElbowBend(12),
			RightWrist = AstaStyle.AnglesDeg(-6, -12, -56),
			LeftShoulder = AstaStyle.AnglesDeg(-36, 0, -24),
			LeftElbow = AstaStyle.ElbowBend(44),
			RightHip = AstaStyle.AnglesDeg(42, 0, 8),
			RightKnee = AstaStyle.KneeBend(44),
			LeftHip = AstaStyle.AnglesDeg(-36, 0, -8),
			LeftKnee = AstaStyle.KneeBend(16),
		}
	end
	return AstaStyle.Idle(_j, os.clock())
end

function AstaStyle.GetBlackDividerAttackerPose(_j: any, elapsed: number): PoseMap
	local idle = AstaStyle.Idle(_j, elapsed)
	local catchPose: PoseMap = {
		Root = CFrame.new(0, -0.22, -0.18) * AstaStyle.AnglesDeg(-14, 24, 0),
		Waist = AstaStyle.AnglesDeg(-14, 22, 0),
		Neck = AstaStyle.AnglesDeg(20, -32, 0),
		RightShoulder = AstaStyle.AnglesDeg(42, 38, -32),
		RightElbow = AstaStyle.ElbowBend(24),
		RightWrist = AstaStyle.AnglesDeg(-10, -8, -42),
		LeftShoulder = AstaStyle.AnglesDeg(-16, 0, -18),
		LeftElbow = AstaStyle.ElbowBend(44),
		RightHip = AstaStyle.AnglesDeg(28, 0, 6),
		RightKnee = AstaStyle.KneeBend(34),
		LeftHip = AstaStyle.AnglesDeg(-24, 0, -6),
		LeftKnee = AstaStyle.KneeBend(18),
	}
	local launchSlash: PoseMap = {
		Root = CFrame.new(0, -0.06, -0.22) * AstaStyle.AnglesDeg(8, -24, 0),
		Waist = AstaStyle.AnglesDeg(14, -26, 0),
		Neck = AstaStyle.AnglesDeg(-14, 34, 0),
		RightShoulder = AstaStyle.AnglesDeg(138, -20, 20),
		RightElbow = AstaStyle.ElbowBend(12),
		RightWrist = AstaStyle.AnglesDeg(12, 8, 22),
		LeftShoulder = AstaStyle.AnglesDeg(-22, 0, -22),
		LeftElbow = AstaStyle.ElbowBend(48),
		RightHip = AstaStyle.AnglesDeg(-20, 0, 8),
		RightKnee = AstaStyle.KneeBend(16),
		LeftHip = AstaStyle.AnglesDeg(26, 0, -8),
		LeftKnee = AstaStyle.KneeBend(28),
	}
	local highCharge: PoseMap = {
		Root = CFrame.new(0, 0.34, 0.14) * AstaStyle.AnglesDeg(18, 0, 0),
		Waist = AstaStyle.AnglesDeg(26, 0, 0),
		Neck = AstaStyle.AnglesDeg(-18, 0, 0),
		RightShoulder = AstaStyle.AnglesDeg(168, 12, -18),
		RightElbow = AstaStyle.ElbowBend(18),
		RightWrist = AstaStyle.AnglesDeg(18, 0, 0),
		LeftShoulder = AstaStyle.AnglesDeg(160, -20, 20),
		LeftElbow = AstaStyle.ElbowBend(30),
		RightHip = AstaStyle.AnglesDeg(-26, 0, 7),
		RightKnee = AstaStyle.KneeBend(46),
		LeftHip = AstaStyle.AnglesDeg(24, 0, -7),
		LeftKnee = AstaStyle.KneeBend(42),
	}
	local dividerSlam: PoseMap = {
		Root = CFrame.new(0, -0.38, -0.48) * AstaStyle.AnglesDeg(-32, 0, 0),
		Waist = AstaStyle.AnglesDeg(-36, 0, 0),
		Neck = AstaStyle.AnglesDeg(46, 0, 0),
		RightShoulder = AstaStyle.AnglesDeg(24, 10, 4),
		RightElbow = AstaStyle.ElbowBend(8),
		RightWrist = AstaStyle.AnglesDeg(-20, 0, 0),
		LeftShoulder = AstaStyle.AnglesDeg(34, -18, -12),
		LeftElbow = AstaStyle.ElbowBend(34),
		RightHip = AstaStyle.AnglesDeg(54, 0, 8),
		RightKnee = AstaStyle.KneeBend(62),
		LeftHip = AstaStyle.AnglesDeg(-44, 0, -8),
		LeftKnee = AstaStyle.KneeBend(20),
	}

	if elapsed < 0.16 then
		return lerpPose(idle, catchPose, AstaStyle.EaseOutCubic(elapsed / 0.16))
	elseif elapsed < 0.48 then
		return lerpPose(catchPose, launchSlash, AstaStyle.EaseOutCubic((elapsed - 0.16) / 0.32))
	elseif elapsed < 1.08 then
		return lerpPose(launchSlash, highCharge, AstaStyle.EaseInOutCubic((elapsed - 0.48) / 0.60))
	elseif elapsed < 1.32 then
		return lerpPose(highCharge, dividerSlam, AstaStyle.EaseOutQuint((elapsed - 1.08) / 0.24))
	elseif elapsed < 1.56 then
		return dividerSlam
	else
		return lerpPose(dividerSlam, idle, AstaStyle.EaseInOutSine(math.clamp((elapsed - 1.56) / 0.28, 0, 1)))
	end
end

function AstaStyle.GetBlackDividerVictimPose(_j: any, elapsed: number): PoseMap
	local shockPose: PoseMap = {
		Root = AstaStyle.AnglesDeg(12, 0, 0),
		Waist = AstaStyle.AnglesDeg(16, 0, 0),
		Neck = AstaStyle.AnglesDeg(22, 0, 0),
		RightShoulder = AstaStyle.AnglesDeg(28, 0, 44),
		RightElbow = AstaStyle.ElbowBend(46),
		LeftShoulder = AstaStyle.AnglesDeg(28, 0, -44),
		LeftElbow = AstaStyle.ElbowBend(46),
		RightHip = AstaStyle.AnglesDeg(24, 0, 8),
		RightKnee = AstaStyle.KneeBend(38),
		LeftHip = AstaStyle.AnglesDeg(-12, 0, -8),
		LeftKnee = AstaStyle.KneeBend(24),
	}
	local crushedPose: PoseMap = {
		Root = AstaStyle.AnglesDeg(-22, 0, 0),
		Waist = AstaStyle.AnglesDeg(-34, 0, 0),
		Neck = AstaStyle.AnglesDeg(34, 0, 0),
		RightShoulder = AstaStyle.AnglesDeg(-24, 0, 56),
		RightElbow = AstaStyle.ElbowBend(28),
		LeftShoulder = AstaStyle.AnglesDeg(-24, 0, -56),
		LeftElbow = AstaStyle.ElbowBend(28),
		RightHip = AstaStyle.AnglesDeg(34, 0, 12),
		RightKnee = AstaStyle.KneeBend(60),
		LeftHip = AstaStyle.AnglesDeg(30, 0, -12),
		LeftKnee = AstaStyle.KneeBend(54),
	}

	if elapsed < 1.10 then
		return shockPose
	elseif elapsed < 1.32 then
		return lerpPose(shockPose, crushedPose, AstaStyle.EaseOutCubic((elapsed - 1.10) / 0.22))
	else
		return crushedPose
	end
end

return AstaStyle
