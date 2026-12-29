--!nocheck
-- ScriptNow UI v1 - a small, dependency-free UI library for Roblox executors.
-- Load: local SN = loadstring(game:HttpGet("https://scriptnow.net/ui/v1.luau"))()
-- Look (since 1.1): a see-through dark window with a sidebar, a
-- search box, a profile card, red-lit rows for toggles that are on, and
-- green switches. Its own look uses no images besides the player's avatar
-- (drawn icons everywhere else), so nothing breaks when asset fetches are
-- blocked. CreateImage (1.1.4) shows a picture the script picks.
-- Re-running a script that loads it destroys the previous ScriptNow UI window.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local HttpService = game:GetService("HttpService")

local env = (typeof(getgenv) == "function" and getgenv()) or _G
if env.__ScriptNowUI and type(env.__ScriptNowUI.Reset) == "function" then
	pcall(env.__ScriptNowUI.Reset, env.__ScriptNowUI)
end

local SN = { Version = "1.1.8", Flags = {}, _windows = {}, _guis = {} }
env.__ScriptNowUI = SN

----------------------------------------------------------------------------
-- Themes. Glass is how see-through the window is (0 = solid). Switch is the
-- colour of a toggle that's on. Everything else (row tints, rims) is worked
-- out from these in look(), so a custom theme table only needs the keys it
-- changes.
----------------------------------------------------------------------------

local THEMES = {
	Dark = {
		Background = Color3.fromRGB(10, 10, 11),
		Sidebar = Color3.fromRGB(5, 5, 6),
		Element = Color3.fromRGB(30, 30, 33),
		ElementHover = Color3.fromRGB(44, 44, 48),
		Well = Color3.fromRGB(62, 62, 67),
		Text = Color3.fromRGB(255, 255, 255),
		SubText = Color3.fromRGB(176, 176, 182),
		Accent = Color3.fromRGB(226, 44, 62),
		AccentText = Color3.fromRGB(255, 255, 255),
		Switch = Color3.fromRGB(52, 199, 89),
		Glass = 0.1,
	},
	Midnight = {
		Background = Color3.fromRGB(16, 18, 28),
		Sidebar = Color3.fromRGB(9, 10, 16),
		Element = Color3.fromRGB(36, 40, 58),
		ElementHover = Color3.fromRGB(48, 53, 76),
		Well = Color3.fromRGB(66, 72, 98),
		Text = Color3.fromRGB(255, 255, 255),
		SubText = Color3.fromRGB(196, 202, 222),
		Accent = Color3.fromRGB(129, 140, 248),
		AccentText = Color3.fromRGB(255, 255, 255),
		Switch = Color3.fromRGB(52, 199, 89),
		Glass = 0.14,
	},
	Light = {
		Background = Color3.fromRGB(246, 246, 248),
		Sidebar = Color3.fromRGB(232, 232, 236),
		Element = Color3.fromRGB(255, 255, 255),
		ElementHover = Color3.fromRGB(240, 240, 243),
		Well = Color3.fromRGB(205, 205, 210),
		Text = Color3.fromRGB(18, 18, 20),
		SubText = Color3.fromRGB(90, 90, 98),
		Accent = Color3.fromRGB(214, 36, 54),
		AccentText = Color3.fromRGB(255, 255, 255),
		Switch = Color3.fromRGB(40, 180, 80),
		Glass = 0.08,
	},
}
SN.Themes = THEMES

-- Derived look for a theme, cached on the theme table itself.
local function look(t)
	if rawget(t, "__look") then
		return rawget(t, "__look")
	end
	local bg = t.Background
	local light = (bg.R * 0.299 + bg.G * 0.587 + bg.B * 0.114) > 0.5
	local glass = math.clamp(tonumber(t.Glass) or 0.1, 0, 0.9)
	local L = {
		light = light,
		glass = glass,
		-- Rows are tinted glass too, a little less see-through than the window.
		rowT = light and 0.15 or 0.3,
		rowHoverT = light and 0.05 or 0.1,
		-- A toggle that's on lights its row with the accent, fading to the right.
		onFill = t.Accent:Lerp(bg, light and 0.2 or 0.5),
		sideT = math.clamp(glass + (light and 0.35 or 0.25), 0, 1),
		field = light and t.Sidebar or t.Sidebar:Lerp(bg, 0.2),
		rim = t.Text,
		rimT = light and 0.88 or 0.92,
		rimHoverT = light and 0.8 or 0.84,
		shadowT = light and 0.8 or 0.5,
		dim = t.SubText,
	}
	rawset(t, "__look", L)
	return L
end

local function font(weight)
	return Font.new("rbxasset://fonts/families/BuilderSans.json", weight, Enum.FontStyle.Normal)
end
local FONT = font(Enum.FontWeight.Medium)
local FONT_SEMI = font(Enum.FontWeight.SemiBold)
local FONT_BOLD = font(Enum.FontWeight.Bold)

local EASE = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

----------------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------------

