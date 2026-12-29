-- Kerr hub Black & White Aesthetic UI Design + Troll is a Pinning Tower 2 Script (Upgraded)
print("GUI script started")

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

-- Configuration
local Config = {
	FolderName = "Kerr hub",
	HubName = "Kerr hub",
	Subtitle = "biyxznd",
	LogoUrl = "https://raw.githubusercontent.com/KerrHub/Kerrhub.png/refs/heads/main/ee9e294b-1188-4e15-a17d-e98e53669cdb.jpeg",
	BackgroundUrl = "https://raw.githubusercontent.com/KerrHub/Kerrhub.png/refs/heads/main/11566d5c1b4f1b9aa309e3bef5ad6bfa.jpg",
	BackgroundTransparency = 0.72,
}

-- Safe folder creation helper
local function ensureHubFolder()
	if typeof(makefolder) == "function" then
		pcall(function()
			if not (typeof(isfolder) == "function" and isfolder(Config.FolderName)) then
				makefolder(Config.FolderName)
			end
		end)
	end
end

ensureHubFolder()

-- Resolve image URL to a custom asset when supported
local function resolveImageUrl(url, fileName)
	if not url or url == "" then
		return ""
	end
	if typeof(getcustomasset) == "function" and typeof(writefile) == "function" and typeof(game.HttpGet) == "function" then
		local filePath = Config.FolderName .. "/" .. fileName
		local ok, assetId = pcall(function()
			local imageBytes = game:HttpGet(url)
			writefile(filePath, imageBytes)
			return getcustomasset(filePath)
		end)
		if ok and assetId then
			return assetId
		end
	end
	return url
end

local ResolvedBrandLogo = resolveImageUrl(Config.LogoUrl, "kerr_hub_logo.jpeg")
local ResolvedBackground = resolveImageUrl(Config.BackgroundUrl, "kerr_hub_bg.jpeg")

-- Safe GUI parent helper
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
	return LocalPlayer:WaitForChild("PlayerGui")
end

-- Remove previous instance if re-executed
local parentGui = getGuiParent()
local existing = parentGui:FindFirstChild("KerrHubUI")
if existing then
	existing:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "KerrHubUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = parentGui

-- Main Window (Obsidian & Crisp Ivory Aesthetic - Expanded Panel Size)
local PANEL_WIDTH = 960
local PANEL_HEIGHT = 560

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT)
MainFrame.Position = UDim2.new(0.5, -math.floor(PANEL_WIDTH / 2), 0.5, -math.floor(PANEL_HEIGHT / 2))
MainFrame.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.Active = true
MainFrame.Parent = ScreenGui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 14)
MainCorner.Parent = MainFrame

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(245, 245, 247)
MainStroke.Transparency = 0.84
MainStroke.Thickness = 1
MainStroke.Parent = MainFrame

-- Custom Background Layer
local BackgroundImage = Instance.new("ImageLabel")
BackgroundImage.Name = "BackgroundImage"
BackgroundImage.Size = UDim2.fromScale(1, 1)
BackgroundImage.Position = UDim2.fromScale(0, 0)
BackgroundImage.BackgroundTransparency = 1
BackgroundImage.BorderSizePixel = 0
BackgroundImage.Image = ResolvedBackground
BackgroundImage.ImageColor3 = Color3.fromRGB(220, 220, 225)
BackgroundImage.ScaleType = Enum.ScaleType.Crop
BackgroundImage.ZIndex = 0
BackgroundImage.Parent = MainFrame

local BackgroundCorner = Instance.new("UICorner")
BackgroundCorner.CornerRadius = UDim.new(0, 14)
BackgroundCorner.Parent = BackgroundImage

local BackgroundTint = Instance.new("Frame")
BackgroundTint.Name = "BackgroundTint"
BackgroundTint.Size = UDim2.fromScale(1, 1)
BackgroundTint.Position = UDim2.fromScale(0, 0)
BackgroundTint.BackgroundColor3 = Color3.fromRGB(8, 8, 10)
BackgroundTint.BackgroundTransparency = math.clamp(Config.BackgroundTransparency or 0.72, 0, 1)
BackgroundTint.BorderSizePixel = 0
BackgroundTint.ZIndex = 1
BackgroundTint.Parent = MainFrame

local TintCorner = Instance.new("UICorner")
TintCorner.CornerRadius = UDim.new(0, 14)
TintCorner.Parent = BackgroundTint

-- Top Minimalist Header Bar
local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Size = UDim2.new(1, 0, 0, 62)
TopBar.Position = UDim2.fromOffset(0, 0)
TopBar.BackgroundColor3 = Color3.fromRGB(16, 16, 19)
TopBar.BackgroundTransparency = 0.25
TopBar.BorderSizePixel = 0
TopBar.ZIndex = 3
TopBar.Parent = MainFrame

