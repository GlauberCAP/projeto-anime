--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local CharacterRegistry = require(Shared:WaitForChild("Characters"))

local StateManager = require(script:WaitForChild("StateManager"))
local CombatService = require(script:WaitForChild("CombatService"))
local SkillService = require(script:WaitForChild("SkillService"))
local RigBuilder = require(script:WaitForChild("RigBuilder"))
local HitboxDebugger = require(script:WaitForChild("HitboxDebugger"))
local ArenaBuilder = require(script:WaitForChild("ArenaBuilder"))
local DestructionService = require(script:WaitForChild("DestructionService"))
local WorldCache = require(script:WaitForChild("WorldCache"))
local ProgressionService = require(script:WaitForChild("ProgressionService"))
local StatusEffectService = require(script:WaitForChild("StatusEffectService"))

-- Constrói arena de combate estática e otimizada (sem obstáculos no centro)
ArenaBuilder.Build()
WorldCache.Init()
DestructionService.Init()
ProgressionService.Init()
StatusEffectService.Init()
task.spawn(RigBuilder.PrewarmStandTemplates)

-- Garante que todos os jogadores usem o avatar normal do Roblox padronizado em R15
Players.CharacterAutoLoads = false

local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not Remotes then
	Remotes = Instance.new("Folder")
	Remotes.Name = "Remotes"
	Remotes.Parent = ReplicatedStorage
end

-- Garante a estrutura ReplicatedStorage.Animations.{Movement, Combat} em runtime (sem sobrescrever IDs reais do Studio)
do
	local animRoot = ReplicatedStorage:FindFirstChild("Animations")
	if not animRoot then
		animRoot = Instance.new("Folder")
		animRoot.Name = "Animations"
		animRoot.Parent = ReplicatedStorage
	end
	local moveFolder = animRoot:FindFirstChild("Movement")
	if not moveFolder then
		moveFolder = Instance.new("Folder")
		moveFolder.Name = "Movement"
		moveFolder.Parent = animRoot
	end
	for _, animName in { "Idle", "Walk", "Run", "Jump", "Fall", "Landing" } do
		if not moveFolder:FindFirstChild(animName) then
			local animObj = Instance.new("Animation")
			animObj.Name = animName
			animObj.AnimationId = ""
			animObj.Parent = moveFolder
		end
	end
	if not animRoot:FindFirstChild("Combat") then
		local combatFolder = Instance.new("Folder")
		combatFolder.Name = "Combat"
		combatFolder.Parent = animRoot
	end
end

local function ensureRemote(name: string): RemoteEvent
	local existing = Remotes:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = Remotes
	return remote
end

local combatActionRemote = ensureRemote(Constants.Remotes.CombatAction)
local combatVfxRemote = ensureRemote(Constants.Remotes.CombatVFX)
local useSkillRemote = ensureRemote(Constants.Remotes.UseSkill)

local function spawnPlayerCharacter(player: Player, spawnAtCFrame: CFrame?)
	if not player.Parent then
		return
	end

	local characterId = (player:GetAttribute("SelectedCharacter") :: string?) or "Natsu"

	local charModel = RigBuilder.CreateCharacterRig(player, characterId)
	charModel.Name = player.Name

	local humanoid = charModel:FindFirstChildOfClass("Humanoid")
	local rootPart = charModel:FindFirstChild("HumanoidRootPart") :: BasePart?
	local spawnCF = spawnAtCFrame
	if not spawnCF then
		local groundClearance = if humanoid and rootPart
			then (rootPart.Size.Y * 0.5 + humanoid.HipHeight + 1.0)
			else 4.0
		local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
		spawnCF = if spawnLoc
			then spawnLoc.CFrame * CFrame.new(0, math.max(4, groundClearance), 0)
			else CFrame.new(0, math.max(5, groundClearance + 1.0), 0)
	end
	charModel:PivotTo(spawnCF :: CFrame)
	charModel.Parent = Workspace
	player.Character = charModel

	StateManager.InitCharacter(charModel, characterId)
	SkillService.PrewarmPlayer(player, characterId)

	if humanoid then
		humanoid.Died:Connect(function()
			SkillService.ClearCastAndCooldowns(player)
			task.delay(Players.RespawnTime, function()
				if player.Parent and player.Character == charModel then
					spawnPlayerCharacter(player)
				end
			end)
		end)
	end
end

