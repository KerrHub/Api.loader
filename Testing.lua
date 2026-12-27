-- DISCORD BOT - Resizable Webhook Builder + Link Vault (Full Copy) + Mobile/PC Responsive
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- Paste your Discord webhook URL locally before executing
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
	crimson = "DC143C",
	scarlet = "FF2400",
	ruby = "E0115F",
	coral = "FF7F50",
	salmon = "FA8072",
	green = "57F287",
	lime = "7CFC00",
	mint = "2ECC71",
	emerald = "50C878",
	teal = "1ABC9C",
	aqua = "00FFFF",
	blue = "5865F2",
	cobalt = "0047AB",
	sky = "87CEEB",
	indigo = "4B0082",
	cyan = "00D4FF",
	yellow = "FEE75C",
	gold = "F1C40F",
	amber = "FFBF00",
	orange = "E67E22",
	tangerine = "F28500",
	purple = "9B59B6",
	violet = "8A2BE2",
	magenta = "FF00FF",
	pink = "EB459E",
	rose = "FF007F",
	white = "FFFFFF",
	silver = "C0C0C0",
	slate = "607D8B",
	charcoal = "36454F",
	dark = "2B2D31",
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

local function safeCopy(text)
	local clip = setclipboard or toclipboard or (syn and syn.write_clipboard)
	if clip then
		local ok = pcall(clip, tostring(text))
		return ok
	end
	return false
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

