--!strict

local GrabPaths = {}

GrabPaths.ExplosionTime = 2.65
GrabPaths.TotalDuration = 3.05

GrabPaths.CursedRushFinisherTime = 1.24
GrabPaths.CursedRushTotalDuration = 1.68

GrabPaths.BlackDividerFinisherTime = 1.48
GrabPaths.BlackDividerTotalDuration = 1.85

GrabPaths.UzumakiBarrageApproachWindup = 0.08
GrabPaths.UzumakiBarrageApproachBurstTime = 0.18
GrabPaths.UzumakiBarrageApproachRunTime = 0.52
GrabPaths.UzumakiBarrageApproachDashTime = GrabPaths.UzumakiBarrageApproachBurstTime + GrabPaths.UzumakiBarrageApproachRunTime
GrabPaths.UzumakiBarrageTotalDuration = 2.65
GrabPaths.UzumakiBarrageFractions = {
	Surround = 0.14,
	PunchHit = 0.21,
	VaultPush = 0.37,
	CloneKick1 = 0.45,
	CloneKick2 = 0.56,
	SlamStart = 0.68,
	FinisherImpact = 0.85,
}
GrabPaths.UzumakiBarrageFinisherTime = GrabPaths.UzumakiBarrageTotalDuration * GrabPaths.UzumakiBarrageFractions.FinisherImpact

GrabPaths.KyuubiFuryFinisherTime = 1.56
GrabPaths.KyuubiFuryTotalDuration = 1.94

GrabPaths.TensaGetsugaFinisherTime = 1.60
GrabPaths.TensaGetsugaTotalDuration = 1.98

local function easeOutCubic(t: number): number
	local inv = 1 - t
	return 1 - inv * inv * inv
end

local function easeInOutCubic(t: number): number
	if t < 0.5 then
		return 4 * t * t * t
	end
	return 1 - ((-2 * t + 2) ^ 3) / 2
end

-- Trajetória determinística da vítima na Lâmina da Chama Explosiva:
-- 0.00..0.16: puxão para a pegada pela barriga
-- 0.16..0.38: segurado pela barriga na frente do atacante
-- 0.38..0.90: erguido sobre a cabeça
-- 0.90..1.14: mantido no alto enquanto as duas mãos incendeiam
-- 1.14..1.58: arremessado diagonalmente alto no ar
-- 1.58..2.65: suspenso no ar no topo do tornado até a explosão das chamas em DNA
function GrabPaths.GetExplodingFlameBladeVictimCFrame(
	originCF: CFrame,
	elapsed: number,
	victimStartCF: CFrame?
): CFrame
	local bellyDownRot = CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(-90), 0, 0)
	local bellyHold = originCF * CFrame.new(0, 1.25, -2.15) * bellyDownRot
	local overheadHold = originCF * CFrame.new(0, 5.15, -0.35) * bellyDownRot
	local throwDip = originCF * CFrame.new(0, 4.75, -0.15) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(-78), 0, 0)
	local airSuspend = originCF * CFrame.new(0, 17.2, -11.2) * CFrame.Angles(math.rad(-18), math.pi, 0)

	if elapsed < 0.16 then
		local t = easeOutCubic(math.clamp(elapsed / 0.16, 0, 1))
		local startCF = victimStartCF or (originCF * CFrame.new(0, 0, -4.2) * CFrame.Angles(0, math.pi, 0))
		return startCF:Lerp(bellyHold, t)
	elseif elapsed < 0.38 then
		local wobble = math.sin((elapsed - 0.16) * 26) * 0.07
		return bellyHold * CFrame.new(wobble, 0, 0)
	elseif elapsed < 0.90 then
		local t = easeInOutCubic(math.clamp((elapsed - 0.38) / 0.52, 0, 1))
		local arcForward = math.sin(t * math.pi) * 1.2
		return bellyHold:Lerp(overheadHold, t) + originCF.LookVector * arcForward
	elseif elapsed < 1.14 then
		local t = easeInOutCubic(math.clamp((elapsed - 0.90) / 0.24, 0, 1))
		return overheadHold:Lerp(throwDip, t)
	elseif elapsed < 1.58 then
		local t = easeOutCubic(math.clamp((elapsed - 1.14) / 0.44, 0, 1))
		local arcUp = math.sin(t * math.pi) * 1.6
		return throwDip:Lerp(airSuspend, t) + Vector3.new(0, arcUp, 0)
	else
		local hoverElapsed = elapsed - 1.58
		local hoverBob = math.sin(hoverElapsed * 4.5) * 0.35
		local swayX = math.cos(hoverElapsed * 3.8) * 0.2
		local tilt = math.sin(hoverElapsed * 5.2) * math.rad(6)
		return (airSuspend + Vector3.new(0, hoverBob, 0))
			* CFrame.new(swayX, 0, 0)
			* CFrame.Angles(tilt, 0, tilt * 0.6)
	end
