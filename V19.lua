-- PynyxDLC V18 | Full Stabilized Roblox Luau Script (Studio + Mobile Safe)

if type(getgenv) == "function" and type(getgenv().PynyxDLC_Cleanup) == "function" then
    pcall(getgenv().PynyxDLC_Cleanup)
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local Camera = workspace.CurrentCamera

local Config = {
    Brand = "PynyxDLC",
    Version = "V18",
    EspInterval = 0.015,
    BaseMenuSize = Vector2.new(330, 340),
    ESP = {
        Master = true,
        Players = true,
        NPCs = true,
        Boxes = true,
        Tracers = true,
        Names = true,
        HealthText = true,
        Skeletons = true,
        MaxDistance = 500,
    },
    Aimbot = {
        Enabled = true,
        Players = true,
        NPCs = true,
        WallCheck = true,
        TargetBone = "Head",
        Priority = "FOV",
        FOV = 120,
        ShowFOV = true,
        Smoothness = 0.22,
        MaxDistance = 400,
    },
}

local State = {
    IsRunning = true,
    MenuOpen = false,
    ActiveTab = "VISUALS",
    FpsAccum = 0,
    FpsFrames = 0,
    FpsValue = 60,
    EspAccum = 0,
    Visuals = {},
    TargetCache = {}, -- [Model] = { model = Model, name = string, isNpc = boolean, root = BasePart, hum = Humanoid }
    Connections = {},
    ActiveTweens = {},
    LocalCharacter = nil,
    LocalRoot = nil,
}

local function track(conn)
    if conn then
        table.insert(State.Connections, conn)
    end
    return conn
end

local function tween(obj, info, props)
    if not obj or not obj.Parent then
        return nil
    end
    local t = TweenService:Create(obj, info, props)
    table.insert(State.ActiveTweens, t)
    t:Play()
    return t
end

-- Safe GUI parent: PlayerGui in Studio, CoreGui in executor runtime with PlayerGui fallback
local function resolveGuiParent()
    if RunService:IsStudio() then
        local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not playerGui then
            playerGui = LocalPlayer:WaitForChild("PlayerGui", 5)
        end
        if playerGui then
            return playerGui
        end
    end

    local okCore, coreResult = pcall(function()
        local probe = Instance.new("Folder")
        probe.Name = "PynyxDLC_CoreProbe"
        probe.Parent = CoreGui
        probe:Destroy()
        return CoreGui
    end)
    if okCore and coreResult then
        return coreResult
    end

    local fallbackGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if not fallbackGui then
        fallbackGui = LocalPlayer:WaitForChild("PlayerGui", 5)
    end
    assert(fallbackGui ~= nil, "[PynyxDLC V18] Unable to resolve a valid Gui container (CoreGui or PlayerGui).")
    return fallbackGui
end

local GuiParent = resolveGuiParent()
local existingGui = GuiParent:FindFirstChild("PynyxDLC_Gui")
if existingGui then
    existingGui:Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "PynyxDLC_Gui"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.DisplayOrder = 999
ScreenGui.Parent = GuiParent

-- Top-Left Clickable Watermark HUD
local HudButton = Instance.new("TextButton")
HudButton.Name = "WatermarkHUD"
HudButton.Size = UDim2.fromOffset(236, 26)
HudButton.Position = UDim2.fromOffset(8, 6)
HudButton.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
HudButton.BackgroundTransparency = 0.14
HudButton.BorderSizePixel = 0
HudButton.AutoButtonColor = false
HudButton.Text = ""
HudButton.Parent = ScreenGui

Instance.new("UICorner", HudButton).CornerRadius = UDim.new(0, 6)
local hudStroke = Instance.new("UIStroke", HudButton)
hudStroke.Color = Color3.fromRGB(240, 240, 240)
hudStroke.Thickness = 1
hudStroke.Transparency = 0.35

local HudLabel = Instance.new("TextLabel")
HudLabel.Name = "HudText"
HudLabel.Size = UDim2.new(1, -12, 1, 0)
HudLabel.Position = UDim2.fromOffset(6, 0)
HudLabel.BackgroundTransparency = 1
HudLabel.Font = Enum.Font.Code
HudLabel.TextSize = 11
HudLabel.TextXAlignment = Enum.TextXAlignment.Left
HudLabel.TextColor3 = Color3.fromRGB(245, 245, 245)
HudLabel.Text = string.format("60 FPS | %s %s | %s", Config.Brand, Config.Version, os.date("%H:%M:%S"))
HudLabel.Parent = HudButton

-- Main Draggable Monochrome Menu
local MenuFrame = Instance.new("Frame")
MenuFrame.Name = "MainMenu"
MenuFrame.AnchorPoint = Vector2.new(0, 0)
MenuFrame.Size = UDim2.fromOffset(Config.BaseMenuSize.X, Config.BaseMenuSize.Y)
MenuFrame.Position = UDim2.fromOffset(16, 42)
MenuFrame.BackgroundColor3 = Color3.fromRGB(11, 11, 11)
MenuFrame.BackgroundTransparency = 1
MenuFrame.Visible = false
MenuFrame.BorderSizePixel = 0
MenuFrame.Parent = ScreenGui

