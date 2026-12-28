local LIBRARY_URL = "https://raw.githubusercontent.com/KerrHub/Kerrhub_Library.lua/refs/heads/main/KerrHub/Kerrhub_Library.lua"
local ICONS_URL = "https://raw.githubusercontent.com/KerrHub/Kerrhub_Library.lua/refs/heads/main/KerrhubIcons.lua"

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Camera = workspace.CurrentCamera

local LocalPlayer = Players.LocalPlayer
local hasDrawing = type(Drawing) == "table" and type(Drawing.new) == "function"

local ok, UI = pcall(function()
	return loadstring(game:HttpGet(LIBRARY_URL))()
end)

if not ok or type(UI) ~= "table" then
	warn("[KerrhubUI] Failed to load library:", UI)
	return
end

if type(UI.SetIconsSource) == "function" then
	pcall(UI.SetIconsSource, UI, ICONS_URL)
end

local Win = UI:CreateWindow({
	Title = "MY HUB",
	Name = "MyHubUI",
	Theme = "Noctra",
	Author = "v1.0.0",
	IconsUrl = ICONS_URL
})

local function notify(title, description)
	if Win and type(Win.CreateNotification) == "function" then
		pcall(function()
			Win:CreateNotification({ Title = title, Description = description })
		end)
	end
end

-- ESP configuration (12 features + color & fill controls)
local ESP = {
	Enabled = false,
	Box = true,
	CornerBox = false,
	FilledBox = false,
	Outline = true,
	Names = true,
	Distance = true,
	HealthBar = true,
	HealthText = false,
	Tracers = false,
	HeadDot = false,
	Skeleton = false,
	TeamCheck = true,
	MaxDistance = 1500,
	BoxColor = Color3.fromRGB(255, 90, 90),
	SkeletonColor = Color3.fromRGB(255, 255, 255),
	TracerColor = Color3.fromRGB(255, 190, 90),
	FillTransparency = 0.2,
	TextSize = 13
}

local function toColor3(val, fallback)
	if typeof(val) == "Color3" then
		return val
	end
	if type(val) == "table" then
		local r = val.R or val.r or val[1] or 255
		local g = val.G or val.g or val[2] or 255
		local b = val.B or val.b or val[3] or 255
		if r > 1 or g > 1 or b > 1 then
			return Color3.fromRGB(math.clamp(r, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255))
		end
		return Color3.new(math.clamp(r, 0, 1), math.clamp(g, 0, 1), math.clamp(b, 0, 1))
	end
	return fallback
end

local Cache = {}

local function newDraw(kind, props)
	if not hasDrawing then return nil end
	local obj = Drawing.new(kind)
	for k, v in pairs(props) do
		obj[k] = v
	end
	return obj
end

local function createEntry(player)
	if not hasDrawing then return nil end
	local bones = {}
	for i = 1, 10 do
		bones[i] = newDraw("Line", { Thickness = 1.5, Visible = false })
	end

	return {
		boxOutline = newDraw("Square", { Thickness = 3, Filled = false, Color = Color3.new(0, 0, 0), Visible = false }),
		box = newDraw("Square", { Thickness = 1.5, Filled = false, Color = ESP.BoxColor, Visible = false }),
		fill = newDraw("Square", { Filled = true, Color = ESP.BoxColor, Transparency = ESP.FillTransparency, Visible = false }),
		corners = {
			newDraw("Line", { Thickness = 2, Visible = false }),
			newDraw("Line", { Thickness = 2, Visible = false }),
			newDraw("Line", { Thickness = 2, Visible = false }),
			newDraw("Line", { Thickness = 2, Visible = false }),
			newDraw("Line", { Thickness = 2, Visible = false }),
			newDraw("Line", { Thickness = 2, Visible = false }),
			newDraw("Line", { Thickness = 2, Visible = false }),
			newDraw("Line", { Thickness = 2, Visible = false }),
		},
		hpBg = newDraw("Line", { Thickness = 4, Color = Color3.new(0, 0, 0), Visible = false }),
		hpBar = newDraw("Line", { Thickness = 2, Visible = false }),
		name = newDraw("Text", { Center = true, Outline = true, Size = ESP.TextSize, Color = Color3.new(1, 1, 1), Visible = false }),
		dist = newDraw("Text", { Center = true, Outline = true, Size = ESP.TextSize - 1, Color = Color3.fromRGB(210, 210, 210), Visible = false }),
		hpText = newDraw("Text", { Center = false, Outline = true, Size = ESP.TextSize - 1, Color = Color3.fromRGB(120, 255, 140), Visible = false }),
		tracer = newDraw("Line", { Thickness = 1.2, Visible = false }),
		headDot = newDraw("Circle", { NumSides = 16, Radius = 4, Thickness = 1.5, Filled = false, Visible = false }),
		bones = bones,
		player = player
	}
