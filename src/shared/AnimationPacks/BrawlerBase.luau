--!strict

-- Pacote base de animações procedurais R15 (com cintura, cotovelos, punhos, joelhos e tornozelos).
-- Eixos R15 padrão: +X = Direita, +Y = Cima, +Z = Trás (-Z = Frente).

export type JointMap = {
	Root: Motor6D?,
	Waist: Motor6D?,
	Neck: Motor6D?,
	RightShoulder: Motor6D?,
	RightElbow: Motor6D?,
	RightWrist: Motor6D?,
	LeftShoulder: Motor6D?,
	LeftElbow: Motor6D?,
	LeftWrist: Motor6D?,
	RightHip: Motor6D?,
	RightKnee: Motor6D?,
	RightAnkle: Motor6D?,
	LeftHip: Motor6D?,
	LeftKnee: Motor6D?,
	LeftAnkle: Motor6D?,
}

export type PoseMap = { [Motor6D?]: CFrame }

local BrawlerBase = {}

-- Helpers reutilizáveis para outros pacotes de animação
function BrawlerBase.AnglesDeg(rx: number, ry: number, rz: number): CFrame
	return CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
end

function BrawlerBase.ElbowBend(degrees: number): CFrame
	-- No R15, +rx dobra o antebraço para frente/cima
	return CFrame.Angles(math.rad(degrees), 0, 0)
end

function BrawlerBase.KneeBend(degrees: number): CFrame
	-- No R15, -rx dobra a canela para trás (joelho humano)
	return CFrame.Angles(math.rad(-degrees), 0, 0)
end

function BrawlerBase.EaseOutCubic(t: number): number
	local inv = 1 - t
	return 1 - inv * inv * inv
end

function BrawlerBase.EaseOutQuint(t: number): number
	local inv = 1 - t
	return 1 - inv * inv * inv * inv * inv
end

function BrawlerBase.EaseInOutSine(t: number): number
	return -(math.cos(math.pi * t) - 1) / 2
end

function BrawlerBase.EaseInOutCubic(t: number): number
	if t < 0.5 then
		return 4 * t * t * t
	end
	return 1 - ((-2 * t + 2) ^ 3) / 2
end

function BrawlerBase.Idle(j: JointMap, now: number): PoseMap
	-- Postura natural alinhada com respiração suave e joelhos levemente relaxados
	local breath = math.sin(now * 2.1)
	local bob = breath * 0.03
	return {
		[j.Root] = CFrame.new(0, bob, 0) * BrawlerBase.AnglesDeg(-2, 0, 0),
		[j.Waist] = BrawlerBase.AnglesDeg(-2 + breath * 1.2, 0, 0),
		[j.Neck] = BrawlerBase.AnglesDeg(3 - breath * 0.8, 0, 0),
		[j.RightShoulder] = BrawlerBase.AnglesDeg(2, 0, 4 + breath * 1.0),
		[j.RightElbow] = BrawlerBase.ElbowBend(16 + breath * 1.5),
		[j.RightWrist] = BrawlerBase.AnglesDeg(0, 6, -4),
		[j.LeftShoulder] = BrawlerBase.AnglesDeg(2, 0, -4 - breath * 1.0),
		[j.LeftElbow] = BrawlerBase.ElbowBend(16 + breath * 1.5),
		[j.LeftWrist] = BrawlerBase.AnglesDeg(0, -6, 4),
		[j.RightHip] = BrawlerBase.AnglesDeg(3, 0, 2),
		[j.RightKnee] = BrawlerBase.KneeBend(6),
		[j.RightAnkle] = BrawlerBase.AnglesDeg(3, 0, 0),
		[j.LeftHip] = BrawlerBase.AnglesDeg(3, 0, -2),
		[j.LeftKnee] = BrawlerBase.KneeBend(6),
		[j.LeftAnkle] = BrawlerBase.AnglesDeg(3, 0, 0),
	}
end

