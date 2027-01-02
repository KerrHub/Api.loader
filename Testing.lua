local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

local CONFIG = {
	Title = "KERR HUB × Gemini",
	SubTitle = "RoChess! Analyzer & Overlay",
	DiscordUrl = "https://discord.gg/QxRKp9wNeE",
	EndpointUrl = "http://127.0.0.1:8765/analyze",
	MultiPV = 3,
	DepthSteps = { 12, 16, 20 },
	DefaultDepthIndex = 1,
	MinDelay = 0.35,
	MaxDelay = 1.15,
	BlunderThresholdCp = 150,
	RequireRoChessName = false, -- set true to only auto-run inside RoChess!
	ClickSoundId = "", -- optional rbxassetid://...
	EnableSnow = true,
}

local FILES_LIST = { "a", "b", "c", "d", "e", "f", "g", "h" }
local FILES_MAP = { a = 1, b = 2, c = 3, d = 4, e = 5, f = 6, g = 7, h = 8 }

local PIECE_VALUES = {
	p = 1, n = 3, b = 3, r = 5, q = 9, k = 0,
	P = 1, N = 3, B = 3, R = 5, Q = 9, K = 0,
}

local OPENINGS = {
	["rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR"] = "King's Pawn (1.e4)",
	["rnbqkbnr/pppppppp/8/8/3P4/8/PPP1PPPP/RNBQKBNR"] = "Queen's Pawn (1.d4)",
	["rnbqkbnr/pp1ppppp/8/2p5/4P3/8/PPPP1PPP/RNBQKBNR"] = "Sicilian Defense",
	["rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKBNR"] = "King's Knight Opening",
}

local LINE_STYLES = {
	[1] = { Color = Color3.fromRGB(34, 197, 94),  Thickness = 6, Transparency = 0.12 },
	[2] = { Color = Color3.fromRGB(59, 130, 246), Thickness = 4, Transparency = 0.32 },
	[3] = { Color = Color3.fromRGB(245, 158, 11), Thickness = 3, Transparency = 0.50 },
}

local THEME = {
	Bg = Color3.fromRGB(18, 21, 29),
	Panel = Color3.fromRGB(13, 15, 21),
	Header = Color3.fromRGB(24, 29, 40),
	Border = Color3.fromRGB(63, 72, 92),
	TrackOff = Color3.fromRGB(45, 50, 62),
	TrackOn = Color3.fromRGB(59, 130, 246),
	WarnOn = Color3.fromRGB(239, 68, 68),
	Knob = Color3.fromRGB(248, 250, 252),
	Text = Color3.fromRGB(241, 245, 249),
	SubText = Color3.fromRGB(148, 163, 184),
	Chip = Color3.fromRGB(35, 43, 61),
}

local State = {
	Enabled = false,
	AutoMove = false,
	ShowGhostPV = true,
	FlipBoard = false,
	Minimized = false,
	DepthIndex = CONFIG.DefaultDepthIndex,
	LastFen = nil,
	LastEval = "cp:0",
	LastPayload = nil,
	LastGrid = nil,
	LastSide = "w",
	MoveSeq = 0,
	Busy = false,
	OverlayFrames = {},
}

local function getHttpRequestFn()
	if type(request) == "function" then return request end
	if type(http_request) == "function" then return http_request end
	if type(syn) == "table" and type(syn.request) == "function" then return syn.request end
	return nil
end

local function getClipboardFn()
	if type(setclipboard) == "function" then return setclipboard end
	if type(toclipboard) == "function" then return toclipboard end
	return nil
end

local function getGuiParent()
	local ok, h = pcall(function()
		return gethui and gethui()
	end)
	if ok and h then return h end

	local coreOk = pcall(function()
		local probe = Instance.new("Folder")
		probe.Parent = CoreGui
		probe:Destroy()
	end)
	if coreOk then return CoreGui end

	return LocalPlayer:WaitForChild("PlayerGui")
end

local function playClick()
	if CONFIG.ClickSoundId == "" then return end
	local s = Instance.new("Sound")
	s.SoundId = CONFIG.ClickSoundId
	s.Volume = 0.35
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
end

