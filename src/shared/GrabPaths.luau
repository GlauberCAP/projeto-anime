--!strict

local GrabPaths = {}

GrabPaths.ExplosionTime = 2.65
GrabPaths.TotalDuration = 3.05

GrabPaths.CursedRushFinisherTime = 1.62
GrabPaths.CursedRushTotalDuration = 1.98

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

return GrabPaths
