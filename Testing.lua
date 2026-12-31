local MainGui = {};

--// MainGui["1"] = Instance.new("ScreenGui", game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui"));
local GuiParent = (typeof(gethui) == "function" and gethui()) or game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
MainGui["1"] = Instance.new("ScreenGui", GuiParent); --// change to gethui
MainGui["1"]["IgnoreGuiInset"] = true;
MainGui["1"]["DisplayOrder"] = 999999999;
MainGui["1"]["ScreenInsets"] = Enum.ScreenInsets.DeviceSafeInsets;
MainGui["1"]["ZIndexBehavior"] = Enum.ZIndexBehavior.Sibling;

MainGui["2"] = Instance.new("ImageLabel", MainGui["1"]);
MainGui["2"]["BorderSizePixel"] = 0;
MainGui["2"]["BackgroundColor3"] = Color3.fromRGB(255, 255, 255);
MainGui["2"]["Image"] = [[rbxassetid://130647873334585]];
MainGui["2"]["Size"] = UDim2.new(0, 498, 0, 339);
MainGui["2"]["BorderColor3"] = Color3.fromRGB(0, 0, 0);
MainGui["2"]["BackgroundTransparency"] = 1;
MainGui["2"]["Position"] = UDim2.new(0.18619, 0, 0.25468, 0);

MainGui["3"] = Instance.new("TextLabel", MainGui["2"]);
MainGui["3"]["TextWrapped"] = true;
MainGui["3"]["BorderSizePixel"] = 0;
MainGui["3"]["TextSize"] = 25;
MainGui["3"]["BackgroundColor3"] = Color3.fromRGB(255, 255, 255);
MainGui["3"]["Font"] = Enum.Font.GothamBold;
MainGui["3"]["TextColor3"] = Color3.fromRGB(255, 255, 255);
MainGui["3"]["BackgroundTransparency"] = 1;
MainGui["3"]["Size"] = UDim2.new(0, 93, 0, 22);
MainGui["3"]["BorderColor3"] = Color3.fromRGB(0, 0, 0);
MainGui["3"]["Text"] = [[0]];
MainGui["3"]["Name"] = [[CoinsCollected]];
MainGui["3"]["Position"] = UDim2.new(0.60241, 0, 0.43068, 0);

MainGui["4"] = Instance.new("TextLabel", MainGui["2"]);
MainGui["4"]["TextWrapped"] = true;
MainGui["4"]["BorderSizePixel"] = 0;
MainGui["4"]["TextSize"] = 25;
MainGui["4"]["BackgroundColor3"] = Color3.fromRGB(255, 255, 255);
MainGui["4"]["Font"] = Enum.Font.GothamBold;
MainGui["4"]["TextColor3"] = Color3.fromRGB(255, 255, 255);
MainGui["4"]["BackgroundTransparency"] = 1;
MainGui["4"]["Size"] = UDim2.new(0, 83, 0, 22);
MainGui["4"]["BorderColor3"] = Color3.fromRGB(0, 0, 0);
MainGui["4"]["Text"] = [[0]];
MainGui["4"]["Name"] = [[CoinsPerHour]];
MainGui["4"]["Position"] = UDim2.new(0.61245, 0, 0.60177, 0);

MainGui["5"] = Instance.new("TextLabel", MainGui["2"]);
MainGui["5"]["TextWrapped"] = true;
MainGui["5"]["BorderSizePixel"] = 0;
MainGui["5"]["TextSize"] = 25;
MainGui["5"]["BackgroundColor3"] = Color3.fromRGB(255, 255, 255);
MainGui["5"]["Font"] = Enum.Font.GothamBold;
MainGui["5"]["TextColor3"] = Color3.fromRGB(255, 255, 255);
MainGui["5"]["BackgroundTransparency"] = 1;
MainGui["5"]["Size"] = UDim2.new(0, 88, 0, 22);
MainGui["5"]["BorderColor3"] = Color3.fromRGB(0, 0, 0);
MainGui["5"]["Text"] = [[00:00]];
MainGui["5"]["Name"] = [[Timer]];
MainGui["5"]["Position"] = UDim2.new(0.61245, 0, 0.77581, 0);

MainGui["6"] = Instance.new("TextButton", MainGui["2"]);
MainGui["6"]["TextWrapped"] = true;
MainGui["6"]["BorderSizePixel"] = 0;
MainGui["6"]["TextSize"] = 18;
MainGui["6"]["BackgroundColor3"] = Color3.fromRGB(65, 195, 255);
MainGui["6"]["Font"] = Enum.Font.GothamBold;
MainGui["6"]["TextColor3"] = Color3.fromRGB(255, 255, 255);
MainGui["6"]["BackgroundTransparency"] = 0.08;
MainGui["6"]["Size"] = UDim2.new(0, 96, 0, 26);
MainGui["6"]["BorderColor3"] = Color3.fromRGB(255, 255, 255);
MainGui["6"]["Text"] = [[ON]];
MainGui["6"]["Name"] = [[FarmingToggle]];
MainGui["6"]["Position"] = UDim2.new(0.435, 0, 0.278, 0);
MainGui["6"]["ZIndex"] = 5;

local ToggleCorner = Instance.new("UICorner", MainGui["6"]);
ToggleCorner.CornerRadius = UDim.new(1, 0);

local ToggleStroke = Instance.new("UIStroke", MainGui["6"]);
ToggleStroke.Color = Color3.fromRGB(235, 252, 255);
ToggleStroke.Thickness = 2;
ToggleStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border;

local ToggleTextStroke = Instance.new("UIStroke", MainGui["6"]);
ToggleTextStroke.Color = Color3.fromRGB(14, 95, 165);
ToggleTextStroke.Thickness = 1.25;
ToggleTextStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual;

local ToggleGradient = Instance.new("UIGradient", MainGui["6"]);
ToggleGradient.Rotation = 90;
ToggleGradient.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(215, 248, 255)),
    ColorSequenceKeypoint.new(0.45, Color3.fromRGB(62, 188, 255)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 118, 225)),
});