combatActionRemote.OnServerEvent:Connect(function(player: Player, action: string, payload: any)
	if action == "M1" then
		local spaceHeld = if typeof(payload) == "table"
			then payload.SpaceHeld == true
			elseif typeof(payload) == "boolean" then payload
			else nil
		CombatService.HandleM1(player, combatVfxRemote, spaceHeld)
	elseif action == "SpaceHold" then
		CombatService.SetSpaceHeld(player, payload == true)
	elseif action == "Block" then
		CombatService.SetBlocking(player, payload == true)
	elseif action == "Dash" and typeof(payload) == "Vector3" then
		if not SkillService.TryConsumeOrbitDash(player, payload, combatVfxRemote) then
			CombatService.HandleDash(player, payload, combatVfxRemote)
		end
	elseif action == "Evasive" then
		local moveDir = if typeof(payload) == "Vector3" then payload else Vector3.zero
		CombatService.HandleEvasive(player, moveDir, combatVfxRemote)
	elseif action == "Awaken" then
		SkillService.HandleAwaken(player, combatVfxRemote)
	elseif action == "WallHop" then
		local wallNorm = if typeof(payload) == "Vector3" then payload else Vector3.zero
		CombatService.HandleWallHop(player, wallNorm, combatVfxRemote)
	elseif action == "RequestProgression" then
		ProgressionService.RequestSync(player)
	elseif action == "SaveSettings" and typeof(payload) == "table" then
		ProgressionService.UpdateSettings(player, payload)
	elseif action == "DoubleJump" and player.Character then
		local flipDir = if payload == "Back" then "Back" else "Forward"
		combatVfxRemote:FireAllClients("DoubleJump", { Character = player.Character, Direction = flipDir })
	elseif action == "ToggleNoCooldown" then
		SkillService.SetNoCooldowns(player, payload == true)
	elseif action == "ToggleHitboxDebug" then
		HitboxDebugger.SetEnabled(player, payload == true)
	elseif action == "SkillAim" and typeof(payload) == "Vector3" then
		SkillService.UpdateAirAim(player, payload)
	elseif action == "UtilityAim" and typeof(payload) == "table" then
		local aimVec = if typeof(payload.AimDir) == "Vector3" then payload.AimDir else nil
		local tgt = if typeof(payload.TargetHint) == "Instance" and payload.TargetHint:IsA("Model") then payload.TargetHint else nil
		SkillService.UpdateUtilityAim(player, aimVec, tgt)
	elseif action == "BlackFlashTrigger" then
		SkillService.TriggerBlackFlashTiming(player, combatVfxRemote)
	elseif action == "SpawnTestNpc" and typeof(payload) == "table" then
		local reqChar = payload.CharacterId
		local reqSlot = payload.SlotIndex
		local reqAwk = payload.Awakened == true
		if typeof(reqChar) == "string" and typeof(reqSlot) == "number" then
			CombatService.SpawnTestCharacterNpc(
				player,
				reqChar,
				math.floor(reqSlot),
				reqAwk,
				combatVfxRemote,
				SkillService.ExecuteNpcSkill,
				SkillService.CleanupNpc
			)
		end
	elseif action == "ClearTestNpcs" then
		CombatService.ClearTestNpcs(player, SkillService.CleanupNpc, combatVfxRemote)
	elseif action == "SelectCharacter" and typeof(payload) == "table" then
		local reqChar = payload.CharacterId
		if typeof(reqChar) ~= "string" or not CharacterRegistry.ById[reqChar] then
			return
		end

		local currentChar = player.Character
		if currentChar then
			if currentChar:GetAttribute("GrabLocked") then
				return
			end
			local state = StateManager.GetState(currentChar)
			if state == Constants.States.Stunned or state == Constants.States.Ragdolled or state == Constants.States.Attacking then
				return
			end
		end

		player:SetAttribute("SelectedCharacter", reqChar)
		ProgressionService.SetActiveCharacter(player, reqChar)

		local prevCF = if currentChar and currentChar.PrimaryPart then currentChar:GetPivot() else nil
		SkillService.ClearCastAndCooldowns(player)
		if currentChar then
			currentChar:Destroy()
		end
		spawnPlayerCharacter(player, prevCF)
	end
end)

useSkillRemote.OnServerEvent:Connect(function(player: Player, slotIndex: number, isPressed: boolean?, aimDir: Vector3?, targetHint: Model?, moveDir: Vector3?)
	if typeof(slotIndex) ~= "number" then
		return
	end
	local safeAim = if typeof(aimDir) == "Vector3" then aimDir else nil
	local safeTarget = if typeof(targetHint) == "Instance" and targetHint:IsA("Model") then targetHint else nil
	local safeMove = if typeof(moveDir) == "Vector3" then moveDir else nil
	SkillService.HandleUseSkill(player, slotIndex, isPressed ~= false, safeAim, combatVfxRemote, safeTarget, safeMove)
end)

local function onPlayerAdded(player: Player)
	player:SetAttribute("Language", "en")
	task.spawn(function()
		-- Carrega o perfil salvo (personagem ativo, maestrias, kills, quests e preferências) antes de spawnar o rig
		local profile = ProgressionService.LoadPlayerProfile(player)
		if not player.Parent then
			return
		end
		local savedChar = if profile then profile.ActiveCharacterId else nil
		if not player:GetAttribute("SelectedCharacter") then
			player:SetAttribute("SelectedCharacter", savedChar or "Natsu")
		end
		spawnPlayerCharacter(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerRemoving:Connect(function(player: Player)
	CombatService.ClearTestNpcs(player, SkillService.CleanupNpc, combatVfxRemote)
	SkillService.ClearPlayer(player)
	HitboxDebugger.ClearPlayer(player)
	RigBuilder.ClearPlayerCache(player)
end)

-- Spawna os 6 dummies do mapa de testes (todos afastados entre si para não se acertarem)
CombatService.SpawnTrainingDummy(Vector3.new(0, 3, -18), "Idle", combatVfxRemote)
CombatService.SpawnTrainingDummy(Vector3.new(18, 3, -18), "Attacking", combatVfxRemote)
CombatService.SpawnTrainingDummy(Vector3.new(-18, 3, -18), "Blocking", combatVfxRemote)
CombatService.SpawnTrainingDummy(Vector3.new(-28, 3, 18), "Walking", combatVfxRemote)
CombatService.SpawnTrainingDummy(Vector3.new(-42, 3, -34), "Projectile", combatVfxRemote)
CombatService.SpawnTrainingDummy(Vector3.new(42, 3, -34), "Combo", combatVfxRemote)

print("[Anime Battlegrounds] Server initialized (R15 articulated rig).")
