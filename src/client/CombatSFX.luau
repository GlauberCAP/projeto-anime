--!strict

-- Sistema de áudio espacial reutilizável com Pool de Sounds + Equalizador (zero GC em combate).
-- Regras padrão para todos os personagens atuais e futuros:
--   • Style = "Punch": som seco de soco em saco de areia (sem explosão)
--   • Style = "Slash": som de corte de espada/lâmina de anime (Asta, Ichigo, futuros espadachins)
--   • Blocked = true : reutiliza o som base porém abafado por Equalizer (som falho de "colchão")
--   • GuardBreak     : som nítido de vidro quebrando
--   • Element        : camadas combináveis de Fogo ("Fire"), Eletricidade ("Lightning"), Energia ("Energy"), Vento ("Wind") ou Antimagia ("AntiMagic")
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

-- IDs oficiais públicos verificados (ProSoundEffects / Roblox) + nativos locais em fallback
local SOUNDS = {
	-- Socos secos (saco de areia)
	PunchBag1 = "rbxassetid://9117969420",
	PunchBag2 = "rbxassetid://9117969314",
	PunchBag3 = "rbxassetid://9117968656",
	PunchHeavy1 = "rbxassetid://9117969687",
	PunchHeavy2 = "rbxassetid://9117970193",
	PunchWhoosh = "rbxassetid://9120728815",

	-- Cortes / espadas de anime
	SwordSwing = "rbxassetid://9120972321",
	SwordSwoosh = "rbxassetid://12222200",
	SwordSliceHit = "rbxassetid://9113449585",
	SwordSever = "rbxassetid://9119028721",
	SwordSharp = "rbxassetid://9118775709",

	-- Quebra de defesa (vidro quebrando)
	GlassBreak1 = "rbxassetid://9114591515",
	GlassBreak2 = "rbxassetid://9114590297",

	-- Eletricidade / raios
	ElectricBurst = "rbxassetid://9116279339",
	ElectricArc = "rbxassetid://9114237705",

	-- Fogo
	FireWhoosh = "rbxassetid://9114428748",
	FireRoar = "rbxassetid://9125934760",
	FireFlame = "rbxassetid://9112780462",

	-- Energia / Vento / Antimagia / Explosão
	EnergyBlast = "rbxassetid://9114314399",
	EnergyCharge = "rbxassetid://9125973984",
	WindBoom = "rbxassetid://9120769331",
	AntiMagicGrind = "rbxassetid://9116524165",
	ExplosionHeavy = "rbxassetid://9120705982",
	ExplosionQuake = "rbxassetid://9114224675",
	DashFallback = "rbxasset://sounds/action_falling.ogg",
}

local PUNCH_POOL = { SOUNDS.PunchBag1, SOUNDS.PunchBag2, SOUNDS.PunchBag3 }

local POOL_SIZE = 24
local POOL_HIDE_POS = Vector3.new(0, -5000, 0)

type AudioSlot = {
	Part: Part,
	Sound: Sound,
	MuffleEq: EqualizerSoundEffect,
}

local pool: { AudioSlot } = {}
local nextIdx = 1
local initialized = false

function CombatSFX.Init()
	if initialized then
		return
	end
	initialized = true

	local folder = Workspace:FindFirstChild("CombatSFXPool")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "CombatSFXPool"
		folder.Parent = Workspace
	end

	for i = 1, POOL_SIZE do
		local p = Instance.new("Part")
		p.Name = "SFXNode_" .. tostring(i)
		p.Size = Vector3.new(0.2, 0.2, 0.2)
		p.Transparency = 1
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Position = POOL_HIDE_POS
		p.Parent = folder

		local s = Instance.new("Sound")
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 14
		s.RollOffMaxDistance = 95
		s.Parent = p

		-- Equalizador para transformar golpes bloqueados no mesmo som abafado/falho ("colchão")
		local eq = Instance.new("EqualizerSoundEffect")
		eq.Name = "BlockMuffle"
		eq.LowGain = 3.5
		eq.MidGain = -22
		eq.HighGain = -55
		eq.Enabled = false
		eq.Parent = s

		pool[i] = { Part = p, Sound = s, MuffleEq = eq }
	end

	task.spawn(function()
		local preloadList: { Instance } = {}
		for _, id in SOUNDS do
			local tmp = Instance.new("Sound")
			tmp.SoundId = id
			table.insert(preloadList, tmp)
		end
		pcall(function()
			ContentProvider:PreloadAsync(preloadList)
		end)
		for _, inst in preloadList do
			inst:Destroy()
		end
	end)
end

local function playAt(pos: Vector3, soundId: string, volume: number, speed: number, timePos: number?, muffled: boolean?)
	if not initialized then
		CombatSFX.Init()
	end
	local slot = pool[nextIdx]
	nextIdx = (nextIdx % POOL_SIZE) + 1

	slot.Part.Position = pos
	slot.MuffleEq.Enabled = (muffled == true)

	local s = slot.Sound
	s:Stop()
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = speed * (0.95 + math.random() * 0.10)
	s.TimePosition = timePos or 0
	s:Play()
