local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer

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
	CardBg = Color3.fromRGB(22, 25, 33),
	PanelBg = Color3.fromRGB(16, 19, 26),
	Border = Color3.fromRGB(63, 72, 92),
	TrackOff = Color3.fromRGB(45, 50, 62),
	TrackOn = Color3.fromRGB(59, 130, 246),
	WarnOn = Color3.fromRGB(239, 68, 68),
	Knob = Color3.fromRGB(248, 250, 252),
	Text = Color3.fromRGB(241, 245, 249),
	SubText = Color3.fromRGB(148, 163, 184),
	ChipBg = Color3.fromRGB(36, 44, 62),
	DiscordUrl = "https://discord.gg/QxRKp9wNeE",
}

local DEPTH_STEPS = { 12, 16, 20 }

local RoChessHub = {
	Enabled = false,
	AutoMove = false,
	ShowGhostPV = true,
	FlipBoard = false,
	DepthIndex = 1,
	MultiPV = 3,
	MinDelay = 0.35,
	MaxDelay = 1.15,
	BlunderThresholdCp = 150,
	EndpointUrl = "http://127.0.0.1:8765/analyze",
	LastFen = nil,
	LastEval = "cp:0",
	LastPayload = nil,
	LastMoveSeq = 0,
	Busy = false,
	LineFrames = {},
	ThreatFrames = {},
}

local function getHttpRequestFn()
	local req = (type(request) == "function" and request)
		or (type(http_request) == "function" and http_request)
		or (type(syn) == "table" and type(syn.request) == "function" and syn.request)
	return req
end

local function getClipboardFn()
	return (type(setclipboard) == "function" and setclipboard)
		or (type(toclipboard) == "function" and toclipboard)
end

local function playClick(soundId)
	if not soundId or soundId == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = 0.35
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
end

function RoChessHub.IsRoChess()
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(game.PlaceId)
	end)
	local name = (ok and info and info.Name) and string.lower(info.Name) or ""
	return string.find(name, "rochess", 1, true) ~= nil
end

local function parseSquare(sq)
	if type(sq) ~= "string" or #sq < 2 then
		return nil
	end
	local fileIdx = FILES_MAP[string.sub(string.lower(sq), 1, 1)]
	local rankNum = tonumber(string.sub(sq, 2, 2))
	if not fileIdx or not rankNum or rankNum < 1 or rankNum > 8 then
		return nil
	end
	return fileIdx, rankNum
end

function RoChessHub.SquareToNormalized(sq, flipBoard)
	local fileIdx, rankNum = parseSquare(sq)
	if not fileIdx then
		return nil
	end
	local col = flipBoard and (9 - fileIdx) or fileIdx
	local row = flipBoard and rankNum or (9 - rankNum)
	return (col - 0.5) / 8, (row - 0.5) / 8
end

function RoChessHub.GridToPlacement(grid)
	local ranks = {}
	for r = 8, 1, -1 do
		local empty = 0
		local rowStr = ""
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
		if empty > 0 then
			rowStr ..= tostring(empty)
		end
		table.insert(ranks, rowStr)
	end
	return table.concat(ranks, "/")
end

function RoChessHub.BuildFen(grid, sideToMove, castling, ep, halfmove, fullmove)
	local placement = RoChessHub.GridToPlacement(grid)
	return string.format(
		"%s %s %s %s %d %d",
		placement,
		sideToMove or "w",
		castling or "-",
		ep or "-",
		halfmove or 0,
		fullmove or 1
	)
end

function RoChessHub.DetectOpening(fen)
	if type(fen) ~= "string" then
		return "Custom Position"
	end
	local placement = fen:match("^(%S+)")
	return (placement and OPENINGS[placement]) or "Live Middlegame / Theory"
end

function RoChessHub.ParseEvalNumber(evalStr)
	if type(evalStr) ~= "string" then
		return 0
	end
	local mate = evalStr:match("^mate:([%-]?%d+)")
	if mate then
		local n = tonumber(mate) or 0
		return (n >= 0 and 10000 or -10000)
	end
	local cp = evalStr:match("^cp:([%-]?%d+)")
	return cp and (tonumber(cp) or 0) or 0
end

function RoChessHub.CheckSwing(prevEval, currEval, thresholdCp)
	thresholdCp = thresholdCp or RoChessHub.BlunderThresholdCp
	local delta = RoChessHub.ParseEvalNumber(currEval) - RoChessHub.ParseEvalNumber(prevEval)
	if delta <= -thresholdCp then
		return "BLUNDER_DROP", delta
	elseif delta >= thresholdCp then
		return "TACTICAL_GAIN", delta
	end
	return "STEADY", delta
