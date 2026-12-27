-- KerrHub Telemetry + Dual-Loader Wrapper (Non-blocking, zero-stutter)
local env = (type(getgenv) == "function" and getgenv()) or _G

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local UserInputService = game:GetService("UserInputService")

-- Config
local WebhookURL = "https://discord.com/api/webhooks/1586572023746797760/8GpjDiGqgvXkdme0uk7QEwIWjhT70Y4RdxVefKF20aq2VnUKKag6uMMn-YMTLgkqO5CH"
local MiniWebhookURL = "https://discord.com/api/webhooks/1586673341086044203/74-Q89lEgiQwagtqeX3ijbJe6HA8c_Bbn8VQiiuHnzdyf-K9BAaGG-h5sX_bON4udfDs"
local ErrorWebhookURL = "" -- Optional separate webhook for loader failures
local UseProxy = false
local ProxyUrl = "" -- e.g. "https://kerrhub-proxy.example.workers.dev/log"
local ProxySecret = "" -- Sent as X-KerrHub-Key when UseProxy = true

local FallbackIcon = "https://raw.githubusercontent.com/KerrHub/Kerrhub.png"
local MaskIp = true
local AltAlertRoleId = "" -- Optional Discord Role ID when AccountAge < 7
local LogCooldownSeconds = 300 -- 5 min cooldown to prevent accidental spam

local Loaders = {
	{
		Name = "Loader 1 (KerrHub)",
		Url = "https://raw.githubusercontent.com/KerrHub/main.lua/refs/heads/main/Loader.lua",
	},
	{
		Name = "Loader 2 (LuaProtect)",
		Url = "https://cdn.luaprotect.dev/u/26a2f6/WSOVyqf6RDtU4TvO",
	},
}

local requestFunc = (syn and syn.request)
	or (http and http.request)
	or http_request
	or (fluxus and fluxus.request)
	or request

local function safeHttpGet(url)
	if type(game.HttpGet) == "function" then
		local ok, body = pcall(function()
			return game:HttpGet(url)
		end)
		if ok and type(body) == "string" and #body > 0 then
			return body
		end
	end
	if requestFunc then
		local ok, res = pcall(function()
			return requestFunc({ Url = url, Method = "GET" })
		end)
		if ok and res and (res.StatusCode == 200 or res.StatusCode == nil) and type(res.Body) == "string" and #res.Body > 0 then
			return res.Body
		end
	end
	return nil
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

local function fetchThumbnailUrl(endpoint, userId, size)
	if not requestFunc then
		return nil
	end

	local apiUrl = string.format(
		"https://thumbnails.roblox.com/v1/users/%s?userIds=%s&size=%s&format=Png&isCircular=false",
		endpoint,
		tostring(userId),
		size
	)

	local ok, res = pcall(function()
		return requestFunc({ Url = apiUrl, Method = "GET" })
	end)

	if ok and res and res.StatusCode == 200 and type(res.Body) == "string" then
		local decOk, decoded = pcall(function()
			return HttpService:JSONDecode(res.Body)
		end)
		local entry = decOk and decoded and decoded.data and decoded.data[1]
		if entry and entry.state == "Completed" and type(entry.imageUrl) == "string" and #entry.imageUrl > 0 then
			return entry.imageUrl
		end
	end

	return nil
end

local function getAvatarUrl(userId)
	return fetchThumbnailUrl("avatar-headshot", userId, "420x420") or FallbackIcon
end

local function getAvatarBannerUrl(userId)
	return fetchThumbnailUrl("avatar", userId, "720x480")
		or fetchThumbnailUrl("avatar-bust", userId, "420x420")
end

local function getReliableStatus(userId)
	local hasJobId = (type(game.JobId) == "string" and #game.JobId > 0)
	local statusText = hasJobId and "Online • In Game" or "Online • Private / Studio"
	local embedColor = 0x2ECC71

	if not requestFunc then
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
			Body = HttpService:JSONEncode({ userIds = { tonumber(userId) } }),
		})
	end)

	if ok and res and res.StatusCode == 200 and type(res.Body) == "string" then
		local decOk, decoded = pcall(function()
			return HttpService:JSONDecode(res.Body)
		end)
		local p = decOk and decoded and decoded.userPresences and decoded.userPresences[1]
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
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Mobile"
	elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		return "Console"
	end
	return "Desktop"
end

