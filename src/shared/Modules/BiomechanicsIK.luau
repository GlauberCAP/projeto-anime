--!strict
-- BiomechanicsIK.luau
-- Motor biomecânico R15 de Cinemática Inversa (2-Bone Leg IK) e Cinemática Direta (FK) com
-- fixação real de pés no solo (zero foot sliding), nivelamento de tornozelos paralelo ao piso,
-- resolução exata da altura pélvica (zero flutuação sem alterar Humanoid.HipHeight) e cadeia
-- cinemática superior integrada (quadril -> cintura -> ombros -> cotovelos -> punhos -> cabeça).

export type PoseMap = { [string]: CFrame }

export type RigDimensions = {
	RootC0: CFrame,
	RootC1Inv: CFrame,
	RightHipC0: CFrame,
	RightHipC1Inv: CFrame,
	RightKneeC0: CFrame,
	RightKneeC1Inv: CFrame,
	RightAnkleC0: CFrame,
	RightAnkleC1Inv: CFrame,
	LeftHipC0: CFrame,
	LeftHipC1Inv: CFrame,
	LeftKneeC0: CFrame,
	LeftKneeC1Inv: CFrame,
	LeftAnkleC0: CFrame,
	LeftAnkleC1Inv: CFrame,
	RightFootHalfY: number,
	LeftFootHalfY: number,
	RightAnkleToSole: number,
	LeftAnkleToSole: number,
	RightThighLen: number,
	RightShinLen: number,
	LeftThighLen: number,
	LeftShinLen: number,
	RightHipX: number,
	LeftHipX: number,
	NeutralFloorY: number,
	RestPelvisToFloor: number,
	Measured: boolean,
}

export type LocomotionInput = {
	Phase: number, -- Fase contínua em ciclos [0, ∞) (cada 1.0 = ciclo completo: 1 passo dir + 1 passo esq)
	FlatSpeed: number,
	RunAlpha: number, -- 0 = Walk, 1 = Run
	MoveDirLocal: Vector3, -- Direção horizontal local no espaço do HRP (+X direita, -Z frente)
	AccelForward: number, -- Aceleração horizontal escalar (studs/s², + acelerando, - freando)
	YawRate: number, -- Taxa angular de curva (rad/s)
	GroundPitchRad: number, -- Inclinação do terreno sob o personagem (rad)
	UpperStyle: string, -- "Standard" | "Shinobi" | "Greatsword" | "Parkour"
	Now: number,
}

local BiomechanicsIK = {}

local TWO_PI = math.pi * 2

local function smoothStep(t: number): number
	local c = math.clamp(t, 0, 1)
	return c * c * (3 - 2 * c)
end

local function anglesDeg(rx: number, ry: number, rz: number): CFrame
	return CFrame.Angles(math.rad(rx), math.rad(ry), math.rad(rz))
end

local function elbowBend(deg: number): CFrame
	return CFrame.Angles(math.rad(deg), 0, 0)
end

local function kneeBend(deg: number): CFrame
	return CFrame.Angles(math.rad(-deg), 0, 0)
end

local function readMotorCFrames(joint: Instance?): (CFrame, CFrame)
	if joint and joint:IsA("Motor6D") then
		return joint.C0, joint.C1:Inverse()
	end
	if joint and joint:IsA("AnimationConstraint") then
		local a0 = joint.Attachment0
		local a1 = joint.Attachment1
		local c0 = if a0 then a0.CFrame else CFrame.identity
		local c1Inv = if a1 then a1.CFrame:Inverse() else CFrame.identity
		return c0, c1Inv
	end
	return CFrame.identity, CFrame.identity
end

