--[=[
    REBASE HUB — Universal Roblox Script (Luau)
    Clean collapsible & draggable UI in PlayerGui (no external UI dependencies).
    Toggle UI: RightShift | Minimize: '-' button | Aimbot hotkey: Q
]=]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- ============================================================================
-- Config
-- ============================================================================
local Config = {
    Aim = {
        Enabled = false,
        TargetPart = "HumanoidRootPart",
        FOV = 180,
        ShowFOV = true,
        Smoothness = 0.25,
        TeamCheck = false,
        MaxDistance = 300,
    },
    ESP = {
        Enabled = true,
        Boxes = true,
        Names = true,
        Health = true,
        Distance = true,
        MaxDistance = 400,
        ColorIndex = 1,
        Colors = {
            { Name = "Red",    Color = Color3.fromRGB(255, 70, 70) },
            { Name = "Cyan",   Color = Color3.fromRGB(60, 210, 255) },
            { Name = "Green",  Color = Color3.fromRGB(70, 235, 120) },
            { Name = "Yellow", Color = Color3.fromRGB(255, 210, 60) },
            { Name = "White",  Color = Color3.fromRGB(240, 240, 245) },
        },
    },
    Move = {
        SpeedEnabled = false,
        WalkSpeed = 32,
        FlyEnabled = false,
        FlySpeed = 60,
        Noclip = false,
        InfJump = false,
    },
    ZeroLine = {
        NpcESP = false,
        PromptESP = false,
        AutoPrompt = false,
        PromptRange = 12,
    },
}

local State = {
    LockedTarget = nil,
    Minimized = false,
    ActiveTab = "Combat",
    ESPObjects = {},
    WorldESPObjects = {},
    FlyBV = nil,
    FlyBG = nil,
}

-- ============================================================================
-- Helpers
-- ============================================================================
local function getChar(player)
    player = player or LocalPlayer
    local char = player.Character
    if not char then return nil, nil, nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health <= 0 then return nil, nil, nil end
    return char, hum, root
end

local function isSameTeam(player)
    if not Config.Aim.TeamCheck then return false end
    if not LocalPlayer.Team or not player.Team then return false end
    return LocalPlayer.Team == player.Team
end

-- ============================================================================
-- UI Construction
-- ============================================================================
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
local oldGui = PlayerGui:FindFirstChild("RebaseHubGUI")
if oldGui then oldGui:Destroy() end

local Gui = Instance.new("ScreenGui")
Gui.Name = "RebaseHubGUI"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true
Gui.DisplayOrder = 999999
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Gui.Parent = PlayerGui

-- FOV Circle
local FOVCircle = Instance.new("Frame")
FOVCircle.Name = "FOVCircle"
FOVCircle.AnchorPoint = Vector2.new(0.5, 0.5)
FOVCircle.Position = UDim2.fromScale(0.5, 0.5)
FOVCircle.Size = UDim2.fromOffset(Config.Aim.FOV * 2, Config.Aim.FOV * 2)
FOVCircle.BackgroundTransparency = 1
FOVCircle.Visible = Config.Aim.ShowFOV and Config.Aim.Enabled
FOVCircle.Parent = Gui

local FOVCorner = Instance.new("UICorner")
FOVCorner.CornerRadius = UDim.new(1, 0)
FOVCorner.Parent = FOVCircle

local FOVStroke = Instance.new("UIStroke")
FOVStroke.Color = Color3.fromRGB(110, 170, 255)
FOVStroke.Thickness = 1.5
FOVStroke.Transparency = 0.25
FOVStroke.Parent = FOVCircle

-- Main Panel
local Main = Instance.new("Frame")
Main.Name = "MainPanel"
Main.Size = UDim2.fromOffset(320, 340)
Main.Position = UDim2.new(0, 24, 0.5, -170)
Main.BackgroundColor3 = Color3.fromRGB(18, 19, 24)
Main.BorderSizePixel = 0
Main.Parent = Gui

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 10)
MainCorner.Parent = Main

local MainStroke = Instance.new("UIStroke")
MainStroke.Color = Color3.fromRGB(48, 52, 66)
MainStroke.Thickness = 1
MainStroke.Parent = Main

