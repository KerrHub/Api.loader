print("GUI script started")

local TweenService = game:GetService("TweenService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local DISCORD_INVITE = "https://discord.gg/QxRKp9wNeE"
local TOGGLE_KEY = Enum.KeyCode.RightShift -- PC keybind to open/close panel

local gui = Instance.new("ScreenGui")
gui.Name = "KerrHubGui"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local function make(class, props, parent)
	local object = Instance.new(class)
	for name, value in pairs(props) do
		object[name] = value
	end
	object.Parent = parent
	return object
end

local function corner(parent, radius)
	make("UICorner", { CornerRadius = UDim.new(0, radius or 10) }, parent)
end

-- Muted, low-contrast ("weak" / modern slate) palette — RGB rainbow removed
local theme = {
	bg = Color3.fromRGB(22, 24, 29),
	surface = Color3.fromRGB(34, 37, 44),
	surfaceHover = Color3.fromRGB(44, 48, 57),
	border = Color3.fromRGB(62, 67, 79),
	text = Color3.fromRGB(205, 210, 219),
	mutedText = Color3.fromRGB(145, 152, 166),
	blue = Color3.fromRGB(68, 92, 122),
	green = Color3.fromRGB(58, 94, 82),
	red = Color3.fromRGB(112, 62, 70),
	purple = Color3.fromRGB(82, 70, 108),
	amber = Color3.fromRGB(116, 92, 58),
	cyan = Color3.fromRGB(58, 92, 104),
	light = Color3.fromRGB(186, 191, 200),
	gold = Color3.fromRGB(132, 114, 72),
}

local frame = make("Frame", {
	Size = UDim2.fromOffset(395, 488),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = theme.bg,
	BorderSizePixel = 0,
}, gui)
corner(frame, 14)
make("UIDragDetector", {}, frame)
make("UIStroke", {
	Thickness = 1,
	Color = theme.border,
	Transparency = 0.35,
}, frame)

local title = make("TextLabel", {
	Size = UDim2.new(1, -158, 0, 45),
	Position = UDim2.fromOffset(14, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = theme.text,
	Text = "KERR HUB",
}, frame)

local discordButton = make("TextButton", {
	Size = UDim2.fromOffset(82, 28),
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0, 22.5),
	BackgroundColor3 = theme.surface,
	AutoButtonColor = false,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamMedium,
	TextSize = 12,
	TextColor3 = theme.text,
	Text = "Discord",
}, frame)
corner(discordButton, 8)
make("UIStroke", {
	Thickness = 1,
	Color = theme.border,
	Transparency = 0.45,
}, discordButton)

local copyingDiscord = false
discordButton.MouseButton1Click:Connect(function()
	if copyingDiscord then
		return
	end
	copyingDiscord = true

	local copied = false
	if type(setclipboard) == "function" then
		copied = pcall(setclipboard, DISCORD_INVITE)
	elseif type(toclipboard) == "function" then
		copied = pcall(toclipboard, DISCORD_INVITE)
	end

	discordButton.Text = copied and "Copied!" or "No clip"
	discordButton.BackgroundColor3 = copied and theme.green or theme.red
	task.wait(1.5)
	discordButton.Text = "Discord"
	discordButton.BackgroundColor3 = theme.surface
	copyingDiscord = false
end)

-- Compact panel toggle button (works on mobile/touch as well as PC)
local panelToggleChip = make("TextButton", {
	Size = UDim2.fromOffset(66, 28),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.04),
	BackgroundColor3 = theme.surface,
	AutoButtonColor = false,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamMedium,
	TextSize = 12,
	TextColor3 = theme.text,
	Text = "Panel",
	Visible = false,
}, gui)
corner(panelToggleChip, 8)
make("UIStroke", {
	Thickness = 1,
	Color = theme.border,
	Transparency = 0.45,
}, panelToggleChip)

local panelOpen = true
local function setPanelOpen(state)
	panelOpen = state
	frame.Visible = panelOpen
	panelToggleChip.Visible = not panelOpen
end

panelToggleChip.MouseButton1Click:Connect(function()
	setPanelOpen(true)
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == TOGGLE_KEY then
		setPanelOpen(not panelOpen)
	end
end)

local function makeButton(text, y, color, textColor)
	local button = make("TextButton", {
		Size = UDim2.new(1, -30, 0, 52),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, y),
		BackgroundColor3 = color,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamMedium,
		TextSize = 16,
		TextColor3 = textColor or theme.text,
		Text = text,
	}, frame)
	corner(button, 10)
	make("UIStroke", {
		Thickness = 1,
		Color = theme.border,
		Transparency = 0.55,
	}, button)

	local scale = make("UIScale", { Scale = 1 }, button)
	local function grow(size)
		TweenService:Create(scale, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = size }):Play()
	end

	button.MouseEnter:Connect(function() grow(1.03) end)
	button.MouseLeave:Connect(function() grow(1) end)
	button.MouseButton1Down:Connect(function() grow(0.97) end)
	button.MouseButton1Up:Connect(function() grow(1) end)
	return button
