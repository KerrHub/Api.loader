-- KerrHub Low-Lag Optimizer (PC + Mobile Safe)
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Optimizer = {
	Enabled = false,
	IsMobile = game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").KeyboardEnabled,
}

local SavedLighting = {
	GlobalShadows = Lighting.GlobalShadows,
	FogEnd = Lighting.FogEnd,
	Brightness = Lighting.Brightness,
	ExposureCompensation = Lighting.ExposureCompensation,
}

local function applyLightingPreset()
	Lighting.GlobalShadows = false
	Lighting.FogEnd = 100000
	Lighting.Brightness = 2
	Lighting.ExposureCompensation = 0.05

	for _, obj in ipairs(Lighting:GetChildren()) do
		if obj:IsA("PostEffect") then
			obj.Enabled = false
		end
	end
end

local function restoreLightingPreset()
	Lighting.GlobalShadows = SavedLighting.GlobalShadows
	Lighting.FogEnd = SavedLighting.FogEnd
	Lighting.Brightness = SavedLighting.Brightness
	Lighting.ExposureCompensation = SavedLighting.ExposureCompensation
end

local function cleanInstance(obj)
	if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then
		obj.Enabled = false
	elseif obj:IsA("BasePart") then
		obj.Material = Enum.Material.SmoothPlastic
		obj.Reflectance = 0
	elseif obj:IsA("Decal") or obj:IsA("Texture") then
		if Optimizer.IsMobile then
			obj.Transparency = math.max(obj.Transparency, 0.65)
		end
	end
end

function Optimizer:RunChunkedPass()
	local descendants = Workspace:GetDescendants()
	local budget = self.IsMobile and 250 or 700 -- per-frame cap

	for i = 1, #descendants do
		cleanInstance(descendants[i])
		if i % budget == 0 then
			RunService.Heartbeat:Wait()
		end
	end
end

function Optimizer:Toggle(state)
	self.Enabled = state
	if state then
		applyLightingPreset()
		task.spawn(function()
			self:RunChunkedPass()
		end)
	else
		restoreLightingPreset()
	end
end

return Optimizer