end

-- Trajetória determinística da vítima na Investida Brutal (Yuji Itadori):
-- 0.00..0.18: puxado pela gola bem perto do Yuji
-- 0.18..0.58: joelhada no estômago (levanta leve e dobra para frente)
-- 0.58..1.05: cruzado pesado girando o alvo
-- 1.05..1.62: erguido leve e esmagado com soco descendente até a detonação
function GrabPaths.GetCursedRushVictimCFrame(
	originCF: CFrame,
	elapsed: number,
	victimStartCF: CFrame?
): CFrame
	local collarHold = originCF * CFrame.new(0, 0.1, -2.55) * CFrame.Angles(0, math.pi, 0)
	local kneeRecoil = originCF * CFrame.new(0, 0.65, -2.7) * CFrame.Angles(math.rad(-22), math.pi, 0)
	local hookRecoil = originCF * CFrame.new(0.25, 0.85, -3.1) * CFrame.Angles(math.rad(-14), math.pi + math.rad(20), math.rad(14))
	local slamAir = originCF * CFrame.new(0, 2.2, -3.6) * CFrame.Angles(math.rad(16), math.pi, 0)
	local slamImpact = originCF * CFrame.new(0, -0.35, -3.95) * CFrame.Angles(math.rad(42), math.pi, 0)

	if elapsed < 0.18 then
		local t = easeOutCubic(math.clamp(elapsed / 0.18, 0, 1))
		local startCF = victimStartCF or (originCF * CFrame.new(0, 0, -4.4) * CFrame.Angles(0, math.pi, 0))
		return startCF:Lerp(collarHold, t)
	elseif elapsed < 0.45 then
		return collarHold
	elseif elapsed < 0.66 then
		local t = easeOutCubic(math.clamp((elapsed - 0.45) / 0.21, 0, 1))
		return collarHold:Lerp(kneeRecoil, t)
	elseif elapsed < 0.90 then
		local t = easeInOutCubic(math.clamp((elapsed - 0.66) / 0.24, 0, 1))
		return kneeRecoil:Lerp(hookRecoil, t)
	elseif elapsed < 1.25 then
		local t = easeOutCubic(math.clamp((elapsed - 0.90) / 0.35, 0, 1))
		return hookRecoil:Lerp(slamAir, t)
	elseif elapsed < 1.50 then
		local t = easeOutCubic(math.clamp((elapsed - 1.25) / 0.25, 0, 1))
		return slamAir:Lerp(slamImpact, t)
	else
		return slamImpact
	end
end

