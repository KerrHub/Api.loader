--[[
	WARNING: Heads up! This script has not been verified by ScriptBlox. Use at your own risk!
]]
-- KERR HUB V 2.0 · MM2 (KerrhubUI)
-- By biyxznd
-- Discord: https://discord.gg/QxRKp9wNeE

-- RIGHT SHIFT = Open / Close Menu | END = Emergency Stop

if getgenv and getgenv().KerrHubUnload then
	pcall(getgenv().KerrHubUnload)
end

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local Lighting = game:GetService("Lighting")
local TeleportService = game:GetService("TeleportService")
local CollectionService = game:GetService("CollectionService")
local TextChatService = game:GetService("TextChatService")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera
local DISCORD_INVITE = "https://discord.gg/QxRKp9wNeE"

local Config = {
	RoleReveals = true,
	GunDropAlert = true,

	AutoFarmEnabled = false,
	AutoFarmSpeed = 23,

	Aimbot = false,
	AutoShoot = false,
	SilentAim = true,
	AimPrediction = true,
	PingComp = false,
	ProjectileSpeed = 185,
	AimTargetPart = "Head",
	FOVRadius = 180,
	ShowFOV = false,
	GrabGunAuto = false,
	GunGrabDist = 300,

	KillAll1s = false,
	KillAura = false,
	KillMode = "Legit",
	KnifeSilentAim = true,
	AutoSilentKnife = false,
	AuraRange = 18,
	ShowAuraRing = false,
	ProximityKnife = true,
	KnifeProxDist = 20,

	FollowMurderer = false,
	FollowDist = 18,

	HighlightIESP = false,
	NameESP = true,
	BoxESP = true,
	HealthBarESP = true,
	TracerESP = false,
	GunDropESP = true,
	ESPAlerts = true,
	ESPDistanceMax = 650,
	CoinESP = true,
	FreeXRay = false,
	RoundHUD = true,

	EmoteAutoStop = true,

	FakeDead = false,
	Spinbot = false,
	SpinSpeed = 28,
	SpeedEnabled = false,
	SpeedValue = 24,
	JumpEnabled = false,
	JumpValue = 50,
	InfiniteJump = false,
	FlyEnabled = false,
	FlySpeed = 48,
	WallHop = false,
	WallHopBoost = 52,
	Noclip = false,

	AntiFling = true,
	Fullbright = false,
	NoFog = false,
	DisableParticles = false,
	AntiAFK = true
}

local DefaultConfig = {}
for k, v in pairs(Config) do
	DefaultConfig[k] = v
end

local CONFIG_FOLDER = "KerrHub"
local CONFIG_FILE = CONFIG_FOLDER .. "/mm2_config_v2.json"

local function LoadSavedConfig()
	if isfile and isfile(CONFIG_FILE) then
		local ok, data = pcall(function()
			return HttpService:JSONDecode(readfile(CONFIG_FILE))
		end)
		if ok and type(data) == "table" then
			for k, v in pairs(data) do
				if Config[k] ~= nil then
					if typeof(v) == "EnumItem" then
						Config[k] = v.Name
					else
						Config[k] = v
					end
				end
			end
			if Config.HighlightIESP == nil then
				if data.HighlightI ~= nil then
					Config.HighlightIESP = data.HighlightI and true or false
				elseif data.PlayerESP ~= nil then
					Config.HighlightIESP = data.PlayerESP and true or false
				elseif data.HighlightMurderer ~= nil or data.HighlightSheriff ~= nil or data.HighlightInnocent ~= nil then
					Config.HighlightIESP = (data.HighlightMurderer or data.HighlightSheriff or data.HighlightInnocent) and true or false
				end
			end
			return true
		end
	end
	return false
end

local saveDebounce = false
local function AutoSaveConfig()
	if not writefile then return end
	if saveDebounce then return end
	saveDebounce = true
	task.delay(0.25, function()
		saveDebounce = false
		pcall(function()
			if makefolder and not isfolder(CONFIG_FOLDER) then
				makefolder(CONFIG_FOLDER)
			end
			local payload = {}
			for k, v in pairs(Config) do
				if typeof(v) == "EnumItem" then
					payload[k] = v.Name
				else
					payload[k] = v
				end
			end
			writefile(CONFIG_FILE, HttpService:JSONEncode(payload))
		end)
	end)
end

LoadSavedConfig()

local Colors = {
	PurpleAccent = Color3.fromRGB(211, 164, 232),
	AccentYellow = Color3.fromRGB(251, 191, 36)
}

local espFolder = CoreGui:FindFirstChild("KerrHub_MM2_ESP") or (LocalPlayer:FindFirstChild("PlayerGui") and LocalPlayer.PlayerGui:FindFirstChild("KerrHub_MM2_ESP"))
if not espFolder then
	espFolder = Instance.new("Folder")
	espFolder.Name = "KerrHub_MM2_ESP"
	pcall(function() espFolder.Parent = CoreGui end)
	if not espFolder.Parent and LocalPlayer:FindFirstChild("PlayerGui") then
		espFolder.Parent = LocalPlayer.PlayerGui
	end
end

local activeConnections = {}
local trackedCoinESP = {}
local savedXRayTransparencies = {}
local isKillAllRunning = false
local isTeleportingServer = false
local lastWallHopTick = 0
local lastGunDropAlerted = nil
local scriptActive = true

-- ESP STATE VARIABLES
local Murder, Sheriff, Hero = nil, nil, nil
local roles = {}
local KnownMurderer = nil
local ESPDrawings = {}

-- EMOTES ENGINE STATE
local EMOTES = {
	{ name = "Take the L", id = "74430100028293" },
	{ name = "Gamgam Style", id = "129764254213842" },
	{ name = "Fly", id = "77529400769588" },
	{ name = "Zombie Walk", id = "81931167118728" },
	{ name = "Jamal Brasil", id = "83796130837213" },
	{ name = "Headless Korblox", id = "84323682148776" },
	{ name = "Insane Bug", id = "86036950557685" },
	{ name = "Kick", id = "92249489340640" },
	{ name = "Mini Box", id = "113994067684875" },
}

local emoteAutoStop = Config.EmoteAutoStop
local emoteMoveConn = nil
local emoteStateConn = nil
local currentEmoteTrack = nil

local function stopCurrentEmote()
	if emoteMoveConn then
		pcall(function() emoteMoveConn:Disconnect() end)
		emoteMoveConn = nil
	end
	if emoteStateConn then
		pcall(function() emoteStateConn:Disconnect() end)
		emoteStateConn = nil
	end
	if currentEmoteTrack then
		pcall(function() currentEmoteTrack:Stop(0.1) end)
		pcall(function() currentEmoteTrack:Destroy() end)
		currentEmoteTrack = nil
	end
end

local function bindEmoteAutoStop(hum)
	if emoteMoveConn then
		pcall(function() emoteMoveConn:Disconnect() end)
		emoteMoveConn = nil
	end
	if emoteStateConn then
		pcall(function() emoteStateConn:Disconnect() end)
		emoteStateConn = nil
	end
	if not hum or not emoteAutoStop then return end

	emoteMoveConn = hum:GetPropertyChangedSignal("MoveDirection"):Connect(function()
		if emoteAutoStop and currentEmoteTrack and hum.MoveDirection.Magnitude > 0.05 then
			stopCurrentEmote()
		end
	end)

	emoteStateConn = hum.StateChanged:Connect(function(_, newState)
		if emoteAutoStop and currentEmoteTrack and (
			newState == Enum.HumanoidStateType.Jumping
			or newState == Enum.HumanoidStateType.Freefall
		) then
			stopCurrentEmote()
		end
	end)
end

-- MOBILE + PC FLY ENGINE
local flyBodyPos = nil
local flyBodyGyro = nil

local function stopFlyPhysics()
	if flyBodyPos then
		pcall(function() flyBodyPos:Destroy() end)
		flyBodyPos = nil
	end
	if flyBodyGyro then
		pcall(function() flyBodyGyro:Destroy() end)
		flyBodyGyro = nil
	end
	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Parent and hum.Health > 0 and hum.PlatformStand then
		pcall(function()
			hum.PlatformStand = false
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
	end
end

local function updateFlyPhysics(char, root, hum, dt)
	if not Config.FlyEnabled or not char or not root or not hum or hum.Health <= 0 then
		stopFlyPhysics()
		return
	end

	if not flyBodyPos or flyBodyPos.Parent ~= root then
		if flyBodyPos then pcall(function() flyBodyPos:Destroy() end) end
		local bp = Instance.new("BodyPosition")
		bp.Name = "KerrHubFlyPos"
		bp.MaxForce = Vector3.new(1e7, 1e7, 1e7)
		bp.P = 1e5
		bp.D = 250
		bp.Position = root.Position
		bp.Parent = root
		flyBodyPos = bp
	end

	if not flyBodyGyro or flyBodyGyro.Parent ~= root then
		if flyBodyGyro then pcall(function() flyBodyGyro:Destroy() end) end
		local bg = Instance.new("BodyGyro")
		bg.Name = "KerrHubFlyGyro"
		bg.MaxTorque = Vector3.new(1e7, 1e7, 1e7)
		bg.P = 1e5
		bg.D = 200
		bg.CFrame = root.CFrame
		bg.Parent = root
		flyBodyGyro = bg
	end

	local flySpd = math.clamp(tonumber(Config.FlySpeed) or 48, 16, 140)
	local moveDir = hum.MoveDirection
	local camCF = Camera and Camera.CFrame or root.CFrame

	local wishDir = Vector3.zero
	if moveDir.Magnitude > 0.05 then
		local forward = camCF.LookVector
		local right = camCF.RightVector
		local flatForward = Vector3.new(forward.X, 0, forward.Z)
		if flatForward.Magnitude > 0.01 then flatForward = flatForward.Unit end
		local flatRight = Vector3.new(right.X, 0, right.Z)
		if flatRight.Magnitude > 0.01 then flatRight = flatRight.Unit end

		local relMove = camCF:VectorToObjectSpace(moveDir)
		wishDir = (flatForward * (-relMove.Z)) + (flatRight * relMove.X)
		if wishDir.Magnitude > 0.05 then
			wishDir = wishDir.Unit
		end
	end

	local vertDir = 0
	if not UserInputService.KeyboardEnabled then
		if moveDir.Magnitude > 0.05 then
			vertDir = camCF.LookVector.Y * (-camCF:VectorToObjectSpace(moveDir).Z)
		end
		if hum.Jump then
			vertDir = vertDir + 0.75
		end
	else
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) then
			vertDir = vertDir + 0.75
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.C) then
			vertDir = vertDir - 0.75
		end
	end

	local stepDt = math.clamp(dt or 0.016, 0.001, 0.05)
	local moveVec = (wishDir * flySpd) + Vector3.new(0, vertDir * flySpd, 0)
	local nextPos = root.Position + (moveVec * stepDt)

	local flatLook = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
	if flatLook.Magnitude < 0.01 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end

	pcall(function()
		hum.PlatformStand = true
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		flyBodyPos.Position = nextPos
		local lookCF = CFrame.lookAt(nextPos, nextPos + flatLook)
		flyBodyGyro.CFrame = lookCF
		root.CFrame = lookCF
	end)
end

-- ISOLATED FLING ENGINE
local flingBusy = false
local flingSavedFallenHeight = nil

local function stopActiveFling()
	flingBusy = false
	local char = LocalPlayer and LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and (char:FindFirstChild("HumanoidRootPart") or (hum and hum.RootPart))
	if root then
		local bv = root:FindFirstChild("SkidFlingBV")
		if bv then pcall(function() bv:Destroy() end) end
	end
	if hum then
		pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
		if Workspace.CurrentCamera then
			pcall(function() Workspace.CurrentCamera.CameraSubject = hum end)
		end
	end
	if flingSavedFallenHeight ~= nil then
		pcall(function() Workspace.FallenPartsDestroyHeight = flingSavedFallenHeight end)
		flingSavedFallenHeight = nil
	end
end

local function safeDrawingNew(className)
	if not Drawing or not Drawing.new then return nil end
	local ok, obj = pcall(Drawing.new, className)
	return ok and obj or nil
end

local function safeRemoveDrawing(obj)
	if obj then
		pcall(function() obj:Remove() end)
	end
end

local function fireTouch(part1, part2)
	if firetouchinterest and part1 and part2 then
		local ft = firetouchinterest
		pcall(ft, part1, part2, true)
		pcall(ft, part1, part2, 0)
		pcall(ft, part1, part2, false)
		pcall(ft, part1, part2, 1)
	end
end

local function clearCoinESP()
	for k, bb in pairs(trackedCoinESP) do
		if bb then
			pcall(function() bb:Destroy() end)
		end
		trackedCoinESP[k] = nil
	end
end

