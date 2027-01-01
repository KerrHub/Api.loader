--Made by Soren Roblox:Oyuncu15q Discord:_ege.
-- Vexro UI Template (UI-Only Edition) | design: Vexro Emote 6.5 / Vexro Hub
-- Preserves the full Vexro UI core, themes, 12-language system, pickers, onboarding,
-- glass blur, side panels, dock, and KerrHub Brookhaven config without feature loops/actions.

-- ===============================================================
-- SCRIPT CONFIG
-- ===============================================================
local SCRIPT = {
	id = "bh",
	name = "KERR HUB",
	short = "HUB - BROOKHAVEN  /  V1.1",
	version = "Kerr Hub BH 1.1",
	folder = "KerrBrookhaven",
	game = "Brookhaven RP",
	openIcon = "138865425844249",
	discord = "https://discord.gg/QxRKp9wNeE",
}

local KEY = "VexroUI_" .. SCRIPT.id
local _g = (type(getgenv) == "function" and getgenv()) or _G
local function setId()
	if type(setthreadidentity) == "function" then pcall(setthreadidentity, 8) end
end
setId()
if _g[KEY .. "Cleanup"] then
	pcall(_g[KEY .. "Cleanup"])
	_g[KEY .. "Cleanup"] = nil
end

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui", 10)
if not playerGui then return end

local V = {
	conns = {}, uiConns = {}, Flags = {}, Setters = {}, Defaults = {}, Tickers = {},
	pages = {}, tabButtons = {}, alive = true, loading = false, compact = false, KeyFlags = {},
	cfgName = "default", state = {tab = nil},
	Translations = {}, LocaleData = {}, LocaleFallbacks = {}, LocaleFetching = {},
	localeFallback = nil, Missing = {}, Known = {},
	LANG_CODES = {"TR", "EN", "ES", "AR", "FR", "HI", "PT", "RU", "DE", "ID", "JA", "KO"},
	iconAssets = {}, iconWaiters = {}, Callbacks = {}, Paints = {}, touchPads = {},
	hubServerUsers = {},
}
local F = {}

local function track(c) V.conns[#V.conns + 1] = c; return c end
local function uiTrack(c) V.uiConns[#V.uiConns + 1] = c; return c end

-- ===============================================================
-- THEME & PALETTES
-- ===============================================================
local T = {
	bg = Color3.fromRGB(13, 13, 13), panel = Color3.fromRGB(13, 13, 13), raised = Color3.fromRGB(30, 30, 30),
	text = Color3.fromRGB(255, 255, 255), dim = Color3.fromRGB(160, 160, 160), accent = Color3.fromRGB(255, 255, 255),
	onAccent = Color3.fromRGB(0, 0, 0), stroke = Color3.fromRGB(44, 44, 44), rule = Color3.fromRGB(30, 30, 30),
	selection = Color3.fromRGB(30, 30, 30), overlay = Color3.fromRGB(18, 18, 18), modalStroke = Color3.fromRGB(58, 58, 58),
	good = Color3.fromRGB(120, 255, 120), bad = Color3.fromRGB(255, 90, 90),
}
V.T = T

local function hexColor(h)
	return Color3.fromRGB(tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16))
end

V.ThemePalettes = {
	Red = {"60241E", "95271D", "B34A44", "E77B49"},
	Green = {"092328", "12544F", "2A835F", "8BBB92"},
	Blue = {"293681", "4274D9", "95CCDD", "D0E7E6"},
	Brown = {"000000", "1F150C", "412D15", "E1DCC9"},
	Purple = {"4C2365", "7F5D99", "9E7EB5", "C4A4DA"},
}
V.ThemeOrder = {"Dark", "Purple", "Blue", "Green", "Red", "Light", "Brown", "DarkGlass"}
V.Themes = {}
do
	local function gray(n) return Color3.fromRGB(n, n, n) end
	local dark = {
		bg = gray(13), panel = gray(13), surface = gray(18), raised = gray(30), text = gray(255), dim = gray(160), accent = gray(255),
		onAccent = gray(0), art = gray(24), artHover = gray(32), stroke = gray(44), rule = gray(30), input = gray(22), dock = gray(8),
		progress = gray(34), overlay = gray(18), selection = gray(30), modalStroke = gray(58),
	}
	V.Themes.Dark = dark
	local light = {
		bg = Color3.fromRGB(242, 243, 247), panel = Color3.fromRGB(255, 255, 255), raised = Color3.fromRGB(225, 228, 237),
		text = Color3.fromRGB(28, 32, 43), dim = Color3.fromRGB(94, 102, 122), accent = Color3.fromRGB(63, 80, 170),
		onAccent = Color3.new(1, 1, 1), art = Color3.fromRGB(232, 234, 240), artHover = Color3.fromRGB(220, 224, 234),
		stroke = Color3.fromRGB(190, 195, 209),
	}
	light.surface = light.panel; light.rule = light.stroke; light.input = light.panel; light.dock = light.panel
	light.progress = light.raised; light.overlay = light.panel; light.selection = light.raised; light.modalStroke = light.stroke
	V.Themes.Light = light
	for name, hx in pairs(V.ThemePalettes) do
		local a, b, c, d = hexColor(hx[1]), hexColor(hx[2]), hexColor(hx[3]), hexColor(hx[4])
		V.Themes[name] = {
			bg = a, panel = a:Lerp(b, 0.18), surface = a:Lerp(b, 0.12), raised = a:Lerp(b, 0.65), art = a:Lerp(b, 0.4), artHover = b,
			text = d:Lerp(Color3.new(1, 1, 1), 0.85), dim = d:Lerp(Color3.new(1, 1, 1), 0.3), accent = d, onAccent = Color3.new(),
			progress = b, input = a:Lerp(b, 0.22), dock = a:Lerp(b, 0.22), stroke = a:Lerp(c, 0.6), rule = a:Lerp(c, 0.4),
			overlay = a:Lerp(b, 0.25), selection = a:Lerp(b, 0.72), modalStroke = c,
		}
	end
	local brown = V.Themes.Brown
	brown.panel = hexColor("1F150C"); brown.surface = brown.panel:Lerp(brown.bg, 0.4); brown.raised = hexColor("412D15")
	brown.art = brown.panel; brown.artHover = brown.raised; brown.input = brown.surface; brown.dock = brown.panel
	brown.selection = brown.raised; brown.overlay = brown.panel; brown.rule = brown.raised
	local glass = table.clone(dark); glass.panel = gray(10); glass.surface = gray(8)
	V.Themes.DarkGlass = glass
end
V.theme = "Dark"
function V.themeLabel(name)
	if name == "Dark" then return "AMOLED" end
	return V.L(name == "DarkGlass" and "Dark Glass" or name)
end
function V.applyTheme(name)
	if not V.Themes[name] then name = "Dark" end
	V.theme = name
	for k, v in pairs(V.Themes[name]) do T[k] = v end
end

-- ===============================================================
-- LOCALIZATION
-- ===============================================================
V.lang = "EN"
local function raw(s) V.Known[s] = true; return s end
V.raw = raw
local function L(s)
	if V.lang == "EN" or type(s) ~= "string" then return s end
	local lt = V.LocaleData[V.lang] or V.LocaleFallbacks[V.lang]
	local v = lt and lt[s]
	if type(v) == "string" and v ~= "" then return raw(v) end
	local e = V.Translations[s]
	if type(e) == "string" and e ~= "" then return raw(e) end
	if type(e) == "table" and e[V.lang] then return raw(e[V.lang]) end
	if not V.Known[s] and s:find("%a") then V.Missing[s] = true end
	return s
end
local function LF(fmt, ...) return raw(string.format(L(fmt), ...)) end
local function LS(suffix)
	if not suffix or suffix == "" then return "" end
	local pre, word, post = suffix:match("^(%s*)(.-)(%s*)$")
	return pre .. L(word) .. post
end
V.L = L

-- ===============================================================
-- HELPERS
-- ===============================================================
local function make(class, props, parent)
	local o = Instance.new(class)
	if o:IsA("GuiBase2d") then o.AutoLocalize = false end
	for k, v in pairs(props or {}) do
		if (k == "Text" or k == "PlaceholderText") and type(v) == "string" then v = L(v) end
		o[k] = v
	end
	if class == "ScrollingFrame" then
		o.ScrollBarThickness = 3
		o.ScrollBarImageColor3 = T.dim
		o.ScrollBarImageTransparency = 0.2
		o.Active = true
	end
	o.Parent = parent
	return o
end
local function round(o, r)
	local c = o:FindFirstChildOfClass("UICorner") or make("UICorner", {}, o)
	c.CornerRadius = UDim.new(0, r or 10)
	return c
end
local function stroke(p, c, t) return make("UIStroke", {Color = c or T.stroke, Thickness = 1, Transparency = t or 0.2}, p) end

V.GlowColors = {
	Dark = Color3.fromRGB(150, 150, 150), DarkGlass = Color3.fromRGB(150, 150, 150), Light = Color3.fromRGB(63, 80, 170),
	Brown = Color3.fromRGB(176, 108, 44), Red = Color3.fromRGB(235, 70, 55), Green = Color3.fromRGB(40, 185, 120),
	Blue = Color3.fromRGB(66, 130, 240), Purple = Color3.fromRGB(165, 85, 225),
}
function V.glowColor() return V.GlowColors[V.theme] or V.GlowColors.Dark end
function V.shine(obj, radius, strength)
	local glow = make("Frame", {Name = "Shine", Size = UDim2.fromScale(1, 1), BorderSizePixel = 0, ZIndex = 0,
		BackgroundColor3 = V.glowColor()}, obj)
	round(glow, radius or 10)
	local top = 1 - (strength or 0.11)
	make("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, top), NumberSequenceKeypoint.new(0.65, 0.985), NumberSequenceKeypoint.new(1, 1)})}, glow)
	local edge = make("UIStroke", {Name = "Sheen", Color = T.text, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, glow)
	make("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.82), NumberSequenceKeypoint.new(0.45, 0.95), NumberSequenceKeypoint.new(1, 0.97)})}, edge)
	return glow
end

local function tween(o, goals, d, style)
	if not o or not o.Parent then return end
	local tw = TS:Create(o, TweenInfo.new(d or 0.16, style or Enum.EasingStyle.Quart, Enum.EasingDirection.Out), goals)
	tw:Play()
	return tw
end
local function label(parent, text, size, dim)
	return make("TextLabel", {
		BackgroundTransparency = 1, Text = text, TextSize = size or 14, Font = Enum.Font.Gotham,
		TextColor3 = dim and T.dim or T.text, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd, Size = UDim2.new(1, 0, 0, 24),
	}, parent)
end

local function guiParent() return playerGui end

local function httpGet(url)
	local fn = (syn and syn.request) or request or http_request or (http and http.request)
	if fn then
		local ok, r = pcall(fn, {Url = url, Method = "GET"})
		if ok and r and r.Body then return r.Body end
	end
	local ok, b = pcall(function() return game:HttpGet(url) end)
	return ok and b or nil
end

local function httpJson(method, url, body)
	local fn = (syn and syn.request) or request or http_request or (http and http.request) or (fluxus and fluxus.request)
	if not fn then return nil, 0 end
	local req = {Url = url, Method = method, Headers = {["Content-Type"] = "application/json"}}
	if body then req.Body = HttpService:JSONEncode(body) end
	local ok, res = pcall(fn, req)
	if not ok or type(res) ~= "table" then return nil, 0 end
	local dok, data = pcall(HttpService.JSONDecode, HttpService, res.Body or "")
	return dok and data or nil, res.StatusCode or 0
end

-- ===============================================================
-- TOUCH & MOBILE HELPERS
-- ===============================================================
local TOUCH_MIN, PAD_CAP = 40, 7
function V.IsPhone() return V.forceTouch == true or (UIS.TouchEnabled == true and not UIS.MouseEnabled) end
function V.TouchUi() return V.forceTouch == true or V.compact == true or UIS.TouchEnabled == true end
function V.PopupScale() return V.IsPhone() and 0.6 or 1 end
local function totalScale(gui)
	local s, p = 1, gui and gui.Parent
	while p and p ~= game do
		local ok, u = pcall(function() return p:FindFirstChildOfClass("UIScale") end)
		if ok and u then s *= math.max(u.Scale, 0.05) end
		p = p.Parent
	end
	return math.max(s, 0.1)
end
function V.TouchPad(btn, fire, capX, capY)
	if not btn or btn.AutomaticSize ~= Enum.AutomaticSize.None then return nil end
	local pad = make("TextButton", {
		Name = "TouchPad", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0,
		ZIndex = (btn.ZIndex or 1) + 6, Visible = false,
	}, btn)
	local cx, cy = capX or PAD_CAP, capY or capX or PAD_CAP
	local function update()
		if not btn.Parent or not pad.Parent then V.touchPads[pad] = nil return end
		local size = btn.AbsoluteSize
		if not V.TouchUi() or size.X <= 0 or size.Y <= 0 then pad.Visible = false return end
		local s = totalScale(btn)
		local ex = math.clamp((TOUCH_MIN - size.X) / 2 / s, 0, btn:GetAttribute("PadCapX") or cx)
		local ey = math.clamp((TOUCH_MIN - size.Y) / 2 / s, 0, btn:GetAttribute("PadCapY") or cy)
		pad.Visible = ex > 0 or ey > 0
		pad.Position = UDim2.fromOffset(-ex, -ey)
		pad.Size = UDim2.fromOffset(size.X / s + ex * 2, size.Y / s + ey * 2)
	end
	pad.Activated:Connect(fire)
	V.touchPads[pad] = update
	if pad.Destroying then pad.Destroying:Connect(function() V.touchPads[pad] = nil end) end
	uiTrack(btn:GetPropertyChangedSignal("AbsoluteSize"):Connect(update))
	update()
	return pad
end
function V.UpdateTouchPads()
	for pad, update in pairs(V.touchPads) do
		if not pad or not pad.Parent then V.touchPads[pad] = nil else pcall(update) end
	end
end

-- ===============================================================
-- TOAST, BUTTON, MODAL
-- ===============================================================
function V.notify(title, body)
	if not V.gui then return end
	V.toastVersion = (V.toastVersion or 0) + 1
	local version = V.toastVersion
	if V.toast then V.toast:Destroy() end
	local toast = make("Frame", {
		ClipsDescendants = true, Name = "Toast", AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, 0), Size = UDim2.fromOffset(340, 76),
		BackgroundColor3 = T.overlay, BorderSizePixel = 0, ZIndex = 50,
	}, V.gui)
	round(toast, 14); stroke(toast, T.modalStroke)
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
	local tFit = math.clamp(math.min((vp.X - 24) / 340, V.PopupScale() < 1 and 0.75 or 1), 0.55, 1)
	if tFit < 0.99 then make("UIScale", {Scale = tFit}, toast) end
	local a = label(toast, tostring(title), 14); a.Position = UDim2.fromOffset(16, 10); a.Size = UDim2.new(1, -32, 0, 24); a.ZIndex = 51
	local b = label(toast, tostring(body or ""), 11, true); b.Position = UDim2.fromOffset(16, 36); b.Size = UDim2.new(1, -32, 0, 24); b.ZIndex = 51
	if V.icon then
		local ic = V.icon(toast, "info", 22, T.text, function()
			a.Position = UDim2.fromOffset(46, 10); a.Size = UDim2.new(1, -62, 0, 24)
			b.Position = UDim2.fromOffset(46, 36); b.Size = UDim2.new(1, -62, 0, 24)
		end)
		ic.Position = UDim2.fromOffset(14, 16); ic.ZIndex = 51
	end
	V.toast = toast
	local margin = V.IsPhone() and 14 or 24
	tween(toast, {Position = UDim2.new(1, -margin, 1, -margin)}, 0.25)
	task.delay(3.5, function()
		if V.toastVersion ~= version or not toast.Parent then return end
		local tw = tween(toast, {Position = UDim2.new(1, -margin, 1, 0)}, 0.16)
		if tw then tw.Completed:Wait() end
		if toast.Parent and V.toastVersion == version then toast:Destroy() end
	end)
end

local function button(parent, text, cb, width)
	local b = make("TextButton", {
		Name = text, Text = text, TextSize = 13, Font = Enum.Font.GothamMedium, TextColor3 = T.text,
		BackgroundColor3 = T.raised, BorderSizePixel = 0, AutoButtonColor = false,
		Size = UDim2.fromOffset(width or 96, 34),
	}, parent)
	round(b, 10)
	local sc = make("UIScale", {Name = "PressScale", Scale = 1}, b)
	local edge = make("UIStroke", {Name = "HoverStroke", Thickness = 1, Color = T.text, Transparency = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, b)
	b.MouseEnter:Connect(function() tween(edge, {Transparency = 0.72}) end)
	b.MouseLeave:Connect(function() tween(edge, {Transparency = 1}); tween(sc, {Scale = 1}) end)
	b.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then tween(sc, {Scale = 0.97}) end
	end)
	b.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then tween(sc, {Scale = 1}) end
	end)
	b.Activated:Connect(function()
		if not cb or b:GetAttribute("Busy") then return end
		b:SetAttribute("Busy", true)
		local ok, err = pcall(cb, b)
		if b.Parent then b:SetAttribute("Busy", false) end
		if not ok then V.notify("Action failed", tostring(err):sub(1, 90)) end
	end)
	return b
end
V.button = button

function V.modal(title, build, width, height, noCancel)
	if V.modalShade then V.modalShade:Destroy() end
	width, height = width or 390, height or 420
	local shade = make("TextButton", {
		Name = "Dialog", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20,
	}, V.gui)
	local panel = make("Frame", {
		ClipsDescendants = true, Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = T.bg, BorderSizePixel = 0, ZIndex = 21,
	}, shade)
	round(panel, 18); stroke(panel, T.modalStroke)
	local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
	local okI, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
	local topPad = okI and inset and inset.Y or 36
	local fit = math.min(1, (viewport.X - 24) / width, (viewport.Y - topPad - 20) / height)
	if V.compact and V.scale and V.zoom then fit = math.min(fit, V.scale.Scale / math.max(V.zoom.Value, 0.01))
	elseif V.IsPhone() then fit = math.min(fit, V.PopupScale() * 1.15) end
	local zoom = make("UIScale", {Scale = fit * 0.96}, panel)
	local head = label(panel, title, 18); head.Name = "Heading"; head.Position = UDim2.fromOffset(18, 14); head.Size = UDim2.new(1, -36, 0, 28); head.ZIndex = 22
	local list = make("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(18, 52),
		Size = UDim2.new(1, -36, 1, noCancel and -72 or -112), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		ScrollBarThickness = V.TouchUi() and 4 or 6, CanvasSize = UDim2.new(), ZIndex = 22,
	}, panel)
	make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, list)
	local closing = false
	local function close()
		if closing then return end
		closing = true
		tween(zoom, {Scale = fit * 0.96}, 0.16)
		tween(shade, {BackgroundTransparency = 1}, 0.16)
		task.delay(0.17, function()
			if V.modalShade == shade then V.modalShade = nil end
			if shade.Parent then shade:Destroy() end
		end)
	end
	build(list, close)
	if not noCancel then
		local cancel = button(panel, "Close", close, width - 36)
		cancel.Name = "ModalClose"
		cancel.AnchorPoint = Vector2.new(0, 1); cancel.Position = UDim2.new(0, 18, 1, -16); cancel.ZIndex = 22
	end
	for _, o in ipairs(panel:GetDescendants()) do if o:IsA("GuiObject") then o.ZIndex = (o.Name == "TouchPad") and 28 or 22 end end
	V.modalShade = shade
	tween(shade, {BackgroundTransparency = 0.4}, 0.25)
	tween(zoom, {Scale = fit}, 0.25)
	return close
