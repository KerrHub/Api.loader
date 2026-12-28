local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local LibraryUrl = "https://raw.githubusercontent.com/KerrHub/Kerrhub_Library.lua/refs/heads/main/KERRHUB_Library.lua"

local ok, sourceOrErr = pcall(function()
	return game:HttpGet(LibraryUrl)
end)

if not ok or type(sourceOrErr) ~= "string" then
	warn("[KerrHub] Library fetch failed:", sourceOrErr)
	return
end

local chunk, compileErr = loadstring(sourceOrErr)
if not chunk then
	warn("[KerrHub] loadstring failed:", compileErr)
	return
end

local UI = chunk()

-- Agar library table ya function return kare to inspect karne ke liye
local function inspectAPI(lib)
	if type(lib) == "table" then
		for k, v in pairs(lib) do
			print("[KerrHub API]", k, type(v))
		end
	end
end
inspectAPI(UI)

-- Apna HD Graphics module (agar GitHub ya local me hai)
local HDGraphics = {}
do
	local Lighting = game:GetService("Lighting")
	local saved = false
	local backup = {}

	function HDGraphics:SetEnabled(state)
		if state then
			if not saved then
				backup = {
					Brightness = Lighting.Brightness,
					ExposureCompensation = Lighting.ExposureCompensation,
					GlobalShadows = Lighting.GlobalShadows,
				}
				saved = true
			end
			Lighting.GlobalShadows = true
			Lighting.Brightness = 2.4
			Lighting.ExposureCompensation = 0.12
		elseif saved then
			Lighting.GlobalShadows = backup.GlobalShadows
			Lighting.Brightness = backup.Brightness
			Lighting.ExposureCompensation = backup.ExposureCompensation
		end
	end
end

-- Safe wrapper: library ke method names alag ho sakte hain, isliye fallback guards rakhe hain
local function tryCall(obj, names, ...)
	if type(obj) ~= "table" then return nil end
	for _, name in ipairs(names) do
		local fn = obj[name]
		if type(fn) == "function" then
			local callOk, res = pcall(fn, obj, ...)
			if callOk then return res end
		end
	end
	return nil
end

local window = tryCall(UI, { "CreateWindow", "Window", "Init", "New" }, {
	Title = "KerrHub",
	SubTitle = "Visuals & Graphics",
})

local visualsTab = tryCall(window or UI, { "CreateTab", "AddTab", "Tab" }, "Visuals")

tryCall(visualsTab or window or UI, { "CreateToggle", "AddToggle", "Toggle" }, {
	Name = "HD Graphics",
	Default = false,
	Callback = function(state)
		HDGraphics:SetEnabled(state)
	end,
})

tryCall(visualsTab or window or UI, { "CreateButton", "AddButton", "Button" }, {
	Name = "Copy Discord Invite",
	Callback = function()
		if setclipboard then
			setclipboard("https://discord.gg/QxRKp9wNeE")
		end
	end,
})
