--by kanl
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local AssetService = game:GetService("AssetService")
local HttpService = game:GetService("HttpService")

local TargetGui = (gethui and gethui()) or CoreGui
if TargetGui:FindFirstChild("KerrHubUI") then
	TargetGui.KerrHubUI:Destroy()
end

local Theme = {
	MainBg = Color3.fromRGB(11, 12, 16),
	SidebarBg = Color3.fromRGB(14, 15, 20),
	ElementBg = Color3.fromRGB(18, 20, 27),
	Border = Color3.fromRGB(28, 31, 41),
	Accent = Color3.fromRGB(64, 118, 245),
	TextPrimary = Color3.fromRGB(240, 242, 248),
	TextSecondary = Color3.fromRGB(145, 150, 165),
	TextMuted = Color3.fromRGB(95, 100, 115),
}

local LOGO_URL = "https://raw.githubusercontent.com/KerrHub/Kerrhub.png/refs/heads/main/2f08b843f04c28f61a85d3f16544539e.jpg"
local PRESET_SAVE_FILE = "kerrhub_drawme_presets.json"

local function DetectMobileDevice()
	local isTouch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	if not isTouch and UserInputService.TouchEnabled then
		local cam = workspace.CurrentCamera
		if cam and cam.ViewportSize.X <= 900 then
			isTouch = true
		end
	end
	return isTouch
end

local isMobile = DetectMobileDevice()
local mobileBoost = isMobile and 1.06 or 1.0
local userScalePercent = isMobile and 100 or 95

local function uiPx(n)
	return math.floor(n * mobileBoost + 0.5)
end

local function GetImageAsset(url, fileName)
	if not url or url == "" then
		return ""
	end
	if writefile and getcustomasset then
		local ok, data = pcall(function()
			return game:HttpGet(url)
		end)
		if ok and data and #data > 0 then
			local savedOk = pcall(function()
				writefile(fileName, data)
			end)
			if savedOk then
				local assetOk, assetId = pcall(getcustomasset, fileName)
				if assetOk and assetId then
					return assetId
				end
			end
		end
	end
	return url
end

local LogoAssetId = GetImageAsset(LOGO_URL, "kerr_hub_toggle_logo.jpg")

local function CreateEditableImageSafe(width, height)
	local ok, eid = pcall(function()
		return AssetService:CreateEditableImage({ Size = Vector2.new(width, height) })
	end)
	if ok and eid then
		return eid
	end
	return nil
end

local function CreateRasterIcon(parent, color, drawFn)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.new(0, uiPx(18), 1, 0)
	holder.Position = UDim2.new(0, 0, 0, 0)
	holder.BackgroundTransparency = 1
	holder.Parent = parent

	local img = Instance.new("ImageLabel")
	img.Size = UDim2.new(0, uiPx(14), 0, uiPx(14))
	img.Position = UDim2.new(0.5, -math.floor(uiPx(14) / 2), 0.5, -math.floor(uiPx(14) / 2))
	img.BackgroundTransparency = 1
	img.ImageColor3 = color or Theme.Accent
	img.Parent = holder

	local eid = CreateEditableImageSafe(16, 16)
	local builtOk = false
	if eid then
		builtOk = pcall(function()
			local w, h = 16, 16
			local px = buffer.create(w * h * 4)

			local function setPixel(x, y, a)
				if x < 0 or x >= w or y < 0 or y >= h then return end
				local idx = (y * w + x) * 4
				local prevA = buffer.readu8(px, idx + 3)
				local outA = math.max(prevA, math.clamp(math.floor(a * 255 + 0.5), 0, 255))
				buffer.writeu8(px, idx, 255)
				buffer.writeu8(px, idx + 1, 255)
				buffer.writeu8(px, idx + 2, 255)
				buffer.writeu8(px, idx + 3, outA)
			end

			local function coverCircle(cx, cy, r)
				for y = 0, h - 1 do
					for x = 0, w - 1 do
						local dx = (x + 0.5) - cx
						local dy = (y + 0.5) - cy
						local dist = math.sqrt(dx * dx + dy * dy)
						if dist <= r + 0.6 then
							setPixel(x, y, math.clamp(r + 0.6 - dist, 0, 1))
						end
					end
				end
			end

			local function coverRing(cx, cy, outerR, innerR)
				for y = 0, h - 1 do
					for x = 0, w - 1 do
						local dx = (x + 0.5) - cx
						local dy = (y + 0.5) - cy
						local dist = math.sqrt(dx * dx + dy * dy)
						if dist <= outerR + 0.6 and dist >= innerR - 0.6 then
							local aOuter = math.clamp(outerR + 0.6 - dist, 0, 1)
							local aInner = math.clamp(dist - (innerR - 0.6), 0, 1)
							setPixel(x, y, math.min(aOuter, aInner))
						end
					end
				end
			end

			local function coverSegment(x1, y1, x2, y2, thickness)
				local halfT = thickness * 0.5
				local vx, vy = x2 - x1, y2 - y1
				local lenSq = vx * vx + vy * vy
				for y = 0, h - 1 do
					for x = 0, w - 1 do
						local pxPos = (x + 0.5) - x1
						local pyPos = (y + 0.5) - y1
						local t = lenSq > 0 and math.clamp((pxPos * vx + pyPos * vy) / lenSq, 0, 1) or 0
						local projX = x1 + t * vx
						local projY = y1 + t * vy
						local dist = math.sqrt(((x + 0.5) - projX) ^ 2 + ((y + 0.5) - projY) ^ 2)
						if dist <= halfT + 0.6 then
							setPixel(x, y, math.clamp(halfT + 0.6 - dist, 0, 1))
						end
					end
				end
			end

			drawFn(w, h, setPixel, coverCircle, coverRing, coverSegment)
			eid:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), px)
			img.ImageContent = Content.fromObject(eid)
		end)
	end

	if not builtOk then
		if eid and eid.Destroy then
			pcall(function() eid:Destroy() end)
		end
		img.Image = "rbxasset://textures/ui/GuiImagePlaceholder.png"
	end

	return holder
end

local function BuildPaletteIcon(parent, color)
	return CreateRasterIcon(parent, color, function(_, _, setPixel, coverCircle, coverRing)
		coverRing(8, 8, 7.6, 6.4)
		for y = 0, 15 do
			for x = 0, 15 do
				local dx = (x + 0.5) - 8
				local dy = (y + 0.5) - 8
				local dist = math.sqrt(dx * dx + dy * dy)
				if dist < 6.5 then
					local inCutout = (x >= 10 and x <= 14 and y >= 8 and y <= 13)
					if not inCutout then
						setPixel(x, y, 0.22)
					end
				end
			end
		end
		coverCircle(8, 4, 1.5)
		coverCircle(12, 6.5, 1.5)
		coverCircle(4, 7, 1.5)
		coverCircle(6, 11.5, 1.5)
	end)
end

local function BuildFileImageIcon(parent, color)
	return CreateRasterIcon(parent, color, function(_, _, _, coverCircle, _, coverSegment)
		coverSegment(3.5, 1.0, 9.5, 1.0, 1.25)
		coverSegment(9.5, 1.0, 13.5, 5.0, 1.25)
		coverSegment(13.5, 5.0, 13.5, 14.5, 1.25)
		coverSegment(13.5, 14.5, 3.5, 14.5, 1.25)
		coverSegment(3.5, 14.5, 3.5, 1.0, 1.25)
		coverSegment(9.5, 1.0, 9.5, 5.0, 1.1)
		coverSegment(9.5, 5.0, 13.5, 5.0, 1.1)
		coverCircle(6.5, 5.5, 1.5)
		coverSegment(3.8, 12.2, 6.0, 10.0, 1.2)
		coverSegment(6.0, 10.0, 8.2, 11.6, 1.2)
		coverSegment(8.2, 11.6, 10.8, 8.2, 1.2)
		coverSegment(10.8, 8.2, 13.2, 10.6, 1.2)
	end)
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "KerrHubUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = TargetGui

local uiAlive = true
ScreenGui.Destroying:Connect(function()
	uiAlive = false
end)

local cam = workspace.CurrentCamera
local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
local frameW = math.min(isMobile and 580 or 540, math.max(380, math.floor(vp.X * 0.86)))
local frameH = math.min(isMobile and 375 or 350, math.max(260, math.floor(vp.Y * 0.82)))

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, frameW, 0, frameH)
MainFrame.Position = UDim2.new(0.5, -math.floor(frameW / 2), 0.5, -math.floor(frameH / 2))
MainFrame.BackgroundColor3 = Theme.MainBg
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.Parent = ScreenGui

Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 7)
local MainStroke = Instance.new("UIStroke", MainFrame)
MainStroke.Color = Theme.Border
MainStroke.Thickness = 1

local MainScale = Instance.new("UIScale")
MainScale.Name = "MainUIScale"
MainScale.Scale = userScalePercent / 100
MainScale.Parent = MainFrame

-- Compact toggle button
local toggleSize = isMobile and 56 or 46
local OpenBtn = Instance.new("ImageButton")
OpenBtn.Name = "ToggleBtn"
OpenBtn.Size = UDim2.new(0, toggleSize, 0, toggleSize)
OpenBtn.Position = UDim2.new(0, 14, 0.5, -math.floor(toggleSize / 2))
OpenBtn.BackgroundColor3 = Theme.SidebarBg
OpenBtn.Image = LogoAssetId
OpenBtn.ScaleType = Enum.ScaleType.Crop
OpenBtn.AutoButtonColor = false
OpenBtn.Parent = ScreenGui

Instance.new("UICorner", OpenBtn).CornerRadius = UDim.new(1, 0)
local OpenStroke = Instance.new("UIStroke", OpenBtn)
OpenStroke.Color = Theme.Accent
OpenStroke.Thickness = isMobile and 2 or 1.5

local activeToggleKey = Enum.KeyCode.RightShift

OpenBtn.MouseButton1Click:Connect(function()
	MainFrame.Visible = not MainFrame.Visible
end)

UserInputService.InputBegan:Connect(function(input, gpe)
	if not gpe and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == activeToggleKey then
		MainFrame.Visible = not MainFrame.Visible
	end
end)

local function MakeDraggable(dragHandle, targetFrame)
	local dragging, dragInput, dragStart, startPos
	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = targetFrame.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	dragHandle.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - dragStart
			targetFrame.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end)
end

MakeDraggable(MainFrame, MainFrame)
MakeDraggable(OpenBtn, OpenBtn)

local sidebarW = math.min(isMobile and 145 or 130, math.floor(frameW * 0.26))
local Sidebar = Instance.new("Frame")
Sidebar.Name = "Sidebar"
Sidebar.Size = UDim2.new(0, sidebarW, 1, 0)
Sidebar.BackgroundColor3 = Theme.SidebarBg
Sidebar.BorderSizePixel = 0
Sidebar.Parent = MainFrame

local SidebarDivider = Instance.new("Frame")
SidebarDivider.Size = UDim2.new(0, 1, 1, 0)
SidebarDivider.Position = UDim2.new(1, -1, 0, 0)
SidebarDivider.BackgroundColor3 = Theme.Border
SidebarDivider.BorderSizePixel = 0
SidebarDivider.Parent = Sidebar

local BrandHolder = Instance.new("Frame")
BrandHolder.Name = "BrandHolder"
BrandHolder.Size = UDim2.new(1, 0, 0, uiPx(50))
BrandHolder.BackgroundTransparency = 1
BrandHolder.Parent = Sidebar

local BrandLayout = Instance.new("UIListLayout")
BrandLayout.FillDirection = Enum.FillDirection.Horizontal
BrandLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
BrandLayout.VerticalAlignment = Enum.VerticalAlignment.Center
BrandLayout.SortOrder = Enum.SortOrder.LayoutOrder
BrandLayout.Padding = UDim.new(0, 4)
BrandLayout.Parent = BrandHolder

local BrandKerr = Instance.new("TextLabel")
BrandKerr.Name = "BrandKerr"
BrandKerr.Size = UDim2.new(0, 0, 0, uiPx(24))
BrandKerr.AutomaticSize = Enum.AutomaticSize.X
BrandKerr.BackgroundTransparency = 1
BrandKerr.Text = "KERR"
BrandKerr.Font = Enum.Font.GothamBlack
BrandKerr.TextSize = uiPx(18)
BrandKerr.TextColor3 = Theme.Accent
BrandKerr.LayoutOrder = 1
BrandKerr.Parent = BrandHolder

local BrandHub = Instance.new("TextLabel")
BrandHub.Name = "BrandHub"
BrandHub.Size = UDim2.new(0, 0, 0, uiPx(24))
BrandHub.AutomaticSize = Enum.AutomaticSize.X
BrandHub.BackgroundTransparency = 1
BrandHub.Text = "HUB"
BrandHub.Font = Enum.Font.GothamBlack
BrandHub.TextSize = uiPx(18)
BrandHub.TextColor3 = Theme.TextPrimary
BrandHub.LayoutOrder = 2
BrandHub.Parent = BrandHolder

local TabList = Instance.new("ScrollingFrame")
TabList.Size = UDim2.new(1, 0, 1, -uiPx(54))
TabList.Position = UDim2.new(0, 0, 0, uiPx(50))
TabList.BackgroundTransparency = 1
TabList.BorderSizePixel = 0
TabList.ScrollBarThickness = isMobile and 3 or 0
TabList.CanvasSize = UDim2.new(0, 0, 0, 0)
TabList.AutomaticCanvasSize = Enum.AutomaticSize.Y
TabList.Parent = Sidebar

local TabListLayout = Instance.new("UIListLayout")
TabListLayout.SortOrder = Enum.SortOrder.LayoutOrder
TabListLayout.Padding = UDim.new(0, uiPx(3))
TabListLayout.Parent = TabList

local TabListPad = Instance.new("UIPadding")
TabListPad.PaddingLeft = UDim.new(0, 10)
TabListPad.PaddingRight = UDim.new(0, 10)
TabListPad.Parent = TabList

local RightContainer = Instance.new("Frame")
RightContainer.Name = "RightContainer"
RightContainer.Size = UDim2.new(1, -sidebarW, 1, 0)
RightContainer.Position = UDim2.new(0, sidebarW, 0, 0)
RightContainer.BackgroundTransparency = 1
RightContainer.Parent = MainFrame

