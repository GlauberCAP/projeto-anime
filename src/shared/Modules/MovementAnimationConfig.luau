--!strict
-- MovementAnimationConfig.luau
-- Configuração central do sistema de movimentação e máquina de estados de animação (R15).
-- IMPORTANTE: Nenhum AnimationId fictício é inventado aqui.
-- Para ativar animações nativas criadas no Roblox Animation Editor:
--   1) Cole o "rbxassetid://<SEU_ID>" diretamente nos objetos Animation dentro de
--      ReplicatedStorage.Animations.Movement.{Idle, Walk, Run, Jump, Fall, Landing}, OU
--   2) Preencha os campos AnimationId abaixo (global ou por personagem em CharacterOverrides).
-- Enquanto um slot estiver vazio (""), o jogo utiliza automaticamente o fallback procedural R15
-- sincronizado com a mesma máquina de estados, sem erros nem avisos de asset inválido.

export type LocomotionState = "Idle" | "Walking" | "Running" | "Jumping" | "Falling" | "Landing"

export type AnimationChannelName =
	"Locomotion"
	| "Mobility"
	| "Defense"
	| "Combat"
	| "HitReact"
	| "Transformation"
	| "Override"

export type StateAnimationSpec = {
	AssetName: string,
	AnimationId: string,
	Priority: Enum.AnimationPriority,
	Looped: boolean,
	DefaultFadeIn: number,
	DefaultFadeOut: number,
	ReferenceSpeed: number?,
	MinPlaybackSpeed: number?,
	MaxPlaybackSpeed: number?,
}

export type ChannelSpec = {
	Priority: Enum.AnimationPriority,
	DefaultFadeIn: number,
	DefaultFadeOut: number,
	LocksLocomotion: boolean,
}

local MovementAnimationConfig = {}

MovementAnimationConfig.States = {
	Idle = "Idle" :: LocomotionState,
	Walking = "Walking" :: LocomotionState,
	Running = "Running" :: LocomotionState,
	Jumping = "Jumping" :: LocomotionState,
	Falling = "Falling" :: LocomotionState,
	Landing = "Landing" :: LocomotionState,
}

-- Especificação dos 6 estados base de locomoção.
-- Deixe AnimationId = "" até publicar as animações reais no Roblox Studio.
MovementAnimationConfig.StateSpecs = {
	Idle = {
		AssetName = "Idle",
		AnimationId = "",
		Priority = Enum.AnimationPriority.Idle,
		Looped = true,
		DefaultFadeIn = 0.20,
		DefaultFadeOut = 0.16,
		ReferenceSpeed = nil,
		MinPlaybackSpeed = 0.9,
		MaxPlaybackSpeed = 1.1,
	},
	Walking = {
		AssetName = "Walk",
		AnimationId = "",
		Priority = Enum.AnimationPriority.Movement,
		Looped = true,
		DefaultFadeIn = 0.16,
		DefaultFadeOut = 0.16,
		ReferenceSpeed = 16.0,
		MinPlaybackSpeed = 0.50,
		MaxPlaybackSpeed = 1.45,
	},
	Running = {
		AssetName = "Run",
		AnimationId = "",
		Priority = Enum.AnimationPriority.Movement,
		Looped = true,
		DefaultFadeIn = 0.14,
		DefaultFadeOut = 0.16,
		ReferenceSpeed = 24.0,
		MinPlaybackSpeed = 0.72,
		MaxPlaybackSpeed = 1.65,
	},
	Jumping = {
		AssetName = "Jump",
		AnimationId = "",
		Priority = Enum.AnimationPriority.Movement,
		Looped = false,
		DefaultFadeIn = 0.08,
		DefaultFadeOut = 0.14,
		ReferenceSpeed = nil,
		MinPlaybackSpeed = 1.0,
		MaxPlaybackSpeed = 1.15,
	},
	Falling = {
		AssetName = "Fall",
		AnimationId = "",
		Priority = Enum.AnimationPriority.Movement,
		Looped = true,
		DefaultFadeIn = 0.18,
		DefaultFadeOut = 0.10,
		ReferenceSpeed = nil,
		MinPlaybackSpeed = 0.95,
		MaxPlaybackSpeed = 1.15,
	},
	Landing = {
		AssetName = "Landing",
		AnimationId = "",
		Priority = Enum.AnimationPriority.Action,
		Looped = false,
		DefaultFadeIn = 0.06,
		DefaultFadeOut = 0.14,
		ReferenceSpeed = nil,
		MinPlaybackSpeed = 0.90,
		MaxPlaybackSpeed = 1.25,
	},
} :: { [LocomotionState]: StateAnimationSpec }

