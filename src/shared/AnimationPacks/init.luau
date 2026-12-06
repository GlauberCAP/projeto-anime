--!strict

local BrawlerBase = require(script:WaitForChild("BrawlerBase"))
local YujiStyle = require(script:WaitForChild("YujiStyle"))
local AstaStyle = require(script:WaitForChild("AstaStyle"))
local GokuStyle = require(script:WaitForChild("GokuStyle"))
local NarutoStyle = require(script:WaitForChild("NarutoStyle"))
local SasukeStyle = require(script:WaitForChild("SasukeStyle"))
local IchigoStyle = require(script:WaitForChild("IchigoStyle"))
local LuffyStyle = require(script:WaitForChild("LuffyStyle"))
local JotaroStyle = require(script:WaitForChild("JotaroStyle"))
local GonStyle = require(script:WaitForChild("GonStyle"))
local NatsuStyle = require(script:WaitForChild("NatsuStyle"))

local AnimationPacks: { [string]: any } = {
	BrawlerBase = BrawlerBase,
	YujiStyle = YujiStyle,
	AstaStyle = AstaStyle,
	GokuStyle = GokuStyle,
	NarutoStyle = NarutoStyle,
	SasukeStyle = SasukeStyle,
	IchigoStyle = IchigoStyle,
	LuffyStyle = LuffyStyle,
	JotaroStyle = JotaroStyle,
	GonStyle = GonStyle,
	NatsuStyle = NatsuStyle,
}

return AnimationPacks
