--!strict

-- Regras de cópia do Sharingan [R] do Sasuke:
-- * Narutoverso (Naruto base, Sasuke base, kunai/shuriken): copiáveis; skills do Manto da Kurama NÃO são copiáveis.
-- * Exceção Fairy Tail: somente "Roar" do Natsu é copiável (dragão/fogo soprado).
-- * Habilidades físicas/corpo a corpo comuns de outros universos (Combo Meteoro do Goku; Punho Divergente, Chute Manji, Investida Brutal e Arrancada do Yuji)
--   são copiáveis SEM efeitos azuis de Energia Amaldiçoada, SEM chance de Fulgor Negro e SEM efeitos especiais de Ki/aura.
-- * Técnicas especiais de outros universos (Kamehameha, Kaioken, Antimagia, Getsuga Tensho, Gomu Gomu, Stand, Nen, etc.) NÃO são copiáveis.

export type CopyEvalResult = {
	CanCopy: boolean,
	Reason: string?,
	ReasonKey: string?,
	IsUtility: boolean?,
	NoCursedVFX: boolean?,
	DisableBlackFlash: boolean?,
	NoSpecialVFX: boolean?,
}

local SharinganCopyConfig = {}

local KURAMA_SKILLS: { [string]: boolean } = {
	KuramaStretchGrab = true,
	KuramaStretchRasengan = true,
	KuramaUndergroundGrab = true,
	KuramaRushCombo = true,
	KuramaRoar = true,
	KyuubiFury = true,
}

local YUJI_MELEE_SKILLS: { [string]: boolean } = {
	DivergentFist = true,
	ManjiKick = true,
	ManjiDropkick = true,
	CursedRush = true,
	CursedSprint = true,
}

local NARUTO_BASE_SKILLS: { [string]: boolean } = {
	UzumakiBarrage = true,
	CloneRush = true,
	Rasengan = true,
	FuumaShuriken = true,
}

local SASUKE_SKILLS: { [string]: boolean } = {
	SasukeShuriken = true,
	FireballJutsu = true,
	Chidori = true,
	ShishiRendan = true,
}

local COPYABLE_UTILITIES: { [string]: boolean } = {
	UtilityKunai = true,
	UtilityShuriken = true,
}

function SharinganCopyConfig.Evaluate(skillId: string?, sourceCharId: string?, sourceWasAwakened: boolean?): CopyEvalResult
	if not skillId or skillId == "" then
		return {
			CanCopy = false,
			ReasonKey = "Sharingan_Reason_NoRecent",
			Reason = "No recent skill to copy.",
		}
	end

	if COPYABLE_UTILITIES[skillId] then
		return {
			CanCopy = true,
			IsUtility = true,
		}
	end

	if skillId == "Sharingan" then
		return {
			CanCopy = false,
			ReasonKey = "Sharingan_Reason_Sharingan",
			Reason = "Cannot copy another Sharingan.",
		}
	end

	if KURAMA_SKILLS[skillId] or (sourceCharId == "Naruto" and sourceWasAwakened == true) then
		return {
			CanCopy = false,
			ReasonKey = "Sharingan_Reason_Kurama",
			Reason = "Nine-Tails Cloak techniques cannot be copied!",
		}
	end

	if NARUTO_BASE_SKILLS[skillId] or SASUKE_SKILLS[skillId] then
		return {
			CanCopy = true,
		}
	end

	if skillId == "Roar" then
		return {
			CanCopy = true,
		}
	end

	if skillId == "MeteorFlurry" then
		return {
			CanCopy = true,
			NoSpecialVFX = true,
		}
	end

	if YUJI_MELEE_SKILLS[skillId] then
		return {
			CanCopy = true,
			NoCursedVFX = true,
			DisableBlackFlash = true,
		}
	end

	return {
		CanCopy = false,
		ReasonKey = "Sharingan_Reason_Special",
		Reason = "Special techniques from other universes cannot be copied!",
	}
end

return SharinganCopyConfig