local topBarH = uiPx(36)
local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, topBarH)
TopBar.BackgroundTransparency = 1
TopBar.Parent = RightContainer

local SubTabLabel = Instance.new("TextLabel")
SubTabLabel.Size = UDim2.new(0, 140, 1, 0)
SubTabLabel.Position = UDim2.new(0, 14, 0, 0)
SubTabLabel.BackgroundTransparency = 1
SubTabLabel.Text = "Setting"
SubTabLabel.Font = Enum.Font.GothamMedium
SubTabLabel.TextSize = uiPx(11)
SubTabLabel.TextColor3 = Theme.TextSecondary
SubTabLabel.TextXAlignment = Enum.TextXAlignment.Left
SubTabLabel.Parent = TopBar

local TopDivider = Instance.new("Frame")
TopDivider.Size = UDim2.new(1, 0, 0, 1)
TopDivider.Position = UDim2.new(0, 0, 1, -1)
TopDivider.BackgroundColor3 = Theme.Border
TopDivider.BorderSizePixel = 0
TopDivider.Parent = TopBar

local PagesHolder = Instance.new("Frame")
PagesHolder.Size = UDim2.new(1, 0, 1, -topBarH)
PagesHolder.Position = UDim2.new(0, 0, 0, topBarH)
PagesHolder.BackgroundTransparency = 1
PagesHolder.Parent = RightContainer

local Tabs = {}

local function AddCategory(name)
	local Cat = Instance.new("TextLabel")
	Cat.Size = UDim2.new(1, 0, 0, uiPx(18))
	Cat.BackgroundTransparency = 1
	Cat.Text = name
	Cat.Font = Enum.Font.GothamMedium
	Cat.TextSize = uiPx(10)
	Cat.TextColor3 = Theme.TextMuted
	Cat.TextXAlignment = Enum.TextXAlignment.Left
	Cat.Parent = TabList
end

local function CreatePageColumns(page)
	local LeftCol = Instance.new("ScrollingFrame")
	LeftCol.Size = UDim2.new(0.49, -10, 1, -14)
	LeftCol.Position = UDim2.new(0, 10, 0, 8)
	LeftCol.BackgroundTransparency = 1
	LeftCol.BorderSizePixel = 0
	LeftCol.ScrollBarThickness = isMobile and 3 or 2
	LeftCol.ScrollBarImageColor3 = Theme.Border
	LeftCol.AutomaticCanvasSize = Enum.AutomaticSize.Y
	LeftCol.CanvasSize = UDim2.new(0, 0, 0, 0)
	LeftCol.Parent = page

	local LeftLayout = Instance.new("UIListLayout")
	LeftLayout.SortOrder = Enum.SortOrder.LayoutOrder
	LeftLayout.Padding = UDim.new(0, uiPx(5))
	LeftLayout.Parent = LeftCol

	local RightCol = Instance.new("ScrollingFrame")
	RightCol.Size = UDim2.new(0.51, -10, 1, -14)
	RightCol.Position = UDim2.new(0.49, 4, 0, 8)
	RightCol.BackgroundTransparency = 1
	RightCol.BorderSizePixel = 0
	RightCol.ScrollBarThickness = isMobile and 3 or 2
	RightCol.ScrollBarImageColor3 = Theme.Border
	RightCol.AutomaticCanvasSize = Enum.AutomaticSize.Y
	RightCol.CanvasSize = UDim2.new(0, 0, 0, 0)
	RightCol.Parent = page

	local RightLayout = Instance.new("UIListLayout")
	RightLayout.SortOrder = Enum.SortOrder.LayoutOrder
	RightLayout.Padding = UDim.new(0, uiPx(5))
	RightLayout.Parent = RightCol

	return LeftCol, RightCol
end

local function AddTab(name, iconText, subHeaderText)
	local Btn = Instance.new("TextButton")
	Btn.Size = UDim2.new(1, 0, 0, uiPx(26))
	Btn.BackgroundTransparency = 1
	Btn.Text = ""
	Btn.AutoButtonColor = false
	Btn.Parent = TabList

	local Icon
	if iconText == "bi-palette" then
		Icon = BuildPaletteIcon(Btn, Theme.Accent)
	elseif iconText == "bi-file-earmark-image" then
		Icon = BuildFileImageIcon(Btn, Theme.Accent)
	else
		Icon = Instance.new("TextLabel")
		Icon.Size = UDim2.new(0, uiPx(18), 1, 0)
		Icon.Position = UDim2.new(0, 0, 0, 0)
		Icon.BackgroundTransparency = 1
		Icon.Text = iconText
		Icon.Font = Enum.Font.GothamBold
		Icon.TextSize = uiPx(12)
		Icon.TextColor3 = Theme.Accent
		Icon.TextXAlignment = Enum.TextXAlignment.Center
		Icon.Parent = Btn
	end

	local iconOffset = uiPx(21)
	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(1, -iconOffset, 1, 0)
	Label.Position = UDim2.new(0, iconOffset, 0, 0)
	Label.BackgroundTransparency = 1
	Label.Text = name
	Label.Font = Enum.Font.GothamMedium
	Label.TextSize = uiPx(11)
	Label.TextColor3 = Theme.TextSecondary
	Label.TextXAlignment = Enum.TextXAlignment.Left
	Label.Parent = Btn

	local Page = Instance.new("Frame")
	Page.Name = name .. "Page"
	Page.Size = UDim2.new(1, 0, 1, 0)
	Page.BackgroundTransparency = 1
	Page.Visible = false
	Page.Parent = PagesHolder

	local TabData = {
		Button = Btn,
		Label = Label,
		Icon = Icon,
		Page = Page,
		SubHeader = subHeaderText or name,
	}

	Btn.MouseButton1Click:Connect(function()
		for _, t in ipairs(Tabs) do
			t.Page.Visible = false
			TweenService:Create(t.Label, TweenInfo.new(0.15), { TextColor3 = Theme.TextSecondary }):Play()
		end
		Page.Visible = true
		SubTabLabel.Text = TabData.SubHeader
		TweenService:Create(Label, TweenInfo.new(0.15), { TextColor3 = Theme.TextPrimary }):Play()
	end)

	table.insert(Tabs, TabData)
	return Page
end

local function AddSectionHeader(parent, text)
	local Header = Instance.new("TextLabel")
	Header.Size = UDim2.new(1, 0, 0, uiPx(19))
	Header.BackgroundTransparency = 1
	Header.Text = text
	Header.Font = Enum.Font.GothamSemibold
	Header.TextSize = uiPx(11)
	Header.TextColor3 = Theme.TextPrimary
	Header.TextXAlignment = Enum.TextXAlignment.Left
	Header.Parent = parent
end

local function AddButton(parent, labelText, callback)
	local Btn = Instance.new("TextButton")
	Btn.Size = UDim2.new(1, -4, 0, uiPx(24))
	Btn.BackgroundColor3 = Theme.ElementBg
	Btn.Text = labelText
	Btn.Font = Enum.Font.GothamMedium
	Btn.TextSize = uiPx(10)
	Btn.TextColor3 = Theme.TextPrimary
	Btn.AutoButtonColor = false
	Btn.Parent = parent

	Instance.new("UICorner", Btn).CornerRadius = UDim.new(0, 4)
	local Stroke = Instance.new("UIStroke", Btn)
	Stroke.Color = Theme.Border
	Stroke.Thickness = 1

	Btn.MouseButton1Click:Connect(function()
		if callback then callback() end
	end)
	return Btn
end

local function AddInput(parent, labelText, placeholderText, defaultVal, callback)
	local boxH = uiPx(38)
	local BoxFrame = Instance.new("Frame")
	BoxFrame.Size = UDim2.new(1, -4, 0, boxH)
	BoxFrame.BackgroundColor3 = Theme.ElementBg
	BoxFrame.BorderSizePixel = 0
	BoxFrame.Parent = parent

	Instance.new("UICorner", BoxFrame).CornerRadius = UDim.new(0, 4)
	local Stroke = Instance.new("UIStroke", BoxFrame)
	Stroke.Color = Theme.Border
	Stroke.Thickness = 1

	local TitleLabel = Instance.new("TextLabel")
	TitleLabel.Size = UDim2.new(1, -10, 0, uiPx(14))
	TitleLabel.Position = UDim2.new(0, 7, 0, 2)
	TitleLabel.BackgroundTransparency = 1
	TitleLabel.Text = labelText
	TitleLabel.Font = Enum.Font.GothamMedium
	TitleLabel.TextSize = uiPx(10)
	TitleLabel.TextColor3 = Theme.TextSecondary
	TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	TitleLabel.Parent = BoxFrame

	local TextBox = Instance.new("TextBox")
	TextBox.Size = UDim2.new(1, -14, 0, math.max(16, boxH - uiPx(18)))
	TextBox.Position = UDim2.new(0, 7, 0, uiPx(16))
	TextBox.BackgroundTransparency = 1
	TextBox.Text = defaultVal or ""
	TextBox.PlaceholderText = placeholderText or ""
	TextBox.PlaceholderColor3 = Theme.TextMuted
	TextBox.Font = Enum.Font.GothamMedium
	TextBox.TextSize = uiPx(10)
	TextBox.TextColor3 = Theme.TextPrimary
	TextBox.TextXAlignment = Enum.TextXAlignment.Left
	TextBox.ClearTextOnFocus = false
	TextBox.Parent = BoxFrame

	TextBox:GetPropertyChangedSignal("Text"):Connect(function()
		if callback then callback(TextBox.Text) end
	end)
	TextBox.FocusLost:Connect(function()
		if callback then callback(TextBox.Text) end
	end)

	return TextBox
end

local function AddToggle(parent, labelText, defaultState, callback)
	local state = defaultState and true or false
	local rowH = uiPx(23)
	local badgeW = uiPx(28)
	local badgeH = uiPx(14)

	local Row = Instance.new("TextButton")
	Row.Size = UDim2.new(1, -4, 0, rowH)
	Row.BackgroundColor3 = Theme.ElementBg
	Row.Text = ""
	Row.AutoButtonColor = false
	Row.Parent = parent

	Instance.new("UICorner", Row).CornerRadius = UDim.new(0, 4)
	local Stroke = Instance.new("UIStroke", Row)
	Stroke.Color = Theme.Border
	Stroke.Thickness = 1

	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(1, -(badgeW + 12), 1, 0)
	Label.Position = UDim2.new(0, 7, 0, 0)
	Label.BackgroundTransparency = 1
	Label.Text = labelText
	Label.Font = Enum.Font.GothamMedium
	Label.TextSize = uiPx(10)
	Label.TextColor3 = Theme.TextSecondary
	Label.TextXAlignment = Enum.TextXAlignment.Left
	Label.TextTruncate = Enum.TextTruncate.AtEnd
	Label.Parent = Row

	local Badge = Instance.new("TextLabel")
	Badge.Size = UDim2.new(0, badgeW, 0, badgeH)
	Badge.Position = UDim2.new(1, -(badgeW + 5), 0.5, -math.floor(badgeH / 2))
	Badge.Font = Enum.Font.GothamBold
	Badge.TextSize = uiPx(8)
	Badge.Parent = Row
	Instance.new("UICorner", Badge).CornerRadius = UDim.new(0, 3)

	local function refreshVisual()
		if state then
			Badge.Text = "ON"
			Badge.BackgroundColor3 = Theme.Accent
			Badge.TextColor3 = Theme.TextPrimary
			Label.TextColor3 = Theme.TextPrimary
		else
			Badge.Text = "OFF"
			Badge.BackgroundColor3 = Theme.SidebarBg
			Badge.TextColor3 = Theme.TextMuted
			Label.TextColor3 = Theme.TextSecondary
		end
	end

	refreshVisual()

	Row.MouseButton1Click:Connect(function()
		state = not state
		refreshVisual()
		if callback then callback(state) end
	end)

	return {
		Set = function(v)
			state = v and true or false
			refreshVisual()
		end,
		Get = function()
			return state
		end,
	}
end

local function AddParagraph(parent, titleText, descText, accentColor)
	local Card = Instance.new("Frame")
	Card.Size = UDim2.new(1, -4, 0, 0)
	Card.AutomaticSize = Enum.AutomaticSize.Y
	Card.BackgroundColor3 = Theme.ElementBg
	Card.BorderSizePixel = 0
	Card.Parent = parent

	Instance.new("UICorner", Card).CornerRadius = UDim.new(0, 4)
	local Stroke = Instance.new("UIStroke", Card)
	Stroke.Color = accentColor or Theme.Border
	Stroke.Thickness = 1

	local Pad = Instance.new("UIPadding", Card)
	Pad.PaddingTop = UDim.new(0, 5)
	Pad.PaddingBottom = UDim.new(0, 5)
	Pad.PaddingLeft = UDim.new(0, 7)
	Pad.PaddingRight = UDim.new(0, 7)

	local Layout = Instance.new("UIListLayout", Card)
	Layout.SortOrder = Enum.SortOrder.LayoutOrder
	Layout.Padding = UDim.new(0, 2)

	local TitleLbl = Instance.new("TextLabel")
	TitleLbl.Size = UDim2.new(1, 0, 0, uiPx(14))
	TitleLbl.BackgroundTransparency = 1
	TitleLbl.Text = titleText
	TitleLbl.Font = Enum.Font.GothamSemibold
	TitleLbl.TextSize = uiPx(10)
	TitleLbl.TextColor3 = accentColor or Theme.TextPrimary
	TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
	TitleLbl.LayoutOrder = 1
	TitleLbl.Parent = Card

	local DescLbl = Instance.new("TextLabel")
	DescLbl.Size = UDim2.new(1, 0, 0, 0)
	DescLbl.AutomaticSize = Enum.AutomaticSize.Y
	DescLbl.BackgroundTransparency = 1
	DescLbl.Text = descText
	DescLbl.Font = Enum.Font.GothamMedium
	DescLbl.TextSize = uiPx(9)
	DescLbl.TextColor3 = Theme.TextSecondary
	DescLbl.TextXAlignment = Enum.TextXAlignment.Left
	DescLbl.TextWrapped = true
	DescLbl.LayoutOrder = 2
	DescLbl.Parent = Card

	return Card
end