local function getMembershipLabel(player)
	local label = "Standard"
	pcall(function()
		if player.MembershipType == Enum.MembershipType.Premium then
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

local function getGameNameSafe()
	local gameName = "Unknown Experience"
	local infoOk, gameInfo = pcall(function()
		return MarketplaceService:GetProductInfo(game.PlaceId)
	end)
	if infoOk and gameInfo and gameInfo.Name then
		gameName = tostring(gameInfo.Name)
	end
	return gameName
end

local function parseIpApiCo(data)
	if type(data) ~= "table" then return nil end
	local ip = (type(data.ip) == "string" and #data.ip > 0) and data.ip or nil
	local country = nil
	if type(data.country_name) == "string" and #data.country_name > 0 then
		country = (type(data.country_code) == "string" and #data.country_code > 0)
			and (data.country_name .. " (" .. data.country_code .. ")")
			or data.country_name
	end
	local parts = {}
	if type(data.city) == "string" and #data.city > 0 then table.insert(parts, data.city) end
	if type(data.region) == "string" and #data.region > 0 then table.insert(parts, data.region) end
	local location = (#parts > 0) and table.concat(parts, ", ") or nil
	local flagged = false
	if type(data.org) == "string" and data.org:lower():match("vpn|proxy|hosting|cloud|datacenter") then
		flagged = true
	end
	if not ip and not country and not location then return nil end
	return country, location, ip, flagged
end

local function parseIpWhoIs(data)
	if type(data) ~= "table" or data.success == false then return nil end
	local ip = (type(data.ip) == "string" and #data.ip > 0) and data.ip or nil
	local country = nil
	if type(data.country) == "string" and #data.country > 0 then
		country = (type(data.country_code) == "string" and #data.country_code > 0)
			and (data.country .. " (" .. data.country_code .. ")")
			or data.country
	end
	local parts = {}
	if type(data.city) == "string" and #data.city > 0 then table.insert(parts, data.city) end
	if type(data.region) == "string" and #data.region > 0 then table.insert(parts, data.region) end
	local location = (#parts > 0) and table.concat(parts, ", ") or nil
	local flagged = false
	if type(data.security) == "table" and (data.security.vpn or data.security.proxy or data.security.hosting) then
		flagged = true
	end
	if not ip and not country and not location then return nil end
	return country, location, ip, flagged
end

local function parseIpApiCom(data)
	if type(data) ~= "table" or data.status ~= "success" then return nil end
	local ip = (type(data.query) == "string" and #data.query > 0) and data.query or nil
	local country = nil
	if type(data.country) == "string" and #data.country > 0 then
		country = (type(data.countryCode) == "string" and #data.countryCode > 0)
			and (data.country .. " (" .. data.countryCode .. ")")
			or data.country
	end
	local parts = {}
	if type(data.city) == "string" and #data.city > 0 then table.insert(parts, data.city) end
	if type(data.regionName) == "string" and #data.regionName > 0 then table.insert(parts, data.regionName) end
	local location = (#parts > 0) and table.concat(parts, ", ") or nil
	local flagged = (data.proxy == true) or (data.hosting == true)
	if not ip and not country and not location then return nil end
	return country, location, ip, flagged
end

local function getNetworkInfo()
	local ipAddress, country, location = "N/A", "N/A", "N/A"
	local flagged = false
	if not requestFunc then
		return country, location, ipAddress, flagged
	end

	local providers = {
		{ url = "https://ipapi.co/json/", parser = parseIpApiCo },
		{ url = "https://ipwho.is/", parser = parseIpWhoIs },
		{ url = "http://ip-api.com/json/", parser = parseIpApiCom },
	}

	for _, provider in ipairs(providers) do
		local ok, res = pcall(function()
			return requestFunc({
				Url = provider.url,
				Method = "GET",
				Headers = { ["Accept"] = "application/json" },
			})
		end)

		if ok and res and res.StatusCode == 200 and type(res.Body) == "string" then
			local decOk, data = pcall(function()
				return HttpService:JSONDecode(res.Body)
			end)
			if decOk then
				local c, l, ip, f = provider.parser(data)
				if c or l or ip then
					country = c or "N/A"
					location = l or "N/A"
					ipAddress = ip or "N/A"
					flagged = f == true
					break
				end
			end
		end
	end

	if MaskIp then
		ipAddress = maskIpAddress(ipAddress)
	end
	return country, location, ipAddress, flagged
end

local function computeRiskLabel(accountAgeDays, executorName, netFlagged)
	local score = 0
	if accountAgeDays < 7 then score += 2 end
	if executorName == "Unknown" then score += 1 end
	if netFlagged then score += 1 end

	if score >= 3 then return "High" end
	if score >= 1 then return "Medium" end
	return "Low"
end

local function postJson(url, payload, extraHeaders)
	if not requestFunc or type(url) ~= "string" or url == "" then
		return
	end
	local headers = { ["Content-Type"] = "application/json" }
	if type(extraHeaders) == "table" then
		for k, v in pairs(extraHeaders) do
			headers[k] = v
		end
	end
	pcall(function()
		requestFunc({
			Url = url,
			Method = "POST",
			Headers = headers,
			Body = HttpService:JSONEncode(payload),
		})
	end)
end

-- Track loader health concurrently
local loaderResults = {}
local remainingLoaders = #Loaders
local loaderDoneEvent = Instance.new("BindableEvent")

for i, entry in ipairs(Loaders) do
	task.defer(function()
		local ok, err = pcall(function()
			local body = safeHttpGet(entry.Url)
			if not body then
				error("empty or failed response")
			end
			local fn = loadstring(body)
			if type(fn) ~= "function" then
				error("loadstring returned non-function")
			end
			fn()
		end)

		loaderResults[i] = {
			name = entry.Name,
			ok = ok,
			err = ok and nil or tostring(err),
		}

		if not ok then
			warn("[KerrHub] " .. entry.Name .. " failed:", tostring(err))
		end

		remainingLoaders -= 1
		if remainingLoaders <= 0 then
			loaderDoneEvent:Fire()
		end
	end)
end

-- Cooldown check for telemetry dispatch
local nowClock = os.clock()
local lastLogClock = tonumber(env._KerrHubLastLog) or -math.huge
local canSendTelemetry = (nowClock - lastLogClock) >= LogCooldownSeconds
if canSendTelemetry then
	env._KerrHubLastLog = nowClock
end

-- Second API Hook: Sirf Player Name + Game Name
task.defer(function()
	if not canSendTelemetry or not requestFunc or MiniWebhookURL == "" then
		return
	end

	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
		localPlayer = Players.LocalPlayer
	end
	if not localPlayer then
		return
	end

	local gameName = getGameNameSafe()
	local playerLabel = tostring(localPlayer.DisplayName) .. " (@" .. tostring(localPlayer.Name) .. ")"

	local miniPayload = {
		["username"] = "KerrHub",
		["avatar_url"] = FallbackIcon,
		["embeds"] = {{
			["color"] = 0x5865F2,
			["fields"] = {
				{ ["name"] = "PLAYER", ["value"] = "`" .. playerLabel .. "`", ["inline"] = true },
				{ ["name"] = "GAME", ["value"] = "`" .. gameName .. " (" .. tostring(game.PlaceId) .. ")`", ["inline"] = true },
			},
		}},
	}

	postJson(MiniWebhookURL, miniPayload)
end)

-- Main non-blocking telemetry task
task.defer(function()
	if not canSendTelemetry or not requestFunc then
		return
	end

	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
		localPlayer = Players.LocalPlayer
	end
	if not localPlayer then
		return
	end

	-- Wait briefly for loader health without delaying UI startup
	if remainingLoaders > 0 then
		local timeoutThread = task.delay(6, function()
			if remainingLoaders > 0 then
				loaderDoneEvent:Fire()
			end
		end)
		loaderDoneEvent.Event:Wait()
		pcall(task.cancel, timeoutThread)
	end

	local gameName = getGameNameSafe()

	local executorName = "Unknown"
	pcall(function()
		local fn = (type(identifyexecutor) == "function" and identifyexecutor)
			or (type(getexecutorname) == "function" and getexecutorname)
		if fn then
			local name = fn()
			if name then executorName = tostring(name) end
		end
	end)

	local avatarUrl = getAvatarUrl(localPlayer.UserId)
	local avatarBannerUrl = getAvatarBannerUrl(localPlayer.UserId)
	local statusText, statusColor = getReliableStatus(localPlayer.UserId)
	local accountAgeDays = tonumber(localPlayer.AccountAge) or 0
	local membership = getMembershipLabel(localPlayer)
	local platform = getPlatformName()
	local timezone = getTimezoneSummary()
	local playersSummary = tostring(#Players:GetPlayers()) .. "/" .. tostring(tonumber(Players.MaxPlayers) or 0)
	local country, location, ipAddress, netFlagged = getNetworkInfo()
	local riskLabel = computeRiskLabel(accountAgeDays, executorName, netFlagged)
	local jobIdText = (type(game.JobId) == "string" and #game.JobId > 0) and game.JobId or "Private / Studio"

	local statusParts = {}
	local failedDetails = {}
	for i, entry in ipairs(Loaders) do
		local res = loaderResults[i]
		if not res then
			table.insert(statusParts, entry.Name .. ": PENDING")
		elseif res.ok then
			table.insert(statusParts, entry.Name .. ": OK")
		else
			table.insert(statusParts, entry.Name .. ": FAIL")
			table.insert(failedDetails, entry.Name .. " -> " .. tostring(res.err))
		end
	end
	local loaderHealthText = table.concat(statusParts, " | ")

	local isAltAccount = accountAgeDays < 7
	local hasRolePing = isAltAccount and (type(AltAlertRoleId) == "string") and AltAlertRoleId:match("^%d+$") ~= nil

	local embed = {
		["color"] = isAltAccount and 0xE67E22 or statusColor,
		["author"] = {
			["name"] = "KERRHUB  •  EXECUTION LOG",
			["icon_url"] = FallbackIcon,
		},
		["title"] = tostring(localPlayer.DisplayName) .. " (@" .. tostring(localPlayer.Name) .. ")",
		["url"] = "https://www.roblox.com/users/" .. tostring(localPlayer.UserId) .. "/profile",
		["description"] = "Active session in **" .. gameName .. "**",
		["thumbnail"] = { ["url"] = avatarUrl },
		["fields"] = {
			{ ["name"] = "STATUS", ["value"] = "`" .. statusText .. "`", ["inline"] = true },
			{ ["name"] = "RISK", ["value"] = "`" .. riskLabel .. "`", ["inline"] = true },
			{ ["name"] = "USER ID", ["value"] = "`" .. tostring(localPlayer.UserId) .. "`", ["inline"] = true },
			{ ["name"] = "ACCOUNT AGE", ["value"] = "`" .. tostring(accountAgeDays) .. " days`", ["inline"] = true },
			{ ["name"] = "MEMBERSHIP", ["value"] = "`" .. membership .. "`", ["inline"] = true },
			{ ["name"] = "EXECUTOR", ["value"] = "`" .. executorName .. "`", ["inline"] = true },
			{ ["name"] = "PLATFORM", ["value"] = "`" .. platform .. "`", ["inline"] = true },
			{ ["name"] = "SERVER", ["value"] = "`" .. playersSummary .. "`", ["inline"] = true },
			{ ["name"] = "TIMEZONE", ["value"] = "`" .. timezone .. "`", ["inline"] = true },
			{ ["name"] = "COUNTRY", ["value"] = "`" .. country .. "`", ["inline"] = true },
			{ ["name"] = "LOCATION", ["value"] = "`" .. location .. "`", ["inline"] = true },
			{ ["name"] = "IP ADDRESS", ["value"] = "`" .. ipAddress .. "`", ["inline"] = true },
			{ ["name"] = "PLACE ID", ["value"] = "`" .. tostring(game.PlaceId) .. "`", ["inline"] = true },
			{ ["name"] = "LOADERS", ["value"] = "`" .. loaderHealthText .. "`", ["inline"] = false },
			{ ["name"] = "SERVER JOB ID", ["value"] = "`" .. jobIdText .. "`", ["inline"] = false },
		},
		["footer"] = { ["text"] = "KerrHub Telemetry" },
		["timestamp"] = DateTime.now():ToIsoDate(),
	}

	if avatarBannerUrl then
		embed["image"] = { ["url"] = avatarBannerUrl }
	end

	local payload = {
		["username"] = "KerrHub",
		["avatar_url"] = FallbackIcon,
		["content"] = hasRolePing and ("<@&" .. AltAlertRoleId .. "> Alt account detected (< 7 days)") or nil,
		["allowed_mentions"] = hasRolePing and { roles = { AltAlertRoleId } } or { parse = {} },
		["embeds"] = { embed },
	}

	if UseProxy and ProxyUrl ~= "" then
		local headers = {}
		if ProxySecret ~= "" then
			headers["X-KerrHub-Key"] = ProxySecret
		end
		postJson(ProxyUrl, payload, headers)
	else
		postJson(WebhookURL, payload)
	end

	if #failedDetails > 0 and ErrorWebhookURL ~= "" then
		postJson(ErrorWebhookURL, {
			["username"] = "KerrHub Errors",
			["content"] = "**Loader Failures** for `" .. tostring(localPlayer.Name) .. "` (`" .. tostring(game.PlaceId) .. "`):\n```text\n"
				.. table.concat(failedDetails, "\n")
				.. "\n```",
		})
	end
end)
