--!strict

-- Pacote de animações R15 do Monkey D. Luffy (Pré-Timeskip):
-- Postura elástica confiante e golpes Gomu Gomu (Pistol, Bazooka, Gatling, Whip).

local BrawlerBase = require(script.Parent:WaitForChild("BrawlerBase"))

export type PoseMap = BrawlerBase.PoseMap

local LuffyStyle = {}

LuffyStyle.AnglesDeg = BrawlerBase.AnglesDeg
LuffyStyle.ElbowBend = BrawlerBase.ElbowBend
LuffyStyle.KneeBend = BrawlerBase.KneeBend
LuffyStyle.EaseOutCubic = BrawlerBase.EaseOutCubic
LuffyStyle.EaseOutQuint = BrawlerBase.EaseOutQuint
LuffyStyle.EaseInOutSine = BrawlerBase.EaseInOutSine
LuffyStyle.EaseInOutCubic = BrawlerBase.EaseInOutCubic
LuffyStyle.Walk = BrawlerBase.Walk
LuffyStyle.Run = BrawlerBase.Run
LuffyStyle.Jump = BrawlerBase.Jump
LuffyStyle.DoubleJump = BrawlerBase.DoubleJump
LuffyStyle.Block = BrawlerBase.Block
LuffyStyle.Dash = BrawlerBase.Dash
LuffyStyle.GetDashKeyframes = BrawlerBase.GetDashKeyframes
LuffyStyle.Stunned = BrawlerBase.Stunned
LuffyStyle.GuardBroken = BrawlerBase.GuardBroken

function LuffyStyle.Idle(_j: any, now: number): PoseMap
	local breath = math.sin(now * 2.8)
	return {
		Root = CFrame.new(0, -0.12 + breath * 0.025, 0) * LuffyStyle.AnglesDeg(-4, 20, 0),
		Waist = LuffyStyle.AnglesDeg(-6 + breath * 1.2, -16, 0),
		Neck = LuffyStyle.AnglesDeg(8, -6, 0),
		RightShoulder = LuffyStyle.AnglesDeg(28 + breath * 1.6, -12, 16),
		RightElbow = LuffyStyle.ElbowBend(64),
		LeftShoulder = LuffyStyle.AnglesDeg(36 - breath * 1.4, 18, -16),
		LeftElbow = LuffyStyle.ElbowBend(78),
		RightHip = LuffyStyle.AnglesDeg(-14, 0, 7),
		RightKnee = LuffyStyle.KneeBend(22),
		LeftHip = LuffyStyle.AnglesDeg(18, 0, -7),
		LeftKnee = LuffyStyle.KneeBend(20),
	}
end

local function aimArmInTorso(torsoRot: CFrame, localTargetDir: Vector3): CFrame
	local u = torsoRot:VectorToObjectSpace(localTargetDir)
	if u.Magnitude < 0.001 then
		u = Vector3.new(0, 0, -1)
	else
		u = u.Unit
	end
	local upRef = torsoRot:VectorToObjectSpace(Vector3.yAxis)
	if upRef.Magnitude < 0.01 or math.abs(u:Dot(upRef.Unit)) > 0.96 then
		upRef = torsoRot:VectorToObjectSpace(Vector3.zAxis)
		if upRef.Magnitude < 0.01 or math.abs(u:Dot(upRef.Unit)) > 0.96 then
			upRef = Vector3.xAxis
		end
	end
	return CFrame.lookAt(Vector3.zero, u, upRef.Unit) * CFrame.Angles(math.rad(90), 0, 0)
end

local function makeAimDir(aimPitch: number?, sideOffsetX: number?, offsetY: number?): Vector3
	local p = math.clamp(aimPitch or 0, -0.92, 0.92)
	local horiz = math.sqrt(math.max(0.02, 1 - p * p))
	local v = Vector3.new(sideOffsetX or 0, p + (offsetY or 0), -horiz)
	return if v.Magnitude > 0.001 then v.Unit else Vector3.new(0, 0, -1)
end

local function lerpPoseMap(a: PoseMap, b: PoseMap, alpha: number): PoseMap
	local out: PoseMap = {}
	for k, cfA in a do
		local cfB = b[k] or CFrame.identity
		out[k] = cfA:Lerp(cfB, alpha)
	end
	for k, cfB in b do
		if not out[k] then
			out[k] = CFrame.identity:Lerp(cfB, alpha)
		end
	end
	return out
end