end

local function getRoot()
	local character = localPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid()
	local character = localPlayer.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function safeChild(parent, index)
	if not parent then
		return nil
	end
	local ok, children = pcall(function()
		return parent:GetChildren()
	end)
	if not ok or type(children) ~= "table" then
		return nil
	end
	return children[index]
end

local function touchTargets(targets, repeatCount, interDelay, maxTargets)
	local r = getRoot()
	if not r or type(firetouchinterest) ~= "function" then
		return
	end
	local reps = math.max(1, repeatCount or 1)
	local cap = maxTargets or math.huge
	local seenParts = {}
	local cleanTargets = {}
	for _, v in ipairs(targets) do
		if v and v:IsA("BasePart") and not seenParts[v] then
			seenParts[v] = true
			table.insert(cleanTargets, v)
			if #cleanTargets >= cap then
				break
			end
		end
	end

	for wave = 1, reps do
		for _, v in ipairs(cleanTargets) do
			if v and v.Parent then
				pcall(function()
					firetouchinterest(r, v, 0)
					firetouchinterest(r, v, 1)
				end)
			end
		end
		if interDelay and interDelay > 0 and wave < reps then
			task.wait(interDelay)
		end
	end
end

local runButton = makeButton("Touch all disappearing blocks", 48, theme.blue)
local loopButton = makeButton("Start touch all disappearing blocks loop", 112, theme.green)

local DELAY = 0.02 -- max-throughput loop interval
local BLOCK_LOOP_BURST_COUNT = 12 -- waves per loop tick (max power)
local BLOCK_LOOP_INTER_DELAY = 0.005 -- minimal pause between waves inside a tick
local BLOCK_LOOP_MAX_TARGETS = 500 -- high target cap to prevent frame lockups
local PRESS_LOOP_DELAY = 0.25 -- seconds to wait between Loop press button runs
local PRESS_BURST_COUNT = 24 -- ultra power burst waves per Press button activation
local PRESS_INTER_BURST_DELAY = 0.015 -- brief pause between burst waves to avoid executor drop
local PRESS_TELEPORT_ON_BURST = false -- set true only if Gudock requires physical proximity
local FLY_SPEED = 55 -- studs/sec for PC and Mobile fly
local INVIS_VOID_CFRAME = CFrame.new(0, 100000, 0) -- off-map spot where real body is shifted
local loop = nil
local loopTickBusy = false

local function triggerFolderInteractions(folder)
	if not folder then
		return
	end
	for _, desc in ipairs(folder:GetDescendants()) do
		if desc:IsA("ProximityPrompt") and type(fireproximityprompt) == "function" then
			pcall(fireproximityprompt, desc)
		elseif desc:IsA("ClickDetector") and type(fireclickdetector) == "function" then
			pcall(fireclickdetector, desc)
		end
	end
end

