--!strict

-- Pacote base de animações procedurais R15 (cintura, ombros, cotovelos, punhos, quadris, joelhos e tornozelos).
-- Eixos R15 padrão: +X = Direita, +Y = Cima, +Z = Trás (-Z = Frente).
-- Chaves em string garantem segurança total mesmo se alguma junta ainda estiver replicando.

export type PoseMap = { [string]: CFrame }

local BrawlerBase = {}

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

function BrawlerBase.Idle(_j: any, now: number): PoseMap
	-- Boneco perfeitamente alinhado e simétrico quando parado, com respiração suave
	local breath = math.sin(now * 2.0)
	local bob = breath * 0.02
	return {
		Root = CFrame.new(0, bob, 0),
		Waist = BrawlerBase.AnglesDeg(breath * 1.0, 0, 0),
		Neck = BrawlerBase.AnglesDeg(-breath * 0.8, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(0, 0, 2 + breath * 1.0),
		RightElbow = BrawlerBase.ElbowBend(8 + breath * 1.2),
		RightWrist = CFrame.identity,
		LeftShoulder = BrawlerBase.AnglesDeg(0, 0, -2 - breath * 1.0),
		LeftElbow = BrawlerBase.ElbowBend(8 + breath * 1.2),
		LeftWrist = CFrame.identity,
		RightHip = CFrame.identity,
		RightKnee = CFrame.identity,
		RightAnkle = CFrame.identity,
		LeftHip = CFrame.identity,
		LeftKnee = CFrame.identity,
		LeftAnkle = CFrame.identity,
	}
end

function BrawlerBase.Walk(_j: any, now: number, speed: number): PoseMap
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
		Root = CFrame.new(0, bob, 0) * BrawlerBase.AnglesDeg(-4, hipYaw, 0),
		Waist = BrawlerBase.AnglesDeg(-4, waistYaw, 0),
		Neck = BrawlerBase.AnglesDeg(6, -waistYaw * 0.5, 0),
		RightShoulder = BrawlerBase.AnglesDeg(-armWave * 20 + 2, 0, 5),
		RightElbow = BrawlerBase.ElbowBend(18 + math.max(0, -armWave) * 20),
		RightWrist = BrawlerBase.AnglesDeg(0, 6, 0),
		LeftShoulder = BrawlerBase.AnglesDeg(armWave * 20 + 2, 0, -5),
		LeftElbow = BrawlerBase.ElbowBend(18 + math.max(0, armWave) * 20),
		LeftWrist = BrawlerBase.AnglesDeg(0, -6, 0),
		RightHip = BrawlerBase.AnglesDeg(rightHip, 0, 1.5),
		RightKnee = BrawlerBase.KneeBend(rightKnee),
		RightAnkle = BrawlerBase.AnglesDeg(rightAnkle, 0, 0),
		LeftHip = BrawlerBase.AnglesDeg(leftHip, 0, -1.5),
		LeftKnee = BrawlerBase.KneeBend(leftKnee),
		LeftAnkle = BrawlerBase.AnglesDeg(leftAnkle, 0, 0),
	}
end

function BrawlerBase.Run(_j: any, now: number, speed: number): PoseMap
	-- Corrida atlética estilo velocista: coluna bem baixa/inclinada (~48°), cadência rápida sincronizada à velocidade
	local cadence = 13.5 * math.clamp(speed / 24, 0.8, 1.35)
	local phase = now * cadence
	local legSin = math.sin(phase)
	local legCos = math.cos(phase)
	local armSin = math.sin(phase - 0.18)

	local rightHip = legSin * 50 + 12
	local leftHip = -legSin * 50 + 12

	local rightKnee = 18 + math.max(0, legCos) * 56 + math.max(0, -legSin) * 34
	local leftKnee = 18 + math.max(0, -legCos) * 56 + math.max(0, legSin) * 34

	local rightAnkle = -legSin * 18 + math.max(0, legCos) * 14
	local leftAnkle = legSin * 18 + math.max(0, -legCos) * 14

	-- Compensa a inclinação de ~48° da coluna para o braço avançar até 100° na frente e ir bem atrás
	local rightShoulder = -armSin * 62 + 38
	local leftShoulder = armSin * 62 + 38
	local rightElbow = 72 + (0.5 - 0.5 * armSin) * 36
	local leftElbow = 72 + (0.5 + 0.5 * armSin) * 36

	local hipYaw = legSin * 10
	local waistYaw = -armSin * 16
	local bounce = -math.cos(phase * 2) * 0.12 - 0.14

	return {
		Root = CFrame.new(0, bounce, 0) * BrawlerBase.AnglesDeg(-20, hipYaw, 0),
		Waist = BrawlerBase.AnglesDeg(-28, waistYaw, 0),
		Neck = BrawlerBase.AnglesDeg(40, -waistYaw * 0.6, 0),
		RightShoulder = BrawlerBase.AnglesDeg(rightShoulder, 8, 5 - math.max(0, -armSin) * 8),
		RightElbow = BrawlerBase.ElbowBend(rightElbow),
		RightWrist = BrawlerBase.AnglesDeg(6, 10, 0),
		LeftShoulder = BrawlerBase.AnglesDeg(leftShoulder, -8, -5 + math.max(0, armSin) * 8),
		LeftElbow = BrawlerBase.ElbowBend(leftElbow),
		LeftWrist = BrawlerBase.AnglesDeg(6, -10, 0),
		RightHip = BrawlerBase.AnglesDeg(rightHip, 0, 2),
		RightKnee = BrawlerBase.KneeBend(rightKnee),
		RightAnkle = BrawlerBase.AnglesDeg(rightAnkle, 0, 0),
		LeftHip = BrawlerBase.AnglesDeg(leftHip, 0, -2),
		LeftKnee = BrawlerBase.KneeBend(leftKnee),
		LeftAnkle = BrawlerBase.AnglesDeg(leftAnkle, 0, 0),
	}
end

function BrawlerBase.Jump(_j: any): PoseMap
	return {
		Root = BrawlerBase.AnglesDeg(-6, 0, 0),
		Waist = BrawlerBase.AnglesDeg(-6, 8, 0),
		Neck = BrawlerBase.AnglesDeg(10, -8, 0),
		RightShoulder = BrawlerBase.AnglesDeg(36, 0, 26),
		RightElbow = BrawlerBase.ElbowBend(48),
		LeftShoulder = BrawlerBase.AnglesDeg(-18, 0, -24),
		LeftElbow = BrawlerBase.ElbowBend(56),
		RightHip = BrawlerBase.AnglesDeg(48, 0, 4),
		RightKnee = BrawlerBase.KneeBend(78),
		RightAnkle = BrawlerBase.AnglesDeg(-18, 0, 0),
		LeftHip = BrawlerBase.AnglesDeg(-16, 0, -4),
		LeftKnee = BrawlerBase.KneeBend(28),
		LeftAnkle = BrawlerBase.AnglesDeg(-22, 0, 0),
	}
end

