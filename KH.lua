local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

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

local function copyText(text)
	if typeof(setclipboard) == "function" and pcall(setclipboard, text) then
		return true
	end
	if typeof(toclipboard) == "function" and pcall(toclipboard, text) then
		return true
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

local lineHeight = 18
local listHeight = #SUPPORTED_GAMES * lineHeight
local panelWidth = 340
local panelHeight = 78 + listHeight
local targetY = 16
local hiddenY = -panelHeight - 16

local Gui = Instance.new("ScreenGui")
Gui.Name = "KerrHubToastPanel"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Gui.Parent = parentGui

local Panel = Instance.new("Frame")
Panel.Size = UDim2.fromOffset(panelWidth, panelHeight)
Panel.AnchorPoint = Vector2.new(0.5, 0)
Panel.Position = UDim2.new(0.5, 0, 0, targetY)
Panel.BackgroundColor3 = Color3.fromRGB(14, 14, 17)
Panel.BackgroundTransparency = 0.05
Panel.BorderSizePixel = 0
Panel.Parent = Gui

local cam = workspace.CurrentCamera
if cam then
	local vw = cam.ViewportSize.X
	if vw < panelWidth + 20 then
		local Scale = Instance.new("UIScale")
		Scale.Scale = math.clamp((vw - 16) / panelWidth, 0.72, 1)
		Scale.Parent = Panel
	end
end

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -206, 0, 24)
Title.Position = UDim2.fromOffset(14, 12)
Title.BackgroundTransparency = 1
Title.Text = "KERR HUB • SUPPORTED"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextSize = 11
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Panel

local CopyScriptBtn = Instance.new("TextButton")
CopyScriptBtn.Size = UDim2.fromOffset(96, 24)
CopyScriptBtn.Position = UDim2.new(1, -198, 0, 12)
CopyScriptBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
CopyScriptBtn.BorderSizePixel = 0
CopyScriptBtn.Text = "COPY SCRIPT"
CopyScriptBtn.TextColor3 = Color3.fromRGB(12, 12, 15)
CopyScriptBtn.TextSize = 10
CopyScriptBtn.Font = Enum.Font.GothamBold
CopyScriptBtn.AutoButtonColor = false
CopyScriptBtn.Parent = Panel

local CopyDcBtn = Instance.new("TextButton")
CopyDcBtn.Size = UDim2.fromOffset(84, 24)
CopyDcBtn.Position = UDim2.new(1, -98, 0, 12)
CopyDcBtn.BackgroundColor3 = Color3.fromRGB(36, 36, 44)
CopyDcBtn.BorderSizePixel = 0
CopyDcBtn.Text = "COPY DC"
CopyDcBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
CopyDcBtn.TextSize = 10
CopyDcBtn.Font = Enum.Font.GothamBold
CopyDcBtn.AutoButtonColor = false
CopyDcBtn.Parent = Panel

local lines = table.create(#SUPPORTED_GAMES)
for i, name in ipairs(SUPPORTED_GAMES) do
	lines[i] = "•  " .. name
end

local GamesLabel = Instance.new("TextLabel")
GamesLabel.Size = UDim2.new(1, -28, 0, listHeight)
GamesLabel.Position = UDim2.fromOffset(14, 44)
GamesLabel.BackgroundTransparency = 1
GamesLabel.Text = table.concat(lines, "\n")
GamesLabel.TextColor3 = Color3.fromRGB(215, 215, 224)
GamesLabel.TextSize = 12
GamesLabel.Font = Enum.Font.GothamMedium
GamesLabel.TextXAlignment = Enum.TextXAlignment.Left
GamesLabel.TextYAlignment = Enum.TextYAlignment.Top
GamesLabel.Parent = Panel

local BarBg = Instance.new("Frame")
BarBg.Size = UDim2.new(1, -28, 0, 3)
BarBg.Position = UDim2.new(0, 14, 1, -12)
BarBg.BackgroundColor3 = Color3.fromRGB(38, 38, 46)
BarBg.BorderSizePixel = 0
BarBg.Parent = Panel

local BarFill = Instance.new("Frame")
BarFill.Size = UDim2.fromScale(1, 1)
BarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
BarFill.BorderSizePixel = 0
BarFill.Parent = BarBg

local busyScript, busyDc = false, false
local resetScriptAt, resetDcAt = 0, 0

CopyScriptBtn.Activated:Connect(function()
	local ok = copyText(SCRIPT_LOADER)
	CopyScriptBtn.Text = ok and "COPIED!" or "NO CLIP"
	resetScriptAt = os.clock() + 1.2
	busyScript = true
end)

CopyDcBtn.Activated:Connect(function()
	local ok = copyText(DISCORD_INVITE)
	CopyDcBtn.Text = ok and "COPIED!" or "NO CLIP"
	resetDcAt = os.clock() + 1.2
	busyDc = true
end)

local startTime = os.clock()
local closing = false
local conn

conn = RunService.RenderStepped:Connect(function()
	local now = os.clock()

	if busyScript and now >= resetScriptAt then
		busyScript = false
		if CopyScriptBtn.Parent then
			CopyScriptBtn.Text = "COPY SCRIPT"
		end
	end
	if busyDc and now >= resetDcAt then
		busyDc = false
		if CopyDcBtn.Parent then
			CopyDcBtn.Text = "COPY DC"
		end
	end

	local elapsed = now - startTime
	if elapsed < DURATION then
		local left = 1 - (elapsed / DURATION)
		BarFill.Size = UDim2.fromScale(left, 1)
		local slideT = math.clamp(elapsed / 0.18, 0, 1)
		local y = hiddenY + (targetY - hiddenY) * slideT
		Panel.Position = UDim2.new(0.5, 0, 0, y)
	else
		if not closing then
			closing = true
			startTime = now
			BarFill.Size = UDim2.fromScale(0, 1)
		end
		local outT = math.clamp((now - startTime) / 0.16, 0, 1)
		local y = targetY + (hiddenY - targetY) * outT
		Panel.Position = UDim2.new(0.5, 0, 0, y)
		if outT >= 1 then
			if conn then
				conn:Disconnect()
			end
			if Gui.Parent then
				Gui:Destroy()
			end
		end
	end
end)