local menuAnimScale = Instance.new("UIScale")
menuAnimScale.Name = "AnimScale"
menuAnimScale.Scale = 0.92
menuAnimScale.Parent = MenuFrame

local menuViewportScale = Instance.new("UIScale")
menuViewportScale.Name = "ViewportScale"
menuViewportScale.Scale = 1
menuViewportScale.Parent = MenuFrame

Instance.new("UICorner", MenuFrame).CornerRadius = UDim.new(0, 10)
local menuStroke = Instance.new("UIStroke", MenuFrame)
menuStroke.Color = Color3.fromRGB(255, 255, 255)
menuStroke.Thickness = 1.2
menuStroke.Transparency = 0.18

local Header = Instance.new("TextButton")
Header.Name = "DragHeader"
Header.Size = UDim2.new(1, 0, 0, 42)
Header.BackgroundColor3 = Color3.fromRGB(18, 18, 18)
Header.Text = ""
Header.AutoButtonColor = false
Header.BorderSizePixel = 0
Header.Parent = MenuFrame
Instance.new("UICorner", Header).CornerRadius = UDim.new(0, 10)

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Name = "Title"
TitleLabel.Size = UDim2.new(0.48, -10, 1, 0)
TitleLabel.Position = UDim2.fromOffset(12, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Font = Enum.Font.GothamBold
TitleLabel.TextSize = 14
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
TitleLabel.Text = Config.Brand .. " " .. Config.Version
TitleLabel.Parent = Header

local VisualsTabBtn = Instance.new("TextButton")
VisualsTabBtn.Name = "VisualsTab"
VisualsTabBtn.Size = UDim2.fromOffset(68, 24)
VisualsTabBtn.Position = UDim2.new(1, -148, 0.5, -12)
VisualsTabBtn.BackgroundColor3 = Color3.fromRGB(245, 245, 245)
VisualsTabBtn.TextColor3 = Color3.fromRGB(10, 10, 10)
VisualsTabBtn.Font = Enum.Font.GothamBold
VisualsTabBtn.TextSize = 10
VisualsTabBtn.Text = "VISUALS"
VisualsTabBtn.BorderSizePixel = 0
VisualsTabBtn.Parent = Header
Instance.new("UICorner", VisualsTabBtn).CornerRadius = UDim.new(0, 5)

local AimbotTabBtn = Instance.new("TextButton")
AimbotTabBtn.Name = "AimbotTab"
AimbotTabBtn.Size = UDim2.fromOffset(68, 24)
AimbotTabBtn.Position = UDim2.new(1, -76, 0.5, -12)
AimbotTabBtn.BackgroundColor3 = Color3.fromRGB(28, 28, 28)
AimbotTabBtn.TextColor3 = Color3.fromRGB(220, 220, 220)
AimbotTabBtn.Font = Enum.Font.GothamBold
AimbotTabBtn.TextSize = 10
AimbotTabBtn.Text = "AIMBOT"
AimbotTabBtn.BorderSizePixel = 0
AimbotTabBtn.Parent = Header
Instance.new("UICorner", AimbotTabBtn).CornerRadius = UDim.new(0, 5)

local function updateResponsiveLayout()
    local cam = workspace.CurrentCamera
    local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
    local minDim = math.min(vp.X, vp.Y)

    local scale = 1
    if minDim < 420 then
        scale = math.clamp(minDim / 460, 0.72, 1)
    elseif vp.X < 640 then
        scale = math.clamp(vp.X / 720, 0.78, 1)
    end
    menuViewportScale.Scale = scale

    local effectiveWidth = MenuFrame.AbsoluteSize.X
    local effectiveHeight = MenuFrame.AbsoluteSize.Y
    local maxX = math.max(0, vp.X - effectiveWidth)
    local maxY = math.max(0, vp.Y - effectiveHeight)
    MenuFrame.Position = UDim2.fromOffset(
        math.clamp(MenuFrame.Position.X.Offset, 0, maxX),
        math.clamp(MenuFrame.Position.Y.Offset, 0, maxY)
    )
end

-- Dragging with Mouse and Touch (tracked per active input)
do
    local activeDragInput = nil
    local dragStartPos = Vector2.zero
    local startMenuPos = UDim2.new()

    track(Header.InputBegan:Connect(function(inp)
        if activeDragInput ~= nil then
            return
        end
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            activeDragInput = inp
            dragStartPos = Vector2.new(inp.Position.X, inp.Position.Y)
            startMenuPos = MenuFrame.Position
        end
    end))

    track(UserInputService.InputChanged:Connect(function(inp)
        if inp == activeDragInput and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            local delta = Vector2.new(inp.Position.X, inp.Position.Y) - dragStartPos
            local cam = workspace.CurrentCamera
            local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
            local maxX = math.max(0, vp.X - MenuFrame.AbsoluteSize.X)
            local maxY = math.max(0, vp.Y - MenuFrame.AbsoluteSize.Y)
            MenuFrame.Position = UDim2.fromOffset(
                math.clamp(startMenuPos.X.Offset + delta.X, 0, maxX),
                math.clamp(startMenuPos.Y.Offset + delta.Y, 0, maxY)
            )
        end
    end))

    track(UserInputService.InputEnded:Connect(function(inp)
        if inp == activeDragInput then
            activeDragInput = nil
        end
    end))
end

local VisualsPage = Instance.new("ScrollingFrame")
VisualsPage.Name = "VisualsPage"
VisualsPage.Size = UDim2.new(1, -20, 1, -54)
VisualsPage.Position = UDim2.fromOffset(10, 48)
VisualsPage.BackgroundTransparency = 1
VisualsPage.ScrollBarThickness = 3
VisualsPage.ScrollBarImageColor3 = Color3.fromRGB(220, 220, 220)
VisualsPage.CanvasSize = UDim2.fromOffset(0, 0)
VisualsPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
VisualsPage.Parent = MenuFrame
local visLayout = Instance.new("UIListLayout")
visLayout.Padding = UDim.new(0, 6)
visLayout.Parent = VisualsPage

local AimbotPage = Instance.new("ScrollingFrame")
AimbotPage.Name = "AimbotPage"
AimbotPage.Size = UDim2.new(1, -20, 1, -54)
AimbotPage.Position = UDim2.fromOffset(10, 48)
AimbotPage.BackgroundTransparency = 1
AimbotPage.ScrollBarThickness = 3
AimbotPage.ScrollBarImageColor3 = Color3.fromRGB(220, 220, 220)
AimbotPage.CanvasSize = UDim2.fromOffset(0, 0)
AimbotPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
AimbotPage.Visible = false
AimbotPage.Parent = MenuFrame
local aimLayout = Instance.new("UIListLayout")
aimLayout.Padding = UDim.new(0, 6)
aimLayout.Parent = AimbotPage

local function switchTab(tabName)
    State.ActiveTab = tabName
    local isVis = (tabName == "VISUALS")
    VisualsPage.Visible = isVis
    AimbotPage.Visible = not isVis
    tween(VisualsTabBtn, TweenInfo.new(0.14), {
        BackgroundColor3 = isVis and Color3.fromRGB(245, 245, 245) or Color3.fromRGB(28, 28, 28),
        TextColor3 = isVis and Color3.fromRGB(10, 10, 10) or Color3.fromRGB(220, 220, 220),
    })
    tween(AimbotTabBtn, TweenInfo.new(0.14), {
        BackgroundColor3 = (not isVis) and Color3.fromRGB(245, 245, 245) or Color3.fromRGB(28, 28, 28),
        TextColor3 = (not isVis) and Color3.fromRGB(10, 10, 10) or Color3.fromRGB(220, 220, 220),
    })
end

track(VisualsTabBtn.MouseButton1Click:Connect(function()
    switchTab("VISUALS")
end))

track(AimbotTabBtn.MouseButton1Click:Connect(function()
    switchTab("AIMBOT")
end))

local function addToggle(parent, labelText, initialState, callback)
    local btn = Instance.new("TextButton")
    btn.Name = labelText:gsub("%W+", "_") .. "_Toggle"
    btn.Size = UDim2.new(1, -4, 0, 28)
    btn.BackgroundColor3 = initialState and Color3.fromRGB(245, 245, 245) or Color3.fromRGB(21, 21, 21)
    btn.TextColor3 = initialState and Color3.fromRGB(10, 10, 10) or Color3.fromRGB(230, 230, 230)
    btn.Font = Enum.Font.GothamMedium
    btn.TextSize = 11
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.AutoButtonColor = false
    btn.BorderSizePixel = 0
    btn.Text = "  " .. labelText .. (initialState and "  [ON]" or "  [OFF]")
    btn.Parent = parent

    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
    local stroke = Instance.new("UIStroke", btn)
    stroke.Color = Color3.fromRGB(255, 255, 255)
    stroke.Thickness = 1
    stroke.Transparency = initialState and 0.15 or 0.75

    local active = initialState
    track(btn.MouseButton1Click:Connect(function()
        active = not active
        callback(active)
        btn.Text = "  " .. labelText .. (active and "  [ON]" or "  [OFF]")
        tween(btn, TweenInfo.new(0.14), {
            BackgroundColor3 = active and Color3.fromRGB(245, 245, 245) or Color3.fromRGB(21, 21, 21),
            TextColor3 = active and Color3.fromRGB(10, 10, 10) or Color3.fromRGB(230, 230, 230),
        })
        tween(stroke, TweenInfo.new(0.14), {
            Transparency = active and 0.15 or 0.75,
        })
    end))
end

local function addSlider(parent, labelText, minVal, maxVal, defaultVal, decimals, callback)
    local holder = Instance.new("Frame")
    holder.Name = labelText:gsub("%W+", "_") .. "_Slider"
    holder.Size = UDim2.new(1, -4, 0, 40)
    holder.BackgroundColor3 = Color3.fromRGB(19, 19, 19)
    holder.BorderSizePixel = 0
    holder.Parent = parent
    Instance.new("UICorner", holder).CornerRadius = UDim.new(0, 6)

    local stroke = Instance.new("UIStroke", holder)
    stroke.Color = Color3.fromRGB(255, 255, 255)
    stroke.Thickness = 1
    stroke.Transparency = 0.8

    local fmt = decimals and ("%." .. tostring(decimals) .. "f") or "%d"
    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -12, 0, 18)
    label.Position = UDim2.fromOffset(8, 2)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.Code
    label.TextSize = 11
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextColor3 = Color3.fromRGB(235, 235, 235)
    label.Text = string.format("%s: " .. fmt, labelText, defaultVal)
    label.Parent = holder

    local barBg = Instance.new("TextButton")
    barBg.Size = UDim2.new(1, -16, 0, 10)
    barBg.Position = UDim2.fromOffset(8, 23)
    barBg.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
    barBg.Text = ""
    barBg.AutoButtonColor = false
    barBg.BorderSizePixel = 0
    barBg.Parent = holder
    Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)

    local ratio = math.clamp((defaultVal - minVal) / math.max(1e-6, maxVal - minVal), 0, 1)
    local fill = Instance.new("Frame")
    fill.Size = UDim2.new(ratio, 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(250, 250, 250)
    fill.BorderSizePixel = 0
    fill.Parent = barBg
    Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

    local activeSliderInput = nil
    local function setFromX(xPos)
        local r = math.clamp((xPos - barBg.AbsolutePosition.X) / math.max(1, barBg.AbsoluteSize.X), 0, 1)
        fill.Size = UDim2.new(r, 0, 1, 0)
        local raw = minVal + (maxVal - minVal) * r
        local val = decimals and (math.floor(raw * (10 ^ decimals) + 0.5) / (10 ^ decimals)) or math.floor(raw + 0.5)
        label.Text = string.format("%s: " .. fmt, labelText, val)
        callback(val)
    end

    track(barBg.InputBegan:Connect(function(inp)
        if activeSliderInput ~= nil then
            return
        end
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            activeSliderInput = inp
            setFromX(inp.Position.X)
        end
    end))

    track(UserInputService.InputChanged:Connect(function(inp)
        if inp == activeSliderInput and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            setFromX(inp.Position.X)
        end
    end))

    track(UserInputService.InputEnded:Connect(function(inp)
        if inp == activeSliderInput then
            activeSliderInput = nil
        end
    end))
end

local function addCycle(parent, labelText, options, currentVal, callback)
    local idx = 1
    for i, opt in ipairs(options) do
        if opt == currentVal then
            idx = i
            break
        end
    end

    local btn = Instance.new("TextButton")
    btn.Name = labelText:gsub("%W+", "_") .. "_Cycle"
    btn.Size = UDim2.new(1, -4, 0, 28)
    btn.BackgroundColor3 = Color3.fromRGB(21, 21, 21)
    btn.TextColor3 = Color3.fromRGB(235, 235, 235)
    btn.Font = Enum.Font.Code
    btn.TextSize = 11
    btn.TextXAlignment = Enum.TextXAlignment.Left
    btn.AutoButtonColor = false
    btn.BorderSizePixel = 0
    btn.Text = string.format("  %s: < %s >", labelText, options[idx])
    btn.Parent = parent
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)

    local stroke = Instance.new("UIStroke", btn)
    stroke.Color = Color3.fromRGB(255, 255, 255)
    stroke.Thickness = 1
    stroke.Transparency = 0.72

    track(btn.MouseButton1Click:Connect(function()
        idx = (idx % #options) + 1
        local val = options[idx]
        btn.Text = string.format("  %s: < %s >", labelText, val)
        callback(val)
    end))
end

addToggle(VisualsPage, "Master ESP / WH", Config.ESP.Master, function(v) Config.ESP.Master = v end)
addToggle(VisualsPage, "Players ESP", Config.ESP.Players, function(v) Config.ESP.Players = v end)
addToggle(VisualsPage, "NPCs / Mobs ESP", Config.ESP.NPCs, function(v) Config.ESP.NPCs = v end)
addToggle(VisualsPage, "Full Boxes", Config.ESP.Boxes, function(v) Config.ESP.Boxes = v end)
addToggle(VisualsPage, "Tracers", Config.ESP.Tracers, function(v) Config.ESP.Tracers = v end)
addToggle(VisualsPage, "Name & Distance", Config.ESP.Names, function(v) Config.ESP.Names = v end)
addToggle(VisualsPage, "Health Tag", Config.ESP.HealthText, function(v) Config.ESP.HealthText = v end)
addToggle(VisualsPage, "Skeletons", Config.ESP.Skeletons, function(v) Config.ESP.Skeletons = v end)
addSlider(VisualsPage, "ESP Max Dist", 50, 1000, Config.ESP.MaxDistance, nil, function(v) Config.ESP.MaxDistance = v end)

addToggle(AimbotPage, "Aimbot Enabled", Config.Aimbot.Enabled, function(v) Config.Aimbot.Enabled = v end)
addToggle(AimbotPage, "Wall Check (Raycast)", Config.Aimbot.WallCheck, function(v) Config.Aimbot.WallCheck = v end)
addToggle(AimbotPage, "Target Players", Config.Aimbot.Players, function(v) Config.Aimbot.Players = v end)
addToggle(AimbotPage, "Target NPCs", Config.Aimbot.NPCs, function(v) Config.Aimbot.NPCs = v end)
addToggle(AimbotPage, "Show FOV Circle", Config.Aimbot.ShowFOV, function(v) Config.Aimbot.ShowFOV = v end)
addCycle(AimbotPage, "Aim Bone", { "Head", "HumanoidRootPart" }, Config.Aimbot.TargetBone, function(v) Config.Aimbot.TargetBone = v end)
addCycle(AimbotPage, "Priority", { "FOV", "Distance" }, Config.Aimbot.Priority, function(v) Config.Aimbot.Priority = v end)
addSlider(AimbotPage, "FOV Radius", 25, 320, Config.Aimbot.FOV, nil, function(v) Config.Aimbot.FOV = v end)
addSlider(AimbotPage, "Smoothness", 0.05, 0.90, Config.Aimbot.Smoothness, 2, function(v) Config.Aimbot.Smoothness = v end)
addSlider(AimbotPage, "Max Distance", 50, 800, Config.Aimbot.MaxDistance, nil, function(v) Config.Aimbot.MaxDistance = v end)

local function setMenuVisible(open)
    State.MenuOpen = open
    updateResponsiveLayout()
    local info = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    if open then
        MenuFrame.Visible = true
        MenuFrame.BackgroundTransparency = 1
        menuAnimScale.Scale = 0.92
        tween(MenuFrame, info, { BackgroundTransparency = 0.06 })
        tween(menuAnimScale, info, { Scale = 1 })
        tween(hudStroke, info, { Transparency = 0.05 })
    else
        local outTween = tween(MenuFrame, info, { BackgroundTransparency = 1 })
        tween(menuAnimScale, info, { Scale = 0.92 })
        tween(hudStroke, info, { Transparency = 0.35 })
        if outTween then
            track(outTween.Completed:Connect(function()
                if State.IsRunning and not State.MenuOpen then
                    MenuFrame.Visible = false
                end
            end))
        else
            MenuFrame.Visible = false
        end
    end
end

track(HudButton.MouseButton1Click:Connect(function()
    setMenuVisible(not State.MenuOpen)
end))

-- Drawing API Verification & Diagnostics
local function canUseDrawing()
    if type(Drawing) ~= "table" or type(Drawing.new) ~= "function" then
        return false
    end
    local ok, probe = pcall(function()
        return Drawing.new("Line")
    end)
    if not ok or not probe then
        warn("[PynyxDLC V18] Drawing API is unavailable or blocked in this environment; GUI HUD remains active without Drawing overlays.")
        return false
    end
    local remOk, remErr = pcall(function()
        if type(probe.Remove) == "function" then
            probe:Remove()
        elseif type(probe.Destroy) == "function" then
            probe:Destroy()
        end
    end)
    if not remOk then
        warn("[PynyxDLC V18] Failed to clean up Drawing probe: " .. tostring(remErr))
    end
    return true
end

local hasDrawing = canUseDrawing()

local function newDrawing(kind)
    if not hasDrawing then
        return nil
    end
    local ok, objOrErr = pcall(function()
        return Drawing.new(kind)
    end)
    if not ok or not objOrErr then
        warn(string.format("[PynyxDLC V18] Drawing.new('%s') failed: %s", tostring(kind), tostring(objOrErr)))
        return nil
    end
    return objOrErr
end

local function removeDrawing(obj)
    if not obj then
        return
    end
    local ok, err = pcall(function()
        if type(obj.Remove) == "function" then
            obj:Remove()
        elseif type(obj.Destroy) == "function" then
            obj:Destroy()
        end
    end)
    if not ok then
        warn("[PynyxDLC V18] Drawing removal warning: " .. tostring(err))
    end
end

local fovCircle = newDrawing("Circle")
if fovCircle then
    fovCircle.Visible = false
    fovCircle.Thickness = 1.4
    fovCircle.NumSides = 72
    fovCircle.Filled = false
    fovCircle.Color = Color3.fromRGB(255, 255, 255)
    fovCircle.Transparency = 0.88
end

local BONE_PAIRS = {
    { "Head", "UpperTorso" },
    { "Head", "Torso" },
    { "UpperTorso", "LowerTorso" },
    { "UpperTorso", "LeftUpperArm" },
    { "LeftUpperArm", "LeftLowerArm" },
    { "LeftLowerArm", "LeftHand" },
    { "UpperTorso", "RightUpperArm" },
    { "RightUpperArm", "RightLowerArm" },
    { "RightLowerArm", "RightHand" },
    { "UpperTorso", "LeftUpperLeg" },
    { "LeftUpperLeg", "LeftLowerLeg" },
    { "LeftLowerLeg", "LeftFoot" },
    { "UpperTorso", "RightUpperLeg" },
    { "RightUpperLeg", "RightLowerLeg" },
    { "RightLowerLeg", "RightFoot" },
    { "Torso", "Left Arm" },
    { "Torso", "Right Arm" },
    { "Torso", "Left Leg" },
    { "Torso", "Right Leg" },
}

local function createEspEntry()
    if not hasDrawing then
        return nil
    end
    local box = newDrawing("Square")
    local tracer = newDrawing("Line")
    local label = newDrawing("Text")
    if not box or not tracer or not label then
        removeDrawing(box)
        removeDrawing(tracer)
        removeDrawing(label)
        return nil
    end

    box.Visible = false
    box.Thickness = 1.35
    box.Filled = false
    box.Color = Color3.fromRGB(255, 255, 255)
    box.Transparency = 0.95

    tracer.Visible = false
    tracer.Thickness = 1.15
    tracer.Color = Color3.fromRGB(220, 220, 220)
    tracer.Transparency = 0.8

    label.Visible = false
    label.Size = 12
    label.Center = true
    label.Outline = true
    label.Color = Color3.fromRGB(255, 255, 255)

    local bones = {}
    for _ = 1, #BONE_PAIRS do
        local line = newDrawing("Line")
        if line then
            line.Visible = false
            line.Thickness = 1.15
            line.Color = Color3.fromRGB(240, 240, 240)
            line.Transparency = 0.85
            table.insert(bones, line)
        end
    end

    return { box = box, tracer = tracer, label = label, bones = bones }
end

local function hideEntry(e)
    if not e then
        return
    end
    if e.box then e.box.Visible = false end
    if e.tracer then e.tracer.Visible = false end
    if e.label then e.label.Visible = false end
    if e.bones then
        for _, b in ipairs(e.bones) do
            b.Visible = false
        end
    end
end

local function removeEspVisual(model)
    local e = State.Visuals[model]
    if not e then
        return
    end
    removeDrawing(e.box)
    removeDrawing(e.tracer)
    removeDrawing(e.label)
    if e.bones then
        for _, b in ipairs(e.bones) do
            removeDrawing(b)
        end
    end
    State.Visuals[model] = nil
end

local function getCoreParts(model)
    if not model or not model:IsA("Model") then
        return nil, nil, nil
    end
    local root = model:FindFirstChild("HumanoidRootPart")
        or model:FindFirstChild("UpperTorso")
        or model:FindFirstChild("Torso")
        or model.PrimaryPart
    local head = model:FindFirstChild("Head")
    local hum = model:FindFirstChildOfClass("Humanoid")
    return root, head, hum
end

local function refreshLocalCharacter(char)
    State.LocalCharacter = char
    if char then
        local root = getCoreParts(char)
        State.LocalRoot = root
        if State.TargetCache[char] then
            State.TargetCache[char] = nil
            removeEspVisual(char)
        end
    else
        State.LocalRoot = nil
    end
end

local function removeTarget(model)
    State.TargetCache[model] = nil
    removeEspVisual(model)
end

local function evaluateAndCacheModel(model)
    if not model or not model:IsA("Model") or model == State.LocalCharacter then
        removeTarget(model)
        return
    end
    if not model:IsDescendantOf(workspace) then
        removeTarget(model)
        return
    end

    local root, _, hum = getCoreParts(model)
    if not root or not root:IsA("BasePart") or not hum or hum.Health <= 0 then
        removeTarget(model)
        return
    end

    local ownerPlayer = Players:GetPlayerFromCharacter(model)
    local isNpc = (ownerPlayer == nil)
    local displayName = ownerPlayer and ownerPlayer.Name or model.Name

    State.TargetCache[model] = {
        model = model,
        name = displayName,
        isNpc = isNpc,
        root = root,
        hum = hum,
    }
end

-- Initial scan & event-driven cache maintenance (avoids per-frame GetDescendants scans)
for _, plr in ipairs(Players:GetPlayers()) do
    if plr ~= LocalPlayer and plr.Character then
        evaluateAndCacheModel(plr.Character)
    end
end

for _, desc in ipairs(workspace:GetDescendants()) do
    if desc:IsA("Model") then
        evaluateAndCacheModel(desc)
    end
end

track(workspace.DescendantAdded:Connect(function(desc)
    if desc:IsA("Model") then
        evaluateAndCacheModel(desc)
    elseif desc.Parent and desc.Parent:IsA("Model") then
        evaluateAndCacheModel(desc.Parent)
    end
end))

track(workspace.DescendantRemoving:Connect(function(desc)
    if desc:IsA("Model") then
        removeTarget(desc)
    elseif State.TargetCache[desc] then
        removeTarget(desc)
    elseif desc.Parent and State.TargetCache[desc.Parent] then
        evaluateAndCacheModel(desc.Parent)
    end
end))

track(Players.PlayerAdded:Connect(function(plr)
    if plr == LocalPlayer then
        return
    end
    track(plr.CharacterAdded:Connect(function(char)
        evaluateAndCacheModel(char)
    end))
    track(plr.CharacterRemoving:Connect(function(char)
        removeTarget(char)
    end))
    if plr.Character then
        evaluateAndCacheModel(plr.Character)
    end
end))

for _, plr in ipairs(Players:GetPlayers()) do
    if plr ~= LocalPlayer then
        track(plr.CharacterAdded:Connect(function(char)
            evaluateAndCacheModel(char)
        end))
        track(plr.CharacterRemoving:Connect(function(char)
            removeTarget(char)
        end))
    end
end

track(Players.PlayerRemoving:Connect(function(plr)
    if plr.Character then
        removeTarget(plr.Character)
    end
end))

track(LocalPlayer.CharacterAdded:Connect(function(char)
    refreshLocalCharacter(char)
end))

track(LocalPlayer.CharacterRemoving:Connect(function(char)
    if State.LocalCharacter == char then
        refreshLocalCharacter(nil)
    end
end))

if LocalPlayer.Character then
    refreshLocalCharacter(LocalPlayer.Character)
end

track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    Camera = workspace.CurrentCamera
    updateResponsiveLayout()
end))