local function isRoChess()
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(game.PlaceId)
	end)
	local name = (ok and info and info.Name) and string.lower(info.Name) or ""
	return string.find(name, "rochess", 1, true) ~= nil
end

if CONFIG.RequireRoChessName and not isRoChess() then
	return
end

-- Remove previous instance on re-execute
local parentGui = getGuiParent()
local existing = parentGui:FindFirstChild("KerrHub_RoChess_Gemini")
if existing then
	existing:Destroy()
end

-- Chess helpers
local function parseSquare(sq)
	if type(sq) ~= "string" or #sq < 2 then return nil end
	local fileIdx = FILES_MAP[string.sub(string.lower(sq), 1, 1)]
	local rankNum = tonumber(string.sub(sq, 2, 2))
	if not fileIdx or not rankNum or rankNum < 1 or rankNum > 8 then return nil end
	return fileIdx, rankNum
end

local function squareToNorm(sq, flip)
	local f, r = parseSquare(sq)
	if not f then return nil end
	local col = flip and (9 - f) or f
	local row = flip and r or (9 - r)
	return (col - 0.5) / 8, (row - 0.5) / 8
end

local function gridToPlacement(grid)
	local ranks = {}
	for r = 8, 1, -1 do
		local empty, rowStr = 0, ""
		for f = 1, 8 do
			local p = grid[r] and grid[r][f]
			if not p or p == "" or p == "." then
				empty += 1
			else
				if empty > 0 then
					rowStr ..= tostring(empty)
					empty = 0
				end
				rowStr ..= p
			end
		end
		if empty > 0 then rowStr ..= tostring(empty) end
		table.insert(ranks, rowStr)
	end
	return table.concat(ranks, "/")
end

local function buildFen(grid, side, castling, ep, halfmove, fullmove)
	return string.format(
		"%s %s %s %s %d %d",
		gridToPlacement(grid),
		side or "w",
		castling or "-",
		ep or "-",
		halfmove or 0,
		fullmove or 1
	)
end

local function detectOpening(fen)
	local placement = type(fen) == "string" and fen:match("^(%S+)")
	return (placement and OPENINGS[placement]) or "Live Middlegame"
end

local function parseEval(evalStr)
	if type(evalStr) ~= "string" then return 0 end
	local mate = evalStr:match("^mate:([%-]?%d+)")
	if mate then
		return (tonumber(mate) or 0) >= 0 and 10000 or -10000
	end
	local cp = evalStr:match("^cp:([%-]?%d+)")
	return cp and (tonumber(cp) or 0) or 0
end

local function checkSwing(prevEval, currEval)
	local delta = parseEval(currEval) - parseEval(prevEval)
	if delta <= -CONFIG.BlunderThresholdCp then return "BLUNDER_DROP" end
	if delta >= CONFIG.BlunderThresholdCp then return "TACTICAL_GAIN" end
	return "STEADY"
end

local function findHanging(grid, side)
	local out = {}
	if not grid then return out end
	local whiteTurn = (side == "w")
	for r = 1, 8 do
		for f = 1, 8 do
			local p = grid[r] and grid[r][f]
			if p and p ~= "." and p ~= "" then
				local isWhite = (p == string.upper(p))
				if isWhite == whiteTurn and (PIECE_VALUES[p] or 0) >= 3 then
					table.insert(out, { square = FILES_LIST[f] .. tostring(r), piece = p })
				end
			end
		end
	end
	return out
end

-- Build UI
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "KerrHub_RoChess_Gemini"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = parentGui

-- Optional board overlay (attach to your 8x8 board Frame via API.SetBoardOverlay)
local boardOverlay = nil

local function clearOverlay()
	for _, obj in ipairs(State.OverlayFrames) do
		if obj and obj.Parent then obj:Destroy() end
	end
	table.clear(State.OverlayFrames)
	if boardOverlay then
		for _, child in ipairs(boardOverlay:GetChildren()) do
			if child:IsA("Frame") and (child.Name:match("^MultiPVLine_") or child.Name:match("^ThreatTile_")) then
				child:Destroy()
			end
		end
	end
end

