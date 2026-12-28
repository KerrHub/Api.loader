--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local LocalPlayer = Players.LocalPlayer

local ok, UI = pcall(function()
	return loadstring(game:HttpGet("https://raw.githubusercontent.com/KerrHub/Kerrhub_Library.lua/refs/heads/main/KerrHub/Kerrhub_Library.lua"))()
end)

if not ok or type(UI) ~= "table" then
	warn("[KerrhubUI] Failed to load library:", UI)
	return
end

local Win = UI:CreateWindow({
	Title = "YUTA HUB",
	Name = "YutaHubUI",
	Theme = "Noctra",
	Author = "KerrHub",
	Version = "2.5.2",
	IconsUrl = "https://raw.githubusercontent.com/KerrHub/Kerrhub_Library.lua/refs/heads/main/KerrhubIcons.lua"
})

-- Shared state
local State = {
	EspEnabled = false,
	EspColor = Color3.fromRGB(0, 170, 255),
	SpeedEnabled = false,
	WalkSpeed = 32,
	JumpEnabled = false,
	JumpPower = 75,
	FlyEnabled = false,
	FlySpeed = 60,
	NoClipEnabled = false,
	InfJumpEnabled = false,
	FullbrightEnabled = false,
	FovEnabled = false,
	FovValue = 90,
	AntiAfkEnabled = true,
	DiscordInvite = "https://discord.gg/QxRKp9wNeE"
}

local OriginalLighting = {
	Brightness = Lighting.Brightness,
	ClockTime = Lighting.ClockTime,
	FogEnd = Lighting.FogEnd,
	GlobalShadows = Lighting.GlobalShadows
}

local DefaultFov = workspace.CurrentCamera and workspace.CurrentCamera.FieldOfView or 70
local EspObjects: { [Player]: Highlight } = {}
local FlyBodyVelocity: BodyVelocity? = nil
local FlyBodyGyro: BodyGyro? = nil

local function getHumanoid(): Humanoid?
	local char = LocalPlayer.Character
	if not char then return nil end
	return char:FindFirstChildOfClass("Humanoid")
end

local function getRoot(): BasePart?
	local char = LocalPlayer.Character
	if not char then return nil end
	return char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- 1. ESP helpers
local function clearEspForPlayer(plr: Player)
	local hl = EspObjects[plr]
	if hl then
		hl:Destroy()
		EspObjects[plr] = nil
	end
end

local function applyEspForPlayer(plr: Player)
	if plr == LocalPlayer then return end
	clearEspForPlayer(plr)
	if not State.EspEnabled or not plr.Character then return end

	local hl = Instance.new("Highlight")
	hl.Name = "YutaHub_ESP"
	hl.Adornee = plr.Character
	hl.FillColor = State.EspColor
	hl.OutlineColor = Color3.fromRGB(255, 255, 255)
	hl.FillTransparency = 0.65
	hl.OutlineTransparency = 0.1
	hl.Parent = plr.Character
	EspObjects[plr] = hl
end

local function refreshAllEsp()
	for _, plr in ipairs(Players:GetPlayers()) do
		if State.EspEnabled then
			applyEspForPlayer(plr)
		else
			clearEspForPlayer(plr)
		end
	end
end

local function updateEspColors()
	for _, hl in pairs(EspObjects) do
		if hl and hl.Parent then
			hl.FillColor = State.EspColor
		end
	end
end

Players.PlayerAdded:Connect(function(plr)
	plr.CharacterAdded:Connect(function()
		if State.EspEnabled then
			task.wait(0.25)
			applyEspForPlayer(plr)
		end
	end)
end)

Players.PlayerRemoving:Connect(clearEspForPlayer)

-- 2. Fly helpers
local function stopFly()
	if FlyBodyVelocity then
		FlyBodyVelocity:Destroy()
		FlyBodyVelocity = nil
	end
	if FlyBodyGyro then
		FlyBodyGyro:Destroy()
		FlyBodyGyro = nil
	end
end

local function startFly()
	local root = getRoot()
	if not root then return end
	stopFly()

	local bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	bv.Velocity = Vector3.zero
	bv.Parent = root
	FlyBodyVelocity = bv

	local bg = Instance.new("BodyGyro")
	bg.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
	bg.P = 3000
	bg.CFrame = root.CFrame
	bg.Parent = root
	FlyBodyGyro = bg
end

-- Tabs & Sections
local Main = Win:CreateTab("Main", "sliders")
local MoveSec = Main:CreateSection("Movement", "Left")
local VisualSec = Main:CreateSection("Visuals & Utility", "Right")

-- Feature 1: Speed Toggle
MoveSec:CreateToggle("Speed Boost", false, function(enabled)
	State.SpeedEnabled = enabled
	local hum = getHumanoid()
	if hum then
		hum.WalkSpeed = enabled and State.WalkSpeed or 16
	end
end, "speedToggle")

-- Feature 2: Speed Slider
MoveSec:CreateSlider("Walk Speed", 16, 150, State.WalkSpeed, function(val)
	State.WalkSpeed = val
	local hum = getHumanoid()
	if hum and State.SpeedEnabled then
		hum.WalkSpeed = val
	end
end, "walkSpeedSlider")

