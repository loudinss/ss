--[=[
    TSB (The Strongest Battlegrounds) — Combat Script v2 (Luau)
    Architecture: Single-file client script using standard Roblox services + ScreenGui HUD.
    Note: Auto-Block AnimationIds are build-dependent and left empty by default;
          use AnimLogger (L) in-game to capture current attack AnimationIds.
]=]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local VirtualInputManager = game:GetService("VirtualInputManager")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera

-- ============================================================================
-- Config
-- ============================================================================
local Config = {
    Keys = {
        LockOn = Enum.KeyCode.Q,
        ESP = Enum.KeyCode.RightAlt,
        Speed = Enum.KeyCode.V,
        AutoBlock = Enum.KeyCode.B,
        AnimLogger = Enum.KeyCode.L,
        BehindTarget = Enum.KeyCode.T,
    },

    LockOn = {
        Enabled = false,
        TargetPart = "HumanoidRootPart",
        MaxDistance = 150,
        FOV = 250,
        Smoothness = 0.25,
        Prediction = 0.0, -- uncalibrated; tune for ping/velocity
    },

    ESP = {
        Enabled = true,
        MaxDistance = 300,
        ShowHealth = true,
        ShowDistance = true,
        Color = Color3.fromRGB(255, 65, 65),
    },

    Movement = {
        SpeedEnabled = false,
        WalkSpeed = 32,
        DefaultWalkSpeed = 16,
    },

    AutoBlock = {
        Enabled = false,
        Range = 18,
        BlockDuration = 0.35,
        -- Add verified enemy attack AnimationIds here: ["rbxassetid://123456"] = true
        AttackAnimationIds = {},
    },

    AnimLoggerEnabled = false,
}

-- ============================================================================
-- State
-- ============================================================================
local State = {
    LockedTarget = nil,
    IsBlocking = false,
    Connections = {},
    ESPObjects = {},
}

local function addConnection(conn)
    table.insert(State.Connections, conn)
    return conn
end

-- ============================================================================
-- Minimal HUD (CoreGui with PlayerGui fallback)
-- ============================================================================
local HudLabel = nil

local function createHUD()
    local parent = CoreGui
    local ok = pcall(function()
        local _ = parent.Name
    end)
    if not ok then
        parent = LocalPlayer:WaitForChild("PlayerGui")
    end

    local old = parent:FindFirstChild("TSB_Combat_HUD")
    if old then
        old:Destroy()
    end

    local gui = Instance.new("ScreenGui")
    gui.Name = "TSB_Combat_HUD"
    gui.ResetOnSpawn = false
    gui.Parent = parent

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromOffset(360, 26)
    label.Position = UDim2.new(0.5, -180, 0, 10)
    label.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
    label.BackgroundTransparency = 0.35
    label.TextColor3 = Color3.fromRGB(235, 235, 240)
    label.Font = Enum.Font.Code
    label.TextSize = 13
    label.Text = ""
    label.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 6)
    corner.Parent = label

    HudLabel = label
end

local function updateHUD()
    if not HudLabel then return end
    HudLabel.Text = string.format(
        "Q Lock:%s | Alt ESP:%s | V Spd:%s | B Blk:%s | L Log:%s",
        Config.LockOn.Enabled and "ON" or "OFF",
        Config.ESP.Enabled and "ON" or "OFF",
        Config.Movement.SpeedEnabled and "ON" or "OFF",
        Config.AutoBlock.Enabled and "ON" or "OFF",
        Config.AnimLoggerEnabled and "ON" or "OFF"
    )
end

-- ============================================================================
-- Character & Target Helpers
-- ============================================================================
local function getCharacterParts(player)
    if not player or not player.Character then
        return nil, nil, nil
    end
    local char = player.Character
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not hum or not root or hum.Health <= 0 then
        return nil, nil, nil
    end
    return char, hum, root
end

local function isValidTarget(player)
    if player == LocalPlayer then
        return false
    end
    local _, hum, root = getCharacterParts(player)
    local _, _, myRoot = getCharacterParts(LocalPlayer)
    if not hum or not root or not myRoot then
        return false
    end
    return (root.Position - myRoot.Position).Magnitude <= Config.LockOn.MaxDistance