MainGui["7"] = Instance.new("TextButton", MainGui["1"]);
MainGui["7"]["TextWrapped"] = true;
MainGui["7"]["BorderSizePixel"] = 0;
MainGui["7"]["TextSize"] = 15;
MainGui["7"]["BackgroundColor3"] = Color3.fromRGB(65, 195, 255);
MainGui["7"]["Font"] = Enum.Font.GothamBold;
MainGui["7"]["TextColor3"] = Color3.fromRGB(255, 255, 255);
MainGui["7"]["BackgroundTransparency"] = 0.08;
MainGui["7"]["Size"] = UDim2.new(0, 112, 0, 32);
MainGui["7"]["BorderColor3"] = Color3.fromRGB(255, 255, 255);
MainGui["7"]["Text"] = [[CLOSE]];
MainGui["7"]["Name"] = [[OpenCloseToggle]];
MainGui["7"]["Position"] = UDim2.new(0.18619, 0, 0.18, 0);
MainGui["7"]["ZIndex"] = 10;

local OpenCloseCorner = Instance.new("UICorner", MainGui["7"]);
OpenCloseCorner.CornerRadius = UDim.new(1, 0);

local OpenCloseStroke = Instance.new("UIStroke", MainGui["7"]);
OpenCloseStroke.Color = Color3.fromRGB(235, 252, 255);
OpenCloseStroke.Thickness = 2;
OpenCloseStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border;

local OpenCloseGradient = Instance.new("UIGradient", MainGui["7"]);
OpenCloseGradient.Rotation = 90;
OpenCloseGradient.Color = ColorSequence.new({
    ColorSequenceKeypoint.new(0, Color3.fromRGB(215, 248, 255)),
    ColorSequenceKeypoint.new(0.45, Color3.fromRGB(62, 188, 255)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 118, 225)),
});

local UserInputService = game:GetService("UserInputService")
local Dragging = false
local DragStart, StartPos

local Connections = {}

table.insert(Connections, MainGui["2"].InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        Dragging = true
        DragStart = input.Position
        StartPos = MainGui["2"].Position

        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                Dragging = false
            end
        end)
    end
end))

table.insert(Connections, UserInputService.InputChanged:Connect(function(input)
    if Dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - DragStart
        MainGui["2"].Position = UDim2.new(
            StartPos.X.Scale,
            StartPos.X.Offset + delta.X,
            StartPos.Y.Scale,
            StartPos.Y.Offset + delta.Y
        )
    end
end))

local TweenService = game:GetService("TweenService")
local LP = game.Players.LocalPlayer
local Char = LP.Character or LP.CharacterAdded:Wait()
local HRP = Char:WaitForChild("HumanoidRootPart")
local Humanoid = Char:WaitForChild("Humanoid")

table.insert(Connections, LP.CharacterAdded:Connect(function(newChar)
    Char = newChar
    HRP = newChar:WaitForChild("HumanoidRootPart")
    Humanoid = newChar:WaitForChild("Humanoid")
end))

local IsFarming = true
local FarmingConnection = nil
local TimerThread = nil
local ActiveTween = nil

local function CancelActiveTween()
    if ActiveTween then
        ActiveTween:Cancel()
        ActiveTween = nil
    end
end

local function GetMap()
    while IsFarming do
        for _, obj in ipairs(workspace:GetChildren()) do
            if obj:GetAttribute("MapID") and obj:FindFirstChild("CoinContainer") then
                return obj
            end
        end
        task.wait()
    end
end

local function GetNearest()
    local map = GetMap()
    if not map or not HRP or not HRP.Parent then
        return nil
    end

    local container = map:FindFirstChild("CoinContainer")
    if not container then
        return nil
    end

    local closest, dist = nil, math.huge
    for _, coin in ipairs(container:GetChildren()) do
        local v = coin:FindFirstChild("CoinVisual")
        if v and not v:GetAttribute("Collected") then
            local d = (HRP.Position - coin.Position).Magnitude
            if d < dist then
                closest = coin
                dist = d
            end
        end
    end
    return closest
end

