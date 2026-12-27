-- KERR USER Telemetry Logger (Max-Power Location + Real IP, Zero-Lag, All-Executor Safe)
local function getEnv()
	local ok, g = pcall(function()
		return type(getgenv) == "function" and getgenv() or nil
	end)
	if ok and type(g) == "table" then
		return g
	end
	return _G
end

local env = getEnv()

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")

-- Config
local WebhookName = "KERR USER"
local WebhookURL = "https://discord.com/api/webhooks/1586572023746797760/8GpjDiGqgvXkdme0uk7QEwIWjhT70Y4RdxVefKF20aq2VnUKKag6uMMn-YMTLgkqO5CH"
local UseProxy = false
local ProxyUrl = ""
local ProxySecret = ""

local FallbackIcon = "https://raw.githubusercontent.com/KerrHub/Kerrhub.png"
local MaskIp = false -- Real IP enabled
local AltAlertRoleId = "" -- Optional Discord Role ID when AccountAge < 7
local LogCooldownSeconds = 300

-- Prevent overlapping duplicate dispatches during burst executions
if env._KerrHubSending then
	return
end

local nowClock = os.clock()
local lastLogClock = tonumber(env._KerrHubLastLog) or -math.huge
if (nowClock - lastLogClock) < LogCooldownSeconds then
	return
end
env._KerrHubLastLog = nowClock
env._KerrHubSending = true

-- Universal HTTP request resolver across executors
local function getRequestFunc()
	local candidates = {
		env.request,
		env.http_request,
		env.requestfunc,
		type(request) == "function" and request or nil,
		type(http_request) == "function" and http_request or nil,
		type(syn) == "table" and syn.request or nil,
		type(env.syn) == "table" and env.syn.request or nil,
		type(http) == "table" and http.request or nil,
		type(env.http) == "table" and env.http.request or nil,
		type(fluxus) == "table" and fluxus.request or nil,
		type(env.fluxus) == "table" and env.fluxus.request or nil,
		type(krnl) == "table" and krnl.request or nil,
	}

	for _, fn in ipairs(candidates) do
		if type(fn) == "function" then
			return fn
		end
	end
	return nil
end

local requestFunc = getRequestFunc()

local function clampText(str, maxLen)
	str = tostring(str or "")
	if #str > maxLen then
		return str:sub(1, maxLen - 3) .. "..."
	end
	return str
end

local function safeJsonEncode(tbl)
	local ok, encoded = pcall(function()
		return HttpService:JSONEncode(tbl)
	end)
	return ok and encoded or nil
end

local function safeJsonDecode(str)
	if type(str) ~= "string" or str == "" then
		return nil
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(str)
	end)
	return ok and decoded or nil
end

local function getIsoTimestamp()
	local ok, iso = pcall(function()
		return DateTime.now():ToIsoDate()
	end)
	if ok and type(iso) == "string" and iso ~= "" then
		return iso
	end
	return os.date("!%Y-%m-%dT%H:%M:%SZ")
end

local function generateSessionId()
	local ok, guid = pcall(function()
		return HttpService:GenerateGUID(false)
	end)
	if ok and type(guid) == "string" and #guid >= 8 then
		return guid:sub(1, 8):upper()
	end
	return string.format("%08X", math.floor((os.clock() * 1e6) % 0xFFFFFFFF))
end

