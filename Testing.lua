--Made by Soren Roblox:Oyuncu15q Discord:_ege.
-- Vexro UI Template | design: Vexro Emote 6.5 (top tab bar) / Vexro Hub
--
-- Sections: SCRIPT CONFIG > UI CORE (do not edit) > SCRIPT AREA (your features) > START > TRANSLATIONS
-- Startup flow: loading screen > (first launch only) language picker > theme picker > menu. Saved afterwards.
-- Phones get a small draggable menu; Right Shift also opens it and frees the mouse in first person.

-- ===============================================================
-- SCRIPT CONFIG (change for every new script)
-- ===============================================================
local SCRIPT = {
	id = "bh",                            -- unique, a-z 0-9 "-": Vexro Cloud counts users per id
	name = "KERR HUB",        -- shown in pickers, toasts and the close dialog
	short = "HUB - BROOKHAVEN  /  V1.1",  -- on the loading screen and the pickers
	version = "Kerr Hub BH 1.1",         -- max 20 characters, sent to Vexro Cloud
	folder = "KerrBrookhaven",           -- executor workspace folder (settings, configs, icons)
	game = "Brookhaven RP",               -- fallback place name for Vexro Cloud
	openIcon = "138865425844249",         -- custom OpenMenu icon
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

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui", 10)
if not playerGui then return end

local V = {
	conns = {}, Flags = {}, Setters = {}, Defaults = {}, Tickers = {},
	pages = {}, tabButtons = {}, alive = true, loading = false, compact = false, KeyFlags = {},
	cfgName = "default", state = {tab = nil},
}
local F = {}   -- feature functions of this script

local function track(c) V.conns[#V.conns + 1] = c; return c end


-- ===============================================================
-- THEME (Vexro Emote V6 / Dark AMOLED)
-- ===============================================================
local T = {
	bg = Color3.fromRGB(13, 13, 13), panel = Color3.fromRGB(13, 13, 13), raised = Color3.fromRGB(30, 30, 30),
	text = Color3.fromRGB(255, 255, 255), dim = Color3.fromRGB(160, 160, 160), accent = Color3.fromRGB(255, 255, 255),
	onAccent = Color3.fromRGB(0, 0, 0), stroke = Color3.fromRGB(44, 44, 44), rule = Color3.fromRGB(30, 30, 30),
	selection = Color3.fromRGB(30, 30, 30), overlay = Color3.fromRGB(18, 18, 18), modalStroke = Color3.fromRGB(58, 58, 58),
	good = Color3.fromRGB(120, 255, 120), bad = Color3.fromRGB(255, 90, 90),
}
V.T = T

-- Connections that belong to one build of the UI; they are dropped when the UI is rebuilt (language / theme change)
V.uiConns = {}
local function uiTrack(c) V.uiConns[#V.uiConns + 1] = c; return c end

-- ===============================================================
-- THEMES
-- ===============================================================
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
	local brown = V.Themes.Brown   -- Brown has hand-tuned surfaces in Vexro Emote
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
	for k, v in pairs(V.Themes[name]) do T[k] = v end   -- T is shared by every UI builder, so a rebuild picks the colours up
end


-- ===============================================================
-- LANGUAGES (12)
-- ===============================================================
V.lang = "EN"
V.Translations = {}   -- english text -> {TR = ..., ...} or API string map
V.LocaleData = {}     -- [code] = validated API texts map
V.LocaleFallbacks = {} -- [code] = device-cached texts map
V.LocaleFetching = {} -- [code] = true while downloading
V.localeFallback = nil
V.Missing = {}        -- english texts that had no translation (read by the skill's test harness)
V.Known = {}          -- strings that are already localized / must not be translated
V.LANG_CODES = {"TR", "EN", "ES", "AR", "FR", "HI", "PT", "RU", "DE", "ID", "JA", "KO"}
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
local function LS(suffix)   -- translate a suffix like " throws" but keep its surrounding spaces
	if not suffix or suffix == "" then return "" end
	local pre, word, post = suffix:match("^(%s*)(.-)(%s*)$")
	return pre .. L(word) .. post
end
V.L = L
function V.upper(s)   -- unicode aware upper-case (Turkish i/ı, accented Latin, Cyrillic)
	local ok, res = pcall(function()
		local out = {}
		for _, c in utf8.codes(s) do
			if c < 128 then
				if V.lang == "TR" and c == 105 then c = 0x130 elseif c >= 97 and c <= 122 then c = c - 32 end
			elseif c >= 0xE0 and c <= 0xFE and c ~= 0xF7 then c = c - 32
			elseif c == 0x131 then c = 73
			elseif c == 0x11F or c == 0x15F or c == 0x153 then c = c - 1
			elseif c >= 0x430 and c <= 0x44F then c = c - 32
			elseif c >= 0x450 and c <= 0x45F then c = c - 80 end
			out[#out + 1] = utf8.char(c)
		end
		return table.concat(out)
	end)
	return raw(ok and res or s:upper())
end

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
-- Lumen-like depth: a light that fades down a raised surface, with a thin lit top edge. An overlay is used because a
-- UIGradient only multiplies the surface colour and would do nothing on the black themes.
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

local SUF = {"", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"}
local function fmtNum(n)
	n = tonumber(n) or 0
	local i = 1
	while math.abs(n) >= 1000 and i < #SUF do n = n / 1000; i = i + 1 end
	local s
	if i == 1 then s = tostring(math.floor(n + 0.5))
	else s = string.format("%.2f", n):gsub("0+$", ""):gsub("%.$", "") end
	return s .. SUF[i]
end
V.fmtNum = fmtNum

-- Same as Vexro Emote: the UI lives under PlayerGui (CoreGui/gethui raises thread capability errors)
local function guiParent()
	return playerGui
end
-- ===============================================================
-- TOUCH & MOBILE HELPERS (Vexro Emote V7 parity)
-- ===============================================================
local TOUCH_MIN, PAD_CAP = 40, 7
V.touchPads = {}
function V.IsPhone()
	return V.forceTouch == true or (UIS.TouchEnabled == true and not UIS.MouseEnabled)
end
function V.TouchUi()
	return V.forceTouch == true or V.compact == true or UIS.TouchEnabled == true
end
function V.PopupScale()
	return V.IsPhone() and 0.6 or 1
end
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
-- NOTIFICATIONS + MODAL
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
	-- On a phone dialogs use the same, smaller scale as the compact menu or PopupScale.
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
		local tw = tween(shade, {BackgroundTransparency = 1}, 0.16)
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
		button(list, "Confirm", function() close(); task.spawn(action) end, 354)
	end, 390, 250)
end

local function httpGet(url)
	local fn = (syn and syn.request) or request or http_request or (http and http.request)
	if fn then
		local ok, r = pcall(fn, {Url = url, Method = "GET"})
		if ok and r and r.Body then return r.Body end
	end
	local ok, b = pcall(function() return game:HttpGet(url) end)
	return ok and b or nil
end

-- ===============================================================
-- VEXRO CLOUD: every script is counted separately (SCRIPT.id); the menu shows the total
-- Sent data: Roblox user id / names, place, job id, executor name, script id and version.
-- ===============================================================
local API_BASE = "https://vexroscripts.com.tr/api"
local LOCALE_MAX_TEXT, LOCALE_TIMEOUT = 1200, 4
local function localePlaceholders(text)
	local found = {}
	for spec in text:gsub("%%%%", ""):gmatch("%%[^%s]?") do found[#found + 1] = spec end
	return table.concat(found)
end
local function cleanLocaleText(value, english)
	if type(value) ~= "string" or value == "" or #value > LOCALE_MAX_TEXT or not utf8.len(value) then return nil end
	if english:find("%%[ds]") and localePlaceholders(value) ~= localePlaceholders(english) then return nil end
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
function V.sendHeartbeat()
	if not V.placeName then
		local ok, info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId) end)
		V.placeName = (ok and type(info) == "table" and tostring(info.Name or "")) or ""
		if V.placeName == "" then V.placeName = SCRIPT.game end
	end
	local executor = "Unknown"
	if type(identifyexecutor) == "function" then
		local ok, name = pcall(identifyexecutor)
		if ok and name then executor = tostring(name) end
	end
	local data = httpJson("POST", API_BASE .. "/hub/heartbeat", {
		userId = player.UserId, username = player.Name, displayName = player.DisplayName,
		placeId = game.PlaceId, placeName = V.placeName, jobId = tostring(game.JobId),
		executor = executor, script = SCRIPT.id, version = SCRIPT.version,
	})
	V.apiOk = type(data) == "table" and data.ok == true
	if V.apiOk and type(data.serverUsers) == "table" then
		V.hubServerUsers = data.serverUsers
		if type(V.onHubUsers) == "function" then pcall(V.onHubUsers, data.serverUsers) end
	end
end
function V.sendDisconnect()
	pcall(httpJson, "POST", API_BASE .. "/hub/disconnect", {userId = player.UserId, script = SCRIPT.id})
end
function V.fetchActive()
	-- "active" is the total of all Vexro scripts (each Roblox user once)
	local data = httpJson("GET", API_BASE .. "/emote/active-avatars")
	local n = type(data) == "table" and tonumber(data.active)
	if n and n == n and n >= 0 and n < math.huge then V.activeUsers = math.floor(n) end
	local peak = type(data) == "table" and tonumber(data.peakActive)
	if peak and peak == peak and peak >= 0 and peak < math.huge then V.peakUsers = math.max(math.floor(peak), V.activeUsers or 0) end
end
function V.presenceLoop()
	-- the loading screen may already have registered this session
	local nextBeat, nextCount = V.lastBeat and V.lastBeat + 25 or 0, V.lastBeat and V.lastBeat + 30 or 0
	while V.alive do
		local t = os.clock()
		if t >= nextBeat then
			nextBeat = t + 25   -- the server forgets a hub user after 75 s without a heartbeat
			pcall(V.sendHeartbeat)
			nextCount = math.min(nextCount, t)
		end
		if t >= nextCount then
			nextCount = t + 30
			pcall(V.fetchActive)
		end
		task.wait(1)
	end
end

-- ===============================================================
-- CONFIG
-- ===============================================================
local FOLDER = SCRIPT.folder
local hasFS = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
local function ensureFolder()
	if type(isfolder) == "function" and type(makefolder) == "function" then
		if not isfolder(FOLDER) then pcall(makefolder, FOLDER) end
		if not isfolder(FOLDER .. "/locales") then pcall(makefolder, FOLDER .. "/locales") end
	end
end
local function localeCachePath(code) return FOLDER .. "/locales/" .. code .. ".json" end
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
	if clean and hasFS then
		ensureFolder()
		pcall(writefile, localeCachePath(code), body)
	end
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
	if type(code) ~= "string" or code == "EN" then
		V.localeFallback = nil
		return true
	end
	if V.LocaleData[code] then
		V.localeFallback = nil
		return true
	end
	if not V.LocaleFallbacks[code] then
		V.LocaleFallbacks[code] = readCachedLocale(code)
	end
	if not V.LocaleFetching[code] then
		V.LocaleFetching[code] = true
		task.spawn(function()
			local ok, clean = pcall(downloadLocale, code)
			V.LocaleFetching[code] = nil
			if not (ok and clean) or not V.alive then return end
			V.LocaleData[code] = clean
			if V.lang == code and V.localeFallback == code then
				V.localeFallback = nil
				if V.window and V.window.Parent then
					task.defer(function()
						if V.alive and V.lang == code and V.window and V.window.Parent then
							V.rebuildUI()
						end
					end)
				end
			end
		end)
	end
	if V.LocaleFallbacks[code] then
		V.localeFallback = code
		return true
	end
	V.localeFallback = code
	local timeout = tonumber(waitSec) or 0
	if timeout > 0 then
		local deadline = os.clock() + math.min(timeout, LOCALE_TIMEOUT)
		while V.LocaleFetching[code] and os.clock() < deadline and V.alive do
			task.wait(0.05)
		end
		if V.LocaleData[code] then
			V.localeFallback = nil
			return true
		end
	end
	return false
end
function V.openExitSurvey()
	if V.exitSurveyRunning then return end
	local loader = loadstring or load
	if type(loader) ~= "function" then return end
	V.exitSurveyRunning = true
	local lang, ver, th = V.lang, SCRIPT.version, V.theme
	task.spawn(function()
		pcall(function()
			local body = httpGet(API_BASE .. "/bh-exit-survey/client")
			if type(body) ~= "string" or body == "" then return end
			local chunk = loader(body)
			if type(chunk) ~= "function" then return end
			local run = chunk()
			if type(run) == "function" then
				run({mode = "exit", script = SCRIPT.id, language = lang, version = ver, theme = th})
			end
		end)
		V.exitSurveyRunning = false
	end)
end
function V.configList()
	local out = {}
	if hasFS and type(listfiles) == "function" and type(isfolder) == "function" and isfolder(FOLDER) then
		local ok, files = pcall(listfiles, FOLDER)
		if ok then
			for _, f in ipairs(files) do
				local n = tostring(f):match("([^/\\]+)%.json$")
				if n then out[#out + 1] = n end
			end
		end
	end
	table.sort(out)
	return out
end
function V.saveConfig(name)
	if not hasFS then V.notify("Could not save config", "Your executor does not support the file system") return false end
	name = (name and name ~= "" and name or V.cfgName):gsub("[^%w%-_ ]", "")
	if name == "" then name = "default" end
	ensureFolder()
	local ok, err = pcall(function() writefile(FOLDER .. "/" .. name .. ".json", HttpService:JSONEncode(V.Flags)) end)
	if ok then V.cfgName = name else V.notify("Could not save config", tostring(err):sub(1, 80)) end
	return ok
end
function V.loadConfig(name)
	if not hasFS then V.notify("Could not load config", "Your executor does not support the file system") return false end
	local path = FOLDER .. "/" .. tostring(name) .. ".json"
	if not isfile(path) then V.notify("Config not found", tostring(name)) return false end
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
	if not ok or type(data) ~= "table" then V.notify("Config is corrupted", tostring(name)) return false end
	V.loading = true
	for key, setter in pairs(V.Setters) do
		if data[key] ~= nil and key ~= "autoSave" and key ~= "autoLoadCfg" then pcall(setter, data[key]) end
	end
	if data.autoSave ~= nil and V.Setters.autoSave then pcall(V.Setters.autoSave, data.autoSave) end
	V.loading = false
	V.cfgName = name
	return true
end
function V.deleteConfig(name)
	local path = FOLDER .. "/" .. tostring(name) .. ".json"
	if hasFS and type(delfile) == "function" and isfile(path) then
		pcall(delfile, path)
		return true
	end
	return false
end
function V.setAutoLoad(name)
	if not hasFS then return end
	ensureFolder()
	if name then pcall(writefile, FOLDER .. "/autoload.txt", name)
	elseif type(delfile) == "function" and isfile(FOLDER .. "/autoload.txt") then pcall(delfile, FOLDER .. "/autoload.txt") end
end
function V.getAutoLoad()
	if hasFS and isfile(FOLDER .. "/autoload.txt") then
		local ok, n = pcall(readfile, FOLDER .. "/autoload.txt")
		if ok and n and n ~= "" then return (n:gsub("%s+$", "")) end
	end
	return nil
end
-- Language and theme are stored apart from the feature configs (they belong to the player)
-- Returns true only when BOTH were saved before, otherwise the pickers are shown.
function V.loadSettings()
	if not hasFS then return false end
	local path = FOLDER .. "/settings.json"
	if not isfile(path) then return false end
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
	if not ok or type(data) ~= "table" then return false end
	local hasLang = table.find(V.LANG_CODES, data.language) ~= nil
	local hasTheme = V.Themes[data.theme] ~= nil
	if hasLang then
		V.lang = data.language
		if V.lang ~= "EN" then V.LocaleFallbacks[V.lang] = readCachedLocale(V.lang) end
	end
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
	pcall(writefile, FOLDER .. "/settings.json", HttpService:JSONEncode({language = V.lang, theme = V.theme, scale = V.uiScale or 1, panel = V.showPanel ~= false, name = V.userName or "", menuKey = V.menuKey}))
end
function V.changed()
	if V.loading or not V.Flags.autoSave then return end
	V.saveVersion = (V.saveVersion or 0) + 1
	local v = V.saveVersion
	task.delay(1, function() if V.alive and V.saveVersion == v then V.saveConfig(V.cfgName) end end)
end

-- ===============================================================
-- ICONS (Fluent UI System Icons, converted to white PNGs and hosted on vexroscripts.com.tr)
-- Downloaded once, cached in the executor workspace and shown through getcustomasset.
-- If the site is unreachable or the executor lacks the file APIs, the UI simply shows no icons.
-- ===============================================================
local ICON_BASE = "https://vexroscripts.com.tr/assets/animal-throw/icons/"
local ICON_VERSION = 5   -- bump this when the hosted PNGs change so the cache is refreshed
local ICON_NAMES = {
	"autofarm", "throwing", "training", "index", "shop", "animals", "rewards", "teleports",
	"movement", "qol", "stats", "settings", "minimize", "close", "info", "search", "people", "play", "stop", "chat", "open", "check",
}
V.iconAssets, V.iconWaiters = {}, {}

-- Creates an ImageLabel that fills itself in as soon as the icon is available (tintable via ImageColor3)
function V.icon(parent, name, size, color, onLoad)
	local img = make("ImageLabel", {
		Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size),
		ImageColor3 = color or T.dim, ScaleType = Enum.ScaleType.Fit, Image = "",
	}, parent)
	local function apply(asset)
		if img.Parent then
			img.Image = asset
			if onLoad then pcall(onLoad, img) end
		end
	end
	if name:match("^%d+$") then
		img.Image = "rbxassetid://" .. name
		task.spawn(function()   -- a decal id has to be resolved to its texture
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
				for attempt = 1, 2 do
					local body = httpGet(ICON_BASE .. name .. ".png?v=" .. ICON_VERSION)
					if type(body) == "string" and body:sub(2, 4) == "PNG" then pcall(writefile, path, body) break end
					task.wait(2)
				end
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
-- UI: WINDOW (Vexro Emote V6 layout)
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
	l.Name = "Section"
	l.Font = Enum.Font.GothamBold
	l.Size = UDim2.new(1, 0, 0, 34); l.TextYAlignment = Enum.TextYAlignment.Bottom
	make("UIPadding", {PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6)}, l)
	l.LayoutOrder = self.order; self.order = self.order + 1
	return l
end
-- Puts an icon tile in front of a row title (as on the Vexro Emote settings page).
function V.rowIcon(row, name)
	local title = row:FindFirstChildOfClass("TextLabel")
	local holder = make("Frame", {Name = "IconHolder", Position = UDim2.new(0, 14, 0.5, -16), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = T.raised, BorderSizePixel = 0}, row)
	round(holder, 9); stroke(holder, T.stroke, 0.45)
	local icon = V.icon(holder, name, 18, T.text)
	icon.Position = UDim2.fromOffset(7, 7)
	if title then
		title.Position = UDim2.fromOffset(58, title.Position.Y.Offset)
		title.Size = UDim2.new(title.Size.X.Scale, title.Size.X.Offset - 44, 0, title.Size.Y.Offset)
	end
	return row
end
-- On/off switch: the knob slides and the track takes the accent colour when on.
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
		local goal = {Position = UDim2.fromOffset(on and 23 or 3, 3), BackgroundColor3 = on and T.onAccent or T.dim}
		tween(knob, goal)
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
-- The same key can appear on several tabs ("mirror"): the first control created decides the default and the callback,
-- the others only share the display and are repainted together on every change.
V.Callbacks = {}
V.Paints = {}
function V.addPaint(key, fn)
	V.Paints[key] = V.Paints[key] or {}
	table.insert(V.Paints[key], fn)
end
function V.syncPaint(key)
	for _, fn in ipairs(V.Paints[key] or {}) do pcall(fn) end
end

function Page:Toggle(key, text, default, cb)
	local first = V.Defaults[key] == nil
	if first then
		V.Defaults[key] = default and true or false
		if V.Flags[key] == nil then V.Flags[key] = V.Defaults[key] end   -- keep the value when the UI is rebuilt
		V.Callbacks[key] = cb
	end
	local row = self:row(54)
	row:SetAttribute("FlagKey", key)   -- the Home page pins the first few switches
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 15); t.Size = UDim2.new(1, -120, 0, 24)
	local paintSwitch
	local function paint() paintSwitch(V.Flags[key] == true) end
	local function set(v, silent)
		V.Flags[key] = v and true or false
		V.syncPaint(key)
		if not silent then
			local fn = V.Callbacks[key]
			if fn then task.spawn(fn, V.Flags[key]) end
			V.changed()
		end
	end
	local _
	_, paintSwitch = switch(row, function() set(not V.Flags[key]) end)
	if first then
		V.Setters[key] = function(v) set(v) end
		V.SilentSetters = V.SilentSetters or {}
		V.SilentSetters[key] = function(v) set(v, true); V.changed() end
	end
	V.addPaint(key, paint)
	paint()
	return row
end

-- A second switch for a flag that already has a row (the Home page).
function V.pinSwitch(parent, key)
	local knob, paint = switch(parent, function()
		local setter = V.Setters[key]
		if setter then setter(V.Flags[key] ~= true) end
	end)
	local function repaint() paint(V.Flags[key] == true) end
	V.addPaint(key, repaint); repaint()
	return knob
end

function Page:Slider(key, text, min, max, default, step, suffix, cb)
	step = step or 1
	local first = V.Defaults[key] == nil
	if first then
		V.Defaults[key] = default
		if V.Flags[key] == nil then V.Flags[key] = default end
		V.Callbacks[key] = cb
	end
	local row = self:row(66)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 8); t.Size = UDim2.new(1, -150, 0, 24)
	local val = label(row, "", 13, true); val.AnchorPoint = Vector2.new(1, 0); val.Position = UDim2.new(1, -14, 0, 8)
	val.Size = UDim2.fromOffset(120, 24); val.TextXAlignment = Enum.TextXAlignment.Right
	local bar = make("Frame", {Position = UDim2.new(0, 14, 0, 44), Size = UDim2.new(1, -28, 0, 6), BackgroundColor3 = T.raised, BorderSizePixel = 0}, row)
	round(bar, 3)
	local fill = make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = T.accent, BorderSizePixel = 0}, bar); round(fill, 3)
	local knob = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = T.accent, BorderSizePixel = 0, ZIndex = 3}, bar)
	round(knob, 7)
	local hit = make("TextButton", {Text = "", BackgroundTransparency = 1, Position = UDim2.new(0, 14, 0, 31), Size = UDim2.new(1, -28, 0, 32), ZIndex = 4}, row)
	local function paint()
		local v = tonumber(V.Flags[key]) or default
		local a = (v - min) / math.max(max - min, 1e-9)
		fill.Size = UDim2.fromScale(a, 1)
		knob.Position = UDim2.new(a, 0, 0.5, 0)
		val.Text = (step < 1 and string.format("%.1f", v) or tostring(v)) .. LS(suffix)
	end
	local function set(v, silent)
		v = tonumber(v) or default
		v = math.clamp(math.floor((v - min) / step + 0.5) * step + min, min, max)
		V.Flags[key] = v
		V.syncPaint(key)
		if not silent then
			local fn = V.Callbacks[key]
			if fn then task.spawn(fn, v) end
			V.changed()
		end
	end
	local dragging
	local function fromX(x)
		local a = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		set(min + a * (max - min))
	end
	hit.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging = i; fromX(i.Position.X)
		end
	end)
	uiTrack(UIS.InputChanged:Connect(function(i)
		if dragging and (i == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement)) then fromX(i.Position.X) end
	end))
	uiTrack(UIS.InputEnded:Connect(function(i) if i == dragging then dragging = nil end end))
	if first then
		V.Setters[key] = function(v) set(v) end
		V.SilentSetters = V.SilentSetters or {}
		V.SilentSetters[key] = function(v) set(v, true) end
	end
	V.addPaint(key, paint)
	paint()
	return row
end

function Page:Dropdown(key, text, options, default, cb)
	-- options: { {v=, label=}, ... }
	local first = V.Defaults[key] == nil
	if first then
		V.Defaults[key] = default
		if V.Flags[key] == nil then V.Flags[key] = default end
		V.Callbacks[key] = cb
	end
	local row = self:row(54)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 15); t.Size = UDim2.new(1, -240, 0, 24)
	local function labelOf(v)
		for _, o in ipairs(options) do if o.v == v then return o.label end end
		return tostring(v)
	end
	local b
	local function paint() b.Text = L(labelOf(V.Flags[key])) end
	local function set(v, silent)
		V.Flags[key] = v
		V.syncPaint(key)
		if not silent then
			local fn = V.Callbacks[key]
			if fn then task.spawn(fn, v) end
			V.changed()
		end
	end
	b = button(row, labelOf(default), function()
		V.modal(text, function(list, close)
			for _, o in ipairs(options) do
				local ob = button(list, o.label, function() set(o.v); close() end, 354)
				ob.Size = UDim2.new(1, -8, 0, 36)
				if V.Flags[key] == o.v then ob.BackgroundColor3 = T.accent; ob.TextColor3 = T.onAccent end
			end
		end, 390, 460)
	end, 200)
	b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, -12, 0.5, 0)
	if first then
		V.Setters[key] = function(v) set(v) end
		V.SilentSetters = V.SilentSetters or {}
		V.SilentSetters[key] = function(v) set(v, true) end
	end
	V.addPaint(key, paint)
	paint()
	return row
end

function Page:Multi(key, text, options, defaults)
	local first = V.Defaults[key] == nil
	local function sanitize(tbl)
		local clean = {}
		for _, o in ipairs(options) do if type(tbl) == "table" and tbl[o] then clean[o] = true end end
		return clean
	end
	if first then
		V.Defaults[key] = defaults
		V.Flags[key] = sanitize(V.Flags[key] ~= nil and V.Flags[key] or defaults)
	end
	local row = self:row(54)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 15); t.Size = UDim2.new(1, -200, 0, 24)
	local b
	local function paint()
		local n = 0
		for _, o in ipairs(options) do if V.Flags[key][o] then n = n + 1 end end
		b.Text = LF("%d / %d selected", n, #options)
	end
	local function set(tbl, silent)
		V.Flags[key] = sanitize(tbl)
		V.syncPaint(key)
		if not silent then V.changed() end
	end
	b = button(row, "", function()
		V.modal(text, function(list, close)
			for _, o in ipairs(options) do
				local r = make("Frame", {BackgroundColor3 = T.panel, BorderSizePixel = 0, Size = UDim2.new(1, -8, 0, 40)}, list)
				round(r, 8); stroke(r)
				local l = label(r, o, 14); l.Position = UDim2.fromOffset(12, 8); l.Size = UDim2.new(1, -110, 0, 24)
				local paintSwitch
				local function paintOpt() paintSwitch(V.Flags[key][o] == true) end
				local _
				_, paintSwitch = switch(r, function()
					local nt = table.clone(V.Flags[key]); nt[o] = (not nt[o]) or nil
					set(nt); paintOpt()
				end)
				paintOpt()
			end
		end, 390, 480)
	end, 160)
	b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, -12, 0.5, 0)
	if first then V.Setters[key] = function(v) set(v) end end
	V.addPaint(key, paint)
	paint()
	return row
end
function Page:Button(text, btnText, cb, width)
	local row = self:row(54)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 15); t.Size = UDim2.new(1, -(width or 140) - 40, 0, 24)
	local b = button(row, btnText, cb, width or 130)
	b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, -12, 0.5, 0)
	return row, b
end
function Page:Stat(text, getter)
	local row = self:row(54)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 15); t.Size = UDim2.new(0.5, -14, 0, 24)
	local v = label(row, "-", 14); v.AnchorPoint = Vector2.new(1, 0); v.Position = UDim2.new(1, -14, 0, 15)
	v.Size = UDim2.new(0.5, -14, 0, 24); v.TextXAlignment = Enum.TextXAlignment.Right; v.Font = Enum.Font.GothamMedium
	V.Tickers[#V.Tickers + 1] = function()
		local ok, s = pcall(getter)
		v.Text = L(ok and tostring(s) or "-")
	end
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
	round(box, 8)
	make("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, box)
	return box
end
function Page:Keybind(key, text, default)
	local row = self:row(54)
	local t = label(row, text, 14); t.Position = UDim2.fromOffset(14, 15); t.Size = UDim2.new(1, -200, 0, 24)
	local b
	local function set(v, silent)
		V.Flags[key] = v
		b.Text = tostring(v)
		if not silent then
			if key == "toggleKey" then V.menuKey = v; V.saveSettings() end
			V.changed()
		end
	end
	b = button(row, raw(default), function()
		b.Text = L("Press a key...")
		V.capturing = true
		local conn
		conn = UIS.InputBegan:Connect(function(i, gp)
			if i.UserInputType == Enum.UserInputType.Keyboard then
				conn:Disconnect()
				V.capturing = false
				if i.KeyCode == Enum.KeyCode.Escape then b.Text = tostring(V.Flags[key]) else set(i.KeyCode.Name) end
			end
		end)
	end, 150)
	b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, -12, 0.5, 0)
	V.KeyFlags[key] = true
	V.Defaults[key] = default
	V.Setters[key] = function(v) if Enum.KeyCode[tostring(v)] then set(v) end end
	set(V.Flags[key] ~= nil and V.Flags[key] or default, true)   -- keep the chosen key when the UI is rebuilt
	return row
end

function V.selectTab(id)
	V.state.tab = id
	for tid, page in pairs(V.pages) do page.frame.Visible = (tid == id) end
	if V.search then V.search.Text = "" end
	if V.applySearch then V.applySearch("") end
	local u = V.parts
	if u and u.heading then
		local titleText, subText = id, ""
		for _, t in ipairs(V.Tabs) do
			if t[1] == id then titleText, subText = t[2] or id, t[3] or ""; break end
		end
		local showHead = id ~= "overview"
		u.heading.Visible = showHead; u.subHeading.Visible = showHead
		u.heading.Text = L(titleText); u.subHeading.Text = L(subText)
	end
	V.applyLayout()
	for tid, b in pairs(V.tabButtons) do
		local sel = tid == id
		b.TextColor3 = sel and T.text or T.dim
		local caption = b:FindFirstChild("Caption")
		if caption then caption.TextColor3 = b.TextColor3 end
		local tabIcon = b:FindFirstChild("Icon")
		if tabIcon then tween(tabIcon, {ImageColor3 = sel and T.text or T.dim}, 0.16) end
	end
	V.moveNav(false)
end

-- the soft pill behind the selected tab and the short bar at its left edge
function V.moveNav(instant)
	local u, b = V.parts, V.tabButtons[V.state.tab]
	if not (u and b and u.navSelection.Parent) then return end
	local moved = u.navSelection.Parent ~= b.Parent   -- settings sits outside the scrolling list
	if moved then u.navSelection.Parent = b.Parent; u.navMarker.Parent = b.Parent end
	local height = b.Size.Y.Offset
	local marker = {
		Position = UDim2.new(b.Position.X.Scale, b.Position.X.Offset - 7, b.Position.Y.Scale, b.Position.Y.Offset + 14),
		Size = UDim2.fromOffset(3, math.max(8, height - 28)),
	}
	local pill = {Position = b.Position, Size = b.Size}
	if instant or moved then
		for k, v in pairs(pill) do u.navSelection[k] = v end
		for k, v in pairs(marker) do u.navMarker[k] = v end
	else
		tween(u.navSelection, pill, 0.2); tween(u.navMarker, marker, 0.2)
	end
end

-- ===============================================================
-- LAYOUT: desktop window, or a small draggable panel on phones (same as Vexro Emote)
-- ===============================================================
local COMPACT = {below = 0.7, width = 680, height = 436, scale = 0.75, top = 52, rail = 68}
local DESKTOP = {width = 880, height = 640, side = 280, gap = 16, top = 72, rail = 96}
V.COMPACT, V.DESKTOP = COMPACT, DESKTOP
V.SIZES = {{0.5, "50%"}, {0.7, "70%"}, {0.85, "85%"}, {1, "100%"}, {1.15, "115%"}}

local function sideWidth() return V.showPanel ~= false and (DESKTOP.gap + DESKTOP.side) or 0 end
-- compact when the desktop layout (menu + side panel) would be scaled below 70 percent
function V.isCompact(viewport)
	return math.min((viewport.X - 24) / (DESKTOP.width + sideWidth()), (viewport.Y - 56) / DESKTOP.height) < COMPACT.below
end

-- Left rail: logo, destinations (icon above name), live users and settings at the bottom.
-- Top strip: the window controls on the right.
function V.layoutTopBar()
	local u, c = V.parts, V.compact
	if not u then return end
	local height = c and COMPACT.top or DESKTOP.top
	local rail = c and COMPACT.rail or DESKTOP.rail
	local windowHeight = c and COMPACT.height or DESKTOP.height
	local y = (height - 36) // 2
	u.topbar.Position = UDim2.fromOffset(rail, 0)
	u.topbar.Size = UDim2.new(1, -rail, 0, height)
	u.rail.Size = UDim2.new(0, rail, 1, 0)
	u.logo.Position = UDim2.fromOffset((rail - 34) // 2, c and 10 or 18)
	local item, gap = c and 46 or 62, c and 3 or 5
	local listTop = c and 50 or 70
	local bottom = item + (c and 6 or 10)
	u.tabList.Position = UDim2.fromOffset(0, listTop)
	u.tabList.Size = UDim2.new(1, 0, 0, windowHeight - listTop - bottom - (c and 4 or 46))
	local at = 0
	local function place(b, position)
		b.Position = position; b.Size = UDim2.fromOffset(rail - 14, item)
		b.TextTransparency = 1
		b.Icon.Position = UDim2.new(0.5, -10, 0, c and 6 or 11)
		b.Caption.Position = UDim2.new(0, 3, 1, c and -18 or -23)
	end
	for _, t in ipairs(V.Tabs) do
		if t[1] ~= "settings" then
			place(V.tabButtons[t[1]], UDim2.fromOffset(7, at))
			at += item + gap
		end
	end
	u.tabList.CanvasSize = UDim2.fromOffset(0, at)
	place(V.tabButtons.settings, UDim2.fromOffset(7, windowHeight - bottom))
	u.close.Position = UDim2.new(1, c and -46 or -52, 0, y)
	u.hide.Position = UDim2.new(1, c and -86 or -94, 0, y)
	u.size.Position = UDim2.new(1, c and -126 or -136, 0, y)
	u.eye.Position = UDim2.new(1, -178, 0, y)
	u.eye.Visible = not c   -- a phone has no room for the side panel
	u.usage.Position = UDim2.fromOffset((rail - 72) // 2, windowHeight - bottom - 40)
	u.usage.Visible = not c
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
	u.row.Position = UDim2.fromOffset(left, c and 56 or 76)
	u.row.Size = UDim2.new(1, wide, 0, 40)
	local action = c and 44 or 134
	V.search.Size = UDim2.new(1, -(action + 12), 0, 40)
	u.mainButton.Size = UDim2.fromOffset(action, 40)
	u.mainButton.TextTransparency = c and 1 or 0
	u.mainPadding.PaddingLeft = UDim.new(0, c and 0 or 22)
	u.mainIcon.Position = c and UDim2.new(0.5, -8, 0.5, -8) or UDim2.new(0, -20, 0.5, -8)
	local top = (home or isSettings) and (c and 52 or 76) or (c and 104 or 126)
	u.surface.Position = UDim2.fromOffset(left, top)
	u.surface.Size = UDim2.new(1, wide, 1, -(top + 74))
	u.dock.Position = UDim2.new(0, rail, 1, -64)
	u.dock.Size = UDim2.new(1, -rail, 0, 64)
	V.refreshBackground()
	V.UpdateTouchPads()
end

function V.updateScale()
	local cam = workspace.CurrentCamera
	if not (cam and V.scale and V.window) then return end
	local viewport = cam.ViewportSize
	local compact = V.isCompact(viewport)
	if compact ~= V.compact then
		V.compact = compact
		V.compactEntered = compact
		if not compact then V.userMoved = false end   -- back on a large screen the window starts centred
		V.applyLayout()
	end
	V.panelsEnabled = not compact and V.showPanel ~= false and viewport.X >= 1100   -- the side panel needs a wide viewport
	if V.open then V.open.Visible = not (compact and V.visible) end
	local wanted = math.clamp(tonumber(V.uiScale) or 1, 0.45, 1.15)
	if compact then
		-- stay below Roblox's own top bar, which is taller on phones
		local ok, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
		local top = ok and inset and inset.Y or 36
		local fit = math.clamp(math.min((viewport.X - 16) / COMPACT.width, (viewport.Y - top - 12) / COMPACT.height, COMPACT.scale * wanted), 0.4, 1)
		V.scale.Scale = fit * V.zoom.Value
		if V.compactEntered then
			V.compactEntered = false
			V.window.Position = UDim2.fromOffset(viewport.X / 2, top + (viewport.Y - top) / 2)
		end
		-- it stays where the player dragged it, but always fully on screen
		local halfW, halfH = COMPACT.width * fit / 2, COMPACT.height * fit / 2
		local p = V.window.Position
		local x = math.clamp(p.X.Scale * viewport.X + p.X.Offset, 8 + halfW, math.max(8 + halfW, viewport.X - 8 - halfW))
		local y = math.clamp(p.Y.Scale * viewport.Y + p.Y.Offset, top + 4 + halfH, math.max(top + 4 + halfH, viewport.Y - 4 - halfH))
		V.window.Position = UDim2.fromOffset(x, y)
		V.UpdateTouchPads()
		if V.ClampOpenMenu then V.ClampOpenMenu() end
		return
	end
	local side = V.panelsEnabled and sideWidth() or 0
	local fit = math.clamp(math.min((viewport.X - 24) / (DESKTOP.width + side), (viewport.Y - 56) / DESKTOP.height, wanted), 0.2, 1.15)
	V.scale.Scale = fit * V.zoom.Value
	-- keep the window + side panel centred as one group until the user drags the window
	if not V.userMoved then
		V.window.Position = UDim2.new(0.5, -math.floor(side / 2 * fit), 0.5, 0)
	end
	V.UpdateTouchPads()
	if V.ClampOpenMenu then V.ClampOpenMenu() end
end

function V.setInterfaceScale(value)
	V.uiScale = value
	V.saveSettings()
	V.updateScale()
end

-- A segmented control: one choice out of a few, the chosen one filled with the accent colour.
function V.segmented(parent, options, selected, onPick, width)
	local box = make("Frame", {Name = "Segmented", BackgroundColor3 = T.input, BorderSizePixel = 0, Size = UDim2.fromOffset(width, 34)}, parent)
	round(box, 10); stroke(box)
	local w = (width - 6) / #options
	local items = {}
	local function paint(value)
		for v, b in pairs(items) do
			b.BackgroundTransparency = v == value and 0 or 1
			b.TextColor3 = v == value and T.onAccent or T.dim
		end
	end
	for i, option in ipairs(options) do
		local b = make("TextButton", {
			Name = "Option_" .. i, Text = raw(option[2]), AutoButtonColor = false, Font = Enum.Font.GothamMedium, TextSize = 12,
			BackgroundColor3 = T.accent, BorderSizePixel = 0, Position = UDim2.fromOffset(3 + (i - 1) * w, 3), Size = UDim2.fromOffset(w, 28),
		}, box)
		round(b, 8)
		items[option[1]] = b
		local function pick() paint(option[1]); onPick(option[1]) end
		b.Activated:Connect(pick)
		V.TouchPad(b, pick, 1, 7)
	end
	paint(selected)
	return box, paint
end

-- Small panel under the "Aa" button with the interface sizes. A click outside closes it.
function V.sizePopover(anchor)
	if V.popover and V.popover.Parent then V.popover:Destroy(); V.popover = nil; return end
	local shade = make("TextButton", {Name = "SizePopover", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 40}, V.gui)
	V.popover = shade
	shade.Activated:Connect(function() shade:Destroy() end)
	local panel = make("Frame", {Name = "Panel", BackgroundColor3 = T.overlay, BorderSizePixel = 0, Size = UDim2.fromOffset(278, 96), AnchorPoint = Vector2.new(1, 0), Active = true}, shade)
	round(panel, 14); stroke(panel, T.modalStroke)
	local popScale = math.max(V.scale.Scale, 0.7)
	make("UIScale", {Scale = popScale}, panel)
	local ok, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
	local topInset = ok and inset and inset.Y or 0
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
	local pos, size = anchor.AbsolutePosition, anchor.AbsoluteSize
	local px = math.clamp(pos.X + size.X, 278 * popScale + 8, math.max(278 * popScale + 8, vp.X - 8))
	local py = math.clamp(pos.Y + size.Y + 8 + topInset, topInset + 8, math.max(topInset + 8, vp.Y - 96 * popScale - 8))
	panel.Position = UDim2.fromOffset(px, py)
	local title = label(panel, "Interface size", 13); title.Font = Enum.Font.GothamBold; title.Position = UDim2.fromOffset(16, 12); title.Size = UDim2.new(1, -32, 0, 22)
	local box = V.segmented(panel, V.SIZES, V.uiScale or 1, function(v)
		V.setInterfaceScale(v)
		if V.sizePaint then V.sizePaint(v) end
		shade:Destroy()
	end, 246)
	box.Position = UDim2.fromOffset(16, 46)
	for _, o in ipairs(shade:GetDescendants()) do if o:IsA("GuiObject") then o.ZIndex = (o.Name == "TouchPad") and 47 or 41 end end
end

function V.RecoverWindow()
	local cam = workspace.CurrentCamera
	if not (cam and V.window and V.scale) then return end
	local vp, sz, pos = cam.ViewportSize, V.window.Size, V.window.Position
	local halfW, halfH = sz.X.Offset * V.scale.Scale / 2, sz.Y.Offset * V.scale.Scale / 2
	local x = pos.X.Scale * vp.X + pos.X.Offset
	local top = pos.Y.Scale * vp.Y + pos.Y.Offset - halfH
	if x + halfW < 60 or x - halfW > vp.X - 60 or top < -10 or top > vp.Y - 40 then
		V.window.Position = UDim2.fromOffset(vp.X / 2, vp.Y / 2)
		V.updateScale()
	end
end

function V.setVisible(visible)
	V.visible = visible
	V.visVersion = (V.visVersion or 0) + 1
	local ver = V.visVersion
	V.window.Visible = true
	if visible then V.RecoverWindow() end
	V.updateScale()
	tween(V.zoom, {Value = visible and 1 or 0.96}, visible and 0.25 or 0.16)
	if not visible then
		task.delay(0.18, function() if V.visVersion == ver and V.window then V.window.Visible = false end end)
	end
end

-- ===============================================================
-- MOUSE: Right Shift opens the menu; in first person (or with a locked mouse) the cursor is freed
-- ===============================================================
do
	local STEP, ACTION = KEY .. "Mouse", KEY .. "MenuKey"
	local free = {active = false}

	function V.isFirstPerson()
		if player.CameraMode == Enum.CameraMode.LockFirstPerson then return true end
		local camera = workspace.CurrentCamera
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		if not camera or not head then return false end
		local near = (camera.CFrame.Position - head.Position).Magnitude
		if near <= 1.5 then return true end
		if near > 3 then return false end
		-- a camera a little off the head also needs a hidden head or a fully zoomed in view
		return (head.LocalTransparencyModifier or 0) >= 0.9 or (camera.CFrame.Position - camera.Focus.Position).Magnitude <= 1
	end

	-- Right Shift stays with the script when one of its own key binds uses it
	function V.rightShiftOpensMenu()
		for key in pairs(V.KeyFlags) do
			if key ~= "toggleKey" and V.Flags[key] == "RightShift" then return false end
		end
		return true
	end

	-- a visible "Modal" button stops the camera from using the mouse, even if a game locks it again
	local function modalButton()
		local b = free.button
		if not (b and b.Parent == V.gui) then
			if b then b:Destroy() end
			b = make("TextButton", {
				Name = "MouseRelease", Modal = true, Visible = false, Size = UDim2.fromOffset(0, 0),
				BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false,
			}, V.gui)
			free.button = b
		end
		return b
	end

	function V.restoreMouse()
		if free.button then free.button.Visible = false end
		if not free.active then return end
		free.active = false
		UIS.MouseIconEnabled = free.icon
		-- cameras that lock every frame take it back by themselves; only a one-time lock is put back
		if free.lock and not free.reasserted and V.isFirstPerson() == free.lockFirst then
			UIS.MouseBehavior = Enum.MouseBehavior.LockCenter
		end
	end

	local function apply(rendering)
		local open = V.alive and V.gui and (V.onboarding or (V.visible and V.window))
		if not (open and UIS.MouseEnabled) then V.restoreMouse() return end
		local locked = UIS.MouseBehavior == Enum.MouseBehavior.LockCenter
		local first = V.isFirstPerson()
		if locked or first then
			if not free.active then
				free.active, free.icon = true, UIS.MouseIconEnabled
				free.lock, free.reasserted = false, false
			end
			if locked then
				if free.lock then free.reasserted = true else free.lock, free.lockFirst = true, first end
			end
			free.needed = true
			UIS.MouseBehavior = Enum.MouseBehavior.Default
			UIS.MouseIconEnabled = true
		end
		if rendering then
			modalButton().Visible = free.needed == true
			free.needed = false
		end
	end

	function V.bindMouse()
		pcall(function() RunService:UnbindFromRenderStep(STEP) end)
		pcall(function() RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value + 10, function() apply(true) end) end)
		track(RunService.Heartbeat:Connect(function() apply(false) end))
		-- Right Shift is also a Roblox shift lock key: keep the menu key from toggling shift lock
		pcall(function()
			game:GetService("ContextActionService"):BindActionAtPriority(ACTION, function()
				return (V.started and V.rightShiftOpensMenu()) and Enum.ContextActionResult.Sink or Enum.ContextActionResult.Pass
			end, false, 3000, Enum.KeyCode.RightShift)
		end)
	end

	function V.cleanupMouse()
		pcall(function() RunService:UnbindFromRenderStep(STEP) end)
		pcall(function() game:GetService("ContextActionService"):UnbindAction(ACTION) end)
		V.restoreMouse()
	end
end

local function newGui()
	local gui = make("ScreenGui", {Name = KEY, ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, guiParent())
	pcall(function() if type(protect_gui) == "function" then protect_gui(gui) elseif syn and syn.protect_gui then syn.protect_gui(gui) end end)
	return gui
end

-- A photo behind the menu, one per theme (CC0 pictures from the Vexro site, kept on the device). Home shows it; the
-- other pages get a soft wash of the theme colour. It simply stays away if the download or the file APIs fail.
local photos, photoBusy, photoFailed = {}, {}, {}
local function loadPhoto(theme)
	if photos[theme] or photoFailed[theme] then return photos[theme] end
	local getAsset = getcustomasset or getsynasset
	if not (writefile and readfile and isfile and getAsset) then return nil end
	local file = "Vexro_Background_" .. theme:lower() .. "_v2.jpg"
	local function isJpeg(body) return type(body) == "string" and body:sub(1, 3) == "\255\216\255" end
	local ok, asset = pcall(function()
		if not (isfile(file) and isJpeg(readfile(file))) then
			local body = httpGet("https://vexroscripts.com.tr/api/assets/emote-bg/" .. theme:lower() .. ".jpg")
			if not isJpeg(body) then return nil end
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
	local shown = home and u.photo.Image ~= ""
	local left = (V.compact and COMPACT.rail or DESKTOP.rail) - 18   -- the rail covers the picture's left corners
	u.photo.Position = UDim2.fromOffset(left, 0); u.photo.Size = UDim2.new(1, -left, 1, 0); u.photo.Visible = shown
	u.wash.Position = u.photo.Position; u.wash.Size = u.photo.Size; u.wash.Visible = not home
end

local function buildBackground(window)
	local theme = V.theme
	local photo = make("ImageLabel", {Name = "Background", BackgroundTransparency = 1, BorderSizePixel = 0, Image = "",
		ScaleType = Enum.ScaleType.Crop, ImageTransparency = theme == "DarkGlass" and 0.35 or 0, ZIndex = 0}, window)
	round(photo, 18)
	local shade = make("Frame", {Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = T.bg, BorderSizePixel = 0}, photo)
	round(shade, 18)
	make("UIGradient", {Rotation = 90, Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.82), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 0.18)})}, shade)
	local wash = make("Frame", {Name = "Wash", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 0,
		BackgroundTransparency = theme == "DarkGlass" and 0.2 or 0}, window)
	round(wash, 18)
	local neutral = T.accent == Color3.new(1, 1, 1)   -- the black themes stay black, without a colour cast
	local tint = V.glowColor()
	local strength = theme == "Light" and 0.12 or 0.26
	make("UIGradient", {Rotation = 40, Color = ColorSequence.new({ColorSequenceKeypoint.new(0, T.bg:Lerp(tint, strength)),
		ColorSequenceKeypoint.new(0.55, T.bg), ColorSequenceKeypoint.new(1, T.bg:Lerp(tint, strength * 0.6))})}, wash)
	local function apply(asset)
		if asset and photo.Parent then photo.Image = asset; V.refreshBackground() end
	end
	if photos[theme] then task.defer(apply, photos[theme])
	elseif not photoBusy[theme] then
		photoBusy[theme] = true
		task.spawn(function()
			local asset = loadPhoto(theme)
			photoBusy[theme] = nil
			if not (V.alive and asset and V.theme == theme) then return end
			-- the menu may have been rebuilt while the picture was on its way; a cached one can arrive before V.parts exists
			local target = V.parts and V.parts.photo or photo
			if target.Parent then target.Image = asset; V.refreshBackground() end
		end)
	end
	return photo, wash
end

function V.buildUI()
	if not V.pages.overview and V.Tabs[1][1] ~= "overview" then table.insert(V.Tabs, 1, {"overview", "Home", "", icon = "home"}) end
	V.gui = newGui()
	local window = make("Frame", {
		ClipsDescendants = true, Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(880, 640), BackgroundColor3 = T.bg, BorderSizePixel = 0,
	}, V.gui)
	round(window, 18); stroke(window)
	V.window = window
	V.ui = nil
	V.compactEntered = true
	V.scale = make("UIScale", {}, window)
	V.zoom = make("NumberValue", {Name = "Zoom", Value = 0.96}, window)
	uiTrack(V.zoom.Changed:Connect(V.updateScale))
	V.updateScale()
	if workspace.CurrentCamera then uiTrack(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(V.updateScale)) end

	local photo, wash = buildBackground(window)

	-- Left rail
	local rail = make("Frame", {Name = "Rail", BackgroundTransparency = 1, BorderSizePixel = 0, ClipsDescendants = true, Size = UDim2.new(0, 96, 1, 0), ZIndex = 2}, window)
	local fill = make("Frame", {Name = "RailFill", Size = UDim2.new(1, 18, 1, 0), BackgroundColor3 = T.dock, BorderSizePixel = 0}, rail)
	round(fill, 18); V.shine(fill, 18, 0.07)
	make("Frame", {Name = "RailRule", Position = UDim2.new(1, -1, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = T.rule, BorderSizePixel = 0, ZIndex = 2}, rail)
	local tabList = make("ScrollingFrame", {Name = "TabList", BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(), ZIndex = 2}, rail)

	local topbar = make("Frame", {Name = "TopBar", Position = UDim2.fromOffset(96, 0), Size = UDim2.new(1, -96, 0, 72), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 2}, window)
	local drag = make("Frame", {Name = "TitleBar", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 72), Active = true}, window)
	local logo = make("Frame", {Name = "BrandLogo", Size = UDim2.fromOffset(34, 34), BackgroundColor3 = T.accent, BorderSizePixel = 0, ZIndex = 2}, rail)
	round(logo, 10)
	-- dark Vexro "V" on the accent square; the text "V" is only the fallback until the icon loads
	local mark = make("TextLabel", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = raw("V"), Font = Enum.Font.GothamBold, TextSize = 18, TextColor3 = T.onAccent}, logo)
	local brandLogo = SCRIPT.openIcon or "open"
	local logoIcon = V.icon(logo, brandLogo, SCRIPT.openIcon and 22 or 24, T.onAccent, function() mark.Visible = false end)
	logoIcon.AnchorPoint = Vector2.new(0.5, 0.5); logoIcon.Position = UDim2.fromScale(0.5, 0.5)

	local heading = label(topbar, "", 20); heading.Name = "PageHeading"; heading.Font = Enum.Font.GothamBold; heading.ZIndex = 3; heading.Visible = false
	local subHeading = label(topbar, "", 12, true); subHeading.Name = "PageSub"; subHeading.ZIndex = 3; subHeading.Visible = false

	local navSelection = make("Frame", {Name = "NavSelection", BackgroundColor3 = T.selection, BorderSizePixel = 0, Size = UDim2.fromOffset(0, 62), ZIndex = 2}, tabList)
	round(navSelection, 14); stroke(navSelection, T.stroke, 0.45)
	local navMarker = make("Frame", {Name = "NavMarker", BackgroundColor3 = T.accent, BorderSizePixel = 0, Size = UDim2.fromOffset(3, 0), ZIndex = 4}, tabList)
	round(navMarker, 2)

	local function topButton(name, onClick)
		local b = button(topbar, "", onClick, 36)
		b.Name = name; b.Size = UDim2.fromOffset(36, 36); b.BackgroundColor3 = T.raised; b.BackgroundTransparency = 0.1; b.ZIndex = 3
		round(b, 18); stroke(b, T.stroke, 0.35)
		V.TouchPad(b, onClick, 6, 6)
		return b
	end
	-- shown under an icon-only tab while the mouse is over it
	local tip = make("TextLabel", {Name = "Tooltip", Text = "", Visible = false, BackgroundColor3 = T.overlay, BorderSizePixel = 0,
		Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = T.text, AnchorPoint = Vector2.new(0.5, 0), AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26), ZIndex = 12}, window)
	round(tip, 8); stroke(tip, T.modalStroke)
	make("UIPadding", {PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10)}, tip)

	-- Content
	local surface = make("Frame", {Name = "ContentSurface", ClipsDescendants = true, BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 138), Size = UDim2.new(1, -64, 1, -230)}, window)
	for _, t in ipairs(V.Tabs) do
		local id = t[1]
		local frame = make("ScrollingFrame", {
			Name = id, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Visible = false,
			ScrollingDirection = Enum.ScrollingDirection.Y, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
			ScrollBarThickness = V.TouchUi() and 4 or 6,
		}, surface)
		make("UIListLayout", {Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder}, frame)
		make("UIPadding", {PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingBottom = UDim.new(0, 8), PaddingRight = UDim.new(0, 8)}, frame)
		V.pages[id] = setmetatable({frame = frame, order = 0}, Page)

		local b = button(id == "settings" and rail or tabList, t[2], function() V.selectTab(id) end, 82)
		b.Name = id; b.TextSize = 11; b.ZIndex = 3
		b.BackgroundTransparency = 1; b.TextColor3 = T.dim; b.TextTransparency = 1
		round(b, 14)
		local tabIcon
		if (t.icon or id) == "home" then   -- drawn: there is no hosted house icon
			tabIcon = make("ImageLabel", {Name = "Icon", BackgroundTransparency = 1, Size = UDim2.fromOffset(20, 20), ImageColor3 = T.dim, ZIndex = 3}, b)
			local roof = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(10, 9), Size = UDim2.fromOffset(12, 12), Rotation = 45, BackgroundColor3 = T.text, BorderSizePixel = 0, ZIndex = 3}, tabIcon)
			round(roof, 2)
			make("Frame", {Position = UDim2.fromOffset(4, 9), Size = UDim2.fromOffset(12, 9), BackgroundColor3 = T.text, BorderSizePixel = 0, ZIndex = 3}, tabIcon)
		else
			tabIcon = V.icon(b, t.icon or id, 20, T.dim)
		end
		tabIcon.ZIndex = 3
		local caption = label(b, b.Text, 11, true)
		caption.Name = "Caption"; caption.Font = Enum.Font.GothamMedium; caption.Size = UDim2.new(1, -6, 0, 14)
		caption.TextXAlignment = Enum.TextXAlignment.Center; caption.TextTruncate = Enum.TextTruncate.AtEnd; caption.ZIndex = 3
		caption.TextScaled = true   -- long translations shrink to fit the rail before they are cut
		make("UITextSizeConstraint", {MaxTextSize = 11, MinTextSize = 8}, caption)
		uiTrack(b:GetPropertyChangedSignal("Text"):Connect(function() caption.Text = b.Text end))
		V.tabButtons[id] = b
	end

	-- Live users pill (all Vexro scripts): pulsing dot and count-up number; the peak is in the tooltip text
	local card = make("Frame", {Name = "ActiveUsage", Size = UDim2.fromOffset(72, 34), BackgroundColor3 = T.raised, BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 3}, rail)
	round(card, 17); stroke(card)
	local live = Color3.fromRGB(78, 201, 126)
	local ring = make("Frame", {Name = "PulseRing", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(17, 17), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = live, BackgroundTransparency = 0.6, BorderSizePixel = 0, ZIndex = 3}, card)
	round(ring, 10)
	local dot = make("Frame", {Name = "LiveDot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(17, 17), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = live, BorderSizePixel = 0, ZIndex = 3}, card)
	round(dot, 10)
	local count = label(card, "—", 13); count.Name = "Count"; count.Font = Enum.Font.GothamBold; count.Position = UDim2.fromOffset(30, 0); count.Size = UDim2.new(1, -34, 1, 0); count.ZIndex = 3
	local peak = label(card, "", 10, true); peak.Name = "Peak"; peak.Visible = false
	card.MouseEnter:Connect(function()
		if not V.scale then return end
		tip.Text = L("Using Vexro") .. (peak.Text ~= "" and "  ·  " .. peak.Text or "")
		local at = (card.AbsolutePosition - window.AbsolutePosition) / math.max(V.scale.Scale, 0.01)
		tip.Position = UDim2.fromOffset(math.clamp(at.X + 36, 90, window.Size.X.Offset - 90), at.Y + 42)
		tip.Visible = true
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
		ring.Size = UDim2.fromOffset(8 + 10 * t, 8 + 10 * t)
		ring.BackgroundTransparency = 0.45 + 0.55 * t
		if anim then
			local p = math.clamp((os.clock() - anim.start) / 0.6, 0, 1)
			V.usageShown = math.floor(anim.from + (anim.to - anim.from) * (1 - (1 - p) ^ 3) + 0.5)
			count.Text = tostring(V.usageShown)
			if p >= 1 then anim = nil end
		end
	end))

	-- eye: shows / hides the Live Stats panel next to the window (remembered)
	local eyeShape
	local function paintEye()
		local on = V.showPanel ~= false
		eyeShape.Color = on and T.text or T.dim
	end
	local eye = topButton("PreviewToggle", function()
		V.showPanel = V.showPanel == false
		V.saveSettings(); paintEye(); V.updateScale()
	end)
	local oval = make("Frame", {Name = "Eye", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(19, 12), BackgroundTransparency = 1, ZIndex = 3}, eye)
	round(oval, 6); eyeShape = stroke(oval, T.text, 0)
	local pupil = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(6, 6), BackgroundColor3 = T.text, BorderSizePixel = 0, ZIndex = 3}, oval)
	round(pupil, 3)
	paintEye()

	local size = topButton("SizeButton", function() V.sizePopover(V.parts.size) end)
	size.Text = raw("Aa"); size.Font = Enum.Font.GothamBold; size.TextSize = 14

	local hide = topButton("MinimizeMenu", function() V.setVisible(false) end)
	local bar = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(16, 2), BackgroundColor3 = T.text, BorderSizePixel = 0, ZIndex = 3}, hide)
	round(bar, 1)
	local close = topButton("CloseMenu", function() V.confirm(LF("Close %s?", SCRIPT.name), function() V.cleanup(); V.openExitSurvey() end) end)
	for _, rot in ipairs({45, -45}) do
		local x = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(18, 2), Rotation = rot, BackgroundColor3 = T.text, BorderSizePixel = 0, ZIndex = 3}, close)
		round(x, 1)
	end
	V.parts = {
		topbar = topbar, logo = logo, heading = heading, subHeading = subHeading, navSelection = navSelection, navMarker = navMarker, usage = card, eye = eye, size = size,
		hide = hide, close = close, drag = drag, surface = surface, rail = rail, tabList = tabList, photo = photo, wash = wash,
	}

	-- Window dragging
	local dragging, origin, startPos
	drag.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = i; origin = i.Position; startPos = window.Position; V.userMoved = true end
	end)
	uiTrack(UIS.InputChanged:Connect(function(i)
		if dragging and (i == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement)) then
			local d = i.Position - origin
			window.Position = startPos + UDim2.fromOffset(d.X, d.Y)
			if V.compact then V.updateScale() end   -- keeps the small panel on screen
			origin = i.Position; startPos = window.Position
		end
	end))
	uiTrack(UIS.InputEnded:Connect(function(i) if i == dragging then dragging = nil end end))

	-- Open button (draggable, scaled down on phones and clamped to screen)
	local open = button(V.gui, "", function()
		if os.clock() < (V.openBlock or 0) then return end
		V.setVisible(not V.visible)
	end, 60)
	V.open = open
	open.Name = "OpenMenu"; open.Size = UDim2.fromOffset(60, 60); open.Position = UDim2.new(0, 14, 0.5, -30); open.BackgroundColor3 = T.raised
	if V.IsPhone() then make("UIScale", {Name = "PhoneScale", Scale = 0.5}, open) end
	round(open, 16); stroke(open)
	-- the Vexro "V" logo (hosted PNG); the text "V" is only the fallback until the image has loaded
	local openText = make("TextLabel", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = raw("V"), Font = Enum.Font.GothamBold, TextSize = 30, TextColor3 = T.accent}, open)
	local openLogo = SCRIPT.openIcon or "open"
	local openIcon = V.icon(open, openLogo, SCRIPT.openIcon and 38 or 56, SCRIPT.openIcon and T.accent or T.text, function() openText.Visible = false end)
	openIcon.AnchorPoint = Vector2.new(0.5, 0.5); openIcon.Position = UDim2.fromScale(0.5, 0.5); openIcon.ZIndex = 3
	V.ClampOpenMenu = function()
		local cam = workspace.CurrentCamera
		if not (cam and V.open and V.open.Parent) then return end
		local vp = cam.ViewportSize
		local sz = V.IsPhone() and 30 or 60
		local okI, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
		local topMin = okI and inset and inset.Y or 8
		local p = V.open.Position
		local x = math.clamp(p.X.Scale * vp.X + p.X.Offset, 8, math.max(8, vp.X - sz - 8))
		local y = math.clamp(p.Y.Scale * vp.Y + p.Y.Offset, math.max(8, topMin + 4), math.max(8, vp.Y - sz - 8))
		V.open.Position = UDim2.fromOffset(x, y)
	end
	local function collectOtherFloatingButtons()
		local boxes = {}
		local guiOff = (V.gui and V.gui.AbsolutePosition) or Vector2.zero
		local skipGui = {
			MainGUIHandler = true, NoResetGUIHandler = true, TouchGui = true, Chat = true,
			BubbleChat = true, Freecam = true, RobloxGui = true, TopbarStandard = true, ThemeProvider = true,
		}
		local function scanRoot(root)
			if not root then return end
			for _, sg in ipairs(root:GetChildren()) do
				if sg ~= V.gui and sg:IsA("ScreenGui") and sg.Enabled ~= false and not skipGui[sg.Name] then
					for _, d in ipairs(sg:GetDescendants()) do
						if d:IsA("GuiButton") and d.Visible and d.Name ~= "TouchPad" then
							local s, pos = d.AbsoluteSize, d.AbsolutePosition
							local rx, ry = pos.X - guiOff.X, pos.Y - guiOff.Y
							if s.X >= 20 and s.X <= 86 and s.Y >= 20 and s.Y <= 86 and rx >= 0 and ry >= 0 then
								boxes[#boxes + 1] = {x = rx, y = ry, w = s.X, h = s.Y}
							end
						end
					end
				end
			end
		end
		pcall(scanRoot, playerGui)
		if type(gethui) == "function" then pcall(function() scanRoot(gethui()) end) end
		pcall(function() scanRoot(game:GetService("CoreGui")) end)
		return boxes
	end
	V.placeOpenMenu = function(onlyIfOverlap)
		if V.openUserMoved or not (V.open and V.open.Parent) then return end
		local cam = workspace.CurrentCamera
		if not cam then return end
		local vp = cam.ViewportSize
		local sz = V.IsPhone() and 30 or 60
		local gap = V.IsPhone() and 8 or 12
		local step = sz + gap
		local okI, inset = pcall(function() return game:GetService("GuiService"):GetGuiInset() end)
		local minY = math.max(8, (okI and inset and inset.Y or 8) + 4)
		local maxY = math.max(minY, vp.Y - sz - 8)
		local boxes = collectOtherFloatingButtons()
		local function overlaps(cx, cy)
			local pad = math.max(4, gap - 2)
			for _, b in ipairs(boxes) do
				if cx < b.x + b.w + pad and cx + sz + pad > b.x and cy < b.y + b.h + pad and cy + sz + pad > b.y then
					return true
				end
			end
			return false
		end
		if onlyIfOverlap then
			local cur = V.open.Position
			local curX = cur.X.Scale * vp.X + cur.X.Offset
			local curY = cur.Y.Scale * vp.Y + cur.Y.Offset
			if not overlaps(curX, curY) then return end
		end
		local baseY = math.clamp(math.floor(vp.Y * 0.5 - sz * 0.5), minY, maxY)
		for col = 0, 2 do
			local cx = 14 + col * step
			if cx + sz + 8 <= vp.X then
				local cands = {baseY}
				for k = 1, 6 do cands[#cands + 1] = baseY + k * step end
				for k = 1, 5 do cands[#cands + 1] = baseY - k * step end
				for _, cy in ipairs(cands) do
					if cy >= minY and cy <= maxY and not overlaps(cx, cy) then
						V.open.Position = UDim2.fromOffset(cx, cy)
						V.ClampOpenMenu()
						return
					end
				end
			end
		end
		V.ClampOpenMenu()
	end
	V.placeOpenMenu(false)
	uiTrack(playerGui.ChildAdded:Connect(function(ch)
		if ch ~= V.gui and ch:IsA("ScreenGui") and not V.openUserMoved then
			task.delay(0.3, function()
				if V.alive and V.placeOpenMenu then pcall(V.placeOpenMenu, true) end
			end)
		end
	end))
	local oi, oo, os0, moved
	open.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then oi = i; oo = i.Position; os0 = open.Position; moved = false end
	end)
	uiTrack(UIS.InputChanged:Connect(function(i)
		if oi and (i == oi or (oi.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseMovement)) then
			local d = i.Position - oo
			if moved or d.Magnitude > 5 then
				moved = true; V.openUserMoved = true; V.openBlock = os.clock() + 0.3
				open.Position = os0 + UDim2.fromOffset(d.X, d.Y)
				V.ClampOpenMenu()
				oo = i.Position; os0 = open.Position
			end
		end
	end))
	uiTrack(UIS.InputEnded:Connect(function(i) if i == oi then if moved then V.openBlock = os.clock() + 0.3 end oi = nil end end))

	-- Toggle key
	uiTrack(UIS.InputBegan:Connect(function(i, gp)
		if V.capturing or UIS:GetFocusedTextBox() then return end
		if i.UserInputType ~= Enum.UserInputType.Keyboard then return end
		local name = i.KeyCode.Name
		local toggle = name == V.Flags.toggleKey or (name == "RightShift" and V.rightShiftOpensMenu())
		-- Right Shift is taken by shift lock (and by our own sink), so it arrives as "processed"
		if toggle and (not gp or name == "RightShift") then V.setVisible(not V.visible) end
	end))
end
-- ===============================================================
-- EXTRAS (Vexro Emote layout): search row, farm dock and side panels
-- ===============================================================
-- Filters the rows of the current tab by their title; sections and info texts hide while searching
function V.applySearch(q)
	q = (q or ""):lower()
	local page = V.pages[V.state.tab]
	if not page then return end
	for _, o in ipairs(page.frame:GetChildren()) do
		if o:IsA("Frame") then
			local title
			for _, c in ipairs(o:GetChildren()) do
				if c:IsA("TextLabel") and c.Text ~= "" then title = c.Text break end
			end
			o.Visible = q == "" or (title ~= nil and title:lower():find(q, 1, true) ~= nil)
		elseif o:IsA("TextLabel") then
			o.Visible = q == ""
		end
	end
end

local function greeting()
	local hour = tonumber(os.date("%H")) or 12
	return (hour >= 5 and hour < 12) and "Morning," or ((hour >= 12 and hour < 18) and "Afternoon," or "Evening,")
end

function V.buildHome()
	local page = V.pages.overview
	if not page then return end
	local hero = make("Frame", {Name = "Home", BackgroundTransparency = 1, Size = UDim2.new(1, -2, 1, -12), LayoutOrder = 1}, page.frame)
	local hello = label(hero, greeting(), 36); hello.Name = "Greeting"; hello.Font = Enum.Font.GothamBold
	hello.AnchorPoint = Vector2.new(0, 1); hello.Position = UDim2.new(0, 0, 1, -114); hello.Size = UDim2.new(1, -250, 0, 40)
	hello.TextColor3 = Color3.new(1, 1, 1)
	make("UIGradient", {Color = ColorSequence.new(T.accent, T.accent:Lerp(T.text, 0.55))}, hello)
	local who = label(hero, raw(V.playerName()), 36); who.Name = "DisplayName"; who.Font = Enum.Font.GothamBold
	who.AnchorPoint = Vector2.new(0, 1); who.Position = UDim2.new(0, 0, 1, -74); who.Size = UDim2.new(1, -250, 0, 40)
	who.TextTruncate = Enum.TextTruncate.AtEnd
	local game_ = label(hero, raw(SCRIPT.name .. " · " .. SCRIPT.game), 12, true)
	game_.AnchorPoint = Vector2.new(0, 1); game_.Position = UDim2.new(0, 0, 1, -56); game_.Size = UDim2.new(1, -250, 0, 16)
	local start = button(hero, SCRIPT.main.start, function()
		local setter = V.Setters[SCRIPT.main.flag]
		if setter then setter(V.Flags[SCRIPT.main.flag] ~= true) end
	end, 150)
	start.Name = "QuickMain"; start.AnchorPoint = Vector2.new(0, 1); start.Position = UDim2.new(0, 0, 1, -4); start.Size = UDim2.fromOffset(150, 42)
	start.BackgroundColor3 = T.accent; start.TextColor3 = T.onAccent
	V.addPaint(SCRIPT.main.flag, function(on) start.Text = L(on and SCRIPT.main.stop or SCRIPT.main.start) end)

	-- the first switches the script registered, one click away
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
	local card = make("Frame", {Name = "Pinned", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, -4), Size = UDim2.fromOffset(232, 44 + #pinned * 46),
		BackgroundColor3 = T.bg, BackgroundTransparency = 0.25, BorderSizePixel = 0}, hero)
	round(card, 18); stroke(card); V.shine(card, 18)
	local title = label(card, "Pinned", 12, true); title.Position = UDim2.fromOffset(16, 12); title.Size = UDim2.new(1, -32, 0, 20)
	for i, pin in ipairs(pinned) do
		local source = pin.row:FindFirstChildOfClass("TextLabel")
		local name = label(card, source and source.Text or pin.key, 13); name.Position = UDim2.fromOffset(16, 44 + (i - 1) * 46)
		name.Size = UDim2.new(1, -86, 0, 46); name.TextWrapped = true
		local knob = V.pinSwitch(card, pin.key)
		knob.AnchorPoint = Vector2.new(1, 0.5); knob.Position = UDim2.new(1, -14, 0, 67 + (i - 1) * 46)
	end
end

function V.buildExtras()
	V.buildHome()
	local window = V.window
	local main = SCRIPT.main
	local function running() return V.Flags[main.flag] == true end
	local function toggleMain()
		local setter = V.Setters[main.flag]
		if setter then setter(not running()) end
	end

	-- search row: input + accent main action button
	local row = make("Frame", {Name = "SearchRow", BackgroundTransparency = 1, Position = UDim2.fromOffset(32, 86), Size = UDim2.new(1, -64, 0, 40)}, window)
	local search = make("TextBox", {
		Name = "Search", PlaceholderText = "Search settings...", Text = "", TextSize = 14, Font = Enum.Font.Gotham, ClearTextOnFocus = false,
		TextColor3 = T.text, PlaceholderColor3 = T.dim, BackgroundColor3 = T.input, BorderSizePixel = 0,
		Size = UDim2.new(1, -146, 0, 40), TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	round(search, 20); stroke(search)
	make("UIPadding", {PaddingLeft = UDim.new(0, 44), PaddingRight = UDim.new(0, 12)}, search)
	local searchIcon = V.icon(search, "search", 20, T.dim)
	searchIcon.Position = UDim2.fromOffset(-32, 10)   -- children are offset by the padding above
	V.search = search
	uiTrack(search:GetPropertyChangedSignal("Text"):Connect(function() V.applySearch(search.Text) end))

	local mainBtn = button(row, main.start, toggleMain, 134)
	mainBtn.Name = "MainAction"; mainBtn.AnchorPoint = Vector2.new(1, 0); mainBtn.Position = UDim2.new(1, 0, 0, 0); mainBtn.Size = UDim2.fromOffset(134, 40)
	mainBtn.BackgroundColor3 = T.accent; mainBtn.TextColor3 = T.onAccent; mainBtn.TextSize = 12
	local mainPadding = make("UIPadding", {PaddingLeft = UDim.new(0, 22)}, mainBtn)
	local mainIcon = V.icon(mainBtn, "play", 16, T.onAccent)
	mainIcon.Position = UDim2.new(0, -20, 0.5, -8)

	-- dock at the bottom (like the playback dock in Vexro Emote)
	local dock = make("Frame", {Name = "Dock", BackgroundColor3 = T.dock, BorderSizePixel = 0, Position = UDim2.new(0, 96, 1, -64), Size = UDim2.new(1, -96, 0, 64), ZIndex = 2}, window)
	round(dock, 16); stroke(dock); V.shine(dock, 16)
	local box = make("Frame", {BackgroundColor3 = T.raised, BorderSizePixel = 0, Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(44, 44)}, dock)
	round(box, 9)
	local boxIcon = V.icon(box, main.icon or "autofarm", 24, T.text)
	boxIcon.AnchorPoint = Vector2.new(0.5, 0.5); boxIcon.Position = UDim2.fromScale(0.5, 0.5)
	local dockTitle = label(dock, main.title, 14); dockTitle.Font = Enum.Font.GothamMedium; dockTitle.Position = UDim2.fromOffset(66, 11); dockTitle.Size = UDim2.new(1, -180, 0, 23)
	local dockSub = label(dock, "", 10, true); dockSub.Position = UDim2.fromOffset(66, 35); dockSub.Size = UDim2.new(1, -180, 0, 18)
	local playBtn = button(dock, "", toggleMain, 44)
	playBtn.Name = "DockPlay"; playBtn.AnchorPoint = Vector2.new(1, 0.5); playBtn.Position = UDim2.new(1, -24, 0.5, 0)
	playBtn.Size = UDim2.fromOffset(44, 44); playBtn.BackgroundColor3 = T.accent; playBtn.TextColor3 = T.onAccent; playBtn.TextSize = 10
	round(playBtn, 22)
	local playIcon = V.icon(playBtn, "play", 22, T.onAccent)
	playIcon.AnchorPoint = Vector2.new(0.5, 0.5); playIcon.Position = UDim2.fromScale(0.5, 0.5)
	local grip = make("TextButton", {
		Name = "ResizeGrip", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 1, -2), Size = UDim2.fromOffset(30, 30), ZIndex = 12,
	}, window)
	for i, length in ipairs({18, 11, 5}) do
		local dline = make("Frame", {
			Name = "Line", AnchorPoint = Vector2.new(0.5, 0.5), Rotation = -45, BorderSizePixel = 0, BackgroundColor3 = T.dim,
			Position = UDim2.new(1, -13 + (i - 1) * 4, 1, -13 + (i - 1) * 4), Size = UDim2.fromOffset(length, 2), ZIndex = 13,
		}, grip)
		round(dline, 1)
	end
	grip.MouseEnter:Connect(function()
		for _, l in ipairs(grip:GetChildren()) do if l.Name == "Line" then l.BackgroundColor3 = T.text end end
	end)
	grip.MouseLeave:Connect(function()
		for _, l in ipairs(grip:GetChildren()) do if l.Name == "Line" then l.BackgroundColor3 = T.dim end end
	end)
	local gDrag, gOrig, gStartScale, gStartSize
	grip.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			gDrag = input
			gOrig = input.Position
			gStartScale = (V.scale and V.scale.Scale or 1) / math.max(V.zoom and V.zoom.Value or 1, 0.01)
			gStartSize = window.AbsoluteSize
		end
	end)
	uiTrack(UIS.InputChanged:Connect(function(input)
		if not gDrag then return end
		if input ~= gDrag and not (gDrag.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then return end
		local d = input.Position - gOrig
		local growth = (2 * d.X / math.max(gStartSize.X, 1) + 2 * d.Y / math.max(gStartSize.Y, 1)) / 2
		V.uiScale = math.clamp(gStartScale * (1 + growth), 0.45, 1.15)
		V.updateScale()
	end))
	uiTrack(UIS.InputEnded:Connect(function(input)
		if gDrag and (input == gDrag or input.UserInputType == Enum.UserInputType.MouseButton1) then
			gDrag = nil
			V.setInterfaceScale(math.floor((tonumber(V.uiScale) or 1) * 100 + 0.5) / 100)
			if V.sizePaint then pcall(V.sizePaint, V.uiScale) end
		end
	end))
	local progress = make("Frame", {Name = "Progress", Position = UDim2.new(0, 14, 1, -3), Size = UDim2.new(1, -28, 0, 2), BackgroundColor3 = T.progress, BorderSizePixel = 0, ClipsDescendants = true}, dock)
	local fill = make("Frame", {Size = UDim2.fromScale(0, 1), BackgroundColor3 = T.text, BorderSizePixel = 0}, progress)

	V.Tickers[#V.Tickers + 1] = function()
		local on = running()
		mainBtn.Text = L(on and main.stop or main.start)
		local asset = V.iconAssets[on and "stop" or "play"]
		if asset then mainIcon.Image = asset; playIcon.Image = asset; playBtn.Text = ""
		else playBtn.Text = L(on and "Stop" or "Start") end
		local ok, status = pcall(main.status, on)
		dockSub.Text = L(ok and tostring(status) or "-")
		local pok, p = pcall(main.progress, on)
		fill.Size = UDim2.fromScale(math.clamp(pok and tonumber(p) or 0, 0, 1), 1)
	end

	-- side panels to the right of the window (same two-card layout as Vexro Emote)
	V.panels = {}
	local function newPanel(h, yOff)
		local f = make("Frame", {Name = "SidePanel", BackgroundColor3 = T.bg, BorderSizePixel = 0, Size = UDim2.fromOffset(280, h), Visible = false}, V.gui)
		round(f, 18); stroke(f); V.shine(f, 18, 0.11)
		local sc = make("UIScale", {}, f)
		V.panels[#V.panels + 1] = {frame = f, scale = sc, yOff = yOff}
		return f
	end
	local live = newPanel(640, 0)
	local liveTitle = label(live, "Live Stats", 16); liveTitle.Font = Enum.Font.GothamMedium; liveTitle.Position = UDim2.fromOffset(18, 16); liveTitle.Size = UDim2.new(1, -124, 0, 24)
	-- the script's headline number (SCRIPT.metric)
	local metricValue = label(live, "—", 20); metricValue.Name = "MetricValue"; metricValue.Font = Enum.Font.GothamBold; metricValue.TextXAlignment = Enum.TextXAlignment.Right
	metricValue.Position = UDim2.new(1, -110, 0, 14); metricValue.Size = UDim2.fromOffset(92, 26)
	local metricCaption = label(live, SCRIPT.metric.caption, 9, true); metricCaption.TextXAlignment = Enum.TextXAlignment.Right
	metricCaption.Position = UDim2.new(1, -110, 0, 42); metricCaption.Size = UDim2.fromOffset(92, 18)
	V.Tickers[#V.Tickers + 1] = function()
		local ok, value = pcall(SCRIPT.metric.get)
		metricValue.Text = ok and tostring(value) or "—"
	end
	local liveSub = label(live, raw(player.DisplayName .. "  @" .. player.Name), 11, true); liveSub.Position = UDim2.fromOffset(18, 42); liveSub.Size = UDim2.new(1, -124, 0, 18)
	for index, item in ipairs(SCRIPT.stats) do   -- at most 15 rows fit in the panel
		local y = 80 + (index - 1) * 32
		local l = label(live, item[1], 12, true); l.Position = UDim2.fromOffset(18, y); l.Size = UDim2.fromOffset(120, 22)
		local v = label(live, "-", 13); v.Font = Enum.Font.GothamMedium; v.AnchorPoint = Vector2.new(1, 0); v.Position = UDim2.new(1, -18, 0, y)
		v.Size = UDim2.fromOffset(130, 22); v.TextXAlignment = Enum.TextXAlignment.Right
		make("Frame", {BackgroundColor3 = T.rule, BorderSizePixel = 0, Position = UDim2.fromOffset(18, y + 27), Size = UDim2.new(1, -36, 0, 1)}, live)
		V.Tickers[#V.Tickers + 1] = function()
			local ok, s = pcall(item[2])
			v.Text = L(ok and tostring(s) or "-")
		end
	end
	make("Frame", {Name = "EmoteDivider", BackgroundColor3 = T.rule, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, -152), Size = UDim2.new(1, -36, 0, 1)}, live)
	local emoBox = make("Frame", {Name = "VexroEmoteCard", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, -16), Size = UDim2.new(1, -36, 0, 124)}, live)
	local emoHolder = make("Frame", {Name = "IconHolder", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 4), Size = UDim2.fromOffset(44, 44), BackgroundColor3 = T.raised, BorderSizePixel = 0}, emoBox)
	round(emoHolder, 12); stroke(emoHolder, T.stroke, 0.45)
	local emoIcon = V.icon(emoHolder, "138124492647096", 28, T.text)
	emoIcon.Position = UDim2.fromOffset(8, 8)
	local emoName = label(emoBox, raw("Vexro Emote"), 15); emoName.Name = "Title"; emoName.Font = Enum.Font.GothamBold; emoName.TextXAlignment = Enum.TextXAlignment.Center
	emoName.Position = UDim2.fromOffset(0, 56); emoName.Size = UDim2.new(1, 0, 0, 22)
	local emoBtn = button(emoBox, "Execute", function(b) V.launchEmote(b) end, 244)
	emoBtn.Name = "ExecuteEmote"; emoBtn.Position = UDim2.fromOffset(0, 86); emoBtn.Size = UDim2.new(1, 0, 0, 36)
	emoBtn.BackgroundColor3 = T.accent; emoBtn.TextColor3 = T.onAccent; emoBtn.Font = Enum.Font.GothamBold
	local parts = V.parts
	parts.row, parts.mainButton, parts.mainPadding, parts.mainIcon, parts.dock = row, mainBtn, mainPadding, mainIcon, dock
	V.ui = parts
	V.applyLayout()

	uiTrack(RunService.RenderStepped:Connect(function()
		if not (V.window and V.window.Parent and V.scale) then return end
		local sc = V.scale.Scale
		local show = V.panelsEnabled == true and V.window.Visible
		-- work in the ScreenGui's own coordinate space (AbsolutePosition can be shifted by the topbar inset)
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
-- ===============================================================
-- DARK GLASS (translucent surfaces + depth-of-field blur behind the panels, like the DarkGlass theme of Vexro Emote)
-- ===============================================================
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
	local dock = V.window:FindFirstChild("Dock")
	if dock then dock.BackgroundTransparency = 0.3 end
	if V.search then V.search.BackgroundTransparency = 0.3 end
	for _, page in pairs(V.pages) do
		for _, o in ipairs(page.frame:GetChildren()) do if o:IsA("Frame") then o.BackgroundTransparency = 0.3 end end
	end
	for _, p in ipairs(V.panels or {}) do p.frame.BackgroundTransparency = 0.42 end
	local g = {}
	V.glass = g
	g.folder = Instance.new("Folder"); g.folder.Name = "VexroPanelGlass"
	g.effect = Instance.new("DepthOfFieldEffect"); g.effect.Name = "VexroPanelDepthBlur"
	g.effect.FarIntensity = 0; g.effect.NearIntensity = 1; g.effect.FocusDistance = 1; g.effect.InFocusRadius = 0.1; g.effect.Enabled = false
	g.panels = {}
	local frames = {V.window}
	for _, p in ipairs(V.panels or {}) do frames[#frames + 1] = p.frame end
	for _, panel in ipairs(frames) do
		local part = Instance.new("Part"); part.Name = "PanelGlass"
		part.Material = Enum.Material.Glass; part.Color = Color3.new(0, 0, 0); part.Transparency = 0.99
		part.Anchored = true; part.CanCollide = false; part.CanTouch = false; part.CanQuery = false; part.CastShadow = false; part.Locked = true
		part.Size = Vector3.new(1, 1, 0.001); part.Parent = g.folder
		local mesh = Instance.new("SpecialMesh"); mesh.MeshType = Enum.MeshType.Brick; mesh.Scale = Vector3.new(1, 1, 0); mesh.Offset = Vector3.new(0, 0, -0.000001); mesh.Parent = part
		g.panels[#g.panels + 1] = {panel = panel, part = part, mesh = mesh}
	end
	local function update()
		if V.glass ~= g then return end
		if not V.alive then V.cleanupGlass() return end
		local camera = workspace.CurrentCamera
		if not camera then g.effect.Enabled = false return end
		local attached = pcall(function()
			if g.folder.Parent ~= camera then g.folder.Parent = camera end
			if g.effect.Parent ~= camera then g.effect.Parent = camera end
		end)
		if not attached then return end
		local inset = Vector2.zero
		if V.gui and V.gui.IgnoreGuiInset then inset = game:GetService("GuiService"):GetGuiInset() end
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
	g.connection = RunService.RenderStepped:Connect(update)
	update()
end
-- ===============================================================
-- REBUILD + PICKERS (language / theme), same flow as Vexro Emote
-- ===============================================================
V.LanguageOptions = {
	{"TR", "Türkçe", "Turkish", "🇹🇷"}, {"EN", "English", "English", "🇺🇸"}, {"ES", "Español", "Spanish", "🇪🇸"}, {"AR", "العربية", "Arabic", "🇸🇦"},
	{"FR", "Français", "French", "🇫🇷"}, {"HI", "हिन्दी", "Hindi", "🇮🇳"}, {"PT", "Português", "Portuguese", "🇧🇷"}, {"RU", "Русский", "Russian", "🇷🇺"},
	{"DE", "Deutsch", "German", "🇩🇪"}, {"ID", "Bahasa Indonesia", "Indonesian", "🇮🇩"}, {"JA", "日本語", "Japanese", "🇯🇵"}, {"KO", "한국어", "Korean", "🇰🇷"},
}
V.LanguageCopy = {
	TR = {title = "Kendi dilinde başla", body = "%s için kullanmak istediğin dili seç. Daha sonra Ayarlar'dan değiştirebilirsin.", next = "Devam et"},
	EN = {title = "Make yourself at home", body = "Choose your language for %s. You can change it later in Settings.", next = "Continue"},
	ES = {title = "Empieza en tu idioma", body = "Elige tu idioma para %s. Puedes cambiarlo después en Ajustes.", next = "Continuar"},
	AR = {title = "ابدأ بلغتك", body = "اختر لغتك في %s. يمكنك تغييرها لاحقًا من الإعدادات.", next = "متابعة"},
	FR = {title = "Commence dans ta langue", body = "Choisis ta langue pour %s. Tu pourras la changer dans les paramètres.", next = "Continuer"},
	HI = {title = "अपनी भाषा में शुरू करें", body = "%s के लिए अपनी भाषा चुनें। इसे बाद में सेटिंग्स में बदल सकते हैं।", next = "जारी रखें"},
	PT = {title = "Comece no seu idioma", body = "Escolha seu idioma para o %s. Você pode alterá-lo depois nas configurações.", next = "Continuar"},
	RU = {title = "Начните на своём языке", body = "Выберите язык %s. Его можно изменить позже в настройках.", next = "Продолжить"},
	DE = {title = "Fühl dich wie zu Hause", body = "Wähle deine Sprache für %s. Du kannst sie später in den Einstellungen ändern.", next = "Weiter"},
	ID = {title = "Mulai dengan bahasamu", body = "Pilih bahasa untuk %s. Kamu bisa mengubahnya nanti di Pengaturan.", next = "Lanjutkan"},
	JA = {title = "あなたの言語で始めよう", body = "%s の言語を選択してください。後で設定から変更できます。", next = "続ける"},
	KO = {title = "내 언어로 시작하세요", body = "%s에서 사용할 언어를 선택하세요. 나중에 설정에서 변경할 수 있습니다.", next = "계속"},
}

-- Rebuilds the whole UI from scratch (needed for a new language or theme). Feature flags are kept.
function V.rebuildUI(showWindow)
	local wasVisible = V.visible
	local tab = V.state.tab
	local windowPos = V.window and V.window.Parent and V.window.Position
	local openButton = V.gui and V.gui:FindFirstChild("OpenMenu")
	local openPos = openButton and openButton.Position
	for _, c in ipairs(V.uiConns) do pcall(function() c:Disconnect() end) end
	V.uiConns = {}
	V.cleanupGlass()
	if V.gui then pcall(function() V.gui:Destroy() end) end
	V.gui, V.window, V.scale, V.zoom, V.search, V.panels = nil, nil, nil, nil, nil, nil
	V.ui, V.parts, V.open, V.usageShown = nil, nil, nil, nil
	V.pages, V.tabButtons, V.Tickers = {}, {}, {}
	V.Paints, V.Callbacks, V.Defaults, V.Setters, V.SilentSetters = {}, {}, {}, {}, {}
	V.modalShade, V.toast, V.popover, V.sizePaint = nil, nil, nil, nil
	V.buildUI()
	V.buildPages(V.pages)
	V.buildSettings(V.pages.settings)
	V.buildExtras()
	if V.userMoved and windowPos then V.window.Position = windowPos; V.compactEntered = false end
	if openPos then local ob = V.gui:FindFirstChild("OpenMenu"); if ob then ob.Position = openPos end end
	V.selectTab(tab or V.Tabs[1][1])
	V.applyGlass()
	V.visible = false
	V.setVisible(showWindow ~= nil and showWindow or wasVisible ~= false)
end

function V.openLanguagePicker(onboarding, after)
	local selected = V.lang
	V.modal(raw("VEXRO  /  " .. L("Language")), function(list, close)
		local title = label(list, "", 22); title.Name = "PickerTitle"; title.Font = Enum.Font.GothamBold; title.Size = UDim2.new(1, -8, 0, 34); title.LayoutOrder = 1
		local body = label(list, "", 12, true); body.Size = UDim2.new(1, -8, 0, 40); body.TextWrapped = true; body.TextTruncate = Enum.TextTruncate.None; body.LayoutOrder = 2
		local grid = make("Frame", {Name = "LanguageGrid", BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 4 * 74), LayoutOrder = 3}, list)
		make("UIGridLayout", {SortOrder = Enum.SortOrder.LayoutOrder, FillDirectionMaxCells = 3, CellSize = UDim2.new(1 / 3, -7, 0, 64), CellPadding = UDim2.fromOffset(10, 10)}, grid)
		local confirm
		local buttons = {}
		local function refresh()
			local copy = V.LanguageCopy[selected] or V.LanguageCopy.EN
			title.Text = copy.title; body.Text = string.format(copy.body, SCRIPT.name); confirm.Text = copy.next
			local align = selected == "AR" and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
			title.TextXAlignment = align; body.TextXAlignment = align
			for code, b in pairs(buttons) do
				local active = code == selected
				b.BackgroundColor3 = active and T.selection or T.raised
				b.NativeName.TextColor3 = active and T.text or T.dim
				b.SelectedCheck.Visible = active
			end
		end
		if not V.pickerLoaded then task.spawn(V.loadPickerCopy) end
		if selected ~= "EN" then task.spawn(V.loadLocale, selected, 0) end
		for i, entry in ipairs(V.LanguageOptions) do
			local code = entry[1]
			local b = button(grid, "", function()
				selected = code; refresh()
				if code ~= "EN" then task.spawn(V.loadLocale, code, 0) end
			end, 100)
			b.Name = "Language_" .. code; b.LayoutOrder = i
			local flag = label(b, raw(entry[4]), 24); flag.Position = UDim2.fromOffset(10, 16); flag.Size = UDim2.fromOffset(32, 32)
			flag.TextXAlignment = Enum.TextXAlignment.Center; flag.TextColor3 = Color3.new(1, 1, 1)
			local native = label(b, raw(entry[2]), 14); native.Name = "NativeName"; native.Position = UDim2.fromOffset(49, 8); native.Size = UDim2.new(1, -77, 0, 24)
			local english = label(b, raw(entry[3]), 10, true); english.Position = UDim2.fromOffset(49, 33); english.Size = UDim2.new(1, -65, 0, 19)
			local check = V.icon(b, "check", 16, T.text); check.Name = "SelectedCheck"; check.Position = UDim2.new(1, -26, 0.5, -8)
			buttons[code] = b
		end
		local confirming = false
		confirm = button(list, "", function()
			if confirming then return end
			confirming = true
			if selected ~= "EN" and not V.LocaleData[selected] then
				confirm.Text = L("Loading...")
				task.spawn(function()
					V.loadLocale(selected, LOCALE_TIMEOUT)
					if not V.alive then return end
					close()
					V.lang = selected
					if onboarding then
						if after then after() end
					else
						V.saveSettings(); V.rebuildUI()
					end
				end)
				return
			end
			close()
			V.lang = selected
			if onboarding then
				if after then after() end   -- saved together with the theme
			else
				V.saveSettings(); V.rebuildUI()
			end
		end, 100)
		confirm.Name = "ConfirmLanguage"; confirm.Size = UDim2.new(1, -8, 0, 42); confirm.BackgroundColor3 = T.accent; confirm.TextColor3 = T.onAccent; confirm.LayoutOrder = 4
		refresh()
	end, 720, 570, onboarding)
end

function V.openThemePicker(onboarding, after)
	V.modal("Theme", function(list, close)
		for i, name in ipairs(V.ThemeOrder) do
			local theme = V.Themes[name]
			local b = button(list, "", function()
				close()
				V.applyTheme(name)
				V.saveSettings()
				if onboarding then
					if after then after() end
				else
					V.rebuildUI()
				end
			end, 100)
			b.Name = "Theme_" .. name; b.LayoutOrder = i; b.Size = UDim2.new(1, -8, 0, 68); b.BackgroundColor3 = theme.bg
			stroke(b, name == V.theme and theme.accent or theme.stroke)
			local title = label(b, raw(V.themeLabel(name)), 15); title.TextColor3 = theme.text
			title.Position = UDim2.fromOffset(14, 8); title.Size = UDim2.new(1, -44, 0, 24)
			if name == V.theme then
				local check = V.icon(b, "check", 18, theme.accent); check.Position = UDim2.new(1, -32, 0, 12)
			end
			local colors = V.ThemePalettes[name]
			for k = 1, 4 do
				local color = colors and hexColor(colors[k]) or ({theme.bg, theme.raised, theme.dim, theme.accent})[k]
				local swatch = make("Frame", {Name = "Swatch" .. k, Position = UDim2.new((k - 1) / 4, 14, 0, 40), Size = UDim2.new(0.25, -18, 0, 14), BackgroundColor3 = color, BorderSizePixel = 0}, b)
				round(swatch, 4)
			end
		end
	end, 430, 500, onboarding)
end

local function localeLanguage()
	local prefix = tostring(player.LocaleId or ""):sub(1, 2):upper()
	return table.find(V.LANG_CODES, prefix) and prefix or "EN"
end

-- ===============================================================
-- FIRST-RUN SETUP (Vexro Emote 7): welcome, language, name, look and size, menu key, summary. Shown once, in English
-- until another language is picked; everything can be changed later in Settings. Phones skip the key step.
-- ===============================================================
local SETUP_W, SETUP_H = 560, 468
local SETUP_SIZES = {0.5, 0.7, 0.85, 1, 1.15}
local NOT_MENU_KEYS = {Unknown = true, Escape = true, W = true, A = true, S = true, D = true, Space = true, Slash = true, Return = true}

function V.playerName()
	return (V.userName and V.userName ~= "") and V.userName or player.DisplayName
end

local function setupSteps()
	return UIS.KeyboardEnabled and {"language", "name", "look", "key", "summary"} or {"language", "name", "look", "summary"}
end

local function setupText(parent, text, size, dim, x, y, w, h)
	local l = label(parent, text, size, dim)
	l.Position = UDim2.fromOffset(x, y); l.Size = UDim2.fromOffset(w, h)
	l.TextWrapped = true; l.TextTruncate = Enum.TextTruncate.None
	return l
end

local function setupBox(parent, x, y, w, h, color, radius)
	local f = make("Frame", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = color or T.raised, BorderSizePixel = 0}, parent)
	round(f, radius or 12)
	return f
end

local function setupButton(parent, name, text, x, y, w, h, primary, action)
	local b = button(parent, text, action, w)
	b.Name = name; b.Position = UDim2.fromOffset(x, y); b.Size = UDim2.fromOffset(w, h)
	if primary then b.BackgroundColor3 = T.accent; b.TextColor3 = T.onAccent end
	return b
end

local function setupSelect(tile, chosen)
	local edge = stroke(tile, chosen and T.accent or T.stroke, chosen and 0 or 0.4)
	edge.Thickness = chosen and 2 or 1
end

function V.closeSetup()
	if V.setupKeyConn then V.setupKeyConn:Disconnect(); V.setupKeyConn = nil; V.capturing = false end
	if V.setupPanel then V.setupPanel:Destroy(); V.setupPanel = nil end
end

function V.finishSetup()
	V.closeSetup()
	V.saveSettings()
	local gui, done = V.gui, V.setupDone
	V.gui, V.onboarding, V.setupDone = nil, false, nil
	if gui then gui:Destroy() end
	if done then done() end
end

-- Step 0 is the welcome card, then one of setupSteps().
function V.showSetup(step)
	V.closeSetup()
	step = step or 0
	local list = setupSteps()
	local page = list[step]
	local back = make("TextButton", {Name = "Setup", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 20}, V.gui)
	V.setupPanel = back
	local panel = make("Frame", {Name = "SetupCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(SETUP_W, SETUP_H), BackgroundColor3 = T.bg, BorderSizePixel = 0, ClipsDescendants = true}, back)
	round(panel, 18); stroke(panel, T.modalStroke)
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
	local fit = math.min(1, (viewport.X - 24) / SETUP_W, (viewport.Y - 24) / SETUP_H)
	local phone = (UIS.TouchEnabled and not UIS.KeyboardEnabled) and 0.6 or 1
	make("UIScale", {Scale = fit * phone * math.min(1.1, 0.55 + 0.45 * (V.uiScale or 1))}, panel)

	local logo = setupBox(panel, 26, 22, 30, 30, T.accent, 8)
	local mark = setupText(logo, raw("V"), 18, false, 0, 0, 30, 30)
	mark.TextXAlignment = Enum.TextXAlignment.Center; mark.Font = Enum.Font.GothamBold; mark.TextColor3 = T.onAccent
	setupText(panel, raw("Vexro"), 14, false, 66, 26, 120, 22).Font = Enum.Font.GothamBold
	if step > 0 and page ~= "summary" then
		local skip = setupButton(panel, "SetupSkip", "Skip setup", SETUP_W - 176, 22, 150, 30, false, function() V.finishSetup() end)
		skip.BackgroundTransparency = 1; skip.TextColor3 = T.dim
	end

	if step == 0 then
		setupText(panel, "Set up Vexro", 30, false, 28, 88, SETUP_W - 56, 40).Font = Enum.Font.GothamBold
		setupText(panel, "Everything else is already set up for you. Change anything later in Settings.", 13, true, 28, 134, SETUP_W - 56, 36)
		local items = {"Language", "Your name", "Your look and size"}
		if UIS.KeyboardEnabled then items[#items + 1] = "Your key" end
		for i, item in ipairs(items) do
			local column, row = (i - 1) % 2, math.floor((i - 1) / 2)
			local x, y = 28 + column * 268, 192 + row * 42
			setupBox(panel, x, y, 30, 30, T.raised, 9)
			setupText(panel, item, 13, false, x + 42, y, 214, 30).Font = Enum.Font.GothamMedium
		end
		setupButton(panel, "SetupLater", "Skip for now", 28, SETUP_H - 70, 130, 42, false, function() V.finishSetup() end)
		setupText(panel, "Takes a few seconds.", 12, true, 174, SETUP_H - 70, SETUP_W - 372, 42).TextXAlignment = Enum.TextXAlignment.Right
		setupButton(panel, "SetupBegin", "Begin", SETUP_W - 184, SETUP_H - 70, 156, 42, true, function() V.showSetup(1) end)
		return
	end

	for i = 1, #list do
		local w = (SETUP_W - 56 - (#list - 1) * 8) / #list
		setupBox(panel, 28 + (i - 1) * (w + 8), 70, w, 3, i <= step and T.accent or T.stroke, 2).Name = "Progress_" .. i
	end
	local function heading(title, body)
		local h = setupText(panel, title, 22, false, 28, 94, SETUP_W - 56, 30)
		h.Name = "SetupHeading"; h.Font = Enum.Font.GothamBold
		setupText(panel, body, 12, true, 28, 126, SETUP_W - 56, 34).TextYAlignment = Enum.TextYAlignment.Top
	end
	setupButton(panel, "SetupBack", "Back", 28, SETUP_H - 64, 112, 40, false, function() V.showSetup(step - 1) end)
	setupButton(panel, "SetupNext", step >= #list and "Start" or "Continue", SETUP_W - 184, SETUP_H - 64, 156, 40, true, function()
		if step >= #list then V.finishSetup() else V.showSetup(step + 1) end
	end)

	if page == "language" then
		local copy = V.LanguageCopy[V.lang] or V.LanguageCopy.EN
		heading(raw(copy.title), raw(string.format(copy.body, SCRIPT.name)))
		for i, entry in ipairs(V.LanguageOptions) do
			local code = entry[1]
			local column, row = (i - 1) % 3, math.floor((i - 1) / 3)
			local tile = setupButton(panel, "Language_" .. code, raw(""), 28 + column * 171, 170 + row * 54, 162, 46, false, function()
				V.lang = code
				if code ~= "EN" then task.spawn(V.loadLocale, code, 0) end
				V.showSetup(step)
			end)
			tile.Name = "Language_" .. code
			setupSelect(tile, code == V.lang)
			setupText(tile, raw(entry[4] or ""), 18, false, 10, 8, 30, 30).TextXAlignment = Enum.TextXAlignment.Center
			local native = setupText(tile, raw(entry[2]), 13, false, 48, 5, 108, 20)
			native.Name = "NativeName"; native.Font = Enum.Font.GothamMedium
			setupText(tile, raw(entry[3] or ""), 10, true, 48, 24, 108, 16)
		end
	elseif page == "name" then
		heading("What should Vexro call you?", "Home greets you with it.")
		local input = make("TextBox", {Name = "SetupName", Position = UDim2.fromOffset(28, 170), Size = UDim2.fromOffset(320, 44), BackgroundColor3 = T.raised, BorderSizePixel = 0, ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 14, TextColor3 = T.text, TextXAlignment = Enum.TextXAlignment.Left}, panel)
		input.PlaceholderText = player.DisplayName
		input.Text = V.playerName()
		round(input, 10); stroke(input, T.stroke)
		make("UIPadding", {PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14)}, input)
		local who = setupText(panel, raw(V.playerName()), 24, false, 28, 236, SETUP_W - 56, 34)
		who.Name = "SetupWho"; who.Font = Enum.Font.GothamBold; who.TextColor3 = T.accent
		input:GetPropertyChangedSignal("Text"):Connect(function()
			local value = input.Text
			local length = utf8.len(value)
			if length and length > 20 then input.Text = value:sub(1, utf8.offset(value, 21) - 1) return end
			V.userName = value ~= player.DisplayName and (value:match("^%s*(.-)%s*$")) or ""
			who.Text = V.playerName()
		end)
	elseif page == "look" then
		heading("Choose a look", "Colors and the photo on Home. The card changes as you pick.")
		for i, name in ipairs(V.ThemeOrder) do
			local theme = V.Themes[name]
			local column, row = (i - 1) % 4, math.floor((i - 1) / 4)
			local tile = setupButton(panel, "Theme_" .. name, raw(""), 28 + column * 128, 168 + row * 54, 120, 46, false, function()
				V.applyTheme(name)
				V.showSetup(step)
			end)
			tile.Name = "Theme_" .. name
			tile.BackgroundColor3 = theme.bg
			setupSelect(tile, name == V.theme)
			local picture = make("ImageLabel", {Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(34, 34), BackgroundColor3 = theme.raised, BorderSizePixel = 0, Image = "", ScaleType = Enum.ScaleType.Crop}, tile)
			round(picture, 8)
			task.spawn(function()
				local ok, asset = pcall(loadPhoto, name)
				if ok and asset and picture.Parent then picture.Image = asset end
			end)
			local title = setupText(tile, raw(V.themeLabel(name)), 11, false, 46, 0, 70, 46)
			title.TextColor3 = theme.text
		end
		setupText(panel, "Interface size", 13, false, 28, 290, 300, 20).Font = Enum.Font.GothamMedium
		setupText(panel, "Vexro already fits your screen. Nudge it if it feels small or big.", 12, true, 28, 312, SETUP_W - 56, 20)
		for i, size in ipairs(SETUP_SIZES) do
			local percent = math.floor(size * 100 + 0.5)
			local b = setupButton(panel, "Size_" .. percent, raw(percent .. "%"), 28 + (i - 1) * 102, 340, 94, 40, false, function()
				V.uiScale = size
				V.showSetup(step)
			end)
			b.Name = "Size_" .. percent
			setupSelect(b, math.abs((V.uiScale or 1) - size) < 0.001)
		end
	elseif page == "key" then
		heading("Your key", "Press it any time to show or hide Vexro.")
		local hint
		local key
		key = setupButton(panel, "SetupKey", raw(V.menuKey or "RightControl"), SETUP_W / 2 - 100, 188, 200, 74, false, function()
			hint.Text = L("Press a key to select it.")
			V.capturing = true
			if V.setupKeyConn then V.setupKeyConn:Disconnect() end
			V.setupKeyConn = track(UIS.InputBegan:Connect(function(input)
				if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
				local name = input.KeyCode.Name
				if NOT_MENU_KEYS[name] then
					hint.Text = L("That key cannot be used. Choose another one.")
					return
				end
				V.menuKey = name
				key.Text = raw(name)
				hint.Text = L("Click to change it.")
				V.setupKeyConn:Disconnect(); V.setupKeyConn = nil
				task.defer(function() V.capturing = false end)
			end))
		end)
		key.Name = "SetupKey"; key.TextSize = 22; key.Font = Enum.Font.GothamBold
		hint = setupText(panel, "Click to change it.", 12, true, 28, 272, SETUP_W - 56, 20)
		hint.TextXAlignment = Enum.TextXAlignment.Center
	else
		heading(LF("You're set, %s", V.playerName()), "This is what you picked. All of it lives in Settings if you change your mind.")
		local language = V.lang
		for _, entry in ipairs(V.LanguageOptions) do
			if entry[1] == V.lang then language = entry[2] end
		end
		local rows = {{"Name", V.playerName()}, {"Language", language}, {"Theme", V.themeLabel(V.theme)},
			{"Interface size", math.floor((V.uiScale or 1) * 100 + 0.5) .. "%"}}
		if UIS.KeyboardEnabled then rows[#rows + 1] = {"Menu key", V.menuKey or "RightControl"} end
		local card = setupBox(panel, 28, 176, SETUP_W - 56, 16 + #rows * 34, T.raised, 14)
		card.Name = "SetupSummary"
		for i, row in ipairs(rows) do
			setupText(card, row[1], 12, true, 16, 8 + (i - 1) * 34, 200, 34)
			local value = setupText(card, raw(row[2]), 12, false, 230, 8 + (i - 1) * 34, SETUP_W - 302, 34)
			value.TextXAlignment = Enum.TextXAlignment.Right; value.Font = Enum.Font.GothamMedium
		end
	end
end

-- First launch: the script only opens after the setup was finished or skipped.
function V.runOnboarding(done)
	V.lang = "EN"
	V.gui = newGui()
	V.onboarding = true
	V.setupDone = done
	V.showSetup(0)
end

function V.launchRemote(b, title, chunkName, url, failMsg)
	if V.launchingRemote then return end
	local loader = loadstring or load
	if type(loader) ~= "function" then V.notify(raw(title), "This executor cannot launch scripts.") return end
	V.launchingRemote = true
	b.Text = L("Loading...")
	task.spawn(function()
		local source = httpGet(url)
		local ok = type(source) == "string" and #source >= 100
		if ok then
			local compiled, chunk = pcall(loader, source, chunkName)
			ok = compiled and type(chunk) == "function" and pcall(chunk)
		end
		V.launchingRemote = false
		if b.Parent then b.Text = L("Execute") end
		if not ok then V.notify(raw(title), failMsg) end
	end)
end

function V.launchChat(b)
	V.launchRemote(b, "Vexro Chat", "VexroChat", "https://vexroscripts.com.tr/vexrochat.lua", "Couldn't launch chat. Check your connection and try again.")
end

function V.launchEmote(b)
	V.launchRemote(b, "Vexro Emote", "VexroEmote", "https://vexroscripts.com.tr/vexroemotes.luau", "Couldn't launch Vexro Emote. Check your connection and try again.")
end

function V.showCloudInfo()
	V.modal(raw("Vexro Cloud"), function(list)
		local body = label(list, "Vexro Cloud counts how many people use Vexro scripts. While this script runs it sends your Roblox user id and names, the game, the server id, your executor and the script version. Closing the script removes you from the count.", 14)
		body.Name = "CloudBody"; body.Size = UDim2.new(1, -8, 0, 76); body.AutomaticSize = Enum.AutomaticSize.Y; body.TextWrapped = true; body.TextTruncate = Enum.TextTruncate.None
		body.TextYAlignment = Enum.TextYAlignment.Top
	end, 390, 210)
end

-- "Vexro Cloud" settings row: check / cross, connection text and an info button
function V.cloudRow(p)
	local row = p:row(56)
	local title = label(row, raw("Vexro Cloud"), 14); title.Position = UDim2.fromOffset(14, 16); title.Size = UDim2.new(1, -330, 0, 24)
	V.rowIcon(row, "info")
	local info = button(row, "Info", function() V.showCloudInfo() end, 90)
	info.Name = "CloudInfo"; info.AnchorPoint = Vector2.new(1, 0.5); info.Position = UDim2.new(1, -12, 0.5, 0)
	local status = label(row, "", 12, true); status.Name = "CloudStatus"; status.TextXAlignment = Enum.TextXAlignment.Right
	status.AnchorPoint = Vector2.new(1, 0.5); status.Position = UDim2.new(1, -140, 0.5, 0); status.Size = UDim2.fromOffset(140, 20)
	local indicator = make("Frame", {Name = "CloudIndicator", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -116, 0.5, 0), Size = UDim2.fromOffset(14, 14)}, row)
	local checkMark = make("Frame", {Name = "Check", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false}, indicator)
	local crossMark = make("Frame", {Name = "Cross", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false}, indicator)
	local function line(parent, x, y, width, rotation)
		local l = make("Frame", {Name = "Line", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(width, 2), Rotation = rotation, BackgroundColor3 = T.dim, BorderSizePixel = 0}, parent)
		round(l, 2)
	end
	line(checkMark, 0, 8, 6, 45); line(checkMark, 4, 6, 11, -45)
	line(crossMark, 0, 6, 14, 45); line(crossMark, 0, 6, 14, -45)
	V.Tickers[#V.Tickers + 1] = function()
		if not status.Parent then return end
		local connected, offline = V.apiOk == true, V.apiOk == false
		status.Text = L(connected and "Connected" or (offline and "Offline" or "Connecting..."))
		status.TextColor3 = connected and T.good or T.dim
		checkMark.Visible, crossMark.Visible = connected, offline
		local color = connected and T.good or (offline and T.bad or T.dim)
		for _, mark in ipairs({checkMark, crossMark}) do
			for _, l in ipairs(mark:GetChildren()) do if l.Name == "Line" then l.BackgroundColor3 = color end end
		end
	end
end

-- ===============================================================
-- SETTINGS PAGE (the same on every script)
-- ===============================================================
function V.buildSettings(p)
	p:Section("Appearance")
	local nativeName = V.lang
	for _, o in ipairs(V.LanguageOptions) do if o[1] == V.lang then nativeName = o[2] end end
	local _, langBtn = p:Button("Language", raw(nativeName), function() V.openLanguagePicker(false) end, 180)
	langBtn.BackgroundColor3 = T.raised; round(langBtn, 12); stroke(langBtn, T.stroke, 0.35)
	V.rowIcon(langBtn.Parent, "128613818761320")
	local _, themeBtn = p:Button("Theme", raw(V.themeLabel(V.theme)), function() V.openThemePicker(false) end, 180)
	themeBtn.BackgroundColor3 = T.raised; round(themeBtn, 12); stroke(themeBtn, T.stroke, 0.35)
	V.rowIcon(themeBtn.Parent, "84339441643404")
	local sizeRow = p:row(56)
	local sizeTitle = label(sizeRow, "Interface size", 14); sizeTitle.Position = UDim2.fromOffset(14, 16); sizeTitle.Size = UDim2.new(1, -300, 0, 24)
	V.rowIcon(sizeRow, "qol")
	local sizeBox, sizePaint = V.segmented(sizeRow, V.SIZES, V.uiScale or 1, V.setInterfaceScale, 250)
	sizeBox.AnchorPoint = Vector2.new(1, 0.5); sizeBox.Position = UDim2.new(1, -12, 0.5, 0)
	V.sizePaint = sizePaint
	p:Section("Configs")
	local nameBox = p:Input("Config Name", "default", raw(V.cfgName))
	local function pickConfig()
		local names = V.configList()
		if #names == 0 then V.notify("No saved configs", "") return end
		V.modal("Existing Configs", function(list, close)
			for _, n in ipairs(names) do
				button(list, raw(n), function() nameBox.Text = n; close() end, 354).Size = UDim2.new(1, -8, 0, 36)
			end
		end, 390, 460)
	end
	p:Button("Existing Configs", "Choose", pickConfig)
	p:Button("Save Config", "Save", function()
		if V.saveConfig(nameBox.Text) then V.notify("Config saved", raw(V.cfgName)) end
	end)
	p:Button("Load Config", "Load", function()
		local n = nameBox.Text ~= "" and nameBox.Text or V.cfgName
		if V.loadConfig(n) then V.notify("Config loaded", raw(n)) end
	end)
	p:Button("Delete Config", "Delete", function()
		local n = nameBox.Text
		if n == "" then V.notify("Config name is empty", "") return end
		V.confirm(LF("Delete config '%s'?", n), function()
			if V.deleteConfig(n) then V.notify("Config deleted", raw(n)) else V.notify("Could not delete", "File missing or the executor does not support it") end
		end)
	end)
	p:Section("Behaviour")
	p:Toggle("autoLoadCfg", "Auto Load Config", V.getAutoLoad() ~= nil, function(on)
		if on then
			local n = nameBox.Text ~= "" and nameBox.Text or V.cfgName
			V.saveConfig(n); V.setAutoLoad(n)
			V.notify("Auto Load on", raw(n))
		else V.setAutoLoad(nil) end
	end)
	p:Toggle("autoSave", "Auto Save", false)
	p:Keybind("toggleKey", "Toggle Key", "RightControl")
	p:Info("Open or close the menu with the selected key. With Auto Save on, every change is written to the selected config.")
	p:Info("Right Shift also opens the menu. In first person the mouse is freed while the menu is open.")
	p:Section(raw("Vexro"))
	V.cloudRow(p)
	local chatRow, chatButton = p:Button(raw("Vexro Chat"), "Execute", function(b) V.launchChat(b) end, 130)
	chatButton.Name = "ExecuteChat"
	V.rowIcon(chatRow, "chat")
end

-- ===============================================================
-- ===============  SCRIPT AREA (edit this part)  ================
-- ===============================================================
-- Tabs: {id, title, subtitle, icon = "name"}. Keep "settings" as the last one.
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

-- Big header number (top right)
SCRIPT.metric = {caption = "PLAYERS", get = function()
	local ok, n = pcall(function() return #Players:GetPlayers() end)
	return tostring(ok and n or 0)
end}

-- Main action: accent button next to the search box + bottom dock. "flag" must be a Toggle key.
SCRIPT.main = {
	flag = "antiPlayerFlingOn", icon = "10734951367", title = "Shield", start = "Start", stop = "Stop",
	status = function(on) return on and "Active" or "Inactive" end,
	progress = function(on) return on and 1 or 0 end,
}

local function bhSvc(name)
	local ok, s = pcall(game.GetService, game, name)
	return ok and s or nil
end
local Lighting = bhSvc("Lighting")
local ReplicatedStorage = bhSvc("ReplicatedStorage")
local TeleportService = bhSvc("TeleportService")
local UserInputService = UIS or bhSvc("UserInputService")

-- Rows of the "Live Stats" side panel: {title, getter}
SCRIPT.stats = {
	{"Shield", function()
		local f = V.Flags :: any
		return (f.allProtectOn or f.antiPlayerFlingOn or f.antiVehFlingOn or f.antiBangOn or f.antiVoidOn) and "Active" or "Inactive"
	end},
	{"Target", function() local fn = (F :: any).targetLabel; return fn and fn() or "None" end},
	{"Players", function()
		local ok, n = pcall(function() return #Players:GetPlayers() end)
		return raw(tostring(ok and n or 0) .. "/32")
	end},
	{"Time", function()
		local ok, ct = pcall(function() return Lighting.ClockTime end)
		ct = ok and tonumber(ct) or 12
		local h = math.floor(ct) % 24
		local m = math.floor((ct - math.floor(ct)) * 60)
		return raw(string.format("%02d:%02d", h, m))
	end},
}

local S = {
	targetName = nil,
	waypoint = nil,
	origGravity = nil,
	origLighting = nil,
	origCameraSub = nil,
	origCollide = {},
	origScales = {},
	espObjects = {},
	animTracks = {},
	rainParts = {},
	rainFolder = nil,
	auraFolder = nil,
	auraOwner = nil,
	flyBV = nil,
	flyBG = nil,
	carFlyBV = nil,
	carFlyBG = nil,
	origSeatStats = {} :: any,
	lastCarSeat = nil :: any,
	lastCarSpeed = nil :: any,
	vehicles = nil,
	animPacks = nil,
	musics = nil,
	origWalkSpeed = 16,
	origJumpPower = 50,
	origHipHeight = nil :: any,
	hipDirty = false,
	tempAllowSit = false,
	allProtectBusy = false,
	bangCountering = false,
	lastBangCounter = 0,
	protectCols = {} :: any,
	protectAudio = {} :: any,
	protectBangHist = {} :: any,
	unbannedLots = {} :: any,
	lotBanConn = nil :: any,
	lastHouseLot = nil :: any,
	lastHouseCF = nil :: any,
	lastHouseAt = 0,
	banKeepCF = nil :: any,
	banKeepUntil = 0,
	banRespawnUntil = 0,
	lastBanToast = 0,
	jailBusy = false,
	lastLoopJail = 0,
	massBusy = false,
	massToken = 0,
	lastAudioSpam = 0,
	lastBombSpam = 0,
	lastDoorbellAll = 0,
	lastRpFlood = 0,
	lastChatSpam = 0,
	lastOpLoop = 0,
	lastPropChaos = 0,
	propChaosIdx = 0,
	opPreviewSound = nil :: any,
	bhAddedConn = nil :: any,
	bhParts = {} :: any,
	bhAnchor = nil :: any,
	bhAttach = nil :: any,
	doorConns = {} :: any,
	doorParts = {} :: any,
	doorAnchor = nil :: any,
	doorAttach = nil :: any,
	doorClickTarget = nil :: any,
	doorClickUntil = 0,
	flingBusy = false,
	ballFlingToken = 0,
	lastBallGive = 0,
	ballThrowUntil = 0,
	ballConns = {} :: any,
	ballHitAt = {} :: any,
	thrownBalls = {} :: any,
	lastSafeCF = nil,
	lastMimicId = nil,
	hubUsers = {} :: any,
	overheadTags = {} :: any,
	creatorShimmers = {} :: any,
	inputs = {},
}

local CREATOR_IDS = {[10873703171] = true, [3164346931] = true}

local LANDMARKS = {
	{name = "Fountain / Spawn", pos = Vector3.new(-3, 4, 2)},
	{name = "Hospital", wc = "001_Hospital", pos = Vector3.new(-70, 4, 358)},
	{name = "Town Hall", wc = "001_TownHall", pos = Vector3.new(-388, 12, -127)},
	{name = "School", wc = "NewBrookHighSchool", pos = Vector3.new(-294, 4, 212)},
	{name = "Airport", wc = "001_Airport", pos = Vector3.new(252, 4, 130)},
	{name = "Fire Department", wc = "003_FireDepartment", pos = Vector3.new(-445, 4, -77)},
	{name = "Church", wc = "002_Church", pos = Vector3.new(-66, 36, -210)},
	{name = "Yacht", wc = "001_Yacht", pos = Vector3.new(-98, 22, 882)},
	{name = "Bank", pos = Vector3.new(-4, 4, 240)},
	{name = "Police Station", pos = Vector3.new(-118, 4, 36)},
	{name = "Daycare", pos = Vector3.new(170, 4, 230)},
	{name = "Club Brooks", pos = Vector3.new(-148, 20, -135)},
	{name = "Grocery / Mall", pos = Vector3.new(112, 4, -142)},
	{name = "Gas Station", pos = Vector3.new(124, 4, -330)},
	{name = "Beach", pos = Vector3.new(330, 4, 1480)},
	{name = "Secret Base / Agency", pos = Vector3.new(190, -25, 220)},
	{name = "Criminal Base", pos = Vector3.new(-215, 4, 430)},
	{name = "Lake Campsite", pos = Vector3.new(-80, 20, 1080)},
	{name = "Motel", pos = Vector3.new(-540, 4, -225)},
	{name = "Mountain Peak", pos = Vector3.new(-260, 175, -510)},
}

local FALLBACK_VEHICLES = {
	{id = "CityCar", kind = "car"}, {id = "CityHatchback", kind = "car"}, {id = "2DoorCoupe", kind = "car"},
	{id = "4DoorJeep", kind = "car"}, {id = "Jeep", kind = "car"}, {id = "FiveDoorSUV", kind = "car"},
	{id = "Ferrari", kind = "car"}, {id = "Lambo", kind = "car"}, {id = "Bugatti", kind = "car"},
	{id = "Hypercar", kind = "car"}, {id = "CyberTruck", kind = "car"}, {id = "Ambulance", kind = "car"},
	{id = "FireTruck", kind = "car"}, {id = "Bus", kind = "car"}, {id = "CopSUV", kind = "car"},
	{id = "Motorcycle", kind = "car"}, {id = "Bike", kind = "nonmotor"}, {id = "Scooter", kind = "nonmotor"},
	{id = "SkateBoard", kind = "nonmotor"}, {id = "SpeedBoatFree", kind = "boat"}, {id = "Yacht", kind = "boat"},
	{id = "HelicopterRescue", kind = "air"}, {id = "Quadcopter", kind = "air"},
}

function F.getChar()
	local ch = player and player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local hrp = ch and (ch:FindFirstChild("HumanoidRootPart") or hum and hum.RootPart or ch.PrimaryPart)
	return ch, hum, hrp
end

function F.getRemote(folderName, remoteName)
	local rs = ReplicatedStorage or bhSvc("ReplicatedStorage")
	local f = rs and rs:FindFirstChild(folderName)
	return f and f:FindFirstChild(remoteName) or nil
end

function F.fireRE(name, ...)
	local r = F.getRemote("RE", name)
	if r and r:IsA("RemoteEvent") then
		local args = table.pack(...)
		return pcall(function() r:FireServer(table.unpack(args, 1, args.n)) end)
	end
	return false
end

function F.invokeRE(name, ...)
	local r = F.getRemote("RE", name)
	if r and r:IsA("RemoteFunction") then
		local args = table.pack(...)
		return pcall(function() return r:InvokeServer(table.unpack(args, 1, args.n)) end)
	end
	return false
end

function F.fireRem(name, ...)
	local r = F.getRemote("Remotes", name)
	if r and r:IsA("RemoteEvent") then
		local args = table.pack(...)
		return pcall(function() r:FireServer(table.unpack(args, 1, args.n)) end)
	end
	return false
end

function F.invokeRem(name, ...)
	local r = F.getRemote("Remotes", name)
	if r and r:IsA("RemoteFunction") then
		local args = table.pack(...)
		return pcall(function() return r:InvokeServer(table.unpack(args, 1, args.n)) end)
	end
	return false
end

local BRAND_RP_NAME = "\u{2605} Vexro Hub \u{2605}" -- ★ Vexro Hub ★
local BRAND_RP_BIO = "\u{2022} B\u{039E}ST BR\u{00D8}\u{00D8}KH\u{0394}V\u{039E}N SCRI\u{03A1}T \u{2022}" -- • BΞST BRØØKHΔVΞN SCRIΡT • (BMP safe)
function F.applyBrandingRP()
	if not V.alive then return end
	F.fireRE("1RPNam1eTex1t", "RolePlayName", BRAND_RP_NAME)
	F.fireRE("1RPNam1eColo1r", "PickingRPNameColor", Color3.fromRGB(16, 16, 20))
	task.wait(0.12)
	if not V.alive then return end
	F.fireRE("1RPNam1eTex1t", "RolePlayBio", BRAND_RP_BIO)
	F.fireRE("1RPNam1eColo1r", "PickingRPBioColor", Color3.fromRGB(160, 165, 175))
end

function F.getTarget()
	if not S.targetName then return nil end
	local p = Players:FindFirstChild(S.targetName)
	if p and p ~= player then return p end
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player and (pl.Name == S.targetName or pl.DisplayName == S.targetName) then
			S.targetName = pl.Name
			return pl
		end
	end
	return nil
end

function F.targetLabel()
	local t = F.getTarget()
	if not t then return "None" end
	return raw(t.DisplayName ~= t.Name and (t.DisplayName .. " (@" .. t.Name .. ")") or ("@" .. t.Name))
end

function F.getOccupiedSeat()
	local _, hum = F.getChar()
	local sp = hum and hum.SeatPart
	if sp and sp:IsA("BasePart") then return sp end
	return nil
end

function F.tpCF(cf)
	S.banKeepUntil = 0
	S.banRespawnUntil = 0
	local ch, hum, hrp = F.getChar()
	if not hrp then
		V.notify("Teleport Failed", "Character is not loaded yet.")
		return false
	end
	local seat = F.getOccupiedSeat()
	local vf = workspace:FindFirstChild("Vehicles")
	if seat and seat:IsA("VehicleSeat") and vf and seat:IsDescendantOf(vf) and seat.Parent and seat.Parent:IsA("Model") then
		pcall(function() seat.Parent:PivotTo(cf) end)
	else
		if hum and hum.SeatPart then pcall(function() hum.Sit = false end) end
		if ch then
			for _, d in ipairs(ch:GetDescendants()) do
				if (d:IsA("Weld") or d:IsA("WeldConstraint")) and d.Name == "SeatWeld" then pcall(function() d:Destroy() end) end
			end
		end
		pcall(function() hrp.AssemblyLinearVelocity = Vector3.zero; hrp.AssemblyAngularVelocity = Vector3.zero; hrp.CFrame = cf end)
	end
	return true
end

function F.getOwnVehicle()
	local seat = F.getOccupiedSeat()
	if seat then
		local m = seat:FindFirstAncestorOfClass("Model")
		if m then return m, seat end
	end
	local vf = workspace:FindFirstChild("Vehicles")
	if vf and player then
		local m = vf:FindFirstChild(player.Name .. "Car")
		if not m then
			for _, v in ipairs(vf:GetChildren()) do
				if v.Name:find(player.Name, 1, true) then m = v; break end
			end
		end
		if m then
			local vs = m:FindFirstChildWhichIsA("VehicleSeat", true)
			return m, vs
		end
	end
	return nil, nil
end

function F.openSearchModal(title, items, onPick)
	V.modal(title, function(list, close)
		local query = ""
		local box = Instance.new("TextBox")
		box.Name = "SearchFilter"
		box.Size = UDim2.new(1, -8, 0, 34)
		box.BackgroundColor3 = Color3.fromRGB(28, 30, 38)
		box.BorderSizePixel = 0
		box.Font = Enum.Font.Gotham
		box.TextSize = 13
		box.TextColor3 = Color3.fromRGB(240, 240, 245)
		box.PlaceholderColor3 = Color3.fromRGB(150, 155, 170)
		box.PlaceholderText = L("Search...")
		box.Text = ""
		box.ClearTextOnFocus = false
		box.LayoutOrder = 0
		box.Parent = list
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = box

		local rowButtons = {}
		local function render()
			for _, b in ipairs(rowButtons) do pcall(function() b:Destroy() end) end
			table.clear(rowButtons)
			local q = query:lower()
			local shown = 0
			for _, item in ipairs(items) do
				local labelStr = tostring(item.label or item.name or item.id or "")
				if q == "" or labelStr:lower():find(q, 1, true) then
					shown += 1
					if shown > 80 then break end
					local b = V.button(list, raw(labelStr), function()
						close()
						local ok = pcall(onPick, item)
						if not ok then V.notify("Action Failed", "Could not complete this action right now.") end
					end, 354)
					b.Size = UDim2.new(1, -8, 0, 36)
					b.LayoutOrder = shown
					rowButtons[#rowButtons + 1] = b
				end
			end
			if shown == 0 then
				local emptyBtn = V.button(list, "No matching results", function() end, 354)
				emptyBtn.Size = UDim2.new(1, -8, 0, 34)
				rowButtons[#rowButtons + 1] = emptyBtn
			end
		end
		box:GetPropertyChangedSignal("Text"):Connect(function()
			query = box.Text or ""
			render()
		end)
		render()
	end, 400, 470)
end

function F.pickPlayerModal(title, onPick)
	local items = {}
	local _, _, myHRP = F.getChar()
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			local phrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			local dist = (myHRP and phrp) and math.floor((myHRP.Position - phrp.Position).Magnitude) or nil
			local tag = (p.DisplayName ~= p.Name) and (p.DisplayName .. " (@" .. p.Name .. ")") or ("@" .. p.Name)
			if dist then tag = tag .. "  [" .. tostring(dist) .. "m]" end
			items[#items + 1] = {label = tag, player = p, name = p.Name}
		end
	end
	if #items == 0 then
		V.notify("No Players", "No other players are available right now.")
		return
	end
	F.openSearchModal(title, items, function(item) onPick(item.player) end)
end

function F.getClaimedLots()
	local lots = workspace:FindFirstChild("001_Lots")
	local claimed = {}
	if not lots then return claimed end
	for i, lot in ipairs(lots:GetChildren()) do
		local picked = lot:FindFirstChild("HousePickedByPlayer")
		if picked or (lot.Name ~= "For Sale" and lot.Name ~= "DontDelete") then
			local ownerName = lot.Name:gsub("House$", "")
			local isBanned = (lot:FindFirstChild("BannedBlock", true) ~= nil) or (lot:FindFirstChild("SoftBannedBlock", true) ~= nil)
			claimed[#claimed + 1] = {
				index = i,
				lot = lot,
				owner = ownerName,
				picked = picked,
				hm = picked and picked:FindFirstChild("HouseModel") or nil,
				banned = isBanned,
				pos = lot:GetPivot().Position,
				label = string.format("#%d  %s", i, ownerName),
			}
		end
	end
	return claimed
end

function F.getOwnHouse()
	if not player then return nil end
	local lots = workspace:FindFirstChild("001_Lots")
	if not lots then return nil end
	local lot = lots:FindFirstChild(player.Name .. "House")
	if lot then return lot end
	for _, c in ipairs(lots:GetChildren()) do
		if c.Name:find(player.Name, 1, true) then return c end
	end
	return nil
end

function F.clearEspByTag(kind)
	for i = #S.espObjects, 1, -1 do
		local rec = S.espObjects[i]
		if not kind or rec.kind == kind then
			pcall(function() if rec.hl and rec.hl.Parent then rec.hl:Destroy() end end)
			pcall(function() if rec.bb and rec.bb.Parent then rec.bb:Destroy() end end)
			table.remove(S.espObjects, i)
		end
	end
end

local function tagRoleForPlayer(pl)
	if not pl then return nil, false end
	local uid = pl.UserId
	if CREATOR_IDS[uid] then return "Creator", true end
	if pl == player or S.hubUsers[uid] then return "User", false end
	return nil, false
end

function F.clearOverheadTags()
	table.clear(S.creatorShimmers)
	for pl, bb in pairs(S.overheadTags) do
		pcall(function() if bb and bb.Parent then bb:Destroy() end end)
		S.overheadTags[pl] = nil
	end
	local ok, list = pcall(function() return Players:GetPlayers() end)
	for _, pl in ipairs((ok and type(list) == "table") and list or (player and {player} or {})) do
		local head = pl.Character and pl.Character:FindFirstChild("Head")
		local old = head and head:FindFirstChild("VexroOverheadTag")
		if old then pcall(function() old:Destroy() end) end
	end
end

local function makeSparkleStar(parent, dx, dy, phase)
	local holder = Instance.new("Frame")
	holder.Name = "Sparkle"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.new(0.5, dx, 0.5, dy)
	holder.Size = UDim2.fromOffset(10, 10)
	local sc = Instance.new("UIScale")
	sc.Scale = 0.6
	sc.Parent = holder
	local function bar(w, h)
		local f = Instance.new("Frame")
		f.BackgroundColor3 = Color3.fromRGB(255, 248, 190)
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(w, h)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = f
		f.Parent = holder
		return f
	end
	local hBar = bar(1, 0.24)
	local vBar = bar(0.24, 1)
	local core = Instance.new("Frame")
	core.BackgroundColor3 = Color3.new(1, 1, 1)
	core.BorderSizePixel = 0
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.fromScale(0.5, 0.5)
	core.Size = UDim2.fromOffset(3, 3)
	local cc = Instance.new("UICorner")
	cc.CornerRadius = UDim.new(1, 0)
	cc.Parent = core
	core.Parent = holder
	holder.Parent = parent
	return {holder = holder, scale = sc, parts = {hBar, vBar, core}, phase = phase}
end

local function applyRoleVisual(sub, isCreator)
	sub.Font = isCreator and Enum.Font.GothamBold or Enum.Font.GothamSemibold
	sub.TextSize = isCreator and 17 or 15
	sub.TextColor3 = isCreator and Color3.new(1, 1, 1) or Color3.fromRGB(215, 222, 235)
	local ss = sub:FindFirstChildOfClass("UIStroke")
	if ss then
		ss.Color = isCreator and Color3.fromRGB(62, 36, 0) or Color3.fromRGB(0, 0, 0)
		ss.Thickness = isCreator and 1.8 or 1.5
	end
	for _, ch in ipairs(sub:GetChildren()) do
		if ch.Name == "CreatorShimmer" or ch.Name == "Sparkle" then ch:Destroy() end
	end
	if not isCreator then
		S.creatorShimmers[sub] = nil
		return
	end
	local grad = Instance.new("UIGradient")
	grad.Name = "CreatorShimmer"
	grad.Rotation = 15
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(218, 150, 20)),
		ColorSequenceKeypoint.new(0.32, Color3.fromRGB(255, 212, 58)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 252, 220)),
		ColorSequenceKeypoint.new(0.68, Color3.fromRGB(255, 212, 58)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(218, 150, 20)),
	})
	grad.Parent = sub
	local stars = {
		makeSparkleStar(sub, -44, -4, 0),
		makeSparkleStar(sub, 44, -5, 2.1),
		makeSparkleStar(sub, 34, 7, 4.2),
	}
	S.creatorShimmers[sub] = {grad = grad, stars = stars, stroke = ss}
end

function F.tickCreatorShimmer()
	if not V.alive then return end
	local t = os.clock()
	for sub, rec in pairs(S.creatorShimmers) do
		if not sub or not sub.Parent then
			S.creatorShimmers[sub] = nil
		else
			if rec.grad and rec.grad.Parent then
				local cycle = (t * 0.85) % 2.2
				local sweep = math.clamp(cycle * 1.4 - 1.1, -1.1, 1.1)
				rec.grad.Offset = Vector2.new(sweep, 0)
			end
			if rec.stroke and rec.stroke.Parent then
				local glow = 0.5 + 0.5 * math.sin(t * 3.5)
				rec.stroke.Color = Color3.fromRGB(58 + math.floor(glow * 34), 34 + math.floor(glow * 24), math.floor(glow * 8))
			end
			for _, st in ipairs(rec.stars or {}) do
				if st.holder and st.holder.Parent then
					local pulse = math.max(0, math.sin(t * 3.8 + st.phase))
					local k = pulse * pulse
					st.scale.Scale = 0.3 + k * 0.85
					st.holder.Rotation = (t * 35 + st.phase * 25) % 90
					local tr = 1 - (0.15 + k * 0.85)
					for _, pt in ipairs(st.parts) do pt.BackgroundTransparency = tr end
				end
			end
		end
	end
end

function F.syncOverheadTags()
	if not V.alive then return end
	local ok, list = pcall(function() return Players:GetPlayers() end)
	local players = (ok and type(list) == "table") and list or (player and {player} or {})
	local seen = {}
	for _, pl in ipairs(players) do
		local role, isCreator = tagRoleForPlayer(pl)
		local head = pl.Character and pl.Character:FindFirstChild("Head")
		if role and head then
			seen[pl] = true
			local bb = S.overheadTags[pl]
			if not bb or not bb.Parent or bb.Parent ~= head or bb.Adornee ~= head then
				if bb then pcall(function() bb:Destroy() end) end
				local old = head:FindFirstChild("VexroOverheadTag")
				if old then pcall(function() old:Destroy() end) end
				bb = Instance.new("BillboardGui")
				bb.Name = "VexroOverheadTag"
				bb.Size = UDim2.fromOffset(230, 96)
				bb.StudsOffset = Vector3.new(0, 3.35, 0)
				bb.MaxDistance = 150
				bb.AlwaysOnTop = false
				bb.ResetOnSpawn = false
				bb.LightInfluence = 0
				bb.ClipsDescendants = false
				bb.Adornee = head

				local badge = Instance.new("Frame")
				badge.Name = "Logo"
				badge.AnchorPoint = Vector2.new(0.5, 0)
				badge.Position = UDim2.new(0.5, 0, 0, 0)
				badge.Size = UDim2.fromOffset(38, 38)
				badge.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
				badge.BorderSizePixel = 0
				local bc = Instance.new("UICorner")
				bc.CornerRadius = UDim.new(0, 11)
				bc.Parent = badge
				local bs = Instance.new("UIStroke")
				bs.Color = Color3.fromRGB(58, 58, 58)
				bs.Thickness = 1.2
				bs.Parent = badge
				local bTxt = Instance.new("TextLabel")
				bTxt.Name = "Mark"
				bTxt.BackgroundTransparency = 1
				bTxt.Size = UDim2.fromScale(1, 1)
				bTxt.Font = Enum.Font.GothamBold
				bTxt.TextSize = 20
				bTxt.TextColor3 = Color3.new(1, 1, 1)
				bTxt.Text = raw("V")
				bTxt.Parent = badge
				if V.icon then
					local openLogo = SCRIPT.openIcon or "open"
					local bImg = V.icon(badge, openLogo, SCRIPT.openIcon and 25 or 36, Color3.new(1, 1, 1), function()
						if bTxt.Parent then bTxt.Visible = false end
					end)
					bImg.AnchorPoint = Vector2.new(0.5, 0.5)
					bImg.Position = UDim2.fromScale(0.5, 0.5)
					bImg.ZIndex = 3
				end
				badge.Parent = bb

				local top = Instance.new("TextLabel")
				top.Name = "Title"
				top.BackgroundTransparency = 1
				top.Size = UDim2.new(1, 0, 0, 26)
				top.Position = UDim2.fromOffset(0, 42)
				top.Font = Enum.Font.GothamBold
				top.TextSize = 20
				top.TextColor3 = Color3.fromRGB(255, 255, 255)
				top.Text = raw("Vexro Hub")
				local ts = Instance.new("UIStroke")
				ts.Color = Color3.fromRGB(0, 0, 0)
				ts.Thickness = 1.8
				ts.Parent = top
				top.Parent = bb

				local sub = Instance.new("TextLabel")
				sub.Name = "Role"
				sub.BackgroundTransparency = 1
				sub.Size = UDim2.new(1, 0, 0, 24)
				sub.Position = UDim2.fromOffset(0, 69)
				sub.Text = raw(role)
				sub:SetAttribute("IsCreator", isCreator)
				local ss = Instance.new("UIStroke")
				ss.Color = Color3.fromRGB(0, 0, 0)
				ss.Thickness = 1.5
				ss.Parent = sub
				applyRoleVisual(sub, isCreator)
				sub.Parent = bb

				bb.Parent = head
				S.overheadTags[pl] = bb
			else
				local sub = bb:FindFirstChild("Role")
				if sub and sub:IsA("TextLabel") then
					local wasCreator = sub:GetAttribute("IsCreator") == true
					sub.Text = raw(role)
					if wasCreator ~= isCreator then
						sub:SetAttribute("IsCreator", isCreator)
						applyRoleVisual(sub, isCreator)
					end
				end
			end
		end
	end
	for pl, bb in pairs(S.overheadTags) do
		if not seen[pl] or not pl.Parent then
			pcall(function() if bb and bb.Parent then bb:Destroy() end end)
			S.overheadTags[pl] = nil
		end
	end
end

function V.onHubUsers(list)
	if type(list) ~= "table" then return end
	local nextMap = {}
	for _, entry in ipairs(list) do
		local uid = type(entry) == "table" and tonumber(entry.userId)
		if uid and uid > 0 then
			nextMap[uid] = tostring(entry.script or "hub")
		end
	end
	S.hubUsers = nextMap
	if V.alive then pcall(F.syncOverheadTags) end
end

function F.syncPlayerEsp()
	if not V.Flags.playerEspOn then F.clearEspByTag("player"); return end
	local active = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p.Character then active[p.Character] = p end
	end
	for i = #S.espObjects, 1, -1 do
		local rec = S.espObjects[i]
		if rec.kind == "player" and (not rec.target or not rec.target.Parent or not active[rec.target]) then
			pcall(function() rec.hl:Destroy() end); pcall(function() rec.bb:Destroy() end)
			table.remove(S.espObjects, i)
		end
	end
	local existing = {}
	for _, rec in ipairs(S.espObjects) do if rec.kind == "player" and rec.target then existing[rec.target] = rec end end
	local _, _, myHRP = F.getChar()
	for char, p in pairs(active) do
		local head = char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart")
		local dist = (myHRP and head) and math.floor((myHRP.Position - head.Position).Magnitude) or 0
		local rec = existing[char]
		if not rec and head then
			local hl = Instance.new("Highlight"); hl.Name = "VexroESP"; hl.FillColor = Color3.fromRGB(90, 175, 255); hl.OutlineColor = Color3.new(1, 1, 1); hl.FillTransparency = 0.65; hl.OutlineTransparency = 0.1; hl.Adornee = char; hl.Parent = char
			local bb = Instance.new("BillboardGui"); bb.Name = "VexroESP"; bb.Size = UDim2.fromOffset(140, 34); bb.StudsOffset = Vector3.new(0, 2.6, 0); bb.AlwaysOnTop = true; bb.Adornee = head; bb.Parent = head
			local tl = Instance.new("TextLabel"); tl.Name = "Txt"; tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Font = Enum.Font.GothamBold; tl.TextSize = 12; tl.TextColor3 = Color3.new(1, 1, 1); tl.TextStrokeTransparency = 0.35; tl.Parent = bb
			rec = {kind = "player", target = char, hl = hl, bb = bb, tl = tl}
			S.espObjects[#S.espObjects + 1] = rec
		end
		if rec and rec.tl then rec.tl.Text = string.format("%s [%dm]", p.DisplayName, dist) end
	end
end

function F.syncHouseEsp()
	if not V.Flags.houseEspOn then F.clearEspByTag("house"); return end
	local claimed = F.getClaimedLots()
	local active = {}
	for _, c in ipairs(claimed) do active[c.lot] = c end
	for i = #S.espObjects, 1, -1 do
		local rec = S.espObjects[i]
		if rec.kind == "house" and (not rec.target or not rec.target.Parent or not active[rec.target]) then
			pcall(function() rec.hl:Destroy() end); pcall(function() rec.bb:Destroy() end)
			table.remove(S.espObjects, i)
		end
	end
	local existing = {}
	for _, rec in ipairs(S.espObjects) do if rec.kind == "house" and rec.target then existing[rec.target] = rec end end
	local _, _, myHRP = F.getChar()
	for lot, info in pairs(active) do
		local adornee = info.hm or lot
		local part = adornee:FindFirstChildWhichIsA("BasePart", true)
		local dist = myHRP and math.floor((myHRP.Position - info.pos).Magnitude) or 0
		local rec = existing[lot]
		if not rec and part then
			local hl = Instance.new("Highlight"); hl.Name = "VexroESP"; hl.FillColor = Color3.fromRGB(255, 190, 85); hl.OutlineColor = Color3.fromRGB(255, 240, 180); hl.FillTransparency = 0.72; hl.OutlineTransparency = 0.15; hl.Adornee = adornee; hl.Parent = adornee
			local bb = Instance.new("BillboardGui"); bb.Name = "VexroESP"; bb.Size = UDim2.fromOffset(170, 34); bb.StudsOffset = Vector3.new(0, 14, 0); bb.AlwaysOnTop = true; bb.Adornee = part; bb.Parent = part
			local tl = Instance.new("TextLabel"); tl.Name = "Txt"; tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Font = Enum.Font.GothamBold; tl.TextSize = 12; tl.TextColor3 = Color3.fromRGB(255, 230, 150); tl.TextStrokeTransparency = 0.35; tl.Parent = bb
			rec = {kind = "house", target = lot, hl = hl, bb = bb, tl = tl, info = info}
			S.espObjects[#S.espObjects + 1] = rec
		end
		if rec and rec.tl then rec.tl.Text = string.format("#%d %s [%dm]", info.index, info.owner, dist) end
	end
end

function F.applyLighting()
	if not Lighting then return end
	if not S.origLighting then
		S.origLighting = {
			ClockTime = Lighting.ClockTime, Brightness = Lighting.Brightness, GlobalShadows = Lighting.GlobalShadows,
			FogEnd = Lighting.FogEnd, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
		}
	end
	local mode = V.Flags.dayNightMode or "default"
	if V.Flags.customTimeOn then Lighting.ClockTime = tonumber(V.Flags.timeVal) or 14
	elseif mode == "day" then Lighting.ClockTime = 14
	elseif mode == "sunset" then Lighting.ClockTime = 18.2
	elseif mode == "night" then Lighting.ClockTime = 0 end
	if V.Flags.fullbrightOn then
		Lighting.Brightness = 2; Lighting.GlobalShadows = false; Lighting.FogEnd = 100000
		Lighting.Ambient = Color3.fromRGB(178, 178, 178); Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
	elseif not V.Flags.customTimeOn and mode == "default" and S.origLighting then
		Lighting.Brightness = S.origLighting.Brightness; Lighting.GlobalShadows = S.origLighting.GlobalShadows
		Lighting.FogEnd = S.origLighting.FogEnd; Lighting.Ambient = S.origLighting.Ambient; Lighting.OutdoorAmbient = S.origLighting.OutdoorAmbient
	end
end

function F.restoreLighting()
	if Lighting and S.origLighting then
		pcall(function() for k, v in pairs(S.origLighting) do Lighting[k] = v end end)
	end
end

function F.copyOutfitFrom(target)
	if not target or not target.Character then V.notify("Copy Failed", "Target character is not loaded."); return end
	local tHum = target.Character:FindFirstChildOfClass("Humanoid")
	if not tHum then V.notify("Copy Failed", "Target humanoid was not found."); return end
	local okD, desc = pcall(function() return tHum:GetAppliedDescription() end)
	if not okD or not desc then V.notify("Copy Failed", "Could not read target avatar description."); return end
	V.notify("Copying Outfit", LF("Applying outfit from %s...", target.DisplayName))
	task.spawn(function()
		F.fireRem("RemoveAllAssets"); task.wait(0.25)
		pcall(function() F.invokeRem("ChangeCharacterBody", {desc.Torso, desc.RightArm, desc.LeftArm, desc.RightLeg, desc.LeftLeg, desc.Head}) end)
		task.wait(0.15)
		F.fireRem("ChangeBodyColor", desc.HeadColor)
		if desc.Shirt and desc.Shirt > 0 then pcall(F.invokeRem, "WearShirt", desc.Shirt) end
		if desc.Pants and desc.Pants > 0 then pcall(F.invokeRem, "WearPants", desc.Pants) end
		if desc.Face and desc.Face > 0 then pcall(F.invokeRem, "Wear", desc.Face) end
		local okAcc, accList = pcall(function() return desc:GetAccessories(true) end)
		if okAcc and type(accList) == "table" then
			for _, a in ipairs(accList) do
				if a.AssetId and a.AssetId > 0 then pcall(F.invokeRem, "Wear", a.AssetId); task.wait(0.08) end
			end
		end
		V.notify("Outfit Copied", LF("Copied appearance from %s.", target.DisplayName))
	end)
end

function F.readSavedOutfits()
	if type(isfile) ~= "function" or type(readfile) ~= "function" then return {} end
	local path = SCRIPT.folder .. "/outfits.json"
	if not isfile(path) then return {} end
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
	return (ok and type(data) == "table") and data or {}
end

function F.writeSavedOutfits(tbl)
	if type(writefile) ~= "function" then return false end
	if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(SCRIPT.folder) then pcall(makefolder, SCRIPT.folder) end
	return pcall(function() writefile(SCRIPT.folder .. "/outfits.json", HttpService:JSONEncode(tbl)) end)
end

function F.saveCurrentOutfit(name)
	name = (name and name ~= "" and name or LF("Outfit %s", os.date("%H:%M"))):gsub("[|\r\n]", "")
	local _, hum = F.getChar()
	local desc = hum and hum:GetAppliedDescription()
	if not desc then V.notify("Save Failed", "Your character is not ready yet."); return end
	local accs = {}
	local okAcc, accList = pcall(function() return desc:GetAccessories(true) end)
	if okAcc and type(accList) == "table" then
		for _, a in ipairs(accList) do if a.AssetId and a.AssetId > 0 then accs[#accs + 1] = a.AssetId end end
	end
	local outfits = F.readSavedOutfits()
	outfits[#outfits + 1] = {
		name = name, shirt = desc.Shirt, pants = desc.Pants, face = desc.Face,
		body = {desc.Torso, desc.RightArm, desc.LeftArm, desc.RightLeg, desc.LeftLeg, desc.Head},
		color = {math.floor(desc.HeadColor.R * 255), math.floor(desc.HeadColor.G * 255), math.floor(desc.HeadColor.B * 255)},
		accessories = accs,
	}
	if F.writeSavedOutfits(outfits) then V.notify("Outfit Saved", LF("Saved outfit: %s", name))
	else V.notify("Save Failed", "Your executor does not support saving files.") end
end

function F.applySavedOutfit(entry)
	task.spawn(function()
		F.fireRem("RemoveAllAssets"); task.wait(0.25)
		if entry.body then pcall(F.invokeRem, "ChangeCharacterBody", entry.body) end
		if entry.color then F.fireRem("ChangeBodyColor", Color3.fromRGB(entry.color[1] or 255, entry.color[2] or 204, entry.color[3] or 153)) end
		if entry.shirt and entry.shirt > 0 then pcall(F.invokeRem, "WearShirt", entry.shirt) end
		if entry.pants and entry.pants > 0 then pcall(F.invokeRem, "WearPants", entry.pants) end
		if entry.face and entry.face > 0 then pcall(F.invokeRem, "Wear", entry.face) end
		for _, id in ipairs(entry.accessories or {}) do pcall(F.invokeRem, "Wear", id); task.wait(0.08) end
		V.notify("Outfit Loaded", LF("Equipped saved outfit: %s", entry.name or L("Outfit")))
	end)
end

function F.applyLocalAnimPack(pack)
	local ch, hum = F.getChar()
	local anim = ch and ch:FindFirstChild("Animate")
	if not anim then return false end
	local map = {idle = pack.Idle, walk = pack.Walk, run = pack.Run, jump = pack.Jump, fall = pack.Fall, climb = pack.Climb, swim = pack.Swim}
	for folderName, id in pairs(map) do
		if id and tonumber(id) then
			local f = anim:FindFirstChild(folderName)
			if f then
				for _, a in ipairs(f:GetChildren()) do
					if a:IsA("Animation") then a.AnimationId = "rbxassetid://" .. tostring(id) end
				end
			end
		end
	end
	if hum then pcall(function() hum:ChangeState(Enum.HumanoidStateType.Landed) end) end
	return true
end

function F.ensureAura()
	local ch, _, hrp = F.getChar()
	local mode = V.Flags.auraMode or "none"
	if not V.Flags.auraOn or mode == "none" or not ch or not hrp then
		if S.auraFolder then pcall(function() S.auraFolder:Destroy() end); S.auraFolder = nil end
		S.auraOwner = nil
		return
	end
	if S.auraOwner ~= hrp or not S.auraFolder or not S.auraFolder.Parent then
		if S.auraFolder then pcall(function() S.auraFolder:Destroy() end) end
		local folder = Instance.new("Folder"); folder.Name = "VexroAura"; folder.Parent = hrp
		S.auraFolder = folder; S.auraOwner = hrp
	end
	if S.auraFolder:GetAttribute("Mode") == mode then return end
	S.auraFolder:ClearAllChildren(); S.auraFolder:SetAttribute("Mode", mode)
	if mode == "fire" or mode == "radioactive" then
		local fire = Instance.new("Fire"); fire.Size = 7; fire.Heat = 6
		fire.Color = mode == "radioactive" and Color3.fromRGB(70, 255, 90) or Color3.fromRGB(255, 130, 35)
		fire.SecondaryColor = mode == "radioactive" and Color3.fromRGB(20, 120, 30) or Color3.fromRGB(255, 40, 10)
		fire.Parent = S.auraFolder
	elseif mode == "smoke" then
		local sm = Instance.new("Smoke"); sm.Size = 3; sm.Opacity = 0.55; sm.RiseVelocity = 4
		sm.Color = Color3.fromRGB(160, 175, 210); sm.Parent = S.auraFolder
	elseif mode == "halo" then
		local head = ch:FindFirstChild("Head") or hrp
		local ring = Instance.new("Part"); ring.Name = "VexroHalo"; ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon; ring.Color = Color3.fromRGB(255, 230, 120); ring.Size = Vector3.new(0.18, 2.3, 2.3)
		ring.CanCollide = false; ring.Massless = true
		ring.CFrame = head.CFrame * CFrame.new(0, 1.35, 0) * CFrame.Angles(0, 0, math.rad(90)); ring.Parent = S.auraFolder
		local weld = Instance.new("WeldConstraint"); weld.Part0 = head; weld.Part1 = ring; weld.Parent = ring
	end
end

local JAIL_ROOMS = {
	policeBox = {pos = Vector3.new(-115.0, 19.2, 35.0), busPos = Vector3.new(-115.0, 18.8, 35.0)},
	gravityRoom = {pos = Vector3.new(-57.2, -27.0, 109.7), busPos = Vector3.new(-57.2, -27.5, 109.7)},
}

function F.getJailRoom()
	return JAIL_ROOMS[V.Flags.jailRoom or "gravityRoom"] or JAIL_ROOMS.gravityRoom
end

function F.collectMassTargets(skipSeated, skipJailed)
	local out, skipped = {}, 0
	local jrPos = skipJailed and F.getJailRoom().pos or nil
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player and pl.Character then
			local tHRP = pl.Character:FindFirstChild("HumanoidRootPart")
			local tHum = pl.Character:FindFirstChildOfClass("Humanoid")
			if tHRP and tHum and tHum.Health > 0 and tHRP.Position.Y > -120 then
				if jrPos and (tHRP.Position - jrPos).Magnitude <= 18 then
					skipped += 1
				elseif skipSeated and (tHum.Sit or tHum.SeatPart) then
					skipped += 1
				else
					out[#out + 1] = pl
				end
			end
		end
	end
	return out, skipped
end

function F.stopMassAction(silent)
	S.massToken += 1
	S.massBusy = false
	S.jailBusy = false
	if not silent then V.notify("Mass Action", "Mass action stopped.") end
end

function F.chaseWithCouch(myHRP, tHRP, tHum, seats, holdBV, maxWait, abortFn)
	local startAt = os.clock()
	local stepIdx = 0
	local function satOnCouch()
		if not tHum.SeatPart then return false end
		for _, st in ipairs(seats) do
			if tHum.SeatPart == st then return true end
		end
		return false
	end
	while V.alive and not satOnCouch() and os.clock() - startAt < maxWait and tHRP.Parent and myHRP.Parent do
		if abortFn and abortFn() then break end
		if tHum.Health <= 0 or (tHum.Sit and not satOnCouch()) then break end
		stepIdx += 1
		local seat = seats[((stepIdx - 1) % math.max(#seats, 1)) + 1]
		local liveRel = (seat and seat.Parent) and (seat.Position - myHRP.Position) or Vector3.new(-1.1, 3.2, -1.3)
		local vel = tHRP.AssemblyLinearVelocity
		local lead = 0.06 + 0.34 * (0.5 + 0.5 * math.sin(stepIdx * 0.55))
		local yOff = -0.65 + 0.95 * (0.5 + 0.5 * math.cos(stepIdx * 0.7))
		local pred = tHRP.Position + Vector3.new(vel.X * lead, math.clamp(vel.Y * 0.16, -4, 4) + yOff, vel.Z * lead)
		myHRP.CFrame = CFrame.new(pred - liveRel)
		myHRP.AssemblyLinearVelocity = Vector3.new(vel.X, math.clamp(vel.Y, -35, 35), vel.Z)
		if holdBV then holdBV.Velocity = myHRP.AssemblyLinearVelocity end
		myHRP.AssemblyAngularVelocity = Vector3.zero
		if type(firetouchinterest) == "function" then
			for _, st in ipairs(seats) do
				if st.Parent then
					pcall(firetouchinterest, st, tHRP, 0)
					pcall(firetouchinterest, st, tHRP, 1)
				end
			end
		end
		task.wait()
	end
	return satOnCouch()
end

function F.couchAction(mode)
	local target = F.getTarget()
	if not target or not target.Character then V.notify("No Target", "Select a target player in the Troll tab first."); return end
	local tHRP = target.Character:FindFirstChild("HumanoidRootPart")
	local tHum = target.Character:FindFirstChildOfClass("Humanoid")
	local ch, hum, myHRP = F.getChar()
	if not tHRP or not tHum or not ch or not hum or not myHRP then V.notify("Action Failed", "Characters are not ready."); return end
	if tHum.Sit or tHum.SeatPart then
		V.notify("Target Seated", "Target is sitting right now. Couch and Bus cannot grab seated players.")
		return
	end
	task.spawn(function()
		if mode == "jail" then S.jailBusy = true end
		local savedCF = myHRP.CFrame
		local savedAntiSit = V.Flags.antiSitOn
		F.fireRE("1Clea1rTool1s", "ClearAllTools"); task.wait(0.15)
		F.invokeRE("1Too1l", "PickingTools", "Couch"); task.wait(0.35)
		local bp = player:FindFirstChildOfClass("Backpack")
		local couch = ch:FindFirstChild("Couch") or (bp and bp:FindFirstChild("Couch"))
		if not couch then S.jailBusy = false; V.notify("Action Failed", "Could not equip Couch tool."); return end
		couch.Parent = ch
		pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
		hum.Sit = false
		local noColState = {}
		for _, p in ipairs(ch:GetDescendants()) do
			if p:IsA("BasePart") then noColState[p] = p.CanCollide; p.CanCollide = false end
		end
		local holdBV = Instance.new("BodyVelocity")
		holdBV.Name = "VexroCouchHold"
		holdBV.MaxForce = Vector3.new(1e7, 1e7, 1e7)
		holdBV.Velocity = Vector3.zero
		holdBV.Parent = myHRP
		local cam = workspace.CurrentCamera
		if cam then pcall(function() cam.CameraSubject = tHum end) end
		myHRP.CFrame = CFrame.new(myHRP.Position)
		task.wait()
		local seats = {}
		for _, d in ipairs(couch:GetDescendants()) do
			if d:IsA("Seat") then seats[#seats + 1] = d end
		end
		if #seats == 0 then
			local fb = couch:FindFirstChildWhichIsA("Seat", true)
			if fb then seats[1] = fb end
		end
		local grabbed = F.chaseWithCouch(myHRP, tHRP, tHum, seats, holdBV, 6.5)
		pcall(function() holdBV:Destroy() end)
		if grabbed then
			if mode == "kill" then
				myHRP.CFrame = CFrame.new(265, -450, -60)
				task.wait(0.45)
			elseif mode == "jail" then
				local jr = F.getJailRoom()
				myHRP.AssemblyLinearVelocity = Vector3.zero
				myHRP.AssemblyAngularVelocity = Vector3.zero
				myHRP.CFrame = CFrame.new(jr.pos)
				task.wait(0.55)
			else
				myHRP.CFrame = savedCF
				task.wait(0.3)
			end
		end
		if couch.Parent == ch and bp then couch.Parent = bp end
		F.fireRE("1Clea1rTool1s", "ClearAllTools"); task.wait(0.1)
		for p, oldCol in pairs(noColState) do if p and p.Parent then pcall(function() p.CanCollide = oldCol end) end end
		if not savedAntiSit and not V.Flags.antiForceSitOn then
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
		end
		if cam and hum.Parent then pcall(function() cam.CameraSubject = hum end) end
		if myHRP.Parent then
			myHRP.AssemblyLinearVelocity = Vector3.zero
			myHRP.CFrame = savedCF
		end
		S.jailBusy = false
		if grabbed then
			local doneMsg = mode == "kill" and "Couch void action finished." or (mode == "jail" and "Target jailed in sealed room." or "Target brought to your position.")
			V.notify("Done", doneMsg)
		else
			V.notify("Grab Failed", "Target avoided the seat (try Fling or Car Attack).")
		end
	end)
end

function F.couchBatch(mode, quiet)
	local ch, hum, myHRP = F.getChar()
	if not ch or not hum or not myHRP then if not quiet then V.notify("Action Failed", "Characters are not ready.") end; return end
	local targets, skipped = F.collectMassTargets(true, mode == "jail")
	if #targets == 0 then if not quiet then V.notify("Mass Action", "No eligible players found.") end; return end
	S.massToken += 1
	local tok = S.massToken
	S.massBusy = true
	if mode == "jail" then S.jailBusy = true end
	if not quiet then
		local title = mode == "jail" and "Jail All" or (mode == "bring" and "Bring All" or "Kill All")
		local msgFmt = mode == "jail" and "Running Jail All on %d players..." or (mode == "bring" and "Running Bring All on %d players..." or "Running Kill All on %d players...")
		V.notify(title, LF(msgFmt, #targets))
	end
	task.spawn(function()
		local savedCF = myHRP.CFrame
		local savedAntiSit = V.Flags.antiSitOn
		local grabbedCount = 0
		F.fireRE("1Clea1rTool1s", "ClearAllTools"); task.wait(0.15)
		F.invokeRE("1Too1l", "PickingTools", "Couch"); task.wait(0.35)
		local bp = player:FindFirstChildOfClass("Backpack")
		local couch = ch:FindFirstChild("Couch") or (bp and bp:FindFirstChild("Couch"))
		if not couch or S.massToken ~= tok then
			if S.massToken == tok then S.massBusy = false; S.jailBusy = false end
			if not quiet then V.notify("Action Failed", "Could not equip Couch tool.") end
			return
		end
		local noColState = {}
		for _, p in ipairs(ch:GetDescendants()) do
			if p:IsA("BasePart") then noColState[p] = p.CanCollide; p.CanCollide = false end
		end
		local holdBV = Instance.new("BodyVelocity")
		holdBV.Name = "VexroCouchHold"
		holdBV.MaxForce = Vector3.new(1e7, 1e7, 1e7)
		holdBV.Velocity = Vector3.zero
		holdBV.Parent = myHRP
		local function abortFn() return S.massToken ~= tok end
		local dropCF = mode == "jail" and CFrame.new(F.getJailRoom().pos) or (mode == "bring" and savedCF or CFrame.new(265, -450, -60))
		for _, target in ipairs(targets) do
			if not V.alive or abortFn() or not myHRP.Parent then break end
			local tChar = target.Character
			local tHRP = tChar and tChar:FindFirstChild("HumanoidRootPart")
			local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
			if tHRP and tHum and tHum.Health > 0 and not (tHum.Sit or tHum.SeatPart) then
				if not couch or not couch.Parent then
					F.invokeRE("1Too1l", "PickingTools", "Couch"); task.wait(0.3)
					couch = ch:FindFirstChild("Couch") or (bp and bp:FindFirstChild("Couch"))
				end
				if not couch then break end
				couch.Parent = ch
				pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
				hum.Sit = false
				local seats = {}
				for _, d in ipairs(couch:GetDescendants()) do if d:IsA("Seat") then seats[#seats + 1] = d end end
				if #seats == 0 then local fb = couch:FindFirstChildWhichIsA("Seat", true); if fb then seats[1] = fb end end
				local okGrab = F.chaseWithCouch(myHRP, tHRP, tHum, seats, holdBV, 3.2, abortFn)
				if okGrab and not abortFn() then
					grabbedCount += 1
					myHRP.AssemblyLinearVelocity = Vector3.zero
					myHRP.AssemblyAngularVelocity = Vector3.zero
					holdBV.Velocity = Vector3.zero
					myHRP.CFrame = dropCF
					task.wait(mode == "jail" and 0.48 or 0.36)
					if bp and couch.Parent == ch then couch.Parent = bp end
					task.wait(0.14)
				else
					skipped += 1
				end
			else
				skipped += 1
			end
		end
		pcall(function() holdBV:Destroy() end)
		if couch and couch.Parent == ch and bp then couch.Parent = bp end
		F.fireRE("1Clea1rTool1s", "ClearAllTools"); task.wait(0.1)
		for p, oldCol in pairs(noColState) do if p and p.Parent then pcall(function() p.CanCollide = oldCol end) end end
		if not savedAntiSit and not V.Flags.antiForceSitOn then
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
		end
		if myHRP.Parent then myHRP.AssemblyLinearVelocity = Vector3.zero; myHRP.AssemblyAngularVelocity = Vector3.zero; myHRP.CFrame = savedCF end
		if S.massToken == tok then S.massBusy = false; S.jailBusy = false end
		if not quiet then V.notify("Done", LF("Mass result: %d acted, %d skipped.", grabbedCount, skipped)) end
	end)
end

local SEA_LOOK = Vector3.new(0, 0, 1)
local VEH_SPAWN_PAD = CFrame.new(1255.34, 53.5, 1178.96, -1, 0, 0, 0, 1, 0, 0, 0, -1)

function F.ensureAndSitVehicle(vehicleId, forcePad)
	local ch, hum, myHRP = F.getChar()
	if not ch or not hum or not myHRP then return nil, nil, false end
	S.tempAllowSit = true
	local car, seat = F.getOwnVehicle()
	local needSpawn = (not car or not car.Parent or not seat)
	if forcePad and (not seat or hum.SeatPart ~= seat) then needSpawn = true end
	if vehicleId and car then
		local uid = tostring(car:GetAttribute("VehicleUuid") or car.Name)
		if not uid:find(vehicleId, 1, true) then needSpawn = true end
	end
	if needSpawn then
		local oldCar = car
		pcall(function() hum.Sit = false end)
		myHRP.AssemblyLinearVelocity = Vector3.zero
		myHRP.AssemblyAngularVelocity = Vector3.zero
		myHRP.CFrame = VEH_SPAWN_PAD
		task.wait(0.35)
		F.fireRE("1Ca1r", "DeleteAllVehicles")
		task.wait(0.3)
		car, seat = nil, nil
		local picked = vehicleId or "CityCar"
		local pOk = F.fireRE("1Ca1r", "PickingCar", picked)
		if not pOk then task.spawn(function() pcall(F.invokeRem, "SpawnVehicle", picked) end) end
		local t0, retried = os.clock(), false
		while V.alive and os.clock() - t0 < 6.0 do
			local c, s = F.getOwnVehicle()
			if c and s and c ~= oldCar then car, seat = c, s; break end
			if not retried and os.clock() - t0 > 2.2 then
				retried = true
				F.fireRE("1Ca1r", "PickingCar", picked)
			end
			task.wait(0.15)
		end
		if car and (picked == "SchoolBus" or picked == "Bus") then task.wait(0.6) end
		if car and car.Parent and seat then
			local pPos = car:GetPivot().Position
			local sFlat = Vector3.new(seat.CFrame.LookVector.X, 0, seat.CFrame.LookVector.Z)
			if sFlat.Magnitude > 0.01 then
				local curYaw = math.atan2(-sFlat.X, -sFlat.Z)
				local targetYaw = math.atan2(-SEA_LOOK.X, -SEA_LOOK.Z)
				local piv = car:GetPivot()
				car:PivotTo(CFrame.new(pPos) * CFrame.Angles(0, targetYaw - curYaw, 0) * (piv - pPos))
			end
		end
	end
	if not car or not seat then return nil, nil, needSpawn end
	if hum.SeatPart ~= seat then
		pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
		hum.Sit = false
		pcall(function() seat:Sit(hum) end)
		local s0 = os.clock()
		while V.alive and hum.SeatPart ~= seat and os.clock() - s0 < 3.0 and seat.Parent and myHRP.Parent do
			myHRP.AssemblyLinearVelocity = Vector3.zero
			myHRP.CFrame = seat.CFrame * CFrame.new(0, 1.3, 0)
			if type(firetouchinterest) == "function" then
				pcall(firetouchinterest, seat, myHRP, 0)
				pcall(firetouchinterest, seat, myHRP, 1)
			end
			task.wait(0.06)
		end
	end
	return car, seat, needSpawn
end

function F.chaseWithBusSeats(bus, busRoot, tHRP, tHum, paxSeats, maxWait, abortFn)
	local function satOnBus()
		return tHum.SeatPart ~= nil and tHum.SeatPart:IsDescendantOf(bus)
	end
	local startAt = os.clock()
	local k = 0
	while V.alive and not satOnBus() and os.clock() - startAt < maxWait and tHRP.Parent and bus.Parent do
		if abortFn and abortFn() then break end
		if tHum.Health <= 0 or (tHum.Sit and not satOnBus()) then break end
		local freeSeats = {}
		for _, st in ipairs(paxSeats) do
			if st.Parent and not st.Occupant then freeSeats[#freeSeats + 1] = st end
		end
		if #freeSeats == 0 then break end
		k += 1
		local ps = freeSeats[((k - 1) % #freeSeats) + 1]
		local busCF = bus:GetPivot()
		local seatRel = (ps and ps.Parent) and (ps.Position - busCF.Position) or Vector3.new(2.8, -1.5, 4)
		local vel = tHRP.AssemblyLinearVelocity
		local lead = 0.06 + 0.34 * (0.5 + 0.5 * math.sin(k * 0.5))
		local yOff = -0.5 + 0.8 * (0.5 + 0.5 * math.cos(k * 0.65))
		local pred = tHRP.Position + Vector3.new(vel.X * lead, math.clamp(vel.Y * 0.16, -4, 4) + yOff, vel.Z * lead)
		bus:PivotTo(CFrame.new(pred - seatRel) * busCF.Rotation)
		if busRoot then busRoot.AssemblyLinearVelocity = Vector3.new(vel.X, math.clamp(vel.Y, -35, 35), vel.Z) end
		if type(firetouchinterest) == "function" then
			for _, st in ipairs(freeSeats) do
				pcall(firetouchinterest, st, tHRP, 0)
				pcall(firetouchinterest, st, tHRP, 1)
			end
		end
		task.wait()
	end
	return satOnBus()
end

function F.busAction(mode)
	local target = F.getTarget()
	if not target or not target.Character then V.notify("No Target", "Select a target player in the Troll tab first."); return end
	local tHRP = target.Character:FindFirstChild("HumanoidRootPart")
	local tHum = target.Character:FindFirstChildOfClass("Humanoid")
	local ch, hum, myHRP = F.getChar()
	if not tHRP or not tHum or not ch or not hum or not myHRP then V.notify("Action Failed", "Characters are not ready."); return end
	if tHum.Sit or tHum.SeatPart then
		V.notify("Target Seated", "Target is sitting right now. Couch and Bus cannot grab seated players.")
		return
	end
	task.spawn(function()
		if mode == "jail" then S.jailBusy = true end
		local savedCF = myHRP.CFrame
		S.tempAllowSit = true
		V.notify("SchoolBus", "Spawning SchoolBus and sitting inside...")
		local bus, seat, didSpawn = F.ensureAndSitVehicle("SchoolBus", true)
		if not bus or not seat or hum.SeatPart ~= seat then
			local b2, s2, ds2 = F.ensureAndSitVehicle("Bus", true)
			bus, seat, didSpawn = b2, s2, (didSpawn or ds2)
		end
		if not bus or not seat or hum.SeatPart ~= seat then
			S.tempAllowSit = false
			S.jailBusy = false
			if myHRP.Parent then myHRP.AssemblyLinearVelocity = Vector3.zero; myHRP.CFrame = savedCF end
			V.notify("Vehicle Error", "Could not spawn or sit in the bus right now.")
			return
		end
		local paxSeats, busNoCol = {}, {}
		for _, d in ipairs(bus:GetDescendants()) do
			if d:IsA("Seat") and not d:IsA("VehicleSeat") then paxSeats[#paxSeats + 1] = d
			elseif d:IsA("BasePart") and not d:IsA("VehicleSeat") then busNoCol[d] = d.CanCollide; d.CanCollide = false end
		end
		local cam = workspace.CurrentCamera
		if cam then pcall(function() cam.CameraSubject = tHum end) end
		local busRoot = bus.PrimaryPart or seat
		local grabbed = F.chaseWithBusSeats(bus, busRoot, tHRP, tHum, paxSeats, 6.5)
		if mode ~= "jail" then
			for part, oldCol in pairs(busNoCol) do if part and part.Parent then pcall(function() part.CanCollide = oldCol end) end end
		end
		if grabbed and bus.Parent then
			if mode == "kill" then
				bus:PivotTo(CFrame.new(9999, -450, 9999))
				task.wait(0.4)
			elseif mode == "jail" then
				local jr = F.getJailRoom()
				local tSeat = (tHum.SeatPart and tHum.SeatPart:IsDescendantOf(bus)) and tHum.SeatPart or paxSeats[1]
				local piv = bus:GetPivot()
				local seatOff = (tSeat and tSeat.Parent) and (tSeat.Position - piv.Position) or Vector3.zero
				bus:PivotTo(CFrame.new(jr.busPos - seatOff) * piv.Rotation)
				task.wait(0.55)
			else
				bus:PivotTo(savedCF * CFrame.new(0, 1.5, -6))
				task.wait(0.35)
			end
		end
		hum.Sit = false
		pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
		task.wait(0.25)
		if mode == "jail" then
			for part, oldCol in pairs(busNoCol) do if part and part.Parent then pcall(function() part.CanCollide = oldCol end) end end
		end
		if didSpawn then
			F.fireRE("1Ca1r", "DeleteAllVehicles")
			task.wait(0.1)
		end
		S.tempAllowSit = false
		S.jailBusy = false
		if cam and hum.Parent then pcall(function() cam.CameraSubject = hum end) end
		if myHRP.Parent then myHRP.AssemblyLinearVelocity = Vector3.zero; myHRP.AssemblyAngularVelocity = Vector3.zero; myHRP.CFrame = savedCF end
		if grabbed then
			local doneMsg = mode == "kill" and "SchoolBus void action finished." or (mode == "jail" and "Target jailed with SchoolBus." or "Target brought with SchoolBus.")
			V.notify("Done", doneMsg)
		else
			V.notify("Grab Failed", "Target avoided the seat (try Fling or Car Attack).")
		end
	end)
end

function F.busBatch(mode, quiet)
	local ch, hum, myHRP = F.getChar()
	if not ch or not hum or not myHRP then if not quiet then V.notify("Action Failed", "Characters are not ready.") end; return end
	local targets, skipped = F.collectMassTargets(true, mode == "jail")
	if #targets == 0 then if not quiet then V.notify("Mass Action", "No eligible players found.") end; return end
	S.massToken += 1
	local tok = S.massToken
	S.massBusy = true
	if mode == "jail" then S.jailBusy = true end
	if not quiet then
		local title = mode == "jail" and "Jail All" or (mode == "bring" and "Bring All" or "Kill All")
		local msgFmt = mode == "jail" and "Running Jail All on %d players..." or (mode == "bring" and "Running Bring All on %d players..." or "Running Kill All on %d players...")
		V.notify(title, LF(msgFmt, #targets))
	end
	task.spawn(function()
		local savedCF = myHRP.CFrame
		S.tempAllowSit = true
		local grabbedCount = 0
		local function abortFn() return S.massToken ~= tok end
		local idx = 1
		while V.alive and not abortFn() and idx <= #targets do
			local bus, seat = F.ensureAndSitVehicle("SchoolBus", true)
			if not bus or not seat or hum.SeatPart ~= seat then
				bus, seat = F.ensureAndSitVehicle("Bus", true)
			end
			if not bus or not seat or hum.SeatPart ~= seat or abortFn() then
				if not abortFn() and not quiet then V.notify("Vehicle Error", "Could not spawn or sit in the bus right now.") end
				break
			end
			local paxSeats, busNoCol = {}, {}
			for _, d in ipairs(bus:GetDescendants()) do
				if d:IsA("Seat") and not d:IsA("VehicleSeat") then paxSeats[#paxSeats + 1] = d
				elseif d:IsA("BasePart") and not d:IsA("VehicleSeat") then busNoCol[d] = d.CanCollide; d.CanCollide = false end
			end
			local busRoot = bus.PrimaryPart or seat
			local batchGrabbed = {}
			while V.alive and not abortFn() and idx <= #targets and bus.Parent do
				local freeCount = 0
				for _, st in ipairs(paxSeats) do if st.Parent and not st.Occupant then freeCount += 1 end end
				if freeCount == 0 then break end
				local target = targets[idx]
				idx += 1
				local tChar = target.Character
				local tHRP = tChar and tChar:FindFirstChild("HumanoidRootPart")
				local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
				if tHRP and tHum and tHum.Health > 0 and not (tHum.Sit or tHum.SeatPart) then
					if F.chaseWithBusSeats(bus, busRoot, tHRP, tHum, paxSeats, 2.6, abortFn) then
						grabbedCount += 1
						batchGrabbed[#batchGrabbed + 1] = tHum
					else
						skipped += 1
					end
				else
					skipped += 1
				end
			end
			if #batchGrabbed > 0 and bus.Parent then
				if mode == "kill" then
					bus:PivotTo(CFrame.new(9999, -450, 9999))
					task.wait(0.45)
				elseif mode == "bring" then
					bus:PivotTo(savedCF * CFrame.new(0, 1.5, -6))
					task.wait(0.45)
				else
					local jr = F.getJailRoom()
					local refSeat = paxSeats[1]
					for _, th in ipairs(batchGrabbed) do
						if th.SeatPart and th.SeatPart:IsDescendantOf(bus) then refSeat = th.SeatPart; break end
					end
					local piv = bus:GetPivot()
					local seatOff = (refSeat and refSeat.Parent) and (refSeat.Position - piv.Position) or Vector3.zero
					bus:PivotTo(CFrame.new(jr.busPos - seatOff) * piv.Rotation)
					task.wait(0.55)
				end
			end
			hum.Sit = false
			pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
			task.wait(0.22)
			for part, oldCol in pairs(busNoCol) do if part and part.Parent then pcall(function() part.CanCollide = oldCol end) end end
			F.fireRE("1Ca1r", "DeleteAllVehicles")
			task.wait(0.2)
		end
		S.tempAllowSit = false
		if myHRP.Parent then myHRP.AssemblyLinearVelocity = Vector3.zero; myHRP.AssemblyAngularVelocity = Vector3.zero; myHRP.CFrame = savedCF end
		if S.massToken == tok then S.massBusy = false; S.jailBusy = false end
		if not quiet then V.notify("Done", LF("Mass result: %d acted, %d skipped.", grabbedCount, skipped)) end
	end)
end

function F.setPropCF(prop, cf)
	if not prop or not prop.Parent then return false end
	local ok, r1 = F.invokeRem("PropEditable_Request", "SetCurrentCFrame", prop, cf)
	return ok and r1 == true
end

function F.spawnPropMakerItem(propName, category, clearFirst)
	local ch, hum, myHRP = F.getChar()
	local bp = player and player:FindFirstChildOfClass("Backpack")
	local tc = workspace:FindFirstChild("WorkspaceCom") and workspace.WorkspaceCom:FindFirstChild("001_TrafficCones")
	if not ch or not hum or not myHRP or not bp or not tc then return nil end
	pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
	hum.Sit = false
	if clearFirst then
		F.fireRE("1Clea1rTool1s", "ClearAllProps")
		task.wait(0.22)
	end
	local pm = ch:FindFirstChild("PropMaker") or bp:FindFirstChild("PropMaker")
	if not pm then
		F.invokeRE("1Too1l", "PickingTools", "PropMaker")
		task.wait(0.25)
		pm = ch:FindFirstChild("PropMaker") or bp:FindFirstChild("PropMaker")
	end
	if not pm then return nil end
	pm.Parent = ch
	task.wait(0.1)
	local pbag = player:FindFirstChild("PlayersBag")
	local pnameVal = pbag and pbag:FindFirstChild("PropName")
	F.fireRE("1Clea1rTool1s", "RequestingPropName", propName, category)
	local r0 = os.clock()
	while V.alive and os.clock() - r0 < 1.0 do
		if pnameVal and pnameVal.Value == propName then break end
		if os.clock() - r0 > 0.45 then F.fireRE("1Clea1rTool1s", "RequestingPropName", propName, category) end
		task.wait(0.06)
	end
	task.wait(0.08)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = {ch}
	local ray
	for _, off in ipairs({
		Vector3.new(22, 12, 0), Vector3.new(-22, 12, 0),
		Vector3.new(0, 12, 22), Vector3.new(0, 12, -22),
		Vector3.new(0, 6, 0),
	}) do
		local hit = workspace:Raycast(myHRP.Position + off, Vector3.new(0, -55, 0), rp)
		if hit and hit.Instance then ray = hit; break end
	end
	local hitPart = ray and ray.Instance or (workspace:FindFirstChild("Model") and workspace.Model:FindFirstChild("CornerHills"))
	local hitPos = ray and ray.Position or (myHRP.Position + Vector3.new(22, -3, 0))
	local existing = {}
	for _, c in ipairs(tc:GetChildren()) do existing[c] = true end
	local tm = pm:FindFirstChild("Tool_PropMake")
	if tm and tm:IsA("RemoteEvent") and hitPart then
		pcall(function() tm:FireServer(hitPart, hitPos) end)
	end
	local t0 = os.clock()
	local myPropName = "Prop" .. player.Name
	while V.alive and os.clock() - t0 < 2.2 do
		for _, c in ipairs(tc:GetChildren()) do
			if not existing[c] and c.Name == myPropName then return c end
		end
		task.wait(0.08)
	end
	return nil
end

function F.chaseWithPropSeats(prop, tHRP, tHum, seats, maxWait, abortFn)
	local function satOnProp()
		return tHum.SeatPart ~= nil and tHum.SeatPart:IsDescendantOf(prop)
	end
	local startAt = os.clock()
	local stepIdx = 0
	while V.alive and not satOnProp() and os.clock() - startAt < maxWait and tHRP.Parent and prop.Parent do
		if abortFn and abortFn() then break end
		if tHum.Health <= 0 or (tHum.Sit and not satOnProp()) then break end
		local _, myHum = F.getChar()
		if myHum then
			pcall(function() myHum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
			if myHum.Sit then myHum.Sit = false end
		end
		local freeSeats = {}
		for _, st in ipairs(seats) do
			if st.Parent and not st.Occupant then freeSeats[#freeSeats + 1] = st end
		end
		if #freeSeats == 0 then break end
		stepIdx += 1
		local st = freeSeats[((stepIdx - 1) % #freeSeats) + 1]
		local piv = prop:GetPivot()
		local off = st.Position - piv.Position
		local vel = tHRP.AssemblyLinearVelocity
		local lead = 0.08 + 0.28 * (0.5 + 0.5 * math.sin(stepIdx * 0.6))
		local pred = tHRP.Position + Vector3.new(vel.X * lead, math.clamp(vel.Y * 0.14, -4, 4) - 0.15, vel.Z * lead)
		F.setPropCF(prop, CFrame.new(pred - off) * piv.Rotation)
		if type(firetouchinterest) == "function" then
			for _, fs in ipairs(freeSeats) do
				pcall(firetouchinterest, fs, tHRP, 0)
				pcall(firetouchinterest, fs, tHRP, 1)
			end
		end
		task.wait(0.04)
	end
	return satOnProp()
end

function F.propAction(mode)
	local target = F.getTarget()
	if not target or not target.Character then V.notify("No Target", "Select a target player in the Troll tab first."); return end
	local tHRP = target.Character:FindFirstChild("HumanoidRootPart")
	local tHum = target.Character:FindFirstChildOfClass("Humanoid")
	local _, hum, myHRP = F.getChar()
	if not tHRP or not tHum or not hum or not myHRP then V.notify("Action Failed", "Characters are not ready."); return end
	if tHum.Sit or tHum.SeatPart then
		V.notify("Target Seated", "Target is sitting right now. Prop seats cannot grab seated players.")
		return
	end
	task.spawn(function()
		if mode == "jail" then S.jailBusy = true end
		local savedCF = myHRP.CFrame
		local savedAntiSit = V.Flags.antiSitOn
		pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
		hum.Sit = false
		V.notify("Prop", "Spawning 8-seat Bleachers prop...")
		local prop = F.spawnPropMakerItem("FurnitureBleachers", "Furniture", true)
		if not prop then
			if not savedAntiSit and not V.Flags.antiForceSitOn then pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end) end
			S.jailBusy = false
			V.notify("Prop Error", "Could not spawn Bleachers prop right now.")
			return
		end
		local seats = {}
		for _, d in ipairs(prop:GetDescendants()) do if d:IsA("Seat") then seats[#seats + 1] = d end end
		local grabbed = F.chaseWithPropSeats(prop, tHRP, tHum, seats, 5.8)
		if hum.Parent then
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
			hum.Sit = false
		end
		if grabbed and prop.Parent then
			if mode == "kill" then
				F.setPropCF(prop, CFrame.new(265, -450, -60))
				task.wait(0.45)
			elseif mode == "jail" then
				local jr = F.getJailRoom()
				local ref = (tHum.SeatPart and tHum.SeatPart:IsDescendantOf(prop)) and tHum.SeatPart or seats[1]
				local piv = prop:GetPivot()
				local off = (ref and ref.Parent) and (ref.Position - piv.Position) or Vector3.zero
				F.setPropCF(prop, CFrame.new(jr.pos - off) * piv.Rotation)
				task.wait(0.5)
			else
				F.setPropCF(prop, savedCF * CFrame.new(0, 1.5, -5))
				task.wait(0.4)
			end
		end
		F.fireRE("1Clea1rTool1s", "ClearAllProps")
		F.fireRE("1Clea1rTool1s", "ClearAllTools")
		if hum.Parent and not savedAntiSit and not V.Flags.antiForceSitOn then
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
		end
		S.jailBusy = false
		if grabbed then
			local doneMsg = mode == "kill" and "Prop Kill completed." or (mode == "jail" and "Target jailed using Prop." or "Target brought using Prop.")
			V.notify("Done", doneMsg)
		else
			V.notify("Grab Failed", "Target avoided the prop seat (try Fling or Car Attack).")
		end
	end)
end

function F.propBatch(mode, quiet)
	if not quiet and S.massBusy then F.stopMassAction(); return end
	local _, hum, myHRP = F.getChar()
	if not hum or not myHRP then if not quiet then V.notify("Action Failed", "Characters are not ready.") end; return end
	local targets, skipped = F.collectMassTargets(true, mode == "jail")
	if #targets == 0 then if not quiet then V.notify("Mass Action", "No eligible players found.") end; return end
	S.massToken += 1
	local tok = S.massToken
	S.massBusy = true
	if mode == "jail" then S.jailBusy = true end
	if not quiet then
		local title = mode == "jail" and "Jail All" or (mode == "bring" and "Bring All" or "Prop Kill All")
		V.notify(title, LF(mode == "kill" and "Running Prop Kill All on %d players..." or (mode == "jail" and "Running Jail All on %d players..." or "Running Bring All on %d players..."), #targets))
	end
	task.spawn(function()
		local savedCF = myHRP.CFrame
		local savedAntiSit = V.Flags.antiSitOn
		pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
		hum.Sit = false
		local grabbedCount = 0
		local function abortFn() return S.massToken ~= tok end
		local idx = 1
		while V.alive and not abortFn() and idx <= #targets do
			local prop = F.spawnPropMakerItem("FurnitureBleachers", "Furniture", true)
			if not prop or abortFn() then
				if not abortFn() and not quiet then V.notify("Prop Error", "Could not spawn Bleachers prop right now.") end
				break
			end
			local seats = {}
			for _, d in ipairs(prop:GetDescendants()) do if d:IsA("Seat") then seats[#seats + 1] = d end end
			local batchGrabbed = {}
			while V.alive and not abortFn() and idx <= #targets and prop.Parent do
				local freeCount = 0
				for _, st in ipairs(seats) do if st.Parent and not st.Occupant then freeCount += 1 end end
				if freeCount == 0 then break end
				local target = targets[idx]
				idx += 1
				local tChar = target.Character
				local tHRP = tChar and tChar:FindFirstChild("HumanoidRootPart")
				local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
				if tHRP and tHum and tHum.Health > 0 and not (tHum.Sit or tHum.SeatPart) then
					if F.chaseWithPropSeats(prop, tHRP, tHum, seats, 2.8, abortFn) then
						grabbedCount += 1
						batchGrabbed[#batchGrabbed + 1] = tHum
					else
						skipped += 1
					end
				else
					skipped += 1
				end
			end
			if hum.Parent then
				pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
				hum.Sit = false
			end
			if #batchGrabbed > 0 and prop.Parent then
				if mode == "kill" then
					F.setPropCF(prop, CFrame.new(265, -450, -60))
					task.wait(0.45)
				elseif mode == "bring" then
					F.setPropCF(prop, savedCF * CFrame.new(0, 1.5, -5))
					task.wait(0.45)
				else
					local jr = F.getJailRoom()
					local ref = seats[1]
					for _, th in ipairs(batchGrabbed) do
						if th.SeatPart and th.SeatPart:IsDescendantOf(prop) then ref = th.SeatPart; break end
					end
					local piv = prop:GetPivot()
					local off = (ref and ref.Parent) and (ref.Position - piv.Position) or Vector3.zero
					F.setPropCF(prop, CFrame.new(jr.pos - off) * piv.Rotation)
					task.wait(0.5)
				end
			end
			F.fireRE("1Clea1rTool1s", "ClearAllProps")
			task.wait(0.2)
		end
		F.fireRE("1Clea1rTool1s", "ClearAllProps")
		F.fireRE("1Clea1rTool1s", "ClearAllTools")
		if hum.Parent and not savedAntiSit and not V.Flags.antiForceSitOn then
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
		end
		if S.massToken == tok then S.massBusy = false; S.jailBusy = false end
		if not quiet then V.notify("Done", LF("Mass result: %d acted, %d skipped.", grabbedCount, skipped)) end
	end)
end

function F.massBringAction(quiet)
	if not quiet and S.massBusy then F.stopMassAction(); return end
	local m = V.Flags.trollMethod or "couch"
	if m == "bus" then F.busBatch("bring", quiet) elseif m == "prop" then F.propBatch("bring", quiet) else F.couchBatch("bring", quiet) end
end

function F.massKillAction(quiet)
	if not quiet and S.massBusy then F.stopMassAction(); return end
	local m = V.Flags.trollMethod or "couch"
	if m == "bus" then F.busBatch("kill", quiet) elseif m == "prop" then F.propBatch("kill", quiet) else F.couchBatch("kill", quiet) end
end

function F.massJailAction(quiet)
	if not quiet and S.massBusy then F.stopMassAction(); return end
	local m = V.Flags.trollMethod or "couch"
	if m == "bus" then F.busBatch("jail", quiet) elseif m == "prop" then F.propBatch("jail", quiet) else F.couchBatch("jail", quiet) end
end

function F.carKillAllAction()
	if S.massBusy then F.stopMassAction(); return end
	local _, hum, myHRP = F.getChar()
	if not hum or not myHRP then V.notify("Action Failed", "Characters are not ready."); return end
	local targets, skipped = F.collectMassTargets(false, false)
	if #targets == 0 then V.notify("Mass Action", "No eligible players found."); return end
	S.massToken += 1
	local tok = S.massToken
	S.massBusy = true
	V.notify("Kill All", LF("Running Car Kill All on %d players...", #targets))
	task.spawn(function()
		local savedCF = myHRP.CFrame
		S.tempAllowSit = true
		local car, seat, didSpawn = F.ensureAndSitVehicle("CityCar", true)
		if not car or not seat or hum.SeatPart ~= seat or S.massToken ~= tok then
			S.tempAllowSit = false
			if S.massToken == tok then S.massBusy = false end
			if myHRP.Parent then myHRP.AssemblyLinearVelocity = Vector3.zero; myHRP.CFrame = savedCF end
			if S.massToken == tok then V.notify("Vehicle Error", "Could not spawn or sit in a vehicle.") end
			return
		end
		local root = car.PrimaryPart or seat
		local acted = 0
		for _, target in ipairs(targets) do
			if not V.alive or S.massToken ~= tok or not car.Parent then break end
			local tChar = target.Character
			local tHRP = tChar and tChar:FindFirstChild("HumanoidRootPart")
			local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
			if tHRP and tHum and tHum.Health > 0 and tHRP.Position.Y > -120 then
				acted += 1
				local t0 = os.clock()
				local i = 0
				while V.alive and S.massToken == tok and os.clock() - t0 < 1.1 and tHRP.Parent and car.Parent do
					if tHum.Health <= 0 or tHRP.Position.Y < -120 or tHRP.AssemblyLinearVelocity.Magnitude > 140 then break end
					i += 1
					local vel = tHRP.AssemblyLinearVelocity
					local lead = 0.08 + ((i % 4) * 0.06)
					local pred = tHRP.Position + Vector3.new(vel.X * lead, math.clamp(vel.Y * 0.12, -3, 3), vel.Z * lead)
					car:PivotTo(CFrame.new(pred + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, i * 0.85, 0))
					root.AssemblyLinearVelocity = Vector3.new(math.random(-350, 350), 420, math.random(-350, 350))
					root.AssemblyAngularVelocity = Vector3.new(0, 140, 0)
					task.wait(0.035)
				end
			else
				skipped += 1
			end
		end
		if car.Parent then
			for _, d in ipairs(car:GetDescendants()) do
				if d:IsA("BasePart") then d.AssemblyLinearVelocity = Vector3.zero; d.AssemblyAngularVelocity = Vector3.zero end
			end
		end
		hum.Sit = false
		pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
		task.wait(0.25)
		if didSpawn then F.fireRE("1Ca1r", "DeleteAllVehicles"); task.wait(0.1) end
		S.tempAllowSit = false
		if myHRP.Parent then myHRP.AssemblyLinearVelocity = Vector3.zero; myHRP.AssemblyAngularVelocity = Vector3.zero; myHRP.CFrame = savedCF end
		if S.massToken == tok then S.massBusy = false end
		V.notify("Done", LF("Mass result: %d acted, %d skipped.", acted, skipped))
	end)
end

function F.carKillAction()
	local target = F.getTarget()
	if not target or not target.Character then V.notify("No Target", "Select a target player in the Troll tab first."); return end
	local tHRP = target.Character:FindFirstChild("HumanoidRootPart")
	local tHum = target.Character:FindFirstChildOfClass("Humanoid")
	local _, hum, myHRP = F.getChar()
	if not tHRP or not hum or not myHRP then V.notify("Action Failed", "Characters are not ready."); return end
	task.spawn(function()
		local savedCF = myHRP.CFrame
		S.tempAllowSit = true
		local car, seat = F.getOwnVehicle()
		local didSpawn = false
		if not car or not seat or hum.SeatPart ~= seat then
			V.notify("Auto-Car", "Spawning a vehicle and sitting inside...")
			car, seat, didSpawn = F.ensureAndSitVehicle("CityCar", true)
		end
		if not car or not seat or hum.SeatPart ~= seat then
			S.tempAllowSit = false
			if myHRP.Parent then myHRP.AssemblyLinearVelocity = Vector3.zero; myHRP.CFrame = savedCF end
			V.notify("Vehicle Error", "Could not spawn or sit in a vehicle.")
			return
		end
		local root = car.PrimaryPart or seat
		for i = 1, 36 do
			if not V.alive or not tHRP.Parent or not car.Parent then break end
			if tHum and tHum.Health <= 0 then break end
			if tHRP.Position.Y < -120 then break end
			local vel = tHRP.AssemblyLinearVelocity
			local lead = 0.08 + ((i % 4) * 0.06)
			local pred = tHRP.Position + Vector3.new(vel.X * lead, math.clamp(vel.Y * 0.12, -3, 3), vel.Z * lead)
			car:PivotTo(CFrame.new(pred + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, i * 0.85, 0))
			root.AssemblyLinearVelocity = Vector3.new(math.random(-350, 350), 420, math.random(-350, 350))
			root.AssemblyAngularVelocity = Vector3.new(0, 140, 0)
			task.wait(0.035)
		end
		if car.Parent then
			for _, d in ipairs(car:GetDescendants()) do
				if d:IsA("BasePart") then
					d.AssemblyLinearVelocity = Vector3.zero
					d.AssemblyAngularVelocity = Vector3.zero
				end
			end
		end
		if didSpawn then
			hum.Sit = false
			pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
			task.wait(0.25)
			F.fireRE("1Ca1r", "DeleteAllVehicles")
			task.wait(0.1)
			if myHRP.Parent then
				myHRP.AssemblyLinearVelocity = Vector3.zero
				myHRP.AssemblyAngularVelocity = Vector3.zero
				myHRP.CFrame = savedCF
			end
		elseif car.Parent then
			car:PivotTo(savedCF)
		end
		S.tempAllowSit = false
		local cam = workspace.CurrentCamera
		if cam and hum.Parent then pcall(function() cam.CameraSubject = hum end) end
		V.notify("Done", "Car attack completed.")
	end)
end

function F.flingOnePlayer(myHRP, tHRP, tHum, maxWait, abortFn, earlySpeedStop)
	local startAt = os.clock()
	local ang = 0
	local hit = false
	while V.alive and os.clock() - startAt < maxWait and tHRP.Parent and myHRP.Parent do
		if abortFn and abortFn() then break end
		if tHum and tHum.Health <= 0 then hit = true; break end
		if tHRP.Position.Y < -120 then hit = true; break end
		if earlySpeedStop and tHRP.AssemblyLinearVelocity.Magnitude > 140 then hit = true; break end
		ang += 50
		local pred = tHRP.Position + tHRP.AssemblyLinearVelocity * 0.32
		myHRP.CFrame = CFrame.new(pred) * CFrame.Angles(math.rad(ang), math.rad(ang * 0.7), 0)
		myHRP.AssemblyLinearVelocity = Vector3.new(9e6, 9e6, 9e6)
		myHRP.AssemblyAngularVelocity = Vector3.new(9e6, 9e6, 9e6)
		task.wait()
	end
	return hit or (tHRP.Parent and tHRP.AssemblyLinearVelocity.Magnitude > 80)
end

function F.acquireCouch(ch, bp, abortFn)
	local couch = (ch and ch:FindFirstChild("Couch")) or (bp and bp:FindFirstChild("Couch"))
	if not couch and bp then
		pcall(F.invokeRE, "1Too1l", "PickingTools", "Couch")
		local w0 = os.clock()
		while V.alive and (not abortFn or not abortFn()) and os.clock() - w0 < 0.9 do
			couch = (ch and ch:FindFirstChild("Couch")) or bp:FindFirstChild("Couch")
			if couch then break end
			task.wait(0.05)
		end
	end
	if not couch or not couch.Parent then return nil, nil end
	local seats = {}
	for _, d in ipairs(couch:GetDescendants()) do
		if d:IsA("Seat") then seats[#seats + 1] = d end
	end
	return couch, seats
end

function F.couchSkyFlingOne(ch, hum, myHRP, tHRP, tHum, couch, bp, seats, maxWait, abortFn)
	if not couch or not couch.Parent or not myHRP.Parent or not tHRP.Parent or #seats == 0 then return false end
	couch.Parent = ch
	pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
	hum.Sit = false
	local noColState = {}
	for _, p in ipairs(ch:GetDescendants()) do
		if p:IsA("BasePart") then noColState[p] = p.CanCollide; p.CanCollide = false end
	end
	local holdBV = Instance.new("BodyVelocity")
	holdBV.Name = "VexroBallHold"
	holdBV.MaxForce = Vector3.new(1e7, 1e7, 1e7)
	holdBV.Velocity = Vector3.zero
	holdBV.Parent = myHRP
	local grabbed = F.chaseWithCouch(myHRP, tHRP, tHum, seats, holdBV, maxWait or 1.6, abortFn)
	pcall(function() holdBV:Destroy() end)
	if grabbed and myHRP.Parent and (not abortFn or not abortFn()) then
		local p0 = tHRP.Position
		local dirX = (math.random(0, 1) == 0 and -1 or 1) * math.random(450, 750)
		local dirZ = (math.random(0, 1) == 0 and -1 or 1) * math.random(450, 750)
		local bv = Instance.new("BodyVelocity")
		bv.Name = "VexroBallSkyBV"
		bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
		bv.Velocity = Vector3.new(dirX, 1600, dirZ)
		bv.Parent = myHRP
		local bav = Instance.new("BodyAngularVelocity")
		bav.Name = "VexroBallSkyBAV"
		bav.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
		bav.AngularVelocity = Vector3.new(900, 1200, 900)
		bav.Parent = myHRP
		myHRP.CFrame = CFrame.new(p0.X + dirX * 0.4, 950, p0.Z + dirZ * 0.4)
		local f0 = os.clock()
		while V.alive and (not abortFn or not abortFn()) and os.clock() - f0 < 0.22 and myHRP.Parent do
			myHRP.AssemblyLinearVelocity = Vector3.new(dirX, 1600, dirZ)
			myHRP.AssemblyAngularVelocity = Vector3.new(900, 1200, 900)
			task.wait()
		end
		pcall(function() bv:Destroy() end)
		pcall(function() bav:Destroy() end)
		if couch.Parent == ch and bp then couch.Parent = bp end
		task.wait(0.1)
	end
	if couch.Parent == ch and bp then couch.Parent = bp end
	for p, oldCol in pairs(noColState) do if p and p.Parent then pcall(function() p.CanCollide = oldCol end) end end
	return grabbed
end

function F.flingTarget()
	local target = F.getTarget()
	if not target or not target.Character then V.notify("No Target", "Select a target player in the Troll tab first."); return end
	local tHRP = target.Character:FindFirstChild("HumanoidRootPart")
	local tHum = target.Character:FindFirstChildOfClass("Humanoid")
	local ch, hum, myHRP = F.getChar()
	if not tHRP or not tHum or not ch or not hum or not myHRP then V.notify("Action Failed", "Characters are not ready."); return end
	if tHum.Sit or tHum.SeatPart then
		V.notify("Target Seated", "Target is sitting right now. Couch and Bus cannot grab seated players.")
		return
	end
	if S.flingBusy then return end
	S.flingBusy = true
	task.spawn(function()
		local bp = player and player:FindFirstChildOfClass("Backpack")
		local savedCF = myHRP.CFrame
		local savedAntiSit = V.Flags.antiSitOn
		local oldFDH = workspace.FallenPartsDestroyHeight
		pcall(function() workspace.FallenPartsDestroyHeight = 0 / 0 end)
		local couch, seats = F.acquireCouch(ch, bp)
		local okFling = false
		if couch and seats and #seats > 0 then
			okFling = F.couchSkyFlingOne(ch, hum, myHRP, tHRP, tHum, couch, bp, seats, 2.4)
		else
			V.notify("Action Failed", "Could not equip Couch tool.")
		end
		pcall(function() workspace.FallenPartsDestroyHeight = oldFDH end)
		if not savedAntiSit and not V.Flags.antiForceSitOn then
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
		end
		if myHRP.Parent then myHRP.AssemblyLinearVelocity = Vector3.zero; myHRP.AssemblyAngularVelocity = Vector3.zero; myHRP.CFrame = savedCF end
		S.flingBusy = false
		if okFling then V.notify("Done", "Fling attempt completed.") end
	end)
end

function F.flingAllAction(quiet)
	if not quiet and S.massBusy then F.stopMassAction(); return end
	local ch, hum, myHRP = F.getChar()
	if not ch or not hum or not myHRP then if not quiet then V.notify("Action Failed", "Characters are not ready.") end; return end
	local targets, skipped = F.collectMassTargets(false, true)
	if #targets == 0 then if not quiet then V.notify("Mass Action", "No eligible players found.") end; return end
	S.massToken += 1
	local tok = S.massToken
	S.massBusy = true
	if not quiet then V.notify("Fling All", LF("Running Fling All on %d players...", #targets)) end
	task.spawn(function()
		local bp = player and player:FindFirstChildOfClass("Backpack")
		local savedCF = myHRP.CFrame
		local savedAntiSit = V.Flags.antiSitOn
		local oldFDH = workspace.FallenPartsDestroyHeight
		pcall(function() workspace.FallenPartsDestroyHeight = 0 / 0 end)
		local acted = 0
		local function abortFn() return S.massToken ~= tok end
		local couch, seats = F.acquireCouch(ch, bp, abortFn)
		if couch and seats and #seats > 0 then
			for _, target in ipairs(targets) do
				if not V.alive or abortFn() or not myHRP.Parent then break end
				local tChar = target.Character
				local tHRP = tChar and tChar:FindFirstChild("HumanoidRootPart")
				local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
				if tHRP and tHum and tHum.Health > 0 and not (tHum.Sit or tHum.SeatPart) and tHRP.Position.Y > -120 then
					if F.couchSkyFlingOne(ch, hum, myHRP, tHRP, tHum, couch, bp, seats, 1.4, abortFn) then
						acted += 1
					else
						skipped += 1
					end
				else
					skipped += 1
				end
			end
		end
		pcall(function() workspace.FallenPartsDestroyHeight = oldFDH end)
		if not savedAntiSit and not V.Flags.antiForceSitOn then
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
		end
		if myHRP.Parent then myHRP.AssemblyLinearVelocity = Vector3.zero; myHRP.AssemblyAngularVelocity = Vector3.zero; myHRP.CFrame = savedCF end
		if S.massToken == tok then S.massBusy = false end
		if not quiet then V.notify("Done", LF("Mass result: %d acted, %d skipped.", acted, skipped)) end
	end)
end

function F.getOpAudioId()
	local txt = S.inputs.audioId and S.inputs.audioId.Text or ""
	local num = tonumber(tostring(txt):match("%d+"))
	if not num then num = tonumber(V.Flags.audioPreset) end
	return num
end

function F.playAudioAll(quiet)
	local num = F.getOpAudioId()
	if not num then
		if not quiet then V.notify("Invalid Audio ID", "Enter a valid numeric Roblox Sound ID.") end
		return
	end
	F.fireRE("1Gu1nSound1s", workspace, num, 1)
	if not quiet then
		if S.opPreviewSound then pcall(function() S.opPreviewSound:Destroy() end); S.opPreviewSound = nil end
		local parent = workspace.CurrentCamera or workspace
		local sd = Instance.new("Sound")
		sd.SoundId = "rbxassetid://" .. tostring(num)
		sd.Volume = 0.8
		sd.Parent = parent
		S.opPreviewSound = sd
		pcall(function() sd:Play() end)
		task.delay(6, function() if S.opPreviewSound == sd then S.opPreviewSound = nil end; pcall(function() sd:Destroy() end) end)
		V.notify("Audio Sent", LF("Broadcasted sound ID %d to the server.", num))
	end
end

function F.stepBombSpam()
	local ch = F.getChar()
	local bp = player and player:FindFirstChildOfClass("Backpack")
	if not ch or not bp then return end
	local bomb = ch:FindFirstChild("Bomb") or bp:FindFirstChild("Bomb")
	if not bomb then
		F.invokeRE("1Too1l", "PickingTools", "Bomb")
		bomb = ch:FindFirstChild("Bomb") or bp:FindFirstChild("Bomb")
		if not bomb then
			local wc = workspace:FindFirstChild("WorkspaceCom")
			local cdPart = wc and wc:FindFirstChild("001_CriminalWeapons") and wc["001_CriminalWeapons"]:FindFirstChild("GiveTools") and wc["001_CriminalWeapons"].GiveTools:FindFirstChild("Bomb")
			local cd = cdPart and cdPart:FindFirstChildWhichIsA("ClickDetector", true)
			if cd and type(fireclickdetector) == "function" then pcall(fireclickdetector, cd) end
		end
		bomb = ch:FindFirstChild("Bomb") or bp:FindFirstChild("Bomb")
	end
	if bomb then
		bomb.Parent = ch
		pcall(function() bomb:Activate() end)
		if player then F.fireRE("1Blo1wBomb1sServe1r", "Bomb" .. player.Name) end
	end
end

function F.fireHoseBurstAction()
	if S.massBusy then F.stopMassAction(); return end
	S.massToken += 1
	local tok = S.massToken
	S.massBusy = true
	V.notify("Burst Lag", "Running controlled FireHose burst...")
	task.spawn(function()
		local bp = player and player:FindFirstChildOfClass("Backpack")
		for i = 1, 120 do
			if not V.alive or S.massToken ~= tok then break end
			task.spawn(function()
				F.invokeRE("1Too1l", "PickingTools", "FireHose")
			end)
			if bp then
				local fh = bp:FindFirstChild("FireHose")
				if fh then
					local act = fh:FindFirstChild("FireHoseActivation")
					local qd = fh:FindFirstChild("QuickDelete")
					if act and act:IsA("RemoteEvent") then pcall(function() act:FireServer() end) end
					if qd and qd:IsA("RemoteEvent") then pcall(function() qd:FireServer() end) end
				end
			end
			if i % 6 == 0 then task.wait(0.05) end
		end
		F.fireRE("1Clea1rTool1s", "ClearAllTools")
		if S.massToken == tok then S.massBusy = false end
		V.notify("Done", "FireHose burst completed.")
	end)
end

function F.babyAllAction()
	local list = {}
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player then list[#list + 1] = pl end
	end
	if #list == 0 then V.notify("Mass Action", "No eligible players found."); return end
	task.spawn(function()
		for _, pl in ipairs(list) do
			if not V.alive then break end
			F.fireRE("1Bab1yFollo1w", "SpawnChild", "Boy")
			task.wait(0.12)
			F.fireRE("1Bab1yFollo1w", "CharacterFollowSpawnPlayer", pl.Name)
			task.wait(0.1)
		end
		V.notify("Follow Baby All", LF("Sent follow baby to %d players.", #list))
	end)
end

function F.sendServerChat(msg)
	local clean = tostring(msg or ""):sub(1, 180)
	if clean == "" then return end
	local tcs = bhSvc("TextChatService")
	local chn = tcs and tcs:FindFirstChild("TextChannels") and tcs.TextChannels:FindFirstChild("RBXGeneral")
	if chn and chn.SendAsync then
		pcall(function() chn:SendAsync(clean) end)
		return
	end
	local old = ReplicatedStorage and ReplicatedStorage:FindFirstChild("DefaultChatSystemChatEvents")
	local say = old and old:FindFirstChild("SayMessageRequest")
	if say and say:IsA("RemoteEvent") then pcall(function() say:FireServer(clean, "All") end) end
end

function F.restoreEveryoneSize()
	for p, rec in pairs(S.origScales) do
		if p and p.Character then
			local hum = p.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				for prop, val in pairs(rec) do
					local nv = hum:FindFirstChild(prop)
					if nv and nv:IsA("NumberValue") then pcall(function() nv.Value = val end) end
				end
			end
		end
	end
	table.clear(S.origScales)
end

function F.flingBurstTarget(target, maxWait)
	if not target or target == player or S.flingBusy or S.massBusy then return end
	local tChar = target.Character
	local tHRP = tChar and tChar:FindFirstChild("HumanoidRootPart")
	local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")
	local ch, hum, myHRP = F.getChar()
	if not tHRP or not tHum or not ch or not hum or not myHRP or not myHRP.Parent then return end
	if tHum.Health <= 0 or tHum.Sit or tHum.SeatPart or tHRP.Position.Y < -120 then return end
	S.flingBusy = true
	local tok = S.ballFlingToken
	task.spawn(function()
		local bp = player and player:FindFirstChildOfClass("Backpack")
		local reEquipBall = ch:FindFirstChild("Basketball") ~= nil
		local savedCF = myHRP.CFrame
		local savedAntiSit = V.Flags.antiSitOn
		local oldFDH = workspace.FallenPartsDestroyHeight
		pcall(function() workspace.FallenPartsDestroyHeight = 0 / 0 end)
		local function abortFn() return S.ballFlingToken ~= tok end
		local couch, seats = F.acquireCouch(ch, bp, abortFn)
		if couch and seats and #seats > 0 then
			F.couchSkyFlingOne(ch, hum, myHRP, tHRP, tHum, couch, bp, seats, maxWait or 1.6, abortFn)
		end
		pcall(function() workspace.FallenPartsDestroyHeight = oldFDH end)
		if not savedAntiSit and not V.Flags.antiForceSitOn then
			pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true) end)
		end
		if myHRP.Parent then
			myHRP.AssemblyLinearVelocity = Vector3.zero
			myHRP.AssemblyAngularVelocity = Vector3.zero
			myHRP.CFrame = savedCF
		end
		if reEquipBall and V.Flags.ballFlingOn and bp then
			local bb = bp:FindFirstChild("Basketball")
			if bb then pcall(function() bb.Parent = ch end) end
		end
		S.flingBusy = false
	end)
end

function F.findBasketballTool()
	local ch = player and player.Character
	local bp = player and player:FindFirstChildOfClass("Backpack")
	return (ch and ch:FindFirstChild("Basketball")) or (bp and bp:FindFirstChild("Basketball"))
end

function F.clearBallFling()
	S.ballFlingToken += 1
	S.flingBusy = false
	S.ballThrowUntil = 0
	if type(S.ballConns) == "table" then
		for _, c in ipairs(S.ballConns) do pcall(function() c:Disconnect() end) end
		table.clear(S.ballConns)
	end
	if type(S.ballHitAt) == "table" then table.clear(S.ballHitAt) end
	if type(S.thrownBalls) == "table" then table.clear(S.thrownBalls) end
	local tool = F.findBasketballTool()
	if tool then
		pcall(function() tool:SetAttribute("VexroBallActHooked", nil) end)
		for _, d in ipairs(tool:GetDescendants()) do
			if d:IsA("BasePart") then
				local origCG = d:GetAttribute("VexroOrigCG")
				if origCG then pcall(function() d.CollisionGroup = tostring(origCG) end) end
				pcall(function() d:SetAttribute("VexroBallHooked", nil); d:SetAttribute("VexroOrigCG", nil) end)
			end
		end
	end
end

function F.ensureBasketball()
	if not player or F.findBasketballTool() then return F.findBasketballTool() end
	S.lastBallGive = os.clock()
	pcall(F.invokeRE, "1Too1l", "PickingTools", "Basketball")
	return F.findBasketballTool()
end

function F.triggerBallHit(hitPl)
	if not V.alive or not V.Flags.ballFlingOn or not hitPl or hitPl == player then return end
	if S.flingBusy or S.massBusy then return end
	local now = os.clock()
	if S.ballHitAt[hitPl] and now - S.ballHitAt[hitPl] < 2.2 then return end
	local tc = hitPl.Character
	local th = tc and tc:FindFirstChildOfClass("Humanoid")
	local tr = tc and tc:FindFirstChild("HumanoidRootPart")
	if not th or not tr or th.Health <= 0 or th.Sit or th.SeatPart or tr.Position.Y < -120 then return end
	S.ballHitAt[hitPl] = now
	F.flingBurstTarget(hitPl, 1.6)
end

function F.bindBasketballTouched(part)
	if not part or not part:IsA("BasePart") or part:GetAttribute("VexroBallHooked") then return end
	part:SetAttribute("VexroBallHooked", true)
	pcall(function()
		if not part:GetAttribute("VexroOrigCG") then
			part:SetAttribute("VexroOrigCG", part.CollisionGroup)
		end
		part.CollisionGroup = "OnlyPCollision"
		part.CanTouch = true
	end)
	S.ballConns[#S.ballConns + 1] = track(part.Touched:Connect(function(hit)
		if not V.alive or not V.Flags.ballFlingOn or not hit or not hit.Parent then return end
		local mdl = hit:FindFirstAncestorOfClass("Model")
		local hitPl = mdl and Players:GetPlayerFromCharacter(mdl)
		if hitPl and hitPl ~= player then F.triggerBallHit(hitPl) end
	end))
end

function F.scanBallCollisions(ch)
	if not V.Flags.ballFlingOn or S.flingBusy or S.massBusy or not ch then return end
	local checks = {}
	local held = ch:FindFirstChild("Basketball")
	if held then
		for _, d in ipairs(held:GetDescendants()) do
			if d:IsA("BasePart") then checks[#checks + 1] = {part = d, rad = 4.0} end
		end
	end
	for i = #S.thrownBalls, 1, -1 do
		local b = S.thrownBalls[i]
		if b and b.Parent then
			checks[#checks + 1] = {part = b, rad = 6.5}
		else
			table.remove(S.thrownBalls, i)
		end
	end
	if #checks == 0 then return end
	for _, pl in ipairs(Players:GetPlayers()) do
		if pl ~= player and pl.Character then
			local tr = pl.Character:FindFirstChild("HumanoidRootPart")
			local th = pl.Character:FindFirstChildOfClass("Humanoid")
			if tr and th and th.Health > 0 and not th.Sit and not th.SeatPart then
				local pPos = tr.Position
				for _, entry in ipairs(checks) do
					if (entry.part.Position - pPos).Magnitude <= entry.rad then
						F.triggerBallHit(pl)
						return
					end
				end
			end
		end
	end
end

function F.hookBasketballTool(tool)
	if not tool or not tool:IsA("Tool") or tool.Name ~= "Basketball" then return end
	for _, d in ipairs(tool:GetDescendants()) do
		if d:IsA("BasePart") then F.bindBasketballTouched(d) end
	end
	if not tool:GetAttribute("VexroBallActHooked") then
		tool:SetAttribute("VexroBallActHooked", true)
		S.ballConns[#S.ballConns + 1] = track(tool.Activated:Connect(function()
			if V.Flags.ballFlingOn then S.ballThrowUntil = os.clock() + 2.5 end
		end))
		S.ballConns[#S.ballConns + 1] = track(tool.DescendantAdded:Connect(function(d)
			if V.Flags.ballFlingOn and d:IsA("BasePart") then F.bindBasketballTouched(d) end
		end))
	end
end

function F.syncBallFling()
	F.clearBallFling()
	if not V.Flags.ballFlingOn or not player then return end
	local ch = player.Character
	local bp = player:FindFirstChildOfClass("Backpack")
	local wc = workspace:FindFirstChild("WorkspaceCom")
	if wc then
		S.ballConns[#S.ballConns + 1] = track(wc.ChildAdded:Connect(function(child)
			if not V.alive or not V.Flags.ballFlingOn then return end
			if child:IsA("BasePart") and child.Name == "Handle" then
				local holding = player.Character and player.Character:FindFirstChild("Basketball") ~= nil
				if holding or os.clock() < S.ballThrowUntil then
					S.thrownBalls[#S.thrownBalls + 1] = child
					pcall(function()
						child.CollisionGroup = "OnlyPCollision"
						child.CanCollide = true
						child.CanTouch = true
						child.Massless = false
						child.CustomPhysicalProperties = PhysicalProperties.new(100, 0, 1)
						local bav = Instance.new("BodyAngularVelocity")
						bav.Name = "VexroThrownSpin"
						bav.MaxTorque = Vector3.new(1e7, 1e7, 1e7)
						bav.AngularVelocity = Vector3.new(300, 300, 300)
						bav.Parent = child
					end)
					F.bindBasketballTouched(child)
				end
			end
		end))
	end
	local function watchContainer(cont)
		if not cont then return end
		for _, c in ipairs(cont:GetChildren()) do
			if c.Name == "Basketball" then F.hookBasketballTool(c) end
		end
		S.ballConns[#S.ballConns + 1] = track(cont.ChildAdded:Connect(function(c)
			if V.Flags.ballFlingOn and c.Name == "Basketball" then F.hookBasketballTool(c) end
		end))
	end
	watchContainer(bp)
	watchContainer(ch)
	S.ballConns[#S.ballConns + 1] = track(player.CharacterAdded:Connect(function(newCh)
		if not V.alive or not V.Flags.ballFlingOn then return end
		watchContainer(newCh)
		task.defer(function()
			if V.Flags.ballFlingOn then
				F.ensureBasketball()
				local t = F.findBasketballTool()
				if t then F.hookBasketballTool(t) end
			end
		end)
	end))
	task.spawn(function()
		local tool = F.ensureBasketball()
		if not tool then
			local t0 = os.clock()
			while V.alive and V.Flags.ballFlingOn and os.clock() - t0 < 1.2 do
				tool = F.findBasketballTool()
				if tool then break end
				task.wait(0.08)
			end
		end
		if tool and V.Flags.ballFlingOn then F.hookBasketballTool(tool) end
		if V.Flags.ballFlingOn then
			V.notify("Basketball Added", "Basketball added to your inventory! Touch or throw it at players to fling them.")
		end
	end)
end

function F.bindNoCollision(part, ch, outList)
	if not part or not part:IsA("BasePart") or not ch then return end
	for _, myPart in ipairs(ch:GetDescendants()) do
		if myPart:IsA("BasePart") then
			local ok, nc = pcall(function()
				local c = Instance.new("NoCollisionConstraint")
				c.Name = "VexroOrbitNoCol"
				c.Part0 = part
				c.Part1 = myPart
				c.Parent = part
				return c
			end)
			if ok and nc then outList[#outList + 1] = nc end
		end
	end
end

function F.clearOrbitGroup(partsKey, anchorKey, attachKey, connListKey)
	local conns = S[connListKey]
	if type(conns) == "table" then
		for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
		table.clear(conns)
	elseif conns then
		pcall(function() conns:Disconnect() end)
		S[connListKey] = nil
	end
	local parts = S[partsKey]
	if parts then
		for _, rec in ipairs(parts) do
			if rec.noCols then
				for _, nc in ipairs(rec.noCols) do pcall(function() nc:Destroy() end) end
			end
			if rec.att then pcall(function() rec.att:Destroy() end) end
			if rec.align then pcall(function() rec.align:Destroy() end) end
			if rec.torque then pcall(function() rec.torque:Destroy() end) end
			if rec.angVel then pcall(function() rec.angVel:Destroy() end) end
			if rec.part and rec.part.Parent then
				if rec.origCol ~= nil then pcall(function() rec.part.CanCollide = rec.origCol end) end
				if rec.origMass ~= nil then pcall(function() rec.part.Massless = rec.origMass end) end
				if rec.origPhys ~= nil then pcall(function() rec.part.CustomPhysicalProperties = rec.origPhys end) end
			end
		end
		table.clear(parts)
	end
	if S[anchorKey] then pcall(function() S[anchorKey]:Destroy() end); S[anchorKey] = nil; S[attachKey] = nil end
end

function F.attachOrbitPart(obj, partsTbl, attach, tagName, maxForce, resp, torqueVec, saveMassless, keepSolid)
	if not attach or not attach.Parent or not obj:IsA("BasePart") or obj.Anchored then return end
	if obj:FindFirstChild(tagName) then return end
	local ch = player and player.Character
	if ch and obj:IsDescendantOf(ch) then return end
	if obj.Parent and (obj.Parent:FindFirstChildOfClass("Humanoid") or obj.Parent:FindFirstChild("Head")) then return end
	if obj:FindFirstAncestorOfClass("Humanoid") then return end
	local origCol = obj.CanCollide
	local origMass = (saveMassless or keepSolid) and obj.Massless or nil
	local origPhys = keepSolid and obj.CustomPhysicalProperties or nil
	local noCols = {}
	if keepSolid then
		pcall(function()
			obj.CanCollide = true
			obj.Massless = false
			obj.CustomPhysicalProperties = PhysicalProperties.new(100, 0, 1)
		end)
		F.bindNoCollision(obj, ch, noCols)
	else
		pcall(function()
			obj.CanCollide = false
			if saveMassless then obj.Massless = true end
		end)
	end
	local att = Instance.new("Attachment")
	att.Name = tagName .. "Att"
	att.Parent = obj
	local align = Instance.new("AlignPosition")
	align.Name = tagName
	align.MaxForce = maxForce
	align.MaxVelocity = math.huge
	align.Responsiveness = math.clamp(resp, 5, 200)
	align.Attachment0 = att
	align.Attachment1 = attach
	align.Parent = obj
	local torque = Instance.new("Torque")
	torque.Name = tagName .. "Torque"
	torque.RelativeTo = Enum.ActuatorRelativeTo.World
	torque.Torque = torqueVec
	torque.Attachment0 = att
	torque.Parent = obj
	local angVel = nil :: any
	if keepSolid then
		angVel = Instance.new("AngularVelocity")
		angVel.Name = tagName .. "AngVel"
		angVel.MaxTorque = math.huge
		angVel.AngularVelocity = Vector3.new(95, 150, 95)
		angVel.RelativeTo = Enum.ActuatorRelativeTo.World
		angVel.Attachment0 = att
		angVel.Parent = obj
	end
	partsTbl[#partsTbl + 1] = {
		part = obj, origCol = origCol, origMass = origMass, origPhys = origPhys,
		att = att, align = align, torque = torque, angVel = angVel, noCols = noCols,
	}
end

function F.clearBlackHole()
	F.clearOrbitGroup("bhParts", "bhAnchor", "bhAttach", "bhAddedConn")
end

function F.attachBlackHolePart(obj)
	if not V.Flags.partBlackHoleOn or not S.bhAttach or not S.bhAttach.Parent then return end
	if obj.Name == "Handle" or obj.Name == "VexroBHAnchor" or obj.Name == "VexroDoorAnchor" then return end
	if S.bhParts and #S.bhParts >= 350 then return end
	local okG, grounded = pcall(obj.IsGrounded, obj)
	if okG and grounded then return end
	S.bhParts = S.bhParts or {}
	F.attachOrbitPart(obj, S.bhParts, S.bhAttach, "VexroBHAlign", 1e9, 200, Vector3.new(250000, 250000, 250000), false, false)
end

function F.hasAnchoredConstraint(obj)
	local ok, parts = pcall(obj.GetConnectedParts, obj, true)
	if not ok or type(parts) ~= "table" then return false end
	for _, p in ipairs(parts) do
		if p.Anchored then return true end
		for _, j in ipairs(p:GetJoints()) do
			if j:IsA("Constraint") then
				local p0 = j.Attachment0 and j.Attachment0.Parent
				local p1 = j.Attachment1 and j.Attachment1.Parent
				if (p0 and p0:IsA("BasePart") and p0.Anchored) or (p1 and p1:IsA("BasePart") and p1.Anchored) then
					return true
				end
			end
		end
	end
	return false
end

function F.clearDoorTornado()
	S.doorClickTarget = nil
	S.doorClickUntil = 0
	F.clearOrbitGroup("doorParts", "doorAnchor", "doorAttach", "doorConns")
end

function F.attachDoorPart(obj)
	if not V.Flags.doorTornadoOn or not S.doorAttach or not S.doorAttach.Parent then return end
	if not obj:IsA("BasePart") or obj.Anchored or not obj.Name:find("Door") then return end
	if obj.Name == "Dont Delete" then return end
	local _, _, hrp = F.getChar()
	if hrp and (obj.Position - hrp.Position).Magnitude > 1500 then return end
	local okG, grounded = pcall(obj.IsGrounded, obj)
	if (okG and grounded) or F.hasAnchoredConstraint(obj) then return end
	if S.doorParts and #S.doorParts >= 200 then return end
	S.doorParts = S.doorParts or {}
	local tq = Vector3.new(math.random(-2e6, 2e6) * 1e2, math.random(-2e6, 2e6) * 1e2, math.random(-2e6, 2e6) * 1e2)
	F.attachOrbitPart(obj, S.doorParts, S.doorAttach, "VexroDoorAlign", 1e12, 200, tq, false, true)
end

function F.startDoorTornado()
	F.clearDoorTornado()
	if not V.Flags.doorTornadoOn then return end
	S.doorParts = S.doorParts or {}
	S.doorConns = S.doorConns or {}
	local anchor = Instance.new("Part")
	anchor.Name = "VexroDoorAnchor"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.Parent = workspace
	local att = Instance.new("Attachment")
	att.Name = "VexroDoorTargetAtt"
	att.Parent = anchor
	S.doorAnchor = anchor
	S.doorAttach = att
	if type(sethiddenproperty) == "function" then
		pcall(sethiddenproperty, player, "SimulationRadius", math.huge)
	end
	pcall(function() player.ReplicationFocus = workspace end)

	S.doorConns[#S.doorConns + 1] = track(workspace.DescendantAdded:Connect(function(obj)
		if V.Flags.doorTornadoOn then F.attachDoorPart(obj) end
	end))
	S.doorConns[#S.doorConns + 1] = track(player.CharacterAdded:Connect(function(newCh)
		if not V.alive or not V.Flags.doorTornadoOn then return end
		task.defer(function()
			for _, rec in ipairs(S.doorParts) do
				if rec.part and rec.part.Parent and rec.noCols then
					F.bindNoCollision(rec.part, newCh, rec.noCols)
				end
			end
		end)
	end))

	local uis = UserInputService or bhSvc("UserInputService")
	local function pickScreenTarget(pos2d)
		local cam = workspace.CurrentCamera
		if not cam then return end
		local r = cam:ScreenPointToRay(pos2d.X, pos2d.Y)
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Exclude
		if player and player.Character then rp.FilterDescendantsInstances = {player.Character} end
		local res = workspace:Raycast(r.Origin, r.Direction * 1000, rp)
		if res and res.Instance then
			local m = res.Instance:FindFirstAncestorOfClass("Model")
			local pl = m and Players:GetPlayerFromCharacter(m)
			if pl and pl ~= player then
				S.doorClickTarget = pl
				S.doorClickUntil = os.clock() + 2.5
				F.flingBurstTarget(pl, 0.5)
			end
		end
	end
	if uis then
		S.doorConns[#S.doorConns + 1] = track(uis.InputBegan:Connect(function(inp, gp)
			if gp or not V.alive or not V.Flags.doorTornadoOn then return end
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				pickScreenTarget(Vector2.new(inp.Position.X, inp.Position.Y))
			end
		end))
		if uis.TouchTap then
			S.doorConns[#S.doorConns + 1] = track(uis.TouchTap:Connect(function(positions, gp)
				if gp or not V.alive or not V.Flags.doorTornadoOn or not positions or not positions[1] then return end
				pickScreenTarget(positions[1])
			end))
		end
	end

	task.spawn(function()
		local all = workspace:GetDescendants()
		for i, obj in ipairs(all) do
			if not V.alive or not V.Flags.doorTornadoOn then break end
			if obj:IsA("BasePart") and not obj.Anchored and obj.Name:find("Door") then
				F.attachDoorPart(obj)
			end
			if i % 800 == 0 then task.wait() end
		end
	end)
end

function F.startBlackHole()
	F.clearBlackHole()
	if not V.Flags.partBlackHoleOn then return end
	S.bhParts = S.bhParts or {}
	local anchor = Instance.new("Part")
	anchor.Name = "VexroBHAnchor"
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.Parent = workspace
	local att = Instance.new("Attachment")
	att.Name = "VexroBHTargetAtt"
	att.Parent = anchor
	S.bhAnchor = anchor
	S.bhAttach = att
	pcall(function() player.ReplicationFocus = workspace end)
	S.bhAddedConn = track(workspace.DescendantAdded:Connect(function(obj)
		if V.Flags.partBlackHoleOn then F.attachBlackHolePart(obj) end
	end))
	task.spawn(function()
		local all = workspace:GetDescendants()
		for i, obj in ipairs(all) do
			if not V.alive or not V.Flags.partBlackHoleOn then break end
			if obj:IsA("BasePart") and not obj.Anchored then
				F.attachBlackHolePart(obj)
			end
			if i % 800 == 0 then task.wait() end
		end
	end)
end

function F.clearSkyRain()
	for _, p in ipairs(S.rainParts) do pcall(function() p:Destroy() end) end
	table.clear(S.rainParts)
	if S.rainFolder then pcall(function() S.rainFolder:Destroy() end); S.rainFolder = nil end
end

function F.restoreSeatStats(seat)
	if seat then
		local rec = S.origSeatStats[seat]
		if rec and seat.Parent then
			pcall(function()
				if rec.maxSpeed then seat.MaxSpeed = rec.maxSpeed end
				if rec.turnSpeed then seat.TurnSpeed = rec.turnSpeed end
				if rec.numVal and rec.nvObj and rec.nvObj.Parent then rec.nvObj.Value = rec.numVal end
			end)
		end
		S.origSeatStats[seat] = nil
	else
		for st, rec in pairs(S.origSeatStats) do
			if st and st.Parent then
				pcall(function()
					if rec.maxSpeed then st.MaxSpeed = rec.maxSpeed end
					if rec.turnSpeed then st.TurnSpeed = rec.turnSpeed end
					if rec.numVal and rec.nvObj and rec.nvObj.Parent then rec.nvObj.Value = rec.numVal end
				end)
			end
		end
		table.clear(S.origSeatStats)
	end
	S.lastCarSeat = nil
	S.lastCarSpeed = nil
end

function F.clearVehicleFly()
	if S.carFlyBV then pcall(function() S.carFlyBV:Destroy() end); S.carFlyBV = nil end
	if S.carFlyBG then pcall(function() S.carFlyBG:Destroy() end); S.carFlyBG = nil end
end

function F.clearFly()
	if S.flyBV then pcall(function() S.flyBV:Destroy() end); S.flyBV = nil end
	if S.flyBG then pcall(function() S.flyBG:Destroy() end); S.flyBG = nil end
	local _, hum = F.getChar()
	if hum then pcall(function() hum.PlatformStand = false end) end
end

local PROTECT_FLAGS = {
	"antiPlayerFlingOn", "antiVoidOn", "antiForceSitOn", "antiBangOn",
	"antiVehFlingOn", "antiVehAnchorOn", "antiBallFlingOn", "antiCanoeFlingOn",
	"antiJetFlingOn", "antiHeliFlingOn", "antiDoorFlingOn",
	"antiToolSpamOn", "antiDumpToolsOn", "antiAudioSpamOn",
}

local BANG_ANIM_IDS = {
	["148840371"] = true, ["5918726674"] = true, ["182789003"] = true, ["282574440"] = true,
}

local DOOR_WC_HOLDERS = {
	"001_StoreDoors", "001_HospitalDoors", "001_HospitalDoors1", "001_FridgeDoors",
	"001_CriminalDoor", "001_CriminalSlideDoor", "003_SubwayDoor", "001_HorseStableDoors",
}

local GROUP_TO_FLAG = {
	player = "antiPlayerFlingOn", veh = "antiVehFlingOn", vehAnchor = "antiVehAnchorOn",
	ball = "antiBallFlingOn", canoe = "antiCanoeFlingOn", jet = "antiJetFlingOn",
	heli = "antiHeliFlingOn", door = "antiDoorFlingOn", tool = "antiToolSpamOn",
	dump = "antiDumpToolsOn",
}

function F.restoreProtectGroup(group)
	local groups = group and {group} or {"player", "veh", "vehAnchor", "ball", "canoe", "jet", "heli", "door", "tool", "dump"}
	for _, g in ipairs(groups) do
		local bucket = S.protectCols[g]
		if bucket then
			for part, rec in pairs(bucket) do
				if part and part.Parent then
					pcall(function()
						if rec.col ~= nil then part.CanCollide = rec.col end
						if rec.touch ~= nil then part.CanTouch = rec.touch end
						if rec.anchor ~= nil then part.Anchored = rec.anchor end
						if rec.ltm ~= nil then part.LocalTransparencyModifier = rec.ltm end
					end)
				end
			end
			S.protectCols[g] = nil
		end
	end
end

function F.restoreProtectAudio()
	for snd, vol in pairs(S.protectAudio) do
		if snd and snd.Parent then pcall(function() snd.Volume = vol end) end
	end
	table.clear(S.protectAudio)
end

function F.protectPart(group, part, mode)
	local flag = GROUP_TO_FLAG[group]
	if flag and not V.Flags[flag] then return end
	if not part or not part:IsA("BasePart") then return end
	local ch = player and player.Character
	if ch and part:IsDescendantOf(ch) then return end
	local bucket = S.protectCols[group]
	if not bucket then bucket = {}; S.protectCols[group] = bucket end
	local rec = bucket[part]
	if not rec then
		rec = {col = part.CanCollide, touch = part.CanTouch}
		if mode == "anchor" then rec.anchor = part.Anchored end
		if mode == "hide_nocollide" then rec.ltm = part.LocalTransparencyModifier end
		bucket[part] = rec
	end
	if mode == "anchor" then
		if rec.anchor == nil then rec.anchor = part.Anchored end
		if not part.Anchored then
			pcall(function()
				part.AssemblyLinearVelocity = Vector3.zero
				part.AssemblyAngularVelocity = Vector3.zero
				part.Anchored = true
			end)
		end
	else
		if part.CanCollide or part.CanTouch then
			pcall(function() part.CanCollide = false; part.CanTouch = false end)
		end
		if mode == "hide_nocollide" and part.LocalTransparencyModifier < 0.99 then
			if rec.ltm == nil then rec.ltm = part.LocalTransparencyModifier end
			pcall(function() part.LocalTransparencyModifier = 1 end)
		end
	end
end

function F.applyProtectModel(group, container, mode)
	if not container then return end
	for _, d in ipairs(container:GetDescendants()) do
		if d:IsA("BasePart") then F.protectPart(group, d, mode) end
	end
end

function F.setAllProtections(on)
	if S.allProtectBusy then return end
	S.allProtectBusy = true
	for _, flag in ipairs(PROTECT_FLAGS) do
		if V.Setters[flag] then V.Setters[flag](on) end
	end
	if on and V.Setters.antiAfkOn then V.Setters.antiAfkOn(true) end
	if not on then
		F.restoreProtectGroup(nil)
		F.restoreProtectAudio()
		F.clearNoCollisions()
		table.clear(S.protectBangHist)
		task.delay(0.08, function()
			if not V.Flags.allProtectOn then
				pcall(F.restoreProtectGroup, nil)
				pcall(F.restoreProtectAudio)
			end
		end)
	end
	S.allProtectBusy = false
end

function F.checkAntiBang(myHRP, hum)
	if S.bangCountering or V.Flags.flyOn or S.tempAllowSit or hum.SeatPart then return end
	local now = os.clock()
	local plistOk, plist = pcall(Players.GetPlayers, Players)
	if not plistOk or type(plist) ~= "table" then return end
	for _, pl in ipairs(plist) do
		if pl ~= player and pl.Character then
			local tHRP = pl.Character:FindFirstChild("HumanoidRootPart")
			local tHum = pl.Character:FindFirstChildOfClass("Humanoid")
			if tHRP and tHum and tHum.Health > 0 and not tHum.SeatPart then
				local rel = tHRP.Position - myHRP.Position
				local dist = rel.Magnitude
				if dist < 4.8 then
					local rec = S.protectBangHist[pl]
					if not rec then
						rec = {flips = 0, lastDot = 0, stickStart = now, lastSeen = now}
						S.protectBangHist[pl] = rec
					elseif now - rec.lastSeen > 1.5 then
						rec.flips = 0; rec.stickStart = now
					end
					rec.lastSeen = now
					local dot = rel:Dot(myHRP.CFrame.LookVector)
					if rec.lastDot ~= 0 and ((dot > 0.15 and rec.lastDot < -0.15) or (dot < -0.15 and rec.lastDot > 0.15)) then
						rec.flips += 1
					end
					rec.lastDot = dot
					local bangAnim = false
					local animator = tHum:FindFirstChildOfClass("Animator")
					if animator then
						for _, tr in ipairs(animator:GetPlayingAnimationTracks()) do
							local aid = tr.Animation and tostring(tr.Animation.AnimationId or "") or ""
							local num = aid:match("%d+")
							if (num and BANG_ANIM_IDS[num]) or aid:lower():find("bang") then
								bangAnim = true; break
							end
						end
					end
					local stickTime = (dist < 3.4) and (now - rec.stickStart) or 0
					if (bangAnim or rec.flips >= 3 or stickTime >= 0.85) and now - S.lastBangCounter > 1.8 then
						S.lastBangCounter = now
						S.bangCountering = true
						rec.flips = 0
						local targetChar = pl.Character
						task.spawn(function()
							local savedCF = myHRP.CFrame
							local oldFDH = workspace.FallenPartsDestroyHeight
							pcall(function() workspace.FallenPartsDestroyHeight = 0 / 0 end)
							F.applyProtectModel("player", targetChar, "nocollide")
							local endAt = os.clock() + 0.42
							local ang = 0
							while V.alive and os.clock() < endAt and tHRP.Parent and myHRP.Parent do
								if tHum.Health <= 0 or (tHRP.Position - savedCF.Position).Magnitude > 45 then break end
								ang += 60
								myHRP.CFrame = CFrame.new(tHRP.Position) * CFrame.Angles(math.rad(ang), math.rad(ang * 0.7), 0)
								myHRP.AssemblyLinearVelocity = Vector3.new(9e6, 9e6, 9e6)
								myHRP.AssemblyAngularVelocity = Vector3.new(9e6, 9e6, 9e6)
								task.wait()
							end
							pcall(function() workspace.FallenPartsDestroyHeight = oldFDH end)
							if myHRP.Parent then
								myHRP.AssemblyLinearVelocity = Vector3.zero
								myHRP.AssemblyAngularVelocity = Vector3.zero
								myHRP.CFrame = savedCF
							end
							V.notify("Anti-Bang 360°", LF("Countered player: %s", pl.DisplayName))
							S.bangCountering = false
						end)
						return
					end
				end
			end
		end
	end
end

function F.clearNoCollisions()
	F.restoreProtectGroup(nil)
	F.restoreProtectAudio()
	table.clear(S.protectBangHist)
	local ch = player and player.Character
	if ch then
		for _, d in ipairs(ch:GetDescendants()) do
			if d:IsA("NoCollisionConstraint") and d.Name == "VexroNoCol" then pcall(function() d:Destroy() end) end
		end
	end
end

function F.spawnVehicleById(entry)
	local id = type(entry) == "table" and entry.id or tostring(entry)
	local kind = type(entry) == "table" and entry.kind or "car"
	local ok = false
	if kind == "air" then ok = F.invokeRem("SpawnAirVehicle", id)
	elseif kind == "boat" then ok = F.fireRE("1Ca1r", "PickingBoat", id)
	else
		ok = F.fireRE("1Ca1r", "PickingCar", id)
		if not ok then task.spawn(function() pcall(F.invokeRem, "SpawnVehicle", id) end) end
	end
	V.notify(ok and "Vehicle Requested" or "Spawn Failed", ok and LF("Requested vehicle: %s", id) or "Vehicle remote is currently unavailable.")
end

function F.playHouseMusicById(idText)
	local num = tonumber(tostring(idText or ""):match("%d+"))
	if not num then V.notify("Invalid ID", "Please enter a valid numeric Roblox Audio ID."); return end
	local sent = F.fireRE("1Player1sHous1e", "PickHouseMusicText", tostring(num))
	local lot = F.getOwnHouse()
	local hm = lot and lot:FindFirstChild("HousePickedByPlayer") and lot.HousePickedByPlayer:FindFirstChild("HouseModel")
	if hm then
		local sel = hm:FindFirstChild("MusicSelect", true)
		if sel and sel:IsA("RemoteEvent") then pcall(function() sel:FireServer(num) end); sent = true end
		local ply = hm:FindFirstChild("MusicPlay", true)
		if ply and ply:IsA("RemoteEvent") then pcall(function() ply:FireServer() end) end
	end
	V.notify(sent and "Music Requested" or "No House Found", sent and LF("Sent house audio ID %d (House Music pass may apply).", num) or "Claim a house first before playing house music.")
end

local function isBanBlocker(obj)
	if not obj then return false end
	local n = obj.Name
	return n == "BannedBlock" or n == "SoftBannedBlock" or n == "BanBlock" or n:find("BannedBlock", 1, true) ~= nil
end

local function disableObjCollision(obj)
	if obj:IsA("BasePart") then
		pcall(function() obj.CanCollide = false; obj.CanTouch = false end)
	end
	for _, d in ipairs(obj:GetDescendants()) do
		if d:IsA("BasePart") then pcall(function() d.CanCollide = false; d.CanTouch = false end) end
	end
end

function F.triggerHouseBanShield(lot)
	if not V.alive then return end
	local _, hum, hrp = F.getChar()
	if not hum or not hrp then return end
	local now = os.clock()
	local nearHouse = (lot and S.lastHouseLot == lot and (now - S.lastHouseAt) < 2.5 and S.lastHouseCF)
		or (lot and (hrp.Position - lot:GetPivot().Position).Magnitude < 135 and hrp.Position.Y > -40 and hrp.CFrame)
	if not nearHouse then return end
	S.banKeepCF = nearHouse
	S.banKeepUntil = now + 1.35
	S.banRespawnUntil = now + 3.5
	pcall(function()
		hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		if hum.Health > 0 and hum.Health < hum.MaxHealth then hum.Health = hum.MaxHealth end
	end)
	if now - S.lastBanToast > 2.5 then
		S.lastBanToast = now
		V.notify("House Ban Blocked", "Removed house ban & kept your position.")
	end
end

function F.syncHouseBanGuard()
	local need = V.Flags.antiBanHouseOn or (next(S.unbannedLots) ~= nil)
	if not need then
		if S.lotBanConn then pcall(function() S.lotBanConn:Disconnect() end); S.lotBanConn = nil end
		return
	end
	if S.lotBanConn then return end
	local lots = workspace:FindFirstChild("001_Lots")
	if not lots then return end
	S.lotBanConn = track(lots.DescendantAdded:Connect(function(obj)
		if not V.alive then return end
		if not (V.Flags.antiBanHouseOn or next(S.unbannedLots) ~= nil) then return end
		if isBanBlocker(obj) then
			local ownerLot = obj
			while ownerLot and ownerLot.Parent ~= lots do ownerLot = ownerLot.Parent end
			if V.Flags.antiBanHouseOn or (ownerLot and S.unbannedLots[ownerLot]) then
				disableObjCollision(obj)
				F.triggerHouseBanShield(ownerLot)
				task.defer(function() pcall(function() obj:Destroy() end) end)
			end
		end
	end))
end

function F.unbanLot(lot)
	if not lot or not lot.Parent then return 0 end
	local removed = 0
	for _, d in ipairs(lot:GetDescendants()) do
		if isBanBlocker(d) then
			removed += 1
			pcall(function() d:Destroy() end)
		elseif d:IsA("BasePart") and (d.Name == "PropertyPropBlocking" or d.Name:find("Barrier", 1, true)) then
			pcall(function() d.CanCollide = false; d.CanTouch = false end)
		elseif d.Name == "BannedPlayers" and d:IsA("Folder") and player then
			for _, entry in ipairs(d:GetChildren()) do
				if entry.Name == player.Name or entry.Name == tostring(player.UserId) then
					removed += 1
					pcall(function() entry:Destroy() end)
				end
			end
		end
	end
	local hm = lot:FindFirstChild("HousePickedByPlayer") and lot.HousePickedByPlayer:FindFirstChild("HouseModel")
	if hm and player then
		for _, rn in ipairs({"Permissions:Allow", "Permissions:SoftAllow"}) do
			local rem = hm:FindFirstChild(rn)
			if rem and rem:IsA("RemoteEvent") then pcall(function() rem:FireServer(player) end) end
		end
	end
	if player then F.fireRE("1Player1sHous1e", "UnBanPlayerFromHouse", player) end
	S.unbannedLots[lot] = true
	F.syncHouseBanGuard()
	return removed
end

function F.unbanAllHouses(silent)
	local lots = workspace:FindFirstChild("001_Lots")
	local total = 0
	if lots then
		for _, lot in ipairs(lots:GetChildren()) do
			total += F.unbanLot(lot)
		end
	end
	if not silent then
		V.notify("House Unbanned", LF("Cleared %d ban block(s) across all houses.", total))
	end
	return total
end

function F.banAllHouse(disallow)
	local playersList = {}
	for _, p in ipairs(Players:GetPlayers()) do if p ~= player then playersList[#playersList + 1] = p end end
	if #playersList == 0 then V.notify("No Players", "No other players to update."); return end
	local lot = F.getOwnHouse()
	local hm = lot and lot:FindFirstChild("HousePickedByPlayer") and lot.HousePickedByPlayer:FindFirstChild("HouseModel")
	local rem = hm and hm:FindFirstChild(disallow and "Permissions:Disallow" or "Permissions:Allow")
	for _, p in ipairs(playersList) do
		if rem and rem:IsA("RemoteEvent") then pcall(function() rem:FireServer(p) end) end
		F.fireRE("1Player1sHous1e", disallow and "BanPlayerFromHouse" or "UnBanPlayerFromHouse", p)
	end
	V.notify("House Permissions", disallow and "Sent disallow request for all players." or "Sent allow request for all players.")
end

function F.serverHop(lowest)
	local tp = TeleportService or bhSvc("TeleportService")
	if not tp then V.notify("Unavailable", "TeleportService is unavailable."); return end
	task.spawn(function()
		local url = string.format("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&limit=50", game.PlaceId, lowest and "Asc" or "Desc")
		local ok, rawBody = pcall(function() return game:HttpGet(url) end)
		local dok, decoded = pcall(function() return HttpService:JSONDecode(rawBody) end)
		if not ok or not dok or type(decoded) ~= "table" or type(decoded.data) ~= "table" then V.notify("Server Hop Failed", "Could not fetch public server list."); return end
		local candidates = {}
		for _, srv in ipairs(decoded.data) do
			if srv.id ~= game.JobId and (srv.playing or 0) < (srv.maxPlayers or 32) then candidates[#candidates + 1] = srv end
		end
		if #candidates == 0 then V.notify("Server Hop Failed", "No suitable open server was found."); return end
		local chosen = lowest and candidates[1] or candidates[math.random(1, #candidates)]
		pcall(function() tp:TeleportToPlaceInstance(game.PlaceId, chosen.id, player) end)
	end)
end

function F.buildPlayerTab(p)
	p:Section("Movement")
	p:Toggle("walkSpeedOn", "Custom WalkSpeed", false, function(on)
		local _, hum = F.getChar()
		if hum then
			if on then S.origWalkSpeed = S.origWalkSpeed or hum.WalkSpeed; hum.WalkSpeed = V.Flags.walkSpeedVal
			else hum.WalkSpeed = S.origWalkSpeed or 16 end
		end
	end)
	p:Slider("walkSpeedVal", "WalkSpeed", 16, 200, 32, 2, "x")
	p:Toggle("jumpPowerOn", "Custom JumpPower", false, function(on)
		local _, hum = F.getChar()
		if hum then
			if on then hum.UseJumpPower = true; hum.JumpPower = V.Flags.jumpPowerVal
			else hum.JumpPower = S.origJumpPower or 50 end
		end
	end)
	p:Slider("jumpPowerVal", "JumpPower", 50, 250, 80, 5, "x")
	p:Toggle("flyOn", "Fly", false, function(on) if not on then F.clearFly() end end)
	p:Slider("flySpeedVal", "Fly Speed", 20, 250, 65, 5, "x")
	p:Toggle("noclipOn", "Noclip", false, function(on)
		if not on then
			for part, col in pairs(S.origCollide) do if part and part.Parent then pcall(function() part.CanCollide = col end) end end
			table.clear(S.origCollide)
		end
	end)
	p:Toggle("infJumpOn", "Infinite Jump", false)
	p:Toggle("gravityOn", "Custom Gravity", false, function(on) if not on and S.origGravity then pcall(function() workspace.Gravity = S.origGravity end) end end)
	p:Slider("gravityVal", "Gravity", 10, 300, 196, 2, "g")
	p:Section("Utilities")
	p:Toggle("antiSitOn", "Anti-Sit", false, function(on)
		local _, hum = F.getChar()
		if hum then pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, not on) end); if on then hum.Sit = false end end
	end)
	p:Toggle("antiAfkOn", "Anti-AFK", true)
	p:Toggle("clickTpOn", "Click Teleport (Ctrl + Click)", false)
end

function F.buildProtectionTab(p)
	p:Section("Master Control")
	p:Toggle("allProtectOn", "All Protection", false, function(on) F.setAllProtections(on) end)
	p:Section("Anti-Fling & Force Sit")
	p:Toggle("antiPlayerFlingOn", "Anti-Player Fling", false, function(on) if not on then F.restoreProtectGroup("player") end end)
	p:Toggle("antiVoidOn", "Anti-Void Auto-Recover", false)
	p:Toggle("antiForceSitOn", "Anti-Sit / Grab / Couch Trap", false, function(on)
		local _, hum = F.getChar()
		if hum then pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, not on) end) end
	end)
	p:Toggle("antiBangOn", "Anti-Bang 360° (Fling Attacker)", false, function(on) if not on then table.clear(S.protectBangHist) end end)
	p:Section("Vehicles & World Protection")
	p:Toggle("antiVehFlingOn", "Anti-Vehicle Fling", false, function(on) if not on then F.restoreProtectGroup("veh") end end)
	p:Toggle("antiVehAnchorOn", "Anti-Vehicle Anchor", false, function(on) if not on then F.restoreProtectGroup("vehAnchor") end end)
	p:Toggle("antiBallFlingOn", "Anti-Ball & Prop Fling", false, function(on) if not on then F.restoreProtectGroup("ball") end end)
	p:Toggle("antiCanoeFlingOn", "Anti-Canoe Fling", false, function(on) if not on then F.restoreProtectGroup("canoe") end end)
	p:Toggle("antiJetFlingOn", "Anti-Jet Fling", false, function(on) if not on then F.restoreProtectGroup("jet") end end)
	p:Toggle("antiHeliFlingOn", "Anti-Helicopter Fling", false, function(on) if not on then F.restoreProtectGroup("heli") end end)
	p:Toggle("antiDoorFlingOn", "Anti-Door Fling", false, function(on) if not on then F.restoreProtectGroup("door") end end)
	p:Section("Tool & Spam Protection")
	p:Toggle("antiToolSpamOn", "Anti-Tool Spam", false, function(on) if not on then F.restoreProtectGroup("tool") end end)
	p:Toggle("antiDumpToolsOn", "Anti-Dump Tools", false, function(on) if not on then F.restoreProtectGroup("dump") end end)
	p:Toggle("antiAudioSpamOn", "Anti-Audio Spam", false, function(on) if not on then F.restoreProtectAudio() end end)
	p:Info("Protects against bang, player, vehicle, jet, helicopter, canoe, door, ball and tool/audio spam.")
end

function F.buildVisualsTab(p)
	p:Section("ESP")
	p:Toggle("playerEspOn", "Player ESP", false, function() F.syncPlayerEsp() end)
	p:Toggle("houseEspOn", "Claimed House ESP", false, function() F.syncHouseEsp() end)
	p:Section("Environment")
	p:Dropdown("dayNightMode", "Day / Night Preset", {
		{v = "default", label = "Game Default"}, {v = "day", label = "Day (14:00)"},
		{v = "sunset", label = "Sunset (18:12)"}, {v = "night", label = "Night (00:00)"},
	}, "default", function(v)
		if v == "default" and not V.Flags.customTimeOn then F.restoreLighting() else F.applyLighting() end
	end)
	p:Toggle("customTimeOn", "Lock Custom Time", false, function(on)
		if not on and (V.Flags.dayNightMode or "default") == "default" then F.restoreLighting() else F.applyLighting() end
	end)
	p:Slider("timeVal", "Time of Day", 0, 24, 14, 1, "h")
	p:Toggle("fullbrightOn", "Fullbright", false, function(on)
		if not on then F.restoreLighting() end
		F.applyLighting()
	end)
end

function F.buildTeleportTab(p)
	p:Section("Players & Houses")
	p:Button("Teleport to Player", "Select Player", function()
		F.pickPlayerModal("Select Player to Teleport", function(target)
			local tHRP = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
			if tHRP then F.tpCF(tHRP.CFrame * CFrame.new(0, 2, 3)); V.notify("Teleported", LF("Teleported to %s.", target.DisplayName))
			else V.notify("Teleport Failed", "Target player has no active character.") end
		end)
	end, 150)
	p:Button("Teleport to Claimed House", "Claimed Houses", function()
		local items = F.getClaimedLots()
		if #items == 0 then V.notify("No Houses", "No claimed houses found right now."); return end
		F.openSearchModal("Claimed Houses", items, function(item)
			F.tpCF(CFrame.new(item.pos + Vector3.new(0, 6, 0))); V.notify("Teleported", LF("Teleported to house #%d.", item.index))
		end)
	end, 150)
	p:Button("Teleport to Any Lot (1-35)", "All Lots", function()
		local lots = workspace:FindFirstChild("001_Lots")
		if not lots then V.notify("Unavailable", "House lots folder was not found."); return end
		local items = {}
		for i, lot in ipairs(lots:GetChildren()) do
			items[#items + 1] = {index = i, pos = lot:GetPivot().Position, label = LF("Lot #%d (%s)", i, lot.Name)}
		end
		F.openSearchModal("All House Lots", items, function(item)
			F.tpCF(CFrame.new(item.pos + Vector3.new(0, 6, 0))); V.notify("Teleported", LF("Teleported to Lot #%d.", item.index))
		end)
	end, 150)
	p:Section("Map & Waypoint")
	p:Button("Teleport to Location", "Browse Places", function()
		local wc = workspace:FindFirstChild("WorkspaceCom")
		local items = {}
		for _, loc in ipairs(LANDMARKS) do
			local pos = loc.pos
			if loc.wc and wc then local obj = wc:FindFirstChild(loc.wc); if obj then pos = obj:GetPivot().Position + Vector3.new(0, 6, 0) end end
			items[#items + 1] = {label = L(loc.name), pos = pos}
		end
		F.openSearchModal("Map Locations", items, function(item) F.tpCF(CFrame.new(item.pos)); V.notify("Teleported", item.label) end)
	end, 150)
	p:Button("Save Current Position", "Save Waypoint", function()
		local _, _, hrp = F.getChar()
		if hrp then S.waypoint = hrp.CFrame; V.notify("Waypoint Saved", "Current position saved.")
		else V.notify("Save Failed", "Character is not loaded yet.") end
	end, 150)
	p:Button("Return to Waypoint", "Teleport", function()
		if S.waypoint then F.tpCF(S.waypoint) else V.notify("No Waypoint", "Save a position first.") end
	end, 150)
end

function F.buildAvatarTab(p)
	p:Section("Copy & Asset ID")
	p:Button("Copy Player Outfit", "Select Player", function() F.pickPlayerModal("Copy Player Outfit", F.copyOutfitFrom) end, 150)
	local assetIn = p:Input("Catalog Asset ID", "Asset or Bundle ID", "")
	S.inputs.assetId = assetIn
	p:Button("Wear Accessory / Hat / Face", "Wear Asset", function()
		local id = tonumber(tostring(assetIn.Text):match("%d+"))
		if not id then V.notify("Invalid ID", "Enter a valid numeric Asset ID."); return end
		local ok = F.invokeRem("Wear", id)
		V.notify(ok and "Equipped" or "Action Failed", ok and LF("Applied asset %d.", id) or "Could not apply this asset.")
	end, 150)
	p:Button("Wear Shirt / Pants by ID", "Shirt / Pants", function()
		local id = tonumber(tostring(assetIn.Text):match("%d+"))
		if not id then V.notify("Invalid ID", "Enter a valid numeric Asset ID."); return end
		V.modal("Choose Clothing Type", function(list, close)
			local b1 = V.button(list, "Wear as Shirt", function()
				close(); local ok = F.invokeRem("WearShirt", id)
				V.notify(ok and "Equipped" or "Action Failed", ok and LF("Applied shirt %d.", id) or "Could not apply shirt.")
			end, 354); b1.Size = UDim2.new(1, -8, 0, 38)
			local b2 = V.button(list, "Wear as Pants", function()
				close(); local ok = F.invokeRem("WearPants", id)
				V.notify(ok and "Equipped" or "Action Failed", ok and LF("Applied pants %d.", id) or "Could not apply pants.")
			end, 354); b2.Size = UDim2.new(1, -8, 0, 38)
			local b3 = V.button(list, "Wear as Bundle", function()
				close(); local ok = F.invokeRem("WearBundle", id)
				V.notify(ok and "Equipped" or "Action Failed", ok and LF("Applied bundle %d.", id) or "Could not apply bundle.")
			end, 354); b3.Size = UDim2.new(1, -8, 0, 38)
		end, 390, 260)
	end, 150)
	p:Button("Reset Original Avatar", "Reset", function() F.fireRem("ResetCharacterAppearance"); V.notify("Avatar Reset", "Requested avatar appearance reset.") end, 150)

	p:Section("Body Scale & Animation Packs")
	p:Button("Body Size Step", "Grow (+)", function() F.fireRem("IncrementBodySize", true) end, 130)
	p:Button("Body Size Step Down", "Shrink (-)", function() F.fireRem("IncrementBodySize", false) end, 130)
	p:Toggle("localScaleOn", "Client Body Scale Override", false, function(on)
		if not on then
			local _, hum = F.getChar()
			if hum then
				for _, prop in ipairs({"BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale"}) do
					local nv = hum:FindFirstChild(prop)
					if nv and nv:IsA("NumberValue") then pcall(function() nv.Value = 1 end) end
				end
			end
		end
	end)
	p:Slider("localScaleVal", "Client Scale", 0.4, 2.5, 1.0, 0.1, "x")
	p:Button("Animation Packs", "Choose Pack", function()
		local items = {}
		for _, pack in ipairs(S.animPacks or {}) do
			items[#items + 1] = {label = LF("Bundle %s (Walk %s)", tostring(pack.bundleId or "?"), tostring(pack.Walk or "?")), pack = pack}
		end
		if #items == 0 then V.notify("Unavailable", "Animation pack catalog did not load."); return end
		F.openSearchModal("Animation Packs", items, function(item)
			local ok = item.pack.bundleId and F.invokeRem("WearBundle", tonumber(item.pack.bundleId))
			local appliedLocal = F.applyLocalAnimPack(item.pack)
			V.notify("Animation Pack", (ok or appliedLocal) and "Animation pack applied." or "Could not apply animation pack.")
		end)
	end, 150)

	p:Section("Saved Outfits")
	local outfitNameIn = p:Input("Outfit Name", "My Outfit", "")
	p:Button("Save Current Outfit", "Save Local", function() F.saveCurrentOutfit(outfitNameIn.Text) end, 150)
	p:Button("Load / Manage Saved Outfits", "Open Outfits", function()
		local listOutfits = F.readSavedOutfits()
		local items = {}
		for idx, o in ipairs(listOutfits) do items[#items + 1] = {label = LF("#%d %s (%d items)", idx, tostring(o.name), #(o.accessories or {})), outfit = o} end
		for slot = 1, 6 do items[#items + 1] = {label = LF("Game Slot #%d", slot), slot = slot} end
		F.openSearchModal("Saved Outfits", items, function(item)
			if item.outfit then F.applySavedOutfit(item.outfit)
			elseif item.slot then pcall(F.invokeRem, "LoadOutfit", item.slot); V.notify("Outfit Loaded", LF("Requested game slot #%d.", item.slot)) end
		end)
	end, 150)

	p:Section("Roleplay Name, Bio, RGB & Aura")
	local rpNameIn = p:Input("Roleplay Name", "Enter RP Name", "")
	p:Button("Apply RP Name", "Set Name", function() F.fireRE("1RPNam1eTex1t", "RolePlayName", rpNameIn.Text or ""); V.notify("Updated", "Roleplay name updated.") end, 130)
	local rpBioIn = p:Input("Roleplay Bio", "Enter RP Bio", "")
	p:Button("Apply RP Bio", "Set Bio", function() F.fireRE("1RPNam1eTex1t", "RolePlayBio", rpBioIn.Text or ""); V.notify("Updated", "Roleplay bio updated.") end, 130)
	p:Button("Apply Vexro RP Tag", "Vexro RP", function() F.applyBrandingRP(); V.notify("Updated", "Applied Vexro RP Name & Bio.") end, 130)
	p:Toggle("rgbBodyOn", "RGB Body Color", false)
	p:Toggle("rgbHairOn", "RGB Hair / Accessory", false)
	p:Toggle("rgbNameOn", "RGB RP Name Color", false)
	p:Toggle("rgbBioOn", "RGB RP Bio Color", false)
	p:Slider("rgbSpeedVal", "RGB Speed", 0.5, 5.0, 1.5, 0.5, "x")
	p:Dropdown("auraMode", "Visual Aura (Client)", {
		{v = "none", label = "None"}, {v = "fire", label = "Fire Aura"}, {v = "smoke", label = "Smoke Aura"},
		{v = "radioactive", label = "Radioactive Aura"}, {v = "halo", label = "Halo Ring"},
	}, "none", function() F.ensureAura() end)
	p:Toggle("auraOn", "Enable Visual Aura", false, function() F.ensureAura() end)
end

function F.buildTrollTab(p)
	p:Section("Target Player")
	p:Stat("Selected Target", F.targetLabel)
	p:Button("Choose Target Player", "Select Target", function()
		F.pickPlayerModal("Select Troll Target", function(pl) S.targetName = pl.Name; V.notify("Target Selected", LF("Target set to %s.", pl.DisplayName)) end)
	end, 150)
	p:Section("Target Actions")
	p:Toggle("spectateOn", "Spectate Target", false, function(on)
		local cam = workspace.CurrentCamera
		local t = F.getTarget()
		local _, myHum = F.getChar()
		if on and cam and t and t.Character then
			local hum = t.Character:FindFirstChildOfClass("Humanoid")
			if hum then S.origCameraSub = S.origCameraSub or cam.CameraSubject; cam.CameraSubject = hum end
		elseif not on and cam and myHum then cam.CameraSubject = myHum end
	end)
	p:Toggle("orbitOn", "Orbit Target", false)
	p:Slider("orbitRadius", "Orbit Radius", 2, 25, 6, 1, "m")
	p:Slider("orbitSpeed", "Orbit Speed", 1, 15, 4, 1, "x")
	p:Toggle("followOn", "Follow Target", false)
	p:Toggle("sitOnHeadOn", "Sit on Target Head", false, function(on) local _, h = F.getChar(); if not on and h then h.Sit = false end end)
	p:Toggle("emoteMimicOn", "Mimic Target Emote", false, function(on)
		if not on then for _, tr in ipairs(S.animTracks) do pcall(function() tr:Stop() end) end; table.clear(S.animTracks) end
	end)
	p:Dropdown("trollMethod", "Bring / Kill / Jail Method", {
		{v = "couch", label = "Couch (Upright)"},
		{v = "bus", label = "SchoolBus (Auto-Spawn & Sit)"},
		{v = "prop", label = "Prop (8-Seat Bleachers · No Move)"},
	}, "couch")
	p:Button("Bring Target", "Bring", function()
		local m = V.Flags.trollMethod or "couch"
		if m == "bus" then F.busAction("bring") elseif m == "prop" then F.propAction("bring") else F.couchAction("bring") end
	end, 130)
	p:Button("Kill Target (Void)", "Kill", function()
		local m = V.Flags.trollMethod or "couch"
		if m == "bus" then F.busAction("kill") elseif m == "prop" then F.propAction("kill") else F.couchAction("kill") end
	end, 130)
	p:Dropdown("jailRoom", "Jail Room", {
		{v = "gravityRoom", label = "Underground Dark Chamber"},
		{v = "policeBox", label = "Police Vault (0 Exit)"},
	}, "gravityRoom")
	p:Button("Jail Target (Sealed Room)", "Jail", function()
		local m = V.Flags.trollMethod or "couch"
		if m == "bus" then F.busAction("jail") elseif m == "prop" then F.propAction("jail") else F.couchAction("jail") end
	end, 130)
	p:Toggle("loopJailOn", "Loop Jail Target", false)
	p:Button("Fling Target", "Fling", function() F.flingTarget() end, 130)
	p:Toggle("ballFlingOn", "Ball Fling", false, function(on)
		if on then F.syncBallFling() else F.clearBallFling() end
	end)
	p:Button("Kill Target by Car (Auto)", "Car Attack", F.carKillAction, 130)
	p:Button("Prop Kill Target (Void)", "Prop Kill", function() F.propAction("kill") end, 130)
	p:Button("Send Follow Baby (Target)", "Send Baby", function()
		local t = F.getTarget()
		if not t then V.notify("No Target", "Select a target first."); return end
		F.fireRE("1Bab1yFollo1w", "SpawnChild", "Boy"); task.wait(0.2); F.fireRE("1Bab1yFollo1w", "CharacterFollowSpawnPlayer", t.Name)
	end, 130)

	p:Section("Self & Client-Screen Visuals")
	p:Toggle("spinSelfOn", "Spin Self", false)
	p:Slider("spinSpeed", "Spin Speed", 5, 80, 25, 5, "x")
	p:Toggle("funnyWalkOn", "Funny Walk", false)
	p:Dropdown("everyoneSizeMode", "Everyone Size (Client Screen)", {
		{v = "normal", label = "Normal"}, {v = "dwarf", label = "Make Everyone Dwarf"}, {v = "giant", label = "Make Everyone Giant"},
	}, "normal", function(v) if v == "normal" or not V.Flags.everyoneSizeOn then F.restoreEveryoneSize() end end)
	p:Toggle("everyoneSizeOn", "Apply Everyone Size (Client)", false, function(on) if not on then F.restoreEveryoneSize() end end)
	p:Toggle("skyRainOn", "Sky Item Rain (Client Screen)", false, function(on) if not on then F.clearSkyRain() end end)
	p:Slider("skyRainRate", "Rain Intensity", 1, 10, 4, 1, "x")
	p:Toggle("partBlackHoleOn", "Unanchored Part Orbit", false, function(on)
		if on then F.startBlackHole() else F.clearBlackHole() end
	end)
	p:Toggle("doorTornadoOn", "Door Tornado (Click Players to Fling)", false, function(on)
		if on then F.startDoorTornado() else F.clearDoorTornado() end
	end)
	p:Info("Door Tornado throws unanchored doors around target/self or any clicked player.")
	p:Info("Dwarf/Giant and Sky Item Rain render strictly on your own screen.")
end

function F.buildOpTab(p)
	p:Section("Mass Actions (All Players)")
	p:Button("Bring All Players", "Bring All", function() F.massBringAction() end, 130)
	p:Button("Kill All Players", "Kill All", function() F.massKillAction() end, 130)
	p:Button("Jail All Players", "Jail All", function() F.massJailAction() end, 130)
	p:Button("Fling All Players", "Fling All", function() F.flingAllAction() end, 130)
	p:Button("Car Attack All Players", "Car Kill All", function() F.carKillAllAction() end, 130)
	p:Button("Prop Kill All Players", "Prop Kill All", function() F.propBatch("kill") end, 130)
	p:Button("Stop Mass Action", "Stop All", function() F.stopMassAction() end, 130)
	p:Info("Uses your selected method (Couch / SchoolBus / Prop) and Jail Room from the Troll tab.")

	p:Section("Loop Mass Actions")
	p:Toggle("loopKillAllOn", "Loop Kill All", false)
	p:Toggle("loopJailAllOn", "Loop Jail All", false)
	p:Toggle("loopFlingAllOn", "Loop Fling All", false)

	p:Section("Server Audio & Sound Spam")
	local audioIn = p:Input("Sound Audio ID", "Enter Roblox Audio ID", "675587093")
	S.inputs.audioId = audioIn
	p:Dropdown("audioPreset", "Sound Preset", {
		{v = "675587093", label = "Nuclear Siren"},
		{v = "6314880174", label = "Vine Boom"},
		{v = "268116333", label = "Loud Horn"},
		{v = "91412024101709", label = "Horror Scream"},
	}, "675587093", function(val)
		if audioIn and audioIn.Parent then audioIn.Text = tostring(val) end
	end)
	p:Button("Play Audio All Players", "Play Audio", function() F.playAudioAll(false) end, 130)
	p:Toggle("loopAudioAllOn", "Loop Audio All Players", false)

	p:Section("Chaos, Bomb & Server Lag")
	p:Toggle("bombSpamOn", "C4 / Bomb Spam", false, function(on)
		if not on then F.fireRE("1Clea1rTool1s", "ClearAllTools") end
	end)
	p:Toggle("serverLagOn", "Server Lag (FireHose / Tools)", false, function(on)
		if not on then F.fireRE("1Clea1rTool1s", "ClearAllTools") end
	end)
	p:Button("FireHose Burst (Heavy Lag)", "Burst Lag", function() F.fireHoseBurstAction() end, 130)
	p:Button("Follow Baby All Players", "Baby All", function() F.babyAllAction() end, 130)
	p:Toggle("allDoorbellSpamOn", "Loop All House Doorbells", false)
	p:Toggle("rpFloodOn", "RP Name / Bio Flood", false)
	p:Dropdown("propChaosType", "Prop Chaos Type", {
		{v = "FurnitureBleachers", label = "8-Seat Bleachers"},
		{v = "BigGunBunker", label = "Big Gun Bunker"},
		{v = "TorchFireLong", label = "Long Torch Fire"},
		{v = "HorseBigBrown", label = "Big Horse"},
	}, "FurnitureBleachers")
	p:Toggle("propChaosOn", "Prop Chaos Trail (All Players)", false, function(on)
		if not on then
			F.fireRE("1Clea1rTool1s", "ClearAllProps")
			F.fireRE("1Clea1rTool1s", "ClearAllTools")
		end
	end)
	local chatIn = p:Input("Chat Spam Text", "Enter spam message", "Vexro Hub on top!")
	S.inputs.chatSpamMsg = chatIn
	p:Toggle("chatSpamOn", "Chat Spam (Server)", false)

	p:Section("House Permissions (All Players)")
	p:Button("Ban All Players from House", "Ban All", function() F.banAllHouse(true) end, 140)
	p:Button("Unban All Players from House", "Unban All", function() F.banAllHouse(false) end, 140)
	p:Button("Unban Self from All Houses", "Unban Self All", function() F.unbanAllHouses(false) end, 140)
end

function F.buildHouseTab(p)
	p:Section("Your House Controls")
	p:Button("Lock / Unlock Doors", "Toggle Lock", function() F.fireRE("1Player1sHous1e", "LockDoors"); V.notify("House", "Toggled house door lock.") end, 140)
	p:Button("Open / Close Curtains", "Curtains", function() F.fireRE("1Player1sHous1e", "Curtains"); V.notify("House", "Toggled house curtains.") end, 140)
	p:Button("Open / Close Garage", "Garage", function() F.fireRE("1Player1sHous1e", "GarageDoor"); V.notify("House", "Toggled garage door.") end, 140)
	p:Toggle("rgbHouseOn", "RGB House Paint", false)
	p:Section("Permissions & Barriers")
	p:Button("Unban Self from Player's House", "Pick House", function()
		local items = F.getClaimedLots()
		if #items == 0 then V.notify("No Houses", "No claimed houses found right now."); return end
		table.sort(items, function(a, b)
			if a.banned ~= b.banned then return a.banned == true end
			return a.index < b.index
		end)
		for _, it in ipairs(items) do
			if it.banned then it.label = LF("[BAN] %s", it.label) end
		end
		F.openSearchModal("Unban Self from House", items, function(item)
			F.unbanLot(item.lot)
			V.notify("House Unbanned", LF("Removed ban from %s (re-ban blocked).", item.owner))
		end)
	end, 140)
	p:Toggle("antiBanHouseOn", "Anti-House Ban", false, function(on)
		if on then F.unbanAllHouses(true) end
		F.syncHouseBanGuard()
	end)
	p:Toggle("noclipHouseDoorsOn", "No-Clip House Doors & Barriers", false, function(on)
		if not on then
			local lots = workspace:FindFirstChild("001_Lots")
			if lots then
				for _, d in ipairs(lots:GetDescendants()) do
					if d:IsA("BasePart") and d:GetAttribute("VexroDoorNoClip") then d.CanCollide = true; d:SetAttribute("VexroDoorNoClip", nil) end
				end
			end
		end
	end)
	p:Toggle("doorbellSpamOn", "Loop Nearest Doorbell", false)
	p:Section("House Music")
	local musicIn = p:Input("Music Audio ID", "Enter Roblox Sound ID", "")
	p:Button("Play Custom House Music", "Play ID", function() F.playHouseMusicById(musicIn.Text) end, 140)
	p:Button("Brookhaven Music Library", "Browse Tracks", function()
		local items = {}
		for _, tr in ipairs(S.musics or {}) do items[#items + 1] = {label = string.format("%s [%s]", tr.name, tostring(tr.id)), id = tr.id} end
		if #items == 0 then V.notify("Unavailable", "Music catalog did not load."); return end
		F.openSearchModal("Brookhaven Music Library", items, function(item) musicIn.Text = tostring(item.id); F.playHouseMusicById(item.id) end)
	end, 140)
	p:Button("Stop House Music", "Stop", function()
		local lot = F.getOwnHouse()
		local hm = lot and lot:FindFirstChild("HousePickedByPlayer") and lot.HousePickedByPlayer:FindFirstChild("HouseModel")
		local st = hm and hm:FindFirstChild("MusicStop", true)
		if st and st:IsA("RemoteEvent") then pcall(function() st:FireServer() end) end
		F.fireRE("1Player1sHous1e", "PickHouseMusicText", "0"); V.notify("Music", "Requested stopping house music.")
	end, 140)
end

function F.buildVehicleTab(p)
	p:Section("Spawn & Management")
	p:Button("Spawn Vehicle", "Vehicle List", function()
		local list = S.vehicles or FALLBACK_VEHICLES
		local items = {}
		local kindMap = {car = "Car", nonmotor = "Non-Motor", boat = "Boat", air = "Air"}
		for _, v in ipairs(list) do
			local kRaw = tostring(v.kind or "car")
			local kLbl = L(kindMap[kRaw:lower()] or kRaw)
			items[#items + 1] = {label = string.format("%s  [%s]", v.id, kLbl), id = v.id, kind = v.kind}
		end
		F.openSearchModal("Spawn Vehicle", items, F.spawnVehicleById)
	end, 150)
	p:Button("Despawn All Vehicles", "Despawn", function()
		F.fireRE("1Ca1r", "DeleteAllVehicles"); F.fireRem("DespawnAirVehicles"); V.notify("Vehicles", "Requested vehicle removal.")
	end, 150)
	p:Button("Teleport Inside My Vehicle", "Sit in Car", function()
		local car, seat = F.getOwnVehicle()
		if car and seat then F.tpCF(seat.CFrame * CFrame.new(0, 2, 0)) else V.notify("No Vehicle", "Spawn a vehicle first.") end
	end, 150)
	p:Section("Speed, RGB & Car Fly")
	p:Toggle("carSpeedOn", "Custom Car Speed / Boost", false, function(on)
		local _, s = F.getOwnVehicle()
		if not on then F.restoreSeatStats(s) end
	end)
	p:Slider("carSpeedVal", "Car Speed", 50, 350, 120, 10, "x")
	p:Slider("carTurnVal", "Car Turn Sensitivity", 1, 10, 5, 1, "x")
	p:Toggle("carFlyOn", "Car Fly", false, function(on) if not on then F.clearVehicleFly() end end)
	p:Slider("carFlySpeed", "Car Fly Speed", 30, 300, 100, 10, "x")
	p:Toggle("autoUnflipOn", "Auto-Unflip Vehicle", false)
	p:Toggle("rgbCarOn", "RGB Car Color", false)
	p:Section("Vehicle Controls & World")
	p:Button("Toggle Hazard Lights", "Hazards", function() if not F.invokeRem("ToggleHazardLights") then F.fireRE("1Player1sCa1r", "HazardLights") end end, 140)
	p:Button("Toggle Headlights", "Headlights", function() if not F.invokeRem("ToggleHeadLights") then F.fireRE("1Player1sCa1r", "Headlights") end end, 140)
	p:Button("Bring Unanchored Map Cars", "Bring Cars", function()
		local _, _, hrp = F.getChar(); local vf = workspace:FindFirstChild("Vehicles")
		if not hrp or not vf then V.notify("Unavailable", "No vehicles folder found."); return end
		local n = 0
		for _, m in ipairs(vf:GetChildren()) do
			if m:IsA("Model") then n += 1; pcall(function() m:PivotTo(hrp.CFrame * CFrame.new((n % 4) * 14 - 21, 3, -18 - math.floor(n / 4) * 16)) end) end
		end
		V.notify("Vehicles", LF("Moved %d vehicles locally.", n))
	end, 140)
end

function F.buildServerTab(p)
	p:Section("Server Status")
	p:Stat("Players", function() local ok, n = pcall(function() return #Players:GetPlayers() end); return raw(tostring(ok and n or 0) .. " / 32") end)
	p:Stat("Claimed Houses", function() return raw(tostring(#F.getClaimedLots())) end)
	p:Stat("Active Vehicles", function() local vf = workspace:FindFirstChild("Vehicles"); return raw(tostring(vf and #vf:GetChildren() or 0)) end)
	p:Stat("Job ID", function() local j = tostring(game.JobId or ""); return raw(#j > 14 and (j:sub(1, 14) .. "...") or j) end)
	p:Section("Server Actions")
	p:Button("Rejoin Current Server", "Rejoin", function()
		V.confirm("Rejoin this Brookhaven server?", function()
			local tp = TeleportService or bhSvc("TeleportService")
			if tp then pcall(function() tp:TeleportToPlaceInstance(game.PlaceId, game.JobId, player) end) end
		end)
	end, 150)
	p:Button("Server Hop (Lowest Players)", "Low Pop Hop", function() V.confirm("Join a low-population public server?", function() F.serverHop(true) end) end, 150)
	p:Button("Server Hop (Random)", "Random Hop", function() V.confirm("Switch to another public server?", function() F.serverHop(false) end) end, 150)
	p:Button("Copy Job ID", "Copy", function()
		if type(setclipboard) == "function" then pcall(setclipboard, tostring(game.JobId)); V.notify("Copied", "Server Job ID copied to clipboard.")
		else V.notify("Unavailable", "Clipboard is not supported on this executor.") end
	end, 150)
end

function V.buildPages(P)
	F.buildPlayerTab(P.player)
	F.buildProtectionTab(P.protection)
	F.buildVisualsTab(P.visuals)
	F.buildTeleportTab(P.teleport)
	F.buildAvatarTab(P.avatar)
	F.buildTrollTab(P.troll)
	F.buildOpTab(P.op)
	F.buildHouseTab(P.house)
	F.buildVehicleTab(P.vehicle)
	F.buildServerTab(P.server)
end

function F.movementLoop()
	local uis = UserInputService or bhSvc("UserInputService")
	while V.alive do
		local fast = V.Flags.flyOn or V.Flags.noclipOn or V.Flags.spinSelfOn or V.Flags.funnyWalkOn
		local ch, hum, hrp = F.getChar()
		if hum and hrp then
			if V.Flags.walkSpeedOn then hum.WalkSpeed = tonumber(V.Flags.walkSpeedVal) or 32 end
			if V.Flags.jumpPowerOn then hum.UseJumpPower = true; hum.JumpPower = tonumber(V.Flags.jumpPowerVal) or 80 end
			if V.Flags.gravityOn then workspace.Gravity = tonumber(V.Flags.gravityVal) or 196 end
			if (V.Flags.antiSitOn or V.Flags.antiForceSitOn) and not S.tempAllowSit then
				pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
				if hum.Sit then hum.Sit = false end
			end
			if V.Flags.localScaleOn then
				local sc = tonumber(V.Flags.localScaleVal) or 1
				for _, prop in ipairs({"BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale"}) do
					local nv = hum:FindFirstChild(prop)
					if nv and nv:IsA("NumberValue") then nv.Value = sc end
				end
			end
			if V.Flags.noclipOn then
				for _, d in ipairs(ch:GetDescendants()) do
					if d:IsA("BasePart") then if S.origCollide[d] == nil then S.origCollide[d] = d.CanCollide end; d.CanCollide = false end
				end
			end
			if V.Flags.flyOn and workspace.CurrentCamera and uis then
				if not S.flyBV or S.flyBV.Parent ~= hrp then
					F.clearFly()
					local bv = Instance.new("BodyVelocity"); bv.Name = "VexroFlyBV"; bv.MaxForce = Vector3.new(1e7, 1e7, 1e7); bv.Parent = hrp; S.flyBV = bv
					local bg = Instance.new("BodyGyro"); bg.Name = "VexroFlyBG"; bg.MaxTorque = Vector3.new(1e7, 1e7, 1e7); bg.P = 9000; bg.Parent = hrp; S.flyBG = bg
				end
				hum.PlatformStand = true
				local cam = workspace.CurrentCamera; local dir = Vector3.zero
				if uis:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
				if uis:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
				if uis:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
				if uis:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
				if uis:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
				if uis:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
				if dir.Magnitude < 0.05 and hum.MoveDirection.Magnitude > 0.05 then dir = hum.MoveDirection end
				S.flyBV.Velocity = dir.Magnitude > 0 and dir.Unit * (tonumber(V.Flags.flySpeedVal) or 65) or Vector3.zero
				S.flyBG.CFrame = cam.CFrame
			elseif S.flyBV then F.clearFly() end
			if V.Flags.spinSelfOn and not V.Flags.orbitOn then hrp.CFrame = hrp.CFrame * CFrame.Angles(0, math.rad(tonumber(V.Flags.spinSpeed) or 25), 0) end
			if V.Flags.funnyWalkOn and hum.MoveDirection.Magnitude > 0.1 then
				if S.origHipHeight == nil or S.origHipHeight < 0.2 then S.origHipHeight = (hum.HipHeight > 0.2 and hum.HipHeight or 2) end
				S.hipDirty = true
				local t = os.clock(); hrp.CFrame = hrp.CFrame * CFrame.Angles(0, 0, math.sin(t * 16) * 0.08)
				hum.HipHeight = S.origHipHeight + math.abs(math.sin(t * 12)) * 0.9
			elseif S.hipDirty and not V.Flags.funnyWalkOn then
				S.hipDirty = false
				if S.origHipHeight then hum.HipHeight = S.origHipHeight end
			end
		end
		task.wait(fast and 0.016 or 0.15)
	end
end

function F.protectionLoop()
	local lastScan, lastLotsScan, lastHousePosScan = 0, 0, 0
	while V.alive do
		local houseGuardOn = V.Flags.antiBanHouseOn or (next(S.unbannedLots) ~= nil)
		local needFast = V.Flags.antiPlayerFlingOn or V.Flags.antiForceSitOn or V.Flags.antiVoidOn or V.Flags.antiBangOn or houseGuardOn or (os.clock() < S.banKeepUntil)
		local anyWorld = V.Flags.antiPlayerFlingOn or V.Flags.antiVehFlingOn or V.Flags.antiVehAnchorOn or V.Flags.antiBallFlingOn
			or V.Flags.antiCanoeFlingOn or V.Flags.antiJetFlingOn or V.Flags.antiHeliFlingOn
			or V.Flags.antiToolSpamOn or V.Flags.antiDumpToolsOn or V.Flags.antiAudioSpamOn
		local now = os.clock()
		local ch, hum, hrp = F.getChar()
		if ch and hum and hrp then
			if now < S.banKeepUntil and S.banKeepCF then
				pcall(function()
					hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
					if hum.Health > 0 and hum.Health < hum.MaxHealth then hum.Health = hum.MaxHealth end
				end)
				if (hrp.Position - S.banKeepCF.Position).Magnitude > 14 or hrp.Position.Y < -40 then
					hrp.AssemblyLinearVelocity = Vector3.zero
					hrp.AssemblyAngularVelocity = Vector3.zero
					hrp.CFrame = S.banKeepCF
				end
			elseif S.banKeepUntil > 0 then
				S.banKeepUntil = 0
				pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true) end)
			elseif houseGuardOn and now - lastHousePosScan >= 0.15 then
				lastHousePosScan = now
				if hrp.Position.Y > -40 and hum.Health > 0 and hrp.AssemblyLinearVelocity.Magnitude < 120 then
					local lots = workspace:FindFirstChild("001_Lots")
					local ownHouse = F.getOwnHouse()
					if lots then
						local bestLot, bestDist = nil, 135
						for _, lot in ipairs(lots:GetChildren()) do
							if lot ~= ownHouse and lot.Name ~= "For Sale" and lot.Name ~= "DontDelete" and lot:FindFirstChild("HousePickedByPlayer") then
								local d = (hrp.Position - lot:GetPivot().Position).Magnitude
								if d < bestDist then bestDist = d; bestLot = lot end
							end
						end
						if bestLot then
							S.lastHouseLot = bestLot
							S.lastHouseCF = hrp.CFrame
							S.lastHouseAt = now
						end
					end
				end
			end
			if V.Flags.antiVoidOn then
				if hrp.Position.Y > -60 and hrp.AssemblyLinearVelocity.Magnitude < 95 then S.lastSafeCF = hrp.CFrame
				elseif hrp.Position.Y < -140 and S.lastSafeCF then hrp.AssemblyLinearVelocity = Vector3.zero; hrp.CFrame = S.lastSafeCF end
			end
			if V.Flags.antiForceSitOn and not S.tempAllowSit then
				pcall(function() hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false) end)
				if hum.Sit then hum.Sit = false end
				for _, d in ipairs(ch:GetDescendants()) do
					if (d:IsA("Weld") or d:IsA("WeldConstraint")) and d.Name == "SeatWeld" then
						pcall(function() d:Destroy() end)
					end
				end
				if hrp.AssemblyLinearVelocity.Magnitude > 160 and not V.Flags.flyOn and not S.bangCountering then
					hrp.AssemblyLinearVelocity = Vector3.zero; hrp.AssemblyAngularVelocity = Vector3.zero
				end
			end
			if V.Flags.antiPlayerFlingOn and hrp.AssemblyLinearVelocity.Magnitude > 170 and not V.Flags.flyOn and not S.bangCountering then
				hrp.AssemblyLinearVelocity = Vector3.zero; hrp.AssemblyAngularVelocity = Vector3.zero
			end
			if V.Flags.antiBangOn then pcall(F.checkAntiBang, hrp, hum) end

			if anyWorld and now - lastScan >= 0.3 then
				lastScan = now
				local ownCar = F.getOwnVehicle()
				local wc = workspace:FindFirstChild("WorkspaceCom")
				local okP, plist = pcall(Players.GetPlayers, Players)
				if okP and type(plist) == "table" then
					for _, pl in ipairs(plist) do
						if pl ~= player and pl.Character then
							if V.Flags.antiPlayerFlingOn then F.applyProtectModel("player", pl.Character, "nocollide") end
							if V.Flags.antiToolSpamOn then
								local tools = {}
								for _, item in ipairs(pl.Character:GetChildren()) do
									if item:IsA("Tool") then tools[#tools + 1] = item end
								end
								local mode = #tools >= 3 and "hide_nocollide" or "nocollide"
								for _, tool in ipairs(tools) do
									F.applyProtectModel("tool", tool, mode)
									for _, sd in ipairs(tool:GetDescendants()) do
										if sd:IsA("Sound") and sd.Volume > 0 then
											if S.protectAudio[sd] == nil then S.protectAudio[sd] = sd.Volume end
											pcall(function() sd.Volume = 0; sd.Playing = false end)
										end
									end
								end
							end
							if V.Flags.antiAudioSpamOn then
								for _, sd in ipairs(pl.Character:GetDescendants()) do
									if sd:IsA("Sound") and sd.Volume > 0 then
										if S.protectAudio[sd] == nil then S.protectAudio[sd] = sd.Volume end
										pcall(function() sd.Volume = 0; sd.Playing = false end)
									end
								end
							end
						end
					end
				end

				local vf = workspace:FindFirstChild("Vehicles")
				if vf and (V.Flags.antiVehFlingOn or V.Flags.antiVehAnchorOn or V.Flags.antiCanoeFlingOn or V.Flags.antiJetFlingOn or V.Flags.antiHeliFlingOn or V.Flags.antiAudioSpamOn) then
					for _, m in ipairs(vf:GetChildren()) do
						if m ~= ownCar then
							local key = (tostring(m.Name) .. " " .. tostring(m:GetAttribute("VehicleUuid") or "")):lower()
							if V.Flags.antiVehFlingOn then F.applyProtectModel("veh", m, "nocollide") end
							if V.Flags.antiVehAnchorOn then F.applyProtectModel("vehAnchor", m, "anchor") end
							if V.Flags.antiCanoeFlingOn and (key:find("canoe") or key:find("kayak") or key:find("boat")) then
								F.applyProtectModel("canoe", m, "nocollide")
							end
							if V.Flags.antiJetFlingOn and (key:find("jet") or key:find("plane") or key:find("fighter")) then
								F.applyProtectModel("jet", m, "nocollide")
							end
							if V.Flags.antiHeliFlingOn and (key:find("heli") or key:find("chinook") or key:find("copter")) then
								F.applyProtectModel("heli", m, "nocollide")
							end
							if V.Flags.antiAudioSpamOn then
								for _, sd in ipairs(m:GetDescendants()) do
									if sd:IsA("Sound") and sd.Volume > 0 then
										if S.protectAudio[sd] == nil then S.protectAudio[sd] = sd.Volume end
										pcall(function() sd.Volume = 0; sd.Playing = false end)
									end
								end
							end
						end
					end
				end

				if V.Flags.antiHeliFlingOn then
					F.applyProtectModel("heli", workspace:FindFirstChild("Helicopters"), "nocollide")
				end
				if wc and V.Flags.antiBallFlingOn then
					F.applyProtectModel("ball", wc:FindFirstChild("001_SoccerBalls"), "nocollide")
					F.applyProtectModel("ball", wc:FindFirstChild("001_TrafficCones"), "nocollide")
					F.applyProtectModel("ball", wc:FindFirstChild("001_Bombs"), "nocollide")
				end
				if wc and V.Flags.antiCanoeFlingOn then
					F.applyProtectModel("canoe", wc:FindFirstChild("001_CanoeStorage"), "nocollide")
				end
				if wc and V.Flags.antiJetFlingOn then
					local ap = wc:FindFirstChild("001_Airport")
					local hanger = ap and ap:FindFirstChild("AirportHanger")
					if hanger then F.applyProtectModel("jet", hanger:FindFirstChild("001_JetStorage"), "nocollide") end
					if ap then F.applyProtectModel("jet", ap:FindFirstChild("AirportTeleportJet"), "nocollide") end
					F.applyProtectModel("jet", workspace:FindFirstChild("Jetts_POI"), "nocollide")
				end
				if V.Flags.antiJetFlingOn then
					for _, obj in ipairs(workspace:GetChildren()) do
						if obj.Name == "AirVehicleSpawner" and obj ~= ownCar then
							F.applyProtectModel("jet", obj, "nocollide")
						end
					end
				end
				if V.Flags.antiDumpToolsOn then
					for _, obj in ipairs(workspace:GetChildren()) do
						if obj:IsA("Tool") then
							F.applyProtectModel("dump", obj, "hide_nocollide")
						elseif obj:IsA("Model") and obj ~= ch then
							local on = obj.Name:lower()
							if on:find("couch") or on:find("cart") or on:find("stroller") or on:find("wheelbarrow") then
								F.applyProtectModel("dump", obj, "hide_nocollide")
							end
						end
					end
					if wc then
						local gt = wc:FindFirstChild("001_GiveTools")
						if gt then
							for _, obj in ipairs(gt:GetDescendants()) do
								if obj:IsA("BasePart") and not obj.Anchored then F.protectPart("dump", obj, "nocollide") end
							end
						end
					end
				end
			end
		end

		if (V.Flags.antiDoorFlingOn or V.Flags.antiBanHouseOn or V.Flags.noclipHouseDoorsOn) and now - lastLotsScan >= 0.65 then
			lastLotsScan = now
			if V.Flags.antiDoorFlingOn then
				local wc = workspace:FindFirstChild("WorkspaceCom")
				if wc then
					for _, name in ipairs(DOOR_WC_HOLDERS) do
						F.applyProtectModel("door", wc:FindFirstChild(name), "nocollide")
					end
					local ap = wc:FindFirstChild("001_Airport")
					if ap then F.applyProtectModel("door", ap:FindFirstChild("001_AirportDoors"), "nocollide") end
				end
			end
			local lots = workspace:FindFirstChild("001_Lots")
			if lots then
				for _, obj in ipairs(lots:GetDescendants()) do
					if V.Flags.antiBanHouseOn and isBanBlocker(obj) then
						pcall(function() obj:Destroy() end)
					elseif obj:IsA("BasePart") then
						if V.Flags.antiBanHouseOn and (obj.Name:find("Barrier", 1, true) or obj.Name == "PropertyPropBlocking") then
							obj.CanCollide = false; obj.CanTouch = false
						elseif V.Flags.noclipHouseDoorsOn and obj.Name:lower():find("door") then
							obj.CanCollide = false; obj:SetAttribute("VexroDoorNoClip", true)
						elseif V.Flags.antiDoorFlingOn and not obj.Anchored and (obj.Name:lower():find("door") or obj.Name:lower():find("gate")) then
							F.protectPart("door", obj, "nocollide")
						end
					end
				end
			end
		end
		task.wait(needFast and 0.016 or 0.25)
	end
end

function F.visualsLoop()
	while V.alive do
		pcall(F.syncOverheadTags); pcall(F.syncPlayerEsp); pcall(F.syncHouseEsp)
		if V.Flags.fullbrightOn or V.Flags.customTimeOn or (V.Flags.dayNightMode or "default") ~= "default" then pcall(F.applyLighting) end
		task.wait(0.35)
	end
end

function F.trollLoop()
	local angle = 0
	while V.alive do
		local fast = V.Flags.orbitOn or V.Flags.followOn or V.Flags.sitOnHeadOn or V.Flags.partBlackHoleOn or V.Flags.ballFlingOn
		local ch, hum, hrp = F.getChar()
		local target = F.getTarget()
		local tChar = target and target.Character
		local tHRP = tChar and tChar:FindFirstChild("HumanoidRootPart")
		local tHead = tChar and tChar:FindFirstChild("Head")
		local tHum = tChar and tChar:FindFirstChildOfClass("Humanoid")

		if ch and hum and hrp and tHRP then
			if V.Flags.orbitOn then
				angle = (angle + 0.045 * (tonumber(V.Flags.orbitSpeed) or 4)) % (math.pi * 2)
				local r = tonumber(V.Flags.orbitRadius) or 6
				hrp.CFrame = CFrame.lookAt(tHRP.Position + Vector3.new(math.cos(angle) * r, 0.5, math.sin(angle) * r), tHRP.Position)
				hrp.AssemblyLinearVelocity = Vector3.zero
			elseif V.Flags.sitOnHeadOn and tHead then
				hum.Sit = true; hrp.CFrame = tHead.CFrame * CFrame.new(0, 1.85, 0); hrp.AssemblyLinearVelocity = Vector3.zero
			elseif V.Flags.followOn then
				hrp.CFrame = tHRP.CFrame * CFrame.new(0, 0, 3.5); hrp.AssemblyLinearVelocity = Vector3.zero
			end
			if V.Flags.emoteMimicOn and tHum then
				local anim = tHum:FindFirstChildOfClass("Animator"); local myAnim = hum:FindFirstChildOfClass("Animator")
				if anim and myAnim then
					local tracks = anim:GetPlayingAnimationTracks()
					local wanted = tracks[1] and tracks[1].Animation and tracks[1].Animation.AnimationId
					if wanted and wanted ~= S.lastMimicId then
						for _, tr in ipairs(S.animTracks) do pcall(function() tr:Stop() end) end
						table.clear(S.animTracks)
						local a = Instance.new("Animation"); a.AnimationId = wanted
						local okL, tr = pcall(function() return myAnim:LoadAnimation(a) end)
						if okL and tr then tr.Looped = true; tr:Play(); S.animTracks[#S.animTracks + 1] = tr; S.lastMimicId = wanted end
					end
				end
			else S.lastMimicId = nil end
			if V.Flags.loopJailOn and not S.jailBusy and tHum and tHum.Health > 0 and not (tHum.Sit or tHum.SeatPart) then
				local jr = F.getJailRoom()
				local now = os.clock()
				if (tHRP.Position - jr.pos).Magnitude > 18 and now - S.lastLoopJail >= 2.8 then
					S.lastLoopJail = now
					local m = V.Flags.trollMethod or "couch"
					if m == "bus" then F.busAction("jail") elseif m == "prop" then F.propAction("jail") else F.couchAction("jail") end
				end
			end
		end

		if V.Flags.everyoneSizeOn and (V.Flags.everyoneSizeMode or "normal") ~= "normal" then
			local mult = V.Flags.everyoneSizeMode == "dwarf" and 0.35 or 2.4
			for _, pl in ipairs(Players:GetPlayers()) do
				if pl ~= player and pl.Character then
					local ph = pl.Character:FindFirstChildOfClass("Humanoid")
					if ph then
						if not S.origScales[pl] then S.origScales[pl] = {} end
						for _, prop in ipairs({"BodyHeightScale", "BodyWidthScale", "BodyDepthScale", "HeadScale"}) do
							local nv = ph:FindFirstChild(prop)
							if nv and nv:IsA("NumberValue") then if S.origScales[pl][prop] == nil then S.origScales[pl][prop] = nv.Value end; nv.Value = mult end
						end
					end
				end
			end
		end

		if V.Flags.skyRainOn then
			if not S.rainFolder or not S.rainFolder.Parent then S.rainFolder = Instance.new("Folder"); S.rainFolder.Name = "VexroSkyRain"; S.rainFolder.Parent = workspace end
			if #S.rainParts < 35 then
				local center = hrp and hrp.Position or Vector3.new(0, 20, 0)
				local part = Instance.new("Part"); part.Size = Vector3.new(2, 2, 2); part.Material = Enum.Material.Neon
				part.Color = Color3.fromHSV(math.random(), 0.9, 1); part.CanCollide = false; part.Anchored = true
				part.CFrame = CFrame.new(center + Vector3.new(math.random(-65, 65), math.random(45, 75), math.random(-65, 65)))
				part.Parent = S.rainFolder; S.rainParts[#S.rainParts + 1] = part
			end
			local spd = 0.6 + (tonumber(V.Flags.skyRainRate) or 4) * 0.25
			for i = #S.rainParts, 1, -1 do
				local rp = S.rainParts[i]
				if not rp.Parent or rp.Position.Y < -10 then pcall(function() rp:Destroy() end); table.remove(S.rainParts, i)
				else rp.CFrame = rp.CFrame * CFrame.Angles(0.05, 0.08, 0.03) + Vector3.new(0, -spd, 0) end
			end
		end

		if V.Flags.partBlackHoleOn and hrp and S.bhAnchor then
			if type(sethiddenproperty) == "function" then
				pcall(sethiddenproperty, player, "SimulationRadius", math.huge)
			end
			local focus = tHRP and tHRP.Position or hrp.Position
			local bhAng = os.clock() * 4
			S.bhAnchor.CFrame = CFrame.new(focus + Vector3.new(math.cos(bhAng) * 5, 1.5, math.sin(bhAng) * 5))
		end

		if V.Flags.ballFlingOn then
			if os.clock() - S.lastBallGive > 1.5 then
				if not F.findBasketballTool() then
					F.ensureBasketball()
				else
					F.hookBasketballTool(F.findBasketballTool())
				end
			end
			F.scanBallCollisions(ch)
		end

		if V.Flags.doorTornadoOn and hrp and S.doorAnchor then
			if type(sethiddenproperty) == "function" then
				pcall(sethiddenproperty, player, "SimulationRadius", math.huge)
			end
			local dPos = hrp.Position + hrp.CFrame.LookVector * 6
			if S.doorClickTarget and os.clock() < S.doorClickUntil and S.doorClickTarget.Character then
				local cHRP = S.doorClickTarget.Character:FindFirstChild("HumanoidRootPart")
				if cHRP then dPos = cHRP.Position else S.doorClickTarget = nil end
			elseif tHRP then
				dPos = tHRP.Position
			end
			local dAng = os.clock() * 9
			S.doorAnchor.CFrame = CFrame.new(dPos + Vector3.new(math.cos(dAng) * 2.2, 0.5, math.sin(dAng) * 2.2))
		end

		if fast or V.Flags.doorTornadoOn then task.wait() else task.wait(0.15) end
	end
end

function F.rgbLoop()
	while V.alive do
		local any = V.Flags.rgbBodyOn or V.Flags.rgbHairOn or V.Flags.rgbNameOn or V.Flags.rgbBioOn or V.Flags.rgbHouseOn or V.Flags.rgbCarOn or V.Flags.doorbellSpamOn or V.Flags.auraOn
		if any then
			local spd = tonumber(V.Flags.rgbSpeedVal) or 1.5
			local col = Color3.fromHSV((os.clock() * 0.18 * spd) % 1, 1, 1)
			if V.Flags.rgbBodyOn then F.fireRem("ChangeBodyColor", col) end
			if V.Flags.rgbHairOn then F.fireRE("1Max1y", "ChangeHairColor2", col) end
			if V.Flags.rgbNameOn then F.fireRE("1RPNam1eColo1r", "PickingRPNameColor", col) end
			if V.Flags.rgbBioOn then F.fireRE("1RPNam1eColo1r", "PickingRPBioColor", col) end
			if V.Flags.rgbHouseOn then F.fireRE("1Player1sHous1e", "PickingHouseColor", col); F.fireRem("Property:SetColor", col) end
			if V.Flags.rgbCarOn then
				local car = F.getOwnVehicle(); local uuid = car and car:GetAttribute("VehicleUuid")
				if uuid then pcall(F.invokeRem, "SetColor", uuid, col) end
				F.fireRE("1Player1sCa1r", "PickingCarColor", col)
			end
			if V.Flags.auraOn then pcall(F.ensureAura) end
			if V.Flags.doorbellSpamOn then
				local lots = workspace:FindFirstChild("001_Lots")
				if lots then for _, d in ipairs(lots:GetDescendants()) do if d.Name == "DoorbellRing" and d:IsA("RemoteEvent") then pcall(function() d:FireServer() end) end end end
			end
			task.wait(0.22)
		else task.wait(0.35) end
	end
end

function F.vehicleLoop()
	local uis = UserInputService or bhSvc("UserInputService")
	while V.alive do
		local needFast = V.Flags.carFlyOn or V.Flags.carSpeedOn or V.Flags.autoUnflipOn
		local car, seat = F.getOwnVehicle()
		if car and seat and seat.Occupant then
			local root = car.PrimaryPart or seat
			if V.Flags.carSpeedOn and not V.Flags.carFlyOn then
				local sp = tonumber(V.Flags.carSpeedVal) or 120
				local turnSens = tonumber(V.Flags.carTurnVal) or 5
				if not S.origSeatStats[seat] then
					local nv = seat:FindFirstChild("MaxSpeed")
					S.origSeatStats[seat] = {
						maxSpeed = seat.MaxSpeed,
						turnSpeed = seat.TurnSpeed,
						nvObj = (nv and nv:IsA("NumberValue")) and nv or nil,
						numVal = (nv and nv:IsA("NumberValue")) and nv.Value or nil,
					}
				end
				seat.MaxSpeed = sp
				seat.TurnSpeed = math.max(S.origSeatStats[seat].turnSpeed or 8, 12 + turnSens * 1.4)
				local nv = S.origSeatStats[seat].nvObj
				if nv and nv.Parent then pcall(function() nv.Value = sp end) end
				if S.lastCarSeat ~= seat or S.lastCarSpeed ~= sp then
					S.lastCarSeat = seat
					S.lastCarSpeed = sp
					task.spawn(function() pcall(F.invokeRem, "SetMaxSpeed", sp) end)
				end

				local throttle = seat.ThrottleFloat
				local steer = seat.SteerFloat
				if math.abs(steer) < 0.05 and uis and not uis:GetFocusedTextBox() then
					if uis:IsKeyDown(Enum.KeyCode.D) then steer = 1
					elseif uis:IsKeyDown(Enum.KeyCode.A) then steer = -1 end
				end
				local flat = Vector3.new(seat.CFrame.LookVector.X, 0, seat.CFrame.LookVector.Z)
				if flat.Magnitude > 0.01 then flat = flat.Unit else flat = Vector3.new(0, 0, -1) end

				local curVel = root.AssemblyLinearVelocity
				local horizSpeed = Vector3.new(curVel.X, 0, curVel.Z).Magnitude
				if math.abs(throttle) > 0.1 then
					local dirSign = throttle > 0 and 1 or -1
					local targetXZ = flat * (sp * dirSign)
					local blended = Vector3.new(curVel.X, 0, curVel.Z):Lerp(targetXZ, 0.42)
					root.AssemblyLinearVelocity = Vector3.new(blended.X, curVel.Y, blended.Z)
				elseif math.abs(steer) > 0.05 and horizSpeed > 18 then
					-- Cancel lateral drift when coasting into turns
					local forwardDot = Vector3.new(curVel.X, 0, curVel.Z):Dot(flat)
					local targetXZ = flat * forwardDot
					local blended = Vector3.new(curVel.X, 0, curVel.Z):Lerp(targetXZ, 0.28)
					root.AssemblyLinearVelocity = Vector3.new(blended.X, curVel.Y, blended.Z)
				end

				local curAng = root.AssemblyAngularVelocity
				if math.abs(steer) > 0.05 and (math.abs(throttle) > 0.1 or horizSpeed > 10) then
					local yawSign = (throttle < -0.1) and steer or -steer
					local turnRate = math.rad(45 + turnSens * 24)
					root.AssemblyAngularVelocity = Vector3.new(curAng.X * 0.75, yawSign * turnRate, curAng.Z * 0.75)
				elseif math.abs(steer) <= 0.05 and math.abs(curAng.Y) > 0.15 then
					root.AssemblyAngularVelocity = Vector3.new(curAng.X * 0.85, curAng.Y * 0.5, curAng.Z * 0.85)
				end
			elseif S.origSeatStats[seat] and not V.Flags.carSpeedOn then
				F.restoreSeatStats(seat)
			end
			if V.Flags.autoUnflipOn and root.CFrame.UpVector.Y < 0.25 then car:PivotTo(CFrame.new(root.Position + Vector3.new(0, 4, 0))) end
			if V.Flags.carFlyOn and workspace.CurrentCamera and uis then
				if not S.carFlyBV or S.carFlyBV.Parent ~= root then
					F.clearVehicleFly()
					local bv = Instance.new("BodyVelocity"); bv.Name = "VexroCarFlyBV"; bv.MaxForce = Vector3.new(1e8, 1e8, 1e8); bv.Parent = root; S.carFlyBV = bv
					local bg = Instance.new("BodyGyro"); bg.Name = "VexroCarFlyBG"; bg.MaxTorque = Vector3.new(1e8, 1e8, 1e8); bg.P = 8000; bg.Parent = root; S.carFlyBG = bg
				end
				local cam = workspace.CurrentCamera; local dir = Vector3.zero
				if uis:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
				if uis:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
				if uis:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
				if uis:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
				if uis:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
				if uis:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
				S.carFlyBV.Velocity = dir.Magnitude > 0 and dir.Unit * (tonumber(V.Flags.carFlySpeed) or 100) or Vector3.zero
				S.carFlyBG.CFrame = cam.CFrame
			elseif S.carFlyBV then F.clearVehicleFly() end
		elseif S.carFlyBV then F.clearVehicleFly() end
		task.wait(needFast and 0.016 or 0.2)
	end
end

function F.opLoop()
	local floodNames = {"VEXRO ON TOP", "ERROR 404", "HACKED SERVER", "BROOKHAVEN OP"}
	local floodIdx = 0
	local propCatMap = {
		BigGunBunker = "Building",
		TorchFireLong = "Torch",
		FurnitureBleachers = "Furniture",
		HorseBigBrown = "Horse",
	}
	while V.alive do
		local any = V.Flags.loopAudioAllOn or V.Flags.bombSpamOn or V.Flags.serverLagOn or V.Flags.allDoorbellSpamOn
			or V.Flags.rpFloodOn or V.Flags.chatSpamOn or V.Flags.propChaosOn or V.Flags.loopKillAllOn or V.Flags.loopJailAllOn or V.Flags.loopFlingAllOn
		if any then
			local now = os.clock()
			if V.Flags.loopAudioAllOn and now - S.lastAudioSpam >= 1.2 then
				S.lastAudioSpam = now
				pcall(F.playAudioAll, true)
			end
			if V.Flags.bombSpamOn and now - S.lastBombSpam >= 0.45 then
				S.lastBombSpam = now
				pcall(F.stepBombSpam)
			end
			if V.Flags.serverLagOn then
				task.spawn(function() pcall(F.invokeRE, "1Too1l", "PickingTools", "FireHose") end)
				local bp = player and player:FindFirstChildOfClass("Backpack")
				local fh = bp and bp:FindFirstChild("FireHose")
				if fh then
					local qd = fh:FindFirstChild("QuickDelete")
					local act = fh:FindFirstChild("FireHoseActivation")
					if act and act:IsA("RemoteEvent") then pcall(function() act:FireServer() end) end
					if qd and qd:IsA("RemoteEvent") then pcall(function() qd:FireServer() end) end
				end
			end
			if V.Flags.allDoorbellSpamOn and now - S.lastDoorbellAll >= 0.25 then
				S.lastDoorbellAll = now
				local lots = workspace:FindFirstChild("001_Lots")
				if lots then
					for _, d in ipairs(lots:GetDescendants()) do
						if d.Name == "DoorbellRing" and d:IsA("RemoteEvent") then pcall(function() d:FireServer() end) end
					end
				end
			end
			if V.Flags.rpFloodOn and now - S.lastRpFlood >= 0.35 then
				S.lastRpFlood = now
				floodIdx = (floodIdx % #floodNames) + 1
				local col = Color3.fromHSV((now * 0.7) % 1, 1, 1)
				F.fireRE("1RPNam1eTex1t", "RolePlayName", floodNames[floodIdx])
				F.fireRE("1RPNam1eColo1r", "PickingRPNameColor", col)
				F.fireRE("1RPNam1eTex1t", "RolePlayBio", floodNames[((floodIdx + 1) % #floodNames) + 1])
				F.fireRE("1RPNam1eColo1r", "PickingRPBioColor", col)
			end
			if V.Flags.propChaosOn and now - S.lastPropChaos >= 0.45 then
				S.lastPropChaos = now
				local tc = workspace:FindFirstChild("WorkspaceCom") and workspace.WorkspaceCom:FindFirstChild("001_TrafficCones")
				local myPropName = player and ("Prop" .. player.Name) or ""
				local myProps = {}
				if tc then
					for _, c in ipairs(tc:GetChildren()) do
						if c.Name == myPropName then myProps[#myProps + 1] = c end
					end
				end
				if #myProps < 4 then
					local pt = V.Flags.propChaosType or "FurnitureBleachers"
					F.spawnPropMakerItem(pt, propCatMap[pt] or "Furniture", false)
				else
					local others = F.collectMassTargets(false, false)
					if #others > 0 then
						S.propChaosIdx += 1
						local tgt = others[((S.propChaosIdx - 1) % #others) + 1]
						local pr = myProps[((S.propChaosIdx - 1) % #myProps) + 1]
						local tHRP = tgt.Character and tgt.Character:FindFirstChild("HumanoidRootPart")
						if pr and tHRP then F.setPropCF(pr, tHRP.CFrame * CFrame.new(0, -1, 0)) end
					end
				end
			end
			if V.Flags.chatSpamOn and now - S.lastChatSpam >= 2.3 then
				S.lastChatSpam = now
				local msg = S.inputs.chatSpamMsg and S.inputs.chatSpamMsg.Text or "Vexro Hub on top!"
				F.sendServerChat(msg)
			end
			if not S.massBusy and now - S.lastOpLoop >= 3.2 then
				S.lastOpLoop = now
				if V.Flags.loopFlingAllOn then F.flingAllAction(true)
				elseif V.Flags.loopJailAllOn then F.massJailAction(true)
				elseif V.Flags.loopKillAllOn then F.massKillAction(true) end
			end
			task.wait(V.Flags.serverLagOn and 0.08 or 0.16)
		else
			task.wait(0.35)
		end
	end
end

-- Long running loops: each function runs in its own thread and must stop when V.alive is false
function V.features()
	return {F.movementLoop, F.protectionLoop, F.visualsLoop, F.trollLoop, F.rgbLoop, F.vehicleLoop, F.opLoop}
end

-- Undo hooks / restore game state here
function V.stopFeatures()
	S.tempAllowSit = false
	S.bangCountering = false
	S.jailBusy = false
	S.massToken += 1
	S.massBusy = false
	if S.opPreviewSound then pcall(function() S.opPreviewSound:Destroy() end); S.opPreviewSound = nil end
	if V.Flags.propChaosOn then pcall(F.fireRE, "1Clea1rTool1s", "ClearAllProps") end
	if V.Flags.bombSpamOn or V.Flags.serverLagOn or V.Flags.propChaosOn then pcall(F.fireRE, "1Clea1rTool1s", "ClearAllTools") end
	S.banKeepUntil = 0
	S.banRespawnUntil = 0
	S.banKeepCF = nil
	S.lastHouseLot = nil
	S.lastHouseCF = nil
	if S.lotBanConn then pcall(function() S.lotBanConn:Disconnect() end); S.lotBanConn = nil end
	table.clear(S.unbannedLots)
	pcall(F.clearFly); pcall(F.clearVehicleFly); pcall(F.restoreSeatStats); pcall(F.clearNoCollisions)
	pcall(F.clearOverheadTags); pcall(F.clearEspByTag); pcall(F.clearSkyRain); pcall(F.clearBlackHole); pcall(F.clearDoorTornado); pcall(F.clearBallFling); pcall(F.restoreEveryoneSize); pcall(F.restoreLighting)
	if S.auraFolder then pcall(function() S.auraFolder:Destroy() end); S.auraFolder = nil end
	for _, tr in ipairs(S.animTracks) do pcall(function() tr:Stop() end) end
	table.clear(S.animTracks)
	if S.origGravity and V.Flags.gravityOn then pcall(function() workspace.Gravity = S.origGravity end) end
	local ch, hum = F.getChar()
	if hum then
		pcall(function()
			if V.Flags.walkSpeedOn then hum.WalkSpeed = S.origWalkSpeed or 16 end
			if V.Flags.jumpPowerOn then hum.JumpPower = S.origJumpPower or 50 end
			if V.Flags.antiSitOn or V.Flags.antiForceSitOn or V.Flags.sitOnHeadOn then
				hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
				if V.Flags.sitOnHeadOn then hum.Sit = false end
			end
			hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
			if S.hipDirty and S.origHipHeight then hum.HipHeight = S.origHipHeight end
			S.hipDirty = false
		end)
		if V.Flags.spectateOn and workspace.CurrentCamera then pcall(function() workspace.CurrentCamera.CameraSubject = hum end) end
	end
	if ch then for part, col in pairs(S.origCollide) do if part and part.Parent then pcall(function() part.CanCollide = col end) end end end
	table.clear(S.origCollide)
end

-- Optional: load the game data the menu needs (may wait). It runs behind the loading screen, before the menu.
function V.prepare()
	pcall(function() S.origGravity = workspace.Gravity end)
	local _, hum = F.getChar()
	if hum then
		S.origWalkSpeed = hum.WalkSpeed; S.origJumpPower = hum.JumpPower
		if hum.HipHeight > 0.2 then S.origHipHeight = hum.HipHeight end
	end

	S.vehicles = table.clone(FALLBACK_VEHICLES)
	pcall(function()
		local ir = require(ReplicatedStorage.Modules.Shared.Item.ItemRegistry)
		local items = ir.GetItems(ir.VEHICLES_REGISTRY)
		if type(items) == "table" then
			local list = {}
			for k, v in pairs(items) do
				local impl = type(v) == "table" and v.VehicleImpl
				if impl and impl.Type then list[#list + 1] = {id = tostring(v.Id or v.Name or k), kind = tostring(impl.Type)} end
			end
			if #list > 0 then table.sort(list, function(a, b) return a.id < b.id end); S.vehicles = list end
		end
	end)

	S.animPacks = {}
	pcall(function()
		local ac = require(ReplicatedStorage.Modules.Shared.DB.AvatarEditor.Animations.AnimationsConfig)
		if ac and type(ac.cache) == "table" then
			for _, v in pairs(ac.cache) do if type(v) == "table" and v.Walk then S.animPacks[#S.animPacks + 1] = v end end
			table.sort(S.animPacks, function(a, b) return tostring(a.bundleId or "") < tostring(b.bundleId or "") end)
		end
	end)

	S.musics = {}
	pcall(function()
		local mc = require(ReplicatedStorage.Modules.Shared.DB.Musics.MusicsConfig)
		if mc and type(mc.cache) == "table" then
			for _, v in pairs(mc.cache) do if type(v) == "table" and v.AssetID then S.musics[#S.musics + 1] = {id = v.AssetID, name = tostring(v.SongName or v.AssetID)} end end
		end
	end)

	local uis = UserInputService or bhSvc("UserInputService")
	if uis and uis.JumpRequest then
		track(uis.JumpRequest:Connect(function()
			if not V.alive or not V.Flags.infJumpOn then return end
			local _, h = F.getChar(); if h then pcall(function() h:ChangeState(Enum.HumanoidStateType.Jumping) end) end
		end))
	end
	if player and player.Idled then
		track(player.Idled:Connect(function()
			if not V.alive or not V.Flags.antiAfkOn then return end
			local vu = bhSvc("VirtualUser")
			if vu then pcall(function() vu:CaptureController(); vu:ClickButton2(Vector2.new()) end) end
		end))
	end
	if uis and uis.InputBegan then
		track(uis.InputBegan:Connect(function(inp, gp)
			if gp or not V.alive or not V.Flags.clickTpOn then return end
			if inp.UserInputType == Enum.UserInputType.MouseButton1 and uis:IsKeyDown(Enum.KeyCode.LeftControl) then
				local ok, pos = pcall(function() return player:GetMouse().Hit.Position end)
				if ok and pos then F.tpCF(CFrame.new(pos + Vector3.new(0, 3, 0))) end
			end
		end))
	end
	if player and player.CharacterAdded then
		track(player.CharacterAdded:Connect(function(newChar)
			if not V.alive or os.clock() > S.banRespawnUntil or not S.banKeepCF then return end
			local keepCF = S.banKeepCF
			S.banRespawnUntil = 0
			task.spawn(function()
				local newHRP = newChar:WaitForChild("HumanoidRootPart", 4)
				local newHum = newChar:FindFirstChildOfClass("Humanoid") or newChar:WaitForChild("Humanoid", 4)
				if not V.alive or not newHRP then return end
				task.wait(0.12)
				if newHum then pcall(function() newHum:SetStateEnabled(Enum.HumanoidStateType.Dead, false) end) end
				newHRP.AssemblyLinearVelocity = Vector3.zero
				newHRP.AssemblyAngularVelocity = Vector3.zero
				newHRP.CFrame = keepCF
				S.banKeepUntil = os.clock() + 1.0
			end)
		end))
	end
	if type(V.hubServerUsers) == "table" then V.onHubUsers(V.hubServerUsers) end
	local function hookOverheadPlayer(pl)
		if pl and pl.CharacterAdded then
			track(pl.CharacterAdded:Connect(function()
				if not V.alive then return end
				task.wait(0.25)
				if V.alive then pcall(F.syncOverheadTags) end
			end))
		end
	end
	local okP, plist = pcall(function() return Players:GetPlayers() end)
	for _, pl in ipairs((okP and type(plist) == "table") and plist or (player and {player} or {})) do hookOverheadPlayer(pl) end
	if Players and Players.PlayerAdded then
		track(Players.PlayerAdded:Connect(function(pl)
			hookOverheadPlayer(pl)
			if V.alive then task.defer(function() pcall(F.syncOverheadTags) end) end
		end))
	end
	if Players and Players.PlayerRemoving then
		track(Players.PlayerRemoving:Connect(function(pl)
			local bb = S.overheadTags[pl]
			if bb then pcall(function() bb:Destroy() end); S.overheadTags[pl] = nil end
		end))
	end
	if RunService and RunService.RenderStepped then
		track(RunService.RenderStepped:Connect(F.tickCreatorShimmer))
	end
	pcall(F.syncOverheadTags)
end

-- ===============================================================
-- START / STOP
-- ===============================================================
function V.cleanup()
	if V.alive and (V.started or V.lastBeat) then task.spawn(V.sendDisconnect) end   -- leave the active user count immediately
	V.alive = false
	pcall(V.cleanupMouse)
	if V.loadingGui then pcall(function() V.loadingGui:Destroy() end) end
	pcall(V.stopFeatures)
	for _, c in ipairs(V.conns) do pcall(function() c:Disconnect() end) end
	V.conns = {}
	for _, c in ipairs(V.uiConns) do pcall(function() c:Disconnect() end) end
	V.uiConns = {}
	pcall(V.cleanupGlass)
	if V.gui then pcall(function() V.gui:Destroy() end) end
	if _g[KEY] and _g[KEY].V == V then _g[KEY] = nil; _g[KEY .. "Cleanup"] = nil end
end
_g[KEY .. "Cleanup"] = V.cleanup

local function guard(name, fn)
	task.spawn(function()
		setId()
		local ok, err = pcall(fn)
		if not ok then warn("[" .. KEY .. "] " .. name .. ": " .. tostring(err)) end
	end)
end

function V.launch()
	if not V.alive or V.started then return end
	if V.lang ~= "EN" then V.loadLocale(V.lang, 3) end
	V.started, V.startedAt = true, os.clock()
	V.buildUI()
	V.buildPages(V.pages)
	V.buildSettings(V.pages.settings)
	V.buildExtras()
	if V.menuKey and V.Setters.toggleKey then V.Setters.toggleKey(V.menuKey, true) end
	V.applyGlass()
	V.selectTab(V.Tabs[1][1])

	guard("tickers", function()
		while V.alive do
			for _, t in ipairs(V.Tickers) do pcall(t) end
			task.wait(0.5)
		end
	end)
	guard("presence", V.presenceLoop)
	for i, fn in ipairs(V.features()) do guard("feature " .. i, fn) end

	local al = V.getAutoLoad()
	if al then
		task.delay(0.5, function()
			if V.alive and V.loadConfig(al) then V.notify("Config loaded", raw(al)) end
		end)
	end

	V.visible = false
	V.setVisible(true)
	V.notify(raw(SCRIPT.name), LF("Menu: press %s to open/close", tostring(V.Flags.toggleKey)))
	task.delay(0.7, function()
		if V.alive and not V.Flags.rpFloodOn then pcall(F.applyBrandingRP) end
	end)
end

-- Loading screen: logo, status and progress. The menu (or the first-run pickers) opens when the icons,
-- the script's own data (V.prepare) and, on later launches, Vexro Cloud are ready; 25 s at the latest.
local LOADING_TIMEOUT, ICON_WAIT = 25, 6
function V.showLoading(progress)
	local gui = newGui()
	gui.Name = KEY .. "Loading"; gui.DisplayOrder = 10001
	V.loadingGui = gui
	local card = make("Frame", {Name = "Card", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(320, 196), BackgroundColor3 = T.bg, BorderSizePixel = 0}, gui)
	round(card, 18); stroke(card, T.modalStroke)
	local scale = make("UIScale", {Scale = 1}, card)
	local logo = make("Frame", {Name = "Logo", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 24), Size = UDim2.fromOffset(52, 52), BackgroundColor3 = T.accent, BorderSizePixel = 0}, card)
	round(logo, 14)
	local mark = make("TextLabel", {BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = raw("V"), Font = Enum.Font.GothamBold, TextSize = 30, TextColor3 = T.onAccent}, logo)
	local icon = V.icon(logo, SCRIPT.openIcon or "open", SCRIPT.openIcon and 33 or 64, T.onAccent, function() mark.Visible = false end)
	icon.AnchorPoint = Vector2.new(0.5, 0.5); icon.Position = UDim2.fromScale(0.5, 0.5)
	local function centered(text, size, y, h, dim)
		local l = label(card, text, size, dim); l.TextXAlignment = Enum.TextXAlignment.Center
		l.Position = UDim2.fromOffset(12, y); l.Size = UDim2.new(1, -24, 0, h)
		return l
	end
	centered(raw("VEXRO"), 20, 86, 26).Font = Enum.Font.GothamBold
	centered(raw(SCRIPT.short), 10, 112, 16, true)
	local status = centered("Loading...", 12, 140, 18, true); status.Name = "Status"
	local rail = make("Frame", {Name = "Progress", Position = UDim2.fromOffset(40, 168), Size = UDim2.new(1, -80, 0, 4), BackgroundColor3 = T.progress, BorderSizePixel = 0, ClipsDescendants = true}, card)
	round(rail, 2)
	local fill = make("Frame", {Name = "Fill", Size = UDim2.fromScale(0.04, 1), BackgroundColor3 = T.accent, BorderSizePixel = 0}, rail)
	round(fill, 2)
	local shown = 0
	local conn = track(RunService.Heartbeat:Connect(function(dt)
		if not gui.Parent then return end
		local cam = workspace.CurrentCamera
		if cam then scale.Scale = math.clamp(math.min((cam.ViewportSize.X - 32) / 320, (cam.ViewportSize.Y - 32) / 196, 1), 0.6, 1) end
		local target, text = progress()
		shown += (target - shown) * math.min(1, (dt or 0.016) * 6)
		fill.Size = UDim2.fromScale(math.max(0.04, shown), 1)
		status.Text = L(text)
	end))
	return function()
		conn:Disconnect()
		if V.loadingGui == gui then V.loadingGui = nil end
		gui:Destroy()
	end
end

function V.runLoading(saved, done)
	local steps, total, stage = 0, saved and 3 or 2, "Loading..."
	local finished = false
	local close = V.showLoading(function() return steps / total, stage end)
	local function finish()
		if finished or not V.alive then return end
		finished = true
		close()
		done()
	end
	guard("loading", function()
		local started = os.clock()
		while V.alive and not V.iconsDone and os.clock() - started < ICON_WAIT do task.wait(0.1) end
		steps += 1
		local ok, err = pcall(V.prepare)
		if not ok then warn("[" .. KEY .. "] prepare: " .. tostring(err)) end
		steps += 1
		if saved and V.lang ~= "EN" then
			stage = "Connecting..."
			pcall(V.loadLocale, V.lang, LOCALE_TIMEOUT)
		elseif not saved then
			task.spawn(V.loadPickerCopy)
		end
		if saved and V.alive and not finished then   -- first launch: nothing is sent before the choices
			stage = "Connecting..."
			V.lastBeat = os.clock()
			pcall(V.sendHeartbeat)
			pcall(V.fetchActive)
			steps += 1
		end
		finish()
	end)
	task.delay(LOADING_TIMEOUT, finish)
end

function V.start()
	_g[KEY] = {V = V, F = F}
	V.bindMouse()
	local saved = V.loadSettings()
	if not saved then V.lang = localeLanguage() end
	V.fetchIcons()
	V.runLoading(saved, function()
		if saved then V.launch() else V.runOnboarding(V.launch) end
	end)
end

-- ===============================================================
-- TRANSLATIONS (Loaded from Vexro API: /api/locales/bh/<CODE> and cached locally)
-- ===============================================================
function V.addTranslations(text)
	local codes = {"EN", "TR", "ES", "AR", "FR", "HI", "PT", "RU", "DE", "ID", "JA", "KO"}
	for line in text:gmatch("[^\r\n]+") do
		local f = {}
		for part in (line .. "|"):gmatch("(.-)|") do f[#f + 1] = part end
		if #f == #codes then
			local e = {}
			for i = 2, #codes do e[codes[i]] = f[i] end
			V.Translations[f[1]] = e
		end
	end
end

-- Minimal bootstrap strings shown during the initial loading card before API locales arrive
V.addTranslations([==[
Loading...|Yükleniyor...|Cargando...|جارٍ التحميل...|Chargement...|लोड हो रहा है...|Carregando...|Загрузка...|Lädt...|Memuat...|読み込み中...|불러오는 중...
Connecting...|Bağlanıyor...|Conectando...|جارٍ الاتصال...|Connexion...|जुड़ रहा है...|Conectando...|Подключение...|Verbinde...|Menghubungkan...|接続中...|연결 중...
]==])

local ok, err = pcall(V.start)
if not ok then
	warn("[" .. KEY .. "] failed to start: " .. tostring(err))
	pcall(V.cleanup)
end