local function AddStatusReadout(parent)
	local Card = Instance.new("Frame")
	Card.Size = UDim2.new(1, -4, 0, 0)
	Card.AutomaticSize = Enum.AutomaticSize.Y
	Card.BackgroundColor3 = Theme.ElementBg
	Card.BorderSizePixel = 0
	Card.Parent = parent

	Instance.new("UICorner", Card).CornerRadius = UDim.new(0, 4)
	local Stroke = Instance.new("UIStroke", Card)
	Stroke.Color = Theme.Border
	Stroke.Thickness = 1

	local Pad = Instance.new("UIPadding", Card)
	Pad.PaddingTop = UDim.new(0, 5)
	Pad.PaddingBottom = UDim.new(0, 5)
	Pad.PaddingLeft = UDim.new(0, 7)
	Pad.PaddingRight = UDim.new(0, 7)

	local Layout = Instance.new("UIListLayout", Card)
	Layout.SortOrder = Enum.SortOrder.LayoutOrder
	Layout.Padding = UDim.new(0, 2)

	local StatusLbl = Instance.new("TextLabel")
	StatusLbl.Size = UDim2.new(1, 0, 0, 0)
	StatusLbl.AutomaticSize = Enum.AutomaticSize.Y
	StatusLbl.BackgroundTransparency = 1
	StatusLbl.Text = "Idle"
	StatusLbl.Font = Enum.Font.GothamSemibold
	StatusLbl.TextSize = uiPx(10)
	StatusLbl.TextColor3 = Theme.TextSecondary
	StatusLbl.TextXAlignment = Enum.TextXAlignment.Left
	StatusLbl.TextWrapped = true
	StatusLbl.LayoutOrder = 1
	StatusLbl.Parent = Card

	local HistoryLbl = Instance.new("TextLabel")
	HistoryLbl.Size = UDim2.new(1, 0, 0, 0)
	HistoryLbl.AutomaticSize = Enum.AutomaticSize.Y
	HistoryLbl.BackgroundTransparency = 1
	HistoryLbl.Text = ""
	HistoryLbl.Font = Enum.Font.GothamMedium
	HistoryLbl.TextSize = uiPx(9)
	HistoryLbl.TextColor3 = Theme.TextMuted
	HistoryLbl.TextXAlignment = Enum.TextXAlignment.Left
	HistoryLbl.TextWrapped = true
	HistoryLbl.LayoutOrder = 2
	HistoryLbl.Parent = Card

	local history = {}
	local function setLog(msg, isWarn)
		StatusLbl.Text = msg
		if isWarn then
			StatusLbl.TextColor3 = Color3.fromRGB(224, 72, 72)
			Stroke.Color = Color3.fromRGB(224, 72, 72)
		elseif msg == "done." then
			StatusLbl.TextColor3 = Color3.fromRGB(67, 181, 129)
			Stroke.Color = Color3.fromRGB(67, 181, 129)
		else
			StatusLbl.TextColor3 = Theme.Accent
			Stroke.Color = Theme.Accent
		end
		table.insert(history, 1, (isWarn and "[WARN] " or "[LOG] ") .. msg)
		while #history > 4 do
			table.remove(history)
		end
		HistoryLbl.Text = table.concat(history, "\n")
	end

	return setLog
end

local function AddKeybind(parent, labelText, defaultKeyName, callback)
	local rowH = uiPx(24)
	local bindW = uiPx(82)
	local bindH = uiPx(20)
	local lblW = uiPx(38)

	local Row = Instance.new("Frame")
	Row.Size = UDim2.new(1, -4, 0, rowH)
	Row.BackgroundTransparency = 1
	Row.Parent = parent

	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(0, lblW, 1, 0)
	Label.BackgroundTransparency = 1
	Label.Text = labelText
	Label.Font = Enum.Font.GothamMedium
	Label.TextSize = uiPx(10)
	Label.TextColor3 = Theme.TextSecondary
	Label.TextXAlignment = Enum.TextXAlignment.Left
	Label.Parent = Row

	local BindBtn = Instance.new("TextButton")
	BindBtn.Size = UDim2.new(0, bindW, 0, bindH)
	BindBtn.Position = UDim2.new(0, lblW + 2, 0.5, -math.floor(bindH / 2))
	BindBtn.BackgroundColor3 = Theme.ElementBg
	BindBtn.Text = defaultKeyName
	BindBtn.Font = Enum.Font.GothamMedium
	BindBtn.TextSize = uiPx(10)
	BindBtn.TextColor3 = Theme.TextPrimary
	BindBtn.AutoButtonColor = false
	BindBtn.Parent = Row

	Instance.new("UICorner", BindBtn).CornerRadius = UDim.new(0, 4)
	local Stroke = Instance.new("UIStroke", BindBtn)
	Stroke.Color = Theme.Border
	Stroke.Thickness = 1

	local Listening = false
	BindBtn.MouseButton1Click:Connect(function()
		Listening = true
		BindBtn.Text = "..."
	end)

	UserInputService.InputBegan:Connect(function(input)
		if not Listening then return end
		if input.UserInputType == Enum.UserInputType.Keyboard then
			Listening = false
			BindBtn.Text = input.KeyCode.Name
			if callback then callback(input.KeyCode) end
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			Listening = false
			BindBtn.Text = "Right Mouse"
			if callback then callback(input.UserInputType) end
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			Listening = false
			BindBtn.Text = "Left Mouse"
			if callback then callback(input.UserInputType) end
		end
	end)
end

local function GetEffectiveScale()
	return MainScale and MainScale.Scale or 1
end

local function AddSlider(parent, labelText, minVal, maxVal, defaultVal, decimals, callback)
	local Value = math.clamp(defaultVal, minVal, maxVal)
	local rowH = uiPx(24)
	local trackW = uiPx(108)
	local trackH = uiPx(20)
	local thumbW = uiPx(6)
	local thumbH = uiPx(14)
	local gap = uiPx(7)

	local Row = Instance.new("Frame")
	Row.Size = UDim2.new(1, -4, 0, rowH)
	Row.BackgroundTransparency = 1
	Row.Parent = parent

	local Track = Instance.new("TextButton")
	Track.Size = UDim2.new(0, trackW, 0, trackH)
	Track.Position = UDim2.new(0, 0, 0.5, -math.floor(trackH / 2))
	Track.BackgroundColor3 = Theme.ElementBg
	Track.Text = ""
	Track.AutoButtonColor = false
	Track.Parent = Row

	Instance.new("UICorner", Track).CornerRadius = UDim.new(0, 4)
	local TrackStroke = Instance.new("UIStroke", Track)
	TrackStroke.Color = Theme.Border
	TrackStroke.Thickness = 1

	local Thumb = Instance.new("Frame")
	Thumb.Size = UDim2.new(0, thumbW, 0, thumbH)
	Thumb.BackgroundColor3 = Theme.Accent
	Thumb.BorderSizePixel = 0
	Thumb.ZIndex = 2
	Thumb.Parent = Track

	Instance.new("UICorner", Thumb).CornerRadius = UDim.new(0, 2)

	local ValueLabel = Instance.new("TextLabel")
	ValueLabel.Size = UDim2.new(1, 0, 1, 0)
	ValueLabel.BackgroundTransparency = 1
	ValueLabel.Font = Enum.Font.GothamMedium
	ValueLabel.TextSize = uiPx(10)
	ValueLabel.TextColor3 = Theme.TextPrimary
	ValueLabel.ZIndex = 3
	ValueLabel.Parent = Track

	local RightLabel = Instance.new("TextLabel")
	RightLabel.Size = UDim2.new(1, -(trackW + gap), 1, 0)
	RightLabel.Position = UDim2.new(0, trackW + gap, 0, 0)
	RightLabel.BackgroundTransparency = 1
	RightLabel.Text = labelText
	RightLabel.Font = Enum.Font.GothamMedium
	RightLabel.TextSize = uiPx(10)
	RightLabel.TextColor3 = Theme.TextSecondary
	RightLabel.TextXAlignment = Enum.TextXAlignment.Left
	RightLabel.TextTruncate = Enum.TextTruncate.AtEnd
	RightLabel.Parent = Row

	local function UpdateVisual(val)
		Value = math.clamp(val, minVal, maxVal)
		local denom = math.max(1e-9, maxVal - minVal)
		local alpha = (Value - minVal) / denom
		local maxOffset = math.max(0, trackW - thumbW - 4)
		Thumb.Position = UDim2.new(0, 2 + (alpha * maxOffset), 0.5, -math.floor(thumbH / 2))
		if decimals and decimals > 0 then
			ValueLabel.Text = string.format("%." .. decimals .. "f", Value)
		else
			ValueLabel.Text = tostring(math.floor(Value + 0.5))
		end
		if callback then
			callback(Value)
		end
	end

	UpdateVisual(Value)

	local Sliding = false
	local function UpdateFromInput(input)
		local scaleFactor = GetEffectiveScale()
		local scaledWidth = Track.AbsoluteSize.X * scaleFactor
		if scaledWidth <= 0 then return end
		local relX = math.clamp(input.Position.X - Track.AbsolutePosition.X, 0, scaledWidth)
		local alpha = relX / scaledWidth
		local raw = minVal + (maxVal - minVal) * alpha
		if not decimals or decimals == 0 then
			raw = math.floor(raw + 0.5)
		else
			local mult = 10 ^ decimals
			raw = math.floor(raw * mult + 0.5) / mult
		end
		UpdateVisual(raw)
	end

	Track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			Sliding = true
			UpdateFromInput(input)
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if Sliding and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			UpdateFromInput(input)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			Sliding = false
		end
	end)

	return { Set = UpdateVisual, Get = function() return Value end }
end