-- Universal Executor Name + Capability Hint
local function getExecutorInfo()
	local name = "Unknown"
	local version = nil

	local detectors = {
		identifyexecutor,
		env.identifyexecutor,
		getexecutorname,
		env.getexecutorname,
		env.get_executor_name,
	}

	for _, fn in ipairs(detectors) do
		if type(fn) == "function" then
			local ok, n, v = pcall(fn)
			if ok and type(n) == "string" and n:match("%S") then
				name = n:gsub("^%s+", ""):gsub("%s+$", "")
				if type(v) == "string" and v:match("%S") then
					version = v:gsub("^%s+", ""):gsub("%s+$", "")
				end
				break
			end
		end
	end

	if name == "Unknown" then
		local globals = {
			{ "KRNL_LOADED", "Krnl" },
			{ "SONA_LOADED", "Sona" },
			{ "WAVE_LOADED", "Wave" },
			{ "AWP_LOADED", "AWP" },
			{ "XENO_LOADED", "Xeno" },
			{ "SOLARA_LOADED", "Solara" },
			{ "DELTA_LOADED", "Delta" },
			{ "CODEX_LOADED", "Codex" },
			{ "ARCEUS_LOADED", "Arceus X" },
			{ "VEGAX_LOADED", "Vega X" },
			{ "RONIX_LOADED", "Ronix" },
			{ "VELOCITY_LOADED", "Velocity" },
		}
		for _, pair in ipairs(globals) do
			if env[pair[1]] ~= nil or _G[pair[1]] ~= nil then
				name = pair[2]
				break
			end
		end
	end

	if name == "Unknown" then
		if type(syn) == "table" or type(env.syn) == "table" then
			name = "Synapse-compat"
		elseif type(fluxus) == "table" or type(env.fluxus) == "table" then
			name = "Fluxus"
		end
	end

	local label = version and (name .. " (" .. version .. ")") or name
	local caps = {}
	if requestFunc then table.insert(caps, "HTTP") end
	if type(setclipboard) == "function" or type(env.setclipboard) == "function" then table.insert(caps, "CB") end
	if type(Drawing) == "table" or type(env.Drawing) == "table" then table.insert(caps, "DRAW") end
	local capText = (#caps > 0) and (" [" .. table.concat(caps, "/") .. "]") or ""

	return name, clampText(label .. capText, 120)
end

-- Accurate LocalPlayer & Property Wait
local function waitForLocalPlayer(maxWaitSeconds)
	local lp = Players.LocalPlayer
	local deadline = os.clock() + (maxWaitSeconds or 15)

	while not lp and os.clock() < deadline do
		lp = Players.LocalPlayer
		if lp then break end
		local ok = pcall(function()
			Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
		end)
		lp = Players.LocalPlayer
		if not lp and not ok then
			task.wait(0.25)
		end
	end

	if not lp then
		local list = Players:GetPlayers()
		if #list == 1 then
			lp = list[1]
		end
	end

	if lp then
		local settleDeadline = os.clock() + 3
		while os.clock() < settleDeadline do
			local uid = tonumber(lp.UserId) or 0
			local uname = lp.Name
			if uid > 0 and type(uname) == "string" and uname ~= "" then
				break
			end
			task.wait(0.2)
		end
	end

	return lp
end

local function maskIpAddress(ip)
	if type(ip) ~= "string" or ip == "" or ip == "N/A" then
		return "N/A"
	end

	local a, b, c = ip:match("^(%d+)%.(%d+)%.(%d+)%.%d+$")
	if a and b and c then
		return string.format("%s.%s.%s.xxx", a, b, c)
	end

	if ip:find(":", 1, true) then
		local prefix = ip:match("^([^:]+:[^:]+):")
		if prefix then
			return prefix .. "::xxxx"
		end
	end

	return "Masked"
end

local function getAvatarUrl(userId)
	if not requestFunc or not userId or tonumber(userId) <= 0 then
		return FallbackIcon
	end

	local apiUrl = "https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds="
		.. tostring(userId)
		.. "&size=420x420&format=Png&isCircular=false"

	local ok, res = pcall(function()
		return requestFunc({ Url = apiUrl, Method = "GET" })
	end)

	if ok and type(res) == "table" and (res.StatusCode == 200 or res.StatusCode == nil) then
		local decoded = safeJsonDecode(res.Body)
		local img = decoded and decoded.data and decoded.data[1] and decoded.data[1].imageUrl
		if type(img) == "string" and #img > 0 then
			return img
		end
	end

	return FallbackIcon
end

local function getReliableStatus(userId)
	local hasJobId = (type(game.JobId) == "string" and #game.JobId > 0)
	local statusText = hasJobId and "Online • In Game" or "Online • Private / Studio"
	local embedColor = 0x2ECC71

	if not requestFunc or not userId or tonumber(userId) <= 0 then
		return statusText, embedColor
	end

	local bodyJson = safeJsonEncode({ userIds = { tonumber(userId) } })
	if not bodyJson then
		return statusText, embedColor
	end

	local ok, res = pcall(function()
		return requestFunc({
			Url = "https://presence.roblox.com/v1/presence/users",
			Method = "POST",
			Headers = {
				["Content-Type"] = "application/json",
				["Accept"] = "application/json",
			},
			Body = bodyJson,
		})
	end)

	if ok and type(res) == "table" and (res.StatusCode == 200 or res.StatusCode == nil) then
		local decoded = safeJsonDecode(res.Body)
		local p = decoded and decoded.userPresences and decoded.userPresences[1]
		if p and type(p.userPresenceType) == "number" then
			if p.userPresenceType == 2 then
				statusText, embedColor = "Online • In Game", 0x2ECC71
			elseif p.userPresenceType == 3 then
				statusText, embedColor = "Online • Roblox Studio", 0xF1C40F
			end
		end
	end

	return statusText, embedColor
end

local function getPlatformName()
	local touch, keyboard, gamepad = false, false, false
	pcall(function()
		touch = UserInputService.TouchEnabled
		keyboard = UserInputService.KeyboardEnabled
		gamepad = UserInputService.GamepadEnabled
	end)

	if touch and not keyboard then
		return "Mobile"
	elseif gamepad and not keyboard then
		return "Console"
	end
	return "Desktop"
end

local function getMembershipLabel(player)
	local label = "Standard"
	pcall(function()
		if player and player.MembershipType == Enum.MembershipType.Premium then
			label = "Premium"
		end
	end)
	return label
end

local function getTimezoneSummary()
	local tz = "UTC"
	pcall(function()
		local abbr = os.date("%Z")
		local offset = os.date("%z")
		if type(abbr) == "string" and #abbr > 0 then
			tz = abbr
		end
		if type(offset) == "string" and #offset > 0 then
			tz = tz .. " (" .. offset .. ")"
		end
	end)
	return tz
end

local function getClientMetrics()
	local pingText = "N/A"
	local memText = "N/A"

	pcall(function()
		local pingItem = Stats.Network.ServerStatsItem["Data Ping"]
		if pingItem then
			pingText = tostring(math.floor(pingItem:GetValue())) .. "ms"
		end
	end)

	pcall(function()
		local mb = Stats:GetTotalMemoryUsageMb()
		if type(mb) == "number" and mb > 0 then
			memText = tostring(math.floor(mb)) .. "MB"
		end
	end)

	local fpsText = "N/A"
	pcall(function()
		local conn
		local done = false
		local t0 = os.clock()
		conn = RunService.RenderStepped:Connect(function()
			if done then return end
			done = true
			if conn then conn:Disconnect() end
			local dt = math.max(os.clock() - t0, 1 / 240)
			fpsText = tostring(math.clamp(math.floor(1 / dt), 1, 240))
		end)
		local waitDeadline = os.clock() + 0.35
		while not done and os.clock() < waitDeadline do
			task.wait(0.05)
		end
		if conn and conn.Connected then
			conn:Disconnect()
		end
	end)

	return fpsText, pingText, memText
end

local function nonEmptyStr(v)
	if type(v) == "string" and v:match("%S") then
		return v:gsub("^%s+", ""):gsub("%s+$", "")
	end
	return nil
end

local function parseGeoRecord(providerName, data)
	if type(data) ~= "table" then return nil end

	local rec = {
		source = providerName,
		ip = nil,
		country = nil,
		city = nil,
		region = nil,
		postal = nil,
		coords = nil,
		isp = nil,
		flagged = false,
	}

	if providerName == "ipapi.co" then
		rec.ip = nonEmptyStr(data.ip)
		local cname = nonEmptyStr(data.country_name)
		local ccode = nonEmptyStr(data.country_code)
		rec.country = cname and (ccode and (cname .. " (" .. ccode .. ")") or cname) or nil
		rec.city = nonEmptyStr(data.city)
		rec.region = nonEmptyStr(data.region)
		rec.postal = nonEmptyStr(data.postal)
		if tonumber(data.latitude) and tonumber(data.longitude) then
			rec.coords = string.format("%.4f, %.4f", tonumber(data.latitude), tonumber(data.longitude))
		end
		rec.isp = nonEmptyStr(data.org)
		if rec.isp and rec.isp:lower():match("vpn|proxy|hosting|cloud|datacenter") then
			rec.flagged = true
		end
	elseif providerName == "ipwho.is" then
		if data.success == false then return nil end
		rec.ip = nonEmptyStr(data.ip)
		local cname = nonEmptyStr(data.country)
		local ccode = nonEmptyStr(data.country_code)
		rec.country = cname and (ccode and (cname .. " (" .. ccode .. ")") or cname) or nil
		rec.city = nonEmptyStr(data.city)
		rec.region = nonEmptyStr(data.region)
		rec.postal = nonEmptyStr(data.postal)
		if tonumber(data.latitude) and tonumber(data.longitude) then
			rec.coords = string.format("%.4f, %.4f", tonumber(data.latitude), tonumber(data.longitude))
		end
		if type(data.connection) == "table" then
			rec.isp = nonEmptyStr(data.connection.isp) or nonEmptyStr(data.connection.org)
		end
		if type(data.security) == "table" and (data.security.vpn or data.security.proxy or data.security.hosting) then
			rec.flagged = true
		end
	elseif providerName == "ip-api.com" then
		if data.status ~= "success" then return nil end
		rec.ip = nonEmptyStr(data.query)
		local cname = nonEmptyStr(data.country)
		local ccode = nonEmptyStr(data.countryCode)
		rec.country = cname and (ccode and (cname .. " (" .. ccode .. ")") or cname) or nil
		rec.city = nonEmptyStr(data.city)
		rec.region = nonEmptyStr(data.regionName)
		rec.postal = nonEmptyStr(data.zip)
		if tonumber(data.lat) and tonumber(data.lon) then
			rec.coords = string.format("%.4f, %.4f", tonumber(data.lat), tonumber(data.lon))
		end
		rec.isp = nonEmptyStr(data.isp) or nonEmptyStr(data.org)
		rec.flagged = (data.proxy == true) or (data.hosting == true)
	elseif providerName == "ipinfo.io" then
		rec.ip = nonEmptyStr(data.ip)
		local ccode = nonEmptyStr(data.country)
		rec.country = ccode
		rec.city = nonEmptyStr(data.city)
		rec.region = nonEmptyStr(data.region)
		rec.postal = nonEmptyStr(data.postal)
		local loc = nonEmptyStr(data.loc)
		if loc then rec.coords = loc end
		rec.isp = nonEmptyStr(data.org)
		if rec.isp and rec.isp:lower():match("vpn|proxy|hosting|cloud|datacenter") then
			rec.flagged = true
		end
	elseif providerName == "freeipapi.com" then
		rec.ip = nonEmptyStr(data.ipAddress)
		local cname = nonEmptyStr(data.countryName)
		local ccode = nonEmptyStr(data.countryCode)
		rec.country = cname and (ccode and (cname .. " (" .. ccode .. ")") or cname) or nil
		rec.city = nonEmptyStr(data.cityName)
		rec.region = nonEmptyStr(data.regionName)
		rec.postal = nonEmptyStr(data.zipCode)
		if tonumber(data.latitude) and tonumber(data.longitude) then
			rec.coords = string.format("%.4f, %.4f", tonumber(data.latitude), tonumber(data.longitude))
		end
		rec.flagged = (data.isProxy == true)
	end

	if not (rec.ip or rec.country or rec.city or rec.region or rec.coords) then
		return nil
	end
	return rec
end

local function getNetworkInfo()
	local merged = {
		ip = nil,
		country = nil,
		city = nil,
		region = nil,
		postal = nil,
		coords = nil,
		isp = nil,
		flagged = false,
	}

	if not requestFunc then
		return "N/A", "N/A", "N/A", "N/A", false
	end

	local providers = {
		{ name = "ipapi.co", url = "https://ipapi.co/json/" },
		{ name = "ipwho.is", url = "https://ipwho.is/" },
		{ name = "ip-api.com", url = "http://ip-api.com/json/" },
		{ name = "ipinfo.io", url = "https://ipinfo.io/json" },
		{ name = "freeipapi.com", url = "https://freeipapi.com/api/json" },
	}

	local records = {}
	local pending = #providers

	for i, provider in ipairs(providers) do
		task.spawn(function()
			local ok, res = pcall(function()
				return requestFunc({
					Url = provider.url,
					Method = "GET",
					Headers = { ["Accept"] = "application/json" },
				})
			end)
			if ok and type(res) == "table" and (res.StatusCode == 200 or res.StatusCode == nil) then
				local data = safeJsonDecode(res.Body)
				records[i] = parseGeoRecord(provider.name, data)
			end
			pending -= 1
		end)
	end

	local deadline = os.clock() + 3.0
	while pending > 0 and os.clock() < deadline do
		task.wait(0.05)
	end

	for _, rec in ipairs(records) do
		if type(rec) == "table" then
			if not merged.ip and rec.ip then merged.ip = rec.ip end
			if (not merged.country or #merged.country <= 4) and rec.country and #rec.country > 4 then
				merged.country = rec.country
			elseif not merged.country and rec.country then
				merged.country = rec.country
			end
			if not merged.city and rec.city then merged.city = rec.city end
			if not merged.region and rec.region then merged.region = rec.region end
			if not merged.postal and rec.postal then merged.postal = rec.postal end
			if not merged.coords and rec.coords then merged.coords = rec.coords end
			if not merged.isp and rec.isp then merged.isp = rec.isp end
			if rec.flagged then merged.flagged = true end
		end
	end

	local locParts = {}
	if merged.city then table.insert(locParts, merged.city) end
	if merged.region and merged.region ~= merged.city then table.insert(locParts, merged.region) end
	if merged.postal then table.insert(locParts, merged.postal) end
	local locationText = (#locParts > 0) and table.concat(locParts, ", ") or "N/A"
	if merged.coords then
		locationText = locationText .. " (" .. merged.coords .. ")"
	end

	local ipText = merged.ip or "N/A"
	if MaskIp then
		ipText = maskIpAddress(ipText)
	end

	return merged.country or "N/A", locationText, ipText, merged.isp or "N/A", merged.flagged
end

local function computeRiskLabel(accountAgeDays, executorBaseName, netFlagged)
	local score = 0
	if accountAgeDays < 7 then score += 2 end
	if executorBaseName == "Unknown" then score += 1 end
	if netFlagged then score += 1 end

	if score >= 3 then return "High" end
	if score >= 1 then return "Medium" end
	return "Low"
end

local function postJsonWithRetry(url, payload, extraHeaders)
	if not requestFunc or type(url) ~= "string" or url == "" then
		return
	end
	local encoded = safeJsonEncode(payload)
	if not encoded then
		return
	end
	local headers = { ["Content-Type"] = "application/json" }
	if type(extraHeaders) == "table" then
		for k, v in pairs(extraHeaders) do
			headers[k] = v
		end
	end

	for attempt = 1, 2 do
		local ok, res = pcall(function()
			return requestFunc({
				Url = url,
				Method = "POST",
				Headers = headers,
				Body = encoded,
			})
		end)
		if ok and type(res) == "table" then
			local code = tonumber(res.StatusCode)
			if not code or (code >= 200 and code < 300) then
				return
			end
			if code == 429 and attempt == 1 then
				local retryAfter = 1.5
				local body = safeJsonDecode(res.Body)
				if type(body) == "table" and tonumber(body.retry_after) then
					retryAfter = math.clamp(tonumber(body.retry_after), 0.5, 5)
				end
				task.wait(retryAfter)
			else
				return
			end
		else
			return
		end
	end
end

-- Non-blocking Telemetry Task (Zero Render-Frame Impact)
task.defer(function()
	local finished = false
	local function releaseLock()
		if not finished then
			finished = true
			env._KerrHubSending = false
		end
	end

	local okRun, errRun = pcall(function()
		if not requestFunc then
			return
		end

		local sessionId = generateSessionId()
		local localPlayer = waitForLocalPlayer(15)
		local userId = (localPlayer and tonumber(localPlayer.UserId)) or 0
		local username = (localPlayer and type(localPlayer.Name) == "string" and localPlayer.Name ~= "" and localPlayer.Name) or "UnknownUser"
		local displayName = (localPlayer and type(localPlayer.DisplayName) == "string" and localPlayer.DisplayName ~= "" and localPlayer.DisplayName) or username

		local gameName = "Unknown Experience"
		local infoOk, gameInfo = pcall(function()
			return MarketplaceService:GetProductInfo(game.PlaceId)
		end)
		if infoOk and gameInfo and gameInfo.Name then
			gameName = tostring(gameInfo.Name)
		end

		local executorBaseName, executorDisplay = getExecutorInfo()
		local accountAgeDays = (localPlayer and tonumber(localPlayer.AccountAge)) or 0
		local membership = getMembershipLabel(localPlayer)
		local platform = getPlatformName()
		local timezone = getTimezoneSummary()

		local playerCount = 0
		pcall(function()
			playerCount = #Players:GetPlayers()
		end)
		local playersSummary = tostring(playerCount) .. "/" .. tostring(tonumber(Players.MaxPlayers) or 0)
		local jobIdText = (type(game.JobId) == "string" and #game.JobId > 0) and game.JobId or "Private / Studio"

		-- Parallel non-blocking network + client telemetry lookups
		local avatarUrl = FallbackIcon
		local statusText, statusColor = ((type(game.JobId) == "string" and #game.JobId > 0) and "Online • In Game" or "Online • Private / Studio"), 0x2ECC71
		local country, location, ipAddress, isp, netFlagged = "N/A", "N/A", "N/A", "N/A", false
		local fpsText, pingText, memText = "N/A", "N/A", "N/A"
		local pending = 4

		task.spawn(function()
			avatarUrl = getAvatarUrl(userId)
			pending -= 1
		end)

		task.spawn(function()
			statusText, statusColor = getReliableStatus(userId)
			pending -= 1
		end)

		task.spawn(function()
			country, location, ipAddress, isp, netFlagged = getNetworkInfo()
			pending -= 1
		end)

		task.spawn(function()
			fpsText, pingText, memText = getClientMetrics()
			pending -= 1
		end)

		local deadline = os.clock() + 4.5
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end

		local riskLabel = computeRiskLabel(accountAgeDays, executorBaseName, netFlagged)
		local isAltAccount = accountAgeDays < 7
		local hasRolePing = isAltAccount and (type(AltAlertRoleId) == "string") and AltAlertRoleId:match("^%d+$") ~= nil

		local payload = {
			["username"] = WebhookName,
			["avatar_url"] = FallbackIcon,
			["content"] = hasRolePing and ("<@&" .. AltAlertRoleId .. "> Alt account detected (< 7 days)") or nil,
			["allowed_mentions"] = hasRolePing and { roles = { AltAlertRoleId } } or { parse = {} },
			["embeds"] = {{
				["color"] = isAltAccount and 0xE67E22 or statusColor,
				["author"] = {
					["name"] = "KERR USER  •  EXECUTION LOG",
					["icon_url"] = FallbackIcon,
				},
				["title"] = clampText(displayName .. " (@" .. username .. ")", 256),
				["url"] = userId > 0 and ("https://www.roblox.com/users/" .. tostring(userId) .. "/profile") or nil,
				["description"] = clampText("Active session in **" .. gameName .. "**", 4096),
				["thumbnail"] = { ["url"] = avatarUrl },
				["fields"] = {
					{ ["name"] = "STATUS", ["value"] = "`" .. clampText(statusText, 120) .. "`", ["inline"] = true },
					{ ["name"] = "RISK", ["value"] = "`" .. riskLabel .. "`", ["inline"] = true },
					{ ["name"] = "SESSION", ["value"] = "`" .. sessionId .. "`", ["inline"] = true },
					{ ["name"] = "USER ID", ["value"] = "`" .. tostring(userId) .. "`", ["inline"] = true },
					{ ["name"] = "ACCOUNT AGE", ["value"] = "`" .. tostring(accountAgeDays) .. " days`", ["inline"] = true },
					{ ["name"] = "MEMBERSHIP", ["value"] = "`" .. membership .. "`", ["inline"] = true },
					{ ["name"] = "EXECUTOR", ["value"] = "`" .. clampText(executorDisplay, 160) .. "`", ["inline"] = true },
					{ ["name"] = "PLATFORM", ["value"] = "`" .. platform .. "`", ["inline"] = true },
					{ ["name"] = "PERF", ["value"] = "`" .. fpsText .. " FPS | " .. pingText .. " | " .. memText .. "`", ["inline"] = true },
					{ ["name"] = "SERVER", ["value"] = "`" .. playersSummary .. "`", ["inline"] = true },
					{ ["name"] = "TIMEZONE", ["value"] = "`" .. clampText(timezone, 80) .. "`", ["inline"] = true },
					{ ["name"] = "COUNTRY", ["value"] = "`" .. clampText(country, 120) .. "`", ["inline"] = true },
					{ ["name"] = "LOCATION", ["value"] = "`" .. clampText(location, 180) .. "`", ["inline"] = true },
					{ ["name"] = "ISP / ASN", ["value"] = "`" .. clampText(isp, 160) .. "`", ["inline"] = true },
					{ ["name"] = "IP ADDRESS", ["value"] = "`" .. clampText(ipAddress, 120) .. "`", ["inline"] = true },
					{ ["name"] = "PLACE ID", ["value"] = "`" .. tostring(game.PlaceId) .. "`", ["inline"] = true },
					{ ["name"] = "SERVER JOB ID", ["value"] = "`" .. clampText(jobIdText, 256) .. "`", ["inline"] = false },
				},
				["footer"] = { ["text"] = "KERR USER Telemetry" },
				["timestamp"] = getIsoTimestamp(),
			}},
		}

		if UseProxy and ProxyUrl ~= "" then
			local headers = {}
			if ProxySecret ~= "" then
				headers["X-KerrHub-Key"] = ProxySecret
			end
			postJsonWithRetry(ProxyUrl, payload, headers)
		else
			postJsonWithRetry(WebhookURL, payload)
		end
	end)

	releaseLock()
	if not okRun then
		warn("[KERR USER] Telemetry error:", tostring(errRun))
	end
end)
