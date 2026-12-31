--by finn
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
local mobileBoost = isMobile and 1.12 or 1.0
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
	holder.Size = UDim2.new(0, uiPx(20), 1, 0)
	holder.Position = UDim2.new(0, 0, 0, 0)
	holder.BackgroundTransparency = 1
	holder.Parent = parent

	local img = Instance.new("ImageLabel")
	img.Size = UDim2.new(0, uiPx(15), 0, uiPx(15))
	img.Position = UDim2.new(0.5, -math.floor(uiPx(15) / 2), 0.5, -math.floor(uiPx(15) / 2))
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
	return CreateRasterIcon(parent, color, function(w, h, setPixel, coverCircle, coverRing)
		coverRing(8, 8, 7.6, 6.4)
		for y = 0, h - 1 do
			for x = 0, w - 1 do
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
local frameW = math.min(isMobile and 580 or 540, math.max(380, math.floor(vp.X * 0.90)))
local frameH = math.min(isMobile and 390 or 360, math.max(260, math.floor(vp.Y * 0.84)))

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, frameW, 0, frameH)
MainFrame.Position = UDim2.new(0.5, -math.floor(frameW / 2), 0.5, -math.floor(frameH / 2))
MainFrame.BackgroundColor3 = Theme.MainBg
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.Parent = ScreenGui

Instance.new("UICorner", MainFrame).CornerRadius = UDim.new(0, 8)
local MainStroke = Instance.new("UIStroke", MainFrame)
MainStroke.Color = Theme.Border
MainStroke.Thickness = 1

local MainScale = Instance.new("UIScale")
MainScale.Name = "MainUIScale"
MainScale.Scale = userScalePercent / 100
MainScale.Parent = MainFrame

local toggleSize = isMobile and 64 or 52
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

local sidebarW = math.min(isMobile and 150 or 136, math.floor(frameW * 0.28))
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
BrandHolder.Size = UDim2.new(1, 0, 0, uiPx(56))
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
BrandKerr.Size = UDim2.new(0, 0, 0, uiPx(28))
BrandKerr.AutomaticSize = Enum.AutomaticSize.X
BrandKerr.BackgroundTransparency = 1
BrandKerr.Text = "KERR"
BrandKerr.Font = Enum.Font.GothamBlack
BrandKerr.TextSize = uiPx(20)
BrandKerr.TextColor3 = Theme.Accent
BrandKerr.LayoutOrder = 1
BrandKerr.Parent = BrandHolder

local BrandHub = Instance.new("TextLabel")
BrandHub.Name = "BrandHub"
BrandHub.Size = UDim2.new(0, 0, 0, uiPx(28))
BrandHub.AutomaticSize = Enum.AutomaticSize.X
BrandHub.BackgroundTransparency = 1
BrandHub.Text = "HUB"
BrandHub.Font = Enum.Font.GothamBlack
BrandHub.TextSize = uiPx(20)
BrandHub.TextColor3 = Theme.TextPrimary
BrandHub.LayoutOrder = 2
BrandHub.Parent = BrandHolder

local TabList = Instance.new("ScrollingFrame")
TabList.Size = UDim2.new(1, 0, 1, -uiPx(60))
TabList.Position = UDim2.new(0, 0, 0, uiPx(56))
TabList.BackgroundTransparency = 1
TabList.BorderSizePixel = 0
TabList.ScrollBarThickness = isMobile and 3 or 0
TabList.CanvasSize = UDim2.new(0, 0, 0, 0)
TabList.AutomaticCanvasSize = Enum.AutomaticSize.Y
TabList.Parent = Sidebar

local TabListLayout = Instance.new("UIListLayout")
TabListLayout.SortOrder = Enum.SortOrder.LayoutOrder
TabListLayout.Padding = UDim.new(0, uiPx(4))
TabListLayout.Parent = TabList

