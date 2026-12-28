--!strict
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local MaterialService = game:GetService("MaterialService")

local KERR = loadstring(game:HttpGet("https://raw.githubusercontent.com/KerrHub/Kerrhub_Library.lua/refs/heads/main/KERRHUB_Library.lua"))()

local Window = KERR:CreateWindow({
	Title = "KERR HUB",
	Icon = "rocket",
	Credit = "Below",
	Size = Vector2.new(640, 430),
})

local Main = Window:AddTab({ Name = "Main", Icon = "home" })
local Graphics = Window:AddTab({ Name = "Graphics", Icon = "sparkles" })

--// Max Graphics State
local MaxHD = {
	Enabled = false,
	Preset = "UltraHD", -- "UltraHD" | "Cinematic" | "Neon" | "GoldenHour"
	Reflections = true,
	DepthOfField = true,
	SunRays = true,
	Bloom = true,
	TextureBoost = true,
	LockLighting = true,
	ClockTime = 17.6,
	Exposure = 0.22,
	Brightness = 3.5,
	ShadowSoftness = 0.12,
	SavedLighting = {
		Technology = Lighting.Technology,
		GlobalShadows = Lighting.GlobalShadows,
		EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
		EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
		ShadowSoftness = Lighting.ShadowSoftness,
		ExposureCompensation = Lighting.ExposureCompensation,
		Brightness = Lighting.Brightness,
		ClockTime = Lighting.ClockTime,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		ColorShift_Top = Lighting.ColorShift_Top,
		ColorShift_Bottom = Lighting.ColorShift_Bottom,
	},
	SavedParts = {} :: { [BasePart]: { Material: Enum.Material, Reflectance: number } },
	DescendantConn = nil :: RBXScriptConnection?,
	LockConn = nil :: RBXScriptConnection?,
}

local function clearManagedLighting()
	for _, child in ipairs(Lighting:GetChildren()) do
		if child:GetAttribute("KerrMaxHD") then
			child:Destroy()
		end
	end
end