local function setFreeXRayEnabled(enabled)
	if enabled then
		for _, obj in ipairs(Workspace:GetDescendants()) do
			if obj:IsA("BasePart") and not Players:GetPlayerFromCharacter(obj.Parent) and not Players:GetPlayerFromCharacter(obj.Parent and obj.Parent.Parent) then
				if obj.Name ~= "KerrHub_AuraRing" and savedXRayTransparencies[obj] == nil then
					if obj.Transparency < 0.75 then
						savedXRayTransparencies[obj] = obj.Transparency
						pcall(function() obj.LocalTransparencyModifier = 0.72 end)
					end
				end
			end
		end
	else
		for part, _ in pairs(savedXRayTransparencies) do
			if part and part.Parent then
				pcall(function() part.LocalTransparencyModifier = 0 end)
			end
		end
		savedXRayTransparencies = {}
	end
end

local function getRootPart(char)
	if not char then return nil end
	return char:FindFirstChild("HumanoidRootPart")
		or char:FindFirstChild("Torso")
		or char:FindFirstChild("UpperTorso")
		or char:FindFirstChildWhichIsA("BasePart")
end

local function getHumanoid(char)
	if not char then return nil end
	return char:FindFirstChildOfClass("Humanoid")
end

local function isPlayerAlive(p)
	if not p or not p.Character then return false end
	local hum = getHumanoid(p.Character)
	if not hum or hum.Health <= 0 then
		return false
	end
	local data = roles[p.Name]
	if data then
		return not data.Killed and not data.Dead
	end
	return true
end

local function getActiveMap()
	for _, c in ipairs(Workspace:GetChildren()) do
		if c:IsA("Model") and not string.find(string.lower(c.Name), "lobby") and not Players:GetPlayerFromCharacter(c) then
			if c:FindFirstChild("Spawns") or c:FindFirstChild("CoinAreas") or c:FindFirstChild("CoinContainer") or c:FindFirstChild("Base") then
				return c
			end
		end
	end
	return nil
end

local function getLobbyModel()
	for _, c in ipairs(Workspace:GetChildren()) do
		if c:IsA("Model") and string.find(string.lower(c.Name), "lobby") then
			return c
		end
	end
	return Workspace:FindFirstChild("SummerLobby") or Workspace:FindFirstChild("Lobby")
end

-- Forward UI & Action references
local isSyncingUI = false
local SyncUIWithConfig = function() end
local uiSetters = {}
local refreshPlayerDropdowns = function() end
local selectedTeleportPlayer = nil
local selectedFlingPlayer = nil

local SendNotification = function(title, text, duration)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = title or "Kerr Hub",
			Text = text or "",
			Duration = duration or 3
		})
	end)
end

-- ============================================================
-- AUTO FARM ENGINE (COIN TWEEN + BAG + ESCAPE)
-- ============================================================
local coinFails = {}
local coinSkips = {}
local autoFarmOn = false
local autoFarmTween = nil
local autoFarmTargetCoin = nil
local autoFarmMapObj = nil
local autoFarmLastMap = nil
local autoFarmSawCoins = false
local autoFarmTargetTime = 0
local farmClipWas, farmClipConn = {}, nil

local function findChildByNameAndClass(inst, name, class)
	if not inst then return nil end
	for _, c in ipairs(inst:GetChildren()) do
		if c.Name == name and (not class or c.ClassName == class) then
			return c
		end
	end
	return nil
end

local function coinSkip(coin)
	local t = coinSkips[coin]
	if not t then return false end
	if t < tick() then
		coinSkips[coin] = nil
		coinFails[coin] = nil
		return false
	end
	return true
end

local function coinFailed(coin)
	local n = (coinFails[coin] or 0) + 1
	coinFails[coin] = n
	if n >= 2 then
		coinSkips[coin] = tick() + 20
	end
end

local function resetAutoFarmCoinTracker()
	coinFails = {}
	coinSkips = {}
	autoFarmTargetCoin = nil
	autoFarmTargetTime = 0
end

local function resolveAutoFarmMap()
	for _, c in ipairs(Workspace:GetChildren()) do
		if c:IsA("Model") and not Players:GetPlayerFromCharacter(c) and (c:FindFirstChild("CoinAreas") or c:FindFirstChild("CoinContainer")) then
			return c
		end
	end
	return nil
end

local function isInLobbyNow()
	local mainGui = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui") and LocalPlayer.PlayerGui:FindFirstChild("MainGUI")
	local lobby = mainGui and mainGui:FindFirstChild("Lobby")
	if lobby and lobby:IsA("GuiObject") then
		return lobby.Visible
	end
	return getActiveMap() == nil
end

local function findNearestAutoFarmCoin()
	local root = getRootPart(LocalPlayer and LocalPlayer.Character)
	if not root or not autoFarmMapObj then return nil end
	local cc = findChildByNameAndClass(autoFarmMapObj, "CoinContainer")
	if not cc then return nil end
	local best, bestDist = nil, math.huge
	for _, c in ipairs(cc:GetChildren()) do
		if c:IsA("BasePart") and c.Name == "Coin_Server"
			and not c:GetAttribute("Collected")
			and not coinSkip(c) then
			local d = (root.Position - c.Position).Magnitude
			if d < bestDist then
				bestDist = d
				best = c
			end
		end
	end
	return best
end

local function getAutoFarmRoundTime()
	local p = Workspace:FindFirstChild("RoundTimerPart")
	return p and tonumber(p:GetAttribute("Time")) or 0
end

local function getCoinsInBag()
	local ok, result = pcall(function()
		local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
		local mainGui = pg and pg:FindFirstChild("MainGUI")
		if not mainGui then return 0 end
		local container
		if not isInLobbyNow() then
			container = mainGui.Game.CoinBags.Container
		else
			container = mainGui.Lobby.Dock.CoinBags.Container
		end
		if not container then return 0 end
		local bag
		for _, c in ipairs(container:GetChildren()) do
			if c:IsA("GuiObject") and c:FindFirstChild("CurrencyFrame") then
				if c.Visible then
					bag = c
					break
				elseif c.Name == "Coin" and not bag then
					bag = c
				end
			end
		end
		if not bag then return 0 end
		local full = bag:FindFirstChild("Full")
		if full and full.Visible then return 999 end
		local cf = bag:FindFirstChild("CurrencyFrame")
		cf = cf and cf:FindFirstChild("Icon")
		cf = cf and cf:FindFirstChild("Coins")
		local txt = cf and cf.Text
		if txt and (txt:lower():find("full") or txt:lower():find("max")) then
			return 999
		end
		return tonumber(txt) or 0
	end)
	return ok and result or 0
end

local function setAutoFarmClip(on)
	if on then
		if not farmClipConn then
			farmClipConn = RunService.Stepped:Connect(function()
				local ch = LocalPlayer and LocalPlayer.Character
				if not ch then return end
				for _, p in ipairs(ch:GetDescendants()) do
					if p:IsA("BasePart") and p.CanCollide then
						farmClipWas[p] = true
						p.CanCollide = false
					end
				end
			end)
		end
	else
		if farmClipConn then
			pcall(function() farmClipConn:Disconnect() end)
			farmClipConn = nil
		end
		for part in pairs(farmClipWas) do
			pcall(function()
				if part and part.Parent then
					part.CanCollide = true
				end
			end)
		end
		farmClipWas = {}
	end
end

local function setAutoFarmMovers(on)
	local char = LocalPlayer and LocalPlayer.Character
	if not char then return end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or getRootPart(char)
	if not torso then return end
	local gyro = torso:FindFirstChild("ODH Auto Farm BodyGyro")
	local vel = torso:FindFirstChild("ODH Auto Farm BodyVelocity")

	if on then
		if gyro or vel then return end
		local root = getRootPart(char)
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not root or not hum then return end

		local cf = root.CFrame
		local flat = CFrame.new(cf.X, cf.Y, cf.Z) * CFrame.Angles(math.pi / 2, 0, math.pi / 2)
		setAutoFarmClip(true)

		gyro = Instance.new("BodyGyro")
		gyro.Name = "ODH Auto Farm BodyGyro"
		gyro.Parent = torso
		gyro.P = 90000
		gyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
		gyro.CFrame = flat

		vel = Instance.new("BodyVelocity")
		vel.Name = "ODH Auto Farm BodyVelocity"
		vel.Parent = torso
		vel.Velocity = Vector3.zero
		vel.MaxForce = Vector3.new(9e9, 9e9, 9e9)

		root.CFrame = flat
		hum.PlatformStand = true
	else
		local hum = char:FindFirstChildOfClass("Humanoid")
		if gyro then pcall(function() gyro:Destroy() end) end
		if vel then pcall(function() vel:Destroy() end) end
		if hum then
			pcall(function() hum.PlatformStand = false end)
		end
		setAutoFarmClip(false)
	end
end

local function returnAutoFarmToSpawn()
	local map = autoFarmMapObj or getActiveMap()
	if not map then return end
	local spawns = map:FindFirstChild("Spawns")
	if not spawns then return end
	local spawnPart
	for _, c in ipairs(spawns:GetChildren()) do
		if c:IsA("BasePart") and (c.Name == "Spawn" or c.Name == "PlayerSpawn" or c.Name == "SpawnLocation") then
			spawnPart = c
			break
		end
	end
	if not spawnPart then return end
	local char = LocalPlayer and LocalPlayer.Character
	local root = getRootPart(char)
	if not root then return end
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		pcall(function()
			hum.PlatformStand = false
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
		end)
	end
	local cf = spawnPart.CFrame
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = CFrame.new(cf.X, cf.Y + spawnPart.Size.Y / 2 + 4, cf.Z)
end

local Actions = {}

local function cancelAutoFarm(syncToggle)
	autoFarmOn = false
	Config.AutoFarmEnabled = false
	autoFarmTargetCoin = nil
	if autoFarmTween then
		pcall(function() autoFarmTween:Cancel() end)
		autoFarmTween = nil
	end
	pcall(setAutoFarmMovers, false)
	local wasActive = false
	pcall(function()
		if LocalPlayer and LocalPlayer.Character and getRootPart(LocalPlayer.Character) then
			wasActive = (getActiveMap() ~= nil) and not isInLobbyNow()
			if wasActive then
				returnAutoFarmToSpawn()
			end
		end
	end)
	task.spawn(function()
		task.wait(0.35)
		if autoFarmTween then
			pcall(function() autoFarmTween:Cancel() end)
			autoFarmTween = nil
		end
		pcall(setAutoFarmMovers, false)
	end)
	if syncToggle and uiSetters.AutoFarmEnabled then
		uiSetters.AutoFarmEnabled(false)
	end
end

local function startAutoFarm()
	if autoFarmOn then return end
	autoFarmOn = true
	Config.AutoFarmEnabled = true
	stopFlyPhysics()
	autoFarmMapObj = resolveAutoFarmMap()

	task.spawn(function()
		while autoFarmOn and scriptActive do
			task.wait(0.1)
			pcall(function()
				if not autoFarmOn or not scriptActive then return end

				autoFarmMapObj = resolveAutoFarmMap()
				if autoFarmMapObj ~= autoFarmLastMap then
					autoFarmLastMap = autoFarmMapObj
					autoFarmSawCoins = false
					resetAutoFarmCoinTracker()
				end

				local char = LocalPlayer and LocalPlayer.Character
				local root = getRootPart(char)
				if getAutoFarmRoundTime() <= 0 then
					cancelAutoFarm(true)
					return
				end

				local bag = getCoinsInBag()
				local bagCap = (LocalPlayer and LocalPlayer:GetAttribute("Elite")) and 50 or 40
				if bag >= bagCap then
					cancelAutoFarm(true)
					if not flingBusy then
						Actions.FlingMurder()
					end
					return
				end

				local coin = findNearestAutoFarmCoin()
				if root and coin then
					autoFarmSawCoins = true
					if coin ~= autoFarmTargetCoin or (autoFarmTargetCoin and autoFarmTargetCoin:GetAttribute("Collected")) then
						autoFarmTargetCoin = coin
						autoFarmTargetTime = tick()
						if autoFarmTween then
							pcall(function() autoFarmTween:Cancel() end)
							autoFarmTween = nil
						end
						setAutoFarmMovers(true)
						local cf = coin.CFrame
						local speed = math.clamp(tonumber(Config.AutoFarmSpeed) or 23, 10, 60)
						local dur = (root.Position - coin.Position).Magnitude / speed
						dur = math.clamp(dur, 0.05, 3)
						root.AssemblyLinearVelocity = Vector3.zero
						autoFarmTween = TweenService:Create(
							root,
							TweenInfo.new(dur, Enum.EasingStyle.Linear),
							{
								CFrame = CFrame.new(cf.X, cf.Y - 3.5, cf.Z)
									* CFrame.Angles(math.pi / 2, 0, math.pi / 2)
							}
						)
						autoFarmTween:Play()
						root.AssemblyLinearVelocity = Vector3.zero
					else
						local d = (root.Position - coin.Position).Magnitude
						if d <= 6 and not coin:GetAttribute("Collected") then
							coin.CFrame = CFrame.new(root.Position
								+ Vector3.new(
									math.random(-80, 80) / 100,
									math.random(-50, 300) / 100,
									math.random(-80, 80) / 100
								))
						elseif d > 6 and (tick() - autoFarmTargetTime) > 4 then
							coinFailed(coin)
							autoFarmTargetCoin = nil
						end
					end
				elseif root and autoFarmSawCoins then
					cancelAutoFarm(true)
				end
			end)
		end
	end)
