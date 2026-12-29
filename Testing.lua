-- LocalScript: Outside-Map Teleport + Self-View Orbit Camera + Persisted Drag + Toast
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera

local SKY_OFFSET = Vector3.new(0, 350, 0) -- Safe height (agar void ho toh 120-250 try karo)
local TOGGLE_HOTKEY = Enum.KeyCode.V
local TOGGLE_COOLDOWN = 0.35
local DRAG_THRESHOLD = 6
local invisRemote = ReplicatedStorage:FindFirstChild("SkyInvisRemote")

local function getHotkeyLabel(keyCode: Enum.KeyCode): string
	local name = keyCode.Name
	if name == "LeftShift" or name == "RightShift" then return "SHIFT" end
	if name == "LeftControl" or name == "RightControl" then return "CTRL" end
	if name == "LeftAlt" or name == "RightAlt" then return "ALT" end
	return string.upper(name)
end

local hotkeyText = getHotkeyLabel(TOGGLE_HOTKEY)
local savedBtnScalePos: Vector2? = nil

local gui = Instance.new("ScreenGui")
gui.Name = "SkyCloneInvisGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = playerGui

-- Bigger On/Off Button + Hotkey Badge
local btn = Instance.new("TextButton")
btn.Name = "InvisToggle"
btn.Size = UDim2.fromOffset(196, 48)
btn.Position = UDim2.new(1, -212, 0, 16)
btn.BackgroundColor3 = Color3.fromRGB(30, 34, 44)
btn.Text = ""
btn.AutoButtonColor = false
btn.ZIndex = 20
btn.Parent = gui

Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 10)

local btnStroke = Instance.new("UIStroke")
btnStroke.Color = Color3.fromRGB(85, 98, 122)
btnStroke.Thickness = 1.2
btnStroke.Parent = btn

local stateLabel = Instance.new("TextLabel")
stateLabel.Name = "StateLabel"
stateLabel.Size = UDim2.new(1, -64, 1, 0)
stateLabel.Position = UDim2.fromOffset(14, 0)
stateLabel.BackgroundTransparency = 1
stateLabel.TextColor3 = Color3.fromRGB(235, 240, 250)
stateLabel.Font = Enum.Font.GothamBold
stateLabel.TextSize = 14
stateLabel.TextXAlignment = Enum.TextXAlignment.Left
stateLabel.Text = "INVIS: OFF"
stateLabel.ZIndex = 21
stateLabel.Parent = btn

local hotkeyBadge = Instance.new("TextLabel")
hotkeyBadge.Name = "HotkeyBadge"
hotkeyBadge.Size = UDim2.fromOffset(42, 24)
hotkeyBadge.Position = UDim2.new(1, -52, 0.5, -12)
hotkeyBadge.BackgroundColor3 = Color3.fromRGB(18, 21, 29)
hotkeyBadge.BackgroundTransparency = 0.25
hotkeyBadge.TextColor3 = Color3.fromRGB(195, 206, 226)
hotkeyBadge.Font = Enum.Font.GothamBold
hotkeyBadge.TextSize = 11
hotkeyBadge.Text = hotkeyText
hotkeyBadge.ZIndex = 21
hotkeyBadge.Parent = btn
Instance.new("UICorner", hotkeyBadge).CornerRadius = UDim.new(0, 6)

local function clampAndApplyButtonPosition(scaleX: number, scaleY: number)
	local viewSize = camera.ViewportSize
	local btnW = btn.AbsoluteSize.X > 0 and btn.AbsoluteSize.X or btn.Size.X.Offset
	local btnH = btn.AbsoluteSize.Y > 0 and btn.AbsoluteSize.Y or btn.Size.Y.Offset
	local maxX = math.max(0, viewSize.X - btnW)
	local maxY = math.max(0, viewSize.Y - btnH)

	local px = math.clamp(scaleX * viewSize.X, 0, maxX)
	local py = math.clamp(scaleY * viewSize.Y, 0, maxY)

	btn.Position = UDim2.fromOffset(px, py)
	savedBtnScalePos = Vector2.new(
		viewSize.X > 0 and (px / viewSize.X) or scaleX,
		viewSize.Y > 0 and (py / viewSize.Y) or scaleY
	)