-- Mede as proporções reais do avatar R15 diretamente dos Motor6Ds/AnimationConstraints e Humanoid.HipHeight.
-- Funciona automaticamente para qualquer escala (R15 clássico, Rthro, alto, baixo ou dummy).
function BiomechanicsIK.MeasureRigDimensions(
	character: Model,
	humanoid: Humanoid,
	rootPart: BasePart,
	joints: { [string]: Instance }
): RigDimensions
	local rC0, rC1Inv = readMotorCFrames(joints.Root)
	local rhC0, rhC1Inv = readMotorCFrames(joints.RightHip)
	local rkC0, rkC1Inv = readMotorCFrames(joints.RightKnee)
	local raC0, raC1Inv = readMotorCFrames(joints.RightAnkle)
	local lhC0, lhC1Inv = readMotorCFrames(joints.LeftHip)
	local lkC0, lkC1Inv = readMotorCFrames(joints.LeftKnee)
	local laC0, laC1Inv = readMotorCFrames(joints.LeftAnkle)

	local rFoot = character:FindFirstChild("RightFoot") :: BasePart?
	local lFoot = character:FindFirstChild("LeftFoot") :: BasePart?
	local rFootHalfY = if rFoot then rFoot.Size.Y * 0.5 else 0.15
	local lFootHalfY = if lFoot then lFoot.Size.Y * 0.5 else 0.15

	-- Calcula comprimentos reais de coxa e canela no espaço neutro (Transform = identity)
	local lowerNeutral = rC0 * rC1Inv

	local rHipPivot = (lowerNeutral * rhC0).Position
	local rUpperNeutral = lowerNeutral * rhC0 * rhC1Inv
	local rKneePivot = (rUpperNeutral * rkC0).Position
	local rLowerNeutral = rUpperNeutral * rkC0 * rkC1Inv
	local rAnklePivot = (rLowerNeutral * raC0).Position
	local rFootNeutral = rLowerNeutral * raC0 * raC1Inv
	local rSoleNeutralY = (rFootNeutral * Vector3.new(0, -rFootHalfY, 0)).Y

	local lHipPivot = (lowerNeutral * lhC0).Position
	local lUpperNeutral = lowerNeutral * lhC0 * lhC1Inv
	local lKneePivot = (lUpperNeutral * lkC0).Position
	local lLowerNeutral = lUpperNeutral * lkC0 * lkC1Inv
	local lAnklePivot = (lLowerNeutral * laC0).Position
	local lFootNeutral = lLowerNeutral * laC0 * laC1Inv
	local lSoleNeutralY = (lFootNeutral * Vector3.new(0, -lFootHalfY, 0)).Y

	local rThighLen = math.max(0.45, (rKneePivot - rHipPivot).Magnitude)
	local rShinLen = math.max(0.45, (rAnklePivot - rKneePivot).Magnitude)
	local lThighLen = math.max(0.45, (lKneePivot - lHipPivot).Magnitude)
	local lShinLen = math.max(0.45, (lAnklePivot - lKneePivot).Magnitude)

	-- Altura exata do plano do chão no espaço local do HumanoidRootPart
	local hrpFloorY = -(rootPart.Size.Y * 0.5 + humanoid.HipHeight)
	-- Se o rig estiver recém-criado com HipHeight ainda estabilizando, usa o menor valor consistente com a sola neutra
	local neutralSoleY = math.min(rSoleNeutralY, lSoleNeutralY)
	local floorY = if math.abs(hrpFloorY - neutralSoleY) <= 0.85 then hrpFloorY else neutralSoleY

	return {
		RootC0 = rC0,
		RootC1Inv = rC1Inv,
		RightHipC0 = rhC0,
		RightHipC1Inv = rhC1Inv,
		RightKneeC0 = rkC0,
		RightKneeC1Inv = rkC1Inv,
		RightAnkleC0 = raC0,
		RightAnkleC1Inv = raC1Inv,
		LeftHipC0 = lhC0,
		LeftHipC1Inv = lhC1Inv,
		LeftKneeC0 = lkC0,
		LeftKneeC1Inv = lkC1Inv,
		LeftAnkleC0 = laC0,
		LeftAnkleC1Inv = laC1Inv,
		RightFootHalfY = rFootHalfY,
		LeftFootHalfY = lFootHalfY,
		RightAnkleToSole = math.max(0.12, rAnklePivot.Y - rSoleNeutralY),
		LeftAnkleToSole = math.max(0.12, lAnklePivot.Y - lSoleNeutralY),
		RightThighLen = rThighLen,
		RightShinLen = rShinLen,
		LeftThighLen = lThighLen,
		LeftShinLen = lShinLen,
		RightHipX = rHipPivot.X,
		LeftHipX = lHipPivot.X,
		NeutralFloorY = floorY,
		RestPelvisToFloor = math.max(1.2, ((rHipPivot.Y + lHipPivot.Y) * 0.5) - floorY),
		Measured = joints.RightHip ~= nil and joints.RightKnee ~= nil and joints.RightAnkle ~= nil,
	}
end

-- Calcula a posição exata da sola de cada pé via Cinemática Direta (FK) no espaço do HumanoidRootPart.
local function computeLegFK(
	lowerCF: CFrame,
	hipC0: CFrame,
	hipC1Inv: CFrame,
	kneeC0: CFrame,
	kneeC1Inv: CFrame,
	ankleC0: CFrame,
	ankleC1Inv: CFrame,
	footHalfY: number,
	hipT: CFrame,
	kneeT: CFrame,
	ankleT: CFrame
): (Vector3, CFrame)
	local upperLegCF = lowerCF * hipC0 * hipT * hipC1Inv
	local lowerLegCF = upperLegCF * kneeC0 * kneeT * kneeC1Inv
	local footCF = lowerLegCF * ankleC0 * ankleT * ankleC1Inv
	local solePos = footCF * Vector3.new(0, -footHalfY, 0)
	return solePos, lowerLegCF
end

