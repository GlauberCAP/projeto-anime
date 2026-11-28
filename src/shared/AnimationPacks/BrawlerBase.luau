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

function BrawlerBase.EaseOutCubic(t: number): number
	local inv = 1 - t
	return 1 - inv * inv * inv
end

function BrawlerBase.EaseOutQuart(t: number): number
	local inv = 1 - t
	return 1 - inv * inv * inv * inv
end

function BrawlerBase.EaseOutQuint(t: number): number
	local inv = 1 - t
	return 1 - inv * inv * inv * inv * inv
end

function BrawlerBase.EaseOutBack(t: number): number
	local c1 = 1.2
	local c3 = c1 + 1
	return 1 + c3 * ((t - 1) ^ 3) + c1 * ((t - 1) ^ 2)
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
	-- Boneco alinhado e simétrico com respiração suave e natural
	local breath = math.sin(now * 2.0) * 1.4
	local bob = math.sin(now * 2.0) * 0.02
	return {
		[j.RootJoint] = CFrame.new(0, 0, bob),
		[j.Neck] = CFrame.Angles(math.rad(-breath * 0.5), 0, 0),
		[j.RightShoulder] = CFrame.Angles(math.rad(-2), 0, math.rad(breath)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(-2), 0, math.rad(-breath)),
		[j.RightElbow] = BrawlerBase.ElbowBend(8 + breath * 0.8),
		[j.LeftElbow] = BrawlerBase.ElbowBend(8 + breath * 0.8),
		[j.RightHip] = CFrame.identity,
		[j.LeftHip] = CFrame.identity,
	}
end

function BrawlerBase.Walk(j: JointMap, now: number, speed: number): PoseMap
	local cadence = 6.2 * math.clamp(speed / 16, 0.5, 1.15)
	local phase = now * cadence
	local legSwing = math.sin(phase) * 28
	-- Braços seguem o movimento com leve atraso de fase e amplitude suave (mais humana)
	local armSwing = math.sin(phase - 0.25) * 18
	local torsoYaw = math.sin(phase) * 4.5
	local bob = (1 - math.cos(phase * 2)) * 0.03

	local rightElbow = 16 + math.max(0, -armSwing) * 0.65
	local leftElbow = 16 + math.max(0, armSwing) * 0.65

	return {
		[j.RootJoint] = CFrame.new(0, 0, bob) * CFrame.Angles(math.rad(6), 0, math.rad(torsoYaw)),
		[j.Neck] = CFrame.Angles(math.rad(-4), 0, math.rad(-torsoYaw)),
		[j.RightShoulder] = CFrame.Angles(math.rad(-4), 0, math.rad(-armSwing)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(-4), 0, math.rad(-armSwing)),
		[j.RightElbow] = BrawlerBase.ElbowBend(rightElbow),
		[j.LeftElbow] = BrawlerBase.ElbowBend(leftElbow),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(legSwing)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(legSwing)),
	}
end

function BrawlerBase.Run(j: JointMap, now: number, _speed: number): PoseMap
	-- Corrida atlética e fluida: coluna bem inclinada (~32°), cadência natural e braços compactos (sem balanço brusco)
	local phase = now * 9.5
	local legWave = math.sin(phase)
	local armWave = math.sin(phase - 0.28)

	local rightLeg = legWave * 42 + 4
	local leftLeg = legWave * 42 - 4

	-- Braço humano dobrado: balança de forma compacta na altura do peito/quadril (sem jogar longe demais)
	local rightArm = -armWave * 24 + 8
	local leftArm = -armWave * 24 - 8
	local rightElbow = 88 + math.max(0, -armWave) * 20
	local leftElbow = 88 + math.max(0, armWave) * 20

	local torsoYaw = armWave * 9
	local bounce = math.sin(phase * 2 - math.pi / 2) * 0.07 + 0.04

	return {
		[j.RootJoint] = CFrame.new(0, 0, bounce) * CFrame.Angles(math.rad(32), 0, math.rad(torsoYaw)),
		[j.Neck] = CFrame.Angles(math.rad(-24), 0, math.rad(-torsoYaw * 0.9)),
		[j.RightShoulder] = CFrame.Angles(math.rad(8), math.rad(6), math.rad(rightArm)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(8), math.rad(-6), math.rad(leftArm)),
		[j.RightElbow] = BrawlerBase.ElbowBend(rightElbow),
		[j.LeftElbow] = BrawlerBase.ElbowBend(leftElbow),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(rightLeg)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(leftLeg)),
	}
