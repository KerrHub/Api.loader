-- DISCORD BOT - Custom Link/Button Card System + 2D Preview + Components V2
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

local function trimStr(s)
	local t = (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
	return t ~= "" and t or nil
end

local function isHttpsUrl(url)
	local t = trimStr(url)
	if not t then
		return nil
	end
	if t:match("^https://[%w%-%.]+%.[%w%-%.]+") then
		return t
	end
	return nil
end

local function isRobloxImage(url)
	local t = trimStr(url)
	if not t then
		return nil
	end
	if t:match("^rbxassetid://%d+$") or t:match("^rbxthumb://") or t:match("^https?://") then
		return t
	end
	return nil
end

local function httpPost(url, jsonBody)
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
			return false, 0, tostring(res)
		end
		local code = (type(res) == "table" and (res.StatusCode or res.status_code)) or 0
		return (code >= 200 and code < 300), code, (type(res) == "table" and res.Body) or ""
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
			return false, 0, tostring(res)
		end
		return res.Success, res.StatusCode, res.Body or ""
	else
		return false, 0, "Executor or ServerScript required"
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
	toggleBtn.Active = true
	toggleBtn.ZIndex = 20
	toggleBtn.Parent = gui
	Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 8)

	-- Main Resizable Window
	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 840, 0, 520)
	main.Position = UDim2.new(0.5, -420, 0.5, -260)
	main.BackgroundColor3 = theme.WindowBg
	main.BorderSizePixel = 0
	main.Active = true
	main.ClipsDescendants = true
	main.Parent = gui
	Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

	local function setVisible(v)
		main.Visible = v
		toggleBtn.Text = v and "DISCORD BOT: ON" or "DISCORD BOT: OFF"
	end
	toggleBtn.MouseButton1Click:Connect(function()
		setVisible(not main.Visible)
	end)
	UserInputService.InputBegan:Connect(function(input, gp)
		if not gp and input.KeyCode == Enum.KeyCode.RightShift then
			setVisible(not main.Visible)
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
	inviteBtn.BackgroundColor3 = theme.Accent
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
	hideBtn.MouseButton1Click:Connect(function()
		setVisible(false)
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
	leftPanel.Size = UDim2.new(0.49, -14, 1, -56)
	leftPanel.Position = UDim2.new(0, 10, 0, 48)
	leftPanel.BackgroundColor3 = theme.PanelBg
	leftPanel.BackgroundTransparency = 0.14
	leftPanel.BorderSizePixel = 0
	leftPanel.ZIndex = 2
	leftPanel.Parent = main
	Instance.new("UICorner", leftPanel).CornerRadius = UDim.new(0, 8)

	local rightPanel = Instance.new("ScrollingFrame")
	rightPanel.Size = UDim2.new(0.51, -14, 1, -56)
	rightPanel.Position = UDim2.new(0.49, 4, 0, 48)
	rightPanel.BackgroundColor3 = theme.PreviewBg
	rightPanel.BackgroundTransparency = 0.18
	rightPanel.BorderSizePixel = 0
	rightPanel.ScrollBarThickness = 4
	rightPanel.CanvasSize = UDim2.new(0, 0, 0, 680)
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

	local tabNames = { "Builder", "Links", "Media", "Tools" }
	local tabBtns, pages = {}, {}
	for i, name in ipairs(tabNames) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.25, -3, 1, 0)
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
		box.Size = UDim2.new(1, -6, 0, height or 28)
		box.BackgroundColor3 = theme.InputBg
		box.TextColor3 = theme.Text
		box.PlaceholderText = placeholder
		box.PlaceholderColor3 = theme.Muted
		box.Font = Enum.Font.Gotham
		box.TextSize = 11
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
		return btn, function() return state end, function(v)
			state = v
			btn.Text = labelText .. ": " .. (state and "ON" or "OFF")
			btn.BackgroundColor3 = state and theme.Accent or theme.InputBg
		end
	end

	-- TAB 1: BUILDER
	local urlBox = makeInput(pages[1], "Webhook URL", 28, LOCK_WEBHOOK_URL and "Hook Connected (Locked)" or DEFAULT_WEBHOOK_URL)
	if LOCK_WEBHOOK_URL then
		urlBox.TextEditable = false
		urlBox.TextColor3 = Color3.fromRGB(87, 242, 135)
	end
	local botNameBox = makeInput(pages[1], "Bot Name", 28, "DISCORD BOT")
	local titleBox = makeInput(pages[1], "Card Title", 28, "KerrHub • Ready")
	local descBox = makeInput(pages[1], "Subtitle / Status lines...", 50, "Updated just now\nWorking cleanly")
	descBox.TextWrapped = true
	descBox.TextYAlignment = Enum.TextYAlignment.Top

	local loaderBox = makeInput(pages[1], "Loader / Code Block", 44, 'loadstring(game:HttpGet("https://raw.githubusercontent.com/KerrHub/main.lua/main/loader.lua"))()')
	loaderBox.TextWrapped = true
	loaderBox.TextYAlignment = Enum.TextYAlignment.Top

	-- Live 2D Color Box + 24 Swatches
	local colorRow = Instance.new("Frame")
	colorRow.Size = UDim2.new(1, -6, 0, 28)
	colorRow.BackgroundTransparency = 1
	colorRow.ZIndex = 4
	colorRow.Parent = pages[1]

	local colorBox = Instance.new("TextBox")
	colorBox.Size = UDim2.new(1, -38, 1, 0)
	colorBox.BackgroundColor3 = theme.InputBg
	colorBox.TextColor3 = theme.Text
	colorBox.PlaceholderText = "Hex or Name (gold, ruby, 5865F2)"
	colorBox.PlaceholderColor3 = theme.Muted
	colorBox.Font = Enum.Font.Gotham
	colorBox.TextSize = 11
	colorBox.ClearTextOnFocus = false
	colorBox.TextXAlignment = Enum.TextXAlignment.Left
	colorBox.Text = "gold"
	colorBox.ZIndex = 4
	colorBox.Parent = colorRow
	Instance.new("UICorner", colorBox).CornerRadius = UDim.new(0, 6)
	Instance.new("UIPadding", colorBox).PaddingLeft = UDim.new(0, 8)
	table.insert(allInputs, colorBox)

	local liveColorBox2D = Instance.new("Frame")
	liveColorBox2D.Size = UDim2.new(0, 30, 0, 28)
	liveColorBox2D.Position = UDim2.new(1, -30, 0, 0)
	liveColorBox2D.BackgroundColor3 = Color3.fromRGB(241, 196, 15)
	liveColorBox2D.ZIndex = 4
	liveColorBox2D.Parent = colorRow
	Instance.new("UICorner", liveColorBox2D).CornerRadius = UDim.new(0, 6)

	local swatchGrid = Instance.new("Frame")
	swatchGrid.Size = UDim2.new(1, -6, 0, 72)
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
		sw.MouseButton1Click:Connect(function()
			colorBox.Text = hex
		end)
	end

	-- TAB 2: CUSTOM LINK BUTTONS (4 buttons like Onyx Support)
	local buttonDefs = {
		{ label = "Copy script", emoji = "📋", url = "https://github.com/KerrHub/main.lua" },
		{ label = "Get help", emoji = "✉️", url = COMMUNITY_INVITE },
		{ label = "YouTube", emoji = "📺", url = "https://youtube.com" },
		{ label = "Discord", emoji = "💬", url = COMMUNITY_INVITE },
	}
	local buttonInputs = {}

	for idx, def in ipairs(buttonDefs) do
		local lblBox = makeInput(pages[2], "Btn " .. idx .. " Label", 26, def.label)
		local urlInp = makeInput(pages[2], "Btn " .. idx .. " URL (https://...)", 26, def.url)
		buttonInputs[idx] = { label = lblBox, url = urlInp, emoji = def.emoji }
	end

	local v2Btn, getV2, setV2 = makeToggle(pages[2], "Webhook V2 Buttons", true)
	local footerBox = makeInput(pages[2], "Custom Footer (blank = hidden)", 26, "")

	-- TAB 3: MEDIA & GIF
	local gifUrlBox = makeInput(pages[3], "GIF Link (.gif / Tenor / Giphy https://...)", 28, "")
	local avatarUrlBox = makeInput(pages[3], "Avatar Link (https://... or rbxassetid://)", 28, "")
	local thumbUrlBox = makeInput(pages[3], "Thumbnail Link (https://...)", 28, "")
	local bgUrlBox = makeInput(pages[3], "Panel BG Link (rbxassetid:// or https://)", 28, "")
	local linkStatus = Instance.new("TextLabel")
	linkStatus.Size = UDim2.new(1, -6, 0, 22)
	linkStatus.BackgroundTransparency = 1
	linkStatus.Text = "All https:// links validated automatically."
	linkStatus.TextColor3 = theme.Muted
	linkStatus.Font = Enum.Font.Gotham
	linkStatus.TextSize = 11
	linkStatus.TextXAlignment = Enum.TextXAlignment.Left
	linkStatus.ZIndex = 4
	linkStatus.Parent = pages[3]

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

	local function buildPayloads()
		local _, hexInt = parseColor(colorBox.Text)
		local botName = (botNameBox.Text ~= "" and botNameBox.Text) or "DISCORD BOT"
		local avUrl = isHttpsUrl(avatarUrlBox.Text)
		local thumbUrl = isHttpsUrl(thumbUrlBox.Text)
		local gifUrl = isHttpsUrl(gifUrlBox.Text)
		local footerTxt = trimStr(footerBox.Text)

		local actionButtons = {}
		for i = 1, #buttonInputs do
			local bLabel = trimStr(buttonInputs[i].label.Text)
			local bUrl = isHttpsUrl(buttonInputs[i].url.Text)
			if bLabel and bUrl then
				table.insert(actionButtons, {
					type = 2,
					style = 5,
					label = bLabel,
					url = bUrl,
				})
			end
		end

		local codeBlock = ""
		if trimStr(loaderBox.Text) then
			codeBlock = "\n```\n" .. loaderBox.Text .. "\n```"
		end

		local classicPayload = {
			username = botName,
			avatar_url = avUrl,
			content = gifUrl and (gifUrl .. codeBlock) or (codeBlock ~= "" and codeBlock or nil),
			embeds = {{
				title = trimStr(titleBox.Text),
				description = trimStr(descBox.Text),
				color = hexInt,
				thumbnail = thumbUrl and { url = thumbUrl } or nil,
				image = gifUrl and { url = gifUrl } or nil,
				footer = footerTxt and { text = footerTxt } or nil,
			}},
		}

		local containerChildren = {
			{
				type = 10,
				content = "## " .. ((trimStr(titleBox.Text)) or "DISCORD BOT") .. "\n" .. ((trimStr(descBox.Text)) or "") .. codeBlock,
			},
		}
		if gifUrl then
			table.insert(containerChildren, {
				type = 12,
				items = {{ media = { url = gifUrl } }},
			})
		end
		if #actionButtons > 0 then
			table.insert(containerChildren, {
				type = 1,
				components = actionButtons,
			})
		end
		if footerTxt then
			table.insert(containerChildren, {
				type = 10,
				content = "-# " .. footerTxt,
			})
		end

		local v2Payload = {
			username = botName,
			avatar_url = avUrl,
			flags = 32768, -- IS_COMPONENTS_V2
			components = {
				{
					type = 17, -- Container
					accent_color = hexInt,
					components = containerChildren,
				},
			},
		}

		return v2Payload, classicPayload
	end

	local copyJsonBtn
	copyJsonBtn = makeToolBtn("Copy Payload JSON", theme.InputBg, function()
		if not setclipboard then return end
		local v2Payload, classicPayload = buildPayloads()
		setclipboard(HttpService:JSONEncode(getV2() and v2Payload or classicPayload))
		copyJsonBtn.Text = "JSON Copied!"
		task.wait(1.2)
		copyJsonBtn.Text = "Copy Payload JSON"
	end)

	makeToolBtn("Reset Links to Default", theme.Accent, function()
		for i, def in ipairs(buttonDefs) do
			buttonInputs[i].label.Text = def.label
			buttonInputs[i].url.Text = def.url
		end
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
	previewBot.Size = UDim2.new(0, 200, 0, 18)
	previewBot.Position = UDim2.new(0, 52, 0, 36)
	previewBot.BackgroundTransparency = 1
	previewBot.Text = "DISCORD BOT"
	previewBot.TextColor3 = Color3.fromRGB(255, 255, 255)
	previewBot.Font = Enum.Font.GothamBold
	previewBot.TextSize = 13
	previewBot.TextXAlignment = Enum.TextXAlignment.Left
	previewBot.ZIndex = 3
	previewBot.Parent = rightPanel

	local embedCard = Instance.new("Frame")
	embedCard.Size = UDim2.new(1, -64, 0, 390)
	embedCard.Position = UDim2.new(0, 52, 0, 62)
	embedCard.BackgroundColor3 = theme.EmbedBg
	embedCard.BackgroundTransparency = 0.08
	embedCard.BorderSizePixel = 0
	embedCard.ZIndex = 3
	embedCard.Parent = rightPanel
	Instance.new("UICorner", embedCard).CornerRadius = UDim.new(0, 6)

	local accentStrip = Instance.new("Frame")
	accentStrip.Size = UDim2.new(0, 4, 1, 0)
	accentStrip.BackgroundColor3 = Color3.fromRGB(241, 196, 15)
	accentStrip.BorderSizePixel = 0
	accentStrip.ZIndex = 4
	accentStrip.Parent = embedCard

	local previewTitle = Instance.new("TextLabel")
	previewTitle.Size = UDim2.new(1, -86, 0, 24)
	previewTitle.Position = UDim2.new(0, 14, 0, 10)
	previewTitle.BackgroundTransparency = 1
	previewTitle.Text = "KerrHub • Ready"
	previewTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	previewTitle.Font = Enum.Font.GothamBold
	previewTitle.TextSize = 14
	previewTitle.TextXAlignment = Enum.TextXAlignment.Left
	previewTitle.ZIndex = 4
	previewTitle.Parent = embedCard

	local previewThumb = Instance.new("ImageLabel")
	previewThumb.Size = UDim2.new(0, 54, 0, 54)
	previewThumb.Position = UDim2.new(1, -66, 0, 10)
	previewThumb.BackgroundColor3 = theme.InputBg
	previewThumb.Image = ""
	previewThumb.Visible = false
	previewThumb.ScaleType = Enum.ScaleType.Crop
	previewThumb.ZIndex = 4
	previewThumb.Parent = embedCard
	Instance.new("UICorner", previewThumb).CornerRadius = UDim.new(0, 4)

	local previewDesc = Instance.new("TextLabel")
	previewDesc.Size = UDim2.new(1, -24, 0, 46)
	previewDesc.Position = UDim2.new(0, 14, 0, 38)
	previewDesc.BackgroundTransparency = 1
	previewDesc.Text = ""
	previewDesc.TextColor3 = Color3.fromRGB(218, 222, 228)
	previewDesc.Font = Enum.Font.Gotham
	previewDesc.TextSize = 12
	previewDesc.TextWrapped = true
	previewDesc.TextXAlignment = Enum.TextXAlignment.Left
	previewDesc.TextYAlignment = Enum.TextYAlignment.Top
	previewDesc.ZIndex = 4
	previewDesc.Parent = embedCard

	local codeBoxPreview = Instance.new("Frame")
	codeBoxPreview.Size = UDim2.new(1, -28, 0, 62)
	codeBoxPreview.Position = UDim2.new(0, 14, 0, 92)
	codeBoxPreview.BackgroundColor3 = Color3.fromRGB(24, 25, 29)
	codeBoxPreview.ZIndex = 4
	codeBoxPreview.Parent = embedCard
	Instance.new("UICorner", codeBoxPreview).CornerRadius = UDim.new(0, 5)

	local codeTextPreview = Instance.new("TextLabel")
	codeTextPreview.Size = UDim2.new(1, -14, 1, -8)
	codeTextPreview.Position = UDim2.new(0, 7, 0, 4)
	codeTextPreview.BackgroundTransparency = 1
	codeTextPreview.Text = ""
	codeTextPreview.TextColor3 = Color3.fromRGB(215, 222, 232)
	codeTextPreview.Font = Enum.Font.Code
	codeTextPreview.TextSize = 11
	codeTextPreview.TextWrapped = true
	codeTextPreview.TextXAlignment = Enum.TextXAlignment.Left
	codeTextPreview.TextYAlignment = Enum.TextYAlignment.Top
	codeTextPreview.ZIndex = 5
	codeTextPreview.Parent = codeBoxPreview

	-- 2x2 Link Button Grid Preview
	local btnGrid = Instance.new("Frame")
	btnGrid.Size = UDim2.new(1, -28, 0, 76)
	btnGrid.Position = UDim2.new(0, 14, 0, 166)
	btnGrid.BackgroundTransparency = 1
	btnGrid.ZIndex = 4
	btnGrid.Parent = embedCard

	local btnGridLayout = Instance.new("UIGridLayout")
	btnGridLayout.CellSize = UDim2.new(0.48, 0, 0, 34)
	btnGridLayout.CellPadding = UDim2.new(0.04, 0, 0, 8)
	btnGridLayout.Parent = btnGrid

	local previewBtnRefs = {}
	for i = 1, 4 do
		local b = Instance.new("TextButton")
		b.BackgroundColor3 = Color3.fromRGB(58, 60, 66)
		b.Text = ""
		b.TextColor3 = Color3.fromRGB(245, 246, 250)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 11
		b.ZIndex = 5
		b.Parent = btnGrid
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 5)
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(95, 99, 108)
		stroke.Thickness = 1
		stroke.Parent = b
		previewBtnRefs[i] = b
		b.MouseButton1Click:Connect(function()
			local url = trimStr(buttonInputs[i].url.Text)
			if url and setclipboard then
				setclipboard(url)
				b.Text = "Copied URL!"
				task.wait(0.8)
			end
		end)
	end

	local previewGifTag = Instance.new("TextLabel")
	previewGifTag.Size = UDim2.new(1, -28, 0, 42)
	previewGifTag.Position = UDim2.new(0, 14, 0, 254)
	previewGifTag.BackgroundColor3 = theme.InputBg
	previewGifTag.Text = ""
	previewGifTag.Visible = false
	previewGifTag.TextColor3 = Color3.fromRGB(210, 230, 255)
	previewGifTag.Font = Enum.Font.GothamBold
	previewGifTag.TextSize = 10
	previewGifTag.TextWrapped = true
	previewGifTag.ZIndex = 4
	previewGifTag.Parent = embedCard
	Instance.new("UICorner", previewGifTag).CornerRadius = UDim.new(0, 4)

	local previewFooter = Instance.new("TextLabel")
	previewFooter.Size = UDim2.new(1, -24, 0, 20)
	previewFooter.Position = UDim2.new(0, 14, 1, -28)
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
		sendBtn.BackgroundColor3 = theme.Accent
		inviteBtn.BackgroundColor3 = theme.Accent
		toggleBtn.BackgroundColor3 = theme.Accent
		avatar.BackgroundColor3 = theme.Accent
		resizeGrip.BackgroundColor3 = theme.Accent
		titleLabel.TextColor3 = theme.Text
		previewTag.TextColor3 = theme.Muted
		linkStatus.TextColor3 = theme.Muted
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

	-- Live Preview Sync
	local function syncPreview()
		local bName = (botNameBox.Text ~= "" and botNameBox.Text) or "DISCORD BOT"
		previewBot.Text = bName
		avatarTxt.Text = string.upper(string.sub(bName, 1, 2))

		local avPreview = isRobloxImage(avatarUrlBox.Text)
		avatar.Image = avPreview or ""
		avatarTxt.Visible = (avPreview == nil)

		local bgPreview = isRobloxImage(bgUrlBox.Text)
		mainBgImage.Image = bgPreview or ""
		previewBgImage.Image = bgPreview or ""

		local thumbPreview = isRobloxImage(thumbUrlBox.Text)
		previewThumb.Image = thumbPreview or ""
		previewThumb.Visible = (thumbPreview ~= nil)

		local c3 = parseColor(colorBox.Text)
		liveColorBox2D.BackgroundColor3 = c3
		accentStrip.BackgroundColor3 = c3

		previewTitle.Text = (titleBox.Text ~= "" and titleBox.Text) or "DISCORD BOT"
		previewDesc.Text = descBox.Text
		codeTextPreview.Text = loaderBox.Text
		codeBoxPreview.Visible = (trimStr(loaderBox.Text) ~= nil)

		local badUrls = {}
		for i = 1, #buttonInputs do
			local bLabel = trimStr(buttonInputs[i].label.Text) or ("Link " .. i)
			local bUrl = isHttpsUrl(buttonInputs[i].url.Text)
			local ref = previewBtnRefs[i]
			ref.Text = buttonInputs[i].emoji .. " " .. bLabel .. (bUrl and " ↗" or "")
			ref.Visible = (trimStr(buttonInputs[i].label.Text) ~= nil or trimStr(buttonInputs[i].url.Text) ~= nil)
			if trimStr(buttonInputs[i].url.Text) and not bUrl then
				table.insert(badUrls, "Btn " .. i)
			end
		end

		local gifLink = isHttpsUrl(gifUrlBox.Text)
		if gifLink then
			previewGifTag.Visible = true
			previewGifTag.Text = "[GIF] " .. gifLink
		else
			previewGifTag.Visible = false
			previewGifTag.Text = ""
		end

		local footerTxt = trimStr(footerBox.Text)
		previewFooter.Text = footerTxt or ""
		previewFooter.Visible = (footerTxt ~= nil)

		if #badUrls > 0 then
			linkStatus.Text = "Use https:// on: " .. table.concat(badUrls, ", ")
			linkStatus.TextColor3 = Color3.fromRGB(237, 66, 69)
		else
			linkStatus.Text = "Links valid. Click preview buttons to copy URL."
			linkStatus.TextColor3 = theme.Muted
		end
	end

	for _, box in ipairs(allInputs) do
		box:GetPropertyChangedSignal("Text"):Connect(syncPreview)
	end
	syncPreview()

	inviteBtn.MouseButton1Click:Connect(function()
		if setclipboard then
			setclipboard(COMMUNITY_INVITE)
			inviteBtn.Text = "Copied!"
			task.wait(1.2)
			inviteBtn.Text = "Copy Discord"
		end
	end)

	-- Send with Components V2 + Classic Fallback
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
		sendBtn.Text = "Sending..."

		local v2Payload, classicPayload = buildPayloads()
		local primaryBody = HttpService:JSONEncode(getV2() and v2Payload or classicPayload)
		local ok, code = httpPost(targetUrl, primaryBody)

		if not ok and getV2() then
			ok, code = httpPost(targetUrl, HttpService:JSONEncode(classicPayload))
		end

		sendBtn.Text = ok and ("Sent! (" .. tostring(code) .. ")") or ("Failed: " .. tostring(code))
		task.wait(2)
		sendBtn.Text = "Send to Discord Server"
	end)
end

buildDiscordBotUI()