local function parseLinkList(rawText)
	local normalized = (rawText or ""):gsub("\r\n", "\n"):gsub(",", "\n")
	local list = {}
	for line in normalized:gmatch("[^\n]+") do
		local t = trimUrl(line)
		if t then
			table.insert(list, t)
		end
	end
	return list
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

	local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local initW = isMobile and math.clamp(viewport.X - 24, 320, 680) or math.clamp(820, 560, viewport.X - 40)
	local initH = isMobile and math.clamp(viewport.Y - 84, 320, 560) or math.clamp(500, 360, viewport.Y - 40)

	local themeOrder = { "Discord Dark", "Midnight Neon", "Glass Slate" }
	local themeIdx = 1
	local theme = THEMES[themeOrder[themeIdx]]

	-- Toggle Button (Mobile & PC)
	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Name = "TogglePanelButton"
	toggleBtn.Size = UDim2.new(0, isMobile and 122 or 136, 0, isMobile and 38 or 34)
	toggleBtn.Position = UDim2.new(0, 12, 0, 12)
	toggleBtn.BackgroundColor3 = theme.Accent
	toggleBtn.Text = "DISCORD BOT: ON"
	toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	toggleBtn.Font = Enum.Font.GothamBlack
	toggleBtn.TextSize = isMobile and 11 or 12
	toggleBtn.Active = true
	toggleBtn.ZIndex = 25
	toggleBtn.Parent = gui
	Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 8)

	-- Main Resizable Window
	local main = Instance.new("Frame")
	main.Name = "MainWindow"
	main.Size = UDim2.new(0, initW, 0, initH)
	main.Position = UDim2.new(0.5, -math.floor(initW / 2), 0.5, -math.floor(initH / 2))
	main.BackgroundColor3 = theme.WindowBg
	main.BorderSizePixel = 0
	main.Active = true
	main.ClipsDescendants = true
	main.Parent = gui
	Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

	local function setPanelVisible(visible)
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
	topBar.Size = UDim2.new(1, 0, 0, 40)
	topBar.BackgroundColor3 = theme.PanelBg
	topBar.BackgroundTransparency = 0.12
	topBar.BorderSizePixel = 0
	topBar.ZIndex = 2
	topBar.Parent = main
	Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(0, 145, 1, 0)
	titleLabel.Position = UDim2.new(0, 12, 0, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = "DISCORD BOT"
	titleLabel.TextColor3 = theme.Text
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.TextSize = 14
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Parent = topBar

	local layoutModeBtn = Instance.new("TextButton")
	layoutModeBtn.Size = UDim2.new(0, 74, 0, 26)
	layoutModeBtn.Position = UDim2.new(1, -334, 0.5, -13)
	layoutModeBtn.BackgroundColor3 = theme.InputBg
	layoutModeBtn.Text = isMobile and "Stack" or "Split"
	layoutModeBtn.TextColor3 = theme.Text
	layoutModeBtn.Font = Enum.Font.GothamBold
	layoutModeBtn.TextSize = 10
	layoutModeBtn.Parent = topBar
	Instance.new("UICorner", layoutModeBtn).CornerRadius = UDim.new(0, 6)

	local themeBtn = Instance.new("TextButton")
	themeBtn.Size = UDim2.new(0, 112, 0, 26)
	themeBtn.Position = UDim2.new(1, -254, 0.5, -13)
	themeBtn.BackgroundColor3 = theme.InputBg
	themeBtn.Text = "Theme: Dark"
	themeBtn.TextColor3 = theme.Text
	themeBtn.Font = Enum.Font.GothamBold
	themeBtn.TextSize = 10
	themeBtn.Parent = topBar
	Instance.new("UICorner", themeBtn).CornerRadius = UDim.new(0, 6)

	local inviteBtn = Instance.new("TextButton")
	inviteBtn.Size = UDim2.new(0, 96, 0, 26)
	inviteBtn.Position = UDim2.new(1, -136, 0.5, -13)
	inviteBtn.BackgroundColor3 = theme.Accent
	inviteBtn.Text = "Copy Discord"
	inviteBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	inviteBtn.Font = Enum.Font.GothamBold
	inviteBtn.TextSize = 10
	inviteBtn.Parent = topBar
	Instance.new("UICorner", inviteBtn).CornerRadius = UDim.new(0, 6)

	local hideBtn = Instance.new("TextButton")
	hideBtn.Size = UDim2.new(0, 28, 0, 26)
	hideBtn.Position = UDim2.new(1, -34, 0.5, -13)
	hideBtn.BackgroundColor3 = Color3.fromRGB(60, 63, 75)
	hideBtn.Text = "-"
	hideBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
	hideBtn.Font = Enum.Font.GothamBold
	hideBtn.TextSize = 15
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

	-- Panels
	local leftPanel = Instance.new("Frame")
	leftPanel.BackgroundColor3 = theme.PanelBg
	leftPanel.BackgroundTransparency = 0.14
	leftPanel.BorderSizePixel = 0
	leftPanel.ZIndex = 2
	leftPanel.Parent = main
	Instance.new("UICorner", leftPanel).CornerRadius = UDim.new(0, 8)

	local rightPanel = Instance.new("ScrollingFrame")
	rightPanel.BackgroundColor3 = theme.PreviewBg
	rightPanel.BackgroundTransparency = 0.18
	rightPanel.BorderSizePixel = 0
	rightPanel.ScrollBarThickness = 5
	rightPanel.CanvasSize = UDim2.new(0, 0, 0, 650)
	rightPanel.ZIndex = 2
	rightPanel.Parent = main
	Instance.new("UICorner", rightPanel).CornerRadius = UDim.new(0, 8)

	local stackedLayout = isMobile
	local function applySplitLayout()
		if stackedLayout then
			leftPanel.Size = UDim2.new(1, -20, 0.56, -34)
			leftPanel.Position = UDim2.new(0, 10, 0, 48)
			rightPanel.Size = UDim2.new(1, -20, 0.44, -24)
			rightPanel.Position = UDim2.new(0, 10, 0.56, 18)
			layoutModeBtn.Text = "Stack"
		else
			leftPanel.Size = UDim2.new(0.49, -14, 1, -56)
			leftPanel.Position = UDim2.new(0, 10, 0, 48)
			rightPanel.Size = UDim2.new(0.51, -14, 1, -56)
			rightPanel.Position = UDim2.new(0.49, 4, 0, 48)
			layoutModeBtn.Text = "Split"
		end
	end
	applySplitLayout()

	layoutModeBtn.MouseButton1Click:Connect(function()
		stackedLayout = not stackedLayout
		applySplitLayout()
	end)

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
	tabBar.Size = UDim2.new(1, -12, 0, 28)
	tabBar.Position = UDim2.new(0, 6, 0, 6)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 3
	tabBar.Parent = leftPanel

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 3)
	tabLayout.Parent = tabBar

	local tabNames = { "Builder", "Fields", "GIF", "Links", "Tools" }
	local tabBtns = {}
	local pages = {}

	for i, name in ipairs(tabNames) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.2, -3, 1, 0)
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
		page.CanvasSize = UDim2.new(0, 0, 0, 480)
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
		btn.MouseButton1Click:Connect(function()
			state = not state
			btn.Text = labelText .. ": " .. (state and "ON" or "OFF")
			btn.BackgroundColor3 = state and theme.Accent or theme.InputBg
		end)
		return btn, function()
			return state
		end, function(newVal)
			state = newVal
			btn.Text = labelText .. ": " .. (state and "ON" or "OFF")
			btn.BackgroundColor3 = state and theme.Accent or theme.InputBg
		end
	end

	-- TAB 1: BUILDER
	local urlBox = makeInput(pages[1], "Webhook URL", 30, LOCK_WEBHOOK_URL and "Hook Connected (Locked)" or DEFAULT_WEBHOOK_URL)
	if LOCK_WEBHOOK_URL then
		urlBox.TextEditable = false
		urlBox.TextColor3 = Color3.fromRGB(87, 242, 135)
	end
	local botNameBox = makeInput(pages[1], "Bot Name", 30, "DISCORD BOT")
	local contentBox = makeInput(pages[1], "Message Text (optional)", 30, "")
	local titleBox = makeInput(pages[1], "Embed Title", 30, "")
	local titleUrlBox = makeInput(pages[1], "Title Link URL (https://...)", 30, "")
	local descBox = makeInput(pages[1], "Embed Description...", 58, "")
	descBox.TextWrapped = true
	descBox.TextYAlignment = Enum.TextYAlignment.Top

	local colorRow = Instance.new("Frame")
	colorRow.Size = UDim2.new(1, -6, 0, 30)
	colorRow.BackgroundTransparency = 1
	colorRow.ZIndex = 4
	colorRow.Parent = pages[1]

	local colorBox = Instance.new("TextBox")
	colorBox.Size = UDim2.new(1, -40, 1, 0)
	colorBox.BackgroundColor3 = theme.InputBg
	colorBox.TextColor3 = theme.Text
	colorBox.PlaceholderText = "Hex or Name (ruby, cobalt, rose, 5865F2)"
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

	local swatchGrid = Instance.new("Frame")
	swatchGrid.Size = UDim2.new(1, -6, 0, 76)
	swatchGrid.BackgroundTransparency = 1
	swatchGrid.ZIndex = 4
	swatchGrid.Parent = pages[1]

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0, 26, 0, 22)
	gridLayout.CellPadding = UDim2.new(0, 5, 0, 5)
	gridLayout.Parent = swatchGrid

	for _, hex in ipairs(SWATCH_HEXES) do
		local sw = Instance.new("TextButton")
		sw.BackgroundColor3 = Color3.fromHex(hex)
		sw.Text = ""
		sw.ZIndex = 4
		sw.Parent = swatchGrid
		Instance.new("UICorner", sw).CornerRadius = UDim.new(0, 5)
		sw.MouseButton1Click:Connect(function()
			colorBox.Text = hex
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
	mediaStatus.Size = UDim2.new(1, -6, 0, 22)
	mediaStatus.BackgroundTransparency = 1
	mediaStatus.Text = "GIF & media links validated on send."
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
	opacityBtn.Size = UDim2.new(1, -6, 0, 28)
	opacityBtn.BackgroundColor3 = theme.InputBg
	opacityBtn.Text = "BG Fade: 72% (Click to Cycle)"
	opacityBtn.TextColor3 = theme.Text
	opacityBtn.Font = Enum.Font.GothamBold
	opacityBtn.TextSize = 11
	opacityBtn.ZIndex = 4
	opacityBtn.Parent = pages[3]
	Instance.new("UICorner", opacityBtn).CornerRadius = UDim.new(0, 6)
	opacityBtn.MouseButton1Click:Connect(function()
		opIdx = (opIdx % #opacityLevels) + 1
		bgOpacity = opacityLevels[opIdx]
		mainBgImage.ImageTransparency = math.clamp(bgOpacity + 0.08, 0, 1)
		previewBgImage.ImageTransparency = bgOpacity
		opacityBtn.Text = ("BG Fade: %d%% (Click to Cycle)"):format(math.floor(bgOpacity * 100))
	end)

	for _, preset in ipairs(BG_PRESETS) do
		local pBtn = Instance.new("TextButton")
		pBtn.Size = UDim2.new(1, -6, 0, 26)
		pBtn.BackgroundColor3 = theme.InputBg
		pBtn.Text = "BG Preset: " .. preset.name
		pBtn.TextColor3 = theme.Text
		pBtn.Font = Enum.Font.GothamBold
		pBtn.TextSize = 11
		pBtn.ZIndex = 4
		pBtn.Parent = pages[3]
		Instance.new("UICorner", pBtn).CornerRadius = UDim.new(0, 6)
		pBtn.MouseButton1Click:Connect(function()
			bgUrlBox.Text = preset.url
		end)
	end

	-- TAB 4: LINKS VAULT (FULL COPY + USE)
	local linkVaultBox = makeInput(pages[4], "Paste links (one per line or comma-separated)...", 92, "")
	linkVaultBox.TextWrapped = true
	linkVaultBox.TextYAlignment = Enum.TextYAlignment.Top

	local linkCountLbl = Instance.new("TextLabel")
	linkCountLbl.Size = UDim2.new(1, -6, 0, 20)
	linkCountLbl.BackgroundTransparency = 1
	linkCountLbl.Text = "Links detected: 0"
	linkCountLbl.TextColor3 = theme.Muted
	linkCountLbl.Font = Enum.Font.GothamBold
	linkCountLbl.TextSize = 11
	linkCountLbl.TextXAlignment = Enum.TextXAlignment.Left
	linkCountLbl.ZIndex = 4
	linkCountLbl.Parent = pages[4]

	local function makeVaultBtn(label, bgColor, cb)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, -6, 0, 30)
		b.BackgroundColor3 = bgColor
		b.Text = label
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 11
		b.ZIndex = 4
		b.Parent = pages[4]
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		b.MouseButton1Click:Connect(cb)
		return b
	end

	local copyAllLinksBtn
	copyAllLinksBtn = makeVaultBtn("Full Copy All Links", theme.Accent, function()
		local list = parseLinkList(linkVaultBox.Text)
		if #list == 0 then
			copyAllLinksBtn.Text = "No Links to Copy!"
			task.wait(1.2)
			copyAllLinksBtn.Text = "Full Copy All Links"
			return
		end
		local ok = safeCopy(table.concat(list, "\n"))
		copyAllLinksBtn.Text = ok and ("Copied " .. #list .. " Links!") or "Clipboard Unavailable"
		task.wait(1.4)
		copyAllLinksBtn.Text = "Full Copy All Links"
	end)

	local copyMdLinksBtn
	copyMdLinksBtn = makeVaultBtn("Copy as Discord Markdown Links", theme.InputBg, function()
		local list = parseLinkList(linkVaultBox.Text)
		if #list == 0 then
			return
		end
		local formatted = {}
		for i, u in ipairs(list) do
			table.insert(formatted, ("[%d](<%s>)"):format(i, u))
		end
		local ok = safeCopy(table.concat(formatted, "\n"))
		copyMdLinksBtn.Text = ok and "Copied Markdown!" or "Clipboard Unavailable"
		task.wait(1.4)
		copyMdLinksBtn.Text = "Copy as Discord Markdown Links"
	end)

	makeVaultBtn("Use 1st Link as GIF", Color3.fromRGB(67, 181, 129), function()
		local list = parseLinkList(linkVaultBox.Text)
		if list[1] then
			gifUrlBox.Text = list[1]
			switchTab(3)
		end
	end)

	makeVaultBtn("Use 1st Link as Avatar", Color3.fromRGB(52, 152, 219), function()
		local list = parseLinkList(linkVaultBox.Text)
		if list[1] then
			avatarUrlBox.Text = list[1]
			switchTab(3)
		end
	end)

	makeVaultBtn("Use 1st Link as Panel BG", Color3.fromRGB(155, 89, 182), function()
		local list = parseLinkList(linkVaultBox.Text)
		if list[1] then
			bgUrlBox.Text = list[1]
			switchTab(3)
		end
	end)

	-- TAB 5: TOOLS
	local function makeToolBtn(label, bgColor, cb)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, -6, 0, 32)
		b.BackgroundColor3 = bgColor
		b.Text = label
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 12
		b.ZIndex = 4
		b.Parent = pages[5]
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		b.MouseButton1Click:Connect(cb)
		return b
	end

	makeToolBtn("Preset: Server Alert", Color3.fromRGB(46, 204, 113), function()
		titleBox.Text = "Server Online"
		descBox.Text = "All systems operational."
		colorBox.Text = "emerald"
	end)

	makeToolBtn("Preset: Ruby Alert", Color3.fromRGB(224, 17, 95), function()
		titleBox.Text = "Urgent Notice"
		descBox.Text = "Check announcements channel."
		colorBox.Text = "ruby"
	end)

	local function buildPayload()
		local _, hexInt = parseColor(colorBox.Text)
		local fields = {}
		local isInline = getInline()
		if f1Name.Text ~= "" and f1Val.Text ~= "" then
			table.insert(fields, { name = f1Name.Text, value = f1Val.Text, inline = isInline })
		end
		if f2Name.Text ~= "" and f2Val.Text ~= "" then
			table.insert(fields, { name = f2Name.Text, value = f2Val.Text, inline = isInline })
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
		local finalContent = (#contentParts > 0 and table.concat(contentParts, " ")) or nil

		local thumbUrl = isDiscordMediaUrl(thumbUrlBox.Text)
		local embedGifUrl = (gifLink and getGifMode()) and gifLink or nil

		return {
			username = (botNameBox.Text ~= "" and botNameBox.Text) or "DISCORD BOT",
			avatar_url = isDiscordMediaUrl(avatarUrlBox.Text),
			content = finalContent,
			embeds = {{
				author = (authorBox.Text ~= "" and { name = authorBox.Text }) or nil,
				title = (titleBox.Text ~= "" and titleBox.Text) or nil,
				url = isDiscordMediaUrl(titleUrlBox.Text),
				description = (descBox.Text ~= "" and descBox.Text) or nil,
				color = hexInt,
				fields = (#fields > 0 and fields) or nil,
				thumbnail = thumbUrl and { url = thumbUrl } or nil,
				image = embedGifUrl and { url = embedGifUrl } or nil,
				footer = (footerBox.Text ~= "" and { text = footerBox.Text }) or nil,
				timestamp = getTs() and os.date("!%Y-%m-%dT%H:%M:%SZ") or nil,
			}},
		}
	end

	local copyJsonBtn
	copyJsonBtn = makeToolBtn("Copy Payload JSON", theme.InputBg, function()
		local ok = safeCopy(HttpService:JSONEncode(buildPayload()))
		copyJsonBtn.Text = ok and "JSON Copied!" or "Clipboard Unavailable"
		task.wait(1.2)
		copyJsonBtn.Text = "Copy Payload JSON"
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
	previewBot.Size = UDim2.new(0, 180, 0, 18)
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
	previewContent.Size = UDim2.new(1, -64, 0, 26)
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
	embedCard.Size = UDim2.new(1, -64, 0, 340)
	embedCard.Position = UDim2.new(0, 52, 0, 88)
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
	previewFields.Size = UDim2.new(1, -18, 0, 48)
	previewFields.Position = UDim2.new(0, 12, 0, 144)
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
	previewGifBox.Position = UDim2.new(0, 12, 0, 198)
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

	-- Resize Grip (Touch + Mouse)
	local resizeGrip = Instance.new("TextButton")
	resizeGrip.Size = UDim2.new(0, isMobile and 30 or 22, 0, isMobile and 30 or 22)
	resizeGrip.Position = UDim2.new(1, isMobile and -30 or -22, 1, isMobile and -30 or -22)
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
				local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
				local maxW = math.max(360, vp.X - 16)
				local maxH = math.max(300, vp.Y - 64)
				main.Size = UDim2.new(0, math.clamp(startSize.X.Offset + delta.X, 320, maxW), 0, math.clamp(startSize.Y.Offset + delta.Y, 300, maxH))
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
		copyAllLinksBtn.BackgroundColor3 = theme.Accent
		avatar.BackgroundColor3 = theme.Accent
		resizeGrip.BackgroundColor3 = theme.Accent
		titleLabel.TextColor3 = theme.Text
		previewTag.TextColor3 = theme.Muted
		mediaStatus.TextColor3 = theme.Muted
		linkCountLbl.TextColor3 = theme.Muted
		themeBtn.BackgroundColor3 = theme.InputBg
		themeBtn.TextColor3 = theme.Text
		themeBtn.Text = "Theme: " .. name:match("%S+$")
		layoutModeBtn.BackgroundColor3 = theme.InputBg
		layoutModeBtn.TextColor3 = theme.Text
		copyMdLinksBtn.BackgroundColor3 = theme.InputBg
		copyMdLinksBtn.TextColor3 = theme.Text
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

	-- Live Preview Sync
	local function syncPreview()
		local vaultLinks = parseLinkList(linkVaultBox.Text)
		linkCountLbl.Text = "Links detected: " .. tostring(#vaultLinks)

		local bName = (botNameBox.Text ~= "" and botNameBox.Text) or "DISCORD BOT"
		previewBot.Text = bName
		avatarTxt.Text = string.upper(string.sub(bName, 1, 2))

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
		embedCard.Position = (combinedContent ~= "") and UDim2.new(0, 52, 0, 88) or UDim2.new(0, 52, 0, 64)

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
			mediaStatus.Text = "Check https:// link on: " .. table.concat(badLinks, ", ")
			mediaStatus.TextColor3 = Color3.fromRGB(237, 66, 69)
		else
			mediaStatus.Text = gifLink and "GIF link ready for Discord." or "GIF & media links ready."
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
		local ok = safeCopy(COMMUNITY_INVITE)
		inviteBtn.Text = ok and "Copied!" or "Unavailable"
		task.wait(1.2)
		inviteBtn.Text = "Copy Discord"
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
			task.wait(1.5)
			sendBtn.Text = "Send to Discord Server"
			return
		end

		lastSent = now
		local payload = HttpService:JSONEncode(buildPayload())

		sendBtn.Text = "Sending..."
		local ok, status = sendHttpPost(targetUrl, payload)
		sendBtn.Text = ok and ("Sent! (" .. tostring(status) .. ")") or ("Failed: " .. tostring(status))
		task.wait(2)
		sendBtn.Text = "Send to Discord Server"
	end)
end

buildDiscordBotUI()
