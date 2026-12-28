if getgenv().MyHubLoaded then
	return
end
getgenv().MyHubLoaded = true

local ok, UI = pcall(function()
	return loadstring(game:HttpGet("https://raw.githubusercontent.com/KerrHub/Kerrhub_Library.lua/refs/heads/main/KerrHub/Kerrhub_Library.lua"))()
end)
if not ok or type(UI) ~= "table" then
	warn("[KerrhubUI] Failed to load library:", UI)
	getgenv().MyHubLoaded = nil
	return
end

local Win = UI:CreateWindow({
	Title = "MY HUB",
	Name = "MyHubUI",
	Theme = "Noctra",
	Author = "v1.0.0",
	IconsUrl = "https://raw.githubusercontent.com/KerrHub/Kerrhub_Library.lua/refs/heads/main/KerrhubIcons.lua"
})

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

-- Config paths (executor filesystem)
local CONFIG_FOLDER = "KerrHub/MyHubUI"
local CONFIG_FILE = CONFIG_FOLDER .. "/config.json"

local Defaults = {
	AutoFarm = false,
	WalkSpeed = 16,
	JumpPower = 50,
	InfiniteJump = false,
	ToggleKey = "RightShift",
	EspEnabled = false,
	EspShowNames = true,
	EspShowDistance = true,
	EspColor = { 0, 255, 170 }
}

local State = {
	AutoFarm = Defaults.AutoFarm,
	WalkSpeed = Defaults.WalkSpeed,
	JumpPower = Defaults.JumpPower,
	InfiniteJump = Defaults.InfiniteJump,
	ToggleKey = Defaults.ToggleKey,
	EspEnabled = Defaults.EspEnabled,
	EspShowNames = Defaults.EspShowNames,
	EspShowDistance = Defaults.EspShowDistance,
	EspColor = { Defaults.EspColor[1], Defaults.EspColor[2], Defaults.EspColor[3] }
}

local function getEspColor3()
	return Color3.fromRGB(State.EspColor[1], State.EspColor[2], State.EspColor[3])
end

local function setEspColorFromColor3(col)
	if typeof(col) ~= "Color3" then return end
	State.EspColor = {
		math.clamp(math.round(col.R * 255), 0, 255),
		math.clamp(math.round(col.G * 255), 0, 255),
		math.clamp(math.round(col.B * 255), 0, 255)
	}
end

-- Helper to safely call library methods if a version differs
local function safeCall(obj, method, ...)
	local fn = obj and obj[method]
	if type(fn) == "function" then
		return pcall(fn, obj, ...)
	end
	return false, "Missing method: " .. tostring(method)
end

local function notify(title, content)
	if type(UI.Notify) == "function" then
		pcall(UI.Notify, UI, { Title = title, Content = content, Duration = 3 })
	elseif type(Win.Notify) == "function" then
		pcall(Win.Notify, Win, { Title = title, Content = content, Duration = 3 })
	else
		print(string.format("[%s] %s", title, content))
	end
end

-- Filesystem capability checks
local hasFs = (type(isfolder) == "function")
	and (type(makefolder) == "function")
	and (type(isfile) == "function")
	and (type(readfile) == "function")
	and (type(writefile) == "function")

local function ensureConfigFolder()
	if not hasFs then return false end
	local parts = string.split(CONFIG_FOLDER, "/")
	local current = ""
	for _, part in ipairs(parts) do
		current = current == "" and part or (current .. "/" .. part)
		if not isfolder(current) then
			pcall(makefolder, current)
		end
	end
	return isfolder(CONFIG_FOLDER)
end

local function sanitizeState(raw)
	if type(raw) ~= "table" then return end
	if type(raw.AutoFarm) == "boolean" then State.AutoFarm = raw.AutoFarm end
	if type(raw.WalkSpeed) == "number" then State.WalkSpeed = math.clamp(raw.WalkSpeed, 16, 120) end
	if type(raw.JumpPower) == "number" then State.JumpPower = math.clamp(raw.JumpPower, 50, 200) end
	if type(raw.InfiniteJump) == "boolean" then State.InfiniteJump = raw.InfiniteJump end
	if type(raw.ToggleKey) == "string" and Enum.KeyCode[raw.ToggleKey] then
		State.ToggleKey = raw.ToggleKey
	end
	if type(raw.EspEnabled) == "boolean" then State.EspEnabled = raw.EspEnabled end
	if type(raw.EspShowNames) == "boolean" then State.EspShowNames = raw.EspShowNames end
	if type(raw.EspShowDistance) == "boolean" then State.EspShowDistance = raw.EspShowDistance end
	if type(raw.EspColor) == "table" and #raw.EspColor >= 3 then
		State.EspColor = {
			math.clamp(tonumber(raw.EspColor[1]) or Defaults.EspColor[1], 0, 255),
			math.clamp(tonumber(raw.EspColor[2]) or Defaults.EspColor[2], 0, 255),
			math.clamp(tonumber(raw.EspColor[3]) or Defaults.EspColor[3], 0, 255)
		}
	end
