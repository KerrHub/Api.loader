local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer

local KerrHubUI = {}
KerrHubUI.__index = KerrHubUI
KerrHubUI.Version = "1.1.0-public"

local function safeCall(fn, ...)
	if type(fn) ~= "function" then
		return false
	end
	return pcall(fn, ...)
end

local function getParentGui()
	if type(gethui) == "function" then
		local ok, hui = pcall(gethui)
		if ok and hui then
			return hui
		end
	end
	local ok, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok and coreGui then
		return coreGui
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
	return c
end

local function stroke(parent, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 1
	s.Transparency = transparency or 0
	s.Parent = parent
	return s
end

local function makeDraggable(frame, handle)
	local dragging = false
	local dragStart, startPos

	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = frame.Position
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			frame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

function KerrHubUI.new(opts)
	opts = opts or {}
	local self = setmetatable({}, KerrHubUI)

	self.Title = opts.Title or "KERRHUB"
	self.BuildText = opts.BuildText or ("build " .. KerrHubUI.Version)
	self.MaxNotifications = opts.MaxNotifications or 4
	self.ToggleKey = opts.ToggleKey or Enum.KeyCode.RightShift
	self._notifyOrder = 0
	self._connections = {}
	self._accentObjects = {}
	self._flags = {}
	self._activeTab = nil

	self.Theme = {
		Backdrop = Color3.fromRGB(22, 19, 30),
		Sidebar = Color3.fromRGB(26, 22, 36),
		Panel = Color3.fromRGB(33, 28, 46),
		Card = Color3.fromRGB(38, 32, 52),
		ControlBg = Color3.fromRGB(54, 45, 74),
		Accent = opts.Accent or Color3.fromRGB(139, 92, 246),
		AccentSoft = Color3.fromRGB(88, 56, 156),
		Text = Color3.fromRGB(238, 234, 248),
		Muted = Color3.fromRGB(154, 147, 173),
		Border = Color3.fromRGB(78, 66, 108),
		Online = Color3.fromRGB(52, 211, 153),
	}

	local parentGui = getParentGui()
	local guiName = opts.GuiName or ("KerrHubUI_" .. tostring(math.random(100000, 999999)))
	if opts.ReplaceExisting and parentGui:FindFirstChild(guiName) then
		parentGui[guiName]:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = guiName
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = parentGui
	self.Gui = screenGui

	-- Top-Right Notification Stack
	local notifyHolder = Instance.new("Frame")
	notifyHolder.Name = "NotifyHolder"
	notifyHolder.AnchorPoint = Vector2.new(1, 0)
	notifyHolder.Position = UDim2.new(1, -18, 0, 18)
	notifyHolder.Size = UDim2.fromOffset(315, 0)
	notifyHolder.AutomaticSize = Enum.AutomaticSize.Y
	notifyHolder.BackgroundTransparency = 1
	notifyHolder.ZIndex = 30
	notifyHolder.Parent = screenGui

	local notifyLayout = Instance.new("UIListLayout")
	notifyLayout.SortOrder = Enum.SortOrder.LayoutOrder
	notifyLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	notifyLayout.Padding = UDim.new(0, 8)
	notifyLayout.Parent = notifyHolder
	self.NotifyHolder = notifyHolder

	-- Main Window
	local main = Instance.new("Frame")
	main.Name = "MainWindow"
	main.Size = UDim2.fromOffset(780, 480)
	main.Position = UDim2.new(0.5, -390, 0.5, -240)
	main.BackgroundColor3 = self.Theme.Backdrop
	main.BackgroundTransparency = 0.08
	main.BorderSizePixel = 0
	main.Parent = screenGui
	corner(main, 14)
	stroke(main, self.Theme.Border, 1, 0.25)

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = opts.Scale or 1
	uiScale.Parent = main
	self.Scale = uiScale

	-- Sidebar
	local sidebar = Instance.new("Frame")
	sidebar.Size = UDim2.new(0, 195, 1, 0)
	sidebar.BackgroundColor3 = self.Theme.Sidebar
	sidebar.BorderSizePixel = 0
	sidebar.Parent = main
	corner(sidebar, 14)

	local brandLbl = Instance.new("TextLabel")
	brandLbl.Size = UDim2.new(1, -24, 0, 32)
	brandLbl.Position = UDim2.fromOffset(18, 22)
	brandLbl.BackgroundTransparency = 1
	brandLbl.TextXAlignment = Enum.TextXAlignment.Left
	brandLbl.Font = Enum.Font.GothamBold
	brandLbl.TextSize = 18
	brandLbl.TextColor3 = self.Theme.Text
	brandLbl.Text = "☾  " .. self.Title
	brandLbl.Parent = sidebar

	local tabHolder = Instance.new("Frame")
	tabHolder.Size = UDim2.new(1, -20, 1, -135)
	tabHolder.Position = UDim2.fromOffset(10, 72)
	tabHolder.BackgroundTransparency = 1
	tabHolder.Parent = sidebar

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.Padding = UDim.new(0, 6)
	tabLayout.Parent = tabHolder

	local statusDot = Instance.new("Frame")
	statusDot.Size = UDim2.fromOffset(8, 8)
	statusDot.Position = UDim2.new(0, 18, 1, -46)
	statusDot.BackgroundColor3 = self.Theme.Online
	statusDot.Parent = sidebar
	corner(statusDot, 99)
	self.StatusDot = statusDot

	local statusLbl = Instance.new("TextLabel")
	statusLbl.Size = UDim2.new(1, -36, 0, 18)
	statusLbl.Position = UDim2.new(0, 34, 1, -51)
	statusLbl.BackgroundTransparency = 1
	statusLbl.TextXAlignment = Enum.TextXAlignment.Left
	statusLbl.Font = Enum.Font.GothamMedium
	statusLbl.TextSize = 11
	statusLbl.TextColor3 = self.Theme.Text
	statusLbl.Text = "Ready"
	statusLbl.Parent = sidebar
	self.StatusLabel = statusLbl

	local buildLbl = Instance.new("TextLabel")
	buildLbl.Size = UDim2.new(1, -36, 0, 16)
	buildLbl.Position = UDim2.new(0, 18, 1, -30)
	buildLbl.BackgroundTransparency = 1
	buildLbl.TextXAlignment = Enum.TextXAlignment.Left
	buildLbl.Font = Enum.Font.Gotham
	buildLbl.TextSize = 10
	buildLbl.TextColor3 = self.Theme.Muted
	buildLbl.Text = self.BuildText
	buildLbl.Parent = sidebar

	-- Header
	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, -195, 0, 74)
	header.Position = UDim2.fromOffset(195, 0)
	header.BackgroundTransparency = 1
	header.Parent = main

	local pageTitle = Instance.new("TextLabel")
	pageTitle.Size = UDim2.new(1, -24, 0, 28)
	pageTitle.Position = UDim2.fromOffset(22, 16)
	pageTitle.BackgroundTransparency = 1
	pageTitle.TextXAlignment = Enum.TextXAlignment.Left
	pageTitle.Font = Enum.Font.GothamBold
	pageTitle.TextSize = 20
	pageTitle.TextColor3 = self.Theme.Text
	pageTitle.Text = "Tab"
	pageTitle.Parent = header

	local pageDesc = Instance.new("TextLabel")
	pageDesc.Size = UDim2.new(1, -24, 0, 18)
	pageDesc.Position = UDim2.fromOffset(22, 44)
	pageDesc.BackgroundTransparency = 1
	pageDesc.TextXAlignment = Enum.TextXAlignment.Left
	pageDesc.Font = Enum.Font.Gotham
	pageDesc.TextSize = 12
	pageDesc.TextColor3 = self.Theme.Muted
	pageDesc.Text = ""
	pageDesc.Parent = header

	local divider = Instance.new("Frame")
	divider.Size = UDim2.new(1, -195, 0, 1)
	divider.Position = UDim2.fromOffset(195, 74)
	divider.BackgroundColor3 = self.Theme.Border
	divider.BackgroundTransparency = 0.5
	divider.BorderSizePixel = 0
	divider.Parent = main

	makeDraggable(main, header)

	-- Content Area
	local content = Instance.new("Frame")
	content.Size = UDim2.new(1, -215, 1, -92)
	content.Position = UDim2.fromOffset(205, 84)
	content.BackgroundTransparency = 1
	content.Parent = main

	-- Mobile / Quick Toggle (Round Pill)
	local toggleBtn = Instance.new("TextButton")
	toggleBtn.Size = UDim2.fromOffset(92, 34)
	toggleBtn.Position = UDim2.new(0, 12, 0.5, -17)
	toggleBtn.BackgroundColor3 = self.Theme.Sidebar
	toggleBtn.TextColor3 = self.Theme.Text
	toggleBtn.Font = Enum.Font.GothamBold
	toggleBtn.TextSize = 11
	toggleBtn.Text = "Toggle UI"
	toggleBtn.Parent = screenGui
	corner(toggleBtn, 99)
	stroke(toggleBtn, self.Theme.Border, 1, 0.3)

	toggleBtn.MouseButton1Click:Connect(function()
		self:SetVisible(not main.Visible)
	end)

	table.insert(self._connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then return end
		if input.KeyCode == self.ToggleKey then
			self:SetVisible(not main.Visible)
		end
	end))

	self.Main = main
	self.TabHolder = tabHolder
	self.PageTitle = pageTitle
	self.PageDesc = pageDesc
	self.Content = content
	self.Tabs = {}

	return self