-- Estabiliza tornozelos planos no piso e resolve a altura exata do Root.Y por FK para eliminar flutuação
-- em poses apoiadas no solo (Idle de todos os 10 personagens e Landing), sem mexer em Humanoid.HipHeight.
function BiomechanicsIK.ApplyGroundContact(
	dims: RigDimensions,
	pose: PoseMap,
	flattenAnklesWeight: number?,
	groundPitchRad: number?
): PoseMap
	if not dims.Measured then
		return pose
	end

	local rootT = pose.Root or CFrame.identity
	local rHipT = pose.RightHip or CFrame.identity
	local rKneeT = pose.RightKnee or CFrame.identity
	local rAnkleT = pose.RightAnkle or CFrame.identity
	local lHipT = pose.LeftHip or CFrame.identity
	local lKneeT = pose.LeftKnee or CFrame.identity
	local lAnkleT = pose.LeftAnkle or CFrame.identity

	local lowerCF = dims.RootC0 * rootT * dims.RootC1Inv
	local flatW = math.clamp(flattenAnklesWeight or 0.85, 0, 1)
	local slopeCF = CFrame.Angles(groundPitchRad or 0, 0, 0)

	-- 1) Nivelamento anatômico dos tornozelos: mantém as solas paralelas ao chão (elimina "ponta de bailarina" no Idle)
	if flatW > 0.01 then
		local _, rLowerCF = computeLegFK(
			lowerCF,
			dims.RightHipC0,
			dims.RightHipC1Inv,
			dims.RightKneeC0,
			dims.RightKneeC1Inv,
			dims.RightAnkleC0,
			dims.RightAnkleC1Inv,
			dims.RightFootHalfY,
			rHipT,
			rKneeT,
			rAnkleT
		)
		local _, lLowerCF = computeLegFK(
			lowerCF,
			dims.LeftHipC0,
			dims.LeftHipC1Inv,
			dims.LeftKneeC0,
			dims.LeftKneeC1Inv,
			dims.LeftAnkleC0,
			dims.LeftAnkleC1Inv,
			dims.LeftFootHalfY,
			lHipT,
			lKneeT,
			lAnkleT
		)

		-- Preserva o yaw natural da perna mas zera o pitch/roll do pé em relação ao solo
		local rLegFwd = Vector3.new(rLowerCF.LookVector.X, 0, rLowerCF.LookVector.Z)
		local rFootWorldRot = if rLegFwd.Magnitude > 0.05
			then CFrame.lookAt(Vector3.zero, rLegFwd.Unit) * slopeCF
			else slopeCF
		local rDesiredAnkle = (rLowerCF.Rotation * dims.RightAnkleC0.Rotation):Inverse() * rFootWorldRot * dims.RightAnkleC1Inv.Rotation:Inverse()

		local lLegFwd = Vector3.new(lLowerCF.LookVector.X, 0, lLowerCF.LookVector.Z)
		local lFootWorldRot = if lLegFwd.Magnitude > 0.05
			then CFrame.lookAt(Vector3.zero, lLegFwd.Unit) * slopeCF
			else slopeCF
		local lDesiredAnkle = (lLowerCF.Rotation * dims.LeftAnkleC0.Rotation):Inverse() * lFootWorldRot * dims.LeftAnkleC1Inv.Rotation:Inverse()

		rAnkleT = rAnkleT:Lerp(rDesiredAnkle, flatW)
		lAnkleT = lAnkleT:Lerp(lDesiredAnkle, flatW)
		pose.RightAnkle = rAnkleT
		pose.LeftAnkle = lAnkleT
	end

	-- 2) Resolve Root.Y exato para que o pé de apoio mais baixo encoste exatamente em NeutralFloorY (0 flutuação / 0 afundamento)
	local rSolePos = computeLegFK(
		lowerCF,
		dims.RightHipC0,
		dims.RightHipC1Inv,
		dims.RightKneeC0,
		dims.RightKneeC1Inv,
		dims.RightAnkleC0,
		dims.RightAnkleC1Inv,
		dims.RightFootHalfY,
		rHipT,
		rKneeT,
		rAnkleT
	)
	local lSolePos = computeLegFK(
		lowerCF,
		dims.LeftHipC0,
		dims.LeftHipC1Inv,
		dims.LeftKneeC0,
		dims.LeftKneeC1Inv,
		dims.LeftAnkleC0,
		dims.LeftAnkleC1Inv,
		dims.LeftFootHalfY,
		lHipT,
		lKneeT,
		lAnkleT
	)

	local lowestSoleY = math.min(rSolePos.Y, lSolePos.Y)
	local deltaY = dims.NeutralFloorY - lowestSoleY
	-- Corrige suavemente preservando limites seguros (nunca deforma o rig em poses extremas)
	local clampedDeltaY = math.clamp(deltaY, -0.85, 0.45)
	pose.Root = CFrame.new(rootT.Position.X, rootT.Position.Y + clampedDeltaY, rootT.Position.Z) * rootT.Rotation
	return pose
end

-- Solver analítico fechado de 2 ossos (Lei dos Cossenos) para perna R15 no plano sagital/lateral.
-- Recebe o vetor do pivô do quadril até o alvo do tornozelo no espaço do LowerTorso.
-- Retorna (hipTransform, kneeTransform, ankleWorldHintPitchDeg).
local function solveTwoBoneLegLocal(
	hipToAnkleLocal: Vector3,
	thighLen: number,
	shinLen: number,
	footYawOffsetDeg: number
): (CFrame, CFrame)
	-- Em R15, o eixo natural da perna estendida aponta para -Y, frente é -Z, direita é +X.
	-- Decompõe em abdução lateral (roll Z) + plano sagital (pitch X + flexão de joelho -X).
	local lateralX = hipToAnkleLocal.X
	local downY = math.max(0.18, -hipToAnkleLocal.Y)
	local backZ = hipToAnkleLocal.Z -- negativo = pé à frente; positivo = pé atrás

	-- Roll lateral suave para acompanhar abdução/strafe
	local rollRad = math.clamp(math.atan2(lateralX, downY), math.rad(-32), math.rad(32))
	local planarDown = math.sqrt(downY * downY + lateralX * lateralX)
	local distRaw = math.sqrt(planarDown * planarDown + backZ * backZ)

	-- Soft-clamp anti-pop: nunca estica a 100% rígido (mantém flexão mínima anatômica suave)
	local maxReach = (thighLen + shinLen) * 0.992
	local minReach = math.abs(thighLen - shinLen) + 0.14
	local dist = math.clamp(distRaw, minReach, maxReach)

	-- Lei dos Cossenos:
	-- alpha = ângulo da coxa em relação à linha quadril->tornozelo (para frente: +X em R15)
	-- beta  = ângulo interno no joelho (flexão = pi - beta)
	local cosAlpha = math.clamp((thighLen * thighLen + dist * dist - shinLen * shinLen) / (2 * thighLen * dist), -1, 1)
	local cosBeta = math.clamp((thighLen * thighLen + shinLen * shinLen - dist * dist) / (2 * thighLen * shinLen), -1, 1)

	local alpha = math.acos(cosAlpha)
	local kneeFlexRad = math.clamp(math.pi - math.acos(cosBeta), math.rad(4), math.rad(132))

	-- Ângulo da linha quadril->tornozelo a partir de -Y para frente (-Z):
	-- Se backZ < 0 (pé na frente), forwardAngle > 0 (+rx gira a perna para frente em R15!)
	local forwardAngle = math.atan2(-backZ, planarDown)
	local hipPitchRad = forwardAngle + alpha

	local hipT = CFrame.Angles(0, math.rad(footYawOffsetDeg), rollRad) * CFrame.Angles(hipPitchRad, 0, 0)
	local kneeT = CFrame.Angles(-kneeFlexRad, 0, 0)
	return hipT, kneeT
