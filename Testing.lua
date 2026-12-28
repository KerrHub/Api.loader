local KERRHUB = loadstring(game:HttpGet("https://raw.githubusercontent.com/KerrHub/Kerrhub_Library.lua/refs/heads/main/KERRHUB_Library.lua"))()

local Window = KERRHUB:CreateWindow({
	Title = "KERR HUB",
	Icon = "rocket",
	Credit = "finn",
	Size = Vector2.new(640, 430),
})

-- HD Graphics Module (pichhla script ya GitHub loader)
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local HDGraphics = { Enabled = false, Preset = "Ultra" }
local backup, createdObjects = {}, {}

local function saveOriginalState()
	if next(backup) ~= nil then return end
	backup.Lighting = {
		Technology = Lighting.Technology,
		GlobalShadows = Lighting.GlobalShadows,
		Brightness = Lighting.Brightness,
		ExposureCompensation = Lighting.ExposureCompensation,
		EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
		EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
		ShadowSoftness = Lighting.ShadowSoftness,
		ClockTime = Lighting.ClockTime,
		GeographicLatitude = Lighting.GeographicLatitude,
	}
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		backup.Terrain = {
			WaterWaveSize = terrain.WaterWaveSize,
			WaterWaveSpeed = terrain.WaterWaveSpeed,
			WaterReflectance = terrain.WaterReflectance,
			WaterTransparency = terrain.WaterTransparency,
		}
	end
end

local function clearCreatedEffects()
	for _, obj in ipairs(createdObjects) do
		if obj and obj.Parent then obj:Destroy() end
	end
	table.clear(createdObjects)
end

local function track(inst, parent)
	inst.Parent = parent
	table.insert(createdObjects, inst)
	return inst
end

local function applyPresetConfig(preset)
	local cfg = {
		Brightness = 2.4, Exposure = 0.12, ClockTime = 17.6,
		BloomIntensity = 0.45, BloomSize = 24, BloomThreshold = 1.15,
		Contrast = 0.16, Saturation = 0.14, Tint = Color3.fromRGB(255, 248, 238),
		SunRaysIntensity = 0.18, SunRaysSpread = 0.72, HazeDensity = 0.22,
		Glare = 0.15, DOFEnabled = true,
	}
	if preset == "Balanced" then
		cfg.Brightness, cfg.Exposure, cfg.BloomIntensity = 2.0, 0.05, 0.25
		cfg.Contrast, cfg.Saturation, cfg.SunRaysIntensity, cfg.DOFEnabled = 0.08, 0.08, 0.10, false
	elseif preset == "Cinematic" then
		cfg.Brightness, cfg.Exposure, cfg.ClockTime = 2.7, 0.20, 18.2
		cfg.BloomIntensity, cfg.Contrast, cfg.Saturation = 0.60, 0.24, 0.18
		cfg.Tint, cfg.SunRaysIntensity, cfg.DOFEnabled = Color3.fromRGB(255, 226, 200), 0.26, true
	end
	return cfg
end

function HDGraphics:Enable(preset)
	if preset then self.Preset = preset end
	saveOriginalState()
	clearCreatedEffects()
	local cfg = applyPresetConfig(self.Preset)

	pcall(function() Lighting.Technology = Enum.Technology.Future end)
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GeographicLatitude = 32

	TweenService:Create(Lighting, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = cfg.Brightness,
		ExposureCompensation = cfg.Exposure,
		ClockTime = cfg.ClockTime,
	}):Play()

	local atmo = track(Instance.new("Atmosphere"), Lighting)
	atmo.Name, atmo.Density, atmo.Glare, atmo.Haze = "KerrHub_Atmosphere", cfg.HazeDensity, cfg.Glare, 1.4

	local bloom = track(Instance.new("BloomEffect"), Lighting)
	bloom.Name, bloom.Intensity, bloom.Size, bloom.Threshold = "KerrHub_Bloom", cfg.BloomIntensity, cfg.BloomSize, cfg.BloomThreshold

	local cc = track(Instance.new("ColorCorrectionEffect"), Lighting)
	cc.Name, cc.Contrast, cc.Saturation, cc.TintColor = "KerrHub_ColorCorrection", cfg.Contrast, cfg.Saturation, cfg.Tint

	local sun = track(Instance.new("SunRaysEffect"), Lighting)
	sun.Name, sun.Intensity, sun.Spread = "KerrHub_SunRays", cfg.SunRaysIntensity, cfg.SunRaysSpread

	if cfg.DOFEnabled then
		local dof = track(Instance.new("DepthOfFieldEffect"), Lighting)
		dof.Name, dof.FarIntensity, dof.FocusDistance, dof.InFocusRadius = "KerrHub_DOF", 0.22, 45, 30
	end

	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		terrain.WaterWaveSize, terrain.WaterWaveSpeed, terrain.WaterReflectance, terrain.WaterTransparency = 0.18, 14, 0.85, 0.12
	end
	self.Enabled = true
end

function HDGraphics:Disable()
	clearCreatedEffects()
	if backup.Lighting then
		for k, v in pairs(backup.Lighting) do
			pcall(function() Lighting[k] = v end)
		end
	end
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain and backup.Terrain then
		for k, v in pairs(backup.Terrain) do terrain[k] = v end
	end
	self.Enabled = false
end

-- Library ke exact method names (AddTab / AddToggle / AddDropdown / AddButton) aapki library ke hisaab se adjust kar lena
local VisualsTab = Window.AddTab and Window:AddTab("Visuals", "palette") or nil
if VisualsTab then
	if VisualsTab.AddDropdown then
		VisualsTab:AddDropdown("HD Preset", { "Balanced", "Ultra", "Cinematic" }, function(selected)
			HDGraphics.Preset = selected
			if HDGraphics.Enabled then HDGraphics:Enable(selected) end
		end)
	end
	if VisualsTab.AddToggle then
		VisualsTab:AddToggle("HD Graphics", false, function(state)
			if state then HDGraphics:Enable() else HDGraphics:Disable() end
		end)
	end
	if VisualsTab.AddButton then
		VisualsTab:AddButton("Copy Discord", function()
			if setclipboard then setclipboard("https://discord.gg/QxRKp9wNeE") end
		end)
	end
end