function BrawlerBase.Walk(j: JointMap, now: number, speed: number): PoseMap
	local cadence = 6.2 * math.clamp(speed / 16, 0.5, 1.15)
	local phase = now * cadence
	local strideSin = math.sin(phase)
	local strideCos = math.cos(phase)
	local armWave = math.sin(phase - 0.25)

	local rightHip = strideSin * 28 + 3
	local leftHip = -strideSin * 28 + 3

	-- Joelho dobra naturalmente quando a perna avança no ar e apoia quase reta no chão
	local rightKnee = 8 + math.max(0, strideCos) * 34 + math.max(0, -strideSin) * 14
	local leftKnee = 8 + math.max(0, -strideCos) * 34 + math.max(0, strideSin) * 14

	local rightAnkle = -strideSin * 12 + math.max(0, strideCos) * 8
	local leftAnkle = strideSin * 12 + math.max(0, -strideCos) * 8

	local hipYaw = strideSin * 5
	local waistYaw = -strideSin * 9
	local bob = (1 - math.cos(phase * 2)) * 0.05 - 0.04

	return {
		[j.Root] = CFrame.new(0, bob, 0) * BrawlerBase.AnglesDeg(-4, hipYaw, 0),
		[j.Waist] = BrawlerBase.AnglesDeg(-4, waistYaw, 0),
		[j.Neck] = BrawlerBase.AnglesDeg(6, -waistYaw * 0.5, 0),
		[j.RightShoulder] = BrawlerBase.AnglesDeg(-armWave * 20 + 2, 0, 5),
		[j.RightElbow] = BrawlerBase.ElbowBend(18 + math.max(0, -armWave) * 20),
		[j.RightWrist] = BrawlerBase.AnglesDeg(0, 6, 0),
		[j.LeftShoulder] = BrawlerBase.AnglesDeg(armWave * 20 + 2, 0, -5),
		[j.LeftElbow] = BrawlerBase.ElbowBend(18 + math.max(0, armWave) * 20),
		[j.LeftWrist] = BrawlerBase.AnglesDeg(0, -6, 0),
		[j.RightHip] = BrawlerBase.AnglesDeg(rightHip, 0, 1.5),
		[j.RightKnee] = BrawlerBase.KneeBend(rightKnee),
		[j.RightAnkle] = BrawlerBase.AnglesDeg(rightAnkle, 0, 0),
		[j.LeftHip] = BrawlerBase.AnglesDeg(leftHip, 0, -1.5),
		[j.LeftKnee] = BrawlerBase.KneeBend(leftKnee),
		[j.LeftAnkle] = BrawlerBase.AnglesDeg(leftAnkle, 0, 0),
	}
end

function BrawlerBase.Run(j: JointMap, now: number, _speed: number): PoseMap
	-- Corrida fluida estilo anime/humano: coluna inclinada (~34° somando Root+Waist), joelhos ativos e braços compactos
	local phase = now * 9.5
	local legSin = math.sin(phase)
	local legCos = math.cos(phase)
	local armSin = math.sin(phase - 0.25)

	local rightHip = legSin * 44 + 8
	local leftHip = -legSin * 44 + 8

	-- Joelho sobe na passada frontal e flexiona na impulsão traseira
	local rightKnee = 16 + math.max(0, legCos) * 48 + math.max(0, -legSin) * 32
	local leftKnee = 16 + math.max(0, -legCos) * 48 + math.max(0, legSin) * 32

	local rightAnkle = -legSin * 16 + math.max(0, legCos) * 12
	local leftAnkle = legSin * 16 + math.max(0, -legCos) * 12

	-- Braços humanos: cotovelos dobrados (~84°-108°) e balanço suave compacto
	local rightShoulder = -armSin * 28 + 6
	local leftShoulder = armSin * 28 + 6
	local rightElbow = 86 + math.max(0, -armSin) * 22
	local leftElbow = 86 + math.max(0, armSin) * 22

	local hipYaw = legSin * 8
	local waistYaw = -armSin * 14
	local bounce = -math.cos(phase * 2) * 0.1 - 0.08

	return {
		[j.Root] = CFrame.new(0, bounce, 0) * BrawlerBase.AnglesDeg(-12, hipYaw, 0),
		[j.Waist] = BrawlerBase.AnglesDeg(-22, waistYaw, 0),
		[j.Neck] = BrawlerBase.AnglesDeg(28, -waistYaw * 0.6, 0),
		[j.RightShoulder] = BrawlerBase.AnglesDeg(rightShoulder, 8, 6 - math.max(0, -armSin) * 8),
		[j.RightElbow] = BrawlerBase.ElbowBend(rightElbow),
		[j.RightWrist] = BrawlerBase.AnglesDeg(6, 10, 0),
		[j.LeftShoulder] = BrawlerBase.AnglesDeg(leftShoulder, -8, -6 + math.max(0, armSin) * 8),
		[j.LeftElbow] = BrawlerBase.ElbowBend(leftElbow),
		[j.LeftWrist] = BrawlerBase.AnglesDeg(6, -10, 0),
		[j.RightHip] = BrawlerBase.AnglesDeg(rightHip, 0, 2),
		[j.RightKnee] = BrawlerBase.KneeBend(rightKnee),
		[j.RightAnkle] = BrawlerBase.AnglesDeg(rightAnkle, 0, 0),
		[j.LeftHip] = BrawlerBase.AnglesDeg(leftHip, 0, -2),
		[j.LeftKnee] = BrawlerBase.KneeBend(leftKnee),
		[j.LeftAnkle] = BrawlerBase.AnglesDeg(leftAnkle, 0, 0),
	}
