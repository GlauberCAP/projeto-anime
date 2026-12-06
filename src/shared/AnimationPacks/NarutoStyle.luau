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

function NarutoStyle.GetM1Keyframes(_j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local guard: PoseMap = NarutoStyle.Idle(_j, 0)

	if step == 1 then
		-- M1-1: Soco direto ágil com a direita
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.06) * NarutoStyle.AnglesDeg(-6, -24, 0),
			Waist = NarutoStyle.AnglesDeg(-6, -20, 0),
			Neck = NarutoStyle.AnglesDeg(10, 34, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-34, -12, 16),
			RightElbow = NarutoStyle.ElbowBend(98),
			LeftShoulder = NarutoStyle.AnglesDeg(56, 12, -16),
			LeftElbow = NarutoStyle.ElbowBend(56),
			RightHip = NarutoStyle.AnglesDeg(-18, 0, 6),
			RightKnee = NarutoStyle.KneeBend(26),
			LeftHip = NarutoStyle.AnglesDeg(22, 0, -6),
			LeftKnee = NarutoStyle.KneeBend(24),
		}
		local pRootRot = NarutoStyle.AnglesDeg(-12, 20, 0)
		local pWaistRot = NarutoStyle.AnglesDeg(-12, 18, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.28) * pRootRot,
			Waist = pWaistRot,
			Neck = NarutoStyle.AnglesDeg(18, -32, 0),
			RightShoulder = (pRootRot * pWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0),
			RightElbow = NarutoStyle.ElbowBend(2),
			RightWrist = CFrame.identity,
			LeftShoulder = NarutoStyle.AnglesDeg(-26, 8, -22),
			LeftElbow = NarutoStyle.ElbowBend(74),
			RightHip = NarutoStyle.AnglesDeg(28, 0, 6),
			RightKnee = NarutoStyle.KneeBend(28),
			LeftHip = NarutoStyle.AnglesDeg(-24, 0, -6),
			LeftKnee = NarutoStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.18) * NarutoStyle.AnglesDeg(-8, 14, 0),
			Waist = NarutoStyle.AnglesDeg(-8, 12, 0),
			Neck = NarutoStyle.AnglesDeg(12, -20, 0),
			RightShoulder = NarutoStyle.AnglesDeg(82, 8, 6),
			RightElbow = NarutoStyle.ElbowBend(18),
			LeftShoulder = NarutoStyle.AnglesDeg(-16, 10, -18),
			LeftElbow = NarutoStyle.ElbowBend(70),
			RightHip = NarutoStyle.AnglesDeg(20, 0, 6),
			RightKnee = NarutoStyle.KneeBend(22),
			LeftHip = NarutoStyle.AnglesDeg(-18, 0, -6),
			LeftKnee = NarutoStyle.KneeBend(18),
		}
		return guard, windup, peak, follow
	elseif step == 2 then
		-- M1-2: Gancho rápido com a esquerda
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.06) * NarutoStyle.AnglesDeg(-6, 30, 0),
			Waist = NarutoStyle.AnglesDeg(-8, 24, 0),
			Neck = NarutoStyle.AnglesDeg(12, -40, 0),
			RightShoulder = NarutoStyle.AnglesDeg(44, -14, 16),
			RightElbow = NarutoStyle.ElbowBend(74),
			LeftShoulder = NarutoStyle.AnglesDeg(22, 54, -46),
			LeftElbow = NarutoStyle.ElbowBend(82),
			RightHip = NarutoStyle.AnglesDeg(22, 0, 6),
			RightKnee = NarutoStyle.KneeBend(26),
			LeftHip = NarutoStyle.AnglesDeg(-18, 0, -6),
			LeftKnee = NarutoStyle.KneeBend(26),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.30) * NarutoStyle.AnglesDeg(-14, -30, -6),
			Waist = NarutoStyle.AnglesDeg(-12, -28, 0),
			Neck = NarutoStyle.AnglesDeg(18, 42, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-22, -8, 20),
			RightElbow = NarutoStyle.ElbowBend(78),
			LeftShoulder = NarutoStyle.AnglesDeg(92, -32, -8),
			LeftElbow = NarutoStyle.ElbowBend(68),
			RightHip = NarutoStyle.AnglesDeg(-22, 0, 6),
			RightKnee = NarutoStyle.KneeBend(18),
			LeftHip = NarutoStyle.AnglesDeg(30, 0, -6),
			LeftKnee = NarutoStyle.KneeBend(28),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.20) * NarutoStyle.AnglesDeg(-8, -36, -4),
			Waist = NarutoStyle.AnglesDeg(-8, -32, 0),
			Neck = NarutoStyle.AnglesDeg(12, 46, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-14, -8, 16),
			RightElbow = NarutoStyle.ElbowBend(76),
			LeftShoulder = NarutoStyle.AnglesDeg(98, -42, 4),
			LeftElbow = NarutoStyle.ElbowBend(56),
			RightHip = NarutoStyle.AnglesDeg(-16, 0, 6),
			RightKnee = NarutoStyle.KneeBend(20),
			LeftHip = NarutoStyle.AnglesDeg(22, 0, -6),
			LeftKnee = NarutoStyle.KneeBend(22),
		}
		return guard, windup, peak, follow
	elseif step == 3 then
		-- M1-3: Chute ascendente rápido com a perna direita
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.22, 0.04) * NarutoStyle.AnglesDeg(2, 18, 6),
			Waist = NarutoStyle.AnglesDeg(4, 12, 4),
			Neck = NarutoStyle.AnglesDeg(6, -24, 0),
			RightShoulder = NarutoStyle.AnglesDeg(38, -14, 18),
			RightElbow = NarutoStyle.ElbowBend(78),
			LeftShoulder = NarutoStyle.AnglesDeg(44, 14, -18),
			LeftElbow = NarutoStyle.ElbowBend(76),
			RightHip = NarutoStyle.AnglesDeg(48, 0, 10),
			RightKnee = NarutoStyle.KneeBend(92),
			LeftHip = NarutoStyle.AnglesDeg(-10, 0, -6),
			LeftKnee = NarutoStyle.KneeBend(22),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.04, -0.14) * NarutoStyle.AnglesDeg(12, 26, 12),
			Waist = NarutoStyle.AnglesDeg(10, 14, 6),
			Neck = NarutoStyle.AnglesDeg(-6, -32, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-22, 10, 24),
			RightElbow = NarutoStyle.ElbowBend(64),
			LeftShoulder = NarutoStyle.AnglesDeg(36, 16, -22),
			LeftElbow = NarutoStyle.ElbowBend(72),
			RightHip = NarutoStyle.AnglesDeg(98, 4, 10),
			RightKnee = NarutoStyle.KneeBend(10),
			LeftHip = NarutoStyle.AnglesDeg(-16, 0, -6),
			LeftKnee = NarutoStyle.KneeBend(16),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.04, -0.08) * NarutoStyle.AnglesDeg(6, 18, 6),
			Waist = NarutoStyle.AnglesDeg(4, 10, 4),
			Neck = NarutoStyle.AnglesDeg(0, -22, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-10, 10, 18),
			RightElbow = NarutoStyle.ElbowBend(72),
			LeftShoulder = NarutoStyle.AnglesDeg(36, 12, -18),
			LeftElbow = NarutoStyle.ElbowBend(72),
			RightHip = NarutoStyle.AnglesDeg(62, 0, 8),
			RightKnee = NarutoStyle.KneeBend(60),
			LeftHip = NarutoStyle.AnglesDeg(-12, 0, -6),
			LeftKnee = NarutoStyle.KneeBend(20),
		}
		return guard, windup, peak, follow
	elseif step == 4 then
		-- M1-4: Palma com giro / chute giratório ágil pela esquerda
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.06) * NarutoStyle.AnglesDeg(4, -34, -8),
			Waist = NarutoStyle.AnglesDeg(2, -20, -4),
			Neck = NarutoStyle.AnglesDeg(6, 42, 0),
			RightShoulder = NarutoStyle.AnglesDeg(48, -16, 18),
			RightElbow = NarutoStyle.ElbowBend(78),
			LeftShoulder = NarutoStyle.AnglesDeg(34, 18, -22),
			LeftElbow = NarutoStyle.ElbowBend(74),
			RightHip = NarutoStyle.AnglesDeg(-10, 0, 6),
			RightKnee = NarutoStyle.KneeBend(22),
			LeftHip = NarutoStyle.AnglesDeg(54, -12, -18),
			LeftKnee = NarutoStyle.KneeBend(86),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.08, -0.16) * NarutoStyle.AnglesDeg(10, -56, -22),
			Waist = NarutoStyle.AnglesDeg(10, -22, -10),
			Neck = NarutoStyle.AnglesDeg(-6, 56, 0),
			RightShoulder = NarutoStyle.AnglesDeg(82, -12, 8),
			RightElbow = NarutoStyle.ElbowBend(8),
			RightWrist = NarutoStyle.AnglesDeg(-58, 0, 0),
			LeftShoulder = NarutoStyle.AnglesDeg(-26, 14, -28),
			LeftElbow = NarutoStyle.ElbowBend(58),
			RightHip = NarutoStyle.AnglesDeg(-16, 0, 6),
			RightKnee = NarutoStyle.KneeBend(16),
			LeftHip = NarutoStyle.AnglesDeg(92, 16, -28),
			LeftKnee = NarutoStyle.KneeBend(12),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.02, -0.10) * NarutoStyle.AnglesDeg(4, -40, -12),
			Waist = NarutoStyle.AnglesDeg(4, -14, -6),
			Neck = NarutoStyle.AnglesDeg(0, 40, 0),
			RightShoulder = NarutoStyle.AnglesDeg(68, -10, 12),
			RightElbow = NarutoStyle.ElbowBend(32),
			LeftShoulder = NarutoStyle.AnglesDeg(-14, 12, -20),
			LeftElbow = NarutoStyle.ElbowBend(68),
			RightHip = NarutoStyle.AnglesDeg(-12, 0, 6),
			RightKnee = NarutoStyle.KneeBend(18),
			LeftHip = NarutoStyle.AnglesDeg(56, 6, -16),
			LeftKnee = NarutoStyle.KneeBend(60),
		}
		return guard, windup, peak, follow
	else
		-- M1-5 (Finalizador): Chute giratório pesado (Uzumaki) lançando o inimigo para longe
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.24, 0.12) * NarutoStyle.AnglesDeg(2, -46, -12),
			Waist = NarutoStyle.AnglesDeg(-4, -28, -8),
			Neck = NarutoStyle.AnglesDeg(8, 60, 0),
			RightShoulder = NarutoStyle.AnglesDeg(44, -24, 26),
			RightElbow = NarutoStyle.ElbowBend(74),
			LeftShoulder = NarutoStyle.AnglesDeg(52, 20, -24),
			LeftElbow = NarutoStyle.ElbowBend(72),
			RightHip = NarutoStyle.AnglesDeg(52, -16, 20),
			RightKnee = NarutoStyle.KneeBend(86),
			LeftHip = NarutoStyle.AnglesDeg(-14, 0, -8),
			LeftKnee = NarutoStyle.KneeBend(28),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, 0.12, -0.28) * NarutoStyle.AnglesDeg(14, 62, 26),
			Waist = NarutoStyle.AnglesDeg(12, 26, 12),
			Neck = NarutoStyle.AnglesDeg(-8, -66, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-30, 18, 34),
			RightElbow = NarutoStyle.ElbowBend(56),
			LeftShoulder = NarutoStyle.AnglesDeg(34, -26, -34),
			LeftElbow = NarutoStyle.ElbowBend(56),
			RightHip = NarutoStyle.AnglesDeg(98, 22, -38),
			RightKnee = NarutoStyle.KneeBend(6),
			LeftHip = NarutoStyle.AnglesDeg(-18, 0, -8),
			LeftKnee = NarutoStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.02, -0.18) * NarutoStyle.AnglesDeg(6, 74, 14),
			Waist = NarutoStyle.AnglesDeg(4, 24, 6),
			Neck = NarutoStyle.AnglesDeg(0, -70, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-16, 14, 24),
			RightElbow = NarutoStyle.ElbowBend(64),
			LeftShoulder = NarutoStyle.AnglesDeg(36, 14, -24),
			LeftElbow = NarutoStyle.ElbowBend(66),
			RightHip = NarutoStyle.AnglesDeg(58, 12, -22),
			RightKnee = NarutoStyle.KneeBend(56),
			LeftHip = NarutoStyle.AnglesDeg(-14, 0, -8),
			LeftKnee = NarutoStyle.KneeBend(22),
		}
		return guard, windup, peak, follow
	end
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

