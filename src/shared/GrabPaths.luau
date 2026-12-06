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

GrabPaths.KuramaRushTotalDuration = 1.24
GrabPaths.KuramaRushFractions = {
	Punch1 = 0.16,
	Punch2 = 0.42,
	KneeFinisher = 0.72,
}
GrabPaths.KuramaRushFinisherTime = GrabPaths.KuramaRushTotalDuration * GrabPaths.KuramaRushFractions.KneeFinisher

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

GrabPaths.KaiokenAssaultTotalDuration = 2.68
GrabPaths.KaiokenAssaultFractions = {
	OrbitEnd = 0.142,     -- ~0.38s: arco fechado ao redor do flanco até às costas no ar
	SpineFreeze = 0.298,  -- ~0.80s: impacto com mão aberta nas costas + paralisação total no ar
	LandImpact = 0.493,   -- ~1.32s: desce desativando a aura e pousa firme segurando acima da cabeça
	HoldEnd = 0.791,      -- ~2.12s: sustenta o corpo arqueado acima dos ombros/cabeça
	Finisher = 0.873,     -- ~2.34s: arremessa no chão
}
GrabPaths.KaiokenAssaultFinisherTime = GrabPaths.KaiokenAssaultTotalDuration * GrabPaths.KaiokenAssaultFractions.Finisher

local function resolveKaiokenAirOffset(groundDropY: number?): number
	local dropY = groundDropY or 0
	-- Se a interceptação começou rente ao chão, eleva suavemente para o arco aéreo e desce firme no pouso
	return math.max(0, dropY + 7.2)
end

-- Trajetória do Goku no Ataque Kaioken (Goku vs Nappa):
-- 0.00..0.38: Contorno em arco fechado ao redor do alvo no ar até parar diretamente atrás das costas
-- 0.38..0.80: Crava a palma aberta nas costas/tronco congelando o impulso do alvo
-- 0.80..1.32: Desce do ar desativando a aura vermelha e pousa firme no chão segurando o corpo acima da cabeça
-- 1.32..2.12: Mantém postura firme segurando o inimigo arqueado sobre os ombros/cabeça
-- 2.12..2.68: Descarta o corpo para frente/baixo e recupera postura
function GrabPaths.GetKaiokenAssaultAttackerCFrame(
	originCF: CFrame,
	elapsed: number,
	totalDuration: number?,
	groundDropY: number?
): CFrame
	local total = totalDuration or GrabPaths.KaiokenAssaultTotalDuration
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local F = GrabPaths.KaiokenAssaultFractions
	local dropY = groundDropY or 0
	local airY = resolveKaiokenAirOffset(groundDropY)

	local victimAirPos = (originCF * CFrame.new(0, airY, -4.0)).Position
	local lookFlat = originCF.LookVector
	local strikeCF = originCF * CFrame.new(0, airY, -6.05) * CFrame.Angles(0, math.pi, 0)
	local landCF = originCF * CFrame.new(0, dropY, -4.0)
	local flatRot = originCF - originCF.Position

	if u < F.OrbitEnd then
		local t = easeOutCubic(u / F.OrbitEnd)
		local radius = 3.6 - 1.55 * t
		local angle = math.pi * t
		local arcPos = victimAirPos + originCF:VectorToWorldSpace(Vector3.new(math.sin(angle) * radius, 0, math.cos(angle) * radius))
		local startY = originCF.Position.Y
		local curY = startY + (victimAirPos.Y - startY) * easeOutCubic(u / F.OrbitEnd)
		local pos = Vector3.new(arcPos.X, curY, arcPos.Z)
		local dirToVictim = Vector3.new(victimAirPos.X - pos.X, 0, victimAirPos.Z - pos.Z)
		local yawCF = if dirToVictim.Magnitude > 0.05 then CFrame.lookAt(pos, pos + dirToVictim.Unit) else CFrame.new(pos) * flatRot
		local bankRoll = math.sin(t * math.pi) * math.rad(-26)
		return yawCF * CFrame.Angles(0, 0, bankRoll)
	elseif u < F.SpineFreeze then
		local t = math.clamp((u - F.OrbitEnd) / math.max(0.01, F.SpineFreeze - F.OrbitEnd), 0, 1)
		local punchStep = if t < 0.25 then easeOutCubic(t / 0.25) * 0.42 else 0.42
		return originCF * CFrame.new(0, airY, -6.05 + punchStep) * CFrame.Angles(0, math.pi, 0)
	elseif u < F.LandImpact then
		local t = easeInOutCubic((u - F.SpineFreeze) / math.max(0.01, F.LandImpact - F.SpineFreeze))
		local spinStartCF = originCF * CFrame.new(0, airY, -5.63) * CFrame.Angles(0, math.pi, 0)
		local curPos = spinStartCF.Position:Lerp(landCF.Position, t ^ 1.35)
		local rotCF = spinStartCF:Lerp(landCF, math.min(1, t * 1.15))
		return (rotCF - rotCF.Position) + curPos
	elseif u < F.HoldEnd then
		return landCF
	elseif u < F.Finisher then
		local t = easeOutCubic((u - F.HoldEnd) / math.max(0.01, F.Finisher - F.HoldEnd))
		return landCF * CFrame.new(0, 0, -0.35 * t)
	else
		local t = easeInOutCubic((u - F.Finisher) / math.max(0.01, 1 - F.Finisher))
		return (landCF * CFrame.new(0, 0, -0.35)):Lerp(landCF, t)
	end