local TopDivider = Instance.new("Frame")
TopDivider.Name = "TopDivider"
TopDivider.Size = UDim2.new(1, 0, 0, 1)
TopDivider.Position = UDim2.new(0, 0, 1, -1)
TopDivider.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
TopDivider.BackgroundTransparency = 0.88
TopDivider.BorderSizePixel = 0
TopDivider.ZIndex = 4
TopBar.Parent = MainFrame

local BrandLogo = Instance.new("ImageLabel")
BrandLogo.Name = "BrandLogo"
BrandLogo.Size = UDim2.fromOffset(38, 38)
BrandLogo.Position = UDim2.fromOffset(16, 12)
BrandLogo.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
BrandLogo.BorderSizePixel = 0
BrandLogo.Image = ResolvedBrandLogo
BrandLogo.ScaleType = Enum.ScaleType.Crop
BrandLogo.ZIndex = 4
BrandLogo.Parent = TopBar

local BrandLogoCorner = Instance.new("UICorner")
BrandLogoCorner.CornerRadius = UDim.new(0, 10)
BrandLogoCorner.Parent = BrandLogo

local BrandLogoStroke = Instance.new("UIStroke")
BrandLogoStroke.Color = Color3.fromRGB(255, 255, 255)
BrandLogoStroke.Transparency = 0.45
BrandLogoStroke.Thickness = 1
BrandLogoStroke.Parent = BrandLogo

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Name = "TitleLabel"
TitleLabel.Size = UDim2.fromOffset(360, 22)
TitleLabel.Position = UDim2.fromOffset(64, 11)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = string.upper(Config.HubName) .. " | TROLL IS A PINNING TOWER 2"
TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
TitleLabel.TextSize = 15
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.ZIndex = 4
TitleLabel.Parent = TopBar

local SubtitleLabel = Instance.new("TextLabel")
SubtitleLabel.Name = "SubtitleLabel"
SubtitleLabel.Size = UDim2.fromOffset(260, 16)
SubtitleLabel.Position = UDim2.fromOffset(64, 33)
SubtitleLabel.BackgroundTransparency = 1
SubtitleLabel.Text = string.upper(Config.Subtitle)
SubtitleLabel.TextColor3 = Color3.fromRGB(165, 165, 172)
SubtitleLabel.TextSize = 10
SubtitleLabel.Font = Enum.Font.GothamMedium
SubtitleLabel.TextXAlignment = Enum.TextXAlignment.Left
SubtitleLabel.ZIndex = 4
SubtitleLabel.Parent = TopBar

-- Small Live Search Bar in Top-Right Corner (Left of Close Button)
local SearchBox = Instance.new("TextBox")
SearchBox.Name = "SearchBox"
SearchBox.Size = UDim2.fromOffset(190, 32)
SearchBox.Position = UDim2.new(1, -246, 0.5, -16)
SearchBox.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
SearchBox.BackgroundTransparency = 0.15
SearchBox.BorderSizePixel = 0
SearchBox.ClearTextOnFocus = false
SearchBox.PlaceholderText = "SEARCH..."
SearchBox.PlaceholderColor3 = Color3.fromRGB(135, 135, 144)
SearchBox.Text = ""
SearchBox.TextColor3 = Color3.fromRGB(255, 255, 255)
SearchBox.TextSize = 11
SearchBox.Font = Enum.Font.GothamMedium
SearchBox.TextXAlignment = Enum.TextXAlignment.Left
SearchBox.ZIndex = 5
SearchBox.Parent = TopBar

local SearchCorner = Instance.new("UICorner")
SearchCorner.CornerRadius = UDim.new(0, 8)
SearchCorner.Parent = SearchBox

local SearchStroke = Instance.new("UIStroke")
SearchStroke.Color = Color3.fromRGB(255, 255, 255)
SearchStroke.Transparency = 0.72
SearchStroke.Thickness = 1
SearchStroke.Parent = SearchBox

local SearchPadding = Instance.new("UIPadding")
SearchPadding.PaddingLeft = UDim.new(0, 10)
SearchPadding.PaddingRight = UDim.new(0, 10)
SearchPadding.Parent = SearchBox

-- Close ("X") Button in Top Header
local CloseButton = Instance.new("TextButton")
CloseButton.Name = "CloseButton"
CloseButton.Size = UDim2.fromOffset(32, 32)
CloseButton.Position = UDim2.new(1, -46, 0.5, -16)
CloseButton.BackgroundColor3 = Color3.fromRGB(24, 24, 28)
CloseButton.BackgroundTransparency = 0.15
CloseButton.BorderSizePixel = 0
CloseButton.Text = "X"
CloseButton.TextColor3 = Color3.fromRGB(255, 255, 255)
CloseButton.TextSize = 13
CloseButton.Font = Enum.Font.GothamBold
CloseButton.AutoButtonColor = true
CloseButton.ZIndex = 5
CloseButton.Parent = TopBar

local CloseCorner = Instance.new("UICorner")
CloseCorner.CornerRadius = UDim.new(0, 8)
CloseCorner.Parent = CloseButton

