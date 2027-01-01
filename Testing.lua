local VIDEO_URL = "https://raw.githubusercontent.com/KerrHub/VideoPlayer.lua/0d0d66e9191ea4cbd06a488ae1939b6d0d619a2a/kerrhub_brand.mp4"
local CACHE_FILE = "KerrHub/kerrhub_brand.mp4"
local FALLBACK_VIDEO_ID = "rbxassetid://5608297917" -- Apna approved Roblox Video Asset ID dalein

local function httpGetBytes(url)
	local ok, res = pcall(function()
		return game:HttpGet(url, true)
	end)
	if ok and type(res) == "string" and #res > 0 then
		return res
	end

	local req = (typeof(syn) == "table" and syn.request)
		or (typeof(http) == "table" and http.request)
		or request

	if type(req) == "function" then
		local okReq, resp = pcall(req, { Url = url, Method = "GET" })
		if okReq and type(resp) == "table" and type(resp.Body) == "string" and #resp.Body > 0 then
			return resp.Body
		end
	end

	return nil
end

local function ensureFolder(path)
	if typeof(makefolder) ~= "function" or typeof(isfolder) ~= "function" then
		return
	end
	local parts = path:split("/")
	local current = ""
	for i = 1, #parts - 1 do
		current = current == "" and parts[i] or (current .. "/" .. parts[i])
		if not isfolder(current) then
			pcall(makefolder, current)
		end
	end
end

local function resolveBrandVideo(videoFrame)
	if typeof(writefile) == "function" and typeof(getcustomasset) == "function" then
		local bytes = httpGetBytes(VIDEO_URL)
		if bytes then
			ensureFolder(CACHE_FILE)
			local okWrite = pcall(writefile, CACHE_FILE, bytes)
			if okWrite then
				local okAsset, assetId = pcall(getcustomasset, CACHE_FILE)
				if okAsset and type(assetId) == "string" and #assetId > 0 then
					videoFrame.Video = assetId
					return assetId
				end
			end
		end
	end

	videoFrame.Video = FALLBACK_VIDEO_ID
	return FALLBACK_VIDEO_ID
end
