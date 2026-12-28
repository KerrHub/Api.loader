--Made by Zyrovell Roblox:Oyuncu15q Discord:_ege.
-- Vexro Emote V6 - Emotes / Animations / Playlists / Friends / Settings
-- OPEN SOURCE FOREVER!
--
-- Architecture: Luau allows at most 200 local variables per function.
-- State and functions are stored in the shared V table to stay within that limit.
-- Only a few local variables remain at the top level.

pcall(function()
	local b = game:GetService("Lighting"):FindFirstChild("VexroGlassBlur")
	if b then b:Destroy() end
end)
pcall(function()
	local f = workspace:FindFirstChild("VexroGlassBlurFolder")
	if f then f:Destroy() end
end)

local _genv = (type(getgenv) == "function") and getgenv or function() return {} end
if _genv().VexroEmotesCleanup then
	pcall(_genv().VexroEmotesCleanup, true) -- the old copy's own errors cannot be reported here: V does not exist yet
	_genv().VexroEmotesCleanup = nil
end

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui", 10)
if not playerGui then return end

local V = {
	conns = {}, -- All connections tracked for cleanup
	Emotes = {}, -- Ordered catalog
	EmotesById = {},
	AnimationPacks = {},
	Favorites = {}, -- {id,...}
	FavSet = {},
	Recent = {}, -- {id,...}, newest first
	Keybinds = {}, -- ["emoteId"] = {name=, key=} | OpenMenu/CancelEmote = "L"/"X"
	KeyToEmote = {}, -- KeyCode.Name -> emoteId
	Playlists = {},
	Friends = {friends = {}, incoming = {}, outgoing = {}, serverPlayers = {}},
	Settings = {
		theme = "Dark", errorStats = true, speed = 1, notifications = true, loopEmote = true, language = nil,
		copyEmoteEnabled = false, stopOnWalk = true, cardSize = "normal", showHUD = true, syncEmote = true, keepOnRespawn = true,
	},
	state = {tab = "home", filter = "all", query = "", page = 1, syncPartner = nil, paused = false, current = nil},
	isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled,
}

local function track(conn)
	V.conns[#V.conns + 1] = conn
	return conn
end
V.track = track

-- ===============================================================
-- CORE HELPERS (error reporting, waiting without polling)
-- ===============================================================
-- Recent failures are kept instead of being swallowed. Set getgenv().VexroDebug = true to print them as they happen;
-- getgenv().VexroErrors() lists them.
V.errors = {}
local MAX_ERRORS = 50
-- Anonymous counts for the server (V.FlushErrorStats): only the short name of the failing place, never the message, because a
-- message can carry paths or names. Numbers become "#", only the first word is kept ("http ..." keeps method and route).
V.ErrorCounts = {}
local MAX_ERROR_KEYS = 40
local function errorKey(label)
	-- A failed button keeps which one and the script line ("button closemenu.1234"), see V.ButtonLabel.
	local place = tostring(label):lower():match("^button (%a+%.%d+)$")
	if place then return "button " .. place end
	-- A query string can carry the account id and token: cut it before anything else.
	local text = tostring(label):lower():gsub("%?.*$", ""):gsub("%d+", "#")
	local first, second, third = text:match("^(%S+)%s*(%S*)%s*(%S*)")
	local key = first == "http" and (first .. " " .. second .. " " .. third) or first or "unknown"
	return (key:gsub("[^%w%._:#/ %-]", "_"):gsub("%s+$", "")):sub(1, 64)
end
function V.ReportError(label, err)
	if V.Settings.errorStats ~= false then
		local key = errorKey(label)
		if not V.ErrorCounts[key] then
			local distinct = 0
			for _ in pairs(V.ErrorCounts) do distinct += 1 end
			if distinct >= MAX_ERROR_KEYS then key = "other" end
		end
		V.ErrorCounts[key] = (V.ErrorCounts[key] or 0) + 1
	end
	local entry = string.format("[%s] %s: %s", os.date("%H:%M:%S"), tostring(label), tostring(err))
	V.errors[#V.errors + 1] = entry
	if #V.errors > MAX_ERRORS then table.remove(V.errors, 1) end
	if _genv().VexroDebug then warn("[Vexro] " .. entry) end
end
_genv().VexroErrors = function() return table.clone(V.errors) end

-- pcall that records the failure. Returns the same values as pcall.
function V.Try(label, fn, ...)
	local result = table.pack(pcall(fn, ...))
	if not result[1] then V.ReportError(label, result[2]) end
	return table.unpack(result, 1, result.n)
end

-- A one-shot gate: threads wait on it until it opens (or a timeout passes). Opening wakes every waiter.
function V.Gate()
	local gate = {open = false, waiting = {}}
	function gate.Open()
		if gate.open then return end
		gate.open = true
		local waiting = gate.waiting
		gate.waiting = {}
		for _, thread in ipairs(waiting) do
			if coroutine.status(thread) == "suspended" then task.spawn(thread) end
		end
	end
	-- Returns true when the gate opened, false on timeout.
	function gate.Wait(timeout)
		if gate.open then return true end
		local thread = coroutine.running()
		gate.waiting[#gate.waiting + 1] = thread
		local timer = timeout and task.delay(timeout, function()
			local index = table.find(gate.waiting, thread)
			if index then
				table.remove(gate.waiting, index)
				task.spawn(thread)
			end
		end)
		coroutine.yield()
		if timer then pcall(task.cancel, timer) end
		return gate.open
	end
	return gate
end

-- Runs the functions in parallel and returns when all have finished, failed, or the timeout passed.
function V.RunAll(label, fns, timeout)
	local gate = V.Gate()
	local left = #fns
	if left == 0 then return true end
	for _, fn in ipairs(fns) do
		task.spawn(function()
			V.Try(label, fn)
			left -= 1
			if left == 0 then gate.Open() end
		end)
	end
	return gate.Wait(timeout)
end

-- Layout of the desktop menu (pixels before UI scaling).
V.Layout = {
	windowWidth = 880, windowHeight = 640, -- main window (the preview panel, when open, has the same height)
	sideWidth = 280, previewHeight = 640, -- character preview panel next to the window
	panelGap = 16, -- gap between the window and the side panels
	screenMarginX = 24, screenMarginY = 56, -- free space kept around the window (bottom includes a windowed title bar)
}

-- Roblox image assets used by the interface.
V.Assets = {
	copyEmote = "77508802666652", loop = "75357771914987", chat = "119230387670687", globe = "128613818761320",
}

-- ===============================================================
-- SECURITY
-- ===============================================================
-- The server can ask this copy to stop (for example a modified or blocked client). It only stops Vexro itself:
-- the client never kicks the player or shuts the game down on a server's word, so a compromised API cannot
-- end other people's sessions.
function V.EnforceKillAndKick(reason)
	reason = reason or "Please Use Original Vexro Emote"
	if _genv().VexroKicked then return end
	_genv().VexroKicked = true
	V.ReportError("kill", reason)
	V.Try("kill.cleanup", function()
		if V.Cleanup then V.Cleanup() end
	end)
	_genv().VexroSessionToken = nil
	V.Try("kill.ui", function()
		local g = playerGui:FindFirstChild("VexroEmotes")
		if g then g:Destroy() end
		local b = game:GetService("Lighting"):FindFirstChild("VexroGlassBlur")
		if b then b:Destroy() end
		local f = workspace:FindFirstChild("VexroGlassBlurFolder")
		if f then f:Destroy() end
	end)
	warn("[Vexro] " .. tostring(reason))
	error(reason, 0)
end

-- ===============================================================
-- NETWORK (HTTP)
-- ===============================================================
local BASE_URL = "https://vexroscripts.com.tr/api"
local SITE_URL = "https://vexroscripts.com.tr"
-- Credentials are loaded from an encrypted, device-local vault; no credentials are embedded here.
local API_SHARED_SECRET = ""
local VAULT_FILE = "VexroEmotes_Credentials_" .. tostring(player.UserId) .. ".json"
function V.CredentialKey()
	if not (crypt and crypt.hash and crypt.encrypt and crypt.decrypt and gethwid) then return nil end
	local hex = crypt.hash("VexroV6:" .. gethwid() .. ":" .. tostring(player.UserId), "sha256")
	local raw = hex:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)
	return (crypt.base64encode or crypt.base64_encode or base64encode)(raw)
end
-- Executor name, sent with the anonymous error counts.
function V.ExecutorTag()
	local ok, name = pcall(function() return identifyexecutor() end)
	name = ok and type(name) == "string" and name:lower():gsub("[^a-z0-9]", ""):sub(1, 16) or ""
	return name ~= "" and name or "unknown"
end
-- Fallback for executors whose crypt library is missing or broken: XOR with a device/account seed, written as hex.
-- It only keeps the file from being readable at a glance; the session token file next to it is plain text anyway.
function V.Scramble(text)
	local ok, hwid = pcall(function() return gethwid() end)
	local seed = "VexroV6:" .. (ok and tostring(hwid) or "") .. ":" .. tostring(player.UserId)
	return (text:gsub("()(.)", function(i, char)
		return string.char(bit32.bxor(char:byte(), seed:byte((i - 1) % #seed + 1), (i * 31) % 256))
	end))
end
function V.SaveCredentials()
	if not writefile then return end
	local payload = HttpService:JSONEncode({secret = API_SHARED_SECRET, token = V.token})
	local vault
	local ok, err = pcall(function()
		if V.cryptBroken then return end
		local key = V.CredentialKey()
		if not key then return end
		local cipher, iv = crypt.encrypt(payload, key)
		-- Some executors return nothing or a wrong value instead of raising; keep only what reads back.
		assert(crypt.decrypt(cipher, key, iv) == payload, "crypt round trip failed")
		vault = {cipher = cipher, iv = iv}
	end)
	-- Once per run: a broken library fails on every save.
	if not ok and not V.cryptReported then
		V.cryptReported = true
		V.ReportError("credentials.crypt", err)
	end
	if not vault then
		vault = {plain = V.Scramble(payload):gsub(".", function(char) return string.format("%02x", char:byte()) end)}
	end
	V.Try("credentials.write", function() writefile(VAULT_FILE, HttpService:JSONEncode(vault)) end)
end
V.Try("credentials.load", function()
	if not (isfile and isfile(VAULT_FILE)) then return end
	local vault = HttpService:JSONDecode(readfile(VAULT_FILE))
	local text
	if vault.plain then
		-- Written without crypt last time, because the library failed or is missing: not tried (or counted) again.
		V.cryptBroken = true
		text = V.Scramble((vault.plain:gsub("..", function(pair) return string.char(tonumber(pair, 16)) end)))
	else
		text = crypt.decrypt(vault.cipher, V.CredentialKey(), vault.iv)
	end
	local data = HttpService:JSONDecode(text)
	API_SHARED_SECRET = data.secret or ""
	V.token = data.token or ""
end)

local HttpFunc
do
	local synLib = syn
	local httpLib = http
	if synLib and synLib.request then
		HttpFunc = synLib.request
	elseif httpLib and httpLib.request then
		HttpFunc = httpLib.request
	elseif http_request then
		HttpFunc = http_request
	elseif request then
		HttpFunc = request
	elseif fluxus and fluxus.request then HttpFunc = fluxus.request end
end

local mySessionToken = HttpService:GenerateGUID(false)
_genv().VexroSessionToken = mySessionToken
function V.Alive() return not V.cleaned and _genv().VexroSessionToken == mySessionToken end

V.token = V.token or ""
local TOKEN_FILE = "VexroEmotes_Token_" .. tostring(player.UserId) .. ".txt"
local DATA_FILE = "VexroEmotes_Data_" .. tostring(player.UserId) .. ".json"

function V.GetToken()
	if V.token ~= "" then return V.token end
	V.Try("token.read", function()
		if readfile and isfile and isfile(TOKEN_FILE) then V.token = readfile(TOKEN_FILE) end
	end)

	return V.token
end

local HTTP_FAIL_KINDS = {
	{"timeout", {"timeout", "timed out"}}, {"dns", {"resolve", "dns"}}, {"tls", {"ssl", "tls", "certificate"}},
	{"connect", {"connect", "connection", "network", "offline", "unreachable"}},
}
function V.HttpFailKind(err)
	local text = tostring(err):lower()
	for _, kind in ipairs(HTTP_FAIL_KINDS) do
		for _, word in ipairs(kind[2]) do
			if text:find(word, 1, true) then return kind[1] end
		end
	end
	return "other"
end

-- Returns decoded data and statusCode; network errors return nil, 0.
function V.RequestApi(method, endpoint, body)
	if not HttpFunc then return nil, 0 end
	local req = {
		Url = BASE_URL .. endpoint,
		Method = method,
		Headers = {["Content-Type"] = "application/json", ["x-shared-secret"] = API_SHARED_SECRET},
	}
	if method ~= "GET" and method ~= "HEAD" then
		req.Body = body and HttpService:JSONEncode(body) or ""
	end
	local ok, res = pcall(HttpFunc, req)
	if not ok or not res then
		V.ReportError("http " .. method .. " " .. endpoint, res)
		V.ReportError("httpfail." .. V.HttpFailKind(res), res)
		return nil, 0
	end
	local dok, decoded = pcall(HttpService.JSONDecode, HttpService, res.Body)
	if not dok then decoded = nil end
	if type(decoded) == "table" and decoded.kill == true then
		V.EnforceKillAndKick("Please Use Original Vexro Emote")
		return nil, res.StatusCode
	end
	return decoded, res.StatusCode
end

-- Anonymous health numbers (read on the server with tools/error-stats.js): for each failing place only its short name and how
-- many times, plus one "session started". The executor's name goes with them. No account, no message text. Settings > Anonymous error counts turns it off.
function V.FlushErrorStats()
	if not HttpFunc or V.Settings.errorStats == false then return end
	local counts, any = {}, false
	for key, n in pairs(V.ErrorCounts) do counts[key] = n any = true end
	local starts = V.startCounted and 0 or 1
	if not any and starts == 0 then return end
	V.ErrorCounts = {}
	V.startCounted = true
	local ok = pcall(HttpFunc, {
		Url = BASE_URL .. "/telemetry/errors", Method = "POST",
		Headers = {["Content-Type"] = "application/json", ["x-shared-secret"] = API_SHARED_SECRET},
		Body = HttpService:JSONEncode({script = "emote", version = tostring(V.ClientVersion or ""), executor = V.ExecutorTag(), starts = starts, errors = counts}),
	})
	if not ok then -- no network right now: keep the numbers for the next try
		for key, n in pairs(counts) do V.ErrorCounts[key] = (V.ErrorCounts[key] or 0) + n end
		if starts == 1 then V.startCounted = false end
	end
end

-- Authenticated request: automatically adds userId and token.
function V.Call(method, endpoint, body)
	body = body or {}
	body.userId = tostring(player.UserId)
	body.token = V.GetToken()
	local data, status = V.Api(method, endpoint, body)
	if status == 401 and type(data) == "table"
		and (data.error == "invalid_token" or data.error == "player_not_found")
		and V.RefreshSession(body.token) then
		body.token = V.GetToken()
		return V.Api(method, endpoint, body)
	end
	return data, status
end

function V.FetchSite(path)
	local url = SITE_URL .. path
	if HttpFunc then
		local ok, res = pcall(HttpFunc, {Url = url, Method = "GET"})
		if ok and res and type(res.Body) == "string" and #res.Body > 100 then return res.Body end
	end
	local ok, res = pcall(game.HttpGet, game, url)
	if ok and type(res) == "string" and #res > 100 then return res end
	return nil
end

-- ===============================================================
-- LOCALIZATION (12 supported languages)
-- ===============================================================
-- The source text is English. Every other language is downloaded from the Vexro API
-- (GET /api/locales/emote/<CODE>) and cached on the device for offline starts.
V.Strings = {
	emotes = "Emotes", friends = "Friends", settings = "Settings", animations = "Animations",
	search = "Search emotes...", all = "All", favorites = "Favorites", recent = "Recent", keys = "Keys", lists = "Lists",
	trend = "Trending:", noResult = "No results", loading = "Loading...", page = "Page",
	playing = "Playing", stopped = "Stopped", loadFail = "Emote failed to load",
	equipped = "Animation equipped", random = "Random emote",
	addFriend = "Add friend", username = "Username", add = "Add",
	requests = "Requests", accept = "Accept", reject = "Decline", remove = "Remove", sure = "Sure?",
	friendsTitle = "Friends", pending = "Pending", inServer = "Vexro users in this server",
	noFriends = "No friends yet. Add someone by username.", sameServer = "in this server", offline = "offline", online = "online",
	syncTitle = "Sync with friends", syncDesc = "When on, your emote spreads to friends in the same server and you auto-join theirs.",
	reqSent = "Request sent", reqPending = "Request already pending", nowFriends = "you are now friends", friendRemoved = "Friend removed",
	reqAccepted = "Friend added", reqRejected = "Request declined", netFail = "Could not reach the server, try again.",
	newRequest = "New friend request", syncJoined = "Sync started",
	speed = "Speed", loop = "Loop", stopOnWalk = "Stop when walking", notifications = "Notifications",
	copyEmote = "Copy emote (nearby player)", hud = "Playback bar", theme = "Theme", language = "Language",
	menuKey = "Menu key", stopKey = "Stop key", pressKey = "Press a key  •  Esc: cancel  •  Backspace: clear",
	bindFor = "Bind key:", unbound = "Unbound", copyAction = "Copy emote",
	newList = "New list", fromFavs = "From favorites", fromRecent = "From recent", listName = "List name", save = "Save", cancel = "Cancel",
	play = "Play", delete = "Delete", mine = "Mine", shared = "Shared", empty = "Empty", saved = "List saved", deleted = "List deleted",
	badName = "This name is not allowed", needEmotes = "Add favorite/recent emotes first", private = "Private", friendsOnly = "Friends", public = "Everyone",
	activeUsers = "active users", dark = "Dark", purple = "Purple", blue = "Blue", light = "Light",
	r15Only = "Only works on R15 characters", pause = "Pause", stop = "Stop", close = "Close",
	friendSync = "synced with your friend",
}
V.LanguageOptions = {
	{
		"TR", "Türkçe", "Turkish", "🇹🇷"
	}, {"EN", "English", "English", "🇺🇸"}, {"ES", "Español", "Spanish", "🇪🇸"}, {"AR", "العربية", "Arabic", "🇸🇦"},
	{
		"FR", "Français", "French", "🇫🇷"
	}, {"HI", "हिन्दी", "Hindi", "🇮🇳"}, {"PT", "Português", "Portuguese", "🇧🇷"}, {"RU", "Русский", "Russian", "🇷🇺"},
	{
		"DE", "Deutsch", "German", "🇩🇪"
	}, {"ID", "Bahasa Indonesia", "Indonesian", "🇮🇩"}, {"JA", "日本語", "Japanese", "🇯🇵"}, {"KO", "한국어", "Korean", "🇰🇷"},
}
V.L = V.Strings
V.Locale = {} -- sections of the active language; empty means English
V.LocaleData = {} -- language code -> validated sections
V.LocaleFetching = {}
V.CopyDefaults = {} -- section name -> English texts
V.CopyCache = {}
V.PickerData = {}
local LOCALE_TIMEOUT = 5
local LOCALE_MAX_TEXT = 4000

function V.IsLanguage(code)
	for _, option in ipairs(V.LanguageOptions) do
		if option[1] == code then return true end
	end
	return false
end

function V.DefineCopy(section, english)
	V.CopyDefaults[section] = english
end

-- Translated section; anything the server does not provide stays English.
function V.CopyFor(section)
	local cached = V.CopyCache[section]
	if not cached then
		cached = setmetatable(table.clone(V.Locale[section] or {}), {__index = V.CopyDefaults[section]})
		V.CopyCache[section] = cached
	end
	return cached
end

-- Every text of the interface in the active language comes from the Vexro API (section "texts" of GET /api/locales/emote/<CODE>);
-- English, the source text, is what shows for anything the server does not have.
function V.Txt(english)
	local texts = V.Locale.texts
	local own = V.OwnTexts and V.OwnTexts[V.activeLocale]
	return texts and texts[english] or own and own[english] or english
end

-- Server text is untrusted: a translation must be plain text and keep the %d / %s placeholders of the English text.
local function placeholders(text)
	local found = {}
	for spec in text:gsub("%%%%", ""):gmatch("%%[^%s]?") do found[#found + 1] = spec end
	return table.concat(found)
end
local function cleanText(value, english)
	if type(value) ~= "string" or value == "" or #value > LOCALE_MAX_TEXT or not utf8.len(value) then return nil end
	if english:find("%%[ds]") and placeholders(value) ~= placeholders(english) then return nil end
	return value
end

function V.CleanLocale(data, code)
	if type(data) ~= "table" or data.language ~= code or type(data.sections) ~= "table" then return nil end
	local clean = {}
	for section, entries in pairs(data.sections) do
		if type(entries) == "table" then
			local defaults = section == "lang" and V.Strings or V.CopyDefaults[section]
			local out = {}
			for key, value in pairs(entries) do
				local english = section == "texts" and key or (defaults and defaults[key])
				if type(english) == "string" then out[key] = cleanText(value, english) end
			end
			clean[section] = out
		end
	end
	return clean.lang and clean or nil
end

local function decodeJson(body)
	local ok, data = pcall(function() return HttpService:JSONDecode(body) end)
	return ok and type(data) == "table" and data or nil
end
local function localeFile(code) return "VexroEmotes_Locale_" .. code .. ".json" end

local function downloadLocale(code)
	local body = V.FetchSite("/api/locales/emote/" .. code)
	local clean = body and V.CleanLocale(decodeJson(body), code)
	if clean then V.Try("locale.write", function() if writefile then writefile(localeFile(code), body) end end) end
	return clean
end
local function cachedLocale(code)
	local ok, body = pcall(function()
		return isfile and readfile and isfile(localeFile(code)) and readfile(localeFile(code)) or nil
	end)
	return ok and type(body) == "string" and V.CleanLocale(decodeJson(body), code) or nil
end

-- Waits briefly for the download, then falls back to the device copy. A late answer is applied when it arrives.
function V.LoadLocale(code)
	if code == "EN" or V.LocaleData[code] then return true end
	if not V.LocaleFetching[code] then
		V.LocaleFetching[code] = true
		task.spawn(function()
			local ok, clean = V.Try("locale.download", downloadLocale, code)
			V.LocaleFetching[code] = nil
			if not (ok and clean) or not V.Alive() then return end
			V.LocaleData[code] = clean
			if V.localeFallback == code and V.Settings.language == code then V.ApplyLanguage(code) end
		end)
	end
	-- Only the chosen language is ever downloaded (about 6 KB). When this device already has a copy of it, that copy is used
	-- right away and the download above only refreshes it: the menu does not wait for the network on a normal start.
	V.LocaleFallbacks = V.LocaleFallbacks or {}
	V.LocaleFallbacks[code] = V.LocaleFallbacks[code] or cachedLocale(code)
	if V.LocaleFallbacks[code] then return true end
	-- First time in this language: wait briefly for the download. A late answer is applied when it arrives.
	local deadline = os.clock() + LOCALE_TIMEOUT
	while V.LocaleFetching[code] and os.clock() < deadline and V.Alive() do task.wait(0.05) end
	return V.LocaleData[code] ~= nil
end

function V.UseLocale(code)
	V.activeLocale = code
	local fresh = V.LocaleData[code]
	V.localeFallback = code ~= "EN" and not fresh and code or nil
	V.Locale = fresh or (V.LocaleFallbacks and V.LocaleFallbacks[code]) or {}
	V.CopyCache = {}
	V.L = setmetatable(table.clone(V.Locale.lang or {}), {__index = V.Strings})
end

-- Texts of the language screen itself, for all languages at once.
V.DefineCopy("picker", {
	title = "Make yourself at home", body = "Choose your language for Vexro Emote. You can change it later in Settings.",
	next = "Continue", cancel = "Cancel", language = "Language",
})
function V.PickerCopy(code)
	return V.PickerData[code] or V.CopyDefaults.picker
end
function V.LoadPicker()
	if next(V.PickerData) then return true end
	local body = V.FetchSite("/api/locales/emote")
	local data = body and decodeJson(body)
	if not data or type(data.picker) ~= "table" then return false end
	for code, entry in pairs(data.picker) do
		if V.IsLanguage(code) and type(entry) == "table" then
			local out = {}
			for key, english in pairs(V.CopyDefaults.picker) do out[key] = cleanText(entry[key], english) or english end
			V.PickerData[code] = out
		end
	end
	return next(V.PickerData) ~= nil
end

function V.SetLanguage(code)
	if not V.IsLanguage(code) then code = "EN" end
	V.Settings.language = code
	V.localeRequest = (V.localeRequest or 0) + 1
	local requestId = V.localeRequest
	V.LoadLocale(code)
	if requestId ~= V.localeRequest or not V.Alive() then return end
	V.ApplyLanguage(code)
end
function V.ApplyLanguage(code)
	V.UseLocale(code)
	if not (V.window and V.content) then return end
	V.SyncTabTexts()
	V.SyncFilterTexts()
	V.UpdateBrowseChrome()
	if V.state and V.state.tab then
		local tab = V.state.tab
		if tab == "settings" then
			V.RenderSettings()
		elseif tab == "friends" then
			V.RenderFriends()
		elseif tab == "home" then
			V.RenderHome()
		else
			V.playlistKey = nil -- the rows carry translated text, so they have to be built again
			V.RefreshCards()
		end
	end
	V.RefreshHUD()
	V.RefreshFriendFilters()
	V.RefreshPreviewControls()
	V.RefreshChatTexts()
	V.RefreshExtraTexts()
end

-- Fluent System Icons (Microsoft, MIT licence): 52 icons embedded as white 64 px PNGs and tinted at runtime.
-- Generated by tools/fluent-icons/gen.js. Do not edit by hand.
V.FluentData = {
	home = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAC/klEQVR4nO2a4U3bUBSFz52AbFAzQc0ETSaATtBkAugEmAlaJoBOQJgg6QSYCfAI6QTp9+RW6g+4sfPsBNfvk47Ojytx7zkIW7IwjZxUABo1qQA0ao5SwHa7zSSdo0w1laRHM6t0YAwdFMJfY4Vep6CEG/xgGDoIBJ9gd+gCeSzRwsw2eO8cpADCZ5IeUI6aUKLPlFCpZ3ovgPA5tkIT1IYNmplZifdGrwUQfi7pG5qgfdigr5Rwr57orQDCX2OFuqG3h6OhTiH4BAu/9bm65Z4SFninGOqMP+FXKEd9UKKZdfiG6KwAwufYA8rUL5XqN0SJR2MoGsJfYHdogg7BBi3MbIlHEV0A4eeqwx+DhUW+IaIKIHwIPtdxiXo4GmoNwSdY+Huf6n2wVv1c2OCtaF0A4TPV4XP0nihRKKFSC1oVQPgcW6EJeo9s0MxavCEaF0D4uY73sGvLwho+HBsVMLDwf1lYgxJ2FkD4TNILGiKntuOZ0KSAe0lf0BD5YWZzOTQp4AXLNEwqCjjF38SQCwVsscFCAW5GdxggfyoAGyzkdzO6wwD5UwHYYCG/m9EdBsifCsAGC/ndjO4wQP5UADZYyO9mdIcB8qcCsMFCfjejOwyQv8sCblH4WFHpdTLVX5ouUSeQ37A3cYcB8ndVwBm3lPhOWJljTygadroZ3WGAY7oo4JY7rvDGsPY7domiYK+b0R0GOKSLAhbW4OvMv7B2rg6+QrHXzegOAxyyxWKZmdlaLWDtVPUH2CjY62Z0hwEO2WKxzCwVkApYqwWsnSoVkApYoSjY62Z0hwEO2WKxzCwVkApYqwWsnSoVkApYoSjY62Z0hwEOqSR9QDGccUeJN4a9OfaEYnhmb/g5b9KkgELSNdqXn2Y21R6wey3pE9qXGzMr5LCzgACHLLFz1JZfaMoRJd4a9ubYWtIJassjey9wl0YFBDimUP2//h/RLkLwJbriiA2+N+zNJBWqd5+gXTyjJXsLNaBxAf8rqQA0alIBaNSkAtCoGX0BvwEkaVFQwnGdbQAAAABJRU5ErkJggg==",
	animations = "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",
	list = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEQklEQVR4nO2a4XmiWBSGz6lg6GBNBUsq2GsHTgVjKhArWFOBpII1FYxbQaCCkArWdEAqyL5XZSJwQeMggwPv83zP9+Nczj33ixJJVOk5QwCo1wwBoF4zBIB6zRAA6jVDAOhTvL+/+9gX1EXeVDXBT+akADi0hy3RBHmoy6RojeaEkeK1HA2Aw09ld3gPXRMpulPVNV5JbQD7w/+Drpk7VV1JBZUBcHgfe0ZF3lCCuoiPvqAit4SQ4CXqAnjCjHxgD76gUYh3FuYOsCU6JGLuMV5CUQmajETkP3TIV5qs8c7D/BPsOzrkRlU3UqAqgABbooxYVY1cEZwhEpG/UMacM4R4jqoA7MIZyihdzJqRiPyBXqileOswg4f9iV618NOlthCRv1HGvaoupEBVAJHk0xuraiR7qBsReUKWBI215RCYwcPsDD6yjLV6RkusjlfxuQGsROQbyhjrQb0NmMFI/oCPqjqVPY56rA0GEElNvQ2YwUjNAY/VM84NIMRmKOOWeoK3BjP42DPKeGCGAN9C3cgFA/CwNbJrchu3CXOE2AzFaMIcKb6FmpFLBXAu9F1iAVrJ7jdLil8E9jLSpQDoaSQ/kD38gr4PeOM49ou1YwFkRLJ7YNlIgzj2i7WjAWTYV8M93giO/WLteACWBNl7QyQ/iWO/WJsMgDUzzEePWqi5YL2R/EB1hOhej9wk9z2/oYS1uXvJvvaEMmJtKgDqAbZEGTd65D3MNUbyAx1jI7sn0AQvQb+R5J9Y56wN8S3UjeT3i7XBACKpqbvgGiP5gU5hQ98bvISj37+sneBbHPVYrzCAV1UdiQNHv1YDCLBLvwVe0YS+CV6CfiP5VW8BC2sCbCR8JC7WXLDeSH6gOuwNbUHfFK9k33OCNqwN8R/sa4f7xdpkAJ+FnkbyA7l4QVP2SvCfwrFfrB0P4F4df7E5F8d+sXY0gBjZn/pGGsSxX6wdC+ANLegb4o3j2C/WXxmAhb72sDP0iAJ6pvhFYC8jlwqAuod9R0b42EptjrcOcyyxAEWy+9SY4luoGblgACE2Qxm31BO8NZjBx55RxgMzBPgW6kYuGEAkNfU2YAYjNQc8Vs84N4CV7J7CMsZ6UG8DZjCSP+CjtvhncSMfzV+QoZ7ircEMHhbJ7j9DlrFWz2iJ9RMBLOTIv5VYMxKRkeyexVO8dZjBw3y0YYaNHEBtIUfOYFFUgosDbIkyIi4e41cDZ3jCjHww5wwhnkNRCS4eSf5Jy/KVBmu88zD/VMrfbLnRwqvE4gzAQpNI8vcBS0CTB7yzMPcMC9EhsTre/5a6AHzsGRVJUYK6iI88VOSWABK8RGUAFkKYSvmldG3c6TlfksoghAm2EveXj7rMG5py+DVeydEALITgYSGaoK4HYQ++RvZ+leK1nBTAIYThYx7qIimHTvCT+XQAvxtDAKjXDAGgXjMEgHrNEADqNb0P4H99z6Vf11vl/AAAAABJRU5ErkJggg==",
	friends = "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",
	settings = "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",
	size = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFhElEQVR4nO2YjXHiSBBGuyNYEcFKEVhEcDgCyxEcRICI4HwRABEsRABEYDsCRATgCJAj8D2dmbWEJPTrKm3Bq/rq7aKZnqGRBnZVrpxbA8hVc2sAuWpuDSBXza0BpNN8fHwMRWRKQvKoqgFujT+hAUdkkYiQBvRwa3S6Abx5D61InOguWONW6HoDFiLyN4mzVNWhtERnG8Cbt9CRZNGjCSFuTJcbMBSRXySLkaoupAW63IA1eiBZbGiAhxvTyQbw5m0R2ZNLOKp6kIZ0tQE+mhLDjljkJzFMaMAMN6KrDdgilxgmxCL/EENAA/q4EZ1rAG/elvTt75CI1Ova8DFQ0ilowJMkP+kNb9LD0bUA3RHDv6r6JA3oYgP2yJYvRnr6yuOaj6bEcOCag2ujpDPwBl20JXF6vMkQR9ctdCRx+lwPcC261oAZGhPDUs9+9jJmjR6IYc4YH9eiaw04IosYHnlza/wbxgwl+QsxZEwP16JRA9iMhVbEJQs2MsG1oJaHolqGd+pZOAHjoteOJM4jY9e4Mk0bsJDkv9ZqbySj1lLPbn9DlbFF1G4Am7DQnkQ2bNiIhytDvehTtYihT60Ap2Csh1bEUPsxaNKAoSSfRYOjFX+cZNR6U1VbLsCcEP0ghpGevi6roKQWbGCLXHLOhI3McGmotUYPxDCnho9zYc5Cko/BhjkerkStBrC4i7YkiwMbcXApqGWhI4njaMFdxLyBiDyTOD3mhbg0SirD4gtJdv+ce1V9kRJQayjJ23/HXBcXwtyDJP+FONKKj0HlBrCohfYksuGN/CSGpZY8lam3RS4xTJg7w4UwNxo3JoaAuX1cGiWVYNGhJD+xd+KRZxKnx2ZCnAu1bPlsZhxHC25/A/NdtCVxHC05P6JOA6IFo4UNcxb0ef0gybtgwusznAtzfDQlhldVHUgFqBGgO2IoXDdOpQawmC05nxjXfP48JYYDrzs4F+ZskUsMI634DFPDR1NiqPQYKCkNi83QmBhe9fSJcc1CRxLnXnMOQ8a7aEvi9Bgf4tJQx5b0h9KnToALqdqAI7KIYaSxT4zra/RADEvNOQwZO0Nj8h3MWdfHhZRuABseytnhxyIW/g1jPLQicXqMC3ECxu6RLd9D4eNnUFIKNvyMBvLFnEV8nIBxB0kehiON3SURjBlI+lujbe415/GLU6oBbNiW9HPmKIefnMHYJ0n+n17qUGLMQi7/kGqDpeY8fnHKNmCGxsTwqqfD7xzG2pJuVp/xAf4fxhyRRQyPXF/j2lDTQytiCKnZwxcp24AjsojhIJ/JYyBJlnr6NKjloRUxvHPNwo2hdoh+EMMjtdc4l8IGUHQoycOvDiFxlMOQegtJ3v5zXvdxYzJqL/XU+DzKNOAZDaQ5I7ImRxKnzyYD3Bj2OpD04dqjfogzUZILBW1JP891Ccic/CKGN1W1pUXY80EKvoXiKMmFYk+SPNF3xCdlsMiKxDmIiC1fzNmcj1uDPc/QmBg2rOHhTJTkQrE9suWLkV7o5jnMfxGRv0gejmZ8lTaBNV20JXF6rBPiFEoyoZCHVsTwTuy8QllQYyjJWz7Ojloubh3WPUjyMZiw1gynuNSANXoghqUWnKhZUCdEP8g5uZtqCmv6aEoMAWv1cYrMBlDAlvTh16dIgCtBrRkak3Mcbfn2N7CmLen9O5qxXl4DfDQlhh2TXVwZatmS3syGeh7+Nlg3QHfEMGHNGU6Q14A1eiCGkVY4/M6h3oskD8ORNqhXBtYcSvL8edWMn+95DRjI1w+KHRkwOcS1oJ6LXuTzLNhRK/r7t8KaFjrI55oRI81oemYDIihgi4gtnwdIiBvRdr0ynNYcCs1nzRfJQMlVc2sAuWpuDSBXza0B5Kq5NYBcNVffgP8AAOVDXzbcuBgAAAAASUVORK5CYII=",
	eye = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEW0lEQVR4nO2YjXHaWBhF71dBlAoCFUSpwKICSAUrKjCpIFBBcAXGFRhXYFGB5QqCK1i5Au95I2uRIpAEWOzOSGfmzJ3J+Hs/10K2Y+o4fQHYafoCsNP0BWCn6QvATtMXgJ2mLwA7TV8AXpy3t7eBpC+Y58XMtrowrRfAZX3iCgOlelhFgpFSN2YWk63RSgFceiDpL5yhh+eQ4BLvrIUn5EML4OI+cY2h2mEl6YYiYvJD+JACuLhH/MQZ1vGKMToSdHjo8PET1rHEhZkl5FmcXQCXDyTd4kD7ecFI73LorSpgvYHSd0Wg1C+4j62kqZlFOgPDk+Gwt0So/WxwyQHX5MmwR6h0jyvcx4o9puRJGJ4EB7slQpXZ4IxDxeSHwX6BpLn2F3FyCYZHwUE84hF9zOM+23MOsiRbg/1nxFzld0WMIzvyvXBKAU+Ej3meccLmW10AzjCQtMavmCfmDN/IxhxVABsviWvM84wBGydkJcx7xBgnONCuyBi3Si/1cMRakcolrJifko0wbAQbhkrf9nk2OGHDhKyE+Wtirt2PvEMkOGfNG7IS1vSINV5hnqmZrdQAw1rYyCce0cOMZwzYKCEPwqxH3GOg44gkfW+4fqTik5DgyBq8iJsW4C4faMcr+mywVQXMeYSb9fEUYhxZfQk+Ean4YoyYG5GVGFbC4oHSS+Rx35k1WQmz98QE87jyVkLWiEn3dT4RKvUT5nFfNyUrYY0JcY95Rlbzi5JhJSz8RPiY8cCiE7IS5gKVi9vghPmELMGMR0QqPs6OkdVcxMH8mhhjRszcN/IghgdhwVDlF9/Qah59B7OPRKAdzxgwm5AHYc4jIhVLiJgbkZUwO5D0G/NMreKFaHgQFlwTY8y4M7NQNTA3UPkgQ2tQnIN5n3jCPENrMM/sSumf4hmVT+zBAljII/7GPENrdogZ8QszKg+xD9ZYE2PM+MEaS7IS5gYql/+Z2YQsUVVAqOLj/8wiPlkLs3Olfx5nLMxsriM4Zw1mY+IrZkztwMegqoA1McaMHyyyJGvZM/udWfdvjWGNCXGPGQ+s4f6tFmZnxC/MODhbVUCk4m9YQ2vw+DuYnevE717GOWswO1DxY5Aw+5ksUVWAa2yl9Ofywhpu7mB2ruLh76zByzMPa6xUfJkt7LgzrLSbv2F2RpY4WICDRTxCDCdEY5gLVPwdwM0PreE6zHvEb3SZ8Y35mGwM64Rib+bW5F4qCzgHNk8I9/Rk3HCQGVkLs7dEqB2vzHrkh9NmAXMVPwaOGRe5IQ/C3DWxxDwLO+LxP4bWCnBwma3K/6m5xoX98TjztT7xEyeY58XMBmoJw9Z4v1Sk4kchY6tUx0Cpf/KKAQXEZCsYtkpNCVW0fnlH6wU43ktY4hU2YYMhl9+qZQwvBkUE4kWIY9zHAy65eKQLcdEC8ryX8S+XvHSe/6yA/wt9Adhp+gKw0/QFYKfpC8BO0xeAnaYvADtNXwB2mr4A7DSdL+AfPNSuUHhGhy4AAAAASUVORK5CYII=",
	eyeOff = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAE4klEQVR4nO2ZjVHbShhF71dB9DowFcSpIKIDU0FWFTxTQUwFmAoiKgAqQFSAqSCkA1MB7+wTGmT9S5bJIDgzd+5MrG9Xe/wTxzF9cD4FkA/NpwDyoakV8Pz8/C81J5dmlmiiVArg8EvqnGREZhZrgtQJiCX9IHkim6CEOgGhpFtSJLKJSagU4EGCk/SLFIlsQhJqBXg+goRGAZ6pS2gV4JmyhE4CPFOV0FmAZywJrPOdKvLHzB71xvQS4OHmnXpI4PqZ0u8UcxJKCkgTW5IozZ2ZbeiD0VuAh0M5dZTAtQGVSPpKhrAla3JpB3iFDBLg4WBObychI5Z0wfobehQGC/BwMKdhEu5IEf+4f6wLa3JmZlt6L4zsBQeLlb7Hi0RWkNAF1psp/axYkFDSF1LFo9I9Eu3BYAHcaECdE6d6IhsgIQ/7OElL8pVUsWaPU3oQgwRwUwF1S+akjcj2lOBhz1AcllSJiNkjontjpBfcSEDVHf6S/CBFIhtBgof9V5J+kiKJpBP22dKdMdIZNg+oWzIneZ5IyOYbrnHq+ME4FPbw+8cqvxo27PGN7kxfAVfUguR5IP7wW/p/uM6powSuDag1+UKuyQ3XbOlGXuYSlSVcML+kO9FZABv6Rc9JntLhM7jeqZ+EROlhtmTFNRd0I4W5PJEV9qijkwA2mlP3JM8fMmejLV0Jc07DJHgSdXhPV8x5tuTYeEvSjRhphU1uqVCvPJGwbQPmAuqezFQmsnYJG3Js7RLmVKL0bZSRMHdMN2KkERZ3Kj+L/pm5phth9pYKVU9k7RKuueaEboS5BXVF8hxbyxelLgJ+UzO9cmdmoVpgruqGqoisXcKxtRzEw1wi6TvJ2DD3ja7FSC0s6FR+9r+x6IZuhNnf1EyvPJBY5Q9ST2TNEloP4mFmJsnvmyeywtp5jNTCgvfUnGRcmplTC8z5GT+b58j45yyPOZWleiIr3CjXBlSiVMKRMa8WmIm1+2XshrkFXUmtABaaqWzzyLrdxEq739Z2boLHnfpLiHlsTTfC9TOV7/sfZrd0iSYBS+qcZDywyJxuhdlYu8/CmZmtlINrnPpJCPnza7oVrt9QX0lGZIU1M5oEJNr9QDllkTXdSsXsCbPX9A5c59RRQh9Yd0mdk4wb1lvQJfoIOLIOL39PxeyZFV4BGVzrNLIE1pxp921wZzV/czUJcHq9sQsWWNKdYHal3c+Axnmud3rdK09kwyWslN7DE3Gsc02XqBXgYZGAChh+VA+YW1BXJGNLjqzmg8jDjNP4EgJKzG+pShoF7AOb+02/kIyYG4noWphxGllCG0YOAodZKX0J5jnlIGu6FuauqAUpEtkBJBxSQEA9avdV4EmUHuZRObh+pvSTe0HqiGxkCQcT4OFQodJfkKp4VBrPTGm6ENmIEowcFCQ4vf7i0wf/6e3nfpIikY0k4eACPEiYU7F2v501cUeWHPLgvzEaeTNeDuO0+yUpzw1Zc7BEOV7mfpEike0p4U0F5OFQoXJwkEQNcL3TAST8NQFDOISEdyXAM7aEdyfAM6aEdynAM5aEdyvAM4aEdy3As6+Edy/As4+ESQjwDJUwGQGeIRImJcDTIOHYKr5tTk6Ap0bCpVX8p84kBXgqJFT+GjVZAR4khEp/Ydpw+FgVTFpAFz4FkA/NpwDyofkP6h1gX+n/A6gAAAAASUVORK5CYII=",
	bulb = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAE7UlEQVR4nO2a7VHjSBiE+40AEcHJEWAiODuCNRGcicDeCM5EcHYEZ0eAiQATAd4IEBEgR+B7psSAxMeBRjPeH/BUdXXVVmnenl6hESpMX5zvAtCX5rsA9KU5aAH7/T7DTlAfZY/KJW2Rw/kvMyt0IAwlhU3nkn6gsaqNf4ZC0hotUpeRrIDHjf+NxurGUtKFJSoiSQFs3m18ijIUixklXOBRMRQNNu42fIkGep9faI0chSpyVYzQCXqPLTqjiEKRMBQFNt/HLlGu19yjmdg44Uv8XVgnw0ZoJukP9JISDc1si3fGUGcI3ceuUYbq3CN36y4VAOuOxfV6XUSJhhahBEOdIGSGXaM+qnOFxoQs8WAe11+qOknqlKhnHdePUYDb/EBNFgSb4tFgzhyboDob5gzxYAwFQ6ixpH9RnZWZjZUA5i0l/YXq/GSeKyeI4AIIk2G3KNczV4QZ4clg7kbSn8hTop4F/igYCoIgM1UvOp4d6hOkUEKYm6s6Do+Q58LMZgqgSwF3WK5nLiwwRFuYPVOz/JLZx3hrDLWGAH3sFnl2KCdEiSeH+RlWqHkXnDF/jbcitIClmg+jlSV68L1HrAyhBdxhuZ4Jar8LZBhhl8hTkKGHt8JQaxi+x55gcNA6XSFG5xytL2BmLukOee7NLNdvgCyFmq/JQzPbqAWGWsHQgapXX8+NmQ30GyDLRs13gqF9F/BdwEYtCCmgj90iz5ahp/jBIcsdluuZnrV8EzXUGgbvsScYGrROV4jROUfrCxzMLdR8+vasZfNdIcPLO3FHhgxvRWgBa+wH8iwYPsUPBhnm2AR5VnbAN8ERdok8BcN7+MEgwwOWIc8ZGdZ4KwwFQYASO0Kecwv89tcWZo/V/BCzY3aGt6ZLAXNsgjyFpFOClHgymJthd8i5Z2UBt7+jSwG5OALREfIsCDLFk8HcOTZBnh3qM7dQAMEFOAgzU/PDhOOUMFs8OswbqPkS5riwDh9iOhXgIFSh5pFYoqFFLoE5fewaZchzb2a5OmCoEwQbqApWp0Q9i/Q8YEau6szPUJ2htXz1fUnnAhwEHKv5VHZs0dA6lsDaGXaN+qjOuUU4daIU4CDoTK+fBwtCTvFgWHeOTVCdzut6ohXgIOxSze90JepZ4F3Aehn2gOqsLPDIe4uoBTgIXaj5UDwj8BpvDWuNsEvkuTezXBExFBVCz7EJ8iwIPcVbE3Ot90hRwAi7RJ4bC/xgwlobNT94nLHWGo9GigJyVa+qTxA6aA5r7bE6xyxV4tEICvYR5C7UfA4MreV5zRoDVcef597MckXGUHQIv1TzNChUqQ25KnlWFvHp7zEUHQqYYv+gmJxbhBefl6QqoI/dopicUsAWj0qSAhyUUGJHKAY7Np/h0UlZwEbNI2yB1ugzjNAEea4owP1bdFIWMFPzd4OVffIhxrVLNR+iF9bhd/7/I2UBAzWPsS2bOMU/hGvvsFzPDK3lMfpZDCWDjeyxOsdspMTfhUsy7AE9wTXJciZb2MFmttgJ8pzbB0cZ14zV/LZwY4Gv0p8hdQEzNZ8DJZqjjd5moNd/Zf6TAuZ4ElIXkGGFwo/DHcopoMSTkLQAByWM1byl23BuH/zIdCV5AQ5KGGFLff5OcP/zYza/xpNykAIclJBhI5Sr+ll/iy3aCLH5Ek+OoS/NdwHoS/NdAPrS/Aew+e9QdBeiSgAAAABJRU5ErkJggg==",
	minus = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAAz0lEQVR4nO2QQRHCMBQFGweVUgmgCBwwOABFIKFS6iBsBSTtNezbmZ13+Ke/ZZKTAKgmAVBNAqCaBEA1CYBqEgDVJACqSQBUkwCoJgFQTQKgmgRANQmAahIA1RwGqLXOzAMXHIkVn6WUjW1yJsCHuUxj8iXAlW1SsAsBKjMsBOj+2D3u8P+LueGIvPn/zjY5DLBDhIWZcSQ2nl/ZLqcC/DMJgGoSANUkAKpJAFSTAKgmAVBNAqCaBEA1CYBqEgDVJACqSQBUkwCoJgFQjT7AD+TqGUFYAKuYAAAAAElFTkSuQmCC",
	close = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAACL0lEQVR4nO2a200DMRBFZzqhBEoIFZAS1hUAFRAqIFQAdAAVkBIogRLoINyRslJebPyY60Syj3Tlj+x67hwpf6vSOF0A0jRdANI0XQDSNF0A0jRdANI0yQLW6/UdjmvkXVVXcgGg00xErNc38oJevzijSBKAQfc4npGRoKpvckbQaRCRV2TkSVUXEkmqgA8ct8g2Qc8kAX0G2V3e+ESfOc4oUgXMROQL2SdoZQnoMsjh8saNJvw1kwQYE4ODVpLg2SFZgOFZIBXv2VkCDO8iMTBmZgswGIX+gzWrSIDBKrYNc0axAINZkHm34SLAYBRl3LmPmwDDs7DnXVO4CjA8invcEYu7AKNkgZJ3c6AIMHIWyXmnFJoAI2WhlGc9oQowYhaLeYYFXYAxtSBiHP1NycsbilRhQsIxglZY3qgmwIiUELTS8kZVAcYJCUErLm90AUg1Tiw/ErSihGoCIpcfCVpJQhUBE8sHxDj6m1aQoAiVqeV1s2DMMyyoAlIWS3nWE5qAnIVy3imFIqBkkZJ3c3AX4LGAxx2xuArwLO551xRuAhiFGXfu4yKAWZR5t1EsgF3QYM4oEsAstg9rVrYAVqEpGDOzBDCKxOI9O1mAd4EcPDskCcDgmbT8iQyGLkTkEdkmaOXlR9BnkEMJ1I+kBtkdGPRMy48c6fSATkucUSQJMDYDr0RkhUEruQDQaSYic+QHnZY4o1GkaboApGm6AKRpugCkaboApGm6AKRp/gAGjH9QZ4lnzgAAAABJRU5ErkJggg==",
	favorite = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFN0lEQVR4nO2ZjXHaSBiG36+CkAoiV3BKBScqsFOBRQXGFRxUYLuCoAqOVGBRwekqMO4AV+A8O0JBMhIICQlm8DPzzmub3f1+diUBNl04nw1AF81nA9BF89kAdBLe399vsRvkmJtZhPeOod6h+J9YqCIzmjDCe8VQr1B8KMk1oIyRmc3UI6dowAvmqZwlDbjCe8NQb1B8qOrdzxhZj6eg7wa8YJ42RMhxizJ6PQWGeoHiQ23v/hVyvKA8I+vpFBjqBRrgivS0ITKzUMBrMxVPQcxrQ7xzDHUOBQaSnlGeKzNbCnjd0/YpGJpZrI7pqwHPWKANka13P4MxM53gFBjqFAoLtGP3Mxjn6QSnoI8GPGOBNkT2YfczGDtTz6fAUGdQUKAau5/BeE89n4KuG/CMBdoQWcXuZzBnph5PgaFOoJBA27v/nWISvBLmeerxFLRuwDrhb8hHAxQodR/lWZhZoBqw5kzFU+BI0ArFSj1Br1ZxOdWlVgNIaID9hTyl8pGn1OsytJq7SDxP26dgFwlaauNLSf8Tb4XvxFAp6yT+QTdogNrwRDJjvDbEf8TuUBtWaI7uib/CtyhtAMEH2DPyURte0YzgEzWAPMZYqPT0tSFBQytpgqEt1oEfUB3eULLWCsXCCZbgR4OcfGyAAqXur/UF1cGdgke8QFUD5tg1ysiKXCqV+9kVGesMIN9Am6Z4SuV+/oIyIit5BBvaggUnSq//PCPr6SNqW8g/1PZH76mVXIpVDfCU7nK+g46RnXkTyD3UdvHuBPvkvtQHShvgqFjI8chC9/jZUZHzGxqT80wlVDbAwYKB0sfIx5Pg7uwj/GwgV1d4qCKu+IBcE7wUQzthYR+LdcZNIMdGxTsM7YUAPhbrDJtAbo2LdxiqBYF8LNYZNYGcWhXvMFQbAvpYrDNoArm0Lt5h6CAI7GOxTtgEcjhK8Q5DB0MCPhbrBE0g9tGKdxhqBIn4WKztJoys4pnbFmIGSj+k5WlcvKNxAxwk5GOxik2IrOQ99zEg3kTFt+itine0aoCjJKknEhrjR6ck1tRK3t8fwjEaMMeuUcbUWiZVBbHG2APKiKzlaTtGA/7DfJQxtI4+JhMrUPEesLCa3zNWcYwGvGN5vpLUCu8EwhXiEatVDa0mk4uPuROQ8UY+A7wziLlU+i10xpWVfMytS9sG3GD/ooyFtTyS+yBmLOlvlDG0Fpdc2wZMVLwrP5HMGO+MkphTa3HTbduAOXaNMu5J5hHfC3PvsBvkmKPIatw7mBeq+KXHL+bd4I1o24AXzNOGoe05jsy5xSYqznOskPvmJsIrYX6g4pMgYc53vBGGGkMy71ieryTjCtmCobfYRJKn3SzFONaJ8FJY6x37A2MNa0TjieQQqLgTr2bm6QPrcT+Rp8NYKr2k5ngB1lyq+CT4zrgEPxhDjSCJUGlhGQvLPQF4PVB6swpUzRQ53LgqYjHOcpcWa8cqPgl+8PocPxhDjSCJiYqJT427MX8PlP49UDURmjB+KWCOJ37X9n+E88RKY8SMnyiNkTE1YqsBhhpBErGKuzBF31CoaiL0p/CPsKYnXtfuRridXqAHlPGLNW/wgzHUCJKNVWzALhZoTJIJvhfWDpQ2ovb6lrv8DsFQI0gy1v4EF8jteKwGECMQ87U/zklOQKjiTTDPAjUu/CPECsTXbUovsTJ+EGuOH4yhxpDYI3aHMl6RK3ymDiBeKNbXphFvyF1aMzXEUCtIypPkiXdyJJLgnUNMHxughJgrvDGGLprPBqCL5rMB6KK5+Ab8BjGAPF+3WnqKAAAAAElFTkSuQmCC",
	favoriteOn = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAADZ0lEQVR4nO2ajU3bUBSFz52g2aDuBE0nqDMB6QSYCUonIJmgbNBkgoYJCBPUnYCwQZgg/a6sFBE5xH4P2/n7pKMjhGK/+/kFY4LpxDkLICfNWQA5ac4CSCesVqtLakicmZlN6dYx0joM/4vK9JoJEq7oVjHSKgyfSXIBZVyZ2UQt0oWARypROQsEfKJbw0hrMHym7Vd/zZW1uAvaFvBIJXqbVneBkVZg+Ey7r/6aK2tpF7Qp4JFKVI05AgZ04xhpHIZPJd2TOgzMbK6GaUuAD5+qHq3sAiONwvCp6l/9NQNreBe0IcCHTxVG47vASGMwfKrwq79mYA3ugqYF+PCp4mh0FxhpBIZPFX/11wysoV0QLYBBE0kfSZ/0SKqi++Q9ycmSzFV0Tp7MbKEIKglgyB71mSQq0ieJit4HcrLQSy8k/UXOkn4TI6UwdCLphgxJjxwiSzIjP7bJKBXA8D3qnvTJMZCTgZVI2CbgmvpJjgnfBbf0K7YJmFEX5JiYmlmmDbYJGKl4/x8TYzMbaYNtAhIV75sP5Bh4Jn0ELLRBqQAHCZmq/wFjn/Hhrxl+ohK2CnCQkKq4jRzqTvDhU4bP6VLeFOAgoU/NdXgSdg7v7BTgHKCESsM7lQQ4BySh8vBOZQHOAUioNbxTS4CzxxJqD+/UFuDsoYSg4Z0gAc4eSQge3gkW4OyBhKjhnSgBDhJG6u65YWwlv9/X4T0EzKgL0gVTK3nCq8N7CPhD9UkXPJhZqgjeQ8CK6gwERM0Q9WJm9yvvO6BLPlnJY25VYgUMqd+kSwYW8ZlBrICRursDrBlbxJ0gVsCMuiBdcoeAIR1ErIBHKlG35Aj4QgdhJBgErKjOQUDwHMEvZPZUxYcn+8AXHOR0bWIEZIr/o+mYODckhm8ImNG1MRIEAkYKX/iUjFj0QsCxEvG1pEsSwtgC7wRGgmDRc0lfSR2m5P/gm3DMRHxf9UXcccwhXRsjQbDYuaoLeCDXLDKnd8KxUxUiKh/fAp8JjATBIufavcAH4ld8rgA4Ryper93n6WQHZNr+Q/CBBA++CedKJU1U/CdKGd8414yujZFgWNgt9Z2seSI++EQNwPkycXy9iHgm/taaKBAjUbCoRFIiaclCcrpxOGef6pGccy7pYIycNGcB5KQ5CyAnzckL+AdntUVQ5277GAAAAABJRU5ErkJggg==",
	recent = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFPUlEQVR4nO2ZgVXiShiF71SwsQJjBYsVLKlArGBDBWIFDyvYWMHTCsQKjBW8UIHpYGMFvG82BAmYMAmJ6xG+c+65HjH//8/NMCAYHTjHANBBcwwAHTTHANBBcwwAfQiLxeIHNlQui4cGyJKgDFliIWPMM947BjWChfiSrpDllkFTVcDf/sRGS7UhlnRHj3u8FwxqBIt6wobKiRkuwFfwuIfZgCbIQ12QoQjZwDO8MwxqBAtcYCsYaFWDh+zCp+pu4ZtkaELLe7wTDGoEi9wKgF95/PiAhqpmjmJJM2RJuDTDbU1fkq88uKFyfUdVxJKuuT7B98KgRjBsKQAI0APy0CavKEJ3DJuqAbTxJYXKdYo2yVBg9gzBoEYw2ALbRbHwiAEzfC9oORVbH31D62TI7oQ7taSPAB5RyFB2uM6grYfdSbpAm4xNyxC6DsDejQjvDdpPsF9ok3N6J3gjugwgQwkqsD/fMlSqjmGEoaQntE6GzkzDnddlAO8RM1CAb0EZX/nhNudvGg1t4fpQ0r9onYRa57gzBjWCxgvMGQba6kGJod7uYIIC010IY9PgPNgabhc0jbAr5MItw0zwEtS4k/QTFQTGmFgtoNYMu0AFGTozjoE2DsBC0wHmoToyhkjwLbg+lvQDFQSmfQAelqr8EnljjJnKgVYB7AtDx+ooAAv1QpWfCjb8E3wnXyWA93bB2DicBV8iAAs1p5L+QQWP1BzhtXylAHxJL2idE+pmeCVOASyLn6L5roIuUC9WxwFYqJsqn7MgMDvq7gyAoiPsAVkSCp7je0HNWP0EEGFXqODG7Hg1cAkgVsfD9lHTQt0R9oAKHqlrf1eJSwAvmK83ArPnsNSM1U8AQ729w7Ts3LEG1ULRBbbOCUUzvDWUjFUOYIIS9B5z137U9bDfaAXX1q6x9kELRRfYCurtvGYXlIxVDqCOBAXGPYQFtoLrauetfdBCvUYFXaDkDLtArgTG8SlC7Ubz1j5ooV6q8kvLCTUzvDXUDFV+61rHKxrQM5UD1F5gK7iudo21D1qoF6u8XQPjeDfqoG6o/AsTD1WRio/BXPtRc6jyITjn2gFeSZsALik6wz8dzBqqvLMemXWEV+ISQIRdoYJbik7wTwezTlX+f+DGdPBGaIQ9oIKEouf4p4NZ/8MGqOCSWWd4JS4BeNhvtM6ZcTyUPgrm9NXjP0OxyufAjdmxtT4aZpyqvP0fmXGE1+IaQKjy4ZJS/Az/FDCfh70g6wVj09UHIssGqcqfuFzTIML/Osw3VfnuW06YL8NrcQrA8k4TW/zMODTpE+bysBdkveDGOD5FmwRgG6Qq74IZjS7xvwZzPWFDvfGKfObK8J04B2Ch2QT7hda5plmEfzgV89wYx7tvaRSAhaaxyq8IlsA4vl3tCuYIVT6YLXPmGODOtAnAF2+G0De0ztg4nLpdwAyhthdvt/6AGVI1oHEAlooBLGPTcwj0vsIitMklvWd4I1oFYGGQUO+HYIcYG8dDyBX6edgDGmqbsWkZfOsALAwV6v0QMjRlqFt8L+jhYVdogjy0ydi0XLxlrwAsDDjC7rR9JlgyFKF70/C5SV1f+TfIE+ShTV5RSN0Z3pq9A7Ash7WDfEdVJGiGEpQx+DP+h+X1p8hDQ+UflPiqZo5G1Ei1JwZ1BguZKr9j31AfvKKIhU/VEZ0GYCEED5ss1WUQt2jK4jO8MzoPoGAZRKh8S1+gNsxRhGZdL7ygtwDWWYYxQoOlfOXP+XWekSVWfk4kLDpVzxh00BwDQAfNMQB00BwDQAfNwQfwP17cNV8ai58vAAAAAElFTkSuQmCC",
	key = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAACj0lEQVR4nO2Z4W3aQBiG32+CskEZwUzQY4KyQWAC2KDJBjBByQS0EwQmwCPABmxAH8txZMBuhBSfbe4e6dX7475Dd4/AiWRT4EQBJGiiABI0UQAJmiiABE0UQIImCiBB86mA8/k8oH6SoSSnfrCVdJD018xOdC1GauHyTtJvMlQ/OUiamdlWNRip5P3yb+QRGFuNhEoBXH5A7clQj8FB0ggJJ/oCIzcgYKr8q19mRf6QPjAhc1JmZmZrXVEnYEmVP2DF5gXdGyru8GJmz7qiTsBW0g9SMLaa31BX4Q4TakMKdmbmdMUjC3C6fIjv7CsFMJNQTyTj1cxS+oMOrDs1JYD1hNqTMiNmUrr19QxmnBoUsKTmpMyKmQXd+noGM05RQHMCEmpPyoyYSenW1zOYcWpKQAYzCTVVzpr1lP6gA+tOTQroOtzBKQrwKIA9CfVEMl7t9iuZUI2tX8O8ky8BzCdU7UOp6fUq2OPkUcCSmpMyK/Ys6MbXq2CPUxTgT0BC7UmZEXtSuvH1Ktjj5EtABnsSaqqcqr/LCTVVzpevX8O8k08BXYM7OEUBUcAbKdhZUwKYL896gzPtqEo4k5MPAcxuqAlpgy3nGtM3cC4nTwLOVGtwrro7OHkScKK+kTY4mtlQFXAuJ08ChpIWJCE+OUhacq6UvoFzOfkQ0FW4g1PgAibUhhTs7A4Bz5J+kYIVmxd0b+AOS2pOCl7sjldjU92+HM0+cCvpRLrMgDjlz6UyM7vj5eiASsl38ggcSYKAE32BkUqQ4HT5EOkzY6t5htUKyHiXsFZ/vwlHMq27fIaR/4KEATUhQ+W/rT6wFf8ncPG1PsFI0EQBJGiiABI0UQAJmiiABE0UQIImCiBB8w+wfHxfupj+qgAAAABJRU5ErkJggg==",
	check = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAB4UlEQVR4nO2Q4U3DMBQGnzeATRiBblAmwBsAEzAC3cBZgRGYgLBJNyj3CSHVqCVp4iRO7ZM+vT9t5DtnhVMDsKKpAVjR1ACsaGoAVjQ1ACuaGoAVTQ3AiqYGYFfD4XC445hzruX04moCIB843n54IcKO28lVBPgjL/YEuOV2svoAJ+TFOwG23E5WHeCM/Be7J8Ce28lqA6SQF6sMkEperC5ASnmxqgCp5cVqAkwhL1YRYCp5kX2AKeVF1gGmlhfZBphDXmQZYC55kV2AOeVFVgHmlhfZBFhCXvQKwOOeOa+sZQ+pH8T3A8dbzOTyojMAj7vjfLJfWrZxiR7G9xeTF0MCiJZt3MgH8u1F5UVnAMFDGzN7ZMe0bOMGPpRvBo63mFnlRa8Aggc3ligC3wocbzGzy4veAQQPb2xkBL4RON5iFpEXFwUQCDQ2MAL/DRxvMYvJi4sDCEQauzAC/wkcbzGLyotBAQRCjfWMwG8Dx1vM4vJicACBWGMdEfhN4HiLyUJejAogEGzsTAT2xrzFZCMvHBvNmQgSvGHHZCUvkgQQZyIck528SBZA/BMhS3mRNIA4ESFbeZE8gCDCjvPEPtg2V3nhWNHUAKxoagBWNDUAK5oagBVNDcCKpgZgRVN8gG/kPwZQpw0hvQAAAABJRU5ErkJggg==",
	info = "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",
	refresh = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEQElEQVR4nO2a7XHaaBSFz61gtRWsXIGVCiIqsF1BTAXYFSypYEkFCxWErWBfKgipIHIHSgXkeUeRBwGSQBLfPDNnzg/PcM896JOx6cq5FYCumlsB6Kq5FYAas1gsAuwevZlZojOkcQG/l/8fRcjTMzOnM6NRARuW90zM7Flnxs4FlCzveaWAEX5W7FRAxfITO8Nv37N1AZe4vGerAi51eU9tAZe8vKeygEtf3lNawDUs79lYQMXyhyJRpjlykmZmluKdU1bACBugU2LqRRETvDMMrXGiBeQkyh66pnhrygoIMKfsRedUcZKeKCLFG7OxAE9FCWOG9vG9wNxQUijJz39EsaS/0CZS5EtwaoihUggTYE4HLmEVckTYUNID2kTfzMZqgKFKGB5gTkcuwUOWWFkRH9EqfWtQgqFaGHwyJXjIM8IGaJWe7Xg6GNoKhgaY0+mU8CzpX7RMiu5shwujoa1haIA5nXYJjiw9fCsM7QRDy0p4ZfAIPyjk8TMHaJknskzxWnYuwMPQAHMqljAzs1hHgDxOxQtjQpY7vBZDjWDoagk92/EC1BVkiZW9uyzTty3uCo0L8DDYlxAh33iiI0KWKfaAcv4j0yNeSasCTgkKiLBvaJk/KSHFS7mYAjyUkKj42PxEAVO8lEsrYCzpE8r5QgEveCmXVsAj9hXlzKzmztSqAAYG2D16syNfBD3kiVW8G/iL8x1eiqFGMMwv74dFyNOzI90Gc8gUSvqB3iFT5Y6Vf6yCYbGyAnImdgI/lpJrgb1DpsodK/9YBXNiFQuYWc35dgjItcDeIVPljpV/rII5sYoFzJn1AT8aGzLttYBQO55v+4ZMsYoFzKzmqGwVmIELbJk7O+LdgDgv2D8oZ2I116W2BTgV38JeGTjCjwJ5vmERyulbzQtR2wKGkv5GOUe7DpAl1MopCXdWc0S2LSBUg6H7gCxDFb+M7+RYPho20qoAD4Pn2D3KcQzu4QeDDAH2A3nPeSXHCK/EUCsY/qz13+V6dsCnQjKMVXwJ+olCMqR4Ja0L8BAgUfE1NJH0YZsAbWH2I/YVLfPZzIbagq4KiFW8/3ocIXr43mBuhPm5Acp5QxGzU7wWQ51AmBE2QMuMCdLHO4d5obJvPkLL9GyH089QJxAowJyKF0SPU/bLTIp3ArMibPWb93y2LQ/9nM4K8BDMB0ok/YGWSZQ9lDi1hBkDbIRWmVjNU98mOi3AQ8AIc1ovweOUFZFoR/jcT9hQUqh1JtZgeY+hziFsgDmtnw45czRW9tN1ohL4nAcsVvZ/AqE284XPeMEbYWgvED7Ahlq/MG5ijlKUEypTFf5e/8zyU7wxhvYKRcTKztl71BUT9MLyKd4KQweBIp5FaNSmiAkasniijjB0UCgiFIeusnP7I6rCH+ZT5ISzeIp3ysELWOV3IaFWYFmnA2DoqrkVgK6aWwHoqrn6An4BFUmoUHe2hA4AAAAASUVORK5CYII=",
	search = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEq0lEQVR4nO2Z0XXaWBRFz63ASgUjVxClgsEVGFcQUYFxBcEVmFRgXIFxBVEqMK7ATAeiAs9+I7+JhLGRngQkwF5rr5MfdO87gCDYdOAcC8CD5lgAHjTHAvCgORaAG+Pl5SWW9Df2MUJHTwU5ztDhMjOzB3KrdF4Ah46Ir5hKSrApmaQJZdyRG8ewE14PfolDjLAtc0mjTRdh2BoOn0q6wS4OvswMLyhirg3QugAOf0ukep8nnKg4iDhIJuBxsaRYBf1X/8JV5DgwsynZKYZBcICI+IEJLrPAIU5ZOidrwTUTYohfcRVjrndFdkZQASwaET8wwTILHDtZNCeD4PqxuAae4zITrj0gO8GwMSz4SCRY5glTlpuRncCcVEURJ1hmYGYTdUDjAljqlkhV5QHd4XOyU5iXEJk2VEKjAlhmSNxgmQcW6ZMbg7mxipvoCXpyPLWWpdcugCUi4hldep6w13aJOjC/p+K+U+bOzFK1oEkBI0nf0LNAd/gZuRXYYUjcYJkze/1oDaFWAQyOiGd06bk2s5G2DLvMVf2+0OotWLeAIVFu3j37MYNzcquwS09v3wqfQnepW8AjkaBnYB3cgUNhn0zF/zI9V+wzJhuztgCGxSpe/mU+MTAndwI7DYkb9MzY5wvZmDoFLA97YlhC7gx2irX0pLDT2rOsYu2DGDZR9bv5FbPG5E5hrxnxGT1nFvBpUKeATNX325kFDOoa9pqo+sQMLOC+VKeARyJBz5n9HgWMVP1ecm0BH8t1Cngh/ochax+zDVhrpAMvoE/co+faNlRATpyg59Q29PNUE9hrpC29AjL9njfBkQ68gClxjp6BbehTYExcouc7g4bkTmGvZyLWL04t4K1p+CEM6hP36Jkz6JTcGeyUEI/oWbBTRDbGcC0MfCHKfGHgjNwJrDMmLtHzwD59sjF1C5gS5+i5s5a/xITCLhHxiLF+MbCA97/DcC0M7RP3WObUAt5zbWGXkap3/3/MLFYghrVg8FzVX2KmDL4gtwY7RMQzuvRcW8DHn6dJAamkWywzsMCXXgjs4F6FffQsMGGHuQKpXYCDBWbEZ/TkeGZbuCEye6TqS99xxewxGUzTAmLx6wueoCfHLywy14Zgbqq3r76fZtZTSxoV4GCZPnGPZXK8YKFMHcO8b8RIVVq/9D2NC3Cw1Ji4xGWGLPWdbA0zIuIW+7iKgXVw/wkqwMGCE1V/kfHMVSyXKQCuGxGu3CFG+BEDa1lCcAEOlh0TbtlVZOKjEh9Ycq41cK2EcIX2MdZbFniCywysRQmGrWDxVKv/hF1m9upcBe7fCTpcOmO9z09MxZ/iVLwtlhlYYAmGraGEWEUJ59gl7lkfcTh37f9gVqoOS+ikAA/L9cTCqv5+EII7uDv0mEPlZAXmpOqohE4L8LBgrOIm1lP1i9NHuENnKu4bUw6Sk+/CjFQdlLCRAsqwaEQk2FNBhLGK+4Ajx4ylZ2QjuHaqliUY/tG0LeGPL8DRpoS9KMARWsLeFOAIKWGvCnB8UMKZrfh6vncFON4pwX0l75MV9rIAx4oSrm3FT2d7W4CDEnoqvpDNcEwBOVlhrwuow7EAPGiOBeBB8y8bheVQWwi+twAAAABJRU5ErkJggg==",
	dice = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEgUlEQVR4nO2YgXXaWBBF31RgdRBvBVEHkSsIW4GlCoIrMFuBcQVIFYRUAO6AdAAVWKnAe2dlYiEJEBjYGHHPuef5JPr/zwwCC5s6zmUA2GkuA8BOcxkAdprLALDTXAaAneYyAPzQvLy8xJIe0EnMbEy25hwG8EwEuCQxs1QtOYcB5MQVlkms5RDOYQA94jtWSazFED78AByGEEsaYZXEtgzhLAbg7DuEtQNgw2tJn3DJwszm+sOo1BmrsEpia4bQOAA2jSRNsImppBmO2fSJPBnUFRBfMcRIRbblxsymqmBYg4NSSbe4jRzH+I8d8e6gHm+6h7H255Ea++QK6wbgFz7gLozxjkPmOhDU0SO8jmu9H69tSK5g2AiH94lIbw8ZIV7hNlIVh+XkXnB2SDxgpO0scK6CAD9jlczMYjVg2BoK8wMiFbeje4VN5JjYjo+lDmfcEwOtZ4GpXj+LOCMnfV1ATDDEMpmtad4x3BsOjVW8L79gEymHJ+RW2MsLH6FnExkO2W9GrsDagJhgiGUy29C8Y/huKKBHDPETVpnh3xQy1xpe148wwCo/sL9uPWt9zQRDLJPZluadgwxgCcUMJN1jlRxvrPnV8+sHqrPAmDVTbYD1EyLSKpm1aN4xPCgUFBKpmj+M/rLSK8m1IyJWnQz9Vc/JjbDHC1Ems5bNO4YHh5oCYoi36PzCmMLG5PL/JxhilTuuG5KtYC+/9hs6me3QvHOUASyhuIF4JTGisBnp/xYQTc37kH5ftwvs2SPm+6w96gAcigsoLOdH/zkkRuhZ5ifGXDcjT8rRB7DktfkJBljGm49oPidPzkkGsKH5Hxj/X807Rx8AzccqbvsqmZU+sLju91vllBx1ADR1TwxUJ7PV5v26Pt7YHp8DrA8J7bP2KAOgoIAYYQ+rrPya41q/LtYbia3540UTrO8TD+ikrE3I1hgeFAoKCW/Ks0pipea4NlZxbZVUxaByciPs8UwEuGSnIRgeDIq5Jwaq8wsjCpuRK7BmoObH57mKgU21AdZPVf8ylrIuIbdi+G4o4pYYSLpWnZ/Yo6C51sD6HpGq+ev1GP1umKsB1gbEVPVH71ZDMNwbDvfGY/HqqpnMSh92m2CvkEhVb2RJquLPWjNyBdYGxFT1tVuHYNgaDrpWcbtF4lXFAJtYYMzhU+0IZwzU/JZYMsOpuDPY/4n8D9YFxFQ7DsGwETb8RvRwSYgBbuMRBxyak3vB2SExxC+4jbkKnQBDrJJST0LWMKxBAX3iAXchwwEHzXUgqKNHDPETvpc7avO9VjCswcGp3r7KbmKBYxyy+VxHgnoiFQ9KX3FfHqnR91jBsMbrgRNs4gmnQjac6oRQV0D0MFJxq3/GttxYQ72GjXDYtaRrvTFjg5z8o6DOSG/Ear5zEys9gJUxPAsYRKzmp8rE1jTvnMUA9m3e+fADoPke8R2rJLaleeccBvBMBFgmsRbNO+cwgJy4wiWJtWzeOYcBxOI5BJ2Y5sdkaz78AN7LZQDYaS4DwE5zGQB2mssAsNNcBoCdpvMD+Bf1rrVQV2gStAAAAABJRU5ErkJggg==",
	copy = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAADwElEQVR4nO2agXHaWhRE91bw9SsIqeCrA0MFwRV8uYKQCgIVhFSQuAKTCvKowKSC4AqCK1DOGyIFYdATWJLHSGdmZ2dMtPe+NSBi29Rx+gJQp+kLQJ2mLwB1mr4A9CKkaTqU9D+K/+hc1pJWaGFmt/hJGGoVDh5hd2io+llLujEzp4q0WgCHj7HvKEJNcmNmX1WB1grg8P7Q/vAxaoORVXgmtFnAHHuPdlmiOYsu8LMgdyApkfQR7bIm9y1eiqHGYckI+4V2uTWzRDXBjDF2h3a5scBLoa0CEklfUMaDmQ1UM8yZqvhM+MYcX8xRDDXOgcVmZjZVzTAnxu5RRvBlYKhxWGyBvUMZ1yzmv1Y7zEqxHOaUnrH0wbpgJyfpCmWMrMI79DkwK8VymFN6xtIHy2BOhP2HjvHI7BXu/63TpRRA/lDb29kYlbE0s6GAa5wuoQCyv2CJqrG0SyqA3Dss9F3fZWmXUgCZUxVvYxk/0AYdYsXsCe6vd3qtBZA30PbeGqEMf/AJ2U4VIMPpFRcwwT6hjAcUk7vBK0GG0ysuwKm4/I0FPl/vcyBjZK+ogEIg/Etm5e++hwinSymAvOA1+xDh1BfQF3CFMkbWF9AX4NQAzEqxHOaU7lv6oIe8kwIPQYRTX0BfwBXKGFlfQF+AUwMwK8VymFO6b+mDHvJOCjwEEVMV/zs9s2Z+Khxhv1DGI3P8144SPAyhKZZDYPCafYiYYJ9QhiNmhNcKcxIVf/+wtD8/lDmGoVIITbEcAoPX7EPEQNJPtMs1UQu8FpgRYX6G94wPzJjjRwkehuAUyyEweM0hiHEqvg94JsR9xp8F2UNtn2ExynhEMflrlRA8DOEplkNg8JpDEOOXu0f7bNAKnUuEYrTPzCq8zwQPw+K1FOAhKlHxNdoUt1bxF6/Bw7B0iuUQHLymDOLG2FdJ/6AmuLWKh/cED8PCtRbgITLC5miM6iriG5qzntMJBA/DsrUXsAvxMRah57BirQ1+MsHDsGCjBbw0wcNw/s4XsJb0BmW8tcC99RyYM8feo4yZVbiNPZcqBSywdyhjZjUvxowIu0cD/eWaOQu8UQyVwnKJnt67a12OGT4/0V8e0YAZG7xRggV4WHCt4svAMxW3HpZc4SdDZoRdoamefpKbWc3PsmNULWCo7R85tsEPNKSADd44lQrwUEKipy+FunlA/vBrtYShylDCUNuPsW9Q3SzRmMO38p3PMHQyFJGIZVGMnlOGf7o7bf/U3ekFOKuAS6IvAHWavgDUafoCUKfpfAG/ARwrCl8jQadsAAAAAElFTkSuQmCC",
	play = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAACeUlEQVR4nO2a3VHbQBRGv9tBSoAO6CDQQToIVBBRQUQFiA7kDkwH6w6cCiIqiKiAnDuafcJgVv5ba3Vmztzn71iWZxhMhTMHwKKZA2DRzAGwaOYAuBNvb2/Xkn7itaQLSUGDT2bWc7PGcDSMf+RUuIkeG8w6xOgAjK8l/cZt+PiKCAtudhgmw/gLSX8xhU7SPSGW3GwYG6Di+OM/hiDpwcyCMmBsgFbDi28XgqQ7M+t0QsYGCJK+4z5oNTwRnU5ADgGcHht8IkTPPRq5BIj4+JoIT9yjkFuASKchxIJ7UAyTOUKASNDwfgg6ELkHiAQd6BfjXAJEWg1PRKc9cW4BIrX29ItxrgEcH98Q4YE7GsNkMgkQ6cQTQYgFNxnDZDILEFnjPSGCEphSgEjQEMKDbGWKASKtvvCLMeUATo939snfIKYewOnxxj74SpQQwAkEuOG+wzCZMwzgXNqG90FJAW5sw0/kHACTOdMAl1bwV+CZ8T+47yghwCteE2DNfcfUA/j4W8YvuRuZcoAF1ozv9AmGyWQeYIUVw9fcrRgmk2mAP+jDgxKYQoAX9Ee91QgMk8kkwCs2DK+1A+ca4AF9fM/dCcNkThhggf64d9oThsmcIMAKb/c5PGKYzBEDrLBmeNCBMEzmCAFe0Ie3OjCGyRwwgL/ZfXjDPQq5BPDhPnovb/YUcgiwQP/UO50Aw2QI0HB+4S48Y3Wq4ZGxASrOI45hhf6JB2WAYTIE+Mb5hym8oH/iS242GI6CCBXnEbfxij68VYaMDuAQodbH/y/swxuX8T03S3YK4BDhilPhhaQrXOMS25yHRwyLZg6ARTMHwKKZA2DRFB/gPwQpIFCVUoGlAAAAAElFTkSuQmCC",
	pause = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAABnElEQVR4nO2awW3CUBBEdysIJZAO6CCmg5SSVJCURAdxKgglpASnAvIsLgi80n5gLvx90tPeRqOxj9+tc2oA7JoaALumBsCuqQGwicPhsDazD3zFFWaYcIfv7j5xQ9T55zQNQLkN5wtXeA0Tbt19z71Anb9E6wBzucFuY6TglnuBOn8JxxSU23B+8B48u/uvnaDOj2gZYLDj73kPtu4+2gnq/IgaAFOoC6rzI2oATKEuqM6PqAEwhbqgOj+iBsAU6oLq/IgaAFOoC6rzI2oATKEuqM6PqAEwhbqgOj+iBsAU6oLq/IgaAFOoC6rzI2oATKEuqM6PqAEwhbqgOj+iBsAU6oLq/IgaAFOoC6rzI2oATKEuqM6PqAEwhbqgOj+iBsAU6oLq/IgaAFOoC6rzI2oATKEuqM6PqAEwhbqgOj+iBsAUFJQ+ZFTnR6QHmKHkaGYveAvf7j7YAur8JVoHmL/SaGZPeA1/OFBwz71Anb9E0wAzlFyb2acdn7Nni87FdvhGuYkbos4/p3mAR6MGwK6pAbBragDsmu4H+AfycuxQTHB+GAAAAABJRU5ErkJggg==",
	stop = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAABjElEQVR4nO2awVHDQBAE9yLBGQCRYDIgE+RMyACTCY4AZyJ6i7dHenq46aqreeyrW1+NmpwE4E1NAvCmJgF4U5MAvF2s6/rOvFXVoe6ba1V9jDFO7CaDtwnyn8yR58SZCK+sZDMA8ktV9dd35DTGWEqwJ8APcyhPvgnwzN5k8CQEWBlbCCAd5bHBPwEYW/CXjvLY4J8AjC34S0d5bPBPAMYW/KWjPDb4JwBjC/7SUR4b/BOAsQV/6SiPDf4JwNiCv3SUxwb/BGBswV86ymODfwIwtuAvHeWxwT8BGFvwl47y2OCfAIwt+EtHeWzwTwDGFvylozw2+CcAYwv+0lEeG/wTgLEFf+kojw3+CcDYgr90lMcG/wRgbMFfOspjg38CMLbgLx3lscE/ARhb8JeO8tjgnwCMLfhLR3ls8E8Axhb8paM8NvhPH+BaVQ88Ry74P7E32RNgqZl/lW2IcGZeeE58IX9kJbsCNERY6u+P8UfePXPhnZFfage7A/xXEoA3NQnAm5oE4E3N9AF+ART7ykGY1tCgAAAAAElFTkSuQmCC",
	loop = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEtUlEQVR4nO2ZjXHqRhRG760gSgVPVGC5gogKHq4gogLjCoIreLgC2xWYVICowKIC2xVErsA5O2IzEmjF3wqLwJk58834oV3dDwSCp3LmXArAs+ZSAJ41lwKwU3x9fT0SiYikInKjqjnZGp0qgOETETEFWDLsa4sldL0AQ4Z9bamEThVgoISMuMIy5m99baGELhYQEKkcqYTOFWA4ZgmdLMBwrBI6W4DhGCV4L4CTjojf0BcBPkmRZTLs64ElHFwAA4ci8icOMMJjklJAn9wbxb1g8FhE/sJYvhEK2HsGw84HM3goxc1KLN/PXFVjOYCdCmD4WEReMEAXH/gu/jB7XeEqC4wpICf3RnErGD6R4pmvY45PUlyT7+IJ9gyIGUZYpnb45eNNWR+65XkoboSFE6kffo5jNkvFM+xphplhhGWahn9Dkzmab5KpbECxERaOiFdc5V5Vx9IC7BkQM4ywTO3wBo4ZEC9oyfGax75LA40FsGhA1J3IUFWfpCXY1wwywDLO4Q0cE0rxCiiT8fhr0smmAsZSfNSVuWPRCdkK7PlIJFJlgc7hLRw7lvXzHWrDk+UsgMUC4g1NWv5msQHZCuyZyPp7zVbDW1hjSvxES449dRzfVMCI+IWWTwxdC/mAPROpFrDAeJc9WSOU4okrM1THq6CpgFciQsu9tvSmV4Z9UxH5A+c4YM+c3AnWmBC3aMlY55pcQ3ENFghlvcWebnhH7QqO8/+d88/JCq4CEqm+FOd64C3nsWGGjLhCyw0zTMkKrgLGUn03feDgEXkyMMOEuEXLvdZcwq4CUimuQ8sdB5sFTwZmGEv1SXxW1URW2LaAvm5xW9klmGFAvKBlrjWX8f+5gFiKu1jLXHcoYEr8RMtQHZ+jXYUZxlK9BOa6QwFjqR58rzVvIF2GGSbELVoemGFEVnAVkMjpfwy+EhFahlrzKnYVEMr6jURPT/tG6Jrzz8gKtQUYWORdRH6g5V73uAxYJyBeMBZ+MZLihiQnW4M9x1K9hD9UNZQaFGthkRHxCy059nSHk2eNgJhhhJY71piQrbDc8w1NWh7Yc0Su0VRAQPyDZZwLrbI8foYRlhlqzbXoC/adELdYpqeOy9dZgIHFxlJ9KRluWGxKOuG4gJhhhGUWHLv6N2+w74B4wTIP7Dkia9lUQEBk+AMtOfbUcSksj5lhhGUWGLuOOxT2jQizb4CWTwyb9mwswLBc+BXL9LXmzpDHBoQ5iQjLLDDmmJz0DvsmUrxfBVimrzXnWWZjAYblBo9o+MSQhXPyP3hMQMwwwjILjFcf7wP2DKUYfICr3LHnhGxkqwIMbBYLgwj/AcLC71KCfwuIow3PfhFxiwMMcJVnrfnmV8fWBbjgZMwJ1A1vmGCOPgilMMIAXWz1zFsUD4ICzPCxfD8fmDB8KjugeBAU8EV8J584YfCx7IGPAlKp/nZwDMzQqYhMGfxJDsBHAQGRSvUHSMsD5uiLVFiPoTPSCwcXYGgoIcO+ev4U8ImXAgynWoK3AgynWILXAgynVoL3AgynVEIrBRgaStjpTq1tWivA4ChhqAd+dvuk1QIMyxKmaG6WnnXLLynHovUCus6lADxrLgXgWXP2BfwLHdsHX6CG6SgAAAAASUVORK5CYII=",
	speed = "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",
	hud = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAD6ElEQVR4nO2ajXHaShRG760gSgUPV2C5AqMKIioIriC4gldCoILIFYAryHZguQLjDuQKlLODl4jArpYZ82fpzJz5JkP2XvSNA4hYpeP0BWCn6QvATtMXgJ2mLwD3oq7r78RYRIZyXiysqvpARqMYBReeEnMcyHmzFJERRZRkK4qtvF/8b0zwEqgw04gSYgt4IQZyWSwp4IoMohiEix+LyC9sMsOCBTsb5owRkVt0ZKpq5ECwLyUm+B2b3KlqIQFiCjCyeTEzhtplXnacyfSABTjYW8hmCY/szUkvMQXURJMbhpakF44YOU0BKfGEjoq9X0kvexfAwJgzRk5QgIXdNbGGvcHnG3zQwry9Blo4YqQvoC/gFh2Z9gVcbgEV8QUdI2YuSC+cMXKCAtibE3N0vKrqQAIoBmFoIZvvrSVmqlqRO+GMkSMXwM6E+I0pOh5UdSwBYgoYympwk6XwSVBWZVT4L1NM0THBEg9BgilOMMEmmbYU31qAhRIWxDe8JB65+JwMEltAQrygzUugwisN/DN1xBYwlu0bonPnTltuhCytBXDxA1l9vk6wyTNWuIsUv6Aj9Hc/ggSvsUmFN5SwlAAxBUyJH+h4w5zBRjxwxsjx3wVyopDN4mfsnZBeYgp4IlJ03DN0SnrhjJEjF2Bh74T4iY6SvTekl5gCaqLJV4ZWpBeOGDlNAQNZvVivYW/wGoMPWhhaE2uYF3PGyAkKsLC7JtawN/h8gw9amLfXQAtHjPQF9AXcoiPTz1IAdO5FsCSu0XHPzCnphTNGTlPAhPiJjmf2pqSXmAKmxA90VDhisBEPnDFy5ALYmRO/MEHHjL0T0ktMAQP558fqnRIr3EWKCTpKrPBQJJhikzdMKWApAVoLsFDCWFbtXhJ3+hE3QxYKSIgXtHkJVHilLS/WltgC5kSOl8SCAkZkkNYCuPihbH8l9oqFiBjZzRSv0XGPJR6Koax+aeM/bJJpy4uvYhAKKGTzS9FnHDK4InfCGSPHfxdICCObxT/oB3wp+kIM5C8jhi5IL5wxcuQCLOzNiTk6luy9Ir0oBmFoTaxhYMwZIycowMLumljD3uDzDT5oYd5eAy0cMdIX0Bdwi45M+wI+SQFww8yS9MIRIycogL0p8YSON/YmpJeYAoxsXsyMoRPSy44zmR6ngDmRo+ORvc0/bxFTwFi2b4QKWRVRkltwxsgRC2BfSvyPOTa505YbotYCLCxYyvbHzHPnVVUH0oJiKxSQEkY2/9flnHnDIQWUZJCoAizvJSzw3H8SXjGPuXiL4l5QxFhYgN/wnHjEBRdeyB7sXcBnoy8AO01fAHaavgDsNJ0v4A89YyFfPdhWTAAAAABJRU5ErkJggg==",
	notifications = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEf0lEQVR4nO2agXHaSBiF/78CKxVEVGClgkAFhys4UYFxBYcrCFRwpIKzK4ioAFKBcQVRKuC+Hc3GEkag1a6EPfibefNmPDv63z5kATuoXDgfBaCL5qMAdNH0WsBut4tF5BolyGA8R1spyETkWVW30hOdF8CmE+xvNEaxNGODHtAjZWzwzlDUCWx8KCL/oKH4kYnIRDu6K4IXwMYj7F80RiFZisgdReR4MIIWwObHmNl8hOpYoUwKtlKstRpK8YyoYysiN5SwwYOgKAhsPpVi84dYoaXwf034HK+F60TYGKUi8hXtk6M7rrOUACjyhtCpHN78Cs0Im0kLuO5QiuI+o30mGqAERV4QMpXDm79X1ZkEgBlz7BbtM9KW5Vq8CiBYgv1AEbL8RlOCLSUgzEpFZI6ukCVHI/V4JvgWsMYSVGaknq9KHcxL5fXdljFvhLdCUSsIM8W+oTLm4TTHO6Nm7g1zH3BnfAr4hUXI8kiIMd45zM6k+g6xZfYAd0aRMwRI5fWtONCOPq3tw/xYRJ5QmYm2eO60LWCNJciyYPgU7w0yzLFbZHkkwxh3wrkABsfyuv2B9vTqW2pyfCJHjjemTQGpVG//nwxN8N4hywa7RpaJOv4btClgKcXXW8u9BvrA4wpZZlJ847QsyDLFG9OmgEyqT+CRdvS+fwqyDKX4IGZZqepQHGhTwA4rM9LzFZBga2TZkOUL3hjvAhjofI2QEMcrj9NiA/O8BoaGOF55nBYbmOc1MDTE8crjtNjAPK+BoSGOVx6nxQbmeQ0MDXG88jgtNjDPa2BoiOOVx2mxgXleA0NDHK88TosNzPMaGBrieOVxWmxgntfA0BDHK4/TYgPzvAaGhjheeZwWG5jnNTA0xPHK47TYwDyvgaEhjlcep8XMimXvEIJ5TtcIDZl2WJmBOhzOOIVn1hy7RZafDEvws0GmDXaNLAsyTfFGNC6AQRH2hIxbJup4AhMacqVSPaHK0UAbHo25FJBKddBvhkT42SFbjl0hy0QbvjAuBTxhsbxwr2c6CtuHbDOpHo1tyTbAT6LoJAwYSvXoyTBQh4dNl5Avwn6hMjfke8CP0rQAs/mhvPBdVVN5Q5BxKdXD2oyMI/woio7ChWMpHn5lRnqmc8A6yJlga1RmoCfu0iYFLKXa7EodT177gqyZVE+sv+uJO7VJAU9YLC9spdBbJJZClpwCPuG1KDoKBWzl8E9U3gPPqhrLERQdhQJmUn2LeU8sKGCK19KkgAhbishf6D2xQmMKyPFaFDWCIhIsQq78QGVG6Biu6w+Rs/ENfhJFnUJxOXaFLF/qwrE2wdboD6ztNGOnFzewqUyqb00L9jTFX8HaOXaLLI+sHeOd0UcBU+wbKjNlYwv8D6y7xeaozB3r9v8WlD4KiLAN+ozKmL9lUjCU6k9uDM+qGkvHKOocShhj/yEXRtrDx+1eCjBQQirV84RjTLTh93lfeivAQAkJNkdf0SFWyDwfNngvKOodioiFDykoQoYcPbDxrfTMWQp4S3wUgC6ajwLQRXPxBfwPXUjIUJwGu3QAAAAASUVORK5CYII=",
	motion = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFHUlEQVR4nO2ajVXqShRGz6nAeRUYKoBbwcMKwAqMFRgqeFCBUIGxAkMFYgXGCoQKjBX49hjiDeTHAInggr3WXp8LMsOcQzKJ96py5JwagEfNqQF41JwagEfNqQHYCB8fH4a4QVdEHBEJcKSqIXkwKDYCDXgmOrjOharO5EBopAEU74rIHeYxpwEt8iBQrB0aEBA9LOIPTQjJvVN7AyjeEG+YZoHnmDChAR65dxRrhQa4snr6L3Aoq68dzGWgWCs0ICB6mDDBoWTPipaqzmXP1NoAijfEeqF/KDTkvYCfe5gwUtWh7Jm6GzAUkf8wYaGqjgDvubJ6GUTYUlWbe0OxFiiwQzyiwYRrVfVlCcdExBkm+Lx/Te4NxZ2hsA7xgI785Z3iDPkFxw1l9Qyx7LUJijtBUVfEGA2muaSwgPyCYw0xE5E2pplJvCfM5IfZqgEU0iO6Ej/n26LWmVCMR2ZgrCMiIZ7hOvZ1X0SmjJ/LD1C5ASy8KyL22+6jwSImLN4jC2GuDhHgORYRoi8i99rgRlmpASz4jnClnHf0WKwvFWBOQwT4L5YR4aDqvJvybQNY6FCyG1caW/jYyiIjciOYvys0DntYRksbuCyqNOCVcGQVW3RgZVE2d4bPcSTeV/qY14yRNvDgpFgKC/sg0syFb4zFTMna4eMMcYVDWd1rpnxmn6yVKg0IiTauE+FM4rPgntwaPsMQPewvzWPA54zJWlEshcX1iQcsYy58YyzwnqwMcxviBj00WMQ7OswfkbWi+C0stE+M8RzLCPFCKyyUOTvEIxos4wk95gzJ2lGszHLRrsSn6TnmMZf4KTAkc2EeV1Z/MVrnBWfCc0DZPHWwUQPSUESH8LCPZ5gmwpbmnAnLcc+4zgJ9QcbN5YdQ3AkKMoQv8SaWJqCQS/KL5bGvaDPNSBu4xVVh5wYkUJwv8e0rzYWmfsHhmKFkH6rs5RKQe6G2BlgoMCTamDCluD5p3zPEK9pMGPD+mNwbdTegK/HOnqalXNO858rqxrdQVUc2hHk6xBm+MD4id0KxVlhgSLQxYcBCx7we8HMPEz5fJyvBeEM8YFdiIrRz+LIDTTTAI24xIcQLfMM0LeXMkIow71Cy+0eELd3hTFCsFRbqSHytpxngLSa8sOgOWRnmtXM6kmXAXGNyKxRrh8WGRBsTIjSYsNGima9DPGMeU+bqk1vRVAM84haLaOlmp/+YuMEiWrrBfGmaaoAj2csg4UlVu1IR5uoQj2iwiMxDV1UaaYCFhbuyetuzvGOXxYZkKYx3JH6w8tBggp3DwztMM5P4idReEhFZicYaYFkW4Ur8hxIzYYHfLY4xV4SHHczjWrn1cVzIz23MI8AJx83kGxptwKZQ1CPRlWLuVdUV4FhDhHiORVxyfEAWcjANoKAO8Yx5fJ72FONLCsYYYoxXmMecMS2yEMWDgGK6Em92edjiJ2QGxhniFl3JgXGlNZa++ZNQiCPFdw7LTOJTOiI/YUxX4sdjg3k86Td3nINpgIWCXMnu7mlCvFCawLFdKT5jLAvsc6wdU4jiQUFhjrBwdCV/l79HD1/R4DpTDKwUH5GlKB4sy2b4kv3vM1/iBqUZ4bhK0WkUDx4aMZfy291It/wntd/SAFfK94Z/aMBG33zCb2mAId4wjynF98mt+BUNsNCEgOjhOte69oC0Cb+pAV3J3vbe0aEBEbkVv6YBFprQJ8Z4jk/oUXxIbo3iUXNqAB41pwbgUXNqAB41R9+A/wFKQNtQ8FHYRAAAAABJRU5ErkJggg==",
	theme = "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",
	globe = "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",
	chat = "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",
	next = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAABcUlEQVR4nO2QQVEEUQwF5ylgJeCAxQESkAAK1spKYJSAhJGAk6FzGy5cIMlb/u+qrlTl9lrL4MwAODQzAA7NDIBDMwPg0MwAmMa+72fOImnjWJIWgPFXzgWDNyK8cu0QpkCAnXPEMoIwBfZvnAc8YhdBmAIBTpyPxTyCMI1biCBMxT2CMB3nCMISXCMIy3CMICzFLYKwHKcIwhZcIgjbcIggbKU7grCdzghCC7oiCG3oiCC0ojqC0I7KCEJLqiIIbSHC/bIsG97hkUcixP/XuAc4cd7xjEf+f4Afxq+SXpY/wjJA1fjALkDl+MAqQPX4wCZAx/jAIkDX+KA9QOf4oDVA9/igLYDD+KAlgMv4oDyA0/igNIDb+KAsgOP4oCSA6/ggPYDz+CA1gPv4IC3ALYwPMgPE+KflO6uMxgeZAXbOkVVm44PMAFfOBYNVhuODtAABEZ45n4zfuJakBrgFZgAcmhkAh2YGwKGZAXBohg/wBToJ20FcSqvpAAAAAElFTkSuQmCC",
	prev = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAABeklEQVR4nO3a0U0DQQyE4XUnlHAl5CqBEmiFCqAESoAKODqhg2MmUaQoSp6yXs/K/iVr36Kb7znWklcAuNQVAC51BYBLXQHgUlcAONn2fV/wNDPb8LgkC4Dx73he2qk3ILzi7Z4kwNX4YwBw+VaXH32kW+PRt5kdmkNSAHfG/+IOAPjD2z0ZgIjxTAIgajwLB4gcz0IBosezMACF8SwEQGU8Gw6gNJ4NBVAbz4YBKI5nQwBUxzN3AOXxzBVAfTxzA5hhPHMBmGU86w4w03jWFWC28awbAMYveH5wl0mPZ94AG261DAAMCB+ttWfcZRtuNVGErgBsNoTuAGwmBBcANguCGwCbAcEVgKkjuAMwZYQhAEwVYRgAU0QYCsDUEIYDMCWEEACmghAGwBQQQgFYNEI4AItEkABgUQgyACwCQQqA3UH4AsCKt3uGk+sWAgBcvtXlR3t0hZDrj5LngLDgecL4T7wuSQOMqABwqSsAXOoKAJe6AsClLj3AP2KN/EFjvdEiAAAAAElFTkSuQmCC",
	back = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAACPklEQVR4nO2a61HbQBRG760g7iBOBXEHsSsIqSBSB04FcToIFSAqSDpAdGAqwHQAFZhzxzZoAK/80GNXu2fmzP0pf4fngFUiJwXAqEkBMGpSAIyaFACjJgXAzlmv1984oqq3nF5R7BTGX3Ey2XBJhDm3NzoLwPARx8Zf4AsE6Ow1fEQnD9+Ov8EJVrlV1an0SOsBHOPvMCPAktsbrQaoGT9l/CO3V1oLEMJ4o5UAjJ9wrtBuFa/GG40H2I6/wRFW8W680WgAx/hrnPs23lBsBNd4Vc3EUxoJEOp44+wAjJ+KyD8MbrxxVgDGZ7L5bv+Waw1gvHFyAMf4X4z/yw2CkwI4xueqWkhAHB1gSOONowIMbbxxcADG2/BM3pNroOONgwLsGf+EF4wvJWBqAzB+ISK/MTRWsvnsLMXBIQHuOWMJkxUBvnD3ouiEACsR+Ywh8qCqY3Gg6IQACwnzS+ABMwKU4kCxFiIUIvITqzzij7oH+M5BAYw9EYxch/5jcAcRMon1F6EdQ4twdABjSBFOCmA4IiyI8IcbBIon44hQECHneo/iWRBhwilF5BNWCSKC4tmEHEGxEUKNoNgYjgj/Mdch/2NkhyPCEmfqWYTGAxhEGMvmo/4Vqyxxph5FaCWAQYQRpxTPI7QWwAghQqsBjJoIuQ75LTI7HBFKAsy4vaHYCdsIhYh8xxcI0Nlr+IjOH06IQl7/sHLJ/jm3NzoPYBBhwhkxvpSe6SWAT6QAGDUpAEZNCoBRkwJg1EQf4BlNkehBfG9UQAAAAABJRU5ErkJggg==",
	plus = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAABeElEQVR4nO2YS27CUBAE8Y2ck0FOEnOy+EZOzSKz4yMhU1ivS3rq5XQXEgtPp8GJAN7QRABvaCKANzQRwNPYtm0mTtM0rYSCJoDxC3HmFVckXMi3YwrYiAYBShflaMH+CCAa9itdlKMF+yOAaNivdFGOFuyPAKJhv9JFOVqwPwKIhv1KF+Vowf4IIBr2K12UowX7I4Bo2K90UY4W7I8AomG/0kU5WrA/AoiG/UoX5WjB/gggGvYrXZSjBfuPI4CuP4Ty0fIFFpx+k3d5KIDxM/HLOyJfSFjJm0QA7yFIWIgz70hcGX8h7/KUgD1A6nH+BPeA/RFANOxXuihHC/ZHANGwX+miHC3YHwFEw36li3K0YH8EEA37lS7K0YL9EUA07Fe6KEcL9kcA0bBf6aIcLdgfAUTDfqWLcrRgfwQQDfuVLsrRgv0RQDTsV7ooRwv2Dy9gIf4/tD71AXMPNAEFEmaifv2VUFAFfAIRwBuaCOANTQTwhmZ4AX+azsZBFfIGSAAAAABJRU5ErkJggg==",
	sliders = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAADkklEQVR4nO2ajU3bXBiFzztB3Am+dALcCT4zQc0ESSYgTNAwQcMEpBMQJmgyAWaChgnqTkAfN7Fkxz8ktsGW7Ed6dEBc2fc9XKL8YOo5QwHYa4YCsNcMBWCvGQrAzvH6+johfPQkORgR4ErSo5nt1BCdKoDBPUn3OFY5C0q4JWtj2AkYfqr98KeyooQZWQvD1mF4T9JPPJc7SpiTlelKAb+IsdLcYvRb3vFzh699XOIIk1ya2UYVMWwVhpsqe/SvGGpNpmCtQ2wkXWDMI2t9shKFBXAzlxjhe7PQ/tE+5tbMFiqAfXnK/rl4KucP1wzIDLkFcBOfeMA2+Gwce5XA/gLiAs/hiuuuyRRFBWwk/Y8fDpvM3VOSivvbmpmnI3Jvxg2WxDW2wSc2GpKFsL+Nzi/gjuvOyRRFBTjEVPtH3vfGxRHGzMxspQIOe/uNSbZYxpprLskMhq3CQHPiO8aE+NkKTgHrHwgfY55Z65KV6EIBY+2f548wJvr+hsE2OsA6h7hHH5PMrOTEvEXrBUQw3ELSNzwmwBAjPGV5ZniXrEwnCoighJWkCZ7KH3QpYKcadKaACEpYEtf4Flv0GT4ka2HYKSjBkzTHr3jMMy4ZfKWG6FwBSQ5lxAQMHpKN0ukCPoKhAOw1QwHYa4YCsNcMBWCvGQrAXjMUgI3Di5ixpP8wJnrjovEXMk3QaAEMPiEWksbKssY7itioQxjWhsFd4h6jfIslJdyQnaB2AQw/lvSEDp7KihJmZOsY1oICouFdPGaLEQ5e4DG3VvIZ4EdhWBmGn2p/9JP8wDnDheQ/WOeJo4/JIkL8wrqdWsSwMgz2RLgY88hAPpmBtQ6xU/r9/xvWL8nWyC3gsNkJ+liGpzSfGCgkc+G6U6VPTLQ2wPdmjT8sZ29FBay0L+Actpbz6WsSrusQv7EN7tjfnExRVMBG53/6urU3Cojg2q9EG2wtZ39FBUyVPqqnEHCDL2QhXNclnrANrtjfmkyRW0DEYbMOlvETk1xayTM9rrkkrjFmiwu9PyH7CsgMhpVhoDXxFWMCvLScBxvW+sQDJplZg5/yVKFuAZ6ypyDEOT4yXMgal68nOMckL2Y2VssY1oIBl8Q1nsullfy5fBS1C4ighJX2v+VTmVnLRz+mkQIiKGGh/H9ySPKCU4bfqCMYNgYlOMRU+2eQLo7wBQNcM/hKHcOw1wwFYK8ZCsBeMxSAvab3BfwFzywoUFcqWy4AAAAASUVORK5CYII=",
	cloud = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAD1UlEQVR4nO2Y4XWiWhhFz1dBeBWMqSBMBYMVjKkg2IGvgjEVJFNBtIIxFUgqCKlgTAUPK8jbLIYVEFAMaHRgr7XX+eW93z0ioqaO0xeAnaYvADtNXwB2mr4A7DR9AXh03t7eBpK+YJZXM1vpyBytAA59Q3iSRuhgGREuMKCMOXlwDA8Gh3aI7ziVNNB+rJS87pEyIvIgGB4EDu8SDxhnE0Icm1mcrXOQAji8r+TwVaxx80AuXmAVYzObqWVaL2DL4eNDz4QcJCQL8FqX8JVYVsbYWi6h1QI4wIj4hZv8xCnDR+ROWMch7vEGN7lmnQXZCq0VwNADSc/oYMoaJww80wdgTV9JEReYEuFX1lypBdosYEl4yjM0s0ANYF1PUrx2loB1h2RjDBtTMeTYPvjOb8L6vor3laE1LDemrQKWhKd3nszMU4uwRyDpG6a0chUYNoLBBpJ+Y5b4MxqSrcE+LvGMWS6t4b2gjQJ85S/PF4aKh20d9gqJK0wZW8OPWRsFzJT/uvqXoe7J1mGvCXGHKXMz89WADxXAIPGBPSVPb7FZhtbCzakM9vVUvNmGfwzYd07uhWFtGOAHMUEHq/iHQSKyddjfIf7DKiKcsv9Psha1CmBjl3jAOLfxamYDHRBmWan4X8ImIY6txo3YcCts6BJLdHAbr+izaaADwjye+D2h3SVEOLQdJRhWwmYO8RvjzLLGmfjzgg0CfSLM6Cn5k8VX/pE5JsJL2/KR3FXAL2KEWeY42bboZ8CsDnGPN5hlwazXZCmGpbCgp+TSzzK3hl87h4a5ZyqWMLSKK3VbAUvC0ztP1vLj7aFg9kA1H5sNC7DAQMlnP8ulNXzsPBbM7xLPmKX067mqAF/J117KCy92ybOBM4TEFaZcc4YFmaOqgKmkH5hya2ZTnRF1z1C3gLE1/NFxbDjDhLjDlFvbo4AF8R1Txnb+Bcyt5BusqoCp8lfArZW0d8rUPUNVAb7yN8GQF38lzwbO8Ey4mLLXTXCgv+9r8NJK5i8tIIZFAtV8mDg1mH1JeHrnkdlHZAHDUljEU/FReMZCY/JkYe4Hwleeoe37KBzDYoHyV0HMTMnfXhF5MjCrQ9yhrzyPzDoiS9lVgEOE+AWzRDhT8kvrifw0mPEbMUJfxZ/tr+gyY0SWYrgVNnCJQMXf2qfOGj0OH5KV7CwghhIG4t3GKzwHXjA+fERupVYBKRThK/nT4QJPkTVOOPhMNdmrgBhKcAhPyeduoOJN8tg84UrJFRpw+IisjWGn6QvATtMXgJ2mLwA7TV8Adpq+AOw0fQHYafoCsNN0voD/AbEmb1BzRNUZAAAAAElFTkSuQmCC",
	remove = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFG0lEQVR4nO2agVHbSBiF319BnApOVBBTwckVxKngTAVABWcqACo4UwGkghMV4A4QFeBUoPt2HMmW0cq7suUjMd/MmzfDvN1/90daSwbTkfPRAHTUfDQAHZSiKL5iYzT8Kcf8px7M7Dt+MA7WADY+xK5RqnYySZc0Yo73zkEawOYnWm5+gEJYINeEmXqm9waw+VTSv6gLIzPL1CO9NoDND7Bn5HydO3TD5ua4yw2xC/QXWieXdEpugfeCod5gY1NJf6N1zsxzaZOfSPoHrXNlZlP1RN8NeMYSrbiyLZthzFT1puWMOcF7wVAvsJEh9oTW+cxmFrgXxg2wV7TOiZnl6oE+G5Cqfvg9mlmqABibSfoTlYysp8PQ2wAWcY6NUVcGaIhKFmiOQhiiASqZowXqygMNvMXf0NgANn+BXaPfiUuacIPX8DVgprcfSb86tzTgAq/ha0Cq+v37OzCyhnOksQEOmpBISrRigO7ROiP0Htj8ZX1DC1SSs/lcDRgKhqYUWAWTRo3vC5bVeV3BQQd1OhfqC5Y0wF5RBcsKXldw0EGxOfYFlYys4b46JKwpVf0WeLTA5w1HbAMyHegBJRTWlOqADXjAvqKSM/O82BwK1jRR/QXqO2sa40HENmCq+ovKlW15uembXdfUewMYk2r1GzqzLbdMh/xUkWtaJ7YB7tK6RyWPtuV+Y8wzlmhJTv4E99Ihn6l+Ln1jzAMehKFgKJYq8sBhTIFVkG+tSTw2n6negJFtuWrWaZ18E4qlqjdgTrFT3AtjCqyCfGtN4rH5ZyzRilOGzPEgDEVBwQKroFjrHMTfVX6TqLCDelEFib+r/CZRYQf1ckl/oJLWS458gVWQba1JPDhPdIg9oZIXM0sUgaEoKJop4tAhX2AVZFtrEg/OE01VP5MebcuhvIl3ch8UzfR+GjDG7lHJox2gAVNFPHiQL7AKsq01iQfniU4VsZYmvJP7iC1KvsAqyLbWJB6cJzpVxFqa8E7ug6IX2DUquTOziTyQL7AKsq01iQfnic5U/+7yzCJfzryT+6BoqoiDh3yBVZBtrUk8OE80U8R51IR3ch8UTXXkDRhgr6iCot55yBdYBVFv1kE8OE+0loXPxBd4MN7J26BurTBFvfMQDc46iAfniQZnfUQPcFDXdfkTKvF2nmzUIokH5YkNsFdU8oOo+1kUjZNvg+KZAu89sgVWQa61JvGgPLFUEWeRj8bJt0HxTEfegJnqn7+XFL/B30C2wCrItdYkHpQndoFdo5Jbou5nUTROvg2KTxX4BEa2wCrItdYkHpQnNlXgGtponHwbMcXJFlgFudaaxIPyxG6wc1RyZZ41tNE4+TYonirw/iO7wD4hx4uZJWohNE8uU+A51IahaCieKrwBqaSZlkzIZWohNE8u0//YgETL//8rySl+gh8M1uDqJ1pxYp4/gbdhqBMsoMAqKN55ri5Qfi/1Ow1yUD9XxHeD+4TaY+welbyYWaIOGOoEi5ip/ixwZy3fC+wTarvNuyaU3FnH2rs0IFX9IHScWeQXErFQd6LV3w5LRtbhAHR0boCDxcyxL2idCxZzi+8d6p1jN2idR/N8AoWwawOG2BPaJJf0gOYo124kWv7j5BglestOZ4+hnaAJE729JA/Fme14y+3cAAdNGGMzrZ7g+uYHmrD5B3wn9tIAB01IJE1V/2Togzs0ZfO59oChvUIjBliq5X2baKldyLXUHGVsfIHvDUNHzUcD0FHz0QB01PwHza+xXz+0ewIAAAAASUVORK5CYII=",
	select = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEXklEQVR4nO2ZjXXaSBSF76tgSQWrrSBsBRkqMK4gUgWmg5gKNltBRAXLVmC5gpAKjCsIrkD7zYKwxJ+EECAC3zn33Ngz8+a9a37sYLpybgGgq+YWALpqbgGgq+YWANqbNE0/Y33URYFOx2ShkZklagBDlWFwJ+kbCnR+Ekn3BDHDa2OoEgwfaj58m5hqHsIEr0WlABjeSXpCbcQP37Oaj4SqAbxggYoMUczFU50I+uhjA/QJ5Rma2aNqYGgnXBpq/aHvH3Zj/CzQUyzpM8rzgZ5m+F5UCWCM3aGModVMu0noayrpd5QRmVmsPakSwAsW6J0/7IQP+23Q16OkLyhjaDV+MIZ2wkUptoRLSs+cAtrqY/+gjH9pzX9vL0qH4aK2BuBUfGd6NjMnYC3k37EqUDoMxVJsCYVLz5wC2nLaHkAi6Sdf3+M7KR2GYim2hKKlZ04BbTntDuAT+pvvDfCtlA5DsRRbQsHSM03AtYF4lee6Z3wN1p3KA/D0bMffDYZ2QrEUW0Kx0jOHwpWh3n/3mHDln3gB9jhVC2BkZqG2UDoMxVJsCcVKzxwC14V6Hz6jZys/RfY5VQtgZ89bFzIolmJLqFV6pi5cFWp9+DfU5dqpcrDXqWIA0LOVADNKh6FYii2hUOmZOnBNqPXhPZFteEtjv9OvEgBXhNpjeA9nnNoWAFvvsBlbnvFKcCbUnsN7OOfUpgDY9hV7QJ6YbRG+E86EqjG8h7NOLQugsA9itkb4RtgequbwHs47tSyARMVLPTHbI7wAe0MdMLyHGk4tC6CDJZI+ojwxRyL8f9gX6sDhPdRxalMAHrbuDIH1UA0M76GWU9sC8LB9WwiJJKd1IttzeA/3OLUxAA9HtoWwSmQ1hvdwh1NbA/BwrCyEyGoO76G+U5sD8HB0WwiRHTC8h9pObQ/Aw/HVECI7cHgPdZ0uIQAPJXwIXTTl+FQNQE2nSwngGNCW0y2AWwBPKOPZbgFcVwAD7C+UsfwvcNYSNRjABPuIMu4pNsbPCn3FKn5CPLTFZ4OsJWowgFjFixKK9fCzQU+BpO+ogzJ6thiS9UQNBuBUfK55YgpG+Mmhn0DzD0W7KOPVzAItYM9PrIMyPrA+w9cwVAoFExUT9UxFEOKDCzRDxybQ/K/JPuqgPJEtfruk1y72HWW8sdbBN2KoFIr6AlNJv6G2MbLcJz/0Gqv4lB1Zbn2VSgF4KNzFYhVfEM/NyHLD0WMg6QXluWfPGN9I5QA8XNDBBugLOiev6JHBYi1Y9PaEuijjB3vyX69haG8Wl/VRoPmFHXRspporYahEORb9fEN9lKdnK3tXMXTRMHyg9XcFz8hyT49tXGwADO4HfkCh1vmBHAHM8J00EgDNhCq+8h6bLuqgTVQe3tNIAB5CGGN36JyM0KDq8B5DjUEIX7EHdGpeUcjgifbEUKMQghPN6PhPiTc09mJw77VoPIA8izCOwYShZ/jBHDWAS+AWALpqbgGgq+bqA/gP7Hy9X9sF3oYAAAAASUVORK5CYII=",
	import = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAACOUlEQVR4nO2Y0W0bMRBEhxXEJagElbDpwKkgvAocVxB3EKWCqAOng8gV2KW4A+Vt5AN0ij4s8gBrj3zAYH/Exc6DYANKapwugDRNF0CapgsgTdMFkKbpAkjTdAFksez3+x+MLOmFfEkpvTInLFYA5deMZzLyEwHfmBOWLMAk/SEjTykl0wldAPlwOPaG8UhM0oZD75lVsNMUSMCGcUdGthw7MIthpymwAKdKAjtNgQSsdPhX9YkcUyyBnaYoAhwOXjN2mkkC+0yRBDgcPZsEdpmiCXA4fBYJ7DFFFOBwfLUEdpiiCnAoUCWB96bIAhxKFEvgrSm6AIciRRJ4Z1qCAIcyF0vgjWkpAhwKXSSBz5tqBLDgjnFDrok1uSWn/CeB+02lAnicJf0ikRhSSlu9QQdThYCtpK8kEpNffOhgqhBwy3gkkficUtrpDTqYSgU4LFhJWum6yDr/zRzS0dff4X5TjYBrg0JZ5/8uDemkvMPnTUsRQJmsC8o7vDEtQQBFsi4s7/DOFF0AJbIKyju8NUUWQIGswvIO701RBXB8VkV5hx2miAI4PKuyvMMeUzQBHJ01Q3mHXaZIAjg4a6byDvtMUQScOXZkSAXlnTM7n9IVC3iQ9J0cM6TC8g47TYEEZE2//kOqKO+w0xRFgMPBWYcfPH5z6E6VsM8UScDcdAFdwL8fUZ/JyD0CNswJixXgICHr8CPKC3lAwCtzwqIFvIcugDRNF0CapgsgTdMFkKbpAkjTdAGkaf4Cn/FgUPeZouoAAAAASUVORK5CYII=",
	newList = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAFCElEQVR4nO2ajVXiWhSF96nATAXDq2AyFQypYLCCCRU8rGCwArUCoQKZCowVvFjBYAUTK+B91wQNJCE/OhrEb629tgvWPffuDQQUTQfORwHooPkoAB00HwWgzqxWKw/7gu7MbKk9pHMBWfhr5KMEBWYW43tFpwK2wq85NbOp9ozWBVSEd4zNbKY9o7IAgg4kfUa3BEtwd5uHXSMf5ZmbWagKWPcNe0vuOV+MFygtgAP72DXyUIwC5HC3+SjP3HaHv8JG6K055pwLfANDBTj0VNJPtCZGDh/lmduO8A5mrbA+cGNmQ21RVUAo6RLtYm414R3MSrAj9NZccN4JvkFpAQ4OPpP0A5UxtwbhHcwZSHIb++itWHDec7xAZQEODj9TsYS5NQy/D+wswLFVwtzeUXhHbQEOSvAxET7G3hWNCnjPfBSADpqPAtBB81EA6gxvj2fYBMUosOy3xn2icwGEv8RCPVH6WbvvdCqgJLzjMAqoCH+LhhSQ4HtFaQGEHEi6Qj46J9gJ7m5vHZ41oaQz5KG3Yqn0DyIxvkFVATM9/QLkmCkl1CY7wzuYtcJegjsUZ3JESh8gL9NQ6Z/oq/jFOUf4BoYKcOaZNgsoo0l4D/uDunKHZkLss1QN2X4jFEr6hvK0KsDDIlU3Wht+DbNC8TJCR6gp92jC/Jk6wr5DSVOlRdyhEfNifANDpTDAwyIVS7hFjcK/FNlZXJARGuhJjkjpFzOR0kd5qRYYqiTbONJTCa8anv0HSv84G6o5kdIvaSI1YGcBDg7hYVOlTBmc4H8d9nXBJ8hDXYiUXvkTvJLaAl4bgnvYJRqh57JUWkKMl9KrArLw18hHL0WCAqsooW8FXGEjVIe7Fp2jEfqO6kjQV0pYaoveFED4qdILXhPGlr1Fsm6FNSFmzVd8g14UQIaBpP+Qh5oQWHaVZ23TAhxjy4pb05cCZqr/5JknsG4FLJW+FBL8gWcVwN5DSf+iGF3kBzeFGR72B7UhsG4FOMaWexZ0LoB9Q6VvV2tOrcN/iDBnhF2hNgTWvYC55b7d6lQAe4baDO/4xWAXphXMmqnd098RWPcCEtZ+wh9oXQD7hSqGdwSWHaoNzIuUfs5vQ2DZXqxfYW35xPoEry6AuT+wgdJ/LIgE3BaqPPzYcq+rPKzxsJ/IR2tO7Wnmb2ygTW7ROVqqnJj1Ce7WD1XNBH1H2wSW7W+oAENDbQYdI0f+tjVjqwjvYNYC2z5EYNkBuH+FbTO2HTPbwPiy+YFl+xsqwJqp0ketjrHVHJRZCXaE8hyzboG7+1fYNgvuP8afBaNDlT9ogdUUMFT6mXwXY6sJ72DWVMUyTy17x+D+SK9/DfjK+hgvL8DB3FDl7TnG1iD8Gmb5mIfWLFm/FHBfpFcugLWPuR9/KIPZoYoljK1F+DrYY4KdoTYE1r2AG8v9t9jOAhzMH2EzpYQsXuAvBvMHkn6jNgTWvYAT1p7jD9QW8BqQIVK7l0Fg3Qv4x7KXn6MvBQxVf9HNE1i3Ai5YN8Ef6UUBDnJEav4sCKx9AfdowLoEf6RPBXhYjD6jOh4+J7AmVPEiXcUxaxb4Br0pwEEgH4tU/OD0XE4If44X6FUBjr9QQmV4R+8KcFDCQDzN0RfUFfeaDwnv5lTSywLWUEQovoxRs+tCngs0JXyC76TXBTgowcNGaKjUj1AZN2jhRPClGmJor8gK8dGahMAx3om9K+ClOfgC/gc9aSJfxTo5oQAAAABJRU5ErkJggg==",
	idle = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEEElEQVR4nO2agW3TYBCF3z8BYQLMBLgT4E5AukEzQcMEdAPCBJQJ2k5QMwHpBLgTECYwn2sS7NK4de4uCLWf9HRSL//zu0tcyU2TnjjPC0BPmucFoL1Q13VOOUGZpEItpaRK0peUUql/QEKhMPiEco4KDVNKmqWUKu2R0AUwfE65QhP0GFboiCWU2hNhC2D4CeU7auoYVuiAJVTaA5ELuKIU6nOJFgxXCnhNIelU0lvUpeQ1h9RwEnKHwXLKN9RlllI60z3w+lNJH1CXw/R7UZFELWBBOUFrLhlmSt0KZ0r1PwlfUkrHCiZqAaX6wxymB95NzhRqf2GuWXLmgBpK1AJ+UCboFgZ51HU4V1M2cOxR5yyEXIA5dhqEYzudsxByAeYoNf4WmFLO0ZprzuTUUKIWsKCcoDUXDHNE3QpnriiF/vCJM3NqKFELKNT/hdYwZ6BP1L/g9R8op+pzmB741HgQsoAGhirVvw0aSjEog32lNq9p+qfqv/MNX1NKhfZAQq4wVKb24z9FmXZjiUq1t0GlQBJyg+E/UubIkwVLeE8NwW0BDP+ZcqwYzljCjOpOQmYYfkE5QZE0t8Oc6op5AQyfqX3s7XKDmrBLQlcawW+/HC3QK9TldRrp9xAJmSBwE7T77t+gnKAr6s7gO6EsUXcJ7p+ChEwQ9BslR2uOCHlBNYP3lHKO1izxPqC64bGAmtLlJSFXVDNYZ7pze+FtztzFbEbImrKBfGbPLtiH+pvNyBcaEPtQf7MZ+UIDYh/qbzYjX2hA7EP9zWbkCw2Ifai/2Yx8oQGxD/U3m5EvNCD2of5mM/KFBsQ+1N9sRr7QgNiH+pvNyBcaEPtQf7MZ+UIDYh/qbzYjX2hA7EP9zWbkax58XqB7Ie+oa+DXG/gONymlTI4kZIK8F5R36F4IPOoa+A0t4BK7KdWNUeHug7yZeE5HL9BfEHjUNfDbtoCfKMeukiOjwm2DzJnaP2Hl6BXaQOBR18CrpnS5QUs0x6qSMwm5Qv7eAITuXYN2IekzapilO9/+0K8pG+j3znvjbk7+wQFof6dkaqlov6ZuoF9TNtBPlDDczck/OABtU98bd3PyDw5A29T3xt2c/IMD0Db1vXE3J//gALRNfW/czck/OABtU98bd3PyDw5A29T3xt2c/IMD0Db1vXE3J//gALRNfW/czck/OABtU98bd3PyDw5A29T3xt2c/L0B4CUzrKi30O716W0y0MoU/GXoXdzNGWJJeYPWlGofeioB/ZqygZ/fZuDHmdqHpEJ/uKadU8O4vbgnDDKnfEQezNKWf7H3wn0BDSxhSXmDLIS/+w1RC5hQSu2+hGtUsIAVNZSQBaxhEcfiLznosYtoBl8w+Jn2ROgC/geeF4CeNE9+Ab8AE8AGX+HuleIAAAAASUVORK5CYII=",
	walk = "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",
	run = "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",
	jump = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAACuUlEQVR4nO2Qi01cMRBF71QQdxJRAaQEOnAqgHRAB4EKHCpISpgSNh2khKQCckYQBa/ZZb/vPck+0tVF7PPYc0ydMwSQrhkCSNcMAaRrhgDSNUMA6ZohgHTNEEC6ZgggDU9PT4n6Tq50eu7N7Au9CDYJuKduyLm4QMKKnp1NAlzSJTkXXQt4YPlbehEcIuAbC3ymFw97fKVC9opc8+5fWsNIAwddmwUEi5fADoXK+s+jmWWtYaSBw65awB/ygbxmsRJ4f6Gyah7tCAHX5E7SR/KaxUng7YXKqvlJrnjrb7rCSANDXLWAT2RFXAuWwLsLlVWzcfnASAODXGsCzMz5f+Jv1wIl8LZCZdVsXT4w0sAw1xsCBPyWKNeCJPCmQmXVvLt8YKSBga4NAgJ+T5RrARJ4S6GyanZaPjDSwFDXFgEB3yTKNaME3lCorJqdlw+MNDDY9Y6AgO8S5ZpBAncXKqtmr+UDIw0Md+0gIODbRLkmlMCdhcqq2Xv5wEgDF7h2FBDwfaJcE0jgrkJl1Ry0fGCkgUtcewgIOJMo1xklcEehsmoOXj4w0sBFrj0FBJxLlOsMEphdqKyao5YPjDRwmesAAQFnE+U6oQRmFiqr5ujlAyMNXOg6UEDA+US5TiCBWYXKqjnJ8oGRBi51HSEgYEaiXEdIYEahsmpOtnxgpIGLXUcKCJiTKNcBEjhbqKyaky4fGGng8nvqhvzjgktX9N4wK1GuPSRwZpLlAyMNPCBRP8gleeDSW/pgXua5dpDAt4XKqjnL8oGRSWCxRLm2SOCbSZcPjEwGCybK9YYEPZNVc9blg0kFBFskrHP25YPJBQQ7SJhk+WAWAcEWCZMtH8wmIHhDwqTLB7MKCF4k3OmZuymXD2YXMDdDAOmaIYB0zRBAumYIIF0zBJCuGQJI1wwBpGuGANI1fwFpuWxQDfPfYwAAAABJRU5ErkJggg==",
	fall = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAADa0lEQVR4nO2Z/3HTQBCFdytAJYQKEB3YFUAqQOogVECogFCBnQqSDqwO4lQAJZgKjm+T+DhH/nGyLR0Z3Tfz5jH23e2+9wdDgsrIyQWgUZMLQKMmF4BGTS4AJcE5NxGRGTJqVW0kASkL+IVdyDO/KeA9PjiKkkABDvNQQJJdkgw1yJ8LwDzkT7JLkqEG+XMBmIf8SXZJMtQgfy4A85A/yS5JhhrkzwVgHvIn2SXJUIP8uQDMQ/4kuyQZapA/F4B5yJ9klyRDDfLnAjAP+ZPskmSoQf5cAOYhf5Jdkgw1yJ8LwDzkT7JLkqEG+XMBmIf8SXZJMtQg/9srgJ1/YFdoiWpVNT8K3jpbATxVYjNkfsNTX/EooocyZCIiC7RmiaaqusI7w3sO8/BO9C4hPFNgC1SiNVON/I+W6KEMsgEPKGSJpnpECbznMA9vRO+yhicKbIFKFPKR55b4QToNZeBcRL6gEBs01Y4l8JbDPNzvukuBLVCJQm5VtZJIOg01GHyPfUIhSzTVDiXwjsM83I3ehasFtkAlCrnVDuGN6KFrXoY3IvIBhSzRVCNL4B2HebgXtQvXCmyBShTyiCY8s8KjiRr6mpclGmmXcM8Cl/hBeMNhHu5F7cK1O+wzCnlEE55Y4Z2IGroNFimwRtolzFmkxvfC/c4FcGWGVbLJ0eGNg0P3wUIF1sgRJXDXYR7OK7YTjs+wSjY5Kbyxd2gMLFZgjXQsgXsO83BWsa1wdIZVssnJ4Y2dQ7vAghfy/JfgOxQyZ8Eab8Edh3k4p1gLjs2wSjb5gy64ssJPYuvQY2DREmukXcJ3Vb2WV3DeYR7OtHbhyLWIfEMhFn7C8SV+Mq2hp8DCJdZIu4RaVecSwFmHefh+Yxe+ruT53/chZw1vbAw9ByxeYo0cKIFzDvPwnd+FryoZILzhh54TApRYI3tK4IzDPHz+tAsfVzJQeONpaB8QpMQe0GtqpQS+d/zZw2fKR5W0wxvRP9x0pbcCjD2BLtEdCtn2mVErhUlP9FqAsaOEFSpQyAoVKKTWHsMbvRdg7CjhELX2HN4YpACjYwm1DhDeGKwAI7KEWgcKbwxagEEJc2n/VmnNT8Jf4YMxeAHGjhJuteNvc85BkgIMSriWfz/k3BD+Bh+cZAX8L+QC0KjJBaBRkwtAo2b0BfwFO+h+UMXWKEgAAAAASUVORK5CYII=",
	climb = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAACYElEQVR4nO2ajW3TUBRGv7tBmQBvQJigzxPABsAEdTYoEyTZIJkANogzQdMJaDfIBuFYyFJ+bHhuTGzH90hHV6r04nePmqp/ppHjAXDUeAAcNb0PsN/vg6RPOMGmvEjamtmCWUmvA7B8xpjhpRQRPjLP6G0Alk8k/cK2mBJhzjyizwGCpDW2xcrMvuqEIQV4xgxjmeDh22djZkEnDCnAxioWqCP2vAfAXhK7QB2x5z0A9pLYBeqIPe8BsJfELlBH7HkPgL0kdoE6Ys97AOwlsQvUEXv+vwbgEg+M4nvyRM25wwmWbKxigTp4dlCXAbjAE+NwgUtZsEDGjILnB3UVgIcXF51hm6RmlisS7hDUYYClpC/YFlMuP2dGwx2COgyQS7rHkilu8S0Uv87aMRvBHYJ6FCC1Bp++bcAdgjyAB1hjycY8gAcIOsEDYOvw8FwewAPcY0lqHsAD5Loi3CHIA1wYgBdJJL3HpsxxgiWpDS0AL5Ax2vqZPrUhBag4fCnvePiOeTUqdthYgwBzxgO2wZQHF693Vdgh6IIAuY6/iD3jDpuwxZ88NFcHsENQiwFS62iRt8IOQR7AA6yxZGMewAMEneAB8AwO5/IAgw+QMWZYsmCH4mNH3HKApY7/PPfdzB51wk0G4P6JpCe8w5LUKna4uQDcPZH0AydY8mpmiSowPIMXyXUcIMMt9plEUpD0Ge/wkG9mtlQFhmcQYKnj98+QWVnFv8mX1AXIGDMcOiv7y/IFlQEKiLBlfMAh8oqPLL/UPzCshQgZY4KJ+s+L/pizeK5IDEeNB8BR4wFw1PwGghb3UK5y8wYAAAAASUVORK5CYII=",
	swim = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEmklEQVR4nO2agXHaWBRF76sg2grCVoBSgT8VRB2EVGBcQUgFIRUsrsC4gkgdKBVEriByBd7z56MYbBCSkIM96MycuTvrz9PTtcC7TkxnzlAAnjVDAXjWDAXgWTMUgJ14eHgYSbpEJylGT46ppO9mVqgDzP1ETBXmegqFmddmlqpnOhXAklNJ3zDCXZR4xcJLNYSZMXGDI+1nhZ/NrCR7wbAVLDqX9AWb4EtYkLUwMyZ+YISHyJn5geyFVgWwqFNYtA0TO/DoMvcXMVJzvprZXD1g2BgW/UE4PXKPc4VH05PgXNI7rLhlWf/vd8LMqaT/cJPvuOR1OV/3r51LGuMm/1rHz5lNGhfAIhHxGzeZ2JPvLucS4gY3+YdzJfkMzqeSLrDiO2dn5B84ExGFtov9bC0+Y/bRpgCn7cf/JwvE5DM4mxNjrJjYk6IqOPtAbPKBs/71W3Bsru3Pnq/Ww9vgmAIyM3PaAWdTbX9XJ9awAM7t3IljCXGDFZntuX4bdl5sFyzgtF3ALQv4pZ7B2VT9F+C0ff3M/nIBI0m/sOKKBRbkMzibqnkBqR7PZrbnpjjndMoCPOslEiy4+ILcCedSPd6UZ2L7C4iIuQJzzpXkMzjndOoCmsKyqRoW0BRmOg0FDAX8wIrMhgKGApyOZCgAe4dlU20XkGOJxxBhjBWZvaECXoLMhgKGApyO5G8VcIU5HkOM37AiszdUwMTO/KfAxM6sgJGkkcJj612wbE52hplOb6WAl+DVFsBiETHGLVguI3qD6zi9lgJY5hPhFBxpP/naFcvekp3hmk6nLoAlvhAzjLAtJa7wq3X4fT7XdjpVAVw8Jm5wpH5YKvz+PycbwQ5OpyiACyeEv/k6MtwkwjEeYoVX3EihA7BHTEwVnqQcC17n8w+ciYhLnIqvK8zOyb0Y1sLQX8RI29zjCpdcINUOeF1ExJjgVNt/qvOUpVo+EZusr3WJM4yw4paZCbkXw1oYnhNjrLjFKYNLsjHMSYgZXuA+CoVivT/rrsG8iPiIydpdZHbgbdKkgJhYKjQ7Y+CK7AzznPj1t+qLqCgUfIrTYe4xYd9UNRws4KVoWURbrnHGzZdkLYYnhSISovIdduUOl0JuvFBDDF8FFBERCcZrDz0Zd1gofF6k3HROtsawE+uFx+gUiDHCHEssFD7IcrIT62vEuAUzU/VE6wJYyin8yEmwKSsvi1+TrwrDRnDjMfENnbpT4lLhZ36hV0CjArj5L8Rc/bJUx/8vOAT7XhD+rZIRtRjWwrAFcYm7uMNU4f2eY4kjBeO177GOucITUZJHwa5O4a/ROAX83Bm5F8NaGPqbiHCTW1wwPNUBeH1MTBU+M97jLkpceZnpZzeG+RHxEWcY4xbMq73H2i96uECqxx9J95gwM1UHmDVV+I6/x30UCk+TN9UjP3GMnpGCCca4j8x6+E/hiJihZ8HAkjwKZk51uIhjucbZoX0NTwZFzMWS+A77IsM5N56qAYYnhyISorJLGXe4wgU3XqgFhq8KynAK72vvSIELrMjQk2MhPie4af/PnTA8a4YC8KwZCsCzZigAz5qzL+B/hc8uX6DPyq4AAAAASUVORK5CYII=",
	more = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAABPElEQVR4nO2S0U3DQBAFdztwB6SE0EE6IFRA6IBWqAB3AHSQDnAJSQfuwIyUn2Bfgh0+TuK9kUb7tbrV6DLEcQCUxgFQGgdAaRwApXEAlMYBUBoHQGkcAKVxAJTGAVAaB0BpHAClcQCU5qYAwzA0jAfcxIl9RHxmZs/8ldr75ywOwONrxjuu4ieHiHjkiI55kdr7YxJnw+MN4wtXUeYQEfcc0TMn1N4vkTgbDthFxBte4zkz2yhQe7/E0gBtRDzhNV454IU5ofZ+CQfA2XDALv7wBWvvl1gaoGF0eIcljrjmgJ45ofZ+icRFcMSa8YHjI4645fGOeZHa+2MSF8MRDWOLmzix5+E2ZlJ7/5ybAvwnHAClcQCUxgFQGgdAaRwApXEAlMYBUBoHQGkcAKVxAJTGAVAaB0BpHACl+QZ+NaVBLRQUMQAAAABJRU5ErkJggg==",
	sync = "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",
	share = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAGtklEQVR4nO2ZgXXaWBBFZyqIOghbgUUFK1cQUoGhAuMK1luBoQJDBSYVABUgKjCuYOUKtHcCUr6E9CUwXpPF95x3Xg768/7MJAa8q3LhfC4AXTSfC0AXzVkvIE3TELtBG1Ud4yfnbBfA8B0ReUYZCxH5ziIS/GSc8wIiEZkjlxjZEjZyIo5eAA3eYJGIhDu1ZcQAd7gX8iPZX4CRoGtVjfE3c/ACaKyHPaCOHE+3aQDuiaR6AUaC7siYyBtR1BqassGH6K10aT7Ga+GuSOoXkDEkZ4wfTesF0NAIu0VvZUzTQ9wL90VSXMAr+oLKTMgb4EehqBGa6WFPqMwYWQMxflK4M5LiApZoIiKPqMxCtm+OCX4QihqhmWesI794RREXxvi7wJ2RlBagqtHu9Rn6glxiZEvYyAEo8sKFfdnfepeL7MJ3gTs7IvINjVDGUlmAAM9DbIa+IpcEXesBvbVZwES238YyxlwwxE8Gd9iwkWwVoiqWuluAQU2ALUTkCrkkaKCqM7yRNgtYYSHK6BIe42+C3I6I/IV6KEBN/ODeHp5DRoCN0A0qM9AWH5NtFpBiOYQ21vggLsAeUF8O446rR/geZNrrt6jMhJoBXosiL4SfbAFE9bBHFCAfa5Qgw3zBtSO8FrL7ss0uM0MDrfmEaByG4BTLIaixpgpiHrG+VPOCZibiF3Ik3BEJGegLconRtVYsQZEXQlMsh5DGGhfKA2yOQlTmBd0TOZETwX12zwx9RS4JutbS+5ciLwSmWA4BjTUulK+wELm8onuiRvjJ4c4AW0iLT4jGYQg7egGUPmJ9KbJGfWJi/N3g7gAboRvkkqAu928EGochKMVyKGysMSgbYg/IxYaPiEjwd4ceAuwZmbtc6+69pnEYQlIsh8I2NR0RWSH34o8Yfo5C5FLoo80wKZZDYZuaORbJL15RRGmMvzvcH2DWQ4hc1sj6SPCftBkmxXIo9tZwvIc9IZeBnvCd3gf3B9gchchlb3jDO4xBYIrlEOCt4fgz1pFfLNX5Dv+ecHeAzVGIXCqHNxR5ITTFcgipreFoDyv/7ds7boy/K9wdYHMUIpfa4Y3aYTIITrEcgmprODrDvqGMqar2pQXUBtgVClGwU4gM+4Y4xivZ1c5RiFzWKKI2wSupHSaD8BTLIayyhmMd2X7kuHj/9qkJsRsUyX7zZe7IGuEFdhmPyNylcXijchgXLkixHAIrazg2xB5QxlJrfvY5e4P1hQalPT/I6+E55ITYHAXIZaot/+VVDuPCJSmWQ3BlDcdWWIgyBlp65+eMPX9E5oeyVGehu6w5CpDLVFsOb1QO48JFKZZD+F4NR6yJf5DLH7r7url7fovuxY/9s13I9utqR7Y/HhlL3S2AvBCbowC5TPWA4Q1FXrgsxXK4YK+GI5FsG8pYcyzE7Zn5E+pINT/QzERNgv+EukiKmUtlAbwe8md7PUAuUz1weEORFy5MsRwu2avhyL1s//NWxt+qes/rIX+eowCVscGHnNtIBdRGsq3NWKIhstcC5DLVI4Y3FHmhkRTL4aK9Go4sRORPlDFACXpEAXJ5QX1iFuKBzEi2w2ZsZJtlcpnqkcMbirzQSIrlcNleDUdWWIgyxugWlZki+1tPcC9kRlJcQBVjsob40SjyQiMplsOFezUcKZyp4Y7SEd4KIiPxL2CgpU+ZDGpDzHqNMS97w5QhLMVyCC3U8DjA/kF1vKIeZQs5AHIjqV/AQOuHH2G3yBhzbojXUhimCgJTLIfAQg2PI6lv1IaPKInxg/DkDrRmeIO6FMvhbKHfMt6HBnneQB5HUt2o0eX4wcMbNbkD9QxvUJdiOZwv9FvG+9AgzxvI40j2GzUG2tCsD3IDbCHbX5CMgbbIoy7Fcqgp9FvG+9AgzxvI40j2FzDVN3w0ZZBtSwjRhryNtICaFMuhrtBvGe9DgzxvII+twRXKWHPEXvsQ6MfbbxnvQ4O8xkCOjLBbtET2jp/gHwK9NPbr4n1okHdQ4EdDuwf1631okBdjVyijS6a9dnbQa4itUMaaXu21WtosYIZ9QxljQof42UGvEyn+Cj3VhjfjNgvoYU/IpUtwjJ8N9BliK+TynT5neC2NCzAI30jx/7Ym6FrPZAn0F2JzFKCMF1XtSAOKGuGCHvaEykxk+yMR4/859BVit6gv+3ynrxnupdUCDC4bYXbZ78CY4Yd4I60XYPwmS2g9vHHQAgyW0MNG6Cs6J17QkOFneGsUHQWL6Au/6sr2u/oV+gjWKEazQwfPOHoB/xc+F4Aums8FoIvmcwHoorn4BfwLWwzaXy/wdQgAAAAASUVORK5CYII=",
	edit = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAAEVUlEQVR4nO2a4VHbWBSF760gLx14K9iXCtZUsKYCRAW4g4UKAhVYrwKSCp5TAaaCDRWsqID97hjNPMWSJTsGnjDfzDfnRyzNPSchYSaoHDkfA+BR8zEAHjWjHeDp6ckTf6PhsMKVqn4nBzO6ASh+RlyKyETasSGu8YYxKnIriqOA4o6I6HEIP0XklBFWZCejGGCP8jUVnuiWEbIfYEv5RyxF5BsaExEpROQvTPkpIl8YoSI3UMyWLeUDzttK8cyMKEXkE9ZcqeqltKCYJRRxRGt5VS1kCzw7I26xpuKZz+QGWQ5AAUfsVb6Gdyyl+eVwyrPfyAbZDcDhjojoMaXCP7Tlj30bvKcQkQXWXGnLl0FWA3C0IyJ6bGOFJzpgBN41lfW7am54bk42yGYADnaEHexxGys80Z4ReN9U1u+rudJc/wRwrCPsWI8pAY0zTFnhiW4ZgXdeExdYc6U5DsChjojoMSXo8194fKaUHUbg8474Fy1rvvDZFdngTQd4PjSix5Sgz+Vr+GwpA0fgs7fEDGseVHUiLSi+CRzpiIgeU4L+Ur6GZ0rpGYHPLIhCmpyraiktvMkAHOmIiB5TgnaUr+HZUjpGwK9YSJMfqjqVDhRfFQo4IqLHlKA95Wt4RymbI1ToMOUep7y3Ilt51QE43BERPaYEHVi+hneVsjlCSm9549UG4GBHRPSYEnTH8jW8s5T2EQaVN15lAA51RESPKUH3LG/w3gVRSJPB5Y0XH4AjHRHRY0rQNy5vvOgAHOmIiB5TgmZQ3nixATjSERE9pgTNpLzxIgNwpCMiekwJmlF54+ADcKQjInpMCZpZeeOgA3CkIyJ6TAmaYXnjYANwpCMiekwJmml54yADcKQjInpMCZpxeeO3B+BIR0T0mBL08OUf0PPeijwIinvDkY6I6DEl6OHLP6L9zq/Ig7H3ABzpiIgeU4KOpLyx1wAc6YiIHlOCjqi8sfMAHOmIiB5Tgo6svLHTABzpiIgeU4KOsLwxeACOdEREjylBR1reGDQARzoioseUoCMubwwd4JaYYUrQkZc3egfgUE/cYUrQd1DeGDLANXGBNfcc6cm94H3ZlDeGDHBHeKw5147/ZOiDd2VV3tg6AAc74j9M+cyxFbkTvCu78kbfADPiFmvuOdaTO8F7sixv9A1wTVxgzQ0Hz8nB8I5syxt9AyxlwM/ZdMHzC6KQJtmUN/oGeCJSPnN4RfbCowuikCZZlTc6B6DAVNbf/dU8qOpEBsCzC6KQJtmVNxRbocSliPyDNUF7vvnhmTNijh5TsixvbBtgKc2v/3NN/v3n1yci8idOZa3HNrItb2wb4IlIOcVPOJW1E+nnAWe5ljcUN6C7J+7wd/iOBeUrMlu6BpgTX3FX7nEpIiXFV2T2dA1wKc2/ALv4gUtZ/4zOktIVOSoUN2CAQpo/Z2s84gqXgpRdyjugdQCDEeaExxVaYct3R+cAx8LHAHjUfAyAR83/c8c1XzsekL8AAAAASUVORK5CYII=",
	flash = "iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAADAElEQVR4nO2Z0XHaUBBFdyuIqCCkA1xBlAqgg6AKcAdxKgiuIFIFNhUYV2BcQdwBpAJydjz+ynisx9sVj4Ezc+f++MP3IDF6QuXMuQggZ81FADlrQgTs9/taRKZkQnJ5EZG1qna0O0pcYfySWhBvWiQ0tCtK3GD8WET+kCiukLCh3fAWsKQiPv03fqrqjTjiLcA+/bHE0ahqK44ocYHxtYg8kEhGCNjRbngKaEXkO4lixfgZ7YqngC1VkSgadb78DRcBjJ9RdySSEQJ2tCteAu6pKYlixfgZ7U62AMZX1JZE0mjA5W94CJiLyG8SyQgBO9odDwEPVC1xrBg/o0PIEsD4scQ++hqNBl3+Rq6Aa+oXiWSEgB0dQq6AJ2pColgxfkaHcbAAxk8oExDJi7ymDxtiwtaSQI6AJbUgpXGLhGu6FzkC7MtvLGXyRVVfpAdKkmF8LfEnvxy+ac9b4VABrcSe/HK5QsCG/pBDBWypipTIo6rW0pNkAYyfUXekRJ5JjYAd3YtDBNxTU1IayeONJAGMr6gtKY2DxhupAuYSf/JL5S+x8Rs6mVQBD1Qt5ZA13ugtgPEVVdLlnz3eSBFQSzkPPy7jjVMU4DbeSBFQUce+BVzHG70FGEhYUgtyDNzHG0kCDCS0Mvw5IGS8kSzAQEIt/EPy+jaoIm+MReQz8abRoPeCStxAzD01JZ40GjTe8BawpSriRaOB4w03AYwfi+8r8kaDxxueAubid05odIDxhqeAJbUguTQ60HjDU8ATNSE5NDrgeMNFAOMraktyaHTg8YaXgFryzgm3jL+mB8dLwI2I/CCH0KnqXI6El4C1iHwlqXR6xPGGlwC7/yuSQqdHHm9kC2D8hHoiKXRawHjDQ8Bc0h6AOi1kvOEhoJX+x+NOCxpveAiwy99ug4/otLDxhoeAPfURj5rwe92QeAjYUZ/IezwTe5tjf1ccHgJu5P2HoKLHG9kCDCSs5f8HoeLHGy4CDCTMqFpeH4jWDG/lBHATcKpcBJCz5iKAnDX/AOttIFAvlW8LAAAAAElFTkSuQmCC",
}
-- Icons the menu used to load by asset id, or by another name, now map to the Fluent set.
V.FluentAlias = {
	["130042382811233"] = "eye", ["77508802666652"] = "copy", ["75357771914987"] = "loop", ["119230387670687"] = "chat",
	["128613818761320"] = "globe", ["111124612583994"] = "speed", ["131709076364943"] = "hud",
	["111068254790965"] = "notifications", ["134140435588228"] = "motion", ["84339441643404"] = "theme",
	["100759629447583"] = "search", ["93183827459132"] = "favorite",
	["119702985108209"] = "favoriteOn", ["122935683174823"] = "recent", ["107253187551043"] = "key",
	["126642996336108"] = "settings", ["71514022902819"] = "check", ["116130360230908"] = "close",
	["137749172853558"] = "refresh", ["131092546787383"] = "info", ["98400541052448"] = "animations"
}
local ICON_FOLDER, ICON_VERSION = "VexroEmotes_Icons", "1"
local fluentAssets = {}
local function decodeBase64(text)
	local fn = base64_decode or base64decode
	if not fn and type(crypt) == "table" then fn = crypt.base64decode or crypt.base64_decode end
	if not fn and type(base64) == "table" then fn = base64.decode end
	return fn and fn(text) or nil
end
-- The asset path of a Fluent icon, or nil when this executor cannot write files (callers then draw the old icon).
function V.FluentAsset(key)
	if V.classicIcons then return nil end -- the tabs keep their original icons
	key = V.FluentAlias[key] or key
	local cached = fluentAssets[key]
	if cached ~= nil then return cached or nil end
	local asset = false
	local data = V.FluentData[key]
	if data and type(writefile) == "function" and type(getcustomasset) == "function" then
		pcall(function()
			local nested = type(makefolder) == "function"
			if nested and isfolder and not isfolder(ICON_FOLDER) then makefolder(ICON_FOLDER) end
			local file = (nested and ICON_FOLDER .. "/" or ICON_FOLDER .. "_") .. key .. "_v" .. ICON_VERSION .. ".png"
			if not (isfile and isfile(file)) then
				local bytes = decodeBase64(data)
				if not bytes then return end
				writefile(file, bytes)
			end
			local path = getcustomasset(file)
			if type(path) == "string" and path ~= "" then asset = path end
		end)
	end
	fluentAssets[key] = asset
	return asset or nil
end
function V.HasFluent(key) return V.FluentAsset(key) ~= nil end
-- ===============================================================
-- DATA (settings, favorites, keybinds): local backup and server
-- ===============================================================
local MAX_RECENT = 20
V.PendingWrites = {}
V.WriteIdleSeconds = 1
function V.DeferWrite(key, callback)
	V.PendingWrites[key] = {send = callback}
	V.writeIdleUntil = os.clock() + V.WriteIdleSeconds
	V.RefreshCloudStatus()
	if V.writeWorker then return end
	V.writeWorker = true
	task.spawn(function()
		while V.Alive() and next(V.PendingWrites) do
			local remaining = V.writeIdleUntil - os.clock()
			if remaining > 0 then
				task.wait(remaining)
			else
				local pendingKey, entry = next(V.PendingWrites)
				local ok = V.Try("save:" .. tostring(pendingKey), entry.send)
				if V.PendingWrites[pendingKey] == entry then V.PendingWrites[pendingKey] = nil end
				if ok and V.Cloud then V.Cloud.failedWrites[pendingKey] = nil end
				if not ok and V.Cloud then
					V.Cloud.failedWrites[pendingKey] = true
					V.Cloud.lastError = V.Txt("A save did not complete. You can retry it.")
				end
			end
		end
		V.writeWorker = false
		V.RefreshCloudStatus()
	end)
end

function V.RebuildFavSet()
	V.FavSet = {}
	for _, id in ipairs(V.Favorites) do V.FavSet[id] = true end
end
function V.RebuildKeyMap()
	V.KeyToEmote = {}
	for k, v in pairs(V.Keybinds) do
		local id = tonumber(k)
		if id and type(v) == "table" and v.key then
			if V.IsMovementKey(v.key) then V.Keybinds[k] = nil else V.KeyToEmote[v.key] = id end
		elseif id and type(v) == "string" and V.IsMovementKey(v) then V.Keybinds[k] = nil end
	end
end

function V.SaveLocalData(data)
	V.Try("data.write", function()
		if writefile then writefile(DATA_FILE, HttpService:JSONEncode(data)) end
	end)
end
function V.SaveData()
	V.DeferWrite("settings", function()
		V.Settings.panelPositions = nil
		V.Settings.uiScale = nil
		-- Freeze one batch so input during a request cannot mutate its payload.
		local snapshot = HttpService:JSONDecode(HttpService:JSONEncode({
			favorites = V.Favorites, recent = V.Recent, settings = V.Settings, keybinds = V.Keybinds, playlists = V.Playlists,
		}))
		V.SaveLocalData(snapshot)
		V.BeginCloudSave()
		local ok, saved = pcall(function()
			local settings, settingsStatus = V.Call("POST", "/emote/settings", {action = "save", settings = snapshot.settings})
			local keys, keysStatus = V.Call("POST", "/emote/keybinds", {action = "save", keybinds = snapshot.keybinds})
			return settings and settings.ok and (settingsStatus or 0) >= 200 and (settingsStatus or 0) < 300 and keys
				and keys.ok and (keysStatus or 0) >= 200 and (keysStatus or 0) < 300
		end)
		V.EndCloudSave(ok and saved)
	end)
end

local function numList(src)
	local out = {}
	if type(src) == "table" then
		for _, v in pairs(src) do
			local n = tonumber(v)
			if n then out[#out + 1] = n end
		end
	end
	return out
end

function V.LoadLocal()
	V.Try("data.read", function()
		if not (readfile and isfile and isfile(DATA_FILE)) then return end
		local data = HttpService:JSONDecode(readfile(DATA_FILE))
		if type(data) ~= "table" then return end
		V.Favorites = numList(data.favorites)
		V.Recent = numList(data.recent)
		if type(data.playlists) == "table" then V.Playlists = data.playlists end
		if type(data.settings) == "table" then
			for k, v in pairs(data.settings) do if k ~= "panelPositions" and k ~= "uiScale" then V.Settings[k] = v end end
			V.Settings.panelPositions = nil
			V.Settings.uiScale = nil
		end
		if type(data.keybinds) == "table" then
			V.Keybinds = {}
			for k, v in pairs(data.keybinds) do V.Keybinds[tostring(k)] = v end
		end
	end)
end

-- Account-specific server data replaces the local backup. Returns true or false.
function V.RegisterAccount()
	-- Unrelated key-system globals must not eject a player from their game.
	local reg = V.Api("POST", "/auth/init", {
		username = player.Name, userId = tostring(player.UserId), token = V.GetToken(),
	})
	if not reg or not reg.ok then
		-- Authentication errors keep the UI available for offline playback.
		return false
	end
	if reg.token and reg.token ~= "" then
		V.token = reg.token
		V.SaveCredentials()
	end
	local p = reg.player
	V.state.cloudHasLanguage = type(p) == "table" and type(p.settings) == "table" and V.IsLanguage(p.settings.language)
	if type(p) == "table" then
		if type(p.settings) == "table" then
			for k, v in pairs(p.settings) do if k ~= "panelPositions" and k ~= "uiScale" then V.Settings[k] = v end end
			V.Settings.panelPositions = nil
			V.Settings.uiScale = nil
			if V.IsLanguage(V.Settings.language) then
				V.SetLanguage(V.Settings.language)
			end
		end
		if type(p.keybinds) == "table" then
			V.Keybinds = {}
			for k, v in pairs(p.keybinds) do V.Keybinds[tostring(k)] = v end
		end
		if type(p.favorites) == "table" then V.Favorites = numList(p.favorites) end
		if type(p.history) == "table" and #p.history > 0 then
			local rec = {}
			for i = #p.history, 1, -1 do
				local h = p.history[i]
				local n = tonumber(type(h) == "table" and h.emote or h)
				if n then rec[#rec + 1] = n end
			end
			V.Recent = rec
		end
	end
	return true
end

function V.IsFavorite(id) return V.FavSet[id] == true end

function V.ToggleFavorite(id)
	local adding = not V.FavSet[id]
	if adding then
		V.Favorites[#V.Favorites + 1] = id
		V.FavSet[id] = true
	else
		for i, v in ipairs(V.Favorites) do
			if v == id then
				table.remove(V.Favorites, i)
				break
			end
		end
		V.FavSet[id] = nil
	end
	V.DeferWrite("favorite:" .. tostring(id), function()
		V.Call("POST", "/emote/favorite", {emoteId = tostring(id), action = V.FavSet[id] and "add" or "remove"})
	end)
	V.SaveData()
	return adding
end

function V.AddRecent(id)
	for i, v in ipairs(V.Recent) do
		if v == id then
			table.remove(V.Recent, i)
			break
		end
	end
	table.insert(V.Recent, 1, id)
	while #V.Recent > MAX_RECENT do table.remove(V.Recent) end
	task.spawn(function()
		local result = V.Call("POST", "/emote/history/add", {emoteId = tostring(id), jobId = tostring(game.JobId)})
		if result and result.error == "repeated_emote" then
			V.WarnRepeatedEmote(result.retryAfterSeconds)
		end
	end)
	V.SaveData()
end

-- ===============================================================
-- CATALOG
-- ===============================================================
-- The catalog (about 66,000 emotes and 30,000 animation packs) comes in small parts. A short index lists them; every
-- part is named after its content and kept on the device. So the first emotes show after about 20 KB, the rest is added
-- in the background, a later start opens from the device without waiting for the internet, and only changed parts are
-- downloaded again. A part that fails is retried for as long as the script runs; nothing that arrived is thrown away.
local CARDS_PER_PAGE = 12
local PLAYLISTS_PER_PAGE = 8 -- the playlist browser can hold 100+ public lists; drawing them all at once lagged the game
local CATALOG_URL = SITE_URL .. "/assets/catalog/"
local CATALOG_WORKERS = 3     -- downloads at the same time
local CATALOG_TRY_TIMEOUT = 45 -- seconds for one download
function V.CatalogFile(name)
	return (makefolder and "VexroEmotes_Catalog/" or "VexroEmotes_Catalog_") .. name .. ".txt"
end
function V.ReadCatalogPart(name)
	local memory = _genv().VexroCatalogParts
	if memory and memory[name] then return memory[name] end
	local ok, text = pcall(function()
		return readfile and isfile and isfile(V.CatalogFile(name)) and readfile(V.CatalogFile(name)) or nil
	end)
	return ok and V.CompleteCatalogPart(text) and text or nil
end
function V.StoreCatalogPart(name, text)
	local ok = pcall(function() writefile(V.CatalogFile(name), text) end)
	if ok then return end
	-- No file access: keep it for a restart in the same session.
	_genv().VexroCatalogParts = _genv().VexroCatalogParts or {}
	_genv().VexroCatalogParts[name] = text
end
-- A cut off download, an error page or a damaged file does not end like a part (or the index) does.
function V.CompleteCatalogPart(text)
	return type(text) == "string" and (text:sub(-5) == "\n#end" or (text:sub(1, 10) == '{"format":' and text:sub(-1) == "}"))
end
-- One download try. An answer that comes after the timeout is still stored, so the next try finds it.
function V.DownloadCatalogPart(name, query)
	local url = CATALOG_URL .. name .. "-emotes-catalog.js" .. (query or "")
	local gate, result = V.Gate(), nil
	task.spawn(function()
		local ok, text = pcall(game.HttpGet, game, url)
		if not (ok and V.CompleteCatalogPart(text)) and HttpFunc then
			local hok, res = pcall(HttpFunc, {Url = url, Method = "GET"})
			text = hok and type(res) == "table" and res.Body or nil
		end
		if V.CompleteCatalogPart(text) then
			result = text
			if name ~= "index" then V.StoreCatalogPart(name, text) end
		end
		gate.Open()
	end)
	gate.Wait(CATALOG_TRY_TIMEOUT)
	return result
end
function V.DecodeCatalogIndex(text)
	local ok, index = pcall(HttpService.JSONDecode, HttpService, text)
	if ok and type(index) == "table" and type(index.emotes) == "table" and type(index.packs) == "table" and #index.emotes > 0 then
		return index
	end
	return nil
end

function V.EmoteNameKey(name)
	return (tostring(name):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- Shown only when nothing could be loaded and nothing is stored on the device; real entries replace them.
function V.UseBuiltInCatalog()
	V.catalogBuiltIn = true
	for _, e in ipairs({
		{"Wave", 3576686446}, {"Point", 3576823880}, {"Dance", 3576720708}, {"Laugh", 3576777185}, {"Cheer", 3576738018}
	}) do
		local entry = {id = e[2], name = e[1], _l = e[1]:lower()}
		V.Emotes[#V.Emotes + 1] = entry
		V.EmotesById[entry.id] = entry
	end
	V.AnimationPacks = {
		{
			id = "anim_ninja", name = "Ninja Pack", isPack = true, Idle = 658832408, Walk = 658831143, Run = 658830056,
			Jump = 658832070, Fall = 658831500, Swim = 658832807, Climb = 658833139, _l = "ninja pack"
		},
		{
			id = "anim_mage", name = "Mage Pack", isPack = true, Idle = 707742142, Walk = 707897309, Run = 707861613,
			Jump = 707853694, Fall = 707829716, Swim = 707876443, Climb = 707826056, _l = "mage pack"
		},
	}
end

-- onFirst: the first emotes are in. onPass: every part was tried once (the missing ones are still being retried).
function V.LoadCatalog(onFirst, onPass)
	local added, seenEmotes, seenNames, seenPacks = {}, {}, {}, {}
	local first = false
	local function signalFirst()
		if first then return end
		first = true
		onFirst()
	end

	local function addEmote(id, name)
		if seenEmotes[id] then return end
		seenEmotes[id] = true
		local entry = {id = id, name = name, _l = name:lower()}
		V.EmotesById[id] = entry
		-- Of several emotes with the same name only the first is listed; the others stay resolvable by id
		-- (playlists and favorites may reference them).
		local key = V.EmoteNameKey(name)
		if key ~= "" and seenNames[key] then return end
		seenNames[key] = true
		V.Emotes[#V.Emotes + 1] = entry
	end
	local function addPack(id, name, assets)
		if seenPacks[id] then return end
		seenPacks[id] = true
		-- The places 1-7 are positions inside the bundle, not movement types, and the order differs from pack to pack
		-- (one pack lists Climb first, another Idle first). A fixed place-to-slot table put Fall on Idle and Climb on Walk.
		-- The movement of each asset is read from the asset itself when the pack is equipped (V.ReadPack).
		local items, place = {}, 0
		for value in assets:gmatch("%d+") do
			place += 1
			local asset = tonumber(value)
			if asset > 0 then items[place] = asset end
		end
		V.AnimationPacks[#V.AnimationPacks + 1] = {id = "anim_" .. id, name = name, isPack = true, items = items, _l = name:lower()}
	end
	-- A part holds thousands of lines; reading one in a single frame froze phones. It gets a few milliseconds a frame,
	-- and parts are added one after another so their order stays.
	local adding = false
	local function addLines(kind, text)
		local started = os.clock()
		local function breathe()
			if os.clock() - started < .004 then return end
			task.wait()
			started = os.clock()
		end
		if kind == "emotes" then
			for id, label in text:gmatch("(%d+)\t([^\n]+)") do addEmote(tonumber(id), label) breathe() end
			signalFirst()
		else
			for id, label, assets in text:gmatch("(%d+)\t([^\t\n]+)\t([%d,]+)") do addPack(id, label, assets) breathe() end
		end
	end
	local function add(kind, name, text)
		if added[name] then return end
		added[name] = true
		while adding do task.wait() end
		adding = true
		if V.catalogBuiltIn then
			V.catalogBuiltIn = false
			V.Emotes, V.AnimationPacks = {}, {}
		end
		local ok, problem = pcall(addLines, kind, text)
		adding = false
		if not ok then error(problem, 0) end
		V.CatalogGrew()
		task.wait() -- spread the work over frames, so the game does not stutter
	end
	local function addStored(index)
		for _, kind in ipairs({"emotes", "packs"}) do
			for _, name in ipairs(index[kind]) do
				if not V.Alive() then return end
				local text = not added[name] and V.ReadCatalogPart(name)
				if text then add(kind, name, text) end
			end
		end
	end

	if makefolder then pcall(makefolder, "VexroEmotes_Catalog") end
	local storedText = V.ReadCatalogPart("index")
	local stored = storedText and V.DecodeCatalogIndex(storedText)
	if stored then V.Try("catalog.stored", addStored, stored) end

	-- The current index.
	local indexText, index
	local tries = 0
	while V.Alive() and not index do
		indexText = V.DownloadCatalogPart("index", "?v=" .. math.floor(os.time() / 300))
		index = indexText and V.DecodeCatalogIndex(indexText)
		if not index then
			tries += 1
			if tries == 2 then
				if #V.Emotes == 0 then V.UseBuiltInCatalog() end
				signalFirst()
				onPass()
			end
			task.wait(math.min(2 ^ tries, 30))
		end
	end
	if not V.Alive() then return end
	V.LoadingStep("file")
	if not stored then V.StoreCatalogPart("index", indexText) end
	V.Try("catalog.stored", addStored, index)

	-- The parts that are not on this device yet; the first emote part goes alone, so it has the whole connection.
	local queue = {}
	for _, kind in ipairs({"emotes", "packs"}) do
		for _, name in ipairs(index[kind]) do
			if not added[name] then queue[#queue + 1] = {kind = kind, name = name} end
		end
	end
	local function work(limit)
		while V.Alive() and limit > 0 and #queue > 0 do
			limit -= 1
			local part = table.remove(queue, 1)
			local text = V.ReadCatalogPart(part.name) or V.DownloadCatalogPart(part.name)
			if text then
				V.Try("catalog.add", add, part.kind, part.name, text)
				V.DownloadStep()
			else
				queue[#queue + 1] = part -- again, after the others
				task.wait(2)
			end
		end
	end
	if #queue > 0 then V.DownloadStarted(#queue) end
	if #V.Emotes == 0 then work(1) end
	local pass = 0
	while V.Alive() and #queue > 0 do
		pass += 1
		local jobs, share = {}, math.ceil(#queue / CATALOG_WORKERS)
		for worker = 1, CATALOG_WORKERS do jobs[worker] = function() work(share) end end
		V.RunAll("catalog.parts", jobs)
		if pass == 1 and #queue > 0 then
			if #V.Emotes == 0 then V.UseBuiltInCatalog() end
			signalFirst()
			onPass()
		end
		if #queue > 0 then task.wait(math.min(5 * pass, 30)) end
	end
	if not V.Alive() then return end
	onPass()

	-- Everything is here: this index is the one to start from next time, and what only the old one used can go.
	V.StoreCatalogPart("index", indexText)
	local old = {"VexroEmotes_Catalog_Emotes_v2.json", "VexroEmotes_Catalog_Anims_v2.json", "VexroEmotes_Catalog_OffsaleAnims_v2.json"}
	for i = 1, 3 do old[#old + 1] = old[i] .. ".ts" end
	for _, kind in ipairs({"emotes", "packs"}) do
		for _, name in ipairs(stored and stored[kind] or {}) do
			if not table.find(index[kind], name) then old[#old + 1] = V.CatalogFile(name) end
		end
	end
	for _, file in ipairs(old) do
		pcall(function() if isfile(file) then delfile(file) end end)
	end
end

-- New entries arrived: update the open list at most once a second, and rebuild the cards only if the visible ones change.
function V.CatalogGrew()
	if V.catalogRefreshQueued then return end
	V.catalogRefreshQueued = true
	task.delay(1, function()
		V.catalogRefreshQueued = false
		if V.Alive() then V.Try("catalog.refresh", V.RefreshCatalogView) end
	end)
end
function V.RefreshCatalogView()
	local tab = V.state.tab
	if not V.content or not V.shownCards or not (tab == "emotes" or tab == "animations" or (tab == "playlists" and V.GetSelectedPlaylist())) then
		return
	end
	local list = V.Filtered()
	local start = (V.state.page - 1) * CARDS_PER_PAGE
	for i = 1, CARDS_PER_PAGE do
		local e = list[start + i]
		if (e and tostring(e.id) .. e.name) ~= V.shownCards[i] then
			V.RefreshCards()
			return
		end
	end
	V.ShowPageCount(#list)
end

-- Generated by build_client.py from the server rules.
V.PlaylistNameRules = HttpService:JSONDecode([=[{"maxLength":32,"maxPublicPlaylists":4,"words":["fuck","shit","bitch","cunt","dick","cock","pussy","nigger","nigga","porn","porno","hentai","sex","sik","siktir","sikerim","sikeyim","yarrak","yarak","amk","aq","orospu","orosbu","pic","got","amcik","tasak","ananisikim"],"phrases":["raw until","daddy"],"characters":{"İ":"i","ı":"i","I":"i","Ş":"s","ş":"s","Ğ":"g","ğ":"g","Ü":"u","ü":"u","Ö":"o","ö":"o","Ç":"c","ç":"c","â":"a","Â":"a","î":"i","Î":"i","û":"u","Û":"u","é":"e","É":"e","á":"a","Á":"a","à":"a","À":"a","ó":"o","Ó":"o","ñ":"n","Ñ":"n","．":".","。":".","｡":".","․":".","﹒":".","‧":"."},"leet":{"0":"o","1":"i","3":"e","4":"a","5":"s","7":"t","@":"a","$":"s"},"dotMasks":["[.]","(.)","[dot]","(dot)"," dot "," nokta "]}]=])

-- Same normalization and rules as server/src/playlistNames.js.
function V.NormalizePlaylistName(value, leet)
	local rules = V.PlaylistNameRules
	local out = {}
	for _, cp in utf8.codes(value) do
		if not ((cp >= 0x300 and cp <= 0x36f) or (cp >= 0x200b and cp <= 0x200f) or cp == 0xfeff or cp == 0x2060) then
			if cp >= 0xff01 and cp <= 0xff5e then cp -= 0xfee0 end
			local c = utf8.char(cp)
			c = rules.characters[c] or c:lower()
			out[#out + 1] = leet and (rules.leet[c] or c) or c
		end
	end
	return table.concat(out)
end
function V.PlaylistNameError(value)
	if type(value) ~= "string" then return "invalid_playlist_name" end
	local trimmed = value:match("^%s*(.-)%s*$")
	local length = utf8.len(trimmed)
	if not length or length == 0 or length > V.PlaylistNameRules.maxLength or value:find("[%z\1-\31\127]") then
		return "invalid_playlist_name"
	end
	local text = V.NormalizePlaylistName(value)
	if text:match("^%s*$") then return "invalid_playlist_name" end
	for _, mask in ipairs(V.PlaylistNameRules.dotMasks) do
		local escaped = mask:gsub("(%W)", "%%%1")
		text = text:gsub(escaped, ".")
	end
	text = text:gsub("%s*%.%s*", ".")
	local hasLink = text:find("[a-z][a-z0-9+%.%-]*://") or text:find("www%s*%.")
		or text:find("[a-z0-9][a-z0-9%-]*%.[a-z][a-z]+") or text:find("%d+%.%d+%.%d+%.%d+")
	local words = {}
	for _, word in ipairs(V.PlaylistNameRules.words) do words[word] = true end
	local tokens = {}
	for word in V.NormalizePlaylistName(value, true):gmatch("[a-z0-9]+") do tokens[#tokens + 1] = word end
	for i = 1, #tokens do
		local joined = ""
		for j = i, #tokens do
			if #joined > 16 then break end
			joined ..= tokens[j]
			if words[joined] then return "playlist_name_profanity" end
		end
	end
	local sentence = " " .. table.concat(tokens, " ") .. " "
	for _, phrase in ipairs(V.PlaylistNameRules.phrases) do
		if sentence:find(" " .. phrase .. " ", 1, true) then return "playlist_name_profanity" end
	end
	return hasLink and "playlist_name_link" or nil
end
V.DefineCopy("playlistPolicy", {publicLimit = "You can have at most 4 public playlists.", link = "Playlist names cannot contain links."})
function V.PlaylistNameMessage(code)
	local copy = V.CopyFor("playlistPolicy")
	if code == "public_playlist_limit" then return copy.publicLimit end
	if code == "playlist_name_link" then return copy.link end
	if code == "playlist_name_profanity" then return V.Txt("Playlist names cannot contain profanity or inappropriate language.") end
	return V.Txt("Playlist names must be 1–32 characters long.")
end
function V.CheckPlaylistName(name)
	local err = V.PlaylistNameError(name)
	if err then
		V.Notify(V.L.badName, V.PlaylistNameMessage(err))
		return false
	end
	return true
end
function V.IsPlaylistPolicyRejection(data, status)
	return (status == 400 or status == 409) and type(data) == "table" and
	(data.error == "public_playlist_limit" or data.error == "playlist_name_link" or
		data.error == "playlist_name_profanity" or data.error == "invalid_playlist_name" or data.error == "empty_playlist")
end

-- ===============================================================
-- PLAYBACK (emote / animation pack / playlist)
-- ===============================================================
V.anim = {track = nil, cache = {}, playlistRun = 0}

function V.GetHumanoid()
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

function V.GetAnimator()
	local hum = V.GetHumanoid()
	if not hum then return nil end
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	return animator
end

function V.StopAllTracks()
	local animator = V.GetAnimator()
	if animator then
		for _, t in ipairs(V.anim.track and {V.anim.track} or {}) do
			pcall(function() t:Stop(V.PlaybackFadeOut()) end)
		end
	end
	V.anim.track = nil
end

function V.ApplySpeed()
	local t = V.anim.track
	if t and not V.state.paused then pcall(function() t:AdjustSpeed(V.Settings.speed) end) end
end

function V.SetPaused(paused)
	V.state.paused = paused
	local t = V.anim.track
	if t then pcall(function() t:AdjustSpeed(paused and 0 or V.Settings.speed) end) end
	V.RefreshHUD()
	V.PublishPlaylistPlayback()
end

-- Notify the server when active synchronization ends.
function V.EndSync(skipRequest)
	if not V.state.syncActive and not V.state.syncPartner then return end
	V.state.syncActive = false
	V.state.syncPartner = nil
	V.state.remotePlaylist = nil
	V.state.remotePlaybackVersion = nil
	if not skipRequest then
		task.spawn(function() V.Call("POST", "/v2/sync/stop", {}) end)
	end
end

function V.StopPlaylist()
	V.anim.playlistRun = V.anim.playlistRun + 1
	V.state.playlistName = nil
	V.state.sharedPlaylistId = nil
	V.state.sharedPlaylistIndex = nil
end

function V.StopEmote(silent)
	V.anim.playRequest = (V.anim.playRequest or 0) + 1
	V.StopPlaylist()
	V.StopAllTracks()
	V.state.current = nil
	V.state.paused = false
	-- Only a stop the player asked for (button, X key) forgets the emote to resume after a respawn.
	if not silent then V.state.resumeEmote = nil V.state.resumeActive = nil end
	V.EndSync()
	V.state.remotePlaylist = nil
	V.state.remotePlaybackVersion = nil
	V.RefreshHUD()
	V.RefreshCards()
	if not silent and V.Notify then V.Notify(V.L.stopped, "") end
end

function V.BroadcastSync(id, name, serverTime)
	if not V.Settings.syncEmote then return end
	V.state.syncActive = true
	local looped = V.state.sharedPlaylistId and false or V.Settings.loopEmote ~= false
	task.spawn(function()
		V.Call("POST", "/v2/sync/start", {
			emoteId = tostring(id), emoteName = tostring(name), jobId = tostring(game.JobId), syncStartTime = serverTime,
			speed = V.Settings.speed,
			looped = looped,
			playlistId = V.state.sharedPlaylistId, playlistIndex = V.state.sharedPlaylistIndex,
		})
	end)
end

-- Share asset lookup between invitation preloading and playback.
function V.GetEmoteAnimation(id)
	V.anim.loading = V.anim.loading or {}
	-- Another thread is already loading this asset: wait for it instead of loading it twice.
	local pending = V.anim.loading[id]
	if pending then pending.Wait() end
	if not V.Alive() then return nil end
	if V.anim.cache[id] then return V.anim.cache[id] end
	local gate = V.Gate()
	V.anim.loading[id] = gate
	local anim
	local ok, objects = V.Try("emote.asset " .. tostring(id), function() return game:GetObjects("rbxassetid://" .. id) end)
	if ok and objects and #objects > 0 then
		local item = objects[1]
		anim = item:IsA("Animation") and item or item:FindFirstChildWhichIsA("Animation", true)
	end
	if not anim then
		anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://" .. id
	end
	V.anim.loading[id] = nil
	-- Waiters run after this thread has stored the result (task.defer), so they find it in the cache.
	task.defer(gate.Open)
	if not V.Alive() then
		anim:Destroy()
		return nil
	end
	V.anim.cache[id] = anim
	return anim
end

-- Options: silent (no notification), fromSync (do not broadcast), syncStart (server time), noLoop (playlist step)
function V.PlayEmote(id, name, opts)
	opts = opts or {}
	if not opts.resume then V.state.resumeActive = nil end
	if not opts.fromSync and not opts.silent and not V.AllowEmoteStart(id) then return end
	if not opts.fromSync and not V.state.sharedPlaylistId then V.EndSync(true) end
	V.anim.playRequest = (V.anim.playRequest or 0) + 1
	local playRequest = V.anim.playRequest
	local hum = V.GetHumanoid()
	if not hum then return end
	local isR6 = V.IsR6(hum)
	local animator = V.GetAnimator()
	if not animator then return end

	V.StopAllTracks()
	V.state.paused = false
	V.state.current = {id = id, name = name}
	V.RefreshHUD()
	V.RefreshCards()

	task.spawn(function()
		local anim
		if isR6 then anim = V.GetR6Animation(id) else anim = V.GetEmoteAnimation(id) end
		-- Discard this load if another emote was selected while loading.
		if not V.Alive() or V.anim.playRequest ~= playRequest then return end
		if isR6 and not anim then
			V.Notify("R6", V.Txt("This emote could not be converted for R6."))
			V.state.current = nil
			V.RefreshHUD()
			V.RefreshCards()
			return
		end
		-- Said once: the converted animation exists only on this computer, so other players may not see it.
		if isR6 and not V.state.r6Noticed then
			V.state.r6Noticed = true
			V.Notify("R6", V.Txt("R6 emotes are converted on your screen. Other players might not see them."))
		end

		local playbackSpeed = math.clamp(tonumber(opts.syncSpeed) or V.Settings.speed, .25, 3)
		local ok, tr, startedAt = V.Try("emote.play", function()
			local t = animator:LoadAnimation(anim)
			t.Priority = Enum.AnimationPriority.Action4
			t.Looped = (not opts.noLoop) and (opts.syncLoop == nil and V.Settings.loopEmote or opts.syncLoop == true)
			V.PrepareEmoteTrack(animator, t)
			local fadeIn, weight, startPosition = V.PlaybackValues()
			local started = workspace:GetServerTimeNow()
			t:Play(fadeIn, weight, playbackSpeed)
			if startPosition > 0 and not opts.syncStart and t.Length > 0 then
				pcall(function() t.TimePosition = startPosition % t.Length end)
			end
			return t, started
		end)
		if not ok or not tr then
			V.Notify("❌", V.L.loadFail)
			V.state.current = nil
			V.RefreshHUD()
			return
		end
		V.anim.track = tr
		tr.Stopped:Once(function()
			if V.anim.track == tr and V.anim.playRequest == playRequest and not opts.noLoop then
				-- The character died or was removed: remember the emote so the next spawn can resume it.
				local hum = V.GetHumanoid()
				if V.Settings.keepOnRespawn ~= false and not opts.fromSync and (not hum or hum.Health <= 0 or not hum:IsDescendantOf(workspace)) then
					V.state.resumeEmote = {id = id, name = name}
				end
				V.StopEmote(true)
			end
		end)

		if opts.syncStart then
			task.spawn(function()
				local waited = 0
				while V.Alive() and V.anim.track == tr and tr.Length <= 0 and waited < 3 do waited = waited + task.wait() end
				if V.Alive() and V.anim.track == tr and V.anim.playRequest == playRequest and tr.Length > 0 then
					local offset = workspace:GetServerTimeNow() - tonumber(opts.syncStart)
					if offset > 0 then
						pcall(function() tr.TimePosition = (offset * playbackSpeed) % tr.Length end)
					end
				end
			end)
		end

		if not opts.noLoop or not opts.silent then V.AddRecent(id) end
		if not opts.fromSync then V.BroadcastSync(id, name, startedAt) end
	end)
end

function V.TogglePlay(id)
	local cur = V.state.current
	if cur and cur.id == id then
		V.StopEmote(false)
	else
		local e = V.EmotesById[id]
		V.StopPlaylist()
		V.PlayEmote(id, e and e.name or tostring(id), {})
	end
end

function V.PlayRandom()
	if #V.Emotes == 0 then return end
	local e = V.Emotes[math.random(1, #V.Emotes)]
	V.StopPlaylist()
	V.PlayEmote(e.id, e.name, {})
end

-- Play emotes in order; restart from the beginning when looping is enabled.
function V.StartPlaylist(name, ids, sharedId)
	if #ids == 0 then return end
	V.StopPlaylist()
	V.EndSync()
	V.state.sharedPlaylistId = sharedId
	local run = V.anim.playlistRun
	V.state.playlistName = name
	task.spawn(function()
		repeat
			for index, id in ipairs(ids) do
				V.state.sharedPlaylistIndex = index
				if V.anim.playlistRun ~= run or not V.Alive() then return end
				local e = V.EmotesById[id]
				V.PlayEmote(id, e and e.name or tostring(id), {silent = true, noLoop = true, fromSync = false})
				local waited = 0
				while not V.anim.track and waited < 4 do waited = waited + task.wait(0.1) end
				local tr = V.anim.track
				local dur = 4
				if tr then
					local w2 = 0
					while tr.Length <= 0 and w2 < 2 do w2 = w2 + task.wait(0.1) end
					dur = math.max(1.5, tr.Length)
				end
				local elapsed = 0
				while elapsed < dur + 0.2 do
					if V.anim.playlistRun ~= run or not V.Alive() then return end
					if not (V.state.current and V.state.current.id == id) then
						V.anim.playlistRun = V.anim.playlistRun + 1
						return
					end
					task.wait(0.1)
					if not V.state.paused then elapsed = elapsed + 0.1 * (V.Settings.speed > 0 and V.Settings.speed or 1) end
				end
			end
		until not V.Settings.loopEmote or V.anim.playlistRun ~= run
		if V.anim.playlistRun == run then V.StopEmote(true) end
	end)
end

-- Animation pack (Idle/Walk/Run/Jump/Fall/Climb/Swim)
local PACK_TIMEOUT = 20
-- AssetTypeId of an animation asset -> movement slot of the Animate script.
local ANIMATION_ASSET_SLOTS = {[48] = "Climb", [50] = "Fall", [51] = "Idle", [52] = "Jump", [53] = "Run", [54] = "Swim", [55] = "Walk"}
V.packSlotCache = V.packSlotCache or {}

-- Movement slot of one animation asset, or nil when Roblox cannot answer. A failed lookup is not cached, so it is retried.
function V.AnimationSlotOf(assetId)
	local cached = V.packSlotCache[assetId]
	if cached ~= nil then return cached or nil end
	local ok, info
	for attempt = 1, 3 do
		ok, info = V.Try("pack.type " .. tostring(assetId), function()
			return game:GetService("MarketplaceService"):GetProductInfo(assetId, Enum.InfoType.Asset)
		end)
		if ok and type(info) == "table" then break end
		if attempt < 3 then task.wait(attempt) end
	end
	if not ok or type(info) ~= "table" then return nil end
	local slot = ANIMATION_ASSET_SLOTS[info.AssetTypeId]
	V.packSlotCache[assetId] = slot or false
	return slot
end

-- Folders of the Animate script that belong to each movement; the first one is the main folder. A catalog animation
-- contains its own folders with these names. Two movements bring a second one along: the calm "swimidle" in Swim and
-- "pose" in Idle. The Animate script picks at random inside a folder, so these must never be mixed.
local MOVEMENT_FOLDERS = {
	Idle = {"idle", "pose"}, Walk = {"walk"}, Run = {"run"}, Jump = {"jump"}, Fall = {"fall"}, Climb = {"climb"},
	Swim = {"swim", "swimidle"}
}
local FOLDER_MOVEMENT = {}
V.FolderMovement = FOLDER_MOVEMENT
V.AnimationAssetSlots = ANIMATION_ASSET_SLOTS
for movement, folders in pairs(MOVEMENT_FOLDERS) do for _, name in ipairs(folders) do FOLDER_MOVEMENT[name] = movement end end
V.packAssets = V.packAssets or {}
-- The player's own animations per Animate script. Kept across script restarts: by then the folders hold a pack already.
_genv().VexroPackOriginals = _genv().VexroPackOriginals or setmetatable({}, {__mode = "k"})
V.packOriginals = _genv().VexroPackOriginals

-- The animations of one catalog asset: named = sorted by the Animate folder they came in ({idle = {{id =, weight =}, ...},
-- pose = {...}}), rest = those without such a folder.
-- Returns nil when Roblox did not deliver the asset. Yields.
function V.LoadPackAsset(assetId)
	local cached = V.packAssets[assetId]
	if cached then return cached end
	local objects
	for attempt = 1, 3 do
		local ok, result = V.Try("pack.asset " .. tostring(assetId), function()
			local url = "rbxassetid://" .. tostring(assetId)
			local got, list = pcall(function() return game:GetObjects(url) end)
			if got and type(list) == "table" and #list > 0 then return list end
			-- Some executors cannot deliver assets through GetObjects.
			return {game:GetService("InsertService"):LoadLocalAsset(url)}
		end)
		if ok and type(result) == "table" and #result > 0 then
			objects = result
			break
		end
		if attempt < 3 then task.wait(attempt) end
	end
	if not objects then return nil end
	local named, rest = {}, {}
	local function scan(inst, folder)
		if inst:IsA("Animation") then
			if inst.AnimationId == "" then return end
			local weight = inst:FindFirstChild("Weight")
			local entry = {id = inst.AnimationId, name = inst.Name, weight = weight and weight:IsA("ValueBase") and tonumber(weight.Value) or nil}
			if folder then
				named[folder] = named[folder] or {}
				table.insert(named[folder], entry)
			else rest[#rest + 1] = entry end
			return
		end
		local name = inst.Name:lower()
		if FOLDER_MOVEMENT[name] then folder = name end
		for _, child in ipairs(inst:GetChildren()) do scan(child, folder) end
	end
	for _, object in ipairs(objects) do scan(object, nil) end
	if next(named) == nil and #rest == 0 then return nil end
	V.packAssets[assetId] = {named = named, rest = rest}
	return V.packAssets[assetId]
end

-- {Animate folder = animations} for a pack. The folder names inside the assets decide, never the order of the pack. The type
-- Roblox gives an asset is asked only when the names do not settle it: no folder name, or two assets that claim the same
-- one. What stays unclear is left out instead of guessed. Yields.
function V.ReadPack(pack)
	local parts = {}
	if pack.items then
		for key = 1, 7 do if pack.items[key] then parts[#parts + 1] = {id = pack.items[key]} end end
	else
		for movement in pairs(MOVEMENT_FOLDERS) do if pack[movement] then parts[#parts + 1] = {id = pack[movement], movement = movement} end end
	end
	local jobs = {}
	for _, part in ipairs(parts) do jobs[#jobs + 1] = function() part.asset = V.LoadPackAsset(part.id) end end
	V.RunAll("pack", jobs, PACK_TIMEOUT)

	local claims = {}
	for _, part in ipairs(parts) do
		for name in pairs(part.asset and part.asset.named or {}) do claims[name] = (claims[name] or 0) + 1 end
	end
	jobs = {}
	for _, part in ipairs(parts) do
		local unclear = part.asset and next(part.asset.named) == nil
		for name in pairs(part.asset and part.asset.named or {}) do unclear = unclear or claims[name] > 1 end
		if unclear and not part.movement then jobs[#jobs + 1] = function() part.movement = V.AnimationSlotOf(part.id) end end
	end
	V.RunAll("pack.types", jobs, PACK_TIMEOUT)

	local wanted = {}
	local function take(name, list) if not wanted[name] then wanted[name] = list end end
	for _, part in ipairs(parts) do -- the name nobody else claims, or the claim that fits the type
		for name, list in pairs(part.asset and part.asset.named or {}) do
			if claims[name] == 1 or part.movement == FOLDER_MOVEMENT[name] then
				take(name, list)
				part.used = true
			end
		end
	end
	for _, part in ipairs(parts) do -- wrongly named or unnamed: the type decides, if that movement is still free
		if part.asset and not part.used and part.movement then
			local _, list = next(part.asset.named)
			take(MOVEMENT_FOLDERS[part.movement][1], list or part.asset.rest)
		end
	end
	return wanted
end

local function readAnimations(folder)
	local list = {}
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Animation") then
			local weight = child:FindFirstChild("Weight")
			list[#list + 1] = {id = child.AnimationId, name = child.Name, weight = weight and weight:IsA("ValueBase") and tonumber(weight.Value) or nil}
		end
	end
	return list
end
local function writeAnimations(folder, list)
	for _, child in ipairs(folder:GetChildren()) do if child:IsA("Animation") then child:Destroy() end end
	for _, entry in ipairs(list) do
		local animation = Instance.new("Animation")
		animation.Name = entry.name
		animation.AnimationId = entry.id
		if entry.weight then
			local weight = Instance.new("NumberValue")
			weight.Name = "Weight"
			weight.Value = entry.weight
			weight.Parent = animation
		end
		animation.Parent = folder
	end
end

-- Writes {folder name = animations} into the Animate script in one go. Movements the pack does not have go back to the
-- player's own animations when the whole pack is equipped, so nothing of an earlier pack stays behind.
-- The player's own animations of this Animate script (read once, before any pack is written into it).
function V.EnsureOriginals(animate)
	local originals = V.packOriginals[animate]
	if not originals then
		originals = {}
		for _, folders in pairs(MOVEMENT_FOLDERS) do
			for _, name in ipairs(folders) do
				local folder = animate:FindFirstChild(name)
				if folder then originals[name] = readAnimations(folder) end
			end
		end
		V.packOriginals[animate] = originals
	end
	return originals
end

function V.ApplyPackFolders(char, animate, wanted, whole)
	local originals = V.EnsureOriginals(animate)
	local old = {}
	for name in pairs(originals) do
		local folder = animate:FindFirstChild(name)
		for _, entry in ipairs(folder and readAnimations(folder) or {}) do old[entry.id] = true end
	end
	animate.Enabled = false
	V.Try("pack.write", function()
		for name, original in pairs(originals) do
			local folder = animate:FindFirstChild(name)
			local list = wanted[name] or (whole and original) or nil
			if folder and list then writeAnimations(folder, list) end
		end
		-- Looped movements of the old set keep playing under the new one unless they are stopped (an old swim under the
		-- new idle). The emote that is playing stays.
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		for _, playing in ipairs(animator and animator:GetPlayingAnimationTracks() or {}) do
			local animation = playing.Animation
			local folder = animation and animation.Parent
			-- Holding a tool, sitting and the like are folders of their own and stay as they are.
			local other = folder and folder.Parent == animate and not originals[folder.Name]
			if playing ~= V.anim.track and not other and (playing.Priority == Enum.AnimationPriority.Core
				or (animation and old[animation.AnimationId])) then
				playing:Stop(0.1)
			end
		end
	end)
	task.wait(0.05)
	animate.Enabled = true -- always, or the character would freeze
end

-- ---------------------------------------------------------------
-- Which pack animates which movement. Settings.animationSlots = {Idle = "anim_1", Walk = "anim_2", ...}: every movement
-- has its own pack (or none) and is taken off on its own. The player's own animations are kept by V.EnsureOriginals.
-- ---------------------------------------------------------------
V.PackMovements = {"Idle", "Walk", "Run", "Jump", "Fall", "Climb", "Swim"}

function V.PackSlots()
	local slots = V.Settings.animationSlots
	if type(slots) ~= "table" then
		slots = {}
		V.Settings.animationSlots = slots
	end
	-- Earlier versions kept one pack and one movement (or "all"): turned into this list once.
	if type(V.Settings.animationPackId) == "string" then
		local which = V.Settings.animationPackSlot
		for _, movement in ipairs(V.PackMovements) do
			if (which == nil or which == "all" or which == movement) and not slots[movement] then
				slots[movement] = V.Settings.animationPackId
			end
		end
		V.Settings.animationPackId = false
		V.Settings.animationPackSlot = nil
	end
	return slots
end

function V.PackById(id)
	-- A single copied animation ("copied_<asset id>") is applied as a pack of its own.
	local copied = type(id) == "string" and id:match("^copied_(%d+)$")
	if copied then
		local name
		for _, item in ipairs(V.CopiedList()) do if tostring(item.id) == copied then name = item.name end end
		return V.CopiedPack(copied, name)
	end
	local index = V.packIndex
	if not index or index.count ~= #V.AnimationPacks then
		index = {count = #V.AnimationPacks}
		for _, pack in ipairs(V.AnimationPacks) do index[pack.id] = pack end
		V.packIndex = index
	end
	return index[id]
end

-- One writer at a time: the Animate script is rewritten in one go and must not be touched by two threads together.
function V.WithPackLock(label, fn)
	local waited = 0
	while V.packWorking and waited < 30 and V.Alive() do waited += task.wait(.1) end
	V.packWorking = true
	V.Try(label, fn)
	V.packWorking = false
end

-- Puts the player's own animations back for these movements (every folder that belongs to them).
function V.RestoreMovements(movements)
	local char = player.Character
	local animate = char and char:FindFirstChild("Animate")
	if not animate then return end
	V.WithPackLock("pack.restore", function()
		local originals = V.EnsureOriginals(animate)
		local wanted = {}
		for _, movement in ipairs(movements) do
			for _, name in ipairs(MOVEMENT_FOLDERS[movement] or {}) do wanted[name] = originals[name] end
		end
		if next(wanted) ~= nil then V.ApplyPackFolders(char, animate, wanted, false) end
	end)
end

-- Writes a pack's animations for these movements. Only movements that still belong to this pack are written (a removal
-- while the pack was being read wins). A movement the pack has nothing for goes back to the player's own and leaves the list.
-- silent: no messages (start, respawn).
function V.ApplyPackMovements(pack, movements, silent)
	local char = player.Character
	local animate = char and char:FindFirstChild("Animate")
	if not animate then return end
	-- Packs are made of R15 animations; an R6 body keeps its own walk, run and idle.
	if V.IsR6(V.GetHumanoid()) then
		if not silent then V.Notify(V.Txt("Animation pack"), V.Txt("Animation packs need an R15 character.")) end
		return
	end
	task.spawn(function()
		local all = V.ReadPack(pack)
		if not V.Alive() or not animate.Parent then return end
		V.WithPackLock("pack.apply", function()
			local slots = V.PackSlots()
			local want, wanted, got, missing = {}, {}, {}, {}
			for _, movement in ipairs(movements) do
				if slots[movement] == pack.id then want[movement] = true end
			end
			if next(want) == nil then return end
			for name, list in pairs(all) do
				local movement = FOLDER_MOVEMENT[name]
				if want[movement] then
					wanted[name] = list
					got[movement] = true
				end
			end
			if next(wanted) == nil then
				V.ReportError("pack.empty", tostring(pack.id) .. " has no readable animation for the chosen movements")
				if not silent then V.Notify(V.Txt("Animation pack"), V.Txt("This pack could not be read from Roblox.")) end
				return
			end
			local originals = V.EnsureOriginals(animate)
			for movement in pairs(want) do
				if not got[movement] then
					missing[#missing + 1] = movement
					slots[movement] = nil
					for _, name in ipairs(MOVEMENT_FOLDERS[movement]) do wanted[name] = originals[name] end
				end
			end
			V.ApplyPackFolders(char, animate, wanted, false)
			if #missing > 0 then V.SaveData() end
		end)
	end)
end

-- Applies what the saved list says (start of the script, new character). Movements are grouped by pack.
function V.ReapplyPacks()
	local slots = V.PackSlots()
	local groups, order = {}, {}
	for _, movement in ipairs(V.PackMovements) do
		local pack = type(slots[movement]) == "string" and V.PackById(slots[movement])
		if pack then
			if not groups[pack.id] then
				groups[pack.id] = {}
				order[#order + 1] = pack
			end
			table.insert(groups[pack.id], movement)
		end
	end
	for _, pack in ipairs(order) do V.ApplyPackMovements(pack, groups[pack.id], true) end
end

-- The player chose a pack for one movement or for all of them.
function V.EquipPack(pack, selectedSlot)
	selectedSlot = selectedSlot or "all"
	-- "all", one movement name, or a list of movement names (several chosen at once).
	local movements = selectedSlot == "all" and V.PackMovements or (type(selectedSlot) == "table" and selectedSlot or {selectedSlot})
	if #movements == 0 then return end
	if V.IsR6(V.GetHumanoid()) then
		V.Notify(V.Txt("Animation pack"), V.Txt("Animation packs need an R15 character."))
		return
	end
	local slots = V.PackSlots()
	for _, movement in ipairs(movements) do slots[movement] = pack.id end
	V.SaveData()
	V.Notify("🎨 " .. V.L.equipped, pack.name)
	V.ApplyPackMovements(pack, movements)
end

-- Takes the pack off these movements; the player's own animations come back for exactly those and the others stay.
function V.RemovePackMovements(movements)
	local slots = V.PackSlots()
	for _, movement in ipairs(movements) do slots[movement] = nil end
	-- false (not nil): also tells Vexro Cloud to forget the old single-pack setting, or it would come back.
	V.Settings.animationPackId = false
	V.Settings.animationPackSlot = nil
	V.SaveData()
	V.RestoreMovements(movements)
	local names = {}
	for _, movement in ipairs(movements) do names[#names + 1] = V.Txt(movement) end
	V.Notify("🎨 " .. V.Txt("Default animations restored."), table.concat(names, ", "))
end

function V.ResetPack() V.RemovePackMovements(V.PackMovements) end

-- Stop playback on movement.
track(RunService.Heartbeat:Connect(function()
	local tr = V.anim.track
	if V.Settings.stopOnWalk and tr and tr.IsPlaying then
		local hum = V.GetHumanoid()
		if hum and hum.MoveDirection.Magnitude > 0 then
			V.StopEmote(true)
			if not V.Settings.walkHintShown then
				V.Settings.walkHintShown = true
				V.SaveData()
				V.Notify("🚶 " .. V.L.stopOnWalk, string.format(V.Txt("To keep dancing while walking, turn off \"%s\" in Settings."), V.L.stopOnWalk))
			end
		end
	end
end))

-- ===============================================================
-- R6 SUPPORT
-- ===============================================================
-- The emote catalog is made for R15. An R6 body has other joints: one Torso, arms and legs in a single piece, and joints
-- whose axes are turned 90 degrees. So the R15 animation is converted to R6 when it is played and registered as a new
-- animation clip. Bends of elbows and knees are folded into the single arm / leg piece (half of the bend), so an emote
-- looks like the R15 one without matching it joint for joint.
local R6_AXES = {
	root = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0), -- RootJoint and Neck
	leftArm = CFrame.new(0, 0, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0), -- Left Shoulder and Left Hip
	rightArm = CFrame.new(0, 0, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0), -- Right Shoulder and Right Hip
}
-- armBend / legBend: how much of the elbow / knee bend the stiff R6 arm or leg takes over (hands carry the meaning of
-- an emote, so arms follow the forearm more than legs follow the shin).
-- hipDrop: an R15 body sinks at the hips while its knees bend; R6 legs cannot bend, so only a part of that sink is kept.
V.R6Config = {armBend = .7, legBend = .5, hipDrop = .25}

function V.IsR6(humanoid)
	return humanoid ~= nil and humanoid.RigType == Enum.HumanoidRigType.R6
end

-- One R15 emote (KeyframeSequence) -> the same motion on an R6 rig (new KeyframeSequence).
function V.ConvertEmoteToR6(r15)
	local out = Instance.new("KeyframeSequence")
	out.Name = r15.Name
	out.Loop = r15.Loop
	out.Priority = r15.Priority
	local identity = CFrame.new()
	for _, key in ipairs(r15:GetKeyframes()) do
		local poses = {}
		local function gather(pose)
			poses[pose.Name] = pose
			for _, child in ipairs(pose:GetChildren()) do if child:IsA("Pose") then gather(child) end end
		end
		for _, pose in ipairs(key:GetPoses()) do gather(pose) end
		local function rotation(name)
			local pose = poses[name]
			return pose and pose.CFrame.Rotation or identity
		end
		local function position(name)
			local pose = poses[name]
			return pose and pose.CFrame.Position or Vector3.zero
		end
		-- A pose in the R6 joint's own axes: what the R15 part does relative to its parent, turned into the joint frame.
		local function inJoint(axes, rot, pos)
			return CFrame.new(axes:Inverse() * (pos or Vector3.zero)) * (axes:Inverse() * rot * axes)
		end
		local function limb(upper, lower, bend)
			return rotation(upper) * identity:Lerp(rotation(lower), bend)
		end
		local keyframe = Instance.new("Keyframe")
		keyframe.Time = key.Time
		keyframe.Name = key.Name
		local function make(name, cframe, weight, parent, source)
			local pose = Instance.new("Pose")
			pose.Name = name
			pose.CFrame = cframe
			pose.Weight = weight
			if source then
				pose.EasingStyle = source.EasingStyle
				pose.EasingDirection = source.EasingDirection
			end
			pose.Parent = parent
			return pose
		end
		local rootSource = poses.HumanoidRootPart
		local rootPose = make("HumanoidRootPart", rootSource and rootSource.CFrame or identity, 0, keyframe, rootSource)
		-- Waist and chest of R15 are one Torso here; the hip movement of the emote goes with it.
		local torsoRotation = rotation("LowerTorso") * rotation("UpperTorso")
		local hip = position("LowerTorso") + rotation("LowerTorso") * position("UpperTorso")
		local torsoPosition = Vector3.new(hip.X, hip.Y * V.R6Config.hipDrop, hip.Z)
		local torso = make("Torso", inJoint(R6_AXES.root, torsoRotation, torsoPosition), 1, rootPose, poses.LowerTorso)
		make("Head", inJoint(R6_AXES.root, rotation("Head")), 1, torso, poses.Head)
		make("Left Arm", inJoint(R6_AXES.leftArm, limb("LeftUpperArm", "LeftLowerArm", V.R6Config.armBend)), 1, torso, poses.LeftUpperArm)
		make("Right Arm", inJoint(R6_AXES.rightArm, limb("RightUpperArm", "RightLowerArm", V.R6Config.armBend)), 1, torso, poses.RightUpperArm)
		-- R6 legs hang from the Torso, R15 legs only from the waist: take the chest's lean off the legs again.
		local function leg(upper, lower)
			return torsoRotation:Inverse() * rotation("LowerTorso") * limb(upper, lower, V.R6Config.legBend)
		end
		make("Left Leg", inJoint(R6_AXES.leftArm, leg("LeftUpperLeg", "LeftLowerLeg")), 1, torso, poses.LeftUpperLeg)
		make("Right Leg", inJoint(R6_AXES.rightArm, leg("RightUpperLeg", "RightLowerLeg")), 1, torso, poses.RightUpperLeg)
		keyframe.Parent = out
	end
	return out
end

-- The R6 version of an emote as a ready-to-load Animation (nil when the emote cannot be converted). Cached per emote.
function V.GetR6Animation(id)
	V.anim.cacheR6 = V.anim.cacheR6 or {}
	if V.anim.cacheR6[id] then return V.anim.cacheR6[id] end
	local source = V.GetEmoteAnimation(id)
	if not source or not V.Alive() then return nil end
	local ok, result = V.Try("emote.r6 " .. tostring(id), function()
		local objects = game:GetObjects(source.AnimationId)
		local r15 = objects and objects[1]
		if not (r15 and r15:IsA("KeyframeSequence")) then return nil end
		local converted = V.ConvertEmoteToR6(r15)
		r15:Destroy()
		-- Registering a clip for everyone is Studio-only; the "active" kind works in the game and lives in memory of this client.
		local clip = game:GetService("AnimationClipProvider"):RegisterActiveAnimationClip(converted)
		local animation = Instance.new("Animation")
		animation.AnimationId = clip
		return animation
	end)
	if not ok or not result then return nil end
	if not V.Alive() then
		result:Destroy()
		return nil
	end
	V.anim.cacheR6[id] = result
	return result
end

-- ===============================================================
-- SESSION AND SOCIAL (friends / synchronization)
-- ===============================================================
V.state.lastIncoming = 0
-- Sync goes through our server only: the in-game relay this replaced lost messages sent close together.
function V.SyncAllowed(userId)
	userId = tonumber(userId)
	if not userId or not V.Settings.syncEmote then return false end
	for _, id in ipairs(V.Settings.disabledSyncFriends or {}) do
		if tonumber(id) == userId then return false end
	end
	return true
end

function V.ApplyFriendSyncSetting(on)
	-- One toggle controls the legacy playFriendEmote and syncEmote settings together.
	V.Settings.syncEmote = on and true or false
	V.Settings.playFriendEmote = V.Settings.syncEmote
	V.Settings.acceptRequests = true
	V.Settings.autoReject = false
	V.SaveData()
end

-- The server's notice already carries the whole invitation: play it at once and accept in the background, instead of first
-- fetching the social list and waiting for the answer (two round trips later).
V.eventJoined = {}
function V.JoinFromEvent(item)
	if type(item) ~= "table" or type(item.id) ~= "string" or V.eventJoined[item.id] then return end
	local from, id = tonumber(item.senderId), tonumber(item.emoteId)
	if not from or not id or tostring(item.jobId) ~= tostring(game.JobId) or not V.SyncAllowed(from) then return end
	V.eventJoined[item.id] = true
	V.state.syncPartner = from
	V.state.syncActive = false
	V.state.syncJoinedAt = os.clock()
	V.StopPlaylist()
	V.state.remotePlaylist = ":0:" .. tostring(id) -- a social poll arriving meanwhile must not restart it
	local e = V.EmotesById[id]
	local name = e and e.name or tostring(item.emoteName or "")
	task.spawn(function()
		V.PlayEmote(id, name, {
			silent = true, fromSync = true, syncStart = tonumber(item.syncStartTime),
			syncSpeed = tonumber(item.speed), syncLoop = item.looped
		})
	end)
	if V.Settings.notifications and V.Notify then V.Notify("🔗 " .. V.L.syncJoined, tostring(item.senderName or from) .. " • " .. name) end
	task.spawn(function()
		local res = V.Call("POST", "/v2/sync/respond", {syncId = item.id, accept = true})
		if not (res and res.ok) then
			V.eventJoined[item.id] = nil -- the next social poll tries again, or ends the sync after its grace period
			return
		end
		V.state.syncJoinedAt = os.clock()
		local playback = res.playback
		if not playback or V.state.syncPartner ~= from or tonumber(playback.emoteId) ~= id then return end
		-- Marks this step as playing, so neither this nor the next poll starts the same emote a second time.
		V.state.remotePlaylist = tostring(playback.playlistId) .. ":" .. tostring(playback.index) .. ":" .. tostring(id)
		if playback.playlistId ~= "" or playback.paused then V.ApplySharedPlayback(playback) end
	end)
end

-- The partner stopped: the server only sends this for a real stop, not when they switch to another emote.
function V.LeaveFromEvent(by)
	if V.state.syncActive or not V.state.syncPartner or tonumber(by) ~= V.state.syncPartner then return end
	V.state.syncPartner = nil
	V.state.remotePlaylist = nil
	V.state.remotePlaybackVersion = nil
	V.StopEmote(true)
end

function V.PollSocial()
	if V.polling or not V.Alive() then return false end
	V.polling = true
	local success, result = V.Try("social.poll", function()
		local data, status = V.Call("POST", "/v2/social", {jobId = tostring(game.JobId)})
		if not V.Alive() then
			V.polling = false
			return false
		end
		if not data or not data.ok then
			V.polling = false
			if status == 401 and V.Notify then V.Notify(V.Txt("Session could not be verified"), V.L.netFail) end
			return false
		end
		V.Friends.friends = data.friends or {}
		V.Friends.incoming = data.incoming or {}
		V.Friends.outgoing = data.outgoing or {}
		V.Friends.serverPlayers = data.serverPlayers or {}

		if #V.Friends.incoming > V.state.lastIncoming and V.Settings.notifications and V.Notify then
			local newest = V.Friends.incoming[#V.Friends.incoming]
			V.Notify("👥 " .. V.L.newRequest, newest and newest.username or "")
		end
		V.state.lastIncoming = #V.Friends.incoming

		-- Automatically join incoming sync requests when synchronization is enabled.
		local inbox = data.syncInbox or {}
		if #inbox > 0 then
			local joined = false
			for _, item in ipairs(inbox) do
				if V.eventJoined[item.syncId] then continue end -- already playing from the server's notice
				local blocked = false
				for _, id in ipairs(V.Settings.disabledSyncFriends or {}) do
					if tonumber(id) == tonumber(item.initiatorId) then blocked = true end
				end
				local accept = V.Settings.syncEmote and not blocked and not joined and tonumber(item.emoteId) ~= nil
				if accept then
					task.spawn(function()
						local anim = V.GetEmoteAnimation(tonumber(item.emoteId))
						if anim then pcall(function() game:GetService("ContentProvider"):PreloadAsync({anim}) end) end
					end)
				end
				local res = V.Call("POST", "/v2/sync/respond", {syncId = item.syncId, accept = accept})
				if accept and res and res.ok then
					joined = true
					V.state.syncPartner = tonumber(item.initiatorId)
					V.state.syncActive = false
					V.state.syncJoinedAt = os.clock()
					local id = tonumber(item.emoteId)
					local e = V.EmotesById[id]
					V.StopPlaylist()
					if res.playback then
						V.ApplySharedPlayback(res.playback)
					else
						V.PlayEmote(id, e and e.name or item.emoteName, {
							silent = true, fromSync = true, syncStart = tonumber(item.syncStartTime),
							syncSpeed = tonumber(item.speed), syncLoop = item.looped
						})
					end
					if V.Settings.notifications and V.Notify then
						V.Notify("🔗 " .. V.L.syncJoined, item.initiatorName .. " • " .. (e and e.name or item.emoteName))
					end
				end
			end
		end

		if data.syncPartner and V.state.syncActive then
			V.state.syncPartner = tonumber(data.syncPartner)
			V.state.syncJoinedAt = os.clock()
		end
		if data.syncPlayback and not V.state.sharedPlaylistId then V.ApplySharedPlayback(data.syncPlayback) end
		-- Stop when the partner ends synchronization (the grace period covers an accept that is still on its way).
		if V.state.syncPartner and data.syncPartner == nil and (os.clock() - (V.state.syncJoinedAt or 0)) > 4 then
			V.state.syncPartner = nil
			V.StopEmote(true)
		end

		V.polling = false
		V.OnSocialChanged()
		return true
	end)
	V.polling = false
	return success and result or false
end

function V.AddFriend(arg)
	local body = {}
	if type(arg) == "number" then body.targetId = arg else body.username = tostring(arg) end
	local data = V.Call("POST", "/v2/friends/add", body)
	if not data then return false, V.L.netFail end
	if data.ok then
		local L = V.L
		local text = (data.status == "accepted" and ((data.username or "") .. " – " .. L.nowFriends))
			or (data.status == "already_pending" and L.reqPending)
			or L.reqSent
		task.spawn(V.PollSocial)
		return true, text
	end
	return false, V.ApiError(data)
end

function V.RespondRequest(requestId, accept)
	local data = V.Call("POST", "/v2/friends/respond", {requestId = requestId, accept = accept})
	if not data then return false, V.L.netFail end
	task.spawn(V.PollSocial)
	if data.ok then return true, accept and V.L.reqAccepted or V.L.reqRejected end
	return false, V.ApiError(data)
end

function V.RemoveFriend(userId)
	local data = V.Call("POST", "/v2/friends/remove", {targetId = userId})
	if not data then return false, V.L.netFail end
	task.spawn(V.PollSocial)
	if data.ok then return true, V.L.friendRemoved end
	return false, V.ApiError(data)
end

-- Heartbeat every 8 seconds; the server marks sessions offline after 15 seconds of inactivity.
function V.RunCloudLoops()
	task.spawn(function()
		local missed = 0
		while V.Alive() do
			local data = V.Call("POST", "/session/heartbeat", {jobId = tostring(game.JobId), syncPartner = V.state.syncPartner})
			missed = data and 0 or missed + 1
			-- A partner switching emotes drops the link for a moment; a "cancelled" seen right after joining is that moment.
			-- A real stop arrives at once as the server's sync_stopped notice.
			if data and data.syncCancelled and V.state.syncPartner and os.clock() - (V.state.syncJoinedAt or 0) > 4 then
				V.state.syncPartner = nil
				V.StopEmote(true)
			end
			-- Offline: ask less and less often (up to once a minute) instead of failing every 8 seconds.
			task.wait(missed > 1 and math.min(60, 8 * 2 ^ (missed - 1)) or 8)
		end
	end)
	task.spawn(function()
		local cursor, failures = nil, 0
		while V.Alive() do
			local event = V.Call("POST", "/v2/events/wait", {cursor = cursor})
			if not V.Alive() then return end
			if event and event.ok then
				cursor = event.cursor
				failures = 0
				local notice = event.event
				if type(notice) == "table" and notice.type == "emote_sync_request" then V.Try("sync.event", V.JoinFromEvent, notice.request) end
				if type(notice) == "table" and notice.type == "sync_stopped" then V.Try("sync.event", V.LeaveFromEvent, notice.by) end
			else failures += 1 end
			while V.polling and V.Alive() do task.wait(.02) end
			if not V.Alive() then return end
			V.PollSocial()
			task.wait(failures > 0 and math.min(60, 2^failures) or math.max(.05, tonumber(event and event.retryAfterMs or 0) / 1000))
		end
	end)
	task.spawn(function()
		while V.Alive() do
			local data = V.Call("POST", "/emote/stats", {})
			local count = data and data.ok and tonumber(data.active)
			V.state.active = count and count == count and count >= 0 and count < math.huge and math.floor(count) or nil
			V.state.peakActive = data and data.ok and tonumber(data.peakActive) or V.state.peakActive
			V.OnStats()
			task.wait(30)
		end
	end)
end

-- ===============================================================
-- COPY EMOTE (use a nearby player's emote)
-- ===============================================================
local PROMPT_TAG = "VexroCopyEmotePrompt"
V.copyConns = {}

local function MakeCopyPrompt(char)
	local root = char:WaitForChild("HumanoidRootPart", 5)
	if not V.Alive() or not V.Settings.copyEmoteEnabled then return end
	if not root or root:FindFirstChild(PROMPT_TAG) then return end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_TAG
	prompt.ActionText = V.L.copyAction
	prompt.ObjectText = ""
	prompt.MaxActivationDistance = 10
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.Parent = root
	prompt.Triggered:Connect(function()
		local h = char:FindFirstChildOfClass("Humanoid")
		local a = h and h:FindFirstChildOfClass("Animator")
		if not a then return end
		for _, t in ipairs(a:GetPlayingAnimationTracks()) do
			local animId = t.Animation and tonumber(t.Animation.AnimationId:match("%d+"))
			local catalogId = animId
			for id, cached in pairs(V.anim.cache) do
				if cached.AnimationId == t.Animation.AnimationId then
					catalogId = id
					break
				end
			end
			if catalogId and V.EmotesById[catalogId] then
				V.StopPlaylist()
				V.PlayEmote(catalogId, V.EmotesById[catalogId].name, {})
				return
			end
		end
	end)
end

function V.DisableCopy()
	for _, c in ipairs(V.copyConns) do c:Disconnect() end
	V.copyConns = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		local pr = root and root:FindFirstChild(PROMPT_TAG)
		if pr then pr:Destroy() end
	end
end

function V.EnableCopy()
	V.DisableCopy()
	local function hook(p)
		if p == player then return end
		if p.Character then MakeCopyPrompt(p.Character) end
		V.copyConns[#V.copyConns + 1] = p.CharacterAdded:Connect(function(char)
			if V.Settings.copyEmoteEnabled then task.wait(0.5) MakeCopyPrompt(char) end
		end)
	end
	for _, p in ipairs(Players:GetPlayers()) do hook(p) end
	V.copyConns[#V.copyConns + 1] = Players.PlayerAdded:Connect(hook)
end

function V.ApplyCopySetting()
	if V.Settings.copyEmoteEnabled then V.EnableCopy() else V.DisableCopy() end
	V.RefreshCopyAction()
end

function V.ChooseLanguage()
	V.OpenLanguagePicker(false)
end

-- Shared controls and browsing helpers for the primary destinations.
V.Themes = {
	Dark = {
		bg = Color3.fromRGB(13, 13, 13), panel = Color3.fromRGB(13, 13, 13), raised = Color3.fromRGB(30, 30, 30),
		text = Color3.fromRGB(255, 255, 255), dim = Color3.fromRGB(160, 160, 160), accent = Color3.fromRGB(255, 255, 255)
	},
	Light = {
		bg = Color3.fromRGB(242, 243, 247), panel = Color3.fromRGB(255, 255, 255), raised = Color3.fromRGB(225, 228, 237),
		text = Color3.fromRGB(28, 32, 43), dim = Color3.fromRGB(94, 102, 122), accent = Color3.fromRGB(63, 80, 170)
	},
}
V.ThemeOrder = {"Dark", "Purple", "Blue", "Green", "Red", "Light", "Brown", "DarkGlass"}
function V.ThemeName(name)
	if name == "Dark" then return "AMOLED" end
	return V.Txt(name == "DarkGlass" and "Dark Glass" or tostring(name))
end
V.ThemePalettes = {
	Red = {"60241E", "95271D", "B34A44", "E77B49"},
	Green = {"092328", "12544F", "2A835F", "8BBB92"},
	Blue = {"293681", "4274D9", "95CCDD", "D0E7E6"},
	Brown = {"000000", "1F150C", "412D15", "E1DCC9"},
	Purple = {"4C2365", "7F5D99", "9E7EB5", "C4A4DA"},
}
function V.Hex(hex)
	return Color3.fromRGB(tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16))
end
for name, hexes in pairs(V.ThemePalettes) do
	local a, b, c, d = V.Hex(hexes[1]), V.Hex(hexes[2]), V.Hex(hexes[3]), V.Hex(hexes[4])
	V.Themes[name] = {bg = a, panel = a:Lerp(b, .18), surface = a:Lerp(b, .12), raised = a:Lerp(b, .65), art = a:Lerp(b, .4), artHover = b,
		text = d:Lerp(Color3.new(1, 1, 1), .85), dim = d:Lerp(Color3.new(1, 1, 1), .3), accent = d, onAccent = Color3.new(),
		stroke = a:Lerp(c, .6), rule = a:Lerp(c, .4), input = a:Lerp(b, .22), dock = a:Lerp(b, .22), progress = b, overlay = a:Lerp(b, .25), selection = a:Lerp(b, .72), modalStroke = c}
end
local brown = V.Themes.Brown
brown.panel = V.Hex("1F150C")
brown.surface = brown.panel:Lerp(brown.bg, .4)
brown.raised = V.Hex("412D15")
brown.art = brown.panel
brown.artHover = brown.raised
brown.input = brown.surface
brown.dock = brown.panel
brown.selection = brown.raised
brown.overlay = brown.panel
brown.rule = brown.raised
local dark = V.Themes.Dark
for key, value in pairs({
	surface = 18, art = 24, artHover = 32, stroke = 44, rule = 30, input = 22, dock = 8, progress = 34, overlay = 18,
	selection = 30, modalStroke = 58
}) do
	dark[key] = Color3.fromRGB(value, value, value)
end
dark.onAccent = Color3.new()
local light = V.Themes.Light
light.surface = light.panel
light.art = Color3.fromRGB(232, 234, 240)
light.artHover = Color3.fromRGB(220, 224, 234)
light.stroke = Color3.fromRGB(190, 195, 209)
light.rule = light.stroke
light.input = light.panel
light.dock = light.panel
light.progress = light.raised
light.overlay = light.panel
light.selection = light.raised
light.modalStroke = light.stroke
light.onAccent = Color3.new(1, 1, 1)
V.Themes.DarkGlass = table.clone(dark)
V.Themes.DarkGlass.panel = Color3.fromRGB(10, 10, 10)
V.Themes.DarkGlass.surface = Color3.fromRGB(8, 8, 8)
function V.ResolveThemeName(name)
	if name == "FrostedGlass" then return "Brown" end
	return V.Themes[name] and name or "Dark"
end
function V.Make(class, props, parent)
	local obj = Instance.new(class)
	if obj:IsA("GuiBase2d") then obj.AutoLocalize = false end
	for key, value in pairs(props or {}) do obj[key] = value end
	if class == "ScrollingFrame" then
		-- Wide, contrasting native handles support dragging without a mouse wheel.
		obj.ScrollBarThickness = 12
		obj.ScrollBarImageTransparency = 0
		obj.ScrollBarImageColor3 = V.T and V.T.dim or Color3.fromRGB(160, 160, 160)
		obj.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
		obj.HorizontalScrollBarInset = Enum.ScrollBarInset.ScrollBar
		obj.ScrollingDirection = props and props.ScrollingDirection or Enum.ScrollingDirection.Y
		obj.ScrollingEnabled = true
		obj.Active = true
	end
	obj.Parent = parent
	return obj
end
function V.Round(obj, radius)
	-- A second corner on the same object would be ignored: change the one it has.
	local corner = obj:FindFirstChildOfClass("UICorner") or V.Make("UICorner", {}, obj)
	corner.CornerRadius = UDim.new(0, radius or 10)
end
function V.Label(parent, text, size, dim)
	return V.Make("TextLabel", {
		BackgroundTransparency = 1, Text = text, TextSize = size or 14, Font = Enum.Font.Gotham,
		TextColor3 = dim and V.T.dim or V.T.text, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, 24)
		}, parent)
end
function V.Input(parent, placeholder, width)
	local b = V.Make("TextBox", {
		Name = "Input", PlaceholderText = placeholder, Text = "", TextSize = 14, Font = Enum.Font.Gotham,
		ClearTextOnFocus = false, TextColor3 = V.T.text, PlaceholderColor3 = V.T.dim, BackgroundColor3 = V.T.raised,
		BorderSizePixel = 0, Size = UDim2.new(1, -(width or 0), 0, 36), TextXAlignment = Enum.TextXAlignment.Left
		}, parent)
	V.Round(b, 10)
	V.Make("UIPadding", {PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)}, b)
	return b
end
function V.Stack(parent, gap)
	V.Make("UIListLayout", {Padding = UDim.new(0, gap or 10), SortOrder = Enum.SortOrder.LayoutOrder}, parent)
end
function V.Right(button, offset)
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.Position = UDim2.new(1, -(offset or 12), 0.5, 0)
end
function V.Clear(parent)
	for _, obj in ipairs(parent:GetChildren()) do if obj:IsA("GuiObject") then obj:Destroy() end end
end
function V.Section(parent, text)
	local label = V.Label(parent, text, 13, true)
	label.Size = UDim2.new(1, 0, 0, 28)
	return label
end
function V.Confirm(text, action)
	V.Modal(V.L.sure, function(panel, close)
		local description = V.Label(panel, text, 14)
		description.Size = UDim2.new(1, 0, 0, 64)
		description.TextWrapped = true
		description.TextTruncate = Enum.TextTruncate.None
		V.Button(panel, V.Txt("Confirm"), function()
			close()
			action()
			end, 354)
		end, {height = 250})
end
function V.BindKey(id, name)
	if type(id) == "number" and V.UsesTouchShortcuts() then
		V.ToggleMobileQuick(id, name)
		return
	end
	local capture = {id = id, name = name}
	V.Modal(V.Txt("Assign a key"), function(panel, close)
		capture.close = close
		local title = V.Label(panel, name, 16)
		title.Name = "BindingTarget"
		title.Size = UDim2.new(1, 0, 0, 36)
		title.TextWrapped = true
		local hint = V.Label(panel, V.L.pressKey, 14)
		hint.Name = "KeyCapturePrompt"
		hint.Size = UDim2.new(1, 0, 0, 48)
		hint.TextWrapped = true
		local bind = V.Keybinds[tostring(id)] or V.Keybinds[id]
		local current = type(bind) == "table" and bind.key or bind
		V.Label(panel, V.Txt("Current key: ") .. tostring(current or "—"), 12, true)
		local help = V.Label(panel, V.Txt("Press a key to assign it. Backspace removes the binding; Esc cancels."), 12, true)
		help.Size = UDim2.new(1, 0, 0, 44)
		help.TextWrapped = true
		end, {height = 320, onClose = function() if V.captureKey == capture then V.captureKey = nil end end})
	V.captureKey = capture
end
function V.HandleCapturedKey(key)
	local capture = V.captureKey
	if not capture or key == "Unknown" then return end
	if V.IsMovementKey(key) then
		local prompt = V.modal and V.modal:FindFirstChild("KeyCapturePrompt", true)
		if prompt then prompt.Text = V.ProtectionText().blocked end
		return
	end
	V.captureKey = nil
	if key ~= "Escape" then
		if type(capture.id) == "number" then
			for id, bind in pairs(V.Keybinds) do if type(bind) == "table" and bind.key == key then V.Keybinds[id] = nil end end
			V.Keybinds[tostring(capture.id)] = key ~= "Backspace" and {name = capture.name, key = key} or nil
		else V.Keybinds[capture.id] = key ~= "Backspace" and key or nil end
		V.RebuildKeyMap()
		V.SaveData()
		if V.state.tab == "settings" then V.RenderSettings() else V.RefreshCards() end
	end
	if capture.close then capture.close() end
end
function V.Filtered()
	-- The full lists (all emotes / all packs) are 50k+ entries: remember the last result so turning pages,
	-- favouriting or refreshing does not scan everything again. Filters over small sets are not cached.
	local wholeList = (V.state.tab == "emotes" and V.state.filter == "all")
		or (V.state.tab == "animations" and (V.state.packFilter or "all") == "all")
	local cacheKey = wholeList and table.concat({V.state.tab, V.state.query, V.state.sort or "",
		tostring(#V.Emotes), tostring(#V.AnimationPacks)}, "\0") or nil
	if cacheKey and V.filterCache and V.filterCache.key == cacheKey then return V.filterCache.list end
	local list = V.FilteredUncached()
	if cacheKey then V.filterCache = {key = cacheKey, list = list} end
	return list
end
function V.FilteredUncached()
	local list = {}
	local source = V.state.tab == "animations" and V.AnimationPacks or V.Emotes
	if V.state.tab == "animations" and V.state.packFilter == "copied" then source = V.CopiedEntries() end
	local selected = V.state.tab == "playlists" and V.GetSelectedPlaylist()
	if selected then
		source = {}
		for _, value in ipairs(selected.emotes or {}) do
			local id = tonumber(value)
			if id then
				local e = V.EmotesById[id]
				source[#source + 1] = e or {id = id, name = tostring(id), _l = tostring(id)}
			end
		end
	elseif V.state.tab == "emotes" and V.state.filter == "recent" then
		source = {}
		for _, id in ipairs(V.Recent) do if V.EmotesById[id] then source[#source + 1] = V.EmotesById[id] end end
	end
	for _, e in ipairs(source) do
		local eligible = true
		if V.state.tab == "emotes" then
			eligible = V.state.filter ~= "favorites" or V.IsFavorite(e.id)
			if V.state.filter == "keys" then
				if V.UsesTouchShortcuts() then
					eligible = V.MobileQuick[tostring(e.id)] ~= nil
				else eligible = V.Keybinds[tostring(e.id)] ~= nil end
			end
		end
		if V.state.tab == "animations" and V.state.packFilter == "favorites" then
			eligible = table.find(V.Settings.favoriteAnimationPacks or {}, e.id) ~= nil
		end
		if eligible and (V.state.query == "" or e._l:find(V.state.query, 1, true)) then list[#list + 1] = e end
	end
	if V.state.sort == "az" then table.sort(list, function(a, b) return a._l < b._l end) end
	return list
end
-- What animates each movement right now, with a button to take the pack off one movement at a time.
function V.ShowPackMovements()
	local slots = V.PackSlots()
	V.Modal(V.Txt("Movement animations"), function(panel, close)
		for _, movement in ipairs(V.PackMovements) do
			local row = V.Make("Frame", {Name = "Movement_" .. movement, BackgroundColor3 = V.T.panel, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 44)}, panel)
			V.Round(row, 10)
			local pack = type(slots[movement]) == "string" and V.PackById(slots[movement])
			local left = 14
			if V.HasFluent(movement:lower()) then
				local glyph = V.Icon(row, movement:lower(), 20, pack and V.T.accent or V.T.dim)
				glyph.Name = "MovementIcon"
				glyph.Position = UDim2.fromOffset(14, 12)
				left = 46
			end
			local name = V.Label(row, V.Txt(movement), 13)
			name.Font = Enum.Font.GothamMedium
			name.Position = UDim2.fromOffset(left, 4)
			name.Size = UDim2.new(1, -left - 120, 0, 20)
			local status = V.Label(row, pack and pack.name or V.Txt("Default"), 11, true)
			status.Name = "Status"
			status.Position = UDim2.fromOffset(left, 24)
			status.Size = UDim2.new(1, -left - 120, 0, 16)
			if pack then
				local remove = V.IconButton(row, "remove", V.Txt("Remove"), function()
					V.RemovePackMovements({movement})
					V.ShowPackMovements()
				end, 106)
				remove.Name = "Remove"
				V.Right(remove, 8)
			end
		end
		local keep = V.IconButton(panel, "idle", V.Txt("Keep only Idle"), function()
			local others = {}
			for _, movement in ipairs(V.PackMovements) do if movement ~= "Idle" then others[#others + 1] = movement end end
			V.RemovePackMovements(others)
			V.ShowPackMovements()
		end, 384)
		keep.Name = "KeepOnlyIdle"
		local all = V.IconButton(panel, "refresh", V.Txt("Default animations"), function()
			V.ResetPack()
			V.ShowPackMovements()
		end, 384)
		all.Name = "ResetAllMovements"
	end, {width = 420, height = 590})
end
function V.ChoosePack(pack)
	V.Modal(pack.name, function(panel, close)
		V.Label(panel, V.Txt("Apply to which movement?"), 13, true)
		-- Tick one or several movements, then apply; ticking all of them is the same as "all".
		local chosen, rows, total = {}, {}, #V.PackMovements
		local function count() local n = 0 for _ in pairs(chosen) do n += 1 end return n end
		local sc = V.Make("ScrollingFrame", {
			Name = "PackMovementList", Size = UDim2.new(1, 0, 0, 250), BackgroundTransparency = 1, BorderSizePixel = 0,
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3
			}, panel)
		V.Stack(sc, 6)
		local applyButton, selectButton
		local function refresh()
			local n = count()
			if applyButton then applyButton.Text = V.Txt("Apply selected") .. (n > 0 and "  (" .. n .. ")" or "") end
			if selectButton then selectButton.Text = n == total and V.Txt("Clear selection") or V.Txt("Select all") end
			for _, row in ipairs(rows) do
				local on = chosen[row.movement] == true
				row.box.BackgroundColor3 = on and V.T.accent or V.T.input
				row.mark.Visible = on
			end
		end
		for _, movement in ipairs(V.PackMovements) do
			local row = V.Make("TextButton", {
				Name = "PackMovement_" .. movement, Text = "", AutoButtonColor = false, BackgroundColor3 = V.T.panel,
				BorderSizePixel = 0, Size = UDim2.new(1, -6, 0, 44)
				}, sc)
			V.Round(row, 10)
			local box = V.Make("Frame", {
				Name = "Box", BackgroundColor3 = V.T.input, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 11), Size = UDim2.fromOffset(22, 22)
				}, row)
			V.Round(box, 6)
			V.Stroke(box, V.T.dim)
			local mark = V.Icon(box, "check", 16, V.T.onAccent)
			mark.Position = UDim2.fromOffset(3, 3)
			mark.Visible = false
			local left = 46
			if V.HasFluent(movement:lower()) then
				local glyph = V.Icon(row, movement:lower(), 18, V.T.dim)
				glyph.Name = "MovementIcon"
				glyph.Position = UDim2.fromOffset(46, 13)
				left = 76
			end
			local name = V.Label(row, V.Txt(movement), 13)
			name.Font = Enum.Font.GothamMedium
			name.Position = UDim2.fromOffset(left, 12)
			name.Size = UDim2.new(1, -left - 12, 0, 20)
			row.Activated:Connect(function()
				if chosen[movement] then chosen[movement] = nil else chosen[movement] = true end
				refresh()
			end)
			rows[#rows + 1] = {movement = movement, box = box, mark = mark}
		end
		selectButton = V.Button(panel, V.Txt("Select all"), function()
			if count() == total then chosen = {} else
				for _, movement in ipairs(V.PackMovements) do chosen[movement] = true end
			end
			refresh()
		end, 384)
		selectButton.Name = "SelectAllMovements"
		applyButton = V.IconButton(panel, "animations", V.Txt("Apply selected"), function()
			if count() == 0 then return end
			local picked = {}
			for _, movement in ipairs(V.PackMovements) do if chosen[movement] then picked[#picked + 1] = movement end end
			close()
			V.EquipPack(pack, #picked == total and "all" or picked)
		end, 384)
		applyButton.Name = "ApplySelectedMovements"
		applyButton.BackgroundColor3 = V.T.accent
		applyButton.TextColor3 = V.T.onAccent
		refresh()
	end, {width = 420, height = 520})
end
function V.LoadPlaylists()
	local query = "?userId=" .. tostring(player.UserId) .. "&token=" .. HttpService:UrlEncode(V.GetToken())
	local data = V.Api("GET", "/emote/playlist/list" .. query)
	if data and data.ok then
		V.Playlists = data.playlists or {}
		V.FavoritePlaylists = data.favoritePlaylists or {}
		return true
	end
	return false
end
function V.NotifyEmptyPlaylist()
	V.Notify(V.L.empty, V.Txt("Add at least one emote to the playlist."))
end
function V.SavePlaylist(list)
	if not V.CheckPlaylistName(list.name) then return false end
	-- A playlist must hold at least one real emote id; empty or bogus entries can never be saved.
	local ids = {}
	if type(list.emotes) == "table" then
		for _, id in ipairs(list.emotes) do
			local n = tonumber(id)
			if n and n > 0 and n == math.floor(n) then ids[#ids + 1] = n end
		end
	end
	if #ids == 0 then
		V.NotifyEmptyPlaylist()
		return false
	end
	list = table.clone(list)
	list.emotes = ids
	local res = V.Call("POST", "/emote/playlist/save", {playlist = list})
	if not res or not res.ok then
		if res and res.error == "empty_playlist" then
			V.NotifyEmptyPlaylist()
		elseif res and (res.error == "public_playlist_limit" or res.error == "playlist_name_link"
				or res.error == "playlist_name_profanity" or res.error == "invalid_playlist_name") then
			V.Notify(V.L.badName, V.PlaylistNameMessage(res.error))
		else V.Notify(V.L.netFail, "") end
		return false
	end
	V.LoadPlaylists()
	V.RefreshCards()
	return true
end
function V.NewPlaylist(initialIds)
	V.Modal(V.L.newList, function(panel, close)
		local name = V.Input(panel, V.L.listName)
		name.Name = "PlaylistName"
		local visibility = "private"
		V.Button(panel, V.L.private, function(b)
			visibility = visibility == "private" and "friends" or (visibility == "friends" and "public" or "private")
			b.Text = visibility == "private" and V.L.private or (visibility == "friends" and V.L.friendsOnly or V.L.public)
			end, 604)
		local picker = V.CreateEmotePicker(panel, type(initialIds) == "table" and initialIds or {}, 420)
		local save = V.Button(panel, V.L.save, function()
			local title = name.Text:match("^%s*(.-)%s*$")
			if not V.CheckPlaylistName(title) then return end
			if V.SavePlaylist({
				id = HttpService:GenerateGUID(false), name = title, creator = player.Name, creatorId = player.UserId,
				emotes = picker.GetIds(), visibility = visibility
			}) then
				close()
			end
			end, 604)
		save.Name = "SavePlaylist"
		end, {width = 640, height = 660})
end
function V.AddToPlaylist(emote)
	task.spawn(function()
		V.LoadPlaylists()
		V.Modal(V.Txt("Add to playlist"), function(panel, close)
			local sc = V.Make("ScrollingFrame", {
				Size = UDim2.new(1, 0, 0, 240), BackgroundTransparency = 1, BorderSizePixel = 0,
				AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3
				}, panel)
			V.Stack(sc, 6)
			for _, list in ipairs(V.Playlists) do
				if tonumber(list.creatorId) == player.UserId then
					V.Button(sc, list.name, function()
						local updated = table.clone(list)
						updated.emotes = table.clone(list.emotes or {})
						if not table.find(updated.emotes, emote.id) then table.insert(updated.emotes, emote.id) end
						if V.SavePlaylist(updated) then
							close()
							V.Notify(V.L.saved, emote.name)
						end
						end, 340)
				end
			end
			V.IconButton(panel, "newList", V.L.newList, function()
				close()
				V.NewPlaylist({emote.id})
				end, 354)
		end)
	end)
end
-- Adds several emotes at once (selection mode) to one of the player's playlists, or starts a new one with them.
function V.AddManyToPlaylist(ids, done)
	if #ids == 0 then return end
	task.spawn(function()
		V.LoadPlaylists()
		V.Modal(V.Txt("Add to playlist"), function(panel, close)
			local sc = V.Make("ScrollingFrame", {
				Size = UDim2.new(1, 0, 0, 240), BackgroundTransparency = 1, BorderSizePixel = 0,
				AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3
				}, panel)
			V.Stack(sc, 6)
			for _, list in ipairs(V.Playlists) do
				if tonumber(list.creatorId) == player.UserId then
					V.Button(sc, list.name, function()
						local updated = table.clone(list)
						updated.emotes = table.clone(list.emotes or {})
						for _, id in ipairs(ids) do
							if not table.find(updated.emotes, id) then table.insert(updated.emotes, id) end
						end
						if V.SavePlaylist(updated) then
							close()
							V.Notify(V.L.saved, list.name)
							if done then done() end
						end
						end, 340)
				end
			end
			V.IconButton(panel, "newList", V.L.newList, function()
				close()
				V.NewPlaylist(table.clone(ids))
				if done then done() end
				end, 354)
		end)
	end)
end
function V.EditPlaylist(list)
	V.Modal(list.name, function(panel, close)
		local name = V.Input(panel, V.L.listName)
		name.Text = list.name
		local visibility = list.visibility or "private"
		local function label()
			return visibility == "private" and V.L.private or (visibility == "friends" and V.L.friendsOnly or V.L.public)
		end
		V.Button(panel, label(), function(b)
			visibility = visibility == "private" and "friends" or (visibility == "friends" and "public" or "private")
			b.Text = label()
			end, 354)
		V.Button(panel, V.L.save, function()
			if not V.CheckPlaylistName(name.Text) then return end
			local updated = table.clone(list)
			updated.name = name.Text
			updated.visibility = visibility
			if V.SavePlaylist(updated) then close() end
			end, 354)
		V.IconButton(panel, "edit", V.Txt("Edit emotes"), function()
			close()
			V.EditPlaylistEmotes(list)
			end, 354)
		V.IconButton(panel, "share", V.Txt("Share"), function()
			close()
			V.SharePlaylist(list)
			end, 354)
		V.IconButton(panel, "remove", V.L.delete, function()
			close()
			V.Confirm(list.name, function()
				local data = V.Call("POST", "/emote/playlist/delete", {playlistId = list.id})
				if data and data.ok then
					V.LoadPlaylists()
					V.RefreshCards()
				else V.Notify(V.L.netFail, "") end
			end)
			end, 354)
	end)
end
function V.EditPlaylistEmotes(list)
	V.Modal(list.name, function(panel, close)
		local picker = V.CreateEmotePicker(panel, list.emotes or {}, 520)
		local save = V.Button(panel, V.L.save, function()
			local updated = table.clone(list)
			updated.emotes = picker.GetIds()
			if V.SavePlaylist(updated) then close() end
			end, 604)
		save.Name = "SavePlaylistEmotes"
		end, {width = 640, height = 660})
end
function V.SharePlaylist(list)
	if not V.CheckPlaylistName(list.name) then return end
	V.Modal(V.Txt("Share playlist"), function(panel, close)
		V.IconButton(panel, "share", V.Txt("Create web share link"), function()
			close()
			V.ExportPlaylist(list)
			end, 354)
		local selected = {}
		local shareAll = list.sharedWithEveryone == true
		for _, id in ipairs(list.sharedWith or {}) do selected[tonumber(id)] = true end
		V.Button(panel, V.L.public .. (shareAll and " ✓" or ""), function(b)
			shareAll = not shareAll
			b.Text = V.L.public .. (shareAll and " ✓" or "")
			end, 354)
		local sc = V.Make("ScrollingFrame", {
			Size = UDim2.new(1, 0, 0, 170), BackgroundTransparency = 1, BorderSizePixel = 0,
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3
			}, panel)
		V.Stack(sc, 6)
		for _, friend in ipairs(V.Friends.friends) do
			V.Button(sc, friend.username .. (selected[tonumber(friend.userId)] and " ✓" or ""), function(b)
				local id = tonumber(friend.userId)
				selected[id] = not selected[id]
				b.Text = friend.username .. (selected[id] and " ✓" or "")
				end, 340)
		end
		V.Button(panel, V.L.save, function()
			local ids = {}
			for id, on in pairs(selected) do if on then ids[#ids + 1] = id end end
			local data = V.Call("POST", "/emote/playlist/share", {playlistId = list.id, targetIds = ids, shareAll = shareAll})
			if data and data.ok then
				close()
				V.LoadPlaylists()
				V.RefreshCards()
			elseif data and data.error == "public_playlist_limit" then
				V.Notify(V.L.badName, V.PlaylistNameMessage(data.error))
			else V.Notify(V.L.netFail, "") end
			end, 354)
		end, {height = 470})
end
-- The friends page: sync switch, requests, friends, pending, players of this server (with avatars and per-friend sync).
function V.RenderFriends()
	-- The playlist page cache belongs to the playlist list; friends/settings replace V.content, so drop it.
	V.playlistKey, V.playlistContent = nil, nil
	V.Clear(V.content)
	local filter = V.state.friendFilter or "friends"
	local row = V.Row(V.content, 68)
	local title = V.Label(row, V.L.syncTitle, 14)
	title.Position = UDim2.fromOffset(14, 8)
	title.Size = UDim2.new(1, -128, 0, 24)
	local desc = V.Label(row, V.Txt("Automatically join friends in this server."), 12, true)
	desc.Position = UDim2.fromOffset(14, 36)
	desc.Size = UDim2.new(1, -128, 0, 20)
	-- Same switch as in Settings, so on/off looks the same everywhere.
	title.Font = Enum.Font.GothamMedium
	V.Switch(row, V.Settings.syncEmote == true, function(on)
		V.ApplyFriendSyncSetting(on)
		if not on then V.EndSync() end
	end)
	if filter == "incoming" then
		if #V.Friends.incoming == 0 then V.Section(V.content, V.L.noResult) end
		for _, req in ipairs(V.Friends.incoming) do
			local r = V.Row(V.content, 54)
			local label = V.Label(r, req.username, 14)
			label.Position = UDim2.fromOffset(14, 15)
			label.Size = UDim2.new(1, -192, 0, 24)
			local a = V.Button(r, V.L.accept, function()
				local _, message = V.RespondRequest(req.requestId, true)
				V.Notify(message, "")
				end, 76)
			V.Right(a, 96)
			local d = V.Button(r, V.L.reject, function()
				local _, message = V.RespondRequest(req.requestId, false)
				V.Notify(message, "")
				end, 76)
			V.Right(d)
		end
	end
	if filter == "friends" then
		if #V.Friends.friends == 0 then V.Section(V.content, V.L.noFriends) end
		for _, friend in ipairs(V.Friends.friends) do
			local r = V.Row(V.content, 62)
			local title2 = V.Label(r, friend.username, 14)
			title2.Position = UDim2.fromOffset(14, 7)
			title2.Size = UDim2.new(1, -102, 0, 24)
			local sub = V.Label(r, friend.sameServer and V.L.sameServer or (friend.online and V.L.online or V.L.offline), 12, true)
			sub.Position = UDim2.fromOffset(14, 32)
			local b = V.Button(r, V.L.remove, function()
				V.Confirm(friend.username, function()
					local _, message = V.RemoveFriend(friend.userId)
					V.Notify(message, "")
				end)
				end, 64)
			V.Right(b)
		end
	end
	if filter == "outgoing" then
		if #V.Friends.outgoing == 0 then V.Section(V.content, V.L.noResult) end
		for _, req in ipairs(V.Friends.outgoing) do V.Section(V.content, req.username .. " · " .. V.L.reqPending) end
	end
	if filter == "serverPlayers" then
		if #V.Friends.serverPlayers == 0 then V.Section(V.content, V.L.noResult) end
		for _, other in ipairs(V.Friends.serverPlayers) do
			local r = V.Row(V.content, 52)
			local t = V.Label(r, other.username, 14)
			t.Position = UDim2.fromOffset(14, 14)
			t.Size = UDim2.new(1, -102, 0, 24)
			local b = V.Button(r, V.L.add, function()
				local _, message = V.AddFriend(tonumber(other.userId))
				V.Notify(message, "")
				end, 64)
			V.Right(b)
		end
	end
	V.RefreshFriendFilters()
	local people = {}
	for _, group in ipairs({V.Friends.friends, V.Friends.incoming, V.Friends.serverPlayers}) do
		for _, p in ipairs(group) do people[p.username] = p end
	end
	for _, row in ipairs(V.content:GetChildren()) do
		if row:IsA("Frame") then
			local title = row:FindFirstChildWhichIsA("TextLabel")
			local person = title and people[title.Text]
			if person then
				local avatar = V.Make("ImageLabel", {
					BackgroundColor3 = V.T.raised, BorderSizePixel = 0,
					Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(person.userId) .. "&w=150&h=150",
					Size = UDim2.fromOffset(34, 34), Position = UDim2.new(0, 12, .5, -17)
					}, row)
				V.Round(avatar, 17)
				for _, label in ipairs(row:GetChildren()) do
					if label:IsA("TextLabel") then
						label.Position += UDim2.fromOffset(46, 0)
						label.Size -= UDim2.fromOffset(46, 0)
					end
				end
				if table.find(V.Friends.friends, person) then
					local disabled = V.Settings.disabledSyncFriends or {}
					local blocked = table.find(disabled, tonumber(person.userId)) or table.find(disabled, tostring(person.userId))
					local button = V.Button(row, V.Txt("Sync ") .. (blocked and "−" or "+"), function()
						local nextIds = {}
						for _, id in ipairs(disabled) do if tonumber(id) ~= tonumber(person.userId) then nextIds[#nextIds + 1] = id end end
						if not blocked then nextIds[#nextIds + 1] = tonumber(person.userId) end
						V.Settings.disabledSyncFriends = nextIds
						V.SaveData()
						V.RenderFriends()
						end, 88)
					V.Right(button, 88)
					title.Size = UDim2.new(1, -250, 0, 24)
				end
			end
			V.Stroke(row)
		end
	end
end
-- Settings rows: icon, title, optional one-line description, and the control on the right.
local SETTING_ICONS = {
	speed = "111124612583994", loop = "75357771914987", walk = "walk", hud = "131709076364943",
	recent = "recent", play = "play", refresh = "refresh", chat = "chat", idea = "bulb", cloud = "cloud", options = "sliders",
	notifications = "111068254790965", motion = "134140435588228", theme = "84339441643404",
	language = "128613818761320", key = "key", size = "sliders", wheel = "flash",
}
function V.SettingRow(title, description, iconKey)
	local row = V.Row(V.content, description and 66 or 56)
	V.Stroke(row)
	local left = 16
	local iconId = iconKey and SETTING_ICONS[iconKey]
	if iconId and not V.HasFluent(iconId) and not (iconId == "walk" or iconId == "sliders" or iconId == "play" or V.Icons[iconId] or tonumber(iconId)) then iconId = nil end
	if iconId == "sliders" and iconKey == "size" and V.HasFluent("size") then iconId = "size" end
	if iconId then
		local holder = V.Make("Frame", {
			Name = "IconHolder", Position = UDim2.new(0, 14, .5, -16), Size = UDim2.fromOffset(32, 32),
			BackgroundColor3 = V.T.raised, BorderSizePixel = 0
			}, row)
		V.Round(holder, 9)
		local shapes = {animations = true, sliders = true, walk = true, play = true, size = true}
		local icon = shapes[iconId] and V.Shape(holder, iconId, 18, V.T.text) or V.Icon(holder, iconId, 18, V.T.text)
		icon.Position = UDim2.fromOffset(7, 7)
		left = 58
	end
	local t = V.Label(row, title, 14)
	t.Name = "Title"
	t.Font = Enum.Font.GothamMedium
	t.Position = UDim2.fromOffset(left, description and 13 or 16)
	t.Size = UDim2.new(1, -left - 250, 0, 22)
	if description then
		local d = V.Label(row, description, 11, true)
		d.Name = "Description"
		d.Position = UDim2.fromOffset(left, 36)
		d.Size = UDim2.new(1, -left - 250, 0, 18)
	end
	return row
end
-- An on/off switch; the knob slides and the track takes the accent colour when on.
function V.Switch(parent, on, onChange)
	local M = V.Motion
	local track = V.Make("TextButton", {
		Name = "Switch", Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(46, 26),
		BackgroundColor3 = on and V.T.accent or V.T.raised, BorderSizePixel = 0
		}, parent)
	V.Round(track, 13)
	track:SetAttribute("On", on == true)
	local knob = V.Make("Frame", {
		Name = "Knob", Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(on and 23 or 3, 3),
		BackgroundColor3 = on and V.T.onAccent or V.T.dim, BorderSizePixel = 0
		}, track)
	V.Round(knob, 10)
	local function toggle()
		on = not on
		track:SetAttribute("On", on)
		M.To(knob, {Position = UDim2.fromOffset(on and 23 or 3, 3), BackgroundColor3 = on and V.T.onAccent or V.T.dim}, M.tokens.press)
		M.To(track, {BackgroundColor3 = on and V.T.accent or V.T.raised}, M.tokens.press)
		local ok = V.Try("switch", onChange, on)
		if not ok then V.Notify(V.Txt("Action failed"), V.L.netFail) end
	end
	track.Activated:Connect(toggle)
	V.TouchPad(track, toggle, 8, 11)
	V.Right(track, 16)
	return track
end
-- A segmented control: one choice out of a few, the chosen one filled with the accent colour.
function V.Segmented(parent, options, selected, onPick, width)
	local box = V.Make("Frame", {
		Name = "Segmented", BackgroundColor3 = V.T.input, BorderSizePixel = 0, Size = UDim2.fromOffset(width, 34)
		}, parent)
	V.Round(box, 10)
	V.Stroke(box)
	local w = (width - 6) / #options
	for i, option in ipairs(options) do
		local chosen = option[1] == selected
		local b = V.Make("TextButton", {
			Name = "Option_" .. tostring(option[1]), Text = option[2], AutoButtonColor = false, Font = Enum.Font.GothamMedium,
			TextSize = 12, TextColor3 = chosen and V.T.onAccent or V.T.dim, BackgroundColor3 = V.T.accent,
			BackgroundTransparency = chosen and 0 or 1, BorderSizePixel = 0,
			Position = UDim2.fromOffset(3 + (i - 1) * w, 3), Size = UDim2.fromOffset(w, 28)
			}, box)
		V.Round(b, 8)
		local function pick()
			local ok = V.Try("segmented", onPick, option[1])
			if not ok then V.Notify(V.Txt("Action failed"), V.L.netFail) end
		end
		b.Activated:Connect(pick)
		V.TouchPad(b, pick, 1, 7)
	end
	V.Right(box, 16)
	return box
end
function V.SettingToggle(key, label, description, iconKey)
	local row = V.SettingRow(label, description, iconKey)
	row.Name = "Setting_" .. key
	V.Switch(row, V.Settings[key] == true, function(on)
		V.Settings[key] = on
		if key == "copyEmoteEnabled" then V.ApplyCopySetting() end
		if key == "emoteWheel" then V.ApplyWheelSetting() end
		if key == "showHUD" or key == "loopEmote" or key == "stopOnWalk" then V.RefreshHUD() end
		if key == "loopEmote" and V.anim.track then V.anim.track.Looped = V.Settings.loopEmote end
		V.SaveData()
	end)
	return row
end
-- Interface size: kept in the local save for the next start; window positions are not kept.
local INTERFACE_SIZES = {{.5, "50%"}, {.7, "70%"}, {.85, "85%"}, {1, "100%"}, {1.15, "115%"}}
function V.SetInterfaceScale(value)
	V.uiScale = value
	-- Always a number (1 included): Vexro Cloud merges settings, so a missing key would bring back an old size.
	V.Settings.windowScale = value
	V.Settings.uiScale = nil
	V.Settings.panelPositions = nil
	V.UpdateScale()
	V.StorePanelPositions()
	V.SaveData()
end
-- Small panel under the "Aa" button: the five interface sizes. A click outside closes it.
function V.ShowSizePopover(anchor)
	if V.sizePopover and V.sizePopover.Parent then
		V.sizePopover:Destroy()
		V.sizePopover = nil
		return
	end
	if not (V.gui and anchor and anchor.Parent) then return end
	V.HideTooltip()
	local shade = V.Make("TextButton", {
		Name = "SizePopover", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 40
		}, V.gui)
	V.sizePopover = shade
	shade.Activated:Connect(function()
		shade:Destroy()
		if V.sizePopover == shade then V.sizePopover = nil end
	end)
	local panel = V.Make("Frame", {
		Name = "Panel", BackgroundColor3 = V.T.overlay or V.T.panel, BorderSizePixel = 0, Size = UDim2.fromOffset(278, 96),
		AnchorPoint = Vector2.new(1, 0), ZIndex = 41, Active = true
		}, shade)
	V.Round(panel, 14)
	V.Stroke(panel, V.T.modalStroke)
	-- Same size as the menu it belongs to, but never too small to tap.
	V.Make("UIScale", {Scale = math.max(V.scale and V.scale.Scale or 1, .7) * V.PopupScale()}, panel)
	local ok, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
	local top = ok and inset and inset.Y or 0
	local pos, size = anchor.AbsolutePosition, anchor.AbsoluteSize
	panel.Position = UDim2.fromOffset(pos.X + size.X, pos.Y + size.Y + 8 + top)
	local title = V.Label(panel, V.Txt("Interface size"), 13)
	title.Font = Enum.Font.GothamBold
	title.Position = UDim2.fromOffset(16, 12)
	title.Size = UDim2.new(1, -32, 0, 22)
	local box = V.Segmented(panel, INTERFACE_SIZES, V.CurrentInterfaceScale(), function(value)
		V.SetInterfaceScale(value)
		if V.state.tab == "settings" then V.RenderSettings() end
		-- Reopen at the button's new place with the new choice marked.
		if V.sizePopover then V.sizePopover:Destroy() V.sizePopover = nil end
		task.defer(V.ShowSizePopover, anchor)
	end, 246)
	box.AnchorPoint = Vector2.new(0, 0)
	box.Position = UDim2.fromOffset(16, 46)
	for _, item in ipairs(panel:GetDescendants()) do
		if item:IsA("GuiObject") then item.ZIndex = 42 end
	end
end
function V.CurrentInterfaceScale()
	local current, best = tonumber(V.uiScale) or 1, 1
	for _, entry in ipairs(INTERFACE_SIZES) do
		if math.abs(entry[1] - current) < math.abs(best - current) then best = entry[1] end
	end
	return best
end
function V.SettingSection(text)
	-- No string.upper: it only knows ASCII and would break letters like ö, ü, ş or Cyrillic.
	local label = V.Label(V.content, text, 12, true)
	label.Name = "Section"
	label.Font = Enum.Font.GothamBold
	label.Size = UDim2.new(1, 0, 0, 34)
	label.TextYAlignment = Enum.TextYAlignment.Bottom
	V.Make("UIPadding", {PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6)}, label)
	return label
end
-- The settings page: grouped rows, each with its own icon, description and control (see V.SettingRow).
function V.RenderSettings()
	V.playlistKey, V.playlistContent = nil, nil
	V.Clear(V.content)
	-- Appearance first: size, theme and language are what people look for.
	V.SettingSection(V.Txt("Appearance"))
	local size = V.SettingRow(V.Txt("Interface size"), V.Txt("Make the menu smaller or larger."), "size")
	size.Name = "Setting_interfaceSize"
	V.Segmented(size, INTERFACE_SIZES, V.CurrentInterfaceScale(), function(value)
		V.SetInterfaceScale(value)
		V.RenderSettings()
	end, 240)
	local cards = V.SettingRow(V.Txt("Card size"), nil, "size")
	cards.Name = "Setting_cardSize"
	V.Segmented(cards, {{"small", V.Txt("Small")}, {"normal", V.Txt("Normal")}, {"large", V.Txt("Large")}},
		(V.Settings.cardSize == "small" or V.Settings.cardSize == "large") and V.Settings.cardSize or "normal", function(value)
			V.Settings.cardSize = value
			V.SaveData()
			V.RenderSettings()
		end, 240)
	local theme = V.SettingRow(V.L.theme, V.ThemeName(V.Settings.theme), "theme")
	theme.Name = "Setting_theme"
	local change = V.Button(theme, V.Txt("Change"), V.ChooseTheme, 96)
	change.Name = "ChooseTheme"
	V.Right(change, 16)
	local language = V.SettingRow(V.L.language, tostring(V.Settings.language or "EN"), "language")
	language.Name = "Setting_language"
	local lc = V.Button(language, V.Txt("Change"), V.ChooseLanguage, 96)
	lc.Name = "ChooseLanguage"
	V.Right(lc, 16)
	V.SettingToggle("reduceMotion", V.Txt("Reduce motion"), nil, "motion")
	V.SettingToggle("showHUD", V.L.hud, nil, "hud")

	V.SettingSection(V.Txt("Playback"))
	local speed = V.SettingRow(V.L.speed, nil, "speed")
	speed.Name = "Setting_speed"
	-- +/- only change the number in place: rebuilding the whole page would throw the scroll position back to the top.
	local value
	local function showSpeed() value.Text = (string.format("%.2fx", V.Settings.speed):gsub("0x$", "x")) V.RefreshHUD() end
	local plus = V.Button(speed, "+", function()
		V.SetSpeed(V.Settings.speed + 0.25)
		showSpeed()
		end, 36)
	V.Right(plus, 16)
	value = V.Label(speed, string.format("%.2fx", V.Settings.speed):gsub("0x$", "x"), 13)
	value.Name = "SpeedValue"
	value.Font = Enum.Font.GothamBold
	value.TextXAlignment = Enum.TextXAlignment.Center
	value.AnchorPoint = Vector2.new(1, .5)
	value.Position = UDim2.new(1, -56, .5, 0)
	value.Size = UDim2.fromOffset(56, 24)
	local minus = V.Button(speed, "−", function()
		V.SetSpeed(V.Settings.speed - 0.25)
		showSpeed()
		end, 36)
	V.Right(minus, 116)
	V.SettingToggle("loopEmote", V.L.loop, nil, "loop")
	V.SettingToggle("stopOnWalk", V.L.stopOnWalk, nil, "walk")
	V.SettingToggle("keepOnRespawn", V.Txt("Keep emote after respawn"), nil, "recent")
	V.SettingToggle("autoPlayLast", V.Txt("Play last emote on start"), nil, "play")
	if V.ShowPlaybackSettings then
		local advancedRow = V.SettingRow(V.PlaybackText("title"), nil, "options")
		advancedRow.Name = "Setting_advanced"
		local advanced = V.Button(advancedRow, V.Txt("Open"), V.ShowPlaybackSettings, 96)
		advanced.Name = "AdvancedPlayback"
		V.Right(advanced, 16)
	end

	V.SettingSection(V.Txt("Controls"))
	if UserInputService.KeyboardEnabled then
		local menuRow = V.SettingRow(V.Txt("Menu key"), V.KeyLabel(V.MenuKeyName()), "key")
		menuRow.Name = "Setting_menuKey"
		local pick = V.Button(menuRow, V.Txt("Change"), function() V.ChooseMenuKey(false) end, 96)
		pick.Name = "ChooseMenuKey"
		V.Right(pick, 16)
		local shortcuts = V.SettingRow(V.Txt("Keyboard shortcuts"), nil, "key")
		shortcuts.Name = "Setting_shortcuts"
		local show = V.Button(shortcuts, V.Txt("Open"), V.ShowShortcuts, 96)
		V.Right(show, 16)
	end
	local wheelKeyText = V.Keybinds.EmoteWheel or "Period"
	V.SettingToggle("emoteWheel", V.Txt("Emote wheel"), V.Txt("Round picker with favorites, search and animations.")
		.. (UserInputService.KeyboardEnabled and ("  ·  " .. (wheelKeyText == "Period" and "." or V.KeyLabel(wheelKeyText))) or ""), "wheel")
	local keys = V.SettingRow(V.UsesTouchShortcuts() and V.Txt("Manage quick access") or V.Txt("Manage key bindings"), nil, "key")
	keys.Name = "Setting_keys"
	local manage = V.Button(keys, V.Txt("Open"), V.ShowKeyManager, 96)
	V.Right(manage, 16)
	V.SettingToggle("notifications", V.L.notifications, nil, "notifications")
	local positions = V.SettingRow(V.Txt("Reset positions"), nil, "refresh")
	positions.Name = "Setting_positions"
	local reset = V.Button(positions, V.Txt("Reset"), function()
		V.windowPosition = nil
		V.openPosition = nil
		V.window.Position = UDim2.fromScale(.5, .5)
		V.open.Position = UDim2.new(0, 14, .5, -30)
		V.ResetQuickSpots()
		V.UpdateScale()
		V.ClampOpenMenu()
		end, 96)
	V.Right(reset, 16)

	V.SettingSection("Vexro Chat")
	local chat = V.SettingRow("Vexro Chat", V.Txt("Open chat with Discord-style channels."), "chat")
	chat.Name = "Setting_chat"
	local runChat = V.Button(chat, V.Txt("Execute"), function(button) V.ExecuteChat(button) end, 96)
	runChat.Name = "ExecuteChat"
	V.Right(runChat, 16)

	V.SettingSection("Vexro Cloud")
	local request = V.SettingRow(V.Txt("Request a feature"), nil, "idea")
	request.Name = "Setting_requestFeature"
	local askIdea = V.Button(request, V.Txt("Open"), function() V.OpenFeedback("request") end, 96)
	V.Right(askIdea, 16)
	local cloud = V.SettingRow(V.Txt("Cloud save details"), V.CloudText()[V.CloudState()], "cloud")
	cloud.Name = "Setting_cloud"
	local details = V.Button(cloud, V.Txt("Open"), V.ShowCloudDetails, 96)
	V.Right(details, 16)
	V.SettingToggle("errorStats", V.Txt("Anonymous error counts"), V.Txt("Sends only the name of what failed and how often, never your account or messages."), "cloud")
	local footer = V.Label(V.content, "Vexro Emote V7 · Zyrovell · " .. V.Txt("OPEN SOURCE FOREVER"), 10, true)
	footer.Name = "Footer"
	footer.TextXAlignment = Enum.TextXAlignment.Center
	footer.Size = UDim2.new(1, 0, 0, 40)
end
function V.SetSpeed(speed)
	V.Settings.speed = math.clamp(math.floor(speed * 100 + 0.5) / 100, 0.25, 3)
	V.ApplySpeed()
	V.SaveData()
	V.PublishPlaylistPlayback()
end
V.OnSocialChanged = function() if V.state.tab == "friends" and V.content then V.RenderFriends() end end

function V.SyncTabTexts()
	if V.workspaceCaption then V.workspaceCaption.Text = V.Txt("WORKSPACE") end
	if not V.tabButtons then return end
	if V.tabButtons.home then V.tabButtons.home.Text = V.Txt("Home") end
	if V.tabButtons.emotes then V.tabButtons.emotes.Text = V.Txt("Emotes") end
	if V.tabButtons.animations then V.tabButtons.animations.Text = V.Txt("Animations") end
	if V.tabButtons.playlists then V.tabButtons.playlists.Text = V.Txt("Playlists") end
	if V.tabButtons.friends then V.tabButtons.friends.Text = V.Txt("Friends") end
	if V.tabButtons.settings then V.tabButtons.settings.Text = V.Txt("Settings") end
end
function V.SyncFilterTexts()
	if not V.filters then return end
	if V.filters.all then V.filters.all.Text = V.L.all end
	if V.filters.favorites then V.filters.favorites.Text = V.L.favorites end
	if V.filters.recent then V.filters.recent.Text = V.L.recent end
	if V.filters.keys then V.filters.keys.Text = V.UsesTouchShortcuts() and V.Txt("Quick access") or V.L.keys end
end
-- Visual layer: icon navigation, illustrated cards and a persistent playback dock.
V.Icons = {
	emote = "138124492647096", search = "100759629447583", favorite = "93183827459132", favoriteOn = "119702985108209",
	recent = "122935683174823", key = "107253187551043", settings = "126642996336108", check = "71514022902819",
	close = "116130360230908", refresh = "137749172853558", info = "131092546787383", animations = "98400541052448"
}
function V.Icon(parent, id, size, color)
	local fluent = V.FluentAsset(id)
	if fluent then
		return V.Make("ImageLabel", {
			Name = "Icon", BackgroundTransparency = 1, Image = fluent, ImageColor3 = color or V.T.dim,
			Size = UDim2.fromOffset(size or 20, size or 20), ScaleType = Enum.ScaleType.Fit
			}, parent)
	end
	local asset = V.Icons[id] or id
	local label = V.Make("ImageLabel", {
		Name = "Icon", BackgroundTransparency = 1, Image = "rbxassetid://" .. asset, ImageColor3 = color or V.T.dim,
		Size = UDim2.fromOffset(size or 20, size or 20), ScaleType = Enum.ScaleType.Fit
		}, parent)
	V.iconCache = V.iconCache or {}
	V.iconPending = V.iconPending or {}
	if V.iconCache[asset] then
		label.Image = V.iconCache[asset]
	elseif not V.iconPending[asset] then
		V.iconPending[asset] = true
		task.spawn(function()
			local ok, objects = pcall(function() return game:GetObjects("rbxassetid://" .. asset) end)
			if ok then
				for _, obj in ipairs(objects) do
					local candidate = obj:IsA("Decal") and obj or obj:FindFirstChildWhichIsA("Decal", true)
					if candidate then V.iconCache[asset] = candidate.Texture end
					if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then V.iconCache[asset] = obj.Image end
					obj:Destroy()
				end
			end
			if V.iconCache[asset] and V.gui then
				for _, img in ipairs(V.gui:GetDescendants()) do
					if img:IsA("ImageLabel") and img.Image == "rbxassetid://" .. asset then img.Image = V.iconCache[asset] end
				end
			end
		end)
	end
	return label
end
-- Named primitives for actions without an existing asset. No font-dependent glyphs.
function V.Shape(parent, name, size, color)
	local fluent = V.FluentAsset(name)
	if fluent then
		return V.Make("ImageLabel", {
			Name = "Icon", BackgroundTransparency = 1, Image = fluent, ImageColor3 = color or V.T.text,
			Size = UDim2.fromOffset(size or 20, size or 20), ScaleType = Enum.ScaleType.Fit
			}, parent)
	end
	local root = V.Make("Frame", {Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(size or 20, size or 20)}, parent)
	local function line(x, y, w, h, r)
		local f = V.Make("Frame", {
			BackgroundColor3 = color or V.T.text, BorderSizePixel = 0, Position = UDim2.fromScale(x, y),
			Size = UDim2.fromScale(w, h), Rotation = r or 0
			}, root)
		V.Round(f, 2)
		return f
	end
	if name == "dice" then
		local face = V.Make("Frame", {
			Name = "DiceFace", BackgroundTransparency = 1, Position = UDim2.fromScale(.12, .12),
			Size = UDim2.fromScale(.76, .76)
			}, root)
		V.Round(face, 4)
		V.Make("UIStroke", {Color = color or V.T.text, Thickness = 1.3}, face)
		for _, p in ipairs({{.32, .32}, {.68, .32}, {.5, .5}, {.32, .68}, {.68, .68}}) do
			local dot = line(p[1] - .055, p[2] - .055, .11, .11)
			V.Round(dot, 4)
		end
	elseif name == "play" then
		for i = 0, 7 do line(.28 + i * .045, .20 + i * .037, .06, .60 - i * .074) end
	elseif name == "pause" then
		line(.26, .22, .16, .56)
		line(.58, .22, .16, .56)
	elseif name == "stop" then
		line(.24, .24, .52, .52)
	elseif name == "plus" then
		line(.18, .45, .64, .10)
		line(.45, .18, .10, .64)
	elseif name == "bulb" then
		local glass = line(.24, .06, .52, .52)
		V.Round(glass, 20)
		line(.36, .64, .28, .09)
		line(.40, .79, .20, .09)
	elseif name == "minus" then
		line(.2, .45, .6, .1)
	elseif name == "close" then
		line(.12, .45, .76, .085, 45)
		line(.12, .45, .76, .085, -45)
	elseif name == "friends" then
		local a = line(.20, .12, .27, .27)
		V.Round(a, 20)
		local b = line(.54, .20, .23, .23)
		V.Round(b, 20)
		local c = line(.10, .48, .47, .36)
		V.Round(c, 9)
		local d = line(.55, .53, .35, .30)
		V.Round(d, 8)
	elseif name == "animations" then
		local head = line(.44, .08, .20, .20)
		V.Round(head, 20)
		line(.43, .32, .12, .32, 14)
		line(.25, .37, .25, .09, -35)
		line(.52, .40, .25, .09, 35)
		line(.34, .61, .11, .30, 24)
		line(.55, .61, .11, .30, -24)
	elseif name == "walk" then
		local head = line(.49, .04, .18, .18)
		V.Round(head, 20)
		line(.44, .26, .11, .34, 14)
		line(.26, .31, .24, .08, -32)
		line(.19, .43, .09, .21, 14)
		line(.51, .34, .20, .08, 42)
		line(.65, .43, .19, .08, 8)
		line(.34, .55, .10, .39, 22)
		line(.48, .56, .10, .22, -36)
		line(.57, .73, .10, .23, -12)
	elseif name == "list" then
		for i = 0, 2 do
			line(.32, .24 + i * .22, .52, .08)
			local d = line(.12, .24 + i * .22, .08, .08)
			V.Round(d, 10)
		end
	elseif name == "sliders" then
		for i, x in ipairs({.62, .28, .52}) do
			local y = .14 + (i - 1) * .3
			line(.1, y + .05, .8, .08)
			local knob = line(x - .09, y - .02, .2, .22)
			V.Round(knob, 10)
		end
	elseif name == "next" then
		line(.36, .25, .35, .10, 45)
		line(.36, .53, .35, .10, -45)
	elseif name == "prev" then
		line(.30, .25, .35, .10, -45)
		line(.30, .53, .35, .10, 45)
	end
	return root
end
-- Puts a Fluent icon at the left edge of a button; the label stays centred in the room that is left.
function V.ButtonIcon(button, key, size, color)
	if not V.HasFluent(key) then return nil end
	size = size or 16
	local pad = size + 14
	local padding = button:FindFirstChildOfClass("UIPadding") or V.Make("UIPadding", {}, button)
	padding.PaddingLeft = UDim.new(0, pad)
	padding.PaddingRight = UDim.new(0, pad) -- same room on the right, so the label stays centred on the whole button
	button.TextTruncate = Enum.TextTruncate.AtEnd
	local icon = V.Icon(button, key, size, color or button.TextColor3)
	icon.Name = "ButtonIcon"
	icon.AnchorPoint = Vector2.new(0, .5)
	icon.Position = UDim2.new(0, 12 - pad, .5, 0)
	icon.ZIndex = button.ZIndex + 1
	-- Buttons recolour their label (selected, disabled, on the accent); the icon follows it.
	button:GetPropertyChangedSignal("TextColor3"):Connect(function() icon.ImageColor3 = button.TextColor3 end)
	return icon
end
function V.IconButton(parent, key, text, callback, width)
	local button = V.Button(parent, text, callback, width)
	V.ButtonIcon(button, key)
	return button
end
function V.Action(parent, name, callback, size, color)
	local b = V.Button(parent, "", callback, size or 32)
	b.Name = name
	b.Size = UDim2.fromOffset(size or 32, size or 32)
	local icon = V.Shape(b, name, 18, color or V.T.text)
	icon.AnchorPoint = Vector2.new(.5, .5)
	icon.Position = UDim2.fromScale(.5, .5)
	return b
end
function V.Stroke(parent, color)
	-- Border mode: on a button or text box the default mode would outline the letters and make them glow.
	return V.Make("UIStroke", {
		Color = color or V.T.stroke, Thickness = 1, Transparency = .2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		}, parent)
end
-- Wide cards in two columns: artwork on the left, name and actions on the right.
-- Emote and pack tiles: a square picture with the name under it, several per row.
-- Few, large tiles with room between them: the menu should feel calm, not packed.
local TILE = {gap = 12, sizes = {
	small = {height = 84, columns = {compact = 2, desktop = 2}},
	normal = {height = 108, columns = {compact = 2, desktop = 2}},
	large = {height = 144, columns = {compact = 1, desktop = 2}},
}}
function V.CardSize() return TILE.sizes[V.Settings.cardSize] or TILE.sizes.normal end
function V.CardHeight() return V.CardSize().height end
function V.ContentLayout(grid)
	for _, c in ipairs(V.content:GetChildren()) do if c:IsA("UIListLayout") or c:IsA("UIGridLayout") then c:Destroy() end end
	if grid then
		local columns = V.compact and V.CardSize().columns.compact or V.CardSize().columns.desktop
		V.Make("UIGridLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder, FillDirectionMaxCells = columns,
			CellSize = UDim2.new(1 / columns, -math.ceil(TILE.gap * (columns - 1) / columns) - 1, 0,
				V.CardHeight()),
			CellPadding = UDim2.fromOffset(TILE.gap, TILE.gap)
			}, V.content)
	else V.Stack(V.content, 10) end
end
-- On a phone the empty "choose an emote" bar is hidden; it comes back when something plays.
function V.HudVisible()
	if V.state.selecting then return true end -- the selection actions sit in the bar's place
	return V.Settings.showHUD == true and not ((V.compact or V.state.tab == "home") and not V.state.current)
end

-- Selection mode (emotes tab): tiles get a checkbox; the bar at the bottom acts on all chosen emotes.
function V.SetSelecting(on)
	V.state.selecting = on and true or nil
	V.state.selected = {}
	V.RefreshBulkBar()
	V.RefreshHUD()
	V.RefreshCards()
end
function V.ToggleSelected(id)
	local list = V.state.selected or {}
	local at = table.find(list, id)
	if at then table.remove(list, at) else list[#list + 1] = id end
	V.state.selected = list
	V.RefreshBulkBar()
	V.RefreshCards()
end
function V.RefreshBulkBar()
	local bar = V.bulkBar
	if not (bar and bar.Parent) then return end
	local count = #(V.state.selected or {})
	bar.Visible = V.state.selecting == true
	bar.Count.Text = string.format(V.Txt("%d selected"), count)
	bar.Hint.Text = count == 0 and V.Txt("Tap emotes to choose them.") or V.Txt("Play them in order or add them to a playlist.")
	for _, name in ipairs({"PlaySelection", "AddSelection"}) do
		local b = bar:FindFirstChild(name)
		if b then
			b.AutoButtonColor = count > 0
			b.TextTransparency = count > 0 and 0 or .55
		end
	end
end
function V.BuildBulkBar()
	local bar = V.Make("Frame", {
		Name = "SelectionBar", Size = UDim2.fromScale(1, 1), BackgroundColor3 = V.T.dock, BorderSizePixel = 0, ZIndex = 8, Visible = false
		}, V.hud)
	V.Round(bar, 13)
	V.bulkBar = bar
	local count = V.Label(bar, "", 14)
	count.Name = "Count"
	count.Font = Enum.Font.GothamBold
	count.Position = UDim2.fromOffset(18, 11)
	count.Size = UDim2.new(1, -460, 0, 22)
	count.ZIndex = 9
	local hint = V.Label(bar, "", 11, true)
	hint.Name = "Hint"
	hint.Position = UDim2.fromOffset(18, 33)
	hint.Size = UDim2.new(1, -460, 0, 18)
	hint.ZIndex = 9
	local function selection() return table.clone(V.state.selected or {}) end
	local cancel = V.IconButton(bar, "close", V.Txt("Cancel"), function() V.SetSelecting(false) end, 104)
	cancel.Name = "CancelSelection"
	V.Right(cancel, 14)
	local add = V.IconButton(bar, "newList", V.Txt("Add to playlist"), function()
		local ids = selection()
		if #ids > 0 then V.AddManyToPlaylist(ids, function() V.SetSelecting(false) end) end
		end, 150)
	add.Name = "AddSelection"
	V.Right(add, 120)
	local play = V.IconButton(bar, "play", V.Txt("Play in order"), function()
		local ids = selection()
		if #ids == 0 then return end
		V.SetSelecting(false)
		V.StartPlaylist(V.Txt("Selection"), ids)
		end, 150)
	play.Name = "PlaySelection"
	play.BackgroundColor3 = V.T.accent
	play.TextColor3 = V.T.onAccent
	V.Right(play, 280)
	for _, b in ipairs({cancel, add, play}) do b.ZIndex = 9 end
	V.RefreshBulkBar()
end

-- Every keyboard shortcut in one place, with a way to change them.
function V.ShowShortcuts()
	-- The dialog is as tall as its lines: two fixed ones, up to five emote keys, and one hint or "+n" line.
	local keys = 0
	for id, bind in pairs(V.Keybinds) do
		if tonumber(id) and type(bind) == "table" and bind.key then keys += 1 end
	end
	local extraMenuLine = V.RightShiftOpensMenu and V.RightShiftOpensMenu() and V.MenuKeyName() ~= "RightShift"
	local lines = 2 + (extraMenuLine and 1 or 0) + math.min(keys, 5)
	local height = 64 + lines * 44 + 46 + 52 + 52
	V.Modal(V.Txt("Keyboard shortcuts"), function(panel, close)
		local function line(action, key)
			local row = V.Make("Frame", {BackgroundColor3 = V.T.panel, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 34)}, panel)
			V.Round(row, 9)
			local a = V.Label(row, action, 13)
			a.Position = UDim2.fromOffset(12, 5)
			a.Size = UDim2.new(1, -120, 0, 24)
			local k = V.Make("TextLabel", {
				Text = key, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = V.T.text, BackgroundColor3 = V.T.raised,
				BorderSizePixel = 0, AnchorPoint = Vector2.new(1, .5), Position = UDim2.new(1, -10, .5, 0),
				AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(24, 22)
				}, row)
			V.Make("UIPadding", {PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, k)
			V.Round(k, 6)
			V.Stroke(k)
		end
		line(V.Txt("Open / close menu"), V.KeyLabel(V.MenuKeyName()))
		if V.RightShiftOpensMenu and V.RightShiftOpensMenu() and V.MenuKeyName() ~= "RightShift" then
			line(V.Txt("Open / close menu"), V.KeyLabel("RightShift"))
		end
		line(V.Txt("Stop emote"), V.KeyLabel(V.Keybinds.CancelEmote or "X"))
		local shown, extra = 0, 0
		for id, bind in pairs(V.Keybinds) do
			if tonumber(id) and type(bind) == "table" and bind.key then
				if shown < 5 then
					line(tostring(bind.name or id), V.KeyLabel(bind.key))
					shown += 1
				else extra += 1 end
			end
		end
		if shown == 0 then
			local hint = V.Label(panel, V.Txt("Give an emote its own key from its ••• menu."), 12, true)
			hint.TextWrapped = true
			hint.Size = UDim2.new(1, 0, 0, 36)
		elseif extra > 0 then
			V.Label(panel, "+" .. extra, 12, true)
		end
		local manage = V.Button(panel, V.Txt("Manage key bindings"), function()
			close()
			V.ShowKeyManager()
			end, 384)
		manage.Name = "ManageKeys"
		end, {width = 420, height = height})
end
function V.RefreshHUD()
	if not V.hud then return end
	local current = V.state.current
	local hudVisible = V.HudVisible()
	if V.hud.Visible ~= hudVisible then
		V.hud.Visible = hudVisible
		-- The content takes the bar's place on phones, so the layout below it changes too.
		if V.compact or V.state.tab == "home" then
			V.UpdateBrowseChrome()
			V.RenderHome()
		end
	end
	V.hudTitle.Text = current and current.name or V.Txt("Choose an emote")
	V.hudSub.Text = current and (V.state.playlistName or (V.state.syncPartner and V.L.friendSync) or V.L.playing)
		or V.Txt("Start playing from your library")
	-- Empty bar: offer the emote played last (the big play button picks a random one).
	if V.hudResume then
		local last = not current and V.Recent[1] and V.EmotesById[V.Recent[1]]
		V.hudResume.Visible = last ~= nil and last ~= false
		if last then
			V.hudResume.Text = V.Txt("Last:") .. " " .. tostring(last.name)
			V.hudSub.Text = V.Txt("Tap play for a random emote")
		end
		local room = V.hudResume.Visible and -430 or -350
		V.hudTitle.Size = UDim2.new(1, room, 0, 23)
		V.hudSub.Size = UDim2.new(1, room, 0, 18)
	end
	V.hudImage.Image = current and ("rbxthumb://type=Asset&id=" .. current.id .. "&w=150&h=150") or "rbxassetid://" .. V.Icons.emote
	for _, child in ipairs(V.pauseButton:GetChildren()) do if child.Name == "Icon" then child:Destroy() end end
	local icon = V.Shape(V.pauseButton, (V.state.paused or not current) and "play" or "pause", 20, V.T.onAccent)
	icon.Position = UDim2.fromOffset(12, 12)
	V.hudSpeed.Text = string.format("%gx", math.floor(V.Settings.speed * 100 + 0.5) / 100)
	if V.hudAdvanced and V.PlaybackDefaults and V.PlaySetting then
		local changed = false
		for key, value in pairs(V.PlaybackDefaults) do
			if V.PlaySetting(key) ~= value then changed = true end
		end
		V.hudAdvanced.CustomDot.Visible = changed
	end
	if V.hudWalk then
		V.hudWalk:SetAttribute("Enabled", V.Settings.stopOnWalk == true)
		V.hudWalk.Slash.Visible = not V.Settings.stopOnWalk
	end
	if V.hudLoop then
		local enabled = V.Settings.loopEmote == true
		V.hudLoop:SetAttribute("Enabled", enabled)
		V.hudLoop.Slash.Visible = not enabled
		V.hudLoop.BackgroundTransparency = enabled and 0 or 1
		V.hudLoop.BackgroundColor3 = V.T.raised
		V.hudLoop.Icon.ImageColor3 = enabled and V.T.accent or V.T.dim
	end
end
function V.TogglePlaybackSetting(key)
	if key ~= "loopEmote" and key ~= "stopOnWalk" then return end
	V.Settings[key] = not V.Settings[key]
	if key == "loopEmote" and V.anim.track then V.anim.track.Looped = V.Settings.loopEmote end
	V.RefreshHUD()
	V.SaveData()
	if V.state.tab == "settings" then V.RenderSettings() end
end
function V.ShowCardActions(e)
	local touch = V.UsesTouchShortcuts()
	local quick = touch and V.MobileQuick[tostring(e.id)] ~= nil
	local bind = V.Keybinds[tostring(e.id)]
	local favorite = V.IsFavorite(e.id)
	V.Modal(e.name, function(panel, close)
		local function action(name, text, callback)
			local b = V.Button(panel, text, function()
				close()
				callback()
				end, 354)
			b.Name = name
			b.Size = UDim2.new(1, 0, 0, 42)
		end
		action("PreviewEmote", V.Txt("Preview"), function() V.PreviewEmote(e.id, e.name) end)
		action("ToggleFavorite", favorite and V.Txt("Unfavorite") or V.Txt("Favorite"), function()
			V.ToggleFavorite(e.id)
			V.RefreshCards()
		end)
		local keyText = touch and (V.Txt("Quick access") .. "  " .. (quick and "−" or "+"))
			or (V.Txt("Assign a key") .. (bind and bind.key and "  ·  " .. bind.key or ""))
		action("AssignEmoteKey", keyText, function() V.BindKey(e.id, e.name) end)
		action("AddToPlaylist", V.Txt("Add to playlist"), function() V.AddToPlaylist(e) end)
		-- Starts selection mode with this emote already chosen (several emotes into a playlist, or played in order).
		action("SelectSeveral", V.Txt("Select several"), function()
			V.SetSelecting(true)
			V.ToggleSelected(e.id)
		end)
		action("EmoteInfo", V.L.info or V.Txt("Info"), function() V.ShowEmoteInfo(e) end)
		end, {height = 434})
	local panel = V.modal and V.modal:FindFirstChild("Panel")
	if not panel then return end
	for _, entry in ipairs({
		{"PreviewEmote", "130042382811233"},
		{"ToggleFavorite", favorite and "favoriteOn" or "favorite"},
		{"AssignEmoteKey", "key"},
		{"AddToPlaylist", V.HasFluent("newList") and "newList" or "list", not V.HasFluent("newList")},
		{"SelectSeveral", V.HasFluent("select") and "select" or "check"},
		{"EmoteInfo", "info"},
		{"ModalCancel", "close", true},
	}) do
		local button = panel:FindFirstChild(entry[1])
		if button then
			-- Reserve equal text insets so long translations cannot cover the icon.
			V.Make("UIPadding", {PaddingLeft = UDim.new(0, 44), PaddingRight = UDim.new(0, 44)}, button)
			button.TextTruncate = Enum.TextTruncate.AtEnd
			local icon = entry[3] and V.Shape(button, entry[2], 20, V.T.text) or V.Icon(button, entry[2], 20, V.T.text)
			icon.Name = "ActionIcon"
			icon.AnchorPoint = Vector2.new(0, .5)
			icon.Position = UDim2.new(0, -30, .5, 0)
			icon.ZIndex = button.ZIndex + 1
		end
	end
end
-- One emote or animation pack card, wide: a framed picture on the left; name, description and a Play button on the right.
-- Tapping it plays the emote (or opens the pack's movement choice); the "•••" corner opens everything else.
function V.BuildCard(e, index)
	local compact = V.compact
	local active = V.state.current and V.state.current.id == e.id
	local height = V.CardHeight()
	local side = height - 16
	local textX = 8 + side + 12
	-- The star and the "•••" menu are big enough to hit with a thumb as well as a mouse.
	local button = compact and 38 or 32
	local card = V.Make("Frame", {
		Name = "Card_" .. tostring(e.id), LayoutOrder = index, BackgroundColor3 = V.T.art, BackgroundTransparency = .15,
		BorderSizePixel = 0
		}, V.content)
	V.Round(card, 16)
	-- A plain, light frame; the playing and the selected card switch to the accent colour.
	local border = V.Stroke(card, V.T.dim)
	border.Thickness = 2
	border.Transparency = .5
	local tap = V.Make("TextButton", {
		Name = "CardTap", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1)
		}, card)
	local selecting = V.state.selecting and not e.isPack and not e.isCopied
	local selected = selecting and table.find(V.state.selected or {}, e.id) ~= nil
	local function activate()
		if selecting then V.ToggleSelected(e.id)
		elseif e.isCopied then V.ChooseCopied(e)
		elseif e.isPack then V.ChoosePack(e) else V.PlayFromCard(e.id) end
	end
	tap.Activated:Connect(activate)
	if active or selected then
		border.Color = V.T.accent
		border.Transparency = 0
	end

	-- The picture, square, in its own frame on a slightly lighter well.
	local art = V.Make("Frame", {
		Name = "Artwork", BackgroundColor3 = V.T.art:Lerp(V.T.text, .05), BorderSizePixel = 0, Position = UDim2.fromOffset(8, 8),
		Size = UDim2.fromOffset(side, side), ClipsDescendants = true
		}, card)
	V.Round(art, 12)
	local artStroke = V.Stroke(art, V.T.dim)
	artStroke.Thickness = 2
	artStroke.Transparency = .5
	local assetId = e.isPack and tostring(e.id):gsub("anim_", "") or tostring(e.id)
	local image = V.Make("ImageLabel", {
		Name = "Thumbnail", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		Image = "rbxthumb://type=" .. (e.isPack and "BundleThumbnail" or "Asset") .. "&id=" .. assetId .. "&w=420&h=420",
		ScaleType = Enum.ScaleType.Fit
		}, art)

	-- Name and description.
	local title = V.Label(card, e.name, compact and 13 or 14)
	title.Name = "CardTitle"
	title.Font = Enum.Font.GothamBold
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.Position = UDim2.fromOffset(textX, compact and 9 or 12)
	title.Size = UDim2.new(1, -textX - 18 - ((e.isPack or e.isCopied) and button or button * 2 + 6), 0, 20)
	local copiedNote = e.isCopied and ((e.slot and (V.Txt(e.slot) .. "  ·  ") or "") .. (e.from and (V.Txt("Copied from") .. " " .. e.from) or "")) or nil
	local desc = V.Label(card, copiedNote or (e.isPack and V.Txt("Animation pack") or ""), compact and 11 or 12, true)
	desc.Name = "CardDesc"
	desc.Visible = height >= 100 -- small cards: name and buttons only
	desc.TextWrapped = true
	desc.TextTruncate = Enum.TextTruncate.AtEnd
	desc.TextYAlignment = Enum.TextYAlignment.Top
	desc.Position = UDim2.fromOffset(textX, compact and 48 or 45)
	desc.Size = UDim2.new(1, -textX - 12, 0, compact and 24 or 30)
	if not e.isPack and not e.isCopied then
		-- Descriptions are fetched as the card appears (spread out a little) and remembered.
		task.delay((index % 24) * .05, function()
			if not desc.Parent then return end
			V.EmoteDescription(e.id, function(text)
				if not desc.Parent then return end
				local clean = type(text) == "string" and text:gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
				desc.Text = clean ~= "" and clean or V.Txt("No description available.")
			end)
		end)
	end

	-- Bottom right: Play (Apply for a pack; Stop while this emote plays).
	local playText = active and V.L.stop or ((e.isPack or e.isCopied) and V.Txt("Apply") or V.L.play)
	local playWidth = math.max(54, game:GetService("TextService"):GetTextSize(tostring(playText), 11, Enum.Font.GothamBold,
		Vector2.new(400, 40)).X + 26)
	local play = V.Make("TextButton", {
		Name = "PlayButton", Text = playText, Font = Enum.Font.GothamBold,
		TextSize = 11, TextColor3 = active and V.T.onAccent or V.T.text, AutoButtonColor = false,
		BackgroundColor3 = active and V.T.accent or V.T.raised, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -10, 1, -10), Size = UDim2.fromOffset(playWidth, compact and 26 or 24)
		}, card)
	V.Round(play, 8)
	play.Activated:Connect(activate)
	V.TouchPad(play, activate, 8, 8)

	local favorite = e.isPack and table.find(V.Settings.favoriteAnimationPacks or {}, e.id) ~= nil or (not e.isPack and V.IsFavorite(e.id))
	if selecting then
		-- While selecting: a checkbox in the picture's corner replaces the star and the menu.
		local box = V.Make("TextButton", {
			Name = "SelectBox", Text = "", AutoButtonColor = false, BorderSizePixel = 0,
			BackgroundColor3 = selected and V.T.accent or (V.T.overlay or V.T.panel), Position = UDim2.fromOffset(4, 4),
			Size = UDim2.fromOffset(button - 4, button - 4), ZIndex = 3
			}, art)
		V.Round(box, 7)
		V.Stroke(box, selected and V.T.accent or V.T.dim)
		if selected then
			local mark = V.Icon(box, "check", 16, V.T.onAccent)
			mark.AnchorPoint = Vector2.new(.5, .5)
			mark.Position = UDim2.fromScale(.5, .5)
			mark.ZIndex = 4
		end
		local function toggleSelected() V.ToggleSelected(e.id) end
		box.Activated:Connect(toggleSelected)
		V.TouchPad(box, toggleSelected, 12, 12)
	elseif e.isCopied then
		-- A copied animation has no favourites or menu; it can be removed from the list right here.
		local drop = V.Make("TextButton", {
			Name = "CardRemove", Text = "", AutoButtonColor = false, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0),
			BackgroundColor3 = V.T.overlay or V.T.panel, BackgroundTransparency = .15, Position = UDim2.new(1, -10, 0, 10),
			Size = UDim2.fromOffset(button, button), ZIndex = 3
			}, card)
		V.Round(drop, math.floor(button / 2))
		local dropIcon = V.Icon(drop, "remove", compact and 20 or 17, V.T.dim)
		dropIcon.AnchorPoint = Vector2.new(.5, .5)
		dropIcon.Position = UDim2.fromScale(.5, .5)
		local function removeCopied() V.RemoveCopied(e.id) end
		drop.Activated:Connect(removeCopied)
		V.TouchPad(drop, removeCopied, 12, 12)
		V.Tooltip(drop, function() return V.Txt("Remove") end)
	else
		-- Top right: the favourite star (filled when it is a favourite) and, for emotes, the "•••" menu.
		local star = V.Make("TextButton", {
			Name = "FavoriteToggle", Text = "", AutoButtonColor = false, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0),
			BackgroundColor3 = V.T.overlay or V.T.panel, BackgroundTransparency = favorite and 0 or .35,
			Position = UDim2.new(1, e.isPack and -10 or -(10 + button + 6), 0, 10), Size = UDim2.fromOffset(button, button), ZIndex = 3
			}, card)
		V.Round(star, math.floor(button / 2))
		local glyph = V.Icon(star, favorite and "favoriteOn" or "favorite", compact and 22 or 18, favorite and V.T.accent or V.T.dim)
		glyph.AnchorPoint = Vector2.new(.5, .5)
		glyph.Position = UDim2.fromScale(.5, .5)
		glyph.ZIndex = 4
		local function toggleFavorite()
			if e.isPack then V.TogglePackFavorite(e) else
				V.ToggleFavorite(e.id)
				V.RefreshCards()
			end
		end
		star.Activated:Connect(toggleFavorite)
		V.TouchPad(star, toggleFavorite, 12, 12)
		V.Tooltip(star, function() return favorite and V.Txt("Unfavorite") or V.Txt("Favorite") end)
		if not e.isPack then
			local more = V.Make("TextButton", {
				Name = "CardMore", Text = "•••", Font = Enum.Font.GothamBold,
				TextSize = compact and 17 or 15, TextColor3 = V.T.text, AutoButtonColor = false, BackgroundColor3 = V.T.overlay or V.T.panel,
				BackgroundTransparency = .15, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -10, 0, 10), Size = UDim2.fromOffset(button, button), ZIndex = 3
				}, card)
			V.Round(more, math.floor(button / 2))
			local function openMore()
				if compact then V.ShowEmoteSheet(e) else V.ShowCardActions(e) end
			end
			more.Activated:Connect(openMore)
			V.TouchPad(more, openMore, 12, 12)
			V.Tooltip(more, function() return V.Txt("More actions") end)
		end
	end

	-- Key (desktop) or quick access (phone) shown as a small keycap beside the name column's bottom edge.
	local touch = V.UsesTouchShortcuts()
	local bind = not e.isPack and not touch and V.Keybinds[tostring(e.id)]
	local quick = not e.isPack and touch and V.MobileQuick[tostring(e.id)] ~= nil
	local badgeText = bind and bind.key and V.KeyLabel(bind.key) or (quick and "★" or nil)
	if badgeText then
		local keycap = V.Make("TextLabel", {
			Name = "KeyBadge", Text = badgeText, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = V.T.text,
			BackgroundColor3 = V.T.raised, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, textX, 1, -10), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(18, 18), ZIndex = 2
			}, card)
		V.Make("UIPadding", {PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5)}, keycap)
		V.Round(keycap, 5)
	end

	V.PolishCard(card, art, image, border, active)
end
-- Phone emote sheet: the player's own avatar previews the emote above its name, description and actions.
-- The preview world is borrowed from the (hidden) side panel and handed back when the sheet closes.
V.productInfo = {}
function V.ReturnPreviewWorld()
	local p = V.Preview
	local borrowed = p.borrowedBy
	if not borrowed then return end
	p.borrowedBy = nil
	p.onChange = nil
	V.StopPreview()
	if V.previewViewport and V.previewViewport.Parent then
		if p.world then p.world.Parent = V.previewViewport end
		if p.camera then p.camera.Parent = V.previewViewport end
		V.previewViewport.CurrentCamera = p.camera
	end
	V.PreviewCamera()
end
V.productPending = {}
function V.EmoteDescription(id, done)
	local cached = V.productInfo[id]
	if cached ~= nil then done(cached) return end
	local waiting = V.productPending[id]
	if waiting then waiting[#waiting + 1] = done return end
	V.productPending[id] = {done}
	task.spawn(function()
		local ok, info = pcall(function()
			return game:GetService("MarketplaceService"):GetProductInfo(tonumber(id), Enum.InfoType.Asset)
		end)
		local text = ok and type(info) == "table" and type(info.Description) == "string" and info.Description or false
		V.productInfo[id] = text
		local list = V.productPending[id] or {}
		V.productPending[id] = nil
		for _, callback in ipairs(list) do pcall(callback, text) end
	end)
end
local SHEET = {width = 640, height = 380, pad = 16, viewport = 186, buttons = 40}
function V.ShowEmoteSheet(e)
	if V.modal then V.modal:Destroy() end
	V.ReturnPreviewWorld()
	local p = V.Preview
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
	local fit = math.min(1, (viewport.X - 24) / SHEET.width, (viewport.Y - 20) / SHEET.height) * V.PopupScale()
	local shade = V.Make("TextButton", {
		Name = "EmoteSheet", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(),
		BackgroundTransparency = .4, BorderSizePixel = 0, ZIndex = 20
		}, V.gui)
	local panel = V.Make("Frame", {
		Name = "Panel", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5), ClipsDescendants = true,
		Size = UDim2.fromOffset(SHEET.width, SHEET.height), BackgroundColor3 = V.T.bg, BorderSizePixel = 0, ZIndex = 21,
		Active = true -- taps on the sheet itself must not reach the shade, which closes it
		}, shade)
	V.Round(panel, 18)
	V.Stroke(panel, V.T.modalStroke)
	V.Make("UIScale", {Scale = fit}, panel)
	local closed = false
	local function close()
		if closed then return end
		closed = true
		V.ReturnPreviewWorld()
		if V.modal == shade then V.modal = nil end
		shade:Destroy()
	end
	shade.Activated:Connect(close)
	V.modal = shade

	local pad, inner = SHEET.pad, SHEET.width - SHEET.pad * 2
	local view = V.Make("ViewportFrame", {
		Name = "SheetViewport", Position = UDim2.fromOffset(pad, pad), Size = UDim2.fromOffset(inner, SHEET.viewport),
		BackgroundColor3 = V.T.art, BorderSizePixel = 0, Ambient = Color3.fromRGB(190, 190, 190),
		LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-1, -1, -1)
		}, panel)
	V.Round(view, 14)
	local status = V.Label(view, "", 12, true)
	status.Name = "PreviewStatus"
	status.TextXAlignment = Enum.TextXAlignment.Center
	status.Size = UDim2.new(1, 0, 0, 24)
	status.Position = UDim2.new(0, 0, 1, -30)
	local closeButton = V.Action(panel, "close", close, 32)
	closeButton.Name = "CloseSheet"
	closeButton.Position = UDim2.new(1, -pad - 38, 0, pad + 6)

	local title = V.Label(panel, e.name, 20)
	title.Name = "SheetTitle"
	title.Font = Enum.Font.GothamBold
	title.Position = UDim2.fromOffset(pad + 2, pad + SHEET.viewport + 10)
	title.Size = UDim2.new(1, -pad * 2, 0, 28)
	local description = V.Label(panel, V.L.loading, 13, true)
	description.Name = "SheetDescription"
	description.TextWrapped = true
	description.TextYAlignment = Enum.TextYAlignment.Top
	description.Position = UDim2.fromOffset(pad + 2, pad + SHEET.viewport + 42)
	description.Size = UDim2.new(1, -pad * 2, 0, 52)
	V.EmoteDescription(e.id, function(text)
		if description.Parent then
			description.Text = text and text ~= "" and text or (text == "" and V.Txt("No description available.") or V.Txt("Details are currently unavailable."))
		end
	end)

	local row = V.Make("Frame", {
		Name = "SheetActions", BackgroundTransparency = 1, Position = UDim2.new(0, pad, 1, -pad - SHEET.buttons),
		Size = UDim2.new(1, -pad * 2, 0, SHEET.buttons)
		}, panel)
	V.Make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder
		}, row)
	local buttons = {}
	local function action(order, name, callback)
		local b = V.Button(row, "", callback, 100)
		b.Name = name
		b.LayoutOrder = order
		b.Size = UDim2.new(1 / 5, -7, 1, 0)
		b.TextSize = 13
		b.TextTruncate = Enum.TextTruncate.AtEnd
		V.Round(b, SHEET.buttons / 2)
		buttons[name] = b
		return b
	end
	local function refresh()
		local active = V.state.current and V.state.current.id == e.id
		buttons.SheetPlay.Text = active and V.L.stop or V.L.play
		buttons.SheetFavorite.Text = V.IsFavorite(e.id) and V.Txt("Unfavorite") or V.Txt("Favorite")
		local quick = V.MobileQuick[tostring(e.id)] ~= nil
		buttons.SheetQuick.Text = V.Txt("Quick access") .. (quick and "  −" or "  +")
	end
	local play = action(1, "SheetPlay", function()
		close()
		V.PlayFromCard(e.id)
	end)
	play.BackgroundColor3 = V.T.accent
	play.TextColor3 = V.T.onAccent
	action(2, "SheetFavorite", function()
		V.ToggleFavorite(e.id)
		V.RefreshCards()
		refresh()
	end)
	action(3, "SheetQuick", function()
		V.BindKey(e.id, e.name)
		refresh()
	end)
	action(4, "SheetPlaylist", function()
		close()
		V.AddToPlaylist(e)
	end).Text = V.Txt("Add to playlist")
	action(5, "SheetCopyId", function() V.CopyText(tostring(e.id)) end).Text = V.Txt("Copy ID")
	refresh()
	for _, obj in ipairs(panel:GetDescendants()) do if obj:IsA("GuiObject") then obj.ZIndex = 22 end end

	-- Borrow the preview world and play the emote on the player's avatar.
	if p.world and p.camera then
		p.borrowedBy = shade
		p.world.Parent = view
		p.camera.Parent = view
		view.CurrentCamera = p.camera
		V.PreviewEmote(e.id, e.name)
		V.PreviewCamera()
		status.Text = p.animator and (p.loading and V.L.loading or "") or V.PreviewText().unavailable
		p.onChange = function()
			if closed or not status.Parent then return end
			status.Text = p.loading and V.L.loading or (p.track and "" or V.PreviewText().failed)
		end
	else
		status.Text = V.PreviewText().unavailable
	end
end
function V.ShowPageCount(count, perPage, unit)
	perPage = perPage or CARDS_PER_PAGE
	local pages = math.max(1, math.ceil(count / perPage))
	V.state.page = math.clamp(V.state.page, 1, pages)
	V.pageLabel.Text = V.compact and (V.state.page .. " / " .. pages)
		or V.Txt("Page ") .. V.state.page .. " / " .. pages .. "    ·    " .. count .. (unit or V.Txt(" results"))
	local nav = pages > 1
	if V.prevButton then V.prevButton.Visible = nav end
	if V.nextButton then V.nextButton.Visible = nav end
end
function V.RefreshCards()
	if not V.content or (V.state.tab ~= "emotes" and V.state.tab ~= "animations" and V.state.tab ~= "playlists") then return end
	local isList = V.state.tab == "playlists" and not V.GetSelectedPlaylist()
	if isList then
		local lists = V.FilteredPlaylists()
		V.ShowPlaylistPage(#lists)
		local key = V.PlaylistKey(lists)
		V.UpdateBrowseChrome()
		-- The tab switch reloads the list once: skip the second rebuild (and its thumbnails) when nothing changed.
		if V.playlistKey == key and V.playlistContent == V.content then return end
		V.playlistKey, V.playlistContent = key, V.content
		V.Clear(V.content)
		V.ContentLayout(false)
		V.RenderPlaylists(lists)
		return
	end
	V.playlistKey = nil
	V.Clear(V.content)
	V.UpdateBrowseChrome()
	V.ContentLayout(true)
	local list = V.Filtered()
	V.ShowPageCount(#list)
	if #list == 0 then
		V.ContentLayout(false)
		local empty = V.Row(V.content, 180)
		empty.BackgroundTransparency = 1
		local icon = V.Icon(empty, "search", 36)
		icon.Position = UDim2.new(.5, -18, 0, 32)
		local text = V.Label(empty, V.state.loadingCatalog and V.L.loading or V.L.noResult, 16)
		text.TextXAlignment = Enum.TextXAlignment.Center
		text.Position = UDim2.fromOffset(0, 86)
		local selected = V.state.tab == "playlists" and V.GetSelectedPlaylist()
		local hint = V.Label(empty, (selected and #(selected.emotes or {}) == 0)
				and V.Txt("Use the emote card menu to add it to this playlist.")
				or V.Txt("Try another search or category."), 12, true)
		hint.TextXAlignment = Enum.TextXAlignment.Center
		hint.Position = UDim2.fromOffset(0, 118)
	end
	V.shownCards = {} -- what V.RefreshCatalogView compares with
	for index = (V.state.page - 1) * CARDS_PER_PAGE + 1, math.min(#list, V.state.page * CARDS_PER_PAGE) do
		V.shownCards[#V.shownCards + 1] = tostring(list[index].id) .. list[index].name
		V.BuildCard(list[index], index)
	end
	for key, b in pairs(V.filters or {}) do
		b.BackgroundColor3 = key == V.state.filter and V.T.raised or V.T.bg
		b.TextColor3 = key == V.state.filter and V.T.text or V.T.dim
		local icon = b:FindFirstChild("Icon")
		if icon and icon:IsA("ImageLabel") then icon.ImageColor3 = b.TextColor3 end
	end
end
function V.GetSelectedPlaylist()
	if not V.state.playlistId then return nil end
	for _, list in ipairs(V.Playlists) do if tostring(list.id) == V.state.playlistId then return list end end
	return nil
end
function V.ResetBrowseSearch()
	V.updatingView = true
	V.state.query = ""
	V.state.page = 1
	V.search.Text = ""
	V.content.CanvasPosition = Vector2.zero
	V.updatingView = false
end
function V.RefreshCopyAction()
	if not V.copyAction or not V.copyAction.Parent then return end
	local enabled = V.Settings.copyEmoteEnabled == true
	V.copyAction.BackgroundColor3 = enabled and Color3.fromRGB(27, 85, 55) or V.T.raised
	local copyIcon = V.copyAction:FindFirstChild("Icon")
	if copyIcon then copyIcon.ImageColor3 = enabled and Color3.fromRGB(245, 245, 245) or V.T.text end
	V.copyActionLabel.TextColor3 = enabled and Color3.fromRGB(245, 245, 245) or V.T.text
	V.copyAction:SetAttribute("Enabled", enabled)
	V.copyActionLabel.Text = V.L.copyEmote
end
function V.LayoutCopyAction(open, instant)
	if not V.copyAction then return end
	local visible = V.state.tab == "emotes"
	V.copyAction.Visible = visible
	local textWidth = game:GetService("TextService"):GetTextSize(V.L.copyEmote, 11, Enum.Font.Gotham, Vector2.new(300, 40)).X
	local width = visible and open and math.clamp(math.ceil(textWidth) + 56, 136, 220) or 40
	V.Motion.To(V.copyAction, {
		Size = UDim2.fromOffset(width, 40)
		}, V.Motion.tokens.press, "out", "expand", nil, instant or V.Motion.Reduced())
	V.Motion.To(V.copyActionLabel, {TextTransparency = visible and open and 0 or 1}, V.Motion.tokens.press, "out", "expand", nil, instant)
	local action = V.ActionWidth()
	V.copyAction.Position = UDim2.new(1, -(action + 12), 0, 0)
	-- On the animations tab the room to the right of the search belongs to the "copy animations" box.
	local reserve = (V.state.tab == "animations" and V.animCopyBar) and (V.animCopyBar.Size.X.Offset + 18)
		or (visible and (action + 24 + width) or (action + 12))
	V.Motion.To(V.search, {
		Size = UDim2.new(1, -reserve, 0, 40)
		}, V.Motion.tokens.press, "out", "copyLayout", nil, instant or V.Motion.Reduced())
end
function V.FilteredPlaylists()
	local lists = {}
	for _, list in ipairs(V.Playlists) do
		if V.state.query == "" or tostring(list.name):lower():find(V.state.query, 1, true) then lists[#lists + 1] = list end
	end
	if V.state.sort == "az" then table.sort(lists, function(a, b) return tostring(a.name):lower() < tostring(b.name):lower() end) end
	return lists
end
function V.ShowPlaylistPage(total)
	if total == 0 then
		V.pageLabel.Text = "0 " .. V.Txt("playlists")
		if V.prevButton then V.prevButton.Visible = false end
		if V.nextButton then V.nextButton.Visible = false end
		return
	end
	V.ShowPageCount(total, PLAYLISTS_PER_PAGE, " " .. V.Txt("playlists"))
end
-- Identifies what the playlist page shows; the page is only rebuilt when this changes.
function V.PlaylistKey(lists)
	local parts = {tostring(V.state.page), tostring(V.state.query), tostring(V.state.sort or ""), tostring(#lists)}
	local first = (V.state.page - 1) * PLAYLISTS_PER_PAGE + 1
	for index = first, math.min(#lists, first + PLAYLISTS_PER_PAGE - 1) do
		local list = lists[index]
		local emotes = list.emotes or {}
		parts[#parts + 1] = tostring(list.id) .. "|" .. tostring(list.name) .. "|" .. tostring(list.creator) .. "|" .. tostring(list.creatorId)
			.. "|" .. tostring(#emotes) .. "|" .. tostring(emotes[1]) .. "|" .. tostring(table.find(V.FavoritePlaylists or {}, tostring(list.id)) ~= nil)
	end
	return table.concat(parts, ";")
end
function V.RenderPlaylists(lists)
	lists = lists or V.FilteredPlaylists()
	V.ShowPlaylistPage(#lists)
	if #lists == 0 then
		V.Section(V.content, V.state.query ~= "" and V.L.noResult or V.Txt("No playlists yet. Create your first playlist."))
	end
	local first = (V.state.page - 1) * PLAYLISTS_PER_PAGE + 1
	-- One page at a time: 100+ rows and their cover thumbnails at once froze weaker devices on this tab.
	for index = first, math.min(#lists, first + PLAYLISTS_PER_PAGE - 1) do
		local list = lists[index]
		local row = V.Row(V.content, 76)
		row.Name = "Playlist_" .. tostring(list.id)
		row.LayoutOrder = index - first + 1
		V.Stroke(row)
		local open = V.Button(row, "", function() V.OpenPlaylist(list) end)
		open.Name = "OpenPlaylist"
		open.Size = UDim2.new(1, -156, 1, 0)
		open.BackgroundTransparency = 1
		local art = V.Make("Frame", {
			BackgroundColor3 = V.T.raised, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 12),
			Size = UDim2.fromOffset(52, 52)
			}, open)
		V.Round(art, 10)
		local first = tonumber((list.emotes or {})[1])
		if first then
			V.Make("ImageLabel", {
				Name = "Cover", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
				Image = "rbxthumb://type=Asset&id=" .. first .. "&w=150&h=150"
				}, art)
		else
			local icon = V.Shape(art, "list", 24, V.T.dim)
			icon.Position = UDim2.fromOffset(14, 14)
		end
		local title = V.Label(open, list.name, 14)
		title.Position = UDim2.fromOffset(78, 12)
		title.Size = UDim2.new(1, -108, 0, 24)
		local sub = V.Label(open, string.format(V.Txt("%d emotes"), #(list.emotes or {})) .. " · " .. tostring(list.creator or ""), 11, true)
		sub.Position = UDim2.fromOffset(78, 39)
		sub.Size = UDim2.new(1, -108, 0, 20)
		local chevron = V.Shape(open, "next", 16, V.T.dim)
		chevron.Position = UDim2.new(1, -20, .5, -8)
		local play = V.Action(row, "play", function() V.StartPlaylist(list.name, list.emotes or {}) end, 34)
		V.Right(play)
		if tonumber(list.creatorId) == player.UserId then
			local edit = V.Button(row, V.Txt("Edit"), function() V.EditPlaylist(list) end, 76)
			V.Right(edit, 60)
		else
			local favorite = table.find(V.FavoritePlaylists or {}, tostring(list.id)) ~= nil
			local fav = V.Button(row, "", function()
				local data = V.Call("POST", "/emote/playlist/favorite", {playlistId = list.id, action = favorite and "remove" or "add"})
				if data and data.ok then
					V.LoadPlaylists()
					V.RefreshCards()
				else V.Notify(V.L.netFail, "") end
				end, 34)
			fav.Size = UDim2.fromOffset(34, 34)
			V.Right(fav, 60)
			local icon = V.Icon(fav, favorite and "favoriteOn" or "favorite", 18)
			icon.Position = UDim2.fromOffset(8, 8)
		end
	end
end
function V.RefreshFriendFilters()
	if not V.friendFilters then return end
	local labels = {incoming = V.L.requests, friends = V.L.friendsTitle, outgoing = V.L.pending, serverPlayers = V.L.inServer}
	for key, b in pairs(V.friendFilters) do
		local selected = (V.state.friendFilter or "friends") == key
		b.Text = labels[key] .. " · " .. #(V.Friends[key] or {})
		b.Size = UDim2.fromOffset(math.ceil(game:GetService("TextService"):GetTextSize(b.Text, 11, Enum.Font.Gotham, Vector2.new(400, 34)).X) + 44, 34)
		b.BackgroundColor3 = selected and V.T.raised or V.T.bg
		b.TextColor3 = selected and V.T.text or V.T.dim
		local icon = b:FindFirstChild("Icon")
		if icon and icon:IsA("ImageLabel") then icon.ImageColor3 = b.TextColor3 end
		if icon and icon:IsA("Frame") then
			for _, line in ipairs(icon:GetChildren()) do if line:IsA("Frame") then line.BackgroundColor3 = b.TextColor3 end end
		end
	end
end
-- ===============================================================
-- MENU BUILD
-- ===============================================================
-- V.BuildUI (further below) builds the menu in layers, in this order:
--   V.BuildWindow        window, sidebar, search, filters, content, playback bar, open button
--   V.BuildMotionLayout  animated navigation highlight, content surface, progress bar
--   V.BuildCloudStatus   usage card and Vexro Cloud status in the sidebar
--   V.BuildPreviewPanel  character preview next to the window
--   V.ApplyGlassTheme    transparency for the Dark Glass theme
--   V.BuildChatLauncher  Vexro Chat launcher under the preview
--   V.BuildExtras / V.BuildMobileQuickUI
-- V.UpdateScale lays out whatever of this exists, so it can run at any point of the build.

-- Before the preview panel exists: only fit the window itself on screen.
local function fitWindowOnly(viewport)
	local L, size = V.Layout, V.window.Size
	local zoom = V.windowZoom and V.windowZoom.Value or 1
	V.scale.Scale = math.clamp(math.min((viewport.X - L.screenMarginX) / size.X.Offset,
		(viewport.Y - L.screenMarginY) / size.Y.Offset, 1), .25, 1) * zoom
end

-- Desktop layout: the window plus the preview panel to its right, scaled together and kept on screen.
-- Phones and small windows use the compact layout instead (V.UpdateCompactScale).
-- The character preview sits next to the window unless the player hid it with the eye button (remembered).
function V.SidePanelsShown() return V.Settings.showPreview ~= false end
function V.SetSidePanels(on)
	V.Settings.showPreview = on == true
	V.SaveData()
	V.UpdateScale()
	V.RefreshPreviewToggle()
end
function V.RefreshPreviewToggle()
	local toggle = V.topBar and V.topBar:FindFirstChild("PreviewToggle")
	if not toggle then return end
	local on = V.SidePanelsShown()
	toggle.BackgroundTransparency = on and 0 or 1
	toggle.BackgroundColor3 = V.T.selection
	toggle.Icon.ImageColor3 = on and V.T.text or V.T.dim
end
local function fitWithPreview(viewport)
	if V.UpdateCompactScale(viewport) then return end
	local L = V.Layout
	local shown = V.SidePanelsShown()
	local side = shown and (L.panelGap + L.sideWidth) or 0
	local bar = V.DownloadBarSpace()
	-- Stay below Roblox's own top bar (menu, chat buttons) on small screens too.
	local ok, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
	local topInset = ok and inset and inset.Y or 0
	local fit = math.clamp(math.min((viewport.X - L.screenMarginX) / (L.windowWidth + side + bar),
		(viewport.Y - L.screenMarginY - topInset) / L.windowHeight,
		math.clamp(tonumber(V.uiScale) or 1, .45, 1.15)), .2, 1.15) * V.windowZoom.Value
	V.scale.Scale = fit
	V.previewScale.Scale = fit
	local half = L.windowWidth * fit * .5
	local center = V.window.Position.X.Scale * viewport.X + V.window.Position.X.Offset
	local right = math.max(12 + half, viewport.X - 12 - half - side * fit)
	if not V.TouchUi() then center = math.clamp(center, math.min(12 + half + bar * fit, right), right) end
	local halfHeight = L.windowHeight * fit * .5
	local centerY = V.window.Position.Y.Scale * viewport.Y + V.window.Position.Y.Offset
	-- 40 px at the bottom: in windowed mode Roblox draws its own title bar inside the viewport.
	if not V.TouchUi() then
		centerY = math.clamp(centerY, topInset + 8 + halfHeight, math.max(topInset + 8 + halfHeight, viewport.Y - 40 - halfHeight))
	end
	V.window.Position = UDim2.fromOffset(center, centerY)
	V.previewPanel.Position = UDim2.fromOffset(center + half + L.panelGap * fit, centerY - halfHeight)
	V.previewPanel.Visible = V.window.Visible and shown
end

-- The chat launcher sits under the preview panel; hidden in the compact layout.
local function placeChatLauncher()
	V.ClampOpenMenu()
	local fit = V.scale.Scale
	V.chatScale.Scale = fit
	V.chatPanel.Position = V.previewPanel.Position + UDim2.fromOffset(0, (V.Layout.previewHeight + V.Layout.panelGap) * fit)
	-- Vexro Chat is opened from Settings now; the floating launcher stays out of the way.
	V.chatPanel.Visible = false
end

-- A thin upright bar to the left of the menu while emotes and animations are being downloaded. It slides out from the
-- menu, shows the share of the parts that have arrived, and leaves again when everything is in.
local BAR_WIDTH, BAR_GAP = 44, 12
function V.DownloadStarted(total)
	V.download = {done = 0, total = total}
	if V.previewPanel and V.window and V.window.Parent then V.BuildDownloadBar() end
end
function V.DownloadStep()
	local d = V.download
	if not d or d.done >= d.total then return end
	d.done += 1
	local bar = V.downloadBar
	if bar then V.Motion.To(bar.fill, {Size = UDim2.fromScale(1, d.done / d.total)}, .4) end
	if d.done < d.total then return end
	task.delay(.8, function() -- long enough to read 100 %
		V.download = nil
		bar = V.downloadBar
		if not V.Alive() or not bar then return end
		V.Motion.To(bar.presence, {Value = 0}, .45, "inout", nil, function()
			if V.downloadBar == bar then V.downloadBar = nil end
			bar.frame:Destroy()
		end)
	end)
end
function V.BuildDownloadBar(instant)
	local d = V.download
	local bar = {}
	V.downloadBar = bar
	bar.frame = V.Make("Frame", {
		Name = "DownloadBar", AnchorPoint = Vector2.new(1, .5), BackgroundColor3 = V.T.bg, BorderSizePixel = 0, Visible = false
		}, V.gui)
	V.Round(bar.frame, 14)
	bar.stroke = V.Stroke(bar.frame)
	bar.scale = V.Make("UIScale", {}, bar.frame)
	bar.presence = V.Make("NumberValue", {Name = "Presence", Value = instant and 1 or 0}, bar.frame)
	bar.percent = V.Label(bar.frame, "", 12)
	bar.percent.Name = "Percent"
	bar.percent.Font = Enum.Font.GothamBold
	bar.percent.TextXAlignment = Enum.TextXAlignment.Center
	bar.percent.TextTruncate = Enum.TextTruncate.None
	bar.percent.Position = UDim2.fromOffset(0, 10)
	bar.percent.Size = UDim2.new(1, 0, 0, 18)
	bar.rail = V.Make("Frame", {
		Name = "Rail", Position = UDim2.fromOffset(10, 36), Size = UDim2.new(0, 5, 1, -50),
		BackgroundColor3 = V.T.progress or V.T.raised, BorderSizePixel = 0
		}, bar.frame)
	V.Round(bar.rail, 3)
	bar.fill = V.Make("Frame", {
		Name = "Fill", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, d.done / d.total),
		BackgroundColor3 = V.T.accent, BorderSizePixel = 0
		}, bar.rail)
	V.Round(bar.fill, 3)
	-- Reads from the bottom up, next to the rail.
	bar.text = V.Label(bar.frame, V.Txt("Downloading emotes and animations"), 12, true)
	bar.text.Name = "Caption"
	bar.text.TextXAlignment = Enum.TextXAlignment.Center
	bar.text.AnchorPoint = Vector2.new(.5, .5)
	bar.text.Position = UDim2.new(0, 28, .5, 11)
	bar.text.Rotation = -90
	if not instant then V.Motion.To(bar.presence, {Value = 1}, .35) end
	V.PlaceDownloadBar()
end
-- Room the bar needs to the left of the window (before scaling); shrinks to nothing as the bar leaves.
function V.DownloadBarSpace()
	return V.downloadBar and V.downloadBar.presence.Value * (BAR_WIDTH + BAR_GAP) or 0
end
-- Called from V.UpdateScale.
function V.PlaceDownloadBar()
	local bar = V.downloadBar
	if not bar or not bar.frame.Parent then return end
	local fit, size, position = V.scale.Scale, V.window.Size, V.window.Position
	local viewport = V.gui.AbsoluteSize
	local presence = bar.presence.Value
	local height = V.compact and 340 or 440
	bar.frame.Size = UDim2.fromOffset(BAR_WIDTH, height)
	bar.text.Size = UDim2.fromOffset(height - 60, 18)
	bar.scale.Scale = fit
	local left = position.X.Scale * viewport.X + position.X.Offset - size.X.Offset * fit / 2
	bar.frame.Position = UDim2.fromOffset(left - (BAR_GAP - (1 - presence) * 20) * fit, position.Y.Scale * viewport.Y + position.Y.Offset)
	bar.percent.Text = math.floor(bar.fill.Size.Y.Scale * 100 + .5) .. "%"
	local function fade(base) return 1 - (1 - base) * presence end
	bar.frame.BackgroundTransparency = fade(V.Settings.theme == "DarkGlass" and .2 or 0)
	bar.stroke.Transparency = fade(.2)
	for _, part in ipairs({bar.rail, bar.fill}) do part.BackgroundTransparency = fade(0) end
	for _, label in ipairs({bar.percent, bar.text}) do label.TextTransparency = fade(0) end
	bar.frame.Visible = V.window.Visible and presence > 0
end

-- Runs every frame and after any layout change.
function V.UpdateScale()
	if not (V.window and V.scale) then return end
	local hasPreview = V.previewPanel ~= nil and V.previewScale ~= nil
	local cam = workspace.CurrentCamera
	if cam then
		if hasPreview then fitWithPreview(cam.ViewportSize) else fitWindowOnly(cam.ViewportSize) end
	end
	if hasPreview and V.chatPanel and V.chatScale then placeChatLauncher() end
	V.PlaceDownloadBar()
	if V.mobileQuickRail and V.mobileQuickRail.Parent then V.LayoutMobileQuick() end
end

-- Layer 1: the window and everything in it.
function V.BuildWindow()
	if V.gui then V.gui:Destroy() end
	V.Settings.theme = V.ResolveThemeName(V.Settings.theme)
	V.T = table.clone(V.Themes[V.Settings.theme])
	V.gui = V.Make("ScreenGui", {
		Name = "VexroEmotes", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		}, playerGui)
	-- Draw UI directly so low graphics quality cannot downsample a group texture.
	V.window = V.Make("Frame", {
		ClipsDescendants = true, Name = "Window", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
		Size = UDim2.fromOffset(V.Layout.windowWidth, V.Layout.windowHeight), BackgroundColor3 = V.T.bg, BorderSizePixel = 0
		}, V.gui)
	V.Round(V.window, 18)
	V.Stroke(V.window)
	V.scale = V.Make("UIScale", {}, V.window)
	V.BuildBackground()
	V.UpdateScale()
	V.BuildSidebar()
	local drag = V.BuildHeader()
	V.BuildSearchRow()
	V.BuildFilterBars()
	V.BuildContentArea()
	V.BuildPlaybackBar()
	V.BuildOpenButton()
	V.AttachWindowDrag(drag)
	V.SelectTab(V.state.tab)
	V.RefreshHUD()
end

-- Left rail: brand mark and the destinations (icon above name), settings at the bottom.
-- Top strip (V.topBar): the window controls on the right; the search row sits to their left.
local NAV_TABS = {
	{"home", "Home", "home"}, {"emotes", "Emotes", "emote"}, {"animations", "Animations", "animations"},
	{"playlists", "Playlists", "list"}, {"friends", "Friends", "friends"},
}
function V.RailWidth() return V.compact and 68 or 96 end
function V.TopBarHeight() return V.compact and 56 or 72 end
-- A thin light edge along the top of a raised surface.
function V.Sheen(obj)
	local stroke = V.Make("UIStroke", {
		Name = "Sheen", Color = V.T.text, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		}, obj)
	V.Make("UIGradient", {
		Rotation = 90, Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, .82), NumberSequenceKeypoint.new(.45, .95), NumberSequenceKeypoint.new(1, .97)
		})
		}, stroke)
	return stroke
end
-- Recolours a tab's icon (image or drawn shape) and its name.
function V.TintTab(b, selected)
	local color = selected and V.T.text or V.T.text:Lerp(V.T.bg, .36)
	b.TextColor3 = color
	local caption = b:FindFirstChild("Caption")
	if caption then caption.TextColor3 = color end
	local icon = b:FindFirstChild("Icon")
	if not icon then return end
	if icon:IsA("ImageLabel") then icon.ImageColor3 = color return end
	for _, part in ipairs(icon:GetDescendants()) do
		if part:IsA("Frame") and part.BackgroundTransparency < 1 then part.BackgroundColor3 = color end
		if part:IsA("UIStroke") then part.Color = color end
	end
end
function V.BuildSidebar()
	local rail = V.Make("Frame", {
		Name = "Rail", Size = UDim2.new(0, 96, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true,
		ZIndex = 2
		}, V.window)
	V.rail = rail
	-- Wider than the rail, so only the left corners show round.
	local fill = V.Make("Frame", {
		Name = "RailFill", Size = UDim2.new(1, 18, 1, 0), BackgroundColor3 = V.T.dock, BorderSizePixel = 0, ZIndex = 1
		}, rail)
	V.Round(fill, 18)
	V.Make("Frame", {
		Name = "RailRule", Position = UDim2.new(1, -1, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = V.T.rule,
		BorderSizePixel = 0, ZIndex = 2
		}, rail)
	local logo = V.Make("Frame", {
		Name = "BrandLogo", Position = UDim2.fromOffset(31, 18), Size = UDim2.fromOffset(34, 34),
		BackgroundColor3 = V.T.accent, BorderSizePixel = 0, ZIndex = 2
		}, rail)
	V.Round(logo, 10)
	local mark = V.Icon(logo, "emote", 22, V.T.onAccent)
	mark.Position = UDim2.fromOffset(6, 6)
	mark.ZIndex = 3
	local bar = V.Make("Frame", {
		Name = "TopBar", Position = UDim2.fromOffset(96, 0), Size = UDim2.new(1, -96, 0, 72), BackgroundTransparency = 1,
		BorderSizePixel = 0, ZIndex = 3
		}, V.window)
	V.topBar = bar
	V.workspaceCaption = nil
	V.tabButtons = {}
	local function makeTab(id, text, iconName)
		local b = V.Button(rail, text, function() V.SelectTab(id) end, 80)
		b.Name = id
		b.ZIndex = 4
		b.BackgroundTransparency = 1
		-- The button keeps its text for the code that reads it; the name under the icon is the caption.
		b.TextTransparency = 1
		V.Round(b, 14)
		V.classicIcons = id ~= "home" or nil
		local icon = (iconName == "friends" or iconName == "list" or iconName == "animations" or iconName == "home")
			and V.Shape(b, iconName, 22, V.T.dim) or V.Icon(b, iconName, 22)
		V.classicIcons = nil
		icon.AnchorPoint = Vector2.new(.5, 0)
		icon.ZIndex = 5
		local caption = V.Label(b, text, 11, true)
		caption.Name = "Caption"
		caption.Font = Enum.Font.GothamMedium
		caption.TextXAlignment = Enum.TextXAlignment.Center
		caption.TextTruncate = Enum.TextTruncate.AtEnd
		caption.TextScaled = true
		caption.ZIndex = 5
		V.Make("UITextSizeConstraint", {MaxTextSize = 11, MinTextSize = 8}, caption)
		b:GetPropertyChangedSignal("Text"):Connect(function() caption.Text = b.Text end)
		V.tabButtons[id] = b
		return b
	end
	for _, entry in ipairs(NAV_TABS) do makeTab(entry[1], V.Txt(entry[2]), entry[3]) end
	makeTab("settings", V.Txt("Settings"), "settings")
	-- Round window controls, like the rest of the top strip.
	local previewToggle = V.Button(bar, "", function() V.SetSidePanels(not V.SidePanelsShown()) end, 36)
	previewToggle.Name = "PreviewToggle"
	previewToggle.Size = UDim2.fromOffset(36, 36)
	previewToggle.ZIndex = 3
	V.Round(previewToggle, 18)
	local eye = V.Icon(previewToggle, "130042382811233", 18, V.T.dim)
	eye.AnchorPoint = Vector2.new(.5, .5)
	eye.Position = UDim2.fromScale(.5, .5)
	-- Interface size, one click away on every screen ("Aa" reads as "text size" everywhere).
	local sizeButton = V.Button(bar, "Aa", function(b) V.ShowSizePopover(b) end, 36)
	sizeButton.Name = "SizeButton"
	sizeButton.Size = UDim2.fromOffset(36, 36)
	sizeButton.Font = Enum.Font.GothamBold
	sizeButton.TextSize = 14
	sizeButton.TextColor3 = V.T.text
	sizeButton.ZIndex = 3
	V.Round(sizeButton, 18)
	-- The @username stays available to the code that updates it, without taking space in the bar.
	V.stats = V.Label(bar, "@" .. player.Name, 11, true)
	V.stats.Name = "ProfileName"
	V.stats.Visible = false
end

-- Places the rail and the top strip for the current layout.
function V.LayoutTopBar()
	local bar, rail = V.topBar, V.rail
	if not (bar and bar.Parent and rail and V.tabButtons) then return end
	local compact, height, width = V.compact, V.TopBarHeight(), V.RailWidth()
	local windowHeight = V.window.Size.Y.Offset
	rail.Size = UDim2.new(0, width, 1, 0)
	bar.Position = UDim2.fromOffset(width, 0)
	bar.Size = UDim2.new(1, -width, 0, height)
	local logo = rail:FindFirstChild("BrandLogo")
	if logo then logo.Position = UDim2.fromOffset(math.floor((width - 34) / 2), compact and 10 or 18) end
	local itemWidth, itemHeight = width - 14, compact and 52 or 62
	local function place(b, y)
		b.Position = UDim2.fromOffset(7, y)
		b.Size = UDim2.fromOffset(itemWidth, itemHeight)
		local icon = b:FindFirstChild("Icon")
		if icon then icon.Position = UDim2.new(.5, 0, 0, compact and 7 or 11) end
		local caption = b:FindFirstChild("Caption")
		if caption then
			caption.Position = UDim2.new(0, 3, 1, compact and -20 or -23)
			caption.Size = UDim2.new(1, -6, 0, 14)
		end
	end
	local y = compact and 50 or 70
	for _, entry in ipairs(NAV_TABS) do
		local b = V.tabButtons[entry[1]]
		if b then
			place(b, y)
			y += itemHeight + (compact and 3 or 5)
		end
	end
	local settings = V.tabButtons.settings
	if settings then place(settings, windowHeight - itemHeight - (compact and 6 or 10)) end
	-- Right side, from the edge inwards: close, minimize, size, request, preview.
	local top = math.floor((height - 36) / 2)
	local function control(name, x)
		local item = bar:FindFirstChild(name)
		if item then item.Position = UDim2.new(1, -x, 0, top) end
		return item
	end
	control("CloseMenu", compact and 46 or 52)
	control("MinimizeMenu", compact and 84 or 94)
	control("SizeButton", compact and 122 or 136)
	control("RequestFeature", compact and 160 or 178)
	local previewToggle = control("PreviewToggle", 220)
	-- Phones have no room for the side panel; the emote sheet previews there.
	if previewToggle then previewToggle.Visible = not compact end
	V.RefreshPreviewToggle()
	-- The live users pill sits in the rail, above Settings.
	local usage = bar:FindFirstChild("ActiveUsage")
	if usage then
		usage.Position = UDim2.fromOffset(-width + math.floor((width - usage.Size.X.Offset) / 2), windowHeight - 62 - 10 - 40)
		usage.Visible = not compact
	end
	local drag = V.window:FindFirstChild("TitleBar")
	if drag then drag.Size = UDim2.new(1, 0, 0, height) end
	if V.heading then
		V.heading.Position = UDim2.fromOffset(width + (compact and 12 or 22), math.floor((height - 24) / 2))
		V.heading.Size = UDim2.new(0, 260, 0, 24)
	end
	local current = V.tabButtons[V.state.tab]
	if current and V.navSelection then
		-- A running tab tween would move the highlight back to the old layout's position.
		V.Motion.Stop(V.navSelection)
		V.navSelection.Position = current.Position
		V.navSelection.Size = current.Size
	end
end

-- Title bar (drag handle), the hidden heading the browse code still writes to, and minimize / close.
function V.BuildHeader()
	local drag = V.Make("Frame", {
		Name = "TitleBar", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 64), Active = true, ZIndex = 1
		}, V.window)
	V.heading = V.Label(V.window, "", 20)
	V.heading.Font = Enum.Font.GothamBold
	V.heading.Visible = false
	V.headingSub = V.Label(V.window, "", 12, true)
	V.headingSub.Visible = false
	-- Visible on every tab, in the top bar (live addition of 17 December, moved into the new layout).
	local idea = V.Button(V.topBar, "", function() V.OpenFeedback("request") end, 36)
	idea.Name = "RequestFeature"
	idea.ZIndex = 6
	idea.Size = UDim2.fromOffset(36, 36)
	local ideaIcon = V.Shape(idea, "bulb", 20, V.T.text)
	ideaIcon.AnchorPoint = Vector2.new(.5, .5)
	ideaIcon.Position = UDim2.fromScale(.5, .5)
	V.featureButton = idea
	V.Round(idea, 18)
	local hide = V.Action(V.topBar, "minus", function() V.SetWindowVisible(false) end, 36)
	hide.Name = "MinimizeMenu"
	hide.ZIndex = 6
	hide.Size = UDim2.fromOffset(36, 36)
	hide.BackgroundColor3 = V.T.raised
	V.Round(hide, 18)
	hide.Icon.Size = UDim2.fromOffset(20, 20)
	local close = V.Button(V.topBar, "", function() V.Confirm(V.Txt("Close Vexro?"), function() _genv().VexroEmotesCleanup() V.OpenFeedback("exit") end) end, 36)
	close.Name = "CloseMenu"
	close.ZIndex = 6
	close.Size = UDim2.fromOffset(36, 36)
	close.BackgroundColor3 = V.T.raised
	V.Round(close, 18)
	local ci = V.Shape(close, "close", 20, V.T.text)
	ci.Position = UDim2.fromOffset(8, 8)
	V.LayoutTopBar()
	return drag
end

-- Search box, the primary action button (random emote / add friend / new playlist) and the copy emote toggle.
function V.BuildSearchRow()
	V.searchRow = V.Make("Frame", {
		Name = "SearchRow", BackgroundTransparency = 1, Position = UDim2.fromOffset(208, 64),
		Size = UDim2.new(1, -232, 0, 44)
		}, V.window)
	V.search = V.Input(V.searchRow, V.L.search, 146)
	V.search.Size = UDim2.new(1, -146, 0, 40)
	V.search.BackgroundColor3 = V.T.input
	V.search.TextSize = 14
	V.Stroke(V.search)
	local searchCorner = V.search:FindFirstChildOfClass("UICorner")
	if searchCorner then searchCorner.CornerRadius = UDim.new(0, 13) end
	V.Sheen(V.search)
	-- On the home page the box is a shortcut into the emote list.
	V.search.Focused:Connect(function()
		if V.state.tab ~= "home" then return end
		V.SelectTab("emotes")
		task.defer(function() if V.search and V.search.Parent then V.search:CaptureFocus() end end)
	end)
	V.search.UIPadding.PaddingLeft = UDim.new(0, 38)
	V.AttachTrends()
	local searchIcon = V.Icon(V.search, "search", 26)
	searchIcon.Position = UDim2.fromOffset(-30, 7)
	V.submit = V.Button(V.searchRow, V.L.random, function()
		if V.state.tab == "friends" then
			local _, message = V.AddFriend(V.search.Text)
			V.Notify(message, "")
		elseif V.state.tab == "playlists" then
			local selected = V.GetSelectedPlaylist()
			if selected then V.StartPlaylist(selected.name, selected.emotes or {}) else V.NewPlaylist() end
		else V.PlayRandom() end
		end, 134)
	V.Right(V.submit, 0)
	V.submit.Size = UDim2.fromOffset(134, 40)
	V.submit.BackgroundColor3 = V.T.accent
	V.submit.TextColor3 = V.T.onAccent
	V.submit.Name = "BrowseAction"
	V.submit.TextSize = 11
	V.Make("UIPadding", {Name = "ActionPadding", PaddingLeft = UDim.new(0, 22)}, V.submit)
	V.randomIcon = V.Shape(V.submit, "dice", 18, V.T.onAccent)
	V.randomIcon.Name = "RandomDice"
	V.randomIcon.Position = UDim2.new(0, -13, .5, -9)
	V.copyAction = V.Button(V.searchRow, "", function()
		V.Settings.copyEmoteEnabled = not V.Settings.copyEmoteEnabled
		V.ApplyCopySetting()
		V.SaveData()
		end, 40)
	V.copyAction.Name = "CopyEmoteToggle"
	V.copyAction.AnchorPoint = Vector2.new(1, 0)
	V.copyAction.Position = UDim2.new(1, -146, 0, 0)
	V.copyAction.Size = UDim2.fromOffset(40, 40)
	V.copyAction.ClipsDescendants = true
	local copyIcon = V.Icon(V.copyAction, V.Assets.copyEmote, 40, Color3.fromRGB(245, 245, 245))
	copyIcon.Position = UDim2.fromOffset(0, 0)
	V.copyActionLabel = V.Label(V.copyAction, V.L.copyEmote, 11)
	V.copyActionLabel.Name = "ActionLabel"
	V.copyActionLabel.Position = UDim2.fromOffset(44, 0)
	V.copyActionLabel.Size = UDim2.new(1, -50, 1, 0)
	V.copyActionLabel.TextColor3 = Color3.fromRGB(245, 245, 245)
	V.copyActionLabel.TextTransparency = 1
	V.copyAction.MouseEnter:Connect(function() if V.Motion.PointerFine() then V.LayoutCopyAction(true) end end)
	V.copyAction.MouseLeave:Connect(function() V.LayoutCopyAction(false) end)
	V.RefreshCopyAction()
	-- Search runs once typing pauses (0.18 s), not on every letter: a search scans 50k+ names.
	V.searchToken = 0
	V.search:GetPropertyChangedSignal("Text"):Connect(function()
		if V.updatingView or not (V.state.tab == "emotes" or V.state.tab == "animations" or V.state.tab == "playlists") then return end
		V.searchToken += 1
		local token, box = V.searchToken, V.search
		task.delay(.18, function()
			if not V.Alive() or V.searchToken ~= token or V.search ~= box or V.updatingView then return end
			local query = box.Text:lower()
			if query == V.state.query then return end
			V.state.query = query
			V.state.page = 1
			V.RefreshCards()
		end)
	end)
	V.search.FocusLost:Connect(function(enter)
		if enter and V.state.tab == "friends" then
			task.spawn(function()
				local _, message = V.AddFriend(V.search.Text)
				V.Notify(message, "")
			end)
		end
	end)
end

-- Filter chips of the emote list, the friends filters and the playlist toolbar. They share one line.
function V.BuildFilterBars()
	V.filterBar = V.Make("ScrollingFrame", {
		Name = "Filters", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(208, 116),
		Size = UDim2.new(1, -232, 0, 48), AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(),
		ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X
		}, V.window)
	V.Make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8)
		}, V.filterBar)
	V.filters = {}
	for index, entry in ipairs({
		{"all", V.L.all, "emote", 81}, {"favorites", V.L.favorites, "favorite", 110}, {"recent", V.L.recent, "recent", 80},
		{"keys", V.L.keys, "key", 88}
	}) do
		local b = V.Button(V.filterBar, entry[2], function()
			V.state.filter = entry[1]
			V.state.page = 1
			V.content.CanvasPosition = Vector2.zero
			V.RefreshCards()
			end, entry[4])
		b.LayoutOrder = index
		b.TextXAlignment = Enum.TextXAlignment.Left
		local chipCorner = b:FindFirstChildOfClass("UICorner")
		if chipCorner then chipCorner.CornerRadius = UDim.new(0, 17) end -- pill chips
		V.Make("UIPadding", {PaddingLeft = UDim.new(0, 31)}, b)
		local icon = entry[3] == "list" and V.Shape(b, "list", 16, V.T.dim) or V.Icon(b, entry[3], 16)
		icon.Position = UDim2.fromOffset(-21, 9)
		V.filters[entry[1]] = b
	end
	V.playlistBar = V.Make("Frame", {
		Name = "PlaylistToolbar", BackgroundTransparency = 1, Position = UDim2.fromOffset(208, 116),
		Size = UDim2.new(1, -232, 0, 34), Visible = false
		}, V.window)
	V.friendFilterBar = V.Make("ScrollingFrame", {
		Name = "FriendFilters", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(208, 116),
		Size = UDim2.new(1, -232, 0, 48), AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = UDim2.new(),
		ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X, Visible = false
		}, V.window)
	V.Make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 5)
		}, V.friendFilterBar)
	V.friendFilters = {}
	for index, entry in ipairs({{"incoming", "check"}, {"friends", "friends"}, {"outgoing", "recent"}, {"serverPlayers", "emote"}}) do
		local key = entry[1]
		local b = V.Button(V.friendFilterBar, "", function()
			V.state.friendFilter = key
			V.content.CanvasPosition = Vector2.zero
			V.RenderFriends()
			end, 120)
		b.Name = "FriendFilter_" .. key
		b.LayoutOrder = index
		b.TextSize = 11
		b.TextXAlignment = Enum.TextXAlignment.Left
		V.Make("UIPadding", {PaddingLeft = UDim.new(0, 31)}, b)
		local icon = entry[2] == "friends" and V.Shape(b, "friends", 16, V.T.dim) or V.Icon(b, entry[2], 16, V.T.dim)
		icon.Position = UDim2.fromOffset(-21, 9)
		V.friendFilters[key] = b
	end
	V.RefreshFriendFilters()
	local back = V.Button(V.playlistBar, V.Txt("Back to playlists"), V.BackToPlaylists, 174)
	back.Name = "BackToPlaylists"
	back.TextXAlignment = Enum.TextXAlignment.Left
	V.Make("UIPadding", {PaddingLeft = UDim.new(0, 30)}, back)
	local backIcon = V.Shape(back, "prev", 16, V.T.dim)
	backIcon.Position = UDim2.fromOffset(-21, 9)
	V.playlistEdit = V.Button(V.playlistBar, V.Txt("Edit / Share"), function()
		local selected = V.GetSelectedPlaylist()
		if selected then V.EditPlaylist(selected) end
		end, 138)
	V.Right(V.playlistEdit, 0)
end

-- The scrolling card area and the pagination row under it.
function V.BuildContentArea()
	V.content = V.Make("ScrollingFrame", {
		Name = "Content", BackgroundTransparency = 1, BorderSizePixel = 0, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(), ScrollBarThickness = 3, ScrollBarImageColor3 = V.T.raised, ClipsDescendants = true
		}, V.window)
	V.Make("UIPadding", {PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingBottom = UDim.new(0, 4)}, V.content)
	V.footer = V.Make("Frame", {
		Name = "Pagination", BackgroundTransparency = 1, Position = UDim2.new(0, 208, 1, -124),
		Size = UDim2.new(1, -232, 0, 30)
		}, V.window)
	V.pageLabel = V.Label(V.footer, "", 11, true)
	V.pageLabel.Size = UDim2.new(1, -128, 0, 28)
	local sort = V.Button(V.footer, "A–Z", function()
		V.state.sort = if V.state.sort == "az" then nil else "az"
		V.state.page = 1
		V.content.CanvasPosition = Vector2.zero
		V.RefreshCards()
		end, 42)
	V.Right(sort, 85)
	sort.Size = UDim2.fromOffset(42, 28)
	sort.BackgroundTransparency = 1
	local prev = V.Action(V.footer, "prev", function()
		V.state.page = math.max(1, V.state.page - 1)
		V.content.CanvasPosition = Vector2.zero
		V.RefreshCards()
		end, 28)
	V.Right(prev, 42)
	local nextButton = V.Action(V.footer, "next", function()
		V.state.page += 1
		V.content.CanvasPosition = Vector2.zero
		V.RefreshCards()
		end, 28)
	V.Right(nextButton, 4)
	V.prevButton = prev
	V.nextButton = nextButton
	-- The page row is small and has free space around it, so its touch pads may reach further.
	for _, b in ipairs({sort, prev, nextButton}) do
		b:SetAttribute("PadCapX", 9)
		b:SetAttribute("PadCapY", 10)
	end
end

-- Playback bar: now playing, walk-stop, advanced settings, speed, pause, stop and loop.
function V.BuildPlaybackBar()
	V.hud = V.Make("Frame", {
		Name = "Playback", Position = UDim2.new(0, 96, 1, -64), Size = UDim2.new(1, -96, 0, 64),
		BackgroundColor3 = V.T.dock, BorderSizePixel = 0
		}, V.window)
	V.Round(V.hud, 16)
	V.hudImage = V.Make("ImageLabel", {
		BackgroundColor3 = V.T.raised, BorderSizePixel = 0, Position = UDim2.fromOffset(10, 9),
		Size = UDim2.fromOffset(44, 44), ScaleType = Enum.ScaleType.Fit
		}, V.hud)
	V.Round(V.hudImage, 9)
	V.hudTitle = V.Label(V.hud, "", 14)
	V.hudTitle.Font = Enum.Font.GothamMedium
	V.hudTitle.Position = UDim2.fromOffset(66, 10)
	V.hudTitle.Size = UDim2.new(1, -350, 0, 23)
	V.hudTitle.TextTruncate = Enum.TextTruncate.AtEnd
	V.hudSub = V.Label(V.hud, "", 10, true)
	V.hudSub.Position = UDim2.fromOffset(66, 34)
	V.hudSub.Size = UDim2.new(1, -350, 0, 18)
	V.hudSub.TextTruncate = Enum.TextTruncate.AtEnd
	V.hudWalk = V.Action(V.hud, "walk", function() V.TogglePlaybackSetting("stopOnWalk") end, 32)
	V.hudWalk.Name = "StopOnWalk"
	V.Right(V.hudWalk, 214)
	V.hudWalk.BackgroundTransparency = 1
	V.hudWalk.Visible = false -- in Settings; the bar keeps only play, stop, speed and loop
	V.Make("Frame", {
		Name = "Slash", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
		Size = UDim2.fromOffset(23, 2), Rotation = -45, BackgroundColor3 = V.T.text, BorderSizePixel = 0,
		ZIndex = V.hudWalk.Icon.ZIndex + 1
		}, V.hudWalk)
	V.Round(V.hudWalk.Slash, 2)
	V.hudAdvanced = V.Action(V.hud, "sliders", function() V.ShowPlaybackSettings() end, 32)
	V.hudAdvanced.Name = "AdvancedPlayback"
	V.Right(V.hudAdvanced, 252)
	V.hudAdvanced.BackgroundTransparency = 1
	V.hudAdvanced.Visible = false -- in Settings (Playback)
	V.Make("Frame", {
		Name = "CustomDot", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.new(1, -5, 0, 5), Size = UDim2.fromOffset(7, 7),
		BackgroundColor3 = V.T.accent, BorderSizePixel = 0, Visible = false, ZIndex = V.hudAdvanced.Icon.ZIndex + 1
		}, V.hudAdvanced)
	V.Round(V.hudAdvanced.CustomDot, 4)
	V.hudSpeed = V.Button(V.hud, "1x", function()
		V.SetSpeed(V.Settings.speed >= 2 and .5 or V.Settings.speed + .25)
		V.RefreshHUD()
		end, 44)
	V.hudSpeed.Name = "PlaybackSpeed"
	V.Right(V.hudSpeed, 160)
	V.hudSpeed.BackgroundTransparency = 1
	V.pauseButton = V.Button(V.hud, "", function() if V.state.current then V.SetPaused(not V.state.paused) else V.PlayRandom() end end, 44)
	V.pauseButton.Name = "PlaybackPause"
	V.pauseButton.Size = UDim2.fromOffset(44, 44)
	V.Right(V.pauseButton, 104)
	V.pauseButton.BackgroundColor3 = V.T.accent
	local stop = V.Action(V.hud, "stop", function() V.StopEmote(false) end, 36)
	V.Right(stop, 54)
	stop.BackgroundTransparency = 1
	V.hudLoop = V.Button(V.hud, "", function() V.TogglePlaybackSetting("loopEmote") end, 32)
	V.hudLoop.Name = "PlaybackLoop"
	V.hudLoop.Size = UDim2.fromOffset(32, 32)
	V.Right(V.hudLoop, 12)
	local loopIcon = V.Icon(V.hudLoop, V.Assets.loop, 19)
	loopIcon.AnchorPoint = Vector2.new(.5, .5)
	loopIcon.Position = UDim2.fromScale(.5, .5)
	V.Make("Frame", {
		Name = "Slash", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
		Size = UDim2.fromOffset(23, 2), Rotation = -45, BackgroundColor3 = V.T.text, BorderSizePixel = 0,
		ZIndex = loopIcon.ZIndex + 1
		}, V.hudLoop)
	V.Round(V.hudLoop.Slash, 2)
	-- Nothing playing: one tap brings back the emote played last.
	V.hudResume = V.Button(V.hud, "", function()
		local last = V.Recent[1] and V.EmotesById[V.Recent[1]]
		if last then V.PlayEmote(last.id, last.name, {}) end
		end, 200)
	V.hudResume.Name = "ResumeLast"
	V.hudResume.Size = UDim2.fromOffset(200, 36)
	V.hudResume.TextSize = 12
	V.hudResume.TextTruncate = Enum.TextTruncate.AtEnd
	V.hudResume.Visible = false
	V.Make("UIPadding", {PaddingLeft = UDim.new(0, 30), PaddingRight = UDim.new(0, 10)}, V.hudResume)
	local resumeIcon = V.Shape(V.hudResume, "play", 14, V.T.text)
	resumeIcon.Position = UDim2.new(0, -20, .5, -7)
	V.Right(V.hudResume, 214)
	V.BuildBulkBar()
end

-- A phone or tablet: touch and no mouse. A small window on a computer does not count.
function V.IsPhone() return V.forceTouch == true or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled) end

-- Everything that pops up over the menu (dialogs, notices, the wheel) is 40% smaller on phones.
function V.PopupScale() return V.IsPhone() and .6 or 1 end

-- Floating button that opens and closes the menu. It can be dragged; a drag does not count as a click.
function V.BuildOpenButton()
	V.open = V.Button(V.gui, "", function()
		if os.clock() < (V.openClickBlockedUntil or 0) then return end
		V.SetWindowVisible(not V.windowRequestedVisible)
		end, 60)
	V.open.Name = "OpenMenu"
	V.open.Size = UDim2.fromOffset(60, 60)
	if V.IsPhone() then V.Make("UIScale", {Name = "PhoneScale", Scale = .5}, V.open) end
	V.open.Position = V.openPosition or UDim2.new(0, 14, .5, -30)
	V.Round(V.open, 16)
	V.Stroke(V.open)
	local oi = V.Icon(V.open, "emote", 38, V.T.accent)
	oi.Position = UDim2.fromOffset(11, 11)
	V.ClampOpenMenu = function()
		local camera = workspace.CurrentCamera
		if not camera or not V.open or not V.open.Parent then return end
		local viewport = camera.ViewportSize
		local p = V.open.Position
		local x = math.clamp(p.X.Scale * viewport.X + p.X.Offset, 8, math.max(8, viewport.X - 68))
		local y = math.clamp(p.Y.Scale * viewport.Y + p.Y.Offset, 8, math.max(8, viewport.Y - 68))
		V.open.Position = UDim2.fromOffset(x, y)
		V.openPosition = V.open.Position
	end
	V.ClampOpenMenu()
	if V.BuildWheelButton then task.defer(V.BuildWheelButton) end
	local openInput, openOrigin, openStart, openMoved
	V.open.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			openInput = input
			openOrigin = input.Position
			openStart = V.open.Position
			openMoved = false
		end
	end)
	if V.openDragMove then V.openDragMove:Disconnect() end
	if V.openDragEnd then V.openDragEnd:Disconnect() end
	V.openDragMove = UserInputService.InputChanged:Connect(function(input)
		if openInput and (input == openInput
				or (openInput.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			local delta = input.Position - openOrigin
			if openMoved or delta.Magnitude > 5 then
				openMoved = true
				V.openClickBlockedUntil = os.clock() + .3
				V.open.Position = openStart + UDim2.fromOffset(delta.X, delta.Y)
				V.ClampOpenMenu()
				openOrigin = input.Position
				openStart = V.open.Position
			end
		end
	end)
	V.openDragEnd = UserInputService.InputEnded:Connect(function(input)
		if input == openInput then
			if openMoved then
				V.openClickBlockedUntil = os.clock() + .3
				V.StorePanelPositions()
			end
			openInput = nil
		end
	end)
end

-- A window dragged so far out that its title bar cannot be reached comes back to the middle when the menu is opened again.
function V.RecoverWindow()
	local camera = workspace.CurrentCamera
	if not (camera and V.window and V.scale) then return end
	local viewport, size, pos = camera.ViewportSize, V.window.Size, V.window.Position
	local halfW, halfH = size.X.Offset * V.scale.Scale / 2, size.Y.Offset * V.scale.Scale / 2
	local x = pos.X.Scale * viewport.X + pos.X.Offset
	local top = pos.Y.Scale * viewport.Y + pos.Y.Offset - halfH
	if x + halfW < 60 or x - halfW > viewport.X - 60 or top < -10 or top > viewport.Y - 40 then
		V.window.Position = UDim2.fromOffset(viewport.X / 2, viewport.Y / 2)
		V.UpdateScale()
	end
end

-- Dragging the window by its title bar.
function V.AttachWindowDrag(drag)
	local dragging, origin, startPosition
	drag.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			origin = input.Position
			startPosition = V.window.Position
		end
	end)
	if V.dragMove then V.dragMove:Disconnect() end
	if V.dragEnd then V.dragEnd:Disconnect() end
	V.dragMove = UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input == dragging) then
			local d = input.Position - origin
			V.window.Position = startPosition + UDim2.fromOffset(d.X, d.Y)
			V.UpdateScale()
			origin = input.Position
			startPosition = V.window.Position
		end
	end)
	V.dragEnd = UserInputService.InputEnded:Connect(function(input)
		if input == dragging then
			dragging = nil
			V.StorePanelPositions()
		end
	end)
end

-- Home page: a greeting, three quick actions and a card of pinned switches.
-- Texts newer than the server's language files (same rows as tools/locale-rows-home.json).
V.OwnTexts = {
	TR = {["Home"] = "Ana Sayfa", ["Morning,"] = "Günaydın,", ["Afternoon,"] = "İyi günler,", ["Evening,"] = "İyi akşamlar,", ["Last emote"] = "Son emote", ["Pinned"] = "Sabitlenenler", ["Copy emote"] = "Emote kopyala", ["Play, favorite and bind emotes"] = "Emote oynat, favorile ve tuşa ata", ["Change how your character moves"] = "Karakterinin hareketlerini değiştir", ["Your own lists"] = "Kendi listelerin", ["Requests and friends in this server"] = "İstekler ve sunucudaki arkadaşlar", ["Theme, language and playback"] = "Tema, dil ve oynatma", ["Set up Vexro"] = "Vexro'yu kur", ["Everything else is already set up for you. Change anything later in Settings."] = "Gerisi senin için hazır. Her şeyi sonra Ayarlar'dan değiştirebilirsin.", ["Your name"] = "Adın", ["Your look and size"] = "Görünüm ve boyut", ["Your key"] = "Menü tuşun", ["Skip for now"] = "Şimdilik geç", ["Begin"] = "Başla", ["Takes a few seconds."] = "Birkaç saniye sürer.", ["Skip setup"] = "Kurulumu geç", ["What should Vexro call you?"] = "Vexro sana ne desin?", ["Home greets you with it."] = "Ana sayfa seni bu adla karşılar.", ["Back"] = "Geri", ["Continue"] = "Devam", ["Choose a look"] = "Görünüm seç", ["Colors and the photo on Home. The card changes as you pick."] = "Renkler ve ana sayfadaki fotoğraf. Seçtikçe kart değişir.", ["Vexro already fits your screen. Nudge it if it feels small or big."] = "Vexro ekranına zaten uyuyor. Küçük ya da büyük gelirse oynat.", ["Press it any time to show or hide Vexro."] = "Vexro'yu açıp kapatmak için istediğin an bas.", ["Click to change it."] = "Değiştirmek için tıkla.", ["You're set, %s"] = "Hazırsın, %s", ["This is what you picked. All of it lives in Settings if you change your mind."] = "Seçtiklerin bunlar. Fikrin değişirse hepsi Ayarlar'da.", ["Name"] = "Ad", ["default"] = "varsayılan", ["Purple"] = "Mor", ["Blue"] = "Mavi", ["Green"] = "Yeşil", ["Red"] = "Kırmızı", ["Light"] = "Açık", ["Brown"] = "Kahverengi", ["Dark Glass"] = "Koyu Cam", ["%d emotes"] = "%d emote", ["OPEN SOURCE FOREVER"] = "HER ZAMAN AÇIK KAYNAK"},
	ES = {["Home"] = "Inicio", ["Morning,"] = "Buenos días,", ["Afternoon,"] = "Buenas tardes,", ["Evening,"] = "Buenas noches,", ["Last emote"] = "Último emote", ["Pinned"] = "Fijados", ["Copy emote"] = "Copiar emote", ["Play, favorite and bind emotes"] = "Usa, marca y asigna emotes", ["Change how your character moves"] = "Cambia cómo se mueve tu personaje", ["Your own lists"] = "Tus propias listas", ["Requests and friends in this server"] = "Solicitudes y amigos del servidor", ["Theme, language and playback"] = "Tema, idioma y reproducción", ["Set up Vexro"] = "Configura Vexro", ["Everything else is already set up for you. Change anything later in Settings."] = "Todo lo demás ya está listo. Puedes cambiarlo luego en Ajustes.", ["Your name"] = "Tu nombre", ["Your look and size"] = "Aspecto y tamaño", ["Your key"] = "Tu tecla", ["Skip for now"] = "Omitir por ahora", ["Begin"] = "Empezar", ["Takes a few seconds."] = "Tarda unos segundos.", ["Skip setup"] = "Omitir ajustes", ["What should Vexro call you?"] = "¿Cómo te llama Vexro?", ["Home greets you with it."] = "Inicio te saluda con él.", ["Back"] = "Atrás", ["Continue"] = "Continuar", ["Choose a look"] = "Elige un aspecto", ["Colors and the photo on Home. The card changes as you pick."] = "Colores y la foto de Inicio. La tarjeta cambia al elegir.", ["Vexro already fits your screen. Nudge it if it feels small or big."] = "Ya se ajusta a tu pantalla. Cámbialo si lo ves pequeño o grande.", ["Press it any time to show or hide Vexro."] = "Púlsala para mostrar u ocultar Vexro.", ["Click to change it."] = "Haz clic para cambiarla.", ["You're set, %s"] = "Listo, %s", ["This is what you picked. All of it lives in Settings if you change your mind."] = "Esto elegiste. Todo está en Ajustes si cambias de idea.", ["Name"] = "Nombre", ["default"] = "predeterminado", ["Purple"] = "Morado", ["Blue"] = "Azul", ["Green"] = "Verde", ["Red"] = "Rojo", ["Light"] = "Claro", ["Brown"] = "Marrón", ["Dark Glass"] = "Cristal oscuro", ["%d emotes"] = "%d emotes", ["OPEN SOURCE FOREVER"] = "CÓDIGO ABIERTO PARA SIEMPRE"},
	AR = {["Home"] = "الرئيسية", ["Morning,"] = "صباح الخير،", ["Afternoon,"] = "نهارك سعيد،", ["Evening,"] = "مساء الخير،", ["Last emote"] = "آخر رقصة", ["Pinned"] = "المثبّتة", ["Copy emote"] = "نسخ الرقصة", ["Play, favorite and bind emotes"] = "شغّل الرقصات وفضّلها واربطها بمفتاح", ["Change how your character moves"] = "غيّر طريقة حركة شخصيتك", ["Your own lists"] = "قوائمك الخاصة", ["Requests and friends in this server"] = "الطلبات والأصدقاء في هذا الخادم", ["Theme, language and playback"] = "المظهر واللغة والتشغيل", ["Set up Vexro"] = "إعداد Vexro", ["Everything else is already set up for you. Change anything later in Settings."] = "كل شيء آخر جاهز. يمكنك تغيير أي شيء لاحقًا من الإعدادات.", ["Your name"] = "اسمك", ["Your look and size"] = "المظهر والحجم", ["Your key"] = "مفتاحك", ["Skip for now"] = "تخطّ الآن", ["Begin"] = "ابدأ", ["Takes a few seconds."] = "يستغرق ثوانٍ.", ["Skip setup"] = "تخطّ الإعداد", ["What should Vexro call you?"] = "بماذا يناديك Vexro؟", ["Home greets you with it."] = "تحييك به الصفحة الرئيسية.", ["Back"] = "رجوع", ["Continue"] = "متابعة", ["Choose a look"] = "اختر مظهرًا", ["Colors and the photo on Home. The card changes as you pick."] = "الألوان وصورة الرئيسية. تتغير البطاقة عند اختيارك.", ["Vexro already fits your screen. Nudge it if it feels small or big."] = "Vexro يناسب شاشتك. عدّله إن بدا صغيرًا أو كبيرًا.", ["Press it any time to show or hide Vexro."] = "اضغطه لإظهار Vexro أو إخفائه.", ["Click to change it."] = "انقر لتغييره.", ["You're set, %s"] = "أنت جاهز يا %s", ["This is what you picked. All of it lives in Settings if you change your mind."] = "هذا ما اخترته. كل شيء في الإعدادات إن غيّرت رأيك.", ["Name"] = "الاسم", ["default"] = "افتراضي", ["Purple"] = "بنفسجي", ["Blue"] = "أزرق", ["Green"] = "أخضر", ["Red"] = "أحمر", ["Light"] = "فاتح", ["Brown"] = "بني", ["Dark Glass"] = "زجاج داكن", ["%d emotes"] = "%d رقصة", ["OPEN SOURCE FOREVER"] = "مفتوح المصدر دائمًا"},
	FR = {["Home"] = "Accueil", ["Morning,"] = "Bonjour,", ["Afternoon,"] = "Bon après-midi,", ["Evening,"] = "Bonsoir,", ["Last emote"] = "Dernière emote", ["Pinned"] = "Épinglés", ["Copy emote"] = "Copier l’emote", ["Play, favorite and bind emotes"] = "Joue, ajoute en favori et assigne", ["Change how your character moves"] = "Change la façon de bouger de ton perso", ["Your own lists"] = "Tes propres listes", ["Requests and friends in this server"] = "Demandes et amis du serveur", ["Theme, language and playback"] = "Thème, langue et lecture", ["Set up Vexro"] = "Configurer Vexro", ["Everything else is already set up for you. Change anything later in Settings."] = "Tout le reste est déjà prêt. Modifiable plus tard dans les Réglages.", ["Your name"] = "Ton nom", ["Your look and size"] = "Apparence et taille", ["Your key"] = "Ta touche", ["Skip for now"] = "Plus tard", ["Begin"] = "Commencer", ["Takes a few seconds."] = "Quelques secondes.", ["Skip setup"] = "Passer", ["What should Vexro call you?"] = "Comment Vexro doit-il t'appeler ?", ["Home greets you with it."] = "L'accueil te salue avec.", ["Back"] = "Retour", ["Continue"] = "Continuer", ["Choose a look"] = "Choisis un style", ["Colors and the photo on Home. The card changes as you pick."] = "Couleurs et photo d'accueil. La carte change en direct.", ["Vexro already fits your screen. Nudge it if it feels small or big."] = "Déjà adapté à ton écran. Ajuste si besoin.", ["Press it any time to show or hide Vexro."] = "Appuie pour afficher ou masquer Vexro.", ["Click to change it."] = "Clique pour changer.", ["You're set, %s"] = "C'est prêt, %s", ["This is what you picked. All of it lives in Settings if you change your mind."] = "Voici tes choix. Tout est dans les Réglages.", ["Name"] = "Nom", ["default"] = "par défaut", ["Purple"] = "Violet", ["Blue"] = "Bleu", ["Green"] = "Vert", ["Red"] = "Rouge", ["Light"] = "Clair", ["Brown"] = "Marron", ["Dark Glass"] = "Verre sombre", ["%d emotes"] = "%d emotes", ["OPEN SOURCE FOREVER"] = "OPEN SOURCE POUR TOUJOURS"},
	HI = {["Home"] = "होम", ["Morning,"] = "सुप्रभात,", ["Afternoon,"] = "नमस्कार,", ["Evening,"] = "शुभ संध्या,", ["Last emote"] = "पिछला इमोट", ["Pinned"] = "पिन किए गए", ["Copy emote"] = "इमोट कॉपी करें", ["Play, favorite and bind emotes"] = "इमोट चलाएँ, पसंद करें और कुंजी दें", ["Change how your character moves"] = "अपने किरदार की चाल बदलें", ["Your own lists"] = "आपकी अपनी सूचियाँ", ["Requests and friends in this server"] = "अनुरोध और इस सर्वर के दोस्त", ["Theme, language and playback"] = "थीम, भाषा और प्लेबैक", ["Set up Vexro"] = "Vexro सेट करें", ["Everything else is already set up for you. Change anything later in Settings."] = "बाकी सब तैयार है। बाद में सेटिंग्स में कुछ भी बदलें।", ["Your name"] = "आपका नाम", ["Your look and size"] = "रूप और आकार", ["Your key"] = "आपकी कुंजी", ["Skip for now"] = "अभी छोड़ें", ["Begin"] = "शुरू करें", ["Takes a few seconds."] = "कुछ सेकंड लगेंगे।", ["Skip setup"] = "सेटअप छोड़ें", ["What should Vexro call you?"] = "Vexro आपको क्या बुलाए?", ["Home greets you with it."] = "होम इसी से आपका स्वागत करेगा।", ["Back"] = "वापस", ["Continue"] = "जारी रखें", ["Choose a look"] = "रूप चुनें", ["Colors and the photo on Home. The card changes as you pick."] = "रंग और होम की फ़ोटो। चुनते ही कार्ड बदलता है।", ["Vexro already fits your screen. Nudge it if it feels small or big."] = "यह आपकी स्क्रीन पर फ़िट है। छोटा या बड़ा लगे तो बदलें।", ["Press it any time to show or hide Vexro."] = "Vexro दिखाने या छिपाने के लिए दबाएँ।", ["Click to change it."] = "बदलने के लिए क्लिक करें।", ["You're set, %s"] = "सब तैयार, %s", ["This is what you picked. All of it lives in Settings if you change your mind."] = "आपने यह चुना। सब कुछ सेटिंग्स में है।", ["Name"] = "नाम", ["default"] = "डिफ़ॉल्ट", ["Purple"] = "बैंगनी", ["Blue"] = "नीला", ["Green"] = "हरा", ["Red"] = "लाल", ["Light"] = "हल्का", ["Brown"] = "भूरा", ["Dark Glass"] = "गहरा काँच", ["%d emotes"] = "%d इमोट", ["OPEN SOURCE FOREVER"] = "हमेशा ओपन सोर्स"},
	PT = {["Home"] = "Início", ["Morning,"] = "Bom dia,", ["Afternoon,"] = "Boa tarde,", ["Evening,"] = "Boa noite,", ["Last emote"] = "Último emote", ["Pinned"] = "Fixados", ["Copy emote"] = "Copiar emote", ["Play, favorite and bind emotes"] = "Toque, favorite e atribua emotes", ["Change how your character moves"] = "Mude como seu personagem se move", ["Your own lists"] = "Suas próprias listas", ["Requests and friends in this server"] = "Pedidos e amigos neste servidor", ["Theme, language and playback"] = "Tema, idioma e reprodução", ["Set up Vexro"] = "Configurar o Vexro", ["Everything else is already set up for you. Change anything later in Settings."] = "O resto já está pronto. Mude depois nas Configurações.", ["Your name"] = "Seu nome", ["Your look and size"] = "Visual e tamanho", ["Your key"] = "Sua tecla", ["Skip for now"] = "Pular por agora", ["Begin"] = "Começar", ["Takes a few seconds."] = "Leva alguns segundos.", ["Skip setup"] = "Pular ajuste", ["What should Vexro call you?"] = "Como o Vexro deve te chamar?", ["Home greets you with it."] = "A tela inicial usa esse nome.", ["Back"] = "Voltar", ["Continue"] = "Continuar", ["Choose a look"] = "Escolha um visual", ["Colors and the photo on Home. The card changes as you pick."] = "Cores e a foto inicial. O cartão muda ao escolher.", ["Vexro already fits your screen. Nudge it if it feels small or big."] = "Já cabe na sua tela. Ajuste se quiser.", ["Press it any time to show or hide Vexro."] = "Aperte para mostrar ou esconder o Vexro.", ["Click to change it."] = "Clique para mudar.", ["You're set, %s"] = "Tudo pronto, %s", ["This is what you picked. All of it lives in Settings if you change your mind."] = "Foi isso que você escolheu. Tudo fica nas Configurações.", ["Name"] = "Nome", ["default"] = "padrão", ["Purple"] = "Roxo", ["Blue"] = "Azul", ["Green"] = "Verde", ["Red"] = "Vermelho", ["Light"] = "Claro", ["Brown"] = "Marrom", ["Dark Glass"] = "Vidro escuro", ["%d emotes"] = "%d emotes", ["OPEN SOURCE FOREVER"] = "CÓDIGO ABERTO PARA SEMPRE"},
	RU = {["Home"] = "Главная", ["Morning,"] = "Доброе утро,", ["Afternoon,"] = "Добрый день,", ["Evening,"] = "Добрый вечер,", ["Last emote"] = "Последняя эмоция", ["Pinned"] = "Закреплённые", ["Copy emote"] = "Копировать эмоцию", ["Play, favorite and bind emotes"] = "Запуск, избранное и клавиши", ["Change how your character moves"] = "Измени движения персонажа", ["Your own lists"] = "Твои списки", ["Requests and friends in this server"] = "Заявки и друзья на сервере", ["Theme, language and playback"] = "Тема, язык и воспроизведение", ["Set up Vexro"] = "Настрой Vexro", ["Everything else is already set up for you. Change anything later in Settings."] = "Остальное уже настроено. Всё можно изменить в настройках.", ["Your name"] = "Твоё имя", ["Your look and size"] = "Вид и размер", ["Your key"] = "Твоя клавиша", ["Skip for now"] = "Позже", ["Begin"] = "Начать", ["Takes a few seconds."] = "Займёт пару секунд.", ["Skip setup"] = "Пропустить", ["What should Vexro call you?"] = "Как тебя называть?", ["Home greets you with it."] = "Так тебя встретит главная.", ["Back"] = "Назад", ["Continue"] = "Дальше", ["Choose a look"] = "Выбери вид", ["Colors and the photo on Home. The card changes as you pick."] = "Цвета и фото на главной. Карточка меняется сразу.", ["Vexro already fits your screen. Nudge it if it feels small or big."] = "Уже подходит под экран. Измени, если нужно.", ["Press it any time to show or hide Vexro."] = "Нажми, чтобы показать или скрыть Vexro.", ["Click to change it."] = "Нажми, чтобы изменить.", ["You're set, %s"] = "Готово, %s", ["This is what you picked. All of it lives in Settings if you change your mind."] = "Вот твой выбор. Всё можно изменить в настройках.", ["Name"] = "Имя", ["default"] = "по умолчанию", ["Purple"] = "Фиолетовая", ["Blue"] = "Синяя", ["Green"] = "Зелёная", ["Red"] = "Красная", ["Light"] = "Светлая", ["Brown"] = "Коричневая", ["Dark Glass"] = "Тёмное стекло", ["%d emotes"] = "Эмоций: %d", ["OPEN SOURCE FOREVER"] = "ВСЕГДА ОТКРЫТЫЙ КОД"},
	DE = {["Home"] = "Start", ["Morning,"] = "Guten Morgen,", ["Afternoon,"] = "Guten Tag,", ["Evening,"] = "Guten Abend,", ["Last emote"] = "Letztes Emote", ["Pinned"] = "Angeheftet", ["Copy emote"] = "Emote kopieren", ["Play, favorite and bind emotes"] = "Emotes abspielen, merken und belegen", ["Change how your character moves"] = "Ändere, wie sich deine Figur bewegt", ["Your own lists"] = "Deine eigenen Listen", ["Requests and friends in this server"] = "Anfragen und Freunde im Server", ["Theme, language and playback"] = "Design, Sprache und Wiedergabe", ["Set up Vexro"] = "Vexro einrichten", ["Everything else is already set up for you. Change anything later in Settings."] = "Alles andere ist schon fertig. Später in den Einstellungen änderbar.", ["Your name"] = "Dein Name", ["Your look and size"] = "Aussehen und Größe", ["Your key"] = "Deine Taste", ["Skip for now"] = "Vorerst überspringen", ["Begin"] = "Los geht's", ["Takes a few seconds."] = "Dauert nur Sekunden.", ["Skip setup"] = "Überspringen", ["What should Vexro call you?"] = "Wie soll Vexro dich nennen?", ["Home greets you with it."] = "Damit begrüßt dich die Startseite.", ["Back"] = "Zurück", ["Continue"] = "Weiter", ["Choose a look"] = "Wähle ein Aussehen", ["Colors and the photo on Home. The card changes as you pick."] = "Farben und Foto der Startseite. Die Karte ändert sich sofort.", ["Vexro already fits your screen. Nudge it if it feels small or big."] = "Passt schon zu deinem Bildschirm. Bei Bedarf anpassen.", ["Press it any time to show or hide Vexro."] = "Zeigt oder versteckt Vexro jederzeit.", ["Click to change it."] = "Zum Ändern klicken.", ["You're set, %s"] = "Fertig, %s", ["This is what you picked. All of it lives in Settings if you change your mind."] = "Das hast du gewählt. Alles steht in den Einstellungen.", ["Name"] = "Name", ["default"] = "Standard", ["Purple"] = "Lila", ["Blue"] = "Blau", ["Green"] = "Grün", ["Red"] = "Rot", ["Light"] = "Hell", ["Brown"] = "Braun", ["Dark Glass"] = "Dunkles Glas", ["%d emotes"] = "%d Emotes", ["OPEN SOURCE FOREVER"] = "FÜR IMMER OPEN SOURCE"},
	ID = {["Home"] = "Beranda", ["Morning,"] = "Selamat pagi,", ["Afternoon,"] = "Selamat siang,", ["Evening,"] = "Selamat malam,", ["Last emote"] = "Emote terakhir", ["Pinned"] = "Disematkan", ["Copy emote"] = "Salin emote", ["Play, favorite and bind emotes"] = "Mainkan, favoritkan, dan pasang tombol", ["Change how your character moves"] = "Ubah gerakan karaktermu", ["Your own lists"] = "Daftar buatanmu", ["Requests and friends in this server"] = "Permintaan dan teman di server ini", ["Theme, language and playback"] = "Tema, bahasa, dan pemutaran", ["Set up Vexro"] = "Atur Vexro", ["Everything else is already set up for you. Change anything later in Settings."] = "Yang lain sudah siap. Bisa diubah nanti di Pengaturan.", ["Your name"] = "Namamu", ["Your look and size"] = "Tampilan dan ukuran", ["Your key"] = "Tombolmu", ["Skip for now"] = "Lewati dulu", ["Begin"] = "Mulai", ["Takes a few seconds."] = "Hanya beberapa detik.", ["Skip setup"] = "Lewati", ["What should Vexro call you?"] = "Vexro memanggilmu apa?", ["Home greets you with it."] = "Beranda menyapamu dengan nama ini.", ["Back"] = "Kembali", ["Continue"] = "Lanjut", ["Choose a look"] = "Pilih tampilan", ["Colors and the photo on Home. The card changes as you pick."] = "Warna dan foto Beranda. Kartu berubah saat dipilih.", ["Vexro already fits your screen. Nudge it if it feels small or big."] = "Sudah pas di layarmu. Ubah jika perlu.", ["Press it any time to show or hide Vexro."] = "Tekan kapan saja untuk menampilkan Vexro.", ["Click to change it."] = "Klik untuk mengubah.", ["You're set, %s"] = "Siap, %s", ["This is what you picked. All of it lives in Settings if you change your mind."] = "Ini pilihanmu. Semuanya ada di Pengaturan.", ["Name"] = "Nama", ["default"] = "bawaan", ["Purple"] = "Ungu", ["Blue"] = "Biru", ["Green"] = "Hijau", ["Red"] = "Merah", ["Light"] = "Terang", ["Brown"] = "Cokelat", ["Dark Glass"] = "Kaca Gelap", ["%d emotes"] = "%d emote", ["OPEN SOURCE FOREVER"] = "SELAMANYA SUMBER TERBUKA"},
	JA = {["Home"] = "ホーム", ["Morning,"] = "おはようございます、", ["Afternoon,"] = "こんにちは、", ["Evening,"] = "こんばんは、", ["Last emote"] = "前回のエモート", ["Pinned"] = "ピン留め", ["Copy emote"] = "エモートをコピー", ["Play, favorite and bind emotes"] = "再生・お気に入り・キー登録", ["Change how your character moves"] = "キャラの動きを変える", ["Your own lists"] = "自分のリスト", ["Requests and friends in this server"] = "申請とサーバー内のフレンド", ["Theme, language and playback"] = "テーマ・言語・再生", ["Set up Vexro"] = "Vexroを設定", ["Everything else is already set up for you. Change anything later in Settings."] = "ほかは設定済みです。あとで設定から変更できます。", ["Your name"] = "名前", ["Your look and size"] = "見た目とサイズ", ["Your key"] = "キー", ["Skip for now"] = "今はスキップ", ["Begin"] = "はじめる", ["Takes a few seconds."] = "数秒で終わります。", ["Skip setup"] = "スキップ", ["What should Vexro call you?"] = "なんと呼びますか？", ["Home greets you with it."] = "ホームでこの名前で挨拶します。", ["Back"] = "戻る", ["Continue"] = "次へ", ["Choose a look"] = "見た目を選ぶ", ["Colors and the photo on Home. The card changes as you pick."] = "色とホームの写真。選ぶとすぐ反映されます。", ["Vexro already fits your screen. Nudge it if it feels small or big."] = "画面に合わせてあります。必要なら調整してください。", ["Press it any time to show or hide Vexro."] = "いつでもVexroの表示を切り替えます。", ["Click to change it."] = "クリックで変更。", ["You're set, %s"] = "準備完了、%s", ["This is what you picked. All of it lives in Settings if you change your mind."] = "選んだ内容です。設定でいつでも変えられます。", ["Name"] = "名前", ["default"] = "標準", ["Purple"] = "パープル", ["Blue"] = "ブルー", ["Green"] = "グリーン", ["Red"] = "レッド", ["Light"] = "ライト", ["Brown"] = "ブラウン", ["Dark Glass"] = "ダークガラス", ["%d emotes"] = "エモート %d件", ["OPEN SOURCE FOREVER"] = "永久にオープンソース"},
	KO = {["Home"] = "홈", ["Morning,"] = "좋은 아침이에요,", ["Afternoon,"] = "좋은 오후예요,", ["Evening,"] = "좋은 저녁이에요,", ["Last emote"] = "마지막 이모트", ["Pinned"] = "고정됨", ["Copy emote"] = "이모트 복사", ["Play, favorite and bind emotes"] = "재생, 즐겨찾기, 키 지정", ["Change how your character moves"] = "캐릭터의 움직임 바꾸기", ["Your own lists"] = "나만의 목록", ["Requests and friends in this server"] = "요청과 서버의 친구", ["Theme, language and playback"] = "테마, 언어, 재생", ["Set up Vexro"] = "Vexro 설정", ["Everything else is already set up for you. Change anything later in Settings."] = "나머지는 이미 준비됐어요. 설정에서 언제든 바꿀 수 있어요.", ["Your name"] = "이름", ["Your look and size"] = "모양과 크기", ["Your key"] = "내 키", ["Skip for now"] = "나중에", ["Begin"] = "시작", ["Takes a few seconds."] = "몇 초면 돼요.", ["Skip setup"] = "건너뛰기", ["What should Vexro call you?"] = "뭐라고 부를까요?", ["Home greets you with it."] = "홈에서 이 이름으로 인사해요.", ["Back"] = "뒤로", ["Continue"] = "계속", ["Choose a look"] = "모양 고르기", ["Colors and the photo on Home. The card changes as you pick."] = "색상과 홈 사진. 고르면 바로 바뀌어요.", ["Vexro already fits your screen. Nudge it if it feels small or big."] = "화면에 맞춰져 있어요. 필요하면 조절하세요.", ["Press it any time to show or hide Vexro."] = "언제든 Vexro를 열고 닫아요.", ["Click to change it."] = "클릭해서 바꾸기.", ["You're set, %s"] = "준비 완료, %s", ["This is what you picked. All of it lives in Settings if you change your mind."] = "선택한 내용이에요. 설정에서 바꿀 수 있어요.", ["Name"] = "이름", ["default"] = "기본", ["Purple"] = "퍼플", ["Blue"] = "블루", ["Green"] = "그린", ["Red"] = "레드", ["Light"] = "라이트", ["Brown"] = "브라운", ["Dark Glass"] = "다크 글래스", ["%d emotes"] = "이모트 %d개", ["OPEN SOURCE FOREVER"] = "영원히 오픈 소스"},
}

local function greeting()
	local hour = tonumber(os.date("%H")) or 12
	if hour >= 5 and hour < 12 then return V.Txt("Morning,") end
	if hour >= 12 and hour < 18 then return V.Txt("Afternoon,") end
	return V.Txt("Evening,")
end

local PINNED = {
	{"loopEmote", function() return V.L.loop end, "loop"},
	{"stopOnWalk", function() return V.L.stopOnWalk end, "walk"},
	{"keepOnRespawn", function() return V.Txt("Keep emote after respawn") end, "recent"},
	{"autoPlayLast", function() return V.Txt("Play last emote on start") end, "play"},
	{"copyEmoteEnabled", function() return V.Txt("Copy emote") end, "copy"},
	{"showPreview", function() return V.PreviewText().title end, "eye"},
}

local function setPinned(key, on)
	if key == "showPreview" then V.SetSidePanels(on) return end
	V.Settings[key] = on
	if key == "copyEmoteEnabled" then V.ApplyCopySetting() end
	if key == "loopEmote" or key == "stopOnWalk" then V.RefreshHUD() end
	if key == "loopEmote" and V.anim.track then V.anim.track.Looped = on end
	V.SaveData()
end

local function quickButton(parent, name, icon, text, callback)
	local measured = game:GetService("TextService"):GetTextSize(text, V.compact and 12 or 13, Enum.Font.GothamMedium, Vector2.new(400, 40)).X
	local width = math.ceil(measured) + 52 -- icon and side padding
	local b = V.Button(parent, text, callback, width)
	b.Name = name
	b.Size = UDim2.fromOffset(width, V.compact and 38 or 46)
	b.TextSize = V.compact and 12 or 13
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.TextTruncate = Enum.TextTruncate.AtEnd
	V.Round(b, 23)
	V.Sheen(b)
	V.Make("UIPadding", {PaddingLeft = UDim.new(0, 34), PaddingRight = UDim.new(0, 8)}, b)
	local image = V.Shape(b, icon, 16, V.T.text)
	image.Position = UDim2.new(0, -22, .5, -8)
	return b
end

function V.RenderHome()
	if not V.content or V.state.tab ~= "home" then return end
	V.Clear(V.content)
	V.ContentLayout(false)
	V.content.CanvasPosition = Vector2.zero
	local compact = V.compact
	local playing = V.HudVisible()
	local hero = V.Make("Frame", {
		Name = "Home", Size = UDim2.new(1, -14, 0, compact and (playing and 232 or 300) or (playing and 484 or 536)), BackgroundColor3 = V.T.surface,
		BorderSizePixel = 0
		}, V.content)
	V.Round(hero, 16)
	-- A soft light from the top, fading into the window colour.
	V.Make("UIGradient", {
		Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 150, 150))
		}, hero)

	local cardWidth = compact and 226 or 268
	local left = compact and 14 or 28
	local column = -(cardWidth + left + (compact and 20 or 36))

	local hello = V.Label(hero, greeting(), compact and 24 or 40, true)
	hello.Name = "Greeting"
	hello.Font = Enum.Font.GothamBold
	hello.Size = UDim2.new(1, column, 0, compact and 28 or 46)
	-- The greeting takes the theme's accent: white on the black themes, coloured on the others.
	local tint = V.T.accent
	hello.TextColor3 = Color3.new(1, 1, 1)
	V.Make("UIGradient", {Color = ColorSequence.new(tint, tint:Lerp(V.T.text, .55))}, hello)
	local who = V.Label(hero, V.PlayerName(), compact and 24 or 40)
	who.Name = "DisplayName"
	who.Font = Enum.Font.GothamBold
	who.Size = UDim2.new(1, column, 0, compact and 28 or 46)

	-- One row when the three names fit; longer translations wrap upwards from the bottom.
	local actions = V.Make("Frame", {
		Name = "QuickActions", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, left, 1, compact and -12 or -28), Size = UDim2.new(1, column, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y
		}, hero)
	local list = V.Make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal, Wraps = true, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8)
		}, actions)
	quickButton(actions, "QuickRandom", "dice", V.L.random, function() V.PlayRandom() end).LayoutOrder = 1
	quickButton(actions, "QuickLast", "recent", V.Txt("Last emote"), function()
		local last = V.Recent[1] and V.EmotesById[V.Recent[1]]
		if last then V.PlayEmote(last.id, last.name, {}) else V.PlayRandom() end
	end).LayoutOrder = 2
	quickButton(actions, "QuickStop", "stop", V.Txt("Stop"), function() V.StopEmote(false) end).LayoutOrder = 3
	V.RefreshBackground()
	-- The greeting stays right above however many rows the buttons took.
	local function placeGreeting()
		local rowsHeight = math.max(compact and 38 or 46, list.AbsoluteContentSize.Y / math.max(.01, V.scale.Scale))
		local base = rowsHeight + (compact and 12 or 28) + (compact and 10 or 18)
		who.Position = UDim2.new(0, left, 1, -base - who.Size.Y.Offset)
		hello.Position = UDim2.new(0, left, 1, -base - who.Size.Y.Offset - hello.Size.Y.Offset)
	end
	list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(placeGreeting)
	placeGreeting()

	local rowHeight = compact and 32 or 46
	local rows = compact and 5 or #PINNED -- a phone has no side preview to switch
	local header = compact and 30 or 44
	local card = V.Make("Frame", {
		Name = "Pinned", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, compact and -10 or -16, 1, compact and -10 or -16),
		Size = UDim2.fromOffset(cardWidth, header + rows * rowHeight + 8), BackgroundColor3 = V.T.bg, BorderSizePixel = 0
		}, hero)
	V.Round(card, 18)
	V.Sheen(card)
	local title = V.Label(card, V.Txt("Pinned"), 12, true)
	title.Font = Enum.Font.GothamMedium
	title.Position = UDim2.fromOffset(18, compact and 6 or 12)
	title.Size = UDim2.new(1, -36, 0, 20)
	for index = 1, rows do
		local key, text, icon = PINNED[index][1], PINNED[index][2], PINNED[index][3]
		local row = V.Make("Frame", {
			Name = "Pin_" .. key, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, header + (index - 1) * rowHeight),
			Size = UDim2.new(1, 0, 0, rowHeight)
			}, card)
		local image = V.Shape(row, icon, 16, V.T.dim)
		image.Position = UDim2.new(0, 18, .5, -8)
		local label = V.Label(row, text(), compact and 11 or 13)
		label.Font = Enum.Font.GothamMedium
		label.Position = UDim2.fromOffset(44, 0)
		label.Size = UDim2.new(1, -112, 1, 0)
		label.TextWrapped = true
		local on = if key == "showPreview" then V.SidePanelsShown() else V.Settings[key] == true
		if key == "keepOnRespawn" then on = V.Settings[key] ~= false end
		local switch = V.Switch(row, on, function(value) setPinned(key, value) end)
		if compact then
			V.Make("UIScale", {Scale = .85}, switch)
			V.Right(switch, 12)
		end
	end
end
-- A photo behind the menu, one per theme. It comes from the Vexro site (CC0 pictures, assets/emote-bg/), is kept on the
-- device and simply stays away when the executor cannot show local files or the download fails.
local BACKGROUND_PATH = "/api/assets/emote-bg/"
local BACKGROUND_VERSION = 2 -- raise when a picture on the server is replaced, so devices fetch it again
local assets, fetching, broken = {}, {}, {}

local function backgroundAsset(theme)
	if assets[theme] then return assets[theme] end
	if broken[theme] then return nil end -- this device failed once: no retry on every rebuild of the menu
	if not (writefile and readfile and isfile and getcustomasset) then return nil end
	local file = "VexroEmotes_Background_" .. theme:lower() .. "_v" .. BACKGROUND_VERSION .. ".jpg"
	local function isJpeg(body) return type(body) == "string" and body:sub(1, 3) == "\255\216\255" end
	local ok, asset = V.Try("background.load", function()
		if not (isfile(file) and isJpeg(readfile(file))) then
			local body = V.FetchSite(BACKGROUND_PATH .. theme:lower() .. ".jpg")
			if not isJpeg(body) then return nil end
			writefile(file, body)
		end
		return getcustomasset(file)
	end)
	if ok and type(asset) == "string" and asset ~= "" then assets[theme] = asset end
	if not ok then broken[theme] = true end
	return assets[theme]
end

-- Home shows the photo; the other pages a soft wash of the theme colour with a panel around the list. The menu on the
-- left stays solid on every page.
function V.RefreshBackground()
	local picture = V.background
	if not (picture and picture.Parent) then return end
	local home = V.state.tab == "home"
	local shown = home and picture.Image ~= ""
	local left = V.RailWidth() - 18 -- the menu covers the picture's left corners
	picture.Position = UDim2.fromOffset(left, 0)
	picture.Size = UDim2.new(1, -left, 1, 0)
	picture.Visible = shown
	if V.wash then
		V.wash.Position = picture.Position
		V.wash.Size = picture.Size
		V.wash.Visible = not home
	end
	local hero = V.content and V.content:FindFirstChild("Home")
	if hero then
		hero.BackgroundTransparency = shown and 1 or 0
		local card = hero:FindFirstChild("Pinned")
		if card then card.BackgroundTransparency = shown and .32 or 0 end
	end
	local glass = V.Settings.theme == "DarkGlass"
	if V.hud and not glass then V.hud.BackgroundTransparency = shown and .3 or 0 end
	local fill = V.rail and V.rail:FindFirstChild("RailFill")
	if fill then fill.BackgroundTransparency = glass and .12 or 0 end
	if V.topBar then
		for _, name in ipairs({"CloseMenu", "MinimizeMenu", "SizeButton", "RequestFeature"}) do
			local control = V.topBar:FindFirstChild(name)
			if control then control.BackgroundTransparency = shown and .35 or 0 end
		end
	end
end

local SUBTITLES = {
	emotes = "Play, favorite and bind emotes", animations = "Change how your character moves",
	playlists = "Your own lists", friends = "Requests and friends in this server", settings = "Theme, language and playback"
}

-- Page title, the strip behind the filter row and the panel around the list. Phones keep their tighter layout.
function V.UpdatePage(metrics, top, bottom)
	local tab = V.state.tab
	local page = not V.compact and tab ~= "home"
	if not V.compact then
		V.heading.Visible = page
		V.heading.Position = UDim2.fromOffset(metrics.left, 62)
		V.heading.Size = UDim2.new(1, -metrics.left * 2, 0, 24)
	end
	V.headingSub.Visible = page and SUBTITLES[tab] ~= nil
	if page then
		V.headingSub.Text = V.Txt(SUBTITLES[tab] or "")
		V.headingSub.Position = UDim2.fromOffset(metrics.left, 86)
		V.headingSub.Size = UDim2.new(1, -metrics.left * 2, 0, 16)
	end
	if V.strip then
		local filtered = V.filterBar.Visible or V.playlistBar.Visible or (V.friendFilterBar and V.friendFilterBar.Visible)
			or (V.packFilters and V.packFilters.Visible) or tab == "animations"
		V.strip.Visible = page and filtered == true
		V.strip.Position = UDim2.fromOffset(metrics.left - 6, metrics.filters - 6)
		V.strip.Size = UDim2.new(1, -metrics.left - metrics.right + 12, 0, 46)
	end
	if V.panel then
		V.panel.Visible = page
		V.panel.Position = UDim2.fromOffset(metrics.left - 8, top - 6)
		V.panel.Size = UDim2.new(1, -metrics.left - metrics.right + 16, 1, -top - bottom + 12)
	end
end

local function pageShapes()
	local bg, accent = V.T.bg, V.T.accent
	local neutral = accent == Color3.new(1, 1, 1) -- the black themes stay black, without a colour cast
	local tint = neutral and Color3.new(1, 1, 1) or accent
	local strength = V.Settings.theme == "Light" and .1 or (neutral and .07 or .16)
	V.wash = V.Make("Frame", {
		Name = "Wash", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0, Visible = false,
		BackgroundTransparency = V.Settings.theme == "DarkGlass" and .2 or 0
		}, V.window)
	V.Round(V.wash, 18)
	V.Make("UIGradient", {
		Rotation = 40, Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, bg:Lerp(tint, strength)), ColorSequenceKeypoint.new(.55, bg),
			ColorSequenceKeypoint.new(1, bg:Lerp(tint, strength * .6))
		})
		}, V.wash)
	for _, name in ipairs({"strip", "panel"}) do
		local shape = V.Make("Frame", {
			Name = name == "strip" and "FilterStrip" or "PagePanel", BackgroundColor3 = V.T.surface, BorderSizePixel = 0,
			BackgroundTransparency = .35, ZIndex = 0, Visible = false
			}, V.window)
		V.Round(shape, name == "strip" and 14 or 18)
		V.Stroke(shape, V.T.stroke)
		V[name] = shape
	end
end

V.BackgroundAsset = backgroundAsset

function V.BuildBackground()
	local theme = V.Settings.theme
	local picture = V.Make("ImageLabel", {
		Name = "Background", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Image = "",
		ScaleType = Enum.ScaleType.Crop, ImageTransparency = theme == "DarkGlass" and .35 or 0, ZIndex = 0
		}, V.window)
	V.Round(picture, 18)
	-- The picture stays clear and darkens only towards the bottom, under the greeting.
	local shade = V.Make("Frame", {
		Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = V.T.bg, BorderSizePixel = 0
		}, picture)
	V.Round(shade, 18)
	V.Make("UIGradient", {
		Rotation = 90, Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, .82), NumberSequenceKeypoint.new(.5, .7), NumberSequenceKeypoint.new(1, .18)
		})
		}, shade)
	V.background = picture
	pageShapes()
	local function apply(asset)
		if V.background ~= picture or not picture.Parent then return end
		picture.Image = asset
		V.RefreshBackground()
	end
	if assets[theme] then task.defer(apply, assets[theme]) return end
	if fetching[theme] then return end
	fetching[theme] = true
	task.spawn(function()
		local asset = backgroundAsset(theme)
		fetching[theme] = nil
		if not asset or not V.Alive() then return end
		-- The menu may have been rebuilt while the picture was on its way.
		if V.Settings.theme == theme and V.background and V.background.Parent then
			picture = V.background
			apply(asset)
		end
	end)
end
-- Shared motion tokens. Easing curves match the design tokens exactly.
V.Motion = {jobs = {}, channels = setmetatable({}, {__mode = "k"}), pressed = setmetatable({}, {__mode = "k"})}
local Motion = V.Motion
Motion.tokens = {press = .16, feedback = .10, enter = .25, exit = .16, tab = .16}
Motion.curves = {out = {.23, 1, .32, 1}, inout = {.77, 0, .175, 1}}
function Motion.Reduced()
	if V.Settings.reduceMotion then return true end
	local ok, reduced = pcall(function() return game:GetService("GuiService").ReducedMotionEnabled end)
	return ok and reduced == true
end
function Motion.Ease(alpha, name)
	if alpha <= 0 then return 0 elseif alpha >= 1 then return 1 end
	local c = Motion.curves[name or "out"] or Motion.curves.out
	local low, high = 0, 1
	for _ = 1, 18 do
		local t = (low + high) * .5
		local u = 1 - t
		local x = 3 * u * u * t * c[1] + 3 * u * t * t * c[3] + t * t * t
		if x < alpha then low = t else high = t end
	end
	local t = (low + high) * .5
	local u = 1 - t
	return 3 * u * u * t * c[2] + 3 * u * t * t * c[4] + t * t * t
end
function Motion.Stop(object, channel)
	local slots = Motion.channels[object]
	local job = slots and slots[channel or "default"]
	if job then
		job.cancelled = true
		slots[channel or "default"] = nil
	end
end
function Motion.Clear()
	for _, job in ipairs(Motion.jobs) do job.cancelled = true end
	Motion.jobs = {}
	Motion.channels = setmetatable({}, {__mode = "k"})
	Motion.pressed = setmetatable({}, {__mode = "k"})
	if Motion.connection then
		Motion.connection:Disconnect()
		Motion.connection = nil
	end
end
function Motion.To(object, goals, duration, curve, channel, complete, instant)
	channel = channel or "default"
	Motion.Stop(object, channel)
	if not object or not object.Parent then return end
	local from, targets = {}, {}
	local reduced = Motion.Reduced()
	for prop, value in pairs(goals) do
		if instant or (reduced and (prop == "Position" or prop == "Scale" or object:IsA("NumberValue"))) then
			object[prop] = value
		else
			from[prop] = object[prop]
			targets[prop] = value
		end
	end
	if instant or next(targets) == nil then
		if complete then complete() end
		return
	end
	local job = {
		object = object, from = from, goals = targets, start = os.clock(), duration = duration, curve = curve or "out",
		channel = channel, complete = complete
	}
	Motion.channels[object] = Motion.channels[object] or {}
	Motion.channels[object][channel] = job
	Motion.jobs[#Motion.jobs + 1] = job
	if Motion.connection then return end
	Motion.connection = RunService.RenderStepped:Connect(function()
		for i = #Motion.jobs, 1, -1 do
			local item = Motion.jobs[i]
			if item.cancelled or not item.object.Parent or not V.Alive() then
				table.remove(Motion.jobs, i)
			else
				local alpha = math.clamp((os.clock() - item.start) / item.duration, 0, 1)
				local eased = Motion.Ease(alpha, item.curve)
				for prop, target in pairs(item.goals) do
					local initial = item.from[prop]
					item.object[prop] = typeof(target) == "number" and initial + (target - initial) * eased or initial:Lerp(target, eased)
				end
				if alpha == 1 then
					if Motion.channels[item.object] and Motion.channels[item.object][item.channel] == item then
						Motion.channels[item.object][item.channel] = nil
					end
					table.remove(Motion.jobs, i)
					if item.complete then item.complete() end
				end
			end
		end
		if #Motion.jobs == 0 and Motion.connection then
			Motion.connection:Disconnect()
			Motion.connection = nil
		end
	end)
end
function Motion.PointerFine()
	return UserInputService.MouseEnabled and not V.isMobile and UserInputService:GetLastInputType() ~= Enum.UserInputType.Touch
end
-- Touch targets. On a phone the whole menu is scaled down, so many controls end up under 30 px. A transparent pad
-- around such a control widens what a thumb hits (up to TOUCH_MIN px, never more than the cap in menu units), and the
-- control itself looks the same. The pads are off on a mouse-only desktop.
local TOUCH_MIN, PAD_CAP = 40, 7
V.touchPads = {}
function V.TouchUi() return V.forceTouch == true or V.compact == true or UserInputService.TouchEnabled end
local function totalScale(gui)
	local s, p = 1, gui.Parent
	while p and p ~= game do
		local u = p:FindFirstChildOfClass("UIScale")
		if u then s *= u.Scale end
		p = p.Parent
	end
	return math.max(s, .1)
end
function V.TouchPad(button, fire, capX, capY, down, release)
	-- A button that sizes itself to its content would grow with its own pad; those get a fixed size instead.
	if button.AutomaticSize ~= Enum.AutomaticSize.None then return nil end
	local pad = V.Make("TextButton", {
		Name = "TouchPad", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
		ZIndex = button.ZIndex + 6, Visible = false
		}, button)
	local cx, cy = capX or PAD_CAP, capY or capX or PAD_CAP
	local function update()
		local size = button.AbsoluteSize
		if not V.TouchUi() or size.X <= 0 then pad.Visible = false return end
		local s = totalScale(button)
		local ex = math.clamp((TOUCH_MIN - size.X) / 2 / s, 0, button:GetAttribute("PadCapX") or cx)
		local ey = math.clamp((TOUCH_MIN - size.Y) / 2 / s, 0, button:GetAttribute("PadCapY") or cy)
		pad.Visible = ex > 0 or ey > 0
		-- Sized from the measured button (not "100%"): a button that sizes itself to its text has no size to take 100% of.
		pad.Position = UDim2.fromOffset(-ex, -ey)
		pad.Size = UDim2.fromOffset(size.X / s + ex * 2, size.Y / s + ey * 2)
	end
	pad.Activated:Connect(fire)
	if down then pad.InputBegan:Connect(down) end
	if release then pad.MouseLeave:Connect(release) end
	V.touchPads[pad] = update
	pad.Destroying:Connect(function() V.touchPads[pad] = nil end)
	button:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
	return pad
end
function V.UpdateTouchPads()
	for _, update in pairs(V.touchPads) do update() end
end
-- Every button in the menu: rounded, never double-fires while its action runs, presses in and shows a hover edge.
-- Which button failed, for the anonymous error counts: a name written in the code (never the button's text, which can hold a
-- player or playlist name) and the line that raised.
function V.ButtonLabel(button, text, err)
	local name = button.Name ~= tostring(text) and button.Name or (button.Parent and button.Parent.Name) or ""
	if #name > 40 or not name:match("^%a+$") then name = "other" end
	return "button " .. name .. "." .. (tostring(err):match(":(%d+):") or "0")
end
function V.Button(parent, text, callback, width)
	local b = V.Make("TextButton", {
		Name = text, Text = text, TextSize = 13, Font = Enum.Font.GothamMedium, TextColor3 = V.T.text,
		BackgroundColor3 = V.T.raised, BorderSizePixel = 0, AutoButtonColor = false, Size = UDim2.fromOffset(width or 96, 34)
		}, parent)
	V.Round(b, 10)
	local function fire()
		if b:GetAttribute("Busy") then return end
		b:SetAttribute("Busy", true)
		local ok, problem = pcall(callback, b)
		if not ok then V.ReportError(V.ButtonLabel(b, text, problem), problem) end
		if b.Parent then b:SetAttribute("Busy", false) end
		if not ok then V.Notify(V.Txt("Action failed"), V.L.netFail) end
	end
	b.Activated:Connect(fire)
	local scale = V.Make("UIScale", {Name = "PressScale", Scale = 1}, b)
	local edge = V.Make("UIStroke", {
		Name = "HoverStroke", Thickness = 1, Color = V.T.text, Transparency = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		}, b)
	local function down(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			Motion.pressed[b] = scale
			Motion.To(scale, {Scale = Motion.Reduced() and 1 or .97}, Motion.tokens.press)
		end
	end
	local function leave()
		Motion.pressed[b] = nil
		Motion.To(scale, {Scale = 1}, Motion.tokens.press)
		Motion.To(edge, {Transparency = 1}, Motion.tokens.press)
	end
	b.InputBegan:Connect(down)
	b.MouseEnter:Connect(function()
		if Motion.PointerFine() then
			edge.Color = b.TextColor3
			Motion.To(edge, {Transparency = .72}, Motion.tokens.press)
		end
	end)
	b.MouseLeave:Connect(leave)
	V.TouchPad(b, fire, nil, nil, down, leave)
	return b
end
track(UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		for b, scale in pairs(Motion.pressed) do
			Motion.To(scale, {Scale = 1}, Motion.tokens.press)
			Motion.pressed[b] = nil
		end
	end
end))
-- Tooltips: one shared label that appears under an icon-only control while the mouse is over it (never on touch).
-- text may be a function; returning nil shows nothing (e.g. a tab whose label is already visible).
function V.HideTooltip(target)
	if V.tooltip and V.tooltip.Parent and (target == nil or V.tooltipOwner == target) then
		V.tooltip.Visible = false
		V.tooltipOwner = nil
	end
end
function V.ShowTooltip(target, text)
	if not (V.gui and target and target.Parent and text and text ~= "") then return end
	local tip = V.tooltip
	if not tip or not tip.Parent then
		tip = V.Make("TextLabel", {
			Name = "Tooltip", BackgroundColor3 = V.T.overlay or V.T.panel, TextColor3 = V.T.text, Font = Enum.Font.GothamMedium,
			TextSize = 12, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), BorderSizePixel = 0,
			ZIndex = 60, Visible = false, AnchorPoint = Vector2.new(.5, 0), TextWrapped = false
			}, V.gui)
		V.Make("UIPadding", {
			PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9), PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6)
			}, tip)
		V.Round(tip, 7)
		V.Stroke(tip, V.T.modalStroke)
		V.tooltip = tip
	end
	tip.Text = text
	V.tooltipOwner = target
	local pos, size = target.AbsolutePosition, target.AbsoluteSize
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
	local half = math.ceil(game:GetService("TextService"):GetTextSize(text, 12, Enum.Font.GothamMedium, Vector2.new(1000, 40)).X / 2) + 10
	local x = math.clamp(pos.X + size.X / 2, half + 4, math.max(half + 4, viewport.X - half - 4))
	-- The menu ignores the top bar inset but AbsolutePosition is measured below it: add the inset back.
	local ok, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
	local top = ok and inset and inset.Y or 0
	tip.Position = UDim2.fromOffset(x, pos.Y + size.Y + 6 + top)
	tip.Visible = true
end
function V.Tooltip(target, text)
	if not target then return end
	target.MouseEnter:Connect(function()
		if not Motion.PointerFine() then return end
		local shown = text
		if type(text) == "function" then shown = text() end -- nil: nothing to say (a tab whose name is already visible)
		V.ShowTooltip(target, shown)
	end)
	target.MouseLeave:Connect(function() V.HideTooltip(target) end)
	target.Destroying:Connect(function() V.HideTooltip(target) end)
end
-- Hover feedback of a tile (artwork zoom, edge and well colour); Dark Glass makes tiles see-through.
function V.PolishCard(card, art, image, border, active)
	local zoom = V.Make("UIScale", {Name = "ArtworkScale", Scale = 1}, image)
	-- The picture well goes back to the exact colour it was built with (the shade under the name is drawn over it),
	-- and gets a little lighter, never darker, while the pointer is on the card.
	local rest = art.BackgroundColor3
	local lifted = rest:Lerp(V.T.text, .07)
	local restAlpha = border.Transparency
	local restColor = border.Color
	card.MouseEnter:Connect(function()
		if not Motion.PointerFine() then return end
		Motion.To(zoom, {Scale = Motion.Reduced() and 1 or 1.035}, Motion.tokens.press)
		Motion.To(border, {Color = active and V.T.accent or V.T.text, Transparency = active and 0 or .25}, Motion.tokens.press)
		Motion.To(art, {BackgroundColor3 = lifted}, Motion.tokens.press)
	end)
	card.MouseLeave:Connect(function()
		Motion.To(zoom, {Scale = 1}, Motion.tokens.press)
		Motion.To(border, {Color = restColor, Transparency = restAlpha}, Motion.tokens.press)
		Motion.To(art, {BackgroundColor3 = rest}, Motion.tokens.press)
	end)
	if V.Settings.theme == "DarkGlass" then
		card.BackgroundTransparency = .3
		art.BackgroundTransparency = .3
	end
end
-- Shows / hides and fills the search row, filters, page row and heading for the current tab, then places the content.
function V.UpdateBrowseChrome()
	if not (V.window and V.content and V.heading) then return end
	V.SyncTabTexts()
	local tab = V.state.tab
	local emotes = tab == "emotes"
	local animations = tab == "animations"
	local playlists = tab == "playlists"
	local friends = tab == "friends"
	local selected = playlists and V.GetSelectedPlaylist() or nil
	local index = playlists and not selected
	local home = tab == "home"
	V.searchRow.Visible = tab ~= "settings"
	V.submit.Visible = not animations and not home and tab ~= "settings"
	V.heading.Visible = tab == "settings"
	if V.animCopyBar then
		V.animCopyBar.Size = UDim2.fromOffset(V.compact and 160 or 190, 40)
		V.animCopyBar.Visible = animations
	end
	V.search.Size = UDim2.new(1, home and 0 or animations and -((V.animCopyBar and V.animCopyBar.Size.X.Offset or 0) + 18) or -(V.ActionWidth() + 12), 0, 40)
	V.filterBar.Visible = emotes
	if V.friendFilterBar then V.friendFilterBar.Visible = friends end
	V.playlistBar.Visible = selected ~= nil and playlists
	V.playlistEdit.Visible = selected ~= nil and tonumber(selected.creatorId) == player.UserId
	V.footer.Visible = emotes or animations or playlists
	V.heading.Text = emotes and V.Txt("Emote library")
		or (animations and V.L.animations
			or (playlists and (selected and selected.name or V.Txt("Playlists")) or (friends and V.Txt("Friends") or V.Txt("Settings"))))
	V.search.PlaceholderText = friends and V.L.username
		or (animations and V.Txt("Search animation packs...")
			or (playlists and (selected and V.Txt("Search this playlist...") or V.Txt("Search playlists...")) or V.L.search))
	V.submit.Text = friends and V.L.addFriend or (playlists and (selected and V.Txt("Play all") or V.L.newList) or V.L.random)
	if V.randomIcon then
		local iconOnly = emotes and V.compact
		V.randomIcon.Visible = emotes
		V.submit.ActionPadding.PaddingLeft = UDim.new(0, emotes and not iconOnly and 22 or 0)
		V.randomIcon.Position = iconOnly and UDim2.new(.5, -9, .5, -9) or UDim2.new(0, -13, .5, -9)
		if iconOnly then V.submit.Text = "" end
	end
	V.submit.Size = UDim2.fromOffset(V.ActionWidth(), 40)
	V.LayoutCopyAction(false, true)
	V.RefreshCopyAction()
	V.RefreshBackground()
	if not V.contentSurface then return end
	local tab = V.state.tab
	local detail = tab == "playlists" and V.GetSelectedPlaylist()
	local metrics = V.ChromeMetrics()
	local top
	if tab == "emotes" or tab == "friends" then
		top = metrics.filters + (V.compact and 44 or 52) -- under the filter chips
	elseif detail or tab == "animations" then
		top = metrics.filters + (V.compact and 42 or 50) -- under the playlist toolbar / pack filters
	else
		-- Home starts under the search row, other pages under their title.
		top = V.compact and metrics.search + 48 or (tab == "home" and metrics.search + 56 or metrics.filters)
	end
	if V.compact then V.footer.Position = UDim2.new(0, metrics.left, 1, metrics.footer) end
	local target = UDim2.fromOffset(metrics.left or 208, top)
	if V.contentRest ~= target then V.contentSurface.Position = target end
	V.contentRest = target
	-- Tabs without the page row (settings, friends) let the content run down to the playback bar.
	local bottom = metrics.contentBottom - ((not V.compact and V.footer and not V.footer.Visible) and 40 or 0)
	if tab == "home" and V.hud and not V.hud.Visible then bottom = V.compact and 10 or 16 end
	V.contentSurface.Size = UDim2.new(1, -metrics.left - metrics.right, 1, -top - bottom)
	-- In a playlist the back button carries the playlist's name (the window has no page heading any more).
	local back = V.playlistBar and V.playlistBar:FindFirstChild("BackToPlaylists")
	if back then
		local label = detail and tostring(detail.name) or V.Txt("Back to playlists")
		back.Text = label
		local textWidth = game:GetService("TextService"):GetTextSize(label, back.TextSize, back.Font, Vector2.new(1000, 40)).X
		back.Size = UDim2.fromOffset(math.clamp(math.ceil(textWidth) + 50, 120, 380), back.Size.Y.Offset)
	end
	V.content.Position = UDim2.fromOffset(0, 0)
	V.content.Size = UDim2.fromScale(1, 1)
	V.UpdatePage(metrics, top, bottom)
	V.UpdateExtrasChrome()
end
function V.RevealContent()
	if not V.contentSurface then return end
	local running = Motion.channels[V.contentSurface] and Motion.channels[V.contentSurface].default
	Motion.Stop(V.contentSurface)
	if not running and not Motion.Reduced() then
		V.contentSurface.Position = V.contentRest + UDim2.fromOffset(0, 6)
	end
	Motion.To(V.contentSurface, {Position = V.contentRest}, Motion.tokens.tab)
end
function V.SelectTab(tab)
	local previous = V.state.tab
	-- Selection belongs to the emote list; leaving it ends selection mode.
	if tab ~= "emotes" and V.state.selecting then
		V.state.selecting = nil
		V.state.selected = {}
		V.RefreshBulkBar()
	end
	V.SyncTabTexts()
	V.state.tab = tab
	V.RefreshHUD()
	if previous ~= tab then
		V.HideTrends()
		V.ResetBrowseSearch()
		-- Coming from a non-list tab (friends, settings) the playlist cache is stale: the list must be rebuilt.
		if tab ~= "playlists" then V.playlistKey, V.playlistContent = nil, nil end
	end
	V.ContentLayout(false)
	V.UpdateBrowseChrome()
	if tab == "friends" then V.RenderFriends() elseif tab == "settings" then V.RenderSettings()
	elseif tab == "home" then V.RenderHome() else V.RefreshCards() end
	for id, b in pairs(V.tabButtons) do
		V.TintTab(b, id == tab)
	end
	-- The highlight glides to the new tab.
	if V.navSelection then
		local b = V.tabButtons[tab]
		if b then
			Motion.To(V.navSelection, {Position = b.Position, Size = b.Size}, Motion.tokens.tab, "inout")
		end
	end
	if tab == "playlists" and not V.playlistsLoading then
		V.playlistsLoading = true
		task.spawn(function()
			local ok = V.LoadPlaylists()
			V.playlistsLoading = false
			if not V.Alive() or V.state.tab ~= "playlists" then return end
			V.RefreshCards()
			if not ok then V.Notify(V.L.netFail, "") end
		end)
	end
	if previous ~= tab then V.RevealContent() end
end
function V.OpenPlaylist(list)
	V.state.playlistId = tostring(list.id)
	V.ResetBrowseSearch()
	V.RefreshCards()
	V.RevealContent()
end
function V.BackToPlaylists()
	V.state.playlistId = nil
	V.ResetBrowseSearch()
	V.RefreshCards()
	V.RevealContent()
end
function V.SetWindowVisible(visible, instant)
	if not V.window then return end
	V.HideTooltip()
	if visible and not V.window.Visible then V.RecoverWindow() end
	V.windowRequestedVisible = visible
	V.visibilityVersion = (V.visibilityVersion or 0) + 1
	local version = V.visibilityVersion
	V.window.Visible = true
	Motion.To(V.windowZoom, {
		Value = (visible or Motion.Reduced()) and 1 or .97
		}, visible and Motion.tokens.enter or Motion.tokens.exit, "out", "visibility", function()
			if V.visibilityVersion == version and not visible then V.window.Visible = false end
		end, instant)
end
-- Layer 2: animated navigation highlight, the clipped content surface and the playback progress bar.
-- rebuilding / wasVisible describe the menu before this build started.
function V.BuildMotionLayout(rebuilding, wasVisible)
	V.windowZoom = V.Make("NumberValue", {Name = "WindowZoom", Value = 1}, V.window)
	V.windowRequestedVisible = true
	V.UpdateScale()
	-- Selected tab: a raised tile behind it that glides to the new tab.
	local current = V.tabButtons[V.state.tab]
	V.navSelection = V.Make("Frame", {
		Name = "NavSelection", Position = current.Position, Size = current.Size,
		BackgroundColor3 = V.T.selection, BorderSizePixel = 0, ZIndex = 3
		}, V.rail)
	V.Round(V.navSelection, 14)
	V.Sheen(V.navSelection)
	-- The highlight above replaces the per-button background and marker.
	for _, b in pairs(V.tabButtons) do
		b.BackgroundTransparency = 1
	end
	V.contentSurface = V.Make("Frame", {ClipsDescendants = true, Name = "ContentSurface", BackgroundTransparency = 1}, V.window)
	V.content.Parent = V.contentSurface
	V.contentRest = nil
	V.UpdateBrowseChrome()
	local progress = V.Make("Frame", {
		Name = "Progress", Position = UDim2.fromOffset(0, 0), Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = V.T.progress, BorderSizePixel = 0, ClipsDescendants = true
		}, V.hud)
	V.progressFill = V.Make("Frame", {
		Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = V.T.text, BorderSizePixel = 0
		}, progress)
	V.playTime = V.Label(V.hud, "", 9, true)
	-- Right edge sits 10 px left of the speed button (it spans 160-204 from the bar's right edge), so the time never runs under it.
	V.playTime.Position = UDim2.new(1, -274, 0, 24)
	V.playTime.Size = UDim2.fromOffset(56, 18)
	V.playTime.TextXAlignment = Enum.TextXAlignment.Right
	V.SelectTab(V.state.tab)
	if rebuilding then
		V.SetWindowVisible(wasVisible, true)
	else
		V.windowZoom.Value = Motion.Reduced() and 1 or .97
		V.SetWindowVisible(true)
	end
end
local lastProgress = 0
track(RunService.Heartbeat:Connect(function()
	if not V.Alive() or not V.progressFill or not V.progressFill.Parent or os.clock() - lastProgress < .1 then return end
	lastProgress = os.clock()
	local tr = V.anim.track
	local length = tr and tr.Length or 0
	local position = tr and tr.TimePosition or 0
	V.progressFill.Size = UDim2.fromScale(length > 0 and math.clamp(position / length, 0, 1) or 0, 1)
	V.playTime.Text = length > 0 and string.format("%d:%02d", math.floor(position / 60), math.floor(position % 60)) or ""
end))
function V.Modal(title, build, options)
	V.ReturnPreviewWorld()
	if V.modal then V.modal:Destroy() end
	options = options or {}
	local width, height = options.width or 390, options.height or 390
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
	local fit = math.min(1, (viewport.X - 24) / width, (viewport.Y - 28) / height)
	-- On a phone dialogs use the same, smaller scale as the compact menu.
	if V.compact and V.scale then fit = math.min(fit, V.scale.Scale / math.max(V.windowZoom and V.windowZoom.Value or 1, .01)) end
	fit = fit * V.PopupScale()
	local shade = V.Make("TextButton", {
		Name = "Dialog", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(),
		BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20
		}, V.gui)
	local panel = V.Make("Frame", {
		ClipsDescendants = true, Name = "Panel", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
		Size = UDim2.fromOffset(width, height), BackgroundColor3 = V.T.bg, BorderSizePixel = 0, ZIndex = 21
		}, shade)
	V.Round(panel, 18)
	V.Stroke(panel, V.T.modalStroke)
	local zoom = V.Make("UIScale", {Scale = fit * (Motion.Reduced() and 1 or .96)}, panel)
	V.Make("UIPadding", {PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18), PaddingTop = UDim.new(0, 16)}, panel)
	V.Stack(panel, 10)
	local heading = V.Label(panel, title, 17)
	heading.Name = "ModalTitle"
	heading.Font = Enum.Font.GothamBold
	heading.Size = UDim2.new(1, 0, 0, 28)
	local closing = false
	shade.Destroying:Connect(function() if options.onClose then options.onClose() end end)
	local function close()
		if closing then return end
		closing = true
		if options.onClose then options.onClose() end
		Motion.To(zoom, {Scale = fit * (Motion.Reduced() and 1 or .96)}, Motion.tokens.exit)
		Motion.To(shade, {BackgroundTransparency = 1}, Motion.tokens.exit, "out", nil, function()
			if V.modal == shade then V.modal = nil end
			shade:Destroy()
		end)
	end
	build(panel, close)
	local cancelBtn = V.Button(panel, V.Txt("Cancel"), close, width - 36)
	cancelBtn.Name = "ModalCancel"
	for _, obj in ipairs(panel:GetDescendants()) do if obj:IsA("GuiObject") then obj.ZIndex = 22 end end
	V.modal = shade
	Motion.To(shade, {BackgroundTransparency = .4}, Motion.tokens.enter)
	Motion.To(zoom, {Scale = fit}, Motion.tokens.enter)
end
function V.Notify(title, body)
	if not V.gui then return end
	V.toastVersion = (V.toastVersion or 0) + 1
	local version = V.toastVersion
	local toast = V.toast
	if not toast or not toast.Parent then
		toast = V.Make("Frame", {
			ClipsDescendants = true, Name = "Toast", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -12),
			Size = UDim2.fromOffset(340, 76), BackgroundColor3 = V.T.overlay, BorderSizePixel = 0, ZIndex = 50
			}, V.gui)
		V.Round(toast, 14)
		V.Stroke(toast, V.T.modalStroke)
		if V.IsPhone() then V.Make("UIScale", {Name = "PhoneScale", Scale = V.PopupScale()}, toast) end
		local icon = V.Icon(toast, "info", 22, V.T.text)
		icon.Position = UDim2.fromOffset(14, 16)
		icon.ZIndex = 51
		local a = V.Label(toast, "", 14)
		a.Name = "Title"
		a.Position = UDim2.fromOffset(48, 10)
		a.Size = UDim2.new(1, -64, 0, 24)
		a.ZIndex = 51
		local b = V.Label(toast, "", 11, true)
		b.Name = "Body"
		b.Position = UDim2.fromOffset(48, 38)
		b.Size = UDim2.new(1, -64, 0, 24)
		b.ZIndex = 51
		V.toast = toast
	end
	toast.Size = UDim2.fromOffset(340, 76)
	toast.Title.Size = UDim2.new(1, -64, 0, 24)
	toast.Title.TextWrapped = false
	toast.Body.Position = UDim2.fromOffset(48, 38)
	toast.Body.Size = UDim2.new(1, -64, 0, 24)
	toast.Body.TextWrapped = false
	toast.Body.TextTruncate = Enum.TextTruncate.AtEnd
	toast.Title.Text = tostring(title)
	toast.Body.Text = tostring(body or "")
	if #toast.Body.Text > 45 or toast.Body.Text:find("\n", 1, true) then
		toast.Size = UDim2.fromOffset(380, 124)
		toast.Title.Size = UDim2.new(1, -64, 0, 38)
		toast.Title.TextWrapped = true
		toast.Body.Position = UDim2.fromOffset(48, 50)
		toast.Body.Size = UDim2.new(1, -64, 0, 62)
		toast.Body.TextWrapped = true
		toast.Body.TextTruncate = Enum.TextTruncate.None
	end
	Motion.To(toast, {Position = UDim2.new(1, -24, 1, -24)}, Motion.tokens.enter)
	task.delay(4, function()
		if V.toastVersion ~= version or not toast.Parent then return end
		Motion.To(toast, {Position = UDim2.new(1, -24, 1, -12)}, Motion.tokens.exit, "out", nil, function()
			if V.toastVersion == version then toast:Destroy() end
		end)
	end)
end

function V.ChooseTheme()
	V.Modal(V.L.theme, function(panel, close)
		local scroll = V.Make("ScrollingFrame", {
			Name = "ThemeChoices", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 390),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3,
			ScrollBarImageColor3 = V.T.dim
			}, panel)
		V.Stack(scroll, 8)
		for index, name in ipairs(V.ThemeOrder) do
			local theme = V.Themes[name]
			local button = V.Button(scroll, "", function()
				V.Settings.theme = name
				V.SaveData()
				close()
				V.BuildUI()
			end)
			button.Name = "Theme_" .. name
			button.LayoutOrder = index
			button.Size = UDim2.new(1, -6, 0, 68)
			button.BackgroundColor3 = theme.bg
			button:SetAttribute("Theme", name)
			V.Stroke(button, name == V.Settings.theme and theme.accent or theme.stroke)
			local title = V.Label(button, V.ThemeName(name), 15)
			title.TextColor3 = theme.text
			title.Position = UDim2.fromOffset(14, 8)
			title.Size = UDim2.new(1, -44, 0, 24)
			if name == V.Settings.theme then
				local check = V.Icon(button, "check", 18, theme.accent)
				check.Position = UDim2.new(1, -32, 0, 12)
			end
			local colors = V.ThemePalettes[name]
			for i = 1, 4 do
				local color = colors and V.Hex(colors[i]) or ({theme.bg, theme.raised, theme.dim, theme.accent})[i]
				local swatch = V.Make("Frame", {
					Name = "Swatch" .. i, Position = UDim2.new((i - 1) / 4, 14, 0, 40), Size = UDim2.new(.25, -18, 0, 14),
					BackgroundColor3 = color, BorderSizePixel = 0
					}, button)
				V.Round(swatch, 4)
			end
		end
		end, {width = 430, height = 500})
end

-- One draft-only selector shared by playlist creation and editing.
function V.CreateEmotePicker(parent, initialIds, height)
	local selected, order, known = {}, {}, {}
	local count = 0
	local page = 1
	local pageSize = 30
	local root = V.Make("Frame", {Name = "EmotePicker", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, height)}, parent)
	local search = V.Input(root, V.L.search)
	search.Name = "Search"
	local summary = V.Label(root, "", 12, true)
	summary.Name = "Summary"
	summary.Position = UDim2.fromOffset(0, 44)
	summary.Size = UDim2.new(1, -280, 0, 28)
	local choices = V.Make("ScrollingFrame", {
		Name = "Choices", Position = UDim2.fromOffset(0, 80), Size = UDim2.new(1, 0, 1, -120), BackgroundTransparency = 1,
		BorderSizePixel = 0, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3,
		ScrollBarImageColor3 = V.T.dim
		}, root)
	V.Stack(choices, 6)
	local footer = V.Label(root, "", 11, true)
	footer.Name = "Page"
	footer.Position = UDim2.new(0, 0, 1, -30)
	footer.Size = UDim2.new(1, -100, 0, 28)
	local controller = {}
	function controller.GetIds()
		local ids = {}
		for _, id in ipairs(order) do if selected[id] then ids[#ids + 1] = id end end
		return ids
	end
	local function add(id)
		id = tonumber(id)
		if not id or selected[id] then return false end
		if count >= 100 then return false end
		if not known[id] then
			order[#order + 1] = id
			known[id] = true
		end
		selected[id] = true
		count += 1
		return true
	end
	for _, id in ipairs(initialIds) do add(id) end
	local render
	local function bulk(ids)
		for _, id in ipairs(ids) do add(id) end
		page = 1
		choices.CanvasPosition = Vector2.zero
		render()
	end
	local favs = V.Button(root, V.L.fromFavs, function() bulk(V.Favorites) end, 132)
	favs.Size = UDim2.fromOffset(132, 28)
	favs.Position = UDim2.new(1, -272, 0, 44)
	local recent = V.Button(root, V.L.fromRecent, function() bulk(V.Recent) end, 132)
	recent.Size = UDim2.fromOffset(132, 28)
	recent.Position = UDim2.new(1, -134, 0, 44)
	render = function()
		if not root.Parent then return end
		local query = search.Text:lower()
		local items = {}
		local function append(e, chosen)
			if query == "" or e.name:lower():find(query, 1, true) or tostring(e.id):find(query, 1, true) then
				items[#items + 1] = {emote = e, selected = chosen}
			end
		end
		for _, id in ipairs(order) do if selected[id] then append(V.EmotesById[id] or {id = id, name = tostring(id)}, true) end end
		for _, e in ipairs(V.Emotes) do if not selected[e.id] then append(e, false) end end
		for _, id in ipairs(order) do
			if not selected[id] and not V.EmotesById[id] then append({id = id, name = tostring(id)}, false) end
		end
		local pages = math.max(1, math.ceil(#items / pageSize))
		page = math.clamp(page, 1, pages)
		V.Clear(choices)
		summary.Text = V.Txt("Selected: ") .. count .. " / 100"
		footer.Text = V.Txt("Page ") .. page .. " / " .. pages .. " · " .. #items .. V.Txt(" results")
		local layoutOrder = 0
		local group
		for index = (page - 1) * pageSize + 1, math.min(#items, page * pageSize) do
			local item = items[index]
			local e = item.emote
			if group ~= item.selected then
				group = item.selected
				layoutOrder += 1
				local heading = V.Section(choices, group and V.Txt("SELECTED EMOTES") or V.Txt("ALL EMOTES"))
				heading.LayoutOrder = layoutOrder
			end
			layoutOrder += 1
			local button = V.Button(choices, "", function()
				if selected[e.id] then
					selected[e.id] = nil
					count -= 1
				elseif not add(e.id) then
					V.Notify(V.Txt("Playlist full"), V.Txt("A playlist can contain up to 100 emotes."))
					return
				end
				render()
			end)
			button.Name = "Choice_" .. e.id
			button:SetAttribute("Selected", item.selected)
			button.LayoutOrder = layoutOrder
			button.Size = UDim2.new(1, -6, 0, 52)
			button.BackgroundColor3 = item.selected and V.T.selection or V.T.input
			V.Make("ImageLabel", {
				BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 5), Size = UDim2.fromOffset(42, 42),
				Image = "rbxthumb://type=Asset&id=" .. e.id .. "&w=150&h=150"
				}, button)
			local label = V.Label(button, e.name, 13)
			label.Position = UDim2.fromOffset(62, 14)
			label.Size = UDim2.new(1, -120, 0, 24)
			local check = V.Make("Frame", {
				Name = "Checkbox", Position = UDim2.new(1, -36, 0, 15), Size = UDim2.fromOffset(22, 22),
				BackgroundColor3 = item.selected and V.T.accent or V.T.bg, BorderSizePixel = 0
				}, button)
			V.Round(check, 6)
			V.Stroke(check, V.T.stroke)
			if item.selected then
				local icon = V.Icon(check, "check", 14, V.T.onAccent)
				icon.Position = UDim2.fromOffset(4, 4)
			end
			for _, obj in ipairs(button:GetDescendants()) do if obj:IsA("GuiObject") then obj.ZIndex = 22 end end
			button.ZIndex = 22
		end
		if #items == 0 then
			local empty = V.Section(choices, V.L.noResult)
			empty.LayoutOrder = 1
			empty.ZIndex = 22
		end
	end
	local prev = V.Action(root, "prev", function()
		page = math.max(1, page - 1)
		choices.CanvasPosition = Vector2.zero
		render()
		end, 28)
	prev.Name = "Previous"
	prev.Position = UDim2.new(1, -72, 1, -30)
	local nextPage = V.Action(root, "next", function()
		page += 1
		choices.CanvasPosition = Vector2.zero
		render()
		end, 28)
	nextPage.Name = "Next"
	nextPage.Position = UDim2.new(1, -34, 1, -30)
	search:GetPropertyChangedSignal("Text"):Connect(function()
		page = 1
		choices.CanvasPosition = Vector2.zero
		render()
	end)
	render()
	return controller
end

-- A cloud badge reflects acknowledged server state, never just a local file write.
V.Cloud = {
	registered = false, connected = false, confirmedSave = false, pending = 0, batches = 0, lastSuccess = 0,
	failedWrites = {}, attempted = false
}
V.DefineCopy("cloud", {
	title = "What's Vexro Cloud?", connected = "Saved to Cloud",
	checking = "Connecting…", saving = "Saving…", offline = "Offline",
	unsaved = "Not saved",
	body = "Vexro Cloud is the service behind your Vexro account. It stores your favorites, playlists and supported settings on our servers, linked to your Roblox account.\n\nConnect the same account on another phone or device to restore your saved data and pick up where you left off. Vexro Cloud also lets you connect with friends and play emotes in sync when you're in the same Roblox server.\n\nChanges are saved while you're connected to Vexro Cloud."
})
function V.CloudText() return V.CopyFor("cloud") end
function V.CloudState()
	local c = V.Cloud
	if not c.registered then return c.attempted and "offline" or "checking" end
	if not c.connected or os.clock() - c.lastSuccess > 30 then return "offline" end
	if c.batches > 0 or c.pending > 0 or (V.PendingWrites and next(V.PendingWrites)) then return "saving" end
	if next(c.failedWrites) or next(c.failedRequests or {}) or not c.confirmedSave then return "unsaved" end
	return "connected"
end
function V.RefreshCloudStatus()
	if not V.cloudLabel or not V.cloudLabel.Parent then return end
	local state = V.CloudState()
	V.cloudLabel.Text = V.CloudText()[state]
	V.cloudLabel.TextColor3 = state == "connected" and Color3.fromRGB(78, 201, 126) or V.T.dim
	V.cloudLabel:SetAttribute("CloudState", state)
	if V.cloudIndicator and V.cloudIndicator.Parent then
		local success = state == "connected"
		V.cloudIndicator.Check.Visible = success
		V.cloudIndicator.Cross.Visible = not success
		local color = success and Color3.fromRGB(78, 201, 126)
			or ((state == "offline" or state == "unsaved") and Color3.fromRGB(220, 95, 95) or V.T.dim)
		for _, line in ipairs(V.cloudIndicator:GetDescendants()) do
			if line:IsA("Frame") and line.Name == "Line" then line.BackgroundColor3 = color end
		end
		V.cloudIndicator:SetAttribute("CloudState", state)
	end
end
local writes = {
	['/emote/settings'] = true, ['/emote/keybinds'] = true, ['/emote/favorite'] = true, ['/emote/history/add'] = true,
	['/emote/playlist/save'] = true, ['/emote/playlist/delete'] = true, ['/emote/playlist/share'] = true,
	['/emote/playlist/favorite'] = true
}
function V.ObserveCloudResponse(method, endpoint, data, status)
	local c = V.Cloud
	local route = endpoint:match("^[^?]+")
	c.attempted = true
	local ok = type(data) == "table" and data.ok == true and status >= 200 and status < 300
	if ok then
		c.connected = true
		c.lastSuccess = os.clock()
	elseif status == 0 or status == 401 or status == 403 or status >= 500 then c.connected = false end
	if status == 401 or status == 403 then c.registered = false end
	if route == "/auth/init" then
		c.registered = ok and type(data.player) == "table" and tonumber(data.player.userId) == player.UserId
		if c.registered then c.confirmedSave = true end
	end
	if method == "POST" and writes[route] and not V.IsPlaylistPolicyRejection(data, status)
		and not (type(data) == "table" and data.error == "repeated_emote") then
		c.failedWrites[route] = not ok and true or nil
		if ok then
			c.confirmedSave = true
			c.lastSavedAt = os.time()
			if not next(c.failedWrites) then c.lastError = nil end
		else c.lastError = V.Txt("A save did not complete. You can retry it.") end
	end
	V.RefreshCloudStatus()
end
function V.Api(method, endpoint, body)
	local route = endpoint:match("^[^?]+")
	local saving = method == "POST" and writes[route]
	if saving then
		V.Cloud.pending += 1
		V.RefreshCloudStatus()
	end
	local data, status = V.RequestApi(method, endpoint, body)
	if saving and not V.IsPlaylistPolicyRejection(data, status) and not (data and data.error == "repeated_emote") then
		V.Cloud.failedRequests = V.Cloud.failedRequests or {}
		local key = route .. ":" .. tostring(body and (body.emoteId or body.playlistId or (body.playlist and body.playlist.id)) or "")
		if data and data.ok and (status or 0) >= 200 and status < 300 then
			V.Cloud.failedRequests[key] = nil
		else
			local count = 0
			for _ in pairs(V.Cloud.failedRequests) do count += 1 end
			if count < 100 or V.Cloud.failedRequests[key] then
				local copy = {}
				for k, v in pairs(body or {}) do if k ~= "token" and k ~= "userId" then copy[k] = v end end
				V.Cloud.failedRequests[key] = {route = route, body = copy}
			end
		end
	end
	if saving then V.Cloud.pending -= 1 end
	V.ObserveCloudResponse(method, endpoint, data, status or 0)
	return data, status
end
function V.BeginCloudSave()
	V.Cloud.batches += 1
	V.RefreshCloudStatus()
end
function V.EndCloudSave(ok)
	V.Cloud.batches = math.max(0, V.Cloud.batches - 1)
	V.Cloud.failedWrites.batch = not ok and true or nil
	V.RefreshCloudStatus()
end
function V.ShowCloudInfo()
	local copy = V.CloudText()
	V.Modal(copy.title, function(panel)
		local scroll = V.Make("ScrollingFrame", {
			Name = "CloudExplanation", Size = UDim2.new(1, 0, 0, 300), BackgroundTransparency = 1, BorderSizePixel = 0,
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3,
			ScrollBarImageColor3 = V.T.dim
			}, panel)
		local body = V.Label(scroll, copy.body, 14)
		body.Name = "Body"
		body.Size = UDim2.new(1, -12, 0, 0)
		body.AutomaticSize = Enum.AutomaticSize.Y
		body.TextWrapped = true
		body.TextTruncate = Enum.TextTruncate.None
		body.TextYAlignment = Enum.TextYAlignment.Top
		body.LineHeight = 1.2
		end, {width = 500, height = 430})
end
-- Layer 3: live users and Vexro Cloud status in the top bar.
function V.BuildCloudStatus()
	local bar = V.topBar
	V.stats.Text = "@" .. player.Name
	V.BuildUsageCard(bar)
	V.OnStats()
	-- The Vexro Cloud state is shown in Settings (Vexro Cloud row); the bar stays uncluttered.
	V.cloudLabel = nil
	V.cloudIndicator = nil
	V.LayoutTopBar()
	V.RefreshCloudStatus()
	V.AttachChromeTooltips()
end
-- Every icon-only control in the top bar and the playback bar says what it does on hover.
function V.AttachChromeTooltips()
	local bar = V.topBar
	if not bar then return end
	V.Tooltip(bar:FindFirstChild("PreviewToggle"), function()
		return V.SidePanelsShown() and V.Txt("Hide character preview") or V.Txt("Show character preview")
	end)
	V.Tooltip(bar:FindFirstChild("RequestFeature"), function() return V.Txt("Request a feature") end)
	V.Tooltip(bar:FindFirstChild("SizeButton"), function()
		return V.Txt("Interface size") .. "  ·  " .. math.floor(V.CurrentInterfaceScale() * 100 + .5) .. "%"
	end)
	V.Tooltip(bar:FindFirstChild("MinimizeMenu"), function()
		return V.Txt("Minimize") .. "  ·  " .. V.KeyLabel(V.MenuKeyName())
	end)
	V.Tooltip(bar:FindFirstChild("CloseMenu"), function() return V.Txt("Close Vexro") end)
	V.Tooltip(bar:FindFirstChild("ActiveUsage"), function()
		local peak = V.activeUsagePeak and V.activeUsagePeak.Text or ""
		return V.UsingVexroText() .. (peak ~= "" and ("  ·  " .. peak) or "")
	end)
	V.Tooltip(V.copyAction, function()
		return V.L.copyEmote .. "  ·  " .. (V.Settings.copyEmoteEnabled and V.Txt("On") or V.Txt("Off"))
	end)
	if V.hud then
		V.Tooltip(V.hudSpeed, function() return V.L.speed end)
		V.Tooltip(V.pauseButton, function()
			return V.state.current and (V.state.paused and V.Txt("Resume") or V.Txt("Pause")) or V.L.random
		end)
		V.Tooltip(V.hud:FindFirstChild("stop"), function() return V.Txt("Stop") .. "  ·  " .. V.KeyLabel(V.Keybinds.CancelEmote or "X") end)
		V.Tooltip(V.hudLoop, function() return V.L.loop .. "  ·  " .. (V.Settings.loopEmote and V.Txt("On") or V.Txt("Off")) end)
	end
end
-- Live users card: pulsing dot, the count (counts up when it changes) and the all-time peak.
local LIVE_GREEN = Color3.fromRGB(78, 201, 126)
local function validCount(value)
	local n = tonumber(value)
	return n and n == n and n >= 0 and n < math.huge and math.floor(n) or nil
end
-- A pill in the top bar: pulsing dot, live count (counts up when it changes) and the all-time peak.
function V.BuildUsageCard(bar)
	local card = V.Make("Frame", {
		Name = "ActiveUsage", Size = UDim2.fromOffset(70, 34), ZIndex = 3,
		BackgroundColor3 = V.T.raised, BackgroundTransparency = .4, BorderSizePixel = 0
		}, bar)
	V.Round(card, 17)
	V.Stroke(card)
	local ring = V.Make("Frame", {
		Name = "PulseRing", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromOffset(16, 17),
		Size = UDim2.fromOffset(8, 8), BackgroundColor3 = LIVE_GREEN, BackgroundTransparency = .6, BorderSizePixel = 0
		}, card)
	V.Round(ring, 10)
	local dot = V.Make("Frame", {
		Name = "LiveDot", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromOffset(16, 17),
		Size = UDim2.fromOffset(8, 8), BackgroundColor3 = LIVE_GREEN, BorderSizePixel = 0
		}, card)
	V.Round(dot, 10)
	-- The caption is kept (other code refreshes its text) but the pill only shows the numbers.
	local caption = V.Label(card, V.UsingVexroText(), 12)
	caption.Name = "Caption"
	caption.Visible = false
	V.activeUsageCount = V.Label(card, "—", 14)
	V.activeUsageCount.Name = "Count"
	V.activeUsageCount.Font = Enum.Font.GothamBold
	V.activeUsageCount.Position = UDim2.fromOffset(27, 0)
	V.activeUsageCount.Size = UDim2.new(1, -33, 0, 34)
	V.activeUsageCount.TextSize = 13
	-- The peak stays on the card for the code that updates it; the pill has room for the live number only.
	V.activeUsagePeak = V.Label(card, "", 10, true)
	V.activeUsagePeak.Name = "Peak"
	V.activeUsagePeak.Visible = false
	V.usageShown = nil
	V.usageAnim = nil
end
V.OnStats = function()
	if V.stats then V.stats.Text = "@" .. player.Name end
	if not (V.activeUsageCount and V.activeUsageCount.Parent) then return end
	local count, peak = validCount(V.state.active), validCount(V.state.peakActive)
	if peak and count then peak = math.max(peak, count) end
	V.activeUsagePeak.Text = peak and (V.Txt("Peak") .. " " .. tostring(peak)) or ""
	if not count then
		V.activeUsageCount.Text = "—"
		return
	end
	local from = V.usageShown
	if not from or from == count or (V.Motion and V.Motion.Reduced()) then
		V.usageShown = count
		V.activeUsageCount.Text = tostring(count)
		return
	end
	V.usageAnim = {from = from, to = count, start = os.clock()}
end
track(RunService.Heartbeat:Connect(function()
	local card = V.activeUsageCount and V.activeUsageCount.Parent
	if not card or not (V.window and V.window.Visible) then return end
	local ring = card:FindFirstChild("PulseRing")
	if ring then
		local still = V.Motion and V.Motion.Reduced()
		local t = still and 0 or (os.clock() % 1.6) / 1.6
		ring.Size = UDim2.fromOffset(8 + 12 * t, 8 + 12 * t)
		ring.BackgroundTransparency = still and 1 or (.45 + .55 * t)
	end
	local anim = V.usageAnim
	if anim then
		local p = math.clamp((os.clock() - anim.start) / .6, 0, 1)
		local eased = 1 - (1 - p) ^ 3
		V.usageShown = math.floor(anim.from + (anim.to - anim.from) * eased + .5)
		V.activeUsageCount.Text = tostring(V.usageShown)
		if p >= 1 then V.usageAnim = nil end
	end
end))
local cloudTick = 0
track(RunService.Heartbeat:Connect(function()
	if os.clock() - cloudTick >= .5 then
		cloudTick = os.clock()
		V.RefreshCloudStatus()
	end
end))

-- An isolated WorldModel: preview tracks never touch the live character or cloud playback.
V.Preview = {speed = 1, loop = true, paused = false, request = 0, avatarVersion = 0, cache = {}, yaw = 0}
V.DefineCopy("preview", {
	title = "Character preview", idle = "Choose an emote to preview",
	hint = "Preview only — your in-game character stays unchanged.", unavailable = "Your character is not ready yet.",
	failed = "This emote could not be previewed."
})
function V.PreviewText() return V.CopyFor("preview") end
function V.RefreshPreviewControls()
	local p = V.Preview
	if p.onChange then p.onChange() end
	if not V.previewPanel or not V.previewPanel.Parent then return end
	local title = V.previewPanel:FindFirstChild("PreviewTitle")
	if title then title.Text = V.PreviewText().title end
	V.previewName.Text = p.name or V.PreviewText().idle
	V.previewHint.Text = p.loading and V.L.loading or V.PreviewText().hint
	V.previewSpeed.Text = string.format("%gx", p.speed)
	V.previewLoop.Text = V.L.loop
	V.previewLoop.BackgroundColor3 = p.loop and V.T.accent or V.T.raised
	V.previewLoop.TextColor3 = p.loop and V.T.onAccent or V.T.text
	for _, obj in ipairs(V.previewPause:GetChildren()) do if obj.Name == "Icon" then obj:Destroy() end end
	local icon = V.Shape(V.previewPause, p.track and p.track.IsPlaying and not p.paused and "pause" or "play", 20, V.T.onAccent)
	icon.Position = UDim2.fromOffset(12, 12)
end
function V.StopPreview()
	local p = V.Preview
	p.request += 1
	if p.track then
		pcall(function()
			p.track:Stop(.1)
			p.track:Destroy()
		end)
	end
	p.track = nil
	p.id = nil
	p.name = nil
	p.paused = false
	p.loading = false
	p.seekInput = nil
	V.RefreshPreviewControls()
end
function V.SetPreviewPaused(paused)
	local p = V.Preview
	p.paused = paused
	if p.track then pcall(function() p.track:AdjustSpeed(paused and 0 or p.speed) end) end
	V.RefreshPreviewControls()
end
function V.SetPreviewSpeed(speed)
	local p = V.Preview
	p.speed = math.clamp(speed, .25, 3)
	if p.track and not p.paused then pcall(function() p.track:AdjustSpeed(p.speed) end) end
	V.RefreshPreviewControls()
end
function V.PreviewCamera()
	local p = V.Preview
	if not p.model or not p.model.Parent or not p.camera then return end
	local cf, size = p.model:GetBoundingBox()
	local center = cf.Position
	local tangent = math.tan(math.rad(p.camera.FieldOfView * .5))
	local distance = math.max(size.Y / (2 * tangent), size.X / (2 * tangent * (256 / 350))) * 1.35 * (p.zoom or 1)
	local pitch = p.pitch or 0
	p.camera.CFrame = CFrame.lookAt(center + Vector3.new(math.sin(p.yaw) * math.cos(pitch) * distance, math.sin(pitch) * distance + size.Y * .035, -math.cos(p.yaw) * math.cos(pitch) * distance), center)
end
function V.RefreshPreviewAvatar(resumeId, resumeName, resumePaused)
	local p = V.Preview
	p.avatarVersion += 1
	local version = p.avatarVersion
	V.StopPreview()
	if p.model then
		p.model:Destroy()
		p.model = nil
	end
	if p.idleTrack then
		pcall(function()
			p.idleTrack:Stop(0)
			p.idleTrack:Destroy()
		end)
		p.idleTrack = nil
	end
	p.animator = nil
	local character = player.Character
	if not character or not p.world or not p.world.Parent then return end
	local archivable = character.Archivable
	character.Archivable = true
	local ok, clone = pcall(function() return character:Clone() end)
	character.Archivable = archivable
	if not ok or not clone then return end
	local idle = character:FindFirstChild("Animate")
	idle = idle and idle:FindFirstChild("idle")
	idle = idle and idle:FindFirstChildWhichIsA("Animation", true)
	local idleId = idle and idle.AnimationId
	for _, obj in ipairs(clone:GetDescendants()) do
		if obj:IsA("LuaSourceContainer") or obj:IsA("Tool") or obj:IsA("BillboardGui") or obj:IsA("SurfaceGui")
			or obj:IsA("Sound") or obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") then
			obj:Destroy()
		elseif obj:IsA("BasePart") then
			obj.Anchored = false
			obj.CanCollide = false
			obj.CanTouch = false
			obj.CanQuery = false
		elseif obj:IsA("Motor6D") then
			obj.Transform = CFrame.new()
		end
	end
	for _, obj in ipairs(clone:GetDescendants()) do
		if obj:IsA("JointInstance")
			and ((obj.Part0 and not obj.Part0:IsDescendantOf(clone)) or (obj.Part1 and not obj.Part1:IsDescendantOf(clone))) then
			obj:Destroy()
		end
	end
	if not V.Alive() or p.avatarVersion ~= version or not p.world.Parent then
		clone:Destroy()
		return
	end
	local root = clone:FindFirstChild("HumanoidRootPart")
	if root then root.Anchored = true end
	local humanoid = clone:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		clone:Destroy()
		return
	end
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.AutoRotate = false
	clone.Name = "PreviewCharacter"
	clone.Parent = p.world
	clone:PivotTo(CFrame.new())
	p.model = clone
	p.animator = humanoid:FindFirstChildOfClass("Animator") or V.Make("Animator", {}, humanoid)
	V.PreviewCamera()
	if idleId and idleId ~= "" then
		local anim = V.Make("Animation", {AnimationId = idleId}, clone)
		pcall(function()
			p.idleTrack = p.animator:LoadAnimation(anim)
			p.idleTrack.Priority = Enum.AnimationPriority.Idle
			p.idleTrack.Looped = true
			p.idleTrack:Play(.1)
		end)
	end
	if resumeId then
		V.PreviewEmote(resumeId, resumeName)
		V.SetPreviewPaused(resumePaused == true)
	end
end
function V.ResolvePreviewAnimation(id)
	local p = V.Preview
	if p.cache[id] then return p.cache[id] end
	local animation = Instance.new("Animation")
	animation.AnimationId = "rbxassetid://" .. id
	local ok, objects = pcall(function() return game:GetObjects("rbxassetid://" .. id) end)
	if ok and objects then
		for _, obj in ipairs(objects) do
			local found = obj:IsA("Animation") and obj or obj:FindFirstChildWhichIsA("Animation", true)
			if found then animation.AnimationId = found.AnimationId end
			obj:Destroy()
		end
	end
	if not V.Alive() then
		animation:Destroy()
		return animation
	end
	p.cache[id] = animation
	return animation
end
function V.PreviewEmote(id, name)
	id = tonumber(id)
	if not id then return end
	-- Previewing opens the side panel if it was closed.
	if not V.compact and V.SetSidePanels and not V.SidePanelsShown() then V.SetSidePanels(true) end
	local p = V.Preview
	if not p.animator or not p.model or not p.model.Parent then V.RefreshPreviewAvatar() end
	if not p.animator then
		V.Notify(V.PreviewText().title, V.PreviewText().unavailable)
		return
	end
	local isR6 = V.IsR6(p.model:FindFirstChildOfClass("Humanoid"))
	V.StopPreview()
	p.id = id
	p.name = name or (V.EmotesById[id] and V.EmotesById[id].name) or tostring(id)
	p.loading = true
	local requestId = p.request
	local animator = p.animator
	V.RefreshPreviewControls()
	task.spawn(function()
		local animation
		if isR6 then animation = V.GetR6Animation(id) else animation = V.ResolvePreviewAnimation(id) end
		if not V.Alive() or requestId ~= p.request or animator ~= p.animator then return end
		if not animation then
			V.StopPreview()
			V.Notify(V.PreviewText().title, V.PreviewText().failed)
			return
		end
		local ok, tr = pcall(function()
			local track = animator:LoadAnimation(animation)
			track.Priority = Enum.AnimationPriority.Action4
			track.Looped = p.loop
			track:Play(.1)
			track:AdjustSpeed(p.paused and 0 or p.speed)
			return track
		end)
		if not ok or not tr then
			if requestId == p.request then
				V.StopPreview()
				V.Notify(V.PreviewText().title, V.PreviewText().failed)
			end
			return
		end
		if requestId ~= p.request then
			tr:Stop(0)
			tr:Destroy()
			return
		end
		p.track = tr
		p.loading = false
		tr.Stopped:Connect(function() if p.track == tr then V.RefreshPreviewControls() end end)
		V.RefreshPreviewControls()
	end)
end
function V.CleanupPreview()
	local p = V.Preview
	p.avatarVersion += 1
	V.StopPreview()
	if p.idleTrack then
		pcall(function()
			p.idleTrack:Stop(0)
			p.idleTrack:Destroy()
		end)
		p.idleTrack = nil
	end
	if p.model then
		p.model:Destroy()
		p.model = nil
	end
	for _, animation in pairs(p.cache) do animation:Destroy() end
	p.cache = {}
	p.animator = nil
end
-- Layer 4: character preview next to the window. The arguments resume what the old preview was playing.
function V.BuildPreviewPanel(oldId, oldName, oldPaused)
	local p = V.Preview
	V.previewPanel = V.Make("Frame", {
		ClipsDescendants = true, Name = "CharacterPreview", Size = UDim2.fromOffset(V.Layout.sideWidth, V.Layout.previewHeight),
		BackgroundColor3 = V.T.bg, BorderSizePixel = 0
		}, V.gui)
	V.Round(V.previewPanel, 16)
	V.Stroke(V.previewPanel)
	V.previewScale = V.Make("UIScale", {}, V.previewPanel)
	local title = V.Label(V.previewPanel, V.PreviewText().title, 17)
	title.Name = "PreviewTitle"
	title.Font = Enum.Font.GothamMedium
	title.Position = UDim2.fromOffset(16, 14)
	title.Size = UDim2.new(1, -32, 0, 26)
	local username = V.Label(V.previewPanel, player.DisplayName, 11, true)
	username.Position = UDim2.fromOffset(16, 42)
	username.Size = UDim2.new(1, -32, 0, 20)
	V.previewViewport = V.Make("ViewportFrame", {
		Name = "AvatarViewport", Position = UDim2.fromOffset(12, 68), Size = UDim2.fromOffset(256, 350),
		BackgroundColor3 = V.T.art, BorderSizePixel = 0, Ambient = Color3.fromRGB(190, 190, 190),
		LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-1, -1, -1)
		}, V.previewPanel)
	V.Round(V.previewViewport, 12)
	p.world = V.Make("WorldModel", {Name = "PreviewWorld"}, V.previewViewport)
	p.camera = V.Make("Camera", {Name = "PreviewCamera", FieldOfView = 35}, V.previewViewport)
	V.previewViewport.CurrentCamera = p.camera
	V.previewName = V.Label(V.previewPanel, "", 13)
	V.previewName.Position = UDim2.fromOffset(16, 430)
	V.previewName.Size = UDim2.new(1, -32, 0, 24)
	V.previewHint = V.Label(V.previewPanel, "", 11, true)
	V.previewHint.Position = UDim2.fromOffset(16, 457)
	V.previewHint.Size = UDim2.new(1, -32, 0, 34)
	V.previewHint.TextWrapped = true
	V.previewSeek = V.Button(V.previewPanel, "", function() end, 248)
	V.previewSeek.Name = "PreviewSeek"
	V.previewSeek.Position = UDim2.fromOffset(16, 495)
	V.previewSeek.Size = UDim2.fromOffset(248, 14)
	V.previewSeek.BackgroundTransparency = 1
	local progress = V.Make("Frame", {
		Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = V.T.progress,
		BorderSizePixel = 0
		}, V.previewSeek)
	V.previewFill = V.Make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = V.T.accent, BorderSizePixel = 0}, progress)
	V.previewPause = V.Button(V.previewPanel, "", function()
		if p.track and p.track.IsPlaying then
			V.SetPreviewPaused(not p.paused)
		elseif p.id then V.PreviewEmote(p.id, p.name) end
		end, 44)
	V.previewPause.Name = "PreviewPlayPause"
	V.previewPause.Position = UDim2.fromOffset(16, 524)
	V.previewPause.Size = UDim2.fromOffset(44, 44)
	V.previewPause.BackgroundColor3 = V.T.accent
	local stop = V.Action(V.previewPanel, "stop", V.StopPreview, 36)
	stop.Name = "PreviewStop"
	stop.Position = UDim2.fromOffset(68, 528)
	V.previewSpeed = V.Button(V.previewPanel, "1x", function() V.SetPreviewSpeed(p.speed >= 2 and .5 or p.speed + .25) end, 52)
	V.previewSpeed.Name = "PreviewSpeed"
	V.previewSpeed.Position = UDim2.fromOffset(110, 529)
	V.previewLoop = V.IconButton(V.previewPanel, "loop", V.L.loop, function()
		p.loop = not p.loop
		if p.track then p.track.Looped = p.loop end
		V.RefreshPreviewControls()
		end, 94)
	V.previewLoop.Name = "PreviewLoop"
	V.previewLoop.Position = UDim2.fromOffset(170, 529)
	local function seek(input)
		if not p.track or p.track.Length <= 0 then return end
		local ratio = math.clamp((input.Position.X - V.previewSeek.AbsolutePosition.X) / V.previewSeek.AbsoluteSize.X, 0, 1)
		p.track.TimePosition = ratio * p.track.Length
	end
	V.previewSeek.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			p.seekInput = input
			seek(input)
		end
	end)
	p.seek = seek
	V.UpdateScale()
	V.RefreshPreviewAvatar(oldId, oldName, oldPaused)
	V.RefreshPreviewControls()
end
track(UserInputService.InputChanged:Connect(function(input)
	local p = V.Preview
	if p.seekInput and p.seek and (input == p.seekInput or input.UserInputType == Enum.UserInputType.MouseMovement) then p.seek(input) end
end))
track(UserInputService.InputEnded:Connect(function(input) if input == V.Preview.seekInput then V.Preview.seekInput = nil end end))
track(player.CharacterAdded:Connect(function() task.delay(.6, function() if V.Alive() then V.RefreshPreviewAvatar() end end) end))
track(player.CharacterAppearanceLoaded:Connect(function() if V.Alive() then V.RefreshPreviewAvatar() end end))
local previewTick = 0
track(RunService.Heartbeat:Connect(function()
	if not V.Alive() or not V.previewFill or not V.previewFill.Parent or os.clock() - previewTick < .1 then return end
	previewTick = os.clock()
	local tr = V.Preview.track
	V.previewFill.Size = UDim2.fromScale(tr and tr.Length > 0 and math.clamp(tr.TimePosition / tr.Length, 0, 1) or 0, 1)
end))

-- Local feedback mirrors the authoritative server history limit.
V.DefineCopy("protection", {
	blocked = "This key is reserved for movement. Choose a key other than WASD or the arrow keys.",
	title = "Playback was not saved to Vexro Cloud",
	repeatBody = "You're starting the same emote too often in a row. Wait %d seconds before trying again."
})
function V.ProtectionText() return V.CopyFor("protection") end
function V.IsMovementKey(key)
	return ({w = true, a = true, s = true, d = true, up = true, down = true, left = true, right = true})[tostring(key):lower()] == true
end
function V.WarnRepeatedEmote(waitSeconds)
	local clock = os.clock()
	if V.lastRepeatWarning and clock - V.lastRepeatWarning < 4 then return end
	V.lastRepeatWarning = clock
	local copy = V.ProtectionText()
	V.Notify(copy.title, string.format(copy.repeatBody, math.max(1, math.ceil(waitSeconds or 10))))
	if V.toast and V.toast.Parent then
		V.toast.Size = UDim2.fromOffset(380, 140)
		V.toast.Title.Size = UDim2.new(1, -64, 0, 44)
		V.toast.Title.TextWrapped = true
		V.toast.Body.Position = UDim2.fromOffset(48, 58)
		V.toast.Body.Size = UDim2.new(1, -64, 0, 68)
		V.toast.Body.TextWrapped = true
		V.toast.Body.TextTruncate = Enum.TextTruncate.None
	end
end
function V.AllowEmoteStart(id, clock)
	clock = clock or os.clock()
	local guard = V.repeatGuard
	if not guard or guard.id ~= tostring(id) then
		guard = {id = tostring(id), times = {}}
		V.repeatGuard = guard
	end
	while guard.times[1] and clock - guard.times[1] >= 10 do table.remove(guard.times, 1) end
	if #guard.times >= 3 then
		V.WarnRepeatedEmote(10 - (clock - guard.times[1]))
		return false
	end
	guard.times[#guard.times + 1] = clock
	return true
end

-- Camera-aligned glass geometry supplies depth only underneath the panels.
-- Near-field DOF blurs that geometry; FarIntensity=0 keeps the world beyond it sharp.
V.Glass = {}
function V.CleanupGlass()
	local g = V.Glass
	if g.connection then g.connection:Disconnect() end
	if g.effect then g.effect:Destroy() end
	if g.folder then g.folder:Destroy() end
	V.Glass = {}
end
function V.StartGlass()
	V.CleanupGlass()
	if V.Settings.theme ~= "DarkGlass" then return end
	local g = V.Glass
	g.folder = Instance.new("Folder")
	g.folder.Name = "VexroPanelGlass"
	g.effect = Instance.new("DepthOfFieldEffect")
	g.effect.Name = "VexroPanelDepthBlur"
	g.effect.FarIntensity = 0
	g.effect.NearIntensity = 1
	g.effect.FocusDistance = 1
	g.effect.InFocusRadius = .1
	g.effect.Enabled = false
	g.panels = {}
	for _, panel in ipairs({V.window, V.previewPanel, V.chatPanel}) do
		local part = Instance.new("Part")
		part.Name = "PanelGlass"
		part.Material = Enum.Material.Glass
		part.Color = Color3.new(0, 0, 0)
		part.Transparency = .99
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = false
		part.Locked = true
		part.Size = Vector3.new(1, 1, .001)
		part.Parent = g.folder
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Brick
		mesh.Scale = Vector3.new(1, 1, 0)
		mesh.Offset = Vector3.new(0, 0, -.000001)
		mesh.Parent = part
		g.panels[#g.panels + 1] = {panel = panel, part = part, mesh = mesh}
	end
	local function update()
		if V.Glass ~= g then return end
		if not V.Alive() then
			V.CleanupGlass()
			return
		end
		local camera = workspace.CurrentCamera
		if not camera then
			g.effect.Enabled = false
			return
		end
		local attached = pcall(function()
			if g.folder.Parent ~= camera then g.folder.Parent = camera end
			if g.effect.Parent ~= camera then g.effect.Parent = camera end
		end)
		if not attached then return end
		local guiInset = Vector2.zero
		if V.gui and V.gui.IgnoreGuiInset then guiInset = game:GetService("GuiService"):GetGuiInset() end
		local any = false
		for _, entry in ipairs(g.panels) do
			local panel, part = entry.panel, entry.part
			local visible = V.gui and V.gui.Enabled and panel.Parent and panel.Visible and panel.AbsoluteSize.X > 2
			part.Transparency = visible and .99 or 1
			if visible then
				any = true
				local inset = math.min(12, math.min(panel.AbsoluteSize.X, panel.AbsoluteSize.Y) * .025)
				local pos = panel.AbsolutePosition + guiInset + Vector2.new(inset, inset)
				-- Compensate the Roblox top-bar inset when projecting this fullscreen GUI.
				local size = panel.AbsoluteSize - Vector2.new(inset * 2, inset * 2)
				local a = camera:ViewportPointToRay(pos.X, pos.Y, .002).Origin
				local b = camera:ViewportPointToRay(pos.X + size.X, pos.Y, .002).Origin
				local c = camera:ViewportPointToRay(pos.X + size.X, pos.Y + size.Y, .002).Origin
				part.CFrame = CFrame.fromMatrix((a + c) * .5, camera.CFrame.XVector, camera.CFrame.YVector, camera.CFrame.ZVector)
				entry.mesh.Scale = Vector3.new((b - a).Magnitude, (b - c).Magnitude, 0)
			end
		end
		g.effect.Enabled = any
	end
	g.connection = RunService.RenderStepped:Connect(update)
	update()
end
-- A settings / list row (more see-through in the Dark Glass theme).
function V.Row(parent, height)
	local row = V.Make("Frame", {BackgroundColor3 = V.T.panel, BorderSizePixel = 0, Size = UDim2.new(1, -2, 0, height or 58)}, parent)
	V.Round(row, 12)
	if V.Settings.theme == "DarkGlass" then row.BackgroundTransparency = .3 end
	return row
end
-- Layer 5: transparency for the Dark Glass theme.
function V.ApplyGlassTheme()
	if V.Settings.theme == "DarkGlass" then
		V.window.BackgroundTransparency = .42
		V.search.BackgroundTransparency = .3
		V.hud.BackgroundTransparency = .3
		if V.previewPanel then V.previewPanel.BackgroundTransparency = .42 end
		V.StartGlass()
	end
end

-- A standalone launcher below the avatar preview; chat starts only on click.
function V.RefreshChatTexts()
	local panel = V.chatPanel
	if not panel or not panel.Parent then return end
	panel.Description.Text = V.Txt("Open chat with Discord-style channels.")
	local button = panel.ExecuteChat
	button.Text = button:GetAttribute("Busy") and V.Txt("Loading…") or V.Txt("Execute")
end
function V.ExecuteChat(button)
	local loader = loadstring or load
	if type(loader) ~= "function" then
		V.Notify("Vexro Chat", V.Txt("This executor cannot launch scripts."))
		return
	end
	button.Text = V.Txt("Loading…")
	local function fail()
		if button.Parent then button.Text = V.Txt("Execute") end
		V.Notify("Vexro Chat", V.Txt("Couldn't launch chat. Check your connection and try again."))
	end
	local fetched, source = V.Try("chat.download", V.FetchSite, "/vexrochat.lua")
	if not fetched or type(source) ~= "string" then
		fail()
		return
	end
	local compiled, chunk, compileError = V.Try("chat.compile", loader, source, "VexroChat")
	if not compiled or type(chunk) ~= "function" then
		V.ReportError("chat.compile", compileError or chunk)
		fail()
		return
	end
	local ok = V.Try("chat.run", chunk)
	if not ok then
		fail()
		return
	end
	if button.Parent then button.Text = V.Txt("Execute") end
end
-- Builds (or rebuilds, e.g. after a theme change) the whole menu. See MENU BUILD above for the layers.
function V.BuildUI()
	-- Take down what the previous build left running. The preview's emote is resumed in the new panel.
	V.chatPanel = nil
	V.chatScale = nil
	V.CleanupGlass()
	local p = V.Preview
	local resumeId, resumeName, resumePaused = p.id, p.name, p.paused
	V.StopPreview()
	V.previewPanel = nil
	V.previewScale = nil
	V.windowZoom = nil
	local rebuilding = V.window and V.window.Parent ~= nil
	local wasVisible = V.windowRequestedVisible ~= false
	Motion.Clear()
	V.contentSurface = nil
	V.navSelection = nil
	V.navMarker = nil

	V.BuildWindow()
	V.BuildMotionLayout(rebuilding, wasVisible)
	V.BuildCloudStatus()
	V.BuildPreviewPanel(resumeId, resumeName, resumePaused)
	V.ApplyGlassTheme()
	V.BuildChatLauncher()
	V.BuildExtras()
	V.BuildMobileQuickUI()
	-- Places the browse chrome for the current layout (desktop and phone use the same metrics code).
	V.ApplyCompactLayout()
	V.BuildResizeGrip()
	V.downloadBar = nil
	if V.download then V.BuildDownloadBar(rebuilding) end
end

-- Bottom-right corner grip: drag it to make the whole menu bigger or smaller (mouse or finger), no Settings needed.
-- The window grows around its centre, so the corner follows the pointer when the scale changes twice the drag.
function V.BuildResizeGrip()
	local grip = V.Make("TextButton", {
		Name = "ResizeGrip", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -2, 1, -2), Size = UDim2.fromOffset(30, 30), ZIndex = 12
		}, V.window)
	for i, length in ipairs({18, 11, 5}) do
		local line = V.Make("Frame", {
			Name = "Line", AnchorPoint = Vector2.new(.5, .5), Rotation = -45, BorderSizePixel = 0, BackgroundColor3 = V.T.dim,
			Position = UDim2.new(1, -13 + (i - 1) * 4, 1, -13 + (i - 1) * 4), Size = UDim2.fromOffset(length, 2), ZIndex = 13
			}, grip)
		V.Round(line, 1)
	end
	-- On a phone it would sit on top of the page buttons, and the size button in the top bar does the same job.
	local function fit() grip.Visible = not V.compact end
	fit()
	V.gripFit = fit
	V.Tooltip(grip, function()
		return V.Txt("Drag to resize") .. "  ·  " .. math.floor((tonumber(V.uiScale) or 1) * 100 + .5) .. "%"
	end)
	grip.MouseEnter:Connect(function()
		for _, line in ipairs(grip:GetChildren()) do if line.Name == "Line" then line.BackgroundColor3 = V.T.text end end
	end)
	grip.MouseLeave:Connect(function()
		for _, line in ipairs(grip:GetChildren()) do if line.Name == "Line" then line.BackgroundColor3 = V.T.dim end end
	end)
	local dragging, origin, startScale, startSize
	grip.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = input
			origin = input.Position
			startScale = tonumber(V.uiScale) or 1
			startSize = V.window.AbsoluteSize
			V.HideTooltip()
		end
	end)
	if V.gripMove then V.gripMove:Disconnect() end
	if V.gripEnd then V.gripEnd:Disconnect() end
	V.gripMove = UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if input ~= dragging and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
		local delta = input.Position - origin
		-- Average of the width and height change, doubled because the window grows on both sides.
		local growth = (2 * delta.X / math.max(startSize.X, 1) + 2 * delta.Y / math.max(startSize.Y, 1)) / 2
		V.uiScale = math.clamp(startScale * (1 + growth), .45, 1.15)
		V.UpdateScale()
	end)
	V.gripEnd = UserInputService.InputEnded:Connect(function(input)
		if dragging and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
			-- Keep the size for the next start (rounded to whole percent).
			V.SetInterfaceScale(math.floor(V.uiScale * 100 + .5) / 100)
			if V.state.tab == "settings" then V.RenderSettings() end
		end
	end)
end

-- Layer 6: a standalone Vexro Chat launcher below the avatar preview.
function V.BuildChatLauncher()
	V.chatPanel = V.Make("Frame", {
		ClipsDescendants = true, Name = "VexroChatLauncher", Size = UDim2.fromOffset(280, 134), BackgroundColor3 = V.T.bg,
		BorderSizePixel = 0
		}, V.gui)
	V.Round(V.chatPanel, 16)
	V.Stroke(V.chatPanel)
	V.chatScale = V.Make("UIScale", {}, V.chatPanel)
	local icon = V.Icon(V.chatPanel, V.Assets.chat, 32, V.T.text)
	icon.Position = UDim2.fromOffset(16, 18)
	local title = V.Label(V.chatPanel, "Vexro Chat", 17)
	title.Font = Enum.Font.GothamMedium
	title.Position = UDim2.fromOffset(60, 13)
	title.Size = UDim2.fromOffset(204, 26)
	local description = V.Label(V.chatPanel, V.Txt("Open chat with Discord-style channels."), 11, true)
	description.Name = "Description"
	description.Position = UDim2.fromOffset(60, 41)
	description.Size = UDim2.fromOffset(204, 34)
	description.TextWrapped = true
	description.TextTruncate = Enum.TextTruncate.None
	local execute = V.Button(V.chatPanel, V.Txt("Execute"), V.ExecuteChat, 248)
	execute.Name = "ExecuteChat"
	execute.Position = UDim2.fromOffset(16, 88)
	execute.Size = UDim2.fromOffset(248, 32)
	execute.BackgroundColor3 = V.T.accent
	execute.TextColor3 = V.T.onAccent
	V.UpdateScale()
	if V.Settings.theme == "DarkGlass" then
		V.chatPanel.BackgroundTransparency = .42
		V.StartGlass()
	end
end

function V.OpenLanguagePicker(onboarding)
	local selected = V.IsLanguage(V.Settings.language) and V.Settings.language or "EN"
	local applying = false
	local restoreWindow = onboarding and V.windowRequestedVisible
	local cancelButton
	if onboarding then V.SetWindowVisible(false, true) end
	V.Modal("VEXRO  /  " .. V.L.language, function(panel, close)
		local body = V.Make("Frame", {Name = "LanguageScreen", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 460)}, panel)
		local globe = V.Icon(body, V.Assets.globe, 26, V.T.text)
		globe.Position = UDim2.fromOffset(0, 2)
		local title = V.Label(body, "", 23)
		title.Name = "Heading"
		title.Position = UDim2.fromOffset(38, 0)
		title.Size = UDim2.new(1, -38, 0, 36)
		local subtitle = V.Label(body, "", 12, true)
		subtitle.Name = "Explanation"
		subtitle.Position = UDim2.fromOffset(0, 43)
		subtitle.Size = UDim2.new(1, 0, 0, 45)
		subtitle.TextWrapped = true
		subtitle.TextTruncate = Enum.TextTruncate.None
		local grid = V.Make("Frame", {
			Name = "LanguageGrid", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 104),
			Size = UDim2.new(1, 0, 0, 286)
			}, body)
		V.Make("UIGridLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder, FillDirectionMaxCells = 3, CellSize = UDim2.new(1 / 3, -7, 0, 64),
			CellPadding = UDim2.fromOffset(10, 10)
			}, grid)
		local buttons = {}
		local refresh
		for index, entry in ipairs(V.LanguageOptions) do
			local code = entry[1]
			local button = V.Button(grid, "", function()
				selected = code
				refresh()
			end)
			button.Name = "Language_" .. code
			button.LayoutOrder = index
			local badge = V.Label(button, entry[4], 24)
			badge.Name = "Flag"
			badge.Position = UDim2.fromOffset(10, 16)
			badge.Size = UDim2.fromOffset(32, 32)
			badge.TextXAlignment = Enum.TextXAlignment.Center
			badge.TextColor3 = Color3.new(1, 1, 1)
			local name = V.Label(button, entry[2], 15)
			name.Name = "NativeName"
			name.Position = UDim2.fromOffset(49, 8)
			name.Size = UDim2.new(1, -77, 0, 24)
			name.TextScaled = true
			V.Make("UITextSizeConstraint", {MaxTextSize = 14, MinTextSize = 11}, name)
			local english = V.Label(button, entry[3], 10, true)
			english.Name = "EnglishName"
			english.Position = UDim2.fromOffset(49, 33)
			english.Size = UDim2.new(1, -65, 0, 19)
			local check = V.Icon(button, "check", 16, V.T.text)
			check.Name = "SelectedCheck"
			check.Position = UDim2.new(1, -26, .5, -8)
			buttons[code] = button
		end
		local confirm = V.Button(body, "", function()
			if applying or not V.IsLanguage(selected) then return end
			applying = true
			local startup = onboarding and V.state.languageChoosing
			if startup then V.state.startupLanguage = selected end
			V.SetLanguage(selected)
			if not startup then V.SaveData() end
			close()
			if startup or V.window then
				V.BuildUI()
			end
		end)
		confirm.Name = "ConfirmLanguage"
		confirm.Position = UDim2.fromOffset(0, 412)
		confirm.Size = UDim2.new(1, 0, 0, 42)
		confirm.BackgroundColor3 = V.T.accent
		confirm.TextColor3 = V.T.onAccent
		refresh = function()
			local copy = V.PickerCopy(selected)
			title.Text = copy.title
			subtitle.Text = copy.body
			confirm.Text = copy.next
			if cancelButton then cancelButton.Text = copy.cancel end
			local heading = panel:FindFirstChildWhichIsA("TextLabel")
			if heading then heading.Text = "VEXRO  /  " .. copy.language end
			title.TextXAlignment = selected == "AR" and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
			subtitle.TextXAlignment = title.TextXAlignment
			body:SetAttribute("SelectedLanguage", selected)
			for code, button in pairs(buttons) do
				local active = code == selected
				button:SetAttribute("Selected", active)
				button.SelectedCheck.Visible = active
				button.BackgroundColor3 = active and V.T.selection or V.T.raised
				button.NativeName.TextColor3 = active and V.T.text or V.T.dim
			end
		end
		refresh()
		task.spawn(function() if V.LoadPicker() and body.Parent then refresh() end end)
		end, {width = 720, height = 570, onClose = function()
			if onboarding then
				V.state.languageChoosing = false
				if V.languageGate then V.languageGate.Open() end
			end
			if onboarding and V.Alive() and V.window and V.window.Parent then V.SetWindowVisible(restoreWindow ~= false, true) end
	end})
	if V.modal and V.modal:FindFirstChild("Panel") then
		for _, button in ipairs(V.modal.Panel:GetChildren()) do
			if button:IsA("TextButton") then
				cancelButton = button
				cancelButton.Name = "LanguageCancel"
				cancelButton.Text = V.PickerCopy(selected).cancel
			end
		end
	end
end

-- Feature actions live here; the existing renderers call these hooks directly.
function V.CopyText(text)
	local copy = setclipboard or toclipboard
	if copy then
		local ok = pcall(copy, tostring(text))
		if ok then
			V.Notify(V.Txt("Copied"), "")
			return
		end
	end
	V.Modal(V.Txt("Copy"), function(panel)
		local input = V.Input(panel, "")
		input.Text = tostring(text)
		input.ClearTextOnFocus = false
	end)
end
function V.ShowEmoteInfo(emote)
	V.Modal(emote.name, function(panel)
		V.Make("ImageLabel", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 140),
			Image = "rbxthumb://type=Asset&id=" .. emote.id .. "&w=420&h=420", ScaleType = Enum.ScaleType.Fit
			}, panel)
		V.Label(panel, "ID · " .. emote.id, 12, true)
		local description = V.Label(panel, V.L.loading, 12, true)
		description.Size = UDim2.new(1, 0, 0, 72)
		description.TextWrapped = true
		description.TextTruncate = Enum.TextTruncate.None
		V.IconButton(panel, "copy", V.Txt("Copy ID"), function() V.CopyText(emote.id) end, 354)
		V.IconButton(panel, "copy", V.Txt("Copy Roblox page"), function() V.CopyText("https://www.roblox.com/catalog/" .. emote.id) end, 354)
		task.spawn(function()
			local ok, info = pcall(function()
				return game:GetService("MarketplaceService"):GetProductInfo(tonumber(emote.id), Enum.InfoType.Asset)
			end)
			if description.Parent then
				description.Text = ok and (info.Description ~= "" and info.Description or V.Txt("No description available."))
					or V.Txt("Details are currently unavailable.")
			end
		end)
		end, {height = 510})
end
function V.TogglePackFavorite(pack)
	local ids = table.clone(V.Settings.favoriteAnimationPacks or {})
	local index = table.find(ids, pack.id)
	if index then table.remove(ids, index) elseif #ids < 100 then ids[#ids + 1] = pack.id end
	V.Settings.favoriteAnimationPacks = ids
	V.SaveData()
	V.RefreshCards()
end
function V.ExportPlaylist(list)
	if not V.CheckPlaylistName(list.name) then return end
	V.Confirm(V.Txt("Anyone with the link can view an exported copy of this playlist. The link expires after 30 days."), function()
		local data = V.Call("POST", "/emote/playlist/export", {playlistId = list.id})
		if not data or not data.ok then
			if data and (data.error == "playlist_name_link" or data.error == "playlist_name_profanity"
					or data.error == "invalid_playlist_name") then
				V.Notify(V.L.badName, V.PlaylistNameMessage(data.error))
			else V.Notify(V.L.netFail, "") end
			return
		end
		V.Modal(V.Txt("Playlist link"), function(panel, close)
			local input = V.Input(panel, "")
			input.Text = data.url
			input.ClearTextOnFocus = false
			local note = V.Label(panel, V.Txt("Later changes to the playlist won't change this exported copy."), 12, true)
			note.Size = UDim2.new(1, 0, 0, 60)
			note.TextWrapped = true
			V.IconButton(panel, "copy", V.Txt("Copy link"), function() V.CopyText(data.url) end, 354)
			V.IconButton(panel, "remove", V.Txt("Revoke link"), function()
				local revoked = V.Call("POST", "/emote/playlist/revoke-export", {code = data.code})
				if revoked and revoked.ok then close() else V.Notify(V.L.netFail, "") end
				end, 354)
		end)
	end)
end
function V.ImportPlaylist()
	V.Modal(V.Txt("Import playlist"), function(panel, close)
		local input = V.Input(panel, V.Txt("Vexro link or share code"))
		input.Name = "ImportCode"
		local hint = V.Label(panel, V.Txt("A private copy will be added to your account."), 12, true)
		hint.Size = UDim2.new(1, 0, 0, 48)
		hint.TextWrapped = true
		V.IconButton(panel, "import", V.Txt("Import"), function()
			local value = input.Text:match("^%s*(.-)%s*$")
			local code = value:match("^https://vexroscripts%.com%.tr/playlist%.html%?code=([%w_-]+)$") or value:match("^([%w_-]+)$")
			if not code or #code ~= 16 then
				hint.Text = V.Txt("Enter a valid Vexro link or 16-character code.")
				return
			end
			local data = V.Call("POST", "/emote/playlist/import", {code = code})
			if not data or not data.ok then
				if data and (data.error == "playlist_name_link" or data.error == "playlist_name_profanity"
						or data.error == "invalid_playlist_name") then
					hint.Text = V.PlaylistNameMessage(data.error)
				elseif data and data.error == "empty_playlist" then
					hint.Text = V.Txt("Add at least one emote to the playlist.")
				else hint.Text = V.Txt("The link may be invalid, revoked or expired.") end
				return
			end
			V.LoadPlaylists()
			close()
			V.OpenPlaylist(data.playlist)
			end, 354)
	end)
end
function V.StartSharedPlaylist(list)
	if tonumber(list.creatorId) ~= player.UserId then
		V.Notify(V.L.netFail, V.Txt("Import this playlist into your own account first."))
		return
	end
	V.Confirm(V.Txt("Friends in this server with sync enabled can join this playlist. Start now?"), function()
		V.Settings.syncEmote = true
		V.SaveData()
		V.StartPlaylist(list.name, list.emotes or {}, tostring(list.id))
	end)
end
function V.PublishPlaylistPlayback()
	if (not V.state.sharedPlaylistId and not V.state.syncActive) or not V.anim.track then return end
	local playlistId, track = V.state.sharedPlaylistId, V.anim.track
	-- Sent shortly after the last change (the server allows 4 a second), so the follower keeps up with speed and pause.
	V.playbackSend = (V.playbackSend or 0) + 1
	local ticket = V.playbackSend
	task.delay(.3, function()
		if ticket ~= V.playbackSend or not V.Alive() then return end
		if V.state.sharedPlaylistId ~= playlistId or V.anim.track ~= track or (not playlistId and not V.state.syncActive) then return end
		V.Call("POST", "/v2/sync/playback", {speed = V.Settings.speed, position = track.TimePosition, paused = V.state.paused == true})
	end)
end
function V.ApplySharedPlayback(data)
	local partner = V.state.syncPartner
	if not partner or V.state.sharedPlaylistId then return end
	local id = tonumber(data.emoteId)
	if not id then return end
	local key = tostring(data.playlistId) .. ":" .. tostring(data.index) .. ":" .. tostring(data.updatedAt)
	local step = tostring(data.playlistId) .. ":" .. tostring(data.index) .. ":" .. tostring(id)
	V.state.remotePlaybackVersion = key
	local loading = V.state.current and V.state.current.id == id and not V.anim.track
	local changed = V.state.remotePlaylist ~= step
		or (not loading and (not V.anim.track or (not V.anim.track.IsPlaying and not data.paused)))
	if changed then
		V.state.remotePlaylist = step
		V.PlayEmote(id, data.emoteName, {
			silent = true, fromSync = true, noLoop = data.playlistId ~= "", syncStart = tonumber(data.updatedAt),
			syncSpeed = tonumber(data.speed), syncLoop = data.looped
		})
	end
	V.state.playlistName = data.playlistId ~= "" and tostring(data.name) or nil
	local function apply()
		if not V.Alive() or V.state.syncPartner ~= partner or V.state.remotePlaylist ~= step or V.state.remotePlaybackVersion ~= key then
			return
		end
		local track = V.anim.track
		if not track then return end
		local speed = math.clamp(tonumber(data.speed) or 1, .25, 3)
		local position = (tonumber(data.position) or 0) + (data.paused and 0
				or math.max(0, workspace:GetServerTimeNow() - (tonumber(data.updatedAt) or workspace:GetServerTimeNow())) * speed)
		if track.Length > 0 then
			local target = data.looped and position % track.Length or math.min(position, math.max(0, track.Length - .01))
			local error = math.abs(track.TimePosition - target)
			if data.looped then error = math.min(error, track.Length - error) end
			if error > .06 or data.paused then pcall(function() track.TimePosition = target end) end
		end
		V.state.paused = data.paused == true
		pcall(function() track:AdjustSpeed(data.paused and 0 or speed) end)
		V.RefreshHUD()
	end
	if changed or loading then
		task.spawn(function()
			local elapsed = 0
			while V.Alive() and V.state.remotePlaybackVersion == key and elapsed < 3 and (not V.anim.track or V.anim.track.Length <= 0) do
				elapsed += task.wait()
			end
			apply()
		end)
	else apply() end
end
function V.ShowKeyManager()
	if V.UsesTouchShortcuts() then
		V.ShowMobileQuickManager()
		return
	end
	V.Modal(V.Txt("Key bindings"), function(panel, close)
		local scroll = V.Make("ScrollingFrame", {
			Name = "KeyManager", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 380),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3,
			ScrollBarImageColor3 = V.T.dim
			}, panel)
		V.Stack(scroll, 8)
		local counts = {}
		local entries = {}
		for id, bind in pairs(V.Keybinds) do
			if tonumber(id) and type(bind) == "table" and bind.key then
				counts[bind.key] = (counts[bind.key] or 0) + 1
				entries[#entries + 1] = {id = tonumber(id), name = bind.name or tostring(id), key = bind.key}
			end
		end
		table.sort(entries, function(a, b) return a.name:lower() < b.name:lower() end)
		if #entries == 0 then
			V.Label(scroll, V.Txt("No bindings yet. Use the keyboard icon on an emote card to add one."), 12, true).TextWrapped = true
		end
		for _, entry in ipairs(entries) do
			local row = V.Row(scroll, 78)
			local name = V.Label(row, entry.name, 13)
			name.Position = UDim2.fromOffset(12, 8)
			name.Size = UDim2.new(1, -24, 0, 22)
			local conflict = counts[entry.key] > 1 or entry.key == (V.Keybinds.OpenMenu or "L")
				or entry.key == (V.Keybinds.CancelEmote or "X") or V.IsMovementKey(entry.key)
			local key = V.Label(row, entry.key .. (conflict and V.Txt(" · Conflict") or ""), 11, true)
			key.Position = UDim2.fromOffset(12, 43)
			key.Size = UDim2.new(1, -200, 0, 24)
			local edit = V.Button(row, V.Txt("Change"), function()
				close()
				V.BindKey(entry.id, entry.name)
				end, 80)
			edit.Position = UDim2.new(1, -178, 0, 40)
			local remove = V.Button(row, V.L.delete, function()
				V.Keybinds[tostring(entry.id)] = nil
				V.RebuildKeyMap()
				V.SaveData()
				close()
				V.ShowKeyManager()
				end, 74)
			remove.Position = UDim2.new(1, -86, 0, 40)
		end
		end, {width = 560, height = 500})
end
function V.StorePanelPositions()
	V.Settings.panelPositions = nil
	V.Settings.uiScale = nil
	if V.window then V.windowPosition = V.window.Position end
	if V.open then V.openPosition = V.open.Position end
end
function V.ShowCloudDetails()
	V.Modal("Vexro Cloud", function(panel, close)
		local status = V.Label(panel, V.CloudText()[V.CloudState()], 13)
		status.Size = UDim2.new(1, 0, 0, 58)
		status.TextWrapped = true
		local stamp = V.Cloud.lastSavedAt
		V.Label(panel, V.Txt("Last successful save: ") .. (stamp and os.date("%H:%M:%S", stamp) or V.Txt("Not confirmed yet")), 12, true)
		local count = 0
		for _ in pairs(V.Cloud.failedRequests or {}) do count += 1 end
		local info = V.Label(panel, V.Txt("Queued retries: ") .. count .. "\n" .. (V.Cloud.lastError or ""), 12, true)
		info.Size = UDim2.new(1, 0, 0, 70)
		info.TextWrapped = true
		V.IconButton(panel, "cloud", V.Txt("Reconnect and save"), function()
			close()
			V.RetryCloud()
			end, 354)
		V.IconButton(panel, "info", V.Txt("What's Vexro Cloud?"), function()
			close()
			V.ShowCloudInfo()
			end, 354)
		end, {width = 500, height = 520})
end
function V.RetryCloud()
	if V.retryingCloud then return end
	V.retryingCloud = true
	task.spawn(function()
		local ok = V.Try("cloud.retry", function()
			local reg = V.Api("POST", "/auth/init", {username = player.Name, userId = tostring(player.UserId), token = V.GetToken()})
			if not reg or not reg.ok then
				V.Notify(V.L.netFail, V.Txt("Connection failed; your changes were kept."))
				return
			end
			if reg.token then
				V.token = reg.token
				V.SaveCredentials()
			end
			local pending = table.clone(V.Cloud.failedRequests or {})
			for _, entry in pairs(pending) do
				if not V.Alive() then return end
				V.Call("POST", entry.route, entry.body)
				task.wait(.4)
			end
			V.SaveData()
		end)
		V.retryingCloud = false
		if not ok then V.Notify(V.L.netFail, "") end
	end)
end
function V.BuildExtras()
	V.Settings.panelPositions = nil
	V.Settings.uiScale = nil
	if V.windowPosition then V.window.Position = V.windowPosition end
	if V.openPosition then
		V.open.Position = V.openPosition
		V.ClampOpenMenu()
	end
	V.UpdateScale()
	local drag, lastTouch
	V.previewViewport.Active = true
	V.previewViewport.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			drag = input
			lastTouch = input.Position
		end
	end)
	V.previewViewport.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			V.Preview.zoom = math.clamp((V.Preview.zoom or 1) - input.Position.Z * .1, .55, 1.8)
			V.PreviewCamera()
		end
	end)
	if V.orbitMove then V.orbitMove:Disconnect() end
	if V.orbitEnd then V.orbitEnd:Disconnect() end
	V.orbitMove = UserInputService.InputChanged:Connect(function(input)
		if drag and (input == drag
				or (drag.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			local delta = input.Position - lastTouch
			lastTouch = input.Position
			V.Preview.yaw += delta.X * .012
			V.Preview.pitch = math.clamp((V.Preview.pitch or 0) + delta.Y * .008, -.65, .65)
			V.PreviewCamera()
		end
	end)
	V.orbitEnd = UserInputService.InputEnded:Connect(function(input) if input == drag then drag = nil end end)
	for index, entry in ipairs({{"−", function()
		V.Preview.zoom = math.min(1.8, (V.Preview.zoom or 1) + .15)
		V.PreviewCamera()
		end}, {"+", function()
			V.Preview.zoom = math.max(.55, (V.Preview.zoom or 1) - .15)
			V.PreviewCamera()
		end}, {"↺", function()
			V.Preview.yaw = 0
			V.Preview.pitch = 0
			V.Preview.zoom = 1
			V.PreviewCamera()
	end}}) do
		local b = V.Button(V.previewPanel, "", entry[2], 26)
		b.Name = "CameraControl_" .. index
		b.Position = UDim2.fromOffset(176 + (index - 1) * 28, 40)
		b.Size = UDim2.fromOffset(24, 24)
		local glyph = index == 3 and V.Icon(b, "refresh", 14, V.T.text) or V.Shape(b, index == 1 and "minus" or "plus", 12, V.T.text)
		glyph.Position = index == 3 and UDim2.fromOffset(5, 5) or UDim2.fromOffset(6, 6)
	end
	V.previewPanel:FindFirstChildWhichIsA("TextLabel").Size = UDim2.new(1, -32, 0, 26)
	V.packFilters = V.Make("Frame", {
		Name = "AnimationFilters", BackgroundTransparency = 1, Position = UDim2.fromOffset(208, 116),
		Size = UDim2.new(1, -232, 0, 34), Visible = false
		}, V.window)
	for index, entry in ipairs({{"all", V.L.all}, {"favorites", V.L.favorites}, {"copied", V.Txt("Copied")}}) do
		local b = V.Button(V.packFilters, entry[2], function()
			V.state.packFilter = entry[1]
			V.state.page = 1
			V.RefreshCards()
			end, 120)
		b.Position = UDim2.fromOffset((index - 1) * 128, 0)
		b.Name = "PackFilter_" .. entry[1]
	end
	-- Always in view on this tab, at the right end of the filter row: takes the animation pack off again.
	-- It must read as a button, not as a label: icon, fine accent outline, and a tooltip that says what it does.
	local resetText = V.Txt("Default animations")
	local resetWidth = math.ceil(game:GetService("TextService"):GetTextSize(resetText, 13, Enum.Font.GothamMedium, Vector2.new(400, 34)).X) + 56
	local resetPack = V.Button(V.packFilters, resetText, function() V.ResetPack() end, resetWidth)
	resetPack.Name = "ResetPack"
	resetPack.AnchorPoint = Vector2.new(1, 0)
	resetPack.Position = UDim2.new(1, 0, 0, 0)
	resetPack.Size = UDim2.fromOffset(resetWidth, 34)
	resetPack.BackgroundColor3 = V.T.raised
	resetPack.TextColor3 = V.T.text
	resetPack.TextXAlignment = Enum.TextXAlignment.Left
	V.Make("UIPadding", {PaddingLeft = UDim.new(0, 36), PaddingRight = UDim.new(0, 12)}, resetPack)
	V.Stroke(resetPack, V.T.accent)
	local resetIcon = V.Icon(resetPack, "refresh", 16, V.T.text)
	resetIcon.Position = UDim2.new(0, -26, .5, -8)
	V.Tooltip(resetPack, function() return V.Txt("Remove the animation pack and go back to your own walk, run and idle") end)
	-- Next to it: take the pack off one movement at a time (keep the idle, remove the rest, ...).
	local movesText = V.Txt("Movements")
	local movesWidth = math.ceil(game:GetService("TextService"):GetTextSize(movesText, 13, Enum.Font.GothamMedium, Vector2.new(400, 34)).X) + 56
	local moves = V.Button(V.packFilters, movesText, function() V.ShowPackMovements() end, movesWidth)
	moves.Name = "PackMovements"
	moves.AnchorPoint = Vector2.new(1, 0)
	moves.Position = UDim2.new(1, -(resetWidth + 8), 0, 0)
	moves.Size = UDim2.fromOffset(movesWidth, 34)
	moves.BackgroundColor3 = V.T.raised
	moves.TextColor3 = V.T.text
	moves.TextXAlignment = Enum.TextXAlignment.Left
	V.Make("UIPadding", {PaddingLeft = UDim.new(0, 36), PaddingRight = UDim.new(0, 12)}, moves)
	V.Stroke(moves, V.T.accent)
	local movesIcon = V.Shape(moves, "sliders", 16, V.T.text)
	movesIcon.Position = UDim2.new(0, -26, .5, -8)
	V.Tooltip(moves, function() return V.Txt("Take movements off one by one") end)
	V.importButton = V.IconButton(V.searchRow, "import", V.Txt("Import"), V.ImportPlaylist, 104)
	V.importButton.Name = "ImportPlaylist"
	V.importButton.AnchorPoint = Vector2.new(1, 0)
	V.importButton.Position = UDim2.new(1, -146, 0, 0)
	V.importButton.Size = UDim2.fromOffset(104, 40)
	V.importButton.Visible = false
	V.BuildAnimationCopyBar()
	V.exportButton = V.IconButton(V.playlistBar, "share", V.Txt("Export"), function()
		local p = V.GetSelectedPlaylist()
		if p then V.ExportPlaylist(p) end
		end, 110)
	V.exportButton.Name = "ExportPlaylist"
	V.exportButton.Position = UDim2.fromOffset(184, 0)
	V.sharedButton = V.IconButton(V.playlistBar, "sync", V.Txt("Play together"), function()
		local p = V.GetSelectedPlaylist()
		if p then V.StartSharedPlaylist(p) end
		end, 124)
	V.sharedButton.Name = "SharedPlaylist"
	V.sharedButton.Position = UDim2.fromOffset(304, 0)
	V.UpdateBrowseChrome()
end
function V.UpdateExtrasChrome()
	local tab = V.state.tab
	if V.packFilters then
		V.packFilters.Visible = tab == "animations"
		for _, b in ipairs(V.packFilters:GetChildren()) do
			if b:IsA("TextButton") and b.Name ~= "ResetPack" and b.Name ~= "PackMovements" then
				b.BackgroundColor3 = b.Name == "PackFilter_" .. (V.state.packFilter or "all") and V.T.raised or V.T.bg
			end
		end
	end
	if V.importButton then
		local selected = tab == "playlists" and V.GetSelectedPlaylist()
		V.importButton.Visible = tab == "playlists" and not selected
		if V.importButton.Visible then
			local width = math.ceil(game:GetService("TextService"):GetTextSize(V.importButton.Text, V.importButton.TextSize, V.importButton.Font, Vector2.new(400, 40)).X) + 68
			V.importButton.Size = UDim2.fromOffset(width, 40)
			V.search.Size = UDim2.new(1, -(158 + width), 0, 40)
		end
		local owned = selected and tonumber(selected.creatorId) == player.UserId
		V.exportButton.Visible = owned == true
		V.sharedButton.Visible = owned == true
	end
end

function V.ApiError(data)
	local messages = {
		invalid_username = "Enter a valid Roblox username (3–20 letters, numbers or underscores).",
		user_not_found = "This user needs to run Vexro Emote first.",
		cannot_add_self = "You cannot add yourself.",
		already_friends = "You are already friends.",
		friend_limit = "Your friend list is full (200).",
		too_many_pending = "Too many pending requests. Try again later.",
		request_not_found = "This request is no longer available.",
		not_friends = "This player is not your friend.",
	}
	local message = type(data) == "table" and messages[data.error]
	return message and V.Txt(message) or V.L.netFail
end

-- Device-local touch shortcuts never change desktop keys or cloud settings.
local quickFile = "VexroEmotes_MobileQuick_" .. tostring(player.UserId) .. ".json"
V.MobileQuick = {}
local platformOk, touchPlatform = pcall(function() return UserInputService:GetPlatform() end)
function V.UsesTouchShortcuts()
	if V.isMobile then return true end
	if platformOk and (touchPlatform == Enum.Platform.IOS or touchPlatform == Enum.Platform.Android) then return true end
	return UserInputService.TouchEnabled
		and (not UserInputService.KeyboardEnabled or not UserInputService.MouseEnabled
			or UserInputService:GetLastInputType() == Enum.UserInputType.Touch)
end
function V.CleanMobileQuick(data)
	local clean = {}
	local count = 0
	if type(data) ~= "table" then return clean end
	for key, item in pairs(data) do
		local id = tonumber(key)
		if count < 100 and id and id > 0 and id <= 9007199254740991 and id == math.floor(id) and type(item) == "table"
			and type(item.name) == "string" and utf8.len(item.name) then
			local ending = utf8.offset(item.name, 65)
			clean[tostring(id)] = {name = item.name:sub(1, ending and ending - 1 or #item.name)}
			count += 1
		end
	end
	return clean
end
function V.ReadMobileQuickData()
	if readfile and isfile and isfile(quickFile) then return HttpService:JSONDecode(readfile(quickFile)) end
end
function V.LoadMobileQuick()
	local ok, data = pcall(V.ReadMobileQuickData)
	V.MobileQuick = V.CleanMobileQuick(ok and data or nil)
end
function V.WriteMobileQuickData(data)
	if type(writefile) ~= "function" then return false end
	return pcall(function() writefile(quickFile, HttpService:JSONEncode(data)) end)
end
function V.SaveMobileQuick()
	V.mobileQuickSaveAt = os.clock() + .5
	V.mobileQuickRevision = (V.mobileQuickRevision or 0) + 1
	if V.mobileQuickSaving then return end
	V.mobileQuickSaving = true
	task.spawn(function()
		while V.Alive() do
			while V.Alive() and os.clock() < V.mobileQuickSaveAt do task.wait(math.max(.01, V.mobileQuickSaveAt - os.clock())) end
			if not V.Alive() then break end
			local revision = V.mobileQuickRevision
			local ok = V.WriteMobileQuickData(V.CleanMobileQuick(V.MobileQuick))
			if not ok then V.Notify(V.Txt("Quick access"), V.Txt("Shortcuts work this session but could not be saved on this device.")) end
			if revision == V.mobileQuickRevision then break end
		end
		V.mobileQuickSaving = false
	end)
end
function V.ToggleMobileQuick(id, name)
	id = tonumber(id)
	if not id or id <= 0 or id > 9007199254740991 or id ~= math.floor(id) then return end
	local key = tostring(id)
	if V.MobileQuick[key] then
		V.MobileQuick[key] = nil
	else
		local count = 0
		for _ in pairs(V.MobileQuick) do count += 1 end
		if count >= 100 then
			V.Notify(V.Txt("Quick access"), V.Txt("You can add up to 100 shortcuts."))
			return
		end
		local title = tostring(name or id)
		local ending = utf8.len(title) and utf8.offset(title, 65)
		V.MobileQuick[key] = {name = utf8.len(title) and title:sub(1, ending and ending - 1 or #title) or tostring(id)}
	end
	V.SaveMobileQuick()
	V.RefreshMobileQuick()
	V.RefreshCards()
end
-- Where the player put each shortcut button (its centre as a fraction of the screen) and which buttons are
-- locked in place. Kept on this device only, like the shortcuts themselves.
local quickSpotFile = "VexroEmotes_QuickSpots_" .. tostring(player.UserId) .. ".json"
local QUICK_SIZE, QUICK_GAP, QUICK_LOCK_SIZE, QUICK_HOLD = 52, 10, 22, .4
V.quickSpots = {emotes = {}, locks = {}}
local function cleanSpot(value)
	local x, y = type(value) == "table" and tonumber(value.x), type(value) == "table" and tonumber(value.y)
	if x and y and x == x and y == y then return {x = math.clamp(x, 0, 1), y = math.clamp(y, 0, 1)} end
	return nil
end
function V.LoadQuickRailSpot()
	local ok, data = V.Try("quickspots.read", function()
		if readfile and isfile and isfile(quickSpotFile) then return HttpService:JSONDecode(readfile(quickSpotFile)) end
	end)
	data = ok and type(data) == "table" and data or {}
	local spots = {emotes = {}, locks = {}}
	if type(data.emotes) == "table" then
		for key, spot in pairs(data.emotes) do
			local clean = tonumber(key) and cleanSpot(spot)
			if clean then spots.emotes[tostring(key)] = clean end
		end
	end
	if type(data.locks) == "table" then
		for key, locked in pairs(data.locks) do if tonumber(key) and locked == true then spots.locks[tostring(key)] = true end end
	end
	V.quickSpots = spots
end
function V.SaveQuickRailSpot()
	-- Entries of removed shortcuts are dropped, so the file never outgrows the shortcut list.
	local emotes, locks = {}, {}
	for key, spot in pairs(V.quickSpots.emotes) do if V.MobileQuick[key] then emotes[key] = spot end end
	for key in pairs(V.quickSpots.locks) do if V.MobileQuick[key] then locks[key] = true end end
	V.quickSpots = {emotes = emotes, locks = locks}
	V.Try("quickspots.write", function()
		if writefile then writefile(quickSpotFile, HttpService:JSONEncode(V.quickSpots)) end
	end)
end
function V.ResetQuickSpots()
	V.quickSpots = {emotes = {}, locks = {}}
	V.SaveQuickRailSpot()
	V.RefreshMobileQuick()
end

-- Places every shortcut on its own: at its saved spot, or by default in a column along the right edge
-- (wrapping leftwards when the screen is full).
function V.LayoutMobileQuick(viewport)
	local layer = V.mobileQuickRail
	if not (layer and layer.Parent) then return end
	viewport = viewport or (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(800, 600)
	local buttons = {}
	for _, child in ipairs(layer:GetChildren()) do if child:GetAttribute("EmoteId") then buttons[#buttons + 1] = child end end
	table.sort(buttons, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
	layer.Visible = V.UsesTouchShortcuts() and #buttons > 0 and not V.state.booting
	local step = QUICK_SIZE + QUICK_GAP
	local perColumn = math.max(1, math.floor((viewport.Y - 48 + QUICK_GAP) / step))
	local rows = math.min(#buttons, perColumn)
	local top = math.max(24, viewport.Y / 2 - (rows * step - QUICK_GAP) / 2)
	local windowOpen = V.window and V.window.Visible and V.windowRequestedVisible
	local wp, ws = windowOpen and V.window.AbsolutePosition, windowOpen and V.window.AbsoluteSize
	local half = QUICK_SIZE / 2
	for index, button in ipairs(buttons) do
		local column, row = (index - 1) // perColumn, (index - 1) % perColumn
		local spot = V.quickSpots.emotes[tostring(button:GetAttribute("EmoteId"))]
		local x = spot and spot.x * viewport.X or viewport.X - 16 - half - column * step
		local y = spot and spot.y * viewport.Y or top + half + row * step
		-- The lock badge sits on the top-right corner, so keep that on screen too.
		x = math.clamp(x, 8 + half, math.max(8 + half, viewport.X - 12 - half))
		y = math.clamp(y, 12 + half, math.max(12 + half, viewport.Y - 8 - half))
		button.Position = UDim2.fromOffset(x, y)
		-- With the menu open a shortcut stays visible beside it, and only hides when it would lie on top of the menu.
		button.Visible = not (windowOpen and x + half > wp.X and x - half < wp.X + ws.X and y + half > wp.Y and y - half < wp.Y + ws.Y)
	end
end

-- A padlock drawn from frames. Locked: closed shackle on an accent badge. Open: shackle lifted and swung aside.
function V.DrawQuickLock(badge, locked)
	local old = badge:FindFirstChild("LockShape")
	if old then old:Destroy() end
	local z = badge.ZIndex
	badge.BackgroundColor3 = locked and V.T.accent or V.T.bg
	badge.BackgroundTransparency = locked and 0 or .15
	local color = locked and V.T.onAccent or V.T.text
	local shape = V.Make("Frame", {
		Name = "LockShape", BackgroundTransparency = 1, AnchorPoint = Vector2.new(.5, .5), Position = UDim2.new(.5, 0, .5, 0),
		Size = UDim2.fromOffset(12, 13), ZIndex = z + 1
		}, badge)
	local shackle = V.Make("Frame", {
		Name = "Shackle", BackgroundTransparency = 1, Size = UDim2.fromOffset(8, 9), ZIndex = z + 1,
		Position = locked and UDim2.fromOffset(2, 0) or UDim2.fromOffset(5, -3), Rotation = locked and 0 or 12
		}, shape)
	V.Round(shackle, 4)
	V.Make("UIStroke", {Color = color, Thickness = 1.6}, shackle)
	local body = V.Make("Frame", {
		Name = "Body", BackgroundColor3 = color, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 5),
		Size = UDim2.fromOffset(12, 8), ZIndex = z + 2
		}, shape)
	V.Round(body, 2)
	local hole = V.Make("Frame", {
		Name = "Keyhole", BackgroundColor3 = badge.BackgroundColor3, BorderSizePixel = 0, AnchorPoint = Vector2.new(.5, 0),
		Position = UDim2.new(.5, 0, 0, 2), Size = UDim2.fromOffset(3, 3), ZIndex = z + 3
		}, body)
	V.Round(hole, 2)
	V.Make("Frame", {
		Name = "KeySlot", BackgroundColor3 = badge.BackgroundColor3, BorderSizePixel = 0, AnchorPoint = Vector2.new(.5, 0),
		Position = UDim2.new(.5, 0, 0, 4), Size = UDim2.fromOffset(1, 3), ZIndex = z + 3
		}, body)
	badge:SetAttribute("Locked", locked)
end

-- Hold a shortcut to pick it up, then drag it anywhere; a quick tap still plays. A locked shortcut stays put.
-- The touch is followed through its own input object, which keeps updating even while the finger is over
-- another button (screen-wide input events can stop arriving there, which left a picked-up button stuck).
function V.AttachQuickDrag(button, key, stroke)
	local pressed, origin, start, lifted, hold, watch
	local zIndex = button.ZIndex
	local function lift(on)
		lifted = on
		button.ZIndex = on and zIndex + 10 or zIndex
		if stroke then
			stroke.Color = on and V.T.accent or V.T.stroke
			stroke.Thickness = on and 2 or 1
			stroke.Transparency = on and 0 or .2
		end
	end
	local function drop()
		hold, pressed = nil, nil
		if watch then
			watch:Disconnect()
			watch = nil
		end
		if lifted then
			lift(false)
			V.SaveQuickRailSpot()
		end
	end
	local function follow(position)
		local delta = Vector2.new(position.X - origin.X, position.Y - origin.Y)
		if not lifted then
			-- A finger that slides away before the hold completes is neither a tap nor a move.
			if delta.Magnitude > 12 then
				button:SetAttribute("SuppressQuickTap", true)
				drop()
			end
			return
		end
		local camera = workspace.CurrentCamera
		if not camera then return end
		local viewport = camera.ViewportSize
		local center = start + delta
		V.quickSpots.emotes[key] = {x = math.clamp(center.X / viewport.X, 0, 1), y = math.clamp(center.Y / viewport.Y, 0, 1)}
		V.LayoutMobileQuick(viewport)
	end
	button.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		drop()
		-- A press on the lock badge belongs to the badge: no tap, no pick-up.
		local badge = button:FindFirstChild("QuickLock")
		if badge then
			local p, a, size = input.Position, badge.AbsolutePosition, badge.AbsoluteSize
			if p.X >= a.X and p.X <= a.X + size.X and p.Y >= a.Y and p.Y <= a.Y + size.Y then
				button:SetAttribute("SuppressQuickTap", true)
				return
			end
		end
		button:SetAttribute("SuppressQuickTap", false)
		if V.state.languageChoosing or V.modal then return end
		pressed, origin = input, input.Position
		start = Vector2.new(button.Position.X.Offset, button.Position.Y.Offset)
		if input.UserInputType == Enum.UserInputType.Touch then
			watch = input.Changed:Connect(function(property)
				if pressed ~= input then return end
				if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
					drop()
				elseif property == "Position" then follow(input.Position) end
			end)
		end
		local token = {}
		hold = token
		task.delay(QUICK_HOLD, function()
			if hold ~= token or pressed ~= input or V.quickSpots.locks[key] or not button.Parent or not V.Alive() then return end
			button:SetAttribute("SuppressQuickTap", true)
			lift(true)
		end)
	end)
	-- The mouse (and any touch whose own updates stop) is followed through the screen-wide events as well.
	local moved = UserInputService.InputChanged:Connect(function(input)
		if not pressed then return end
		if input == pressed and input.UserInputType == Enum.UserInputType.Touch and watch then return end
		if input == pressed or (pressed.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseMovement) then follow(input.Position) end
	end)
	local ended = UserInputService.InputEnded:Connect(function(input) if input == pressed then drop() end end)
	local touchEnded = UserInputService.TouchEnded:Connect(function(input) if input == pressed then drop() end end)
	button.Destroying:Connect(function()
		drop()
		moved:Disconnect()
		ended:Disconnect()
		touchEnded:Disconnect()
	end)
end
-- The lock badge on a shortcut's top-right corner: tap to lock or unlock that one button.
function V.BuildQuickLock(button, key)
	local badge = V.Make("TextButton", {
		Name = "QuickLock", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(.5, .5),
		Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(QUICK_LOCK_SIZE, QUICK_LOCK_SIZE),
		BorderSizePixel = 0, ZIndex = button.ZIndex + 3
		}, button)
	V.Round(badge, QUICK_LOCK_SIZE / 2)
	V.Make("UIStroke", {Color = V.T.stroke, Thickness = 1, Transparency = .2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, badge)
	V.DrawQuickLock(badge, V.quickSpots.locks[key] == true)
	badge.Activated:Connect(function()
		V.quickSpots.locks[key] = not V.quickSpots.locks[key] or nil
		V.DrawQuickLock(badge, V.quickSpots.locks[key] == true)
		V.SaveQuickRailSpot()
	end)
end
function V.RefreshMobileQuick()
	local layer = V.mobileQuickRail
	if not (layer and layer.Parent) then return end
	for _, child in ipairs(layer:GetChildren()) do if child:IsA("GuiObject") then child:Destroy() end end
	local entries = {}
	for id, item in pairs(V.MobileQuick) do entries[#entries + 1] = {id = tonumber(id), name = item.name} end
	table.sort(entries, function(a, b) return a.id < b.id end)
	for index, item in ipairs(entries) do
		local key = tostring(item.id)
		local button = V.Button(layer, "", function(clicked)
			if not clicked:GetAttribute("SuppressQuickTap") and not V.state.languageChoosing and not V.modal then V.TogglePlay(item.id) end
			end, QUICK_SIZE)
		button.Name = "QuickEmote_" .. key
		button.LayoutOrder = index
		button.AnchorPoint = Vector2.new(.5, .5)
		button.Size = UDim2.fromOffset(QUICK_SIZE, QUICK_SIZE)
		button.ZIndex = 16
		button.BackgroundColor3 = V.T.raised
		button:SetAttribute("EmoteId", item.id)
		button:SetAttribute("EmoteName", item.name)
		V.Round(button, 14)
		local stroke = V.Stroke(button)
		local image = V.Make("ImageLabel", {
			Name = "EmoteThumbnail", BackgroundTransparency = 1, Position = UDim2.fromOffset(3, 3),
			Size = UDim2.fromOffset(46, 46), Image = "rbxthumb://type=Asset&id=" .. key .. "&w=150&h=150",
			ScaleType = Enum.ScaleType.Fit, ZIndex = 17
			}, button)
		V.Round(image, 11)
		V.BuildQuickLock(button, key)
		V.AttachQuickDrag(button, key, stroke)
	end
	V.LayoutMobileQuick()
	if V.filters and V.filters.keys then V.filters.keys.Text = V.UsesTouchShortcuts() and V.Txt("Quick access") or V.L.keys end
end
-- A transparent full-screen layer: each shortcut inside it is placed on its own.
function V.BuildMobileQuickUI()
	V.mobileQuickRail = V.Make("Frame", {
		Name = "MobileQuickEmotes", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 15
		}, V.gui)
	V.RefreshMobileQuick()
end
function V.ShowMobileQuickManager()
	V.Modal(V.Txt("Quick access"), function(panel, close)
		local scroll = V.Make("ScrollingFrame", {
			Name = "MobileQuickManager", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 330),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3
			}, panel)
		V.Stack(scroll, 8)
		if not next(V.MobileQuick) then
			V.Label(scroll, V.Txt("Use Quick access in the card menu to add or remove a shortcut."), 13, true).TextWrapped = true
		end
		for id, item in pairs(V.MobileQuick) do
			local row = V.Row(scroll, 56)
			local label = V.Label(row, item.name, 13)
			label.Position = UDim2.fromOffset(10, 16)
			label.Size = UDim2.new(1, -110, 0, 24)
			local remove = V.Button(row, V.L.delete, function()
				V.ToggleMobileQuick(tonumber(id), item.name)
				close()
				V.ShowMobileQuickManager()
				end, 80)
			V.Right(remove)
		end
		end, {width = 450, height = 440})
end
local touchMode = V.UsesTouchShortcuts()
track(UserInputService.LastInputTypeChanged:Connect(function()
	local mode = V.UsesTouchShortcuts()
	if mode ~= touchMode then
		touchMode = mode
		V.RefreshMobileQuick()
		if V.content then V.RefreshCards() end
	end
end))

-- Copy animations from another player (or from any Roblox animation id), one or several at a time.
-- The box sits to the right of the search on the animations tab. Copied animations are kept on this device and show
-- up under the "Copied" filter; from there they can be played or applied to one movement (Idle, Walk, Run, ...).
local COPIED_LIMIT = 200
local MarketplaceService = game:GetService("MarketplaceService")

-- "rbxassetid://123", "http://www.roblox.com/asset/?id=123" or a plain number.
local function animationNumber(value)
	local text = tostring(value or ""):gsub("%s", "")
	return text:match("[?&]id=(%d+)") or text:match("(%d%d+)$")
end
function V.AnimationNumber(value) return animationNumber(value) end

function V.CopiedList()
	local list = V.Settings.copiedAnimations
	if type(list) ~= "table" then
		list = {}
		V.Settings.copiedAnimations = list
	end
	return list
end

-- The copied animations as card entries (the cards in the "Copied" filter). Newest first.
function V.CopiedEntries()
	local entries = {}
	local list = V.CopiedList()
	for index = #list, 1, -1 do
		local item = list[index]
		local id = type(item) == "table" and tonumber(item.id)
		if id and type(item.name) == "string" then
			local entry = {id = id, name = item.name, _l = item.name:lower(), isCopied = true, slot = item.slot, from = item.from}
			if not V.EmotesById[id] then V.EmotesById[id] = entry end
			entries[#entries + 1] = entry
		end
	end
	return entries
end

-- A pack made of one animation, accepted by V.EquipPack for any movement. Built from the id, so it still works after respawn.
function V.CopiedPack(idText, name)
	idText = tostring(idText)
	local pack = {id = "copied_" .. idText, name = name or V.Txt("Copied"), isPack = true}
	for _, movement in ipairs(V.PackMovements) do pack[movement] = idText end
	if not V.packAssets[idText] then
		V.packAssets[idText] = {named = {}, rest = {{id = "rbxassetid://" .. idText, name = pack.name}}}
	end
	return pack
end

function V.CopyAnimationEntries(entries, from)
	local list, added = V.CopiedList(), 0
	for _, entry in ipairs(entries) do
		local found
		for _, item in ipairs(list) do if tostring(item.id) == entry.id then found = item break end end
		if found then
			found.name, found.slot, found.from = entry.name, entry.slot or found.slot, from or found.from
		else
			if #list >= COPIED_LIMIT then table.remove(list, 1) end
			list[#list + 1] = {id = entry.id, name = entry.name, slot = entry.slot, from = from}
			added += 1
		end
	end
	V.SaveData()
	return added
end

function V.RemoveCopied(id)
	local list = V.CopiedList()
	for index = #list, 1, -1 do if tostring(list[index].id) == tostring(id) then table.remove(list, index) end end
	V.EmotesById[tonumber(id)] = nil
	V.SaveData()
	V.RefreshCards()
end

-- The player named in the box: exact name, then name or display name starting with it, then containing it.
function V.FindPlayerByName(text)
	local query = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
	if query == "" then return nil end
	local best, bestRank
	for _, other in ipairs(Players:GetPlayers()) do
		local name, display = other.Name:lower(), other.DisplayName:lower()
		local rank = (name == query or display == query) and 1
			or ((name:sub(1, #query) == query or display:sub(1, #query) == query) and 2)
			or ((name:find(query, 1, true) or display:find(query, 1, true)) and 3) or nil
		if rank and (not bestRank or rank < bestRank) then best, bestRank = other, rank end
	end
	return best
end

-- What the player's character is animating: the tracks playing now, and every Animation inside the character
-- (the Animate script's idle / walk / run / ... folders, tools). Entries: {id = "123", name = "...", slot = "Walk"}.
function V.CollectPlayerAnimations(target)
	local found = {playing = {}, character = {}}
	local char = target and target.Character
	if not char then return found end
	local seen = {}
	local function add(kind, animationId, name, slot)
		local id = animationNumber(animationId)
		if not id or seen[kind .. id] then return end
		seen[kind .. id] = true
		local list = found[kind]
		list[#list + 1] = {id = id, name = (type(name) == "string" and name ~= "") and name:sub(1, 60) or ("Animation " .. id), slot = slot}
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
			local animation = track.Animation
			add("playing", animation and animation.AnimationId, (animation and animation.Name ~= "" and animation.Name) or track.Name)
		end
	end
	for _, item in ipairs(char:GetDescendants()) do
		if item:IsA("Animation") then
			local folder = item.Parent and item.Parent.Name:lower()
			add("character", item.AnimationId, item.Name, folder and V.FolderMovement[folder])
		end
	end
	return found
end

-- Roblox's name for an animation asset (nil when it does not exist).
local function assetInfo(id)
	local ok, info = pcall(function() return MarketplaceService:GetProductInfo(tonumber(id), Enum.InfoType.Asset) end)
	return ok and type(info) == "table" and info or nil
end

function V.ShowCopyAnimations(title, groups)
	local chosen, rows, total = {}, {}, 0
	local function count() local n = 0 for _ in pairs(chosen) do n += 1 end return n end
	for _, group in ipairs(groups) do total += #group.entries end
	V.Modal(title, function(panel, close)
		local scroll = V.Make("ScrollingFrame", {
			Name = "CopyList", Size = UDim2.new(1, 0, 0, 330), BackgroundTransparency = 1, BorderSizePixel = 0,
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3
			}, panel)
		V.Stack(scroll, 6)
		local copyButton, selectButton
		local function refresh()
			local n = count()
			if copyButton then copyButton.Text = V.Txt("Copy selected") .. (n > 0 and "  (" .. n .. ")" or "") end
			if selectButton then selectButton.Text = n == total and V.Txt("Clear selection") or V.Txt("Select all") end
			for _, row in ipairs(rows) do
				local on = chosen[row.entry.id] ~= nil
				row.box.BackgroundColor3 = on and V.T.accent or V.T.input
				row.mark.Visible = on
			end
		end
		for _, group in ipairs(groups) do
			if #group.entries > 0 then
				local header = V.Label(scroll, group.title, 12, true)
				header.Name = "CopyGroup"
				header.Size = UDim2.new(1, 0, 0, 22)
				for _, entry in ipairs(group.entries) do
					local row = V.Make("TextButton", {
						Name = "CopyRow_" .. entry.id, Text = "", AutoButtonColor = false, BackgroundColor3 = V.T.panel,
						BorderSizePixel = 0, Size = UDim2.new(1, -6, 0, 48)
						}, scroll)
					V.Round(row, 10)
					local box = V.Make("Frame", {
						Name = "Box", BackgroundColor3 = V.T.input, BorderSizePixel = 0, Position = UDim2.fromOffset(12, 13), Size = UDim2.fromOffset(22, 22)
						}, row)
					V.Round(box, 6)
					V.Stroke(box, V.T.dim)
					local mark = V.Icon(box, "check", 16, V.T.onAccent)
					mark.Position = UDim2.fromOffset(3, 3)
					mark.Visible = false
					-- The movement's icon (Idle, Walk, ...) between the tick box and the name; a generic one when it is unknown.
					local iconKey = entry.slot and V.HasFluent(entry.slot:lower()) and entry.slot:lower() or "animations"
					local left = 46
					if V.HasFluent(iconKey) then
						local glyph = V.Icon(row, iconKey, 20, V.T.dim)
						glyph.Name = "MovementIcon"
						glyph.Position = UDim2.fromOffset(46, 14)
						left = 78
					end
					local name = V.Label(row, entry.name, 13)
					name.Name = "Name"
					name.Font = Enum.Font.GothamMedium
					name.TextTruncate = Enum.TextTruncate.AtEnd
					name.Position = UDim2.fromOffset(left, 6)
					name.Size = UDim2.new(1, -left - 12, 0, 20)
					local sub = V.Label(row, "ID " .. entry.id .. (entry.slot and ("  ·  " .. V.Txt(entry.slot)) or ""), 11, true)
					sub.Position = UDim2.fromOffset(left, 26)
					sub.Size = UDim2.new(1, -left - 12, 0, 16)
					row.Activated:Connect(function()
						if chosen[entry.id] then chosen[entry.id] = nil else chosen[entry.id] = entry end
						refresh()
					end)
					rows[#rows + 1] = {entry = entry, box = box, mark = mark, name = name}
				end
			end
		end
		selectButton = V.Button(panel, V.Txt("Select all"), function()
			if count() == total then chosen = {} else
				for _, group in ipairs(groups) do for _, entry in ipairs(group.entries) do chosen[entry.id] = entry end end
			end
			refresh()
		end, 384)
		selectButton.Name = "SelectAllAnimations"
		copyButton = V.IconButton(panel, "copy", V.Txt("Copy selected"), function()
			local picked = {}
			for _, group in ipairs(groups) do for _, entry in ipairs(group.entries) do if chosen[entry.id] then picked[#picked + 1] = entry end end end
			if #picked == 0 then return end
			V.CopyAnimationEntries(picked, title)
			V.Notify(V.Txt("Copy animations"), string.format(V.Txt("%d animations copied"), #picked))
			close()
			V.state.tab = "animations"
			V.state.packFilter = "copied"
			V.state.page = 1
			V.SelectTab("animations")
			V.RefreshCards()
		end, 384)
		copyButton.Name = "CopySelectedAnimations"
		copyButton.BackgroundColor3 = V.T.accent
		copyButton.TextColor3 = V.T.onAccent
		refresh()
		-- Nicer names: Roblox's own name for each animation, filled in as they arrive.
		task.spawn(function()
			for index, row in ipairs(rows) do
				if index > 40 or not V.Alive() then break end
				local info = assetInfo(row.entry.id)
				if info and type(info.Name) == "string" and info.Name ~= "" and row.name.Parent then
					row.entry.name = info.Name:sub(1, 60)
					row.name.Text = row.entry.name
				end
			end
		end)
	end, {width = 420, height = 530})
end

-- Where the animations come from. "server": a player in this server (what they play now, what their character holds).
-- "roblox": any Roblox user by name or user id: the animation pack they have equipped, no matter which server they are in.
local MOVEMENT_ORDER = {Idle = 1, Walk = 2, Run = 3, Jump = 4, Fall = 5, Climb = 6, Swim = 7}

local function userIdFrom(text)
	if text:find("^%d+$") then return tonumber(text) end
	local ok, id = pcall(function() return Players:GetUserIdFromNameAsync(text) end)
	return ok and type(id) == "number" and id or nil
end

-- The equipped animations of a Roblox user: {id, name, slot} per movement.
function V.RobloxUserAnimations(userId)
	local ok, info = pcall(function() return Players:GetCharacterAppearanceInfoAsync(userId) end)
	local entries = {}
	if not ok or type(info) ~= "table" then return entries, false end
	for _, asset in ipairs(info.assets or {}) do
		local kind = asset.assetType and asset.assetType.id
		if kind == 24 or (kind and kind >= 48 and kind <= 61) then
			entries[#entries + 1] = {id = tostring(asset.id), name = tostring(asset.name or ("Animation " .. asset.id)):sub(1, 60), slot = V.AnimationAssetSlots[kind]}
		end
	end
	table.sort(entries, function(x, y) return (MOVEMENT_ORDER[x.slot] or 9) < (MOVEMENT_ORDER[y.slot] or 9) end)
	return entries, true
end

local function showAssetById(assetId)
	local info = assetInfo(assetId)
	if not info then return "missing" end
	local kind = info.AssetTypeId
	if not (kind == 24 or (kind and kind >= 48 and kind <= 61)) then return "other" end
	local entry = {id = assetId, name = tostring(info.Name or ("Animation " .. assetId)):sub(1, 60), slot = V.AnimationAssetSlots[kind]}
	V.ShowCopyAnimations("Roblox", {{title = V.Txt("Roblox animation"), entries = {entry}}})
	return "shown"
end

function V.RunAnimationCopy(text, source)
	text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
	if text == "" then return end
	source = source == "roblox" and "roblox" or "server"
	task.spawn(function()
		local title = V.Txt("Copy animations")
		local assetId = animationNumber(text)
		local isLink = text:find("rbxassetid", 1, true) or text:find("roblox.com", 1, true)
		-- A number or link is an animation id first. (From Roblox, a number that is no animation is a user id.)
		if assetId and (isLink or text:find("^%d+$")) then
			local result = showAssetById(assetId)
			if result == "shown" then return end
			if source ~= "roblox" or isLink or not text:find("^%d+$") then
				V.Notify(title, V.Txt(result == "other" and "That asset is not an animation" or "No animation found with this ID"))
				return
			end
		end
		if source == "roblox" then
			local userId = userIdFrom(text)
			if not userId then
				V.Notify(title, V.Txt("No Roblox user found"))
				return
			end
			local entries, ok = V.RobloxUserAnimations(userId)
			if not ok then
				V.Notify(title, V.Txt("No Roblox user found"))
				return
			end
			if #entries == 0 then
				V.Notify(title, V.Txt("No animations found for this player"))
				return
			end
			local okName, name = pcall(function() return Players:GetNameFromUserIdAsync(userId) end)
			V.ShowCopyAnimations(okName and name or tostring(userId), {{title = V.Txt("Equipped animations"), entries = entries}})
			return
		end
		local target = V.FindPlayerByName(text)
		if not target then
			V.Notify(title, V.Txt("Player not found in this server"))
			return
		end
		local found = V.CollectPlayerAnimations(target)
		if #found.playing == 0 and #found.character == 0 then
			V.Notify(title, V.Txt("No animations found for this player"))
			return
		end
		V.ShowCopyAnimations(target.DisplayName ~= "" and target.DisplayName or target.Name, {
			{title = V.Txt("Playing now"), entries = found.playing},
			{title = V.Txt("Character animations"), entries = found.character},
		})
	end)
end

-- The window the Copy button opens: a name or id, where to look, and Search; the animations to copy are picked next.
function V.ShowCopyDialog()
	V.copySource = V.copySource == "roblox" and "roblox" or "server"
	V.Modal(V.Txt("Copy animations"), function(panel, close)
		V.Label(panel, V.Txt("Where to look"), 13, true)
		local row = V.Make("Frame", {Name = "SourceRow", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40)}, panel)
		local hint
		local buttons = {}
		local function paint()
			for key, b in pairs(buttons) do
				local on = key == V.copySource
				b.BackgroundColor3 = on and V.T.accent or V.T.raised
				b.TextColor3 = on and V.T.onAccent or V.T.text
			end
			if hint then
				hint.Text = V.Txt(V.copySource == "roblox" and "Any Roblox username or user ID, or an animation ID"
					or "Players in this server, or an animation ID")
			end
		end
		for index, option in ipairs({{"server", V.Txt("In this server")}, {"roblox", V.Txt("From Roblox")}}) do
			local b = V.Button(row, option[2], function() V.copySource = option[1] paint() end, 188)
			b.Name = "Source_" .. option[1]
			b.Position = UDim2.fromOffset((index - 1) * 196, 0)
			b.Size = UDim2.new(.5, -4, 1, 0)
			if index == 2 then b.Position = UDim2.new(.5, 4, 0, 0) else b.Position = UDim2.fromOffset(0, 0) end
			buttons[option[1]] = b
		end
		local input = V.Input(panel, V.Txt("Player name or ID"), 0)
		input.Name = "CopyDialogInput"
		input.Size = UDim2.new(1, 0, 0, 42)
		V.Stroke(input)
		hint = V.Label(panel, "", 11, true)
		hint.Name = "CopyDialogHint"
		hint.TextWrapped = true
		hint.TextTruncate = Enum.TextTruncate.None
		hint.Size = UDim2.new(1, 0, 0, 30)
		local function search()
			local text = input.Text
			if text:gsub("%s", "") == "" then return end
			close()
			V.RunAnimationCopy(text, V.copySource)
		end
		local go = V.IconButton(panel, "search", V.Txt("Search"), search, 384)
		go.Name = "CopyDialogSearch"
		go.BackgroundColor3 = V.T.accent
		go.TextColor3 = V.T.onAccent
		input.FocusLost:Connect(function(enter) if enter then search() end end)
		paint()
	end, {width = 420, height = 340})
end

-- The button on the animations tab, to the right of the search.
function V.BuildAnimationCopyBar()
	local bar = V.Make("Frame", {
		Name = "AnimationCopyBar", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(V.compact and 160 or 190, 40), Visible = false
		}, V.searchRow)
	local button = V.IconButton(bar, "copy", V.Txt("Copy animations"), function() V.ShowCopyDialog() end, 190)
	button.Name = "AnimationCopyButton"
	button.Size = UDim2.fromScale(1, 1)
	button.BackgroundColor3 = V.T.raised
	V.Stroke(button, V.T.stroke)
	V.animCopyBar = bar
	return bar
end

-- A copied animation: play it, or apply it to one movement.
function V.ChooseCopied(e)
	V.Modal(e.name, function(panel, close)
		local play = V.IconButton(panel, "play", V.L.play, function()
			close()
			V.StopPlaylist()
			V.PlayEmote(e.id, e.name, {})
		end, 384)
		play.Name = "PlayCopied"
		V.Label(panel, V.Txt("Apply to which movement?"), 13, true)
		local scroll = V.Make("ScrollingFrame", {
			Size = UDim2.new(1, 0, 0, 230), BackgroundTransparency = 1, BorderSizePixel = 0,
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3
			}, panel)
		V.Stack(scroll, 6)
		for _, movement in ipairs(V.PackMovements) do
			local suggested = e.slot == movement
			local button = V.IconButton(scroll, movement:lower(), V.Txt(movement) .. (suggested and "  ★" or ""), function()
				V.EquipPack(V.CopiedPack(tostring(e.id), e.name), movement)
				close()
			end, 384)
			button.Name = "ApplyCopied_" .. movement
		end
		local remove = V.IconButton(panel, "remove", V.Txt("Remove"), function()
			close()
			V.RemoveCopied(e.id)
		end, 384)
		remove.Name = "RemoveCopied"
	end, {width = 420, height = 500})
end
-- First-start setup: welcome, language, name, look, menu key, summary. Shown once per account (Settings.setupDone); every
-- choice can be changed later in Settings. Phones have no keyboard, so they skip the key step.
-- Interface size on the setup slider: 100% sits in the middle, 50% at the left end, 115% at the right.
local function sizeAt(ratio)
	local size = ratio < .5 and .5 + ratio or 1 + (ratio - .5) * .3
	return math.floor(size * 20 + .5) / 20
end
local function ratioOf(size) return math.clamp(size < 1 and size - .5 or .5 + (size - 1) / .3, 0, 1) end
local WIDTH, HEIGHT = 560, 468

function V.PlayerName()
	local name = tostring(V.Settings.displayName or "")
	return name ~= "" and name or player.DisplayName
end

local function steps()
	return UserInputService.KeyboardEnabled and {"language", "name", "look", "key", "summary"} or {"language", "name", "look", "summary"}
end

local function languageName(code)
	for _, entry in ipairs(V.LanguageOptions) do
		if entry[1] == code then return entry[2] end
	end
	return code
end

local function themeName(name) return V.ThemeName(name) end

-- Like the reference, the card is near black on every theme; the theme colour only tints it.
local function palette()
	local accent = V.T.accent
	if V.Settings.theme == "Light" then accent = Color3.fromRGB(138, 156, 255) end
	local neutral = accent == Color3.new(1, 1, 1)
	local tint = neutral and Color3.fromRGB(190, 190, 190) or accent
	local base = Color3.fromRGB(7, 5, 9)
	return {
		bg = base:Lerp(tint, neutral and .01 or .015), card = base:Lerp(tint, .06), line = base:Lerp(tint, .16),
		text = Color3.fromRGB(245, 243, 248), dim = Color3.fromRGB(128, 122, 138):Lerp(tint, neutral and 0 or .22),
		accent = neutral and Color3.fromRGB(176, 176, 184) or accent, dark = Color3.fromRGB(14, 10, 18)
	}
end

local function text(parent, value, size, dim, x, y, width, height)
	local label = V.Label(parent, value, size, dim)
	label.Position = UDim2.fromOffset(x, y)
	label.Size = UDim2.fromOffset(width, height)
	label.TextWrapped = true
	label.TextTruncate = Enum.TextTruncate.None
	label.TextColor3 = dim and palette().dim or palette().text
	return label
end

-- A soft top-to-bottom shade with a faint light edge, the surface of tiles, cards and quiet buttons.
local function shade(object)
	V.Make("UIGradient", {Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))}, object)
	local edge = V.Make("UIStroke", {
		Color = Color3.new(1, 1, 1), Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		}, object)
	V.Make("UIGradient", {Rotation = 90, Transparency = NumberSequence.new(.86, .97)}, edge)
end

local function box(parent, x, y, width, height, color, radius)
	local frame = V.Make("Frame", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, height), BackgroundColor3 = color or palette().card,
		BorderSizePixel = 0
		}, parent)
	V.Round(frame, radius or 12)
	return frame
end

local function button(parent, name, value, x, y, width, height, primary, action)
	local colors = palette()
	local b = V.Button(parent, value, action, width)
	b.Name = name
	b.Position = UDim2.fromOffset(x, y)
	b.Size = UDim2.fromOffset(width, height)
	b.TextSize = 13
	b.Font = Enum.Font.GothamMedium
	b.ZIndex = 3
	for _, child in ipairs(b:GetChildren()) do if child:IsA("UIStroke") then child:Destroy() end end
	if primary then
		-- White running into the accent, with a soft glow around it.
		b.BackgroundColor3 = Color3.new(1, 1, 1)
		b.TextColor3 = colors.dark
		V.Make("UIGradient", {
			Color = ColorSequence.new(Color3.fromRGB(242, 240, 244), colors.accent)
			}, b)
		-- Many faint layers, so the glow fades out without visible rings.
		for spread = 1, 10 do
			local glow = box(parent, x - spread, y - spread, width + spread * 2, height + spread * 2,
				colors.accent:Lerp(Color3.new(1, 1, 1), .35), 10 + spread)
			glow.Name = "Glow_" .. spread
			glow.BackgroundTransparency = .972 + spread * .002
			glow.ZIndex = 2
		end
	else
		b.BackgroundColor3 = colors.card
		b.TextColor3 = colors.text
		shade(b)
	end
	return b
end

function V.CloseSetup()
	if V.menuKeyPicker == V.setupKeyHandle and V.setupKeyHandle then V.menuKeyPicker = nil end
	V.setupKeyHandle = nil
	if V.setupDrag then V.setupDrag:Disconnect() V.setupDrag = nil end
	if V.setup then
		if V.modal == V.setup then V.modal = nil end
		V.setup:Destroy()
		V.setup = nil
	end
end

function V.FinishSetup(skipped)
	V.Settings.setupDone = true
	if UserInputService.KeyboardEnabled and V.Settings.menuKeyPrompt ~= "chosen" then
		if skipped then
			V.Settings.menuKeyPrompt = V.Settings.menuKeyPrompt or "skipped"
		else
			V.Keybinds.OpenMenu = V.MenuKeyName()
			V.Settings.menuKeyPrompt = "chosen"
		end
	end
	V.CloseSetup()
	V.setupOpen = false
	-- Skipped before choosing: back to the language the player already had.
	local saved = V.Settings.language or "EN"
	if not V.setupPicked and saved ~= V.activeLocale then
		V.SetLanguage(saved)
		V.BuildUI()
	end
	V.SaveData()
	V.SetWindowVisible(true, true)
	V.SelectTab("home")
	if V.state.tab == "home" then V.RenderHome() end
end

-- Step 0 is the welcome screen, then one of steps().
function V.ShowSetup(step)
	V.CloseSetup()
	step = step or 0
	if step >= 2 then
		V.setupPicked = true
		V.Settings.language = V.activeLocale
	end
	V.setupOpen, V.setupStep = true, step
	V.SetWindowVisible(false, true)
	local list = steps()
	local page = list[step]
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
	local fit = math.min(1, (viewport.X - 24) / WIDTH, (viewport.Y - 24) / HEIGHT)
	local phone = V.IsPhone() and .6 or 1 -- on phones the card was far too big
	local function zoomFor(size) return fit * phone * math.min(1.1, .55 + .45 * size) end
	local colors = palette()
	local back = V.Make("TextButton", {
		Name = "Setup", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(),
		BackgroundTransparency = .45, BorderSizePixel = 0, ZIndex = 20
		}, V.gui)
	V.setup, V.modal = back, back
	local panel = V.Make("Frame", {
		Name = "Panel", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
		Size = UDim2.fromOffset(WIDTH, HEIGHT), BackgroundColor3 = colors.bg, BorderSizePixel = 0, ClipsDescendants = true
		}, back)
	V.Round(panel, 18)
	V.Stroke(panel, colors.line)
	local zoom = V.Make("UIScale", {Scale = zoomFor(tonumber(V.Settings.windowScale) or V.uiScale or 1)}, panel)

	local logo = box(panel, 26, 22, 30, 30, V.T.accent, 8)
	local mark = V.Icon(logo, "emote", 20, V.T.onAccent)
	mark.Position = UDim2.fromOffset(5, 5)
	text(panel, "Vexro", 14, false, 66, 26, 120, 22).Font = Enum.Font.GothamBold
	if step > 0 and page ~= "summary" then
		local skip = button(panel, "SetupSkip", V.Txt("Skip setup"), WIDTH - 176, 22, 150, 30, false, function() V.FinishSetup(true) end)
		skip.BackgroundTransparency = 1
		skip.TextColor3 = colors.dim
		skip.TextXAlignment = Enum.TextXAlignment.Right
		for _, child in ipairs(skip:GetChildren()) do if child:IsA("UIStroke") or child:IsA("UIGradient") then child:Destroy() end end
	end

	if step == 0 then
		local title = text(panel, V.Txt("Set up Vexro"), 30, false, 28, 88, WIDTH - 56, 40)
		title.Font = Enum.Font.GothamBold
		text(panel, V.Txt("Everything else is already set up for you. Change anything later in Settings."), 13, true, 28, 134, WIDTH - 56, 36)
		local items = {V.L.language, V.Txt("Your name"), V.Txt("Your look and size")}
		if UserInputService.KeyboardEnabled then items[#items + 1] = V.Txt("Your key") end
		for index, item in ipairs(items) do
			local column, row = (index - 1) % 2, math.floor((index - 1) / 2)
			local x, y = 28 + column * 268, 192 + row * 42
			shade(box(panel, x, y, 30, 30, colors.card, 9))
			text(panel, item, 13, false, x + 42, y, 214, 30).Font = Enum.Font.GothamMedium
		end
		button(panel, "SetupLater", V.Txt("Skip for now"), 28, HEIGHT - 70, 130, 42, false, function() V.FinishSetup(true) end)
		local note = text(panel, V.Txt("Takes a few seconds."), 12, true, 174, HEIGHT - 70, WIDTH - 372, 42)
		note.TextXAlignment = Enum.TextXAlignment.Right
		button(panel, "SetupBegin", V.Txt("Begin"), WIDTH - 184, HEIGHT - 70, 156, 42, true, function() V.ShowSetup(1) end)
		return
	end

	for index = 1, #list do
		local width = (WIDTH - 56 - (#list - 1) * 8) / #list
		local segment = box(panel, 28 + (index - 1) * (width + 8), 70, width, 3, index <= step and colors.text or colors.line, 2)
		segment.Name = "Progress_" .. index
	end
	local heading = text(panel, "", 22, false, 28, 94, WIDTH - 56, 30)
	heading.Font = Enum.Font.GothamBold
	local sub = text(panel, "", 12, true, 28, 126, WIDTH - 56, 34)
	sub.TextYAlignment = Enum.TextYAlignment.Top
	button(panel, "SetupBack", V.Txt("Back"), 28, HEIGHT - 64, 112, 40, false, function() V.ShowSetup(step - 1) end)
	button(panel, "SetupNext", V.Txt("Continue"), WIDTH - 184, HEIGHT - 64, 156, 40, true, function()
		if step >= #list then V.FinishSetup(false) else V.ShowSetup(step + 1) end
	end)

	if page == "language" then
		local current = V.activeLocale or V.Settings.language or "EN"
		local function copy()
			local picker = V.PickerCopy(current)
			heading.Text = picker.title
			sub.Text = picker.body
		end
		copy()
		task.spawn(function() if V.LoadPicker() and heading.Parent then copy() end end)
		for index, entry in ipairs(V.LanguageOptions) do
			local code = entry[1]
			local column, row = (index - 1) % 3, math.floor((index - 1) / 3)
			local tile = button(panel, "Language_" .. code, "", 28 + column * 171, 170 + row * 54, 162, 46, false, function()
				if V.activeLocale == code then return end
				V.setupPicked = true
				V.SetLanguage(code)
				V.BuildUI()
				V.ShowSetup(step)
				-- The server's texts arrive a moment later; draw the step again with them.
				task.spawn(function()
					local shown = V.setup
					local waited = 0
					while V.Alive() and waited < 8 and code ~= "EN" and not V.LocaleData[code] do waited += task.wait(.2) end
					if V.Alive() and V.setup == shown and V.activeLocale == code then V.BuildUI() V.ShowSetup(step) end
				end)
			end)
			local chosen = code == current
			local outline = V.Stroke(tile, chosen and colors.text or colors.line)
			outline.Thickness = chosen and 1.6 or 1
			outline.Transparency = chosen and 0 or .4
			local flag = text(tile, entry[4], 18, false, 10, 8, 30, 30)
			flag.TextXAlignment = Enum.TextXAlignment.Center
			local name = text(tile, entry[2], 13, false, 48, 5, 108, 20)
			name.Font = Enum.Font.GothamMedium
			text(tile, entry[3], 10, true, 48, 24, 108, 16)
		end
	elseif page == "name" then
		heading.Text = V.Txt("What should Vexro call you?")
		sub.Text = V.Txt("Home greets you with it.")
		local input = V.Make("TextBox", {
			Name = "SetupName", Position = UDim2.fromOffset(28, 170), Size = UDim2.fromOffset(320, 44), BackgroundColor3 = colors.card,
			BorderSizePixel = 0, ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 14, TextColor3 = colors.text,
			PlaceholderText = player.DisplayName, PlaceholderColor3 = colors.dim, Text = V.PlayerName(),
			TextXAlignment = Enum.TextXAlignment.Left
			}, panel)
		V.Round(input, 10)
		V.Stroke(input, V.T.stroke)
		V.Make("UIPadding", {PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14)}, input)
		local card = box(panel, 28, 228, WIDTH - 56, 110, colors.card, 16)
		shade(card)
		local hello = text(card, V.Txt("Afternoon,"), 24, false, 22, 20, WIDTH - 100, 34)
		hello.Font = Enum.Font.GothamBold
		hello.TextColor3 = colors.accent
		local who = text(card, V.PlayerName(), 24, false, 22, 54, WIDTH - 100, 34)
		who.Font = Enum.Font.GothamBold
		input:GetPropertyChangedSignal("Text"):Connect(function()
			local value = input.Text
			local length = utf8.len(value)
			if length and length > 20 then input.Text = value:sub(1, utf8.offset(value, 21) - 1) return end
			V.Settings.displayName = value ~= player.DisplayName and value:match("^%s*(.-)%s*$") or ""
			who.Text = V.PlayerName()
		end)
	elseif page == "look" then
		heading.Text = V.Txt("Choose a look")
		sub.Text = V.Txt("Colors and the photo on Home. The card changes as you pick.")
		for index, name in ipairs(V.ThemeOrder) do
			local theme = V.Themes[name]
			local column, row = (index - 1) % 4, math.floor((index - 1) / 4)
			local tile = button(panel, "Theme_" .. name, "", 28 + column * 128, 168 + row * 54, 120, 46, false, function()
				if V.Settings.theme == name then return end
				V.Settings.theme = name
				V.BuildUI()
				V.ShowSetup(step)
			end)
			tile.BackgroundColor3 = theme.bg
			-- Theme tiles show their own colour flat; a clear outline marks the chosen one.
			for _, child in ipairs(tile:GetChildren()) do if child:IsA("UIStroke") or child:IsA("UIGradient") then child:Destroy() end end
			local outline = V.Stroke(tile, name == V.Settings.theme and colors.text or colors.line)
			outline.Thickness = name == V.Settings.theme and 1.6 or 1
			outline.Transparency = 0
			local picture = V.Make("ImageLabel", {
				Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = theme.raised,
				BorderSizePixel = 0, Image = "", ScaleType = Enum.ScaleType.Crop
				}, tile)
			V.Round(picture, 8)
			task.spawn(function()
				local asset = V.BackgroundAsset(name)
				if asset and picture.Parent then picture.Image = asset end
			end)
			local label = text(tile, themeName(name), 11, false, 46, 0, 58, 46)
			label.TextColor3 = theme.text
			label.TextScaled = true
			V.Make("UITextSizeConstraint", {MaxTextSize = 11, MinTextSize = 8}, label)
			box(tile, 108, 20, 7, 7, theme.accent, 4)
		end
		local current = tonumber(V.Settings.windowScale) or V.uiScale or 1
		text(panel, V.Txt("Interface size"), 13, false, 28, 284, 300, 20).Font = Enum.Font.GothamMedium
		local shown = text(panel, "", 12, false, WIDTH - 188, 284, 160, 20)
		shown.TextXAlignment = Enum.TextXAlignment.Right
		text(panel, V.Txt("Vexro already fits your screen. Nudge it if it feels small or big."), 12, true, 28, 306, WIDTH - 56, 20)
		local track = box(panel, 28, 348, WIDTH - 56, 6, colors.line, 3)
		local fill = box(track, 0, 0, 0, 6, Color3.new(1, 1, 1), 3)
		V.Make("UIGradient", {Color = ColorSequence.new(Color3.fromRGB(242, 240, 244), colors.accent)}, fill)
		local knob = box(track, 0, -6, 18, 18, Color3.new(1, 1, 1), 9)
		local function show(size)
			local ratio = ratioOf(size)
			fill.Size = UDim2.new(ratio, 0, 1, 0)
			knob.Position = UDim2.new(ratio, -9, 0, -6)
			shown.Text = math.floor(size * 100 + .5) .. "%" .. (math.abs(size - 1) < .001 and " (" .. V.Txt("default") .. ")" or "")
		end
		local function place(size)
			show(size)
			zoom.Scale = zoomFor(size)
		end
		place(current)
		local hit = V.Make("TextButton", {
			Name = "SetupSize", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Position = UDim2.fromOffset(20, 334),
			Size = UDim2.fromOffset(WIDTH - 40, 34)
			}, panel)
		local dragging = false
		local function pick(x)
			current = sizeAt(math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1))
			show(current)
		end
		-- The card is resized on release: scaling it while dragging would move the track under the pointer.
		local function release()
			if not dragging then return end
			dragging = false
			V.SetInterfaceScale(current)
			place(current)
		end
		hit.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				pick(input.Position.X)
			end
		end)
		hit.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then release() end
		end)
		V.setupDrag = UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				pick(input.Position.X)
			end
		end)
	elseif page == "key" then
		heading.Text = V.Txt("Your key")
		sub.Text = V.Txt("Press it any time to show or hide Vexro.")
		local hint
		local key
		key = button(panel, "SetupKey", V.KeyLabel(V.MenuKeyName()), WIDTH / 2 - 85, 188, 170, 74, false, function()
			hint.Text = V.Txt("Press a key to select it.")
			V.setupKeyHandle = function(name)
				if name == "Unknown" then return end
				if V.MenuKeyProblem(name) then
					hint.Text = V.Txt("That key cannot be used. Choose another one.")
					return
				end
				V.Keybinds.OpenMenu = name
				V.Settings.menuKeyPrompt = "chosen"
				key.Text = V.KeyLabel(name)
				hint.Text = V.Txt("Click to change it.")
				V.menuKeyPicker, V.setupKeyHandle = nil, nil
			end
			V.menuKeyPicker = V.setupKeyHandle
		end)
		key.TextSize = 24
		key.Font = Enum.Font.GothamBold
		hint = text(panel, V.Txt("Click to change it."), 12, true, 28, 272, WIDTH - 56, 20)
		hint.TextXAlignment = Enum.TextXAlignment.Center
		local stop = box(panel, WIDTH / 2 - 74, 312, 32, 26, colors.card, 7)
		text(stop, V.KeyLabel(V.Keybinds.CancelEmote or "X"), 11, true, 0, 0, 32, 26).TextXAlignment = Enum.TextXAlignment.Center
		text(panel, V.Txt("Stop"), 12, true, WIDTH / 2 - 34, 312, 130, 26)
	else
		heading.Text = V.Txt("You're set, %s"):gsub("%%s", function() return V.PlayerName() end)
		sub.Text = V.Txt("This is what you picked. All of it lives in Settings if you change your mind.")
		local size = tonumber(V.Settings.windowScale) or V.uiScale or 1
		local left = {{V.Txt("Name"), V.PlayerName()}, {V.L.theme, themeName(V.Settings.theme)},
			{V.Txt("Interface size"), math.floor(size * 100 + .5) .. "%"}}
		local right = {{V.L.language, languageName(V.activeLocale or V.Settings.language or "EN")}}
		if UserInputService.KeyboardEnabled then
			right[#right + 1] = {V.L.menuKey, V.KeyLabel(V.MenuKeyName())}
			right[#right + 1] = {V.L.stopKey, V.KeyLabel(V.Keybinds.CancelEmote or "X")}
		end
		for column, rows in ipairs({left, right}) do
			local card = box(panel, 28 + (column - 1) * 256, 178, 248, 126, colors.card, 14)
			card.Name = "Summary_" .. column
			shade(card)
			for index, row in ipairs(rows) do
				text(card, row[1], 12, true, 16, 14 + (index - 1) * 34, 110, 28)
				local value = text(card, row[2], 12, false, 126, 14 + (index - 1) * 34, 106, 28)
				value.TextXAlignment = Enum.TextXAlignment.Right
				value.Font = Enum.Font.GothamMedium
				value.TextWrapped = false
				value.TextTruncate = Enum.TextTruncate.AtEnd
			end
		end
	end
end

-- Asked once per account. Returns when the setup is gone.
function V.AskSetupOnStart()
	while V.Alive() and (V.state.booting or V.state.languageChoosing) do task.wait(.2) end
	if not V.Alive() or V.Settings.setupDone == true then return end
	while V.Alive() and V.modal and V.modal.Parent do task.wait(.25) end
	if not V.Alive() then return end
	V.setupShown = true
	-- The setup opens in English, whatever was saved; the saved language is only replaced once the language step is passed.
	V.setupPicked = false
	if V.activeLocale ~= "EN" then
		V.ApplyLanguage("EN")
		V.BuildUI()
	end
	V.ShowSetup(0)
	while V.Alive() and V.setupOpen do task.wait(.25) end
end
-- Automatic Cloud bootstrap. Public Roblox identity is a convenience identifier.
-- No password, email, profile code or shared service key is requested by the client.
local refreshingSession = false
local lastSessionAttempt = -math.huge
function V.RefreshSession(rejectedToken)
	if not V.Alive() then return false end
	if refreshingSession then
		refreshingSession.Wait()
		return V.Alive() and V.sessionRefreshOK == true
	end
	if rejectedToken and V.GetToken() ~= rejectedToken then return true end
	if os.clock() - lastSessionAttempt < 5 then return false end
	lastSessionAttempt = os.clock()
	local gate = V.Gate()
	refreshingSession = gate
	local ok, result = V.Try("session.refresh", function()
		local token = V.GetToken()
		if type(token) ~= "string" or not token:match("^vx1_%x+$") or #token ~= 68 then
			token = "vx1_" .. HttpService:GenerateGUID(false):gsub("-", ""):lower() .. HttpService:GenerateGUID(false):gsub("-", ""):lower()
		end
		return V.Api("POST", "/auth/automatic", {userId = player.UserId, username = player.Name, token = token})
	end)
	V.sessionRefreshOK = ok and V.Alive() and type(result) == "table" and result.ok == true and type(result.token) == "string"
	if V.sessionRefreshOK then V.token = result.token end
	refreshingSession = false
	gate.Open()
	if V.sessionRefreshOK then V.SaveCredentials() end
	return V.sessionRefreshOK
end
function V.Register()
	return V.RefreshSession() and V.RegisterAccount()
end
function V.StartLoops()
	if V.cloudLoopsStarted then return end
	V.cloudLoopsStarted = true
	V.RunCloudLoops()
end

-- Update notes and the automatic version check.
-- Server: GET /api/updates/latest?lang=XX (public). The last seen release is kept in the Vexro Cloud settings (lastSeenUpdate).
V.ClientVersion = "7.0.5"
V.UpdateScriptUrl = SITE_URL .. "/vexroemotes.luau"

V.DefineCopy("update", {
	title = "Update Notes", ok = "OK", newVersion = "New version available", restarting = "Restarting the script...",
	version = "Version", new = "New", fix = "Fix", improve = "Improved"
})
V.UpdateTagColors = {new = Color3.fromRGB(84, 201, 126), fix = Color3.fromRGB(255, 171, 64), improve = Color3.fromRGB(96, 165, 255)}

function V.UpdateText()
	return V.CopyFor("update")
end

-- "6.10.0" > "6.9.0": versions are compared numerically.
function V.CompareVersions(a, b)
	local function parts(value)
		local out = {}
		for piece in tostring(value or "0"):gmatch("%d+") do out[#out + 1] = tonumber(piece) or 0 end
		return out
	end
	local left, right = parts(a), parts(b)
	for index = 1, math.max(#left, #right) do
		local diff = (left[index] or 0) - (right[index] or 0)
		if diff ~= 0 then return diff > 0 and 1 or -1 end
	end
	return 0
end

-- Server data is untrusted: types, lengths and the id format are checked.
function V.NormalizeRelease(data)
	if type(data) ~= "table" or data.ok ~= true then return nil end
	local id = type(data.id) == "string" and data.id:match("^[%w%._%-]+$") and #data.id <= 64 and data.id or nil
	local version = type(data.version) == "string" and data.version:match("^%d[%d%.]*$") and data.version or nil
	local clientVersion = type(data.clientVersion) == "string" and data.clientVersion:match("^%d[%d%.]*$") and data.clientVersion or nil
	if not (id and version and clientVersion) or type(data.items) ~= "table" then return nil end
	local items = {}
	for _, item in ipairs(data.items) do
		if #items >= 12 then break end
		if type(item) == "table" and type(item.text) == "string" and item.text ~= "" then
			local kind = V.UpdateTagColors[item.type] and item.type or "new"
			items[#items + 1] = {type = kind, text = item.text:sub(1, 480)}
		end
	end
	if #items == 0 then return nil end
	return {id = id, version = version, clientVersion = clientVersion, title = type(data.title) == "string"
			and data.title:sub(1, 160) or "", items = items,
		date = type(data.publishedAt) == "string" and data.publishedAt:match("^%d%d%d%d%-%d%d%-%d%d") or nil}
end

function V.FetchLatestRelease(language)
	for attempt = 1, 2 do
		local data, status = V.Api("GET", "/updates/latest?lang=" .. tostring(language or "EN"))
		local release = status == 200 and V.NormalizeRelease(data) or nil
		if release then return release end
		if attempt == 1 then task.wait(1.5) end
	end
	return nil
end

-- The downloaded source must declare exactly the version the release announced. This keeps a stale cache, an
-- error page or an unrelated script from being run, and stops restart loops on a mismatched release.
-- It is not a signature: whoever controls the site controls the script, the same as for the first download.
function V.SourceDeclaresVersion(source, version)
	local declared = source:match('\nV%.ClientVersion = "([%d%.]+)"')
	return declared ~= nil and declared == version
end

function V.FetchScriptSource(expectedVersion)
	local url = V.UpdateScriptUrl .. "?v=" .. tostring(os.time())
	local ok, source = V.Try("update.download", game.HttpGet, game, url)
	if not (ok and type(source) == "string") and HttpFunc then
		local hok, res = V.Try("update.download", HttpFunc, {Url = url, Method = "GET"})
		source = hok and res and res.Body or nil
	end
	if type(source) ~= "string" or #source < 20000 or not source:find("VexroEmotesCleanup", 1, true) then return nil end
	if expectedVersion and not V.SourceDeclaresVersion(source, expectedVersion) then
		V.ReportError("update.version", "downloaded source does not declare version " .. tostring(expectedVersion))
		return nil
	end
	return source
end

-- Opens a dialog without V.Modal's automatic "Cancel" button (the only way out is OK).
local function openUpdateModal(title, build, options)
	V.Modal(title, build, options)
	local panel = V.modal and V.modal:FindFirstChild("Panel")
	local cancel = panel and panel:FindFirstChild("ModalCancel")
	if cancel then cancel.Visible = false end
end

function V.OpenUpdateNotes(release)
	local copy = V.UpdateText()
	local rtl = V.Settings.language == "AR"
	local align = rtl and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
	local acknowledged = false
	openUpdateModal("VEXRO  /  " .. copy.title, function(panel, close)
		local body = V.Make("Frame", {Name = "UpdateNotes", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 312)}, panel)
		local pill = V.Make("TextLabel", {Name = "VersionPill", BackgroundColor3 = V.T.accent, BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = V.T.onAccent
				or Color3.new(),
			Text = copy.version .. " " .. release.version, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 24), AnchorPoint = Vector2.new(rtl
					and 1 or 0, 0), Position = UDim2.new(rtl and 1 or 0, 0, 0, 0)}, body)
		V.Round(pill, 12)
		V.Make("UIPadding", {PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)}, pill)
		if release.date then
			local date = V.Label(body, release.date, 11, true)
			date.Name = "ReleaseDate"
			date.Size = UDim2.new(1, -130, 0, 24)
			date.Position = UDim2.fromOffset(rtl and 0 or 130, 0)
			date.TextXAlignment = Enum.TextXAlignment.Left
		end
		V.Make("TextLabel", {Name = "ReleaseTitle", BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 20, TextColor3 = V.T.text, TextWrapped = true, TextXAlignment = align, TextYAlignment = Enum.TextYAlignment.Top,
			Text = release.title, Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 54)}, body)
		local list = V.Make("ScrollingFrame", {Name = "UpdateItems", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(0, 94), Size = UDim2.new(1, 0, 0, 164),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3, ScrollBarImageColor3 = V.T.dim}, body)
		V.Make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, list)
		for index, item in ipairs(release.items) do
			local row = V.Make("Frame", {
				Name = "Item" .. index, LayoutOrder = index, BackgroundColor3 = V.T.raised, BorderSizePixel = 0,
				AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, -8, 0, 0)
				}, list)
			V.Round(row, 10)
			V.Make("UIPadding", {PaddingBottom = UDim.new(0, 10)}, row)
			local tag = V.Make("TextLabel", {Name = "Tag", BackgroundColor3 = V.UpdateTagColors[item.type], BorderSizePixel = 0, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = Color3.fromRGB(16, 16, 16),
				Text = copy[item.type]
					or item.type, TextTruncate = Enum.TextTruncate.AtEnd, AnchorPoint = Vector2.new(rtl and 1
						or 0, 0), Position = UDim2.new(rtl and 1 or 0, rtl and -10
						or 10, 0, 10), Size = UDim2.fromOffset(84, 22)}, row)
			V.Round(tag, 11)
			V.Make("TextLabel", {Name = "Text", BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 13, TextColor3 = V.T.text, TextWrapped = true, TextXAlignment = align, TextYAlignment = Enum.TextYAlignment.Top,
				AutomaticSize = Enum.AutomaticSize.Y, Text = item.text, Position = UDim2.fromOffset(rtl and 10
						or 104, 10), Size = UDim2.new(1, -114, 0, 0)}, row)
		end
		local confirm = V.Button(body, copy.ok, function()
			if acknowledged then return end
			acknowledged = true
			V.Settings.lastSeenUpdate = release.id
			V.SaveData()
			close()
		end)
		confirm.Name = "ConfirmUpdateNotes"
		confirm.Position = UDim2.fromOffset(0, 268)
		confirm.Size = UDim2.new(1, 0, 0, 42)
		confirm.BackgroundColor3 = V.T.accent
		confirm.TextColor3 = V.T.onAccent or Color3.new()
		end, {width = 580, height = 410})
end

function V.ShowUpdateRestart()
	local copy = V.UpdateText()
	openUpdateModal("VEXRO  /  " .. copy.newVersion, function(panel)
		local body = V.Make("Frame", {Name = "UpdateRestart", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 70)}, panel)
		local label = V.Label(body, copy.restarting, 15)
		label.Name = "RestartText"
		label.Size = UDim2.new(1, 0, 0, 40)
		label.Position = UDim2.fromOffset(0, 10)
		label.TextWrapped = true
		label.TextTruncate = Enum.TextTruncate.None
		label.TextXAlignment = V.Settings.language == "AR" and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
		end, {width = 460, height = 170})
end

-- When a newer version is released, download the script again and start it. Tried once per version per session
-- (loop protection).
function V.RestartForUpdate(release)
	local genv = _genv()
	if genv.VexroUpdateRestartFor == release.clientVersion or not loadstring then return false end
	local source = V.FetchScriptSource(release.clientVersion)
	if not source or not V.Alive() then return false end
	genv.VexroUpdateRestartFor = release.clientVersion
	V.ShowUpdateRestart()
	task.wait(2.6)
	if not V.Alive() then return true end
	local chunk, compileError = loadstring(source)
	if type(chunk) ~= "function" then
		V.ReportError("update.compile", compileError)
		if V.modal then V.modal:Destroy() end
		return false
	end
	-- The new script cleans up this instance first (VexroEmotesCleanup).
	task.spawn(chunk)
	return true
end

function V.CheckForUpdates()
	if not V.Alive() or V.updateCheckStarted then return end
	V.updateCheckStarted = true
	local release = V.FetchLatestRelease(V.Settings.language or "EN")
	if not release or not V.Alive() then return end
	if V.CompareVersions(release.clientVersion, V.ClientVersion) > 0 and V.RestartForUpdate(release) then return end
	if V.Settings.lastSeenUpdate == release.id then return end
	local deadline = os.clock() + 60
	while V.Alive() and ((V.modal and V.modal.Parent) or V.state.languageChoosing) and os.clock() < deadline do task.wait(.25) end
	if not V.Alive() or (V.modal and V.modal.Parent) or V.Settings.lastSeenUpdate == release.id then return end
	V.OpenUpdateNotes(release)
end

-- Refreshes the small texts that are not rebuilt when the language changes at runtime.
V.DefineCopy("usage", {label = "Using Vexro"})
function V.UsingVexroText()
	return V.CopyFor("usage").label
end
function V.RefreshExtraTexts()
	if not V.Alive() then return end
	if V.packFilters then
		for _, key in ipairs({"all", "favorites"}) do
			local button = V.packFilters:FindFirstChild("PackFilter_" .. key)
			if button then button.Text = V.L[key] end
		end
		local moves = V.packFilters:FindFirstChild("PackMovements")
		if moves then moves.Text = V.Txt("Movements") end
		local resetPack = V.packFilters:FindFirstChild("ResetPack")
		if resetPack then resetPack.Text = V.Txt("Default animations") end
	end
	if V.importButton then V.importButton.Text = V.Txt("Import") end
	if V.exportButton then V.exportButton.Text = V.Txt("Export") end
	if V.sharedButton then V.sharedButton.Text = V.Txt("Play together") end
	local caption = V.window and V.window:FindFirstChild("Caption", true)
	if caption and caption.Parent and caption.Parent.Name == "ActiveUsage" then caption.Text = V.UsingVexroText() end
end

-- ===============================================================
-- EMOTE WHEEL
-- ===============================================================
-- A round picker like Roblox's own emote wheel: eight slots, pages, and four lists (favorites, recent, search over every
-- emote, animation packs). Everything else stays in the menu. It opens with the "." key (V.Keybinds.EmoteWheel changes the
-- key) or from Settings. 1-8 pick a slot, F favorites the slot under the pointer, arrows and the mouse wheel turn pages.
do
	local SLOTS, DISC, RING, PAD, HUB = 8, 420, 146, 88, 168
	local HOLDER_W, HOLDER_H = 460, 512
	local MAX_RESULTS = 400
	local DIGITS = {One = 1, Two = 2, Three = 3, Four = 4, Five = 5, Six = 6, Seven = 7, Eight = 8}
	local state = {category = nil, page = 1, query = ""}
	local ui, conns, hovered, searchToken = nil, {}, nil, 0

	local function wheelKey() return V.Keybinds.EmoteWheel or "Period" end

	local function entryFor(id)
		local n = tonumber(id)
		return V.EmotesById[n or id] or {id = n or id, name = tostring(id)}
	end

	local function thumb(e)
		if e.isPack then
			return "rbxthumb://type=BundleThumbnail&id=" .. (tostring(e.id):gsub("anim_", "")) .. "&w=150&h=150"
		end
		return "rbxthumb://type=Asset&id=" .. tostring(e.id) .. "&w=150&h=150"
	end

	-- What the current list holds: favorites and recent come from the player's lists, the others search the catalog.
	local function buildList()
		local query = (state.query:lower():gsub("^%s+", ""):gsub("%s+$", ""))
		local out, key = {}, state.category
		if key == "favorites" or key == "recent" then
			for _, id in ipairs(key == "favorites" and V.Favorites or V.Recent) do
				local e = entryFor(id)
				if query == "" or tostring(e.name):lower():find(query, 1, true) then out[#out + 1] = e end
			end
		else
			for _, e in ipairs(key == "animations" and V.AnimationPacks or V.Emotes) do
				if query == "" or (e._l or tostring(e.name):lower()):find(query, 1, true) then
					out[#out + 1] = e
					if #out >= MAX_RESULTS then break end
				end
			end
		end
		return out
	end

	local function categoryText(key)
		if key == "favorites" then return V.L.favorites end
		if key == "recent" then return V.L.recent end
		if key == "animations" then return V.Txt("Animations") end
		return V.Txt("Search")
	end

	local function pageCount() return math.max(1, math.ceil(#ui.list / SLOTS)) end

	local function showHub(e)
		if not ui then return end
		if e then
			ui.hubName.Text = tostring(e.name)
		else
			ui.hubName.Text = #ui.list == 0 and V.Txt("No results") or V.Txt("Choose an emote")
		end
		ui.hubHint.Text = string.format("%s  ·  %d/%d", categoryText(state.category), state.page, pageCount())
	end

	local function refreshSlot(i)
		local slot = ui.slots[i]
		local e = ui.list[(state.page - 1) * SLOTS + i]
		slot.entry = e
		slot.image.Visible = e ~= nil
		slot.number.TextTransparency = e and 0 or .6
		slot.star.Visible = e ~= nil and not e.isPack
		if e then
			slot.image.Image = thumb(e)
			local fav = V.IsFavorite(e.id)
			slot.starOff.Visible = not fav
			slot.starOn.Visible = fav
			local current = V.state.current
			slot.ring.Transparency = (current and not e.isPack and current.id == e.id) and 0 or 1
		else
			slot.ring.Transparency = 1
		end
	end

	-- Redraw the slots and labels for the page that is showing.
	local function fill()
		if not ui then return end
		state.page = math.clamp(state.page, 1, pageCount())
		for i = 1, SLOTS do refreshSlot(i) end
		ui.pageLabel.Text = state.page .. "/" .. pageCount()
		for key, button in pairs(ui.tabs) do
			local on = key == state.category
			button.BackgroundColor3 = on and V.T.accent or V.T.raised
			button.TextColor3 = on and V.T.onAccent or V.T.text
		end
		ui.search.PlaceholderText = state.category == "animations" and V.Txt("Search animations...") or V.L.search
		showHub(hovered and ui.slots[hovered].entry or nil)
	end

	-- Rebuild the list (category or search changed), then redraw.
	local function render()
		if not ui then return end
		ui.list = buildList()
		fill()
	end

	local function close()
		if not ui then return end
		for _, c in ipairs(conns) do c:Disconnect() end
		conns = {}
		local root = ui.root
		ui, hovered = nil, nil
		-- One more frame: the same key press must not reach the menu's own key handler as "wheel closed" and reopen it.
		task.defer(function() if not ui then V.wheelOpen = false end end)
		if root then root:Destroy() end
	end

	local function choose(e)
		if not e then return end
		close()
		if e.isPack then
			V.ChoosePack(e)
			return
		end
		local current = V.state.current
		if current and current.id == e.id then
			V.StopEmote(false)
			return
		end
		V.StopPlaylist()
		V.PlayEmote(e.id, e.name, {})
	end

	local function favorite(i)
		local slot = ui and ui.slots[i]
		local e = slot and slot.entry
		if not e or e.isPack then return end
		V.ToggleFavorite(e.id)
		if state.category == "favorites" then
			render()
		else
			refreshSlot(i)
			showHub(e)
		end
		V.Try("wheel.cards", function() V.RefreshCards() end)
	end

	local function turn(step)
		if not ui then return end
		local pages = pageCount()
		state.page = (state.page - 1 + step) % pages + 1
		fill()
	end

	local function setCategory(key)
		state.category, state.page = key, 1
		render()
	end

	local function build(openedBy)
		local camera = workspace.CurrentCamera
		local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
		local root = V.Make("TextButton", {
			Name = "EmoteWheel", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(), BackgroundTransparency = .6, BorderSizePixel = 0, ZIndex = 14
			}, V.gui)
		root.Activated:Connect(close)
		local holder = V.Make("Frame", {
			Name = "Holder", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5),
			Size = UDim2.fromOffset(HOLDER_W, HOLDER_H), BackgroundTransparency = 1
			}, root)
		V.Make("UIScale", {Scale = math.clamp(math.min((viewport.X - 24) / HOLDER_W, (viewport.Y - 24) / HOLDER_H), .5, 1) * V.PopupScale()}, holder)

		-- The disc, with a thin line between neighbouring slots.
		local disc = V.Make("Frame", {
			Name = "Disc", AnchorPoint = Vector2.new(.5, 0), Position = UDim2.new(.5, 0, 0, 0), Size = UDim2.fromOffset(DISC, DISC),
			BackgroundColor3 = V.T.bg, BackgroundTransparency = .1, BorderSizePixel = 0, Active = true
			}, holder)
		V.Make("UICorner", {CornerRadius = UDim.new(1, 0)}, disc)
		V.Stroke(disc, V.T.stroke)
		local innerR, outerR = HUB / 2 + 2, DISC / 2 - 4
		for k = 0, SLOTS - 1 do
			local boundary = math.rad(22.5 + 45 * k)
			local mid = (innerR + outerR) / 2
			V.Make("Frame", {
				Name = "Divider", AnchorPoint = Vector2.new(.5, .5), BorderSizePixel = 0,
				Position = UDim2.fromOffset(DISC / 2 + mid * math.sin(boundary), DISC / 2 - mid * math.cos(boundary)),
				Size = UDim2.fromOffset(1, outerR - innerR), Rotation = math.deg(boundary),
				BackgroundColor3 = V.T.text, BackgroundTransparency = .75
				}, disc)
		end

		-- The centre shows the name of the slot under the pointer.
		local hub = V.Make("Frame", {
			Name = "Hub", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5), Size = UDim2.fromOffset(HUB, HUB),
			BackgroundColor3 = V.T.dock, BorderSizePixel = 0
			}, disc)
		V.Make("UICorner", {CornerRadius = UDim.new(1, 0)}, hub)
		V.Stroke(hub, V.T.stroke)
		local hubName = V.Label(hub, "", 16)
		hubName.Name = "HubName"
		hubName.Font = Enum.Font.GothamBold
		hubName.TextWrapped = true
		hubName.TextXAlignment = Enum.TextXAlignment.Center
		hubName.TextYAlignment = Enum.TextYAlignment.Center
		hubName.TextTruncate = Enum.TextTruncate.AtEnd
		hubName.AnchorPoint = Vector2.new(.5, .5)
		hubName.Position = UDim2.new(.5, 0, .5, -8)
		hubName.Size = UDim2.fromOffset(HUB - 28, 80)
		local hubHint = V.Label(hub, "", 11, true)
		hubHint.Name = "HubHint"
		hubHint.TextXAlignment = Enum.TextXAlignment.Center
		hubHint.AnchorPoint = Vector2.new(.5, .5)
		hubHint.Position = UDim2.new(.5, 0, .5, 52)
		hubHint.Size = UDim2.fromOffset(HUB - 24, 18)

		local self = {root = root, slots = {}, tabs = {}, list = {}, hubName = hubName, hubHint = hubHint, openedBy = openedBy}

		for i = 1, SLOTS do
			local angle = math.rad((i - 1) * 45)
			local pad = V.Make("TextButton", {
				Name = "Slot" .. i, Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(.5, .5),
				Position = UDim2.fromOffset(DISC / 2 + RING * math.sin(angle), DISC / 2 - RING * math.cos(angle)),
				Size = UDim2.fromOffset(PAD, PAD), BackgroundColor3 = V.T.accent, BackgroundTransparency = 1, BorderSizePixel = 0
				}, disc)
			V.Make("UICorner", {CornerRadius = UDim.new(1, 0)}, pad)
			local ring = V.Make("UIStroke", {Color = V.T.accent, Thickness = 2, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, pad)
			local image = V.Make("ImageLabel", {
				Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(.5, .5), Position = UDim2.new(.5, 0, .5, -9),
				Size = UDim2.fromOffset(58, 58), ScaleType = Enum.ScaleType.Fit, Visible = false
				}, pad)
			local number = V.Label(pad, tostring(i), 14)
			number.Name = "Number"
			number.TextXAlignment = Enum.TextXAlignment.Center
			number.AnchorPoint = Vector2.new(.5, .5)
			number.Position = UDim2.new(.5, 0, .5, 33)
			number.Size = UDim2.fromOffset(PAD, 18)
			local star = V.Make("TextButton", {
				Name = "Favorite", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, AnchorPoint = Vector2.new(.5, .5),
				Position = UDim2.new(.5, 31, .5, -31), Size = UDim2.fromOffset(26, 26), Visible = false
				}, pad)
			local starOff = V.Icon(star, "favorite", 16, V.T.dim)
			starOff.AnchorPoint = Vector2.new(.5, .5)
			starOff.Position = UDim2.fromScale(.5, .5)
			local starOn = V.Icon(star, "favoriteOn", 16, V.T.accent)
			starOn.AnchorPoint = Vector2.new(.5, .5)
			starOn.Position = UDim2.fromScale(.5, .5)
			starOn.Visible = false
			local slot = {pad = pad, ring = ring, image = image, number = number, star = star, starOff = starOff, starOn = starOn}
			self.slots[i] = slot
			pad.MouseEnter:Connect(function()
				if not ui then return end
				hovered = i
				pad.BackgroundTransparency = slot.entry and .7 or 1
				showHub(slot.entry)
			end)
			pad.MouseLeave:Connect(function()
				if hovered == i then hovered = nil end
				pad.BackgroundTransparency = 1
				if ui then showHub(nil) end
			end)
			pad.Activated:Connect(function() choose(slot.entry) end)
			pad.MouseButton2Click:Connect(function() favorite(i) end)
			star.Activated:Connect(function() favorite(i) end)
		end

		-- Below the disc: the four lists, then search and page buttons.
		local tabY = DISC + 14
		local tabDefs = {
			{"favorites", "favorite"}, {"recent", "recent"}, {"search", "search"}, {"animations", "animations"}
		}
		for n, def in ipairs(tabDefs) do
			local button = V.IconButton(holder, def[2], categoryText(def[1]), function() setCategory(def[1]) end, 109)
			button.Name = "Tab_" .. def[1]
			button.Position = UDim2.fromOffset((n - 1) * 117, tabY)
			self.tabs[def[1]] = button
		end
		local rowY = tabY + 34 + 8
		local search = V.Input(holder, V.L.search, 0)
		search.Name = "WheelSearch"
		search.Position = UDim2.fromOffset(0, rowY)
		search.Size = UDim2.fromOffset(292, 36)
		search.Text = state.query
		search:GetPropertyChangedSignal("Text"):Connect(function()
			searchToken += 1
			local token = searchToken
			task.delay(.2, function()
				if ui and token == searchToken and ui.search == search then
					state.query, state.page = search.Text, 1
					render()
				end
			end)
		end)
		self.search = search
		local prev = V.Button(holder, "‹", function() turn(-1) end, 40)
		prev.Position = UDim2.fromOffset(300, rowY)
		prev.Size = UDim2.fromOffset(40, 36)
		local pageLabel = V.Label(holder, "1/1", 13)
		pageLabel.Name = "PageLabel"
		pageLabel.TextXAlignment = Enum.TextXAlignment.Center
		pageLabel.Position = UDim2.fromOffset(340, rowY + 6)
		pageLabel.Size = UDim2.fromOffset(80, 24)
		self.pageLabel = pageLabel
		local nextButton = V.Button(holder, "›", function() turn(1) end, 40)
		nextButton.Position = UDim2.fromOffset(420, rowY)
		nextButton.Size = UDim2.fromOffset(40, 36)
		return self
	end

	function V.OpenEmoteWheel(openedBy)
		if ui or not V.Alive() or not V.gui or V.state.booting or not V.WheelEnabled() then return end
		if not state.category then
			state.category = #V.Favorites > 0 and "favorites" or (#V.Recent > 0 and "recent" or "search")
		end
		state.page, hovered = 1, nil
		V.wheelOpen = true
		ui = build(openedBy)
		render()
		conns[#conns + 1] = UserInputService.InputBegan:Connect(function(input)
			if not V.Alive() then close() return end
			if input == (ui and ui.openedBy) then return end
			if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
			if UserInputService:GetFocusedTextBox() then return end
			local key = input.KeyCode.Name
			if key == "Escape" or key == wheelKey() then
				close()
			elseif DIGITS[key] then
				local slot = ui and ui.slots[DIGITS[key]]
				if slot and slot.entry then choose(slot.entry) end
			elseif key == "Left" then turn(-1)
			elseif key == "Right" then turn(1)
			elseif key == "F" and hovered then favorite(hovered) end
		end)
		conns[#conns + 1] = UserInputService.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseWheel then turn(input.Position.Z > 0 and -1 or 1) end
		end)
	end

	function V.CloseEmoteWheel() close() end
	function V.ToggleEmoteWheel(openedBy)
		if ui then close() else V.OpenEmoteWheel(openedBy) end
	end
	-- ---------------------------------------------------------------
	-- The wheel is a choice: asked once after the language, changeable in Settings (V.Settings.emoteWheel = true / false).
	-- When it is on, the "." key and a round lightning button (under the menu button) open it.
	-- ---------------------------------------------------------------
	function V.WheelEnabled() return V.Settings.emoteWheel == true end

	local dragMove, dragEnd
	local function clampButton()
		local button = V.wheelButton
		local camera = workspace.CurrentCamera
		if not button or not button.Parent or not camera then return end
		local viewport = camera.ViewportSize
		local p = button.Position
		button.Position = UDim2.fromOffset(
			math.clamp(p.X.Scale * viewport.X + p.X.Offset, 8, math.max(8, viewport.X - 68)),
			math.clamp(p.Y.Scale * viewport.Y + p.Y.Offset, 8, math.max(8, viewport.Y - 68)))
		V.wheelPosition = button.Position
	end

	function V.DestroyWheelButton()
		if dragMove then dragMove:Disconnect() dragMove = nil end
		if dragEnd then dragEnd:Disconnect() dragEnd = nil end
		if V.wheelButton then
			V.wheelButton:Destroy()
			V.wheelButton = nil
		end
	end

	-- A round button with a lightning bolt, next to (under) the menu button. Dragging moves it; a drag is not a click.
	function V.BuildWheelButton()
		V.DestroyWheelButton()
		if not V.WheelEnabled() or not V.gui or not V.open or not V.open.Parent then return end
		local button = V.Button(V.gui, "", function()
			if os.clock() < (V.wheelClickBlockedUntil or 0) then return end
			V.ToggleEmoteWheel()
		end, 60)
		V.wheelButton = button
		button.Name = "OpenWheel"
		button.Size = UDim2.fromOffset(60, 60)
		button.Position = V.wheelPosition or (V.open.Position + UDim2.fromOffset(0, V.IsPhone() and 38 or 72))
		if V.IsPhone() then V.Make("UIScale", {Name = "PhoneScale", Scale = .5}, button) end
		local corner = button:FindFirstChildOfClass("UICorner")
		if corner then corner.CornerRadius = UDim.new(1, 0) end
		V.Stroke(button)
		-- Fluent "Flash" (lightning). Without file access the icons cannot be written, so the menu icon stands in.
		local bolt = V.Icon(button, V.HasFluent("flash") and "flash" or "emote", 34, V.T.accent)
		bolt.Name = "Bolt"
		bolt.AnchorPoint = Vector2.new(.5, .5)
		bolt.Position = UDim2.fromScale(.5, .5)
		-- Follows the menu button: hidden while it is hidden (loading screen, compact layout with the menu open).
		local function sync() if button.Parent then button.Visible = V.open.Visible and V.WheelEnabled() end end
		V.open:GetPropertyChangedSignal("Visible"):Connect(sync)
		sync()
		clampButton()
		local dragInput, origin, startPosition, moved
		button.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragInput, origin, startPosition, moved = input, input.Position, button.Position, false
			end
		end)
		dragMove = UserInputService.InputChanged:Connect(function(input)
			if dragInput and (input == dragInput
					or (dragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
				local delta = input.Position - origin
				if moved or delta.Magnitude > 5 then
					moved = true
					V.wheelClickBlockedUntil = os.clock() + .3
					button.Position = startPosition + UDim2.fromOffset(delta.X, delta.Y)
					clampButton()
					origin, startPosition = input.Position, button.Position
				end
			end
		end)
		dragEnd = UserInputService.InputEnded:Connect(function(input)
			if input == dragInput then
				if moved then V.wheelClickBlockedUntil = os.clock() + .3 end
				dragInput = nil
			end
		end)
	end

	-- After the setting changed (Settings switch or the first question).
	function V.ApplyWheelSetting()
		if V.WheelEnabled() then
			V.BuildWheelButton()
		else
			close()
			V.DestroyWheelButton()
		end
	end

	-- Asked once per account, right after the language is chosen. Returns when the dialog is gone.
	function V.AskEmoteWheelOnStart()
		while V.Alive() and (V.state.booting or V.state.languageChoosing) do task.wait(.2) end
		if not V.Alive() or V.Settings.emoteWheel ~= nil or V.setupShown then return end -- never right after the first-start setup
		local function decide(on)
			if V.Settings.emoteWheel ~= nil then return end
			V.Settings.emoteWheel = on
			V.SaveData()
			V.ApplyWheelSetting()
		end
		V.Modal(V.Txt("Show the emote wheel?"), function(panel, close)
			local keyboard = UserInputService.KeyboardEnabled
			local body = V.Label(panel, keyboard
				and V.Txt("A round picker with favorites, search and animations, next to the menu. Open it with the . key or the lightning button.")
				or V.Txt("A round picker with favorites, search and animations, next to the menu. Open it with the lightning button."), 13, true)
			body.Size = UDim2.new(1, 0, 0, 78)
			body.TextWrapped = true
			body.TextTruncate = Enum.TextTruncate.None
			local yes = V.Button(panel, V.Txt("Show the wheel"), function() decide(true) close() end, 354)
			yes.Name = "WheelYes"
			yes.BackgroundColor3 = V.T.accent
			yes.TextColor3 = V.T.onAccent
			local no = V.Button(panel, V.Txt("No thanks"), function() decide(false) close() end, 354)
			no.Name = "WheelNo"
		end, {height = 350, onClose = function() decide(false) end})
		local dialog = V.modal
		while V.Alive() and dialog and dialog.Parent do task.wait(.2) end
	end
end
-- Advanced playback: start position, emote weight, fade in/out, stopping other animations, focus and focus blur.
-- Opened from one row in the Settings tab; the values are stored in the Vexro Cloud settings.
local LightingService = game:GetService("Lighting")
for _, staleName in ipairs({"VexroFocusDOF", "VexroReflexBloom", "VexroReflexColor"}) do
	local stale = LightingService:FindFirstChild(staleName)
	if stale then stale:Destroy() end
end

V.PlaybackDefaults = {
	playStart = 0, playWeight = 1, playFadeIn = .1, playFadeOut = .1, stopOthers = false, focusCamera = false,
	focusBlur = false, reflexos = false
}
V.PlaybackLimits = {playStart = {0, 10}, playWeight = {.1, 1}, playFadeIn = {0, 2}, playFadeOut = {0, 2}}

V.DefineCopy("playback", {
	done = "Done", reflexos = "Reflections", title = "Advanced playback", hint = "Applied while an emote plays.",
	reset = "Reset to defaults", stopOthers = "Stop other animations", focusCamera = "Focus", focusBlur = "Focus blur",
	playStart = "Start position", playWeight = "Emote weight", playFadeIn = "Fade in", playFadeOut = "Fade out", on = "On",
	off = "Off", sec = "s"
})

function V.PlaybackText(key)
	return V.CopyFor("playback")[key] or key
end

-- Default when nothing is saved; numbers are clamped to their limits (against broken or old cloud data).
function V.PlaySetting(key)
	local value = V.Settings[key]
	local limits = V.PlaybackLimits[key]
	if limits then
		value = tonumber(value)
		if not value or value ~= value then value = V.PlaybackDefaults[key] end
		return math.clamp(value, limits[1], limits[2])
	end
	if value == nil then return V.PlaybackDefaults[key] end
	return value == true
end

function V.PlaybackValues()
	return V.PlaySetting("playFadeIn"), V.PlaySetting("playWeight"), V.PlaySetting("playStart")
end

function V.PlaybackFadeOut() return V.PlaySetting("playFadeOut") end

-- Before a new emote starts, optionally stops the other playing animations (except the emote's own track).
function V.PrepareEmoteTrack(animator, emoteTrack)
	if not V.PlaySetting("stopOthers") then return end
	pcall(function()
		for _, other in ipairs(animator:GetPlayingAnimationTracks()) do
			if other ~= emoteTrack then other:Stop(V.PlaySetting("playFadeIn")) end
		end
	end)
end

-- Focus: a DepthOfField effect that keeps the character sharp and blurs the background while an emote plays.
local function focusActive()
	return V.state.current ~= nil and (V.PlaySetting("focusCamera") or V.PlaySetting("focusBlur"))
end
task.spawn(function()
	local effect
	while V.Alive() do
		local want = focusActive()
		if want and not effect then
			effect = Instance.new("DepthOfFieldEffect")
			effect.Name = "VexroFocusDOF"
			effect.Parent = LightingService
		elseif not want and effect then
			effect:Destroy()
			effect = nil
		end
		if effect then
			local strong = V.PlaySetting("focusBlur")
			effect.FarIntensity = strong and 1 or .45
			effect.NearIntensity = strong and .35 or 0
			effect.InFocusRadius = strong and 8 or 18
			local camera = workspace.CurrentCamera
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if camera and root then effect.FocusDistance = (camera.CFrame.Position - root.Position).Magnitude end
			RunService.Heartbeat:Wait()
		else
			task.wait(.15)
		end
	end
	if effect then effect:Destroy() end
end)

-- Reflections: adds a light bloom and color correction to Lighting. Removed when turned off or when the script stops.
task.spawn(function()
	local bloom, color
	local function clear()
		if bloom then
			bloom:Destroy()
			bloom = nil
		end
		if color then
			color:Destroy()
			color = nil
		end
	end
	while V.Alive() do
		if V.PlaySetting("reflexos") then
			if not (bloom and bloom.Parent) then
				bloom = Instance.new("BloomEffect")
				bloom.Name = "VexroReflexBloom"
				bloom.Intensity = .22
				bloom.Size = 18
				bloom.Threshold = .88
				bloom.Parent = LightingService
			end
			if not (color and color.Parent) then
				color = Instance.new("ColorCorrectionEffect")
				color.Name = "VexroReflexColor"
				color.Contrast = .1
				color.Saturation = .04
				color.Parent = LightingService
			end
		else
			clear()
		end
		task.wait(.3)
	end
	clear()
end)

-- One On/Off row of the advanced playback dialog.
function V.PlaybackToggleRow(list, key, ctx)
	local row = V.Row(list, 48)
	row.Name = "Toggle_" .. key
	row.LayoutOrder = ctx.nextOrder()
	local title = V.Label(row, V.PlaybackText(key), 14)
	title.Position = UDim2.fromOffset(14, 12)
	title.Size = UDim2.new(1, -130, 0, 24)
	title.TextXAlignment = ctx.rtl and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
	local function paint(button)
		local on = V.PlaySetting(key)
		button.Text = on and V.PlaybackText("on") or V.PlaybackText("off")
		button.BackgroundColor3 = on and V.T.accent or V.T.raised
		button.TextColor3 = on and (V.T.onAccent or Color3.new()) or V.T.text
	end
	local button = V.Button(row, "", function(self)
		V.Settings[key] = not V.PlaySetting(key)
		paint(self)
		end, 96)
	V.Right(button)
	paint(button)
	ctx.painters[#ctx.painters + 1] = function() paint(button) end
end

-- One slider row of the advanced playback dialog; the value is rounded to `decimals` places.
function V.PlaybackSliderRow(list, key, decimals, ctx)
	local limits = V.PlaybackLimits[key]
	local low, high = limits[1], limits[2]
	local row = V.Row(list, 60)
	row.Name = "Slider_" .. key
	row.LayoutOrder = ctx.nextOrder()
	local title = V.Label(row, V.PlaybackText(key), 13)
	title.Position = UDim2.fromOffset(14, 8)
	title.Size = UDim2.new(1, -110, 0, 20)
	title.TextXAlignment = ctx.rtl and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
	local valueLabel = V.Label(row, "", 13)
	valueLabel.Name = "Value"
	valueLabel.AnchorPoint = Vector2.new(1, 0)
	valueLabel.Position = UDim2.new(1, -14, 0, 8)
	valueLabel.Size = UDim2.fromOffset(86, 20)
	valueLabel.TextXAlignment = Enum.TextXAlignment.Right
	valueLabel.TextColor3 = V.T.accent
	local rail = V.Make("TextButton", {
		Name = "Rail", Text = "", AutoButtonColor = false, BackgroundColor3 = V.T.raised, BorderSizePixel = 0,
		Position = UDim2.new(0, 14, 0, 40), Size = UDim2.new(1, -28, 0, 8)
		}, row)
	V.Round(rail, 4)
	local fill = V.Make("Frame", {
		Name = "Fill", BackgroundColor3 = V.T.accent, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1)
		}, rail)
	V.Round(fill, 4)
	local knob = V.Make("Frame", {
		Name = "Knob", BackgroundColor3 = V.T.text, BorderSizePixel = 0, AnchorPoint = Vector2.new(.5, .5),
		Position = UDim2.fromScale(0, .5), Size = UDim2.fromOffset(16, 16)
		}, rail)
	V.Round(knob, 8)
	local function paint()
		local value = V.PlaySetting(key)
		local ratio = (value - low) / (high - low)
		fill.Size = UDim2.fromScale(ratio, 1)
		knob.Position = UDim2.fromScale(ratio, .5)
		valueLabel.Text = string.format("%." .. decimals .. "f", value) .. (key == "playWeight" and ""
				or (" " .. V.PlaybackText("sec")))
	end
	local function setFromX(x)
		local width = math.max(rail.AbsoluteSize.X, 1)
		local ratio = math.clamp((x - rail.AbsolutePosition.X) / width, 0, 1)
		local step = 10^-decimals
		V.Settings[key] = math.clamp(math.floor((low + (high - low) * ratio) / step + .5) * step, low, high)
		paint()
		if key == "playWeight" then ctx.applyWeight() end
	end
	local dragging = false
	rail.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	local moved = UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)
	local released = UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
		end
	end)
	row.Destroying:Connect(function()
		moved:Disconnect()
		released:Disconnect()
	end)
	paint()
	ctx.painters[#ctx.painters + 1] = paint
	row:SetAttribute("SetValue", key)
end

function V.ShowPlaybackSettings()
	local rtl = V.Settings.language == "AR"
	-- The values are saved when the dialog opens: Cancel restores them, Done keeps them. Only Done writes to Vexro Cloud.
	local snapshot = {}
	for key in pairs(V.PlaybackDefaults) do snapshot[key] = V.Settings[key] end
	local confirmed, finished = false, false
	local painters = {}
	local function applyWeight()
		if V.anim.track then pcall(function() V.anim.track:AdjustWeight(V.PlaySetting("playWeight")) end) end
	end
	V.Modal("VEXRO  /  " .. V.PlaybackText("title"), function(panel, close)
		local hint = V.Label(panel, V.PlaybackText("hint"), 12, true)
		hint.Name = "PlaybackHint"
		local list = V.Make("ScrollingFrame", {
			Name = "PlaybackList", BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 416),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollBarThickness = 3,
			ScrollBarImageColor3 = V.T.dim
			}, panel)
		V.Stack(list, 8)
		local order = 0
		local function nextOrder()
			order += 1
			return order
		end
		local ctx = {rtl = rtl, nextOrder = nextOrder, painters = painters, applyWeight = applyWeight}
		V.PlaybackToggleRow(list, "stopOthers", ctx)
		V.PlaybackToggleRow(list, "focusCamera", ctx)
		V.PlaybackToggleRow(list, "focusBlur", ctx)
		V.PlaybackToggleRow(list, "reflexos", ctx)
		V.PlaybackSliderRow(list, "playStart", 2, ctx)
		V.PlaybackSliderRow(list, "playWeight", 2, ctx)
		V.PlaybackSliderRow(list, "playFadeIn", 2, ctx)
		V.PlaybackSliderRow(list, "playFadeOut", 2, ctx)
		local reset = V.Button(list, V.PlaybackText("reset"), function()
			for key, value in pairs(V.PlaybackDefaults) do V.Settings[key] = value end
			applyWeight()
			for _, paint in ipairs(painters) do paint() end
			end, 200)
		reset.Name = "ResetPlayback"
		reset.LayoutOrder = nextOrder()
		reset.Size = UDim2.new(1, -2, 0, 40)
		-- Done: saves and closes. (The modal's own Cancel button is below; it restores the values through onClose.)
		local doneButton = V.Button(panel, V.PlaybackText("done"), function()
			if finished then return end
			confirmed = true
			V.SaveData()
			close()
			V.RefreshHUD()
			end, 200)
		doneButton.Name = "DonePlayback"
		doneButton.Size = UDim2.new(1, 0, 0, 40)
		doneButton.BackgroundColor3 = V.T.accent
		doneButton.TextColor3 = V.T.onAccent or Color3.new()
		end, {width = 500, height = 610, onClose = function()
			if finished then return end
			finished = true
			if not confirmed then
				for key in pairs(V.PlaybackDefaults) do V.Settings[key] = snapshot[key] end
				applyWeight()
			end
	end})
end

-- Search trends: the list opens under the empty search box. A search is only reported when the player
-- actually plays an emote found by it, so half-typed words never become trends.
local TREND_ICON = "rbxthumb://type=Asset&id=129818530869054&w=150&h=150"
local TREND_LIMIT = 5
local TREND_REFRESH = 60
local ROW_HEIGHT = 32
V.Trends = {items = {}, fetchedAt = -math.huge, reported = {}}

local function trendLength(text)
	return utf8.len(text) or #text
end

-- Single letters and unfinished words are never sent; short codes such as "r6" are fine.
function V.TrendQuery(raw)
	local query = tostring(raw or ""):lower():gsub("%s+", " "):match("^%s*(.-)%s*$")
	if trendLength(query) > 24 or (trendLength(query) < 3 and not query:match("^%a%d$")) then return nil end
	return query
end

function V.RecordSearch()
	if V.state.tab ~= "emotes" then return end
	local query = V.TrendQuery(V.state.query)
	if not query or V.Trends.reported[query] then return end
	V.Trends.reported[query] = true
	task.spawn(function() V.Call("POST", "/emote/search/record", {query = query}) end)
end

function V.PlayFromCard(id)
	local stopping = V.state.current and V.state.current.id == id
	if not stopping then V.RecordSearch() end
	V.TogglePlay(id)
end

-- Server data is untrusted: only short plain words are shown.
function V.CleanTrends(list)
	local clean = {}
	if type(list) ~= "table" then return clean end
	for _, item in ipairs(list) do
		if #clean < TREND_LIMIT and type(item) == "string" and utf8.len(item) and not item:find("%p") and V.TrendQuery(item) == item then
			clean[#clean + 1] = item
		end
	end
	return clean
end

function V.HideTrends()
	if V.trendPanel then
		V.trendPanel:Destroy()
		V.trendPanel = nil
	end
end

local function canShowTrends()
	return V.Alive() and V.window and V.search and V.search.Parent and V.state.tab == "emotes" and V.search.Text == ""
		and not V.modal and not V.state.languageChoosing
end

function V.DrawTrends()
	V.HideTrends()
	local items = V.Trends.items
	if #items == 0 or not canShowTrends() then return end
	local panel = V.Make("Frame", {
		Name = "SearchTrends", Active = true, Position = UDim2.fromOffset(V.ChromeMetrics and V.ChromeMetrics().left or 208, V.ChromeMetrics and V.ChromeMetrics().search + 40 or 104), BackgroundColor3 = V.T.overlay or V.T.panel,
		BorderSizePixel = 0, Size = UDim2.new(1, -398, 0, 36 + #items * ROW_HEIGHT), ZIndex = 15
	}, V.window)
	V.Round(panel, 10)
	V.Stroke(panel)
	local title = V.Label(panel, V.L.trend, 11, true)
	title.Position = UDim2.fromOffset(14, 6)
	title.Size = UDim2.new(1, -28, 0, 22)
	title.ZIndex = 16
	for index, query in ipairs(items) do
		local row = V.Button(panel, query, function()
			V.HideTrends()
			V.search.Text = query
		end, 100)
		row.Name = "Trend" .. index
		row.Position = UDim2.fromOffset(6, 30 + (index - 1) * ROW_HEIGHT)
		row.Size = UDim2.new(1, -12, 0, ROW_HEIGHT - 2)
		row.BackgroundTransparency = 1
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextTruncate = Enum.TextTruncate.AtEnd
		row.ZIndex = 16
		V.Make("UIPadding", {PaddingLeft = UDim.new(0, 34)}, row)
		V.Make("ImageLabel", {
			Name = "TrendIcon", BackgroundTransparency = 1, Image = TREND_ICON, ImageColor3 = V.T.accent,
			Position = UDim2.new(0, -24, 0.5, -8), Size = UDim2.fromOffset(16, 16), ZIndex = 17
		}, row)
	end
	V.trendPanel = panel
end

-- Shows the cached list at once, then refreshes it at most once a minute.
function V.ShowTrends()
	if not canShowTrends() then return end
	V.DrawTrends()
	if os.clock() - V.Trends.fetchedAt < TREND_REFRESH then return end
	V.Trends.fetchedAt = os.clock()
	task.spawn(function()
		local data = V.Api("GET", "/emote/search/trending")
		if not (V.Alive() and type(data) == "table" and data.ok) then return end
		V.Trends.items = V.CleanTrends(data.trending)
		if V.search and V.search.Parent and V.search:IsFocused() then V.DrawTrends() end
	end)
end

function V.AttachTrends()
	V.trendPanel = nil
	local search = V.search
	search.Focused:Connect(V.ShowTrends)
	search.FocusLost:Connect(function()
		-- A click on a trend row takes the focus first, so the list closes a moment later.
		task.delay(0.2, function()
			if V.search == search and not search:IsFocused() then V.HideTrends() end
		end)
	end)
	search:GetPropertyChangedSignal("Text"):Connect(function()
		if search.Text ~= "" then V.HideTrends() elseif search:IsFocused() then V.ShowTrends() end
	end)
end

-- Compact layout for phones and other short screens. The desktop layout (menu + preview + chat, 1276x740)
-- would be scaled to about half size there and its text becomes unreadable. In compact mode the side panels
-- are hidden and the menu becomes a smaller panel (icon rail, three card columns) that the player can drag
-- around by the logo. The interface size setting (Small ... Large) applies here too.
local COMPACT_BELOW = .7      -- desktop scale under which the compact layout is used
local COMPACT_HEIGHT = 436        -- top bar, search, filters, one full row of compact cards and the playback bar
local COMPACT_WIDTH = 680         -- icon rail and three card columns
local COMPACT_SCALE = .75         -- default size on a phone; the interface size setting multiplies it
V.compact = false

function V.IsCompact(viewport)
	local L = V.Layout
	local side = V.SidePanelsShown and V.SidePanelsShown() and (L.panelGap + L.sideWidth) or 0
	local ok, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
	local topInset = ok and inset and inset.Y or 0
	local desktopFit = math.min((viewport.X - L.screenMarginX) / (L.windowWidth + side),
		(viewport.Y - L.screenMarginY - topInset) / L.windowHeight)
	return desktopFit < COMPACT_BELOW
end

-- Offsets of the browse chrome in both layouts: rail on the left, search in the top strip, status strip at the bottom.
function V.ChromeMetrics()
	local rail = V.RailWidth()
	if V.compact then
		-- Without the status strip the content and the page row move down into its place.
		local hud = V.hud == nil or V.HudVisible()
		return {left = rail + 12, right = 12, search = 8, searchRight = 168, filters = 58,
			contentBottom = hud and 100 or 38, footer = hud and -96 or -34, hud = -64}
	end
	return {left = rail + 22, right = 22, search = 16, searchRight = 232, filters = 116,
		contentBottom = 108, footer = -101, hud = -64}
end

function V.ActionWidth()
	return (V.compact and V.state.tab == "emotes") and 44 or 134
end

function V.ApplyCompactLayout()
	if not (V.window and V.window.Parent and V.searchRow) then return end
	local compact, m = V.compact, V.ChromeMetrics()
	local width = -(m.left + m.right)
	V.searchRow.Position = UDim2.fromOffset(m.left, m.search)
	V.searchRow.Size = UDim2.new(1, -(m.left + m.searchRight), 0, 44)
	for _, bar in ipairs({V.filterBar, V.friendFilterBar, V.playlistBar, V.packFilters}) do
		if bar then
			local inset = compact and 0 or 6 -- inside the segmented strip
			bar.Position = UDim2.fromOffset(m.left + inset, m.filters)
			bar.Size = UDim2.new(1, width - inset * 2, 0, bar.Size.Y.Offset)
		end
	end
	V.footer.Position = UDim2.new(0, m.left, 1, m.footer)
	V.footer.Size = UDim2.new(1, width, 0, 30)
	V.hud.Position = UDim2.new(0, V.RailWidth(), 1, m.hud)
	V.hud.Size = UDim2.new(1, -V.RailWidth(), 0, 64)
	-- Phones: icon-only tabs and no users pill / profile; the labels come back on a large screen.
	V.LayoutTopBar()
	if V.copyAction then V.LayoutCopyAction(false, true) end
	V.HideTrends()
	V.RefreshHUD()
	V.contentRest = nil
	V.UpdateBrowseChrome()
	V.RefreshCards()
	if V.gripFit then V.gripFit() end
	V.UpdateTouchPads()
end

-- Called from V.UpdateScale. Returns true when the compact layout placed the window itself.
function V.UpdateCompactScale(viewport)
	local compact = V.IsCompact(viewport)
	if compact ~= V.compact then
		V.compact = compact
		-- Back on a large screen the window starts centred again instead of at the phone position.
		if not compact then V.window.Position = UDim2.fromScale(.5, .5) end
		V.compactEntered = compact
		V.ApplyCompactLayout()
	end
	if V.open then V.open.Visible = not V.state.booting and not (compact and V.windowRequestedVisible) end
	if not compact then
		V.window.Size = UDim2.fromOffset(V.Layout.windowWidth, V.Layout.windowHeight)
		return false
	end
	-- Stay below Roblox's own top bar (menu and chat buttons), which is taller on phones.
	local ok, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
	local top = ok and inset and inset.Y or 36
	local usable = viewport.Y - top - 12
	local preferred = COMPACT_SCALE * math.clamp(tonumber(V.uiScale) or 1, .45, 1.15)
	local fit = math.clamp(math.min((viewport.X - 16) / (COMPACT_WIDTH + V.DownloadBarSpace()), usable / COMPACT_HEIGHT, preferred), .4, 1)
	V.window.Size = UDim2.fromOffset(COMPACT_WIDTH, COMPACT_HEIGHT)
	V.scale.Scale = fit * V.windowZoom.Value
	-- The panel stays where the player dragged it; with a mouse it is also kept fully on screen and below the top bar.
	if V.compactEntered then
		V.compactEntered = false
		V.window.Position = UDim2.fromOffset(viewport.X / 2, top + (viewport.Y - top) / 2)
	end
	local halfW, halfH = COMPACT_WIDTH * fit / 2, COMPACT_HEIGHT * fit / 2
	local pos = V.window.Position
	local x = pos.X.Scale * viewport.X + pos.X.Offset
	local y = pos.Y.Scale * viewport.Y + pos.Y.Offset
	if not V.TouchUi() then
		local right = math.max(8 + halfW, viewport.X - 8 - halfW)
		x = math.clamp(x, math.min(8 + halfW + V.DownloadBarSpace() * fit, right), right)
		y = math.clamp(y, top + 4 + halfH, math.max(top + 4 + halfH, viewport.Y - 4 - halfH))
	end
	V.window.Position = UDim2.fromOffset(x, y)
	V.previewPanel.Visible = false
	V.UpdateTouchPads()
	return true
end

-- Loading screen. The menu stays hidden until the emote and animation catalogs (3 files) and the Vexro Cloud
-- settings are in, so it never opens empty or rebuilds itself in front of the player. A hard timeout opens it anyway.
local LOADING_STEPS = 3          -- catalog index, first emotes, Vexro Cloud
local LOADING_TIMEOUT = 25
V.loading = {steps = 0, catalog = false, cloud = false}

function V.ShowLoadingScreen()
	if V.loadingGui then V.loadingGui:Destroy() end
	-- The menu has not been built yet, so V.T (its colours) may not exist: resolve the saved theme here.
	if not V.T then V.T = table.clone(V.Themes[V.ResolveThemeName(V.Settings.theme)] or V.Themes.Dark) end
	local gui = V.Make("ScreenGui", {
		Name = "VexroLoading", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 110,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		}, playerGui)
	V.loadingGui = gui
	local card = V.Make("Frame", {
		Name = "Card", AnchorPoint = Vector2.new(.5, .5), Position = UDim2.fromScale(.5, .5), Size = UDim2.fromOffset(320, 196),
		BackgroundColor3 = V.T.bg, BorderSizePixel = 0
		}, gui)
	V.Round(card, 18)
	V.Stroke(card, V.T.modalStroke or V.T.stroke)
	local scale = V.Make("UIScale", {Scale = 1}, card)
	local logo = V.Make("Frame", {
		Name = "Logo", AnchorPoint = Vector2.new(.5, 0), Position = UDim2.new(.5, 0, 0, 24), Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = V.T.accent, BorderSizePixel = 0
		}, card)
	V.Round(logo, 14)
	local logoScale = V.Make("UIScale", {Scale = 1}, logo)
	-- A text mark: icons download later and only the menu is refreshed when they arrive, not this screen.
	V.Make("TextLabel", {
		Name = "Mark", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = "V",
		Font = Enum.Font.GothamBlack, TextSize = 34, TextColor3 = V.T.onAccent
		}, logo)
	local brand = V.Label(card, "VEXRO", 20)
	brand.Font = Enum.Font.GothamBold
	brand.TextXAlignment = Enum.TextXAlignment.Center
	brand.Position = UDim2.fromOffset(0, 86)
	brand.Size = UDim2.new(1, 0, 0, 26)
	local version = V.Label(card, "EMOTE  /  V6", 10, true)
	version.TextXAlignment = Enum.TextXAlignment.Center
	version.Position = UDim2.fromOffset(0, 112)
	version.Size = UDim2.new(1, 0, 0, 16)
	local status = V.Label(card, V.L.loading, 12, true)
	status.Name = "Status"
	status.TextXAlignment = Enum.TextXAlignment.Center
	status.Position = UDim2.fromOffset(20, 140)
	status.Size = UDim2.new(1, -40, 0, 18)
	local rail = V.Make("Frame", {
		Name = "Progress", Position = UDim2.new(0, 40, 0, 168), Size = UDim2.new(1, -80, 0, 4),
		BackgroundColor3 = V.T.progress or V.T.raised, BorderSizePixel = 0, ClipsDescendants = true
		}, card)
	V.Round(rail, 2)
	local fill = V.Make("Frame", {Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = V.T.accent, BorderSizePixel = 0}, rail)
	V.Round(fill, 2)
	local started = os.clock()
	local shown = 0
	V.loadingConn = RunService.Heartbeat:Connect(function(dt)
		if not gui.Parent then return end
		local cam = workspace.CurrentCamera
		if cam then scale.Scale = math.clamp(math.min((cam.ViewportSize.X - 32) / 320, (cam.ViewportSize.Y - 32) / 196, 1), .6, 1) end
		local target = V.loading.steps / LOADING_STEPS
		shown += (target - shown) * math.min(1, dt * 6)
		fill.Size = UDim2.fromScale(math.max(.04, shown), 1)
		local reduced = V.Motion and V.Motion.Reduced()
		logoScale.Scale = reduced and 1 or 1 + .04 * math.sin((os.clock() - started) * 4)
		status.Text = V.loading.catalog and V.CloudText and V.CloudText().checking or V.L.loading
	end)
	track(V.loadingConn)
end

-- Called whenever a loading step finishes; opens the menu (or the first-run language picker) when everything is in.
function V.LoadingStep(kind)
	local l = V.loading
	if kind == "file" then l.steps = math.min(LOADING_STEPS - 1, l.steps + 1) end
	if kind == "catalog" and not l.catalog then
		l.catalog = true
		l.steps = math.min(LOADING_STEPS - 1, l.steps + 1)
	end
	if kind == "cloud" and not l.cloud then
		l.cloud = true
		l.steps += 1
	end
	if l.finished then return end
	local ready = l.catalog and (l.cloud or V.state.languageChoosing)
	if ready or kind == "timeout" then V.FinishLoading() end
end

function V.FinishLoading()
	local l = V.loading
	if l.finished or not V.Alive() then return end
	l.finished = true
	l.steps = LOADING_STEPS
	V.state.booting = false
	if V.loadingConn then V.loadingConn:Disconnect() end
	local gui = V.loadingGui
	V.loadingGui = nil
	if gui then
		local card = gui:FindFirstChild("Card")
		if card and V.Motion and not V.Motion.Reduced() then
			V.Motion.To(card.UIScale, {Scale = card.UIScale.Scale * .96}, V.Motion.tokens.exit)
		end
		task.delay(.2, function() gui:Destroy() end)
	end
	if V.open then V.open.Visible = not (V.compact and not V.state.languageChoosing) end
	if V.state.languageChoosing and not l.pickerOpened then
		l.pickerOpened = true
		-- The picker restores this visibility when it closes: the menu opens right after the language is chosen.
		V.windowRequestedVisible = true
		V.OpenLanguagePicker(true)
	elseif not V.state.languageChoosing then
		V.SetWindowVisible(true, true)
	end
end

function V.HideForLoading()
	if V.state.booting and V.window then
		V.windowRequestedVisible = false
		V.window.Visible = false
		if V.open then V.open.Visible = false end
	end
end

task.delay(LOADING_TIMEOUT, function()
	if V.Alive() and not V.loading.finished then V.LoadingStep("timeout") end
end)

-- Right Shift opens the menu. While the menu is open in first person (or with a centre-locked mouse) the cursor
-- is freed, and the game gets its lock back when the menu closes.
do
	local STEP, ACTION = "VexroFreeMouse", "VexroMenuKey"
	local free = {active = false}

	-- Works with Roblox's own camera and with games that drive a custom first person camera.
	function V.IsFirstPerson()
		if player.CameraMode == Enum.CameraMode.LockFirstPerson then return true end
		local camera = workspace.CurrentCamera
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		if not camera or not head then return false end
		local near = (camera.CFrame.Position - head.Position).Magnitude
		if near <= 1.5 then return true end
		if near > 3 then return false end
		-- The camera sits a little off the head: also require a hidden head or a fully zoomed in camera.
		return (head.LocalTransparencyModifier or 0) >= .9 or (camera.CFrame.Position - camera.Focus.Position).Magnitude <= 1
	end

	-- Right Shift stays with the player when they gave it to an emote or to "cancel emote".
	function V.RightShiftOpensMenu()
		return V.Keybinds.CancelEmote ~= "RightShift" and not (V.KeyToEmote and V.KeyToEmote.RightShift)
	end

	-- Once the player has picked a key, only that key opens the menu. Until then it is L and Right Shift.
	function V.IsMenuKey(key)
		if V.Settings.menuKeyPrompt == "chosen" then return key == (V.Keybinds.OpenMenu or "L") end
		return key == (V.Keybinds.OpenMenu or "L") or (key == "RightShift" and V.RightShiftOpensMenu())
	end

	-- The key the interface tells the player about.
	function V.MenuKeyName()
		local key = V.Keybinds.OpenMenu or "L"
		if V.Settings.menuKeyPrompt == "chosen" or key ~= "L" then return key end
		return V.RightShiftOpensMenu() and "RightShift" or key
	end

	local DIGITS = {Zero = "0", One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9"}
	function V.KeyLabel(name)
		return DIGITS[name] or (tostring(name):gsub("(%l)(%u)", "%1 %2"))
	end

	-- Keys the game or Roblox needs, and keys already used by an emote, cannot open the menu.
	local BLOCKED = {Unknown = true, Escape = true, Slash = true, Space = true, Return = true, Backspace = true}
	function V.MenuKeyProblem(key)
		if BLOCKED[key] or V.IsMovementKey(key) or key == (V.Keybinds.CancelEmote or "X") then return true end
		for _, bind in pairs(V.Keybinds) do
			if type(bind) == "table" and bind.key == key then return true end
		end
		return false
	end

	function V.ChooseMenuKey(firstTime)
		local selected = V.MenuKeyName()
		local preview, status
		local function handle(key)
			if key == "Unknown" or not preview then return end
			if V.MenuKeyProblem(key) then
				status.Text = V.Txt("That key cannot be used. Choose another one.")
				return
			end
			selected = key
			preview.Text = V.KeyLabel(key)
			status.Text = V.Txt("Press a key to select it.")
		end
		V.Modal(V.Txt("Menu key"), function(panel, close)
			local body = V.Label(panel, V.Txt("Choose the key that opens the menu. You can change it later in Settings."), 13, true)
			body.Size = UDim2.new(1, 0, 0, 38)
			body.TextWrapped = true
			body.TextTruncate = Enum.TextTruncate.None
			preview = V.Button(panel, V.KeyLabel(selected), function() end, 354)
			preview.Name = "MenuKeyPreview"
			preview.Size = UDim2.fromOffset(354, 52)
			preview.TextSize = 20
			status = V.Label(panel, V.Txt("Press a key to select it."), 12, true)
			status.Name = "MenuKeyStatus"
			status.Size = UDim2.new(1, 0, 0, 32)
			status.TextWrapped = true
			status.TextTruncate = Enum.TextTruncate.None
			status.TextXAlignment = Enum.TextXAlignment.Center
			local save = V.Button(panel, V.Txt("Save"), function()
				V.Keybinds.OpenMenu = selected
				V.Settings.menuKeyPrompt = "chosen"
				V.SaveData()
				close()
				if V.state.tab == "settings" then V.RenderSettings() end
			end, 354)
			save.Name = "SaveMenuKey"
			save.BackgroundColor3 = V.T.accent
			save.TextColor3 = V.T.onAccent
		end, {height = 310, onClose = function() if V.menuKeyPicker == handle then V.menuKeyPicker = nil end end})
		V.menuKeyPicker = handle
		local cancel = V.modal and V.modal:FindFirstChild("ModalCancel", true)
		if firstTime and cancel then
			cancel.Text = V.Txt("Skip")
			cancel.Activated:Connect(function()
				if V.Settings.menuKeyPrompt == nil then
					V.Settings.menuKeyPrompt = "skipped"
					V.SaveData()
				end
			end)
		end
	end

	-- Asked once per account, only with a keyboard. Returns when the dialog is gone.
	function V.AskMenuKeyOnStart()
		while V.Alive() and (V.state.booting or V.state.languageChoosing) do task.wait(.2) end
		if not V.Alive() or not UserInputService.KeyboardEnabled then return end
		if V.Settings.setupDone == true then return end -- the first-start setup already asked for the key
		if V.Settings.menuKeyPrompt ~= nil or (V.Keybinds.OpenMenu or "L") ~= "L" then return end
		V.ChooseMenuKey(true)
		local dialog = V.modal
		while V.Alive() and dialog and dialog.Parent do task.wait(.2) end
	end

	-- A hint above the users card. Only where it is true: a keyboard, the desktop layout and a free Right Shift.
	function V.RefreshMenuHint()
		local sidebar = V.window and V.window.Parent and V.window:FindFirstChild("Sidebar")
		if not sidebar then return end
		local hint = sidebar:FindFirstChild("MenuHint")
		if not hint then
			hint = V.Make("Frame", {
				Name = "MenuHint", BackgroundTransparency = 1, Position = UDim2.new(0, 16, 1, -232), Size = UDim2.fromOffset(152, 22)
				}, sidebar)
			local keycap = V.Make("TextLabel", {
				Name = "Key", Text = "", Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = V.T.text,
				BackgroundColor3 = V.T.raised, BorderSizePixel = 0, Size = UDim2.fromOffset(70, 22), TextScaled = true
				}, hint)
			V.Make("UITextSizeConstraint", {MaxTextSize = 10, MinTextSize = 7}, keycap)
			V.Round(keycap, 6)
			V.Stroke(keycap)
			local action = V.Label(hint, "", 11, true)
			action.Name = "Action"
			action.Position = UDim2.fromOffset(76, 0)
			action.Size = UDim2.new(1, -76, 1, 0)
			-- long translations shrink instead of being cut off
			action.TextScaled = true
			V.Make("UITextSizeConstraint", {MaxTextSize = 11, MinTextSize = 7}, action)
		end
		hint.Visible = not V.compact and UserInputService.KeyboardEnabled == true
		hint.Key.Text = V.KeyLabel(V.MenuKeyName())
		hint.Action.Text = V.Txt("Open menu")
	end

	local function menuOpen()
		if V.cleaned or not V.state or V.state.booting then return false end
		return V.windowRequestedVisible == true or V.state.languageChoosing == true
	end

	-- A visible "Modal" button makes the engine stop the camera from using the mouse, even if a game re-locks it.
	local function modalButton()
		local button = free.button
		if not (button and button.Parent == V.gui) then
			if button then button:Destroy() end
			button = V.Make("TextButton", {
				Name = "MouseRelease", Modal = true, Visible = false, Size = UDim2.fromOffset(0, 0),
				BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false
				}, V.gui)
			free.button = button
		end
		return button
	end

	function V.RestoreMouse()
		if free.button then free.button.Visible = false end
		if not free.active then return end
		free.active = false
		UserInputService.MouseIconEnabled = free.icon
		-- Roblox's camera and most games lock again by themselves. Only a lock that was set once is put back,
		-- and only if the player is still in the same view as when it was taken.
		if free.lock and not free.reasserted and V.IsFirstPerson() == free.lockFirst then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		end
	end

	-- Runs after the camera (render step) and again on Heartbeat, after scripts that lock on RenderStepped.
	local function apply(rendering)
		if not (UserInputService.MouseEnabled and V.gui and menuOpen()) then
			V.RestoreMouse()
			return
		end
		local locked = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
		local first = V.IsFirstPerson()
		if locked or first then
			if not free.active then
				free.active, free.icon = true, UserInputService.MouseIconEnabled
				free.lock, free.reasserted = false, false
			end
			if locked then
				if free.lock then free.reasserted = true else free.lock, free.lockFirst = true, first end
			end
			free.needed = true
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		end
		if rendering then
			modalButton().Visible = free.needed == true
			free.needed = false
		end
	end

	pcall(function() RunService:UnbindFromRenderStep(STEP) end)
	pcall(function()
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value + 10, function() apply(true) end)
	end)
	local hintAt = 0
	track(RunService.Heartbeat:Connect(function()
		apply(false)
		if not V.cleaned and os.clock() - hintAt >= .5 then
			hintAt = os.clock()
			V.RefreshMenuHint()
		end
	end))

	-- Right Shift is also a Roblox shift lock key and the menu key of many hubs. It is kept away from them only
	-- when the player picked it as their own menu key.
	pcall(function()
		game:GetService("ContextActionService"):BindActionAtPriority(ACTION, function()
			local mine = V.Settings.menuKeyPrompt == "chosen" and V.Keybinds.OpenMenu == "RightShift"
			return mine and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
		end, false, 3000, Enum.KeyCode.RightShift)
	end)

	function V.CleanupMouse()
		pcall(function() RunService:UnbindFromRenderStep(STEP) end)
		pcall(function() game:GetService("ContextActionService"):UnbindAction(ACTION) end)
		V.RestoreMouse()
	end
end

function V.Cleanup(restarting)
	if V.cleaned then return end
	V.cleaned = true
	task.spawn(V.FlushErrorStats)
	V.CleanupGlass()
	V.CleanupMouse()
	V.StopPlaylist()
	V.anim.playRequest = (V.anim.playRequest or 0) + 1
	V.CleanupPreview()
	if V.anim.track then
		pcall(function()
			V.anim.track:Stop(0.1)
			V.anim.track:Destroy()
		end)
	end
	V.DisableCopy()
	for _, conn in ipairs(V.conns) do conn:Disconnect() end
	if V.dragMove then V.dragMove:Disconnect() end
	if V.dragEnd then V.dragEnd:Disconnect() end
	if V.openDragMove then V.openDragMove:Disconnect() end
	if V.openDragEnd then V.openDragEnd:Disconnect() end
	if V.orbitMove then V.orbitMove:Disconnect() end
	if V.orbitEnd then V.orbitEnd:Disconnect() end
	if V.gripMove then V.gripMove:Disconnect() end
	if V.gripEnd then V.gripEnd:Disconnect() end
	if V.gui then V.gui:Destroy() end
	if V.loadingGui then V.loadingGui:Destroy() end
	if V.loadingConn then V.loadingConn:Disconnect() end
	for _, animation in pairs(V.anim.cache) do pcall(function() animation:Destroy() end) end
	-- Wake startup threads that wait on these, so they see the script is gone and end.
	if V.languageGate then V.languageGate.Open() end
	if V.catalogGate then V.catalogGate.Open() end
	if _genv().VexroSessionToken == mySessionToken then _genv().VexroSessionToken = nil end
	-- Let go of the big tables: a copy that is replaced by a re-execution must not keep its catalog in memory.
	for _, key in ipairs({"Emotes", "EmotesById", "AnimationPacks", "productInfo", "productPending", "iconCache", "iconPending"}) do
		if type(V[key]) == "table" then V[key] = {} end
	end
	V.filterCache = nil
	if not restarting then task.spawn(function() V.Call("POST", "/session/disconnect", {}) end) end
end
_genv().VexroEmotesCleanup = V.Cleanup

-- Feedback window, shared by all Vexro scripts and loaded from the API when it is needed.
--   "exit": why are you leaving? Asked once per player, only after the player closed the menu with the close button.
--   "request": feature request, opened by the button in the title bar.
-- It runs on its own, so a failure (offline, blocked) changes nothing for the menu.
function V.OpenFeedback(mode)
	if V.feedbackLoading then return end
	V.feedbackLoading = true
	task.spawn(function()
		local ok = pcall(function()
			local chunk = loadstring(V.FetchSite("/api/exit-survey/client"))
			chunk()({mode = mode, script = "emote", language = V.Settings.language, version = V.ClientVersion, theme = V.Settings.theme})
		end)
		V.feedbackLoading = false
		if not ok and V.Alive() then V.Notify(V.Txt("Request a feature"), V.L.netFail) end
	end)
end

-- Feature requests the owner has built: the player is told on screen. The requests sent from this device are listed in a local
-- file by the shared feedback module (VexroFeatureRequests_<id>.json, or memory without file access); nothing is downloaded or
-- asked while there is none that has not been told yet.
local function hasOpenRequests()
	local file = "VexroFeatureRequests_" .. tostring(player.UserId) .. ".json"
	local ok, list = pcall(function()
		if type(isfile) == "function" and type(readfile) == "function" and isfile(file) then return HttpService:JSONDecode(readfile(file)) end
		return _genv().VexroFeatureRequests
	end)
	if ok and type(list) == "table" then
		for _, item in ipairs(list) do
			if type(item) == "table" and not item.notified then return true end
		end
	end
	return false
end
function V.CheckFeatureRequests()
	if not hasOpenRequests() then return end
	V.noticeChunk = V.noticeChunk or loadstring(V.FetchSite("/api/exit-survey/client"))
	V.noticeChunk()({
		mode = "notify", script = "emote", language = V.Settings.language, version = V.ClientVersion, theme = V.Settings.theme,
		notify = function(title, body) if V.Alive() then V.Notify(title, body) end end
	})
end
-- Once after the menu is loaded (so an answer that came while the script was closed shows right away), then every two minutes.
-- First report 45 s after the menu is up (this counts the session and early failures), then every 5 minutes if something was counted.
function V.StartErrorStats()
	while V.Alive() and (V.state.booting or V.state.languageChoosing) do task.wait(.5) end
	for _ = 1, 90 do
		if not V.Alive() then return end
		task.wait(.5)
	end
	while V.Alive() do
		V.FlushErrorStats()
		for _ = 1, 60 do
			if not V.Alive() then return end
			task.wait(5)
		end
	end
end
function V.StartFeatureNotices()
	while V.Alive() and (V.state.booting or V.state.languageChoosing) do task.wait(.5) end
	while V.Alive() do
		V.Try("startup.requests", V.CheckFeatureRequests)
		for _ = 1, 24 do
			if not V.Alive() then return end
			task.wait(5)
		end
	end
end

V.LoadLocal()
V.LoadMobileQuick()
V.LoadQuickRailSpot()
local needsLanguageChoice = false -- the first-start setup carries the language button
V.SetLanguage(V.Settings.language or "EN")
if not V.Alive() then return end
V.RebuildFavSet()
V.RebuildKeyMap()
V.state.booting = true
V.ShowLoadingScreen()
V.BuildUI()
V.HideForLoading()
-- First run: the language picker opens once loading has finished (V.FinishLoading).
if needsLanguageChoice then V.state.languageChoosing = true end
-- Opens when the first-run language choice is done (right away when no choice is needed).
V.languageGate = V.Gate()
if not needsLanguageChoice then V.languageGate.Open() end
-- Opens when the catalogs are in (or their download gave up).
V.catalogGate = V.Gate()

track(UserInputService.InputBegan:Connect(function(input, processed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if UserInputService:GetFocusedTextBox() then return end
	if V.menuKeyPicker then
		V.menuKeyPicker(input.KeyCode.Name)
		return
	end
	if V.state.languageChoosing or V.setupOpen then return end
	-- While the emote wheel is open it reads the keys itself (1-8, F, arrows, Escape).
	if V.wheelOpen then return end
	local key = input.KeyCode.Name
	if V.captureKey then
		V.HandleCapturedKey(key)
		return
	end
	local menuKey = V.IsMenuKey(key)
	-- Right Shift is taken by shift lock (and by our own sink), so it arrives as "processed".
	if processed and not (menuKey and key == "RightShift") then return end
	if menuKey then
		V.SetWindowVisible(not V.windowRequestedVisible, true)
	elseif key == (V.Keybinds.EmoteWheel or "Period") and V.WheelEnabled() and not V.KeyToEmote[key] then
		V.ToggleEmoteWheel(input)
	elseif key == (V.Keybinds.CancelEmote or "X") then
		V.StopEmote(false)
	elseif V.KeyToEmote[key] then V.TogglePlay(V.KeyToEmote[key]) end
end))
track(player.CharacterAdded:Connect(function(character)
	-- Still marked as playing here when the track had not reported its stop before the new character arrived.
	local resume = V.state.resumeEmote or V.state.current
	V.state.resumeEmote = nil
	V.StopEmote(true)
	if resume and V.Settings.keepOnRespawn ~= false then
		-- Any emote the player starts or stops themselves clears this (see PlayEmote and StopEmote).
		V.state.resumeActive = resume
		task.spawn(function()
			-- The new character is still being dressed for a moment, which can reset its animator and stop a track.
			local waited = 0
			while V.Alive() and waited < 8 and not (V.GetHumanoid() and V.GetAnimator() and player:HasAppearanceLoaded()) do
				waited = waited + task.wait(.2)
			end
			task.wait(.6)
			-- A looping emote never ends by itself, so a stop right after starting it came from the reset: start it again.
			local attempts = V.Settings.loopEmote == false and 1 or 3
			for _ = 1, attempts do
				if not V.Alive() or V.state.resumeActive ~= resume or V.state.current then break end
				V.PlayEmote(resume.id, resume.name, {silent = true, resume = true})
				task.wait(1.5)
			end
			if V.state.resumeActive == resume then V.state.resumeActive = nil end
		end)
	end
	if next(V.PackSlots()) ~= nil then
		task.delay(1, function()
			-- Roblox writes the avatar's own animations while the appearance loads; a pack put on earlier would be half
			-- overwritten.
			local waited = 0
			while V.Alive() and player.Character == character and waited < 15 do
				local ok, loaded = pcall(player.HasAppearanceLoaded, player)
				if not ok or loaded then break end
				waited += task.wait(0.25)
			end
			if not V.Alive() or player.Character ~= character then return end
			V.ReapplyPacks()
		end)
	end
end))
-- Laying the menu out costs a lot on a phone (touch pads, shortcut buttons), so it runs when something it depends on
-- changed, and four times a second for everything else, instead of on every frame.
do
	local seen, lastLayout = {}, 0
	local function see(i, value)
		if seen[i] == value then return false end
		seen[i] = value
		return true
	end
	local function layoutChanged()
		local window, camera, bar = V.window, workspace.CurrentCamera, V.downloadBar
		if not (window and V.scale and camera) then return false end
		local changed = see(1, window)
		changed = see(2, camera.ViewportSize) or changed
		changed = see(3, window.Position) or changed
		changed = see(4, window.Size) or changed
		changed = see(5, window.Visible) or changed
		changed = see(6, V.scale.Scale) or changed
		changed = see(7, V.windowZoom and V.windowZoom.Value) or changed
		changed = see(8, V.uiScale) or changed
		changed = see(9, V.windowRequestedVisible) or changed
		changed = see(10, V.state.booting) or changed
		changed = see(11, bar and bar.presence.Value) or changed
		changed = see(12, bar and bar.fill.Size) or changed
		return changed
	end
	track(RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if not layoutChanged() and now - lastLayout < .25 then return end
		lastLayout = now
		V.UpdateScale()
		layoutChanged() -- remember what the layout itself just set
	end))
end

V.state.loadingCatalog = true
task.spawn(function()
	local function first()
		if not V.Alive() then return end
		V.RefreshCards()
		V.LoadingStep("catalog")
	end
	local function pass()
		V.state.loadingCatalog = false
		V.catalogGate.Open()
		V.CatalogGrew()
	end
	V.Try("catalog.load", V.LoadCatalog, first, pass)
	first()
	pass()
end)
task.spawn(function()
	V.languageGate.Wait()
	if not V.Alive() then return end
	local startupLanguage = V.state.startupLanguage
	local registered = V.Register()
	if not V.Alive() then return end
	V.SetLanguage(startupLanguage or V.Settings.language or "EN")
	V.RebuildFavSet()
	V.RebuildKeyMap()
	V.ApplyCopySetting()
	-- The interface size chosen earlier (kept in the local save only; positions are not kept).
	local savedScale = tonumber(V.Settings.windowScale)
	V.uiScale = savedScale and math.clamp(savedScale, .45, 1.15) or V.uiScale
	V.BuildUI()
	if not V.Alive() then return end
	V.HideForLoading()
	V.RefreshCards()
	V.LoadingStep("cloud")
	if registered then
		V.ApplyFriendSyncSetting(V.Settings.syncEmote ~= false)
		V.StartLoops()
	else V.Notify(V.Txt("Offline mode"), V.L.netFail) end
	if startupLanguage then
		V.SaveData()
		V.state.startupLanguage = nil
	end
	-- Cloud can answer before the catalogs: the counts and the saved animation pack only exist once they are in.
	task.spawn(function()
		V.catalogGate.Wait()
		if not V.Alive() then return end
		if registered then
			V.Notify("Vexro V7", string.format(V.Txt("%d emotes"), #V.Emotes) .. " · " .. tostring(#V.AnimationPacks) .. " " .. V.L.animations)
		end
		-- The "last played" shortcut in the empty playback bar needs the catalog's names.
		V.RefreshHUD()
		V.ReapplyPacks()
		-- Off by default: starts the emote played last, once the character is dressed.
		if V.Settings.autoPlayLast == true and V.Recent[1] then
			local waited = 0
			while V.Alive() and waited < 10 and not (V.GetHumanoid() and V.GetAnimator() and player:HasAppearanceLoaded()) do
				waited = waited + task.wait(.25)
			end
			task.wait(.6)
			local last = V.EmotesById[V.Recent[1]]
			if V.Alive() and last and not V.state.current then V.PlayEmote(last.id, last.name, {silent = true, resume = true}) end
		end
	end)
	-- After the language is chosen and the cloud settings are in: restart into a newer version, or show the update notes once.
	-- The menu key question comes first; the update dialog never opens on top of it.
	task.spawn(V.StartFeatureNotices)
	task.spawn(V.StartErrorStats)
	task.spawn(function()
		V.Try("startup.setup", V.AskSetupOnStart)
		V.Try("startup.wheel", V.AskEmoteWheelOnStart)
		V.Try("startup.menuKey", V.AskMenuKeyOnStart)
		if V.Alive() then V.Try("startup.updates", V.CheckForUpdates) end
	end)
end)
