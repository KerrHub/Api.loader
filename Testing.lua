local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")
local Lighting = game:GetService("Lighting")

local LocalPlayer = Players.LocalPlayer
local SUPPORTED_GAMES = {
	"Murder Mystery 2",
	"[Fps] One Tap",
	"Draw Me! 🎨",
	"Throw Food For Animals",
	"Dueling-Grounds",
}
local DISCORD_INVITE = "https://discord.gg/QxRKp9wNeE"
local SCRIPT_LOADER = 'loadstring(game:HttpGet("https://raw.githubusercontent.com/KerrHub/Api.loader/refs/heads/main/Api.lua"))()'
local DURATION = 8

local function trimEffect(obj)
	if obj:IsA("ParticleEmitter") or obj:IsA("Trail") then
		pcall(function()
			local life = obj.Lifetime
			obj.Lifetime = NumberRange.new(math.min(life.Min, 0.2), math.min(life.Max, 0.45))
			if obj:IsA("ParticleEmitter") and obj.Rate > 25 then
				obj.Rate = 25
			end
		end)
	elseif obj:IsA("Decal") or obj:IsA("Texture") then
		pcall(function()
			if obj.Transparency < 0.15 then
				obj.Transparency = 0.15
			end
		end)
	end
end

local function startBackgroundSmoothPass()
	if _G.KerrHubSmoothStarted then
		return
	end
	_G.KerrHubSmoothStarted = true

	-- 1. Safe lighting trim (one-time)
	pcall(function()
		Lighting.GlobalShadows = false
		Lighting.EnvironmentSpecularScale = 0.2
		Lighting.EnvironmentDiffuseScale = 0.3
		for _, child in ipairs(Lighting:GetChildren()) do
			if child:IsA("BlurEffect") or child:IsA("DepthOfFieldEffect") or child:IsA("SunRaysEffect") then
				child.Enabled = false
			end
		end
	end)

	-- 2. Existing workspace effects in chunks (low CPU pressure)
	task.spawn(function()
		local descendants = workspace:GetDescendants()
		for i = 1, #descendants do
			trimEffect(descendants[i])
			if i % 300 == 0 then
				task.wait()
			end
		end
	end)

	-- 3. New effects watcher (debounced via queue, no frame-spam loop)
	local queue = {}
	local flushing = false

	workspace.DescendantAdded:Connect(function(obj)
		if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Decal") or obj:IsA("Texture") then
			queue[#queue + 1] = obj
			if not flushing then
				flushing = true
				task.delay(0.5, function()
					local batch = queue
					queue = {}
					flushing = false
					for i = 1, #batch do
						local item = batch[i]
						if item and item.Parent then
							trimEffect(item)
						end
					end
				end)
			end
		end
	end)
end

startBackgroundSmoothPass()

local function getGuiParent()
	if typeof(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then
			return hui
		end
	end
	local okCore, core = pcall(function()
		return CoreGui
	end)
	if okCore and core then
		return core
	end
	if LocalPlayer then
		return LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end
	return nil
end

local function copyToClipboard(text)
	if typeof(setclipboard) == "function" then
		if pcall(setclipboard, text) then
			return true
		end
	end
	if typeof(toclipboard) == "function" then
		if pcall(toclipboard, text) then
			return true
		end
	end
	return false
end

local parentGui = getGuiParent()
if not parentGui then
	return
end

local old = parentGui:FindFirstChild("KerrHubToastPanel")
if old then
	old:Destroy()
end

local Gui = Instance.new("ScreenGui")
Gui.Name = "KerrHubToastPanel"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Gui.Parent = parentGui

local lineHeight = 18
local listHeight = #SUPPORTED_GAMES * lineHeight
local panelWidth = 326
local panelHeight = 76 + listHeight
local targetY = 16
local hiddenY = -panelHeight - 14

local Panel = Instance.new("Frame")
Panel.Size = UDim2.fromOffset(panelWidth, panelHeight)
Panel.AnchorPoint = Vector2.new(0.5, 0)
Panel.Position = UDim2.new(0.5, 0, 0, hiddenY)
Panel.BackgroundColor3 = Color3.fromRGB(12, 12, 14)
Panel.BackgroundTransparency = 0.08
Panel.BorderSizePixel = 0
Panel.Parent = Gui

local Scale = Instance.new("UIScale")
Scale.Parent = Panel

local cam = workspace.CurrentCamera
if cam then
	Scale.Scale = math.clamp((cam.ViewportSize.X - 20) / panelWidth, 0.75, 1.05)
end

local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 12)
Corner.Parent = Panel

local Stroke = Instance.new("UIStroke")
Stroke.Color = Color3.fromRGB(255, 255, 255)
Stroke.Transparency = 0.74
Stroke.Thickness = 1
Stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
Stroke.Parent = Panel

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -196, 0, 24)
Title.Position = UDim2.fromOffset(14, 12)
Title.BackgroundTransparency = 1
Title.Text = "KERR HUB • SUPPORTED"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextSize = 11
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Panel