local function isVisibleThroughWalls(cam, localChar, targetModel, targetPos)
    if not Config.Aimbot.WallCheck then
        return true
    end
    local origin = cam.CFrame.Position
    local dir = targetPos - origin
    if dir.Magnitude <= 0.01 then
        return true
    end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    local filter = { cam }
    if localChar then table.insert(filter, localChar) end
    if targetModel then table.insert(filter, targetModel) end
    params.FilterDescendantsInstances = filter
    params.IgnoreWater = true

    local hit = workspace:Raycast(origin, dir, params)
    return hit == nil
end

local function stepAimbot(cam, vpCenter, localChar, localRoot)
    if not Config.Aimbot.Enabled or not localRoot or not localRoot.Parent then
        return
    end

    local bestPart = nil
    local bestScore = math.huge

    for model, item in pairs(State.TargetCache) do
        local valid = model.Parent ~= nil
            and item.root
            and item.root.Parent ~= nil
            and item.hum
            and item.hum.Parent ~= nil
            and item.hum.Health > 0

        if not valid then
            removeTarget(model)
        else
            local allowType = (item.isNpc and Config.Aimbot.NPCs) or ((not item.isNpc) and Config.Aimbot.Players)
            if allowType then
                local dist = (item.root.Position - localRoot.Position).Magnitude
                if dist <= Config.Aimbot.MaxDistance then
                    local aimPart = model:FindFirstChild(Config.Aimbot.TargetBone) or item.root
                    if aimPart and aimPart:IsA("BasePart") then
                        local scr, onScreen = cam:WorldToViewportPoint(aimPart.Position)
                        if onScreen and scr.Z > 0 then
                            local fovDist = (Vector2.new(scr.X, scr.Y) - vpCenter).Magnitude
                            if fovDist <= Config.Aimbot.FOV and isVisibleThroughWalls(cam, localChar, model, aimPart.Position) then
                                local score = (Config.Aimbot.Priority == "Distance") and dist or fovDist
                                if score < bestScore then
                                    bestScore = score
                                    bestPart = aimPart
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    if bestPart then
        local desired = CFrame.lookAt(cam.CFrame.Position, bestPart.Position)
        local alpha = math.clamp(1 - Config.Aimbot.Smoothness, 0.05, 1)
        cam.CFrame = cam.CFrame:Lerp(desired, alpha)
    end