end

-- Calcula trajetória de 1 pé com trava real no solo (velocidade linear constante durante o apoio = 0 foot sliding)
-- e arco parabólico limpo durante o balanço (swing).
-- u ∈ [0, 1): 0.0 = ataque de calcanhar (heel strike), [0, stanceDuty] = apoio travado no chão, [stanceDuty, 1) = voo/balanço.
local function sampleFootTrajectory(
	u: number,
	stanceDuty: number,
	strideSpan: number,
	liftHeight: number,
	runAlpha: number
): (number, number, number, number)
	-- Retorna: (horizAlongMove [-half..+half], liftY [>= 0], footPitchDeg, stanceWeight [0..1])
	-- Convenção: horizAlongMove > 0 significa pé À FRENTE na direção de movimento; < 0 significa pé ATRÁS.
	local halfSpan = strideSpan * 0.5

	if u < stanceDuty then
		-- FASE DE APOIO (STANCE): movimento linear PERFEITO de +halfSpan até -halfSpan!
		-- Como d(horiz)/du é constante, a velocidade do pé em relação ao solo no mundo é ZERO (sem deslizamento!).
		local s = u / stanceDuty
		local horiz = halfSpan * (1 - 2 * s)
		local liftY = 0
		local footPitchDeg = 0

		-- Rolamento anatômico do pé no chão:
		-- 0..16%: calcanhar toca primeiro e abaixa a ponta suavemente
		-- 16..74%: sola totalmente plana e firme no solo
		-- 74..100%: calcanhar levanta empurrando o corpo com os dedos (toe-off)
		if s < 0.16 then
			local hs = 1 - smoothStep(s / 0.16)
			footPitchDeg = (12 - runAlpha * 4) * hs
			liftY = 0.015 * hs
		elseif s > 0.74 then
			local to = smoothStep((s - 0.74) / 0.26)
			footPitchDeg = -(18 + runAlpha * 20) * to
			liftY = (0.04 + runAlpha * 0.08) * to
		end

		local stanceWeight = 1 - smoothStep((s - 0.85) / 0.15) * 0.35
		return horiz, liftY, footPitchDeg, stanceWeight
	else
		-- FASE DE BALANÇO (SWING): recolhe o joelho com força, passa sob o quadril e desacelera para o próximo apoio
		local sw = (u - stanceDuty) / math.max(0.01, 1 - stanceDuty)
		-- Curva de avanço com leve antecipação (rápido na saída de trás, pousa firme à frente)
		local adv = smoothStep(sw)
		local horiz = -halfSpan + strideSpan * adv

		-- Arco vertical assimétrico: sobe rápido após o impulso (evita arrastar o pé) e desce controlado
		local arc = math.sin(math.pow(sw, 0.84) * math.pi)
		local liftY = liftHeight * arc

		-- Pitch do tornozelo no ar: ponta relaxada na saída -> neutra no meio -> prepara calcanhar antes do toque
		local footPitchDeg: number
		if sw < 0.35 then
			local t = sw / 0.35
			footPitchDeg = -(18 + runAlpha * 20) * (1 - t) - 10 * t
		elseif sw < 0.75 then
			local t = (sw - 0.35) / 0.40
			footPitchDeg = -10 * (1 - t) + 2 * t
		else
			local t = (sw - 0.75) / 0.25
			footPitchDeg = 2 + ((10 - runAlpha * 4) * smoothStep(t))
		end

		return horiz, liftY, footPitchDeg, 0
	end
end

