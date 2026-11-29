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
		Root = CFrame.new(0, 0.12, 0) * GokuStyle.AnglesDeg(-86, 0, roll),
		Waist = GokuStyle.AnglesDeg(-4, 0, 0),
		Neck = GokuStyle.AnglesDeg(84, 0, -roll * 0.6),
		RightShoulder = GokuStyle.AnglesDeg(178, 0, -4),
		RightElbow = GokuStyle.ElbowBend(2),
		RightWrist = CFrame.identity,
		LeftShoulder = GokuStyle.AnglesDeg(178, 0, 4),
		LeftElbow = GokuStyle.ElbowBend(2),
		LeftWrist = CFrame.identity,
		RightHip = GokuStyle.AnglesDeg(-4, 0, 4),
		RightKnee = GokuStyle.KneeBend(8),
		RightAnkle = GokuStyle.AnglesDeg(-18, 0, 0),
		LeftHip = GokuStyle.AnglesDeg(-4, 0, -4),
		LeftKnee = GokuStyle.KneeBend(8),
		LeftAnkle = GokuStyle.AnglesDeg(-18, 0, 0),
	}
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
		RightElbow = GokuStyle.ElbowBend(14),
		LeftShoulder = GokuStyle.AnglesDeg(138, 22, 16),
		LeftElbow = GokuStyle.ElbowBend(14),
		RightHip = GokuStyle.AnglesDeg(-14, 0, 8),
		RightKnee = GokuStyle.KneeBend(34),
		LeftHip = GokuStyle.AnglesDeg(24, 0, -8),
		LeftKnee = GokuStyle.KneeBend(32),
	}

	-- Abaixo do alvo com o braço direito estendido para cima (palma exatamente em ~(1.06, 3.32, -0.58))
	local oneHandCatch: PoseMap = {
		Root = CFrame.new(0, -0.20, 0) * GokuStyle.AnglesDeg(-4, 14, 0),
		Waist = GokuStyle.AnglesDeg(6, -14, 0),
		Neck = GokuStyle.AnglesDeg(-48, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(162, 0, -6),
		RightElbow = GokuStyle.ElbowBend(4),
		RightWrist = GokuStyle.AnglesDeg(-84, 0, 0),
		LeftShoulder = GokuStyle.AnglesDeg(-24, 0, -28),
		LeftElbow = GokuStyle.ElbowBend(56),
		RightHip = GokuStyle.AnglesDeg(32, 0, 10),
		RightKnee = GokuStyle.KneeBend(50),
		LeftHip = GokuStyle.AnglesDeg(-22, 0, -10),
		LeftKnee = GokuStyle.KneeBend(40),
	}

	-- Joga a carga pesada para BAIXO à frente
	local slamDownThrow: PoseMap = {
		Root = CFrame.new(0, -0.34, -0.32) * GokuStyle.AnglesDeg(-34, 22, 0),
		Waist = GokuStyle.AnglesDeg(-32, 26, 0),
		Neck = GokuStyle.AnglesDeg(46, -24, 0),
		RightShoulder = GokuStyle.AnglesDeg(54, 14, -14),
		RightElbow = GokuStyle.ElbowBend(10),
		LeftShoulder = GokuStyle.AnglesDeg(-36, 0, -28),
		LeftElbow = GokuStyle.ElbowBend(48),
		RightHip = GokuStyle.AnglesDeg(46, 0, 10),
		RightKnee = GokuStyle.KneeBend(54),
		LeftHip = GokuStyle.AnglesDeg(-36, 0, -10),
		LeftKnee = GokuStyle.KneeBend(28),
	}

	if elapsed < 0.24 then
		return lerpPose(idle, doubleUpper, GokuStyle.EaseOutCubic(elapsed / 0.24))
	elseif elapsed < 0.52 then
		return doubleUpper
	elseif elapsed < 0.96 then
		return lerpPose(doubleUpper, oneHandCatch, GokuStyle.EaseInOutCubic((elapsed - 0.52) / 0.44))
	elseif elapsed < 2.34 then
		return oneHandCatch
	elseif elapsed < 2.66 then
		return lerpPose(oneHandCatch, slamDownThrow, GokuStyle.EaseOutQuint((elapsed - 2.34) / 0.32))
	elseif elapsed < 2.86 then
		return slamDownThrow
	else
		return lerpPose(slamDownThrow, idle, GokuStyle.EaseInOutSine(math.clamp((elapsed - 2.86) / 0.22, 0, 1)))
	end
end

function GokuStyle.GetKaiokenAssaultVictimPose(_j: any, elapsed: number): PoseMap
	-- Corpo inerte de costas apoiadas na palma aberta do Goku, braços e pernas pendentes
	if elapsed < 0.56 then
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
		Root = GokuStyle.AnglesDeg(-8, 0, 0),
		Waist = GokuStyle.AnglesDeg(-12, 0, 0),
		Neck = GokuStyle.AnglesDeg(-16, 0, 0),
		RightShoulder = GokuStyle.AnglesDeg(-28, 0, 38),
		RightElbow = GokuStyle.ElbowBend(28),
		LeftShoulder = GokuStyle.AnglesDeg(-28, 0, -38),
		LeftElbow = GokuStyle.ElbowBend(28),
		RightHip = GokuStyle.AnglesDeg(36, 0, 10),
		RightKnee = GokuStyle.KneeBend(56),
		LeftHip = GokuStyle.AnglesDeg(36, 0, -10),
		LeftKnee = GokuStyle.KneeBend(56),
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
	-- Esquiva lateral explosiva de alta amplitude com flexão, torção e retorno rápido
	local dirSign = if side == "Left" then -1 else 1
	local rawSin = math.sin(math.clamp(u, 0, 1) * math.pi)
	local snap = rawSin ^ 0.65
	return {
		Root = CFrame.new(dirSign * 4.4 * snap, -0.68 * snap, 0.25 * snap)
			* GokuStyle.AnglesDeg(-22 * snap, -dirSign * 38 * snap, dirSign * 34 * snap),
		Waist = GokuStyle.AnglesDeg(-18 * snap, -dirSign * 26 * snap, dirSign * 22 * snap),
		Neck = GokuStyle.AnglesDeg(20 * snap, dirSign * 52 * snap, -dirSign * 22 * snap),
		RightShoulder = GokuStyle.AnglesDeg(if dirSign < 0 then 64 else -38, 14, dirSign * 42 * snap + 16),
		RightElbow = GokuStyle.ElbowBend(82),
		LeftShoulder = GokuStyle.AnglesDeg(if dirSign > 0 then 64 else -38, -14, dirSign * 42 * snap - 16),
		LeftElbow = GokuStyle.ElbowBend(82),
		RightHip = GokuStyle.AnglesDeg(42 * snap, 0, dirSign * 18 * snap + 10),
		RightKnee = GokuStyle.KneeBend(68 * snap),
		LeftHip = GokuStyle.AnglesDeg(-28 * snap, 0, dirSign * 18 * snap - 10),
		LeftKnee = GokuStyle.KneeBend(54 * snap),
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