local function addSegment(container, x1, y1, x2, y2, style, zIdx, name)
	local sz = container.AbsoluteSize
	local p1 = Vector2.new(x1 * sz.X, y1 * sz.Y)
	local p2 = Vector2.new(x2 * sz.X, y2 * sz.Y)
	local d = p2 - p1
	if d.Magnitude < 2 then return end

	local seg = Instance.new("Frame")
	seg.Name = name
	seg.AnchorPoint = Vector2.new(0.5, 0.5)
	seg.Position = UDim2.fromOffset((p1.X + p2.X) * 0.5, (p1.Y + p2.Y) * 0.5)
	seg.Size = UDim2.fromOffset(d.Magnitude, style.Thickness)
	seg.Rotation = math.deg(math.atan2(d.Y, d.X))
	seg.BackgroundColor3 = style.Color
	seg.BackgroundTransparency = style.Transparency
	seg.BorderSizePixel = 0
	seg.ZIndex = zIdx
	seg.Parent = container
	Instance.new("UICorner", seg).CornerRadius = UDim.new(1, 0)

	local tip = Instance.new("Frame")
	tip.Name = "Tip"
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	tip.Position = UDim2.fromOffset(p2.X, p2.Y)
	tip.Size = UDim2.fromOffset(style.Thickness * 2.3, style.Thickness * 2.3)
	tip.BackgroundColor3 = style.Color
	tip.BackgroundTransparency = style.Transparency
	tip.BorderSizePixel = 0
	tip.ZIndex = zIdx + 1
	tip.Parent = container
	Instance.new("UICorner", tip).CornerRadius = UDim.new(1, 0)

	table.insert(State.OverlayFrames, seg)
	table.insert(State.OverlayFrames, tip)
end

local mainCard = Instance.new("Frame")
mainCard.Name = "MainCard"
mainCard.AnchorPoint = Vector2.new(0.5, 0.5)
mainCard.Position = UDim2.fromScale(0.5, 0.5)
mainCard.Size = UDim2.fromOffset(368, 224)
mainCard.BackgroundColor3 = THEME.Bg
mainCard.BorderSizePixel = 0
mainCard.ClipsDescendants = true
mainCard.Parent = screenGui
Instance.new("UICorner", mainCard).CornerRadius = UDim.new(0, 14)

local cardStroke = Instance.new("UIStroke")
cardStroke.Color = THEME.Border
cardStroke.Thickness = 1.2
cardStroke.Transparency = 0.25
cardStroke.Parent = mainCard

-- Snowfall layer
if CONFIG.EnableSnow then
	local snowLayer = Instance.new("Frame")
	snowLayer.Name = "SnowLayer"
	snowLayer.Size = UDim2.fromScale(1, 1)
	snowLayer.BackgroundTransparency = 1
	snowLayer.ZIndex = 1
	snowLayer.Parent = mainCard

	local flakes = {}
	for i = 1, 14 do
		local f = Instance.new("Frame")
		f.Size = UDim2.fromOffset(3, 3)
		f.Position = UDim2.fromScale(math.random(), math.random())
		f.BackgroundColor3 = Color3.fromRGB(226, 232, 240)
		f.BackgroundTransparency = 0.72
		f.BorderSizePixel = 0
		f.ZIndex = 1
		f.Parent = snowLayer
		Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
		table.insert(flakes, { frame = f, speed = 0.06 + math.random() * 0.08, drift = (math.random() - 0.5) * 0.03 })
	end

	RunService.RenderStepped:Connect(function(dt)
		if State.Minimized then return end
		for _, fl in ipairs(flakes) do
			local p = fl.frame.Position
			local ny = p.Y.Scale + fl.speed * dt
			local nx = p.X.Scale + fl.drift * dt
			if ny > 1.02 then ny = -0.04; nx = math.random() end
			if nx < 0 then nx = 1 elseif nx > 1 then nx = 0 end
			fl.frame.Position = UDim2.fromScale(nx, ny)
		end
	end)
end

-- Header (draggable)
local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 44)
header.BackgroundColor3 = THEME.Header
header.BorderSizePixel = 0
header.ZIndex = 4
header.Parent = mainCard