end

function KerrHubUI:_registerAccent(inst, prop)
	table.insert(self._accentObjects, { Instance = inst, Property = prop })
end

function KerrHubUI:SetAccent(color3)
	if typeof(color3) ~= "Color3" then return end
	self.Theme.Accent = color3
	self.Theme.AccentSoft = Color3.new(color3.R * 0.62, color3.G * 0.62, color3.B * 0.62)

	for i = #self._accentObjects, 1, -1 do
		local item = self._accentObjects[i]
		if item.Instance and item.Instance.Parent then
			item.Instance[item.Property] = color3
		else
			table.remove(self._accentObjects, i)
		end
	end

	if self._activeTab then
		self._activeTab.Bar.BackgroundColor3 = color3
		self._activeTab.Button.BackgroundColor3 = self.Theme.AccentSoft
	end
end

function KerrHubUI:SetVisible(visible)
	if self.Main then
		self.Main.Visible = not not visible
	end
end

function KerrHubUI:SetStatus(text, color)
	if self.StatusLabel then
		self.StatusLabel.Text = tostring(text or "")
	end
	if self.StatusDot and color then
		self.StatusDot.BackgroundColor3 = color
	end
end

function KerrHubUI:Destroy()
	for _, conn in ipairs(self._connections) do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(self._connections)
	table.clear(self._accentObjects)
	if self.Gui then
		self.Gui:Destroy()
	end
