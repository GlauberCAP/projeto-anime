--!strict

-- Sistema de áudio espacial reutilizável com canais permanentes pré-carregados (0ms delay / zero GC em combate).
-- Regras padrão para todos os personagens atuais e futuros:
--   • Style = "Punch": som seco de soco em saco de areia (sem explosão)
--   • Style = "Slash": som de corte de espada/lâmina de anime (Asta, Ichigo, futuros espadachins)
--   • Blocked = true : reutiliza o som base porém abafado por Equalizer (som falho de "colchão")
--   • GuardBreak     : som nítido de vidro quebrando
--   • Element        : camadas combináveis de Fogo ("Fire"), Eletricidade ("Lightning" - só quando há raios reais), Energia ("Energy"), Vento ("Wind") ou Antimagia ("AntiMagic")
--   • HasExplosion   : reservado exclusivamente para habilidades com impacto explosivo real

local ContentProvider = game:GetService("ContentProvider")
local Workspace = game:GetService("Workspace")

local CombatSFX = {}

export type AttackStyle = "Punch" | "Slash"
export type ElementType = "None" | "Fire" | "Lightning" | "Energy" | "Wind" | "AntiMagic"

export type HitAudioProfile = {
	Style: AttackStyle?,
	Heavy: boolean?,
	Element: ElementType?,
	HasExplosion: boolean?,
	Blocked: boolean?,
}

type SoundDef = {
	Id: string,
	Polyphony: number,
	StartAt: number?,
	MaxDuration: number?,
}

-- IDs oficiais públicos verificados (ProSoundEffects / Roblox) selecionados por duração curta e ataque instantâneo
local SOUND_DEFS: { [string]: SoundDef } = {
	-- Socos secos em saco de areia (0.5s - 0.8s, sem cauda longa nem explosão)
	PunchBag1 = { Id = "rbxassetid://9113570289", Polyphony = 4, StartAt = 0.02, MaxDuration = 0.45 },
	PunchBag2 = { Id = "rbxassetid://9113565281", Polyphony = 4, StartAt = 0.02, MaxDuration = 0.45 },
	PunchBag3 = { Id = "rbxassetid://9113569029", Polyphony = 4, StartAt = 0.02, MaxDuration = 0.45 },
	PunchBag4 = { Id = "rbxassetid://9113566937", Polyphony = 4, StartAt = 0.01, MaxDuration = 0.40 },
	PunchHeavy = { Id = "rbxassetid://9113567601", Polyphony = 3, StartAt = 0.02, MaxDuration = 0.55 },
	PunchWhoosh = { Id = "rbxassetid://9120729007", Polyphony = 4, StartAt = 0.04, MaxDuration = 0.36 },

	-- Cortes de espada de anime (sem eletricidade, ataque rápido)
	SwordSwing = { Id = "rbxassetid://9120972321", Polyphony = 4, StartAt = 0.02, MaxDuration = 0.40 },
	SwordSwoosh = { Id = "rbxassetid://9119749263", Polyphony = 3, StartAt = 0.03, MaxDuration = 0.45 },
	SwordSliceHit = { Id = "rbxassetid://9114485291", Polyphony = 4, StartAt = 0.02, MaxDuration = 0.45 },
	SwordMetalHit = { Id = "rbxassetid://9113449585", Polyphony = 3, StartAt = 0.02, MaxDuration = 0.45 },

	-- Quebra de defesa (vidro quebrando)
	GlassBreak1 = { Id = "rbxassetid://9114591515", Polyphony = 2, StartAt = 0.02, MaxDuration = 1.25 },
	GlassBreak2 = { Id = "rbxassetid://9114590297", Polyphony = 2, StartAt = 0.02, MaxDuration = 1.25 },

	-- Eletricidade / raios (uso exclusivo em golpes elétricos como Fulgor Negro)
	ElectricBurst = { Id = "rbxassetid://9114246999", Polyphony = 3, StartAt = 0.0, MaxDuration = 0.45 },
	ElectricArc = { Id = "rbxassetid://9114251361", Polyphony = 2, StartAt = 0.0, MaxDuration = 0.60 },

	-- Fogo (Natsu / Kyuubi - buracos curtos sem loop infinito)
	FireWhoosh = { Id = "rbxassetid://9114446852", Polyphony = 3, StartAt = 0.04, MaxDuration = 0.70 },
	FireBurst = { Id = "rbxassetid://9117987278", Polyphony = 3, StartAt = 0.04, MaxDuration = 0.85 },

	-- Vento / Dash / Pressão de Energia / Ki / Reiatsu (totalmente SEM eletricidade nem explosão)
	DashWind = { Id = "rbxassetid://9120704978", Polyphony = 4, StartAt = 0.02, MaxDuration = 0.42 },
	EnergyWhoosh = { Id = "rbxassetid://9125648149", Polyphony = 3, StartAt = 0.03, MaxDuration = 0.62 },
	EnergyPressure = { Id = "rbxassetid://9125577419", Polyphony = 3, StartAt = 0.04, MaxDuration = 0.78 },
	EnergyCharge = { Id = "rbxassetid://9125805579", Polyphony = 2, StartAt = 0.02, MaxDuration = 0.95 },

	-- Impacto pesado / Explosão real (som grave de impacto explosivo, sem zaps elétricos)
	ExplosionImpact = { Id = "rbxassetid://9116973350", Polyphony = 3, StartAt = 0.01, MaxDuration = 0.70 },
	ExplosionHeavy = { Id = "rbxassetid://9116973593", Polyphony = 3, StartAt = 0.01, MaxDuration = 0.95 },
}

