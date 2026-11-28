--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local NatsuConfig = require(Shared:WaitForChild("Characters"):WaitForChild("Natsu"))

local StateManager = require(script:WaitForChild("StateManager"))
local CombatService = require(script:WaitForChild("CombatService"))
local SkillService = require(script:WaitForChild("SkillService"))
local RigBuilder = require(script:WaitForChild("RigBuilder"))
local HitboxDebugger = require(script:WaitForChild("HitboxDebugger"))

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

local function spawnPlayerCharacter(player: Player)
	if not player.Parent then
		return
	end

	local characterId = (player:GetAttribute("SelectedCharacter") :: string?) or "Natsu"
	local skinId = (player:GetAttribute("SelectedSkin") :: string?) or "Default"

	local charModel = RigBuilder.CreateCharacterRig(player, characterId, skinId)
	charModel.Name = player.Name

	local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
	local spawnCF = if spawnLoc then spawnLoc.CFrame * CFrame.new(0, 4, 0) else CFrame.new(0, 5, 0)
	charModel:PivotTo(spawnCF)
	charModel.Parent = Workspace
	player.Character = charModel

	StateManager.InitCharacter(charModel, characterId)

	local humanoid = charModel:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			task.delay(Players.RespawnTime, function()
				if player.Parent then
					spawnPlayerCharacter(player)
				end
			end)
		end)
	end
end

combatActionRemote.OnServerEvent:Connect(function(player: Player, action: string, payload: any)
	if action == "M1" then
		CombatService.HandleM1(player, combatVfxRemote)
	elseif action == "Block" then
		CombatService.SetBlocking(player, payload == true)
	elseif action == "Dash" and typeof(payload) == "Vector3" then
		CombatService.HandleDash(player, payload, combatVfxRemote)
	elseif action == "DoubleJump" and player.Character then
		local flipDir = if payload == "Back" then "Back" else "Forward"
		combatVfxRemote:FireAllClients("DoubleJump", { Character = player.Character, Direction = flipDir })
	elseif action == "ToggleNoCooldown" then
		SkillService.SetNoCooldowns(player, payload == true)
	elseif action == "ToggleHitboxDebug" then
		HitboxDebugger.SetEnabled(player, payload == true)
	elseif action == "SkillAim" and typeof(payload) == "Vector3" then
		SkillService.UpdateAirAim(player, payload)
	end
end)

useSkillRemote.OnServerEvent:Connect(function(player: Player, slotIndex: number, isPressed: boolean?, aimDir: Vector3?)
	if typeof(slotIndex) ~= "number" then
		return
	end
	local safeAim = if typeof(aimDir) == "Vector3" then aimDir else nil
	SkillService.HandleUseSkill(player, slotIndex, isPressed ~= false, safeAim, combatVfxRemote)
end)

local function onPlayerAdded(player: Player)
	task.spawn(spawnPlayerCharacter, player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player: Player)
	SkillService.ClearPlayer(player)
	HitboxDebugger.ClearPlayer(player)
end)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

-- Spawna os 3 dummies do mapa de testes: normal, atacante (M1 contínuo) e defensor (Block)
CombatService.SpawnTrainingDummy(Vector3.new(0, 3, -18), "Idle", combatVfxRemote)
CombatService.SpawnTrainingDummy(Vector3.new(18, 3, -18), "Attacking", combatVfxRemote)
CombatService.SpawnTrainingDummy(Vector3.new(-18, 3, -18), "Blocking", combatVfxRemote)

print("[Projeto Anime] Servidor inicializado (Rig R15 articulado). Personagem padrão: Natsu Dragneel")