local function new(class, props, children)
	local obj = Instance.new(class)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			obj[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = obj
	end
	if props and props.Parent then
		obj.Parent = props.Parent
	end
	return obj
end

local function corner(r)
	return new("UICorner", { CornerRadius = UDim.new(0, r or 4) })
end

local function pad(t, r, b, l)
	return new("UIPadding", {
		PaddingTop = UDim.new(0, t),
		PaddingRight = UDim.new(0, r or t),
		PaddingBottom = UDim.new(0, b or t),
		PaddingLeft = UDim.new(0, l or r or t),
	})
end

local function list(gap, dir)
	return new("UIListLayout", {
		Padding = UDim.new(0, gap or 6),
		FillDirection = dir or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

local function tween(obj, props, t, style)
	local info = (t == nil and style == nil) and EASE
		or TweenInfo.new(t or 0.18, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local tw = TweenService:Create(obj, info, props)
	tw:Play()
	return tw
end

-- Hairline rim instead of a hard edge.
local function rim(parent, t, transparency)
	local L = look(t)
	return new("UIStroke", {
		Parent = parent,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = L.rim,
		Transparency = transparency or L.rimT,
		Thickness = 1,
	})
end

-- A soft shadow from a few stacked, rounded, mostly clear black frames
-- behind `parent`'s content area. (The old 9-slice sprite could render as a
-- grey slab.) Returns the holder so callers can move it.
local function softShadow(parent, radius, z)
	local holder = new("Frame", {
		Parent = parent,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = z or 0,
	})
	for i, step in ipairs({ { 2, 0.82 }, { 5, 0.88 }, { 9, 0.93 }, { 14, 0.96 } }) do
		local grow = step[1]
		new("Frame", {
			Parent = holder,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, math.floor(grow / 2)),
			Size = UDim2.new(1, grow * 2, 1, grow * 2),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = step[2],
			BorderSizePixel = 0,
			ZIndex = z or 0,
		}, { corner(radius + grow) })
	end
	return holder
end

-- A row's hover: its glass gets a little less see-through.
local function rowHover(area, f, t)
	local L = look(t)
	area.MouseEnter:Connect(function()
		if not f:GetAttribute("lit") then
			tween(f, { BackgroundTransparency = L.rowHoverT })
		end
	end)
	area.MouseLeave:Connect(function()
		if not f:GetAttribute("lit") then
			tween(f, { BackgroundTransparency = L.rowT })
		end
	end)
end

-- Icons drawn from small rotated bars, so they need no images.
local function bar(parent, color, w, h, x, y, rot)
	return new("Frame", {
		Parent = parent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, x or 0, 0.5, y or 0),
		Size = UDim2.fromOffset(w, h),
		Rotation = rot or 0,
		BackgroundColor3 = color,
		BorderSizePixel = 0,
	}, { corner(1) })
end

-- A "v" chevron; rotate the returned holder 180 to point it up.
local function chevron(parent, color, transparency)
	local holder = new("Frame", {
		Parent = parent,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(12, 12),
	})
	local a = bar(holder, color, 7, 2, -2, 0, 45)
	local b = bar(holder, color, 7, 2, 2, 0, -45)
	a.BackgroundTransparency = transparency or 0
	b.BackgroundTransparency = transparency or 0
	return holder
end

----------------------------------------------------------------------------
-- Icons: Lucide, as uploaded to Roblox (the set Fluent uses). Icon accepts a
-- name from ICONS ("swords", "lucide-eye"), an rbxassetid / number, or an
-- emoji: known emojis become the matching icon, others show as text.
----------------------------------------------------------------------------

local ICONS = {
	["activity"] = 10709752035,
	["arrow-up"] = 10709768939,
	["axe"] = 10709769508,
	["bell"] = 10709775704,
	["bomb"] = 10709781460,
	["bot"] = 10709782230,
	["box"] = 10709782497,
	["bug"] = 10709782845,
	["camera"] = 10709789686,
	["car"] = 10709789810,
	["chevrons-up"] = 10709797622,
	["code"] = 10709810463,
	["coins"] = 10709811110,
	["crosshair"] = 10709818534,
	["eye"] = 10723346959,
	["flag"] = 10723375890,
	["flame"] = 10723376114,
	["gamepad-2"] = 10723395215,
	["gauge"] = 10723395708,
	["gem"] = 10723396000,
	["gift"] = 10723396402,
	["globe"] = 10723404337,
	["hand"] = 10723405649,
	["heart"] = 10723406885,
	["home"] = 10723407389,
	["info"] = 10723415903,
	["key"] = 10723416652,
	["layers"] = 10723424505,
	["layout-grid"] = 10723424838,
	["list"] = 10723433811,
	["lock"] = 10723434711,
	["map"] = 10734886202,
	["map-pin"] = 10734886004,
	["moon"] = 10734897102,
	["mouse-pointer-2"] = 10734898194,
	["move"] = 10734900011,
	["music"] = 10734905958,
	["navigation"] = 10734906744,
	["package"] = 10734909540,
	["palette"] = 10734910430,
	["person-standing"] = 10734920149,
	["plane"] = 10734922971,
	["rocket"] = 10734934585,
	["scan"] = 10734942565,
	["search"] = 10734943674,
	["settings"] = 10734950309,
	["shield"] = 10734951847,
	["shopping-cart"] = 10734952479,
	["skull"] = 10734962068,
	["sprout"] = 10734965572,
	["star"] = 10734966248,
	["sun"] = 10734974297,
	["sword"] = 10734975486,
	["swords"] = 10734975692,
	["target"] = 10734977012,
	["terminal"] = 10734982144,
	["trophy"] = 10747363809,
	["user"] = 10747373176,
	["users"] = 10747373426,
	["wind"] = 10747382750,
	["wrench"] = 10747383470,
}
-- Emojis older scripts pass as Icon, shown as the matching icon instead.
local EMOJI_ICONS = {
	["⚔"] = "swords",
	["🗡"] = "sword",
	["🏃"] = "person-standing",
	["🚶"] = "person-standing",
	["👤"] = "user",
	["👥"] = "users",
	["👁"] = "eye",
	["👀"] = "eye",
	["⚙"] = "settings",
	["🏠"] = "home",
	["🏡"] = "home",
	["⭐"] = "star",
	["🌟"] = "star",
	["🛡"] = "shield",
	["📦"] = "package",
	["🗺"] = "map",
	["📍"] = "map-pin",
	["🌍"] = "globe",
	["🌎"] = "globe",
	["🌐"] = "globe",
	["🎨"] = "palette",
	["🔥"] = "flame",
	["❤"] = "heart",
	["ℹ"] = "info",
	["📋"] = "list",
	["🎮"] = "gamepad-2",
	["💰"] = "coins",
	["🪙"] = "coins",
	["💵"] = "coins",
	["🛒"] = "shopping-cart",
	["🎵"] = "music",
	["🎶"] = "music",
	["🔔"] = "bell",
	["💻"] = "code",
	["⌨"] = "terminal",
	["🐛"] = "bug",
	["🔧"] = "wrench",
	["🛠"] = "wrench",
	["🔨"] = "wrench",
	["🔍"] = "search",
	["🔎"] = "search",
	["🚗"] = "car",
	["✈"] = "plane",
	["💀"] = "skull",
	["☠"] = "skull",
	["🏆"] = "trophy",
	["🎁"] = "gift",
	["🔑"] = "key",
	["🔒"] = "lock",
	["☀"] = "sun",
	["🌙"] = "moon",
	["📷"] = "camera",
	["🖱"] = "mouse-pointer-2",
	["🚀"] = "rocket",
	["🤖"] = "bot",
	["💎"] = "gem",
	["🚩"] = "flag",
	["🏁"] = "flag",
	["💣"] = "bomb",
	["🪓"] = "axe",
	["🌱"] = "sprout",
	["🌿"] = "sprout",
	["🎯"] = "target",
	["⚡"] = "activity",
	["💨"] = "wind",
	["🧭"] = "navigation",
	["📈"] = "activity",
	["📊"] = "layout-grid",
	["🧱"] = "box",
	["✋"] = "hand",
	["🖐"] = "hand",
	["⏱"] = "gauge",
	["🏎"] = "gauge",
	["⬆"] = "arrow-up",
}

-- Returns an image ("rbxassetid://...") or nil, plus emoji text to fall back
-- on when it isn't a known icon.
local function resolveIcon(icon)
	if type(icon) == "number" then
		return "rbxassetid://" .. tostring(icon)
	end
	if type(icon) ~= "string" or icon == "" then
		return nil
	end
	if string.find(icon, "^rbxassetid://") or string.find(icon, "^rbxthumb://") then
		return icon
	end
	local key = string.lower(string.gsub(icon, "^lucide%-", ""))
	if ICONS[key] then
		return "rbxassetid://" .. ICONS[key]
	end
	local bare = string.gsub(icon, "\239\184\143", "") -- drop the emoji variation selector
	bare = string.gsub(bare, "%s", "")
	-- Match on the first character too, so variants like a gendered or
	-- skin-toned emoji still find their icon.
	local ok, first = pcall(function()
		return utf8.char(utf8.codepoint(bare, 1))
	end)
	local name = EMOJI_ICONS[bare] or (ok and EMOJI_ICONS[first])
	if name then
		return "rbxassetid://" .. ICONS[name]
	end
	if (utf8.len(icon) or 99) <= 3 then
		return nil, icon
	end
	return nil
end
SN.Icons = ICONS

local function fire(cb, ...)
	if type(cb) ~= "function" then
		return
	end
	task.spawn(function(...)
		local ok, err = xpcall(cb, function(e)
			return tostring(e) .. "\n" .. debug.traceback()
		end, ...)
		if not ok then
			warn("[scriptnow UI] callback error: " .. tostring(err))
			-- Hosted on scriptnow.net: shown to the script's creator.
			if type(env.SN_MenuError) == "function" then
				pcall(env.SN_MenuError, err)
			end
		end
	end, ...)
end

local function opt(o, ...)
	if type(o) ~= "table" then
		return {}
	end
	return o
end

local function protect(gui)
	pcall(function()
		if typeof(syn) == "table" and typeof(syn.protect_gui) == "function" then
			syn.protect_gui(gui)
		elseif typeof(protectgui) == "function" then
			protectgui(gui)
		end
	end)
end

local function mountGui(name, order)
	local gui = new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = order or 9999,
	})
	protect(gui)
	local parented = false
	-- gethui under the names different executors use for it.
	local hui = (typeof(gethui) == "function" and gethui)
		or (typeof(get_hidden_gui) == "function" and get_hidden_gui)
		or (typeof(gethiddengui) == "function" and gethiddengui)
	if hui then
		parented = pcall(function()
			gui.Parent = hui()
		end) and gui.Parent ~= nil
	end
	if not parented then
		parented = pcall(function()
			gui.Parent = CoreGui
		end) and gui.Parent ~= nil
	end
	if not parented then
		local lp = Players.LocalPlayer
		if not lp then
			Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
			lp = Players.LocalPlayer
		end
		gui.Parent = lp and lp:WaitForChild("PlayerGui")
	end
	table.insert(SN._guis, gui)
	return gui
