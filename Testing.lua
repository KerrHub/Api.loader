-- KerrHub Complete Client Optimization + Auto Discord Clipboard Script
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local DISCORD_INVITE = "https://discord.gg/QxRKp9wNeE"

local KerrHubPerf = {}

-- 1. Clipboard helper (auto-runs on execute)
local function copyToClipboard(text)
	local fn = setclipboard or toclipboard or (syn and syn.write_clipboard) or (Clipboard and Clipboard.set)
	if type(fn) == "function" then
		local ok = pcall(fn, text)
		return ok
	end
	return false
end

local autoCopied = copyToClipboard(DISCORD_INVITE)

function KerrHubPerf.CopyDiscord(customUrl)
	return copyToClipboard(customUrl or DISCORD_INVITE)
end

-- 2. Adaptive Quality Controller (reversible)
local QualityController = {
	_snapshot = {},
	_conn = nil,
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
	mode = mode or "balanced" -- "balanced" | "restore"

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
		end)
		if QualityController._conn then
			QualityController._conn:Disconnect()
			QualityController._conn = nil
		end
		return
	end

	pcall(function()
		Lighting.GlobalShadows = true
		Lighting.ShadowSoftness = 0.25
		Lighting.FogEnd = 1000
		for _, obj in ipairs(Lighting:GetChildren()) do
			if obj:IsA("SunRaysEffect") or obj:IsA("DepthOfFieldEffect") then
				obj.Enabled = false
			end
		end
	end)

	task.spawn(function()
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

	if not QualityController._conn then
		local accum = 0
		QualityController._conn = RunService.Heartbeat:Connect(function(dt)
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

-- 3. Low-CPU Combat Target Scanner (squared distance + reused RaycastParams)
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

function TargetScanner.findClosest(maxRange, requireLos)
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
			local delta = root.Position - origin
			local distSq = delta:Dot(delta)

			if distSq < bestDistSq then
				if not requireLos or hasLineOfSight(origin, root.Position, char) then
					bestDistSq = distSq
					bestPlayer = player
					bestRoot = root
				end
			end
		end
	end

	return bestPlayer, bestRoot
end

KerrHubPerf.Scanner = TargetScanner

-- 4. MediaGuard (snowfall + 2.0s live preview pause/resume)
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

-- 5. Wired Throttled Heartbeat Scheduler
local WiredScheduler = {}

function WiredScheduler.start(statusLabel, opts)
	opts = opts or {}
	local isBoosted = opts.isBoosted == true
	local maxRange = opts.maxRange or 120
	local requireLos = (opts.requireLos ~= false)

	local combatInterval = isBoosted and 0.18 or 0.08
	local uiInterval = isBoosted and 0.50 or 0.20

	local combatAccum = 0
	local uiAccum = 0
	local lastStatusText = ""

	local currentTargetPlayer = nil
	local currentTargetRoot = nil

	local conn = RunService.Heartbeat:Connect(function(dt)
		combatAccum += dt
		uiAccum += dt

		if combatAccum >= combatInterval then
			combatAccum = 0
			local player, root = TargetScanner.findClosest(maxRange, requireLos)
			currentTargetPlayer = player
			currentTargetRoot = root

			if opts.onTargetChanged then
				opts.onTargetChanged(player, root)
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
		combatInterval = isBoosted and 0.18 or 0.08
		uiInterval = isBoosted and 0.50 or 0.20

		QualityController.apply(isBoosted and "balanced" or "restore")
		MediaGuard.setPaused(isBoosted, opts.snowFrame, opts.snowState, opts.previewState)

		if opts.onBoostChanged then
			opts.onBoostChanged(isBoosted)
		end
	end

	-- Apply initial boost state if requested
	if isBoosted then
		setBoosted(true)
	end

	return {
		AutoCopiedDiscord = autoCopied,
		SetBoosted = setBoosted,
		IsBoosted = function()
			return isBoosted
		end,
		GetTarget = function()
			return currentTargetPlayer, currentTargetRoot
		end,
		Disconnect = function()
			if conn then
				conn:Disconnect()
				conn = nil
			end
			if opts.previewState then
				opts.previewState.running = false
			end
			QualityController.apply("restore")
		end,
	}
end

KerrHubPerf.Scheduler = WiredScheduler

-- Optional 2.0s Preview Loop Helper
function KerrHubPerf.StartPreviewLoop(previewState)
	previewState.running = true
	previewState.paused = previewState.paused or false

	task.spawn(function()
		while previewState.running do
			if previewState.paused then
				task.wait(0.5)
			else
				if previewState.drawFromUrl then
					pcall(previewState.drawFromUrl)
				end
				task.wait(2.0)
			end
		end
	end)
end

-- Example usage (uncomment & hook your UI elements):
--[[
local previewState = {
	running = true,
	paused = false,
	drawFromUrl = function()
		-- draw_from_url()
	end,
	forceRefresh = function()
		-- optional manual refresh
	end,
}
KerrHubPerf.StartPreviewLoop(previewState)

local controller = KerrHubPerf.Scheduler.start(statusLabel, {
	isBoosted = false,
	maxRange = 140,
	requireLos = true,
	snowFrame = snowFrame,
	snowState = snowState,
	previewState = previewState,
})

-- Top-right Discord button:
-- dcButton.MouseButton1Click:Connect(function() KerrHubPerf.CopyDiscord() end)
]]

return KerrHubPerf