end

function V.confirm(text, action)
	V.modal("Are you sure?", function(list, close)
		local d = label(list, text, 14); d.Size = UDim2.new(1, 0, 0, 56); d.TextWrapped = true; d.TextTruncate = Enum.TextTruncate.None
		d.TextYAlignment = Enum.TextYAlignment.Top
		button(list, "Confirm", function() close(); if action then task.spawn(action) end end, 354)
	end, 390, 250)
end

-- ===============================================================
-- CLOUD PRESENCE & LOCALE / CONFIG STORAGE (UI SHELL)
-- ===============================================================
local API_BASE = "https://vexroscripts.com.tr/api"
local LOCALE_MAX_TEXT, LOCALE_TIMEOUT = 1200, 4
local FOLDER = SCRIPT.folder
local hasFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"

local function ensureFolder()
	if type(isfolder) == "function" and type(makefolder) == "function" then
		if not isfolder(FOLDER) then pcall(makefolder, FOLDER) end
		if not isfolder(FOLDER .. "/locales") then pcall(makefolder, FOLDER .. "/locales") end
	end
end
local function localeCachePath(code) return FOLDER .. "/locales/" .. code .. ".json" end
local function cleanLocaleText(value, english)
	if type(value) ~= "string" or value == "" or #value > LOCALE_MAX_TEXT or not utf8.len(value) then return nil end
	return value
end
function V.cleanLocale(data, code)
	if type(data) ~= "table" or data.language ~= code or type(data.sections) ~= "table" then return nil end
	local texts = data.sections.texts
	if type(texts) ~= "table" then return nil end
	local out = {}
	for key, value in pairs(texts) do
		if type(key) == "string" then
			local clean = cleanLocaleText(value, key)
			if clean then out[key] = clean end
		end
	end
	return out
end
local function readCachedLocale(code)
	if not hasFS then return nil end
	local path = localeCachePath(code)
	if not isfile(path) then return nil end
	local ok, body = pcall(readfile, path)
	if not (ok and type(body) == "string" and body ~= "") then return nil end
	local dok, parsed = pcall(HttpService.JSONDecode, HttpService, body)
	return dok and V.cleanLocale(parsed, code) or nil
end
local function downloadLocale(code)
	local body = httpGet(API_BASE .. "/locales/bh/" .. code)
	if type(body) ~= "string" or body == "" then return nil end
	local dok, parsed = pcall(HttpService.JSONDecode, HttpService, body)
	local clean = dok and V.cleanLocale(parsed, code) or nil
	if clean and hasFS then ensureFolder(); pcall(writefile, localeCachePath(code), body) end
	return clean
end
function V.loadPickerCopy()
	if V.pickerLoaded then return true end
	local body = httpGet(API_BASE .. "/locales/bh")
	if type(body) ~= "string" or body == "" then return false end
	local dok, parsed = pcall(HttpService.JSONDecode, HttpService, body)
	local picker = dok and type(parsed) == "table" and parsed.picker
	if type(picker) ~= "table" then return false end
	for _, code in ipairs(V.LANG_CODES) do
		local entry = picker[code]
		if type(entry) == "table" and type(entry.title) == "string" and type(entry.body) == "string" and type(entry.next) == "string" then
			V.LanguageCopy[code] = {title = entry.title, body = entry.body, next = entry.next}
		end
	end
	V.pickerLoaded = true
	return true
end
function V.loadLocale(code, waitSec)
	if type(code) ~= "string" or code == "EN" then V.localeFallback = nil; return true end
	if V.LocaleData[code] then V.localeFallback = nil; return true end
	if not V.LocaleFallbacks[code] then V.LocaleFallbacks[code] = readCachedLocale(code) end
	if not V.LocaleFetching[code] then
		V.LocaleFetching[code] = true
		task.spawn(function()
			local ok, clean = pcall(downloadLocale, code)
			V.LocaleFetching[code] = nil
			if not (ok and clean) or not V.alive then return end
			V.LocaleData[code] = clean
			if V.lang == code and V.localeFallback == code then
				V.localeFallback = nil
				if V.window and V.window.Parent then task.defer(function() if V.alive and V.lang == code then V.rebuildUI() end end) end
			end
		end)
	end
	V.localeFallback = code
	local timeout = tonumber(waitSec) or 0
	if timeout > 0 then
		local deadline = os.clock() + math.min(timeout, LOCALE_TIMEOUT)
		while V.LocaleFetching[code] and os.clock() < deadline and V.alive do task.wait(0.05) end
		if V.LocaleData[code] then V.localeFallback = nil; return true end
	end
	return V.LocaleFallbacks[code] ~= nil
end

function V.sendHeartbeat()
	local executor = "Unknown"
	if type(identifyexecutor) == "function" then
		local ok, name = pcall(identifyexecutor)
		if ok and name then executor = tostring(name) end
	end
	local data = httpJson("POST", API_BASE .. "/hub/heartbeat", {
		userId = player.UserId, username = player.Name, displayName = player.DisplayName,
		placeId = game.PlaceId, placeName = SCRIPT.game, jobId = tostring(game.JobId),
		executor = executor, script = SCRIPT.id, version = SCRIPT.version,
	})
	V.apiOk = type(data) == "table" and data.ok == true
end
function V.sendDisconnect()
	pcall(httpJson, "POST", API_BASE .. "/hub/disconnect", {userId = player.UserId, script = SCRIPT.id})
end
function V.fetchActive()
	local data = httpJson("GET", API_BASE .. "/emote/active-avatars")
	local n = type(data) == "table" and tonumber(data.active)
	if n and n == n and n >= 0 and n < math.huge then V.activeUsers = math.floor(n) end
	local peak = type(data) == "table" and tonumber(data.peakActive)
	if peak and peak == peak and peak >= 0 and peak < math.huge then V.peakUsers = math.max(math.floor(peak), V.activeUsers or 0) end
