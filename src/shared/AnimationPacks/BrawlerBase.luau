--!strict

-- Pacote base de animações procedurais R6 (com articulação de cotovelos).
-- Novos kits de movimento podem copiar este módulo ou reaproveitar suas funções auxiliares.

export type JointMap = {
	RootJoint: Motor6D?,
	Neck: Motor6D?,
	RightShoulder: Motor6D?,
	LeftShoulder: Motor6D?,
	RightElbow: Motor6D?,
	LeftElbow: Motor6D?,
	RightHip: Motor6D?,
	LeftHip: Motor6D?,
}

export type PoseMap = { [Motor6D?]: CFrame }

local BrawlerBase = {}

-- Helpers reutilizáveis para montar novos pacotes de animação facilmente
function BrawlerBase.ElbowBend(degrees: number): CFrame
	return CFrame.Angles(math.rad(degrees), 0, 0)
end

function BrawlerBase.EaseOutQuart(t: number): number
	local inv = 1 - t
	return 1 - inv * inv * inv * inv
end

function BrawlerBase.EaseOutBack(t: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * ((t - 1) ^ 3) + c1 * ((t - 1) ^ 2)
end

function BrawlerBase.EaseInOutSine(t: number): number
	return -(math.cos(math.pi * t) - 1) / 2
end

function BrawlerBase.Idle(j: JointMap, now: number): PoseMap
	-- Boneco perfeitamente alinhado e simétrico quando parado
	local breath = math.sin(now * 2.2) * 1.5
	return {
		[j.RootJoint] = CFrame.new(0, 0, math.sin(now * 2.2) * 0.02),
		[j.Neck] = CFrame.identity,
		[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(breath)),
		[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(-breath)),
		[j.RightElbow] = BrawlerBase.ElbowBend(6),
		[j.LeftElbow] = BrawlerBase.ElbowBend(6),
		[j.RightHip] = CFrame.identity,
		[j.LeftHip] = CFrame.identity,
	}
end

function BrawlerBase.Walk(j: JointMap, now: number, speed: number): PoseMap
	local freq = 8.5
	local amp = math.clamp(speed / 16, 0.35, 1) * 34
	local swing = math.sin(now * freq) * amp
	local bob = math.abs(math.sin(now * freq)) * 0.05

	-- Cotovelo dobra um pouco mais quando o braço balança para frente
	local rightElbow = 16 + math.max(0, -swing) * 0.35
	local leftElbow = 16 + math.max(0, swing) * 0.35

	return {
		[j.RootJoint] = CFrame.new(0, 0, bob) * CFrame.Angles(math.rad(3), 0, math.rad(swing * 0.1)),
		[j.Neck] = CFrame.Angles(math.rad(-2), 0, math.rad(-swing * 0.1)),
		[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(-swing * 0.8)),
		[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(-swing * 0.8)),
		[j.RightElbow] = BrawlerBase.ElbowBend(rightElbow),
		[j.LeftElbow] = BrawlerBase.ElbowBend(leftElbow),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(swing)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(swing)),
	}
end

function BrawlerBase.Run(j: JointMap, now: number, _speed: number): PoseMap
	local freq = 14
	local swing = math.sin(now * freq) * 52
	local bounce = math.abs(math.sin(now * freq)) * 0.14 - 0.06

	local rightElbow = 78 + math.max(0, -swing) * 0.25
	local leftElbow = 78 + math.max(0, swing) * 0.25

	return {
		[j.RootJoint] = CFrame.new(0, 0, bounce) * CFrame.Angles(math.rad(18), 0, math.rad(swing * 0.16)),
		[j.Neck] = CFrame.Angles(math.rad(-14), 0, math.rad(-swing * 0.16)),
		[j.RightShoulder] = CFrame.Angles(math.rad(6), 0, math.rad(-swing * 0.95 + 12)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(6), 0, math.rad(-swing * 0.95 - 12)),
		[j.RightElbow] = BrawlerBase.ElbowBend(rightElbow),
		[j.LeftElbow] = BrawlerBase.ElbowBend(leftElbow),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(swing)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(swing)),
	}
