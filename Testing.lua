-- DISCORD BOT - Full Webhook Builder (Profiles, Presets, RGB, Counters, Queue/429 Retry, GIF, 2D Preview)
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

-- Configure your webhook profiles locally before running
local WEBHOOK_PROFILES = {
	{ name = "Main Logs", url = "https://discord.com/api/webhooks/1586719158429687939/U-k2uCgfmbkVZvM2GpyXi0Ef0xEKNwlXHBfWJIK5-_xNgvAF2-FLz24-J81ClUFswEBf" },
	{ name = "Announcements", url = "" },
	{ name = "Alerts", url = "" },
}
local LOCK_WEBHOOK_URL = true
local COMMUNITY_INVITE = "https://discord.gg/QxRKp9wNeE"
local SEND_COOLDOWN = 2.5
local MAX_429_RETRIES = 3

local THEMES = {
	["Discord Dark"] = {
		WindowBg = Color3.fromRGB(22, 23, 28),
		PanelBg = Color3.fromRGB(30, 31, 38),
		InputBg = Color3.fromRGB(42, 44, 53),
		Accent = Color3.fromRGB(88, 101, 242),
		Text = Color3.fromRGB(245, 246, 250),
		Muted = Color3.fromRGB(150, 156, 170),
		PreviewBg = Color3.fromRGB(49, 51, 56),
		EmbedBg = Color3.fromRGB(43, 45, 49),
	},
	["Midnight Neon"] = {
		WindowBg = Color3.fromRGB(14, 16, 28),
		PanelBg = Color3.fromRGB(22, 26, 44),
		InputBg = Color3.fromRGB(32, 38, 62),
		Accent = Color3.fromRGB(0, 212, 255),
		Text = Color3.fromRGB(238, 248, 255),
		Muted = Color3.fromRGB(132, 154, 196),
		PreviewBg = Color3.fromRGB(20, 24, 38),
		EmbedBg = Color3.fromRGB(29, 35, 56),
	},
	["Glass Slate"] = {
		WindowBg = Color3.fromRGB(28, 30, 34),
		PanelBg = Color3.fromRGB(37, 40, 46),
		InputBg = Color3.fromRGB(50, 54, 62),
		Accent = Color3.fromRGB(46, 204, 113),
		Text = Color3.fromRGB(242, 244, 246),
		Muted = Color3.fromRGB(158, 165, 175),
		PreviewBg = Color3.fromRGB(44, 47, 53),
		EmbedBg = Color3.fromRGB(55, 59, 67),
	},
}

local COLOR_NAMES = {
	red = "ED4245", crimson = "DC143C", scarlet = "FF2400", ruby = "E0115F",
	coral = "FF7F50", salmon = "FA8072", green = "57F287", lime = "7CFC00",
	mint = "2ECC71", emerald = "50C878", teal = "1ABC9C", aqua = "00FFFF",
	blue = "5865F2", cobalt = "0047AB", sky = "87CEEB", indigo = "4B0082",
	cyan = "00D4FF", yellow = "FEE75C", gold = "F1C40F", amber = "FFBF00",
	orange = "E67E22", tangerine = "F28500", purple = "9B59B6", violet = "8A2BE2",
	magenta = "FF00FF", pink = "EB459E", rose = "FF007F", white = "FFFFFF",
	silver = "C0C0C0", slate = "607D8B", charcoal = "36454F", dark = "2B2D31",
}

local SWATCH_HEXES = {
	"5865F2", "0047AB", "00D4FF", "87CEEB", "1ABC9C", "50C878", "57F287", "7CFC00",
	"FEE75C", "F1C40F", "FFBF00", "E67E22", "FF7F50", "ED4245", "DC143C", "E0115F",
	"EB459E", "FF00FF", "9B59B6", "8A2BE2", "4B0082", "607D8B", "C0C0C0", "FFFFFF",
}

local BG_PRESETS = {
	{ name = "None", url = "" },
	{ name = "Snow Grid", url = "rbxassetid://6073628839" },
	{ name = "Soft Noise", url = "rbxassetid://6927295847" },
}

local MEDIA_PRESETS = {
	{ label = "Community Invite", field = "content", url = COMMUNITY_INVITE },
	{ label = "Reset Media", field = "clear", url = "" },
}

local function clampInt(val, minVal, maxVal)
	local n = tonumber(val) or minVal
	return math.clamp(math.floor(n), minVal, maxVal)
end

local function parseColor(inputStr)
	local cleaned = string.lower((inputStr or ""):gsub("#", ""):gsub("%s+", ""))
	if COLOR_NAMES[cleaned] then
		cleaned = COLOR_NAMES[cleaned]
	end
	if #cleaned == 6 and tonumber(cleaned, 16) then
		local num = tonumber(cleaned, 16)
		return Color3.fromHex(cleaned), num
	end
	return Color3.fromRGB(88, 101, 242), 0x5865F2
end

local function trimUrl(url)
	local trimmed = (url or ""):gsub("^%s+", ""):gsub("%s+$", "")
	return trimmed ~= "" and trimmed or nil
end

local function isDiscordMediaUrl(url)
	local t = trimUrl(url)
	if not t then
		return nil
	end
	if t:match("^https?://[%w%-%.]+%.[%w%-%.]+") then
		return t
	end
	return nil
end

local function isGifUrl(url)
	local t = isDiscordMediaUrl(url)
	if not t then
		return false
	end
	local lower = string.lower(t)
	return lower:match("%.gif([?#].*)?$") ~= nil
		or lower:find("tenor.com", 1, true) ~= nil
		or lower:find("giphy.com", 1, true) ~= nil
end

local function isRobloxPreviewImage(url)
	local t = trimUrl(url)
	if not t then
		return nil
	end
	if t:match("^rbxassetid://%d+$") or t:match("^rbxthumb://") or t:match("^https?://") then
		return t
	end
	return nil
end

local function parseRetryAfter(headers)
	if type(headers) ~= "table" then
		return 1.5
	end
	for k, v in pairs(headers) do
		if string.lower(tostring(k)) == "retry-after" then
			local num = tonumber(tostring(v))
			if num then
				return math.clamp(num, 0.5, 15)
			end
		end
	end
	return 1.5
end

local function requestRawPost(url, jsonBody)
	local req = (syn and syn.request)
		or (http and http.request)
		or http_request
		or request

	if req then
		local ok, res = pcall(function()
			return req({
				Url = url,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = jsonBody,
			})
		end)
		if not ok then
			return false, 0, tostring(res), nil
		end
		local code = (type(res) == "table" and (res.StatusCode or res.status_code)) or 0
		local headers = (type(res) == "table" and (res.Headers or res.headers)) or nil
		return (code >= 200 and code < 300), code, tostring(code), headers
	elseif RunService:IsServer() then
		local ok, res = pcall(function()
			return HttpService:RequestAsync({
				Url = url,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = jsonBody,
			})
		end)
		if not ok then
			return false, 0, tostring(res), nil
		end
		return res.Success, res.StatusCode or 0, tostring(res.StatusCode or 0), res.Headers
	else
		return false, 0, "Executor or ServerScript required", nil
	end
end