-- Header (Draggable)
local Header = Instance.new("Frame")
Header.Size = UDim2.new(1, 0, 0, 38)
Header.BackgroundColor3 = Color3.fromRGB(24, 26, 33)
Header.BorderSizePixel = 0
Header.Parent = Main

local HeaderCorner = Instance.new("UICorner")
HeaderCorner.CornerRadius = UDim.new(0, 10)
HeaderCorner.Parent = Header

local Title = Instance.new("TextLabel")
Title.Size = UDim2.new(1, -80, 1, 0)
Title.Position = UDim2.fromOffset(14, 0)
Title.BackgroundTransparency = 1
Title.Text = "REBASE HUB"
Title.TextColor3 = Color3.fromRGB(235, 240, 255)
Title.Font = Enum.Font.GothamBold
Title.TextSize = 14
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = Header

local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.fromOffset(26, 26)
MinBtn.Position = UDim2.new(1, -34, 0.5, -13)
MinBtn.BackgroundColor3 = Color3.fromRGB(36, 40, 52)
MinBtn.Text = "-"
MinBtn.TextColor3 = Color3.fromRGB(220, 225, 240)
MinBtn.Font = Enum.Font.GothamBold
MinBtn.TextSize = 16
MinBtn.Parent = Header

local MinCorner = Instance.new("UICorner")
MinCorner.CornerRadius = UDim.new(0, 6)
MinCorner.Parent = MinBtn

-- Body Container
local Body = Instance.new("Frame")
Body.Size = UDim2.new(1, 0, 1, -38)
Body.Position = UDim2.fromOffset(0, 38)
Body.BackgroundTransparency = 1
Body.Parent = Main

-- Tab Bar
local TabBar = Instance.new("Frame")
TabBar.Size = UDim2.new(1, -20, 0, 30)
TabBar.Position = UDim2.fromOffset(10, 8)
TabBar.BackgroundTransparency = 1
TabBar.Parent = Body

local TabLayout = Instance.new("UIListLayout")
TabLayout.FillDirection = Enum.FillDirection.Horizontal
TabLayout.Padding = UDim.new(0, 6)
TabLayout.Parent = TabBar

local Pages = {}
local TabButtons = {}

local function addButton(page, label, onClick)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -4, 0, 32)
    btn.BackgroundColor3 = Color3.fromRGB(45, 75, 145)
    btn.Text = label
    btn.TextColor3 = Color3.fromRGB(240, 244, 255)
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 13
    btn.Parent = page

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = btn

    btn.MouseButton1Click:Connect(onClick)
end

local function createPage(name)
    local page = Instance.new("ScrollingFrame")
    page.Size = UDim2.new(1, -20, 1, -48)
    page.Position = UDim2.fromOffset(10, 44)
    page.BackgroundTransparency = 1
    page.ScrollBarThickness = 3
    page.CanvasSize = UDim2.fromOffset(0, 0)
    page.AutomaticCanvasSize = Enum.AutomaticSize.Y
    page.Visible = (name == State.ActiveTab)
    page.Parent = Body

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 6)
    layout.Parent = page

    Pages[name] = page

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.fromOffset(96, 28)
    btn.BackgroundColor3 = (name == State.ActiveTab) and Color3.fromRGB(65, 115, 225) or Color3.fromRGB(28, 31, 40)
    btn.Text = name
    btn.TextColor3 = Color3.fromRGB(240, 242, 250)
    btn.Font = Enum.Font.GothamSemibold
    btn.TextSize = 12
    btn.Parent = TabBar

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = btn

    btn.MouseButton1Click:Connect(function()
        State.ActiveTab = name
        for k, p in pairs(Pages) do
            p.Visible = (k == name)
        end
        for k, b in pairs(TabButtons) do
            b.BackgroundColor3 = (k == name) and Color3.fromRGB(65, 115, 225) or Color3.fromRGB(28, 31, 40)
        end
    end)

    TabButtons[name] = btn
    return page
end

