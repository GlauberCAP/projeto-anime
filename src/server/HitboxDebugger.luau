--!strict

local HitboxDebugger = {}

local subscribedPlayers: { [Player]: boolean } = {}

function HitboxDebugger.SetEnabled(player: Player, enabled: boolean)
	subscribedPlayers[player] = if enabled then true else nil
end

function HitboxDebugger.ClearPlayer(player: Player)
	subscribedPlayers[player] = nil
end

function HitboxDebugger.HasSubscribers(): boolean
	return next(subscribedPlayers) ~= nil
end

function HitboxDebugger.EmitBox(vfxRemote: RemoteEvent, boxCFrame: CFrame, size: Vector3, color: Color3, duration: number)
	if not HitboxDebugger.HasSubscribers() then
		return
	end
	local payload = {
		Shape = "Box",
		CFrame = boxCFrame,
		Size = size,
		Color = color,
		Duration = duration,
	}
	for player in subscribedPlayers do
		if player.Parent then
			vfxRemote:FireClient(player, "DebugHitbox", payload)
		end
	end
end

function HitboxDebugger.EmitSphere(vfxRemote: RemoteEvent, boxCFrame: CFrame, size: Vector3, color: Color3, duration: number)
	if not HitboxDebugger.HasSubscribers() then
		return
	end
	local payload = {
		Shape = "Ball",
		CFrame = boxCFrame,
		Size = size,
		Color = color,
		Duration = duration,
	}
	for player in subscribedPlayers do
		if player.Parent then
			vfxRemote:FireClient(player, "DebugHitbox", payload)
		end
	end
end

function HitboxDebugger.EmitAttached(
	vfxRemote: RemoteEvent,
	attachTo: BasePart,
	localOffset: CFrame,
	size: Vector3,
	shape: string,
	color: Color3,
	duration: number,
	tag: string?
)
	if not HitboxDebugger.HasSubscribers() then
		return
	end
	local payload = {
		Shape = shape,
		AttachTo = attachTo,
		LocalOffset = localOffset,
		Size = size,
		Color = color,
		Duration = duration,
		Tag = tag,
	}
	for player in subscribedPlayers do
		if player.Parent then
			vfxRemote:FireClient(player, "DebugHitbox", payload)
		end
	end
end

function HitboxDebugger.ClearAttached(vfxRemote: RemoteEvent, attachTo: BasePart, tag: string)
	if not HitboxDebugger.HasSubscribers() then
		return
	end
	local payload = {
		AttachTo = attachTo,
		Tag = tag,
	}
	for player in subscribedPlayers do
		if player.Parent then
			vfxRemote:FireClient(player, "ClearDebugHitbox", payload)
		end
	end
end

return HitboxDebugger