local TabListPad = Instance.new("UIPadding")
TabListPad.PaddingLeft = UDim.new(0, 12)
TabListPad.PaddingRight = UDim.new(0, 12)
TabListPad.Parent = TabList

local RightContainer = Instance.new("Frame")
RightContainer.Name = "RightContainer"
RightContainer.Size = UDim2.new(1, -sidebarW, 1, 0)
RightContainer.Position = UDim2.new(0, sidebarW, 0, 0)
RightContainer.BackgroundTransparency = 1
RightContainer.Parent = MainFrame

local topBarH = uiPx(38)
local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, topBarH)
TopBar.BackgroundTransparency = 1
TopBar.Parent = RightContainer

local SubTabLabel = Instance.new("TextLabel")
SubTabLabel.Size = UDim2.new(0, 160, 1, 0)
SubTabLabel.Position = UDim2.new(0, 16, 0, 0)
SubTabLabel.BackgroundTransparency = 1
SubTabLabel.Text = "Setting"
SubTabLabel.Font = Enum.Font.GothamMedium
SubTabLabel.TextSize = uiPx(12)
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
	Cat.Size = UDim2.new(1, 0, 0, uiPx(20))
	Cat.BackgroundTransparency = 1
	Cat.Text = name
	Cat.Font = Enum.Font.GothamMedium
	Cat.TextSize = uiPx(11)
	Cat.TextColor3 = Theme.TextMuted
	Cat.TextXAlignment = Enum.TextXAlignment.Left
	Cat.Parent = TabList
end

local function CreatePageColumns(page)
	local LeftCol = Instance.new("ScrollingFrame")
	LeftCol.Size = UDim2.new(0.48, -10, 1, -14)
	LeftCol.Position = UDim2.new(0, 12, 0, 8)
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
	RightCol.Size = UDim2.new(0.52, -12, 1, -14)
	RightCol.Position = UDim2.new(0.48, 4, 0, 8)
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
	Btn.Size = UDim2.new(1, 0, 0, uiPx(28))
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
		Icon.Size = UDim2.new(0, uiPx(20), 1, 0)
		Icon.Position = UDim2.new(0, 0, 0, 0)
		Icon.BackgroundTransparency = 1
		Icon.Text = iconText
		Icon.Font = Enum.Font.GothamBold
		Icon.TextSize = uiPx(13)
		Icon.TextColor3 = Theme.Accent
		Icon.TextXAlignment = Enum.TextXAlignment.Center
		Icon.Parent = Btn
	end

	local iconOffset = uiPx(24)
	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(1, -iconOffset, 1, 0)
	Label.Position = UDim2.new(0, iconOffset, 0, 0)
	Label.BackgroundTransparency = 1
	Label.Text = name
	Label.Font = Enum.Font.GothamMedium
	Label.TextSize = uiPx(12)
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
	Header.Size = UDim2.new(1, 0, 0, uiPx(20))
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
	Btn.Size = UDim2.new(1, -6, 0, uiPx(26))
	Btn.BackgroundColor3 = Theme.ElementBg
	Btn.Text = labelText
	Btn.Font = Enum.Font.GothamMedium
	Btn.TextSize = uiPx(11)
	Btn.TextColor3 = Theme.TextPrimary
	Btn.AutoButtonColor = false
	Btn.Parent = parent

	Instance.new("UICorner", Btn).CornerRadius = UDim.new(0, 5)
	local Stroke = Instance.new("UIStroke", Btn)
	Stroke.Color = Theme.Border
	Stroke.Thickness = 1

	Btn.MouseButton1Click:Connect(function()
		if callback then callback() end
	end)
	return Btn
end

