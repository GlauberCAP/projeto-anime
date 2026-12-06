--!strict

-- Sistema de áudio espacial reutilizável com canais permanentes pré-carregados (0ms delay / zero GC em combate),
-- SoundGroup com Compressor dinâmico (presença alta sem estourar nem poluir) e loops contínuos por skill.
-- Regras padrão para todos os personagens atuais e futuros:
--   • Style = "Punch": som encorpado de soco em saco de areia (sem explosão)
--   • Style = "Slash": som de corte de espada/lâmina de anime (Asta, Ichigo, futuros espadachins)
--   • Blocked = true : reutiliza o som base porém abafado por Equalizer (som falho de "colchão")
--   • GuardBreak     : som nítido de vidro quebrando
--   • Element        : camadas combináveis de Fogo ("Fire"), Eletricidade ("Lightning" - só quando há raios reais), Energia ("Energy"), Vento ("Wind") ou Antimagia ("AntiMagic")
--   • HasExplosion   : reservado exclusivamente para habilidades com impacto explosivo real

local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CombatSFX = {}

export type AttackStyle = "Punch" | "Slash"
export type ElementType = "None" | "Fire" | "Lightning" | "Energy" | "Wind" | "AntiMagic"

export type HitAudioProfile = {
	Style: AttackStyle?,
	Heavy: boolean?,
	ComboStep: number?,
	Element: ElementType?,
	HasExplosion: boolean?,
	ExplosionScale: number?,
	Blocked: boolean?,
}

type SoundDef = {
	Id: string,
	Polyphony: number,
	StartAt: number?,
	MaxDuration: number?,
	FadeOutTail: boolean?,
	Looped: boolean?,
}