local function AddDropdown(parent, labelText, options, defaultOption, callback)
	local Selected = defaultOption or options[1]
	local Open = false
	local rowH = uiPx(24)
	local boxW = uiPx(108)
	local boxH = uiPx(20)
	local optH = uiPx(20)
	local gap = uiPx(7)

	local Wrapper = Instance.new("Frame")
	Wrapper.Size = UDim2.new(1, -4, 0, rowH)
	Wrapper.BackgroundTransparency = 1
	Wrapper.ClipsDescendants = true
	Wrapper.Parent = parent

	local Box = Instance.new("TextButton")
	Box.Size = UDim2.new(0, boxW, 0, boxH)
	Box.Position = UDim2.new(0, 0, 0, 2)
	Box.BackgroundColor3 = Theme.ElementBg
	Box.Text = ""
	Box.AutoButtonColor = false
	Box.Parent = Wrapper

	Instance.new("UICorner", Box).CornerRadius = UDim.new(0, 4)
	local BoxStroke = Instance.new("UIStroke", Box)
	BoxStroke.Color = Theme.Border
	BoxStroke.Thickness = 1

	local SelectedText = Instance.new("TextLabel")
	SelectedText.Size = UDim2.new(1, -20, 1, 0)
	SelectedText.Position = UDim2.new(0, 8, 0, 0)
	SelectedText.BackgroundTransparency = 1
	SelectedText.Text = Selected
	SelectedText.Font = Enum.Font.GothamMedium
	SelectedText.TextSize = uiPx(10)
	SelectedText.TextColor3 = Theme.TextPrimary
	SelectedText.TextXAlignment = Enum.TextXAlignment.Left
	SelectedText.Parent = Box

	local Arrow = Instance.new("TextLabel")
	Arrow.Size = UDim2.new(0, 16, 1, 0)
	Arrow.Position = UDim2.new(1, -17, 0, 0)
	Arrow.BackgroundTransparency = 1
	Arrow.Text = "▼"
	Arrow.Font = Enum.Font.GothamBold
	Arrow.TextSize = uiPx(8)
	Arrow.TextColor3 = Theme.TextPrimary
	Arrow.Parent = Box

	local RightLabel = Instance.new("TextLabel")
	RightLabel.Size = UDim2.new(1, -(boxW + gap), 0, rowH)
	RightLabel.Position = UDim2.new(0, boxW + gap, 0, 0)
	RightLabel.BackgroundTransparency = 1
	RightLabel.Text = labelText
	RightLabel.Font = Enum.Font.GothamMedium
	RightLabel.TextSize = uiPx(10)
	RightLabel.TextColor3 = Theme.TextSecondary
	RightLabel.TextXAlignment = Enum.TextXAlignment.Left
	RightLabel.TextTruncate = Enum.TextTruncate.AtEnd
	RightLabel.Parent = Wrapper

	local ListFrame = Instance.new("Frame")
	ListFrame.Size = UDim2.new(0, boxW, 0, #options * optH)
	ListFrame.Position = UDim2.new(0, 0, 0, rowH)
	ListFrame.BackgroundColor3 = Theme.ElementBg
	ListFrame.BorderSizePixel = 0
	ListFrame.Parent = Wrapper

	Instance.new("UICorner", ListFrame).CornerRadius = UDim.new(0, 4)
	local ListLayout = Instance.new("UIListLayout", ListFrame)
	ListLayout.SortOrder = Enum.SortOrder.LayoutOrder

	local function setOption(opt, silent)
		Selected = opt
		SelectedText.Text = opt
		Open = false
		TweenService:Create(Wrapper, TweenInfo.new(0.16), { Size = UDim2.new(1, -4, 0, rowH) }):Play()
		if not silent and callback then callback(opt) end
	end

	for _, opt in ipairs(options) do
		local OptBtn = Instance.new("TextButton")
		OptBtn.Size = UDim2.new(1, 0, 0, optH)
		OptBtn.BackgroundTransparency = 1
		OptBtn.Text = "   " .. opt
		OptBtn.Font = Enum.Font.GothamMedium
		OptBtn.TextSize = uiPx(10)
		OptBtn.TextColor3 = Theme.TextSecondary
		OptBtn.TextXAlignment = Enum.TextXAlignment.Left
		OptBtn.Parent = ListFrame

		OptBtn.MouseButton1Click:Connect(function()
			setOption(opt, false)
		end)
	end

	Box.MouseButton1Click:Connect(function()
		Open = not Open
		local targetH = Open and (rowH + 2 + (#options * optH)) or rowH
		TweenService:Create(Wrapper, TweenInfo.new(0.16), { Size = UDim2.new(1, -4, 0, targetH) }):Play()
	end)

	return {
		Set = function(opt)
			setOption(opt, true)
		end,
		Get = function()
			return Selected
		end,
	}
end

local modules = {}
local cache = {}
local function drequire(name)
	if cache[name] ~= nil then return cache[name] end
	local module_func = modules[name]
	if not module_func then error("module '" .. name .. "' not found in bundle", 2) end
	cache[name] = true
	local result = module_func()
	if result ~= nil then cache[name] = result end
	return cache[name]
end

modules["PNGLib\\Chunks\\bKGD.lua"] = function()
	return function(file, chunk)
		local data = chunk.Data
		local bitDepth = (2 ^ file.BitDepth) - 1
		if file.ColorType == 3 then
			file.BackgroundColor = file.Palette[data:ReadByte()]
		elseif file.ColorType == 0 or file.ColorType == 4 then
			file.BackgroundColor = Color3.fromHSV(0, 0, data:ReadUInt16() / bitDepth)
		elseif file.ColorType == 2 or file.ColorType == 6 then
			file.BackgroundColor = Color3.new(data:ReadUInt16() / bitDepth, data:ReadUInt16() / bitDepth, data:ReadUInt16() / bitDepth)
		end
	end
end
modules["PNGLib\\Chunks\\cHRM.lua"] = function()
	local colors = {"White", "Red", "Green", "Blue"}
	return function(file, chunk)
		local chrome = {}
		for i = 1, 4 do
			chrome[colors[i]] = { [1] = chunk.Data:ReadUInt32() / 10e4; [2] = chunk.Data:ReadUInt32() / 10e4; }
		end
		file.Chromaticity = chrome
	end
end
modules["PNGLib\\Chunks\\gAMA.lua"] = function() return function(file, chunk) file.Gamma = chunk.Data:ReadUInt32() / 10e4 end end
modules["PNGLib\\Chunks\\IDAT.lua"] = function()
	return function(file, chunk)
		file.Hash = bit32.bxor(file.Hash or 0, chunk.CRC)
		file.ZlibStream = file.ZlibStream .. chunk.Data.Buffer
	end
end
modules["PNGLib\\Chunks\\IEND.lua"] = function() return function(file) file.Reading = nil end end
modules["PNGLib\\Chunks\\IHDR.lua"] = function()
	return function(file, chunk)
		local d = chunk.Data
		file.Width, file.Height, file.BitDepth, file.ColorType = d:ReadInt32(), d:ReadInt32(), d:ReadByte(), d:ReadByte()
		file.Methods = { Compression = d:ReadByte(), Filtering = d:ReadByte(), Interlace = d:ReadByte() }
	end
end
modules["PNGLib\\Chunks\\PLTE.lua"] = function()
	return function(file, chunk)
		file.Palette = file.Palette or {}
		local p = chunk.Data:ReadAllBytes()
		for i = 1, #p, 3 do table.insert(file.Palette, Color3.fromRGB(p[i], p[i+1], p[i+2])) end
	end
end
modules["PNGLib\\Chunks\\sRGB.lua"] = function() return function(file, chunk) file.RenderIntent = chunk.Data:ReadByte() end end
modules["PNGLib\\Chunks\\tEXt.lua"] = function()
	return function(file, chunk)
		local key, val = "", ""
		for byte in chunk.Data:IterateBytes() do
			local ch = string.char(byte)
			if ch == "\0" then key, val = val, "" else val = val .. ch end
		end
		file.Metadata[key] = val
	end
end
modules["PNGLib\\Chunks\\tIME.lua"] = function()
	return function(file, chunk)
		local d = chunk.Data
		file.TimeStamp = { Year = d:ReadUInt16(), Month = d:ReadByte(), Day = d:ReadByte(), Hour = d:ReadByte(), Minute = d:ReadByte(), Second = d:ReadByte() }
	end
end
modules["PNGLib\\Chunks\\tRNS.lua"] = function()
	return function(file, chunk)
		local d = chunk.Data
		local bitDepth = (2 ^ file.BitDepth) - 1
		if file.ColorType == 3 then
			local map = {}
			for i = 1, #file.Palette do map[i] = d:ReadByte() or 255 end
			file.AlphaData = map
		elseif file.ColorType == 0 then
			file.Alpha = d:ReadUInt16() / bitDepth
		elseif file.ColorType == 2 then
			file.Alpha = Color3.new(d:ReadUInt16() / bitDepth, d:ReadUInt16() / bitDepth, d:ReadUInt16() / bitDepth)
		end
	end
end

modules["PNGLib\\Modules\\BinaryReader.lua"] = function()
	local BinaryReader = {}
	BinaryReader.__index = BinaryReader
	function BinaryReader.new(buffer) return setmetatable({ Position = 1, Buffer = buffer, Length = #buffer }, BinaryReader) end
	function BinaryReader:ReadByte()
		if self.Position <= self.Length then
			local b = self.Buffer:sub(self.Position, self.Position):byte()
			self.Position = self.Position + 1
			return b
		end
	end
	function BinaryReader:ReadBytes(count, asArray)
		local t = {}
		for i = 1, count do t[i] = self:ReadByte() end
		return asArray and t or unpack(t)
	end
	function BinaryReader:ReadAllBytes() return self:ReadBytes(self.Length, true) end
	function BinaryReader:IterateBytes() return function() return self:ReadByte() end end
	function BinaryReader:ReadUInt16() local u, l = self:ReadBytes(2); return ((u or 0) * 256) + (l or 0) end
	function BinaryReader:ReadUInt32() return (self:ReadUInt16() * 65536) + self:ReadUInt16() end
	function BinaryReader:ReadInt32()
		local v = self:ReadUInt32()
		return v >= 2147483648 and v - 4294967296 or v
	end
	function BinaryReader:ReadString(length)
		length = length or self:ReadByte()
		local nextPos = math.min(self.Length + 1, self.Position + length)
		local s = self.Buffer:sub(self.Position, nextPos - 1)
		self.Position = nextPos
		return s
	end
	function BinaryReader:ForkReader(length) return BinaryReader.new(self:ReadString(length)) end
	return BinaryReader
end

modules["PNGLib\\Modules\\Deflate.lua"] = function()
	local Deflate = {}
	local band, lshift, rshift = bit32.band, bit32.lshift, bit32.rshift
	local lens = { [0]=3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258 }
	local lext = { [0]=0,0,0,0,0,0,0,0,1,1,1,1,2,2,2,2,3,3,3,3,4,4,4,4,5,5,5,5,0 }
	local dists = { [0]=1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577 }
	local dext = { [0]=0,0,0,0,1,1,2,2,3,3,4,4,5,5,6,6,7,7,8,8,9,9,10,10,11,11,12,12,13,13 }
	local order = { 16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15 }
	local fixedLit = {0,8,144,9,256,7,280,8,288}
	local fixedDist = {0,5,32}
	local function memoize(fn)
		return setmetatable({}, { __index = function(t, k) local v = fn(k); t[k] = v; return v end })
	end
	local pow2 = memoize(function(n) return 2 ^ n end)
	local function createBitStream(reader)
		local buf, left, s = 0, 0, {}
		function s:GetBitsLeft() return left end
		function s:Read(count)
			count = count or 1
			while left < count do
				local b = reader:ReadByte()
				if not b then return end
				buf = buf + lshift(b, left); left = left + 8
			end
			local bits = count == 0 and 0 or (count == 32 and buf or band(buf, rshift(2^32 - 1, 32 - count)))
			buf = count == 32 and 0 or rshift(buf, count)
			left = left - count
			return bits
		end
		return s
	end
	local function msb(bits, n)
		local r = 0
		for _ = 1, n do r = lshift(r, 1) + band(bits, 1); bits = rshift(bits, 1) end
		return r
	end
	local function createHuffmanTable(init, isFull)
		local h = {}
		if isFull then
			for val, nb in pairs(init) do if nb ~= 0 then h[#h+1] = { Value = val, NumBits = nb } end end
		else
			for i = 1, #init - 2, 2 do
				local nb = init[i+1]
				if nb ~= 0 then for val = init[i], init[i+2]-1 do h[#h+1] = { Value = val, NumBits = nb } end end
			end
		end
		table.sort(h, function(a, b) return a.NumBits == b.NumBits and a.Value < b.Value or a.NumBits < b.NumBits end)
		local code, nb, minBits, look = 1, 0, math.huge, {}
		for _, sl in ipairs(h) do
			if sl.NumBits ~= nb then code = code * pow2[sl.NumBits - nb]; nb = sl.NumBits end
			sl.Code, code = code, code + 1
			minBits = math.min(minBits, sl.NumBits)
			look[sl.Code] = sl.Value
		end
		local firstCode = memoize(function(bits) return pow2[minBits] + msb(bits, minBits) end)
		function h:Read(bs)
			local c, n = 1, 0
			while true do
				if n == 0 then c, n = firstCode[bs:Read(minBits)], minBits else c, n = c * 2 + bs:Read(), n + 1 end
				if look[c] then return look[c] end
			end
		end
		return h
	end
	function Deflate:InflateZlib(io)
		local bs = createBitStream(io.Input)
		local cm = bs:Read(4); local cinfo = bs:Read(4); local fcheck = bs:Read(5); local fdict = bs:Read(1); local flevel = bs:Read(2)
		if cm ~= 8 or fdict == 1 or ((cinfo*16+cm)*256 + (fcheck+fdict*32+flevel*64)) % 31 ~= 0 then error("bad zlib") end
		local win, pos = {}, 1
		local function write(b) io.Output(b); win[pos] = b; pos = pos % 32768 + 1 end
		repeat
			local bFinal, bType = bs:Read(1), bs:Read(2)
			if bType == 0 then
				bs:Read(bs:GetBitsLeft()); local len = bs:Read(16); bs:Read(16)
				for _ = 1, len do write(bs:Read(8)) end
			else
				local lt, dt
				if bType == 1 then lt, dt = createHuffmanTable(fixedLit), createHuffmanTable(fixedDist)
				else
					local nL, nD, nC = bs:Read(5), bs:Read(5), bs:Read(4)
					local cl = {}
					for i = 1, nC + 4 do cl[order[i]] = bs:Read(3) end
					cl = createHuffmanTable(cl, true)
					local function dec(n)
						local init, val, nb = {}, 0, 0
						while val < n do
							local r = cl:Read(bs)
							local rep = r <= 15 and (nb = r; 1) or (r == 16 and (3 + bs:Read(2)) or (r == 17 and (nb = 0; 3 + bs:Read(3)) or (nb = 0; 11 + bs:Read(7))))
							for _ = 1, rep do init[val] = nb; val = val + 1 end
						end
						return createHuffmanTable(init, true)
					end
					lt, dt = dec(nL + 257), dec(nD + 1)
				end
				while true do
					local v = lt:Read(bs)
					if v < 256 then write(v)
					elseif v == 256 then break
					else
						local len = lens[v-257] + bs:Read(lext[v-257])
						local dv = dt:Read(bs)
						local dist = dists[dv] + bs:Read(dext[dv])
						for _ = 1, len do write(win[(pos - 1 - dist) % 32768 + 1]) end
					end
				end
			end
		until bFinal ~= 0
		bs:Read(bs:GetBitsLeft())
	end
	return Deflate
end

modules["PNGLib\\Modules\\Unfilter.lua"] = function()
	local U = {}
	function U:None(s, p, _, r) for i = 1, #s do p[r][i] = s[i] end end
	function U:Sub(s, p, bpp, r)
		for i = 1, bpp do p[r][i] = s[i] end
		for i = bpp+1, #s do p[r][i] = bit32.band(s[i] + p[r][i-bpp], 0xFF) end
	end
	function U:Up(s, p, _, r)
		if r == 1 then self:None(s, p, 1, r) return end
		for i = 1, #s do p[r][i] = bit32.band(s[i] + p[r-1][i], 0xFF) end
	end
	function U:Average(s, p, bpp, r)
		for i = 1, bpp do p[r][i] = bit32.band(s[i] + bit32.rshift(r > 1 and p[r-1][i] or 0, 1), 0xFF) end
		for i = bpp+1, #s do p[r][i] = bit32.band(s[i] + bit32.rshift((p[r][i-bpp] or 0) + (r > 1 and p[r-1][i] or 0), 1), 0xFF) end
	end
	function U:Paeth(s, p, bpp, r)
		if r == 1 then self:Sub(s, p, bpp, r) return end
		for i = 1, bpp do p[r][i] = bit32.band(s[i] + p[r-1][i], 0xFF) end
		for i = bpp+1, #s do
			local a, b, c = p[r][i-bpp], p[r-1][i], p[r-1][i-bpp]
			local pr = math.abs(a+b-c-a) <= math.abs(a+b-c-b) and (math.abs(a+b-c-a) <= math.abs(a+b-c-c) and a or c) or (math.abs(a+b-c-b) <= math.abs(a+b-c-c) and b or c)
			p[r][i] = bit32.band(s[i] + pr, 0xFF)
		end
	end
	return U
end

modules["modules.standard.png"] = function()
	local PNG = {}; PNG.__index = PNG
	local chunks, mods = {}, {}
	for _, m in ipairs({ "bKGD","cHRM","gAMA","IDAT","IEND","IHDR","PLTE","sRGB","tEXt","tIME","tRNS" }) do
		chunks[m] = drequire("PNGLib\\Chunks\\" .. m .. ".lua")
	end
	for _, m in ipairs({ "BinaryReader","Deflate","Unfilter" }) do
		mods[m] = drequire("PNGLib\\Modules\\" .. m .. ".lua")
	end
	function PNG:GetPixel(x, y)
		x = math.clamp(math.floor(x + 0.5), 1, self.Width)
		y = math.clamp(math.floor(y + 0.5), 1, self.Height)
		local row, i0 = self.Bitmap[y], (x - 1) * self.BytesPerPixel + 1
		if self.ColorType == 0 then return Color3.fromHSV(0, 0, row[i0] or 0), 255
		elseif self.ColorType == 2 then return Color3.fromRGB(row[i0] or 0, row[i0+1] or 0, row[i0+2] or 0), 255
		elseif self.ColorType == 3 then local idx = (row[i0] or 0) + 1; return (self.Palette and self.Palette[idx]) or Color3.new(), (self.AlphaData and self.AlphaData[idx]) or 255
		elseif self.ColorType == 4 then return Color3.fromHSV(0, 0, row[i0] or 0), row[i0+1] or 255
		else return Color3.fromRGB(row[i0] or 0, row[i0+1] or 0, row[i0+2] or 0), row[i0+3] or 255 end
	end
	function PNG.new(buf)
		local r = mods.BinaryReader.new(buf)
		local f = { Metadata = {}, Reading = true, ZlibStream = "" }
		if r:ReadString(8) ~= "\137PNG\r\n\26\n" then error("not PNG") end
		while f.Reading do
			local len, ct = r:ReadInt32(), r:ReadString(4)
			local d, crc = len > 0 and r:ForkReader(len), len > 0 and r:ReadUInt32()
			if chunks[ct] then chunks[ct](f, { Length = len, Type = ct, Data = d, CRC = crc }) end
		end
		local out = {}
		mods.Deflate:InflateZlib({ Input = mods.BinaryReader.new(f.ZlibStream), Output = function(b) out[#out+1] = string.char(b) end })
		local br = mods.BinaryReader.new(table.concat(out))
		local ch = (f.ColorType == 0 or f.ColorType == 3) and 1 or (f.ColorType == 4 and 2 or (f.ColorType == 2 and 3 or 4))
		local bpp = math.max(1, ch * (f.BitDepth / 8))
		f.BytesPerPixel, f.Bitmap = bpp, {}
		for row = 1, f.Height do
			local ft, sl = br:ReadByte(), br:ReadBytes(f.Width * bpp, true)
			f.Bitmap[row] = {}
			if ft == 0 then mods.Unfilter:None(sl, f.Bitmap, bpp, row)
			elseif ft == 1 then mods.Unfilter:Sub(sl, f.Bitmap, bpp, row)
			elseif ft == 2 then mods.Unfilter:Up(sl, f.Bitmap, bpp, row)
			elseif ft == 3 then mods.Unfilter:Average(sl, f.Bitmap, bpp, row)
			else mods.Unfilter:Paeth(sl, f.Bitmap, bpp, row) end
		end
		return setmetatable(f, PNG)
	end
	return PNG
end

modules["modules.standard.jpeg.BitBuffer"] = function()
	local B = { Bytes = "", Size = 0, ByteIndex = 0, CurrentByte = 0, Bit = 0 }; B.__index = B
	function B.New(d) return setmetatable({ Bytes = d, Size = #d, ByteIndex = 0, CurrentByte = 0, Bit = 0 }, B) end
	function B:ReadBit()
		if self.Bit == 0 then
			self.ByteIndex = self.ByteIndex + 1
			local nb = string.unpack(">I1", self.Bytes, self.ByteIndex)
			if nb == 0x00 and self.CurrentByte == 0xFF then self.ByteIndex = self.ByteIndex + 1; nb = string.unpack(">I1", self.Bytes, self.ByteIndex) end
			self.CurrentByte = nb
		end
		local bit = bit32.band(bit32.rshift(self.CurrentByte, 7 - self.Bit), 1)
		self.Bit = bit32.band(self.Bit + 1, 7)
		return bit
	end
	function B:ReadBits(n) local r = 0; for _ = 1, n do r = bit32.bor(bit32.lshift(r, 1), self:ReadBit()) end; return r end
	function B:ReadBytes(n)
		if self.Bit ~= 0 then self.Bit = 0 end
		local r = 0
		for _ = 1, n do self.ByteIndex = self.ByteIndex + 1; self.CurrentByte = string.unpack(">I1", self.Bytes, self.ByteIndex); r = bit32.bor(bit32.lshift(r, 8), self.CurrentByte) end
		return r
	end
	function B:Align() self.Bit = 0 end
	function B:IsEmpty() return self.Size <= self.ByteIndex end
	return B
end

modules["modules.standard.jpeg.HuffmanTree"] = function()
	local H = { Root = {} }; H.__index = H
	function H.New() return setmetatable({ Root = {} }, H) end
	function H:AddCode(code, bits, val)
		local cur = self.Root
		for i = 1, bits do local b = bit32.band(bit32.rshift(code, bits - i), 1); cur[b] = cur[b] or {}; cur = cur[b] end
		cur.Value = val
	end
	return H
end

modules["modules.standard.jpeg.IDCT"] = function()
	local c1,c2,c3,c4,c5,c6,c7 = math.cos(math.pi/16)/2, math.cos(2*math.pi/16)/2, math.cos(3*math.pi/16)/2, math.cos(4*math.pi/16)/2, math.cos(5*math.pi/16)/2, math.cos(6*math.pi/16)/2, math.cos(7*math.pi/16)/2
	return function(d)
		for j = 1, 8 do
			local k11,k21,k31,k41 = (d[j]+d[32+j])*c4+c2*d[16+j]+c6*d[48+j], (d[j]-d[32+j])*c4+c6*d[16+j]-c2*d[48+j], (d[j]-d[32+j])*c4-c6*d[16+j]+c2*d[48+j], (d[j]+d[32+j])*c4-c2*d[16+j]-c6*d[48+j]
			local k12,k22,k32,k42 = c1*d[8+j]+c3*d[24+j]+c5*d[40+j]+c7*d[56+j], c3*d[8+j]-c7*d[24+j]-c1*d[40+j]-c5*d[56+j], c5*d[8+j]-c1*d[24+j]+c7*d[40+j]+c3*d[56+j], c7*d[8+j]-c5*d[24+j]+c3*d[40+j]-c1*d[56+j]
			d[j],d[8+j],d[16+j],d[24+j],d[56+j],d[48+j],d[40+j],d[32+j] = k11+k12,k21+k22,k31+k32,k41+k42,k11-k12,k21-k22,k31-k32,k41-k42
		end
		for i = 0, 56, 8 do
			local k11,k21,k31,k41 = (d[i+1]+d[i+5])*c4+c2*d[i+3]+c6*d[i+7], (d[i+1]-d[i+5])*c4+c6*d[i+3]-c2*d[i+7], (d[i+1]-d[i+5])*c4-c6*d[i+3]+c2*d[i+7], (d[i+1]+d[i+5])*c4-c2*d[i+3]-c6*d[i+7]
			local k12,k22,k32,k42 = c1*d[i+2]+c3*d[i+4]+c5*d[i+6]+c7*d[i+8], c3*d[i+2]-c7*d[i+4]-c1*d[i+6]-c5*d[i+8], c5*d[i+2]-c1*d[i+4]+c7*d[i+6]+c3*d[i+8], c7*d[i+2]-c5*d[i+4]+c3*d[i+6]-c1*d[i+8]
			d[i+1],d[i+2],d[i+3],d[i+4],d[i+8],d[i+7],d[i+6],d[i+5] = k11+k12,k21+k22,k31+k32,k41+k42,k11-k12,k21-k22,k31-k32,k41-k42
		end
	end
end

modules["modules.standard.jpeg"] = function()
	local Buffer, HuffmanTree, IDCT = drequire("modules.standard.jpeg.BitBuffer"), drequire("modules.standard.jpeg.HuffmanTree"), drequire("modules.standard.jpeg.IDCT")
	local ZigZag = { 1,2,6,7,15,16,28,29,3,5,8,14,17,27,30,43,4,9,13,18,26,31,42,44,10,12,19,25,32,41,45,54,11,20,24,33,40,46,53,55,21,23,34,39,47,52,56,61,22,35,38,48,51,57,60,62,36,37,49,50,58,59,63,64 }
	local function idxTree(t, b) local c = t.Root; while c.Value == nil do c = c[b:ReadBit()] end; return c.Value end
	local function ext(v, t) return t == 0 and 0 or (v < bit32.lshift(1, t-1) and v - bit32.lshift(1, t) + 1 or v) end
	local function DecodeJpeg(bs)
		local b = Buffer.New(bs)
		if b:ReadBytes(2) ~= 0xFFD8 then return nil end
		local info = { X=0, Y=0, Pixels={}, QuantizationTables={{},{},{},{}}, DCHuffmanCodes={{},{},{},{}}, ACHuffmanCodes={{},{},{},{}}, ComponantsInfo={}, HMax=0, VMax=0, SamplePrecision=0, RestartInterval=0, Blocks={} }
		while not b:IsEmpty() do
			if b:ReadBytes(1) == 0xFF then
				local m = b:ReadBytes(1)
				if m == 0xD9 then break
				elseif m == 0xDB then
					local len = b:ReadBytes(2) - 2
					while len > 0 do
						local pr, tq = b:ReadBits(4) == 0 and 1 or 2, b:ReadBits(4); len = len - 1
						local qt = {}; for v = 1, 64 do qt[v] = b:ReadBytes(pr) end; len = len - pr * 64
						info.QuantizationTables[tq+1] = qt
					end
				elseif m == 0xC4 then
					local len = b:ReadBytes(2) - 2
					while len > 0 do
						local tc, dst = b:ReadBits(4), b:ReadBits(4); local cl, ht, code = {}, HuffmanTree.New(), 0
						for i = 1, 16 do cl[i] = b:ReadBytes(1) end; len = len - 17
						for i = 1, 16 do for _ = 1, cl[i] do ht:AddCode(code, i, b:ReadBytes(1)); code = code + 1 end; len = len - cl[i]; code = bit32.lshift(code, 1) end
						if tc == 1 then info.ACHuffmanCodes[dst+1] = ht else info.DCHuffmanCodes[dst+1] = ht end
					end
				elseif m == 0xC0 or m == 0xC1 or m == 0xC2 then
					b:ReadBytes(2); info.SamplePrecision, info.Y, info.X = b:ReadBytes(1), b:ReadBytes(2), b:ReadBytes(2)
					info.HMax, info.VMax = 1, 1
					local n = b:ReadBytes(1)
					for i = 1, n do
						local id = b:ReadBytes(1)
						local c = { HorizontalSamplingFactor = b:ReadBits(4), VerticalSamplingFactor = b:ReadBits(4), QuantizationTableDestination = b:ReadBytes(1) }
						info.HMax, info.VMax = math.max(info.HMax, c.HorizontalSamplingFactor), math.max(info.VMax, c.VerticalSamplingFactor)
						info.ComponantsInfo[id], info.Pixels[i] = c, {}
					end
					for p, c in pairs(info.ComponantsInfo) do
						local bx, by = math.ceil(math.ceil(info.X/8)*(c.HorizontalSamplingFactor/info.HMax)), math.ceil(math.ceil(info.Y/8)*(c.VerticalSamplingFactor/info.VMax))
						info.Blocks[p] = { X = bx, Y = by }
						for i = 1, bx * by do local blk = {}; for v = 1, 64 do blk[v] = 0 end; info.Blocks[p][i] = blk end
					end
				elseif m == 0xDD then b:ReadBytes(2); info.RestartInterval = b:ReadBytes(2)
				elseif m == 0xDA then
					b:ReadBytes(2); local n = b:ReadBytes(1); local params = {}
					for i = 1, n do params[i] = { ScanComponantIndex = b:ReadBytes(1), DCTableIndex = b:ReadBits(4), ACTableIndex = b:ReadBits(4) } end
					local ss, se, ah, al = b:ReadBytes(1), b:ReadBytes(1), b:ReadBits(4), b:ReadBits(4)
					if ah == 0 then
						local mcuX = math.ceil(info.X / (8 * info.HMax))
						local totalMCU = n > 1 and (mcuX * math.ceil(info.Y / (8 * info.VMax))) or (info.Blocks[params[1].ScanComponantIndex].X * info.Blocks[params[1].ScanComponantIndex].Y)
						local prevDC, eob = {}, 0
						for i = 1, n do prevDC[i] = 0 end
						for mcu = 1, totalMCU do
							for i = 1, n do
								local prm = params[i]; local ci = info.ComponantsInfo[prm.ScanComponantIndex]
								local ac, dc = info.ACHuffmanCodes[prm.ACTableIndex+1], info.DCHuffmanCodes[prm.DCTableIndex+1]
								local nb = n > 1 and (ci.HorizontalSamplingFactor * ci.VerticalSamplingFactor) or 1
								for c = 1, nb do
									if eob > 0 then eob = eob - 1; break end
									local blk, k = nil, ss + 1
									if n > 1 then
										local my = (mcu-1)//mcuX; local mx = (mcu-1) - my*mcuX
										local by = my*ci.VerticalSamplingFactor + (c-1)//ci.HorizontalSamplingFactor
										local bx = mx*ci.HorizontalSamplingFactor + ((c-1)%ci.HorizontalSamplingFactor) + 1
										if bx <= info.Blocks[prm.ScanComponantIndex].X and by <= info.Blocks[prm.ScanComponantIndex].Y then blk = info.Blocks[prm.ScanComponantIndex][by*info.Blocks[prm.ScanComponantIndex].X+bx] end
									else blk = info.Blocks[prm.ScanComponantIndex][mcu] end
									blk = blk or {}
									if ss == 0 then
										local t = idxTree(dc, b); local diff = ext(b:ReadBits(t), t) + prevDC[i]; prevDC[i] = diff
										blk[k] = (blk[k] or 0) + diff * bit32.lshift(1, al); k = k + 1
									end
									while k <= se + 1 do
										local rs = idxTree(ac, b); local lo, hi = bit32.band(rs, 0xF), bit32.rshift(rs, 4)
										if lo == 0 then
											if hi == 15 then k = k + 16 else eob = bit32.lshift(1, hi) + b:ReadBits(hi) - 1; break end
										else
											k = k + hi; blk[k] = (blk[k] or 0) + ext(b:ReadBits(lo), lo) * bit32.lshift(1, al); k = k + 1
										end
									end
								end
							end
							if info.RestartInterval ~= 0 and mcu % info.RestartInterval == 0 and mcu ~= totalMCU then
								b:Align(); local mk = b:ReadBytes(2)
								if mk ~= 0xFFD0 + (((mcu - info.RestartInterval)//info.RestartInterval)%8) then break end
								eob = 0; for i = 1, n do prevDC[i] = 0 end
							end
						end
					end
					b:Align(); task.wait()
				elseif m ~= 0 and not (m >= 0xD0 and m <= 0xD8) then
					local len = b:ReadBytes(2) - 2
					if len > 0 then b:ReadBytes(len) end
				end
			end
		end
		local off = info.SamplePrecision > 0 and bit32.lshift(1, info.SamplePrecision - 1) or 0
		for c, ci in pairs(info.ComponantsInfo) do
			local qt = info.QuantizationTables[ci.QuantizationTableDestination+1]
			local xs, ys = info.HMax // ci.HorizontalSamplingFactor, info.VMax // ci.VerticalSamplingFactor
			for yb = 1, info.Blocks[c].Y do
				for xb = 1, info.Blocks[c].X do
					local dec, blk = info.Blocks[c][(yb-1)*info.Blocks[c].X+xb], {}
					for v = 1, 64 do blk[v] = (dec[ZigZag[v]] or 0) * ((qt and qt[ZigZag[v]]) or 1) + off end
					IDCT(blk)
					local he, ve = math.min(ys*8, info.Y-(yb-1)*ys*8), math.min(xs*8, info.X-(xb-1)*xs*8)
					local iy, ix = (yb-1)*ys*8*info.X, (xb-1)*xs*8
					for y = 1, he do
						for x = 1, ve do info.Pixels[c][iy+ix+x] = blk[((y-1)//ys)*8 + ((x-1)//xs) + 1] end
						iy = iy + info.X
					end
				end
			end
		end
		local maxV = off * 2 - 1
		local function cl(v) return v > maxV and maxV or (v < 0 and 0 or v) end
		local idx = 1
		for _ = 1, info.Y do
			for _ = 1, info.X do
				local y = info.Pixels[1][idx] or 0
				local cb, cr = (info.Pixels[2] and info.Pixels[2][idx] or off) - off, (info.Pixels[3] and info.Pixels[3][idx] or off) - off
				info.Pixels[1][idx] = math.floor(cl(y + 1.402*cr) + 0.5)
				if info.Pixels[2] then info.Pixels[2][idx] = math.floor(cl(y - 0.34414*cb - 0.71414*cr) + 0.5) end
				if info.Pixels[3] then info.Pixels[3][idx] = math.floor(cl(y + 1.772*cb) + 0.5) end
				idx = idx + 1
			end
		end
		info.Blocks = nil
		return info
	end
	return { decode = DecodeJpeg }
end

modules["modules.standard.universal_image_loader"] = function()
	local PNG, JPEG = drequire("modules.standard.png"), drequire("modules.standard.jpeg")
	local U = {}; U.__index = U
	function U.load(data, hint)
		local isPNG = data:sub(1,8) == "\137PNG\r\n\26\n"
		local isJPG = data:sub(1,2) == "\255\216"
		if not isPNG and not isJPG then
			if hint == "PNG" then isPNG = true elseif hint == "JPG" or hint == "JPEG" then isJPG = true else error("bad image") end
		end
		if isPNG then
			local p = PNG.new(data)
			return setmetatable({ Width = p.Width, Height = p.Height, GetPixel = function(_, x, y) local c, a = p:GetPixel(x, y); return c, (a or 255)/255 end }, U)
		end
		local j = JPEG.decode(data)
		if not j then error("bad jpeg") end
		return setmetatable({ Width = j.X, Height = j.Y, GetPixel = function(self, x, y)
			local i = (y-1)*self.Width + x
			local r = j.Pixels[1][i] or 0
			return Color3.fromRGB(r, (j.Pixels[2] and j.Pixels[2][i]) or r, (j.Pixels[3] and j.Pixels[3][i]) or r), 1
		end }, U)
	end
	return U
end

modules["modules.drawme.canvas"] = function()
	local canvas = {}
	function canvas.get_canvas()
		if type(getgc) == "function" and debug and debug.getupvalues and getfenv then
			for _, f in pairs(getgc()) do
				if type(f) == "function" then
					local ok, fe = pcall(getfenv, f)
					if ok and fe and tostring(rawget(fe, "script")) == "DM_Drawing" then
						for _, up in ipairs(debug.getupvalues(f)) do
							if type(up) == "table" and rawget(up, "Internal") and up.Internal.RenderEditableImage then
								return up.Internal.RenderEditableImage.EditableImage
							end
						end
					end
				end
			end
		end
		local lp = Players.LocalPlayer
		local pg = lp and lp:FindFirstChild("PlayerGui")
		if not pg then return nil end
		for _, v in ipairs(pg:GetDescendants()) do
			if v:IsA("ImageLabel") and v.Name == "RenderImageLabel" and v.ImageContent and v.ImageContent.SourceType == Enum.ContentSourceType.Object then
				local ei = v.ImageContent.Object
				if ei and ei:IsA("EditableImage") then return ei end
			end
		end
		return nil
	end
	return canvas
end

local function http_get(url)
	local req = (syn and syn.request) or (http and http.request) or http_request or (fluxus and fluxus.request) or request
	local lastErr = nil
	for attempt = 1, 3 do
		local ok, res = pcall(function()
			if req then
				local r = req({ Url = url, Method = "GET" })
				if r and r.StatusCode == 200 and r.Body and #r.Body > 0 then return r.Body end
				error("HTTP " .. tostring(r and r.StatusCode))
			end
			local body = game:HttpGet(url)
			if body and #body > 0 then return body end
			error("empty body")
		end)
		if ok and res then return res end
		lastErr = tostring(res)
		if attempt < 3 then task.wait(0.35 * attempt) end
	end
	error(lastErr or "http failed")
end

local function validate_image_data(data)
	if not data or #data < 4 then return false, "empty" end
	if data:sub(1, 8) == "\137PNG\r\n\26\n" then return true, "PNG" end
	if data:sub(1, 2) == "\255\216" then return true, "JPG" end
	return false, "unknown header"
end

local image_loader = drequire("modules.standard.universal_image_loader")
local canvas_mod = drequire("modules.drawme.canvas")
local ui_log_updater = nil

local fitMode, qualityMode = "Stretch", "Balanced"
local safeDrawEnabled, chunkRowsPerFrame = false, 0
local brightnessVal, contrastVal, alphaCutoff = 0, 0, 0
local grayscaleEnabled, invertEnabled = false, false
local flipHorizontal, flipVertical, rotationQuarterTurns = false, false, 0
local zoomFactor, panXPercent, panYPercent = 1.0, 0, 0
local lastCanvasSnapshot, isDrawing, cancelRequested = nil, false, false

local controlsRegistry = {}
local renderPreviewFromUrl = nil
local pendingUrl, selectedPresetTitle = "", "None"
local urlInputBox = nil

local function log(msg, isWarn)
	local text = string.format("[auto draw]: %s", msg)
	if ui_log_updater then ui_log_updater(msg, isWarn) end
	if isWarn then warn(text) else print(text) end
end

local function resetAllFeatures()
	fitMode, qualityMode, safeDrawEnabled, chunkRowsPerFrame = "Stretch", "Balanced", false, 0
	brightnessVal, contrastVal, alphaCutoff = 0, 0, 0
	grayscaleEnabled, invertEnabled = false, false
	flipHorizontal, flipVertical, rotationQuarterTurns = false, false, 0
	zoomFactor, panXPercent, panYPercent = 1.0, 0, 0

	if controlsRegistry.fitDropdown then controlsRegistry.fitDropdown.Set("Stretch") end
	if controlsRegistry.qualityDropdown then controlsRegistry.qualityDropdown.Set("Balanced") end
	if controlsRegistry.rowsSlider then controlsRegistry.rowsSlider.Set(0) end
	if controlsRegistry.safeToggle then controlsRegistry.safeToggle.Set(false) end
	if controlsRegistry.brightnessSlider then controlsRegistry.brightnessSlider.Set(0) end
	if controlsRegistry.contrastSlider then controlsRegistry.contrastSlider.Set(0) end
	if controlsRegistry.alphaSlider then controlsRegistry.alphaSlider.Set(0) end
	if controlsRegistry.grayscaleToggle then controlsRegistry.grayscaleToggle.Set(false) end
	if controlsRegistry.invertToggle then controlsRegistry.invertToggle.Set(false) end
	if controlsRegistry.zoomSlider then controlsRegistry.zoomSlider.Set(1.0) end
	if controlsRegistry.panXSlider then controlsRegistry.panXSlider.Set(0) end
	if controlsRegistry.panYSlider then controlsRegistry.panYSlider.Set(0) end
	if controlsRegistry.flipXToggle then controlsRegistry.flipXToggle.Set(false) end
	if controlsRegistry.flipYToggle then controlsRegistry.flipYToggle.Set(false) end

	log("reset all image & draw features to default", false)
	if pendingUrl ~= "" and renderPreviewFromUrl then
		renderPreviewFromUrl(pendingUrl, selectedPresetTitle)
	end
end

local function fetchAndDecodeImage(url)
	if not url or url == "" then return nil, nil, "url is empty" end
	log("fetching image...")
	local ok, data = pcall(function() return http_get(url) end)
	if not ok or not data then return nil, nil, "http request failed" end
	local valid, fileType = validate_image_data(data)
	if not valid then return nil, nil, "invalid image: " .. tostring(fileType) end
	if setthreadidentity then pcall(setthreadidentity, 8) end
	log("parsing " .. fileType .. "...")
	local loadOk, img = pcall(function() return image_loader.load(data, fileType) end)
	if not loadOk or not img then return nil, nil, "decode failed" end
	return img, fileType, nil
end

local function getOrientedDimensions(img)
	local rot = rotationQuarterTurns % 4
	return (rot == 1 or rot == 3) and img.Height or img.Width, (rot == 1 or rot == 3) and img.Width or img.Height
end

local function sampleOrientedPixel(img, sx, sy)
	local w, h = img.Width, img.Height
	local cx, cy = math.clamp(sx, 1, w), math.clamp(sy, 1, h)
	local rot = rotationQuarterTurns % 4
	local rx, ry = cx, cy
	if rot == 1 then rx, ry = cy, w - cx + 1
	elseif rot == 2 then rx, ry = w - cx + 1, h - cy + 1
	elseif rot == 3 then rx, ry = h - cy + 1, cx end
	if flipHorizontal then rx = w - rx + 1 end
	if flipVertical then ry = h - ry + 1 end
	return img:GetPixel(math.clamp(rx, 1, w), math.clamp(ry, 1, h))
end

local function applyColorAdjustments(r, g, b)
	local bShift, cNorm = brightnessVal / 100, contrastVal / 100
	local cFac = (259 * (cNorm * 255 + 255)) / (255 * (259 - cNorm * 255))
	local function adj(ch) return math.clamp(cFac * ((ch + bShift) - 0.5) + 0.5, 0, 1) end
	local nr, ng, nb = adj(r), adj(g), adj(b)
	if grayscaleEnabled then local lum = 0.299*nr + 0.587*ng + 0.114*nb; nr, ng, nb = lum, lum, lum end
	if invertEnabled then nr, ng, nb = 1 - nr, 1 - ng, 1 - nb end
	return nr, ng, nb
end

local function sampleBilinear(img, fx, fy)
	local srcW, srcH = getOrientedDimensions(img)
	local x0, y0 = math.clamp(math.floor(fx), 1, srcW), math.clamp(math.floor(fy), 1, srcH)
	local x1, y1 = math.clamp(x0 + 1, 1, srcW), math.clamp(y0 + 1, 1, srcH)
	local tx, ty = math.clamp(fx - x0, 0, 1), math.clamp(fy - y0, 0, 1)
	local c00, a00 = sampleOrientedPixel(img, x0, y0)
	local c10, a10 = sampleOrientedPixel(img, x1, y0)
	local c01, a01 = sampleOrientedPixel(img, x0, y1)
	local c11, a11 = sampleOrientedPixel(img, x1, y1)
	local topR = c00.R + (c10.R - c00.R) * tx
	local topG = c00.G + (c10.G - c00.G) * tx
	local topB = c00.B + (c10.B - c00.B) * tx
	local topA = (a00 or 1) + ((a10 or 1) - (a00 or 1)) * tx
	local botR = c01.R + (c11.R - c01.R) * tx
	local botG = c01.G + (c11.G - c01.G) * tx
	local botB = c01.B + (c11.B - c01.B) * tx
	local botA = (a01 or 1) + ((a11 or 1) - (a01 or 1)) * tx
	return Color3.new(math.clamp(topR+(botR-topR)*ty,0,1), math.clamp(topG+(botG-topG)*ty,0,1), math.clamp(topB+(botB-topB)*ty,0,1)), math.clamp(topA+(botA-topA)*ty,0,1)
end

local function buildScaledPixelBuffer(img, dstWidth, dstHeight, mode, quality, stepYieldFn, baseBuffer)
	local srcW, srcH = getOrientedDimensions(img)
	local pixelBuffer = baseBuffer or buffer.create(dstWidth * dstHeight * 4)
	local baseW, baseH = dstWidth, dstHeight
	if mode == "Fit" then
		local s = math.min(dstWidth / srcW, dstHeight / srcH)
		baseW, baseH = math.max(1, math.floor(srcW * s + 0.5)), math.max(1, math.floor(srcH * s + 0.5))
	elseif mode == "Fill" then
		local s = math.max(dstWidth / srcW, dstHeight / srcH)
		baseW, baseH = math.max(1, math.floor(srcW * s + 0.5)), math.max(1, math.floor(srcH * s + 0.5))
	end
	local drawW, drawH = math.max(1, baseW * zoomFactor), math.max(1, baseH * zoomFactor)
	local drawX = (dstWidth - drawW) * 0.5 + (panXPercent / 100) * (dstWidth * 0.5)
	local drawY = (dstHeight - drawH) * 0.5 + (panYPercent / 100) * (dstHeight * 0.5)
	local useBilinear = (quality == "High")
	local yieldStride = (chunkRowsPerFrame > 0) and chunkRowsPerFrame or ((quality == "Fast") and 32 or 16)
	local ptr = 0
	for y = 0, dstHeight - 1 do
		if cancelRequested then return nil end
		for x = 0, dstWidth - 1 do
			if x >= drawX and x < drawX + drawW and y >= drawY and y < drawY + drawH then
				local u, v = (x - drawX + 0.5) / drawW, (y - drawY + 0.5) / drawH
				local color, aVal
				if useBilinear then
					color, aVal = sampleBilinear(img, math.clamp(u*srcW+0.5,1,srcW), math.clamp(v*srcH+0.5,1,srcH))
				else
					color, aVal = sampleOrientedPixel(img, math.clamp(math.floor(u*srcW)+1,1,srcW), math.clamp(math.floor(v*srcH)+1,1,srcH))
				end
				local aByte = math.clamp(math.floor((aVal or 1) * 255 + 0.5), 0, 255)
				if aByte >= alphaCutoff then
					local ar, ag, ab = applyColorAdjustments(color.R, color.G, color.B)
					buffer.writeu8(pixelBuffer, ptr, math.clamp(math.floor(ar*255+0.5),0,255))
					buffer.writeu8(pixelBuffer, ptr+1, math.clamp(math.floor(ag*255+0.5),0,255))
					buffer.writeu8(pixelBuffer, ptr+2, math.clamp(math.floor(ab*255+0.5),0,255))
					buffer.writeu8(pixelBuffer, ptr+3, aByte)
				elseif not baseBuffer then
					buffer.writeu32(pixelBuffer, ptr, 0)
				end
			elseif not baseBuffer then
				buffer.writeu32(pixelBuffer, ptr, 0)
			end
			ptr = ptr + 4
		end
		if stepYieldFn and ((y + 1) % yieldStride == 0) then
			stepYieldFn(y + 1, dstHeight)
			if cancelRequested then return nil end
		end
	end
	return pixelBuffer
end

local function snapshotCanvas(targetImage)
	if not targetImage or not targetImage.ReadPixelsBuffer then return nil end
	local ok, snap = pcall(function() return targetImage:ReadPixelsBuffer(Vector2.zero, targetImage.Size) end)
	return (ok and snap) and { Size = targetImage.Size, Buffer = snap } or nil
end

local function undoCanvas()
	if not lastCanvasSnapshot then log("no canvas snapshot to undo", true); return end
	local targetImage = canvas_mod.get_canvas()
	if not targetImage then log("canvas not found", true); return end
	if targetImage.Size ~= lastCanvasSnapshot.Size then log("canvas size changed; undo skipped", true); return end
	local ok, err = pcall(function() targetImage:WritePixelsBuffer(Vector2.zero, lastCanvasSnapshot.Size, lastCanvasSnapshot.Buffer) end)
	if not ok then log("undo error: " .. tostring(err), true) else log("undid last canvas write", false) end
end

local function draw_from_url(url)
	if isDrawing then log("draw already in progress", true); return end
	if not url or url == "" then log("url is empty", true); return end
	local targetImage = canvas_mod.get_canvas()
	if not targetImage then log("canvas not found", true); return end

	isDrawing, cancelRequested = true, false
	local image, _, errMsg = fetchAndDecodeImage(url)
	if not image then isDrawing = false; log(tostring(errMsg), true); return end

	local canvasSize = targetImage.Size
	local dstW, dstH = canvasSize.X, canvasSize.Y
	local expectedBytes = dstW * dstH * 4
	local srcW, srcH = getOrientedDimensions(image)
	lastCanvasSnapshot = snapshotCanvas(targetImage)

	local baseBuf = nil
	if alphaCutoff > 0 and lastCanvasSnapshot and lastCanvasSnapshot.Buffer and buffer.len(lastCanvasSnapshot.Buffer) >= expectedBytes then
		baseBuf = buffer.create(expectedBytes)
		buffer.copy(baseBuf, 0, lastCanvasSnapshot.Buffer, 0, expectedBytes)
	end

	log(string.format("resizing (%dx%d) [%s/%s] -> (%dx%d)", srcW, srcH, fitMode, qualityMode, dstW, dstH))
	local shouldYield = safeDrawEnabled or (chunkRowsPerFrame > 0)
	local pixelBuffer = buildScaledPixelBuffer(image, dstW, dstH, fitMode, qualityMode, shouldYield and function(done, total)
		log(string.format("drawing: %d/%d rows", done, total), false)
		task.wait()
	end or nil, baseBuf)

	if cancelRequested or not pixelBuffer then
		isDrawing, cancelRequested = false, false
		log("draw cancelled", true)
		return
	end

	local ok, err = pcall(function() targetImage:WritePixelsBuffer(Vector2.zero, canvasSize, pixelBuffer) end)
	isDrawing = false
	if not ok then log("write error: " .. tostring(err), true) else log("done.") end
end

AddCategory("Main")
local DrawPage = AddTab("draw", "bi-palette", "draw")
local DrawLeft, DrawRight = CreatePageColumns(DrawPage)

AddSectionHeader(DrawLeft, "Canvas Upload")
urlInputBox = AddInput(DrawLeft, "image url", "https://example.com/image.png", "", function(input) pendingUrl = input end)
AddButton(DrawLeft, "Paste URL", function()
	local clipFn = getclipboard or fromclipboard or (get_clipboard and get_clipboard)
	if type(clipFn) ~= "function" then log("clipboard read not supported", true); return end
	local ok, txt = pcall(clipFn)
	if ok and type(txt) == "string" and txt ~= "" then
		local trimmed = txt:match("^%s*(.-)%s*$")
		pendingUrl = trimmed
		if urlInputBox then urlInputBox.Text = trimmed end
		log("pasted url from clipboard", false)
	else
		log("clipboard empty or unreadable", true)
	end
end)
AddButton(DrawLeft, "Upload", function() task.spawn(function() draw_from_url(pendingUrl) end) end)
AddButton(DrawLeft, "Cancel Draw", function()
	if isDrawing then cancelRequested = true; log("cancelling draw...", false) else log("no active draw to cancel", true) end
end)
AddButton(DrawLeft, "Reset All", function() resetAllFeatures() end)

AddSectionHeader(DrawRight, "Status & Log")
ui_log_updater = AddStatusReadout(DrawRight)
AddSectionHeader(DrawRight, "Info & Rules")
AddParagraph(DrawRight, "images", "Image types - .jpg, .jpeg, .png", Color3.fromRGB(67, 181, 129))

local ImagePage = AddTab("image", "bi-file-earmark-image", "image")
local ImageLeft, ImageRight = CreatePageColumns(ImagePage)

local presets = {
	{ Title = "funny dog", Category = "Funny", Pinned = false, Custom = false, Url = "https://i.pinimg.com/736x/c9/b6/6d/c9b66dc9f604fb28007129ddd8cfc5c7.jpg" },
	{ Title = "funny uwu", Category = "Funny", Pinned = false, Custom = false, Url = "https://i.pinimg.com/736x/82/ef/c9/82efc9b6d4ce5ec13f01d9a0f375cbae.jpg" },
	{ Title = "funny kid", Category = "Funny", Pinned = false, Custom = false, Url = "https://i.pinimg.com/736x/a1/89/5d/a1895d74ef703d6916d6d73152724814.jpg" },
	{ Title = "funny joker", Category = "Funny", Pinned = false, Custom = false, Url = "https://i.pinimg.com/1200x/5d/a3/35/5da335f4bf714f1dcfa28ea710464d67.jpg" },
	{ Title = "funny speed", Category = "Funny", Pinned = false, Custom = false, Url = "https://i.pinimg.com/736x/52/44/79/5244796fec46e7e8c6759fc6eb34024b.jpg" },
	{ Title = "funny cat", Category = "Funny", Pinned = false, Custom = false, Url = "https://i.pinimg.com/736x/66/86/ae/6686ae04340f0125502a1fc08bf482da.jpg" },
	{ Title = "funny gojo", Category = "Funny", Pinned = false, Custom = false, Url = "https://i.pinimg.com/736x/f8/e5/22/f8e522a74fb99bb250d72a8cae237f00.jpg" },
	{ Title = "funny becon", Category = "Funny", Pinned = false, Custom = false, Url = "https://i.pinimg.com/736x/92/56/4b/92564b715779e1eff11539c3e4b72080.jpg" }
}

local searchQuery, activeFilter = "", "All"
local rebuildPresetsFn, previewUpdater = nil, nil
local previewToken, lastAutoSignature = 0, ""

local function getTransformSignature()
	return table.concat({ tostring(pendingUrl), tostring(fitMode), tostring(qualityMode), tostring(brightnessVal), tostring(contrastVal), tostring(grayscaleEnabled), tostring(invertEnabled), tostring(alphaCutoff), tostring(flipHorizontal), tostring(flipVertical), tostring(rotationQuarterTurns % 4), tostring(zoomFactor), tostring(panXPercent), tostring(panYPercent) }, "|")
end

renderPreviewFromUrl = function(url, labelText)
	if not previewUpdater then return end
	local cleanUrl = (type(url) == "string") and url:match("^%s*(.-)%s*$") or ""
	if cleanUrl == "" then return end
	previewToken = previewToken + 1
	previewUpdater(cleanUrl, labelText or selectedPresetTitle, previewToken)
end

local function copyToClipboardSafe(text)
	local clipFn = setclipboard or toclipboard or (set_clipboard and set_clipboard)
	return type(clipFn) == "function" and pcall(clipFn, text) or false
end

local function encodePresetsString()
	local exportList = {}
	for _, p in ipairs(presets) do
		table.insert(exportList, { Title = p.Title, Category = p.Category or "All", Pinned = p.Pinned and true or false, Custom = p.Custom and true or false, Url = p.Url })
	end
	local ok, encoded = pcall(function() return HttpService:JSONEncode(exportList) end)
	return ok and encoded or nil
end

local function persistPresetsAuto()
	if not writefile then return end
	local str = encodePresetsString()
	if str then pcall(function() writefile(PRESET_SAVE_FILE, str) end) end
end

local function loadPresetsFromString(rawStr, silent)
	if not rawStr or rawStr:match("^%s*$") then if not silent then log("preset string is empty", true) end; return end
	local ok, decoded = pcall(function() return HttpService:JSONDecode(rawStr) end)
	if not ok or type(decoded) ~= "table" then if not silent then log("invalid presets JSON", true) end; return end
	local existingUrls = {}
	for _, item in ipairs(presets) do if item.Url then existingUrls[item.Url] = true end end
	local added = 0
	for _, entry in ipairs(decoded) do
		if type(entry) == "table" and type(entry.Title) == "string" and entry.Title ~= "" and type(entry.Url) == "string" and entry.Url ~= "" and not existingUrls[entry.Url] then
			existingUrls[entry.Url] = true
			table.insert(presets, { Title = entry.Title, Category = (type(entry.Category) == "string" and entry.Category ~= "") and entry.Category or "All", Pinned = entry.Pinned and true or false, Custom = entry.Custom ~= nil and (entry.Custom and true or false) or true, Url = entry.Url })
			added = added + 1
		end
	end
	if rebuildPresetsFn then rebuildPresetsFn() end
	if not silent then log(string.format("loaded %d new preset(s)", added), added == 0) end
end

if isfile and readfile then
	pcall(function()
		if isfile(PRESET_SAVE_FILE) then loadPresetsFromString(readfile(PRESET_SAVE_FILE), true) end
	end)
end

AddSectionHeader(ImageLeft, "Search & Filter")
AddInput(ImageLeft, "search presets", "type title...", "", function(text) searchQuery = string.lower(text or ""); if rebuildPresetsFn then rebuildPresetsFn() end end)
AddDropdown(ImageLeft, "Filter", { "All", "Pinned", "Funny" }, "All", function(opt) activeFilter = opt; if rebuildPresetsFn then rebuildPresetsFn() end end)

AddSectionHeader(ImageLeft, "Draw Options")
controlsRegistry.fitDropdown = AddDropdown(ImageLeft, "Fit Mode", { "Stretch", "Fit", "Fill" }, "Stretch", function(opt) fitMode = opt; if pendingUrl ~= "" then renderPreviewFromUrl(pendingUrl, selectedPresetTitle) end end)
controlsRegistry.qualityDropdown = AddDropdown(ImageLeft, "Quality", { "Fast", "Balanced", "High" }, "Balanced", function(opt) qualityMode = opt; if pendingUrl ~= "" then renderPreviewFromUrl(pendingUrl, selectedPresetTitle) end end)
controlsRegistry.rowsSlider = AddSlider(ImageLeft, "Rows / Frame", 0, 64, 0, 0, function(val) chunkRowsPerFrame = val end)
controlsRegistry.safeToggle = AddToggle(ImageLeft, "Safe Draw", false, function(enabled) safeDrawEnabled = enabled end)
AddButton(ImageLeft, "Undo Last Draw", function() undoCanvas() end)
AddButton(ImageLeft, "Reset All", function() resetAllFeatures() end)

AddSectionHeader(ImageLeft, "Color & Image")
controlsRegistry.brightnessSlider = AddSlider(ImageLeft, "Brightness", -100, 100, 0, 0, function(val) brightnessVal = val end)
controlsRegistry.contrastSlider = AddSlider(ImageLeft, "Contrast", -100, 100, 0, 0, function(val) contrastVal = val end)
controlsRegistry.alphaSlider = AddSlider(ImageLeft, "Alpha Cutoff", 0, 255, 0, 0, function(val) alphaCutoff = val end)
controlsRegistry.grayscaleToggle = AddToggle(ImageLeft, "Grayscale", false, function(enabled) grayscaleEnabled = enabled end)
controlsRegistry.invertToggle = AddToggle(ImageLeft, "Invert", false, function(enabled) invertEnabled = enabled end)

AddSectionHeader(ImageLeft, "Crop & Position")
controlsRegistry.zoomSlider = AddSlider(ImageLeft, "Zoom", 0.25, 4.0, 1.0, 2, function(val) zoomFactor = val end)
controlsRegistry.panXSlider = AddSlider(ImageLeft, "Pan X %", -100, 100, 0, 0, function(val) panXPercent = val end)
controlsRegistry.panYSlider = AddSlider(ImageLeft, "Pan Y %", -100, 100, 0, 0, function(val) panYPercent = val end)
controlsRegistry.flipXToggle = AddToggle(ImageLeft, "Flip Horizontal", false, function(enabled) flipHorizontal = enabled end)
controlsRegistry.flipYToggle = AddToggle(ImageLeft, "Flip Vertical", false, function(enabled) flipVertical = enabled end)
AddButton(ImageLeft, "Rotate 90° CW", function()
	rotationQuarterTurns = (rotationQuarterTurns + 1) % 4
	log(string.format("rotation set to %d°", rotationQuarterTurns * 90), false)
	if pendingUrl ~= "" then renderPreviewFromUrl(pendingUrl, selectedPresetTitle) end
end)

local customPresetTitle = ""
AddSectionHeader(ImageLeft, "Save URL Preset")
AddInput(ImageLeft, "preset name", "e.g. Reaction 1", "", function(text) customPresetTitle = text end)
AddButton(ImageLeft, "Save Current URL", function()
	if not pendingUrl or pendingUrl == "" then log("enter an image url first", true); return end
	local cleanTitle = (customPresetTitle ~= "") and customPresetTitle or ("Custom #" .. tostring(#presets + 1))
	table.insert(presets, { Title = cleanTitle, Category = "All", Pinned = true, Custom = true, Url = pendingUrl })
	selectedPresetTitle = cleanTitle
	persistPresetsAuto()
	if rebuildPresetsFn then rebuildPresetsFn() end
	log("saved custom preset: " .. cleanTitle, false)
end)

local presetStringInput = ""
AddSectionHeader(ImageLeft, "Share / Load Presets")
local PresetStringBox = AddInput(ImageLeft, "presets json", "paste or export string...", "", function(text) presetStringInput = text end)
AddButton(ImageLeft, "Copy Presets String", function()
	local str = encodePresetsString()
	if not str then log("failed to encode presets", true); return end
	presetStringInput, PresetStringBox.Text = str, str
	log(copyToClipboardSafe(str) and "copied presets string to clipboard" or "presets string ready in box", false)
end)
AddButton(ImageLeft, "Load Presets String", function()
	loadPresetsFromString((presetStringInput ~= "") and presetStringInput or PresetStringBox.Text, false)
	persistPresetsAuto()
end)

AddSectionHeader(ImageRight, "live preview")
local previewCardH = uiPx(104)
local previewThumbSize = math.min(uiPx(82), previewCardH - 16)

local PreviewCard = Instance.new("Frame")
PreviewCard.Size = UDim2.new(1, -4, 0, previewCardH)
PreviewCard.BackgroundColor3 = Theme.ElementBg
PreviewCard.BorderSizePixel = 0
PreviewCard.Parent = ImageRight
Instance.new("UICorner", PreviewCard).CornerRadius = UDim.new(0, 5)
local PreviewStroke = Instance.new("UIStroke", PreviewCard); PreviewStroke.Color = Theme.Border; PreviewStroke.Thickness = 1

local PreviewBox = Instance.new("ImageLabel")
PreviewBox.Size = UDim2.new(0, previewThumbSize, 0, previewThumbSize)
PreviewBox.Position = UDim2.new(0, 8, 0.5, -math.floor(previewThumbSize / 2))
PreviewBox.BackgroundColor3 = Theme.MainBg
PreviewBox.BorderSizePixel = 0
PreviewBox.ScaleType = Enum.ScaleType.Fit
PreviewBox.Parent = PreviewCard
Instance.new("UICorner", PreviewBox).CornerRadius = UDim.new(0, 4)

local previewEid = CreateEditableImageSafe(96, 96)
local useEditablePreview = false
if previewEid then useEditablePreview = pcall(function() PreviewBox.ImageContent = Content.fromObject(previewEid) end) end
if not useEditablePreview then PreviewBox.Image = "rbxasset://textures/ui/GuiImagePlaceholder.png" end

local previewTextLeft = previewThumbSize + 14
local drawSelBtnH = uiPx(21)

local PreviewInfo = Instance.new("TextLabel")
PreviewInfo.Size = UDim2.new(1, -(previewTextLeft + 6), 0, math.max(44, previewCardH - drawSelBtnH - 18))
PreviewInfo.Position = UDim2.new(0, previewTextLeft, 0, 8)
PreviewInfo.BackgroundTransparency = 1
PreviewInfo.Text = "Live preview ready\nWaiting for URL or preset..."
PreviewInfo.Font = Enum.Font.GothamMedium
PreviewInfo.TextSize = uiPx(9)
PreviewInfo.TextColor3 = Theme.TextSecondary
PreviewInfo.TextXAlignment = Enum.TextXAlignment.Left
PreviewInfo.TextYAlignment = Enum.TextYAlignment.Top
PreviewInfo.TextWrapped = true
PreviewInfo.Parent = PreviewCard

local DrawSelectedBtn = Instance.new("TextButton")
DrawSelectedBtn.Size = UDim2.new(1, -(previewTextLeft + 8), 0, drawSelBtnH)
DrawSelectedBtn.Position = UDim2.new(0, previewTextLeft, 1, -(drawSelBtnH + 8))
DrawSelectedBtn.BackgroundColor3 = Theme.Accent
DrawSelectedBtn.Text = "Draw Previewed"
DrawSelectedBtn.Font = Enum.Font.GothamSemibold
DrawSelectedBtn.TextSize = uiPx(9)
DrawSelectedBtn.TextColor3 = Theme.TextPrimary
DrawSelectedBtn.AutoButtonColor = false
DrawSelectedBtn.Parent = PreviewCard
Instance.new("UICorner", DrawSelectedBtn).CornerRadius = UDim.new(0, 4)

DrawSelectedBtn.MouseButton1Click:Connect(function()
	if pendingUrl == "" then log("no image selected to draw", true); return end
	task.spawn(function() draw_from_url(pendingUrl) end)
end)

previewUpdater = function(url, labelText, token)
	if not uiAlive or (token and token ~= previewToken) then return end
	pendingUrl = url
	selectedPresetTitle = labelText or "Custom URL"
	lastAutoSignature = getTransformSignature()
	PreviewInfo.Text = string.format("Preview: %s\nMode: %s | Q: %s", selectedPresetTitle, fitMode, qualityMode)
	if not useEditablePreview then PreviewBox.Image = GetImageAsset(url, "kerr_hub_preview_cache.img") end
	task.spawn(function()
		local img, fileType, errMsg = fetchAndDecodeImage(url)
		if not uiAlive or (token and token ~= previewToken) then return end
		if not img then PreviewInfo.Text = string.format("Preview: %s\nInfo: %s", selectedPresetTitle, tostring(errMsg)); return end
		local wrote = false
		if useEditablePreview and previewEid then
			local buf = buildScaledPixelBuffer(img, 96, 96, fitMode, qualityMode, nil, nil)
			if buf and uiAlive and (not token or token == previewToken) then
				wrote = pcall(function() previewEid:WritePixelsBuffer(Vector2.zero, Vector2.new(96, 96), buf) end)
			end
		end
		if not wrote then PreviewBox.ImageContent = Content.none; PreviewBox.Image = GetImageAsset(url, "kerr_hub_preview_cache.img") end
		local ow, oh = getOrientedDimensions(img)
		PreviewInfo.Text = string.format("Preview: %s (%s)\n%dx%d | Z:%.2fx | %d°", selectedPresetTitle, tostring(fileType), ow, oh, zoomFactor, rotationQuarterTurns * 90)
	end)
end

task.spawn(function()
	while uiAlive do
		task.wait(2.0)
		if not uiAlive then break end
		pcall(function()
			local currentUrl = (type(pendingUrl) == "string") and pendingUrl:match("^%s*(.-)%s*$") or ""
			if currentUrl ~= "" then
				local sig = getTransformSignature()
				if sig ~= lastAutoSignature then lastAutoSignature = sig; renderPreviewFromUrl(currentUrl, selectedPresetTitle) end
			end
		end)
	end
end)

AddSectionHeader(ImageRight, "Presets")
local PresetContainer = Instance.new("Frame")
PresetContainer.Size = UDim2.new(1, -4, 0, 0)
PresetContainer.AutomaticSize = Enum.AutomaticSize.Y
PresetContainer.BackgroundTransparency = 1
PresetContainer.Parent = ImageRight
local PresetListLayout = Instance.new("UIListLayout", PresetContainer); PresetListLayout.SortOrder = Enum.SortOrder.LayoutOrder; PresetListLayout.Padding = UDim.new(0, 4)

rebuildPresetsFn = function()
	for _, child in ipairs(PresetContainer:GetChildren()) do
		if child:IsA("Frame") or child:IsA("TextLabel") then child:Destroy() end
	end
	local ordered = {}
	for idx, item in ipairs(presets) do table.insert(ordered, { item = item, idx = idx }) end
	table.sort(ordered, function(a, b)
		if (a.item.Pinned and true or false) ~= (b.item.Pinned and true or false) then return a.item.Pinned and true or false end
		return a.idx < b.idx
	end)
	local presetRowH, pinBtnW, pinBtnH, drawBtnW, drawBtnH, delBtnW, delBtnH = uiPx(25), uiPx(21), uiPx(19), uiPx(42), uiPx(18), uiPx(18), uiPx(18)
	local shownCount = 0
	for _, entry in ipairs(ordered) do
		local preset = entry.item
		local titleMatch = (searchQuery == "") or string.find(string.lower(preset.Title), searchQuery, 1, true) ~= nil
		local catMatch = (activeFilter == "All") or (activeFilter == "Pinned" and preset.Pinned) or (preset.Category == activeFilter)
		if titleMatch and catMatch then
			shownCount = shownCount + 1
			local hasDelete = preset.Custom == true
			local rightW = hasDelete and (drawBtnW + delBtnW + 7) or (drawBtnW + 5)

			local Row = Instance.new("Frame")
			Row.Size = UDim2.new(1, 0, 0, presetRowH); Row.BackgroundColor3 = Theme.ElementBg; Row.BorderSizePixel = 0; Row.LayoutOrder = shownCount; Row.Parent = PresetContainer
			Instance.new("UICorner", Row).CornerRadius = UDim.new(0, 4)
			local RowStroke = Instance.new("UIStroke", Row); RowStroke.Color = Theme.Border; RowStroke.Thickness = 1

			local PinBtn = Instance.new("TextButton")
			PinBtn.Size = UDim2.new(0, pinBtnW, 0, pinBtnH); PinBtn.Position = UDim2.new(0, 3, 0.5, -math.floor(pinBtnH/2)); PinBtn.BackgroundColor3 = Theme.SidebarBg
			PinBtn.Text = preset.Pinned and "★" or "☆"; PinBtn.Font = Enum.Font.GothamBold; PinBtn.TextSize = uiPx(10); PinBtn.TextColor3 = preset.Pinned and Theme.Accent or Theme.TextMuted; PinBtn.AutoButtonColor = false; PinBtn.Parent = Row
			Instance.new("UICorner", PinBtn).CornerRadius = UDim.new(0, 3)
			PinBtn.MouseButton1Click:Connect(function() preset.Pinned = not preset.Pinned; persistPresetsAuto(); rebuildPresetsFn() end)

			local NameBtn = Instance.new("TextButton")
			NameBtn.Size = UDim2.new(1, -(pinBtnW + 5 + rightW + 2), 1, 0); NameBtn.Position = UDim2.new(0, pinBtnW + 5, 0, 0); NameBtn.BackgroundTransparency = 1
			NameBtn.Text = preset.Title; NameBtn.Font = Enum.Font.GothamMedium; NameBtn.TextSize = uiPx(10); NameBtn.TextColor3 = Theme.TextPrimary; NameBtn.TextXAlignment = Enum.TextXAlignment.Left; NameBtn.TextTruncate = Enum.TextTruncate.AtEnd; NameBtn.AutoButtonColor = false; NameBtn.Parent = Row
			NameBtn.MouseButton1Click:Connect(function() renderPreviewFromUrl(preset.Url, preset.Title) end)

			local DrawBtn = Instance.new("TextButton")
			DrawBtn.Size = UDim2.new(0, drawBtnW, 0, drawBtnH); DrawBtn.Position = UDim2.new(1, -rightW, 0.5, -math.floor(drawBtnH/2)); DrawBtn.BackgroundColor3 = Theme.Accent
			DrawBtn.Text = "Draw"; DrawBtn.Font = Enum.Font.GothamSemibold; DrawBtn.TextSize = uiPx(9); DrawBtn.TextColor3 = Theme.TextPrimary; DrawBtn.AutoButtonColor = false; DrawBtn.Parent = Row
			Instance.new("UICorner", DrawBtn).CornerRadius = UDim.new(0, 3)
			DrawBtn.MouseButton1Click:Connect(function() pendingUrl, selectedPresetTitle = preset.Url, preset.Title; task.spawn(function() draw_from_url(preset.Url) end) end)

			if hasDelete then
				local DelBtn = Instance.new("TextButton")
				DelBtn.Size = UDim2.new(0, delBtnW, 0, delBtnH); DelBtn.Position = UDim2.new(1, -(delBtnW + 3), 0.5, -math.floor(delBtnH/2)); DelBtn.BackgroundColor3 = Color3.fromRGB(165, 42, 42)
				DelBtn.Text = "✕"; DelBtn.Font = Enum.Font.GothamBold; DelBtn.TextSize = uiPx(9); DelBtn.TextColor3 = Theme.TextPrimary; DelBtn.AutoButtonColor = false; DelBtn.Parent = Row
				Instance.new("UICorner", DelBtn).CornerRadius = UDim.new(0, 3)
				DelBtn.MouseButton1Click:Connect(function()
					for i, item in ipairs(presets) do if item == preset then table.remove(presets, i); break end end
					if selectedPresetTitle == preset.Title then selectedPresetTitle = "None" end
					persistPresetsAuto(); rebuildPresetsFn(); log("deleted preset: " .. tostring(preset.Title), false)
				end)
			end
		end
	end
	if shownCount == 0 then
		local EmptyLbl = Instance.new("TextLabel"); EmptyLbl.Size = UDim2.new(1, 0, 0, uiPx(22)); EmptyLbl.BackgroundTransparency = 1; EmptyLbl.Text = "No matching presets"; EmptyLbl.Font = Enum.Font.GothamMedium; EmptyLbl.TextSize = uiPx(9); EmptyLbl.TextColor3 = Theme.TextMuted; EmptyLbl.Parent = PresetContainer
	end
end
rebuildPresetsFn()

AddCategory("Other")
local SettingPage = AddTab("Setting", "@", "Setting")
local SetLeft, SetRight = CreatePageColumns(SettingPage)
AddSectionHeader(SetLeft, "Display")
AddSlider(SetLeft, "Scale", 50, 160, userScalePercent, 0, function(val) userScalePercent = val; MainScale.Scale = val / 100 end)
AddSectionHeader(SetRight, "UI & Controls")
AddKeybind(SetRight, "Bind:", "RightShift", function(bound)
	if typeof(bound) == "EnumItem" and bound.EnumType == Enum.KeyCode then activeToggleKey = bound; log("toggle keybind set to " .. bound.Name, false) end
end)
AddDropdown(SetRight, "Profile", { "Default", "Profile 1", "Profile 2" }, "Default")

if Tabs[1] then
	Tabs[1].Page.Visible = true
	Tabs[1].Label.TextColor3 = Theme.TextPrimary
	SubTabLabel.Text = Tabs[1].SubHeader
end
