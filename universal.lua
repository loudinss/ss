--[=[
    Universal Command Bar (Infinite Yield-style) — Luau
    Open command bar: ';' (Semicolon) or Insert
    Commands: fly, unfly, speed <n>, jp <n>, noclip, clip, esp, unesp, infjump, uninfjump, goto <name>, rejoin, cmds
]=]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

local State = {
    Speed = nil,
    JumpPower = nil,
    Noclip = false,
    InfJump = false,
    ESP = false,
    Flying = false,
    FlySpeed = 60,
}

local ESPObjects = {}
local FlyBV = nil
local FlyBG = nil

-- ============================================================================
-- Helpers
-- ============================================================================
local function getChar()
    local char = LocalPlayer.Character
    if not char then return nil, nil, nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    return char, hum, root
end

local function findPlayer(query)
    if not query or query == "" then return nil end
    query = query:lower()
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and (p.Name:lower():sub(1, #query) == query or p.DisplayName:lower():sub(1, #query) == query) then
            return p
        end
    end
    return nil
end

-- ============================================================================
-- UI: Command Bar + Status Toast
-- ============================================================================
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local oldGui = PlayerGui:FindFirstChild("IY_Lite_GUI")
if oldGui then oldGui:Destroy() end

local Gui = Instance.new("ScreenGui")
Gui.Name = "IY_Lite_GUI"
Gui.ResetOnSpawn = false
Gui.Parent = PlayerGui

local BarFrame = Instance.new("Frame")
BarFrame.Size = UDim2.fromOffset(420, 36)
BarFrame.Position = UDim2.new(0.5, -210, 1, -56)
BarFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
BarFrame.BackgroundTransparency = 0.15
BarFrame.Visible = false
BarFrame.Parent = Gui

local BarCorner = Instance.new("UICorner")
BarCorner.CornerRadius = UDim.new(0, 6)
BarCorner.Parent = BarFrame

local CmdBox = Instance.new("TextBox")
CmdBox.Size = UDim2.new(1, -16, 1, -8)
CmdBox.Position = UDim2.fromOffset(8, 4)
CmdBox.BackgroundTransparency = 1
CmdBox.TextColor3 = Color3.fromRGB(240, 240, 245)
CmdBox.PlaceholderText = "Enter command (e.g. fly, speed 50, esp, goto name, cmds)"
CmdBox.PlaceholderColor3 = Color3.fromRGB(140, 140, 155)
CmdBox.Font = Enum.Font.Code
CmdBox.TextSize = 14
CmdBox.TextXAlignment = Enum.TextXAlignment.Left
CmdBox.ClearTextOnFocus = false
CmdBox.Text = ""
CmdBox.Parent = BarFrame

local ToastLabel = Instance.new("TextLabel")
ToastLabel.Size = UDim2.fromOffset(420, 26)
ToastLabel.Position = UDim2.new(0.5, -210, 1, -90)
ToastLabel.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
ToastLabel.BackgroundTransparency = 0.25
ToastLabel.TextColor3 = Color3.fromRGB(120, 230, 140)
ToastLabel.Font = Enum.Font.Code
ToastLabel.TextSize = 13
ToastLabel.Visible = false
ToastLabel.Parent = Gui

local ToastCorner = Instance.new("UICorner")
ToastCorner.CornerRadius = UDim.new(0, 6)
ToastCorner.Parent = ToastLabel

local function notify(msg)
    ToastLabel.Text = msg
    ToastLabel.Visible = true
    task.delay(2.5, function()
        if ToastLabel.Text == msg then
            ToastLabel.Visible = false
        end
    end)
end

-- ============================================================================
-- ESP (BillboardGui + BoxHandleAdornment — no Highlight limit)
-- ============================================================================
local function clearESP(player)
    local entry = ESPObjects[player]
    if entry then
        if entry.Box then entry.Box:Destroy() end
        if entry.Billboard then entry.Billboard:Destroy() end
        ESPObjects[player] = nil
    end
end

local function updateESP()
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local char = player.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if State.ESP and char and hum and root and hum.Health > 0 then
                local entry = ESPObjects[player]
                if not entry or entry.Root ~= root then
                    clearESP(player)

                    local box = Instance.new("BoxHandleAdornment")
                    box.Name = "IY_ESP_Box"
                    box.Adornee = root
                    box.AlwaysOnTop = true
                    box.ZIndex = 5
                    box.Size = Vector3.new(3.2, 5.2, 2.0)
                    box.Color3 = Color3.fromRGB(255, 65, 65)
                    box.Transparency = 0.55
                    box.Parent = root

                    local bb = Instance.new("BillboardGui")
                    bb.Name = "IY_ESP_BB"
                    bb.Adornee = root
                    bb.Size = UDim2.fromOffset(150, 36)
                    bb.StudsOffset = Vector3.new(0, 3.5, 0)
                    bb.AlwaysOnTop = true
                    bb.Parent = root

                    local lbl = Instance.new("TextLabel")
                    lbl.Size = UDim2.fromScale(1, 1)
                    lbl.BackgroundTransparency = 1
                    lbl.TextColor3 = Color3.new(1, 1, 1)
                    lbl.TextStrokeTransparency = 0.25
                    lbl.Font = Enum.Font.GothamBold
                    lbl.TextSize = 12
                    lbl.Parent = bb

                    entry = { Root = root, Box = box, Billboard = bb, Label = lbl }
                    ESPObjects[player] = entry
                end

                local _, _, myRoot = getChar()
                local dist = myRoot and math.floor((root.Position - myRoot.Position).Magnitude) or 0
                entry.Label.Text = string.format("%s | %d HP | %dm", player.Name, math.floor(hum.Health), dist)
            else
                clearESP(player)
            end
        end
    end
end

-- ============================================================================
-- Fly
-- ============================================================================
local function stopFly()
    State.Flying = false
    if FlyBV then FlyBV:Destroy(); FlyBV = nil end
    if FlyBG then FlyBG:Destroy(); FlyBG = nil end
    local _, hum = getChar()
    if hum then hum.PlatformStand = false end
end

local function startFly(speed)
    stopFly()
    local _, hum, root = getChar()
    if not hum or not root then return end

    State.FlySpeed = speed or State.FlySpeed
    State.Flying = true
    hum.PlatformStand = true

    FlyBG = Instance.new("BodyGyro")
    FlyBG.P = 9e4
    FlyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
    FlyBG.CFrame = root.CFrame
    FlyBG.Parent = root

    FlyBV = Instance.new("BodyVelocity")
    FlyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
    FlyBV.Velocity = Vector3.zero
    FlyBV.Parent = root
end

-- ============================================================================
-- Command Parser
-- ============================================================================
local function runCommand(raw)
    local text = raw:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return end
    if text:sub(1, 1) == ";" then text = text:sub(2) end

    local args = {}
    for word in text:gmatch("%S+") do
        table.insert(args, word)
    end
    local cmd = (args[1] or ""):lower()

    if cmd == "fly" then
        startFly(tonumber(args[2]))
        notify("Fly: ON (" .. State.FlySpeed .. ")")
    elseif cmd == "unfly" then
        stopFly()
        notify("Fly: OFF")
    elseif cmd == "speed" or cmd == "ws" then
        local v = tonumber(args[2]) or 32
        State.Speed = v
        notify("WalkSpeed: " .. v)
    elseif cmd == "unspeed" or cmd == "unws" then
        State.Speed = nil
        local _, hum = getChar()
        if hum then hum.WalkSpeed = 16 end
        notify("WalkSpeed: 16")
    elseif cmd == "jp" then
        local v = tonumber(args[2]) or 80
        State.JumpPower = v
        notify("JumpPower: " .. v)
    elseif cmd == "noclip" then
        State.Noclip = true
        notify("Noclip: ON")
    elseif cmd == "clip" or cmd == "unnoclip" then
        State.Noclip = false
        notify("Noclip: OFF")
    elseif cmd == "esp" then
        State.ESP = true
        notify("ESP: ON")
    elseif cmd == "unesp" then
        State.ESP = false
        updateESP()
        notify("ESP: OFF")
    elseif cmd == "infjump" then
        State.InfJump = true
        notify("InfJump: ON")
    elseif cmd == "uninfjump" then
        State.InfJump = false
        notify("InfJump: OFF")
    elseif cmd == "goto" or cmd == "to" then
        local target = findPlayer(args[2])
        local _, _, myRoot = getChar()
        local _, _, tRoot = target and target.Character and nil, nil, target.Character:FindFirstChild("HumanoidRootPart")
        if target and target.Character then
            tRoot = target.Character:FindFirstChild("HumanoidRootPart")
        end
        if myRoot and tRoot then
            myRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, 3)
            notify("Teleported to " .. target.Name)
        else
            notify("Target not found")
        end
    elseif cmd == "rejoin" or cmd == "rj" then
        TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
    elseif cmd == "cmds" then
        local list = "fly [n], unfly, speed [n], jp [n], noclip, clip, esp, unesp, infjump, goto <name>, rejoin"
        print("[IY-Lite] Commands: " .. list)
        notify(list)
    else
        notify("Unknown command: " .. cmd)
    end
end

-- ============================================================================
-- Input & Main Loops
-- ============================================================================
UserInputService.InputBegan:Connect(function(input, gp)
    if input.KeyCode == Enum.KeyCode.Semicolon or input.KeyCode == Enum.KeyCode.Insert then
        if not gp then
            BarFrame.Visible = true
            CmdBox.Text = ""
            CmdBox:CaptureFocus()
        end
        return
    end
    if gp then return end
    if input.KeyCode == Enum.KeyCode.Space and State.InfJump then
        local _, hum = getChar()
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

CmdBox.FocusLost:Connect(function(enterPressed)
    BarFrame.Visible = false
    if enterPressed then
        runCommand(CmdBox.Text)
    end
    CmdBox.Text = ""
end)

Players.PlayerRemoving:Connect(clearESP)

RunService.Stepped:Connect(function()
    local char, hum, root = getChar()
    if hum then
        if State.Speed then hum.WalkSpeed = State.Speed end
        if State.JumpPower then hum.JumpPower = State.JumpPower end
    end
    if State.Noclip and char then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = false
            end
        end
    end
    if State.Flying and root and FlyBV and FlyBG then
        local move = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += Camera.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then move -= Camera.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then move -= Camera.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += Camera.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.yAxis end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then move -= Vector3.yAxis end
        FlyBV.Velocity = move.Magnitude > 0 and (move.Unit * State.FlySpeed) or Vector3.zero
        FlyBG.CFrame = Camera.CFrame
    end
    updateESP()
end)

notify("IY-Lite loaded! Press ';' or Insert")
print("[IY-Lite] Loaded. Press ';' or Insert to open command bar.")