end
function V.presenceLoop()
	local nextBeat, nextCount = V.lastBeat and V.lastBeat + 25 or 0, V.lastBeat and V.lastBeat + 30 or 0
	while V.alive do
		local t = os.clock()
		if t >= nextBeat then nextBeat = t + 25; pcall(V.sendHeartbeat); nextCount = math.min(nextCount, t) end
		if t >= nextCount then nextCount = t + 30; pcall(V.fetchActive) end
		task.wait(1)
	end
end

function V.loadSettings()
	if not hasFS then return false end
	local path = FOLDER .. "/settings.json"
	if not isfile(path) then return false end
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
	if not ok or type(data) ~= "table" then return false end
	local hasLang = table.find(V.LANG_CODES, data.language) ~= nil
	local hasTheme = V.Themes[data.theme] ~= nil
	if hasLang then V.lang = data.language end
	if hasTheme then V.applyTheme(data.theme) end
	V.uiScale = tonumber(data.scale)
	V.showPanel = data.panel ~= false
	V.userName = type(data.name) == "string" and data.name or ""
	V.menuKey = type(data.menuKey) == "string" and Enum.KeyCode[data.menuKey] and data.menuKey or nil
	return hasLang and hasTheme
end
function V.saveSettings()
	if not hasFS then return end
	ensureFolder()
	pcall(writefile, FOLDER .. "/settings.json", HttpService:JSONEncode({
		language = V.lang, theme = V.theme, scale = V.uiScale or 1,
		panel = V.showPanel ~= false, name = V.userName or "", menuKey = V.menuKey,
	}))
end
function V.changed()
	if V.loading or not V.Flags.autoSave then return end
	V.saveVersion = (V.saveVersion or 0) + 1
	local v = V.saveVersion
	task.delay(1, function() if V.alive and V.saveVersion == v and hasFS then
		ensureFolder()
		pcall(writefile, FOLDER .. "/" .. V.cfgName .. ".json", HttpService:JSONEncode(V.Flags))
	end end)
end

-- ===============================================================
-- ICONS
-- ===============================================================
local ICON_BASE = "https://vexroscripts.com.tr/assets/animal-throw/icons/"
local ICON_VERSION = 5
local ICON_NAMES = {
	"autofarm", "throwing", "training", "index", "shop", "animals", "rewards", "teleports",
	"movement", "qol", "stats", "settings", "minimize", "close", "info", "search", "people", "play", "stop", "chat", "open", "check",
}

function V.icon(parent, name, size, color, onLoad)
	local img = make("ImageLabel", {
		Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size),
		ImageColor3 = color or T.dim, ScaleType = Enum.ScaleType.Fit, Image = "",
	}, parent)
	local function apply(asset)
		if img.Parent then img.Image = asset; if onLoad then pcall(onLoad, img) end end
	end
	if name:match("^%d+$") then
		img.Image = "rbxassetid://" .. name
		task.spawn(function()
			local ok, objects = pcall(function() return game:GetObjects("rbxassetid://" .. name) end)
			if not ok or type(objects) ~= "table" then return end
			for _, obj in ipairs(objects) do
				local decal = obj:IsA("Decal") and obj or obj:FindFirstChildWhichIsA("Decal", true)
				if decal then apply(decal.Texture) end
			end
		end)
	elseif V.iconAssets[name] then apply(V.iconAssets[name])
	else
		V.iconWaiters[name] = V.iconWaiters[name] or {}
		table.insert(V.iconWaiters[name], apply)
	end
	return img
end

function V.fetchIcons()
	task.spawn(function()
		setId()
		local getAsset = getcustomasset or getsynasset
		if not (hasFS and type(getAsset) == "function" and type(makefolder) == "function") then V.iconsDone = true return end
		ensureFolder()
		local dir = FOLDER .. "/icons"
		if not isfolder(dir) then pcall(makefolder, dir) end
		for _, name in ipairs(ICON_NAMES) do
			if not V.alive then return end
			local path = dir .. "/" .. name .. "_v" .. ICON_VERSION .. ".png"
			if not isfile(path) then
				local body = httpGet(ICON_BASE .. name .. ".png?v=" .. ICON_VERSION)
				if type(body) == "string" and body:sub(2, 4) == "PNG" then pcall(writefile, path, body) end
			end
			if isfile(path) then
				local ok, asset = pcall(getAsset, path)
				if ok and asset then
					V.iconAssets[name] = asset
					for _, fn in ipairs(V.iconWaiters[name] or {}) do pcall(fn, asset) end
					V.iconWaiters[name] = nil
				end
			end
		end
		V.iconsDone = true
	end)
end

-- ===============================================================
-- PAGE BUILDER (UI CONTROLS ONLY)
-- ===============================================================
local Page = {}
Page.__index = Page

function Page:row(h)
	local r = make("Frame", {BackgroundColor3 = T.panel, BorderSizePixel = 0, Size = UDim2.new(1, -2, 0, h or 54), LayoutOrder = self.order}, self.frame)
	self.order = self.order + 1
	round(r, 10); stroke(r); V.shine(r, 10)
	return r
end
function Page:Section(text)
	local l = label(self.frame, text, 12, true)
	l.Name = "Section"; l.Font = Enum.Font.GothamBold; l.Size = UDim2.new(1, 0, 0, 34); l.TextYAlignment = Enum.TextYAlignment.Bottom
	make("UIPadding", {PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6)}, l)
	l.LayoutOrder = self.order; self.order = self.order + 1
	return l
end
function V.rowIcon(row, name)
	local title = row:FindFirstChildOfClass("TextLabel")
	local holder = make("Frame", {Name = "IconHolder", Position = UDim2.new(0, 14, 0.5, -16), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = T.raised, BorderSizePixel = 0}, row)
	round(holder, 9); stroke(holder, T.stroke, 0.45)
	local ic = V.icon(holder, name, 18, T.text); ic.Position = UDim2.fromOffset(7, 7)
	if title then
		title.Position = UDim2.fromOffset(58, title.Position.Y.Offset)
		title.Size = UDim2.new(title.Size.X.Scale, title.Size.X.Offset - 44, 0, title.Size.Y.Offset)
	end
	return row
end
local function switch(parent, onClick)
	local track = make("TextButton", {Name = "Switch", Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(46, 26),
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), BackgroundColor3 = T.raised, BorderSizePixel = 0}, parent)
	round(track, 13)
	local knob = make("Frame", {Name = "Knob", Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = T.dim, BorderSizePixel = 0}, track)
	round(knob, 10)
	track.Activated:Connect(onClick)
	V.TouchPad(track, onClick, 8, 11)
	local function paint(on)
		track:SetAttribute("On", on)
		tween(knob, {Position = UDim2.fromOffset(on and 23 or 3, 3), BackgroundColor3 = on and T.onAccent or T.dim})
		track.BackgroundColor3 = on and T.accent or T.raised
	end
	return track, paint
end
function Page:Info(text)
	local l = label(self.frame, text, 12, true)
	l.Size = UDim2.new(1, -2, 0, 34); l.TextWrapped = true; l.TextTruncate = Enum.TextTruncate.None
	l.LayoutOrder = self.order; self.order = self.order + 1
	return l
end
function V.addPaint(key, fn) V.Paints[key] = V.Paints[key] or {}; table.insert(V.Paints[key], fn) end
function V.syncPaint(key) for _, fn in ipairs(V.Paints[key] or {}) do pcall(fn, V.Flags[key] == true) end end

function Page:Toggle(key, text, default)
	local first = V.Defaults[key] == nil
	if first then V.Defaults[key] = default and true or false; if V.Flags[key] == nil then V.Flags[key] = V.Defaults[key] end end
	local row = self:row(54); row:SetAttribute("FlagKey", key)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 15); t.Size = UDim2.new(1, -120, 0, 24)
	local paintSwitch
	local function paint() paintSwitch(V.Flags[key] == true) end
	local function set(v, silent)
		V.Flags[key] = v and true or false
		V.syncPaint(key)
		if not silent then V.changed() end
	end
	_, paintSwitch = switch(row, function() set(not V.Flags[key]) end)
	if first then V.Setters[key] = function(v) set(v) end end
	V.addPaint(key, paint); paint()
	return row
end
function V.pinSwitch(parent, key)
	local knob, paint = switch(parent, function() local s = V.Setters[key]; if s then s(V.Flags[key] ~= true) end end)
	local function repaint() paint(V.Flags[key] == true) end
	V.addPaint(key, repaint); repaint()
	return knob
end
function Page:Slider(key, text, min, max, default, step, suffix)
	step = step or 1
	if V.Defaults[key] == nil then V.Defaults[key] = default; if V.Flags[key] == nil then V.Flags[key] = default end end
	local row = self:row(66)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 8); t.Size = UDim2.new(1, -150, 0, 24)
	local val = label(row, "", 13, true); val.AnchorPoint = Vector2.new(1, 0); val.Position = UDim2.new(1, -14, 0, 8); val.Size = UDim2.fromOffset(120, 24); val.TextXAlignment = Enum.TextXAlignment.Right
	local bar = make("Frame", {Position = UDim2.new(0, 14, 0, 44), Size = UDim2.new(1, -28, 0, 6), BackgroundColor3 = T.raised, BorderSizePixel = 0}, row); round(bar, 3)
	local fill = make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = T.accent, BorderSizePixel = 0}, bar); round(fill, 3)
	local knob = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = T.accent, BorderSizePixel = 0, ZIndex = 3}, bar); round(knob, 7)
	local hit = make("TextButton", {Text = "", BackgroundTransparency = 1, Position = UDim2.new(0, 14, 0, 31), Size = UDim2.new(1, -28, 0, 32), ZIndex = 4}, row)
	local function paint()
		local v = tonumber(V.Flags[key]) or default
		local a = (v - min) / math.max(max - min, 1e-9)
		fill.Size = UDim2.fromScale(a, 1); knob.Position = UDim2.new(a, 0, 0.5, 0)
		val.Text = (step < 1 and string.format("%.1f", v) or tostring(v)) .. LS(suffix)
	end
	local function set(v)
		v = math.clamp(math.floor(((tonumber(v) or default) - min) / step + 0.5) * step + min, min, max)
		V.Flags[key] = v; V.syncPaint(key); V.changed()
	end
	local dragging
	hit.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = i
			set(min + math.clamp((i.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1) * (max - min))
		end
	end)
	uiTrack(UIS.InputChanged:Connect(function(i)
		if dragging and (i == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement)) then
			set(min + math.clamp((i.Position.X - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1) * (max - min))
		end
	end))
	uiTrack(UIS.InputEnded:Connect(function(i) if i == dragging then dragging = nil end end))
	V.Setters[key] = set; V.addPaint(key, paint); paint()
	return row
end
function Page:Dropdown(key, text, options, default)
	if V.Defaults[key] == nil then V.Defaults[key] = default; if V.Flags[key] == nil then V.Flags[key] = default end end
	local row = self:row(54)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 15); t.Size = UDim2.new(1, -240, 0, 24)
	local function labelOf(v) for _, o in ipairs(options) do if o.v == v then return o.label end end; return tostring(v) end
	local b
	local function paint() b.Text = L(labelOf(V.Flags[key])) end
	b = button(row, labelOf(default), function()
		V.modal(text, function(list, close)
			for _, o in ipairs(options) do
				local ob = button(list, o.label, function() V.Flags[key] = o.v; V.syncPaint(key); V.changed(); close() end, 354)
				ob.Size = UDim2.new(1, -8, 0, 36)
				if V.Flags[key] == o.v then ob.BackgroundColor3 = T.accent; ob.TextColor3 = T.onAccent end
			end
		end, 390, 460)
	end, 200)
	b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, -12, 0.5, 0)
	V.Setters[key] = function(v) V.Flags[key] = v; V.syncPaint(key); V.changed() end
	V.addPaint(key, paint); paint()
	return row
end
function Page:Button(text, btnText, cb, width)
	local row = self:row(54)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 15); t.Size = UDim2.new(1, -(width or 140) - 40, 0, 24)
	local b = button(row, btnText, cb or function() end, width or 130)
	b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, -12, 0.5, 0)
	return row, b