function NarutoStyle.GetRasenganFormPose(_j: any, elapsed: number, windup: number, isKurama: boolean?): PoseMap
	local dur = math.max(windup, 0.05)
	local alpha = math.clamp(elapsed / dur, 0, 1)
	local enter = NarutoStyle.EaseOutCubic(math.clamp(elapsed / 0.24, 0, 1))
	local jitter = math.sin(elapsed * 26) * 1.4 * alpha
	if isKurama then
		-- Kurama: molda direto sem clone, agachado e estendendo o braço direito à frente
		local rootRot = NarutoStyle.AnglesDeg(-48 * enter, -6 * enter, 0)
		local waistRot = NarutoStyle.AnglesDeg(-14 * enter, -8 * enter, 0)
		local armAim = CFrame.Angles(math.rad(78 * enter + jitter), math.rad(-8 * enter), math.rad(10 * enter))
		return {
			Root = CFrame.new(0, -1.16 * enter, -0.06 * enter) * rootRot,
			Waist = waistRot,
			Neck = NarutoStyle.AnglesDeg(56 * enter, 10 * enter, 0),
			RightShoulder = (rootRot * waistRot):Inverse() * armAim,
			RightElbow = NarutoStyle.ElbowBend(28 - 22 * enter),
			RightWrist = NarutoStyle.AnglesDeg(0, 0, -10 * enter),
			LeftShoulder = NarutoStyle.AnglesDeg(82 * enter, 8 * enter, -14 * enter),
			LeftElbow = NarutoStyle.ElbowBend(14),
			LeftWrist = NarutoStyle.AnglesDeg(-58 * enter, 0, 0),
			RightHip = NarutoStyle.AnglesDeg(78 * enter, 0, 14 * enter),
			RightKnee = NarutoStyle.KneeBend(98 * enter),
			LeftHip = NarutoStyle.AnglesDeg(78 * enter, 0, -14 * enter),
			LeftKnee = NarutoStyle.KneeBend(98 * enter),
		}
	end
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