end

local function restoreButtonPosition()
	if savedBtnScalePos then
		clampAndApplyButtonPosition(savedBtnScalePos.X, savedBtnScalePos.Y)
	else
		btn.Position = UDim2.new(1, -212, 0, 16)
	end
end

local clickSfx = Instance.new("Sound")
clickSfx.SoundId = "rbxassetid://6895079853"
clickSfx.Volume = 0.35
clickSfx.Parent = btn

-- Small Notification Container
local toastHolder = Instance.new("Frame")
toastHolder.Name = "ToastHolder"
toastHolder.Size = UDim2.fromOffset(220, 40)
toastHolder.Position = UDim2.fromOffset(16, 74)
toastHolder.BackgroundTransparency = 1
toastHolder.ZIndex = 20
toastHolder.Parent = gui

local function syncToastHolder()
	local absPos = btn.AbsolutePosition
	local absSize = btn.AbsoluteSize
	local viewSize = camera.ViewportSize
	local x = math.clamp(absPos.X + absSize.X - toastHolder.Size.X.Offset, 8, math.max(8, viewSize.X - toastHolder.Size.X.Offset - 8))
	local y = math.clamp(absPos.Y + absSize.Y + 10, 8, math.max(8, viewSize.Y - toastHolder.Size.Y.Offset - 8))
	toastHolder.Position = UDim2.fromOffset(x, y)
end

task.defer(syncToastHolder)
btn:GetPropertyChangedSignal("AbsolutePosition"):Connect(syncToastHolder)
camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	restoreButtonPosition()
	syncToastHolder()
end)

local activeToast: Frame? = nil
local toastToken = 0

local function showNotification(title: string, isEnabled: boolean)
	syncToastHolder()
	toastToken += 1
	local currentToken = toastToken

	if activeToast then
		activeToast:Destroy()
		activeToast = nil
	end

	local toast = Instance.new("Frame")
	toast.Size = UDim2.fromOffset(220, 36)
	toast.Position = UDim2.fromOffset(24, 0)
	toast.BackgroundColor3 = isEnabled and Color3.fromRGB(24, 92, 66) or Color3.fromRGB(38, 43, 56)
	toast.BackgroundTransparency = 1
	toast.ZIndex = 20
	toast.Parent = toastHolder
	activeToast = toast

	Instance.new("UICorner", toast).CornerRadius = UDim.new(0, 8)

	local stroke = Instance.new("UIStroke")
	stroke.Color = isEnabled and Color3.fromRGB(64, 196, 138) or Color3.fromRGB(92, 102, 124)
	stroke.Thickness = 1
	stroke.Transparency = 1
	stroke.Parent = toast

	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(8, 8)
	dot.Position = UDim2.new(0, 12, 0.5, -4)
	dot.BackgroundColor3 = isEnabled and Color3.fromRGB(92, 235, 165) or Color3.fromRGB(165, 174, 192)
	dot.BorderSizePixel = 0
	dot.Parent = toast
	Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -30, 1, 0)
	label.Position = UDim2.fromOffset(26, 0)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(242, 246, 255)
	label.Font = Enum.Font.GothamMedium
	label.TextSize = 12
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTransparency = 1
	label.Text = title
	label.Parent = toast

	local showInfo = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(toast, showInfo, { Position = UDim2.fromOffset(0, 0), BackgroundTransparency = 0.08 }):Play()
	TweenService:Create(stroke, showInfo, { Transparency = 0 }):Play()
	TweenService:Create(label, showInfo, { TextTransparency = 0 }):Play()

	task.delay(1.6, function()
		if toastToken ~= currentToken or not toast.Parent then return end
		local hideInfo = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local outTween = TweenService:Create(toast, hideInfo, { Position = UDim2.fromOffset(18, 0), BackgroundTransparency = 1 })
		TweenService:Create(stroke, hideInfo, { Transparency = 1 }):Play()
		TweenService:Create(label, hideInfo, { TextTransparency = 1 }):Play()
		outTween:Play()
		outTween.Completed:Once(function()
			if toastToken == currentToken and toast.Parent then
				toast:Destroy()
				activeToast = nil
			end
		end)
	end)
