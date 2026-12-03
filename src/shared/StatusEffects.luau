--!strict

-- Registro centralizado de Status Effects (efeitos contínuos / estados negativos/positivos).
-- Estruturado para permitir adicionar facilmente novos efeitos no futuro (Veneno, Sangramento, Gelo, Eletricidade, etc.).

local Workspace = game:GetService("Workspace")

export type StatusEffectId = "Fire" | "Paralyze" | string
export type StackMode = "Refresh" | "Ignore" | "Stack"

export type StatusEffectDef = {
	Id: StatusEffectId,
	DisplayName: string,
	ShortLabel: string,
	Duration: number,
	TickInterval: number,
	TotalDamage: number,
	StackMode: StackMode,
	MaxStacks: number?,
	PrimaryColor: Color3,
	SecondaryColor: Color3,
	MoveSpeedMultiplier: number?,
	CanKill: boolean?,
}

export type ActiveStatusSnapshot = {
	Id: StatusEffectId,
	Def: StatusEffectDef,
	Remaining: number,
	Duration: number,
}

local StatusEffects = {}

StatusEffects.AttributePrefix = "Status_"
StatusEffects.Order = { "Fire", "Paralyze" }

StatusEffects.ById = {
	Fire = {
		Id = "Fire",
		DisplayName = "Em Chamas",
		ShortLabel = "FOGO",
		Duration = 5.0,
		TickInterval = 1.0,
		TotalDamage = 15,
		StackMode = "Refresh",
		PrimaryColor = Color3.fromRGB(255, 130, 28),
		SecondaryColor = Color3.fromRGB(255, 240, 155),
		CanKill = true,
	},
	Paralyze = {
		Id = "Paralyze",
		DisplayName = "Paralisia",
		ShortLabel = "PARALISIA",
		Duration = 1.5,
		TickInterval = 0.5,
		TotalDamage = 0,
		StackMode = "Refresh",
		PrimaryColor = Color3.fromRGB(92, 205, 255),
		SecondaryColor = Color3.fromRGB(235, 248, 255),
		MoveSpeedMultiplier = 0,
		CanKill = false,
	},
} :: { [string]: StatusEffectDef }

function StatusEffects.Get(statusId: string?): StatusEffectDef?
	if typeof(statusId) ~= "string" then
		return nil
	end
	return StatusEffects.ById[statusId]
end

function StatusEffects.GetFlagAttribute(statusId: string): string
	return StatusEffects.AttributePrefix .. statusId
end

function StatusEffects.GetUntilAttribute(statusId: string): string
	return StatusEffects.AttributePrefix .. statusId .. "Until"
end

function StatusEffects.GetRemaining(character: Model?, statusId: string): number
	if not character or not character.Parent then
		return 0
	end
	if character:GetAttribute(StatusEffects.GetFlagAttribute(statusId)) ~= true then
		return 0
	end
	local untilAttr = character:GetAttribute(StatusEffects.GetUntilAttribute(statusId))
	if typeof(untilAttr) == "number" then
		return math.max(0, untilAttr - Workspace:GetServerTimeNow())
	end
	local def = StatusEffects.Get(statusId)
	return if def then def.Duration else 0
end

function StatusEffects.GetCharacterActive(character: Model?): { ActiveStatusSnapshot }
	local out: { ActiveStatusSnapshot } = {}
	if not character or not character.Parent then
		return out
	end
	local serverNow = Workspace:GetServerTimeNow()
	for _, statusId in StatusEffects.Order do
		local def = StatusEffects.ById[statusId]
		if def and character:GetAttribute(StatusEffects.GetFlagAttribute(statusId)) == true then
			local untilAttr = character:GetAttribute(StatusEffects.GetUntilAttribute(statusId))
			local rem = if typeof(untilAttr) == "number" then math.max(0, untilAttr - serverNow) else def.Duration
			if rem > 0.01 then
				table.insert(out, {
					Id = statusId,
					Def = def,
					Remaining = rem,
					Duration = def.Duration,
				})
			end
		end
	end
	return out
end

return StatusEffects