end

-- FAKE DEAD / LAY DOWN HELPER
local function setFakeDeadState(enabled)
	local char = LocalPlayer and LocalPlayer.Character
	local hum = getHumanoid(char)
	local root = getRootPart(char)
	if not char or not hum or not root then return end

	if enabled then
		pcall(function()
			hum.PlatformStand = true
			hum:ChangeState(Enum.HumanoidStateType.Physics)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			root.CFrame = CFrame.new(root.Position - Vector3.new(0, 1.5, 0)) * CFrame.Angles(math.rad(90), 0, 0)
		end)
	else
		pcall(function()
			hum.PlatformStand = false
			hum:ChangeState(Enum.HumanoidStateType.GettingUp)
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(root.Position + Vector3.new(0, 2.2, 0))
		end)
	end
end

-- WALL HOP ENGINE
local function findNearbyWallNormal(char, root)
	if not char or not root then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {char}
	if espFolder then table.insert(ignore, espFolder) end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true

	local origin = root.Position
	local look = root.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 0.05 then
		flatLook = Vector3.new(0, 0, -1)
	else
		flatLook = flatLook.Unit
	end
	local rightVec = Vector3.new(-flatLook.Z, 0, flatLook.X)

	local dirs = {
		flatLook, -flatLook, rightVec, -rightVec,
		(flatLook + rightVec).Unit, (flatLook - rightVec).Unit,
		(-flatLook + rightVec).Unit, (-flatLook - rightVec).Unit
	}

	local bestResult = nil
	local bestDist = 3.8

	for _, d in ipairs(dirs) do
		local hit = Workspace:Raycast(origin, d * 3.8, params)
		if hit and hit.Instance and hit.Instance:IsA("BasePart") and hit.Instance.CanCollide then
			local normal = hit.Normal
			if math.abs(normal.Y) < 0.68 and hit.Distance <= bestDist then
				local flatNormal = Vector3.new(normal.X, 0, normal.Z)
				if flatNormal.Magnitude > 0.01 then
					bestDist = hit.Distance
					bestResult = { normal = flatNormal.Unit, distance = hit.Distance }
				end
			end
		end
	end
	return bestResult
end

local function performWallHop()
	local now = tick()
	if now - lastWallHopTick < 0.14 then return false end

	local char = LocalPlayer.Character
	local root = getRootPart(char)
	local hum = getHumanoid(char)
	if not char or not root or not hum or hum.Health <= 0 then return false end

	local wallInfo = findNearbyWallNormal(char, root)
	if not wallInfo then return false end

	lastWallHopTick = now
	local hopBoost = math.clamp(tonumber(Config.WallHopBoost) or 52, 25, 110)
	local awayDir = wallInfo.normal
	local curVel = root.AssemblyLinearVelocity
	local newHoriz = Vector3.new(curVel.X, 0, curVel.Z) * 0.45 + (awayDir * (hopBoost * 0.65))
	local upVel = math.max(hopBoost, 42)

	pcall(function()
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
		root.AssemblyLinearVelocity = Vector3.new(newHoriz.X, upVel, newHoriz.Z)
		root.CFrame = CFrame.new(root.Position, root.Position + awayDir + Vector3.new(0, 0.25, 0))
	end)
	return true
end

local function hasRoleTool(container, roleKind)
	if not container then return false end
	for _, item in ipairs(container:GetChildren()) do
		if item:IsA("Tool") or item:IsA("Folder") then
			local lname = string.lower(item.Name)
			if roleKind == "Murderer" then
				if item.Name == "Knife" or string.find(lname, "knife", 1, true) or string.find(lname, "blade", 1, true) or item:FindFirstChild("KnifeScript") or item:FindFirstChild("KnifeLocal") then
					return true
				end
			elseif roleKind == "Sheriff" then
				if item.Name == "Gun" or string.find(lname, "gun", 1, true) or string.find(lname, "revolver", 1, true) or string.find(lname, "pistol", 1, true) or item:FindFirstChild("GunScript") or item:FindFirstChild("GunLocal") then
					return true
				end
			end
		end
	end
	return false
end

local function getKnifeTool(char)
	local bp = LocalPlayer and LocalPlayer:FindFirstChild("Backpack")
	local containers = {}
	if char then table.insert(containers, char) end
	if bp then table.insert(containers, bp) end

	for _, container in ipairs(containers) do
		for _, item in ipairs(container:GetChildren()) do
			if item:IsA("Tool") then
				local lname = string.lower(item.Name)
				if item.Name == "Knife" or string.find(lname, "knife", 1, true) or string.find(lname, "blade", 1, true) or item:FindFirstChild("KnifeScript") or item:FindFirstChild("KnifeLocal") then
					return item, container
				end
			end
		end
	end
	return nil, nil
end

local function getKnifeThrowRemote(knife)
	if not knife then return nil end
	local events = knife:FindFirstChild("Events")
	if events then
		local direct = events:FindFirstChild("KnifeThrown")
		if direct and (direct:IsA("RemoteEvent") or direct:IsA("RemoteFunction")) then return direct end
		for _, child in ipairs(events:GetDescendants()) do
			if child:IsA("RemoteEvent") or child:IsA("RemoteFunction") then
				local lname = string.lower(child.Name)
				if string.find(lname, "throw", 1, true) or string.find(lname, "knife", 1, true) then
					return child
				end
			end
		end
	end
	local directKnife = knife:FindFirstChild("KnifeThrown", true)
	if directKnife and (directKnife:IsA("RemoteEvent") or directKnife:IsA("RemoteFunction")) then return directKnife end
	for _, desc in ipairs(knife:GetDescendants()) do
		if (desc:IsA("RemoteEvent") or desc:IsA("RemoteFunction")) and string.find(string.lower(desc.Name), "throw", 1, true) then
			return desc
		end
	end
	return nil
end

local function getKnifeOriginPart(knife, root)
	if knife then
		for _, name in ipairs({"Handle", "Blade", "Part"}) do
			local found = knife:FindFirstChild(name)
			if found and found:IsA("BasePart") then return found end
		end
		local anyPart = knife:FindFirstChildWhichIsA("BasePart", true)
		if anyPart then return anyPart end
	end
	return root
end

local function fireKnifeThrowRemote(remote, originCF, targetPos)
	if not remote or not originCF or not targetPos then return false end
	local targetCF = CFrame.new(targetPos)
	local ok = false
	if remote:IsA("RemoteEvent") then
		ok = pcall(function() remote:FireServer(originCF, targetCF) end)
		if not ok then ok = pcall(function() remote:FireServer(originCF, targetPos) end) end
		if not ok then ok = pcall(function() remote:FireServer(targetCF) end) end
	elseif remote:IsA("RemoteFunction") then
		ok = pcall(function() remote:InvokeServer(originCF, targetCF) end)
		if not ok then ok = pcall(function() remote:InvokeServer(originCF, targetPos) end) end
	end
	return ok
end

local function executeKnifeStrikeOnTarget(knife, root, targetRoot)
	if not knife or not root or not targetRoot then return false end
	local fired = false
	local events = knife:FindFirstChild("Events")
	local handleTouched = events and events:FindFirstChild("HandleTouched")
	local knifeStabbed = events and events:FindFirstChild("KnifeStabbed")

	if handleTouched and handleTouched:IsA("RemoteEvent") then
		if pcall(function() handleTouched:FireServer(targetRoot) end) then fired = true end
		if knifeStabbed and knifeStabbed:IsA("RemoteEvent") then pcall(function() knifeStabbed:FireServer() end) end
	end

	local originPart = getKnifeOriginPart(knife, root)
	if originPart and originPart:IsA("BasePart") then
		fireTouch(originPart, targetRoot)
		for _, child in ipairs(targetRoot.Parent and targetRoot.Parent:GetChildren() or {}) do
			if child:IsA("BasePart") then fireTouch(originPart, child) end
		end
		fired = true
	end

	if knife.Parent == root.Parent then
		pcall(function() knife:Activate() end)
	end
	return fired
end

local function classifyRoleText(val)
	if type(val) ~= "string" or val == "" then return nil end
	local lrole = string.lower(val)
	if string.find(lrole, "murd", 1, true) then return "Murderer"
	elseif string.find(lrole, "sher", 1, true) or string.find(lrole, "hero", 1, true) then return "Sheriff" end
	return nil
end

local function getPlayerRole(p)
	if not p then return "Innocent" end
	if Murder and p.Name == Murder then return "Murderer" end
	if Sheriff and p.Name == Sheriff then return "Sheriff" end
	if Hero and p.Name == Hero then return "Sheriff" end

	local attrRole = classifyRoleText(p:GetAttribute("Role"))
		or classifyRoleText(p:GetAttribute("PlayerRole"))
		or (p.Character and (classifyRoleText(p.Character:GetAttribute("Role")) or classifyRoleText(p.Character:GetAttribute("PlayerRole"))))
	if attrRole then return attrRole end

	for _, attrName in ipairs({"Role", "PlayerRole", "AssignedRole"}) do
		local objVal = p:FindFirstChild(attrName)
		if objVal and (objVal:IsA("StringValue") or objVal:IsA("ObjectValue")) then
			local r = classifyRoleText(objVal:IsA("StringValue") and objVal.Value or (objVal.Value and objVal.Value.Name))
			if r then return r end
		end
	end

	local bp, char, starterGear = p:FindFirstChild("Backpack"), p.Character, p:FindFirstChild("StarterGear")
	if hasRoleTool(bp, "Murderer") or hasRoleTool(char, "Murderer") or hasRoleTool(starterGear, "Murderer") then return "Murderer" end
	if hasRoleTool(bp, "Sheriff") or hasRoleTool(char, "Sheriff") or hasRoleTool(starterGear, "Sheriff") then return "Sheriff" end
	return "Innocent"
end