local PUNCH_KEYS = { "PunchBag1", "PunchBag2", "PunchBag3", "PunchBag4" }
local POOL_HIDE_POS = Vector3.new(0, -5000, 0)

type ChannelSlot = {
	Part: Part,
	Sound: Sound,
	MuffleEq: EqualizerSoundEffect,
	Token: number,
	MaxDuration: number?,
	StartAt: number,
}

type KeyBank = {
	Slots: { ChannelSlot },
	Cursor: number,
}

local banks: { [string]: KeyBank } = {}
local initialized = false

function CombatSFX.Init()
	if initialized then
		return
	end
	initialized = true

	local folder = Workspace:FindFirstChild("CombatSFXPool")
	if folder then
		folder:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "CombatSFXPool"
	folder.Parent = Workspace

	local preloadSounds: { Instance } = {}

	for key, def in SOUND_DEFS do
		local slots: { ChannelSlot } = {}
		for i = 1, def.Polyphony do
			local p = Instance.new("Part")
			p.Name = key .. "_" .. tostring(i)
			p.Size = Vector3.new(0.2, 0.2, 0.2)
			p.Transparency = 1
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Position = POOL_HIDE_POS
			p.Parent = folder

			-- SoundId definido uma única vez e nunca mutado em combate => 0ms de atraso ao tocar
			local s = Instance.new("Sound")
			s.SoundId = def.Id
			s.RollOffMode = Enum.RollOffMode.InverseTapered
			s.RollOffMinDistance = 14
			s.RollOffMaxDistance = 95
			s.Parent = p

			local eq = Instance.new("EqualizerSoundEffect")
			eq.Name = "BlockMuffle"
			eq.LowGain = 4.0
			eq.MidGain = -24
			eq.HighGain = -60
			eq.Enabled = false
			eq.Parent = s

			table.insert(preloadSounds, s)
			table.insert(slots, {
				Part = p,
				Sound = s,
				MuffleEq = eq,
				Token = 0,
				MaxDuration = def.MaxDuration,
				StartAt = def.StartAt or 0,
			})
		end
		banks[key] = { Slots = slots, Cursor = 1 }
	end

	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(preloadSounds)
		end)
	end)
