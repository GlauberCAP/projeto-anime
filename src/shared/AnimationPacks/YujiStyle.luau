--!strict

-- Pacote de animações R15 próprio do Yuji Itadori (estilo Taido / Karate / Parkour).
-- Reaproveita funções de easing e poses compartilhadas do BrawlerBase.

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))

export type PoseMap = BrawlerBase.PoseMap

local YujiStyle = {}

-- Reexporta helpers e poses utilitárias compartilhadas
YujiStyle.AnglesDeg = BrawlerBase.AnglesDeg
YujiStyle.ElbowBend = BrawlerBase.ElbowBend
YujiStyle.KneeBend = BrawlerBase.KneeBend
YujiStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
YujiStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
YujiStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
YujiStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
YujiStyle.Jump = BrawlerBase.Jump
YujiStyle.DoubleJump = BrawlerBase.DoubleJump
YujiStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
YujiStyle.Stunned = BrawlerBase.Stunned
YujiStyle.GuardBroken = BrawlerBase.GuardBroken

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

function YujiStyle.Idle(_j: any, now: number): PoseMap
	-- Postura ágil de artista marcial (base solta e alinhada, punhos prontos na altura da cintura)
	local breath = math.sin(now * 2.4)
	local bob = breath * 0.025
	return {
		Root = CFrame.new(0, -0.06 + bob, 0) * YujiStyle.AnglesDeg(-2, 10, 0),
		Waist = YujiStyle.AnglesDeg(-4 + breath * 1.1, -10, 0),
		Neck = YujiStyle.AnglesDeg(6 - breath * 0.8, 0, 0),
		RightShoulder = YujiStyle.AnglesDeg(16 + breath * 1.5, 6, -6),
		RightElbow = YujiStyle.ElbowBend(42 + breath * 2.0),
		RightWrist = YujiStyle.AnglesDeg(0, 8, 0),
		LeftShoulder = YujiStyle.AnglesDeg(22 - breath * 1.5, -6, 6),
		LeftElbow = YujiStyle.ElbowBend(50 + breath * 2.0),
		LeftWrist = YujiStyle.AnglesDeg(0, -8, 0),
		RightHip = YujiStyle.AnglesDeg(-6, 0, 3),
		RightKnee = YujiStyle.KneeBend(10),
		LeftHip = YujiStyle.AnglesDeg(8, 0, -3),
		LeftKnee = YujiStyle.KneeBend(10),
	}
end

function YujiStyle.Walk(_j: any, now: number, speed: number): PoseMap
	local cadence = 6.8 * math.clamp(speed / 16, 0.5, 1.15)
	local phase = now * cadence
	local strideSin = math.sin(phase)
	local strideCos = math.cos(phase)
	local armWave = math.sin(phase - 0.22)

	local rightHip = strideSin * 30 + 4
	local leftHip = -strideSin * 30 + 4
	local rightKnee = 10 + math.max(0, strideCos) * 36 + math.max(0, -strideSin) * 14
	local leftKnee = 10 + math.max(0, -strideCos) * 36 + math.max(0, strideSin) * 14

	local hipYaw = strideSin * 6
	local waistYaw = -strideSin * 10
	local bob = (1 - math.cos(phase * 2)) * 0.05 - 0.04

	return {
		Root = CFrame.new(0, bob, 0) * YujiStyle.AnglesDeg(-5, hipYaw, 0),
		Waist = YujiStyle.AnglesDeg(-5, waistYaw, 0),
		Neck = YujiStyle.AnglesDeg(8, -waistYaw * 0.5, 0),
		RightShoulder = YujiStyle.AnglesDeg(-armWave * 22 + 6, 4, 4),
		RightElbow = YujiStyle.ElbowBend(28 + math.max(0, -armWave) * 24),
		RightWrist = YujiStyle.AnglesDeg(0, 8, 0),
		LeftShoulder = YujiStyle.AnglesDeg(armWave * 22 + 6, -4, -4),
		LeftElbow = YujiStyle.ElbowBend(28 + math.max(0, armWave) * 24),
		LeftWrist = YujiStyle.AnglesDeg(0, -8, 0),
		RightHip = YujiStyle.AnglesDeg(rightHip, 0, 2),
		RightKnee = YujiStyle.KneeBend(rightKnee),
		RightAnkle = YujiStyle.AnglesDeg(-strideSin * 12, 0, 0),
		LeftHip = YujiStyle.AnglesDeg(leftHip, 0, -2),
		LeftKnee = YujiStyle.KneeBend(leftKnee),
		LeftAnkle = YujiStyle.AnglesDeg(strideSin * 12, 0, 0),
	}
end

