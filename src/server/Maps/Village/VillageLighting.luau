--!strict
-- VillageLighting.luau
-- Iluminação cinematográfica de anime em fim de tarde (ClockTime = 16.0) para o mapa "Village":
--   • Sombras longas realçando o relevo dos bustos do penhasco e as fachadas da vila.
--   • Atmosfera quente suave, SunRays sutil, Bloom controlado e ColorCorrection vibrante.

local Lighting = game:GetService("Lighting")

local VillageLighting = {}

function VillageLighting.Apply(rootModel: Model?)
	pcall(function()
		(Lighting :: any).Technology = Enum.Technology.Future
	end)

	pcall(function()
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.28
		Lighting.ClockTime = 16.0
		Lighting.Brightness = 2.72
		Lighting.Ambient = Color3.fromRGB(88, 92, 102)
		Lighting.OutdoorAmbient = Color3.fromRGB(130, 134, 146)
		Lighting.ColorShift_Top = Color3.fromRGB(255, 234, 198)
		Lighting.ColorShift_Bottom = Color3.fromRGB(76, 84, 106)
		Lighting.EnvironmentDiffuseScale = 0.72
		Lighting.EnvironmentSpecularScale = 0.48
	end)

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	atmo.Density = 0.26
	atmo.Offset = 0.14
	atmo.Color = Color3.fromRGB(220, 224, 240)
	atmo.Decay = Color3.fromRGB(150, 154, 178)
	atmo.Glare = 0.22
	atmo.Haze = 1.6

	local rays = Lighting:FindFirstChild("AnimeSunRays") :: SunRaysEffect?
	if not rays then
		rays = Instance.new("SunRaysEffect")
		rays.Name = "AnimeSunRays"
		rays.Parent = Lighting
	end
	rays.Intensity = 0.10
	rays.Spread = 0.62

	local bloom = Lighting:FindFirstChild("AnimeBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Name = "AnimeBloom"
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.25
	bloom.Size = 18
	bloom.Threshold = 1.4

	local cc = Lighting:FindFirstChild("AnimeColorCorrection") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Name = "AnimeColorCorrection"
		cc.Parent = Lighting
	end
	cc.Brightness = 0.02
	cc.Contrast = 0.08
	cc.Saturation = 0.12
	cc.TintColor = Color3.fromRGB(255, 250, 244)

	if rootModel then
		rootModel:SetAttribute("LightingProfile", "VillageEvening")
		rootModel:SetAttribute("ClockTime", 16.0)
	end
end

return VillageLighting
