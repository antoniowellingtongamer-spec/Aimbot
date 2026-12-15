--// Blox Fruits Multi-Tool - Painel completo
--// Executor alvo: Delta
--// v4: painel expandido, sem FOV circle, Aimbot + Face Target + Auto Combat + ESP + FPS Booster
--// GATES/INCERTEZAS:
--//   - Auto Combat usa mouse1click() simulado — não confirma hit server-side, só simula o clique físico
--//   - Face Target é hipótese pra resolver "perde mira ao atacar", não confirmada
--//   - ESP box usa bounding box geométrico, não hitbox real do jogo
--//   - NÃO testado em jogo (sem acesso ao Roblox/Delta nesta sessão)

----------------------------------------------------------------
-- CONFIG (ordem da lista = ordem no painel; reordene aqui se quiser)
----------------------------------------------------------------
local Features = {
    { id = "Aimbot",     name = "Aimbot",       enabled = false, key = Enum.KeyCode.RightAlt },
    { id = "FaceTarget", name = "Face Target",  enabled = false, key = Enum.KeyCode.F },
    { id = "AutoCombat", name = "Auto Combat",  enabled = false, key = Enum.KeyCode.G },
    { id = "ESP",        name = "ESP",          enabled = false, key = Enum.KeyCode.H },
    { id = "Booster",    name = "FPS Booster",  enabled = false, key = Enum.KeyCode.J },
}

local Settings = {
    FOVRadius       = 120,
    MaxDistance     = 300,
    AimPart         = "Head",
    InstantSnap     = true,
    AttackRange     = 15,
    ComboInterval   = 0.3,
    TargetDeadHumanoids = false,
}

----------------------------------------------------------------
-- SERVICES
----------------------------------------------------------------
local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local CoreGuiService    = game:GetService("CoreGui")
local Lighting          = game:GetService("Lighting")
local Camera            = workspace.CurrentCamera
local LocalPlayer       = Players.LocalPlayer

local connections = {}
local destroyed = false
local currentTarget = nil
local awaitingKeybindFor = nil

local featureById = {}
for _, f in ipairs(Features) do featureById[f.id] = f end

----------------------------------------------------------------
-- HELPERS DE ALVO
----------------------------------------------------------------
local function isAlive(player)
    local char = player.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return false end
    if hum.Health <= 0 and not Settings.TargetDeadHumanoids then return false end
    return true
end

local function getAimPart(player)
    local char = player.Character
    if not char then return nil end
    return char:FindFirstChild(Settings.AimPart) or char:FindFirstChild("HumanoidRootPart")
end

local function myRootPart()
    local char = LocalPlayer.Character
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function targetValid(player)
    if not player or not player.Parent or player == LocalPlayer then return false end
    if not isAlive(player) then return false end
    local part = getAimPart(player)
    if not part then return false end
    local myRoot = myRootPart()
    if not myRoot then return false end
    if (myRoot.Position - part.Position).Magnitude > Settings.MaxDistance then return false end
    local _, onScreen = Camera:WorldToViewportPoint(part.Position)
    return onScreen
end

local function getClosestTarget()
    local best, bestDist = nil, Settings.MaxDistance
    local myRoot = myRootPart()
    if not myRoot then return nil end
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and isAlive(player) then
            local part = getAimPart(player)
            if part then
                local dist = (myRoot.Position - part.Position).Magnitude
                if dist <= bestDist then
                    local _, onScreen = Camera:WorldToViewportPoint(part.Position)
                    if onScreen then
                        bestDist = dist
                        best = player
                    end
                end
            end
        end
    end
    return best
end