end
function Page:Stat(text, getter)
	local row = self:row(54)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 15); t.Size = UDim2.new(0.5, -14, 0, 24)
	local v = label(row, "-", 14); v.AnchorPoint = Vector2.new(1, 0); v.Position = UDim2.new(1, -14, 0, 15); v.Size = UDim2.new(0.5, -14, 0, 24); v.TextXAlignment = Enum.TextXAlignment.Right; v.Font = Enum.Font.GothamMedium
	V.Tickers[#V.Tickers + 1] = function() local ok, s = pcall(getter); v.Text = L(ok and tostring(s) or "-") end
	return row
end
function Page:Input(text, placeholder, default)
	local row = self:row(54)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 15); t.Size = UDim2.new(1, -250, 0, 24)
	local box = make("TextBox", {
		PlaceholderText = placeholder, Text = default or "", TextSize = 13, Font = Enum.Font.Gotham, ClearTextOnFocus = false,
		TextColor3 = T.text, PlaceholderColor3 = T.dim, BackgroundColor3 = T.raised, BorderSizePixel = 0,
		Size = UDim2.fromOffset(220, 34), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	round(box, 8); make("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, box)
	return box
end
function Page:Keybind(key, text, default)
	local row = self:row(54)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 15); t.Size = UDim2.new(1, -200, 0, 24)
	local b
	local function set(v, silent)
		V.Flags[key] = v; b.Text = tostring(v)
		if not silent then if key == "toggleKey" then V.menuKey = v; V.saveSettings() end; V.changed() end
	end
	b = button(row, raw(default), function()
		b.Text = L("Press a key..."); V.capturing = true
		local conn; conn = UIS.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.Keyboard then
				conn:Disconnect(); V.capturing = false
				if i.KeyCode == Enum.KeyCode.Escape then b.Text = tostring(V.Flags[key]) else set(i.KeyCode.Name) end
			end
		end)
	end, 150)
	b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, -12, 0.5, 0)
	V.KeyFlags[key] = true; V.Defaults[key] = default
	V.Setters[key] = function(v) if Enum.KeyCode[tostring(v)] then set(v) end end
	set(V.Flags[key] ~= nil and V.Flags[key] or default, true)
	return row
end

-- ===============================================================
-- LAYOUT, NAV, GLASS, MOUSE & WINDOW
-- ===============================================================
local COMPACT = {below = 0.7, width = 680, height = 436, scale = 0.75, top = 52, rail = 68}
local DESKTOP = {width = 880, height = 640, side = 280, gap = 16, top = 72, rail = 96}
V.COMPACT, V.DESKTOP = COMPACT, DESKTOP
V.SIZES = {{0.5, "50%"}, {0.7, "70%"}, {0.85, "85%"}, {1, "100%"}, {1.15, "115%"}}
local function sideWidth() return V.showPanel ~= false and (DESKTOP.gap + DESKTOP.side) or 0 end
function V.isCompact(viewport) return math.min((viewport.X - 24) / (DESKTOP.width + sideWidth()), (viewport.Y - 56) / DESKTOP.height) < COMPACT.below end

function V.moveNav(instant)
	local u, b = V.parts, V.tabButtons[V.state.tab]
	if not (u and b and u.navSelection.Parent) then return end
	local moved = u.navSelection.Parent ~= b.Parent
	if moved then u.navSelection.Parent = b.Parent; u.navMarker.Parent = b.Parent end
	local height = b.Size.Y.Offset
	local marker = {Position = UDim2.new(b.Position.X.Scale, b.Position.X.Offset - 7, b.Position.Y.Scale, b.Position.Y.Offset + 14), Size = UDim2.fromOffset(3, math.max(8, height - 28))}
	local pill = {Position = b.Position, Size = b.Size}
	if instant or moved then
		for k, v in pairs(pill) do u.navSelection[k] = v end
		for k, v in pairs(marker) do u.navMarker[k] = v end
	else
		tween(u.navSelection, pill, 0.2); tween(u.navMarker, marker, 0.2)
	end
end

function V.selectTab(id)
	V.state.tab = id
	for tid, page in pairs(V.pages) do page.frame.Visible = (tid == id) end
	if V.search then V.search.Text = "" end
	if V.applySearch then V.applySearch("") end
	local u = V.parts
	if u and u.heading then
		local titleText, subText = id, ""
		for _, t in ipairs(V.Tabs) do if t[1] == id then titleText, subText = t[2] or id, t[3] or ""; break end end
		local showHead = id ~= "overview"
		u.heading.Visible = showHead; u.subHeading.Visible = showHead
		u.heading.Text = L(titleText); u.subHeading.Text = L(subText)
	end
	V.applyLayout()
	for tid, b in pairs(V.tabButtons) do
		local sel = tid == id
		b.TextColor3 = sel and T.text or T.dim
		local caption = b:FindFirstChild("Caption"); if caption then caption.TextColor3 = b.TextColor3 end
		local tabIcon = b:FindFirstChild("Icon"); if tabIcon then tween(tabIcon, {ImageColor3 = sel and T.text or T.dim}, 0.16) end
	end
	V.moveNav(false)
end

