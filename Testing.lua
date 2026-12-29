-- ServerScriptService/CompleteNekoCatServer.server.lua
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local CONFIG = {
	CatMaxHp = 100,
	CatDownDuration = 10,
	RoamSpeed = 16,
	PounceSpeed = 52,
	AutoEventInterval = 22,
	AdminUserIds = {
		-- [12345678] = true,
	},
}

-- Remotes
local remotes = ReplicatedStorage:FindFirstChild("NekoRemotes")
if not remotes then
	remotes = Instance.new("Folder")
	remotes.Name = "NekoRemotes"
	remotes.Parent = ReplicatedStorage
end

local nekoEvent = remotes:FindFirstChild("NekoAction") :: RemoteEvent?
if not nekoEvent then
	nekoEvent = Instance.new("RemoteEvent")
	nekoEvent.Name = "NekoAction"
	nekoEvent.Parent = remotes
end

local statusEvent = remotes:FindFirstChild("StatusUpdate") :: RemoteEvent?
if not statusEvent then
	statusEvent = Instance.new("RemoteEvent")
	statusEvent.Name = "StatusUpdate"
	statusEvent.Parent = remotes
end

local propsFolder = workspace:FindFirstChild("CatTrollProps") or Instance.new("Folder")
propsFolder.Name = "CatTrollProps"
propsFolder.Parent = workspace

-- Cooldowns
local actionCooldowns: { [number]: { [string]: number } } = {}
local COOLDOWN_SECONDS = {
	Pounce = 2.0,
	Zoomies = 5.0,
	PawSwipe = 1.2,
	ChaseTail = 3.0,
	CatDown = 3.0,
	CatRevive = 2.0,
}

local function isAdmin(player: Player): boolean
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	return CONFIG.AdminUserIds[player.UserId] == true
end

local function onCooldown(player: Player, key: string): boolean
	local cd = COOLDOWN_SECONDS[key]
	if not cd then
		return false
	end
	actionCooldowns[player.UserId] = actionCooldowns[player.UserId] or {}
	local now = os.clock()
	local last = actionCooldowns[player.UserId][key] or 0
	if (now - last) < cd then
		return true
	end
	actionCooldowns[player.UserId][key] = now
	return false
end

local function getBaseplate(): BasePart?
	local bp = workspace:FindFirstChild("Baseplate")
	return if bp and bp:IsA("BasePart") then bp else nil
end

local function getBaseplateTopY(): number
	local bp = getBaseplate()
	return if bp then (bp.Position.Y + bp.Size.Y * 0.5) else 0
end

-- Server Cat State
local catState = "ROAM" -- "ROAM" | "POUNCE" | "DOWN"
local catHp = CONFIG.CatMaxHp
local catDownUntil = 0
local lastPounceTime = 0
local animPhase = 0
local autoEnabled = true

local function broadcast(msg: string)
	workspace:SetAttribute("CatBanner", msg)
	workspace:SetAttribute("CatState", catState)
	workspace:SetAttribute("CatHP", catHp)
	statusEvent:FireAllClients(msg)
end

