local CFG = {
ESP = { Enabled = true, Box = true, Name = true, Health = true, Distance = true, TeamCheck = false,
MaxDist = 3000, TextSize = 13, Color = Color3.fromRGB(0, 255, 140), EnemyColor = Color3.fromRGB(255, 70, 90) },
AIM = { Enabled = true, Always = false, FOV = 120, FOVCircle = true, Smooth = 3,
HoldKey = Enum.UserInputType.MouseButton2, TargetPart = "Head",
WallCheck = false, MaxDist = 2000 },
TRIGGER = { Enabled = false, Radius = 18, Delay = 60, HoldKey = false, Key = Enum.KeyCode.X },
MENU_KEY = Enum.KeyCode.RightShift,
}
local function showError(e)
print("[GRID ERROR] " .. tostring(e))
pcall(function()
local sg = Instance.new("ScreenGui")
sg.Name = "GRID_Error"
sg.ResetOnSpawn = false
sg.DisplayOrder = 1000
sg.Parent = (gethui and gethui()) or game:GetService("CoreGui")
local lbl = Instance.new("TextLabel")
lbl.Size = UDim2.new(0, 620, 0, 160)
lbl.Position = UDim2.new(0, 20, 0, 80)
lbl.BackgroundColor3 = Color3.new(0, 0, 0)
lbl.BackgroundTransparency = 0.15
lbl.TextColor3 = Color3.fromRGB(255, 90, 90)
lbl.TextWrapped = true
lbl.TextSize = 14
lbl.Font = Enum.Font.Code
lbl.TextXAlignment = Enum.TextXAlignment.Left
lbl.Text = "[GRID] script error:\n" .. tostring(e)
lbl.Parent = sg
end)
end
local function main()
local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace  = game:GetService("Workspace")
local UIS        = game:GetService("UserInputService")
local Tween      = game:GetService("TweenService")
local Camera     = Workspace.CurrentCamera
local LP         = Players.LocalPlayer
while not LP do task.wait(0.1); LP = Players.LocalPlayer end
local aimHeld, triggerHeld = false, false
local espGuiCache = {}
local gui, espLayer, win, statusLbl
local IS_TOUCH = UIS.TouchEnabled and not UIS.MouseEnabled
local HAS_MOUSEREL = (type(mousemoverel) == "function")
local diag = { players = 0, rigs = 0, chars = 0, screen = 0, drawn = 0, target = "none", trig = "none", err = "" }
local targets, targetSet = {}, {}
local capturing = nil
local function bindLabel(b)
if not b then return "None" end
local n = tostring(b):match("[^%.]+$") or tostring(b)
if n == "MouseButton1" then return "Left Mouse" end
if n == "MouseButton2" then return "Right Mouse" end
if n == "MouseButton3" then return "Middle Mouse" end
return n
end
local function inputMatches(inp, bind)
if not bind then return false end
return inp.KeyCode == bind or inp.UserInputType == bind
end
local DRAWING_OK = false
if Drawing then
DRAWING_OK = pcall(function()
local c = Drawing.new("Circle")
c.Visible = false
if c.Remove then c:Remove() end
end)
end
local FILTER
pcall(function() FILTER = Enum.RaycastFilterType.Exclude end)
if not FILTER then FILTER = Enum.RaycastFilterType.Blacklist end
print("[GRID] 1/4 core | circle=" .. tostring(DRAWING_OK) .. " | mouserel=" .. tostring(HAS_MOUSEREL))
local function aimCenter()
if IS_TOUCH then return Camera.ViewportSize * 0.5 end
return UIS:GetMouseLocation()
end
local function inst(class, props)
local o = Instance.new(class)
for k, v in pairs(props) do
if k ~= "Parent" then o[k] = v end
end
o.Parent = props.Parent
return o
end
local function corner(o, r)
return inst("UICorner", { Parent = o, CornerRadius = UDim.new(0, r) })
end
local function strokeOf(o, col, th, tr, mode)
return inst("UIStroke", { Parent = o, Color = col, Thickness = th or 1, Transparency = tr or 0,
ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border })
end
local function gradOf(o, c1, c2, rot)
return inst("UIGradient", { Parent = o, Color = ColorSequence.new(c1, c2), Rotation = rot or 0 })
end
local function tweenTo(o, t, props)
local tw = Tween:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
tw:Play()
return tw
end
local T = {
bg    = Color3.fromRGB(10, 9, 15),
hdr   = Color3.fromRGB(17, 15, 26),
card  = Color3.fromRGB(20, 17, 31),
card2 = Color3.fromRGB(28, 23, 44),
field = Color3.fromRGB(23, 20, 36),
trk   = Color3.fromRGB(42, 36, 62),
line  = Color3.fromRGB(46, 38, 70),
acc   = Color3.fromRGB(150, 92, 255),
acc2  = Color3.fromRGB(198, 152, 255),
accD  = Color3.fromRGB(88, 46, 170),
glow  = Color3.fromRGB(110, 55, 220),
txt   = Color3.fromRGB(236, 232, 248),
mut   = Color3.fromRGB(150, 140, 178),
dim   = Color3.fromRGB(94, 86, 120),
ok    = Color3.fromRGB(74, 235, 170),
bad   = Color3.fromRGB(255, 96, 122),
}
local function ensureEspGui(plr)
local d = espGuiCache[plr]
if not d then
local box = inst("Frame", { Parent = espLayer, BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 2 })
local stroke = inst("UIStroke", { Parent = box, Color = CFG.ESP.Color, Thickness = 1.5, Transparency = 0 })
local name = inst("TextLabel", { Parent = espLayer, BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = CFG.ESP.TextSize, TextStrokeTransparency = 0, TextStrokeColor3 = Color3.new(0, 0, 0), TextColor3 = CFG.ESP.Color, AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(160, 16), Visible = false, ZIndex = 3, Text = "" })
local dist = inst("TextLabel", { Parent = espLayer, BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = CFG.ESP.TextSize, TextStrokeTransparency = 0, TextStrokeColor3 = Color3.new(0, 0, 0), TextColor3 = CFG.ESP.Color, AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(140, 14), Visible = false, ZIndex = 3, Text = "" })
local hpBg = inst("Frame", { Parent = espLayer, BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0, Visible = false, ZIndex = 2 })
local hpFill = inst("Frame", { Parent = hpBg, BackgroundColor3 = Color3.fromRGB(0, 255, 120), BorderSizePixel = 0, Size = UDim2.new(1, 0, 1, 0), Position = UDim2.new(0, 0, 0, 0), ZIndex = 3 })
d = { box = box, stroke = stroke, name = name, dist = dist, hpBg = hpBg, hpFill = hpFill }
espGuiCache[plr] = d
end
return d
end
local function refreshTargets()
targets = {}
targetSet = {}
local seen = {}
local cam = Camera
for _, plr in ipairs(Players:GetPlayers()) do
if plr ~= LP then
local char = plr.Character
if char and char:IsDescendantOf(Workspace) then
local hum = char:FindFirstChildOfClass("Humanoid")
if hum then
seen[char] = true
targets[#targets + 1] = { model = char, hum = hum, name = plr.DisplayName, player = plr }
targetSet[char] = true
end
end
end
end
local ok, desc = pcall(function() return Workspace:GetDescendants() end)
if ok and desc then
for _, d in ipairs(desc) do
if d:IsA("Humanoid") then
local model = d.Parent
if model and model:IsA("Model") and not seen[model] and model ~= LP.Character
and not (cam and model:IsDescendantOf(cam))
and (model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Head") or model:FindFirstChildWhichIsA("BasePart")) then
seen[model] = true
local nm = d.DisplayName
if not nm or nm == "" then nm = model.Name end
targets[#targets + 1] = { model = model, hum = d, name = nm .. " (bot)", player = nil }
targetSet[model] = true
end
end
end
end
for key, dd in pairs(espGuiCache) do
if not targetSet[key] then
for _, obj in pairs(dd) do pcall(function() obj:Destroy() end) end
espGuiCache[key] = nil
end
end
end
local function drawESP()
if not Camera then return 0 end
diag.players = #Players:GetPlayers()
diag.rigs = #targets
diag.chars = 0; diag.screen = 0; diag.drawn = 0; diag.err = ""
local count = 0
for _, t in ipairs(targets) do
local char = t.model
if char then
local d = ensureEspGui(char)
local show = false
local hum = t.hum
local hrp = char:FindFirstChild("HumanoidRootPart")
local plr = t.player
local blocked = plr ~= nil and CFG.ESP.TeamCheck and LP.Team ~= nil and plr.Team ~= nil and plr.Team == LP.Team
if CFG.ESP.Enabled and hum and hum.Parent and hum.Health > 0 and not blocked then
diag.chars = diag.chars + 1
local rootPos = hrp and hrp.Position or char:GetPivot().Position
local dist = (rootPos - Camera.CFrame.Position).Magnitude
if dist <= CFG.ESP.MaxDist then
local cf, size = char:GetBoundingBox()
local half = size * 0.5
local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
local any = false
for _, sx in ipairs({ -1, 1 }) do
for _, sy in ipairs({ -1, 1 }) do
for _, sz in ipairs({ -1, 1 }) do
local sp, onScreen = Camera:WorldToViewportPoint(cf * Vector3.new(sx * half.X, sy * half.Y, sz * half.Z))
if onScreen then
any = true
minX = math.min(minX, sp.X); minY = math.min(minY, sp.Y)
maxX = math.max(maxX, sp.X); maxY = math.max(maxY, sp.Y)
end
end
end
end
local w, h = maxX - minX, maxY - minY
if any and w > 0 and h > 0 and w < 1500 and h < 1500 then
diag.screen = diag.screen + 1
show = true
count = count + 1
local col = ((plr == nil) or (LP.Team and plr.Team and plr.Team ~= LP.Team)) and CFG.ESP.EnemyColor or CFG.ESP.Color
local cx = (minX + maxX) * 0.5
d.box.Visible = CFG.ESP.Box
if CFG.ESP.Box then
d.box.Position = UDim2.fromOffset(minX, minY)
d.box.Size = UDim2.fromOffset(w, h)
d.stroke.Color = col
end
d.name.Visible = CFG.ESP.Name
if CFG.ESP.Name then
d.name.Text = t.name
d.name.TextColor3 = col
d.name.TextSize = CFG.ESP.TextSize
d.name.Size = UDim2.fromOffset(math.max(w + 48, 120), 16)
d.name.Position = UDim2.fromOffset(cx, minY - 2)
end
d.dist.Visible = CFG.ESP.Distance
if CFG.ESP.Distance then
d.dist.Text = string.format("%d studs", math.floor(dist))
d.dist.TextColor3 = col
d.dist.TextSize = CFG.ESP.TextSize
d.dist.Position = UDim2.fromOffset(cx, maxY + 2)
end
d.hpBg.Visible = CFG.ESP.Health
if CFG.ESP.Health then
local maxHp = hum.MaxHealth > 0 and hum.MaxHealth or 100
local ratio = math.clamp(hum.Health / maxHp, 0, 1)
d.hpBg.Position = UDim2.fromOffset(minX - 7, minY)
d.hpBg.Size = UDim2.fromOffset(3, h)
d.hpFill.Position = UDim2.new(0, 0, 1 - ratio, 0)
d.hpFill.Size = UDim2.new(1, 0, ratio, 0)
d.hpFill.BackgroundColor3 = Color3.fromRGB(math.floor(255 * (1 - ratio)), math.floor(255 * ratio), 70)
end
end
end
end
if not show then
d.box.Visible = false; d.name.Visible = false; d.dist.Visible = false; d.hpBg.Visible = false
end
end
end
diag.drawn = count
return count
end
local function refreshStyle()
for _, d in pairs(espGuiCache) do
d.name.TextSize = CFG.ESP.TextSize
d.dist.TextSize = CFG.ESP.TextSize
end
end
local function isVisible(char, part)
if not Camera then return false end
local params = RaycastParams.new()
params.FilterType = FILTER
local ignore = {}
if char then ignore[#ignore + 1] = char end
if LP.Character then ignore[#ignore + 1] = LP.Character end
params.FilterDescendantsInstances = ignore
local origin = Camera.CFrame.Position
local res = Workspace:Raycast(origin, part.Position - origin, params)
return res == nil or res.Instance:IsDescendantOf(char) or res.Instance:IsDescendantOf(part)
end
local function getAimTarget(radius)
if not Camera then return nil end
local center = aimCenter()
local best, bestDist = nil, radius or CFG.AIM.FOV
for _, t in ipairs(targets) do
local char, hum = t.model, t.hum
local plr = t.player
local blocked = plr ~= nil and CFG.ESP.TeamCheck and LP.Team ~= nil and plr.Team ~= nil and plr.Team == LP.Team
if char and hum and hum.Parent and hum.Health > 0 and not blocked then
local hrp = char:FindFirstChild("HumanoidRootPart")
if hrp then
local dist = (hrp.Position - Camera.CFrame.Position).Magnitude
if dist <= CFG.AIM.MaxDist then
local part = char:FindFirstChild(CFG.AIM.TargetPart) or char:FindFirstChild("Head") or hrp
local sp, onScreen = Camera:WorldToViewportPoint(part.Position)
if onScreen then
local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
if d < bestDist then
if not CFG.AIM.WallCheck or isVisible(char, part) then
bestDist = d
best = part
end
end
end
end
end
end
end
return best
end
local function aimActive()
return CFG.AIM.Enabled and (aimHeld or CFG.AIM.Always)
end
local aimState = { part = nil, ex = 0, ey = 0, mx = 0, my = 0, gain = 2.0 }
local function stepAim()
if not Camera then return end
local ok, part = pcall(getAimTarget, CFG.AIM.FOV)
if not ok then
diag.err = tostring(part)
diag.target = "err"
return
end
diag.target = part and part.Name or "none"
if not part then
aimState.part = nil
return
end
local sp, onScreen = Camera:WorldToViewportPoint(part.Position)
if not onScreen then
aimState.part = nil
return
end
local center = aimCenter()
local ex, ey = sp.X - center.X, sp.Y - center.Y
local smooth = math.max(CFG.AIM.Smooth, 1)
if HAS_MOUSEREL then
if aimState.part == part then
local mx, my = aimState.mx, aimState.my
local len2 = mx * mx + my * my
if len2 > 0.25 then
local g = ((aimState.ex - ex) * mx + (aimState.ey - ey) * my) / len2
if g > 0.05 and g < 60 then
aimState.gain = aimState.gain * 0.7 + g * 0.3
end
end
end
if math.abs(ex) < 0.5 and math.abs(ey) < 0.5 then
aimState.part = part; aimState.ex = ex; aimState.ey = ey; aimState.mx = 0; aimState.my = 0
return
end
local g = math.max(aimState.gain, 0.1)
local mx = ex / (g * smooth)
local my = ey / (g * smooth)
local mag = math.sqrt(mx * mx + my * my)
if mag > 220 then
mx = mx / mag * 220
my = my / mag * 220
end
mousemoverel(mx, my)
aimState.part = part; aimState.ex = ex; aimState.ey = ey; aimState.mx = mx; aimState.my = my
else
local camPos = Camera.CFrame.Position
if (part.Position - camPos).Magnitude < 1 then return end
local look = CFrame.lookAt(camPos, part.Position)
if smooth > 1 then
Camera.CFrame = Camera.CFrame:Lerp(look, 1 / smooth)
else
Camera.CFrame = look
end
end
end
local TRIGGER_PARTS = { "Head", "UpperTorso", "Torso", "HumanoidRootPart", "Chest", "Spine", "Neck" }
local function getTriggerTarget(radius)
if not Camera then return nil end
local center = aimCenter()
local best, bestD = nil, radius
for _, t in ipairs(targets) do
local char, hum = t.model, t.hum
local plr = t.player
local blocked = plr ~= nil and CFG.ESP.TeamCheck and LP.Team ~= nil and plr.Team ~= nil and plr.Team == LP.Team
if char and hum and hum.Parent and hum.Health > 0 and not blocked then
for _, nm in ipairs(TRIGGER_PARTS) do
local part = char:FindFirstChild(nm)
if part and part:IsA("BasePart") then
local sp, onScreen = Camera:WorldToViewportPoint(part.Position)
if onScreen then
local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
if d < bestD then
if not CFG.AIM.WallCheck or isVisible(char, part) then
bestD = d
best = part
end
end
end
end
end
end
end
return best
end
local VIM = nil
pcall(function() VIM = game:GetService("VirtualInputManager") end)
local function mouseFire()
if type(mouse1click) == "function" then
if pcall(mouse1click) then return true end
end
if type(mouse1down) == "function" and type(mouse1up) == "function" then
local ok = pcall(function() mouse1down(); mouse1up() end)
if ok then return true end
end
if VIM then
local c = aimCenter()
local ok = pcall(function()
VIM:SendMouseButtonEvent(c.X, c.Y, 0, true, game, 0)
task.wait(0.03)
VIM:SendMouseButtonEvent(c.X, c.Y, 0, false, game, 0)
end)
if ok then return true end
end
return false
end
local lastClick = 0
local function stepTrigger()
if not Camera then return end
local now = os.clock()
local interval = math.max(CFG.TRIGGER.Delay / 1000, 0.06)
if now - lastClick < interval then return end
local part = getTriggerTarget(CFG.TRIGGER.Radius)
diag.trig = part and part.Name or "none"
if part then
lastClick = now
mouseFire()
end
end
local KEY_CODE = "XX-55-XX-55"
local KEY_LINK = "https://lootdest.org/s?YL3miaBi"
local KEY_FILE = "GRID_onetap.key"
local function normKey(s)
return (tostring(s or ""):upper():gsub("[^%w]", ""))
end
local KEY_OK = normKey(KEY_CODE)
local function readSavedKey()
local ok, v = pcall(function()
if type(isfile) == "function" and type(readfile) == "function" and isfile(KEY_FILE) then
return readfile(KEY_FILE)
end
end)
if ok and v then return normKey(v) end
return nil
end
local function saveKey(k)
pcall(function()
if type(writefile) == "function" then writefile(KEY_FILE, k) end
end)
end
local function keyGate()
if readSavedKey() == KEY_OK then
print("[GRID] key ok (saved)")
return true
end
local kparent
local okH, hui = pcall(function() return gethui and gethui() end)
if okH and hui then kparent = hui end
if not kparent then
local okc, cg = pcall(function() return game:GetService("CoreGui") end)
if okc and cg then
local okTest = pcall(function()
local f = Instance.new("Folder"); f.Parent = cg; f:Destroy()
end)
if okTest then kparent = cg end
end
end
if not kparent then kparent = LP:WaitForChild("PlayerGui") end
local kg = inst("ScreenGui", { Parent = kparent, Name = "GRID_KeyGate", ResetOnSpawn = false,
ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 1001, IgnoreGuiInset = true })
local dim = inst("Frame", { Parent = kg, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 4, 12),
BackgroundTransparency = 0.25, BorderSizePixel = 0, Active = true })
local glowF = inst("Frame", { Parent = dim, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
Size = UDim2.fromOffset(430, 392), BackgroundColor3 = T.glow, BackgroundTransparency = 0.88, BorderSizePixel = 0 })
corner(glowF, 28)
local w = inst("Frame", { Parent = dim, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
Size = UDim2.fromOffset(392, 336), BackgroundColor3 = T.bg, BorderSizePixel = 0, ZIndex = 2 })
corner(w, 16)
strokeOf(w, T.line, 1)
local kbar = inst("Frame", { Parent = w, Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = T.hdr, BorderSizePixel = 0, ZIndex = 3 })
corner(kbar, 16)
gradOf(kbar, Color3.fromRGB(34, 18, 62), Color3.fromRGB(13, 11, 22), 25)
local kline = inst("Frame", { Parent = w, Position = UDim2.fromOffset(0, 61), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = T.acc, BorderSizePixel = 0, ZIndex = 4 })
gradOf(kline, T.acc, T.bg, 0)
local kdot = inst("Frame", { Parent = kbar, Position = UDim2.fromOffset(22, 14), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = T.acc2, BorderSizePixel = 0, ZIndex = 5 })
corner(kdot, 5)
inst("TextLabel", { Parent = kbar, Position = UDim2.fromOffset(40, 6), Size = UDim2.new(1, -60, 0, 30), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextSize = 19, TextColor3 = T.txt, Text = "GRID // ONE TAP", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 })
inst("TextLabel", { Parent = kbar, Position = UDim2.fromOffset(41, 34), Size = UDim2.new(1, -60, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = T.acc2, Text = "KEY SYSTEM  ·  ONE TAP", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 })
inst("TextLabel", { Parent = w, Position = UDim2.fromOffset(24, 76), Size = UDim2.new(1, -48, 0, 14), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = T.mut, Text = "GET YOUR KEY HERE", TextXAlignment = Enum.TextXAlignment.Left })
local link = inst("TextBox", { Parent = w, Position = UDim2.fromOffset(24, 94), Size = UDim2.new(1, -48, 0, 28), BackgroundColor3 = T.field, BorderSizePixel = 0, Font = Enum.Font.Code, TextSize = 12, TextColor3 = T.acc2, Text = KEY_LINK, TextEditable = false, ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Left })
corner(link, 8)
strokeOf(link, T.line, 1)
local copyBtn = inst("TextButton", { Parent = w, Position = UDim2.fromOffset(24, 128), Size = UDim2.fromOffset(112, 26), BackgroundColor3 = T.card2, BorderSizePixel = 0, AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = T.txt, Text = "COPY LINK" })
corner(copyBtn, 8)
strokeOf(copyBtn, T.accD, 1)
copyBtn.MouseEnter:Connect(function() tweenTo(copyBtn, 0.12, { BackgroundColor3 = T.trk }) end)
copyBtn.MouseLeave:Connect(function() tweenTo(copyBtn, 0.12, { BackgroundColor3 = T.card2 }) end)
inst("TextLabel", { Parent = w, Position = UDim2.fromOffset(144, 128), Size = UDim2.new(1, -168, 0, 26), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = T.dim, Text = "open it, finish the steps, grab the key", TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true })
local box = inst("TextBox", { Parent = w, Position = UDim2.fromOffset(24, 164), Size = UDim2.new(1, -48, 0, 36), BackgroundColor3 = T.field, BorderSizePixel = 0, Font = Enum.Font.Code, TextSize = 16, TextColor3 = T.txt, PlaceholderText = "paste your key here", PlaceholderColor3 = T.dim, Text = "", ClearTextOnFocus = false, TextXAlignment = Enum.TextXAlignment.Center })
corner(box, 10)
local boxStroke = strokeOf(box, T.line, 1)
box.Focused:Connect(function() tweenTo(boxStroke, 0.12, { Color = T.acc }) end)
box.FocusLost:Connect(function() tweenTo(boxStroke, 0.12, { Color = T.line }) end)
local status = inst("TextLabel", { Parent = w, Position = UDim2.fromOffset(24, 204), Size = UDim2.new(1, -48, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = T.mut, Text = "Enter your key and press UNLOCK", TextXAlignment = Enum.TextXAlignment.Center })
local unlock = inst("TextButton", { Parent = w, Position = UDim2.fromOffset(24, 230), Size = UDim2.new(1, -48, 0, 38), BackgroundColor3 = T.acc, BorderSizePixel = 0, AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = Color3.fromRGB(12, 8, 20), Text = "UNLOCK" })
corner(unlock, 10)
strokeOf(unlock, T.acc2, 1, 0.55)
unlock.MouseEnter:Connect(function() tweenTo(unlock, 0.12, { BackgroundColor3 = T.acc2 }) end)
unlock.MouseLeave:Connect(function() tweenTo(unlock, 0.12, { BackgroundColor3 = T.acc }) end)
inst("TextLabel", { Parent = w, Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = T.dim, Text = "v10 / GRID / menu key: RSHIFT", TextXAlignment = Enum.TextXAlignment.Center })
local authed = false
local function try(input)
if normKey(input) == KEY_OK then
authed = true
saveKey(KEY_OK)
pcall(function() kg:Destroy() end)
else
status.TextColor3 = T.bad
status.Text = "Invalid key — get a key from the link and try again"
end
end
unlock.MouseButton1Click:Connect(function() try(box.Text) end)
box.FocusLost:Connect(function(enter) if enter then try(box.Text) end end)
copyBtn.MouseButton1Click:Connect(function()
local ok = pcall(function() setclipboard(KEY_LINK) end)
status.TextColor3 = T.ok
status.Text = ok and "Link copied — paste it in your browser" or "Copy the link from the box above"
end)
print("[GRID] KEY REQUIRED -> " .. KEY_LINK)
while not authed do task.wait(0.1) end
print("[GRID] key ok")
return true
end
keyGate()
local parent
local okH, hui = pcall(function() return gethui and gethui() end)
if okH and hui then parent = hui end
if not parent then
local okc, cg = pcall(function() return game:GetService("CoreGui") end)
if okc and cg then
local okTest = pcall(function()
local f = Instance.new("Folder")
f.Parent = cg
f:Destroy()
end)
if okTest then parent = cg end
end
end
if not parent then parent = LP:WaitForChild("PlayerGui") end
local old = parent:FindFirstChild("GRID_OneTap")
if old then old:Destroy() end
gui = inst("ScreenGui", { Parent = parent, Name = "GRID_OneTap", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999 })
espLayer = inst("Frame", { Parent = gui, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = false, Active = false, ZIndex = 1 })
local reopen = inst("TextButton", { Parent = gui, Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(78, 30), BackgroundColor3 = T.acc, BorderSizePixel = 0, AutoButtonColor = false, Font = Enum.Font.GothamBlack, TextSize = 12, TextColor3 = Color3.fromRGB(12, 8, 20), Text = "GRID", ZIndex = 40 })
corner(reopen, 15)
strokeOf(reopen, T.acc2, 1, 0.45)
reopen.MouseEnter:Connect(function() tweenTo(reopen, 0.12, { BackgroundColor3 = T.acc2 }) end)
reopen.MouseLeave:Connect(function() tweenTo(reopen, 0.12, { BackgroundColor3 = T.acc }) end)
local winGlow = inst("Frame", { Parent = gui, Position = UDim2.new(0.5, -190, 0.5, -260), Size = UDim2.fromOffset(380, 520), BackgroundColor3 = T.glow, BackgroundTransparency = 0.93, BorderSizePixel = 0, ZIndex = 19 })
corner(winGlow, 24)
win = inst("Frame", { Parent = gui, Position = UDim2.new(0.5, -180, 0.5, -250), Size = UDim2.fromOffset(360, 500), BackgroundColor3 = T.bg, BorderSizePixel = 0, ZIndex = 20 })
corner(win, 14)
strokeOf(win, T.line, 1)
local bar = inst("Frame", { Parent = win, Size = UDim2.new(1, 0, 0, 62), BackgroundColor3 = T.hdr, BorderSizePixel = 0, ZIndex = 21 })
corner(bar, 14)
gradOf(bar, Color3.fromRGB(40, 22, 74), Color3.fromRGB(15, 13, 24), 20)
local barLine = inst("Frame", { Parent = bar, Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = T.acc, BorderSizePixel = 0, ZIndex = 22 })
gradOf(barLine, T.acc, T.bg, 0)
local logo = inst("Frame", { Parent = bar, Position = UDim2.fromOffset(14, 16), Size = UDim2.fromOffset(30, 30), BackgroundColor3 = T.acc, BorderSizePixel = 0, ZIndex = 22 })
corner(logo, 9)
gradOf(logo, T.acc2, T.accD, 45)
inst("TextLabel", { Parent = logo, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextSize = 17, TextColor3 = Color3.fromRGB(12, 8, 20), Text = "G", ZIndex = 23 })
inst("TextLabel", { Parent = bar, Position = UDim2.fromOffset(54, 9), Size = UDim2.new(1, -100, 0, 24), BackgroundTransparency = 1, Font = Enum.Font.GothamBlack, TextSize = 17, TextColor3 = T.txt, Text = "GRID", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 })
inst("TextLabel", { Parent = bar, Position = UDim2.fromOffset(54, 33), Size = UDim2.new(1, -100, 0, 14), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = T.acc2, Text = "ONE TAP  ·  v10", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 })
local minBtn = inst("TextButton", { Parent = bar, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(28, 28), BackgroundColor3 = T.card, BorderSizePixel = 0, AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 18, TextColor3 = T.mut, Text = "-", ZIndex = 22 })
corner(minBtn, 8)
minBtn.MouseEnter:Connect(function() tweenTo(minBtn, 0.12, { BackgroundColor3 = T.card2, TextColor3 = T.acc2 }) end)
minBtn.MouseLeave:Connect(function() tweenTo(minBtn, 0.12, { BackgroundColor3 = T.card, TextColor3 = T.mut }) end)
local tabBar = inst("Frame", { Parent = win, Position = UDim2.fromOffset(12, 74), Size = UDim2.new(1, -24, 0, 34), BackgroundColor3 = T.field, BorderSizePixel = 0, ZIndex = 21 })
corner(tabBar, 10)
strokeOf(tabBar, T.line, 1)
inst("UIPadding", { Parent = tabBar, PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) })
inst("UIListLayout", { Parent = tabBar, FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center })
local holder = inst("Frame", { Parent = win, Position = UDim2.fromOffset(14, 118), Size = UDim2.new(1, -28, 1, -184), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 21 })
local statusCard = inst("Frame", { Parent = win, Position = UDim2.new(0, 12, 1, -62), Size = UDim2.new(1, -24, 0, 30), BackgroundColor3 = T.hdr, BorderSizePixel = 0, ZIndex = 21 })
corner(statusCard, 8)
strokeOf(statusCard, T.line, 1)
local sdot = inst("Frame", { Parent = statusCard, Position = UDim2.fromOffset(10, 11), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = T.acc, BorderSizePixel = 0, ZIndex = 22 })
corner(sdot, 4)
statusLbl = inst("TextLabel", { Parent = statusCard, Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -30, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Code, TextSize = 10, TextColor3 = T.acc2, Text = "diag booting...", TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 })
inst("TextLabel", { Parent = win, Position = UDim2.new(0, 0, 1, -28), Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 10, TextColor3 = T.dim, Text = "v10 / GRID / RSHIFT or GRID button = menu", ZIndex = 21 })
local names, frames, btns = { "AIM", "ESP", "TRIGGER" }, {}, {}
local curTab = 1
local function selectTab(i)
curTab = i
for n = 1, #names do
local on = n == i
btns[n].BackgroundTransparency = on and 0 or 1
btns[n].BackgroundColor3 = on and T.acc or T.card2
btns[n].TextColor3 = on and Color3.fromRGB(12, 8, 20) or T.mut
frames[n].Visible = on
end
end
for i, nm in ipairs(names) do
local b = inst("TextButton", { Parent = tabBar, Size = UDim2.new(0.3333, -3, 1, 0), BackgroundTransparency = 1, BackgroundColor3 = T.card2, BorderSizePixel = 0, AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = T.mut, Text = nm, LayoutOrder = i })
corner(b, 7)
b.MouseEnter:Connect(function()
if curTab ~= i then b.BackgroundTransparency = 0; b.TextColor3 = T.acc2 end
end)
b.MouseLeave:Connect(function()
if curTab ~= i then b.BackgroundTransparency = 1; b.TextColor3 = T.mut end
end)
b.MouseButton1Click:Connect(function() selectTab(i) end)
btns[i] = b
local f = inst("Frame", { Parent = holder, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 21 })
inst("UIListLayout", { Parent = f, Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder })
frames[i] = f
end
selectTab(1)
local counters = setmetatable({}, { __mode = "k" })
local function nextOrder(p)
local n = (counters[p] or 0) + 1
counters[p] = n
return n
end
local function section(p, text)
local row = inst("Frame", { Parent = p, Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = nextOrder(p), ZIndex = 21 })
local accBar = inst("Frame", { Parent = row, Position = UDim2.fromOffset(2, 5), Size = UDim2.fromOffset(3, 11), BackgroundColor3 = T.acc, BorderSizePixel = 0, ZIndex = 22 })
corner(accBar, 2)
gradOf(accBar, T.acc2, T.acc, 90)
inst("TextLabel", { Parent = row, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -12, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 10, TextColor3 = T.mut, Text = text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 })
end
local function toggle(p, text, state, cb)
local row = inst("Frame", { Parent = p, Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = T.card, BackgroundTransparency = 0.35, BorderSizePixel = 0, LayoutOrder = nextOrder(p), ZIndex = 21 })
corner(row, 8)
inst("TextLabel", { Parent = row, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -68, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = T.txt, Text = text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 })
local tr = inst("TextButton", { Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(40, 20), BackgroundColor3 = T.trk, BorderSizePixel = 0, AutoButtonColor = false, Text = "", ZIndex = 22 })
corner(tr, 10)
local trGrad = inst("UIGradient", { Parent = tr, Color = ColorSequence.new(T.acc2, T.acc), Rotation = 0, Enabled = false })
local kn = inst("Frame", { Parent = tr, Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.fromRGB(160, 152, 186), BorderSizePixel = 0, ZIndex = 23 })
corner(kn, 7)
local on = state
local function render(instant)
tr.BackgroundColor3 = on and T.acc or T.trk
trGrad.Enabled = on
kn.BackgroundColor3 = on and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(160, 152, 186)
local goal = on and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)
if instant then kn.Position = goal else tweenTo(kn, 0.14, { Position = goal }) end
end
render(true)
row.MouseEnter:Connect(function() tweenTo(row, 0.1, { BackgroundTransparency = 0.1 }) end)
row.MouseLeave:Connect(function() tweenTo(row, 0.1, { BackgroundTransparency = 0.35 }) end)
tr.MouseButton1Click:Connect(function()
on = not on
render(false)
cb(on)
end)
end
local function slider(p, text, min, max, initial, step, suffix, cb)
local dec = step < 0.1 and 2 or (step < 1 and 1 or 0)
local value = initial
local row = inst("Frame", { Parent = p, Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = T.card, BackgroundTransparency = 0.35, BorderSizePixel = 0, LayoutOrder = nextOrder(p), ZIndex = 21 })
corner(row, 8)
inst("TextLabel", { Parent = row, Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -76, 0, 16), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = T.txt, Text = text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 })
local valLbl = inst("TextLabel", { Parent = row, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 4), Size = UDim2.fromOffset(62, 16), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 12, TextColor3 = T.acc2, TextXAlignment = Enum.TextXAlignment.Right, Text = string.format("%." .. dec .. "f", value) .. suffix, ZIndex = 22 })
local hit = inst("TextButton", { Parent = row, Position = UDim2.fromOffset(10, 22), Size = UDim2.new(1, -20, 0, 20), BackgroundTransparency = 1, AutoButtonColor = false, Text = "", ZIndex = 22 })
local track = inst("Frame", { Parent = hit, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = T.trk, BorderSizePixel = 0, ZIndex = 23 })
corner(track, 3)
local fill = inst("Frame", { Parent = track, Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = T.acc, BorderSizePixel = 0, ZIndex = 24 })
corner(fill, 3)
gradOf(fill, T.accD, T.acc2, 0)
local knob = inst("Frame", { Parent = hit, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Size = UDim2.fromOffset(14, 14), BackgroundColor3 = Color3.fromRGB(240, 236, 252), BorderSizePixel = 0, ZIndex = 25 })
corner(knob, 7)
strokeOf(knob, T.acc, 2)
local function render()
local ratio = max > min and (value - min) / (max - min) or 0
fill.Size = UDim2.new(ratio, 0, 1, 0)
knob.Position = UDim2.new(ratio, 0, 0.5, 0)
valLbl.Text = string.format("%." .. dec .. "f", value) .. suffix
end
render()
row.MouseEnter:Connect(function() tweenTo(row, 0.1, { BackgroundTransparency = 0.1 }) end)
row.MouseLeave:Connect(function() tweenTo(row, 0.1, { BackgroundTransparency = 0.35 }) end)
local dragging = false
local function setX(x)
local w = hit.AbsoluteSize.X
if w <= 0 then return end
local ratio = math.clamp((x - hit.AbsolutePosition.X) / w, 0, 1)
local v = math.clamp(math.floor((min + ratio * (max - min)) / step + 0.5) * step, min, max)
v = tonumber(string.format("%." .. dec .. "f", v))
if v ~= value then
value = v
render()
cb(v)
end
end
hit.InputBegan:Connect(function(inp)
if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
dragging = true
setX(inp.Position.X)
end
end)
UIS.InputChanged:Connect(function(inp)
if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
setX(inp.Position.X)
end
end)
UIS.InputEnded:Connect(function(inp)
if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
dragging = false
end
end)
end
local function keybind(p, text, getBind, setBind)
local row = inst("Frame", { Parent = p, Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = T.card, BackgroundTransparency = 0.35, BorderSizePixel = 0, LayoutOrder = nextOrder(p), ZIndex = 21 })
corner(row, 8)
inst("TextLabel", { Parent = row, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -134, 1, 0), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = T.txt, Text = text, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22 })
local btn = inst("TextButton", { Parent = row, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(112, 22), BackgroundColor3 = T.card2, BorderSizePixel = 0, AutoButtonColor = false, Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = T.acc2, Text = bindLabel(getBind()), ZIndex = 22 })
corner(btn, 7)
strokeOf(btn, T.accD, 1)
btn.MouseEnter:Connect(function() tweenTo(btn, 0.1, { BackgroundColor3 = T.trk }) end)
btn.MouseLeave:Connect(function() tweenTo(btn, 0.1, { BackgroundColor3 = T.card2 }) end)
row.MouseEnter:Connect(function() tweenTo(row, 0.1, { BackgroundTransparency = 0.1 }) end)
row.MouseLeave:Connect(function() tweenTo(row, 0.1, { BackgroundTransparency = 0.35 }) end)
btn.MouseButton1Click:Connect(function()
btn.Text = "press key..."
capturing = function(b)
if b then setBind(b) end
btn.Text = bindLabel(getBind())
end
end)
end
section(frames[1], "AIMBOT")
toggle(frames[1], "Enabled", CFG.AIM.Enabled, function(v) CFG.AIM.Enabled = v end)
toggle(frames[1], "Always Aim (no key needed)", CFG.AIM.Always, function(v) CFG.AIM.Always = v end)
keybind(frames[1], "Aim Key (hold)", function() return CFG.AIM.HoldKey end, function(b)
CFG.AIM.HoldKey = b
aimHeld = false
end)
slider(frames[1], "FOV Radius", 20, 400, CFG.AIM.FOV, 5, " px", function(v) CFG.AIM.FOV = v end)
slider(frames[1], "Smooth", 1, 20, CFG.AIM.Smooth, 1, "", function(v) CFG.AIM.Smooth = v end)
toggle(frames[1], "Show FOV Circle", CFG.AIM.FOVCircle, function(v) CFG.AIM.FOVCircle = v end)
toggle(frames[1], "Wall Check", CFG.AIM.WallCheck, function(v) CFG.AIM.WallCheck = v end)
section(frames[2], "PLAYER ESP")
toggle(frames[2], "Enabled", CFG.ESP.Enabled, function(v) CFG.ESP.Enabled = v end)
toggle(frames[2], "Box", CFG.ESP.Box, function(v) CFG.ESP.Box = v end)
toggle(frames[2], "Name", CFG.ESP.Name, function(v) CFG.ESP.Name = v end)
toggle(frames[2], "Health Bar", CFG.ESP.Health, function(v) CFG.ESP.Health = v end)
toggle(frames[2], "Distance", CFG.ESP.Distance, function(v) CFG.ESP.Distance = v end)
toggle(frames[2], "Team Check", CFG.ESP.TeamCheck, function(v) CFG.ESP.TeamCheck = v end)
slider(frames[2], "Max Distance", 500, 5000, CFG.ESP.MaxDist, 100, "", function(v) CFG.ESP.MaxDist = v end)
slider(frames[2], "Text Size", 10, 20, CFG.ESP.TextSize, 1, "", function(v)
CFG.ESP.TextSize = v
refreshStyle()
end)
section(frames[3], "TRIGGERBOT")
toggle(frames[3], "Enabled (auto-fire on target)", CFG.TRIGGER.Enabled, function(v) CFG.TRIGGER.Enabled = v end)
slider(frames[3], "Crosshair Radius", 2, 60, CFG.TRIGGER.Radius, 1, " px", function(v) CFG.TRIGGER.Radius = v end)
slider(frames[3], "Delay", 0, 300, CFG.TRIGGER.Delay, 10, " ms", function(v) CFG.TRIGGER.Delay = v end)
toggle(frames[3], "Require key hold", CFG.TRIGGER.HoldKey, function(v) CFG.TRIGGER.HoldKey = v end)
keybind(frames[3], "Trigger Key", function() return CFG.TRIGGER.Key end, function(b)
CFG.TRIGGER.Key = b
triggerHeld = false
end)
local dragging, dragStart, startPos = false, nil, nil
bar.InputBegan:Connect(function(inp)
if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
dragging = true
dragStart = inp.Position
startPos = win.Position
inp.Changed:Connect(function()
if inp.UserInputState == Enum.UserInputState.End then dragging = false end
end)
end
end)
UIS.InputChanged:Connect(function(inp)
if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
local delta = inp.Position - dragStart
win.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
end
end)
minBtn.MouseButton1Click:Connect(function() win.Visible = false end)
reopen.MouseButton1Click:Connect(function() win.Visible = not win.Visible end)
UIS.InputBegan:Connect(function(inp, gp)
if capturing then
local cb = capturing
capturing = nil
local bind = nil
if inp.UserInputType == Enum.UserInputType.Keyboard then
if inp.KeyCode ~= Enum.KeyCode.Escape then bind = inp.KeyCode end
elseif inp.UserInputType == Enum.UserInputType.MouseButton1
or inp.UserInputType == Enum.UserInputType.MouseButton2
or inp.UserInputType == Enum.UserInputType.MouseButton3 then
bind = inp.UserInputType
end
cb(bind)
return
end
if inp.KeyCode == CFG.MENU_KEY then
win.Visible = not win.Visible
return
end
if gp then return end
if inputMatches(inp, CFG.AIM.HoldKey) then
aimHeld = true
end
if inputMatches(inp, CFG.TRIGGER.Key) then
triggerHeld = true
end
end)
UIS.InputEnded:Connect(function(inp)
if inputMatches(inp, CFG.AIM.HoldKey) then
aimHeld = false
end
if inputMatches(inp, CFG.TRIGGER.Key) then
triggerHeld = false
end
end)
Players.PlayerRemoving:Connect(function(plr)
local d = espGuiCache[plr]
if d then
for _, obj in pairs(d) do pcall(function() obj:Destroy() end) end
espGuiCache[plr] = nil
end
end)
local fovCircle
if DRAWING_OK then
fovCircle = Drawing.new("Circle")
fovCircle.Thickness = 1
fovCircle.Filled = false
fovCircle.Transparency = 0.8
fovCircle.Color = Color3.fromRGB(172, 112, 255)
fovCircle.Visible = false
end
print("[GRID] 2/4 menu built")
if not HAS_MOUSEREL then
pcall(function()
RunService:UnbindFromRenderStep("GRID_AIM_v6")
RunService:BindToRenderStep("GRID_AIM_v6", 1000, function()
Camera = Workspace.CurrentCamera
if Camera and aimActive() then stepAim() end
end)
end)
RunService.Stepped:Connect(function()
Camera = Workspace.CurrentCamera
if Camera and aimActive() then stepAim() end
end)
RunService.Heartbeat:Connect(function()
Camera = Workspace.CurrentCamera
if Camera and aimActive() then stepAim() end
end)
end
local lastStatus, lastPrint, lastScan = 0, 0, 0
refreshTargets()
RunService.RenderStepped:Connect(function()
Camera = Workspace.CurrentCamera
if not Camera then return end
local tnow = os.clock()
if tnow - lastScan > 0.4 then
lastScan = tnow
refreshTargets()
end
local active = aimActive()
if active then stepAim() end
if CFG.TRIGGER.Enabled then
if win.Visible then
diag.trig = "paused(menu)"
elseif CFG.TRIGGER.HoldKey and not triggerHeld then
diag.trig = "waitkey"
else
stepTrigger()
end
else
diag.trig = "off"
end
if fovCircle then
fovCircle.Position = aimCenter()
fovCircle.Radius = CFG.AIM.FOV
fovCircle.Visible = CFG.AIM.Enabled and CFG.AIM.FOVCircle
fovCircle.Color = active and Color3.fromRGB(230, 120, 255) or Color3.fromRGB(140, 88, 235)
end
local ok, err = pcall(drawESP)
if not ok then diag.err = tostring(err) end
local now = os.clock()
if now - lastStatus > 0.3 then
lastStatus = now
local txt = string.format("P:%d R:%d C:%d S:%d E:%d | Aim:%s T:%s Trg:%s",
diag.players, diag.rigs, diag.chars, diag.screen, diag.drawn,
active and "ON" or "off", tostring(diag.target), tostring(diag.trig))
if diag.err ~= "" then txt = txt .. " | ERR:" .. tostring(diag.err):sub(1, 40) end
statusLbl.Text = txt
end
if now - lastPrint > 1 then
lastPrint = now
print(string.format("[GRID diag] players=%d rigs=%d chars=%d screen=%d esp=%d aim=%s target=%s trig=%s err=%s",
diag.players, diag.rigs, diag.chars, diag.screen, diag.drawn, tostring(active),
tostring(diag.target), tostring(diag.trig), tostring(diag.err ~= "" and diag.err or "none")))
end
end)
print("[GRID] 3/3 loops started | RSHIFT or GRID button = menu")
end
xpcall(main, showError)
