-- KerrHub Discord Webhook Builder (Hooked + Live 2D Preview + Cooldown)
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- Paste your Discord webhook URL here before executing
local DEFAULT_WEBHOOK_URL = "https://discord.com/api/webhooks/1586719158429687939/U-k2uCgfmbkVZvM2GpyXi0Ef0xEKNwlXHBfWJIK5-_xNgvAF2-FLz24-J81ClUFswEBf"
local LOCK_WEBHOOK_URL = true
local COMMUNITY_INVITE = "https://discord.gg/QxRKp9wNeE"
local SEND_COOLDOWN = 3

local function sendHttpPost(url, jsonBody)
	local req = (syn and syn.request)
		or (http and http.request)
		or http_request
		or request

	if req then
		local ok, res = pcall(function()
			return req({
				Url = url,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = jsonBody,
			})
		end)
		if not ok then return false, tostring(res) end
		local code = res.StatusCode or 0
		return (code >= 200 and code < 300), code
	elseif RunService:IsServer() then
		local ok, res = pcall(function()
			return HttpService:RequestAsync({
				Url = url,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = jsonBody,
			})
		end)
		if not ok then return false, tostring(res) end
		return res.Success, res.StatusCode
	else
		return false, "Use Executor or ServerScript"
	end
end

local function createHookedBuilderUI()
	local parent = (gethui and gethui()) or game:GetService("CoreGui")
	if not pcall(function() local _ = parent.Name end) then
		parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end

	local old = parent:FindFirstChild("KerrHubHookedBuilderUI")
	if old then old:Destroy() end

	local gui = Instance.new("ScreenGui")
	gui.Name = "KerrHubHookedBuilderUI"
	gui.ResetOnSpawn = false
	gui.Parent = parent

	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 670, 0, 370)
	main.Position = UDim2.new(0.5, -335, 0.5, -185)
	main.BackgroundColor3 = Color3.fromRGB(22, 23, 28)
	main.BorderSizePixel = 0
	main.Active = true
	main.Draggable = true
	main.Parent = gui
	Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)

	local header = Instance.new("TextLabel")
	header.Size = UDim2.new(1, -150, 0, 34)
	header.Position = UDim2.new(0, 14, 0, 4)
	header.BackgroundTransparency = 1
	header.Text = "KerrHub Webhook Builder (Hooked + 2D Preview)"
	header.TextColor3 = Color3.fromRGB(255, 255, 255)
	header.Font = Enum.Font.GothamBold
	header.TextSize = 14
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.Parent = main

	local inviteBtn = Instance.new("TextButton")
	inviteBtn.Size = UDim2.new(0, 96, 0, 26)
	inviteBtn.Position = UDim2.new(1, -138, 0, 7)
	inviteBtn.BackgroundColor3 = Color3.fromRGB(55, 65, 95)
	inviteBtn.Text = "Copy Discord"
	inviteBtn.TextColor3 = Color3.fromRGB(235, 240, 255)
	inviteBtn.Font = Enum.Font.GothamBold
	inviteBtn.TextSize = 11
	inviteBtn.Parent = main
	Instance.new("UICorner", inviteBtn).CornerRadius = UDim.new(0, 6)
	inviteBtn.MouseButton1Click:Connect(function()
		if setclipboard then
			setclipboard(COMMUNITY_INVITE)
			inviteBtn.Text = "Copied!"
			task.wait(1.2)
			inviteBtn.Text = "Copy Discord"
		end
	end)

	local closeBtn = Instance.new("TextButton")
	closeBtn.Size = UDim2.new(0, 28, 0, 26)
	closeBtn.Position = UDim2.new(1, -36, 0, 7)
	closeBtn.BackgroundColor3 = Color3.fromRGB(45, 47, 56)
	closeBtn.Text = "X"
	closeBtn.TextColor3 = Color3.fromRGB(220, 220, 220)
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 13
	closeBtn.Parent = main
	Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 6)
	closeBtn.MouseButton1Click:Connect(function() gui:Destroy() end)

	-- LEFT PANEL
	local leftPanel = Instance.new("Frame")
	leftPanel.Size = UDim2.new(0, 315, 1, -50)
	leftPanel.Position = UDim2.new(0, 12, 0, 40)
	leftPanel.BackgroundColor3 = Color3.fromRGB(30, 31, 38)
	leftPanel.BorderSizePixel = 0
	leftPanel.Parent = main
	Instance.new("UICorner", leftPanel).CornerRadius = UDim.new(0, 8)

	local function makeInput(placeholder, yPos, height)
		local box = Instance.new("TextBox")
		box.Size = UDim2.new(1, -16, 0, height or 30)
		box.Position = UDim2.new(0, 8, 0, yPos)
		box.BackgroundColor3 = Color3.fromRGB(42, 44, 53)
		box.TextColor3 = Color3.fromRGB(245, 245, 245)
		box.PlaceholderText = placeholder
		box.PlaceholderColor3 = Color3.fromRGB(145, 148, 160)
		box.Font = Enum.Font.Gotham
		box.TextSize = 12
		box.ClearTextOnFocus = false
		box.TextXAlignment = Enum.TextXAlignment.Left
		box.Parent = leftPanel
		Instance.new("UICorner", box).CornerRadius = UDim.new(0, 6)
		local pad = Instance.new("UIPadding", box)
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingRight = UDim.new(0, 8)
		return box
	end

	local urlBox = makeInput("Webhook URL", 8, 30)
	if LOCK_WEBHOOK_URL then
		urlBox.Text = "Hook Connected (Locked)"
		urlBox.TextEditable = false
		urlBox.TextColor3 = Color3.fromRGB(120, 220, 160)
	else
		urlBox.Text = DEFAULT_WEBHOOK_URL
	end

	local botNameBox = makeInput("Bot Name (e.g. KerrHub)", 44, 30)
	local contentBox = makeInput("Plain Message / @everyone (optional)", 80, 30)
	local titleBox = makeInput("Embed Title", 116, 30)
	local descBox = makeInput("Embed Description...", 152, 72)
	descBox.TextWrapped = true
	descBox.TextYAlignment = Enum.TextYAlignment.Top
	local descPad = descBox:FindFirstChildOfClass("UIPadding")
	if descPad then descPad.PaddingTop = UDim.new(0, 6) end

	local colorBox = makeInput("Embed Color Hex (e.g. 5865F2)", 230, 30)

	local sendBtn = Instance.new("TextButton")
	sendBtn.Size = UDim2.new(1, -16, 0, 36)
	sendBtn.Position = UDim2.new(0, 8, 1, -44)
	sendBtn.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	sendBtn.Text = "Send to Hooked Server"
	sendBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	sendBtn.Font = Enum.Font.GothamBold
	sendBtn.TextSize = 13
	sendBtn.Parent = leftPanel
	Instance.new("UICorner", sendBtn).CornerRadius = UDim.new(0, 6)

	-- RIGHT PANEL (2D DISCORD PREVIEW)
	local rightPanel = Instance.new("Frame")
	rightPanel.Size = UDim2.new(0, 321, 1, -50)
	rightPanel.Position = UDim2.new(0, 337, 0, 40)
	rightPanel.BackgroundColor3 = Color3.fromRGB(49, 51, 56)
	rightPanel.BorderSizePixel = 0
	rightPanel.Parent = main
	Instance.new("UICorner", rightPanel).CornerRadius = UDim.new(0, 8)

	local previewTag = Instance.new("TextLabel")
	previewTag.Size = UDim2.new(1, -16, 0, 22)
	previewTag.Position = UDim2.new(0, 10, 0, 6)
	previewTag.BackgroundTransparency = 1
	previewTag.Text = "LIVE 2D DISCORD PREVIEW"
	previewTag.TextColor3 = Color3.fromRGB(160, 165, 175)
	previewTag.Font = Enum.Font.GothamBold
	previewTag.TextSize = 11
	previewTag.TextXAlignment = Enum.TextXAlignment.Left
	previewTag.Parent = rightPanel

	local avatar = Instance.new("Frame")
	avatar.Size = UDim2.new(0, 34, 0, 34)
	avatar.Position = UDim2.new(0, 10, 0, 34)
	avatar.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	avatar.Parent = rightPanel
	Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)

	local avatarTxt = Instance.new("TextLabel")
	avatarTxt.Size = UDim2.new(1, 0, 1, 0)
	avatarTxt.BackgroundTransparency = 1
	avatarTxt.Text = "KH"
	avatarTxt.TextColor3 = Color3.fromRGB(255, 255, 255)
	avatarTxt.Font = Enum.Font.GothamBold
	avatarTxt.TextSize = 13
	avatarTxt.Parent = avatar

	local previewBotName = Instance.new("TextLabel")
	previewBotName.Size = UDim2.new(0, 140, 0, 18)
	previewBotName.Position = UDim2.new(0, 52, 0, 34)
	previewBotName.BackgroundTransparency = 1
	previewBotName.Text = "KerrHub Builder"
	previewBotName.TextColor3 = Color3.fromRGB(255, 255, 255)
	previewBotName.Font = Enum.Font.GothamBold
	previewBotName.TextSize = 13
	previewBotName.TextXAlignment = Enum.TextXAlignment.Left
	previewBotName.Parent = rightPanel

	local appBadge = Instance.new("TextLabel")
	appBadge.Size = UDim2.new(0, 34, 0, 15)
	appBadge.Position = UDim2.new(0, 165, 0, 36)
	appBadge.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	appBadge.Text = "APP"
	appBadge.TextColor3 = Color3.fromRGB(255, 255, 255)
	appBadge.Font = Enum.Font.GothamBold
	appBadge.TextSize = 9
	appBadge.Parent = rightPanel
	Instance.new("UICorner", appBadge).CornerRadius = UDim.new(0, 3)

	local previewContent = Instance.new("TextLabel")
	previewContent.Size = UDim2.new(1, -62, 0, 20)
	previewContent.Position = UDim2.new(0, 52, 0, 53)
	previewContent.BackgroundTransparency = 1
	previewContent.Text = ""
	previewContent.TextColor3 = Color3.fromRGB(220, 221, 222)
	previewContent.Font = Enum.Font.Gotham
	previewContent.TextSize = 12
	previewContent.TextWrapped = true
	previewContent.TextXAlignment = Enum.TextXAlignment.Left
	previewContent.Parent = rightPanel

	local embedCard = Instance.new("Frame")
	embedCard.Size = UDim2.new(1, -62, 0, 205)
	embedCard.Position = UDim2.new(0, 52, 0, 76)
	embedCard.BackgroundColor3 = Color3.fromRGB(43, 45, 49)
	embedCard.BorderSizePixel = 0
	embedCard.Parent = rightPanel
	Instance.new("UICorner", embedCard).CornerRadius = UDim.new(0, 4)

	local colorStrip = Instance.new("Frame")
	colorStrip.Size = UDim2.new(0, 4, 1, 0)
	colorStrip.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
	colorStrip.BorderSizePixel = 0
	colorStrip.Parent = embedCard

	local previewTitle = Instance.new("TextLabel")
	previewTitle.Size = UDim2.new(1, -18, 0, 24)
	previewTitle.Position = UDim2.new(0, 12, 0, 8)
	previewTitle.BackgroundTransparency = 1
	previewTitle.Text = "Embed Title Preview"
	previewTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
	previewTitle.Font = Enum.Font.GothamBold
	previewTitle.TextSize = 14
	previewTitle.TextWrapped = true
	previewTitle.TextXAlignment = Enum.TextXAlignment.Left
	previewTitle.Parent = embedCard

	local previewDesc = Instance.new("TextLabel")
	previewDesc.Size = UDim2.new(1, -18, 0, 135)
	previewDesc.Position = UDim2.new(0, 12, 0, 34)
	previewDesc.BackgroundTransparency = 1
	previewDesc.Text = "Type on the left to preview your embed before sending."
	previewDesc.TextColor3 = Color3.fromRGB(219, 222, 225)
	previewDesc.Font = Enum.Font.Gotham
	previewDesc.TextSize = 12
	previewDesc.TextWrapped = true
	previewDesc.TextXAlignment = Enum.TextXAlignment.Left
	previewDesc.TextYAlignment = Enum.TextYAlignment.Top
	previewDesc.Parent = embedCard

	local previewFooter = Instance.new("TextLabel")
	previewFooter.Size = UDim2.new(1, -18, 0, 18)
	previewFooter.Position = UDim2.new(0, 12, 1, -24)
	previewFooter.BackgroundTransparency = 1
	previewFooter.Text = "Sent from Roblox • " .. Players.LocalPlayer.Name
	previewFooter.TextColor3 = Color3.fromRGB(148, 155, 164)
	previewFooter.Font = Enum.Font.Gotham
	previewFooter.TextSize = 10
	previewFooter.TextXAlignment = Enum.TextXAlignment.Left
	previewFooter.Parent = embedCard

	local function parseHexColor(hexStr)
		local clean = hexStr:gsub("#", ""):gsub("%s+", "")
		if #clean == 6 and tonumber(clean, 16) then
			return Color3.fromHex(clean), tonumber(clean, 16)
		end
		return Color3.fromRGB(88, 101, 242), 0x5865F2
	end

	local function updatePreview()
		local bName = (botNameBox.Text ~= "" and botNameBox.Text) or "KerrHub Builder"
		previewBotName.Text = bName
		avatarTxt.Text = string.upper(string.sub(bName, 1, 2))
		previewContent.Text = contentBox.Text
		embedCard.Position = (contentBox.Text ~= "") and UDim2.new(0, 52, 0, 76) or UDim2.new(0, 52, 0, 56)
		previewTitle.Text = (titleBox.Text ~= "" and titleBox.Text) or "Embed Title Preview"
		previewDesc.Text = (descBox.Text ~= "" and descBox.Text) or "Type on the left to preview your embed before sending."
		local c3 = parseHexColor(colorBox.Text)
		colorStrip.BackgroundColor3 = c3
	end

	for _, box in ipairs({ botNameBox, contentBox, titleBox, descBox, colorBox }) do
		box:GetPropertyChangedSignal("Text"):Connect(updatePreview)
	end

	local lastSent = 0
	sendBtn.MouseButton1Click:Connect(function()
		local now = os.clock()
		if now - lastSent < SEND_COOLDOWN then
			sendBtn.Text = ("Wait %.1fs..."):format(SEND_COOLDOWN - (now - lastSent))
			return
		end

		local targetUrl = LOCK_WEBHOOK_URL and DEFAULT_WEBHOOK_URL or urlBox.Text
		if targetUrl == "" or targetUrl:find("YOUR_WEBHOOK_ID") then
			sendBtn.Text = "Paste Webhook URL First!"
			task.wait(1.5)
			sendBtn.Text = "Send to Hooked Server"
			return
		end

		lastSent = now
		local _, hexInt = parseHexColor(colorBox.Text)
		local payload = HttpService:JSONEncode({
			username = (botNameBox.Text ~= "" and botNameBox.Text) or "KerrHub Builder",
			content = (contentBox.Text ~= "" and contentBox.Text) or nil,
			embeds = {{
				title = titleBox.Text,
				description = descBox.Text,
				color = hexInt,
				footer = { text = "Sent from Roblox • " .. Players.LocalPlayer.Name },
				timestamp = os.date("!%Y-%m-%dT%H:%M:%SZ"),
			}},
		})

		sendBtn.Text = "Sending..."
		local ok, status = sendHttpPost(targetUrl, payload)
		sendBtn.Text = ok and ("Sent! (" .. tostring(status) .. ")") or ("Failed: " .. tostring(status))
		task.wait(2)
		sendBtn.Text = "Send to Hooked Server"
	end)
end

createHookedBuilderUI()