function LuffyStyle.GetM1Keyframes(_j: any, step: number): (PoseMap, PoseMap, PoseMap, PoseMap)
	local guard: PoseMap = LuffyStyle.Idle(_j, 0)

	if step == 1 then
		-- M1-1: Gomu Gomu no Pistol curto com o braço direito
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.10) * LuffyStyle.AnglesDeg(-4, -30, 0),
			Waist = LuffyStyle.AnglesDeg(-6, -24, 0),
			Neck = LuffyStyle.AnglesDeg(10, 40, 0),
			RightShoulder = LuffyStyle.AnglesDeg(-42, -10, 14),
			RightElbow = LuffyStyle.ElbowBend(88),
			LeftShoulder = LuffyStyle.AnglesDeg(56, 10, -14),
			LeftElbow = LuffyStyle.ElbowBend(54),
			RightHip = LuffyStyle.AnglesDeg(-20, 0, 8),
			RightKnee = LuffyStyle.KneeBend(28),
			LeftHip = LuffyStyle.AnglesDeg(24, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(26),
		}
		local pRootRot = LuffyStyle.AnglesDeg(-12, 22, 0)
		local pWaistRot = LuffyStyle.AnglesDeg(-12, 22, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.32) * pRootRot,
			Waist = pWaistRot,
			Neck = LuffyStyle.AnglesDeg(20, -34, 0),
			RightShoulder = (pRootRot * pWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0),
			RightElbow = LuffyStyle.ElbowBend(0),
			RightWrist = CFrame.identity,
			LeftShoulder = LuffyStyle.AnglesDeg(-26, 8, -22),
			LeftElbow = LuffyStyle.ElbowBend(68),
			RightHip = LuffyStyle.AnglesDeg(32, 0, 8),
			RightKnee = LuffyStyle.KneeBend(30),
			LeftHip = LuffyStyle.AnglesDeg(-28, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.22) * LuffyStyle.AnglesDeg(-8, 16, 0),
			Waist = LuffyStyle.AnglesDeg(-8, 16, 0),
			Neck = LuffyStyle.AnglesDeg(12, -24, 0),
			RightShoulder = LuffyStyle.AnglesDeg(86, 6, 4),
			RightElbow = LuffyStyle.ElbowBend(14),
			LeftShoulder = LuffyStyle.AnglesDeg(-16, 10, -18),
			LeftElbow = LuffyStyle.ElbowBend(68),
			RightHip = LuffyStyle.AnglesDeg(22, 0, 6),
			RightKnee = LuffyStyle.KneeBend(22),
			LeftHip = LuffyStyle.AnglesDeg(-18, 0, -6),
			LeftKnee = LuffyStyle.KneeBend(18),
		}
		return guard, windup, peak, follow
	elseif step == 2 then
		-- M1-2: Soco esquerdo elástico alternado
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.18, 0.10) * LuffyStyle.AnglesDeg(-4, 30, 0),
			Waist = LuffyStyle.AnglesDeg(-6, 24, 0),
			Neck = LuffyStyle.AnglesDeg(10, -40, 0),
			RightShoulder = LuffyStyle.AnglesDeg(54, -10, 14),
			RightElbow = LuffyStyle.ElbowBend(54),
			LeftShoulder = LuffyStyle.AnglesDeg(-42, 10, -14),
			LeftElbow = LuffyStyle.ElbowBend(88),
			RightHip = LuffyStyle.AnglesDeg(24, 0, 8),
			RightKnee = LuffyStyle.KneeBend(26),
			LeftHip = LuffyStyle.AnglesDeg(-20, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(28),
		}
		local pRootRot = LuffyStyle.AnglesDeg(-12, -22, 0)
		local pWaistRot = LuffyStyle.AnglesDeg(-12, -22, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.32) * pRootRot,
			Waist = pWaistRot,
			Neck = LuffyStyle.AnglesDeg(20, 34, 0),
			RightShoulder = LuffyStyle.AnglesDeg(-26, -8, 22),
			RightElbow = LuffyStyle.ElbowBend(68),
			LeftShoulder = (pRootRot * pWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0),
			LeftElbow = LuffyStyle.ElbowBend(0),
			LeftWrist = CFrame.identity,
			RightHip = LuffyStyle.AnglesDeg(-28, 0, 8),
			RightKnee = LuffyStyle.KneeBend(18),
			LeftHip = LuffyStyle.AnglesDeg(32, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(30),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.22) * LuffyStyle.AnglesDeg(-8, -16, 0),
			Waist = LuffyStyle.AnglesDeg(-8, -16, 0),
			Neck = LuffyStyle.AnglesDeg(12, 24, 0),
			RightShoulder = LuffyStyle.AnglesDeg(-16, -10, 18),
			RightElbow = LuffyStyle.ElbowBend(68),
			LeftShoulder = LuffyStyle.AnglesDeg(86, -6, -4),
			LeftElbow = LuffyStyle.ElbowBend(14),
			RightHip = LuffyStyle.AnglesDeg(-18, 0, 6),
			RightKnee = LuffyStyle.KneeBend(18),
			LeftHip = LuffyStyle.AnglesDeg(22, 0, -6),
			LeftKnee = LuffyStyle.KneeBend(22),
		}
		return guard, windup, peak, follow
	elseif step == 3 then
		-- M1-3: Rasteira / chute circular elástico horizontal (Gomu Gomu Whip curto)
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.24, 0.04) * LuffyStyle.AnglesDeg(4, -36, -10),
			Waist = LuffyStyle.AnglesDeg(-8, -20, 0),
			Neck = LuffyStyle.AnglesDeg(8, 44, 0),
			RightShoulder = LuffyStyle.AnglesDeg(34, -14, 24),
			RightElbow = LuffyStyle.ElbowBend(68),
			LeftShoulder = LuffyStyle.AnglesDeg(44, 16, -24),
			LeftElbow = LuffyStyle.ElbowBend(74),
			RightHip = LuffyStyle.AnglesDeg(42, -16, 36),
			RightKnee = LuffyStyle.KneeBend(78),
			LeftHip = LuffyStyle.AnglesDeg(-14, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(28),
		}
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.10, -0.16) * LuffyStyle.AnglesDeg(10, 56, 28),
			Waist = LuffyStyle.AnglesDeg(8, 22, 10),
			Neck = LuffyStyle.AnglesDeg(-6, -54, 0),
			RightShoulder = LuffyStyle.AnglesDeg(-24, 24, 34),
			RightElbow = LuffyStyle.ElbowBend(52),
			LeftShoulder = LuffyStyle.AnglesDeg(32, -24, -34),
			LeftElbow = LuffyStyle.ElbowBend(58),
			RightHip = LuffyStyle.AnglesDeg(78, 28, -44),
			RightKnee = LuffyStyle.KneeBend(6),
			LeftHip = LuffyStyle.AnglesDeg(-16, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(20),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.10) * LuffyStyle.AnglesDeg(4, 42, 14),
			Waist = LuffyStyle.AnglesDeg(4, 16, 6),
			Neck = LuffyStyle.AnglesDeg(0, -38, 0),
			RightShoulder = LuffyStyle.AnglesDeg(-10, 14, 22),
			RightElbow = LuffyStyle.ElbowBend(62),
			LeftShoulder = LuffyStyle.AnglesDeg(38, 14, -22),
			LeftElbow = LuffyStyle.ElbowBend(66),
			RightHip = LuffyStyle.AnglesDeg(46, 12, -22),
			RightKnee = LuffyStyle.KneeBend(48),
			LeftHip = LuffyStyle.AnglesDeg(-14, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(22),
		}
		return guard, windup, peak, follow
	elseif step == 4 then
		-- M1-4: Sequência rápida de dois jabs elásticos curtos (mini Gatling)
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.20, 0.04) * LuffyStyle.AnglesDeg(-8, 12, 0),
			Waist = LuffyStyle.AnglesDeg(-8, 8, 0),
			Neck = LuffyStyle.AnglesDeg(12, -16, 0),
			RightShoulder = LuffyStyle.AnglesDeg(28, -8, 18),
			RightElbow = LuffyStyle.ElbowBend(104),
			LeftShoulder = LuffyStyle.AnglesDeg(86, -8, -6),
			LeftElbow = LuffyStyle.ElbowBend(12),
			RightHip = LuffyStyle.AnglesDeg(-18, 0, 8),
			RightKnee = LuffyStyle.KneeBend(28),
			LeftHip = LuffyStyle.AnglesDeg(22, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(26),
		}
		local pRootRot = LuffyStyle.AnglesDeg(-14, 12, 0)
		local pWaistRot = LuffyStyle.AnglesDeg(-10, 14, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.16, -0.26) * pRootRot,
			Waist = pWaistRot,
			Neck = LuffyStyle.AnglesDeg(18, -18, 0),
			RightShoulder = (pRootRot * pWaistRot):Inverse() * CFrame.Angles(math.rad(92), 0, 0),
			RightElbow = LuffyStyle.ElbowBend(0),
			LeftShoulder = LuffyStyle.AnglesDeg(36, 14, -18),
			LeftElbow = LuffyStyle.ElbowBend(96),
			RightHip = LuffyStyle.AnglesDeg(26, 0, 8),
			RightKnee = LuffyStyle.KneeBend(28),
			LeftHip = LuffyStyle.AnglesDeg(-22, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(22),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.18) * LuffyStyle.AnglesDeg(-10, -8, 0),
			Waist = LuffyStyle.AnglesDeg(-8, -6, 0),
			Neck = LuffyStyle.AnglesDeg(12, 8, 0),
			RightShoulder = LuffyStyle.AnglesDeg(78, 8, 6),
			RightElbow = LuffyStyle.ElbowBend(24),
			LeftShoulder = LuffyStyle.AnglesDeg(82, -8, -6),
			LeftElbow = LuffyStyle.ElbowBend(22),
			RightHip = LuffyStyle.AnglesDeg(18, 0, 6),
			RightKnee = LuffyStyle.KneeBend(22),
			LeftHip = LuffyStyle.AnglesDeg(-16, 0, -6),
			LeftKnee = LuffyStyle.KneeBend(20),
		}
		return guard, windup, peak, follow
	else
		-- M1-5 (Finalizador): Puxa o braço direito com antecipação visível e dispara Gomu Gomu Pistol pesado frontal
		local windup: PoseMap = {
			Root = CFrame.new(0, -0.28, 0.22) * LuffyStyle.AnglesDeg(0, -42, 0),
			Waist = LuffyStyle.AnglesDeg(-10, -44, 0),
			Neck = LuffyStyle.AnglesDeg(12, 66, 0),
			RightShoulder = LuffyStyle.AnglesDeg(-64, -18, 22),
			RightElbow = LuffyStyle.ElbowBend(32),
			LeftShoulder = LuffyStyle.AnglesDeg(82, -10, -10),
			LeftElbow = LuffyStyle.ElbowBend(28),
			RightHip = LuffyStyle.AnglesDeg(-28, 0, 10),
			RightKnee = LuffyStyle.KneeBend(36),
			LeftHip = LuffyStyle.AnglesDeg(30, 0, -10),
			LeftKnee = LuffyStyle.KneeBend(34),
		}
		local pRootRot = LuffyStyle.AnglesDeg(-16, 22, 0)
		local pWaistRot = LuffyStyle.AnglesDeg(-18, 26, 0)
		local peak: PoseMap = {
			Root = CFrame.new(0, -0.12, -0.44) * pRootRot,
			Waist = pWaistRot,
			Neck = LuffyStyle.AnglesDeg(24, -40, 0),
			RightShoulder = (pRootRot * pWaistRot):Inverse() * CFrame.Angles(math.rad(90), 0, 0),
			RightElbow = LuffyStyle.ElbowBend(0),
			RightWrist = CFrame.identity,
			LeftShoulder = LuffyStyle.AnglesDeg(-36, 4, -26),
			LeftElbow = LuffyStyle.ElbowBend(56),
			RightHip = LuffyStyle.AnglesDeg(40, 0, 10),
			RightKnee = LuffyStyle.KneeBend(36),
			LeftHip = LuffyStyle.AnglesDeg(-36, 0, -10),
			LeftKnee = LuffyStyle.KneeBend(18),
		}
		local follow: PoseMap = {
			Root = CFrame.new(0, -0.14, -0.32) * LuffyStyle.AnglesDeg(-10, 18, 0),
			Waist = LuffyStyle.AnglesDeg(-10, 22, 0),
			Neck = LuffyStyle.AnglesDeg(16, -32, 0),
			RightShoulder = LuffyStyle.AnglesDeg(88, 6, 4),
			RightElbow = LuffyStyle.ElbowBend(10),
			RightWrist = CFrame.identity,
			LeftShoulder = LuffyStyle.AnglesDeg(-24, 6, -20),
			LeftElbow = LuffyStyle.ElbowBend(64),
			RightHip = LuffyStyle.AnglesDeg(30, 0, 8),
			RightKnee = LuffyStyle.KneeBend(28),
			LeftHip = LuffyStyle.AnglesDeg(-26, 0, -8),
			LeftKnee = LuffyStyle.KneeBend(20),
		}
		return guard, windup, peak, follow
	end