local titleLbl = Instance.new("TextLabel")
titleLbl.Position = UDim2.fromOffset(14, 4)
titleLbl.Size = UDim2.new(1, -170, 0, 20)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = CONFIG.Title
titleLbl.TextColor3 = THEME.Text
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 14
titleLbl.ZIndex = 5
titleLbl.Parent = header

local subLbl = Instance.new("TextLabel")
subLbl.Position = UDim2.fromOffset(14, 23)
subLbl.Size = UDim2.new(1, -170, 0, 16)
subLbl.BackgroundTransparency = 1
subLbl.Text = CONFIG.SubTitle
subLbl.TextColor3 = THEME.SubText
subLbl.TextXAlignment = Enum.TextXAlignment.Left
subLbl.Font = Enum.Font.Gotham
titleLbl.TextSize = 14
subLbl.TextSize = 11
subLbl.ZIndex = 5
subLbl.Parent = header

local discordBtn = Instance.new("TextButton")
discordBtn.Position = UDim2.new(1, -142, 0.5, -13)
discordBtn.Size = UDim2.fromOffset(72, 26)
discordBtn.BackgroundColor3 = THEME.Chip
discordBtn.Text = "Discord"
discordBtn.TextColor3 = Color3.fromRGB(147, 197, 253)
discordBtn.Font = Enum.Font.GothamBold
discordBtn.TextSize = 11
discordBtn.ZIndex = 5
discordBtn.Parent = header
Instance.new("UICorner", discordBtn).CornerRadius = UDim.new(1, 0)

local minBtn = Instance.new("TextButton")
minBtn.Position = UDim2.new(1, -62, 0.5, -13)
minBtn.Size = UDim2.fromOffset(26, 26)
minBtn.BackgroundColor3 = THEME.Chip
minBtn.Text = "-"
minBtn.TextColor3 = THEME.Text
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
minBtn.ZIndex = 5
minBtn.Parent = header
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(1, 0)

local closeBtn = Instance.new("TextButton")
closeBtn.Position = UDim2.new(1, -32, 0.5, -13)
closeBtn.Size = UDim2.fromOffset(26, 26)
closeBtn.BackgroundColor3 = Color3.fromRGB(127, 29, 29)
closeBtn.Text = "X"
closeBtn.TextColor3 = THEME.Text
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 12
closeBtn.ZIndex = 5
closeBtn.Parent = header
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(1, 0)

-- Drag logic
do
	local dragging, dragStart, startPos = false, nil, nil
	header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = mainCard.Position
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local d = input.Position - dragStart
			mainCard.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

-- Body
local body = Instance.new("Frame")
body.Name = "Body"
body.Position = UDim2.fromOffset(0, 44)
body.Size = UDim2.new(1, 0, 1, -44)
body.BackgroundTransparency = 1
body.ZIndex = 3
body.Parent = mainCard

local enableLbl = Instance.new("TextLabel")
enableLbl.Position = UDim2.fromOffset(14, 12)
enableLbl.Size = UDim2.new(1, -100, 0, 20)
enableLbl.BackgroundTransparency = 1
enableLbl.Text = "Gemini Overlay Toggle"
enableLbl.TextColor3 = THEME.Text
enableLbl.TextXAlignment = Enum.TextXAlignment.Left
enableLbl.Font = Enum.Font.GothamBold
enableLbl.TextSize = 13
enableLbl.ZIndex = 4
enableLbl.Parent = body

local track = Instance.new("TextButton")
track.AnchorPoint = Vector2.new(1, 0)
track.Position = UDim2.new(1, -14, 0, 8)
track.Size = UDim2.fromOffset(56, 30)
track.BackgroundColor3 = THEME.TrackOff
track.Text = ""
track.AutoButtonColor = false
track.ZIndex = 4
track.Parent = body
Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

local knob = Instance.new("Frame")
knob.AnchorPoint = Vector2.new(0, 0.5)
knob.Position = UDim2.new(0, 4, 0.5, 0)
knob.Size = UDim2.fromOffset(22, 22)
knob.BackgroundColor3 = THEME.Knob
knob.ZIndex = 5
knob.Parent = track
Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

