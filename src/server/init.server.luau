--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Constants = require(Shared:WaitForChild("Constants"))
local CharacterRegistry = require(Shared:WaitForChild("Characters"))
local Localization = require(Shared:WaitForChild("Localization"))
local ServerModeConfig = require(Shared:WaitForChild("ServerModeConfig"))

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

-- Inicializa o modo do servidor ("Public" ou "Training") ANTES de construir o mapa correspondente:
-- • Se estiver na Place dedicada de Treinamento (TrainingPlaceId), inicia automaticamente em "Training".
-- • Se for um ReservedServer criado pelo botão de Treinamento, confirma via TeleportData no join do dono.
-- • No Roblox Studio, respeita Workspace:GetAttribute("ServerMode") ou ServerModeConfig.StudioDefaultMode.
local originPublicPlaceId = ServerModeConfig.PublicPlaceId
local teleportCooldownUntil: { [Player]: number } = {}
local trainingOwnerUserId: number? = nil

do
	local existingAttr = Workspace:GetAttribute("ServerMode")
	if existingAttr == "Training" or existingAttr == "Public" then
		-- Mantém atributo já definido manualmente na Place/Workspace do Studio
	elseif ServerModeConfig.TrainingPlaceId > 0 and game.PlaceId == ServerModeConfig.TrainingPlaceId then
		Workspace:SetAttribute("ServerMode", "Training")
	elseif RunService:IsStudio() then
		local defaultStudioMode = if ArenaBuilder.HasManualTrainingMapAvailable()
			then "Training"
			else ServerModeConfig.StudioDefaultMode
		Workspace:SetAttribute("ServerMode", defaultStudioMode)
	else
		Workspace:SetAttribute("ServerMode", "Public")
	end
end

local function isTrainingServer(): boolean
	return ServerModeConfig.IsTrainingMode(Workspace)
end

local function applyCameraZoomBounds(player: Player?, inTraining: boolean)
	local maxZoom = if inTraining then 28 else 36
	if player then
		pcall(function()
			player.CameraMinZoomDistance = 5
			player.CameraMaxZoomDistance = maxZoom
		end)
		return
	end
	for _, p in Players:GetPlayers() do
		pcall(function()
			p.CameraMinZoomDistance = 5
			p.CameraMaxZoomDistance = maxZoom
		end)
	end
end

-- Constrói o mapa adequado ao modo do servidor (Arena rotativa vs Training Grounds)
ArenaBuilder.Build(isTrainingServer())
WorldCache.Init()
DestructionService.Init()
ProgressionService.Init()
StatusEffectService.Init()
task.spawn(RigBuilder.PrewarmStandTemplates)

local function computeCharacterFeetOffset(charModel: Model): number
	local humanoid = charModel:FindFirstChildOfClass("Humanoid")
	local rootPart = charModel:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hipH = if humanoid and humanoid.HipHeight > 0.1 then humanoid.HipHeight else 2.0
	local offset = if rootPart then (rootPart.Size.Y * 0.5 + hipH) else 3.0
	if rootPart then
		for _, footName in { "LeftFoot", "RightFoot" } do
			local foot = charModel:FindFirstChild(footName) :: BasePart?
			if foot then
				local bottomFromRoot = rootPart.Position.Y - (foot.Position.Y - foot.Size.Y * 0.5)
				if bottomFromRoot > offset then
					offset = bottomFromRoot
				end
			end
		end
	end
	return offset + 0.08
end

local function resolveCharacterSpawnCFrame(charModel: Model, inTraining: boolean, spawnIndex: number?): CFrame
	local feetOffset = computeCharacterFeetOffset(charModel)
	if inTraining then
		local baseCF, manualSpawn = ArenaBuilder.GetTrainingSpawnBaseCFrame()
		return ArenaBuilder.ResolveGroundedCFrame(baseCF, feetOffset, { charModel }, manualSpawn)
	end
	local baseCF = ArenaBuilder.GetSpawnCFrame(spawnIndex)
	return ArenaBuilder.ResolveGroundedCFrame(baseCF, feetOffset, { charModel }, nil)
end