end

-- Mouse buttons a Keybind can take (left click stays free for the UI).
local MOUSE_BINDS = {
	[Enum.UserInputType.MouseButton2] = "RMB",
	[Enum.UserInputType.MouseButton3] = "MMB",
}

local function keyName(key)
	if key == nil then
		return "None"
	end
	if MOUSE_BINDS[key] then
		return MOUSE_BINDS[key]
	end
	if typeof(key) == "EnumItem" then
		return key.Name
	end
	return tostring(key)
end


----------------------------------------------------------------------------
-- Notifications (work without a window)
----------------------------------------------------------------------------

local notifyHolder
local function getNotifyHolder()
	if notifyHolder and notifyHolder.Parent then
		return notifyHolder
	end
	local gui = mountGui("ScriptNowUI_Notify", 10000)
	notifyHolder = new("Frame", {
		Parent = gui,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -18, 1, -18),
		Size = UDim2.new(0, 270, 1, -36),
	}, {
		new("UIListLayout", {
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Bottom,
		}),
	})
	return notifyHolder
end

local NOTIFY_MAX = 5
local notifyCount = 0
local notifyShown = {} -- oldest first
function SN:Notify(o)
	if type(o) == "string" then
		o = { Content = o }
	end
	o = opt(o)
	-- The newest open window's theme, so a Light hub gets light notices.
	local last = SN._windows[#SN._windows]
	local theme = last and last._theme or THEMES.Dark
	local L = look(theme)
	local duration = tonumber(o.Duration) or 4
	local holder = getNotifyHolder()
	notifyCount += 1
	local wrap = new("Frame", {
		Parent = holder,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		LayoutOrder = notifyCount,
	})
	local card = new("Frame", {
		Parent = wrap,
		BackgroundColor3 = theme.Background,
		BackgroundTransparency = L.glass,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.new(1, 48, 0, 0),
		ZIndex = 1,
	}, { corner(8) })
	rim(card, theme)
	-- Soft drop shadow instead of an outline. A sibling, not a child: a
	-- child would draw over the card. sync() keeps it under the card.
	local shadow = softShadow(wrap, 8, 0)
	new("Frame", {
		Parent = card,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ZIndex = 2,
	}, {
		pad(9, 12, 12, 12),
		list(3),
		new("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 16),
			FontFace = FONT_SEMI,
			TextSize = 14,
			TextColor3 = theme.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Text = tostring(o.Title or "Notice"),
			LayoutOrder = 1,
			ZIndex = 2,
		}),
		new("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			FontFace = FONT,
			TextSize = 13,
			TextWrapped = true,
			TextColor3 = theme.SubText,
			TextTransparency = 0.15,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = tostring(o.Content or ""),
			LayoutOrder = 2,
			ZIndex = 2,
		}),
	})
	-- Time left, as a thin accent line along the bottom.
	local timer = new("Frame", {
		Parent = card,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 12, 1, -6),
		Size = UDim2.new(1, -24, 0, 2),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, { corner(1) })
	-- Click to dismiss early.
	local hit = new("TextButton", {
		Parent = card,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Text = "",
		ZIndex = 4,
	})
	-- The wrap takes the card's height, so the shadow doesn't push the
	-- stack apart.
	local function sync()
		local hgt = card.AbsoluteSize.Y
		wrap.Size = UDim2.new(1, 0, 0, hgt)
		shadow.Size = UDim2.new(1, 0, 0, hgt)
		shadow.Position = card.Position
	end
	card:GetPropertyChangedSignal("AbsoluteSize"):Connect(sync)
	card:GetPropertyChangedSignal("Position"):Connect(sync)
	sync()

	local entry = { wrap = wrap }
	local function dismiss()
		if entry.gone then
			return
		end
		entry.gone = true
		for i, e in ipairs(notifyShown) do
			if e == entry then
				table.remove(notifyShown, i)
				break
			end
		end
		if not card.Parent then
			return
		end
		tween(card, { Position = UDim2.new(1, 48, 0, 0) }, 0.25, Enum.EasingStyle.Quint)
		task.delay(0.26, function()
			wrap:Destroy()
		end)
	end
	entry.dismiss = dismiss
	hit.MouseButton1Click:Connect(dismiss)
	table.insert(notifyShown, entry)
	while #notifyShown > NOTIFY_MAX do
		notifyShown[1].dismiss()
	end
	tween(card, { Position = UDim2.new(0, 0, 0, 0) }, 0.35, Enum.EasingStyle.Quint)
	TweenService:Create(timer, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.new(0, 0, 0, 2) }):Play()
	task.delay(duration, dismiss)
