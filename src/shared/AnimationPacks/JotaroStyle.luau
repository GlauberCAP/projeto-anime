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

function JotaroStyle.GetM1Keyframes(_j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local guard: PoseMap = JotaroStyle.Idle(_j, 0)

	-- Postura estoica do Jotaro enquanto o Star Platinum desfere os golpes:
	-- Mão esquerda firme próxima ao bolso e direita ora ajeitando a aba do boné, ora apontando para o inimigo.
	local hatPose: PoseMap = {
		Root = CFrame.new(0, -0.08, 0.04) * JotaroStyle.AnglesDeg(-3, -24, 4),
		Waist = JotaroStyle.AnglesDeg(-4, 16, -4),
		Neck = JotaroStyle.AnglesDeg(6, 6, 0),
		RightShoulder = JotaroStyle.AnglesDeg(104, 24, -14),
		RightElbow = JotaroStyle.ElbowBend(106),
		LeftShoulder = JotaroStyle.AnglesDeg(-16, 18, -12),
		LeftElbow = JotaroStyle.ElbowBend(66),
		RightHip = JotaroStyle.AnglesDeg(-10, 0, 6),
		RightKnee = JotaroStyle.KneeBend(16),
		LeftHip = JotaroStyle.AnglesDeg(14, 0, -6),
		LeftKnee = JotaroStyle.KneeBend(14),
	}

	local pointRootRot = JotaroStyle.AnglesDeg(-4, -18, 2)
	local pointWaistRot = JotaroStyle.AnglesDeg(-4, 14, -2)
	local pointPose: PoseMap = {
		Root = CFrame.new(0, -0.06, -0.06) * pointRootRot,
		Waist = pointWaistRot,
		Neck = JotaroStyle.AnglesDeg(5, 4, 0),
		RightShoulder = (pointRootRot * pointWaistRot):Inverse() * CFrame.Angles(math.rad(86), 0, 0),
		RightElbow = JotaroStyle.ElbowBend(6),
		RightWrist = CFrame.identity,
		LeftShoulder = JotaroStyle.AnglesDeg(-18, 18, -12),
		LeftElbow = JotaroStyle.ElbowBend(68),
		RightHip = JotaroStyle.AnglesDeg(-12, 0, 6),
		RightKnee = JotaroStyle.KneeBend(16),
		LeftHip = JotaroStyle.AnglesDeg(16, 0, -6),
		LeftKnee = JotaroStyle.KneeBend(14),
	}

	if step == 1 or step == 2 then
		-- M1-1 / M1-2: Ajusta calmamente a aba do boné e gira o ombro apontando para o alvo
		local peakHat: PoseMap = {
			Root = CFrame.new(0, -0.07, -0.02) * JotaroStyle.AnglesDeg(-4, if step == 1 then -20 else -14, 3),
			Waist = JotaroStyle.AnglesDeg(-5, if step == 1 then 16 else 10, -3),
			Neck = JotaroStyle.AnglesDeg(7, 4, 0),
			RightShoulder = JotaroStyle.AnglesDeg(100, 20, -12),
			RightElbow = JotaroStyle.ElbowBend(102),
			LeftShoulder = JotaroStyle.AnglesDeg(-16, 18, -12),
			LeftElbow = JotaroStyle.ElbowBend(66),
			RightHip = JotaroStyle.AnglesDeg(-10, 0, 6),
			RightKnee = JotaroStyle.KneeBend(16),
			LeftHip = JotaroStyle.AnglesDeg(14, 0, -6),
			LeftKnee = JotaroStyle.KneeBend(14),
		}
		return guard, hatPose, peakHat, hatPose
	elseif step == 3 or step == 4 then
		-- M1-3 / M1-4: Aponta o braço direito com confiança enquanto Star Platinum acelera ("Ora!")
		local wind: PoseMap = {
			Root = CFrame.new(0, -0.08, 0.02) * JotaroStyle.AnglesDeg(-4, -22, 3),
			Waist = JotaroStyle.AnglesDeg(-5, 16, -3),
			Neck = JotaroStyle.AnglesDeg(6, 4, 0),
			RightShoulder = JotaroStyle.AnglesDeg(56, 18, -12),
			RightElbow = JotaroStyle.ElbowBend(86),
			LeftShoulder = JotaroStyle.AnglesDeg(-18, 18, -12),
			LeftElbow = JotaroStyle.ElbowBend(68),
			RightHip = JotaroStyle.AnglesDeg(-12, 0, 6),
			RightKnee = JotaroStyle.KneeBend(16),
			LeftHip = JotaroStyle.AnglesDeg(14, 0, -6),
			LeftKnee = JotaroStyle.KneeBend(14),
		}
		return guard, wind, pointPose, pointPose
	else
		-- M1-5 (Finalizador): Passo firme à frente com braço estendido comandando o golpe devastador
		local cmdWind: PoseMap = {
			Root = CFrame.new(0, -0.10, 0.06) * JotaroStyle.AnglesDeg(-4, -26, 4),
			Waist = JotaroStyle.AnglesDeg(-6, 18, -4),
			Neck = JotaroStyle.AnglesDeg(8, 6, 0),
			RightShoulder = JotaroStyle.AnglesDeg(104, 24, -14),
			RightElbow = JotaroStyle.ElbowBend(108),
			LeftShoulder = JotaroStyle.AnglesDeg(-18, 18, -14),
			LeftElbow = JotaroStyle.ElbowBend(68),
			RightHip = JotaroStyle.AnglesDeg(-14, 0, 6),
			RightKnee = JotaroStyle.KneeBend(20),
			LeftHip = JotaroStyle.AnglesDeg(16, 0, -6),
			LeftKnee = JotaroStyle.KneeBend(18),
		}
		local cmdPeakRot = JotaroStyle.AnglesDeg(-8, -14, 0)
		local cmdWaistRot = JotaroStyle.AnglesDeg(-6, 12, 0)
		local cmdPeak: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.18) * cmdPeakRot,
			Waist = cmdWaistRot,
			Neck = JotaroStyle.AnglesDeg(10, 2, 0),
			RightShoulder = (cmdPeakRot * cmdWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0),
			RightElbow = JotaroStyle.ElbowBend(2),
			RightWrist = CFrame.identity,
			LeftShoulder = JotaroStyle.AnglesDeg(-22, 16, -16),
			LeftElbow = JotaroStyle.ElbowBend(64),
			RightHip = JotaroStyle.AnglesDeg(22, 0, 6),
			RightKnee = JotaroStyle.KneeBend(24),
			LeftHip = JotaroStyle.AnglesDeg(-20, 0, -6),
			LeftKnee = JotaroStyle.KneeBend(16),
		}
		return guard, cmdWind, cmdPeak, pointPose
	end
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
			Root = CFrame.new(0, -0.10, 0) * JotaroStyle.AnglesDeg(-6, -18, 4),
			Waist = JotaroStyle.AnglesDeg(-6, 22, -3),
			Neck = JotaroStyle.AnglesDeg(12, -6, 0),
			RightShoulder = JotaroStyle.AnglesDeg(90, -4, 4),
			RightElbow = JotaroStyle.ElbowBend(4),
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