end

-- State
local isOn = false
local isBusy = false
local lastToggleTime = 0
local savedCFrame: CFrame? = nil
local ghostModel: Model? = nil

-- Self-view orbit camera state
local yaw = 0
local pitch = 0.22
local distance = 8.5
local orbitDragging = false
local orbitInput: InputObject? = nil
local lastOrbitPos = Vector2.zero
local CAM_BIND_NAME = "SkyInvisSelfViewCam"

local function setButtonVisual(enabled: boolean)
	stateLabel.Text = enabled and "INVIS: ON" or "INVIS: OFF"
	btn.BackgroundColor3 = enabled and Color3.fromRGB(36, 130, 92) or Color3.fromRGB(30, 34, 44)
	btnStroke.Color = enabled and Color3.fromRGB(78, 212, 152) or Color3.fromRGB(85, 98, 122)
end

local function destroyGhost()
	if ghostModel then
		ghostModel:Destroy()
		ghostModel = nil
	end
end

local function buildSelfGhost(originCFrame: CFrame)
	destroyGhost()
	local char = player.Character
	if not char then return end

	local model = Instance.new("Model")
	model.Name = "SelfViewGhost"

	local anchorPart: BasePart? = nil
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			local p = Instance.new("Part")
			p.Name = d.Name
			p.Size = d.Size
			p.CFrame = d.CFrame
			p.Color = d.Color
			p.Material = d.Material
			p.Transparency = math.clamp(d.Transparency + 0.25, 0.25, 0.75)
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Parent = model
			if d.Name == "UpperTorso" or d.Name == "Torso" or d.Name == "Head" then
				anchorPart = p
			end
		end
	end

	if not anchorPart then
		anchorPart = model:FindFirstChildWhichIsA("BasePart")
	end
	if anchorPart then
		model.PrimaryPart = anchorPart
	end

	model.Parent = workspace
	model:PivotTo(originCFrame)
	ghostModel = model
end

local function startSelfViewCamera(targetCFrame: CFrame)
	pcall(function()
		RunService:UnbindFromRenderStep(CAM_BIND_NAME)
	end)

	local focusPos = targetCFrame.Position + Vector3.new(0, 1.5, 0)
	camera.CameraType = Enum.CameraType.Scriptable

	RunService:BindToRenderStep(CAM_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		if not isOn then return end
		local rot = CFrame.fromEulerAnglesYXZ(-pitch, yaw, 0)
		local camPos = focusPos + (rot * Vector3.new(0, 0, distance))
		camera.CFrame = CFrame.lookAt(camPos, focusPos)
	end)
end

local function stopSelfViewCamera()
	pcall(function()
		RunService:UnbindFromRenderStep(CAM_BIND_NAME)
	end)
	camera.CameraType = Enum.CameraType.Custom
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum
	end
end

local function moveCharacter(targetCFrame: CFrame, anchorRoot: boolean)
	local char = player.Character
	if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end

	root.Anchored = anchorRoot
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") then
			d.AssemblyLinearVelocity = Vector3.zero
			d.AssemblyAngularVelocity = Vector3.zero
		end
	end
	char:PivotTo(targetCFrame)
end