-- Overrides opcionais por personagem (ex.: corrida ninja do Naruto/Sasuke ou postura de espadão do Asta/Ichigo).
-- Mantenha vazio até criar animações dedicadas no Roblox Animation Editor.
MovementAnimationConfig.CharacterOverrides = {
	Natsu = {},
	Goku = {},
	Naruto = {},
	Sasuke = {},
	Ichigo = {},
	Luffy = {},
	Asta = {},
	Yuji = {},
	Jotaro = {},
	Gon = {},
} :: { [string]: { [LocomotionState]: string } }

-- Matriz de fadeTime (segundos) para transições suaves sem cortes bruscos entre estados.
MovementAnimationConfig.TransitionFades = {
	["Idle->Walking"] = 0.16,
	["Idle->Running"] = 0.14,
	["Idle->Jumping"] = 0.07,
	["Idle->Falling"] = 0.14,

	["Walking->Idle"] = 0.18,
	["Walking->Running"] = 0.14,
	["Walking->Jumping"] = 0.08,
	["Walking->Falling"] = 0.14,

	["Running->Idle"] = 0.22,
	["Running->Walking"] = 0.16,
	["Running->Jumping"] = 0.08,
	["Running->Falling"] = 0.14,

	["Jumping->Falling"] = 0.18,
	["Jumping->Landing"] = 0.07,
	["Jumping->Idle"] = 0.12,
	["Jumping->Walking"] = 0.12,
	["Jumping->Running"] = 0.10,

	["Falling->Landing"] = 0.06,
	["Falling->Idle"] = 0.14,
	["Falling->Walking"] = 0.12,
	["Falling->Running"] = 0.11,

	["Landing->Idle"] = 0.17,
	["Landing->Walking"] = 0.12,
	["Landing->Running"] = 0.11,
	["Landing->Jumping"] = 0.07,
} :: { [string]: number }

-- Canais preparados para expansão futura (Dash, Air Dash, Double Jump, Esquiva, Block,
-- Knockback, Stun, Combos, Ataques básicos, Habilidades especiais e Transformações)
-- sem precisar reconstruir a máquina de estados base.
MovementAnimationConfig.Channels = {
	Locomotion = {
		Priority = Enum.AnimationPriority.Movement,
		DefaultFadeIn = 0.14,
		DefaultFadeOut = 0.12,
		LocksLocomotion = false,
	},
	Mobility = {
		-- Dash, Air Dash, Double Jump, Esquiva
		Priority = Enum.AnimationPriority.Action,
		DefaultFadeIn = 0.06,
		DefaultFadeOut = 0.12,
		LocksLocomotion = true,
	},
	Defense = {
		-- Block, Parry
		Priority = Enum.AnimationPriority.Action,
		DefaultFadeIn = 0.08,
		DefaultFadeOut = 0.12,
		LocksLocomotion = false,
	},
	Combat = {
		-- Combos, Ataques básicos (M1), Habilidades especiais
		Priority = Enum.AnimationPriority.Action2,
		DefaultFadeIn = 0.06,
		DefaultFadeOut = 0.12,
		LocksLocomotion = true,
	},
	HitReact = {
		-- Knockback, Stun, Guard Break
		Priority = Enum.AnimationPriority.Action3,
		DefaultFadeIn = 0.05,
		DefaultFadeOut = 0.14,
		LocksLocomotion = true,
	},
	Transformation = {
		-- Transformações / Awakening cutscenes
		Priority = Enum.AnimationPriority.Action4,
		DefaultFadeIn = 0.10,
		DefaultFadeOut = 0.18,
		LocksLocomotion = true,
	},
	Override = {
		-- Grabs / Cutscenes / Cinematics
		Priority = Enum.AnimationPriority.Action4,
		DefaultFadeIn = 0.05,
		DefaultFadeOut = 0.15,
		LocksLocomotion = true,
	},
} :: { [AnimationChannelName]: ChannelSpec }