function YujiStyle.Run(_j: any, now: number, speed: number): PoseMap
	-- Corrida explosiva estilo parkour/velocista com grande amplitude de joelhos
	local cadence = 14.5 * math.clamp(speed / 24, 0.8, 1.35)
	local phase = now * cadence
	local legSin = math.sin(phase)
	local legCos = math.cos(phase)
	local armSin = math.sin(phase - 0.16)

	local rightHip = legSin * 54 + 14
	local leftHip = -legSin * 54 + 14
	local rightKnee = 20 + math.max(0, legCos) * 60 + math.max(0, -legSin) * 36
	local leftKnee = 20 + math.max(0, -legCos) * 60 + math.max(0, legSin) * 36

	local rightShoulder = -armSin * 64 + 34
	local leftShoulder = armSin * 64 + 34
	local rightElbow = 80 + (0.5 - 0.5 * armSin) * 32
	local leftElbow = 80 + (0.5 + 0.5 * armSin) * 32

	local hipYaw = legSin * 11
	local waistYaw = -armSin * 17
	local bounce = -math.cos(phase * 2) * 0.13 - 0.14

	return {
		Root = CFrame.new(0, bounce, 0) * YujiStyle.AnglesDeg(-18, hipYaw, 0),
		Waist = YujiStyle.AnglesDeg(-26, waistYaw, 0),
		Neck = YujiStyle.AnglesDeg(38, -waistYaw * 0.6, 0),
		RightShoulder = YujiStyle.AnglesDeg(rightShoulder, 10, 4),
		RightElbow = YujiStyle.ElbowBend(rightElbow),
		RightWrist = YujiStyle.AnglesDeg(6, 10, 0),
		LeftShoulder = YujiStyle.AnglesDeg(leftShoulder, -10, -4),
		LeftElbow = YujiStyle.ElbowBend(leftElbow),
		LeftWrist = YujiStyle.AnglesDeg(6, -10, 0),
		RightHip = YujiStyle.AnglesDeg(rightHip, 0, 2),
		RightKnee = YujiStyle.KneeBend(rightKnee),
		RightAnkle = YujiStyle.AnglesDeg(-legSin * 18 + math.max(0, legCos) * 14, 0, 0),
		LeftHip = YujiStyle.AnglesDeg(leftHip, 0, -2),
		LeftKnee = YujiStyle.KneeBend(leftKnee),
		LeftAnkle = YujiStyle.AnglesDeg(legSin * 18 + math.max(0, -legCos) * 14, 0, 0),
	}
end

function YujiStyle.Block(_j: any): PoseMap
	-- Guarda fechada de Muay Thai / Kickboxing (antebraços verticais protegendo rosto e tronco)
	return {
		Root = CFrame.new(0, -0.24, 0.04) * YujiStyle.AnglesDeg(-8, 12, 0),
		Waist = YujiStyle.AnglesDeg(-12, -12, 0),
		Neck = YujiStyle.AnglesDeg(12, 0, 0),
		RightShoulder = YujiStyle.AnglesDeg(86, 14, -12),
		RightElbow = YujiStyle.ElbowBend(104),
		RightWrist = YujiStyle.AnglesDeg(10, 12, 0),
		LeftShoulder = YujiStyle.AnglesDeg(90, -14, 12),
		LeftElbow = YujiStyle.ElbowBend(104),
		LeftWrist = YujiStyle.AnglesDeg(10, -12, 0),
		RightHip = YujiStyle.AnglesDeg(20, 0, 7),
		RightKnee = YujiStyle.KneeBend(30),
		LeftHip = YujiStyle.AnglesDeg(-16, 0, -7),
		LeftKnee = YujiStyle.KneeBend(24),
	}
end

function YujiStyle.Dash(j: any, direction: string?): PoseMap
	return BrawlerBase.Dash(j, direction)
end