-- IDs oficiais públicos verificados (ProSoundEffects) com presença e ataque imediato
local SOUND_DEFS: { [string]: SoundDef } = {
	-- Socos secos em saco de areia (deixando o grave/ressonância soar sem cortar cedo demais)
	PunchBag1 = { Id = "rbxassetid://9113570289", Polyphony = 4, StartAt = 0.01, MaxDuration = 0.78 },
	PunchBag2 = { Id = "rbxassetid://9113565281", Polyphony = 4, StartAt = 0.01, MaxDuration = 0.78 },
	PunchBag3 = { Id = "rbxassetid://9113569029", Polyphony = 4, StartAt = 0.01, MaxDuration = 0.78 },
	PunchBag4 = { Id = "rbxassetid://9113566937", Polyphony = 4, StartAt = 0.0, MaxDuration = 0.55 },
	PunchHeavy = { Id = "rbxassetid://9119641991", Polyphony = 3, StartAt = 0.02, MaxDuration = 0.88 },
	PunchWhoosh = { Id = "rbxassetid://9120729007", Polyphony = 4, StartAt = 0.03, MaxDuration = 0.48 },

	-- Cortes de espada de anime (impacto metálico + fio cortante, sem eletricidade)
	SwordSwing = { Id = "rbxassetid://9120972321", Polyphony = 4, StartAt = 0.01, MaxDuration = 0.55 },
	SwordSwoosh = { Id = "rbxassetid://9119749263", Polyphony = 3, StartAt = 0.02, MaxDuration = 0.60 },
	SwordSliceHit = { Id = "rbxassetid://9114485291", Polyphony = 4, StartAt = 0.01, MaxDuration = 0.55 },
	SwordMetalHit = { Id = "rbxassetid://9113449585", Polyphony = 4, StartAt = 0.01, MaxDuration = 0.78 },
	MetalClang = { Id = "rbxassetid://9119072660", Polyphony = 4, StartAt = 0.0, MaxDuration = 0.58 },

	-- Quebra de defesa (vidro grosso / janela estilhaçando com ataque instantâneo e duração reduzida pela metade)
	WindowGlassCrash = { Id = "rbxassetid://176703985", Polyphony = 3, StartAt = 0.0, MaxDuration = 0.80, FadeOutTail = true },
	GlassBreak1 = { Id = "rbxassetid://9116938122", Polyphony = 3, StartAt = 0.14, MaxDuration = 0.60, FadeOutTail = true },
	GlassBreak2 = { Id = "rbxassetid://9114590269", Polyphony = 2, StartAt = 0.16, MaxDuration = 0.78, FadeOutTail = true },

	-- Eletricidade / raios (camadas rápidas para mil pássaros do Chidori + Fulgor Negro)
	ElectricBurst = { Id = "rbxassetid://9114246999", Polyphony = 8, StartAt = 0.0, MaxDuration = 0.55 },
	ElectricArc = { Id = "rbxassetid://9114251361", Polyphony = 6, StartAt = 0.0, MaxDuration = 0.75 },

	-- Fogo (Natsu = tocha/fogueira limpa nas mãos + lança-chamas no 2; sem explosões contínuas)
	FireCampfireLoop = { Id = "rbxassetid://9112780462", Polyphony = 4, StartAt = 0.15, Looped = true },
	FireTorchHand = { Id = "rbxassetid://9120192302", Polyphony = 3, StartAt = 0.62, MaxDuration = 1.45 },
	FireTorchWave = { Id = "rbxassetid://9114463016", Polyphony = 4, StartAt = 0.04, MaxDuration = 0.85 },
	FlamethrowerStart = { Id = "rbxassetid://9114446277", Polyphony = 3, StartAt = 0.14, MaxDuration = 0.90 },
	FlamethrowerLoop = { Id = "rbxassetid://9114439212", Polyphony = 3, StartAt = 0.65, Looped = true },
	FireStreamLoop = { Id = "rbxassetid://9125934760", Polyphony = 3, StartAt = 0.05, Looped = true },

	-- Movimento, Pulo, Defesa, Clones, Vento & Energia Ki/Reiatsu (zero momentos de silêncio)
	GuardRaise = { Id = "rbxassetid://9113818686", Polyphony = 3, StartAt = 0.01, MaxDuration = 0.36 },
	ClonePoof = { Id = "rbxassetid://9113044667", Polyphony = 3, StartAt = 0.01, MaxDuration = 0.48 },
	DashWind = { Id = "rbxassetid://9120704978", Polyphony = 5, StartAt = 0.01, MaxDuration = 0.26, FadeOutTail = true },
	AirWhoosh = { Id = "rbxassetid://9116415925", Polyphony = 4, StartAt = 0.05, MaxDuration = 0.72 },
	AirWhooshLoop = { Id = "rbxassetid://9116415925", Polyphony = 3, StartAt = 0.08, Looped = true },
	WindGustLoop = { Id = "rbxassetid://9113840530", Polyphony = 3, StartAt = 0.05, Looped = true },
	EnergyWhoosh = { Id = "rbxassetid://9125648149", Polyphony = 3, StartAt = 0.02, MaxDuration = 0.70 },
	EnergyPressure = { Id = "rbxassetid://9125577419", Polyphony = 3, StartAt = 0.03, MaxDuration = 0.95 },
	EnergyBeamLoop = { Id = "rbxassetid://9125577419", Polyphony = 3, StartAt = 0.05, Looped = true },
	EnergyCharge = { Id = "rbxassetid://9125805579", Polyphony = 3, StartAt = 0.02, MaxDuration = 1.10 },

	-- Explosão real (reservada para impactos explosivos e crateras)
	ExplosionImpact = { Id = "rbxassetid://9116973350", Polyphony = 3, StartAt = 0.01, MaxDuration = 0.80 },
	ExplosionHeavy = { Id = "rbxassetid://9116973593", Polyphony = 3, StartAt = 0.01, MaxDuration = 1.15 },
}

local PUNCH_KEYS = { "PunchBag1", "PunchBag2", "PunchBag3", "PunchBag4" }
local POOL_HIDE_POS = Vector3.new(0, -5000, 0)

type ChannelSlot = {
	Part: Part,
	Sound: Sound,
	MuffleEq: EqualizerSoundEffect,
	PunchBoost: EqualizerSoundEffect?,
	Token: number,
	MaxDuration: number?,
	FadeOutTail: boolean?,
	StartAt: number,
	TargetAnchor: BasePart?,
	IsLoopBusy: boolean,
}

local PUNCH_STEP_PITCHES: { number } = { 0.96, 1.00, 1.05, 1.10 }

type KeyBank = {
	Slots: { ChannelSlot },
	Cursor: number,
}

type ActiveLoopEntry = {
	Key: string,
	Owner: Instance,
	Slot: ChannelSlot,
	Token: number,
}

local banks: { [string]: KeyBank } = {}
local activeLoops: { [string]: ActiveLoopEntry } = {}
local sfxGroup: SoundGroup? = nil
local loopFollowConn: RBXScriptConnection? = nil
local initialized = false