local function getRolePlayers()
	local murderer, sheriff, innocents = nil, nil, {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isPlayerAlive(p) then
			local r = getPlayerRole(p)
			if r == "Murderer" then murderer = p
			elseif r == "Sheriff" then sheriff = p
			else table.insert(innocents, p) end
		end
	end
	return murderer, sheriff, innocents
end

local function getGunTool(char)
	local bp = LocalPlayer and LocalPlayer:FindFirstChild("Backpack")
	local containers = {}
	if char then table.insert(containers, char) end
	if bp then table.insert(containers, bp) end

	for _, container in ipairs(containers) do
		for _, item in ipairs(container:GetChildren()) do
			if item:IsA("Tool") then
				local lname = string.lower(item.Name)
				if item.Name == "Gun" or string.find(lname, "gun", 1, true) or string.find(lname, "revolver", 1, true) or string.find(lname, "pistol", 1, true) or item:FindFirstChild("Shoot") or item:FindFirstChild("GunScript") or item:FindFirstChild("GunLocal") then
					return item, container
				end
			end
		end
	end
	return nil, nil
end

local function getGunShootRemote(gun)
	if not gun then return nil end
	local direct = gun:FindFirstChild("Shoot")
	if direct and (direct:IsA("RemoteEvent") or direct:IsA("RemoteFunction")) then return direct end
	for _, desc in ipairs(gun:GetDescendants()) do
		if desc:IsA("RemoteEvent") or desc:IsA("RemoteFunction") then
			local lname = string.lower(desc.Name)
			if string.find(lname, "shoot", 1, true) or string.find(lname, "fire", 1, true) then return desc end
		end
	end
	return nil
end

local function getGunOriginCFrame(gun, root)
	if gun then
		for _, name in ipairs({"Muzzle", "Barrel", "Handle", "Part"}) do
			local part = gun:FindFirstChild(name)
			if part and part:IsA("BasePart") then return part.CFrame end
		end
	end
	if root then
		local rayAtt = root:FindFirstChild("GunRaycastAttachment")
		if rayAtt and rayAtt:IsA("Attachment") then return rayAtt.WorldCFrame end
		return root.CFrame
	end
	return Camera and Camera.CFrame or CFrame.new()
end

local function fireGunAtPosition(gun, root, targetPos)
	if not gun or not targetPos then return false end
	local shootRemote = getGunShootRemote(gun)
	if not shootRemote then return false end
	local originCF = getGunOriginCFrame(gun, root)
	local targetCF = CFrame.new(targetPos)

	if shootRemote:IsA("RemoteEvent") then
		if pcall(function() shootRemote:FireServer(originCF, targetCF) end) then return true end
		if pcall(function() shootRemote:FireServer(originCF, targetPos) end) then return true end
		if pcall(function() shootRemote:FireServer(targetCF) end) then return true end
	elseif shootRemote:IsA("RemoteFunction") then
		if pcall(function() shootRemote:InvokeServer(originCF, targetCF) end) then return true end
		if pcall(function() shootRemote:InvokeServer(originCF, targetPos) end) then return true end
	end
	return false
end

local function getMurdererAimTarget()
	local murderer = nil
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isPlayerAlive(p) and getPlayerRole(p) == "Murderer" then
			murderer = p
			break
		end
	end
	if not murderer or not murderer.Character then return nil end
	local mRoot = getRootPart(murderer.Character)
	if not mRoot then return nil end

	if Config.ShowFOV and Camera then
		local screenPos, onScreen = Camera:WorldToViewportPoint(mRoot.Position)
		if not onScreen then return nil end
		local center = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
		if (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude > Config.FOVRadius then return nil end
	end
	return murderer
end

local function getClosestGunTarget(preferMurderer)
	local murderer = nil
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isPlayerAlive(p) and getPlayerRole(p) == "Murderer" then
			murderer = p
			break
		end
	end
	if preferMurderer and murderer and murderer.Character then
		local mRoot = getRootPart(murderer.Character)
		if mRoot then
			if not Config.ShowFOV or not Camera then return murderer end
			local screenPos, onScreen = Camera:WorldToViewportPoint(mRoot.Position)
			if onScreen then
				local center = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
				if (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude <= Config.FOVRadius then return murderer end
			end
		end
	end
	if not Camera then return murderer end
	local center = Vector2.new(Camera.ViewportSize.X * 0.5, Camera.ViewportSize.Y * 0.5)
	local bestTarget, bestScreenDist = nil, math.huge
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isPlayerAlive(p) and p.Character then
			local tRoot = getRootPart(p.Character)
			if tRoot then
				local screenPos, onScreen = Camera:WorldToViewportPoint(tRoot.Position)
				if onScreen then
					local sDist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
					if (not Config.ShowFOV or sDist <= Config.FOVRadius) and sDist < bestScreenDist then
						bestScreenDist = sDist
						bestTarget = p
					end
				end
			end
		end
	end
	return bestTarget or murderer
end

local function getGunDrop()
	local gd = Workspace:FindFirstChild("GunDrop")
	if gd then return gd end
	local map = getActiveMap()
	if map then
		gd = map:FindFirstChild("GunDrop")
		if gd then return gd end
	end
	for _, c in ipairs(Workspace:GetChildren()) do
		if c.Name == "GunDrop" then return c end
	end
	return Workspace:FindFirstChild("GunDrop", true)
end

local function getGunDropPart(drop)
	if not drop then return nil end
	if drop:IsA("BasePart") then return drop end
	if drop:IsA("Model") or drop:IsA("Folder") or drop:IsA("Tool") then
		local p = drop:FindFirstChild("GunDrop") or drop:FindFirstChild("Handle") or drop.PrimaryPart or drop:FindFirstChildWhichIsA("BasePart")
		if p and p:IsA("BasePart") then return p end
		for _, desc in ipairs(drop:GetDescendants()) do
			if desc:IsA("BasePart") then return desc end
		end
	end
	return nil
end

local function interactWithGunDrop(gunPart, gunObj)
	if not gunPart then return end
	local char = LocalPlayer.Character
	local root = getRootPart(char)
	if not char or not root then return end
	local prompt = (gunObj and gunObj:FindFirstChildOfClass("ProximityPrompt")) or gunPart:FindFirstChildOfClass("ProximityPrompt") or (gunObj and gunObj:FindFirstChildWhichIsA("ProximityPrompt", true))
	if prompt and fireproximityprompt then pcall(fireproximityprompt, prompt) end
	fireTouch(root, gunPart)
	local rHand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	if rHand then fireTouch(rHand, gunPart) end
end

-- ESP SYSTEM
local function CreateDrawings(player)
	if ESPDrawings[player] then return end
	local box = safeDrawingNew("Square")
	if box then box.Visible = false; box.Color = Color3.new(1, 1, 1); box.Thickness = 1; box.Filled = false end
	local hpBg = safeDrawingNew("Line")
	if hpBg then hpBg.Visible = false; hpBg.Color = Color3.fromRGB(15, 15, 20); hpBg.Thickness = 3 end
	local hpBar = safeDrawingNew("Line")
	if hpBar then hpBar.Visible = false; hpBar.Color = Color3.fromRGB(80, 240, 120); hpBar.Thickness = 1.6 end
	local nameTag = safeDrawingNew("Text")
	if nameTag then nameTag.Visible = false; nameTag.Color = Color3.new(1, 1, 1); nameTag.Size = 15; nameTag.Center = true; nameTag.Outline = true end
	local tracer = safeDrawingNew("Line")
	if tracer then tracer.Visible = false; tracer.Color = Color3.new(1, 1, 1); tracer.Thickness = 1 end
	ESPDrawings[player] = { Box = box, HealthBg = hpBg, HealthBar = hpBar, Name = nameTag, Tracer = tracer }
end

local function DestroyDrawings(player)
	local drawings = ESPDrawings[player]
	if not drawings then return end
	safeRemoveDrawing(drawings.Box); safeRemoveDrawing(drawings.HealthBg); safeRemoveDrawing(drawings.HealthBar); safeRemoveDrawing(drawings.Name); safeRemoveDrawing(drawings.Tracer)
	ESPDrawings[player] = nil
end

local function HideDrawings(player)
	local drawings = ESPDrawings[player]
	if not drawings then return end
	if drawings.Box then drawings.Box.Visible = false end
	if drawings.HealthBg then drawings.HealthBg.Visible = false end
	if drawings.HealthBar then drawings.HealthBar.Visible = false end
	if drawings.Name then drawings.Name.Visible = false end
	if drawings.Tracer then drawings.Tracer.Visible = false end
end

local function GetOrCreateHighlight(player)
	if player == LocalPlayer or not player.Character then return nil end
	local existing = player.Character:FindFirstChild("MM2_ESP_Highlight")
	if existing then return existing end
	local highlight = Instance.new("Highlight")
	highlight.Name = "MM2_ESP_Highlight"
	highlight.Adornee = player.Character
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Enabled = false
	highlight.Parent = player.Character
	return highlight
end

local function SetGunDropHighlight(gunDrop, enabled)
	if not gunDrop then return end
	local existing = gunDrop:FindFirstChild("GunDropHighlight")
	if enabled then
		if not existing then
			local highlight = Instance.new("Highlight")
			highlight.Name = "GunDropHighlight"
			highlight.FillColor = Color3.fromRGB(255, 215, 0)
			highlight.OutlineColor = Color3.fromRGB(255, 165, 0)
			highlight.Adornee = gunDrop
			highlight.Parent = gunDrop
		end
	elseif existing then
		existing:Destroy()
	end
end

local function UpdateGunDropESP()
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj.Name == "GunDrop" then SetGunDropHighlight(obj, Config.GunDropESP) end
	end
end

local function RemoveAllESP()
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			local h = player.Character:FindFirstChild("MM2_ESP_Highlight")
			if h then h:Destroy() end
		end
		HideDrawings(player)
	end
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj.Name == "GunDrop" then SetGunDropHighlight(obj, false) end
	end
	clearCoinESP()
end

local function UpdateRolesESP()
	local remote = ReplicatedStorage:FindFirstChild("GetPlayerData", true)
	if not remote or not remote:IsA("RemoteFunction") then return end
	local ok, result = pcall(function() return remote:InvokeServer() end)
	if ok and type(result) == "table" then
		roles = result
		local foundMurder, foundSheriff, foundHero = nil, nil, nil
		for name, data in pairs(roles) do
			if type(data) == "table" then
				if data.Role == "Murderer" then foundMurder = name
				elseif data.Role == "Sheriff" then foundSheriff = name
				elseif data.Role == "Hero" then foundHero = name end
			end
		end
		Murder, Sheriff, Hero = foundMurder, foundSheriff, foundHero
		if Config.ESPAlerts and Murder and KnownMurderer ~= Murder then
			KnownMurderer = Murder
			SendNotification("Murderer Detected", Murder .. " is the Murderer!", 6)
		elseif not Murder then
			KnownMurderer = nil
		end
	end
end

local function GetESPColorAndState(player)
	local anyVisual = Config.HighlightIESP or Config.NameESP or Config.BoxESP or Config.HealthBarESP or Config.TracerESP
	if not anyVisual or not isPlayerAlive(player) then return false, nil end
	local sheriffPlayer = Sheriff and Players:FindFirstChild(Sheriff) or nil
	local sheriffAlive = sheriffPlayer and isPlayerAlive(sheriffPlayer) or false
	if player.Name == Murder then return true, Color3.fromRGB(255, 0, 0)
	elseif player.Name == Sheriff then return true, Color3.fromRGB(0, 100, 255)
	elseif player.Name == Hero and not sheriffAlive then return true, Color3.fromRGB(255, 250, 0)
	else return true, Color3.fromRGB(0, 255, 0) end
end

local function UpdateESPVisuals()
	local cam = Workspace.CurrentCamera
	if not cam then return end
	local myRoot = getRootPart(LocalPlayer and LocalPlayer.Character)

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer and player.Character then
			local shouldShow, color = GetESPColorAndState(player)
			local wantsHighlightI = shouldShow and Config.HighlightIESP

			local highlight = player.Character:FindFirstChild("MM2_ESP_Highlight")
			if wantsHighlightI then
				highlight = highlight or GetOrCreateHighlight(player)
				if highlight then highlight.FillColor = color; highlight.OutlineColor = color; highlight.Enabled = true end
			elseif highlight then
				highlight.Enabled = false
			end

			if not ESPDrawings[player] then CreateDrawings(player) end
			local drawings = ESPDrawings[player]
			if drawings then
				local root = player.Character:FindFirstChild("HumanoidRootPart")
				local head = player.Character:FindFirstChild("Head")
				local hum = getHumanoid(player.Character)
				if shouldShow and root and head and (Config.BoxESP or Config.HealthBarESP or Config.NameESP or Config.TracerESP) then
					local rootPos, onScreen = cam:WorldToViewportPoint(root.Position)
					local headPos = cam:WorldToViewportPoint(head.Position + Vector3.new(0, 0.5, 0))
					local legPos = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3, 0))
					if onScreen and rootPos.Z > 0 then
						local topY = math.min(headPos.Y, legPos.Y)
						local botY = math.max(headPos.Y, legPos.Y)
						local height = math.max(8, botY - topY)
						local width = math.max(6, height * 0.6)
						local boxX = rootPos.X - width / 2

						if Config.BoxESP and drawings.Box then
							drawings.Box.Size = Vector2.new(width, height); drawings.Box.Position = Vector2.new(boxX, topY); drawings.Box.Color = color; drawings.Box.Visible = true
						elseif drawings.Box then drawings.Box.Visible = false end

						if Config.HealthBarESP and drawings.HealthBar and drawings.HealthBg and hum then
							local hpFrac = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
							local barX = boxX - 4
							drawings.HealthBg.From = Vector2.new(barX, topY); drawings.HealthBg.To = Vector2.new(barX, topY + height); drawings.HealthBg.Visible = true
							drawings.HealthBar.From = Vector2.new(barX, topY + height); drawings.HealthBar.To = Vector2.new(barX, topY + height - (height * hpFrac))
							drawings.HealthBar.Color = Color3.fromRGB(math.floor(255 * (1 - hpFrac)), math.floor(235 * hpFrac), 80); drawings.HealthBar.Visible = true
						else
							if drawings.HealthBg then drawings.HealthBg.Visible = false end
							if drawings.HealthBar then drawings.HealthBar.Visible = false end
						end

						if Config.NameESP and drawings.Name then
							local distSuffix = myRoot and (" [" .. tostring(math.floor((myRoot.Position - root.Position).Magnitude)) .. "m]") or ""
							local weaponTag = hasRoleTool(player.Character, "Murderer") and " [KNIFE]" or (hasRoleTool(player.Character, "Sheriff") and " [GUN]" or "")
							drawings.Name.Text = player.Name .. distSuffix .. weaponTag
							drawings.Name.Position = Vector2.new(headPos.X, headPos.Y - 20); drawings.Name.Color = color; drawings.Name.Visible = true
						elseif drawings.Name then drawings.Name.Visible = false end

						if Config.TracerESP and drawings.Tracer then
							drawings.Tracer.From = Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y); drawings.Tracer.To = Vector2.new(rootPos.X, rootPos.Y); drawings.Tracer.Color = color; drawings.Tracer.Visible = true
						elseif drawings.Tracer then drawings.Tracer.Visible = false end
					else
						HideDrawings(player)
					end
				else
					HideDrawings(player)
				end
			end
		end
	end
end

local function updateCoinBillboard(id, adornee, text, color)
	if not espFolder then return nil end
	local bb = trackedCoinESP[id]
	if not bb or not bb.Parent then
		bb = Instance.new("BillboardGui")
		bb.Name = id; bb.Size = UDim2.new(0, 140, 0, 22); bb.StudsOffset = Vector3.new(0, 1.2, 0)
		bb.AlwaysOnTop = true; bb.MaxDistance = Config.ESPDistanceMax; bb.Adornee = adornee; bb.Parent = espFolder
		local tag = Instance.new("TextLabel")
		tag.Name = "Tag"; tag.Size = UDim2.new(1, 0, 1, 0); tag.BackgroundTransparency = 1
		tag.Font = Enum.Font.GothamBold; tag.TextSize = 11; tag.TextStrokeTransparency = 0.2
		tag.TextStrokeColor3 = Color3.fromRGB(10, 8, 12); tag.Parent = bb
		trackedCoinESP[id] = bb
	end
	bb.Adornee = adornee; bb.MaxDistance = Config.ESPDistanceMax
	local tag = bb:FindFirstChild("Tag")
	if tag then tag.Text = text; tag.TextColor3 = color end
	return bb