function YujiStyle.GetM1Keyframes(_j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local martialGuard: PoseMap = {
		Root = CFrame.new(0, -0.14, 0) * YujiStyle.AnglesDeg(-6, 18, 0),
		Waist = YujiStyle.AnglesDeg(-8, -12, 0),
		Neck = YujiStyle.AnglesDeg(10, -6, 0),
		RightShoulder = YujiStyle.AnglesDeg(44, 14, -8),
		RightElbow = YujiStyle.ElbowBend(88),
		LeftShoulder = YujiStyle.AnglesDeg(54, -14, 8),
		LeftElbow = YujiStyle.ElbowBend(92),
		RightHip = YujiStyle.AnglesDeg(-16, 0, 5),
		RightKnee = YujiStyle.KneeBend(24),
		LeftHip = YujiStyle.AnglesDeg(20, 0, -5),
		LeftKnee = YujiStyle.KneeBend(22),
	}

	if step == 1 then
		-- M1-1: Jab rápido esquerdo direto
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.16, 0.06) * YujiStyle.AnglesDeg(-4, 24, 0),
			Waist = YujiStyle.AnglesDeg(-8, 22, 0),
			Neck = YujiStyle.AnglesDeg(10, -42, 0),
			LeftShoulder = YujiStyle.AnglesDeg(22, 8, -14),
			LeftElbow = YujiStyle.ElbowBend(102),
			RightShoulder = YujiStyle.AnglesDeg(46, 16, -12),
			RightElbow = YujiStyle.ElbowBend(96),
			RightHip = YujiStyle.AnglesDeg(18, 0, 6),
			RightKnee = YujiStyle.KneeBend(24),
			LeftHip = YujiStyle.AnglesDeg(-14, 0, -6),
			LeftKnee = YujiStyle.KneeBend(22),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.22) * YujiStyle.AnglesDeg(-10, -24, 0),
			Waist = YujiStyle.AnglesDeg(-14, -28, 0),
			Neck = YujiStyle.AnglesDeg(18, 48, 0),
			LeftShoulder = YujiStyle.AnglesDeg(92, -16, 10),
			LeftElbow = YujiStyle.ElbowBend(8),
			LeftWrist = YujiStyle.AnglesDeg(0, -12, 0),
			RightShoulder = YujiStyle.AnglesDeg(18, 12, 10),
			RightElbow = YujiStyle.ElbowBend(98),
			RightHip = YujiStyle.AnglesDeg(-22, 0, 6),
			RightKnee = YujiStyle.KneeBend(16),
			LeftHip = YujiStyle.AnglesDeg(26, 0, -6),
			LeftKnee = YujiStyle.KneeBend(30),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.16) * YujiStyle.AnglesDeg(-8, -18, 0),
			Waist = YujiStyle.AnglesDeg(-10, -22, 0),
			Neck = YujiStyle.AnglesDeg(14, 36, 0),
			LeftShoulder = YujiStyle.AnglesDeg(80, -12, 8),
			LeftElbow = YujiStyle.ElbowBend(28),
			RightShoulder = YujiStyle.AnglesDeg(28, 12, -4),
			RightElbow = YujiStyle.ElbowBend(92),
			RightHip = YujiStyle.AnglesDeg(-16, 0, 6),
			RightKnee = YujiStyle.KneeBend(18),
			LeftHip = YujiStyle.AnglesDeg(20, 0, -6),
			LeftKnee = YujiStyle.KneeBend(24),
		}
		return martialGuard, windup, peak, follow
	elseif step == 2 then
		-- M1-2: Chute Circular Direito (Roundhouse Kick)
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.12, 0.04) * YujiStyle.AnglesDeg(4, 32, 12),
			Waist = YujiStyle.AnglesDeg(6, -12, -6),
			Neck = YujiStyle.AnglesDeg(-4, -22, -6),
			RightShoulder = YujiStyle.AnglesDeg(34, 10, 16),
			RightElbow = YujiStyle.ElbowBend(88),
			LeftShoulder = YujiStyle.AnglesDeg(42, -10, -24),
			LeftElbow = YujiStyle.ElbowBend(84),
			RightHip = YujiStyle.AnglesDeg(62, -10, 28),
			RightKnee = YujiStyle.KneeBend(92),
			LeftHip = YujiStyle.AnglesDeg(-12, 0, -10),
			LeftKnee = YujiStyle.KneeBend(18),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.08, -0.14) * YujiStyle.AnglesDeg(8, 62, 26),
			Waist = YujiStyle.AnglesDeg(6, -24, -14),
			Neck = YujiStyle.AnglesDeg(-6, -38, -14),
			RightShoulder = YujiStyle.AnglesDeg(-18, 0, 32),
			RightElbow = YujiStyle.ElbowBend(62),
			LeftShoulder = YujiStyle.AnglesDeg(54, -12, -34),
			LeftElbow = YujiStyle.ElbowBend(82),
			RightHip = YujiStyle.AnglesDeg(58, -18, 52),
			RightKnee = YujiStyle.KneeBend(10),
			RightAnkle = YujiStyle.AnglesDeg(-22, 0, 0),
			LeftHip = YujiStyle.AnglesDeg(-18, 0, -18),
			LeftKnee = YujiStyle.KneeBend(16),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, 0, -0.08) * YujiStyle.AnglesDeg(4, 46, 16),
			Waist = YujiStyle.AnglesDeg(4, -16, -8),
			Neck = YujiStyle.AnglesDeg(-4, -28, -8),
			RightShoulder = YujiStyle.AnglesDeg(16, 6, 14),
			RightElbow = YujiStyle.ElbowBend(78),
			LeftShoulder = YujiStyle.AnglesDeg(46, -10, -20),
			LeftElbow = YujiStyle.ElbowBend(82),
			RightHip = YujiStyle.AnglesDeg(42, -8, 28),
			RightKnee = YujiStyle.KneeBend(68),
			LeftHip = YujiStyle.AnglesDeg(-14, 0, -10),
			LeftKnee = YujiStyle.KneeBend(18),
		}
		return martialGuard, windup, peak, follow
	elseif step == 3 then
		-- M1-3: Cotovelada / Cruzado Giratório Pesado pela Direita
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.20, 0.06) * YujiStyle.AnglesDeg(-6, -32, 0),
			Waist = YujiStyle.AnglesDeg(-10, -30, 0),
			Neck = YujiStyle.AnglesDeg(12, 54, 0),
			RightShoulder = YujiStyle.AnglesDeg(38, -22, 62),
			RightElbow = YujiStyle.ElbowBend(108),
			LeftShoulder = YujiStyle.AnglesDeg(44, -14, 18),
			LeftElbow = YujiStyle.ElbowBend(92),
			RightHip = YujiStyle.AnglesDeg(-18, 0, 8),
			RightKnee = YujiStyle.KneeBend(28),
			LeftHip = YujiStyle.AnglesDeg(22, 0, -8),
			LeftKnee = YujiStyle.KneeBend(24),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.22) * YujiStyle.AnglesDeg(-10, 32, 0),
			Waist = YujiStyle.AnglesDeg(-16, 42, 0),
			Neck = YujiStyle.AnglesDeg(18, -64, 0),
			RightShoulder = YujiStyle.AnglesDeg(92, 34, -56),
			RightElbow = YujiStyle.ElbowBend(94),
			RightWrist = YujiStyle.AnglesDeg(8, 16, 0),
			LeftShoulder = YujiStyle.AnglesDeg(-12, -10, -16),
			LeftElbow = YujiStyle.ElbowBend(88),
			RightHip = YujiStyle.AnglesDeg(24, 0, 7),
			RightKnee = YujiStyle.KneeBend(28),
			LeftHip = YujiStyle.AnglesDeg(-20, 0, -7),
			LeftKnee = YujiStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.14) * YujiStyle.AnglesDeg(-8, 36, 0),
			Waist = YujiStyle.AnglesDeg(-12, 46, 0),
			Neck = YujiStyle.AnglesDeg(14, -68, 0),
			RightShoulder = YujiStyle.AnglesDeg(86, 36, -64),
			RightElbow = YujiStyle.ElbowBend(86),
			LeftShoulder = YujiStyle.AnglesDeg(10, -10, -8),
			LeftElbow = YujiStyle.ElbowBend(86),
			RightHip = YujiStyle.AnglesDeg(18, 0, 6),
			RightKnee = YujiStyle.KneeBend(24),
			LeftHip = YujiStyle.AnglesDeg(-14, 0, -6),
			LeftKnee = YujiStyle.KneeBend(16),
		}
		return martialGuard, windup, peak, follow
	elseif step == 4 then
		-- M1-4: Joelhada Ascendente no Peito/Queixo
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.34, 0.04) * YujiStyle.AnglesDeg(-10, -12, 0),
			Waist = YujiStyle.AnglesDeg(-14, 12, 0),
			Neck = YujiStyle.AnglesDeg(18, 0, 0),
			RightShoulder = YujiStyle.AnglesDeg(78, 12, -16),
			RightElbow = YujiStyle.ElbowBend(56),
			LeftShoulder = YujiStyle.AnglesDeg(78, -12, 16),
			LeftElbow = YujiStyle.ElbowBend(56),
			RightHip = YujiStyle.AnglesDeg(12, 0, 6),
			RightKnee = YujiStyle.KneeBend(48),
			LeftHip = YujiStyle.AnglesDeg(28, 0, -6),
			LeftKnee = YujiStyle.KneeBend(46),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.36, -0.18) * YujiStyle.AnglesDeg(14, 8, 0),
			Waist = YujiStyle.AnglesDeg(10, -8, 0),
			Neck = YujiStyle.AnglesDeg(-14, 0, 0),
			RightShoulder = YujiStyle.AnglesDeg(-14, 8, 14),
			RightElbow = YujiStyle.ElbowBend(94),
			LeftShoulder = YujiStyle.AnglesDeg(-14, -8, -14),
			LeftElbow = YujiStyle.ElbowBend(94),
			RightHip = YujiStyle.AnglesDeg(98, 0, 4),
			RightKnee = YujiStyle.KneeBend(116),
			RightAnkle = YujiStyle.AnglesDeg(-22, 0, 0),
			LeftHip = YujiStyle.AnglesDeg(-18, 0, -5),
			LeftKnee = YujiStyle.KneeBend(26),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, 0.14, -0.10) * YujiStyle.AnglesDeg(6, 4, 0),
			Waist = YujiStyle.AnglesDeg(4, -4, 0),
			Neck = YujiStyle.AnglesDeg(-6, 0, 0),
			RightShoulder = YujiStyle.AnglesDeg(18, 10, 6),
			RightElbow = YujiStyle.ElbowBend(88),
			LeftShoulder = YujiStyle.AnglesDeg(22, -10, -6),
			LeftElbow = YujiStyle.ElbowBend(88),
			RightHip = YujiStyle.AnglesDeg(58, 0, 4),
			RightKnee = YujiStyle.KneeBend(82),
			LeftHip = YujiStyle.AnglesDeg(-10, 0, -5),
			LeftKnee = YujiStyle.KneeBend(20),
		}
		return martialGuard, windup, peak, follow
	else
		-- M1-5: Finisher - Punho Divergente reto com a direita (arremessa o adversário com eco de energia)
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.26, 0.16) * YujiStyle.AnglesDeg(2, -26, 0),
			Waist = YujiStyle.AnglesDeg(-8, -36, 0),
			Neck = YujiStyle.AnglesDeg(8, 54, 0),
			RightShoulder = YujiStyle.AnglesDeg(-44, -12, 16),
			RightElbow = YujiStyle.ElbowBend(114),
			LeftShoulder = YujiStyle.AnglesDeg(70, -10, -8),
			LeftElbow = YujiStyle.ElbowBend(32),
			RightHip = YujiStyle.AnglesDeg(-26, 0, 8),
			RightKnee = YujiStyle.KneeBend(34),
			LeftHip = YujiStyle.AnglesDeg(26, 0, -8),
			LeftKnee = YujiStyle.KneeBend(32),
		}
		local peakRootRot = YujiStyle.AnglesDeg(-12, 16, 0)
		local peakWaistRot = YujiStyle.AnglesDeg(-18, 24, 0)
		local peakShoulder = (peakRootRot * peakWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0)

		local peak: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.44) * peakRootRot,
			Waist = peakWaistRot,
			Neck = YujiStyle.AnglesDeg(26, -38, 0),
			RightShoulder = peakShoulder,
			RightElbow = YujiStyle.ElbowBend(0),
			RightWrist = CFrame.identity,
			LeftShoulder = YujiStyle.AnglesDeg(-38, 0, -18),
			LeftElbow = YujiStyle.ElbowBend(58),
			RightHip = YujiStyle.AnglesDeg(36, 0, 8),
			RightKnee = YujiStyle.KneeBend(38),
			LeftHip = YujiStyle.AnglesDeg(-38, 0, -8),
			LeftKnee = YujiStyle.KneeBend(12),
		}
		local follow = table.clone(peak)
		follow.Root = CFrame.new(0, -0.12, -0.38) * peakRootRot
		return martialGuard, windup, peak, follow
	end