-- Calcula distância de ciclo e abertura anatômica calibradas para a escala real do Roblox R15
-- (WalkSpeed 16 / SprintSpeed 24): cadência natural de anime arena (~1.9 ciclos/s no Walk, ~2.25 ciclos/s no Run)
-- com abertura sempre dentro do alcance confortável da perna (sem hiperextensão nem "pernas aceleradas").
function BiomechanicsIK.GetCycleDistance(dims: RigDimensions, runAlpha: number, flatSpeed: number): (number, number, number)
	local r = math.clamp(runAlpha, 0, 1)
	local legTotal = dims.RightThighLen + dims.RightShinLen
	local legScale = math.clamp(legTotal / 1.75, 0.75, 1.45)

	-- Duty cycle (fração do ciclo com cada pé plantado no chão):
	-- Walk: 0.50 (contato contínuo limpo sem flutuação)
	-- Run:  0.36 (impulso explosivo + fase real de voo atlético entre passadas)
	local stanceDuty = 0.50 - r * 0.14

	-- Comprimento da passada mantido dentro da envoltória anatômica real do triângulo 2-bone IK
	local speedFactor = math.clamp(flatSpeed / (16 + r * 8), 0.30, 1.25)
	local baseSpan = (1.96 + r * 0.44) * legScale
	local maxSafeSpan = legTotal * (1.16 + r * 0.24)
	local strideSpan = math.min(maxSafeSpan, baseSpan * (0.55 + 0.45 * speedFactor))

	-- Distância por ciclo completo (2 passos) calibrada para cadência natural e estável na escala R15
	local cycleDistance = (8.4 + r * 2.2) * legScale
	return cycleDistance, strideSpan, stanceDuty
end