end

function LuffyStyle.GetGomuPistolPose(_j: any, elapsed: number, windup: number?, totalDur: number?, aimPitch: number?): PoseMap
	local w = math.max(0.08, windup or 0.20)
	local dur = math.max(w + 0.28, totalDur or 0.62)
	local recStart = math.max(w + 0.26, dur - 0.14)
	local forwardAim = makeAimDir(aimPitch, 0, 0)

	local windTorso = LuffyStyle.AnglesDeg(-6, -34, 0) * LuffyStyle.AnglesDeg(-8, -24, 0)
	local windPose: PoseMap = {
		Root = CFrame.new(0, -0.18, 0.14) * LuffyStyle.AnglesDeg(-6, -34, 0),
		Waist = LuffyStyle.AnglesDeg(-8, -24, 0),
		Neck = LuffyStyle.AnglesDeg(10, 50, 0),
		RightShoulder = aimArmInTorso(windTorso, Vector3.new(0.22, 0.06, 1).Unit),
		RightElbow = LuffyStyle.ElbowBend(14),
		RightWrist = CFrame.identity,
		LeftShoulder = LuffyStyle.AnglesDeg(48, 18, -20),
		LeftElbow = LuffyStyle.ElbowBend(56),
		RightHip = LuffyStyle.AnglesDeg(-24, 0, 8),
		RightKnee = LuffyStyle.KneeBend(34),
		LeftHip = LuffyStyle.AnglesDeg(26, 0, -8),
		LeftKnee = LuffyStyle.KneeBend(24),
	}

	if elapsed < w then
		local t = LuffyStyle.EaseOutCubic(math.clamp(elapsed / w, 0, 1))
		local idle = LuffyStyle.Idle(nil, elapsed)
		return lerpPoseMap(idle, windPose, t)
	end

	local fireTorso = LuffyStyle.AnglesDeg(-10, 20, 0) * LuffyStyle.AnglesDeg(-10, 22, 0)
	local firePose: PoseMap = {
		Root = CFrame.new(0, -0.18, -0.22) * LuffyStyle.AnglesDeg(-10, 20, 0),
		Waist = LuffyStyle.AnglesDeg(-10, 22, 0),
		Neck = LuffyStyle.AnglesDeg(14, -40, 0),
		RightShoulder = aimArmInTorso(fireTorso, forwardAim),
		RightElbow = LuffyStyle.ElbowBend(0),
		RightWrist = CFrame.identity,
		LeftShoulder = LuffyStyle.AnglesDeg(-34, 6, -24),
		LeftElbow = LuffyStyle.ElbowBend(42),
		RightHip = LuffyStyle.AnglesDeg(32, 0, 8),
		RightKnee = LuffyStyle.KneeBend(42),
		LeftHip = LuffyStyle.AnglesDeg(-32, 0, -8),
		LeftKnee = LuffyStyle.KneeBend(16),
	}

	local snapDur = 0.025
	if elapsed < w + snapDur then
		local u = LuffyStyle.EaseOutQuint(math.clamp((elapsed - w) / snapDur, 0, 1))
		return lerpPoseMap(windPose, firePose, u)
	elseif elapsed < recStart then
		return firePose
	else
		local u = LuffyStyle.EaseInOutSine(math.clamp((elapsed - recStart) / math.max(0.06, dur - recStart), 0, 1))
		local idle = LuffyStyle.Idle(nil, elapsed)
		return lerpPoseMap(firePose, idle, u)
	end