end

function YujiStyle.GetSkillKeyframes(_j: any, skillId: string, now: number): (PoseMap, PoseMap, PoseMap)
	if skillId == "DivergentFist" then
		local prep: PoseMap = {
			Root = CFrame.new(0, -0.28, 0.10) * YujiStyle.AnglesDeg(-6, -26, 0),
			Waist = YujiStyle.AnglesDeg(-14, -32, 0),
			Neck = YujiStyle.AnglesDeg(18, 52, 0),
			RightShoulder = YujiStyle.AnglesDeg(-42, -12, 18),
			RightElbow = YujiStyle.ElbowBend(110),
			LeftShoulder = YujiStyle.AnglesDeg(68, -10, -12),
			LeftElbow = YujiStyle.ElbowBend(34),
			RightHip = YujiStyle.AnglesDeg(-22, 0, 8),
			RightKnee = YujiStyle.KneeBend(38),
			LeftHip = YujiStyle.AnglesDeg(30, 0, -8),
			LeftKnee = YujiStyle.KneeBend(40),
		}
		local channel: PoseMap = {
			Root = CFrame.new(0, -0.26, -0.14) * YujiStyle.AnglesDeg(-18, -26, 0),
			Waist = YujiStyle.AnglesDeg(-22, -26, 0),
			Neck = YujiStyle.AnglesDeg(34, 48, 0),
			RightShoulder = YujiStyle.AnglesDeg(-46, -12, 22),
			RightElbow = YujiStyle.ElbowBend(112),
			LeftShoulder = YujiStyle.AnglesDeg(78, -8, -10),
			LeftElbow = YujiStyle.ElbowBend(28),
			RightHip = YujiStyle.AnglesDeg(-36, 0, 7),
			RightKnee = YujiStyle.KneeBend(30),
			LeftHip = YujiStyle.AnglesDeg(34, 0, -7),
			LeftKnee = YujiStyle.KneeBend(56),
		}
		local recovery: PoseMap = {
			Root = CFrame.new(0, -0.14, 0) * YujiStyle.AnglesDeg(-6, 10, 0),
			Waist = YujiStyle.AnglesDeg(-8, 12, 0),
			Neck = YujiStyle.AnglesDeg(12, -18, 0),
			RightShoulder = YujiStyle.AnglesDeg(44, 8, 12),
			RightElbow = YujiStyle.ElbowBend(56),
			LeftShoulder = YujiStyle.AnglesDeg(22, -8, -12),
			LeftElbow = YujiStyle.ElbowBend(68),
			RightHip = YujiStyle.AnglesDeg(16, 0, 6),
			RightKnee = YujiStyle.KneeBend(26),
			LeftHip = YujiStyle.AnglesDeg(-14, 0, -6),
			LeftKnee = YujiStyle.KneeBend(20),
		}
		return prep, channel, recovery
	elseif skillId == "CursedRush" then
		-- Avanço estendendo a mão esquerda para agarrar a gola do inimigo
		local reach: PoseMap = {
			Root = CFrame.new(0, -0.22, -0.16) * YujiStyle.AnglesDeg(-14, -14, 0),
			Waist = YujiStyle.AnglesDeg(-16, -14, 0),
			Neck = YujiStyle.AnglesDeg(26, 26, 0),
			LeftShoulder = YujiStyle.AnglesDeg(88, -14, 14),
			LeftElbow = YujiStyle.ElbowBend(22),
			RightShoulder = YujiStyle.AnglesDeg(-30, 0, 14),
			RightElbow = YujiStyle.ElbowBend(96),
			RightHip = YujiStyle.AnglesDeg(-26, 0, 7),
			RightKnee = YujiStyle.KneeBend(28),
			LeftHip = YujiStyle.AnglesDeg(30, 0, -7),
			LeftKnee = YujiStyle.KneeBend(38),
		}
		local recovery = YujiStyle.Idle(_j, now)
		return reach, reach, recovery
	end

	local idle = YujiStyle.Idle(_j, now)
	return idle, idle, idle