----------------------------------------------------------------
-- GUI - PAINEL PRINCIPAL
----------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "BFToolGui"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = (gethui and gethui()) or CoreGuiService

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.new(0, 220, 0, 36 + (#Features * 38) + 10)
panel.Position = UDim2.new(0, 20, 0.5, -((36 + (#Features * 38) + 10) / 2))
panel.BackgroundColor3 = Color3.fromRGB(24, 24, 24)
panel.BorderSizePixel = 0
panel.Parent = gui

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 10)
panelCorner.Parent = panel

local titleBar = Instance.new("Frame")
titleBar.Name = "TitleBar"
titleBar.Size = UDim2.new(1, 0, 0, 32)
titleBar.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
titleBar.BorderSizePixel = 0
titleBar.Parent = panel

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 10)
titleCorner.Parent = titleBar

local titleFix = Instance.new("Frame")
titleFix.Size = UDim2.new(1, 0, 0, 10)
titleFix.Position = UDim2.new(0, 0, 1, -10)
titleFix.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
titleFix.BorderSizePixel = 0
titleFix.Parent = titleBar

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -40, 1, 0)
titleLabel.Position = UDim2.new(0, 10, 0, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = Enum.Font.GothamBold
titleLabel.TextSize = 15
titleLabel.TextColor3 = Color3.fromRGB(230, 230, 230)
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Text = "BF Tool"
titleLabel.Parent = titleBar

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.new(0, 24, 0, 24)
closeButton.Position = UDim2.new(1, -30, 0, 4)
closeButton.BackgroundColor3 = Color3.fromRGB(60, 20, 20)
closeButton.BorderSizePixel = 0
closeButton.Font = Enum.Font.GothamBold
closeButton.TextSize = 15
closeButton.Text = "X"
closeButton.TextColor3 = Color3.fromRGB(255, 255, 255)
closeButton.Parent = titleBar

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeButton

local listHolder = Instance.new("Frame")
listHolder.Name = "List"
listHolder.Size = UDim2.new(1, -10, 1, -42)
listHolder.Position = UDim2.new(0, 5, 0, 36)
listHolder.BackgroundTransparency = 1
listHolder.Parent = panel

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 4)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = listHolder

local rowRefs = {}

for i, feature in ipairs(Features) do
    local row = Instance.new("Frame")
    row.Name = feature.id .. "Row"
    row.Size = UDim2.new(1, 0, 0, 34)
    row.LayoutOrder = i
    row.BackgroundColor3 = Color3.fromRGB(32, 32, 32)
    row.BorderSizePixel = 0
    row.Parent = listHolder

    local rowCorner = Instance.new("UICorner")
    rowCorner.CornerRadius = UDim.new(0, 6)
    rowCorner.Parent = row

    local nameLabel = Instance.new("TextLabel")
    nameLabel.Size = UDim2.new(0, 100, 1, 0)
    nameLabel.Position = UDim2.new(0, 8, 0, 0)
    nameLabel.BackgroundTransparency = 1
    nameLabel.Font = Enum.Font.Gotham
    nameLabel.TextSize = 13
    nameLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
    nameLabel.TextXAlignment = Enum.TextXAlignment.Left
    nameLabel.Text = feature.name
    nameLabel.Parent = row

    local keyButton = Instance.new("TextButton")
    keyButton.Size = UDim2.new(0, 50, 0, 24)
    keyButton.Position = UDim2.new(1, -130, 0.5, -12)
    keyButton.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    keyButton.BorderSizePixel = 0
    keyButton.Font = Enum.Font.Gotham
    keyButton.TextSize = 11
    keyButton.TextColor3 = Color3.fromRGB(200, 200, 200)
    keyButton.Text = feature.key.Name
    keyButton.Parent = row

    local keyCorner = Instance.new("UICorner")
    keyCorner.CornerRadius = UDim.new(0, 5)
    keyCorner.Parent = keyButton

    local toggleButton = Instance.new("TextButton")
    toggleButton.Size = UDim2.new(0, 60, 0, 24)
    toggleButton.Position = UDim2.new(1, -65, 0.5, -12)
    toggleButton.BackgroundColor3 = Color3.fromRGB(60, 20, 20)
    toggleButton.BorderSizePixel = 0
    toggleButton.Font = Enum.Font.GothamBold
    toggleButton.TextSize = 12
    toggleButton.TextColor3 = Color3.fromRGB(255, 120, 120)
    toggleButton.Text = "OFF"
    toggleButton.Parent = row

    local toggleCorner = Instance.new("UICorner")
    toggleCorner.CornerRadius = UDim.new(0, 5)
    toggleCorner.Parent = toggleButton

    rowRefs[feature.id] = { toggle = toggleButton, keyBtn = keyButton }

    keyButton.MouseButton1Click:Connect(function()
        awaitingKeybindFor = feature.id
        keyButton.Text = "..."
    end)

    toggleButton.MouseButton1Click:Connect(function()
        feature.enabled = not feature.enabled
        if feature.id == "Aimbot" and not feature.enabled then
            currentTarget = nil
        end
        toggleButton.Text = feature.enabled and "ON" or "OFF"
        toggleButton.BackgroundColor3 = feature.enabled and Color3.fromRGB(20, 60, 25) or Color3.fromRGB(60, 20, 20)
        toggleButton.TextColor3 = feature.enabled and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 120, 120)
    end)
end

do
    local dragging = false
    local dragStart, startPos
    table.insert(connections, titleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = panel.Position
            local changedConn
            changedConn = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                    if changedConn then changedConn:Disconnect() end
                end
            end)
        end
    end))
    table.insert(connections, UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
                                        startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end))