function V.layoutTopBar()
	local u, c = V.parts, V.compact
	if not u then return end
	local height = c and COMPACT.top or DESKTOP.top
	local rail = c and COMPACT.rail or DESKTOP.rail
	local windowHeight = c and COMPACT.height or DESKTOP.height
	local y = (height - 36) // 2
	u.topbar.Position = UDim2.fromOffset(rail, 0); u.topbar.Size = UDim2.new(1, -rail, 0, height)
	u.rail.Size = UDim2.fromOffset(rail, windowHeight)
	u.logo.Position = UDim2.fromOffset((rail - 34) // 2, c and 10 or 18)
	local item, gap = c and 46 or 62, c and 3 or 5
	local listTop = c and 50 or 70
	local bottom = item + (c and 6 or 10)
	u.tabList.Position = UDim2.fromOffset(0, listTop)
	u.tabList.Size = UDim2.new(1, 0, 0, windowHeight - listTop - bottom - (c and 4 or 46))
	local at = 0
	local function place(b, position)
		b.Position = position; b.Size = UDim2.fromOffset(rail - 14, item); b.TextTransparency = 1
		b.Icon.Position = UDim2.new(0.5, -10, 0, c and 6 or 11)
		b.Caption.Position = UDim2.new(0, 3, 1, c and -18 or -23)
	end
	for _, t in ipairs(V.Tabs) do
		if t[1] ~= "settings" then place(V.tabButtons[t[1]], UDim2.fromOffset(7, at)); at += item + gap end
	end
	u.tabList.CanvasSize = UDim2.fromOffset(0, at)
	place(V.tabButtons.settings, UDim2.fromOffset(7, windowHeight - bottom))
	u.close.Position = UDim2.new(1, c and -46 or -52, 0, y)
	u.hide.Position = UDim2.new(1, c and -86 or -94, 0, y)
	u.size.Position = UDim2.new(1, c and -126 or -136, 0, y)
	u.eye.Position = UDim2.new(1, -178, 0, y); u.eye.Visible = not c
	u.usage.Position = UDim2.fromOffset((rail - 72) // 2, windowHeight - bottom - 40); u.usage.Visible = not c
	u.drag.Size = UDim2.new(1, 0, 0, height)
	V.moveNav(true)
end

function V.applyLayout()
	local u, c = V.ui, V.compact
	if not (u and V.window and V.window.Parent) then return end
	local rail = c and COMPACT.rail or DESKTOP.rail
	local left = rail + (c and 12 or 24)
	local wide = -(left + (c and 12 or 24))
	V.window.Size = c and UDim2.fromOffset(COMPACT.width, COMPACT.height) or UDim2.fromOffset(DESKTOP.width, DESKTOP.height)
	V.layoutTopBar()
	local home = V.state.tab == "overview"
	local isSettings = V.state.tab == "settings"
	if V.parts and V.parts.heading then
		V.parts.heading.Visible = not home; V.parts.subHeading.Visible = not home
		V.parts.heading.Position = UDim2.fromOffset(c and 12 or 24, c and 6 or 12)
		V.parts.subHeading.Position = UDim2.fromOffset(c and 12 or 24, c and 28 or 38)
		V.parts.heading.Size = UDim2.new(1, c and -160 or -220, 0, c and 22 or 26)
		V.parts.subHeading.Size = UDim2.new(1, c and -160 or -220, 0, 16)
	end
	u.row.Visible = (not home) and (not isSettings)
	u.row.Position = UDim2.fromOffset(left, c and 56 or 76); u.row.Size = UDim2.new(1, wide, 0, 40)
	local action = c and 44 or 134
	V.search.Size = UDim2.new(1, -(action + 12), 0, 40)
	u.mainButton.Size = UDim2.fromOffset(action, 40); u.mainButton.TextTransparency = c and 1 or 0
	u.mainPadding.PaddingLeft = UDim.new(0, c and 0 or 22)
	u.mainIcon.Position = c and UDim2.new(0.5, -8, 0.5, -8) or UDim2.new(0, -20, 0.5, -8)
	local top = (home or isSettings) and (c and 52 or 76) or (c and 104 or 126)
	u.surface.Position = UDim2.fromOffset(left, top); u.surface.Size = UDim2.new(1, wide, 1, -(top + 74))
	u.dock.Position = UDim2.new(0, rail, 1, -64); u.dock.Size = UDim2.new(1, -rail, 0, 64)
	V.refreshBackground(); V.UpdateTouchPads()
end

function V.updateScale()
	local cam = workspace.CurrentCamera
	if not (cam and V.scale and V.window) then return end
	local viewport = cam.ViewportSize
	local compact = V.isCompact(viewport)
	if compact ~= V.compact then
		V.compact = compact; V.compactEntered = compact
		if not compact then V.userMoved = false end
		V.applyLayout()
	end
	V.panelsEnabled = not compact and V.showPanel ~= false and viewport.X >= 1100
	if V.open then V.open.Visible = not (compact and V.visible) end
	local wanted = math.clamp(tonumber(V.uiScale) or 1, 0.45, 1.15)
	if compact then
		local ok, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
		local top = ok and inset and inset.Y or 36
		local fit = math.clamp(math.min((viewport.X - 16) / COMPACT.width, (viewport.Y - top - 12) / COMPACT.height, COMPACT.scale * wanted), 0.4, 1)
		V.scale.Scale = fit * V.zoom.Value
		if V.compactEntered then V.compactEntered = false; V.window.Position = UDim2.fromOffset(viewport.X / 2, top + (viewport.Y - top) / 2) end
		local halfW, halfH = COMPACT.width * fit / 2, COMPACT.height * fit / 2
		local p = V.window.Position
		V.window.Position = UDim2.fromOffset(
			math.clamp(p.X.Scale * viewport.X + p.X.Offset, 8 + halfW, math.max(8 + halfW, viewport.X - 8 - halfW)),
			math.clamp(p.Y.Scale * viewport.Y + p.Y.Offset, top + 4 + halfH, math.max(top + 4 + halfH, viewport.Y - 4 - halfH))
		)
		V.UpdateTouchPads()
		return
	end
	local side = V.panelsEnabled and sideWidth() or 0
	local fit = math.clamp(math.min((viewport.X - 24) / (DESKTOP.width + side), (viewport.Y - 56) / DESKTOP.height, wanted), 0.2, 1.15)
	V.scale.Scale = fit * V.zoom.Value
	if not V.userMoved then V.window.Position = UDim2.new(0.5, -math.floor(side / 2 * fit), 0.5, 0) end
	V.UpdateTouchPads()
end

function V.setInterfaceScale(value) V.uiScale = value; V.saveSettings(); V.updateScale() end

function V.segmented(parent, options, selected, onPick, width)
	local box = make("Frame", {Name = "Segmented", BackgroundColor3 = T.input, BorderSizePixel = 0, Size = UDim2.fromOffset(width, 34)}, parent)
	round(box, 10); stroke(box)
	local w = (width - 6) / #options
	local items = {}
	local function paint(value)
		for v, b in pairs(items) do b.BackgroundTransparency = v == value and 0 or 1; b.TextColor3 = v == value and T.onAccent or T.dim end
	end
	for i, option in ipairs(options) do
		local b = make("TextButton", {Name = "Option_" .. i, Text = raw(option[2]), AutoButtonColor = false, Font = Enum.Font.GothamMedium, TextSize = 12,
			BackgroundColor3 = T.accent, BorderSizePixel = 0, Position = UDim2.fromOffset(3 + (i - 1) * w, 3), Size = UDim2.fromOffset(w, 28)}, box)
		round(b, 8); items[option[1]] = b
		local function pick() paint(option[1]); onPick(option[1]) end
		b.Activated:Connect(pick); V.TouchPad(b, pick, 1, 7)
	end
	paint(selected)
	return box, paint
end

function V.sizePopover(anchor)
	if V.popover and V.popover.Parent then V.popover:Destroy(); V.popover = nil; return end
	local shade = make("TextButton", {Name = "SizePopover", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 40}, V.gui)
	V.popover = shade; shade.Activated:Connect(function() shade:Destroy() end)
	local panel = make("Frame", {Name = "Panel", BackgroundColor3 = T.overlay, BorderSizePixel = 0, Size = UDim2.fromOffset(278, 96), AnchorPoint = Vector2.new(1, 0), Active = true}, shade)
	round(panel, 14); stroke(panel, T.modalStroke)
	local popScale = math.max(V.scale.Scale, 0.7); make("UIScale", {Scale = popScale}, panel)
	local ok, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
	local topInset = ok and inset and inset.Y or 0
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
	local pos, size = anchor.AbsolutePosition, anchor.AbsoluteSize
	panel.Position = UDim2.fromOffset(
		math.clamp(pos.X + size.X, 278 * popScale + 8, math.max(278 * popScale + 8, vp.X - 8)),
		math.clamp(pos.Y + size.Y + 8 + topInset, topInset + 8, math.max(topInset + 8, vp.Y - 96 * popScale - 8))
	)
	local title = label(panel, "Interface size", 13); title.Font = Enum.Font.GothamBold; title.Position = UDim2.fromOffset(16, 12); title.Size = UDim2.new(1, -32, 0, 22)
	local box = V.segmented(panel, V.SIZES, V.uiScale or 1, function(v) V.setInterfaceScale(v); if V.sizePaint then V.sizePaint(v) end; shade:Destroy() end, 246)
	box.Position = UDim2.fromOffset(16, 46)
	for _, o in ipairs(shade:GetDescendants()) do if o:IsA("GuiObject") then o.ZIndex = (o.Name == "TouchPad") and 47 or 41 end end
end

function V.setVisible(visible)
	V.visible = visible; V.visVersion = (V.visVersion or 0) + 1; local ver = V.visVersion
	V.window.Visible = true; V.updateScale()
	tween(V.zoom, {Value = visible and 1 or 0.96}, visible and 0.25 or 0.16)
	if not visible then task.delay(0.18, function() if V.visVersion == ver and V.window then V.window.Visible = false end end) end
end

local function newGui()
	local gui = make("ScreenGui", {Name = KEY, ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, guiParent())
	pcall(function() if type(protect_gui) == "function" then protect_gui(gui) elseif syn and syn.protect_gui then syn.protect_gui(gui) end end)
	return gui
end

local photos, photoBusy, photoFailed = {}, {}, {}
local function loadPhoto(theme)
	if photos[theme] or photoFailed[theme] then return photos[theme] end
	local getAsset = getcustomasset or getsynasset
	if not (hasFS and type(getAsset) == "function") then return nil end
	local file = "Vexro_Background_" .. theme:lower() .. "_v2.jpg"
	local ok, asset = pcall(function()
		if not isfile(file) then
			local body = httpGet(API_BASE .. "/assets/emote-bg/" .. theme:lower() .. ".jpg")
			if type(body) ~= "string" or body:sub(1, 3) ~= "\255\216\255" then return nil end
			writefile(file, body)
		end
		return getAsset(file)
	end)
	if ok and type(asset) == "string" and asset ~= "" then photos[theme] = asset else photoFailed[theme] = true end
	return photos[theme]
end

function V.refreshBackground()
	local u = V.parts
	if not (u and u.photo and u.photo.Parent) then return end
	local home = V.state.tab == "overview"
	local left = (V.compact and COMPACT.rail or DESKTOP.rail) - 18
	u.photo.Position = UDim2.fromOffset(left, 0); u.photo.Size = UDim2.new(1, -left, 1, 0); u.photo.Visible = home and u.photo.Image ~= ""
	u.wash.Position = u.photo.Position; u.wash.Size = u.photo.Size; u.wash.Visible = not home
end

local function buildBackground(window)
	local theme = V.theme
	local photo = make("ImageLabel", {Name = "Background", BackgroundTransparency = 1, BorderSizePixel = 0, Image = "", ScaleType = Enum.ScaleType.Crop, ImageTransparency = theme == "DarkGlass" and 0.35 or 0, ZIndex = 0}, window)
	round(photo, 18)
	local shade = make("Frame", {Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.bg, BorderSizePixel = 0}, photo); round(shade, 18)
	make("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.82), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 0.18)})}, shade)
	local wash = make("Frame", {Name = "Wash", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0, BackgroundTransparency = theme == "DarkGlass" and 0.2 or 0}, window); round(wash, 18)
	local tint = V.glowColor(); local strength = theme == "Light" and 0.12 or 0.26
	make("UIGradient", {Rotation = 40, Color = ColorSequence.new({ColorSequenceKeypoint.new(0, T.bg:Lerp(tint, strength)), ColorSequenceKeypoint.new(0.55, T.bg), ColorSequenceKeypoint.new(1, T.bg:Lerp(tint, strength * 0.6))})}, wash)
	if photos[theme] then task.defer(function() if photo.Parent then photo.Image = photos[theme]; V.refreshBackground() end end)
	elseif not photoBusy[theme] then
		photoBusy[theme] = true
		task.spawn(function()
			local asset = loadPhoto(theme); photoBusy[theme] = nil
			local target = V.parts and V.parts.photo or photo
			if V.alive and asset and V.theme == theme and target.Parent then target.Image = asset; V.refreshBackground() end
		end)
	end
	return photo, wash
end

function V.buildUI()
	if not V.pages.overview and V.Tabs[1][1] ~= "overview" then table.insert(V.Tabs, 1, {"overview", "Home", "", icon = "home"}) end
	V.gui = newGui()
	local window = make("Frame", {ClipsDescendants = true, Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(880, 640), BackgroundColor3 = T.bg, BorderSizePixel = 0}, V.gui)
	round(window, 18); stroke(window)
	V.window = window; V.ui = nil; V.compactEntered = true
	V.scale = make("UIScale", {}, window); V.zoom = make("NumberValue", {Name = "Zoom", Value = 0.96}, window)
	uiTrack(V.zoom.Changed:Connect(V.updateScale)); V.updateScale()
	if workspace.CurrentCamera then uiTrack(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(V.updateScale)) end

	local photo, wash = buildBackground(window)
	local rail = make("Frame", {Name = "Rail", BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true, Size = UDim2.new(0, 96, 1, 0), ZIndex = 2}, window)
	local fill = make("Frame", {Name = "RailFill", Size = UDim2.new(1, 18, 1, 0), BackgroundColor3 = T.dock, BorderSizePixel = 0}, rail); round(fill, 18); V.shine(fill, 18, 0.07)
	make("Frame", {Name = "RailRule", Position = UDim2.new(1, -1, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = T.rule, BorderSizePixel = 0, ZIndex = 2}, rail)
	local tabList = make("ScrollingFrame", {Name = "TabList", BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(), ZIndex = 2}, rail)
	local topbar = make("Frame", {Name = "TopBar", Position = UDim2.fromOffset(96, 0), Size = UDim2.new(1, -96, 0, 72), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 2}, window)
	local drag = make("Frame", {Name = "TitleBar", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 72), Active = true}, window)

	local logo = make("Frame", {Name = "BrandLogo", Size = UDim2.fromOffset(34, 34), BackgroundColor3 = T.accent, BorderSizePixel = 0, ZIndex = 2}, rail); round(logo, 10)
	local mark = make("TextLabel", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = raw("V"), Font = Enum.Font.GothamBold, TextSize = 18, TextColor3 = T.onAccent}, logo)
	local logoIcon = V.icon(logo, SCRIPT.openIcon or "open", SCRIPT.openIcon and 22 or 24, T.onAccent, function() mark.Visible = false end)
	logoIcon.AnchorPoint = Vector2.new(0.5, 0.5); logoIcon.Position = UDim2.fromScale(0.5, 0.5)

	local heading = label(topbar, "", 20); heading.Name = "PageHeading"; heading.Font = Enum.Font.GothamBold; heading.ZIndex = 3; heading.Visible = false
	local subHeading = label(topbar, "", 12, true); subHeading.Name = "PageSub"; subHeading.ZIndex = 3; subHeading.Visible = false

	local navSelection = make("Frame", {Name = "NavSelection", BackgroundColor3 = T.selection, BorderSizePixel = 0, Size = UDim2.fromOffset(0, 62), ZIndex = 2}, tabList); round(navSelection, 14); stroke(navSelection, T.stroke, 0.45)
	local navMarker = make("Frame", {Name = "NavMarker", BackgroundColor3 = T.accent, BorderSizePixel = 0, Size = UDim2.fromOffset(3, 0), ZIndex = 4}, tabList); round(navMarker, 2)

	local function topButton(name, onClick)
		local b = button(topbar, "", onClick, 36)
		b.Name = name; b.Size = UDim2.fromOffset(36, 36); b.BackgroundColor3 = T.raised; b.BackgroundTransparency = 0.1; b.ZIndex = 3
		round(b, 18); stroke(b, T.stroke, 0.35); V.TouchPad(b, onClick, 6, 6)
		return b
	end

	local tip = make("TextLabel", {Name = "Tooltip", Text = "", Visible = false, BackgroundColor3 = T.overlay, BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = T.text, AnchorPoint = Vector2.new(0.5, 0), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 26), ZIndex = 12}, window)
	round(tip, 8); stroke(tip, T.modalStroke); make("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, tip)

	local surface = make("Frame", {Name = "ContentSurface", ClipsDescendants = true, BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 138), Size = UDim2.new(1, -64, 1, -230)}, window)
	for _, t in ipairs(V.Tabs) do
		local id = t[1]
		local frame = make("ScrollingFrame", {Name = id, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Visible = false, ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable, ScrollBarThickness = V.TouchUi() and 4 or 6}, surface)
		make("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder}, frame)
		make("UIPadding", {PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, frame)
		V.pages[id] = setmetatable({frame = frame, order = 0}, Page)

		local b = button(id == "settings" and rail or tabList, t[2], function() V.selectTab(id) end, 82)
		b.Name = id; b.TextSize = 11; b.ZIndex = 3; b.BackgroundTransparency = 1; b.TextColor3 = T.dim; b.TextTransparency = 1; round(b, 14)
		local tabIcon
		if (t.icon or id) == "home" then
			tabIcon = make("ImageLabel", {Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(20, 20), ImageColor3 = T.dim, ZIndex = 3}, b)
			local roof = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(10, 9), Size = UDim2.fromOffset(12, 12), Rotation = 45, BackgroundColor3 = T.text, BorderSizePixel = 0, ZIndex = 3}, tabIcon); round(roof, 2)
			make("Frame", {Position = UDim2.fromOffset(4, 9), Size = UDim2.fromOffset(12, 9), BackgroundColor3 = T.text, BorderSizePixel = 0, ZIndex = 3}, tabIcon)
		else
			tabIcon = V.icon(b, t.icon or id, 20, T.dim)
		end
		tabIcon.ZIndex = 3
		local caption = label(b, b.Text, 11, true); caption.Name = "Caption"; caption.Font = Enum.Font.GothamMedium; caption.Size = UDim2.new(1, -6, 0, 14); caption.TextXAlignment = Enum.TextXAlignment.Center; caption.TextTruncate = Enum.TextTruncate.AtEnd; caption.ZIndex = 3; caption.TextScaled = true
		make("UITextSizeConstraint", {MaxTextSize = 11, MinTextSize = 8}, caption)
		uiTrack(b:GetPropertyChangedSignal("Text"):Connect(function() caption.Text = b.Text end))
		V.tabButtons[id] = b
	end

	local card = make("Frame", {Name = "ActiveUsage", Size = UDim2.fromOffset(72, 34), BackgroundColor3 = T.raised, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 3}, rail); round(card, 17); stroke(card)
	local live = Color3.fromRGB(78, 201, 126)
	local ring = make("Frame", {Name = "PulseRing", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(17, 17), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = live, BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 3}, card); round(ring, 10)
	local dot = make("Frame", {Name = "LiveDot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(17, 17), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = live, BorderSizePixel = 0, ZIndex = 3}, card); round(dot, 10)
	local count = label(card, "—", 13); count.Name = "Count"; count.Font = Enum.Font.GothamBold; count.Position = UDim2.fromOffset(30, 0); count.Size = UDim2.new(1, -34, 1, 0); count.ZIndex = 3
	local peak = label(card, "", 10, true); peak.Name = "Peak"; peak.Visible = false
	card.MouseEnter:Connect(function()
		if not V.scale then return end
		tip.Text = L("Using Vexro") .. (peak.Text ~= "" and "  ·  " .. peak.Text or "")
		local at = (card.AbsolutePosition - window.AbsolutePosition) / math.max(V.scale.Scale, 0.01)
		tip.Position = UDim2.fromOffset(math.clamp(at.X + 36, 90, window.Size.X.Offset - 90), at.Y + 42); tip.Visible = true
	end)
	card.MouseLeave:Connect(function() tip.Visible = false end)
	local anim
	V.Tickers[#V.Tickers + 1] = function()
		if not count.Parent then return end
		peak.Text = V.peakUsers and raw(L("Peak") .. " " .. tostring(V.peakUsers)) or ""
		local target = V.activeUsers
		if not target then count.Text = "—"
		elseif not V.usageShown then V.usageShown = target; count.Text = tostring(target)
		elseif V.usageShown ~= target and not anim then anim = {from = V.usageShown, to = target, start = os.clock()}
		elseif not anim then count.Text = tostring(target) end
	end
	uiTrack(RunService.Heartbeat:Connect(function()
		if not ring.Parent then return end
		local t = (os.clock() % 1.6) / 1.6
		ring.Size = UDim2.fromOffset(8 + 10 * t, 8 + 10 * t); ring.BackgroundTransparency = 0.45 + 0.55 * t
		if anim then
			local p = math.clamp((os.clock() - anim.start) / 0.6, 0, 1)
			V.usageShown = math.floor(anim.from + (anim.to - anim.from) * (1 - (1 - p) ^ 3) + 0.5)
			count.Text = tostring(V.usageShown); if p >= 1 then anim = nil end
		end
	end))

	local eyeShape
	local function paintEye() eyeShape.Color = (V.showPanel ~= false) and T.text or T.dim end
	local eye = topButton("PreviewToggle", function() V.showPanel = V.showPanel == false; V.saveSettings(); paintEye(); V.updateScale() end)
	local oval = make("Frame", {Name = "Eye", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(19, 12), BackgroundTransparency = 1, ZIndex = 3}, eye); round(oval, 6); eyeShape = stroke(oval, T.text, 0)
	local pupil = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = T.text, BorderSizePixel = 0, ZIndex = 3}, oval); round(pupil, 3); paintEye()

	local size = topButton("SizeButton", function() V.sizePopover(V.parts.size) end); size.Text = raw("Aa"); size.Font = Enum.Font.GothamBold; size.TextSize = 14
	local hide = topButton("MinimizeMenu", function() V.setVisible(false) end)
	make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(16, 2), BackgroundColor3 = T.text, BorderSizePixel = 0, ZIndex = 3}, hide)
	local close = topButton("CloseMenu", function() V.confirm(LF("Close %s?", SCRIPT.name), function() V.cleanup() end) end)
	for _, rot in ipairs({45, -45}) do
		local x = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(18, 2), Rotation = rot, BackgroundColor3 = T.text, BorderSizePixel = 0, ZIndex = 3}, close); round(x, 1)
	end
	V.parts = {topbar = topbar, logo = logo, heading = heading, subHeading = subHeading, navSelection = navSelection, navMarker = navMarker, usage = card, eye = eye, size = size, hide = hide, close = close, drag = drag, surface = surface, rail = rail, tabList = tabList, photo = photo, wash = wash}

	local dragging, origin, startPos
	drag.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = i; origin = i.Position; startPos = window.Position; V.userMoved = true end end)
	uiTrack(UIS.InputChanged:Connect(function(i)
		if dragging and (i == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement)) then
			local d = i.Position - origin; window.Position = startPos + UDim2.fromOffset(d.X, d.Y)
			if V.compact then V.updateScale() end; origin = i.Position; startPos = window.Position
		end
	end))
	uiTrack(UIS.InputEnded:Connect(function(i) if i == dragging then dragging = nil end end))

	local open = button(V.gui, "", function() if os.clock() >= (V.openBlock or 0) then V.setVisible(not V.visible) end end, 60)
	V.open = open; open.Name = "OpenMenu"; open.Size = UDim2.fromOffset(60, 60); open.Position = UDim2.new(0, 14, 0.5, -30); open.BackgroundColor3 = T.raised
	if V.IsPhone() then make("UIScale", {Name = "PhoneScale", Scale = 0.5}, open) end
	round(open, 16); stroke(open)
	local openText = make("TextLabel", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = raw("V"), Font = Enum.Font.GothamBold, TextSize = 30, TextColor3 = T.accent}, open)
	local openIcon = V.icon(open, SCRIPT.openIcon or "open", SCRIPT.openIcon and 38 or 56, SCRIPT.openIcon and T.accent or T.text, function() openText.Visible = false end)
	openIcon.AnchorPoint = Vector2.new(0.5, 0.5); openIcon.Position = UDim2.fromScale(0.5, 0.5); openIcon.ZIndex = 3

	local oi, oo, os0, moved
	open.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then oi = i; oo = i.Position; os0 = open.Position; moved = false end end)
	uiTrack(UIS.InputChanged:Connect(function(i)
		if oi and (i == oi or (oi.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement)) then
			local d = i.Position - oo
			if moved or d.Magnitude > 5 then moved = true; V.openUserMoved = true; V.openBlock = os.clock() + 0.3; open.Position = os0 + UDim2.fromOffset(d.X, d.Y); oo = i.Position; os0 = open.Position end
		end
	end))
	uiTrack(UIS.InputEnded:Connect(function(i) if i == oi then if moved then V.openBlock = os.clock() + 0.3 end; oi = nil end end))

	uiTrack(UIS.InputBegan:Connect(function(i, gp)
		if V.capturing or UIS:GetFocusedTextBox() or i.UserInputType ~= Enum.UserInputType.Keyboard then return end
		local name = i.KeyCode.Name
		if (name == V.Flags.toggleKey or name == "RightShift") and (not gp or name == "RightShift") then V.setVisible(not V.visible) end
	end))