end

local function hideEntry(e)
	if not e then return end
	for _, k in ipairs({ "boxOutline", "box", "fill", "hpBg", "hpBar", "name", "dist", "hpText", "tracer", "headDot" }) do
		if e[k] then e[k].Visible = false end
	end
	for _, l in ipairs(e.corners) do l.Visible = false end
	for _, l in ipairs(e.bones) do l.Visible = false end
end

local function removeEntry(player)
	local e = Cache[player]
	if not e then return end
	hideEntry(e)
	for _, k in ipairs({ "boxOutline", "box", "fill", "hpBg", "hpBar", "name", "dist", "hpText", "tracer", "headDot" }) do
		if e[k] then pcall(function() e[k]:Remove() end) end
	end
	for _, l in ipairs(e.corners) do pcall(function() l:Remove() end) end
	for _, l in ipairs(e.bones) do pcall(function() l:Remove() end) end
	Cache[player] = nil
end

local function getPairs(char)
	if char:FindFirstChild("UpperTorso") then
		return {
			{ "Head", "UpperTorso" }, { "UpperTorso", "LowerTorso" },
			{ "UpperTorso", "LeftUpperArm" }, { "LeftUpperArm", "LeftLowerArm" },
			{ "UpperTorso", "RightUpperArm" }, { "RightUpperArm", "RightLowerArm" },
			{ "LowerTorso", "LeftUpperLeg" }, { "LeftUpperLeg", "LeftLowerLeg" },
			{ "LowerTorso", "RightUpperLeg" }, { "RightUpperLeg", "RightLowerLeg" },
		}
	end
	return {
		{ "Head", "Torso" }, { "Torso", "Left Arm" }, { "Torso", "Right Arm" },
		{ "Torso", "Left Leg" }, { "Torso", "Right Leg" },
	}
end

local function drawLine(line, a, b, color, visible)
	if not line then return end
	if not visible then line.Visible = false return end
	line.From = a
	line.To = b
	line.Color = color
	line.Visible = true
end

for _, plr in ipairs(Players:GetPlayers()) do
	if plr ~= LocalPlayer then Cache[plr] = createEntry(plr) end
end
Players.PlayerAdded:Connect(function(plr)
	if plr ~= LocalPlayer then Cache[plr] = createEntry(plr) end
end)
Players.PlayerRemoving:Connect(removeEntry)

