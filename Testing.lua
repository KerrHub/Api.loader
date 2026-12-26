local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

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

-- Apna valid Roblox Sound ID yahan daalein (e.g. "rbxassetid://1843529635")
local SOUND_ID = "rbxassetid://1843529635"
local SOUND_VOLUME = 0.5
local STOP_ON_ANY_INPUT = true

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
		local ok = pcall(setclipboard, text)
		if ok then
			return true
		end
	end
	if typeof(toclipboard) == "function" then
		local ok = pcall(toclipboard, text)
		if ok then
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

local oldSound = SoundService:FindFirstChild("KerrHubToastSong")
if oldSound then
	oldSound:Destroy()
end

local Song = Instance.new("Sound")
Song.Name = "KerrHubToastSong"
Song.SoundId = SOUND_ID
Song.Volume = SOUND_VOLUME
Song.Looped = false
Song.Parent = SoundService

local stopped = false
local inputConn
local destroyingConn

local function stopSong()
	if stopped then
		return
	end
	stopped = true

	if inputConn then
		inputConn:Disconnect()
		inputConn = nil
	end
	if destroyingConn then
		destroyingConn:Disconnect()
		destroyingConn = nil
	end

	pcall(function()
		Song:Stop()
		Song:Destroy()
	end)
end

pcall(function()
	Song:Play()
end)

local Gui = Instance.new("ScreenGui")
Gui.Name = "KerrHubToastPanel"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Gui.Parent = parentGui

destroyingConn = Gui.Destroying:Connect(stopSong)

if STOP_ON_ANY_INPUT then
	inputConn = UserInputService.InputBegan:Connect(function(_, gameProcessed)
		if not gameProcessed then
			stopSong()
		end
	end)
end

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

local function updateScale()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local vw = cam.ViewportSize.X
	Scale.Scale = math.clamp((vw - 20) / panelWidth, 0.75, 1.05)
end
updateScale()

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
	stopSong()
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
	stopSong()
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
	stopSong()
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