-- Trajetória determinística da vítima no Divisor Negro (Asta):
-- 0.00..0.16: puxão para o alcance do corte inicial
-- 0.16..0.48: lançado ao alto pelo corte ascendente
-- 0.48..1.08: suspenso no ar enquanto o Divisor Negro expande acima da cabeça
-- 1.08..1.48: esmagado verticalmente no chão pelo corte colossal de Antimagia
function GrabPaths.GetBlackDividerVictimCFrame(
	originCF: CFrame,
	elapsed: number,
	victimStartCF: CFrame?
): CFrame
	local catchHold = originCF * CFrame.new(0, 0.15, -3.4) * CFrame.Angles(0, math.pi, 0)
	local airSuspend = originCF * CFrame.new(0, 4.4, -3.95) * CFrame.Angles(math.rad(-20), math.pi, 0)
	local groundCrush = originCF * CFrame.new(0, -0.45, -4.55) * CFrame.Angles(math.rad(68), math.pi, 0)

	if elapsed < 0.16 then
		local t = easeOutCubic(math.clamp(elapsed / 0.16, 0, 1))
		local startCF = victimStartCF or (originCF * CFrame.new(0, 0, -4.5) * CFrame.Angles(0, math.pi, 0))
		return startCF:Lerp(catchHold, t)
	elseif elapsed < 0.48 then
		local t = easeOutCubic(math.clamp((elapsed - 0.16) / 0.32, 0, 1))
		return catchHold:Lerp(airSuspend, t)
	elseif elapsed < 1.10 then
		local hover = math.sin((elapsed - 0.48) * 6.5) * 0.16
		return airSuspend + Vector3.new(0, hover, 0)
	elseif elapsed < 1.32 then
		local t = easeOutCubic(math.clamp((elapsed - 1.10) / 0.22, 0, 1))
		return airSuspend:Lerp(groundCrush, t)
	else
		return groundCrush
	end
end

-- Combo Uzumaki (Naruto Clássico vs Kiba):
-- Toda a trajetória é guiada pelas frações normalizadas `UzumakiBarrageFractions` sobre `totalDuration` (padrão `UzumakiBarrageTotalDuration`).
local function lerpSegment(tStart: number, tEnd: number, u: number): number
	return math.clamp((u - tStart) / math.max(0.001, tEnd - tStart), 0, 1)
end

function GrabPaths.GetUzumakiBarrageAttackerCFrame(
	originCF: CFrame,
	elapsed: number,
	totalDuration: number?,
	groundDropY: number?
): CFrame
	local total = totalDuration or GrabPaths.UzumakiBarrageTotalDuration
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local F = GrabPaths.UzumakiBarrageFractions
	local dropY = groundDropY or 0

	local startCF = originCF
	local braceCF = originCF * CFrame.new(0, 0, -0.5)
	local punchCF = originCF * CFrame.new(0, 0, -2.9)
	local vaultCF = originCF * CFrame.new(0, 1.95, -5.8)
	local skyApexCF = originCF * CFrame.new(0, math.max(13.0, dropY + 13.0), -9.2)
	local slamCF = originCF * CFrame.new(0, dropY + 0.55, -9.8) * CFrame.Angles(math.rad(-8), 0, 0)
	local landCF = originCF * CFrame.new(0, dropY, -7.8)

	if u < F.Surround then
		return startCF:Lerp(braceCF, easeInOutCubic(lerpSegment(0, F.Surround, u)))
	elseif u < F.PunchHit then
		return braceCF:Lerp(punchCF, easeOutCubic(lerpSegment(F.Surround, F.PunchHit, u)))
	elseif u < F.VaultPush then
		local t = easeInOutCubic(lerpSegment(F.PunchHit, F.VaultPush, u))
		local hopArc = math.sin(t * math.pi) * 1.35
		return punchCF:Lerp(vaultCF, t) + Vector3.new(0, hopArc, 0)
	elseif u < F.SlamStart then
		local lin = lerpSegment(F.VaultPush, F.SlamStart, u)
		local inv = 1 - lin
		local riseY = 1 - inv * inv
		local glideZ = easeInOutCubic(lin)
		local p = vaultCF.Position:Lerp(skyApexCF.Position, glideZ)
		local yPos = vaultCF.Position.Y + (skyApexCF.Position.Y - vaultCF.Position.Y) * riseY
		local look = originCF.LookVector
		return CFrame.lookAt(Vector3.new(p.X, yPos, p.Z), Vector3.new(p.X + look.X, yPos, p.Z + look.Z))
	elseif u < F.FinisherImpact then
		local lin = lerpSegment(F.SlamStart, F.FinisherImpact, u)
		local fallY = lin ^ 1.85
		local glideZ = easeInOutCubic(lin)
		local p = skyApexCF.Position:Lerp(slamCF.Position, glideZ)
		local yPos = skyApexCF.Position.Y + (slamCF.Position.Y - skyApexCF.Position.Y) * fallY
		local baseCF = originCF - originCF.Position + Vector3.new(p.X, yPos, p.Z)
		return baseCF * CFrame.Angles(math.rad(-8 * glideZ), 0, 0)
	else
		local t = easeOutCubic(lerpSegment(F.FinisherImpact, 1.0, u))
		local hopBack = math.sin(t * math.pi) * 1.15
		return slamCF:Lerp(landCF, t) + Vector3.new(0, hopBack, 0)
	end