end

function BrawlerBase.Jump(j: JointMap): PoseMap
	return {
		[j.Root] = BrawlerBase.AnglesDeg(-6, 0, 0),
		[j.Waist] = BrawlerBase.AnglesDeg(-6, 8, 0),
		[j.Neck] = BrawlerBase.AnglesDeg(10, -8, 0),
		[j.RightShoulder] = BrawlerBase.AnglesDeg(36, 0, 26),
		[j.RightElbow] = BrawlerBase.ElbowBend(48),
		[j.LeftShoulder] = BrawlerBase.AnglesDeg(-18, 0, -24),
		[j.LeftElbow] = BrawlerBase.ElbowBend(56),
		[j.RightHip] = BrawlerBase.AnglesDeg(48, 0, 4),
		[j.RightKnee] = BrawlerBase.KneeBend(78),
		[j.RightAnkle] = BrawlerBase.AnglesDeg(-18, 0, 0),
		[j.LeftHip] = BrawlerBase.AnglesDeg(-16, 0, -4),
		[j.LeftKnee] = BrawlerBase.KneeBend(28),
		[j.LeftAnkle] = BrawlerBase.AnglesDeg(-22, 0, 0),
	}
end

function BrawlerBase.Block(j: JointMap): PoseMap
	-- X simples e firme com os antebraços na frente do rosto/peito
	return {
		[j.Root] = CFrame.new(0, -0.22, 0.05) * BrawlerBase.AnglesDeg(-6, 10, 0),
		[j.Waist] = BrawlerBase.AnglesDeg(-10, -10, 0),
		[j.Neck] = BrawlerBase.AnglesDeg(12, 0, 0),
		[j.RightShoulder] = BrawlerBase.AnglesDeg(54, 24, -34),
		[j.RightElbow] = BrawlerBase.ElbowBend(88),
		[j.RightWrist] = BrawlerBase.AnglesDeg(8, 12, 0),
		[j.LeftShoulder] = BrawlerBase.AnglesDeg(50, -24, 34),
		[j.LeftElbow] = BrawlerBase.ElbowBend(88),
		[j.LeftWrist] = BrawlerBase.AnglesDeg(8, -12, 0),
		[j.RightHip] = BrawlerBase.AnglesDeg(18, 0, 6),
		[j.RightKnee] = BrawlerBase.KneeBend(26),
		[j.RightAnkle] = BrawlerBase.AnglesDeg(8, 0, 0),
		[j.LeftHip] = BrawlerBase.AnglesDeg(-14, 0, -6),
		[j.LeftKnee] = BrawlerBase.KneeBend(22),
		[j.LeftAnkle] = BrawlerBase.AnglesDeg(-6, 0, 0),
	}
end