local function buildDiscordBotUI()
	local parent = (gethui and gethui()) or game:GetService("CoreGui")
	if not pcall(function()
		local _ = parent.Name
	end) then
		parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end

	local existing = parent:FindFirstChild("DiscordBotBuilderUI")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "DiscordBotBuilderUI"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent

	-- Optional click sound
	local clickSound = Instance.new("Sound")
	clickSound.SoundId = "rbxassetid://6895079853"
	clickSound.Volume = 0.25
	clickSound.Parent = SoundService
	local soundEnabled = true
	local function playClick()
		if soundEnabled then
			pcall(function()
				clickSound:Play()
			end)
		end
	end

	local themeOrder = { "Discord Dark", "Midnight Neon", "Glass Slate" }
	local themeIdx = 1
	local theme = THEMES[themeOrder[themeIdx]]

	-- Profiles state (deep copy so runtime edits don't mutate constants unexpectedly)
	local profiles = {}
	for i, p in ipairs(WEBHOOK_PROFILES) do
		profiles[i] = { name = p.name, url = p.url }
	end
	local activeProfileIdx = 1

	-- Saved presets state
	local savedPresets = {
		{
			name = "Server Online",
			bot = "DISCORD BOT",
			content = "",
			title = "Server Online",
			titleUrl = "",
			desc = "Host is healthy and ready.",
			color = "57F287",
			author = "",
			f1Name = "Status",
			f1Val = "Online",
			f2Name = "Region",
			f2Val = "Auto",
			footer = "",
		},
		{
			name = "Urgent Alert",
			bot = "DISCORD BOT",
			content = "",
			title = "Urgent Notice",
			titleUrl = "",
			desc = "Check announcements for details.",
			color = "ED4245",
			author = "",
			f1Name = "",
			f1Val = "",
			f2Name = "",
			f2Val = "",
			footer = "",
		},
	}

	-- Queue & 429 retry state
	local sendQueue = {}
	local queueWorkerRunning = false
	local statusTextRef = nil

	-- Floating Toggle Button (mobile-friendly touch target)
	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "TogglePanelButton"
	toggleBtn.Size = UDim2.new(0, 152, 0, 40)
	toggleBtn.Position = UDim2.new(0, 14, 0, 14)
	toggleBtn.BackgroundColor3 = theme.Accent
	toggleBtn.Text = "DISCORD BOT: ON"
	toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	toggleBtn.Font = Enum.Font.GothamBlack
	toggleBtn.TextSize = 12
	toggleBtn.Active = true
	toggleBtn.ZIndex = 20
	toggleBtn.Parent = gui
	Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 8)

	-- Main Resizable Window
	local main = Instance.new("Frame")
	main.Name = "MainWindow"
	main.Size = UDim2.new(0, 830, 0, 520)
	main.Position = UDim2.new(0.5, -415, 0.5, -260)
	main.BackgroundColor3 = theme.WindowBg
	main.BorderSizePixel = 0
	main.Active = true
	main.ClipsDescendants = true
	main.Parent = gui
	Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

	local function setPanelVisible(visible)
		playClick()
		main.Visible = visible
		toggleBtn.Text = visible and "DISCORD BOT: ON" or "DISCORD BOT: OFF"
	end

	toggleBtn.MouseButton1Click:Connect(function()
		setPanelVisible(not main.Visible)
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if not gameProcessed and input.KeyCode == Enum.KeyCode.RightShift then
			setPanelVisible(not main.Visible)
		end
	end)

	local mainBgImage = Instance.new("ImageLabel")
	mainBgImage.Name = "CustomWindowBg"
	mainBgImage.Size = UDim2.new(1, 0, 1, 0)
	mainBgImage.BackgroundTransparency = 1
	mainBgImage.Image = ""
	mainBgImage.ImageTransparency = 0.78
	mainBgImage.ScaleType = Enum.ScaleType.Crop
	mainBgImage.ZIndex = 0
	mainBgImage.Parent = main
	Instance.new("UICorner", mainBgImage).CornerRadius = UDim.new(0, 10)

	local mainStroke = Instance.new("UIStroke")
	mainStroke.Color = Color3.fromRGB(65, 70, 86)
	mainStroke.Thickness = 1
	mainStroke.Parent = main

	-- Top Bar
	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, 0, 0, 44)
	topBar.BackgroundColor3 = theme.PanelBg
	topBar.BackgroundTransparency = 0.12
	topBar.BorderSizePixel = 0
	topBar.ZIndex = 2
	topBar.Parent = main
	Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(0, 165, 1, 0)
	titleLabel.Position = UDim2.new(0, 14, 0, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = "DISCORD BOT"
	titleLabel.TextColor3 = theme.Text
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.TextSize = 15
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Parent = topBar

	local queueBadge = Instance.new("TextLabel")
	queueBadge.Size = UDim2.new(0, 96, 0, 24)
	queueBadge.Position = UDim2.new(0, 176, 0.5, -12)
	queueBadge.BackgroundColor3 = theme.InputBg
	queueBadge.Text = "Queue: 0"
	queueBadge.TextColor3 = theme.Muted
	queueBadge.Font = Enum.Font.GothamBold
	queueBadge.TextSize = 11
	queueBadge.Parent = topBar
	Instance.new("UICorner", queueBadge).CornerRadius = UDim.new(0, 6)

	local themeBtn = Instance.new("TextButton")
	themeBtn.Size = UDim2.new(0, 112, 0, 28)
	themeBtn.Position = UDim2.new(1, -264, 0.5, -14)
	themeBtn.BackgroundColor3 = theme.InputBg
	themeBtn.Text = "Theme: Dark"
	themeBtn.TextColor3 = theme.Text
	themeBtn.Font = Enum.Font.GothamBold
	themeBtn.TextSize = 11
	themeBtn.Parent = topBar
	Instance.new("UICorner", themeBtn).CornerRadius = UDim.new(0, 6)

	local inviteBtn = Instance.new("TextButton")
	inviteBtn.Size = UDim2.new(0, 100, 0, 28)
	inviteBtn.Position = UDim2.new(1, -146, 0.5, -14)
	inviteBtn.BackgroundColor3 = theme.Accent
	inviteBtn.Text = "Copy Discord"
	inviteBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	inviteBtn.Font = Enum.Font.GothamBold
	inviteBtn.TextSize = 11
	inviteBtn.Parent = topBar
	Instance.new("UICorner", inviteBtn).CornerRadius = UDim.new(0, 6)

	local hideBtn = Instance.new("TextButton")
	hideBtn.Size = UDim2.new(0, 32, 0, 28)
	hideBtn.Position = UDim2.new(1, -40, 0.5, -14)
	hideBtn.BackgroundColor3 = Color3.fromRGB(60, 63, 75)
	hideBtn.Text = "-"
	hideBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
	hideBtn.Font = Enum.Font.GothamBold
	hideBtn.TextSize = 16
	hideBtn.Parent = topBar
	Instance.new("UICorner", hideBtn).CornerRadius = UDim.new(0, 6)
	hideBtn.MouseButton1Click:Connect(function()
		setPanelVisible(false)
	end)

	-- Dragging
	do
		local dragging, dragStart, startPos = false, nil, nil
		topBar.InputBegan:Connect(function(input)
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

	-- Split Panels
	local leftPanel = Instance.new("Frame")
	leftPanel.Size = UDim2.new(0.5, -14, 1, -60)
	leftPanel.Position = UDim2.new(0, 10, 0, 52)
	leftPanel.BackgroundColor3 = theme.PanelBg
	leftPanel.BackgroundTransparency = 0.14
	leftPanel.BorderSizePixel = 0
	leftPanel.ZIndex = 2
	leftPanel.Parent = main
	Instance.new("UICorner", leftPanel).CornerRadius = UDim.new(0, 8)

	local rightPanel = Instance.new("ScrollingFrame")
	rightPanel.Size = UDim2.new(0.5, -14, 1, -60)
	rightPanel.Position = UDim2.new(0.5, 4, 0, 52)
	rightPanel.BackgroundColor3 = theme.PreviewBg
	rightPanel.BackgroundTransparency = 0.18
	rightPanel.BorderSizePixel = 0
	rightPanel.ScrollBarThickness = 5
	rightPanel.CanvasSize = UDim2.new(0, 0, 0, 660)
	rightPanel.ZIndex = 2
	rightPanel.Parent = main
	Instance.new("UICorner", rightPanel).CornerRadius = UDim.new(0, 8)

	local previewBgImage = Instance.new("ImageLabel")
	previewBgImage.Name = "CustomPreviewBg"
	previewBgImage.Size = UDim2.new(1, 0, 1, 0)
	previewBgImage.BackgroundTransparency = 1
	previewBgImage.Image = ""
	previewBgImage.ImageTransparency = 0.65
	previewBgImage.ScaleType = Enum.ScaleType.Crop
	previewBgImage.ZIndex = 1
	previewBgImage.Parent = rightPanel
	Instance.new("UICorner", previewBgImage).CornerRadius = UDim.new(0, 8)

	-- Tabs (5 compact tabs)
	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, -12, 0, 30)
	tabBar.Position = UDim2.new(0, 6, 0, 6)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 3
	tabBar.Parent = leftPanel

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 4)
	tabLayout.Parent = tabBar

	local tabNames = { "Builder", "Fields", "GIF & Media", "Presets", "Tools" }
	local tabBtns = {}
	local pages = {}

	for i, name in ipairs(tabNames) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.2, -3.2, 1, 0)
		btn.BackgroundColor3 = (i == 1) and theme.Accent or theme.InputBg
		btn.Text = name
		btn.TextColor3 = theme.Text
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 10
		btn.ZIndex = 3
		btn.Parent = tabBar
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
		tabBtns[i] = btn

		local page = Instance.new("ScrollingFrame")
		page.Size = UDim2.new(1, -12, 1, -116)
		page.Position = UDim2.new(0, 6, 0, 42)
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.ScrollBarThickness = 5
		page.CanvasSize = UDim2.new(0, 0, 0, 520)
		page.Visible = (i == 1)
		page.ZIndex = 3
		page.Parent = leftPanel

		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 6)
		layout.Parent = page
		layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			page.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 14)
		end)
		pages[i] = page
	end

	local activeTab = 1
	local function switchTab(idx)
		playClick()
		activeTab = idx
		for i = 1, #pages do
			pages[i].Visible = (i == idx)
			tabBtns[i].BackgroundColor3 = (i == idx) and theme.Accent or theme.InputBg
		end
	end
	for i, btn in ipairs(tabBtns) do
		btn.MouseButton1Click:Connect(function()
			switchTab(i)
		end)
	end

	local allInputs = {}
	local function makeInput(parentFrame, placeholder, height, defaultText)
		local box = Instance.new("TextBox")
		box.Size = UDim2.new(1, -6, 0, height or 32)
		box.BackgroundColor3 = theme.InputBg
		box.TextColor3 = theme.Text
		box.PlaceholderText = placeholder
		box.PlaceholderColor3 = theme.Muted
		box.Font = Enum.Font.Gotham
		box.TextSize = 12
		box.ClearTextOnFocus = false
		box.TextXAlignment = Enum.TextXAlignment.Left
		box.Text = defaultText or ""
		box.ZIndex = 4
		box.Parent = parentFrame
		Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
		local pad = Instance.new("UIPadding", box)
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingRight = UDim.new(0, 8)
		table.insert(allInputs, box)
		return box
	end

	local function makeToggle(parentFrame, labelText, initialState)
		local state = initialState == true
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, -6, 0, 32)
		btn.BackgroundColor3 = state and theme.Accent or theme.InputBg
		btn.Text = labelText .. ": " .. (state and "ON" or "OFF")
		btn.TextColor3 = theme.Text
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.ZIndex = 4
		btn.Parent = parentFrame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
		local function setState(newVal)
			state = newVal
			btn.Text = labelText .. ": " .. (state and "ON" or "OFF")
			btn.BackgroundColor3 = state and theme.Accent or theme.InputBg
		end
		btn.MouseButton1Click:Connect(function()
			playClick()
			setState(not state)
		end)
		return btn, function()
			return state
		end, setState
	end

	-- TAB 1: BUILDER + PROFILES + RGB + COUNTERS
	local profileRow = Instance.new("Frame")
	profileRow.Size = UDim2.new(1, -6, 0, 32)
	profileRow.BackgroundTransparency = 1
	profileRow.ZIndex = 4
	profileRow.Parent = pages[1]

	local profileSwitchBtn = Instance.new("TextButton")
	profileSwitchBtn.Size = UDim2.new(0.68, -3, 1, 0)
	profileSwitchBtn.BackgroundColor3 = theme.InputBg
	profileSwitchBtn.Text = "Profile: " .. profiles[activeProfileIdx].name
	profileSwitchBtn.TextColor3 = theme.Text
	profileSwitchBtn.Font = Enum.Font.GothamBold
	profileSwitchBtn.TextSize = 11
	profileSwitchBtn.ZIndex = 4
	profileSwitchBtn.Parent = profileRow
	Instance.new("UICorner", profileSwitchBtn).CornerRadius = UDim.new(0, 6)

	local unlockBtn = Instance.new("TextButton")
	unlockBtn.Size = UDim2.new(0.32, -3, 1, 0)
	unlockBtn.Position = UDim2.new(0.68, 3, 0, 0)
	unlockBtn.BackgroundColor3 = LOCK_WEBHOOK_URL and Color3.fromRGB(60, 64, 78) or theme.Accent
	unlockBtn.Text = LOCK_WEBHOOK_URL and "URL: Locked" or "URL: Open"
	unlockBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	unlockBtn.Font = Enum.Font.GothamBold
	unlockBtn.TextSize = 11
	unlockBtn.ZIndex = 4
	unlockBtn.Parent = profileRow
	Instance.new("UICorner", unlockBtn).CornerRadius = UDim.new(0, 6)

	local isLocked = LOCK_WEBHOOK_URL
	local urlBox = makeInput(pages[1], "Webhook URL", 32, isLocked and "Hook Connected (Locked)" or profiles[activeProfileIdx].url)
	if isLocked then
		urlBox.TextEditable = false
		urlBox.TextColor3 = Color3.fromRGB(87, 242, 135)
	end

	local function refreshProfileUrlBox()
		if isLocked then
			urlBox.Text = "Hook Connected (Locked)"
			urlBox.TextEditable = false
			urlBox.TextColor3 = Color3.fromRGB(87, 242, 135)
		else
			urlBox.Text = profiles[activeProfileIdx].url or ""
			urlBox.TextEditable = true
			urlBox.TextColor3 = theme.Text
		end
		profileSwitchBtn.Text = "Profile: " .. profiles[activeProfileIdx].name
		unlockBtn.Text = isLocked and "URL: Locked" or "URL: Open"
	end

	profileSwitchBtn.MouseButton1Click:Connect(function()
		playClick()
		activeProfileIdx = (activeProfileIdx % #profiles) + 1
		refreshProfileUrlBox()
	end)

	unlockBtn.MouseButton1Click:Connect(function()
		playClick()
		isLocked = not isLocked
		refreshProfileUrlBox()
	end)

	urlBox.FocusLost:Connect(function()
		if not isLocked then
			profiles[activeProfileIdx].url = urlBox.Text
		end
	end)

	local botNameBox = makeInput(pages[1], "Bot Name", 30, "DISCORD BOT")
	local contentBox = makeInput(pages[1], "Message Text (optional)", 30, "")
	local titleBox = makeInput(pages[1], "Embed Title (max 256)", 30, "")
	local titleUrlBox = makeInput(pages[1], "Title Link URL (https://...)", 30, "")
	local descBox = makeInput(pages[1], "Embed Description (max 4096)...", 60, "")
	descBox.TextWrapped = true
	descBox.TextYAlignment = Enum.TextYAlignment.Top

	local counterLbl = Instance.new("TextLabel")
	counterLbl.Size = UDim2.new(1, -6, 0, 18)
	counterLbl.BackgroundTransparency = 1
	counterLbl.Text = "Title: 0/256 | Desc: 0/4096"
	counterLbl.TextColor3 = theme.Muted
	counterLbl.Font = Enum.Font.Gotham
	counterLbl.TextSize = 10
	counterLbl.TextXAlignment = Enum.TextXAlignment.Left
	counterLbl.ZIndex = 4
	counterLbl.Parent = pages[1]

	-- Live 2D Color Box + RGB Inputs + 24 Swatches
	local colorRow = Instance.new("Frame")
	colorRow.Size = UDim2.new(1, -6, 0, 30)
	colorRow.BackgroundTransparency = 1
	colorRow.ZIndex = 4
	colorRow.Parent = pages[1]

	local colorBox = Instance.new("TextBox")
	colorBox.Size = UDim2.new(1, -40, 1, 0)
	colorBox.BackgroundColor3 = theme.InputBg
	colorBox.TextColor3 = theme.Text
	colorBox.PlaceholderText = "Hex or Name (ruby, cobalt, 5865F2)"
	colorBox.PlaceholderColor3 = theme.Muted
	colorBox.Font = Enum.Font.Gotham
	colorBox.TextSize = 12
	colorBox.ClearTextOnFocus = false
	colorBox.TextXAlignment = Enum.TextXAlignment.Left
	colorBox.Text = "5865F2"
	colorBox.ZIndex = 4
	colorBox.Parent = colorRow
	Instance.new("UICorner", colorBox).CornerRadius = UDim.new(0, 6)
	Instance.new("UIPadding", colorBox).PaddingLeft = UDim.new(0, 8)
	table.insert(allInputs, colorBox)

	local liveColorBox2D = Instance.new("Frame")
	liveColorBox2D.Size = UDim2.new(0, 32, 0, 30)
	liveColorBox2D.Position = UDim2.new(1, -32, 0, 0)
	liveColorBox2D.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	liveColorBox2D.ZIndex = 4
	liveColorBox2D.Parent = colorRow
	Instance.new("UICorner", liveColorBox2D).CornerRadius = UDim.new(0, 6)

	local rgbRow = Instance.new("Frame")
	rgbRow.Size = UDim2.new(1, -6, 0, 28)
	rgbRow.BackgroundTransparency = 1
	rgbRow.ZIndex = 4
	rgbRow.Parent = pages[1]
	local rgbLayout = Instance.new("UIListLayout")
	rgbLayout.FillDirection = Enum.FillDirection.Horizontal
	rgbLayout.Padding = UDim.new(0, 5)
	rgbLayout.Parent = rgbRow

	local function makeRgbBox(ph, def)
		local b = Instance.new("TextBox")
		b.Size = UDim2.new(0.333, -3.4, 1, 0)
		b.BackgroundColor3 = theme.InputBg
		b.TextColor3 = theme.Text
		b.PlaceholderText = ph
		b.PlaceholderColor3 = theme.Muted
		b.Font = Enum.Font.Gotham
		b.TextSize = 11
		b.ClearTextOnFocus = false
		b.Text = def
		b.ZIndex = 4
		b.Parent = rgbRow
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		table.insert(allInputs, b)
		return b
	end

	local rBox = makeRgbBox("R", "88")
	local gBox = makeRgbBox("G", "101")
	local bBox = makeRgbBox("B", "242")

	local swatchGrid = Instance.new("Frame")
	swatchGrid.Size = UDim2.new(1, -6, 0, 76)
	swatchGrid.BackgroundTransparency = 1
	swatchGrid.ZIndex = 4
	swatchGrid.Parent = pages[1]
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0, 26, 0, 22)
	gridLayout.CellPadding = UDim.new(0, 5, 0, 5)
	gridLayout.Parent = swatchGrid

	for _, hex in ipairs(SWATCH_HEXES) do
		local sw = Instance.new("TextButton")
		sw.BackgroundColor3 = Color3.fromHex(hex)
		sw.Text = ""
		sw.ZIndex = 4
		sw.Parent = swatchGrid
		Instance.new("UICorner", sw).CornerRadius = UDim.new(0, 5)
		sw.MouseButton1Click:Connect(function()
			playClick()
			colorBox.Text = hex
			local c = Color3.fromHex(hex)
			rBox.Text = tostring(math.floor(c.R * 255 + 0.5))
			gBox.Text = tostring(math.floor(c.G * 255 + 0.5))
			bBox.Text = tostring(math.floor(c.B * 255 + 0.5))
		end)
	end

	local syncingRgb = false
	for _, box in ipairs({ rBox, gBox, bBox }) do
		box.FocusLost:Connect(function()
			if syncingRgb then
				return
			end
			syncingRgb = true
			local r = clampInt(rBox.Text, 0, 255)
			local g = clampInt(gBox.Text, 0, 255)
			local b = clampInt(bBox.Text, 0, 255)
			rBox.Text, gBox.Text, bBox.Text = tostring(r), tostring(g), tostring(b)
			colorBox.Text = string.format("%02X%02X%02X", r, g, b)
			syncingRgb = false
		end)
	end

	-- TAB 2: FIELDS & MENTIONS
	local authorBox = makeInput(pages[2], "Author Name (optional)", 30, "")
	local f1Name = makeInput(pages[2], "Field 1 Name", 30, "")
	local f1Val = makeInput(pages[2], "Field 1 Value", 30, "")
	local f2Name = makeInput(pages[2], "Field 2 Name", 30, "")
	local f2Val = makeInput(pages[2], "Field 2 Value", 30, "")
	local footerBox = makeInput(pages[2], "Custom Footer (blank = hidden)", 30, "")

	local inlineBtn, getInline, setInline = makeToggle(pages[2], "Fields Inline", true)
	local tsBtn, getTs, setTs = makeToggle(pages[2], "Include Timestamp", false)
	local everyoneBtn, getEveryone, setEveryone = makeToggle(pages[2], "Ping @everyone", false)
	local soundBtn = Instance.new("TextButton")
	soundBtn.Size = UDim2.new(1, -6, 0, 32)
	soundBtn.BackgroundColor3 = theme.Accent
	soundBtn.Text = "Click Sound: ON"
	soundBtn.TextColor3 = theme.Text
	soundBtn.Font = Enum.Font.GothamBold
	soundBtn.TextSize = 11
	soundBtn.ZIndex = 4
	soundBtn.Parent = pages[2]
	Instance.new("UICorner", soundBtn).CornerRadius = UDim.new(0, 6)
	soundBtn.MouseButton1Click:Connect(function()
		soundEnabled = not soundEnabled
		soundBtn.Text = "Click Sound: " .. (soundEnabled and "ON" or "OFF")
		soundBtn.BackgroundColor3 = soundEnabled and theme.Accent or theme.InputBg
		playClick()
	end)

	-- TAB 3: GIF & MEDIA
	local gifUrlBox = makeInput(pages[3], "GIF Link (.gif / Tenor / Giphy https://...)", 30, "")
	local gifModeBtn, getGifMode, setGifMode = makeToggle(pages[3], "GIF Mode: Embed Image", true)
	gifModeBtn.Text = "GIF Mode: Embed Image (Click for Content)"
	gifModeBtn.MouseButton1Click:Connect(function()
		local nextState = not getGifMode()
		setGifMode(nextState)
		gifModeBtn.Text = nextState and "GIF Mode: Embed Image (Click for Content)" or "GIF Mode: Message Content"
	end)

	local avatarUrlBox = makeInput(pages[3], "Avatar Link (https://... or rbxassetid://)", 30, "")
	local thumbUrlBox = makeInput(pages[3], "Thumbnail Link (https://...)", 30, "")
	local bgUrlBox = makeInput(pages[3], "Panel BG Link (rbxassetid:// or https://)", 30, "")

	local mediaStatus = Instance.new("TextLabel")
	mediaStatus.Size = UDim2.new(1, -6, 0, 20)
	mediaStatus.BackgroundTransparency = 1
	mediaStatus.Text = "GIF & media links validated automatically."
	mediaStatus.TextColor3 = theme.Muted
	mediaStatus.Font = Enum.Font.Gotham
	mediaStatus.TextSize = 11
	mediaStatus.TextXAlignment = Enum.TextXAlignment.Left
	mediaStatus.ZIndex = 4
	mediaStatus.Parent = pages[3]

	local bgOpacity = 0.72
	local opacityLevels = { 0.85, 0.72, 0.55, 0.35 }
	local opIdx = 2
	local opacityBtn = Instance.new("TextButton")
	opacityBtn.Size = UDim2.new(1, -6, 0, 30)
	opacityBtn.BackgroundColor3 = theme.InputBg
	opacityBtn.Text = "BG Fade: 72% (Click to Cycle)"
	opacityBtn.TextColor3 = theme.Text
	opacityBtn.Font = Enum.Font.GothamBold
	opacityBtn.TextSize = 11
	opacityBtn.ZIndex = 4
	opacityBtn.Parent = pages[3]
	Instance.new("UICorner", opacityBtn).CornerRadius = UDim.new(0, 6)
	opacityBtn.MouseButton1Click:Connect(function()
		playClick()
		opIdx = (opIdx % #opacityLevels) + 1
		bgOpacity = opacityLevels[opIdx]
		mainBgImage.ImageTransparency = math.clamp(bgOpacity + 0.08, 0, 1)
		previewBgImage.ImageTransparency = bgOpacity
		opacityBtn.Text = ("BG Fade: %d%% (Click to Cycle)"):format(math.floor(bgOpacity * 100))
	end)

	for _, preset in ipairs(BG_PRESETS) do
		local pBtn = Instance.new("TextButton")
		pBtn.Size = UDim2.new(1, -6, 0, 28)
		pBtn.BackgroundColor3 = theme.InputBg
		pBtn.Text = "BG Preset: " .. preset.name
		pBtn.TextColor3 = theme.Text
		pBtn.Font = Enum.Font.GothamBold
		pBtn.TextSize = 11
		pBtn.ZIndex = 4
		pBtn.Parent = pages[3]
		Instance.new("UICorner", pBtn).CornerRadius = UDim.new(0, 6)
		pBtn.MouseButton1Click:Connect(function()
			playClick()
			bgUrlBox.Text = preset.url
		end)
	end

	for _, mp in ipairs(MEDIA_PRESETS) do
		local mBtn = Instance.new("TextButton")
		mBtn.Size = UDim2.new(1, -6, 0, 28)
		mBtn.BackgroundColor3 = theme.InputBg
		mBtn.Text = "Media: " .. mp.label
		mBtn.TextColor3 = theme.Text
		mBtn.Font = Enum.Font.GothamBold
		mBtn.TextSize = 11
		mBtn.ZIndex = 4
		mBtn.Parent = pages[3]
		Instance.new("UICorner", mBtn).CornerRadius = UDim.new(0, 6)
		mBtn.MouseButton1Click:Connect(function()
			playClick()
			if mp.field == "content" then
				contentBox.Text = mp.url
			elseif mp.field == "clear" then
				gifUrlBox.Text = ""
				avatarUrlBox.Text = ""
				thumbUrlBox.Text = ""
				bgUrlBox.Text = ""
			end
		end)
	end

	-- TAB 4: SAVED PRESETS & FAVORITES
	local presetNameBox = makeInput(pages[4], "New Preset Name", 30, "")
	local presetListHolder = Instance.new("Frame")
	presetListHolder.Size = UDim2.new(1, -6, 0, 220)
	presetListHolder.BackgroundTransparency = 1
	presetListHolder.ZIndex = 4
	presetListHolder.Parent = pages[4]
	local presetListLayout = Instance.new("UIListLayout")
	presetListLayout.Padding = UDim.new(0, 5)
	presetListLayout.Parent = presetListHolder

	local function applyPreset(p)
		playClick()
		botNameBox.Text = p.bot or "DISCORD BOT"
		contentBox.Text = p.content or ""
		titleBox.Text = p.title or ""
		titleUrlBox.Text = p.titleUrl or ""
		descBox.Text = p.desc or ""
		colorBox.Text = p.color or "5865F2"
		authorBox.Text = p.author or ""
		f1Name.Text = p.f1Name or ""
		f1Val.Text = p.f1Val or ""
		f2Name.Text = p.f2Name or ""
		f2Val.Text = p.f2Val or ""
		footerBox.Text = p.footer or ""
	end

	local function rebuildPresetList()
		for _, child in ipairs(presetListHolder:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for idx, p in ipairs(savedPresets) do
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, 0, 0, 32)
			row.BackgroundTransparency = 1
			row.ZIndex = 4
			row.Parent = presetListHolder

			local loadBtn = Instance.new("TextButton")
			loadBtn.Size = UDim2.new(0.76, -3, 1, 0)
			loadBtn.BackgroundColor3 = theme.InputBg
			loadBtn.Text = "Load: " .. p.name
			loadBtn.TextColor3 = theme.Text
			loadBtn.Font = Enum.Font.GothamBold
			loadBtn.TextSize = 11
			loadBtn.ZIndex = 4
			loadBtn.Parent = row
			Instance.new("UICorner", loadBtn).CornerRadius = UDim.new(0, 6)
			loadBtn.MouseButton1Click:Connect(function()
				applyPreset(p)
			end)

			local delBtn = Instance.new("TextButton")
			delBtn.Size = UDim2.new(0.24, -3, 1, 0)
			delBtn.Position = UDim2.new(0.76, 3, 0, 0)
			delBtn.BackgroundColor3 = Color3.fromRGB(180, 52, 58)
			delBtn.Text = "Del"
			delBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			delBtn.Font = Enum.Font.GothamBold
			delBtn.TextSize = 11
			delBtn.ZIndex = 4
			delBtn.Parent = row
			Instance.new("UICorner", delBtn).CornerRadius = UDim.new(0, 6)
			delBtn.MouseButton1Click:Connect(function()
				playClick()
				table.remove(savedPresets, idx)
				rebuildPresetList()
			end)
		end
		presetListHolder.Size = UDim2.new(1, -6, 0, math.max(32, #savedPresets * 37))
	end

	local savePresetBtn = Instance.new("TextButton")
	savePresetBtn.Size = UDim2.new(1, -6, 0, 32)
	savePresetBtn.BackgroundColor3 = theme.Accent
	savePresetBtn.Text = "Save Current as Preset"
	savePresetBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	savePresetBtn.Font = Enum.Font.GothamBold
	savePresetBtn.TextSize = 12
	savePresetBtn.ZIndex = 4
	savePresetBtn.Parent = pages[4]
	Instance.new("UICorner", savePresetBtn).CornerRadius = UDim.new(0, 6)
	savePresetBtn.MouseButton1Click:Connect(function()
		playClick()
		local pName = (presetNameBox.Text ~= "" and presetNameBox.Text) or ("Preset " .. tostring(#savedPresets + 1))
		table.insert(savedPresets, {
			name = pName,
			bot = botNameBox.Text,
			content = contentBox.Text,
			title = titleBox.Text,
			titleUrl = titleUrlBox.Text,
			desc = descBox.Text,
			color = colorBox.Text,
			author = authorBox.Text,
			f1Name = f1Name.Text,
			f1Val = f1Val.Text,
			f2Name = f2Name.Text,
			f2Val = f2Val.Text,
			footer = footerBox.Text,
		})
		presetNameBox.Text = ""
		rebuildPresetList()
	end)
	rebuildPresetList()

	-- TAB 5: TOOLS & PAYLOAD
	local function makeToolBtn(label, bgColor, cb)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, -6, 0, 34)
		b.BackgroundColor3 = bgColor
		b.Text = label
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 12
		b.ZIndex = 4
		b.Parent = pages[5]
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		b.MouseButton1Click:Connect(function()
			playClick()
			cb(b)
		end)
		return b
	end

	local function buildPayload()
		local _, hexInt = parseColor(colorBox.Text)
		local fields = {}
		local isInline = getInline()
		if f1Name.Text ~= "" and f1Val.Text ~= "" then
			table.insert(fields, {
				name = string.sub(f1Name.Text, 1, 256),
				value = string.sub(f1Val.Text, 1, 1024),
				inline = isInline,
			})
		end
		if f2Name.Text ~= "" and f2Val.Text ~= "" then
			table.insert(fields, {
				name = string.sub(f2Name.Text, 1, 256),
				value = string.sub(f2Val.Text, 1, 1024),
				inline = isInline,
			})
		end

		local gifLink = isDiscordMediaUrl(gifUrlBox.Text)
		local contentParts = {}
		if getEveryone() then
			table.insert(contentParts, "@everyone")
		end
		if contentBox.Text ~= "" then
			table.insert(contentParts, contentBox.Text)
		end
		if gifLink and not getGifMode() then
			table.insert(contentParts, gifLink)
		end
		local finalContent = (#contentParts > 0 and string.sub(table.concat(contentParts, " "), 1, 2000)) or nil

		local thumbUrl = isDiscordMediaUrl(thumbUrlBox.Text)
		local embedGifUrl = (gifLink and getGifMode()) and gifLink or nil
		local titleStr = titleBox.Text ~= "" and string.sub(titleBox.Text, 1, 256) or nil
		local descStr = descBox.Text ~= "" and string.sub(descBox.Text, 1, 4096) or nil

		return {
			username = (botNameBox.Text ~= "" and string.sub(botNameBox.Text, 1, 80)) or "DISCORD BOT",
			avatar_url = isDiscordMediaUrl(avatarUrlBox.Text),
			content = finalContent,
			embeds = {{
				author = (authorBox.Text ~= "" and { name = string.sub(authorBox.Text, 1, 256) }) or nil,
				title = titleStr,
				url = isDiscordMediaUrl(titleUrlBox.Text),
				description = descStr,
				color = hexInt,
				fields = (#fields > 0 and fields) or nil,
				thumbnail = thumbUrl and { url = thumbUrl } or nil,
				image = embedGifUrl and { url = embedGifUrl } or nil,
				footer = (footerBox.Text ~= "" and { text = string.sub(footerBox.Text, 1, 2048) }) or nil,
				timestamp = getTs() and os.date("!%Y-%m-%dT%H:%M:%SZ") or nil,
			}},
		}
	end

	makeToolBtn("Dry-Run / Fill Test Embed", Color3.fromRGB(46, 204, 113), function()
		titleBox.Text = "Webhook Test"
		descBox.Text = "Dry-run preview ready. Hit Send to queue delivery."
		colorBox.Text = "mint"
		f1Name.Text = "Profile"
		f1Val.Text = profiles[activeProfileIdx].name
	end)

	makeToolBtn("Copy Payload JSON", theme.InputBg, function(btn)
		if not setclipboard then
			return
		end
		setclipboard(HttpService:JSONEncode(buildPayload()))
		btn.Text = "JSON Copied!"
		task.wait(1.2)
		btn.Text = "Copy Payload JSON"
	end)

	makeToolBtn("Clear Form", Color3.fromRGB(70, 74, 88), function()
		contentBox.Text = ""
		titleBox.Text = ""
		titleUrlBox.Text = ""
		descBox.Text = ""
		authorBox.Text = ""
		f1Name.Text = ""
		f1Val.Text = ""
		f2Name.Text = ""
		f2Val.Text = ""
		footerBox.Text = ""
		avatarUrlBox.Text = ""
		thumbUrlBox.Text = ""
		gifUrlBox.Text = ""
		setEveryone(false)
		setTs(false)
	end)

	-- Bottom Send Bar + Status
	local statusLbl = Instance.new("TextLabel")
	statusLbl.Size = UDim2.new(1, -12, 0, 18)
	statusLbl.Position = UDim2.new(0, 6, 1, -68)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Text = "Ready"
	statusLbl.TextColor3 = theme.Muted
	statusLbl.Font = Enum.Font.Gotham
	statusLbl.TextSize = 10
	statusLbl.TextXAlignment = Enum.TextXAlignment.Left
	statusLbl.ZIndex = 4
	statusLbl.Parent = leftPanel
	statusTextRef = statusLbl

	local sendBtn = Instance.new("TextButton")
	sendBtn.Size = UDim2.new(1, -12, 0, 40)
	sendBtn.Position = UDim2.new(0, 6, 1, -46)
	sendBtn.BackgroundColor3 = theme.Accent
	sendBtn.Text = "Queue & Send to Discord"
	sendBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	sendBtn.Font = Enum.Font.GothamBold
	sendBtn.TextSize = 13
	sendBtn.ZIndex = 4
	sendBtn.Parent = leftPanel
	Instance.new("UICorner", sendBtn).CornerRadius = UDim.new(0, 6)

	-- RIGHT PANEL: 2D LIVE PREVIEW
	local previewTag = Instance.new("TextLabel")
	previewTag.Size = UDim2.new(1, -16, 0, 22)
	previewTag.Position = UDim2.new(0, 10, 0, 8)
	previewTag.BackgroundTransparency = 1
	previewTag.Text = "LIVE 2D PREVIEW"
	previewTag.TextColor3 = theme.Muted
	previewTag.Font = Enum.Font.GothamBold
	previewTag.TextSize = 11
	previewTag.TextXAlignment = Enum.TextXAlignment.Left
	previewTag.ZIndex = 3
	previewTag.Parent = rightPanel

	local avatar = Instance.new("ImageLabel")
	avatar.Size = UDim2.new(0, 34, 0, 34)
	avatar.Position = UDim2.new(0, 10, 0, 36)
	avatar.BackgroundColor3 = theme.Accent
	avatar.Image = ""
	avatar.ScaleType = Enum.ScaleType.Crop
	avatar.ZIndex = 3
	avatar.Parent = rightPanel
	Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)

	local avatarTxt = Instance.new("TextLabel")
	avatarTxt.Size = UDim2.new(1, 0, 1, 0)
	avatarTxt.BackgroundTransparency = 1
	avatarTxt.Text = "DB"
	avatarTxt.TextColor3 = Color3.fromRGB(255, 255, 255)
	avatarTxt.Font = Enum.Font.GothamBold
	avatarTxt.TextSize = 12
	avatarTxt.ZIndex = 4
	avatarTxt.Parent = avatar

	local previewBot = Instance.new("TextLabel")
	previewBot.Size = UDim2.new(0, 220, 0, 18)
	previewBot.Position = UDim2.new(0, 52, 0, 36)
	previewBot.BackgroundTransparency = 1
	previewBot.Text = "DISCORD BOT"
	previewBot.TextColor3 = Color3.fromRGB(255, 255, 255)
	previewBot.Font = Enum.Font.GothamBold
	previewBot.TextSize = 13
	previewBot.TextXAlignment = Enum.TextXAlignment.Left
	previewBot.ZIndex = 3
	previewBot.Parent = rightPanel

	local previewContent = Instance.new("TextLabel")
	previewContent.Size = UDim2.new(1, -64, 0, 28)
	previewContent.Position = UDim2.new(0, 52, 0, 56)
	previewContent.BackgroundTransparency = 1
	previewContent.Text = ""
	previewContent.TextColor3 = Color3.fromRGB(230, 232, 236)
	previewContent.Font = Enum.Font.Gotham
	previewContent.TextSize = 12
	previewContent.TextWrapped = true
	previewContent.TextXAlignment = Enum.TextXAlignment.Left
	previewContent.ZIndex = 3
	previewContent.Parent = rightPanel

	local embedCard = Instance.new("Frame")
	embedCard.Size = UDim2.new(1, -64, 0, 360)
	embedCard.Position = UDim2.new(0, 52, 0, 90)
	embedCard.BackgroundColor3 = theme.EmbedBg
	embedCard.BackgroundTransparency = 0.1
	embedCard.BorderSizePixel = 0
	embedCard.ZIndex = 3
	embedCard.Parent = rightPanel
	Instance.new("UICorner", embedCard).CornerRadius = UDim.new(0, 5)

	local accentStrip = Instance.new("Frame")
	accentStrip.Size = UDim2.new(0, 4, 1, 0)
	accentStrip.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	accentStrip.BorderSizePixel = 0
	accentStrip.ZIndex = 4
	accentStrip.Parent = embedCard

	local previewAuthor = Instance.new("TextLabel")
	previewAuthor.Size = UDim2.new(1, -86, 0, 16)
	previewAuthor.Position = UDim2.new(0, 12, 0, 8)
	previewAuthor.BackgroundTransparency = 1
	previewAuthor.Text = ""
	previewAuthor.TextColor3 = Color3.fromRGB(185, 192, 202)
	previewAuthor.Font = Enum.Font.GothamBold
	previewAuthor.TextSize = 11
	previewAuthor.TextXAlignment = Enum.TextXAlignment.Left
	previewAuthor.ZIndex = 4
	previewAuthor.Parent = embedCard

	local previewThumb = Instance.new("ImageLabel")
	previewThumb.Size = UDim2.new(0, 56, 0, 56)
	previewThumb.Position = UDim2.new(1, -68, 0, 10)
	previewThumb.BackgroundColor3 = theme.InputBg
	previewThumb.Image = ""
	previewThumb.Visible = false
	previewThumb.ScaleType = Enum.ScaleType.Crop
	previewThumb.ZIndex = 4
	previewThumb.Parent = embedCard
	Instance.new("UICorner", previewThumb).CornerRadius = UDim.new(0, 4)

	local previewTitle = Instance.new("TextLabel")
	previewTitle.Size = UDim2.new(1, -86, 0, 22)
	previewTitle.Position = UDim2.new(0, 12, 0, 24)
	previewTitle.BackgroundTransparency = 1
	previewTitle.Text = "Embed Title"
	previewTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	previewTitle.Font = Enum.Font.GothamBold
	previewTitle.TextSize = 14
	previewTitle.TextWrapped = true
	previewTitle.TextXAlignment = Enum.TextXAlignment.Left
	previewTitle.ZIndex = 4
	previewTitle.Parent = embedCard

	local previewDesc = Instance.new("TextLabel")
	previewDesc.Size = UDim2.new(1, -86, 0, 92)
	previewDesc.Position = UDim2.new(0, 12, 0, 48)
	previewDesc.BackgroundTransparency = 1
	previewDesc.Text = "Live 2D preview updates as you type."
	previewDesc.TextColor3 = Color3.fromRGB(218, 222, 228)
	previewDesc.Font = Enum.Font.Gotham
	previewDesc.TextSize = 12
	previewDesc.TextWrapped = true
	previewDesc.TextXAlignment = Enum.TextXAlignment.Left
	previewDesc.TextYAlignment = Enum.TextYAlignment.Top
	previewDesc.ZIndex = 4
	previewDesc.Parent = embedCard

	local previewFields = Instance.new("TextLabel")
	previewFields.Size = UDim2.new(1, -18, 0, 56)
	previewFields.Position = UDim2.new(0, 12, 0, 146)
	previewFields.BackgroundTransparency = 1
	previewFields.Text = ""
	previewFields.TextColor3 = Color3.fromRGB(200, 206, 216)
	previewFields.Font = Enum.Font.Gotham
	previewFields.TextSize = 11
	previewFields.TextWrapped = true
	previewFields.TextXAlignment = Enum.TextXAlignment.Left
	previewFields.TextYAlignment = Enum.TextYAlignment.Top
	previewFields.ZIndex = 4
	previewFields.Parent = embedCard

	local previewGifBox = Instance.new("Frame")
	previewGifBox.Size = UDim2.new(1, -24, 0, 96)
	previewGifBox.Position = UDim2.new(0, 12, 0, 208)
	previewGifBox.BackgroundColor3 = theme.InputBg
	previewGifBox.Visible = false
	previewGifBox.ZIndex = 4
	previewGifBox.Parent = embedCard
	Instance.new("UICorner", previewGifBox).CornerRadius = UDim.new(0, 4)

	local previewGifLabel = Instance.new("TextLabel")
	previewGifLabel.Size = UDim2.new(1, -12, 1, 0)
	previewGifLabel.Position = UDim2.new(0, 6, 0, 0)
	previewGifLabel.BackgroundTransparency = 1
	previewGifLabel.Text = ""
	previewGifLabel.TextColor3 = Color3.fromRGB(220, 235, 255)
	previewGifLabel.Font = Enum.Font.GothamBold
	previewGifLabel.TextSize = 11
	previewGifLabel.TextWrapped = true
	previewGifLabel.TextTruncate = Enum.TextTruncate.AtEnd
	previewGifLabel.ZIndex = 5
	previewGifLabel.Parent = previewGifBox

	local previewFooter = Instance.new("TextLabel")
	previewFooter.Size = UDim2.new(1, -18, 0, 18)
	previewFooter.Position = UDim2.new(0, 12, 1, -22)
	previewFooter.BackgroundTransparency = 1
	previewFooter.Text = ""
	previewFooter.Visible = false
	previewFooter.TextColor3 = Color3.fromRGB(148, 155, 164)
	previewFooter.Font = Enum.Font.Gotham
	previewFooter.TextSize = 10
	previewFooter.TextXAlignment = Enum.TextXAlignment.Left
	previewFooter.ZIndex = 4
	previewFooter.Parent = embedCard

	-- Resize Grip (mobile-friendly 28x28)
	local resizeGrip = Instance.new("TextButton")
	resizeGrip.Size = UDim2.new(0, 28, 0, 28)
	resizeGrip.Position = UDim2.new(1, -28, 1, -28)
	resizeGrip.BackgroundColor3 = theme.Accent
	resizeGrip.Text = "◢"
	resizeGrip.TextColor3 = Color3.fromRGB(255, 255, 255)
	resizeGrip.Font = Enum.Font.GothamBold
	resizeGrip.TextSize = 14
	resizeGrip.ZIndex = 10
	resizeGrip.Parent = main
	Instance.new("UICorner", resizeGrip).CornerRadius = UDim.new(0, 6)

	do
		local resizing, resizeStart, startSize = false, nil, nil
		resizeGrip.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				resizing = true
				resizeStart = input.Position
				startSize = main.Size
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local delta = input.Position - resizeStart
				main.Size = UDim2.new(0, math.clamp(startSize.X.Offset + delta.X, 580, 1240), 0, math.clamp(startSize.Y.Offset + delta.Y, 380, 840))
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				resizing = false
			end
		end)
	end

	-- Theme Switcher
	local function applyTheme(name)
		theme = THEMES[name]
		main.BackgroundColor3 = theme.WindowBg
		topBar.BackgroundColor3 = theme.PanelBg
		leftPanel.BackgroundColor3 = theme.PanelBg
		rightPanel.BackgroundColor3 = theme.PreviewBg
		embedCard.BackgroundColor3 = theme.EmbedBg
		previewGifBox.BackgroundColor3 = theme.InputBg
		sendBtn.BackgroundColor3 = theme.Accent
		inviteBtn.BackgroundColor3 = theme.Accent
		toggleBtn.BackgroundColor3 = theme.Accent
		avatar.BackgroundColor3 = theme.Accent
		resizeGrip.BackgroundColor3 = theme.Accent
		titleLabel.TextColor3 = theme.Text
		previewTag.TextColor3 = theme.Muted
		counterLbl.TextColor3 = theme.Muted
		mediaStatus.TextColor3 = theme.Muted
		statusLbl.TextColor3 = theme.Muted
		themeBtn.BackgroundColor3 = theme.InputBg
		themeBtn.TextColor3 = theme.Text
		themeBtn.Text = "Theme: " .. name:match("%S+$")
		profileSwitchBtn.BackgroundColor3 = theme.InputBg
		profileSwitchBtn.TextColor3 = theme.Text
		opacityBtn.BackgroundColor3 = theme.InputBg
		opacityBtn.TextColor3 = theme.Text
		for _, box in ipairs(allInputs) do
			if box ~= urlBox or not isLocked then
				box.BackgroundColor3 = theme.InputBg
				box.TextColor3 = theme.Text
				box.PlaceholderColor3 = theme.Muted
			end
		end
		switchTab(activeTab)
	end

	themeBtn.MouseButton1Click:Connect(function()
		playClick()
		themeIdx = (themeIdx % #themeOrder) + 1
		applyTheme(themeOrder[themeIdx])
	end)

	-- Live Preview Sync
	local function syncPreview()
		local bName = (botNameBox.Text ~= "" and botNameBox.Text) or "DISCORD BOT"
		previewBot.Text = bName
		avatarTxt.Text = string.upper(string.sub(bName, 1, 2))

		counterLbl.Text = string.format("Title: %d/256 | Desc: %d/4096", #titleBox.Text, #descBox.Text)

		local avPreview = isRobloxPreviewImage(avatarUrlBox.Text)
		avatar.Image = avPreview or ""
		avatarTxt.Visible = (avPreview == nil)

		local bgPreview = isRobloxPreviewImage(bgUrlBox.Text)
		mainBgImage.Image = bgPreview or ""
		previewBgImage.Image = bgPreview or ""

		local thumbLink = isDiscordMediaUrl(thumbUrlBox.Text)
		previewThumb.Image = thumbLink or ""
		previewThumb.Visible = (thumbLink ~= nil)

		local gifLink = isDiscordMediaUrl(gifUrlBox.Text)
		if gifLink then
			previewGifBox.Visible = true
			local tag = isGifUrl(gifLink) and "[GIF] " or "[MEDIA] "
			local modeTxt = getGifMode() and "Embed Image" or "Message Content"
			previewGifLabel.Text = tag .. modeTxt .. "\n" .. gifLink
		else
			previewGifBox.Visible = false
			previewGifLabel.Text = ""
		end

		local c3 = parseColor(colorBox.Text)
		liveColorBox2D.BackgroundColor3 = c3
		accentStrip.BackgroundColor3 = c3
		if not syncingRgb then
			syncingRgb = true
			rBox.Text = tostring(math.floor(c3.R * 255 + 0.5))
			gBox.Text = tostring(math.floor(c3.G * 255 + 0.5))
			bBox.Text = tostring(math.floor(c3.B * 255 + 0.5))
			syncingRgb = false
		end

		local contentParts = {}
		if getEveryone() then
			table.insert(contentParts, "@everyone")
		end
		if contentBox.Text ~= "" then
			table.insert(contentParts, contentBox.Text)
		end
		if gifLink and not getGifMode() then
			table.insert(contentParts, gifLink)
		end
		local combinedContent = table.concat(contentParts, " ")
		previewContent.Text = combinedContent
		embedCard.Position = (combinedContent ~= "") and UDim2.new(0, 52, 0, 90) or UDim2.new(0, 52, 0, 66)

		previewAuthor.Text = authorBox.Text
		previewTitle.Text = (titleBox.Text ~= "" and titleBox.Text) or "Embed Title"
		previewDesc.Text = (descBox.Text ~= "" and descBox.Text) or "Live 2D preview updates as you type."

		local fieldLines = {}
		if f1Name.Text ~= "" or f1Val.Text ~= "" then
			table.insert(fieldLines, f1Name.Text .. ": " .. f1Val.Text)
		end
		if f2Name.Text ~= "" or f2Val.Text ~= "" then
			table.insert(fieldLines, f2Name.Text .. ": " .. f2Val.Text)
		end
		previewFields.Text = table.concat(fieldLines, "\n")

		if footerBox.Text ~= "" then
			previewFooter.Text = footerBox.Text
			previewFooter.Visible = true
		else
			previewFooter.Text = ""
			previewFooter.Visible = false
		end

		local badLinks = {}
		if trimUrl(titleUrlBox.Text) and not isDiscordMediaUrl(titleUrlBox.Text) then table.insert(badLinks, "Title URL") end
		if trimUrl(gifUrlBox.Text) and not gifLink then table.insert(badLinks, "GIF") end
		if trimUrl(avatarUrlBox.Text) and not isDiscordMediaUrl(avatarUrlBox.Text) then table.insert(badLinks, "Avatar") end
		if trimUrl(thumbUrlBox.Text) and not thumbLink then table.insert(badLinks, "Thumb") end
		if #badLinks > 0 then
			mediaStatus.Text = "Check https:// on: " .. table.concat(badLinks, ", ")
			mediaStatus.TextColor3 = Color3.fromRGB(237, 66, 69)
		else
			mediaStatus.Text = gifLink and "GIF link ready." or "GIF & media links ready."
			mediaStatus.TextColor3 = theme.Muted
		end
	end

	for _, box in ipairs(allInputs) do
		box:GetPropertyChangedSignal("Text"):Connect(syncPreview)
	end
	everyoneBtn.MouseButton1Click:Connect(syncPreview)
	gifModeBtn.MouseButton1Click:Connect(syncPreview)
	syncPreview()

	-- Invite Copy
	inviteBtn.MouseButton1Click:Connect(function()
		playClick()
		if setclipboard then
			setclipboard(COMMUNITY_INVITE)
			inviteBtn.Text = "Copied!"
			task.wait(1.2)
			inviteBtn.Text = "Copy Discord"
		end
	end)

	-- Queue Processor with HTTP 429 Retry
	local function updateQueueBadge()
		queueBadge.Text = "Queue: " .. tostring(#sendQueue)
	end

	local function startQueueWorker()
		if queueWorkerRunning then
			return
		end
		queueWorkerRunning = true
		task.spawn(function()
			while #sendQueue > 0 do
				updateQueueBadge()
				local item = table.remove(sendQueue, 1)
				local attempts = 0
				local delivered = false
				local lastCodeText = "Error"

				while attempts <= MAX_429_RETRIES do
					attempts += 1
					statusTextRef.Text = string.format("Sending (%s, try %d)...", item.profileName, attempts)
					local ok, code, codeText, headers = requestRawPost(item.url, item.body)
					lastCodeText = codeText
					if ok then
						delivered = true
						break
					elseif code == 429 then
						local waitSec = parseRetryAfter(headers)
						statusTextRef.Text = string.format("Rate limited (429), retrying in %.1fs...", waitSec)
						task.wait(waitSec)
					else
						break
					end
				end

				statusTextRef.Text = delivered and ("Delivered (" .. lastCodeText .. ")") or ("Failed (" .. lastCodeText .. ")")
				updateQueueBadge()
				task.wait(SEND_COOLDOWN)
			end
			queueWorkerRunning = false
			updateQueueBadge()
		end)
	end

	sendBtn.MouseButton1Click:Connect(function()
		playClick()
		local profile = profiles[activeProfileIdx]
		local targetUrl = isLocked and profile.url or urlBox.Text
		if not targetUrl or targetUrl == "" or targetUrl:find("YOUR_WEBHOOK_ID") then
			statusTextRef.Text = "Set a valid webhook URL for " .. profile.name
			return
		end

		table.insert(sendQueue, {
			profileName = profile.name,
			url = targetUrl,
			body = HttpService:JSONEncode(buildPayload()),
		})
		updateQueueBadge()
		statusTextRef.Text = "Queued for " .. profile.name
		startQueueWorker()
	end)
end

buildDiscordBotUI()