end

----------------------------------------------------------------------------
-- Elements (shared by Tab and Section containers)
----------------------------------------------------------------------------

local Elements = {}
Elements.__index = Elements

local ROW = 30

-- Rows the window's search box can filter, with the label to match on.
local function searchable(self, f, label)
	table.insert(self._window._searchables, { frame = f, label = label, tab = self._tab, section = self._section })
end

-- A row: rounded tinted glass.
local function row(self, height)
	local t = self._theme
	self._order += 1
	return new("Frame", {
		Parent = self._container,
		BackgroundColor3 = t.Element,
		BackgroundTransparency = look(t).rowT,
		Size = UDim2.new(1, 0, 0, height or ROW),
		LayoutOrder = self._order,
	}, { corner(4) })
end

local function rowLabel(parent, t, text, size)
	return new("TextLabel", {
		Parent = parent,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 0),
		Size = size or UDim2.new(1, -20, 1, 0),
		FontFace = FONT,
		TextSize = 14,
		TextColor3 = t.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = tostring(text or ""),
	})
end

-- The dark inset used by inputs and keybinds. Its rim turns white while it
-- has focus or is listening.
local function field(parent, t, class, props)
	local L = look(t)
	props.Parent = parent
	props.BackgroundColor3 = L.field
	props.BackgroundTransparency = L.light and 0 or 0.25
	local box = new(class, props, { corner(4) })
	local st = rim(box, t)
	local function focus(on)
		tween(st, {
			Transparency = on and 0.45 or L.rimT,
			Color = on and (L.light and t.Text or Color3.new(1, 1, 1)) or L.rim,
		})
	end
	return box, focus
end

local function unflag(h)
	if h._flag and SN.Flags[h._flag] == h then
		SN.Flags[h._flag] = nil
	end
end

local function baseHandle(frame, label)
	local h = {}
	function h:SetText(text)
		if label then
			label.Text = tostring(text)
		end
	end
	function h:SetVisible(v)
		frame.Visible = v and true or false
	end
	function h:Destroy()
		unflag(h)
		frame:Destroy()
	end
	h.Instance = frame
	return h
end

-- Flagged elements are what configs save. `save` turns the value into
-- something JSON can hold; `load` puts a saved value back.
local function registerFlag(o, handle, window, save, load)
	if type(o.Flag) == "string" and o.Flag ~= "" then
		handle._flag = o.Flag
		handle._window = window
		handle._save = save or function()
			return handle:Get()
		end
		handle._load = load or function(v)
			if v ~= handle:Get() then
				handle:Set(v)
			end
		end
		SN.Flags[o.Flag] = handle
		table.insert(window._flagged, handle)
	end
end

-- AutoSave: a flagged value changed, so save the "default" config a second
-- later (one save per burst of changes). Off until the script's first
-- Window:LoadConfig(), so creating elements can't overwrite the saved file
-- with their defaults, and off while loading or closing.
local function markDirty(h)
	local w = h._window
	if not (w and h._flag and w._autoSave and w._autoArmed) or w._loading or w._destroyed then
		return
	end
	w._savePending = true
	w._saveToken += 1
	local token = w._saveToken
	task.delay(1, function()
		if w._saveToken == token and w._savePending and not w._destroyed then
			w:SaveConfig()
		end
	end)
end


function Elements:CreateButton(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	local f = row(self)
	local label = rowLabel(f, t, o.Name or "Button", UDim2.new(1, -40, 1, 0))
	local icon = chevron(f, t.Text, 0.5)
	icon.Rotation = -90
	local btn = new("TextButton", {
		Parent = f,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Text = "",
		AutoButtonColor = false,
	})
	rowHover(btn, f, t)
	btn.MouseButton1Click:Connect(function()
		-- A quick red flash, like a toggle lighting up.
		f.BackgroundColor3 = L.onFill
		f.BackgroundTransparency = 0.15
		tween(f, { BackgroundColor3 = t.Element, BackgroundTransparency = L.rowHoverT }, 0.4)
		icon.Position = UDim2.new(1, -6, 0.5, 0)
		tween(icon, { Position = UDim2.new(1, -10, 0.5, 0) }, 0.3)
		fire(o.Callback)
	end)
	searchable(self, f, label)
	local h = baseHandle(f, label)
	function h:Fire()
		fire(o.Callback)
	end
	return h
end

function Elements:CreateToggle(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	local f = row(self)
	-- On, the row lights up red from the left and fades out to the right.
	local lit = new("UIGradient", {
		Parent = f,
		Transparency = NumberSequence.new(0),
	})
	local label = rowLabel(f, t, o.Name or "Toggle", UDim2.new(1, -60, 1, 0))
	local track = new("Frame", {
		Parent = f,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.new(0, 32, 0, 18),
		BackgroundColor3 = t.Well,
	}, { corner(9) })
	local knob = new("Frame", {
		Parent = track,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 9, 0.5, 0),
		Size = UDim2.new(0, 13, 0, 13),
		BackgroundColor3 = Color3.fromRGB(225, 225, 228),
		ZIndex = 2,
	}, { corner(7) })
	local btn = new("TextButton", {
		Parent = f,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Text = "",
		ZIndex = 3,
	})
	rowHover(btn, f, t)
	local value = false
	-- gen goes up on every change and every Callback run, so a loop started by
	-- an earlier turn-on sees its active() go false and exits; dead is set
	-- when the toggle or its window is destroyed.
	local gen = 0
	local dead = false
	local h = baseHandle(f, label)
	function h:Set(v, silent)
		v = v and true or false
		if v ~= value or not silent then
			gen += 1
		end
		value = v
		markDirty(h)
		f:SetAttribute("lit", value)
		lit.Transparency = value and NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.55, 0.45),
			NumberSequenceKeypoint.new(1, 0.85),
		}) or NumberSequence.new(0)
		tween(f, {
			BackgroundColor3 = value and L.onFill or t.Element,
			BackgroundTransparency = value and 0.05 or L.rowT,
		}, 0.25)
		label.FontFace = value and FONT_SEMI or FONT
		tween(track, { BackgroundColor3 = value and t.Switch or t.Well })
		tween(knob, {
			Position = UDim2.new(0, value and 23 or 9, 0.5, 0),
			BackgroundColor3 = value and Color3.new(1, 1, 1) or Color3.fromRGB(225, 225, 228),
		}, 0.25)
		if not silent then
			local mine = gen
			-- Callback(on, active): active() is true until this toggle is turned
			-- off, turned on again (a fresh Callback starts) or destroyed.
			fire(o.Callback, value, function()
				return value and gen == mine and not dead
			end)
		end
	end
	-- Turn off (running the Callback with false so scripts can undo their
	-- effects) and stop every loop; used by h:Destroy and Window:Destroy.
	function h:_shutdown()
		if dead then
			return
		end
		if value then
			h:Set(false)
		else
			gen += 1
		end
		dead = true
	end
	function h:Destroy()
		h:_shutdown()
		unflag(h)
		f:Destroy()
	end
	function h:Get()
		return value
	end
	btn.MouseButton1Click:Connect(function()
		h:Set(not value)
	end)
	if o.Default == true then
		h:Set(true)
	else
		h:Set(false, true)
	end
	searchable(self, f, label)
	table.insert(self._window._toggles, h)
	registerFlag(o, h, self._window)
	return h