end

function GrabPaths.GetUzumakiBarrageVictimCFrame(
	originCF: CFrame,
	elapsed: number,
	victimStartCF: CFrame?,
	totalDuration: number?,
	groundDropY: number?
): CFrame
	local total = totalDuration or GrabPaths.UzumakiBarrageTotalDuration
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local F = GrabPaths.UzumakiBarrageFractions
	local dropY = groundDropY or 0

	local startHoldCF = originCF * CFrame.new(0, 0.08, -4.4) * CFrame.Angles(0, math.pi, 0)
	local recoilSetCF = originCF * CFrame.new(0, 0.14, -4.6) * CFrame.Angles(math.rad(-8), math.pi, 0)
	local flyToClonesCF = originCF * CFrame.new(0, 1.75, -12.0) * CFrame.Angles(math.rad(-32), math.pi, 0)
	local juggleMidCF = originCF * CFrame.new(0, 4.6, -12.1) * CFrame.Angles(math.rad(-48), math.pi + math.rad(14), math.rad(8))
	local airTargetCF = originCF * CFrame.new(0, math.max(11.0, dropY + 11.0), -10.8) * CFrame.Angles(math.rad(-64), math.pi - math.rad(8), 0)
	local groundCrushCF = originCF * CFrame.new(0, dropY - 0.55, -11.0) * CFrame.Angles(math.rad(76), math.pi, 0)

	if u < F.Surround then
		local sCF = victimStartCF or (originCF * CFrame.new(0, 0, -4.4) * CFrame.Angles(0, math.pi, 0))
		return sCF:Lerp(startHoldCF, easeOutCubic(lerpSegment(0, F.Surround, u)))
	elseif u < F.PunchHit then
		local t = easeOutCubic(lerpSegment(F.Surround, F.PunchHit, u))
		return startHoldCF:Lerp(recoilSetCF, t)
	elseif u < F.CloneKick1 then
		local lin = lerpSegment(F.PunchHit, F.CloneKick1, u)
		local t = easeOutCubic(lin)
		local arc = math.sin(lin * math.pi) * 1.75
		return recoilSetCF:Lerp(flyToClonesCF, t) + Vector3.new(0, arc, 0)
	elseif u < F.CloneKick2 then
		local lin = lerpSegment(F.CloneKick1, F.CloneKick2, u)
		local t = easeOutCubic(lin)
		local popUp = math.sin(lin * math.pi) * 0.55
		return flyToClonesCF:Lerp(juggleMidCF, t) + Vector3.new(0, popUp, 0)
	elseif u < F.SlamStart then
		local lin = lerpSegment(F.CloneKick2, F.SlamStart, u)
		local inv = 1 - lin
		local riseY = 1 - inv * inv
		local glideZ = easeOutCubic(lin)
		local base = juggleMidCF:Lerp(airTargetCF, glideZ)
		local yPos = juggleMidCF.Position.Y + (airTargetCF.Position.Y - juggleMidCF.Position.Y) * riseY
		return (base - base.Position) + Vector3.new(base.Position.X, yPos, base.Position.Z)
	elseif u < F.FinisherImpact then
		local lin = lerpSegment(F.SlamStart, F.FinisherImpact, u)
		local fall = lin ^ 1.9
		return airTargetCF:Lerp(groundCrushCF, fall)
	else
		local lin = lerpSegment(F.FinisherImpact, 1.0, u)
		local microBounce = if lin < 0.25 then math.sin((lin / 0.25) * math.pi) * 0.35 else 0
		return groundCrushCF + Vector3.new(0, microBounce, 0)
	end