local function addToggle(page, label, initial, onChange)
    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, -4, 0, 32)
    row.BackgroundColor3 = Color3.fromRGB(25, 27, 35)
    row.Text = ""
    row.AutoButtonColor = false
    row.Parent = page

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = row

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -60, 1, 0)
    lbl.Position = UDim2.fromOffset(10, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = label
    lbl.TextColor3 = Color3.fromRGB(225, 228, 240)
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local pill = Instance.new("Frame")
    pill.Size = UDim2.fromOffset(38, 20)
    pill.Position = UDim2.new(1, -48, 0.5, -10)
    pill.BackgroundColor3 = initial and Color3.fromRGB(65, 185, 110) or Color3.fromRGB(55, 58, 72)
    pill.Parent = row

    local pc = Instance.new("UICorner")
    pc.CornerRadius = UDim.new(1, 0)
    pc.Parent = pill

    local val = initial
    row.MouseButton1Click:Connect(function()
        val = not val
        pill.BackgroundColor3 = val and Color3.fromRGB(65, 185, 110) or Color3.fromRGB(55, 58, 72)
        onChange(val)
    end)
end

local function addStepper(page, label, initial, step, minV, maxV, fmt, onChange)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, -4, 0, 32)
    row.BackgroundColor3 = Color3.fromRGB(25, 27, 35)
    row.Parent = page

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = row

    local val = initial
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -80, 1, 0)
    lbl.Position = UDim2.fromOffset(10, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = string.format("%s: " .. fmt, label, val)
    lbl.TextColor3 = Color3.fromRGB(225, 228, 240)
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local function makeBtn(txt, xOff, delta)
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(24, 22)
        b.Position = UDim2.new(1, xOff, 0.5, -11)
        b.BackgroundColor3 = Color3.fromRGB(38, 42, 54)
        b.Text = txt
        b.TextColor3 = Color3.fromRGB(235, 238, 248)
        b.Font = Enum.Font.GothamBold
        b.TextSize = 14
        b.Parent = row
        local bc = Instance.new("UICorner")
        bc.CornerRadius = UDim.new(0, 5)
        bc.Parent = b
        b.MouseButton1Click:Connect(function()
            val = math.clamp(val + delta, minV, maxV)
            lbl.Text = string.format("%s: " .. fmt, label, val)
            onChange(val)
        end)
    end

    makeBtn("-", -58, -step)
    makeBtn("+", -30, step)
end

local function addCycle(page, label, options, initialIdx, onChange)
    local row = Instance.new("TextButton")
    row.Size = UDim2.new(1, -4, 0, 32)
    row.BackgroundColor3 = Color3.fromRGB(25, 27, 35)
    row.Text = ""
    row.Parent = page

    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, 6)
    c.Parent = row

    local idx = initialIdx
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -20, 1, 0)
    lbl.Position = UDim2.fromOffset(10, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = label .. ": " .. options[idx]
    lbl.TextColor3 = Color3.fromRGB(225, 228, 240)
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 13
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    row.MouseButton1Click:Connect(function()
        idx = (idx % #options) + 1
        lbl.Text = label .. ": " .. options[idx]
        onChange(idx, options[idx])
    end)
end

-- Build Pages
local combatPage = createPage("Combat")
addToggle(combatPage, "Aimbot (Key: Q)", Config.Aim.Enabled, function(v)
    Config.Aim.Enabled = v
    if not v then State.LockedTarget = nil end
end)
addCycle(combatPage, "Aim Part", { "HumanoidRootPart", "Head" }, 1, function(_, val)
    Config.Aim.TargetPart = val
end)
addToggle(combatPage, "Show FOV Circle", Config.Aim.ShowFOV, function(v)
    Config.Aim.ShowFOV = v
end)
addStepper(combatPage, "Aim FOV", Config.Aim.FOV, 20, 40, 500, "%d", function(v)
    Config.Aim.FOV = v
    FOVCircle.Size = UDim2.fromOffset(v * 2, v * 2)
end)
addStepper(combatPage, "Smoothness", Config.Aim.Smoothness, 0.05, 0.05, 1.0, "%.2f", function(v)
    Config.Aim.Smoothness = v
end)
addToggle(combatPage, "Team Check", Config.Aim.TeamCheck, function(v)
    Config.Aim.TeamCheck = v
end)

local visualsPage = createPage("Visuals")
addToggle(visualsPage, "ESP Enabled", Config.ESP.Enabled, function(v)
    Config.ESP.Enabled = v
end)
addToggle(visualsPage, "Boxes", Config.ESP.Boxes, function(v)
    Config.ESP.Boxes = v
end)
addToggle(visualsPage, "Names", Config.ESP.Names, function(v)
    Config.ESP.Names = v
end)
addToggle(visualsPage, "Health", Config.ESP.Health, function(v)
    Config.ESP.Health = v
end)
addToggle(visualsPage, "Distance", Config.ESP.Distance, function(v)
    Config.ESP.Distance = v
end)
addCycle(visualsPage, "ESP Color", { "Red", "Cyan", "Green", "Yellow", "White" }, Config.ESP.ColorIndex, function(idx)
    Config.ESP.ColorIndex = idx
end)
addStepper(visualsPage, "Max Distance", Config.ESP.MaxDistance, 50, 100, 1000, "%d", function(v)
    Config.ESP.MaxDistance = v
end)

local movePage = createPage("Movement")
addToggle(movePage, "Speed Hack", Config.Move.SpeedEnabled, function(v)
    Config.Move.SpeedEnabled = v
    if not v then
        local _, hum = getChar()
        if hum then hum.WalkSpeed = 16 end
    end
end)
addStepper(movePage, "WalkSpeed", Config.Move.WalkSpeed, 4, 16, 150, "%d", function(v)
    Config.Move.WalkSpeed = v
end)
addToggle(movePage, "Fly", Config.Move.FlyEnabled, function(v)
    Config.Move.FlyEnabled = v
    if not v then
        if State.FlyBV then State.FlyBV:Destroy(); State.FlyBV = nil end
        if State.FlyBG then State.FlyBG:Destroy(); State.FlyBG = nil end
        local _, hum = getChar()
        if hum then hum.PlatformStand = false end
    end
end)
addStepper(movePage, "Fly Speed", Config.Move.FlySpeed, 10, 20, 200, "%d", function(v)
    Config.Move.FlySpeed = v
end)
addToggle(movePage, "Noclip", Config.Move.Noclip, function(v)
    Config.Move.Noclip = v
end)
addToggle(movePage, "Infinite Jump", Config.Move.InfJump, function(v)
    Config.Move.InfJump = v
end)

local zlPage = createPage("Zero Line")
addToggle(zlPage, "NPC / Mob ESP", Config.ZeroLine.NpcESP, function(v)
    Config.ZeroLine.NpcESP = v
end)
addToggle(zlPage, "Loot / Prompt ESP", Config.ZeroLine.PromptESP, function(v)
    Config.ZeroLine.PromptESP = v
end)
addToggle(zlPage, "Auto-Interact Prompts", Config.ZeroLine.AutoPrompt, function(v)
    Config.ZeroLine.AutoPrompt = v
end)
addStepper(zlPage, "Prompt Range", Config.ZeroLine.PromptRange, 2, 6, 30, "%d", function(v)
    Config.ZeroLine.PromptRange = v
end)
addButton(zlPage, "Dump Remotes & Folders (F9)", function()
    print("=== [ZERO LINE] Workspace Folders ===")
    for _, obj in ipairs(Workspace:GetChildren()) do
        if obj:IsA("Folder") or obj:IsA("Model") then
            print("WS:", obj.ClassName, obj.Name)
        end
    end
    print("=== [ZERO LINE] ReplicatedStorage Remotes ===")
    local rs = game:GetService("ReplicatedStorage")
    for _, obj in ipairs(rs:GetDescendants()) do
        if obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction") then
            print("RS:", obj.ClassName, obj:GetFullName())
        end
    end
end)

-- Minimize & Dragging
MinBtn.MouseButton1Click:Connect(function()
    State.Minimized = not State.Minimized
    Body.Visible = not State.Minimized
    Main.Size = State.Minimized and UDim2.fromOffset(320, 38) or UDim2.fromOffset(320, 340)
    MinBtn.Text = State.Minimized and "+" or "-"
end)

local dragging, dragStart, startPos
Header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPos = Main.Position
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
    end
end)

-- ============================================================================
-- Aimbot & ESP Logic
-- ============================================================================
local function getClosestAimTarget()
    local _, _, myRoot = getChar()
    if not myRoot then return nil end
    local center = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)
    local best, bestDist = nil, Config.Aim.FOV

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and not isSameTeam(p) then
            local char, _, root = getChar(p)
            if char and root and (root.Position - myRoot.Position).Magnitude <= Config.Aim.MaxDistance then
                local part = char:FindFirstChild(Config.Aim.TargetPart) or root
                local sp, onScreen = Camera:WorldToViewportPoint(part.Position)
                if onScreen and sp.Z > 0 then
                    local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
                    if d < bestDist then
                        bestDist = d
                        best = p
                    end
                end
            end
        end
    end
    return best
