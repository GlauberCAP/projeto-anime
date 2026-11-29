--!strict

local BrawlerBase = require(script:WaitForChild("BrawlerBase"))
local YujiStyle = require(script:WaitForChild("YujiStyle"))
local AstaStyle = require(script:WaitForChild("AstaStyle"))
local GokuStyle = require(script:WaitForChild("GokuStyle"))
local NarutoStyle = require(script:WaitForChild("NarutoStyle"))
local IchigoStyle = require(script:WaitForChild("IchigoStyle"))

local AnimationPacks: { [string]: any } = {
	BrawlerBase = BrawlerBase,
	YujiStyle = YujiStyle,
	AstaStyle = AstaStyle,
	GokuStyle = GokuStyle,
	NarutoStyle = NarutoStyle,
	IchigoStyle = IchigoStyle,
}

return AnimationPacks