end

function YujiStyle.GetManjiKickPose(_j: any, elapsed: number): PoseMap
	local idle = YujiStyle.Idle(_j, elapsed)

	-- 0.00..0.24: Baixa o centro de gravidade com a mão esquerda quase tocando o solo (base de Taido)
	local crouchPlant: PoseMap = {
		Root = CFrame.new(0, -0.82, 0.06) * YujiStyle.AnglesDeg(-26, 28, 18),
		Waist = YujiStyle.AnglesDeg(-24, -18, 12),
		Neck = YujiStyle.AnglesDeg(38, -12, -16),
		LeftShoulder = YujiStyle.AnglesDeg(46, -14, -34),
		LeftElbow = YujiStyle.ElbowBend(12),
		RightShoulder = YujiStyle.AnglesDeg(-22, 12, 24),
		RightElbow = YujiStyle.ElbowBend(68),
		RightHip = YujiStyle.AnglesDeg(54, -12, 14),
		RightKnee = YujiStyle.KneeBend(104),
		LeftHip = YujiStyle.AnglesDeg(64, 0, -14),
		LeftKnee = YujiStyle.KneeBend(98),
	}

	-- 0.24..0.68: Giro de 360° varrendo a perna direita esticada para cima/frente
	local spinKickBase: PoseMap = {
		Root = CFrame.new(0, -0.34, -0.14) * YujiStyle.AnglesDeg(22, 0, 32),
		Waist = YujiStyle.AnglesDeg(8, -18, 14),
		Neck = YujiStyle.AnglesDeg(-18, 0, -24),
		LeftShoulder = YujiStyle.AnglesDeg(64, -18, -36),
		LeftElbow = YujiStyle.ElbowBend(16),
		RightShoulder = YujiStyle.AnglesDeg(-28, 0, 42),
		RightElbow = YujiStyle.ElbowBend(44),
		RightHip = YujiStyle.AnglesDeg(74, -16, 48),
		RightKnee = YujiStyle.KneeBend(6),
		RightAnkle = YujiStyle.AnglesDeg(-24, 0, 0),
		LeftHip = YujiStyle.AnglesDeg(28, 0, -18),
		LeftKnee = YujiStyle.KneeBend(78),
	}

	-- 0.68..1.15: Aterrissagem firme e elegante
	local landPose: PoseMap = {
		Root = CFrame.new(0, -0.32, -0.06) * YujiStyle.AnglesDeg(-12, 18, 0),
		Waist = YujiStyle.AnglesDeg(-14, -18, 0),
		Neck = YujiStyle.AnglesDeg(20, 0, 0),
		RightShoulder = YujiStyle.AnglesDeg(32, 10, 14),
		RightElbow = YujiStyle.ElbowBend(74),
		LeftShoulder = YujiStyle.AnglesDeg(44, -10, -16),
		LeftElbow = YujiStyle.ElbowBend(78),
		RightHip = YujiStyle.AnglesDeg(34, 0, 8),
		RightKnee = YujiStyle.KneeBend(56),
		LeftHip = YujiStyle.AnglesDeg(-14, 0, -8),
		LeftKnee = YujiStyle.KneeBend(34),
	}

	if elapsed < 0.24 then
		local t = YujiStyle.EaseOutCubic(math.clamp(elapsed / 0.24, 0, 1))
		return lerpPose(idle, crouchPlant, t)
	elseif elapsed < 0.68 then
		local u = math.clamp((elapsed - 0.24) / 0.44, 0, 1)
		local spinT = YujiStyle.EaseInOutCubic(u)
		local blendT = YujiStyle.EaseOutCubic(math.clamp(u / 0.35, 0, 1))
		local pose = lerpPose(crouchPlant, spinKickBase, blendT)
		pose.Root = CFrame.new(0, -0.82 + 0.56 * math.sin(u * math.pi), -0.14 * u)
			* YujiStyle.AnglesDeg(22 * blendT, 28 + 360 * spinT, 32 * blendT)
		return pose
	elseif elapsed < 0.88 then
		local t = YujiStyle.EaseOutCubic(math.clamp((elapsed - 0.68) / 0.20, 0, 1))
		return lerpPose(spinKickBase, landPose, t)
	else
		local t = YujiStyle.EaseInOutSine(math.clamp((elapsed - 0.88) / 0.27, 0, 1))
		return lerpPose(landPose, idle, t)
	end
