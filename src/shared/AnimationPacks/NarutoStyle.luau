--!strict

-- Pacote de animações R15 próprio do Naruto Clássico:
-- Corrida ninja com braços inclinados para trás, taijutsu ágil, Rasengan na palma direita e garras da Kyuubi.

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))
local YujiStyle = require(script.Parent:WaitForChild("YujiStyle"))
local GrabPaths = require(script.Parent.Parent:WaitForChild("GrabPaths"))

export type PoseMap = BrawlerBase.PoseMap

local NarutoStyle = {}

NarutoStyle.AnglesDeg = BrawlerBase.AnglesDeg
NarutoStyle.ElbowBend = BrawlerBase.ElbowBend
NarutoStyle.KneeBend = BrawlerBase.KneeBend
NarutoStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
NarutoStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
NarutoStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
NarutoStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
NarutoStyle.Walk = BrawlerBase.Walk
NarutoStyle.Jump = BrawlerBase.Jump
NarutoStyle.DoubleJump = BrawlerBase.DoubleJump
NarutoStyle.Block = BrawlerBase.Block
NarutoStyle.Dash = BrawlerBase.Dash
NarutoStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
NarutoStyle.Stunned = BrawlerBase.Stunned
NarutoStyle.GuardBroken = BrawlerBase.GuardBroken

local function lerpPose(a: PoseMap, b: PoseMap, t: number): PoseMap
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

function NarutoStyle.Idle(_j: any, now: number): PoseMap
	local breath = math.sin(now * 2.4)
	return {
		Root = CFrame.new(0, -0.10 + breath * 0.02, 0) * NarutoStyle.AnglesDeg(-4, 16, 0),
		Waist = NarutoStyle.AnglesDeg(-6 + breath * 1.0, -12, 0),
		Neck = NarutoStyle.AnglesDeg(8, -4, 0),
		RightShoulder = NarutoStyle.AnglesDeg(34 + breath * 1.4, -14, 12),
		RightElbow = NarutoStyle.ElbowBend(78),
		LeftShoulder = NarutoStyle.AnglesDeg(28 - breath * 1.2, 16, -12),
		LeftElbow = NarutoStyle.ElbowBend(84),
		RightHip = NarutoStyle.AnglesDeg(-12, 0, 5),
		RightKnee = NarutoStyle.KneeBend(18),
		LeftHip = NarutoStyle.AnglesDeg(16, 0, -5),
		LeftKnee = NarutoStyle.KneeBend(18),
	}
end

function NarutoStyle.Run(_j: any, now: number, speed: number, overridePhase: number?): PoseMap
	-- Corrida icônica de ninja inclinado para frente com os dois braços jogados para trás
	local cadence = 15.0 * math.clamp(speed / 24, 0.8, 1.35)
	local phase = if overridePhase ~= nil then overridePhase else (now * cadence)
	local legSin = math.sin(phase)
	local legCos = math.cos(phase)
	local bounce = -math.cos(phase * 2) * 0.12 - 0.18

	return {
		Root = CFrame.new(legCos * 0.03, bounce, 0) * NarutoStyle.AnglesDeg(-28, legSin * 6, legCos * 2.0),
		Waist = NarutoStyle.AnglesDeg(-32, -legSin * 4, -legCos * 2.0),
		Neck = NarutoStyle.AnglesDeg(50, legSin * 2, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-62 - legCos * 3, -16, 18),
		RightElbow = NarutoStyle.ElbowBend(12),
		LeftShoulder = NarutoStyle.AnglesDeg(-62 + legCos * 3, 16, -18),
		LeftElbow = NarutoStyle.ElbowBend(12),
		RightHip = NarutoStyle.AnglesDeg(legSin * 54 + 14, 0, 4),
		RightKnee = NarutoStyle.KneeBend(22 + math.max(0, legCos) * 58 + math.max(0, -legSin) * 34),
		RightAnkle = NarutoStyle.AnglesDeg(-legSin * 18 + math.max(0, legCos) * 14, 0, 0),
		LeftHip = NarutoStyle.AnglesDeg(-legSin * 54 + 14, 0, -4),
		LeftKnee = NarutoStyle.KneeBend(22 + math.max(0, -legCos) * 58 + math.max(0, legSin) * 34),
		LeftAnkle = NarutoStyle.AnglesDeg(legSin * 18 + math.max(0, -legCos) * 14, 0, 0),
	}
end

