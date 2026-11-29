--!strict

local BrawlerBase = require(script:WaitForChild("BrawlerBase"))
local YujiStyle = require(script:WaitForChild("YujiStyle"))

local AnimationPacks: { [string]: any } = {
	BrawlerBase = BrawlerBase,
	YujiStyle = YujiStyle,
}

return AnimationPacks