local CloseStroke = Instance.new("UIStroke")
CloseStroke.Color = Color3.fromRGB(255, 255, 255)
CloseStroke.Transparency = 0.72
CloseStroke.Thickness = 1
CloseStroke.Parent = CloseButton

-- Left Slim Monochrome Rail
local Rail = Instance.new("Frame")
Rail.Name = "Rail"
Rail.Size = UDim2.new(0, 168, 1, -63)
Rail.Position = UDim2.fromOffset(0, 63)
Rail.BackgroundColor3 = Color3.fromRGB(14, 14, 17)
Rail.BackgroundTransparency = 0.32
Rail.BorderSizePixel = 0
Rail.ZIndex = 3
Rail.Parent = MainFrame

local RailDivider = Instance.new("Frame")
RailDivider.Name = "RailDivider"
RailDivider.Size = UDim2.new(0, 1, 1, 0)
RailDivider.Position = UDim2.new(1, -1, 0, 0)
RailDivider.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
RailDivider.BackgroundTransparency = 0.88
RailDivider.BorderSizePixel = 0
RailDivider.ZIndex = 4
Rail.Parent = Rail

local NavTitle = Instance.new("TextLabel")
NavTitle.Name = "NavTitle"
NavTitle.Size = UDim2.new(1, -24, 0, 18)
NavTitle.Position = UDim2.fromOffset(14, 16)
NavTitle.BackgroundTransparency = 1
NavTitle.Text = "INDEX"
NavTitle.TextColor3 = Color3.fromRGB(130, 130, 138)
NavTitle.TextSize = 10
NavTitle.Font = Enum.Font.GothamBold
NavTitle.TextXAlignment = Enum.TextXAlignment.Left
NavTitle.ZIndex = 4
NavTitle.Parent = Rail

local FooterInfo = Instance.new("TextLabel")
FooterInfo.Name = "FooterInfo"
FooterInfo.Size = UDim2.new(1, -24, 0, 42)
FooterInfo.Position = UDim2.new(0, 12, 1, -54)
FooterInfo.BackgroundTransparency = 1
FooterInfo.Text = "BW EDITION v2\nTOGGLE: RIGHT SHIFT"
FooterInfo.TextColor3 = Color3.fromRGB(145, 145, 152)
FooterInfo.TextSize = 10
FooterInfo.Font = Enum.Font.GothamMedium
FooterInfo.TextXAlignment = Enum.TextXAlignment.Left
FooterInfo.ZIndex = 4
FooterInfo.Parent = Rail

-- Main Workspace Canvas
local ContentArea = Instance.new("ScrollingFrame")
ContentArea.Name = "ContentArea"
ContentArea.Size = UDim2.new(1, -186, 1, -79)
ContentArea.Position = UDim2.fromOffset(178, 71)
ContentArea.BackgroundTransparency = 1
ContentArea.ScrollBarThickness = 3
ContentArea.ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255)
ContentArea.CanvasSize = UDim2.new(0, 0, 0, 0)
ContentArea.AutomaticCanvasSize = Enum.AutomaticSize.Y
ContentArea.ZIndex = 3
ContentArea.Parent = MainFrame

local ContentLayout = Instance.new("UIListLayout")
ContentLayout.Padding = UDim.new(0, 10)
ContentLayout.SortOrder = Enum.SortOrder.LayoutOrder
ContentLayout.Parent = ContentArea

local ContentPadding = Instance.new("UIPadding")
ContentPadding.PaddingRight = UDim.new(0, 10)
ContentPadding.PaddingBottom = UDim.new(0, 14)
ContentPadding.Parent = ContentArea

-- Live Status Banner
local StatusLabel = Instance.new("TextLabel")
StatusLabel.Name = "StatusBar"
StatusLabel.Size = UDim2.new(1, 0, 0, 32)
StatusLabel.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
StatusLabel.BackgroundTransparency = 0.25
StatusLabel.BorderSizePixel = 0
StatusLabel.Font = Enum.Font.GothamMedium
StatusLabel.TextSize = 12
StatusLabel.TextColor3 = Color3.fromRGB(210, 210, 218)
StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
StatusLabel.Text = "  STATUS: READY | BURSTS: 0 | ROOT: SYNCING"
StatusLabel.LayoutOrder = 0
StatusLabel.ZIndex = 4
StatusLabel.Parent = ContentArea

local StatusCorner = Instance.new("UICorner")
StatusCorner.CornerRadius = UDim.new(0, 8)
StatusCorner.Parent = StatusLabel

-- Tab Navigation (Preserves Page 1, Page 2, Page 3 inside KerrHubUI)
local currentPage = 1
local navButtons = {}
local pageFrames = {}