end

local function clearESP(player)
    local entry = State.ESPObjects[player]
    if entry then
        if entry.Box then entry.Box:Destroy() end
        if entry.Billboard then entry.Billboard:Destroy() end
        State.ESPObjects[player] = nil
    end
end

local function updateESP()
    local color = Config.ESP.Colors[Config.ESP.ColorIndex].Color
    local _, _, myRoot = getChar()

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            local char, hum, root = getChar(p)
            local dist = (root and myRoot) and (root.Position - myRoot.Position).Magnitude or 99999
            if Config.ESP.Enabled and char and hum and root and dist <= Config.ESP.MaxDistance then
                local entry = State.ESPObjects[p]
                if not entry or entry.Root ~= root then
                    clearESP(p)

                    local box = Instance.new("BoxHandleAdornment")
                    box.Name = "RH_ESP_Box"
                    box.Adornee = root
                    box.AlwaysOnTop = true
                    box.ZIndex = 5
                    box.Size = Vector3.new(3.2, 5.2, 2.0)
                    box.Transparency = 0.55
                    box.Parent = root

                    local bb = Instance.new("BillboardGui")
                    bb.Name = "RH_ESP_BB"
                    bb.Adornee = root
                    bb.Size = UDim2.fromOffset(160, 36)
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
                    State.ESPObjects[p] = entry
                end

                entry.Box.Visible = Config.ESP.Boxes
                entry.Box.Color3 = color
                entry.Billboard.Enabled = Config.ESP.Names or Config.ESP.Health or Config.ESP.Distance

                local parts = {}
                if Config.ESP.Names then table.insert(parts, p.Name) end
                if Config.ESP.Health then table.insert(parts, string.format("%d HP", math.floor(hum.Health))) end
                if Config.ESP.Distance then table.insert(parts, string.format("%dm", math.floor(dist))) end
                entry.Label.Text = table.concat(parts, " | ")
            else
                clearESP(p)
            end
        end
    end