function BrawlerBase.DoubleJump(_j: any, progress: number, direction: string?): PoseMap
	-- Mortal frontal (parado/frente) ou mortal para trás (andando para trás):
	-- 0 -> 0.15 recolhe, 0.15 -> 0.72 giro 360°, 0.72 -> 1.0 abre para pose aérea
	local isBack = direction == "Back"
	local tuckWeight: number
	local spinDeg = 0

	if progress < 0.15 then
		tuckWeight = BrawlerBase.EaseOutCubic(progress / 0.15)
	elseif progress < 0.72 then
		tuckWeight = 1
		local spinT = BrawlerBase.EaseInOutCubic((progress - 0.15) / 0.57)
		spinDeg = if isBack then 360 * spinT else -360 * spinT
	else
		local openT = BrawlerBase.EaseInOutSine((progress - 0.72) / 0.28)
		tuckWeight = 1 - openT
	end

	local jumpPose = BrawlerBase.Jump(_j)
	local tuckPose: PoseMap = {
		Root = BrawlerBase.AnglesDeg(spinDeg, 0, 0),
		Waist = BrawlerBase.AnglesDeg(if isBack then 24 else -34, 0, 0),
		Neck = BrawlerBase.AnglesDeg(if isBack then 14 else -16, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(if isBack then 34 else 56, 12, if isBack then 14 else -16),
		RightElbow = BrawlerBase.ElbowBend(if isBack then 86 else 104),
		LeftShoulder = BrawlerBase.AnglesDeg(if isBack then 34 else 56, -12, if isBack then -14 else 16),
		LeftElbow = BrawlerBase.ElbowBend(if isBack then 86 else 104),
		RightHip = BrawlerBase.AnglesDeg(if isBack then 64 else 78, 0, 6),
		RightKnee = BrawlerBase.KneeBend(if isBack then 118 else 124),
		RightAnkle = BrawlerBase.AnglesDeg(-22, 0, 0),
		LeftHip = BrawlerBase.AnglesDeg(if isBack then 64 else 78, 0, -6),
		LeftKnee = BrawlerBase.KneeBend(if isBack then 118 else 124),
		LeftAnkle = BrawlerBase.AnglesDeg(-22, 0, 0),
	}

	if tuckWeight >= 0.999 then
		return tuckPose
	end

	-- Mistura suave entre a pose de salto normal e o giro agrupado (mantendo o spin no Root durante a saída)
	local blended: PoseMap = {}
	for key, tuckCF in tuckPose do
		local baseCF = jumpPose[key] or CFrame.identity
		if key == "Root" and progress >= 0.15 and progress < 0.72 then
			blended[key] = tuckCF
		else
			blended[key] = baseCF:Lerp(tuckCF, tuckWeight)
		end
	end
	return blended
end

function BrawlerBase.Block(_j: any): PoseMap
	-- X alto na frente cobrindo o rosto com os antebraços
	return {
		Root = CFrame.new(0, -0.22, 0.05) * BrawlerBase.AnglesDeg(-6, 8, 0),
		Waist = BrawlerBase.AnglesDeg(-10, -8, 0),
		Neck = BrawlerBase.AnglesDeg(10, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(92, 26, -32),
		RightElbow = BrawlerBase.ElbowBend(98),
		RightWrist = BrawlerBase.AnglesDeg(10, 14, 0),
		LeftShoulder = BrawlerBase.AnglesDeg(88, -26, 32),
		LeftElbow = BrawlerBase.ElbowBend(98),
		LeftWrist = BrawlerBase.AnglesDeg(10, -14, 0),
		RightHip = BrawlerBase.AnglesDeg(18, 0, 6),
		RightKnee = BrawlerBase.KneeBend(26),
		RightAnkle = BrawlerBase.AnglesDeg(8, 0, 0),
		LeftHip = BrawlerBase.AnglesDeg(-14, 0, -6),
		LeftKnee = BrawlerBase.KneeBend(22),
		LeftAnkle = BrawlerBase.AnglesDeg(-6, 0, 0),
	}
end

function BrawlerBase.Dash(_j: any, direction: string?): PoseMap
	local _, midPose = BrawlerBase.GetDashKeyframes(_j, direction or "Forward")
	return midPose
end

function BrawlerBase.GetDashKeyframes(_j: any, direction: string): (PoseMap, PoseMap, PoseMap)
	-- Retorna (takeoff = preparação dobrando juntas, mid = pose no ar/movimento, landing = pouso dobrando juntas)
	if direction == "Back" then
		-- Salto de esquiva para trás estilo anime: preparação -> salto (1 perna esticada, 1 dobrada, braços abertos) -> pouso
		local takeoff: PoseMap = {
			Root = CFrame.new(0, -0.42, 0.06) * BrawlerBase.AnglesDeg(-10, 0, 0),
			Waist = BrawlerBase.AnglesDeg(-16, 0, 0),
			Neck = BrawlerBase.AnglesDeg(20, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(24, 0, 18),
			RightElbow = BrawlerBase.ElbowBend(56),
			LeftShoulder = BrawlerBase.AnglesDeg(24, 0, -18),
			LeftElbow = BrawlerBase.ElbowBend(56),
			RightHip = BrawlerBase.AnglesDeg(44, 0, 5),
			RightKnee = BrawlerBase.KneeBend(64),
			RightAnkle = BrawlerBase.AnglesDeg(16, 0, 0),
			LeftHip = BrawlerBase.AnglesDeg(38, 0, -5),
			LeftKnee = BrawlerBase.KneeBend(58),
			LeftAnkle = BrawlerBase.AnglesDeg(14, 0, 0),
		}
		local mid: PoseMap = {
			Root = CFrame.new(0, 0.34, 0.08) * BrawlerBase.AnglesDeg(10, 0, 0),
			Waist = BrawlerBase.AnglesDeg(10, 0, 0),
			Neck = BrawlerBase.AnglesDeg(-18, 0, 0),
			-- Braços levemente inclinados para fora (metade da abertura) com cotovelos um pouco dobrados
			RightShoulder = BrawlerBase.AnglesDeg(20, -6, 21),
			RightElbow = BrawlerBase.ElbowBend(34),
			RightWrist = BrawlerBase.AnglesDeg(6, 0, -6),
			LeftShoulder = BrawlerBase.AnglesDeg(20, 6, -21),
			LeftElbow = BrawlerBase.ElbowBend(34),
			LeftWrist = BrawlerBase.AnglesDeg(6, 0, 6),
			-- Uma perna totalmente esticada e a outra bem dobrada (o dobro)
			RightHip = BrawlerBase.AnglesDeg(16, 0, 6),
			RightKnee = BrawlerBase.KneeBend(0),
			RightAnkle = BrawlerBase.AnglesDeg(-20, 0, 0),
			LeftHip = BrawlerBase.AnglesDeg(62, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(130),
			LeftAnkle = BrawlerBase.AnglesDeg(-16, 0, 0),
		}
		local landing: PoseMap = {
			Root = CFrame.new(0, -0.44, -0.04) * BrawlerBase.AnglesDeg(-8, 0, 0),
			Waist = BrawlerBase.AnglesDeg(-18, 0, 0),
			Neck = BrawlerBase.AnglesDeg(22, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(28, 0, 26),
			RightElbow = BrawlerBase.ElbowBend(44),
			LeftShoulder = BrawlerBase.AnglesDeg(28, 0, -26),
			LeftElbow = BrawlerBase.ElbowBend(44),
			RightHip = BrawlerBase.AnglesDeg(40, 0, 6),
			RightKnee = BrawlerBase.KneeBend(62),
			RightAnkle = BrawlerBase.AnglesDeg(16, 0, 0),
			LeftHip = BrawlerBase.AnglesDeg(34, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(56),
			LeftAnkle = BrawlerBase.AnglesDeg(14, 0, 0),
		}
		return takeoff, mid, landing
	elseif direction == "Left" then
		-- Indo para a esquerda (-X): braços e pernas arrastam para a direita (+rz = +X)
		local takeoff: PoseMap = {
			Root = CFrame.new(0, -0.32, 0) * BrawlerBase.AnglesDeg(-6, 0, 10),
			Waist = BrawlerBase.AnglesDeg(-10, 0, 10),
			Neck = BrawlerBase.AnglesDeg(14, 0, -14),
			RightShoulder = BrawlerBase.AnglesDeg(12, 0, 22),
			RightElbow = BrawlerBase.ElbowBend(46),
			LeftShoulder = BrawlerBase.AnglesDeg(12, 0, 16),
			LeftElbow = BrawlerBase.ElbowBend(46),
			RightHip = BrawlerBase.AnglesDeg(24, 0, 12),
			RightKnee = BrawlerBase.KneeBend(48),
			LeftHip = BrawlerBase.AnglesDeg(18, 0, 10),
			LeftKnee = BrawlerBase.KneeBend(42),
		}
		local mid: PoseMap = {
			Root = CFrame.new(0, -0.10, 0) * BrawlerBase.AnglesDeg(-10, -8, 18),
			Waist = BrawlerBase.AnglesDeg(-14, 8, 18),
			Neck = BrawlerBase.AnglesDeg(20, 0, -24),
			RightShoulder = BrawlerBase.AnglesDeg(-14, 0, 44),
			RightElbow = BrawlerBase.ElbowBend(28),
			LeftShoulder = BrawlerBase.AnglesDeg(-10, 0, 36),
			LeftElbow = BrawlerBase.ElbowBend(34),
			RightHip = BrawlerBase.AnglesDeg(-10, 0, 38),
			RightKnee = BrawlerBase.KneeBend(22),
			RightAnkle = BrawlerBase.AnglesDeg(-14, 0, 0),
			LeftHip = BrawlerBase.AnglesDeg(-6, 0, 28),
			LeftKnee = BrawlerBase.KneeBend(32),
			LeftAnkle = BrawlerBase.AnglesDeg(-14, 0, 0),
		}
		local landing: PoseMap = {
			Root = CFrame.new(0, -0.30, 0) * BrawlerBase.AnglesDeg(-6, 0, -6),
			Waist = BrawlerBase.AnglesDeg(-10, 0, -6),
			Neck = BrawlerBase.AnglesDeg(14, 0, 10),
			RightShoulder = BrawlerBase.AnglesDeg(20, 0, 16),
			RightElbow = BrawlerBase.ElbowBend(38),
			LeftShoulder = BrawlerBase.AnglesDeg(20, 0, -16),
			LeftElbow = BrawlerBase.ElbowBend(38),
			RightHip = BrawlerBase.AnglesDeg(28, 0, 10),
			RightKnee = BrawlerBase.KneeBend(50),
			LeftHip = BrawlerBase.AnglesDeg(20, 0, -10),
			LeftKnee = BrawlerBase.KneeBend(42),
		}
		return takeoff, mid, landing
	elseif direction == "Right" then
		-- Indo para a direita (+X): braços e pernas arrastam para a esquerda (-rz = -X)
		local takeoff: PoseMap = {
			Root = CFrame.new(0, -0.32, 0) * BrawlerBase.AnglesDeg(-6, 0, -10),
			Waist = BrawlerBase.AnglesDeg(-10, 0, -10),
			Neck = BrawlerBase.AnglesDeg(14, 0, 14),
			RightShoulder = BrawlerBase.AnglesDeg(12, 0, -16),
			RightElbow = BrawlerBase.ElbowBend(46),
			LeftShoulder = BrawlerBase.AnglesDeg(12, 0, -22),
			LeftElbow = BrawlerBase.ElbowBend(46),
			RightHip = BrawlerBase.AnglesDeg(18, 0, -10),
			RightKnee = BrawlerBase.KneeBend(42),
			LeftHip = BrawlerBase.AnglesDeg(24, 0, -12),
			LeftKnee = BrawlerBase.KneeBend(48),
		}
		local mid: PoseMap = {
			Root = CFrame.new(0, -0.10, 0) * BrawlerBase.AnglesDeg(-10, 8, -18),
			Waist = BrawlerBase.AnglesDeg(-14, -8, -18),
			Neck = BrawlerBase.AnglesDeg(20, 0, 24),
			RightShoulder = BrawlerBase.AnglesDeg(-10, 0, -36),
			RightElbow = BrawlerBase.ElbowBend(34),
			LeftShoulder = BrawlerBase.AnglesDeg(-14, 0, -44),
			LeftElbow = BrawlerBase.ElbowBend(28),
			RightHip = BrawlerBase.AnglesDeg(-6, 0, -28),
			RightKnee = BrawlerBase.KneeBend(32),
			RightAnkle = BrawlerBase.AnglesDeg(-14, 0, 0),
			LeftHip = BrawlerBase.AnglesDeg(-10, 0, -38),
			LeftKnee = BrawlerBase.KneeBend(22),
			LeftAnkle = BrawlerBase.AnglesDeg(-14, 0, 0),
		}
		local landing: PoseMap = {
			Root = CFrame.new(0, -0.30, 0) * BrawlerBase.AnglesDeg(-6, 0, 6),
			Waist = BrawlerBase.AnglesDeg(-10, 0, 6),
			Neck = BrawlerBase.AnglesDeg(14, 0, -10),
			RightShoulder = BrawlerBase.AnglesDeg(20, 0, 16),
			RightElbow = BrawlerBase.ElbowBend(38),
			LeftShoulder = BrawlerBase.AnglesDeg(20, 0, -16),
			LeftElbow = BrawlerBase.ElbowBend(38),
			RightHip = BrawlerBase.AnglesDeg(20, 0, 10),
			RightKnee = BrawlerBase.KneeBend(42),
			LeftHip = BrawlerBase.AnglesDeg(28, 0, -10),
			LeftKnee = BrawlerBase.KneeBend(50),
		}
		return takeoff, mid, landing
	else
		-- Dash para frente: preparação baixa -> impulso com braços e pernas para trás -> pouso flexionado
		local takeoff: PoseMap = {
			Root = CFrame.new(0, -0.34, 0.04) * BrawlerBase.AnglesDeg(-14, 0, 0),
			Waist = BrawlerBase.AnglesDeg(-18, 0, 0),
			Neck = BrawlerBase.AnglesDeg(24, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(18, 0, 10),
			RightElbow = BrawlerBase.ElbowBend(52),
			LeftShoulder = BrawlerBase.AnglesDeg(18, 0, -10),
			LeftElbow = BrawlerBase.ElbowBend(52),
			RightHip = BrawlerBase.AnglesDeg(34, 0, 4),
			RightKnee = BrawlerBase.KneeBend(54),
			LeftHip = BrawlerBase.AnglesDeg(26, 0, -4),
			LeftKnee = BrawlerBase.KneeBend(48),
		}
		local mid: PoseMap = {
			Root = CFrame.new(0, -0.14, 0) * BrawlerBase.AnglesDeg(-18, 0, 0),
			Waist = BrawlerBase.AnglesDeg(-24, 0, 0),
			Neck = BrawlerBase.AnglesDeg(34, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(-54, -10, 16),
			RightElbow = BrawlerBase.ElbowBend(22),
			LeftShoulder = BrawlerBase.AnglesDeg(-54, 10, -16),
			LeftElbow = BrawlerBase.ElbowBend(22),
			RightHip = BrawlerBase.AnglesDeg(-34, 0, 4),
			RightKnee = BrawlerBase.KneeBend(28),
			RightAnkle = BrawlerBase.AnglesDeg(-24, 0, 0),
			LeftHip = BrawlerBase.AnglesDeg(22, 0, -4),
			LeftKnee = BrawlerBase.KneeBend(54),
			LeftAnkle = BrawlerBase.AnglesDeg(-20, 0, 0),
		}
		local landing: PoseMap = {
			Root = CFrame.new(0, -0.30, -0.04) * BrawlerBase.AnglesDeg(-10, 0, 0),
			Waist = BrawlerBase.AnglesDeg(-14, 0, 0),
			Neck = BrawlerBase.AnglesDeg(18, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(24, 0, 12),
			RightElbow = BrawlerBase.ElbowBend(42),
			LeftShoulder = BrawlerBase.AnglesDeg(24, 0, -12),
			LeftElbow = BrawlerBase.ElbowBend(42),
			RightHip = BrawlerBase.AnglesDeg(34, 0, 5),
			RightKnee = BrawlerBase.KneeBend(52),
			LeftHip = BrawlerBase.AnglesDeg(-12, 0, -5),
			LeftKnee = BrawlerBase.KneeBend(28),
		}
		return takeoff, mid, landing
	end
end

function BrawlerBase.Stunned(_j: any, now: number): PoseMap
	local shake = math.sin(now * 28) * 6
	return {
		Root = CFrame.new(0, -0.08, 0.06) * BrawlerBase.AnglesDeg(10, shake, 0),
		Waist = BrawlerBase.AnglesDeg(14, -shake * 0.5, 0),
		Neck = BrawlerBase.AnglesDeg(14, -shake, 0),
		RightShoulder = BrawlerBase.AnglesDeg(-12, 0, 28),
		RightElbow = BrawlerBase.ElbowBend(38),
		LeftShoulder = BrawlerBase.AnglesDeg(-12, 0, -28),
		LeftElbow = BrawlerBase.ElbowBend(38),
		RightHip = BrawlerBase.AnglesDeg(10, 0, 4),
		RightKnee = BrawlerBase.KneeBend(18),
		LeftHip = BrawlerBase.AnglesDeg(-6, 0, -4),
		LeftKnee = BrawlerBase.KneeBend(14),
	}
end

function BrawlerBase.GuardBroken(_j: any, now: number): PoseMap
	-- Defesa quebrada (1.5s): braços caídos para baixo e cabeça tombada olhando para cima tonto
	local sway = math.sin(now * 4.5)
	local tilt = math.cos(now * 4.5)
	return {
		Root = CFrame.new(0, -0.14, 0.04) * BrawlerBase.AnglesDeg(4, sway * 4, tilt * 2),
		Waist = BrawlerBase.AnglesDeg(10, sway * 5, tilt * 3),
		Neck = BrawlerBase.AnglesDeg(46, sway * 7, 0),
		RightShoulder = BrawlerBase.AnglesDeg(-4 + sway * 3, 0, 8),
		RightElbow = BrawlerBase.ElbowBend(10),
		RightWrist = CFrame.identity,
		LeftShoulder = BrawlerBase.AnglesDeg(-4 - sway * 3, 0, -8),
		LeftElbow = BrawlerBase.ElbowBend(10),
		LeftWrist = CFrame.identity,
		RightHip = BrawlerBase.AnglesDeg(12, 0, 5),
		RightKnee = BrawlerBase.KneeBend(22),
		LeftHip = BrawlerBase.AnglesDeg(-8, 0, -5),
		LeftKnee = BrawlerBase.KneeBend(20),
	}
end

-- Pose totalmente estática com braços em T pose e pernas abertas ao ficar preso em paredes ou chão
local SURFACE_PINNED_POSE: PoseMap = {
	Root = CFrame.identity,
	Waist = CFrame.identity,
	Neck = BrawlerBase.AnglesDeg(-6, 0, 0),
	RightShoulder = BrawlerBase.AnglesDeg(0, 0, 90),
	RightElbow = CFrame.identity,
	RightWrist = CFrame.identity,
	LeftShoulder = BrawlerBase.AnglesDeg(0, 0, -90),
	LeftElbow = CFrame.identity,
	LeftWrist = CFrame.identity,
	RightHip = BrawlerBase.AnglesDeg(0, 0, 28),
	RightKnee = CFrame.identity,
	RightAnkle = CFrame.identity,
	LeftHip = BrawlerBase.AnglesDeg(0, 0, -28),
	LeftKnee = CFrame.identity,
	LeftAnkle = CFrame.identity,
}

function BrawlerBase.SurfacePinned(): PoseMap
	return SURFACE_PINNED_POSE
end

function BrawlerBase.GetHitReactionPose(_j: any, variant: string, now: number): PoseMap
	local micro = math.sin(now * 26) * 2.5
	if variant == "HitRight" then
		return {
			Root = CFrame.new(0, -0.10, 0.08) * BrawlerBase.AnglesDeg(8, 22, -8),
			Waist = BrawlerBase.AnglesDeg(12, 26, -12),
			Neck = BrawlerBase.AnglesDeg(18, 32, -16),
			RightShoulder = BrawlerBase.AnglesDeg(-18, 0, 48),
			RightElbow = BrawlerBase.ElbowBend(44),
			LeftShoulder = BrawlerBase.AnglesDeg(-10, 0, -28),
			LeftElbow = BrawlerBase.ElbowBend(36),
			RightHip = BrawlerBase.AnglesDeg(14, 0, 8),
			RightKnee = BrawlerBase.KneeBend(26),
			LeftHip = BrawlerBase.AnglesDeg(-8, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(18),
		}
	elseif variant == "HitLeft" then
		return {
			Root = CFrame.new(0, -0.10, 0.08) * BrawlerBase.AnglesDeg(8, -22, 8),
			Waist = BrawlerBase.AnglesDeg(12, -26, 12),
			Neck = BrawlerBase.AnglesDeg(18, -32, 16),
			RightShoulder = BrawlerBase.AnglesDeg(-10, 0, 28),
			RightElbow = BrawlerBase.ElbowBend(36),
			LeftShoulder = BrawlerBase.AnglesDeg(-18, 0, -48),
			LeftElbow = BrawlerBase.ElbowBend(44),
			RightHip = BrawlerBase.AnglesDeg(-8, 0, 8),
			RightKnee = BrawlerBase.KneeBend(18),
			LeftHip = BrawlerBase.AnglesDeg(14, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(26),
		}
	elseif variant == "HitUppercut" then
		return {
			Root = CFrame.new(0, 0.06, 0.12) * BrawlerBase.AnglesDeg(-16, micro, 0),
			Waist = BrawlerBase.AnglesDeg(-20, -micro, 0),
			Neck = BrawlerBase.AnglesDeg(36, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(22, 0, 44),
			RightElbow = BrawlerBase.ElbowBend(38),
			LeftShoulder = BrawlerBase.AnglesDeg(22, 0, -44),
			LeftElbow = BrawlerBase.ElbowBend(38),
			RightHip = BrawlerBase.AnglesDeg(-10, 0, 6),
			RightKnee = BrawlerBase.KneeBend(14),
			LeftHip = BrawlerBase.AnglesDeg(-6, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(12),
		}
	elseif variant == "HitDown" then
		return {
			Root = CFrame.new(0, -0.22, 0.10) * BrawlerBase.AnglesDeg(26, micro, 0),
			Waist = BrawlerBase.AnglesDeg(24, 0, 0),
			Neck = BrawlerBase.AnglesDeg(22, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(-34, 0, 52),
			RightElbow = BrawlerBase.ElbowBend(24),
			LeftShoulder = BrawlerBase.AnglesDeg(-34, 0, -52),
			LeftElbow = BrawlerBase.ElbowBend(24),
			RightHip = BrawlerBase.AnglesDeg(34, 0, 12),
			RightKnee = BrawlerBase.KneeBend(46),
			LeftHip = BrawlerBase.AnglesDeg(34, 0, -12),
			LeftKnee = BrawlerBase.KneeBend(46),
		}
	elseif variant == "BlockRecoil" then
		return {
			Root = CFrame.new(0, -0.28, 0.18) * BrawlerBase.AnglesDeg(-10, 8, 0),
			Waist = BrawlerBase.AnglesDeg(-14, -8, 0),
			Neck = BrawlerBase.AnglesDeg(16, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(98, 30, -34),
			RightElbow = BrawlerBase.ElbowBend(104),
			RightWrist = BrawlerBase.AnglesDeg(12, 16, 0),
			LeftShoulder = BrawlerBase.AnglesDeg(94, -30, 34),
			LeftElbow = BrawlerBase.ElbowBend(104),
			LeftWrist = BrawlerBase.AnglesDeg(12, -16, 0),
			RightHip = BrawlerBase.AnglesDeg(22, 0, 8),
			RightKnee = BrawlerBase.KneeBend(34),
			LeftHip = BrawlerBase.AnglesDeg(-18, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(28),
		}
	end

	-- "HitGut": dobrado ao meio absorvendo impacto frontal forte
	return {
		Root = CFrame.new(0, -0.18, 0.16) * BrawlerBase.AnglesDeg(16, micro, 0),
		Waist = BrawlerBase.AnglesDeg(32, -micro * 0.5, 0),
		Neck = BrawlerBase.AnglesDeg(20, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(42, 20, 18),
		RightElbow = BrawlerBase.ElbowBend(78),
		LeftShoulder = BrawlerBase.AnglesDeg(42, -20, -18),
		LeftElbow = BrawlerBase.ElbowBend(78),
		RightHip = BrawlerBase.AnglesDeg(-14, 0, 6),
		RightKnee = BrawlerBase.KneeBend(28),
		LeftHip = BrawlerBase.AnglesDeg(-10, 0, -6),
		LeftKnee = BrawlerBase.KneeBend(24),
	}
end

function BrawlerBase.GetM1Keyframes(_j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local neutralGuard: PoseMap = {
		Root = CFrame.new(0, -0.14, 0) * BrawlerBase.AnglesDeg(-4, 18, 0),
		Waist = BrawlerBase.AnglesDeg(-8, -10, 0),
		Neck = BrawlerBase.AnglesDeg(10, -8, 0),
		RightShoulder = BrawlerBase.AnglesDeg(36, 12, -10),
		RightElbow = BrawlerBase.ElbowBend(82),
		LeftShoulder = BrawlerBase.AnglesDeg(42, -12, 10),
		LeftElbow = BrawlerBase.ElbowBend(86),
		RightHip = BrawlerBase.AnglesDeg(-14, 0, 5),
		RightKnee = BrawlerBase.KneeBend(22),
		LeftHip = BrawlerBase.AnglesDeg(18, 0, -5),
		LeftKnee = BrawlerBase.KneeBend(20),
	}

	if step == 1 then
		-- 1: Soco horizontal vindo da direita
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.08) * BrawlerBase.AnglesDeg(-4, -20, 0),
			Waist = BrawlerBase.AnglesDeg(-8, -26, 0),
			Neck = BrawlerBase.AnglesDeg(10, 40, 0),
			RightShoulder = BrawlerBase.AnglesDeg(24, -14, 52),
			RightElbow = BrawlerBase.ElbowBend(78),
			RightWrist = BrawlerBase.AnglesDeg(0, 12, 0),
			LeftShoulder = BrawlerBase.AnglesDeg(42, -14, 14),
			LeftElbow = BrawlerBase.ElbowBend(92),
			RightHip = BrawlerBase.AnglesDeg(-16, 0, 8),
			RightKnee = BrawlerBase.KneeBend(24),
			LeftHip = BrawlerBase.AnglesDeg(20, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(22),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.18) * BrawlerBase.AnglesDeg(-8, 22, 0),
			Waist = BrawlerBase.AnglesDeg(-12, 32, 0),
			Neck = BrawlerBase.AnglesDeg(16, -48, 0),
			RightShoulder = BrawlerBase.AnglesDeg(86, 28, -42),
			RightElbow = BrawlerBase.ElbowBend(48),
			RightWrist = BrawlerBase.AnglesDeg(0, 20, -10),
			LeftShoulder = BrawlerBase.AnglesDeg(12, -10, -10),
			LeftElbow = BrawlerBase.ElbowBend(96),
			RightHip = BrawlerBase.AnglesDeg(22, 0, 6),
			RightKnee = BrawlerBase.KneeBend(26),
			LeftHip = BrawlerBase.AnglesDeg(-18, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(14),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.14) * BrawlerBase.AnglesDeg(-6, 26, 0),
			Waist = BrawlerBase.AnglesDeg(-10, 38, 0),
			Neck = BrawlerBase.AnglesDeg(14, -54, 0),
			RightShoulder = BrawlerBase.AnglesDeg(82, 32, -54),
			RightElbow = BrawlerBase.ElbowBend(56),
			LeftShoulder = BrawlerBase.AnglesDeg(22, -10, 4),
			LeftElbow = BrawlerBase.ElbowBend(88),
			RightHip = BrawlerBase.AnglesDeg(18, 0, 6),
			RightKnee = BrawlerBase.KneeBend(22),
			LeftHip = BrawlerBase.AnglesDeg(-14, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(14),
		}
		return neutralGuard, windup, peak, follow
	elseif step == 2 then
		-- 2: Soco horizontal vindo da esquerda
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.08) * BrawlerBase.AnglesDeg(-4, 22, 0),
			Waist = BrawlerBase.AnglesDeg(-8, 26, 0),
			Neck = BrawlerBase.AnglesDeg(10, -42, 0),
			LeftShoulder = BrawlerBase.AnglesDeg(24, 14, -52),
			LeftElbow = BrawlerBase.ElbowBend(78),
			LeftWrist = BrawlerBase.AnglesDeg(0, -12, 0),
			RightShoulder = BrawlerBase.AnglesDeg(42, 14, -14),
			RightElbow = BrawlerBase.ElbowBend(92),
			RightHip = BrawlerBase.AnglesDeg(20, 0, 6),
			RightKnee = BrawlerBase.KneeBend(22),
			LeftHip = BrawlerBase.AnglesDeg(-16, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(24),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.18) * BrawlerBase.AnglesDeg(-8, -22, 0),
			Waist = BrawlerBase.AnglesDeg(-12, -32, 0),
			Neck = BrawlerBase.AnglesDeg(16, 48, 0),
			LeftShoulder = BrawlerBase.AnglesDeg(86, -28, 42),
			LeftElbow = BrawlerBase.ElbowBend(48),
			LeftWrist = BrawlerBase.AnglesDeg(0, -20, 10),
			RightShoulder = BrawlerBase.AnglesDeg(12, 10, 10),
			RightElbow = BrawlerBase.ElbowBend(96),
			RightHip = BrawlerBase.AnglesDeg(-18, 0, 6),
			RightKnee = BrawlerBase.KneeBend(14),
			LeftHip = BrawlerBase.AnglesDeg(22, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(26),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.14) * BrawlerBase.AnglesDeg(-6, -26, 0),
			Waist = BrawlerBase.AnglesDeg(-10, -38, 0),
			Neck = BrawlerBase.AnglesDeg(14, 54, 0),
			LeftShoulder = BrawlerBase.AnglesDeg(82, -32, 54),
			LeftElbow = BrawlerBase.ElbowBend(56),
			RightShoulder = BrawlerBase.AnglesDeg(22, 10, -4),
			RightElbow = BrawlerBase.ElbowBend(88),
			RightHip = BrawlerBase.AnglesDeg(-14, 0, 6),
			RightKnee = BrawlerBase.KneeBend(14),
			LeftHip = BrawlerBase.AnglesDeg(18, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(22),
		}
		return neutralGuard, windup, peak, follow
	elseif step == 3 then
		-- 3: Gancho com a direita (uppercut saindo de baixo para cima)
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.44, 0.04) * BrawlerBase.AnglesDeg(-10, -16, 0),
			Waist = BrawlerBase.AnglesDeg(-18, -22, -8),
			Neck = BrawlerBase.AnglesDeg(22, 34, 6),
			RightShoulder = BrawlerBase.AnglesDeg(-18, -8, 18),
			RightElbow = BrawlerBase.ElbowBend(102),
			LeftShoulder = BrawlerBase.AnglesDeg(46, -16, 12),
			LeftElbow = BrawlerBase.ElbowBend(92),
			RightHip = BrawlerBase.AnglesDeg(34, 0, 8),
			RightKnee = BrawlerBase.KneeBend(56),
			LeftHip = BrawlerBase.AnglesDeg(20, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(44),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.14, -0.18) * BrawlerBase.AnglesDeg(4, 18, 0),
			Waist = BrawlerBase.AnglesDeg(8, 24, 6),
			Neck = BrawlerBase.AnglesDeg(-8, -36, 0),
			RightShoulder = BrawlerBase.AnglesDeg(124, 16, -16),
			RightElbow = BrawlerBase.ElbowBend(88),
			RightWrist = BrawlerBase.AnglesDeg(12, 0, 0),
			LeftShoulder = BrawlerBase.AnglesDeg(8, -10, -12),
			LeftElbow = BrawlerBase.ElbowBend(92),
			RightHip = BrawlerBase.AnglesDeg(14, 0, 6),
			RightKnee = BrawlerBase.KneeBend(12),
			LeftHip = BrawlerBase.AnglesDeg(-16, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(14),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, 0.06, -0.12) * BrawlerBase.AnglesDeg(2, 22, 0),
			Waist = BrawlerBase.AnglesDeg(4, 28, 4),
			Neck = BrawlerBase.AnglesDeg(-4, -42, 0),
			RightShoulder = BrawlerBase.AnglesDeg(136, 16, -18),
			RightElbow = BrawlerBase.ElbowBend(78),
			LeftShoulder = BrawlerBase.AnglesDeg(20, -10, 6),
			LeftElbow = BrawlerBase.ElbowBend(86),
			RightHip = BrawlerBase.AnglesDeg(10, 0, 6),
			RightKnee = BrawlerBase.KneeBend(12),
			LeftHip = BrawlerBase.AnglesDeg(-12, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(12),
		}
		return neutralGuard, windup, peak, follow
	elseif step == 4 then
		-- 4: Soco na barriga vindo da esquerda
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.28, 0.06) * BrawlerBase.AnglesDeg(-8, 18, 0),
			Waist = BrawlerBase.AnglesDeg(-14, 26, 6),
			Neck = BrawlerBase.AnglesDeg(18, -38, 0),
			LeftShoulder = BrawlerBase.AnglesDeg(-14, 10, -34),
			LeftElbow = BrawlerBase.ElbowBend(94),
			RightShoulder = BrawlerBase.AnglesDeg(44, 14, -12),
			RightElbow = BrawlerBase.ElbowBend(90),
			RightHip = BrawlerBase.AnglesDeg(24, 0, 8),
			RightKnee = BrawlerBase.KneeBend(34),
			LeftHip = BrawlerBase.AnglesDeg(-10, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(30),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.22, -0.22) * BrawlerBase.AnglesDeg(-12, -20, 0),
			Waist = BrawlerBase.AnglesDeg(-18, -30, -6),
			Neck = BrawlerBase.AnglesDeg(24, 44, 0),
			LeftShoulder = BrawlerBase.AnglesDeg(60, -22, 26),
			LeftElbow = BrawlerBase.ElbowBend(64),
			LeftWrist = BrawlerBase.AnglesDeg(6, -14, 0),
			RightShoulder = BrawlerBase.AnglesDeg(14, 10, 12),
			RightElbow = BrawlerBase.ElbowBend(92),
			RightHip = BrawlerBase.AnglesDeg(-18, 0, 6),
			RightKnee = BrawlerBase.KneeBend(22),
			LeftHip = BrawlerBase.AnglesDeg(28, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(34),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.18, -0.18) * BrawlerBase.AnglesDeg(-10, -24, 0),
			Waist = BrawlerBase.AnglesDeg(-15, -36, -6),
			Neck = BrawlerBase.AnglesDeg(20, 50, 0),
			LeftShoulder = BrawlerBase.AnglesDeg(66, -24, 34),
			LeftElbow = BrawlerBase.ElbowBend(56),
			RightShoulder = BrawlerBase.AnglesDeg(24, 10, -6),
			RightElbow = BrawlerBase.ElbowBend(84),
			RightHip = BrawlerBase.AnglesDeg(-14, 0, 6),
			RightKnee = BrawlerBase.KneeBend(18),
			LeftHip = BrawlerBase.AnglesDeg(22, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(28),
		}
		return neutralGuard, windup, peak, follow
	else
		-- 5: Finisher - Soco reto potente com a direita (arremessa o adversário para trás)
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.22, 0.16) * BrawlerBase.AnglesDeg(4, -24, 0),
			Waist = BrawlerBase.AnglesDeg(-6, -34, 0),
			Neck = BrawlerBase.AnglesDeg(6, 48, 0),
			RightShoulder = BrawlerBase.AnglesDeg(-42, -10, 14),
			RightElbow = BrawlerBase.ElbowBend(110),
			LeftShoulder = BrawlerBase.AnglesDeg(66, -8, -8),
			LeftElbow = BrawlerBase.ElbowBend(28),
			RightHip = BrawlerBase.AnglesDeg(-24, 0, 8),
			RightKnee = BrawlerBase.KneeBend(32),
			LeftHip = BrawlerBase.AnglesDeg(24, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(28),
		}
		local peakRootRot = BrawlerBase.AnglesDeg(-12, 14, 0)
		local peakWaistRot = BrawlerBase.AnglesDeg(-18, 22, 0)
		local peakShoulder = (peakRootRot * peakWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0)

		local peak: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.42) * peakRootRot,
			Waist = peakWaistRot,
			Neck = BrawlerBase.AnglesDeg(24, -36, 0),
			RightShoulder = peakShoulder,
			RightElbow = BrawlerBase.ElbowBend(0),
			RightWrist = CFrame.identity,
			LeftShoulder = BrawlerBase.AnglesDeg(-36, 0, -18),
			LeftElbow = BrawlerBase.ElbowBend(56),
			RightHip = BrawlerBase.AnglesDeg(34, 0, 8),
			RightKnee = BrawlerBase.KneeBend(36),
			LeftHip = BrawlerBase.AnglesDeg(-36, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(12),
		}

		local followRootRot = BrawlerBase.AnglesDeg(-12, 14, 0)
		local followWaistRot = BrawlerBase.AnglesDeg(-16, 22, 0)
		local followShoulder = (followRootRot * followWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0)

		local follow: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.40) * followRootRot,
			Waist = followWaistRot,
			Neck = BrawlerBase.AnglesDeg(22, -36, 0),
			RightShoulder = followShoulder,
			RightElbow = BrawlerBase.ElbowBend(0),
			RightWrist = CFrame.identity,
			LeftShoulder = BrawlerBase.AnglesDeg(-28, 0, -16),
			LeftElbow = BrawlerBase.ElbowBend(62),
			RightHip = BrawlerBase.AnglesDeg(32, 0, 8),
			RightKnee = BrawlerBase.KneeBend(32),
			LeftHip = BrawlerBase.AnglesDeg(-32, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(12),
		}
		return neutralGuard, windup, peak, follow
	end
end

function BrawlerBase.GetAerialVariantKeyframes(_j: any, variant: string): (PoseMap, PoseMap, PoseMap, PoseMap)
	if variant == "Uptilt" then
		local guard: PoseMap = {
			Root = CFrame.new(0, -0.22, 0) * BrawlerBase.AnglesDeg(-12, 24, 0),
			Waist = BrawlerBase.AnglesDeg(-10, -18, 0),
			Neck = BrawlerBase.AnglesDeg(-10, 6, 0),
			RightShoulder = BrawlerBase.AnglesDeg(28, 12, 16),
			RightElbow = BrawlerBase.ElbowBend(82),
			LeftShoulder = BrawlerBase.AnglesDeg(24, 0, -24),
			LeftElbow = BrawlerBase.ElbowBend(70),
			RightHip = BrawlerBase.AnglesDeg(-28, 0, 8),
			RightKnee = BrawlerBase.KneeBend(48),
			LeftHip = BrawlerBase.AnglesDeg(18, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(42),
		}
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.34, 0.08) * BrawlerBase.AnglesDeg(-18, -28, 0),
			Waist = BrawlerBase.AnglesDeg(-16, -24, 6),
			Neck = BrawlerBase.AnglesDeg(-14, 24, 0),
			RightShoulder = BrawlerBase.AnglesDeg(-34, -18, 22),
			RightElbow = BrawlerBase.ElbowBend(96),
			LeftShoulder = BrawlerBase.AnglesDeg(46, 0, -24),
			LeftElbow = BrawlerBase.ElbowBend(54),
			RightHip = BrawlerBase.AnglesDeg(-38, 0, 10),
			RightKnee = BrawlerBase.KneeBend(68),
			LeftHip = BrawlerBase.AnglesDeg(24, 0, -10),
			LeftKnee = BrawlerBase.KneeBend(58),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.14, -0.20) * BrawlerBase.AnglesDeg(16, 26, -6),
			Waist = BrawlerBase.AnglesDeg(18, 22, -6),
			Neck = BrawlerBase.AnglesDeg(24, -22, 0),
			RightShoulder = BrawlerBase.AnglesDeg(158, 10, 12),
			RightElbow = BrawlerBase.ElbowBend(18),
			LeftShoulder = BrawlerBase.AnglesDeg(-28, 0, -34),
			LeftElbow = BrawlerBase.ElbowBend(68),
			RightHip = BrawlerBase.AnglesDeg(28, 0, 6),
			RightKnee = BrawlerBase.KneeBend(28),
			LeftHip = BrawlerBase.AnglesDeg(-24, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(52),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, 0.06, -0.10) * BrawlerBase.AnglesDeg(8, 16, 0),
			Waist = BrawlerBase.AnglesDeg(10, 14, 0),
			Neck = BrawlerBase.AnglesDeg(14, -12, 0),
			RightShoulder = BrawlerBase.AnglesDeg(115, 0, 18),
			RightElbow = BrawlerBase.ElbowBend(42),
			LeftShoulder = BrawlerBase.AnglesDeg(22, 0, -22),
			LeftElbow = BrawlerBase.ElbowBend(74),
			RightHip = BrawlerBase.AnglesDeg(16, 0, 6),
			RightKnee = BrawlerBase.KneeBend(34),
			LeftHip = BrawlerBase.AnglesDeg(-12, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(44),
		}
		return guard, windup, peak, follow
	elseif variant == "AirSlam" then
		local guard: PoseMap = {
			Root = CFrame.new(0, 0.10, 0) * BrawlerBase.AnglesDeg(12, 0, 0),
			Waist = BrawlerBase.AnglesDeg(14, 0, 0),
			Neck = BrawlerBase.AnglesDeg(-20, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(140, -14, 18),
			RightElbow = BrawlerBase.ElbowBend(46),
			LeftShoulder = BrawlerBase.AnglesDeg(140, 14, -18),
			LeftElbow = BrawlerBase.ElbowBend(46),
			RightHip = BrawlerBase.AnglesDeg(28, 0, 8),
			RightKnee = BrawlerBase.KneeBend(68),
			LeftHip = BrawlerBase.AnglesDeg(18, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(62),
		}
		local windup: PoseMap = {
			Root = CFrame.new(0, 0.18, 0.12) * BrawlerBase.AnglesDeg(22, 0, 0),
			Waist = BrawlerBase.AnglesDeg(24, 0, 0),
			Neck = BrawlerBase.AnglesDeg(-22, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(166, -18, 10),
			RightElbow = BrawlerBase.ElbowBend(28),
			LeftShoulder = BrawlerBase.AnglesDeg(166, 18, -10),
			LeftElbow = BrawlerBase.ElbowBend(28),
			RightHip = BrawlerBase.AnglesDeg(36, 0, 10),
			RightKnee = BrawlerBase.KneeBend(80),
			LeftHip = BrawlerBase.AnglesDeg(24, 0, -10),
			LeftKnee = BrawlerBase.KneeBend(74),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.06, -0.34) * BrawlerBase.AnglesDeg(-34, 0, 0),
			Waist = BrawlerBase.AnglesDeg(-32, 0, 0),
			Neck = BrawlerBase.AnglesDeg(26, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(44, -16, 10),
			RightElbow = BrawlerBase.ElbowBend(12),
			LeftShoulder = BrawlerBase.AnglesDeg(44, 16, -10),
			LeftElbow = BrawlerBase.ElbowBend(12),
			RightHip = BrawlerBase.AnglesDeg(-18, 0, 10),
			RightKnee = BrawlerBase.KneeBend(24),
			LeftHip = BrawlerBase.AnglesDeg(24, 0, -10),
			LeftKnee = BrawlerBase.KneeBend(42),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.08, -0.26) * BrawlerBase.AnglesDeg(-24, 0, 0),
			Waist = BrawlerBase.AnglesDeg(-22, 0, 0),
			Neck = BrawlerBase.AnglesDeg(18, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(32, -12, 12),
			RightElbow = BrawlerBase.ElbowBend(26),
			LeftShoulder = BrawlerBase.AnglesDeg(32, 12, -12),
			LeftElbow = BrawlerBase.ElbowBend(26),
			RightHip = BrawlerBase.AnglesDeg(-8, 0, 8),
			RightKnee = BrawlerBase.KneeBend(28),
			LeftHip = BrawlerBase.AnglesDeg(16, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(34),
		}
		return guard, windup, peak, follow
	end

	-- HighLauncher (Uppercut explosivo mantendo os pés no chão)
	local guard: PoseMap = {
		Root = CFrame.new(0, -0.26, 0) * BrawlerBase.AnglesDeg(-14, 28, 0),
		Waist = BrawlerBase.AnglesDeg(-14, -22, 0),
		Neck = BrawlerBase.AnglesDeg(-12, 8, 0),
		RightShoulder = BrawlerBase.AnglesDeg(-24, 0, 20),
		RightElbow = BrawlerBase.ElbowBend(96),
		LeftShoulder = BrawlerBase.AnglesDeg(36, 0, -24),
		LeftElbow = BrawlerBase.ElbowBend(68),
		RightHip = BrawlerBase.AnglesDeg(-34, 0, 12),
		RightKnee = BrawlerBase.KneeBend(58),
		LeftHip = BrawlerBase.AnglesDeg(22, 0, -10),
		LeftKnee = BrawlerBase.KneeBend(48),
	}
	local windup: PoseMap = {
		Root = CFrame.new(0, -0.44, 0.14) * BrawlerBase.AnglesDeg(-24, -36, 8),
		Waist = BrawlerBase.AnglesDeg(-22, -28, 8),
		Neck = BrawlerBase.AnglesDeg(-16, 30, 0),
		RightShoulder = BrawlerBase.AnglesDeg(-48, -22, 26),
		RightElbow = BrawlerBase.ElbowBend(104),
		LeftShoulder = BrawlerBase.AnglesDeg(48, 0, -28),
		LeftElbow = BrawlerBase.ElbowBend(56),
		RightHip = BrawlerBase.AnglesDeg(-46, 0, 14),
		RightKnee = BrawlerBase.KneeBend(78),
		LeftHip = BrawlerBase.AnglesDeg(30, 0, -12),
		LeftKnee = BrawlerBase.KneeBend(68),
	}
	local peak: PoseMap = {
		Root = CFrame.new(0, 0.10, -0.28) * BrawlerBase.AnglesDeg(22, 34, -8),
		Waist = BrawlerBase.AnglesDeg(24, 28, -8),
		Neck = BrawlerBase.AnglesDeg(32, -28, 0),
		RightShoulder = BrawlerBase.AnglesDeg(168, 12, 10),
		RightElbow = BrawlerBase.ElbowBend(10),
		LeftShoulder = BrawlerBase.AnglesDeg(-42, 0, -36),
		LeftElbow = BrawlerBase.ElbowBend(74),
		RightHip = BrawlerBase.AnglesDeg(24, 0, 8),
		RightKnee = BrawlerBase.KneeBend(18),
		LeftHip = BrawlerBase.AnglesDeg(-28, 0, -8),
		LeftKnee = BrawlerBase.KneeBend(38),
	}
	local follow: PoseMap = {
		Root = CFrame.new(0, 0.02, -0.18) * BrawlerBase.AnglesDeg(12, 20, -4),
		Waist = BrawlerBase.AnglesDeg(12, 18, 0),
		Neck = BrawlerBase.AnglesDeg(20, -18, 0),
		RightShoulder = BrawlerBase.AnglesDeg(132, 6, 16),
		RightElbow = BrawlerBase.ElbowBend(34),
		LeftShoulder = BrawlerBase.AnglesDeg(-24, 0, -26),
		LeftElbow = BrawlerBase.ElbowBend(68),
		RightHip = BrawlerBase.AnglesDeg(14, 0, 8),
		RightKnee = BrawlerBase.KneeBend(24),
		LeftHip = BrawlerBase.AnglesDeg(-18, 0, -8),
		LeftKnee = BrawlerBase.KneeBend(28),
	}
	return guard, windup, peak, follow
end

function BrawlerBase.GetSkillKeyframes(_j: any, skillId: string, now: number): (PoseMap, PoseMap, PoseMap)
	-- Retorna (prep = mãos na boca puxando ar, channel = cuspindo fogo contínuo, recovery = abaixando braços)
	if skillId == "Roar" then
		local shake = math.sin(now * 36) * 1.6
		local prep: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.06) * BrawlerBase.AnglesDeg(-6, 0, 0),
			Waist = BrawlerBase.AnglesDeg(10, 0, 0),
			Neck = BrawlerBase.AnglesDeg(12, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(108, 18, -32),
			RightElbow = BrawlerBase.ElbowBend(118),
			RightWrist = BrawlerBase.AnglesDeg(12, 24, 0),
			LeftShoulder = BrawlerBase.AnglesDeg(108, -18, 32),
			LeftElbow = BrawlerBase.ElbowBend(118),
			LeftWrist = BrawlerBase.AnglesDeg(12, -24, 0),
			RightHip = BrawlerBase.AnglesDeg(-12, 0, 6),
			RightKnee = BrawlerBase.KneeBend(24),
			LeftHip = BrawlerBase.AnglesDeg(20, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(30),
		}
		local channel: PoseMap = {
			Root = CFrame.new(0, -0.26, 0.12) * BrawlerBase.AnglesDeg(-8, 0, 0),
			Waist = BrawlerBase.AnglesDeg(-16 + shake * 0.6, shake * 0.4, 0),
			Neck = BrawlerBase.AnglesDeg(14 - shake * 0.4, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(118 + shake, 18, -30),
			RightElbow = BrawlerBase.ElbowBend(116),
			RightWrist = BrawlerBase.AnglesDeg(12, 22, 0),
			LeftShoulder = BrawlerBase.AnglesDeg(118 - shake, -18, 30),
			LeftElbow = BrawlerBase.ElbowBend(116),
			LeftWrist = BrawlerBase.AnglesDeg(12, -22, 0),
			RightHip = BrawlerBase.AnglesDeg(-18, 0, 8),
			RightKnee = BrawlerBase.KneeBend(28),
			RightAnkle = BrawlerBase.AnglesDeg(-8, 0, 0),
			LeftHip = BrawlerBase.AnglesDeg(26, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(38),
			LeftAnkle = BrawlerBase.AnglesDeg(10, 0, 0),
		}
		local recovery: PoseMap = {
			Root = CFrame.new(0, -0.14, 0.04) * BrawlerBase.AnglesDeg(-4, 0, 0),
			Waist = BrawlerBase.AnglesDeg(-6, 0, 0),
			Neck = BrawlerBase.AnglesDeg(8, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(46, 10, 12),
			RightElbow = BrawlerBase.ElbowBend(68),
			LeftShoulder = BrawlerBase.AnglesDeg(46, -10, -12),
			LeftElbow = BrawlerBase.ElbowBend(68),
			RightHip = BrawlerBase.AnglesDeg(-10, 0, 5),
			RightKnee = BrawlerBase.KneeBend(18),
			LeftHip = BrawlerBase.AnglesDeg(14, 0, -5),
			LeftKnee = BrawlerBase.KneeBend(22),
		}
		return prep, channel, recovery
	elseif skillId == "IronFist" then
		-- Preparação: incendeia o punho direito puxado atrás
		local prep: PoseMap = {
			Root = CFrame.new(0, -0.24, 0.08) * BrawlerBase.AnglesDeg(-8, -22, 0),
			Waist = BrawlerBase.AnglesDeg(-12, -26, 0),
			Neck = BrawlerBase.AnglesDeg(16, 44, 0),
			RightShoulder = BrawlerBase.AnglesDeg(-36, -12, 18),
			RightElbow = BrawlerBase.ElbowBend(104),
			LeftShoulder = BrawlerBase.AnglesDeg(64, -8, -10),
			LeftElbow = BrawlerBase.ElbowBend(34),
			RightHip = BrawlerBase.AnglesDeg(-18, 0, 8),
			RightKnee = BrawlerBase.KneeBend(34),
			LeftHip = BrawlerBase.AnglesDeg(28, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(36),
		}
		-- Dash para frente com o punho direito em chamas carregado atrás
		local channel: PoseMap = {
			Root = CFrame.new(0, -0.26, -0.08) * BrawlerBase.AnglesDeg(-18, -24, 0),
			Waist = BrawlerBase.AnglesDeg(-22, -26, 0),
			Neck = BrawlerBase.AnglesDeg(34, 46, 0),
			RightShoulder = BrawlerBase.AnglesDeg(-42, -12, 20),
			RightElbow = BrawlerBase.ElbowBend(108),
			LeftShoulder = BrawlerBase.AnglesDeg(76, -8, -10),
			LeftElbow = BrawlerBase.ElbowBend(28),
			RightHip = BrawlerBase.AnglesDeg(-34, 0, 6),
			RightKnee = BrawlerBase.KneeBend(28),
			RightAnkle = BrawlerBase.AnglesDeg(-18, 0, 0),
			LeftHip = BrawlerBase.AnglesDeg(32, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(56),
			LeftAnkle = BrawlerBase.AnglesDeg(-12, 0, 0),
		}
		local recovery: PoseMap = {
			Root = CFrame.new(0, -0.14, 0) * BrawlerBase.AnglesDeg(-6, 10, 0),
			Waist = BrawlerBase.AnglesDeg(-8, 12, 0),
			Neck = BrawlerBase.AnglesDeg(12, -18, 0),
			RightShoulder = BrawlerBase.AnglesDeg(44, 8, 12),
			RightElbow = BrawlerBase.ElbowBend(56),
			LeftShoulder = BrawlerBase.AnglesDeg(22, -8, -12),
			LeftElbow = BrawlerBase.ElbowBend(68),
			RightHip = BrawlerBase.AnglesDeg(16, 0, 6),
			RightKnee = BrawlerBase.KneeBend(26),
			LeftHip = BrawlerBase.AnglesDeg(-14, 0, -6),
			LeftKnee = BrawlerBase.KneeBend(20),
		}
		return prep, channel, recovery
	elseif skillId == "ExplodingFlameBlade" then
		-- Avanço rápido estendendo as duas mãos para agarrar a barriga do inimigo
		local reach: PoseMap = {
			Root = CFrame.new(0, -0.22, -0.14) * BrawlerBase.AnglesDeg(-12, 0, 0),
			Waist = BrawlerBase.AnglesDeg(-16, 0, 0),
			Neck = BrawlerBase.AnglesDeg(24, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(84, 16, -18),
			RightElbow = BrawlerBase.ElbowBend(38),
			LeftShoulder = BrawlerBase.AnglesDeg(84, -16, 18),
			LeftElbow = BrawlerBase.ElbowBend(38),
			RightHip = BrawlerBase.AnglesDeg(28, 0, 7),
			RightKnee = BrawlerBase.KneeBend(36),
			LeftHip = BrawlerBase.AnglesDeg(-24, 0, -7),
			LeftKnee = BrawlerBase.KneeBend(26),
		}
		local recovery: PoseMap = {
			Root = CFrame.new(0, -0.10, 0) * BrawlerBase.AnglesDeg(-4, 0, 0),
			Waist = BrawlerBase.AnglesDeg(-6, 0, 0),
			Neck = BrawlerBase.AnglesDeg(8, 0, 0),
			RightShoulder = BrawlerBase.AnglesDeg(28, 0, 10),
			RightElbow = BrawlerBase.ElbowBend(44),
			LeftShoulder = BrawlerBase.AnglesDeg(28, 0, -10),
			LeftElbow = BrawlerBase.ElbowBend(44),
			RightHip = BrawlerBase.AnglesDeg(10, 0, 4),
			RightKnee = BrawlerBase.KneeBend(16),
			LeftHip = BrawlerBase.AnglesDeg(-8, 0, -4),
			LeftKnee = BrawlerBase.KneeBend(14),
		}
		return reach, reach, recovery
	end

	local idle = BrawlerBase.Idle(_j, now)
	return idle, idle, idle
end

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

function BrawlerBase.GetExplodingFlameBladeAttackerPose(_j: any, elapsed: number): PoseMap
	local idle = BrawlerBase.Idle(_j, elapsed)

	local bellyGrab: PoseMap = {
		Root = CFrame.new(0, -0.20, -0.10) * BrawlerBase.AnglesDeg(-4, 0, 0),
		Waist = BrawlerBase.AnglesDeg(-8, 0, 0),
		Neck = BrawlerBase.AnglesDeg(14, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(104, 8, -14),
		RightElbow = BrawlerBase.ElbowBend(34),
		RightWrist = BrawlerBase.AnglesDeg(14, 10, 0),
		LeftShoulder = BrawlerBase.AnglesDeg(104, -8, 14),
		LeftElbow = BrawlerBase.ElbowBend(34),
		LeftWrist = BrawlerBase.AnglesDeg(14, -10, 0),
		RightHip = BrawlerBase.AnglesDeg(24, 0, 7),
		RightKnee = BrawlerBase.KneeBend(34),
		LeftHip = BrawlerBase.AnglesDeg(-20, 0, -7),
		LeftKnee = BrawlerBase.KneeBend(30),
	}

	local overheadLift: PoseMap = {
		Root = CFrame.new(0, 0.04, 0) * BrawlerBase.AnglesDeg(6, 0, 0),
		Waist = BrawlerBase.AnglesDeg(14, 0, 0),
		Neck = BrawlerBase.AnglesDeg(26, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(166, 10, -10),
		RightElbow = BrawlerBase.ElbowBend(14),
		RightWrist = BrawlerBase.AnglesDeg(14, 0, 0),
		LeftShoulder = BrawlerBase.AnglesDeg(166, -10, 10),
		LeftElbow = BrawlerBase.ElbowBend(14),
		LeftWrist = BrawlerBase.AnglesDeg(14, 0, 0),
		RightHip = BrawlerBase.AnglesDeg(14, 0, 6),
		RightKnee = BrawlerBase.KneeBend(18),
		LeftHip = BrawlerBase.AnglesDeg(-12, 0, -6),
		LeftKnee = BrawlerBase.KneeBend(16),
	}

	local throwLoad: PoseMap = {
		Root = CFrame.new(0, -0.32, 0.08) * BrawlerBase.AnglesDeg(10, 0, 0),
		Waist = BrawlerBase.AnglesDeg(22, 0, 0),
		Neck = BrawlerBase.AnglesDeg(28, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(176, 12, -12),
		RightElbow = BrawlerBase.ElbowBend(28),
		LeftShoulder = BrawlerBase.AnglesDeg(176, -12, 12),
		LeftElbow = BrawlerBase.ElbowBend(28),
		RightHip = BrawlerBase.AnglesDeg(34, 0, 8),
		RightKnee = BrawlerBase.KneeBend(56),
		RightAnkle = BrawlerBase.AnglesDeg(14, 0, 0),
		LeftHip = BrawlerBase.AnglesDeg(24, 0, -8),
		LeftKnee = BrawlerBase.KneeBend(48),
		LeftAnkle = BrawlerBase.AnglesDeg(12, 0, 0),
	}

	local throwRelease: PoseMap = {
		Root = CFrame.new(0, 0.14, -0.14) * BrawlerBase.AnglesDeg(-4, 0, 0),
		Waist = BrawlerBase.AnglesDeg(-18, 0, 0),
		Neck = BrawlerBase.AnglesDeg(34, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(116, 10, -10),
		RightElbow = BrawlerBase.ElbowBend(8),
		RightWrist = BrawlerBase.AnglesDeg(-12, 0, 0),
		LeftShoulder = BrawlerBase.AnglesDeg(116, -10, 10),
		LeftElbow = BrawlerBase.ElbowBend(8),
		LeftWrist = BrawlerBase.AnglesDeg(-12, 0, 0),
		RightHip = BrawlerBase.AnglesDeg(-12, 0, 6),
		RightKnee = BrawlerBase.KneeBend(10),
		LeftHip = BrawlerBase.AnglesDeg(16, 0, -6),
		LeftKnee = BrawlerBase.KneeBend(14),
	}

	local spinBase: PoseMap = {
		Root = CFrame.new(0, -0.20, 0) * BrawlerBase.AnglesDeg(-8, 0, 0),
		Waist = BrawlerBase.AnglesDeg(-16, 0, 0),
		Neck = BrawlerBase.AnglesDeg(24, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(78, 8, 54),
		RightElbow = BrawlerBase.ElbowBend(22),
		RightWrist = BrawlerBase.AnglesDeg(0, 0, -14),
		LeftShoulder = BrawlerBase.AnglesDeg(78, -8, -54),
		LeftElbow = BrawlerBase.ElbowBend(22),
		LeftWrist = BrawlerBase.AnglesDeg(0, 0, 14),
		RightHip = BrawlerBase.AnglesDeg(24, 0, 10),
		RightKnee = BrawlerBase.KneeBend(38),
		LeftHip = BrawlerBase.AnglesDeg(-18, 0, -10),
		LeftKnee = BrawlerBase.KneeBend(34),
	}

	local dualCast: PoseMap = {
		Root = CFrame.new(0, -0.22, -0.14) * BrawlerBase.AnglesDeg(-8, 0, 0),
		Waist = BrawlerBase.AnglesDeg(-14, 0, 0),
		Neck = BrawlerBase.AnglesDeg(32, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(122, 10, -12),
		RightElbow = BrawlerBase.ElbowBend(14),
		RightWrist = BrawlerBase.AnglesDeg(-18, 0, 0),
		LeftShoulder = BrawlerBase.AnglesDeg(122, -10, 12),
		LeftElbow = BrawlerBase.ElbowBend(14),
		LeftWrist = BrawlerBase.AnglesDeg(-18, 0, 0),
		RightHip = BrawlerBase.AnglesDeg(28, 0, 7),
		RightKnee = BrawlerBase.KneeBend(40),
		LeftHip = BrawlerBase.AnglesDeg(-24, 0, -7),
		LeftKnee = BrawlerBase.KneeBend(28),
	}

	local blastRecoil: PoseMap = {
		Root = CFrame.new(0, -0.14, 0.08) * BrawlerBase.AnglesDeg(4, 0, 0),
		Waist = BrawlerBase.AnglesDeg(10, 0, 0),
		Neck = BrawlerBase.AnglesDeg(20, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(114, 12, 26),
		RightElbow = BrawlerBase.ElbowBend(26),
		LeftShoulder = BrawlerBase.AnglesDeg(114, -12, -26),
		LeftElbow = BrawlerBase.ElbowBend(26),
		RightHip = BrawlerBase.AnglesDeg(-12, 0, 7),
		RightKnee = BrawlerBase.KneeBend(22),
		LeftHip = BrawlerBase.AnglesDeg(18, 0, -7),
		LeftKnee = BrawlerBase.KneeBend(26),
	}

	if elapsed < 0.16 then
		local t = BrawlerBase.EaseOutCubic(math.clamp(elapsed / 0.16, 0, 1))
		return lerpPose(idle, bellyGrab, t)
	elseif elapsed < 0.38 then
		return bellyGrab
	elseif elapsed < 0.90 then
		local t = BrawlerBase.EaseInOutCubic(math.clamp((elapsed - 0.38) / 0.52, 0, 1))
		return lerpPose(bellyGrab, overheadLift, t)
	elseif elapsed < 1.14 then
		local t = BrawlerBase.EaseInOutCubic(math.clamp((elapsed - 0.90) / 0.24, 0, 1))
		return lerpPose(overheadLift, throwLoad, t)
	elseif elapsed < 1.38 then
		local t = BrawlerBase.EaseOutQuint(math.clamp((elapsed - 1.14) / 0.24, 0, 1))
		return lerpPose(throwLoad, throwRelease, t)
	elseif elapsed < 1.50 then
		local t = BrawlerBase.EaseOutCubic(math.clamp((elapsed - 1.38) / 0.12, 0, 1))
		return lerpPose(throwRelease, spinBase, t)
	elseif elapsed < 2.15 then
		-- Uma volta completa fluida (360°) gerando o tornado de fogo
		local spinT = BrawlerBase.EaseInOutCubic(math.clamp((elapsed - 1.50) / 0.65, 0, 1))
		local spinDeg = 360 * spinT
		local pose = table.clone(spinBase)
		pose.Root = CFrame.new(0, -0.20, 0) * BrawlerBase.AnglesDeg(-8, spinDeg, 0)
		return pose
	elseif elapsed < 2.35 then
		local t = BrawlerBase.EaseOutCubic(math.clamp((elapsed - 2.15) / 0.20, 0, 1))
		return lerpPose(spinBase, dualCast, t)
	elseif elapsed < 2.65 then
		local pulse = math.sin((elapsed - 2.35) * 44) * 1.4
		local pose = table.clone(dualCast)
		pose.RightShoulder = BrawlerBase.AnglesDeg(122 + pulse, 10, -12)
		pose.LeftShoulder = BrawlerBase.AnglesDeg(122 - pulse, -10, 12)
		return pose
	elseif elapsed < 2.82 then
		local t = BrawlerBase.EaseOutCubic(math.clamp((elapsed - 2.65) / 0.17, 0, 1))
		return lerpPose(dualCast, blastRecoil, t)
	else
		local t = BrawlerBase.EaseInOutSine(math.clamp((elapsed - 2.82) / 0.23, 0, 1))
		return lerpPose(blastRecoil, idle, t)
	end
end

function BrawlerBase.GetExplodingFlameBladeVictimPose(_j: any, elapsed: number): PoseMap
	local kick = math.sin(elapsed * 18) * 14
	local bellyGrabbed: PoseMap = {
		Root = BrawlerBase.AnglesDeg(4, 0, 0),
		Waist = BrawlerBase.AnglesDeg(-10, 0, 0),
		Neck = BrawlerBase.AnglesDeg(22, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(24, 0, 44),
		RightElbow = BrawlerBase.ElbowBend(46),
		LeftShoulder = BrawlerBase.AnglesDeg(24, 0, -44),
		LeftElbow = BrawlerBase.ElbowBend(46),
		RightHip = BrawlerBase.AnglesDeg(18 + kick * 0.6, 0, 8),
		RightKnee = BrawlerBase.KneeBend(42),
		LeftHip = BrawlerBase.AnglesDeg(18 - kick * 0.6, 0, -8),
		LeftKnee = BrawlerBase.KneeBend(42),
	}

	local overheadDangle: PoseMap = {
		Root = BrawlerBase.AnglesDeg(6, 0, 0),
		Waist = BrawlerBase.AnglesDeg(14, 0, 0),
		Neck = BrawlerBase.AnglesDeg(18, kick * 0.4, 0),
		RightShoulder = BrawlerBase.AnglesDeg(-20, 0, 44),
		RightElbow = BrawlerBase.ElbowBend(34),
		LeftShoulder = BrawlerBase.AnglesDeg(-20, 0, -44),
		LeftElbow = BrawlerBase.ElbowBend(34),
		RightHip = BrawlerBase.AnglesDeg(18 + kick, 0, 8),
		RightKnee = BrawlerBase.KneeBend(36 - kick * 0.5),
		LeftHip = BrawlerBase.AnglesDeg(18 - kick, 0, -8),
		LeftKnee = BrawlerBase.KneeBend(36 + kick * 0.5),
	}

	local airSuspended: PoseMap = {
		Root = BrawlerBase.AnglesDeg(10, 0, 0),
		Waist = BrawlerBase.AnglesDeg(18, math.cos(elapsed * 9) * 8, 0),
		Neck = BrawlerBase.AnglesDeg(20, -kick * 0.5, 0),
		RightShoulder = BrawlerBase.AnglesDeg(46 + kick * 0.4, 0, 58),
		RightElbow = BrawlerBase.ElbowBend(42),
		LeftShoulder = BrawlerBase.AnglesDeg(46 - kick * 0.4, 0, -58),
		LeftElbow = BrawlerBase.ElbowBend(42),
		RightHip = BrawlerBase.AnglesDeg(28 + kick * 0.7, 0, 12),
		RightKnee = BrawlerBase.KneeBend(48),
		LeftHip = BrawlerBase.AnglesDeg(-12 - kick * 0.7, 0, -12),
		LeftKnee = BrawlerBase.KneeBend(28),
	}

	if elapsed < 0.38 then
		return bellyGrabbed
	elseif elapsed < 0.65 then
		local t = BrawlerBase.EaseInOutCubic(math.clamp((elapsed - 0.38) / 0.27, 0, 1))
		return lerpPose(bellyGrabbed, overheadDangle, t)
	elseif elapsed < 1.14 then
		return overheadDangle
	elseif elapsed < 1.48 then
		local t = BrawlerBase.EaseOutCubic(math.clamp((elapsed - 1.14) / 0.34, 0, 1))
		return lerpPose(overheadDangle, airSuspended, t)
	else
		return airSuspended
	end
end

function BrawlerBase.GetWingAttackPose(_j: any, elapsed: number): PoseMap
	local idle = BrawlerBase.Idle(_j, elapsed)

	-- Etapa 1 (0.00..0.55): Braços cruzados em X na frente do peito
	local crossX: PoseMap = {
		Root = CFrame.new(0, -0.18, 0.04) * BrawlerBase.AnglesDeg(-6, 0, 0),
		Waist = BrawlerBase.AnglesDeg(-10, 0, 0),
		Neck = BrawlerBase.AnglesDeg(16, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(68, 28, -48),
		RightElbow = BrawlerBase.ElbowBend(94),
		RightWrist = BrawlerBase.AnglesDeg(0, 16, 0),
		LeftShoulder = BrawlerBase.AnglesDeg(64, -28, 48),
		LeftElbow = BrawlerBase.ElbowBend(96),
		LeftWrist = BrawlerBase.AnglesDeg(0, -16, 0),
		RightHip = BrawlerBase.AnglesDeg(22, 0, 7),
		RightKnee = BrawlerBase.KneeBend(34),
		LeftHip = BrawlerBase.AnglesDeg(-18, 0, -7),
		LeftKnee = BrawlerBase.KneeBend(28),
	}

	-- Etapa 2 (0.55..1.05): Segura o X firme enquanto incendeia as duas mãos
	local crossIgnite: PoseMap = {
		Root = CFrame.new(0, -0.22, 0.06) * BrawlerBase.AnglesDeg(-8, 0, 0),
		Waist = BrawlerBase.AnglesDeg(-14, 0, 0),
		Neck = BrawlerBase.AnglesDeg(20, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(74, 30, -52),
		RightElbow = BrawlerBase.ElbowBend(98),
		RightWrist = BrawlerBase.AnglesDeg(0, 18, 0),
		LeftShoulder = BrawlerBase.AnglesDeg(70, -30, 52),
		LeftElbow = BrawlerBase.ElbowBend(100),
		LeftWrist = BrawlerBase.AnglesDeg(0, -18, 0),
		RightHip = BrawlerBase.AnglesDeg(24, 0, 7),
		RightKnee = BrawlerBase.KneeBend(38),
		LeftHip = BrawlerBase.AnglesDeg(-20, 0, -7),
		LeftKnee = BrawlerBase.KneeBend(32),
	}

	-- Etapas 3 e 4 (1.05..2.15): Joga as mãos bem para trás na horizontal -> colunas de fogo brotam como asas
	local wingsSpreadBack: PoseMap = {
		Root = CFrame.new(0, -0.20, 0.12) * BrawlerBase.AnglesDeg(6, 0, 0),
		Waist = BrawlerBase.AnglesDeg(16, 0, 0),
		Neck = BrawlerBase.AnglesDeg(6, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(-24, -22, 78),
		RightElbow = BrawlerBase.ElbowBend(14),
		RightWrist = BrawlerBase.AnglesDeg(-8, 0, -12),
		LeftShoulder = BrawlerBase.AnglesDeg(-24, 22, -78),
		LeftElbow = BrawlerBase.ElbowBend(14),
		LeftWrist = BrawlerBase.AnglesDeg(-8, 0, 12),
		RightHip = BrawlerBase.AnglesDeg(26, 0, 8),
		RightKnee = BrawlerBase.KneeBend(42),
		LeftHip = BrawlerBase.AnglesDeg(-22, 0, -8),
		LeftKnee = BrawlerBase.KneeBend(34),
	}

	-- Etapa 5 (2.15..2.52): Açoita os braços para frente batendo as duas colunas horizontais no alvo
	local whipSlam: PoseMap = {
		Root = CFrame.new(0, -0.28, -0.28) * BrawlerBase.AnglesDeg(-14, 0, 0),
		Waist = BrawlerBase.AnglesDeg(-24, 0, 0),
		Neck = BrawlerBase.AnglesDeg(32, 0, 0),
		RightShoulder = BrawlerBase.AnglesDeg(76, 10, -14),
		RightElbow = BrawlerBase.ElbowBend(12),
		RightWrist = BrawlerBase.AnglesDeg(-14, 6, 0),
		LeftShoulder = BrawlerBase.AnglesDeg(76, -10, 14),
		LeftElbow = BrawlerBase.ElbowBend(12),
		LeftWrist = BrawlerBase.AnglesDeg(-14, -6, 0),
		RightHip = BrawlerBase.AnglesDeg(34, 0, 8),
		RightKnee = BrawlerBase.KneeBend(48),
		LeftHip = BrawlerBase.AnglesDeg(-30, 0, -8),
		LeftKnee = BrawlerBase.KneeBend(24),
	}

	if elapsed < 0.30 then
		local t = BrawlerBase.EaseOutCubic(math.clamp(elapsed / 0.30, 0, 1))
		return lerpPose(idle, crossX, t)
	elseif elapsed < 0.55 then
		return crossX
	elseif elapsed < 0.72 then
		local t = BrawlerBase.EaseInOutSine(math.clamp((elapsed - 0.55) / 0.17, 0, 1))
		return lerpPose(crossX, crossIgnite, t)
	elseif elapsed < 1.05 then
		return crossIgnite
	elseif elapsed < 1.50 then
		local t = BrawlerBase.EaseInOutCubic(math.clamp((elapsed - 1.05) / 0.45, 0, 1))
		return lerpPose(crossIgnite, wingsSpreadBack, t)
	elseif elapsed < 2.15 then
		local tremble = math.sin((elapsed - 1.50) * 28) * 1.2
		local pose = table.clone(wingsSpreadBack)
		pose.RightShoulder = BrawlerBase.AnglesDeg(-24 + tremble, -22, 78)
		pose.LeftShoulder = BrawlerBase.AnglesDeg(-24 - tremble, 22, -78)
		return pose
	elseif elapsed < 2.52 then
		local t = BrawlerBase.EaseOutQuint(math.clamp((elapsed - 2.15) / 0.37, 0, 1))
		return lerpPose(wingsSpreadBack, whipSlam, t)
	elseif elapsed < 2.98 then
		return whipSlam
	else
		local t = BrawlerBase.EaseInOutSine(math.clamp((elapsed - 2.98) / 0.52, 0, 1))
		return lerpPose(whipSlam, idle, t)
	end
end

function BrawlerBase.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	if skillId == "IronFist" then
		local rootRot = BrawlerBase.AnglesDeg(-12, 14, 0)
		local waistRot = BrawlerBase.AnglesDeg(-18, 22, 0)
		local straightShoulder = (rootRot * waistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0)
		return {
			Root = CFrame.new(0, -0.12, -0.38) * rootRot,
			Waist = waistRot,
			Neck = BrawlerBase.AnglesDeg(24, -36, 0),
			RightShoulder = straightShoulder,
			RightElbow = BrawlerBase.ElbowBend(0),
			RightWrist = CFrame.identity,
			LeftShoulder = BrawlerBase.AnglesDeg(-36, 0, -18),
			LeftElbow = BrawlerBase.ElbowBend(56),
			RightHip = BrawlerBase.AnglesDeg(34, 0, 8),
			RightKnee = BrawlerBase.KneeBend(36),
			LeftHip = BrawlerBase.AnglesDeg(-36, 0, -8),
			LeftKnee = BrawlerBase.KneeBend(12),
		}
	end
	return BrawlerBase.Idle(_j, os.clock())
end

return BrawlerBase