end

local function toScreenPoint(cam, worldPos)
    local scr, _ = cam:WorldToViewportPoint(worldPos)
    if scr.Z <= 0 then
        return nil
    end
    return Vector2.new(scr.X, scr.Y), scr.Z
end

local function computeAnchoredBox(cam, root, head)
    local topWorld = head and (head.Position + Vector3.new(0, head.Size.Y * 0.5 + 0.35, 0))
        or (root.Position + Vector3.new(0, 3.0, 0))
    local botWorld = root.Position - Vector3.new(0, 3.4, 0)

    local topScr = toScreenPoint(cam, topWorld)
    local botScr = toScreenPoint(cam, botWorld)
    local centerScr = toScreenPoint(cam, root.Position)

    if not centerScr then
        return nil
    end

    local yTop = topScr and topScr.Y or (centerScr.Y - 24)
    local yBot = botScr and botScr.Y or (centerScr.Y + 24)
    local height = math.clamp(math.abs(yBot - yTop), 10, 900)
    local width = height * 0.55
    local centerX = centerScr.X
    local topY = math.min(yTop, yBot)

    return centerX - width * 0.5, topY, width, height, centerX, topY + height
end

local function updateEsp(cam, vp, localRoot)
    if not hasDrawing then
        return
    end
    if not Config.ESP.Master then
        for _, e in pairs(State.Visuals) do
            hideEntry(e)
        end
        return
    end

    local activeMap = {}
    local activeRoot = (localRoot and localRoot.Parent) and localRoot or nil

    for model, item in pairs(State.TargetCache) do
        local valid = model.Parent ~= nil
            and item.root
            and item.root.Parent ~= nil
            and item.hum
            and item.hum.Parent ~= nil
            and item.hum.Health > 0

        if not valid then
            removeTarget(model)
        else
            local allowType = (item.isNpc and Config.ESP.NPCs) or ((not item.isNpc) and Config.ESP.Players)
            if allowType then
                local dist = activeRoot and (item.root.Position - activeRoot.Position).Magnitude or 0
                if dist <= Config.ESP.MaxDistance then
                    activeMap[model] = item
                    if not State.Visuals[model] then
                        State.Visuals[model] = createEspEntry()
                    end
                end
            end
        end
    end

    for model, e in pairs(State.Visuals) do
        local info = activeMap[model]
        if info then
            local _, head, hum = getCoreParts(model)
            local x, y, w, h, cx, by = computeAnchoredBox(cam, info.root, head)

            if x then
                if Config.ESP.Boxes then
                    e.box.Position = Vector2.new(x, y)
                    e.box.Size = Vector2.new(w, h)
                    e.box.Visible = true
                else
                    e.box.Visible = false
                end

                if Config.ESP.Tracers then
                    e.tracer.From = Vector2.new(vp.X * 0.5, vp.Y)
                    e.tracer.To = Vector2.new(cx, by)
                    e.tracer.Visible = true
                else
                    e.tracer.Visible = false
                end

                if Config.ESP.Names or Config.ESP.HealthText then
                    local dist = activeRoot and math.floor((info.root.Position - activeRoot.Position).Magnitude) or 0
                    local prefix = info.isNpc and "[NPC] " or ""
                    local hpPart = (Config.ESP.HealthText and hum) and (" - HP: " .. math.floor(hum.Health)) or ""
                    local namePart = Config.ESP.Names and (prefix .. info.name .. " [" .. dist .. "m]") or ("[" .. dist .. "m]")
                    e.label.Text = namePart .. hpPart
                    e.label.Position = Vector2.new(cx, y - 14)
                    e.label.Visible = true
                else
                    e.label.Visible = false
                end

                if Config.ESP.Skeletons then
                    for idx, pair in ipairs(BONE_PAIRS) do
                        local line = e.bones[idx]
                        local pA = model:FindFirstChild(pair[1])
                        local pB = model:FindFirstChild(pair[2])
                        if line and pA and pB and pA:IsA("BasePart") and pB:IsA("BasePart") then
                            local sA = toScreenPoint(cam, pA.Position)
                            local sB = toScreenPoint(cam, pB.Position)
                            if sA and sB then
                                line.From = sA
                                line.To = sB
                                line.Visible = true
                            else
                                line.Visible = false
                            end
                        elseif line then
                            line.Visible = false
                        end
                    end
                else
                    for _, b in ipairs(e.bones) do
                        b.Visible = false
                    end
                end
            else
                hideEntry(e)
            end
        else
            hideEntry(e)
            removeEspVisual(model)
        end
    end