end

function LuffyStyle.GetGomuBazookaPose(_j: any, elapsed: number, windup: number?, totalDur: number?, aimPitch: number?): PoseMap
	local w = math.max(0.08, windup or 0.38)
	local dur = math.max(w + 0.34, totalDur or 0.88)
	local recStart = math.max(w + 0.34, dur - 0.14)
	local aimR = makeAimDir(aimPitch, -0.04, 0)
	local aimL = makeAimDir(aimPitch, 0.04, 0)

	local windTorso = LuffyStyle.AnglesDeg(-10, 0, 0) * LuffyStyle.AnglesDeg(-4, 0, 0)
	local windPose: PoseMap = {
		Root = CFrame.new(0, -0.20, 0.18) * LuffyStyle.AnglesDeg(-10, 0, 0),
		Waist = LuffyStyle.AnglesDeg(-4, 0, 0),
		Neck = LuffyStyle.AnglesDeg(12, 0, 0),
		RightShoulder = aimArmInTorso(windTorso, Vector3.new(0.14, 0.04, 1).Unit),
		RightElbow = LuffyStyle.ElbowBend(0),
		RightWrist = CFrame.identity,
		LeftShoulder = aimArmInTorso(windTorso, Vector3.new(-0.14, 0.04, 1).Unit),
		LeftElbow = LuffyStyle.ElbowBend(0),
		LeftWrist = CFrame.identity,
		RightHip = LuffyStyle.AnglesDeg(-20, 0, 10),
		RightKnee = LuffyStyle.KneeBend(36),
		LeftHip = LuffyStyle.AnglesDeg(24, 0, -10),
		LeftKnee = LuffyStyle.KneeBend(32),
	}

	if elapsed < w then
		local snapBack = math.min(0.05, w * 0.25)
		local t = LuffyStyle.EaseOutCubic(math.clamp(elapsed / snapBack, 0, 1))
		local idle = LuffyStyle.Idle(nil, elapsed)
		return lerpPoseMap(idle, windPose, t)
	end

	local slamTorso = LuffyStyle.AnglesDeg(-14, 0, 0) * LuffyStyle.AnglesDeg(-14, 0, 0)
	local slamPose: PoseMap = {
		Root = CFrame.new(0, -0.22, -0.26) * LuffyStyle.AnglesDeg(-14, 0, 0),
		Waist = LuffyStyle.AnglesDeg(-14, 0, 0),
		Neck = LuffyStyle.AnglesDeg(24, 0, 0),
		RightShoulder = aimArmInTorso(slamTorso, aimR),
		RightElbow = LuffyStyle.ElbowBend(0),
		RightWrist = CFrame.identity,
		LeftShoulder = aimArmInTorso(slamTorso, aimL),
		LeftElbow = LuffyStyle.ElbowBend(0),
		LeftWrist = CFrame.identity,
		RightHip = LuffyStyle.AnglesDeg(34, 0, 8),
		RightKnee = LuffyStyle.KneeBend(44),
		LeftHip = LuffyStyle.AnglesDeg(-32, 0, -8),
		LeftKnee = LuffyStyle.KneeBend(20),
	}

	local snapDur = 0.028
	if elapsed < w + snapDur then
		local u = LuffyStyle.EaseOutQuint(math.clamp((elapsed - w) / snapDur, 0, 1))
		return lerpPoseMap(windPose, slamPose, u)
	elseif elapsed < recStart then
		return slamPose
	else
		local u = LuffyStyle.EaseInOutSine(math.clamp((elapsed - recStart) / math.max(0.06, dur - recStart), 0, 1))
		local idle = LuffyStyle.Idle(nil, elapsed)
		return lerpPoseMap(slamPose, idle, u)
	end