end

function Elements:CreateSlider(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	local min = tonumber(o.Min) or 0
	local max = tonumber(o.Max) or 100
	if max <= min then
		max = min + 1
	end
	local step = tonumber(o.Step) or 1
	if step <= 0 then
		step = 0.01
	end
	local suffix = tostring(o.Suffix or "")
	-- Decimal places in Step and Min, so values come out clean (0.3, not
	-- 0.30000000000000004).
	local function places(n)
		local d = 0
		while d < 6 and math.abs(n * 10 ^ d - math.floor(n * 10 ^ d + 0.5)) > 1e-9 do
			d += 1
		end
		return d
	end
	local decimals = math.max(places(step), places(min))
	local function clean(v)
		local m = 10 ^ decimals
		return math.floor(v * m + 0.5) / m
	end
	local f = row(self, 44)
	-- Name top left, value top right, a thin red track under both.
	local label = rowLabel(f, t, o.Name or "Slider", UDim2.new(0.6, -10, 0, 26))
	label.TextColor3 = L.dim
	local valueLabel = new("TextLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 0),
		Size = UDim2.new(0.4, -10, 0, 26),
		FontFace = FONT_SEMI,
		TextSize = 14,
		TextColor3 = t.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	})
	local track = new("Frame", {
		Parent = f,
		Position = UDim2.new(0, 10, 0, 30),
		Size = UDim2.new(1, -20, 0, 3),
		BackgroundColor3 = t.Well,
		BackgroundTransparency = 0.3,
	}, { corner(2) })
	local fill = new("Frame", {
		Parent = track,
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = t.Accent,
		ZIndex = 2,
	}, {
		corner(2),
		new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(150, 150, 150), Color3.new(1, 1, 1)) }),
	})
	local knob = new("Frame", {
		Parent = track,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(12, 12),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 3,
	}, { corner(6) })
	new("UIStroke", { Parent = knob, Color = Color3.new(0, 0, 0), Transparency = 0.6, Thickness = 1 })
	rowHover(f, f, t)
	local hit = new("TextButton", {
		Parent = f,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, 20),
		Size = UDim2.new(1, 0, 1, -20),
		Text = "",
		ZIndex = 4,
	})

	local value = min
	local h = baseHandle(f, label)
	local function fmt(v)
		if step % 1 == 0 then
			return tostring(math.floor(v + 0.5))
		end
		local decimals = tostring(step):match("%.(%d+)$")
		return string.format("%." .. tostring(math.min(3, decimals and #decimals or 2)) .. "f", v)
	end
	function h:Set(v, silent)
		v = tonumber(v) or min
		v = clean(math.clamp(min + math.floor((v - min) / step + 0.5) * step, min, max))
		local changed = v ~= value
		value = v
		local rel = (value - min) / (max - min)
		fill.Size = UDim2.new(rel, 0, 1, 0)
		knob.Position = UDim2.new(rel, 0, 0.5, 0)
		valueLabel.Text = fmt(value) .. suffix
		if changed then
			markDirty(h)
		end
		if changed and not silent then
			fire(o.Callback, value)
		end
	end
	function h:Get()
		return value
	end

	local dragging = false
	local function fromX(x)
		local rel = math.clamp((x - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
		h:Set(min + rel * (max - min))
	end
	hit.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			tween(knob, { Size = UDim2.fromOffset(15, 15) })
			fromX(input.Position.X)
		end
	end)
	self._window:_connect(UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromX(input.Position.X)
		end
	end))
	self._window:_connect(UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if dragging then
				tween(knob, { Size = UDim2.fromOffset(12, 12) })
			end
			dragging = false
		end
	end))

	value = min - 1 -- force first Set to render
	h:Set(o.Default ~= nil and o.Default or min, true)
	searchable(self, f, label)
	registerFlag(o, h, self._window)
	return h
end

-- Two or three options (single pick) show as a segmented switch, like
-- Single | Switch | Multi; more, or Multi, open a list under the row.
function Elements:CreateDropdown(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	local multi = o.Multi == true
	local options = type(o.Options) == "table" and o.Options or {}
	local f = row(self)
	f.ClipsDescendants = true
	local label = rowLabel(f, t, o.Name or "Dropdown", UDim2.new(0.5, -10, 0, ROW))
	local body -- rebuilt by build()
	local selected = {} -- set of option -> true
	local single = nil
	local open = false
	local segmented = false
	local h = baseHandle(f, label)

	local valueLabel, arrow
	local optionButtons = {}
	local marks = {}
	local OPT_H, OPT_GAP, LIST_TOP, LIST_BOTTOM = 24, 2, 3, 4

	local function fit(instant)
		local hgt = ROW
		if segmented then
			hgt = 56
		elseif open and #options > 0 then
			hgt = ROW + LIST_TOP + #options * OPT_H + (#options - 1) * OPT_GAP + LIST_BOTTOM
		end
		local size = UDim2.new(1, 0, 0, hgt)
		if instant then
			f.Size = size
		else
			tween(f, { Size = size }, 0.25)
		end
		if arrow then
			tween(arrow, { Rotation = open and 180 or 0 })
		end
	end

	local function render()
		if valueLabel then
			if multi then
				local names = {}
				for _, opt_ in ipairs(options) do
					if selected[opt_] then
						table.insert(names, tostring(opt_))
					end
				end
				valueLabel.Text = #names > 0 and table.concat(names, ", ") or "None"
			else
				valueLabel.Text = single ~= nil and tostring(single) or "None"
			end
		end
		for opt_, b in pairs(optionButtons) do
			local on = multi and selected[opt_] or (not multi and single == opt_)
			b.BackgroundTransparency = on and 0 or 1
			b.TextTransparency = on and 0 or 0.4
			if marks[opt_] then
				marks[opt_].Visible = on and true or false
			end
		end
	end
	local function value()
		if multi then
			local out = {}
			for _, opt_ in ipairs(options) do
				if selected[opt_] then
					table.insert(out, opt_)
				end
			end
			return out
		end
		return single
	end
	local function pick(opt_)
		if multi then
			selected[opt_] = not selected[opt_] or nil
		else
			single = opt_
			if not segmented then
				open = false
				fit()
			end
		end
		render()
		markDirty(h)
		fire(o.Callback, value())
	end

	local function build()
		if body then
			body:Destroy()
		end
		optionButtons, marks, valueLabel, arrow = {}, {}, nil, nil
		segmented = not multi and #options >= 2 and #options <= 3
		body = new("Frame", {
			Parent = f,
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
		})
		if segmented then
			open = false
			label.Size = UDim2.new(1, -20, 0, 26)
			local seg = new("Frame", {
				Parent = body,
				Position = UDim2.new(0, 6, 0, 26),
				Size = UDim2.new(1, -12, 0, 24),
				BackgroundColor3 = L.field,
				BackgroundTransparency = L.light and 0 or 0.3,
			}, {
				corner(4),
				pad(2),
				new("UIListLayout", {
					Padding = UDim.new(0, 3),
					FillDirection = Enum.FillDirection.Horizontal,
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
			})
			local n = #options
			for i, opt_ in ipairs(options) do
				local b = new("TextButton", {
					Parent = seg,
					BackgroundColor3 = t.Well,
					BackgroundTransparency = 1,
					Size = UDim2.new(1 / n, -(3 * (n - 1)) / n, 1, 0),
					FontFace = FONT_SEMI,
					TextSize = 13,
					TextColor3 = t.Text,
					TextTransparency = 0.4,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Text = tostring(opt_),
					AutoButtonColor = false,
					LayoutOrder = i,
				}, { corner(3) })
				b.MouseEnter:Connect(function()
					b.TextTransparency = 0
				end)
				b.MouseLeave:Connect(render)
				b.MouseButton1Click:Connect(function()
					pick(opt_)
				end)
				optionButtons[opt_] = b
			end
		else
			label.Size = UDim2.new(0.5, -10, 0, ROW)
			local head = new("TextButton", {
				Parent = body,
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, ROW),
				Text = "",
			})
			valueLabel = new("TextLabel", {
				Parent = head,
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -28, 0, 0),
				Size = UDim2.new(0.5, -28, 1, 0),
				FontFace = FONT,
				TextSize = 13,
				TextColor3 = L.dim,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Text = "",
			})
			arrow = chevron(head, t.Text, 0.45)
			rowHover(head, f, t)
			head.MouseButton1Click:Connect(function()
				open = not open
				fit()
			end)
			local listFrame = new("Frame", {
				Parent = body,
				BackgroundTransparency = 1,
				Position = UDim2.new(0, 0, 0, ROW),
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
			}, { pad(LIST_TOP, 6, LIST_BOTTOM, 6), list(OPT_GAP) })
			for i, opt_ in ipairs(options) do
				local b = new("TextButton", {
					Parent = listFrame,
					BackgroundColor3 = t.Well,
					BackgroundTransparency = 1,
					Size = UDim2.new(1, 0, 0, OPT_H),
					FontFace = FONT,
					TextSize = 13,
					TextColor3 = t.Text,
					TextTransparency = 0.4,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Text = tostring(opt_),
					AutoButtonColor = false,
					LayoutOrder = i,
				}, { corner(4), pad(0, 10, 0, 18) })
				marks[opt_] = new("Frame", {
					Parent = b,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, -10, 0.5, 0),
					Size = UDim2.fromOffset(3, 12),
					BackgroundColor3 = t.Accent,
					Visible = false,
				}, { corner(2) })
				b.MouseEnter:Connect(function()
					b.TextTransparency = 0
				end)
				b.MouseLeave:Connect(render)
				b.MouseButton1Click:Connect(function()
					pick(opt_)
				end)
				optionButtons[opt_] = b
			end
		end
		render()
		fit(true)
	end

	function h:Set(v, silent)
		if multi then
			selected = {}
			if type(v) == "table" then
				for _, x in ipairs(v) do
					selected[x] = true
				end
			elseif v ~= nil then
				selected[v] = true
			end
		else
			single = v
		end
		render()
		markDirty(h)
		if not silent then
			fire(o.Callback, value())
		end
	end
	function h:Get()
		return value()
	end
	function h:Refresh(newOptions, keep)
		options = type(newOptions) == "table" and newOptions or {}
		local dropped = false
		if not keep then
			selected = {}
			single = nil
			markDirty(h)
		else
			-- Keep only choices that are still in the list.
			for x in pairs(selected) do
				if not table.find(options, x) then
					selected[x] = nil
					dropped = true
				end
			end
			if single ~= nil and not table.find(options, single) then
				single = nil
				dropped = true
			end
		end
		build()
		if dropped then
			markDirty(h)
			fire(o.Callback, value())
		end
	end

	build()
	if o.Default ~= nil then
		h:Set(o.Default, true)
	end
	searchable(self, f, label)
	registerFlag(o, h, self._window, nil, function(v)
		h:Set(v)
	end)
	return h
end

function Elements:CreateInput(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	local f = row(self)
	local label = rowLabel(f, t, o.Name or "Input", UDim2.new(0.45, -12, 1, 0))
	local box, focus = field(f, t, "TextBox", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.new(0.55, -4, 0, 22),
		FontFace = FONT,
		TextSize = 13,
		TextColor3 = t.Text,
		PlaceholderColor3 = L.dim:Lerp(L.field, 0.35),
		PlaceholderText = tostring(o.Placeholder or "Type here..."),
		Text = tostring(o.Default or ""),
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	pad(0, 8).Parent = box
	rowHover(f, f, t)
	box.Focused:Connect(function()
		focus(true)
	end)
	-- Numeric: the value is a number everywhere (Callback, Get, Set), and
	-- text that isn't one is put back to the last good value.
	local function parse(text)
		if o.Numeric then
			return tonumber(text)
		end
		return text
	end
	local last = parse(box.Text)
	local h -- set below; the focus handler needs it
	box.FocusLost:Connect(function(enter)
		focus(false)
		if o.OnEnterOnly and not enter then
			return
		end
		local v = parse(box.Text)
		if v == nil then
			box.Text = last ~= nil and tostring(last) or ""
			return
		end
		last = v
		markDirty(h)
		fire(o.Callback, v)
		if o.ClearOnSubmit then
			box.Text = ""
		end
	end)
	h = baseHandle(f, label)
	function h:Set(v, silent)
		local text = v == nil and "" or tostring(v)
		local p = parse(text)
		if p == nil and o.Numeric then
			-- Not a number: keep the last good value.
			box.Text = last ~= nil and tostring(last) or ""
			return
		end
		box.Text = text
		if p ~= nil then
			last = p
		end
		markDirty(h)
		if not silent and p ~= nil then
			fire(o.Callback, p)
		end
	end
	function h:Get()
		return parse(box.Text)
	end
	searchable(self, f, label)
	registerFlag(o, h, self._window)
	return h
end

function Elements:CreateKeybind(o)
	o = opt(o)
	local t = self._theme
	local f = row(self)
	local label = rowLabel(f, t, o.Name or "Keybind", UDim2.new(1, -104, 1, 0))
	local btn, focus = field(f, t, "TextButton", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		Size = UDim2.new(0, 80, 0, 22),
		FontFace = FONT_SEMI,
		TextSize = 13,
		TextColor3 = t.Text,
		Text = "",
		AutoButtonColor = false,
	})
	rowHover(f, f, t)
	-- A KeyCode, MouseButton2/3, or their names as strings.
	local function toKey(k)
		if k == "MouseButton2" or k == "MouseButton3" then
			return Enum.UserInputType[k]
		end
		if type(k) == "string" then
			local ok, v = pcall(function()
				return Enum.KeyCode[k]
			end)
			k = ok and v or nil
		end
		if typeof(k) ~= "EnumItem" then
			return nil
		end
		if k.EnumType == Enum.UserInputType and not MOUSE_BINDS[k] then
			return nil
		end
		return k
	end
	local key = toKey(o.Default)
	local listening = false
	local h = baseHandle(f, label)
	local w = self._window
	local function render()
		btn.Text = listening and "..." or keyName(key)
		focus(listening)
		-- While listening, the window's show/hide key and other keybinds stand down.
		if listening then
			w._binding = h
		elseif w._binding == h then
			w._binding = nil
		end
	end
	function h:Set(k, silent)
		key = toKey(k)
		render()
		markDirty(h)
		if not silent then
			fire(o.Changed, key)
		end
	end
	function h:Get()
		return key
	end
	btn.MouseButton1Click:Connect(function()
		listening = true
		render()
	end)
	self._window:_connect(UserInputService.InputBegan:Connect(function(input, gp)
		if listening then
			local ty = input.UserInputType
			-- This press sets the key; nothing else should act on it.
			if ty == Enum.UserInputType.Keyboard or MOUSE_BINDS[ty] then
				w._bindInput = input
			end
			if ty == Enum.UserInputType.Keyboard then
				listening = false
				if input.KeyCode == Enum.KeyCode.Escape then
					render() -- cancel, keep the old key
				elseif input.KeyCode == Enum.KeyCode.Backspace then
					h:Set(nil)
				else
					h:Set(input.KeyCode)
				end
			elseif MOUSE_BINDS[ty] then
				listening = false
				h:Set(ty)
			elseif ty == Enum.UserInputType.MouseButton1 or ty == Enum.UserInputType.Touch then
				listening = false -- clicked somewhere else: cancel
				render()
			end
			return
		end
		if gp or key == nil or w._binding or input == w._bindInput then
			return
		end
		if input.KeyCode == key or input.UserInputType == key then
			fire(o.Callback)
		end
	end))
	render()
	searchable(self, f, label)
	registerFlag(o, h, self._window, function()
		return key and key.Name or ""
	end, function(v)
		if toKey(v) ~= key then
			h:Set(v)
		end
	end)
	return h
end

-- Labels take an optional colour (1.1.5): CreateLabel({ Text, Color }),
-- h:SetColor(c) and h:SetText(text, c). A rarity, a status, a warning -
-- the commonest thing scripts wanted and had to hack by repainting the
-- TextLabel underneath. nil puts the theme's own colour back.
function Elements:CreateLabel(text)
	local color = nil
	if type(text) == "table" then
		color = text.Color
		text = text.Text or text.Name
	end
	local t = self._theme
	self._order += 1
	local f = new("Frame", {
		Parent = self._container,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 22),
		LayoutOrder = self._order,
	})
	local label = rowLabel(f, t, text or "")
	label.Position = UDim2.new(0, 4, 0, 0)
	label.Size = UDim2.new(1, -8, 1, 0)
	local dim = look(t).dim
	label.TextColor3 = typeof(color) == "Color3" and color or dim
	label.TextSize = 13
	local h = baseHandle(f, label)
	function h:SetColor(c)
		label.TextColor3 = typeof(c) == "Color3" and c or dim
	end
	function h:SetText(newText, c)
		label.Text = tostring(newText)
		if c ~= nil then
			h:SetColor(c)
		end
	end
	return h
end

function Elements:CreateParagraph(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	self._order += 1
	local f = new("Frame", {
		Parent = self._container,
		BackgroundColor3 = t.Element,
		BackgroundTransparency = L.rowT,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = self._order,
	}, { corner(4), pad(8, 10, 9, 10), list(3) })
	local title = new("TextLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 16),
		FontFace = FONT_SEMI,
		TextSize = 14,
		TextColor3 = t.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(o.Title or ""),
		LayoutOrder = 1,
	})
	local content = new("TextLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		FontFace = FONT,
		TextSize = 13,
		TextWrapped = true,
		TextColor3 = L.dim,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = tostring(o.Content or ""),
		LayoutOrder = 2,
	})
	local h = baseHandle(f, title)
	function h:SetContent(text)
		content.Text = tostring(text)
	end
	function h:Set(o2)
		o2 = opt(o2)
		if o2.Title ~= nil then
			title.Text = tostring(o2.Title)
		end
		if o2.Content ~= nil then
			content.Text = tostring(o2.Content)
		end
	end
	return h
end

-- A line across the page (or, with Space = true, just a gap).
function Elements:CreateDivider(o)
	o = opt(o)
	local t = self._theme
	local L = look(t)
	self._order += 1
	local f = new("Frame", {
		Parent = self._container,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, o.Space and 8 or 9),
		LayoutOrder = self._order,
	})
	if not o.Space then
		new("Frame", {
			Parent = f,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 4, 0.5, 0),
			Size = UDim2.new(1, -8, 0, 1),
			BackgroundColor3 = L.rim,
			BackgroundTransparency = L.light and 0.85 or 0.9,
			BorderSizePixel = 0,
		})
	end
	return baseHandle(f, nil)
