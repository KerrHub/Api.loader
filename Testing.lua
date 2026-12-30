-- KERR HUB - UI Shell Only (No features, no hooks, no disk saves)
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local DISCORD_INVITE = "https://discord.gg/QxRKp9wNeE"

-- Clean up previous instance if re-executed
local existing = playerGui:FindFirstChild("EntrenchedUIShell")
if existing then
	existing:Destroy()
end

local THEME = {
	Bg = Color3.fromRGB(16, 18, 24),
	Panel = Color3.fromRGB(24, 27, 36),
	Border = Color3.fromRGB(46, 52, 68),
	Text = Color3.fromRGB(235, 240, 250),
	Muted = Color3.fromRGB(148, 158, 180),
	Accent = Color3.fromRGB(88, 130, 255),
	Off = Color3.fromRGB(54, 60, 76),
}

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color or THEME.Border
	s.Thickness = thickness or 1
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

-- Root ScreenGui
local gui = Instance.new("ScreenGui")
gui.Name = "EntrenchedUIShell"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- Main Window
local main = Instance.new("Frame")
main.Name = "Main"
main.Size = UDim2.fromOffset(480, 300)
main.Position = UDim2.new(0.5, -240, 0.5, -150)
main.BackgroundColor3 = THEME.Bg
main.BorderSizePixel = 0
main.Parent = gui
corner(main, 10)
stroke(main, THEME.Border, 1)

-- Header
local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 42)
header.BackgroundColor3 = THEME.Panel
header.BorderSizePixel = 0
header.Parent = main
corner(header, 10)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -170, 1, 0)
title.Position = UDim2.fromOffset(14, 0)
title.BackgroundTransparency = 1
title.Text = "ENTRENCHED HUB"
title.TextColor3 = THEME.Text
title.TextXAlignment = Enum.TextXAlignment.Left
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.Parent = header

-- Top-right Discord copy button
local discordBtn = Instance.new("TextButton")
discordBtn.Size = UDim2.fromOffset(92, 26)
discordBtn.Position = UDim2.new(1, -142, 0.5, -13)
discordBtn.BackgroundColor3 = THEME.Off
discordBtn.Text = "Copy Discord"
discordBtn.TextColor3 = THEME.Text
discordBtn.Font = Enum.Font.GothamMedium
discordBtn.TextSize = 11
discordBtn.Parent = header
corner(discordBtn, 6)

discordBtn.MouseButton1Click:Connect(function()
	if setclipboard then
		pcall(setclipboard, DISCORD_INVITE)
	end
	discordBtn.Text = "Copied!"
	task.delay(1.2, function()
		if discordBtn.Parent then
			discordBtn.Text = "Copy Discord"
		end
	end)
end)

-- Top-right Minimize button
local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(34, 26)
minBtn.Position = UDim2.new(1, -44, 0.5, -13)
minBtn.BackgroundColor3 = THEME.Off
minBtn.Text = "-"
minBtn.TextColor3 = THEME.Text
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
minBtn.Parent = header
corner(minBtn, 6)

-- Dragging support via Header
do
	local dragging = false
	local dragStart, startPos
	header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = main.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

-- Sidebar Tabs
local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 128, 1, -52)
sidebar.Position = UDim2.fromOffset(8, 48)
sidebar.BackgroundColor3 = THEME.Panel
sidebar.BorderSizePixel = 0
sidebar.Parent = main
corner(sidebar, 8)

local sideList = Instance.new("UIListLayout")
sideList.Padding = UDim.new(0, 6)
sideList.Parent = sidebar

local sidePad = Instance.new("UIPadding")
sidePad.PaddingTop = UDim.new(0, 8)
sidePad.PaddingLeft = UDim.new(0, 8)
sidePad.PaddingRight = UDim.new(0, 8)
sidePad.Parent = sidebar

-- Content Area
local content = Instance.new("Frame")
content.Size = UDim2.new(1, -150, 1, -52)
content.Position = UDim2.fromOffset(142, 48)
content.BackgroundColor3 = THEME.Panel
content.BorderSizePixel = 0
content.Parent = main
corner(content, 8)

