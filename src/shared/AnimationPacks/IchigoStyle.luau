--!strict

-- Pacote de animações R15 próprio do Ichigo Kurosaki (Soul Society - Resgate da Rukia):
-- Guarda de Shinigami com Zangetsu na mão direita, 5 cortes de esgrima rápidos e poses do Getsuga Tensho / Tensa Getsuga.

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))
local AstaStyle = require(script.Parent:WaitForChild("AstaStyle"))

export type PoseMap = BrawlerBase.PoseMap

local IchigoStyle = {}

IchigoStyle.AnglesDeg = BrawlerBase.AnglesDeg
IchigoStyle.ElbowBend = BrawlerBase.ElbowBend
IchigoStyle.KneeBend = BrawlerBase.KneeBend
IchigoStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
IchigoStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
IchigoStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
IchigoStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
IchigoStyle.Walk = AstaStyle.Walk
IchigoStyle.Run = AstaStyle.Run
IchigoStyle.Jump = BrawlerBase.Jump
IchigoStyle.DoubleJump = BrawlerBase.DoubleJump
IchigoStyle.Block = AstaStyle.Block
IchigoStyle.Dash = BrawlerBase.Dash
IchigoStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
IchigoStyle.Stunned = BrawlerBase.Stunned
IchigoStyle.GuardBroken = BrawlerBase.GuardBroken

function IchigoStyle.Idle(_j: any, now: number): PoseMap
	local breath = math.sin(now * 2.1)
	return {
		Root = CFrame.new(0, -0.10 + breath * 0.02, 0) * IchigoStyle.AnglesDeg(-4, 20, 0),
		Waist = IchigoStyle.AnglesDeg(-5 + breath * 1.0, -16, 0),
		Neck = IchigoStyle.AnglesDeg(8, -4, 0),
		RightShoulder = IchigoStyle.AnglesDeg(-18 + breath * 1.2, -16, 20),
		RightElbow = IchigoStyle.ElbowBend(28),
		RightWrist = IchigoStyle.AnglesDeg(-26, 8, -18),
		LeftShoulder = IchigoStyle.AnglesDeg(22 - breath * 1.2, 10, -10),
		LeftElbow = IchigoStyle.ElbowBend(56),
		RightHip = IchigoStyle.AnglesDeg(-12, 0, 5),
		RightKnee = IchigoStyle.KneeBend(18),
		LeftHip = IchigoStyle.AnglesDeg(16, 0, -5),
		LeftKnee = IchigoStyle.KneeBend(16),
	}
end