local function tunePart(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	if not MaxHD.SavedParts[part] then
		MaxHD.SavedParts[part] = {
			Material = part.Material,
			Reflectance = part.Reflectance,
		}
	end

	if MaxHD.Reflections then
		if part.Material == Enum.Material.SmoothPlastic or part.Material == Enum.Material.Plastic then
			part.Reflectance = math.max(part.Reflectance, 0.12)
		elseif part.Material == Enum.Material.Metal or part.Material == Enum.Material.DiamondPlate then
			part.Reflectance = math.max(part.Reflectance, 0.45)
		elseif part.Material == Enum.Material.Glass then
			part.Reflectance = math.max(part.Reflectance, 0.65)
		end
	end

	if MaxHD.TextureBoost and part:IsA("MeshPart") then
		pcall(function()
			part.RenderFidelity = Enum.RenderFidelity.Precise
		end)
	end
end

local function applyWorldBoost()
	if not MaxHD.Reflections and not MaxHD.TextureBoost then
		return
	end

	pcall(function()
		MaterialService.Use2022Materials = true
	end)

	for _, inst in ipairs(Workspace:GetDescendants()) do
		tunePart(inst)
	end

	if MaxHD.DescendantConn then
		MaxHD.DescendantConn:Disconnect()
		MaxHD.DescendantConn = nil
	end

	MaxHD.DescendantConn = Workspace.DescendantAdded:Connect(function(inst)
		if MaxHD.Enabled then
			tunePart(inst)
		end
	end)
end

local function restoreWorldBoost()
	if MaxHD.DescendantConn then
		MaxHD.DescendantConn:Disconnect()
		MaxHD.DescendantConn = nil
	end

	for part, old in pairs(MaxHD.SavedParts) do
		if part and part.Parent then
			part.Material = old.Material
			part.Reflectance = old.Reflectance
		end
	end
	table.clear(MaxHD.SavedParts)
end

local function applyMaxGraphics()
	clearManagedLighting()

	pcall(function()
		Lighting.Technology = Enum.Technology.Future
	end)
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = MaxHD.Reflections and 1 or 0.4
	Lighting.EnvironmentSpecularScale = MaxHD.Reflections and 1 or 0.3
	Lighting.ShadowSoftness = MaxHD.ShadowSoftness
	Lighting.ExposureCompensation = MaxHD.Exposure
	Lighting.Brightness = MaxHD.Brightness
	Lighting.ClockTime = MaxHD.ClockTime
	Lighting.Ambient = Color3.fromRGB(58, 66, 82)
	Lighting.OutdoorAmbient = Color3.fromRGB(128, 138, 158)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 244, 224)
	Lighting.ColorShift_Bottom = Color3.fromRGB(85, 96, 118)

	local sky = Instance.new("Sky")
	sky.Name = "KerrHD_Sky"
	sky.SunAngularSize = 11
	sky.MoonAngularSize = 11
	sky.StarCount = 3000
	sky:SetAttribute("KerrMaxHD", true)
	sky.Parent = Lighting

	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "KerrHD_Atmosphere"
	atmosphere.Density = 0.36
	atmosphere.Offset = 0.22
	atmosphere.Color = Color3.fromRGB(205, 216, 232)
	atmosphere.Decay = Color3.fromRGB(98, 108, 128)
	atmosphere.Glare = 0.42
	atmosphere.Haze = 1.65
	atmosphere:SetAttribute("KerrMaxHD", true)
	atmosphere.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "KerrHD_ColorCorrection"
	cc.Brightness = 0.04
	cc.Contrast = 0.24
	cc.Saturation = 0.18
	cc.TintColor = Color3.fromRGB(255, 250, 242)
	cc:SetAttribute("KerrMaxHD", true)
	cc.Parent = Lighting

	if MaxHD.Bloom then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "KerrHD_Bloom"
		bloom.Intensity = 0.58
		bloom.Size = 28
		bloom.Threshold = 1.05
		bloom:SetAttribute("KerrMaxHD", true)
		bloom.Parent = Lighting
	end

	if MaxHD.SunRays then
		local sunRays = Instance.new("SunRaysEffect")
		sunRays.Name = "KerrHD_SunRays"
		sunRays.Intensity = 0.18
		sunRays.Spread = 0.85
		sunRays:SetAttribute("KerrMaxHD", true)
		sunRays.Parent = Lighting
	end

	if MaxHD.DepthOfField then
		local dof = Instance.new("DepthOfFieldEffect")
		dof.Name = "KerrHD_DoF"
		dof.FarIntensity = 0.24
		dof.FocusDistance = 42
		dof.InFocusRadius = 32
		dof.NearIntensity = 0.08
		dof:SetAttribute("KerrMaxHD", true)
		dof.Parent = Lighting
	end

	if MaxHD.Preset == "Cinematic" then
		Lighting.ClockTime = 20.4
		Lighting.ExposureCompensation = MaxHD.Exposure + 0.08
		cc.Contrast = 0.32
		cc.Saturation = 0.1
		cc.TintColor = Color3.fromRGB(208, 224, 255)
	elseif MaxHD.Preset == "Neon" then
		Lighting.ClockTime = 0.3
		Lighting.Brightness = 4.2
		cc.Contrast = 0.36
		cc.Saturation = 0.42
		cc.TintColor = Color3.fromRGB(195, 220, 255)
	elseif MaxHD.Preset == "GoldenHour" then
		Lighting.ClockTime = 18.1
		Lighting.Brightness = 3.8
		atmosphere.Glare = 0.65
		cc.TintColor = Color3.fromRGB(255, 226, 190)
	end

	applyWorldBoost()
end

local function resetMaxGraphics()
	clearManagedLighting()
	restoreWorldBoost()

	local saved = MaxHD.SavedLighting
	pcall(function()
		Lighting.Technology = saved.Technology
	end)
	Lighting.GlobalShadows = saved.GlobalShadows
	Lighting.EnvironmentDiffuseScale = saved.EnvironmentDiffuseScale
	Lighting.EnvironmentSpecularScale = saved.EnvironmentSpecularScale
	Lighting.ShadowSoftness = saved.ShadowSoftness
	Lighting.ExposureCompensation = saved.ExposureCompensation
	Lighting.Brightness = saved.Brightness
	Lighting.ClockTime = saved.ClockTime
	Lighting.Ambient = saved.Ambient
	Lighting.OutdoorAmbient = saved.OutdoorAmbient
	Lighting.ColorShift_Top = saved.ColorShift_Top
	Lighting.ColorShift_Bottom = saved.ColorShift_Bottom
end

