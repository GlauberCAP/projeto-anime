--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local NatsuConfig = require(Shared:WaitForChild("Characters"):WaitForChild("Natsu"))

local StateManager = require(script:WaitForChild("StateManager"))
local CombatService = require(script:WaitForChild("CombatService"))
local R6RigBuilder = require(script:WaitForChild("R6RigBuilder"))

-- Garante que todos os jogadores usem R6 mesmo sem publicar o place ainda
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

local function spawnPlayerR6(player: Player)
	if not player.Parent then
		return
	end

	local ok, desc = pcall(function()
		return Players:GetHumanoidDescriptionFromUserId(player.UserId)
	end)
	if not ok or not desc then
		desc = Instance.new("HumanoidDescription")
	end

	local rigOk, r6Char = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R6)
	end)
	if not rigOk or typeof(r6Char) ~= "Instance" or not r6Char:IsA("Model") then
		player:LoadCharacter()
		return
	end

	r6Char.Name = player.Name

	local spawnLoc = Workspace:FindFirstChildOfClass("SpawnLocation")
	local spawnCF = if spawnLoc then spawnLoc.CFrame * CFrame.new(0, 4, 0) else CFrame.new(0, 5, 0)
	r6Char:PivotTo(spawnCF)
	r6Char.Parent = Workspace
	R6RigBuilder.AddElbows(r6Char)
	player.Character = r6Char

	StateManager.InitCharacter(r6Char, "Natsu")

	local humanoid = r6Char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			task.delay(Players.RespawnTime, function()
				if player.Parent then
					spawnPlayerR6(player)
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
	end
end)

useSkillRemote.OnServerEvent:Connect(function(player: Player, slotIndex: number)
	if typeof(slotIndex) ~= "number" then
		return
	end
	local skill = NatsuConfig.BaseSkills[slotIndex]
	if not skill then
		return
	end
	-- Placeholder para a Fase 3 (skills do Natsu)
	print(("[Natsu] %s tentou usar a skill %d: %s"):format(player.Name, slotIndex, skill.Name))
end)

local function onPlayerAdded(player: Player)
	task.spawn(spawnPlayerR6, player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

-- Spawna um boneco de treino próximo ao SpawnLocation
CombatService.SpawnTrainingDummy(Vector3.new(0, 3, -18))

print("[Projeto Anime] Servidor inicializado (R6 forçado). Personagem padrão: Natsu Dragneel")