end

local function playKey(key: string, pos: Vector3, volume: number, speed: number, muffled: boolean?)
	if not initialized then
		CombatSFX.Init()
	end
	local bank = banks[key]
	if not bank then
		return
	end

	local slot = bank.Slots[bank.Cursor]
	bank.Cursor = (bank.Cursor % #bank.Slots) + 1

	slot.Token += 1
	local myToken = slot.Token
	slot.Part.Position = pos
	slot.MuffleEq.Enabled = (muffled == true)

	local s = slot.Sound
	s:Stop()
	s.Volume = volume
	s.PlaybackSpeed = speed * (0.96 + math.random() * 0.08)
	s.TimePosition = slot.StartAt
	s:Play()

	if slot.MaxDuration then
		local dur = slot.MaxDuration
		task.delay(dur / math.max(0.5, s.PlaybackSpeed), function()
			if slot.Token == myToken and s.IsPlaying then
				s:Stop()
			end
		end)
	end
end

local function playElementLayer(pos: Vector3, element: ElementType?, heavy: boolean?)
	if not element or element == "None" then
		return
	end
	if element == "Fire" then
		playKey(if heavy then "FireBurst" else "FireWhoosh", pos, if heavy then 0.56 else 0.36, if heavy then 1.0 else 1.15)
	elseif element == "Lightning" then
		playKey("ElectricBurst", pos, if heavy then 0.62 else 0.44, if heavy then 0.96 else 1.15)
		if heavy then
			playKey("ElectricArc", pos, 0.46, 1.05)
		end
	elseif element == "Energy" then
		-- Energia (Ki do Goku / Reiatsu do Ichigo): pressão aérea limpa, sem som elétrico
		playKey(if heavy then "EnergyPressure" else "EnergyWhoosh", pos, if heavy then 0.46 else 0.30, if heavy then 1.02 else 1.18)
	elseif element == "Wind" then
		playKey("DashWind", pos, if heavy then 0.52 else 0.36, if heavy then 0.96 else 1.14)
	elseif element == "AntiMagic" then
		if heavy then
			playKey("SwordMetalHit", pos, 0.28, 0.82)
		end
	end
end

-- Swing de ataque (soco no ar ou corte de espada de anime)
function CombatSFX.PlaySwing(pos: Vector3, isSword: boolean, isFinisher: boolean, element: ElementType?)
	if isSword then
		playKey("SwordSwing", pos, if isFinisher then 0.50 else 0.36, if isFinisher then 0.94 else 1.14)
		playKey("SwordSwoosh", pos, if isFinisher then 0.32 else 0.22, if isFinisher then 1.05 else 1.24)
	else
		playKey("PunchWhoosh", pos, if isFinisher then 0.40 else 0.28, if isFinisher then 1.0 else 1.24)
	end
	if isFinisher and element and element ~= "None" and element ~= "AntiMagic" then
		playElementLayer(pos, element, false)
	end
end

-- Impacto inteligente baseado nas regras: Soco (saco de areia), Espada (corte), Bloqueio ("colchão"), Elemento e Explosão
function CombatSFX.PlayImpact(pos: Vector3, profile: HitAudioProfile)
	local style: AttackStyle = profile.Style or "Punch"
	local heavy = profile.Heavy == true
	local blocked = profile.Blocked == true
	local element: ElementType = profile.Element or "None"

	if blocked then
		-- Mesmo som base do ataque porém abafado e sem brilho (som falho de socar um colchão)
		if style == "Slash" then
			playKey("SwordSliceHit", pos, 0.42, 0.68, true)
		else
			local punchKey = PUNCH_KEYS[math.random(1, #PUNCH_KEYS)]
			playKey(punchKey, pos, 0.46, 0.72, true)
		end
		return
	end

	if style == "Slash" then
		playKey("SwordSliceHit", pos, if heavy then 0.62 else 0.48, if heavy then 0.96 else 1.12)
		playKey("SwordMetalHit", pos, if heavy then 0.42 else 0.26, if heavy then 0.98 else 1.18)
	else
		if heavy then
			playKey("PunchHeavy", pos, 0.68, 0.88)
			playKey("PunchBag1", pos, 0.44, 0.82)
		else
			local punchKey = PUNCH_KEYS[math.random(1, #PUNCH_KEYS)]
			playKey(punchKey, pos, 0.58, 1.02)
		end
	end

	if element ~= "None" then
		playElementLayer(pos, element, heavy)
	end

	if profile.HasExplosion then
		playKey(if heavy then "ExplosionHeavy" else "ExplosionImpact", pos, if heavy then 0.66 else 0.48, if heavy then 0.96 else 1.08)
	end
end

-- Compatibilidade com chamadas existentes
function CombatSFX.PlayHit(pos: Vector3, isHeavy: boolean, isSword: boolean)
	CombatSFX.PlayImpact(pos, {
		Style = if isSword then "Slash" else "Punch",
		Heavy = isHeavy,
		Element = "None",
		HasExplosion = false,
	})
end

function CombatSFX.PlayBlock(pos: Vector3, isGuardBreak: boolean, blockedSword: boolean?)
	if isGuardBreak then
		CombatSFX.PlayGuardBreak(pos)
	else
		CombatSFX.PlayImpact(pos, {
			Style = if blockedSword then "Slash" else "Punch",
			Blocked = true,
		})
	end
end

-- Quebra de defesa: som nítido de vidro quebrando
function CombatSFX.PlayGuardBreak(pos: Vector3)
	playKey("GlassBreak1", pos, 0.72, 1.04)
	playKey("GlassBreak2", pos, 0.48, 0.96)
end

-- Dash / Shunpo / Avanço rápido (corte seco no ar, sem explosão)
function CombatSFX.PlayDash(pos: Vector3, element: ElementType?)
	playKey("DashWind", pos, 0.38, 1.15)
	if element == "Fire" then
		playKey("FireWhoosh", pos, 0.30, 1.24)
	elseif element == "Lightning" then
		playKey("ElectricBurst", pos, 0.34, 1.22)
	elseif element == "Energy" then
		playKey("EnergyWhoosh", pos, 0.28, 1.18)
	end
end

-- Carregamento de habilidade (Kamehameha, Rasengan, Black Flash, etc.)
function CombatSFX.PlayCharge(pos: Vector3, element: ElementType)
	if element == "Energy" then
		playKey("EnergyCharge", pos, 0.46, 1.02)
	elseif element == "Fire" then
		playKey("FireWhoosh", pos, 0.46, 0.98)
	elseif element == "Lightning" then
		playKey("ElectricArc", pos, 0.50, 1.12)
	elseif element == "Wind" then
		playKey("EnergyCharge", pos, 0.44, 1.18)
	elseif element == "AntiMagic" then
		playKey("SwordMetalHit", pos, 0.36, 0.92)
	end
end

-- Explosão real (reservada apenas para skills de impacto explosivo / crateras)
function CombatSFX.PlayExplosion(pos: Vector3, heavy: boolean?, element: ElementType?)
	if heavy then
		playKey("ExplosionHeavy", pos, 0.72, 0.96)
		playKey("ExplosionImpact", pos, 0.50, 0.88)
	else
		playKey("ExplosionImpact", pos, 0.52, 1.08)
	end
	if element and element ~= "None" then
		playElementLayer(pos, element, heavy)
	end
end

-- Black Flash / Impacto Elétrico Extremo: soco pesado + descarga elétrica intensa
function CombatSFX.PlayBlackFlash(pos: Vector3, isCrit: boolean)
	CombatSFX.PlayImpact(pos, {
		Style = "Punch",
		Heavy = true,
		Element = "Lightning",
		HasExplosion = isCrit,
	})
end

return CombatSFX
