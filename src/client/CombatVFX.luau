--!strict
-- CombatVFX.luau
-- API unificada de temas por personagem e despacho para os efeitos 100% Luau do AnimeVFX.
-- Zero WedgePart chapado de estrela/corte nos hits e zero texturas externas inventadas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterRegistry = require(Shared:WaitForChild("Characters"))

local AnimeVFX = require(script.Parent:WaitForChild("AnimeVFX"))

export type ColorTheme = {
	primaryColor: Color3,
	secondaryColor: Color3,
	darkOutlineColor: Color3,
}

export type CriticalVariant = "Default" | "BlackFlash"

local CombatVFX = {}

local DEFAULT_DARK_INK = Color3.fromRGB(10, 10, 14)
local DEFAULT_THEME: ColorTheme = {
	primaryColor = Color3.fromRGB(255, 224, 128),
	secondaryColor = Color3.fromRGB(255, 148, 56),
	darkOutlineColor = DEFAULT_DARK_INK,
}

local function resolveTheme(theme: ColorTheme?): ColorTheme
	if theme then
		return {
			primaryColor = theme.primaryColor or DEFAULT_THEME.primaryColor,
			secondaryColor = theme.secondaryColor or DEFAULT_THEME.secondaryColor,
			darkOutlineColor = theme.darkOutlineColor or DEFAULT_DARK_INK,
		}
	end
	return DEFAULT_THEME
end

local function safeLookAt(origin: Vector3, target: Vector3): CFrame
	local delta = target - origin
	if delta.Magnitude < 1e-4 then
		return CFrame.new(origin)
	end
	local dir = delta.Unit
	local up = if math.abs(dir.Y) > 0.96 then Vector3.new(0, 0, -1) else Vector3.new(0, 1, 0)
	return CFrame.lookAt(origin, target, up)
end

-- =========================================================================
-- TEMA DE CORES CUSTOMIZÁVEL POR PERSONAGEM
-- =========================================================================

function CombatVFX.GetCharacterTheme(character: Model?, characterIdOverride: string?, isAwakenedOverride: boolean?): ColorTheme
	local charId = characterIdOverride or (if character then (character:GetAttribute("CharacterId") :: string?) else nil)
	if charId == "Dummy" then
		return {
			primaryColor = Color3.fromRGB(255, 212, 118),
			secondaryColor = Color3.fromRGB(255, 146, 52),
			darkOutlineColor = DEFAULT_DARK_INK,
		}
	end

	local isAwk = if isAwakenedOverride ~= nil
		then isAwakenedOverride
		else (character ~= nil and character:GetAttribute("Awakened") == true)
	local cfg = CharacterRegistry.Get(charId)
	local style = cfg.VFXStyle

	if style == "AntiMagic" then
		return {
			primaryColor = if isAwk then Color3.fromRGB(235, 32, 58) else Color3.fromRGB(185, 24, 46),
			secondaryColor = Color3.fromRGB(108, 12, 26),
			darkOutlineColor = Color3.fromRGB(10, 10, 14),
		}
	elseif style == "Reiatsu" then
		if isAwk then
			return {
				primaryColor = Color3.fromRGB(238, 32, 62),
				secondaryColor = Color3.fromRGB(162, 18, 42),
				darkOutlineColor = Color3.fromRGB(10, 10, 14),
			}
		end
		return {
			primaryColor = Color3.fromRGB(122, 222, 255),
			secondaryColor = Color3.fromRGB(235, 248, 255),
			darkOutlineColor = Color3.fromRGB(10, 10, 14),
		}
	elseif style == "CursedEnergy" then
		if isAwk then
			return {
				primaryColor = Color3.fromRGB(255, 34, 64),
				secondaryColor = Color3.fromRGB(78, 214, 255),
				darkOutlineColor = Color3.fromRGB(10, 10, 14),
			}
		end
		return {
			primaryColor = Color3.fromRGB(64, 212, 255),
			secondaryColor = Color3.fromRGB(28, 126, 230),
			darkOutlineColor = Color3.fromRGB(10, 10, 14),
		}
	elseif style == "SaiyanKi" then
		if isAwk or (character ~= nil and character:GetAttribute("GokuKaioken") == true) then
			return {
				primaryColor = Color3.fromRGB(255, 58, 72),
				secondaryColor = Color3.fromRGB(255, 135, 65),
				darkOutlineColor = Color3.fromRGB(10, 10, 14),
			}
		end
		return {
			primaryColor = Color3.fromRGB(255, 246, 205),
			secondaryColor = Color3.fromRGB(255, 216, 86),
			darkOutlineColor = Color3.fromRGB(10, 10, 14),
		}
	elseif style == "ShinobiChakra" then
		if isAwk then
			return {
				primaryColor = Color3.fromRGB(255, 52, 30),
				secondaryColor = Color3.fromRGB(255, 138, 42),
				darkOutlineColor = Color3.fromRGB(10, 10, 14),
			}
		end
		return {
			primaryColor = Color3.fromRGB(255, 152, 46),
			secondaryColor = Color3.fromRGB(255, 242, 220),
			darkOutlineColor = Color3.fromRGB(10, 10, 14),
		}
	elseif style == "UchihaLightning" then
		return {
			primaryColor = Color3.fromRGB(132, 118, 255),
			secondaryColor = Color3.fromRGB(224, 238, 255),
			darkOutlineColor = Color3.fromRGB(10, 10, 14),
		}
	elseif style == "Fire" or style == "Flame" then
		return {
			primaryColor = Color3.fromRGB(255, 132, 42),
			secondaryColor = Color3.fromRGB(255, 62, 28),
			darkOutlineColor = Color3.fromRGB(10, 10, 14),
		}
	elseif style == "Rubber" then
		return {
			primaryColor = if isAwk then Color3.fromRGB(255, 112, 138) else Color3.fromRGB(255, 248, 224),
			secondaryColor = Color3.fromRGB(255, 208, 66),
			darkOutlineColor = Color3.fromRGB(10, 10, 14),
		}
	elseif style == "StandViolet" then
		return {
			primaryColor = Color3.fromRGB(184, 96, 255),
			secondaryColor = Color3.fromRGB(74, 236, 255),
			darkOutlineColor = Color3.fromRGB(10, 10, 14),
		}
	elseif style == "NenAmber" then
		return {
			primaryColor = Color3.fromRGB(98, 244, 118),
			secondaryColor = Color3.fromRGB(255, 214, 72),
			darkOutlineColor = Color3.fromRGB(10, 10, 14),
		}
	end

	return {
		primaryColor = cfg.AccentColor,
		secondaryColor = Color3.fromRGB(255, 235, 185),
		darkOutlineColor = DEFAULT_DARK_INK,
	}