end

function BrawlerBase.Jump(j: JointMap): PoseMap
	return {
		[j.RootJoint] = CFrame.Angles(math.rad(6), 0, 0),
		[j.Neck] = CFrame.Angles(math.rad(-4), 0, 0),
		[j.RightShoulder] = CFrame.Angles(math.rad(-12), 0, math.rad(110)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(-12), 0, math.rad(-110)),
		[j.RightElbow] = BrawlerBase.ElbowBend(28),
		[j.LeftElbow] = BrawlerBase.ElbowBend(28),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(24)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(12)),
	}
end

function BrawlerBase.Block(j: JointMap): PoseMap
	-- X simples com os braços na frente usando a dobra dos cotovelos
	return {
		[j.RootJoint] = CFrame.new(0, 0, -0.08) * CFrame.Angles(math.rad(6), 0, 0),
		[j.Neck] = CFrame.Angles(math.rad(-4), 0, 0),
		[j.RightShoulder] = CFrame.Angles(math.rad(36), math.rad(12), math.rad(62)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(36), math.rad(-12), math.rad(-54)),
		[j.RightElbow] = BrawlerBase.ElbowBend(78),
		[j.LeftElbow] = BrawlerBase.ElbowBend(78),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(-8)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(8)),
	}
end

function BrawlerBase.Dash(j: JointMap): PoseMap
	-- Braços e pernas jogados para trás durante o dash
	return {
		[j.RootJoint] = CFrame.new(0, 0.1, -0.18) * CFrame.Angles(math.rad(28), 0, 0),
		[j.Neck] = CFrame.Angles(math.rad(-20), 0, 0),
		[j.RightShoulder] = CFrame.Angles(math.rad(-8), 0, math.rad(-52)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(-8), 0, math.rad(52)),
		[j.RightElbow] = BrawlerBase.ElbowBend(22),
		[j.LeftElbow] = BrawlerBase.ElbowBend(22),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(-42)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(42)),
	}
end

function BrawlerBase.Stunned(j: JointMap, now: number): PoseMap
	local shake = math.sin(now * 40) * 6
	return {
		[j.RootJoint] = CFrame.Angles(math.rad(-22), math.rad(shake), 0),
		[j.Neck] = CFrame.Angles(math.rad(-18), 0, math.rad(-shake)),
		[j.RightShoulder] = CFrame.Angles(0, 0, math.rad(32)),
		[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(-32)),
		[j.RightElbow] = BrawlerBase.ElbowBend(35),
		[j.LeftElbow] = BrawlerBase.ElbowBend(35),
	}
end