end

----------------------------------------------------------------
-- KEYBIND HANDLER + TOGGLE POR TECLA
----------------------------------------------------------------
table.insert(connections, UserInputService.InputBegan:Connect(function(input, gpe)
    if destroyed then return end

    if awaitingKeybindFor then
        if input.UserInputType == Enum.UserInputType.Keyboard then
            local feature = featureById[awaitingKeybindFor]
            feature.key = input.KeyCode
            rowRefs[feature.id].keyBtn.Text = input.KeyCode.Name
            awaitingKeybindFor = nil
        end
        return
    end

    if gpe then return end
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end

    for _, feature in ipairs(Features) do
        if input.KeyCode == feature.key then
            feature.enabled = not feature.enabled
            if feature.id == "Aimbot" and not feature.enabled then
                currentTarget = nil
            end
            local refs = rowRefs[feature.id]
            refs.toggle.Text = feature.enabled and "ON" or "OFF"
            refs.toggle.BackgroundColor3 = feature.enabled and Color3.fromRGB(20, 60, 25) or Color3.fromRGB(60, 20, 20)
            refs.toggle.TextColor3 = feature.enabled and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 120, 120)
        end
    end
end))

----------------------------------------------------------------
-- AIMBOT + FACE TARGET (RenderStep)
----------------------------------------------------------------
RunService:BindToRenderStep("BFAimbotStep", Enum.RenderPriority.Camera.Value + 1, function()
    if destroyed then return end
    if not featureById.Aimbot.enabled then
        currentTarget = nil
        return
    end

    if not targetValid(currentTarget) then
        currentTarget = getClosestTarget()
    end
    if not currentTarget then return end

    local part = getAimPart(currentTarget)
    if not part then return end

    local camCFrame = Camera.CFrame
    Camera.CFrame = CFrame.new(camCFrame.Position, part.Position)

    if featureById.FaceTarget.enabled then
        local myRoot = myRootPart()
        if myRoot then
            local flatTarget = Vector3.new(part.Position.X, myRoot.Position.Y, part.Position.Z)
            myRoot.CFrame = CFrame.new(myRoot.Position, flatTarget)
        end
    end
end)

----------------------------------------------------------------
-- AUTO COMBAT (simula clique, não garante hit server-side)
----------------------------------------------------------------
task.spawn(function()
    while not destroyed do
        task.wait(Settings.ComboInterval)
        if featureById.AutoCombat.enabled and currentTarget and targetValid(currentTarget) then
            local myRoot = myRootPart()
            local part = getAimPart(currentTarget)
            if myRoot and part and (myRoot.Position - part.Position).Magnitude <= Settings.AttackRange then
                pcall(function()
                    if mouse1click then
                        mouse1click()
                    elseif mouse1press and mouse1release then
                        mouse1press()
                        task.wait(0.05)
                        mouse1release()
                    end
                end)
            end
        end
    end
end)

----------------------------------------------------------------
-- ESP (box + nome/vida via Drawing)
----------------------------------------------------------------
local espObjects = {}

local function createEspFor(player)
    local box = Drawing.new("Square")
    box.Thickness = 1
    box.Color = Color3.fromRGB(255, 50, 50)
    box.Filled = false
    box.Visible = false

    local nameText = Drawing.new("Text")
    nameText.Size = 14
    nameText.Center = true
    nameText.Outline = true
    nameText.Color = Color3.fromRGB(255, 255, 255)
    nameText.Visible = false

    espObjects[player] = { box = box, nameText = nameText }
end

local function removeEspFor(player)
    local objs = espObjects[player]
    if objs then
        pcall(function() objs.box:Remove() end)
        pcall(function() objs.nameText:Remove() end)
        espObjects[player] = nil
    end
end

for _, player in ipairs(Players:GetPlayers()) do
    if player ~= LocalPlayer then createEspFor(player) end
end
table.insert(connections, Players.PlayerAdded:Connect(function(player)
    if player ~= LocalPlayer then createEspFor(player) end
end))
table.insert(connections, Players.PlayerRemoving:Connect(function(player)
    removeEspFor(player)
end))