function BrawlerBase.Dash(j: JointMap): PoseMap
	-- Braços e pernas jogados para trás durante o dash com coluna bem inclinada
	return {
		[j.Root] = CFrame.new(0, -0.18, 0) * BrawlerBase.AnglesDeg(-18, 0, 0),
		[j.Waist] = BrawlerBase.AnglesDeg(-24, 0, 0),
		[j.Neck] = BrawlerBase.AnglesDeg(34, 0, 0),
		[j.RightShoulder] = BrawlerBase.AnglesDeg(-54, -10, 16),
		[j.RightElbow] = BrawlerBase.ElbowBend(22),
		[j.LeftShoulder] = BrawlerBase.AnglesDeg(-54, 10, -16),
		[j.LeftElbow] = BrawlerBase.ElbowBend(22),
		[j.RightHip] = BrawlerBase.AnglesDeg(-34, 0, 4),
		[j.RightKnee] = BrawlerBase.KneeBend(28),
		[j.RightAnkle] = BrawlerBase.AnglesDeg(-24, 0, 0),
		[j.LeftHip] = BrawlerBase.AnglesDeg(22, 0, -4),
		[j.LeftKnee] = BrawlerBase.KneeBend(54),
		[j.LeftAnkle] = BrawlerBase.AnglesDeg(-20, 0, 0),
	}
end

function BrawlerBase.Stunned(j: JointMap, now: number): PoseMap
	local shake = math.sin(now * 28) * 6
	return {
		[j.Root] = CFrame.new(0, -0.08, 0.06) * BrawlerBase.AnglesDeg(10, shake, 0),
		[j.Waist] = BrawlerBase.AnglesDeg(14, -shake * 0.5, 0),
		[j.Neck] = BrawlerBase.AnglesDeg(14, -shake, 0),
		[j.RightShoulder] = BrawlerBase.AnglesDeg(-12, 0, 28),
		[j.RightElbow] = BrawlerBase.ElbowBend(38),
		[j.LeftShoulder] = BrawlerBase.AnglesDeg(-12, 0, -28),
		[j.LeftElbow] = BrawlerBase.ElbowBend(38),
		[j.RightHip] = BrawlerBase.AnglesDeg(10, 0, 4),
		[j.RightKnee] = BrawlerBase.KneeBend(18),
		[j.LeftHip] = BrawlerBase.AnglesDeg(-6, 0, -4),
		[j.LeftKnee] = BrawlerBase.KneeBend(14),
	}
end