end

function YujiStyle.GetBlackFlashPose(_j: any, elapsed: number, windup: number): PoseMap
	local idle = YujiStyle.Idle(_j, elapsed)
	local tremble = math.sin(elapsed * 54) * 1.4

	-- Concentração profunda de Energia Amaldiçoada no punho direito
	local charge: PoseMap = {
		Root = CFrame.new(0, -0.44, 0.14) * YujiStyle.AnglesDeg(-10, -28, 0),
		Waist = YujiStyle.AnglesDeg(-18, -36, 0),
		Neck = YujiStyle.AnglesDeg(22, 58, 0),
		RightShoulder = YujiStyle.AnglesDeg(-48 + tremble, -14, 18),
		RightElbow = YujiStyle.ElbowBend(116),
		LeftShoulder = YujiStyle.AnglesDeg(78, -10, -14),
		LeftElbow = YujiStyle.ElbowBend(24),
		RightHip = YujiStyle.AnglesDeg(-28, 0, 9),
		RightKnee = YujiStyle.KneeBend(56),
		LeftHip = YujiStyle.AnglesDeg(42, 0, -9),
		LeftKnee = YujiStyle.KneeBend(62),
	}

	-- Avanço comprimido pronto para liberar o Fulgor Negro
	local dashPose: PoseMap = {
		Root = CFrame.new(0, -0.32, -0.14) * YujiStyle.AnglesDeg(-24, -26, 0),
		Waist = YujiStyle.AnglesDeg(-26, -28, 0),
		Neck = YujiStyle.AnglesDeg(42, 50, 0),
		RightShoulder = YujiStyle.AnglesDeg(-52, -14, 22),
		RightElbow = YujiStyle.ElbowBend(116),
		LeftShoulder = YujiStyle.AnglesDeg(86, -8, -12),
		LeftElbow = YujiStyle.ElbowBend(18),
		RightHip = YujiStyle.AnglesDeg(-40, 0, 8),
		RightKnee = YujiStyle.KneeBend(34),
		LeftHip = YujiStyle.AnglesDeg(38, 0, -8),
		LeftKnee = YujiStyle.KneeBend(58),
	}

	if elapsed < 0.18 then
		return lerpPose(idle, charge, YujiStyle.EaseOutCubic(elapsed / 0.18))
	elseif elapsed < windup then
		return charge
	elseif elapsed < (windup + 0.34) then
		return lerpPose(charge, dashPose, YujiStyle.EaseOutQuint(math.clamp((elapsed - windup) / 0.14, 0, 1)))
	else
		return lerpPose(dashPose, idle, YujiStyle.EaseInOutSine(math.clamp((elapsed - (windup + 0.34)) / 0.22, 0, 1)))
	end