end

local function clearWorldESP()
    for _, obj in ipairs(State.WorldESPObjects) do
        if obj and obj.Parent then obj:Destroy() end
    end
    table.clear(State.WorldESPObjects)
end

local function updateZeroLine()
    clearWorldESP()
    local _, _, myRoot = getChar()
    if not myRoot then return end

    if Config.ZeroLine.NpcESP then
        for _, model in ipairs(Workspace:GetDescendants()) do
            if model:IsA("Model") and not Players:GetPlayerFromCharacter(model) then
                local hum = model:FindFirstChildOfClass("Humanoid")
                local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
                if hum and root and hum.Health > 0 then
                    local dist = (root.Position - myRoot.Position).Magnitude
                    if dist <= Config.ESP.MaxDistance then
                        local bb = Instance.new("BillboardGui")
                        bb.Adornee = root
                        bb.Size = UDim2.fromOffset(140, 30)
                        bb.StudsOffset = Vector3.new(0, 3, 0)
                        bb.AlwaysOnTop = true
                        bb.Parent = root

                        local lbl = Instance.new("TextLabel")
                        lbl.Size = UDim2.fromScale(1, 1)
                        lbl.BackgroundTransparency = 1
                        lbl.Text = string.format("[NPC] %s | %d HP | %dm", model.Name, math.floor(hum.Health), math.floor(dist))
                        lbl.TextColor3 = Color3.fromRGB(255, 185, 70)
                        lbl.TextStrokeTransparency = 0.25
                        lbl.Font = Enum.Font.GothamBold
                        lbl.TextSize = 11
                        lbl.Parent = bb

                        table.insert(State.WorldESPObjects, bb)
                    end
                end
            end
        end
    end

    if Config.ZeroLine.PromptESP or Config.ZeroLine.AutoPrompt then
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("ProximityPrompt") and obj.Enabled then
                local part = obj.Parent and obj.Parent:IsA("BasePart") and obj.Parent or obj:FindFirstAncestorWhichIsA("BasePart")
                if part then
                    local dist = (part.Position - myRoot.Position).Magnitude
                    if Config.ZeroLine.AutoPrompt and dist <= Config.ZeroLine.PromptRange and type(fireproximityprompt) == "function" then
                        pcall(fireproximityprompt, obj)
                    end
                    if Config.ZeroLine.PromptESP and dist <= Config.ESP.MaxDistance then
                        local bb = Instance.new("BillboardGui")
                        bb.Adornee = part
                        bb.Size = UDim2.fromOffset(140, 26)
                        bb.StudsOffset = Vector3.new(0, 2, 0)
                        bb.AlwaysOnTop = true
                        bb.Parent = part

                        local lbl = Instance.new("TextLabel")
                        lbl.Size = UDim2.fromScale(1, 1)
                        lbl.BackgroundTransparency = 1
                        lbl.Text = string.format("[%s] %dm", (obj.ObjectText ~= "" and obj.ObjectText or obj.Parent.Name), math.floor(dist))
                        lbl.TextColor3 = Color3.fromRGB(90, 235, 255)
                        lbl.TextStrokeTransparency = 0.25
                        lbl.Font = Enum.Font.GothamBold
                        lbl.TextSize = 11
                        lbl.Parent = bb

                        table.insert(State.WorldESPObjects, bb)
                    end
                end
            end
        end
    end