end

function BrawlerBase.Jump(j: JointMap): PoseMap
	return {
		[j.RootJoint] = CFrame.Angles(math.rad(8), 0, 0),
		[j.Neck] = CFrame.Angles(math.rad(-6), 0, 0),
		[j.RightShoulder] = CFrame.Angles(math.rad(-14), 0, math.rad(78)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(-14), 0, math.rad(-78)),
		[j.RightElbow] = BrawlerBase.ElbowBend(34),
		[j.LeftElbow] = BrawlerBase.ElbowBend(34),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(26)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(14)),
	}
end

function BrawlerBase.Block(j: JointMap): PoseMap
	-- X simples com os braços na frente usando a dobra dos cotovelos
	return {
		[j.RootJoint] = CFrame.new(0, 0, 0.1) * CFrame.Angles(math.rad(10), 0, 0),
		[j.Neck] = CFrame.Angles(math.rad(-8), 0, 0),
		[j.RightShoulder] = CFrame.Angles(math.rad(42), math.rad(14), math.rad(58)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(42), math.rad(-14), math.rad(-50)),
		[j.RightElbow] = BrawlerBase.ElbowBend(82),
		[j.LeftElbow] = BrawlerBase.ElbowBend(82),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(-14)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(14)),
	}
end

function BrawlerBase.Dash(j: JointMap): PoseMap
	-- Braços e pernas jogados para trás durante o dash com coluna bem inclinada
	return {
		[j.RootJoint] = CFrame.new(0, 0.05, 0.14) * CFrame.Angles(math.rad(38), 0, 0),
		[j.Neck] = CFrame.Angles(math.rad(-30), 0, 0),
		[j.RightShoulder] = CFrame.Angles(math.rad(-14), 0, math.rad(-56)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(-14), 0, math.rad(56)),
		[j.RightElbow] = BrawlerBase.ElbowBend(24),
		[j.LeftElbow] = BrawlerBase.ElbowBend(24),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(-36)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(44)),
	}
end

function BrawlerBase.Stunned(j: JointMap, now: number): PoseMap
	local shake = math.sin(now * 28) * 5
	return {
		[j.RootJoint] = CFrame.Angles(math.rad(-20), math.rad(shake), 0),
		[j.Neck] = CFrame.Angles(math.rad(-16), 0, math.rad(-shake)),
		[j.RightShoulder] = CFrame.Angles(math.rad(-12), 0, math.rad(28)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(-12), 0, math.rad(-28)),
		[j.RightElbow] = BrawlerBase.ElbowBend(38),
		[j.LeftElbow] = BrawlerBase.ElbowBend(38),
	}
end