end

function YujiStyle.GetCursedRushAttackerPose(_j: any, elapsed: number): PoseMap
	local idle = YujiStyle.Idle(_j, elapsed)

	local collarGrab: PoseMap = {
		Root = CFrame.new(0, -0.16, -0.12) * YujiStyle.AnglesDeg(-8, -16, 0),
		Waist = YujiStyle.AnglesDeg(-12, -16, 0),
		Neck = YujiStyle.AnglesDeg(18, 28, 0),
		LeftShoulder = YujiStyle.AnglesDeg(92, -14, 16),
		LeftElbow = YujiStyle.ElbowBend(28),
		RightShoulder = YujiStyle.AnglesDeg(-34, -8, 16),
		RightElbow = YujiStyle.ElbowBend(104),
		RightHip = YujiStyle.AnglesDeg(-18, 0, 6),
		RightKnee = YujiStyle.KneeBend(28),
		LeftHip = YujiStyle.AnglesDeg(24, 0, -6),
		LeftKnee = YujiStyle.KneeBend(32),
	}

	local kneeStrike: PoseMap = {
		Root = CFrame.new(0, 0.24, -0.18) * YujiStyle.AnglesDeg(12, 8, 0),
		Waist = YujiStyle.AnglesDeg(10, -8, 0),
		Neck = YujiStyle.AnglesDeg(-12, 0, 0),
		LeftShoulder = YujiStyle.AnglesDeg(64, -12, 10),
		LeftElbow = YujiStyle.ElbowBend(84),
		RightShoulder = YujiStyle.AnglesDeg(-18, 8, 14),
		RightElbow = YujiStyle.ElbowBend(96),
		RightHip = YujiStyle.AnglesDeg(104, 0, 4),
		RightKnee = YujiStyle.KneeBend(118),
		LeftHip = YujiStyle.AnglesDeg(-16, 0, -5),
		LeftKnee = YujiStyle.KneeBend(26),
	}

	local heavyHook: PoseMap = {
		Root = CFrame.new(0, -0.14, -0.18) * YujiStyle.AnglesDeg(-10, 26, 0),
		Waist = YujiStyle.AnglesDeg(-14, 34, 0),
		Neck = YujiStyle.AnglesDeg(16, -54, 0),
		RightShoulder = YujiStyle.AnglesDeg(88, 30, -44),
		RightElbow = YujiStyle.ElbowBend(54),
		LeftShoulder = YujiStyle.AnglesDeg(24, -10, 8),
		LeftElbow = YujiStyle.ElbowBend(88),
		RightHip = YujiStyle.AnglesDeg(22, 0, 7),
		RightKnee = YujiStyle.KneeBend(28),
		LeftHip = YujiStyle.AnglesDeg(-18, 0, -7),
		LeftKnee = YujiStyle.KneeBend(20),
	}

	local slamWindup: PoseMap = {
		Root = CFrame.new(0, 0.48, 0.04) * YujiStyle.AnglesDeg(16, -12, 0),
		Waist = YujiStyle.AnglesDeg(22, -14, 0),
		Neck = YujiStyle.AnglesDeg(-14, 20, 0),
		RightShoulder = YujiStyle.AnglesDeg(164, 10, -10),
		RightElbow = YujiStyle.ElbowBend(38),
		LeftShoulder = YujiStyle.AnglesDeg(134, -10, 12),
		LeftElbow = YujiStyle.ElbowBend(42),
		RightHip = YujiStyle.AnglesDeg(34, 0, 8),
		RightKnee = YujiStyle.KneeBend(68),
		LeftHip = YujiStyle.AnglesDeg(-22, 0, -8),
		LeftKnee = YujiStyle.KneeBend(56),
	}

	local slamDown: PoseMap = {
		Root = CFrame.new(0, -0.44, -0.34) * YujiStyle.AnglesDeg(-26, 16, 0),
		Waist = YujiStyle.AnglesDeg(-28, 22, 0),
		Neck = YujiStyle.AnglesDeg(38, -32, 0),
		RightShoulder = YujiStyle.AnglesDeg(54, 14, -12),
		RightElbow = YujiStyle.ElbowBend(12),
		LeftShoulder = YujiStyle.AnglesDeg(-28, -8, -16),
		LeftElbow = YujiStyle.ElbowBend(56),
		RightHip = YujiStyle.AnglesDeg(48, 0, 8),
		RightKnee = YujiStyle.KneeBend(68),
		LeftHip = YujiStyle.AnglesDeg(-32, 0, -8),
		LeftKnee = YujiStyle.KneeBend(34),
	}

	if elapsed < 0.18 then
		return lerpPose(idle, collarGrab, YujiStyle.EaseOutCubic(elapsed / 0.18))
	elseif elapsed < 0.34 then
		return collarGrab
	elseif elapsed < 0.48 then
		return lerpPose(collarGrab, kneeStrike, YujiStyle.EaseOutQuint((elapsed - 0.34) / 0.14))
	elseif elapsed < 0.64 then
		return lerpPose(kneeStrike, collarGrab, YujiStyle.EaseInOutSine((elapsed - 0.48) / 0.16))
	elseif elapsed < 0.80 then
		return lerpPose(collarGrab, heavyHook, YujiStyle.EaseOutQuint((elapsed - 0.64) / 0.16))
	elseif elapsed < 1.24 then
		return lerpPose(heavyHook, slamWindup, YujiStyle.EaseInOutCubic((elapsed - 0.80) / 0.44))
	elseif elapsed < 1.54 then
		return lerpPose(slamWindup, slamDown, YujiStyle.EaseOutQuint((elapsed - 1.24) / 0.30))
	elseif elapsed < 1.72 then
		return slamDown
	else
		return lerpPose(slamDown, idle, YujiStyle.EaseInOutSine(math.clamp((elapsed - 1.72) / 0.26, 0, 1)))
	end