end

function RoChessHub.FindHangingPieces(grid, sideToMove)
	local hanging = {}
	local isWhiteTurn = (sideToMove == "w")
	for r = 1, 8 do
		for f = 1, 8 do
			local p = grid[r] and grid[r][f]
			if p and p ~= "." and p ~= "" then
				local isWhitePiece = (p == string.upper(p))
				if isWhitePiece == isWhiteTurn and (PIECE_VALUES[p] or 0) >= 3 then
					local sq = FILES_LIST[f] .. tostring(r)
					table.insert(hanging, { piece = p, square = sq, rank = r, file = f })
				end
			end
		end
	end
	return hanging
end

function RoChessHub.ClearOverlay(container)
	for _, frame in ipairs(RoChessHub.LineFrames) do
		if frame and frame.Parent then
			frame:Destroy()
		end
	end
	table.clear(RoChessHub.LineFrames)

	for _, frame in ipairs(RoChessHub.ThreatFrames) do
		if frame and frame.Parent then
			frame:Destroy()
		end
	end
	table.clear(RoChessHub.ThreatFrames)

	if container then
		for _, child in ipairs(container:GetChildren()) do
			if child:IsA("Frame") and (child.Name:match("^MultiPVLine_") or child.Name:match("^ThreatTile_")) then
				child:Destroy()
			end
		end
	end
end

local function createSegment(container, x1, y1, x2, y2, style, zIndex, name)
	local absSize = container.AbsoluteSize
	local p1 = Vector2.new(x1 * absSize.X, y1 * absSize.Y)
	local p2 = Vector2.new(x2 * absSize.X, y2 * absSize.Y)
	local delta = p2 - p1
	if delta.Magnitude < 2 then
		return
	end

	local seg = Instance.new("Frame")
	seg.Name = name
	seg.AnchorPoint = Vector2.new(0.5, 0.5)
	seg.Position = UDim2.fromOffset((p1.X + p2.X) * 0.5, (p1.Y + p2.Y) * 0.5)
	seg.Size = UDim2.fromOffset(delta.Magnitude, style.Thickness)
	seg.Rotation = math.deg(math.atan2(delta.Y, delta.X))
	seg.BackgroundColor3 = style.Color
	seg.BackgroundTransparency = style.Transparency
	seg.BorderSizePixel = 0
	seg.ZIndex = zIndex
	seg.Parent = container

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = seg

	local tip = Instance.new("Frame")
	tip.Name = "Tip"
	tip.AnchorPoint = Vector2.new(0.5, 0.5)
	tip.Position = UDim2.fromOffset(p2.X, p2.Y)
	tip.Size = UDim2.fromOffset(style.Thickness * 2.3, style.Thickness * 2.3)
	tip.BackgroundColor3 = style.Color
	tip.BackgroundTransparency = style.Transparency
	tip.BorderSizePixel = 0
	tip.ZIndex = zIndex + 1
	tip.Parent = container

	local tipCorner = Instance.new("UICorner")
	tipCorner.CornerRadius = UDim.new(1, 0)
	tipCorner.Parent = tip

	table.insert(RoChessHub.LineFrames, seg)
	table.insert(RoChessHub.LineFrames, tip)
end

function RoChessHub.RenderThreats(container, grid, sideToMove)
	if not container or not grid then
		return
	end
	local hanging = RoChessHub.FindHangingPieces(grid, sideToMove)
	local absSize = container.AbsoluteSize
	local cellW = absSize.X / 8
	local cellH = absSize.Y / 8

	for i, item in ipairs(hanging) do
		local nx, ny = RoChessHub.SquareToNormalized(item.square, RoChessHub.FlipBoard)
		if nx and ny then
			local box = Instance.new("Frame")
			box.Name = "ThreatTile_" .. i
			box.AnchorPoint = Vector2.new(0.5, 0.5)
			box.Position = UDim2.fromOffset(nx * absSize.X, ny * absSize.Y)
			box.Size = UDim2.fromOffset(cellW * 0.88, cellH * 0.88)
			box.BackgroundTransparency = 1
			box.ZIndex = 6
			box.Parent = container

			local stroke = Instance.new("UIStroke")
			stroke.Color = Color3.fromRGB(244, 63, 94)
			stroke.Thickness = 2
			stroke.Transparency = 0.25
			stroke.Parent = box

			table.insert(RoChessHub.ThreatFrames, box)
		end
	end
end