local function ensureLoopHeartbeat()
	if loopFollowConn then
		return
	end
	loopFollowConn = RunService.Heartbeat:Connect(function()
		local anyLoop = false
		for idKey, entry in activeLoops do
			local slot = entry.Slot
			if not entry.Owner.Parent or not slot.Sound.IsPlaying then
				slot.IsLoopBusy = false
				slot.TargetAnchor = nil
				activeLoops[idKey] = nil
				continue
			end
			anyLoop = true
			if slot.TargetAnchor and slot.TargetAnchor.Parent then
				slot.Part.Position = slot.TargetAnchor.Position
			end
		end
		if not anyLoop and loopFollowConn then
			loopFollowConn:Disconnect()
			loopFollowConn = nil
		end
	end)
end

function CombatSFX.Init()
	if initialized then
		return
	end
	initialized = true

	-- Mixer mestre com Compressor para dar presença intensa sem deixar estourado ou poluído
	local existingGroup = SoundService:FindFirstChild("CombatSFXGroup")
	if existingGroup and existingGroup:IsA("SoundGroup") then
		sfxGroup = existingGroup
		local existingComp = existingGroup:FindFirstChild("CombatLimiter")
		if existingComp and existingComp:IsA("CompressorSoundEffect") then
			existingComp.Threshold = -5
			existingComp.Ratio = 3.0
			existingComp.Attack = 0.004
			existingComp.Release = 0.15
			existingComp.GainMakeup = 3.5
		end
	else
		local grp = Instance.new("SoundGroup")
		grp.Name = "CombatSFXGroup"
		grp.Volume = 1.0
		grp.Parent = SoundService

		local comp = Instance.new("CompressorSoundEffect")
		comp.Name = "CombatLimiter"
		comp.Threshold = -5
		comp.Ratio = 3.0
		comp.Attack = 0.004
		comp.Release = 0.15
		comp.GainMakeup = 3.5
		comp.Parent = grp

		sfxGroup = grp
	end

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
			s.SoundGroup = sfxGroup
			s.Looped = (def.Looped == true)
			s.RollOffMode = Enum.RollOffMode.InverseTapered
			s.RollOffMinDistance = 24
			s.RollOffMaxDistance = 125
			s.Parent = p

			local eq = Instance.new("EqualizerSoundEffect")
			eq.Name = "BlockMuffle"
			eq.LowGain = 5.5
			eq.MidGain = -20
			eq.HighGain = -55
			eq.Enabled = false
			eq.Parent = s

			local punchBoost: EqualizerSoundEffect? = nil
			if key == "PunchHeavy" or string.sub(key, 1, 8) == "PunchBag" then
				local boost = Instance.new("EqualizerSoundEffect")
				boost.Name = "PunchBoost"
				boost.LowGain = 3.2
				boost.MidGain = 1.6
				boost.HighGain = 2.6
				boost.Enabled = true
				boost.Parent = s
				punchBoost = boost
			end

			table.insert(preloadSounds, s)
			table.insert(slots, {
				Part = p,
				Sound = s,
				MuffleEq = eq,
				PunchBoost = punchBoost,
				Token = 0,
				MaxDuration = def.MaxDuration,
				FadeOutTail = def.FadeOutTail,
				StartAt = def.StartAt or 0,
				TargetAnchor = nil,
				IsLoopBusy = false,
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

local function playKey(
	key: string,
	pos: Vector3,
	volume: number,
	speed: number,
	muffled: boolean?,
	maxDurationOverride: number?
)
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
	if slot.PunchBoost then
		slot.PunchBoost.Enabled = (muffled ~= true)
	end

	local s = slot.Sound
	s:Stop()
	s.Volume = volume
	s.PlaybackSpeed = speed * (0.96 + math.random() * 0.08)
	s:Play()
	if slot.StartAt > 0 then
		s.TimePosition = slot.StartAt
	end

	local maxDur = maxDurationOverride or slot.MaxDuration
	if maxDur then
		local dur = maxDur / math.max(0.5, s.PlaybackSpeed)
		if slot.FadeOutTail and dur > 0.16 then
			local fadeDur = 0.14
			task.delay(dur - fadeDur, function()
				if slot.Token == myToken and s.IsPlaying then
					TweenService:Create(s, TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Volume = 0 }):Play()
				end
			end)
		end
		task.delay(dur, function()
			if slot.Token == myToken and s.IsPlaying then
				s:Stop()
			end
		end)
	end
end

-- Loop espacial contínuo (fogo constante do Rugido/Asas, fluxo de Kamehameha, furacão de vento, etc.)
function CombatSFX.StartLoop(
	loopTag: string,
	owner: Instance,
	soundKey: string,
	anchorOrPos: BasePart | Vector3,
	duration: number,
	volume: number,
	pitch: number?,
	isStopped: (() -> boolean)?
)
	if not initialized then
		CombatSFX.Init()
	end
	local bank = banks[soundKey]
	if not bank then
		return
	end

	local idKey = tostring(owner) .. "::" .. loopTag
	CombatSFX.StopLoop(owner, loopTag, 0.05)

	-- Escolhe slot livre preferencialmente
	local chosen = bank.Slots[bank.Cursor]
	for _, cand in bank.Slots do
		if not cand.IsLoopBusy then
			chosen = cand
			break
		end
	end
	bank.Cursor = (bank.Cursor % #bank.Slots) + 1

	chosen.Token += 1
	local myToken = chosen.Token
	chosen.IsLoopBusy = true
	chosen.MuffleEq.Enabled = false

	if typeof(anchorOrPos) == "Instance" and anchorOrPos:IsA("BasePart") then
		chosen.TargetAnchor = anchorOrPos
		chosen.Part.Position = anchorOrPos.Position
	elseif typeof(anchorOrPos) == "Vector3" then
		chosen.TargetAnchor = nil
		chosen.Part.Position = anchorOrPos
	end

	local s = chosen.Sound
	s:Stop()
	s.Looped = true
	s.PlaybackSpeed = pitch or 1.0
	s.Volume = volume * 0.55
	s:Play()
	if chosen.StartAt > 0 then
		s.TimePosition = chosen.StartAt
	end
	TweenService:Create(s, TweenInfo.new(0.025, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = volume }):Play()

	activeLoops[idKey] = {
		Key = idKey,
		Owner = owner,
		Slot = chosen,
		Token = myToken,
	}
	ensureLoopHeartbeat()

	task.spawn(function()
		local startClock = os.clock()
		local fadeDur = 0.16
		while (os.clock() - startClock) < math.max(0.1, duration - fadeDur) do
			if chosen.Token ~= myToken or not s.IsPlaying or not owner.Parent then
				return
			end
			if isStopped and isStopped() then
				break
			end
			task.wait(0.05)
		end
		if chosen.Token == myToken and s.IsPlaying then
			local tw = TweenService:Create(s, TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Volume = 0 })
			tw:Play()
			tw.Completed:Wait()
			if chosen.Token == myToken then
				s:Stop()
				chosen.IsLoopBusy = false
				chosen.TargetAnchor = nil
				activeLoops[idKey] = nil
			end
		end
	end)
end

function CombatSFX.StopLoop(owner: Instance, loopTag: string?, fadeOut: number?)
	local ownerPrefix = tostring(owner) .. "::"
	local exactId = if loopTag then (ownerPrefix .. loopTag) else nil
	local fade = fadeOut or 0.14

	for idKey, entry in activeLoops do
		if (exactId and idKey == exactId) or (not exactId and string.sub(idKey, 1, #ownerPrefix) == ownerPrefix) then
			local slot = entry.Slot
			local tok = entry.Token
			slot.Token += 1
			local s = slot.Sound
			activeLoops[idKey] = nil
			if s.IsPlaying then
				if fade <= 0.02 then
					s:Stop()
					slot.IsLoopBusy = false
					slot.TargetAnchor = nil
				else
					local tw = TweenService:Create(s, TweenInfo.new(fade, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Volume = 0 })
					tw:Play()
					task.delay(fade + 0.02, function()
						if slot.Token == tok + 1 then
							s:Stop()
							slot.IsLoopBusy = false
							slot.TargetAnchor = nil
						end
					end)
				end
			else
				slot.IsLoopBusy = false
				slot.TargetAnchor = nil
			end
		end
	end
end

local function playElementLayer(pos: Vector3, element: ElementType?, heavy: boolean?)
	if not element or element == "None" then
		return
	end
	if element == "Fire" then
		-- Labareda de tocha controlada (sem estouro/burst em todo acerto)
		playKey("FireTorchWave", pos, if heavy then 0.30 else 0.22, if heavy then 0.98 else 1.10)
	elseif element == "Lightning" then
		playKey("ElectricBurst", pos, if heavy then 0.80 else 0.62, if heavy then 0.96 else 1.15)
		if heavy then
			playKey("ElectricArc", pos, 0.62, 1.05)
		end
	elseif element == "Energy" then
		-- Pressão de Ki/Reiatsu com presença sem nenhum som elétrico
		playKey(if heavy then "EnergyPressure" else "EnergyWhoosh", pos, if heavy then 0.66 else 0.46, if heavy then 1.02 else 1.16)
	elseif element == "Wind" then
		playKey("DashWind", pos, if heavy then 0.72 else 0.52, if heavy then 0.94 else 1.12)
	elseif element == "AntiMagic" then
		if heavy then
			playKey("SwordMetalHit", pos, 0.44, 0.82)
		end
	end
end

-- Swing de ataque (soco no ar ou corte de espada de anime)
function CombatSFX.PlaySwing(pos: Vector3, isSword: boolean, isFinisher: boolean, element: ElementType?)
	if isSword then
		playKey("SwordSwing", pos, 0.32, if isFinisher then 0.96 else 1.14)
		playKey("SwordSwoosh", pos, 0.20, if isFinisher then 1.05 else 1.24)
	else
		playKey("PunchWhoosh", pos, if isFinisher then 0.26 else 0.16, if isFinisher then 1.26 else 1.32)
	end
	if isFinisher and element and element ~= "None" and element ~= "AntiMagic" then
		playElementLayer(pos, element, false)
	end
end

-- Impacto inteligente com presença alta e controlada pelo Compressor
function CombatSFX.PlayImpact(pos: Vector3, profile: HitAudioProfile)
	local style: AttackStyle = profile.Style or "Punch"
	local heavy = profile.Heavy == true
	local blocked = profile.Blocked == true
	local element: ElementType = profile.Element or "None"

	if blocked then
		-- Mesmo som base porém abafado e sem brilho ("socar um colchão")
		if style == "Slash" then
			playKey("SwordSliceHit", pos, 0.64, 0.66, true)
		else
			local punchKey = PUNCH_KEYS[math.random(1, #PUNCH_KEYS)]
			playKey(punchKey, pos, 0.70, 0.70, true)
		end
		return
	end

	if style == "Slash" then
		playKey("SwordSliceHit", pos, if heavy then 1.15 else 0.95, if heavy then 0.95 else 1.10)
		playKey("SwordMetalHit", pos, if heavy then 0.52 else 0.32, if heavy then 0.96 else 1.16)
	else
		if heavy then
			playKey("PunchHeavy", pos, 1.15, 0.88)
			playKey("PunchBag1", pos, 0.80, 0.78)
			playKey("ExplosionImpact", pos, 0.30, 1.35, false, 0.24)
		else
			local comboStep = profile.ComboStep
			local stepPitch = if comboStep and PUNCH_STEP_PITCHES[comboStep] then PUNCH_STEP_PITCHES[comboStep] else 1.0
			local punchKey = PUNCH_KEYS[math.random(1, #PUNCH_KEYS)]
			playKey(punchKey, pos, 0.95, stepPitch)
			playKey("PunchBag4", pos, 0.55, 1.40)
		end
	end

	if element ~= "None" then
		playElementLayer(pos, element, heavy)
	end

	if profile.HasExplosion then
		local expScale = profile.ExplosionScale or 1.0
		playKey(if heavy then "ExplosionHeavy" else "ExplosionImpact", pos, (if heavy then 0.84 else 0.66) * expScale, if heavy then 0.96 else 1.06)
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

-- Quebra de defesa: vidro espesso / janela estilhaçando de imediato no frame do impacto
function CombatSFX.PlayGuardBreak(pos: Vector3)
	playKey("WindowGlassCrash", pos, 0.78, 0.96)
	playKey("GlassBreak1", pos, 0.72, 0.86)
	playKey("GlassBreak2", pos, 0.56, 0.88)
end

-- Dash / Shunpo / Avanço rápido (corte seco no ar)
function CombatSFX.PlayDash(pos: Vector3, element: ElementType?)
	playKey("DashWind", pos, 0.28, 1.14)
	if element == "Fire" then
		playKey("FireTorchWave", pos, 0.22, 1.18)
	elseif element == "Lightning" then
		playKey("ElectricBurst", pos, 0.50, 1.20)
	elseif element == "Energy" then
		playKey("EnergyWhoosh", pos, 0.44, 1.16)
	end
end

-- Carregamento / Ativação elemental
function CombatSFX.PlayCharge(pos: Vector3, element: ElementType)
	if element == "Energy" then
		playKey("EnergyCharge", pos, 0.68, 1.02)
	elseif element == "Fire" then
		playKey("FireTorchHand", pos, 0.28, 1.0)
		playKey("FireTorchWave", pos, 0.24, 1.04)
	elseif element == "Lightning" then
		playKey("ElectricArc", pos, 0.68, 1.12)
	elseif element == "Wind" then
		playKey("AirWhoosh", pos, 0.64, 1.06)
	elseif element == "AntiMagic" then
		playKey("SwordMetalHit", pos, 0.52, 0.92)
		playKey("DashWind", pos, 0.42, 0.88)
	end
end

-- Início de guarda (F) com estalo de tecido/postura imediato
function CombatSFX.PlayGuardRaise(pos: Vector3)
	playKey("GuardRaise", pos, 0.44, 1.12)
	playKey("DashWind", pos, 0.24, 1.38)
end

-- Pulo / Duplo pulo com deslocamento de ar e tecido sem vazio
function CombatSFX.PlayJump(pos: Vector3, isDouble: boolean?)
	playKey("DashWind", pos, if isDouble then 0.24 else 0.15, if isDouble then 1.34 else 1.18)
	if isDouble then
		playKey("GuardRaise", pos, 0.34, 1.24)
	end
end

-- Aterrissagem no chão (leve ou pesada, sem soar como explosão)
function CombatSFX.PlayLand(pos: Vector3, heavy: boolean?)
	playKey("PunchBag4", pos, if heavy then 0.46 else 0.28, if heavy then 0.70 else 0.88, true)
	playKey("GuardRaise", pos, if heavy then 0.30 else 0.20, 0.96)
end

-- Poof de fumaça dos Clones das Sombras do Naruto
function CombatSFX.PlaySmokePoof(pos: Vector3)
	playKey("ClonePoof", pos, 0.68, 1.04)
	playKey("DashWind", pos, 0.36, 1.25)
end

-- Desembainhar / pressão inicial de lâmina (t = 0 antes do corte)
function CombatSFX.PlaySwordDraw(pos: Vector3, element: ElementType?)
	playKey("SwordSwoosh", pos, 0.46, 1.18)
	playKey("SwordMetalHit", pos, 0.32, 1.34)
	if element and element ~= "None" and element ~= "AntiMagic" then
		playElementLayer(pos, element, false)
	end
end

-- Natsu: acendimento limpo de tocha/fogueira nas mãos (volume reduzido, sem explosão)
function CombatSFX.PlayNatsuHandIgnite(pos: Vector3)
	playKey("FireTorchHand", pos, 0.26, 1.02)
	playKey("FireTorchWave", pos, 0.22, 1.08)
end

-- Natsu: chiado leve de queimadura contínua (ticks passivos de Rugido / fogo no chão sem poluir)
function CombatSFX.PlayNatsuBurnTick(pos: Vector3, withSoftHit: boolean?)
	playKey("FireTorchWave", pos, 0.14, 1.18)
	if withSoftHit then
		playKey("PunchBag4", pos, 0.34, 1.05, true)
	end
end

-- Natsu: fogueira contínua única e controlada (mãos em chamas no 1, 3, 4 e fogo residual)
function CombatSFX.StartNatsuCampfire(
	owner: Instance,
	tag: string,
	anchorOrPos: BasePart | Vector3,
	duration: number,
	volumeScale: number?,
	isStopped: (() -> boolean)?
)
	local scale = math.clamp(volumeScale or 1.0, 0.3, 1.15)
	CombatSFX.StartLoop(tag, owner, "FireCampfireLoop", anchorOrPos, duration, 0.24 * scale, 1.02, isStopped)
end

-- Natsu Skill 2 (Rugido de Fogo): ignição imediata + jato contínuo de lança-chamas antes/junto do fogo
function CombatSFX.PlayNatsuFlamethrowerIgnite(pos: Vector3)
	playKey("FlamethrowerStart", pos, 0.28, 1.06)
end

function CombatSFX.StartNatsuFlamethrower(
	owner: Instance,
	tag: string,
	anchorOrPos: BasePart | Vector3,
	duration: number,
	isStopped: (() -> boolean)?
)
	CombatSFX.StartLoop(tag, owner, "FlamethrowerLoop", anchorOrPos, duration, 0.34, 1.02, isStopped)
end

-- Explosão real (volume reduzido e limpo quando Natsu aciona 3/4, intenso para demais)
function CombatSFX.PlayExplosion(pos: Vector3, heavy: boolean?, element: ElementType?, volumeScale: number?)
	local vScale = volumeScale or 1.0
	if heavy then
		playKey("ExplosionHeavy", pos, 0.84 * vScale, 0.96)
		playKey("ExplosionImpact", pos, 0.54 * vScale, 0.88)
	else
		playKey("ExplosionImpact", pos, 0.68 * vScale, 1.06)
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

-- Choque frontal entre dois M1s (faísca metálica + impacto seco; escala pitch e presença na cadeia 1..3)
function CombatSFX.PlayClash(pos: Vector3, chainCount: number?)
	local stepScale = math.clamp((chainCount or 1) - 1, 0, 2)
	local pitchBoost = 1 + stepScale * 0.10
	local volBoost = 1 + stepScale * 0.10
	playKey("SwordMetalHit", pos, math.min(0.95, 0.78 * volBoost), 1.24 * pitchBoost)
	playKey("SwordSliceHit", pos, math.min(0.75, 0.52 * volBoost), 1.32 * pitchBoost)
	playKey("PunchHeavy", pos, math.min(0.78, 0.58 * volBoost), 1.12 * pitchBoost)
end

-- Choque metálico estilo anime (kunais/shurikens se chocando no ar: tilintar agudo de aço)
function CombatSFX.PlayMetalClash(pos: Vector3)
	playKey("MetalClang", pos, 0.84, 1.56)
	playKey("SwordMetalHit", pos, 0.78, 1.48)
	task.delay(0.025, function()
		playKey("MetalClang", pos, 0.34, 1.88)
	end)
end

-- Choque entre projétil metálico e energia/magia (fagulha metálica + dispersão leve)
function CombatSFX.PlayMetalMixedClash(pos: Vector3)
	playKey("MetalClang", pos, 0.62, 1.50)
	playKey("SwordMetalHit", pos, 0.56, 1.40)
	playKey("EnergyWhoosh", pos, 0.48, 1.18)
end

-- Evasiva / Ragdoll Cancel: explosão rápida de deslocamento de ar e impulso
function CombatSFX.PlayEvasive(pos: Vector3)
	playKey("DashWind", pos, 0.72, 1.42)
	playKey("AirWhoosh", pos, 0.56, 1.24)
	playKey("GuardRaise", pos, 0.42, 1.32)
end

-- Quebra de estruturas e destroços do cenário (grave pesado + estilhaços)
function CombatSFX.PlayDestruction(pos: Vector3, power: number?)
	local scale = math.clamp((power or 60) / 80, 0.55, 1.15)
	playKey("PunchHeavy", pos, 0.85 * scale, 0.65)
	playKey("ExplosionImpact", pos, 0.55 * scale, 0.82)
	playKey("GlassBreak1", pos, 0.30 * scale, 0.75)
end

-- Bloqueio Perfeito / Parry (ressoar metálico limpo e brilhante)
function CombatSFX.PlayPerfectBlock(pos: Vector3)
	playKey("SwordMetalHit", pos, 0.84, 1.44)
	playKey("GuardRaise", pos, 0.52, 1.28)
	playKey("EnergyWhoosh", pos, 0.46, 1.35)
end

-- Ativação do Modo Despertar [G] (descarga intensa de aura + impacto)
function CombatSFX.PlayAwakening(pos: Vector3)
	playKey("EnergyCharge", pos, 0.82, 0.96)
	playKey("EnergyPressure", pos, 0.78, 0.92)
	playKey("ExplosionImpact", pos, 0.58, 0.88)
	playKey("ElectricBurst", pos, 0.52, 1.06)
end

-- Confirmação sonora de Eliminação / K.O.
function CombatSFX.PlayElimination(pos: Vector3)
	playKey("PunchHeavy", pos, 0.76, 0.88)
	playKey("SwordMetalHit", pos, 0.54, 0.78)
	playKey("EnergyWhoosh", pos, 0.50, 1.16)
end

local chidoriChirpTokens: { [Instance]: number } = {}

function CombatSFX.StopChidoriChirps(owner: Instance)
	chidoriChirpTokens[owner] = (chidoriChirpTokens[owner] or 0) + 1
	CombatSFX.StopLoop(owner, "ChidoriBeam", 0.14)
end

-- Chidori (Preparação): faíscas elétricas crescem gradualmente até o clarão com guinchos agudos de mil pássaros
function CombatSFX.StartChidoriBuild(
	owner: Instance,
	anchor: BasePart,
	formDuration: number,
	isStoppedFn: (() -> boolean)?
)
	local token = (chidoriChirpTokens[owner] or 0) + 1
	chidoriChirpTokens[owner] = token
	local dur = math.max(0.25, formDuration)

	task.spawn(function()
		local t0 = os.clock()
		local didFlash = false
		local nextChirpAt = 0.0
		while owner.Parent and anchor.Parent and chidoriChirpTokens[owner] == token do
			if isStoppedFn and isStoppedFn() then
				break
			end
			local now = os.clock()
			local elapsed = now - t0
			local p = math.clamp(elapsed / dur, 0, 1)
			if p >= 1 then
				break
			end

			if p < 0.36 then
				if now >= nextChirpAt then
					nextChirpAt = now + (0.20 - p * 0.16)
					playKey("ElectricArc", anchor.Position, 0.28 + p * 0.25, 1.65 + math.random() * 0.35)
				end
			elseif p < 0.75 then
				local sub = (p - 0.36) / 0.39
				if now >= nextChirpAt then
					nextChirpAt = now + (0.095 - sub * 0.035)
					if math.random() < 0.55 then
						playKey("ElectricBurst", anchor.Position, 0.42 + sub * 0.22, 1.60 + math.random() * 0.55)
					else
						playKey("ElectricArc", anchor.Position, 0.46 + sub * 0.24, 1.40 + math.random() * 0.50)
					end
				end
			else
				if not didFlash then
					didFlash = true
					playKey("ElectricBurst", anchor.Position, 0.92, 0.96)
					playKey("ElectricBurst", anchor.Position, 0.72, 2.05)
					playKey("ElectricArc", anchor.Position, 0.74, 1.50)
					CombatSFX.StartLoop("ChidoriBeam", owner, "EnergyBeamLoop", anchor, (dur - elapsed) + 0.15, 0.28, 1.56, function()
						return chidoriChirpTokens[owner] ~= token or (isStoppedFn ~= nil and isStoppedFn())
					end)
				end
				if now >= nextChirpAt then
					nextChirpAt = now + 0.062
					playKey(if math.random() < 0.5 then "ElectricArc" else "ElectricBurst", anchor.Position, 0.62, 1.55 + math.random() * 0.70)
				end
			end

			task.wait(0.03)
		end

		if chidoriChirpTokens[owner] == token then
			CombatSFX.StopLoop(owner, "ChidoriBeam", 0.08)
		end
	end)
end

-- Chidori (Ativo): camada contínua estridente de mil pássaros e descargas elétricas durante a corrida
function CombatSFX.StartChidoriRunChirps(owner: Instance, anchor: BasePart, holdDuration: number)
	local token = (chidoriChirpTokens[owner] or 0) + 1
	chidoriChirpTokens[owner] = token
	local dur = math.max(0.2, holdDuration)

	CombatSFX.StartLoop("ChidoriBeam", owner, "EnergyBeamLoop", anchor, dur, 0.30, 1.62, function()
		return not owner.Parent or chidoriChirpTokens[owner] ~= token
	end)

	task.spawn(function()
		local t0 = os.clock()
		local nextChirpAt = 0.0
		while owner.Parent and anchor.Parent and chidoriChirpTokens[owner] == token do
			local now = os.clock()
			if (now - t0) >= dur then
				break
			end
			if now >= nextChirpAt then
				nextChirpAt = now + 0.072 + math.random() * 0.025
				playKey("ElectricArc", anchor.Position, 0.58, 1.45 + math.random() * 0.68)
				if math.random() < 0.65 then
					playKey("ElectricBurst", anchor.Position, 0.46, 1.75 + math.random() * 0.58)
				end
			end
			task.wait(0.03)
		end
	end)
end

function CombatSFX.PlayChidoriStrike(pos: Vector3)
	playKey("ElectricBurst", pos, 0.92, 0.94)
	playKey("ElectricBurst", pos, 0.76, 1.88)
	playKey("ElectricArc", pos, 0.84, 1.28)
	playKey("ExplosionImpact", pos, 0.64, 1.08)
end

return CombatSFX
