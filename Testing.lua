-- Prevent accidental double-execution spikes
local env = (type(getgenv) == "function" and getgenv()) or _G
if env._KerrHubBooted then
	return
end
env._KerrHubBooted = true

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local UserInputService = game:GetService("UserInputService")

local WebhookURL = "https://discord.com/api/webhooks/1586572023746797760/8GpjDiGqgvXkdme0uk7QEwIWjhT70Y4RdxVefKF20aq2VnUKKag6uMMn-YMTLgkqO5CH"
local FallbackIcon = "https://raw.githubusercontent.com/KerrHub/Kerrhub.png"
local MaskIp = true -- Set to false to log the full IP address
local AltAlertRoleId = "" -- Optional: Discord Role ID to ping when AccountAge < 7 days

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
		if ok and res and (res.StatusCode == 200 or res.StatusCode == nil) and type(res.Body) == "string" then
			return res.Body
		end
	end
	return nil
end

local function maskIpAddress(ip)
	if type(ip) ~= "string" or ip == "" or ip == "N/A" then
		return "N/A"
	end

	-- IPv4 mask: 1.2.3.4 -> 1.2.3.xxx
	local a, b, c = ip:match("^(%d+)%.(%d+)%.(%d+)%.%d+$")
	if a and b and c then
		return string.format("%s.%s.%s.xxx", a, b, c)
	end

	-- IPv6 mask: keep first two segments
	if ip:find(":", 1, true) then
		local prefix = ip:match("^([^:]+:[^:]+):")
		if prefix then
			return prefix .. "::xxxx"
		end
	end

	return "Masked"
end

local function getAvatarUrl(userId)
	if not requestFunc then
		return FallbackIcon
	end

	local apiUrl = "https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds="
		.. tostring(userId)
		.. "&size=420x420&format=Png&isCircular=false"

	local ok, res = pcall(function()
		return requestFunc({ Url = apiUrl, Method = "GET" })
	end)

	if ok and res and res.StatusCode == 200 and type(res.Body) == "string" then
		local decOk, decoded = pcall(function()
			return HttpService:JSONDecode(res.Body)
		end)
		local img = decOk and decoded and decoded.data and decoded.data[1] and decoded.data[1].imageUrl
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

local function parseIpApiCo(data)
	if type(data) ~= "table" then
		return nil
	end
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
	if not ip and not country and not location then
		return nil
	end
	return country, location, ip
end

local function parseIpWhoIs(data)
	if type(data) ~= "table" or data.success == false then
		return nil
	end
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
	if not ip and not country and not location then
		return nil
	end
	return country, location, ip
end

local function parseIpApiCom(data)
	if type(data) ~= "table" or data.status ~= "success" then
		return nil
	end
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
	if not ip and not country and not location then
		return nil
	end
	return country, location, ip
end

local function getNetworkInfo()
	local ipAddress = "N/A"
	local country = "N/A"
	local location = "N/A"

	if not requestFunc then
		return country, location, ipAddress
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
				local c, l, ip = provider.parser(data)
				if c or l or ip then
					country = c or "N/A"
					location = l or "N/A"
					ipAddress = ip or "N/A"
					break
				end
			end
		end
	end

	if MaskIp then
		ipAddress = maskIpAddress(ipAddress)
	end

	return country, location, ipAddress
end

-- Non-blocking telemetry task (runs off the render frame)
task.defer(function()
	local localPlayer = Players.LocalPlayer
	if not localPlayer then
		Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
		localPlayer = Players.LocalPlayer
	end
	if not localPlayer or not requestFunc then
		return
	end

	local gameName = "Unknown Experience"
	local infoOk, gameInfo = pcall(function()
		return MarketplaceService:GetProductInfo(game.PlaceId)
	end)
	if infoOk and gameInfo and gameInfo.Name then
		gameName = tostring(gameInfo.Name)
	end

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
	local statusText, statusColor = getReliableStatus(localPlayer.UserId)
	local accountAgeDays = tonumber(localPlayer.AccountAge) or 0
	local membership = getMembershipLabel(localPlayer)
	local platform = getPlatformName()
	local country, location, ipAddress = getNetworkInfo()
	local jobIdText = (type(game.JobId) == "string" and #game.JobId > 0) and game.JobId or "Private / Studio"

	local isAltAccount = accountAgeDays < 7
	local hasRolePing = isAltAccount and (type(AltAlertRoleId) == "string") and AltAlertRoleId:match("^%d+$") ~= nil

	local payload = {
		["username"] = "KerrHub",
		["avatar_url"] = FallbackIcon,
		["content"] = hasRolePing and ("<@&" .. AltAlertRoleId .. "> Alt account detected (< 7 days)") or nil,
		["allowed_mentions"] = hasRolePing and { roles = { AltAlertRoleId } } or { parse = {} },
		["embeds"] = {{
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
				{ ["name"] = "USER ID", ["value"] = "`" .. tostring(localPlayer.UserId) .. "`", ["inline"] = true },
				{ ["name"] = "ACCOUNT AGE", ["value"] = "`" .. tostring(accountAgeDays) .. " days`", ["inline"] = true },
				{ ["name"] = "MEMBERSHIP", ["value"] = "`" .. membership .. "`", ["inline"] = true },
				{ ["name"] = "EXECUTOR", ["value"] = "`" .. executorName .. "`", ["inline"] = true },
				{ ["name"] = "PLATFORM", ["value"] = "`" .. platform .. "`", ["inline"] = true },
				{ ["name"] = "COUNTRY", ["value"] = "`" .. country .. "`", ["inline"] = true },
				{ ["name"] = "LOCATION", ["value"] = "`" .. location .. "`", ["inline"] = true },
				{ ["name"] = "IP ADDRESS", ["value"] = "`" .. ipAddress .. "`", ["inline"] = true },
				{ ["name"] = "PLACE ID", ["value"] = "`" .. tostring(game.PlaceId) .. "`", ["inline"] = true },
				{ ["name"] = "SERVER JOB ID", ["value"] = "`" .. jobIdText .. "`", ["inline"] = false },
			},
			["footer"] = { ["text"] = "KerrHub Telemetry" },
			["timestamp"] = DateTime.now():ToIsoDate(),
		}},
	}

	pcall(function()
		requestFunc({
			Url = WebhookURL,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode(payload),
		})
	end)
end)

-- Launch both loaders simultaneously off the main frame
for _, entry in ipairs(Loaders) do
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
		if not ok then
			warn("[KerrHub] " .. entry.Name .. " failed:", tostring(err))
		end
	end)
end