function BrawlerBase.GetM1Keyframes(j: JointMap, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local neutralGuard: PoseMap = {
		[j.RootJoint] = CFrame.new(0, 0, -0.04) * CFrame.Angles(math.rad(5), 0, 0),
		[j.Neck] = CFrame.Angles(math.rad(-4), 0, 0),
		[j.RightShoulder] = CFrame.Angles(math.rad(12), 0, math.rad(35)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(12), 0, math.rad(-35)),
		[j.RightElbow] = BrawlerBase.ElbowBend(65),
		[j.LeftElbow] = BrawlerBase.ElbowBend(65),
	}

	if step == 1 then
		-- 1: Soco horizontal vindo da direita
		local windup: PoseMap = {
			[j.RootJoint] = CFrame.new(0, -0.1, -0.08) * CFrame.Angles(math.rad(4), 0, math.rad(34)),
			[j.Neck] = CFrame.Angles(0, 0, math.rad(-34)),
			[j.RightShoulder] = CFrame.Angles(math.rad(-28), math.rad(-14), math.rad(22)),
			[j.RightElbow] = BrawlerBase.ElbowBend(78),
			[j.LeftShoulder] = CFrame.Angles(math.rad(16), 0, math.rad(-54)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(75),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-16)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-14)),
		}
		local peak: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.35, -0.1) * CFrame.Angles(math.rad(14), 0, math.rad(-46)),
			[j.Neck] = CFrame.Angles(math.rad(-10), 0, math.rad(46)),
			[j.RightShoulder] = CFrame.Angles(math.rad(42), math.rad(20), math.rad(88)),
			[j.RightElbow] = BrawlerBase.ElbowBend(46),
			[j.LeftShoulder] = CFrame.Angles(math.rad(10), 0, math.rad(-24)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(70),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(22)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(16)),
		}
		local follow: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.2, -0.06) * CFrame.Angles(math.rad(8), 0, math.rad(-26)),
			[j.Neck] = CFrame.Angles(math.rad(-6), 0, math.rad(26)),
			[j.RightShoulder] = CFrame.Angles(math.rad(28), math.rad(10), math.rad(68)),
			[j.RightElbow] = BrawlerBase.ElbowBend(56),
			[j.LeftShoulder] = CFrame.Angles(math.rad(14), 0, math.rad(-34)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(70),
		}
		return neutralGuard, windup, peak, follow
	elseif step == 2 then
		-- 2: Soco horizontal vindo da esquerda
		local windup: PoseMap = {
			[j.RootJoint] = CFrame.new(0, -0.1, -0.08) * CFrame.Angles(math.rad(4), 0, math.rad(-36)),
			[j.Neck] = CFrame.Angles(0, 0, math.rad(36)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-28), math.rad(14), math.rad(-22)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(78),
			[j.RightShoulder] = CFrame.Angles(math.rad(16), 0, math.rad(54)),
			[j.RightElbow] = BrawlerBase.ElbowBend(75),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(14)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(16)),
		}
		local peak: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.35, -0.1) * CFrame.Angles(math.rad(14), 0, math.rad(48)),
			[j.Neck] = CFrame.Angles(math.rad(-10), 0, math.rad(-48)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(44), math.rad(-20), math.rad(-88)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(46),
			[j.RightShoulder] = CFrame.Angles(math.rad(10), 0, math.rad(24)),
			[j.RightElbow] = BrawlerBase.ElbowBend(70),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-16)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-22)),
		}
		local follow: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.2, -0.06) * CFrame.Angles(math.rad(8), 0, math.rad(28)),
			[j.Neck] = CFrame.Angles(math.rad(-6), 0, math.rad(-28)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(28), math.rad(-10), math.rad(-68)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(56),
			[j.RightShoulder] = CFrame.Angles(math.rad(14), 0, math.rad(34)),
			[j.RightElbow] = BrawlerBase.ElbowBend(70),
		}
		return neutralGuard, windup, peak, follow
	elseif step == 3 then
		-- 3: Gancho com a direita (uppercut com curvatura acentuada)
		local windup: PoseMap = {
			[j.RootJoint] = CFrame.new(0, -0.1, -0.26) * CFrame.Angles(math.rad(16), 0, math.rad(34)),
			[j.Neck] = CFrame.Angles(math.rad(-14), 0, math.rad(-34)),
			[j.RightShoulder] = CFrame.Angles(math.rad(-6), 0, math.rad(-30)),
			[j.RightElbow] = BrawlerBase.ElbowBend(96),
			[j.LeftShoulder] = CFrame.Angles(math.rad(18), 0, math.rad(-48)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(75),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-24)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-20)),
		}
		local peak: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.35, 0.12) * CFrame.Angles(math.rad(-10), math.rad(6), math.rad(-38)),
			[j.Neck] = CFrame.Angles(math.rad(8), 0, math.rad(38)),
			[j.RightShoulder] = CFrame.Angles(math.rad(18), math.rad(12), math.rad(126)),
			[j.RightElbow] = BrawlerBase.ElbowBend(88),
			[j.LeftShoulder] = CFrame.Angles(math.rad(8), 0, math.rad(-18)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(68),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(24)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(16)),
		}
		local follow: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.18, 0.04) * CFrame.Angles(math.rad(-4), 0, math.rad(-20)),
			[j.Neck] = CFrame.Angles(0, 0, math.rad(20)),
			[j.RightShoulder] = CFrame.Angles(math.rad(14), 0, math.rad(96)),
			[j.RightElbow] = BrawlerBase.ElbowBend(72),
			[j.LeftShoulder] = CFrame.Angles(math.rad(12), 0, math.rad(-32)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(68),
		}
		return neutralGuard, windup, peak, follow
	elseif step == 4 then
		-- 4: Soco na barriga vindo da esquerda
		local windup: PoseMap = {
			[j.RootJoint] = CFrame.new(0, -0.1, -0.22) * CFrame.Angles(math.rad(12), 0, math.rad(-38)),
			[j.Neck] = CFrame.Angles(math.rad(-10), 0, math.rad(38)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-12), 0, math.rad(-12)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(92),
			[j.RightShoulder] = CFrame.Angles(math.rad(18), 0, math.rad(52)),
			[j.RightElbow] = BrawlerBase.ElbowBend(78),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(20)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(22)),
		}
		local peak: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.4, -0.2) * CFrame.Angles(math.rad(24), math.rad(-6), math.rad(46)),
			[j.Neck] = CFrame.Angles(math.rad(-18), 0, math.rad(-46)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(22), math.rad(-14), math.rad(-62)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(58),
			[j.RightShoulder] = CFrame.Angles(math.rad(14), 0, math.rad(26)),
			[j.RightElbow] = BrawlerBase.ElbowBend(74),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-20)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-26)),
		}
		local follow: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.2, -0.12) * CFrame.Angles(math.rad(14), 0, math.rad(26)),
			[j.Neck] = CFrame.Angles(math.rad(-10), 0, math.rad(-26)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(16), 0, math.rad(-48)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(64),
			[j.RightShoulder] = CFrame.Angles(math.rad(14), 0, math.rad(36)),
			[j.RightElbow] = BrawlerBase.ElbowBend(68),
		}
		return neutralGuard, windup, peak, follow
	else
		-- 5: Finisher - Soco reto potente com a direita (arremessa para trás)
		local windup: PoseMap = {
			[j.RootJoint] = CFrame.new(0, -0.2, -0.18) * CFrame.Angles(math.rad(-8), 0, math.rad(46)),
			[j.Neck] = CFrame.Angles(math.rad(6), 0, math.rad(-46)),
			[j.RightShoulder] = CFrame.Angles(math.rad(-6), 0, math.rad(-26)),
			[j.RightElbow] = BrawlerBase.ElbowBend(104),
			[j.LeftShoulder] = CFrame.Angles(math.rad(20), 0, math.rad(-68)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(60),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-26)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-22)),
		}
		local peak: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.55, -0.14) * CFrame.Angles(math.rad(22), 0, math.rad(-56)),
			[j.Neck] = CFrame.Angles(math.rad(-16), 0, math.rad(56)),
			[j.RightShoulder] = CFrame.Angles(math.rad(8), math.rad(10), math.rad(94)),
			[j.RightElbow] = BrawlerBase.ElbowBend(12),
			[j.LeftShoulder] = CFrame.Angles(0, 0, math.rad(38)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(65),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(28)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(22)),
		}
		local follow: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.3, -0.1) * CFrame.Angles(math.rad(14), 0, math.rad(-32)),
			[j.Neck] = CFrame.Angles(math.rad(-10), 0, math.rad(32)),
			[j.RightShoulder] = CFrame.Angles(math.rad(10), 0, math.rad(76)),
			[j.RightElbow] = BrawlerBase.ElbowBend(28),
			[j.LeftShoulder] = CFrame.Angles(math.rad(8), 0, math.rad(-20)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(65),
		}
		return neutralGuard, windup, peak, follow
	end
end

return BrawlerBase