end

-- Fúria da Kyuubi (Naruto 1 Cauda): garras em sequência + Rasengan Vermelho esmagador
function GrabPaths.GetKyuubiFuryVictimCFrame(
	originCF: CFrame,
	elapsed: number,
	victimStartCF: CFrame?
): CFrame
	local holdCF = originCF * CFrame.new(0, 0.2, -2.8) * CFrame.Angles(0, math.pi, 0)
	local slashLeft = originCF * CFrame.new(-0.35, 0.9, -3.2) * CFrame.Angles(math.rad(-14), math.pi - math.rad(16), math.rad(18))
	local slashRight = originCF * CFrame.new(0.35, 1.3, -3.3) * CFrame.Angles(math.rad(-18), math.pi + math.rad(18), math.rad(-18))
	local crushGround = originCF * CFrame.new(0, -0.35, -4.2) * CFrame.Angles(math.rad(55), math.pi, 0)

	if elapsed < 0.18 then
		local startCF = victimStartCF or (originCF * CFrame.new(0, 0, -4.2) * CFrame.Angles(0, math.pi, 0))
		return startCF:Lerp(holdCF, easeOutCubic(math.clamp(elapsed / 0.18, 0, 1)))
	elseif elapsed < 0.48 then
		return holdCF:Lerp(slashLeft, easeOutCubic(math.clamp((elapsed - 0.18) / 0.30, 0, 1)))
	elseif elapsed < 0.82 then
		return slashLeft:Lerp(slashRight, easeInOutCubic(math.clamp((elapsed - 0.48) / 0.34, 0, 1)))
	elseif elapsed < 1.24 then
		return slashRight
	elseif elapsed < 1.48 then
		return slashRight:Lerp(crushGround, easeOutCubic(math.clamp((elapsed - 1.24) / 0.24, 0, 1)))
	else
		return crushGround
	end
end

-- Libertação Tensa Getsuga (Ichigo Soul Society): cortes no ar + Getsuga à queima-roupa
function GrabPaths.GetTensaGetsugaVictimCFrame(
	originCF: CFrame,
	elapsed: number,
	victimStartCF: CFrame?
): CFrame
	local holdCF = originCF * CFrame.new(0, 0.2, -3.3) * CFrame.Angles(0, math.pi, 0)
	local airSuspend = originCF * CFrame.new(0, 4.8, -3.9) * CFrame.Angles(math.rad(-22), math.pi, 0)
	local smashGround = originCF * CFrame.new(0, -0.45, -4.5) * CFrame.Angles(math.rad(66), math.pi, 0)

	if elapsed < 0.16 then
		local startCF = victimStartCF or (originCF * CFrame.new(0, 0, -4.3) * CFrame.Angles(0, math.pi, 0))
		return startCF:Lerp(holdCF, easeOutCubic(math.clamp(elapsed / 0.16, 0, 1)))
	elseif elapsed < 0.46 then
		return holdCF:Lerp(airSuspend, easeOutCubic(math.clamp((elapsed - 0.16) / 0.30, 0, 1)))
	elseif elapsed < 1.26 then
		local jitterX = math.sin((elapsed - 0.46) * 32) * 0.22
		local jitterY = math.cos((elapsed - 0.46) * 22) * 0.18
		return airSuspend + Vector3.new(jitterX, jitterY, 0)
	elseif elapsed < 1.48 then
		return airSuspend:Lerp(smashGround, easeOutCubic(math.clamp((elapsed - 1.26) / 0.22, 0, 1)))
	else
		return smashGround
	end
end

GrabPaths.KaiokenAssaultFinisherTime = 2.66
GrabPaths.KaiokenAssaultTotalDuration = 3.08

