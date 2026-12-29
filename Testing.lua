local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local Stats = game:GetService("Stats")

local LocalPlayer = Players.LocalPlayer
local DISCORD_INVITE = "https://discord.gg/QxRKp9wNeE"

local KerrHubPerf = {}

local function copyToClipboard(text)
	local fn = setclipboard or toclipboard or (syn and syn.write_clipboard) or (Clipboard and Clipboard.set)
	if type(fn) == "function" then
		return pcall(fn, text)
	end
	return false
end

local autoCopied = copyToClipboard(DISCORD_INVITE)

function KerrHubPerf.CopyDiscord(customUrl)
	return copyToClipboard(customUrl or DISCORD_INVITE)
end

local ConnTracker = {}
ConnTracker.__index = ConnTracker

function ConnTracker.new(name)
	return setmetatable({
		name = name or "KerrHubModule",
		conns = {},
		threads = {},
	}, ConnTracker)
end

function ConnTracker:connect(signal, tag, fn)
	local conn = signal:Connect(fn)
	self.conns[#self.conns + 1] = {
		conn = conn,
		tag = tag or "unnamed",
		connectedAt = os.clock(),
	}
	return conn
end

function ConnTracker:trackThread(thread, tag)
	self.threads[#self.threads + 1] = {
		thread = thread,
		tag = tag or "loop",
	}
	return thread
end

function ConnTracker:countActive()
	local active = 0
	for _, entry in ipairs(self.conns) do
		if entry.conn and entry.conn.Connected then
			active += 1
		end
	end
	return active
end

function ConnTracker:dump()
	for i, entry in ipairs(self.conns) do
		warn(string.format(
			"[CONN:%s #%d] tag=%s connected=%s age=%.1fs",
			self.name, i, entry.tag, tostring(entry.conn.Connected), os.clock() - entry.connectedAt
		))
	end
end

function ConnTracker:cleanup()
	for _, entry in ipairs(self.conns) do
		if entry.conn and entry.conn.Connected then
			entry.conn:Disconnect()
		end
	end
	table.clear(self.conns)

	for _, item in ipairs(self.threads) do
		pcall(task.cancel, item.thread)
	end
	table.clear(self.threads)
end

KerrHubPerf.ConnTracker = ConnTracker

local ExtraTrim = {}

function ExtraTrim.isInFov(origin, targetPos, fovDeg)
	local cam = Workspace.CurrentCamera
	if not cam then return true end
	local toTarget = targetPos - origin
	local len = toTarget.Magnitude
	if len <= 0.001 then return true end
	local forward = cam.CFrame.LookVector
	local cosThreshold = math.cos(math.rad((fovDeg or 95) * 0.5))
	return forward:Dot(toTarget / len) >= cosThreshold
end

function ExtraTrim.setPostTrim(enabled, savedMap)
	savedMap = savedMap or {}
	if enabled then
		for _, obj in ipairs(Lighting:GetChildren()) do
			if obj:IsA("BloomEffect") or obj:IsA("BlurEffect") or obj:IsA("SunRaysEffect") or obj:IsA("DepthOfFieldEffect") then
				if savedMap[obj] == nil then
					savedMap[obj] = obj.Enabled
				end
				obj.Enabled = false
			end
		end
	else
		for obj, wasEnabled in pairs(savedMap) do
			if obj and obj.Parent then
				obj.Enabled = wasEnabled
			end
		end
	end
	return savedMap
end

function ExtraTrim.shouldRunPreview(previewState, isHubOpen, isImageTabActive)
	if not previewState or previewState.paused then return false end
	if isHubOpen == false then return false end
	if isImageTabActive == false then return false end
	return true
end

KerrHubPerf.ExtraTrim = ExtraTrim

local PresetCache = {}
PresetCache.__index = PresetCache

function PresetCache.new(maxSlots)
	return setmetatable({
		maxSlots = maxSlots or 2,
		order = {},
		entries = {},
		inFlight = {},
	}, PresetCache)
end

local function removeFromOrder(order, key)
	for i = #order, 1, -1 do
		if order[i] == key then
			table.remove(order, i)
			return
		end
	end
end