local function onArenaMapRotated(_newMapId: string, didRebuild: boolean)
	if not didRebuild then
		return
	end
	for idx, p in Players:GetPlayers() do
		local char = p.Character
		if not char or not char.Parent then
			continue
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and hum.Health > 0 and root then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			char:PivotTo(resolveCharacterSpawnCFrame(char, false, idx))
		end
	end
end

if not isTrainingServer() then
	ArenaBuilder.StartRotationLoop(onArenaMapRotated)
end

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

local DUMMY_SPAWN_OFFSETS: { { Offset: Vector3, Mode: string } } = {
	{ Offset = Vector3.new(0, 3, -18), Mode = "Idle" },
	{ Offset = Vector3.new(18, 3, -18), Mode = "Attacking" },
	{ Offset = Vector3.new(-18, 3, -18), Mode = "Blocking" },
	{ Offset = Vector3.new(-28, 3, 18), Mode = "Walking" },
	{ Offset = Vector3.new(-42, 3, -34), Mode = "Projectile" },
	{ Offset = Vector3.new(42, 3, -34), Mode = "Combo" },
}

local function respawnTrainingDummies()
	for _, child in Workspace:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("IsTrainingDummy") == true then
			child:Destroy()
		end
	end

	local anchorPos = if isTrainingServer()
		then ArenaBuilder.GetTrainingSpawnBaseCFrame().Position
		else Vector3.zero
	for _, spec in DUMMY_SPAWN_OFFSETS do
		local desiredPos = Vector3.new(
			anchorPos.X + spec.Offset.X,
			anchorPos.Y + spec.Offset.Y,
			anchorPos.Z + spec.Offset.Z
		)
		CombatService.SpawnTrainingDummy(desiredPos, spec.Mode, combatVfxRemote)
	end
end