end

local function saveConfig()
	if not hasFs then
		notify("Config", "Executor filesystem APIs unavailable.")
		return false
	end
	if not ensureConfigFolder() then
		notify("Config", "Failed to create config folder.")
		return false
	end

	local payload = {
		AutoFarm = State.AutoFarm,
		WalkSpeed = State.WalkSpeed,
		JumpPower = State.JumpPower,
		InfiniteJump = State.InfiniteJump,
		ToggleKey = State.ToggleKey,
		EspEnabled = State.EspEnabled,
		EspShowNames = State.EspShowNames,
		EspShowDistance = State.EspShowDistance,
		EspColor = State.EspColor
	}

	local okEncode, encoded = pcall(function()
		return HttpService:JSONEncode(payload)
	end)
	if not okEncode then
		notify("Config", "Failed to encode JSON.")
		return false
	end

	local okWrite, err = pcall(writefile, CONFIG_FILE, encoded)
	if not okWrite then
		notify("Config", "Save failed: " .. tostring(err))
		return false
	end

	notify("Config", "Saved to " .. CONFIG_FILE)
	return true
end

local function loadConfig(silent)
	if not hasFs then
		if not silent then notify("Config", "Executor filesystem APIs unavailable.") end
		return false
	end
	if not isfile(CONFIG_FILE) then
		if not silent then notify("Config", "No saved config found.") end
		return false
	end

	local okRead, rawText = pcall(readfile, CONFIG_FILE)
	if not okRead or type(rawText) ~= "string" then
		if not silent then notify("Config", "Failed to read config file.") end
		return false
	end

	local okDecode, decoded = pcall(function()
		return HttpService:JSONDecode(rawText)
	end)
	if not okDecode or type(decoded) ~= "table" then
		if not silent then notify("Config", "Invalid JSON in config file.") end
		return false
	end

	sanitizeState(decoded)
	if not silent then
		notify("Config", "Loaded from " .. CONFIG_FILE)
	end
	return true
end

local function resetConfig()
	State.AutoFarm = Defaults.AutoFarm
	State.WalkSpeed = Defaults.WalkSpeed
	State.JumpPower = Defaults.JumpPower
	State.InfiniteJump = Defaults.InfiniteJump
	State.ToggleKey = Defaults.ToggleKey
	State.EspEnabled = Defaults.EspEnabled
	State.EspShowNames = Defaults.EspShowNames
	State.EspShowDistance = Defaults.EspShowDistance
	State.EspColor = { Defaults.EspColor[1], Defaults.EspColor[2], Defaults.EspColor[3] }
	notify("Config", "State reset to defaults.")
end

-- Load saved config before building UI so initial values match
local configLoaded = loadConfig(true)

-- Character stat helper
local function applyCharacterStats(char)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	hum.WalkSpeed = State.WalkSpeed
	hum.UseJumpPower = true
	hum.JumpPower = State.JumpPower
end

if LocalPlayer.Character then
	applyCharacterStats(LocalPlayer.Character)
end
LocalPlayer.CharacterAdded:Connect(function(char)
	task.wait(0.1)
	applyCharacterStats(char)
end)

-- ESP Module (Highlight + BillboardGui)
local EspEntries = {}
local espFolder = Instance.new("Folder")
espFolder.Name = "KerrHub_ESP"
espFolder.Parent = game:GetService("CoreGui")

local function clearPlayerEsp(player)
	local entry = EspEntries[player]
	if not entry then return end
	if entry.Highlight then entry.Highlight:Destroy() end
	if entry.Billboard then entry.Billboard:Destroy() end
	EspEntries[player] = nil
end