local statusLbl = Instance.new("TextLabel")
statusLbl.Position = UDim2.fromOffset(14, 34)
statusLbl.Size = UDim2.new(1, -85, 0, 18)
statusLbl.BackgroundTransparency = 1
statusLbl.Text = "Paused • Bridge 127.0.0.1:8765"
statusLbl.TextColor3 = THEME.SubText
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.Font = Enum.Font.Gotham
statusLbl.TextSize = 11
statusLbl.ZIndex = 4
statusLbl.Parent = body

local pvBox = Instance.new("TextLabel")
pvBox.Position = UDim2.fromOffset(14, 58)
pvBox.Size = UDim2.new(1, -28, 0, 56)
pvBox.BackgroundColor3 = THEME.Panel
pvBox.Text = "Top-3 lines & eval will render here once board updates are fed."
pvBox.TextColor3 = THEME.Text
pvBox.TextWrapped = true
pvBox.TextXAlignment = Enum.TextXAlignment.Left
pvBox.TextYAlignment = Enum.TextYAlignment.Top
pvBox.Font = Enum.Font.Code
pvBox.TextSize = 11
pvBox.ZIndex = 4
pvBox.Parent = body
Instance.new("UICorner", pvBox).CornerRadius = UDim.new(0, 8)
local pvPad = Instance.new("UIPadding")
pvPad.PaddingLeft = UDim.new(0, 8)
pvPad.PaddingRight = UDim.new(0, 8)
pvPad.PaddingTop = UDim.new(0, 6)
pvPad.Parent = pvBox

local function makeChip(text, x, w)
	local b = Instance.new("TextButton")
	b.Position = UDim2.new(0, x, 1, -42)
	b.Size = UDim2.fromOffset(w, 28)
	b.BackgroundColor3 = THEME.Chip
	b.Text = text
	b.TextColor3 = THEME.Text
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.ZIndex = 4
	b.Parent = body
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
	return b
end

local depthChip = makeChip("D:" .. CONFIG.DepthSteps[State.DepthIndex], 14, 58)
local flipChip = makeChip("W", 78, 42)
local ghostChip = makeChip("PV:ON", 126, 62)
local autoChip = makeChip("Auto:OFF", 194, 78)
local fenChip = makeChip("FEN", 278, 76)