function PresetCache:touch(key)
	removeFromOrder(self.order, key)
	self.order[#self.order + 1] = key
end

function PresetCache:evictIfNeeded(onEvict)
	while #self.order > self.maxSlots do
		local oldestKey = table.remove(self.order, 1)
		local evicted = self.entries[oldestKey]
		self.entries[oldestKey] = nil
		if onEvict and evicted then
			pcall(onEvict, oldestKey, evicted)
		end
	end
end

function PresetCache:getOrFetch(key, url, fetcher, imageLabel, onEvict)
	if not key or not url then return nil end

	local cached = self.entries[key]
	if cached then
		cached.lastUsed = os.clock()
		self:touch(key)
		if imageLabel and imageLabel.Image ~= cached.asset then
			imageLabel.Image = cached.asset
		end
		return cached.asset
	end

	if self.inFlight[key] then
		return nil
	end
	self.inFlight[key] = true

	local ok, asset = pcall(fetcher, url)
	self.inFlight[key] = nil

	if not ok or not asset then
		return nil
	end

	self.entries[key] = {
		url = url,
		asset = asset,
		lastUsed = os.clock(),
	}
	self:touch(key)
	self:evictIfNeeded(onEvict)

	if imageLabel then
		imageLabel.Image = asset
	end
	return asset
end

function PresetCache:clear(imageLabel)
	table.clear(self.order)
	table.clear(self.entries)
	table.clear(self.inFlight)
	if imageLabel then
		imageLabel.Image = ""
	end
end

KerrHubPerf.PresetCache = PresetCache

local QualityController = {
	_snapshot = {},
	_postTrimMap = {},
	_tracker = ConnTracker.new("QualityController"),
	_scannedOnce = false,
}

local function saveLightingSnapshot()
	if next(QualityController._snapshot) ~= nil then return end
	QualityController._snapshot.GlobalShadows = Lighting.GlobalShadows
	QualityController._snapshot.ShadowSoftness = Lighting.ShadowSoftness
	QualityController._snapshot.FogEnd = Lighting.FogEnd
	QualityController._snapshot.Effects = {}

	for _, obj in ipairs(Lighting:GetChildren()) do
		if obj:IsA("PostEffect") then
			QualityController._snapshot.Effects[obj] = obj.Enabled
		end
	end
end

function QualityController.apply(mode)
	saveLightingSnapshot()
	mode = mode or "balanced"

	if mode == "restore" then
		pcall(function()
			Lighting.GlobalShadows = QualityController._snapshot.GlobalShadows
			Lighting.ShadowSoftness = QualityController._snapshot.ShadowSoftness
			Lighting.FogEnd = QualityController._snapshot.FogEnd
			for obj, wasEnabled in pairs(QualityController._snapshot.Effects or {}) do
				if obj and obj.Parent then
					obj.Enabled = wasEnabled
				end
			end
			ExtraTrim.setPostTrim(false, QualityController._postTrimMap)
			table.clear(QualityController._postTrimMap)
		end)
		QualityController._tracker:cleanup()
		return
	end

	pcall(function()
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.2
		Lighting.FogEnd = 1000
		ExtraTrim.setPostTrim(true, QualityController._postTrimMap)
	end)

	if not QualityController._scannedOnce then
		QualityController._scannedOnce = true
		local thread = task.spawn(function()
			local items = Workspace:GetDescendants()
			for i = 1, #items do
				local v = items[i]
				if v:IsA("Trail") or v:IsA("Beam") then
					v.Enabled = false
				end
				if i % 500 == 0 then
					task.wait()
				end
			end
		end)
		QualityController._tracker:trackThread(thread, "workspaceBoostScan")
	end

	if QualityController._tracker:countActive() == 0 then
		local accum = 0
		QualityController._tracker:connect(RunService.Heartbeat, "adaptiveGuard", function(dt)
			accum += dt
			if accum < 1.0 then return end
			accum = 0
			if dt > 0.04 then
				pcall(function()
					Lighting.ShadowSoftness = 0.05
				end)
			end
		end)
	end
end

KerrHubPerf.Quality = QualityController

local TargetScanner = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local excludeList = {}

local function rebuildExcludeList(character)
	table.clear(excludeList)
	if character then
		excludeList[#excludeList + 1] = character
	end
	local ignoreFolder = Workspace:FindFirstChild("Ignore")
	if ignoreFolder then
		excludeList[#excludeList + 1] = ignoreFolder
	end
	rayParams.FilterDescendantsInstances = excludeList
end

local function getRoot(character)
	if not character then return nil end
	return character:FindFirstChild("HumanoidRootPart") or character:FindFirstChildWhichIsA("BasePart")
end

local function isValidEnemy(player)
	if player == LocalPlayer then return false end
	if LocalPlayer.Team and player.Team and player.Team == LocalPlayer.Team then
		return false
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false end
	return getRoot(char) ~= nil
end

local function hasLineOfSight(origin, targetPos, targetChar)
	local dir = targetPos - origin
	local dist = dir.Magnitude
	if dist <= 0.001 then return true end

	local result = Workspace:Raycast(origin, dir, rayParams)
	if not result then
		return true
	end
	return targetChar and result.Instance:IsDescendantOf(targetChar) or false
end

function TargetScanner.findClosest(maxRange, requireLos, fovDeg)
	local myChar = LocalPlayer.Character
	local myRoot = getRoot(myChar)
	if not myRoot then return nil, nil end

	local origin = myRoot.Position
	local maxRangeSq = maxRange * maxRange
	local bestDistSq = maxRangeSq
	local bestPlayer, bestRoot = nil, nil

	rebuildExcludeList(myChar)

	for _, player in ipairs(Players:GetPlayers()) do
		if isValidEnemy(player) then
			local char = player.Character
			local root = getRoot(char)
			local pos = root.Position
			local delta = pos - origin
			local distSq = delta:Dot(delta)

			if distSq < bestDistSq then
				if not fovDeg or ExtraTrim.isInFov(origin, pos, fovDeg) then
					if not requireLos or hasLineOfSight(origin, pos, char) then
						bestDistSq = distSq
						bestPlayer = player
						bestRoot = root
					end
				end
			end
		end
	end

	return bestPlayer, bestRoot
end

KerrHubPerf.Scanner = TargetScanner

local MediaGuard = { paused = false }

function MediaGuard.setPaused(paused, snowFrame, snowState, previewState)
	MediaGuard.paused = paused == true

	if snowFrame then
		snowFrame.Visible = not MediaGuard.paused
	end
	if snowState then
		snowState.active = not MediaGuard.paused
	end
	if previewState then
		previewState.paused = MediaGuard.paused
		if not MediaGuard.paused and previewState.forceRefresh then
			previewState.forceRefresh()
		end
	end
end

KerrHubPerf.MediaGuard = MediaGuard

local Probe = {
	lastHeap = 0,
	lastGc = gcinfo(),
}

function Probe.tick(tag)
	local ok, heapKB = pcall(function()
		return Stats:GetTotalMemoryUsageMb() * 1024
	end)
	local gcNow = gcinfo()
	local gcDelta = gcNow - Probe.lastGc

	if gcDelta < -1500 or (ok and Probe.lastHeap > 0 and (heapKB - Probe.lastHeap) > 2048) then
		warn(string.format("[GC-PROBE:%s] gcDelta=%d KB | heap=%.1f MB", tostring(tag), gcDelta, (heapKB or 0) / 1024))
	end

	Probe.lastGc = gcNow
	if ok then
		Probe.lastHeap = heapKB
	end
end

KerrHubPerf.Probe = Probe

local WiredScheduler = {}

function WiredScheduler.start(statusLabel, opts)
	opts = opts or {}
	local isBoosted = opts.isBoosted == true
	local maxRange = opts.maxRange or 120
	local requireLos = (opts.requireLos ~= false)
	local fovDeg = opts.fovDeg
	local enableProbe = opts.enableProbe == true

	local combatInterval = isBoosted and 0.20 or 0.08
	local uiInterval = isBoosted and 0.50 or 0.20

	local combatAccum = 0
	local uiAccum = 0
	local lastStatusText = ""

	local currentTargetPlayer = nil
	local currentTargetRoot = nil

	local tracker = ConnTracker.new("WiredScheduler")

	tracker:connect(RunService.Heartbeat, "combatUiTick", function(dt)
		combatAccum += dt
		uiAccum += dt

		if combatAccum >= combatInterval then
			combatAccum = 0
			local player, root = TargetScanner.findClosest(maxRange, requireLos, fovDeg)
			currentTargetPlayer = player
			currentTargetRoot = root

			if opts.onTargetChanged then
				opts.onTargetChanged(player, root)
			end
			if enableProbe then
				Probe.tick("combat")
			end
		end

		if uiAccum >= uiInterval then
			uiAccum = 0
			local nextText = currentTargetPlayer and ("Target: " .. currentTargetPlayer.Name) or "Idle"
			if statusLabel and nextText ~= lastStatusText then
				lastStatusText = nextText
				statusLabel.Text = nextText
			end
		end
	end)

	local function setBoosted(enabled)
		isBoosted = enabled == true
		combatInterval = isBoosted and 0.20 or 0.08
		uiInterval = isBoosted and 0.50 or 0.20

		QualityController.apply(isBoosted and "balanced" or "restore")
		MediaGuard.setPaused(isBoosted, opts.snowFrame, opts.snowState, opts.previewState)

		if opts.onBoostChanged then
			opts.onBoostChanged(isBoosted)
		end
	end

	if isBoosted then
		setBoosted(true)
	end

	return {
		AutoCopiedDiscord = autoCopied,
		Tracker = tracker,
		SetBoosted = setBoosted,
		IsBoosted = function()
			return isBoosted
		end,
		GetTarget = function()
			return currentTargetPlayer, currentTargetRoot
		end,
		Disconnect = function()
			tracker:cleanup()
			if opts.previewState then
				opts.previewState.running = false
			end
			QualityController.apply("restore")
		end,
	}
end

KerrHubPerf.Scheduler = WiredScheduler

function KerrHubPerf.StartPreviewLoop(previewState, tracker)
	previewState.running = true
	previewState.paused = previewState.paused or false

	local thread = task.spawn(function()
		while previewState.running do
			local canRun = ExtraTrim.shouldRunPreview(
				previewState,
				previewState.isHubOpen,
				previewState.isImageTabActive
			)
			if not canRun then
				task.wait(0.5)
			else
				if previewState.drawFromUrl then
					pcall(previewState.drawFromUrl)
				end
				task.wait(2.0)
			end
		end
	end)

	if tracker then
		tracker:trackThread(thread, "previewLoop")
	end

	return thread
end

return KerrHubPerf