RunService:BindToRenderStep("BFEspStep", Enum.RenderPriority.Last.Value, function()
    if destroyed then return end
    local on = featureById.ESP.enabled

    for player, objs in pairs(espObjects) do
        if not on then
            objs.box.Visible = false
            objs.nameText.Visible = false
        else
            local char = player.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if char and hum and hum.Health > 0 then
                local ok, cframe, size = pcall(function() return char:GetBoundingBox() end)
                if ok and cframe then
                    local corners = {}
                    local halfSize = size / 2
                    for _, signs in ipairs({
                        {1,1,1}, {1,1,-1}, {1,-1,1}, {1,-1,-1},
                        {-1,1,1}, {-1,1,-1}, {-1,-1,1}, {-1,-1,-1},
                    }) do
                        local offset = Vector3.new(halfSize.X*signs[1], halfSize.Y*signs[2], halfSize.Z*signs[3])
                        table.insert(corners, cframe.Position + (cframe.Rotation * offset))
                    end

                    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
                    local anyOnScreen = false
                    for _, corner in ipairs(corners) do
                        local screenPos, onScreen = Camera:WorldToViewportPoint(corner)
                        if onScreen then anyOnScreen = true end
                        minX = math.min(minX, screenPos.X)
                        minY = math.min(minY, screenPos.Y)
                        maxX = math.max(maxX, screenPos.X)
                        maxY = math.max(maxY, screenPos.Y)
                    end

                    if anyOnScreen then
                        objs.box.Position = Vector2.new(minX, minY)
                        objs.box.Size = Vector2.new(maxX - minX, maxY - minY)
                        objs.box.Visible = true

                        objs.nameText.Position = Vector2.new((minX + maxX) / 2, minY - 16)
                        objs.nameText.Text = string.format("%s [%d/%d]", player.Name, math.floor(hum.Health), math.floor(hum.MaxHealth))
                        objs.nameText.Visible = true
                    else
                        objs.box.Visible = false
                        objs.nameText.Visible = false
                    end
                end
            else
                objs.box.Visible = false
                objs.nameText.Visible = false
            end
        end
    end
end)

----------------------------------------------------------------
-- FPS BOOSTER (desliga partículas/efeitos pesados, restaura ao desligar)
----------------------------------------------------------------
local boosterOriginalStates = {}
local boosterApplied = false

local function applyBooster()
    if boosterApplied then return end
    boosterApplied = true
    boosterOriginalStates = {}

    for _, effectClass in ipairs({"BloomEffect", "ColorCorrectionEffect", "DepthOfFieldEffect", "SunRaysEffect", "BlurEffect"}) do
        for _, obj in ipairs(Lighting:GetChildren()) do
            if obj:IsA(effectClass) then
                table.insert(boosterOriginalStates, {obj = obj, prop = "Enabled", value = obj.Enabled})
                obj.Enabled = false
            end
        end
    end

    pcall(function()
        table.insert(boosterOriginalStates, {obj = Lighting, prop = "GlobalShadows", value = Lighting.GlobalShadows})
        Lighting.GlobalShadows = false
    end)

    if workspace:FindFirstChild("Terrain") then
        pcall(function()
            table.insert(boosterOriginalStates, {obj = workspace.Terrain, prop = "Decoration", value = workspace.Terrain.Decoration})
            workspace.Terrain.Decoration = false
        end)
    end

    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Beam") or obj:IsA("Smoke") or obj:IsA("Fire") then
            local ok, currentEnabled = pcall(function() return obj.Enabled end)
            if ok then
                table.insert(boosterOriginalStates, {obj = obj, prop = "Enabled", value = currentEnabled})
                obj.Enabled = false
            end
        end
    end

    pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
    end)
end

local function revertBooster()
    if not boosterApplied then return end
    boosterApplied = false
    for _, entry in ipairs(boosterOriginalStates) do
        pcall(function() entry.obj[entry.prop] = entry.value end)
    end
    boosterOriginalStates = {}
    pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Automatic
    end)
end

task.spawn(function()
    while not destroyed do
        task.wait(1)
        if featureById.Booster.enabled and not boosterApplied then
            applyBooster()
        elseif (not featureById.Booster.enabled) and boosterApplied then
            revertBooster()
        end
    end
end)

----------------------------------------------------------------
-- CLEANUP (X)
----------------------------------------------------------------
local function destroyEverything()
    if destroyed then return end
    destroyed = true

    pcall(function() RunService:UnbindFromRenderStep("BFAimbotStep") end)
    pcall(function() RunService:UnbindFromRenderStep("BFEspStep") end)

    for _, conn in ipairs(connections) do
        pcall(function() conn:Disconnect() end)
    end

    for player, _ in pairs(espObjects) do removeEspFor(player) end

    revertBooster()

    pcall(function() gui:Destroy() end)
end

closeButton.MouseButton1Click:Connect(destroyEverything)

getgenv().BFTool = { Features = Features, Settings = Settings }