end

function GrabPaths.GetKaiokenAssaultVictimCFrame(
	originCF: CFrame,
	elapsed: number,
	victimStartCF: CFrame?,
	totalDuration: number?,
	groundDropY: number?
): CFrame
	local total = totalDuration or GrabPaths.KaiokenAssaultTotalDuration
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local F = GrabPaths.KaiokenAssaultFractions
	local dropY = groundDropY or 0
	local airY = resolveKaiokenAirOffset(groundDropY)

	local faceGokuRot = CFrame.Angles(0, math.pi, 0)
	local hoverStartCF = originCF * CFrame.new(0, airY, -4.0) * faceGokuRot
	local spineHitCF = originCF * CFrame.new(0, airY + 0.15, -3.7) * faceGokuRot * CFrame.Angles(math.rad(-20), 0, 0)

	local landCF = originCF * CFrame.new(0, dropY, -4.0)
	local overheadMat = CFrame.fromMatrix(Vector3.zero, landCF.LookVector, landCF.RightVector)
	local overheadAirCF = CFrame.new((originCF * CFrame.new(0, airY + 2.8, -4.0)).Position) * overheadMat
	local overheadHoldCF = CFrame.new((landCF * CFrame.new(0, 3.22, -0.05)).Position) * overheadMat
	local tossForwardCF = CFrame.new((landCF * CFrame.new(0, 0.4, -3.2)).Position) * (landCF - landCF.Position) * CFrame.Angles(math.rad(72), 0, 0)

	local startPos = if victimStartCF then victimStartCF.Position else hoverStartCF.Position

	if u < F.OrbitEnd then
		local t = easeOutCubic(u / F.OrbitEnd)
		local curPos = startPos:Lerp(hoverStartCF.Position, t)
		local startRot = if victimStartCF then (victimStartCF - victimStartCF.Position) else faceGokuRot
		local rot = startRot:Lerp(faceGokuRot * (originCF - originCF.Position), t)
		return (rot - rot.Position) + curPos
	elseif u < F.SpineFreeze then
		local t = math.clamp((u - F.OrbitEnd) / math.max(0.01, F.SpineFreeze - F.OrbitEnd), 0, 1)
		local snap = easeOutQuint(math.min(1, t / 0.22))
		return hoverStartCF:Lerp(spineHitCF, snap)
	elseif u < F.LandImpact then
		local t = easeInOutCubic((u - F.SpineFreeze) / math.max(0.01, F.LandImpact - F.SpineFreeze))
		if t < 0.32 then
			return spineHitCF:Lerp(overheadAirCF, easeOutCubic(t / 0.32))
		end
		local dropT = (t - 0.32) / 0.68
		local curPos = overheadAirCF.Position:Lerp(overheadHoldCF.Position, dropT ^ 1.35)
		return (overheadHoldCF - overheadHoldCF.Position) + curPos
	elseif u < F.HoldEnd then
		local settle = math.sin((u - F.LandImpact) / math.max(0.01, F.HoldEnd - F.LandImpact) * math.pi) * 0.05
		return overheadHoldCF * CFrame.new(0, 0, settle)
	else
		local t = easeOutCubic(math.clamp((u - F.HoldEnd) / math.max(0.01, F.Finisher - F.HoldEnd), 0, 1))
		return overheadHoldCF:Lerp(tossForwardCF, t)
	end
end