local contentList = Instance.new("UIListLayout")
contentList.Padding = UDim.new(0, 8)
contentList.Parent = content

local contentPad = Instance.new("UIPadding")
contentPad.PaddingTop = UDim.new(0, 10)
contentPad.PaddingLeft = UDim.new(0, 10)
contentPad.PaddingRight = UDim.new(0, 10)
contentPad.Parent = content

-- Reusable UI Toggle factory (state only, no gameplay logic)
local function createToggle(parent, labelText, defaultState, onChanged)
	local state = defaultState == true

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 40)
	row.BackgroundColor3 = THEME.Bg
	row.BorderSizePixel = 0
	row.Parent = parent
	corner(row, 8)
	stroke(row, THEME.Border, 1)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -76, 1, 0)
	label.Position = UDim2.fromOffset(12, 0)
	label.BackgroundTransparency = 1
	label.Text = labelText
	label.TextColor3 = THEME.Text
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 13
	label.Parent = row

	local pill = Instance.new("TextButton")
	pill.Size = UDim2.fromOffset(48, 24)
	pill.Position = UDim2.new(1, -60, 0.5, -12)
	pill.Text = ""
	pill.AutoButtonColor = false
	pill.Parent = row
	corner(pill, 12)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(18, 18)
	knob.Position = UDim2.fromOffset(3, 3)
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.BorderSizePixel = 0
	knob.Parent = pill
	corner(knob, 9)

	local function render(instant)
		local targetBg = state and THEME.Accent or THEME.Off
		local targetPos = state and UDim2.fromOffset(27, 3) or UDim2.fromOffset(3, 3)
		if instant then
			pill.BackgroundColor3 = targetBg
			knob.Position = targetPos
		else
			TweenService:Create(pill, TweenInfo.new(0.14), { BackgroundColor3 = targetBg }):Play()
			TweenService:Create(knob, TweenInfo.new(0.14), { Position = targetPos }):Play()
		end
	end

	render(true)

	pill.MouseButton1Click:Connect(function()
		state = not state
		render(false)
		if onChanged then
			onChanged(state)
		end
	end)

	return {
		Get = function() return state end,
		Set = function(v)
			state = v == true
			render(false)
		end,
	}
end

-- Pages
local pages = {}
local tabButtons = {}

local function makePage(name)
	local p = Instance.new("ScrollingFrame")
	p.Name = name
	p.Size = UDim2.fromScale(1, 1)
	p.BackgroundTransparency = 1
	p.ScrollBarThickness = 3
	p.Visible = false
	p.Parent = content

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.Parent = p
	return p
end

local function selectTab(name)
	for k, page in pairs(pages) do
		page.Visible = (k == name)
	end
	for k, btn in pairs(tabButtons) do
		btn.BackgroundColor3 = (k == name) and THEME.Accent or THEME.Bg
	end
end

for _, tabName in ipairs({ "Main", "Settings" }) do
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 32)
	btn.BackgroundColor3 = THEME.Bg
	btn.Text = tabName
	btn.TextColor3 = THEME.Text
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 12
	btn.Parent = sidebar
	corner(btn, 6)
	tabButtons[tabName] = btn

	local page = makePage(tabName)
	pages[tabName] = page

	btn.MouseButton1Click:Connect(function()
		selectTab(tabName)
	end)
end

-- Example blank toggles (wire your own callbacks later)
createToggle(pages.Main, "Toggle Button 1", false, function(isOn)
	print("Toggle 1:", isOn)
end)

createToggle(pages.Main, "Toggle Button 2", false, function(isOn)
	print("Toggle 2:", isOn)
end)

createToggle(pages.Settings, "UI Compact Mode", false, function(isOn)
	main.Size = isOn and UDim2.fromOffset(420, 240) or UDim2.fromOffset(480, 300)
end)

selectTab("Main")

-- Minimize button + RightShift global toggle
local function setVisible(v)
	main.Visible = v
end

minBtn.MouseButton1Click:Connect(function()
	setVisible(false)
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.RightShift then
		setVisible(not main.Visible)
	end
end)