local CopyScriptBtn = Instance.new("TextButton")
CopyScriptBtn.Size = UDim2.fromOffset(92, 24)
CopyScriptBtn.Position = UDim2.new(1, -192, 0, 12)
CopyScriptBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
CopyScriptBtn.BorderSizePixel = 0
CopyScriptBtn.Text = "COPY SCRIPT"
CopyScriptBtn.TextColor3 = Color3.fromRGB(10, 10, 12)
CopyScriptBtn.TextSize = 10
CopyScriptBtn.Font = Enum.Font.GothamBold
CopyScriptBtn.AutoButtonColor = true
CopyScriptBtn.Parent = Panel

local CopyScriptCorner = Instance.new("UICorner")
CopyScriptCorner.CornerRadius = UDim.new(0, 6)
CopyScriptCorner.Parent = CopyScriptBtn

local CopyDcBtn = Instance.new("TextButton")
CopyDcBtn.Size = UDim2.fromOffset(82, 24)
CopyDcBtn.Position = UDim2.new(1, -94, 0, 12)
CopyDcBtn.BackgroundColor3 = Color3.fromRGB(34, 34, 40)
CopyDcBtn.BorderSizePixel = 0
CopyDcBtn.Text = "COPY DC"
CopyDcBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CopyDcBtn.TextSize = 10
CopyDcBtn.Font = Enum.Font.GothamBold
CopyDcBtn.AutoButtonColor = true
CopyDcBtn.Parent = Panel

local CopyDcCorner = Instance.new("UICorner")
CopyDcCorner.CornerRadius = UDim.new(0, 6)
CopyDcCorner.Parent = CopyDcBtn

local formattedList = table.create(#SUPPORTED_GAMES)
for i, gameName in ipairs(SUPPORTED_GAMES) do
	formattedList[i] = "•  " .. gameName
end

local GamesLabel = Instance.new("TextLabel")
GamesLabel.Size = UDim2.new(1, -28, 0, listHeight)
GamesLabel.Position = UDim2.fromOffset(14, 44)
GamesLabel.BackgroundTransparency = 1
GamesLabel.Text = table.concat(formattedList, "\n")
GamesLabel.TextColor3 = Color3.fromRGB(210, 210, 218)
GamesLabel.TextSize = 12
GamesLabel.Font = Enum.Font.GothamMedium
GamesLabel.TextXAlignment = Enum.TextXAlignment.Left
GamesLabel.TextYAlignment = Enum.TextYAlignment.Top
GamesLabel.Parent = Panel

local BarBg = Instance.new("Frame")
BarBg.Size = UDim2.new(1, -28, 0, 3)
BarBg.Position = UDim2.new(0, 14, 1, -12)
BarBg.BackgroundColor3 = Color3.fromRGB(36, 36, 42)
BarBg.BorderSizePixel = 0
BarBg.Parent = Panel

local BarFill = Instance.new("Frame")
BarFill.Size = UDim2.fromScale(1, 1)
BarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
BarFill.BorderSizePixel = 0
BarFill.Parent = BarBg

local busyScript = false
CopyScriptBtn.Activated:Connect(function()
	if busyScript then
		return
	end
	busyScript = true
	local ok = copyToClipboard(SCRIPT_LOADER)
	CopyScriptBtn.Text = ok and "COPIED!" or "NO CLIP"
	task.delay(1.2, function()
		if CopyScriptBtn and CopyScriptBtn.Parent then
			CopyScriptBtn.Text = "COPY SCRIPT"
		end
		busyScript = false
	end)
end)

local busyDc = false
CopyDcBtn.Activated:Connect(function()
	if busyDc then
		return
	end
	busyDc = true
	local ok = copyToClipboard(DISCORD_INVITE)
	CopyDcBtn.Text = ok and "COPIED!" or "NO CLIP"
	task.delay(1.2, function()
		if CopyDcBtn and CopyDcBtn.Parent then
			CopyDcBtn.Text = "COPY DC"
		end
		busyDc = false
	end)
end)

local inTween = TweenService:Create(
	Panel,
	TweenInfo.new(0.28, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
	{ Position = UDim2.new(0.5, 0, 0, targetY) }
)
local barTween = TweenService:Create(
	BarFill,
	TweenInfo.new(DURATION, Enum.EasingStyle.Linear),
	{ Size = UDim2.fromScale(0, 1) }
)

inTween:Play()
barTween:Play()

task.delay(DURATION, function()
	if not Gui or not Gui.Parent or not Panel or not Panel.Parent then
		return
	end

	local outTween = TweenService:Create(
		Panel,
		TweenInfo.new(0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.In),
		{ Position = UDim2.new(0.5, 0, 0, hiddenY) }
	)
	outTween:Play()

	task.delay(0.28, function()
		if Gui and Gui.Parent then
			Gui:Destroy()
		end
	end)
end)