GrabPaths.ShishiRendanTotalDuration = 2.40
GrabPaths.ShishiRendanFractions = {
	Launcher = 0.11,   -- Golpe 1: chute ascendente vertical lançando o alvo ao alto
	HandPlant = 0.21,  -- Apoia rapidamente uma mão no chão agachado para pegar impulso
	KageBuyo = 0.34,   -- Salta em altíssima velocidade colado atrás/abaixo do alvo no ar
	VaultTop = 0.42,   -- Gira acrobaticamente ao redor do corpo do inimigo até ficar acima dele
	AirPunch1 = 0.51,  -- Golpe 2: soco forte de cima para baixo no estômago, interrompendo a subida
	AirPunch2 = 0.64,  -- Golpe 3: segundo soco pesado em queda no tronco, acelerando a descida
	AxeChamber = 0.77, -- Próximo ao solo: mortal frontal rápido e perna esticada bem acima da cabeça
	HeelSmash = 0.87,  -- Golpe 4: chute machado (axe kick) esmagando o peito/abdômen contra o chão
}
GrabPaths.ShishiRendanFinisherTime = GrabPaths.ShishiRendanTotalDuration * GrabPaths.ShishiRendanFractions.HeelSmash

-- Rajada de Leões (Shishi Rendan - Launcher -> Hand Plant -> Kage Buyo -> 2 Air Punches -> Front Flip Axe Kick):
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
	local airMidY = math.max(9.8, dropY + 10.6)

	local upkickCF = originCF * CFrame.new(0, 0.10, -2.5)
	local handPlantCF = originCF * CFrame.new(0, dropY - 0.12, -2.8)
	local kageBuyoCF = originCF * CFrame.new(0, airTopY - 1.5, -6.1) * CFrame.Angles(math.rad(-14), 0, 0)
	local vaultTopCF = originCF * CFrame.new(0, airTopY + 2.3, -7.5) * CFrame.Angles(math.rad(-42), 0, 0)
	local punch1CF = originCF * CFrame.new(0.24, airMidY + 3.6, -7.5) * CFrame.Angles(math.rad(-46), math.rad(-12), 0)
	local punch2CF = originCF * CFrame.new(-0.24, dropY + 8.6, -7.8) * CFrame.Angles(math.rad(-44), math.rad(14), 0)
	local axeFlipEndCF = originCF * CFrame.new(0, dropY + 5.1, -8.1) * CFrame.Angles(math.rad(14), 0, 0)
	local slamDownCF = originCF * CFrame.new(0, dropY + 1.25, -8.1) * CFrame.Angles(math.rad(-22), 0, 0)
	local landRecoverCF = originCF * CFrame.new(-1.8, dropY, -5.6)

	if u < F.Launcher then
		local t = easeOutCubic(math.clamp(u / F.Launcher, 0, 1))
		return originCF:Lerp(upkickCF, t)
	elseif u < F.HandPlant then
		local lin = math.clamp((u - F.Launcher) / math.max(0.01, F.HandPlant - F.Launcher), 0, 1)
		return upkickCF:Lerp(handPlantCF, easeOutCubic(lin))
	elseif u < F.KageBuyo then
		local lin = math.clamp((u - F.HandPlant) / math.max(0.01, F.KageBuyo - F.HandPlant), 0, 1)
		local rise = 1 - (1 - lin) ^ 2.3
		local base = handPlantCF:Lerp(kageBuyoCF, easeOutCubic(lin))
		local yPos = handPlantCF.Position.Y + (kageBuyoCF.Position.Y - handPlantCF.Position.Y) * rise
		return (base - base.Position) + Vector3.new(base.Position.X, yPos, base.Position.Z)
	elseif u < F.VaultTop then
		-- Arco acrobático fechado contornando a lateral/topo do inimigo até ficar acima dele
		local lin = math.clamp((u - F.KageBuyo) / math.max(0.01, F.VaultTop - F.KageBuyo), 0, 1)
		local arcRight = math.sin(lin * math.pi) * 2.5
		local base = kageBuyoCF:Lerp(vaultTopCF, easeInOutCubic(lin))
		return base + originCF.RightVector * arcRight
	elseif u < F.AirPunch1 then
		local lin = math.clamp((u - F.VaultTop) / math.max(0.01, F.AirPunch1 - F.VaultTop), 0, 1)
		return vaultTopCF:Lerp(punch1CF, easeOutCubic(lin))
	elseif u < F.AirPunch2 then
		local lin = math.clamp((u - F.AirPunch1) / math.max(0.01, F.AirPunch2 - F.AirPunch1), 0, 1)
		local fall = lin ^ 1.35
		local pos = punch1CF.Position:Lerp(punch2CF.Position, fall)
		local rot = punch1CF:Lerp(punch2CF, easeOutCubic(lin))
		return (rot - rot.Position) + pos
	elseif u < F.AxeChamber then
		local lin = math.clamp((u - F.AirPunch2) / math.max(0.01, F.AxeChamber - F.AirPunch2), 0, 1)
		local fall = lin ^ 1.25
		local pos = punch2CF.Position:Lerp(axeFlipEndCF.Position, fall)
		local rot = punch2CF:Lerp(axeFlipEndCF, easeInOutCubic(lin))
		return (rot - rot.Position) + pos
	elseif u < F.HeelSmash then
		local lin = math.clamp((u - F.AxeChamber) / math.max(0.01, F.HeelSmash - F.AxeChamber), 0, 1)
		local dive = lin ^ 1.85
		local pos = axeFlipEndCF.Position:Lerp(slamDownCF.Position, dive)
		return (slamDownCF - slamDownCF.Position) + pos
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
	local airMidY = math.max(9.8, dropY + 10.6)

	local catchCF = originCF * CFrame.new(0, 0.12, -4.4) * CFrame.Angles(0, math.pi, 0)
	local midLaunchCF = originCF * CFrame.new(0, airTopY * 0.62, -6.9) * CFrame.Angles(math.rad(34), 0, 0)
	local launchedTopCF = originCF * CFrame.new(0, airTopY, -7.5) * CFrame.Angles(math.rad(48), 0, 0)
	local vaultedFaceUpCF = originCF * CFrame.new(0, airTopY + 0.1, -7.6) * CFrame.Angles(math.rad(76), 0, 0)
	local hit1DropCF = originCF * CFrame.new(0.15, airMidY + 1.4, -7.8) * CFrame.Angles(math.rad(72), math.rad(-12), math.rad(8))
	local hit2PlungeCF = originCF * CFrame.new(-0.15, dropY + 6.4, -8.2) * CFrame.Angles(math.rad(78), math.rad(10), math.rad(-8))
	local preSmashLowCF = originCF * CFrame.new(0, dropY + 2.4, -8.4) * CFrame.Angles(math.rad(82), 0, 0)
	local groundCrushCF = originCF * CFrame.new(0, dropY - 0.55, -8.5) * CFrame.Angles(math.rad(86), 0, 0)

	if u < F.Launcher then
		local sCF = victimStartCF or catchCF
		return sCF:Lerp(catchCF, easeOutCubic(math.clamp(u / F.Launcher, 0, 1)))
	elseif u < F.HandPlant then
		local lin = math.clamp((u - F.Launcher) / math.max(0.01, F.HandPlant - F.Launcher), 0, 1)
		local rise = 1 - (1 - lin) ^ 1.9
		local base = catchCF:Lerp(midLaunchCF, easeOutCubic(lin))
		local yPos = catchCF.Position.Y + (midLaunchCF.Position.Y - catchCF.Position.Y) * rise
		return (base - base.Position) + Vector3.new(base.Position.X, yPos, base.Position.Z)
	elseif u < F.KageBuyo then
		local lin = math.clamp((u - F.HandPlant) / math.max(0.01, F.KageBuyo - F.HandPlant), 0, 1)
		return midLaunchCF:Lerp(launchedTopCF, easeOutCubic(lin))
	elseif u < F.VaultTop then
		local lin = math.clamp((u - F.KageBuyo) / math.max(0.01, F.VaultTop - F.KageBuyo), 0, 1)
		return launchedTopCF:Lerp(vaultedFaceUpCF, easeInOutCubic(lin))
	elseif u < F.AirPunch1 then
		local lin = math.clamp((u - F.VaultTop) / math.max(0.01, F.AirPunch1 - F.VaultTop), 0, 1)
		return vaultedFaceUpCF:Lerp(hit1DropCF, easeOutCubic(lin))
	elseif u < F.AirPunch2 then
		local lin = math.clamp((u - F.AirPunch1) / math.max(0.01, F.AirPunch2 - F.AirPunch1), 0, 1)
		local fall = lin ^ 1.38
		local base = hit1DropCF:Lerp(hit2PlungeCF, easeOutCubic(lin))
		local yPos = hit1DropCF.Position.Y + (hit2PlungeCF.Position.Y - hit1DropCF.Position.Y) * fall
		return (base - base.Position) + Vector3.new(base.Position.X, yPos, base.Position.Z)
	elseif u < F.AxeChamber then
		local lin = math.clamp((u - F.AirPunch2) / math.max(0.01, F.AxeChamber - F.AirPunch2), 0, 1)
		local fall = lin ^ 1.45
		local base = hit2PlungeCF:Lerp(preSmashLowCF, easeOutCubic(lin))
		local yPos = hit2PlungeCF.Position.Y + (preSmashLowCF.Position.Y - hit2PlungeCF.Position.Y) * fall
		return (base - base.Position) + Vector3.new(base.Position.X, yPos, base.Position.Z)
	elseif u < F.HeelSmash then
		local lin = math.clamp((u - F.AxeChamber) / math.max(0.01, F.HeelSmash - F.AxeChamber), 0, 1)
		return preSmashLowCF:Lerp(groundCrushCF, lin ^ 1.9)
	else
		return groundCrushCF
	end