end

-- ============================================================================
-- Input & Loops
-- ============================================================================
UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.Zero or input.KeyCode == Enum.KeyCode.KeypadZero then
        Main.Visible = not Main.Visible
    elseif input.KeyCode == Enum.KeyCode.Q then
        Config.Aim.Enabled = not Config.Aim.Enabled
        if not Config.Aim.Enabled then State.LockedTarget = nil end
    elseif input.KeyCode == Enum.KeyCode.Space and Config.Move.InfJump then
        local _, hum = getChar()
        if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

Players.PlayerRemoving:Connect(clearESP)

RunService.RenderStepped:Connect(function()
    FOVCircle.Visible = Config.Aim.Enabled and Config.Aim.ShowFOV
    if Config.Aim.Enabled then
        local target = State.LockedTarget
        if not target or not getChar(target) or isSameTeam(target) then
            target = getClosestAimTarget()
            State.LockedTarget = target
        end
        if target then
            local char, _, root = getChar(target)
            local part = char and (char:FindFirstChild(Config.Aim.TargetPart) or root)
            if part then
                local desired = CFrame.lookAt(Camera.CFrame.Position, part.Position)
                Camera.CFrame = Camera.CFrame:Lerp(desired, Config.Aim.Smoothness)
            end
        end
    end
    updateESP()
end)

task.spawn(function()
    while Gui.Parent do
        if Config.ZeroLine.NpcESP or Config.ZeroLine.PromptESP or Config.ZeroLine.AutoPrompt then
            updateZeroLine()
        elseif #State.WorldESPObjects > 0 then
            clearWorldESP()
        end
        task.wait(0.35)
    end
end)

RunService.Stepped:Connect(function()
    local char, hum, root = getChar()
    if hum and Config.Move.SpeedEnabled then
        hum.WalkSpeed = Config.Move.WalkSpeed
    end
    if Config.Move.Noclip and char then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then part.CanCollide = false end
        end
    end
    if Config.Move.FlyEnabled and hum and root then
        if not State.FlyBV or State.FlyBV.Parent ~= root then
            if State.FlyBV then State.FlyBV:Destroy() end
            if State.FlyBG then State.FlyBG:Destroy() end
            hum.PlatformStand = true
            State.FlyBG = Instance.new("BodyGyro")
            State.FlyBG.P = 9e4
            State.FlyBG.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
            State.FlyBG.Parent = root
            State.FlyBV = Instance.new("BodyVelocity")
            State.FlyBV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
            State.FlyBV.Parent = root
        end
        local move = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += Camera.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then move -= Camera.CFrame.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then move -= Camera.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += Camera.CFrame.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.yAxis end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then move -= Vector3.yAxis end
        State.FlyBV.Velocity = move.Magnitude > 0 and (move.Unit * Config.Move.FlySpeed) or Vector3.zero
        State.FlyBG.CFrame = Camera.CFrame
    end
end)

print("[REBASE HUB] Loaded. RightShift=Toggle UI, '-'=Minimize, Q=Aimbot.")
