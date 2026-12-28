local KERRHUB = loadstring(game:HttpGet("https://raw.githubusercontent.com/KerrHub/Kerrhub_Library.lua/refs/heads/main/KERRHUB_Library.lua"))()

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

local function getHumanoid()
	local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
	return character:WaitForChild("Humanoid")
end

-- HD Graphics controller (safe backup + restore)
local HDGraphics = {
	Enabled = false,
	Preset = "Ultra",
	Backup = nil,
	Created = {},
}

local Presets = {
	Balanced = {
		Brightness = 2.0,
		Exposure = 0.05,
		ClockTime = 16.5,
		Bloom = 0.25,
		Contrast = 0.08,
		Saturation = 0.08,
		SunRays = 0.10,
		FogDensity = 0.14,
		DOF = false,
	},
	Ultra = {
		Brightness = 2.4,
		Exposure = 0.12,
		ClockTime = 17.6,
		Bloom = 0.45,
		Contrast = 0.16,
		Saturation = 0.14,
		SunRays = 0.18,
		FogDensity = 0.22,
		DOF = true,
	},
	Cinematic = {
		Brightness = 2.7,
		Exposure = 0.20,
		ClockTime = 18.2,
		Bloom = 0.60,
		Contrast = 0.24,
		Saturation = 0.18,
		SunRays = 0.26,
		FogDensity = 0.28,
		DOF = true,
	},
}

local function clearHDObjects()
	for _, obj in ipairs(HDGraphics.Created) do
		if obj and obj.Parent then
			obj:Destroy()
		end
	end
	table.clear(HDGraphics.Created)
end

local function trackHD(inst, parent)
	inst.Parent = parent
	table.insert(HDGraphics.Created, inst)
	return inst
end

function HDGraphics:Enable(presetName)
	local name = presetName or self.Preset
	local cfg = Presets[name] or Presets.Ultra
	self.Preset = name

	if not self.Backup then
		local terrain = Workspace:FindFirstChildOfClass("Terrain")
		self.Backup = {
			Technology = Lighting.Technology,
			GlobalShadows = Lighting.GlobalShadows,
			Brightness = Lighting.Brightness,
			ExposureCompensation = Lighting.ExposureCompensation,
			ClockTime = Lighting.ClockTime,
			ShadowSoftness = Lighting.ShadowSoftness,
			WaterWaveSize = terrain and terrain.WaterWaveSize,
			WaterWaveSpeed = terrain and terrain.WaterWaveSpeed,
			WaterReflectance = terrain and terrain.WaterReflectance,
			WaterTransparency = terrain and terrain.WaterTransparency,
		}
	end

	clearHDObjects()

	pcall(function()
		Lighting.Technology = Enum.Technology.Future
	end)
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25

	TweenService:Create(
		Lighting,
		TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Brightness = cfg.Brightness,
			ExposureCompensation = cfg.Exposure,
			ClockTime = cfg.ClockTime,
		}
	):Play()

	local atmo = trackHD(Instance.new("Atmosphere"), Lighting)
	atmo.Name = "KerrHub_Atmosphere"
	atmo.Density = cfg.FogDensity
	atmo.Haze = 1.4
	atmo.Glare = 0.15

	local bloom = trackHD(Instance.new("BloomEffect"), Lighting)
	bloom.Name = "KerrHub_Bloom"
	bloom.Intensity = cfg.Bloom
	bloom.Size = 24
	bloom.Threshold = 1.15

	local cc = trackHD(Instance.new("ColorCorrectionEffect"), Lighting)
	cc.Name = "KerrHub_ColorCorrection"
	cc.Contrast = cfg.Contrast
	cc.Saturation = cfg.Saturation
	cc.TintColor = name == "Cinematic" and Color3.fromRGB(255, 226, 200) or Color3.fromRGB(255, 248, 238)

	local rays = trackHD(Instance.new("SunRaysEffect"), Lighting)
	rays.Name = "KerrHub_SunRays"
	rays.Intensity = cfg.SunRays
	rays.Spread = 0.72

	if cfg.DOF then
		local dof = trackHD(Instance.new("DepthOfFieldEffect"), Lighting)
		dof.Name = "KerrHub_DOF"
		dof.FarIntensity = 0.22
		dof.FocusDistance = 45
		dof.InFocusRadius = 30
		dof.NearIntensity = 0.05
	end

	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		terrain.WaterWaveSize = 0.18
		terrain.WaterWaveSpeed = 14
		terrain.WaterReflectance = 0.85
		terrain.WaterTransparency = 0.12
	end

	self.Enabled = true
end

function HDGraphics:Disable()
	clearHDObjects()
	local b = self.Backup
	if b then
		pcall(function()
			Lighting.Technology = b.Technology
		end)
		Lighting.GlobalShadows = b.GlobalShadows
		Lighting.Brightness = b.Brightness
		Lighting.ExposureCompensation = b.ExposureCompensation
		Lighting.ClockTime = b.ClockTime
		Lighting.ShadowSoftness = b.ShadowSoftness

		local terrain = Workspace:FindFirstChildOfClass("Terrain")
		if terrain and b.WaterWaveSize then
			terrain.WaterWaveSize = b.WaterWaveSize
			terrain.WaterWaveSpeed = b.WaterWaveSpeed
			terrain.WaterReflectance = b.WaterReflectance
			terrain.WaterTransparency = b.WaterTransparency
		end
	end
	self.Enabled = false
end

-- UI Window (using KERRHUB)
local Window = KERRHUB:CreateWindow({
	Title = "My Hub",
	Icon = "rocket",
	Credit = "Below",
	Size = Vector2.new(640, 430),
})

local Main = Window:AddTab({ Name = "Main", Icon = "home" })

local Player = Main:AddSection({ Name = "Player", Icon = "user" })
Player:AddSlider({
	Name = "Walk speed",
	Min = 16,
	Max = 120,
	Default = 16,
	Callback = function(speed)
		local hum = getHumanoid()
		if hum then
			hum.WalkSpeed = speed
		end
	end,
})
Player:AddButton({
	Name = "Jump",
	Callback = function()
		local hum = getHumanoid()
		if hum then
			hum.Jump = true
		end
	end,
})

local Sky = Main:AddSection({ Name = "Sky", Icon = "sun", Side = "Right" })
Sky:AddToggle({
	Name = "Daytime",
	Callback = function(on)
		Lighting.ClockTime = on and 11 or 23
	end,
})
Sky:AddDropdown({
	Name = "HD Preset",
	Options = { "Balanced", "Ultra", "Cinematic" },
	Default = "Ultra",
	Callback = function(selected)
		HDGraphics.Preset = selected
		if HDGraphics.Enabled then
			HDGraphics:Enable(selected)
		end
	end,
})
Sky:AddToggle({
	Name = "HD Graphics",
	Callback = function(on)
		if on then
			HDGraphics:Enable(HDGraphics.Preset)
		else
			HDGraphics:Disable()
		end
	end,
})
Sky:AddButton({
	Name = "Copy Discord Invite",
	Callback = function()
		if setclipboard then
			setclipboard("https://discord.gg/QxRKp9wNeE")
		end
	end,
})