-- Constrói a pose completa de locomoção no solo (15 juntas R15 coordenadas) usando IK real nas pernas
-- e cadeia superior acoplada (quadril -> cintura -> ombros -> cotovelos -> punhos -> pescoço).
function BiomechanicsIK.SolveGroundLocomotion(
	dims: RigDimensions,
	inp: LocomotionInput,
	outPose: PoseMap?
): PoseMap
	local pose: PoseMap = outPose or {}
	local r = math.clamp(inp.RunAlpha, 0, 1)
	local spd = math.max(0, inp.FlatSpeed)
	local cyclePhase = inp.Phase % 1.0 -- [0, 1)
	local rightU = cyclePhase
	local leftU = (cyclePhase + 0.5) % 1.0

	-- Direção de deslocamento no espaço local do HumanoidRootPart (-Z = frente, +X = direita)
	local localMove = inp.MoveDirLocal
	local flatMove = Vector3.new(localMove.X, 0, localMove.Z)
	local moveUnit = if flatMove.Magnitude > 0.05 then flatMove.Unit else Vector3.new(0, 0, -1)
	local fwdComp = -moveUnit.Z -- +1 frente, -1 trás
	local strafeComp = moveUnit.X -- +1 direita, -1 esquerda
	local isBackward = fwdComp < -0.25

	-- Comprimento de passada e duty cycle fisicamente acoplados à velocidade real (ZERO foot sliding)
	local _, strideSpan, stanceDuty = BiomechanicsIK.GetCycleDistance(dims, r, spd)
	-- Reduz levemente a passada em recuo/strafe lateral para manter equilíbrio marcial natural
	local dirSpanMult = 0.82 + 0.18 * math.max(0, fwdComp)
	local effectiveSpan = strideSpan * dirSpanMult

	local liftHeight = (0.34 + r * 0.52) * math.clamp((dims.RightThighLen + dims.RightShinLen) / 1.75, 0.8, 1.3)

	-- Amostra trajetória travada no chão de cada pé
	local rHoriz, rLift, rFootPitch, rStanceW = sampleFootTrajectory(rightU, stanceDuty, effectiveSpan, liftHeight, r)
	local lHoriz, lLift, lFootPitch, lStanceW = sampleFootTrajectory(leftU, stanceDuty, effectiveSpan, liftHeight, r)

	-- Sinal de ciclo contínuo para coordenação orgânica de quadril, cintura e braços
	-- rightU = 0 → pé direito tocando na frente; rightU = 0.25 → pé direito no meio do apoio; rightU = 0.5 → pé esquerdo na frente
	local radPhase = cyclePhase * TWO_PI
	local strideCos = math.cos(radPhase) -- +1 quando direito está à frente, -1 quando esquerdo está à frente
	local strideSin = math.sin(radPhase) -- +1 quando direito está no mid-stance, -1 quando esquerdo está no mid-stance
	local doubleCos = math.cos(radPhase * 2) -- +1 nos extremos de passada (heel-strike), -1 nos mid-stances

	-- 1) PELVE (ROOT): transferência real de peso sobre a perna apoiada + curva vertical correta (NÃO invertida!)
	--    • Walk (pêndulo invertido): MAIS ALTO no mid-stance (doubleCos = -1), MAIS BAIXO nos extremos (doubleCos = +1)
	--    • Run (mola elástica): MAIS BAIXO no mid-stance absorvendo carga, MAIS ALTO no voo (doubleCos = +1)
	local walkDropBase = -0.14
	local runDropBase = -0.26
	local walkOsc = -doubleCos * 0.055 -- -0.085 no mid-stance, -0.195 nos extremos (zero hiperextensão!)
	local runOsc = doubleCos * 0.130 -- -0.130 no voo, -0.390 na compressão de apoio!
	local pelvisY = (walkDropBase + walkOsc) * (1 - r) + (runDropBase + runOsc) * r

	-- Transferência lateral real de peso: quando pé direito está no mid-stance (strideSin > 0), pelve desliza para +X!
	local weightShiftX = strideSin * (0.095 - r * 0.035) * math.clamp(spd / 12, 0.3, 1.0)
	-- Queda pélvica anatômica (Trendelenburg sutil): lado da perna suspensa abaixa levemente
	local pelvisRollDeg = -strideSin * (3.4 + r * 1.4)

	-- Inclinação dinâmica por aceleração, velocidade e direção (nunca inclina à frente andando de costas!)
	local accelPitchDeg = math.clamp(-inp.AccelForward * 0.16, -6.5, 5.0)
	local baseForwardLean = if isBackward
		then (3.5 + r * 3.5)
		else -(4.5 + r * 12.5 + math.clamp((spd - 16) * 0.32, 0, 5.0))
	if inp.UpperStyle == "Shinobi" and r > 0.35 and not isBackward then
		baseForwardLean -= r * 10.0
	elseif inp.UpperStyle == "Greatsword" and r > 0.35 and not isBackward then
		baseForwardLean -= r * 4.0
	end
	local pelvisPitchDeg = baseForwardLean + accelPitchDeg * (if isBackward then -0.4 else 1.0)

	-- Rotação pélvica (yaw) acompanhando a perna que avança + ângulo natural de strafe
	local strafePelvisYaw = -strafeComp * (16 + r * 8) * (1 - math.abs(fwdComp) * 0.55)
	local dirYawSign = if isBackward then -1 else 1
	local pelvisYawDeg = strafePelvisYaw + strideCos * (6.5 + r * 5.0) * dirYawSign

	-- Inclinação centrípeta natural em curvas
	local spdFactor = math.clamp(spd / 24, 0, 1.25)
	local turnBankDeg = math.clamp(inp.YawRate * 1.65 * spdFactor, -11.5, 11.5)
	local turnLeadYawDeg = math.clamp(inp.YawRate * 1.80 * spdFactor, -12.0, 12.0)

	local totalPelvisRoll = pelvisRollDeg + turnBankDeg * 0.60 - strafeComp * (3.5 + r * 3.5)
	local rootT = CFrame.new(weightShiftX, pelvisY, 0) * anglesDeg(pelvisPitchDeg, pelvisYawDeg, totalPelvisRoll)
	local lowerCF = dims.RootC0 * rootT * dims.RootC1Inv

	-- 2) RESOLUÇÃO EXATA 2-BONE IK DAS PERNAS NO ESPAÇO DO LOWERTORSO
	local rFloorAnkleY = dims.NeutralFloorY + dims.RightAnkleToSole
	local lFloorAnkleY = dims.NeutralFloorY + dims.LeftAnkleToSole

	-- Afastamento lateral natural dos pés (evita pernas se cruzando no centro durante caminhada/strafe)
	local stanceWidthMult = 0.94 + (1 - r) * 0.08
	local rBaseX = dims.RightHipX * stanceWidthMult
	local lBaseX = dims.LeftHipX * stanceWidthMult
	-- Em deslocamento lateral puro (strafe no ShiftLock), escalona levemente em Z para os pés nunca atravessarem um ao outro
	local strafeAmt = math.abs(strafeComp) * (1 - math.abs(fwdComp) * 0.65)
	local rStaggerZ = if strafeComp >= 0 then -0.24 * strafeAmt else 0.24 * strafeAmt
	local lStaggerZ = -rStaggerZ

	-- Alvos exatos dos tornozelos no espaço do HumanoidRootPart
	-- moveUnit aponta na direção do deslocamento: +horiz está à frente na direção de moveUnit!
	local rTargetHRP = Vector3.new(
		rBaseX + moveUnit.X * rHoriz,
		rFloorAnkleY + rLift + math.sin(inp.GroundPitchRad) * (-moveUnit.Z * rHoriz),
		rStaggerZ + moveUnit.Z * rHoriz
	)
	local lTargetHRP = Vector3.new(
		lBaseX + moveUnit.X * lHoriz,
		lFloorAnkleY + lLift + math.sin(inp.GroundPitchRad) * (-moveUnit.Z * lHoriz),
		lStaggerZ + moveUnit.Z * lHoriz
	)

	-- Posição atual dos pivôs dos quadris no espaço do HRP após inclinar/mover a pelve
	local rHipWorld = (lowerCF * dims.RightHipC0).Position
	local lHipWorld = (lowerCF * dims.LeftHipC0).Position

	-- Converte vetor Hip -> AnkleTarget para o espaço rotacionado do LowerTorso
	local rVecLocal = lowerCF:VectorToObjectSpace(rTargetHRP - rHipWorld)
	local lVecLocal = lowerCF:VectorToObjectSpace(lTargetHRP - lHipWorld)

	-- Leve rotação externa anatômica dos pés (toe-out natural ~3-5°) + orientação de strafe
	local footYawR = -3.5 - strafeComp * 8
	local footYawL = 3.5 - strafeComp * 8

	local rHipT, rKneeT = solveTwoBoneLegLocal(rVecLocal, dims.RightThighLen, dims.RightShinLen, footYawR)
	local lHipT, lKneeT = solveTwoBoneLegLocal(lVecLocal, dims.LeftThighLen, dims.LeftShinLen, footYawL)

	-- 3) ESTABILIZAÇÃO EXATA DOS TORNOZELOS (sola paralela ao chão no apoio + heel-strike/toe-off orgânicos)
	local rUpperCF = lowerCF * dims.RightHipC0 * rHipT * dims.RightHipC1Inv
	local rLowerCF = rUpperCF * dims.RightKneeC0 * rKneeT * dims.RightKneeC1Inv
	local lUpperCF = lowerCF * dims.LeftHipC0 * lHipT * dims.LeftHipC1Inv
	local lLowerCF = lUpperCF * dims.LeftKneeC0 * lKneeT * dims.LeftKneeC1Inv

	-- Orientação desejada de cada pé no espaço do HRP (alinhada ao chão + pitch anatômico de passo + terreno)
	-- Em recuo (andando de costas), o contato inicial atrás acontece pela ponta do pé em vez do calcanhar
	local footPitchMult = if isBackward then -0.55 elseif strafeAmt > 0.55 then 0.35 else 1.0
	local rFootTargetRot = CFrame.Angles(0, math.rad(footYawR), 0) * CFrame.Angles(math.rad(rFootPitch * footPitchMult) + inp.GroundPitchRad, 0, 0)
	local lFootTargetRot = CFrame.Angles(0, math.rad(footYawL), 0) * CFrame.Angles(math.rad(lFootPitch * footPitchMult) + inp.GroundPitchRad, 0, 0)

	local rAnkleT = (rLowerCF.Rotation * dims.RightAnkleC0.Rotation):Inverse() * rFootTargetRot * dims.RightAnkleC1Inv.Rotation:Inverse()
	local lAnkleT = (lLowerCF.Rotation * dims.LeftAnkleC0.Rotation):Inverse() * lFootTargetRot * dims.LeftAnkleC1Inv.Rotation:Inverse()

	-- 4) CORREÇÃO FINAL DE CONTATO DE SOLO (elimina qualquer fração restante de flutuação no apoio)
	--    Aplica apenas quando pelo menos um pé está apoiado (rStanceW ou lStanceW > 0), mantendo a fase de voo livre no Run!
	local maxStance = math.max(rStanceW, lStanceW)
	if maxStance > 0.05 then
		local rFootCF = rLowerCF * dims.RightAnkleC0 * rAnkleT * dims.RightAnkleC1Inv
		local lFootCF = lLowerCF * dims.LeftAnkleC0 * lAnkleT * dims.LeftAnkleC1Inv
		local rSoleY = (rFootCF * Vector3.new(0, -dims.RightFootHalfY, 0)).Y
		local lSoleY = (lFootCF * Vector3.new(0, -dims.LeftFootHalfY, 0)).Y
		local supportSoleY = if rStanceW >= lStanceW then rSoleY else lSoleY
		local groundFixY = math.clamp((dims.NeutralFloorY - supportSoleY) * maxStance, -0.35, 0.25)
		rootT = CFrame.new(rootT.Position.X, rootT.Position.Y + groundFixY, rootT.Position.Z) * rootT.Rotation
	end

	-- 5) CADEIA CINEMÁTICA SUPERIOR INTEGRADA (Waist -> Neck -> Shoulders -> Elbows -> Wrists)
	--    Com ação sobreposta (follow-through): quadril lidera -> cintura contra-rotaciona -> ombros -> cotovelos -> punhos
	local waistLagCos = math.cos(radPhase - 0.14)
	local armCos = math.cos(radPhase - 0.20) -- Em fase com perna oposta: quando pé direito está à frente (+1), braço direito vai para trás (-1)!
	local elbowCos = math.cos(radPhase - 0.38)
	local wristCos = math.cos(radPhase - 0.58)

	local waistPitchDeg: number
	if isBackward then
		waistPitchDeg = -4.0 - r * 3.0
	elseif inp.UpperStyle == "Shinobi" then
		waistPitchDeg = -5.5 - r * 24.0
	elseif inp.UpperStyle == "Greatsword" then
		waistPitchDeg = -5.5 - r * 18.0
	else
		waistPitchDeg = -4.0 - r * 15.0 + accelPitchDeg * 0.55
	end

	-- Contra-rotação de cintura (mantém o tronco equilibrado em S-curve com o quadril)
	local waistCounterYaw = -strafePelvisYaw * 0.82 - waistLagCos * (9.5 + r * 7.5) * dirYawSign + turnLeadYawDeg * 0.35
	local waistCounterRoll = -pelvisRollDeg * 0.92 + turnBankDeg * 0.45

	-- Cabeça estabilizada olhando calmamente à frente (contra-rotaciona ~80% do tronco + olha para dentro da curva)
	local neckPitchDeg = -(pelvisPitchDeg + waistPitchDeg) * 0.84
	local neckYawDeg = -(pelvisYawDeg + waistCounterYaw) * 0.78 + turnLeadYawDeg * 0.65
	local neckRollDeg = -(totalPelvisRoll + waistCounterRoll) * 0.65

	-- Braços biomecanicamente corretos (sem abrir ombros para fora nem esticar acima do rosto!)
	local rShoulderT: CFrame
	local rElbowT: CFrame
	local rWristT: CFrame
	local lShoulderT: CFrame
	local lElbowT: CFrame
	local lWristT: CFrame

	local swingSign = if isBackward then -1 else 1
	local rArmDrive = -armCos * swingSign -- +1 = braço direito à frente, -1 = braço direito atrás
	local lArmDrive = armCos * swingSign
	local rElbDrive = -elbowCos * swingSign
	local lElbDrive = elbowCos * swingSign
	local rWriDrive = -wristCos * swingSign
	local lWriDrive = wristCos * swingSign

	if inp.UpperStyle == "Shinobi" and r > 0.35 and not isBackward then
		-- Corrida ninja autêntica (Naruto/Sasuke) com braços aerodinâmicos reagindo ao passo e curvas
		local ninjaW = smoothStep((r - 0.35) / 0.55)
		local stdRSh = anglesDeg(rArmDrive * (24 + r * 26) + r * 6, 4 + math.max(0, rArmDrive) * 10, 6 - math.max(0, rArmDrive) * 4)
		local stdLSh = anglesDeg(lArmDrive * (24 + r * 26) + r * 6, -4 - math.max(0, lArmDrive) * 10, -6 + math.max(0, lArmDrive) * 4)
		local stdREl = elbowBend(26 + r * 44 + math.max(0, rElbDrive) * 24)
		local stdLEl = elbowBend(26 + r * 44 + math.max(0, lElbDrive) * 24)

		local ninRSh = anglesDeg(-58 - strideSin * 3.5, -14, 16 + math.max(0, turnBankDeg) * 0.5)
		local ninLSh = anglesDeg(-58 + strideSin * 3.5, 14, -16 + math.min(0, turnBankDeg) * 0.5)
		local ninREl = elbowBend(14 + math.max(0, -strideSin) * 5)
		local ninLEl = elbowBend(14 + math.max(0, strideSin) * 5)

		rShoulderT = stdRSh:Lerp(ninRSh, ninjaW)
		lShoulderT = stdLSh:Lerp(ninLSh, ninjaW)
		rElbowT = stdREl:Lerp(ninREl, ninjaW)
		lElbowT = stdLEl:Lerp(ninLEl, ninjaW)
		rWristT = anglesDeg(-8 * ninjaW - rWriDrive * 7 * (1 - ninjaW), 6, 0)
		lWristT = anglesDeg(-8 * ninjaW - lWriDrive * 7 * (1 - ninjaW), -6, 0)
	elseif inp.UpperStyle == "Greatsword" then
		-- Asta / Ichigo: mão direita mantém o peso da espada acoplado ao tronco; braço esquerdo faz contrapeso atlético
		local swPitch = -20 - r * 30 - rArmDrive * (7 - r * 2)
		rShoulderT = anglesDeg(swPitch, -12 - r * 4, 15 + r * 4)
		rElbowT = elbowBend(34 + r * 4)
		rWristT = anglesDeg(-20, 6, -12)

		local lPitch = lArmDrive * (24 + r * 28) + r * 12
		local lInwardYaw = -(3 + math.max(0, lArmDrive) * (8 + r * 8))
		local lRoll = -(7 - math.max(0, lArmDrive) * 4)
		lShoulderT = anglesDeg(lPitch, lInwardYaw, lRoll)
		lElbowT = elbowBend((22 + r * 48) + math.max(0, lElbDrive) * (24 + r * 10))
		lWristT = anglesDeg(-lWriDrive * 9, -6, 0)
	else
		-- Padrão atlético anime arena (e Parkour mais enérgico do Yuji)
		local energy = if inp.UpperStyle == "Parkour" then 1.12 else 1.0
		local armAmp = (24 + r * 24) * energy -- Walk: ±24°, Run: ±48° (natural, nunca atravessa o rosto!)
		local armBias = if isBackward then 18 else (3 + r * 8)

		local rPitch = rArmDrive * armAmp + armBias
		local lPitch = lArmDrive * armAmp + armBias

		-- Curva diagonal natural para dentro quando o braço avança (correto para R15: +ry no direito, -ry no esquerdo!)
		local rInwardYaw = math.max(0, rArmDrive) * (7 + r * 11) - math.max(0, -rArmDrive) * 4
		local lInwardYaw = -(math.max(0, lArmDrive) * (7 + r * 11) - math.max(0, -lArmDrive) * 4)

		-- Braço relaxado próximo ao tronco (+rz abre o direito, -rz abre o esquerdo)
		local rRoll = 6.5 + (1 - r) * 1.5 - math.max(0, rArmDrive) * (3 + r * 4)
		local lRoll = -(6.5 + (1 - r) * 1.5 - math.max(0, lArmDrive) * (3 + r * 4))

		-- Cotovelo: mais estendido atrás (~16° walk / ~62° run) e mais dobrado à frente (~46° walk / ~94° run)
		local baseElbow = if isBackward then (44 + r * 24) else (16 + r * 48)
		local elbowAmp = if isBackward then 18 else (28 + r * 12)
		local rElbDeg = baseElbow + (0.5 + 0.5 * rElbDrive) * elbowAmp
		local lElbDeg = baseElbow + (0.5 + 0.5 * lElbDrive) * elbowAmp

		rShoulderT = anglesDeg(rPitch, rInwardYaw, rRoll)
		lShoulderT = anglesDeg(lPitch, lInwardYaw, lRoll)
		rElbowT = elbowBend(rElbDeg)
		lElbowT = elbowBend(lElbDeg)
		rWristT = anglesDeg(-rWriDrive * (9 + r * 4), 6 + r * 4, 0)
		lWristT = anglesDeg(-lWriDrive * (9 + r * 4), -(6 + r * 4), 0)
	end

	pose.Root = rootT
	pose.Waist = anglesDeg(waistPitchDeg, waistCounterYaw, waistCounterRoll)
	pose.Neck = anglesDeg(neckPitchDeg, neckYawDeg, neckRollDeg)
	pose.RightShoulder = rShoulderT
	pose.RightElbow = rElbowT
	pose.RightWrist = rWristT
	pose.LeftShoulder = lShoulderT
	pose.LeftElbow = lElbowT
	pose.LeftWrist = lWristT
	pose.RightHip = rHipT
	pose.RightKnee = rKneeT
	pose.RightAnkle = rAnkleT
	pose.LeftHip = lHipT
	pose.LeftKnee = lKneeT
	pose.LeftAnkle = lAnkleT

	return pose
end

return BiomechanicsIK