local function spawnPlayerCharacter(player: Player, spawnAtCFrame: CFrame?)
	if not player.Parent then
		return
	end

	local characterId = (player:GetAttribute("SelectedCharacter") :: string?) or "Natsu"

	local charModel = RigBuilder.CreateCharacterRig(player, characterId)
	charModel.Name = player.Name

	local humanoid = charModel:FindFirstChildOfClass("Humanoid")
	local spawnCF = spawnAtCFrame
	if not spawnCF then
		spawnCF = resolveCharacterSpawnCFrame(charModel, isTrainingServer(), nil)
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
	elseif action == "SetMasteryVariant" then
		local enableVariant = payload == true
		local mEntry = ProgressionService.GetCharacterMastery(player)
		if enableVariant and (not mEntry or mEntry.Level < 10) then
			enableVariant = false
		end
		player:SetAttribute("MasteryVariantEnabled", enableVariant)
		if player.Character then
			player.Character:SetAttribute("MasteryVariantEnabled", enableVariant)
		end
	elseif action == "DoubleJump" and player.Character then
		local flipDir = if payload == "Back" then "Back" else "Forward"
		combatVfxRemote:FireAllClients("DoubleJump", { Character = player.Character, Direction = flipDir })
	elseif action == "ToggleNoCooldown" then
		if not isTrainingServer() then
			SkillService.SetNoCooldowns(player, false)
			return
		end
		SkillService.SetNoCooldowns(player, payload == true)
	elseif action == "ToggleHitboxDebug" then
		if not isTrainingServer() then
			HitboxDebugger.SetEnabled(player, false)
			return
		end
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
		if not isTrainingServer() then
			return
		end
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
		if not isTrainingServer() then
			return
		end
		CombatService.ClearTestNpcs(player, SkillService.CleanupNpc, combatVfxRemote)
	elseif action == "SwitchServerMode" then
		local now = os.clock()
		if (teleportCooldownUntil[player] or 0) > now then
			return
		end
		teleportCooldownUntil[player] = now + 4.0

		local goingToTraining = not isTrainingServer()

		-- No Roblox Studio (onde a Roblox bloqueia TeleportAsync real), alterna o modo e reconstrói o mapa ao vivo!
		if RunService:IsStudio() then
			teleportCooldownUntil[player] = now + 0.5
			if goingToTraining then
				Workspace:SetAttribute("ServerMode", "Training")
				ArenaBuilder.Build(true)
				respawnTrainingDummies()
				applyCameraZoomBounds(nil, true)
				if player.Character and player.Character.PrimaryPart then
					player.Character:PivotTo(resolveCharacterSpawnCFrame(player.Character, true, nil))
				end
				combatVfxRemote:FireClient(player, "ProgressionToast", {
					Kind = "General",
					Title = Localization.T("Toast_TrainingTeleportTitle"),
					Subtitle = Localization.T("Toast_StudioTrainingSub"),
				})
			else
				for _, p in Players:GetPlayers() do
					SkillService.SetNoCooldowns(p, false)
					HitboxDebugger.SetEnabled(p, false)
					CombatService.ClearTestNpcs(p, SkillService.CleanupNpc, combatVfxRemote)
				end
				Workspace:SetAttribute("ServerMode", "Public")
				ArenaBuilder.Build(false)
				respawnTrainingDummies()
				ArenaBuilder.StartRotationLoop(onArenaMapRotated)
				applyCameraZoomBounds(nil, false)
				if player.Character and player.Character.PrimaryPart then
					player.Character:PivotTo(resolveCharacterSpawnCFrame(player.Character, false, 1))
				end
				combatVfxRemote:FireClient(player, "ProgressionToast", {
					Kind = "General",
					Title = Localization.T("Toast_PublicTeleportTitle"),
					Subtitle = Localization.T("Toast_StudioPublicSub"),
				})
			end
			return
		end

		-- Em produção: salva o progresso antes de teleportar entre servidores
		task.spawn(function()
			ProgressionService.FlushPlayerSave(player)
			if not player.Parent then
				return
			end

			if goingToTraining then
				local targetTrainingPlaceId = if ServerModeConfig.TrainingPlaceId > 0
					then ServerModeConfig.TrainingPlaceId
					else game.PlaceId
				local returnPublicPlaceId = if ServerModeConfig.PublicPlaceId > 0
					then ServerModeConfig.PublicPlaceId
					else game.PlaceId

				combatVfxRemote:FireClient(player, "ProgressionToast", {
					Kind = "General",
					Title = Localization.T("Toast_TrainingTeleportTitle"),
					Subtitle = Localization.T("Toast_TrainingTeleportSub"),
				})

				local okReserve, accessCodeOrErr = pcall(function()
					return TeleportService:ReserveServer(targetTrainingPlaceId)
				end)
				if not okReserve or typeof(accessCodeOrErr) ~= "string" then
					warn("[ServerMode] ReserveServer failed: " .. tostring(accessCodeOrErr))
					combatVfxRemote:FireClient(player, "ProgressionToast", {
						Kind = "General",
						Title = Localization.T("Toast_TrainingTeleportTitle"),
						Subtitle = Localization.T("Toast_TeleportErrorSub"),
					})
					return
				end

				local tpOptions = Instance.new("TeleportOptions")
				tpOptions.ReservedServerAccessCode = accessCodeOrErr
				tpOptions:SetTeleportData({
					ServerMode = "Training",
					PublicPlaceId = returnPublicPlaceId,
				})

				local okTp, tpErr = pcall(function()
					TeleportService:TeleportAsync(targetTrainingPlaceId, { player }, tpOptions)
				end)
				if not okTp then
					warn("[ServerMode] TeleportAsync to Training failed: " .. tostring(tpErr))
					combatVfxRemote:FireClient(player, "ProgressionToast", {
						Kind = "General",
						Title = Localization.T("Toast_TrainingTeleportTitle"),
						Subtitle = Localization.T("Toast_TeleportErrorSub"),
					})
				end
			else
				local targetPublicPlaceId = if originPublicPlaceId > 0
					then originPublicPlaceId
					elseif ServerModeConfig.PublicPlaceId > 0 then ServerModeConfig.PublicPlaceId
					else game.PlaceId

				combatVfxRemote:FireClient(player, "ProgressionToast", {
					Kind = "General",
					Title = Localization.T("Toast_PublicTeleportTitle"),
					Subtitle = Localization.T("Toast_PublicTeleportSub"),
				})

				local okTp, tpErr = pcall(function()
					TeleportService:TeleportAsync(targetPublicPlaceId, { player })
				end)
				if not okTp then
					warn("[ServerMode] TeleportAsync to Public failed: " .. tostring(tpErr))
					combatVfxRemote:FireClient(player, "ProgressionToast", {
						Kind = "General",
						Title = Localization.T("Toast_PublicTeleportTitle"),
						Subtitle = Localization.T("Toast_TeleportErrorSub"),
					})
				end
			end
		end)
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
	-- Se este é um ReservedServer privado criado pelo botão de Treinamento, detecta pelo TeleportData do jogador
	if not RunService:IsStudio() and game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0 then
		local okJoin, joinData = pcall(function()
			return player:GetJoinData()
		end)
		if okJoin and typeof(joinData) == "table" and typeof(joinData.TeleportData) == "table" then
			local tpData = joinData.TeleportData
			if tpData.ServerMode == "Training" then
				local wasTraining = isTrainingServer()
				Workspace:SetAttribute("ServerMode", "Training")
				if not wasTraining then
					ArenaBuilder.Build(true)
					respawnTrainingDummies()
				end
				if typeof(tpData.PublicPlaceId) == "number" and tpData.PublicPlaceId > 0 then
					originPublicPlaceId = tpData.PublicPlaceId
				end
			end
		end
	end

	-- Garante isolamento estrito de 1 único jogador nos servidores de Treinamento em produção
	if not RunService:IsStudio() and isTrainingServer() then
		if trainingOwnerUserId == nil then
			trainingOwnerUserId = player.UserId
		elseif trainingOwnerUserId ~= player.UserId then
			task.spawn(function()
				local fallbackPublic = if originPublicPlaceId > 0
					then originPublicPlaceId
					elseif ServerModeConfig.PublicPlaceId > 0 then ServerModeConfig.PublicPlaceId
					else game.PlaceId
				local okRedirect = pcall(function()
					TeleportService:TeleportAsync(fallbackPublic, { player })
				end)
				if not okRedirect and player.Parent then
					player:Kick("This Training Server is private (1 player max).")
				end
			end)
			return
		end
	end

	player:SetAttribute("Language", "en")
	applyCameraZoomBounds(player, isTrainingServer())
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
	teleportCooldownUntil[player] = nil
	CombatService.ClearTestNpcs(player, SkillService.CleanupNpc, combatVfxRemote)
	SkillService.ClearPlayer(player)
	HitboxDebugger.ClearPlayer(player)
	RigBuilder.ClearPlayerCache(player)