end

-- Investida Feral da Kurama (Soco Esquerdo Abdômen -> Soco Direito Peito -> Joelhada Ascendente Esquerda + Arremesso):
function GrabPaths.GetKuramaRushAttackerCFrame(
	originCF: CFrame,
	elapsed: number,
	totalDuration: number?
): CFrame
	local total = totalDuration or GrabPaths.KuramaRushTotalDuration
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local F = GrabPaths.KuramaRushFractions

	local startCF = originCF
	local punch1CF = originCF * CFrame.new(0, 0, -0.45) * CFrame.Angles(math.rad(-8), math.rad(-14), 0)
	local punch2CF = originCF * CFrame.new(0, 0, -0.78) * CFrame.Angles(math.rad(-6), math.rad(16), 0)
	local windupKneeCF = originCF * CFrame.new(0, -0.08, -0.52) * CFrame.Angles(math.rad(-18), math.rad(-6), 0)
	local kneeHitCF = originCF * CFrame.new(0, 0.36, -1.30) * CFrame.Angles(math.rad(6), math.rad(-8), 0)
	local recoverCF = originCF * CFrame.new(0, 0, -1.05)

	if u < F.Punch1 then
		return startCF:Lerp(punch1CF, easeOutCubic(lerpSegment(0, F.Punch1, u)))
	elseif u < F.Punch2 then
		return punch1CF:Lerp(punch2CF, easeOutCubic(lerpSegment(F.Punch1, F.Punch2, u)))
	elseif u < F.KneeFinisher then
		local t = lerpSegment(F.Punch2, F.KneeFinisher, u)
		if t < 0.42 then
			return punch2CF:Lerp(windupKneeCF, easeInOutCubic(t / 0.42))
		end
		return windupKneeCF:Lerp(kneeHitCF, easeOutCubic((t - 0.42) / 0.58))
	else
		return kneeHitCF:Lerp(recoverCF, easeOutCubic(lerpSegment(F.KneeFinisher, 1.0, u)))
	end