local function AddInput(parent, labelText, placeholderText, defaultVal, callback)
	local boxH = uiPx(42)
	local BoxFrame = Instance.new("Frame")
	BoxFrame.Size = UDim2.new(1, -6, 0, boxH)
	BoxFrame.BackgroundColor3 = Theme.ElementBg
	BoxFrame.BorderSizePixel = 0
	BoxFrame.Parent = parent

	Instance.new("UICorner", BoxFrame).CornerRadius = UDim.new(0, 5)
	local Stroke = Instance.new("UIStroke", BoxFrame)
	Stroke.Color = Theme.Border
	Stroke.Thickness = 1

	local TitleLabel = Instance.new("TextLabel")
	TitleLabel.Size = UDim2.new(1, -12, 0, uiPx(15))
	TitleLabel.Position = UDim2.new(0, 8, 0, 3)
	TitleLabel.BackgroundTransparency = 1
	TitleLabel.Text = labelText
	TitleLabel.Font = Enum.Font.GothamMedium
	TitleLabel.TextSize = uiPx(10)
	TitleLabel.TextColor3 = Theme.TextSecondary
	TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
	TitleLabel.Parent = BoxFrame

	local TextBox = Instance.new("TextBox")
	TextBox.Size = UDim2.new(1, -16, 0, math.max(18, boxH - uiPx(20)))
	TextBox.Position = UDim2.new(0, 8, 0, uiPx(18))
	TextBox.BackgroundTransparency = 1
	TextBox.Text = defaultVal or ""
	TextBox.PlaceholderText = placeholderText or ""
	TextBox.PlaceholderColor3 = Theme.TextMuted
	TextBox.Font = Enum.Font.GothamMedium
	TextBox.TextSize = uiPx(11)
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
	local rowH = uiPx(25)
	local badgeW = uiPx(30)
	local badgeH = uiPx(15)

	local Row = Instance.new("TextButton")
	Row.Size = UDim2.new(1, -6, 0, rowH)
	Row.BackgroundColor3 = Theme.ElementBg
	Row.Text = ""
	Row.AutoButtonColor = false
	Row.Parent = parent

	Instance.new("UICorner", Row).CornerRadius = UDim.new(0, 5)
	local Stroke = Instance.new("UIStroke", Row)
	Stroke.Color = Theme.Border
	Stroke.Thickness = 1

	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(1, -(badgeW + 14), 1, 0)
	Label.Position = UDim2.new(0, 8, 0, 0)
	Label.BackgroundTransparency = 1
	Label.Text = labelText
	Label.Font = Enum.Font.GothamMedium
	Label.TextSize = uiPx(11)
	Label.TextColor3 = Theme.TextSecondary
	Label.TextXAlignment = Enum.TextXAlignment.Left
	Label.TextTruncate = Enum.TextTruncate.AtEnd
	Label.Parent = Row

	local Badge = Instance.new("TextLabel")
	Badge.Size = UDim2.new(0, badgeW, 0, badgeH)
	Badge.Position = UDim2.new(1, -(badgeW + 6), 0.5, -math.floor(badgeH / 2))
	Badge.Font = Enum.Font.GothamBold
	Badge.TextSize = uiPx(9)
	Badge.Parent = Row
	Instance.new("UICorner", Badge).CornerRadius = UDim.new(0, 4)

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
	Card.Size = UDim2.new(1, -6, 0, 0)
	Card.AutomaticSize = Enum.AutomaticSize.Y
	Card.BackgroundColor3 = Theme.ElementBg
	Card.BorderSizePixel = 0
	Card.Parent = parent

	Instance.new("UICorner", Card).CornerRadius = UDim.new(0, 5)
	local Stroke = Instance.new("UIStroke", Card)
	Stroke.Color = accentColor or Theme.Border
	Stroke.Thickness = 1

	local Pad = Instance.new("UIPadding", Card)
	Pad.PaddingTop = UDim.new(0, 6)
	Pad.PaddingBottom = UDim.new(0, 6)
	Pad.PaddingLeft = UDim.new(0, 8)
	Pad.PaddingRight = UDim.new(0, 8)

	local Layout = Instance.new("UIListLayout", Card)
	Layout.SortOrder = Enum.SortOrder.LayoutOrder
	Layout.Padding = UDim.new(0, 3)

	local TitleLbl = Instance.new("TextLabel")
	TitleLbl.Size = UDim2.new(1, 0, 0, uiPx(15))
	TitleLbl.BackgroundTransparency = 1
	TitleLbl.Text = titleText
	TitleLbl.Font = Enum.Font.GothamSemibold
	TitleLbl.TextSize = uiPx(11)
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
	DescLbl.TextSize = uiPx(10)
	DescLbl.TextColor3 = Theme.TextSecondary
	DescLbl.TextXAlignment = Enum.TextXAlignment.Left
	DescLbl.TextWrapped = true
	DescLbl.LayoutOrder = 2
	DescLbl.Parent = Card

	return Card