function JotaroStyle.GetOraBarragePose(
	_j: any,
	elapsed: number,
	windup: number?,
	totalDur: number?,
	stopped: boolean?
): PoseMap
	local w = math.max(0.08, windup or 0.14)
	local dur = math.max(w + 0.30, totalDur or 5.34)
	local finStart = math.max(w + 0.16, dur - 0.24)

	-- Fase 1: Pose JoJo puxando a aba do boné ("Yare Yare...") e engatilhando o braço direito
	if elapsed < w then
		local t = JotaroStyle.EaseOutCubic(math.clamp(elapsed / w, 0, 1))
		return {
			Root = CFrame.new(0, -0.09 * t, 0.08 * t) * JotaroStyle.AnglesDeg(-8 * t, -28 * t, 6 * t),
			Waist = JotaroStyle.AnglesDeg(-4 * t, -18 * t, -4 * t),
			Neck = JotaroStyle.AnglesDeg(16 * t, 34 * t, -3 * t),
			RightShoulder = JotaroStyle.AnglesDeg(44 * t, 30 * t, -22 * t),
			RightElbow = JotaroStyle.ElbowBend(94 * t),
			RightWrist = JotaroStyle.AnglesDeg(-10 * t, 0, 0),
			LeftShoulder = JotaroStyle.AnglesDeg(78 * t, 26 * t, -18 * t),
			LeftElbow = JotaroStyle.ElbowBend(114 * t),
			RightHip = JotaroStyle.AnglesDeg(-12 * t, 0, 8 * t),
			RightKnee = JotaroStyle.KneeBend(22 * t),
			LeftHip = JotaroStyle.AnglesDeg(16 * t, 0, -8 * t),
			LeftKnee = JotaroStyle.KneeBend(18 * t),
		}
	end

	-- Fase 3 (disparo final ao soltar o botão ou atingir 5s): Comando finalizador + retorno suave para Idle
	if stopped or elapsed >= finStart then
		local finSpan = if stopped then math.max(0.08, totalDur or 0.20) else math.max(0.12, dur - finStart)
		local finElapsed = if stopped then elapsed else (elapsed - finStart)
		local u = math.clamp(finElapsed / finSpan, 0, 1)
		local slashPose: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.10) * JotaroStyle.AnglesDeg(-8, -20, 5),
			Waist = JotaroStyle.AnglesDeg(-12, 30, -5),
			Neck = JotaroStyle.AnglesDeg(4, -10, -2),
			RightShoulder = JotaroStyle.AnglesDeg(122, -16, 16),
			RightElbow = JotaroStyle.ElbowBend(6),
			RightWrist = JotaroStyle.AnglesDeg(-12, 0, 0),
			LeftShoulder = JotaroStyle.AnglesDeg(-18, 20, -16),
			LeftElbow = JotaroStyle.ElbowBend(70),
			RightHip = JotaroStyle.AnglesDeg(-12, 0, 8),
			RightKnee = JotaroStyle.KneeBend(20),
			LeftHip = JotaroStyle.AnglesDeg(18, 0, -8),
			LeftKnee = JotaroStyle.KneeBend(16),
		}
		if u < 0.44 then
			return slashPose
		end
		local recT = JotaroStyle.EaseInOutSine((u - 0.44) / 0.56)
		local idle = JotaroStyle.Idle(nil, elapsed)
		local out: PoseMap = {}
		for k, cf in slashPose do
			local target = idle[k] or CFrame.identity
			out[k] = cf:Lerp(target, recT)
		end
		return out
	end

	-- Fase 2: Apontar icônico do Jotaro com vibração sutil da pressão do Stand e mão esquerda descendo do boné ao bolso
	local tRush = elapsed - w
	local snapT = JotaroStyle.EaseOutQuint(math.clamp(tRush / 0.09, 0, 1))
	local hatToPocketT = JotaroStyle.EaseInOutCubic(math.clamp((tRush - 0.12) / 0.26, 0, 1))
	local vib = math.sin(tRush * 44)
	local sway = math.sin(tRush * 8.5)

	local lShoulderPitch = 78 + (-16 - 78) * hatToPocketT
	local lShoulderYaw = 26 + (18 - 26) * hatToPocketT
	local lShoulderRoll = -18 + (-14 - (-18)) * hatToPocketT
	local lElbowDeg = 114 + (68 - 114) * hatToPocketT

	return {
		Root = CFrame.new(0, -0.11, -0.06 * snapT) * JotaroStyle.AnglesDeg(-6, -24 + sway * 1.2, 5),
		Waist = JotaroStyle.AnglesDeg(-6 + sway * 1.0, -18 + 44 * snapT + vib * 1.3, -4),
		Neck = JotaroStyle.AnglesDeg(14, 34 - 40 * snapT + vib * 0.7, -3),
		RightShoulder = JotaroStyle.AnglesDeg(44 + 48 * snapT + vib * 1.8, 30 - 34 * snapT + sway * 1.2, -22 + 26 * snapT),
		RightElbow = JotaroStyle.ElbowBend(94 - 91 * snapT + math.abs(vib) * 2.0),
		RightWrist = JotaroStyle.AnglesDeg(-6, 0, 0),
		LeftShoulder = JotaroStyle.AnglesDeg(lShoulderPitch, lShoulderYaw, lShoulderRoll),
		LeftElbow = JotaroStyle.ElbowBend(lElbowDeg),
		RightHip = JotaroStyle.AnglesDeg(-12, 0, 8),
		RightKnee = JotaroStyle.KneeBend(20),
		LeftHip = JotaroStyle.AnglesDeg(16, 0, -8),
		LeftKnee = JotaroStyle.KneeBend(16),
	}
end

function JotaroStyle.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	if skillId == "StarFinger" or skillId == "StarBreaker" then
		local _, cmd = JotaroStyle.GetSkillKeyframes(nil, skillId, os.clock())
		return cmd
	end
	return JotaroStyle.Idle(nil, os.clock())
end

return JotaroStyle