function NarutoStyle.GetRasenganIdlePose(j: any, now: number, isKurama: boolean?): PoseMap
	if isKurama then
		local pose = NarutoStyle.GetKuramaIdlePose(j, now)
		local rootRot = (pose.Root or CFrame.identity).Rotation
		local waistRot = (pose.Waist or CFrame.identity).Rotation
		pose.RightShoulder = (rootRot * waistRot):Inverse() * CFrame.Angles(math.rad(72), math.rad(-10), math.rad(8))
		pose.RightElbow = NarutoStyle.ElbowBend(18)
		pose.RightWrist = NarutoStyle.AnglesDeg(-6, 0, -10)
		return pose
	end
	local pose = NarutoStyle.Idle(j, now)
	local breath = math.sin(now * 2.4)
	pose.RightShoulder = NarutoStyle.AnglesDeg(18 + breath * 1.2, -10, 16)
	pose.RightElbow = NarutoStyle.ElbowBend(46)
	pose.RightWrist = NarutoStyle.AnglesDeg(-10, 6, -8)
	return pose
end

function NarutoStyle.GetRasenganRunPose(j: any, now: number, speed: number, isKurama: boolean?): PoseMap
	if isKurama then
		local pose = NarutoStyle.GetKuramaRunPose(j, now, speed)
		local rootRot = (pose.Root or CFrame.identity).Rotation
		local waistRot = (pose.Waist or CFrame.identity).Rotation
		pose.RightShoulder = (rootRot * waistRot):Inverse() * CFrame.Angles(math.rad(84), math.rad(-6), 0)
		pose.RightElbow = NarutoStyle.ElbowBend(8)
		pose.RightWrist = CFrame.identity
		return pose
	end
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

-- ============================================================================
-- MANTO DA KURAMA (1 CAUDA): ATIVAÇÃO, POSTURA QUADRÚPEDE, CORRIDA, PULO E GARRAS
-- ============================================================================