local function attachPlayerEsp(player, character)
	if player == LocalPlayer or not character then return end
	clearPlayerEsp(player)

	local head = character:FindFirstChild("Head") or character:WaitForChild("Head", 5)
	if not head then return end

	local highlight = Instance.new("Highlight")
	highlight.Name = "ESP_Highlight"
	highlight.Adornee = character
	highlight.FillTransparency = 0.65
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = espFolder

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "ESP_Tag"
	billboard.Adornee = head
	billboard.Size = UDim2.new(0, 180, 0, 36)
	billboard.StudsOffset = Vector3.new(0, 2.2, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = espFolder

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.TextScaled = false
	label.TextSize = 13
	label.Font = Enum.Font.GothamBold
	label.TextStrokeTransparency = 0.25
	label.Parent = billboard

	EspEntries[player] = {
		Highlight = highlight,
		Billboard = billboard,
		Label = label
	}
end

local function hookPlayerEsp(player)
	if player == LocalPlayer then return end
	if player.Character then
		task.spawn(attachPlayerEsp, player, player.Character)
	end
	player.CharacterAdded:Connect(function(char)
		task.wait(0.15)
		attachPlayerEsp, player, char)
	end)
end

for _, plr in ipairs(Players:GetPlayers()) do
	hookPlayerEsp(plr)
end
Players.PlayerAdded:Connect(hookPlayerEsp)
Players.PlayerRemoving:Connect(clearPlayerEsp)

local function syncEspVisuals()
	local col = getEspColor3()
	local localRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")

	for player, entry in pairs(EspEntries) do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local active = State.EspEnabled and char ~= nil and root ~= nil

		if entry.Highlight then
			entry.Highlight.Enabled = active
			entry.Highlight.FillColor = col
			entry.Highlight.OutlineColor = col
		end

		if entry.Billboard then
			entry.Billboard.Enabled = active and (State.EspShowNames or State.EspShowDistance)
		end

		if active and entry.Label then
			local parts = {}
			if State.EspShowNames then
				table.insert(parts, player.DisplayName)
			end
			if State.EspShowDistance and localRoot then
				local dist = math.floor((root.Position - localRoot.Position).Magnitude)
				table.insert(parts, tostring(dist) .. "m")
			end
			entry.Label.Text = table.concat(parts, " | ")
			entry.Label.TextColor3 = col
		end
	end
end

-- UI toggle keybind handling
local uiVisible = true
local function setUiVisible(visible)
	uiVisible = visible
	for _, method in ipairs({ "SetVisible", "Toggle", "SetOpen" }) do
		if type(Win[method]) == "function" then
			pcall(Win[method], Win, visible)
			return
		end
	end
	if type(Win.Root) == "table" and Win.Root.Enabled ~= nil then
		Win.Root.Enabled = visible
	elseif typeof(Win.Instance) == "Instance" and Win.Instance:IsA("ScreenGui") then
		Win.Instance.Enabled = visible
	end
end

local listeningForKey = false
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end

	if listeningForKey then
		listeningForKey = false
		State.ToggleKey = input.KeyCode.Name
		notify("Keybind", "Toggle key set to " .. State.ToggleKey)
		return
	end

	if gameProcessed then return end
	local boundKey = Enum.KeyCode[State.ToggleKey]
	if boundKey and input.KeyCode == boundKey then
		setUiVisible(not uiVisible)
	end
end)

-- Create tabs
local function createTab(name, icon)
	for _, method in ipairs({ "AddTab", "CreateTab", "Tab" }) do
		local okTab, tab = safeCall(Win, method, { Name = name, Icon = icon })
		if okTab and tab then return tab end
		okTab, tab = safeCall(Win, method, name)
		if okTab and tab then return tab end
	end
	return nil
end

local MainTab = createTab("Main", "home")
local VisualsTab = createTab("Visuals", "eye")
local PlayerTab = createTab("Player", "user")
local SettingsTab = createTab("Settings", "settings")

-- Main Tab
if MainTab then
	local _, FarmSection = safeCall(MainTab, "AddSection", "Automation")
	local target = FarmSection or MainTab

	safeCall(target, "AddToggle", {
		Name = "Auto Farm",
		Default = State.AutoFarm,
		Callback = function(v)
			State.AutoFarm = v
			notify("Auto Farm", v and "Enabled" or "Disabled")
		end
	})

	safeCall(target, "AddButton", {
		Name = "Run Once",
		Callback = function()
			notify("MY HUB", "Executed placeholder action.")
		end
	})
end