end

function V.applySearch(q)
	q = (q or ""):lower(); local page = V.pages[V.state.tab]; if not page then return end
	for _, o in ipairs(page.frame:GetChildren()) do
		if o:IsA("Frame") then
			local title; for _, c in ipairs(o:GetChildren()) do if c:IsA("TextLabel") and c.Text ~= "" then title = c.Text; break end end
			o.Visible = q == "" or (title ~= nil and title:lower():find(q, 1, true) ~= nil)
		elseif o:IsA("TextLabel") then o.Visible = q == "" end
	end
end

function V.playerName() return (V.userName and V.userName ~= "") and V.userName or player.DisplayName end

function V.buildHome()
	local page = V.pages.overview; if not page then return end
	local hero = make("Frame", {Name = "Home", BackgroundTransparency = 1, Size = UDim2.new(1, -2, 1, -12), LayoutOrder = 1}, page.frame)
	local hour = tonumber(os.date("%H")) or 12
	local greet = (hour >= 5 and hour < 12) and "Morning," or ((hour >= 12 and hour < 18) and "Afternoon," or "Evening,")
	local hello = label(hero, greet, 36); hello.Name = "Greeting"; hello.Font = Enum.Font.GothamBold; hello.AnchorPoint = Vector2.new(0, 1); hello.Position = UDim2.new(0, 0, 1, -114); hello.Size = UDim2.new(1, -250, 0, 40); hello.TextColor3 = Color3.new(1, 1, 1)
	make("UIGradient", {Color = ColorSequence.new(T.accent, T.accent:Lerp(T.text, 0.55))}, hello)
	local who = label(hero, raw(V.playerName()), 36); who.Name = "DisplayName"; who.Font = Enum.Font.GothamBold; who.AnchorPoint = Vector2.new(0, 1); who.Position = UDim2.new(0, 0, 1, -74); who.Size = UDim2.new(1, -250, 0, 40)
	local game_ = label(hero, raw(SCRIPT.name .. " · " .. SCRIPT.game), 12, true); game_.AnchorPoint = Vector2.new(0, 1); game_.Position = UDim2.new(0, 0, 1, -56); game_.Size = UDim2.new(1, -250, 0, 16)
	local start = button(hero, SCRIPT.main.start, function() local s = V.Setters[SCRIPT.main.flag]; if s then s(V.Flags[SCRIPT.main.flag] ~= true) end end, 150)
	start.Name = "QuickMain"; start.AnchorPoint = Vector2.new(0, 1); start.Position = UDim2.new(0, 0, 1, -4); start.Size = UDim2.fromOffset(150, 42); start.BackgroundColor3 = T.accent; start.TextColor3 = T.onAccent
	V.addPaint(SCRIPT.main.flag, function(on) start.Text = L(on and SCRIPT.main.stop or SCRIPT.main.start) end)

	local pinned = {}
	for _, t in ipairs(V.Tabs) do
		local other = t[1] ~= "overview" and t[1] ~= "settings" and V.pages[t[1]]
		if other then
			for _, row in ipairs(other.frame:GetChildren()) do
				local key = row:GetAttribute("FlagKey")
				if key and #pinned < 4 then pinned[#pinned + 1] = {key = key, row = row} end
			end
		end
	end
	if #pinned == 0 then return end
	local card = make("Frame", {Name = "Pinned", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, -4), Size = UDim2.fromOffset(232, 44 + #pinned * 46), BackgroundColor3 = T.bg, BackgroundTransparency = 0.25, BorderSizePixel = 0}, hero)
	round(card, 18); stroke(card); V.shine(card, 18)
	local title = label(card, "Pinned", 12, true); title.Position = UDim2.fromOffset(16, 12); title.Size = UDim2.new(1, -32, 0, 20)
	for i, pin in ipairs(pinned) do
		local source = pin.row:FindFirstChildOfClass("TextLabel")
		local name = label(card, source and source.Text or pin.key, 13); name.Position = UDim2.fromOffset(16, 44 + (i - 1) * 46); name.Size = UDim2.new(1, -86, 0, 46); name.TextWrapped = true
		local knob = V.pinSwitch(card, pin.key); knob.AnchorPoint = Vector2.new(1, 0.5); knob.Position = UDim2.new(1, -14, 0, 67 + (i - 1) * 46)
	end
end

function V.buildExtras()
	V.buildHome()
	local window, main = V.window, SCRIPT.main
	local function running() return V.Flags[main.flag] == true end
	local function toggleMain() local s = V.Setters[main.flag]; if s then s(not running()) end end

	local row = make("Frame", {Name = "SearchRow", BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 86), Size = UDim2.new(1, -64, 0, 40)}, window)
	local search = make("TextBox", {Name = "Search", PlaceholderText = "Search settings...", Text = "", TextSize = 14, Font = Enum.Font.Gotham, ClearTextOnFocus = false, TextColor3 = T.text, PlaceholderColor3 = T.dim, BackgroundColor3 = T.input, BorderSizePixel = 0, Size = UDim2.new(1, -146, 0, 40), TextXAlignment = Enum.TextXAlignment.Left}, row)
	round(search, 20); stroke(search); make("UIPadding", {PaddingLeft = UDim.new(0, 44), PaddingRight = UDim.new(0, 12)}, search)
	local searchIcon = V.icon(search, "search", 20, T.dim); searchIcon.Position = UDim2.fromOffset(-32, 10)
	V.search = search; uiTrack(search:GetPropertyChangedSignal("Text"):Connect(function() V.applySearch(search.Text) end))

	local mainBtn = button(row, main.start, toggleMain, 134); mainBtn.Name = "MainAction"; mainBtn.AnchorPoint = Vector2.new(1, 0); mainBtn.Position = UDim2.new(1, 0, 0, 0); mainBtn.Size = UDim2.fromOffset(134, 40); mainBtn.BackgroundColor3 = T.accent; mainBtn.TextColor3 = T.onAccent; mainBtn.TextSize = 12
	local mainPadding = make("UIPadding", {PaddingLeft = UDim.new(0, 22)}, mainBtn)
	local mainIcon = V.icon(mainBtn, "play", 16, T.onAccent); mainIcon.Position = UDim2.new(0, -20, 0.5, -8)

	local dock = make("Frame", {Name = "Dock", BackgroundColor3 = T.dock, BorderSizePixel = 0, Position = UDim2.new(0, 96, 1, -64), Size = UDim2.new(1, -96, 0, 64), ZIndex = 2}, window); round(dock, 16); stroke(dock); V.shine(dock, 16)
	local box = make("Frame", {BackgroundColor3 = T.raised, BorderSizePixel = 0, Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(44, 44)}, dock); round(box, 9)
	local boxIcon = V.icon(box, main.icon or "autofarm", 24, T.text); boxIcon.AnchorPoint = Vector2.new(0.5, 0.5); boxIcon.Position = UDim2.fromScale(0.5, 0.5)
	local dockTitle = label(dock, main.title, 14); dockTitle.Font = Enum.Font.GothamMedium; dockTitle.Position = UDim2.fromOffset(66, 11); dockTitle.Size = UDim2.new(1, -180, 0, 23)
	local dockSub = label(dock, "", 10, true); dockSub.Position = UDim2.fromOffset(66, 35); dockSub.Size = UDim2.new(1, -180, 0, 18)
	local playBtn = button(dock, "", toggleMain, 44); playBtn.Name = "DockPlay"; playBtn.AnchorPoint = Vector2.new(1, 0.5); playBtn.Position = UDim2.new(1, -24, 0.5, 0); playBtn.Size = UDim2.fromOffset(44, 44); playBtn.BackgroundColor3 = T.accent; playBtn.TextColor3 = T.onAccent; playBtn.TextSize = 10; round(playBtn, 22)
	local playIcon = V.icon(playBtn, "play", 22, T.onAccent); playIcon.AnchorPoint = Vector2.new(0.5, 0.5); playIcon.Position = UDim2.fromScale(0.5, 0.5)

	local progress = make("Frame", {Name = "Progress", Position = UDim2.new(0, 14, 1, -3), Size = UDim2.new(1, -28, 0, 2), BackgroundColor3 = T.progress, BorderSizePixel = 0, ClipsDescendants = true}, dock)
	local fill = make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = T.text, BorderSizePixel = 0}, progress)

	V.Tickers[#V.Tickers + 1] = function()
		local on = running()
		mainBtn.Text = L(on and main.stop or main.start)
		local asset = V.iconAssets[on and "stop" or "play"]
		if asset then mainIcon.Image = asset; playIcon.Image = asset; playBtn.Text = "" else playBtn.Text = L(on and "Stop" or "Start") end
		dockSub.Text = L(on and "Active" or "Inactive")
		fill.Size = UDim2.fromScale(on and 1 or 0, 1)
	end

	V.panels = {}
	local live = make("Frame", {Name = "SidePanel", BackgroundColor3 = T.bg, BorderSizePixel = 0, Size = UDim2.fromOffset(280, 640), Visible = false}, V.gui)
	round(live, 18); stroke(live); V.shine(live, 18, 0.11)
	local liveScale = make("UIScale", {}, live)
	V.panels[1] = {frame = live, scale = liveScale, yOff = 0}
	local liveTitle = label(live, "Live Stats", 16); liveTitle.Font = Enum.Font.GothamMedium; liveTitle.Position = UDim2.fromOffset(18, 16); liveTitle.Size = UDim2.new(1, -124, 0, 24)
	local metricValue = label(live, "—", 20); metricValue.Name = "MetricValue"; metricValue.Font = Enum.Font.GothamBold; metricValue.TextXAlignment = Enum.TextXAlignment.Right; metricValue.Position = UDim2.new(1, -110, 0, 14); metricValue.Size = UDim2.fromOffset(92, 26)
	local metricCaption = label(live, SCRIPT.metric.caption, 9, true); metricCaption.TextXAlignment = Enum.TextXAlignment.Right; metricCaption.Position = UDim2.new(1, -110, 0, 42); metricCaption.Size = UDim2.fromOffset(92, 18)
	V.Tickers[#V.Tickers + 1] = function() local ok, value = pcall(SCRIPT.metric.get); metricValue.Text = ok and tostring(value) or "—" end
	local liveSub = label(live, raw(player.DisplayName .. "  @" .. player.Name), 11, true); liveSub.Position = UDim2.fromOffset(18, 42); liveSub.Size = UDim2.new(1, -124, 0, 18)
	for index, item in ipairs(SCRIPT.stats) do
		local y = 80 + (index - 1) * 32
		local l = label(live, item[1], 12, true); l.Position = UDim2.fromOffset(18, y); l.Size = UDim2.fromOffset(120, 22)
		local v = label(live, "-", 13); v.Font = Enum.Font.GothamMedium; v.AnchorPoint = Vector2.new(1, 0); v.Position = UDim2.new(1, -18, 0, y); v.Size = UDim2.fromOffset(130, 22); v.TextXAlignment = Enum.TextXAlignment.Right
		make("Frame", {BackgroundColor3 = T.rule, BorderSizePixel = 0, Position = UDim2.fromOffset(18, y + 27), Size = UDim2.new(1, -36, 0, 1)}, live)
		V.Tickers[#V.Tickers + 1] = function() local ok, s = pcall(item[2]); v.Text = L(ok and tostring(s) or "-") end
	end

	local parts = V.parts
	parts.row, parts.mainButton, parts.mainPadding, parts.mainIcon, parts.dock = row, mainBtn, mainPadding, mainIcon, dock
	V.ui = parts; V.applyLayout()

	uiTrack(RunService.RenderStepped:Connect(function()
		if not (V.window and V.window.Parent and V.scale) then return end
		local sc = V.scale.Scale; local show = V.panelsEnabled == true and V.window.Visible
		local gs, wp, ws = V.gui.AbsoluteSize, V.window.Position, V.window.AbsoluteSize
		local left = gs.X * wp.X.Scale + wp.X.Offset - ws.X * 0.5
		local top = gs.Y * wp.Y.Scale + wp.Y.Offset - ws.Y * 0.5
		for _, p in ipairs(V.panels) do
			p.frame.Visible = show
			if show then p.scale.Scale = sc; p.frame.Position = UDim2.fromOffset(left + ws.X + 16 * sc, top + p.yOff * sc) end
		end
	end))
	V.updateScale()
end

function V.cleanupGlass()
	local g = V.glass
	if g then
		if g.connection then g.connection:Disconnect() end
		if g.effect then g.effect:Destroy() end
		if g.folder then g.folder:Destroy() end
	end
	V.glass = nil
end
function V.applyGlass()
	V.cleanupGlass()
	if V.theme ~= "DarkGlass" or not V.window then return end
	V.window.BackgroundTransparency = 0.42
	local dock = V.window:FindFirstChild("Dock"); if dock then dock.BackgroundTransparency = 0.3 end
	if V.search then V.search.BackgroundTransparency = 0.3 end
	for _, page in pairs(V.pages) do for _, o in ipairs(page.frame:GetChildren()) do if o:IsA("Frame") then o.BackgroundTransparency = 0.3 end end end
	for _, p in ipairs(V.panels or {}) do p.frame.BackgroundTransparency = 0.42 end
	local g = {folder = Instance.new("Folder"), effect = Instance.new("DepthOfFieldEffect"), panels = {}}
	g.folder.Name = "VexroPanelGlass"; g.effect.Name = "VexroPanelDepthBlur"; g.effect.FarIntensity = 0; g.effect.NearIntensity = 1; g.effect.FocusDistance = 1; g.effect.InFocusRadius = 0.1; g.effect.Enabled = false
	V.glass = g
	local frames = {V.window}; for _, p in ipairs(V.panels or {}) do frames[#frames + 1] = p.frame end
	for _, panel in ipairs(frames) do
		local part = Instance.new("Part"); part.Name = "PanelGlass"; part.Material = Enum.Material.Glass; part.Color = Color3.new(0, 0, 0); part.Transparency = 0.99; part.Anchored = true; part.CanCollide = false; part.CanTouch = false; part.CanQuery = false; part.CastShadow = false; part.Locked = true; part.Size = Vector3.new(1, 1, 0.001); part.Parent = g.folder
		local mesh = Instance.new("SpecialMesh"); mesh.MeshType = Enum.MeshType.Brick; mesh.Scale = Vector3.new(1, 1, 0); mesh.Offset = Vector3.new(0, 0, -0.000001); mesh.Parent = part
		g.panels[#g.panels + 1] = {panel = panel, part = part, mesh = mesh}
	end
	local function update()
		if V.glass ~= g or not V.alive then V.cleanupGlass(); return end
		local camera = workspace.CurrentCamera; if not camera then g.effect.Enabled = false; return end
		pcall(function() if g.folder.Parent ~= camera then g.folder.Parent = camera end; if g.effect.Parent ~= camera then g.effect.Parent = camera end end)
		local inset = (V.gui and V.gui.IgnoreGuiInset) and game:GetService("GuiService"):GetGuiInset() or Vector2.zero
		local any = false
		for _, entry in ipairs(g.panels) do
			local panel, part = entry.panel, entry.part
			local visible = V.gui and V.gui.Enabled and panel.Parent and panel.Visible and panel.AbsoluteSize.X > 2
			part.Transparency = visible and 0.99 or 1
			if visible then
				any = true
				local pad = math.min(12, math.min(panel.AbsoluteSize.X, panel.AbsoluteSize.Y) * 0.025)
				local pos = panel.AbsolutePosition + inset + Vector2.new(pad, pad)
				local size = panel.AbsoluteSize - Vector2.new(pad * 2, pad * 2)
				local a = camera:ViewportPointToRay(pos.X, pos.Y, 0.002).Origin
				local b = camera:ViewportPointToRay(pos.X + size.X, pos.Y, 0.002).Origin
				local c = camera:ViewportPointToRay(pos.X + size.X, pos.Y + size.Y, 0.002).Origin
				part.CFrame = CFrame.fromMatrix((a + c) * 0.5, camera.CFrame.XVector, camera.CFrame.YVector, camera.CFrame.ZVector)
				entry.mesh.Scale = Vector3.new((b - a).Magnitude, (b - c).Magnitude, 0)
			end
		end
		g.effect.Enabled = any
	end
	g.connection = RunService.RenderStepped:Connect(update); update()
end

-- ===============================================================
-- PICKERS, ONBOARDING & SETTINGS SHELL
-- ===============================================================
V.LanguageOptions = {
	{"TR", "Türkçe", "Turkish", "🇹🇷"}, {"EN", "English", "English", "🇺🇸"}, {"ES", "Español", "Spanish", "🇪🇸"}, {"AR", "العربية", "Arabic", "🇸🇦"},
	{"FR", "Français", "French", "🇫🇷"}, {"HI", "हिन्दी", "Hindi", "🇮🇳"}, {"PT", "Português", "Portuguese", "🇧🇷"}, {"RU", "Русский", "Russian", "🇷🇺"},
	{"DE", "Deutsch", "German", "🇩🇪"}, {"ID", "Bahasa Indonesia", "Indonesian", "🇮🇩"}, {"JA", "日本語", "Japanese", "🇯🇵"}, {"KO", "한국어", "Korean", "🇰🇷"},
}
V.LanguageCopy = {
	EN = {title = "Make yourself at home", body = "Choose your language for %s. You can change it later in Settings.", next = "Continue"},
	TR = {title = "Kendi dilinde başla", body = "%s için kullanmak istediğin dili seç.", next = "Devam et"},
	ES = {title = "Empieza en tu idioma", body = "Elige tu idioma para %s.", next = "Continuar"},
	AR = {title = "ابدأ بلغتك", body = "اختر لغتك في %s.", next = "متابعة"},
	FR = {title = "Commence dans ta langue", body = "Choisis ta langue pour %s.", next = "Continuer"},
	HI = {title = "अपनी भाषा में शुरू करें", body = "%s के लिए अपनी भाषा चुनें।", next = "जारी रखें"},
	PT = {title = "Comece no seu idioma", body = "Escolha seu idioma para o %s.", next = "Continuar"},
	RU = {title = "Начните на своём языке", body = "Выберите язык %s.", next = "Продолжить"},
	DE = {title = "Fühl dich wie zu Hause", body = "Wähle deine Sprache für %s.", next = "Weiter"},
	ID = {title = "Mulai dengan bahasamu", body = "Pilih bahasa untuk %s.", next = "Lanjutkan"},
	JA = {title = "あなたの言語で始めよう", body = "%s の言語を選択してください。", next = "続ける"},
	KO = {title = "내 언어로 시작하세요", body = "%s에서 사용할 언어를 선택하세요.", next = "계속"},
}

function V.rebuildUI(showWindow)
	local wasVisible, tab = V.visible, V.state.tab
	local windowPos = V.window and V.window.Parent and V.window.Position
	local openButton = V.gui and V.gui:FindFirstChild("OpenMenu")
	local openPos = openButton and openButton.Position
	for _, c in ipairs(V.uiConns) do pcall(function() c:Disconnect() end) end
	V.uiConns = {}; V.cleanupGlass()
	if V.gui then pcall(function() V.gui:Destroy() end) end
	V.pages, V.tabButtons, V.Tickers, V.Paints, V.Defaults, V.Setters = {}, {}, {}, {}, {}, {}
	V.buildUI(); V.buildPages(V.pages); V.buildSettings(V.pages.settings); V.buildExtras()
	if V.userMoved and windowPos then V.window.Position = windowPos; V.compactEntered = false end
	if openPos then local ob = V.gui:FindFirstChild("OpenMenu"); if ob then ob.Position = openPos end end
	V.selectTab(tab or V.Tabs[1][1]); V.applyGlass(); V.visible = false; V.setVisible(showWindow ~= nil and showWindow or wasVisible ~= false)
end

function V.openLanguagePicker(onboarding, after)
	local selected = V.lang
	V.modal(raw("VEXRO  /  " .. L("Language")), function(list, close)
		local title = label(list, "", 22); title.Font = Enum.Font.GothamBold; title.Size = UDim2.new(1, -8, 0, 34); title.LayoutOrder = 1
		local body = label(list, "", 12, true); body.Size = UDim2.new(1, -8, 0, 40); body.TextWrapped = true; body.LayoutOrder = 2
		local grid = make("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 4 * 74), LayoutOrder = 3}, list)
		make("UIGridLayout", {SortOrder = Enum.SortOrder.LayoutOrder, FillDirectionMaxCells = 3, CellSize = UDim2.new(1 / 3, -7, 0, 64), CellPadding = UDim2.fromOffset(10, 10)}, grid)
		local confirm, buttons = nil, {}
		local function refresh()
			local copy = V.LanguageCopy[selected] or V.LanguageCopy.EN
			title.Text = copy.title; body.Text = string.format(copy.body, SCRIPT.name); confirm.Text = copy.next
			for code, b in pairs(buttons) do
				local active = code == selected
				b.BackgroundColor3 = active and T.selection or T.raised; b.NativeName.TextColor3 = active and T.text or T.dim; b.SelectedCheck.Visible = active
			end
		end
		for i, entry in ipairs(V.LanguageOptions) do
			local code = entry[1]
			local b = button(grid, "", function() selected = code; refresh(); if code ~= "EN" then task.spawn(V.loadLocale, code, 0) end end, 100); b.LayoutOrder = i
			local flag = label(b, raw(entry[4]), 24); flag.Position = UDim2.fromOffset(10, 16); flag.Size = UDim2.fromOffset(32, 32); flag.TextXAlignment = Enum.TextXAlignment.Center
			local native = label(b, raw(entry[2]), 14); native.Name = "NativeName"; native.Position = UDim2.fromOffset(49, 8); native.Size = UDim2.new(1, -77, 0, 24)
			local english = label(b, raw(entry[3]), 10, true); english.Position = UDim2.fromOffset(49, 33); english.Size = UDim2.new(1, -65, 0, 19)
			local check = V.icon(b, "check", 16, T.text); check.Name = "SelectedCheck"; check.Position = UDim2.new(1, -26, 0.5, -8)
			buttons[code] = b
		end
		confirm = button(list, "", function() close(); V.lang = selected; if onboarding then if after then after() end else V.saveSettings(); V.rebuildUI() end end, 100)
		confirm.Size = UDim2.new(1, -8, 0, 42); confirm.BackgroundColor3 = T.accent; confirm.TextColor3 = T.onAccent; confirm.LayoutOrder = 4
		refresh()
	end, 720, 570, onboarding)
end

function V.openThemePicker(onboarding, after)
	V.modal("Theme", function(list, close)
		for i, name in ipairs(V.ThemeOrder) do
			local theme = V.Themes[name]
			local b = button(list, "", function() close(); V.applyTheme(name); V.saveSettings(); if onboarding then if after then after() end else V.rebuildUI() end end, 100)
			b.LayoutOrder = i; b.Size = UDim2.new(1, -8, 0, 68); b.BackgroundColor3 = theme.bg; stroke(b, name == V.theme and theme.accent or theme.stroke)
			local title = label(b, raw(V.themeLabel(name)), 15); title.TextColor3 = theme.text; title.Position = UDim2.fromOffset(14, 8); title.Size = UDim2.new(1, -44, 0, 24)
			for k = 1, 4 do
				local color = V.ThemePalettes[name] and hexColor(V.ThemePalettes[name][k]) or ({theme.bg, theme.raised, theme.dim, theme.accent})[k]
				local swatch = make("Frame", {Position = UDim2.new((k - 1) / 4, 14, 0, 40), Size = UDim2.new(0.25, -18, 0, 14), BackgroundColor3 = color, BorderSizePixel = 0}, b); round(swatch, 4)
			end
		end
	end, 430, 500, onboarding)
end

function V.runOnboarding(done)
	V.lang = "EN"; V.gui = newGui(); V.onboarding = true
	V.openLanguagePicker(true, function()
		V.openThemePicker(true, function()
			V.saveSettings(); V.onboarding = false
			if V.gui then V.gui:Destroy(); V.gui = nil end
			if done then done() end
		end)
	end)
end

function V.buildSettings(p)
	p:Section("Appearance")
	local nativeName = V.lang; for _, o in ipairs(V.LanguageOptions) do if o[1] == V.lang then nativeName = o[2] end end
	local _, langBtn = p:Button("Language", raw(nativeName), function() V.openLanguagePicker(false) end, 180)
	langBtn.BackgroundColor3 = T.raised; round(langBtn, 12); stroke(langBtn, T.stroke, 0.35); V.rowIcon(langBtn.Parent, "128613818761320")
	local _, themeBtn = p:Button("Theme", raw(V.themeLabel(V.theme)), function() V.openThemePicker(false) end, 180)
	themeBtn.BackgroundColor3 = T.raised; round(themeBtn, 12); stroke(themeBtn, T.stroke, 0.35); V.rowIcon(themeBtn.Parent, "84339441643404")
	local sizeRow = p:row(56); local sizeTitle = label(sizeRow, "Interface size", 14); sizeTitle.Position = UDim2.fromOffset(14, 16); sizeTitle.Size = UDim2.new(1, -300, 0, 24); V.rowIcon(sizeRow, "qol")
	local sizeBox, sizePaint = V.segmented(sizeRow, V.SIZES, V.uiScale or 1, V.setInterfaceScale, 250); sizeBox.AnchorPoint = Vector2.new(1, 0.5); sizeBox.Position = UDim2.new(1, -12, 0.5, 0); V.sizePaint = sizePaint
	p:Section("Configs")
	p:Input("Config Name", "default", raw(V.cfgName))
	p:Button("Save Config", "Save", function() V.notify("Config", "UI shell ready (no backend action).") end)
	p:Button("Load Config", "Load", function() V.notify("Config", "UI shell ready (no backend action).") end)
	p:Section("Behaviour")
	p:Toggle("autoSave", "Auto Save", false)
	p:Keybind("toggleKey", "Toggle Key", "RightControl")
	p:Section(raw("Community"))
	p:Button("Discord", "Copy Invite", function()
		if type(setclipboard) == "function" then pcall(setclipboard, SCRIPT.discord); V.notify("Discord", "Invite link copied.") end
	end, 140)
end

-- ===============================================================
-- UI TAB SKELETON (NO GAME FEATURES)
-- ===============================================================
V.Tabs = {
	{"player", "Player", "Movement, gravity, fly, noclip and anti-AFK", icon = "10747373176"},
	{"protection", "Protection", "Vehicle, ball, player anti-fling and anti-force sit", icon = "10734951847"},
	{"visuals", "Visuals", "Player ESP, house ESP, day/night and fullbright", icon = "10723346959"},
	{"teleport", "Teleport", "Players, houses, lots and map locations", icon = "10734886004"},
	{"avatar", "Avatar", "Outfit copy, asset ID, scale, animations and RGB", icon = "10734952036"},
	{"troll", "Troll", "Target actions, client visuals and funny effects", icon = "10734962068"},
	{"op", "OP", "Mass player and house-wide actions", icon = "10709818626"},
	{"house", "House", "Doors, curtains, garage, permissions and music", icon = "10723407389"},
	{"vehicle", "Vehicle", "Spawn cars, speed boost, RGB paint and car fly", icon = "10709789810"},
	{"server", "Server", "Server stats, rejoin and server hop", icon = "10734949856"},
	{"settings", "Settings", "Configs, toggle key and auto save", icon = "10734950309"},
}

SCRIPT.metric = {caption = "PLAYERS", get = function() return tostring(#Players:GetPlayers()) end}
SCRIPT.main = {flag = "antiPlayerFlingOn", icon = "10734951367", title = "Shield", start = "Start", stop = "Stop"}
SCRIPT.stats = {
	{"Shield", function() return V.Flags.antiPlayerFlingOn and "Active" or "Inactive" end},
	{"Target", function() return "None" end},
	{"Players", function() return raw(tostring(#Players:GetPlayers()) .. "/32") end},
	{"Time", function()
		local ct = tonumber(Lighting.ClockTime) or 12
		return raw(string.format("%02d:%02d", math.floor(ct) % 24, math.floor((ct - math.floor(ct)) * 60)))
	end},
}

function V.buildPages(P)
	P.player:Section("Movement")
	P.player:Toggle("walkSpeedOn", "Custom WalkSpeed", false)
	P.player:Slider("walkSpeedVal", "WalkSpeed", 16, 200, 32, 2, "x")
	P.player:Toggle("flyOn", "Fly", false)
	P.player:Toggle("noclipOn", "Noclip", false)

	P.protection:Section("Master Control")
	P.protection:Toggle("allProtectOn", "All Protection", false)
	P.protection:Toggle("antiPlayerFlingOn", "Anti-Player Fling", false)
	P.protection:Toggle("antiForceSitOn", "Anti-Sit / Grab / Couch Trap", false)

	P.visuals:Section("ESP & Lighting")
	P.visuals:Toggle("playerEspOn", "Player ESP", false)
	P.visuals:Toggle("houseEspOn", "Claimed House ESP", false)
	P.visuals:Dropdown("dayNightMode", "Day / Night Preset", {{v = "default", label = "Game Default"}, {v = "day", label = "Day"}, {v = "night", label = "Night"}}, "default")
	P.visuals:Toggle("fullbrightOn", "Fullbright", false)

	P.teleport:Section("Destinations")
	P.teleport:Button("Teleport to Player", "Select Player")
	P.teleport:Button("Teleport to Claimed House", "Claimed Houses")
	P.teleport:Button("Save Current Position", "Save Waypoint")

	P.avatar:Section("Customization")
	P.avatar:Input("Catalog Asset ID", "Asset or Bundle ID", "")
	P.avatar:Button("Copy Player Outfit", "Select Player")
	P.avatar:Toggle("rgbBodyOn", "RGB Body Color", false)

	P.troll:Section("Target UI")
	P.troll:Stat("Selected Target", function() return "None" end)
	P.troll:Button("Choose Target Player", "Select Target")
	P.troll:Toggle("spectateOn", "Spectate Target", false)
	P.troll:Toggle("orbitOn", "Orbit Target", false)

	P.op:Section("Mass UI")
	P.op:Button("Bring All Players", "Bring All")
	P.op:Button("Kill All Players", "Kill All")
	P.op:Toggle("loopAudioAllOn", "Loop Audio All Players", false)

	P.house:Section("House UI")
	P.house:Button("Lock / Unlock Doors", "Toggle Lock")
	P.house:Toggle("antiBanHouseOn", "Anti-House Ban", false)
	P.house:Input("Music Audio ID", "Enter Roblox Sound ID", "")

	P.vehicle:Section("Vehicle UI")
	P.vehicle:Button("Spawn Vehicle", "Vehicle List")
	P.vehicle:Toggle("carSpeedOn", "Custom Car Speed / Boost", false)
	P.vehicle:Toggle("carFlyOn", "Car Fly", false)

	P.server:Section("Server UI")
	P.server:Stat("Players", function() return raw(tostring(#Players:GetPlayers()) .. " / 32") end)
	P.server:Button("Rejoin Current Server", "Rejoin")
	P.server:Button("Copy Job ID", "Copy")
end

-- ===============================================================
-- STARTUP / CLEANUP
-- ===============================================================
function V.cleanup()
	if V.alive and (V.started or V.lastBeat) then task.spawn(V.sendDisconnect) end
	V.alive = false
	if V.loadingGui then pcall(function() V.loadingGui:Destroy() end) end
	for _, c in ipairs(V.conns) do pcall(function() c:Disconnect() end) end; V.conns = {}
	for _, c in ipairs(V.uiConns) do pcall(function() c:Disconnect() end) end; V.uiConns = {}
	pcall(V.cleanupGlass)
	if V.gui then pcall(function() V.gui:Destroy() end) end
	if _g[KEY] and _g[KEY].V == V then _g[KEY] = nil; _g[KEY .. "Cleanup"] = nil end
end
_g[KEY .. "Cleanup"] = V.cleanup

local function guard(name, fn)
	task.spawn(function() setId(); local ok, err = pcall(fn); if not ok then warn("[" .. KEY .. "] " .. name .. ": " .. tostring(err)) end end)
end

function V.launch()
	if not V.alive or V.started then return end
	if V.lang ~= "EN" then V.loadLocale(V.lang, 3) end
	V.started, V.startedAt = true, os.clock()
	V.buildUI(); V.buildPages(V.pages); V.buildSettings(V.pages.settings); V.buildExtras()
	if V.menuKey and V.Setters.toggleKey then V.Setters.toggleKey(V.menuKey, true) end
	V.applyGlass(); V.selectTab(V.Tabs[1][1])
	guard("tickers", function() while V.alive do for _, t in ipairs(V.Tickers) do pcall(t) end; task.wait(0.5) end end)
	guard("presence", V.presenceLoop)
	V.visible = false; V.setVisible(true)
	V.notify(raw(SCRIPT.name), LF("Menu: press %s to open/close", tostring(V.Flags.toggleKey)))
end

function V.start()
	_g[KEY] = {V = V, F = F}
	V.fetchIcons()
	local saved = V.loadSettings()
	if not saved then
		local prefix = tostring(player.LocaleId or ""):sub(1, 2):upper()
		V.lang = table.find(V.LANG_CODES, prefix) and prefix or "EN"
	end
	task.spawn(function()
		pcall(V.sendHeartbeat); pcall(V.fetchActive)
		if saved then V.launch() else V.runOnboarding(V.launch) end
	end)
end

local ok, err = pcall(V.start)
if not ok then warn("[" .. KEY .. "] failed to start: " .. tostring(err)); pcall(V.cleanup) end