RunService.RenderStepped:Connect(function()
	Camera = workspace.CurrentCamera
	if not ESP.Enabled or not hasDrawing or not Camera then
		for _, e in pairs(Cache) do hideEntry(e) end
		return
	end

	local vp = Camera.ViewportSize
	local tracerOrigin = Vector2.new(vp.X * 0.5, vp.Y)
	local fillAlpha = math.clamp(ESP.FillTransparency, 0, 1)

	for plr, e in pairs(Cache) do
		local char = plr.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local head = char and char:FindFirstChild("Head")

		local sameTeam = ESP.TeamCheck and LocalPlayer.Team ~= nil and plr.Team == LocalPlayer.Team
		if not hum or not root or not head or hum.Health <= 0 or sameTeam then
			hideEntry(e)
			continue
		end

		local distStuds = (Camera.CFrame.Position - root.Position).Magnitude
		if distStuds > ESP.MaxDistance then
			hideEntry(e)
			continue
		end

		local rootPos, onScreen = Camera:WorldToViewportPoint(root.Position)
		if not onScreen then
			hideEntry(e)
			continue
		end

		local topPos = Camera:WorldToViewportPoint((root.CFrame * CFrame.new(0, 3, 0)).Position)
		local botPos = Camera:WorldToViewportPoint((root.CFrame * CFrame.new(0, -3.5, 0)).Position)
		local h = math.max(12, math.abs(botPos.Y - topPos.Y))
		local w = h * 0.58
		local x = rootPos.X - w * 0.5
		local y = topPos.Y

		local hpRatio = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
		local hpColor = Color3.fromRGB(255 * (1 - hpRatio), 255 * hpRatio, 60)

		-- Box & Outline
		if ESP.Box then
			e.box.Size = Vector2.new(w, h)
			e.box.Position = Vector2.new(x, y)
			e.box.Color = ESP.BoxColor
			e.box.Visible = true

			if ESP.Outline then
				e.boxOutline.Size = Vector2.new(w, h)
				e.boxOutline.Position = Vector2.new(x, y)
				e.boxOutline.Visible = true
			else
				e.boxOutline.Visible = false
			end
		else
			e.box.Visible = false
			e.boxOutline.Visible = false
		end

		-- Corner Box
		if ESP.CornerBox then
			local len = math.min(w, h) * 0.25
			local c = e.corners
			drawLine(c[1], Vector2.new(x, y), Vector2.new(x + len, y), ESP.BoxColor, true)
			drawLine(c[2], Vector2.new(x, y), Vector2.new(x, y + len), ESP.BoxColor, true)
			drawLine(c[3], Vector2.new(x + w, y), Vector2.new(x + w - len, y), ESP.BoxColor, true)
			drawLine(c[4], Vector2.new(x + w, y), Vector2.new(x + w, y + len), ESP.BoxColor, true)
			drawLine(c[5], Vector2.new(x, y + h), Vector2.new(x + len, y + h), ESP.BoxColor, true)
			drawLine(c[6], Vector2.new(x, y + h), Vector2.new(x, y + h - len), ESP.BoxColor, true)
			drawLine(c[7], Vector2.new(x + w, y + h), Vector2.new(x + w - len, y + h), ESP.BoxColor, true)
			drawLine(c[8], Vector2.new(x + w, y + h), Vector2.new(x + w, y + h - len), ESP.BoxColor, true)
		else
			for _, l in ipairs(e.corners) do l.Visible = false end
		end

		-- Filled Box
		if ESP.FilledBox then
			e.fill.Size = Vector2.new(w, h)
			e.fill.Position = Vector2.new(x, y)
			e.fill.Color = ESP.BoxColor
			e.fill.Transparency = fillAlpha
			e.fill.Visible = true
		else
			e.fill.Visible = false
		end

		-- Health Bar
		if ESP.HealthBar then
			local bx = x - 6
			drawLine(e.hpBg, Vector2.new(bx, y), Vector2.new(bx, y + h), Color3.new(0, 0, 0), true)
			drawLine(e.hpBar, Vector2.new(bx, y + h * (1 - hpRatio)), Vector2.new(bx, y + h), hpColor, true)
		else
			e.hpBg.Visible = false
			e.hpBar.Visible = false
		end

		-- Name, Distance, Health Text
		e.name.Text = plr.DisplayName
		e.name.Position = Vector2.new(x + w * 0.5, y - 16)
		e.name.Visible = ESP.Names

		e.dist.Text = string.format("[%dm]", math.floor(distStuds))
		e.dist.Position = Vector2.new(x + w * 0.5, y + h + 2)
		e.dist.Visible = ESP.Distance

		e.hpText.Text = string.format("%d HP", math.floor(hum.Health))
		e.hpText.Position = Vector2.new(x + w + 5, y)
		e.hpText.Color = hpColor
		e.hpText.Visible = ESP.HealthText

		-- Tracers
		drawLine(e.tracer, tracerOrigin, Vector2.new(x + w * 0.5, y + h), ESP.TracerColor, ESP.Tracers)

		-- Head Dot
		local hPos, hVis = Camera:WorldToViewportPoint(head.Position)
		if ESP.HeadDot and hVis then
			e.headDot.Position = Vector2.new(hPos.X, hPos.Y)
			e.headDot.Color = ESP.BoxColor
			e.headDot.Visible = true
		else
			e.headDot.Visible = false
		end

		-- Skeleton
		if ESP.Skeleton then
			local pairsList = getPairs(char)
			for i, line in ipairs(e.bones) do
				local pair = pairsList[i]
				local p0 = pair and char:FindFirstChild(pair[1])
				local p1 = pair and char:FindFirstChild(pair[2])
				if p0 and p1 then
					local s0, v0 = Camera:WorldToViewportPoint(p0.Position)
					local s1, v1 = Camera:WorldToViewportPoint(p1.Position)
					drawLine(line, Vector2.new(s0.X, s0.Y), Vector2.new(s1.X, s1.Y), ESP.SkeletonColor, v0 and v1)
				else
					line.Visible = false
				end
			end
		else
			for _, line in ipairs(e.bones) do line.Visible = false end
		end
	end
end)