local function MoveToCoin(hp)
    if not IsFarming or not HRP or not HRP.Parent or not Humanoid or not Humanoid.Parent then
        return
    end
    CancelActiveTween()
    Humanoid:ChangeState(11)
    local d = (HRP.Position - hp.Position).Magnitude
    local t = TweenService:Create(HRP, TweenInfo.new(d / 25, Enum.EasingStyle.Linear), {CFrame = hp.CFrame})
    ActiveTween = t
    t:Play()
    t.Completed:Wait()
    if ActiveTween == t then
        ActiveTween = nil
    end
end

local CoinsCollected = 0
local StartTime = os.time()
local PausedAt = nil

MainGui["3"].Text = "0"
MainGui["4"].Text = "0"
MainGui["5"].Text = "00:00"

local function StartThreads()
    if not TimerThread then
        TimerThread = task.spawn(function()
            while IsFarming do
                local elapsed = os.time() - StartTime
                local minutes = string.format("%02d", math.floor(elapsed / 60))
                local seconds = string.format("%02d", elapsed % 60)

                MainGui["5"].Text = minutes .. ":" .. seconds

                task.wait(1)
            end
            TimerThread = nil
        end)
    end

    if not FarmingConnection then
        FarmingConnection = task.spawn(function()
            while IsFarming do
                local target = GetNearest()

                if target and IsFarming and LP:GetAttribute("Alive") then
                    MoveToCoin(target)

                    local v = target:FindFirstChild("CoinVisual")
                    local collectedByUs = false

                    if v and not v:GetAttribute("Collected") then
                        while v
                            and not v:GetAttribute("Collected")
                            and v.Parent
                            and IsFarming do

                            if not LP:GetAttribute("Alive") then
                                break
                            end

                            local n = GetNearest()

                            if n and n ~= target then
                                break
                            end

                            task.wait()
                        end

                        if not v
                            or not v.Parent
                            or v:GetAttribute("Collected") then

                            collectedByUs = true
                        end
                    end

                    if collectedByUs then
                        CoinsCollected += 1
                        MainGui["3"].Text = tostring(CoinsCollected)
                    end

                    local elapsed = os.time() - StartTime

                    if elapsed > 0 then
                        local cph = math.floor((CoinsCollected / elapsed) * 3600)
                        MainGui["4"].Text = tostring(cph)
                    else
                        MainGui["4"].Text = "0"
                    end
                else
                    task.wait(0.5)
                end
            end
            FarmingConnection = nil
        end)
    end
end

local function SetFarmingState(state)
    if state == IsFarming then
        return
    end

    IsFarming = state

    if IsFarming then
        if PausedAt then
            StartTime += (os.time() - PausedAt)
            PausedAt = nil
        end
        MainGui["6"].Text = [[ON]]
        MainGui["6"].BackgroundColor3 = Color3.fromRGB(65, 195, 255)
        MainGui["6"].TextColor3 = Color3.fromRGB(255, 255, 255)
        ToggleStroke.Color = Color3.fromRGB(235, 252, 255)
        ToggleGradient.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(215, 248, 255)),
            ColorSequenceKeypoint.new(0.45, Color3.fromRGB(62, 188, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(20, 118, 225)),
        })
        StartThreads()
    else
        PausedAt = os.time()
        MainGui["6"].Text = [[OFF]]
        MainGui["6"].BackgroundColor3 = Color3.fromRGB(95, 130, 165)
        MainGui["6"].TextColor3 = Color3.fromRGB(225, 240, 255)
        ToggleStroke.Color = Color3.fromRGB(180, 210, 235)
        ToggleGradient.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 185, 215)),
            ColorSequenceKeypoint.new(0.5, Color3.fromRGB(85, 120, 155)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(48, 72, 100)),
        })
        CancelActiveTween()
        if TimerThread then
            task.cancel(TimerThread)
            TimerThread = nil
        end
        if FarmingConnection then
            task.cancel(FarmingConnection)
            FarmingConnection = nil
        end
    end
end

local IsGuiOpen = true
local function SetGuiOpen(open)
    IsGuiOpen = open
    MainGui["2"].Visible = IsGuiOpen
    if not IsGuiOpen then
        Dragging = false
    end
    MainGui["7"].Text = IsGuiOpen and [[CLOSE]] or [[OPEN]]
end

local function CleanupFarming()
    IsFarming = false
    Dragging = false
    CancelActiveTween()

    if TimerThread then
        task.cancel(TimerThread)
        TimerThread = nil
    end
    if FarmingConnection then
        task.cancel(FarmingConnection)
        FarmingConnection = nil
    end

    for _, conn in ipairs(Connections) do
        if conn.Connected then
            conn:Disconnect()
        end
    end
    table.clear(Connections)
end

table.insert(Connections, MainGui["6"].MouseButton1Click:Connect(function()
    SetFarmingState(not IsFarming)
end))

table.insert(Connections, MainGui["7"].MouseButton1Click:Connect(function()
    SetGuiOpen(not IsGuiOpen)
end))

table.insert(Connections, MainGui["1"].Destroying:Connect(function()
    CleanupFarming()
end))

StartThreads()

return MainGui["1"], require;
