-- DISCORD BOT - Resizable Webhook Builder + 2D Color Picker + Toggle + Media/GIF Support
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- Paste your webhook URL locally before executing
local DEFAULT_WEBHOOK_URL = "https://discord.com/api/webhooks/1586719158429687939/U-k2uCgfmbkVZvM2GpyXi0Ef0xEKNwlXHBfWJIK5-_xNgvAF2-FLz24-J81ClUFswEBf"
local LOCK_WEBHOOK_URL = true
local COMMUNITY_INVITE = "https://discord.gg/QxRKp9wNeE"
local SEND_COOLDOWN = 3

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
	red = "ED4245",
	green = "57F287",
	blue = "5865F2",
	yellow = "FEE75C",
	orange = "E67E22",
	purple = "9B59B6",
	pink = "EB459E",
	cyan = "00D4FF",
	white = "FFFFFF",
}

local SWATCH_HEXES = { "5865F2", "57F287", "FEE75C", "ED4245", "EB459E", "00D4FF", "E67E22", "9B59B6" }

local function sanitizeUrl(url)
	local trimmed = (url or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if trimmed == "" then
		return nil
	end
	if trimmed:match("^rbxassetid://%d+$") or trimmed:match("^https?://") then
		return trimmed
	end
	return nil
end

local function parseFrameList(text)
	local frames = {}
	for token in (text or ""):gmatch("[^,%s]+") do
		if token:match("^rbxassetid://%d+$") or token:match("^%d+$") then
			table.insert(frames, token:match("^%d+$") and ("rbxassetid://" .. token) or token)
		end
	end
	return frames
end

local function parseColor(inputStr)
	local cleaned = string.lower((inputStr or ""):gsub("#", ""):gsub("%s+", ""))
	if COLOR_NAMES[cleaned] then
		cleaned = COLOR_NAMES[cleaned]
	end
	if #cleaned == 6 and tonumber(cleaned, 16) then
		return Color3.fromHex(cleaned), tonumber(cleaned, 16)
	end
	return Color3.fromRGB(88, 101, 242), 0x5865F2
end

local function color3ToHex(c)
	local r = math.clamp(math.floor(c.R * 255 + 0.5), 0, 255)
	local g = math.clamp(math.floor(c.G * 255 + 0.5), 0, 255)
	local b = math.clamp(math.floor(c.B * 255 + 0.5), 0, 255)
	return string.format("%02X%02X%02X", r, g, b)
end

local function sendHttpPost(url, jsonBody)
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
			return false, tostring(res)
		end
		local code = (type(res) == "table" and (res.StatusCode or res.status_code)) or 0
		return (code >= 200 and code < 300), code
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
			return false, tostring(res)
		end
		return res.Success, res.StatusCode
	else
		return false, "Executor or ServerScript required"
	end
end

local function makeDraggable(handle, target)
	local dragging, dragStart, startPos = false, nil, nil
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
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

	local themeOrder = { "Discord Dark", "Midnight Neon", "Glass Slate" }
	local themeIdx = 1
	local theme = THEMES[themeOrder[themeIdx]]

	-- Floating Toggle Button
	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "ToggleButton"
	toggleBtn.Size = UDim2.new(0, 132, 0, 34)
	toggleBtn.Position = UDim2.new(0, 16, 0.5, -17)
	toggleBtn.BackgroundColor3 = theme.Accent
	toggleBtn.Text = "DISCORD BOT"
	toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	toggleBtn.Font = Enum.Font.GothamBlack
	toggleBtn.TextSize = 12
	toggleBtn.ZIndex = 20
	toggleBtn.Parent = gui
	Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 8)
	makeDraggable(toggleBtn, toggleBtn)

	-- Main Window
	local main = Instance.new("Frame")
	main.Name = "MainWindow"
	main.Size = UDim2.new(0, 800, 0, 480)
	main.Position = UDim2.new(0.5, -400, 0.5, -240)
	main.BackgroundColor3 = theme.WindowBg
	main.BorderSizePixel = 0
	main.Active = true
	main.ClipsDescendants = true
	main.ZIndex = 2
	main.Parent = gui
	Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

	local mainBgImage = Instance.new("ImageLabel")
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

	toggleBtn.MouseButton1Click:Connect(function()
		main.Visible = not main.Visible
	end)

	-- Top Bar
	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, 0, 0, 40)
	topBar.BackgroundColor3 = theme.PanelBg
	topBar.BackgroundTransparency = 0.1
	topBar.BorderSizePixel = 0
	topBar.ZIndex = 3
	topBar.Parent = main
	Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)
	makeDraggable(topBar, main)

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(0, 190, 1, 0)
	titleLabel.Position = UDim2.new(0, 14, 0, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = "DISCORD BOT"
	titleLabel.TextColor3 = theme.Text
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.TextSize = 15
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Parent = topBar

	local themeBtn = Instance.new("TextButton")
	themeBtn.Size = UDim2.new(0, 114, 0, 26)
	themeBtn.Position = UDim2.new(1, -288, 0.5, -13)
	themeBtn.BackgroundColor3 = theme.InputBg
	themeBtn.Text = "Theme: Dark"
	themeBtn.TextColor3 = theme.Text
	themeBtn.Font = Enum.Font.GothamBold
	themeBtn.TextSize = 11
	themeBtn.Parent = topBar
	Instance.new("UICorner", themeBtn).CornerRadius = UDim.new(0, 6)

	local inviteBtn = Instance.new("TextButton")
	inviteBtn.Size = UDim2.new(0, 96, 0, 26)
	inviteBtn.Position = UDim2.new(1, -168, 0.5, -13)
	inviteBtn.BackgroundColor3 = theme.Accent
	inviteBtn.Text = "Copy Discord"
	inviteBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	inviteBtn.Font = Enum.Font.GothamBold
	inviteBtn.TextSize = 11
	inviteBtn.Parent = topBar
	Instance.new("UICorner", inviteBtn).CornerRadius = UDim.new(0, 6)

	local hideBtn = Instance.new("TextButton")
	hideBtn.Size = UDim2.new(0, 28, 0, 26)
	hideBtn.Position = UDim2.new(1, -66, 0.5, -13)
	hideBtn.BackgroundColor3 = Color3.fromRGB(60, 63, 75)
	hideBtn.Text = "-"
	hideBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
	hideBtn.Font = Enum.Font.GothamBold
	hideBtn.TextSize = 16
	hideBtn.Parent = topBar
	Instance.new("UICorner", hideBtn).CornerRadius = UDim.new(0, 6)
	hideBtn.MouseButton1Click:Connect(function()
		main.Visible = false
	end)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 28, 0, 26)
	closeBtn.Position = UDim2.new(1, -34, 0.5, -13)
	closeBtn.BackgroundColor3 = Color3.fromRGB(160, 55, 65)
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 12
	closeBtn.Parent = topBar
	Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)
	closeBtn.MouseButton1Click:Connect(function()
		gui:Destroy()
	end)

	-- Split Panels
	local leftPanel = Instance.new("Frame")
	leftPanel.Size = UDim2.new(0.5, -14, 1, -56)
	leftPanel.Position = UDim2.new(0, 10, 0, 48)
	leftPanel.BackgroundColor3 = theme.PanelBg
	leftPanel.BackgroundTransparency = 0.14
	leftPanel.BorderSizePixel = 0
	leftPanel.ZIndex = 2
	leftPanel.Parent = main
	Instance.new("UICorner", leftPanel).CornerRadius = UDim.new(0, 8)

	local rightPanel = Instance.new("ScrollingFrame")
	rightPanel.Size = UDim2.new(0.5, -14, 1, -56)
	rightPanel.Position = UDim2.new(0.5, 4, 0, 48)
	rightPanel.BackgroundColor3 = theme.PreviewBg
	rightPanel.BackgroundTransparency = 0.18
	rightPanel.BorderSizePixel = 0
	rightPanel.ScrollBarThickness = 4
	rightPanel.CanvasSize = UDim2.new(0, 0, 0, 660)
	rightPanel.ZIndex = 2
	rightPanel.Parent = main
	Instance.new("UICorner", rightPanel).CornerRadius = UDim.new(0, 8)

	local previewBgImage = Instance.new("ImageLabel")
	previewBgImage.Size = UDim2.new(1, 0, 1, 0)
	previewBgImage.BackgroundTransparency = 1
	previewBgImage.Image = ""
	previewBgImage.ImageTransparency = 0.65
	previewBgImage.ScaleType = Enum.ScaleType.Crop
	previewBgImage.ZIndex = 1
	previewBgImage.Parent = rightPanel
	Instance.new("UICorner", previewBgImage).CornerRadius = UDim.new(0, 8)

	-- Tabs (5 tabs)
	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, -12, 0, 28)
	tabBar.Position = UDim2.new(0, 6, 0, 6)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 3
	tabBar.Parent = leftPanel

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 4)
	tabLayout.Parent = tabBar

	local tabNames = { "Builder", "Color", "Links/GIF", "Fields", "Logs" }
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
		page.Size = UDim2.new(1, -12, 1, -90)
		page.Position = UDim2.new(0, 6, 0, 40)
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.ScrollBarThickness = 4
		page.CanvasSize = UDim2.new(0, 0, 0, 440)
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
		box.Size = UDim2.new(1, -6, 0, height or 30)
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
		btn.Size = UDim2.new(1, -6, 0, 28)
		btn.BackgroundColor3 = state and theme.Accent or theme.InputBg
		btn.Text = labelText .. ": " .. (state and "ON" or "OFF")
		btn.TextColor3 = theme.Text
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.ZIndex = 4
		btn.Parent = parentFrame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
		local function setState(v)
			state = v
			btn.Text = labelText .. ": " .. (state and "ON" or "OFF")
			btn.BackgroundColor3 = state and theme.Accent or theme.InputBg
		end
		return btn, function()
			return state
		end, setState
	end

	-- TAB 1: BUILDER
	local urlBox = makeInput(pages[1], "Webhook URL", 30, LOCK_WEBHOOK_URL and "Hook Connected (Locked)" or DEFAULT_WEBHOOK_URL)
	if LOCK_WEBHOOK_URL then
		urlBox.TextEditable = false
		urlBox.TextColor3 = Color3.fromRGB(87, 242, 135)
	end
	local botNameBox = makeInput(pages[1], "Bot Username", 30, "DISCORD BOT")
	local contentBox = makeInput(pages[1], "Message Content (optional)", 30, "")
	local titleBox = makeInput(pages[1], "Embed Title", 30, "")
	local descBox = makeInput(pages[1], "Embed Description...", 72, "")
	descBox.TextWrapped = true
	descBox.TextYAlignment = Enum.TextYAlignment.Top
	local counterLbl = Instance.new("TextLabel")
	counterLbl.Size = UDim2.new(1, -6, 0, 16)
	counterLbl.BackgroundTransparency = 1
	counterLbl.Text = "Desc: 0 / 4096"
	counterLbl.TextColor3 = theme.Muted
	counterLbl.Font = Enum.Font.Gotham
	counterLbl.TextSize = 10
	counterLbl.TextXAlignment = Enum.TextXAlignment.Right
	counterLbl.ZIndex = 4
	counterLbl.Parent = pages[1]

	-- TAB 2: 2D COLOR PICKER
	local hue, sat, val = 0.64, 0.64, 0.95
	local colorBox = makeInput(pages[2], "Hex or Name (e.g. 5865F2, red)", 30, "5865F2")

	local svSquare = Instance.new("ImageButton")
	svSquare.Size = UDim2.new(1, -6, 0, 128)
	svSquare.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
	svSquare.Text = ""
	svSquare.ZIndex = 4
	svSquare.Parent = pages[2]
	Instance.new("UICorner", svSquare).CornerRadius = UDim.new(0, 6)

	local satGrad = Instance.new("UIGradient")
	satGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(1, 1, 1))
	satGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	satGrad.Parent = svSquare

	local valOverlay = Instance.new("Frame")
	valOverlay.Size = UDim2.new(1, 0, 1, 0)
	valOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
	valOverlay.BorderSizePixel = 0
	valOverlay.ZIndex = 5
	valOverlay.Parent = svSquare
	Instance.new("UICorner", valOverlay).CornerRadius = UDim.new(0, 6)
	local valGrad = Instance.new("UIGradient")
	valGrad.Rotation = 90
	valGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	valGrad.Parent = valOverlay

	local svCursor = Instance.new("Frame")
	svCursor.Size = UDim2.new(0, 12, 0, 12)
	svCursor.AnchorPoint = Vector2.new(0.5, 0.5)
	svCursor.Position = UDim2.new(sat, 0, 1 - val, 0)
	svCursor.BackgroundColor3 = Color3.new(1, 1, 1)
	svCursor.ZIndex = 6
	svCursor.Parent = svSquare
	Instance.new("UICorner", svCursor).CornerRadius = UDim.new(1, 0)
	local svStroke = Instance.new("UIStroke")
	svStroke.Color = Color3.new(0, 0, 0)
	svStroke.Thickness = 2
	svStroke.Parent = svCursor

	local hueBar = Instance.new("ImageButton")
	hueBar.Size = UDim2.new(1, -6, 0, 20)
	hueBar.BackgroundColor3 = Color3.new(1, 1, 1)
	hueBar.Text = ""
	hueBar.ZIndex = 4
	hueBar.Parent = pages[2]
	Instance.new("UICorner", hueBar).CornerRadius = UDim.new(0, 6)
	local hueGrad = Instance.new("UIGradient")
	hueGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)),
		ColorSequenceKeypoint.new(0.17, Color3.fromHSV(0.17, 1, 1)),
		ColorSequenceKeypoint.new(0.33, Color3.fromHSV(0.33, 1, 1)),
		ColorSequenceKeypoint.new(0.5, Color3.fromHSV(0.5, 1, 1)),
		ColorSequenceKeypoint.new(0.67, Color3.fromHSV(0.67, 1, 1)),
		ColorSequenceKeypoint.new(0.83, Color3.fromHSV(0.83, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)),
	})
	hueGrad.Parent = hueBar

	local liveColorPreview = Instance.new("Frame")
	liveColorPreview.Size = UDim2.new(1, -6, 0, 28)
	liveColorPreview.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	liveColorPreview.ZIndex = 4
	liveColorPreview.Parent = pages[2]
	Instance.new("UICorner", liveColorPreview).CornerRadius = UDim.new(0, 6)

	local swatchRow = Instance.new("Frame")
	swatchRow.Size = UDim2.new(1, -6, 0, 24)
	swatchRow.BackgroundTransparency = 1
	swatchRow.ZIndex = 4
	swatchRow.Parent = pages[2]
	local swLayout = Instance.new("UIListLayout")
	swLayout.FillDirection = Enum.FillDirection.Horizontal
	swLayout.Padding = UDim.new(0, 5)
	swLayout.Parent = swatchRow
	for _, hex in ipairs(SWATCH_HEXES) do
		local sw = Instance.new("TextButton")
		sw.Size = UDim2.new(0, 26, 0, 24)
		sw.BackgroundColor3 = Color3.fromHex(hex)
		sw.Text = ""
		sw.ZIndex = 4
		sw.Parent = swatchRow
		Instance.new("UICorner", sw).CornerRadius = UDim.new(0, 5)
		sw.MouseButton1Click:Connect(function()
			colorBox.Text = hex
		end)
	end

	-- TAB 3: LINKS & GIF ANIMATION
	local titleUrlBox = makeInput(pages[3], "Title Link URL (https://...)", 30, "")
	local authorUrlBox = makeInput(pages[3], "Author Link URL (https://...)", 30, "")
	local avatarUrlBox = makeInput(pages[3], "Avatar Image / GIF URL (optional)", 30, "")
	local gifFramesBox = makeInput(pages[3], "Icon GIF Frames (rbxassetid://1,2,3)", 30, "")
	local bgUrlBox = makeInput(pages[3], "2D BG Image / rbxassetid://", 30, "")
	local thumbBox = makeInput(pages[3], "Thumbnail URL (optional)", 30, "")
	local imageBox = makeInput(pages[3], "Banner Image URL (optional)", 30, "")

	local animIconBtn, getAnimIcon, setAnimIcon = makeToggle(pages[3], "Animate Icon Badge", true)
	animIconBtn.MouseButton1Click:Connect(function()
		setAnimIcon(not getAnimIcon())
	end)

	-- TAB 4: FIELDS & MENTIONS
	local authorBox = makeInput(pages[4], "Author Name (optional)", 30, "")
	local f1Name = makeInput(pages[4], "Field 1 Name", 30, "")
	local f1Val = makeInput(pages[4], "Field 1 Value", 30, "")
	local f2Name = makeInput(pages[4], "Field 2 Name", 30, "")
	local f2Val = makeInput(pages[4], "Field 2 Value", 30, "")
	local mentionIdBox = makeInput(pages[4], "Role/User ID Ping (optional)", 30, "")
	local footerBox = makeInput(pages[4], "Custom Footer (blank = hidden)", 30, "")

	local inlineBtn, getInline, setInline = makeToggle(pages[4], "Fields Inline", true)
	inlineBtn.MouseButton1Click:Connect(function()
		setInline(not getInline())
	end)
	local tsBtn, getTs, setTs = makeToggle(pages[4], "Include Timestamp", false)
	tsBtn.MouseButton1Click:Connect(function()
		setTs(not getTs())
	end)
	local everyoneBtn, getEveryone, setEveryone = makeToggle(pages[4], "Ping @everyone", false)
	everyoneBtn.MouseButton1Click:Connect(function()
		setEveryone(not getEveryone())
	end)

	-- TAB 5: LOGS & ACTIONS
	local copyJsonBtn = Instance.new("TextButton")
	copyJsonBtn.Size = UDim2.new(1, -6, 0, 30)
	copyJsonBtn.BackgroundColor3 = theme.InputBg
	copyJsonBtn.Text = "Copy Payload JSON"
	copyJsonBtn.TextColor3 = theme.Text
	copyJsonBtn.Font = Enum.Font.GothamBold
	copyJsonBtn.TextSize = 11
	copyJsonBtn.ZIndex = 4
	copyJsonBtn.Parent = pages[5]
	Instance.new("UICorner", copyJsonBtn).CornerRadius = UDim.new(0, 6)

	local clearBtn = Instance.new("TextButton")
	clearBtn.Size = UDim2.new(1, -6, 0, 30)
	clearBtn.BackgroundColor3 = Color3.fromRGB(70, 74, 88)
	clearBtn.Text = "Clear Form"
	clearBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	clearBtn.Font = Enum.Font.GothamBold
	clearBtn.TextSize = 11
	clearBtn.ZIndex = 4
	clearBtn.Parent = pages[5]
	Instance.new("UICorner", clearBtn).CornerRadius = UDim.new(0, 6)

	local logBox = Instance.new("TextLabel")
	logBox.Size = UDim2.new(1, -6, 0, 180)
	logBox.BackgroundColor3 = theme.InputBg
	logBox.Text = "Logs will appear here..."
	logBox.TextColor3 = theme.Muted
	logBox.Font = Enum.Font.Code
	logBox.TextSize = 11
	logBox.TextWrapped = true
	logBox.TextXAlignment = Enum.TextXAlignment.Left
	logBox.TextYAlignment = Enum.TextYAlignment.Top
	logBox.ZIndex = 4
	logBox.Parent = pages[5]
	Instance.new("UICorner", logBox).CornerRadius = UDim.new(0, 6)
	local logPad = Instance.new("UIPadding", logBox)
	logPad.PaddingLeft = UDim.new(0, 8)
	logPad.PaddingTop = UDim.new(0, 6)

	local logs = {}
	local function pushLog(msg)
		table.insert(logs, 1, os.date("%H:%M:%S") .. " " .. msg)
		if #logs > 8 then
			table.remove(logs)
		end
		logBox.Text = table.concat(logs, "\n")
	end

	-- Send Button
	local sendBtn = Instance.new("TextButton")
	sendBtn.Size = UDim2.new(1, -12, 0, 38)
	sendBtn.Position = UDim2.new(0, 6, 1, -44)
	sendBtn.BackgroundColor3 = theme.Accent
	sendBtn.Text = "Send to Discord Server"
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
	avatar.Size = UDim2.new(0, 36, 0, 36)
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
	previewBot.Position = UDim2.new(0, 54, 0, 36)
	previewBot.BackgroundTransparency = 1
	previewBot.Text = "DISCORD BOT"
	previewBot.TextColor3 = Color3.fromRGB(255, 255, 255)
	previewBot.Font = Enum.Font.GothamBold
	previewBot.TextSize = 13
	previewBot.TextXAlignment = Enum.TextXAlignment.Left
	previewBot.ZIndex = 3
	previewBot.Parent = rightPanel

	local previewContent = Instance.new("TextLabel")
	previewContent.Size = UDim2.new(1, -66, 0, 24)
	previewContent.Position = UDim2.new(0, 54, 0, 56)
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
	embedCard.Size = UDim2.new(1, -66, 0, 310)
	embedCard.Position = UDim2.new(0, 54, 0, 86)
	embedCard.BackgroundColor3 = theme.EmbedBg
	embedCard.BackgroundTransparency = 0.08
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
	previewAuthor.Size = UDim2.new(1, -18, 0, 16)
	previewAuthor.Position = UDim2.new(0, 12, 0, 8)
	previewAuthor.BackgroundTransparency = 1
	previewAuthor.Text = ""
	previewAuthor.TextColor3 = Color3.fromRGB(185, 192, 202)
	previewAuthor.Font = Enum.Font.GothamBold
	previewAuthor.TextSize = 11
	previewAuthor.TextXAlignment = Enum.TextXAlignment.Left
	previewAuthor.ZIndex = 4
	previewAuthor.Parent = embedCard

	local previewTitle = Instance.new("TextLabel")
	previewTitle.Size = UDim2.new(1, -18, 0, 22)
	previewTitle.Position = UDim2.new(0, 12, 0, 24)
	previewTitle.BackgroundTransparency = 1
	previewTitle.Text = "Embed Title"
	previewTitle.TextColor3 = Color3.fromRGB(0, 168, 252)
	previewTitle.Font = Enum.Font.GothamBold
	previewTitle.TextSize = 14
	previewTitle.TextWrapped = true
	previewTitle.TextXAlignment = Enum.TextXAlignment.Left
	previewTitle.ZIndex = 4
	previewTitle.Parent = embedCard

	local previewLinkBadge = Instance.new("TextLabel")
	previewLinkBadge.Size = UDim2.new(1, -18, 0, 16)
	previewLinkBadge.Position = UDim2.new(0, 12, 0, 46)
	previewLinkBadge.BackgroundTransparency = 1
	previewLinkBadge.Text = ""
	previewLinkBadge.TextColor3 = Color3.fromRGB(125, 205, 255)
	previewLinkBadge.Font = Enum.Font.Code
	previewLinkBadge.TextSize = 10
	previewLinkBadge.TextXAlignment = Enum.TextXAlignment.Left
	previewLinkBadge.ZIndex = 4
	previewLinkBadge.Parent = embedCard

	local previewDesc = Instance.new("TextLabel")
	previewDesc.Size = UDim2.new(1, -18, 0, 110)
	previewDesc.Position = UDim2.new(0, 12, 0, 66)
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
	previewFields.Size = UDim2.new(1, -18, 0, 72)
	previewFields.Position = UDim2.new(0, 12, 0, 182)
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

	-- Resize Grip
	local resizeGrip = Instance.new("TextButton")
	resizeGrip.Size = UDim2.new(0, 22, 0, 22)
	resizeGrip.Position = UDim2.new(1, -22, 1, -22)
	resizeGrip.BackgroundColor3 = theme.Accent
	resizeGrip.Text = "◢"
	resizeGrip.TextColor3 = Color3.fromRGB(255, 255, 255)
	resizeGrip.Font = Enum.Font.GothamBold
	resizeGrip.TextSize = 13
	resizeGrip.ZIndex = 12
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
				main.Size = UDim2.new(0, math.clamp(startSize.X.Offset + delta.X, 560, 1220), 0, math.clamp(startSize.Y.Offset + delta.Y, 360, 820))
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				resizing = false
			end
		end)
	end

	-- Color Picker Dragging
	local syncingColor = false
	local function applyHSVToColorBox()
		syncingColor = true
		local c = Color3.fromHSV(hue, sat, val)
		colorBox.Text = color3ToHex(c)
		svSquare.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		svCursor.Position = UDim2.new(sat, 0, 1 - val, 0)
		liveColorPreview.BackgroundColor3 = c
		accentStrip.BackgroundColor3 = c
		syncingColor = false
	end

	do
		local draggingSV, draggingHue = false, false
		svSquare.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				draggingSV = true
				sat = math.clamp((input.Position.X - svSquare.AbsolutePosition.X) / math.max(svSquare.AbsoluteSize.X, 1), 0, 1)
				val = 1 - math.clamp((input.Position.Y - svSquare.AbsolutePosition.Y) / math.max(svSquare.AbsoluteSize.Y, 1), 0, 1)
				applyHSVToColorBox()
			end
		end)
		hueBar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				draggingHue = true
				hue = math.clamp((input.Position.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
				applyHSVToColorBox()
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
				if draggingSV then
					sat = math.clamp((input.Position.X - svSquare.AbsolutePosition.X) / math.max(svSquare.AbsoluteSize.X, 1), 0, 1)
					val = 1 - math.clamp((input.Position.Y - svSquare.AbsolutePosition.Y) / math.max(svSquare.AbsoluteSize.Y, 1), 0, 1)
					applyHSVToColorBox()
				elseif draggingHue then
					hue = math.clamp((input.Position.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
					applyHSVToColorBox()
				end
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				draggingSV = false
				draggingHue = false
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
		sendBtn.BackgroundColor3 = theme.Accent
		inviteBtn.BackgroundColor3 = theme.Accent
		toggleBtn.BackgroundColor3 = theme.Accent
		resizeGrip.BackgroundColor3 = theme.Accent
		titleLabel.TextColor3 = theme.Text
		previewTag.TextColor3 = theme.Muted
		themeBtn.BackgroundColor3 = theme.InputBg
		themeBtn.TextColor3 = theme.Text
		themeBtn.Text = "Theme: " .. name:match("%S+$")
		for _, box in ipairs(allInputs) do
			if box ~= urlBox or not LOCK_WEBHOOK_URL then
				box.BackgroundColor3 = theme.InputBg
				box.TextColor3 = theme.Text
				box.PlaceholderColor3 = theme.Muted
			end
		end
		switchTab(activeTab)
	end
	themeBtn.MouseButton1Click:Connect(function()
		themeIdx = (themeIdx % #themeOrder) + 1
		applyTheme(themeOrder[themeIdx])
	end)

	-- Build Mentions Helper
	local function buildContentPrefix()
		local parts = {}
		if getEveryone() then
			table.insert(parts, "@everyone")
		end
		local idClean = (mentionIdBox.Text or ""):gsub("%D", "")
		if idClean ~= "" then
			table.insert(parts, "<@" .. idClean .. ">")
		end
		return (#parts > 0) and (table.concat(parts, " ") .. " ") or ""
	end

	-- Live Preview Sync
	local gifFrames = {}
	local function syncPreview()
		local bName = (botNameBox.Text ~= "" and botNameBox.Text) or "DISCORD BOT"
		previewBot.Text = bName
		avatarTxt.Text = string.upper(string.sub(bName, 1, 2))

		gifFrames = parseFrameList(gifFramesBox.Text)
		local avUrl = sanitizeUrl(avatarUrlBox.Text)
		if #gifFrames == 0 then
			avatar.Image = avUrl or ""
			avatarTxt.Visible = (avUrl == nil)
		else
			avatarTxt.Visible = false
		end

		local bgUrl = sanitizeUrl(bgUrlBox.Text)
		mainBgImage.Image = bgUrl or ""
		previewBgImage.Image = bgUrl or ""

		local c3 = parseColor(colorBox.Text)
		if not syncingColor then
			hue, sat, val = Color3.toHSV(c3)
			svSquare.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
			svCursor.Position = UDim2.new(sat, 0, 1 - val, 0)
		end
		liveColorPreview.BackgroundColor3 = c3
		accentStrip.BackgroundColor3 = c3

		local combinedContent = buildContentPrefix() .. contentBox.Text
		previewContent.Text = combinedContent
		embedCard.Position = (combinedContent ~= "") and UDim2.new(0, 54, 0, 86) or UDim2.new(0, 54, 0, 62)

		previewAuthor.Text = authorBox.Text
		local tUrl = sanitizeUrl(titleUrlBox.Text)
		previewTitle.Text = (titleBox.Text ~= "" and titleBox.Text) or "Embed Title"
		previewTitle.TextColor3 = tUrl and Color3.fromRGB(0, 168, 252) or Color3.fromRGB(255, 255, 255)
		previewLinkBadge.Text = tUrl and ("Link: " .. tUrl) or ""

		local descLen = #descBox.Text
		counterLbl.Text = ("Desc: %d / 4096"):format(descLen)
		previewDesc.Text = (descLen > 0 and descBox.Text) or "Live 2D preview updates as you type."

		local fLines = {}
		if f1Name.Text ~= "" or f1Val.Text ~= "" then
			table.insert(fLines, f1Name.Text .. ": " .. f1Val.Text)
		end
		if f2Name.Text ~= "" or f2Val.Text ~= "" then
			table.insert(fLines, f2Name.Text .. ": " .. f2Val.Text)
		end
		previewFields.Text = table.concat(fLines, "\n")

		if footerBox.Text ~= "" then
			previewFooter.Text = footerBox.Text
			previewFooter.Visible = true
		else
			previewFooter.Text = ""
			previewFooter.Visible = false
		end
	end

	for _, box in ipairs(allInputs) do
		box:GetPropertyChangedSignal("Text"):Connect(syncPreview)
	end
	everyoneBtn.MouseButton1Click:Connect(syncPreview)
	syncPreview()

	-- Animated Icon Loop
	local animElapsed = 0
	local frameIdx = 1
	local heartbeatConn = RunService.Heartbeat:Connect(function(dt)
		if not gui.Parent then
			return
		end
		animElapsed += dt
		if #gifFrames > 0 and animElapsed >= 0.14 then
			animElapsed = 0
			frameIdx = (frameIdx % #gifFrames) + 1
			avatar.Image = gifFrames[frameIdx]
		end
		if getAnimIcon() then
			local s = 1 + math.sin(os.clock() * 4) * 0.04
			avatar.Size = UDim2.new(0, 36 * s, 0, 36 * s)
		else
			avatar.Size = UDim2.new(0, 36, 0, 36)
		end
	end)
	gui.Destroying:Connect(function()
		heartbeatConn:Disconnect()
	end)

	-- Copy JSON & Clear
	copyJsonBtn.MouseButton1Click:Connect(function()
		if not setclipboard then
			pushLog("Clipboard unavailable")
			return
		end
		local _, hexInt = parseColor(colorBox.Text)
		local fields = {}
		if f1Name.Text ~= "" and f1Val.Text ~= "" then
			table.insert(fields, { name = f1Name.Text, value = f1Val.Text, inline = getInline() })
		end
		if f2Name.Text ~= "" and f2Val.Text ~= "" then
			table.insert(fields, { name = f2Name.Text, value = f2Val.Text, inline = getInline() })
		end
		local payload = {
			username = (botNameBox.Text ~= "" and botNameBox.Text) or "DISCORD BOT",
			avatar_url = sanitizeUrl(avatarUrlBox.Text),
			content = (buildContentPrefix() .. contentBox.Text) ~= "" and (buildContentPrefix() .. contentBox.Text) or nil,
			embeds = {{
				author = (authorBox.Text ~= "" and { name = authorBox.Text, url = sanitizeUrl(authorUrlBox.Text) }) or nil,
				title = (titleBox.Text ~= "" and titleBox.Text) or nil,
				url = sanitizeUrl(titleUrlBox.Text),
				description = (descBox.Text ~= "" and descBox.Text) or nil,
				color = hexInt,
				fields = (#fields > 0 and fields) or nil,
				thumbnail = sanitizeUrl(thumbBox.Text) and { url = sanitizeUrl(thumbBox.Text) } or nil,
				image = sanitizeUrl(imageBox.Text) and { url = sanitizeUrl(imageBox.Text) } or nil,
				footer = (footerBox.Text ~= "" and { text = footerBox.Text }) or nil,
				timestamp = getTs() and os.date("!%Y-%m-%dT%H:%M:%SZ") or nil,
			}},
		}
		setclipboard(HttpService:JSONEncode(payload))
		copyJsonBtn.Text = "JSON Copied!"
		pushLog("Copied JSON payload")
		task.wait(1.2)
		copyJsonBtn.Text = "Copy Payload JSON"
	end)

	clearBtn.MouseButton1Click:Connect(function()
		for _, box in ipairs({ contentBox, titleBox, descBox, titleUrlBox, authorUrlBox, avatarUrlBox, gifFramesBox, bgUrlBox, thumbBox, imageBox, authorBox, f1Name, f1Val, f2Name, f2Val, mentionIdBox, footerBox }) do
			box.Text = ""
		end
		setEveryone(false)
		setTs(false)
		pushLog("Form cleared")
	end)

	inviteBtn.MouseButton1Click:Connect(function()
		if setclipboard then
			setclipboard(COMMUNITY_INVITE)
			inviteBtn.Text = "Copied!"
			task.wait(1.2)
			inviteBtn.Text = "Copy Discord"
		end
	end)

	-- Send with Cooldown
	local lastSent = 0
	sendBtn.MouseButton1Click:Connect(function()
		local now = os.clock()
		if now - lastSent < SEND_COOLDOWN then
			sendBtn.Text = ("Wait %.1fs"):format(SEND_COOLDOWN - (now - lastSent))
			return
		end

		local targetUrl = LOCK_WEBHOOK_URL and DEFAULT_WEBHOOK_URL or urlBox.Text
		if targetUrl == "" or targetUrl:find("YOUR_WEBHOOK_ID") then
			sendBtn.Text = "Set Webhook URL First!"
			pushLog("ERR: Missing webhook URL")
			task.wait(1.5)
			sendBtn.Text = "Send to Discord Server"
			return
		end

		lastSent = now
		local _, hexInt = parseColor(colorBox.Text)
		local fields = {}
		local isInline = getInline()
		if f1Name.Text ~= "" and f1Val.Text ~= "" then
			table.insert(fields, { name = f1Name.Text, value = f1Val.Text, inline = isInline })
		end
		if f2Name.Text ~= "" and f2Val.Text ~= "" then
			table.insert(fields, { name = f2Name.Text, value = f2Val.Text, inline = isInline })
		end

		local combined = buildContentPrefix() .. contentBox.Text
		local thumbUrl = sanitizeUrl(thumbBox.Text)
		local bannerUrl = sanitizeUrl(imageBox.Text)

		local payload = HttpService:JSONEncode({
			username = (botNameBox.Text ~= "" and botNameBox.Text) or "DISCORD BOT",
			avatar_url = sanitizeUrl(avatarUrlBox.Text),
			content = (combined ~= "" and combined) or nil,
			embeds = {{
				author = (authorBox.Text ~= "" and { name = authorBox.Text, url = sanitizeUrl(authorUrlBox.Text) }) or nil,
				title = (titleBox.Text ~= "" and titleBox.Text) or nil,
				url = sanitizeUrl(titleUrlBox.Text),
				description = (descBox.Text ~= "" and descBox.Text) or nil,
				color = hexInt,
				fields = (#fields > 0 and fields) or nil,
				thumbnail = thumbUrl and { url = thumbUrl } or nil,
				image = bannerUrl and { url = bannerUrl } or nil,
				footer = (footerBox.Text ~= "" and { text = footerBox.Text }) or nil,
				timestamp = getTs() and os.date("!%Y-%m-%dT%H:%M:%SZ") or nil,
			}},
		})

		sendBtn.Text = "Sending..."
		local ok, status = sendHttpPost(targetUrl, payload)
		if ok then
			sendBtn.Text = "Sent! (" .. tostring(status) .. ")"
			pushLog("OK " .. tostring(status) .. " -> " .. ((titleBox.Text ~= "" and titleBox.Text) or "Message"))
		else
			sendBtn.Text = "Failed: " .. tostring(status)
			pushLog("ERR " .. tostring(status))
		end
		task.wait(2)
		sendBtn.Text = "Send to Discord Server"
	end)
end

buildDiscordBotUI()