function IchigoStyle.GetM1Keyframes(_j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local guard: PoseMap = IchigoStyle.Idle(_j, 0)

	if step == 1 then
		-- M1-1: Corte cruzado rápido de direita-cima para esquerda-baixo (Zangetsu ágil)
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.14, 0.08) * IchigoStyle.AnglesDeg(4, -36, 0),
			Waist = IchigoStyle.AnglesDeg(8, -28, 0),
			Neck = IchigoStyle.AnglesDeg(-4, 46, 0),
			RightShoulder = IchigoStyle.AnglesDeg(132, -14, 34),
			RightElbow = IchigoStyle.ElbowBend(34),
			RightWrist = IchigoStyle.AnglesDeg(-12, 8, -22),
			LeftShoulder = IchigoStyle.AnglesDeg(34, 12, -16),
			LeftElbow = IchigoStyle.ElbowBend(64),
			RightHip = IchigoStyle.AnglesDeg(-18, 0, 6),
			RightKnee = IchigoStyle.KneeBend(22),
			LeftHip = IchigoStyle.AnglesDeg(22, 0, -6),
			LeftKnee = IchigoStyle.KneeBend(22),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.30) * IchigoStyle.AnglesDeg(-10, 42, 0),
			Waist = IchigoStyle.AnglesDeg(-12, 36, 0),
			Neck = IchigoStyle.AnglesDeg(16, -54, 0),
			RightShoulder = IchigoStyle.AnglesDeg(34, 54, -30),
			RightElbow = IchigoStyle.ElbowBend(10),
			RightWrist = IchigoStyle.AnglesDeg(-64, -10, -28),
			LeftShoulder = IchigoStyle.AnglesDeg(-26, 8, -24),
			LeftElbow = IchigoStyle.ElbowBend(46),
			RightHip = IchigoStyle.AnglesDeg(34, 0, 8),
			RightKnee = IchigoStyle.KneeBend(30),
			LeftHip = IchigoStyle.AnglesDeg(-28, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(16),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.20) * IchigoStyle.AnglesDeg(-6, 30, 0),
			Waist = IchigoStyle.AnglesDeg(-8, 24, 0),
			Neck = IchigoStyle.AnglesDeg(10, -40, 0),
			RightShoulder = IchigoStyle.AnglesDeg(20, 40, -24),
			RightElbow = IchigoStyle.ElbowBend(22),
			RightWrist = IchigoStyle.AnglesDeg(-50, -6, -20),
			LeftShoulder = IchigoStyle.AnglesDeg(-14, 10, -18),
			LeftElbow = IchigoStyle.ElbowBend(52),
			RightHip = IchigoStyle.AnglesDeg(22, 0, 6),
			RightKnee = IchigoStyle.KneeBend(22),
			LeftHip = IchigoStyle.AnglesDeg(-18, 0, -6),
			LeftKnee = IchigoStyle.KneeBend(16),
		}
		return guard, windup, peak, follow
	elseif step == 2 then
		-- M1-2: Corte reverso ágil esquerda -> direita na altura do tronco
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.16, 0.06) * IchigoStyle.AnglesDeg(-6, 46, 0),
			Waist = IchigoStyle.AnglesDeg(-8, 36, 0),
			Neck = IchigoStyle.AnglesDeg(12, -56, 0),
			RightShoulder = IchigoStyle.AnglesDeg(64, 58, -42),
			RightElbow = IchigoStyle.ElbowBend(28),
			RightWrist = IchigoStyle.AnglesDeg(-48, 12, 24),
			LeftShoulder = IchigoStyle.AnglesDeg(-18, 14, -22),
			LeftElbow = IchigoStyle.ElbowBend(52),
			RightHip = IchigoStyle.AnglesDeg(22, 0, 8),
			RightKnee = IchigoStyle.KneeBend(26),
			LeftHip = IchigoStyle.AnglesDeg(-18, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(20),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.32) * IchigoStyle.AnglesDeg(-12, -44, 0),
			Waist = IchigoStyle.AnglesDeg(-12, -36, 0),
			Neck = IchigoStyle.AnglesDeg(18, 56, 0),
			RightShoulder = IchigoStyle.AnglesDeg(86, -42, 46),
			RightElbow = IchigoStyle.ElbowBend(8),
			RightWrist = IchigoStyle.AnglesDeg(-66, 16, 36),
			LeftShoulder = IchigoStyle.AnglesDeg(34, 18, -24),
			LeftElbow = IchigoStyle.ElbowBend(68),
			RightHip = IchigoStyle.AnglesDeg(-28, 0, 8),
			RightKnee = IchigoStyle.KneeBend(18),
			LeftHip = IchigoStyle.AnglesDeg(34, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(30),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.22) * IchigoStyle.AnglesDeg(-8, -32, 0),
			Waist = IchigoStyle.AnglesDeg(-8, -26, 0),
			Neck = IchigoStyle.AnglesDeg(12, 42, 0),
			RightShoulder = IchigoStyle.AnglesDeg(78, -56, 36),
			RightElbow = IchigoStyle.ElbowBend(20),
			RightWrist = IchigoStyle.AnglesDeg(-54, 12, 28),
			LeftShoulder = IchigoStyle.AnglesDeg(26, 14, -18),
			LeftElbow = IchigoStyle.ElbowBend(62),
			RightHip = IchigoStyle.AnglesDeg(-18, 0, 6),
			RightKnee = IchigoStyle.KneeBend(20),
			LeftHip = IchigoStyle.AnglesDeg(22, 0, -6),
			LeftKnee = IchigoStyle.KneeBend(24),
		}
		return guard, windup, peak, follow
	elseif step == 3 then
		-- M1-3: Corte ascendente invertido fluido abrindo a defesa para cima
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.22, 0.06) * IchigoStyle.AnglesDeg(-10, 34, 0),
			Waist = IchigoStyle.AnglesDeg(-12, 26, 0),
			Neck = IchigoStyle.AnglesDeg(16, -42, 0),
			RightShoulder = IchigoStyle.AnglesDeg(-16, 32, -26),
			RightElbow = IchigoStyle.ElbowBend(34),
			RightWrist = IchigoStyle.AnglesDeg(-36, 0, -18),
			LeftShoulder = IchigoStyle.AnglesDeg(28, 18, -18),
			LeftElbow = IchigoStyle.ElbowBend(68),
			RightHip = IchigoStyle.AnglesDeg(22, 0, 8),
			RightKnee = IchigoStyle.KneeBend(32),
			LeftHip = IchigoStyle.AnglesDeg(-20, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(26),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.06, -0.28) * IchigoStyle.AnglesDeg(6, -34, 0),
			Waist = IchigoStyle.AnglesDeg(8, -28, 0),
			Neck = IchigoStyle.AnglesDeg(-6, 46, 0),
			RightShoulder = IchigoStyle.AnglesDeg(132, -18, 22),
			RightElbow = IchigoStyle.ElbowBend(12),
			RightWrist = IchigoStyle.AnglesDeg(-72, -12, 16),
			LeftShoulder = IchigoStyle.AnglesDeg(-24, 10, -24),
			LeftElbow = IchigoStyle.ElbowBend(46),
			RightHip = IchigoStyle.AnglesDeg(-24, 0, 8),
			RightKnee = IchigoStyle.KneeBend(18),
			LeftHip = IchigoStyle.AnglesDeg(32, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(26),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.08, -0.18) * IchigoStyle.AnglesDeg(4, -22, 0),
			Waist = IchigoStyle.AnglesDeg(4, -18, 0),
			Neck = IchigoStyle.AnglesDeg(-2, 32, 0),
			RightShoulder = IchigoStyle.AnglesDeg(144, -8, 16),
			RightElbow = IchigoStyle.ElbowBend(24),
			RightWrist = IchigoStyle.AnglesDeg(-58, -8, 12),
			LeftShoulder = IchigoStyle.AnglesDeg(-12, 10, -18),
			LeftElbow = IchigoStyle.ElbowBend(52),
			RightHip = IchigoStyle.AnglesDeg(-16, 0, 6),
			RightKnee = IchigoStyle.KneeBend(18),
			LeftHip = IchigoStyle.AnglesDeg(20, 0, -6),
			LeftKnee = IchigoStyle.KneeBend(20),
		}
		return guard, windup, peak, follow
	elseif step == 4 then
		-- M1-4: Estocada cortante rápida avançando em Shunpo curto
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.24, 0.14) * IchigoStyle.AnglesDeg(-10, -40, 0),
			Waist = IchigoStyle.AnglesDeg(-10, -28, 0),
			Neck = IchigoStyle.AnglesDeg(16, 52, 0),
			RightShoulder = IchigoStyle.AnglesDeg(-24, -18, 24),
			RightElbow = IchigoStyle.ElbowBend(96),
			RightWrist = IchigoStyle.AnglesDeg(-74, 0, -8),
			LeftShoulder = IchigoStyle.AnglesDeg(64, -8, -14),
			LeftElbow = IchigoStyle.ElbowBend(42),
			RightHip = IchigoStyle.AnglesDeg(-26, 0, 8),
			RightKnee = IchigoStyle.KneeBend(34),
			LeftHip = IchigoStyle.AnglesDeg(30, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(34),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.16, -0.42) * IchigoStyle.AnglesDeg(-16, 26, 0),
			Waist = IchigoStyle.AnglesDeg(-14, 24, 0),
			Neck = IchigoStyle.AnglesDeg(24, -38, 0),
			RightShoulder = IchigoStyle.AnglesDeg(88, 12, -8),
			RightElbow = IchigoStyle.ElbowBend(4),
			RightWrist = IchigoStyle.AnglesDeg(-86, 0, 0),
			LeftShoulder = IchigoStyle.AnglesDeg(-34, 6, -24),
			LeftElbow = IchigoStyle.ElbowBend(48),
			RightHip = IchigoStyle.AnglesDeg(38, 0, 8),
			RightKnee = IchigoStyle.KneeBend(34),
			LeftHip = IchigoStyle.AnglesDeg(-36, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(16),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.28) * IchigoStyle.AnglesDeg(-10, 36, 0),
			Waist = IchigoStyle.AnglesDeg(-8, 30, 0),
			Neck = IchigoStyle.AnglesDeg(16, -46, 0),
			RightShoulder = IchigoStyle.AnglesDeg(80, 32, -16),
			RightElbow = IchigoStyle.ElbowBend(14),
			RightWrist = IchigoStyle.AnglesDeg(-72, -10, -14),
			LeftShoulder = IchigoStyle.AnglesDeg(-22, 8, -20),
			LeftElbow = IchigoStyle.ElbowBend(52),
			RightHip = IchigoStyle.AnglesDeg(28, 0, 6),
			RightKnee = IchigoStyle.KneeBend(26),
			LeftHip = IchigoStyle.AnglesDeg(-24, 0, -6),
			LeftKnee = IchigoStyle.KneeBend(18),
		}
		return guard, windup, peak, follow
	else
		-- M1-5 (Finalizador): Corte amplo em arco crescente liberando pressão de Reiatsu
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.24, 0.12) * IchigoStyle.AnglesDeg(-6, -58, 0),
			Waist = IchigoStyle.AnglesDeg(-10, -42, 0),
			Neck = IchigoStyle.AnglesDeg(12, 74, 0),
			RightShoulder = IchigoStyle.AnglesDeg(78, -58, 46),
			RightElbow = IchigoStyle.ElbowBend(24),
			RightWrist = IchigoStyle.AnglesDeg(-58, -14, -26),
			LeftShoulder = IchigoStyle.AnglesDeg(54, -28, -14),
			LeftElbow = IchigoStyle.ElbowBend(52),
			RightHip = IchigoStyle.AnglesDeg(-26, 0, 8),
			RightKnee = IchigoStyle.KneeBend(30),
			LeftHip = IchigoStyle.AnglesDeg(30, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(30),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.40) * IchigoStyle.AnglesDeg(-14, 58, 0),
			Waist = IchigoStyle.AnglesDeg(-14, 44, 0),
			Neck = IchigoStyle.AnglesDeg(22, -74, 0),
			RightShoulder = IchigoStyle.AnglesDeg(88, 52, -42),
			RightElbow = IchigoStyle.ElbowBend(4),
			RightWrist = IchigoStyle.AnglesDeg(-76, -16, -34),
			LeftShoulder = IchigoStyle.AnglesDeg(-34, 8, -28),
			LeftElbow = IchigoStyle.ElbowBend(48),
			RightHip = IchigoStyle.AnglesDeg(38, 0, 8),
			RightKnee = IchigoStyle.KneeBend(34),
			LeftHip = IchigoStyle.AnglesDeg(-34, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.26) * IchigoStyle.AnglesDeg(-8, 72, 0),
			Waist = IchigoStyle.AnglesDeg(-10, 48, 0),
			Neck = IchigoStyle.AnglesDeg(14, -78, 0),
			RightShoulder = IchigoStyle.AnglesDeg(76, 68, -48),
			RightElbow = IchigoStyle.ElbowBend(18),
			RightWrist = IchigoStyle.AnglesDeg(-66, -12, -30),
			LeftShoulder = IchigoStyle.AnglesDeg(-22, 10, -24),
			LeftElbow = IchigoStyle.ElbowBend(52),
			RightHip = IchigoStyle.AnglesDeg(28, 0, 6),
			RightKnee = IchigoStyle.KneeBend(24),
			LeftHip = IchigoStyle.AnglesDeg(-24, 0, -6),
			LeftKnee = IchigoStyle.KneeBend(18),
		}
		return guard, windup, peak, follow
	end