-- Trajetória da vítima no Kaioken Assault (Skill 2 do Goku):
-- 0.00..0.52: Soco duplo arremessa o inimigo bem alto acima do Goku
-- 0.52..0.98: Goku desliza por baixo enquanto o inimigo cai de costas sobre a mão direita estendida
-- 0.98..2.34: Segurado com as costas coladas diretamente na palma direita do Goku (1.36s para apreciar)
-- 2.34..2.66: Jogado para baixo à frente como quem larga uma carga pesada
function GrabPaths.GetKaiokenAssaultVictimCFrame(originCF: CFrame, elapsed: number, victimStartCF: CFrame?): CFrame
	local faceGokuRot = CFrame.Angles(0, math.pi, 0)
	local startPos = if victimStartCF then victimStartCF.Position else (originCF * CFrame.new(0, 0, -4.0)).Position

	local popCF = originCF * CFrame.new(0.45, 8.2, -1.5) * CFrame.Angles(math.rad(72), 0, math.rad(8))
	-- Palma direita estendida do Goku fica em ~(1.06, 3.32, -0.58).
	-- Com CFrame.Angles(rad(90), 0, 0), as costas (+Z -> -Y) encostam a -0.52 do centro = Y 3.32 exato!
	local holdCF = originCF * CFrame.new(1.06, 3.84, -0.58) * CFrame.Angles(math.rad(90), math.rad(6), 0)
	local windBackCF = originCF * CFrame.new(1.12, 4.30, -0.82) * CFrame.Angles(math.rad(82), math.rad(10), 0)
	local slamDownCF = originCF * CFrame.new(0.32, -1.55, -4.35) * CFrame.Angles(math.rad(96), 0, 0)

	if elapsed < 0.14 then
		local t = easeOutCubic(elapsed / 0.14)
		local p = startPos:Lerp((originCF * CFrame.new(0, 0.4, -3.2)).Position, t)
		return CFrame.lookAt(p, originCF.Position + Vector3.new(0, p.Y - originCF.Position.Y, 0))
	elseif elapsed < 0.56 then
		local t = easeOutCubic((elapsed - 0.14) / 0.42)
		return (originCF * CFrame.new(0, 0.4, -3.2) * faceGokuRot):Lerp(popCF, t)
	elseif elapsed < 0.98 then
		local t = easeInOutCubic((elapsed - 0.56) / 0.42)
		return popCF:Lerp(holdCF, t)
	elseif elapsed < 2.34 then
		local sway = math.sin((elapsed - 0.98) * 3.8) * 0.04
		return holdCF * CFrame.new(0, 0, sway)
	elseif elapsed < 2.48 then
		local t = easeInOutCubic((elapsed - 2.34) / 0.14)
		return holdCF:Lerp(windBackCF, t)
	else
		local t = easeOutCubic(math.clamp((elapsed - 2.48) / 0.18, 0, 1))
		return windBackCF:Lerp(slamDownCF, t)
	end
end

GrabPaths.ShishiRendanTotalDuration = 2.30
GrabPaths.ShishiRendanFractions = {
	Upkick = 0.14,
	KageBuyo = 0.28,
	AirStrike1 = 0.38,
	AirStrike2 = 0.50,
	AirStrike3 = 0.63,
	SlamApex = 0.72,
	HeelSmash = 0.85,
}
GrabPaths.ShishiRendanFinisherTime = GrabPaths.ShishiRendanTotalDuration * GrabPaths.ShishiRendanFractions.HeelSmash