local function renderPayload(payload, grid, side)
	clearOverlay()
	if not boardOverlay or type(payload) ~= "table" then return {} end

	if grid and side then
		local sz = boardOverlay.AbsoluteSize
		for i, item in ipairs(findHanging(grid, side)) do
			local nx, ny = squareToNorm(item.square, State.FlipBoard)
			if nx and ny then
				local tile = Instance.new("Frame")
				tile.Name = "ThreatTile_" .. i
				tile.AnchorPoint = Vector2.new(0.5, 0.5)
				tile.Position = UDim2.fromOffset(nx * sz.X, ny * sz.Y)
				tile.Size = UDim2.fromOffset(sz.X / 8 * 0.88, sz.Y / 8 * 0.88)
				tile.BackgroundTransparency = 1
				tile.ZIndex = 6
				tile.Parent = boardOverlay
				local st = Instance.new("UIStroke")
				st.Color = Color3.fromRGB(244, 63, 94)
				st.Thickness = 2
				st.Transparency = 0.25
				st.Parent = tile
				table.insert(State.OverlayFrames, tile)
			end
		end
	end

	local lines = {}
	if type(payload.lines) == "table" then
		for i = 1, math.min(#payload.lines, CONFIG.MultiPV) do
			local e = payload.lines[i]
			local pv = type(e.pv) == "table" and e.pv or {}
			local mv = e.bestmove or pv[1]
			if mv then table.insert(lines, { rank = i, bestmove = mv, eval = e.eval or "0", pv = pv }) end
		end
	elseif payload.bestmove then
		table.insert(lines, { rank = 1, bestmove = payload.bestmove, eval = payload.eval or "0", pv = { payload.bestmove } })
	end

	for idx = #lines, 1, -1 do
		local ln = lines[idx]
		local st = LINE_STYLES[ln.rank] or LINE_STYLES[3]
		local x1, y1 = squareToNorm(ln.bestmove:sub(1, 2), State.FlipBoard)
		local x2, y2 = squareToNorm(ln.bestmove:sub(3, 4), State.FlipBoard)
		if x1 and x2 then
			addSegment(boardOverlay, x1, y1, x2, y2, st, 10 + (4 - ln.rank) * 3, "MultiPVLine_" .. ln.rank)
		end
	end

	if State.ShowGhostPV and lines[1] and type(lines[1].pv) == "table" then
		for i = 2, math.min(#lines[1].pv, 3) do
			local uci = lines[1].pv[i]
			local x1, y1 = squareToNorm(uci:sub(1, 2), State.FlipBoard)
			local x2, y2 = squareToNorm(uci:sub(3, 4), State.FlipBoard)
			if x1 and x2 then
				addSegment(boardOverlay, x1, y1, x2, y2, { Color = Color3.fromRGB(192, 132, 252), Thickness = 2, Transparency = 0.62 }, 8, "MultiPVLine_Ghost_" .. i)
			end
		end
	end

	local parts = {}
	for _, ln in ipairs(lines) do
		local seq = (#ln.pv > 0) and table.concat(ln.pv, " ", 1, math.min(#ln.pv, 3)) or ln.bestmove
		table.insert(parts, string.format("#%d %s (%s)", ln.rank, seq, tostring(ln.eval)))
	end
	pvBox.Text = (#parts > 0) and table.concat(parts, "\n") or "No legal lines returned."
	return lines
end

local function pulseAlert(kind, ms, fen)
	local col = THEME.TrackOn
	local tag = "READY"
	if kind == "BLUNDER_DROP" then col = THEME.WarnOn; tag = "EVAL DROP"
	elseif kind == "TACTICAL_GAIN" then col = Color3.fromRGB(34, 197, 94); tag = "SPIKE" end
	cardStroke.Color = col
	statusLbl.Text = string.format("%s • %d ms • %s", tag, math.floor(ms or 0), detectOpening(fen))
	TweenService:Create(cardStroke, TweenInfo.new(0.25), { Thickness = 2.2 }):Play()
	task.delay(0.6, function()
		if cardStroke and cardStroke.Parent then
			TweenService:Create(cardStroke, TweenInfo.new(0.4), { Thickness = 1.2 }):Play()
		end
	end)
end

local function syncToggle()
	TweenService:Create(knob, TweenInfo.new(0.15), { Position = UDim2.new(0, State.Enabled and 30 or 4, 0.5, 0) }):Play()
	TweenService:Create(track, TweenInfo.new(0.15), { BackgroundColor3 = State.Enabled and THEME.TrackOn or THEME.TrackOff }):Play()
	if not State.Enabled then
		clearOverlay()
		State.LastFen = nil
		statusLbl.Text = "Paused • Bridge 127.0.0.1:8765"
	else
		statusLbl.Text = "Armed • Waiting for board FEN"
	end
end

track.MouseButton1Click:Connect(function()
	playClick()
	State.Enabled = not State.Enabled
	syncToggle()
end)

depthChip.MouseButton1Click:Connect(function()
	playClick()
	State.DepthIndex = (State.DepthIndex % #CONFIG.DepthSteps) + 1
	depthChip.Text = "D:" .. tostring(CONFIG.DepthSteps[State.DepthIndex])
	State.LastFen = nil
end)

flipChip.MouseButton1Click:Connect(function()
	playClick()
	State.FlipBoard = not State.FlipBoard
	flipChip.Text = State.FlipBoard and "B" or "W"
	if State.LastPayload then
		renderPayload(State.LastPayload, State.LastGrid, State.LastSide)
	end
end)

ghostChip.MouseButton1Click:Connect(function()
	playClick()
	State.ShowGhostPV = not State.ShowGhostPV
	ghostChip.Text = State.ShowGhostPV and "PV:ON" or "PV:OFF"
	if State.LastPayload then
		renderPayload(State.LastPayload, State.LastGrid, State.LastSide)
	end
end)

autoChip.MouseButton1Click:Connect(function()
	playClick()
	State.AutoMove = not State.AutoMove
	autoChip.Text = State.AutoMove and "Auto:ON" or "Auto:OFF"
	autoChip.BackgroundColor3 = State.AutoMove and THEME.WarnOn or THEME.Chip
end)

fenChip.MouseButton1Click:Connect(function()
	playClick()
	local clip = getClipboardFn()
	if clip and State.LastFen then
		pcall(clip, State.LastFen)
		fenChip.Text = "Copied!"
		task.delay(1.1, function()
			if fenChip and fenChip.Parent then fenChip.Text = "FEN" end
		end)
	end
end)

discordBtn.MouseButton1Click:Connect(function()
	playClick()
	local clip = getClipboardFn()
	if clip then
		pcall(clip, CONFIG.DiscordUrl)
		discordBtn.Text = "Copied!"
		task.delay(1.2, function()
			if discordBtn and discordBtn.Parent then discordBtn.Text = "Discord" end
		end)
	end
end)

minBtn.MouseButton1Click:Connect(function()
	playClick()
	State.Minimized = not State.Minimized
	minBtn.Text = State.Minimized and "+" or "-"
	TweenService:Create(mainCard, TweenInfo.new(0.16), {
		Size = State.Minimized and UDim2.fromOffset(368, 44) or UDim2.fromOffset(368, 224),
	}):Play()
end)

closeBtn.MouseButton1Click:Connect(function()
	playClick()
	clearOverlay()
	screenGui:Destroy()
end)

-- Public API exposed on global table for your board scanner hook
local API = {}

function API.SetBoardOverlay(frame)
	boardOverlay = frame
end

function API.SetEnabled(flag)
	State.Enabled = flag == true
	syncToggle()
end

function API.OnBoardUpdate(grid, sideToMove, squareClickFn, meta)
	if not State.Enabled or State.Busy or not grid then return end
	meta = meta or {}
	local fen = buildFen(grid, sideToMove, meta.castling, meta.ep, meta.halfmove, meta.fullmove)
	if fen == State.LastFen then return end

	local req = getHttpRequestFn()
	if not req then
		statusLbl.Text = "No executor HTTP function found"
		return
	end

	State.LastFen = fen
	State.LastGrid = grid
	State.LastSide = sideToMove or "w"
	State.Busy = true
	State.MoveSeq += 1
	local seq = State.MoveSeq
	local depth = CONFIG.DepthSteps[State.DepthIndex]

	task.spawn(function()
		local t0 = os.clock()
		local ok, res = pcall(function()
			return req({
				Url = CONFIG.EndpointUrl,
				Method = "POST",
				Headers = { ["Content-Type"] = "application/json" },
				Body = HttpService:JSONEncode({ fen = fen, depth = depth, multipv = CONFIG.MultiPV }),
			})
		end)
		local ms = (os.clock() - t0) * 1000

		if ok and res and res.Body and seq == State.MoveSeq and State.Enabled then
			local decOk, payload = pcall(function()
				return HttpService:JSONDecode(res.Body)
			end)
			if decOk and type(payload) == "table" then
				State.LastPayload = payload
				local swing = checkSwing(State.LastEval, payload.eval)
				State.LastEval = payload.eval or State.LastEval
				local lines = renderPayload(payload, grid, sideToMove)
				pulseAlert(swing, ms, fen)

				local best = lines[1] and lines[1].bestmove
				if State.AutoMove and best and type(squareClickFn) == "function" then
					task.wait(math.random() * (CONFIG.MaxDelay - CONFIG.MinDelay) + CONFIG.MinDelay)
					if seq == State.MoveSeq and State.Enabled and State.AutoMove then
						squareClickFn(best:sub(1, 2))
						task.wait(0.08)
						squareClickFn(best:sub(3, 4))
					end
				end
			end
		elseif not ok then
			statusLbl.Text = "Bridge offline (check 127.0.0.1:8765)"
		end
		State.Busy = false
	end)
end

getgenv().KerrHubRoChess = API
print("[KERR HUB × Gemini] RoChess! UI mounted.")
