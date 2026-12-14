local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

local State = {
    Speed = false,
    InfJump = false,
    Noclip = false,
    ESP = false,
    WalkSpeed = 32,
}

local ESPCache = {}

local function getChar()
    local char = LocalPlayer.Character
    if not char then return nil, nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    return char, hum
end

local function clearESP(player)
    if ESPCache[player] then
        ESPCache[player]:Destroy()
        ESPCache[player] = nil
    end
end

local function updateESP()
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local char = player.Character
            if State.ESP and char and char:FindFirstChild("HumanoidRootPart") then
                if not ESPCache[player] or ESPCache[player].Parent ~= char then
                    clearESP(player)
                    local hl = Instance.new("Highlight")
                    hl.FillColor = Color3.fromRGB(255, 65, 65)
                    hl.FillTransparency = 0.65
                    hl.OutlineColor = Color3.new(1, 1, 1)
                    hl.Adornee = char
                    hl.Parent = char
                    ESPCache[player] = hl
                end
            else
                clearESP(player)
            end
        end
    end
end

UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    if input.KeyCode == Enum.KeyCode.V then
        State.Speed = not State.Speed
        print("[UNI] Speed:", State.Speed)
    elseif input.KeyCode == Enum.KeyCode.K then
        State.InfJump = not State.InfJump
        print("[UNI] InfJump:", State.InfJump)
    elseif input.KeyCode == Enum.KeyCode.N then
        State.Noclip = not State.Noclip
        print("[UNI] Noclip:", State.Noclip)
    elseif input.KeyCode == Enum.KeyCode.RightAlt then
        State.ESP = not State.ESP
        print("[UNI] ESP:", State.ESP)
    elseif input.KeyCode == Enum.KeyCode.Space and State.InfJump then
        local _, hum = getChar()
        if hum then
            hum:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end
end)

Players.PlayerRemoving:Connect(clearESP)

RunService.Stepped:Connect(function()
    local char, hum = getChar()
    if hum then
        hum.WalkSpeed = State.Speed and State.WalkSpeed or 16
    end
    if State.Noclip and char then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = false
            end
        end
    end
    updateESP()
end)

print("[UNI] Loaded: V=Speed | K=InfJump | N=Noclip | RightAlt=ESP")
