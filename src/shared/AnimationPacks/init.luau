--!strict

local BrawlerBase = require(script:WaitForChild("BrawlerBase"))
local YujiStyle = require(script:WaitForChild("YujiStyle"))
local AstaStyle = require(script:WaitForChild("AstaStyle"))

local AnimationPacks: { [string]: any } = {
	BrawlerBase = BrawlerBase,
	YujiStyle = YujiStyle,
	AstaStyle = AstaStyle,
}

return AnimationPacks