end

local function playElementLayer(pos: Vector3, element: ElementType?, heavy: boolean?)
	if not element or element == "None" then
		return
	end
	if element == "Fire" then
		playAt(pos, if heavy then SOUNDS.FireRoar else SOUNDS.FireWhoosh, if heavy then 0.56 else 0.36, if heavy then 0.98 else 1.15)
	elseif element == "Lightning" then
		playAt(pos, SOUNDS.ElectricBurst, if heavy then 0.62 else 0.44, if heavy then 0.96 else 1.15)
		if heavy then
			playAt(pos, SOUNDS.ElectricArc, 0.48, 1.05)
		end
	elseif element == "Energy" then
		playAt(pos, SOUNDS.EnergyBlast, if heavy then 0.52 else 0.34, if heavy then 0.95 else 1.18)
	elseif element == "Wind" then
		playAt(pos, SOUNDS.WindBoom, if heavy then 0.50 else 0.34, if heavy then 1.02 else 1.24)
	elseif element == "AntiMagic" then
		if heavy then
			playAt(pos, SOUNDS.AntiMagicGrind, 0.28, 1.22)
		end
	end
end

-- Swing de ataque (soco no ar ou corte de espada de anime)
function CombatSFX.PlaySwing(pos: Vector3, isSword: boolean, isFinisher: boolean, element: ElementType?)
	if isSword then
		playAt(pos, SOUNDS.SwordSwing, if isFinisher then 0.52 else 0.38, if isFinisher then 0.92 else 1.12)
		playAt(pos, SOUNDS.SwordSwoosh, if isFinisher then 0.34 else 0.24, if isFinisher then 1.05 else 1.32)
	else
		playAt(pos, SOUNDS.PunchWhoosh, if isFinisher then 0.44 else 0.30, if isFinisher then 1.02 else 1.28)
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
			playAt(pos, SOUNDS.SwordSliceHit, 0.40, 0.66, 0, true)
		else
			local punchId = PUNCH_POOL[math.random(1, #PUNCH_POOL)]
			playAt(pos, punchId, 0.44, 0.70, 0, true)
		end
		return
	end

	if style == "Slash" then
		playAt(pos, SOUNDS.SwordSliceHit, if heavy then 0.62 else 0.46, if heavy then 0.94 else 1.10)
		playAt(pos, SOUNDS.SwordSever, if heavy then 0.46 else 0.30, if heavy then 0.96 else 1.18)
	else
		if heavy then
			playAt(pos, SOUNDS.PunchHeavy1, 0.68, 0.94)
			playAt(pos, SOUNDS.PunchHeavy2, 0.52, 0.90)
		else
			local punchId = PUNCH_POOL[math.random(1, #PUNCH_POOL)]
			playAt(pos, punchId, 0.56, 1.0)
		end
	end

	if element ~= "None" then
		playElementLayer(pos, element, heavy)
	end

	if profile.HasExplosion then
		playAt(pos, SOUNDS.ExplosionHeavy, if heavy then 0.62 else 0.46, if heavy then 0.94 else 1.08)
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
	playAt(pos, SOUNDS.GlassBreak1, 0.72, 1.02)
	playAt(pos, SOUNDS.GlassBreak2, 0.48, 0.94)
end

-- Dash / Shunpo / Avanço rápido
function CombatSFX.PlayDash(pos: Vector3, element: ElementType?)
	playAt(pos, SOUNDS.WindBoom, 0.32, 1.38)
	if element == "Fire" then
		playAt(pos, SOUNDS.FireWhoosh, 0.32, 1.25)
	elseif element == "Lightning" then
		playAt(pos, SOUNDS.ElectricBurst, 0.34, 1.25)
	end
end

-- Carregamento de habilidade (Kamehameha, Rasengan, Black Flash, etc.)
function CombatSFX.PlayCharge(pos: Vector3, element: ElementType)
	if element == "Energy" then
		playAt(pos, SOUNDS.EnergyCharge, 0.48, 1.0)
	elseif element == "Fire" then
		playAt(pos, SOUNDS.FireFlame, 0.48, 1.05)
	elseif element == "Lightning" then
		playAt(pos, SOUNDS.ElectricArc, 0.50, 1.12)
	elseif element == "Wind" then
		playAt(pos, SOUNDS.WindBoom, 0.42, 1.18)
	elseif element == "AntiMagic" then
		playAt(pos, SOUNDS.AntiMagicGrind, 0.36, 1.15)
	end
end

-- Explosão real (reservada apenas para skills de impacto explosivo / crateras)
function CombatSFX.PlayExplosion(pos: Vector3, heavy: boolean?, element: ElementType?)
	if heavy then
		playAt(pos, SOUNDS.ExplosionHeavy, 0.70, 0.94)
		playAt(pos, SOUNDS.ExplosionQuake, 0.46, 0.96)
	else
		playAt(pos, SOUNDS.ExplosionHeavy, 0.48, 1.12)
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