end

function LuffyStyle.GetSkillKeyframes(j: any, skillId: string, now: number): (PoseMap, PoseMap, PoseMap)
	local idle = LuffyStyle.Idle(j, now)
	if skillId == "GomuPistol" then
		local wind = LuffyStyle.GetGomuPistolPose(j, 0.19, 0.20, 0.62)
		local fire = LuffyStyle.GetGomuPistolPose(j, 0.30, 0.20, 0.62)
		return wind, fire, idle
	elseif skillId == "GomuBazooka" then
		local wind = LuffyStyle.GetGomuBazookaPose(j, 0.35, 0.38, 0.88)
		local slam = LuffyStyle.GetGomuBazookaPose(j, 0.50, 0.38, 0.88)
		return wind, slam, idle
	end
	return idle, idle, idle
end

function LuffyStyle.GetGomuGatlingPose(
	_j: any,
	elapsed: number,
	windup: number?,
	totalDur: number?,
	aimPitch: number?,
	stopped: boolean?
): PoseMap
	local w = math.max(0.08, windup or 0.14)
	local dur = math.max(w + 0.30, totalDur or 5.34)
	local finStart = math.max(w + 0.16, dur - 0.24)

	-- Fase 3 (disparo final ao soltar o botão ou atingir 5s): golpe duplo pesado + retorno suave para Idle
	if stopped or elapsed >= finStart then
		local finSpan = if stopped then math.max(0.08, totalDur or 0.20) else math.max(0.12, dur - finStart)
		local finElapsed = if stopped then elapsed else (elapsed - finStart)
		local u = math.clamp(finElapsed / finSpan, 0, 1)
		local finRoot = LuffyStyle.AnglesDeg(-16, 0, 0)
		local finWaist = LuffyStyle.AnglesDeg(-12, 0, 0)
		local finTorso = finRoot * finWaist
		local finAimR = makeAimDir(aimPitch, -0.05, 0.02)
		local finAimL = makeAimDir(aimPitch, 0.05, 0.02)
		local slamPose: PoseMap = {
			Root = CFrame.new(0, -0.24, -0.24) * finRoot,
			Waist = finWaist,
			Neck = LuffyStyle.AnglesDeg(24, 0, 0),
			RightShoulder = aimArmInTorso(finTorso, finAimR),
			RightElbow = LuffyStyle.ElbowBend(10),
			RightWrist = CFrame.identity,
			LeftShoulder = aimArmInTorso(finTorso, finAimL),
			LeftElbow = LuffyStyle.ElbowBend(10),
			LeftWrist = CFrame.identity,
			RightHip = LuffyStyle.AnglesDeg(32, 0, 10),
			RightKnee = LuffyStyle.KneeBend(46),
			LeftHip = LuffyStyle.AnglesDeg(-30, 0, -10),
			LeftKnee = LuffyStyle.KneeBend(22),
		}
		if u < 0.42 then
			return slamPose
		end
		local recT = LuffyStyle.EaseInOutSine((u - 0.42) / 0.58)
		local idle = LuffyStyle.Idle(nil, elapsed)
		return lerpPoseMap(slamPose, idle, recT)
	end

	-- Fase 1: Agacha em base firme de boxe recolhendo os punhos no peito (sem esticar para trás)
	if elapsed < w then
		local t = LuffyStyle.EaseOutCubic(math.clamp(elapsed / w, 0, 1))
		local wRoot = LuffyStyle.AnglesDeg(-12 * t, 0, 0)
		local wWaist = LuffyStyle.AnglesDeg(-6 * t, 0, 0)
		local wTorso = wRoot * wWaist
		local cockR = aimArmInTorso(wTorso, Vector3.new(0.24, -0.18, 0.25).Unit)
		local cockL = aimArmInTorso(wTorso, Vector3.new(-0.24, -0.18, 0.25).Unit)
		return {
			Root = CFrame.new(0, -0.24 * t, 0.08 * t) * wRoot,
			Waist = wWaist,
			Neck = LuffyStyle.AnglesDeg(16 * t, 0, 0),
			RightShoulder = CFrame.identity:Lerp(cockR, t),
			RightElbow = LuffyStyle.ElbowBend(82 * t),
			RightWrist = CFrame.identity,
			LeftShoulder = CFrame.identity:Lerp(cockL, t),
			LeftElbow = LuffyStyle.ElbowBend(82 * t),
			LeftWrist = CFrame.identity,
			RightHip = LuffyStyle.AnglesDeg(-24 * t, 0, 12 * t),
			RightKnee = LuffyStyle.KneeBend(42 * t),
			LeftHip = LuffyStyle.AnglesDeg(26 * t, 0, -12 * t),
			LeftKnee = LuffyStyle.KneeBend(38 * t),
		}
	end

	-- Fase 2: Rajada frenética estilo Blox Fruits / Shonen Unleashed (braços socando rápido em proporção normal enquanto se multiplicam)
	local tRush = elapsed - w
	local p1 = math.sin(tRush * 64)
	local p2 = math.sin(tRush * 41 + 1.1)
	local p3 = math.cos(tRush * 47 + 0.5)
	local rExt = (0.5 + 0.5 * p1) ^ 0.78
	local lExt = (0.5 - 0.5 * p1) ^ 0.78
	local kneeBounce = math.abs(p1) * 0.032

	local bRoot = LuffyStyle.AnglesDeg(-15, -p1 * 10, p2 * 2.5)
	local bWaist = LuffyStyle.AnglesDeg(-11 + p3 * 2.5, p1 * 14, -p1 * 3.5)
	local bTorso = bRoot * bWaist
	local rushAimR = makeAimDir(aimPitch, 0.02 + p3 * 0.08, p2 * 0.07 + 0.04)
	local rushAimL = makeAimDir(aimPitch, -0.02 - p3 * 0.08, -p2 * 0.07 + 0.04)

	local shFwdR = aimArmInTorso(bTorso, rushAimR)
	local shPullR = aimArmInTorso(bTorso, Vector3.new(0.18, -0.14, 0.42).Unit)
	local shFwdL = aimArmInTorso(bTorso, rushAimL)
	local shPullL = aimArmInTorso(bTorso, Vector3.new(-0.18, -0.14, 0.42).Unit)

	return {
		Root = CFrame.new(0, -0.25 + kneeBounce, -0.16 + p1 * 0.035) * bRoot,
		Waist = bWaist,
		Neck = LuffyStyle.AnglesDeg(24, -p1 * 5, 0),
		RightShoulder = shPullR:Lerp(shFwdR, rExt),
		RightElbow = LuffyStyle.ElbowBend(78 - rExt * 60),
		RightWrist = CFrame.identity,
		LeftShoulder = shPullL:Lerp(shFwdL, lExt),
		LeftElbow = LuffyStyle.ElbowBend(78 - lExt * 60),
		LeftWrist = CFrame.identity,
		RightHip = LuffyStyle.AnglesDeg(-26 + p1 * 5, 0, 12),
		RightKnee = LuffyStyle.KneeBend(44 - kneeBounce * 80),
		LeftHip = LuffyStyle.AnglesDeg(30 - p1 * 5, 0, -12),
		LeftKnee = LuffyStyle.KneeBend(38 - kneeBounce * 60),
	}