end

local roundRolesAnnouncedThisRound = false
local roundAlertTaskRunning = false

local function announceRoundStartRoles()
	if roundRolesAnnouncedThisRound or roundAlertTaskRunning then return end
	roundAlertTaskRunning = true
	task.spawn(function()
		local murderer, sheriff
		for _ = 1, 10 do
			UpdateRolesESP()
			murderer, sheriff = getRolePlayers()
			if murderer or sheriff then break end
			task.wait(0.25)
		end
		murderer, sheriff = getRolePlayers()
		roundAlertTaskRunning = false
		roundRolesAnnouncedThisRound = true
		if Config.RoleReveals then
			SendNotification("Round Started", "Murderer: " .. (murderer and murderer.Name or "Unknown") .. " | Sheriff: " .. (sheriff and sheriff.Name or "Unknown"), 5)
		end
	end)
end

-- ACTIONS
function Actions.FlingPlayer(target)
	if not scriptActive then return end
	if flingBusy then SendNotification("Fling", "Already flinging a player.", 1.8); return end
	if not target or not target.Character then SendNotification("Fling", "Target has no active character.", 2); return end
	local targetHum = target.Character:FindFirstChildOfClass("Humanoid")
	if not targetHum then SendNotification("Fling", "Target humanoid not found.", 2); return end
	local character = LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local rootPart = humanoid and humanoid.RootPart
	if not character or not humanoid or not rootPart then SendNotification("Fling", "Your character is not ready.", 2); return end
	if targetHum.Sit then SendNotification("Fling", target.Name .. " is seated.", 2); return end

	flingBusy = true
	stopFlyPhysics()
	local cFrame = rootPart.CFrame
	local fallenPartsDestroyHeight = Workspace.FallenPartsDestroyHeight
	flingSavedFallenHeight = fallenPartsDestroyHeight
	local health = humanoid.Health
	local targetChar = target.Character
	local targetRoot = targetHum.RootPart
	local head = targetChar:FindFirstChild("Head")
	local accessory = targetChar:FindFirstChildOfClass("Accessory")
	accessory = accessory and accessory:FindFirstChild("Handle")

	local cam = Workspace.CurrentCamera
	if cam then cam.CameraSubject = head or accessory or targetHum end

	local function place(part, offset, angle)
		if not (rootPart and rootPart.Parent and part and part.Parent) then return end
		local cf = CFrame.new(part.Position) * offset * angle
		rootPart.CFrame = cf
		pcall(function() character:SetPrimaryPartCFrame(cf) end)
		rootPart.Velocity = Vector3.new(90000000, 900000000, 90000000)
		rootPart.RotVelocity = Vector3.new(900000000, 900000000, 900000000)
	end

	local function skid(part)
		local start, n = tick(), 0
		while scriptActive and flingBusy do
			if not (rootPart and rootPart.Parent and targetHum and targetHum.Parent and part and part.Parent) then break end
			if part.Velocity.Magnitude < 50 then
				n += 100
				local md = targetHum.MoveDirection
				place(part, CFrame.new(0, 1.5, 0) + md * part.Velocity.Magnitude / 1.25, CFrame.Angles(math.rad(n), 0, 0)); task.wait()
				if not (scriptActive and flingBusy) then break end
				place(part, CFrame.new(0, -1.5, 0) + md * part.Velocity.Magnitude / 1.25, CFrame.Angles(math.rad(n), 0, 0)); task.wait()
				if not (scriptActive and flingBusy) then break end
				place(part, CFrame.new(2.25, 1.5, -2.25) + md * part.Velocity.Magnitude / 1.25, CFrame.Angles(math.rad(n), 0, 0)); task.wait()
				if not (scriptActive and flingBusy) then break end
				place(part, CFrame.new(-2.25, -1.5, 2.25) + md * part.Velocity.Magnitude / 1.25, CFrame.Angles(math.rad(n), 0, 0)); task.wait()
			else
				place(part, CFrame.new(0, 1.5, targetHum.WalkSpeed), CFrame.Angles(1.5707963267948966, 0, 0)); task.wait()
				if not (scriptActive and flingBusy) then break end
				place(part, CFrame.new(0, -1.5, -targetHum.WalkSpeed), CFrame.Angles(0, 0, 0)); task.wait()
			end
			if part.Velocity.Magnitude > 500 or part.Parent ~= targetChar or target.Parent ~= Players or humanoid.Health <= 0 or humanoid.Health < health or targetHum.Sit or tick() > start + 2 or not flingBusy then
				break
			end
		end
	end

	task.spawn(function()
		pcall(function() Workspace.FallenPartsDestroyHeight = (0/0) end)
		local oldBV = rootPart:FindFirstChild("SkidFlingBV")
		if oldBV then pcall(function() oldBV:Destroy() end) end
		local bodyVelocity = Instance.new("BodyVelocity")
		bodyVelocity.Name = "SkidFlingBV"; bodyVelocity.Parent = rootPart; bodyVelocity.Velocity = Vector3.zero; bodyVelocity.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
		pcall(function() humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
		pcall(function()
			local part = (targetRoot and head and (targetRoot.CFrame.p - head.CFrame.p).Magnitude <= 5 and targetRoot) or head or targetRoot or accessory
			if part then skid(part) end
		end)
		pcall(function() bodyVelocity:Destroy() end)
		pcall(function() humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
		if Workspace.CurrentCamera then pcall(function() Workspace.CurrentCamera.CameraSubject = humanoid end) end
		if cFrame and rootPart and rootPart.Parent then
			pcall(function()
				for _ = 1, 20 do
					if not rootPart.Parent then break end
					rootPart.CFrame = cFrame * CFrame.new(0, 0.5, 0)
					pcall(function() humanoid:ChangeState("GettingUp") end)
					for _, child in ipairs(character:GetChildren()) do
						if child:IsA("BasePart") then child.Velocity = Vector3.zero; child.RotVelocity = Vector3.zero end
					end
					task.wait()
					if (rootPart.Position - cFrame.p).Magnitude >= 25 then break end
				end
			end)
		end
		pcall(function() Workspace.FallenPartsDestroyHeight = fallenPartsDestroyHeight end)
		flingSavedFallenHeight = nil
		flingBusy = false
		SendNotification("Fling", "Finished fling on " .. target.Name .. ".", 2)
	end)
end

function Actions.FlingMurder()
	UpdateRolesESP()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isPlayerAlive(p) and getPlayerRole(p) == "Murderer" then
			Actions.FlingPlayer(p); return
		end
	end
	SendNotification("Fling", "Murderer not found or dead.", 2)
end

function Actions.FlingSheriff()
	UpdateRolesESP()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isPlayerAlive(p) and getPlayerRole(p) == "Sheriff" then
			Actions.FlingPlayer(p); return
		end
	end
	SendNotification("Fling", "Sheriff not found or dead.", 2)
end

function Actions.StopFling()
	stopActiveFling()
	SendNotification("Fling", "Stopped fling.", 1.6)
end

function Actions.PlayEmote(id, name)
	local c = LocalPlayer and LocalPlayer.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not h or h.Health <= 0 then SendNotification("Emotes", "Character not ready.", 2); return end
	local an = h:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	if not an.Parent then an.Parent = h end
	stopCurrentEmote()
	local anim = Instance.new("Animation")
	anim.AnimationId = "rbxassetid://" .. tostring(id)
	local ok, track = pcall(function() return an:LoadAnimation(anim) end)
	pcall(function() anim:Destroy() end)
	if ok and track then
		track.Priority = Enum.AnimationPriority.Action; track.Looped = true; track:Play(0.1)
		currentEmoteTrack = track
		bindEmoteAutoStop(h)
		if name then SendNotification("Emotes", "Playing: " .. tostring(name), 2) end
	end
end

function Actions.StopEmote()
	stopCurrentEmote()
	SendNotification("Emotes", "Stopped emote.", 1.6)
end

function Actions.GetGun()
	local char = LocalPlayer and LocalPlayer.Character
	local root = getRootPart(char)
	local dropObj = getGunDrop()
	local gunDropPart = getGunDropPart(dropObj)
	if not char or not root or not gunDropPart then SendNotification("Get Gun", "No dropped gun found on map.", 2); return end
	interactWithGunDrop(gunDropPart, dropObj)
	SendNotification("Get Gun", "Attempted remote grab (" .. tostring(math.floor((root.Position - gunDropPart.Position).Magnitude)) .. "m away)!", 2)
end

function Actions.AnnounceRolesInChat()
	UpdateRolesESP()
	local murderer, sheriff = getRolePlayers()
	local msg = "[Kerr Hub] Murderer: " .. (murderer and murderer.Name or "Unknown") .. " | Sheriff: " .. (sheriff and sheriff.Name or "Unknown")
	local sent = false
	pcall(function()
		if TextChatService and TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
			local channels = TextChatService:FindFirstChild("TextChannels")
			local general = channels and (channels:FindFirstChild("RBXGeneral") or channels:FindFirstChildWhichIsA("TextChannel"))
			if general then general:SendAsync(msg); sent = true end
		end
	end)
	if not sent then
		pcall(function()
			local chatEvents = ReplicatedStorage:FindFirstChild("DefaultChatSystemChatEvents")
			local sayReq = chatEvents and chatEvents:FindFirstChild("SayMessageRequest")
			if sayReq then sayReq:FireServer(msg, "All"); sent = true end
		end)
	end
	SendNotification("Chat Announcer", sent and "Posted roles to public chat!" or "Chat remote unavailable.", 2.5)
end

function Actions.KillMurder()
	if isKillAllRunning then return end
	local char, root = LocalPlayer.Character, getRootPart(LocalPlayer.Character)
	local knife = getKnifeTool(char)
	if not char or not root or not knife then SendNotification("Kill Murder", "No knife found.", 2); return end
	local murderer = nil
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isPlayerAlive(p) and getPlayerRole(p) == "Murderer" then murderer = p; break end
	end
	if not murderer or not murderer.Character then SendNotification("Kill Murder", "Murderer not found.", 2); return end
	isKillAllRunning = true
	task.spawn(function()
		local hitCount, deadline = 0, tick() + 0.85
		while tick() < deadline do
			local cNow, rNow = LocalPlayer.Character, getRootPart(LocalPlayer.Character)
			local mRoot = murderer.Character and getRootPart(murderer.Character)
			local kNow = getKnifeTool(cNow)
			if not cNow or not rNow or not kNow or not mRoot or not isPlayerAlive(murderer) then break end
			if executeKnifeStrikeOnTarget(kNow, rNow, mRoot) then hitCount += 1 end
			task.wait(0.06)
		end
		isKillAllRunning = false
		SendNotification("Kill Murder", "Struck Murderer (" .. tostring(hitCount) .. "x).", 2)
	end)
end

function Actions.KillSheriff()
	if isKillAllRunning then return end
	local char, root = LocalPlayer.Character, getRootPart(LocalPlayer.Character)
	local knife = getKnifeTool(char)
	if not char or not root or not knife then SendNotification("Kill Sheriff", "No knife found.", 2); return end
	local sheriff = nil
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isPlayerAlive(p) and getPlayerRole(p) == "Sheriff" then sheriff = p; break end
	end
	if not sheriff or not sheriff.Character then SendNotification("Kill Sheriff", "Sheriff not found.", 2); return end
	isKillAllRunning = true
	task.spawn(function()
		local hitCount, deadline = 0, tick() + 0.85
		while tick() < deadline do
			local cNow, rNow = LocalPlayer.Character, getRootPart(LocalPlayer.Character)
			local sRoot = sheriff.Character and getRootPart(sheriff.Character)
			local kNow = getKnifeTool(cNow)
			if not cNow or not rNow or not kNow or not sRoot or not isPlayerAlive(sheriff) then break end
			if executeKnifeStrikeOnTarget(kNow, rNow, sRoot) then hitCount += 1 end
			task.wait(0.06)
		end
		isKillAllRunning = false
		SendNotification("Kill Sheriff", "Struck Sheriff (" .. tostring(hitCount) .. "x).", 2)
	end)
end

function Actions.KillAll()
	if isKillAllRunning then return end
	local char, root = LocalPlayer.Character, getRootPart(LocalPlayer.Character)
	local knife = getKnifeTool(char)
	if not char or not root or not knife then
		Config.KillAll1s = false
		if uiSetters.KillAll1s then uiSetters.KillAll1s(false) end
		SendNotification("Kill All", "No knife found.", 2)
		return
	end
	isKillAllRunning = true
	task.spawn(function()
		local hitCount, deadline, passes = 0, tick() + 1.0, 0
		local targets = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer and isPlayerAlive(p) and p.Character then
				local tRoot = getRootPart(p.Character)
				if tRoot then table.insert(targets, { player = p, root = tRoot }) end
			end
		end
		while tick() < deadline and passes < 3 do
			passes += 1
			local cNow, rNow = LocalPlayer.Character, getRootPart(LocalPlayer.Character)
			local kNow = getKnifeTool(cNow)
			if not cNow or not rNow or not kNow then break end
			for _, entry in ipairs(targets) do
				if tick() >= deadline then break end
				if entry.root and entry.root.Parent and isPlayerAlive(entry.player) then
					if executeKnifeStrikeOnTarget(kNow, rNow, entry.root) then hitCount += 1 end
				end
			end
			task.wait(0.06)
		end
		isKillAllRunning = false
		Config.KillAll1s = false
		if uiSetters.KillAll1s then uiSetters.KillAll1s(false) end
		SendNotification("Kill All", "Struck " .. tostring(hitCount) .. " hits.", 2)
	end)
end

-- SILENT AIM HOOK
local silentAimHookEnabled = true
local function getPredictedTargetPos(targetPlayer, usePrediction, usePingComp)
	if not targetPlayer or not targetPlayer.Character then return nil end
	local tRoot = getRootPart(targetPlayer.Character)
	if not tRoot then return nil end
	local aimPos = tRoot.Position
	if usePrediction then aimPos = aimPos + (tRoot.AssemblyLinearVelocity * (usePingComp and 0.16 or 0.12)) end
	return aimPos
end

local function getSilentAimTarget(roleFilter, fovRadius, useFOV)
	local root = getRootPart(LocalPlayer.Character)
	if not root then return nil end
	local mousePos = UserInputService:GetMouseLocation()
	local bestScreenTarget, bestScreenDist = nil, math.huge
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isPlayerAlive(p) and p.Character and (not roleFilter or getPlayerRole(p) == roleFilter) then
			local tRoot = getRootPart(p.Character)
			if tRoot then
				local screenPos, onScreen = Camera:WorldToViewportPoint(tRoot.Position)
				if onScreen then
					local dist2D = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
					if (not useFOV or dist2D <= fovRadius) and dist2D < bestScreenDist then
						bestScreenDist = dist2D; bestScreenTarget = p
					end
				end
			end
		end
	end
	if bestScreenTarget then return bestScreenTarget end
	local bestWorldTarget, bestWorldDist = nil, math.huge
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isPlayerAlive(p) and p.Character and (not roleFilter or getPlayerRole(p) == roleFilter) then
			local tRoot = getRootPart(p.Character)
			if tRoot then
				local dist3D = (root.Position - tRoot.Position).Magnitude
				if dist3D < bestWorldDist then bestWorldDist = dist3D; bestWorldTarget = p end
			end
		end
	end
	return bestWorldTarget
end

if hookmetamethod and getnamecallmethod then
	local oldNamecall
	oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
		local method = getnamecallmethod()
		if silentAimHookEnabled and not checkcaller() and method == "FireServer" then
			if self.Name == "Shoot" and Config.SilentAim then
				local args = { ... }
				local target = getSilentAimTarget("Murderer", Config.FOVRadius, Config.ShowFOV)
				local aimPos = getPredictedTargetPos(target, Config.AimPrediction ~= false, Config.PingComp == true)
				if aimPos then
					args[2] = CFrame.new(aimPos)
					if setnamecallmethod then setnamecallmethod("FireServer") end
					return oldNamecall(self, unpack(args))
				end
			elseif self.Name == "KnifeThrown" and (Config.KnifeSilentAim or Config.SilentAim) then
				local args = { ... }
				local target = getSilentAimTarget(nil, Config.FOVRadius, Config.ShowFOV)
				local aimPos = getPredictedTargetPos(target, Config.AimPrediction ~= false, Config.PingComp == true)
				if aimPos then
					args[2] = CFrame.new(aimPos)
					if setnamecallmethod then setnamecallmethod("FireServer") end
					return oldNamecall(self, unpack(args))
				end
			end
		end
		if setnamecallmethod then setnamecallmethod(method) end
		return oldNamecall(self, ...)
	end))
