-- DISCORD BOT - Clean, Working Resizable Webhook Builder + 2D Color Picker + Toggle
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
		Muted = Color3.fromRGB(155, 162, 176),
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
	red = "ED4245", green = "57F287", blue = "5865F2", yellow = "FEE75C",
	orange = "E67E22", purple = "9B59B6", pink = "EB459E", cyan = "00D4FF", white = "FFFFFF",
}
local SWATCH_HEXES = { "5865F2", "57F287", "FEE75C", "ED4245", "EB459E", "00D4FF", "E67E22", "9B59B6" }

local function sanitizeUrl(url)
	local t = (url or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if t == "" then return nil end
	if t:match("^rbxassetid://%d+$") or t:match("^https?://") then return t end
	return nil
end

local function parseFrameList(text)
	local frames = {}
	for token in (text or ""):gmatch("[^,%s]+") do
		if token:match("^rbxassetid://%d+$") then
			table.insert(frames, token)
		elseif token:match("^%d+$") then
			table.insert(frames, "rbxassetid://" .. token)
		end
	end
	return frames
end

local function parseColor(inputStr)
	local cleaned = string.lower((inputStr or ""):gsub("#", ""):gsub("%s+", ""))
	if COLOR_NAMES[cleaned] then cleaned = COLOR_NAMES[cleaned] end
	if #cleaned == 6 and tonumber(cleaned, 16) then
		return Color3.fromHex(cleaned), tonumber(cleaned, 16)
	end
	return Color3.fromRGB(88, 101, 242), 0x5865F2
end

local function color3ToHex(c)
	return string.format("%02X%02X%02X",
		math.clamp(math.floor(c.R * 255 + 0.5), 0, 255),
		math.clamp(math.floor(c.G * 255 + 0.5), 0, 255),
		math.clamp(math.floor(c.B * 255 + 0.5), 0, 255)
	)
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
	end
	return false, "Executor or ServerScript required"
end

local function makeDraggable(handle, target)
	local dragging, dragStart, startPos = false, nil, nil
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging, dragStart, startPos = true, input.Position, target.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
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
	toggleBtn.Size = UDim2.new(0, 128, 0, 34)
	toggleBtn.Position = UDim2.new(0, 14, 0, 14)
	toggleBtn.BackgroundColor3 = theme.Accent
	toggleBtn.Text = "DISCORD BOT"
	toggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	toggleBtn.Font = Enum.Font.GothamBlack
	toggleBtn.TextSize = 12
	toggleBtn.ZIndex = 30
	toggleBtn.Parent = gui
	Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(0, 8)
	makeDraggable(toggleBtn, toggleBtn)

	-- Main Window (no ClipsDescendants so grip/buttons never clip)
	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 760, 0, 440)
	main.Position = UDim2.new(0.5, -380, 0.5, -220)
	main.BackgroundColor3 = theme.WindowBg
	main.BorderSizePixel = 0
	main.Active = true
	main.ZIndex = 2
	main.Parent = gui
	Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(70, 76, 92)
	stroke.Thickness = 1
	stroke.Parent = main

	local mainBgImage = Instance.new("ImageLabel")
	mainBgImage.Size = UDim2.new(1, 0, 1, 0)
	mainBgImage.BackgroundTransparency = 1
	mainBgImage.Image = ""
	mainBgImage.ImageTransparency = 0.78
	mainBgImage.ScaleType = Enum.ScaleType.Crop
	mainBgImage.ZIndex = 1
	mainBgImage.Parent = main
	Instance.new("UICorner", mainBgImage).CornerRadius = UDim.new(0, 10)

	toggleBtn.MouseButton1Click:Connect(function()
		main.Visible = not main.Visible
	end)

	-- Top Bar
	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, 0, 0, 40)
	topBar.BackgroundColor3 = theme.PanelBg
	topBar.BackgroundTransparency = 0.1
	topBar.BorderSizePixel = 0
	topBar.ZIndex = 5
	topBar.Parent = main
	Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 10)
	makeDraggable(topBar, main)

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(0, 160, 1, 0)
	titleLbl.Position = UDim2.new(0, 14, 0, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = "DISCORD BOT"
	titleLbl.TextColor3 = theme.Text
	titleLbl.Font = Enum.Font.GothamBlack
	titleLbl.TextSize = 15
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.ZIndex = 6
	titleLbl.Parent = topBar

	local themeBtn = Instance.new("TextButton")
	themeBtn.Size = UDim2.new(0, 108, 0, 26)
	themeBtn.Position = UDim2.new(1, -284, 0.5, -13)
	themeBtn.BackgroundColor3 = theme.InputBg
	themeBtn.Text = "Theme: Dark"
	themeBtn.TextColor3 = theme.Text
	themeBtn.Font = Enum.Font.GothamBold
	themeBtn.TextSize = 11
	themeBtn.ZIndex = 6
	themeBtn.Parent = topBar
	Instance.new("UICorner", themeBtn).CornerRadius = UDim.new(0, 6)

	local inviteBtn = Instance.new("TextButton")
	inviteBtn.Size = UDim2.new(0, 94, 0, 26)
	inviteBtn.Position = UDim2.new(1, -170, 0.5, -13)
	inviteBtn.BackgroundColor3 = theme.Accent
	inviteBtn.Text = "Copy Discord"
	inviteBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	inviteBtn.Font = Enum.Font.GothamBold
	inviteBtn.TextSize = 11
	inviteBtn.ZIndex = 6
	inviteBtn.Parent = topBar
	Instance.new("UICorner", inviteBtn).CornerRadius = UDim.new(0, 6)

	local hideBtn = Instance.new("TextButton")
	hideBtn.Size = UDim2.new(0, 28, 0, 26)
	hideBtn.Position = UDim2.new(1, -68, 0.5, -13)
	hideBtn.BackgroundColor3 = Color3.fromRGB(60, 63, 75)
	hideBtn.Text = "-"
	hideBtn.TextColor3 = Color3.fromRGB(240, 240, 240)
	hideBtn.Font = Enum.Font.GothamBold
	hideBtn.TextSize = 16
	hideBtn.ZIndex = 6
	hideBtn.Parent = topBar
	Instance.new("UICorner", hideBtn).CornerRadius = UDim.new(0, 6)
	hideBtn.MouseButton1Click:Connect(function() main.Visible = false end)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 28, 0, 26)
	closeBtn.Position = UDim2.new(1, -34, 0.5, -13)
	closeBtn.BackgroundColor3 = Color3.fromRGB(165, 55, 65)
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 12
	closeBtn.ZIndex = 6
	closeBtn.Parent = topBar
	Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)
	closeBtn.MouseButton1Click:Connect(function() gui:Destroy() end)

	-- Left & Right Panels
	local leftPanel = Instance.new("Frame")
	leftPanel.Size = UDim2.new(0.5, -14, 1, -56)
	leftPanel.Position = UDim2.new(0, 10, 0, 48)
	leftPanel.BackgroundColor3 = theme.PanelBg
	leftPanel.BackgroundTransparency = 0.14
	leftPanel.BorderSizePixel = 0
	leftPanel.ZIndex = 4
	leftPanel.Parent = main
	Instance.new("UICorner", leftPanel).CornerRadius = UDim.new(0, 8)

	local rightPanel = Instance.new("Frame")
	rightPanel.Size = UDim2.new(0.5, -14, 1, -56)
	rightPanel.Position = UDim2.new(0.5, 4, 0, 48)
	rightPanel.BackgroundColor3 = theme.PreviewBg
	rightPanel.BackgroundTransparency = 0.12
	rightPanel.BorderSizePixel = 0
	rightPanel.ZIndex = 4
	rightPanel.Parent = main
	Instance.new("UICorner", rightPanel).CornerRadius = UDim.new(0, 8)

	local previewBgImage = Instance.new("ImageLabel")
	previewBgImage.Size = UDim2.new(1, 0, 1, 0)
	previewBgImage.BackgroundTransparency = 1
	previewBgImage.Image = ""
	previewBgImage.ImageTransparency = 0.65
	previewBgImage.ScaleType = Enum.ScaleType.Crop
	previewBgImage.ZIndex = 5
	previewBgImage.Parent = rightPanel
	Instance.new("UICorner", previewBgImage).CornerRadius = UDim.new(0, 8)

	-- Tabs
	local tabBar = Instance.new("Frame")
	tabBar.Size = UDim2.new(1, -12, 0, 28)
	tabBar.Position = UDim2.new(0, 6, 0, 6)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 6
	tabBar.Parent = leftPanel
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0, 4)
	tabLayout.Parent = tabBar

	local tabNames = { "Builder", "Color", "Links/GIF", "Fields", "Logs" }
	local tabBtns, pages = {}, {}
	for i, name in ipairs(tabNames) do
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.2, -3.2, 1, 0)
		btn.BackgroundColor3 = (i == 1) and theme.Accent or theme.InputBg
		btn.Text = name
		btn.TextColor3 = theme.Text
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 10
		btn.ZIndex = 6
		btn.Parent = tabBar
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
		tabBtns[i] = btn

		local page = Instance.new("ScrollingFrame")
		page.Size = UDim2.new(1, -12, 1, -92)
		page.Position = UDim2.new(0, 6, 0, 40)
		page.BackgroundTransparency = 1
		page.BorderSizePixel = 0
		page.ScrollBarThickness = 4
		page.CanvasSize = UDim2.new(0, 0, 0, 380)
		page.Visible = (i == 1)
		page.ZIndex = 6
		page.Parent = leftPanel

		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 6)
		layout.Parent = page
		layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			page.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 12)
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
		box.ZIndex = 7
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
		btn.ZIndex = 7
		btn.Parent = parentFrame
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
		return btn, function() return state end, function(v)
			state = v
			btn.Text = labelText .. ": " .. (state and "ON" or "OFF")
			btn.BackgroundColor3 = state and theme.Accent or theme.InputBg
		end
	end

	-- Tab 1: Builder
	local urlBox = makeInput(pages[1], "Webhook URL", 30, LOCK_WEBHOOK_URL and "Hook Connected (Locked)" or DEFAULT_WEBHOOK_URL)
	if LOCK_WEBHOOK_URL then
		urlBox.TextEditable = false
		urlBox.TextColor3 = Color3.fromRGB(87, 242, 135)
	end
	local botNameBox = makeInput(pages[1], "Bot Username", 30, "DISCORD BOT")
	local contentBox = makeInput(pages[1], "Message Content (optional)", 30, "")
	local titleBox = makeInput(pages[1], "Embed Title", 30, "")
	local descBox = makeInput(pages[1], "Embed Description...", 66, "")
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
	counterLbl.ZIndex = 7
	counterLbl.Parent = pages[1]

	-- Tab 2: 2D Color Picker
	local hue, sat, val = 0.64, 0.64, 0.95
	local colorBox = makeInput(pages[2], "Hex or Name (5865F2, red)", 30, "5865F2")

	local svSquare = Instance.new("ImageButton")
	svSquare.Size = UDim2.new(1, -6, 0, 118)
	svSquare.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
	svSquare.Text = ""
	svSquare.ZIndex = 7
	svSquare.Parent = pages[2]
	Instance.new("UICorner", svSquare).CornerRadius = UDim.new(0, 6)

	local satGrad = Instance.new("UIGradient")
	satGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	satGrad.Parent = svSquare

	local valOverlay = Instance.new("Frame")
	valOverlay.Size = UDim2.new(1, 0, 1, 0)
	valOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
	valOverlay.BorderSizePixel = 0
	valOverlay.ZIndex = 8
	valOverlay.Parent = svSquare
	Instance.new("UICorner", valOverlay).CornerRadius = UDim.new(0, 6)
	local valGrad = Instance.new("UIGradient")
	valGrad.Rotation = 90
	valGrad.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
	valGrad.Parent = valOverlay

	local svCursor = Instance.new("Frame")
	svCursor.Size = UDim2.new(0, 12, 0, 12)
	svCursor.AnchorPoint = Vector2.new(0.5, 0.5)
	svCursor.Position = UDim2.new(sat, 0, 1 - val, 0)
	svCursor.BackgroundColor3 = Color3.new(1, 1, 1)
	svCursor.ZIndex = 9
	svCursor.Parent = svSquare
	Instance.new("UICorner", svCursor).CornerRadius = UDim.new(1, 0)
	Instance.new("UIStroke", svCursor).Thickness = 2

	local hueBar = Instance.new("ImageButton")
	hueBar.Size = UDim2.new(1, -6, 0, 20)
	hueBar.BackgroundColor3 = Color3.new(1, 1, 1)
	hueBar.Text = ""
	hueBar.ZIndex = 7
	hueBar.Parent = pages[2]
	Instance.new("UICorner", hueBar).CornerRadius = UDim.new(0, 6)
	local hueGrad = Instance.new("UIGradient")
	hueGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)),
		ColorSequenceKeypoint.new(0.2, Color3.fromHSV(0.2, 1, 1)),
		ColorSequenceKeypoint.new(0.4, Color3.fromHSV(0.4, 1, 1)),
		ColorSequenceKeypoint.new(0.6, Color3.fromHSV(0.6, 1, 1)),
		ColorSequenceKeypoint.new(0.8, Color3.fromHSV(0.8, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)),
	})
	hueGrad.Parent = hueBar

	local liveColorPreview = Instance.new("Frame")
	liveColorPreview.Size = UDim2.new(1, -6, 0, 26)
	liveColorPreview.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	liveColorPreview.ZIndex = 7
	liveColorPreview.Parent = pages[2]
	Instance.new("UICorner", liveColorPreview).CornerRadius = UDim.new(0, 6)

	local swatchRow = Instance.new("Frame")
	swatchRow.Size = UDim2.new(1, -6, 0, 24)
	swatchRow.BackgroundTransparency = 1
	swatchRow.ZIndex = 7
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
		sw.ZIndex = 7
		sw.Parent = swatchRow
		Instance.new("UICorner", sw).CornerRadius = UDim.new(0, 5)
		sw.MouseButton1Click:Connect(function() colorBox.Text = hex end)
	end

	-- Tab 3: Links & GIF
	local titleUrlBox = makeInput(pages[3], "Title Link URL (https://...)", 30, "")
	local authorUrlBox = makeInput(pages[3], "Author Link URL (https://...)", 30, "")
	local avatarUrlBox = makeInput(pages[3], "Avatar URL (optional)", 30, "")
	local gifFramesBox = makeInput(pages[3], "GIF Frames (rbxassetid://1,2,3)", 30, "")
	local bgUrlBox = makeInput(pages[3], "2D BG Image / rbxassetid://", 30, "")
	local thumbBox = makeInput(pages[3], "Thumbnail URL (optional)", 30, "")
	local imageBox = makeInput(pages[3], "Banner Image URL (optional)", 30, "")
	local animIconBtn, getAnimIcon, setAnimIcon = makeToggle(pages[3], "Animate Icon Badge", true)
	animIconBtn.MouseButton1Click:Connect(function() setAnimIcon(not getAnimIcon()) end)

	-- Tab 4: Fields & Mentions
	local authorBox = makeInput(pages[4], "Author Name (optional)", 30, "")
	local f1Name = makeInput(pages[4], "Field 1 Name", 30, "")
	local f1Val = makeInput(pages[4], "Field 1 Value", 30, "")
	local f2Name = makeInput(pages[4], "Field 2 Name", 30, "")
	local f2Val = makeInput(pages[4], "Field 2 Value", 30, "")
	local mentionIdBox = makeInput(pages[4], "Role/User ID Ping (optional)", 30, "")
	local footerBox = makeInput(pages[4], "Custom Footer (blank = none)", 30, "")
	local inlineBtn, getInline, setInline = makeToggle(pages[4], "Fields Inline", true)
	inlineBtn.MouseButton1Click:Connect(function() setInline(not getInline()) end)
	local tsBtn, getTs, setTs = makeToggle(pages[4], "Include Timestamp", false)
	tsBtn.MouseButton1Click:Connect(function() setTs(not getTs()) end)
	local everyoneBtn, getEveryone, setEveryone = makeToggle(pages[4], "Ping @everyone", false)
	everyoneBtn.MouseButton1Click:Connect(function() setEveryone(not getEveryone()) end)

	-- Tab 5: Logs & JSON
	local copyJsonBtn = Instance.new("TextButton")
	copyJsonBtn.Size = UDim2.new(1, -6, 0, 30)
	copyJsonBtn.BackgroundColor3 = theme.InputBg
	copyJsonBtn.Text = "Copy Payload JSON"
	copyJsonBtn.TextColor3 = theme.Text
	copyJsonBtn.Font = Enum.Font.GothamBold
	copyJsonBtn.TextSize = 11
	copyJsonBtn.ZIndex = 7
	copyJsonBtn.Parent = pages[5]
	Instance.new("UICorner", copyJsonBtn).CornerRadius = UDim.new(0, 6)

	local clearBtn = Instance.new("TextButton")
	clearBtn.Size = UDim2.new(1, -6, 0, 30)
	clearBtn.BackgroundColor3 = Color3.fromRGB(70, 74, 88)
	clearBtn.Text = "Clear Form"
	clearBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	clearBtn.Font = Enum.Font.GothamBold
	clearBtn.TextSize = 11
	clearBtn.ZIndex = 7
	clearBtn.Parent = pages[5]
	Instance.new("UICorner", clearBtn).CornerRadius = UDim.new(0, 6)

	local logBox = Instance.new("TextLabel")
	logBox.Size = UDim2.new(1, -6, 0, 160)
	logBox.BackgroundColor3 = theme.InputBg
	logBox.Text = "Ready."
	logBox.TextColor3 = theme.Muted
	logBox.Font = Enum.Font.Code
	logBox.TextSize = 11
	logBox.TextWrapped = true
	logBox.TextXAlignment = Enum.TextXAlignment.Left
	logBox.TextYAlignment = Enum.TextYAlignment.Top
	logBox.ZIndex = 7
	logBox.Parent = pages[5]
	Instance.new("UICorner", logBox).CornerRadius = UDim.new(0, 6)
	local lp = Instance.new("UIPadding", logBox)
	lp.PaddingLeft, lp.PaddingTop = UDim.new(0, 8), UDim.new(0, 6)

	local logs = {}
	local function pushLog(msg)
		table.insert(logs, 1, os.date("%H:%M:%S") .. " " .. msg)
		if #logs > 8 then table.remove(logs) end
		logBox.Text = table.concat(logs, "\n")
	end

	-- Send Button (always anchored at bottom of leftPanel)
	local sendBtn = Instance.new("TextButton")
	sendBtn.Size = UDim2.new(1, -12, 0, 38)
	sendBtn.Position = UDim2.new(0, 6, 1, -44)
	sendBtn.BackgroundColor3 = theme.Accent
	sendBtn.Text = "Send to Discord Server"
	sendBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	sendBtn.Font = Enum.Font.GothamBold
	sendBtn.TextSize = 13
	sendBtn.ZIndex = 8
	sendBtn.Parent = leftPanel
	Instance.new("UICorner", sendBtn).CornerRadius = UDim.new(0, 6)

	-- Right Panel: 2D Live Preview (all elements above previewBgImage)
	local previewTag = Instance.new("TextLabel")
	previewTag.Size = UDim2.new(1, -16, 0, 22)
	previewTag.Position = UDim2.new(0, 10, 0, 8)
	previewTag.BackgroundTransparency = 1
	previewTag.Text = "LIVE 2D PREVIEW"
	previewTag.TextColor3 = theme.Muted
	previewTag.Font = Enum.Font.GothamBold
	previewTag.TextSize = 11
	previewTag.TextXAlignment = Enum.TextXAlignment.Left
	previewTag.ZIndex = 8
	previewTag.Parent = rightPanel

	local avatar = Instance.new("ImageLabel")
	avatar.Size = UDim2.new(0, 36, 0, 36)
	avatar.Position = UDim2.new(0, 10, 0, 36)
	avatar.BackgroundColor3 = theme.Accent
	avatar.Image = ""
	avatar.ScaleType = Enum.ScaleType.Crop
	avatar.ZIndex = 8
	avatar.Parent = rightPanel
	Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)

	local avatarTxt = Instance.new("TextLabel")
	avatarTxt.Size = UDim2.new(1, 0, 1, 0)
	avatarTxt.BackgroundTransparency = 1
	avatarTxt.Text = "DB"
	avatarTxt.TextColor3 = Color3.fromRGB(255, 255, 255)
	avatarTxt.Font = Enum.Font.GothamBold
	avatarTxt.TextSize = 12
	avatarTxt.ZIndex = 9
	avatarTxt.Parent = avatar

	local previewBot = Instance.new("TextLabel")
	previewBot.Size = UDim2.new(1, -60, 0, 18)
	previewBot.Position = UDim2.new(0, 54, 0, 36)
	previewBot.BackgroundTransparency = 1
	previewBot.Text = "DISCORD BOT"
	previewBot.TextColor3 = Color3.fromRGB(255, 255, 255)
	previewBot.Font = Enum.Font.GothamBold
	previewBot.TextSize = 13
	previewBot.TextXAlignment = Enum.TextXAlignment.Left
	previewBot.ZIndex = 8
	previewBot.Parent = rightPanel

	local previewContent = Instance.new("TextLabel")
	previewContent.Size = UDim2.new(1, -64, 0, 22)
	previewContent.Position = UDim2.new(0, 54, 0, 56)
	previewContent.BackgroundTransparency = 1
	previewContent.Text = ""
	previewContent.TextColor3 = Color3.fromRGB(230, 232, 236)
	previewContent.Font = Enum.Font.Gotham
	previewContent.TextSize = 12
	previewContent.TextWrapped = true
	previewContent.TextXAlignment = Enum.TextXAlignment.Left
	previewContent.ZIndex = 8
	previewContent.Parent = rightPanel

	local embedCard = Instance.new("Frame")
	embedCard.Size = UDim2.new(1, -66, 1, -104)
	embedCard.Position = UDim2.new(0, 54, 0, 86)
	embedCard.BackgroundColor3 = theme.EmbedBg
	embedCard.BackgroundTransparency = 0.08
	embedCard.BorderSizePixel = 0
	embedCard.ZIndex = 8
	embedCard.Parent = rightPanel
	Instance.new("UICorner", embedCard).CornerRadius = UDim.new(0, 5)

	local accentStrip = Instance.new("Frame")
	accentStrip.Size = UDim2.new(0, 4, 1, 0)
	accentStrip.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	accentStrip.BorderSizePixel = 0
	accentStrip.ZIndex = 9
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
	previewAuthor.ZIndex = 9
	previewAuthor.Parent = embedCard

	local previewTitle = Instance.new("TextLabel")
	previewTitle.Size = UDim2.new(1, -18, 0, 22)
	previewTitle.Position = UDim2.new(0, 12, 0, 26)
	previewTitle.BackgroundTransparency = 1
	previewTitle.Text = "Embed Title"
	previewTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	previewTitle.Font = Enum.Font.GothamBold
	previewTitle.TextSize = 14
	previewTitle.TextWrapped = true
	previewTitle.TextXAlignment = Enum.TextXAlignment.Left
	previewTitle.ZIndex = 9
	previewTitle.Parent = embedCard

	local previewDesc = Instance.new("TextLabel")
	previewDesc.Size = UDim2.new(1, -18, 0, 110)
	previewDesc.Position = UDim2.new(0, 12, 0, 52)
	previewDesc.BackgroundTransparency = 1
	previewDesc.Text = "Live 2D preview updates as you type."
	previewDesc.TextColor3 = Color3.fromRGB(218, 222, 228)
	previewDesc.Font = Enum.Font.Gotham
	previewDesc.TextSize = 12
	previewDesc.TextWrapped = true
	previewDesc.TextXAlignment = Enum.TextXAlignment.Left
	previewDesc.TextYAlignment = Enum.TextYAlignment.Top
	previewDesc.ZIndex = 9
	previewDesc.Parent = embedCard

	local previewFields = Instance.new("TextLabel")
	previewFields.Size = UDim2.new(1, -18, 0, 64)
	previewFields.Position = UDim2.new(0, 12, 0, 168)
	previewFields.BackgroundTransparency = 1
	previewFields.Text = ""
	previewFields.TextColor3 = Color3.fromRGB(200, 206, 216)
	previewFields.Font = Enum.Font.Gotham
	previewFields.TextSize = 11
	previewFields.TextWrapped = true
	previewFields.TextXAlignment = Enum.TextXAlignment.Left
	previewFields.TextYAlignment = Enum.TextYAlignment.Top
	previewFields.ZIndex = 9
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
	previewFooter.ZIndex = 9
	previewFooter.Parent = embedCard

	-- Resize Grip
	local resizeGrip = Instance.new("TextButton")
	resizeGrip.Size = UDim2.new(0, 24, 0, 24)
	resizeGrip.Position = UDim2.new(1, -24, 1, -24)
	resizeGrip.BackgroundColor3 = theme.Accent
	resizeGrip.Text = "◢"
	resizeGrip.TextColor3 = Color3.fromRGB(255, 255, 255)
	resizeGrip.Font = Enum.Font.GothamBold
	resizeGrip.TextSize = 13
	resizeGrip.ZIndex = 25
	resizeGrip.Parent = main
	Instance.new("UICorner", resizeGrip).CornerRadius = UDim.new(0, 6)

	do
		local resizing, resizeStart, startSize = false, nil, nil
		resizeGrip.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				resizing, resizeStart, startSize = true, input.Position, main.Size
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if resizing and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local d = input.Position - resizeStart
				main.Size = UDim2.new(0, math.clamp(startSize.X.Offset + d.X, 520, 1200), 0, math.clamp(startSize.Y.Offset + d.Y, 330, 800))
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				resizing = false
			end
		end)
	end

	-- Color Picker Logic
	local syncingColor = false
	local function applyHSV()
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
		local dragSV, dragHue = false, false
		local function updateSV(pos)
			sat = math.clamp((pos.X - svSquare.AbsolutePosition.X) / math.max(svSquare.AbsoluteSize.X, 1), 0, 1)
			val = 1 - math.clamp((pos.Y - svSquare.AbsolutePosition.Y) / math.max(svSquare.AbsoluteSize.Y, 1), 0, 1)
			applyHSV()
		end
		local function updateHue(pos)
			hue = math.clamp((pos.X - hueBar.AbsolutePosition.X) / math.max(hueBar.AbsoluteSize.X, 1), 0, 1)
			applyHSV()
		end
		svSquare.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragSV = true; updateSV(input.Position)
			end
		end)
		hueBar.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragHue = true; updateHue(input.Position)
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
				if dragSV then updateSV(input.Position) elseif dragHue then updateHue(input.Position) end
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragSV, dragHue = false, false
			end
		end)
	end

	-- Theme Switcher
	themeBtn.MouseButton1Click:Connect(function()
		themeIdx = (themeIdx % #themeOrder) + 1
		theme = THEMES[themeOrder[themeIdx]]
		main.BackgroundColor3, topBar.BackgroundColor3, leftPanel.BackgroundColor3 = theme.WindowBg, theme.PanelBg, theme.PanelBg
		rightPanel.BackgroundColor3, embedCard.BackgroundColor3 = theme.PreviewBg, theme.EmbedBg
		sendBtn.BackgroundColor3, inviteBtn.BackgroundColor3, toggleBtn.BackgroundColor3, resizeGrip.BackgroundColor3 = theme.Accent, theme.Accent, theme.Accent, theme.Accent
		titleLbl.TextColor3, previewTag.TextColor3 = theme.Text, theme.Muted
		themeBtn.BackgroundColor3, themeBtn.TextColor3 = theme.InputBg, theme.Text
		themeBtn.Text = "Theme: " .. themeOrder[themeIdx]:match("%S+$")
		for _, box in ipairs(allInputs) do
			if box ~= urlBox or not LOCK_WEBHOOK_URL then
				box.BackgroundColor3, box.TextColor3, box.PlaceholderColor3 = theme.InputBg, theme.Text, theme.Muted
			end
		end
		switchTab(activeTab)
	end)

	local function buildPrefix()
		local p = {}
		if getEveryone() then table.insert(p, "@everyone") end
		local id = (mentionIdBox.Text or ""):gsub("%D", "")
		if id ~= "" then table.insert(p, "<@" .. id .. ">") end
		return (#p > 0) and (table.concat(p, " ") .. " ") or ""
	end

	local gifFrames = {}
	local function syncPreview()
		local bName = (botNameBox.Text ~= "" and botNameBox.Text) or "DISCORD BOT"
		previewBot.Text = bName
		avatarTxt.Text = string.upper(string.sub(bName, 1, 2))

		gifFrames = parseFrameList(gifFramesBox.Text)
		local av = sanitizeUrl(avatarUrlBox.Text)
		if #gifFrames == 0 then
			avatar.Image = av or ""
			avatarTxt.Visible = (av == nil)
		else
			avatarTxt.Visible = false
		end

		local bg = sanitizeUrl(bgUrlBox.Text)
		mainBgImage.Image = bg or ""
		previewBgImage.Image = bg or ""

		local c3 = parseColor(colorBox.Text)
		if not syncingColor then
			hue, sat, val = Color3.toHSV(c3)
			svSquare.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
			svCursor.Position = UDim2.new(sat, 0, 1 - val, 0)
		end
		liveColorPreview.BackgroundColor3, accentStrip.BackgroundColor3 = c3, c3

		local combined = buildPrefix() .. contentBox.Text
		previewContent.Text = combined
		embedCard.Position = (combined ~= "") and UDim2.new(0, 54, 0, 84) or UDim2.new(0, 54, 0, 62)

		previewAuthor.Text = authorBox.Text
		previewTitle.Text = (titleBox.Text ~= "" and titleBox.Text) or "Embed Title"
		previewTitle.TextColor3 = sanitizeUrl(titleUrlBox.Text) and Color3.fromRGB(0, 168, 252) or Color3.fromRGB(255, 255, 255)
		counterLbl.Text = ("Desc: %d / 4096"):format(#descBox.Text)
		previewDesc.Text = (#descBox.Text > 0 and descBox.Text) or "Live 2D preview updates as you type."

		local fl = {}
		if f1Name.Text ~= "" or f1Val.Text ~= "" then table.insert(fl, f1Name.Text .. ": " .. f1Val.Text) end
		if f2Name.Text ~= "" or f2Val.Text ~= "" then table.insert(fl, f2Name.Text .. ": " .. f2Val.Text) end
		previewFields.Text = table.concat(fl, "\n")

		previewFooter.Text = footerBox.Text
		previewFooter.Visible = (footerBox.Text ~= "")
	end

	for _, box in ipairs(allInputs) do box:GetPropertyChangedSignal("Text"):Connect(syncPreview) end
	everyoneBtn.MouseButton1Click:Connect(syncPreview)
	syncPreview()

	local elapsed, fIdx = 0, 1
	local conn = RunService.Heartbeat:Connect(function(dt)
		if not gui.Parent then return end
		elapsed += dt
		if #gifFrames > 0 and elapsed >= 0.14 then
			elapsed = 0
			fIdx = (fIdx % #gifFrames) + 1
			avatar.Image = gifFrames[fIdx]
		end
		local s = getAnimIcon() and (1 + math.sin(os.clock() * 4) * 0.04) or 1
		avatar.Size = UDim2.new(0, 36 * s, 0, 36 * s)
	end)
	gui.Destroying:Connect(function() conn:Disconnect() end)

	local function buildPayload()
		local _, hexInt = parseColor(colorBox.Text)
		local fields = {}
		if f1Name.Text ~= "" and f1Val.Text ~= "" then table.insert(fields, { name = f1Name.Text, value = f1Val.Text, inline = getInline() }) end
		if f2Name.Text ~= "" and f2Val.Text ~= "" then table.insert(fields, { name = f2Name.Text, value = f2Val.Text, inline = getInline() }) end
		local combined = buildPrefix() .. contentBox.Text
		local thumb, banner = sanitizeUrl(thumbBox.Text), sanitizeUrl(imageBox.Text)
		return {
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
				thumbnail = thumb and { url = thumb } or nil,
				image = banner and { url = banner } or nil,
				footer = (footerBox.Text ~= "" and { text = footerBox.Text }) or nil,
				timestamp = getTs() and os.date("!%Y-%m-%dT%H:%M:%SZ") or nil,
			}},
		}
	end

	copyJsonBtn.MouseButton1Click:Connect(function()
		if not setclipboard then pushLog("Clipboard unavailable"); return end
		setclipboard(HttpService:JSONEncode(buildPayload()))
		copyJsonBtn.Text = "JSON Copied!"
		pushLog("Copied JSON")
		task.wait(1.2)
		copyJsonBtn.Text = "Copy Payload JSON"
	end)

	clearBtn.MouseButton1Click:Connect(function()
		for _, b in ipairs({ contentBox, titleBox, descBox, titleUrlBox, authorUrlBox, avatarUrlBox, gifFramesBox, bgUrlBox, thumbBox, imageBox, authorBox, f1Name, f1Val, f2Name, f2Val, mentionIdBox, footerBox }) do
			b.Text = ""
		end
		setEveryone(false); setTs(false)
		pushLog("Cleared")
	end)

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
			pushLog("ERR: Missing webhook URL")
			task.wait(1.5)
			sendBtn.Text = "Send to Discord Server"
			return
		end
		lastSent = now
		sendBtn.Text = "Sending..."
		local ok, status = sendHttpPost(targetUrl, HttpService:JSONEncode(buildPayload()))
		if ok then
			sendBtn.Text = "Sent! (" .. tostring(status) .. ")"
			pushLog("OK " .. tostring(status))
		else
			sendBtn.Text = "Failed: " .. tostring(status)
			pushLog("ERR " .. tostring(status))
		end
		task.wait(2)
		sendBtn.Text = "Send to Discord Server"
	end)
end

buildDiscordBotUI()