end

function KerrHubUI:ClearNotifications()
	if not self.NotifyHolder then return end
	for _, child in ipairs(self.NotifyHolder:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

function KerrHubUI:Notify(cfg)
	cfg = type(cfg) == "string" and { Title = "Notice", Text = cfg } or (cfg or {})
	local duration = cfg.Duration or 3.5
	local kind = cfg.Type or "info"

	local accentMap = {
		info = self.Theme.Accent,
		success = self.Theme.Online,
		warn = Color3.fromRGB(251, 191, 36),
		error = Color3.fromRGB(248, 113, 113),
	}
	local accent = cfg.Accent or accentMap[kind] or self.Theme.Accent

	local active = {}
	for _, child in ipairs(self.NotifyHolder:GetChildren()) do
		if child:IsA("Frame") then
			table.insert(active, child)
		end
	end
	table.sort(active, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	while #active >= self.MaxNotifications do
		local oldest = table.remove(active, 1)
		oldest:Destroy()
	end

	self._notifyOrder += 1

	local card = Instance.new("Frame")
	card.LayoutOrder = self._notifyOrder
	card.Size = UDim2.new(1, 0, 0, 66)
	card.Position = UDim2.fromOffset(340, 0)
	card.BackgroundColor3 = self.Theme.Panel
	card.BackgroundTransparency = 0.06
	card.BorderSizePixel = 0
	card.ClipsDescendants = true
	card.Parent = self.NotifyHolder
	corner(card, 10)
	stroke(card, self.Theme.Border, 1, 0.35)

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 4, 1, 0)
	bar.BackgroundColor3 = accent
	bar.BorderSizePixel = 0
	bar.Parent = card

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -48, 0, 20)
	title.Position = UDim2.fromOffset(14, 9)
	title.BackgroundTransparency = 1
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Font = Enum.Font.GothamBold
	title.TextSize = 13
	title.TextColor3 = self.Theme.Text
	title.Text = tostring(cfg.Title or self.Title)
	title.Parent = card

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.fromOffset(22, 22)
	closeBtn.Position = UDim2.new(1, -28, 0, 8)
	closeBtn.BackgroundTransparency = 1
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = self.Theme.Muted
	closeBtn.Text = "×"
	closeBtn.Parent = card

	local body = Instance.new("TextLabel")
	body.Size = UDim2.new(1, -26, 0, 28)
	body.Position = UDim2.fromOffset(14, 30)
	body.BackgroundTransparency = 1
	body.TextXAlignment = Enum.TextXAlignment.Left
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.TextWrapped = true
	body.Font = Enum.Font.Gotham
	body.TextSize = 11
	body.TextColor3 = self.Theme.Muted
	body.Text = tostring(cfg.Text or "")
	body.Parent = card

	local progressBg = Instance.new("Frame")
	progressBg.Size = UDim2.new(1, 0, 0, 2)
	progressBg.Position = UDim2.new(0, 0, 1, -2)
	progressBg.BackgroundColor3 = self.Theme.ControlBg
	progressBg.BorderSizePixel = 0
	progressBg.Parent = card

	local progress = Instance.new("Frame")
	progress.Size = UDim2.new(1, 0, 1, 0)
	progress.BackgroundColor3 = accent
	progress.BorderSizePixel = 0
	progress.Parent = progressBg

	local closed = false
	local function dismiss()
		if closed or not card.Parent then return end
		closed = true
		local outTween = TweenService:Create(card, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			BackgroundTransparency = 1,
		})
		outTween:Play()
		outTween.Completed:Wait()
		if card.Parent then
			card:Destroy()
		end
	end

	closeBtn.MouseButton1Click:Connect(function()
		task.spawn(dismiss)
	end)

	TweenService:Create(card, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(0, 0),
	}):Play()

	TweenService:Create(progress, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		Size = UDim2.new(0, 0, 1, 0),
	}):Play()

	task.delay(duration, dismiss)