end

local lastViewport = nil

track(RunService.RenderStepped:Connect(function(dt)
    if not State.IsRunning then
        return
    end

    State.FpsAccum += dt
    State.FpsFrames += 1
    if State.FpsAccum >= 0.25 then
        State.FpsValue = math.max(1, math.floor((State.FpsFrames / State.FpsAccum) + 0.5))
        State.FpsAccum = 0
        State.FpsFrames = 0
    end
    HudLabel.Text = string.format("%d FPS | %s %s | %s", State.FpsValue, Config.Brand, Config.Version, os.date("%H:%M:%S"))

    local activeCam = workspace.CurrentCamera
    if activeCam ~= Camera then
        Camera = activeCam
    end
    if not Camera then
        if fovCircle then
            fovCircle.Visible = false
        end
        return
    end

    local vp = Camera.ViewportSize
    if not lastViewport or (vp - lastViewport).Magnitude > 0.5 then
        lastViewport = vp
        updateResponsiveLayout()
    end

    local vpCenter = Vector2.new(vp.X * 0.5, vp.Y * 0.5)

    if fovCircle then
        fovCircle.Position = vpCenter
        fovCircle.Radius = Config.Aimbot.FOV
        fovCircle.Visible = Config.Aimbot.ShowFOV and Config.Aimbot.Enabled
    end

    local localChar = LocalPlayer.Character
    if localChar ~= State.LocalCharacter then
        refreshLocalCharacter(localChar)
    end

    if Config.Aimbot.Enabled then
        stepAimbot(Camera, vpCenter, localChar, State.LocalRoot)
    end

    State.EspAccum += dt
    if State.EspAccum >= Config.EspInterval then
        State.EspAccum = State.EspAccum % Config.EspInterval
        updateEsp(Camera, vp, State.LocalRoot)
    end
end))

local function cleanupPynyxDLC()
    if not State.IsRunning then
        return
    end
    State.IsRunning = false

    for _, conn in ipairs(State.Connections) do
        if conn and conn.Connected then
            conn:Disconnect()
        end
    end
    table.clear(State.Connections)

    for _, tw in ipairs(State.ActiveTweens) do
        if tw then
            pcall(function()
                tw:Cancel()
            end)
        end
    end
    table.clear(State.ActiveTweens)

    for model in pairs(State.Visuals) do
        removeEspVisual(model)
    end
    table.clear(State.Visuals)
    table.clear(State.TargetCache)

    if fovCircle then
        removeDrawing(fovCircle)
        fovCircle = nil
    end

    if ScreenGui then
        ScreenGui:Destroy()
    end
end

if type(getgenv) == "function" then
    getgenv().PynyxDLC_Cleanup = cleanupPynyxDLC
end

track(ScreenGui.Destroying:Connect(function()
    cleanupPynyxDLC()
end))

updateResponsiveLayout()