-- Visuals Tab (ESP + Colour Picker)
if VisualsTab then
	local _, EspSection = safeCall(VisualsTab, "AddSection", "ESP")
	local target = EspSection or VisualsTab

	safeCall(target, "AddToggle", {
		Name = "Player ESP",
		Default = State.EspEnabled,
		Callback = function(v)
			State.EspEnabled = v
			syncEspVisuals()
		end
	})

	safeCall(target, "AddToggle", {
		Name = "Show Names",
		Default = State.EspShowNames,
		Callback = function(v)
			State.EspShowNames = v
			syncEspVisuals()
		end
	})

	safeCall(target, "AddToggle", {
		Name = "Show Distance",
		Default = State.EspShowDistance,
		Callback = function(v)
			State.EspShowDistance = v
			syncEspVisuals()
		end
	})

	local addedPicker = false
	for _, method in ipairs({ "AddColorPicker", "AddColourPicker", "ColorPicker" }) do
		local okPicker = safeCall(target, method, {
			Name = "ESP Colour",
			Default = getEspColor3(),
			Callback = function(col)
				setEspColorFromColor3(col)
				syncEspVisuals()
			end
		})
		if okPicker then
			addedPicker = true
			break
		end
	end

	-- Fallback RGB sliders if library build has no color picker control
	if not addedPicker then
		for _, channel in ipairs({
			{ idx = 1, name = "ESP Colour R" },
			{ idx = 2, name = "ESP Colour G" },
			{ idx = 3, name = "ESP Colour B" }
		}) do
			safeCall(target, "AddSlider", {
				Name = channel.name,
				Min = 0,
				Max = 255,
				Default = State.EspColor[channel.idx],
				Callback = function(v)
					State.EspColor[channel.idx] = math.clamp(math.round(v), 0, 255)
					syncEspVisuals()
				end
			})
		end
	end
end

-- Player Tab
if PlayerTab then
	local _, MoveSection = safeCall(PlayerTab, "AddSection", "Movement")
	local target = MoveSection or PlayerTab

	safeCall(target, "AddSlider", {
		Name = "WalkSpeed",
		Min = 16,
		Max = 120,
		Default = State.WalkSpeed,
		Callback = function(v)
			State.WalkSpeed = v
			applyCharacterStats(LocalPlayer.Character)
		end
	})

	safeCall(target, "AddSlider", {
		Name = "JumpPower",
		Min = 50,
		Max = 200,
		Default = State.JumpPower,
		Callback = function(v)
			State.JumpPower = v
			applyCharacterStats(LocalPlayer.Character)
		end
	})

	safeCall(target, "AddToggle", {
		Name = "Infinite Jump",
		Default = State.InfiniteJump,
		Callback = function(v)
			State.InfiniteJump = v
		end
	})
end

-- Settings Tab
if SettingsTab then
	local _, KeySection = safeCall(SettingsTab, "AddSection", "Keybinds")
	local keyTarget = KeySection or SettingsTab

	local addedKeybind = safeCall(keyTarget, "AddKeybind", {
		Name = "Toggle UI Key",
		Default = Enum.KeyCode[State.ToggleKey] or Enum.KeyCode.RightShift,
		Callback = function(key)
			if typeof(key) == "EnumItem" then
				State.ToggleKey = key.Name
			elseif type(key) == "string" and Enum.KeyCode[key] then
				State.ToggleKey = key
			end
		end
	})

	if not addedKeybind then
		safeCall(keyTarget, "AddButton", {
			Name = "Set Toggle Key (Current: " .. State.ToggleKey .. ")",
			Callback = function()
				listeningForKey = true
				notify("Keybind", "Press any key to bind UI toggle...")
			end
		})
	end

	local _, ConfigSection = safeCall(SettingsTab, "AddSection", "Config")
	local cfgTarget = ConfigSection or SettingsTab

	safeCall(cfgTarget, "AddButton", {
		Name = "Save Config",
		Callback = function()
			saveConfig()
		end
	})

	safeCall(cfgTarget, "AddButton", {
		Name = "Load Config",
		Callback = function()
			if loadConfig(false) then
				applyCharacterStats(LocalPlayer.Character)
				syncEspVisuals()
			end
		end
	})

	safeCall(cfgTarget, "AddButton", {
		Name = "Reset Defaults",
		Callback = function()
			resetConfig()
			applyCharacterStats(LocalPlayer.Character)
			syncEspVisuals()
		end
	})

	safeCall(cfgTarget, "AddButton", {
		Name = "Reset Character",
		Callback = function()
			local char = LocalPlayer.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hum then hum.Health = 0 end
		end
	})
end

if configLoaded then
	notify("Config", "Auto-loaded " .. CONFIG_FILE)
end

-- ESP distance/visibility update loop
RunService.RenderStepped:Connect(function()
	if State.EspEnabled then
		syncEspVisuals()
	end
end)

-- Single-loop example for toggles
task.spawn(function()
	while task.wait(0.5) do
		if State.AutoFarm then
			-- Put your game-specific farm logic here
		end
	end
end)