end

function LuffyStyle.GetGomuWhipPose(_j: any, elapsed: number, windup: number?, totalDur: number?): PoseMap
	local w = math.max(0.08, windup or 0.14)
	local dur = math.max(w + 0.24, totalDur or 0.55)
	local recStart = math.max(w + 0.16, dur - 0.16)

	local idle = LuffyStyle.Idle(nil, elapsed)
	local windPose: PoseMap = {
		Root = CFrame.new(0, -0.22, 0.08) * LuffyStyle.AnglesDeg(-14, -62, -10),
		Waist = LuffyStyle.AnglesDeg(-12, -38, 8),
		Neck = LuffyStyle.AnglesDeg(16, 26, 0),
		RightShoulder = LuffyStyle.AnglesDeg(36, 18, 48),
		RightElbow = LuffyStyle.ElbowBend(42),
		RightWrist = CFrame.identity,
		LeftShoulder = LuffyStyle.AnglesDeg(-18, -22, -52),
		LeftElbow = LuffyStyle.ElbowBend(64),
		LeftWrist = CFrame.identity,
		RightHip = LuffyStyle.AnglesDeg(46, -24, 20),
		RightKnee = LuffyStyle.KneeBend(92),
		RightAnkle = LuffyStyle.AnglesDeg(-18, 0, 0),
		LeftHip = LuffyStyle.AnglesDeg(-20, 0, -14),
		LeftKnee = LuffyStyle.KneeBend(54),
		LeftAnkle = LuffyStyle.AnglesDeg(16, 0, 0),
	}

	local function makeSpinPose(spinU: number): PoseMap
		local whipEase = 1 - ((1 - math.clamp(spinU, 0, 1)) ^ 2.2)
		local yawDeg = -62 + whipEase * 360
		local bank = math.sin(math.clamp(spinU, 0, 1) * math.pi)
		return {
			Root = CFrame.new(0, -0.14 + 0.08 * bank, -0.06 * bank) * LuffyStyle.AnglesDeg(-12, yawDeg, 26 * bank + 10),
			Waist = LuffyStyle.AnglesDeg(12, 22, -20 * bank - 6),
			Neck = LuffyStyle.AnglesDeg(8, -26, 0),
			RightShoulder = LuffyStyle.AnglesDeg(18, -14, 68),
			RightElbow = LuffyStyle.ElbowBend(22),
			RightWrist = CFrame.identity,
			LeftShoulder = LuffyStyle.AnglesDeg(24, 16, -68),
			LeftElbow = LuffyStyle.ElbowBend(28),
			LeftWrist = CFrame.identity,
			RightHip = LuffyStyle.AnglesDeg(6, -12, 92),
			RightKnee = LuffyStyle.KneeBend(8),
			RightAnkle = LuffyStyle.AnglesDeg(-22, 0, 0),
			LeftHip = LuffyStyle.AnglesDeg(-22, 0, -14),
			LeftKnee = LuffyStyle.KneeBend(38),
			LeftAnkle = LuffyStyle.AnglesDeg(12, 0, 0),
		}
	end

	if elapsed < w then
		local t = LuffyStyle.EaseOutCubic(math.clamp(elapsed / w, 0, 1))
		return lerpPoseMap(idle, windPose, t)
	elseif elapsed < recStart then
		local spinU = (elapsed - w) / math.max(0.10, recStart - w)
		local snapBlend = math.clamp((elapsed - w) / 0.032, 0, 1)
		local spinPose = makeSpinPose(spinU)
		if snapBlend < 1 then
			return lerpPoseMap(windPose, spinPose, LuffyStyle.EaseOutQuint(snapBlend))
		end
		return spinPose
	else
		local endSpinPose = makeSpinPose(1)
		local recU = LuffyStyle.EaseInOutSine(math.clamp((elapsed - recStart) / math.max(0.06, dur - recStart), 0, 1))
		return lerpPoseMap(endSpinPose, idle, recU)
	end