-- UI Tab & Controls
local Visuals = Win:CreateTab("Visuals", "eye")
local EspLeft = Visuals:CreateSection("ESP Boxes", "Left")
local EspRight = Visuals:CreateSection("ESP Overlays", "Right")
local EspStyle = Visuals:CreateSection("Color & Style", "Left")

local function addToggle(sec, label, key, flag)
	sec:CreateToggle(label, ESP[key], function(v)
		ESP[key] = v
	end, flag)
end

local function addColorPicker(sec, label, key, flag)
	local methods = { "CreateColorPicker", "CreateColorpicker", "CreatePicker" }
	for _, fnName in ipairs(methods) do
		if type(sec[fnName]) == "function" then
			local okPicker = pcall(function()
				sec[fnName](sec, label, ESP[key], function(v)
					ESP[key] = toColor3(v, ESP[key])
				end, flag)
			end)
			if okPicker then return end
		end
	end
end

local function addSlider(sec, label, minVal, maxVal, defaultVal, flag, onChange)
	if type(sec.CreateSlider) == "function" then
		pcall(function()
			sec:CreateSlider(label, minVal, maxVal, defaultVal, onChange, flag)
		end)
	end
end

addToggle(EspLeft, "Master ESP", "Enabled", "espEnabled")
addToggle(EspLeft, "Box ESP", "Box", "espBox")
addToggle(EspLeft, "Corner Box ESP", "CornerBox", "espCornerBox")
addToggle(EspLeft, "Filled Box ESP", "FilledBox", "espFilledBox")
addToggle(EspLeft, "Box Outline", "Outline", "espOutline")
addToggle(EspLeft, "Team Check", "TeamCheck", "espTeamCheck")

addToggle(EspRight, "Name ESP", "Names", "espNames")
addToggle(EspRight, "Distance ESP", "Distance", "espDistance")
addToggle(EspRight, "Health Bar", "HealthBar", "espHealthBar")
addToggle(EspRight, "Health Text", "HealthText", "espHealthText")
addToggle(EspRight, "Tracers", "Tracers", "espTracers")
addToggle(EspRight, "Head Dot", "HeadDot", "espHeadDot")
addToggle(EspRight, "Skeleton ESP", "Skeleton", "espSkeleton")

addSlider(EspRight, "Max Distance", 100, 4000, ESP.MaxDistance, "espMaxDist", function(v)
	ESP.MaxDistance = v
end)

addColorPicker(EspStyle, "Box Color", "BoxColor", "espBoxColor")
addColorPicker(EspStyle, "Skeleton Color", "SkeletonColor", "espSkeletonColor")
addColorPicker(EspStyle, "Tracer Color", "TracerColor", "espTracerColor")

addSlider(EspStyle, "Fill Transparency (%)", 0, 100, math.floor(ESP.FillTransparency * 100), "espFillTransparency", function(v)
	ESP.FillTransparency = math.clamp(v / 100, 0, 1)
end)

if not hasDrawing then
	notify("ESP Warning", "Drawing API not available in this executor.")
end