end

function Actions.CopyDiscordInvite()
	if setclipboard then
		pcall(setclipboard, DISCORD_INVITE)
		SendNotification("Discord", "Copied invite: " .. DISCORD_INVITE, 3)
	else
		SendNotification("Discord", DISCORD_INVITE, 4)
	end
end

function Actions.ResetDefaults()
	cancelAutoFarm(false)
	stopActiveFling()
	stopCurrentEmote()
	if Config.FakeDead then setFakeDeadState(false) end
	for k, v in pairs(DefaultConfig) do Config[k] = v end
	emoteAutoStop = Config.EmoteAutoStop
	setFreeXRayEnabled(false)
	stopFlyPhysics()
	UpdateGunDropESP()
	UpdateESPVisuals()
	SyncUIWithConfig()
	AutoSaveConfig()
	SendNotification("Reset Defaults", "Settings reset to defaults!", 2)
end

function Actions.TeleportToPlayer(targetPlayer)
	if not targetPlayer or targetPlayer == LocalPlayer then return end
	local root = getRootPart(LocalPlayer.Character)
	local tRoot = targetPlayer.Character and getRootPart(targetPlayer.Character)
	if root and tRoot then
		root.CFrame = tRoot.CFrame * CFrame.new(0, 0, 4)
		SendNotification("Teleport", "Teleported to " .. targetPlayer.Name, 2)
	end
end

function Actions.TeleportToMurderer()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isPlayerAlive(p) and getPlayerRole(p) == "Murderer" then
			Actions.TeleportToPlayer(p); return
		end
	end
	SendNotification("Teleport Murderer", "Murderer not found.", 2)
end

function Actions.TeleportToSheriff()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= LocalPlayer and isPlayerAlive(p) and getPlayerRole(p) == "Sheriff" then
			Actions.TeleportToPlayer(p); return
		end
	end
	SendNotification("Teleport Sheriff", "Sheriff not found.", 2)
end

function Actions.TeleportToActiveMap()
	local map, root = getActiveMap(), getRootPart(LocalPlayer.Character)
	if map and root then
		local spawns = map:FindFirstChild("Spawns")
		local sp = spawns and spawns:GetChildren()[1]
		if sp and sp:IsA("BasePart") then root.CFrame = sp.CFrame * CFrame.new(0, 3, 0) end
		SendNotification("Teleport Map", "Teleported to " .. map.Name, 2)
	end
end

function Actions.TeleportToLobby()
	local lobby, root = getLobbyModel(), getRootPart(LocalPlayer.Character)
	if lobby and root then
		local p = lobby:FindFirstChild("Spawns") or lobby:FindFirstChildWhichIsA("BasePart")
		local targetPart = p and (p:IsA("Model") and p:FindFirstChildWhichIsA("BasePart") or p)
		if targetPart and targetPart:IsA("BasePart") then root.CFrame = targetPart.CFrame * CFrame.new(0, 3, 0) end
		SendNotification("Teleport Lobby", "Teleported to Lobby", 2)
	end
end

function Actions.ResetCharacter()
	local hum = getHumanoid(LocalPlayer.Character)
	if hum then hum.Health = 0 end
end