function NarutoStyle.GetM1Keyframes(j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	return BrawlerBase.GetM1Keyframes(j, step)
end

function NarutoStyle.GetSkillKeyframes(_j: any, skillId: string, _now: number): (PoseMap, PoseMap, PoseMap)
	if skillId == "CloneRush" then
		-- Selo cruzado de Kage Bunshin na frente do peito
		local seal: PoseMap = {
			Root = CFrame.new(0, -0.14, 0) * NarutoStyle.AnglesDeg(-6, 0, 0),
			Waist = NarutoStyle.AnglesDeg(-6, 0, 0),
			Neck = NarutoStyle.AnglesDeg(10, 0, 0),
			RightShoulder = NarutoStyle.AnglesDeg(64, 34, -22),
			RightElbow = NarutoStyle.ElbowBend(96),
			LeftShoulder = NarutoStyle.AnglesDeg(64, -34, 22),
			LeftElbow = NarutoStyle.ElbowBend(96),
		}
		local release: PoseMap = {
			Root = CFrame.new(0, -0.18, -0.22) * NarutoStyle.AnglesDeg(-14, 0, 0),
			Waist = NarutoStyle.AnglesDeg(-14, 0, 0),
			RightShoulder = NarutoStyle.AnglesDeg(86, -18, 12),
			RightElbow = NarutoStyle.ElbowBend(22),
			LeftShoulder = NarutoStyle.AnglesDeg(86, 18, -12),
			LeftElbow = NarutoStyle.ElbowBend(22),
		}
		return seal, release, NarutoStyle.Idle(_j, os.clock())
	elseif skillId == "Rasengan" then
		local charge: PoseMap = {
			Root = CFrame.new(0, -0.24, 0.08) * NarutoStyle.AnglesDeg(-16, -24, 0),
			Waist = NarutoStyle.AnglesDeg(-16, -20, 0),
			Neck = NarutoStyle.AnglesDeg(24, 28, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-48, -16, 14),
			RightElbow = NarutoStyle.ElbowBend(24),
			LeftShoulder = NarutoStyle.AnglesDeg(48, -18, -16),
			LeftElbow = NarutoStyle.ElbowBend(74),
		}
		local dashHold: PoseMap = {
			Root = CFrame.new(0, -0.22, -0.24) * NarutoStyle.AnglesDeg(-26, -12, 0),
			Waist = NarutoStyle.AnglesDeg(-22, -16, 0),
			Neck = NarutoStyle.AnglesDeg(36, 14, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-58, -14, 16),
			RightElbow = NarutoStyle.ElbowBend(20),
			LeftShoulder = NarutoStyle.AnglesDeg(54, 10, -14),
			LeftElbow = NarutoStyle.ElbowBend(64),
		}
		return charge, dashHold, NarutoStyle.Idle(_j, os.clock())
	end

	local idle = NarutoStyle.Idle(_j, _now)
	return idle, idle, idle
end

function NarutoStyle.GetRasenganFormPose(_j: any, elapsed: number, windup: number): PoseMap
	local dur = math.max(windup, 0.05)
	local alpha = math.clamp(elapsed / dur, 0, 1)
	local enter = NarutoStyle.EaseOutCubic(math.clamp(elapsed / 0.28, 0, 1))
	local jitter = math.sin(elapsed * 26) * 1.3 * alpha
	local rootRot = NarutoStyle.AnglesDeg(-4, -18 * enter, 0)
	local waistRot = NarutoStyle.AnglesDeg(-6, -24 * enter, 0)
	local armAim = CFrame.Angles(0, math.rad(14), math.rad(28 + (64 + jitter) * enter))
	return {
		Root = CFrame.new(0, -0.14 * enter, 0) * rootRot,
		Waist = waistRot,
		Neck = NarutoStyle.AnglesDeg(6 * enter, -30 * enter, 0),
		-- Braço direito estendido para a direita/meio mantendo Naruto à esquerda, Rasengan ao centro e clone à direita
		RightShoulder = (rootRot * waistRot):Inverse() * armAim,
		RightElbow = NarutoStyle.ElbowBend(42 - 32 * enter),
		RightWrist = NarutoStyle.AnglesDeg(0, 0, -12 * enter),
		LeftShoulder = NarutoStyle.AnglesDeg(28, 16, -18),
		LeftElbow = NarutoStyle.ElbowBend(68),
		RightHip = NarutoStyle.AnglesDeg(-10, 0, 10),
		RightKnee = NarutoStyle.KneeBend(24),
		LeftHip = NarutoStyle.AnglesDeg(12, 0, -10),
		LeftKnee = NarutoStyle.KneeBend(22),
	}
end

function NarutoStyle.GetRasenganIdlePose(j: any, now: number): PoseMap
	local pose = NarutoStyle.Idle(j, now)
	local breath = math.sin(now * 2.4)
	pose.RightShoulder = NarutoStyle.AnglesDeg(18 + breath * 1.2, -10, 16)
	pose.RightElbow = NarutoStyle.ElbowBend(46)
	pose.RightWrist = NarutoStyle.AnglesDeg(-10, 6, -8)
	return pose
end

function NarutoStyle.GetRasenganRunPose(j: any, now: number, speed: number): PoseMap
	local pose = NarutoStyle.Run(j, now, speed)
	local rootRot = (pose.Root or CFrame.identity).Rotation
	local waistRot = (pose.Waist or CFrame.identity).Rotation
	pose.RightShoulder = (rootRot * waistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0)
	pose.RightElbow = NarutoStyle.ElbowBend(0)
	pose.RightWrist = CFrame.identity
	return pose
end

function NarutoStyle.GetRasenganVictimSpinPose(elapsed: number): PoseMap
	-- Giro em roll no eixo Z, semelhante a um volante de carro / ponteiro de relógio de frente para o impacto
	return {
		Root = CFrame.Angles(0, 0, math.rad(elapsed * 1150)),
		Waist = NarutoStyle.AnglesDeg(-8, 0, 0),
		Neck = NarutoStyle.AnglesDeg(-8, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(18, 0, 56),
		RightElbow = NarutoStyle.ElbowBend(38),
		LeftShoulder = NarutoStyle.AnglesDeg(18, 0, -56),
		LeftElbow = NarutoStyle.ElbowBend(38),
		RightHip = NarutoStyle.AnglesDeg(-10, 0, 16),
		RightKnee = NarutoStyle.KneeBend(26),
		LeftHip = NarutoStyle.AnglesDeg(-10, 0, -16),
		LeftKnee = NarutoStyle.KneeBend(26),
	}
end

function NarutoStyle.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	if skillId == "Rasengan" then
		return {
			Root = CFrame.new(0, -0.20, -0.34) * NarutoStyle.AnglesDeg(-16, 26, 0),
			Waist = NarutoStyle.AnglesDeg(-18, 28, 0),
			Neck = NarutoStyle.AnglesDeg(26, -34, 0),
			RightShoulder = NarutoStyle.AnglesDeg(96, 12, 8),
			RightElbow = NarutoStyle.ElbowBend(10),
			LeftShoulder = NarutoStyle.AnglesDeg(-36, 0, -24),
			LeftElbow = NarutoStyle.ElbowBend(46),
			RightHip = NarutoStyle.AnglesDeg(36, 0, 8),
			RightKnee = NarutoStyle.KneeBend(38),
			LeftHip = NarutoStyle.AnglesDeg(-32, 0, -8),
			LeftKnee = NarutoStyle.KneeBend(18),
		}
	end
	return NarutoStyle.Idle(_j, os.clock())
end

function NarutoStyle.GetUzumakiApproachPose(
	_j: any,
	elapsed: number,
	windup: number,
	totalDuration: number,
	animClock: number
): PoseMap
	local idle = NarutoStyle.Idle(_j, animClock)
	local takeoffDash, midDash = NarutoStyle.GetDashKeyframes(_j, "Forward")
	local runPose = NarutoStyle.Run(_j, animClock, 24)

	local w = math.max(0.04, windup)
	local burstT = GrabPaths.UzumakiBarrageApproachBurstTime
	local dashT = GrabPaths.UzumakiBarrageApproachDashTime
	local blendToRun = 0.11

	if elapsed < w then
		local t = math.clamp(elapsed / w, 0, 1)
		return lerpPose(idle, takeoffDash, NarutoStyle.EaseOutCubic(t))
	elseif elapsed < w + burstT then
		local t = math.clamp((elapsed - w) / math.max(0.01, burstT), 0, 1)
		return lerpPose(takeoffDash, midDash, NarutoStyle.EaseOutCubic(t))
	elseif elapsed < w + dashT then
		local runElapsed = elapsed - (w + burstT)
		if runElapsed < blendToRun then
			return lerpPose(midDash, runPose, NarutoStyle.EaseOutCubic(runElapsed / blendToRun))
		end
		return runPose
	else
		local rem = math.max(0.05, totalDuration - (w + dashT))
		local t = math.clamp((elapsed - (w + dashT)) / rem, 0, 1)
		return lerpPose(runPose, idle, NarutoStyle.EaseInOutSine(t))
	end
end

function NarutoStyle.GetUzumakiBarrageAttackerPose(_j: any, elapsed: number, totalDuration: number?): PoseMap
	local total = totalDuration or GrabPaths.UzumakiBarrageTotalDuration
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local F = GrabPaths.UzumakiBarrageFractions
	local idle = NarutoStyle.Idle(_j, elapsed)

	-- 1) Selo cruzado ágil -> armar o soco direito girando o quadril
	local sealCross: PoseMap = {
		Root = CFrame.new(0, -0.14, 0) * NarutoStyle.AnglesDeg(-8, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-10, 0, 0),
		Neck = NarutoStyle.AnglesDeg(12, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(64, 34, -22),
		RightElbow = NarutoStyle.ElbowBend(96),
		LeftShoulder = NarutoStyle.AnglesDeg(64, -34, 22),
		LeftElbow = NarutoStyle.ElbowBend(96),
		RightHip = NarutoStyle.AnglesDeg(20, 0, 6),
		RightKnee = NarutoStyle.KneeBend(30),
		LeftHip = NarutoStyle.AnglesDeg(-14, 0, -6),
		LeftKnee = NarutoStyle.KneeBend(24),
	}

	local punchCock: PoseMap = {
		Root = CFrame.new(0, -0.22, 0.10) * NarutoStyle.AnglesDeg(-10, -28, 0),
		Waist = NarutoStyle.AnglesDeg(-14, -32, 0),
		Neck = NarutoStyle.AnglesDeg(16, 46, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-36, -24, 18),
		RightElbow = NarutoStyle.ElbowBend(98),
		RightWrist = NarutoStyle.AnglesDeg(0, 0, 10),
		LeftShoulder = NarutoStyle.AnglesDeg(78, 12, -10),
		LeftElbow = NarutoStyle.ElbowBend(34),
		RightHip = NarutoStyle.AnglesDeg(-20, 0, 8),
		RightKnee = NarutoStyle.KneeBend(38),
		LeftHip = NarutoStyle.AnglesDeg(36, 0, -8),
		LeftKnee = NarutoStyle.KneeBend(44),
	}

	-- 2) Soco direito potente mandando o alvo na direção dos 3 clones
	local punchStrike: PoseMap = {
		Root = CFrame.new(0, -0.20, -0.26) * NarutoStyle.AnglesDeg(-20, 38, 0),
		Waist = NarutoStyle.AnglesDeg(-20, 42, 0),
		Neck = NarutoStyle.AnglesDeg(24, -56, 0),
		RightShoulder = NarutoStyle.AnglesDeg(94, 14, 6),
		RightElbow = NarutoStyle.ElbowBend(6),
		RightWrist = NarutoStyle.AnglesDeg(4, 0, -8),
		LeftShoulder = NarutoStyle.AnglesDeg(-38, -8, -24),
		LeftElbow = NarutoStyle.ElbowBend(46),
		RightHip = NarutoStyle.AnglesDeg(38, 0, 8),
		RightKnee = NarutoStyle.KneeBend(42),
		RightAnkle = NarutoStyle.AnglesDeg(-10, 0, 0),
		LeftHip = NarutoStyle.AnglesDeg(-32, 0, -8),
		LeftKnee = NarutoStyle.KneeBend(20),
	}

	-- 3) Transição de corrida aérea -> apoio e impulso no 4º clone
	local vaultStep: PoseMap = {
		Root = CFrame.new(0, -0.24, -0.06) * NarutoStyle.AnglesDeg(-24, -8, 0),
		Waist = NarutoStyle.AnglesDeg(-22, 6, 0),
		Neck = NarutoStyle.AnglesDeg(30, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-54, -12, 18),
		RightElbow = NarutoStyle.ElbowBend(22),
		LeftShoulder = NarutoStyle.AnglesDeg(-48, 12, -18),
		LeftElbow = NarutoStyle.ElbowBend(28),
		RightHip = NarutoStyle.AnglesDeg(48, 0, 6),
		RightKnee = NarutoStyle.KneeBend(64),
		LeftHip = NarutoStyle.AnglesDeg(-24, 0, -6),
		LeftKnee = NarutoStyle.KneeBend(34),
	}

	local vaultLaunch: PoseMap = {
		Root = CFrame.new(0, 0.06, 0) * NarutoStyle.AnglesDeg(12, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-18, 0, 0),
		Neck = NarutoStyle.AnglesDeg(20, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(56, 0, 32),
		RightElbow = NarutoStyle.ElbowBend(38),
		LeftShoulder = NarutoStyle.AnglesDeg(56, 0, -32),
		LeftElbow = NarutoStyle.ElbowBend(38),
		RightHip = NarutoStyle.AnglesDeg(-32, 0, 6),
		RightKnee = NarutoStyle.KneeBend(14),
		RightAnkle = NarutoStyle.AnglesDeg(-26, 0, 0),
		LeftHip = NarutoStyle.AnglesDeg(68, 0, -6),
		LeftKnee = NarutoStyle.KneeBend(92),
	}

	-- 4) Mortal agrupado fluido (360° sem snap saindo do vaultLaunch)
	local airTuckBase: PoseMap = {
		Root = NarutoStyle.AnglesDeg(-12, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-26, 0, 0),
		Neck = NarutoStyle.AnglesDeg(28, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(112, 0, 32),
		RightElbow = NarutoStyle.ElbowBend(44),
		LeftShoulder = NarutoStyle.AnglesDeg(112, 0, -32),
		LeftElbow = NarutoStyle.ElbowBend(44),
		RightHip = NarutoStyle.AnglesDeg(78, 0, 8),
		RightKnee = NarutoStyle.KneeBend(92),
		RightAnkle = NarutoStyle.AnglesDeg(-18, 0, 0),
		LeftHip = NarutoStyle.AnglesDeg(58, 0, -8),
		LeftKnee = NarutoStyle.KneeBend(86),
		LeftAnkle = NarutoStyle.AnglesDeg(-18, 0, 0),
	}

	-- 5) Abertura no ápice -> chute de calcanhar em chicote
	local heelWindup: PoseMap = {
		Root = NarutoStyle.AnglesDeg(22, -26, 0),
		Waist = NarutoStyle.AnglesDeg(18, -18, 0),
		Neck = NarutoStyle.AnglesDeg(22, 24, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-34, 0, 52),
		RightElbow = NarutoStyle.ElbowBend(24),
		LeftShoulder = NarutoStyle.AnglesDeg(76, 0, -34),
		LeftElbow = NarutoStyle.ElbowBend(34),
		RightHip = NarutoStyle.AnglesDeg(110, 0, 6),
		RightKnee = NarutoStyle.KneeBend(34),
		RightAnkle = NarutoStyle.AnglesDeg(-16, 0, 0),
		LeftHip = NarutoStyle.AnglesDeg(-34, 0, -6),
		LeftKnee = NarutoStyle.KneeBend(46),
	}

	local heelWhipMid: PoseMap = {
		Root = NarutoStyle.AnglesDeg(-4, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-8, 0, 0),
		Neck = NarutoStyle.AnglesDeg(28, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-42, 0, 56),
		RightElbow = NarutoStyle.ElbowBend(22),
		LeftShoulder = NarutoStyle.AnglesDeg(22, 0, -48),
		LeftElbow = NarutoStyle.ElbowBend(28),
		RightHip = NarutoStyle.AnglesDeg(88, 0, 6),
		RightKnee = NarutoStyle.KneeBend(20),
		RightAnkle = NarutoStyle.AnglesDeg(-22, 0, 0),
		LeftHip = NarutoStyle.AnglesDeg(-36, 0, -6),
		LeftKnee = NarutoStyle.KneeBend(52),
	}

	local heelSlam: PoseMap = {
		Root = CFrame.new(0, -0.22, -0.26) * NarutoStyle.AnglesDeg(-36, 18, 0),
		Waist = NarutoStyle.AnglesDeg(-32, 14, 0),
		Neck = NarutoStyle.AnglesDeg(40, -16, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-50, 0, 56),
		RightElbow = NarutoStyle.ElbowBend(18),
		LeftShoulder = NarutoStyle.AnglesDeg(-40, 0, -52),
		LeftElbow = NarutoStyle.ElbowBend(24),
		RightHip = NarutoStyle.AnglesDeg(66, 0, 6),
		RightKnee = NarutoStyle.KneeBend(4),
		RightAnkle = NarutoStyle.AnglesDeg(-28, 0, 0),
		LeftHip = NarutoStyle.AnglesDeg(-42, 0, -6),
		LeftKnee = NarutoStyle.KneeBend(62),
	}

	local heelSquash: PoseMap = {
		Root = CFrame.new(0, -0.34, -0.14) * NarutoStyle.AnglesDeg(-18, 8, 0),
		Waist = NarutoStyle.AnglesDeg(-18, 6, 0),
		Neck = NarutoStyle.AnglesDeg(24, -6, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-32, 0, 38),
		RightElbow = NarutoStyle.ElbowBend(28),
		LeftShoulder = NarutoStyle.AnglesDeg(-28, 0, -38),
		LeftElbow = NarutoStyle.ElbowBend(28),
		RightHip = NarutoStyle.AnglesDeg(36, 0, 8),
		RightKnee = NarutoStyle.KneeBend(54),
		LeftHip = NarutoStyle.AnglesDeg(-18, 0, -8),
		LeftKnee = NarutoStyle.KneeBend(48),
	}

	local sealDone = F.Surround * 0.62
	local cockEnd = F.Surround + (F.PunchHit - F.Surround) * 0.30
	local vaultRunEnd = F.PunchHit + (F.VaultPush - F.PunchHit) * 0.62
	local flipEnd = F.SlamStart - 0.08
	local whipMid = F.SlamStart + (F.FinisherImpact - F.SlamStart) * 0.45
	local squashEnd = F.FinisherImpact + 0.055

	if u < sealDone then
		return lerpPose(idle, sealCross, NarutoStyle.EaseOutCubic(math.clamp(u / sealDone, 0, 1)))
	elseif u < cockEnd then
		local t = math.clamp((u - sealDone) / math.max(0.01, cockEnd - sealDone), 0, 1)
		return lerpPose(sealCross, punchCock, NarutoStyle.EaseInOutCubic(t))
	elseif u < F.PunchHit then
		local t = math.clamp((u - cockEnd) / math.max(0.01, F.PunchHit - cockEnd), 0, 1)
		return lerpPose(punchCock, punchStrike, NarutoStyle.EaseOutQuint(t))
	elseif u < vaultRunEnd then
		local t = math.clamp((u - F.PunchHit) / math.max(0.01, vaultRunEnd - F.PunchHit), 0, 1)
		return lerpPose(punchStrike, vaultStep, NarutoStyle.EaseInOutCubic(t))
	elseif u < F.VaultPush then
		local t = math.clamp((u - vaultRunEnd) / math.max(0.01, F.VaultPush - vaultRunEnd), 0, 1)
		return lerpPose(vaultStep, vaultLaunch, NarutoStyle.EaseOutCubic(t))
	elseif u < flipEnd then
		local flipLin = math.clamp((u - F.VaultPush) / math.max(0.01, flipEnd - F.VaultPush), 0, 1)
		local spinDeg = NarutoStyle.EaseInOutCubic(flipLin) * 360
		local limbBlend = NarutoStyle.EaseOutCubic(math.clamp(flipLin / 0.34, 0, 1))
		local blended = lerpPose(vaultLaunch, airTuckBase, limbBlend)
		local pitchBase = 12 * (1 - limbBlend) - 12 * limbBlend
		blended.Root = CFrame.new(0, 0.06 * (1 - limbBlend), 0) * NarutoStyle.AnglesDeg(pitchBase - spinDeg, 0, 0)
		return blended
	elseif u < F.SlamStart then
		local t = math.clamp((u - flipEnd) / math.max(0.01, F.SlamStart - flipEnd), 0, 1)
		return lerpPose(airTuckBase, heelWindup, NarutoStyle.EaseInOutCubic(t))
	elseif u < whipMid then
		local t = math.clamp((u - F.SlamStart) / math.max(0.01, whipMid - F.SlamStart), 0, 1)
		return lerpPose(heelWindup, heelWhipMid, NarutoStyle.EaseInOutSine(t))
	elseif u < F.FinisherImpact then
		local t = math.clamp((u - whipMid) / math.max(0.01, F.FinisherImpact - whipMid), 0, 1)
		return lerpPose(heelWhipMid, heelSlam, NarutoStyle.EaseOutQuint(t))
	elseif u < squashEnd then
		local t = math.clamp((u - F.FinisherImpact) / math.max(0.01, squashEnd - F.FinisherImpact), 0, 1)
		return lerpPose(heelSlam, heelSquash, NarutoStyle.EaseOutCubic(t))
	else
		local t = math.clamp((u - squashEnd) / math.max(0.01, 1.0 - squashEnd), 0, 1)
		return lerpPose(heelSquash, idle, NarutoStyle.EaseInOutSine(t))
	end