-- Rajada de Leões (Shishi Rendan - Sasuke vs Yoroi / Dc2HrGjWwos):
-- 0.00..0.14: entra por baixo e acerta chute ascendente vertical lançando o alvo ao alto
-- 0.14..0.28: Kage Buyō (cola imediatamente colado nas costas do inimigo no ar)
-- 0.28..0.63: rajada aérea alternando flancos durante a queda + chute impulsionando acima do alvo
-- 0.63..0.72: mortal/giro no ápice acima do oponente preparando o calcanhar
-- 0.72..0.85: queda em chute de calcanhar vertical esmagando o alvo de costas na cratera do chão
-- 0.85..1.00: impulso para trás e pouso agachado ninja
function GrabPaths.GetShishiRendanAttackerCFrame(
	originCF: CFrame,
	elapsed: number,
	totalDuration: number?,
	groundDropY: number?
): CFrame
	local total = totalDuration or GrabPaths.ShishiRendanTotalDuration
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local F = GrabPaths.ShishiRendanFractions
	local dropY = groundDropY or 0
	local airTopY = math.max(13.2, dropY + 14.2)
	local airMidY = math.max(10.0, dropY + 10.6)

	local upkickCF = originCF * CFrame.new(0, 0.15, -2.5)
	-- Kage Buyō: Sasuke colado exatamente atrás das costas do alvo inclinado
	local kageBuyoCF = originCF * CFrame.new(0, airTopY + 0.35, -6.3) * CFrame.Angles(math.rad(-20), 0, 0)
	local strike1FlankCF = originCF * CFrame.new(-0.85, airMidY + 1.8, -7.1) * CFrame.Angles(math.rad(-14), math.rad(-24), 0)
	local strike2FlankCF = originCF * CFrame.new(0.95, airMidY + 0.7, -7.2) * CFrame.Angles(math.rad(-16), math.rad(24), 0)
	local setupKickCF = originCF * CFrame.new(0, airMidY + 1.6, -7.4) * CFrame.Angles(math.rad(-10), 0, 0)
	local apexHoverCF = originCF * CFrame.new(0, airTopY + 1.9, -8.8) * CFrame.Angles(math.rad(-16), 0, 0)
	local slamDownCF = originCF * CFrame.new(0, dropY + 1.35, -8.8) * CFrame.Angles(math.rad(-8), 0, 0)
	local landRecoverCF = originCF * CFrame.new(-2.2, dropY, -6.4)

	if u < F.Upkick then
		local t = easeOutCubic(math.clamp(u / F.Upkick, 0, 1))
		return originCF:Lerp(upkickCF, t)
	elseif u < F.KageBuyo then
		local lin = math.clamp((u - F.Upkick) / math.max(0.01, F.KageBuyo - F.Upkick), 0, 1)
		local rise = 1 - (1 - lin) ^ 2.35
		local pos = upkickCF.Position:Lerp(kageBuyoCF.Position, easeInOutCubic(lin))
		local yPos = upkickCF.Position.Y + (kageBuyoCF.Position.Y - upkickCF.Position.Y) * rise
		return upkickCF:Lerp(kageBuyoCF, easeOutCubic(lin)) - upkickCF:Lerp(kageBuyoCF, easeOutCubic(lin)).Position + Vector3.new(pos.X, yPos, pos.Z)
	elseif u < F.AirStrike1 then
		local lin = math.clamp((u - F.KageBuyo) / math.max(0.01, F.AirStrike1 - F.KageBuyo), 0, 1)
		return kageBuyoCF:Lerp(strike1FlankCF, easeOutCubic(lin))
	elseif u < F.AirStrike2 then
		local lin = math.clamp((u - F.AirStrike1) / math.max(0.01, F.AirStrike2 - F.AirStrike1), 0, 1)
		return strike1FlankCF:Lerp(strike2FlankCF, easeInOutCubic(lin))
	elseif u < F.AirStrike3 then
		local lin = math.clamp((u - F.AirStrike2) / math.max(0.01, F.AirStrike3 - F.AirStrike2), 0, 1)
		return strike2FlankCF:Lerp(setupKickCF, easeOutCubic(lin))
	elseif u < F.SlamApex then
		local lin = math.clamp((u - F.AirStrike3) / math.max(0.01, F.SlamApex - F.AirStrike3), 0, 1)
		return setupKickCF:Lerp(apexHoverCF, easeOutCubic(lin))
	elseif u < F.HeelSmash then
		local lin = math.clamp((u - F.SlamApex) / math.max(0.01, F.HeelSmash - F.SlamApex), 0, 1)
		local dive = lin ^ 1.8
		local pos = apexHoverCF.Position:Lerp(slamDownCF.Position, dive)
		return CFrame.new(pos) * (originCF - originCF.Position)
	else
		local lin = math.clamp((u - F.HeelSmash) / math.max(0.01, 1 - F.HeelSmash), 0, 1)
		local hop = math.sin(lin * math.pi) * 1.45
		return slamDownCF:Lerp(landRecoverCF, easeOutCubic(lin)) + Vector3.new(0, hop, 0)
	end