local function collectAllBlocksTargets()
	local trollPart1 = workspace:FindFirstChild("TrollPart1")
	local trollStair = workspace:FindFirstChild("TrollStair")
	local gudock = workspace:FindFirstChild("Gudock")
	local namedPart = trollPart1 and trollPart1:FindFirstChild("\236\130\172\235\157\188\236\167\128\235\138\148 \237\140\140\237\138\184")
	local stairPart = trollStair and trollStair:FindFirstChild("Part")

	local targets = {
		gudock,
		safeChild(trollPart1, 47),
		namedPart,
		safeChild(trollPart1, 24),
		safeChild(trollPart1, 2),
		safeChild(trollPart1, 45),
		safeChild(trollPart1, 44),
		safeChild(trollPart1, 43),
		safeChild(trollPart1, 42),
		safeChild(trollPart1, 41),
		safeChild(trollPart1, 40),
		safeChild(trollPart1, 39),
		safeChild(trollPart1, 38),
		safeChild(trollPart1, 37),
		safeChild(trollPart1, 36),
		safeChild(trollPart1, 35),
		safeChild(trollPart1, 34),
		safeChild(trollPart1, 33),
		safeChild(trollPart1, 32),
		safeChild(trollPart1, 31),
		safeChild(trollPart1, 30),
		safeChild(trollPart1, 29),
		safeChild(trollPart1, 28),
		safeChild(trollPart1, 27),
		safeChild(trollPart1, 26),
		safeChild(trollPart1, 25),
		safeChild(trollPart1, 46),
		safeChild(trollPart1, 23),
		safeChild(trollPart1, 22),
		safeChild(trollPart1, 21),
		safeChild(trollPart1, 20),
		safeChild(trollPart1, 19),
		safeChild(trollPart1, 18),
		safeChild(trollPart1, 17),
		safeChild(trollPart1, 16),
		safeChild(trollPart1, 15),
		safeChild(trollPart1, 14),
		safeChild(trollPart1, 13),
		safeChild(trollPart1, 12),
		safeChild(trollPart1, 11),
		safeChild(trollPart1, 10),
		safeChild(trollPart1, 9),
		safeChild(trollPart1, 8),
		safeChild(trollPart1, 7),
		safeChild(trollPart1, 6),
		safeChild(trollPart1, 5),
		safeChild(trollPart1, 4),
		safeChild(trollPart1, 3),
		safeChild(trollStair, 55),
		stairPart,
		safeChild(trollStair, 28),
		safeChild(trollStair, 2),
		safeChild(trollStair, 53),
		safeChild(trollStair, 52),
		safeChild(trollStair, 51),
		safeChild(trollStair, 50),
		safeChild(trollStair, 49),
		safeChild(trollStair, 48),
		safeChild(trollStair, 47),
		safeChild(trollStair, 46),
		safeChild(trollStair, 45),
		safeChild(trollStair, 44),
		safeChild(trollStair, 43),
		safeChild(trollStair, 42),
		safeChild(trollStair, 41),
		safeChild(trollStair, 40),
		safeChild(trollStair, 39),
		safeChild(trollStair, 38),
		safeChild(trollStair, 37),
		safeChild(trollStair, 36),
		safeChild(trollStair, 35),
		safeChild(trollStair, 34),
		safeChild(trollStair, 33),
		safeChild(trollStair, 32),
		safeChild(trollStair, 31),
		safeChild(trollStair, 30),
		safeChild(trollStair, 29),
		safeChild(trollStair, 54),
		safeChild(trollStair, 27),
		safeChild(trollStair, 26),
		safeChild(trollStair, 25),
		safeChild(trollStair, 24),
		safeChild(trollStair, 23),
		safeChild(trollStair, 22),
		safeChild(trollStair, 21),
		safeChild(trollStair, 20),
		safeChild(trollStair, 19),
		safeChild(trollStair, 18),
		safeChild(trollStair, 17),
		safeChild(trollStair, 16),
		safeChild(trollStair, 15),
		safeChild(trollStair, 14),
		safeChild(trollStair, 13),
		safeChild(trollStair, 12),
		safeChild(trollStair, 11),
		safeChild(trollStair, 10),
		safeChild(trollStair, 9),
		safeChild(trollStair, 8),
		safeChild(trollStair, 7),
		safeChild(trollStair, 6),
		safeChild(trollStair, 5),
		safeChild(trollStair, 4),
		safeChild(trollStair, 3),
	}

	local function appendFolderParts(folder)
		if not folder then
			return
		end
		if folder:IsA("BasePart") then
			table.insert(targets, folder)
		end
		for _, desc in ipairs(folder:GetDescendants()) do
			if desc:IsA("BasePart") then
				table.insert(targets, desc)
				if #targets >= BLOCK_LOOP_MAX_TARGETS then
					break
				end
			end
		end
	end

	appendFolderParts(gudock)
	if #targets < BLOCK_LOOP_MAX_TARGETS then
		appendFolderParts(trollPart1)
	end
	if #targets < BLOCK_LOOP_MAX_TARGETS then
		appendFolderParts(trollStair)
	end

	-- Extra pass: TouchTransmitter parts in workspace within the hard cap
	if #targets < BLOCK_LOOP_MAX_TARGETS then
		for _, desc in ipairs(workspace:GetDescendants()) do
			if desc:IsA("TouchTransmitter") and desc.Parent and desc.Parent:IsA("BasePart") then
				table.insert(targets, desc.Parent)
				if #targets >= BLOCK_LOOP_MAX_TARGETS then
					break
				end
			end
		end
	end

	triggerFolderInteractions(trollPart1)
	triggerFolderInteractions(trollStair)

	return targets
end

local function runScript(isLoopTick)
	if isLoopTick and loopTickBusy then
		return
	end
	if isLoopTick then
		loopTickBusy = true
	end

	local targets = collectAllBlocksTargets()
	if isLoopTick then
		touchTargets(targets, BLOCK_LOOP_BURST_COUNT, BLOCK_LOOP_INTER_DELAY, BLOCK_LOOP_MAX_TARGETS)
		loopTickBusy = false
	else
		touchTargets(targets, 5, 0.008, BLOCK_LOOP_MAX_TARGETS)
	end
end

runButton.MouseButton1Click:Connect(function()
	runScript(false)
end)

loopButton.MouseButton1Click:Connect(function()
	if loop then
		task.cancel(loop)
		loop = nil
		loopTickBusy = false
		loopButton.Text = "Start touch all disappearing blocks loop"
		loopButton.BackgroundColor3 = theme.green
	else
		loopButton.Text = "Stop loop"
		loopButton.BackgroundColor3 = theme.red
		loop = task.spawn(function()
			while true do
				runScript(true)
				task.wait(DELAY)
			end
		end)
	end
end)