end

-- Config Helpers
function KerrHubUI:GetConfig()
	local out = {}
	for flag, entry in pairs(self._flags) do
		if type(entry.Get) == "function" then
			out[flag] = entry.Get()
		end
	end
	return out
end

function KerrHubUI:ApplyConfig(tbl)
	if type(tbl) ~= "table" then return end
	for flag, value in pairs(tbl) do
		local entry = self._flags[flag]
		if entry and type(entry.Set) == "function" then
			pcall(entry.Set, value)
		end
	end
end

function KerrHubUI:SaveConfig(path)
	if type(writefile) ~= "function" then
		return false, "writefile unavailable"
	end
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(self:GetConfig())
	end)
	if not ok then
		return false, encoded
	end
	return pcall(writefile, tostring(path or "kerrhub_config.json"), encoded)
end

function KerrHubUI:LoadConfig(path)
	if type(isfile) == "function" and type(readfile) == "function" then
		local okExists, exists = pcall(isfile, tostring(path or "kerrhub_config.json"))
		if not okExists or not exists then
			return false, "config file not found"
		end
		local okRead, raw = pcall(readfile, tostring(path or "kerrhub_config.json"))
		if not okRead then
			return false, raw
		end
		local okDecode, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		if not okDecode then
			return false, decoded
		end
		self:ApplyConfig(decoded)
		return true
	end
	return false, "file API unavailable"
end

function KerrHubUI:CreateTab(cfg)
	cfg = type(cfg) == "string" and { Name = cfg } or (cfg or {})
	local name = cfg.Name or "Tab"
	local desc = cfg.Description or ""
	local icon = cfg.Icon or "•"

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 38)
	btn.BackgroundColor3 = self.Theme.Panel
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.Parent = self.TabHolder
	corner(btn, 9)

	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromOffset(3, 20)
	bar.Position = UDim2.new(0, 6, 0.5, -10)
	bar.BackgroundColor3 = self.Theme.Accent
	bar.Visible = false
	bar.Parent = btn
	corner(bar, 2)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -24, 1, 0)
	lbl.Position = UDim2.fromOffset(20, 0)
	lbl.BackgroundTransparency = 1
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Font = Enum.Font.GothamSemibold
	lbl.TextSize = 13
	lbl.TextColor3 = self.Theme.Muted
	lbl.Text = icon .. "   " .. name
	lbl.Parent = btn

	local page = Instance.new("Frame")
	page.Size = UDim2.fromScale(1, 1)
	page.BackgroundTransparency = 1
	page.Visible = false
	page.Parent = self.Content

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 14)
	layout.Parent = page

	local tab = { Name = name, Description = desc, Button = btn, Label = lbl, Bar = bar, Page = page }

	local function selectTab()
		for _, t in ipairs(self.Tabs) do
			t.Page.Visible = false
			t.Button.BackgroundTransparency = 1
			t.Label.TextColor3 = self.Theme.Muted
			t.Bar.Visible = false
		end
		page.Visible = true
		btn.BackgroundColor3 = self.Theme.AccentSoft
		btn.BackgroundTransparency = 0.55
		lbl.TextColor3 = self.Theme.Text
		bar.BackgroundColor3 = self.Theme.Accent
		bar.Visible = true
		self._activeTab = tab
		self.PageTitle.Text = name
		self.PageDesc.Text = desc
	end

	btn.MouseButton1Click:Connect(selectTab)
	table.insert(self.Tabs, tab)

	if #self.Tabs == 1 then
		selectTab()
	end

	return tab