function BrawlerBase.GetM1Keyframes(j: JointMap, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local neutralGuard: PoseMap = {
		[j.Root] = CFrame.new(0, -0.14, 0) * BrawlerBase.AnglesDeg(-4, 18, 0),
		[j.Waist] = BrawlerBase.AnglesDeg(-8, -10, 0),
		[j.Neck] = BrawlerBase.AnglesDeg(10, -8, 0),
		[j.RightShoulder] = BrawlerBase.AnglesDeg(36, 12, -10),
		[j.RightElbow] = BrawlerBase.ElbowBend(82),
		[j.LeftShoulder] = BrawlerBase.AnglesDeg(42, -12, 10),
		[j.LeftElbow] = BrawlerBase.ElbowBend(86),
		[j.RightHip] = BrawlerBase.AnglesDeg(-14, 0, 5),
		[j.RightKnee] = BrawlerBase.KneeBend(22),
		[j.LeftHip] = BrawlerBase.AnglesDeg(18, 0, -5),
		[j.LeftKnee] = BrawlerBase.KneeBend(20),
	}

	if step == 1 then
		-- 1: Soco horizontal vindo da direita
		local windup: PoseMap = {
			[j.Root] = CFrame.new(0, -0.18, 0.08) * BrawlerBase.AnglesDeg(-4, -20, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-8, -26, 0),
			[j.Neck] = BrawlerBase.AnglesDeg(10, 40, 0),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(24, -14, 52),
			[j.RightElbow] = BrawlerBase.ElbowBend(78),
			[j.RightWrist] = BrawlerBase.AnglesDeg(0, 12, 0),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(42, -14, 14),
			[j.LeftElbow] = BrawlerBase.ElbowBend(92),
			[j.RightHip] = BrawlerBase.AnglesDeg(-16, 0, 8),
			[j.RightKnee] = BrawlerBase.KneeBend(24),
			[j.LeftHip] = BrawlerBase.AnglesDeg(20, 0, -6),
			[j.LeftKnee] = BrawlerBase.KneeBend(22),
		}
		local peak: PoseMap = {
			[j.Root] = CFrame.new(0, -0.12, -0.18) * BrawlerBase.AnglesDeg(-8, 22, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-12, 32, 0),
			[j.Neck] = BrawlerBase.AnglesDeg(16, -48, 0),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(86, 28, -42),
			[j.RightElbow] = BrawlerBase.ElbowBend(48),
			[j.RightWrist] = BrawlerBase.AnglesDeg(0, 20, -10),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(12, -10, -10),
			[j.LeftElbow] = BrawlerBase.ElbowBend(96),
			[j.RightHip] = BrawlerBase.AnglesDeg(22, 0, 6),
			[j.RightKnee] = BrawlerBase.KneeBend(26),
			[j.LeftHip] = BrawlerBase.AnglesDeg(-18, 0, -6),
			[j.LeftKnee] = BrawlerBase.KneeBend(14),
		}
		local follow: PoseMap = {
			[j.Root] = CFrame.new(0, -0.10, -0.14) * BrawlerBase.AnglesDeg(-6, 26, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-10, 38, 0),
			[j.Neck] = BrawlerBase.AnglesDeg(14, -54, 0),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(82, 32, -54),
			[j.RightElbow] = BrawlerBase.ElbowBend(56),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(22, -10, 4),
			[j.LeftElbow] = BrawlerBase.ElbowBend(88),
			[j.RightHip] = BrawlerBase.AnglesDeg(18, 0, 6),
			[j.RightKnee] = BrawlerBase.KneeBend(22),
			[j.LeftHip] = BrawlerBase.AnglesDeg(-14, 0, -6),
			[j.LeftKnee] = BrawlerBase.KneeBend(14),
		}
		return neutralGuard, windup, peak, follow
	elseif step == 2 then
		-- 2: Soco horizontal vindo da esquerda
		local windup: PoseMap = {
			[j.Root] = CFrame.new(0, -0.18, 0.08) * BrawlerBase.AnglesDeg(-4, 22, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-8, 26, 0),
			[j.Neck] = BrawlerBase.AnglesDeg(10, -42, 0),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(24, 14, -52),
			[j.LeftElbow] = BrawlerBase.ElbowBend(78),
			[j.LeftWrist] = BrawlerBase.AnglesDeg(0, -12, 0),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(42, 14, -14),
			[j.RightElbow] = BrawlerBase.ElbowBend(92),
			[j.RightHip] = BrawlerBase.AnglesDeg(20, 0, 6),
			[j.RightKnee] = BrawlerBase.KneeBend(22),
			[j.LeftHip] = BrawlerBase.AnglesDeg(-16, 0, -8),
			[j.LeftKnee] = BrawlerBase.KneeBend(24),
		}
		local peak: PoseMap = {
			[j.Root] = CFrame.new(0, -0.12, -0.18) * BrawlerBase.AnglesDeg(-8, -22, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-12, -32, 0),
			[j.Neck] = BrawlerBase.AnglesDeg(16, 48, 0),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(86, -28, 42),
			[j.LeftElbow] = BrawlerBase.ElbowBend(48),
			[j.LeftWrist] = BrawlerBase.AnglesDeg(0, -20, 10),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(12, 10, 10),
			[j.RightElbow] = BrawlerBase.ElbowBend(96),
			[j.RightHip] = BrawlerBase.AnglesDeg(-18, 0, 6),
			[j.RightKnee] = BrawlerBase.KneeBend(14),
			[j.LeftHip] = BrawlerBase.AnglesDeg(22, 0, -6),
			[j.LeftKnee] = BrawlerBase.KneeBend(26),
		}
		local follow: PoseMap = {
			[j.Root] = CFrame.new(0, -0.10, -0.14) * BrawlerBase.AnglesDeg(-6, -26, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-10, -38, 0),
			[j.Neck] = BrawlerBase.AnglesDeg(14, 54, 0),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(82, -32, 54),
			[j.LeftElbow] = BrawlerBase.ElbowBend(56),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(22, 10, -4),
			[j.RightElbow] = BrawlerBase.ElbowBend(88),
			[j.RightHip] = BrawlerBase.AnglesDeg(-14, 0, 6),
			[j.RightKnee] = BrawlerBase.KneeBend(14),
			[j.LeftHip] = BrawlerBase.AnglesDeg(18, 0, -6),
			[j.LeftKnee] = BrawlerBase.KneeBend(22),
		}
		return neutralGuard, windup, peak, follow
	elseif step == 3 then
		-- 3: Gancho com a direita (uppercut saindo de baixo para cima)
		local windup: PoseMap = {
			[j.Root] = CFrame.new(0, -0.44, 0.04) * BrawlerBase.AnglesDeg(-10, -16, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-18, -22, -8),
			[j.Neck] = BrawlerBase.AnglesDeg(22, 34, 6),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(-18, -8, 18),
			[j.RightElbow] = BrawlerBase.ElbowBend(102),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(46, -16, 12),
			[j.LeftElbow] = BrawlerBase.ElbowBend(92),
			[j.RightHip] = BrawlerBase.AnglesDeg(34, 0, 8),
			[j.RightKnee] = BrawlerBase.KneeBend(56),
			[j.LeftHip] = BrawlerBase.AnglesDeg(20, 0, -8),
			[j.LeftKnee] = BrawlerBase.KneeBend(44),
		}
		local peak: PoseMap = {
			[j.Root] = CFrame.new(0, 0.14, -0.18) * BrawlerBase.AnglesDeg(4, 18, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(8, 24, 6),
			[j.Neck] = BrawlerBase.AnglesDeg(-8, -36, 0),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(124, 16, -16),
			[j.RightElbow] = BrawlerBase.ElbowBend(88),
			[j.RightWrist] = BrawlerBase.AnglesDeg(12, 0, 0),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(8, -10, -12),
			[j.LeftElbow] = BrawlerBase.ElbowBend(92),
			[j.RightHip] = BrawlerBase.AnglesDeg(14, 0, 6),
			[j.RightKnee] = BrawlerBase.KneeBend(12),
			[j.LeftHip] = BrawlerBase.AnglesDeg(-16, 0, -6),
			[j.LeftKnee] = BrawlerBase.KneeBend(14),
		}
		local follow: PoseMap = {
			[j.Root] = CFrame.new(0, 0.06, -0.12) * BrawlerBase.AnglesDeg(2, 22, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(4, 28, 4),
			[j.Neck] = BrawlerBase.AnglesDeg(-4, -42, 0),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(136, 16, -18),
			[j.RightElbow] = BrawlerBase.ElbowBend(78),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(20, -10, 6),
			[j.LeftElbow] = BrawlerBase.ElbowBend(86),
			[j.RightHip] = BrawlerBase.AnglesDeg(10, 0, 6),
			[j.RightKnee] = BrawlerBase.KneeBend(12),
			[j.LeftHip] = BrawlerBase.AnglesDeg(-12, 0, -6),
			[j.LeftKnee] = BrawlerBase.KneeBend(12),
		}
		return neutralGuard, windup, peak, follow
	elseif step == 4 then
		-- 4: Soco na barriga vindo da esquerda
		local windup: PoseMap = {
			[j.Root] = CFrame.new(0, -0.28, 0.06) * BrawlerBase.AnglesDeg(-8, 18, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-14, 26, 6),
			[j.Neck] = BrawlerBase.AnglesDeg(18, -38, 0),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(-14, 10, -34),
			[j.LeftElbow] = BrawlerBase.ElbowBend(94),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(44, 14, -12),
			[j.RightElbow] = BrawlerBase.ElbowBend(90),
			[j.RightHip] = BrawlerBase.AnglesDeg(24, 0, 8),
			[j.RightKnee] = BrawlerBase.KneeBend(34),
			[j.LeftHip] = BrawlerBase.AnglesDeg(-10, 0, -8),
			[j.LeftKnee] = BrawlerBase.KneeBend(30),
		}
		local peak: PoseMap = {
			[j.Root] = CFrame.new(0, -0.22, -0.22) * BrawlerBase.AnglesDeg(-12, -20, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-18, -30, -6),
			[j.Neck] = BrawlerBase.AnglesDeg(24, 44, 0),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(60, -22, 26),
			[j.LeftElbow] = BrawlerBase.ElbowBend(64),
			[j.LeftWrist] = BrawlerBase.AnglesDeg(6, -14, 0),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(14, 10, 12),
			[j.RightElbow] = BrawlerBase.ElbowBend(92),
			[j.RightHip] = BrawlerBase.AnglesDeg(-18, 0, 6),
			[j.RightKnee] = BrawlerBase.KneeBend(22),
			[j.LeftHip] = BrawlerBase.AnglesDeg(28, 0, -6),
			[j.LeftKnee] = BrawlerBase.KneeBend(34),
		}
		local follow: PoseMap = {
			[j.Root] = CFrame.new(0, -0.18, -0.18) * BrawlerBase.AnglesDeg(-10, -24, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-15, -36, -6),
			[j.Neck] = BrawlerBase.AnglesDeg(20, 50, 0),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(66, -24, 34),
			[j.LeftElbow] = BrawlerBase.ElbowBend(56),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(24, 10, -6),
			[j.RightElbow] = BrawlerBase.ElbowBend(84),
			[j.RightHip] = BrawlerBase.AnglesDeg(-14, 0, 6),
			[j.RightKnee] = BrawlerBase.KneeBend(18),
			[j.LeftHip] = BrawlerBase.AnglesDeg(22, 0, -6),
			[j.LeftKnee] = BrawlerBase.KneeBend(28),
		}
		return neutralGuard, windup, peak, follow
	else
		-- 5: Finisher - Soco reto potente com a direita (arremessa o adversário para trás)
		local windup: PoseMap = {
			[j.Root] = CFrame.new(0, -0.22, 0.16) * BrawlerBase.AnglesDeg(4, -24, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-6, -34, 0),
			[j.Neck] = BrawlerBase.AnglesDeg(6, 48, 0),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(-42, -10, 14),
			[j.RightElbow] = BrawlerBase.ElbowBend(110),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(66, -8, -8),
			[j.LeftElbow] = BrawlerBase.ElbowBend(28),
			[j.RightHip] = BrawlerBase.AnglesDeg(-24, 0, 8),
			[j.RightKnee] = BrawlerBase.KneeBend(32),
			[j.LeftHip] = BrawlerBase.AnglesDeg(24, 0, -8),
			[j.LeftKnee] = BrawlerBase.KneeBend(28),
		}
		local peak: PoseMap = {
			[j.Root] = CFrame.new(0, -0.10, -0.36) * BrawlerBase.AnglesDeg(-12, 26, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-18, 36, 0),
			[j.Neck] = BrawlerBase.AnglesDeg(24, -52, 0),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(90, 14, -10),
			[j.RightElbow] = BrawlerBase.ElbowBend(8),
			[j.RightWrist] = BrawlerBase.AnglesDeg(8, 0, 0),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(-34, 0, -14),
			[j.LeftElbow] = BrawlerBase.ElbowBend(56),
			[j.RightHip] = BrawlerBase.AnglesDeg(34, 0, 8),
			[j.RightKnee] = BrawlerBase.KneeBend(36),
			[j.LeftHip] = BrawlerBase.AnglesDeg(-36, 0, -8),
			[j.LeftKnee] = BrawlerBase.KneeBend(12),
		}
		local follow: PoseMap = {
			[j.Root] = CFrame.new(0, -0.10, -0.28) * BrawlerBase.AnglesDeg(-10, 22, 0),
			[j.Waist] = BrawlerBase.AnglesDeg(-14, 32, 0),
			[j.Neck] = BrawlerBase.AnglesDeg(20, -46, 0),
			[j.RightShoulder] = BrawlerBase.AnglesDeg(92, 14, -12),
			[j.RightElbow] = BrawlerBase.ElbowBend(12),
			[j.LeftShoulder] = BrawlerBase.AnglesDeg(-14, 0, -10),
			[j.LeftElbow] = BrawlerBase.ElbowBend(68),
			[j.RightHip] = BrawlerBase.AnglesDeg(28, 0, 8),
			[j.RightKnee] = BrawlerBase.KneeBend(28),
			[j.LeftHip] = BrawlerBase.AnglesDeg(-28, 0, -8),
			[j.LeftKnee] = BrawlerBase.KneeBend(12),
		}
		return neutralGuard, windup, peak, follow
	end
end

return BrawlerBase