local function setPage(pageNum)
	currentPage = pageNum
	for idx, pFrame in pairs(pageFrames) do
		pFrame.Visible = (idx == pageNum)
	end
	for idx, nav in pairs(navButtons) do
		local active = (idx == pageNum)
		nav.BackgroundColor3 = active and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(22, 22, 26)
		nav.TextColor3 = active and Color3.fromRGB(10, 10, 12) or Color3.fromRGB(220, 220, 226)
		local ind = nav:FindFirstChild("ActiveIndicator")
		if ind then
			ind.Visible = active
		end
	end
end

local function makeNavTab(pageNum, labelText, yPos)
	local btn = Instance.new("TextButton")
	btn.Name = "Nav_" .. tostring(pageNum)
	btn.Size = UDim2.new(1, -20, 0, 36)
	btn.Position = UDim2.fromOffset(10, yPos)
	btn.BorderSizePixel = 0
	btn.Text = "   " .. labelText
	btn.TextSize = 11
	btn.Font = Enum.Font.GothamBold
	btn.TextXAlignment = Enum.TextXAlignment.Left
	btn.AutoButtonColor = false
	btn.ZIndex = 4
	btn.Parent = Rail

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = btn

	local ind = Instance.new("Frame")
	ind.Name = "ActiveIndicator"
	ind.Size = UDim2.fromOffset(4, 16)
	ind.Position = UDim2.fromOffset(8, 10)
	ind.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
	ind.BorderSizePixel = 0
	ind.ZIndex = 5
	ind.Parent = btn

	local indCorner = Instance.new("UICorner")
	indCorner.CornerRadius = UDim.new(1, 0)
	indCorner.Parent = ind

	local pFrame = Instance.new("Frame")
	pFrame.Name = "Page_" .. tostring(pageNum)
	pFrame.Size = UDim2.new(1, 0, 0, 0)
	pFrame.AutomaticSize = Enum.AutomaticSize.Y
	pFrame.BackgroundTransparency = 1
	pFrame.BorderSizePixel = 0
	pFrame.LayoutOrder = pageNum
	pFrame.Parent = ContentArea

	local pLayout = Instance.new("UIListLayout")
	pLayout.Padding = UDim.new(0, 10)
	pLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pLayout.Parent = pFrame

	navButtons[pageNum] = btn
	pageFrames[pageNum] = pFrame

	btn.MouseButton1Click:Connect(function()
		setPage(pageNum)
	end)

	return pFrame
end

local page1Frame = makeNavTab(1, "MAIN", 40)
local page2Frame = makeNavTab(2, "CHAIN & LOOP", 84)
local page3Frame = makeNavTab(3, "TELEPORTS", 128)

-- Live search filtering helper for elements inside ContentArea
local function matchesSearchQuery(instanceObj, queryLower)
	if queryLower == "" then
		return true
	end
	local nameLower = string.lower(instanceObj.Name)
	if string.find(nameLower, queryLower, 1, true) then
		return true
	end
	if instanceObj:IsA("TextLabel") or instanceObj:IsA("TextButton") or instanceObj:IsA("TextBox") then
		if string.find(string.lower(instanceObj.Text), queryLower, 1, true) then
			return true
		end
	end
	for _, desc in ipairs(instanceObj:GetDescendants()) do
		if desc:IsA("TextLabel") or desc:IsA("TextButton") or desc:IsA("TextBox") then
			if string.find(string.lower(desc.Text), queryLower, 1, true) then
				return true
			end
		end
	end
	return false
end

local function filterContentElements()
	local queryLower = string.lower((string.gsub(SearchBox.Text, "^%s*(.-)%s*$", "%1")))
	StatusLabel.Visible = true
	for pageNum, pFrame in pairs(pageFrames) do
		if queryLower == "" then
			pFrame.Visible = (pageNum == currentPage)
			for _, child in ipairs(pFrame:GetChildren()) do
				if child:IsA("GuiObject") then
					child.Visible = true
				end
			end
		else
			local anyMatch = false
			for _, child in ipairs(pFrame:GetChildren()) do
				if child:IsA("GuiObject") then
					local matched = matchesSearchQuery(child, queryLower)
					child.Visible = matched
					if matched then
						anyMatch = true
					end
				end
			end
			pFrame.Visible = anyMatch
		end
	end
end

SearchBox.Focused:Connect(function()
	TweenService:Create(SearchStroke, TweenInfo.new(0.15), { Transparency = 0.25 }):Play()
end)

SearchBox.FocusLost:Connect(function()
	TweenService:Create(SearchStroke, TweenInfo.new(0.15), { Transparency = 0.72 }):Play()
end)

SearchBox:GetPropertyChangedSignal("Text"):Connect(filterContentElements)

