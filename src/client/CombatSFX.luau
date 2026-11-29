--!strict

-- Sistema de áudio espacial com Pool de Sounds embutidos (zero alocação / zero erro de permissão).
-- Usa apenas assets nativos do Roblox Studio modulados em pitch e volume para golpes, espadas, bloqueios e explosões.

local ContentProvider = game:GetService("ContentProvider")
local Workspace = game:GetService("Workspace")

local CombatSFX = {}

local SOUNDS = {
	Whoosh = "rbxasset://sounds/action_falling.ogg",
	HeavyThud = "rbxasset://sounds/action_jump_land.mp3",
	Explosion = "rbxasset://sounds/impact_explosion_03.mp3",
	Snap = "rbxasset://sounds/action_get_up.mp3",
	Clang = "rbxasset://sounds/volume_slider.ogg",
	Crack = "rbxasset://sounds/ouch.ogg",
}

local POOL_SIZE = 18
local POOL_HIDE_POS = Vector3.new(0, -5000, 0)

type AudioSlot = {
	Part: Part,
	Sound: Sound,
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

		pool[i] = { Part = p, Sound = s }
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

local function playAt(pos: Vector3, soundId: string, volume: number, speed: number, timePos: number?)
	if not initialized then
		CombatSFX.Init()
	end
	local slot = pool[nextIdx]
	nextIdx = (nextIdx % POOL_SIZE) + 1

	slot.Part.Position = pos
	local s = slot.Sound
	s:Stop()
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = speed * (0.94 + math.random() * 0.12)
	s.TimePosition = timePos or 0
	s:Play()
end

function CombatSFX.PlaySwing(pos: Vector3, isSword: boolean, isFinisher: boolean)
	if isSword then
		playAt(pos, SOUNDS.Whoosh, if isFinisher then 0.55 else 0.38, if isFinisher then 1.15 else 1.48, 0.12)
		playAt(pos, SOUNDS.Snap, if isFinisher then 0.4 else 0.25, if isFinisher then 1.25 else 1.65)
	else
		playAt(pos, SOUNDS.Whoosh, if isFinisher then 0.45 else 0.28, if isFinisher then 1.45 else 1.85, 0.14)
	end
end

function CombatSFX.PlayHit(pos: Vector3, isHeavy: boolean, isSword: boolean)
	if isHeavy then
		playAt(pos, SOUNDS.HeavyThud, 0.85, 0.72)
		playAt(pos, SOUNDS.Explosion, if isSword then 0.48 else 0.38, if isSword then 1.25 else 1.15, 0.05)
	else
		playAt(pos, SOUNDS.HeavyThud, 0.55, if isSword then 1.12 else 1.02)
		if isSword then
			playAt(pos, SOUNDS.Clang, 0.35, 1.45)
		end
	end
end

function CombatSFX.PlayBlock(pos: Vector3, isGuardBreak: boolean)
	if isGuardBreak then
		playAt(pos, SOUNDS.Explosion, 0.72, 1.32, 0.04)
		playAt(pos, SOUNDS.HeavyThud, 0.75, 0.65)
	else
		playAt(pos, SOUNDS.Clang, 0.55, 1.25)
		playAt(pos, SOUNDS.HeavyThud, 0.32, 1.45)
	end
end

function CombatSFX.PlayDash(pos: Vector3)
	playAt(pos, SOUNDS.Whoosh, 0.36, 2.05, 0.14)
end

function CombatSFX.PlayExplosion(pos: Vector3, heavy: boolean?)
	playAt(pos, SOUNDS.Explosion, if heavy then 0.85 else 0.58, if heavy then 0.82 else 1.08, 0.03)
end

function CombatSFX.PlayBlackFlash(pos: Vector3, isCrit: boolean)
	playAt(pos, SOUNDS.Explosion, if isCrit then 0.95 else 0.75, if isCrit then 0.74 else 0.92, 0.02)
	playAt(pos, SOUNDS.HeavyThud, 0.9, 1.45)
end

return CombatSFX