--// Safe UI Builder for Graphics Tab
local Section = Graphics
if typeof(Graphics.AddSection) == "function" then
	Section = Graphics:AddSection({ Name = "Maximum HD Engine" })
end

local function addToggle(opts: { Name: string, Default: boolean, Callback: (boolean) -> () })
	if typeof(Section.AddToggle) == "function" then
		return Section:AddToggle(opts)
	elseif typeof(Graphics.AddToggle) == "function" then
		return Graphics:AddToggle(opts)
	end
end

local function addDropdown(opts: { Name: string, Values: { string }, Default: string, Callback: (string) -> () })
	if typeof(Section.AddDropdown) == "function" then
		return Section:AddDropdown(opts)
	elseif typeof(Graphics.AddDropdown) == "function" then
		return Graphics:AddDropdown(opts)
	end
end

local function addSlider(opts: { Name: string, Min: number, Max: number, Default: number, Callback: (number) -> () })
	if typeof(Section.AddSlider) == "function" then
		return Section:AddSlider(opts)
	elseif typeof(Graphics.AddSlider) == "function" then
		return Graphics:AddSlider(opts)
	end
end

local function addButton(opts: { Name: string, Callback: () -> () })
	if typeof(Section.AddButton) == "function" then
		return Section:AddButton(opts)
	elseif typeof(Graphics.AddButton) == "function" then
		return Graphics:AddButton(opts)
	end
end

addToggle({
	Name = "Enable Max HD Graphics",
	Default = false,
	Callback = function(state: boolean)
		MaxHD.Enabled = state
		if state then
			applyMaxGraphics()
		else
			resetMaxGraphics()
		end
	end,
})

addDropdown({
	Name = "Shader Preset",
	Values = { "UltraHD", "GoldenHour", "Cinematic", "Neon" },
	Default = "UltraHD",
	Callback = function(value: string)
		MaxHD.Preset = value
		if MaxHD.Enabled then
			applyMaxGraphics()
		end
	end,
})

addToggle({
	Name = "Reflections & PBR Boost",
	Default = true,
	Callback = function(state: boolean)
		MaxHD.Reflections = state
		if MaxHD.Enabled then
			applyMaxGraphics()
		end
	end,
})

addToggle({
	Name = "Precise Mesh & Texture Boost",
	Default = true,
	Callback = function(state: boolean)
		MaxHD.TextureBoost = state
		if MaxHD.Enabled then
			applyMaxGraphics()
		end
	end,
})

addToggle({
	Name = "Bloom Effect",
	Default = true,
	Callback = function(state: boolean)
		MaxHD.Bloom = state
		if MaxHD.Enabled then
			applyMaxGraphics()
		end
	end,
})

addToggle({
	Name = "Sun Rays",
	Default = true,
	Callback = function(state: boolean)
		MaxHD.SunRays = state
		if MaxHD.Enabled then
			applyMaxGraphics()
		end
	end,
})

addToggle({
	Name = "Depth of Field",
	Default = true,
	Callback = function(state: boolean)
		MaxHD.DepthOfField = state
		if MaxHD.Enabled then
			applyMaxGraphics()
		end
	end,
})

addToggle({
	Name = "Lock Lighting (Anti-Reset)",
	Default = true,
	Callback = function(state: boolean)
		MaxHD.LockLighting = state
	end,
})

addSlider({
	Name = "Clock Time",
	Min = 0,
	Max = 24,
	Default = 17.6,
	Callback = function(val: number)
		MaxHD.ClockTime = val
		if MaxHD.Enabled then
			Lighting.ClockTime = val
		end
	end,
})

addSlider({
	Name = "Exposure",
	Min = -1,
	Max = 1.5,
	Default = 0.22,
	Callback = function(val: number)
		MaxHD.Exposure = val
		if MaxHD.Enabled then
			Lighting.ExposureCompensation = val
		end
	end,
})

addButton({
	Name = "Reset All Graphics",
	Callback = function()
		MaxHD.Enabled = false
		resetMaxGraphics()
	end,
})

if MaxHD.LockConn then
	MaxHD.LockConn:Disconnect()
end

MaxHD.LockConn = Lighting.ChildRemoved:Connect(function(child)
	if MaxHD.Enabled and MaxHD.LockLighting and child:GetAttribute("KerrMaxHD") then
		task.defer(function()
			if MaxHD.Enabled then
				applyMaxGraphics()
			end
		end)
	end
end)