-- Parâmetros de física responsiva, cadência calibrada (sem foot sliding) e sensação de peso estilo anime arena.
MovementAnimationConfig.Movement = {
	-- Limiares da FSM de locomoção (com histerese para evitar tremor Walk <-> Run)
	MoveEnterSpeed = 0.75,
	MoveExitSpeed = 0.42,
	RunEnterSpeed = 18.2,
	RunExitSpeed = 16.4,
	JumpAscendVelocity = 5.5,
	FallVelocityThreshold = -5.0,
	CoyoteGroundGrace = 0.08,

	-- Aterrissagem dinâmica proporcional à velocidade de queda
	MinLandingFallSpeed = -13.5,
	HardLandingFallSpeed = -58.0,
	LandingDurationMin = 0.15,
	LandingDurationMax = 0.30,
	LandingMoveExitFraction = 0.62,

	-- Comprimento calibrado de passada R15 (studs por ciclo completo 2π = 2 passos)
	-- Alinha velocidade angular das pernas ao deslocamento real para eliminar foot sliding.
	WalkStrideDistance = 10.2,
	RunStrideDistance = 11.6,

	-- Curvas de aceleração/desaceleração (studs/s²)
	WalkAccelRate = 56.0,
	SprintAccelRate = 38.0,
	DecelRate = 32.0,
	StopBrakeRate = 62.0,
	AirControlWalkSpeedFloor = 0.78,

	-- Sensação de peso ao inverter bruscamente a direção (W <-> S / A <-> D)
	ReversalDotThreshold = -0.25,
	ReversalMinSpeed = 13.5,
	ReversalSlowFactor = 0.64,
	ReversalDuration = 0.12,

	-- Amortecimento sutil de velocidade ao aterrissar de saltos altos
	LandingSpeedFactorMin = 0.88,
	LandingSpeedFactorMax = 0.68,

	-- Rotação natural em terceira pessoa (rad/s)
	TurnRateWalk = 14.5,
	TurnRateRun = 17.5,
	TurnRateAir = 8.5,
	TurnRateShiftLock = 30.0,
	TurnRateReversalBoost = 1.45,

	-- Câmera dinâmica sutil (somada de forma limpa ao FOV e offset de combate)
	SprintFovBonus = 4.2,
	HyperSprintFovBonus = 7.2,
	FovSmoothing = 9.0,
	StrafeCameraOffsetMax = 0.24,
	SprintCameraDropY = -0.08,
	JumpCameraLiftY = 0.11,
}

function MovementAnimationConfig.IsValidAnimationId(animId: string?): boolean
	if typeof(animId) ~= "string" then
		return false
	end
	if animId == "" then
		return false
	end
	return string.match(animId, "^rbxassetid://[1-9]%d*$") ~= nil
end

function MovementAnimationConfig.GetTransitionFade(fromState: LocomotionState?, toState: LocomotionState): number
	if fromState then
		local key = fromState .. "->" .. toState
		local configured = MovementAnimationConfig.TransitionFades[key]
		if configured ~= nil then
			return configured
		end
	end
	local spec = MovementAnimationConfig.StateSpecs[toState]
	return if spec then spec.DefaultFadeIn else 0.14
end

return MovementAnimationConfig