end

-- A picture: Image = an asset id (number or "rbxassetid://..."), an
-- rbxthumb:// thumbnail (avatars, game icons) or any Roblox image URL.
-- Fitted inside the row without stretching.
local function imageId(v)
	if type(v) == "number" then
		return "rbxassetid://" .. math.floor(v)
	end
	v = tostring(v or "")
	if v:match("^%d+$") then
		return "rbxassetid://" .. v
	end
	return v
end

function Elements:CreateImage(o)
	if type(o) ~= "table" then
		o = { Image = o }
	end
	local f = row(self, 140)
	local img = new("ImageLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 8, 0, 8),
		Size = UDim2.new(1, -16, 1, -16),
		ScaleType = Enum.ScaleType.Fit,
		Image = imageId(o.Image),
	}, { corner(4) })
	local h = baseHandle(f, nil)
	function h:Set(v)
		img.Image = imageId(v)
	end
	function h:Get()
		return img.Image
	end
	h.Image = img
	return h
end

-- How far along something is: name, percent, and a bar that eases to the
-- new value.
function Elements:CreateProgress(o)
	o = opt(o)
	local t = self._theme
	local max = tonumber(o.Max) or 100
	if max <= 0 then
		max = 100
	end
	local f = row(self, 40)
	local label = rowLabel(f, t, o.Name or "Progress", UDim2.new(0.65, -10, 0, 24))
	label.TextColor3 = look(t).dim
	local valueLabel = new("TextLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 0),
		Size = UDim2.new(0.35, -10, 0, 24),
		FontFace = FONT_SEMI,
		TextSize = 14,
		TextColor3 = t.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
	})
	local track = new("Frame", {
		Parent = f,
		Position = UDim2.new(0, 10, 0, 28),
		Size = UDim2.new(1, -20, 0, 4),
		BackgroundColor3 = t.Well,
		BackgroundTransparency = 0.3,
		ClipsDescendants = true,
	}, { corner(2) })
	local fill = new("Frame", {
		Parent = track,
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = t.Accent,
	}, {
		corner(2),
		new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(150, 150, 150), Color3.new(1, 1, 1)) }),
	})
	local value = 0
	local h = baseHandle(f, label)
	function h:Set(v)
		value = math.clamp(tonumber(v) or 0, 0, max)
		local rel = value / max
		tween(fill, { Size = UDim2.new(rel, 0, 1, 0) }, 0.35)
		valueLabel.Text = tostring(math.floor(rel * 100 + 0.5)) .. "%"
	end
	function h:Get()
		return value
	end
	function h:SetMax(m)
		m = tonumber(m)
		if m and m > 0 then
			max = m
			h:Set(value)
		end
	end
	h:Set(o.Value or o.Default or 0)
	searchable(self, f, label)
	return h
