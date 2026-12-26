-- KerrHub Fallback Loader (1st: LuaProtect | 2nd: KerrHub API Loader)
if getgenv and getgenv().KerrHubLoaderRunning then
    return
end
if getgenv then
    getgenv().KerrHubLoaderRunning = true
end

local Targets = {
    {
        Name = "LuaProtect",
        Url = "https://cdn.luaprotect.dev/u/26a2f6/WSOVyqf6RDtU4TvO"
    },
    {
        Name = "KerrHub API Loader",
        Url = "https://raw.githubusercontent.com/KerrHub/Api.loader/refs/heads/main/Api.lua"
    }
}

local function FetchSource(url)
    local ok, body = pcall(game.HttpGet, game, url)
    if ok and type(body) == "string" and body ~= "" then
        return true, body
    end

    local req = (syn and syn.request) or (http and http.request) or request
    if type(req) == "function" then
        local rOk, res = pcall(req, { Url = url, Method = "GET" })
        if rOk and type(res) == "table" and type(res.Body) == "string" and res.Body ~= "" then
            if not res.StatusCode or (res.StatusCode >= 200 and res.StatusCode < 300) then
                return true, res.Body
            end
            return false, "HTTP status " .. tostring(res.StatusCode)
        end
    end

    return false, "HttpGet failed"
end

local function ExecuteTarget(target)
    local fetched, sourceOrErr = FetchSource(target.Url)
    if not fetched then
        return false, sourceOrErr
    end

    if sourceOrErr:match("^%s*<") then
        return false, "HTML/error page returned"
    end

    local chunk, compileErr = loadstring(sourceOrErr)
    if not chunk then
        return false, "Compile error: " .. tostring(compileErr)
    end

    local ran, runErr = pcall(chunk)
    if not ran then
        return false, "Runtime error: " .. tostring(runErr)
    end

    return true
end

local loaded = false

for index, target in ipairs(Targets) do
    local ok, err = ExecuteTarget(target)
    if ok then
        print(string.format("[KerrHub] Loaded %s (#%d)", target.Name, index))
        loaded = true
        break
    else
        warn(string.format("[KerrHub] %s failed: %s", target.Name, tostring(err)))
    end
end

if not loaded then
    if getgenv then
        getgenv().KerrHubLoaderRunning = false
    end
    warn("[KerrHub] Both LuaProtect and KerrHub API Loader failed.")
end
