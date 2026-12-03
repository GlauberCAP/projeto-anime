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
task.spawn(RigBuilder.PrewarmBundleSkins)

-- Garante que todos os jogadores usem nosso Rig R15 padronizado (pronto para seleção de personagens e skins)
Players.CharacterAutoLoads = false

local Remotes = ReplicatedStorage:FindFirstChild("Remotes")
if not Remotes then
	Remotes = Instance.new("Folder")
	Remotes.Name = "Remotes"
	Remotes.Parent = ReplicatedStorage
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
	local skinId = (player:GetAttribute("SelectedSkin") :: string?) or "Default"

	local charModel = RigBuilder.CreateCharacterRig(player, characterId, skinId)
	charModel.Name = player.Name

	local spawnCF = spawnAtCFrame
	if not spawnCF then
		local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
		spawnCF = if spawnLoc then spawnLoc.CFrame * CFrame.new(0, 4, 0) else CFrame.new(0, 5, 0)
	end
	charModel:PivotTo(spawnCF :: CFrame)
	charModel.Parent = Workspace
	player.Character = charModel

	StateManager.InitCharacter(charModel, characterId)

	local humanoid = charModel:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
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
	elseif action == "DoubleJump" and player.Character then
		local flipDir = if payload == "Back" then "Back" else "Forward"
		combatVfxRemote:FireAllClients("DoubleJump", { Character = player.Character, Direction = flipDir })
	elseif action == "ToggleNoCooldown" then
		SkillService.SetNoCooldowns(player, payload == true)
	elseif action == "ToggleHitboxDebug" then
		HitboxDebugger.SetEnabled(player, payload == true)
	elseif action == "SkillAim" and typeof(payload) == "Vector3" then
		SkillService.UpdateAirAim(player, payload)
	elseif action == "BlackFlashTrigger" then
		SkillService.TriggerBlackFlashTiming(player, combatVfxRemote)
	elseif action == "SelectCharacter" and typeof(payload) == "table" then
		local reqChar = payload.CharacterId
		local reqSkin = payload.SkinId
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

		local cfg = CharacterRegistry.Get(reqChar)
		local validSkin = if typeof(reqSkin) == "string" and cfg.Skins[reqSkin] then reqSkin else "Default"
		player:SetAttribute("SelectedCharacter", reqChar)
		player:SetAttribute("SelectedSkin", validSkin)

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
	if not player:GetAttribute("SelectedCharacter") then
		player:SetAttribute("SelectedCharacter", "Natsu")
	end
	if not player:GetAttribute("SelectedSkin") then
		player:SetAttribute("SelectedSkin", "Default")
	end
	task.spawn(spawnPlayerCharacter, player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerRemoving:Connect(function(player: Player)
	SkillService.ClearPlayer(player)
	HitboxDebugger.ClearPlayer(player)
end)

-- Spawna os 6 dummies do mapa de testes (todos afastados entre si para não se acertarem)
CombatService.SpawnTrainingDummy(Vector3.new(0, 3, -18), "Idle", combatVfxRemote)
CombatService.SpawnTrainingDummy(Vector3.new(18, 3, -18), "Attacking", combatVfxRemote)
CombatService.SpawnTrainingDummy(Vector3.new(-18, 3, -18), "Blocking", combatVfxRemote)
CombatService.SpawnTrainingDummy(Vector3.new(-28, 3, 18), "Walking", combatVfxRemote)
CombatService.SpawnTrainingDummy(Vector3.new(-42, 3, -34), "Projectile", combatVfxRemote)
CombatService.SpawnTrainingDummy(Vector3.new(42, 3, -34), "Combo", combatVfxRemote)

print("[Projeto Anime] Servidor inicializado (Rig R15 articulado). Personagens disponíveis: Natsu, Yuji, Asta")