function BrawlerBase.GetM1Keyframes(j: JointMap, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local neutralGuard: PoseMap = {
		[j.RootJoint] = CFrame.new(0, 0, 0.06) * CFrame.Angles(math.rad(10), 0, 0),
		[j.Neck] = CFrame.Angles(math.rad(-8), 0, 0),
		[j.RightShoulder] = CFrame.Angles(math.rad(14), 0, math.rad(42)),
		[j.LeftShoulder] = CFrame.Angles(math.rad(14), 0, math.rad(-42)),
		[j.RightElbow] = BrawlerBase.ElbowBend(78),
		[j.LeftElbow] = BrawlerBase.ElbowBend(78),
		[j.RightHip] = CFrame.Angles(0, 0, math.rad(-10)),
		[j.LeftHip] = CFrame.Angles(0, 0, math.rad(10)),
	}

	if step == 1 then
		-- 1: Soco horizontal vindo da direita (cruzado/hook direito bem aberto e nítido)
		local windup: PoseMap = {
			[j.RootJoint] = CFrame.new(0, -0.08, 0.1) * CFrame.Angles(math.rad(10), 0, math.rad(42)),
			[j.Neck] = CFrame.Angles(math.rad(-6), 0, math.rad(-40)),
			[j.RightShoulder] = CFrame.Angles(math.rad(-48), math.rad(-12), math.rad(20)),
			[j.RightElbow] = BrawlerBase.ElbowBend(82),
			[j.LeftShoulder] = CFrame.Angles(math.rad(20), 0, math.rad(-46)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(92),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-18)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-16)),
		}
		local peak: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.25, 0.12) * CFrame.Angles(math.rad(18), 0, math.rad(-50)),
			[j.Neck] = CFrame.Angles(math.rad(-14), 0, math.rad(48)),
			[j.RightShoulder] = CFrame.Angles(math.rad(52), math.rad(25), math.rad(88)),
			[j.RightElbow] = BrawlerBase.ElbowBend(58),
			[j.LeftShoulder] = CFrame.Angles(math.rad(12), 0, math.rad(14)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(96),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(22)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(16)),
		}
		local follow: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.22, 0.1) * CFrame.Angles(math.rad(15), 0, math.rad(-58)),
			[j.Neck] = CFrame.Angles(math.rad(-12), 0, math.rad(54)),
			[j.RightShoulder] = CFrame.Angles(math.rad(64), math.rad(28), math.rad(84)),
			[j.RightElbow] = BrawlerBase.ElbowBend(64),
			[j.LeftShoulder] = CFrame.Angles(math.rad(14), 0, math.rad(-18)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(88),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(18)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(14)),
		}
		return neutralGuard, windup, peak, follow
	elseif step == 2 then
		-- 2: Soco horizontal vindo da esquerda
		local windup: PoseMap = {
			[j.RootJoint] = CFrame.new(0, -0.08, 0.1) * CFrame.Angles(math.rad(10), 0, math.rad(-44)),
			[j.Neck] = CFrame.Angles(math.rad(-6), 0, math.rad(42)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-48), math.rad(12), math.rad(-20)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(82),
			[j.RightShoulder] = CFrame.Angles(math.rad(20), 0, math.rad(46)),
			[j.RightElbow] = BrawlerBase.ElbowBend(92),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(16)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(18)),
		}
		local peak: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.25, 0.12) * CFrame.Angles(math.rad(18), 0, math.rad(52)),
			[j.Neck] = CFrame.Angles(math.rad(-14), 0, math.rad(-50)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(52), math.rad(-25), math.rad(-88)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(58),
			[j.RightShoulder] = CFrame.Angles(math.rad(12), 0, math.rad(-14)),
			[j.RightElbow] = BrawlerBase.ElbowBend(96),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-16)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-22)),
		}
		local follow: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.22, 0.1) * CFrame.Angles(math.rad(15), 0, math.rad(60)),
			[j.Neck] = CFrame.Angles(math.rad(-12), 0, math.rad(-56)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(64), math.rad(-28), math.rad(-84)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(64),
			[j.RightShoulder] = CFrame.Angles(math.rad(14), 0, math.rad(18)),
			[j.RightElbow] = BrawlerBase.ElbowBend(88),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-14)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-18)),
		}
		return neutralGuard, windup, peak, follow
	elseif step == 3 then
		-- 3: Gancho com a direita (uppercut saindo de baixo para cima)
		local windup: PoseMap = {
			[j.RootJoint] = CFrame.new(0, -0.05, 0.34) * CFrame.Angles(math.rad(22), 0, math.rad(38)),
			[j.Neck] = CFrame.Angles(math.rad(-18), 0, math.rad(-36)),
			[j.RightShoulder] = CFrame.Angles(math.rad(-18), 0, math.rad(-16)),
			[j.RightElbow] = BrawlerBase.ElbowBend(108),
			[j.LeftShoulder] = CFrame.Angles(math.rad(22), 0, math.rad(-50)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(90),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-28)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-24)),
		}
		local peak: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.2, -0.14) * CFrame.Angles(math.rad(-8), math.rad(6), math.rad(-42)),
			[j.Neck] = CFrame.Angles(math.rad(6), 0, math.rad(40)),
			[j.RightShoulder] = CFrame.Angles(math.rad(18), math.rad(15), math.rad(126)),
			[j.RightElbow] = BrawlerBase.ElbowBend(92),
			[j.LeftShoulder] = CFrame.Angles(math.rad(8), 0, math.rad(10)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(92),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(22)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(16)),
		}
		local follow: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.16, -0.06) * CFrame.Angles(math.rad(-4), 0, math.rad(-46)),
			[j.Neck] = CFrame.Angles(math.rad(2), 0, math.rad(44)),
			[j.RightShoulder] = CFrame.Angles(math.rad(24), math.rad(15), math.rad(138)),
			[j.RightElbow] = BrawlerBase.ElbowBend(82),
			[j.LeftShoulder] = CFrame.Angles(math.rad(12), 0, math.rad(-22)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(86),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(16)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(12)),
		}
		return neutralGuard, windup, peak, follow
	elseif step == 4 then
		-- 4: Soco na barriga vindo da esquerda
		local windup: PoseMap = {
			[j.RootJoint] = CFrame.new(0, -0.06, 0.24) * CFrame.Angles(math.rad(18), 0, math.rad(-42)),
			[j.Neck] = CFrame.Angles(math.rad(-14), 0, math.rad(40)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-28), 0, math.rad(18)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(96),
			[j.RightShoulder] = CFrame.Angles(math.rad(22), 0, math.rad(52)),
			[j.RightElbow] = BrawlerBase.ElbowBend(90),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(22)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(24)),
		}
		local peak: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.25, 0.28) * CFrame.Angles(math.rad(28), math.rad(-6), math.rad(48)),
			[j.Neck] = CFrame.Angles(math.rad(-22), 0, math.rad(-46)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(26), math.rad(-15), math.rad(-58)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(64),
			[j.RightShoulder] = CFrame.Angles(math.rad(12), 0, math.rad(-12)),
			[j.RightElbow] = BrawlerBase.ElbowBend(92),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-20)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-26)),
		}
		local follow: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.22, 0.22) * CFrame.Angles(math.rad(24), 0, math.rad(56)),
			[j.Neck] = CFrame.Angles(math.rad(-18), 0, math.rad(-52)),
			[j.LeftShoulder] = CFrame.Angles(math.rad(36), math.rad(-18), math.rad(-64)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(58),
			[j.RightShoulder] = CFrame.Angles(math.rad(14), 0, math.rad(22)),
			[j.RightElbow] = BrawlerBase.ElbowBend(84),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-16)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-20)),
		}
		return neutralGuard, windup, peak, follow
	else
		-- 5: Finisher - Soco reto potente com a direita (arremessa o adversário para trás)
		local windup: PoseMap = {
			[j.RootJoint] = CFrame.new(0, -0.15, 0.22) * CFrame.Angles(math.rad(8), 0, math.rad(54)),
			[j.Neck] = CFrame.Angles(math.rad(-6), 0, math.rad(-50)),
			[j.RightShoulder] = CFrame.Angles(math.rad(-10), 0, math.rad(-45)),
			[j.RightElbow] = BrawlerBase.ElbowBend(112),
			[j.LeftShoulder] = CFrame.Angles(math.rad(10), 0, math.rad(-68)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(32),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(-30)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(-24)),
		}
		local peak: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.45, 0.08) * CFrame.Angles(math.rad(26), 0, math.rad(-58)),
			[j.Neck] = CFrame.Angles(math.rad(-20), 0, math.rad(54)),
			[j.RightShoulder] = CFrame.Angles(math.rad(10), math.rad(15), math.rad(92)),
			[j.RightElbow] = BrawlerBase.ElbowBend(8),
			[j.LeftShoulder] = CFrame.Angles(math.rad(-8), 0, math.rad(38)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(60),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(30)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(24)),
		}
		local follow: PoseMap = {
			[j.RootJoint] = CFrame.new(0, 0.36, 0.08) * CFrame.Angles(math.rad(20), 0, math.rad(-52)),
			[j.Neck] = CFrame.Angles(math.rad(-16), 0, math.rad(48)),
			[j.RightShoulder] = CFrame.Angles(math.rad(12), math.rad(15), math.rad(95)),
			[j.RightElbow] = BrawlerBase.ElbowBend(14),
			[j.LeftShoulder] = CFrame.Angles(math.rad(4), 0, math.rad(14)),
			[j.LeftElbow] = BrawlerBase.ElbowBend(70),
			[j.RightHip] = CFrame.Angles(0, 0, math.rad(24)),
			[j.LeftHip] = CFrame.Angles(0, 0, math.rad(18)),
		}
		return neutralGuard, windup, peak, follow
	end
end

return BrawlerBase
