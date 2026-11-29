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

function GokuStyle.GetMeteorFlurryPose(_j: any, elapsed: number): PoseMap
	-- Combo frenético de socos e chutes contínuos sem travar agarrão (~5 golpes/s)
	local beat = elapsed * 5.2
	local phaseIdx = math.floor(beat) % 4
	local u = beat - math.floor(beat)
	local snap = GokuStyle.EaseOutQuint(math.clamp(u / 0.55, 0, 1))
	local lean = -16 - snap * 8

	if phaseIdx == 0 then
		-- Cruzado veloz de esquerda
		return {
			Root = CFrame.new(0, -0.14, -0.18) * GokuStyle.AnglesDeg(lean, -22, 0),
			Waist = GokuStyle.AnglesDeg(-12, -26, 0),
			Neck = GokuStyle.AnglesDeg(20, 26, 0),
			LeftShoulder = GokuStyle.AnglesDeg(94, -18, 10),
			LeftElbow = GokuStyle.ElbowBend(10),
			RightShoulder = GokuStyle.AnglesDeg(24, 14, 18),
			RightElbow = GokuStyle.ElbowBend(88),
			RightHip = GokuStyle.AnglesDeg(-22, 0, 8),
			RightKnee = GokuStyle.KneeBend(34),
			LeftHip = GokuStyle.AnglesDeg(28, 0, -8),
			LeftKnee = GokuStyle.KneeBend(28),
		}
	elseif phaseIdx == 1 then
		-- Direto pesado de direita
		return {
			Root = CFrame.new(0, -0.14, -0.22) * GokuStyle.AnglesDeg(lean, 24, 0),
			Waist = GokuStyle.AnglesDeg(-14, 28, 0),
			Neck = GokuStyle.AnglesDeg(22, -28, 0),
			RightShoulder = GokuStyle.AnglesDeg(96, 16, -8),
			RightElbow = GokuStyle.ElbowBend(8),
			LeftShoulder = GokuStyle.AnglesDeg(22, -14, -18),
			LeftElbow = GokuStyle.ElbowBend(92),
			RightHip = GokuStyle.AnglesDeg(30, 0, 8),
			RightKnee = GokuStyle.KneeBend(28),
			LeftHip = GokuStyle.AnglesDeg(-24, 0, -8),
			LeftKnee = GokuStyle.KneeBend(34),
		}
	elseif phaseIdx == 2 then
		-- Chute alto giratório de direita
		return {
			Root = CFrame.new(0, 0.08, -0.20) * GokuStyle.AnglesDeg(14, 28, -14),
			Waist = GokuStyle.AnglesDeg(8, -22, -8),
			Neck = GokuStyle.AnglesDeg(-12, 8, 14),
			RightShoulder = GokuStyle.AnglesDeg(42, 0, 28),
			RightElbow = GokuStyle.ElbowBend(64),
			LeftShoulder = GokuStyle.AnglesDeg(-20, 0, -28),
			LeftElbow = GokuStyle.ElbowBend(64),
			RightHip = GokuStyle.AnglesDeg(88, 0, 18),
			RightKnee = GokuStyle.KneeBend(8),
			LeftHip = GokuStyle.AnglesDeg(-18, 0, -8),
			LeftKnee = GokuStyle.KneeBend(42),
		}
	else
		-- Joelho / chute frontal explosivo de esquerda
		return {
			Root = CFrame.new(0, 0.05, -0.22) * GokuStyle.AnglesDeg(10, -24, 12),
			Waist = GokuStyle.AnglesDeg(8, 22, 8),
			Neck = GokuStyle.AnglesDeg(-10, -8, -12),
			LeftShoulder = GokuStyle.AnglesDeg(42, 0, -28),
			LeftElbow = GokuStyle.ElbowBend(60),
			RightShoulder = GokuStyle.AnglesDeg(-18, 0, 28),
			RightElbow = GokuStyle.ElbowBend(60),
			LeftHip = GokuStyle.AnglesDeg(84, 0, -16),
			LeftKnee = GokuStyle.KneeBend(12),
			RightHip = GokuStyle.AnglesDeg(-16, 0, 8),
			RightKnee = GokuStyle.KneeBend(38),
		}
	end
end

