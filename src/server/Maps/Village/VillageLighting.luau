--!strict
-- VillageLighting.luau
-- Iluminação anime equilibrada (Etapa 3 de 3) para o mapa "Village":
--   • Future shadows suaves (ClockTime = 15.8, Brightness = 2.2, ShadowSoftness = 0.30).
--   • Bloom contido (Intensity = 0.18, Threshold = 1.8, Size = 18) evitando clarão branco estourado na Mansão.
--   • Atmosphere natural azul-dourada suave, SunRays discreto e ColorCorrection equilibrado.

local Lighting = game:GetService("Lighting")

local VillageLighting = {}

function VillageLighting.Apply(rootModel: Model?)
	pcall(function()
		(Lighting :: any).Technology = Enum.Technology.Future
	end)

	pcall(function()
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.30
		Lighting.ClockTime = 15.8
		Lighting.Brightness = 2.2
		Lighting.Ambient = Color3.fromRGB(72, 76, 88)
		Lighting.OutdoorAmbient = Color3.fromRGB(115, 118, 128)
		Lighting.ColorShift_Top = Color3.fromRGB(246, 228, 202)
		Lighting.ColorShift_Bottom = Color3.fromRGB(72, 80, 98)
		Lighting.EnvironmentDiffuseScale = 0.65
		Lighting.EnvironmentSpecularScale = 0.42
	end)

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	atmo.Density = 0.24
	atmo.Offset = 0.25
	atmo.Glare = 0.15
	atmo.Haze = 1.4
	atmo.Color = Color3.fromRGB(198, 214, 232)
	atmo.Decay = Color3.fromRGB(112, 132, 158)

	local bloom = Lighting:FindFirstChild("AnimeBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "AnimeBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.18
	bloom.Threshold = 1.8
	bloom.Size = 18

	local rays = Lighting:FindFirstChild("AnimeSunRays") :: SunRaysEffect?
	if not rays then
		rays = Instance.new("SunRaysEffect")
		rays.Name = "AnimeSunRays"
		rays.Parent = Lighting
	end
	rays.Intensity = 0.08
	rays.Spread = 0.7

	local cc = Lighting:FindFirstChild("AnimeColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "AnimeColorCorrection"
		cc.Parent = Lighting
	end
	cc.Saturation = 0.14
	cc.Contrast = 0.06
	cc.Brightness = 0.02
	cc.TintColor = Color3.fromRGB(255, 251, 246)

	if rootModel then
		rootModel:SetAttribute("LightingProfile", "VillageBalancedAnime")
		rootModel:SetAttribute("ClockTime", 15.8)
	end
end

return VillageLighting