end

local function getClosestTargetToCursor()
    local bestPlayer = nil
    local bestDist = Config.LockOn.FOV
    local screenCenter = Vector2.new(Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2)

    for _, player in ipairs(Players:GetPlayers()) do
        if isValidTarget(player) then
            local char = player.Character
            local part = char:FindFirstChild(Config.LockOn.TargetPart) or char:FindFirstChild("HumanoidRootPart")
            if part then
                local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
                if onScreen and screenPos.Z > 0 then
                    local dist2D = (Vector2.new(screenPos.X, screenPos.Y) - screenCenter).Magnitude
                    if dist2D < bestDist then
                        bestDist = dist2D
                        bestPlayer = player
                    end
                end
            end
        end
    end

    return bestPlayer
end

-- ============================================================================
-- Camlock / Lock-On
-- ============================================================================
local function updateLockOn()
    if not Config.LockOn.Enabled then
        State.LockedTarget = nil
        return
    end

    if not State.LockedTarget or not isValidTarget(State.LockedTarget) then
        State.LockedTarget = getClosestTargetToCursor()
        if not State.LockedTarget then
            return
        end
    end

    local char = State.LockedTarget.Character
    local part = char:FindFirstChild(Config.LockOn.TargetPart) or char:FindFirstChild("HumanoidRootPart")
    if not part then return end

    local targetPos = part.Position + (part.AssemblyLinearVelocity * Config.LockOn.Prediction)
    local desiredCFrame = CFrame.lookAt(Camera.CFrame.Position, targetPos)
    Camera.CFrame = Camera.CFrame:Lerp(desiredCFrame, math.clamp(Config.LockOn.Smoothness, 0.01, 1))
end

-- ============================================================================
-- ESP
-- ============================================================================
local function removeESP(player)
    local entry = State.ESPObjects[player]
    if entry then
        if entry.Highlight then entry.Highlight:Destroy() end
        if entry.Billboard then entry.Billboard:Destroy() end
        State.ESPObjects[player] = nil
    end
end

local function ensureESP(player)
    if player == LocalPlayer then return end
    local char, hum, root = getCharacterParts(player)
    local _, _, myRoot = getCharacterParts(LocalPlayer)
    if not char or not hum or not root or not myRoot then
        removeESP(player)
        return
    end

    local dist = (root.Position - myRoot.Position).Magnitude
    if not Config.ESP.Enabled or dist > Config.ESP.MaxDistance then
        removeESP(player)
        return
    end

    local entry = State.ESPObjects[player]
    if not entry or entry.Character ~= char then
        removeESP(player)

        local hl = Instance.new("Highlight")
        hl.Name = "TSB_ESP_HL"
        hl.FillColor = Config.ESP.Color
        hl.OutlineColor = Color3.new(1, 1, 1)
        hl.FillTransparency = 0.65
        hl.OutlineTransparency = 0.2
        hl.Adornee = char
        hl.Parent = char

        local bb = Instance.new("BillboardGui")
        bb.Name = "TSB_ESP_BB"
        bb.Adornee = root
        bb.Size = UDim2.fromOffset(140, 40)
        bb.StudsOffset = Vector3.new(0, 3.2, 0)
        bb.AlwaysOnTop = true
        bb.Parent = char

        local label = Instance.new("TextLabel")
        label.Size = UDim2.fromScale(1, 1)
        label.BackgroundTransparency = 1
        label.TextColor3 = Color3.new(1, 1, 1)
        label.TextStrokeTransparency = 0.3
        label.Font = Enum.Font.GothamBold
        label.TextSize = 12
        label.Parent = bb

        entry = {
            Character = char,
            Highlight = hl,
            Billboard = bb,
            Label = label,
        }
        State.ESPObjects[player] = entry
    end

    local parts = { player.Name }
    if Config.ESP.ShowHealth then
        table.insert(parts, string.format("HP: %d/%d", math.floor(hum.Health), math.floor(hum.MaxHealth)))
    end
    if Config.ESP.ShowDistance then
        table.insert(parts, string.format("[%dm]", math.floor(dist)))
    end
    entry.Label.Text = table.concat(parts, " | ")