local function normalizeTopLines(payload)
	local lines = {}
	if type(payload) == "table" and type(payload.lines) == "table" then
		for i = 1, math.min(#payload.lines, RoChessHub.MultiPV) do
			local entry = payload.lines[i]
			if type(entry) == "table" then
				local pv = type(entry.pv) == "table" and entry.pv or {}
				local move = entry.bestmove or pv[1]
				if move then
					table.insert(lines, {
						rank = i,
						bestmove = move,
						eval = entry.eval or "0",
						pv = pv,
					})
				end
			end
		end
	end
	if #lines == 0 and type(payload) == "table" and payload.bestmove then
		table.insert(lines, {
			rank = 1,
			bestmove = payload.bestmove,
			eval = payload.eval or "0",
			pv = { payload.bestmove },
		})
	end
	return lines
end

function RoChessHub.RenderOverlay(container, payload, grid, sideToMove, summaryLabel)
	if not container then
		return {}
	end
	RoChessHub.ClearOverlay(container)
	RoChessHub.RenderThreats(container, grid, sideToMove)

	local lines = normalizeTopLines(payload)
	for idx = #lines, 1, -1 do
		local line = lines[idx]
		local style = LINE_STYLES[line.rank] or LINE_STYLES[3]
		local move = line.bestmove
		local x1, y1 = RoChessHub.SquareToNormalized(move:sub(1, 2), RoChessHub.FlipBoard)
		local x2, y2 = RoChessHub.SquareToNormalized(move:sub(3, 4), RoChessHub.FlipBoard)
		if x1 and x2 then
			createSegment(container, x1, y1, x2, y2, style, 10 + (4 - line.rank) * 3, "MultiPVLine_" .. line.rank)
		end
	end

	if RoChessHub.ShowGhostPV and lines[1] and type(lines[1].pv) == "table" then
		for i = 2, math.min(#lines[1].pv, 3) do
			local uci = lines[1].pv[i]
			local x1, y1 = RoChessHub.SquareToNormalized(uci:sub(1, 2), RoChessHub.FlipBoard)
			local x2, y2 = RoChessHub.SquareToNormalized(uci:sub(3, 4), RoChessHub.FlipBoard)
			if x1 and x2 then
				createSegment(
					container,
					x1,
					y1,
					x2,
					y2,
					{ Color = Color3.fromRGB(192, 132, 252), Thickness = 2, Transparency = 0.62 },
					8,
					"MultiPVLine_Ghost_" .. i
				)
			end
		end
	end

	if summaryLabel then
		local parts = {}
		for _, line in ipairs(lines) do
			local pvPreview = (#line.pv > 0) and table.concat(line.pv, " ", 1, math.min(#line.pv, 3)) or line.bestmove
			table.insert(parts, string.format("#%d %s (%s)", line.rank, pvPreview, tostring(line.eval)))
		end
		summaryLabel.Text = (#parts > 0) and table.concat(parts, "  |  ") or "No lines"
	end

	return lines
end

function RoChessHub.PulseStroke(stroke, statusLabel, kind, latencyMs, opening)
	if not stroke then
		return
	end
	local color = THEME.TrackOn
	local tag = "GEMINI READY"
	if kind == "BLUNDER_DROP" then
		color = Color3.fromRGB(239, 68, 68)
		tag = "EVAL DROP ALERT"
	elseif kind == "TACTICAL_GAIN" then
		color = Color3.fromRGB(34, 197, 94)
		tag = "ADVANTAGE SPIKE"
	end

	stroke.Color = color
	if statusLabel then
		statusLabel.Text = string.format("%s • %d ms • %s", tag, math.floor(latencyMs or 0), opening or "Live")
	end

	TweenService:Create(stroke, TweenInfo.new(0.25), { Thickness = 2.2 }):Play()
	task.delay(0.6, function()
		if stroke and stroke.Parent then
			TweenService:Create(stroke, TweenInfo.new(0.4), { Thickness = 1 }):Play()
		end
	end)
end

function RoChessHub.Mount(parent, opts)
	opts = opts or {}
	local boardOverlay = opts.BoardOverlay
	local squareClickFn = opts.SquareClickFn
	local clickSoundId = opts.ClickSoundId
	local httpRequestFn = opts.HttpRequestFn or getHttpRequestFn()
	local clipboardFn = opts.ClipboardFn or getClipboardFn()

	local card = Instance.new("Frame")
	card.Name = "KerrHubGeminiCard"
	card.Size = opts.Size or UDim2.new(1, 0, 0, 148)
	card.BackgroundColor3 = THEME.CardBg
	card.BorderSizePixel = 0
	card.Parent = parent

	Instance.new("UICorner", card).CornerRadius = UDim.new(0, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = THEME.Border
	stroke.Thickness = 1
	stroke.Transparency = 0.35
	stroke.Parent = card

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(14, 10)
	title.Size = UDim2.new(1, -180, 0, 22)
	title.BackgroundTransparency = 1
	title.Text = "KERR HUB × Gemini"
	title.TextColor3 = THEME.Text
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Font = Enum.Font.GothamBold
	title.TextSize = 15
	title.Parent = card

	local discordBtn = Instance.new("TextButton")
	discordBtn.Position = UDim2.new(1, -162, 0, 10)
	discordBtn.Size = UDim2.fromOffset(82, 24)
	discordBtn.BackgroundColor3 = THEME.ChipBg
	discordBtn.Text = "Discord"
	discordBtn.TextColor3 = Color3.fromRGB(147, 197, 253)
	discordBtn.Font = Enum.Font.GothamBold
	discordBtn.TextSize = 11
	discordBtn.Parent = card
	Instance.new("UICorner", discordBtn).CornerRadius = UDim.new(1, 0)

	discordBtn.MouseButton1Click:Connect(function()
		playClick(clickSoundId)
		if clipboardFn then
			pcall(clipboardFn, THEME.DiscordUrl)
			discordBtn.Text = "Copied!"
			task.delay(1.2, function()
				if discordBtn and discordBtn.Parent then
					discordBtn.Text = "Discord"
				end
			end)
		end
	end)

	local track = Instance.new("TextButton")
	track.AnchorPoint = Vector2.new(1, 0)
	track.Position = UDim2.new(1, -14, 0, 8)
	track.Size = UDim2.fromOffset(56, 30)
	track.BackgroundColor3 = THEME.TrackOff
	track.Text = ""
	track.AutoButtonColor = false
	track.Parent = card
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0, 0.5)
	knob.Position = UDim2.new(0, 4, 0.5, 0)
	knob.Size = UDim2.fromOffset(22, 22)
	knob.BackgroundColor3 = THEME.Knob
	knob.Parent = track
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Position = UDim2.fromOffset(14, 34)
	statusLabel.Size = UDim2.new(1, -28, 0, 18)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Text = "Idle • Bridge 127.0.0.1:8765"
	statusLabel.TextColor3 = THEME.SubText
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left
	statusLabel.Font = Enum.Font.Gotham
	statusLabel.TextSize = 12
	statusLabel.Parent = card

	local summaryLabel = Instance.new("TextLabel")
	summaryLabel.Position = UDim2.fromOffset(14, 54)
	summaryLabel.Size = UDim2.new(1, -28, 0, 34)
	summaryLabel.BackgroundColor3 = THEME.PanelBg
	summaryLabel.Text = "Top-3 lines will appear here"
	summaryLabel.TextColor3 = THEME.Text
	summaryLabel.TextWrapped = true
	summaryLabel.TextXAlignment = Enum.TextXAlignment.Left
	summaryLabel.Font = Enum.Font.Code
	summaryLabel.TextSize = 11
	summaryLabel.Parent = card
	Instance.new("UICorner", summaryLabel).CornerRadius = UDim.new(0, 8)

	local function makeChip(text, xOffset, width)
		local btn = Instance.new("TextButton")
		btn.Position = UDim2.new(0, xOffset, 1, -40)
		btn.Size = UDim2.fromOffset(width, 28)
		btn.BackgroundColor3 = THEME.ChipBg
		btn.Text = text
		btn.TextColor3 = THEME.Text
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.Parent = card
		Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
		return btn
	end

	local depthChip = makeChip("Depth: 12", 14, 76)
	local flipChip = makeChip("Flip: W", 96, 68)
	local autoChip = makeChip("Auto: OFF", 170, 78)
	local fenChip = makeChip("Copy FEN", 254, 76)

	local function syncToggle()
		local targetPos = UDim2.new(0, RoChessHub.Enabled and 30 or 4, 0.5, 0)
		local targetCol = RoChessHub.Enabled and THEME.TrackOn or THEME.TrackOff
		TweenService:Create(knob, TweenInfo.new(0.15), { Position = targetPos }):Play()
		TweenService:Create(track, TweenInfo.new(0.15), { BackgroundColor3 = targetCol }):Play()
		if not RoChessHub.Enabled then
			RoChessHub.ClearOverlay(boardOverlay)
			RoChessHub.LastFen = nil
			statusLabel.Text = "Paused"
		end
	end

	track.MouseButton1Click:Connect(function()
		playClick(clickSoundId)
		RoChessHub.Enabled = not RoChessHub.Enabled
		syncToggle()
	end)

	depthChip.MouseButton1Click:Connect(function()
		playClick(clickSoundId)
		RoChessHub.DepthIndex = (RoChessHub.DepthIndex % #DEPTH_STEPS) + 1
		depthChip.Text = "Depth: " .. tostring(DEPTH_STEPS[RoChessHub.DepthIndex])
		RoChessHub.LastFen = nil
	end)

	flipChip.MouseButton1Click:Connect(function()
		playClick(clickSoundId)
		RoChessHub.FlipBoard = not RoChessHub.FlipBoard
		flipChip.Text = RoChessHub.FlipBoard and "Flip: B" or "Flip: W"
		if RoChessHub.LastPayload and boardOverlay then
			RoChessHub.RenderOverlay(boardOverlay, RoChessHub.LastPayload, nil, nil, summaryLabel)
		end
	end)

	autoChip.MouseButton1Click:Connect(function()
		playClick(clickSoundId)
		RoChessHub.AutoMove = not RoChessHub.AutoMove
		autoChip.Text = RoChessHub.AutoMove and "Auto: ON" or "Auto: OFF"
		autoChip.BackgroundColor3 = RoChessHub.AutoMove and THEME.WarnOn or THEME.ChipBg
	end)

	fenChip.MouseButton1Click:Connect(function()
		playClick(clickSoundId)
		if clipboardFn and RoChessHub.LastFen then
			pcall(clipboardFn, RoChessHub.LastFen)
			fenChip.Text = "FEN Copied"
			task.delay(1.2, function()
				if fenChip and fenChip.Parent then
					fenChip.Text = "Copy FEN"
				end
			end)
		end
	end)

	local function onBoardUpdate(grid, sideToMove, meta)
		if not RoChessHub.Enabled or RoChessHub.Busy or not grid then
			return
		end
		meta = meta or {}
		local fen = RoChessHub.BuildFen(grid, sideToMove, meta.castling, meta.ep, meta.halfmove, meta.fullmove)
		if fen == RoChessHub.LastFen then
			return
		end
		if not httpRequestFn then
			statusLabel.Text = "Missing executor HTTP function"
			return
		end

		RoChessHub.LastFen = fen
		RoChessHub.Busy = true
		RoChessHub.LastMoveSeq += 1
		local seq = RoChessHub.LastMoveSeq
		local depth = DEPTH_STEPS[RoChessHub.DepthIndex]
		local opening = RoChessHub.DetectOpening(fen)

		task.spawn(function()
			local t0 = os.clock()
			local ok, res = pcall(function()
				return httpRequestFn({
					Url = RoChessHub.EndpointUrl,
					Method = "POST",
					Headers = { ["Content-Type"] = "application/json" },
					Body = HttpService:JSONEncode({
						fen = fen,
						depth = depth,
						multipv = RoChessHub.MultiPV,
					}),
				})
			end)
			local latencyMs = (os.clock() - t0) * 1000

			if ok and res and res.Body and seq == RoChessHub.LastMoveSeq and RoChessHub.Enabled then
				local decodedOk, payload = pcall(function()
					return HttpService:JSONDecode(res.Body)
				end)
				if decodedOk and type(payload) == "table" then
					RoChessHub.LastPayload = payload
					local swingKind = RoChessHub.CheckSwing(RoChessHub.LastEval, payload.eval)
					RoChessHub.LastEval = payload.eval or RoChessHub.LastEval

					local lines = RoChessHub.RenderOverlay(boardOverlay, payload, grid, sideToMove, summaryLabel)
					RoChessHub.PulseStroke(stroke, statusLabel, swingKind, latencyMs, opening)

					local best = lines[1] and lines[1].bestmove
					if RoChessHub.AutoMove and best and type(squareClickFn) == "function" then
						task.wait(math.random() * (RoChessHub.MaxDelay - RoChessHub.MinDelay) + RoChessHub.MinDelay)
						if seq == RoChessHub.LastMoveSeq and RoChessHub.Enabled and RoChessHub.AutoMove then
							squareClickFn(best:sub(1, 2))
							task.wait(0.08)
							squareClickFn(best:sub(3, 4))
						end
					end
				end
			end

			RoChessHub.Busy = false
		end)
	end

	return {
		Card = card,
		OnBoardUpdate = onBoardUpdate,
		SetEnabled = function(state)
			RoChessHub.Enabled = state == true
			syncToggle()
		end,
	}
end

return RoChessHub