end

function KerrHubUI:AddSectionCard(tab, title)
	local card = Instance.new("ScrollingFrame")
	card.Size = UDim2.new(0.5, -7, 1, 0)
	card.BackgroundColor3 = self.Theme.Card
	card.BackgroundTransparency = 0.25
	card.ScrollBarThickness = 3
	card.AutomaticCanvasSize = Enum.AutomaticSize.Y
	card.CanvasSize = UDim2.new(0, 0, 0, 0)
	card.BorderSizePixel = 0
	card.Parent = tab.Page
	corner(card, 12)
	stroke(card, self.Theme.Border, 1, 0.55)

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 16)
	pad.PaddingRight = UDim.new(0, 16)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.Parent = card

	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 12)
	list.Parent = card

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, 0, 0, 24)
	header.BackgroundTransparency = 1
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Font = Enum.Font.GothamBold
	header.TextSize = 14
	header.TextColor3 = self.Theme.Text
	header.Text = title
	header.Parent = card

	local section = { UI = self, Container = card }

	function section:AddLabel(text)
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 0, 0, 22)
		lbl.AutomaticSize = Enum.AutomaticSize.Y
		lbl.BackgroundTransparency = 1
		lbl.TextWrapped = true
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 12
		lbl.TextColor3 = self.UI.Theme.Muted
		lbl.Text = tostring(text or "")
		lbl.Parent = card
		return lbl
	end

	function section:AddSeparator()
		local line = Instance.new("Frame")
		line.Size = UDim2.new(1, 0, 0, 1)
		line.BackgroundColor3 = self.UI.Theme.Border
		line.BackgroundTransparency = 0.5
		line.BorderSizePixel = 0
		line.Parent = card
		return line
	end

	function section:AddButton(label, callback)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(1, 0, 0, 36)
		btn.BackgroundColor3 = self.UI.Theme.ControlBg
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 12
		btn.TextColor3 = self.UI.Theme.Text
		btn.Text = label
		btn.Parent = card
		corner(btn, 99)
		stroke(btn, self.UI.Theme.Border, 1, 0.45)
		btn.MouseButton1Click:Connect(function()
			safeCall(callback)
		end)
		return btn
	end

	function section:AddTextBox(label, placeholder, default, flag, callback)
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 34)
		row.BackgroundTransparency = 1
		row.Parent = card

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.42, 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 13
		lbl.TextColor3 = self.UI.Theme.Text
		lbl.Text = label
		lbl.Parent = row

		local box = Instance.new("TextBox")
		box.Size = UDim2.new(0.58, 0, 1, 0)
		box.Position = UDim2.fromScale(0.42, 0)
		box.BackgroundColor3 = self.UI.Theme.ControlBg
		box.Font = Enum.Font.Gotham
		box.TextSize = 12
		box.TextColor3 = self.UI.Theme.Text
		box.PlaceholderText = placeholder or ""
		box.Text = tostring(default or "")
		box.ClearTextOnFocus = false
		box.Parent = row
		corner(box, 7)

		box.FocusLost:Connect(function()
			safeCall(callback, box.Text)
		end)

		if flag then
			self.UI._flags[flag] = {
				Get = function() return box.Text end,
				Set = function(v)
					box.Text = tostring(v or "")
					safeCall(callback, box.Text)
				end,
			}
		end

		return box
	end

	function section:AddKeybind(label, defaultKey, flag, callback)
		local current = defaultKey or Enum.KeyCode.F
		local listening = false

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 34)
		row.BackgroundTransparency = 1
		row.Parent = card

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.58, 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 13
		lbl.TextColor3 = self.UI.Theme.Text
		lbl.Text = label
		lbl.Parent = row

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.42, 0, 1, 0)
		btn.Position = UDim2.fromScale(0.58, 0)
		btn.BackgroundColor3 = self.UI.Theme.ControlBg
		btn.Font = Enum.Font.GothamSemibold
		btn.TextSize = 12
		btn.TextColor3 = self.UI.Theme.Text
		btn.Text = current.Name
		btn.Parent = row
		corner(btn, 7)

		btn.MouseButton1Click:Connect(function()
			listening = true
			btn.Text = "..."
		end)

		table.insert(self.UI._connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if listening then
				if input.UserInputType == Enum.UserInputType.Keyboard then
					listening = false
					current = input.KeyCode
					btn.Text = current.Name
					safeCall(callback, current)
				end
				return
			end
			if not gameProcessed and input.KeyCode == current then
				safeCall(callback, current)
			end
		end))

		if flag then
			self.UI._flags[flag] = {
				Get = function() return current.Name end,
				Set = function(name)
					local kc = Enum.KeyCode[tostring(name)]
					if kc then
						current = kc
						btn.Text = kc.Name
					end
				end,
			}
		end

		return btn
	end

	function section:AddToggle(label, default, flag, callback)
		local state = default or false
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 32)
		row.BackgroundTransparency = 1
		row.Parent = card

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -64, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 13
		lbl.TextColor3 = self.UI.Theme.Text
		lbl.Text = label
		lbl.Parent = row

		local pill = Instance.new("TextButton")
		pill.Size = UDim2.fromOffset(48, 24)
		pill.Position = UDim2.new(1, -48, 0.5, -12)
		pill.Text = ""
		pill.Parent = row
		corner(pill, 99)

		local knob = Instance.new("Frame")
		knob.Size = UDim2.fromOffset(18, 18)
		knob.BackgroundColor3 = Color3.new(1, 1, 1)
		knob.Parent = pill
		corner(knob, 99)

		local function render()
			pill.BackgroundColor3 = state and self.UI.Theme.Accent or self.UI.Theme.ControlBg
			knob.Position = state and UDim2.new(1, -21, 0.5, -9) or UDim2.fromOffset(3, 3)
		end
		render()

		local function setState(newState, fire)
			state = not not newState
			render()
			if fire then
				safeCall(callback, state)
			end
		end

		pill.MouseButton1Click:Connect(function()
			setState(not state, true)
		end)

		if flag then
			self.UI._flags[flag] = {
				Get = function() return state end,
				Set = function(v) setState(v, true) end,
			}
		end
	end

	function section:AddDropdown(label, options, default, flag, callback)
		options = (type(options) == "table" and #options > 0) and options or { "Default" }
		local selected = default or options[1]
		local open = false

		local wrapper = Instance.new("Frame")
		wrapper.Size = UDim2.new(1, 0, 0, 34)
		wrapper.AutomaticSize = Enum.AutomaticSize.Y
		wrapper.BackgroundTransparency = 1
		wrapper.Parent = card

		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 6)
		layout.Parent = wrapper

		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 34)
		row.BackgroundTransparency = 1
		row.Parent = wrapper

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.45, 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 13
		lbl.TextColor3 = self.UI.Theme.Text
		lbl.Text = label
		lbl.Parent = row

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0.55, 0, 1, 0)
		btn.Position = UDim2.fromScale(0.45, 0)
		btn.BackgroundColor3 = self.UI.Theme.ControlBg
		btn.Font = Enum.Font.GothamMedium
		btn.TextSize = 12
		btn.TextColor3 = self.UI.Theme.Text
		btn.Text = tostring(selected) .. "   ▾"
		btn.Parent = row
		corner(btn, 7)

		local menu = Instance.new("Frame")
		menu.Size = UDim2.new(1, 0, 0, #options * 28 + 8)
		menu.BackgroundColor3 = self.UI.Theme.Panel
		menu.Visible = false
		menu.Parent = wrapper
		corner(menu, 8)
		stroke(menu, self.UI.Theme.Border, 1, 0.4)

		local menuLayout = Instance.new("UIListLayout")
		menuLayout.Padding = UDim.new(0, 4)
		menuLayout.Parent = menu

		local menuPad = Instance.new("UIPadding")
		menuPad.PaddingTop = UDim.new(0, 4)
		menuPad.PaddingLeft = UDim.new(0, 4)
		menuPad.PaddingRight = UDim.new(0, 4)
		menuPad.Parent = menu

		local function setValue(val, fire)
			selected = val
			btn.Text = tostring(selected) .. (open and "   ▴" or "   ▾")
			if fire then
				safeCall(callback, selected)
			end
		end

		for _, opt in ipairs(options) do
			local item = Instance.new("TextButton")
			item.Size = UDim2.new(1, 0, 0, 24)
			item.BackgroundColor3 = self.UI.Theme.ControlBg
			item.BackgroundTransparency = 0.35
			item.Font = Enum.Font.Gotham
			item.TextSize = 12
			item.TextColor3 = self.UI.Theme.Text
			item.Text = tostring(opt)
			item.Parent = menu
			corner(item, 6)

			item.MouseButton1Click:Connect(function()
				open = false
				menu.Visible = false
				setValue(opt, true)
			end)
		end

		btn.MouseButton1Click:Connect(function()
			open = not open
			menu.Visible = open
			btn.Text = tostring(selected) .. (open and "   ▴" or "   ▾")
		end)

		if flag then
			self.UI._flags[flag] = {
				Get = function() return selected end,
				Set = function(v) setValue(v, true) end,
			}
		end
	end

	function section:AddSlider(label, minVal, maxVal, default, suffix, flag, callback)
		local val = math.clamp(default or minVal, minVal, maxVal)
		local dragging = false

		local wrapper = Instance.new("Frame")
		wrapper.Size = UDim2.new(1, 0, 0, 48)
		wrapper.BackgroundTransparency = 1
		wrapper.Parent = card

		local top = Instance.new("Frame")
		top.Size = UDim2.new(1, 0, 0, 20)
		top.BackgroundTransparency = 1
		top.Parent = wrapper

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(0.65, 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.Font = Enum.Font.Gotham
		lbl.TextSize = 13
		lbl.TextColor3 = self.UI.Theme.Text
		lbl.Text = label
		lbl.Parent = top

		local valLbl = Instance.new("TextLabel")
		valLbl.Size = UDim2.new(0.35, 0, 1, 0)
		valLbl.Position = UDim2.fromScale(0.65, 0)
		valLbl.BackgroundTransparency = 1
		valLbl.TextXAlignment = Enum.TextXAlignment.Right
		valLbl.Font = Enum.Font.GothamMedium
		valLbl.TextSize = 12
		valLbl.TextColor3 = self.UI.Theme.Muted
		valLbl.Parent = top

		local track = Instance.new("Frame")
		track.Size = UDim2.new(1, 0, 0, 6)
		track.Position = UDim2.fromOffset(0, 30)
		track.BackgroundColor3 = self.UI.Theme.ControlBg
		track.Parent = wrapper
		corner(track, 99)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.new(0, 0, 1, 0)
		fill.BackgroundColor3 = self.UI.Theme.Accent
		fill.Parent = track
		corner(fill, 99)
		self.UI:_registerAccent(fill, "BackgroundColor3")

		local knob = Instance.new("Frame")
		knob.Size = UDim2.fromOffset(14, 14)
		knob.AnchorPoint = Vector2.new(0.5, 0.5)
		knob.Position = UDim2.new(0, 0, 0.5, 0)
		knob.BackgroundColor3 = Color3.new(1, 1, 1)
		knob.Parent = track
		corner(knob, 99)

		local function setValue(newVal, fire)
			val = math.clamp(math.floor(newVal + 0.5), minVal, maxVal)
			local alpha = (val - minVal) / math.max(maxVal - minVal, 1e-6)
			fill.Size = UDim2.new(alpha, 0, 1, 0)
			knob.Position = UDim2.new(alpha, 0, 0.5, 0)
			valLbl.Text = string.format("%d%s", val, suffix and (" " .. suffix) or "")
			if fire then
				safeCall(callback, val)
			end
		end
		setValue(val, false)

		track.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
			end
		end)
		UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				local alpha = math.clamp((input.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
				setValue(minVal + (maxVal - minVal) * alpha, true)
			end
		end)
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = false
			end
		end)

		if flag then
			self.UI._flags[flag] = {
				Get = function() return val end,
				Set = function(v) setValue(tonumber(v) or val, true) end,
			}
		end
	end

	return section
end

return KerrHubUI