end

local function AddStatusReadout(parent)
	local Card = Instance.new("Frame")
	Card.Size = UDim2.new(1, -6, 0, 0)
	Card.AutomaticSize = Enum.AutomaticSize.Y
	Card.BackgroundColor3 = Theme.ElementBg
	Card.BorderSizePixel = 0
	Card.Parent = parent

	Instance.new("UICorner", Card).CornerRadius = UDim.new(0, 5)
	local Stroke = Instance.new("UIStroke", Card)
	Stroke.Color = Theme.Border
	Stroke.Thickness = 1

	local Pad = Instance.new("UIPadding", Card)
	Pad.PaddingTop = UDim.new(0, 6)
	Pad.PaddingBottom = UDim.new(0, 6)
	Pad.PaddingLeft = UDim.new(0, 8)
	Pad.PaddingRight = UDim.new(0, 8)

	local Layout = Instance.new("UIListLayout", Card)
	Layout.SortOrder = Enum.SortOrder.LayoutOrder
	Layout.Padding = UDim.new(0, 3)

	local StatusLbl = Instance.new("TextLabel")
	StatusLbl.Size = UDim2.new(1, 0, 0, 0)
	StatusLbl.AutomaticSize = Enum.AutomaticSize.Y
	StatusLbl.BackgroundTransparency = 1
	StatusLbl.Text = "Idle"
	StatusLbl.Font = Enum.Font.GothamSemibold
	StatusLbl.TextSize = uiPx(11)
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
	HistoryLbl.TextSize = uiPx(10)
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
	local rowH = uiPx(26)
	local bindW = uiPx(88)
	local bindH = uiPx(22)
	local lblW = uiPx(42)

	local Row = Instance.new("Frame")
	Row.Size = UDim2.new(1, -6, 0, rowH)
	Row.BackgroundTransparency = 1
	Row.Parent = parent

	local Label = Instance.new("TextLabel")
	Label.Size = UDim2.new(0, lblW, 1, 0)
	Label.BackgroundTransparency = 1
	Label.Text = labelText
	Label.Font = Enum.Font.GothamMedium
	Label.TextSize = uiPx(11)
	Label.TextColor3 = Theme.TextSecondary
	Label.TextXAlignment = Enum.TextXAlignment.Left
	Label.Parent = Row

	local BindBtn = Instance.new("TextButton")
	BindBtn.Size = UDim2.new(0, bindW, 0, bindH)
	BindBtn.Position = UDim2.new(0, lblW + 2, 0.5, -math.floor(bindH / 2))
	BindBtn.BackgroundColor3 = Theme.ElementBg
	BindBtn.Text = defaultKeyName
	BindBtn.Font = Enum.Font.GothamMedium
	BindBtn.TextSize = uiPx(11)
	BindBtn.TextColor3 = Theme.TextPrimary
	BindBtn.AutoButtonColor = false
	BindBtn.Parent = Row

	Instance.new("UICorner", BindBtn).CornerRadius = UDim.new(0, 5)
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
	local rowH = uiPx(26)
	local trackW = uiPx(118)
	local trackH = uiPx(22)
	local thumbW = uiPx(6)
	local thumbH = uiPx(15)
	local gap = uiPx(8)

	local Row = Instance.new("Frame")
	Row.Size = UDim2.new(1, -6, 0, rowH)
	Row.BackgroundTransparency = 1
	Row.Parent = parent

	local Track = Instance.new("TextButton")
	Track.Size = UDim2.new(0, trackW, 0, trackH)
	Track.Position = UDim2.new(0, 0, 0.5, -math.floor(trackH / 2))
	Track.BackgroundColor3 = Theme.ElementBg
	Track.Text = ""
	Track.AutoButtonColor = false
	Track.Parent = Row

	Instance.new("UICorner", Track).CornerRadius = UDim.new(0, 5)
	local TrackStroke = Instance.new("UIStroke", Track)
	TrackStroke.Color = Theme.Border
	TrackStroke.Thickness = 1

	local Thumb = Instance.new("Frame")
	Thumb.Size = UDim2.new(0, thumbW, 0, thumbH)
	Thumb.BackgroundColor3 = Theme.Accent
	Thumb.BorderSizePixel = 0
	Thumb.ZIndex = 2
	Thumb.Parent = Track

	Instance.new("UICorner", Thumb).CornerRadius = UDim.new(0, 3)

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
	RightLabel.TextSize = uiPx(11)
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
	local rowH = uiPx(26)
	local boxW = uiPx(118)
	local boxH = uiPx(22)
	local optH = uiPx(22)
	local gap = uiPx(8)

	local Wrapper = Instance.new("Frame")
	Wrapper.Size = UDim2.new(1, -6, 0, rowH)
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

	Instance.new("UICorner", Box).CornerRadius = UDim.new(0, 5)
	local BoxStroke = Instance.new("UIStroke", Box)
	BoxStroke.Color = Theme.Border
	BoxStroke.Thickness = 1

	local SelectedText = Instance.new("TextLabel")
	SelectedText.Size = UDim2.new(1, -22, 1, 0)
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
	Arrow.Position = UDim2.new(1, -18, 0, 0)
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
	RightLabel.TextSize = uiPx(11)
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

	Instance.new("UICorner", ListFrame).CornerRadius = UDim.new(0, 5)
	local ListLayout = Instance.new("UIListLayout", ListFrame)
	ListLayout.SortOrder = Enum.SortOrder.LayoutOrder

	local function setOption(opt, silent)
		Selected = opt
		SelectedText.Text = opt
		Open = false
		TweenService:Create(Wrapper, TweenInfo.new(0.16), { Size = UDim2.new(1, -6, 0, rowH) }):Play()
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
		TweenService:Create(Wrapper, TweenInfo.new(0.16), { Size = UDim2.new(1, -6, 0, targetH) }):Play()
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

-- ==========================================
-- SETTING TAB (SCALE + BIND WORKING)
-- ==========================================
AddCategory("Other")
local SettingPage = AddTab("Setting", "@", "Setting")

local SetLeft, SetRight = CreatePageColumns(SettingPage)

AddSectionHeader(SetLeft, "Display")
AddSlider(SetLeft, "Scale", 50, 160, userScalePercent, 0, function(val)
	userScalePercent = val
	MainScale.Scale = val / 100
end)

AddSectionHeader(SetRight, "UI & Controls")
AddKeybind(SetRight, "Bind:", "RightShift", function(bound)
	if typeof(bound) == "EnumItem" and bound.EnumType == Enum.KeyCode then
		activeToggleKey = bound
	end
end)
AddDropdown(SetRight, "Profile", { "Default", "Profile 1", "Profile 2" }, "Default")

if Tabs[1] then
	Tabs[1].Page.Visible = true
	Tabs[1].Label.TextColor3 = Theme.TextPrimary
	SubTabLabel.Text = Tabs[1].SubHeader
end