end

-- A read-only number that counts up or down to its new value.
function Elements:CreateStat(o)
	o = opt(o)
	local t = self._theme
	local f = row(self)
	local label = rowLabel(f, t, o.Name or "Stat", UDim2.new(0.55, -10, 1, 0))
	local valueLabel = new("TextLabel", {
		Parent = f,
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 0),
		Size = UDim2.new(0.45, -10, 1, 0),
		FontFace = FONT_BOLD,
		TextSize = 15,
		TextColor3 = t.Text,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
	})
	local decimals = math.clamp(math.floor(tonumber(o.Decimals) or 0), 0, 4)
	local prefix, suffix = tostring(o.Prefix or ""), tostring(o.Suffix or "")
	-- Thousands get commas: 12500 -> 12,500.
	local function fmt(n)
		local s = string.format("%." .. decimals .. "f", n)
		local int, rest = s:match("^(-?%d+)(.*)$")
		if int then
			int = int:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^(-?),", "%1")
			s = int .. rest
		end
		return prefix .. s .. suffix
	end
	local shown = new("NumberValue", { Value = 0 })
	shown.Changed:Connect(function(v)
		valueLabel.Text = fmt(v)
	end)
	local value = tonumber(o.Value or o.Default) or 0
	shown.Value = value
	valueLabel.Text = fmt(value)
	local h = baseHandle(f, label)
	function h:Set(v)
		v = tonumber(v) or 0
		if v == value then
			return
		end
		-- Flash green going up, red going down, while it counts.
		local up = v > value
		value = v
		TweenService:Create(shown, TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Value = v }):Play()
		valueLabel.TextColor3 = up and t.Switch or t.Accent
		tween(valueLabel, { TextColor3 = t.Text }, 0.8)
	end
	function h:Add(n)
		h:Set(value + (tonumber(n) or 0))
	end
	function h:Get()
		return value
	end
	local destroy = h.Destroy
	function h:Destroy()
		shown:Destroy()
		destroy(h)
	end
	searchable(self, f, label)
	return h
end

-- Colour picker: a swatch on the row; click it to open a saturation/brightness
-- square, a hue strip and a hex box under the row.
function Elements:CreateColorPicker(o)
	o = opt(o)
	local t = self._theme
	local f = row(self)
	f.ClipsDescendants = true
	local label = rowLabel(f, t, o.Name or "Colour", UDim2.new(1, -70, 0, ROW))
	local head = new("TextButton", {
		Parent = f,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, ROW),
		Text = "",
	})
	rowHover(head
... (43 KB left)