end

function LuffyStyle.GetGearSecondTransformPose(_j: any, elapsed: number, totalDur: number?): PoseMap
	local dur = math.max(0.55, totalDur or 0.92)
	local tSquatEnd = dur * 0.20
	local tPumpEnd = dur * 0.52
	local tHoldEnd = dur * 0.80

	local squatRootRot = LuffyStyle.AnglesDeg(-24, 12, 0)
	local squatWaist = LuffyStyle.AnglesDeg(-18, -12, 0)
	local squatTorso = squatRootRot * squatWaist
	local squatPose: PoseMap = {
		Root = CFrame.new(0, -0.68, 0.08) * squatRootRot,
		Waist = squatWaist,
		Neck = LuffyStyle.AnglesDeg(16, -2, 0),
		RightShoulder = aimArmInTorso(squatTorso, Vector3.new(0.28, -0.84, -0.46).Unit),
		RightElbow = LuffyStyle.ElbowBend(18),
		RightWrist = CFrame.identity,
		LeftShoulder = aimArmInTorso(squatTorso, Vector3.new(-0.44, -0.60, -0.34).Unit),
		LeftElbow = LuffyStyle.ElbowBend(50),
		LeftWrist = LuffyStyle.AnglesDeg(0, 18, -12),
		RightHip = LuffyStyle.AnglesDeg(90, 0, 26),
		RightKnee = LuffyStyle.KneeBend(96),
		RightAnkle = LuffyStyle.AnglesDeg(28, 0, -10),
		LeftHip = LuffyStyle.AnglesDeg(92, 0, -28),
		LeftKnee = LuffyStyle.KneeBend(100),
		LeftAnkle = LuffyStyle.AnglesDeg(28, 0, 10),
	}

	local burstRootRot = LuffyStyle.AnglesDeg(-18, 12, 0)
	local burstWaist = LuffyStyle.AnglesDeg(-10, -12, 0)
	local burstTorso = burstRootRot * burstWaist
	local burstPose: PoseMap = {
		Root = CFrame.new(0, -0.62, -0.04) * burstRootRot,
		Waist = burstWaist,
		Neck = LuffyStyle.AnglesDeg(28, -2, 0),
		RightShoulder = aimArmInTorso(burstTorso, Vector3.new(0.40, -0.72, -0.44).Unit),
		RightElbow = LuffyStyle.ElbowBend(26),
		RightWrist = CFrame.identity,
		LeftShoulder = aimArmInTorso(burstTorso, Vector3.new(-0.48, -0.52, -0.34).Unit),
		LeftElbow = LuffyStyle.ElbowBend(48),
		LeftWrist = LuffyStyle.AnglesDeg(0, 16, -10),
		RightHip = LuffyStyle.AnglesDeg(82, 0, 26),
		RightKnee = LuffyStyle.KneeBend(92),
		RightAnkle = LuffyStyle.AnglesDeg(28, 0, -10),
		LeftHip = LuffyStyle.AnglesDeg(86, 0, -28),
		LeftKnee = LuffyStyle.KneeBend(96),
		LeftAnkle = LuffyStyle.AnglesDeg(28, 0, 10),
	}

	if elapsed < tSquatEnd then
		local t = LuffyStyle.EaseOutCubic(math.clamp(elapsed / math.max(0.05, tSquatEnd), 0, 1))
		return lerpPoseMap(LuffyStyle.Idle(nil, elapsed), squatPose, t)
	elseif elapsed < tPumpEnd then
		local u = math.clamp((elapsed - tSquatEnd) / math.max(0.05, tPumpEnd - tSquatEnd), 0, 1)
		local pump = math.abs(math.sin(u * math.pi * 2)) ^ 1.3
		local vibX = math.sin(elapsed * 64) * 0.018 * (0.3 + u * 0.7)
		local pumpWaist = LuffyStyle.AnglesDeg(-18 - 5 * pump, -12, 0)
		local pumpTorso = squatRootRot * pumpWaist
		return {
			Root = CFrame.new(vibX, -0.68 - 0.08 * pump, 0.08) * squatRootRot,
			Waist = pumpWaist,
			Neck = LuffyStyle.AnglesDeg(16 - 8 * pump, -2, 0),
			RightShoulder = aimArmInTorso(pumpTorso, Vector3.new(0.28, -0.86, -0.44).Unit),
			RightElbow = LuffyStyle.ElbowBend(18 + 12 * pump),
			RightWrist = CFrame.identity,
			LeftShoulder = aimArmInTorso(pumpTorso, Vector3.new(-0.44, -0.62, -0.34).Unit),
			LeftElbow = LuffyStyle.ElbowBend(50 + 14 * pump),
			LeftWrist = LuffyStyle.AnglesDeg(0, 18, -12),
			RightHip = LuffyStyle.AnglesDeg(90 + 4 * pump, 0, 26 + 2 * pump),
			RightKnee = LuffyStyle.KneeBend(96 + 8 * pump),
			RightAnkle = LuffyStyle.AnglesDeg(28 + 4 * pump, 0, -10),
			LeftHip = LuffyStyle.AnglesDeg(92 + 4 * pump, 0, -28 - 2 * pump),
			LeftKnee = LuffyStyle.KneeBend(100 + 8 * pump),
			LeftAnkle = LuffyStyle.AnglesDeg(28 + 4 * pump, 0, 10),
		}
	elseif elapsed < tHoldEnd then
		local snapDur = math.max(0.04, dur * 0.10)
		local snapU = LuffyStyle.EaseOutQuint(math.clamp((elapsed - tPumpEnd) / snapDur, 0, 1))
		return lerpPoseMap(squatPose, burstPose, snapU)
	else
		local recU = LuffyStyle.EaseInOutSine(math.clamp((elapsed - tHoldEnd) / math.max(0.06, dur - tHoldEnd), 0, 1))
		return lerpPoseMap(burstPose, LuffyStyle.Idle(nil, elapsed), recU)
	end
