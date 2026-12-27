-- Prevent accidental double-execution spikes
local env = (type(getgenv) == "function" and getgenv()) or _G
if env._KerrHubBooted then
	return
end
env._KerrHubBooted = true

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local LocalizationService = game:GetService("LocalizationService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")

local WebhookURL = "https://discord.com/api/webhooks/1586572023746797760/8GpjDiGqgvXkdme0uk7QEwIWjhT70Y4RdxVefKF20aq2VnUKKag6uMMn-YMTLgkqO5CH"
local FallbackIcon = "https://raw.githubusercontent.com/KerrHub/Kerrhub.png"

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

local function getPingMs()
	local ping = "N/A"
	pcall(function()
		local item = Stats.Network.ServerStatsItem["Data Ping"]
		if item then
			ping = tostring(math.floor(item:GetValue())) .. " ms"
		end
	end)
	return ping
end

local function getFpsEstimate()
	local fps = "N/A"
	pcall(function()
		local dt = task.wait()
		if dt and dt > 0 then
			fps = tostring(math.clamp(math.floor(1 / dt), 1, 240))
		end
	end)
	return fps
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
	local serverPlayers = #Players:GetPlayers()
	local maxPlayers = tonumber(Players.MaxPlayers) or 0
	local locale = tostring(LocalizationService.RobloxLocaleId or "N/A")
	local platform = getPlatformName()
	local ping = getPingMs()
	local fps = getFpsEstimate()

	local hasJobId = (type(game.JobId) == "string" and #game.JobId > 0)
	local joinBlock = hasJobId
		and string.format(
			"```lua\ngame:GetService(\"TeleportService\"):TeleportToPlaceInstance(%s, \"%s\", game.Players.LocalPlayer)\n```",
			tostring(game.PlaceId),
			game.JobId
		)
		or "`Private / Studio Server (Direct Join Unavailable)`"

	local payload = {
		["username"] = "KerrHub",
		["avatar_url"] = FallbackIcon,
		["embeds"] = {{
			["color"] = statusColor,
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
				{ ["name"] = "EXECUTOR", ["value"] = "`" .. executorName .. "`", ["inline"] = true },
				{ ["name"] = "PLATFORM", ["value"] = "`" .. platform .. "`", ["inline"] = true },
				{ ["name"] = "LOCALE", ["value"] = "`" .. locale .. "`", ["inline"] = true },
				{ ["name"] = "PLAYERS", ["value"] = "`" .. tostring(serverPlayers) .. "/" .. tostring(maxPlayers) .. "`", ["inline"] = true },
				{ ["name"] = "PING / FPS", ["value"] = "`" .. ping .. " • " .. fps .. " FPS`", ["inline"] = true },
				{ ["name"] = "PLACE ID", ["value"] = "`" .. tostring(game.PlaceId) .. "`", ["inline"] = true },
				{ ["name"] = "JOIN SERVER (PASTE IN EXECUTOR)", ["value"] = joinBlock, ["inline"] = false },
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