end)

-- Spawna os 6 dummies do mapa de testes ajustando a altura real do piso por Raycast
respawnTrainingDummies()

-- Guardião silencioso anti-void: impede que qualquer golpe aéreo, dash ou knockback lance jogadores fora do mapa ou ao void
task.spawn(function()
	while true do
		task.wait(0.35)
		local inTraining = isTrainingServer()
		local manualMap = if inTraining then ArenaBuilder.GetManualTrainingMap() else nil
		local rawBoundsRadius = if manualMap then manualMap:GetAttribute("BoundsRadius") else nil
		local boundsRadius = if typeof(rawBoundsRadius) == "number" and rawBoundsRadius > 0
			then rawBoundsRadius
			else 320

		for _, p in Players:GetPlayers() do
			local char = p.Character
			if not char or not char.Parent or char:GetAttribute("GrabLocked") == true then
				continue
			end
			local hum = char:FindFirstChildOfClass("Humanoid")
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not hum or hum.Health <= 0 or not root then
				continue
			end

			local pos = root.Position
			if not ArenaBuilder.IsInsideBounds(pos, inTraining, boundsRadius) then
				root.AssemblyLinearVelocity = Vector3.zero
				root.AssemblyAngularVelocity = Vector3.zero
				local safeCF = resolveCharacterSpawnCFrame(char, inTraining, 1)
				char:PivotTo(safeCF)
			end
		end
	end
end)

print("[Multiversal War] Server initialized (R15 articulated rig).")