end

function LuffyStyle.GetGomuYariPose(_j: any, elapsed: number, windup: number?, totalDur: number?): PoseMap
	local hang = math.max(0.08, windup or 0.14)
	local dur = math.max(hang + 0.22, totalDur or 0.56)
	local recStart = math.max(hang + 0.16, dur - 0.18)

	local tuckPose: PoseMap = {
		Root = CFrame.new(0, 0.14, 0) * LuffyStyle.AnglesDeg(-10, 0, 0),
		Waist = LuffyStyle.AnglesDeg(-10, 0, 0),
		Neck = LuffyStyle.AnglesDeg(-22, 0, 0),
		RightShoulder = LuffyStyle.AnglesDeg(-30, -14, 42),
		RightElbow = LuffyStyle.ElbowBend(44),
		LeftShoulder = LuffyStyle.AnglesDeg(-30, 14, -42),
		LeftElbow = LuffyStyle.ElbowBend(44),
		RightHip = LuffyStyle.AnglesDeg(78, 0, -4),
		RightKnee = LuffyStyle.KneeBend(98),
		RightAnkle = LuffyStyle.AnglesDeg(-20, 0, 0),
		LeftHip = LuffyStyle.AnglesDeg(78, 0, 4),
		LeftKnee = LuffyStyle.KneeBend(98),
		LeftAnkle = LuffyStyle.AnglesDeg(-20, 0, 0),
	}

	local spearPose: PoseMap = {
		Root = CFrame.new(0, 0.18, 0) * LuffyStyle.AnglesDeg(12, 0, 0),
		Waist = LuffyStyle.AnglesDeg(6, 0, 0),
		Neck = LuffyStyle.AnglesDeg(-36, 0, 0),
		RightShoulder = LuffyStyle.AnglesDeg(-24, -18, 56),
		RightElbow = LuffyStyle.ElbowBend(18),
		LeftShoulder = LuffyStyle.AnglesDeg(-24, 18, -56),
		LeftElbow = LuffyStyle.ElbowBend(18),
		RightHip = LuffyStyle.AnglesDeg(6, 0, -4.5),
		RightKnee = LuffyStyle.KneeBend(0),
		RightAnkle = LuffyStyle.AnglesDeg(-24, 0, 0),
		LeftHip = LuffyStyle.AnglesDeg(6, 0, 4.5),
		LeftKnee = LuffyStyle.KneeBend(0),
		LeftAnkle = LuffyStyle.AnglesDeg(-24, 0, 0),
	}

	if elapsed < hang then
		local t = LuffyStyle.EaseOutCubic(math.clamp(elapsed / math.max(0.04, hang * 0.72), 0, 1))
		return lerpPoseMap(LuffyStyle.Idle(nil, elapsed), tuckPose, t)
	elseif elapsed < recStart then
		local snapU = LuffyStyle.EaseOutQuint(math.clamp((elapsed - hang) / 0.032, 0, 1))
		return lerpPoseMap(tuckPose, spearPose, snapU)
	else
		local recU = LuffyStyle.EaseInOutSine(math.clamp((elapsed - recStart) / math.max(0.06, dur - recStart), 0, 1))
		return lerpPoseMap(spearPose, LuffyStyle.Idle(nil, elapsed), recU)
	end
end

function LuffyStyle.GetSkillImpactPose(_j: any, skillId: string): PoseMap
	if skillId == "GomuPistol" or skillId == "GomuBazooka" then
		local _, fire = LuffyStyle.GetSkillKeyframes(nil, skillId, os.clock())
		return fire
	end
	return LuffyStyle.Idle(nil, os.clock())
end

return LuffyStyle
