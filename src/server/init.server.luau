--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local NatsuConfig = require(Shared:WaitForChild("Characters"):WaitForChild("Natsu"))

local StateManager = require(script:WaitForChild("StateManager"))
local CombatService = require(script:WaitForChild("CombatService"))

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

Players.PlayerAdded:Connect(function(player: Player)
	player.CharacterAdded:Connect(function(character: Model)
		StateManager.InitCharacter(character, "Natsu")
	end)
end)

-- Spawna um boneco de treino próximo ao SpawnLocation
CombatService.SpawnTrainingDummy(Vector3.new(0, 3, -18))

print("[Projeto Anime] Servidor inicializado. Personagem padrão: Natsu Dragneel")
