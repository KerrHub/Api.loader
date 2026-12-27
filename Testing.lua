-- DISCORD BOT - KerrHub Welcome Layout + Live 2D Preview + GIF/Media Support
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

-- Paste your Discord webhook URL locally before executing
local DEFAULT_WEBHOOK_URL = "https://discord.com/api/webhooks/YOUR_WEBHOOK_ID/YOUR_WEBHOOK_TOKEN"
local LOCK_WEBHOOK_URL = true
local COMMUNITY_INVITE = "https://discord.gg/QxRKp9wNeE"
local SEND_COOLDOWN = 3

local THEMES = {
	["Discord Dark"] = {
		WindowBg = Color3.fromRGB(16, 17, 20),
		PanelBg = Color3.fromRGB(24, 25, 29),
		InputBg = Color3.fromRGB(36, 38, 44),
		Accent = Color3.fromRGB(237, 66, 69),
		Text = Color3.fromRGB(245, 246, 250),
		Muted = Color3.fromRGB(150, 156, 170),
		PreviewBg = Color3.fromRGB(10, 10, 12),
		EmbedBg = Color3.fromRGB(14, 14, 17),
	},
	["Midnight Neon"] = {
		WindowBg = Color3.fromRGB(14, 16, 28),
		PanelBg = Color3.fromRGB(22, 26, 44),
		InputBg = Color3.fromRGB(32, 38, 62),
		Accent = Color3.fromRGB(0, 212, 255),
		Text = Color3.fromRGB(238, 248, 255),
		Muted = Color3.fromRGB(132, 154, 196),
		PreviewBg = Color3.fromRGB(16, 20, 32),
		EmbedBg = Color3.fromRGB(22, 27, 44),
	},
	["Glass Slate"] = {
		WindowBg = Color3.fromRGB(24, 26, 30),
		PanelBg = Color3.fromRGB(34, 37, 43),
		InputBg = Color3.fromRGB(48, 52, 60),
		Accent = Color3.fromRGB(46, 204, 113),
		Text = Color3.fromRGB(242, 244, 246),
		Muted = Color3.fromRGB(158, 165, 175),
		PreviewBg = Color3.fromRGB(28, 30, 35),
		EmbedBg = Color3.fromRGB(38, 41, 48),
	},
}

local COLOR_NAMES = {
	red = "ED4245", crimson = "DC143C", rose = "FF007F", coral = "FF7F50",
	peach = "FFB07C", salmon = "FA8072", maroon = "800000", green = "57F287",
	emerald = "2ECC71", mint = "00E676", lime = "7CFC00", chartreuse = "7FFF00",
	turquoise = "40E0D0", teal = "1ABC9C", aqua = "00FFFF", cyan = "00D4FF",
	sky = "38BDF8", blue = "5865F2", indigo = "4B0082", navy = "1E3A8A",
	purple = "9B59B6", violet = "8A2BE2", magenta = "FF00FF", lavender = "B57EDC",
	plum = "8E4585", pink = "EB459E", yellow = "FEE75C", gold = "F1C40F",
	amber = "FFBF00", bronze = "CD7F32", orange = "E67E22", slate = "607D8B",
	white = "FFFFFF", dark = "2B2D31",
}

local SWATCH_HEXES = {
	"ED4245", "DC143C", "FF007F", "EB459E", "FF00FF", "9B59B6", "8A2BE2", "5865F2",
	"38BDF8", "00D4FF", "00FFFF", "40E0D0", "1ABC9C", "2ECC71", "57F287", "00E676",
	"7CFC00", "7FFF00", "FEE75C", "F1C40F", "FFBF00", "E67E22", "CD7F32", "FFFFFF",
}

local APP_ICONS = {
	{ name = "Discord", tag = "DC", color = "5865F2", author = "Support" },
	{ name = "YouTube", tag = "YT", color = "ED4245", author = "YouTube" },
	{ name = "Roblox", tag = "RB", color = "38BDF8", author = "Roblox" },
	{ name = "GitHub", tag = "GH", color = "607D8B", author = "GitHub" },
	{ name = "Twitch", tag = "TW", color = "9B59B6", author = "Twitch" },
	{ name = "X", tag = "X", color = "FFFFFF", author = "X" },
	{ name = "Kick", tag = "KC", color = "57F287", author = "Kick" },
	{ name = "TikTok", tag = "TT", color = "FF007F", author = "TikTok" },
}

local function parseColor(inputStr)
	local cleaned = string.lower((inputStr or ""):gsub("#", ""):gsub("%s+", ""))
	if COLOR_NAMES[cleaned] then cleaned = COLOR_NAMES[cleaned] end
	if #cleaned == 6 and tonumber(cleaned, 16) then
		return Color3.fromHex(cleaned), tonumber(cleaned, 16)
	end
	return Color3.fromRGB(237, 66, 69), 0xED4245