end

function IchigoStyle.GetGetsugaGroundPose(j: any, elapsed: number, windup: number, totalDuration: number?): PoseMap
	-- Fase 1 (Windup curto): ergue a Zangetsu com as duas mãos acima/à frente da cabeça
	local overheadReady: PoseMap = {
		Root = CFrame.new(0, 0.04, 0.06) * IchigoStyle.AnglesDeg(4, 0, 0),
		Waist = IchigoStyle.AnglesDeg(4, 0, 0),
		Neck = IchigoStyle.AnglesDeg(-8, 0, 0),
		RightShoulder = IchigoStyle.AnglesDeg(142, 0, -28),
		RightElbow = IchigoStyle.ElbowBend(24),
		RightWrist = IchigoStyle.AnglesDeg(-129.5, -27.0, -7.2),
		LeftShoulder = IchigoStyle.AnglesDeg(142, 0, 28),
		LeftElbow = IchigoStyle.ElbowBend(24),
		LeftWrist = IchigoStyle.AnglesDeg(-129.5, 27.0, 7.2),
		RightHip = IchigoStyle.AnglesDeg(-12, 0, 6),
		RightKnee = IchigoStyle.KneeBend(18),
		LeftHip = IchigoStyle.AnglesDeg(14, 0, -6),
		LeftKnee = IchigoStyle.KneeBend(18),
	}
	-- Fase 2 e 3 (Cravada + Canalização): ombros e braços descem com força abaixo do peito/cintura,
	-- tronco inclinado ~30° para frente, base baixa e Zangetsu apontada verticalmente para baixo (-Y) no chão
	local function buildPlantedPose(trembleAmp: number): PoseMap
		local vib = math.sin(elapsed * 46) * trembleAmp
		local vibArm = math.cos(elapsed * 54) * (trembleAmp * 1.4)
		return {
			Root = CFrame.new(0, -0.44, -0.18) * IchigoStyle.AnglesDeg(-16 + vib * 0.45, 0, 0),
			Waist = IchigoStyle.AnglesDeg(-14 + vib * 0.55, 0, 0),
			Neck = IchigoStyle.AnglesDeg(22, 0, 0),
			RightShoulder = IchigoStyle.AnglesDeg(46 + vibArm, 0, -34),
			RightElbow = IchigoStyle.ElbowBend(26 - vibArm * 0.7),
			RightWrist = IchigoStyle.AnglesDeg(-135.1, -32.5, -10.5),
			LeftShoulder = IchigoStyle.AnglesDeg(46 + vibArm, 0, 34),
			LeftElbow = IchigoStyle.ElbowBend(26 - vibArm * 0.7),
			LeftWrist = IchigoStyle.AnglesDeg(-135.1, 32.5, 10.5),
			RightHip = IchigoStyle.AnglesDeg(42, 0, 8),
			RightKnee = IchigoStyle.KneeBend(50),
			LeftHip = IchigoStyle.AnglesDeg(-28, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(46),
		}
	end

	local slamTime = 0.28
	local raiseT = slamTime * 0.30
	local totalDur = totalDuration or (math.max(slamTime + 0.16, windup) + 0.30)
	local recStart = math.max(slamTime + 0.12, totalDur * 0.80)

	local idle = IchigoStyle.Idle(j, os.clock())
	local out: PoseMap = {}
	local function blendMap(a: PoseMap, b: PoseMap, alpha: number)
		for k, cfA in a do
			local cfB = b[k] or CFrame.identity
			out[k] = cfA:Lerp(cfB, alpha)
		end
		for k, cfB in b do
			if not out[k] then
				out[k] = CFrame.identity:Lerp(cfB, alpha)
			end
		end
	end

	if elapsed < raiseT then
		blendMap(idle, overheadReady, IchigoStyle.EaseOutCubic(elapsed / math.max(0.01, raiseT)))
		return out
	elseif elapsed < slamTime then
		local slamAlpha = IchigoStyle.EaseOutQuint((elapsed - raiseT) / math.max(0.01, slamTime - raiseT))
		blendMap(overheadReady, buildPlantedPose(0), slamAlpha)
		return out
	elseif elapsed < recStart then
		local isBlast = elapsed >= math.max(slamTime, windup - 0.02)
		return buildPlantedPose(if isBlast then 2.2 else 0.9)
	else
		local recAlpha = math.clamp((elapsed - recStart) / math.max(0.01, totalDur - recStart), 0, 1)
		blendMap(buildPlantedPose(0.4), idle, IchigoStyle.EaseInOutSine(recAlpha))
		return out
	end
end

-- Pose da Órbita Shunpo: corpo inteiro inclinado na direção que está correndo pela órbita, apenas a cabeça vira olhando para o inimigo
function IchigoStyle.GetShunpoOrbitPose(_j: any, now: number): PoseMap
	local stride = math.sin(now * 28)
	return {
		Root = CFrame.new(0, -0.22 + math.abs(stride) * 0.06, 0) * IchigoStyle.AnglesDeg(-22, 0, -14),
		Waist = IchigoStyle.AnglesDeg(-18, -4, 0),
		Neck = IchigoStyle.AnglesDeg(30, -82, 8),
		RightShoulder = IchigoStyle.AnglesDeg(-38 - stride * 8, -14, 18),
		RightElbow = IchigoStyle.ElbowBend(20),
		RightWrist = IchigoStyle.AnglesDeg(-18, 0, -10),
		LeftShoulder = IchigoStyle.AnglesDeg(32 + stride * 18, 8, -14),
		LeftElbow = IchigoStyle.ElbowBend(56),
		RightHip = IchigoStyle.AnglesDeg(stride * 38, 0, 6),
		RightKnee = IchigoStyle.KneeBend(math.max(10, -stride * 42 + 24)),
		LeftHip = IchigoStyle.AnglesDeg(-stride * 38, 0, -6),
		LeftKnee = IchigoStyle.KneeBend(math.max(10, stride * 42 + 24)),
	}
end

function IchigoStyle.GetSkillKeyframes(_j: any, skillId: string, _now: number): (PoseMap, PoseMap, PoseMap)
	if skillId == "GetsugaTensho" then
		return AstaStyle.GetSkillKeyframes(_j, "BlackSlash", _now)
	elseif skillId == "ShunpoStrike" then
		local prep: PoseMap = {
			Root = CFrame.new(0, -0.26, 0.08) * IchigoStyle.AnglesDeg(-18, -32, 0),
			Waist = IchigoStyle.AnglesDeg(-18, -24, 0),
			RightShoulder = IchigoStyle.AnglesDeg(18, -48, 72),
			RightElbow = IchigoStyle.ElbowBend(16),
			RightWrist = IchigoStyle.AnglesDeg(-76, 0, 0),
		}
		local cut: PoseMap = {
			Root = CFrame.new(0, -0.16, -0.36) * IchigoStyle.AnglesDeg(-12, 46, 0),
			Waist = IchigoStyle.AnglesDeg(-14, 42, 0),
			RightShoulder = IchigoStyle.AnglesDeg(24, 62, 68),
			RightElbow = IchigoStyle.ElbowBend(8),
			RightWrist = IchigoStyle.AnglesDeg(-82, 0, 0),
		}
		return prep, cut, IchigoStyle.Idle(_j, os.clock())
	elseif skillId == "ShunpoOrbit" then
		local crouch: PoseMap = {
			Root = CFrame.new(0, -0.32, -0.14) * IchigoStyle.AnglesDeg(-22, -20, 0),
			Waist = IchigoStyle.AnglesDeg(-18, -18, 0),
			Neck = IchigoStyle.AnglesDeg(24, 20, 0),
			RightShoulder = IchigoStyle.AnglesDeg(-28, -34, 24),
			RightElbow = IchigoStyle.ElbowBend(22),
			RightWrist = IchigoStyle.AnglesDeg(-48, 0, -14),
			LeftShoulder = IchigoStyle.AnglesDeg(42, 22, -18),
			LeftElbow = IchigoStyle.ElbowBend(64),
			RightHip = IchigoStyle.AnglesDeg(46, 0, 8),
			RightKnee = IchigoStyle.KneeBend(48),
			LeftHip = IchigoStyle.AnglesDeg(-42, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(34),
		}
		return crouch, crouch, IchigoStyle.Idle(_j, os.clock())
	end

	local idle = IchigoStyle.Idle(_j, _now)
	return idle, idle, idle
end

function IchigoStyle.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	if skillId == "ShunpoStrike" then
		return {
			Root = CFrame.new(0, -0.18, -0.44) * IchigoStyle.AnglesDeg(-12, 46, 0),
			Waist = IchigoStyle.AnglesDeg(-14, 42, 0),
			Neck = IchigoStyle.AnglesDeg(12, -38, 0),
			RightShoulder = IchigoStyle.AnglesDeg(22, 64, 72),
			RightElbow = IchigoStyle.ElbowBend(8),
			RightWrist = IchigoStyle.AnglesDeg(-84, 0, 0),
			LeftShoulder = IchigoStyle.AnglesDeg(-28, 0, -24),
			LeftElbow = IchigoStyle.ElbowBend(44),
			RightHip = IchigoStyle.AnglesDeg(34, 0, 8),
			RightKnee = IchigoStyle.KneeBend(34),
			LeftHip = IchigoStyle.AnglesDeg(-36, 0, -8),
			LeftKnee = IchigoStyle.KneeBend(14),
		}
	end
	return IchigoStyle.Idle(_j, os.clock())
end

function IchigoStyle.GetTensaGetsugaAttackerPose(j: any, elapsed: number): PoseMap
	return AstaStyle.GetBlackDividerAttackerPose(j, elapsed)
end

function IchigoStyle.GetTensaGetsugaVictimPose(j: any, elapsed: number): PoseMap
	return AstaStyle.GetBlackDividerVictimPose(j, elapsed)
end

return IchigoStyle