end

function YujiStyle.GetCursedRushVictimPose(_j: any, elapsed: number): PoseMap
	local neutralStagger: PoseMap = {
		Root = YujiStyle.AnglesDeg(8, 0, 0),
		Waist = YujiStyle.AnglesDeg(10, 0, 0),
		Neck = YujiStyle.AnglesDeg(16, 0, 0),
		RightShoulder = YujiStyle.AnglesDeg(-12, 0, 34),
		RightElbow = YujiStyle.ElbowBend(42),
		LeftShoulder = YujiStyle.AnglesDeg(-12, 0, -34),
		LeftElbow = YujiStyle.ElbowBend(42),
		RightHip = YujiStyle.AnglesDeg(14, 0, 6),
		RightKnee = YujiStyle.KneeBend(24),
		LeftHip = YujiStyle.AnglesDeg(-8, 0, -6),
		LeftKnee = YujiStyle.KneeBend(18),
	}

	local doubledOver: PoseMap = {
		Root = YujiStyle.AnglesDeg(-14, 0, 0),
		Waist = YujiStyle.AnglesDeg(-34, 0, 0),
		Neck = YujiStyle.AnglesDeg(28, 0, 0),
		RightShoulder = YujiStyle.AnglesDeg(34, 16, -24),
		RightElbow = YujiStyle.ElbowBend(88),
		LeftShoulder = YujiStyle.AnglesDeg(34, -16, 24),
		LeftElbow = YujiStyle.ElbowBend(88),
		RightHip = YujiStyle.AnglesDeg(28, 0, 8),
		RightKnee = YujiStyle.KneeBend(56),
		LeftHip = YujiStyle.AnglesDeg(28, 0, -8),
		LeftKnee = YujiStyle.KneeBend(56),
	}

	local flungBack: PoseMap = {
		Root = YujiStyle.AnglesDeg(28, -18, 0),
		Waist = YujiStyle.AnglesDeg(24, -16, 0),
		Neck = YujiStyle.AnglesDeg(24, 20, 0),
		RightShoulder = YujiStyle.AnglesDeg(42, 0, 56),
		RightElbow = YujiStyle.ElbowBend(34),
		LeftShoulder = YujiStyle.AnglesDeg(42, 0, -56),
		LeftElbow = YujiStyle.ElbowBend(34),
		RightHip = YujiStyle.AnglesDeg(24, 0, 10),
		RightKnee = YujiStyle.KneeBend(42),
		LeftHip = YujiStyle.AnglesDeg(-16, 0, -10),
		LeftKnee = YujiStyle.KneeBend(24),
	}

	if elapsed < 0.44 then
		return neutralStagger
	elseif elapsed < 0.66 then
		return lerpPose(neutralStagger, doubledOver, YujiStyle.EaseOutCubic((elapsed - 0.44) / 0.22))
	elseif elapsed < 0.90 then
		return lerpPose(doubledOver, flungBack, YujiStyle.EaseOutCubic((elapsed - 0.66) / 0.24))
	elseif elapsed < 1.35 then
		return flungBack
	else
		return lerpPose(flungBack, doubledOver, YujiStyle.EaseOutCubic(math.clamp((elapsed - 1.35) / 0.25, 0, 1)))
	end
end

function YujiStyle.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	if skillId == "DivergentFist" or skillId == "BlackFlash" then
		local isBF = skillId == "BlackFlash"
		local rootRot = YujiStyle.AnglesDeg(if isBF then -16 else -12, if isBF then 18 else 14, 0)
		local waistRot = YujiStyle.AnglesDeg(if isBF then -22 else -18, if isBF then 26 else 22, 0)
		local straightShoulder = (rootRot * waistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0)
		return {
			Root = CFrame.new(0, -0.12, if isBF then -0.46 else -0.38) * rootRot,
			Waist = waistRot,
			Neck = YujiStyle.AnglesDeg(26, if isBF then -40 else -36, 0),
			RightShoulder = straightShoulder,
			RightElbow = YujiStyle.ElbowBend(0),
			RightWrist = CFrame.identity,
			LeftShoulder = YujiStyle.AnglesDeg(-44, 0, -22),
			LeftElbow = YujiStyle.ElbowBend(58),
			RightHip = YujiStyle.AnglesDeg(38, 0, 9),
			RightKnee = YujiStyle.KneeBend(38),
			LeftHip = YujiStyle.AnglesDeg(-40, 0, -9),
			LeftKnee = YujiStyle.KneeBend(12),
		}
	end
	return YujiStyle.Idle(_j, os.clock())
end

return YujiStyle