end

function CombatVFX.RegularSlash(cframe: CFrame, colorTheme: ColorTheme?, scale: number?, flipAngle: number?)
	local theme = resolveTheme(colorTheme)
	local s = math.max(0.35, scale or 1.0)
	local cf = cframe * CFrame.Angles(0, 0, math.rad(flipAngle or 0))
	AnimeVFX.EmitTemplate("RegularSlash", cf, theme.primaryColor, theme.secondaryColor, s)
end

function CombatVFX.BetterSlash(cframe: CFrame, colorTheme: ColorTheme?, scale: number?)
	local theme = resolveTheme(colorTheme)
	local s = math.max(0.45, scale or 1.0)
	AnimeVFX.EmitTemplate("BetterSlash", cframe, theme.primaryColor, theme.secondaryColor, s)
end

function CombatVFX.PunchWithWind(cframe: CFrame, direction: Vector3, colorTheme: ColorTheme?, isHeavy: boolean?)
	local theme = resolveTheme(colorTheme)
	local heavy = isHeavy == true
	local dir = if direction.Magnitude > 1e-3 then direction.Unit else cframe.LookVector
	local pos = cframe.Position
	local orientedCF = safeLookAt(pos, pos + dir)
	AnimeVFX.EmitTemplate("Punch", orientedCF, theme.primaryColor, theme.secondaryColor, if heavy then 1.38 else 1.0)
	AnimeVFX.EmitTemplate("PunchWind", orientedCF * CFrame.new(0, 0, -1.6), theme.primaryColor, theme.secondaryColor, if heavy then 1.32 else 1.0)
end

function CombatVFX.GroundImpact(
	hitPosition: Vector3,
	surfaceNormal: Vector3,
	material: Enum.Material?,
	colorTheme: ColorTheme?,
	intensity: number?,
	surfaceColor: Color3?
)
	local theme = resolveTheme(colorTheme)
	AnimeVFX.SpawnSurfaceImpact(hitPosition, surfaceNormal, surfaceColor, material, theme.primaryColor, intensity)
end

function CombatVFX.DashVFX(rootPart: BasePart, moveDirection: Vector3, colorTheme: ColorTheme?)
	if not rootPart or not rootPart.Parent then
		return
	end
	local theme = resolveTheme(colorTheme)
	AnimeVFX.SpawnDashWind(rootPart, moveDirection, theme.primaryColor)
end

function CombatVFX.CriticalVFX(
	hitPosition: Vector3,
	colorTheme: ColorTheme?,
	variant: CriticalVariant?,
	attackerModel: Model?,
	targetModel: Model?
)
	local theme = resolveTheme(colorTheme)
	AnimeVFX.SpawnCriticalImpact(hitPosition, theme.primaryColor, variant or "Default", attackerModel, targetModel)
end

return CombatVFX