-- Feature 3: Jump Toggle + Power
MoveSec:CreateToggle("Jump Boost", false, function(enabled)
	State.JumpEnabled = enabled
	local hum = getHumanoid()
	if hum then
		hum.UseJumpPower = true
		hum.JumpPower = enabled and State.JumpPower or 50
	end
end, "jumpToggle")

-- Feature 4: Fly Toggle
MoveSec:CreateToggle("Fly", false, function(enabled)
	State.FlyEnabled = enabled
	if enabled then
		startFly()
	else
		stopFly()
	end
	Win:CreateNotification({
		Title = "Fly",
		Description = enabled and "Fly enabled (WASD + Space/Ctrl)" or "Fly disabled"
	})
end, "flyToggle")

-- Feature 5: NoClip Toggle
MoveSec:CreateToggle("NoClip", false, function(enabled)
	State.NoClipEnabled = enabled
end, "noclipToggle")

-- Feature 6: Infinite Jump Toggle
MoveSec:CreateToggle("Infinite Jump", false, function(enabled)
	State.InfJumpEnabled = enabled
end, "infJumpToggle")

-- Feature 7: ESP Toggle
VisualSec:CreateToggle("Player ESP", false, function(enabled)
	State.EspEnabled = enabled
	refreshAllEsp()
end, "espToggle")

-- Color Picker: ESP Highlight Color
local function onEspColorChanged(color: Color3)
	State.EspColor = color
	updateEspColors()
end

if typeof(VisualSec.CreateColorPicker) == "function" then
	VisualSec:CreateColorPicker("ESP Color", State.EspColor, onEspColorChanged, "espColorPicker")
elseif typeof(VisualSec.AddColorPicker) == "function" then
	VisualSec:AddColorPicker("ESP Color", State.EspColor, onEspColorChanged, "espColorPicker")
else
	warn("[YutaHub] Color picker method not found on section; using default ESP color.")
end

-- Feature 8: Fullbright Toggle
VisualSec:CreateToggle("Fullbright", false, function(enabled)
	State.FullbrightEnabled = enabled
	if enabled then
		Lighting.Brightness = 2
		Lighting.ClockTime = 14
		Lighting.FogEnd = 1e5
		Lighting.GlobalShadows = false
	else
		Lighting.Brightness = OriginalLighting.Brightness
		Lighting.ClockTime = OriginalLighting.ClockTime
		Lighting.FogEnd = OriginalLighting.FogEnd
		Lighting.GlobalShadows = OriginalLighting.GlobalShadows
	end
end, "fullbrightToggle")

-- Feature 9: Custom FOV Slider
VisualSec:CreateSlider("Camera FOV", 50, 120, State.FovValue, function(val)
	State.FovValue = val
	State.FovEnabled = true
	if workspace.CurrentCamera then
		workspace.CurrentCamera.FieldOfView = val
	end
end, "fovSlider")

-- Feature 10: Anti-AFK + Copy Discord
VisualSec:CreateToggle("Anti-AFK", true, function(enabled)
	State.AntiAfkEnabled = enabled
end, "antiAfkToggle")

VisualSec:CreateButton("Copy Discord Invite", function()
	if setclipboard then
		setclipboard(State.DiscordInvite)
		Win:CreateNotification({ Title = "Discord", Description = "Invite copied to clipboard." })
	end
end)

-- Input & Runtime Loops
UserInputService.JumpRequest:Connect(function()
	if not State.InfJumpEnabled then return end
	local hum = getHumanoid()
	if hum then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end)

LocalPlayer.Idled:Connect(function()
	if not State.AntiAfkEnabled then return end
	local vu = game:GetService("VirtualUser")
	vu:CaptureController()
	vu:ClickButton2(Vector2.zero)
end)

LocalPlayer.CharacterAdded:Connect(function(char)
	task.wait(0.3)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		if State.SpeedEnabled then hum.WalkSpeed = State.WalkSpeed end
		if State.JumpEnabled then
			hum.UseJumpPower = true
			hum.JumpPower = State.JumpPower
		end
	end
	if State.FlyEnabled then startFly() end
end)

RunService.Stepped:Connect(function()
	if State.NoClipEnabled and LocalPlayer.Character then
		for _, part in ipairs(LocalPlayer.Character:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CanCollide = false
			end
		end
	end
end)

RunService.RenderStepped:Connect(function()
	local cam = workspace.CurrentCamera
	if cam then
		cam.FieldOfView = State.FovEnabled and State.FovValue or DefaultFov
	end

	if State.FlyEnabled and FlyBodyVelocity and FlyBodyGyro and cam then
		local moveDir = Vector3.zero
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then moveDir += cam.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then moveDir -= cam.CFrame.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then moveDir += cam.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then moveDir -= cam.CFrame.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then moveDir += Vector3.yAxis end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then moveDir -= Vector3.yAxis end

		FlyBodyVelocity.Velocity = moveDir.Magnitude > 0 and moveDir.Unit * State.FlySpeed or Vector3.zero
		FlyBodyGyro.CFrame = cam.CFrame
	end
end)