end

local function trimUrl(url)
	local t = (url or ""):gsub("^%s+", ""):gsub("%s+$", "")
	return t ~= "" and t or nil
end

local function isDiscordMediaUrl(url)
	local t = trimUrl(url)
	if t and t:match("^https?://[%w%-%.]+%.[%w%-%.]+") then return t end
	return nil
end

local function isGifUrl(url)
	local t = trimUrl(url)
	if not t then return false end
	local lower = string.lower(t)
	return lower:match("%.gif([?#].*)?$") ~= nil or lower:find("tenor.com", 1, true) ~= nil or lower:find("giphy.com", 1, true) ~= nil
end

local function isRobloxPreviewImage(url)
	local t = trimUrl(url)
	if t and (t:match("^rbxassetid://%d+$") or t:match("^rbxthumb://") or t:match("^https?://")) then return t end
	return nil
end

local function sendHttpPost(url, jsonBody)
	local req = (syn and syn.request) or (http and http.request) or http_request or request
	if req then
		local ok, res = pcall(function()
			return req({
				Url = url,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = jsonBody,
			})
		end)
		if not ok then return false, tostring(res) end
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
		if not ok then return false, tostring(res) end
		return res.Success, res.StatusCode
	else
		return false, "Executor or ServerScript required"
	end
end