end

function GrabPaths.GetKuramaRushVictimCFrame(
	originCF: CFrame,
	elapsed: number,
	victimStartCF: CFrame?,
	totalDuration: number?
): CFrame
	local total = totalDuration or GrabPaths.KuramaRushTotalDuration
	local u = math.clamp(elapsed / math.max(0.05, total), 0, 1)
	local F = GrabPaths.KuramaRushFractions

	local faceBack = CFrame.Angles(0, math.pi, 0)
	local catchCF = originCF * CFrame.new(0, 0, -4.15) * faceBack
	local bentAbdomenCF = originCF * CFrame.new(0, -0.18, -4.35) * faceBack * CFrame.Angles(math.rad(-14), math.rad(6), 0)
	local chestShockCF = originCF * CFrame.new(0, 0.04, -4.65) * faceBack * CFrame.Angles(math.rad(10), math.rad(-8), 0)
	local bracedCF = originCF * CFrame.new(0, 0, -4.55) * faceBack * CFrame.Angles(math.rad(2), 0, 0)
	local kneeLaunchCF = originCF * CFrame.new(0, 0.85, -4.95) * faceBack * CFrame.Angles(math.rad(-16), 0, 0)

	if u < F.Punch1 then
		local sCF = victimStartCF or catchCF
		return sCF:Lerp(bentAbdomenCF, easeOutCubic(lerpSegment(0, F.Punch1, u)))
	elseif u < F.Punch2 then
		local t = lerpSegment(F.Punch1, F.Punch2, u)
		if t < 0.35 then
			return bentAbdomenCF
		end
		return bentAbdomenCF:Lerp(chestShockCF, easeOutCubic((t - 0.35) / 0.65))
	elseif u < F.KneeFinisher then
		local t = lerpSegment(F.Punch2, F.KneeFinisher, u)
		if t < 0.52 then
			return chestShockCF:Lerp(bracedCF, easeOutCubic(t / 0.52))
		end
		return bracedCF:Lerp(kneeLaunchCF, easeOutCubic((t - 0.52) / 0.48))
	else
		return kneeLaunchCF
	end
end

return GrabPaths