-- Build 3D Server Cat Rig
local function createCatRig()
	local old = workspace:FindFirstChild("ServerCatRig")
	if old then
		old:Destroy()
	end

	local model = Instance.new("Model")
	model.Name = "ServerCatRig"

	local furColor = Color3.fromRGB(42, 44, 52)
	local bellyColor = Color3.fromRGB(225, 215, 205)
	local earInner = Color3.fromRGB(235, 145, 165)

	local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		p.Anchored = true
		p.CanCollide = false
		p.Parent = model
		return p
	end

	local root = makePart("Root", Vector3.new(2.2, 1.8, 4.2), furColor, Enum.Material.SmoothPlastic)
	root.Transparency = 1
	model.PrimaryPart = root

	local parts = {
		Body = makePart("Body", Vector3.new(2.0, 1.7, 3.6), furColor, Enum.Material.Fabric),
		Chest = makePart("Chest", Vector3.new(1.5, 1.2, 1.0), bellyColor, Enum.Material.Fabric),
		Head = makePart("Head", Vector3.new(1.85, 1.65, 1.85), furColor, Enum.Material.Fabric),
		Snout = makePart("Snout", Vector3.new(0.85, 0.55, 0.55), bellyColor, Enum.Material.Fabric),
		EyeL = makePart("EyeL", Vector3.new(0.28, 0.28, 0.16), Color3.fromRGB(130, 255, 150), Enum.Material.Neon),
		EyeR = makePart("EyeR", Vector3.new(0.28, 0.28, 0.16), Color3.fromRGB(130, 255, 150), Enum.Material.Neon),
		EarL = makePart("EarL", Vector3.new(0.45, 0.75, 0.45), furColor, Enum.Material.Fabric),
		EarR = makePart("EarR", Vector3.new(0.45, 0.75, 0.45), furColor, Enum.Material.Fabric),
		EarInnerL = makePart("EarInnerL", Vector3.new(0.22, 0.42, 0.15), earInner, Enum.Material.SmoothPlastic),
		EarInnerR = makePart("EarInnerR", Vector3.new(0.22, 0.42, 0.15), earInner, Enum.Material.SmoothPlastic),
		Tail = makePart("Tail", Vector3.new(0.42, 0.42, 2.8), furColor, Enum.Material.Fabric),
		LegFL = makePart("LegFL", Vector3.new(0.48, 1.35, 0.48), furColor, Enum.Material.Fabric),
		LegFR = makePart("LegFR", Vector3.new(0.48, 1.35, 0.48), furColor, Enum.Material.Fabric),
		LegBL = makePart("LegBL", Vector3.new(0.52, 1.35, 0.52), furColor, Enum.Material.Fabric),
		LegBR = makePart("LegBR", Vector3.new(0.52, 1.35, 0.52), furColor, Enum.Material.Fabric),
	}

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "CatTag"
	billboard.Size = UDim2.new(0, 230, 0, 54)
	billboard.StudsOffset = Vector3.new(0, 3.6, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = root

	local tagLabel = Instance.new("TextLabel")
	tagLabel.Size = UDim2.new(1, 0, 1, 0)
	tagLabel.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	tagLabel.BackgroundTransparency = 0.25
	tagLabel.TextColor3 = Color3.fromRGB(255, 235, 160)
	tagLabel.Font = Enum.Font.GothamBold
	tagLabel.TextSize = 14
	tagLabel.Text = "🐱 SERVER CAT [100 HP]"
	tagLabel.Parent = billboard
	Instance.new("UICorner", tagLabel).CornerRadius = UDim.new(0, 8)

	model.Parent = workspace
	return model, root, parts, tagLabel
end

local _, catRoot, catParts, catTag = createCatRig()
local currentCatCFrame = CFrame.new(0, getBaseplateTopY() + 2.1, 0)
local catVelocity = Vector3.zero

local function updateCatRig(dt: number)
	animPhase += dt * (if catState == "DOWN" then 0.5 else 9)

	local baseCF = currentCatCFrame
	if catState == "DOWN" then
		local _, yaw, _ = currentCatCFrame:ToEulerAnglesYXZ()
		baseCF = CFrame.new(currentCatCFrame.Position.X, getBaseplateTopY() + 1.0, currentCatCFrame.Position.Z)
			* CFrame.Angles(0, yaw, math.rad(82))
	end

	catRoot.CFrame = baseCF
	catParts.Body.CFrame = baseCF * CFrame.new(0, 0.15, 0)
	catParts.Chest.CFrame = baseCF * CFrame.new(0, 0.05, -1.65)

	local headBob = if catState == "DOWN" then math.sin(animPhase * 2) * 0.06 else math.sin(animPhase) * 0.08
	local headCF = baseCF * CFrame.new(0, 0.95 + headBob, -2.15) * CFrame.Angles(if catState == "DOWN" then math.rad(18) else 0, 0, 0)
	catParts.Head.CFrame = headCF
	catParts.Snout.CFrame = headCF * CFrame.new(0, -0.22, -1.05)
	catParts.EyeL.CFrame = headCF * CFrame.new(-0.45, 0.15, -0.92)
	catParts.EyeR.CFrame = headCF * CFrame.new(0.45, 0.15, -0.92)

	catParts.EarL.CFrame = headCF * CFrame.new(-0.62, 1.05, -0.05) * CFrame.Angles(0, 0, math.rad(18))
	catParts.EarR.CFrame = headCF * CFrame.new(0.62, 1.05, -0.05) * CFrame.Angles(0, 0, math.rad(-18))
	catParts.EarInnerL.CFrame = catParts.EarL.CFrame * CFrame.new(0, -0.05, -0.16)
	catParts.EarInnerR.CFrame = catParts.EarR.CFrame * CFrame.new(0, -0.05, -0.16)

	local tailWag = math.sin(animPhase * 0.8) * 0.45
	catParts.Tail.CFrame = baseCF * CFrame.new(0, 0.95, 2.95) * CFrame.Angles(math.rad(38), tailWag, 0)

	local swing = if catState == "DOWN" then 0.1 else math.sin(animPhase) * 0.55
	catParts.LegFL.CFrame = baseCF * CFrame.new(-0.82, -0.75, -1.35) * CFrame.Angles(swing, 0, 0)
	catParts.LegFR.CFrame = baseCF * CFrame.new(0.82, -0.75, -1.35) * CFrame.Angles(-swing, 0, 0)
	catParts.LegBL.CFrame = baseCF * CFrame.new(-0.85, -0.75, 1.35) * CFrame.Angles(-swing, 0, 0)
	catParts.LegBR.CFrame = baseCF * CFrame.new(0.85, -0.75, 1.35) * CFrame.Angles(swing, 0, 0)

	local isDown = (catState == "DOWN")
	local eyeColor = if isDown then Color3.fromRGB(255, 70, 70) else Color3.fromRGB(130, 255, 150)
	catParts.EyeL.Color = eyeColor
	catParts.EyeR.Color = eyeColor

	if isDown then
		local remaining = math.max(0, math.ceil(catDownUntil - os.clock()))
		catTag.Text = string.format("💫 CAT DOWN! Revive in %ds", remaining)
		catTag.TextColor3 = Color3.fromRGB(255, 110, 110)
	else
		catTag.Text = string.format("🐱 SERVER CAT [%d HP]", catHp)
		catTag.TextColor3 = Color3.fromRGB(255, 235, 160)
	end
end

local function triggerCatDown(reason: string, duration: number?)
	catState = "DOWN"
	catHp = 0
	catDownUntil = os.clock() + (duration or CONFIG.CatDownDuration)

	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = Color3.fromRGB(255, 95, 115)
	ring.Anchored = true
	ring.CanCollide = false
	ring.CFrame = CFrame.new(currentCatCFrame.Position.X, getBaseplateTopY() + 0.2, currentCatCFrame.Position.Z)
		* CFrame.Angles(0, 0, math.rad(90))
	ring.Size = Vector3.new(0.4, 2, 2)
	ring.Parent = propsFolder
	Debris:AddItem(ring, 1.2)

	broadcast("💫 CAT DOWN (" .. reason .. ")!")
end

local function reviveCat()
	catState = "ROAM"
	catHp = CONFIG.CatMaxHp
	broadcast("🐱 Server Cat wapas khada ho gaya!")
end

local function spawnSwipeArc(cframe: CFrame, color: Color3)
	local arc = Instance.new("Part")
	arc.Name = "PawSwipeArc"
	arc.Size = Vector3.new(6, 0.4, 3)
	arc.Material = Enum.Material.Neon
	arc.Color = color
	arc.Transparency = 0.25
	arc.Anchored = true
	arc.CanCollide = false
	arc.CFrame = cframe * CFrame.new(0, 0.5, -4.2) * CFrame.Angles(0, math.rad(15), 0)
	arc.Parent = propsFolder
	Debris:AddItem(arc, 0.22)
end

local function pounceNearestPlayer()
	if catState == "DOWN" or (os.clock() - lastPounceTime) < 5 then
		return
	end
	lastPounceTime = os.clock()

	local bestRoot: BasePart? = nil
	local bestDist = 140
	for _, plr in ipairs(Players:GetPlayers()) do
		local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local d = (root.Position - currentCatCFrame.Position).Magnitude
			if d < bestDist then
				bestDist = d
				bestRoot = root
			end
		end
	end
	if not bestRoot then
		return
	end

	catState = "POUNCE"
	local dir = Vector3.new(bestRoot.Position.X - currentCatCFrame.Position.X, 0, bestRoot.Position.Z - currentCatCFrame.Position.Z)
	if dir.Magnitude > 0.1 then
		local unit = dir.Unit
		currentCatCFrame = CFrame.lookAt(currentCatCFrame.Position, currentCatCFrame.Position + unit)
		catVelocity = unit * CONFIG.PounceSpeed
	end

	broadcast("🐾 Server Cat ne " .. bestRoot.Parent.Name .. " par pounce kiya!")

	task.delay(0.45, function()
		if catState == "DOWN" then
			return
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			local char = plr.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if root and hum and (root.Position - currentCatCFrame.Position).Magnitude <= 12 then
				local push = Vector3.new(root.Position.X - currentCatCFrame.Position.X, 0, root.Position.Z - currentCatCFrame.Position.Z)
				if push.Magnitude > 0.1 then
					root.AssemblyLinearVelocity += (push.Unit * 65) + Vector3.new(0, 28, 0)
				end
			end
		end
		if catState == "POUNCE" then
			catState = "ROAM"
		end
	end)
end

local function getHumAndRoot(player: Player): (Humanoid?, BasePart?)
	local char = player.Character
	if not char then
		return nil, nil
	end
	return char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

nekoEvent.OnServerEvent:Connect(function(player: Player, action: string, value: any)
	if type(action) ~= "string" then
		return
	end
	local hum, root = getHumAndRoot(player)
	if not hum or not root then
		return
	end

	if action == "SetCatMode" and type(value) == "boolean" then
		player:SetAttribute("CatMode", value)
		hum.WalkSpeed = if value then math.max(tonumber(player:GetAttribute("CatSpeed")) or 18, 18) else 16

	elseif action == "SetLoaf" and type(value) == "boolean" then
		player:SetAttribute("CatLoaf", value)
		hum.WalkSpeed = if value then 0 else (tonumber(player:GetAttribute("CatSpeed")) or 18)

	elseif action == "SetSpeed" and type(value) == "number" then
		local clamped = math.clamp(value, 4, 80)
		player:SetAttribute("CatSpeed", clamped)
		if not player:GetAttribute("CatLoaf") then
			hum.WalkSpeed = clamped
		end

	elseif action == "SetFollowMode" and type(value) == "string" then
		if value == "Off" or value == "Nearest" or value == "Self" then
			player:SetAttribute("FollowWho", value)
		end

	elseif action == "Pounce" then
		if onCooldown(player, action) then return end
		hum.Jump = true
		root.AssemblyLinearVelocity = (root.CFrame.LookVector * 58) + Vector3.new(0, 34, 0)
		spawnSwipeArc(root.CFrame, Color3.fromRGB(255, 190, 220))

	elseif action == "Zoomies" then
		if onCooldown(player, action) then return end
		local prevSpeed = tonumber(player:GetAttribute("CatSpeed")) or 18
		hum.WalkSpeed = math.clamp(prevSpeed * 2.1, 30, 95)
		player:SetAttribute("ZoomiesActive", true)
		task.delay(4, function()
			if player.Parent and hum.Parent then
				player:SetAttribute("ZoomiesActive", false)
				hum.WalkSpeed = if player:GetAttribute("CatLoaf") then 0 else prevSpeed
			end
		end)

	elseif action == "PawSwipe" then
		if onCooldown(player, action) then return end
		spawnSwipeArc(root.CFrame, Color3.fromRGB(255, 245, 180))
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and other.Character then
				local oRoot = other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if oRoot and (oRoot.Position - root.Position).Magnitude <= 10 then
					local dir = Vector3.new(oRoot.Position.X - root.Position.X, 0, oRoot.Position.Z - root.Position.Z)
					if dir.Magnitude > 0.1 then
						oRoot.AssemblyLinearVelocity += (dir.Unit * 48) + Vector3.new(0, 18, 0)
					end
				end
			end
		end
		if catState ~= "DOWN" and (root.Position - currentCatCFrame.Position).Magnitude <= 14 then
			catHp = math.max(0, catHp - 25)
			broadcast("💥 " .. player.Name .. " ne Server Cat ko hit kiya! HP: " .. tostring(catHp))
			if catHp <= 0 then
				triggerCatDown("KO by " .. player.Name, CONFIG.CatDownDuration)
			end
		end

	elseif action == "ChaseTail" then
		if onCooldown(player, action) then return end
		player:SetAttribute("ChasingTail", true)
		task.delay(2.2, function()
			if player.Parent then
				player:SetAttribute("ChasingTail", false)
			end
		end)

	elseif action == "CatDown" then
		if not isAdmin(player) or onCooldown(player, action) then return end
		triggerCatDown("Admin", CONFIG.CatDownDuration)

	elseif action == "CatRevive" then
		if not isAdmin(player) or onCooldown(player, action) then return end
		reviveCat()
	end
end)

Players.PlayerAdded:Connect(function(player: Player)
	player:SetAttribute("CatMode", false)
	player:SetAttribute("CatLoaf", false)
	player:SetAttribute("CatSpeed", 18)
	player:SetAttribute("FollowWho", "Off")
	player:SetAttribute("ChasingTail", false)

	player.CharacterAdded:Connect(function(char)
		local hum = char:WaitForChild("Humanoid", 5) :: Humanoid?
		if hum then
			hum.WalkSpeed = tonumber(player:GetAttribute("CatSpeed")) or 18
		end
	end)

	player.Chatted:Connect(function(msg)
		if not isAdmin(player) then return end
		local cmd = string.lower(string.split(msg, " ")[1] or "")
		if cmd == "/catdown" then
			triggerCatDown("Chat", CONFIG.CatDownDuration)
		elseif cmd == "/catrevive" then
			reviveCat()
		elseif cmd == "/pounce" then
			pounceNearestPlayer()
		elseif cmd == "/catstop" then
			autoEnabled = not autoEnabled
			broadcast(autoEnabled and "🐱 Auto Cat Loop ON" or "🛑 Auto Cat Loop OFF")
		end
	end)
end)

RunService.Heartbeat:Connect(function(dt: number)
	if catState == "DOWN" then
		if os.clock() >= catDownUntil then
			reviveCat()
		end
		updateCatRig(dt)
		return
	end

	local pos = currentCatCFrame.Position
	local targetPos = pos

	if catState == "POUNCE" then
		targetPos = pos + (catVelocity * dt)
		catVelocity = catVelocity:Lerp(Vector3.zero, math.clamp(dt * 4, 0, 1))
	else
		local nearest: BasePart? = nil
		local best = 180
		for _, plr in ipairs(Players:GetPlayers()) do
			local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local d = (root.Position - pos).Magnitude
				if d < best then
					best = d
					nearest = root
				end
			end
		end

		if nearest then
			local dir = Vector3.new(nearest.Position.X - pos.X, 0, nearest.Position.Z - pos.Z)
			if dir.Magnitude > 5 then
				targetPos = pos + (dir.Unit * CONFIG.RoamSpeed * dt)
				currentCatCFrame = CFrame.lookAt(
					Vector3.new(targetPos.X, getBaseplateTopY() + 2.1, targetPos.Z),
					Vector3.new(nearest.Position.X, getBaseplateTopY() + 2.1, nearest.Position.Z)
				)
			end
		else
			local angle = os.clock() * 0.4
			local orbit = Vector3.new(math.cos(angle) * 24, 0, math.sin(angle) * 24)
			currentCatCFrame = CFrame.lookAt(
				Vector3.new(orbit.X, getBaseplateTopY() + 2.1, orbit.Z),
				Vector3.new(0, getBaseplateTopY() + 2.1, 0)
			)
		end
	end

	local bp = getBaseplate()
	if bp then
		local maxX = bp.Size.X * 0.45
		local maxZ = bp.Size.Z * 0.45
		local clampedX = math.clamp(targetPos.X, bp.Position.X - maxX, bp.Position.X + maxX)
		local clampedZ = math.clamp(targetPos.Z, bp.Position.Z - maxZ, bp.Position.Z + maxZ)
		local _, yaw, _ = currentCatCFrame:ToEulerAnglesYXZ()
		currentCatCFrame = CFrame.new(clampedX, getBaseplateTopY() + 2.1, clampedZ) * CFrame.Angles(0, yaw, 0)
	end

	updateCatRig(dt)
end)

task.spawn(function()
	broadcast("🐱 Complete Server Cat online!")
	while true do
		task.wait(CONFIG.AutoEventInterval)
		if autoEnabled and #Players:GetPlayers() > 0 and catState ~= "DOWN" then
			if math.random(1, 2) == 1 then
				pounceNearestPlayer()
			else
				catHp = math.max(0, catHp - 35)
				broadcast("💥 Server Cat HP: " .. tostring(catHp))
				if catHp <= 0 then
					triggerCatDown("Exhausted", CONFIG.CatDownDuration)
				end
			end
		end
	end
end)