local function buildDiscordBotUI()
	local parent = (gethui and gethui()) or game:GetService("CoreGui")
	if not pcall(function() local _ = parent.Name end) then
		parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end

	local old = parent:FindFirstChild("DiscordBotBuilderUI")
	if old then old:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "DiscordBotBuilderUI"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent

	local themeOrder = { "Discord Dark", "Midnight Neon", "Glass Slate" }
	local themeIdx = 1
	local theme = THEMES[themeOrder[themeIdx]]

	-- Toggle Button
	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Size = UDim2.new(0, 134, 0, 34)
	toggleBtn.Position = UDim2.new(0, 14, 0, 14)
	toggleBtn.BackgroundColor3 = theme.Accent
	toggleBtn.Text = "DISCORD BOT: ON"
	toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	toggleBtn.Font = Enum.Font.GothamBlack
	toggleBtn.TextSize = 12
	toggleBtn.ZIndex = 20
	toggleBtn.Parent = gui
	Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 8)

	-- Main Window
	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 830, 0, 520)
	main.Position = UDim2.new(0.5, -415, 0.5, -260)
	main.BackgroundColor3 = theme.WindowBg
	main.BorderSizePixel = 0
	main.Active = true
	main.ClipsDescendants = true
	main.Parent = gui
	Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

	local function setPanelVisible(vis)
		main.Visible = vis
		toggleBtn.Text = vis and "DISCORD BOT: ON" or "DISCORD BOT: OFF"
	end
	toggleBtn.MouseButton1Click:Connect(function() setPanelVisible(not main.Visible) end)
	UserInputService.InputBegan:Connect(function(input, gp)
		if not gp and input.KeyCode == Enum.KeyCode.RightShift then
			setPanelVisible(not main.Visible)
		end
	end)

	local mainBgImage = Instance.new("ImageLabel")
	mainBgImage.Size = UDim2.new(1, 0, 1, 0)
	mainBgImage.BackgroundTransparency = 1
	mainBgImage.Image = ""
	mainBgImage.ImageTransparency = 0.78
	mainBgImage.ScaleType = Enum.ScaleType.Crop
	mainBgImage.ZIndex = 0
	mainBgImage.Parent = main
	Instance.new("UICorner", mainBgImage).CornerRadius = UDim.new(0, 10)

	-- Top Bar
	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, 0, 0, 40)
	topBar.BackgroundColor3 = theme.PanelBg
	topBar.BackgroundTransparency = 0.1
	topBar.BorderSizePixel = 0
	topBar.ZIndex = 2
	topBar.Parent = main
	Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(0, 180, 1, 0)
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
	themeBtn.Position = UDim2.new(1, -256, 0.5, -13)
	themeBtn.BackgroundColor3 = theme.InputBg
	themeBtn.Text = "Theme: Dark"
	themeBtn.TextColor3 = theme.Text
	themeBtn.Font = Enum.Font.GothamBold
	themeBtn.TextSize = 11
	themeBtn.Parent = topBar
	Instance.new("UICorner", themeBtn).CornerRadius = UDim.new(0, 6)

	local inviteBtn = Instance.new("TextButton")
	inviteBtn.Size = UDim2.new(0, 96, 0, 26)
	inviteBtn.Position = UDim2.new(1, -136, 0.5, -13)
	inviteBtn.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	inviteBtn.Text = "Copy Discord"
	inviteBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	inviteBtn.Font = Enum.Font.GothamBold
	inviteBtn.TextSize = 11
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
	hideBtn.MouseButton1Click:Connect(function() setPanelVisible(false) end)

	-- Dragging
	do
		local dragging, dragStart, startPos = false, nil, nil
		topBar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true; dragStart = input.Position; startPos = main.Position
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local d = input.Position - dragStart
				main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then dragging = false end
		end)
	end

	-- Left & Right Panels
	local leftPanel = Instance.new("Frame")
	leftPanel.Size = UDim2.new(0.47, -14, 1, -56)
	leftPanel.Position = UDim2.new(0, 10, 0, 48)
	leftPanel.BackgroundColor3 = theme.PanelBg
	leftPanel.BackgroundTransparency = 0.12
	leftPanel.ZIndex = 2
	leftPanel.Parent = main
	Instance.new("UICorner", leftPanel).CornerRadius = UDim.new(0, 8)

	local rightPanel = Instance.new("ScrollingFrame")
	rightPanel.Size = UDim2.new(0.53, -14, 1, -56)
	rightPanel.Position = UDim2.new(0.47, 4, 0, 48)
	rightPanel.BackgroundColor3 = theme.PreviewBg
	rightPanel.BackgroundTransparency = 0.15
	rightPanel.ScrollBarThickness = 4
	rightPanel.CanvasSize = UDim2.new(0, 0, 0, 680)
	rightPanel.ZIndex = 2
	rightPanel.Parent = main
	Instance.new("UICorner", rightPanel).CornerRadius = UDim.new(0, 8)

	local previewBgImage = Instance.new("ImageLabel")
	previewBgImage.Size = UDim2.new(1, 0, 1, 0)
	previewBgImage.BackgroundTransparency = 1
	previewBgImage.Image = ""
	previewBgImage.ImageTransparency = 0.68
	previewBgImage.ScaleType = Enum.ScaleType.Crop
	previewBgImage.ZIndex = 1
	previewBgImage.Parent = rightPanel
	Instance.new("UICorner", previewBgImage).CornerRadius = UDim.new(0, 8)

	-- Tabs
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

	local tabNames = { "Builder", "Apps & GIF", "Welcome", "Tools" }
	local tabBtns, pages = {}, {}
	for i, name in ipairs(tabNames) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.25, -3, 1, 0)
		btn.BackgroundColor3 = (i == 1) and Color3.fromRGB(88, 101, 242) or theme.InputBg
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
		page.ScrollBarThickness = 4
		page.CanvasSize = UDim2.new(0, 0, 0, 560)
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
			tabBtns[i].BackgroundColor3 = (i == idx) and Color3.fromRGB(88, 101, 242) or theme.InputBg
		end
	end
	for i, btn in ipairs(tabBtns) do
		btn.MouseButton1Click:Connect(function() switchTab(i) end)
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
		pad.PaddingLeft = UDim.new(0, 8); pad.PaddingRight = UDim.new(0, 8)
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
		return btn, function() return state end, function(v)
			state = v
			btn.Text = labelText .. ": " .. (state and "ON" or "OFF")
			btn.BackgroundColor3 = state and theme.Accent or theme.InputBg
		end
	end

	-- TAB 1: BUILDER (Pre-filled KerrHub Welcome style)
	local urlBox = makeInput(pages[1], "Webhook URL", 30, LOCK_WEBHOOK_URL and "Hook Connected (Locked)" or DEFAULT_WEBHOOK_URL)
	if LOCK_WEBHOOK_URL then urlBox.TextEditable = false; urlBox.TextColor3 = Color3.fromRGB(87, 242, 135) end
	local botNameBox = makeInput(pages[1], "Bot Name", 30, "Support")
	local handleBox = makeInput(pages[1], "Handle (e.g. @M1K3)", 30, "@M1K3")
	local titleBox = makeInput(pages[1], "Embed Title", 30, "WELCOME TO KERR HUB")
	local descBox = makeInput(pages[1], "Embed Body...", 92, "> scripts\n> #scripts\n\n> Go Here And Read Announcements\n> #announcements\n\n> Go Here For Chatting And Have Fun\n> #general")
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
	colorBox.PlaceholderText = "Hex or Name (red, ED4245)"
	colorBox.PlaceholderColor3 = theme.Muted
	colorBox.Font = Enum.Font.Gotham
	colorBox.TextSize = 12
	colorBox.ClearTextOnFocus = false
	colorBox.TextXAlignment = Enum.TextXAlignment.Left
	colorBox.Text = "ED4245"
	colorBox.ZIndex = 4
	colorBox.Parent = colorRow
	Instance.new("UICorner", colorBox).CornerRadius = UDim.new(0, 6)
	Instance.new("UIPadding", colorBox).PaddingLeft = UDim.new(0, 8)
	table.insert(allInputs, colorBox)

	local liveColorBox2D = Instance.new("Frame")
	liveColorBox2D.Size = UDim2.new(0, 32, 0, 30)
	liveColorBox2D.Position = UDim2.new(1, -32, 0, 0)
	liveColorBox2D.BackgroundColor3 = Color3.fromRGB(237, 66, 69)
	liveColorBox2D.ZIndex = 4
	liveColorBox2D.Parent = colorRow
	Instance.new("UICorner", liveColorBox2D).CornerRadius = UDim.new(0, 6)

	local swatchGrid = Instance.new("Frame")
	swatchGrid.Size = UDim2.new(1, -6, 0, 74)
	swatchGrid.BackgroundTransparency = 1
	swatchGrid.ZIndex = 4
	swatchGrid.Parent = pages[1]
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0, 26, 0, 20)
	gridLayout.CellPadding = UDim2.new(0, 5, 0, 5)
	gridLayout.Parent = swatchGrid
	for _, hex in ipairs(SWATCH_HEXES) do
		local sw = Instance.new("TextButton")
		sw.BackgroundColor3 = Color3.fromHex(hex)
		sw.Text = ""
		sw.ZIndex = 4
		sw.Parent = swatchGrid
		Instance.new("UICorner", sw).CornerRadius = UDim.new(0, 5)
		sw.MouseButton1Click:Connect(function() colorBox.Text = hex end)
	end

	-- TAB 2: APPS & GIF
	local appGrid = Instance.new("Frame")
	appGrid.Size = UDim2.new(1, -6, 0, 62)
	appGrid.BackgroundTransparency = 1
	appGrid.ZIndex = 4
	appGrid.Parent = pages[2]
	local appLayout = Instance.new("UIGridLayout")
	appLayout.CellSize = UDim2.new(0.25, -4, 0, 28)
	appLayout.CellPadding = UDim2.new(0, 5, 0, 5)
	appLayout.Parent = appGrid

	local selectedAppTag = "DC"
	local avatarUrlBox = makeInput(pages[2], "Avatar Link (https://... or .gif)", 30, "")
	local bannerUrlBox = makeInput(pages[2], "WELCOME Banner / GIF URL (https://...)", 30, "")
	local bgUrlBox = makeInput(pages[2], "Panel BG Link (rbxassetid:// or https://)", 30, "")
	local captionBox = makeInput(pages[2], "Bottom Banner Caption", 30, "Welcome to our server, I wish you get a great experience from our server")

	local mediaStatus = Instance.new("TextLabel")
	mediaStatus.Size = UDim2.new(1, -6, 0, 26)
	mediaStatus.BackgroundTransparency = 1
	mediaStatus.Text = "GIF links supported in Discord payload."
	mediaStatus.TextColor3 = theme.Muted
	mediaStatus.Font = Enum.Font.Gotham
	mediaStatus.TextSize = 11
	mediaStatus.TextWrapped = true
	mediaStatus.TextXAlignment = Enum.TextXAlignment.Left
	mediaStatus.ZIndex = 4
	mediaStatus.Parent = pages[2]

	-- TAB 3: WELCOME INFO & FOOTER
	local userInfoBox = makeInput(pages[3], "User Info Lines", 78, "User Info -\n# User ID - 806819118979481601\n# Member Joined - 27/12/2026 - 09:30\n<--x--x--x--x--x--x--x-->\n!! Thanks for joining !!")
	userInfoBox.TextWrapped = true
	userInfoBox.TextYAlignment = Enum.TextYAlignment.Top
	local footerBox = makeInput(pages[3], "Custom Footer (blank = hidden)", 30, "")
	local bannerTopBtn, getBannerTop, setBannerTop = makeToggle(pages[3], "Banner Above Text", true)
	local tsBtn, getTs, setTs = makeToggle(pages[3], "Include Timestamp", false)
	local everyoneBtn, getEveryone, setEveryone = makeToggle(pages[3], "Ping @everyone", false)

	-- TAB 4: TOOLS
	local function makeToolBtn(label, bgColor, cb)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, -6, 0, 32)
		b.BackgroundColor3 = bgColor
		b.Text = label
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 12
		b.ZIndex = 4
		b.Parent = pages[4]
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		b.MouseButton1Click:Connect(cb)
		return b
	end

	makeToolBtn("Load KerrHub Welcome Preset", Color3.fromRGB(237, 66, 69), function()
		botNameBox.Text = "Support"
		handleBox.Text = "@M1K3"
		titleBox.Text = "WELCOME TO KERR HUB"
		colorBox.Text = "ED4245"
		captionBox.Text = "Welcome to our server, I wish you get a great experience from our server"
		setBannerTop(true)
	end)

	local copyJsonBtn
	copyJsonBtn = makeToolBtn("Copy Payload JSON", theme.InputBg, function()
		if not setclipboard then return end
		local _, hexInt = parseColor(colorBox.Text)
		local prefix = getEveryone() and "@everyone " or ""
		local bodyParts = {}
		if descBox.Text ~= "" then table.insert(bodyParts, descBox.Text) end
		if userInfoBox.Text ~= "" then table.insert(bodyParts, userInfoBox.Text) end
		if captionBox.Text ~= "" then table.insert(bodyParts, captionBox.Text) end
		local payload = {
			username = (botNameBox.Text ~= "" and botNameBox.Text) or "Support",
			avatar_url = isDiscordMediaUrl(avatarUrlBox.Text),
			content = (handleBox.Text ~= "" and (prefix .. handleBox.Text)) or (prefix ~= "" and prefix or nil),
			embeds = {{
				title = (titleBox.Text ~= "" and titleBox.Text) or nil,
				description = (#bodyParts > 0 and table.concat(bodyParts, "\n\n")) or nil,
				color = hexInt,
				image = isDiscordMediaUrl(bannerUrlBox.Text) and { url = isDiscordMediaUrl(bannerUrlBox.Text) } or nil,
				footer = (footerBox.Text ~= "" and { text = footerBox.Text }) or nil,
				timestamp = getTs() and os.date("!%Y-%m-%dT%H:%M:%SZ") or nil,
			}},
		}
		setclipboard(HttpService:JSONEncode(payload))
		copyJsonBtn.Text = "JSON Copied!"
		task.wait(1.2)
		copyJsonBtn.Text = "Copy Payload JSON"
	end)

	local sendBtn = Instance.new("TextButton")
	sendBtn.Size = UDim2.new(1, -12, 0, 38)
	sendBtn.Position = UDim2.new(0, 6, 1, -44)
	sendBtn.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	sendBtn.Text = "Send to Discord Server"
	sendBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	sendBtn.Font = Enum.Font.GothamBold
	sendBtn.TextSize = 13
	sendBtn.ZIndex = 4
	sendBtn.Parent = leftPanel
	Instance.new("UICorner", sendBtn).CornerRadius = UDim.new(0, 6)

	-- RIGHT PANEL: 2D LIVE PREVIEW (Matching Screenshot Structure)
	local avatar = Instance.new("ImageLabel")
	avatar.Size = UDim2.new(0, 38, 0, 38)
	avatar.Position = UDim2.new(0, 10, 0, 12)
	avatar.BackgroundColor3 = Color3.fromRGB(30, 136, 229)
	avatar.Image = ""
	avatar.ScaleType = Enum.ScaleType.Crop
	avatar.ZIndex = 3
	avatar.Parent = rightPanel
	Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)

	local avatarTxt = Instance.new("TextLabel")
	avatarTxt.Size = UDim2.new(1, 0, 1, 0)
	avatarTxt.BackgroundTransparency = 1
	avatarTxt.Text = "DC"
	avatarTxt.TextColor3 = Color3.fromRGB(255, 255, 255)
	avatarTxt.Font = Enum.Font.GothamBlack
	avatarTxt.TextSize = 12
	avatarTxt.ZIndex = 4
	avatarTxt.Parent = avatar

	local previewBot = Instance.new("TextLabel")
	previewBot.Size = UDim2.new(0, 130, 0, 20)
	previewBot.Position = UDim2.new(0, 56, 0, 10)
	previewBot.BackgroundTransparency = 1
	previewBot.Text = "Support"
	previewBot.TextColor3 = Color3.fromRGB(255, 255, 255)
	previewBot.Font = Enum.Font.GothamBold
	previewBot.TextSize = 14
	previewBot.TextXAlignment = Enum.TextXAlignment.Left
	previewBot.ZIndex = 3
	previewBot.Parent = rightPanel

	local appBadge = Instance.new("TextLabel")
	appBadge.Size = UDim2.new(0, 58, 0, 18)
	appBadge.Position = UDim2.new(0, 148, 0, 11)
	appBadge.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	appBadge.Text = "✓ APP"
	appBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
	appBadge.Font = Enum.Font.GothamBold
	appBadge.TextSize = 10
	appBadge.ZIndex = 3
	appBadge.Parent = rightPanel
	Instance.new("UICorner", appBadge).CornerRadius = UDim.new(0, 4)

	local previewHandle = Instance.new("TextLabel")
	previewHandle.Size = UDim2.new(0, 180, 0, 18)
	previewHandle.Position = UDim2.new(0, 56, 0, 31)
	previewHandle.BackgroundTransparency = 1
	previewHandle.Text = "@M1K3"
	previewHandle.TextColor3 = Color3.fromRGB(165, 170, 180)
	previewHandle.Font = Enum.Font.Gotham
	previewHandle.TextSize = 12
	previewHandle.TextXAlignment = Enum.TextXAlignment.Left
	previewHandle.ZIndex = 3
	previewHandle.Parent = rightPanel

	local embedCard = Instance.new("Frame")
	embedCard.Size = UDim2.new(1, -68, 0, 580)
	embedCard.Position = UDim2.new(0, 56, 0, 58)
	embedCard.BackgroundColor3 = theme.EmbedBg
	embedCard.BackgroundTransparency = 0.08
	embedCard.BorderSizePixel = 0
	embedCard.ZIndex = 3
	embedCard.Parent = rightPanel
	Instance.new("UICorner", embedCard).CornerRadius = UDim.new(0, 6)

	local accentStrip = Instance.new("Frame")
	accentStrip.Size = UDim2.new(0, 4, 1, 0)
	accentStrip.BackgroundColor3 = Color3.fromRGB(237, 66, 69)
	accentStrip.BorderSizePixel = 0
	accentStrip.ZIndex = 4
	accentStrip.Parent = embedCard

	local previewTitle = Instance.new("TextLabel")
	previewTitle.Size = UDim2.new(1, -20, 0, 26)
	previewTitle.Position = UDim2.new(0, 14, 0, 10)
	previewTitle.BackgroundTransparency = 1
	previewTitle.Text = "WELCOME TO KERR HUB"
	previewTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	previewTitle.Font = Enum.Font.GothamBlack
	previewTitle.TextSize = 14
	previewTitle.TextWrapped = true
	previewTitle.TextXAlignment = Enum.TextXAlignment.Left
	previewTitle.ZIndex = 4
	previewTitle.Parent = embedCard

	local previewBody = Instance.new("TextLabel")
	previewBody.Size = UDim2.new(1, -20, 0, 130)
	previewBody.Position = UDim2.new(0, 14, 0, 42)
	previewBody.BackgroundTransparency = 1
	previewBody.Text = ""
	previewBody.TextColor3 = Color3.fromRGB(228, 230, 235)
	previewBody.Font = Enum.Font.Gotham
	previewBody.TextSize = 12
	previewBody.TextWrapped = true
	previewBody.TextXAlignment = Enum.TextXAlignment.Left
	previewBody.TextYAlignment = Enum.TextYAlignment.Top
	previewBody.ZIndex = 4
	previewBody.Parent = embedCard

	local previewUserInfo = Instance.new("TextLabel")
	previewUserInfo.Size = UDim2.new(1, -20, 0, 96)
	previewUserInfo.Position = UDim2.new(0, 14, 0, 180)
	previewUserInfo.BackgroundTransparency = 1
	previewUserInfo.Text = ""
	previewUserInfo.TextColor3 = Color3.fromRGB(235, 237, 242)
	previewUserInfo.Font = Enum.Font.Gotham
	previewUserInfo.TextSize = 11
	previewUserInfo.TextWrapped = true
	previewUserInfo.TextXAlignment = Enum.TextXAlignment.Left
	previewUserInfo.TextYAlignment = Enum.TextYAlignment.Top
	previewUserInfo.ZIndex = 4
	previewUserInfo.Parent = embedCard

	local previewBanner = Instance.new("ImageLabel")
	previewBanner.Size = UDim2.new(1, -28, 0, 170)
	previewBanner.Position = UDim2.new(0, 14, 0, 286)
	previewBanner.BackgroundColor3 = Color3.fromRGB(24, 28, 42)
	previewBanner.Image = ""
	previewBanner.ScaleType = Enum.ScaleType.Crop
	previewBanner.ZIndex = 4
	previewBanner.Parent = embedCard
	Instance.new("UICorner", previewBanner).CornerRadius = UDim.new(0, 8)

	local gifBadge = Instance.new("TextLabel")
	gifBadge.Size = UDim2.new(0, 42, 0, 18)
	gifBadge.Position = UDim2.new(1, -48, 0, 6)
	gifBadge.BackgroundColor3 = Color3.fromRGB(16, 17, 20)
	gifBadge.Text = "GIF"
	gifBadge.Visible = false
	gifBadge.TextColor3 = Color3.fromRGB(87, 242, 135)
	gifBadge.Font = Enum.Font.GothamBlack
	gifBadge.TextSize = 10
	gifBadge.ZIndex = 5
	gifBadge.Parent = previewBanner
	Instance.new("UICorner", gifBadge).CornerRadius = UDim.new(0, 4)

	local previewCaption = Instance.new("TextLabel")
	previewCaption.Size = UDim2.new(1, -20, 0, 42)
	previewCaption.Position = UDim2.new(0, 14, 0, 466)
	previewCaption.BackgroundTransparency = 1
	previewCaption.Text = ""
	previewCaption.TextColor3 = Color3.fromRGB(215, 218, 224)
	previewCaption.Font = Enum.Font.Gotham
	previewCaption.TextSize = 12
	previewCaption.TextWrapped = true
	previewCaption.TextXAlignment = Enum.TextXAlignment.Left
	previewCaption.TextYAlignment = Enum.TextYAlignment.Top
	previewCaption.ZIndex = 4
	previewCaption.Parent = embedCard

	local previewFooter = Instance.new("TextLabel")
	previewFooter.Size = UDim2.new(1, -20, 0, 18)
	previewFooter.Position = UDim2.new(0, 14, 1, -24)
	previewFooter.BackgroundTransparency = 1
	previewFooter.Text = ""
	previewFooter.Visible = false
	previewFooter.TextColor3 = Color3.fromRGB(148, 155, 164)
	previewFooter.Font = Enum.Font.Gotham
	previewFooter.TextSize = 10
	previewFooter.TextXAlignment = Enum.TextXAlignment.Left
	previewFooter.ZIndex = 4
	previewFooter.Parent = embedCard

	-- App Icon Buttons
	for _, app in ipairs(APP_ICONS) do
		local b = Instance.new("TextButton")
		b.BackgroundColor3 = Color3.fromHex(app.color)
		b.Text = app.name
		b.TextColor3 = (app.name == "X") and Color3.fromRGB(20, 22, 28) or Color3.fromRGB(255, 255, 255)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 10
		b.ZIndex = 4
		b.Parent = appGrid
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
		b.MouseButton1Click:Connect(function()
			selectedAppTag = app.tag
			colorBox.Text = app.color
			botNameBox.Text = app.author
			avatarTxt.Text = app.tag
			appBadge.BackgroundColor3 = Color3.fromHex(app.color)
		end)
	end

	-- Resize Grip
	local resizeGrip = Instance.new("TextButton")
	resizeGrip.Size = UDim2.new(0, 22, 0, 22)
	resizeGrip.Position = UDim2.new(1, -22, 1, -22)
	resizeGrip.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	resizeGrip.Text = "◢"
	resizeGrip.TextColor3 = Color3.fromRGB(255, 255, 255)
	resizeGrip.Font = Enum.Font.GothamBold
	resizeGrip.TextSize = 13
	resizeGrip.ZIndex = 10
	resizeGrip.Parent = main
	Instance.new("UICorner", resizeGrip).CornerRadius = UDim.new(0, 6)

	do
		local resizing, resizeStart, startSize = false, nil, nil
		resizeGrip.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				resizing = true; resizeStart = input.Position; startSize = main.Size
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local d = input.Position - resizeStart
				main.Size = UDim2.new(0, math.clamp(startSize.X.Offset + d.X, 560, 1240), 0, math.clamp(startSize.Y.Offset + d.Y, 360, 860))
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then resizing = false end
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
		toggleBtn.BackgroundColor3 = theme.Accent
		titleLabel.TextColor3 = theme.Text
		themeBtn.BackgroundColor3 = theme.InputBg; themeBtn.TextColor3 = theme.Text
		themeBtn.Text = "Theme: " .. name:match("%S+$")
		for _, box in ipairs(allInputs) do
			if box ~= urlBox or not LOCK_WEBHOOK_URL then
				box.BackgroundColor3 = theme.InputBg; box.TextColor3 = theme.Text; box.PlaceholderColor3 = theme.Muted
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
		local c3 = parseColor(colorBox.Text)
		liveColorBox2D.BackgroundColor3 = c3
		accentStrip.BackgroundColor3 = c3
		appBadge.BackgroundColor3 = c3

		previewBot.Text = (botNameBox.Text ~= "" and botNameBox.Text) or "Support"
		previewHandle.Text = (handleBox.Text ~= "" and ((getEveryone() and "@everyone " or "") .. handleBox.Text)) or ""
		previewTitle.Text = (titleBox.Text ~= "" and titleBox.Text) or "WELCOME TO KERR HUB"
		previewBody.Text = descBox.Text
		previewUserInfo.Text = userInfoBox.Text
		previewCaption.Text = captionBox.Text

		local avPreview = isRobloxPreviewImage(avatarUrlBox.Text)
		avatar.Image = avPreview or ""
		avatarTxt.Visible = (avPreview == nil)
		avatarTxt.Text = selectedAppTag

		local bgPreview = isRobloxPreviewImage(bgUrlBox.Text)
		mainBgImage.Image = bgPreview or ""
		previewBgImage.Image = bgPreview or ""

		local bannerLink = isDiscordMediaUrl(bannerUrlBox.Text)
		previewBanner.Image = bannerLink or ""
		previewBanner.Visible = (bannerLink ~= nil)
		gifBadge.Visible = (bannerLink ~= nil) and isGifUrl(bannerLink)

		if getBannerTop() then
			previewBanner.Position = UDim2.new(0, 14, 0, 42)
			previewBody.Position = UDim2.new(0, 14, 0, 222)
			previewUserInfo.Position = UDim2.new(0, 14, 0, 356)
			previewCaption.Position = UDim2.new(0, 14, 0, 460)
		else
			previewBody.Position = UDim2.new(0, 14, 0, 42)
			previewUserInfo.Position = UDim2.new(0, 14, 0, 180)
			previewBanner.Position = UDim2.new(0, 14, 0, 286)
			previewCaption.Position = UDim2.new(0, 14, 0, 466)
		end

		if footerBox.Text ~= "" then
			previewFooter.Text = footerBox.Text; previewFooter.Visible = true
		else
			previewFooter.Text = ""; previewFooter.Visible = false
		end

		if isGifUrl(bannerUrlBox.Text) then
			mediaStatus.Text = "GIF detected (animates in Discord on send)."
			mediaStatus.TextColor3 = Color3.fromRGB(87, 242, 135)
		elseif trimUrl(bannerUrlBox.Text) and not bannerLink then
			mediaStatus.Text = "Use https:// URL for Discord banner/GIF."
			mediaStatus.TextColor3 = Color3.fromRGB(237, 66, 69)
		else
			mediaStatus.Text = "GIF links supported in Discord payload."
			mediaStatus.TextColor3 = theme.Muted
		end
	end

	for _, box in ipairs(allInputs) do
		box:GetPropertyChangedSignal("Text"):Connect(syncPreview)
	end
	bannerTopBtn.MouseButton1Click:Connect(syncPreview)
	everyoneBtn.MouseButton1Click:Connect(syncPreview)
	syncPreview()

	inviteBtn.MouseButton1Click:Connect(function()
		if setclipboard then
			setclipboard(COMMUNITY_INVITE)
			inviteBtn.Text = "Copied!"
			task.wait(1.2)
			inviteBtn.Text = "Copy Discord"
		end
	end)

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
		local _, hexInt = parseColor(colorBox.Text)
		local prefix = getEveryone() and "@everyone " or ""
		local parts = {}
		if descBox.Text ~= "" then table.insert(parts, descBox.Text) end
		if userInfoBox.Text ~= "" then table.insert(parts, userInfoBox.Text) end
		if captionBox.Text ~= "" then table.insert(parts, captionBox.Text) end
		local banner = isDiscordMediaUrl(bannerUrlBox.Text)

		local payload = HttpService:JSONEncode({
			username = (botNameBox.Text ~= "" and botNameBox.Text) or "Support",
			avatar_url = isDiscordMediaUrl(avatarUrlBox.Text),
			content = (handleBox.Text ~= "" and (prefix .. handleBox.Text)) or (prefix ~= "" and prefix or nil),
			embeds = {{
				title = (titleBox.Text ~= "" and titleBox.Text) or nil,
				description = (#parts > 0 and table.concat(parts, "\n\n")) or nil,
				color = hexInt,
				image = banner and { url = banner } or nil,
				footer = (footerBox.Text ~= "" and { text = footerBox.Text }) or nil,
				timestamp = getTs() and os.date("!%Y-%m-%dT%H:%M:%SZ") or nil,
			}},
		})

		sendBtn.Text = "Sending..."
		local ok, status = sendHttpPost(targetUrl, payload)
		sendBtn.Text = ok and ("Sent! (" .. tostring(status) .. ")") or ("Failed: " .. tostring(status))
		task.wait(2)
		sendBtn.Text = "Send to Discord Server"
	end)
end

buildDiscordBotUI()