end

-- ============================================================================
-- Movement & Teleport Behind
-- ============================================================================
local function updateMovement()
    local _, hum = getCharacterParts(LocalPlayer)
    if not hum then return end

    if Config.Movement.SpeedEnabled then
        hum.WalkSpeed = Config.Movement.WalkSpeed
    elseif hum.WalkSpeed == Config.Movement.WalkSpeed then
        hum.WalkSpeed = Config.Movement.DefaultWalkSpeed
    end
end

local function teleportBehindTarget()
    local target = State.LockedTarget or getClosestTargetToCursor()
    if not target then return end

    local _, _, targetRoot = getCharacterParts(target)
    local _, _, myRoot = getCharacterParts(LocalPlayer)
    if not targetRoot or not myRoot then return end

    local behindCFrame = targetRoot.CFrame * CFrame.new(0, 0, 4)
    myRoot.CFrame = CFrame.lookAt(behindCFrame.Position, targetRoot.Position)
end

-- ============================================================================
-- Auto-Block & Animation Logger
-- ============================================================================
local function triggerBlock()
    if State.IsBlocking then return end
    State.IsBlocking = true

    VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.F, false, game)
    task.delay(Config.AutoBlock.BlockDuration, function()
        VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.F, false, game)
        State.IsBlocking = false
    end)
end

local function checkAutoBlockAndLogger()
    if not Config.AutoBlock.Enabled and not Config.AnimLoggerEnabled then
        return
    end

    local _, _, myRoot = getCharacterParts(LocalPlayer)
    if not myRoot then return end

    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local _, hum, root = getCharacterParts(player)
            if hum and root then
                local dist = (root.Position - myRoot.Position).Magnitude
                if dist <= Config.AutoBlock.Range then
                    local animator = hum:FindFirstChildOfClass("Animator")
                    if animator then
                        for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
                            local animId = track.Animation and track.Animation.AnimationId
                            if animId then
                                if Config.AnimLoggerEnabled then
                                    print(string.format("[TSB AnimLogger] %s | %s (dist: %.1f)", player.Name, animId, dist))
                                end
                                if Config.AutoBlock.Enabled and Config.AutoBlock.AttackAnimationIds[animId] then
                                    triggerBlock()
                                    return
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

-- ============================================================================
-- Input & Lifecycle
-- ============================================================================
addConnection(UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end

    if input.KeyCode == Config.Keys.LockOn then
        Config.LockOn.Enabled = not Config.LockOn.Enabled
        if not Config.LockOn.Enabled then
            State.LockedTarget = nil
        end
    elseif input.KeyCode == Config.Keys.ESP then
        Config.ESP.Enabled = not Config.ESP.Enabled
    elseif input.KeyCode == Config.Keys.Speed then
        Config.Movement.SpeedEnabled = not Config.Movement.SpeedEnabled
    elseif input.KeyCode == Config.Keys.AutoBlock then
        Config.AutoBlock.Enabled = not Config.AutoBlock.Enabled
    elseif input.KeyCode == Config.Keys.AnimLogger then
        Config.AnimLoggerEnabled = not Config.AnimLoggerEnabled
    elseif input.KeyCode == Config.Keys.BehindTarget then
        teleportBehindTarget()
    end

    updateHUD()
end))

addConnection(Players.PlayerRemoving:Connect(function(player)
    if State.LockedTarget == player then
        State.LockedTarget = nil
    end
    removeESP(player)
end))

createHUD()
updateHUD()

addConnection(RunService.RenderStepped:Connect(function()
    updateLockOn()
    updateMovement()
    checkAutoBlockAndLogger()

    for _, player in ipairs(Players:GetPlayers()) do
        ensureESP(player)
    end
end))

print("[TSB] Combat script v2 loaded.")