local function fetchHttpText(url)
	local reqFunc = (syn and syn.request) or http_request or request or (http and http.request)
	if reqFunc then
		local ok, resp = pcall(function() return reqFunc({ Url = url, Method = "GET", Headers = { ["User-Agent"] = "Mozilla/5.0" } }) end)
		if ok and type(resp) == "table" and type(resp.Body) == "string" and #resp.Body > 0 then return resp.Body end
	end
	local okGet, bodyGet = pcall(function() return game:HttpGet(url) end)
	return (okGet and type(bodyGet) == "string" and #bodyGet > 0) and bodyGet or nil
end

local function fetchPublicServers(sortOrder)
	local placeId = tostring(game.PlaceId)
	local urls = {
		"https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?sortOrder=" .. sortOrder .. "&excludeFullGames=true&limit=100",
		"https://games.roblox.com/v1/games/" .. placeId .. "/servers/0?sortOrder=" .. sortOrder .. "&excludeFullGames=true&limit=100"
	}
	for _, url in ipairs(urls) do
		local raw = fetchHttpText(url)
		if raw then
			local ok, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
			if ok and type(decoded) == "table" and type(decoded.data) == "table" then return decoded.data end
		end
	end
	return nil
end

local function executePlaceTeleport(targetJobId)
	local placeId = game.PlaceId
	if targetJobId and targetJobId ~= "" then
		if pcall(function() TeleportService:TeleportToPlaceInstance(placeId, targetJobId, LocalPlayer) end) then return true end
	end
	if pcall(function() TeleportService:Teleport(placeId, LocalPlayer) end) then return true end
	return pcall(function()
		local opts = Instance.new("TeleportOptions")
		if targetJobId and targetJobId ~= "" then opts.ServerInstanceId = targetJobId end
		TeleportService:TeleportAsync(placeId, { LocalPlayer }, opts)
	end)
end

local function queueReinject()
	local qot = (syn and syn.queue_on_teleport) or queue_on_teleport or queueonteleport or (fluxus and fluxus.queue_on_teleport)
	if qot then
		pcall(qot, [[
			task.spawn(function()
				repeat task.wait(0.5) until game:IsLoaded() and game:GetService("Players").LocalPlayer
				task.wait(1)
				if isfile and isfile("KerrHub.lua") then loadstring(readfile("KerrHub.lua"))() end
			end)
		]])
	end
end

function Actions.RejoinServer()
	if isTeleportingServer then return end
	isTeleportingServer = true; queueReinject()
	task.spawn(function()
		if not executePlaceTeleport(game.JobId) then executePlaceTeleport(nil) end
		task.delay(4, function() isTeleportingServer = false end)
	end)
end

function Actions.ServerHopRandom()
	if isTeleportingServer then return end
	isTeleportingServer = true; queueReinject()
	task.spawn(function()
		local servers = fetchPublicServers("Desc") or fetchPublicServers("Asc")
		local valid = {}
		for _, s in ipairs(servers or {}) do
			if type(s) == "table" and type(s.id) == "string" and s.id ~= game.JobId and (tonumber(s.playing) or 0) >= 1 and (tonumber(s.playing) or 0) < (tonumber(s.maxPlayers) or 0) then
				table.insert(valid, s)
			end
		end
		if #valid > 0 then executePlaceTeleport(valid[math.random(1, #valid)].id) else executePlaceTeleport(nil) end
		task.delay(4, function() isTeleportingServer = false end)
	end)
end

function Actions.ServerHopLowPop()
	if isTeleportingServer then return end
	isTeleportingServer = true; queueReinject()
	task.spawn(function()
		local servers = fetchPublicServers("Asc")
		local valid = {}
		for _, s in ipairs(servers or {}) do
			if type(s) == "table" and type(s.id) == "string" and s.id ~= game.JobId and (tonumber(s.playing) or 0) >= 1 and (tonumber(s.playing) or 0) < (tonumber(s.maxPlayers) or 0) then
				table.insert(valid, s)
			end
		end
		table.sort(valid, function(a, b) return (tonumber(a.playing) or 999) < (tonumber(b.playing) or 999) end)
		if #valid > 0 then executePlaceTeleport(valid[1].id) else executePlaceTeleport(nil) end
		task.delay(4, function() isTeleportingServer = false end)
	end)
end

function Actions.Unload()
	if getgenv and getgenv().KerrHubUnload then pcall(getgenv().KerrHubUnload) end
end

-- ============================================================
-- KERRHUB UI LIBRARY BUILDER
-- ============================================================
local function Main()
	local KerrhubUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/KerrHub/Kerrhub_Library.lua/refs/heads/main/Ui.Library"))()

	local Window = KerrhubUI:CreateWindow({
		Title = "KERR HUB",
		Name = "KerrhubUI",
		Color = "Noctra",
		Tag = "PRIVATE",
		ShowLoadNotification = true,
		LoadNotificationTitle = "KerrHub Loaded",
		LoadNotificationText = "Ui.Library ready"
	})

	SendNotification = function(title, text, duration)
		pcall(function()
			if Window and Window.Notify then
				Window:Notify({ Title = title or "Kerr Hub", Content = text or "", Duration = duration or 3 })
			elseif KerrhubUI and KerrhubUI.Notify then
				KerrhubUI:Notify({ Title = title or "Kerr Hub", Content = text or "", Duration = duration or 3 })
			end
		end)
	end

	local function createTabSafe(title, icon, desc)
		local ok, tab = pcall(function() return Window:CreateTab(title, icon, desc) end)
		if ok and tab then return tab end
		return Window:CreateTab(title)
	end

	local function createSectionSafe(tab, title, side)
		local ok, sec = pcall(function() return tab:CreateSection(title, side) end)
		if ok and sec then return sec end
		return tab
	end

	local function addToggle(sec, key, label, onChange)
		local ctrl
		pcall(function()
			ctrl = sec:CreateToggle({
				Name = label,
				CurrentValue = Config[key] and true or false,
				Callback = function(v)
					if isSyncingUI then return end
					Config[key] = v and true or false
					if onChange then onChange(Config[key]) end
					AutoSaveConfig()
				end
			})
		end)
		if ctrl and ctrl.Set then
			uiSetters[key] = function(v)
				isSyncingUI = true
				pcall(function() ctrl:Set(v) end)
				isSyncingUI = false
			end
		end
	end

	local function addSlider(sec, key, label, minVal, maxVal, suffix, onChange)
		local ctrl
		pcall(function()
			ctrl = sec:CreateSlider({
				Name = label,
				Min = minVal,
				Max = maxVal,
				Default = Config[key],
				Suffix = suffix or "",
				Callback = function(v)
					if isSyncingUI then return end
					Config[key] = v
					if onChange then onChange(v) end
					AutoSaveConfig()
				end
			})
		end)
		if ctrl and ctrl.Set then
			uiSetters[key] = function(v)
				isSyncingUI = true
				pcall(function() ctrl:Set(v) end)
				isSyncingUI = false
			end
		end
	end

	local function addDropdown(sec, key, label, options, onChange)
		local ctrl
		pcall(function()
			ctrl = sec:CreateDropdown({
				Name = label,
				Options = options,
				CurrentOption = Config[key],
				Callback = function(v)
					if isSyncingUI then return end
					local chosen = type(v) == "table" and v[1] or v
					Config[key] = chosen
					if onChange then onChange(chosen) end
					AutoSaveConfig()
				end
			})
		end)
		return ctrl
	end

	local function addButton(sec, label, callback)
		pcall(function()
			sec:CreateButton({ Name = label, Callback = callback })
		end)
	end

	-- TABS
	local combatTab = createTabSafe("Combat", "crosshair", "Aimbot, silent aim & knife")
	local farmTab = createTabSafe("Auto Farm", "coins", "Coin tween & bag escape")
	local visualsTab = createTabSafe("Visuals", "eye", "ESP, HUD & highlights")
	local teleTab = createTabSafe("Teleports", "map-pin", "Map & player teleports")
	local playerTab = createTabSafe("Player", "user", "Fling & player actions")
	local emotesTab = createTabSafe("Emotes", "sparkles", "Animations")
	local miscTab = createTabSafe("Misc", "sliders", "Movement & server")
	local settingsTab = createTabSafe("Settings", "settings", "Alerts & config")

	-- COMBAT
	local cLeft = createSectionSafe(combatTab, "Aimbot & Gun", "Left")
	addToggle(cLeft, "Aimbot", "Aimbot")
	addToggle(cLeft, "AutoShoot", "Auto Shoot")
	addToggle(cLeft, "SilentAim", "Silent Aim")
	addSlider(cLeft, "ProjectileSpeed", "Projectile Speed", 40, 400, " st/s")
	addDropdown(cLeft, "AimTargetPart", "Aim Target", { "Head", "Torso", "Root" })
	addToggle(cLeft, "GrabGunAuto", "Auto Grab Gun")
	addButton(cLeft, "Get Gun", Actions.GetGun)
	addToggle(cLeft, "ShowFOV", "Show FOV")
	addSlider(cLeft, "FOVRadius", "FOV Radius", 50, 700, " px")
	addSlider(cLeft, "GunGrabDist", "Grab Gun Range", 25, 1500, " studs")

	local cRight = createSectionSafe(combatTab, "Kill & Knife", "Right")
	addButton(cRight, "Kill Sheriff", Actions.KillSheriff)
	addButton(cRight, "Kill Murder", Actions.KillMurder)
	addButton(cRight, "Kill All", Actions.KillAll)
	addToggle(cRight, "KillAura", "Kill Aura")
	addDropdown(cRight, "KillMode", "Kill Mode", { "Legit", "Blatant", "Throw" })
	addToggle(cRight, "KnifeSilentAim", "Knife Silent Aim")
	addToggle(cRight, "AutoSilentKnife", "Auto Throw Knife")
	addSlider(cRight, "AuraRange", "Aura Range", 5, 45, " studs")
	addToggle(cRight, "ShowAuraRing", "Aura Ring")
	addToggle(cRight, "ProximityKnife", "Proximity Alert")
	addSlider(cRight, "KnifeProxDist", "Proximity Range", 5, 50, " studs")
	addToggle(cRight, "FollowMurderer", "Follow Murder")
	addSlider(cRight, "FollowDist", "Follow Distance", 8, 40, " studs")

	-- AUTO FARM
	local fLeft = createSectionSafe(farmTab, "Coin Farm", "Left")
	addToggle(fLeft, "AutoFarmEnabled", "Auto Farm", function(v)
		if v then startAutoFarm(); SendNotification("Auto Farm", "Started coin tween farm.", 2)
		else cancelAutoFarm(false); SendNotification("Auto Farm", "Stopped coin farm.", 1.8) end
	end)
	addSlider(fLeft, "AutoFarmSpeed", "Farm Speed", 10, 60, " st/s")

	local fRight = createSectionSafe(farmTab, "Farm Actions", "Right")
	addButton(fRight, "Stop Auto Farm", function() cancelAutoFarm(true) end)
	addButton(fRight, "Return To Spawn", function() returnAutoFarmToSpawn() end)

	-- VISUALS
	local vLeft = createSectionSafe(visualsTab, "Player ESP", "Left")
	addToggle(vLeft, "HighlightIESP", "Highlight ESP", UpdateESPVisuals)
	addToggle(vLeft, "BoxESP", "Box ESP", UpdateESPVisuals)
	addToggle(vLeft, "HealthBarESP", "Health Bar ESP", UpdateESPVisuals)
	addToggle(vLeft, "NameESP", "Name, Dist & Weapon ESP", UpdateESPVisuals)
	addToggle(vLeft, "TracerESP", "Tracer ESP", UpdateESPVisuals)
	addToggle(vLeft, "ESPAlerts", "Murderer Alerts")

	local vRight = createSectionSafe(visualsTab, "World ESP", "Right")
	addToggle(vRight, "GunDropESP", "GunDrop Highlight", UpdateGunDropESP)
	addToggle(vRight, "CoinESP", "Coin ESP", function(v) if not v then clearCoinESP() end end)
	addToggle(vRight, "FreeXRay", "Free X-Ray", setFreeXRayEnabled)
	addSlider(vRight, "ESPDistanceMax", "Coin ESP Distance", 50, 1000, " studs")

	-- TELEPORTS
	local tLeft = createSectionSafe(teleTab, "Quick Teleports", "Left")
	addButton(tLeft, "TP Murderer", Actions.TeleportToMurderer)
	addButton(tLeft, "TP Sheriff", Actions.TeleportToSheriff)
	addButton(tLeft, "TP Map", Actions.TeleportToActiveMap)
	addButton(tLeft, "TP Lobby", Actions.TeleportToLobby)

	local tRight = createSectionSafe(teleTab, "Player Teleport", "Right")
	local tpDropdown = addDropdown(tRight, "TeleportTarget", "Select Player", { "None" }, function(name)
		selectedTeleportPlayer = Players:FindFirstChild(name)
	end)
	addButton(tRight, "Teleport To Selected", function()
		if selectedTeleportPlayer then Actions.TeleportToPlayer(selectedTeleportPlayer) end
	end)

	-- PLAYER
	local pLeft = createSectionSafe(playerTab, "Role Fling", "Left")
	addButton(pLeft, "Fling Murder", Actions.FlingMurder)
	addButton(pLeft, "Fling Sheriff", Actions.FlingSheriff)
	addButton(pLeft, "Stop Fling", Actions.StopFling)

	local pRight = createSectionSafe(playerTab, "Target Fling", "Right")
	local flingDropdown = addDropdown(pRight, "FlingTarget", "Select Player", { "None" }, function(name)
		selectedFlingPlayer = Players:FindFirstChild(name)
	end)
	addButton(pRight, "Fling Selected", function()
		if selectedFlingPlayer then Actions.FlingPlayer(selectedFlingPlayer) end
	end)

	refreshPlayerDropdowns = function()
		local names = {}
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= LocalPlayer then table.insert(names, p.Name) end
		end
		if #names == 0 then names = { "None" } end
		pcall(function() if tpDropdown and tpDropdown.Refresh then tpDropdown:Refresh(names, true) end end)
		pcall(function() if flingDropdown and flingDropdown.Refresh then flingDropdown:Refresh(names, true) end end)
	end
	refreshPlayerDropdowns()

	-- EMOTES
	local eLeft = createSectionSafe(emotesTab, "Emote Controls", "Left")
	addToggle(eLeft, "EmoteAutoStop", "Stop on Walk / Jump", function(v)
		emoteAutoStop = v
		if v and currentEmoteTrack then bindEmoteAutoStop(getHumanoid(LocalPlayer.Character)) end
	end)
	addButton(eLeft, "Stop Emote", Actions.StopEmote)

	local eRight = createSectionSafe(emotesTab, "Animations", "Right")
	for _, emote in ipairs(EMOTES) do
		addButton(eRight, "Play · " .. emote.name, function() Actions.PlayEmote(emote.id, emote.name) end)
	end

	-- MISC
	local mLeft = createSectionSafe(miscTab, "Movement & World", "Left")
	addToggle(mLeft, "FakeDead", "Fake Dead / Lay Down", setFakeDeadState)
	addToggle(mLeft, "Spinbot", "Spinbot")
	addSlider(mLeft, "SpinSpeed", "Spin Speed", 5, 80, "")
	addToggle(mLeft, "SpeedEnabled", "Speed")
	addSlider(mLeft, "SpeedValue", "Walk Speed", 16, 60, "")
	addToggle(mLeft, "JumpEnabled", "Jump Boost")
	addSlider(mLeft, "JumpValue", "Jump Power", 50, 100, "")
	addToggle(mLeft, "InfiniteJump", "Infinite Jump")
	addToggle(mLeft, "FlyEnabled", "Fly", function(v) if not v then stopFlyPhysics() end end)
	addSlider(mLeft, "FlySpeed", "Fly Speed", 20, 120, "")
	addToggle(mLeft, "WallHop", "Wall Hop")
	addSlider(mLeft, "WallHopBoost", "Wall Hop Power", 25, 110, "")
	addToggle(mLeft, "Noclip", "Noclip")
	addToggle(mLeft, "Fullbright", "Fullbright", function(v)
		if not v then Lighting.Ambient = Color3.fromRGB(128, 128, 128); Lighting.Brightness = 1 end
	end)
	addToggle(mLeft, "NoFog", "No Fog", function(v) if not v then Lighting.FogEnd = 1000 end end)
	addToggle(mLeft, "DisableParticles", "No Particles")

	local mRight = createSectionSafe(miscTab, "Protection & Server", "Right")
	addToggle(mRight, "AntiFling", "Anti-Fling")
	addToggle(mRight, "AntiAFK", "Anti-AFK")
	addButton(mRight, "Reset Character", Actions.ResetCharacter)
	addButton(mRight, "Rejoin Server", Actions.RejoinServer)
	addButton(mRight, "Server Hop", Actions.ServerHopRandom)
	addButton(mRight, "Low Pop Hop", Actions.ServerHopLowPop)
	addButton(mRight, "Unload Script", Actions.Unload)

	-- SETTINGS
	local sLeft = createSectionSafe(settingsTab, "Alerts & Chat", "Left")
	addToggle(sLeft, "RoleReveals", "Role Alerts")
	addToggle(sLeft, "GunDropAlert", "Gun Drop Alert")
	addButton(sLeft, "Announce Roles In Chat", Actions.AnnounceRolesInChat)

	local sRight = createSectionSafe(settingsTab, "Config & Links", "Right")
	addButton(sRight, "Copy Discord", Actions.CopyDiscordInvite)
	addButton(sRight, "Reset Defaults", Actions.ResetDefaults)
	addButton(sRight, "Refresh Players", function() UpdateRolesESP(); refreshPlayerDropdowns() end)

	SyncUIWithConfig = function()
		isSyncingUI = true
		for k, setter in pairs(uiSetters) do
			if Config[k] ~= nil then pcall(setter, Config[k]) end
		end
		isSyncingUI = false
	end

	-- KEYBINDS & LISTENERS
	table.insert(activeConnections, Players.PlayerAdded:Connect(function(player)
		if player ~= LocalPlayer then CreateDrawings(player) end
		task.defer(refreshPlayerDropdowns)
	end))
	table.insert(activeConnections, Players.PlayerRemoving:Connect(function(player)
		if player == LocalPlayer then RemoveAllESP() else DestroyDrawings(player) end
		task.defer(refreshPlayerDropdowns)
	end))
	table.insert(activeConnections, Workspace.DescendantAdded:Connect(function(child)
		if child.Name == "GunDrop" and Config.GunDropESP then
			task.wait(0.25); SetGunDropHighlight(child, true)
		end
	end))
	table.insert(activeConnections, UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.RightShift then
			pcall(function() if Window.Toggle then Window:Toggle() end end)
			return
		end
		if processed then return end
		if input.KeyCode == Enum.KeyCode.End then
			cancelAutoFarm(true); stopActiveFling(); stopCurrentEmote()
			Config.FakeDead = false; setFakeDeadState(false)
			Config.Spinbot = false; Config.Aimbot = false; Config.KillAll1s = false; Config.KillAura = false
			Config.AutoShoot = false; Config.AutoSilentKnife = false; Config.WallHop = false; Config.FlyEnabled = false
			stopFlyPhysics(); Config.FreeXRay = false; setFreeXRayEnabled(false)
			SyncUIWithConfig()
			SendNotification("Kerr Hub", "EMERGENCY STOP: Features halted.", 2)
		elseif input.KeyCode == Enum.KeyCode.Space then
			if Config.WallHop and performWallHop() then return end
			if Config.InfiniteJump then
				local hum = getHumanoid(LocalPlayer.Character)
				if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
			end
		end
	end))

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then CreateDrawings(player) end
	end

	local lastShootTick, lastKnifeTick, lastSafePosition = 0, 0, nil
	local roundStartedFlag, roundStartTick = false, 0
	local auraRingPart, auraRingGui = nil, nil
	local fovCircle = safeDrawingNew("Circle")
	if fovCircle then
		fovCircle.Thickness = 1.5; fovCircle.Color = Colors.PurpleAccent; fovCircle.Filled = false; fovCircle.Transparency = 0.8; fovCircle.Visible = false
	end

	local roleAccumulator = 0
	table.insert(activeConnections, RunService.RenderStepped:Connect(function(dt)
		if not scriptActive then RemoveAllESP(); return end
		roleAccumulator += (dt or 0)
		if roleAccumulator >= 0.5 then roleAccumulator = 0; task.spawn(UpdateRolesESP) end
		UpdateESPVisuals()
		if fovCircle and Camera then
			fovCircle.Visible = Config.ShowFOV
			if Config.ShowFOV then
				fovCircle.Radius = Config.FOVRadius
				fovCircle.Position = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
			end
		end
	end))

	table.insert(activeConnections, LocalPlayer.CharacterAdded:Connect(function()
		cancelAutoFarm(true); stopActiveFling(); stopFlyPhysics(); stopCurrentEmote()
		if Config.FakeDead then Config.FakeDead = false; if uiSetters.FakeDead then uiSetters.FakeDead(false) end end
	end))

	table.insert(activeConnections, RunService.Stepped:Connect(function()
		if Config.AntiFling and not flingBusy then
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer and p.Character then
					for _, part in ipairs(p.Character:GetChildren()) do
						if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
					end
				end
			end
		end
	end))

	table.insert(activeConnections, RunService.Heartbeat:Connect(function(dt)
		local char = LocalPlayer.Character
		local root = getRootPart(char)
		local hum = getHumanoid(char)
		local now = tick()

		local dropObj = getGunDrop()
		local gunDropPart = getGunDropPart(dropObj)
		if gunDropPart then
			if Config.GunDropAlert and lastGunDropAlerted ~= gunDropPart then
				lastGunDropAlerted = gunDropPart
				SendNotification("Gun Dropped!", "Sheriff dropped the gun (" .. tostring(root and math.floor((root.Position - gunDropPart.Position).Magnitude) or 0) .. "m away)!", 3.5)
			end
		else
			lastGunDropAlerted = nil
		end

		local isRoundActive = (getActiveMap() ~= nil)
		if isRoundActive and not roundStartedFlag then
			roundStartedFlag = true; roundStartTick = now; announceRoundStartRoles()
		elseif not isRoundActive then
			roundStartedFlag = false; roundRolesAnnouncedThisRound = false
		end

		if Config.ShowAuraRing and root then
			local diameter = Config.AuraRange * 2
			if not auraRingPart or not auraRingPart.Parent then
				auraRingPart = Instance.new("Part")
				auraRingPart.Name = "KerrHub_AuraRing"; auraRingPart.Anchored = true; auraRingPart.CanCollide = false; auraRingPart.CastShadow = false; auraRingPart.Transparency = 1
				auraRingGui = Instance.new("SurfaceGui")
				auraRingGui.Name = "RingGui"; auraRingGui.Face = Enum.NormalId.Top; auraRingGui.AlwaysOnTop = true; auraRingGui.LightInfluence = 0; auraRingGui.Adornee = auraRingPart
				auraRingPart.Parent = Workspace; auraRingGui.Parent = auraRingPart
				local ringFrame = Instance.new("Frame")
				ringFrame.Size = UDim2.new(1, 0, 1, 0); ringFrame.BackgroundColor3 = Colors.PurpleAccent; ringFrame.BackgroundTransparency = 0.92; ringFrame.BorderSizePixel = 0; ringFrame.Parent = auraRingGui
				local cornerObj = Instance.new("UICorner"); cornerObj.CornerRadius = UDim.new(1, 0); cornerObj.Parent = ringFrame
				local strokeObj = Instance.new("UIStroke"); strokeObj.Color = Colors.PurpleAccent; strokeObj.Thickness = 2.5; strokeObj.Transparency = 0.1; strokeObj.Parent = ringFrame
			end
			if auraRingGui then auraRingGui.Enabled = true end
			auraRingPart.Size = Vector3.new(diameter, 0.01, diameter)
			auraRingPart.CFrame = CFrame.new(root.Position.X, root.Position.Y - 2.85, root.Position.Z)
		elseif auraRingPart then
			auraRingPart.Transparency = 1
			if auraRingGui then auraRingGui.Enabled = false end
		end

		if not flingBusy and not autoFarmOn then updateFlyPhysics(char, root, hum, dt) end

		if Config.Spinbot and not flingBusy and not autoFarmOn and not Config.FakeDead and not Config.FlyEnabled and root and hum and hum.Health > 0 then
			root.CFrame = root.CFrame * CFrame.Angles(0, math.rad((Config.SpinSpeed or 28) * 18 * math.clamp(dt or 0.016, 0.001, 0.05)), 0)
		end

		if Config.FakeDead and not flingBusy and not autoFarmOn and not Config.FlyEnabled and root and hum and hum.Health > 0 then
			hum.PlatformStand = true; root.AssemblyLinearVelocity = Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero
		end

		if Config.Aimbot and not flingBusy and Camera and hum and hum.Health > 0 then
			local aimTarget = getMurdererAimTarget()
			if aimTarget then
				local aimPos = getPredictedTargetPos(aimTarget, Config.AimPrediction ~= false, Config.PingComp == true)
				if aimPos then
					Camera.CFrame = Camera.CFrame:Lerp(CFrame.lookAt(Camera.CFrame.Position, aimPos), math.clamp((dt or 0.016) * 18, 0.15, 0.85))
				end
			end
		end

		if root and hum and not flingBusy and not autoFarmOn and not Config.FlyEnabled then
			local velMag, angMag = root.AssemblyLinearVelocity.Magnitude, root.AssemblyAngularVelocity.Magnitude
			if hum.Health > 0 and hum.FloorMaterial ~= Enum.Material.Air and velMag < 95 and angMag < 35 then lastSafePosition = root.CFrame end
			if Config.AntiFling and lastSafePosition and (velMag > 145 or angMag > 90) then
				root.AssemblyLinearVelocity = Vector3.zero; root.AssemblyAngularVelocity = Vector3.zero; root.CFrame = lastSafePosition
			end
		end

		if hum then
			local targetWalk = Config.SpeedEnabled and Config.SpeedValue or 16
			if hum.WalkSpeed ~= targetWalk then hum.WalkSpeed = targetWalk end
			if Config.JumpEnabled and hum.JumpPower ~= Config.JumpValue then hum.JumpPower = Config.JumpValue end
		end

		if Config.WallHop and not flingBusy and not autoFarmOn and not Config.FlyEnabled and root and hum and hum.Health > 0 then
			local state = hum:GetState()
			if (state == Enum.HumanoidStateType.Freefall or hum.FloorMaterial == Enum.Material.Air) and root.AssemblyLinearVelocity.Y < 8 then performWallHop() end
		end

		if (Config.Noclip or Config.FlyEnabled or autoFarmOn) and char then
			for _, p in ipairs(char:GetDescendants()) do
				if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
			end
		end

		if Config.Fullbright then Lighting.Ambient = Color3.new(1, 1, 1); Lighting.Brightness = 2 end
		if Config.NoFog then Lighting.FogEnd = 1e6 end

		if Config.CoinESP and root then
			local coins, seen = {}, {}
			for _, tag in ipairs({ "CoinVisual", "Coin" }) do
				for _, v in ipairs(CollectionService:GetTagged(tag)) do
					if v and v.Parent and not v:GetAttribute("Collected") and not v:GetAttribute("Delete") then
						local part = v:IsA("BasePart") and v or v:FindFirstChildWhichIsA("BasePart")
						if part and not seen[part] and part.Transparency < 0.92 then seen[part] = true; table.insert(coins, part) end
					end
				end
			end
			for i = 1, math.min(#coins, 25) do
				local dist = math.floor((root.Position - coins[i].Position).Magnitude)
				if dist <= Config.ESPDistanceMax then updateCoinBillboard("coin_" .. i, coins[i], "[COIN] " .. dist .. "m", Colors.AccentYellow) end
			end
		elseif not Config.CoinESP then
			clearCoinESP()
		end

		if Config.GrabGunAuto and root and gunDropPart and (root.Position - gunDropPart.Position).Magnitude <= Config.GunGrabDist then
			interactWithGunDrop(gunDropPart, dropObj)
		end

		if Config.AutoShoot and char and root and (now - lastShootTick) > 0.22 then
			local gun = getGunTool(char)
			local target = gun and getClosestGunTarget(true)
			if target and target.Character and isPlayerAlive(target) then
				local aimPos = getPredictedTargetPos(target, Config.AimPrediction ~= false, Config.PingComp == true)
				if aimPos and (fireGunAtPosition(gun, root, aimPos) or (gun.Parent == char and pcall(function() gun:Activate() end))) then lastShootTick = now end
			end
		end

		if Config.AutoSilentKnife and char and root and (now - lastKnifeTick) > 0.25 then
			local knife = getKnifeTool(char)
			local remote = knife and getKnifeThrowRemote(knife)
			local target = remote and getSilentAimTarget(nil, Config.FOVRadius, Config.ShowFOV)
			if target and target.Character and isPlayerAlive(target) then
				local originPart = getKnifeOriginPart(knife, root)
				local aimPos = getPredictedTargetPos(target, Config.AimPrediction ~= false, Config.PingComp == true)
				if aimPos and fireKnifeThrowRemote(remote, originPart and originPart.CFrame or root.CFrame, aimPos) then lastKnifeTick = now end
			end
		end

		if Config.KillAura and char and root and (now - lastKnifeTick) > 0.08 then
			local knife = getKnifeTool(char)
			if knife then
				local hitAny = false
				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= LocalPlayer and isPlayerAlive(p) and p.Character then
						local tRoot = getRootPart(p.Character)
						if tRoot and (root.Position - tRoot.Position).Magnitude <= Config.AuraRange then
							if Config.KillMode == "Throw" then
								local remote = getKnifeThrowRemote(knife)
								local originPart = getKnifeOriginPart(knife, root)
								local aimPos = getPredictedTargetPos(p, Config.AimPrediction ~= false, Config.PingComp == true)
								if remote and aimPos and fireKnifeThrowRemote(remote, originPart and originPart.CFrame or root.CFrame, aimPos) then hitAny = true end
							elseif executeKnifeStrikeOnTarget(knife, root, tRoot) then
								hitAny = true
							end
						end
					end
				end
				if hitAny then lastKnifeTick = now end
			end
		end

		local murderer = getRolePlayers()
		if Config.FollowMurderer and not flingBusy and not autoFarmOn and root and murderer and murderer.Character then
			local mRoot = getRootPart(murderer.Character)
			if mRoot and (root.Position - mRoot.Position).Magnitude > Config.FollowDist then
				local dest = mRoot.Position + (-mRoot.CFrame.LookVector * Config.FollowDist)
				local nextPos = root.Position:Lerp(Vector3.new(dest.X, root.Position.Y, dest.Z), math.clamp((dt or 0.016) * 14, 0.2, 0.9))
				root.CFrame = CFrame.lookAt(nextPos, Vector3.new(mRoot.Position.X, nextPos.Y, mRoot.Position.Z))
			end
		end
	end))

	table.insert(activeConnections, LocalPlayer.Idled:Connect(function()
		if Config.AntiAFK then
			pcall(function()
				game:GetService("VirtualUser"):CaptureController()
				game:GetService("VirtualUser"):ClickButton2(Vector2.new())
			end)
		end
	end))

	local function cleanup()
		scriptActive = false; silentAimHookEnabled = false
		cancelAutoFarm(false); stopActiveFling(); stopCurrentEmote(); stopFlyPhysics(); setFreeXRayEnabled(false)
		for _, conn in ipairs(activeConnections) do pcall(function() conn:Disconnect() end) end
		activeConnections = {}
		RemoveAllESP()
		for _, p in ipairs(Players:GetPlayers()) do DestroyDrawings(p) end
		if fovCircle then safeRemoveDrawing(fovCircle); fovCircle = nil end
		if auraRingPart then pcall(function() auraRingPart:Destroy() end); auraRingPart = nil end
		if espFolder then pcall(function() espFolder:Destroy() end) end
		pcall(function() if Window and Window.Destroy then Window:Destroy() end end)
		Lighting.Ambient = Color3.fromRGB(128, 128, 128); Lighting.Brightness = 1; Lighting.FogEnd = 1000
	end

	if getgenv then getgenv().KerrHubUnload = cleanup end
end

Main()