end

function GrabPaths.GetShishiRendanVictimCFrame(
	originCF: CFrame,
	elapsed: number,
	victimStartCF: CFrame?,
	totalDuration: number?,
	groundDropY: number?
): CFrame
	local total = totalDuration or GrabPaths.ShishiRendanTotalDuration
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local F = GrabPaths.ShishiRendanFractions
	local dropY = groundDropY or 0
	local airTopY = math.max(13.2, dropY + 14.2)
	local airMidY = math.max(10.0, dropY + 10.6)

	local catchCF = originCF * CFrame.new(0, 0.12, -4.4) * CFrame.Angles(0, math.pi, 0)
	-- Lançado para cima com as costas voltadas para o Sasuke (posição exata do Kage Buyō)
	local launchedCF = originCF * CFrame.new(0, airTopY, -7.8) * CFrame.Angles(math.rad(-22), 0, 0)
	local hit1CF = originCF * CFrame.new(0.28, airMidY + 1.3, -8.3) * CFrame.Angles(math.rad(-14), math.rad(-28), math.rad(16))
	local hit2CF = originCF * CFrame.new(-0.24, airMidY + 0.2, -8.5) * CFrame.Angles(math.rad(-6), math.rad(28), math.rad(-16))
	local hit3FlipCF = originCF * CFrame.new(0, airMidY - 1.1, -8.8) * CFrame.Angles(math.rad(72), math.rad(8), 0)
	local groundCrushCF = originCF * CFrame.new(0, dropY - 0.55, -8.8) * CFrame.Angles(math.rad(86), 0, 0)

	if u < F.Upkick then
		local sCF = victimStartCF or catchCF
		return sCF:Lerp(catchCF, easeOutCubic(math.clamp(u / F.Upkick, 0, 1)))
	elseif u < F.KageBuyo then
		local lin = math.clamp((u - F.Upkick) / math.max(0.01, F.KageBuyo - F.Upkick), 0, 1)
		local rise = 1 - (1 - lin) ^ 2.15
		local base = catchCF:Lerp(launchedCF, easeOutCubic(lin))
		local yPos = catchCF.Position.Y + (launchedCF.Position.Y - catchCF.Position.Y) * rise
		return (base - base.Position) + Vector3.new(base.Position.X, yPos, base.Position.Z)
	elseif u < F.AirStrike1 then
		local lin = math.clamp((u - F.KageBuyo) / math.max(0.01, F.AirStrike1 - F.KageBuyo), 0, 1)
		return launchedCF:Lerp(hit1CF, easeOutCubic(lin))
	elseif u < F.AirStrike2 then
		local lin = math.clamp((u - F.AirStrike1) / math.max(0.01, F.AirStrike2 - F.AirStrike1), 0, 1)
		return hit1CF:Lerp(hit2CF, easeOutCubic(lin))
	elseif u < F.AirStrike3 then
		local lin = math.clamp((u - F.AirStrike2) / math.max(0.01, F.AirStrike3 - F.AirStrike2), 0, 1)
		return hit2CF:Lerp(hit3FlipCF, easeOutCubic(lin))
	elseif u < F.SlamApex then
		return hit3FlipCF
	elseif u < F.HeelSmash then
		local lin = math.clamp((u - F.SlamApex) / math.max(0.01, F.HeelSmash - F.SlamApex), 0, 1)
		return hit3FlipCF:Lerp(groundCrushCF, lin ^ 1.85)
	else
		return groundCrushCF
	end
end

return GrabPaths