local function toggleInvis()
	local now = os.clock()
	if isBusy or (now - lastToggleTime) < TOGGLE_COOLDOWN then return end
	lastToggleTime = now

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not root or not hum then return end

	isBusy = true
	isOn = not isOn
	clickSfx:Play()

	if isOn then
		savedCFrame = root.CFrame
		local _, ry, _ = savedCFrame:ToEulerAnglesYXZ()
		yaw = ry
		pitch = 0.22

		local outsideCFrame = savedCFrame + SKY_OFFSET
		moveCharacter(outsideCFrame, true)
		buildSelfGhost(savedCFrame)
		startSelfViewCamera(savedCFrame)

		if invisRemote and invisRemote:IsA("RemoteEvent") then
			task.defer(function()
				invisRemote:FireServer(true, outsideCFrame, savedCFrame)
			end)
		end

		setButtonVisual(true)
		showNotification("Invisibility ON • Self View", true)
	else
		stopSelfViewCamera()
		destroyGhost()

		local returnCFrame = savedCFrame or root.CFrame
		moveCharacter(returnCFrame, false)

		if invisRemote and invisRemote:IsA("RemoteEvent") then
			task.defer(function()
				invisRemote:FireServer(false, returnCFrame)
			end)
		end

		setButtonVisual(false)
		showNotification("Invisibility OFF • Returned", false)
	end

	isBusy = false
end

-- Orbit camera drag (Mouse Right-Click or Touch outside button)
UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if not isOn or gameProcessed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton2 or input.UserInputType == Enum.UserInputType.Touch then
		orbitDragging = true
		orbitInput = input
		lastOrbitPos = input.Position
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject)
	if not isOn or not orbitDragging or input ~= orbitInput then return end
	local delta = input.Position - lastOrbitPos
	lastOrbitPos = input.Position
	yaw -= delta.X * 0.006
	pitch = math.clamp(pitch + delta.Y * 0.005, -0.75, 1.15)
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input == orbitInput then
		orbitDragging = false
		orbitInput = nil
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
	if not isOn or gameProcessed then return end
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		distance = math.clamp(distance - input.Position.Z * 1.5, 4, 22)
	end
end)

-- Button Drag + Click (Mouse + Touch) with scale persistence
local dragging = false
local movedEnough = false
local dragInput: InputObject? = nil
local dragStartPos = Vector2.zero
local startGuiPos = UDim2.new()

btn.InputBegan:Connect(function(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		movedEnough = false
		dragInput = input
		dragStartPos = input.Position
		startGuiPos = btn.Position
	end
end)

UserInputService.InputChanged:Connect(function(input: InputObject)
	if not dragging or input ~= dragInput then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		local delta = input.Position - dragStartPos
		if delta.Magnitude >= DRAG_THRESHOLD then
			movedEnough = true
		end
		if movedEnough then
			local viewSize = camera.ViewportSize
			local rawX = startGuiPos.X.Scale * viewSize.X + startGuiPos.X.Offset + delta.X
			local rawY = startGuiPos.Y.Scale * viewSize.Y + startGuiPos.Y.Offset + delta.Y
			local scaleX = viewSize.X > 0 and (rawX / viewSize.X) or 0
			local scaleY = viewSize.Y > 0 and (rawY / viewSize.Y) or 0
			clampAndApplyButtonPosition(scaleX, scaleY)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if input == dragInput then
		local wasClick = dragging and not movedEnough
		dragging = false
		dragInput = nil
		if wasClick then
			toggleInvis()
		end
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then return end
	if input.KeyCode == TOGGLE_HOTKEY then
		toggleInvis()
	end
end)

player.CharacterAdded:Connect(function()
	isOn = false
	isBusy = false
	savedCFrame = nil
	orbitDragging = false
	orbitInput = nil
	stopSelfViewCamera()
	destroyGhost()
	setButtonVisual(false)
	task.defer(function()
		restoreButtonPosition()
		syncToastHolder()
	end)
end)