local hopButton = makeButton("Server hop", 176, theme.purple)
local hopping = false
hopButton.MouseButton1Click:Connect(function()
	if hopping then
		return
	end
	hopping = true
	hopButton.Text = "Searching..."

	local ok, result = pcall(function()
		local url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Desc&excludeFullGames=true&limit=100"
		return HttpService:JSONDecode(game:HttpGet(url))
	end)

	local choices = {}
	local seenIds = {}
	if ok and type(result) == "table" and type(result.data) == "table" then
		for _, server in ipairs(result.data) do
			if server.id and not seenIds[server.id] and server.id ~= game.JobId and server.playing and server.maxPlayers and server.playing < server.maxPlayers then
				seenIds[server.id] = true
				table.insert(choices, server.id)
			end
		end
	end

	if #choices > 0 then
		hopButton.Text = "Hopping..."
		pcall(function()
			TeleportService:TeleportToPlaceInstance(game.PlaceId, choices[math.random(#choices)], localPlayer)
		end)
	else
		hopButton.Text = "No server found"
	end

	task.wait(5)
	hopButton.Text = "Server hop"
	hopping = false
end)

-- Built-in Fly (PC + Mobile)
local flying = false
local flyConn = nil
local flyBV = nil
local flyBG = nil

local function stopFly()
	flying = false
	if flyConn then
		flyConn:Disconnect()
		flyConn = nil
	end
	if flyBV then
		flyBV:Destroy()
		flyBV = nil
	end
	if flyBG then
		flyBG:Destroy()
		flyBG = nil
	end
	local hum = getHumanoid()
	if hum then
		hum.PlatformStand = false
	end
end

local function startFly()
	local root = getRoot()
	local hum = getHumanoid()
	if not root or not hum then
		return
	end
	stopFly()
	flying = true
	hum.PlatformStand = true

	flyBV = Instance.new("BodyVelocity")
	flyBV.Name = "KerrFlyVelocity"
	flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	flyBV.Velocity = Vector3.zero
	flyBV.Parent = root

	flyBG = Instance.new("BodyGyro")
	flyBG.Name = "KerrFlyGyro"
	flyBG.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
	flyBG.P = 3000
	flyBG.CFrame = workspace.CurrentCamera.CFrame
	flyBG.Parent = root

	flyConn = RunService.RenderStepped:Connect(function()
		if not flying then
			return
		end
		local currentRoot = getRoot()
		local currentHum = getHumanoid()
		local cam = workspace.CurrentCamera
		if not currentRoot or not currentHum or not cam then
			return
		end

		if flyBV.Parent ~= currentRoot then
			flyBV.Parent = currentRoot
		end
		if flyBG.Parent ~= currentRoot then
			flyBG.Parent = currentRoot
		end

		local moveDir = currentHum.MoveDirection
		local vertical = 0
		if UserInputService.KeyboardEnabled then
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
				vertical += 1
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
				vertical -= 1
			end
		end
		if UserInputService.TouchEnabled and currentHum.Jump then
			vertical += 0.65
		end

		local camLook = cam.CFrame.LookVector
		local flatLook = Vector3.new(camLook.X, 0, camLook.Z)
		if flatLook.Magnitude > 0.001 then
			flatLook = flatLook.Unit
		end

		local velocity = moveDir * FLY_SPEED + Vector3.new(0, vertical * FLY_SPEED * 0.85, 0)
		if moveDir.Magnitude > 0.05 and UserInputService.TouchEnabled then
			velocity += flatLook * (moveDir.Magnitude * FLY_SPEED * 0.25)
		end

		flyBV.Velocity = velocity
		flyBG.CFrame = CFrame.lookAt(currentRoot.Position, currentRoot.Position + camLook)
	end)
end

local flyButton = makeButton("Fly (PC/Mobile): OFF", 304, theme.amber)
flyButton.MouseButton1Click:Connect(function()
	if flying then
		stopFly()
		flyButton.Text = "Fly (PC/Mobile): OFF"
		flyButton.BackgroundColor3 = theme.amber
	else
		startFly()
		flyButton.Text = "Fly (PC/Mobile): ON"
		flyButton.BackgroundColor3 = theme.green
	end
end)

-- Built-in Noclip (PC + Mobile)
local noclip = false
local noclipConn = nil
local savedCollide = {}

local function restoreNoclipParts()
	for part, canCollide in pairs(savedCollide) do
		if part and part.Parent then
			pcall(function()
				part.CanCollide = canCollide
			end)
		end
	end
	table.clear(savedCollide)
end

local function stopNoclip()
	noclip = false
	if noclipConn then
		noclipConn:Disconnect()
		noclipConn = nil
	end
	restoreNoclipParts()
end

local function startNoclip()
	stopNoclip()
	noclip = true
	noclipConn = RunService.Stepped:Connect(function()
		if not noclip then
			return
		end
		local character = localPlayer.Character
		if not character then
			return
		end
		for _, desc in ipairs(character:GetDescendants()) do
			if desc:IsA("BasePart") then
				if savedCollide[desc] == nil then
					savedCollide[desc] = desc.CanCollide
				end
				if desc.CanCollide then
					desc.CanCollide = false
				end
			end
		end
	end)
end

-- Client-side Clone-Swap Invisibility (shifts real body to void, keeps local decoy clone at spot)
local invisActive = false
local savedReturnCFrame = nil
local activeDecoy = nil

local function destroyDecoy()
	if activeDecoy and activeDecoy.Parent then
		activeDecoy:Destroy()
	end
	activeDecoy = nil
end

local function spawnDecoyAt(cframe)
	destroyDecoy()
	local character = localPlayer.Character
	if not character then
		return
	end

	local prevArchivable = character.Archivable
	character.Archivable = true
	local ok, clone = pcall(function()
		return character:Clone()
	end)
	character.Archivable = prevArchivable

	if not ok or not clone then
		return
	end

	clone.Name = "KerrInvisClone"
	for _, desc in ipairs(clone:GetDescendants()) do
		if desc:IsA("Script") or desc:IsA("LocalScript") or desc:IsA("Animator") then
			desc:Destroy()
		elseif desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			desc.CanTouch = false
			desc.CanQuery = false
		end
	end

	local cloneRoot = clone:FindFirstChild("HumanoidRootPart")
	if cloneRoot and cloneRoot:IsA("BasePart") then
		clone.PrimaryPart = cloneRoot
		clone:PivotTo(cframe)
	end

	clone.Parent = workspace
	activeDecoy = clone
end

local function setCharacterHidden(hidden)
	local character = localPlayer.Character
	if not character then
		return
	end
	for _, desc in ipairs(character:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.LocalTransparencyModifier = hidden and 1 or 0
		elseif desc:IsA("Decal") or desc:IsA("Texture") then
			desc.Transparency = hidden and 1 or 0
		end
	end
end

local function disableInvisibility()
	invisActive = false
	destroyDecoy()
	setCharacterHidden(false)

	local root = getRoot()
	local hum = getHumanoid()
	if root and savedReturnCFrame then
		root.CFrame = savedReturnCFrame
	end
	if hum and workspace.CurrentCamera then
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		workspace.CurrentCamera.CameraSubject = hum
	end
	savedReturnCFrame = nil
end

local function enableInvisibility()
	local root = getRoot()
	local hum = getHumanoid()
	if not root or not hum then
		return
	end
	disableInvisibility()

	invisActive = true
	savedReturnCFrame = root.CFrame
	spawnDecoyAt(savedReturnCFrame)
	setCharacterHidden(true)

	root.CFrame = INVIS_VOID_CFRAME
	local cam = workspace.CurrentCamera
	if cam then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(savedReturnCFrame.Position + Vector3.new(0, 6, 12), savedReturnCFrame.Position)
	end
end

localPlayer.CharacterAdded:Connect(function()
	table.clear(savedCollide)
	destroyDecoy()
	invisActive = false
	savedReturnCFrame = nil
	if workspace.CurrentCamera then
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
	task.wait(0.25)
	if flying then
		startFly()
	end
	if noclip then
		startNoclip()
	end
end)

local minButton = make("TextButton", {
	Size = UDim2.fromOffset(34, 34),
	Position = UDim2.new(1, 12, 0, 6),
	BackgroundColor3 = theme.surface,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = theme.text,
	Text = "—",
}, frame)
corner(minButton, 8)

local leftArrow = make("TextButton", {
	Size = UDim2.fromOffset(34, 34),
	Position = UDim2.new(0, -46, 0, 46),
	BackgroundColor3 = theme.surface,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = theme.text,
	Text = "<",
}, frame)
corner(leftArrow, 8)

local rightArrow = make("TextButton", {
	Size = UDim2.fromOffset(34, 34),
	Position = UDim2.new(1, 12, 0, 46),
	BackgroundColor3 = theme.surface,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextColor3 = theme.text,
	Text = ">",
}, frame)
corner(rightArrow, 8)

local pageLabel = make("TextLabel", {
	Size = UDim2.fromOffset(50, 30),
	Position = UDim2.new(1, 4, 0, 86),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamMedium,
	TextSize = 14,
	TextColor3 = theme.mutedText,
}, frame)

local page1 = { runButton, loopButton, hopButton, flyButton }
local page2 = {}
local page3 = {}
local currentPage = 1
local minimized = false

local fullSize = frame.Size
local smallSize = UDim2.fromOffset(fullSize.X.Offset, 46)
local shift = math.floor((fullSize.Y.Offset - 46) / 2)

local function showPage()
	local pages = { page1, page2, page3 }
	for pageIndex, list in ipairs(pages) do
		local visible = (not minimized) and (currentPage == pageIndex)
		for _, item in ipairs(list) do
			item.Visible = visible
		end
	end
	leftArrow.Visible = not minimized
	rightArrow.Visible = not minimized
	pageLabel.Text = currentPage .. "/3"
	pageLabel.Visible = not minimized
	discordButton.Position = minimized and UDim2.new(1, -12, 0.5, 0) or UDim2.new(1, -12, 0, 22.5)
end

minButton.MouseButton1Click:Connect(function()
	minimized = not minimized
	if minimized then
		frame.Size = smallSize
		frame.Position -= UDim2.fromOffset(0, shift)
		minButton.Text = "+"
	else
		frame.Size = fullSize
		frame.Position += UDim2.fromOffset(0, shift)
		minButton.Text = "—"
	end
	showPage()
end)

leftArrow.MouseButton1Click:Connect(function()
	currentPage = math.max(1, currentPage - 1)
	showPage()
end)

rightArrow.MouseButton1Click:Connect(function()
	currentPage = math.min(3, currentPage + 1)
	showPage()
end)

local function allBlocksScript()
	local trollPart1 = workspace:FindFirstChild("TrollPart1")
	local targets = {
		safeChild(trollPart1, 24),
		safeChild(trollPart1, 25),
		safeChild(trollPart1, 23),
		safeChild(trollPart1, 22),
		safeChild(trollPart1, 21),
		safeChild(trollPart1, 20),
		safeChild(trollPart1, 19),
		safeChild(trollPart1, 18),
		safeChild(trollPart1, 17),
		safeChild(trollPart1, 16),
		safeChild(trollPart1, 15),
		safeChild(trollPart1, 14),
		safeChild(trollPart1, 13),
		safeChild(trollPart1, 12),
		safeChild(trollPart1, 11),
		safeChild(trollPart1, 10),
		safeChild(trollPart1, 9),
		safeChild(trollPart1, 8),
		safeChild(trollPart1, 7),
		safeChild(trollPart1, 6),
		safeChild(trollPart1, 5),
		safeChild(trollPart1, 4),
		safeChild(trollPart1, 28),
		safeChild(trollPart1, 26),
		safeChild(trollPart1, 27),
	}
	touchTargets(targets, 3, 0.01)
end

local allButton = makeButton("Chain reaction: OFF", 48, theme.red)
table.insert(page2, allButton)

local allOn = false
local allBusy = false
allButton.MouseButton1Click:Connect(function()
	allOn = not allOn
	allButton.Text = allOn and "Chain reaction: ON" or "Chain reaction: OFF"
	allButton.BackgroundColor3 = allOn and theme.green or theme.red
end)

local function onAllTouched(hit)
	if not hit or not hit.Parent then
		return
	end
	local toucher = Players:GetPlayerFromCharacter(hit.Parent)
	if not allOn or allBusy or not toucher then
		return
	end
	allBusy = true
	print("All blocks trigger fired")
	task.spawn(allBlocksScript)
	task.wait(3) -- cooldown
	allBusy = false
end

task.spawn(function()
	local folder = workspace:WaitForChild("TrollPart1", 10)
	if not folder then
		return
	end

	local waited = 0
	while #folder:GetChildren() < 25 and waited < 10 do
		waited += task.wait(0.5)
	end

	local children = folder:GetChildren()
	local count = 0
	local seen = {}

	local function watch(item)
		local skip = children[2]
		if skip and (item == skip or item:IsDescendantOf(skip)) then
			return
		end
		local named = folder:FindFirstChild("\236\130\172\235\157\188\236\167\128\235\138\148 \237\140\140\237\138\184")
		if named and (item == named or item:IsDescendantOf(named)) then
			return
		end
		if item:IsA("BasePart") and not seen[item] then
			seen[item] = true
			count += 1
			item.Touched:Connect(function(hit)
				if not hit or not hit.Parent then
					return
				end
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
		if not block then
			return
		end
		watch(block)
		for _, part in ipairs(block:GetDescendants()) do
			watch(part)
		end
	end

	local numbers = { 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25 }
	for _, i in ipairs(numbers) do
		watchBlock(children[i])
	end
	print("All blocks watching", count, "parts")
end)

local function triggerInteractions(rootObj)
	if not rootObj then
		return
	end
	for _, desc in ipairs(rootObj:GetDescendants()) do
		if desc:IsA("ProximityPrompt") and type(fireproximityprompt) == "function" then
			pcall(fireproximityprompt, desc)
		elseif desc:IsA("ClickDetector") and type(fireclickdetector) == "function" then
			pcall(fireclickdetector, desc)
		end
	end
end

local function collectGudockTargets()
	local targets = {}
	local keywords = { "gudock", "button", "press", "trigger" }

	local mainGudock = workspace:FindFirstChild("Gudock")
	if mainGudock then
		if mainGudock:IsA("BasePart") then
			table.insert(targets, mainGudock)
		end
		triggerInteractions(mainGudock)
		for _, desc in ipairs(mainGudock:GetDescendants()) do
			if desc:IsA("BasePart") then
				table.insert(targets, desc)
			end
		end
	end

	for _, obj in ipairs(workspace:GetChildren()) do
		if obj ~= mainGudock then
			local lowerName = string.lower(obj.Name)
			local matched = false
			for _, kw in ipairs(keywords) do
				if string.find(lowerName, kw, 1, true) then
					matched = true
					break
				end
			end
			if matched then
				if obj:IsA("BasePart") then
					table.insert(targets, obj)
				end
				triggerInteractions(obj)
				for _, desc in ipairs(obj:GetDescendants()) do
					if desc:IsA("BasePart") then
						table.insert(targets, desc)
					end
				end
			end
		end
	end

	return targets
end

local function teleportRoot(cframe)
	local r = getRoot()
	if r then
		r.CFrame = cframe
	end
end

local pressingBurst = false
local function newScript()
	if pressingBurst then
		return
	end
	pressingBurst = true

	local root = getRoot()
	local previousCFrame = root and root.CFrame
	local mainGudock = workspace:FindFirstChild("Gudock")
	local targets = collectGudockTargets()

	if PRESS_TELEPORT_ON_BURST and mainGudock and root then
		local targetCFrame = mainGudock:IsA("BasePart") and mainGudock.CFrame
			or (mainGudock:FindFirstChildWhichIsA("BasePart", true) and mainGudock:FindFirstChildWhichIsA("BasePart", true).CFrame)
		if targetCFrame then
			root.CFrame = targetCFrame + Vector3.new(0, 3, 0)
		end
	end

	touchTargets(targets, PRESS_BURST_COUNT, PRESS_INTER_BURST_DELAY)

	if PRESS_TELEPORT_ON_BURST and previousCFrame and root then
		task.wait(0.05)
		root.CFrame = previousCFrame
	end

	pressingBurst = false
end

local newButton = makeButton("Press button (ULTRA)", 112, theme.blue)
newButton.MouseButton1Click:Connect(newScript)
table.insert(page2, newButton)

local noclipButton = makeButton("Noclip: OFF", 240, theme.cyan)
noclipButton.MouseButton1Click:Connect(function()
	if noclip then
		stopNoclip()
		noclipButton.Text = "Noclip: OFF"
		noclipButton.BackgroundColor3 = theme.cyan
	else
		startNoclip()
		noclipButton.Text = "Noclip: ON"
		noclipButton.BackgroundColor3 = theme.green
	end
end)
table.insert(page2, noclipButton)

local invisButton = makeButton("Invisibility (Clone Swap): OFF", 304, theme.purple)
invisButton.MouseButton1Click:Connect(function()
	if invisActive then
		disableInvisibility()
		invisButton.Text = "Invisibility (Clone Swap): OFF"
		invisButton.BackgroundColor3 = theme.purple
	else
		enableInvisibility()
		invisButton.Text = "Invisibility (Clone Swap): ON"
		invisButton.BackgroundColor3 = theme.green
	end
end)
table.insert(page2, invisButton)

local page3Button = makeButton("Teleport to troll part (green)", 48, theme.green)
page3Button.Size = UDim2.new(0.5, -18, 0, 42)
page3Button.Position = UDim2.new(0, 15, 0, 48)
page3Button.TextSize = 13
page3Button.MouseButton1Click:Connect(function()
	teleportRoot(CFrame.new(-72, 147, -73))
end)
table.insert(page3, page3Button)

local page3Button2 = makeButton("Teleport to troll part (blue)", 48, theme.blue)
page3Button2.Size = UDim2.new(0.5, -18, 0, 42)
page3Button2.Position = UDim2.new(0.5, 3, 0, 48)
page3Button2.TextSize = 13
page3Button2.MouseButton1Click:Connect(function()
	teleportRoot(CFrame.new(-73, 248, -1))
end)
table.insert(page3, page3Button2)

local page3Button3 = makeButton("Teleport to end", 96, theme.light, theme.bg)
page3Button3.Size = UDim2.new(0.5, -18, 0, 42)
page3Button3.Position = UDim2.new(0, 15, 0, 96)
page3Button3.TextSize = 13
page3Button3.MouseButton1Click:Connect(function()
	teleportRoot(CFrame.new(283, 347, -33))
end)
table.insert(page3, page3Button3)

local page3Button4 = makeButton("Teleport to spawn", 96, theme.gold, theme.bg)
page3Button4.Size = UDim2.new(0.5, -18, 0, 42)
page3Button4.Position = UDim2.new(0.5, 3, 0, 96)
page3Button4.TextSize = 13
page3Button4.MouseButton1Click:Connect(function()
	teleportRoot(CFrame.new(-5, 3, -5))
end)
table.insert(page3, page3Button4)

-- Teleport player list (Page 3)
local playerListHeader = make("TextLabel", {
	Size = UDim2.new(1, -108, 0, 28),
	Position = UDim2.fromOffset(15, 146),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = theme.mutedText,
	Text = "TELEPORT TO PLAYER",
}, frame)
table.insert(page3, playerListHeader)

local refreshPlayersButton = make("TextButton", {
	Size = UDim2.fromOffset(74, 28),
	Position = UDim2.new(1, -89, 0, 146),
	BackgroundColor3 = theme.surface,
	BorderSizePixel = 0,
	Font = Enum.Font.GothamMedium,
	TextSize = 12,
	TextColor3 = theme.text,
	Text = "Refresh",
}, frame)
corner(refreshPlayersButton, 8)
table.insert(page3, refreshPlayersButton)

local playerListFrame = make("ScrollingFrame", {
	Size = UDim2.new(1, -30, 0, 288),
	Position = UDim2.fromOffset(15, 180),
	BackgroundColor3 = theme.surface,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	ScrollBarImageColor3 = theme.border,
	CanvasSize = UDim2.fromOffset(0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, frame)
corner(playerListFrame, 10)
make("UIStroke", {
	Thickness = 1,
	Color = theme.border,
	Transparency = 0.55,
}, playerListFrame)

make("UIListLayout", {
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.Name,
}, playerListFrame)
make("UIPadding", {
	PaddingTop = UDim.new(0, 8),
	PaddingBottom = UDim.new(0, 8),
	PaddingLeft = UDim.new(0, 8),
	PaddingRight = UDim.new(0, 8),
}, playerListFrame)
table.insert(page3, playerListFrame)

local function teleportToPlayer(targetPlayer)
	if not targetPlayer or targetPlayer == localPlayer then
		return
	end
	local myRoot = getRoot()
	local targetChar = targetPlayer.Character
	local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
	if myRoot and targetRoot then
		myRoot.CFrame = targetRoot.CFrame + Vector3.new(0, 3, 0)
	end
end

local function rebuildPlayerList()
	for _, child in ipairs(playerListFrame:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	local others = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= localPlayer then
			table.insert(others, plr)
		end
	end
	table.sort(others, function(a, b)
		return string.lower(a.Name) < string.lower(b.Name)
	end)

	for _, plr in ipairs(others) do
		local entry = make("TextButton", {
			Size = UDim2.new(1, 0, 0, 36),
			BackgroundColor3 = theme.bg,
			AutoButtonColor = false,
			BorderSizePixel = 0,
			Font = Enum.Font.GothamMedium,
			TextSize = 13,
			TextColor3 = theme.text,
			Text = plr.DisplayName .. " (@" .. plr.Name .. ")",
		}, playerListFrame)
		corner(entry, 8)
		make("UIStroke", {
			Thickness = 1,
			Color = theme.border,
			Transparency = 0.6,
		}, entry)

		entry.MouseButton1Click:Connect(function()
			teleportToPlayer(plr)
		end)
	end
end

refreshPlayersButton.MouseButton1Click:Connect(rebuildPlayerList)
Players.PlayerAdded:Connect(rebuildPlayerList)
Players.PlayerRemoving:Connect(rebuildPlayerList)
rebuildPlayerList()

-- Bind once and gate with plainOn instead of stacking Touched connections inside a loop
local plainOn = false
local plainButton = makeButton("Automatic press button: OFF", 240, theme.red)
table.insert(page1, plainButton)

task.spawn(function()
	local folder = workspace:WaitForChild("TrollPart1", 10)
	local part = safeChild(folder, 3)
	if part and part:IsA("BasePart") then
		part.Touched:Connect(function(hit)
			if not plainOn or not hit or not hit.Parent then
				return
			end
			if hit.Parent:FindFirstChild("Humanoid") then
				touchTargets(collectGudockTargets(), 8, 0.01)
			end
		end)
	end
end)

plainButton.MouseButton1Click:Connect(function()
	plainOn = not plainOn
	plainButton.Text = plainOn and "Automatic press button: ON" or "Automatic press button: OFF"
	plainButton.BackgroundColor3 = plainOn and theme.green or theme.red
end)

local function page2NewScript()
	touchTargets(collectGudockTargets(), 6, 0.01)
end

local page2NewButton = makeButton("Loop press button", 176, theme.gold, theme.bg)
local page2Loop = nil
page2NewButton.MouseButton1Click:Connect(function()
	if page2Loop then
		task.cancel(page2Loop)
		page2Loop = nil
		page2NewButton.Text = "Loop press button"
	else
		page2NewButton.Text = "Stop loop"
		page2Loop = task.spawn(function()
			while true do
				page2NewScript()
				task.wait(PRESS_LOOP_DELAY)
			end
		end)
	end
end)
table.insert(page2, page2NewButton)

showPage()