function GokuStyle.GetKaiokenAssaultAttackerPose(_j: any, elapsed: number): PoseMap
	local idle = GokuStyle.Idle(_j, elapsed)
	local lerpPose = BrawlerBase.LerpPose or function(a: PoseMap, b: PoseMap, t: number): PoseMap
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

	-- Soco com as duas mãos arremessando para o alto
	local doubleUpper: PoseMap = {
		Root = CFrame.new(0, -0.18, -0.26) * GokuStyle.AnglesDeg(16, 0, 0),
		Waist = GokuStyle.AnglesDeg(22, 0, 0),
		Neck = GokuStyle.AnglesDeg(-28, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(138, -22, -16),
		RightElbow = GokuStyle.ElbowBend(16),
		LeftShoulder = GokuStyle.AnglesDeg(138, 22, 16),
		LeftElbow = GokuStyle.ElbowBend(16),
		RightHip = GokuStyle.AnglesDeg(-14, 0, 8),
		RightKnee = GokuStyle.KneeBend(34),
		LeftHip = GokuStyle.AnglesDeg(24, 0, -8),
		LeftKnee = GokuStyle.KneeBend(32),
	}

	-- Abaixo do alvo com o braço direito estendido para cima segurando as costas com uma mão
	local oneHandCatch: PoseMap = {
		Root = CFrame.new(0, -0.32, 0) * GokuStyle.AnglesDeg(-8, 16, 0),
		Waist = GokuStyle.AnglesDeg(14, -14, 0),
		Neck = GokuStyle.AnglesDeg(-48, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(166, 0, 8),
		RightElbow = GokuStyle.ElbowBend(6),
		RightWrist = GokuStyle.AnglesDeg(-62, 0, 0),
		LeftShoulder = GokuStyle.AnglesDeg(-24, 0, -28),
		LeftElbow = GokuStyle.ElbowBend(56),
		RightHip = GokuStyle.AnglesDeg(36, 0, 10),
		RightKnee = GokuStyle.KneeBend(58),
		LeftHip = GokuStyle.AnglesDeg(-26, 0, -10),
		LeftKnee = GokuStyle.KneeBend(44),
	}

	-- Arremessa para frente com força
	local hurlThrow: PoseMap = {
		Root = CFrame.new(0, -0.20, -0.36) * GokuStyle.AnglesDeg(-26, 28, 0),
		Waist = GokuStyle.AnglesDeg(-28, 34, 0),
		Neck = GokuStyle.AnglesDeg(34, -42, 0),
		RightShoulder = GokuStyle.AnglesDeg(92, 24, -16),
		RightElbow = GokuStyle.ElbowBend(8),
		LeftShoulder = GokuStyle.AnglesDeg(-34, 0, -28),
		LeftElbow = GokuStyle.ElbowBend(52),
		RightHip = GokuStyle.AnglesDeg(42, 0, 9),
		RightKnee = GokuStyle.KneeBend(42),
		LeftHip = GokuStyle.AnglesDeg(-34, 0, -9),
		LeftKnee = GokuStyle.KneeBend(22),
	}

	if elapsed < 0.24 then
		return lerpPose(idle, doubleUpper, GokuStyle.EaseOutCubic(elapsed / 0.24))
	elseif elapsed < 0.56 then
		return lerpPose(doubleUpper, oneHandCatch, GokuStyle.EaseInOutCubic((elapsed - 0.24) / 0.32))
	elseif elapsed < 1.24 then
		return oneHandCatch
	elseif elapsed < 1.48 then
		return lerpPose(oneHandCatch, hurlThrow, GokuStyle.EaseOutQuint((elapsed - 1.24) / 0.24))
	elseif elapsed < 1.66 then
		return hurlThrow
	else
		return lerpPose(hurlThrow, idle, GokuStyle.EaseInOutSine(math.clamp((elapsed - 1.66) / 0.18, 0, 1)))
	end
end

function GokuStyle.GetKaiokenAssaultVictimPose(_j: any, elapsed: number): PoseMap
	-- Desmaiado / caído de barriga para baixo na mão estendida do Goku
	if elapsed < 0.46 then
		return {
			Root = GokuStyle.AnglesDeg(24, 0, 0),
			Waist = GokuStyle.AnglesDeg(22, 0, 0),
			Neck = GokuStyle.AnglesDeg(28, 0, 0),
			RightShoulder = GokuStyle.AnglesDeg(64, 0, 52),
			RightElbow = GokuStyle.ElbowBend(34),
			LeftShoulder = GokuStyle.AnglesDeg(64, 0, -52),
			LeftElbow = GokuStyle.ElbowBend(34),
			RightHip = GokuStyle.AnglesDeg(18, 0, 10),
			RightKnee = GokuStyle.KneeBend(38),
			LeftHip = GokuStyle.AnglesDeg(-12, 0, -10),
			LeftKnee = GokuStyle.KneeBend(28),
		}
	end
	return {
		Root = GokuStyle.AnglesDeg(12, 0, 0),
		Waist = GokuStyle.AnglesDeg(26, 0, 0),
		Neck = GokuStyle.AnglesDeg(-28, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(-48, 0, 26),
		RightElbow = GokuStyle.ElbowBend(24),
		LeftShoulder = GokuStyle.AnglesDeg(-48, 0, -26),
		LeftElbow = GokuStyle.ElbowBend(24),
		RightHip = GokuStyle.AnglesDeg(-24, 0, 8),
		RightKnee = GokuStyle.KneeBend(44),
		LeftHip = GokuStyle.AnglesDeg(-24, 0, -8),
		LeftKnee = GokuStyle.KneeBend(44),
	}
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

function GokuStyle.GetSpeedDodgePose(_j: any, side: string, u: number): PoseMap
	-- Esquiva lateral rápida inclinada (Left se projétil veio da direita, Right se veio da esquerda)
	local dirSign = if side == "Left" then -1 else 1
	local arc = math.sin(math.clamp(u, 0, 1) * math.pi)
	return {
		Root = CFrame.new(dirSign * 2.1 * arc, -0.18 * arc, 0) * GokuStyle.AnglesDeg(-8 * arc, -dirSign * 28 * arc, dirSign * 24 * arc),
		Waist = GokuStyle.AnglesDeg(-12 * arc, -dirSign * 18 * arc, dirSign * 14 * arc),
		Neck = GokuStyle.AnglesDeg(10 * arc, dirSign * 34 * arc, -dirSign * 14 * arc),
		RightShoulder = GokuStyle.AnglesDeg(28, 0, 18),
		RightElbow = GokuStyle.ElbowBend(78),
		LeftShoulder = GokuStyle.AnglesDeg(28, 0, -18),
		LeftElbow = GokuStyle.ElbowBend(78),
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