-- Kerr Hub B&W Styled Button Builder
local orderCounter = 0
local function makeHubButton(parentPage, text, accentColor, lightText)
	orderCounter += 1
	local button = Instance.new("TextButton")
	button.Name = "Btn_" .. tostring(orderCounter)
	button.Size = UDim2.new(1, 0, 0, 48)
	button.BackgroundColor3 = accentColor or Color3.fromRGB(22, 22, 26)
	button.BackgroundTransparency = 0.08
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Font = Enum.Font.GothamBold
	button.TextSize = 14
	button.TextColor3 = lightText and Color3.fromRGB(10, 10, 12) or Color3.fromRGB(255, 255, 255)
	button.Text = text
	button.LayoutOrder = orderCounter
	button.ZIndex = 4
	button.Parent = parentPage

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Transparency = 0.72
	stroke.Thickness = 1
	stroke.Parent = button

	local scale = Instance.new("UIScale")
	scale.Parent = button

	local function grow(size)
		TweenService:Create(scale, TweenInfo.new(0.15), { Scale = size }):Play()
	end

	button.MouseEnter:Connect(function() grow(1.02) end)
	button.MouseLeave:Connect(function() grow(1) end)
	button.MouseButton1Down:Connect(function() grow(0.98) end)
	button.MouseButton1Up:Connect(function() grow(1) end)

	return button
end

-- Colors (kept for toggle/status states)
local blue = Color3.fromRGB(26, 46, 78)
local green = Color3.fromRGB(24, 68, 48)
local red = Color3.fromRGB(78, 22, 34)

-- Root & Touch Helpers (Respawn-safe)
local cachedRoot = nil
local burstCount = 0
local turboBurst = true

local function refreshRoot()
	local character = LocalPlayer.Character
	cachedRoot = character and character:FindFirstChild("HumanoidRootPart")
	return cachedRoot
end

local function getRoot()
	if cachedRoot and cachedRoot.Parent then
		return cachedRoot
	end
	return refreshRoot()
end

local function updateStatus(extra)
	local rootOk = getRoot() ~= nil and "OK" or "WAIT"
	local mode = turboBurst and "TURBO" or "STD"
	local tail = extra and (" | " .. extra) or ""
	StatusLabel.Text = string.format("  STATUS: %s | BURSTS: %d | ROOT: %s%s", mode, burstCount, rootOk, tail)
end

local function fireTouch(root, target)
	if not root or not target then return end
	local part = target:IsA("BasePart") and target or target:FindFirstChildWhichIsA("BasePart", true)
	if not part then return end

	if typeof(firetouchinterest) == "function" then
		pcall(function()
			firetouchinterest(root, part, 0)
			firetouchinterest(root, part, 1)
		end)
	end

	if typeof(firetouchtransmitter) == "function" then
		pcall(function()
			firetouchtransmitter(part, root, 0)
			firetouchtransmitter(part, root, 1)
		end)
	end
end

local function fireDescendantsTouch(root, container)
	if not root or not container then return end
	fireTouch(root, container)
	for _, desc in ipairs(container:GetDescendants()) do
		if desc:IsA("BasePart") then
			fireTouch(root, desc)
		end
	end
end

LocalPlayer.CharacterAdded:Connect(function(char)
	task.spawn(function()
		cachedRoot = char:WaitForChild("HumanoidRootPart", 10)
		updateStatus("RESPAWNED")
	end)
end)
refreshRoot()

-- ================= PAGE 1: MAIN =================
local DELAY = 0.1 -- seconds to wait between loop runs
local loop = nil

local function runScript()
	local r = getRoot()
	if not r then return end
	local trollPart1 = workspace:FindFirstChild("TrollPart1")
	local trollStair = workspace:FindFirstChild("TrollStair")
	local trollPart1Children = trollPart1 and trollPart1:GetChildren() or {}
	local trollStairChildren = trollStair and trollStair:GetChildren() or {}

	local targets = {
		workspace:FindFirstChild("Gudock"),
		trollPart1Children[47],
		trollPart1 and trollPart1:FindFirstChild("\236\130\172\235\157\188\236\167\128\235\138\148 \237\140\140\237\138\184"),
		trollPart1Children[24],
		trollPart1Children[2],
		trollPart1Children[45], trollPart1Children[44], trollPart1Children[43], trollPart1Children[42],
		trollPart1Children[41], trollPart1Children[40], trollPart1Children[39], trollPart1Children[38],
		trollPart1Children[37], trollPart1Children[36], trollPart1Children[35], trollPart1Children[34],
		trollPart1Children[33], trollPart1Children[32], trollPart1Children[31], trollPart1Children[30],
		trollPart1Children[29], trollPart1Children[28], trollPart1Children[27], trollPart1Children[26],
		trollPart1Children[25], trollPart1Children[46], trollPart1Children[23], trollPart1Children[22],
		trollPart1Children[21], trollPart1Children[20], trollPart1Children[19], trollPart1Children[18],
		trollPart1Children[17], trollPart1Children[16], trollPart1Children[15], trollPart1Children[14],
		trollPart1Children[13], trollPart1Children[12], trollPart1Children[11], trollPart1Children[10],
		trollPart1Children[9], trollPart1Children[8], trollPart1Children[7], trollPart1Children[6],
		trollPart1Children[5], trollPart1Children[4], trollPart1Children[3],
		trollStairChildren[55],
		trollStair and trollStair:FindFirstChild("Part"),
		trollStairChildren[28], trollStairChildren[2],
		trollStairChildren[53], trollStairChildren[52], trollStairChildren[51], trollStairChildren[50],
		trollStairChildren[49], trollStairChildren[48], trollStairChildren[47], trollStairChildren[46],
		trollStairChildren[45], trollStairChildren[44], trollStairChildren[43], trollStairChildren[42],
		trollStairChildren[41], trollStairChildren[40], trollStairChildren[39], trollStairChildren[38],
		trollStairChildren[37], trollStairChildren[36], trollStairChildren[35], trollStairChildren[34],
		trollStairChildren[33], trollStairChildren[32], trollStairChildren[31], trollStairChildren[30],
		trollStairChildren[29], trollStairChildren[54],
		trollStairChildren[27], trollStairChildren[26], trollStairChildren[25], trollStairChildren[24],
		trollStairChildren[23], trollStairChildren[22], trollStairChildren[21], trollStairChildren[20],
		trollStairChildren[19], trollStairChildren[18], trollStairChildren[17], trollStairChildren[16],
		trollStairChildren[15], trollStairChildren[14], trollStairChildren[13], trollStairChildren[12],
		trollStairChildren[11], trollStairChildren[10], trollStairChildren[9], trollStairChildren[8],
		trollStairChildren[7], trollStairChildren[6], trollStairChildren[5], trollStairChildren[4],
		trollStairChildren[3],
	}

	for _, v in ipairs(targets) do
		fireTouch(r, v)
	end
	burstCount += 1
	updateStatus("TOUCH ALL")