function NarutoStyle.GetKuramaIdlePose(_j: any, now: number): PoseMap
	-- Postura bestial quadrúpede: agachado com ambas as mãos apoiadas no chão, tronco baixo e cabeça projetada à frente
	local breath = math.sin(now * 3.8)
	return {
		Root = CFrame.new(0, -1.32 + breath * 0.035, -0.06) * NarutoStyle.AnglesDeg(-58, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-18 + breath * 2.2, 0, 0),
		Neck = NarutoStyle.AnglesDeg(68 - breath * 1.5, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(82, -10, 14),
		RightElbow = NarutoStyle.ElbowBend(10),
		RightWrist = NarutoStyle.AnglesDeg(-72, 0, 0),
		LeftShoulder = NarutoStyle.AnglesDeg(82, 10, -14),
		LeftElbow = NarutoStyle.ElbowBend(10),
		LeftWrist = NarutoStyle.AnglesDeg(-72, 0, 0),
		RightHip = NarutoStyle.AnglesDeg(84, 0, 16),
		RightKnee = NarutoStyle.KneeBend(106),
		RightAnkle = NarutoStyle.AnglesDeg(18, 0, 0),
		LeftHip = NarutoStyle.AnglesDeg(84, 0, -16),
		LeftKnee = NarutoStyle.KneeBend(106),
		LeftAnkle = NarutoStyle.AnglesDeg(18, 0, 0),
	}
end

function NarutoStyle.GetKuramaRunPose(_j: any, now: number, speed: number, overridePhase: number?): PoseMap
	-- Galope quadrúpede animalesco em altíssima velocidade rente ao solo
	local cadence = 17.5 * math.clamp(speed / 28, 0.85, 1.5)
	local phase = if overridePhase ~= nil then overridePhase else (now * cadence)
	local foreR = math.sin(phase)
	local foreL = math.sin(phase + 0.55)
	local hindR = math.sin(phase + 2.35)
	local hindL = math.sin(phase + 2.85)
	local surge = math.cos(phase * 2) * 0.14

	return {
		Root = CFrame.new(0, -1.24 - math.max(0, -surge) * 0.14, 0) * NarutoStyle.AnglesDeg(-62 + foreR * 8, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-18 - foreR * 10, 0, 0),
		Neck = NarutoStyle.AnglesDeg(74 + foreR * 4, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(92 + foreR * 42, -8, 12),
		RightElbow = NarutoStyle.ElbowBend(14 + math.max(0, -foreR) * 28),
		RightWrist = NarutoStyle.AnglesDeg(-54, 0, 0),
		LeftShoulder = NarutoStyle.AnglesDeg(92 + foreL * 42, 8, -12),
		LeftElbow = NarutoStyle.ElbowBend(14 + math.max(0, -foreL) * 28),
		LeftWrist = NarutoStyle.AnglesDeg(-54, 0, 0),
		RightHip = NarutoStyle.AnglesDeg(74 + hindR * 48, 0, 14),
		RightKnee = NarutoStyle.KneeBend(92 - hindR * 28),
		RightAnkle = NarutoStyle.AnglesDeg(14, 0, 0),
		LeftHip = NarutoStyle.AnglesDeg(74 + hindL * 48, 0, -14),
		LeftKnee = NarutoStyle.KneeBend(92 - hindL * 28),
		LeftAnkle = NarutoStyle.AnglesDeg(14, 0, 0),
	}
end

function NarutoStyle.GetKuramaAirPose(_j: any, vertVel: number, localFlatVel: Vector3, _now: number): PoseMap
	-- Salto animalesco rasante rente ao chão com garras estendidas à frente
	local riseT = BrawlerBase.SmoothStep((vertVel + 6) / 34)
	local fallT = BrawlerBase.SmoothStep((-vertVel - 8) / 38)
	local airPitch = math.clamp(localFlatVel.Z * 0.25, -10, 10)
	local airRoll = math.clamp(-localFlatVel.X * 0.30, -12, 12)

	return {
		Root = CFrame.new(0, -0.58, 0) * NarutoStyle.AnglesDeg(-48 + riseT * 10 - fallT * 14 + airPitch, 0, airRoll),
		Waist = NarutoStyle.AnglesDeg(-16 + riseT * 6 - fallT * 8, 0, airRoll * 0.5),
		Neck = NarutoStyle.AnglesDeg(58 - riseT * 6 + fallT * 10, 0, -airRoll * 0.5),
		RightShoulder = NarutoStyle.AnglesDeg(122 - fallT * 18, -12, 16),
		RightElbow = NarutoStyle.ElbowBend(22),
		RightWrist = NarutoStyle.AnglesDeg(-20, 0, 0),
		LeftShoulder = NarutoStyle.AnglesDeg(122 - fallT * 18, 12, -16),
		LeftElbow = NarutoStyle.ElbowBend(22),
		LeftWrist = NarutoStyle.AnglesDeg(-20, 0, 0),
		RightHip = NarutoStyle.AnglesDeg(32 + riseT * 24 - fallT * 14, 0, 14),
		RightKnee = NarutoStyle.KneeBend(66 + riseT * 18),
		RightAnkle = NarutoStyle.AnglesDeg(-18, 0, 0),
		LeftHip = NarutoStyle.AnglesDeg(28 + riseT * 24 - fallT * 14, 0, -14),
		LeftKnee = NarutoStyle.KneeBend(66 + riseT * 18),
		LeftAnkle = NarutoStyle.AnglesDeg(-18, 0, 0),
	}
end

function NarutoStyle.GetKuramaBlockPose(_j: any, _now: number): PoseMap
	return {
		Root = CFrame.new(0, -1.04, 0) * NarutoStyle.AnglesDeg(-34, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-12, 0, 0),
		Neck = NarutoStyle.AnglesDeg(38, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(96, 28, -22),
		RightElbow = NarutoStyle.ElbowBend(82),
		RightWrist = NarutoStyle.AnglesDeg(-18, 0, 0),
		LeftShoulder = NarutoStyle.AnglesDeg(96, -28, 22),
		LeftElbow = NarutoStyle.ElbowBend(82),
		LeftWrist = NarutoStyle.AnglesDeg(-18, 0, 0),
		RightHip = NarutoStyle.AnglesDeg(68, 0, 14),
		RightKnee = NarutoStyle.KneeBend(92),
		LeftHip = NarutoStyle.AnglesDeg(68, 0, -14),
		LeftKnee = NarutoStyle.KneeBend(92),
	}
end

function NarutoStyle.GetKuramaAwakenPose(j: any, elapsed: number, totalDur: number?): PoseMap
	local dur = math.max(0.65, totalDur or 1.05)
	local tLeak = dur * 0.30
	local tRise = dur * 0.52
	local tRoar = dur * 0.78

	local shiver = math.sin(elapsed * 42) * 2.2
	local leakCrouch: PoseMap = {
		Root = CFrame.new(0, -0.44, 0) * NarutoStyle.AnglesDeg(-28 + shiver * 0.3, 0, 0),
		Waist = NarutoStyle.AnglesDeg(-32 + shiver * 0.5, 0, 0),
		Neck = NarutoStyle.AnglesDeg(24, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(54, 24, -18),
		RightElbow = NarutoStyle.ElbowBend(88),
		LeftShoulder = NarutoStyle.AnglesDeg(54, -24, 18),
		LeftElbow = NarutoStyle.ElbowBend(88),
		RightHip = NarutoStyle.AnglesDeg(46, 0, 12),
		RightKnee = NarutoStyle.KneeBend(68),
		LeftHip = NarutoStyle.AnglesDeg(46, 0, -12),
		LeftKnee = NarutoStyle.KneeBend(68),
	}

	local feralRoar: PoseMap = {
		Root = CFrame.new(0, 0.08, 0) * NarutoStyle.AnglesDeg(14, 0, 0),
		Waist = NarutoStyle.AnglesDeg(22 + shiver * 0.6, 0, 0),
		Neck = NarutoStyle.AnglesDeg(34 - shiver * 0.5, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-32, -18, 44),
		RightElbow = NarutoStyle.ElbowBend(42),
		RightWrist = NarutoStyle.AnglesDeg(-24, 0, 0),
		LeftShoulder = NarutoStyle.AnglesDeg(-32, 18, -44),
		LeftElbow = NarutoStyle.ElbowBend(42),
		LeftWrist = NarutoStyle.AnglesDeg(-24, 0, 0),
		RightHip = NarutoStyle.AnglesDeg(-12, 0, 14),
		RightKnee = NarutoStyle.KneeBend(28),
		LeftHip = NarutoStyle.AnglesDeg(-12, 0, -14),
		LeftKnee = NarutoStyle.KneeBend(28),
	}

	local beastIdle = NarutoStyle.GetKuramaIdlePose(j, elapsed)
	if elapsed < tLeak then
		return lerpPose(NarutoStyle.Idle(j, elapsed), leakCrouch, NarutoStyle.EaseOutCubic(math.clamp(elapsed / math.max(0.04, tLeak), 0, 1)))
	elseif elapsed < tRise then
		return lerpPose(leakCrouch, feralRoar, NarutoStyle.EaseOutQuint(math.clamp((elapsed - tLeak) / math.max(0.04, tRise - tLeak), 0, 1)))
	elseif elapsed < tRoar then
		return feralRoar
	else
		return lerpPose(feralRoar, beastIdle, NarutoStyle.EaseOutQuint(math.clamp((elapsed - tRoar) / math.max(0.04, dur - tRoar), 0, 1)))
	end
end

function NarutoStyle.GetKuramaM1Keyframes(_j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local guard = NarutoStyle.GetKuramaIdlePose(_j, os.clock())
	local isLeft = (step == 2 or step == 4)
	if step >= 5 then
		-- 5º M1: Golpe bestial duplo projetando ambos os braços gigantes de chakra
		local windup: PoseMap = {
			Root = CFrame.new(0, -1.10, 0.14) * NarutoStyle.AnglesDeg(-34, 0, 0),
			Waist = NarutoStyle.AnglesDeg(16, 0, 0),
			Neck = NarutoStyle.AnglesDeg(18, 0, 0),
			RightShoulder = NarutoStyle.AnglesDeg(132, -18, 36),
			RightElbow = NarutoStyle.ElbowBend(56),
			LeftShoulder = NarutoStyle.AnglesDeg(132, 18, -36),
			LeftElbow = NarutoStyle.ElbowBend(56),
			RightHip = NarutoStyle.AnglesDeg(78, 0, 16),
			RightKnee = NarutoStyle.KneeBend(98),
			LeftHip = NarutoStyle.AnglesDeg(78, 0, -16),
			LeftKnee = NarutoStyle.KneeBend(98),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -1.22, -0.34) * NarutoStyle.AnglesDeg(-64, 0, 0),
			Waist = NarutoStyle.AnglesDeg(-24, 0, 0),
			Neck = NarutoStyle.AnglesDeg(78, 0, 0),
			RightShoulder = NarutoStyle.AnglesDeg(158, 12, 6),
			RightElbow = NarutoStyle.ElbowBend(4),
			RightWrist = NarutoStyle.AnglesDeg(-24, 0, 0),
			LeftShoulder = NarutoStyle.AnglesDeg(158, -12, -6),
			LeftElbow = NarutoStyle.ElbowBend(4),
			LeftWrist = NarutoStyle.AnglesDeg(-24, 0, 0),
			RightHip = NarutoStyle.AnglesDeg(56, 0, 14),
			RightKnee = NarutoStyle.KneeBend(78),
			LeftHip = NarutoStyle.AnglesDeg(56, 0, -14),
			LeftKnee = NarutoStyle.KneeBend(78),
		}
		return guard, windup, peak, peak
	end

	local dir = if isLeft then -1 else 1
	local windup: PoseMap = {
		Root = CFrame.new(0, -1.24, 0.06) * NarutoStyle.AnglesDeg(-54, -dir * 26, 0),
		Waist = NarutoStyle.AnglesDeg(-12, -dir * 24, 0),
		Neck = NarutoStyle.AnglesDeg(62, dir * 42, 0),
		RightShoulder = if isLeft then NarutoStyle.AnglesDeg(82, -8, 14) else NarutoStyle.AnglesDeg(138, 18, 38),
		RightElbow = NarutoStyle.ElbowBend(if isLeft then 12 else 68),
		LeftShoulder = if isLeft then NarutoStyle.AnglesDeg(138, -18, -38) else NarutoStyle.AnglesDeg(82, 8, -14),
		LeftElbow = NarutoStyle.ElbowBend(if isLeft then 68 else 12),
		RightHip = NarutoStyle.AnglesDeg(82, 0, 16),
		RightKnee = NarutoStyle.KneeBend(102),
		LeftHip = NarutoStyle.AnglesDeg(82, 0, -16),
		LeftKnee = NarutoStyle.KneeBend(102),
	}
	local peak: PoseMap = {
		Root = CFrame.new(0, -1.28, -0.24) * NarutoStyle.AnglesDeg(-62, dir * 32, 0),
		Waist = NarutoStyle.AnglesDeg(-20, dir * 34, 0),
		Neck = NarutoStyle.AnglesDeg(76, -dir * 52, 0),
		RightShoulder = if isLeft then NarutoStyle.AnglesDeg(74, -12, 16) else NarutoStyle.AnglesDeg(154, -16, 10),
		RightElbow = NarutoStyle.ElbowBend(if isLeft then 16 else 4),
		RightWrist = NarutoStyle.AnglesDeg(if isLeft then -68 else -22, 0, 0),
		LeftShoulder = if isLeft then NarutoStyle.AnglesDeg(154, 16, -10) else NarutoStyle.AnglesDeg(74, 12, -16),
		LeftElbow = NarutoStyle.ElbowBend(if isLeft then 4 else 16),
		LeftWrist = NarutoStyle.AnglesDeg(if isLeft then -22 else -68, 0, 0),
		RightHip = NarutoStyle.AnglesDeg(74, 0, 14),
		RightKnee = NarutoStyle.KneeBend(92),
		LeftHip = NarutoStyle.AnglesDeg(74, 0, -14),
		LeftKnee = NarutoStyle.KneeBend(92),
	}
	return guard, windup, peak, peak
end

-- Skill [1] Kurama: Braço de Chakra Extensível (agachado projetando o braço à frente)
function NarutoStyle.GetKuramaStretchGrabPose(_j: any, elapsed: number, windup: number, _duration: number, hasRasengan: boolean?): PoseMap
	local enter = NarutoStyle.EaseOutCubic(math.clamp(elapsed / math.max(0.05, windup), 0, 1))
	local thrust = if elapsed >= windup then NarutoStyle.EaseOutCubic(math.clamp((elapsed - windup) / 0.14, 0, 1)) else 0
	local rootRot = NarutoStyle.AnglesDeg(-50 + 6 * thrust, -14 + 26 * thrust, 0)
	local waistRot = NarutoStyle.AnglesDeg(-14, -12 + 24 * thrust, 0)
	local armFwd = CFrame.Angles(math.rad(88), math.rad(if hasRasengan then -4 else -6), math.rad(4))
	local armCock = CFrame.Angles(math.rad(28), math.rad(22), math.rad(16))
	return {
		Root = CFrame.new(0, -1.24 + 0.08 * thrust, -0.18 * thrust) * rootRot,
		Waist = waistRot,
		Neck = NarutoStyle.AnglesDeg(54, -12 * thrust, 0),
		RightShoulder = (rootRot * waistRot):Inverse() * armCock:Lerp(armFwd, if elapsed >= windup then thrust else enter * 0.35),
		RightElbow = NarutoStyle.ElbowBend(if elapsed >= windup then 4 else 58),
		RightWrist = NarutoStyle.AnglesDeg(0, 0, -12),
		LeftShoulder = NarutoStyle.AnglesDeg(84, 12, -16),
		LeftElbow = NarutoStyle.ElbowBend(16),
		LeftWrist = NarutoStyle.AnglesDeg(-58, 0, 0),
		RightHip = NarutoStyle.AnglesDeg(82, 0, 14),
		RightKnee = NarutoStyle.KneeBend(102),
		LeftHip = NarutoStyle.AnglesDeg(82, 0, -14),
		LeftKnee = NarutoStyle.KneeBend(102),
	}
end

-- Skill [2] Kurama: Agarrão Subterrâneo (enfia braço no solo -> puxa inimigo -> golpe brutal)
function NarutoStyle.GetKuramaUndergroundPose(_j: any, elapsed: number, windup: number, travelDur: number): PoseMap
	local plungeEnd = windup + travelDur
	local pullEnd = plungeEnd + 0.24
	if elapsed < plungeEnd then
		local t = NarutoStyle.EaseOutCubic(math.clamp(elapsed / math.max(0.05, windup), 0, 1))
		local rootRot = NarutoStyle.AnglesDeg(-58 * t, 14 * t, 0)
		local waistRot = NarutoStyle.AnglesDeg(-18 * t, 16 * t, 0)
		local downArm = CFrame.Angles(math.rad(-14), 0, math.rad(6))
		return {
			Root = CFrame.new(0, -1.36 * t, -0.12 * t) * rootRot,
			Waist = waistRot,
			Neck = NarutoStyle.AnglesDeg(56 * t, -14 * t, 0),
			RightShoulder = (rootRot * waistRot):Inverse() * downArm,
			RightElbow = NarutoStyle.ElbowBend(6),
			RightWrist = NarutoStyle.AnglesDeg(0, 0, 0),
			LeftShoulder = NarutoStyle.AnglesDeg(86 * t, 10 * t, -16 * t),
			LeftElbow = NarutoStyle.ElbowBend(18),
			LeftWrist = NarutoStyle.AnglesDeg(-58 * t, 0, 0),
			RightHip = NarutoStyle.AnglesDeg(84 * t, 0, 16 * t),
			RightKnee = NarutoStyle.KneeBend(106 * t),
			LeftHip = NarutoStyle.AnglesDeg(84 * t, 0, -16 * t),
			LeftKnee = NarutoStyle.KneeBend(106 * t),
		}
	elseif elapsed < pullEnd then
		local t = NarutoStyle.EaseOutCubic(math.clamp((elapsed - plungeEnd) / 0.24, 0, 1))
		local rootRot = NarutoStyle.AnglesDeg(-48 + 20 * t, 10 - 28 * t, 0)
		local waistRot = NarutoStyle.AnglesDeg(-12 + 8 * t, 12 - 34 * t, 0)
		return {
			Root = CFrame.new(0, -1.12 + 0.26 * t, 0.14 * t) * rootRot,
			Waist = waistRot,
			Neck = NarutoStyle.AnglesDeg(38 - 18 * t, 16 * t, 0),
			RightShoulder = NarutoStyle.AnglesDeg(122 - 58 * t, 16 * t, 24 * t),
			RightElbow = NarutoStyle.ElbowBend(18 + 48 * t),
			LeftShoulder = NarutoStyle.AnglesDeg(64, 14, -18),
			LeftElbow = NarutoStyle.ElbowBend(28),
			RightHip = NarutoStyle.AnglesDeg(64 - 22 * t, 0, 14),
			RightKnee = NarutoStyle.KneeBend(82 - 26 * t),
			LeftHip = NarutoStyle.AnglesDeg(64 - 22 * t, 0, -14),
			LeftKnee = NarutoStyle.KneeBend(82 - 26 * t),
		}
	else
		local t = NarutoStyle.EaseOutCubic(math.clamp((elapsed - pullEnd) / 0.16, 0, 1))
		local rootRot = NarutoStyle.AnglesDeg(-30, -14 + 42 * t, 0)
		local waistRot = NarutoStyle.AnglesDeg(-12, -20 + 48 * t, 0)
		local fwdPunch = CFrame.Angles(math.rad(92), 0, 0)
		return {
			Root = CFrame.new(0, -0.78, -0.34 * t) * rootRot,
			Waist = waistRot,
			Neck = NarutoStyle.AnglesDeg(28, -26 * t, 0),
			RightShoulder = (rootRot * waistRot):Inverse() * fwdPunch,
			RightElbow = NarutoStyle.ElbowBend(6),
			RightWrist = NarutoStyle.AnglesDeg(0, 0, -12),
			LeftShoulder = NarutoStyle.AnglesDeg(24, 18, -24),
			LeftElbow = NarutoStyle.ElbowBend(74),
			RightHip = NarutoStyle.AnglesDeg(38, 0, 12),
			RightKnee = NarutoStyle.KneeBend(56),
			LeftHip = NarutoStyle.AnglesDeg(18, 0, -12),
			LeftKnee = NarutoStyle.KneeBend(42),
		}
	end
end

-- Skill [4] Kurama: Dash veloz com tronco bem inclinado para frente e AMBOS braços estendidos para trás
function NarutoStyle.GetKuramaRushApproachPose(_j: any, now: number, _elapsed: number): PoseMap
	local s = now * 18.0
	local stride = math.sin(s)
	local opp = math.sin(s + math.pi)
	local bob = math.abs(math.cos(s)) * 0.14
	return {
		Root = CFrame.new(0, -0.52 + bob, -0.18) * NarutoStyle.AnglesDeg(-48, stride * 4, opp * 4),
		Waist = NarutoStyle.AnglesDeg(-24, 0, 0),
		Neck = NarutoStyle.AnglesDeg(56, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-64, -8, 14),
		RightElbow = NarutoStyle.ElbowBend(8),
		RightWrist = NarutoStyle.AnglesDeg(-16, 0, 0),
		LeftShoulder = NarutoStyle.AnglesDeg(-64, 8, -14),
		LeftElbow = NarutoStyle.ElbowBend(8),
		LeftWrist = NarutoStyle.AnglesDeg(-16, 0, 0),
		RightHip = NarutoStyle.AnglesDeg(46 + stride * 44, 0, 10),
		RightKnee = NarutoStyle.KneeBend(math.max(12, 46 - stride * 34)),
		LeftHip = NarutoStyle.AnglesDeg(46 + opp * 44, 0, -10),
		LeftKnee = NarutoStyle.KneeBend(math.max(12, 46 - opp * 34)),
	}
end

-- Skill [4] Kurama Atacante: Soco Esquerdo Abdômen -> Soco Direito Peito -> Joelhada Esquerda Ascendente (braços para trás)
function NarutoStyle.GetKuramaRushAttackerPose(_j: any, elapsed: number, totalDuration: number?): PoseMap
	local total = totalDuration or 1.24
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local p1 = 0.16
	local p2 = 0.42
	local kf = 0.72

	if u < p1 then
		local t = NarutoStyle.EaseOutCubic(math.clamp(u / p1, 0, 1))
		local rootRot = NarutoStyle.AnglesDeg(-18, -28 * t, 0)
		local waistRot = NarutoStyle.AnglesDeg(-14, -22 * t, 0)
		local leftPunch = CFrame.Angles(math.rad(88), 0, math.rad(-4))
		return {
			Root = CFrame.new(0, -0.22, -0.14 * t) * rootRot,
			Waist = waistRot,
			Neck = NarutoStyle.AnglesDeg(20, 42 * t, 0),
			LeftShoulder = (rootRot * waistRot):Inverse() * leftPunch,
			LeftElbow = NarutoStyle.ElbowBend(6 + 68 * (1 - t)),
			RightShoulder = NarutoStyle.AnglesDeg(-28, 16, 22),
			RightElbow = NarutoStyle.ElbowBend(82),
			RightHip = NarutoStyle.AnglesDeg(18, 0, 10),
			RightKnee = NarutoStyle.KneeBend(34),
			LeftHip = NarutoStyle.AnglesDeg(-14, 0, -10),
			LeftKnee = NarutoStyle.KneeBend(28),
		}
	elseif u < p2 then
		local t = NarutoStyle.EaseOutCubic(math.clamp((u - p1) / (p2 - p1), 0, 1))
		local rootRot = NarutoStyle.AnglesDeg(-14, -22 + 54 * t, 0)
		local waistRot = NarutoStyle.AnglesDeg(-12, -18 + 46 * t, 0)
		local rightPunch = CFrame.Angles(math.rad(94), 0, math.rad(4))
		return {
			Root = CFrame.new(0, -0.18, -0.20) * rootRot,
			Waist = waistRot,
			Neck = NarutoStyle.AnglesDeg(16, 36 - 78 * t, 0),
			RightShoulder = (rootRot * waistRot):Inverse() * rightPunch,
			RightElbow = NarutoStyle.ElbowBend(4 + 72 * (1 - t)),
			LeftShoulder = NarutoStyle.AnglesDeg(-24, -18, -20),
			LeftElbow = NarutoStyle.ElbowBend(78),
			RightHip = NarutoStyle.AnglesDeg(-12, 0, 10),
			RightKnee = NarutoStyle.KneeBend(26),
			LeftHip = NarutoStyle.AnglesDeg(22, 0, -10),
			LeftKnee = NarutoStyle.KneeBend(36),
		}
	elseif u < kf then
		local lin = math.clamp((u - p2) / (kf - p2), 0, 1)
		local k = if lin < 0.38 then 0 else NarutoStyle.EaseOutCubic((lin - 0.38) / 0.62)
		-- Inclina o tronco levemente à frente, joga ambos braços para trás para alavanca e sobe joelho esquerdo violento
		local rootRot = NarutoStyle.AnglesDeg(-20 + 26 * k, 18 - 26 * k, 0)
		return {
			Root = CFrame.new(0, -0.24 + 0.38 * k, -0.15 * k) * rootRot,
			Waist = NarutoStyle.AnglesDeg(-22 + 8 * k, -8, 0),
			Neck = NarutoStyle.AnglesDeg(24 - 16 * k, 0, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-62, -14, 24),
			RightElbow = NarutoStyle.ElbowBend(8),
			LeftShoulder = NarutoStyle.AnglesDeg(-62, 14, -24),
			LeftElbow = NarutoStyle.ElbowBend(8),
			RightHip = NarutoStyle.AnglesDeg(-18 * k, 0, 8),
			RightKnee = NarutoStyle.KneeBend(26 - 12 * k),
			LeftHip = NarutoStyle.AnglesDeg(122 * k, 0, -6),
			LeftKnee = NarutoStyle.KneeBend(112 * k),
		}
	else
		local t = NarutoStyle.EaseOutCubic(math.clamp((u - kf) / (1 - kf), 0, 1))
		return {
			Root = CFrame.new(0, 0.14 * (1 - t) - 0.45 * t, 0) * NarutoStyle.AnglesDeg(6 - 32 * t, -8 * (1 - t), 0),
			Waist = NarutoStyle.AnglesDeg(-14, 0, 0),
			Neck = NarutoStyle.AnglesDeg(24, 0, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-58 + 70 * t, -10, 18),
			RightElbow = NarutoStyle.ElbowBend(14 + 28 * t),
			LeftShoulder = NarutoStyle.AnglesDeg(-58 + 70 * t, 10, -18),
			LeftElbow = NarutoStyle.ElbowBend(14 + 28 * t),
			RightHip = NarutoStyle.AnglesDeg(36 * t, 0, 12),
			RightKnee = NarutoStyle.KneeBend(22 + 32 * t),
			LeftHip = NarutoStyle.AnglesDeg(122 * (1 - t) + 36 * t, 0, -12),
			LeftKnee = NarutoStyle.KneeBend(112 * (1 - t) + 32 * t),
		}
	end
end

-- Skill [4] Vítima: Curva-se no soco abdominal -> Ergue/atordoa no soco no peito -> Dobra sobre joelhada final
function NarutoStyle.GetKuramaRushVictimPose(_j: any, elapsed: number, totalDuration: number?): PoseMap
	local total = totalDuration or 1.24
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local p1 = 0.16
	local p2 = 0.42
	local kf = 0.72

	if u < p1 then
		local t = NarutoStyle.EaseOutCubic(math.clamp(u / p1, 0, 1))
		return {
			Waist = NarutoStyle.AnglesDeg(-34 * t, 10 * t, 0),
			Neck = NarutoStyle.AnglesDeg(-24 * t, 0, 0),
			RightShoulder = NarutoStyle.AnglesDeg(44 * t, -24 * t, 14),
			RightElbow = NarutoStyle.ElbowBend(92 * t),
			LeftShoulder = NarutoStyle.AnglesDeg(44 * t, 24 * t, -14),
			LeftElbow = NarutoStyle.ElbowBend(92 * t),
		}
	elseif u < p2 then
		local t = NarutoStyle.EaseOutCubic(math.clamp((u - p1) / (p2 - p1), 0, 1))
		return {
			Waist = NarutoStyle.AnglesDeg(-34 + 48 * t, 10 - 22 * t, 0),
			Neck = NarutoStyle.AnglesDeg(-24 + 42 * t, -14 * t, 0),
			RightShoulder = NarutoStyle.AnglesDeg(-12 * t, 18 * t, 36 * t),
			RightElbow = NarutoStyle.ElbowBend(38),
			LeftShoulder = NarutoStyle.AnglesDeg(-12 * t, -18 * t, -36 * t),
			LeftElbow = NarutoStyle.ElbowBend(38),
		}
	elseif u < kf then
		local lin = math.clamp((u - p2) / (kf - p2), 0, 1)
		local impact = if lin < 0.48 then 0 else NarutoStyle.EaseOutCubic((lin - 0.48) / 0.52)
		return {
			Waist = NarutoStyle.AnglesDeg(12 - 42 * impact, 0, 0),
			Neck = NarutoStyle.AnglesDeg(16 + 22 * impact, 0, 0),
			RightShoulder = NarutoStyle.AnglesDeg(28 * impact, -22, 26),
			RightElbow = NarutoStyle.ElbowBend(68),
			LeftShoulder = NarutoStyle.AnglesDeg(28 * impact, 22, -26),
			LeftElbow = NarutoStyle.ElbowBend(68),
			RightHip = NarutoStyle.AnglesDeg(24 * impact, 0, 10),
			RightKnee = NarutoStyle.KneeBend(42 * impact),
			LeftHip = NarutoStyle.AnglesDeg(24 * impact, 0, -10),
			LeftKnee = NarutoStyle.KneeBend(42 * impact),
		}
	else
		return {
			Waist = NarutoStyle.AnglesDeg(-30, 0, 0),
			Neck = NarutoStyle.AnglesDeg(36, 0, 0),
			RightShoulder = NarutoStyle.AnglesDeg(26, -20, 32),
			RightElbow = NarutoStyle.ElbowBend(56),
			LeftShoulder = NarutoStyle.AnglesDeg(26, 20, -32),
			LeftElbow = NarutoStyle.ElbowBend(56),
		}
	end
end

-- Skill [R] Kurama: Rugido da Kurama (peito aberto, cabeça para cima, garras abertas)
function NarutoStyle.GetKuramaRoarPose(_j: any, elapsed: number, windup: number, _duration: number): PoseMap
	local w = NarutoStyle.EaseOutCubic(math.clamp(elapsed / math.max(0.04, windup), 0, 1))
	local rumble = if elapsed >= windup then math.sin(elapsed * 42) * 3.5 else 0
	return {
		Root = CFrame.new(0, -0.74 * w, 0.14 * w) * NarutoStyle.AnglesDeg(-24 * w, 0, 0),
		Waist = NarutoStyle.AnglesDeg(18 * w, 0, 0),
		Neck = NarutoStyle.AnglesDeg((34 + rumble) * w, 0, 0),
		RightShoulder = NarutoStyle.AnglesDeg(-26 * w, -24 * w, 46 * w),
		RightElbow = NarutoStyle.ElbowBend(32),
		RightWrist = NarutoStyle.AnglesDeg(0, 0, -24 * w),
		LeftShoulder = NarutoStyle.AnglesDeg(-26 * w, 24 * w, -46 * w),
		LeftElbow = NarutoStyle.ElbowBend(32),
		LeftWrist = NarutoStyle.AnglesDeg(0, 0, 24 * w),
		RightHip = NarutoStyle.AnglesDeg(38 * w, 0, 14 * w),
		RightKnee = NarutoStyle.KneeBend(56 * w),
		LeftHip = NarutoStyle.AnglesDeg(38 * w, 0, -14 * w),
		LeftKnee = NarutoStyle.KneeBend(56 * w),
	}
end

return NarutoStyle