end

function NarutoStyle.GetUzumakiBarrageVictimPose(_j: any, elapsed: number, totalDuration: number?): PoseMap
	local total = totalDuration or GrabPaths.UzumakiBarrageTotalDuration
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local F = GrabPaths.UzumakiBarrageFractions
	local flail = math.sin(u * 22) * 16

	local stunnedHold: PoseMap = {
		Root = NarutoStyle.AnglesDeg(-6, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-10, 0, 0),
		Neck = NarutoStyle.AnglesDeg(-14, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(24, 0, 34),
		RightElbow = NarutoStyle.ElbowBend(48),
		LeftShoulder = NarutoStyle.AnglesDeg(24, 0, -34),
		LeftElbow = NarutoStyle.ElbowBend(48),
		RightHip = NarutoStyle.AnglesDeg(10, 0, 6),
		RightKnee = NarutoStyle.KneeBend(22),
		LeftHip = NarutoStyle.AnglesDeg(-8, 0, -6),
		LeftKnee = NarutoStyle.KneeBend(18),
	}
	local gutPunchRecoil: PoseMap = {
		Root = NarutoStyle.AnglesDeg(16, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-34, 0, 0),
		Neck = NarutoStyle.AnglesDeg(36, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(46, 0, 62),
		RightElbow = NarutoStyle.ElbowBend(28),
		LeftShoulder = NarutoStyle.AnglesDeg(46, 0, -62),
		LeftElbow = NarutoStyle.ElbowBend(28),
		RightHip = NarutoStyle.AnglesDeg(28, 0, 10),
		RightKnee = NarutoStyle.KneeBend(46),
		LeftHip = NarutoStyle.AnglesDeg(22, 0, -10),
		LeftKnee = NarutoStyle.KneeBend(42),
	}
	local airJuggled: PoseMap = {
		Root = NarutoStyle.AnglesDeg(12, 0, 0),
		Waist = NarutoStyle.AnglesDeg(22, math.cos(u * 18) * 14, 0),
		Neck = NarutoStyle.AnglesDeg(22, flail * 0.45, 0),
		RightShoulder = NarutoStyle.AnglesDeg(54 + flail, 0, 62),
		RightElbow = NarutoStyle.ElbowBend(38),
		LeftShoulder = NarutoStyle.AnglesDeg(54 - flail, 0, -62),
		LeftElbow = NarutoStyle.ElbowBend(38),
		RightHip = NarutoStyle.AnglesDeg(24 + flail * 0.55, 0, 12),
		RightKnee = NarutoStyle.KneeBend(44),
		LeftHip = NarutoStyle.AnglesDeg(-14 - flail * 0.55, 0, -12),
		LeftKnee = NarutoStyle.KneeBend(34),
	}
	local floorCrush: PoseMap = {
		Root = NarutoStyle.AnglesDeg(8, 0, 0),
		Waist = NarutoStyle.AnglesDeg(18, 0, 0),
		Neck = NarutoStyle.AnglesDeg(26, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(32, 0, 68),
		RightElbow = NarutoStyle.ElbowBend(24),
		LeftShoulder = NarutoStyle.AnglesDeg(32, 0, -68),
		LeftElbow = NarutoStyle.ElbowBend(24),
		RightHip = NarutoStyle.AnglesDeg(-8, 0, 12),
		RightKnee = NarutoStyle.KneeBend(18),
		LeftHip = NarutoStyle.AnglesDeg(-8, 0, -12),
		LeftKnee = NarutoStyle.KneeBend(18),
	}

	local punchRecoilPeak = F.PunchHit + (F.CloneKick1 - F.PunchHit) * 0.34
	if u < F.PunchHit then
		local t = math.clamp(u / math.max(0.01, F.PunchHit), 0, 1)
		return lerpPose(stunnedHold, gutPunchRecoil, NarutoStyle.EaseInOutSine(t * 0.25))
	elseif u < punchRecoilPeak then
		local t = math.clamp((u - F.PunchHit) / math.max(0.01, punchRecoilPeak - F.PunchHit), 0, 1)
		return lerpPose(stunnedHold, gutPunchRecoil, NarutoStyle.EaseOutQuint(0.25 + t * 0.75))
	elseif u < F.CloneKick1 then
		local t = math.clamp((u - punchRecoilPeak) / math.max(0.01, F.CloneKick1 - punchRecoilPeak), 0, 1)
		return lerpPose(gutPunchRecoil, airJuggled, NarutoStyle.EaseInOutCubic(t))
	elseif u < F.SlamStart then
		return airJuggled
	elseif u < F.FinisherImpact then
		local t = math.clamp((u - F.SlamStart) / math.max(0.01, F.FinisherImpact - F.SlamStart), 0, 1)
		return lerpPose(airJuggled, floorCrush, NarutoStyle.EaseOutCubic(t))
	else
		return floorCrush
	end
end

function NarutoStyle.GetKyuubiFuryAttackerPose(_j: any, elapsed: number): PoseMap
	local idle = NarutoStyle.Idle(_j, elapsed)
	local feralGrab: PoseMap = {
		Root = CFrame.new(0, -0.28, -0.22) * NarutoStyle.AnglesDeg(-24, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-28, 0, 0),
		Neck = NarutoStyle.AnglesDeg(34, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(68, 22, 18),
		RightElbow = NarutoStyle.ElbowBend(44),
		LeftShoulder = NarutoStyle.AnglesDeg(68, -22, -18),
		LeftElbow = NarutoStyle.ElbowBend(44),
		RightHip = NarutoStyle.AnglesDeg(34, 0, 10),
		RightKnee = NarutoStyle.KneeBend(56),
		LeftHip = NarutoStyle.AnglesDeg(34, 0, -10),
		LeftKnee = NarutoStyle.KneeBend(56),
	}
	local feralSlam: PoseMap = {
		Root = CFrame.new(0, -0.34, -0.44) * NarutoStyle.AnglesDeg(-30, 22, 0),
		Waist = NarutoStyle.AnglesDeg(-34, 24, 0),
		Neck = NarutoStyle.AnglesDeg(42, -26, 0),
		RightShoulder = NarutoStyle.AnglesDeg(86, 16, 8),
		RightElbow = NarutoStyle.ElbowBend(10),
		LeftShoulder = NarutoStyle.AnglesDeg(-38, 0, -24),
		LeftElbow = NarutoStyle.ElbowBend(38),
		RightHip = NarutoStyle.AnglesDeg(46, 0, 8),
		RightKnee = NarutoStyle.KneeBend(56),
		LeftHip = NarutoStyle.AnglesDeg(-36, 0, -8),
		LeftKnee = NarutoStyle.KneeBend(24),
	}

	if elapsed < 0.22 then
		return lerpPose(idle, feralGrab, NarutoStyle.EaseOutCubic(elapsed / 0.22))
	elseif elapsed < 1.24 then
		return feralGrab
	elseif elapsed < 1.56 then
		return lerpPose(feralGrab, feralSlam, NarutoStyle.EaseOutQuint((elapsed - 1.24) / 0.32))
	else
		return lerpPose(feralSlam, idle, NarutoStyle.EaseInOutSine(math.clamp((elapsed - 1.56) / 0.38, 0, 1)))
	end
end

function NarutoStyle.GetKyuubiFuryVictimPose(j: any, elapsed: number): PoseMap
	return YujiStyle.GetCursedRushVictimPose(j, elapsed)
end

-- 4: Shuriken Vento Demoníaco (Selo com fumaça densa -> arremesso -> chute surpresa ou arremesso de kunai)
function NarutoStyle.GetFuumaSealPose(j: any, elapsed: number, duration: number): PoseMap
	local idle = NarutoStyle.Idle(j, os.clock())
	local seal: PoseMap = {
		Root = CFrame.new(0, -0.16, 0) * NarutoStyle.AnglesDeg(-8, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-8, 0, 0),
		Neck = NarutoStyle.AnglesDeg(12, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(68, 36, -24),
		RightElbow = NarutoStyle.ElbowBend(98),
		LeftShoulder = NarutoStyle.AnglesDeg(68, -36, 24),
		LeftElbow = NarutoStyle.ElbowBend(98),
		RightHip = NarutoStyle.AnglesDeg(-12, 0, 6),
		RightKnee = NarutoStyle.KneeBend(28),
		LeftHip = NarutoStyle.AnglesDeg(16, 0, -6),
		LeftKnee = NarutoStyle.KneeBend(26),
	}
	local readyHold: PoseMap = {
		Root = CFrame.new(0, -0.14, 0) * NarutoStyle.AnglesDeg(-6, -24, 0),
		Waist = NarutoStyle.AnglesDeg(-8, -22, 0),
		Neck = NarutoStyle.AnglesDeg(8, 38, 0),
		RightShoulder = NarutoStyle.AnglesDeg(96, -16, 32),
		RightElbow = NarutoStyle.ElbowBend(28),
		LeftShoulder = NarutoStyle.AnglesDeg(46, 20, -24),
		LeftElbow = NarutoStyle.ElbowBend(74),
		RightHip = NarutoStyle.AnglesDeg(-14, 0, 8),
		RightKnee = NarutoStyle.KneeBend(26),
		LeftHip = NarutoStyle.AnglesDeg(18, 0, -8),
		LeftKnee = NarutoStyle.KneeBend(22),
	}
	local d = math.max(0.4, duration)
	if elapsed < 0.14 then
		return lerpPose(idle, seal, NarutoStyle.EaseOutCubic(elapsed / 0.14))
	elseif elapsed < d * 0.72 then
		return seal
	else
		return lerpPose(seal, readyHold, NarutoStyle.EaseOutCubic(math.clamp((elapsed - d * 0.72) / math.max(0.08, d * 0.28), 0, 1)))
	end
end

function NarutoStyle.GetFuumaThrowPose(j: any, elapsed: number, windup: number, totalDur: number): PoseMap
	local idle = NarutoStyle.Idle(j, os.clock())
	local w = math.max(0.08, windup)
	local d = math.max(w + 0.12, totalDur)
	local windPose: PoseMap = {
		Root = CFrame.new(0, -0.16, 0) * NarutoStyle.AnglesDeg(-6, -34, 0),
		Waist = NarutoStyle.AnglesDeg(-10, -28, 0),
		Neck = NarutoStyle.AnglesDeg(10, 48, 0),
		RightShoulder = NarutoStyle.AnglesDeg(114, -22, 42),
		RightElbow = NarutoStyle.ElbowBend(22),
		LeftShoulder = NarutoStyle.AnglesDeg(56, 18, -26),
		LeftElbow = NarutoStyle.ElbowBend(68),
		RightHip = NarutoStyle.AnglesDeg(-16, 0, 8),
		RightKnee = NarutoStyle.KneeBend(28),
		LeftHip = NarutoStyle.AnglesDeg(22, 0, -8),
		LeftKnee = NarutoStyle.KneeBend(22),
	}
	local followPose: PoseMap = {
		Root = CFrame.new(0, -0.20, -0.18) * NarutoStyle.AnglesDeg(-14, 34, 0),
		Waist = NarutoStyle.AnglesDeg(-14, 32, 0),
		Neck = NarutoStyle.AnglesDeg(14, -52, 0),
		RightShoulder = NarutoStyle.AnglesDeg(86, 36, -24),
		RightElbow = NarutoStyle.ElbowBend(8),
		LeftShoulder = NarutoStyle.AnglesDeg(-32, 16, -24),
		LeftElbow = NarutoStyle.ElbowBend(34),
		RightHip = NarutoStyle.AnglesDeg(30, 0, 6),
		RightKnee = NarutoStyle.KneeBend(38),
		LeftHip = NarutoStyle.AnglesDeg(-28, 0, -6),
		LeftKnee = NarutoStyle.KneeBend(20),
	}
	if elapsed < w then
		return lerpPose(idle, windPose, NarutoStyle.EaseOutCubic(elapsed / w))
	elseif elapsed < w + 0.13 then
		return lerpPose(windPose, followPose, NarutoStyle.EaseOutQuint((elapsed - w) / 0.13))
	elseif elapsed < d - 0.12 then
		return followPose
	else
		return lerpPose(followPose, idle, NarutoStyle.EaseInOutSine(math.clamp((elapsed - (d - 0.12)) / 0.12, 0, 1)))
	end
end

function NarutoStyle.GetFuumaKickPose(j: any, elapsed: number, windup: number, totalDur: number): PoseMap
	local idle = NarutoStyle.Idle(j, os.clock())
	local w = math.max(0.08, windup)
	local d = math.max(w + 0.14, totalDur)
	local chamber: PoseMap = {
		Root = CFrame.new(0, 0.12, 0.06) * NarutoStyle.AnglesDeg(10, -18, 0),
		Waist = NarutoStyle.AnglesDeg(10, -14, 0),
		Neck = NarutoStyle.AnglesDeg(8, 22, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-22, 0, 28),
		RightElbow = NarutoStyle.ElbowBend(56),
		LeftShoulder = NarutoStyle.AnglesDeg(54, 0, -24),
		LeftElbow = NarutoStyle.ElbowBend(74),
		RightHip = NarutoStyle.AnglesDeg(78, 0, 10),
		RightKnee = NarutoStyle.KneeBend(92),
		LeftHip = NarutoStyle.AnglesDeg(-12, 0, -6),
		LeftKnee = NarutoStyle.KneeBend(28),
	}
	local kickImpact: PoseMap = {
		Root = CFrame.new(0, 0.22, -0.22) * NarutoStyle.AnglesDeg(24, -22, 0),
		Waist = NarutoStyle.AnglesDeg(18, -14, 0),
		Neck = NarutoStyle.AnglesDeg(10, 26, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-34, 0, 36),
		RightElbow = NarutoStyle.ElbowBend(28),
		LeftShoulder = NarutoStyle.AnglesDeg(48, 0, -28),
		LeftElbow = NarutoStyle.ElbowBend(54),
		RightHip = NarutoStyle.AnglesDeg(98, 0, 8),
		RightKnee = NarutoStyle.KneeBend(6),
		LeftHip = NarutoStyle.AnglesDeg(-28, 0, -8),
		LeftKnee = NarutoStyle.KneeBend(34),
	}
	if elapsed < w then
		return lerpPose(idle, chamber, NarutoStyle.EaseOutCubic(elapsed / w))
	elseif elapsed < w + 0.09 then
		return lerpPose(chamber, kickImpact, NarutoStyle.EaseOutQuint((elapsed - w) / 0.09))
	elseif elapsed < d - 0.10 then
		return kickImpact
	else
		return lerpPose(kickImpact, idle, NarutoStyle.EaseInOutSine(math.clamp((elapsed - (d - 0.10)) / 0.10, 0, 1)))
	end
end

function NarutoStyle.GetFuumaKunaiThrowPose(j: any, elapsed: number, windup: number, totalDur: number): PoseMap
	local idle = NarutoStyle.Idle(j, os.clock())
	local w = math.max(0.08, windup)
	local d = math.max(w + 0.12, totalDur)
	local cockPose: PoseMap = {
		Root = CFrame.new(0, -0.06, 0) * NarutoStyle.AnglesDeg(-6, -24, 0),
		Waist = NarutoStyle.AnglesDeg(-6, -20, 0),
		Neck = NarutoStyle.AnglesDeg(8, 34, 0),
		RightShoulder = NarutoStyle.AnglesDeg(132, -16, 26),
		RightElbow = NarutoStyle.ElbowBend(82),
		LeftShoulder = NarutoStyle.AnglesDeg(54, 16, -22),
		LeftElbow = NarutoStyle.ElbowBend(42),
	}
	local snapPose: PoseMap = {
		Root = CFrame.new(0, -0.10, -0.14) * NarutoStyle.AnglesDeg(-12, 22, 0),
		Waist = NarutoStyle.AnglesDeg(-12, 24, 0),
		Neck = NarutoStyle.AnglesDeg(14, -36, 0),
		RightShoulder = NarutoStyle.AnglesDeg(88, 12, -12),
		RightElbow = NarutoStyle.ElbowBend(8),
		LeftShoulder = NarutoStyle.AnglesDeg(-34, 14, -18),
		LeftElbow = NarutoStyle.ElbowBend(24),
	}
	if elapsed < w then
		return lerpPose(idle, cockPose, NarutoStyle.EaseOutCubic(elapsed / w))
	elseif elapsed < w + 0.10 then
		return lerpPose(cockPose, snapPose, NarutoStyle.EaseOutQuint((elapsed - w) / 0.10))
	elseif elapsed < d - 0.10 then
		return snapPose
	else
		return lerpPose(snapPose, idle, NarutoStyle.EaseInOutSine(math.clamp((elapsed - (d - 0.10)) / 0.10, 0, 1)))
	end
end

return NarutoStyle