end

local runButton = makeHubButton(page1Frame, "▶ Touch all disappearing blocks", blue, false)
runButton.MouseButton1Click:Connect(runScript)

local loopButton = makeHubButton(page1Frame, "Start touch all disappearing blocks loop", green, false)
loopButton.MouseButton1Click:Connect(function()
	if loop then
		task.cancel(loop)
		loop = nil
		loopButton.Text = "Start touch all disappearing blocks loop"
		loopButton.BackgroundColor3 = green
		updateStatus("LOOP STOPPED")
	else
		loopButton.Text = "■ Stop loop"
		loopButton.BackgroundColor3 = red
		loop = task.spawn(function()
			while true do
				runScript()
				task.wait(DELAY)
			end
		end)
	end
end)

local hopButton = makeHubButton(page1Frame, "🌐 Server hop", Color3.fromRGB(44, 34, 68), false)
local hopping = false
hopButton.MouseButton1Click:Connect(function()
	if hopping then return end
	hopping = true
	hopButton.Text = "Searching..."
	updateStatus("HOP SEARCH")

	local choices = {}
	for _, sortOrder in ipairs({ "Desc", "Asc" }) do
		local ok, result = pcall(function()
			local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=" .. sortOrder .. "&excludeFullGames=true&limit=100"
			return HttpService:JSONDecode(game:HttpGet(url))
		end)
		if ok and result and result.data then
			for _, server in ipairs(result.data) do
				if server.id ~= game.JobId and server.playing and server.playing < server.maxPlayers then
					table.insert(choices, server.id)
				end
			end
		end
		if #choices > 0 then break end
	end

	if #choices > 0 then
		hopButton.Text = "Hopping..."
		updateStatus("HOPPING")
		pcall(function()
			TeleportService:TeleportToPlaceInstance(game.PlaceId, choices[math.random(#choices)], Players.LocalPlayer)
		end)
	else
		hopButton.Text = "No server found"
		updateStatus("NO SERVER")
	end

	task.wait(5) -- if you're still here, let you try again
	hopButton.Text = "🌐 Server hop"
	hopping = false
end)

local plainOn = false
local plainConnected = false
local plainLoop = nil

local function plainScript()
	if plainConnected then return end
	local trollPart1 = workspace:FindFirstChild("TrollPart1")
	local part = trollPart1 and trollPart1:GetChildren()[3]
	if not part or not part:IsA("BasePart") then return end
	plainConnected = true
	part.Touched:Connect(function(hit)
		if not plainOn then return end
		if hit.Parent and hit.Parent:FindFirstChild("Humanoid") then
			local r = getRoot()
			local p = workspace:FindFirstChild("Gudock")
			fireDescendantsTouch(r, p)
		end
	end)
end

local plainButton = makeHubButton(page1Frame, "Automatic press button: OFF", red, false)
local function offScript()
	-- put code here if something needs to be switched off
end

plainButton.MouseButton1Click:Connect(function()
	plainOn = not plainOn
	plainButton.Text = plainOn and "Automatic press button: ON" or "Automatic press button: OFF"
	plainButton.BackgroundColor3 = plainOn and green or red
	updateStatus(plainOn and "AUTO PRESS ON" or "AUTO PRESS OFF")
	if plainOn then
		plainLoop = task.spawn(function()
			while true do
				plainScript()
				task.wait(1)
			end
		end)
	else
		if plainLoop then
			task.cancel(plainLoop)
			plainLoop = nil
		end
		offScript()
	end
end)

-- ================= PAGE 2: CHAIN & LOOP =================
local function allBlocksScript()
	local r = getRoot()
	if not r then return end
	local folder = workspace:FindFirstChild("TrollPart1")
	local children = folder and folder:GetChildren() or {}
	for _, v in ipairs({
		children[24], children[25], children[23], children[22], children[21],
		children[20], children[19], children[18], children[17], children[16],
		children[15], children[14], children[13], children[12], children[11],
		children[10], children[9], children[8], children[7], children[6],
		children[5], children[4], children[28], children[26], children[27],
	}) do
		fireTouch(r, v)
	end
	burstCount += 1
	updateStatus("CHAIN BURST")
end

local allButton = makeHubButton(page2Frame, "Chain reaction: OFF", red, false)
local allOn = false
local allBusy = false
allButton.MouseButton1Click:Connect(function()
	allOn = not allOn
	allButton.Text = allOn and "Chain reaction: ON" or "Chain reaction: OFF"
	allButton.BackgroundColor3 = allOn and green or red
	updateStatus(allOn and "CHAIN ON" or "CHAIN OFF")
end)

local function onAllTouched(hit)
	local toucher = Players:GetPlayerFromCharacter(hit.Parent)
	if not allOn or allBusy or not toucher then return end
	allBusy = true
	print("All blocks trigger fired")
	task.spawn(allBlocksScript)
	task.wait(2.5) -- cooldown
	allBusy = false
end

task.spawn(function()
	local folder = workspace:WaitForChild("TrollPart1", 15)
	if not folder then return end
	local waited = 0
	while #folder:GetChildren() < 25 and waited < 10 do
		waited += task.wait(0.5)
	end
	local children = folder:GetChildren()
	local count = 0
	local seen = {}

	local function watch(item)
		local skip = children[2]
		if skip and (item == skip or item:IsDescendantOf(skip)) then return end
		local named = folder:FindFirstChild("\236\130\172\235\157\188\236\167\128\235\138\148 \237\140\140\237\138\184")
		if named and (item == named or item:IsDescendantOf(named)) then return end
		if item:IsA("BasePart") and not seen[item] then
			seen[item] = true
			count += 1
			item.Touched:Connect(function(hit)
				local who = Players:GetPlayerFromCharacter(hit.Parent)
				if who and allOn and not allBusy then
					local block = item
					while block.Parent and block.Parent ~= folder do
						block = block.Parent
					end
					print(who.Name, "fired block number", table.find(folder:GetChildren(), block))
				end
				onAllTouched(hit)
			end)
		end
	end

	local function watchBlock(block)
		if not block then return end
		watch(block)
		for _, part in ipairs(block:GetDescendants()) do
			watch(part)
		end
	end

	local numbers = {4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25}
	for _, i in ipairs(numbers) do
		watchBlock(children[i])
	end
	print("All blocks watching", count, "parts")
end)

local function newScript()
	local r = getRoot()
	local p = workspace:FindFirstChild("Gudock")
	fireDescendantsTouch(r, p)
	burstCount += 1
	updateStatus("PRESS")
end

local newButton = makeHubButton(page2Frame, "Press button", blue, false)
newButton.MouseButton1Click:Connect(newScript)

-- ALL-POWERFUL Loop press button (Multi-pass Gudock + TrollPart1/TrollStair burst)
local function page2NewScript()
	local r = getRoot()
	if not r then return end

	local gudock = workspace:FindFirstChild("Gudock")
	fireDescendantsTouch(r, gudock)

	if turboBurst then
		local trollPart1 = workspace:FindFirstChild("TrollPart1")
		if trollPart1 then
			for _, child in ipairs(trollPart1:GetChildren()) do
				fireTouch(r, child)
			end
		end
		local trollStair = workspace:FindFirstChild("TrollStair")
		if trollStair then
			for _, child in ipairs(trollStair:GetChildren()) do
				fireTouch(r, child)
			end
		end
	end

	burstCount += 1
	updateStatus("OVERDRIVE LOOP")
end

local page2NewButton = makeHubButton(page2Frame, "Loop press button (ALL-POWERFUL)", Color3.fromRGB(235, 235, 240), true)
local page2Loop = nil
page2NewButton.MouseButton1Click:Connect(function()
	if page2Loop then
		task.cancel(page2Loop)
		page2Loop = nil
		page2NewButton.Text = "Loop press button (ALL-POWERFUL)"
		updateStatus("LOOP STOPPED")
	else
		page2NewButton.Text = "Stop loop (OVERDRIVE)"
		page2Loop = task.spawn(function()
			while true do
				page2NewScript()
				if turboBurst then
					RunService.Heartbeat:Wait()
				else
					task.wait()
				end
			end
		end)
	end
end)

local turboButton = makeHubButton(page2Frame, "Turbo Burst Mode: ON", green, false)
turboButton.MouseButton1Click:Connect(function()
	turboBurst = not turboBurst
	turboButton.Text = turboBurst and "Turbo Burst Mode: ON" or "Turbo Burst Mode: OFF"
	turboButton.BackgroundColor3 = turboBurst and green or Color3.fromRGB(35, 35, 42)
	updateStatus(turboBurst and "TURBO ON" or "STD ON")
end)

-- ================= PAGE 3: TELEPORTS =================
local function safeTeleport(cf, label)
	local r = getRoot()
	if not r then return end
	r.AssemblyLinearVelocity = Vector3.zero
	r.AssemblyAngularVelocity = Vector3.zero
	r.CFrame = cf
	updateStatus("TP: " .. label)
end

local function page3Script()
	safeTeleport(CFrame.new(-72, 147, -73), "GREEN")
end
local page3Button = makeHubButton(page3Frame, "Teleport to troll part (green)", green, false)
page3Button.MouseButton1Click:Connect(page3Script)

local function page3Script2()
	safeTeleport(CFrame.new(-73, 248, -1), "BLUE")
end
local page3Button2 = makeHubButton(page3Frame, "Teleport to troll part (blue)", blue, false)
page3Button2.MouseButton1Click:Connect(page3Script2)

local function page3Script3()
	safeTeleport(CFrame.new(283, 347, -33), "END")
end
local page3Button3 = makeHubButton(page3Frame, "Teleport to end", Color3.fromRGB(255, 255, 255), true)
page3Button3.MouseButton1Click:Connect(page3Script3)

local function page3Script4()
	safeTeleport(CFrame.new(-5, 3, -5), "SPAWN")
end
local page3Button4 = makeHubButton(page3Frame, "Teleport to spawn", Color3.fromRGB(220, 215, 200), true)
page3Button4.MouseButton1Click:Connect(page3Script4)

-- Activate Page 1 by default
setPage(1)

-- Helper to make any GUI element draggable anywhere on screen (Touch + Mouse)
local function makeDraggable(targetFrame, onTap)
	local dragging = false
	local activeInput = nil
	local dragStart = nil
	local startPos = nil
	local movedDistance = 0
	local TAP_THRESHOLD = 6

	targetFrame.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			if not dragging then
				dragging = true
				activeInput = input
				dragStart = input.Position
				startPos = targetFrame.Position
				movedDistance = 0
			end
		end
	end)

	targetFrame.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
			activeInput = input
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and input == activeInput and dragStart and startPos then
			local delta = input.Position - dragStart
			movedDistance = math.max(movedDistance, delta.Magnitude)
			targetFrame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if dragging and input == activeInput then
			local wasTap = movedDistance <= TAP_THRESHOLD
			dragging = false
			activeInput = nil
			if wasTap and typeof(onTap) == "function" then
				onTap()
			end
		end
	end)
end

-- Draggable Floating Toggle Button (Touch + Mouse) with Custom Logo
local FloatingToggle = Instance.new("ImageButton")
FloatingToggle.Name = "FloatingToggle"
FloatingToggle.Size = UDim2.fromOffset(54, 54)
FloatingToggle.Position = UDim2.new(0, 20, 0.5, -27)
FloatingToggle.BackgroundColor3 = Color3.fromRGB(14, 14, 17)
FloatingToggle.BorderSizePixel = 0
FloatingToggle.Image = ResolvedBrandLogo
FloatingToggle.ScaleType = Enum.ScaleType.Crop
FloatingToggle.AutoButtonColor = false
FloatingToggle.Active = true
FloatingToggle.ZIndex = 20
FloatingToggle.Parent = ScreenGui

local ToggleCorner = Instance.new("UICorner")
ToggleCorner.CornerRadius = UDim.new(0, 14)
ToggleCorner.Parent = FloatingToggle

local ToggleStroke = Instance.new("UIStroke")
ToggleStroke.Color = Color3.fromRGB(255, 255, 255)
ToggleStroke.Transparency = 0.2
ToggleStroke.Thickness = 1.5
ToggleStroke.Parent = FloatingToggle

local function setHubVisible(state)
	MainFrame.Visible = state
	local targetTransp = state and 0.2 or 0.75
	TweenService:Create(ToggleStroke, TweenInfo.new(0.18), { Transparency = targetTransp }):Play()
end

CloseButton.MouseButton1Click:Connect(function()
	setHubVisible(false)
end)

makeDraggable(MainFrame, nil)
makeDraggable(FloatingToggle, function()
	setHubVisible(not MainFrame.Visible)
end)

-- Toggle visibility with RightShift
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not gameProcessed and input.KeyCode == Enum.KeyCode.RightShift then
		setHubVisible(not MainFrame.Visible)
	end
end)
